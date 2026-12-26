// FEATURE: crash-reporter
// MSBDCrashReporter.m -- Mac-Style Crash Reporter for SpringBoard (1.8.9.2; extracted from CrashReporter.h in Wave 0 Pilot).
// Linked into MacStatusBarCore.dylib via statusbar/Makefile; initialized from StatusBar.x DMLoadPrefs() in exact constructor order.
// Features:
//  - Dormant O_EVTONLY | O_CLOEXEC DISPATCH_VNODE_WRITE watcher on /var/mobile/Library/Logs/CrashReporter (0 timers at rest);
//  - 512-byte line-1 .ips noise gate + 900 ms FrontBoard exit join & launch-refusal classifier (AMFI/CoreTrust, expired profile, dyld, foreground Jetsam);
//  - Rate-limited compact Mac alert (Ignore / Report... / Reopen, flipping default to Ignore on crash #3) via AlertQueue.h;
//  - +4.0 s post-respring SpringBoard crash check yielding cleanly to CrashGuard / CrashNotice and exporting MSBDOpenLatestSpringBoardCrashReport;
//  - 620x520 DMCrashReportWindow : DMNativeWindow (Summary | Backtrace | Raw .ips) with lazy 3-tier symbolication (no dlopen) and sanitized Copy / Share.

#import "MSBDCrashReporter.h"
#import <objc/message.h>
#import <objc/runtime.h>
#include <fcntl.h>
#include <notify.h>
#include <mach-o/dyld.h>
#include <os/lock.h>
#include <sys/sysctl.h>
#include <sys/time.h>
#include <unistd.h>
#include "../common/CrashReporterRule.h"
#include "../common/CrashExplain.h"
#include "../common/AlertQueue.h"
#include "../common/CrashNotice.h"
#include "../common/HiddenApps.h"   // (D54: a crash of an app hidden with Face ID is not told by name)

#ifndef MSBD_CRASH_LOGS_PATH
#define MSBD_CRASH_LOGS_PATH "/var/mobile/Library/Logs/CrashReporter"
#endif
#ifndef MSBD_CRASH_PICK_CACHE_PATH
#define MSBD_CRASH_PICK_CACHE_PATH "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/OpenCrashReportPath.txt"
#endif
#ifndef MSBD_INSTALLED_CRASHMAP_PATH
#define MSBD_INSTALLED_CRASHMAP_PATH "/var/jb/usr/lib/MacStatusBarAndDock/CrashMap.txt"
#endif

static BOOL gCrashRepOn = YES;
static BOOL gCrashDaemonsOn = NO;
static BOOL gCrashIPCReady = NO;

static dispatch_queue_t gCrashRepQueue = nil;
static dispatch_source_t gCrashVnodeSource = nil;
static int gCrashDirFD = -1;

static os_unfair_lock gCrashStateLock = OS_UNFAIR_LOCK_INIT;
static BOOL gCrashStateLoaded = NO;
static MSBDCrashJoinTracker *gCrashJoinTracker = nil;
static MSBDCrashRateLimiter *gCrashRateLimiter = nil;
static NSMutableSet<NSString *> *gCrashSeenFiles = nil;
static double gCrashWatermarkEpoch = 0.0;
static NSSet<NSString *> *gCrashKnownAppBundles = nil;
static NSSet<NSString *> *gCrashKnownAppNames = nil;
static NSDictionary<NSString *, NSString *> *gCrashDisplayByBundle = nil;
static NSDictionary<NSString *, NSString *> *gCrashDisplayByProc = nil;
static NSSet<NSNumber *> *gCrashActiveFgPids = nil;
static CFTimeInterval gCrashLookedAt = 0;   // (when that list was made)
static NSSet<NSString *> *gCrashActiveFgNames = nil;
static NSMutableDictionary<NSNumber *, NSNumber *> *gCrashKnownRunningStart = nil;

static UIWindow *gCrashAlertWindow = nil;
static __weak UIAlertController *gCrashOpenAlert = nil;
static __weak UIView *gCrashOpenCard = nil;   // (1.8.9.9, 182: the app notice's card while it is up; DMCrashNoticeCard)
static NSString *gCrashOpenAlertBundle = nil;
static NSString *gLatestSpringBoardIPSPath = nil;

static BOOL DMCrashRepSkipped(void) { return MSBDCtorSkip("crashReporter"); }

static NSString *DMCrashMapText(void) {
    static NSString *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = [NSString stringWithContentsOfFile:@MSBD_INSTALLED_CRASHMAP_PATH encoding:NSUTF8StringEncoding error:nil] ?: @"";
    });
    return cached;
}

static void DMCrashLoadPersistedStateLocked(void) {
    if (gCrashStateLoaded) return;
    gCrashStateLoaded = YES;
    gCrashSeenFiles = [NSMutableSet set];
    NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:@MSBD_CRASH_REP_STATE_PATH];
    if ([st isKindOfClass:[NSDictionary class]]) {
        NSArray *seen = st[@"seenFiles"];
        if ([seen isKindOfClass:[NSArray class]]) {
            for (id s in seen) if ([s isKindOfClass:[NSString class]]) [gCrashSeenFiles addObject:s];
        }
        if ([st[@"watermark"] respondsToSelector:@selector(doubleValue)]) {
            gCrashWatermarkEpoch = [st[@"watermark"] doubleValue];
        }
    }
    if (gCrashWatermarkEpoch <= 0.0) {
        gCrashWatermarkEpoch = [[NSDate date] timeIntervalSince1970];
    }
}

static void DMCrashLoadPersistedState(void) {
    os_unfair_lock_lock(&gCrashStateLock);
    DMCrashLoadPersistedStateLocked();
    os_unfair_lock_unlock(&gCrashStateLock);
}

static void DMCrashSavePersistedStateSnapshot(NSArray *seenSnapshot, double watermark) {
    if (!seenSnapshot) return;
    if (seenSnapshot.count > 80) seenSnapshot = [seenSnapshot subarrayWithRange:NSMakeRange(seenSnapshot.count - 80, 80)];
    NSDictionary *st = @{
        @"seenFiles": seenSnapshot,
        @"watermark": @(watermark)
    };
    [st writeToFile:@MSBD_CRASH_REP_STATE_PATH atomically:YES];
}

static double DMCrashReadKernelProcAge(int pid) {
    if (pid <= 0) return -1.0;
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    struct kinfo_proc kp;
    size_t len = sizeof(kp);
    memset(&kp, 0, sizeof(kp));
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len < sizeof(kp) || kp.kp_proc.p_starttime.tv_sec <= 0) return -1.0;
    struct timeval now;
    gettimeofday(&now, NULL);
    double age = (double)(now.tv_sec - kp.kp_proc.p_starttime.tv_sec) + (double)(now.tv_usec - kp.kp_proc.p_starttime.tv_usec) / 1e6;
    return age >= 0.0 ? age : 0.0;
}

// An app that ended in view: its report and its card are judged a moment later, when it runs no more (pid and names, with the time; main thread).
static NSMutableDictionary<id, NSNumber *> *gCrashEndedInView = nil;
static const double kCrashEndedKeep = 10.0;
static BOOL DMCrashAppInView(NSString *bid, id ps, NSString *front) {   // (in front, in a window of Aerial or Zetsu, or shown as iPadOS says: Stage Manager, MilkyWay4, Split View, another display)
    SEL fg = NSSelectorFromString(@"isForeground");
    return [bid isEqualToString:front] || MSBDStageForBundle(bid) != nil || ([ps respondsToSelector:fg] && ((BOOL (*)(id, SEL))objc_msgSend)(ps, fg));
}
static NSArray<NSString *> *DMCrashNamesOf(id app) {   // what a report can call it: its name, its program's, its folder's
    id info = MSBDCall(app, @"info"), disp = MSBDCall(app, @"displayName"), exec = MSBDCall(info, @"executableURL"), dir = MSBDCall(info, @"bundleURL");
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    if ([disp isKindOfClass:[NSString class]]) [out addObject:disp];
    if ([exec isKindOfClass:[NSURL class]]) [out addObject:[exec lastPathComponent] ?: @""];
    if ([dir isKindOfClass:[NSURL class]]) [out addObject:[dir URLByDeletingPathExtension].lastPathComponent ?: @""];
    [out removeObject:@""];
    return out;
}
static void DMCrashKeepEnded(NSMutableSet<NSNumber *> *pids, NSMutableSet<NSString *> *names) {
    double now = CACurrentMediaTime();
    for (id k in gCrashEndedInView.allKeys) {
        if (now - gCrashEndedInView[k].doubleValue > kCrashEndedKeep) [gCrashEndedInView removeObjectForKey:k];
        else if ([k isKindOfClass:[NSNumber class]]) [pids addObject:k];
        else [names addObject:k];
    }
}
// Which apps run, since when, and which are in view, at every change of the app in front and a moment later (its process is new then). Up to 1.9.5.2
// this was asked at the start and at an app's end only: an app opened later was in no list, and one that iPadOS ended for memory in front had no card.
static void DMCrashLookAtRunning(void) {
    id apps = MSBDCall(MSBDSBManager("SBApplicationController"), @"runningApplications");
    if (![apps isKindOfClass:[NSArray class]]) return;
    if (!gCrashKnownRunningStart) gCrashKnownRunningStart = [NSMutableDictionary dictionary];
    NSMutableSet<NSNumber *> *pids = [NSMutableSet set];
    NSMutableSet<NSString *> *names = [NSMutableSet set], *hidden = (id)MSBDSystemHiddenApps();
    NSString *front = [MSBDFrontApp() bundleIdentifier];
    for (id app in apps) {
        NSString *bid = MSBDCall(app, @"bundleIdentifier");
        id ps = MSBDCall(app, @"processState");
        int pid = [ps respondsToSelector:@selector(pid)] ? ((int (*)(id, SEL))objc_msgSend)(ps, @selector(pid)) : 0;
        if (pid <= 0 || ![bid isKindOfClass:[NSString class]] || [hidden containsObject:bid]) continue;
        if (!gCrashKnownRunningStart[@(pid)]) gCrashKnownRunningStart[@(pid)] = @(CACurrentMediaTime() - MAX(0.0, DMCrashReadKernelProcAge(pid)));
        if (DMCrashAppInView(bid, ps, front)) { [pids addObject:@(pid)]; [names addObjectsFromArray:DMCrashNamesOf(app)]; }
    }
    DMCrashKeepEnded(pids, names);
    os_unfair_lock_lock(&gCrashStateLock);
    gCrashActiveFgPids = [pids copy];
    gCrashActiveFgNames = [names copy];
    os_unfair_lock_unlock(&gCrashStateLock);
    gCrashLookedAt = CACurrentMediaTime();
}
// Two apps or more in view: one can be put away while the other stays in front (Split View's line, Slide Over, a window). Nothing else tells of it, and the end
// iPadOS gave it later, in the background, still got a card (SG-3). Asked at each tick, looked at every 5 s.
MSBD_INTERNAL void MSBDCrashReporterLookAgain(void) {
    if (gCrashRepOn && gCrashActiveFgPids.count > 1 && CACurrentMediaTime() - gCrashLookedAt >= 5.0 && !DMCrashRepSkipped()) DMCrashLookAtRunning();
}
MSBD_INTERNAL void MSBDCrashReporterNoteFront(void) {
    if (!gCrashRepOn || DMCrashRepSkipped()) return;
    static int turn;
    int mine = ++turn;
    DMCrashLookAtRunning();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (mine == turn && gCrashRepOn) DMCrashLookAtRunning(); });
}

