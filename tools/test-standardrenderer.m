// test-standardrenderer.m -- Mac Catalyst test of StandardRenderer.h (32-bit sRGB UI icons + pixel parity),
// MemoryPressure.h (unified pressure purge + debounced malloc relief), and bounded DMThumbCache cost eviction (1.8.9.3).
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>

static UIGraphicsImageRendererFormat *(*orig_prefFmt)(id, SEL);
static UIGraphicsImageRendererFormat *SwizzledPreferredFormat(id self, SEL _cmd) {
    UIGraphicsImageRendererFormat *f = orig_prefFmt(self, _cmd);
    f.scale = 2.0;
    f.preferredRange = UIGraphicsImageRendererFormatRangeExtended;   // simulate Display-P3 iPad default (64 bpp)
    return f;
}
__attribute__((constructor)) static void ForceP3DefaultFormat(void) {
    Method m = class_getClassMethod([UIGraphicsImageRendererFormat class], @selector(preferredFormat));
    if (m) {
        orig_prefFmt = (UIGraphicsImageRendererFormat *(*)(id, SEL))method_getImplementation(m);
        method_setImplementation(m, (IMP)SwizzledPreferredFormat);
    }
}

#include "StandardRenderer.h"
#include "MemoryPressure.h"
static UIColor *DMBlue(CGFloat r, CGFloat g, CGFloat b) { return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0]; }
#include "lp.inc"
#include "dl.inc"
#include "fi.inc"
#include "wf.inc"
#include "cc.inc"

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

// Rasterizes any UIImage into 8-bit sRGB RGBA premultiplied bytes for pixel-by-pixel comparison.
static void RasterizeSRGB(UIImage *img, int w, int h, uint8_t *out) {
    memset(out, 0, (size_t)w * (size_t)h * 4);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(out, (size_t)w, (size_t)h, 8, (size_t)w * 4, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), img.CGImage);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
}

int main(void) {
    @autoreleasepool {
        // Verify P3 baseline produces 64 bpp when using raw preferredFormat
        UIGraphicsImageRendererFormat *rawP3 = [UIGraphicsImageRendererFormat preferredFormat];
        UIImage *wideRef = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(60, 60) format:rawP3]
                            imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIColor colorWithRed:0.2 green:0.5 blue:0.9 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, 60, 60));
        }];
        Check(CGImageGetBitsPerPixel(wideRef.CGImage) == 64, "simulated Display-P3 preferredFormat produces 64 bpp baseline");

        // 1. All drawn UI icons and template glyphs must be 32 bpp standard range and half the bytes of 64 bpp
        CGSize sz = CGSizeMake(60, 60);
        UIImage *grid = DMLaunchpadDrawGrid(sz, YES);
        UIImage *rocket = DMLaunchpadRocketImage(sz);
        UIImage *folder = DMFolderDraw(sz, YES);
        UIImage *finder = DMFinderFaceImage(sz);
        UIImage *wifi = DMWiFiFanImage(3, 12.0);
        UIImage *bt = DMCCTBluetoothGlyph(18.0);
        Check(CGImageGetBitsPerPixel(grid.CGImage) == 32
              && CGImageGetBitsPerPixel(rocket.CGImage) == 32
              && CGImageGetBitsPerPixel(folder.CGImage) == 32
              && CGImageGetBitsPerPixel(finder.CGImage) == 32
              && CGImageGetBitsPerPixel(wifi.CGImage) == 32
              && CGImageGetBitsPerPixel(bt.CGImage) == 32,
              "Launchpad grid/rocket, Downloads folder, Finder face, Wi-Fi fan, and CC Bluetooth glyph all render at 32 bpp");
        Check(MSBDImageByteCost(grid) * 2 <= MSBDImageByteCost(wideRef) + 256,
              "32-bit standard-range icon backing store uses <= 50% of 64-bit extended-range bytes");

        // 2. Pixel accuracy: compare 32-bpp Finder face against 64-bpp reference drawn into sRGB
        UIImage *finder64 = [[[UIGraphicsImageRenderer alloc] initWithSize:sz format:rawP3] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [finder drawInRect:CGRectMake(0, 0, sz.width, sz.height)];
        }];
        uint8_t b32[120 * 120 * 4], b64[120 * 120 * 4];
        RasterizeSRGB(finder, 120, 120, b32);
        RasterizeSRGB(finder64, 120, 120, b64);
        int maxDelta = 0;
        for (int i = 0; i < 120 * 120 * 4; i++) {
            int d = abs((int)b32[i] - (int)b64[i]);
            if (d > maxDelta) maxDelta = d;
        }
        Check(maxDelta <= 2, "32-bpp sRGB icon matches 64-bpp sRGB rasterization within <= 2/255 channel delta");

        // 3. DMThumbCache strict byte-cost + count cap (countLimit = 32, totalCostLimit = 2 MB)
        NSCache *tc = DMThumbCache();
        Check(tc.countLimit == 32 && tc.totalCostLimit == 2 * 1024 * 1024, "DMThumbCache sets countLimit = 32 and totalCostLimit = 2 MB");
        UIImage *bigThumb = [MSBDStandardImageRenderer(CGSizeMake(150, 150)) imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIColor whiteColor] setFill]; UIRectFill(CGRectMake(0, 0, 150, 150));
        }];
        NSUInteger unitCost = MSBDImageByteCost(bigThumb);   // 300x300x4 = 360 KB at 2x
        for (int i = 0; i < 20; i++) {
            [tc setObject:bigThumb forKey:[NSString stringWithFormat:@"thumb-%d", i] cost:unitCost];
        }
        int surviving = 0;
        for (int i = 0; i < 20; i++) {
            if ([tc objectForKey:[NSString stringWithFormat:@"thumb-%d", i]]) surviving++;
        }
        Check(surviving > 0 && surviving <= 6, "DMThumbCache strictly enforces 2 MB byte-cost cap (<= 5 x 360 KB thumbnails survive)");

        // 4. Unified MemoryPressure.h bus purges registered caches + static dictionary caches
        __block int customPurged = 0;
        MSBDOnMemoryPressure(^{ customPurged++; });
        [[NSNotificationCenter defaultCenter] postNotificationName:@"UIApplicationDidReceiveMemoryWarningNotification" object:nil];
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        int afterPurge = 0;
        for (int i = 0; i < 20; i++) {
            if ([tc objectForKey:[NSString stringWithFormat:@"thumb-%d", i]]) afterPurge++;
        }
        Check(customPurged == 1 && afterPurge == 0, "memory-warning notification fires unified MemoryPressure.h bus and empties DMThumbCache");

        // Ensure cached dictionary icons rebuild cleanly after pressure purge
        UIImage *gridAfter = DMLaunchpadDrawGrid(sz, YES);
        Check(gridAfter != nil && gridAfter != grid, "DMLaunchpadDrawGrid static dictionary cache was purged on memory pressure and rebuilds on demand");

        // Debounced MSBDReclaimHeapSoon coalesces repeated calls without crashing
        MSBDReclaimHeapSoon();
        MSBDReclaimHeapSoon();
        Check(MSBDMemoryPressureShared()->reclaimPending == YES, "MSBDReclaimHeapSoon coalesces concurrent post-close relief requests");
    }
    return fails ? 1 : 0;
}
