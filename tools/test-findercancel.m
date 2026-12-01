// test-findercancel.m -- Finder's tracked copy into a watched Downloads folder (statusbar/Finder.h) stops when the Downloads stack's x is
// clicked, with the REAL code: test-findercancel.sh cuts DMFinderCopyTreeTracked, DMFinderTransfer and DMFinderTransferTracked out of Finder.h
// into fc-slice.inc. The Dock keeps the pointer Finder hands to MSBDDownloadsFinderBegin and writes 1 through it at the x (DMDLSendCancelForEntry);
// here the Begin stub keeps that pointer and the Update stub writes through it after the second 256 KB chunk.
// The copy runs three ways: no file coordination (a drive or the iPad's own folders), coordinated by Foundation's real NSFileCoordinator, and
// coordinated by a coordinator that COPIES the accessor block before calling it, as Foundation may (the review before the device pass: a __block flag whose address
// was handed out before the block existed moves to the heap with that copy; the x then wrote the old stack slot and the copy ran to its end).
// clonefile(2) is refused as between two volumes (EXDEV), the only case the tracked copy streams.
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <sys/clonefile.h>
#include <copyfile.h>
#include <stdatomic.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <stdio.h>

static int gPass = 0, gFail = 0;
static void Check(BOOL ok, NSString *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String);
    if (ok) gPass++; else gFail++;
}

// ---- what the cut-out functions call
static BOOL gCoordinated = NO;
static BOOL DMFinderCoordinated(NSString *p) { (void)p; return gCoordinated; }
static void DMFinderDLLook(void) {}
static long long DMFDFolderSize(NSString *path, unsigned long long stop) {
    NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:path] includingPropertiesForKeys:@[NSURLFileSizeKey] options:0 errorHandler:nil];
    if (!en) return -1;
    unsigned long long total = 0;
    for (NSURL *u in en) { NSNumber *n = nil; [u getResourceValue:&n forKey:NSURLFileSizeKey error:nil]; total += n.unsignedLongLongValue; if (total > stop) break; }
    return (long long)total;
}
static int FCNoClone(const char *s, const char *d, uint32_t f) { (void)s; (void)d; (void)f; errno = EXDEV; return -1; }
#define clonefile FCNoClone
#include "fc-hooks.inc"   // (Finder.h's own typedefs and gFinderDL* pointers)

// ---- the Dock's side: keeps the cancel pointer, writes 1 through it at the x
static _Atomic int *gRegistered = NULL;
static int gUpdates = 0, gCancelAtUpdate = 0, gEndStatus = -1, gEnds = 0;
static int FCWatched(const char *p) { (void)p; return 1; }
static uint64_t FCBegin(const char *n, const char *f, const char *p, int64_t t, _Atomic int *c) { (void)n; (void)f; (void)p; (void)t; gRegistered = c; return 7; }
static void FCUpdate(uint64_t tok, int64_t done, int64_t total) {
    (void)tok; (void)done; (void)total;
    gUpdates++;
    if (gCancelAtUpdate && gUpdates == gCancelAtUpdate && gRegistered) atomic_store(gRegistered, 1);   // (the x, through the pointer the Dock kept)
}
static void FCEnd(uint64_t tok, int status, const char *p) { (void)tok; (void)p; gEndStatus = status; gEnds++; gRegistered = NULL; }

// ---- the file coordinator: Foundation's own, or one that copies the accessor block first
static int gCopyBlocks = 0, gBlockCopies = 0;
@interface FCCoordinator : NSObject
- (instancetype)initWithFilePresenter:(id<NSFilePresenter>)p;
- (void)coordinateReadingItemAtURL:(NSURL *)r options:(NSFileCoordinatorReadingOptions)ro writingItemAtURL:(NSURL *)w options:(NSFileCoordinatorWritingOptions)wo error:(NSError **)e byAccessor:(void (^)(NSURL *, NSURL *))a;
- (void)coordinateWritingItemAtURL:(NSURL *)u1 options:(NSFileCoordinatorWritingOptions)o1 writingItemAtURL:(NSURL *)u2 options:(NSFileCoordinatorWritingOptions)o2 error:(NSError **)e byAccessor:(void (^)(NSURL *, NSURL *))a;
- (void)itemAtURL:(NSURL *)a didMoveToURL:(NSURL *)b;
@end
@implementation FCCoordinator { NSFileCoordinator *_real; }
- (instancetype)initWithFilePresenter:(id<NSFilePresenter>)p { if ((self = [super init])) _real = [[NSFileCoordinator alloc] initWithFilePresenter:p]; return self; }
- (void)coordinateReadingItemAtURL:(NSURL *)r options:(NSFileCoordinatorReadingOptions)ro writingItemAtURL:(NSURL *)w options:(NSFileCoordinatorWritingOptions)wo error:(NSError **)e byAccessor:(void (^)(NSURL *, NSURL *))a {
    if (gCopyBlocks) { void (^b)(NSURL *, NSURL *) = [a copy]; gBlockCopies++; b(r, w); return; }
    [_real coordinateReadingItemAtURL:r options:ro writingItemAtURL:w options:wo error:e byAccessor:a];
}
- (void)coordinateWritingItemAtURL:(NSURL *)u1 options:(NSFileCoordinatorWritingOptions)o1 writingItemAtURL:(NSURL *)u2 options:(NSFileCoordinatorWritingOptions)o2 error:(NSError **)e byAccessor:(void (^)(NSURL *, NSURL *))a {
    if (gCopyBlocks) { void (^b)(NSURL *, NSURL *) = [a copy]; gBlockCopies++; b(u1, u2); return; }
    [_real coordinateWritingItemAtURL:u1 options:o1 writingItemAtURL:u2 options:o2 error:e byAccessor:a];
}
- (void)itemAtURL:(NSURL *)a didMoveToURL:(NSURL *)b { if (!gCopyBlocks) [_real itemAtURL:a didMoveToURL:b]; }   // (only inside a real coordinate call)
@end
#define NSFileCoordinator FCCoordinator

