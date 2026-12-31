// MemoryMonitorModel.h -- Memory Monitor & Jetsam History pure rules (1.8.9.2).
// Shared between SpringBoard (MemoryMenu.h), Settings (MSBOptimizePerformanceController), and Mac host tests (tools/test-memmon.m).
// Covers:
//  - 64-bit VM page math (16 KB / 4 KB kernel pages without 32-bit overflow) and Normal / Warning / Critical pressure classification;
//  - Kernel Jetsam Coalition + host-PID extension grouping (summing Safari + WebContent / GPU / Networking helpers into one app row);
//  - Monotonic climbing-memory detector (>= 4 consecutive rises totaling >= max(32 MB, 15%));
//  - Jetsam exit filter (recording involuntary memory kills while ignoring idle-exit and voluntary quits, capped at 25 entries / 24 h);
//  - 5-guard Auto-Quit safety check (opt-in allowlist, critical pressure, background-only, never audio / call / navigation / debugging).
#ifndef MSBD_MEMORY_MONITOR_MODEL_H
#define MSBD_MEMORY_MONITOR_MODEL_H

#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stdbool.h>
#include <sys/sysctl.h>
#include <mach/mach.h>
#include "SystemStats.h"
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif

#define MSBD_MEM_MENU_PREF_KEY     "memoryMenuBarEnabled"
#define MSBD_MEM_STYLE_PREF_KEY    "memoryMenuBarStyle"
#define MSBD_MEM_WARN_PREF_KEY     "memoryWarnEnabled"
#define MSBD_MEM_AUTOQUIT_PREF_KEY "memoryAutoQuitEnabled"
#define MSBD_MEM_ALLOW_PREF_KEY    "memoryAutoQuitAllowlist"

#define MSBD_MEM_REQ_NOTE          "com.besiktasliseba.macstatusbar.memRequest"
#define MSBD_MEM_SNAP_NOTE         "com.besiktasliseba.macstatusbar.memUpdated"
#define MSBD_MEM_ACTION_NOTE       "com.besiktasliseba.macstatusbar.memAction"

#ifndef MSBD_MEM_CACHE_DIR
#define MSBD_MEM_CACHE_DIR         "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar"
#endif
#ifndef MSBD_MEM_SNAP_PATH
#define MSBD_MEM_SNAP_PATH         MSBD_MEM_CACHE_DIR "/MemorySnapshot.plist"
#endif
#ifndef MSBD_MEM_ACTION_PATH
#define MSBD_MEM_ACTION_PATH       MSBD_MEM_CACHE_DIR "/MemoryAction.plist"
#endif
#ifndef MSBD_JETSAM_HISTORY_PATH
#define MSBD_JETSAM_HISTORY_PATH   MSBD_MEM_CACHE_DIR "/JetsamHistory.plist"
#endif

// ---- the open Settings page keeps SpringBoard measuring ----
// SpringBoard samples every 2 s while the page renews its request (a time, kept in MSBD_MEM_REQ_NOTE's state), and stops once it is older than 5 s. Only a
// POSTED request starts it again. A page that was not running for that long -- Settings in the background, the iPad asleep, a finger resting on the list, the
// request taken back by another copy of the page as it goes -- renewed the time after that and never posted: the list stood still until the page was
// opened anew. So the page asks again, by a post, whenever no measurement has come for this long.
#define kMSBDMemPageSilence 3.5   // (s; a measurement comes every 2 to 2.7 s)
static inline int MSBDMemPageMustAsk(double now, double lastSnapshot, double lastAsked) {
    double from = lastSnapshot > lastAsked ? lastSnapshot : lastAsked;
    return now < from || now - from > kMSBDMemPageSilence;
}

typedef enum {
    kMSBDMemPressureNormal   = 1,
    kMSBDMemPressureWarn     = 2,
    kMSBDMemPressureCritical = 4
} MSBDMemPressure;

typedef struct {
    uint64_t total;
    uint64_t used;
    uint64_t available;
    uint64_t appBytes;
    uint64_t wired;
    uint64_t compressed;
    uint64_t freeBytes;
    uint64_t swapUsed;
    int levelPercent;          // memory headroom % from kern.memorystatus_level (-1 if unavailable)
    MSBDMemPressure pressure;
    uint64_t cachedBytes;      // Activity Monitor's Cached Files (file-backed + purgeable; counted in available; 1.8.9.11)
} MSBDMemDetailed;

