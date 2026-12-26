// DownloadProgress.h -- (1.8.9.3) live download progress on the Dock's Downloads stack icon, active & temporary stack rows,
// macOS 'x' cancel button, and completion stack bounce across Safari, our Finder, Files / NSProgress, and unknown vnode writers.
// Included by dock/Downloads.m after DMSearchIndex. Zero timers, zero XPC subscribers, and 0.0% CPU at rest when idle.

#include <copyfile.h>
#include <fcntl.h>
#include <signal.h>
#include <stdatomic.h>
#include <os/lock.h>
#include "../common/DownloadProgressRule.h"
#include "../common/DockBounce.h"

extern BOOL DMEditProxiesOn(UIView *platter);
extern void DMDockItemPictureChanged(UIView *icon);

@class DMDownloadsIconView;
@interface DMDownloadsPanelStub : NSObject
+ (instancetype)shared;
- (BOOL)isOpen;
- (UIWindow *)hostWindow;
- (UIView *)panel;
- (void)activeDownloadsDidChange:(BOOL)completedChanged;
@end

@interface DMDownloadActiveEntry : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic) int source;               // MSBDDLSourceKind
@property (nonatomic, copy) NSString *sourceLabel;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *folderPath;
@property (nonatomic, copy) NSString *destPath;
@property (nonatomic) BOOL chosenSource;
@property (nonatomic) BOOL cancellable;
@property (nonatomic) BOOL indeterminate;
@property (nonatomic) int64_t completedBytes;
@property (nonatomic) int64_t totalBytes;
@property (nonatomic) double fraction;
@property (nonatomic) uint64_t hash40;
@property (nonatomic, strong) NSDate *startedAt;
@property (nonatomic, weak) NSProgress *nsProgress;
@end
@implementation DMDownloadActiveEntry
@end

@interface DMDownloadVnodeFile : NSObject
@property (nonatomic, copy) NSString *rawPath;
@property (nonatomic, copy) NSString *folderPath;
@property (nonatomic, copy) NSString *sourceLabel;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) BOOL chosenSource;
@property (nonatomic) BOOL isPartial;
@property (nonatomic) BOOL existedAtBaseline;
@property (nonatomic) int64_t baselineSize;
@property (nonatomic) int64_t currentSize;
@property (nonatomic) int growthCount;
@property (nonatomic) double firstSeenAt;
@property (nonatomic) double lastGrowthAt;
@property (nonatomic, strong) NSDate *startedDate;
@property (nonatomic, strong) dispatch_source_t fileSource;
@end
@implementation DMDownloadVnodeFile
@end

// ---- Shared thread-safe state ----
static os_unfair_lock gDLStateLock = OS_UNFAIR_LOCK_INIT;
static NSArray<NSString *> *gDLWatchedFolderPaths = nil;              // normalized folder paths guarded by gDLStateLock
static NSMutableDictionary<NSNumber *, NSValue *> *gDLFinderCancelPtrs = nil;   // @(hash40) -> NSValue(_Atomic int *), guarded by gDLStateLock
static NSMutableDictionary<NSNumber *, NSDictionary *> *gDLFinderTasks = nil;   // @(hash40) -> snapshot dict, guarded by gDLStateLock
static NSMutableSet<NSString *> *gDLICloudActiveNames = nil;          // active ubiquitous filenames, guarded by gDLStateLock
static NSMutableSet<NSProgress *> *gDLPublishedProgresses = nil;      // live NSProgress from +addSubscriberForFileURL:, guarded by gDLStateLock

// Main-thread snapshots & views
static NSArray<DMDownloadActiveEntry *> *gDLMainActiveEntries = nil;
static NSSet<NSString *> *gDLMainActivePaths = nil;
static MSBDDLIconBarState gDLMainIconState = { 0, 0, 0.0, 0 };
static NSHashTable<DMDownloadsIconView *> *gDLIconViews = nil;
static double gDLLastBounceAt = 0.0;

// Serial background engine state (gDLQueue only)
static dispatch_queue_t gDLQueue = nil;
static BOOL gDLWatchWanted = YES;
static NSMutableDictionary<NSString *, dispatch_source_t> *gDLDirWatches = nil;
static NSMutableDictionary<NSString *, NSDictionary *> *gDLFolderMeta = nil;     // normFolder -> @{ @"name": srcName, @"chosen": @BOOL }
static NSMutableDictionary<NSString *, NSMutableDictionary<NSNumber *, NSNumber *> *> *gDLFolderBaselines = nil; // normFolder -> { inodeKey -> @(size) }
static NSMutableDictionary<NSString *, DMDownloadVnodeFile *> *gDLVnodeActive = nil; // rawPath -> DMDownloadVnodeFile
static NSMutableDictionary<NSString *, NSString *> *gDLAppContainers = nil;      // bundleID -> container path
static NSMutableDictionary<NSString *, NSDictionary *> *gDLBridgeActive = nil;   // taskKey -> dict
static NSMutableDictionary<NSString *, NSNumber *> *gDLHandledDoneIDs = nil;     // doneID -> @(CACurrentMediaTime)
static NSMutableDictionary<NSString *, NSNumber *> *gDLRecentCompletedStems = nil; // lowercase stem -> @(CACurrentMediaTime)
static NSMutableDictionary<NSString *, NSNumber *> *gDLRecentlyCancelledPaths = nil; // normPath -> @(CACurrentMediaTime) while publisher unlinks
static NSMutableArray *gDLProgressSubscriberTokens = nil;                        // tokens from +addSubscriberForFileURL:
static dispatch_source_t gDLSampleTimer = nil;
static MSBDDLWaveState gDLWave = { 0, 0.0, 0 };
static BOOL gDLPendingCancelClear = NO;

static NSString *DMDLNormPath(NSString *p) {
    if (!p.length) return @"";
    NSString *s = [p stringByStandardizingPath];
    if ([s hasPrefix:@"/private/var/"]) s = [s substringFromIndex:8];
    while (s.length > 1 && [s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    return s;
}

static uint64_t DMDLInodeKey(const struct stat *st) {
    return (((uint64_t)(uint32_t)st->st_dev) << 32) ^ (uint64_t)st->st_ino;
}

static NSString *DMDLOnMyIPadDownloadsPath(void) {
    static NSString *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *root = @"/var/mobile/Containers/Shared/AppGroup";
        for (NSString *uuid in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil]) {
            NSString *dir = [root stringByAppendingPathComponent:uuid];
            NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
            if ([meta[@"MCMMetadataIdentifier"] isEqual:@"group.com.apple.FileProvider.LocalStorage"]) {
                cached = [[dir stringByAppendingPathComponent:@"File Provider Storage"] stringByAppendingPathComponent:@"Downloads"];
                break;
            }
        }
    });
    return cached;
}

static dispatch_queue_t DMDLEngineQueue(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gDLQueue = dispatch_queue_create("com.besiktasliseba.dockmagnification.dlprogress", DISPATCH_QUEUE_SERIAL);
        dispatch_set_target_queue(gDLQueue, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    });
    return gDLQueue;
}

static void DMDLPublishWatchState(BOOL on) {
    static int tok = NOTIFY_TOKEN_INVALID;
    static int last = -1;
    int val = on ? 1 : 2;
    if (val == last && tok != NOTIFY_TOKEN_INVALID) return;
    if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_DL_WATCH_NOTIFY, &tok) != NOTIFY_STATUS_OK) {
        tok = NOTIFY_TOKEN_INVALID;
        return;
    }
    last = val;
    notify_set_state(tok, (uint64_t)val);
    notify_post(MSBD_DL_WATCH_NOTIFY);
}

// Forward declarations inside DownloadProgress.h
static void DMDLQueueEvaluate(NSString *reason);
static void DMDLStartSampleTimerIfNeeded(void);
static void DMDLAttachSubscribersOnQueue(void);
static void DMDLDetachSubscribersOnQueue(void);
static void DMDLApplyMainState(NSArray<DMDownloadActiveEntry *> *entries, NSSet<NSString *> *activePaths, MSBDDLIconBarState bar, BOOL triggerBounce, BOOL refreshPanel);

