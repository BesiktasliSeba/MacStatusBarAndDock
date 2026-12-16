// test-webappsicon.m -- the Web Apps row's icon (common/WebAppsIcon.h, 1.9.0 291e ADD 1): drawn on the Mac by the same code the Settings row uses,
// at 29 pt @3x on Settings' light and dark backgrounds; checks the tile (rounded corners, indigo blue), the globe as white line work (not a white
// disc), the Dock bar, and the same picture on both backgrounds; writes the preview PNG when a path is given (tools/test-webappsicon.sh).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#import <CoreServices/CoreServices.h>
#include <stdlib.h>
#include "../common/WebAppsIcon.h"

static int gFails, gChecks;
#define CHECK(c, ...) do { gChecks++; if (!(c)) { gFails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } else { printf("PASS  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

typedef struct { int r, g, b, a; } Px;
static const uint8_t *gBuf; static size_t gBpr;
static Px At(int x, int y) { const uint8_t *p = gBuf + (size_t)y * gBpr + (size_t)x * 4; return (Px){ p[0], p[1], p[2], p[3] }; }   // (y down: a bitmap's first row is its top)
static BOOL White(Px p) { return p.r > 215 && p.g > 215 && p.b > 215; }
static BOOL Indigo(Px p) { return p.b > p.r + 60 && p.b > p.g + 40 && p.r > 40 && p.b > 180; }

int main(int argc, char **argv) { @autoreleasepool {
    const int scale = 3, pt = 29, side = pt * scale, pad = 12 * scale, W = side * 2 + pad * 3, H = side + pad * 2;
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, W, H, 8, 0, rgb, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextSetRGBFillColor(ctx, 0.949, 0.949, 0.969, 1); CGContextFillRect(ctx, CGRectMake(0, 0, W / 2.0, H));   // Settings light
    CGContextSetRGBFillColor(ctx, 0.110, 0.110, 0.118, 1); CGContextFillRect(ctx, CGRectMake(W / 2.0, 0, W / 2.0, H));   // Settings dark
    CGContextTranslateCTM(ctx, 0, H); CGContextScaleCTM(ctx, 1, -1);   // UIKit's coordinates (y down), as on the iPad
    for (int i = 0; i < 2; i++) {
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, pad + i * (side + pad), pad);
        CGContextScaleCTM(ctx, scale, scale);
        MSBDDrawWebAppsIcon(ctx, pt);
        CGContextRestoreGState(ctx);
    }
    gBuf = CGBitmapContextGetData(ctx); gBpr = CGBitmapContextGetBytesPerRow(ctx);
    for (int i = 0; i < 2; i++) {
        const char *bg = i ? "dark" : "light";
        int ox = pad + i * (side + pad), oy = pad;
        #define P(xpt, ypt) At(ox + (int)lround((xpt) * scale), oy + (int)lround((ypt) * scale))
        Px corner = At(ox + 1, oy + 1), bgpx = At(ox - 4, oy + side / 2);
        CHECK(abs(corner.r - bgpx.r) < 4 && abs(corner.g - bgpx.g) < 4 && abs(corner.b - bgpx.b) < 4, "%s: the tile's corner is rounded (the background shows)", bg);
        Px body = P(3.5, 4.0), low = P(3.5, 26.0);
        CHECK(Indigo(body) && Indigo(low), "%s: the tile is indigo blue (%d,%d,%d / %d,%d,%d)", bg, body.r, body.g, body.b, low.r, low.g, low.b);
        CHECK(body.r + body.g + body.b > low.r + low.g + low.b + 30, "%s: lighter at the top (a gradient)", bg);
        CHECK(White(P(kMSBDWebAppsIconGlobeX, kMSBDWebAppsIconGlobeY)), "%s: the globe's centre (equator x meridian) is white", bg);
        CHECK(White(P(kMSBDWebAppsIconGlobeX + kMSBDWebAppsIconGlobeR, kMSBDWebAppsIconGlobeY)), "%s: the globe's outline is white", bg);
        Px between = P(kMSBDWebAppsIconGlobeX - kMSBDWebAppsIconGlobeR * 0.75, kMSBDWebAppsIconGlobeY - kMSBDWebAppsIconGlobeR * 0.25);
        CHECK(Indigo(between), "%s: between the globe's lines the tile shows (line work, not a white disc: %d,%d,%d)", bg, between.r, between.g, between.b);
        CHECK(White(P(kMSBDWebAppsIconGlobeX, kMSBDWebAppsIconDockY)) && White(P(9.0, kMSBDWebAppsIconDockY)) && White(P(20.0, kMSBDWebAppsIconDockY)), "%s: the Dock bar under the globe", bg);
        CHECK(Indigo(P(kMSBDWebAppsIconGlobeX, 21.6)), "%s: a gap between the globe and the Dock bar", bg);
        #undef P
    }
    int diff = 0;   // the same picture on both backgrounds (inside the tile, away from its anti-aliased corners)
    for (int y = pad + 2 * scale; y < pad + side - 2 * scale; y++)
        for (int x = 2 * scale; x < side - 2 * scale; x++) {
            Px a = At(pad + x, y), b = At(pad + side + pad + x, y);
            int d = abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b);
            if (d > diff) diff = d;
        }
    CHECK(diff <= 3, "the same picture in light and dark (largest difference %d)", diff);
    if (argc > 1) {
        CGImageRef img = CGBitmapContextCreateImage(ctx);
        CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)argv[1], strlen(argv[1]), false);
        CGImageDestinationRef dst = url ? CGImageDestinationCreateWithURL(url, kUTTypePNG, 1, NULL) : NULL;
        if (dst) { CGImageDestinationAddImage(dst, img, NULL); CGImageDestinationFinalize(dst); CFRelease(dst); printf("preview: %s\n", argv[1]); }
        if (url) CFRelease(url);
        CGImageRelease(img);
    }
    CGContextRelease(ctx); CGColorSpaceRelease(rgb);
    printf("test-webappsicon: %d checks, %d fail\n", gChecks, gFails);
    return gFails ? 1 : 0;
} }
