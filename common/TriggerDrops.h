// TriggerDrops.h -- the debug triggers' files (debug builds only: statusbar/MSBDDebugTriggers.x MSBDDebugCheckTrigger; tools/test-triggerdrops.sh
// runs this very code on the Mac). Foundation and libc only.
//
//  - /tmp/macstatusbar-trigger holds ONE command. SpringBoard cannot delete root's files in /tmp, so a new command is told by the file's identity:
//    its inode, its modification time to the nanosecond and its size. (Until 289c it was the modification time's whole second: a write within the
//    same second as the one before was never run.)
//  - A second writer replaces the first's command in that file (two lanes on one iPad at once, 15 Dec: 289b's webunload_now writes were lost among
//    another lane's triggers). So every writer may drop a file of its own into /tmp/macstatusbar-trigger.d/: a new name for each command, written
//    as a dot file and renamed in (the folder mode 1777, like /tmp). Each is run once, oldest first, at most `max` a poll; none replaces another.
//  - The first poll takes whatever is there as run (left from before), for the file and the folder alike.
#pragma once
#import <Foundation/Foundation.h>
#include <sys/stat.h>

typedef struct { BOOL exists; unsigned long long ino; long sec, nsec; long long size; } MSBDTriggerFileID;

static inline MSBDTriggerFileID MSBDTriggerFileIDOf(const char *path) {
    struct stat st; MSBDTriggerFileID i = { NO, 0, 0, 0, 0 };
    if (path && stat(path, &st) == 0) {
        i.exists = YES; i.ino = (unsigned long long)st.st_ino; i.size = (long long)st.st_size;
        i.sec = (long)st.st_mtimespec.tv_sec; i.nsec = (long)st.st_mtimespec.tv_nsec;
    }
    return i;
}
static inline BOOL MSBDTriggerFileIDSame(MSBDTriggerFileID a, MSBDTriggerFileID b) {
    return a.exists == b.exists && a.ino == b.ino && a.sec == b.sec && a.nsec == b.nsec && a.size == b.size;
}

// The single file: YES when it holds a command not run yet (*last: its identity at the previous poll, updated).
static inline BOOL MSBDTriggerFileIsNew(const char *path, MSBDTriggerFileID *last, BOOL firstPoll) {
    MSBDTriggerFileID cur = MSBDTriggerFileIDOf(path);
    BOOL fresh = !firstPoll && cur.exists && !MSBDTriggerFileIDSame(cur, *last);
    *last = cur;
    return fresh;
}

// The drop folder: the paths of the files to run now, oldest first (then by name), at most `max`; they are marked run in `run` (file name -> its
// identity then). A dot file is still being written. A file gone is forgotten (its name may come again). The folder's own identity (*dirID) tells
// when a file came or went (a rename into it counts), so a quiet folder costs one stat; with more than `max` waiting it is looked at again next time.
static inline NSArray<NSString *> *MSBDTriggerDropsDue(NSString *dir, NSMutableDictionary<NSString *, NSString *> *run, MSBDTriggerFileID *dirID,
                                                       BOOL firstPoll, NSUInteger max) {
    MSBDTriggerFileID d = MSBDTriggerFileIDOf(dir.fileSystemRepresentation);
    if (!d.exists) { *dirID = d; [run removeAllObjects]; return @[]; }
    if (!firstPoll && MSBDTriggerFileIDSame(d, *dirID)) return @[];
    NSArray<NSString *> *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil] ?: @[];
    NSMutableArray<NSArray *> *fresh = [NSMutableArray array];   // [modification second, its nanoseconds, name, identity]
    NSMutableSet<NSString *> *present = [NSMutableSet set];
    for (NSString *n in names) {
        if ([n hasPrefix:@"."]) continue;
        MSBDTriggerFileID f = MSBDTriggerFileIDOf([dir stringByAppendingPathComponent:n].fileSystemRepresentation);
        if (!f.exists) continue;
        [present addObject:n];
        NSString *ident = [NSString stringWithFormat:@"%llu:%ld.%09ld:%lld", f.ino, f.sec, f.nsec, f.size];
        if ([run[n] isEqualToString:ident]) continue;
        if (firstPoll) { run[n] = ident; continue; }
        [fresh addObject:@[@(f.sec), @(f.nsec), n, ident]];
    }
    for (NSString *n in [run allKeys]) if (![present containsObject:n]) [run removeObjectForKey:n];
    [fresh sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
        NSComparisonResult r = [a[0] compare:b[0]];
        if (r == NSOrderedSame) r = [a[1] compare:b[1]];
        return r != NSOrderedSame ? r : [a[2] compare:b[2]];
    }];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSArray *e in fresh) {
        if (out.count >= max) break;
        run[e[2]] = e[3];
        [out addObject:[dir stringByAppendingPathComponent:e[2]]];
    }
    *dirID = fresh.count > out.count ? (MSBDTriggerFileID){ NO, 0, 0, 0, 0 } : d;
    return out;
}
