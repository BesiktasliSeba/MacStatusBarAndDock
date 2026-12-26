// DownloadBridge.m -- Safari (_SFDownload) and Files (FPProgressManager) active download/copy reporter & cancel bridge for the Downloads stack's progress (1.8.9.3).
// Compiled into MacAppBridge.dylib; its constructor checks CFBundleGetMainBundle() in plain CoreFoundation (< 0.2 us) and activates ONLY inside
// com.apple.mobilesafari, com.apple.SafariViewService, and com.apple.DocumentsApp (zero hooks, zero timers, zero allocations in all other apps).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <time.h>
#include <unistd.h>
#include "../common/DownloadProgressRule.h"

static double MABDLMonotonicNow(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static BOOL MABDLWatchIsOn(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    static uint64_t state = 0;
    int check = 1;
    if (token == NOTIFY_TOKEN_INVALID) {
        if (notify_register_check(MSBD_DL_WATCH_NOTIFY, &token) != NOTIFY_STATUS_OK) token = NOTIFY_TOKEN_INVALID;
    } else if (notify_check(token, &check) != NOTIFY_STATUS_OK) {
        check = 1;
    }
    if (token != NOTIFY_TOKEN_INVALID && check) {
        notify_get_state(token, &state);
    }
    return MSBDDLWatchStateIsOn(state) != 0;
}

static BOOL MABDLHasMethod(Class cls, SEL sel, const char *wantEnc) {
    if (!cls || !sel || !wantEnc) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    return enc && strcmp(enc, wantEnc) == 0;
}

static NSString *MABDLPlistPath(void) {
    static NSString *path = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"msbd-downloads.plist"];
    });
    return path;
}

// ---- Safari (_SFDownload / _SFDownloadManager) state (main thread) ----
static int gMABDLMode = 0;   // 1 = Safari, 2 = Files
static NSHashTable *gSafariObserved = nil;                              // weak<_SFDownload *>
static NSMapTable<id, NSNumber *> *gSafariFinishWaitAt = nil;           // weak<_SFDownload *> -> @(CACurrentMediaTime) waiting for completedFileURL
static NSMutableSet<NSString *> *gSafariActiveSeen = nil;               // active download IDs seen before idle transition
static NSMutableSet<NSString *> *gSafariSilentIDs = nil;                // cancelled / failed UUID strings
static NSMutableArray<NSDictionary *> *gSafariRecentDone = nil;         // recent finished items kept 3.0 s so SpringBoard sees completion edge
static BOOL gSafariFlushScheduled = NO;
static CFTimeInterval gSafariLastWriteAt = 0;

// ---- Files (FPProgressManager) state (main thread) ----
static NSHashTable *gFilesProgresses = nil;                             // weak<NSProgress *>
static dispatch_source_t gFilesTimer = nil;

static id MABDLCallObj(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}

static BOOL MABDLCallBool(id obj, SEL sel) {
    if (!obj || !MABDLHasMethod(object_getClass(obj), sel, "B16@0:8")) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel);
}

static uint64_t MABDLCallU64(id obj, SEL sel) {
    if (!obj || !MABDLHasMethod(object_getClass(obj), sel, "Q16@0:8")) return 0;
    return ((uint64_t (*)(id, SEL))objc_msgSend)(obj, sel);
}

static int64_t MABDLCallI64(id obj, SEL sel) {
    if (!obj || !MABDLHasMethod(object_getClass(obj), sel, "q16@0:8")) return -1;
    return ((int64_t (*)(id, SEL))objc_msgSend)(obj, sel);
}

static double MABDLCallDouble(id obj, SEL sel) {
    if (!obj || !MABDLHasMethod(object_getClass(obj), sel, "d16@0:8")) return -1.0;
    return ((double (*)(id, SEL))objc_msgSend)(obj, sel);
}

static NSString *MABDLSafariID(id dl) {
    id uuid = MABDLCallObj(dl, sel_registerName("identifier"));
    if ([uuid isKindOfClass:[NSUUID class]]) return [(NSUUID *)uuid UUIDString];
    if ([uuid isKindOfClass:[NSString class]] && [(NSString *)uuid length]) return (NSString *)uuid;
    return [NSString stringWithFormat:@"ptr-%p", dl];
}

