// test-crashreporter.m -- Headless Mac logic & security tests for CrashReporterRule.h (1.8.9.2).
// Covers L1 (34-fixture .ips corpus), L2 (512-byte header noise gate), L3 (launch refusal & 900 ms join + user-quit suppression),
// L4 (rate limiter & loop breaker), L5 (spinsym PAC strip + __objc_classlist IMP recovery + Mach-O pread),
// L6 (privacy sanitizer), L7 (corrupt/truncated Mach-O pread bounds safety), and L8 (1.8.9.3: only tweaks are named as tweaks, never the
// crashing app's own code).
#import <Foundation/Foundation.h>
#include <mach-o/dyld.h>
#include <sys/resource.h>
#include "../common/CrashReporterRule.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

@interface F55HiddenTestObj : NSObject
- (int)secretCrashFrame:(int)v;
@end

@implementation F55HiddenTestObj
- (int)secretCrashFrame:(int)v {
    volatile int acc = v * 3 + 7;
    acc += (acc ^ 0x55);
    return acc;
}
@end

__attribute__((visibility("default"), noinline)) int f55_exported_test_target(int x) {
    volatile int y = x + 42;
    return y * 2;
}

static void test_L1_corpus_fixtures(NSString *fixturesDir) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *mapPath = [fixturesDir stringByAppendingPathComponent:@"test-crashmap.txt"];
    NSString *mapText = [NSString stringWithContentsOfFile:mapPath encoding:NSUTF8StringEncoding error:nil];
    NSArray<NSString *> *files = [[fm contentsOfDirectoryAtPath:fixturesDir error:nil] sortedArrayUsingSelector:@selector(compare:)];
    NSUInteger ipsCount = 0;
    BOOL checkedOursExc = NO, checkedOursReason = NO, checkedRecursion = NO, checkedWatchdog = NO, checkedOther = NO, checkedAppOwn = NO;

    for (NSString *f in files) {
        if (![f hasSuffix:@".ips"]) continue;
        ipsCount++;
        NSString *full = [fixturesDir stringByAppendingPathComponent:f];
        NSData *data = [NSData dataWithContentsOfFile:full];
        MSBDCrashSummary *sum = MSBDCrashReporterSummarizeData(data, mapText, nil);
        NSString *msg = [NSString stringWithFormat:@"L1 fixture %@ summarized cleanly", f];
        CHECK(sum != nil && sum.plainCause.length > 0, msg.UTF8String);
        if (!sum) continue;

        if ([f isEqualToString:@"real-156-exception-ours.ips"]) {
            checkedOursExc = sum.oursInvolved && sum.tweaksOnStack.count > 0 && [sum.tweaksOnStack.firstObject hasPrefix:@"MacStatusBar&Dock"];
        } else if ([f isEqualToString:@"apple-only-our-class-in-reason.ips"]) {
            checkedOursReason = sum.oursInvolved && sum.tweaksOnStack.count > 0 && [sum.tweaksOnStack.firstObject containsString:@"MacStatusBar&Dock"];
        } else if ([f isEqualToString:@"stack-overflow-desktop-recursion.ips"]) {
            for (NSString *t in sum.tweaksOnStack) if ([t containsString:@"recursion cycle"]) checkedRecursion = YES;
        } else if ([f isEqualToString:@"real-issue16-watchdog.ips"]) {
            checkedWatchdog = sum.isWatchdog;
        } else if ([f isEqualToString:@"other-tweak.ips"]) {
            checkedOther = !sum.oursInvolved && sum.tweaksOnStack.count > 0;
        } else if ([f isEqualToString:@"real-156-app-own-code.ips"]) {
            // 1.8.9.3: for this real app crash 1.8.9.2 said "Tweaks on stack: <its own framework>, <the app>"; only the app's own code is on it.
            checkedAppOwn = [sum.headline isEqualToString:@"App quit unexpectedly."] && !sum.oursInvolved && sum.tweaksOnStack.count == 0 && sum.tweaksLoaded.count == 0;
        }
    }
    CHECK(ipsCount >= 30, "L1a: scanned full >= 30 .ips fixture corpus");
    CHECK(checkedOursExc, "L1b: real-156-exception-ours attributes MacStatusBar&Dock on stack");
    CHECK(checkedOursReason, "L1c: apple-only-our-class-in-reason surfaces MacStatusBar&Dock from crash text");
    CHECK(checkedRecursion, "L1d: stack-overflow-desktop-recursion collapses recursion cycle");
    CHECK(checkedWatchdog, "L1e: real-issue16-watchdog classified as watchdog");
    CHECK(checkedOther, "L1f: other-tweak attributes third-party tweak without false self-blame");
    CHECK(checkedAppOwn, "L1g: real-156-app-own-code: the app's own executable and frameworks are neither on-stack nor loaded tweaks");
}

