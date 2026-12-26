// DriveStorageMeasure.h -- iPad Storage's external drive breakdown (1.9.1; common/DriveStorage.h): the root helper's side.
// Starts only when Settings posts MSBD_SI_DRIVE_SCAN (the drive's page is opened); nothing at rest, no timer. It lists the connected
// drives from the mount table, scans each uncached (or changed) drive with flat-memory getattrlistbulk on a utility queue at throttled
// disk I/O under the helper's memory guard (SIMemOK), drops the cached entry of a drive that is gone and cancels its running scan,
// re-checks the live mount table before writing completed results to MSBD_SI_DRIVE_STATE (0644, root's, renamed in place), and posts
// MSBD_SI_DRIVE_UPDATED for Settings.
// Sealed: top folder names and byte totals only, never a name below a top folder, never a file's contents; the log gets counts and totals.
#pragma once
#import <Foundation/Foundation.h>
#include <dispatch/dispatch.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <unistd.h>
#include "StorageMeasure.h"              // (SILog, SINow, SIStats, SIMem*, MSBD_SI_STATEDIR, setiopolicy_np; included once with it in main.m)
#include "../../common/DriveStorage.h"
#include "../../common/DriveStorageState.h"

typedef struct {
    MSBDDSDrive drive;
    char key[MSBD_DS_KEY_MAX];
    char scanRoot[PATH_MAX];             // (production: equals drive.mount; Mac test: scratch directory backing a synthetic mount)
    int64_t rootMtimeSec, rootMtimeNsec;
#if DEBUG
    int isDebugFixture;
    unsigned int debugDelayUs;
#endif
} DSDriveItem;
typedef struct {
    MSBDDSDrive drive;
    volatile int cancel;
    double lastCheck;
#if DEBUG
    int isDebugFixture;
    unsigned int debugDelayUs;
#endif
} DSScanCtx;
typedef struct { char key[MSBD_DS_KEY_MAX]; uint64_t totalBytes, usedBytes; int64_t mtimeSec, mtimeNsec; double failedAt; } DSFailCool;