static void DMCrashRefreshAppSnapshotOnMain(void) {
    if (![NSThread isMainThread]) return;
    NSMutableSet<NSString *> *bundles = [NSMutableSet set];
    NSMutableSet<NSString *> *names = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSString *> *dispByBundle = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSString *> *dispByProc = [NSMutableDictionary dictionary];
    NSMutableSet<NSNumber *> *fgPids = [NSMutableSet set];
    NSMutableSet<NSString *> *fgNames = [NSMutableSet set];
    if (!gCrashKnownRunningStart) gCrashKnownRunningStart = [NSMutableDictionary dictionary];

    CFTimeInterval monoNow = CACurrentMediaTime();
    NSString *frontBid = [MSBDFrontApp() bundleIdentifier];
    id appCtrl = MSBDSBManager("SBApplicationController");
    NSArray *allApps = [MSBDCall(appCtrl, @"allApplications") isKindOfClass:[NSArray class]] ? MSBDCall(appCtrl, @"allApplications") : @[];
    NSMutableSet<NSNumber *> *livePids = [NSMutableSet set];
    NSSet<NSString *> *hiddenApps = MSBDSystemHiddenApps();

    for (id app in allApps) {
        NSString *bid = [MSBDCall(app, @"bundleIdentifier") isKindOfClass:[NSString class]] ? MSBDCall(app, @"bundleIdentifier") : nil;
        if (!bid.length || [hiddenApps containsObject:bid]) continue;   // (a hidden app is no app we know: its crash file is passed over)
        [bundles addObject:bid];
        NSString *disp = [MSBDCall(app, @"displayName") isKindOfClass:[NSString class]] ? MSBDCall(app, @"displayName") : nil;
        if (disp.length) {
            [names addObject:disp];
            dispByBundle[bid] = disp;
        }
        id info = MSBDCall(app, @"info");
        NSURL *execURL = [MSBDCall(info, @"executableURL") isKindOfClass:[NSURL class]] ? MSBDCall(info, @"executableURL") : nil;
        if (execURL.lastPathComponent.length) {
            [names addObject:execURL.lastPathComponent];
            if (disp.length && !dispByProc[execURL.lastPathComponent]) dispByProc[execURL.lastPathComponent] = disp;
        }
        NSURL *bURL = [MSBDCall(info, @"bundleURL") isKindOfClass:[NSURL class]] ? MSBDCall(info, @"bundleURL") : nil;
        NSString *stem = bURL.URLByDeletingPathExtension.lastPathComponent;
        if (stem.length) {
            [names addObject:stem];
            if (disp.length && !dispByProc[stem]) dispByProc[stem] = disp;
        }

        id ps = MSBDCall(app, @"processState");
        int pid = [ps respondsToSelector:@selector(pid)] ? ((int (*)(id, SEL))objc_msgSend)(ps, @selector(pid)) : 0;
        if (pid > 0) {
            [livePids addObject:@(pid)];
            if (!gCrashKnownRunningStart[@(pid)]) {
                double kAge = DMCrashReadKernelProcAge(pid);
                gCrashKnownRunningStart[@(pid)] = @(kAge >= 0.0 ? (monoNow - kAge) : monoNow);
            }
            if (DMCrashAppInView(bid, ps, frontBid)) { [fgPids addObject:@(pid)]; [fgNames addObjectsFromArray:DMCrashNamesOf(app)]; }
        }
    }
    if (gCrashKnownRunningStart.count > 128) {
        for (NSNumber *oldPid in [gCrashKnownRunningStart.allKeys copy]) {
            if (![livePids containsObject:oldPid]) [gCrashKnownRunningStart removeObjectForKey:oldPid];
        }
    }
    DMCrashKeepEnded(fgPids, fgNames);

    os_unfair_lock_lock(&gCrashStateLock);
    gCrashKnownAppBundles = [bundles copy];
    gCrashKnownAppNames = [names copy];
    gCrashDisplayByBundle = [dispByBundle copy];
    gCrashDisplayByProc = [dispByProc copy];
    gCrashActiveFgPids = [fgPids copy];
    gCrashActiveFgNames = [fgNames copy];
    os_unfair_lock_unlock(&gCrashStateLock);
}

static void DMCrashResolveSummaryDisplayName(MSBDCrashSummary *sum) {
    if (!sum) return;
    os_unfair_lock_lock(&gCrashStateLock);
    NSDictionary<NSString *, NSString *> *byBid = gCrashDisplayByBundle;
    NSDictionary<NSString *, NSString *> *byProc = gCrashDisplayByProc;
    os_unfair_lock_unlock(&gCrashStateLock);
    NSString *disp = sum.bundleID.length ? byBid[sum.bundleID] : nil;
    if (!disp.length && sum.procName.length) disp = byProc[sum.procName];
    MSBDCrashReporterApplyDisplayName(sum, disp);
}

// ---- Lazy 3-Tier Backtrace Symbolicator (runs off main thread only when Report... opens) ----
static NSDictionary<NSString *, NSValue *> *DMCrashBuildLoadedUUIDMap(void) {
    NSMutableDictionary<NSString *, NSValue *> *map = [NSMutableDictionary dictionary];
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const struct mach_header *mh = _dyld_get_image_header(i);
        if (!mh || mh->magic != MH_MAGIC_64) continue;
        const struct mach_header_64 *mh64 = (const struct mach_header_64 *)mh;
        const uint8_t *p = (const uint8_t *)(mh64 + 1);
        const uint8_t *end = p + mh64->sizeofcmds;
        for (uint32_t c = 0; c < mh64->ncmds && p + sizeof(struct load_command) <= end; c++) {
            const struct load_command *lc = (const struct load_command *)p;
            if (lc->cmdsize < sizeof(struct load_command) || p + lc->cmdsize > end) break;
            if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command)) {
                const struct uuid_command *uc = (const struct uuid_command *)lc;
                NSString *u = [[[NSUUID alloc] initWithUUIDBytes:uc->uuid].UUIDString lowercaseString];
                if (u.length) map[u] = [NSValue valueWithPointer:mh64];
                break;
            }
            p += lc->cmdsize;
        }
    }
    return map;
}

