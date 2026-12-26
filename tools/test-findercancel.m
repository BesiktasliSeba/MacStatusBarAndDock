// test-findercancel.m -- Direct-linked Mac Catalyst test of Finder's tracked copy cancellation (statusbar/MSBDNativeWindowFinder.m).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#include <sys/stat.h>
#include <sys/clonefile.h>
#include <copyfile.h>
#include <sys/xattr.h>
#include <sys/time.h>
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
static int gFCWatchedNow = 1; static BOOL gFCSlow = NO;
static int FCWatched(const char *p) { (void)p; return gFCWatchedNow; }
static uint64_t FCBegin(const char *n, const char *f, const char *p, int64_t t, _Atomic int *c) { (void)n; (void)f; (void)p; (void)t; gRegistered = c; return 7; }
static void FCUpdate(uint64_t tok, int64_t done, int64_t total) {
    (void)tok; (void)done; (void)total;
    gUpdates++; if (gFCSlow) usleep(100000);   // (a slow drive)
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

// A copy nobody watches (Undo and Redo to a drive), as slow
static void (^gAtCopied)(void);
static void FCCopied(void) { if (gFCSlow && !gFCWatchedNow) usleep(100000); if (gAtCopied) gAtCopied(); }
// The folder is taken from under its name and a link to another one put there, as whoever owns it can at any time
static void Swap(NSString *dir, NSString *to) { rename(dir.fileSystemRepresentation, [dir stringByAppendingString:@".away"].fileSystemRepresentation); symlink(to.fileSystemRepresentation, dir.fileSystemRepresentation); }
dispatch_queue_t MSBDTestFinderFileQueue(void); void MSBDTestFinderGoesOn(void); void MSBDNativeBeforeRestart(void);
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
static void Put(NSString *p, NSString *t) { int fd = open(p.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0644); if (fd < 0 || write(fd, t.UTF8String, strlen(t.UTF8String)) < 0) printf("      cannot write %s\n", p.UTF8String); if (fd >= 0) close(fd); }
static NSString *Got(NSString *p) { char b[256]; int fd = open(p.fileSystemRepresentation, O_RDONLY); ssize_t n = fd < 0 ? -1 : read(fd, b, sizeof b); if (fd >= 0) close(fd); return n < 0 ? nil : [[NSString alloc] initWithBytes:b length:(NSUInteger)n encoding:NSISOLatin1StringEncoding]; }
static int Twins(NSString *d) { int n = 0; for (int i = 0; i < 16; i++) n += [Got([d stringByAppendingFormat:@"/._a%d.txt", i]) isEqual:[NSString stringWithFormat:@"my own words %d", i]]; return n; }
static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL Theirs(NSString *p) { return [[NSData dataWithContentsOfFile:p] isEqualToData:[@"theirs" dataUsingEncoding:NSUTF8StringEncoding]]; }
static BOOL IsCancel(NSError *e) { return e && [e.domain isEqualToString:NSCocoaErrorDomain] && e.code == NSUserCancelledError; }

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: %s <empty work dir>\n", argv[0]); return 2; }
        InstallCoordinatorSwizzles();
        gMSBDTestClonefileFn = FCNoClone;
        gMSBDTestCoordinatedFn = FCCoordinated; gMSBDTestCopiedFn = FCCopied; gMSBDTestFinderAlwaysWritable = YES;
        MSBDTestSetFinderDLHooks(FCWatched, FCBegin, FCUpdate, FCEnd);

        NSString *root = [NSString stringWithUTF8String:argv[1]];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:nil];
        const char *modeName[3] = { "no coordination (a drive)", "Foundation's NSFileCoordinator", "a coordinator that copies the accessor block" };
        int run = 0;
        // ---- a drive that keeps a file's tags in a file beside it, "._name" (FAT32, exFAT) ----
        if (getenv("FC_DRIVE")) {
            NSString *drive = @(getenv("FC_DRIVE")), *from = [root stringByAppendingPathComponent:@"tags"], *shelf = [from stringByAppendingPathComponent:@"Shelf"]; gCoordinated = NO; gCopyBlocks = NO; gCancelAtUpdate = 0;
            [fm createDirectoryAtPath:shelf withIntermediateDirectories:YES attributes:nil error:nil];
            for (int i = 0; i < 6; i++) { NSString *p = [shelf stringByAppendingFormat:@"/f%d.txt", i]; [@"text" writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; setxattr(p.fileSystemRepresentation, "x.tag", "blue", 4, 0, 0); }
            BOOL (^whole)(NSString *) = ^BOOL(NSString *d) { char v[5] = ""; for (int i = 0; i < 6; i++) { NSString *p = [d stringByAppendingFormat:@"/f%d.txt", i]; if (![[NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] isEqualToString:@"text"] || getxattr(p.fileSystemRepresentation, "x.tag", v, 4, 0, 0) != 4) return NO; } return YES; };
            NSString *there = [drive stringByAppendingPathComponent:@"Shelf"], *again = [drive stringByAppendingPathComponent:@"Shelf 2"];
            NSError *e = MSBDTestFinderTransferTracked(shelf, there, YES, YES);
            Check(!e && whole(there) && Exists([there stringByAppendingPathComponent:@"._f0.txt"]), [NSString stringWithFormat:@"exFAT: a folder with tagged files goes there whole (%@)", e.localizedDescription ?: @"ok"]);
            e = MSBDTestFinderTransferTracked(there, again, YES, YES);
            Check(!e && whole(again), [NSString stringWithFormat:@"exFAT: the same folder copied on the drive, with its \"._\" files (%@)", e.localizedDescription ?: @"ok"]);
            // (stopped at the last file: what was copied, tags and all, goes away again)
            NSString *part = [drive stringByAppendingPathComponent:@"Shelf 3"]; NSString *big = [shelf stringByAppendingPathComponent:@"zz.bin"]; MakeFile(big); setxattr(big.fileSystemRepresentation, "x.tag", "blue", 4, 0, 0);
            gUpdates = 0; gCancelAtUpdate = 8; e = MSBDTestFinderTransferTracked(shelf, part, YES, YES); gCancelAtUpdate = 0;
            Check(IsCancel(e) && !Exists(part), [NSString stringWithFormat:@"exFAT: a copy that is stopped: nothing half is left (%@)", [[fm contentsOfDirectoryAtPath:part error:nil] componentsJoinedByString:@" "] ?: @"gone"]);
            unlink(big.fileSystemRepresentation);
            NSString *back = [root stringByAppendingPathComponent:@"tags/Back"]; e = MSBDTestFinderTransferTracked(there, back, NO, YES);
            Check(!e && whole(back) && !Exists(there), [NSString stringWithFormat:@"exFAT: moved back: whole here, gone there (%@)", e.localizedDescription ?: @"ok"]);
            // (from a disk that keeps tags itself a "._name" is a file like any other: what does not reach the drive is not taken away. Bare calls: Foundation has rules of its own for such names)
            NSString *twins = [from stringByAppendingPathComponent:@"Twins"], *twinsThere = [drive stringByAppendingPathComponent:@"Twins"]; mkdir(twins.fileSystemRepresentation, 0755);
            for (int i = 0; i < 16; i++) { NSString *p = [twins stringByAppendingFormat:@"/a%d.txt", i]; Put(p, @"text"); setxattr(p.fileSystemRepresentation, "x.tag", "blue", 4, 0, 0); Put([twins stringByAppendingFormat:@"/._a%d.txt", i], [NSString stringWithFormat:@"my own words %d", i]); }
            int made = Twins(twins);
            e = MSBDTestFinderTransferTracked(twins, twinsThere, NO, YES); int kept = Twins(twins), texts = 0; for (int i = 0; i < 16; i++) texts += [Got([twinsThere stringByAppendingFormat:@"/a%d.txt", i]) isEqual:@"text"];
            Check(made == 16 && kept == 16 && texts == 16, [NSString stringWithFormat:@"exFAT: \"._\" files of one's own: still here, none lost and none half there (%d made, %d here, %d there, %d texts; %@)", made, kept, Twins(twinsThere), texts, e.localizedDescription ?: @"ok"]);
            [fm removeItemAtPath:from error:nil];
            if (getenv("FC_DRIVE_ONLY")) return gFail ? 1 : 0;
        }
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
            if (kind == 0 && move) { gTheirs = nil; mkdir(dst.fileSystemRepresentation, 0755); [[@"theirs" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[dst stringByAppendingPathComponent:@"theirs.txt"] atomically:NO]; }   // (a moved folder is never cloned whole: it stands there before the first step)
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

        // ---- a move to another volume takes away only what its copy has (700): what came or changed meanwhile stays, and a late x stops nothing ----
        for (int mode = 0; mode < 2; mode++) for (int seen = 0; seen < 2; seen++) {
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"late-%d%d", mode, seen]], *src = [dir stringByAppendingPathComponent:@"src/Folder"], *dst = [dir stringByAppendingPathComponent:@"Drive/Folder"], *in = [src stringByAppendingPathComponent:@"in"];
            [fm createDirectoryAtPath:in withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
            MakeFile([src stringByAppendingPathComponent:@"a"]); MakeFile([src stringByAppendingPathComponent:@"b"]); [@"x" writeToFile:[in stringByAppendingPathComponent:@"c"] atomically:NO encoding:NSUTF8StringEncoding error:nil];
            gFCWatchedNow = seen; gCoordinated = mode; gUpdates = 0; gEnds = 0; gEndStatus = -1; gCancelAtUpdate = 0; __block int n = 0;
            gAtCopied = ^{ if (++n != 66) return;   // (2 x 32 pieces and one small file; then the copy is whole and the source is about to go)
                [@"new" writeToFile:[in stringByAppendingPathComponent:@"new"] atomically:NO encoding:NSUTF8StringEncoding error:nil]; [fm createDirectoryAtPath:[src stringByAppendingPathComponent:@"empty"] withIntermediateDirectories:NO attributes:nil error:nil];
                int fd = open([src stringByAppendingPathComponent:@"a"].fileSystemRepresentation, O_WRONLY); pwrite(fd, "later", 5, 0); close(fd); };
            NSError *e = MSBDTestFinderTransferTracked(src, dst, NO, YES); gAtCopied = nil; NSString *what = [NSString stringWithFormat:@"a move to another volume, %s, %s", modeName[mode], seen ? "watched" : "unwatched"];
            Check(n == 66 && Exists([in stringByAppendingPathComponent:@"new"]) && Exists([src stringByAppendingPathComponent:@"empty"]), [what stringByAppendingString:@": a file and a folder that came meanwhile stay where they are"]);
            Check([[[NSData dataWithContentsOfFile:[src stringByAppendingPathComponent:@"a"]] subdataWithRange:NSMakeRange(0, 5)] isEqualToData:[@"later" dataUsingEncoding:NSUTF8StringEncoding]], [what stringByAppendingString:@": a file written to after it was read stays too"]);
            Check(!Exists([src stringByAppendingPathComponent:@"b"]) && !Exists([in stringByAppendingPathComponent:@"c"]) && Exists([dst stringByAppendingPathComponent:@"a"]) && Exists([dst stringByAppendingPathComponent:@"b"]) && Exists([dst stringByAppendingPathComponent:@"in/c"]), [what stringByAppendingString:@": what the copy has is moved"]);
            Check([e.localizedDescription containsString:@"was added or changed meanwhile"] && (!seen || (gEnds == 1 && gEndStatus == 0)), [NSString stringWithFormat:@"%@: it says so, the copy stands (%@, %d)", what, e.localizedDescription, gEndStatus]);
            [fm removeItemAtPath:dir error:nil];
            // the x while the source goes
            if (!seen) continue;
            NSString *one = [dir stringByAppendingPathComponent:@"one"], *to = [dir stringByAppendingPathComponent:@"Drive/one"]; [fm createDirectoryAtPath:to.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; MakeFile(one);
            gEnds = 0; gEndStatus = -1; n = 0; gAtCopied = ^{ if (++n == 33 && gRegistered) atomic_store(gRegistered, 1); };
            e = MSBDTestFinderTransferTracked(one, to, NO, YES); gAtCopied = nil;
            Check(n == 33 && !e && !Exists(one) && Exists(to) && gEnds == 1 && gEndStatus == 0, [NSString stringWithFormat:@"%@: an x after the copy is whole: the move is done, not stopped (%@, %d)", what, e, gEndStatus]);
            [fm removeItemAtPath:dir error:nil];
        }
        gFCWatchedNow = 1; gCoordinated = NO;
        // ---- the drive's own word (717): it could not write the copy for good, so the source stays; a drive that knows no such order is no reason to keep it ----
        for (int k = 0; k < 3; k++) {   // (2: the drive is gone, and with it the copy, whatever it answers)
            NSString *dir = [root stringByAppendingPathComponent:k == 2 ? @"out-gone" : k ? @"out-unknown" : @"out-failed"], *one = [dir stringByAppendingPathComponent:@"one"], *to = [dir stringByAppendingPathComponent:@"Drive/one"];
            [fm createDirectoryAtPath:to.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; MakeFile(one);
            gMSBDTestWrittenOut = k ? ENOTSUP : EIO; gEnds = 0; gEndStatus = -1; gCancelAtUpdate = 0; if (k == 2) gAtCopied = ^{ [NSFileManager.defaultManager removeItemAtPath:to error:nil]; };
            NSError *e = MSBDTestFinderTransferTracked(one, to, NO, YES); gMSBDTestWrittenOut = -1; gAtCopied = nil;
            if (k == 2) Check([e.localizedDescription containsString:@"could not write it for good"] && Exists(one) && !Exists(to), [NSString stringWithFormat:@"a move to a drive that is gone, and the copy with it: the original stays (%@)", e.localizedDescription]);
            else if (k) Check(!e && !Exists(one) && Exists(to), @"a move to a drive that knows no order to write out: done");
            else Check([e.localizedDescription containsString:@"could not write it for good"] && Exists(one) && Exists(to), [NSString stringWithFormat:@"a move to a drive that could not write the copy out: the original stays, and it says so (%@)", e.localizedDescription]);
            [fm removeItemAtPath:dir error:nil];
        }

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
        // ---- 692: SpringBoard goes (a respring, an update) in the middle of a copy: the copy stops, no half of it stays, the source is untouched ----
        BOOL restarts = getenv("FC_NO_RESTART") == NULL;   // (15 s: the older broken copies do without)
        for (int own = 0; restarts && own < 2; own++) for (int move = 0; move < 2; move++) for (int tree = 0; tree < 2; tree++) {   // (own: the Downloads stack shows it; else nobody does)
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"restart-%d%d%d", own, move, tree]], *src = [dir stringByAppendingPathComponent:@"src/Item"], *dstDir = [dir stringByAppendingPathComponent:@"Drive"], *dst = [dstDir stringByAppendingPathComponent:@"Item"];
            [fm createDirectoryAtPath:dstDir withIntermediateDirectories:YES attributes:nil error:nil];
            [fm createDirectoryAtPath:tree ? src : src.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
            if (tree) { MakeFile([src stringByAppendingPathComponent:@"one"]); MakeFile([src stringByAppendingPathComponent:@"two"]); } else MakeFile(src);
            gFCWatchedNow = own; gFCSlow = YES; gCoordinated = NO; gUpdates = 0; gCancelAtUpdate = 0;
            __block NSError *e = nil; __block BOOL ended = NO;
            dispatch_async(MSBDTestFinderFileQueue(), ^{ e = MSBDTestFinderTransferTracked(src, dst, !move, YES); ended = YES; });
            usleep(300000); BOOL began = Exists(dst) && !ended;
            CFAbsoluteTime t = CFAbsoluteTimeGetCurrent(); MSBDNativeBeforeRestart(); double took = CFAbsoluteTimeGetCurrent() - t;
            BOOL half = Exists(dst);
            dispatch_sync(MSBDTestFinderFileQueue(), ^{});
            NSString *what = [NSString stringWithFormat:@"a respring in the middle of a %s of a %s (%s)", move ? "move to a drive" : "copy", tree ? "folder" : "file", own ? "watched" : "unwatched"];
            Check(began && !half && took < 1.7, [NSString stringWithFormat:@"%@: nothing of it stands there under its name (%.1f s)", what, took]);
            Check(Exists(tree ? [src stringByAppendingPathComponent:@"two"] : src) && (!tree || Exists([src stringByAppendingPathComponent:@"one"])), [what stringByAppendingString:@": the source is whole"]);
            Check(ended && e.code == NSUserCancelledError, [what stringByAppendingString:@": it counts as stopped"]);
            NSError *n = MSBDTestFinderTransferTracked(src, dst, YES, YES); Check(n.code == NSUserCancelledError && !Exists(dst), [what stringByAppendingString:@": and none begins any more"]);
            MSBDTestFinderGoesOn(); gFCSlow = NO;
            Check(MSBDTestFinderTransferTracked(src, dst, !move, YES) == nil && Exists(dst) && Exists(src) == !move, [what stringByAppendingString:@": SpringBoard stayed after all: the next one goes through"]);
            [fm removeItemAtPath:dir error:nil];
        }
        if (restarts) {   // (what stands there already is somebody else's: never taken away; and with nothing running it takes no time)
            NSString *dir = [root stringByAppendingPathComponent:@"restart-theirs"], *src = [dir stringByAppendingPathComponent:@"Item"], *dst = [dir stringByAppendingPathComponent:@"Drive/Item"];
            [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; MakeFile(src); [[@"theirs" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:dst atomically:NO];
            gFCWatchedNow = 0; gFCSlow = YES; dispatch_async(MSBDTestFinderFileQueue(), ^{ (void)MSBDTestFinderTransferTracked(src, dst, YES, YES); }); usleep(200000);
            MSBDNativeBeforeRestart(); dispatch_sync(MSBDTestFinderFileQueue(), ^{});
            Check([[NSString stringWithContentsOfFile:dst encoding:NSUTF8StringEncoding error:nil] isEqual:@"theirs"], @"a respring while a copy meets a file that came there meanwhile: that file stays");
            MSBDTestFinderGoesOn(); gFCSlow = NO;
            CFAbsoluteTime t = CFAbsoluteTimeGetCurrent(); MSBDNativeBeforeRestart(); Check(CFAbsoluteTimeGetCurrent() - t < 0.1, @"nothing copied and nothing typed: a respring waits for nothing"); MSBDTestFinderGoesOn();
        }
        // What stands at the place already is somebody's: the copy fails and it stays as it is (a folder made there by hand, or by iCloud, while the job worked)
        gCopyBlocks = 0; gCancelAtUpdate = 0; gFCWatchedNow = 1; gFCSlow = NO;
        for (int mode = 0; mode < 2; mode++) for (int move = 0; move < 2; move++) for (int folder = 0; folder < 2; folder++) {
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"t%d%d%d", mode, move, folder]], *src = [dir stringByAppendingPathComponent:@"src/Item"], *dst = [dir stringByAppendingPathComponent:@"to/Item"];
            for (NSString *p in @[src, dst]) { [fm createDirectoryAtPath:folder ? p : p.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; NSString *f = folder ? [p stringByAppendingPathComponent:@"a.txt"] : p; [(p == dst ? @"theirs" : @"mine") writeToFile:f atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
            if (folder) [@"b" writeToFile:[src stringByAppendingPathComponent:@"b.txt"] atomically:NO encoding:NSUTF8StringEncoding error:nil];
            gCoordinated = mode > 0; NSError *e = MSBDTestFinderTransferTracked(src, dst, !move, YES);
            NSString *kept = [NSString stringWithContentsOfFile:folder ? [dst stringByAppendingPathComponent:@"a.txt"] : dst encoding:NSUTF8StringEncoding error:nil];
            Check(e && [kept isEqualToString:@"theirs"] && Exists(src) && (!folder || [fm contentsOfDirectoryAtPath:dst error:nil].count == 1), [NSString stringWithFormat:@"%s of a %s where one stands already (%s): it fails, and that one is untouched", move ? "move" : "copy", folder ? "folder" : "file", modeName[mode]]);
            [fm removeItemAtPath:dir error:nil];
        }
        // ---- the folder something goes to, or comes from, is swapped for a link in the middle of a copy: nothing lands, and nothing goes, where that leads ----
        for (int own = 0; own < 2; own++) for (int mode = 0; mode < 2; mode++) for (int side = 0; side < 2; side++) for (int stop = 0; stop < 2; stop++) {   // (side 0: where it goes, 1: where it is)
            if (stop && !own) continue;   // (only the stack's x)
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"swap-%d%d%d%d", own, mode, side, stop]], *from = [dir stringByAppendingPathComponent:@"from"], *to = [dir stringByAppendingPathComponent:@"to"], *other = [dir stringByAppendingPathComponent:@"other"];
            for (NSString *p in @[from, other]) { NSString *f = [p stringByAppendingPathComponent:@"Item"]; [fm createDirectoryAtPath:f withIntermediateDirectories:YES attributes:nil error:nil]; if (p == from) for (NSString *n in @[@"a.bin", @"b.bin"]) MakeFile([f stringByAppendingPathComponent:n]); else [@"theirs" writeToFile:[f stringByAppendingPathComponent:@"theirs.txt"] atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
            [fm createDirectoryAtPath:to withIntermediateDirectories:YES attributes:nil error:nil];
            gFCWatchedNow = own; gCoordinated = mode > 0; gCopyBlocks = 0; gUpdates = 0; gCancelAtUpdate = stop ? 6 : 0; __block int n = 0; NSString *moved = side ? from : to;
            gAtCopied = ^{ if (++n == 3) Swap(moved, other); };
            NSError *e = MSBDTestFinderTransferTracked([from stringByAppendingPathComponent:@"Item"], [to stringByAppendingPathComponent:@"Item"], NO, YES); gAtCopied = nil; gCancelAtUpdate = 0;
            NSString *held = [(side ? to : [to stringByAppendingString:@".away"]) stringByAppendingPathComponent:@"Item"], *was = [(side ? [from stringByAppendingString:@".away"] : from) stringByAppendingPathComponent:@"Item"], *what = [NSString stringWithFormat:@"%s folder swapped for a link in the middle of a move (%s, %s%s)", side ? "its own" : "the target", own ? "watched" : "unwatched", modeName[mode], stop ? ", then its x" : ""];
            NSArray *there = [fm contentsOfDirectoryAtPath:[other stringByAppendingPathComponent:@"Item"] error:nil];
            Check(n >= 3 && [there isEqualToArray:@[@"theirs.txt"]] && [fm contentsOfDirectoryAtPath:other error:nil].count == 1, [what stringByAppendingString:@": what the link leads to is as it was"]);
            if (stop) Check(IsCancel(e) && !Exists(held) && [fm contentsOfDirectoryAtPath:was error:nil].count == 2, [what stringByAppendingString:@": no half is left, the source is whole"]);
            else Check(!e && [fm contentsOfDirectoryAtPath:held error:nil].count == 2 && [fm contentsEqualAtPath:[held stringByAppendingPathComponent:@"a.bin"] andPath:[held stringByAppendingPathComponent:@"b.bin"]] && !Exists(was), [what stringByAppendingString:@": it lands in the folder that was chosen"]);
            [fm removeItemAtPath:dir error:nil];
        }
        for (int mode = 0; mode < 2; mode++) for (int side = 0; side < 2; side++) {   // (a plain move, at its only step)
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"plain-%d%d", mode, side]], *from = [dir stringByAppendingPathComponent:@"from"], *to = [dir stringByAppendingPathComponent:@"to"], *other = [dir stringByAppendingPathComponent:@"other"], *f = [from stringByAppendingPathComponent:@"Item"];
            for (NSString *p in @[from, to, other]) [fm createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil];
            [@"mine" writeToFile:f atomically:NO encoding:NSUTF8StringEncoding error:nil]; if (side) [@"theirs" writeToFile:[other stringByAppendingPathComponent:@"Item"] atomically:NO encoding:NSUTF8StringEncoding error:nil];
            gFCWatchedNow = 1; gCoordinated = mode > 0; NSString *moved = side ? from : to; gAtCopied = ^{ Swap(moved, other); };
            NSError *e = MSBDTestFinderTransferTracked(f, [to stringByAppendingPathComponent:@"Item"], NO, NO); gAtCopied = nil;
            NSString *held = [(side ? to : [to stringByAppendingString:@".away"]) stringByAppendingPathComponent:@"Item"];
            Check(!e && [[NSString stringWithContentsOfFile:held encoding:NSUTF8StringEncoding error:nil] isEqual:@"mine"] && [fm contentsOfDirectoryAtPath:other error:nil].count == (NSUInteger)side, [NSString stringWithFormat:@"%s folder swapped for a link right before a move (%s): it lands in the folder that was chosen", side ? "its own" : "the target", modeName[mode]]);
            [fm removeItemAtPath:dir error:nil];
        }
        gCoordinated = NO;
        for (int deep = 60; deep <= 70; deep += 10) {   // (its folders are held open while it is copied: a limit, and it is said)
            NSString *dir = [root stringByAppendingPathComponent:@"deep"], *src = [dir stringByAppendingPathComponent:@"Item"], *dst = [dir stringByAppendingPathComponent:@"to/Item"], *p = src;
            for (int k = 0; k < deep; k++) p = [p stringByAppendingPathComponent:@"d"];
            [fm createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
            gFCWatchedNow = 0; NSError *e = MSBDTestFinderTransferTracked(src, dst, NO, YES); gFCWatchedNow = 1;
            Check(deep < 64 ? !e && Exists(dst) && !Exists(src) : [e.localizedDescription containsString:@"inside one another"] && !Exists(dst) && Exists(p), [NSString stringWithFormat:@"%d folders inside one another, to another disk: %s", deep, deep < 64 ? "moved" : "said, nothing half is left, the source is whole"]);
            [fm removeItemAtPath:dir error:nil];
        }
        {   // (a folder keeps what belongs to it: its times, its permissions, its notes; and one nobody may write into is moved whole)
            NSString *dir = [root stringByAppendingPathComponent:@"meta"], *src = [dir stringByAppendingPathComponent:@"Item"], *dst = [dir stringByAppendingPathComponent:@"to/Item"]; [fm createDirectoryAtPath:src withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
            [@"a" writeToFile:[src stringByAppendingPathComponent:@"a.txt"] atomically:NO encoding:NSUTF8StringEncoding error:nil]; symlink("a.txt", [src stringByAppendingPathComponent:@"alias"].fileSystemRepresentation); setxattr(src.fileSystemRepresentation, "x.note", "1", 1, 0, 0); struct timeval tv[2] = { { 1000000000, 0 }, { 1000000000, 0 } }; utimes(src.fileSystemRepresentation, tv); chmod(src.fileSystemRepresentation, 0555);
            gFCWatchedNow = 0; NSError *e = MSBDTestFinderTransferTracked(src, dst, YES, NO); struct stat st = { 0 }; stat(dst.fileSystemRepresentation, &st); char v[4] = "", l[16] = ""; readlink([dst stringByAppendingPathComponent:@"alias"].fileSystemRepresentation, l, 15);
            Check(!e && (st.st_mode & 0777) == 0555 && st.st_mtimespec.tv_sec == 1000000000 && getxattr(dst.fileSystemRepresentation, "x.note", v, 3, 0, 0) == 1 && !strcmp(l, "a.txt"), @"a copied folder has its times, permissions and notes, and an alias in it stays one");
            for (NSString *p in @[src, dst]) chmod(p.fileSystemRepresentation, 0755);
            [fm removeItemAtPath:dir error:nil]; gFCWatchedNow = 1;
        }
        printf("test-findercancel: %d passed, %d failed\n", gPass, gFail);
        return gFail ? 1 : 0;
    }
}
