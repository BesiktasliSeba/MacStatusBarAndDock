// WebAppSizes.h -- Web Apps in iPad Storage (1.9.0.1, brief 306; common/StorageItems.h kMSBDSIWebApp): what each web app and the shared Web
// Engine take on the disk. Run by the root tool (webapps/helper, `msbdwebapp sizes`) when the root helper's Storage measurement asks; read-only.
// Foundation and libc only, so the Mac tests (tools/test-webapptool.sh, tools/test-storageitems.sh) run this very code.
//
//  - A tree's bytes as iPadOS holds them: allocated blocks, a hard link once, never through a symlink (a web app's Frameworks link to the engine
//    is never followed: the engine is measured once, on its own), never across a mount point, a purgeable file not at all (iPadOS keeps it in
//    its own purgeable figure).
//  - Clones (APFS): a bundle counts only its own blocks (ATTR_CMNEXT_PRIVATESIZE): a web app's bundle is a copy of the package's template made
//    by cloning, so most of its blocks are the template's (counted there, with the tweak's files); only what deleting the web app would free is
//    its own (measured 17 Dec: 7.5 of a 20.3 MB bundle). A data tree counts a clone's shared blocks once, with the first copy it meets.
//  - Caps: MSBD_WA_SIZE_MAX_ENTRIES entries / MSBD_WA_SIZE_MAX_SECONDS per tree; over a cap the tree is incomplete and its web app not shown.
//  - Sealed: only byte totals leave this code; no file or folder name.
#pragma once
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <fts.h>
#include <sys/attr.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <string.h>
#include <unistd.h>
#include "StorageItems.h"

#ifndef MSBD_WA_SIZE_MAX_ENTRIES   // (the Mac test sets a tiny one for the incomplete case)
#define MSBD_WA_SIZE_MAX_ENTRIES 400000ULL
#endif
#define MSBD_WA_SIZE_MAX_SECONDS 60.0
enum { kMSBDWATreeBundle = 0, kMSBDWATreeData = 1 };
// The tool's whole run at throttled disk I/O (the root helper's own walk is; a process of its own does not inherit that thread's policy).
int setiopolicy_np(int, int, int);
static inline void MSBDWAThrottle(void) { setiopolicy_np(0 /* IOPOL_TYPE_DISK */, 0 /* IOPOL_SCOPE_PROCESS */, 3 /* IOPOL_THROTTLE */); }
typedef struct { uint64_t bytes, entries, unreadable; int incomplete; } MSBDWASize;