static NSString *DMCrashBuildBacktraceText(NSDictionary *body) {
    if (![body isKindOfClass:[NSDictionary class]]) return @"No structured backtrace available for this exit.";
    NSArray *images = nil, *extra = nil;
    MSBDBlameImageLists(body, &images, &extra);
    NSUInteger imgCount = MAX(images.count, extra.count);

    NSDictionary<NSString *, NSValue *> *uuidMap = DMCrashBuildLoadedUUIDMap();
    NSMutableDictionary<NSValue *, NSArray<NSDictionary *> *> *objcCache = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, id> *diskSymCache = [NSMutableDictionary dictionary];

    NSMutableString *out = [NSMutableString string];
    NSArray *excFrames = [body[@"lastExceptionBacktrace"] isKindOfClass:[NSArray class]] ? body[@"lastExceptionBacktrace"] : nil;
    NSArray *threads = [body[@"threads"] isKindOfClass:[NSArray class]] ? body[@"threads"] : @[];

    void (^formatFrames)(NSString *, NSArray *) = ^(NSString *heading, NSArray *frames) {
        if (![frames isKindOfClass:[NSArray class]] || !frames.count) return;
        [out appendFormat:@"=== %@ ===\n", heading];
        NSUInteger cap = MIN((NSUInteger)60, frames.count);
        for (NSUInteger i = 0; i < cap; i++) {
            NSDictionary *f = frames[i];
            if (![f isKindOfClass:[NSDictionary class]]) continue;
            NSUInteger idx = [f[@"imageIndex"] respondsToSelector:@selector(unsignedIntegerValue)] ? [f[@"imageIndex"] unsignedIntegerValue] : NSNotFound;
            uint64_t off = [f[@"imageOffset"] respondsToSelector:@selector(unsignedLongLongValue)] ? [f[@"imageOffset"] unsignedLongLongValue] : 0ULL;
            NSString *path = nil;
            NSString *imgName = idx < imgCount ? MSBDBlameImageAt(images, extra, idx, &path) : @"???";
            if (!imgName.length) imgName = path.lastPathComponent ?: @"???";

            NSString *sym = [f[@"symbol"] isKindOfClass:[NSString class]] ? f[@"symbol"] : nil;
            uint64_t symLoc = [f[@"symbolLocation"] respondsToSelector:@selector(unsignedLongLongValue)] ? [f[@"symbolLocation"] unsignedLongLongValue] : 0ULL;
            if (sym.length && ![sym isEqualToString:@"<redacted>"]) {
                sym = [NSString stringWithFormat:@"%@ + %llu", sym, symLoc];
            } else {
                sym = nil;
                NSDictionary *imgDict = (idx < images.count && [images[idx] isKindOfClass:[NSDictionary class]]) ? images[idx] : nil;
                NSString *uuid = [imgDict[@"uuid"] isKindOfClass:[NSString class]] ? [imgDict[@"uuid"] lowercaseString] : nil;
                NSValue *hdrVal = uuid.length ? uuidMap[uuid] : nil;
                const struct mach_header_64 *loadedHdr = hdrVal ? (const struct mach_header_64 *)hdrVal.pointerValue : NULL;
                if (loadedHdr) {
                    uint64_t localVA = (uint64_t)(uintptr_t)loadedHdr + off;
                    // Tier 1: Shared-cache / in-process dladdr
                    sym = MSBDSpinSymResolveAddress(localVA, 0, 0);
                    // Tier 2: Cached non-shared-cache Objective-C IMP table (built at most once per image)
                    if (!sym.length) {
                        NSArray<NSDictionary *> *objcTbl = objcCache[hdrVal];
                        if (!objcTbl) {
                            objcTbl = MSBDBuildObjCImpTableForHeader(loadedHdr) ?: @[];
                            objcCache[hdrVal] = objcTbl;
                        }
                        sym = MSBDObjCResolveInTable(objcTbl, localVA);
                    }
                }
                // Tier 3: Cached bounded pread LC_SYMTAB on disk (at most 1 file open per image path, never dlopen)
                if (!sym.length && path.length) {
                    NSString *cacheKey = uuid.length ? [NSString stringWithFormat:@"%@|%@", path, uuid] : path;
                    id tbl = diskSymCache[cacheKey];
                    if (!tbl) {
                        tbl = MSBDLoadMachOSymTable(path, uuid) ?: [NSNull null];
                        diskSymCache[cacheKey] = tbl;
                    }
                    if (tbl != [NSNull null]) {
                        sym = MSBDMachOSymTableResolve(tbl, off);
                    }
                }
                if (!sym.length) {
                    sym = [NSString stringWithFormat:@"0x%llx (offset + %llu)", off, off];
                }
            }
            [out appendFormat:@"%2lu  %-28s  %@\n", (unsigned long)i, imgName.UTF8String, sym];
        }
        [out appendString:@"\n"];
    };

    if (excFrames.count) formatFrames(@"Last Exception Backtrace", excFrames);

    NSUInteger faultIdx = [body[@"faultingThread"] respondsToSelector:@selector(unsignedIntegerValue)] ? [body[@"faultingThread"] unsignedIntegerValue] : NSNotFound;
    if (faultIdx < threads.count && [threads[faultIdx] isKindOfClass:[NSDictionary class]]) {
        formatFrames([NSString stringWithFormat:@"Crashed Thread %lu", (unsigned long)faultIdx], threads[faultIdx][@"frames"]);
    }
    for (NSUInteger t = 0; t < MIN((NSUInteger)8, threads.count); t++) {
        if (t == faultIdx) continue;
        NSDictionary *td = threads[t];
        if (![td isKindOfClass:[NSDictionary class]]) continue;
        NSString *tName = [td[@"name"] isKindOfClass:[NSString class]] ? td[@"name"] : ([td[@"queue"] isKindOfClass:[NSString class]] ? td[@"queue"] : nil);
        NSString *hdr = tName.length ? [NSString stringWithFormat:@"Thread %lu (%@)", (unsigned long)t, tName] : [NSString stringWithFormat:@"Thread %lu", (unsigned long)t];
        formatFrames(hdr, td[@"frames"]);
    }
    return out.length ? out : @"No thread frames recorded.";
}

// ---- Full Mac Crash Inspector Window (620 x 520, DMNativeWindow) ----
@interface DMCrashReportWindow : DMNativeWindow
- (instancetype)initWithSummary:(MSBDCrashSummary *)summary ipsPath:(NSString *)ipsPath ipsData:(NSData *)ipsData frame:(CGRect)frame;
- (void)dm_reloadWithSummary:(MSBDCrashSummary *)summary ipsPath:(NSString *)ipsPath ipsData:(NSData *)ipsData;
@end

static DMCrashReportWindow *gCrashReportWin = nil;

@implementation DMCrashReportWindow {
    UIView *_toolbarBack, *_toolbar, *_bottomBar;
    UISegmentedControl *_tabs;
    UIButton *_copyBtn, *_shareBtn, *_reopenBtn;
    UITextView *_textView;
    MSBDCrashSummary *_summary;
    NSString *_ipsPath;
    NSData *_ipsData;
    NSString *_summaryText;
    NSString *_backtraceText;
    NSString *_rawSanitizedText;
    BOOL _symbolicating;
}

- (instancetype)initWithSummary:(MSBDCrashSummary *)summary ipsPath:(NSString *)ipsPath ipsData:(NSData *)ipsData frame:(CGRect)frame {
    NSString *shownName = summary.appName.length ? summary.appName : summary.procName;
    NSString *winTitle = shownName.length ? [NSString stringWithFormat:@"Problem Report for %@", shownName] : @"Problem Report";
    if (!(self = [super initWithTitle:winTitle frame:frame])) return nil;
    self.appName = @"Crash Reporter";
    self.titleBarHeight = 52.0;
    self.fullSizeContent = YES;
    self.showsTitle = NO;
    self.minSize = CGSizeMake(480.0, 360.0);

    UIView *cv = self.contentView;
    _toolbarBack = [UIView new];
    _toolbarBack.backgroundColor = [UIColor secondarySystemBackgroundColor];
    [cv addSubview:_toolbarBack];

    _toolbar = [UIView new];
    [self.titleBar addSubview:_toolbar];

    _tabs = [[UISegmentedControl alloc] initWithItems:@[@"Summary", @"Backtrace", @"Raw .ips"]];
    _tabs.selectedSegmentIndex = 0;
    [_tabs addTarget:self action:@selector(dm_tabChanged) forControlEvents:UIControlEventValueChanged];
    [_toolbar addSubview:_tabs];

    _textView = [UITextView new];
    _textView.editable = NO;
    _textView.backgroundColor = [UIColor systemBackgroundColor];
    _textView.textColor = [UIColor labelColor];
    _textView.textContainerInset = UIEdgeInsetsMake(14.0, 14.0, 14.0, 14.0);
    _textView.font = [UIFont monospacedSystemFontOfSize:12.0 weight:UIFontWeightRegular];
    [cv addSubview:_textView];

    _bottomBar = [UIView new];
    _bottomBar.backgroundColor = [UIColor secondarySystemBackgroundColor];
    [cv addSubview:_bottomBar];

    _copyBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_copyBtn setTitle:@"Copy Report" forState:UIControlStateNormal];
    _copyBtn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [_copyBtn addTarget:self action:@selector(dm_copyReport) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_copyBtn];

    _shareBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_shareBtn setTitle:@"Share…" forState:UIControlStateNormal];
    _shareBtn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [_shareBtn addTarget:self action:@selector(dm_shareReport) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_shareBtn];

    _reopenBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_reopenBtn setTitle:@"Reopen" forState:UIControlStateNormal];
    _reopenBtn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    [_reopenBtn addTarget:self action:@selector(dm_reopenApp) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_reopenBtn];

    __weak DMCrashReportWindow *weakSelf = self;
    self.onClose = ^(DMNativeWindow *w) {
        if (gCrashReportWin == weakSelf) gCrashReportWin = nil;
    };

    [self dm_reloadWithSummary:summary ipsPath:ipsPath ipsData:ipsData];
    return self;
}

