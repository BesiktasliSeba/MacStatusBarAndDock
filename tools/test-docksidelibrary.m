// test-docksidelibrary.m -- Mac test (Mac Catalyst): the App Library flies into its icon in a side Dock and out of it (GitHub #32, cause E of lab report 1132, found by
// HYWmdev). Built and run by tools/test-docksidelibrary.sh: the Dock part's own code cut out of dock/Dock.x, on dockside-stage.h's Dock. The flight here is
// iPadOS 15.6.1's (SBHLibraryZoomAnimator, read as text): a tile's place in the Dock read off the glass (-_sourceFrameForPodViewAtIndex:...: the icon's whole
// frame for the first, else the small tile's in the icon's own space), and from its start each tile's view hung on the icon by a match-move (-_matchMoveTargetView:
// ...: one point, the way from the icon's corner to the view's middle, written in the icon's space). What is right: with the Dock at rest every tile lies on
// the small tile one sees in the icon. A tree without the repair (DS_TREE) builds too, and fails.
#include "dockside-stage.h"
static CALayer *gGhost;   // (the icon on the glass while its views already stand at rest)
static CGRect Small(SBIconView *v, unsigned long long i) { double s = v.pic.bounds.size.width * v.scale * 0.36, d = s * 0.62; CGPoint m = CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds)); CGPoint at = i == 1 ? CGPointMake(d, -d) : i == 2 ? CGPointMake(-d * 0.8, d) : CGPointMake(d, d * 0.7); return CGRectMake(m.x + at.x - s / 2, m.y + at.y - s / 2, s, s); }   // (frameForStackedViewAtIndex:)
@interface SBHModalLibraryPresenter : NSObject   // (what the flight has as its context)
@property (nonatomic, strong) SBIconView *icon;
- (UIView *)libraryPodIconView;
@end
@implementation SBHModalLibraryPresenter
- (UIView *)libraryPodIconView { return _icon; }
@end
@interface KOddContext : NSObject
@property (nonatomic, strong) SBIconView *icon;
- (UIView *)libraryPodIconView:(BOOL)b;
@end
@implementation KOddContext
- (UIView *)libraryPodIconView:(BOOL)b { return _icon; }
- (long)libraryPodIconView { return 7; }
@end
@interface SBHLibraryZoomAnimator : NSObject
@property (nonatomic, weak) SBIconView *source;
- (CGRect)_sourceFrameForPodViewAtIndex:(unsigned long long)i inCoordinateSpace:(id)space withContext:(id)context forUnscaledPositioning:(BOOL)unscaled;
- (void)_matchMoveTargetView:(id)target withSourceView:(id)source usingSourceFrame:(CGRect)from targetFrame:(CGRect)to;
@end
static CGPoint gPin; static int gHangs;
@implementation SBHLibraryZoomAnimator
- (CGRect)_sourceFrameForPodViewAtIndex:(unsigned long long)i inCoordinateSpace:(id)space withContext:(id)context forUnscaledPositioning:(BOOL)unscaled {
    SBIconView *v = _source; CGRect r = i ? Small(v, i) : v.bounds;
    if (!space) return r;
    CALayer *l = gGhost ?: v.layer;
    r = [l convertRect:r toLayer:v.window.layer];
    return [(UIView *)space convertRect:r fromView:nil];   // (the library's view fills its window)
}
- (void)_matchMoveTargetView:(id)target withSourceView:(id)source usingSourceFrame:(CGRect)from targetFrame:(CGRect)to { gHangs++; gPin = CGPointMake(CGRectGetMidX(to) - from.origin.x, CGRectGetMidY(to) - from.origin.y); }
@end
static int gHooks;
static void MSHookMessageEx(Class c, SEL s, IMP hook, IMP *old) { gHooks++; Method m = class_getInstanceMethod(c, s); *old = method_getImplementation(m); class_replaceMethod(c, s, hook, method_getTypeEncoding(m)); }
#include "library-real.inc"

