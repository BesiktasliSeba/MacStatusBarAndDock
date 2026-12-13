// test-memmon.m -- Mac host logic tests for MemoryMonitorModel.h, OptPerfGuard.h, and MainListRows.h sidebar anchor (1.8.9.2).
#import <Foundation/Foundation.h>
#include <stdio.h>
#include "../common/MemoryMonitorModel.h"
#include "../common/OptPerfGuard.h"
#include "../common/MainListRows.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

static void test_T1_vm_page_size_and_pressure(void) {
    // 16 GB arm64 iPad (16 KB kernel pages: 1,048,576 pages total -> 32-bit page*size would overflow above 4 GB!)
    uint64_t total16 = 16ULL * 1024ULL * 1024ULL * 1024ULL;
    uint64_t page16 = 16384ULL;
    MSBDMemDetailed d16 = MSBDMemDetailedFromCounts(
        total16, page16,
        350000ULL, // active (~5.34 GB)
        180000ULL, // inactive (~2.75 GB)
        20000ULL,  // speculative (~0.31 GB)
        120000ULL, // wired (~1.83 GB)
        90000ULL,  // compressed (~1.37 GB)
        308576ULL, // raw free including speculative (~4.71 GB; freeNoSpec = 288576)
        400000ULL, // internal (~6.10 GB -> > 4 GB: catches uint32_t * pageSize overflow!)
        150000ULL, // external = file-backed (active + inactive + speculative - internal: the counters in step)
        30000ULL,  // purgeable (~0.46 GB)
        0ULL, 1, 45
    );
    CHECK(d16.used + d16.available == total16, "T1a: Used + Available equals 16 GB physical RAM");
    CHECK(d16.appBytes == 370000ULL * 16384ULL && d16.appBytes > (5ULL << 30), "T1b: 64-bit appBytes (> 5.6 GB) never truncates at 32-bit 4 GB boundary");
    CHECK(d16.wired == 120000ULL * 16384ULL && d16.compressed == 90000ULL * 16384ULL, "T1c: wired and compressed match 16 KB page counts");
    CHECK(d16.pressure == kMSBDMemPressureNormal, "T1d: pressure Normal when kernel=1 and headroom=45%");
    CHECK(d16.cachedBytes == 180000ULL * 16384ULL && d16.available == (288576ULL + 180000ULL) * 16384ULL, "T1h: Cached Files = file-backed + purgeable, Available = free + Cached Files (1.8.9.11)");
    CHECK(d16.used == (370000ULL + 120000ULL + 90000ULL) * 16384ULL, "T1i: Used = App + Wired + Compressed (Activity Monitor, 1.8.9.11)");

    // 4 KB page size test (2 GB RAM) + Warning / Critical pressure transitions
    uint64_t total2 = 2ULL * 1024ULL * 1024ULL * 1024ULL;
    MSBDMemDetailed dWarn = MSBDMemDetailedFromCounts(total2, 4096ULL, 250000ULL, 30000ULL, 2000ULL, 120000ULL, 90000ULL, 34288ULL, 220000ULL, 62000ULL, 5000ULL, 0ULL, 2, 18);
    CHECK(dWarn.used + dWarn.available == total2 && dWarn.pressure == kMSBDMemPressureWarn, "T1e: 4 KB page math + Warning pressure");

    MSBDMemDetailed dCrit = MSBDMemDetailedFromCounts(total2, 4096ULL, 280000ULL, 10000ULL, 0ULL, 130000ULL, 95000ULL, 9288ULL, 260000ULL, 30000ULL, 0ULL, 0ULL, 4, 6);
    CHECK(dCrit.pressure == kMSBDMemPressureCritical, "T1f: Critical pressure when kernel=4 / headroom <= 10%");

    // Live host sanity check
    MSBDMemDetailed live;
    if (MSBDMemDetailedNow(&live)) {
        CHECK(live.total >= (4ULL << 30) && live.used + live.available <= live.total && live.used + live.available > live.total / 100 * 95,
              "T1g: live host MSBDMemDetailedNow succeeds with consistent totals (Used + Available = the memory less the pages no counter holds)");
    }
}