// ---- 4-Slot Cancel Ring Sender (SpringBoard -> Safari / Files / Finder / NSProgress) ----
static void DMDLSendCancelForEntry(DMDownloadActiveEntry *entry) {
    if (!entry || !entry.cancellable) return;
    DM_FEATURE_MARK("downloads-cancel");
    DMLog([NSString stringWithFormat:@"[downloads] cancel requested for %@ (source %d)", entry.displayName ?: @"item", entry.source]);

    // 1. Direct NSProgress subscriber object (Files / iCloud / AirDrop)
    NSProgress *pr = entry.nsProgress;
    if (pr) {
        @try { if (pr.isCancellable && !pr.isCancelled) [pr cancel]; } @catch (id e) {}
    }

    // 2. In-process Finder transfer cancel flag
    if (entry.source == MSBDDLSourceFinder) {
        os_unfair_lock_lock(&gDLStateLock);
        NSValue *ptrVal = gDLFinderCancelPtrs[@(entry.hash40)];
        _Atomic int *flagPtr = ptrVal ? (_Atomic int *)[ptrVal pointerValue] : NULL;
        if (flagPtr) atomic_store(flagPtr, 1);
        [gDLFinderTasks removeObjectForKey:@(entry.hash40)];
        os_unfair_lock_unlock(&gDLStateLock);
    }

    // 3. Cross-process 4-slot notify ring for Safari / Files app bridge
    if (entry.source == MSBDDLSourceSafari || entry.source == MSBDDLSourceFiles) {
        static int slotTokens[MSBD_DL_CANCEL_SLOTS] = { NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID, NOTIFY_TOKEN_INVALID };
        static uint16_t nextSeq = 1;
        static int nextSlot = 0;
        if (slotTokens[nextSlot] == NOTIFY_TOKEN_INVALID) {
            char name[96];
            snprintf(name, sizeof(name), MSBD_DL_CANCEL_SLOT_FMT, nextSlot);
            if (notify_register_check(name, &slotTokens[nextSlot]) != NOTIFY_STATUS_OK) slotTokens[nextSlot] = NOTIFY_TOKEN_INVALID;
        }
        if (slotTokens[nextSlot] != NOTIFY_TOKEN_INVALID) {
            if (nextSeq == 0) nextSeq = 1;
            uint64_t word = MSBDDLPackCancelWord(nextSeq++, entry.source, entry.hash40);
            notify_set_state(slotTokens[nextSlot], word);
            notify_post(MSBD_DL_CANCEL_NOTIFY);
        }
        nextSlot = (nextSlot + 1) % MSBD_DL_CANCEL_SLOTS;
    }

    uint64_t h40 = entry.hash40;
    NSString *entryKey = entry.key;
    NSString *cancelPath = entry.destPath.length ? DMDLNormPath(entry.destPath) : nil;
    NSString *dispName = entry.displayName;
    int entrySrc = entry.source;
    int64_t entryTotal = entry.totalBytes;
    os_unfair_lock_lock(&gDLStateLock);
    NSArray<NSString *> *watchedFolders = [gDLWatchedFolderPaths copy];
    os_unfair_lock_unlock(&gDLStateLock);
    NSMutableOrderedSet<NSString *> *cancelPaths = [NSMutableOrderedSet orderedSet];
    if (cancelPath.length) {
        [cancelPaths addObject:cancelPath];
        if (entrySrc == MSBDDLSourceSafari && ![cancelPath.lowercaseString hasSuffix:@".download"]) {
            [cancelPaths addObject:[cancelPath stringByAppendingString:@".download"]];
        }
    }
    if (entrySrc == MSBDDLSourceSafari && dispName.length) {
        NSString *phName = [dispName.lowercaseString hasSuffix:@".download"] ? dispName : [dispName stringByAppendingString:@".download"];
        for (NSString *f in watchedFolders) {
            if (f.length) [cancelPaths addObject:DMDLNormPath([f stringByAppendingPathComponent:phName])];
        }
    }
    NSArray<NSString *> *pathsToClean = [cancelPaths array];
    dispatch_async(DMDLEngineQueue(), ^{
        if (entryKey.length) [gDLBridgeActive removeObjectForKey:entryKey];
        if (pathsToClean.count) {
            if (!gDLRecentlyCancelledPaths) gDLRecentlyCancelledPaths = [NSMutableDictionary dictionary];
            CFTimeInterval cAt = CACurrentMediaTime();
            for (NSString *cp in pathsToClean) {
                gDLRecentlyCancelledPaths[cp] = @(cAt);
                DMDownloadVnodeFile *vf = gDLVnodeActive[cp];
                if (vf) {
                    if (vf.fileSource) dispatch_source_cancel(vf.fileSource);
                    [gDLVnodeActive removeObjectForKey:cp];
                }
            }
            if (entrySrc == MSBDDLSourceSafari) {
                void (^cleanPlaceholders)(void) = ^{
                    for (NSString *cp in pathsToClean) {
                        struct stat st;
                        if (lstat(cp.fileSystemRepresentation, &st) != 0) continue;
                        NSString *dir = cp.stringByDeletingLastPathComponent;
                        BOOL inBase = gDLFolderBaselines[dir][@(DMDLInodeKey(&st))] != nil;
                        if (MSBDDLMayUnlinkCancelledPlaceholder(S_ISREG(st.st_mode) ? 1 : 0, (int64_t)st.st_size, inBase ? 1 : 0, cp.lastPathComponent.UTF8String)) {
                            unlink(cp.fileSystemRepresentation);
                        }
                    }
                };
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), DMDLEngineQueue(), cleanPlaceholders);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.20 * NSEC_PER_SEC)), DMDLEngineQueue(), cleanPlaceholders);
            }
        }
        MSBDDLWaveNoteTaskEnded(&gDLWave, entryTotal, /*wasCancelled=*/1);
        gDLPendingCancelClear = YES;
        (void)h40;
        DMDLQueueEvaluate(@"user cancelled download");
    });
}

// ---- Finder C Entrypoints (looked up via dlsym from statusbar/Finder.h) ----
__attribute__((visibility("default"))) int MSBDDownloadsIsWatchedPath(const char *path) {
    if (!path || !path[0]) return 0;
    NSString *norm = DMDLNormPath([NSString stringWithUTF8String:path]);
    if (!norm.length) return 0;
    os_unfair_lock_lock(&gDLStateLock);
    NSArray<NSString *> *folders = gDLWatchedFolderPaths;
    os_unfair_lock_unlock(&gDLStateLock);
    for (NSString *f in folders) {
        if ([norm isEqualToString:f]) return 1;
        if (norm.length > f.length && [norm hasPrefix:f] && [norm characterAtIndex:f.length] == '/') return 1;
    }
    return 0;
}

__attribute__((visibility("default"))) uint64_t MSBDDownloadsFinderBegin(const char *displayName, const char *destFolder, const char *destPath, int64_t totalBytes, _Atomic int *cancelFlagPtr) {
    static _Atomic uint32_t seq = 1;
    uint32_t n = atomic_fetch_add(&seq, 1);
    NSString *name = (displayName ? [NSString stringWithUTF8String:displayName] : nil) ?: @"Copy";
    NSString *folder = destFolder ? DMDLNormPath([NSString stringWithUTF8String:destFolder]) : @"";
    NSString *dpath = destPath ? DMDLNormPath([NSString stringWithUTF8String:destPath]) : @"";
    NSString *idStr = [NSString stringWithFormat:@"finder-%u-%@", n, name];
    uint64_t h40 = MSBDDLHash40(idStr.UTF8String);

    os_unfair_lock_lock(&gDLStateLock);
    if (!gDLFinderCancelPtrs) gDLFinderCancelPtrs = [NSMutableDictionary dictionary];
    if (!gDLFinderTasks) gDLFinderTasks = [NSMutableDictionary dictionary];
    if (cancelFlagPtr) gDLFinderCancelPtrs[@(h40)] = [NSValue valueWithPointer:cancelFlagPtr];
    gDLFinderTasks[@(h40)] = @{
        @"id": idStr,
        @"h": @(h40),
        @"name": name,
        @"folder": folder,
        @"path": dpath,
        @"done": @(0LL),
        @"total": @(totalBytes),
        @"start": [NSDate date],
    };
    os_unfair_lock_unlock(&gDLStateLock);

    dispatch_async(DMDLEngineQueue(), ^{
        DMDLQueueEvaluate(@"Finder transfer began");
    });
    return h40;
}

__attribute__((visibility("default"))) void MSBDDownloadsFinderUpdate(uint64_t hash40, int64_t completedBytes, int64_t totalBytes) {
    if (!hash40) return;
    os_unfair_lock_lock(&gDLStateLock);
    NSDictionary *cur = gDLFinderTasks[@(hash40)];
    if (cur) {
        NSMutableDictionary *m = [cur mutableCopy];
        m[@"done"] = @(completedBytes);
        if (totalBytes > 0) m[@"total"] = @(totalBytes);
        gDLFinderTasks[@(hash40)] = m;
    }
    os_unfair_lock_unlock(&gDLStateLock);

    static _Atomic double lastWake = 0;
    double now = CACurrentMediaTime();
    double prev = atomic_load(&lastWake);
    if (now - prev >= 0.08) {
        atomic_store(&lastWake, now);
        dispatch_async(DMDLEngineQueue(), ^{
            DMDLQueueEvaluate(@"Finder transfer progress");
        });
    }
}

