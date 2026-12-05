// test-desktoppageframe-ui.m -- Mac Catalyst UIKit proof: 1.8.9.5's convertRect:/frame formula throws CALayerInvalidGeometry (NaN position)
// on a real UIView with an autoresizing child under Cylinder's 3D perspective transforms, whereas Desktop.h's real cut-out code never throws.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdio.h>

static int fails = 0;
#define T(cond, msg) do { if (cond) printf("PASS    %s\n", msg); else { printf("FAIL    %s\n", msg); fails = 1; } } while (0)
static BOOL Same(CGRect a, CGRect b) {
    return fabs(a.origin.x - b.origin.x) < 1e-4 && fabs(a.origin.y - b.origin.y) < 1e-4
        && fabs(a.size.width - b.size.width) < 1e-4 && fabs(a.size.height - b.size.height) < 1e-4;
}

#include "dpf-guards.inc"
#include "dpf-page.inc"

@interface DPFUIDesktop : UIView {
@public
    UIView *_list;
}
- (void)dm_followPage;
@end
@implementation DPFUIDesktop
#include "dpf-follow.inc"
@end

static CGRect Old1895PageFrameIn(UIView *list) {
    UIView *scroll = list.superview;
    CGFloat pw = scroll.bounds.size.width;
    if (!list || ![scroll isKindOfClass:[UIScrollView class]] || pw < 100.0) return list.bounds;
    CGRect page = CGRectMake(round(list.frame.origin.x / pw) * pw, list.frame.origin.y, pw, list.frame.size.height);
    return CGRectEqualToRect(page, list.frame) ? list.bounds : [list convertRect:page fromView:scroll];
}

static CATransform3D CylRotate(CATransform3D t, CGFloat persp, CGFloat angle, CGFloat x, CGFloat y, CGFloat z) {
    if (x != 0.0 || y != 0.0) t.m34 = -1.0 / persp;
    return CATransform3DRotate(t, angle, x, y, z);
}

int main(void) { @autoreleasepool {
    CGFloat pw = 1024.0, ph = 1366.0, persp = 0.5 * (pw + ph);

    // 1. Reproduce the exact 1.8.9.5 CALayerInvalidGeometry exception in real UIKit
    {
        UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
        UIView *list = [[UIView alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
        [sc addSubview:list];
        UIView *oldDesk = [[UIView alloc] initWithFrame:list.bounds];
        UIView *notes = [[UIView alloc] initWithFrame:oldDesk.bounds];
        notes.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [oldDesk addSubview:notes];
        [list addSubview:oldDesk];

        int caught = 0;
        for (int step = 750; step <= 1020; step += 10) {
            sc.contentOffset = CGPointMake(step, 0);
            CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -pw * 0.5, 0, 0);
            t = CylRotate(t, persp, -(step / pw) * M_PI_2, 0, 1, 0);
            list.layer.transform = CATransform3DTranslate(t, pw * 0.5, 0, 0);
            @try {
                oldDesk.frame = Old1895PageFrameIn(list);
                list.layer.transform = CATransform3DIdentity;
                oldDesk.frame = Old1895PageFrameIn(list);
            } @catch (NSException *e) {
                if ([e.name isEqualToString:@"CALayerInvalidGeometry"]) caught++;
            }
        }
        T(caught > 0, "UIKit (Mac Catalyst): 1.8.9.5 formula raises CALayerInvalidGeometry (NaN position) under 3D cube scroll");
    }

    // 2. Real Desktop.h code on real UIKit UIScrollView + UIView + autoresizing child: 0 exceptions across all 4 Cylinder 3D modes + side-Dock
    {
        UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
        UIView *list = [[UIView alloc] initWithFrame:CGRectMake(28.0, 0, pw, ph)]; // Side Dock Left +28 pt
        [sc addSubview:list];
        DPFUIDesktop *desk = [[DPFUIDesktop alloc] initWithFrame:CGRectZero];
        desk->_list = list;
        desk.frame = DMDesktopPageFrameIn(list);
        UIView *notes = [[UIView alloc] initWithFrame:desk.bounds];
        notes.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [desk addSubview:notes];
        [list addSubview:desk];

        int exc = 0;
        BOOL geomOK = Same(desk.frame, CGRectMake(-28.0, 0, pw, ph));
        for (int mode = 0; mode < 4; mode++) {
            for (int step = 0; step <= (int)pw; step += 8) {
                CGFloat offset = (CGFloat)step, pct = offset / pw;
                sc.contentOffset = CGPointMake(offset, 0);
                list.layer.transform = CATransform3DIdentity;
                list.center = CGPointMake(28.0 + pw * 0.5, ph * 0.5);
                if (mode == 0) {
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, pct * M_PI_2, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, pw * 0.5, 0, 0);
                } else if (mode == 1) {
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, -pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, -pct * M_PI_2, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, pw * 0.5, 0, 0);
                } else if (mode == 2) {
                    list.center = CGPointMake(pw * 0.5 + offset, ph * 0.5);
                    list.layer.transform = CylRotate(CATransform3DIdentity, persp, -pct * M_PI, 0, 1, 0);
                } else {
                    list.center = CGPointMake(pw * 0.5 + offset, ph * 0.5);
                    CATransform3D t = CATransform3DTranslate(CATransform3DIdentity, pw * 0.5, 0, 0);
                    t = CylRotate(t, persp, pct * M_PI, 0, 1, 0);
                    list.layer.transform = CATransform3DTranslate(t, -pw * 0.5, 0, 0);
                }
                @try {
                    [desk dm_followPage];
                } @catch (NSException *e) {
                    exc++;
                }
                if (!Same(desk.frame, CGRectMake(-28.0, 0, pw, ph)) || !DMDesktopFrameOK(notes.frame)) geomOK = NO;
            }
            // Settle back at rest on page 2
            sc.contentOffset = CGPointMake(pw, 0);
            list.layer.transform = CATransform3DIdentity;
            list.center = CGPointMake(28.0 + pw * 0.5, ph * 0.5);
            @try { [desk dm_followPage]; } @catch (NSException *e) { exc++; }
            if (!Same(desk.frame, CGRectMake(-28.0, 0, pw, ph)) || !DMDesktopFrameOK(notes.frame)) geomOK = NO;
        }
        T(exc == 0 && geomOK, "UIKit (Mac Catalyst): Desktop.h page-frame + guards have 0 exceptions and keep (-28, 0, 1024, 1366) + child bounds");
    }

    printf("%s\n", fails ? "test-desktoppageframe-ui: FAILED" : "test-desktoppageframe-ui: all passed");
    return fails;
} }
