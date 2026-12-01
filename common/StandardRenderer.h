// StandardRenderer.h -- 32-bit standard-range sRGB UIGraphicsImageRenderer helpers for UI icons and glyphs (1.8.9.3).
// On Display-P3 iPads, +[UIGraphicsImageRendererFormat preferredFormat] defaults to UIGraphicsImageRendererFormatRangeExtended
// (64-bit 16-bpc half-float RGBA = 8 bytes/pixel). Drawn UI icons, monochrome template glyphs, and sRGB gradients use only
// 0..1 sRGB colours, so UIGraphicsImageRendererFormatRangeStandard (32-bit 8-bpc sRGB = 4 bytes/pixel) halves backing-store
// memory and GPU texture bandwidth while keeping screen scale and sRGB colour accuracy.
#pragma once
#define MSBD_HAS_STANDARD_RENDERER 1
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>

static inline UIGraphicsImageRendererFormat *MSBDStandardRendererFormat(CGFloat scale, BOOL opaque) {
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    fmt.opaque = opaque;
    if (scale > 0.5 && scale < 5.0) fmt.scale = scale;
    return fmt;
}

static inline UIGraphicsImageRenderer *MSBDStandardImageRenderer(CGSize size) {
    return [[UIGraphicsImageRenderer alloc] initWithSize:size format:MSBDStandardRendererFormat(0.0, NO)];
}

static inline NSUInteger MSBDImageByteCost(UIImage *img) {
    CGImageRef cg = img.CGImage;
    if (!cg) return 1024u;
    size_t bytes = CGImageGetHeight(cg) * CGImageGetBytesPerRow(cg);
    return bytes > 0 ? (NSUInteger)bytes : 1024u;
}