__attribute__((visibility("default"))) void MSBDDownloadsFinderEnd(uint64_t hash40, int status, const char *finalPath) {
    if (!hash40) return;
    int64_t total = 0;
    NSString *name = nil;
    os_unfair_lock_lock(&gDLStateLock);
    NSDictionary *cur = gDLFinderTasks[@(hash40)];
    if (cur) {
        total = [cur[@"total"] longLongValue];
        name = cur[@"name"];
        [gDLFinderTasks removeObjectForKey:@(hash40)];
    }
    // Synchronously detach caller's stack/block pointer BEFORE returning so it can never dangle!
    [gDLFinderCancelPtrs removeObjectForKey:@(hash40)];
    os_unfair_lock_unlock(&gDLStateLock);

    NSString *fPath = finalPath ? DMDLNormPath([NSString stringWithUTF8String:finalPath]) : @"";
    dispatch_async(DMDLEngineQueue(), ^{
        if (status == 0) {
            MSBDDLWaveNoteTaskEnded(&gDLWave, total, /*wasCancelled=*/0);
            NSString *stem = MSBDDLStemOf(name);
            if (stem) {
                if (!gDLRecentCompletedStems) gDLRecentCompletedStems = [NSMutableDictionary dictionary];
                gDLRecentCompletedStems[stem] = @(CACurrentMediaTime());
            }
            if (fPath.length) {
                struct stat st;
                if (lstat(fPath.fileSystemRepresentation, &st) == 0) {
                    NSString *dir = fPath.stringByDeletingLastPathComponent;
                    if (!gDLFolderBaselines[dir]) gDLFolderBaselines[dir] = [NSMutableDictionary dictionary];
                    gDLFolderBaselines[dir][@(DMDLInodeKey(&st))] = @((long long)st.st_size);
                }
                DMDownloadVnodeFile *vf = gDLVnodeActive[fPath];
                if (vf) {
                    if (vf.fileSource) dispatch_source_cancel(vf.fileSource);
                    [gDLVnodeActive removeObjectForKey:fPath];
                }
            }
            DMDLQueueEvaluate(@"Finder transfer finished");
            // Ensure bounce + panel refresh even on sub-millisecond APFS clonefile!
            dispatch_async(dispatch_get_main_queue(), ^{
                DMDLApplyMainState(gDLMainActiveEntries ?: @[], gDLMainActivePaths ?: [NSSet set], gDLMainIconState, /*triggerBounce=*/YES, /*refreshPanel=*/YES);
            });
        } else {
            MSBDDLWaveNoteTaskEnded(&gDLWave, total, /*wasCancelled=*/1);
            gDLPendingCancelClear = YES;
            DMDLQueueEvaluate(@"Finder transfer cancelled/failed");
        }
    });
}

__attribute__((visibility("default"))) void MSBDDownloadsNoteICloudStart(const char *ubiquitousPath) {
    if (!ubiquitousPath || !ubiquitousPath[0]) return;
    NSString *p = [NSString stringWithUTF8String:ubiquitousPath];
    NSString *base = p.lastPathComponent;
    if (!base.length) return;
    os_unfair_lock_lock(&gDLStateLock);
    if (!gDLICloudActiveNames) gDLICloudActiveNames = [NSMutableSet set];
    [gDLICloudActiveNames addObject:base];
    [gDLICloudActiveNames addObject:[NSString stringWithFormat:@".%@.icloud", base]];
    os_unfair_lock_unlock(&gDLStateLock);
    dispatch_async(DMDLEngineQueue(), ^{
        DMDLAttachSubscribersOnQueue();
        DMDLQueueEvaluate(@"Finder iCloud download started");
    });
}

// ---- Demand-Driven Zero-KVO NSProgress Subscriber (gDLQueue) ----
static void DMDLAttachSubscribersOnQueue(void) {
    if (!gDLWatchWanted || !gDLFolderMeta.count) return;
    if (gDLProgressSubscriberTokens.count > 0) return;
    SEL addSel = sel_registerName("addSubscriberForFileURL:withPublishingHandler:");
    if (![[NSProgress class] respondsToSelector:addSel]) return;
    if (!gDLProgressSubscriberTokens) gDLProgressSubscriberTokens = [NSMutableArray array];

    typedef id (^UnpubBlock)(void);
    typedef UnpubBlock (^PubBlock)(NSProgress *pr);

    for (NSString *folder in gDLFolderMeta.allKeys) {
        NSURL *dirURL = [NSURL fileURLWithPath:folder isDirectory:YES];
        PubBlock pub = ^UnpubBlock(NSProgress *pr) {
            if (![pr isKindOfClass:[NSProgress class]]) return [^{} copy];
            os_unfair_lock_lock(&gDLStateLock);
            if (!gDLPublishedProgresses) gDLPublishedProgresses = [NSMutableSet set];
            [gDLPublishedProgresses addObject:pr];
            os_unfair_lock_unlock(&gDLStateLock);
            dispatch_async(DMDLEngineQueue(), ^{
                DMDLQueueEvaluate(@"NSProgress published");
            });
            return [^{
                os_unfair_lock_lock(&gDLStateLock);
                [gDLPublishedProgresses removeObject:pr];
                os_unfair_lock_unlock(&gDLStateLock);
                dispatch_async(DMDLEngineQueue(), ^{
                    DMDLQueueEvaluate(@"NSProgress unpublished");
                });
            } copy];
        };
        @try {
            id tok = ((id (*)(id, SEL, id, id))objc_msgSend)([NSProgress class], addSel, dirURL, pub);
            if (tok) [gDLProgressSubscriberTokens addObject:tok];
        } @catch (id e) {}
    }
}

static void DMDLDetachSubscribersOnQueue(void) {
    if (!gDLProgressSubscriberTokens.count) return;
    SEL remSel = sel_registerName("removeSubscriber:");
    if ([[NSProgress class] respondsToSelector:remSel]) {
        for (id tok in gDLProgressSubscriberTokens) {
            @try { ((void (*)(id, SEL, id))objc_msgSend)([NSProgress class], remSel, tok); } @catch (id e) {}
        }
    }
    [gDLProgressSubscriberTokens removeAllObjects];
    os_unfair_lock_lock(&gDLStateLock);
    [gDLPublishedProgresses removeAllObjects];
    os_unfair_lock_unlock(&gDLStateLock);
}

