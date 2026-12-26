// test-tvturn.m -- see test-tvturn.sh. Rotation of an extended display on iPadOS 16 to 18: SpringBoard's real code (statusbar/TVTurn.h with
// statusbar/DisplayPrefs.h and the rules in common/) on stand-ins of SpringBoard's display controller, the configuration's builder, the display's root
// windows, its arrangement, its lock screen and UIKit, against a scratch displays domain. The stand-ins do what iPadOS 16.6 does (measured there): the display's
// size is worked out when it connects and when SpringBoard is asked for all transforms again, not at an update of its picture; each time for the size shown and
// then for one more; the screen's nativeBounds stay the panel's; the window for the edge gestures keeps the size it was made with; SpringBoard's own scene
// keeps its size too until the display's controller is asked for an update of its picture; windows get the room of a lying display, whichever way it stands. Two
// runs: "first" and, on the same domain, "respring", there with the window sizes as iPadOS 18 asks for them. The clock of the question runs ten times as fast.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <spawn.h>
#include <signal.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../common/DisplayPrefs.h"
#undef MSBD_DISP_NOTIFY
#define MSBD_DISP_NOTIFY MSBD_DISP_DOMAIN ".note"   // (a note is one for the whole Mac: this run has its own)
#define MSBD_DISP_MODULE_TU 1
#define MSHookMessageEx THook
#define CACurrentMediaTime TClock
static double TClock(void) { static double z; double n = CFAbsoluteTimeGetCurrent(); if (!z) z = n; return 1000 + (n - z) * 10; }
static void THook(Class c, SEL s, IMP new, IMP *old) { Method m = class_getInstanceMethod(c, s); *old = method_setImplementation(m, new); }
enum { UIInterfaceOrientationPortrait = 1, UIInterfaceOrientationPortraitUpsideDown = 2, UIInterfaceOrientationLandscapeRight = 3, UIInterfaceOrientationLandscapeLeft = 4 };

// ---- UIKit stand-ins ----
@class UIWindowScene;
@interface TSpace : NSObject
@property (nonatomic) CGRect bounds;
@end
@implementation TSpace
@end
@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds, nativeBounds;
@property (nonatomic) CGFloat scale;
@property (nonatomic, strong) id displayConfiguration;
@property (nonatomic, strong) TSpace *fixedCoordinateSpace;
+ (NSArray<UIScreen *> *)screens;
+ (UIScreen *)mainScreen;
@end
@interface UIScene : NSObject
@end
@interface UIWindowScene : UIScene
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic, strong) TSpace *coordinateSpace;
@end
@interface UIColor : NSObject
+ (UIColor *)blackColor;
@end
@interface UIView : NSObject
@property (nonatomic, strong) id window;
@property (nonatomic) double alpha;
@property (nonatomic) BOOL hidden;
@property (nonatomic, strong) UIColor *backgroundColor;
@property (nonatomic, weak) UIView *superview;
+ (void)animateWithDuration:(double)d animations:(void (^)(void))a completion:(void (^)(BOOL))c;
@end
@interface UIControl : UIView
@end
@interface UILabel : UIView
@property (nonatomic, copy) NSString *text;
@end
@interface UIEvent : NSObject
@end
@interface UIWindow : UIView
@property (nonatomic, strong) UIWindowScene *windowScene;
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic) CGRect bounds, frame;
+ (NSArray<UIWindow *> *)allWindowsIncludingInternalWindows:(BOOL)a onlyVisibleWindows:(BOOL)b;
@end
@interface SBDisplayManager : NSObject { @public NSDictionary *_identityToControllerMap; NSMutableDictionary *_rootIdentityToDisplayArrangementItems; }
- (void)_setDisplayArrangementItem:(id)i forDisplay:(id)d;
- (void)updateTransformsWithCompletion:(void (^)(void))done;
@end
@interface UIApplication : NSObject
+ (UIApplication *)sharedApplication;
@property (nonatomic, strong) NSSet<UIScene *> *connectedScenes;
@property (nonatomic, strong) SBDisplayManager *displayManager;
@end
static NSString *const UIScreenDidConnectNotification = @"UIScreenDidConnectNotification", *const UIScreenDidDisconnectNotification = @"UIScreenDidDisconnectNotification";
static NSString *const UISceneWillConnectNotification = @"UISceneWillConnectNotification", *const UISceneDidDisconnectNotification = @"UISceneDidDisconnectNotification", *const UIScreenModeDidChangeNotification = @"UIScreenModeDidChangeNotification";
static NSMutableArray<UIScreen *> *gScreens; static UIScreen *gMainScreen; static NSMutableArray *gCADs; static NSMutableSet<UIScene *> *gScenes; static NSMutableArray<UIWindow *> *gWindows;
@implementation UIScreen
+ (NSArray<UIScreen *> *)screens { return [gScreens copy]; }
+ (UIScreen *)mainScreen { return gMainScreen; }
@end
@implementation UIScene
@end
@implementation UIWindowScene
@end
@implementation UIColor
+ (UIColor *)blackColor { return [UIColor new]; }
@end
@implementation UIView
+ (void)animateWithDuration:(double)d animations:(void (^)(void))a completion:(void (^)(BOOL))c { a(); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ c(YES); }); }
@end
@implementation UIControl
@end
@implementation UILabel
@end
@implementation UIEvent
@end
@implementation UIWindow
- (void)setFrame:(CGRect)f { _frame = f; _bounds = CGRectMake(0, 0, f.size.width, f.size.height); }
+ (NSArray<UIWindow *> *)allWindowsIncludingInternalWindows:(BOOL)a onlyVisibleWindows:(BOOL)b { return [gWindows copy]; }
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [UIApplication new]; a.connectedScenes = [gScenes copy]; return a; }
@end