static inline MSBDMemPressure MSBDMemClassifyPressure(int kernelPressure, int memStatusLevel, uint64_t available, uint64_t total) {
    if (kernelPressure >= 4 || (memStatusLevel >= 0 && memStatusLevel <= 10)) return kMSBDMemPressureCritical;
    if (kernelPressure == 2 || (memStatusLevel >= 0 && memStatusLevel <= 25)) return kMSBDMemPressureWarn;
    if (total > 0 && available * 100ULL < total * 12ULL) return kMSBDMemPressureWarn;
    return kMSBDMemPressureNormal;
}

static inline const char *MSBDMemPressureLabel(MSBDMemPressure p) {
    if (p == kMSBDMemPressureCritical) return "Critical";
    if (p == kMSBDMemPressureWarn) return "Warning";
    return "Normal";
}

// Pure 64-bit VM breakdown from kernel page counts (safe at 16 GB+ with 16 KB or 4 KB pages). Used / Available / App / Cached are
// SystemStats.h's (Activity Monitor's definition, its header says why and how it compares with memStatusLevel); rawFreePages = the
// kernel's free_count, speculative pages included.
static inline MSBDMemDetailed MSBDMemDetailedFromCounts(uint64_t total, uint64_t pageSize,
                                                        uint64_t activePages, uint64_t inactivePages, uint64_t speculativePages,
                                                        uint64_t wiredPages, uint64_t compressedPages, uint64_t rawFreePages,
                                                        uint64_t internalPages, uint64_t externalPages, uint64_t purgeablePages,
                                                        uint64_t swapUsedBytes, int kernelPressure, int memStatusLevel) {
    MSBDMemDetailed d;
    memset(&d, 0, sizeof(d));
    uint64_t freeNoSpec = MSBDFreeWithoutSpeculative(rawFreePages, speculativePages);
    MSBDMemory base = MSBDMemoryFromCounts(total, pageSize, activePages, inactivePages, speculativePages, wiredPages, compressedPages, freeNoSpec,
                                           internalPages, externalPages, purgeablePages);
    d.total = base.total;
    d.used = base.used;
    d.available = base.available;
    d.wired = base.wired;
    d.compressed = base.compressed;
    d.freeBytes = base.freeBytes;
    d.appBytes = base.app;
    d.cachedBytes = base.cached;
    d.swapUsed = swapUsedBytes;
    d.levelPercent = memStatusLevel;
    d.pressure = MSBDMemClassifyPressure(kernelPressure, memStatusLevel, d.available, d.total);
    return d;
}

static inline bool MSBDMemDetailedNow(MSBDMemDetailed *out) {
    if (!out) return false;
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    mach_port_t host = mach_host_self();
    vm_size_t hostPage = 0;
    host_page_size(host, &hostPage);
    kern_return_t kr = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&vm, &count);
    mach_port_deallocate(mach_task_self(), host);
    if (kr != KERN_SUCCESS) return false;
    uint64_t total = 0;
    size_t len = sizeof(total);
    if (sysctlbyname("hw.memsize", &total, &len, NULL, 0) != 0 || !total) return false;
    uint64_t page = vm_kernel_page_size ? (uint64_t)vm_kernel_page_size : (uint64_t)hostPage;
    if (!page) return false;
    int pressure = 1, level = -1;
    size_t ilen = sizeof(int);
    sysctlbyname("kern.memorystatus_vm_pressure_level", &pressure, &ilen, NULL, 0);
    ilen = sizeof(int);
    sysctlbyname("kern.memorystatus_level", &level, &ilen, NULL, 0);
    uint64_t swapBytes = 0;
    struct xsw_usage swap;
    size_t slen = sizeof(swap);
    if (sysctlbyname("vm.swapusage", &swap, &slen, NULL, 0) == 0 && slen == sizeof(swap)) {
        swapBytes = swap.xsu_used;
    }
    *out = MSBDMemDetailedFromCounts(total, page,
                                     (uint64_t)vm.active_count, (uint64_t)vm.inactive_count, (uint64_t)vm.speculative_count,
                                     (uint64_t)vm.wire_count, (uint64_t)vm.compressor_page_count, (uint64_t)vm.free_count,
                                     (uint64_t)vm.internal_page_count, (uint64_t)vm.external_page_count, (uint64_t)vm.purgeable_count,
                                     swapBytes, pressure, level);
    return true;
}

