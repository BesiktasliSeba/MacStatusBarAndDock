// StorageMeasure.h -- "Show What's in System Data" (1.8.9.8, common/StorageItems.h): the measuring, done by this root helper only when the
// Settings app asks (MSBD_SI_MEASURE: its Storage page starts sizing; always on since 1.8.9.9). One walk per folder on a utility thread with
// throttled disk I/O; the result goes to MSBD_SI_STATE for Settings (macsettings/StorageItems.x), then MSBD_SI_UPDATED is posted. Nothing at
// rest: no timer, no watcher; between two asks the helper waits in dispatch_main as before. Memory: flat, whatever the folders' sizes (one
// open folder and one fixed buffer per level), checked against iPadOS's limit for this daemon as it goes (1.8.9.8 pair 2, "memory" below).
// Sealed by construction: the result holds each row's name (an installed app's name, a folder's ".storagename" line, "macOS"), its kind and
// its byte total. No file or folder name below a row's folder ever leaves the walk, nor reaches the log (kinds and totals only).
#pragma once
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <errno.h>
#include <dlfcn.h>
#include <mach/mach.h>
#include <malloc/malloc.h>
#include <sys/stat.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <limits.h>
#include <time.h>
#include <notify.h>
#include <dirent.h>
#include <sys/attr.h>
#include <sys/mount.h>
#include <sys/resource.h>
#include <sys/time.h>
#include "../../common/StorageItems.h"
#include "../../common/DriveEject.h"     // (MSBDRunHelperTimed: the web app tool's run, 1.9.0.1)
#include "../../common/WebAppSizes.h"    // (MSBDWASizesFrom: the tool's sizes, checked, 1.9.0.1)
#ifndef SI_TEST_ROOT
#define SI_TEST_ROOT ""   // (tools/test-storageitems.sh: every path below under a scratch folder; the helper: the real ones)
#endif

#ifndef IOPOL_TYPE_DISK
#define IOPOL_TYPE_DISK 0
#endif
#ifndef IOPOL_SCOPE_THREAD
#define IOPOL_SCOPE_THREAD 1
#endif
#ifndef IOPOL_THROTTLE
#define IOPOL_THROTTLE 3
#endif
#ifndef IOPOL_DEFAULT
#define IOPOL_DEFAULT 0
#endif
int setiopolicy_np(int, int, int);

static void SILog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void SILog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt); NSString *line = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
    struct stat st;
    if (stat(MSBD_SI_LOG, &st) == 0 && st.st_size > 32 * 1024) rename(MSBD_SI_LOG, MSBD_SI_LOG ".old");
    FILE *f = fopen(MSBD_SI_LOG, "a"); if (!f) return;
    char when[32]; time_t now = time(NULL); struct tm tm; localtime_r(&now, &tm); strftime(when, sizeof when, "%Y-%m-%d %H:%M:%S", &tm);
    fprintf(f, "%s %s\n", when, line.UTF8String); fclose(f);
}
static double SINow(void) { struct timeval tv; gettimeofday(&tv, NULL); return tv.tv_sec + tv.tv_usec / 1e6; }
static BOOL SIEnabled(void) { return MSBD_SI_ON; }   // (always on since 1.8.9.9; the preferences are never read)

// ---- memory: the helper is a launchd daemon without jetsam keys, so iPadOS stops it at its per-process limit (1152 pages = 18 MB on a
// 15.6.1 iPad Pro, measured 9 Dec). The walk below needs the same memory for a folder of a million entries as for one of ten: one open folder and one
// fixed buffer per level. On top of that the helper reads its own footprint as it goes and stops early (incomplete: Apple's page) well
// before the limit, and the log gets the peak (numbers only).
#ifndef MSBD_SI_MEM_GUARD   // (bytes; 0, the helper: from the limit iPadOS gives this process. The Mac test sets its own: a tiny one for the stop path)
#define MSBD_SI_MEM_GUARD 0
#endif
#define MSBD_SI_MEM_FALLBACK (12ULL << 20)   // (the guard when the limit cannot be read: two thirds of the 18 MB a 15.6.1 iPad Pro gives)
#define MSBD_SI_MEM_MARGIN   (4ULL << 20)    // (with a known limit: the guard stays this far, and at least a quarter of it, below it)
static uint64_t SIFootprint(void) {
    task_vm_info_data_t vi; mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    return task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vi, &n) == KERN_SUCCESS ? (uint64_t)vi.phys_footprint : 0;
}
// The memory limit iPadOS gives this process (bytes; 0: not known), through memorystatus_control's GET_MEMLIMIT_PROPERTIES (8): MB values.
static uint64_t SIMemLimit(void) {
    struct { int32_t active; uint32_t activeAttr; int32_t inactive; uint32_t inactiveAttr; } p;
    memset(&p, 0, sizeof p);
    int (*mc)(uint32_t, int32_t, uint32_t, void *, size_t) = (int (*)(uint32_t, int32_t, uint32_t, void *, size_t))dlsym(RTLD_DEFAULT, "memorystatus_control");
    if (!mc || mc(8, getpid(), 0, &p, sizeof p) != 0) return 0;
    int32_t mb = p.active > 0 ? p.active : 0;
    if (p.inactive > 0 && (mb == 0 || p.inactive < mb)) mb = p.inactive;
    return (uint64_t)mb << 20;
}
static uint64_t SIMemGuard(uint64_t limit) {
    if (!limit) return MSBD_SI_MEM_FALLBACK;
    uint64_t m = limit / 4 > MSBD_SI_MEM_MARGIN ? limit / 4 : MSBD_SI_MEM_MARGIN;
    return limit > m ? limit - m : 0;
}

enum { kSIStopNone = 0, kSIStopEntries, kSIStopTime, kSIStopMemory, kSIStopDepth, kSIStopLayout };
typedef struct { uint64_t entries, unreadable, guard, limit, start, peak, perFile; double t0; int incomplete; } SIStats;
static const char *SIStopName(int why) {
    switch (why) { case kSIStopEntries: return "entries"; case kSIStopTime: return "time"; case kSIStopMemory: return "memory"; case kSIStopDepth: return "depth";
                   case kSIStopLayout: return "layout"; }
    return "";
}
// Reads the footprint, keeps the peak; 0 when the guard is passed (the measurement stops: incomplete, memory).
static int SIMemOK(SIStats *ws, uint64_t more) {
    uint64_t f = SIFootprint();
    if (f > ws->peak) ws->peak = f;
    if (f && f + more > ws->guard) { ws->incomplete = kSIStopMemory; return 0; }
    return 1;
}
static void SIMemPeak(SIStats *ws) { uint64_t f = SIFootprint(); if (f > ws->peak) ws->peak = f; }