static inline double MSBDWANow(void) { struct timeval tv; gettimeofday(&tv, NULL); return tv.tv_sec + tv.tv_usec / 1e6; }
// One file's APFS facts: private bytes, clone id, extended flags (FSOPT_ATTR_CMN_EXTENDED). NO: not read (not APFS): the allocated bytes stand.
static inline BOOL MSBDWAFileFacts(const char *path, uint64_t *priv, uint64_t *cid, uint64_t *flags) {
    struct attrlist al; memset(&al, 0, sizeof al);
    al.bitmapcount = ATTR_BIT_MAP_COUNT; al.commonattr = ATTR_CMN_RETURNED_ATTRS;
    al.forkattr = ATTR_CMNEXT_PRIVATESIZE | ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS;
    struct __attribute__((packed)) { uint32_t len; attribute_set_t ret; off_t priv; uint64_t cid; uint64_t flags; } b;
    memset(&b, 0, sizeof b);
    if (getattrlist(path, &al, &b, sizeof b, FSOPT_NOFOLLOW | FSOPT_ATTR_CMN_EXTENDED) != 0 || (b.ret.forkattr & al.forkattr) != al.forkattr) return NO;
    *priv = b.priv > 0 ? (uint64_t)b.priv : 0; *cid = b.cid; *flags = b.flags;
    return YES;
}
// The bytes of the tree at root (a folder; absent: 0, complete). kind: kMSBDWATreeBundle (a clone: its own blocks only) or kMSBDWATreeData
// (a clone's shared blocks once, with the first copy). `clones` (data trees): the clone ids met so far, shared by the trees of one web app.
static inline MSBDWASize MSBDWATreeBytes(const char *root, int kind, NSMutableSet<NSNumber *> *clones) {
    MSBDWASize s; memset(&s, 0, sizeof s);
    struct stat rst;
    if (!root || lstat(root, &rst) != 0) return s;
    if (!S_ISDIR(rst.st_mode)) { s.unreadable++; return s; }   // (a link or a file where a folder belongs: nothing of it)
    char *paths[] = { (char *)root, NULL };
    FTS *fts = fts_open(paths, FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR, NULL);
    if (!fts) { s.unreadable++; return s; }
    NSMutableSet<NSNumber *> *links = [NSMutableSet set];
    double t0 = MSBDWANow();
    FTSENT *e;
    while ((e = fts_read(fts))) @autoreleasepool {
        if (e->fts_info == FTS_DP) continue;
        if (++s.entries > MSBD_WA_SIZE_MAX_ENTRIES || ((s.entries & 1023) == 0 && MSBDWANow() - t0 > MSBD_WA_SIZE_MAX_SECONDS)) { s.incomplete = 1; break; }
        if (e->fts_info == FTS_DNR || e->fts_info == FTS_ERR || e->fts_info == FTS_NS) { s.unreadable++; continue; }
        struct stat *st = e->fts_statp;
        if (!st || st->st_dev != rst.st_dev) { if (e->fts_info == FTS_D) fts_set(fts, e, FTS_SKIP); continue; }   // (another volume: not here)
        uint64_t alloc = (uint64_t)st->st_blocks * 512ULL;
        if (e->fts_info == FTS_D) { s.bytes += alloc; continue; }
        if (e->fts_info != FTS_F) { s.bytes += alloc; continue; }   // (a link: its own blocks, never what it points at)
        if (st->st_nlink > 1) {
            NSNumber *k = @(((uint64_t)(uint32_t)st->st_dev << 40) ^ (uint64_t)st->st_ino);
            if ([links containsObject:k]) continue;
            [links addObject:k];
        }
        uint64_t priv = 0, cid = 0, flags = 0;
        if (alloc && MSBDWAFileFacts(e->fts_accpath, &priv, &cid, &flags)) {
            int first = 0;
            if (kind == kMSBDWATreeData && (flags & MSBD_SI_EF_MAY_SHARE) && cid && clones) {
                NSNumber *c = @(cid);
                first = ![clones containsObject:c];
                if (first) [clones addObject:c];
            }
            alloc = MSBDSIFileBytes(alloc, 1, priv, flags, first);
        }
        s.bytes += alloc;
    }
    fts_close(fts);
    return s;
}
// A container's own metadata (656). Root reads it here in a folder that is the app's, so it is read as the tool reads every file of mobile's: the
// container by its name of 36 characters and no link, the file a plain one and no link, never waited for (a FIFO put there held the tool, and with it
// the web apps' lock, for good), at most 1 MB.
static inline NSDictionary *MSBDWAContainerMetadata(NSString *dir, NSString *name) {
    if (name.length != 36 || [name componentsSeparatedByString:@"-"].count != 5) return nil;
    int c = open([dir stringByAppendingPathComponent:name].fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (c < 0) return nil;
    int fd = openat(c, ".com.apple.mobile_container_manager.metadata.plist", O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    close(c);
    if (fd < 0) return nil;
    struct stat st;
    NSMutableData *d = fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size > 0 && st.st_size <= 1 << 20 ? [NSMutableData dataWithLength:(NSUInteger)st.st_size] : nil;
    size_t got = 0;
    for (ssize_t k; got < d.length && (k = read(fd, (char *)d.mutableBytes + got, d.length - got)) > 0; ) got += (size_t)k;
    close(fd);
    id m = d && got == d.length ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:NULL] : nil;
    return [m isKindOfClass:NSDictionary.class] ? m : nil;
}
// The containers (data or plugin: kind "Application" / "PluginKitPlugin" under base, /var/mobile/Containers/Data) of the identifiers asked:
// identifier -> its container folders, from each container's own metadata file (MCMMetadataIdentifier). One look at each container.
static inline NSDictionary<NSString *, NSArray<NSString *> *> *MSBDWAContainers(NSString *base, NSString *kind, NSSet<NSString *> *idents) {
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *out = [NSMutableDictionary dictionary];
    NSString *dir = [base stringByAppendingPathComponent:kind];
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil] ?: @[]) @autoreleasepool {
        NSString *c = [dir stringByAppendingPathComponent:n], *ident = MSBDWAContainerMetadata(dir, n)[@"MCMMetadataIdentifier"];
        if (![ident isKindOfClass:NSString.class] || ![idents containsObject:ident]) continue;
        if (!out[ident]) out[ident] = [NSMutableArray array];
        [out[ident] addObject:c];
    }
    return out;
}
// One web app's figures: its bundle (App Size), its data container(s) + its Helper's plugin container(s) + any plugin container under its own
// id (Documents & Data, as iPadOS 17-18's own sizer counts them: measured 17 Dec, data + Helper = its physical size exactly).
static inline NSDictionary *MSBDWAAppSizes(NSString *appID, NSString *bundlePath, NSDictionary *dataC, NSDictionary *pluginC) {
    MSBDWASize b = MSBDWATreeBytes(bundlePath.fileSystemRepresentation, kMSBDWATreeBundle, nil);
    NSMutableSet *clones = [NSMutableSet set];
    uint64_t data = 0; int inc = b.incomplete, n = 0;
    NSMutableArray *trees = [NSMutableArray array];
    [trees addObjectsFromArray:dataC[appID] ?: @[]];
    [trees addObjectsFromArray:pluginC[[appID stringByAppendingString:@".Helper"]] ?: @[]];
    [trees addObjectsFromArray:pluginC[appID] ?: @[]];
    for (NSString *t in trees) {
        MSBDWASize d = MSBDWATreeBytes(t.fileSystemRepresentation, kMSBDWATreeData, clones);
        data += d.bytes; inc |= d.incomplete; n++;
    }
    return @{ @"id": appID, @"bundle": @(b.bytes), @"data": @(data), @"containers": @(n), @"complete": (!inc && b.entries > 0) ? @YES : @NO };
}
// What the root helper reads back (the tool's output): { v 1, apps [ {id, bundle, data, containers, complete} ], engine, engineComplete,
// record }. Checked as the helper uses it: each app a web app's id once, numbers as numbers; anything else: nil (no web app rows).
static inline NSDictionary *MSBDWASizesFrom(id plist) {
    if (![plist isKindOfClass:NSDictionary.class] || ![plist[@"v"] isEqual:@1] || ![plist[@"apps"] isKindOfClass:NSArray.class]
        || ![plist[@"engine"] isKindOfClass:NSNumber.class] || ![plist[@"engineComplete"] isKindOfClass:NSNumber.class]) return nil;
    NSMutableSet *seen = [NSMutableSet set];
    for (NSDictionary *a in plist[@"apps"]) {
        if (![a isKindOfClass:NSDictionary.class] || ![a[@"id"] isKindOfClass:NSString.class] || [seen containsObject:a[@"id"]]) return nil;
        NSString *i = a[@"id"];
        if (i.length != 29 || ![i hasPrefix:@"local.webapp."]) return nil;
        for (NSUInteger k = 13; k < i.length; k++) { unichar c = [i characterAtIndex:k]; if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return nil; }
        if (![a[@"bundle"] isKindOfClass:NSNumber.class] || ![a[@"data"] isKindOfClass:NSNumber.class] || ![a[@"complete"] isKindOfClass:NSNumber.class]) return nil;
        [seen addObject:i];
    }
    return plist;
}