static NSString *MABDLSafariFilename(id dl) {
    id fn = MABDLCallObj(dl, sel_registerName("filename"));
    if ([fn isKindOfClass:[NSString class]] && [(NSString *)fn length]) return [(NSString *)fn lastPathComponent];
    id cu = MABDLCallObj(dl, sel_registerName("completedFileURL"));
    if ([cu isKindOfClass:[NSURL class]] && [[(NSURL *)cu path] length]) return [[(NSURL *)cu path] lastPathComponent];
    id fp = MABDLCallObj(dl, sel_registerName("fileDownloadPath"));
    if ([fp isKindOfClass:[NSString class]] && [(NSString *)fp length]) return [(NSString *)fp lastPathComponent];
    return @"Download";
}

static void MABDLWritePayload(NSArray<NSDictionary *> *items) {
    NSString *p = MABDLPlistPath();
    if (!items.count) {
        unlink(p.fileSystemRepresentation);
        notify_post(MSBD_DL_PROGRESS_NOTIFY);
        return;
    }
    NSDictionary *payload = @{
        @"b": [NSBundle mainBundle].bundleIdentifier ?: @"",
        @"p": @(getpid()),
        @"t": @([[NSDate date] timeIntervalSince1970]),
        @"items": items,
    };
    NSError *err = nil;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:payload format:NSPropertyListBinaryFormat_v1_0 options:0 error:&err];
    if (data) {
        [data writeToFile:p options:NSDataWritingAtomic error:nil];
        notify_post(MSBD_DL_PROGRESS_NOTIFY);
    }
}

static void MABDLSafariRecordDone(id dl, NSURL *completedURL) {
    NSString *ident = MABDLSafariID(dl);
    if (!ident.length || [gSafariSilentIDs containsObject:ident]) return;
    if (!gSafariRecentDone) gSafariRecentDone = [NSMutableArray array];
    for (NSDictionary *d in gSafariRecentDone) {
        if ([d[@"id"] isEqualToString:ident]) return;
    }
    NSString *name = MABDLSafariFilename(dl);
    NSString *path = ([completedURL isKindOfClass:[NSURL class]] && completedURL.path.length) ? completedURL.path : @"";
    [gSafariRecentDone addObject:@{
        @"id": ident,
        @"name": name ?: @"Download",
        @"path": path,
        @"state": @"done",
        @"doneAt": @(MABDLMonotonicNow()),
    }];
}