// ---- Coalition & Extension Process Grouping ----
// XNU bsd/sys/proc_info.h: PROC_PIDCOALITIONINFO (flavor 20) writes struct proc_pidcoalitioninfo (5 x uint64_t = 40 bytes).
// Passing a smaller buffer causes proc_pidinfo() to return 0 in XNU.
extern int proc_pidinfo(int pid, int flavor, uint64_t arg, void *buffer, int buffersize);
#define MSBD_PROC_PIDCOALITIONINFO 20
struct MSBDProcCoalitionInfo {
    uint64_t coalition_id[2];   // [0] = resource, [1] = jetsam
    uint64_t reserved1;
    uint64_t reserved2;
    uint64_t reserved3;
};
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(struct MSBDProcCoalitionInfo) == 40, "XNU proc_pidcoalitioninfo ABI is 40 bytes");
#else
typedef char msbd_assert_proc_coalition_info_40[(sizeof(struct MSBDProcCoalitionInfo) == 40) ? 1 : -1];
#endif

static inline uint64_t MSBDMemReadJetsamCoalitionID(int pid) {
    if (pid <= 0) return 0ULL;
    struct MSBDProcCoalitionInfo ci;
    memset(&ci, 0, sizeof(ci));
    if (proc_pidinfo(pid, MSBD_PROC_PIDCOALITIONINFO, 0, &ci, (int)sizeof(ci)) == (int)sizeof(ci)) {
        return ci.coalition_id[1];
    }
    return 0ULL;
}

@interface MSBDMemProcEntry : NSObject
@property (nonatomic) int pid, ppid, hostPid;
@property (nonatomic) uint64_t jetsamCoalitionID;
@property (nonatomic) uint64_t footprintBytes;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *bundleID;      // non-nil when this PID is a primary app process
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) BOOL isSystemCore;             // SpringBoard / backboardd / launchd -> canQuit = NO
@end

@interface MSBDMemAppGroup : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) int rootPid;
@property (nonatomic) NSUInteger procCount;
@property (nonatomic) uint64_t totalBytes;
@property (nonatomic) BOOL canQuit;
@property (nonatomic) BOOL isClimbing;
@property (nonatomic) uint64_t climbBytes;
@end

#ifndef MSBD_MEM_MODEL_NO_IMPL
@implementation MSBDMemProcEntry
@end
@implementation MSBDMemAppGroup
@end
#endif

static inline BOOL MSBDMemIsNonQuittableBundle(NSString *bundleID, NSString *name, BOOL isSystemCore) {
    if (isSystemCore) return YES;
    if ([bundleID isEqualToString:@"com.apple.springboard"] || [bundleID isEqualToString:@"com.apple.backboardd"]) return YES;
    if ([name isEqualToString:@"SpringBoard"] || [name isEqualToString:@"backboardd"] || [name isEqualToString:@"launchd"]) return YES;
    return NO;
}