static void test_L2_header_noise_gate(void) {
    __block int fgCalls = 0;
    BOOL (^fgPred)(NSString *, int) = ^BOOL(NSString *name, int pid) {
        fgCalls++;
        return [name isEqualToString:@"MobileSafari"] || [name isEqualToString:@"Procreate"] || pid == 777;
    };

    const char *dropHeaders[] = {
        "{\"bug_type\":\"202\",\"app_name\":\"SpringBoard\"}\n{\"threads\":[]}",
        "{\"bug_type\":\"142\",\"app_name\":\"mediaserverd\"}\n{}",
        "{\"bug_type\":\"292\",\"app_name\":\"cloudd\"}\n{}",
        "{\"bug_type\":\"288\",\"app_name\":\"SpringBoard\"}\n{}",
        "{\"bug_type\":\"309\",\"app_name\":\"suggestd\",\"pid\":412}\n{}",
        "{\"bug_type\":\"309\",\"app_name\":\"imagent\",\"pid\":455}\n{}",
        "{\"bug_type\":\"298\",\"app_name\":\"JetsamEvent\"}\n{\"processes\":[]}",
        "{\"bug_type\":\"298\",\"app_name\":\"Mail\",\"pid\":500}\n{}"
    };
    int acceptedDrops = 0;
    for (size_t i = 0; i < sizeof(dropHeaders) / sizeof(dropHeaders[0]); i++) {
        if (MSBDCrashHeaderAcceptsBytes((const uint8_t *)dropHeaders[i], strlen(dropHeaders[i]), NO, fgPred, NULL, NULL)) {
            acceptedDrops++;
        }
    }
    CHECK(acceptedDrops == 0 && fgCalls > 0, "L2a: 202/142/292/288, background daemon 309, and background Jetsam 298 all rejected at 512-byte header");

    const char *passHeaders[] = {
        "{\"bug_type\":\"309\",\"app_name\":\"MobileSafari\",\"pid\":777}\n{}",
        "{\"bug_type\":\"409\",\"app_name\":\"SpringBoard\",\"pid\":90}\n{}",
        "{\"bug_type\":\"298\",\"app_name\":\"Procreate\",\"pid\":777}\n{}"
    };
    int acceptedPass = 0;
    for (size_t i = 0; i < sizeof(passHeaders) / sizeof(passHeaders[0]); i++) {
        if (MSBDCrashHeaderAcceptsBytes((const uint8_t *)passHeaders[i], strlen(passHeaders[i]), NO, fgPred, NULL, NULL)) {
            acceptedPass++;
        }
    }
    CHECK(acceptedPass == 3, "L2b: foreground 309, SpringBoard 409 watchdog, and foreground 298 Jetsam all pass header gate");

    // BLOCKER-4 regression check: even if a permissive predicate returns YES, system-wide JetsamEvent is rejected
    const char *jetsamSummaryHdr = "{\"bug_type\":\"298\",\"app_name\":\"JetsamEvent\"}\n{\"processes\":[]}";
    BOOL jetsamAccepted = MSBDCrashHeaderAcceptsBytes((const uint8_t *)jetsamSummaryHdr, strlen(jetsamSummaryHdr), NO, ^BOOL(NSString *n, int p) { return YES; }, NULL, NULL);
    CHECK(!jetsamAccepted, "L2c: system-wide JetsamEvent (298) rejected unconditionally even under permissive predicate");

    // Post-parse user-app / extension / unlisted-daemon filter
    NSSet *knownBundles = [NSSet setWithArray:@[@"com.apple.mobilesafari", @"si.savageinteractive.procreate"]];
    NSSet *knownNames = [NSSet setWithArray:@[@"MobileSafari", @"Safari", @"Procreate"]];

    MSBDCrashSummary *extSum = [MSBDCrashSummary new];
    extSum.procName = @"WeatherWidget"; extSum.bundleID = @"com.apple.weather.widget";
    CHECK(!MSBDCrashSummaryAllowedForUserPopup(extSum, @{@"procPath": @"/Applications/Weather.app/PlugIns/WeatherWidget.appex/WeatherWidget"}, NO, knownBundles, knownNames),
          "L2d: background .appex widget extension rejected by MSBDCrashSummaryAllowedForUserPopup");

    MSBDCrashSummary *daemonSum = [MSBDCrashSummary new];
    daemonSum.procName = @"customd"; daemonSum.bundleID = @"com.example.customd";
    CHECK(!MSBDCrashSummaryAllowedForUserPopup(daemonSum, @{@"procPath": @"/var/jb/usr/bin/customd"}, NO, knownBundles, knownNames),
          "L2e: unlisted background daemon rejected via knownUserBundles when includeDaemons is NO");

    MSBDCrashSummary *safariSum = [MSBDCrashSummary new];
    safariSum.procName = @"MobileSafari"; safariSum.bundleID = @"com.apple.mobilesafari";
    MSBDCrashSummary *sbSum = [MSBDCrashSummary new];
    sbSum.procName = @"SpringBoard"; sbSum.bundleID = @"com.apple.springboard";
    CHECK(MSBDCrashSummaryAllowedForUserPopup(safariSum, @{@"procPath": @"/Applications/MobileSafari.app/MobileSafari"}, NO, knownBundles, knownNames) &&
          MSBDCrashSummaryAllowedForUserPopup(sbSum, @{@"procPath": @"/System/Library/CoreServices/SpringBoard.app/SpringBoard"}, NO, knownBundles, knownNames),
          "L2f: installed user app and SpringBoard pass MSBDCrashSummaryAllowedForUserPopup");
}

