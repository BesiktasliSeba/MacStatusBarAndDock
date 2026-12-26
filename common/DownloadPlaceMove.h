// DownloadPlaceMove.h -- Save Downloads To (F64): the move of one finished download, file operations only (Foundation; tested on a Mac with real files by
// tools/test-downloadplace.sh). For the app that moves its own file (appbridge/DownloadPlaceBridge.m), with the app's own rights and nobody else's.
// SpringBoard, which may do more than the app, moves through folders it holds open: DMFinderPlaceDownload in statusbar/MSBDNativeWindowFinder.m.
// The rule behind every line: at each moment there is one whole copy of the download under a name the user can see.
//  - On the same volume it is a rename that never replaces anything (RENAME_EXCL: a file that took the name a moment ago makes it try the next one).
//  - To another volume (a USB drive), or where the file's own folder doesn't allow the rename, it is a copy under a hidden name, written to the disk,
//    its size compared, given its name in the same way, and only then is the one in Downloads deleted.
// File Provider storage (On My iPad, iCloud Drive) goes through NSFileCoordinator: the Files app and Safari's own list then follow the file.
#ifndef MSBD_DOWNLOAD_PLACE_MOVE_H
#define MSBD_DOWNLOAD_PLACE_MOVE_H
#import "DownloadPlace.h"
#include <stdio.h>
#include <fcntl.h>
#include <sys/attr.h>

static inline NSError *MSBDSaveToPosix(int e) { return [NSError errorWithDomain:NSPOSIXErrorDomain code:e userInfo:nil]; }
static inline int MSBDSaveToRenameNew(const char *a, const char *b) {   // 0, or errno; never over an existing item
    if (renamex_np(a, b, RENAME_EXCL) == 0) return 0;
    if (errno != ENOTSUP && errno != EINVAL) return errno;
    struct stat st;   // (a file system that can't promise it, FAT or exFAT: looked at just before)
    if (lstat(b, &st) == 0) return EEXIST;
    return rename(a, b) == 0 ? 0 : errno;
}
// The bytes of a file, or of everything in a folder: compared after a copy.
static inline long long MSBDSaveToBytes(NSString *p) {
    struct stat st;
    if (lstat(p.fileSystemRepresentation, &st) != 0) return -1;
    if (!S_ISDIR(st.st_mode)) return (long long)st.st_size;
    long long sum = 0;
    for (NSString *n in [[NSFileManager defaultManager] enumeratorAtPath:p])
        if (lstat([p stringByAppendingPathComponent:n].fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode)) sum += (long long)st.st_size;
    return sum;
}
// A name that is free in a folder now: "a.zip", "a 2.zip", "a 3.zip" (Finder's way), for the app's side.
static inline NSString *MSBDSaveToFreeName(NSString *dir, NSString *name) {
    NSString *e = name.pathExtension, *b = e.length ? name.stringByDeletingPathExtension : name;
    for (int n = 1; n < 10000; n++) {
        NSString *t = n == 1 ? name : e.length ? [[NSString stringWithFormat:@"%@ %d", b, n] stringByAppendingPathExtension:e] : [NSString stringWithFormat:@"%@ %d", b, n];
        NSString *p = [dir stringByAppendingPathComponent:t];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) != 0) return p;
    }
    return nil;
}
// freeName: a name that is free in a folder now ("a 2.zip", Finder's rule). Returns where the file is, or nil and *err: then it is where it was.
static inline NSString *MSBDSaveToMoveFile(NSString *src, NSString *dir, NSString *name, NSString *ident, BOOL coordinated, NSString *(^freeName)(NSString *dir, NSString *name), NSError **err) {
    struct stat a, b;
    if (lstat(src.fileSystemRepresentation, &a) != 0) { if (err) *err = MSBDSaveToPosix(errno); return nil; }
    if (stat(dir.fileSystemRepresentation, &b) != 0 || !S_ISDIR(b.st_mode)) { if (err) *err = MSBDSaveToPosix(ENOENT); return nil; }
    __block BOOL other = a.st_dev != b.st_dev;
    NSString *want = name.length ? name : src.lastPathComponent;
    NSString *part = [dir stringByAppendingPathComponent:MSBDSaveToPartName(ident)];
    __block NSString *made = nil; __block NSError *e = nil;
    NSFileManager *fm = [NSFileManager defaultManager];
    // One try at one name: 0, EEXIST (taken meanwhile: the next name), or another errno.
    int (^place)(NSString *, NSString *) = ^int (NSString *from, NSString *to) {
        if (!other) {
            int r = MSBDSaveToRenameNew(from.fileSystemRepresentation, to.fileSystemRepresentation);
            if (r != EPERM && r != EACCES && r != EXDEV) return r;
            other = YES;   // (a sandbox may allow both folders and still refuse a rename between them)
        }
        [fm removeItemAtPath:part error:nil];   // (this record's own half file from a try that was cut off)
        NSError *ce = nil;
        if (![fm copyItemAtPath:from toPath:part error:&ce]) { [fm removeItemAtPath:part error:nil]; e = ce ?: MSBDSaveToPosix(EIO); return EIO; }
        int fd = open(part.fileSystemRepresentation, O_RDONLY);
        BOOL onDisk = fd >= 0 && fsync(fd) == 0;
        if (fd >= 0) close(fd);
        if (!onDisk || MSBDSaveToBytes(part) != MSBDSaveToBytes(from)) { [fm removeItemAtPath:part error:nil]; e = MSBDSaveToPosix(EIO); return EIO; }
        int r = MSBDSaveToRenameNew(part.fileSystemRepresentation, to.fileSystemRepresentation);
        if (r) [fm removeItemAtPath:part error:nil];
        return r;
    };
    for (int n = 0; n < 8 && !made && !e; n++) {
        NSString *to = freeName(dir, want);
        if (!to.length) { e = MSBDSaveToPosix(EINVAL); break; }
        __block int r = -1; NSError *ce = nil;
        if (!coordinated) { r = place(src, to); if (!r && other) [fm removeItemAtPath:src error:nil]; }
        else {
            NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
            [fc coordinateWritingItemAtURL:[NSURL fileURLWithPath:src] options:NSFileCoordinatorWritingForMoving writingItemAtURL:[NSURL fileURLWithPath:to] options:0 error:&ce byAccessor:^(NSURL *from, NSURL *dest) {
                r = place(from.path, dest.path);
                if (r) return;
                if (other) [fm removeItemAtPath:from.path error:nil];
                [fc itemAtURL:from didMoveToURL:dest];
            }];
        }
        if (!r) made = to;
        else if (r == -1) e = ce ?: MSBDSaveToPosix(EIO);      // (the coordinator gave no turn)
        else if (r != EEXIST && !e) e = MSBDSaveToPosix(r);
    }
    if (!made && err) *err = e ?: MSBDSaveToPosix(EEXIST);
    return made;
}
#endif
