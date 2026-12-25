// test-findercancel.m -- Direct-linked Mac Catalyst test of Finder's tracked copy cancellation (statusbar/MSBDNativeWindowFinder.m).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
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

static BOOL gCoordinated = NO;
static BOOL FCCoordinated(NSString *p) { (void)p; return gCoordinated; }
static int FCNoClone(const char *s, const char *d, uint32_t f) { (void)s; (void)d; (void)f; errno = EXDEV; return -1; }

// Somebody else (a browser's download, the Files app) puts an item of that name there after the name was chosen: at the copy's first step.
static NSString *gTheirs = nil; static BOOL gTheirsFolder = NO;
static int FCTheirsFirst(const char *s, const char *d, uint32_t f) {
    (void)s; (void)f;
    if (gTheirs && [@(d) hasSuffix:@"/Downloads/Item"]) {   // (the coordinator may spell the way to it differently)
        NSString *file = gTheirs; gTheirs = nil;
        if (gTheirsFolder) { mkdir(file.fileSystemRepresentation, 0755); file = [file stringByAppendingPathComponent:@"theirs.txt"]; }
        [[@"theirs" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:file atomically:NO];
    }
    errno = EXDEV; return -1;
}

static _Atomic int *gRegistered = NULL;
static int gUpdates = 0, gCancelAtUpdate = 0, gEndStatus = -1, gEnds = 0;
static int FCWatched(const char *p) { (void)p; return 1; }
static uint64_t FCBegin(const char *n, const char *f, const char *p, int64_t t, _Atomic int *c) { (void)n; (void)f; (void)p; (void)t; gRegistered = c; return 7; }
static void FCUpdate(uint64_t tok, int64_t done, int64_t total) {
    (void)tok; (void)done; (void)total;
    gUpdates++;
    if (gCancelAtUpdate && gUpdates == gCancelAtUpdate && gRegistered) atomic_store(gRegistered, 1);
}
static void FCEnd(uint64_t tok, int status, const char *p) { (void)tok; (void)p; gEndStatus = status; gEnds++; gRegistered = NULL; }

static int gCopyBlocks = 0, gBlockCopies = 0;
static void (*gOrigReadWrite)(id, SEL, NSURL *, NSFileCoordinatorReadingOptions, NSURL *, NSFileCoordinatorWritingOptions, NSError **, void (^)(NSURL *, NSURL *));
static void (*gOrigWriteWrite)(id, SEL, NSURL *, NSFileCoordinatorWritingOptions, NSURL *, NSFileCoordinatorWritingOptions, NSError **, void (^)(NSURL *, NSURL *));
static void (*gOrigDidMove)(id, SEL, NSURL *, NSURL *);

static void SwizReadWrite(id self, SEL _cmd, NSURL *r, NSFileCoordinatorReadingOptions ro, NSURL *w, NSFileCoordinatorWritingOptions wo, NSError **e, void (^a)(NSURL *, NSURL *)) {
    if (gCopyBlocks) { void (^b)(NSURL *, NSURL *) = [a copy]; gBlockCopies++; b(r, w); return; }
    gOrigReadWrite(self, _cmd, r, ro, w, wo, e, a);
}
static void SwizWriteWrite(id self, SEL _cmd, NSURL *u1, NSFileCoordinatorWritingOptions o1, NSURL *u2, NSFileCoordinatorWritingOptions o2, NSError **e, void (^a)(NSURL *, NSURL *)) {
    if (gCopyBlocks) { void (^b)(NSURL *, NSURL *) = [a copy]; gBlockCopies++; b(u1, u2); return; }
    gOrigWriteWrite(self, _cmd, u1, o1, u2, o2, e, a);
}
static void SwizDidMove(id self, SEL _cmd, NSURL *a, NSURL *b) {
    if (!gCopyBlocks) gOrigDidMove(self, _cmd, a, b);
}

static void InstallCoordinatorSwizzles(void) {
    Class cls = [NSFileCoordinator class];
    Method m1 = class_getInstanceMethod(cls, @selector(coordinateReadingItemAtURL:options:writingItemAtURL:options:error:byAccessor:));
    gOrigReadWrite = (void *)method_setImplementation(m1, (IMP)SwizReadWrite);
    Method m2 = class_getInstanceMethod(cls, @selector(coordinateWritingItemAtURL:options:writingItemAtURL:options:error:byAccessor:));
    gOrigWriteWrite = (void *)method_setImplementation(m2, (IMP)SwizWriteWrite);
    Method m3 = class_getInstanceMethod(cls, @selector(itemAtURL:didMoveToURL:));
    gOrigDidMove = (void *)method_setImplementation(m3, (IMP)SwizDidMove);
}

static const int64_t kSize = 8 * 1024 * 1024;
static NSString *MakeFile(NSString *path) {
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)kSize];
    uint8_t *b = d.mutableBytes;
    for (int64_t i = 0; i < kSize; i++) b[i] = (uint8_t)(i * 31 + 7);
    [d writeToFile:path atomically:NO];
    return path;
}
static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL Theirs(NSString *p) { return [[NSData dataWithContentsOfFile:p] isEqualToData:[@"theirs" dataUsingEncoding:NSUTF8StringEncoding]]; }
static BOOL IsCancel(NSError *e) { return e && [e.domain isEqualToString:NSCocoaErrorDomain] && e.code == NSUserCancelledError; }

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: %s <empty work dir>\n", argv[0]); return 2; }
        InstallCoordinatorSwizzles();
        gMSBDTestClonefileFn = FCNoClone;
        gMSBDTestCoordinatedFn = FCCoordinated;
        MSBDTestSetFinderDLHooks(FCWatched, FCBegin, FCUpdate, FCEnd);

        NSString *root = [NSString stringWithUTF8String:argv[1]];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:nil];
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
                        NSError *e = MSBDTestFinderTransferTracked(src, dst, !move, YES);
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
        // ---- an item of somebody else's at the target is never copied into and never deleted (660) ----
        for (int mode = 0; mode < 2; mode++) for (int move = 0; move < 2; move++) for (int kind = 0; kind < 4; kind++) {
            // kind 0: a folder, their folder comes and the x is clicked; 1: a file, theirs comes; 2: the source is gone and theirs stands there; 3: a link
            run++;
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"r%d", run]];
            NSString *srcDir = [dir stringByAppendingPathComponent:@"src"], *dstDir = [dir stringByAppendingPathComponent:@"Downloads"];
            [fm createDirectoryAtPath:srcDir withIntermediateDirectories:YES attributes:nil error:nil];
            [fm createDirectoryAtPath:dstDir withIntermediateDirectories:YES attributes:nil error:nil];
            NSString *src = [srcDir stringByAppendingPathComponent:@"Item"], *dst = [dstDir stringByAppendingPathComponent:@"Item"];
            if (kind == 0) { [fm createDirectoryAtPath:src withIntermediateDirectories:YES attributes:nil error:nil]; MakeFile([src stringByAppendingPathComponent:@"a.bin"]); }
            else if (kind == 1) MakeFile(src);
            else if (kind == 3) symlink("nowhere", src.fileSystemRepresentation);
            if (kind >= 2) [[@"theirs" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:dst atomically:NO];
            gTheirs = kind < 2 ? dst : nil; gTheirsFolder = kind == 0;
            gMSBDTestClonefileFn = FCTheirsFirst;
            gCoordinated = mode > 0; gCopyBlocks = 0; gUpdates = 0; gEnds = 0; gEndStatus = -1; gCancelAtUpdate = kind == 0 ? 2 : 0;
            NSError *e = MSBDTestFinderTransferTracked(src, dst, !move, YES);
            NSString *what = [NSString stringWithFormat:@"%s, %s, %s", modeName[mode], move ? "move" : "copy",
                              kind == 0 ? "a folder of that name came meanwhile" : kind == 1 ? "a file of that name came meanwhile" : kind == 2 ? "the source is gone, a file of that name there" : "a link, a file of that name there"];
            Check(Theirs(kind == 0 ? [dst stringByAppendingPathComponent:@"theirs.txt"] : dst), [what stringByAppendingString:@": it is still there, unchanged"]);
            if (kind == 0) Check([fm contentsOfDirectoryAtPath:dst error:nil].count == 1, [what stringByAppendingString:@": nothing of ours was put into it"]);
            Check(e != nil && gEnds == 1 && gEndStatus == 1, [what stringByAppendingString:@": the copy says that it failed"]);
            if (kind != 2) Check(Exists(src), [what stringByAppendingString:@": the source is kept"]);
            [fm removeItemAtPath:dir error:nil];
        }
        gMSBDTestClonefileFn = FCNoClone; gCancelAtUpdate = 0; gCoordinated = NO;

        // ---- a named pipe in a folder: refused, the file queue goes on (660: open() waited for its writer) ----
        {
            NSString *dir = [root stringByAppendingPathComponent:@"pipe"], *src = [dir stringByAppendingPathComponent:@"src/Folder"], *dstDir = [dir stringByAppendingPathComponent:@"Downloads"];
            [fm createDirectoryAtPath:src withIntermediateDirectories:YES attributes:nil error:nil];
            [fm createDirectoryAtPath:dstDir withIntermediateDirectories:YES attributes:nil error:nil];
            NSString *pipeAt = [src stringByAppendingPathComponent:@"a pipe"], *dst = [dstDir stringByAppendingPathComponent:@"Folder"];
            mkfifo(pipeAt.fileSystemRepresentation, 0644);
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            __block NSError *e = nil;
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ e = MSBDTestFinderTransferTracked(src, dst, YES, YES); dispatch_semaphore_signal(done); });
            BOOL back = dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC))) == 0;
            Check(back, @"a folder with a named pipe: the copy comes back");
            if (!back) { int w = open(pipeAt.fileSystemRepresentation, O_WRONLY | O_NONBLOCK); if (w >= 0) close(w); dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC))); }
            Check(e != nil && !Exists(dst) && Exists(pipeAt), @"a folder with a named pipe: it says so, no half copy stays, the source is kept");
            [fm removeItemAtPath:dir error:nil];
        }
        printf("test-findercancel: %d passed, %d failed\n", gPass, gFail);
        return gFail ? 1 : 0;
    }
}