static void test_L3_launch_refusal_and_join(void) {
    // Verify embedded.mobileprovision XML ExpirationDate extraction
    const char *mockProv = "BINARY_CMS_HEADER<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
        "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">"
        "<plist version=\"1.0\"><dict><key>ExpirationDate</key><date>2024-05-01T12:00:00Z</date></dict></plist>CMS_TRAILER";
    NSDate *exp = MSBDProvisionExpirationDate([NSData dataWithBytes:mockProv length:strlen(mockProv)]);
    CHECK(exp != nil && [exp timeIntervalSinceNow] < 0, "L3a: embedded.mobileprovision ExpirationDate parsed without CMS library");

    MSBDCrashJoinTracker *join = [MSBDCrashJoinTracker new];

    // Case A: Expired sideload provisioning profile
    MSBDPendingExit *exA = [MSBDPendingExit new];
    exA.pid = 1001; exA.bundleID = @"com.sideload.game"; exA.appName = @"SideloadGame";
    exA.processAge = 0.06; exA.exitTime = 10.0; exA.domain = kMSBDRBSDomainCodesigning; exA.code = 1;
    exA.wasForeground = YES; exA.hasExpiredProvision = YES; exA.expiredDateString = @"2024-05-01";
    [join noteProcessExit:exA];
    CHECK([join flushMaturedSilentExitsAt:10.50].count == 0, "L3b: waits full 900 ms before declaring silent launch refusal");
    NSArray<MSBDCrashSummary *> *outA = [join flushMaturedSilentExitsAt:10.95];
    CHECK(outA.count == 1 && outA[0].isLaunchRefusal && [outA[0].plainCause containsString:@"expired"],
          "L3c: expired sideload profile reported clearly");

    // Case B: AMFI / CoreTrust policy rejection (no .ips)
    MSBDPendingExit *exB = [MSBDPendingExit new];
    exB.pid = 1002; exB.bundleID = @"com.troll.app"; exB.appName = @"TrollApp";
    exB.processAge = 0.05; exB.exitTime = 20.0; exB.domain = kMSBDRBSDomainCodesigning; exB.code = 1;
    exB.wasForeground = YES; exB.isAdHocOrCoreTrust = YES;
    [join noteProcessExit:exB];
    NSArray<MSBDCrashSummary *> *outB = [join flushMaturedSilentExitsAt:21.0];
    CHECK(outB.count == 1 && [outB[0].plainCause containsString:@"AMFI / CoreTrust"],
          "L3d: silent AMFI / CoreTrust launch refusal caught and explained");

    // Case C: SIGABRT exit followed 250 ms later by matching .ips -> coalesced into 1 alert
    MSBDPendingExit *exC = [MSBDPendingExit new];
    exC.pid = 2002; exC.bundleID = @"com.test.crash"; exC.appName = @"TestCrash";
    exC.processAge = 2.0; exC.exitTime = 30.0; exC.domain = kMSBDRBSDomainSignal; exC.code = SIGABRT; exC.wasForeground = YES;
    [join noteProcessExit:exC];
    MSBDCrashSummary *ipsC = [MSBDCrashSummary new];
    ipsC.pid = 2002; ipsC.procName = @"TestCrash";
    CHECK([join consumeMatchingExitForIPS:ipsC at:30.25] == YES && [ipsC.bundleID isEqualToString:@"com.test.crash"],
          "L3e: matching .ips within 900 ms consumes pending exit and inherits bundleID");
    CHECK([join flushMaturedSilentExitsAt:31.5].count == 0, "L3f: zero duplicate silent-exit alert after .ips join");

    // Case D: User-initiated Force Quit / Memory Monitor Relaunch suppressed
    [join noteUserInitiatedQuitForBundle:@"com.apple.mobilesafari" pid:3003 at:40.0];
    MSBDPendingExit *exD = [MSBDPendingExit new];
    exD.pid = 3003; exD.bundleID = @"com.apple.mobilesafari"; exD.appName = @"Safari";
    exD.processAge = 0.2; exD.exitTime = 40.3; exD.domain = kMSBDRBSDomainCodesigning; exD.code = 1;
    exD.wasForeground = YES; exD.isAdHocOrCoreTrust = YES;
    [join noteProcessExit:exD];
    CHECK([join flushMaturedSilentExitsAt:42.0].count == 0, "L3g: user-initiated quit produces zero crash alerts");

    // Case E (514b): who was ended by dyld is known on both ways, the report's and the silent exit's; nobody else is
    MSBDPendingExit *exE = [MSBDPendingExit new];
    exE.pid = 4004; exE.bundleID = @"local.webapp.0123456789abcdef"; exE.appName = @"WebApp";
    exE.processAge = 0.05; exE.exitTime = 50.0; exE.domain = kMSBDRBSDomainDyld; exE.code = 1;
    [join noteProcessExit:exE];
    NSArray<MSBDCrashSummary *> *outE = [join flushMaturedSilentExitsAt:51.0];
    CHECK(outE.count == 1 && outE[0].byDyld && !outA[0].byDyld && !outB[0].byDyld, "L3h: a silent exit in dyld is marked as dyld's, a refused profile or signature is not");
    NSDictionary *(^rep)(id) = ^NSDictionary *(id term) { return @{ @"procName": @"WebApp-0123456789abcdef", @"pid": @4004, @"coalitionName": @"local.webapp.0123456789abcdef", @"termination": term }; };
    CHECK(MSBDCrashReporterSummarizeBody(rep(@{ @"namespace": @"DYLD", @"code": @1, @"reasons": @[@"Library not loaded: @rpath/XUL"] }), nil, nil).byDyld, "L3i: a report whose end was dyld's is marked");
    CHECK(!MSBDCrashReporterSummarizeBody(rep(@{ @"namespace": @"SIGNAL", @"code": @6 }), nil, nil).byDyld && !MSBDCrashReporterSummarizeBody(rep(@"DYLD"), nil, nil).byDyld
          && !MSBDCrashReporterSummarizeBody(@{ @"procName": @"X" }, nil, nil).byDyld, "L3j: any other end, an odd or a missing termination is not");
}

