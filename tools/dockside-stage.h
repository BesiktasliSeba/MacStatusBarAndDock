// dockside-stage.h -- a stand-in of SpringBoard's Dock at a screen side for the Mac tests (Mac Catalyst) of what goes to and from its icons: test-docksidehome.m,
// test-docksidepicture.m, test-docksidefolder.m. Real views in real windows, built as iPadOS builds them (15.6.1 read as text; 17.0.3 and 18.2 from public header
// lists) and turned with the Dock part's own code: the Dock window's root (upright), the Dock controller's view in it (the "host", turned at a side), the Dock's
// view in that, at the host's bottom or moved down by the way the Dock is away, its platter, its lists, the icon views, and in each the picture.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "DockSide.h"
#define DM_FEATURE_MARK(name) do { } while (0)
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)

@interface SBIconImageView : UIView
@end
@implementation SBIconImageView
@end
@interface SBFolderIconImageView : SBIconImageView
@end
@implementation SBFolderIconImageView
@end
@interface SBIconView : UIView
@property (nonatomic, strong) UIView *scaling, *pic;   // (scaling: _scalingContainer, the view that carries the content scale; without one, as on 17.1.1, the picture carries it)
@property (nonatomic) double scale;
@property (nonatomic, copy) NSString *what;   // (which app it is)
@end
@interface KGlassLayer : CALayer   // (what stands on the glass is another layer when the test says so, else the views' own)
@end
@implementation KGlassLayer
- (id)presentationLayer { return [self valueForKey:@"msbdSeen"]; }
@end
@implementation SBIconView
+ (Class)layerClass { return [KGlassLayer class]; }
- (UIView *)contentContainerView { return _scaling ?: self; }
- (UIView *)currentImageView { return _pic; }
- (CGRect)iconImageFrame { CGSize s = _pic.bounds.size; return CGRectMake(_pic.center.x - s.width / 2, _pic.center.y - s.height / 2, s.width, s.height); }
- (CGPoint)iconImageCenter { return _pic.center; }
- (double)iconContentScale { return _scale; }
@end
@interface SBFloatingDockPlatterView : UIView
@end
@implementation SBFloatingDockPlatterView
@end
@interface SBFloatingDockView : UIView
@end
@implementation SBFloatingDockView
@end
@interface SBDockIconListView : UIView
@end
@implementation SBDockIconListView
@end
@interface SBTouchPassThroughView : UIView
@end
@implementation SBTouchPassThroughView
@end
@interface KWindow : UIWindow
@property (nonatomic, strong) id otherScreen;   // (a window on a TV)
@end
@implementation KWindow
- (UIScreen *)screen { return _otherScreen ?: [super screen]; }
@end

// ---- what the Dock part around the cut code has
static int gDockSideApplied; static __weak UIView *gDockSideHost;
static CGFloat gDockSideHomeRoom;
static BOOL DMEditProxyIs(UIView *v) { return NO; }
static void DMDockSideDotFollows(UIView *icon) { }
#define DM_TURN_OURS(...) do { __VA_ARGS__ } while (0)
static const void *kDockSideTurnUnder = &kDockSideTurnUnder, *kDockSideTurnOurs = &kDockSideTurnOurs, *kDockSideTurnSide = &kDockSideTurnSide;
#include "dockside-real.inc"   // (cut out of dock/Dock.x by the test's script)