// ---- Reading Safari / Files App-Container Plists Off Main Thread (gDLQueue) ----
static void DMDLReadBridgePlistsOnQueue(BOOL *completedEdgeOut, BOOL *chosenCompletedOut) {
    if (!gDLAppContainers) gDLAppContainers = [NSMutableDictionary dictionary];
    if (!gDLBridgeActive) gDLBridgeActive = [NSMutableDictionary dictionary];
    if (!gDLHandledDoneIDs) gDLHandledDoneIDs = [NSMutableDictionary dictionary];

    CFTimeInterval nowMono = CACurrentMediaTime();
    double nowWall = [[NSDate date] timeIntervalSince1970];

    // Prune old handled done IDs
    for (NSString *k in [gDLHandledDoneIDs.allKeys copy]) {
        if (nowMono - [gDLHandledDoneIDs[k] doubleValue] > 15.0) [gDLHandledDoneIDs removeObjectForKey:k];
    }
    for (NSString *k in [gDLRecentCompletedStems.allKeys copy]) {
        if (nowMono - [gDLRecentCompletedStems[k] doubleValue] > MSBD_DL_DEDUP_BOUNCE_SEC) [gDLRecentCompletedStems removeObjectForKey:k];
    }

#if DEBUG
    NSString *dbgFolder = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (dbgFolder.length) {
        [gDLBridgeActive removeAllObjects];
        return;
    }
#endif

    // Check whether Safari is chosen in Settings > Dock > Downloads From
    BOOL safariChosen = YES;
    CFPropertyListRef sfPref = CFPreferencesCopyValue(CFSTR("downloadsSafari"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (sfPref) {
        if (CFGetTypeID(sfPref) == CFBooleanGetTypeID()) safariChosen = CFBooleanGetValue(sfPref);
        CFRelease(sfPref);
    }

    NSMutableDictionary<NSString *, NSDictionary *> *nextActive = [NSMutableDictionary dictionary];
    NSArray<NSString *> *bundles = @[@"com.apple.mobilesafari", @"com.apple.SafariViewService", @"com.apple.DocumentsApp"];

    for (NSString *bid in bundles) {
        NSString *container = gDLAppContainers[bid];
        if (!container.length) {
            container = DMDataContainer(bid).path;
            if (container.length) gDLAppContainers[bid] = container;
        }
        if (!container.length) continue;
        NSString *plistPath = [container stringByAppendingPathComponent:@MSBD_DL_PLIST_REL];
        struct stat st;
        if (stat(plistPath.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > 128 * 1024) {
            continue;
        }
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:plistPath];
        if (![d isKindOfClass:[NSDictionary class]]) {
            [gDLAppContainers removeObjectForKey:bid];
            continue;
        }
        pid_t pid = [d[@"p"] isKindOfClass:[NSNumber class]] ? (pid_t)[d[@"p"] intValue] : 0;
        double ts = [d[@"t"] isKindOfClass:[NSNumber class]] ? [d[@"t"] doubleValue] : 0;
        // Dead process or stale heartbeat -> unlink / ignore so no stuck bar is ever possible!
        if (pid <= 1 || (kill(pid, 0) != 0 && errno == ESRCH) || (ts > 0 && (nowWall - ts) > MSBD_DL_REPORTER_STALE_SEC)) {
            unlink(plistPath.fileSystemRepresentation);
            continue;
        }
        NSArray *items = [d[@"items"] isKindOfClass:[NSArray class]] ? d[@"items"] : nil;
        for (NSDictionary *it in items) {
            if (![it isKindOfClass:[NSDictionary class]]) continue;
            NSString *ident = [it[@"id"] isKindOfClass:[NSString class]] ? it[@"id"] : nil;
            NSString *state = [it[@"state"] isKindOfClass:[NSString class]] ? it[@"state"] : @"";
            NSString *name = [it[@"name"] isKindOfClass:[NSString class]] ? it[@"name"] : @"Download";
            NSString *path = [it[@"path"] isKindOfClass:[NSString class]] ? DMDLNormPath(it[@"path"]) : @"";
            int src = [it[@"src"] isKindOfClass:[NSNumber class]] ? [it[@"src"] intValue] : MSBDDLSourceSafari;
            if (!ident.length) continue;

            NSString *key = [NSString stringWithFormat:@"%@:%@", bid, ident];
            if ([state isEqualToString:@"done"]) {
                if (!gDLHandledDoneIDs[key]) {
                    gDLHandledDoneIDs[key] = @(nowMono);
                    NSDictionary *prev = gDLBridgeActive[key];
                    int64_t prevTotal = prev ? [prev[@"total"] longLongValue] : 0;
                    MSBDDLWaveNoteTaskEnded(&gDLWave, prevTotal, /*wasCancelled=*/0);

                    if (!gDLRecentCompletedStems) gDLRecentCompletedStems = [NSMutableDictionary dictionary];
                    char normBuf[256];
                    const char *cleanC = name.UTF8String;
                    if (MSBDDLClassifyFilename(cleanC, /*allowICloudStub=*/1, normBuf, sizeof(normBuf), NULL) && normBuf[0]) cleanC = normBuf;
                    NSString *cleanName = (cleanC ? [NSString stringWithUTF8String:cleanC] : nil) ?: name;   // (a very long one, cut in the middle of a letter: as it came)
                    NSString *stem = MSBDDLStemOf(cleanName);
                    NSNumber *prevStemAt = stem ? gDLRecentCompletedStems[stem] : nil;
                    BOOL alreadyBounced = prevStemAt && (nowMono - prevStemAt.doubleValue) < 4.0;
                    if (stem) gDLRecentCompletedStems[stem] = @(nowMono);

                    if (path.length) {
                        struct stat fst;
                        if (lstat(path.fileSystemRepresentation, &fst) == 0) {
                            NSString *dir = path.stringByDeletingLastPathComponent;
                            if (!gDLFolderBaselines[dir]) gDLFolderBaselines[dir] = [NSMutableDictionary dictionary];
                            gDLFolderBaselines[dir][@(DMDLInodeKey(&fst))] = @((long long)fst.st_size);
                        }
                        DMDownloadVnodeFile *vf = gDLVnodeActive[path];
                        if (vf) {
                            if (vf.fileSource) dispatch_source_cancel(vf.fileSource);
                            [gDLVnodeActive removeObjectForKey:path];
                        }
                    }
                    if (!alreadyBounced) {
                        if (completedEdgeOut) *completedEdgeOut = YES;
                        if (chosenCompletedOut && (src != MSBDDLSourceSafari || safariChosen)) *chosenCompletedOut = YES;
                    }
                }
                continue;
            }
            if (![state isEqualToString:@"active"]) continue;

            NSDictionary *prev = gDLBridgeActive[key];
            NSDate *started = prev[@"started"] ?: [NSDate date];
            BOOL chosen = (src == MSBDDLSourceSafari) ? safariChosen : YES;
            nextActive[key] = @{
                @"key": key,
                @"src": @(src),
                @"srcLabel": (src == MSBDDLSourceFiles) ? @"Files" : @"Safari",
                @"name": name,
                @"path": path,
                @"folder": path.length ? path.stringByDeletingLastPathComponent : @"",
                @"done": [it[@"done"] isKindOfClass:[NSNumber class]] ? it[@"done"] : @(0LL),
                @"total": [it[@"total"] isKindOfClass:[NSNumber class]] ? it[@"total"] : @(-1LL),
                @"frac": [it[@"frac"] isKindOfClass:[NSNumber class]] ? it[@"frac"] : @(-1.0),
                @"cancel": @([it[@"cancel"] isKindOfClass:[NSNumber class]] ? [it[@"cancel"] boolValue] : YES),
                @"h": [it[@"h"] isKindOfClass:[NSNumber class]] ? it[@"h"] : @(MSBDDLHash40(ident.UTF8String)),
                @"chosen": @(chosen),
                @"started": started,
            };
        }
    }
    gDLBridgeActive = nextActive;
}

// ---- Per-File Vnode Helper on Active Unknown Streams (capped <= 8 fds, gDLQueue) ----
static void DMDLAttachFileVnodeIfRoom(DMDownloadVnodeFile *vf) {
    if (!vf || vf.fileSource) return;
    NSUInteger openCount = 0;
    for (DMDownloadVnodeFile *x in gDLVnodeActive.allValues) if (x.fileSource) openCount++;
    if (openCount >= 8) return;
    int fd = open(vf.rawPath.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) return;
    // (renamed or deleted only, 1.9.5.2: with WRITE, EXTEND and ATTRIB every piece the browser wrote started a whole evaluation; the 0.25 s sampler
    //  runs as long as such a file is watched and reads its size)
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd,
                                                   DISPATCH_VNODE_RENAME | DISPATCH_VNODE_DELETE,
                                                   DMDLEngineQueue());
    if (!src) { close(fd); return; }
    dispatch_source_set_event_handler(src, ^{
        DMDLQueueEvaluate(@"active file vnode event");
    });
    dispatch_source_set_cancel_handler(src, ^{
        close(fd);
    });
    vf.fileSource = src;
    dispatch_resume(src);
}

// ---- Scanning Watched Folders on gDLQueue ----
static void DMDLScanFolderBaselineOnQueue(NSString *folder) {
    if (!gDLFolderBaselines) gDLFolderBaselines = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSNumber *> *base = [NSMutableDictionary dictionary];
    DIR *d = opendir(folder.fileSystemRepresentation);
    if (d) {
        struct dirent *ent;
        while ((ent = readdir(d)) != NULL) {
            if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
            NSString *name = [NSString stringWithUTF8String:ent->d_name];
            if (!name.length) continue;
            NSString *full = [folder stringByAppendingPathComponent:name];
            struct stat st;
            if (lstat(full.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode)) {
                base[@(DMDLInodeKey(&st))] = @((long long)st.st_size);
            }
        }
        closedir(d);
    }
    gDLFolderBaselines[folder] = base;
}

static void DMDLUpdateVnodeFolderOnQueue(NSString *folder, NSDictionary *meta, CFTimeInterval now, BOOL *bounceOut, BOOL *panelRefreshOut) {
    if (!gDLVnodeActive) gDLVnodeActive = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSNumber *> *base = gDLFolderBaselines[folder];
    if (!base) {
        DMDLScanFolderBaselineOnQueue(folder);
        return;
    }

    NSString *srcLabel = meta[@"name"] ?: @"Downloads";
    BOOL chosen = [meta[@"chosen"] boolValue];

    os_unfair_lock_lock(&gDLStateLock);
    NSSet<NSString *> *icloudAllowed = [gDLICloudActiveNames copy];
    os_unfair_lock_unlock(&gDLStateLock);

    NSMutableSet<NSString *> *seenRawPaths = [NSMutableSet set];
    NSMutableSet<NSNumber *> *liveInodes = [NSMutableSet set];
    NSMutableArray<NSDictionary *> *candidates = [NSMutableArray array];
    DIR *d = opendir(folder.fileSystemRepresentation);
    if (d) {
        struct dirent *ent;
        while ((ent = readdir(d)) != NULL) {
            const char *cname = ent->d_name;
            if (strcmp(cname, ".") == 0 || strcmp(cname, "..") == 0) continue;
            NSString *rawName = [NSString stringWithUTF8String:cname];
            if (!rawName.length) continue;
            NSString *full = DMDLNormPath([folder stringByAppendingPathComponent:rawName]);
            struct stat st;
            if (lstat(full.fileSystemRepresentation, &st) != 0) continue;
            uint64_t inoKey = DMDLInodeKey(&st);
            if (S_ISREG(st.st_mode)) [liveInodes addObject:@(inoKey)];

            int allowICloud = 0;
            if (icloudAllowed.count && cname[0] == '.') {
                if ([icloudAllowed containsObject:rawName]) allowICloud = 1;
            }
            char dispBuf[512];
            int isPart = 0;
            if (!MSBDDLClassifyFilename(cname, allowICloud, dispBuf, sizeof(dispBuf), &isPart)) continue;
            NSString *dispName = [NSString stringWithUTF8String:dispBuf];
            if (!dispName.length) continue;
            if (S_ISDIR(st.st_mode) && !isPart) continue;
            if (!S_ISREG(st.st_mode) && !S_ISDIR(st.st_mode)) continue;

            [seenRawPaths addObject:full];
            [candidates addObject:@{
                @"full": full,
                @"disp": dispName,
                @"part": @(isPart != 0),
                @"ino": @(inoKey),
                @"sz": @((long long)st.st_size),
            }];
        }
        closedir(d);
    }

    // Prune vanished baseline inodes (keeps baseline bounded and refreshes open panel on file unlink/delete)
    BOOL anyBaselineDeleted = NO;
    for (NSNumber *oldIno in [base.allKeys copy]) {
        if (![liveInodes containsObject:oldIno]) {
            [base removeObjectForKey:oldIno];
            anyBaselineDeleted = YES;
        }
    }
    if (anyBaselineDeleted && chosen && panelRefreshOut) *panelRefreshOut = YES;

    // 1. Evaluate existing active vnode entries FIRST so a partial->final in-place rename retires its inode into base
    //    before candidate admission runs (preventing a 1.2 s synthetic tail on the renamed target).
    for (NSString *rawPath in [gDLVnodeActive.allKeys copy]) {
        DMDownloadVnodeFile *vf = gDLVnodeActive[rawPath];
        if (![vf.folderPath isEqualToString:folder]) continue;
        int onDisk = [seenRawPaths containsObject:rawPath] ? 1 : 0;
        if (onDisk) {
            for (NSDictionary *c in candidates) {
                if ([c[@"full"] isEqualToString:rawPath]) {
                    int64_t curSz = [c[@"sz"] longLongValue];
                    if (curSz != vf.currentSize) {
                        if (curSz > vf.currentSize) vf.growthCount++;
                        vf.currentSize = curSz;
                        vf.lastGrowthAt = now;
                    }
                    break;
                }
            }
        }
        int finalExists = 0;
        NSString *finalTarget = [folder stringByAppendingPathComponent:vf.displayName];
        struct stat fst;
        if (lstat(finalTarget.fileSystemRepresentation, &fst) == 0 && fst.st_size > 0) {
            finalExists = 1;
        }
        MSBDDLVnodeVerdict v = MSBDDLVnodeEvaluate(vf.existedAtBaseline, vf.baselineSize, vf.isPartial,
                                                   onDisk, finalExists, onDisk ? vf.currentSize : 0,
                                                   vf.growthCount, vf.lastGrowthAt, now);
        if (v == MSBDDLVnodeActive) continue;

        if (vf.fileSource) { dispatch_source_cancel(vf.fileSource); vf.fileSource = nil; }
        [gDLVnodeActive removeObjectForKey:rawPath];

        if (finalExists) {
            base[@(DMDLInodeKey(&fst))] = @((long long)fst.st_size);
        } else if (onDisk) {
            struct stat rst;
            if (lstat(rawPath.fileSystemRepresentation, &rst) == 0) base[@(DMDLInodeKey(&rst))] = @((long long)rst.st_size);
        }

        if (v == MSBDDLVnodeCompletedBounce) {
            NSString *stem = MSBDDLStemOf(vf.displayName);
            NSNumber *recentSup = stem ? gDLRecentCompletedStems[stem] : nil;
            BOOL alreadyBounced = recentSup && (now - recentSup.doubleValue) < MSBD_DL_DEDUP_BOUNCE_SEC;
            if (!alreadyBounced) {
                if (bounceOut) *bounceOut = YES;
                if (!gDLRecentCompletedStems) gDLRecentCompletedStems = [NSMutableDictionary dictionary];
                if (stem) gDLRecentCompletedStems[stem] = @(now);
            }
            if (vf.chosenSource && panelRefreshOut) *panelRefreshOut = YES;
        }
    }

    // 2. Admit newly growing or partial files not already recorded in baseline or recently cancelled
    for (NSDictionary *c in candidates) {
        NSString *full = c[@"full"];
        if (gDLVnodeActive[full]) continue;
        NSNumber *cancelAt = gDLRecentlyCancelledPaths[full];
        if (cancelAt && MSBDDLShouldHideFromCompleted(0, now - cancelAt.doubleValue)) continue;
        NSNumber *inoNum = c[@"ino"];
        int64_t curSz = [c[@"sz"] longLongValue];
        NSNumber *baseSzNum = base[inoNum];
        if (baseSzNum && curSz <= baseSzNum.longLongValue) continue;

        DMDownloadVnodeFile *vf = [DMDownloadVnodeFile new];
        vf.rawPath = full;
        vf.folderPath = folder;
        vf.sourceLabel = srcLabel;
        vf.displayName = c[@"disp"];
        vf.chosenSource = chosen;
        vf.isPartial = [c[@"part"] boolValue];
        vf.existedAtBaseline = (baseSzNum != nil);
        vf.baselineSize = baseSzNum ? baseSzNum.longLongValue : 0;
        vf.currentSize = curSz;
        vf.growthCount = (baseSzNum != nil && curSz > baseSzNum.longLongValue) ? 1 : 0;
        vf.firstSeenAt = now;
        vf.lastGrowthAt = now;
        vf.startedDate = [NSDate date];
        gDLVnodeActive[full] = vf;
        DMDLAttachFileVnodeIfRoom(vf);
    }
}

static void DMDLRebuildDirWatchesOnQueue(void);
static NSSet<NSString *> *gDLHiddenThen;   // (the apps hidden with Face ID as the folders were chosen)
// An app hidden (or shown again) since the folders were chosen: chosen again, so a hidden browser's downloads are not watched any more (654).
static void DMDLHiddenAppsFollowOnQueue(void) {
    if (!gDLHiddenThen || [gDLHiddenThen isEqualToSet:MSBDSystemHiddenApps()]) return;
    DMDLRebuildDirWatchesOnQueue();
    DMDLSnapshotStale();   // (the kept list and the Mac style's pile too)
}
// Nobody says that an app was hidden: with no download running nothing looked, and the newest file of the browser just hidden stayed on the Dock's icon, with
// its picture (680). Looked at with the icon's next drawing and as the screen comes on.
static void DMDLHiddenAppsLook(void) { dispatch_async(DMDLEngineQueue(), ^{ if (gDLWatchWanted) DMDLHiddenAppsFollowOnQueue(); }); }
// ---- Master Evaluation Step on gDLQueue ----
static void DMDLQueueEvaluate(NSString *reason) {
    (void)reason;
    if (!gDLWatchWanted) {
        if (gDLSampleTimer) { dispatch_source_cancel(gDLSampleTimer); gDLSampleTimer = nil; }
        // (switched off during a download: the active files' own watches go too, as the folders' do in DMDLRebuildDirWatchesOnQueue -- up to 8
        //  descriptors and sources that woke the engine for nothing and held places of the 8 when switched on again; their fds close in the
        //  cancel handler. Switched on, the folders are read afresh.)
        for (DMDownloadVnodeFile *vf in gDLVnodeActive.allValues) if (vf.fileSource) { dispatch_source_cancel(vf.fileSource); vf.fileSource = nil; }
        [gDLVnodeActive removeAllObjects];
        DMDLDetachSubscribersOnQueue();
        MSBDDLIconBarState idle = MSBDDLComputeIconBar(&gDLWave, NULL, 0, 1);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDLApplyMainState(@[], [NSSet set], idle, NO, NO);
        });
        return;
    }

    DMDLHiddenAppsFollowOnQueue();
    CFTimeInterval now = CACurrentMediaTime();
    BOOL wantBounce = NO;
    BOOL wantPanelRefresh = NO;

    // 1. Read Safari / Files container plists
    BOOL bridgeBounce = NO, bridgeChosenDone = NO;
    DMDLReadBridgePlistsOnQueue(&bridgeBounce, &bridgeChosenDone);
    if (bridgeBounce) wantBounce = YES;
    if (bridgeChosenDone) wantPanelRefresh = YES;

    // 2. Scan vnode folders that have active items or woke up
    for (NSString *folder in [gDLFolderMeta.allKeys copy]) {
        DMDLUpdateVnodeFolderOnQueue(folder, gDLFolderMeta[folder], now, &wantBounce, &wantPanelRefresh);
    }

    // 3. Snapshot Finder in-process tasks + NSProgress subscribers
    os_unfair_lock_lock(&gDLStateLock);
    NSArray<NSDictionary *> *finderList = [gDLFinderTasks.allValues copy];
    NSArray<NSProgress *> *pubProgs = [gDLPublishedProgresses.allObjects copy];
    os_unfair_lock_unlock(&gDLStateLock);

    // 4. Assemble deduplicated active entries (Supported sources first, then uncovered Unknown vnode entries)
    NSMutableArray<DMDownloadActiveEntry *> *activeEntries = [NSMutableArray array];
    NSMutableSet<NSString *> *activePaths = [NSMutableSet set];
    for (NSString *cp in [gDLRecentlyCancelledPaths.allKeys copy]) {
        double age = now - [gDLRecentlyCancelledPaths[cp] doubleValue];
        if (MSBDDLShouldHideFromCompleted(0, age)) {
            [activePaths addObject:cp];
        } else {
            [gDLRecentlyCancelledPaths removeObjectForKey:cp];
        }
    }

    // 4a. Safari & Files plist bridge entries
    for (NSDictionary *b in gDLBridgeActive.allValues) {
        DMDownloadActiveEntry *e = [DMDownloadActiveEntry new];
        e.key = b[@"key"];
        e.source = [b[@"src"] intValue];
        e.sourceLabel = b[@"srcLabel"];
        e.displayName = b[@"name"];
        e.folderPath = b[@"folder"];
        e.destPath = b[@"path"];
        e.chosenSource = [b[@"chosen"] boolValue];
        e.cancellable = [b[@"cancel"] boolValue];
        e.completedBytes = [b[@"done"] longLongValue];
        e.totalBytes = [b[@"total"] longLongValue];
        double f = 0.0;
        e.indeterminate = (MSBDDLTaskProgress(e.completedBytes, e.totalBytes, [b[@"frac"] doubleValue], &f) != 0);
        e.fraction = f;
        e.hash40 = [b[@"h"] unsignedLongLongValue];
        e.startedAt = b[@"started"] ?: [NSDate date];
        if (e.destPath.length) [activePaths addObject:e.destPath];
        [activeEntries addObject:e];
    }

    // 4b. In-process Finder copies / cross-volume moves
    for (NSDictionary *ft in finderList) {
        DMDownloadActiveEntry *e = [DMDownloadActiveEntry new];
        e.key = ft[@"id"];
        e.source = MSBDDLSourceFinder;
        e.sourceLabel = @"Finder";
        e.displayName = ft[@"name"] ?: @"Copy";
        e.folderPath = ft[@"folder"] ?: @"";
        e.destPath = ft[@"path"] ?: @"";
        e.chosenSource = YES;
        e.cancellable = YES;
        e.completedBytes = [ft[@"done"] longLongValue];
        e.totalBytes = [ft[@"total"] longLongValue];
        double f = 0.0;
        e.indeterminate = (MSBDDLTaskProgress(e.completedBytes, e.totalBytes, -1.0, &f) != 0);
        e.fraction = f;
        e.hash40 = [ft[@"h"] unsignedLongLongValue];
        e.startedAt = ft[@"start"] ?: [NSDate date];
        if (e.destPath.length) [activePaths addObject:e.destPath];
        [activeEntries addObject:e];
    }

    // 4c. Cross-process NSProgress subscribers (Files / SaveToFiles / bird iCloud / AirDrop)
    for (NSProgress *pr in pubProgs) {
        BOOL cancelled = NO, finished = NO, indet = YES, canCancel = NO;
        int64_t done = 0, total = -1;
        double frac = -1.0;
        NSURL *furl = nil;
        @try {
            cancelled = pr.isCancelled;
            finished = pr.isFinished;
            if (cancelled || finished) continue;
            furl = pr.userInfo[NSProgressFileURLKey];
            indet = pr.isIndeterminate;
            canCancel = pr.isCancellable;
            total = indet ? -1 : pr.totalUnitCount;
            done = pr.completedUnitCount;
            frac = indet ? -1.0 : pr.fractionCompleted;
        } @catch (id ex) { continue; }

        NSString *pPath = ([furl isKindOfClass:[NSURL class]] && furl.path.length) ? DMDLNormPath(furl.path) : @"";
        NSString *rawName = pPath.length ? pPath.lastPathComponent : @"Download";
        char dispBuf[256] = {0};
        int isPart = 0;
        if (pPath.length && !MSBDDLClassifyFilename(rawName.UTF8String, /*allowICloudStub=*/1, dispBuf, sizeof(dispBuf), &isPart)) {
            continue;
        }
        NSString *pName = (dispBuf[0] ? [NSString stringWithUTF8String:dispBuf] : nil) ?: rawName;
        NSString *pFolder = pPath.length ? pPath.stringByDeletingLastPathComponent : @"";
        if (pPath.length) {
            [activePaths addObject:pPath];
            if (isPart && pFolder.length && pName.length) [activePaths addObject:DMDLNormPath([pFolder stringByAppendingPathComponent:pName])];
        }

        // Skip if already covered by Safari or Finder entry
        BOOL dup = NO;
        for (DMDownloadActiveEntry *sup in activeEntries) {
            if (MSBDDLSupportedCoversVnode(sup.folderPath.UTF8String, sup.destPath.UTF8String, sup.displayName.UTF8String,
                                           pFolder.UTF8String, pPath.UTF8String, pName.UTF8String)) {
                dup = YES; break;
            }
        }
        if (dup) continue;

        NSString *idStr = [NSString stringWithFormat:@"nsprog-%p", pr];
        DMDownloadActiveEntry *e = [DMDownloadActiveEntry new];
        e.key = idStr;
        e.source = MSBDDLSourceFiles;
        e.sourceLabel = @"Files";
        e.displayName = pName;
        e.folderPath = pFolder;
        e.destPath = pPath;
        e.chosenSource = pFolder.length ? [gDLFolderMeta[pFolder][@"chosen"] boolValue] : YES;
        e.cancellable = canCancel;
        e.completedBytes = done;
        e.totalBytes = total;
        double f = 0.0;
        e.indeterminate = (MSBDDLTaskProgress(done, total, frac, &f) != 0);
        e.fraction = f;
        e.hash40 = MSBDDLHash40(idStr.UTF8String);
        e.startedAt = [NSDate date];
        e.nsProgress = pr;
        if (pPath.length) [activePaths addObject:pPath];
        [activeEntries addObject:e];
    }

    // 4d. Unknown vnode entries not covered by any supported task -> Temporary stack rows!
    for (DMDownloadVnodeFile *vf in gDLVnodeActive.allValues) {
        [activePaths addObject:vf.rawPath];
        NSString *finalPath = DMDLNormPath([vf.folderPath stringByAppendingPathComponent:vf.displayName]);
        [activePaths addObject:finalPath];

        BOOL covered = NO;
        for (DMDownloadActiveEntry *sup in activeEntries) {
            if (MSBDDLSupportedCoversVnode(sup.folderPath.UTF8String, sup.destPath.UTF8String, sup.displayName.UTF8String,
                                           vf.folderPath.UTF8String, vf.rawPath.UTF8String, vf.displayName.UTF8String) ||
                MSBDDLSupportedCoversVnode(sup.folderPath.UTF8String, sup.destPath.UTF8String, sup.displayName.UTF8String,
                                           vf.folderPath.UTF8String, finalPath.UTF8String, vf.displayName.UTF8String)) {
                covered = YES;
                break;
            }
        }
        if (covered) continue;

        DMDownloadActiveEntry *e = [DMDownloadActiveEntry new];
        e.key = [@"vnode:" stringByAppendingString:vf.rawPath];
        e.source = MSBDDLSourceUnknown;
        e.sourceLabel = vf.sourceLabel ?: @"Downloads";
        e.displayName = vf.displayName;
        e.folderPath = vf.folderPath;
        e.destPath = vf.rawPath;
        e.chosenSource = vf.chosenSource;
        e.cancellable = NO;   // Unknown sources: temporary row with indeterminate/size bar, no cancel x
        e.completedBytes = vf.currentSize;
        e.totalBytes = -1;
        e.indeterminate = YES;
        e.fraction = 0.0;
        e.hash40 = MSBDDLHash40(vf.rawPath.UTF8String);
        e.startedAt = vf.startedDate ?: [NSDate date];
        [activeEntries addObject:e];
    }

    // Sort active entries newest-started first (so k=0 sits closest to the Dock icon)
    [activeEntries sortUsingComparator:^NSComparisonResult(DMDownloadActiveEntry *a, DMDownloadActiveEntry *b) {
        NSComparisonResult r = [b.startedAt compare:a.startedAt];
        return r != NSOrderedSame ? r : [a.displayName localizedStandardCompare:b.displayName];
    }];
    if (activeEntries.count > MSBD_DL_MAX_TASKS) {
        [activeEntries removeObjectsInRange:NSMakeRange(MSBD_DL_MAX_TASKS, activeEntries.count - MSBD_DL_MAX_TASKS)];
    }

    // 5. Compute wave-cohort aggregate Dock icon bar state
    MSBDDLTaskInput inputs[MSBD_DL_MAX_TASKS];
    size_t nInputs = activeEntries.count;
    for (size_t i = 0; i < nInputs; i++) {
        DMDownloadActiveEntry *e = activeEntries[i];
        inputs[i].source = e.source;
        inputs[i].cancellable = e.cancellable ? 1 : 0;
        inputs[i].chosenSource = e.chosenSource ? 1 : 0;
        inputs[i].completedBytes = e.completedBytes;
        inputs[i].totalBytes = e.totalBytes;
        inputs[i].fraction = e.indeterminate ? -1.0 : e.fraction;
        inputs[i].taskHash40 = e.hash40;
    }
    int allowRatchet = gDLPendingCancelClear ? 0 : 1;
    gDLPendingCancelClear = NO;
    MSBDDLIconBarState barState = MSBDDLComputeIconBar(&gDLWave, nInputs ? inputs : NULL, nInputs, allowRatchet);

    // 6. Start or stop the 250 ms sampler + demand-driven NSProgress subscribers (STRICT ZERO AT REST!)
    if (nInputs > 0 || gDLVnodeActive.count > 0) {
        DMDLAttachSubscribersOnQueue();
        DMDLStartSampleTimerIfNeeded();
    } else {
        if (gDLSampleTimer) {
            dispatch_source_cancel(gDLSampleTimer);
            gDLSampleTimer = nil;
        }
        os_unfair_lock_lock(&gDLStateLock);
        [gDLICloudActiveNames removeAllObjects];
        os_unfair_lock_unlock(&gDLStateLock);
        dispatch_async(dispatch_get_main_queue(), ^{
            Class pc = objc_getClass("DMDownloadsPanel");
            id shared = pc ? ((id (*)(id, SEL))objc_msgSend)((id)pc, @selector(shared)) : nil;
            BOOL open = shared ? ((BOOL (*)(id, SEL))objc_msgSend)(shared, @selector(isOpen)) : NO;
            if (!open) {
                dispatch_async(DMDLEngineQueue(), ^{
                    if (gDLVnodeActive.count == 0 && gDLBridgeActive.count == 0) DMDLDetachSubscribersOnQueue();
                });
            }
        });
    }

    NSArray<DMDownloadActiveEntry *> *mainEntries = [activeEntries copy];
    NSSet<NSString *> *mainPaths = [activePaths copy];
    dispatch_async(dispatch_get_main_queue(), ^{
        DMDLApplyMainState(mainEntries, mainPaths, barState, wantBounce, wantPanelRefresh);
    });
}