- (void)dm_reloadWithSummary:(MSBDCrashSummary *)summary ipsPath:(NSString *)ipsPath ipsData:(NSData *)ipsData {
    _summary = summary;
    _ipsPath = [ipsPath copy];
    _ipsData = ipsData;
    _backtraceText = nil;
    _rawSanitizedText = nil;
    _symbolicating = NO;
    NSString *shownName = summary.appName.length ? summary.appName : summary.procName;
    self.title = shownName.length ? [NSString stringWithFormat:@"Problem Report for %@", shownName] : @"Problem Report";
    _reopenBtn.hidden = !summary.canReopen;

    NSMutableString *st = [NSMutableString string];
    [st appendFormat:@"%@\n\n", summary.headline ?: @"Application quit unexpectedly."];
    if (summary.procName.length && shownName.length && ![summary.procName isEqualToString:shownName]) {
        [st appendFormat:@"Process:     %@\n", summary.procName];
    }
    if (summary.bundleID.length) [st appendFormat:@"Bundle ID:   %@\n", summary.bundleID];
    if (summary.pid > 0)         [st appendFormat:@"Process ID:  %d\n", summary.pid];
    if (ipsPath.length)          [st appendFormat:@"Report File: %@\n", ipsPath.lastPathComponent];
    [st appendString:@"\n"];
    if (summary.plainCause.length) [st appendFormat:@"What Happened:\n  %@\n\n", MSBDCrashRepSanitize(summary.plainCause)];
    if (summary.whereText.length)  [st appendFormat:@"Where:\n  %@\n\n", MSBDCrashRepSanitize(summary.whereText)];

    if (summary.tweaksOnStack.count > 0) {
        [st appendFormat:@"Tweaks on Crashing Stack:\n  %@\n\n", [summary.tweaksOnStack componentsJoinedByString:@", "]];
    } else {
        [st appendString:@"Tweaks on Crashing Stack:\n  None detected on faulting stack\n\n"];
    }
    if (summary.tweaksLoaded.count > 0) {
        [st appendFormat:@"Other Tweaks Loaded in Process:\n  %@\n", [summary.tweaksLoaded componentsJoinedByString:@", "]];
    }
    _summaryText = st;
    [self dm_applySelectedTab];
    [self setNeedsLayout];
}

- (NSString *)dm_exportableSanitizedReport {
    NSMutableString *full = [NSMutableString stringWithString:(_summaryText ?: @"")];
    if (_backtraceText.length) {
        [full appendFormat:@"\n%@", _backtraceText];
    }
    if (_ipsData.length) {
        NSString *raw = [[NSString alloc] initWithData:_ipsData encoding:NSUTF8StringEncoding];
        if (raw.length) [full appendFormat:@"\n=== Sanitized .ips ===\n%@", MSBDCrashRepSanitize(raw)];
    }
    return MSBDCrashRepSanitize(full);
}

- (void)dm_applySelectedTab {
    NSInteger idx = _tabs.selectedSegmentIndex;
    if (idx == 0) {
        _textView.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
        _textView.text = _summaryText ?: @"";
        return;
    }
    _textView.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    if (idx == 1) {
        if (_backtraceText) {
            _textView.text = _backtraceText;
            return;
        }
        if (!_ipsData.length && _ipsPath.length) {
            _ipsData = [NSData dataWithContentsOfFile:_ipsPath];
        }
        if (!_ipsData.length) {
            _textView.text = @"No .ips stack trace was generated for this exit.";
            return;
        }
        _textView.text = @"Symbolicating stack frames…";
        if (_symbolicating) return;
        _symbolicating = YES;
        NSData *dataCopy = _ipsData;
        __weak DMCrashReportWindow *weakSelf = self;
        if (!gCrashRepQueue) {
            gCrashRepQueue = dispatch_queue_create("com.besiktasliseba.msbd.crashrep", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
        }
        dispatch_async(gCrashRepQueue, ^{
            NSDictionary *body = MSBDBlameBodyFromData(dataCopy);
            NSString *bt = MSBDCrashRepSanitize(DMCrashBuildBacktraceText(body));
            dispatch_async(dispatch_get_main_queue(), ^{
                DMCrashReportWindow *me = weakSelf;
                if (!me) return;
                me->_symbolicating = NO;
                me->_backtraceText = bt;
                if (me->_tabs.selectedSegmentIndex == 1) me->_textView.text = bt;
            });
        });
        return;
    }
    if (!_rawSanitizedText) {
        if (!_ipsData.length && _ipsPath.length) _ipsData = [NSData dataWithContentsOfFile:_ipsPath];
        NSString *raw = _ipsData.length ? [[NSString alloc] initWithData:_ipsData encoding:NSUTF8StringEncoding] : nil;
        _rawSanitizedText = raw.length ? MSBDCrashRepSanitize(raw) : @"No raw .ips file for this event.";
    }
    _textView.text = _rawSanitizedText;
}

- (void)dm_tabChanged {
    [self dm_applySelectedTab];
}

- (void)dm_copyReport {
    [UIPasteboard generalPasteboard].string = [self dm_exportableSanitizedReport];
    [_copyBtn setTitle:@"Copied" forState:UIControlStateNormal];
    __weak UIButton *wb = _copyBtn;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [wb setTitle:@"Copy Report" forState:UIControlStateNormal];
    });
}

- (void)dm_shareReport {
    NSString *sanitized = [self dm_exportableSanitizedReport];
    UIWindow *layerWin = MSBDNativeLayerWindow();
    if (!sanitized.length || !layerWin.rootViewController) return;
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[sanitized] applicationActivities:nil];
    av.popoverPresentationController.sourceView = _shareBtn;
    av.popoverPresentationController.sourceRect = _shareBtn.bounds;
    [layerWin.rootViewController presentViewController:av animated:YES completion:nil];
}

- (void)dm_reopenApp {
    NSString *bid = _summary.bundleID;
    [self close];
    if (bid.length) MSBDOpenApp(bid);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    CGFloat tb = self.titleBarHeight, botH = 44.0, w = b.size.width;
    _toolbarBack.frame = CGRectMake(0, 0, w, tb);
    _toolbar.frame = CGRectMake(0, 0, w, tb);
    CGFloat tabsW = MIN(300.0, MAX(180.0, w - 160.0));
    _tabs.frame = CGRectMake(MAX(82.0, (w - tabsW) / 2.0), (tb - 30.0) / 2.0, tabsW, 30.0);
    _textView.frame = CGRectMake(0, tb, w, MAX(0.0, b.size.height - tb - botH));
    _bottomBar.frame = CGRectMake(0, b.size.height - botH, w, botH);

    _copyBtn.frame = CGRectMake(16.0, 7.0, 102.0, 30.0);
    _shareBtn.frame = CGRectMake(126.0, 7.0, 72.0, 30.0);
    if (!_reopenBtn.hidden) {
        _reopenBtn.frame = CGRectMake(w - 96.0, 7.0, 80.0, 30.0);
    }
}
@end

// ---- The crash notice card (1.8.9.9, 182; common/CrashNotice.h says why it is not a UIAlertController) ----
// A Mac-style card (the app's icon, the title in bold, the text, Ignore at the left edge, Report… / Reopen at the right edge, the default one
// blue) on the same marked alert window as before (MSBD_ALERT_ID, UIWindowLevelAlert + 9: one at a time, closed at the lock, Guided Access),
// without a dim layer. The window answers touches only on the card (beside it they reach the apps and the Home Screen below), never becomes the
// key window (the apps keep the keyboard), and the card follows a Light / Dark switch while it shows.
static UIUserInterfaceStyle DMCrashNoticeStyle(void) {   // (as the menus take it: SpringBoard's own windows can be held dark, the screen's trait is the setting)
    UIUserInterfaceStyle s = [UIScreen mainScreen].traitCollection.userInterfaceStyle;
    return s == UIUserInterfaceStyleUnspecified ? UIUserInterfaceStyleLight : s;
}
static UIColor *DMCrashNoticeColor(CGFloat light, CGFloat dark) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) {
        return [UIColor colorWithWhite:(t.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light) alpha:1.0];
    }];
}

@interface DMCrashNoticeWindow : UIWindow
@property (nonatomic, weak) UIView *card;
@end
@implementation DMCrashNoticeWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *h = [super hitTest:p withEvent:e], *c = self.card;
    return (h && c && [h isDescendantOfView:c]) ? h : nil;   // (beside the card: whatever is below)
}
- (BOOL)canBecomeKeyWindow { return NO; }
@end

