// test-lockbackdrop.m -- Headless Mac CoreGraphics/ImageIO tests for MacLockBackdrop.h (1.8.9.2).
// Covers T1 (empty-still classifier precision incl. dark Mercury/Astronomy), T2 (4-tier waterfall + screen-off guard),
// T3 (v3 8x8 luminance dHash detects same-provider photo change), T4 (durable poster-cap across respring),
// and T5 (640px ImageIO thumbnail memory cap).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include "../common/MacLockBackdrop.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

static CGImageRef makeTestImage(size_t w, size_t h, void (^draw)(CGContextRef ctx, size_t w, size_t h)) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!ctx) return NULL;
    if (CGBitmapContextGetData(ctx)) memset(CGBitmapContextGetData(ctx), 0, h * w * 4);
    if (draw) draw(ctx, w, h);
    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return img;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSString *workDir = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : NSTemporaryDirectory();

        // T1a: all-black 366x488 opaque image -> empty YES
        CGImageRef blackImg = makeTestImage(366, 488, ^(CGContextRef ctx, size_t w, size_t h) {
            CGContextSetRGBFillColor(ctx, 0.0, 0.0, 0.0, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
        });
        CHECK(MLStillImageEmpty(blackImg) == YES, "T1a: all-black 366x488 PNG classified empty");
        CGImageRelease(blackImg);

        // T1b: all-transparent image -> empty YES
        CGImageRef clearImg = makeTestImage(200, 200, nil);
        CHECK(MLStillImageEmpty(clearImg) == YES, "T1b: all-transparent image classified empty");
        CGImageRelease(clearImg);

        // T1c: Dark Mercury / Astronomy fixture (#000000 edges, dim #080A12 central blob) -> empty NO!
        CGImageRef darkAstro = makeTestImage(366, 488, ^(CGContextRef ctx, size_t w, size_t h) {
            CGContextSetRGBFillColor(ctx, 0.0, 0.0, 0.0, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
            CGContextSetRGBFillColor(ctx, 8.0/255.0, 10.0/255.0, 18.0/255.0, 1.0);
            CGContextFillEllipseInRect(ctx, CGRectMake(w * 0.25, h * 0.25, w * 0.5, h * 0.5));
        });
        CHECK(MLStillImageEmpty(darkAstro) == NO, "T1c: dark Mercury/Astronomy (#080A12 interior) NOT falsely rejected");

        // T1d: NULL / corrupt 12-byte Desktop.png -> empty YES
        uint8_t badBytes[12] = { 0x89, 'P', 'N', 'G', 0, 1, 2, 3, 4, 5, 6, 7 };
        CFDataRef badData = CFDataCreate(NULL, badBytes, sizeof(badBytes));
        CGImageRef badDec = MLCreateDownsampledCGImage(badData, 640);
        CFRelease(badData);
        CHECK(badDec == NULL && MLStillImageEmpty(badDec) == YES, "T1d: corrupt 12-byte image rejected safely");

        // T2: 4-tier waterfall order & screenIsOn guard
        __block int c1 = 0, c2 = 0, c3 = 0, c4 = 0;
        CGImageRef wA = MLPickPosterStillWaterfall(
            ^CGImageRef{ c1++; return CGImageRetain(darkAstro); },
            ^CGImageRef{ c2++; return NULL; },
            ^CGImageRef{ c3++; return NULL; },
            ^CGImageRef{ c4++; return NULL; }, YES);
        CHECK(wA != NULL && c1 == 1 && c2 == 0 && c3 == 0 && c4 == 0, "T2a: Tier 1 hit skips Tiers 2-4");
        if (wA) CGImageRelease(wA);

        c1 = c2 = c3 = c4 = 0;
        CGImageRef wB = MLPickPosterStillWaterfall(
            ^CGImageRef{ c1++; return makeTestImage(64, 64, ^(CGContextRef c, size_t w, size_t h){ CGContextSetRGBFillColor(c,0,0,0,1); CGContextFillRect(c,CGRectMake(0,0,w,h)); }); },
            ^CGImageRef{ c2++; return CGImageRetain(darkAstro); },
            ^CGImageRef{ c3++; return NULL; },
            ^CGImageRef{ c4++; return NULL; }, YES);
        CHECK(wB != NULL && c1 == 1 && c2 == 1 && c3 == 0 && c4 == 0, "T2b: Tier 1 empty falls through to Tier 2");
        if (wB) CGImageRelease(wB);

        c1 = c2 = c3 = c4 = 0;
        CGImageRef wC = MLPickPosterStillWaterfall(
            ^CGImageRef{ c1++; return NULL; },
            ^CGImageRef{ c2++; return NULL; },
            ^CGImageRef{ c3++; return NULL; },
            ^CGImageRef{ c4++; return CGImageRetain(darkAstro); }, NO /* screenIsOn == NO */);
        CHECK(wC == NULL && c4 == 0, "T2c: Tier 4 skipped when screenIsOn == NO");

        // T3: v3 dHash detects photo change under identical provider
        CGImageRef photoA = makeTestImage(320, 240, ^(CGContextRef ctx, size_t w, size_t h) {
            CGContextSetRGBFillColor(ctx, 0.2, 0.5, 0.9, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
            CGContextSetRGBFillColor(ctx, 0.9, 0.8, 0.2, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w * 0.4, h));
        });
        CGImageRef photoB = makeTestImage(320, 240, ^(CGContextRef ctx, size_t w, size_t h) {
            CGContextSetRGBFillColor(ctx, 0.8, 0.2, 0.3, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
            CGContextSetRGBFillColor(ctx, 0.1, 0.7, 0.4, 1.0);
            CGContextFillRect(ctx, CGRectMake(w * 0.5, 0, w * 0.5, h));
        });
        uint64_t hA = MLImageLuminanceHash64(photoA), hB = MLImageLuminanceHash64(photoB);
        NSString *kA = MLBackdropKeyV3(@"22F76", @"poster SAME-PROVIDER 1 -", hA, YES, NO, NO);
        NSString *kB = MLBackdropKeyV3(@"22F76", @"poster SAME-PROVIDER 1 -", hB, YES, NO, NO);
        NSString *kA2 = MLBackdropKeyV3(@"22F76", @"poster SAME-PROVIDER 1 -", MLImageLuminanceHash64(photoA), YES, NO, NO);
        CHECK(hA != hB && ![kA isEqualToString:kB] && [kA isEqualToString:kA2],
              "T3: v3 luminance hash distinguishes two photos under identical provider and hits cache for same photo");
        CGImageRelease(photoA);
        CGImageRelease(photoB);
        CGImageRelease(darkAstro);

        // T4: Durable poster-cap survives simulated respring / PID change, invalidates on osBuild or posterKey change
        NSString *capFile = [workDir stringByAppendingPathComponent:@"poster-cap-test.plist"];
        MLPosterCapSaveAt(capFile, @"21F90", @"poster ABC 1 -", YES);
        BOOL known = NO;
        BOOL val = MLPosterCapLoadAt(capFile, @"21F90", @"poster ABC 1 -", &known);
        CHECK(known && val == YES, "T4a: durable poster capability persists across processes/resprings");
        known = NO;
        (void)MLPosterCapLoadAt(capFile, @"21G80", @"poster ABC 1 -", &known);
        CHECK(!known, "T4b: capability invalidates on OS build update");
        known = NO;
        (void)MLPosterCapLoadAt(capFile, @"21F90", @"poster DEF 1 -", &known);
        CHECK(!known, "T4c: capability invalidates on poster change");

        // T5: 640px ImageIO downsampler caps huge 2400x1800 image to 640x480
        CGImageRef big = makeTestImage(2400, 1800, ^(CGContextRef ctx, size_t w, size_t h) {
            CGContextSetRGBFillColor(ctx, 0.3, 0.6, 0.8, 1.0);
            CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
        });
        NSMutableData *pngData = [NSMutableData data];
        CGImageDestinationRef dst = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)pngData, CFSTR("public.png"), 1, NULL);
        CGImageDestinationAddImage(dst, big, NULL);
        CGImageDestinationFinalize(dst);
        CFRelease(dst);
        CGImageRelease(big);

        CGImageRef down = MLCreateDownsampledCGImage((__bridge CFDataRef)pngData, 640);
        CHECK(down != NULL && CGImageGetWidth(down) == 640 && CGImageGetHeight(down) == 480,
              "T5: 2400x1800 PNG downsampled cleanly to 640x480 via ImageIO");
        if (down) CGImageRelease(down);

        if (gFails == 0) {
            printf("PASS: test-lockbackdrop (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-lockbackdrop (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
