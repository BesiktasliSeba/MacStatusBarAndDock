// test-desktoppicturecache.m -- Mac test of common/DesktopPictureCache.h (1.8.9.7): the Desktop Picture's decoded copy for the next SpringBoard.
// A picture made as DMWPDecode makes them (32-bit, no alpha, little-endian) is written and read back byte for byte with its scale, points and top
// strip; a file under another key, a short, damaged or foreign file is never used; the write leaves no temporary file; a picture read from the old
// file keeps its pixels when a new one replaces it; the shapes have their own files; removing takes both.
#import "../common/DesktopPictureCache.h"
#include <stdio.h>
#include <stdlib.h>

static int fails = 0;
#define CHECK(name, cond) do { if (cond) printf("PASS  %s\n", name); else { printf("FAIL  %s\n", name); fails++; } } while (0)

static CGImageRef MakePicture(size_t w, size_t h, int seed) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(cs);
    uint8_t *d = CGBitmapContextGetData(ctx);
    size_t bpr = CGBitmapContextGetBytesPerRow(ctx);
    for (size_t y = 0; y < h; y++) for (size_t x = 0; x < w; x++) {
        uint8_t *p = d + y * bpr + x * 4;
        p[0] = (uint8_t)(x * 7 + seed); p[1] = (uint8_t)(y * 3 + seed); p[2] = (uint8_t)((x ^ y) + seed); p[3] = 255;
    }
    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return img;
}
static BOOL SamePixels(CGImageRef a, CGImageRef b) {
    if (!a || !b || CGImageGetWidth(a) != CGImageGetWidth(b) || CGImageGetHeight(a) != CGImageGetHeight(b)) return NO;
    CFDataRef da = CGDataProviderCopyData(CGImageGetDataProvider(a)), db = CGDataProviderCopyData(CGImageGetDataProvider(b));
    size_t w = CGImageGetWidth(a), h = CGImageGetHeight(a), ra = CGImageGetBytesPerRow(a), rb = CGImageGetBytesPerRow(b);
    BOOL same = da && db;
    for (size_t y = 0; same && y < h; y++) {
        const uint8_t *pa = CFDataGetBytePtr(da) + y * ra, *pb = CFDataGetBytePtr(db) + y * rb;
        for (size_t x = 0; same && x < w; x++) same = pa[x * 4] == pb[x * 4] && pa[x * 4 + 1] == pb[x * 4 + 1] && pa[x * 4 + 2] == pb[x * 4 + 2];
    }
    if (da) CFRelease(da);
    if (db) CFRelease(db);
    return same;
}
static NSUInteger FilesIn(NSString *dir, NSString *suffix) {
    NSUInteger n = 0;
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil]) if ([f hasSuffix:suffix]) n++;
    return n;
}