@interface DMCrashNoticeCard : UIView
@property (nonatomic, copy) void (^tapped)(int button);
- (instancetype)initWithIcon:(UIImage *)icon title:(NSString *)title message:(NSString *)message buttons:(const int *)buttons count:(int)n defaultButton:(int)def;
- (void)setMessage:(NSString *)message;
- (void)setDefaultButton:(int)def;
@end
@implementation DMCrashNoticeCard {
    UIImageView *_icon;
    UILabel *_title, *_message;
    NSArray<UIButton *> *_buttons;
    int _default;
}
- (instancetype)initWithIcon:(UIImage *)icon title:(NSString *)title message:(NSString *)message buttons:(const int *)buttons count:(int)n defaultButton:(int)def {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.backgroundColor = DMCrashNoticeColor(0.955, 0.175);
    self.layer.cornerRadius = 12.0;
    self.layer.borderWidth = 0.5;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.32;
    self.layer.shadowRadius = 22.0;
    self.layer.shadowOffset = CGSizeMake(0, 10.0);
    _icon = [[UIImageView alloc] initWithImage:icon];
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    _icon.isAccessibilityElement = NO;
    [self addSubview:_icon];
    _title = [UILabel new];
    _title.font = [UIFont boldSystemFontOfSize:15.0];
    _title.textColor = [UIColor labelColor];
    _title.numberOfLines = 0;
    _title.text = title;
    _title.accessibilityTraits = UIAccessibilityTraitHeader;
    [self addSubview:_title];
    _message = [UILabel new];
    _message.font = [UIFont systemFontOfSize:13.0];
    _message.textColor = [UIColor secondaryLabelColor];
    _message.numberOfLines = 8;
    _message.text = message;
    [self addSubview:_message];
    NSMutableArray *bs = [NSMutableArray array];
    for (int i = 0; i < n; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = buttons[i];
        [b setTitle:@(MSBDCrashNoticeTitle(buttons[i])) forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        b.layer.cornerRadius = 6.0;
        [b addTarget:self action:@selector(dm_tap:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:b];
        [bs addObject:b];
    }
    _buttons = bs;
    self.accessibilityViewIsModal = YES;   // (VoiceOver stays in the card; the apps stay active)
    self.shouldGroupAccessibilityChildren = YES;
    [self setDefaultButton:def];
    [self dm_resolveLayerColors];
    return self;
}
- (void)dm_tap:(UIButton *)b { void (^t)(int) = self.tapped; self.tapped = nil; if (t) t((int)b.tag); }   // (once: a second tap while it closes does nothing)
- (void)setMessage:(NSString *)message { _message.text = message; [self dm_fit]; }
- (void)setDefaultButton:(int)def {
    _default = def;
    for (UIButton *b in _buttons) {
        BOOL d = (int)b.tag == def;
        b.backgroundColor = d ? [UIColor systemBlueColor] : DMCrashNoticeColor(1.0, 0.36);
        [b setTitleColor:(d ? [UIColor whiteColor] : [UIColor labelColor]) forState:UIControlStateNormal];
        b.layer.borderWidth = d ? 0.0 : 0.5;
        b.accessibilityTraits = d ? (UIAccessibilityTraitButton | UIAccessibilityTraitSelected) : UIAccessibilityTraitButton;
    }
    [self dm_resolveLayerColors];
}
- (void)dm_resolveLayerColors {   // (layer colours are fixed values: taken again for the card's current style)
    UITraitCollection *t = self.traitCollection;
    self.layer.borderColor = [[UIColor separatorColor] resolvedColorWithTraitCollection:t].CGColor;
    for (UIButton *b in _buttons) b.layer.borderColor = [[UIColor separatorColor] resolvedColorWithTraitCollection:t].CGColor;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self dm_resolveLayerColors];
}
// The card's size for its text (width from the screen it is on), centred in its window; the buttons in one row under the text.
- (void)dm_fit {
    UIView *host = self.superview;
    if (!host) return;
    CGFloat W = MIN(440.0, MAX(280.0, host.bounds.size.width - 40.0)), pad = 20.0, iconS = 52.0, tx = pad + iconS + 14.0, tw = W - tx - pad;
    CGSize ts = [_title sizeThatFits:CGSizeMake(tw, CGFLOAT_MAX)], ms = [_message sizeThatFits:CGSizeMake(tw, CGFLOAT_MAX)];
    _icon.frame = CGRectMake(pad, pad, iconS, iconS);
    _title.frame = CGRectMake(tx, pad, tw, ceil(ts.height));
    CGFloat y = CGRectGetMaxY(_title.frame);
    BOOL hasMsg = _message.text.length > 0;
    _message.hidden = !hasMsg;
    if (hasMsg) { _message.frame = CGRectMake(tx, y + 5.0, tw, ceil(ms.height)); y = CGRectGetMaxY(_message.frame); }
    CGFloat by = MAX(y, pad + iconS) + 18.0, bh = 28.0, right = W - pad;
    for (NSInteger i = (NSInteger)_buttons.count - 1; i >= 0; i--) {   // (right group from the right edge; the first button at the left edge)
        UIButton *b = _buttons[(NSUInteger)i];
        CGFloat bw = MAX(84.0, ceil([b.titleLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX, bh)].width) + 28.0);
        if (i == 0 && _buttons.count > 1) { b.frame = CGRectMake(pad, by, bw, bh); break; }
        b.frame = CGRectMake(right - bw, by, bw, bh);
        right -= bw + 10.0;
    }
    CGFloat H = by + bh + 16.0;
    self.bounds = CGRectMake(0, 0, W, H);
    self.center = CGPointMake(round(CGRectGetMidX(host.bounds)), round(CGRectGetMidY(host.bounds)));
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:12.0].CGPath;
}
@end

@interface DMCrashNoticeHost : UIView
@end
@implementation DMCrashNoticeHost
- (void)layoutSubviews {   // (a turn of the iPad: the card re-centred and re-sized for the new width)
    [super layoutSubviews];
    for (UIView *v in self.subviews) if ([v isKindOfClass:[DMCrashNoticeCard class]]) [(DMCrashNoticeCard *)v dm_fit];
}
@end

// The card's icon: the app's own (as SpringBoard draws it), else a generic one.
static UIImage *DMCrashNoticeIcon(NSString *bundleID) {
    UIImage *i = bundleID.length ? MSBDCoreAppIcon(bundleID) : nil;
    if (i) return i;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:40.0 weight:UIImageSymbolWeightRegular];
    UIImage *g = [UIImage systemImageNamed:@"exclamationmark.triangle.fill" withConfiguration:cfg];
    return [g imageWithTintColor:[UIColor systemYellowColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
}

// Shows a card on a new marked alert window and returns the window (shown). `tapped` runs once, after the window is hidden, with the button.
// The window follows Light / Dark twice a second while it is up (nothing runs once it is hidden).
static UIWindow *DMCrashNoticeShow(NSString *bundleID, NSString *title, NSString *message, const int *buttons, int n, int def,
                                   DMCrashNoticeCard *__strong *outCard, void (^tapped)(UIWindow *w, int button)) {
    UIWindowScene *scene = MSBDMainWindowScene();   // (as MSBDMakeAlertWindow: the iPad's own screen, the same mark and level)
    DMCrashNoticeWindow *w = scene ? [[DMCrashNoticeWindow alloc] initWithWindowScene:scene] : [[DMCrashNoticeWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    w.accessibilityIdentifier = MSBD_ALERT_ID;
    w.windowLevel = UIWindowLevelAlert + 9.0;
    w.backgroundColor = [UIColor clearColor];
    w.overrideUserInterfaceStyle = DMCrashNoticeStyle();
    UIViewController *vc = [UIViewController new];
    DMCrashNoticeHost *host = [[DMCrashNoticeHost alloc] initWithFrame:w.bounds];
    host.backgroundColor = [UIColor clearColor];
    host.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    vc.view = host;
    w.rootViewController = vc;
    DMCrashNoticeCard *card = [[DMCrashNoticeCard alloc] initWithIcon:DMCrashNoticeIcon(bundleID) title:title message:message buttons:buttons count:n defaultButton:def];
    __weak UIWindow *weakW = w;
    card.tapped = ^(int b) { UIWindow *ww = weakW; if (!ww) return; ww.hidden = YES; if (tapped) tapped(ww, b); };
    [host addSubview:card];
    w.card = card;
    w.hidden = NO;
    [card dm_fit];
    card.alpha = 0.0;
    if (!UIAccessibilityIsReduceMotionEnabled()) card.transform = CGAffineTransformMakeScale(1.04, 1.04);
    [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ card.alpha = 1.0; card.transform = CGAffineTransformIdentity; } completion:nil];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, card);
    __block void (^follow)(void);
    void (^body)(void) = ^{
        UIWindow *ww = weakW;
        if (!ww || ww.hidden) { follow = nil; return; }
        UIUserInterfaceStyle s = DMCrashNoticeStyle();
        if (ww.overrideUserInterfaceStyle != s) { ww.overrideUserInterfaceStyle = s; DMLog(s == UIUserInterfaceStyleDark ? @"[crashrep] notice card follows the appearance (dark)" : @"[crashrep] notice card follows the appearance (light)"); }
        void (^again)(void) = follow;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
    };
    follow = body;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), body);
    if (outCard) *outCard = card;
    return w;
}

static void DMCrashReportOpen(MSBDCrashSummary *summary, NSString *ipsPath, NSData *ipsData) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ DMCrashReportOpen(summary, ipsPath, ipsData); });
        return;
    }
    if (!summary && ipsPath.length) {
        if (!ipsData) ipsData = [NSData dataWithContentsOfFile:ipsPath];
        summary = MSBDCrashReporterSummarizeData(ipsData, DMCrashMapText(), nil);
    }
    if (!summary) return;
    DMCrashResolveSummaryDisplayName(summary);

    // Respect Finder / native-window crash guard rule (test-nativehooks.sh).
    if (!MSBDNativeMayOpen(@"Crash Reporter")) {
        if (!MSBDAlertLockedOrCovered() && !MSBDAlertBusy(nil)) {
            NSString *msg = [NSString stringWithFormat:@"%@\n%@", summary.plainCause ?: @"", summary.whereText ?: @""];
            if (MSBD_CRASH_NOTICE_CARD) {   // (1.8.9.9, 182: the card; it holds no app inactive)
                int bs[3]; int n = MSBDCrashNoticeButtons(kMSBDCNFallback, 0, 0, bs);
                UIWindow *cw = DMCrashNoticeShow(summary.bundleID, summary.headline, MSBDCrashRepSanitize(msg), bs, n, MSBDCrashNoticeDefault(kMSBDCNFallback, 0, 0), NULL,
                                                 ^(UIWindow *ww, int btn) {
                    if (gCrashAlertWindow == ww) gCrashAlertWindow = nil;
                    if (btn == kMSBDCNCopy) [UIPasteboard generalPasteboard].string = MSBDCrashRepSanitize(msg);
                });
                gCrashAlertWindow = cw;   // (nothing else holds it: it was gone as soon as it was made)
                DMLog(@"[crashrep] notice card: fallback (the Report window may not open)");
                MSBDAlertCloseOnLock(cw, ^{ if (gCrashAlertWindow == cw) gCrashAlertWindow = nil; });
                return;
            }
            UIWindow *fw = MSBDMakeAlertWindow(UIWindowLevelAlert + 9.0);
            UIAlertController *a = [UIAlertController alertControllerWithTitle:summary.headline message:MSBDCrashRepSanitize(msg) preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"Copy Report" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
                [UIPasteboard generalPasteboard].string = MSBDCrashRepSanitize(msg);
                fw.hidden = YES;
            }]];
            [a addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { fw.hidden = YES; }]];
            [fw.rootViewController presentViewController:a animated:YES completion:nil];
            MSBDAlertCloseOnLock(fw, nil);
        }
        return;
    }

    if (gCrashReportWin && gCrashReportWin.superview) {
        [gCrashReportWin dm_reloadWithSummary:summary ipsPath:ipsPath ipsData:ipsData];
        [gCrashReportWin show];
        return;
    }

    CGRect desk = MSBDNativeDesktop();
    CGFloat w = MIN(620.0, MAX(480.0, desk.size.width - 40.0));
    CGFloat h = MIN(520.0, MAX(360.0, desk.size.height - 60.0));
    CGRect frame = CGRectMake(round(CGRectGetMidX(desk) - w / 2.0), round(CGRectGetMidY(desk) - h / 2.0), w, h);
    gCrashReportWin = [[DMCrashReportWindow alloc] initWithSummary:summary ipsPath:ipsPath ipsData:ipsData frame:frame];
    [gCrashReportWin show];
}

