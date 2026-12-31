// test-docksidepicture.m -- Mac test (Mac Catalyst): the picture of an icon held in a side Dock, and the one that goes back as its menu closes (GitHub #32, cause F of lab
// report 1132, found by HYWmdev). Built and run by tools/test-docksidepicture.sh: the Dock part's own code cut out of dock/Dock.x, on dockside-stage.h's Dock.
// The preview here is made as iPadOS 15.6.1 makes it (-[SBIconView _contextMenuInteraction:previewForIconWithConfigurationOptions:highlighted:], read as text):
// the picture's own view, hung in the icon's content view with that view's transform. What is right: the hung picture lies on the drawn one, corner on corner.
// A tree without the repair (DS_TREE) builds too, and fails.
#include "dockside-stage.h"
#ifndef DS_HAS_PICTURE
static UITargetedPreview *DMDockSideUprightPreview(UIView *icon, UITargetedPreview *own) { return own; }
static void DMDockSideShelfAway(void) { }
static __weak UIView *gDockSideShelf;
#endif
@interface UITargetedPreview (KStyle)
- (BOOL)_springboardPlatterStyle;
- (void)set_springboardPlatterStyle:(BOOL)on;
@end
static UITargetedPreview *Apples(SBIconView *v) {
    UIPreviewParameters *par = [UIPreviewParameters new]; par.backgroundColor = UIColor.clearColor;
    UIPreviewTarget *t = [[UIPreviewTarget alloc] initWithContainer:v.contentContainerView center:v.iconImageCenter transform:v.scaling ? CGAffineTransformIdentity : v.pic.transform];
    UITargetedPreview *p = [[UITargetedPreview alloc] initWithView:v.currentImageView parameters:par target:t];
    if ([p respondsToSelector:@selector(set_springboardPlatterStyle:)]) p._springboardPlatterStyle = YES;
    return p;
}
// how far the hung picture lies from the drawn one: the worst of its four corners, on the glass
static double Astray(UITargetedPreview *p, UIView *pic) {
    CGRect b = pic.bounds; double worst = 0; CGAffineTransform t = p.target.transform; CGPoint c = p.target.center;
    for (int i = 0; i < 4; i++) {
        CGPoint k = CGPointMake(i & 1 ? CGRectGetMaxX(b) : b.origin.x, i & 2 ? CGRectGetMaxY(b) : b.origin.y);
        CGPoint d = CGPointApplyAffineTransform(CGPointMake(k.x - CGRectGetMidX(b), k.y - CGRectGetMidY(b)), t);
        CGPoint hung = [p.target.container convertPoint:CGPointMake(c.x + d.x, c.y + d.y) toView:nil], drawn = [pic convertPoint:k toView:nil];
        worst = fmax(worst, hypot(hung.x - drawn.x, hung.y - drawn.y));
    }
    return worst;
}
// does the view a picture hangs in, and every view it stands in up to the Dock's root, stand upright?
static BOOL Upright(UIView *c) {
    for (UIView *v = c; v && v != gRoot; v = v.superview) {
        CGPoint o = [v convertPoint:CGPointZero toView:gRoot], x = [v convertPoint:CGPointMake(1, 0) toView:gRoot], y = [v convertPoint:CGPointMake(0, 1) toView:gRoot];
        if (fabs(x.y - o.y) > 0.001 || fabs(y.x - o.x) > 0.001 || x.x <= o.x || y.y <= o.y) return NO;
    }
    return YES;
}
// is a painted over b (both somewhere under one root)?
static BOOL Over(UIView *a, UIView *b) {
    NSMutableArray *pa = [NSMutableArray array], *pb = [NSMutableArray array];
    for (UIView *v = a; v; v = v.superview) [pa insertObject:v atIndex:0];
    for (UIView *v = b; v; v = v.superview) [pb insertObject:v atIndex:0];
    NSUInteger i = 0; while (i < pa.count && i < pb.count && pa[i] == pb[i]) i++;
    if (i >= pa.count) return NO;
    if (i >= pb.count) return YES;
    NSArray *row = [pa[i - 1] subviews];
    return [row indexOfObjectIdenticalTo:pa[i]] > [row indexOfObjectIdenticalTo:pb[i]];
}
static Stage Plain(int side) { return (Stage){ side, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 0 }; }
int main(void) { @autoreleasepool {
    BOOL styled = [UITargetedPreview instancesRespondToSelector:@selector(_springboardPlatterStyle)];
    for (int side = MSBDDockLeft; side <= MSBDDockRight; side++) {
        __block int all = 0, wrong = 0, lying = 0, other = 0, style = 0, shelves = 0, touch = 0; __block double worst = 0; __block NSString *first = nil;
        EveryStage(side, ^(Stage s, NSString *name) {
            StageUp(s);
            for (int i = 0; i < s.icons; i++) {
                SBIconView *v = gIcons[i]; UITargetedPreview *own = Apples(v), *p = DMDockSideUprightPreview(v, own);
                all++;
                double d = Astray(p, v.pic); worst = fmax(worst, d);
                if (d > 0.05) { wrong++; if (!first) first = [NSString stringWithFormat:@"%@, icon %d: %.1f pt", name, i, d]; }
                if (!Upright(p.target.container)) lying++;
                if (p.view != own.view || !p.parameters || (p.parameters.visiblePath != own.parameters.visiblePath) || ![p.parameters.backgroundColor isEqual:own.parameters.backgroundColor]) other++;
                if (styled && p._springboardPlatterStyle != own._springboardPlatterStyle) style++;
                if (!s.away && !s.turned) { UIView *hit = [gRoot hitTest:[v convertPoint:CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds)) toView:gRoot] withEvent:nil]; if (![hit isKindOfClass:[SBIconView class]] && ![hit.superview.superview isKindOfClass:[SBIconView class]] && ![hit.superview isKindOfClass:[SBIconView class]]) touch++; }
            }
            if (gRoot.subviews.count > 2) shelves++;
        });
        Row(all > 1000 && wrong == 0, [NSString stringWithFormat:@"%s: the picture held up lies on the one in the Dock, corner on corner: apps and folders (%d of %d wrong, worst %.2f pt)%@", SideName(side), wrong, all, worst, first ? [@" -- " stringByAppendingString:first] : @""]);
        Row(lying == 0, [NSString stringWithFormat:@"%s: it hangs in a view that stands upright, and so does all around that one (%d of %d in the turned Dock)", SideName(side), lying, all]);
        Row(other == 0 && style == 0, [NSString stringWithFormat:@"%s: its view, its clipping and its look stay iPadOS's (%d, %d%s)", SideName(side), other, style, styled ? "" : ", no platter style on this system"]);
        Row(shelves == 0, [NSString stringWithFormat:@"%s: one view above the Dock at most", SideName(side)]);
        Row(touch == 0, [NSString stringWithFormat:@"%s: every touch still goes to the Dock's icon (%d not)", SideName(side), touch]);
        // the end of a menu, in the order seen on 17.1.1 (HYWmdev): the menu's own container stands in the Dock's root, then the picture is hung for the way back
        StageUp(Plain(side)); SBIconView *v = gIcons[4];
        (void)DMDockSideUprightPreview(v, Apples(v));
        UIView *menu = [[UIView alloc] initWithFrame:gRoot.bounds]; [gRoot addSubview:menu];
        UITargetedPreview *back = DMDockSideUprightPreview(v, Apples(v));
        UIView *hang = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)]; [back.target.container addSubview:hang];
        Row(Over(menu, hang) && Over(hang, gList), [NSString stringWithFormat:@"%s, the menu closes: the picture is above the Dock and under the menu's own layer, as at the bottom", SideName(side)]);
        Row(back.target.container.window == gWin && !back.target.container.clipsToBounds && (back.target.container == v.contentContainerView || CGRectContainsRect([back.target.container convertRect:back.target.container.bounds toView:gRoot], gRoot.bounds)),
            [NSString stringWithFormat:@"%s: nothing cuts the picture where it hangs", SideName(side)]);
        // the Dock's window gets its views in another order: the shelf comes back to its place
        [hang removeFromSuperview]; UIView *shelf = gDockSideShelf; if (shelf) [gRoot bringSubviewToFront:shelf];
        back = DMDockSideUprightPreview(v, Apples(v)); [back.target.container addSubview:hang];
        Row(Over(menu, hang) && Over(hang, gList), [NSString stringWithFormat:@"%s: right above the Dock again when something moved it", SideName(side)]);
        // not ours
        UITargetedPreview *own;
        StageUp(Plain(side)); v = gIcons[4]; v.scaling.transform = CGAffineTransformMakeRotation(0.17); own = Apples(v);
        BOOL a = DMDockSideUprightPreview(v, own) == own;
        v.scaling.transform = CGAffineTransformMakeScale(0.9, 0.6); own = Apples(v); BOOL b = DMDockSideUprightPreview(v, own) == own;
        v.scaling.transform = CGAffineTransformMakeScale(-0.9, 0.9); own = Apples(v); BOOL c = DMDockSideUprightPreview(v, own) == own;
        v.scaling.transform = CGAffineTransformIdentity; v.layer.sublayerTransform = CATransform3DIdentity; own = Apples(v); BOOL n = DMDockSideUprightPreview(v, own) == own;
        Row(a && b && c && n, [NSString stringWithFormat:@"%s: a picture drawn crooked, squashed, mirrored or not yet turned stays iPadOS's (%d %d %d %d)", SideName(side), a, b, c, n]);
        Row(DMDockSideUprightPreview(gIcons[2], nil) == nil && DMDockSideUprightPreview(gIcons[2], (id)[NSString stringWithFormat:@"%d", side]) != nil, [NSString stringWithFormat:@"%s: no preview stays none", SideName(side)]);
        SBIconView *page = [[SBIconView alloc] initWithFrame:CGRectMake(400, 300, 76, 76)]; page.scale = 1; page.scaling = [[UIView alloc] initWithFrame:page.bounds]; [page addSubview:page.scaling]; page.pic = [[SBIconImageView alloc] initWithFrame:CGRectMake(8, 8, 60, 60)]; [page.scaling addSubview:page.pic];
        [gGlass addSubview:page]; own = Apples(page);
        Row(DMDockSideUprightPreview(page, own) == own, [NSString stringWithFormat:@"%s: a Home Screen icon's is iPadOS's own", SideName(side)]);
        UIView *box = [[UIView alloc] initWithFrame:gHost.bounds]; box.transform = MSBDDockSideIconTransform(side); [gHost addSubview:box]; [box addSubview:page]; own = Apples(page);
        Row(DMDockSideUprightPreview(page, own) == own, [NSString stringWithFormat:@"%s: an icon in an open folder of the Dock too", SideName(side)]);
        // back to the bottom
        StageUp(Plain(side)); v = gIcons[1]; (void)DMDockSideUprightPreview(v, Apples(v)); NSUInteger with = gRoot.subviews.count; DMDockSideShelfAway();
        Row(gRoot.subviews.count == 1, [NSString stringWithFormat:@"%s, then the bottom: the view above the Dock goes (%lu, then %lu)", SideName(side), (unsigned long)with, (unsigned long)gRoot.subviews.count]);
    }
    __block int all = 0, changed = 0;
    EveryStage(MSBDDockBottom, ^(Stage s, NSString *name) {
        StageUp(s);
        for (SBIconView *v in gIcons) { all++; UITargetedPreview *own = Apples(v); if (DMDockSideUprightPreview(v, own) != own) changed++; }
        if (gRoot.subviews.count != 1) changed++;
    });
    Row(all > 1000 && changed == 0, [NSString stringWithFormat:@"the Dock at the bottom: iPadOS's own preview itself, and no view of ours (%d of %d changed)", changed, all]);
    printf("%d rows, %d failed\n", gRows, gFails);
    return gFails ? 1 : 0;
} }