static void DMDLStartSampleTimerIfNeeded(void) {
    if (gDLSampleTimer) return;
    gDLSampleTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, DMDLEngineQueue());
    dispatch_source_set_timer(gDLSampleTimer, dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), 250 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(gDLSampleTimer, ^{
        DMDLQueueEvaluate(@"sample tick");
    });
    dispatch_resume(gDLSampleTimer);
}

// ---- Watching Configured & Unpicked Downloads Folders (gDLQueue) ----
static void DMDLRebuildDirWatchesOnQueue(void) {
    if (!gDLDirWatches) gDLDirWatches = [NSMutableDictionary dictionary];
    if (!gDLFolderMeta) gDLFolderMeta = [NSMutableDictionary dictionary];
    if (!gDLFolderBaselines) gDLFolderBaselines = [NSMutableDictionary dictionary];

    NSMutableDictionary<NSString *, NSDictionary *> *wantMeta = [NSMutableDictionary dictionary];
    NSSet<NSString *> *hidden = gDLHiddenThen = MSBDSystemHiddenApps();
    if (gDLWatchWanted) {
#if DEBUG
        NSString *dbg = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (dbg.length) {
            NSString *nd = DMDLNormPath(dbg);
            BOOL isDir = NO;
            if (nd.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:nd isDirectory:&isDir] && isDir) {
                wantMeta[nd] = @{ @"name": @"Test", @"chosen": @YES };
            }
            NSString *dbgUnpicked = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder-unpicked" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (dbgUnpicked.length) {
                NSString *nu = DMDLNormPath(dbgUnpicked);
                BOOL uDir = NO;
                if (nu.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:nu isDirectory:&uDir] && uDir) {
                    wantMeta[nu] = @{ @"name": @"Other Browser", @"chosen": @NO };
                }
            }
        } else