MSBD_INTERNAL void MSBDCrashReporterOpen(MSBDCrashSummary *summary, NSString *ipsPath, NSData *ipsData) {
    DMCrashReportOpen(summary, ipsPath, ipsData);
}

// ---- Compact Mac Alert Presentation ----
__attribute__((visibility("hidden"))) BOOL MSBDWebAppWaitsForEngine(NSString *bundleID);   // (514b: MSBDWebAppDock.m)
static void DMCrashPresentAlert(MSBDCrashSummary *summary, NSString *ipsPath, NSData *ipsData) {
    if (!summary || !gCrashRepOn || DMCrashRepSkipped()) return;
    // 514b: iPadOS starts apps ahead, a web app too while an update still fetches its engine: dyld ends it at once, and the card named an app that
    // nobody had opened. Its tap has words of its own; the report stays in the list.
    if (summary.byDyld && MSBDWebAppWaitsForEngine(summary.bundleID)) {
        DMLog([NSString stringWithFormat:@"[crashrep] %@: started without its engine: no notice", summary.bundleID]);
        return;
    }
    if (!gCrashRateLimiter) gCrashRateLimiter = [MSBDCrashRateLimiter new];

    double now = CACurrentMediaTime();
    int crashCount = 1;
    BOOL defaultIgnore = NO;
    NSString *rateKey = summary.bundleID.length ? summary.bundleID : (summary.procName ?: @"_app_");
    // (first: a crash that gets no card counts for no limit, or a few behind the Lock Screen kept the next ones quiet for two minutes after it)
    BOOL its = (gCrashOpenCard || gCrashOpenAlert) && [gCrashOpenAlertBundle isEqualToString:rateKey];
    if (!its && (MSBDAlertLockedOrCovered() || MSBDAlertBusy(gCrashAlertWindow))) return;
    MSBDRateDecision dec = [gCrashRateLimiter evaluateBundle:rateKey at:now outCount:&crashCount outDefaultIgnore:&defaultIgnore];

    if (dec == MSBDRateSuppressed) return;

    if (dec == MSBDRateCoalesceUpdate) {
        DMCrashNoticeCard *card = (DMCrashNoticeCard *)gCrashOpenCard;
        if (MSBD_CRASH_NOTICE_CARD && card && [gCrashOpenAlertBundle isEqualToString:rateKey]) {   // (1.8.9.9, 182: the card's text)
            char pre[32]; MSBDCrashNoticeCountPrefix(pre, sizeof pre, crashCount);
            NSMutableString *msg = [NSMutableString stringWithFormat:@"%s%@", pre, summary.plainCause ?: @""];
            if (summary.tweaksOnStack.count > 0) [msg appendFormat:@"\nTweaks on stack: %@", [summary.tweaksOnStack componentsJoinedByString:@", "]];
            [card setMessage:msg];
            if (defaultIgnore) [card setDefaultButton:kMSBDCNIgnore];
            DMLog([NSString stringWithFormat:@"[crashrep] notice card: the same app again (%d times)%@", crashCount, defaultIgnore ? @", Ignore is the default now" : @""]);
        }
        if (gCrashOpenAlert && [gCrashOpenAlertBundle isEqualToString:rateKey]) {
            NSMutableString *msg = [NSMutableString stringWithFormat:@"(%d times) %@", crashCount, summary.plainCause ?: @""];
            if (summary.tweaksOnStack.count > 0) {
                [msg appendFormat:@"\nTweaks on stack: %@", [summary.tweaksOnStack componentsJoinedByString:@", "]];
            }
            gCrashOpenAlert.message = msg;
            if (defaultIgnore && gCrashOpenAlert.actions.count > 0) {
                gCrashOpenAlert.preferredAction = gCrashOpenAlert.actions.firstObject; // Ignore
            }
        }
        return; // Always suppress opening a second modal inside the 60 s per-app window (even if user already tapped Ignore).
    }

    if (dec == MSBDRateStormSummary) {
        if (MSBD_CRASH_NOTICE_CARD) {   // (1.8.9.9, 182: the card)
            int bs[3]; int n = MSBDCrashNoticeButtons(kMSBDCNStorm, 0, 0, bs);
            UIWindow *cw = DMCrashNoticeShow(nil, @"Multiple Apps Quit Unexpectedly", @"Several processes crashed within two minutes. Further popups are paused briefly.",
                                             bs, n, MSBDCrashNoticeDefault(kMSBDCNStorm, 0, 0), NULL, ^(UIWindow *ww, int btn) {
                if (gCrashAlertWindow == ww) gCrashAlertWindow = nil;
                if (btn == kMSBDCNSettings) MSBDOpenStatusBarSettings(0);
            });
            gCrashAlertWindow = cw;
            DMLog(@"[crashrep] notice card: storm summary");
            MSBDAlertCloseOnLock(cw, ^{ if (gCrashAlertWindow == cw) gCrashAlertWindow = nil; });
            return;
        }
        UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 9.0);
        gCrashAlertWindow = w;
        UIAlertController *storm = [UIAlertController alertControllerWithTitle:@"Multiple Apps Quit Unexpectedly"
                                                                       message:@"Several processes crashed within two minutes. Further popups are paused briefly."
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [storm addAction:[UIAlertAction actionWithTitle:@"Ignore" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            w.hidden = YES; if (gCrashAlertWindow == w) gCrashAlertWindow = nil;
        }]];
        [storm addAction:[UIAlertAction actionWithTitle:@"Settings…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            w.hidden = YES; if (gCrashAlertWindow == w) gCrashAlertWindow = nil;
            MSBDOpenStatusBarSettings(0);
        }]];
        [w.rootViewController presentViewController:storm animated:YES completion:nil];
        MSBDAlertCloseOnLock(w, ^{ if (gCrashAlertWindow == w) gCrashAlertWindow = nil; });
        return;
    }

    NSMutableString *bodyMsg = [NSMutableString string];
    if (summary.plainCause.length) [bodyMsg appendString:summary.plainCause];
    if (summary.tweaksOnStack.count > 0) {
        [bodyMsg appendFormat:@"%@Tweaks on stack: %@", bodyMsg.length ? @"\n" : @"", [summary.tweaksOnStack componentsJoinedByString:@", "]];
    }

    if (MSBD_CRASH_NOTICE_CARD) {   // (1.8.9.9, 182: the card, same buttons, handlers and default as the alert below; it holds no app inactive)
        BOOL hasReport = ipsPath.length || ipsData.length || summary.isLaunchRefusal || summary.isForegroundJetsam;
        BOOL canReopen = summary.canReopen && summary.bundleID.length;
        NSString *reopenBid = summary.bundleID;
        int bs[3]; int n = MSBDCrashNoticeButtons(kMSBDCNApp, hasReport, canReopen, bs);
        DMCrashNoticeCard *card = nil;
        UIWindow *cw = DMCrashNoticeShow(summary.bundleID, summary.headline, bodyMsg, bs, n, MSBDCrashNoticeDefault(kMSBDCNApp, canReopen, defaultIgnore), &card,
                                         ^(UIWindow *ww, int btn) {
            if (gCrashAlertWindow == ww) { gCrashAlertWindow = nil; gCrashOpenCard = nil; gCrashOpenAlertBundle = nil; }
            DMLog([NSString stringWithFormat:@"[crashrep] notice card: %s", MSBDCrashNoticeTitle(btn)]);
            if (btn == kMSBDCNReport) DMCrashReportOpen(summary, ipsPath, ipsData);
            else if (btn == kMSBDCNReopen) MSBDOpenApp(reopenBid);
        });
        gCrashAlertWindow = cw;
        gCrashOpenCard = card;
        gCrashOpenAlertBundle = [rateKey copy];
        DMLog([NSString stringWithFormat:@"[crashrep] notice card: an app quit (%d buttons, default %s)", n,
               MSBDCrashNoticeTitle(MSBDCrashNoticeDefault(kMSBDCNApp, canReopen, defaultIgnore))]);
        MSBDAlertCloseOnLock(cw, ^{
            if (gCrashAlertWindow == cw) { gCrashAlertWindow = nil; gCrashOpenCard = nil; gCrashOpenAlertBundle = nil; }
        });
        return;
    }

    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 9.0);
    gCrashAlertWindow = w;
    gCrashOpenAlertBundle = [rateKey copy];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:summary.headline message:bodyMsg preferredStyle:UIAlertControllerStyleAlert];
    gCrashOpenAlert = alert;

    UIAlertAction *ignoreAct = [UIAlertAction actionWithTitle:@"Ignore" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
        w.hidden = YES;
        if (gCrashAlertWindow == w) { gCrashAlertWindow = nil; gCrashOpenAlert = nil; gCrashOpenAlertBundle = nil; }
    }];
    [alert addAction:ignoreAct];

    if (ipsPath.length || ipsData.length || summary.isLaunchRefusal || summary.isForegroundJetsam) {
        UIAlertAction *repAct = [UIAlertAction actionWithTitle:@"Report…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            w.hidden = YES;
            if (gCrashAlertWindow == w) { gCrashAlertWindow = nil; gCrashOpenAlert = nil; gCrashOpenAlertBundle = nil; }
            DMCrashReportOpen(summary, ipsPath, ipsData);
        }];
        [alert addAction:repAct];
    }

    UIAlertAction *reopenAct = nil;
    if (summary.canReopen && summary.bundleID.length) {
        NSString *reopenBid = summary.bundleID;
        reopenAct = [UIAlertAction actionWithTitle:@"Reopen" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            w.hidden = YES;
            if (gCrashAlertWindow == w) { gCrashAlertWindow = nil; gCrashOpenAlert = nil; gCrashOpenAlertBundle = nil; }
            MSBDOpenApp(reopenBid);
        }];
        [alert addAction:reopenAct];
    }

    alert.preferredAction = (!defaultIgnore && reopenAct) ? reopenAct : ignoreAct;
    [w.rootViewController presentViewController:alert animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{
        if (gCrashAlertWindow == w) { gCrashAlertWindow = nil; gCrashOpenAlert = nil; gCrashOpenAlertBundle = nil; }
    });
}

