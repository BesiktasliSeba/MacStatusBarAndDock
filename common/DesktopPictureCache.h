// DesktopPictureCache.h -- Settings > Desktop > Desktop Picture (1.8.9.7, KT 8 Dec: "make it appear immediately after respring as a part of the
// desktop instead of fading in later"): the picture as SpringBoard last showed it on the iPad's own screen, kept decoded in a file, so the next
// SpringBoard shows it in its first frame without decoding anything. Foundation, CoreGraphics and POSIX only (tools/test-desktoppicturecache.sh).
//  - One file per screen shape (portrait, landscape): the light or dark picture shown last in that shape, at the screen's own pixels, exactly as
//    statusbar/MSBDDesktopNotes.m DMWPDecode made it. Written after such a decode (another picture, the other shape, the other appearance, a
//    file whose key is not today's), never at rest; both files go when the choice changes or is set to None, and with the package (postrm).
//  - Its key: what was decoded (the picture file's path, size and date), for which screen (points and scale), by which decoder (DMWP_CACHE_KEYV).
//    A file whose key is not the one asked for is not used: the picture is decoded as before and the file written anew.
//  - Read without decoding: the pixels are mapped from the file (clean pages the system can drop and read again, no copy in SpringBoard's own
//    memory) and handed to Core Animation as the view's picture. A short, damaged or foreign file is not used.
//  - Written whole under a temporary name, then renamed over the old one: a reader never sees half a file, and a mapping of the old one stays valid.
// (DMWP names: a crash in any of it is the Desktop Picture's, tools/crashmap-rules.txt -- the crash guard sets it to None.)
#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <fcntl.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define DMWP_CACHE_DIR    @"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar"
#define DMWP_CACHE_NAME   @"DesktopPicture-%@.bitmap"   // (P: portrait, L: landscape)
#define DMWP_CACHE_KEYV   @"DMWP1"                       // (the decoder's version: change it when DMWPDecode's output changes)
#define DMWP_CACHE_HEAD   4096u                          // (the header's room: the pixels start on a page boundary, for the mapping)
#define DMWP_CACHE_MAGIC  "MSBDWPC1"
#define DMWP_CACHE_MAXPX  8192u                          // (no screen is larger: anything else is not ours)

typedef struct {
    char magic[8];
    uint32_t width, height, bytesPerRow, bitmapInfo;
    double scale, pointsW, pointsH;
    uint32_t topRead, keyLength;
    double darkest[3], lightest[3];
} DMWPCacheHeader;   // (then the key's UTF-8 bytes, inside DMWP_CACHE_HEAD; then height * bytesPerRow bytes of pixels)

