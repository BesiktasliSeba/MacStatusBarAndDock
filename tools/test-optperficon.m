// test-optperficon.m -- the Optimize Performance icon (common/OptPerfIcon.h, 1.8.9.2): drawn on the Mac by the same code the Settings row uses,
// at 29 pt @3x, on Settings' light and dark backgrounds; checks it is a graphite tile with a red accent and nothing blue (29 Nov 22:15:
// "too blue, not clear"), and writes the preview PNG when a path is given (tools/test-optperficon.sh).
// Build: clang -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO -framework CoreServices
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#import <CoreServices/CoreServices.h>
#include "../common/OptPerfIcon.h"

static int gFails, gChecks;
#define CHECK(c, ...) do { gChecks++; if (!(c)) { gFails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } else { printf("PASS  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

typedef struct { int r, g, b, a; } Px;
static Px PxAt(const uint8_t *buf, size_t bpr, int x, int y) {
    const uint8_t *p = buf + (size_t)y * bpr + (size_t)x * 4;
    return (Px){ p[0], p[1], p[2], p[3] };
}

int main(int argc, char **argv) { @autoreleasepool {
    const int scale = 3, pt = 29, side = pt * scale, pad = 12 * scale, W = side * 2 + pad * 3, H = side + pad * 2;
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, W, H, 8, 0, rgb, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    // Settings' backgrounds: light (grouped list #FFFFFF row on #F2F2F7) and dark (#1C1C1E row)
    CGContextSetRGBFillColor(ctx, 0.949, 0.949, 0.969, 1); CGContextFillRect(ctx, CGRectMake(0, 0, W / 2.0, H));
    CGContextSetRGBFillColor(ctx, 0.110, 0.110, 0.118, 1); CGContextFillRect(ctx, CGRectMake(W / 2.0, 0, W / 2.0, H));
    // UIKit's coordinates (y down), as on the iPad
    CGContextTranslateCTM(ctx, 0, H); CGContextScaleCTM(ctx, 1, -1);
    for (int i = 0; i < 2; i++) {
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, pad + i * (side + pad) + (i ? pad : 0), pad);
        MSBDDrawOptPerfIcon(ctx, side);
        CGContextRestoreGState(ctx);
    }
    const uint8_t *buf = CGBitmapContextGetData(ctx);
    size_t bpr = CGBitmapContextGetBytesPerRow(ctx);

    // the light copy: its tile's pixels (bitmap rows are top-down in memory for this context)
    int ox = pad, oy = pad, blue = 0, red = 0, white = 0, grey = 0, total = 0;
    for (int y = oy + 2 * scale; y < oy + side - 2 * scale; y++) for (int x = ox + 2 * scale; x < ox + side - 2 * scale; x++) {
        Px p = PxAt(buf, bpr, x, y); total++;
        if (p.b > p.r + 40 && p.b > p.g + 20) blue++;
        if (p.r > 200 && p.g < 110 && p.b < 100) red++;
        if (p.r > 225 && p.g > 225 && p.b > 225) white++;
        if (abs(p.r - p.g) < 16 && abs(p.g - p.b) < 22 && p.r > 70 && p.r < 180) grey++;
    }
    CHECK(blue == 0, "no blue anywhere on the tile (%d blue pixels of %d)", blue, total);
    CHECK(grey > total / 2, "a graphite tile: %d of %d pixels grey", grey, total);
    CHECK(red > 40, "a red accent (zone + needle): %d red pixels", red);
    CHECK(white > 60, "a white dial and hub: %d white pixels", white);
    Px top = PxAt(buf, bpr, ox + side / 2, oy + 2 * scale), bottom = PxAt(buf, bpr, ox + side / 2, oy + side - 2 * scale);
    CHECK(top.r > bottom.r + 30, "the tile lighter at the top than at the bottom (%d vs %d), like macOS's grey tiles", top.r, bottom.r);
    Px corner = PxAt(buf, bpr, ox, oy);
    CHECK(corner.r > 230 && corner.g > 230, "rounded corners: the light background shows at the corner");
    // contrast of the tile against both backgrounds (Settings' sidebar, light and dark): mid grey reads on both
    double tileL = (top.r + bottom.r) / 2.0 / 255.0;
    CHECK(tileL < 0.75 && tileL > 0.25, "the tile's mean level %.2f stands out on #F2F2F7 and on #1C1C1E", tileL);

    if (argc > 1) {
        CGImageRef img = CGBitmapContextCreateImage(ctx);
        CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)argv[1], (CFIndex)strlen(argv[1]), false);
        CGImageDestinationRef d = CGImageDestinationCreateWithURL(url, kUTTypePNG, 1, NULL);
        CGImageDestinationAddImage(d, img, NULL);
        CHECK(CGImageDestinationFinalize(d), "preview written: %s", argv[1]);
        CFRelease(d); CFRelease(url); CGImageRelease(img);
    }
    CGContextRelease(ctx); CGColorSpaceRelease(rgb);
    printf("%s: test-optperficon (%d checks)\n", gFails ? "FAIL" : "PASS", gChecks);
    return gFails ? 1 : 0;
} }