// ---- Directory Scanner & Dormant Vnode Watcher ----
static const double kCrashNews = 180.0;   // (s: a report older than this gets no card)
static NSMutableDictionary<NSString *, NSNumber *> *gCrashTries = nil;   // reports still being written: how often each was looked at (the scan's queue only)
static void DMCrashScanDirectory(BOOL startupSpringBoardOnly) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:@MSBD_CRASH_LOGS_PATH error:nil];
    if (!names.count) return;

    BOOL includeDaemons = gCrashDaemonsOn;
    double nowEpoch = [[NSDate date] timeIntervalSince1970];

    os_unfair_lock_lock(&gCrashStateLock);
    DMCrashLoadPersistedStateLocked();
    double kept = gCrashWatermarkEpoch, watermark = gCrashWatermarkEpoch = MSBDCrashMarkNow(kept, nowEpoch, kCrashNews);
    NSSet<NSString *> *knownBundles = gCrashKnownAppBundles;
    NSSet<NSString *> *knownNames = gCrashKnownAppNames;
    NSSet<NSNumber *> *fgPids = gCrashActiveFgPids;
    NSSet<NSString *> *fgNames = gCrashActiveFgNames;
    os_unfair_lock_unlock(&gCrashStateLock);

    BOOL stateDirty = watermark != kept;   // (a mark of a day still to come, put right)
    double newWatermark = watermark;
    __block BOOL again = NO;

    for (NSString *fn in names) {
        if (![fn hasSuffix:@".ips"] && ![fn hasSuffix:@".ips.beta"]) continue;
        NSString *full = [@MSBD_CRASH_LOGS_PATH stringByAppendingPathComponent:fn];
        NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
        double mtime = [attrs[NSFileModificationDate] timeIntervalSince1970];
        if (startupSpringBoardOnly) {
            if (![fn hasPrefix:@"SpringBoard-"] || (nowEpoch - mtime) > kCrashNews) continue;
        } else {
            if (mtime + 1.0 < watermark && !gCrashTries[fn]) continue;
        }

        os_unfair_lock_lock(&gCrashStateLock);
        BOOL alreadySeen = [gCrashSeenFiles containsObject:fn];
        if (!alreadySeen) {
            [gCrashSeenFiles addObject:fn];
            gCrashWatermarkEpoch = MSBDCrashMarkRaised(gCrashWatermarkEpoch, mtime, nowEpoch);
            newWatermark = gCrashWatermarkEpoch;
            stateDirty = YES;
        }
        os_unfair_lock_unlock(&gCrashStateLock);
        if (alreadySeen || (nowEpoch - mtime) > kCrashNews) continue;   // (one written while nobody looked -- Safe Mode, the tweak off -- counts as read: its card came hours later, with the next report of any app)

        void (^notYet)(void) = ^{   // (half a file: it counted as read and its card never came. Not read yet, then; looked at again, five times a second apart)
            int tries = [gCrashTries[fn] intValue] + 1;
            if (!gCrashTries) gCrashTries = [NSMutableDictionary dictionary];
            gCrashTries[fn] = tries > 5 ? nil : @(tries);
            if (tries > 5) return;
            os_unfair_lock_lock(&gCrashStateLock);
            [gCrashSeenFiles removeObject:fn];
            os_unfair_lock_unlock(&gCrashStateLock);
            again = YES;
        };
        int fd = open(full.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
        if (fd < 0) continue;
        uint8_t head[512];
        ssize_t n = read(fd, head, sizeof(head));
        close(fd);
        if (n <= 0) { notYet(); continue; }

        NSString *bug = nil, *app = nil;
        BOOL accepted = MSBDCrashHeaderAcceptsBytes(head, (size_t)n, includeDaemons, ^BOOL(NSString *procName, int pid) {
            if (!procName.length || MSBDCrashIsKnownBackgroundDaemon(procName)) return NO;
            if (knownNames.count > 0) {
                return [knownNames containsObject:procName] || [fgNames containsObject:procName] || (pid > 0 && [fgPids containsObject:@(pid)]);
            }
            return YES;
        }, &bug, &app);
        if (!accepted) { if (!bug) notYet(); continue; }   // (no kind of report known: its first line is not whole)

        NSData *ipsData = [NSData dataWithContentsOfFile:full];
        NSDictionary *body = MSBDBlameBodyFromData(ipsData);
        if (!body) { notYet(); continue; }
        [gCrashTries removeObjectForKey:fn];
        MSBDCrashSummary *sum = MSBDCrashReporterSummarizeBody(body, DMCrashMapText(), nil);
        if (!sum) continue;
        DMCrashResolveSummaryDisplayName(sum);
        if ([bug isEqualToString:@"298"] && ![fgNames containsObject:sum.procName] && !(sum.pid > 0 && [fgPids containsObject:@(sum.pid)])) {
            continue;
        }
        if (!MSBDCrashSummaryAllowedForUserPopup(sum, body, includeDaemons, knownBundles, knownNames)) {
            continue;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if ([sum.procName isEqualToString:@"SpringBoard"]) {
                gLatestSpringBoardIPSPath = full;
                NSDictionary *guardRec = MSBDCrashRecord();   // (at every look: a report that was written after the start's came up beside the guard's notice, 692)
                if (MSBDExplainAction() != 0 && guardRec && ![guardRec[@"shown"] boolValue]) {
                    // Yield popup to CrashNotice.m; MSBDOpenLatestSpringBoardCrashReport serves its "View Crash Report..." button.
                    return;
                }
            }
            if (!gCrashJoinTracker) gCrashJoinTracker = [MSBDCrashJoinTracker new];
            double tNow = CACurrentMediaTime();
            if ([gCrashJoinTracker wasUserInitiatedQuitForBundle:sum.bundleID pid:sum.pid at:tNow]) return;
            [gCrashJoinTracker consumeMatchingExitForIPS:sum at:tNow];
            DMCrashPresentAlert(sum, full, ipsData);
        });
    }

    if (again) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), gCrashRepQueue, ^{ DMCrashScanDirectory(startupSpringBoardOnly); });
    if (stateDirty) {
        NSArray *seenSnapshot = nil;
        os_unfair_lock_lock(&gCrashStateLock);
        seenSnapshot = [gCrashSeenFiles.allObjects copy];
        newWatermark = gCrashWatermarkEpoch;
        os_unfair_lock_unlock(&gCrashStateLock);
        DMCrashSavePersistedStateSnapshot(seenSnapshot, newWatermark);
    }
}

static void DMCrashUpdateVnodeWatcher(void) {
    if (MSBDIsInCtor()) return;
    BOOL want = gCrashRepOn && !DMCrashRepSkipped();
    if (!want) {
        if (gCrashVnodeSource) {
            dispatch_source_cancel(gCrashVnodeSource);
            gCrashVnodeSource = nil;
        }
        return;
    }
    if (gCrashVnodeSource) return;
    int fd = open(MSBD_CRASH_LOGS_PATH, O_EVTONLY | O_CLOEXEC);
    if (fd < 0) return;
    gCrashDirFD = fd;
    if (!gCrashRepQueue) {
        gCrashRepQueue = dispatch_queue_create("com.besiktasliseba.msbd.crashrep", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE, gCrashRepQueue);
    if (!src) {
        close(fd);
        gCrashDirFD = -1;
        return;
    }
    dispatch_source_set_event_handler(src, ^{
        // Wait briefly (250 ms) so osanalyticshelper finishes renaming the atomic .ips file.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), gCrashRepQueue, ^{
            DMCrashScanDirectory(NO);
        });
    });
    dispatch_source_set_cancel_handler(src, ^{
        close(fd);
        if (gCrashDirFD == fd) gCrashDirFD = -1;
    });
    dispatch_resume(src);
    gCrashVnodeSource = src;
}