// ---- the sets: hard links (dev, ino) and clone ids, open addressing, 8 bytes a slot (a 64-bit mix of the pair; 0 is the empty slot);
// one measurement's life. Each growth is checked against the memory guard first.
static uint64_t *gSISet; static size_t gSICap, gSIUsed;
static uint64_t SIMix(uint64_t d, uint64_t i) {
    uint64_t k = i * 0x9E3779B97F4A7C15ULL ^ (d + 0x632BE59BD9B4E019ULL) * 0xC2B2AE3D27D4EB4FULL;
    k ^= k >> 31;
    return k ? k : 1;
}
static int SISeen(uint64_t d, uint64_t i, SIStats *ws) {   // (1: seen before; 0: first time, now noted; -1: no room (the guard): stop)
    if (!i) return 0;
    if (gSIUsed * 2 >= gSICap) {
        size_t nc = gSICap ? gSICap * 2 : 4096;
        if (!SIMemOK(ws, nc * sizeof(uint64_t))) return -1;
        uint64_t *ns = calloc(nc, sizeof(uint64_t));
        if (!ns) { ws->incomplete = kSIStopMemory; return -1; }
        for (size_t k = 0; k < gSICap; k++) if (gSISet[k]) {
            size_t h = gSISet[k] & (nc - 1);
            while (ns[h]) h = (h + 1) & (nc - 1);
            ns[h] = gSISet[k];
        }
        free(gSISet); gSISet = ns; gSICap = nc;
    }
    uint64_t key = SIMix(d, i);
    size_t h = key & (gSICap - 1);
    while (gSISet[h]) { if (gSISet[h] == key) return 1; h = (h + 1) & (gSICap - 1); }
    gSISet[h] = key; gSIUsed++;
    return 0;
}
static void SISetFree(void) { free(gSISet); gSISet = NULL; gSICap = gSIUsed = 0; }

// APFS's private size, clone id and extended flags of one file (FSOPT_ATTR_CMN_EXTENDED: the fork attributes as ATTR_CMNEXT_*), for a file
// whose folder's bulk read did not give them. -1: not read.
typedef struct __attribute__((packed)) { uint32_t len; attribute_set_t ret; off_t priv; uint64_t cloneid; uint64_t flags; } SIXBuf;
static int SIXAttrsAt(int dfd, const char *name, uint64_t *priv, uint64_t *cid, uint64_t *flags) {
    struct attrlist al; memset(&al, 0, sizeof al);
    al.bitmapcount = ATTR_BIT_MAP_COUNT; al.commonattr = ATTR_CMN_RETURNED_ATTRS;
    al.forkattr = ATTR_CMNEXT_PRIVATESIZE | ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS;
    SIXBuf b; memset(&b, 0, sizeof b);
    if (getattrlistat(dfd, name, &al, &b, sizeof b, FSOPT_NOFOLLOW | FSOPT_ATTR_CMN_EXTENDED) != 0) return -1;
    if ((b.ret.forkattr & al.forkattr) != al.forkattr) return -1;   // (not APFS, or an attribute not given: the allocated bytes stand)
    *priv = b.priv > 0 ? (uint64_t)b.priv : 0; *cid = b.cloneid; *flags = b.flags;
    return 0;
}