int main(int argc, char **argv) { @autoreleasepool {
    NSString *dir = [NSString stringWithFormat:@"%s/cache", argc > 1 ? argv[1] : "/tmp/twpc"];
    [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];
    CGSize land = CGSizeMake(1194, 834), port = CGSizeMake(834, 1194);
    NSString *fileL = DMWPCacheFile(dir, land), *fileP = DMWPCacheFile(dir, port);
    CHECK("the shapes have their own files: landscape -L, portrait -P, in the folder given",
          [fileL.lastPathComponent isEqualToString:@"DesktopPicture-L.bitmap"] && [fileP.lastPathComponent isEqualToString:@"DesktopPicture-P.bitmap"] &&
          [fileL.stringByDeletingLastPathComponent isEqualToString:dir]);
    NSString *sig = @"/var/mobile/x.jpg|123456|1790000000";
    NSString *key = DMWPCacheKey(sig, land, 2.0);
    CHECK("the key: the decoder's version, the file as it is (path, size, date), the screen's points and scale",
          [key hasPrefix:DMWP_CACHE_KEYV @"|"] && [key containsString:sig] && [key containsString:@"1194.0x834.0@2.000"]);
    CHECK("  ... another scale, size, shape or file is another key",
          ![key isEqualToString:DMWPCacheKey(sig, land, 3.0)] && ![key isEqualToString:DMWPCacheKey(sig, CGSizeMake(1366, 1024), 2.0)] &&
          ![key isEqualToString:DMWPCacheKey(sig, port, 2.0)] && ![key isEqualToString:DMWPCacheKey(@"/var/mobile/x.jpg|123457|1790000000", land, 2.0)]);

    CGImageRef pic = MakePicture(301, 203, 0);   // (odd sizes: rows padded)
    double dk[3] = { 0.1, 0.2, 0.3 }, lt[3] = { 0.7, 0.8, 0.9 };
    BOOL wrote = DMWPCacheWrite(fileL, key, pic, 2.0, land, YES, dk, lt);
    struct stat st; stat(fileL.fileSystemRepresentation, &st);
    CHECK("written: the header's page, then the rows as decoded", wrote && st.st_size == (off_t)DMWP_CACHE_HEAD + (off_t)CGImageGetBytesPerRow(pic) * 203);
    CHECK("  ... whole, then renamed: no temporary file left", FilesIn(dir, @".tmp") == 0);
    double sc = 0, rdk[3] = { 0 }, rlt[3] = { 0 }; CGSize pts = CGSizeZero; BOOL topRead = NO;
    CGImageRef back = DMWPCacheRead(fileL, key, &sc, &pts, &topRead, rdk, rlt);
    CHECK("read back under its key: the same pixels, size and format, nothing decoded",
          back && SamePixels(pic, back) && CGImageGetBitsPerPixel(back) == 32 && CGImageGetBitmapInfo(back) == CGImageGetBitmapInfo(pic));
    CHECK("  ... with its scale, points and top strip (the menu bar's text over it)",
          sc == 2.0 && CGSizeEqualToSize(pts, land) && topRead && rdk[0] == 0.1 && rdk[2] == 0.3 && rlt[1] == 0.8);
    CHECK("another key (another picture, the file changed, another screen): not used",
          !DMWPCacheRead(fileL, DMWPCacheKey(sig, land, 3.0), NULL, NULL, NULL, NULL, NULL) &&
          !DMWPCacheRead(fileL, DMWPCacheKey(@"/var/mobile/y.jpg|1|2", land, 2.0), NULL, NULL, NULL, NULL, NULL));
    CHECK("no file: nothing", !DMWPCacheRead(fileP, DMWPCacheKey(sig, port, 2.0), NULL, NULL, NULL, NULL, NULL));

    // (a picture read from the old file keeps its pixels when a new one is renamed over it -- SpringBoard may still show it)
    CGImageRef pic2 = MakePicture(301, 203, 99);
    BOOL wrote2 = DMWPCacheWrite(fileL, key, pic2, 2.0, land, NO, NULL, NULL);
    CHECK("replaced while a picture from the old file is shown: that one keeps its pixels, the new file has the new ones",
          wrote2 && SamePixels(pic, back) && ({ CGImageRef b2 = DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL); BOOL ok = b2 && SamePixels(pic2, b2) && !SamePixels(pic, b2); if (b2) CGImageRelease(b2); ok; }));
    if (back) CGImageRelease(back);

    // damaged files
    NSData *good = [NSData dataWithContentsOfFile:fileL];
    [[good subdataWithRange:NSMakeRange(0, good.length - 100)] writeToFile:fileL atomically:YES];
    CHECK("a short file (cut off): not used", !DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL));
    NSMutableData *bad = [good mutableCopy]; ((uint8_t *)bad.mutableBytes)[0] = 'X'; [bad writeToFile:fileL atomically:YES];
    CHECK("a foreign file (not our mark): not used", !DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL));
    bad = [good mutableCopy]; DMWPCacheHeader hd; memcpy(&hd, bad.bytes, sizeof(hd)); hd.height = 9000; memcpy(bad.mutableBytes, &hd, sizeof(hd)); [bad writeToFile:fileL atomically:YES];
    CHECK("a header that does not fit its file or any screen: not used", !DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL));
    bad = [good mutableCopy]; memcpy(&hd, good.bytes, sizeof(hd)); hd.keyLength = 5000; memcpy(bad.mutableBytes, &hd, sizeof(hd)); [bad writeToFile:fileL atomically:YES];
    CHECK("a key longer than its room: not used", !DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL));
    [[NSData data] writeToFile:fileL atomically:YES];
    CHECK("an empty file: not used", !DMWPCacheRead(fileL, key, NULL, NULL, NULL, NULL, NULL));

    // what is not written
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGContextRef gctx = CGBitmapContextCreate(NULL, 50, 50, 8, 0, gray, kCGImageAlphaNone);
    CGImageRef g = CGBitmapContextCreateImage(gctx);
    CHECK("only 32-bit pictures, with a key, are written", !DMWPCacheWrite(fileP, key, g, 2.0, port, NO, NULL, NULL) && !DMWPCacheWrite(fileP, @"", pic, 2.0, port, NO, NULL, NULL) &&
          !DMWPCacheWrite(fileP, key, NULL, 2.0, port, NO, NULL, NULL));
    CGImageRelease(g); CGContextRelease(gctx); CGColorSpaceRelease(gray);

    BOOL both = DMWPCacheWrite(fileL, key, pic, 2.0, land, NO, NULL, NULL) && DMWPCacheWrite(fileP, DMWPCacheKey(sig, port, 2.0), pic, 2.0, port, NO, NULL, NULL);
    DMWPCacheRemoveAll(dir);
    CHECK("removing takes both shapes' files (another choice, None)", both && FilesIn(dir, @".bitmap") == 0);
    CGImageRelease(pic); CGImageRelease(pic2);
    [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];

    // SpringBoard's wallpaper window by its class name: iPadOS 15's and 16-18's (PosterBoard's), nothing else of SpringBoard's
    CHECK("the wallpaper window known on iPadOS 15 (_SBWallpaperWindow) and 16 to 18 (_SBWallpaperSecureWindow)",
          DMWPIsWallpaperWindowClass(@"_SBWallpaperWindow") && DMWPIsWallpaperWindowClass(@"_SBWallpaperSecureWindow"));
    CHECK("  ... and no other window taken for it", !DMWPIsWallpaperWindowClass(@"SBHomeScreenWindow") && !DMWPIsWallpaperWindowClass(@"SBCoverSheetWindow") &&
          !DMWPIsWallpaperWindowClass(@"SBExternalDisplayWallpaperWindowScene") && !DMWPIsWallpaperWindowClass(@"_SBWallpaperSecureWindowController") &&
          !DMWPIsWallpaperWindowClass(@"UIWindow") && !DMWPIsWallpaperWindowClass(nil));
    printf(fails ? "SOME FAILED\n" : "ALL PASS\n");
    return fails ? 1 : 0;
} }