static void test_L4_rate_limiter_and_loop_breaker(void) {
    MSBDCrashRateLimiter *rl = [MSBDCrashRateLimiter new];
    int count = 0; BOOL defIgnore = NO;

    CHECK([rl evaluateBundle:@"com.example.loop" at:0.0 outCount:&count outDefaultIgnore:&defIgnore] == MSBDRateShowNew && count == 1 && !defIgnore,
          "L4a: first crash opens 1 popup with Reopen as default");
    CHECK([rl evaluateBundle:@"com.example.loop" at:4.0 outCount:&count outDefaultIgnore:&defIgnore] == MSBDRateCoalesceUpdate && count == 2 && !defIgnore,
          "L4b: second crash coalesces in place");
    CHECK([rl evaluateBundle:@"com.example.loop" at:8.0 outCount:&count outDefaultIgnore:&defIgnore] == MSBDRateCoalesceUpdate && count == 3 && defIgnore,
          "L4c: third crash flips default button from Reopen to Ignore");
    CHECK([rl evaluateBundle:@"com.example.loop" at:12.0 outCount:&count outDefaultIgnore:&defIgnore] == MSBDRateCoalesceUpdate && count == 4 && defIgnore,
          "L4d: fourth crash increments counter without new popup");
    CHECK([rl evaluateBundle:@"com.example.loop" at:18.0 outCount:&count outDefaultIgnore:&defIgnore] == MSBDRateCoalesceUpdate && count == 5 && defIgnore,
          "L4e: fifth crash reaches (5 times) with Ignore default");

    // Distinct crash storm: 1 already shown above (com.example.loop), add 4 more distinct bundles within 10 s:
    CHECK([rl evaluateBundle:@"com.storm.two"   at:20.0 outCount:NULL outDefaultIgnore:NULL] == MSBDRateShowNew, "L4f: 2nd distinct app allowed");
    CHECK([rl evaluateBundle:@"com.storm.three" at:22.0 outCount:NULL outDefaultIgnore:NULL] == MSBDRateShowNew, "L4g: 3rd distinct app allowed");
    CHECK([rl evaluateBundle:@"com.storm.four"  at:24.0 outCount:NULL outDefaultIgnore:&defIgnore] == MSBDRateStormSummary && defIgnore,
          "L4h: 4th distinct crash in 120 s triggers single storm summary");
    CHECK([rl evaluateBundle:@"com.storm.five"  at:26.0 outCount:NULL outDefaultIgnore:NULL] == MSBDRateSuppressed,
          "L4i: 5th distinct crash suppressed during storm cooldown");
}