#include "fc-slice.inc"   // (the real DMFinderCopyTreeTracked, DMFinderTransfer, DMFinderTransferTracked)

static const int64_t kSize = 8 * 1024 * 1024;   // 32 chunks of 256 KB
static NSString *MakeFile(NSString *path) {
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)kSize];
    uint8_t *b = d.mutableBytes;
    for (int64_t i = 0; i < kSize; i++) b[i] = (uint8_t)(i * 31 + 7);
    [d writeToFile:path atomically:NO];
    return path;
}
static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL IsCancel(NSError *e) { return e && [e.domain isEqualToString:NSCocoaErrorDomain] && e.code == NSUserCancelledError; }

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: %s <empty work dir>\n", argv[0]); return 2; }
        NSString *root = [NSString stringWithUTF8String:argv[1]];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:nil];
        gFinderDLWatched = FCWatched; gFinderDLBegin = FCBegin; gFinderDLUpdate = FCUpdate; gFinderDLEnd = FCEnd;
        const char *modeName[3] = { "no coordination (a drive)", "Foundation's NSFileCoordinator", "a coordinator that copies the accessor block" };
        int run = 0;
        for (int mode = 0; mode < 3; mode++) {
            for (int move = 0; move < 2; move++) {
                for (int folder = 0; folder < 2; folder++) {
                    for (int cancel = 0; cancel < 2; cancel++) {
                        run++;
                        NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"r%d", run]];
                        NSString *srcDir = [dir stringByAppendingPathComponent:@"src"], *dstDir = [dir stringByAppendingPathComponent:@"Downloads"];
                        [fm createDirectoryAtPath:srcDir withIntermediateDirectories:YES attributes:nil error:nil];
                        [fm createDirectoryAtPath:dstDir withIntermediateDirectories:YES attributes:nil error:nil];
                        NSString *src = [srcDir stringByAppendingPathComponent:folder ? @"Folder" : @"big.bin"];
                        if (folder) {
                            [fm createDirectoryAtPath:src withIntermediateDirectories:YES attributes:nil error:nil];
                            MakeFile([src stringByAppendingPathComponent:@"a.bin"]);
                            MakeFile([src stringByAppendingPathComponent:@"b.bin"]);
                        } else MakeFile(src);
                        NSString *dst = [dstDir stringByAppendingPathComponent:src.lastPathComponent];
                        gCoordinated = mode > 0; gCopyBlocks = mode == 2;
                        gUpdates = 0; gEnds = 0; gEndStatus = -1; gCancelAtUpdate = cancel ? 2 : 0; gBlockCopies = 0;
                        NSError *e = DMFinderTransferTracked(src, dst, !move, YES);
                        NSString *what = [NSString stringWithFormat:@"%s, %s of a %s", modeName[mode], move ? "move" : "copy", folder ? "folder (2 x 8 MB)" : "file (8 MB)"];
                        if (mode == 2) Check(gBlockCopies == 1, [NSString stringWithFormat:@"%@: the accessor block was copied before it ran", what]);
                        if (cancel) {
                            Check(IsCancel(e), [NSString stringWithFormat:@"%@, x after 2 chunks: reported as cancelled (%@)", what, e ? @(e.code) : @"no error"]);
                            Check(gUpdates <= 3, [NSString stringWithFormat:@"%@, x after 2 chunks: stopped at once (%d chunk updates of %d)", what, gUpdates, folder ? 64 : 32]);
                            Check(!Exists(dst), [NSString stringWithFormat:@"%@, x: no partial copy left in Downloads", what]);
                            Check(Exists(src), [NSString stringWithFormat:@"%@, x: the source is kept", what]);
                            Check(gEnds == 1 && gEndStatus == 1, [NSString stringWithFormat:@"%@, x: the row ends as cancelled (status %d)", what, gEndStatus]);
                        } else {
                            BOOL same = folder ? ([[NSData dataWithContentsOfFile:[dst stringByAppendingPathComponent:@"a.bin"]] length] == (NSUInteger)kSize
                                                  && [[NSData dataWithContentsOfFile:[dst stringByAppendingPathComponent:@"b.bin"]] length] == (NSUInteger)kSize)
                                               : [[NSData dataWithContentsOfFile:dst] length] == (NSUInteger)kSize;
                            Check(e == nil && same, [NSString stringWithFormat:@"%@, no x: complete (%@)", what, e ? e.localizedDescription : @"ok"]);
                            Check(move ? !Exists(src) : Exists(src), [NSString stringWithFormat:@"%@, no x: the source %s", what, move ? "is gone" : "is kept"]);
                            Check(gEnds == 1 && gEndStatus == 0 && gUpdates >= (folder ? 64 : 32), [NSString stringWithFormat:@"%@, no x: progress per chunk (%d) and the row ends as done", what, gUpdates]);
                        }
                        [fm removeItemAtPath:dir error:nil];
                    }
                }
            }
        }
        printf("test-findercancel: %d passed, %d failed\n", gPass, gFail);
        return gFail ? 1 : 0;
    }
}