// ---- Exported Entry Point for CrashNotice.m & Settings Picker ----
MSBD_EXPORT void MSBDOpenLatestSpringBoardCrashReport(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *path = gLatestSpringBoardIPSPath;
        if (!path.length) {
            NSFileManager *fm = [NSFileManager defaultManager];
            NSDate *bestDate = nil;
            for (NSString *fn in [fm contentsOfDirectoryAtPath:@MSBD_CRASH_LOGS_PATH error:nil] ?: @[]) {
                if (![fn hasPrefix:@"SpringBoard-"] || (![fn hasSuffix:@".ips"] && ![fn hasSuffix:@".ips.beta"])) continue;
                NSString *full = [@MSBD_CRASH_LOGS_PATH stringByAppendingPathComponent:fn];
                NSDate *mt = [fm attributesOfItemAtPath:full error:nil][NSFileModificationDate];
                if (mt && (!bestDate || [mt compare:bestDate] == NSOrderedDescending)) {
                    bestDate = mt;
                    path = full;
                }
            }
        }
        if (path.length) DMCrashReportOpen(nil, path, nil);
    });
}

static void DMCrashEnsureIPC(void) {
    if (gCrashIPCReady || MSBDIsInCtor()) return;
    gCrashIPCReady = YES;
    static int openTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_CRASH_OPEN_REPORT_NOTE, &openTok, dispatch_get_main_queue(), ^(int t) {
        NSString *pick = [[NSString stringWithContentsOfFile:@MSBD_CRASH_PICK_CACHE_PATH encoding:NSUTF8StringEncoding error:nil]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        unlink(MSBD_CRASH_PICK_CACHE_PATH);
        if (pick.length && [pick hasPrefix:@MSBD_CRASH_LOGS_PATH] && ![pick containsString:@".."]) {
            DMCrashReportOpen(nil, pick, nil);
        }
    });

    static BOOL startupChecked = NO;
    if (!startupChecked) {
        startupChecked = YES;
        // (after the crash guard's own look at 8 s: before it, nobody knew yet that it would act, and one crash had two alerts, 692)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(9.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (!gCrashRepOn || DMCrashRepSkipped()) return;
            DMCrashRefreshAppSnapshotOnMain();
            if (!gCrashRepQueue) {
                gCrashRepQueue = dispatch_queue_create("com.besiktasliseba.msbd.crashrep", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
            }
            dispatch_async(gCrashRepQueue, ^{ DMCrashScanDirectory(YES); });
        });
    }
}

MSBD_INTERNAL void MSBDCrashReporterRecordUserQuit(NSString *bundleID, int pid) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ MSBDCrashReporterRecordUserQuit(bundleID, pid); });
        return;
    }
    if (!gCrashJoinTracker) gCrashJoinTracker = [MSBDCrashJoinTracker new];
    [gCrashJoinTracker noteUserInitiatedQuitForBundle:bundleID pid:pid at:CACurrentMediaTime()];
}

static void DMCrashSchedulePendingExitFlushOnMain(MSBDPendingExit *pe) {
    if (!gCrashJoinTracker) gCrashJoinTracker = [MSBDCrashJoinTracker new];
    [gCrashJoinTracker noteProcessExit:pe];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.95 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSArray<MSBDCrashSummary *> *matured = [gCrashJoinTracker flushMaturedSilentExitsAt:CACurrentMediaTime()];
        for (MSBDCrashSummary *s in matured) {
            DMCrashPresentAlert(s, nil, nil);
        }
    });
}

MSBD_INTERNAL void MSBDCrashReporterNoteAppExit(SBApplication *app, NSString *bid, id context, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit) {
    if (!gCrashRepOn || DMCrashRepSkipped() || !bid.length) return;
    if (!gCrashJoinTracker) gCrashJoinTracker = [MSBDCrashJoinTracker new];
    double now = CACurrentMediaTime();
    if (wasVoluntaryQuit) {
        [gCrashJoinTracker noteUserInitiatedQuitForBundle:bid pid:0 at:now];
        DMCrashRefreshAppSnapshotOnMain();
        return;
    }

    if ([MSBDSystemHiddenApps() containsObject:bid]) return;
    MSBDPendingExit *pe = [MSBDPendingExit new];
    pe.bundleID = bid;
    pe.appName = [MSBDCall(app, @"displayName") isKindOfClass:[NSString class]] ? MSBDCall(app, @"displayName") : bid;
    pe.domain = domain;
    pe.code = code;
    pe.exitTime = now;
    id under = MSBDCall(context, @"underlyingContext");
    id procHandle = MSBDCall(under, @"process");
    if ([procHandle respondsToSelector:@selector(pid)]) {
        pe.pid = ((int (*)(id, SEL))objc_msgSend)(procHandle, @selector(pid));
    }
    // in view: by the ways above now, or at the last look (Stage Manager's and MilkyWay4's windows, a half of Split View, a display's: they counted as in the background)
    pe.wasForeground = DMCrashAppInView(bid, MSBDCall(app, @"processState"), [MSBDFrontApp() bundleIdentifier]) || (pe.pid > 0 && [gCrashActiveFgPids containsObject:@(pe.pid)]);
    if (pe.wasForeground) {
        if (!gCrashEndedInView) gCrashEndedInView = [NSMutableDictionary dictionary];
        if (pe.pid > 0) gCrashEndedInView[@(pe.pid)] = @(now);
        for (NSString *n in DMCrashNamesOf(app)) gCrashEndedInView[n] = @(now);
    }

    NSNumber *knownStart = (pe.pid > 0 && gCrashKnownRunningStart) ? gCrashKnownRunningStart[@(pe.pid)] : nil;
    if (pe.pid > 0 && gCrashKnownRunningStart) [gCrashKnownRunningStart removeObjectForKey:@(pe.pid)];
    DMCrashRefreshAppSnapshotOnMain();

    if (knownStart) {
        pe.processAge = MAX(0.05, now - knownStart.doubleValue);
    } else if (domain == kMSBDRBSDomainCodesigning) {
        pe.processAge = 0.15;
    } else if (domain == kMSBDRBSDomainSignal && code == SIGKILL && pe.wasForeground) {
        pe.processAge = 0.40;
    } else {
        pe.processAge = 10.0;
    }

    BOOL needProvisionCheck = (domain == kMSBDRBSDomainCodesigning) ||
                              (domain == kMSBDRBSDomainSignal && code == SIGKILL && pe.wasForeground && pe.processAge < 1.0);
    if (needProvisionCheck) {
        id info = MSBDCall(app, @"info");
        NSURL *bundleURL = [MSBDCall(info, @"bundleURL") isKindOfClass:[NSURL class]] ? MSBDCall(info, @"bundleURL") : nil;
        NSString *bundlePath = [bundleURL.path copy];
        if (!gCrashRepQueue) {
            gCrashRepQueue = dispatch_queue_create("com.besiktasliseba.msbd.crashrep", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
        }
        dispatch_async(gCrashRepQueue, ^{
            BOOL expired = NO, adHoc = NO;
            NSString *expDateStr = nil;
            if (bundlePath.length) {
                NSString *provPath = [bundlePath stringByAppendingPathComponent:@"embedded.mobileprovision"];
                NSData *provData = [NSData dataWithContentsOfFile:provPath];
                if (provData.length) {
                    NSDate *exp = MSBDProvisionExpirationDate(provData);
                    if (exp && [exp timeIntervalSinceNow] < 0) {
                        expired = YES;
                        NSDateFormatter *df = [NSDateFormatter new];
                        df.dateStyle = NSDateFormatterMediumStyle;
                        df.timeStyle = NSDateFormatterNoStyle;
                        expDateStr = [df stringFromDate:exp];
                    }
                } else {
                    adHoc = (domain == kMSBDRBSDomainCodesigning);
                }
            } else if (domain == kMSBDRBSDomainCodesigning) {
                adHoc = YES;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                pe.hasExpiredProvision = expired;
                pe.expiredDateString = expDateStr;
                pe.isAdHocOrCoreTrust = adHoc;
                DMCrashSchedulePendingExitFlushOnMain(pe);
            });
        });
        return;
    }

    DMCrashSchedulePendingExitFlushOnMain(pe);
}

MSBD_INTERNAL void MSBDCrashReporterLoadPrefs(void) {
    MSBDMemorySetUserQuitCallback(MSBDCrashReporterRecordUserQuit);
    int storedOn = -1, storedDaemons = -1;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_CRASH_REP_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) storedOn = CFBooleanGetValue(v) ? 1 : 0; CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_CRASH_DAEMON_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) storedDaemons = CFBooleanGetValue(v) ? 1 : 0; CFRelease(v); }

    gCrashRepOn = MSBDCrashReporterOn(storedOn) != 0;
    gCrashDaemonsOn = MSBDCrashReporterDaemonsOn(storedDaemons) != 0;

    if (MSBDIsInCtor()) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DMCrashLoadPersistedState();
            DMCrashRefreshAppSnapshotOnMain();
            DMCrashEnsureIPC();
            DMCrashUpdateVnodeWatcher();
        });
        return;
    }
    DMCrashLoadPersistedState();
    DMCrashRefreshAppSnapshotOnMain();
    DMCrashEnsureIPC();
    DMCrashUpdateVnodeWatcher();
}