static void test_L5_symbolicator_tiers(NSString *selfBinaryPath) {
    // Tier 1: dladdr + simulated arm64e high-byte PAC bits (0x8012000000000000ULL)
    uint64_t fnAddr = MSBDStripPAC64((uint64_t)(uintptr_t)&f55_exported_test_target);
    uint64_t pacTagged = (0x8012ULL << 48) | (fnAddr + 4ULL);
    NSString *s1 = MSBDSpinSymResolveAddress(pacTagged, fnAddr - 4096ULL, fnAddr + 4096ULL);
    CHECK([s1 isEqualToString:@"f55_exported_test_target + 4"], "L5a: Tier 1 spinsym strips arm64e PAC tag and resolves exact + 4 offset");

    // Tier 2: __objc_classlist IMP range scan (recovers Objective-C selector even after strip -x!)
    F55HiddenTestObj *obj = [F55HiddenTestObj new];
    [obj secretCrashFrame:3];
    IMP secretImp = [F55HiddenTestObj instanceMethodForSelector:@selector(secretCrashFrame:)];
    uint64_t impVA = MSBDStripPAC64((uint64_t)(uintptr_t)secretImp);
    uint64_t taggedImpInside = (0x8055ULL << 48) | (impVA + 8ULL);

    const struct mach_header_64 *ownHdr = NULL;
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const struct mach_header_64 *h = (const struct mach_header_64 *)_dyld_get_image_header(i);
        NSString *tryName = MSBDObjCResolveInHeader(h, taggedImpInside);
        if (tryName) {
            ownHdr = h;
            CHECK([tryName isEqualToString:@"-[F55HiddenTestObj secretCrashFrame:] + 8"],
                  "L5b: Tier 2 __objc_classlist IMP scanner recovers exact -[F55HiddenTestObj secretCrashFrame:] + 8");
            break;
        }
    }
    CHECK(ownHdr != NULL, "L5c: Tier 2 found F55HiddenTestObj in current binary's __objc_classlist");

    // Tier 3: Bounded pread LC_SYMTAB on disk (when unstripped binary path provided)
    if (selfBinaryPath.length && ![selfBinaryPath hasSuffix:@".stripped"]) {
        Dl_info di;
        if (dladdr((const void *)(uintptr_t)fnAddr, &di) && di.dli_fbase) {
            uint64_t imgOff = fnAddr + 4ULL - MSBDStripPAC64((uint64_t)(uintptr_t)di.dli_fbase);
            NSString *s3 = MSBDMachOPreadResolve(selfBinaryPath, nil, imgOff);
            CHECK([s3 isEqualToString:@"f55_exported_test_target + 4"], "L5d: Tier 3 pread LC_SYMTAB resolves symbol + offset from disk without dlopen");
        }
    }

    // BLOCKER-5 regression check: dyld shared-cache system frameworks are skipped, while rootless tweak dylibs are not
    CHECK(MSBDPathIsInDyldSharedCache("/System/Library/Frameworks/Foundation.framework/Foundation") == YES &&
          MSBDPathIsInDyldSharedCache("/usr/lib/libobjc.A.dylib") == YES &&
          MSBDPathIsInDyldSharedCache("/var/jb/usr/lib/TweakInject/MacStatusBar.dylib") == NO,
          "L5e: Tier 2 skips dyld shared-cache paths while allowing /var/jb/usr/lib/TweakInject dylibs");
}

static void test_L6_privacy_sanitizer(void) {
    NSString *dirty = @"Exception: <UITextView: 0x104; text = 'My private sticky note password'>\n"
                      @"Path: /var/mobile/Containers/Data/Application/12345678-ABCD-1234-ABCD-1234567890AB/Documents/secret.pdf\n"
                      @"Bundle: /private/var/containers/Bundle/Application/87654321-DCBA-4321-DCBA-BA0987654321/Foo.app/Foo\n"
                      @"Group: /var/mobile/Containers/Shared/AppGroup/11112222-3333-4444-5555-666677778888/Library/Caches\n"
                      @"Ext: /var/mobile/Containers/Data/PluginKitPlugin/9999AAAA-BBBB-CCCC-DDDD-EEEEFFFF0000/tmp\n"
                      @"Host: /Users/alexsmith/Desktop/build.m\n"
                      @"\"UniqueDeviceID\": \"00008103-0011223344556677\"\n"
                      @"MAC: a4:83:e7:11:22:33";
    NSString *clean = MSBDCrashRepSanitize(dirty);
    CHECK(![clean containsString:@"private sticky note"], "L6a: strips CauseHide.h quoted view user text");
    CHECK(![clean containsString:@"12345678-ABCD"] && [clean containsString:@"<AppUUID>"], "L6b: strips app Data container UUID");
    CHECK(![clean containsString:@"87654321-DCBA"] && ![clean containsString:@"11112222-3333"] && ![clean containsString:@"9999AAAA-BBBB"],
          "L6f: strips lowercase /var/containers/Bundle, Shared/AppGroup, and PluginKitPlugin UUIDs");
    CHECK(![clean containsString:@"alexsmith"] && [clean containsString:@"/Users/<redacted>/"], "L6c: strips /Users/<name>/");
    CHECK(![clean containsString:@"0011223344556677"], "L6d: strips UDID");
    CHECK(![clean containsString:@"a4:83:e7:11:22:33"] && [clean containsString:@"<MAC>"], "L6e: strips MAC address");
}