#ifndef MABDL_LIFE
#define MABDL_LIFE 5.0   // (s: a sign of life while a download runs, as Files' below. SpringBoard forgets a report after 15 s: one that stalled so long lost its bar and its x, 700)
#endif
static void MABDLSafariFlushNow(void) {
    if (!MABDLWatchIsOn()) {
        unlink(MABDLPlistPath().fileSystemRepresentation);
        return;
    }
    CFTimeInterval now = MABDLMonotonicNow();
    gSafariLastWriteAt = now;

    // Expire recent completion markers older than 3.0 s
    if (gSafariRecentDone.count) {
        NSMutableIndexSet *drop = [NSMutableIndexSet indexSet];
        [gSafariRecentDone enumerateObjectsUsingBlock:^(NSDictionary *d, NSUInteger idx, BOOL *stop) {
            if (now - [d[@"doneAt"] doubleValue] > 3.0) [drop addIndex:idx];
        }];
        if (drop.count) [gSafariRecentDone removeObjectsAtIndexes:drop];
    }

    // Collect candidate _SFDownload instances from _SFDownloadManager.sharedManager + observed table
    NSMutableOrderedSet *all = [NSMutableOrderedSet orderedSet];
    Class mgrCls = objc_getClass("_SFDownloadManager");
    SEL sharedSel = sel_registerName("sharedManager");
    if (mgrCls && [(id)mgrCls respondsToSelector:sharedSel]) {
        id mgr = ((id (*)(id, SEL))objc_msgSend)((id)mgrCls, sharedSel);
        id list = MABDLCallObj(mgr, sel_registerName("downloads"));
        if ([list isKindOfClass:[NSArray class]]) [all addObjectsFromArray:(NSArray *)list];
    }
    for (id dl in gSafariObserved.allObjects) [all addObject:dl];

    NSMutableArray<NSDictionary *> *items = [NSMutableArray array];
    BOOL anyWaitingImport = NO;

    for (id dl in all) {
        NSString *ident = MABDLSafariID(dl);
        if ([gSafariSilentIDs containsObject:ident]) { [gSafariActiveSeen removeObject:ident]; continue; }
        BOOL failed = MABDLCallBool(dl, sel_registerName("hasFailedURL"));
        if (failed) { [gSafariActiveSeen removeObject:ident]; continue; }

        NSURL *compURL = MABDLCallObj(dl, sel_registerName("completedFileURL"));
        if (![compURL isKindOfClass:[NSURL class]]) compURL = nil;
        NSNumber *waitStart = [gSafariFinishWaitAt objectForKey:dl];
        BOOL isIdle = MABDLCallBool(dl, sel_registerName("isIdle"));
        uint64_t loaded = MABDLCallU64(dl, sel_registerName("bytesLoaded"));
        int64_t expected = MABDLCallI64(dl, sel_registerName("bytesExpected"));
        double prog = MABDLCallDouble(dl, sel_registerName("progress"));
        int64_t loadedI64 = loaded > (uint64_t)INT64_MAX ? INT64_MAX : (int64_t)loaded;

        if (!waitStart && MSBDDLSafariIdleCompleted([gSafariActiveSeen containsObject:ident] ? 1 : 0, 0, isIdle ? 1 : 0,
                                                    compURL.path.length > 0 ? 1 : 0, loadedI64, expected, prog)) {
            [gSafariActiveSeen removeObject:ident];
            if (compURL.path.length) {
                MABDLSafariRecordDone(dl, compURL);
                continue;
            }
            if (!gSafariFinishWaitAt) gSafariFinishWaitAt = [NSMapTable weakToStrongObjectsMapTable];
            waitStart = @(now);
            [gSafariFinishWaitAt setObject:waitStart forKey:dl];
        }

        if (waitStart) {
            // Download finished streaming; keep at 100% until completedFileURL is imported into Downloads (up to 2.2 s)
            if (compURL.path.length || (now - waitStart.doubleValue) >= 2.2) {
                [gSafariFinishWaitAt removeObjectForKey:dl];
                [gSafariActiveSeen removeObject:ident];
                MABDLSafariRecordDone(dl, compURL);
                continue;
            }
            anyWaitingImport = YES;
        } else if (isIdle) {
            continue;
        }

        if (waitStart) {
            if (expected > 0) loaded = (uint64_t)expected;
            prog = 1.0;
        } else {
            if (!gSafariActiveSeen) gSafariActiveSeen = [NSMutableSet set];
            [gSafariActiveSeen addObject:ident];
        }
        NSString *name = MABDLSafariFilename(dl);
        NSString *dlPath = @"";
        if (compURL.path.length) dlPath = compURL.path;
        uint64_t h40 = MSBDDLHash40(ident.UTF8String);

        [items addObject:@{
            @"id": ident,
            @"h": @(h40),
            @"src": @(MSBDDLSourceSafari),
            @"name": name ?: @"Download",
            @"path": dlPath,
            @"done": @(loaded > (uint64_t)INT64_MAX ? INT64_MAX : (int64_t)loaded),
            @"total": @(expected),
            @"frac": @(prog),
            @"cancel": @YES,
            @"state": @"active",
        }];
    }

    for (NSDictionary *done in gSafariRecentDone) {
        [items addObject:@{
            @"id": done[@"id"],
            @"h": @(MSBDDLHash40([done[@"id"] UTF8String])),
            @"src": @(MSBDDLSourceSafari),
            @"name": done[@"name"],
            @"path": done[@"path"],
            @"state": @"done",
        }];
    }

    MABDLWritePayload(items);

    static BOOL lifePlanned = NO;
    BOOL running = NO;
    for (NSDictionary *i in items) if ([i[@"state"] isEqualToString:@"active"]) running = YES;
    if (running && !lifePlanned) {
        lifePlanned = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MABDL_LIFE * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ lifePlanned = NO; MABDLSafariFlushNow(); });
    }
    // (one next round at a time, 1.9.5.2: each flush planned its own, so with a second download still running the rounds multiplied)
    static BOOL roundPlanned = NO;
    if ((anyWaitingImport || gSafariRecentDone.count > 0) && !roundPlanned) {
        roundPlanned = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            roundPlanned = NO;
            MABDLSafariFlushNow();
        });
    }
}