#endif
        {
            // 1. User's chosen sources (DMSources(): Safari iCloud Downloads + On My iPad Downloads + chosen browsers)
            NSArray<DMDownloadSource *> *chosen = DMSources();
            NSMutableSet<NSString *> *chosenPaths = [NSMutableSet set];
            for (DMDownloadSource *src in chosen) {
                NSString *np = DMDLNormPath(src.folder.path);
                BOOL isDir = NO;
                if (np.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:np isDirectory:&isDir] && isDir) {
                    wantMeta[np] = @{ @"name": src.name ?: @"Downloads", @"chosen": @YES };
                    [chosenPaths addObject:np];
                }
            }
            // 2. Unpicked browsers' explicit <container>/Documents/Downloads folders ONLY (never fallback <container>/Documents!)
            //    Gives unknown/unpicked sources a temporary stack row while downloading that disappears when done.
            for (NSArray<NSString *> *b in DMBrowserList()) {
                if ([hidden containsObject:b[0]]) continue;   // (D54: nor its name; DMSources leaves it out of the chosen ones)
                NSURL *container = DMDataContainer(b[0]);
                if (!container) continue;
                NSString *dlSub = DMDLNormPath([[container.path stringByAppendingPathComponent:@"Documents"] stringByAppendingPathComponent:@"Downloads"]);
                if ([chosenPaths containsObject:dlSub]) continue;
                BOOL isDir = NO;
                if (dlSub.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:dlSub isDirectory:&isDir] && isDir) {
                    wantMeta[dlSub] = @{ @"name": DMAppName(b[0]) ?: b[1], @"chosen": @NO };
                }
            }
            // If Safari was unticked in Downloads From, still watch iCloud Downloads and On My iPad > Downloads as unpicked (temporary row only while downloading)
            NSString *safariICloud = DMDLNormPath(@"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Downloads");
            if (![chosenPaths containsObject:safariICloud]) {
                BOOL isDir = NO;
                if ([[NSFileManager defaultManager] fileExistsAtPath:safariICloud isDirectory:&isDir] && isDir) {
                    wantMeta[safariICloud] = @{ @"name": @"Downloads", @"chosen": @NO };
                }
            }
            NSString *localDL = DMDLNormPath(DMDLOnMyIPadDownloadsPath());
            if (localDL.length > 1 && ![chosenPaths containsObject:localDL]) {
                BOOL isDir = NO;
                if ([[NSFileManager defaultManager] fileExistsAtPath:localDL isDirectory:&isDir] && isDir) {
                    wantMeta[localDL] = @{ @"name": @"On My iPad", @"chosen": @NO };
                }
            }
        }
    }

    // Cancel removed folder watches (fd closed strictly in cancel handler!)
    for (NSString *oldDir in [gDLDirWatches.allKeys copy]) {
        if (!wantMeta[oldDir]) {
            dispatch_source_cancel(gDLDirWatches[oldDir]);
            [gDLDirWatches removeObjectForKey:oldDir];
            [gDLFolderBaselines removeObjectForKey:oldDir];
            for (NSString *raw in [gDLVnodeActive.allKeys copy]) {   // (a download running there: its row goes too, nothing would end it any more)
                DMDownloadVnodeFile *vf = gDLVnodeActive[raw];
                if (![vf.folderPath isEqualToString:oldDir]) continue;
                if (vf.fileSource) { dispatch_source_cancel(vf.fileSource); vf.fileSource = nil; }
                [gDLVnodeActive removeObjectForKey:raw];
            }
        }
    }

    gDLFolderMeta = wantMeta;
    os_unfair_lock_lock(&gDLStateLock);
    gDLWatchedFolderPaths = [wantMeta.allKeys copy];
    os_unfair_lock_unlock(&gDLStateLock);

    // Open O_EVTONLY vnode watches on newly added folders
    for (NSString *dir in wantMeta.allKeys) {
        if (gDLDirWatches[dir]) continue;
        DMDLScanFolderBaselineOnQueue(dir);
        int fd = open(dir.fileSystemRepresentation, O_EVTONLY);
        if (fd < 0) continue;
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd,
                                                       DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE,
                                                       DMDLEngineQueue());
        if (!src) { close(fd); continue; }
        NSString *watchedDir = dir;
        dispatch_source_set_event_handler(src, ^{
            unsigned long flags = dispatch_source_get_data(src);
            if (flags & (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE)) {
                dispatch_source_cancel(src);
                [gDLDirWatches removeObjectForKey:watchedDir];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), DMDLEngineQueue(), ^{
                    DMDLRebuildDirWatchesOnQueue();
                    DMDLQueueEvaluate(@"watched folder recreated/moved");
                });
                DMDLSnapshotStale();   // (the stack's warm list and the Mac style's pile, Downloads.m)
                return;
            }
            DMDLAttachSubscribersOnQueue();
            DMDLQueueEvaluate(@"watched folder vnode write");
            DMDLSnapshotStale();   // (an item came, went or was renamed: the warm list is read again, Downloads.m)
        });
        dispatch_source_set_cancel_handler(src, ^{
            close(fd);
        });
        gDLDirWatches[dir] = src;
        dispatch_resume(src);
    }
}

