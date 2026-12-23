// test-appiconclip.m -- Mac test (Mac Catalyst) of common/AppIconClip.h: the clip the app icon views (About, Force Quit, Today
// notifications) put on a picture from the system's icon lookup -- the stock corner while no icon theme engine shapes the app icons,
// else the Home Screen's shape the desktop publishes (common/DesktopAppCorner.h, MSBD_DESKTOP_THEMECORNER_STATE), using
// MSBDDesktopCornerPathCreate via a CAShapeLayer mask so rounded/squircle/circle themes match without continuous-corner pinching.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <notify.h>
#include <math.h>
#include "AppIconClip.h"

static int fails = 0;
static void ok(const char *what, BOOL yes) { printf("%s  %s\n", yes ? "PASS" : "FAIL", what); if (!yes) fails++; }
static BOOL Near(double a, double b) { return fabs(a - b) < 1e-6; }
static void Publish(unsigned long long state) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID) notify_register_check(MSBD_DESKTOP_THEMECORNER_STATE, &token);
    notify_set_state(token, state);
}
static BOOL PathMaskMatchesSide(CALayer *l, CGFloat side) {
    if (![l.mask isKindOfClass:[CAShapeLayer class]]) return NO;
    CAShapeLayer *m = (CAShapeLayer *)l.mask;
    if (!m.path) return NO;
    CGRect bb = CGPathGetBoundingBox(m.path);
    return Near(m.frame.size.width, side) && Near(m.frame.size.height, side)
        && Near(bb.origin.x, 0.0) && Near(bb.origin.y, 0.0)
        && Near(bb.size.width, side) && Near(bb.size.height, side)
        && Near(l.cornerRadius, 0.0) && !l.masksToBounds;
}

int main(void) {
    @autoreleasepool {
        CALayer *l = [CALayer layer];
        Publish(0);
        MSBDAppIconClipLayer(l, 72.0, 72.0 * 0.225);
        ok("nothing published: the stock clip (72 pt: 16.2 pt), continuous, masks to bounds, no path mask",
           l.mask == nil && Near(l.cornerRadius, 72.0 * 0.225) && l.masksToBounds && [l.cornerCurve isEqualToString:kCACornerCurveContinuous]);
        Publish(MSBDDesktopThemeCornerState(0.225, 0));
        MSBDAppIconClipLayer(l, 30.0, 7.0);
        ok("iPadOS's own shape, no engine: the stock clip exactly as it was (7 pt on 30 pt)",
           l.mask == nil && Near(l.cornerRadius, 7.0) && l.masksToBounds && [l.cornerCurve isEqualToString:kCACornerCurveContinuous]);
        unsigned long long eng = MSBDDesktopThemeCornerStateEx(0.39, 0, 1);
        Publish(eng);
        ok("the published state is the engine's shape", MSBDAppIconThemeCornerState() == eng);
        // Zero-bounds layer (Force Quit creates UIImageView at CGRectZero before layoutSubviews) still gets explicit side x side path mask.
        l.bounds = CGRectZero;
        MSBDAppIconClipLayer(l, 72.0, 72.0 * 0.225);
        ok("an engine's squircle (0.39 of 72 pt): desktop path CAShapeLayer mask, no continuous-corner pinch",
           PathMaskMatchesSide(l, 72.0));
        MSBDAppIconClipLayer(l, 30.0, 30.0 * 0.225);
        ok("  ... at another side (0.39 of 30 pt, zero-bounds layer): 30 x 30 path mask",
           PathMaskMatchesSide(l, 30.0));
        // Transitioning from path mask back to custom shape clears layer.mask and disables masksToBounds.
        Publish(MSBDDesktopThemeCornerStateEx(0.2, 1, 1));
        MSBDAppIconClipLayer(l, 72.0, 72.0 * 0.225);
        ok("an engine's own shape: unclipped (mask cleared, cornerRadius 0, masksToBounds NO)",
           l.mask == nil && Near(l.cornerRadius, 0.0) && !l.masksToBounds);
        // Square (corner 0): mask cleared, cornerRadius 0, masksToBounds YES.
        Publish(MSBDDesktopThemeCornerStateEx(0, 0, 1));
        MSBDAppIconClipLayer(l, 72.0, 72.0 * 0.225);
        ok("an engine's square (corner 0): no rounding, mask cleared, masksToBounds YES",
           l.mask == nil && Near(l.cornerRadius, 0.0) && l.masksToBounds);
        // Transitioning back from path mask to stock clears layer.mask and restores exact stock clip.
        Publish(MSBDDesktopThemeCornerStateEx(0.5, 0, 1));
        MSBDAppIconClipLayer(l, 72.0, 72.0 * 0.225);
        ok("an engine's circle (0.5 of 72 pt): desktop path CAShapeLayer mask", PathMaskMatchesSide(l, 72.0));
        Publish(0);
        MSBDAppIconClipLayer(l, 30.0, 7.0);
        ok("back to stock after a path mask: mask cleared and stock 7 pt clip restored",
           l.mask == nil && Near(l.cornerRadius, 7.0) && l.masksToBounds && [l.cornerCurve isEqualToString:kCACornerCurveContinuous]);
        MSBDAppIconClipLayer(nil, 72.0, 16.2);
        ok("no layer: nothing done", YES);
    }
    printf("test-appiconclip: %d failure(s)\n", fails);
    return fails ? 1 : 0;
}