// (progress four times a second, as SpringBoard samples it; the start, the end, a cancel and a failure are written at once)
static const double kMABDLProgressEvery = 0.25;
static void MABDLSafariScheduleFlush(BOOL immediate) {
    if (!MABDLWatchIsOn()) return;
    if (immediate) {
        MABDLSafariFlushNow();
        return;
    }
    if (gSafariFlushScheduled) return;
    CFTimeInterval elapsed = MABDLMonotonicNow() - gSafariLastWriteAt;
    if (elapsed >= kMABDLProgressEvery) {
        MABDLSafariFlushNow();
        return;
    }
    gSafariFlushScheduled = YES;
    double wait = kMABDLProgressEvery - elapsed;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gSafariFlushScheduled = NO;   // (only here, 1.9.5.2: cleared by every flush, one more was planned beside the one still waiting, each time)
        MABDLSafariFlushNow();
    });
}

static void MABDLSafariNoteObject(id obj, BOOL immediate) {
    Class dlCls = objc_getClass("_SFDownload");
    if (dlCls && [obj isKindOfClass:dlCls]) {
        if (!gSafariObserved) gSafariObserved = [NSHashTable weakObjectsHashTable];
        [gSafariObserved addObject:obj];
    }
    MABDLSafariScheduleFlush(immediate);
}

// Swizzled lifecycle hooks on _SFDownload (installed only after verifying exact type encodings)
static void (*gOrigSFDidFinish)(id, SEL, id) = NULL;
static void MABDLSFDidFinish(id self, SEL _cmd, id arg) {
    if (gOrigSFDidFinish) gOrigSFDidFinish(self, _cmd, arg);
    if (!MABDLWatchIsOn()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gSafariFinishWaitAt) gSafariFinishWaitAt = [NSMapTable weakToStrongObjectsMapTable];
        NSURL *cu = MABDLCallObj(self, sel_registerName("completedFileURL"));
        if ([cu isKindOfClass:[NSURL class]] && cu.path.length) {
            MABDLSafariRecordDone(self, cu);
        } else {
            [gSafariFinishWaitAt setObject:@(MABDLMonotonicNow()) forKey:self];
        }
        MABDLSafariScheduleFlush(YES);
    });
}

static void (*gOrigSFDidCancel)(id, SEL, id) = NULL;
static void MABDLSFDidCancel(id self, SEL _cmd, id arg) {
    if (gOrigSFDidCancel) gOrigSFDidCancel(self, _cmd, arg);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *ident = MABDLSafariID(self);
        if (!gSafariSilentIDs) gSafariSilentIDs = [NSMutableSet set];
        [gSafariSilentIDs addObject:ident];
        [gSafariActiveSeen removeObject:ident];
        [gSafariFinishWaitAt removeObjectForKey:self];
        MABDLSafariScheduleFlush(YES);
    });
}

static void (*gOrigSFCancel)(id, SEL) = NULL;
static void MABDLSFCancel(id self, SEL _cmd) {
    NSString *ident = MABDLSafariID(self);
    if (!gSafariSilentIDs) gSafariSilentIDs = [NSMutableSet set];
    [gSafariSilentIDs addObject:ident];
    [gSafariActiveSeen removeObject:ident];
    [gSafariFinishWaitAt removeObjectForKey:self];
    if (gOrigSFCancel) gOrigSFCancel(self, _cmd);
    dispatch_async(dispatch_get_main_queue(), ^{
        MABDLSafariScheduleFlush(YES);
    });
}

static void (*gOrigSFDidFail)(id, SEL, id, id) = NULL;
static void MABDLSFDidFail(id self, SEL _cmd, id dl, id err) {
    if (gOrigSFDidFail) gOrigSFDidFail(self, _cmd, dl, err);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *ident = MABDLSafariID(self);
        if (!gSafariSilentIDs) gSafariSilentIDs = [NSMutableSet set];
        [gSafariSilentIDs addObject:ident];
        [gSafariActiveSeen removeObject:ident];
        [gSafariFinishWaitAt removeObjectForKey:self];
        MABDLSafariScheduleFlush(YES);
    });
}

static void (*gOrigSFDidFailWK)(id, SEL, id, id, id) = NULL;
static void MABDLSFDidFailWK(id self, SEL _cmd, id dl, id err, id resumeData) {
    if (gOrigSFDidFailWK) gOrigSFDidFailWK(self, _cmd, dl, err, resumeData);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *ident = MABDLSafariID(self);
        if (!gSafariSilentIDs) gSafariSilentIDs = [NSMutableSet set];
        [gSafariSilentIDs addObject:ident];
        [gSafariActiveSeen removeObject:ident];
        [gSafariFinishWaitAt removeObjectForKey:self];
        MABDLSafariScheduleFlush(YES);
    });
}