void DMDownloadsSyncWatch(BOOL showDownloads);   // (below; the Downloads From note calls it)
static void DMDLEnsureObserversInstalled(void) {
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;
    static int progTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_DL_PROGRESS_NOTIFY, &progTok, DMDLEngineQueue(), ^(int t) {
        DMDLAttachSubscribersOnQueue();
        DMDLQueueEvaluate(@"app bridge dlprogress notification");
    });
    static int blankTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &blankTok, dispatch_get_main_queue(), ^(int t) { uint64_t dark = 0; if (notify_get_state(t, &dark) == NOTIFY_STATUS_OK && !dark) DMDLHiddenAppsLook(); });
    MSBDOnMemoryPressure(^{
        dispatch_async(DMDLEngineQueue(), ^{
            [gDLAppContainers removeAllObjects];
        });
    });
    // (1.8.9.6: Settings > Dock > Downloads From changed: the warm list read again and the folders watched again, at once -- as a Dock setting does)
    static int srcTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_DL_SOURCES_NOTIFY, &srcTok, dispatch_get_main_queue(), ^(int t) { DMDownloadsSyncWatch(gDLSnapWanted); });
}

void DMDownloadsSyncWatch(BOOL showDownloads) {
    DMDLEnsureObserversInstalled();
    DMDLPublishWatchState(showDownloads);
    gDLSnapWanted = showDownloads;   // (the warm list, Downloads.m: kept only while the stack is in the Dock; read again after a settings change)
    if (showDownloads) DMDLSnapshotStale(); else { gDLSnapSources = nil; gDLSnapItems = nil; }
    dispatch_async(DMDLEngineQueue(), ^{
        gDLWatchWanted = showDownloads;
        DMDLRebuildDirWatchesOnQueue();
        DMDLQueueEvaluate(@"sync watch prefs");
    });
}