// ---- FrontBoard's display configuration and CoreAnimation's CADisplay, as read (test-displayrelink.m's) ----
@interface FBSDisplayConfiguration : NSObject
@property (nonatomic, copy) NSString *hardwareIdentifier, *deviceName, *name;
@property (nonatomic, getter=isExternal) BOOL external;
@property (nonatomic, strong) id identity;
@property (nonatomic) CGSize pixelSize;
@property (nonatomic) CGRect _nativeBounds;
@end
#define TConfig FBSDisplayConfiguration   // (its real name: the part looks at its types)
@implementation TConfig
@synthesize _nativeBounds = __nativeBounds;
@end
@interface TMode : NSObject
@property (nonatomic) unsigned long width, height;
@end
@implementation TMode
@end
// (a display as CoreAnimation lists it; CADisplay's own +displays answers these: QuartzCore is loaded on the Mac too, TInstallDisplays)
@interface TCADisplay : NSObject
@property (nonatomic, copy) NSString *uniqueId, *deviceName, *name, *productName;
@property (nonatomic, strong) TMode *currentMode, *preferredMode;
@property (nonatomic, strong) NSArray *availableModes;
@property (nonatomic, getter=isOverscanned) BOOL overscanned;
@end
@implementation TCADisplay
@end
static void TInstallDisplays(void) {
    IMP imp = imp_implementationWithBlock(^NSArray *(id me) { return [gCADs copy]; });
    Class c = objc_getClass("CADisplay");
    if (!c) { c = objc_allocateClassPair([NSObject class], "CADisplay", 0); objc_registerClassPair(c); }
    Method m = class_getClassMethod(c, @selector(displays));
    if (m) method_setImplementation(m, imp); else class_addMethod(object_getClass(c), @selector(displays), imp, "@16@0:8");
}
// ---- SpringBoard's own parts, with the types iPadOS 16.6 has ----
static NSMutableArray<NSString *> *gSaid;   // each size the builder was told, and how black the display was then
static UIWindow *gBlack;
@interface FBSDisplayConfigurationBuilder : NSObject
@property (nonatomic) CGSize pixels;
@property (nonatomic) CGRect native, points;
- (void)setPixelSize:(CGSize)p nativeBounds:(CGRect)n bounds:(CGRect)b;
@end
@implementation FBSDisplayConfigurationBuilder
- (void)setPixelSize:(CGSize)p nativeBounds:(CGRect)n bounds:(CGRect)b { _pixels = p; _native = n; _points = b; [gSaid addObject:[NSString stringWithFormat:@"%.0fx%.0f in %.0fx%.0f at %.0f,%.0f%s", n.size.width, n.size.height, p.width, p.height, n.origin.x, n.origin.y, gBlack.alpha == 1 && !gBlack.hidden ? " black" : ""]]; }
@end
@interface _UIRootWindow : UIWindow { CGAffineTransform _t; }
- (void)_configureRootLayer:(id)a sceneTransformLayer:(id)b transformLayer:(id)c;
- (void)_setAdditionalRootLayerAffineTransform:(CGAffineTransform)t;
- (CGAffineTransform)_additionalRootLayerAffineTransform;
@end
@implementation _UIRootWindow
- (instancetype)init { if ((self = [super init])) _t = CGAffineTransformIdentity; return self; }
- (void)_configureRootLayer:(id)a sceneTransformLayer:(id)b transformLayer:(id)c {}
- (void)_setAdditionalRootLayerAffineTransform:(CGAffineTransform)t { _t = t; }
- (CGAffineTransform)_additionalRootLayerAffineTransform { return _t; }
@end
@interface _UISystemGestureWindow : _UIRootWindow
@end
@implementation _UISystemGestureWindow
@end
@interface SBSceneHostingDisplayController : NSObject { @public TConfig *_currentConfiguration; UIScreen *screen; _UIRootWindow *root, *edges; BOOL away; }   // (away: the one for an app's own picture, not in control while the TV is a desktop)
- (void)transformDisplayConfiguration:(id)c withBuilder:(id)b;
- (void)requestUpdate:(NSUInteger)what;
- (void)sizes;
@end
static double gLate = 0.05;   // (how long SpringBoard takes to lay its scene out again)
static double gInset; static BOOL gSecond;   // (a TV that cuts its edges off: iPadOS leaves them free)
@implementation SBSceneHostingDisplayController
- (void)transformDisplayConfiguration:(id)c withBuilder:(id)b {
    if (gSecond) { [b setPixelSize:CGSizeMake(1920, 1080) nativeBounds:CGRectMake(0, 0, 1920, 1080) bounds:CGRectMake(0, 0, 1920, 1080)]; return; }
    CGRect n = CGRectMake(gInset, gInset, 3840 - 2 * gInset, 2160 - 2 * gInset); [b setPixelSize:CGSizeMake(3840, 2160) nativeBounds:n bounds:CGRectMake(0, 0, n.size.width / 2, n.size.height / 2)]; }