// ---- Files (com.apple.DocumentsApp) support ----
static void MABDLFilesTick(void) {
    static NSArray *written = nil; static CFTimeInterval writtenAt = 0;
    if (!MABDLWatchIsOn()) {
        written = nil;
        unlink(MABDLPlistPath().fileSystemRepresentation);
        if (gFilesTimer) { dispatch_source_cancel(gFilesTimer); gFilesTimer = nil; }
        return;
    }
    NSMutableArray<NSDictionary *> *items = [NSMutableArray array];
    for (NSProgress *pr in gFilesProgresses.allObjects) {
        if (![pr isKindOfClass:[NSProgress class]]) continue;
        if (pr.isCancelled || pr.isFinished) continue;
        NSURL *u = pr.userInfo[NSProgressFileURLKey];
        if (![u isKindOfClass:[NSURL class]] || !u.path.length) continue;
        if ([u.path rangeOfString:@"/Downloads" options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
        NSString *ident = [NSString stringWithFormat:@"files-%p", pr];
        int64_t total = pr.isIndeterminate ? -1 : pr.totalUnitCount;
        int64_t done = pr.completedUnitCount;
        double frac = pr.isIndeterminate ? -1.0 : pr.fractionCompleted;
        [items addObject:@{
            @"id": ident,
            @"h": @(MSBDDLHash40(ident.UTF8String)),
            @"src": @(MSBDDLSourceFiles),
            @"name": u.path.lastPathComponent ?: @"Copy",
            @"path": u.path,
            @"done": @(done),
            @"total": @(total),
            @"frac": @(frac),
            @"cancel": @(pr.isCancellable),
            @"state": @"active",
        }];
    }
    // (written when something moved, 1.9.5.2, and every 5 s as a sign of life: SpringBoard forgets a report after 15 s)
    CFTimeInterval now = MABDLMonotonicNow();
    if (![items isEqualToArray:written] || now - writtenAt >= 5.0) { MABDLWritePayload(items); written = [items copy]; writtenAt = now; }
    if (!items.count && gFilesTimer) {
        dispatch_source_cancel(gFilesTimer);
        gFilesTimer = nil;
    }
}

static void (*gOrigFPRegisterCopy)(id, SEL, id, id) = NULL;
static void MABDLFPRegisterCopy(id self, SEL _cmd, id progress, id itemID) {
    if (gOrigFPRegisterCopy) gOrigFPRegisterCopy(self, _cmd, progress, itemID);
    if (!MABDLWatchIsOn()) return;
    // Never message itemID (FPItemID *): nudge SpringBoard so its +addSubscriberForFileURL: attaches immediately,
    // and track progress if NSProgress carries a Downloads fileURL.
    notify_post(MSBD_DL_PROGRESS_NOTIFY);
    if (![progress isKindOfClass:[NSProgress class]]) return;
    NSProgress *pr = (NSProgress *)progress;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSURL *u = pr.userInfo[NSProgressFileURLKey];
        if ([u isKindOfClass:[NSURL class]] && u.path.length &&
            [u.path rangeOfString:@"/Downloads" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            if (!gFilesProgresses) gFilesProgresses = [NSHashTable weakObjectsHashTable];
            [gFilesProgresses addObject:pr];
            MABDLFilesTick();
            if (!gFilesTimer && gFilesProgresses.count > 0) {
                gFilesTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
                dispatch_source_set_timer(gFilesTimer, dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), 250 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
                dispatch_source_set_event_handler(gFilesTimer, ^{ MABDLFilesTick(); });
                dispatch_resume(gFilesTimer);
            }
        }
    });
}

// ---- 4-Slot Cancel Ring Receiver ----
static void MABDLRegisterCancelReceiver(void) {
    static int slotTokens[MSBD_DL_CANCEL_SLOTS] = { NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID };
    static uint16_t seenSeq[MSBD_DL_CANCEL_SLOTS] = { 0, 0, 0, 0 };
    for (int i = 0; i < MSBD_DL_CANCEL_SLOTS; i++) {
        char name[96];
        snprintf(name, sizeof(name), MSBD_DL_CANCEL_SLOT_FMT, i);
        if (notify_register_check(name, &slotTokens[i]) == NOTIFY_STATUS_OK) {
            uint64_t initWord = 0;
            notify_get_state(slotTokens[i], &initWord);
            uint16_t s0 = 0;
            MSBDDLUnpackCancelWord(initWord, &s0, NULL, NULL);
            seenSeq[i] = s0;
        } else {
            slotTokens[i] = NOTIFY_TOKEN_INVALID;
        }
    }

    static int wakeToken = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_DL_CANCEL_NOTIFY, &wakeToken, dispatch_get_main_queue(), ^(int t) {
        for (int i = 0; i < MSBD_DL_CANCEL_SLOTS; i++) {
            if (slotTokens[i] == NOTIFY_TOKEN_INVALID) continue;
            uint64_t word = 0;
            if (notify_get_state(slotTokens[i], &word) != NOTIFY_STATUS_OK || word == 0) continue;
            uint16_t seq = 0; int src = 0; uint64_t h40 = 0;
            MSBDDLUnpackCancelWord(word, &seq, &src, &h40);
            if (!seq || seq == seenSeq[i]) continue;
            seenSeq[i] = seq;

            if (gMABDLMode == 1 && src == MSBDDLSourceSafari) {
                NSMutableOrderedSet *all = [NSMutableOrderedSet orderedSet];
                Class mgrCls = objc_getClass("_SFDownloadManager");
                SEL sharedSel = sel_registerName("sharedManager");
                if (mgrCls && [(id)mgrCls respondsToSelector:sharedSel]) {
                    id mgr = ((id (*)(id, SEL))objc_msgSend)((id)mgrCls, sharedSel);
                    id list = MABDLCallObj(mgr, sel_registerName("downloads"));
                    if ([list isKindOfClass:[NSArray class]]) [all addObjectsFromArray:(NSArray *)list];
                }
                for (id dl in gSafariObserved.allObjects) [all addObject:dl];
                SEL cancelSel = sel_registerName("cancel");
                for (id dl in all) {
                    NSString *ident = MABDLSafariID(dl);
                    if (MSBDDLHash40(ident.UTF8String) == h40 && MABDLHasMethod(object_getClass(dl), cancelSel, "v16@0:8")) {
                        if (!gSafariSilentIDs) gSafariSilentIDs = [NSMutableSet set];
                        [gSafariSilentIDs addObject:ident];
                        [gSafariActiveSeen removeObject:ident];
                        [gSafariFinishWaitAt removeObjectForKey:dl];
                        @try { ((void (*)(id, SEL))objc_msgSend)(dl, cancelSel); } @catch (id e) {}
                        SEL rmSel = sel_registerName("removeDataAndPlaceholderFromDisk");
                        if (MABDLHasMethod(object_getClass(dl), rmSel, "v16@0:8")) {
                            @try { ((void (*)(id, SEL))objc_msgSend)(dl, rmSel); } @catch (id e) {}
                        }
                        MABDLSafariScheduleFlush(YES);
                        break;
                    }
                }
            } else if (gMABDLMode == 2 && src == MSBDDLSourceFiles) {
                for (NSProgress *pr in gFilesProgresses.allObjects) {
                    NSString *ident = [NSString stringWithFormat:@"files-%p", pr];
                    if (MSBDDLHash40(ident.UTF8String) == h40 && pr.isCancellable && !pr.isCancelled) {
                        @try { [pr cancel]; } @catch (id e) {}
                        MABDLFilesTick();
                        break;
                    }
                }
            }
        }
    });
}

