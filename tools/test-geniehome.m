// test-geniehome.m -- Mac test (Mac Catalyst) of two pictures that stood beside the Genie on iPadOS 18.5 (25 Dec, seen in a film only):
//  (1) the desktop's last window minimized: iPadOS's own zoom into the icon flew beside it, in a view of SpringBoard's that is not the window's card.
//      The Home Screen is asked for without an animation now, only then, and without that switch of iPadOS's there is no Genie for that window;
//  (2) a window on its way back: its real title bar stood faintly above the picture. It was taken out of sight inside Stage Manager's own animation,
//      so it faded, and the switcher's next event showed it again.
// The real functions are cut out of statusbar/ by test-geniehome.sh (GH_TREE: another tree) and run here on real UIKit views in a window.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "../statusbar/SMWindowKey.h"

#define MSBD_STAGE_MODULE_SHARED static
static NSMutableSet<NSString *> *gMarks; static NSMutableArray<NSString *> *gLog;
#define DM_FEATURE_MARK(name) [gMarks addObject:@name]
static void DMLog(NSString *s) { [gLog addObject:s ?: @""]; }
static BOOL DMTestFlag(const char *p) { return NO; }
@interface DMSMTitleBar : UIView
@property (nonatomic, weak) UIView *card;
@property (nonatomic, copy) NSString *key, *bundle;
@end
@implementation DMSMTitleBar
@end
static const void *kSMBarKey = &kSMBarKey;
static char kSMHeldKey, kSMBarFadingKey, kSMMinBoxKey, kSMRealHomeGenKey;
static NSMutableDictionary<NSString *, UIView *> *gSMGrowing, *gSMMinPictures;
static NSHashTable *gSMBars;
static long long gEnvMode;
static UIView *gCard, *gPage, *gStage; static DMSMTitleBar *gBar; static UIWindow *gWin, *gDockWin;
static BOOL DMSMEngine(void) { return YES; }
static NSString *DMSMCardKey(UIView *card) { return card == gCard ? @"com.a|sceneID:1" : @"com.b|sceneID:1"; }
static UIView *DMSMPageViewOf(UIView *card) { return card == gCard ? gPage : nil; }
static BOOL DMSMCardGoesHome(UIView *card) { return NO; }
static BOOL DMSwitcherEnvOfView(UIView *v, long long *env) { *env = 0; return NO; }
static UIScreen *DMSnapScreenOf(UIView *v) { return [UIScreen mainScreen]; }
static int gFaded; static void DMSMFadeBar(DMSMTitleBar *bar) { gFaded++; }

// ---- SpringBoard's workspace: a request built at once or later, an application context that knows (or not) how to go without an animation
static NSString *gBadSig; static BOOL gLater; static void (^gHeldBuilder)(id); static id gCtx;
static BOOL DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return ![@(what) isEqualToString:gBadSig ?: @""]; }
static NSString *DMSMSigVoidBool(void) { return @""; }
static NSString *DMSMSigVoidObj(void) { return @""; }
static NSString *DMSMSigRequest(void) { return @""; }
static void DMSMAPIFail(NSString *what, NSString *why) { [gLog addObject:[NSString stringWithFormat:@"API %@ %@", what, why]]; }
static id DMCall(id obj, NSString *name) { SEL s = NSSelectorFromString(name); return [obj respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(obj, s) : nil; }
static BOOL DMSMEntityFlag(id e, NSString *name) { return e != nil; }
static int gOurs; static void DMSMCtxMarkOurs(id ctx) { gOurs++; }
static NSUInteger gSMRealHomeGen, gSMRealHomeAskedGen;
static BOOL gSMHomeOn = YES;
@interface SBHomeScreenEntity : NSObject
@end
@implementation SBHomeScreenEntity
+ (id)entity { static id e; return e ?: (e = [self new]); }
@end
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
@property (nonatomic, strong) id activatingEntity;
@property (nonatomic) BOOL animationDisabled;
@end
@implementation SBWorkspaceApplicationSceneTransitionContext
@end
@interface KRequest : NSObject
@end
@implementation KRequest
- (void)setEventLabel:(NSString *)l { }
- (void)modifyApplicationContext:(void (^)(id))block { gCtx = [SBWorkspaceApplicationSceneTransitionContext new]; block(gCtx); }
@end
@interface SBMainWorkspace : NSObject
@end
@implementation SBMainWorkspace
+ (id)sharedInstance { static id e; return e ?: (e = [self new]); }
- (BOOL)requestTransitionWithBuilder:(void (^)(id))b { gCtx = nil; if (gLater) gHeldBuilder = [b copy]; else b([KRequest new]); return YES; }
@end

// ---- what the last window's Genie needs
static BOOL gReady = YES, gFlies = YES; static int gFlights, gKept;
static BOOL MSBDGenieReady(void) { return gReady; }
static UIView *DMSMCardFor(NSString *key) { return gCard; }
static UIView *DMSMScreenRootOf(UIView *card) { return gStage; }
static UIWindow *DMSMDockWindowForPictures(void) { return gDockWin; }
static CGRect DMDockTargetFor(NSString *bundle, NSString **what) { return CGRectMake(600, 900, 60, 60); }
static int DMSMDockSideIn(UIView *root) { return 0; }
static BOOL MSBDGenieIn(UIView *w, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL)) { if (gFlies) gFlights++; return gFlies; }
static void DMSMKeepMinPicture(NSString *key, UIView *card, UIView *bar, CGRect cardR, CGRect barR, CGRect full, UIView *root) { gKept++; }