- (void)requestUpdate:(NSUInteger)what {   // (bit 1: its picture worked out again, the sizes first, then its scene)
    if (!(what & 2) || away) return;
    [[UIApplication sharedApplication].displayManager updateTransformsWithCompletion:^{ UIScreen *s = self->screen; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(gLate * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        for (id c in gScenes) if ([c isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)c).screen == s) ((UIWindowScene *)c).coordinateSpace.bounds = s.bounds; }); }];
}
- (void)sizes {
    FBSDisplayConfigurationBuilder *b = [FBSDisplayConfigurationBuilder new]; [self transformDisplayConfiguration:_currentConfiguration withBuilder:b];
    BOOL new = !CGRectEqualToRect(b.points, screen.bounds); screen.bounds = b.points; screen.nativeBounds = CGRectMake(0, 0, b.pixels.width, b.pixels.height); screen.scale = 2; _currentConfiguration.pixelSize = b.pixels; _currentConfiguration._nativeBounds = b.native;
    gSecond = YES; [self transformDisplayConfiguration:_currentConfiguration withBuilder:[FBSDisplayConfigurationBuilder new]]; gSecond = NO; [gSaid removeLastObject];
    root.frame = b.points; if (!edges.bounds.size.width) edges.frame = b.points; [edges _configureRootLayer:nil sceneTransformLayer:nil transformLayer:nil]; [root _configureRootLayer:nil sceneTransformLayer:nil transformLayer:nil];
    if (new) [[NSNotificationCenter defaultCenter] postNotificationName:UIScreenModeDidChangeNotification object:screen];
}
@end
// How SpringBoard makes room for windows: the longer side of every display but the iPad's own is its width.
static CGRect TLying(UIWindowScene *w) { CGSize b = w.screen.bounds.size; return w.screen == gMainScreen ? w.screen.bounds : CGRectMake(0, 0, MAX(b.width, b.height), MIN(b.width, b.height)); }
@interface SBSwitcherChamoisSettings : NSObject
- (id)layoutAttributesForWindowScene:(UIWindowScene *)w;
- (id)layoutAttributesForContainerBounds:(CGRect)room nativeContainerReferencePixelBounds:(CGRect)native interfaceOrientation:(long long)o floatingDockHeight:(double)dock statusBarHeight:(double)bar requiresFullScreen:(BOOL)a prefersStripHidden:(BOOL)b prefersDockHidden:(BOOL)c isEmbeddedDisplay:(BOOL)d;
@end
static BOOL gNewer;   // (iPadOS 17's and 18's way)
@interface SBSwitcherChamoisSettings (Newer)
- (id)layoutAttributesForContainerBounds:(CGRect)room nativeContainerReferencePixelBounds:(CGRect)native interfaceOrientation:(long long)o floatingDockHeight:(double)dock statusBarHeight:(double)bar requiresFullScreen:(BOOL)a prefersStripHidden:(BOOL)b prefersDockHidden:(BOOL)c isEmbeddedDisplay:(BOOL)d isAutoLayoutEnabled:(BOOL)e isAdditiveModelEnabled:(BOOL)f;
@end
@implementation SBSwitcherChamoisSettings
- (id)layoutAttributesForContainerBounds:(CGRect)room nativeContainerReferencePixelBounds:(CGRect)native interfaceOrientation:(long long)o floatingDockHeight:(double)dock statusBarHeight:(double)bar requiresFullScreen:(BOOL)a prefersStripHidden:(BOOL)b prefersDockHidden:(BOOL)c isEmbeddedDisplay:(BOOL)d {
    return [NSString stringWithFormat:@"%.0fx%.0f %.0fx%.0f %lld %.0f %.0f %d%d%d%d", room.size.width, room.size.height, native.size.width, native.size.height, o, dock, bar, a, b, c, d]; }
- (id)layoutAttributesForWindowScene:(UIWindowScene *)w {
    BOOL pad = w.screen == gMainScreen; CGRect n = w.screen.nativeBounds;
    return gNewer ? [self layoutAttributesForContainerBounds:TLying(w) nativeContainerReferencePixelBounds:n interfaceOrientation:1 floatingDockHeight:70 statusBarHeight:24 requiresFullScreen:NO prefersStripHidden:YES prefersDockHidden:NO isEmbeddedDisplay:pad isAutoLayoutEnabled:YES isAdditiveModelEnabled:NO]
        : [self layoutAttributesForContainerBounds:TLying(w) nativeContainerReferencePixelBounds:n interfaceOrientation:1 floatingDockHeight:70 statusBarHeight:24 requiresFullScreen:NO prefersStripHidden:YES prefersDockHidden:NO isEmbeddedDisplay:pad];
}
@end
@interface SBDisplayItemLayoutAttributesCalculator : NSObject
- (CGRect)frameForLayoutRole:(long long)r inAppLayout:(id)l containerBounds:(CGRect)room containerOrientation:(long long)o chamoisLayoutAttributes:(id)c floatingDockHeight:(double)d screenScale:(double)s isChamoisWindowingUIEnabled:(BOOL)a prefersStripHidden:(BOOL)b prefersDockHidden:(BOOL)e;
@end
@interface SBDisplayItemLayoutAttributesCalculator (Newer)
- (CGRect)_containerBoundsForWindowScene:(id)w containerOrientation:(long long)o;
@end
@implementation SBDisplayItemLayoutAttributesCalculator
- (CGRect)frameForLayoutRole:(long long)r inAppLayout:(id)l containerBounds:(CGRect)room containerOrientation:(long long)o chamoisLayoutAttributes:(id)c floatingDockHeight:(double)d screenScale:(double)s isChamoisWindowingUIEnabled:(BOOL)a prefersStripHidden:(BOOL)b prefersDockHidden:(BOOL)e {
    return r == 1 && [l isEqual:@"apps"] && [c isKindOfClass:[NSString class]] && d == 70 && s == 2 && a && b && !e ? CGRectMake(o, 0, room.size.width, room.size.height) : CGRectZero; }
- (CGRect)frameIn:(UIWindowScene *)w { return [self frameForLayoutRole:1 inAppLayout:@"apps" containerBounds:gNewer ? [self _containerBoundsForWindowScene:w containerOrientation:3] : TLying(w) containerOrientation:3
    chamoisLayoutAttributes:@"" floatingDockHeight:70 screenScale:2 isChamoisWindowingUIEnabled:YES prefersStripHidden:YES prefersDockHidden:NO]; }
@end
static id TNewLimits(id self, SEL _cmd, CGRect room, CGRect native, long long o, double dock, double bar, BOOL a, BOOL b, BOOL c, BOOL d, BOOL e, BOOL f) {
    return [NSString stringWithFormat:@"%.0fx%.0f %.0fx%.0f %lld %.0f %.0f %d%d%d%d%d%d", room.size.width, room.size.height, native.size.width, native.size.height, o, dock, bar, a, b, c, d, e, f]; }