// ---- the stage
typedef struct {
    int side, ios;          // (MSBDDockBottom / Left / Right; 15 ... 18)
    CGSize screen;
    BOOL turned, mirrored;  // (the iPad on its head: the display's own turn over all of it; a right-to-left language)
    int icons;
    double image, scale, gap, pad;   // (the picture's size, the Dock's content scale, Gap to Screen Edge, the platter's padding)
    int big; double by;     // (the icon under the pointer and its magnification)
    double away;            // (0 the Dock is there ... 1 it is away)
} Stage;
static KWindow *gWin, *gOther; static UIView *gGlass, *gRoot, *gHost, *gDockV, *gPlatter, *gList; static double gAway, gTaken;   // (how far the Dock's view is away; the way iPadOS takes off for it)
static NSMutableArray<SBIconView *> *gIcons;
static void StageUp(Stage s) {
    @autoreleasepool {
        [gGlass removeFromSuperview];
        if (!gWin) { gWin = [[KWindow alloc] initWithFrame:CGRectMake(0, 0, s.screen.width, s.screen.height)]; gWin.hidden = NO; }
        gWin.frame = CGRectMake(0, 0, s.screen.width, s.screen.height);
        gGlass = [[UIView alloc] initWithFrame:CGRectMake(0, 0, s.screen.width, s.screen.height)];
        if (s.turned) gGlass.transform = CGAffineTransformMakeRotation(M_PI);
        [gWin addSubview:gGlass];
        gRoot = [[SBTouchPassThroughView alloc] initWithFrame:gGlass.bounds]; [gGlass addSubview:gRoot];
        gHost = [[SBTouchPassThroughView alloc] initWithFrame:gRoot.bounds]; [gRoot addSubview:gHost];
        gHost.bounds = s.side ? CGRectMake(0, 0, s.screen.height, s.screen.width) : gRoot.bounds;
        gHost.center = CGPointMake(s.screen.width / 2, s.screen.height / 2);
        gHost.transform = MSBDDockSideHostTransform(s.side);
        gDockSideApplied = s.side; gDockSideHost = gHost;
        double cell = s.ios <= 16 ? 76 : 68, draw = s.image * s.scale, step = draw * 1.18, len = s.icons * step + 2 * s.pad, thick = draw + 2 * s.pad, H = gHost.bounds.size.height, W = gHost.bounds.size.width;
        gAway = gTaken = s.away * (thick + s.gap + 8);   // (the Dock's height and its least margin. iPadOS sets the view from its figure at the next layout, so a test may set them apart)
        gDockV = [[SBFloatingDockView alloc] initWithFrame:CGRectMake(0, H - thick - s.gap + gAway, W, thick + s.gap)]; [gHost addSubview:gDockV];
        gPlatter = [[SBFloatingDockPlatterView alloc] initWithFrame:CGRectMake((W - len) / 2 + 7, 0, len, thick)]; [gDockV addSubview:gPlatter];
        gList = [[SBDockIconListView alloc] initWithFrame:gPlatter.bounds]; [gPlatter addSubview:gList];
        gIcons = [NSMutableArray array];
        for (int i = 0; i < s.icons; i++) {
            SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(0, 0, cell, cell)];
            v.what = [NSString stringWithFormat:@"app%d", i]; v.scale = s.scale;
            if (s.ios != 17) { v.scaling = [[UIView alloc] initWithFrame:v.bounds]; [v addSubview:v.scaling]; }
            v.pic = [[(i % 4 == 3 ? [SBFolderIconImageView class] : [SBIconImageView class]) alloc] initWithFrame:CGRectMake((cell - s.image) / 2, (cell - s.image) / 2, s.image, s.image)]; [v.contentContainerView addSubview:v.pic];
            (v.scaling ?: v.pic).transform = CGAffineTransformMakeScale(s.scale, s.scale);
            int at = s.mirrored ? s.icons - 1 - i : i;
            v.center = CGPointMake(s.pad + (at + 0.5) * step, thick / 2);
            if (i == s.big && s.by > 1.0) v.transform = CGAffineTransformMake(s.by, 0, 0, s.by, 3.0, -(s.by - 1.0) * draw / 2.0);   // (it rises from its row)
            [gList addSubview:v]; [gIcons addObject:v];
            if (s.side) DMDockSideStyleIcon(v, s.side);
        }
    }
}
static const char *SideName(int s) { return s == MSBDDockLeft ? "left" : s == MSBDDockRight ? "right" : "bottom"; }
static int gFails, gRows;
static void Row(BOOL ok, NSString *what) { gRows++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFails++; }
// every kind of Dock: both screens (an 11 and a 12.9 inch iPad), upright and on its head, 15 to 18, shown or away, magnified or not, left to right and right to left;
// at the bottom the upright iPad too (Left and Right are the bottom there: MSBDDockSideFor)
static void EveryStage(int side, void (^each)(Stage s, NSString *name)) {
    CGSize screens[4] = { { 1194, 834 }, { 1366, 1024 }, { 834, 1194 }, { 1024, 1366 } };
    for (int sc = 0; sc < (side ? 2 : 4); sc++) for (int turned = 0; turned < 2; turned++) for (int ios = 15; ios <= 18; ios++) for (int mirrored = 0; mirrored < 2; mirrored++)
        for (int big = 0; big < 2; big++) for (int away = 0; away < 2; away++) for (int many = 0; many < 2; many++) for (int gap = 0; gap < 2; gap++) {
            Stage s = { side, ios, screens[sc], turned, mirrored, many ? 14 : 5, ios <= 16 ? 60 : 68, many ? 0.694 : 0.85, gap ? 14.0 : 0.0, 8.0, 2, big ? 1.49 : 1.0, away };
            each(s, [NSString stringWithFormat:@"%s %.0f%s %d%s%s%s %d icons gap %.0f", SideName(side), s.screen.width, turned ? " turned" : "", ios, mirrored ? " rtl" : "", big ? " magnified" : "", away ? " away" : "", s.icons, s.gap]);
        }
}
