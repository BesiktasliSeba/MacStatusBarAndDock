// OptPerfIcon.h -- the Optimize Performance row's icon in Settings (1.8.9.2; 29 Nov 22:15: the teal tile was "too blue, not clear":
// a grey / graphite tile with a red gauge accent, macOS-like, readable at sidebar size in light and dark mode). Our own drawing, plain
// CoreGraphics so the Settings row (statusbar/macstatusbarsettings/StatusBarSettingsRow.x) and the Mac preview (tools/test-optperficon.m)
// draw the very same picture.
// The look: macOS System Settings' graphite tile (a soft top-to-bottom grey gradient, like General's), a white speedometer dial (a 240 degree
// arc with three ticks), its last stretch red (the red zone), a red needle pointing into it and a white hub. Same colours in light and dark mode,
// as Apple's own tiles.
// Coordinates: UIKit's (origin top left, y down), the tile `side` points square at (0, 0).
#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

static inline void MSBDDrawOptPerfIcon(CGContextRef ctx, CGFloat side) {
    if (!ctx || side <= 0) return;
    const CGFloat k = side / 29.0;   // (designed at Settings' 29 pt)
    CGContextSaveGState(ctx);
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();

    // the tile: a continuous-looking rounded square, graphite gradient
    CGPathRef tile = CGPathCreateWithRoundedRect(CGRectMake(0, 0, side, side), 6.5 * k, 6.5 * k, NULL);
    CGContextAddPath(ctx, tile);
    CGContextClip(ctx);
    const CGFloat stops[] = { 0.0, 1.0 };
    const CGFloat cols[] = { 0.596, 0.604, 0.639, 1.0,     // top    #989AA3
                             0.369, 0.376, 0.408, 1.0 };   // bottom #5E6068
    CGGradientRef g = CGGradientCreateWithColorComponents(rgb, cols, stops, 2);
    CGContextDrawLinearGradient(ctx, g, CGPointMake(0, 0), CGPointMake(0, side), 0);
    CGGradientRelease(g);
    CGPathRelease(tile);

    // the dial: centre a little under the tile's middle; angles in UIKit's sense (0 = right, growing clockwise on screen)
    const CGFloat cx = 14.5 * k, cy = 16.4 * k, r = 9.3 * k;
    const CGFloat a0 = 150.0 * M_PI / 180.0, a1 = 390.0 * M_PI / 180.0;   // from lower left over the top to lower right (240 degrees)
    const CGFloat aRed = 335.0 * M_PI / 180.0;                            // the red zone: the last 55 degrees
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineWidth(ctx, 2.1 * k);
    CGContextSetRGBStrokeColor(ctx, 1, 1, 1, 0.96);
    CGContextAddArc(ctx, cx, cy, r, a0, aRed - 0.12, 0);   // (CG's "clockwise" flag is for its own y-up space: 0 = clockwise on a y-down screen)
    CGContextStrokePath(ctx);
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.271, 0.227, 1.0);   // #FF453A (Apple's red, readable on the grey)
    CGContextAddArc(ctx, cx, cy, r, aRed + 0.06, a1, 0);
    CGContextStrokePath(ctx);

    // three ticks inside the arc (left, top, right)
    CGContextSetLineWidth(ctx, 1.5 * k);
    CGContextSetRGBStrokeColor(ctx, 1, 1, 1, 0.85);
    const CGFloat ticks[] = { 210.0, 270.0, 330.0 };
    for (int i = 0; i < 3; i++) {
        CGFloat a = ticks[i] * M_PI / 180.0;
        CGContextMoveToPoint(ctx, cx + cos(a) * (r - 4.2 * k), cy + sin(a) * (r - 4.2 * k));
        CGContextAddLineToPoint(ctx, cx + cos(a) * (r - 2.6 * k), cy + sin(a) * (r - 2.6 * k));
    }
    CGContextStrokePath(ctx);

    // the needle: red, from the hub into the red zone (up and to the right), a soft shadow under it for the light grey
    const CGFloat an = 318.0 * M_PI / 180.0, len = 8.2 * k;
    CGContextSaveGState(ctx);
    CGColorRef shadow = CGColorCreate(rgb, (const CGFloat[]){ 0, 0, 0, 0.35 });
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 0.6 * k), 1.0 * k, shadow);
    CGColorRelease(shadow);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineWidth(ctx, 2.3 * k);
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.271, 0.227, 1.0);
    CGContextMoveToPoint(ctx, cx - cos(an) * 1.6 * k, cy - sin(an) * 1.6 * k);
    CGContextAddLineToPoint(ctx, cx + cos(an) * len, cy + sin(an) * len);
    CGContextStrokePath(ctx);
    // the hub: white, over the needle's root
    CGContextSetRGBFillColor(ctx, 1, 1, 1, 1);
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 2.5 * k, cy - 2.5 * k, 5.0 * k, 5.0 * k));
    CGContextRestoreGState(ctx);
    CGContextSetRGBFillColor(ctx, 1.0, 0.271, 0.227, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 1.0 * k, cy - 1.0 * k, 2.0 * k, 2.0 * k));

    CGColorSpaceRelease(rgb);
    CGContextRestoreGState(ctx);
}