static void test_L7_corrupt_macho_pread_safety(NSString *workDir) {
    // (a) Truncated 128-byte garbage file
    NSString *truncPath = [workDir stringByAppendingPathComponent:@"corrupt128.dylib"];
    uint8_t junk[128];
    memset(junk, 0xA5, sizeof(junk));
    *(uint32_t *)junk = MH_MAGIC_64;
    [[NSData dataWithBytes:junk length:sizeof(junk)] writeToFile:truncPath atomically:YES];
    CHECK(MSBDMachOPreadResolve(truncPath, nil, 0x100) == nil, "L7a: truncated 128-byte Mach-O returns nil cleanly");

    // (b) Out-of-bounds symoff = 0x7fffffff and huge nsyms
    NSString *oobPath = [workDir stringByAppendingPathComponent:@"oob_symtab.dylib"];
    uint8_t buf[256];
    memset(buf, 0, sizeof(buf));
    struct mach_header_64 *mh = (struct mach_header_64 *)buf;
    mh->magic = MH_MAGIC_64;
    mh->ncmds = 2;
    mh->sizeofcmds = sizeof(struct segment_command_64) + sizeof(struct symtab_command);
    struct segment_command_64 *seg = (struct segment_command_64 *)(buf + sizeof(struct mach_header_64));
    seg->cmd = LC_SEGMENT_64;
    seg->cmdsize = sizeof(struct segment_command_64);
    strncpy(seg->segname, "__TEXT", 16);
    seg->vmaddr = 0x100000000ULL;
    struct symtab_command *sc = (struct symtab_command *)((uint8_t *)seg + sizeof(struct segment_command_64));
    sc->cmd = LC_SYMTAB;
    sc->cmdsize = sizeof(struct symtab_command);
    sc->symoff = 0x7fffffffU;
    sc->nsyms = 50000U;
    sc->stroff = 0x7ffffff0U;
    sc->strsize = 4096U;
    [[NSData dataWithBytes:buf length:sizeof(buf)] writeToFile:oobPath atomically:YES];
    CHECK(MSBDMachOPreadResolve(oobPath, nil, 0x20) == nil, "L7b: out-of-bounds symoff=0x7fffffff rejected safely without OOB read");
}

// ---- L8 (1.8.9.3): "Tweaks on stack" names only tweaks, never the app's own code (1.8.9.2 listed an app's own framework and the app) ----
// Variants of the real app report (real-156-app-own-code.ips): its body, with images and frames added or its process moved.
static NSMutableDictionary *L8Body(NSString *fixturesDir) {
    NSData *d = [NSData dataWithContentsOfFile:[fixturesDir stringByAppendingPathComponent:@"real-156-app-own-code.ips"]];
    const char *b = d.bytes;
    const char *nl = d.length ? memchr(b, '\n', d.length) : NULL;
    if (!nl) return nil;
    NSData *bodyData = [d subdataWithRange:NSMakeRange((NSUInteger)(nl - b) + 1, d.length - (NSUInteger)(nl - b) - 1)];
    id body = [NSJSONSerialization JSONObjectWithData:bodyData options:NSJSONReadingMutableContainers error:nil];
    return [body isKindOfClass:[NSMutableDictionary class]] ? body : nil;
}
static NSUInteger L8AddImage(NSMutableDictionary *body, NSString *path) {
    NSMutableArray *imgs = body[@"usedImages"];
    [imgs addObject:[@{@"source": @"P", @"arch": @"arm64e", @"base": @(0x110000000ULL + 0x100000ULL * imgs.count), @"size": @(0x10000),
                       @"uuid": @"00000000-0000-4000-8000-000000000012", @"path": path, @"name": path.lastPathComponent} mutableCopy]];
    return imgs.count - 1;
}
static NSMutableArray *L8Fault(NSMutableDictionary *body) {
    return body[@"threads"][[body[@"faultingThread"] unsignedIntegerValue]][@"frames"];
}
static void L8PutOnStack(NSMutableDictionary *body, NSUInteger image, NSUInteger at) {   // (a frame of that image, called from the frame below it)
    [L8Fault(body) insertObject:[@{@"imageIndex": @(image), @"imageOffset": @(0x1234 + at)} mutableCopy] atIndex:at];
}
static void L8MoveProcess(NSMutableDictionary *body, NSString *newRoot, NSString *newExe) {   // (the app's bundle and executable elsewhere)
    NSString *oldRoot = @"/private/var/containers/Bundle/Application/X/App.app/";
    for (NSMutableDictionary *img in body[@"usedImages"]) {
        NSString *p = img[@"path"];
        if (![p hasPrefix:oldRoot]) continue;
        img[@"path"] = [p isEqualToString:body[@"procPath"]] ? newExe : [newRoot stringByAppendingString:[p substringFromIndex:oldRoot.length]];
    }
    body[@"procPath"] = newExe;
}
static NSString *L8Join(NSArray<NSString *> *a) { return [a componentsJoinedByString:@" | "]; }

