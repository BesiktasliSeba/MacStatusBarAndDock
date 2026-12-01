// test-downloadprogress-live.m -- Live Mac integration test of DISPATCH_SOURCE_TYPE_VNODE folder/file watching,
// inode-keyed rename immunity, .crdownload -> final rename, and clonefile(2) + 256 KB chunked copy + mid-flight cancel.
#import <Foundation/Foundation.h>
#include <copyfile.h>
#include <sys/clonefile.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <stdatomic.h>
#include <errno.h>
#include "../common/DownloadProgressRule.h"

static int gPass = 0, gFail = 0;

#define CHECK(cond, msg) do { \
    if (cond) { gPass++; } \
    else { fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, (msg)); gFail++; } \
} while (0)

typedef struct {
    _Atomic int cancelFlag;
    _Atomic int64_t bytesCopied;
    int64_t totalBytes;
    int pauseMsPerChunk;
} TestStreamCopyCtx;

// Same helper algorithm used by Finder.h for cancellable, progress-reporting file transfers:
// tryClone == 1 uses APFS clonefile(2) first; otherwise (or on EXDEV/ENOTSUP) streams 256 KB chunks + COPYFILE_METADATA.
static int streamCopyOneFile(const char *src, const char *dst, int tryClone, TestStreamCopyCtx *ctx) {
    if (ctx && atomic_load(&ctx->cancelFlag)) { errno = ECANCELED; return -1; }
    struct stat st;
    if (lstat(src, &st) != 0) return -1;
    if (tryClone && clonefile(src, dst, 0) == 0) {
        if (ctx) atomic_fetch_add(&ctx->bytesCopied, (int64_t)st.st_size);
        return 0;
    }
    int sfd = open(src, O_RDONLY);
    if (sfd < 0) return -1;
    int dfd = open(dst, O_CREAT | O_EXCL | O_WRONLY, st.st_mode & 0777);
    if (dfd < 0) { close(sfd); return -1; }

    size_t chunkCap = 256 * 1024;
    uint8_t *buf = (uint8_t *)malloc(chunkCap);
    if (!buf) { close(sfd); close(dfd); unlink(dst); errno = ENOMEM; return -1; }

    int err = 0;
    for (;;) {
        if (ctx && atomic_load(&ctx->cancelFlag)) { err = ECANCELED; break; }
        ssize_t nr = read(sfd, buf, chunkCap);
        if (nr < 0) { if (errno == EINTR) continue; err = errno ? errno : EIO; break; }
        if (nr == 0) break;
        ssize_t off = 0;
        while (off < nr) {
            if (ctx && atomic_load(&ctx->cancelFlag)) { err = ECANCELED; break; }
            ssize_t nw = write(dfd, buf + off, (size_t)(nr - off));
            if (nw < 0) { if (errno == EINTR) continue; err = errno ? errno : EIO; break; }
            off += nw;
        }
        if (err) break;
        if (ctx) {
            atomic_fetch_add(&ctx->bytesCopied, (int64_t)nr);
            if (ctx->pauseMsPerChunk > 0) usleep((useconds_t)(ctx->pauseMsPerChunk * 1000));
        }
    }
    if (!err) {
        (void)fcopyfile(sfd, dfd, NULL, COPYFILE_METADATA);
    }
    free(buf);
    close(sfd);
    close(dfd);
    if (err) {
        unlink(dst);
        errno = err;
        return -1;
    }
    return 0;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSString *root = (argc >= 2) ? [NSString stringWithUTF8String:argv[1]] : [NSTemporaryDirectory() stringByAppendingPathComponent:@"f57-live-test"];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm removeItemAtPath:root error:nil];
        NSString *dlDir = [root stringByAppendingPathComponent:@"Downloads"];
        NSString *srcDir = [root stringByAppendingPathComponent:@"Source"];
        [fm createDirectoryAtPath:dlDir withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:srcDir withIntermediateDirectories:YES attributes:nil error:nil];

        // Seed 1 baseline file in Downloads before opening vnode watch
        NSString *baseFile = [dlDir stringByAppendingPathComponent:@"existing.pdf"];
        [@"baseline-content-12345" writeToFile:baseFile atomically:YES encoding:NSUTF8StringEncoding error:nil];
        struct stat baseSt;
        CHECK(lstat(baseFile.fileSystemRepresentation, &baseSt) == 0, "stat baseline file");

        // Open O_EVTONLY vnode watch on Downloads directory
        int dirFd = open(dlDir.fileSystemRepresentation, O_EVTONLY);
        CHECK(dirFd >= 0, "open Downloads with O_EVTONLY");
        __block _Atomic int vnodeEvents = 0;
        __block _Atomic int fdClosed = 0;
        dispatch_queue_t q = dispatch_queue_create("com.besiktasliseba.test.f57vnode", DISPATCH_QUEUE_SERIAL);
        dispatch_source_t vsrc = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)dirFd,
                                                        DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE, q);
        dispatch_source_set_event_handler(vsrc, ^{
            atomic_fetch_add(&vnodeEvents, 1);
        });
        dispatch_source_set_cancel_handler(vsrc, ^{
            close(dirFd);
            atomic_store(&fdClosed, 1);
        });
        dispatch_resume(vsrc);

        // 1. Rename baseline file in place -> inode & st_size match baseline -> MSBDDLVnodeIdle (NO false bounce!)
        NSString *renamedFile = [dlDir stringByAppendingPathComponent:@"existing-renamed.pdf"];
        CHECK([fm moveItemAtPath:baseFile toPath:renamedFile error:nil], "rename baseline file");
        usleep(80 * 1000);
        CHECK(atomic_load(&vnodeEvents) >= 1, "directory vnode woke on rename");
        struct stat renSt;
        CHECK(lstat(renamedFile.fileSystemRepresentation, &renSt) == 0, "stat renamed file");
        CHECK(renSt.st_dev == baseSt.st_dev && renSt.st_ino == baseSt.st_ino, "inode preserved across rename");
        CHECK(MSBDDLVnodeEvaluate(1, baseSt.st_size, 0, 1, 1, renSt.st_size, 0, 1.0, 2.0) == MSBDDLVnodeIdle, "renamed baseline file stays Idle");

        // 2. Simulate browser .crdownload streaming -> rename to final file -> CompletedBounce
        NSString *partPath = [dlDir stringByAppendingPathComponent:@"movie.mp4.crdownload"];
        NSString *finalPath = [dlDir stringByAppendingPathComponent:@"movie.mp4"];
        int pfd = open(partPath.fileSystemRepresentation, O_CREAT | O_WRONLY | O_TRUNC, 0644);
        CHECK(pfd >= 0, "create .crdownload");
        char buf[65536];
        memset(buf, 'A', sizeof(buf));
        CHECK(write(pfd, buf, sizeof(buf)) == (ssize_t)sizeof(buf), "write chunk 1");
        char disp[256]; int isPart = 0;
        CHECK(MSBDDLClassifyFilename("movie.mp4.crdownload", 0, disp, sizeof(disp), &isPart) == 1 && isPart == 1 && strcmp(disp, "movie.mp4") == 0, "classify live .crdownload");
        CHECK(write(pfd, buf, sizeof(buf)) == (ssize_t)sizeof(buf), "write chunk 2");
        close(pfd);
        CHECK(rename(partPath.fileSystemRepresentation, finalPath.fileSystemRepresentation) == 0, "rename .crdownload -> final");
        struct stat finSt;
        int onDiskPart = (lstat(partPath.fileSystemRepresentation, &finSt) == 0);
        int onDiskFinal = (lstat(finalPath.fileSystemRepresentation, &finSt) == 0 && finSt.st_size > 0);
        CHECK(MSBDDLVnodeEvaluate(0, 0, 1, onDiskPart, onDiskFinal, 0, 2, 1.0, 1.2) == MSBDDLVnodeCompletedBounce, "live .crdownload -> final triggers CompletedBounce");

        // 3. Real 4 MB 256 KB-chunked stream copy + mid-flight cancellation + partial cleanup
        NSString *bigSrc = [srcDir stringByAppendingPathComponent:@"large.bin"];
        NSString *bigDst = [dlDir stringByAppendingPathComponent:@"large.bin"];
        int sfd = open(bigSrc.fileSystemRepresentation, O_CREAT | O_WRONLY | O_TRUNC, 0644);
        CHECK(sfd >= 0, "create 4 MB source file");
        for (int i = 0; i < 64; i++) {
            if (write(sfd, buf, sizeof(buf)) != (ssize_t)sizeof(buf)) break;
        }
        close(sfd);

        __block TestStreamCopyCtx ctx;
        atomic_init(&ctx.cancelFlag, 0);
        atomic_init(&ctx.bytesCopied, 0);
        ctx.totalBytes = 4 * 1024 * 1024;
        ctx.pauseMsPerChunk = 12;

        dispatch_semaphore_t copyDone = dispatch_semaphore_create(0);
        __block int copyRc = 0;
        NSString *srcCopy = [bigSrc copy], *dstCopy = [bigDst copy];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            copyRc = streamCopyOneFile(srcCopy.fileSystemRepresentation, dstCopy.fileSystemRepresentation, /*tryClone=*/0, &ctx);
            dispatch_semaphore_signal(copyDone);
        });

        for (int tries = 0; tries < 60 && atomic_load(&ctx.bytesCopied) == 0; tries++) {
            usleep(5 * 1000);
        }
        int64_t seenMid = atomic_load(&ctx.bytesCopied);
        CHECK(seenMid >= 256 * 1024 && seenMid < ctx.totalBytes, "256 KB stream reported mid-flight progress before cancel");
        atomic_store(&ctx.cancelFlag, 1);
        CHECK(dispatch_semaphore_wait(copyDone, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC)) == 0, "cancelled copy terminated promptly");
        CHECK(copyRc != 0, "cancelled copy returned non-zero");
        CHECK(![fm fileExistsAtPath:bigDst], "cancelled copy unlinked partial destination file");

        // 4. Verify instant APFS clonefile(2) + fallback copy succeeds cleanly when uncancelled
        atomic_store(&ctx.cancelFlag, 0);
        atomic_store(&ctx.bytesCopied, 0);
        ctx.pauseMsPerChunk = 0;
        int okRc = streamCopyOneFile(bigSrc.fileSystemRepresentation, bigDst.fileSystemRepresentation, /*tryClone=*/1, &ctx);
        struct stat dstSt;
        CHECK(okRc == 0 && lstat(bigDst.fileSystemRepresentation, &dstSt) == 0 && dstSt.st_size == ctx.totalBytes, "APFS clonefile + stream fallback completed full 4 MB file");
        CHECK(atomic_load(&ctx.bytesCopied) == ctx.totalBytes, "completed copy reported 100% totalBytes");

        // 5. Cancel vnode source and verify cancel handler closes fd cleanly (zero fd leak at rest)
        dispatch_source_cancel(vsrc);
        for (int tries = 0; tries < 40 && !atomic_load(&fdClosed); tries++) usleep(5 * 1000);
        CHECK(atomic_load(&fdClosed) == 1, "vnode cancel handler closed O_EVTONLY fd cleanly");

        [fm removeItemAtPath:root error:nil];
        if (gFail == 0) {
            printf("test-downloadprogress-live: %d/%d checks passed\n", gPass, gPass);
            return 0;
        }
        fprintf(stderr, "test-downloadprogress-live: %d FAILED (%d passed)\n", gFail, gPass);
        return 1;
    }
}