// The file for a screen of this size in points (portrait or landscape: its shape).
static inline NSString *DMWPCacheFile(NSString *dir, CGSize points) {
    return [dir stringByAppendingPathComponent:[NSString stringWithFormat:DMWP_CACHE_NAME, points.height > points.width ? @"P" : @"L"]];
}
// The key of a decode: the decoder's version, the picture file as it is now (fileSig: path, size and date), the screen's points and scale.
static inline NSString *DMWPCacheKey(NSString *fileSig, CGSize points, double scale) {
    return [NSString stringWithFormat:@"%@|%@|%.1fx%.1f@%.3f", DMWP_CACHE_KEYV, fileSig ?: @"-", points.width, points.height, scale];
}
static inline BOOL DMWPCacheWriteAll(int fd, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    while (n > 0) {
        ssize_t w = write(fd, p, n);
        if (w <= 0) return NO;
        p += w; n -= (size_t)w;
    }
    return YES;
}
// Writes the decoded picture (32-bit pixels, as DMWPDecode makes them) under `key`: whole under a temporary name, then renamed. NO when it could not.
static inline BOOL DMWPCacheWrite(NSString *file, NSString *key, CGImageRef img, double scale, CGSize points, BOOL topRead, const double darkest[3], const double lightest[3]) {
    if (!file.length || !key.length || !img || CGImageGetBitsPerPixel(img) != 32 || CGImageGetBitsPerComponent(img) != 8) return NO;
    size_t w = CGImageGetWidth(img), h = CGImageGetHeight(img), bpr = CGImageGetBytesPerRow(img);
    NSData *k = [key dataUsingEncoding:NSUTF8StringEncoding];
    if (!w || !h || w > DMWP_CACHE_MAXPX || h > DMWP_CACHE_MAXPX || bpr < w * 4 || sizeof(DMWPCacheHeader) + k.length > DMWP_CACHE_HEAD) return NO;
    CFDataRef px = CGDataProviderCopyData(CGImageGetDataProvider(img));
    if (!px) return NO;
    BOOL ok = (size_t)CFDataGetLength(px) >= bpr * h;
    uint8_t head[DMWP_CACHE_HEAD];
    memset(head, 0, sizeof(head));
    DMWPCacheHeader hd;
    memset(&hd, 0, sizeof(hd));
    memcpy(hd.magic, DMWP_CACHE_MAGIC, 8);
    hd.width = (uint32_t)w; hd.height = (uint32_t)h; hd.bytesPerRow = (uint32_t)bpr; hd.bitmapInfo = (uint32_t)CGImageGetBitmapInfo(img);
    hd.scale = scale; hd.pointsW = points.width; hd.pointsH = points.height;
    hd.topRead = topRead ? 1 : 0; hd.keyLength = (uint32_t)k.length;
    for (int i = 0; i < 3; i++) { hd.darkest[i] = darkest ? darkest[i] : 0; hd.lightest[i] = lightest ? lightest[i] : 0; }
    memcpy(head, &hd, sizeof(hd));
    memcpy(head + sizeof(hd), k.bytes, k.length);
    [[NSFileManager defaultManager] createDirectoryAtPath:file.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *tmp = [file stringByAppendingFormat:@".%d.tmp", (int)getpid()];
    int fd = ok ? open(tmp.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0644) : -1;
    if (fd < 0) ok = NO;
    if (ok) ok = DMWPCacheWriteAll(fd, head, sizeof(head)) && DMWPCacheWriteAll(fd, CFDataGetBytePtr(px), bpr * h);
    if (fd >= 0) { if (ok) ok = fsync(fd) == 0; close(fd); }
    if (ok) ok = rename(tmp.fileSystemRepresentation, file.fileSystemRepresentation) == 0;
    if (!ok) unlink(tmp.fileSystemRepresentation);
    CFRelease(px);
    return ok;
}
static inline void DMWPCacheUnmap(void *info, const void *data, size_t size) { (void)data; (void)size; munmap(info, (size_t)DMWP_CACHE_HEAD + size); }
// The picture of `file` when its key is `key` (else NULL): mapped, not copied, not decoded. Its scale, points and top strip come back too.
static inline CGImageRef DMWPCacheRead(NSString *file, NSString *key, double *scaleOut, CGSize *pointsOut, BOOL *topReadOut, double darkest[3], double lightest[3]) CF_RETURNS_RETAINED {
    if (!file.length || !key.length) return NULL;
    int fd = open(file.fileSystemRepresentation, O_RDONLY);
    if (fd < 0) return NULL;
    struct stat st;
    uint8_t head[DMWP_CACHE_HEAD];
    BOOL ok = fstat(fd, &st) == 0 && st.st_size >= (off_t)DMWP_CACHE_HEAD && pread(fd, head, sizeof(head), 0) == (ssize_t)sizeof(head);
    DMWPCacheHeader hd;
    memset(&hd, 0, sizeof(hd));
    if (ok) memcpy(&hd, head, sizeof(hd));
    NSData *k = [key dataUsingEncoding:NSUTF8StringEncoding];
    if (ok) ok = memcmp(hd.magic, DMWP_CACHE_MAGIC, 8) == 0 && hd.keyLength == k.length && sizeof(hd) + hd.keyLength <= DMWP_CACHE_HEAD &&
                 memcmp(head + sizeof(hd), k.bytes, k.length) == 0;
    if (ok) ok = hd.width && hd.height && hd.width <= DMWP_CACHE_MAXPX && hd.height <= DMWP_CACHE_MAXPX && hd.bytesPerRow >= hd.width * 4 &&
                 hd.bytesPerRow <= hd.width * 4 + 256 && st.st_size == (off_t)DMWP_CACHE_HEAD + (off_t)hd.bytesPerRow * hd.height && hd.scale > 0 &&
                 hd.scale <= 4.0;
    size_t len = ok ? (size_t)hd.bytesPerRow * hd.height : 0;
    void *map = ok ? mmap(NULL, DMWP_CACHE_HEAD + len, PROT_READ, MAP_PRIVATE, fd, 0) : MAP_FAILED;
    close(fd);
    if (map == MAP_FAILED) return NULL;
    CGDataProviderRef dp = CGDataProviderCreateWithData(map, (const uint8_t *)map + DMWP_CACHE_HEAD, len, DMWPCacheUnmap);
    if (!dp) { munmap(map, DMWP_CACHE_HEAD + len); return NULL; }
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGImageRef img = CGImageCreate(hd.width, hd.height, 8, 32, hd.bytesPerRow, cs, (CGBitmapInfo)hd.bitmapInfo, dp, NULL, false, kCGRenderingIntentDefault);
    CGColorSpaceRelease(cs);
    CGDataProviderRelease(dp);   // (the image holds it; the mapping goes with the last of them)
    if (!img) return NULL;
    if (scaleOut) *scaleOut = hd.scale;
    if (pointsOut) *pointsOut = CGSizeMake(hd.pointsW, hd.pointsH);
    if (topReadOut) *topReadOut = hd.topRead != 0;
    for (int i = 0; i < 3; i++) { if (darkest) darkest[i] = hd.darkest[i]; if (lightest) lightest[i] = hd.lightest[i]; }
    return img;
}
// Both files gone (the choice changed or is None: no decoded copy of a picture that is no longer chosen stays on disk).
static inline void DMWPCacheRemoveAll(NSString *dir) {
    for (NSString *s in @[@"P", @"L"]) unlink([dir stringByAppendingPathComponent:[NSString stringWithFormat:DMWP_CACHE_NAME, s]].fileSystemRepresentation);
}
// SpringBoard's wallpaper window, by its class name (the window list is all that is asked while SpringBoard starts): _SBWallpaperWindow on
// iPadOS 15, _SBWallpaperSecureWindow on 16, 17 and 18 (PosterBoard's).
static inline BOOL DMWPIsWallpaperWindowClass(NSString *name) {
    return [name hasPrefix:@"_SBWallpaper"] && [name hasSuffix:@"Window"];
}