static void MABDLInstallSafariHooks(void) {
    Class dlCls = objc_getClass("_SFDownload");
    if (!dlCls) return;
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;

    SEL sFin = sel_registerName("_downloadDidFinish:");
    if (!MABDLHasMethod(dlCls, sFin, "v24@0:8@16")) sFin = sel_registerName("downloadDidFinish:");
    if (MABDLHasMethod(dlCls, sFin, "v24@0:8@16")) {
        Method m = class_getInstanceMethod(dlCls, sFin);
        gOrigSFDidFinish = (void (*)(id, SEL, id))method_setImplementation(m, (IMP)MABDLSFDidFinish);
    }
    SEL sCan = sel_registerName("_downloadDidCancel:");
    if (MABDLHasMethod(dlCls, sCan, "v24@0:8@16")) {
        Method m = class_getInstanceMethod(dlCls, sCan);
        gOrigSFDidCancel = (void (*)(id, SEL, id))method_setImplementation(m, (IMP)MABDLSFDidCancel);
    }
    SEL sUsrCan = sel_registerName("cancel");
    if (MABDLHasMethod(dlCls, sUsrCan, "v16@0:8")) {
        Method m = class_getInstanceMethod(dlCls, sUsrCan);
        gOrigSFCancel = (void (*)(id, SEL))method_setImplementation(m, (IMP)MABDLSFCancel);
    }
    SEL sFail = sel_registerName("_download:didFailWithError:");
    if (MABDLHasMethod(dlCls, sFail, "v32@0:8@16@24")) {
        Method m = class_getInstanceMethod(dlCls, sFail);
        gOrigSFDidFail = (void (*)(id, SEL, id, id))method_setImplementation(m, (IMP)MABDLSFDidFail);
    } else {
        SEL sFailWK = sel_registerName("download:didFailWithError:resumeData:");
        if (MABDLHasMethod(dlCls, sFailWK, "v40@0:8@16@24@32")) {
            Method m = class_getInstanceMethod(dlCls, sFailWK);
            gOrigSFDidFailWK = (void (*)(id, SEL, id, id, id))method_setImplementation(m, (IMP)MABDLSFDidFailWK);
        }
    }

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSArray<NSString *> *immNotes = @[@"_SFDownloadDidStartNotification", @"_SFDownloadDidStopNotification", @"_SFDownloadDidChangeCompletedURLNotification"];
    for (NSString *n in immNotes) {
        [nc addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            if ([note.name isEqualToString:@"_SFDownloadDidChangeCompletedURLNotification"] && note.object) {
                NSURL *cu = MABDLCallObj(note.object, sel_registerName("completedFileURL"));
                if ([cu isKindOfClass:[NSURL class]] && cu.path.length) {
                    [gSafariFinishWaitAt removeObjectForKey:note.object];
                    MABDLSafariRecordDone(note.object, cu);
                }
            }
            // (resumed after it failed or was stopped: it counts again. Once on the silent list it stayed there, with no progress and no bounce, 649)
            if ([note.name isEqualToString:@"_SFDownloadDidStartNotification"] && note.object) [gSafariSilentIDs removeObject:MABDLSafariID(note.object)];
            MABDLSafariNoteObject(note.object, YES);
        }];
    }
    [nc addObserverForName:@"_SFDownloadDidChangeNotification" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        MABDLSafariNoteObject(note.object, NO);
    }];
    [nc addObserverForName:@"_SFDownloadsDidChangeNotification" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        MABDLSafariScheduleFlush(NO);
    }];
}