static MSBDMemProcEntry *mkProc(int pid, int ppid, int hostPid, uint64_t coal, uint64_t mb, NSString *name, NSString *bid, NSString *disp, BOOL sysCore) {
    MSBDMemProcEntry *p = [MSBDMemProcEntry new];
    p.pid = pid; p.ppid = ppid; p.hostPid = hostPid; p.jetsamCoalitionID = coal;
    p.footprintBytes = mb * 1024ULL * 1024ULL;
    p.name = name; p.bundleID = bid; p.displayName = disp; p.isSystemCore = sysCore;
    return p;
}

static void test_T2_coalition_and_extension_grouping(void) {
    // Verify 40-byte XNU proc_pidcoalitioninfo ABI on live kernel (BLOCKER-3: 32-byte struct returned 0 on XNU)
    CHECK(sizeof(struct MSBDProcCoalitionInfo) == 40, "T2_abi1: MSBDProcCoalitionInfo matches XNU 40-byte ABI");
    uint64_t ownCoal = MSBDMemReadJetsamCoalitionID(getpid());
    CHECK(ownCoal > 0, "T2_abi2: MSBDMemReadJetsamCoalitionID(getpid()) succeeds on live XNU kernel");

    NSArray<MSBDMemProcEntry *> *table = @[
        mkProc(500, 1, 0,   42, 120, @"MobileSafari", @"com.apple.mobilesafari", @"Safari", NO),
        mkProc(501, 1, 0,   42, 310, @"com.apple.WebKit.WebContent", nil, nil, NO),
        mkProc(502, 1, 0,   42, 190, @"com.apple.WebKit.WebContent", nil, nil, NO),
        mkProc(503, 1, 500, 77, 25,  @"SafariExtension", nil, nil, NO),
        mkProc(90,  1, 0,   10, 240, @"SpringBoard", @"com.apple.springboard", @"SpringBoard", YES),
        mkProc(610, 1, 0,   88, 95,  @"MobileNotes", @"com.apple.mobilenotes", @"Notes", NO)
    ];
    NSArray<MSBDMemAppGroup *> *groups = MSBDMemBuildGroups(table);
    CHECK(groups.count == 3, "T2a: 6 processes collapse into 3 top-level app groups");
    CHECK([groups[0].bundleID isEqualToString:@"com.apple.mobilesafari"], "T2b: Safari sorts first by aggregated footprint");
    CHECK(groups[0].totalBytes == 645ULL * 1024ULL * 1024ULL && groups[0].procCount == 4 && groups[0].canQuit == YES,
          "T2c: Safari sums 120+310+190+25 = 645 MB across 4 processes and is quittable");
    CHECK([groups[1].bundleID isEqualToString:@"com.apple.springboard"] && groups[1].canQuit == NO,
          "T2d: SpringBoard sorts second (240 MB) and is marked canQuit = NO");
    CHECK([groups[2].bundleID isEqualToString:@"com.apple.mobilenotes"] && groups[2].canQuit == YES,
          "T2e: Notes sorts third (95 MB) and is quittable");
}

static void test_T3_climbing_memory_detector(void) {
    const uint64_t MB = 1024ULL * 1024ULL;
    uint64_t appA[6] = { 100 * MB, 112 * MB, 125 * MB, 140 * MB, 158 * MB, 175 * MB };
    uint64_t deltaA = 0;
    CHECK(MSBDMemCheckClimb(appA, 6, &deltaA) == YES && deltaA == 75 * MB,
          "T3a: monotonic +75 MB (+75%) climb across 6 samples flagged as climbing");

    uint64_t appB[6] = { 200 * MB, 240 * MB, 195 * MB, 250 * MB, 255 * MB, 260 * MB };
    uint64_t deltaB = 0;
    CHECK(MSBDMemCheckClimb(appB, 6, &deltaB) == NO,
          "T3b: oscillating GC sawtooth (240 -> 195 MB dip) is NOT flagged as climbing");

    uint64_t tinyClimb[5] = { 100 * MB, 103 * MB, 106 * MB, 109 * MB, 112 * MB };
    CHECK(MSBDMemCheckClimb(tinyClimb, 5, NULL) == NO,
          "T3c: small +12 MB (< 32 MB floor) monotonic rise is NOT flagged");
}

