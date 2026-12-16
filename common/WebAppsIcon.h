// WebAppsIcon.h -- the Web Apps row's icon in Settings' main list (1.9.0, 291e ADD 1; KT 16 Dec ~09:40: Web Apps gets its own row below Optimize
// Performance). Our own drawing in Apple's tile style, plain CoreGraphics, so the Settings row (statusbar/macstatusbarsettings/StatusBarSettingsRow.x)
// and the Mac preview (tools/test-webappsicon.m) draw the very same picture; the same in light and dark mode, as Apple's own tiles.
// The look, modern + classic macOS: System Settings' gradient tile in an indigo blue (its own colour next to iPadOS's blue rows), the classic Mac
// "Internet" globe as white line work (the outline, the equator, a straight and two curved meridians, two parallels) and, under it, a short white
// Dock bar: web pages that live in the Dock as apps.
// Coordinates: UIKit's (origin top left, y down), the tile `side` points square at (0, 0).
#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

// The design's places at Settings' 29 pt (the test reads them too).
#define kMSBDWebAppsIconGlobeX 14.5
#define kMSBDWebAppsIconGlobeY 12.8
#define kMSBDWebAppsIconGlobeR 7.4
#define kMSBDWebAppsIconDockY  23.9

static inline void MSBDDrawWebAppsIcon(CGContextRef ctx, CGFloat side) {
    if (!ctx || side <= 0) return;
    const CGFloat k = side / 29.0;   // (designed at Settings' 29 pt)
    CGContextSaveGState(ctx);
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();

    // the tile: a rounded square, indigo blue gradient (lighter at the top, as System Settings' tiles)
    CGPathRef tile = CGPathCreateWithRoundedRect(CGRectMake(0, 0, side, side), 6.5 * k, 6.5 * k, NULL);
    CGContextAddPath(ctx, tile);
    CGContextClip(ctx);
    const CGFloat stops[] = { 0.0, 1.0 };
    const CGFloat cols[] = { 0.384, 0.502, 0.961, 1.0,     // top    #6280F5
                             0.231, 0.322, 0.851, 1.0 };   // bottom #3B52D9
    CGGradientRef g = CGGradientCreateWithColorComponents(rgb, cols, stops, 2);
    CGContextDrawLinearGradient(ctx, g, CGPointMake(0, 0), CGPointMake(0, side), 0);
    CGGradientRelease(g);
    CGPathRelease(tile);

    // the globe: white line work inside its circle
    const CGFloat cx = kMSBDWebAppsIconGlobeX * k, cy = kMSBDWebAppsIconGlobeY * k, r = kMSBDWebAppsIconGlobeR * k, lw = 1.45 * k;
    CGContextSetRGBStrokeColor(ctx, 1, 1, 1, 1);
    CGContextSetLineWidth(ctx, lw);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSaveGState(ctx);
    CGContextAddEllipseInRect(ctx, CGRectMake(cx - r, cy - r, 2 * r, 2 * r));
    CGContextClip(ctx);
    CGContextSetLineWidth(ctx, lw * 0.85);
    CGContextMoveToPoint(ctx, cx - r, cy); CGContextAddLineToPoint(ctx, cx + r, cy);   // the equator
    CGContextMoveToPoint(ctx, cx, cy - r); CGContextAddLineToPoint(ctx, cx, cy + r);   // the straight meridian
    CGContextStrokePath(ctx);
    CGContextStrokeEllipseInRect(ctx, CGRectMake(cx - r * 0.48, cy - r, 2 * r * 0.48, 2 * r));   // the two curved meridians
    for (int s = -1; s <= 1; s += 2) {   // two parallels, a little curved as on a globe
        const CGFloat y = cy + s * r * 0.52, half = r * sqrt(1.0 - 0.52 * 0.52);
        CGContextMoveToPoint(ctx, cx - half, y);
        CGContextAddQuadCurveToPoint(ctx, cx, y + s * r * 0.10, cx + half, y);
    }
    CGContextStrokePath(ctx);
    CGContextRestoreGState(ctx);
    CGContextStrokeEllipseInRect(ctx, CGRectMake(cx - r, cy - r, 2 * r, 2 * r));   // the outline

    // the Dock: a short white bar under the globe
    CGPathRef dock = CGPathCreateWithRoundedRect(CGRectMake(7.0 * k, (kMSBDWebAppsIconDockY - 1.3) * k, 15.0 * k, 2.6 * k), 1.3 * k, 1.3 * k, NULL);
    CGContextSetRGBFillColor(ctx, 1, 1, 1, 0.92);
    CGContextAddPath(ctx, dock);
    CGContextFillPath(ctx);
    CGPathRelease(dock);

    CGColorSpaceRelease(rgb);
    CGContextRestoreGState(ctx);
}