static void test_L8_app_own_code_not_tweaks(NSString *fixturesDir) {
    NSMutableDictionary *base = L8Body(fixturesDir);
    CHECK(base != nil && [base[@"procPath"] isEqualToString:@"/private/var/containers/Bundle/Application/X/App.app/App"], "L8a: real app report loads with its procPath");
    if (!base) return;
    MSBDCrashSummary *s;

    // b) a rootless tweak (Dopamine's real path form) on the crashing stack under the app's own frames, a second one only loaded
    NSMutableDictionary *b = L8Body(fixturesDir);
    NSUInteger ta = L8AddImage(b, @"/private/preboot/X/dopamine-X/procursus/usr/lib/TweakInject/OtherTweakA.dylib");
    L8AddImage(b, @"/var/jb/usr/lib/TweakInject/OtherTweakB.dylib");
    L8PutOnStack(b, ta, 3);
    s = MSBDCrashReporterSummarizeBody(b, nil, nil);
    CHECK([L8Join(s.tweaksOnStack) isEqualToString:@"OtherTweakA.dylib"] && [L8Join(s.tweaksLoaded) isEqualToString:@"OtherTweakB.dylib"],
          "L8b: an injected tweak on the stack is named, the app's own code is not; a loaded-only tweak is listed as loaded");

    // c) a tweak's framework from the jailbreak's root in an App Store / TrollStore app: tweak code
    NSMutableDictionary *c = L8Body(fixturesDir);
    L8PutOnStack(c, L8AddImage(c, @"/private/preboot/X/dopamine-X/procursus/Library/Frameworks/OtherTweakF.framework/OtherTweakF"), 3);
    s = MSBDCrashReporterSummarizeBody(c, nil, nil);
    CHECK([L8Join(s.tweaksOnStack) isEqualToString:@"OtherTweakF"], "L8c: a jailbreak-root framework in a non-jailbreak app counts as tweak code");

    // d) a jailbreak app (its bundle in the jailbreak's root, /private/var form): its own code and its jailbreak libraries are not tweaks;
    //    a TweakInject tweak injected into it still is
    NSMutableDictionary *d = L8Body(fixturesDir);
    L8MoveProcess(d, @"/var/jb/Applications/App.app/", @"/private/var/jb/Applications/App.app/App");
    L8PutOnStack(d, L8AddImage(d, @"/var/jb/usr/lib/libotherdep.dylib"), 3);
    s = MSBDCrashReporterSummarizeBody(d, nil, nil);
    CHECK(s.tweaksOnStack.count == 0 && s.tweaksLoaded.count == 0, "L8d: a jailbreak app's own code and its linked jailbreak libraries are not tweaks");
    L8PutOnStack(d, L8AddImage(d, @"/var/jb/usr/lib/TweakInject/OtherTweakA.dylib"), 3);
    s = MSBDCrashReporterSummarizeBody(d, nil, nil);
    CHECK([L8Join(s.tweaksOnStack) isEqualToString:@"OtherTweakA.dylib"], "L8e: a tweak injected into a jailbreak app is still named");

    // f) a jailbreak tool (no bundle): its executable is its own code
    NSMutableDictionary *f = L8Body(fixturesDir);
    L8MoveProcess(f, @"/var/jb/usr/libexec/", @"/private/preboot/X/dopamine-X/procursus/usr/libexec/apptool");
    s = MSBDCrashReporterSummarizeBody(f, nil, nil);
    CHECK(s.tweaksOnStack.count == 0 && s.tweaksLoaded.count == 0, "L8f: a jailbreak tool's own executable is not a tweak");

    // g) an app extension: its host app's frameworks are the app's own code
    NSMutableDictionary *g = L8Body(fixturesDir);
    g[@"procPath"] = @"/var/containers/Bundle/Application/X/App.app/PlugIns/AppExt.appex/AppExt";
    L8PutOnStack(g, L8AddImage(g, @"/private/var/containers/Bundle/Application/X/App.app/PlugIns/AppExt.appex/AppExt"), 3);
    s = MSBDCrashReporterSummarizeBody(g, nil, nil);
    CHECK(s.tweaksOnStack.count == 0 && s.tweaksLoaded.count == 0 &&
          [MSBDCrashOwnCodeRoot(g) isEqualToString:@"/var/containers/Bundle/Application/X/App.app/"],
          "L8g: an extension's own code and its host app's frameworks are not tweaks (outermost bundle, /var and /private/var alike)");

    // h) a stack overflow in the app's own code must not hide the tweak that started it
    NSMutableDictionary *h = L8Body(fixturesDir);
    NSUInteger th = L8AddImage(h, @"/var/jb/usr/lib/TweakInject/OtherTweakA.dylib");
    NSMutableArray *fr = L8Fault(h);
    NSUInteger app = 5;   // (the app's executable in the real report)
    CHECK([[h[@"usedImages"][app] objectForKey:@"path"] hasSuffix:@"/App.app/App"], "L8h0: image 5 is the app's executable");
    for (int i = 0; i < 150; i++) {
        [fr insertObject:[@{@"imageIndex": @(app), @"imageOffset": @(0x4000)} mutableCopy] atIndex:3];
        [fr insertObject:[@{@"imageIndex": @(app), @"imageOffset": @(0x4100)} mutableCopy] atIndex:3];
    }
    [fr insertObject:[@{@"imageIndex": @(th), @"imageOffset": @(0x2222)} mutableCopy] atIndex:fr.count - 2];
    s = MSBDCrashReporterSummarizeBody(h, nil, nil);
    CHECK([L8Join(s.tweaksOnStack) isEqualToString:@"OtherTweakA.dylib"], "L8h: the app's own recursion does not hide the tweak below it, nor is the app named");

    // i) the rule itself: the own bundle wins even over a tweak-folder-looking path inside it; Apple and container paths are never tweaks
    CHECK(!MSBDCrashImageIsTweak(@"/var/jb/Applications/App.app/Frameworks/TweakInject/X.dylib", @"/var/jb/Applications/App.app/", NO) &&
          !MSBDCrashImageIsTweak(@"/private/var/containers/Bundle/Application/Y/Other.app/Other", nil, NO) &&
          !MSBDCrashImageIsTweak(@"/Applications/MobileSafari.app/MobileSafari", nil, NO) &&
          MSBDCrashImageIsTweak(@"/var/containers/Bundle/Application/.jbroot-0123/usr/lib/libdep.dylib", nil, NO) &&
          MSBDCrashImageIsTweak(@"/private/preboot/X/jb-X/procursus/Library/MobileSubstrate/DynamicLibraries/T.dylib", @"/var/jb/Applications/S.app/", YES),
          "L8i: MSBDCrashImageIsTweak: own bundle first, then tweak folders, then the jailbreak root only for a non-jailbreak process");
}

