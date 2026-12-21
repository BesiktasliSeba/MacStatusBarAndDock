// test-ccpaneladopt.m -- Control Center Mac panel adoption of Apple's module containers, run as built.
// test-ccpaneladopt.sh cuts DMCCPModuleID, DMCCPAdopt, DMCCPPickUpContainers, DMCCPDidAdd and DMCCPWillPresent out of the CCPanel.h section
// of statusbar/MSBDControlCenterToday.x into ccpaneladopt-gen.h, and this file provides UIKit / Apple grid stand-ins. A container Apple builds
// while Control Center is closed whose container view is not created yet cannot be adopted in didAdd (DMCCPAdopt finds no container view); at
// presentation DMCCPPickUpContainers adopts any un-adopted container held by Apple's grid (with fallback to overlay's grid getter when gCCPGrid
// is nil), lays the panel out, and schedules DMCCPSettleSoon for CCSupport size settling.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#import <objc/runtime.h>

static int fails = 0, checks = 0;
static void Expect(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- UIKit stand-ins -------------------------------------------------------------------------------------------------------------------------
@interface UIView : NSObject
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *subs;
@property (nonatomic) BOOL hidden;
@end
@implementation UIView
- (instancetype)init { if ((self = [super init])) _subs = [NSMutableArray array]; return self; }
- (NSArray<UIView *> *)subviews { return [_subs copy]; }
- (void)insertSubview:(UIView *)v atIndex:(NSUInteger)i {
    if (v.superview) [v.superview->_subs removeObjectIdenticalTo:v];
    if (i > _subs.count) i = _subs.count;
    [_subs insertObject:v atIndex:i]; v.superview = self;
}
- (void)addSubview:(UIView *)v { [self insertSubview:v atIndex:_subs.count]; }
- (void)removeFromSuperview { if (self.superview) [self.superview->_subs removeObjectIdenticalTo:self]; self.superview = nil; }
@end
@interface UIScrollView : UIView
@end
@implementation UIScrollView
@end
@interface UIViewController : NSObject
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, strong) NSMutableArray<UIViewController *> *kids;
@property (nonatomic, strong) UIView *viewIfLoaded;
@property (nonatomic, readonly) UIView *view;
@property (nonatomic) BOOL isViewLoaded;
@end
@implementation UIViewController
- (instancetype)init { if ((self = [super init])) _kids = [NSMutableArray array]; return self; }
- (UIView *)view { if (!_viewIfLoaded) { _viewIfLoaded = [UIView new]; _isViewLoaded = YES; } return _viewIfLoaded; }
- (NSArray<UIViewController *> *)childViewControllers { return [_kids copy]; }
- (void)willMoveToParentViewController:(UIViewController *)p { (void)p; }
- (void)removeFromParentViewController { if (self.parentViewController) [self.parentViewController->_kids removeObjectIdenticalTo:self]; self.parentViewController = nil; }
- (void)addChildViewController:(UIViewController *)c { if (c.parentViewController) [c.parentViewController->_kids removeObjectIdenticalTo:c]; [_kids addObject:c]; c.parentViewController = self; }
- (void)didMoveToParentViewController:(UIViewController *)p { (void)p; }
@end
@interface UIGestureRecognizer : NSObject
@end
@implementation UIGestureRecognizer
@end

// ---- Apple Control Center classes, by exact runtime names ------------------------------------------------------------------------------------
@interface CCUIContentModuleContainerViewController : UIViewController
@property (nonatomic, copy) NSString *moduleIdentifier;
@end
@implementation CCUIContentModuleContainerViewController
@end
@interface CCUIContentModuleContainerView : UIView
@end
@implementation CCUIContentModuleContainerView
@end
@interface CCUIModuleCollectionViewController : UIViewController {
@public
    NSMutableDictionary<NSString *, UIView *> *viewsById;
    UIView *home;
}
- (UIView *)moduleCollectionView;
- (UIView *)moduleViewForIdentifier:(NSString *)mid;
@end
@implementation CCUIModuleCollectionViewController
- (instancetype)init { if ((self = [super init])) { viewsById = [NSMutableDictionary dictionary]; home = [UIView new]; } return self; }
- (UIView *)moduleCollectionView { return home; }
- (UIView *)moduleViewForIdentifier:(NSString *)mid { return viewsById[mid]; }
@end
#define kDMCCPOverlay "CCUIModularControlCenterOverlayViewController"
#define kDMCCPGrid "CCUIModuleCollectionViewController"
#define kDMCCPContainerVC "CCUIContentModuleContainerViewController"
#define kDMCCPContainerView "CCUIContentModuleContainerView"
@interface CCUIModularControlCenterOverlayViewController : UIViewController
@property (nonatomic, strong) CCUIModuleCollectionViewController *moduleCollectionViewController;
@end
@implementation CCUIModularControlCenterOverlayViewController
@end