static BOOL DSDrivesEnabled(void) {
#if !MSBD_SI_DRIVES
    return NO;
#else
#if DEBUG
    struct stat st;
    if (lstat(MSBD_SI_STATEDIR "/drive-hold-off", &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0 && !(st.st_mode & (S_IWGRP | S_IWOTH))) return NO;
#endif
    return YES;
#endif
}

static MSBDDSCache gDSCache;
static DSFailCool gDSFailCool[MSBD_DS_CACHE_MAX];
static int gDSFailCount;
static dispatch_queue_t gDSQueue;
static BOOL gDSBusy;
// An eject (main.m EjectRequest): a scan holds folders of the drive open, for up to two minutes, so the eject asked for on the very page that had it
// scanned failed, "in use" by our own helper. The scan stops for the eject and, where one was cut, is asked for again after it.
static volatile int gDSHold, gDSCut;
static volatile int gDSAgain;

static void DSReadRootMtime(const char *dir, int64_t *secOut, int64_t *nsecOut) {
    struct stat st;
    if (dir && *dir && lstat(dir, &st) == 0 && S_ISDIR(st.st_mode)) {
        *secOut = (int64_t)st.st_mtimespec.tv_sec;
        *nsecOut = (int64_t)st.st_mtimespec.tv_nsec;
    } else {
        *secOut = 0; *nsecOut = 0;
    }
}
static int DSRecentlyFailed(const DSDriveItem *it, double now) {
    for (int i = 0; i < gDSFailCount; i++) {
        DSFailCool *f = &gDSFailCool[i];
        if (strcmp(f->key, it->key) != 0) continue;
        if (f->totalBytes == it->drive.totalBytes && f->usedBytes == it->drive.usedBytes
            && f->mtimeSec == it->rootMtimeSec && f->mtimeNsec == it->rootMtimeNsec
            && now >= f->failedAt && now - f->failedAt < MSBD_DS_MIN_RETRY) return 1;
        return 0;
    }
    return 0;
}
static void DSNoteFailed(const DSDriveItem *it, double now) {
    int at = -1;
    for (int i = 0; i < gDSFailCount; i++) if (strcmp(gDSFailCool[i].key, it->key) == 0) { at = i; break; }
    if (at < 0) {
        if (gDSFailCount < MSBD_DS_CACHE_MAX) at = gDSFailCount++;
        else { at = 0; for (int i = 1; i < gDSFailCount; i++) if (gDSFailCool[i].failedAt < gDSFailCool[at].failedAt) at = i; }
    }
    strcpy(gDSFailCool[at].key, it->key);
    gDSFailCool[at].totalBytes = it->drive.totalBytes;
    gDSFailCool[at].usedBytes = it->drive.usedBytes;
    gDSFailCool[at].mtimeSec = it->rootMtimeSec;
    gDSFailCool[at].mtimeNsec = it->rootMtimeNsec;
    gDSFailCool[at].failedAt = now;
}
static void DSClearFailed(const char *key) {
    for (int i = 0; i < gDSFailCount; i++) if (strcmp(gDSFailCool[i].key, key) == 0) {
        gDSFailCool[i] = gDSFailCool[gDSFailCount - 1];
        gDSFailCount--;
        return;
    }
}
static void DSPruneFailed(const char *const *present, int n) {
    for (int i = 0; i < gDSFailCount; ) {
        int keep = 0;
        for (int j = 0; j < n; j++) if (present && present[j] && strcmp(gDSFailCool[i].key, present[j]) == 0) { keep = 1; break; }
        if (keep) { i++; continue; }
        gDSFailCool[i] = gDSFailCool[gDSFailCount - 1];
        gDSFailCount--;
    }
}

// The drives connected now, each with its cache key (its volume's UUID verified against fsid, else the mount key), sorted by mount point.
#ifdef DS_TEST_NOW_DRIVES
static int DSNowDrives(DSDriveItem *out, int max) { return DS_TEST_NOW_DRIVES(out, max); }
#else
static int DSNowDrives(DSDriveItem *out, int max) {
    int n = getfsstat(NULL, 0, MNT_NOWAIT);
    if (n < 0) return 0;
    n += 8;
    if (n > 512) n = 512;
    struct statfs *list = (struct statfs *)calloc((size_t)n, sizeof *list);
    if (!list) return 0;
    int got = getfsstat(list, (int)((size_t)n * sizeof *list), MNT_NOWAIT);
    if (got < 0) got = 0;
    MSBDDSDrive *drives = (MSBDDSDrive *)calloc(MSBD_DS_MAX_DRIVES, sizeof *drives);
    if (!drives) { free(list); return 0; }
    int nd = MSBDDSDrivesFromMounts(list, got, drives, MSBD_DS_MAX_DRIVES);
    free(list);
    int c = 0;
    for (int i = 0; i < nd && c < max; i++) {
        char key[MSBD_DS_KEY_MAX];
        if (!MSBDDSVolumeKeyForDrive(&drives[i], key, sizeof key)) continue;
        memset(&out[c], 0, sizeof out[c]);
        out[c].drive = drives[i];
        strcpy(out[c].key, key);
        strcpy(out[c].scanRoot, drives[i].mount);
        DSReadRootMtime(out[c].scanRoot, &out[c].rootMtimeSec, &out[c].rootMtimeNsec);
        c++;
    }
    free(drives);
#if DEBUG
    if (c == 0 && max > 0) {
        MSBDDSDebugFixture fx;
        if (MSBDDSDebugFixtureRead(&fx)) {
            memset(&out[0], 0, sizeof out[0]);
            out[0].drive = fx.drive;
            strcpy(out[0].key, fx.key);
            strcpy(out[0].scanRoot, fx.scanRoot);
            DSReadRootMtime(out[0].scanRoot, &out[0].rootMtimeSec, &out[0].rootMtimeNsec);
            out[0].isDebugFixture = 1;
            out[0].debugDelayUs = fx.delayUs;
            c = 1;
        }
    }
#endif
    return c;
}
#endif

static NSString *DSDriveNameFor(const MSBDDSDrive *d, const char *scanRoot) {
    NSString *on = [NSString stringWithUTF8String:d->mount] ?: @"";
    NSString *from = [NSString stringWithUTF8String:d->source] ?: @"";
    NSString *label = (scanRoot && *scanRoot && strcmp(scanRoot, d->mount) == 0) ? MSBDDriveVolumeLabel(scanRoot) : nil;
    NSString *name = MSBDDriveName(on, from, label);
    return name.length ? name : on.lastPathComponent;
}
// The scan's cancel callback: asked for every entry; re-reads the mount table at most every 0.1 s. Cancelled when the drive goes away.
static int DSScanCancelCb(void *vctx) {
    DSScanCtx *c = (DSScanCtx *)vctx;
    if (__atomic_load_n(&c->cancel, __ATOMIC_RELAXED)) return 1;
    if (__atomic_load_n(&gDSHold, __ATOMIC_SEQ_CST)) { __atomic_store_n(&gDSCut, 1, __ATOMIC_SEQ_CST); return 1; }
#ifdef DS_TEST_STILL_MOUNTED
    return !DS_TEST_STILL_MOUNTED(&c->drive);
#else
#if DEBUG
    if (c->isDebugFixture) {
        if (c->debugDelayUs > 0) usleep(c->debugDelayUs);
        MSBDDSDebugFixture fx;
        return !MSBDDSDebugFixtureRead(&fx) || strcmp(fx.drive.source, c->drive.source) != 0;
    }
#endif
    double now = MSBDDSNow();
    if (now - c->lastCheck < 0.1) return 0;
    c->lastCheck = now;
    return !MSBDDSDriveStillMounted(&c->drive);
#endif
}
static int DSMemOKCb(uint64_t more, void *vctx) {
    return SIMemOK((SIStats *)vctx, more);
}
// Writes the completed results of the drives currently mounted (none for a drive still scanning, gone, or whose scan stopped). 1: written.
static int DSStateWrite(DSDriveItem *items, int n) {
    NSMutableArray *arr = [NSMutableArray array];
    double now = SINow();
    for (int i = 0; i < n; i++) {
        const MSBDDSResult *r = MSBDDSCacheGetFresh(&gDSCache, items[i].key, items[i].drive.totalBytes, items[i].drive.usedBytes,
                                                    items[i].rootMtimeSec, items[i].rootMtimeNsec, now);
        if (!r) continue;
        NSDictionary *e = MSBDDSResultEntry(@(items[i].key), [NSString stringWithUTF8String:items[i].drive.mount],
                                            [NSString stringWithUTF8String:items[i].drive.source], DSDriveNameFor(&items[i].drive, items[i].scanRoot),
                                            items[i].drive.totalBytes, items[i].drive.freeBytes, items[i].drive.usedBytes, r);
        if (e) [arr addObject:e];
    }
    NSDictionary *pl = MSBDDSStateMake(arr);
    struct stat st;
    if (lstat(MSBD_SI_STATEDIR, &st) != 0) mkdir(MSBD_SI_STATEDIR, 0755);
    if (lstat(MSBD_SI_STATEDIR, &st) != 0 || !S_ISDIR(st.st_mode)) return 0;
    NSString *tmp = [NSString stringWithFormat:@"%s.%d.tmp", MSBD_SI_DRIVE_STATE, getpid()];
    if (![pl writeToFile:tmp atomically:NO]) { unlink(tmp.fileSystemRepresentation); return 0; }
    chmod(tmp.fileSystemRepresentation, 0644);
    if (rename(tmp.fileSystemRepresentation, MSBD_SI_DRIVE_STATE) != 0) { unlink(tmp.fileSystemRepresentation); return 0; }
    return 1;
}
static void DSDriveWork(NSString *why) {
    DSDriveItem *items = (DSDriveItem *)calloc(MSBD_DS_MAX_DRIVES, sizeof *items);
    MSBDDSResult *res = (MSBDDSResult *)calloc(1, sizeof *res);
    if (!items || !res) { free(items); free(res); return; }
    for (;;) {
        __atomic_store_n(&gDSAgain, 0, __ATOMIC_SEQ_CST);
        int wrote = 0;
        setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_THROTTLE);
        @try {
            SIStats ws; memset(&ws, 0, sizeof ws);
            ws.limit = SIMemLimit();
            ws.guard = MSBD_SI_MEM_GUARD ? MSBD_SI_MEM_GUARD : SIMemGuard(ws.limit);
            ws.start = ws.peak = SIFootprint();
            int n = DSNowDrives(items, MSBD_DS_MAX_DRIVES);
            const char *keys[MSBD_DS_MAX_DRIVES];
            for (int i = 0; i < n; i++) keys[i] = items[i].key;
            MSBDDSCachePrune(&gDSCache, keys, n);   // (a drive that is gone loses its cached breakdown)
            DSPruneFailed(keys, n);
            for (int i = 0; i < n; i++) {
                double now = SINow();
                if (MSBDDSCacheGetFresh(&gDSCache, items[i].key, items[i].drive.totalBytes, items[i].drive.usedBytes,
                                        items[i].rootMtimeSec, items[i].rootMtimeNsec, now)) continue;   // (cached and unchanged)
                if (DSRecentlyFailed(&items[i], now)) continue;
                DSScanCtx ctx; memset(&ctx, 0, sizeof ctx);
                ctx.drive = items[i].drive; ctx.lastCheck = MSBDDSNow();
#if DEBUG
                ctx.isDebugFixture = items[i].isDebugFixture;
                ctx.debugDelayUs = items[i].debugDelayUs;
#endif
                MSBDDSScanVolumeEx(items[i].scanRoot, 0, 0, 0, DSScanCancelCb, &ctx, DSMemOKCb, &ws, res);
                SIMemPeak(&ws);
                if (res->state == kMSBDDSStateDone) {
                    DSClearFailed(items[i].key);
                    MSBDDSCachePutFresh(&gDSCache, items[i].key, items[i].drive.totalBytes, items[i].drive.usedBytes,
                                        items[i].rootMtimeSec, items[i].rootMtimeNsec, res, SINow());
                    SILog(@"drive scan (%@): complete: %llu entries, %llu unreadable, %d top folders, %.2f GB; kinds %.2f/%.2f/%.2f/%.2f/%.2f/%.2f; "
                          "memory %.1f MB at start, peak %.1f MB, guard %.1f MB, limit %.1f MB", why,
                          (unsigned long long)res->entries, (unsigned long long)res->unreadable, res->topCount, res->totalBytes / 1e9,
                          (unsigned long long)res->kinds[0] / 1e9, (unsigned long long)res->kinds[1] / 1e9, (unsigned long long)res->kinds[2] / 1e9,
                          (unsigned long long)res->kinds[3] / 1e9, (unsigned long long)res->kinds[4] / 1e9, (unsigned long long)res->kinds[5] / 1e9,
                          ws.start / 1048576.0, ws.peak / 1048576.0, ws.guard / 1048576.0, ws.limit / 1048576.0);
                } else {
                    SILog(@"drive scan (%@): stopped (state %d, cap %d) after %llu entries; memory %.1f MB at start, peak %.1f MB, guard %.1f MB, limit %.1f MB",
                          why, res->state, res->cap, (unsigned long long)res->entries,
                          ws.start / 1048576.0, ws.peak / 1048576.0, ws.guard / 1048576.0, ws.limit / 1048576.0);
                    if (res->state == kMSBDDSStateCancelled) {
                        MSBDDSCacheDrop(&gDSCache, items[i].key);
                        DSClearFailed(items[i].key);
                        continue;   // (this drive went away; keep scanning any other still-mounted drives)
                    }
                    DSNoteFailed(&items[i], SINow());
                }
            }
            // Re-read the live mount table before writing so a drive unplugged mid-pass is never written with stale figures.
            int liveN = DSNowDrives(items, MSBD_DS_MAX_DRIVES);
            for (int i = 0; i < liveN; i++) keys[i] = items[i].key;
            MSBDDSCachePrune(&gDSCache, keys, liveN);
            DSPruneFailed(keys, liveN);
            wrote = DSStateWrite(items, liveN);
        } @catch (NSException *e) {
            SILog(@"drive scan stopped: %@", e.name);
        }
        setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_DEFAULT);
        if (wrote) notify_post(MSBD_SI_DRIVE_UPDATED);
        if (!__atomic_load_n(&gDSAgain, __ATOMIC_SEQ_CST)) break;
    }
    free(res);
    free(items);
}
static void SIDSDriveRequest(NSString *why);
static void SIDSEjectBegins(void) { __atomic_store_n(&gDSHold, 1, __ATOMIC_SEQ_CST); }   // (main thread)
static void SIDSEjectWait(void) {   // (the eject's own queue: until the scan has let go, 5 s at most)
    dispatch_queue_t q = gDSQueue;
    if (!q) return;
    dispatch_semaphore_t idle = dispatch_semaphore_create(0);
    dispatch_async(q, ^{ dispatch_semaphore_signal(idle); });
    dispatch_semaphore_wait(idle, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
}
static void SIDSEjectEnded(void) {   // (main thread)
    __atomic_store_n(&gDSHold, 0, __ATOMIC_SEQ_CST);
    if (__atomic_exchange_n(&gDSCut, 0, __ATOMIC_SEQ_CST)) SIDSDriveRequest(@"after an eject");
}
// The request (Settings' drive page opened): one pass at a time; a request while one runs is done again after it.
static void SIDSDriveRequest(NSString *why) {
    if (!DSDrivesEnabled()) return;
    if (gDSBusy) { __atomic_store_n(&gDSAgain, 1, __ATOMIC_SEQ_CST); return; }
    gDSBusy = YES;
    if (!gDSQueue) gDSQueue = dispatch_queue_create("msbd.storageitems.drives", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    NSString *w = [why copy];
    dispatch_async(gDSQueue, ^{
        @autoreleasepool { DSDriveWork(w); }
        malloc_zone_pressure_relief(NULL, 0);
        dispatch_async(dispatch_get_main_queue(), ^{
            gDSBusy = NO;
            if (__atomic_exchange_n(&gDSAgain, 0, __ATOMIC_SEQ_CST)) SIDSDriveRequest(@"a request that came meanwhile");
        });
    });
}
