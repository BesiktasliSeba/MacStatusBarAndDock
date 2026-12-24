// PixelGrid.h -- layout-time 1/scale pixel-grid snapping across @1x external displays, @2x/@3x Retina panels,
// and non-integer effective scales. Plain C11 in the first half (Mac unit + sanitizer tested by tools/test-pixelgrid.sh);
// public UIKit screen-scale helpers in the Objective-C half below.
//
// Rules:
//  1. Snap at layout / settle time only -- never per frame and never while a view carries a non-resting scale or
//     free-angle rotation transform (MSBDTransformIsResting: Dock magnification, spring bounces and 45-deg grips stay
//     sub-pixel smooth).
//  2. Always snap to the target window's own screen scale (window.windowScene.screen / window.screen), never a
//     hardcoded [UIScreen mainScreen].scale or * 2.0 / 2.0.
//  3. Round each coordinate independently to 1/scale (max shift <= 0.5 / scale pt: <= 0.25 pt on @2x, <= 0.5 pt on @1x),
//     never CGRectIntegral (which rounds to @1x and inflates widths by up to 1 pt).
#ifndef MSBD_PIXEL_GRID_H
#define MSBD_PIXEL_GRID_H

#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>
#include <math.h>

static inline CGFloat MSBDPixelValidScale(CGFloat scale) {
    return (isfinite(scale) && scale >= 0.5 && scale <= 16.0) ? scale : 2.0;
}

static inline CGFloat MSBDPixelRound(CGFloat v, CGFloat scale) {
    if (!isfinite(v)) return v;
    CGFloat s = MSBDPixelValidScale(scale);
    return round(v * s) / s;
}

static inline CGFloat MSBDPixelHairline(CGFloat scale) {
    CGFloat s = MSBDPixelValidScale(scale);
    return 1.0 / (s >= 1.0 ? s : 1.0);
}

static inline CGFloat MSBDPixelCenter(CGFloat container, CGFloat item, CGFloat scale) {
    if (!isfinite(container) || !isfinite(item)) return (container - item) * 0.5;
    return MSBDPixelRound((container - item) * 0.5, scale);
}

static inline CGPoint MSBDPixelSnapPoint(CGPoint p, CGFloat scale) {
    return CGPointMake(MSBDPixelRound(p.x, scale), MSBDPixelRound(p.y, scale));
}

static inline CGSize MSBDPixelSnapSize(CGSize z, CGFloat scale) {
    return CGSizeMake(MSBDPixelRound(z.width, scale), MSBDPixelRound(z.height, scale));
}

static inline CGRect MSBDPixelSnapOrigin(CGRect r, CGFloat scale) {
    if (CGRectIsNull(r) || CGRectIsInfinite(r)) return r;
    if (!isfinite(r.origin.x) || !isfinite(r.origin.y) || !isfinite(r.size.width) || !isfinite(r.size.height)) return r;
    return CGRectMake(MSBDPixelRound(r.origin.x, scale), MSBDPixelRound(r.origin.y, scale), r.size.width, r.size.height);
}

static inline CGRect MSBDPixelSnapRect(CGRect r, CGFloat scale) {
    if (CGRectIsNull(r) || CGRectIsInfinite(r)) return r;
    if (!isfinite(r.origin.x) || !isfinite(r.origin.y) || !isfinite(r.size.width) || !isfinite(r.size.height)) return r;
    return CGRectMake(MSBDPixelRound(r.origin.x, scale),
                      MSBDPixelRound(r.origin.y, scale),
                      MSBDPixelRound(r.size.width, scale),
                      MSBDPixelRound(r.size.height, scale));
}

// Snaps a view's center so that its resulting top-left origin (center - size * 0.5) lands on an exact 1/scale boundary
// even when size has an odd point dimension on @1x.
static inline CGPoint MSBDPixelSnapCenterForSize(CGPoint c, CGSize sz, CGFloat scale) {
    if (!isfinite(c.x) || !isfinite(c.y) || !isfinite(sz.width) || !isfinite(sz.height)) return c;
    CGFloat ox = MSBDPixelRound(c.x - sz.width * 0.5, scale);
    CGFloat oy = MSBDPixelRound(c.y - sz.height * 0.5, scale);
    return CGPointMake(ox + sz.width * 0.5, oy + sz.height * 0.5);
}

