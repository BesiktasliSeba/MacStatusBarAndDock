// ReynardLinksWatch.h -- hears of a Reynard that was updated, put on again or deleted (1.9.3, brief 452; what is done then: common/ReynardLinks.h).
// Used by the root helper (sshtoggled section 8) while Open Links in Reynard is on, and by the Mac test.
//
// Three folders are watched, by the kernel (no timer, nothing runs at rest): the one all installed apps lie in (a new or deleted app), Reynard's own box
// in it (TrollStore puts the new Reynard.app in the same box) and Reynard.app itself (its Info.plist written anew). Not LaunchServices' notes: 16.7.7
// posts com.apple.LaunchServices.applicationRegistered, 18.5 does not (measured).
#pragma once
#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>

static NSMutableDictionary<NSString *, NSArray *> *gMSBDRLWatches;   // (path -> its source and which folder it was: "device:inode")

// The folders to watch now: `base`, and with a Reynard.app in it that one's box and itself.
__attribute__((unused)) static NSArray<NSString *> *MSBDRLWatchFolders(NSString *base) {
    NSMutableArray *out = [NSMutableArray arrayWithObject:base];
    struct stat st;
    for (NSString *u in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:base error:nil] ?: @[]) {
        NSString *box = [base stringByAppendingPathComponent:u], *app = [box stringByAppendingPathComponent:@"Reynard.app"];
        if (lstat(app.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode)) [out addObjectsFromArray:@[box, app]];
    }
    return out;
}
// Watches exactly `folders` (nil: none any more). A folder that was replaced under the same name is watched anew; one still there keeps its watch. Called
// again after every change, before the files are looked at: what changed in between is seen by that look. How many are watched.
__attribute__((unused)) static NSUInteger MSBDRLWatch(NSArray<NSString *> *folders, dispatch_queue_t queue, void (^changed)(void)) {
    if (!gMSBDRLWatches) gMSBDRLWatches = [NSMutableDictionary dictionary];
    struct stat st;
    for (NSString *p in gMSBDRLWatches.allKeys) {
        NSString *now = lstat(p.fileSystemRepresentation, &st) == 0 ? [NSString stringWithFormat:@"%d:%llu", (int)st.st_dev, (unsigned long long)st.st_ino] : nil;
        if ([folders containsObject:p] && [gMSBDRLWatches[p][1] isEqual:now]) continue;
        dispatch_source_cancel(gMSBDRLWatches[p][0]);
        [gMSBDRLWatches removeObjectForKey:p];
    }
    for (NSString *p in folders) {
        if (gMSBDRLWatches[p]) continue;
        int fd = open(p.fileSystemRepresentation, O_EVTONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        if (fd < 0) continue;
        if (fstat(fd, &st) != 0) { close(fd); continue; }
        dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE, queue);
        if (!s) { close(fd); continue; }
        dispatch_source_set_event_handler(s, changed);
        dispatch_source_set_cancel_handler(s, ^{ close(fd); });
        gMSBDRLWatches[p] = @[s, [NSString stringWithFormat:@"%d:%llu", (int)st.st_dev, (unsigned long long)st.st_ino]];
        dispatch_resume(s);
    }
    return gMSBDRLWatches.count;
}
