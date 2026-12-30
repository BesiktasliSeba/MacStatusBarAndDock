// test-dockpicture.m -- Mac test (Mac Catalyst): a window is minimized into the picture of its Dock icon and comes back out of it, not into the icon's touch
// area (GitHub #32, found by HYWmdev). The three functions that say where a window flies are cut out of statusbar/ by test-dockpicture.sh (DP_TREE: another
// tree) into dp-real.inc and run here with common/DockPicture.h itself, on icons built as iPadOS 15/16, 17 and 18 build them. A tree without the header (the
// code before the change) builds too, and fails.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
static long gIOS = 16; static int gSkipped;
#define MSBD_DOCK_PICTURE_IOS gIOS
__attribute__((visibility("hidden"))) int MSBDCoreDeskCrashSkipped(const char *name); int MSBDCoreDeskCrashSkipped(const char *name) { return gSkipped && !strcmp(name, "genieMinimize"); }
#ifdef DP_HEADER
#include "DockPicture.h"
#endif

// ---- SpringBoard's icon, its picture and the Dock
@interface SBIconView : UIView
@property (nonatomic) CGRect img;
@property (nonatomic, strong) UIView *pic;
@end
@implementation SBIconView
- (CGRect)iconImageFrame { return self.img; }
- (id)_iconImageView { return self.pic; }
@end
@interface SBIconImageView : UIView
@end
@implementation SBIconImageView
@end
@interface SBFloatingDockView : UIView
@property (nonatomic) CGFloat iconContentScale;
@end
@implementation SBFloatingDockView
@end

// ---- what the three functions need
#define DM_FEATURE_MARK(name) do { } while (0)
static void DMLog(NSString *s) { }
static BOOL MSBReduceMotion(void) { return NO; }
static UIView *gIcon, *gDock, *gCard, *gStage; static UIWindow *gWin;
static UIView *DMSMDockIconViewFor(NSString *b) { return gIcon; }
static UIView *DMSMDockIconViewOn(NSString *b, UIScreen *on) { return gIcon; }
static UIView *DMSMDockViewForTarget(void) { return gDock; }
static UIView *DMSMDockViewOn(UIScreen *on) { return gDock; }
static const void *kSMBarKey = &kSMBarKey; static char kSMMinBoxKey;
static NSMutableDictionary<NSString *, UIView *> *gSMMinPictures;
static void DMSMEndGrowNow(NSString *key) { }
static UIView *DMSMCardFor(NSString *key) { return gCard; }
static UIView *DMSMScreenRootOf(UIView *card) { return gStage; }
static NSString *DMSMKeyText(NSString *key) { return key; }
static NSString *DMSMKeyBundle(NSString *key) { return key; }
static int DMSMDockSideIn(UIView *root) { return 0; }
static void DMSMKeepMinPicture(NSString *key, UIView *card, UIView *bar, CGRect cardR, CGRect barR, CGRect full, UIView *root) { }
static CGRect gFlownInto;
static BOOL MSBDGenieIn(UIView *w, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL)) { gFlownInto = icon; return YES; }
@interface KCard : UIView
@end
@implementation KCard
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after { return [[UIView alloc] initWithFrame:self.bounds]; }
@end
#include "dp-real.inc"

static int gFails, gOdd;
static void *Odd(void *me, void *cmd) { gOdd++; return NULL; }   // (a getter that gives no rectangle)
static BOOL Near(CGRect a, CGRect b) { return fabs(a.origin.x - b.origin.x) < 0.05 && fabs(a.origin.y - b.origin.y) < 0.05 && fabs(a.size.width - b.size.width) < 0.05 && fabs(a.size.height - b.size.height) < 0.05; }
// All three against the rectangle one sees, given in the icon view's own space.
static void Row(CGRect seen, NSString *what) {
    id<UICoordinateSpace> screen = [UIScreen mainScreen].coordinateSpace;
    CGRect onScreen = [gIcon convertRect:seen toCoordinateSpace:screen], inWindow = [gIcon convertRect:seen toView:nil];
    gFlownInto = CGRectNull; DMSMFlyToDock(@"com.a");
    CGRect got[3] = { DMDockTargetFor(@"com.a", NULL), DMSMDockPlaceOn(@"com.a", [UIScreen mainScreen]), gFlownInto };
    NSString *names[3] = { @"the way back, the last window, the other engines", @"another display's Dock", @"Stage Manager's minimize" };
    for (int i = 0; i < 3; i++) {
        BOOL ok = Near(got[i], i == 2 ? inWindow : onScreen);
        if (!ok) gFails++;
        printf("%s  %s: %s (%.2f x %.2f, seen %.2f x %.2f)\n", ok ? "PASS" : "FAIL", what.UTF8String, names[i].UTF8String, got[i].size.width, got[i].size.height, onScreen.size.width, onScreen.size.height);
    }
}
static SBIconView *Icon(CGFloat view, CGRect img) {
    [gIcon removeFromSuperview];
    SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(500, 6, view, view)];
    v.img = img; [gDock addSubview:v]; gIcon = v;
    return v;
}
static UIView *Picture(UIView *in, CGRect f) { UIView *p = [[SBIconImageView alloc] initWithFrame:f]; [in addSubview:p]; return p; }

