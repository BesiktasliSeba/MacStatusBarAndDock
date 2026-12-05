// FEATURE: desktop-notes
// test-desktoppageframe.m -- Mac ASan + UBSan test of Desktop.h's page-frame geometry and frame guards.
// Cuts DMDesktopRectFinite, DMDesktopFrameOK, DMDesktopUntransformedFrameInSuperview, DMDesktopPageFrameIn, -setFrame: and -dm_followPage
// directly out of statusbar/Desktop.h and exercises them against real QuartzCore CALayer 3D perspective transforms (m34 != 0), NaN / inf /
// CGRectInfinite / empty inputs, and side-Dock shifted and narrowed icon lists (commit ebc29b27).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <CoreGraphics/CoreGraphics.h>
#include <float.h>
#include <math.h>
#include <stdio.h>

static int fails = 0;
#define T(cond, msg) do { if (cond) printf("PASS    %s\n", msg); else { printf("FAIL    %s\n", msg); fails = 1; } } while (0)
static BOOL Same(CGRect a, CGRect b) {
    return fabs(a.origin.x - b.origin.x) < 1e-4 && fabs(a.origin.y - b.origin.y) < 1e-4
        && fabs(a.size.width - b.size.width) < 1e-4 && fabs(a.size.height - b.size.height) < 1e-4;
}

// Minimal UIView / UIScrollView stand-ins backed by real QuartzCore CALayer so native macOS clang -fsanitize=address,undefined runs
// the exact Desktop.h code against real Core Animation 3D perspective matrices.
@interface UIView : NSObject {
@protected
    CALayer *_layer;
    __weak UIView *_superview;
    NSMutableArray<UIView *> *_subviews;
}
@property (nonatomic, readonly) CALayer *layer;
@property (nonatomic, readonly, weak) UIView *superview;
@property (nonatomic) CGRect bounds;
@property (nonatomic) CGPoint center;
@property (nonatomic) CGRect frame;
- (instancetype)initWithFrame:(CGRect)frame;
- (void)addSubview:(UIView *)v;
- (CGRect)convertRect:(CGRect)r fromView:(UIView *)v;
@end

@implementation UIView
- (CALayer *)layer { return _layer; }
- (UIView *)superview { return _superview; }
- (instancetype)init { return [self initWithFrame:CGRectZero]; }
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super init])) return nil;
    _layer = [CALayer layer];
    _layer.anchorPoint = CGPointMake(0.5, 0.5);
    _subviews = [NSMutableArray array];
    [self setFrame:frame];
    return self;
}
- (CGRect)bounds { return _layer.bounds; }
- (void)setBounds:(CGRect)b { _layer.bounds = b; }
- (CGPoint)center { return _layer.position; }
- (void)setCenter:(CGPoint)c { _layer.position = c; }
- (CGRect)frame { return _layer.frame; }
- (void)setFrame:(CGRect)f { _layer.frame = f; }
- (void)addSubview:(UIView *)v {
    if (!v) return;
    v->_superview = self;
    [_subviews addObject:v];
    [_layer addSublayer:v->_layer];
}
- (CGRect)convertRect:(CGRect)r fromView:(UIView *)v {
    if (!v) return r;
    return [_layer convertRect:r fromLayer:v->_layer];
}
@end

@interface UIScrollView : UIView
@property (nonatomic) CGPoint contentOffset;
- (void)setRawContentOffset:(CGPoint)co;
@end
@implementation UIScrollView
- (void)setContentOffset:(CGPoint)co {
    _contentOffset = co;
    CGRect b = self.bounds;
    b.origin = co;
    self.bounds = b;
}
- (void)setRawContentOffset:(CGPoint)co { _contentOffset = co; }
@end

// Cut directly from statusbar/Desktop.h by test-desktoppageframe.sh:
#include "dpf-guards.inc"
#include "dpf-page.inc"