static UIView *gLibrary, *gWrap;
static void LibraryUp(void) { gLibrary = [[UIView alloc] initWithFrame:gGlass.bounds]; [gGlass addSubview:gLibrary]; gWrap = [[UIView alloc] initWithFrame:gLibrary.bounds]; [gLibrary addSubview:gWrap]; }
static CGPoint Mid(CGRect r) { return CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)); }
static CGPoint Drawn(SBIconView *v, unsigned long long i) {   // (the middle of the small tile one sees in the icon: its content stands under the icon's own turn)
    UIView *in = [[UIView alloc] initWithFrame:v.bounds]; [v addSubview:in]; CGPoint p = [in convertPoint:i ? Mid(Small(v, i)) : Mid(v.bounds) toView:gGlass]; [in removeFromSuperview]; return p;
}
static double Apart(CGPoint a, CGPoint b) { return hypot(a.x - b.x, a.y - b.y); }
int main(void) { @autoreleasepool {
#ifdef DS_HAS_LIBRARY
    DMDockSideHookLibrary();
#endif
    for (int side = MSBDDockBottom; side <= MSBDDockRight; side++) {
        const char *n = SideName(side);
        for (int end = 0; end < 2; end++) {
            __block int all = 0, wrong = 0, small = 0, changed = 0, hung = 0, sizes = 0; __block double worst = 0, worstSmall = 0; __block NSString *first = nil;
            EveryStage(side, ^(Stage s, NSString *name) { for (int ghost = 0; ghost < 2; ghost++) {
                Stage at = s; at.away = 0; StageUp(at);
                int lib = end ? s.icons - 1 : 1; CGPoint want[4]; for (int i = 0; i < 4; i++) want[i] = Drawn(gIcons[lib], i);
                CGPoint rest = gIcons[lib].layer.position;
                if (ghost) {   // (the Dock's views stand at rest already, on the glass it is still away)
                    if (!s.away) return;
                    gGhost = [CALayer layer]; gGhost.bounds = gIcons[lib].layer.bounds; gGhost.affineTransform = gIcons[lib].transform; [gHost.layer addSublayer:gGhost];
                    CGPoint p = [gList.layer convertPoint:rest toLayer:gHost.layer]; p.y += 90; gGhost.position = p; [gIcons[lib].layer setValue:gGhost forKey:@"msbdSeen"];
                } else { StageUp(s); gGhost = nil; }
                LibraryUp();
                SBIconView *icon = gIcons[lib]; SBHModalLibraryPresenter *ctx = [SBHModalLibraryPresenter new]; ctx.icon = icon;
                SBHLibraryZoomAnimator *z = [SBHLibraryZoomAnimator new]; z.source = icon;
                CALayer *now = gGhost ?: icon.layer; CGRect from = [now convertRect:now.bounds toLayer:gWin.layer];   // (where the flight starts to follow the icon)
                if (s.turned) from = [gWrap convertRect:from fromView:nil];
                for (unsigned long long i = 0; i < 4; i++) {
                    CGRect f = [z _sourceFrameForPodViewAtIndex:i inCoordinateSpace:gWrap withContext:ctx forUnscaledPositioning:i & 1];
                    CGRect raw = [now convertRect:i ? Small(icon, i) : icon.bounds toLayer:gWin.layer]; raw = [gWrap convertRect:raw fromView:nil];
                    all++;
                    if (hypot(f.size.width - raw.size.width, f.size.height - raw.size.height) > 0.01) sizes++;
                    if (!side && memcmp(&f, &raw, sizeof f)) changed++;
                    gHangs = 0; [z _matchMoveTargetView:gWrap withSourceView:icon usingSourceFrame:from targetFrame:gWrap.frame];
                    CGPoint land = Mid(f);
                    if (gHangs) {   // (the pin is where the view's middle goes, wherever the icon carries it: here until the Dock is at rest)
                        hung++;
                        double by = icon.transform.a, cw = icon.bounds.size.width / 2 * by, ch = icon.bounds.size.height / 2 * by;   // (what a magnified icon does to a match-move is tools/test-dockzoom.sh's matter)
                        CGPoint v = CGPointApplyAffineTransform(CGPointMake(gPin.x - cw, gPin.y - ch), MSBDDockSideHostTransform(side)), mid = CGPointMake(want[0].x + v.x, want[0].y + v.y);
                        land.x += mid.x - gWrap.center.x; land.y += mid.y - gWrap.center.y;
                    }
                    double d = Apart(land, want[i]);
                    if (i) { worstSmall = fmax(worstSmall, d); if (d > 0.02) small++; } else { worst = fmax(worst, d); if (d > 0.02) wrong++; }
                    if (d > 0.02 && !first) first = [NSString stringWithFormat:@"%@%s, tile %llu: %.1f pt", name, ghost ? " on the glass" : "", i, d];
                }
                [gLibrary removeFromSuperview]; [gGhost removeFromSuperlayer]; gGhost = nil;
            } });
            const char *w = end ? "at the far end" : "next to Finder";
            Row(all > 1000 && wrong == 0, [NSString stringWithFormat:@"%s, %s: the library's first tile lands on its icon (%d wrong, worst %.2f pt)%@", n, w, wrong, worst, first ? [@" -- " stringByAppendingString:first] : @""]);
            Row(small == 0, [NSString stringWithFormat:@"%s, %s: the small tiles land on the ones in the icon (%d wrong, worst %.2f pt)", n, w, small, worstSmall]);
            Row(sizes == 0, [NSString stringWithFormat:@"%s, %s: in iPadOS's own size (%d not)", n, w, sizes]);
            if (side) Row(hung == 0, [NSString stringWithFormat:@"%s, %s: no tile hangs on the turned icon (%d of %d)", n, w, hung, all]);
            else Row(changed == 0 && hung == all, [NSString stringWithFormat:@"the bottom, %s: iPadOS's own places, bit for bit, and its own match-move (%d changed, %d of %d hung)", w, changed, hung, all]);
        }
    }
    for (int side = MSBDDockLeft; side <= MSBDDockRight; side++) {
        const char *n = SideName(side);
        StageUp((Stage){ side, 16, { 1366, 1024 }, NO, NO, 9, 60, 0.85, 6, 8, -1, 1, 1 }); LibraryUp();
        SBHLibraryZoomAnimator *z = [SBHLibraryZoomAnimator new]; SBHModalLibraryPresenter *ctx = [SBHModalLibraryPresenter new]; z.source = ctx.icon = gIcons[1];
        CGRect a = [z _sourceFrameForPodViewAtIndex:1 inCoordinateSpace:nil withContext:ctx forUnscaledPositioning:NO], b = Small(gIcons[1], 1);
        Row(!memcmp(&a, &b, sizeof a), [NSString stringWithFormat:@"%s: asked for the size alone, iPadOS's answer", n]);
        UIView *lying = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 900, 900)]; lying.transform = CGAffineTransformMakeRotation(0.3); [gLibrary addSubview:lying];
        a = [z _sourceFrameForPodViewAtIndex:1 inCoordinateSpace:lying withContext:ctx forUnscaledPositioning:NO]; b = [lying convertRect:[gIcons[1].layer convertRect:Small(gIcons[1], 1) toLayer:gWin.layer] fromView:nil];
        Row(Apart(Mid(a), Mid(b)) < 0.01, [NSString stringWithFormat:@"%s: a space that is not upright keeps iPadOS's answer", n]);
        KOddContext *odd = [KOddContext new]; odd.icon = gIcons[1];
        a = [z _sourceFrameForPodViewAtIndex:1 inCoordinateSpace:gWrap withContext:odd forUnscaledPositioning:NO]; b = [gWrap convertRect:[gIcons[1].layer convertRect:Small(gIcons[1], 1) toLayer:gWin.layer] fromView:nil];
        Row(Apart(Mid(a), Mid(b)) < 0.01, [NSString stringWithFormat:@"%s: a context of another shape is not asked", n]);
        SBIconView *page = [[SBIconView alloc] initWithFrame:CGRectMake(400, 300, 76, 76)]; page.scale = 1; page.pic = [[SBIconImageView alloc] initWithFrame:CGRectMake(8, 8, 60, 60)]; [page addSubview:page.pic]; [gGlass addSubview:page]; z.source = ctx.icon = page;
        a = [z _sourceFrameForPodViewAtIndex:0 inCoordinateSpace:gWrap withContext:ctx forUnscaledPositioning:NO]; gHangs = 0; [z _matchMoveTargetView:gWrap withSourceView:page usingSourceFrame:a targetFrame:a];
        Row(CGRectEqualToRect(a, CGRectMake(400, 300, 76, 76)) && gHangs == 1, [NSString stringWithFormat:@"%s: a library whose icon is not in the Dock is iPadOS's own matter", n]);
    }
    printf("%d rows, %d failed\n", gRows, gFails);
    return gFails ? 1 : 0;
} }