#include "gh-real.inc"
#ifndef GH_QUIET
static BOOL gSMHomeQuiet;   // (the code before the change)
#endif

static int gFails;
static void Check(BOOL ok, NSString *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static BOOL Fades(UIView *v) { for (NSString *k in v.layer.animationKeys) if ([k hasPrefix:@"opacity"]) return YES; return NO; }
static DMSMTitleBar *Bar(UIView *card, NSString *key) {
    DMSMTitleBar *b = [[DMSMTitleBar alloc] initWithFrame:CGRectMake(300, 200, 600, 30)];
    b.card = card; b.key = key; [gStage addSubview:b]; [gSMBars addObject:b];
    if (card) objc_setAssociatedObject(card, kSMBarKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return b;
}
static UIView *Setup(void) {   // a window whose picture grows out of the Dock, its card just laid out; the picture
    gMarks = [NSMutableSet set]; gLog = [NSMutableArray array];
    gSMGrowing = [NSMutableDictionary dictionary]; gSMMinPictures = [NSMutableDictionary dictionary]; gSMBars = [NSHashTable weakObjectsHashTable];
    gWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; gWin.hidden = NO; gDockWin = [[UIWindow alloc] initWithFrame:gWin.bounds];
    gStage = [[UIView alloc] initWithFrame:gWin.bounds]; [gWin addSubview:gStage];
    gCard = [[UIView alloc] initWithFrame:CGRectMake(300, 230, 600, 500)]; [gStage addSubview:gCard];
    gPage = [[UIView alloc] initWithFrame:gCard.bounds]; [gCard addSubview:gPage];
    gBar = Bar(gCard, @"com.a|sceneID:1");
    UIView *keep = [[UIView alloc] initWithFrame:CGRectMake(300, 200, 600, 530)];
    objc_setAssociatedObject(keep, &kSMHeldKey, [NSHashTable weakObjectsHashTable], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gStage addSubview:keep]; gSMGrowing[@"com.a|sceneID:1"] = keep;
    Spin(0.05);
    return keep;
}

int main(void) { @autoreleasepool {
    // ---- (2) the way back
    UIView *keep = Setup();
    [UIView animateWithDuration:0.5 animations:^{ DMSMHoldGrowingCard(gCard); }];   // (the card's layout runs inside Stage Manager's own animation)
    Check(gBar.alpha == 0.0 && gPage.alpha == 0.0, @"a window's picture grows: its title bar and its page are out of sight");
    Check(!Fades(gBar), @"... the title bar at once, also when the card is laid out inside an animation of Stage Manager's");
    Check(!Fades(gPage), @"... and the page too");
    Check([objc_getAssociatedObject(keep, &kSMHeldKey) containsObject:gBar] && [objc_getAssociatedObject(keep, &kSMHeldKey) containsObject:gPage], @"... both noted as held, so both are shown at the end");

    Setup();
    gBar.alpha = 0.0; gPage.alpha = 0.0;
    [UIView animateWithDuration:0.5 animations:^{ gBar.alpha = 1.0; gPage.alpha = 1.0; }];   // (shown again by somebody else's animation)
    BOOL faded = Fades(gBar) && Fades(gPage);
    DMSMHoldGrowingCard(gCard);
    Check(faded && gBar.alpha == 0.0 && !Fades(gBar), @"a title bar on its way to being shown is held as well, its fade ended");
    Check(gPage.alpha == 0.0 && Fades(gPage), @"... the page's own animations are SpringBoard's: left alone");

    keep = Setup();
    DMSMTitleBar *other = Bar(nil, @"com.b|sceneID:1"), *nameless = Bar(nil, nil);
    DMSMHoldGrowingCard(gCard); other.alpha = 0.3; nameless.alpha = 0.3;
    DMSMBarsForEnvironment(3);
    Check(gBar.alpha == 0.0, @"an event of the App Switcher while it grows: the title bar stays out of sight");
    Check(other.alpha == 1.0 && nameless.alpha == 1.0, @"... every other window's is shown, as before");
    [keep removeFromSuperview];
    DMSMBarsForEnvironment(3);
    Check(gBar.alpha == 1.0, @"... its picture gone with its window: shown again");

    // ---- (1) the last window: the Home Screen, with and without iPadOS's zoom
    Setup();
    gSMHomeQuiet = NO;
    Check(DMSMRequestRealHome(@"closed") && [gCtx activatingEntity] && ![gCtx animationDisabled], @"a Home of ours asks for the Home Screen with iPadOS's own animation");
    gSMHomeQuiet = YES;
    Check(DMSMRequestRealHome(@"minimized") && [gCtx activatingEntity] && [gCtx animationDisabled], @"the last window that goes as a Genie: the Home Screen without it");
    gLater = YES;
    BOOL asked = DMSMRequestRealHome(@"minimized"); gSMHomeQuiet = NO;
    if (gHeldBuilder) gHeldBuilder([KRequest new]);
    Check(asked && [gCtx activatingEntity] && [gCtx animationDisabled], @"... also when SpringBoard builds the request later");
    gSMHomeQuiet = NO; asked = DMSMRequestRealHome(@"closed"); gSMHomeQuiet = YES; if (gHeldBuilder) gHeldBuilder([KRequest new]); gSMHomeQuiet = NO;
    Check(asked && ![gCtx animationDisabled], @"... and an ordinary one built later keeps its animation");
    gLater = NO; gBadSig = @"setAnimationDisabled:"; gSMHomeQuiet = YES;
    Check(DMSMRequestRealHome(@"minimized") && [gCtx activatingEntity] && ![gCtx animationDisabled], @"... of another type on some iPadOS: not called, the Home Screen comes all the same");
    gSMHomeQuiet = NO; gBadSig = nil;

#ifdef GH_QUIET
    Setup(); gFlights = gKept = 0;
    BOOL yes = DMSMFlyHomeAsGenie(@"com.a|sceneID:1");
    Check(yes && gFlights == 1 && gKept == 1 && gCard.alpha == 0.0, @"the last window flies as a Genie: the Home Screen may come without the zoom");
    Setup(); gFlights = 0; gFlies = NO; yes = DMSMFlyHomeAsGenie(@"com.a|sceneID:1"); gFlies = YES;
    Check(!yes && gCard.alpha == 1.0 && !gDockWin.subviews.count, @"no Genie possible: iPadOS's zoom stays, the window untouched");
    Setup(); gFlights = 0; gReady = NO; yes = DMSMFlyHomeAsGenie(@"com.a|sceneID:1"); gReady = YES;
    Check(!yes && !gFlights && gCard.alpha == 1.0, @"the Genie at rest: the same");
    Setup(); gFlights = 0; gSMHomeOn = NO; yes = DMSMFlyHomeAsGenie(@"com.a|sceneID:1"); gSMHomeOn = YES;
    Check(!yes && !gFlights && gCard.alpha == 1.0, @"the Home Screen reached by a press only (no request of ours): the same, not both at once");
#else
    Check(NO, @"the last window's Genie does not know whether the Home Screen can come without iPadOS's zoom");
#endif
    printf("%s\n", gFails ? "SOME FAILED" : "ALL PASS");
    return gFails ? 1 : 0;
} }