@interface DPFDesktop : UIView {
@public
    UIView *_list;
}
- (void)dm_followPage;
@end
@implementation DPFDesktop
#include "dpf-follow.inc"
@end

static CATransform3D CylRotate(CATransform3D t, CGFloat persp, CGFloat angle, CGFloat x, CGFloat y, CGFloat z) {
    if (x != 0.0 || y != 0.0) t.m34 = -1.0 / persp;
    return CATransform3DRotate(t, angle, x, y, z);
}

int main(void) { @autoreleasepool {
    // 1. Predicate guards: reject CGRectNull, CGRectInfinite (DBL_MAX), NaN, infinities, empty, negative, out-of-range
    T(!DMDesktopRectFinite(CGRectNull) && !DMDesktopFrameOK(CGRectNull), "guards: CGRectNull refused");
    CGRect dblInf = CGRectMake(-8.988465674311579e+307, -8.988465674311579e+307, DBL_MAX, DBL_MAX);
    T(!DMDesktopRectFinite(CGRectInfinite) && !DMDesktopRectFinite(dblInf) && !DMDesktopFrameOK(dblInf),
      "guards: CGRectInfinite / DBL_MAX (from singular 3D convertRect:) refused");
    T(DMDesktopRectFinite(CGRectZero) && !DMDesktopFrameOK(CGRectZero), "guards: CGRectZero is finite but refused as a non-empty frame");
    T(!DMDesktopFrameOK(CGRectMake(0, 0, 0, 768)) && !DMDesktopFrameOK(CGRectMake(0, 0, 1024, 0)) && !DMDesktopFrameOK(CGRectMake(0, 0, -20, 100)),
      "guards: zero-width, zero-height, and negative-size rects refused");
    T(!DMDesktopFrameOK(CGRectMake(NAN, 0, 100, 100)) && !DMDesktopFrameOK(CGRectMake(0, INFINITY, 100, 100))
      && !DMDesktopFrameOK(CGRectMake(0, 0, NAN, 100)) && !DMDesktopFrameOK(CGRectMake(0, 0, 100, -INFINITY))
      && !DMDesktopFrameOK(CGRectMake(2e6, 0, 100, 100)),
      "guards: NaN, +-infinity, and >1e6 coordinates refused");
    T(DMDesktopFrameOK(CGRectMake(0, 0, 1024, 1366)) && DMDesktopFrameOK(CGRectMake(-54.5, 0, 1194, 834)),
      "guards: normal and negative-origin side-Dock page rects accepted");

    // 2. Side-Dock offsets at rest (commit ebc29b27: 11-inch 1194x834, 9.7-inch 1024x768 + RTL, 12.9-inch 1366x1024)
    {
        UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        UIView *list = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        [sc addSubview:list];
        T(Same(DMDesktopPageFrameIn(list), CGRectMake(0, 0, 1194, 834)), "side-Dock: bottom Dock -> list.bounds (0, 0, 1194, 834)");

        list.frame = CGRectMake(27.25, 0, 1194, 834);
        T(Same(DMDesktopPageFrameIn(list), CGRectMake(-27.25, 0, 1194, 834)), "side-Dock: Left Dock shifted +27.25 -> (-27.25, 0, 1194, 834)");

        list.frame = CGRectMake(54.5, 0, 1139.5, 834);
        T(Same(DMDesktopPageFrameIn(list), CGRectMake(-54.5, 0, 1194, 834)), "side-Dock: Left Dock narrowed (54.5, w=1139.5) -> (-54.5, 0, 1194, 834)");

        list.frame = CGRectMake(-27.25, 0, 1194, 834);
        T(Same(DMDesktopPageFrameIn(list), CGRectMake(27.25, 0, 1194, 834)), "side-Dock: Right Dock shifted -27.25 -> (+27.25, 0, 1194, 834)");

        list.frame = CGRectMake(0, 0, 1139.5, 834);
        T(Same(DMDesktopPageFrameIn(list), CGRectMake(0, 0, 1194, 834)), "side-Dock: Right Dock narrowed (0, w=1139.5) -> (0, 0, 1194, 834)");

        // RTL page 1 at x = 3 * 1024 = 3072 on a 4-page 1024x768 screen with Left Dock (+24.0)
        UIScrollView *rtl = [[UIScrollView alloc] initWithFrame:CGRectMake(3072, 0, 1024, 768)];
        rtl.contentOffset = CGPointMake(3072, 0);
        UIView *rtlList = [[UIView alloc] initWithFrame:CGRectMake(3096, 0, 1024, 768)];
        [rtl addSubview:rtlList];
        T(Same(DMDesktopPageFrameIn(rtlList), CGRectMake(-24.0, 0, 1024, 768)), "side-Dock: RTL page 1 at x=3072 shifted +24 -> (-24, 0, 1024, 768)");
    }

    // 3. 3D perspective transforms (m34 != 0) across full scroll 0..pw (Cube Inside, Cube Outside, Page Flip, Hinge, camera-plane w=0)
    {
        CGFloat pw = 1024.0, ph = 1366.0, persp = 0.5 * (pw + ph);
        UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
        UIView *list = [[UIView alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
        [sc addSubview:list];
        DPFDesktop *desk = [[DPFDesktop alloc] initWithFrame:CGRectZero];
        desk->_list = list;
        desk.frame = DMDesktopPageFrameIn(list);
        [list addSubview:desk];

        BOOL all3DOK = YES;
        for (int mode = 0; mode < 5; mode++) {
            for (int step = 0; step <= (int)pw; step += 4) {
                CGFloat offset = (CGFloat)step, pct = offset / pw;
                sc.contentOffset = CGPointMake(offset, 0);
                list.layer.transform = CATransform3DIdentity;
                list.center = CGPointMake(pw * 0.5, ph * 0.5);
                if (mode == 0) { // Cube Inside
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, pct * M_PI_2, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, pw * 0.5, 0, 0);
                } else if (mode == 1) { // Cube Outside
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, -pct * M_PI_2, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, pw * 0.5, 0, 0);
                } else if (mode == 2) { // Page Flip (pins center.x to offset + pw/2, passes through -90 deg)
                    list.center = CGPointMake(pw * 0.5 + offset, ph * 0.5);
                    list.layer.transform = CylRotate(CATransform3DIdentity, persp, -pct * M_PI, 0, 1, 0);
                } else if (mode == 3) { // Hinge (pins center.x to offset + pw/2)
                    list.center = CGPointMake(pw * 0.5 + offset, ph * 0.5);
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, pct * M_PI, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, -pw * 0.5, 0, 0);
                } else { // Tight perspective m34 = -1/500 crossing w == 0 camera plane
                    list.layer.transform = CylRotate(CATransform3DIdentity, 500.0, -pct * M_PI, 0, 1, 0);
                }
                CGRect pf = DMDesktopPageFrameIn(list);
                [desk dm_followPage];
                if (!DMDesktopFrameOK(pf) || !Same(pf, CGRectMake(0, 0, pw, ph)) || !Same(desk.frame, CGRectMake(0, 0, pw, ph))) {
                    all3DOK = NO;
                }
            }
        }
        T(all3DOK, "3D perspective scroll (Cube Inside, Cube Outside, Page Flip, Hinge, m34=-1/500): always finite (0, 0, 1024, 1366)");

        // Side-Dock Left (+28 pt on 1366x1024 landscape) combined with 3D perspective Cube Outside + Page Flip
        UIScrollView *lsc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        UIView *llist = [[UIView alloc] initWithFrame:CGRectMake(28.0, 0, 1366, 1024)];
        [lsc addSubview:llist];
        DPFDesktop *ldesk = [[DPFDesktop alloc] initWithFrame:CGRectZero];
        ldesk->_list = llist;
        ldesk.frame = DMDesktopPageFrameIn(llist);
        [llist addSubview:ldesk];
        BOOL side3DOK = Same(ldesk.frame, CGRectMake(-28.0, 0, 1366, 1024));
        for (int step = 0; step <= 1366; step += 8) {
            CGFloat offset = (CGFloat)step, pct = offset / 1366.0;
            lsc.contentOffset = CGPointMake(offset, 0);
            llist.layer.transform = CATransform3DIdentity;
            llist.center = CGPointMake(28.0 + 683.0, 512.0);
            CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -683.0, 0, 0);
            t = CylRotate(t, 1195.0, -pct * M_PI_2, 0, 1, 0);
            llist.layer.transform = CATransform3DTranslate(t, 683.0, 0, 0);
            CGRect pf = DMDesktopPageFrameIn(llist);
            [ldesk dm_followPage];
            if (!Same(pf, CGRectMake(-28.0, 0, 1366, 1024)) || !Same(ldesk.frame, CGRectMake(-28.0, 0, 1366, 1024))) side3DOK = NO;
            // Also Page Flip pinning center.x to offset + 683: ldesk keeps its (-28, 0, 1366, 1024) resting frame
            if (step > 4 && step < 1362) {
                llist.center = CGPointMake(offset + 683.0, 512.0);
                llist.layer.transform = CylRotate(CATransform3DIdentity, 1195.0, -pct * M_PI, 0, 1, 0);
                [ldesk dm_followPage];
                if (!Same(ldesk.frame, CGRectMake(-28.0, 0, 1366, 1024))) side3DOK = NO;
            }
        }
        T(side3DOK, "3D perspective scroll + Side Dock Left (+28 pt): keeps (-28, 0, 1366, 1024) throughout");
    }

    // 4. NaN / +-inf / empty / nil inputs: DMDesktopPageFrameIn & -setFrame: / -dm_followPage keep the last good frame
    {
        UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        UIView *list = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        [sc addSubview:list];
        DPFDesktop *desk = [[DPFDesktop alloc] initWithFrame:CGRectZero];
        desk->_list = list;
        desk.frame = DMDesktopPageFrameIn(list);
        [list addSubview:desk];
        CGRect good = CGRectMake(0, 0, 1024, 768);

        T(!DMDesktopFrameOK(DMDesktopPageFrameIn(nil)), "nil list -> empty CGRectZero (not FrameOK)");

        // Corrupt scroll contentOffset with NaN / inf
        [sc setRawContentOffset:CGPointMake(NAN, INFINITY)];
        CGRect r_co = DMDesktopPageFrameIn(list);
        [desk dm_followPage];
        T(DMDesktopFrameOK(r_co) && Same(desk.frame, good), "NaN / inf contentOffset: desktop keeps good frame");

        // Corrupt list.bounds to zero / CGRectNull / NaN -> dm_followPage keeps last good frame
        list.bounds = CGRectZero;
        [desk dm_followPage];
        T(Same(desk.frame, good), "empty list.bounds: dm_followPage keeps last good frame");

        // Direct setFrame: with CGRectZero, CGRectNull, CGRectInfinite, NaN, +-inf -> keeps last good frame
        CGRect bads[] = {
            CGRectZero, CGRectNull, CGRectInfinite, dblInf,
            CGRectMake(NAN, 0, 1024, 768), CGRectMake(0, -INFINITY, 1024, 768),
            CGRectMake(0, 0, NAN, 768), CGRectMake(0, 0, 0, 768), CGRectMake(0, 0, -5, 768)
        };
        BOOL keptAll = YES;
        for (size_t i = 0; i < sizeof(bads) / sizeof(bads[0]); i++) {
            desk.frame = bads[i];
            if (!Same(desk.frame, good)) keptAll = NO;
        }
        T(keptAll, "-setFrame: refuses empty, CGRectNull, CGRectInfinite, DBL_MAX, NaN, and +-inf; keeps last good frame");
    }

    printf("%s\n", fails ? "test-desktoppageframe (ASan): FAILED" : "test-desktoppageframe (ASan): all passed");
    return fails;
} }