static void MABDLInstallFilesHooks(void) {
    Class fpCls = objc_getClass("FPProgressManager");
    if (!fpCls) return;
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;
    SEL regSel = sel_registerName("registerCopyProgress:forItemID:");
    if (MABDLHasMethod(fpCls, regSel, "v32@0:8@16@24")) {
        Method m = class_getInstanceMethod(fpCls, regSel);
        gOrigFPRegisterCopy = (void (*)(id, SEL, id, id))method_setImplementation(m, (IMP)MABDLFPRegisterCopy);
    }
}

static void MABDownloadBridgeStartOnMain(int mode) {
    gMABDLMode = mode;
    unlink(MABDLPlistPath().fileSystemRepresentation);
    MABDLRegisterCancelReceiver();
    if (mode == 1) {
        MABDLInstallSafariHooks();
        if (!objc_getClass("_SFDownload")) {
            [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (objc_getClass("_SFDownload")) MABDLInstallSafariHooks();
            }];
        }
    } else if (mode == 2) {
        MABDLInstallFilesHooks();
        if (!objc_getClass("FPProgressManager")) {
            [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (objc_getClass("FPProgressManager")) MABDLInstallFilesHooks();
            }];
        }
    }
}

__attribute__((constructor)) static void MABDownloadBridgeInit(void) {
    CFBundleRef mainBundle = CFBundleGetMainBundle();
    if (!mainBundle) return;
    CFStringRef bidRef = CFBundleGetIdentifier(mainBundle);
    if (!bidRef) return;
    char bid[128] = "";
    if (!CFStringGetCString(bidRef, bid, sizeof(bid), kCFStringEncodingUTF8)) return;
    int mode = 0;
    if (strcmp(bid, "com.apple.mobilesafari") == 0 || strcmp(bid, "com.apple.SafariViewService") == 0) mode = 1;
    else if (strcmp(bid, "com.apple.DocumentsApp") == 0) mode = 2;
    if (!mode) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        MABDownloadBridgeStartOnMain(mode);
    });
}