static void test_T4_jetsam_filter_and_cap(void) {
    double now = 1700000000.0;
    NSArray<NSDictionary *> *hist = @[];

    // (a) idle-exit -> ignored
    hist = MSBDJetsamAppendHistory(hist, @"com.apple.weather", @"Weather", kMSBDExitDomainJetsam, kMSBDJetsamCodeIdleExit, NO, YES, 0, now - 100);
    CHECK(hist.count == 0, "T4a: clean background idle-exit is ignored");

    // (b) vm-pageshortage -> recorded ("System low on memory")
    hist = MSBDJetsamAppendHistory(hist, @"si.savageinteractive.procreate", @"Procreate", kMSBDExitDomainJetsam, kMSBDJetsamCodeVMPageShortage, NO, YES, 1420ULL << 20, now - 60);
    CHECK(hist.count == 1 && [hist[0][@"reason"] isEqualToString:@"System low on memory"], "T4b: vm-pageshortage recorded with plain-English cause");

    // (c) per-process-limit -> recorded ("Exceeded app memory limit")
    hist = MSBDJetsamAppendHistory(hist, @"com.apple.mobilesafari", @"Safari", kMSBDExitDomainJetsam, kMSBDJetsamCodePerProcessLimit, NO, YES, 1800ULL << 20, now - 30);
    CHECK(hist.count == 2 && [hist[0][@"reason"] isEqualToString:@"Exceeded app memory limit"], "T4c: per-process-limit recorded newest-first");

    // (d) voluntary quit or non-Jetsam signal -> ignored
    hist = MSBDJetsamAppendHistory(hist, @"com.apple.mobilenotes", @"Notes", kMSBDExitDomainJetsam, kMSBDJetsamCodeHighwater, YES, YES, 0, now - 10);
    hist = MSBDJetsamAppendHistory(hist, @"com.apple.mobilenotes", @"Notes", 2, 9, NO, YES, 0, now - 5);
    CHECK(hist.count == 2, "T4d: voluntary user quit and non-Jetsam domain ignored");

    // Ring buffer cap (30 items -> newest 25) and > 24 h pruning
    hist = @[@{ @"bundleID": @"com.old.app", @"appName": @"OldApp", @"reason": @"System low on memory", @"timestamp": @(now - 90000.0) }];
    for (int i = 0; i < 30; i++) {
        NSString *bid = [NSString stringWithFormat:@"com.test.app%d", i];
        hist = MSBDJetsamAppendHistory(hist, bid, bid, kMSBDExitDomainJetsam, kMSBDJetsamCodeHighwater, NO, YES, 0, now - (30 - i));
    }
    CHECK(hist.count == 25 && [hist[0][@"bundleID"] isEqualToString:@"com.test.app29"], "T4e: caps at newest 25 entries and prunes > 24 h entries");
}

static void test_T5_auto_quit_safety_guards(void) {
    MSBDAutoQuitContext base = {
        .autoQuitEnabled = true,
        .pressure = kMSBDMemPressureCritical,
        .inAllowlist = true,
        .isForegroundOrVisible = false,
        .isPlayingAudio = false,
        .isInCallOrVoIP = false,
        .isNavigating = false,
        .isDebugging = false,
        .secondsSinceLastAutoQuit = 30.0
    };
    CHECK(MSBDMemCanAutoQuitApp(base) == true, "T5a: all guards satisfied -> returns true");

    MSBDAutoQuitContext c = base; c.autoQuitEnabled = false;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5b: disabled switch blocks auto-quit");
    c = base; c.pressure = kMSBDMemPressureWarn;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5c: Warning pressure (< Critical) blocks auto-quit");
    c = base; c.inAllowlist = false;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5d: app not in allowlist blocks auto-quit");
    c = base; c.isForegroundOrVisible = true;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5e: foreground/visible window blocks auto-quit");
    c = base; c.isPlayingAudio = true;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5f: background audio / NowPlaying blocks auto-quit");
    c = base; c.isInCallOrVoIP = true;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5g: active VoIP / call blocks auto-quit");
    c = base; c.isNavigating = true;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5h: active navigation blocks auto-quit");
    c = base; c.isDebugging = true;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5h2: attached debugger blocks auto-quit");
    c = base; c.secondsSinceLastAutoQuit = 5.0;
    CHECK(!MSBDMemCanAutoQuitApp(c), "T5i: 15 s cooldown blocks rapid consecutive auto-quits");

    // Verify MSBDMemPickAutoQuitCandidate picks the LARGEST eligible app first (SHOULD-FIX-1: groups[0] = 1.2 GB over groups[1] = 45 MB)
    NSArray<MSBDMemAppGroup *> *groups = MSBDMemBuildGroups(@[
        mkProc(700, 1, 0, 50, 1200, @"HeavyGame", @"com.test.heavy", @"HeavyGame", NO),
        mkProc(701, 1, 0, 51, 45,   @"TinyNote",  @"com.test.tiny",  @"TinyNote",  NO)
    ]);
    MSBDMemAppGroup *picked = MSBDMemPickAutoQuitCandidate(groups, ^BOOL(MSBDMemAppGroup *g, MSBDAutoQuitContext *outCtx) {
        *outCtx = base;
        return YES;
    });
    CHECK(picked != nil && [picked.bundleID isEqualToString:@"com.test.heavy"],
          "T5j: MSBDMemPickAutoQuitCandidate picks largest eligible app (1200 MB) instead of smallest (45 MB)");
}

