// test-docksidefolder.m -- Mac test (Mac Catalyst): a folder in a side Dock opens out of its icon and closes back into it (GitHub #32, cause C of lab report 1132, found by
// HYWmdev). Built and run by tools/test-docksidefolder.sh: the Dock part's own code cut out of dock/Dock.x, on dockside-stage.h's Dock. The zoom here is iPadOS
// 15.6.1's, read as text: -[SBScaleIconZoomAnimator _prepareAnimation] (its own view in the container it asks for, a copy of the icon in that, the point it scales
// about), -[SBFolderIconZoomAnimator _performAnimationToFraction:...] (hung on the icon by CAMatchMoveAnimation while it says so), and who answers what
// (-[SBIconAnimator referenceView], -[SBFloatingDockViewController targetIconContainerView]: the Dock controller's view). What is right is seen on the glass: closed, the copy
// lies on the icon's picture; open, it fills the folder's frame. A tree without the repair (DS_TREE) builds too, and fails.
#include "dockside-stage.h"
static double IconNow(double a, double b, double f) { return a + (b - a) * f; }
@interface SBFloatingDockViewController : UIViewController
@end
@implementation SBFloatingDockViewController
- (UIView *)containerView { return self.view; }
- (UIView *)targetIconContainerView { return self.view; }
@end
@interface SBIconAnimator : NSObject
@property (nonatomic, weak) id animationContainer;
- (UIView *)referenceView;
@end
@implementation SBIconAnimator
- (UIView *)referenceView { return [(SBFloatingDockViewController *)self.animationContainer containerView]; }
@end
@interface SBScaleIconZoomAnimator : SBIconAnimator
@property (nonatomic, strong) SBIconView *ref, *twin; @property (nonatomic, strong) UIView *positioning; @property (nonatomic) CGRect zoomed; @property (nonatomic) CGPoint z;
- (UIView *)targetIconContainerView;
- (BOOL)shouldMatchMoveWithDock;
@end
@implementation SBScaleIconZoomAnimator
- (UIView *)targetIconContainerView { return [(SBFloatingDockViewController *)self.animationContainer targetIconContainerView]; }
- (BOOL)shouldMatchMoveWithDock { return NO; }
- (void)prepare {
    SBIconView *r = _ref; UIView *in = [self targetIconContainerView];
    double k = r.iconContentScale, vis = r.pic.bounds.size.width * k;   // (iconImageVisibleSize)
    _z = CGPointMake(_zoomed.size.width / vis, _zoomed.size.height / vis);
    CALayer *src = r.layer; CGRect rect = src.bounds; CGPoint mid = r.iconImageCenter;
    if ([self shouldMatchMoveWithDock] && !CGAffineTransformIsIdentity(r.transform)) {   // (the icon's place without its own scale)
        rect = CGRectMake(src.position.x - rect.size.width / 2, src.position.y - rect.size.height / 2, rect.size.width, rect.size.height);
        mid.x += rect.origin.x; mid.y += rect.origin.y; src = src.superlayer;
    }
    UIView *p = _positioning = [[SBTouchPassThroughView alloc] initWithFrame:CGRectZero];
    p.frame = in.bounds; [in addSubview:p];
    SBIconView *t = _twin = [[SBIconView alloc] initWithFrame:CGRectMake(0, 0, r.bounds.size.width, r.bounds.size.height)]; t.scale = k;
    [p addSubview:t];
    t.frame = [src convertRect:rect toLayer:p.layer];
    if (r.scaling) { t.scaling = [[UIView alloc] initWithFrame:t.bounds]; [t addSubview:t.scaling]; }
    t.pic = [[SBFolderIconImageView alloc] initWithFrame:CGRectMake(0, 0, r.pic.bounds.size.width, r.pic.bounds.size.height)]; [t.contentContainerView addSubview:t.pic];
    t.pic.center = CGPointMake(CGRectGetMidX(t.bounds), CGRectGetMidY(t.bounds)); (t.scaling ?: t.pic).transform = CGAffineTransformMakeScale(k, k);
    CGPoint open = [p convertPoint:CGPointMake(CGRectGetMidX(_zoomed), CGRectGetMidY(_zoomed)) fromView:[self referenceView]], shut = [src convertPoint:mid toLayer:p.layer];
    CGPoint about = CGPointMake(_z.x > 1 ? (_z.x * shut.x - open.x) / (_z.x - 1) : 1, _z.y > 1 ? (_z.y * shut.y - open.y) / (_z.y - 1) : 1);
    CGRect f = p.frame; p.layer.anchorPoint = CGPointMake(about.x / p.bounds.size.width, about.y / p.bounds.size.height); p.frame = f;
}
- (void)setFraction:(double)f { _positioning.transform = CGAffineTransformMakeScale(1 + (_z.x - 1) * f, 1 + (_z.y - 1) * f); }
- (void)perform {
    if (![self shouldMatchMoveWithDock]) return;
    CAAnimation *m = [(id)NSClassFromString(@"CAMatchMoveAnimation") animation] ?: [CABasicAnimation animationWithKeyPath:@"opacity"];
    m.duration = INFINITY; if ([m respondsToSelector:NSSelectorFromString(@"setSourceLayer:")]) [m setValue:_ref.layer forKey:@"sourceLayer"];
    [_positioning.layer addAnimation:m forKey:@"SBDockIconZoomDownMatchMoveKey"];
}
- (void)cleanup { [_positioning removeFromSuperview]; _positioning = nil; _twin = nil; }
@end
@interface SBFolderIconZoomAnimator : SBScaleIconZoomAnimator
@property (nonatomic) BOOL isAnimatingInFloatingDock;
@end
@implementation SBFolderIconZoomAnimator
- (BOOL)shouldMatchMoveWithDock { return _isAnimatingInFloatingDock; }
@end
static int gHooks;
static void MSHookMessageEx(Class c, SEL s, IMP hook, IMP *old) { gHooks++; Method m = class_getInstanceMethod(c, s); *old = method_getImplementation(m); class_replaceMethod(c, s, hook, method_getTypeEncoding(m)); }
#include "folder-real.inc"