static CGRect TNewRoom(id self, SEL _cmd, id w, long long o) { return o == 3 ? TLying(w) : CGRectZero; }
static void TNewer(void) {   // (the newer systems: one more method for the room, two more words for the limits)
    char t[200]; const char *R = "{CGRect={CGPoint=dd}{CGSize=dd}}", *B = @encode(BOOL); Class c = [SBSwitcherChamoisSettings class]; gNewer = YES;
    snprintf(t, sizeof t, "@@:%s%sqdd%s%s%s%s%s%s", R, R, B, B, B, B, B, B); class_addMethod(c, @selector(layoutAttributesForContainerBounds:nativeContainerReferencePixelBounds:interfaceOrientation:floatingDockHeight:statusBarHeight:requiresFullScreen:prefersStripHidden:prefersDockHidden:isEmbeddedDisplay:isAutoLayoutEnabled:isAdditiveModelEnabled:), (IMP)TNewLimits, t);
    snprintf(t, sizeof t, "%s@:@q", R); class_addMethod([SBDisplayItemLayoutAttributesCalculator class], @selector(_containerBoundsForWindowScene:containerOrientation:), (IMP)TNewRoom, t);
}
static double gToldOffset; static BOOL gStuck; static int gAskedSizes;   // (a SpringBoard that does not work the sizes out again; how often it was asked)
@interface BKSDisplayArrangementItem : NSObject
- (instancetype)initWithDisplayUUID:(id)a relativeToDisplayUUID:(id)b alongEdge:(uint32_t)e atOffset:(double)o;
@end
@implementation BKSDisplayArrangementItem
- (instancetype)initWithDisplayUUID:(id)a relativeToDisplayUUID:(id)b alongEdge:(uint32_t)e atOffset:(double)o { if ((self = [super init])) gToldOffset = o; return self; }
@end
@implementation SBDisplayManager
- (void)updateTransformsWithCompletion:(void (^)(void))done { gAskedSizes++; if (gStuck) return; for (SBSceneHostingDisplayController *c in _identityToControllerMap.allValues) if (!c->away) [c sizes]; dispatch_async(dispatch_get_main_queue(), ^{ done(); }); }
- (void)_setDisplayArrangementItem:(id)i forDisplay:(id)d {
    if (!i) { [_rootIdentityToDisplayArrangementItems removeObjectForKey:d]; return; }
    _rootIdentityToDisplayArrangementItems[d] = i; (void)[[BKSDisplayArrangementItem alloc] initWithDisplayUUID:d relativeToDisplayUUID:nil alongEdge:1 atOffset:40];   // (above the iPad, 40 points along)
}
@end

// ---- what the module has around the part ----
static BOOL gLocked;
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
@end
@implementation SBLockScreenManager
+ (instancetype)sharedInstance { static SBLockScreenManager *m; if (!m) m = [self new]; return m; }
- (BOOL)isUILocked { return gLocked; }
@end
static BOOL gDMInCtor;
static void TLog(NSString *s) { if (getenv("TURN_LOG")) printf("   log: %s\n", s.UTF8String); }
#define DMLog(...) TLog(__VA_ARGS__)
#define DM_FEATURE_MARK(x) do {} while (0)
long DMRealInterfaceOrientation(void) { return UIInterfaceOrientationPortrait; }
#include "../statusbar/DisplayPrefs.h"
static UIView *gOverlay; static int gCards; static void (^gAnswer)(BOOL);
static void DMCloseOverlay(void) { gOverlay.superview = nil; gOverlay = nil; }
static BOOL gCover; static BOOL DMCoverSheetShown(void) { return gCover; }   // (the Lock Screen of an iPad without a passcode: down, and not "locked")
static BOOL DMKeepCardMayShow(void) { return !gLocked && !gCover; }
static int gGated; static void MSBDCoreGateTimer(NSTimer *t) { gGated++; }   // (SpringBoard's screen off: the timer waits)
static UIControl *DMKeepCard(NSString *question, UILabel **line, void (^answer)(BOOL)) { UIControl *c = [UIControl new]; static UIView *host; if (!host) host = [UIView new]; c.superview = host; *line = [UILabel new]; gOverlay = c; gAnswer = answer; gCards++; return c; }
typedef struct { const char *cls; IMP hit, move; const char *tag; } DMSceneLayerKind;
static UIWindowScene *DMSceneLayerSceneOf(UIScreen *s) { for (id c in gScenes) if ([c isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)c).screen == s) return c; return nil; }
static UIWindow *DMSceneLayer(UIScreen *s, NSString *role, double level, DMSceneLayerKind k, id gone) { if (!gBlack) { gBlack = [UIWindow new]; gBlack.hidden = YES; gBlack.windowScene = DMSceneLayerSceneOf(s); } return gBlack; }
#include "../statusbar/TVTurn.h"