int main(void) { @autoreleasepool {
    gSMMinPictures = [NSMutableDictionary dictionary];
    gWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; gWin.hidden = NO;
    gStage = [[UIView alloc] initWithFrame:gWin.bounds]; [gWin addSubview:gStage];
    gCard = [[KCard alloc] initWithFrame:CGRectMake(300, 230, 600, 500)]; [gStage addSubview:gCard];
    SBFloatingDockView *dock = [[SBFloatingDockView alloc] initWithFrame:CGRectMake(100, 900, 1166, 90)]; [gWin addSubview:dock]; gDock = dock;
    dock.iconContentScale = 0.548;

    gIOS = 16;
    SBIconView *v = Icon(76, CGRectMake(0, 0, 76, 76)); Picture(v, CGRectMake(0, 0, 76, 76));   // (as read on 16.7.7: the view says nothing of the scale)
    CGFloat s = 76 * 0.548;
    Row(CGRectMake(38 - s / 2, 38 - s / 2, s, s), @"15 and 16, a smaller Icon Size");
    dock.iconContentScale = 1.0; Row(CGRectMake(0, 0, 76, 76), @"15 and 16, a picture as big as its view");
    dock.iconContentScale = NAN; Row(CGRectMake(0, 0, 76, 76), @"15 and 16, a scale that is none");
    dock.iconContentScale = 0.548;

    gIOS = 17;
    v = Icon(68, CGRectMake(4, 4, 60, 60)); Picture(v, CGRectMake(10, 9, 48, 48));
    Row(CGRectMake(10, 9, 48, 48), @"17, the picture's own view");
    v.transform = CGAffineTransformMakeScale(1.4, 1.4); Row(CGRectMake(10, 9, 48, 48), @"17, a magnified Dock");
    gIOS = 18;
    v = Icon(68, CGRectMake(4, 4, 60, 60));
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(4, 4, 60, 60)]; [v addSubview:box]; v.pic = Picture(box, box.bounds); box.transform = CGAffineTransformMakeScale(0.7, 0.7);
    Row(CGRectMake(13, 13, 42, 42), @"18, the picture in a container with the scale");
    v.layer.sublayerTransform = CATransform3DMakeAffineTransform(CGAffineTransformMake(0, 1, 1, 0, 0, 0)); dock.transform = CGAffineTransformMake(0, 1, 1, 0, 0, 0);
    Row(CGRectMake(13, 13, 42, 42), @"18, a Dock at the right side");
    v.layer.sublayerTransform = CATransform3DIdentity; dock.transform = CGAffineTransformIdentity;

    // ---- anything not as read: the whole view, as in 1.9.5.3
    v.pic = [UIView new]; box.hidden = YES; Row(v.bounds, @"18, a picture that is not in the icon: the whole view");
    v = Icon(68, CGRectMake(4, 4, 60, 60)); Picture(v, CGRectMake(10, 9, 48, 48)); gSkipped = 1; Row(v.bounds, @"after a crash in this piece: the whole view"); gSkipped = 0;
    gIOS = 16;
    Class odd = objc_allocateClassPair([SBIconView class], "KOddIconView", 0);
    class_addMethod(odd, @selector(iconImageFrame), (IMP)Odd, "@16@0:8"); objc_registerClassPair(odd);
    [gIcon removeFromSuperview]; gIcon = [[odd alloc] initWithFrame:CGRectMake(500, 6, 76, 76)]; [dock addSubview:gIcon];
    Row(gIcon.bounds, @"a getter of another shape: the whole view");
    if (gOdd) gFails++;
    printf("%s  ... and it is not called\n", gOdd ? "FAIL" : "PASS");
    [gIcon removeFromSuperview]; gIcon = nil;
    CGRect mid = DMDockTargetFor(@"com.a", NULL);
    BOOL ok = fabs(mid.size.width - 68) < 0.01 && fabs(CGRectGetMidX(mid) - CGRectGetMidX([dock convertRect:dock.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])) < 0.05;
    if (!ok) gFails++;
    printf("%s  no icon in the Dock: its middle, as before\n", ok ? "PASS" : "FAIL");
    printf("%d failed\n", gFails);
    return gFails ? 1 : 0;
} }