static inline NSArray<MSBDMemAppGroup *> *MSBDMemBuildGroups(NSArray<MSBDMemProcEntry *> *procs) {
    NSMutableDictionary<NSString *, MSBDMemAppGroup *> *groupsByBundle = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSString *> *pidToBundle = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSString *> *coalitionToBundle = [NSMutableDictionary dictionary];

    // Pass 1: register primary app processes and SpringBoard.
    for (MSBDMemProcEntry *p in procs) {
        NSString *bid = p.bundleID;
        if (!bid.length && [p.name isEqualToString:@"SpringBoard"]) bid = @"com.apple.springboard";
        if (!bid.length) continue;
        MSBDMemAppGroup *g = groupsByBundle[bid];
        if (!g) {
            g = [MSBDMemAppGroup new];
            g.bundleID = bid;
            g.displayName = p.displayName.length ? p.displayName : (p.name.length ? p.name : bid);
            g.rootPid = p.pid;
            g.canQuit = !MSBDMemIsNonQuittableBundle(bid, p.name, p.isSystemCore);
            groupsByBundle[bid] = g;
        }
        g.totalBytes += p.footprintBytes;
        g.procCount += 1;
        if (p.pid > 0) pidToBundle[@(p.pid)] = bid;
        if (p.jetsamCoalitionID != 0 && !coalitionToBundle[@(p.jetsamCoalitionID)]) {
            coalitionToBundle[@(p.jetsamCoalitionID)] = bid;
        }
    }

    // Pass 2: attribute child / WebKit / XPC extension helpers by hostPid, Jetsam coalition ID, or ppid.
    for (MSBDMemProcEntry *p in procs) {
        if (p.bundleID.length || [p.name isEqualToString:@"SpringBoard"]) continue;
        NSString *ownerBid = nil;
        if (p.hostPid > 0) ownerBid = pidToBundle[@(p.hostPid)];
        if (!ownerBid && p.jetsamCoalitionID != 0) ownerBid = coalitionToBundle[@(p.jetsamCoalitionID)];
        if (!ownerBid && p.ppid > 1) ownerBid = pidToBundle[@(p.ppid)];
        if (!ownerBid) continue;
        MSBDMemAppGroup *g = groupsByBundle[ownerBid];
        if (g) {
            g.totalBytes += p.footprintBytes;
            g.procCount += 1;
        }
    }

    return [[groupsByBundle allValues] sortedArrayUsingComparator:^NSComparisonResult(MSBDMemAppGroup *a, MSBDMemAppGroup *b) {
        if (a.totalBytes != b.totalBytes) return a.totalBytes > b.totalBytes ? NSOrderedAscending : NSOrderedDescending;
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];
}

// ---- Climbing-Memory Detector ----
// Flags steady monotonic climbs across >= 4 consecutive samples totaling >= max(32 MB, 15% of baseline).
static inline BOOL MSBDMemCheckClimb(const uint64_t *samples, size_t count, uint64_t *outDeltaBytes) {
    if (outDeltaBytes) *outDeltaBytes = 0ULL;
    if (!samples || count < 4) return NO;
    // Check the longest strictly increasing tail in the sample window (up to 6 samples).
    size_t tailStart = count - 1;
    while (tailStart > 0 && samples[tailStart] > samples[tailStart - 1]) {
        tailStart--;
    }
    size_t runLen = count - tailStart;
    if (runLen < 4) return NO;
    // Also ensure there was no dip anywhere inside the window if count <= 6 (oscillating GC sawtooth rejected).
    for (size_t i = 1; i < count; i++) {
        if (samples[i] < samples[i - 1]) return NO;
    }
    uint64_t base = samples[0], latest = samples[count - 1];
    if (latest <= base) return NO;
    uint64_t delta = latest - base;
    uint64_t minAbs = 32ULL * 1024ULL * 1024ULL;
    if (delta < minAbs) return NO;
    if (base > 0 && delta * 100ULL < base * 15ULL) return NO;
    if (outDeltaBytes) *outDeltaBytes = delta;
    return YES;
}

// ---- Jetsam History ("Why Did an App Reload?") ----
// XNU OS_REASON_JETSAM (domain == 1) codes from bsd/sys/kern_memorystatus.h:
enum {
    kMSBDExitDomainJetsam          = 1,
    kMSBDJetsamCodeGeneric         = 1,
    kMSBDJetsamCodeHighwater       = 2,
    kMSBDJetsamCodeVnode           = 3,
    kMSBDJetsamCodeVMPageShortage  = 4,
    kMSBDJetsamCodeProcThrashing   = 5,
    kMSBDJetsamCodeFCThrashing     = 6,
    kMSBDJetsamCodePerProcessLimit = 7,
    kMSBDJetsamCodeDiskShortage    = 8,
    kMSBDJetsamCodeIdleExit        = 9,
    kMSBDJetsamCodeZoneExhaustion  = 10,
    kMSBDJetsamCodeVMCompThrashing = 11,
    kMSBDJetsamCodeVMCompShortage  = 12,
    kMSBDJetsamCodeLowSwap         = 13
};

#define MSBD_JETSAM_MAX_ENTRIES 25
#define MSBD_JETSAM_MAX_AGE_S   86400.0

static inline NSString *MSBDJetsamReasonString(unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit, BOOL wasUserOpened) {
    if (domain != kMSBDExitDomainJetsam || wasVoluntaryQuit || !wasUserOpened) return nil;
    switch (code) {
        case 0:
        case kMSBDJetsamCodeIdleExit:
            return nil; // clean background idle-exit is normal housekeeping, never a reload failure
        case kMSBDJetsamCodePerProcessLimit:
            return TX(@"Exceeded app memory limit");
        case kMSBDJetsamCodeVMPageShortage:
        case kMSBDJetsamCodeVMCompShortage:
        case kMSBDJetsamCodeLowSwap:
            return TX(@"System low on memory");
        case kMSBDJetsamCodeHighwater:
            return TX(@"Exceeded background memory budget");
        case kMSBDJetsamCodeProcThrashing:
        case kMSBDJetsamCodeFCThrashing:
        case kMSBDJetsamCodeVMCompThrashing:
            return TX(@"System memory pressure");
        case kMSBDJetsamCodeVnode:
            return TX(@"System file cache limit reached");
        case kMSBDJetsamCodeZoneExhaustion:
            return TX(@"System kernel memory full");
        case kMSBDJetsamCodeDiskShortage:
            return TX(@"Low storage memory pressure");
        default:
            return TX(@"Closed for low memory");
    }
}

// The words Settings shows for an entry of the history file: from its code, as iPadOS gave it, so they are today's and in Settings' language; an entry
// without one we know: the words stored beside it (SpringBoard's, of the day it was written).
static inline NSString *MSBDJetsamShownReason(NSDictionary *entry) {
    id code = entry[@"code"], stored = entry[@"reason"];
    NSString *now = [code isKindOfClass:[NSNumber class]] ? MSBDJetsamReasonString(kMSBDExitDomainJetsam, [code unsignedLongLongValue], NO, YES) : nil;
    return now ?: ([stored isKindOfClass:[NSString class]] && [stored length] ? TX(stored) : TX(@"Low memory"));
}

static inline NSArray<NSDictionary *> *MSBDJetsamAppendHistory(NSArray<NSDictionary *> *existing,
                                                               NSString *bundleID, NSString *appName,
                                                               unsigned domain, unsigned long long code,
                                                               BOOL wasVoluntaryQuit, BOOL wasUserOpened,
                                                               uint64_t peakBytes, double nowEpoch) {
    NSMutableArray<NSDictionary *> *kept = [NSMutableArray array];
    for (NSDictionary *it in existing ?: @[]) {
        if (![it isKindOfClass:[NSDictionary class]]) continue;
        double ts = [it[@"timestamp"] respondsToSelector:@selector(doubleValue)] ? [it[@"timestamp"] doubleValue] : 0.0;
        if (ts > 0.0 && (nowEpoch - ts) <= MSBD_JETSAM_MAX_AGE_S) [kept addObject:it];
    }
    NSString *reason = MSBDJetsamReasonString(domain, code, wasVoluntaryQuit, wasUserOpened);
    if (reason && bundleID.length) {
        NSMutableDictionary *entry = [NSMutableDictionary dictionaryWithDictionary:@{
            @"bundleID": bundleID,
            @"appName": appName.length ? appName : bundleID,
            @"reason": reason,
            @"code": @(code),
            @"timestamp": @(nowEpoch)
        }];
        if (peakBytes > 0) entry[@"peakBytes"] = @(peakBytes);
        [kept insertObject:entry atIndex:0];
    }
    if (kept.count > MSBD_JETSAM_MAX_ENTRIES) {
        return [kept subarrayWithRange:NSMakeRange(0, MSBD_JETSAM_MAX_ENTRIES)];
    }
    return kept;
}

// ---- 5-Guard Auto-Quit Safety Filter ----
typedef struct {
    bool autoQuitEnabled;
    MSBDMemPressure pressure;
    bool inAllowlist;
    bool isForegroundOrVisible;
    bool isPlayingAudio;
    bool isInCallOrVoIP;
    bool isNavigating;
    bool isDebugging;
    double secondsSinceLastAutoQuit;
} MSBDAutoQuitContext;

static inline bool MSBDMemCanAutoQuitApp(MSBDAutoQuitContext ctx) {
    if (!ctx.autoQuitEnabled) return false;
    if (ctx.pressure != kMSBDMemPressureCritical) return false;
    if (!ctx.inAllowlist) return false;
    if (ctx.isForegroundOrVisible) return false;
    if (ctx.isPlayingAudio || ctx.isInCallOrVoIP || ctx.isNavigating || ctx.isDebugging) return false;
    if (ctx.secondsSinceLastAutoQuit < 15.0) return false;
    return true;
}

// Evaluates groups in descending totalBytes order (index 0 first) so Critical Auto-Quit always frees the largest eligible app first.
static inline MSBDMemAppGroup *MSBDMemPickAutoQuitCandidate(NSArray<MSBDMemAppGroup *> *groups,
                                                            BOOL (^buildContext)(MSBDMemAppGroup *g, MSBDAutoQuitContext *outCtx)) {
    for (NSUInteger i = 0; i < groups.count; i++) {
        MSBDMemAppGroup *g = groups[i];
        if (!g.canQuit || !g.bundleID.length) continue;
        MSBDAutoQuitContext ctx;
        memset(&ctx, 0, sizeof(ctx));
        if (buildContext && buildContext(g, &ctx) && MSBDMemCanAutoQuitApp(ctx)) {
            return g;
        }
    }
    return nil;
}

#endif
