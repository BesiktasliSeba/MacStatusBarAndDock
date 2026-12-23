// AppIconClip.h -- the corner an app icon view clips a picture from the system's icon lookup with (About <App>, Force Quit, Today
// notifications): its own stock corner while no icon theme engine shapes the app icons; else the Home Screen's shape the desktop follows
// (DesktopAppCorner.h: the state SpringBoard's desktop publishes at MSBD_DESKTOP_THEMECORNER_STATE) -- the desktop's exact path shape
// (MSBDDesktopCornerPathCreate, avoiding Core Animation's continuous-corner pinch near 0.39..0.50), square for corner 0, or no clip for an
// engine's own shape (the picture already carries its mask). UIKit: SpringBoard's library and the Mac test.
#pragma once
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#include <notify.h>
#include "DesktopAppCorner.h"

// The Home Screen's app icon shape as measured and published; 0: nothing published yet.
static inline unsigned long long MSBDAppIconThemeCornerState(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_DESKTOP_THEMECORNER_STATE, &token) != NOTIFY_STATUS_OK) {
        token = NOTIFY_TOKEN_INVALID;
    }
    uint64_t state = 0;
    return (token != NOTIFY_TOKEN_INVALID && notify_get_state(token, &state) == NOTIFY_STATUS_OK) ? state : 0ULL;
}

// Sets the view layer's clip: stockRadius (points, continuous) as before while no engine shapes the app icons; else the engine's shape
// at `side` (MSBDDesktopCornerPathCreate CAShapeLayer mask so rounded/squircle/circle themes match without continuous-corner pinching, square
// at corner 0, or unclipped for a custom mask). Uses explicit `side` so views initialized at CGRectZero (Force Quit rows) are shaped cleanly.
static inline void MSBDAppIconClipLayer(CALayer *layer, CGFloat side, CGFloat stockRadius) {
    if (!layer) return;
    double frac = -1.0, r = 0.0;
    MSBDAppIconClipKind kind = MSBDAppIconClipPlan(MSBDAppIconThemeCornerState(), side, stockRadius, &frac, &r);
    switch (kind) {
        case MSBDAppIconClipStock:
            layer.mask = nil;
            layer.cornerRadius = r;
            layer.cornerCurve = kCACornerCurveContinuous;
            layer.masksToBounds = YES;
            break;
        case MSBDAppIconClipNone:
            layer.mask = nil;
            layer.cornerRadius = 0.0;
            layer.masksToBounds = NO;
            break;
        case MSBDAppIconClipSquare:
            layer.mask = nil;
            layer.cornerRadius = 0.0;
            layer.masksToBounds = YES;
            break;
        case MSBDAppIconClipPath: {
            CGPathRef path = MSBDDesktopCornerPathCreate(side, frac);
            CAShapeLayer *mask = [CAShapeLayer layer];
            mask.frame = CGRectMake(0.0, 0.0, side, side);
            mask.path = path;
            CGPathRelease(path);
            layer.cornerRadius = 0.0;
            layer.masksToBounds = NO;
            layer.mask = mask;
            break;
        }
    }
}