// ---- the test ----
static int gBad;
static void Check(BOOL ok, NSString *what) { if (!ok) gBad++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSDictionary *All(void) { CFPreferencesSynchronize(CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); return CFBridgingRelease(CFPreferencesCopyMultiple(NULL, CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); }
static id Kept(NSString *key) { for (NSString *k in All()) if ([k hasSuffix:[@"/disp/" stringByAppendingString:key]]) return All()[k]; return nil; }
static void Ask(int turn) {   // (as Settings' row does)
    MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_ASK_KEY, @(turn), NO, nil);
}
static SBSceneHostingDisplayController *gTV;
@interface TMap : NSObject { @public NSArray *all; }   // (iPadOS keeps two for a TV, in no order: here the wrong one comes first)
@end
@implementation TMap
- (NSEnumerator *)objectEnumerator { return all.objectEnumerator; }
- (NSArray *)allValues { return all; }
@end
static void Unplug(void) {
    gTV = nil; [UIApplication sharedApplication].displayManager->_identityToControllerMap = @{}; [[UIApplication sharedApplication].displayManager->_rootIdentityToDisplayArrangementItems removeAllObjects];
    TCADisplay *lcd = [TCADisplay new]; lcd.deviceName = @"primary"; lcd.name = @"LCD"; gCADs = [NSMutableArray arrayWithObject:lcd]; gScreens = [NSMutableArray arrayWithObject:gMainScreen]; gScenes = [NSMutableSet set]; gWindows = [NSMutableArray array]; gBlack = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:UIScreenDidDisconnectNotification object:nil];
}
static NSString *Plug(NSString *uid) {   // -> the first size SpringBoard's builder was told for it (before there is a screen)
    TCADisplay *cad = [TCADisplay new]; cad.uniqueId = uid; cad.deviceName = @"external-0"; cad.name = @"TVOut"; cad.productName = @"TV"; TMode *m = [TMode new]; m.width = 3840; m.height = 2160; cad.currentMode = cad.preferredMode = m;
    NSMutableArray *modes = [NSMutableArray array]; for (int i = 0; i < 30; i++) [modes addObject:[TMode new]]; cad.availableModes = modes; [gCADs addObject:cad];
    TConfig *c = [TConfig new]; c.hardwareIdentifier = uid; c.deviceName = @"external-0"; c.name = @"TVOut"; c.external = YES;
    gTV = [SBSceneHostingDisplayController new]; gTV->_currentConfiguration = c; gSaid = [NSMutableArray array]; UIScreen *s = [UIScreen new]; s.displayConfiguration = c; gTV->screen = s; gTV->root = [_UIRootWindow new]; gTV->root.screen = s; [gWindows addObject:gTV->root]; gTV->edges = [_UISystemGestureWindow new]; gTV->edges.screen = s; [gWindows addObject:gTV->edges];
    [gTV sizes]; NSString *first = gSaid.firstObject;
    [gScreens addObject:s]; UIWindowScene *sc = [UIWindowScene new]; sc.screen = s; sc.coordinateSpace = [TSpace new]; sc.coordinateSpace.bounds = s.bounds; [gScenes addObject:sc]; SBDisplayManager *dm = [UIApplication sharedApplication].displayManager; SBSceneHostingDisplayController *other = [SBSceneHostingDisplayController new]; other->away = YES; other->_currentConfiguration = c; TMap *map = [TMap new]; map->all = @[other, gTV]; dm->_identityToControllerMap = (NSDictionary *)map; [dm _setDisplayArrangementItem:@"item" forDisplay:uid];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIScreenDidConnectNotification object:s]; return first;
}
static NSString *Room(UIScreen *s) {   // the room SpringBoard gives windows on a screen: its scene, their limits, the frame of one that fills it
    UIWindowScene *w = DMSceneLayerSceneOf(s); if (!w) { w = [UIWindowScene new]; w.screen = s; w.coordinateSpace = [TSpace new]; w.coordinateSpace.bounds = s.bounds; }
    CGRect f = [[SBDisplayItemLayoutAttributesCalculator new] frameIn:w]; CGSize b = w.coordinateSpace.bounds.size;
    return [NSString stringWithFormat:@"%.0fx%.0f | %@ | %.0f %.0fx%.0f", b.width, b.height, [[SBSwitcherChamoisSettings new] layoutAttributesForWindowScene:w], f.origin.x, f.size.width, f.size.height];
}
static BOOL RoomIs(void) {   // the turned display's scene has its size, and windows can be as large as it is
    CGSize b = gTV->screen.bounds.size, n = gTV->screen.nativeBounds.size; NSString *z = [NSString stringWithFormat:@"%.0fx%.0f", b.width, b.height];
    return [Room(gTV->screen) isEqualToString:[NSString stringWithFormat:@"%@ | %@ %.0fx%.0f 1 70 24 %s | 3 %@", z, z, n.width, n.height, gNewer ? "010010" : "0100", z]];
}
static BOOL Is(int turn) {   // the display stands like this now: the size it is laid out for, and what turns it back into the panel
    if (!RoomIs()) { if (getenv("TURN_LOG")) printf("   room: %s\n", Room(gTV->screen).UTF8String); return NO; }
    MSBDTVMatrix m = turn ? MSBDTVRootMatrix(turn, MSBDTVUpright(turn) ? gInset : gInset, gInset, MSBDTVUpright(turn) ? 2160 - 2 * gInset : 3840 - 2 * gInset, MSBDTVUpright(turn) ? 3840 - 2 * gInset : 2160 - 2 * gInset) : (MSBDTVMatrix){ 1, 0, 0, 1, 0, 0 };
    CGAffineTransform t = [gTV->root _additionalRootLayerAffineTransform]; BOOL up = gTV->screen.bounds.size.height > gTV->screen.bounds.size.width;
    CGAffineTransform want = CGAffineTransformMake(m.a, m.b, m.c, m.d, m.tx, m.ty);
    return up == MSBDTVUpright(turn) && CGAffineTransformEqualToTransform(t, want) && CGAffineTransformEqualToTransform([gTV->edges _additionalRootLayerAffineTransform], want) && CGSizeEqualToSize(gTV->edges.bounds.size, gTV->screen.bounds.size);
}
static void Say(const char *word, uint64_t w) { static NSMutableDictionary *t; if (!t) t = [NSMutableDictionary dictionary]; int k = [t[@(word)] intValue]; if (!t[@(word)]) { notify_register_check(word, &k); t[@(word)] = @(k); } notify_set_state(k, w); notify_post(word); }
static uint64_t Word(const char *n) { int t; uint64_t w = 0; if (notify_register_check(n, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &w); notify_cancel(t); } return w; }
static void Start(void) {
    gMainScreen = [UIScreen new]; gMainScreen.bounds = CGRectMake(0, 0, 834, 1194); gMainScreen.scale = 2; gMainScreen.nativeBounds = CGRectMake(0, 0, 1668, 2388); gMainScreen.fixedCoordinateSpace = [TSpace new]; gMainScreen.fixedCoordinateSpace.bounds = gMainScreen.bounds;
    TConfig *c = [TConfig new]; c.deviceName = @"primary"; c.name = @"LCD"; gMainScreen.displayConfiguration = c; SBDisplayManager *dm = [SBDisplayManager new]; dm->_rootIdentityToDisplayArrangementItems = [NSMutableDictionary dictionary]; [UIApplication sharedApplication].displayManager = dm;
    TInstallDisplays(); Unplug(); gDMInCtor = YES; DMDispInit(); gDMInCtor = NO;
}
static int First(void) {
    Start(); gInset = 0; BOOL on2 = NO; int cards = 0;
    NSString *f = Plug(@"520-A"); Spin(2.6);
    Check([f isEqualToString:@"3840x2160 in 3840x2160 at 0,0"] && Is(0) && gToldOffset == 40, @"a display never turned: laid out as built, its place told as it is");
    Check(!o_DMTurnTransform && !o_DMTurnSize && !o_DMTurnRoot && !o_DMTurnArrange && !Word(MSBD_TURN_PLAN), @"  ... and nothing of iPadOS's is hooked, nothing told to the pointer");
    gSaid = [NSMutableArray array]; Ask(1); Spin(2.2);
    Check(Is(1) && [gSaid.lastObject hasPrefix:@"2160x3840 in 3840x2160"], @"90 chosen: laid out for the upright size, each root window turned back into the panel, the panel's own size untouched");
    Check(gSaid.count && [gSaid.firstObject hasSuffix:@"black"] && gBlack.alpha == 0, @"  ... it changed while the display was black, and the picture is back");
    Check(gCards == 1 && gOverlay && !Kept(@"turn") && !Kept(@"turnRequest") && Kept(@"turnTry"), @"  ... the question stands; nothing kept yet, only a trial written down");
    MSBDTurnPlan p = MSBDTurnPlanOf(Word(MSBD_TURN_PLAN), Word(MSBD_TURN_PAD));
    Check(p.on && p.turn == 1 && p.cross.tvW == 1080 && p.cross.tvH == 1920 && p.cross.padW == 834 && p.cross.padH == 1194 && p.cross.side == MSBDCrossAbove && p.cross.offset == 40, @"  ... the pointer's part has the upright size and the place the user gave it");
    Check(gToldOffset == 40, @"  ... iPadOS keeps its own way over as long as the pointer's part has not said that it has the pointer");
    Say(MSBD_TURN_HERE, (uint64_t)getpid()); Spin(0.2);
    Check(gToldOffset > 5000, @"  ... once it has, iPadOS's own arrangement has the display out of reach");
    BOOL ran = Word(MSBD_TURN_RUN) == (uint64_t)getpid(); gLocked = YES; DMTVTurnFollow(@"locked"); BOOL off = !Word(MSBD_TURN_RUN); gLocked = NO; DMTVTurnFollow(@"unlocked");
    Check(ran && off && Word(MSBD_TURN_RUN) == (uint64_t)getpid(), @"  ... the program for the hand's motion is wanted, not while the iPad is locked, and again after");
    Spin(2.4);
    Check(Is(0) && !Kept(@"turn") && !Kept(@"turnTry") && !gOverlay && gToldOffset == 40, @"no answer for 15 s: Standard again, nothing kept, the question gone, the place told as it was");
    Check(!Word(MSBD_TURN_PLAN) && !Word(MSBD_TURN_RUN), @"  ... and the pointer is iPadOS's own again, no program wanted");
    gLate = 2; cards = gCards; Ask(1); Spin(1.7); BOOL dark = gBlack.alpha == 1 && !gBlack.hidden && gCards == cards; Spin(1.3); gLate = 0.05;
    Check(dark && Is(1) && gBlack.alpha == 0 && gCards == cards + 1, @"SpringBoard takes long to lay its desktop out again: black until it has, then the question"); gAnswer(NO); Spin(1.7);
    gLate = 2; cards = gCards; Ask(1); Spin(0.8); gLocked = YES; Spin(1.6); BOOL held = Is(1) && gCards == cards && !gOverlay; gLocked = NO; Spin(0.7); gLate = 0.05;
    Check(held && gCards == cards + 1 && gOverlay, @"  ... locked meanwhile: no question over the Lock Screen, it comes with the unlock (681)"); if (gOverlay) gAnswer(NO); Spin(1.7);
    Ask(3); Spin(2.0); void (^a)(BOOL) = gAnswer; a(NO); Spin(1.7);
    Check(Is(0) && !Kept(@"turn"), @"Revert: the same at once");
    Ask(3); Spin(2.0); a = gAnswer; a(YES); Spin(2.0);
    Check(Is(3) && [Kept(@"turn") isEqual:@3] && !Kept(@"turnTry") && !gOverlay, @"270 and Keep: it stays, and is kept for this display");
    NSString *pad = @"834x1194 | 834x1194 1668x2388 1 70 24 0101 | 3 834x1194"; BOOL own = [Room(gMainScreen) isEqualToString:pad]; gMainScreen.bounds = CGRectMake(0, 0, 1194, 834); own &= [Room(gMainScreen) isEqualToString:@"1194x834 | 1194x834 1668x2388 1 70 24 0101 | 3 1194x834"]; gMainScreen.bounds = CGRectMake(0, 0, 834, 1194);
    Check(own, @"  ... the iPad's own room for windows is left as it is, upright and lying");
    pid_t kid = 0; char *argv[] = { "/bin/sleep", "30", NULL }; posix_spawn(&kid, argv[0], NULL, NULL, argv, NULL); Say(MSBD_TURN_HERE, (uint64_t)kid); Spin(0.2); BOOL far = gToldOffset > 5000; kill(kid, SIGKILL); Spin(0.3);
    Check(kid > 0 && far && gToldOffset == 40, @"the pointer's process ends: iPadOS has its own way over back at once, the pointer is never shut in");
    [gTV->root _setAdditionalRootLayerAffineTransform:CGAffineTransformIdentity]; gTV->edges.frame = CGRectMake(0, 0, 1920, 1080); BOOL missed = !Is(3); DMTVTurnFollow(@"a window");
    Check(missed && Is(3), @"a window that missed the change: put right at the next occasion");
    Ask(1); Spin(0.12); Ask(2); Spin(3.0); on2 = Is(2); a = gAnswer; a(NO); Spin(1.8);
    Check(on2 && Is(3), @"another choice in the middle of a change: the last one counts, and Revert goes to the kept one");
    cards = gCards; Ask(1); Spin(0.45); Ask(0); Spin(0.15); Ask(2); for (int i = 0; i < 60 && gCards < cards + 2; i++) Spin(0.1);   // (the first change asks its own question, then the second)
    on2 = Is(2) && gOverlay && gCards == cards + 2; a = gAnswer; a(NO); Spin(1.8);
    Check(on2 && Is(3), @"  ... chosen while the display is dark for the change before: not lost, and of two the last");
    Ask(1); Spin(1.8); BOOL on = Is(1); Unplug(); Spin(1.2);
    Check(on && [Kept(@"turn") isEqual:@3] && !Kept(@"turnTry"), @"the cable pulled while a question stands: the kept turn stays the kept one");
    cards = gCards; f = Plug(@"520-B"); BOOL now = Is(3); Spin(0.8);
    Check([f hasPrefix:@"2160x3840"] && now && Is(3), @"plugged in again (the cable gives it a new id): upright from the first size on, no lying picture before");
    BOOL asked = gCards == cards + 1 && gOverlay; a = gAnswer; a(YES); Spin(0.8);
    Check(asked && Is(3) && [Kept(@"turn") isEqual:@3] && !gOverlay, @"  ... only its likeness says that it is the same one: asked again, and Keep keeps it");
    Unplug(); Spin(0.8); int gated = gGated; gLocked = YES; cards = gCards; Plug(@"520-L"); Spin(2.4); BOOL waits = gCards == cards && Is(3); gLocked = NO; DMTVTurnFollow(@"unlocked"); Spin(0.3); asked = gCards == cards + 1 && gOverlay;
    gLocked = YES; Spin(2.2); waits &= Is(3) && gOverlay; Check(gGated == gated + 1, @"  ... it waits for the unlock without a look while the screen is off (677)");
    DMCloseOverlay(); Spin(1.2); BOOL quiet = !gOverlay && gCards == cards + 1; gLocked = NO; Spin(0.8); Check(quiet && gOverlay && gCards == cards + 2, @"  ... put away with the screen it does not come back over the Lock Screen, and is there again after the unlock (677)");
    Unplug(); Spin(0.8);
    Check(waits && asked && [Kept(@"turn") isEqual:@3], @"  ... a locked iPad is asked once it is unlocked, its 15 s stand still while it is locked, and a pulled cable is no answer");
    Plug(@"520-M"); Spin(3.6);
    cards = gCards; DMTVTurnFollow(@"a setting"); Spin(0.4);
    Check(Is(0) && [Kept(@"turn") isEqual:@3] && gCards == cards && !gOverlay, @"  ... nobody answers: it stands as built while it is connected, is not asked again, and what was kept stays kept");
    Ask(3); Spin(2.0); on = Is(3) && gCards == cards + 1 && gOverlay; Spin(2.6);
    Check(on && Is(0) && [Kept(@"turn") isEqual:@3], @"  ... the same rotation chosen for it by hand: tried and asked as any other");
    Unplug(); Spin(0.8); cards = gCards; Plug(@"520-N"); on = Is(3); Spin(0.8); asked = gCards == cards + 1 && gOverlay; a = gAnswer; a(NO); Spin(1.6);
    Check(on && asked && Is(0) && !Kept(@"turn"), @"  ... gone and back: asked again; Revert is an answer, nothing is kept any more");
    Ask(3); Spin(2.0); a = gAnswer; a(YES); Spin(0.6); Unplug(); Spin(0.8); Plug(@"520-O"); Spin(3.6); on = Is(0) && [Kept(@"turn") isEqual:@3]; Ask(0); Spin(0.6);
    Check(on && Is(0) && !Kept(@"turn") && !gOverlay, @"  ... Standard chosen for one that stands so without an answer: nothing is kept any more");
    Ask(3); Spin(2.0); a = gAnswer; a(YES); Spin(0.6);
    gInset = 48; Unplug(); Spin(0.8); f = Plug(@"520-C"); Spin(0.8); a = gAnswer; a(YES); Spin(0.6);
    Check([f isEqualToString:@"2064x3744 in 3840x2160 at 48,48"] && Is(3), @"a TV that cuts its edges off: the free edges are kept, upright too"); gInset = 0; Unplug(); Spin(0.8); Plug(@"520-D"); Spin(0.6); a = gAnswer; a(YES); Spin(0.6);
    gStuck = YES; gAskedSizes = 0; MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_KEY, @1, NO, nil); Spin(11.0); int tries = gAskedSizes; for (int i = 0; i < 4; i++) { DMTVTurnFollow(@"another note"); Spin(1.5); } int later = gAskedSizes;
    gStuck = NO; MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_KEY, @3, NO, nil); Spin(0.6); MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_KEY, @1, NO, nil); Spin(2.0); on = Is(1); MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_KEY, @3, NO, nil); Spin(2.0);
    Check(tries == 3 && later == 3 && on && Is(3), @"a display that does not take its turn: black three times, not again at every later note; one that takes it later is turned");
    CFPreferencesSetValue(CFSTR(MSBD_DISP_MASTER_KEY), kCFBooleanFalse, CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); notify_post(MSBD_DISP_NOTIFY); Spin(2.0);
    Check(Is(0) && [Kept(@"turn") isEqual:@3], @"Display Settings switched off: the display stands as built, its choice waits");
    CFPreferencesSetValue(CFSTR(MSBD_DISP_MASTER_KEY), NULL, CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); notify_post(MSBD_DISP_NOTIFY); Spin(2.4);
    Check(Is(3), @"  ... switched on again: upright again");
    // left for the second run, as a crash in the middle of a question leaves them
    MSBDDispStoreWrite(@"u-520-A", "disp", MSBD_TV_TURN_TRY_KEY, @{ @"turn": @1, @"at": @((long)time(NULL)) }, NO, nil); CFPreferencesSetValue(CFSTR("u-520-A/disp/" MSBD_TV_TURN_ASK_KEY), (__bridge CFNumberRef)@2, CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return gBad != 0;
}
static int Respring(void) {
    Say(MSBD_TURN_RUN, 4242); Say(MSBD_TURN_PLAN, 1);   // (what a SpringBoard that crashed with a turned display had said)
    TNewer(); Start(); Check(!Kept(@"turnTry") && !Kept(@"turnRequest"), @"after a respring: a trial and a request from before are gone");
    Check(!Word(MSBD_TURN_RUN) && !Word(MSBD_TURN_PLAN), @"  ... and what the SpringBoard before had told the pointer is taken back");
    NSString *f = Plug(@"520-A"); BOOL now = Is(3); Spin(2.6);
    Check([f hasPrefix:@"2160x3840"] && now && Is(3) && !gCards, @"  ... the kept turn stands from the first size on, and nobody is asked again");
    Ask(0); Spin(2.0); if (gAnswer) gAnswer(YES); Spin(1.4);
    Check(Is(0) && !Kept(@"turn") && Word(MSBD_TURN_PLAN) == 0 && gToldOffset == 40, @"Standard and Keep: as built, nothing kept, the pointer iPadOS's own");
    return gBad != 0;
}
// What the second reader found: a change iPadOS does not take, a scene made anew or gone while the display is black, an iPad as large as the TV.
static BOOL Dark(void) { return gBlack && !gBlack.hidden && gBlack.alpha == 1; }
static int Refused(void) {
    Start(); Plug(@"520-A"); Spin(0.4);
    gStuck = YES; gAskedSizes = 0; Ask(1); Spin(5.4);
    Check(!gCards && !gOverlay && !Kept(@"turn") && !Kept(@"turnTry") && !gDMTurnTry && !Dark() && !gDMTurnGoing, @"iPadOS does not take a turn: no question about a picture that did not turn, nothing kept, the picture back");
    Check(gAskedSizes == 1, @"  ... and no second black for a display that stands as it did");
    gStuck = NO; Ask(3); Spin(2.0); if (gAnswer) gAnswer(YES); Spin(0.6); Unplug(); Spin(0.8); Plug(@"520-Q"); Spin(3.8); BOOL waits = Is(0) && [Kept(@"turn") isEqual:@3]; int cards = gCards;
    gStuck = YES; Ask(1); Spin(4.0); Check(waits && gCards == cards && [Kept(@"turn") isEqual:@3], @"  ... nor does it take away the kept turn of a display that nobody has answered for"); gStuck = NO; Unplug(); Spin(0.8);
    Plug(@"520-A"); Spin(0.8); BOOL on = Is(3); gLate = 2; Ask(0); Spin(1.5); BOOL before = Dark(); UIWindowScene *old = DMSceneLayerSceneOf(gTV->screen), *sc = [UIWindowScene new]; sc.screen = gTV->screen; sc.coordinateSpace = [TSpace new]; sc.coordinateSpace.bounds = old.coordinateSpace.bounds;
    [gScenes removeObject:old]; [gScenes addObject:sc]; gBlack = nil; Spin(0.25); BOOL still = Dark(); Spin(1.2); Check(on && before && still && Is(0) && !Dark(), @"the display's scene made anew while it is laid out: black all the time, then lit"); gLate = 0.05;
    if (gAnswer) gAnswer(NO); Spin(2.0); int took = gDMTurnTook; gDMTurnTook = 3; CGRect was = gTV->screen.bounds; gTV->screen.bounds = DMSceneLayerSceneOf(gTV->screen).coordinateSpace.bounds = CGRectMake(0, 0, 1920, 1080);
    BOOL early = DMTVTurnLaid(); gDMTurnTook = took; gTV->screen.bounds = DMSceneLayerSceneOf(gTV->screen).coordinateSpace.bounds = was; Check(took == 3 && !early && DMTVTurnLaid(), @"screen and scene both still lying is not laid out yet");
    CGRect mine = gMainScreen.bounds; gMainScreen.bounds = CGRectMake(0, 0, 1920, 1080); on = [Room(gMainScreen) hasSuffix:@"| 3 1920x1080"]; gMainScreen.bounds = mine;
    CGRect strip = CGRectMake(0, 0, 1194, 810); Check(on && CGRectEqualToRect(DMTVTurnRoom(strip), strip) && CGRectEqualToRect(DMTVTurnRoom(CGRectMake(0, 0, 1920, 1080)), CGRectMake(0, 0, 1080, 1920)), @"an iPad lying, as large as the TV: its own windows keep its own room, and so does any other room that is not the TV's");
    Ask(1); Spin(0.7); UIWindow *gone = gBlack; before = Dark(); int noAsk = gCards; Unplug(); gone.windowScene = nil; gone.hidden = YES; BOOL again = NO; for (int i = 0; i < 100; i++) { Spin(0.02); again |= !gone.hidden; }
    Check(before && !again && !gDMTurnGoing, @"pulled out while it is black: that window does not come back without its scene");
    Check(gCards == noAsk && !gOverlay, @"  ... and nobody is asked about the picture of a display that is gone (691)");
    return gBad != 0;
}
int main(int c, char **v) { @autoreleasepool { setvbuf(stdout, NULL, _IOLBF, 0); int rc = c > 1 && !strcmp(v[1], "respring") ? Respring() : c > 1 && !strcmp(v[1], "refused") ? Refused() : First(); return rc; } }