// ---- one walk ----------------------------------------------------------------------------------------------------------------------------------
typedef struct { char path[PATH_MAX]; size_t len; int row; } SIBucket;   // (a folder whose entries go to row; the longest one wins)
enum { kSIRowSkip = -2 };   // (1.9.0.1: a bucket whose folder the walk leaves out: a web app's bundle or the Web Engine, measured by the web app tool)
static int SIBucketFor(const char *p, const SIBucket *b, int nb) {
    int best = -1; size_t bl = 0;
    for (int i = 0; i < nb; i++) if (b[i].len >= bl && MSBDSIUnder(p, b[i].path, b[i].len)) { best = i; bl = b[i].len; }
    return best;
}
#ifndef SI_MAX_DEPTH   // (folders deeper than this below a walk's root: incomplete. The test sets a small one)
#define SI_MAX_DEPTH 96
#endif
#define SI_BULK_BUF 16384   // (one getattrlistbulk buffer per level: about a hundred entries a call, whatever the folder's size)
typedef struct { int fd, row, left; size_t plen; char *buf, *cur; } SILevel;
enum { kSIVNon = 0, kSIVReg = 1, kSIVDir = 2 };   // (ATTR_CMN_OBJTYPE values: enum vtype of <sys/vnode.h>, a header the iOS SDK does not ship)
// The attributes one bulk read asks for. Each entry holds only the ones in its own returned set (ATTR_CMN_RETURNED_ATTRS, always first), in
// the order common, folder, file, then the extended common ones; folder attributes come only with a folder, file ones only with the rest.
// ext: APFS's clone id and extended flags too (FSOPT_ATTR_CMN_EXTENDED: ATTR_CMNEXT_* in forkattr). A clone's private size is not asked
// here: only a second copy of a clone needs it (one read for that file alone), and the file system may have to look at every extent for it.
static void SIBulkList(struct attrlist *al, int ext) {
    memset(al, 0, sizeof *al);
    al->bitmapcount = ATTR_BIT_MAP_COUNT;
    al->commonattr = ATTR_CMN_RETURNED_ATTRS | ATTR_CMN_NAME | ATTR_CMN_DEVID | ATTR_CMN_OBJTYPE | ATTR_CMN_FILEID | ATTR_CMN_ERROR;
    al->dirattr = ATTR_DIR_MOUNTSTATUS | ATTR_DIR_ALLOCSIZE;
    al->fileattr = ATTR_FILE_LINKCOUNT | ATTR_FILE_ALLOCSIZE;
    al->forkattr = ext ? ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS : 0;
}
typedef struct { const char *name; uint32_t err, type, mnt, links; int32_t dev; uint64_t fileid, alloc, priv, cid, flags; int hasExt, hasPriv; } SIEntry;
// One entry of a bulk read (e at most end): its length, 0 when it is not a whole entry as asked (the walk then stops: incomplete, "layout").
// An entry the file system could not read comes as its returned set (ATTR_CMN_ERROR in it), its error, then its name: o->err is set and
// nothing else is read (the walk skips that entry alone).
static int SIParse(const char *e, const char *end, SIEntry *o) {
    memset(o, 0, sizeof *o);
    o->type = kSIVNon; o->links = 1;
    uint32_t len; if (end - e < 4) return 0;
    memcpy(&len, e, 4); if (len < 4 || (long)len > end - e) return 0;
    const char *p = e + 4, *lim = e + len;
    #define SI_TAKE(dst, n) do { if (lim - p < (long)(n)) return 0; memcpy((dst), p, (n)); p += (n); } while (0)
    attribute_set_t ret; SI_TAKE(&ret, sizeof ret);
    if (ret.commonattr & ATTR_CMN_ERROR) { SI_TAKE(&o->err, 4); if (!o->err) o->err = EIO; return (int)len; }   // (right after the set, before the name)
    if (!(ret.commonattr & ATTR_CMN_NAME)) return 0;
    attrreference_t nm; const char *nmAt = p; SI_TAKE(&nm, sizeof nm);
    if (nm.attr_dataoffset < 0 || nm.attr_length < 2 || nmAt + nm.attr_dataoffset + nm.attr_length > lim || nmAt[nm.attr_dataoffset + nm.attr_length - 1]) return 0;
    o->name = nmAt + nm.attr_dataoffset;
    if (ret.commonattr & ATTR_CMN_DEVID) SI_TAKE(&o->dev, 4);
    if (ret.commonattr & ATTR_CMN_OBJTYPE) SI_TAKE(&o->type, 4);
    if (ret.commonattr & ATTR_CMN_FILEID) SI_TAKE(&o->fileid, 8);
    off_t v;
    if (ret.dirattr & ATTR_DIR_MOUNTSTATUS) SI_TAKE(&o->mnt, 4);
    if (ret.dirattr & ATTR_DIR_ALLOCSIZE) { SI_TAKE(&v, 8); if (v > 0) o->alloc = (uint64_t)v; }
    if (ret.fileattr & ATTR_FILE_LINKCOUNT) SI_TAKE(&o->links, 4);
    if (ret.fileattr & ATTR_FILE_ALLOCSIZE) { SI_TAKE(&v, 8); if (v > 0) o->alloc = (uint64_t)v; }
    if (ret.forkattr & ATTR_CMNEXT_PRIVATESIZE) { SI_TAKE(&v, 8); o->priv = v > 0 ? (uint64_t)v : 0; o->hasPriv = 1; }
    if (ret.forkattr & ATTR_CMNEXT_CLONEID) SI_TAKE(&o->cid, 8);
    if (ret.forkattr & ATTR_CMNEXT_EXT_FLAGS) SI_TAKE(&o->flags, 8);
    uint32_t want = ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS;
    o->hasExt = (ret.forkattr & want) == want;
    if (!(ret.commonattr & ATTR_CMN_OBJTYPE)) return 0;   // (without the type an entry cannot be placed)
    #undef SI_TAKE
    return (int)len;
}
// Walks root (never through a symlink: links are entries, folders are opened with O_NOFOLLOW; never across a mount point: a folder that is
// one, or whose device is not root's, is not counted or entered) and adds each entry's bytes to its bucket's row, or to defRow (-1: not
// counted). One folder open per level, read in fixed-size bulk reads: the memory does not grow with a folder's size. Stops at the caps
// (entries, seconds, the memory guard, SI_MAX_DEPTH levels): incomplete.
static void SIWalk(const char *root, const SIBucket *b, int nb, int defRow, uint64_t *rowBytes, SIStats *ws) {
    if (ws->incomplete) return;
    static int extOK = 1;   // (cleared for good when the file system refuses the clone facts in a bulk read: they are read per large file)
    int rfd = open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    struct stat rst;
    if (rfd < 0 || fstat(rfd, &rst) != 0) { if (rfd >= 0) close(rfd); ws->unreadable++; return; }
    SILevel *lv = calloc(SI_MAX_DEPTH + 1, sizeof(SILevel));
    char *path = malloc(PATH_MAX);
    if (!lv || !path) { free(lv); free(path); close(rfd); ws->incomplete = kSIStopMemory; return; }
    size_t rl = strlcpy(path, root, PATH_MAX);
    int k0 = SIBucketFor(path, b, nb), rootRow = k0 >= 0 ? b[k0].row : defRow;
    ws->entries++;
    if (rootRow >= 0) rowBytes[rootRow] += (uint64_t)rst.st_blocks * 512ULL;
    int depth = 0;
    lv[0].fd = rfd; lv[0].row = rootRow; lv[0].plen = rl;
    struct attrlist al;
    while (depth >= 0 && !ws->incomplete) {
        SILevel *L = &lv[depth];
        if (L->left <= 0) {
            if (!L->buf && !(L->buf = malloc(SI_BULK_BUF))) { ws->incomplete = kSIStopMemory; break; }
            int n = -1;
            if (extOK) {
                SIBulkList(&al, 1);
                n = getattrlistbulk(L->fd, &al, L->buf, SI_BULK_BUF, FSOPT_ATTR_CMN_EXTENDED);
                if (n < 0 && errno == EINVAL) extOK = 0;
            }
            if (!extOK) { SIBulkList(&al, 0); n = getattrlistbulk(L->fd, &al, L->buf, SI_BULK_BUF, 0); }
            if (n <= 0) {   // (the folder is done -- or unreadable from here on: what was read stays counted)
                if (n < 0) ws->unreadable++;
                close(L->fd); L->fd = -1; L->left = 0;
                if (depth > 0) path[lv[depth - 1].plen] = 0;
                depth--;
                continue;
            }
            L->left = n; L->cur = L->buf;
            if ((SINow() - ws->t0) > MSBD_SI_MAX_SECONDS) { ws->incomplete = kSIStopTime; break; }
        }
        SIEntry e;
        int used = SIParse(L->cur, L->buf + SI_BULK_BUF, &e);
        if (!used) { ws->incomplete = kSIStopLayout; break; }   // (not as asked: no number after it could be trusted, so Apple's page)
        L->cur += used; L->left--;
        if (++ws->entries > MSBD_SI_MAX_ENTRIES) { ws->incomplete = kSIStopEntries; break; }
        if ((ws->entries & 1023) == 0 && !SIMemOK(ws, 0)) break;
        if (e.err) { ws->unreadable++; continue; }
        if (e.type == kSIVDir) {
            if (e.mnt & DIR_MNTSTATUS_MNTPOINT) continue;   // (another volume mounted here: counted where it is, if at all)
            size_t nl = strlen(e.name);
            if (L->plen + 1 + nl >= PATH_MAX) { ws->unreadable++; continue; }
            path[L->plen] = '/'; memcpy(path + L->plen + 1, e.name, nl + 1);
            int k = SIBucketFor(path, b, nb), row = k >= 0 ? b[k].row : L->row;
            if (row == kSIRowSkip) { path[L->plen] = 0; continue; }   // (1.9.0.1: a folder measured by the web app tool, its bytes its own row's)
            if (depth + 1 > SI_MAX_DEPTH) { ws->incomplete = kSIStopDepth; break; }
            int cfd = openat(L->fd, e.name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
            struct stat cst;
            if (cfd < 0 || fstat(cfd, &cst) != 0 || cst.st_dev != rst.st_dev) {   // (unreadable, or a mount point the attribute did not flag)
                if (cfd >= 0) close(cfd);
                if (cfd < 0) ws->unreadable++;
                path[L->plen] = 0;
                continue;
            }
            if (row >= 0) rowBytes[row] += e.alloc;
            SILevel *C = &lv[++depth];
            C->fd = cfd; C->row = row; C->left = 0; C->plen = L->plen + 1 + nl;
            continue;
        }
        uint64_t bytes = e.alloc;
        if (e.type == kSIVReg && e.links > 1) {   // (a hard link: once)
            int seen = SISeen((uint64_t)(uint32_t)e.dev, e.fileid, ws);
            if (seen < 0) break;
            if (seen) continue;
        }
        if (e.type == kSIVReg && bytes >= MSBD_SI_MIN_CLONECHECK) {
            uint64_t priv = e.priv, cid = e.cid, fl = e.flags;
            int have = e.hasExt, havePriv = e.hasPriv;
            if (!have) { ws->perFile++; have = havePriv = SIXAttrsAt(L->fd, e.name, &priv, &cid, &fl) == 0; }
            if (have) {
                int first = 1;
                if ((fl & MSBD_SI_EF_MAY_SHARE) && cid) { int s = SISeen(~0ULL, cid, ws); if (s < 0) break; first = !s; }
                if (!first && !havePriv && !(fl & MSBD_SI_EF_PURGEABLE)) {   // (a second copy of a clone: its own blocks only, read for it alone)
                    uint64_t c2 = 0, f2 = 0; ws->perFile++;
                    if (SIXAttrsAt(L->fd, e.name, &priv, &c2, &f2) != 0) priv = bytes;   // (not read: all of it, as before the clone check)
                }
                bytes = MSBDSIFileBytes(bytes, 1, priv, fl, first);
            }
        }
        if (L->row >= 0) rowBytes[L->row] += bytes;
    }
    for (int i = 0; i <= SI_MAX_DEPTH; i++) { if (i <= depth && lv[i].fd >= 0) close(lv[i].fd); free(lv[i].buf); }
    free(lv); free(path);
}

// ---- what there is to measure --------------------------------------------------------------------------------------------------------------------
// The installed apps that are not Apple's (those installed by the jailbreak, and App Store / TrollStore apps): bundle id, the name shown, and
// the names a folder of theirs may carry (display name, bundle name, executable, the bundle id's last part). Read from their Info.plist only.
static NSArray<NSDictionary *> *SIApps(void) {
    NSMutableArray<NSDictionary *> *apps = [NSMutableArray array];
    NSFileManager *fm = [NSFileManager defaultManager];
    void (^add)(NSString *) = ^(NSString *app) { @autoreleasepool {   // (each Info.plist let go at once: the helper's memory stays flat)
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
        if (![info isKindOfClass:NSDictionary.class]) return;
        NSString *bid = info[@"CFBundleIdentifier"];
        if (![bid isKindOfClass:NSString.class] || !bid.length || [bid hasPrefix:@"com.apple."] || MSBDSIIsOurs(bid.UTF8String)) return;
        NSMutableArray<NSString *> *keys = [NSMutableArray array];
        for (NSString *k in @[ @"CFBundleDisplayName", @"CFBundleName", @"CFBundleExecutable" ]) {
            NSString *v = info[k];
            if ([v isKindOfClass:NSString.class] && v.length) [keys addObject:v];
        }
        NSString *name = keys.firstObject ?: bid;
        const char *tail = MSBDSIIdTail(bid.UTF8String);
        if (tail && *tail) [keys addObject:@(tail)];
        [apps addObject:@{ @"bid": bid, @"name": name, @"keys": [keys copy] }];
    } };
    for (NSString *n in [fm contentsOfDirectoryAtPath:@SI_TEST_ROOT "/var/jb/Applications" error:nil])
        if ([n hasSuffix:@".app"]) add([@SI_TEST_ROOT "/var/jb/Applications" stringByAppendingPathComponent:n]);
    NSString *cont = @SI_TEST_ROOT "/private/var/containers/Bundle/Application";
    for (NSString *u in [fm contentsOfDirectoryAtPath:cont error:nil]) @autoreleasepool {
        NSString *dir = [cont stringByAppendingPathComponent:u];
        for (NSString *n in [fm contentsOfDirectoryAtPath:dir error:nil]) if ([n hasSuffix:@".app"]) add([dir stringByAppendingPathComponent:n]);
    }
    [apps sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"bid"] compare:b[@"bid"]]; }];
    return apps;
}
static NSDictionary *SIAppForFolder(NSString *folder, NSArray<NSDictionary *> *apps) {
    for (NSDictionary *a in apps) for (NSString *k in a[@"keys"]) if (MSBDSINameMatches(folder.UTF8String, k.UTF8String)) return a;
    return nil;
}
// A folder's ".storagename" (its owner's name for it): the first line, printable, at most 40 characters; nil when there is none.
static NSString *SIMarkerName(const char *dir) {
    char p[PATH_MAX]; struct stat st;
    if (snprintf(p, sizeof p, "%s/%s", dir, MSBD_SI_MARKER) >= (int)sizeof p) return nil;
    if (lstat(p, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > 4096) return nil;
    NSString *s = [NSString stringWithContentsOfFile:@(p) encoding:NSUTF8StringEncoding error:nil];
    NSString *line = [[s componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet].firstObject
                         stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (!line.length) return nil;
    NSMutableString *clean = [NSMutableString string];
    [line enumerateSubstringsInRange:NSMakeRange(0, line.length) options:NSStringEnumerationByComposedCharacterSequences
                          usingBlock:^(NSString *c, NSRange r, NSRange er, BOOL *stop) {
        if ([c rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound) [clean appendString:c];
        if (clean.length >= 40) *stop = YES;
    }];
    return clean.length ? clean : nil;
}
// The jailbreak's name for the Jailbreak row's line: from its marker file in its folder, when it is one we know.
static NSString *SIJailbreakName(const char *jb) {
    static const struct { const char *file, *name; } k[] = {
        { ".installed_dopamine", "Dopamine" }, { ".installed_palera1n", "palera1n" }, { ".palecursus_strapped", "palera1n" } };
    char p[PATH_MAX];
    for (size_t i = 0; i < sizeof k / sizeof k[0]; i++) {
        snprintf(p, sizeof p, "%s/%s", jb, k[i].file);
        if (access(p, F_OK) == 0) return @(k[i].name);
    }
    return nil;
}
static BOOL SIIsDir(const char *p, struct stat *out) {
    struct stat st; if (lstat(p, &st) != 0 || !S_ISDIR(st.st_mode)) return NO;
    if (out) *out = st;
    return YES;
}

// ---- the measurement ---------------------------------------------------------------------------------------------------------------------------
#define SI_MAX_ROWS 160      // (1.9.0.1: up to 64 web apps and the Web Engine besides the rows of 1.8.9.8)
#define SI_MAX_BUCKETS 192
static NSString *SIRowID(NSString *tail) { return [@MSBD_SI_ID_PREFIX stringByAppendingString:tail]; }
// A row id's part from a name: its letters and digits, lower case ("Lab Tools" -> "labtools"); a name without any: "n" and a number from it.
static NSString *SIIDPart(NSString *name) {
    char n[128];
    if (MSBDSINorm(name.UTF8String, n, sizeof n) > 0) return @(n);
    return [NSString stringWithFormat:@"n%lu", (unsigned long)name.hash];
}
// ---- (1.9.0.1, brief 306) the web apps: their sizes from the web app tool (`msbdwebapp sizes`, common/WebAppSizes.h), which has the rights to read
// their data containers; this helper has not. The tool must be root's and writable by root alone; it is waited for MSBD_SI_WEBAPP_TOOL_SECONDS
// at most (then stopped). Anything else -- no tool, busy (an add or a delete working), late, a signal, an answer not as the tool writes it --
// gives nil: no web app rows, their folders counted in the Jailbreak row as in 1.9.0.
#ifndef SI_WEBAPP_TOOL_UID   // (the Mac test's stand-in tool is the tester's)
#define SI_WEBAPP_TOOL_UID 0
#endif
static NSDictionary *SIWebAppSizes(const char *jb, BOOL *busyOut) {
    if (busyOut) *busyOut = NO;
    if (!MSBD_SI_WEBAPPS) return nil;
    char tool[PATH_MAX]; struct stat st;
    if (snprintf(tool, sizeof tool, "%s/usr/libexec/msbdwebapp", jb) >= (int)sizeof tool) return nil;
    if (lstat(tool, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != SI_WEBAPP_TOOL_UID || (st.st_mode & (S_IWGRP | S_IWOTH))) return nil;
    char *const argv[] = { "msbdwebapp", "sizes", NULL };
    NSData *out = nil; int status = -1; BOOL late = NO;
    int rc = MSBDRunHelperTimed(tool, argv, MSBD_SI_WEBAPP_TOOL_SECONDS, &out, &status, &late);
    if (rc != 0 || late || !WIFEXITED(status) || WEXITSTATUS(status) != 0 || out.length == 0 || out.length >= 8192) {   // (8192: what the runner keeps)
        if (busyOut && rc == 0 && !late && WIFEXITED(status) && WEXITSTATUS(status) == 75) *busyOut = YES;
        SILog(@"web apps: no sizes (start %d, late %d, status 0x%x, %lu bytes)", rc, late, status, (unsigned long)out.length);
        return nil;
    }
    id pl = [NSPropertyListSerialization propertyListWithData:out options:NSPropertyListImmutable format:NULL error:NULL];
    NSDictionary *d = MSBDWASizesFrom(pl);
    if (!d) SILog(@"web apps: the tool's answer is not as it writes it");
    return d;
}
static NSDictionary *SIAppWithID(NSString *bid, NSArray<NSDictionary *> *apps) {
    for (NSDictionary *a in apps) if ([a[@"bid"] isEqualToString:bid]) return a;
    return nil;
}
// (375) The web-apps record now (what the result is made against; common/StorageItems.h MSBDSIRecordStamp).
static MSBDSIRecordStamp SIWebAppsRecordStamp(void) { return MSBDSIRecordStampOfPath(SI_TEST_ROOT MSBD_SI_WEBAPPS_RECORD); }
static void SIMeasureOnce(void) {
    double t0 = SINow();
    MSBDSIRecordStamp rec = SIWebAppsRecordStamp();   // (375: the record the rows are made against, before the tool reads it)
    SIStats ws; memset(&ws, 0, sizeof ws);
    ws.t0 = t0; ws.limit = SIMemLimit(); ws.guard = MSBD_SI_MEM_GUARD ? MSBD_SI_MEM_GUARD : SIMemGuard(ws.limit); ws.start = ws.peak = SIFootprint();
    NSMutableArray<NSMutableDictionary *> *rows = [NSMutableArray array];
    uint64_t bytes[SI_MAX_ROWS] = { 0 }, pre[SI_MAX_ROWS] = { 0 }, waFixed[SI_MAX_ROWS] = { 0 }, waData[SI_MAX_ROWS] = { 0 };
    int inJB[SI_MAX_ROWS] = { 0 }, *inJBp = inJB;   // (a block cannot take an array: the pointer)
    NSMutableDictionary<NSString *, NSNumber *> *rowOfID = [NSMutableDictionary dictionary];
    int (^row)(NSString *, int, NSString *, NSString *, NSString *, int) = ^int(NSString *rid, int kind, NSString *name, NSString *info, NSString *app, int jb) {
        NSNumber *have = rowOfID[rid];
        if (have) return have.intValue;
        if (rows.count >= SI_MAX_ROWS) return -1;
        int i = (int)rows.count;
        [rows addObject:[@{ @"id": rid, @"kind": @(kind), @"name": name, @"info": info ?: @"", @"app": app ?: @"" } mutableCopy]];
        inJBp[i] = jb; rowOfID[rid] = @(i);
        return i;
    };
    NSArray<NSDictionary *> *apps = SIApps();
    SIMemOK(&ws, 0);
    SIBucket *b = calloc(SI_MAX_BUCKETS, sizeof(SIBucket)); __block int nb = 0;
    if (!b) return;
    BOOL (^bucket)(const char *, int) = ^BOOL(const char *path, int r) {
        if (r < 0 || nb >= SI_MAX_BUCKETS || strlen(path) >= PATH_MAX) return NO;
        strcpy(b[nb].path, path); b[nb].len = strlen(path); b[nb].row = r; nb++;
        return YES;
    };
    BOOL (^skip)(const char *) = ^BOOL(const char *path) {   // (1.9.0.1: a folder the jailbreak's walk leaves out)
        if (nb >= SI_MAX_BUCKETS || strlen(path) >= PATH_MAX) return NO;
        strcpy(b[nb].path, path); b[nb].len = strlen(path); b[nb].row = kSIRowSkip; nb++;
        return YES;
    };
    int nWA = 0;
    BOOL waBusy = NO;

    // 1. the jailbreak's folder (rootless: /var/jb, resolved; none: no jailbreak rows), one walk with every row inside it as a bucket
    char jb[PATH_MAX]; struct stat jst;
    BOOL haveJB = realpath(SI_TEST_ROOT "/var/jb", jb) && SIIsDir(jb, &jst) && strcmp(jb, "/") != 0;
    // (1.8.9.9) the jailbreak's folder on the Preboot volume (Dopamine's is): each row says how many of its bytes lie there ("preboot": the jailbreak
    // walk's share; Package Downloads also has caches in mobile's folder, on the data volume), as iPadOS 16 and later count that volume as iPadOS,
    // not System Data (common/StorageItems.h MSBDSIPrebootInOS). The jailbreak's walk never leaves its volume.
    struct stat pst;
    BOOL jbOnPreboot = haveJB && stat(SI_TEST_ROOT "/private/preboot", &pst) == 0 && pst.st_dev == jst.st_dev;
    int jbRow = -1;
    if (haveJB) {
        NSString *jn = SIJailbreakName(jb);
        jbRow = row(SIRowID(@"jailbreak"), kMSBDSIJailbreak, @"Jailbreak",
                    jn ? [NSString stringWithFormat:@"Files of %@ and its command-line tools", jn] : @"Files of the jailbreak and its command-line tools", nil, 1);
        char p[PATH_MAX];
        int tw = row(SIRowID(@"tweaks"), kMSBDSITweaks, @"Tweaks", @"Tweaks with their settings and resources", nil, 1);
        for (int i = 0; kMSBDSITweakDirs[i]; i++) {   // ("/var/jb/..." -> the resolved folder; a link is never followed)
            snprintf(p, sizeof p, "%s%s", jb, kMSBDSITweakDirs[i] + 7);
            if (SIIsDir(p, NULL)) bucket(p, tw);
        }
        int pk = row(SIRowID(@"packages"), kMSBDSIPackages, @"Package Downloads", @"Downloaded packages and repo lists. Your package manager can clear them.", nil, 1);
        for (int i = 0; kMSBDSIPackageDirs[i]; i++) if (strncmp(kMSBDSIPackageDirs[i], "/var/jb/", 8) == 0) {
            snprintf(p, sizeof p, "%s%s", jb, kMSBDSIPackageDirs[i] + 7);
            if (SIIsDir(p, NULL)) bucket(p, pk);
        }
        // (1.9.0.1, brief 306) each web app a row of its own as an app is (App Size: its bundle, Documents & Data: its data and its Helper's
        // containers), the Web Engine one row, from the tool's sizes; each folder the tool measured in full is left out of this walk. A web app the
        // tool could not measure in full keeps 1.9.0's place: its bundle in the Jailbreak row, its data in System Data.
        NSDictionary *wa = SIWebAppSizes(jb, &waBusy);
        ws.t0 = SINow();   // (the walk's own time cap starts after the tool's run)
        for (NSDictionary *a in wa[@"apps"]) @autoreleasepool {
            NSString *aid = a[@"id"];
            snprintf(p, sizeof p, "%s/Applications/%s.app", jb, aid.UTF8String);
            if (![a[@"complete"] boolValue] || !SIIsDir(p, NULL)) continue;
            NSDictionary *info = SIAppWithID(aid, apps);
            int r = row(SIRowID([@MSBD_SI_WEBAPP_ID_PART stringByAppendingString:aid]), kMSBDSIWebApp, info[@"name"] ?: @"Web App", @"Web app", aid, 0);
            if (r < 0 || !skip(p)) continue;
            waFixed[r] = [a[@"bundle"] unsignedLongLongValue]; waData[r] = [a[@"data"] unsignedLongLongValue]; nWA++;
        }
        snprintf(p, sizeof p, "%s%s", jb, &MSBD_SI_WEBENGINE_DIR[7]);   // ("/var/jb/..." -> the resolved folder)
        if (wa && [wa[@"engineComplete"] boolValue] && [wa[@"engine"] unsignedLongLongValue] && SIIsDir(p, NULL)) {
            int r = row(SIRowID(@MSBD_SI_WEBENGINE_ID_PART), kMSBDSIWebEngine, @"Web Engine", @MSBD_SI_WEBENGINE_INFO, nil, 0);
            if (r >= 0 && skip(p)) waFixed[r] = [wa[@"engine"] unsignedLongLongValue];
        }
        // the top folders of the jailbreak's home folders: an app's folder, or a named one (a parent itself is never a candidate)
        char parents[8][PATH_MAX]; int np = 0;
        for (int i = 0; kMSBDSIJBParents[i] && np < 8; i++) {
            snprintf(parents[np], PATH_MAX, "%s%s", jb, kMSBDSIJBParents[i] + 7);
            if (SIIsDir(parents[np], NULL)) np++;
        }
        for (int i = 0; i < np; i++) {
            DIR *d = opendir(parents[i]); if (!d) continue;
            struct dirent *de;
            while ((de = readdir(d))) @autoreleasepool {
                if (de->d_name[0] == '.') continue;
                snprintf(p, sizeof p, "%s/%s", parents[i], de->d_name);
                if (!SIIsDir(p, NULL) || SIBucketFor(p, b, nb) >= 0) continue;   // (inside a tweak or package folder already)
                BOOL isParent = NO;
                for (int j = 0; j < np; j++) if (strcmp(p, parents[j]) == 0) isParent = YES;
                if (isParent) continue;
                NSString *named = SIMarkerName(p);
                if (named) { bucket(p, row(SIRowID([@"named." stringByAppendingString:SIIDPart(named)]), kMSBDSINamed, named, @"Files kept together under this name", nil, 1)); continue; }
                NSDictionary *a = SIAppForFolder(@(de->d_name), apps);
                if (a) bucket(p, row(SIRowID([@"app." stringByAppendingString:a[@"bid"]]), kMSBDSIAppFolder, a[@"name"],
                                     [NSString stringWithFormat:@"Data of %@ kept outside the app", a[@"name"]], a[@"bid"], 1));
            }
            closedir(d);
        }
        if (!ws.incomplete) SIWalk(jb, b, nb, jbRow, bytes, &ws);
        if (jbOnPreboot) memcpy(pre, bytes, sizeof pre);   // (every byte counted so far is the jailbreak walk's: the Preboot share of each row)
        for (NSUInteger i = 0; i < rows.count; i++) {   // (1.9.0.1: the tool's rows; a bundle and the engine lie in the jailbreak's folder, the data not)
            int kind = [rows[i][@"kind"] intValue];
            if (kind != kMSBDSIWebApp && kind != kMSBDSIWebEngine) continue;
            bytes[i] = waFixed[i] + waData[i]; pre[i] = jbOnPreboot ? waFixed[i] : 0;
            rows[i][@"fixed"] = @(waFixed[i]); rows[i][@"data"] = @(waData[i]);
        }
    }
    // 2. outside the jailbreak: the package managers' caches in mobile's folder, an app's folder in /var/mobile/Media, macOS in /var/mnt
    //    (each walked on its own; a folder on another volume than its parent -- a mount point -- is not walked: its file is counted where it is)
    int nOut = nb;
    struct stat vst;
    if (SIIsDir(SI_TEST_ROOT "/private/var/mobile", &vst)) {
        for (int i = 0; kMSBDSIPackageDirs[i]; i++) if (strncmp(kMSBDSIPackageDirs[i], "/var/mobile/", 12) == 0) {
            char p[PATH_MAX]; struct stat st;
            snprintf(p, sizeof p, SI_TEST_ROOT "/private%s", kMSBDSIPackageDirs[i]);
            if (SIIsDir(p, &st) && st.st_dev == vst.st_dev) bucket(p, row(SIRowID(@"packages"), kMSBDSIPackages, @"Package Downloads",
                @"Downloaded packages and repo lists. Your package manager can clear them.", nil, 0));
        }
        char media[PATH_MAX]; snprintf(media, sizeof media, SI_TEST_ROOT "/private%s", kMSBDSIMediaParent);
        DIR *d = opendir(media);
        struct dirent *de;
        while (d && (de = readdir(d))) @autoreleasepool {
            if (de->d_name[0] == '.') continue;
            char p[PATH_MAX]; struct stat st;
            snprintf(p, sizeof p, "%s/%s", media, de->d_name);
            if (MSBDSIMediaIsApple(de->d_name) || !SIIsDir(p, &st) || st.st_dev != vst.st_dev) continue;
            NSDictionary *a = SIAppForFolder(@(de->d_name), apps);
            if (a) bucket(p, row(SIRowID([@"app." stringByAppendingString:a[@"bid"]]), kMSBDSIAppFolder, a[@"name"],
                                 [NSString stringWithFormat:@"Data of %@ kept outside the app", a[@"name"]], a[@"bid"], 0));
        }
        if (d) closedir(d);
        char mnt[PATH_MAX]; snprintf(mnt, sizeof mnt, SI_TEST_ROOT "/private%s", kMSBDSIMacOSParent);
        d = opendir(mnt);
        int nmac = 0;
        while (d && (de = readdir(d))) @autoreleasepool {
            if (de->d_name[0] == '.') continue;
            char p[PATH_MAX], sv[PATH_MAX]; struct stat st, svs;
            snprintf(p, sizeof p, "%s/%s", mnt, de->d_name);
            snprintf(sv, sizeof sv, "%s/System/Library/CoreServices/SystemVersion.plist", p);
            if (!SIIsDir(p, &st) || st.st_dev != vst.st_dev || lstat(sv, &svs) != 0 || !S_ISREG(svs.st_mode) || svs.st_size > 65536) continue;
            NSDictionary *v = [NSDictionary dictionaryWithContentsOfFile:@(sv)];
            NSString *pn = v[@"ProductName"], *pvs = v[@"ProductVersion"];
            if (![pn isKindOfClass:NSString.class] || !([pn isEqualToString:@"macOS"] || [pn isEqualToString:@"Mac OS X"])) continue;
            if (![pvs isKindOfClass:NSString.class]) pvs = @"";
            bucket(p, row(SIRowID([NSString stringWithFormat:@"macos.%d", nmac++]), kMSBDSIMacOS, @"macOS (for Mac apps)",
                          pvs.length ? [NSString stringWithFormat:@"macOS %@ system files used to run Mac apps", pvs] : @"macOS system files used to run Mac apps", nil, 0));
        }
        if (d) closedir(d);
        for (int i = nOut; i < nb && !ws.incomplete; i++) SIWalk(b[i].path, b + i, 1, -1, bytes, &ws);
    }
    free(b);
    SISetFree();

    // 3. the rows that stay rows: a small one inside the jailbreak goes to the Jailbreak row (outside, it stays in System Data)
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    for (NSUInteger i = 0; i < rows.count; i++)
        if ((int)i != jbRow && !MSBDSIKeepsRow([rows[i][@"kind"] intValue], bytes[i]) && inJB[i] && jbRow >= 0) { bytes[jbRow] += bytes[i]; pre[jbRow] += pre[i]; bytes[i] = 0; pre[i] = 0; }
    uint64_t total = 0;
    for (NSUInteger i = 0; i < rows.count; i++) {
        if (!MSBDSIKeepsRow([rows[i][@"kind"] intValue], bytes[i])) continue;
        rows[i][@"bytes"] = @(bytes[i]); rows[i][@"preboot"] = @(pre[i]); total += bytes[i];
        [out addObject:rows[i]];
    }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *x, NSDictionary *y) { return [y[@"bytes"] compare:x[@"bytes"]]; }];
    struct statfs fs; uint64_t used = 0;
    if (statfs(SI_TEST_ROOT "/private/var", &fs) == 0) used = MSBDSIUsed(fs.f_blocks, fs.f_bavail, fs.f_bsize);
    double secs = SINow() - t0;
    SIMemPeak(&ws);
    NSMutableDictionary *d = [@{ @"v": @3, @"measured": @((double)time(NULL)), @"seconds": @(secs), @"complete": @(!ws.incomplete), @"used": @(used),
                                 @"webapps": @[@(rec.present), @(rec.ino), @(rec.sec), @(rec.nsec), @(rec.size)],
                                 @"entries": @(ws.entries), @"rows": ws.incomplete ? @[] : out, @"stopped": @(SIStopName(ws.incomplete)),
                                 @"memStart": @(ws.start), @"memPeak": @(ws.peak), @"memGuard": @(ws.guard), @"memLimit": @(ws.limit) } mutableCopy];
    if (waBusy) d[@"webappsBusy"] = @YES;   // (375: msbdwebapp held its lock -- next MSBD_SI_MEASURE must re-measure instead of hitting the 30 s cache)
    struct stat st;
    if (lstat(MSBD_SI_STATEDIR, &st) != 0) mkdir(MSBD_SI_STATEDIR, 0755);
    if (lstat(MSBD_SI_STATEDIR, &st) != 0 || !S_ISDIR(st.st_mode)) return;   // (not a real folder -- a link: nothing written)
    NSString *tmp = [NSString stringWithFormat:@"%s.%d.tmp", MSBD_SI_STATE, getpid()];
    if (![d writeToFile:tmp atomically:NO]) { unlink(tmp.fileSystemRepresentation); return; }
    chmod(tmp.fileSystemRepresentation, 0644);
    if (rename(tmp.fileSystemRepresentation, MSBD_SI_STATE) != 0) unlink(tmp.fileSystemRepresentation);
    NSMutableString *kinds = [NSMutableString string];   // (kinds and sizes only: no names in the log)
    for (NSDictionary *r in out) [kinds appendFormat:@" %d%s:%.2fGB", [r[@"kind"] intValue], [r[@"preboot"] unsignedLongLongValue] ? "p" : "", [r[@"bytes"] doubleValue] / 1e9];
    SILog(@"measured in %.1f s: %llu entries, %llu unreadable, %@, %lu rows %.2f GB:%@; memory %.1f MB at start, peak %.1f MB, guard %.1f MB, limit %.1f MB; "
          "%llu single-file reads; %d web apps", secs, ws.entries, ws.unreadable, ws.incomplete ? [NSString stringWithFormat:@"INCOMPLETE (%s, not shown)", SIStopName(ws.incomplete)] : @"complete",
          (unsigned long)out.count, total / 1e9, kinds, ws.start / 1048576.0, ws.peak / 1048576.0, ws.guard / 1048576.0, ws.limit / 1048576.0, ws.perFile, nWA);
}

// (375) Does the last result's web-apps record stamp match the record now?
static BOOL SIStateRecordMatchesNow(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_STATE];
    MSBDSIRecordStamp s;
    return [d isKindOfClass:NSDictionary.class] && MSBDSIRecordStampFromArray(d[@"webapps"], &s) && MSBDSIRecordStampEqual(s, SIWebAppsRecordStamp());
}
// (375) Is the last result current for the 30 s cache? A record change OR a walk where `msbdwebapp sizes` was busy (exit 75, e.g. during
// uicache right after RecordWrite) makes it non-current so the follow-up MSBD_SI_MEASURE measures again at once.
static BOOL SIStateRecordCurrent(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_STATE];
    MSBDSIRecordStamp s;
    return [d isKindOfClass:NSDictionary.class] && ![d[@"webappsBusy"] boolValue]
        && MSBDSIRecordStampFromArray(d[@"webapps"], &s) && MSBDSIRecordStampEqual(s, SIWebAppsRecordStamp());
}
// The request (Settings' Storage page starts sizing, or msbdwebapp changed web apps): with the switch on, one measurement at a time; a
// second ask while one runs is coalesced and run once after completion (bounded), and an ask within MSBD_SI_MIN_INTERVAL of the last one
// is answered with that result unless the web-apps record changed or `sizes` was busy.
static void SIMeasureRequest(void) {
    static BOOL running = NO, again = NO; static int chain = 0; static double last = 0; static dispatch_queue_t q;
    if (!SIEnabled()) return;
    if (running) { again = YES; return; }
    double now = SINow();
    if (last > 0 && now - last < MSBD_SI_MIN_INTERVAL && now >= last && access(MSBD_SI_STATE, F_OK) == 0 && SIStateRecordCurrent()) { chain = 0; notify_post(MSBD_SI_UPDATED); return; }
    running = YES;
    if (!q) q = dispatch_queue_create("msbd.storageitems", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    dispatch_async(q, ^{
        @autoreleasepool {
            setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_THROTTLE);
            @try { SIMeasureOnce(); } @catch (NSException *e) { SILog(@"measuring stopped: %@", e.name); SISetFree(); }
            setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_DEFAULT);
        }
        malloc_zone_pressure_relief(NULL, 0);   // (the measurement's freed memory given back: the helper idles as small as before)
        dispatch_async(dispatch_get_main_queue(), ^{
            running = NO; last = SINow(); notify_post(MSBD_SI_UPDATED);
            BOOL rerun = (again || !SIStateRecordMatchesNow()) && chain < 2;
            again = NO;
            if (rerun) { chain++; SIMeasureRequest(); } else chain = 0;
        });
    });
}