// ---- SpringBoard and panel stand-ins ---------------------------------------------------------------------------------------------------------
typedef struct { double lo, hi; } MSBDPanelSpan;
@class DMCCPStylePanel;
static CFTimeInterval CACurrentMediaTime(void) { return 1.0; }
static void DMLog(NSString *line) { (void)line; }
static BOOL DMCCTypes(id target, NSString *sel, const char *types) { (void)types; return target && [target respondsToSelector:NSSelectorFromString(sel)]; }
static id DMCCGet(id target, NSString *sel) { return DMCCTypes(target, sel, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(target, NSSelectorFromString(sel)) : nil; }
static int gLayoutCalls = 0;
static NSString *gLastLayoutWhy = nil;

static BOOL gCCPOn = YES;
static __weak UIViewController *gCCPOverlay, *gCCPGrid;
static UIViewController *gCCPVC;
static UIView *gCCPHost;
static DMCCPStylePanel *gCCPPanel;
static UIScrollView *gCCPScroll;
static NSMutableDictionary<NSString *, UIView *> *gCCPContainers;
static NSMapTable<UIViewController *, NSString *> *gCCPByVC;
static NSMapTable<NSString *, UIViewController *> *gCCPVCOf;
static NSMutableArray<NSString *> *gCCPOrder;
static NSMutableArray<id> *gCCPTiles;
static NSHashTable<UIGestureRecognizer *> *gCCPBlocking;
static BOOL gCCPHaveBlocking = NO;
static NSMutableArray *gCCPAppleKeeps;
static double gCCPBuildMs = 0;
static int gCCPEngine = 0;
static BOOL gCCPSensorDue = NO, gCCPHaveSensor = NO, gCCPLocked = NO;
static NSString *gCCPLaidSizes = @"";
static MSBDPanelSpan gCCPLaidSpan = { 0, 0 };
static double gCCPLaidBar = 0;
static int gLayoutSoon = 0, gSettleSoon = 0, gPanelWillPresent = 0;

@protocol DMCCTile <NSObject>
- (int)tileRole;
- (NSString *)tileID;
- (UIView *)tileView;
@optional
- (void)tileLayoutInBounds:(CGRect)bounds scale:(CGFloat)scale;
- (void)tileWillPresent;
- (void)tileDidDismiss;
- (void)tileLockedChanged:(BOOL)locked;
@end
@interface DMCCPAppleKeep : NSObject
@property (nonatomic, weak) UIView *cv, *home;
@property (nonatomic, weak) UIViewController *vc;
@property (nonatomic) BOOL hidden;
@property (nonatomic, strong) NSPointerArray *before;
@property (nonatomic, strong) NSMapTable<UIView *, NSValue *> *transforms;
@property (nonatomic, strong) NSMapTable<UIView *, NSNumber *> *alphas;
@end
@implementation DMCCPAppleKeep
@end
@interface DMCCPStylePanel : UIView
@property (nonatomic) long long overrideUserInterfaceStyle;
@end
@implementation DMCCPStylePanel
@end

static void FakeOrigDidAdd(id self, SEL _cmd, id grid, id containerVC) { (void)self; (void)_cmd; (void)grid; (void)containerVC; }
static void (*o_DMCCPDidAdd)(id, SEL, id, id) = FakeOrigDidAdd;
static void DMCCPEnsurePanel(UIViewController *overlay) {
    if (!gCCPVC) { gCCPVC = [UIViewController new]; gCCPVC.viewIfLoaded = [UIView new]; }
    if (gCCPVC.parentViewController != overlay) [overlay addChildViewController:gCCPVC];
    if (gCCPHost.superview != overlay.view) [overlay.view addSubview:gCCPHost];
}
static void DMCCPBackdropAway(void) { }
static void DMCCPHeaderBarAway(void) { }
static long long DMSystemInterfaceStyle(void) { return 0; }
static BOOL DMCCPOtherCCNow(void) { return NO; }
static void DMCCPLayoutSoon(void) { gLayoutSoon++; }
static void DMCCPSettleSoon(void) { gSettleSoon++; }
static void DMCCPLayout(NSString *why) { gLayoutCalls++; gLastLayoutWhy = why; }
static BOOL DMCCPSyncOrder(void) { return NO; }
static NSString *DMCCPSizesNow(void) { return gCCPLaidSizes; }
static int DMCCPEngineKind(void) { return 0; }
static MSBDPanelSpan DMCCPSpanNow(void) { MSBDPanelSpan s = { 0, 0 }; return s; }
static double DMMenuBarHeight(void) { return 0; }
static BOOL DMCCPLockedNow(void) { return NO; }
static void DMCCTPanelWillPresent(void) { gPanelWillPresent++; }
static DMCCPAppleKeep *DMCCPAppleKeepOf(UIView *cv) { (void)cv; return nil; }
static void DMCCPAppleKeepDrop(UIView *cv) { (void)cv; }
static void DMCCPPresentedLook(UIView *cv, UIViewController *vc, DMCCPAppleKeep *keep) { (void)cv; (void)vc; (void)keep; }

#include "ccpaneladopt-gen.h"

static CCUIModularControlCenterOverlayViewController *gOv;
static CCUIModuleCollectionViewController *gG;
static CCUIContentModuleContainerViewController *gVC;
static CCUIContentModuleContainerView *gCV;

static void World(void) {
    gLayoutCalls = 0; gLastLayoutWhy = nil; gLayoutSoon = gSettleSoon = gPanelWillPresent = 0;
    gCCPOn = YES; gCCPVC = nil; gCCPHost = [UIView new]; gCCPPanel = [DMCCPStylePanel new]; gCCPScroll = [UIScrollView new];
    gCCPContainers = [NSMutableDictionary dictionary]; gCCPByVC = [NSMapTable weakToStrongObjectsMapTable]; gCCPVCOf = [NSMapTable strongToWeakObjectsMapTable];
    gCCPOrder = [NSMutableArray array]; gCCPTiles = [NSMutableArray array]; gCCPBlocking = [NSHashTable weakObjectsHashTable]; gCCPAppleKeeps = [NSMutableArray array];
    gCCPLaidSizes = @""; gCCPLocked = NO; gCCPEngine = 0;
    gOv = [CCUIModularControlCenterOverlayViewController new]; gOv.isViewLoaded = YES; gOv.viewIfLoaded = [UIView new];
    gG = [CCUIModuleCollectionViewController new]; gG.parentViewController = gOv;
    gOv.moduleCollectionViewController = gG;
    gCCPOverlay = gOv; gCCPGrid = gG;
    gVC = [CCUIContentModuleContainerViewController new]; gVC.moduleIdentifier = @"com.example.newmodule";
    [gG addChildViewController:gVC];
    gCV = [CCUIContentModuleContainerView new];
}
static void ViewMade(void) {
    [gG->home addSubview:gCV];
    gVC.viewIfLoaded = gCV;
    gG->viewsById[gVC.moduleIdentifier] = gCV;
}

int main(void) {
    setbuf(stdout, NULL);
    @autoreleasepool {
        // 1. didAdd before the container's view exists, then view created before presentation
        World();
        DMCCPDidAdd(gOv, @selector(moduleCollectionViewController:didAddModuleContainerViewController:), gG, gVC);
        Expect(gCCPContainers.count == 0 && gCCPOrder.count == 0, @"didAdd before the container's view is made: not adopted then");
        ViewMade();
        Expect(gCCPContainers.count == 0, @"  ... the view made afterwards: nothing adopted it yet");
        gSettleSoon = 0;
        DMCCPWillPresent();
        Expect(gCCPContainers[@"com.example.newmodule"] == gCV && [gCCPOrder containsObject:@"com.example.newmodule"], @"presentation adopts un-adopted container held by Apple's grid");
        Expect(gCV.superview == gCCPScroll && gVC.parentViewController == gCCPVC, @"  ... view moved into panel scroll, controller under panel controller");
        Expect(gLayoutCalls == 1 && [gLastLayoutWhy isEqualToString:@"a module adopted at the presentation"], @"  ... panel laid out at that presentation");
        Expect(gSettleSoon == 1, @"  ... settle pass scheduled once so newly adopted module sizes update");

        // 2. container already adopted at didAdd: presentation does nothing extra
        World(); ViewMade();
        DMCCPDidAdd(gOv, @selector(moduleCollectionViewController:didAddModuleContainerViewController:), gG, gVC);
        Expect(gCCPContainers[@"com.example.newmodule"] == gCV && gCCPOrder.count == 1, @"didAdd with view present: adopted immediately");
        Expect(gLayoutSoon == 1 && gSettleSoon == 1, @"  ... one layoutSoon and one settleSoon at add");
        gLayoutCalls = 0; gSettleSoon = 0;
        DMCCPWillPresent();
        Expect(gLayoutCalls == 0 && gSettleSoon == 0 && gCCPOrder.count == 1, @"  ... presentation adopts nothing more, no extra layout or settle");

        // 3. container in Apple's grid that never fired didAdd: picked up at presentation
        World(); ViewMade();
        DMCCPWillPresent();
        Expect(gCCPContainers[@"com.example.newmodule"] == gCV && gLayoutCalls == 1 && gSettleSoon == 1, @"container in Apple's grid without didAdd: adopted, laid out, settled");

        // 4. non-container child of Apple's grid: left alone
        World(); ViewMade();
        [gVC removeFromParentViewController];
        UIViewController *other = [UIViewController new];
        [gG addChildViewController:other];
        DMCCPWillPresent();
        Expect(gCCPContainers.count == 0 && gLayoutCalls == 0 && gSettleSoon == 0, @"non-container child of Apple's grid: left alone, no layout or settle");

        // 5. two un-adopted containers: both adopted, one layout, one settle, Apple's order kept
        World(); ViewMade();
        CCUIContentModuleContainerViewController *vc2 = [CCUIContentModuleContainerViewController new];
        vc2.moduleIdentifier = @"com.example.othermodule";
        CCUIContentModuleContainerView *cv2 = [CCUIContentModuleContainerView new];
        [gG addChildViewController:vc2];
        [gG->home addSubview:cv2]; vc2.viewIfLoaded = cv2; gG->viewsById[vc2.moduleIdentifier] = cv2;
        DMCCPWillPresent();
        Expect(gCCPContainers.count == 2 && gCCPOrder.count == 2 && gCCPOrder.firstObject == gVC.moduleIdentifier && gCCPOrder.lastObject == vc2.moduleIdentifier && gLayoutCalls == 1 && gSettleSoon == 1,
               @"two un-adopted containers: both adopted, one layout, one settle, in Apple's order");

        // 6. gCCPGrid nil (no prior successful adoption ever set gCCPGrid): falls back to overlay's moduleCollectionViewController
        World(); ViewMade();
        gCCPGrid = nil;
        DMCCPWillPresent();
        Expect(gCCPGrid == gG && gCCPContainers[@"com.example.newmodule"] == gCV && gLayoutCalls == 1 && gSettleSoon == 1,
               @"gCCPGrid nil at presentation: falls back to overlay's grid getter, adopts, records gCCPGrid, lays out, settles");

        // 7. panel off (gCCPOn == NO): DMCCPPickUpContainers leaves grid alone even if presentation helper is called directly
        World(); ViewMade();
        gCCPOn = NO;
        DMCCPWillPresent();
        Expect(gCCPContainers.count == 0 && gLayoutCalls == 0 && gSettleSoon == 0 && gVC.parentViewController == gG,
               @"panel off: pickup does nothing and leaves container in Apple's grid");

        // 8. container still has no view at presentation: not adopted, no layout or settle
        World();
        DMCCPWillPresent();
        Expect(gCCPContainers.count == 0 && gLayoutCalls == 0 && gSettleSoon == 0 && gVC.parentViewController == gG,
               @"container view still missing at presentation: not adopted, no layout or settle");

        printf("test-ccpaneladopt: %d checks, %d failed\n", checks, fails);
    }
    return fails ? 1 : 0;
}