static void DMDLPanelOpenedOrClosed(BOOL isOpen) {
    dispatch_async(DMDLEngineQueue(), ^{
        if (isOpen) {
            DMDLRebuildDirWatchesOnQueue();
            DMDLAttachSubscribersOnQueue();
            DMDLQueueEvaluate(@"panel opened");
        } else if (gDLVnodeActive.count == 0 && gDLBridgeActive.count == 0) {
            os_unfair_lock_lock(&gDLStateLock);
            NSUInteger finderCnt = gDLFinderTasks.count;
            os_unfair_lock_unlock(&gDLStateLock);
            if (finderCnt == 0 && !gDLSampleTimer) {
                DMDLDetachSubscribersOnQueue();
            }
        }
    });
}

// ---- Stack Completion Bounce (Additive CAKeyframeAnimation on DMDownloadsIconView.layer) ----
static CAKeyframeAnimation *DMDLMakeStackBounceAnimation(double height) {
    CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"position.y"];
    a.additive = YES;
    a.values = @[@0.0, @(-height), @0.0];
    a.keyTimes = @[@0.0, @0.46, @1.0];
    a.timingFunctions = @[
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn]
    ];
    a.duration = MSBD_DL_BOUNCE_COOLDOWN_SEC;
    a.removedOnCompletion = YES;
    return a;
}

@interface DMDownloadsIconViewForward : UIView
- (void)dm_applyProgressState:(MSBDDLIconBarState)state;
@end

static void DMDLApplyMainState(NSArray<DMDownloadActiveEntry *> *entries, NSSet<NSString *> *activePaths, MSBDDLIconBarState bar, BOOL triggerBounce, BOOL refreshPanel) {
    BOOL countChanged = (gDLMainActiveEntries.count != entries.count);
    BOOL barVisChanged = (gDLMainIconState.visible != bar.visible) || (gDLMainIconState.indeterminate != bar.indeterminate);
    BOOL fracMoved = fabs(gDLMainIconState.fraction - bar.fraction) >= 0.004;

    gDLMainActiveEntries = entries ?: @[];
    gDLMainActivePaths = activePaths ?: [NSSet set];
    gDLMainIconState = bar;

    if (barVisChanged || fracMoved || countChanged || bar.visible) {
        for (UIView *v in gDLIconViews.allObjects) {
            if ([v respondsToSelector:@selector(dm_applyProgressState:)]) {
                [(DMDownloadsIconViewForward *)v dm_applyProgressState:bar];
            }
        }
    }

    Class panelCls = objc_getClass("DMDownloadsPanel");
    DMDownloadsPanelStub *panel = panelCls ? ((id (*)(id, SEL))objc_msgSend)((id)panelCls, @selector(shared)) : nil;
    UIWindow *openPanelWindow = (panel && [panel isOpen]) ? (panel.hostWindow ?: panel.panel.window) : nil;

    if (triggerBounce) {
        double now = CACurrentMediaTime();
        BOOL rm = MSBReduceMotion();
        double baseLast = gDLLastBounceAt, nextLast = baseLast;
        for (UIView *icon in gDLIconViews.allObjects) {
            UIWindow *w = icon.window;
            BOOL iconVis = (w != nil && !w.hidden && w.alpha > 0.05 && !icon.hidden && icon.alpha > 0.05);
            BOOL editing = DMEditProxiesOn(icon.superview);
            BOOL panelHere = (openPanelWindow != nil && w == openPanelWindow);
            double probeBounce = baseLast;
            if (MSBDDLShouldBounceNow(&probeBounce, now, rm ? 1 : 0, editing ? 1 : 0, iconVis ? 1 : 0, panelHere ? 1 : 0)) {
                nextLast = probeBounce;
                DM_FEATURE_MARK("downloads-finish-bounce");
                double h = MSBDBounceHeight(icon.bounds.size.height * 0.88);
                [icon.layer addAnimation:DMDLMakeStackBounceAnimation(h) forKey:@"msbd.dlbounce"];
                DMLog([NSString stringWithFormat:@"[downloads] stack completion bounce (%.1f pt)", h]);
            } else {
                DMLog([NSString stringWithFormat:@"[downloads] bounce suppressed (rm=%d edit=%d vis=%d panelHere=%d)", rm, editing, iconVis, panelHere]);
            }
        }
        gDLLastBounceAt = nextLast;
    }

    if (panel && [panel isOpen] && (countChanged || refreshPanel || entries.count > 0)) {
        [panel activeDownloadsDidChange:refreshPanel];
    }
}
