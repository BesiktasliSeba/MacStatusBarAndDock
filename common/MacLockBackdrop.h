// MacLockBackdrop.h -- 17/18 Poster Still Acquisition, 640px ImageIO Downsampler, 8x8 Luminance Hash,
// and Durable Capability Cache for Mac Lock Screen (1.8.9.2).
// Foundation + CoreGraphics + ImageIO only (Mac-compilable for tools/test-lockbackdrop.m).
#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

#define MLS_POSTER_CAP_FILE "/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-LockPosterCap.plist"

// Interior-safe empty-still detector on a CGImageRef:
// Renders into a zeroed 64x64 BGRA buffer (so alpha=0 becomes 0,0,0) and returns NO as soon as any pixel
// has R+G+B >= 12 (preserving dark Mercury / Astronomy posters while rejecting all-black / clear / corrupt images).
static inline BOOL MLStillImageEmpty(CGImageRef cgImg) {
    if (!cgImg) return YES;
    size_t srcW = CGImageGetWidth(cgImg), srcH = CGImageGetHeight(cgImg);
    if (srcW == 0 || srcH == 0) return YES;

    const size_t N = 64;
    uint8_t buf[N * N * 4];
    memset(buf, 0, sizeof(buf));
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(buf, N, N, 8, N * 4, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(cs);
    if (!ctx) return YES;

    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    CGContextDrawImage(ctx, CGRectMake(0, 0, N, N), cgImg);
    CGContextRelease(ctx);

    for (size_t i = 0; i < N * N; i++) {
        const uint8_t *p = buf + i * 4; // B, G, R, A (premultiplied)
        unsigned sum = (unsigned)p[0] + (unsigned)p[1] + (unsigned)p[2];
        if (sum >= 12 && p[3] > 16) return NO;
    }
    return YES;
}

// 64-bit 8x8 dHash / quantized luminance hash so changing between two Photos under the same provider invalidates cache.
static inline uint64_t MLImageLuminanceHash64(CGImageRef cgImg) {
    if (!cgImg) return 0ULL;
    const size_t W = 9, H = 8;
    uint8_t buf[W * H * 4];
    memset(buf, 0, sizeof(buf));
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(buf, W, H, 8, W * 4, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(cs);
    if (!ctx) return 0ULL;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationMedium);
    CGContextDrawImage(ctx, CGRectMake(0, 0, W, H), cgImg);
    CGContextRelease(ctx);

    uint64_t hash = 1469598103934665603ULL;
    uint64_t dhash = 0ULL;
    int bit = 0;
    for (size_t y = 0; y < H; y++) {
        for (size_t x = 0; x < W; x++) {
            const uint8_t *p = buf + (y * W + x) * 4;
            unsigned lum = (unsigned)p[0] + (unsigned)p[1] * 2u + (unsigned)p[2];
            hash = (hash ^ (uint64_t)lum) * 1099511628211ULL;
            if (x + 1 < W && bit < 64) {
                const uint8_t *pn = buf + (y * W + (x + 1)) * 4;
                unsigned lumNext = (unsigned)pn[0] + (unsigned)pn[1] * 2u + (unsigned)pn[2];
                if (lum > lumNext) dhash |= (1ULL << bit);
                bit++;
            }
        }
    }
    return dhash ^ hash;
}

static inline NSString *MLBackdropKeyV3(NSString *osBuild, NSString *posterSource, uint64_t imgHash, BOOL landscape, BOOL dark, BOOL contrast) {
    if (!posterSource.length) return nil;
    return [NSString stringWithFormat:@"v3|%@|%@|%016llx|%c|%c|%c",
            osBuild ?: @"-", posterSource, (unsigned long long)imgHash,
            landscape ? 'L' : 'P', dark ? 'd' : 'l', contrast ? 'c' : '-'];
}

// Memory-bounded ImageIO thumbnail decoder (caps decode at maxPixelSize, e.g., 640 px -> <= 1.6 MB RGBA). Caller CFReleases returned CGImageRef.
static inline CGImageRef MLCreateDownsampledCGImage(CFDataRef data, int maxPixelSize) {
    if (!data || CFDataGetLength(data) < 16) return NULL;
    if (maxPixelSize < 64) maxPixelSize = 640;
    CGImageSourceRef src = CGImageSourceCreateWithData(data, NULL);
    if (!src) return NULL;
    NSDictionary *opts = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(maxPixelSize)
    };
    CGImageRef thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)opts);
    CFRelease(src);
    return thumb;
}

// Durable poster-still capability cache (NOT wiped on SpringBoard respring or Preferences.app PID mismatch;
// invalidated only when osBuild or posterKey changes).
static inline void MLPosterCapSaveAt(NSString *path, NSString *osBuild, NSString *posterKey, BOOL stillOK) {
    if (!path.length || !osBuild.length || !posterKey.length) return;
    NSDictionary *d = @{
        @"osBuild": osBuild,
        @"posterKey": posterKey,
        @"stillOK": @(stillOK),
        @"updatedAt": @([[NSDate date] timeIntervalSince1970])
    };
    [d writeToFile:path atomically:YES];
}

static inline BOOL MLPosterCapLoadAt(NSString *path, NSString *osBuild, NSString *posterKey, BOOL *outKnown) {
    if (outKnown) *outKnown = NO;
    if (!path.length || !osBuild.length || !posterKey.length) return NO;
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:path];
    if (![d isKindOfClass:[NSDictionary class]]) return NO;
    if (![d[@"osBuild"] isEqual:osBuild]) return NO;
    if (![d[@"posterKey"] isEqual:posterKey]) return NO;
    id ok = d[@"stillOK"];
    if (![ok respondsToSelector:@selector(boolValue)]) return NO;
    if (outKnown) *outKnown = YES;
    return [ok boolValue];
}

// (after 1.9.5) One look can fail for a reason of that moment, and "no still picture" was kept for this poster for good: Settings did not offer
// Blurred Wallpaper any more, and nothing asked again. A look in the dark is no answer now (tier 4 cannot be taken then: MLPosterCapKeeps), and a kept
// "no" is asked again once in every SpringBoard run (MLPosterCapAsk; `askedAgain`: the poster this run has asked about).
static inline BOOL MLPosterCapKeeps(BOOL stillOK, BOOL screenIsOn) { return stillOK || screenIsOn; }
static inline BOOL MLPosterCapAsk(BOOL known, BOOL stillOK, NSString *askedAgain, NSString *posterKey) {
    return !known || (!stillOK && !(askedAgain && [askedAgain isEqualToString:posterKey]));
}

// Pure 4-tier waterfall evaluator (each tier block returns an owned +1 CGImageRef or NULL; caller releases winner).
// Tier 4 (_wallpaperWindow low-res snapshot) is strictly skipped when screenIsOn == NO so sleep never poisons cache.
static inline CGImageRef MLPickPosterStillWaterfall(CGImageRef (^tier1)(void),
                                                    CGImageRef (^tier2)(void),
                                                    CGImageRef (^tier3)(void),
                                                    CGImageRef (^tier4)(void),
                                                    BOOL screenIsOn) {
    CGImageRef (^tiers[4])(void) = { tier1, tier2, tier3, screenIsOn ? tier4 : nil };
    for (int i = 0; i < 4; i++) {
        if (!tiers[i]) continue;
        CGImageRef img = tiers[i]();
        if (!img) continue;
        if (!MLStillImageEmpty(img)) return img;
        CGImageRelease(img);
    }
    return NULL;
}