static void test_L9_localized_app_display_name(void) {
    NSDictionary *photosBody = @{
        @"procName": @"MobileSlideShow",
        @"procPath": @"/Applications/MobileSlideShow.app/MobileSlideShow",
        @"bundleInfo": @{ @"CFBundleIdentifier": @"com.apple.mobileslideshow" },
        @"pid": @32064,
        @"faultingThread": @0,
        @"usedImages": @[],
        @"threads": @[@{ @"triggered": @YES, @"frames": @[] }]
    };
    MSBDCrashSummary *s = MSBDCrashReporterSummarizeBody(photosBody, nil, nil);
    CHECK([s.procName isEqualToString:@"MobileSlideShow"] && [s.headline isEqualToString:@"MobileSlideShow quit unexpectedly."],
          "L9a: raw .ips summary starts with binary procName");
    MSBDCrashReporterApplyDisplayName(s, @"Photos");
    CHECK([s.appName isEqualToString:@"Photos"] && [s.procName isEqualToString:@"MobileSlideShow"] &&
          [s.headline isEqualToString:@"Photos quit unexpectedly."],
          "L9b: MSBDCrashReporterApplyDisplayName sets localized headline while preserving procName for process matching");
    MSBDCrashReporterApplyDisplayName(s, @"   ");
    CHECK([s.appName isEqualToString:@"Photos"] && [s.headline isEqualToString:@"Photos quit unexpectedly."],
          "L9c: blank displayName does not clobber resolved appName");

    // FrontBoard pending exit join also supplies localized displayName onto .ips summary
    MSBDCrashSummary *s2 = MSBDCrashReporterSummarizeBody(photosBody, nil, nil);
    MSBDCrashJoinTracker *jt = [MSBDCrashJoinTracker new];
    MSBDPendingExit *pe = [MSBDPendingExit new];
    pe.bundleID = @"com.apple.mobileslideshow";
    pe.appName = @"Photos";
    pe.pid = 32064;
    pe.domain = 2;
    pe.code = 6;
    pe.exitTime = 100.0;
    pe.wasForeground = YES;
    pe.processAge = 12.0;
    [jt noteProcessExit:pe];
    CHECK([jt consumeMatchingExitForIPS:s2 at:100.2] && [s2.headline isEqualToString:@"Photos quit unexpectedly."],
          "L9d: consumeMatchingExitForIPS applies pending exit localized appName to .ips headline");
}

int main(int argc, const char **argv) {
    struct rlimit rl = {0, 0};
    setrlimit(RLIMIT_CORE, &rl);
    @autoreleasepool {
        NSString *fixturesDir = argc > 1 ? @(argv[1]) : @"crash-fixtures";
        NSString *workDir = argc > 2 ? @(argv[2]) : NSTemporaryDirectory();
        NSString *selfBin = @(argv[0]);
        test_L1_corpus_fixtures(fixturesDir);
        test_L2_header_noise_gate();
        test_L3_launch_refusal_and_join();
        test_L4_rate_limiter_and_loop_breaker();
        test_L5_symbolicator_tiers(selfBin);
        test_L6_privacy_sanitizer();
        test_L7_corrupt_macho_pread_safety(workDir);
        test_L8_app_own_code_not_tweaks(fixturesDir);
        test_L9_localized_app_display_name();
        if (gFails == 0) {
            printf("PASS: test-crashreporter (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-crashreporter (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