// Effective physical pixels per point when an external display's Stage Manager backing store (@2x, e.g. 3840x2160)
// outputs to a lower physical mode (e.g. 1920x1080 TV -> 1.0 px/pt, so 0.5 pt hairlines do not vanish or smear).
static inline CGFloat MSBDEffectiveScaleFromOutput(CGFloat screenScale, CGSize pointBounds, CGSize outputPixels) {
    CGFloat s = MSBDPixelValidScale(screenScale);
    if (!isfinite(pointBounds.width) || !isfinite(pointBounds.height) || pointBounds.width < 1.0 || pointBounds.height < 1.0) return s;
    if (!isfinite(outputPixels.width) || !isfinite(outputPixels.height) || outputPixels.width < 1.0 || outputPixels.height < 1.0) return s;
    CGFloat rx = fmax(outputPixels.width, outputPixels.height) / fmax(pointBounds.width, pointBounds.height);   // (a display that stands upright: its mode still lies)
    if (isfinite(rx) && rx >= 1.0 - 0.05 && rx < s - 0.05) return MSBDPixelValidScale(rx);
    return s;
}

// True for identity and axis-aligned 90/180/270-deg screen/side-Dock turns; false during magnification, spring scale,
// or 45-deg rotated resize grips.
static inline bool MSBDTransformIsResting(CGAffineTransform t) {
    if (!isfinite(t.a) || !isfinite(t.b) || !isfinite(t.c) || !isfinite(t.d) || !isfinite(t.tx) || !isfinite(t.ty)) return false;
    double sx = hypot(t.a, t.b), sy = hypot(t.c, t.d);
    if (fabs(sx - 1.0) > 0.002 || fabs(sy - 1.0) > 0.002) return false;
    bool axis0 = fabs(t.b) <= 0.002 && fabs(t.c) <= 0.002;
    bool axis90 = fabs(t.a) <= 0.002 && fabs(t.d) <= 0.002;
    return axis0 || axis90;
}

#if defined(__OBJC__) && __has_include(<UIKit/UIKit.h>)
#import <UIKit/UIKit.h>

static inline CGFloat MSBDScreenScale(UIScreen *screen) {
    UIScreen *s = screen ?: [UIScreen mainScreen];
    return MSBDPixelValidScale(s ? s.scale : 2.0);
}

// Effective pixel grid for a UIScreen: on the iPad's main screen this is screen.scale directly; on an external display
// where iPadOS pairs a @2x Stage Manager shell UIScreen (3840x2160) with the @1x hardware UIScreen of the same point
// bounds (1920x1080), returns 1.0 so edges and hairlines land on whole physical display pixels as well as whole backing pixels.
static inline CGFloat MSBDLayoutScaleForScreen(UIScreen *screen) {
    UIScreen *mainScr = [UIScreen mainScreen];
    UIScreen *s = screen ?: mainScr;
    CGFloat sc = MSBDScreenScale(s);
    if (!s || s == mainScr) return sc;
#if !TARGET_OS_MACCATALYST
    CGSize b = s.bounds.size;
    if (b.width >= 1.0 && b.height >= 1.0) {
        for (UIScreen *other in [UIScreen screens]) {
            if (!other || other == s || other == mainScr) continue;
            CGSize ob = other.bounds.size;
            if ((fabs(ob.width - b.width) < 1.0 && fabs(ob.height - b.height) < 1.0) || (fabs(ob.width - b.height) < 1.0 && fabs(ob.height - b.width) < 1.0)) {   // (or the same display, turned)
                CGFloat osc = MSBDScreenScale(other);
                if (osc >= 1.0 && osc < sc - 0.05) sc = osc;
            }
        }
    }
#endif
    return sc;
}

static inline UIScreen *MSBDScreenOfWindow(UIWindow *window) {
    if (!window) return nil;
    UIScreen *s = window.windowScene.screen;
    return s ?: window.screen;
}

static inline CGFloat MSBDScreenScaleForWindow(UIWindow *window) {
    return MSBDLayoutScaleForScreen(MSBDScreenOfWindow(window));
}

static inline CGFloat MSBDScreenScaleForView(UIView *view) {
    UIWindow *w = view ? ([view isKindOfClass:[UIWindow class]] ? (UIWindow *)view : view.window) : nil;
    return MSBDLayoutScaleForScreen(MSBDScreenOfWindow(w));
}

static inline bool MSBDViewIsResting(UIView *view) {
    return !view || MSBDTransformIsResting(view.transform);
}
#endif

#endif