static void test_T6_optperf_guard_ownership(void) {
    // Simulate user already having Reduce Motion = ON and Reduce Transparency = OFF before opening Optimize Performance.
    NSMutableDictionary<NSString *, NSNumber *> *sys = [@{
        @"reduceMotion": @YES,
        @"reduceTransparency": @NO
    } mutableCopy];
    NSMutableDictionary *guard = [NSMutableDictionary dictionary];

    // User turns Reduce Transparency ON on Optimize Performance:
    MSBDOptPerfNoteToggle(guard, @"reduceTransparency", sys[@"reduceTransparency"].boolValue, YES);
    sys[@"reduceTransparency"] = @YES;
    CHECK(MSBDOptPerfHasOwnedChanges(guard) == YES, "T6a: guard records owned change on Reduce Transparency");

    // User taps Restore:
    NSDictionary<NSString *, NSNumber *> *restores = MSBDOptPerfTakeRestores(guard, sys);
    for (NSString *k in restores) sys[k] = restores[k];

    CHECK(sys[@"reduceTransparency"].boolValue == NO, "T6b: Reduce Transparency reverts to OFF");
    CHECK(sys[@"reduceMotion"].boolValue == YES && restores[@"reduceMotion"] == nil,
          "T6c: user's pre-existing Reduce Motion = ON is NEVER clobbered by Restore");
    CHECK(MSBDOptPerfHasOwnedChanges(guard) == NO, "T6d: guard has zero owned changes left after Restore");
}

static void test_T7_sidebar_insertion_order(void) {
    NSMutableArray *ids = [@[@"General", @"MAC_STATUS_BAR", @"MAC_SETTINGS_ACCESSIBILITY_GROUP", @"ACCESSIBILITY", @"Privacy"] mutableCopy];
    NSInteger idx = MSBDMLOptimizePerformanceAnchor(ids);
    CHECK(idx == 4, "T7a: anchor sits directly after ACCESSIBILITY (index 4)");
    [ids insertObject:@"MAC_OPTIMIZE_PERFORMANCE" atIndex:(NSUInteger)idx];
    NSArray *expected = @[@"General", @"MAC_STATUS_BAR", @"MAC_SETTINGS_ACCESSIBILITY_GROUP", @"ACCESSIBILITY", @"MAC_OPTIMIZE_PERFORMANCE", @"Privacy"];
    CHECK([ids isEqualToArray:expected], "T7b: resulting order places MAC_OPTIMIZE_PERFORMANCE directly beneath ACCESSIBILITY");
    CHECK(MSBDMLOptimizePerformanceAnchor(ids) == NSNotFound, "T7c: idempotent when MAC_OPTIMIZE_PERFORMANCE is already present");
}

int main(void) {
    @autoreleasepool {
        test_T1_vm_page_size_and_pressure();
        test_T2_coalition_and_extension_grouping();
        test_T3_climbing_memory_detector();
        test_T4_jetsam_filter_and_cap();
        test_T5_auto_quit_safety_guards();
        test_T6_optperf_guard_ownership();
        test_T7_sidebar_insertion_order();
        if (gFails == 0) {
            printf("PASS: test-memmon (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-memmon (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