static SBFloatingDockViewController *gDockVC;
static UIView *gFolder;   // (the folder's own view, upright over the screen: DMDockSideFoldersUpright)
static SBFolderIconZoomAnimator *Zoom(Class c, SBIconView *icon, CGRect frame) {
    if (gDockVC.viewIfLoaded != gHost) { gDockVC = [SBFloatingDockViewController new]; gDockVC.view = gHost; }
    CGSize s = gHost.bounds.size;
    gFolder = [[UIView alloc] initWithFrame:CGRectZero]; gFolder.bounds = gRoot.bounds; gFolder.center = CGPointMake(s.width / 2, s.height / 2); gFolder.transform = MSBDDockSideIconTransform(gDockSideApplied); [gHost addSubview:gFolder];
    SBFolderIconZoomAnimator *z = [c new]; z.animationContainer = gDockVC; z.ref = icon; z.zoomed = frame;
    if ([z respondsToSelector:@selector(setIsAnimatingInFloatingDock:)]) z.isAnimatingInFloatingDock = YES;
    [z prepare]; [z perform];
    return z;
}
static void Corners(UIView *pic, CGPoint out[4]) { CGRect b = pic.bounds; for (int i = 0; i < 4; i++) out[i] = [pic convertPoint:CGPointMake(i & 1 ? CGRectGetMaxX(b) : b.origin.x, i & 2 ? CGRectGetMaxY(b) : b.origin.y) toView:gRoot]; }
static CGPoint Middle(CGPoint c[4]) { return CGPointMake((c[0].x + c[3].x) / 2, (c[0].y + c[3].y) / 2); }
static double Apart(CGPoint a, CGPoint b) { return hypot(a.x - b.x, a.y - b.y); }
static CGRect FolderFrame(Stage s, int kind) { return kind ? CGRectMake(s.screen.width * 0.31, s.screen.height * 0.22, 410, 372) : CGRectMake((s.screen.width - 480) / 2, (s.screen.height - 480) / 2, 480, 480); }
int main(void) { @autoreleasepool {
#ifdef DS_HAS_FOLDER
    DMDockSideHookFolderZoom();
#endif
    for (int side = MSBDDockBottom; side <= MSBDDockRight; side++) {
        __block int all = 0, shutWrong = 0, openWrong = 0, wayWrong = 0, hung = 0, under = 0, elsewhere = 0; __block double worst = 0, worstOpen = 0; __block NSString *first = nil;
        EveryStage(side, ^(Stage s, NSString *name) { for (int kind = 0; kind < 2; kind++) {
            StageUp(s);
            for (int i = 0; i < s.icons; i += 3) {
                SBIconView *icon = gIcons[i]; CGRect frame = FolderFrame(s, kind);
                SBFolderIconZoomAnimator *z = Zoom([SBFolderIconZoomAnimator class], icon, frame);
                all++;
                CGPoint want[4], shut[4], open[4], half[4]; Corners(icon.pic, want);
                [z setFraction:0]; Corners(z.twin.pic, shut);
                [z setFraction:1]; Corners(z.twin.pic, open);
                [z setFraction:0.37]; Corners(z.twin.pic, half);
                BOOL big = i == s.big && s.by > 1;   // (magnified: iPadOS's copy has the icon's plain size; at the bottom it also takes the plain place)
                double d = big ? (side ? Apart(Middle(shut), Middle(want)) : 0) : 0; if (!big) for (int k = 0; k < 4; k++) d = fmax(d, Apart(shut[k], want[k]));
                worst = fmax(worst, d); if (d > 0.01) { shutWrong++; if (!first) first = [NSString stringWithFormat:@"%@, icon %d: %.1f pt", name, i, d]; }
                CGPoint full[4] = { frame.origin, { CGRectGetMaxX(frame), frame.origin.y }, { frame.origin.x, CGRectGetMaxY(frame) }, { CGRectGetMaxX(frame), CGRectGetMaxY(frame) } };
                double o = 0; for (int k = 0; k < 4; k++) o = fmax(o, Apart(open[k], full[k]));
                worstOpen = fmax(worstOpen, o); if (o > 0.01) openWrong++;
                for (int k = 0; k < 4; k++) if (Apart(half[k], CGPointMake(IconNow(shut[k].x, open[k].x, 0.37), IconNow(shut[k].y, open[k].y, 0.37))) > 0.01) { wayWrong++; break; }
                if (z.positioning.layer.animationKeys.count) hung++;
                UIView *in = z.positioning.superview; NSArray *row = in.subviews;
                if (in == gHost ? [row indexOfObjectIdenticalTo:z.positioning] < [row indexOfObjectIdenticalTo:gFolder] : !(in == gRoot && [row indexOfObjectIdenticalTo:z.positioning] > [row indexOfObjectIdenticalTo:gHost])) under++;
                if (in != gHost || z.referenceView != gHost) elsewhere++;
                [z cleanup]; [gFolder removeFromSuperview];
            }
        } });
        const char *n = SideName(side);
        Row(all > 1000 && shutWrong == 0, [NSString stringWithFormat:@"%s, closed: the folder lies on its icon, upright, corner on corner (%d of %d wrong, worst %.2f pt)%@", n, shutWrong, all, worst, first ? [@" -- " stringByAppendingString:first] : @""]);
        Row(openWrong == 0, [NSString stringWithFormat:@"%s, open: it fills the folder's frame (%d of %d wrong, worst %.2f pt)", n, openWrong, all, worstOpen]);
        Row(wayWrong == 0, [NSString stringWithFormat:@"%s: straight from the one to the other (%d not)", n, wayWrong]);
        Row(under == 0, [NSString stringWithFormat:@"%s: the zoom stands over the Dock and over the folder, as iPadOS lays it", n]);
        if (side) Row(hung == 0, [NSString stringWithFormat:@"%s: never hung on an icon in the turned Dock (%d of %d)", n, hung, all]);
        else Row(hung == all && elsewhere == 0, [NSString stringWithFormat:@"the bottom: iPadOS's own views and its own match-move, every time (%d of %d, %d elsewhere)", hung, all, elsewhere]);
    }
    for (int side = MSBDDockLeft; side <= MSBDDockRight; side++) {
        const char *n = SideName(side);
        StageUp((Stage){ side, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 0 });
        // another icon's zoom from the same Dock, a folder of the Home Screen, a TV's Dock
        SBScaleIconZoomAnimator *plain = (id)Zoom([SBScaleIconZoomAnimator class], gIcons[2], CGRectMake(400, 200, 480, 480));
        Row(plain.positioning.superview == gHost && plain.referenceView == gHost, [NSString stringWithFormat:@"%s: another zoom of iPadOS's in the Dock keeps its views", n]);
        [plain cleanup];
        SBFolderIconZoomAnimator *z = Zoom([SBFolderIconZoomAnimator class], gIcons[2], CGRectMake(400, 200, 480, 480)); [z cleanup];
        UIView *tv = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1920, 1080)]; [gGlass addSubview:tv]; SBFloatingDockViewController *other = [SBFloatingDockViewController new]; other.view = tv; z.animationContainer = other;
        Row(z.targetIconContainerView == tv && z.referenceView == tv && z.shouldMatchMoveWithDock, [NSString stringWithFormat:@"%s: a folder of a TV's Dock, or of the Home Screen, is iPadOS's own matter", n]);
        z.animationContainer = nil;
        Row(z.targetIconContainerView == nil && z.shouldMatchMoveWithDock, [NSString stringWithFormat:@"%s: a zoom whose Dock is gone", n]);
        z.animationContainer = gDockVC; UIView *root = gRoot; [gHost removeFromSuperview];
        Row(z.targetIconContainerView == gHost && z.referenceView == gHost, [NSString stringWithFormat:@"%s: the Dock out of its window: its own view", n]);
        [root addSubview:gHost];
    }
    printf("%d rows, %d failed\n", gRows, gFails);
    return gFails ? 1 : 0;
} }
