// CrashReporterRule.h -- Mac-Style Crash Reporter pure rules, 3-tier on-device symbolicator, rate limiter, and sanitizer (1.8.9.2).
// Reuses CrashBlame.h and CauseHide.h without duplicating parsing logic, and runs headless on Mac in tools/test-crashreporter.m.
// Covers:
//  - 512-byte line-1 .ips header noise gate (drops 202/142/292/211/193/288 and background daemons before full JSON parse);
//  - 900 ms .ips + FrontBoard exit join & launch-refusal classifier (expired provisioning profile, AMFI/CoreTrust, dyld, foreground Jetsam);
//  - User-initiated quit suppressor (Force Quit, Traffic Light close, Switcher swipe-up, Memory Monitor Quit/Relaunch);
//  - Per-app (1/60s) & global (3/120s) rate limiter with loop-breaker default button flip (Reopen -> Ignore at crash #3);
//  - 3-tier lazy symbolicator: (1) shared-cache dladdr with PAC strip, (2) safe non-shared-cache objc_copyClassNamesForImage IMP lookup,
//    (3) bounded pread LC_SYMTAB reader (never dlopen!) with strict Mach-O slice bounds validation;
//  - Privacy sanitizer (UDID, serial, MACs, container UUIDs, /Users/<name>, and CauseHide.h quoted user text).
#ifndef MSBD_CRASH_REPORTER_RULE_H
#define MSBD_CRASH_REPORTER_RULE_H

#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach-o/fat.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <objc/runtime.h>
#include <signal.h>
#include <sys/stat.h>
#include <unistd.h>
#include "CrashBlame.h"
#include "CauseHide.h"

// The mark up to which the folder's reports count as read (the newest one's time). It never stays in the future (after 1.9.5): with the iPad's date set
// ahead once, one report raised it, and after the date was put right no report got its card until that day came. `news`: how long a report is news, s.
static inline double MSBDCrashMarkNow(double mark, double now, double news) { return mark > now + 1.0 ? now - news : mark; }
static inline double MSBDCrashMarkRaised(double mark, double fileTime, double now) { return fileTime > mark && fileTime <= now + 1.0 ? fileTime : mark; }

extern bool _dyld_shared_cache_contains_path(const char *path) __attribute__((weak_import));

#define MSBD_CRASH_REP_PREF_KEY      "crashReporterEnabled"
#define MSBD_CRASH_DAEMON_PREF_KEY   "crashReporterDaemons"
#define MSBD_CRASH_OPEN_REPORT_NOTE  "com.besiktasliseba.macstatusbar.openCrashReport"

#ifndef MSBD_CRASH_REP_STATE_PATH
#define MSBD_CRASH_REP_STATE_PATH    "/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-CrashReporterState.plist"
#endif

// Default ON (1) when unset (-1); Include Background Daemons defaults OFF (0).
static inline int MSBDCrashReporterOn(int stored) { return stored >= 0 ? (stored != 0) : 1; }
static inline int MSBDCrashReporterDaemonsOn(int stored) { return stored > 0 ? 1 : 0; }

// ---- PAC Pointer Mask ----
static inline uint64_t MSBDStripPAC64(uint64_t addr) {
#if defined(__x86_64__)
    // Preserve canonical 47-bit x86_64 user VAs while stripping simulated arm64e high-tag test pointers.
    if ((addr >> 48) != 0ULL && ((addr >> 47) & 1ULL) == 0ULL) return addr & 0x0000007fffffffffULL;
    return addr & 0x00007fffffffffffULL;
#else
    return addr & 0x0000007fffffffffULL;
#endif
}

// ---- 1. 512-byte Line-1 .ips Header Noise Gate ----
static inline BOOL MSBDCrashIsKnownBackgroundDaemon(NSString *name) {
    if (!name.length) return NO;
    if ([name isEqualToString:@"SpringBoard"] || [name isEqualToString:@"backboardd"]) return NO;
    static NSSet<NSString *> *daemons;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        daemons = [NSSet setWithArray:@[
            @"suggestd", @"spotlightknowledged", @"duetexpertd", @"searchd", @"coreduetd",
            @"parsecd", @"symptomsd", @"rapportd", @"identityservicesd", @"analyticsd",
            @"diagnosticd", @"powerlogHelperd", @"locationd", @"mediaserverd", @"CommCenter",
            @"wifid", @"bluetoothd", @"dasd", @"installd", @"nsurlsessiond", @"cloudd",
            @"bird", @"apsd", @"watchdogd", @"osanalyticshelper", @"ReportCrash",
            @"logd", @"notifyd", @"trustd", @"securityd", @"runningboardd", @"useractivityd"
        ]];
    });
    return [daemons containsObject:name];
}

// Inspects only the first <= 512 bytes (line 1 JSON header) of an .ips file.
// Returns YES only when the report merits full JSON body parsing.
static inline BOOL MSBDCrashHeaderAcceptsBytes(const uint8_t *bytes, size_t len, BOOL includeDaemons,
                                               BOOL (^isForegroundProcess)(NSString *procName, int pid),
                                               NSString **outBugType, NSString **outAppName) {
    if (!bytes || len == 0) return NO;
    size_t cap = len < 512 ? len : 512;
    const uint8_t *nl = (const uint8_t *)memchr(bytes, '\n', cap);
    size_t lineLen = nl ? (size_t)(nl - bytes) : cap;
    if (lineLen < 2 || bytes[0] != '{') return NO;
    NSData *hdrData = [NSData dataWithBytesNoCopy:(void *)bytes length:lineLen freeWhenDone:NO];
    NSDictionary *hdr = [NSJSONSerialization JSONObjectWithData:hdrData options:0 error:nil];
    if (![hdr isKindOfClass:[NSDictionary class]]) return NO;

    NSString *bug = [hdr[@"bug_type"] isKindOfClass:[NSString class]] ? hdr[@"bug_type"] : @"";
    NSString *app = [hdr[@"app_name"] isKindOfClass:[NSString class]] ? hdr[@"app_name"] :
                    ([hdr[@"name"] isKindOfClass:[NSString class]] ? hdr[@"name"] : @"");
    int pid = [hdr[@"pid"] respondsToSelector:@selector(intValue)] ? [hdr[@"pid"] intValue] : 0;
    if (outBugType) *outBugType = bug;
    if (outAppName) *outAppName = app;

    // Resource / spindump / analytics reports are never crash popups.
    if ([bug isEqualToString:@"202"] || [bug isEqualToString:@"142"] || [bug isEqualToString:@"292"] ||
        [bug isEqualToString:@"211"] || [bug isEqualToString:@"193"] || [bug isEqualToString:@"288"] ||
        [bug isEqualToString:@"109"] || [bug isEqualToString:@"313"]) {
        return NO;
    }

    // System-wide JetsamEvent summaries use "app_name":"JetsamEvent" and a "processes" table rather than thread stacks;
    // real foreground Jetsam kills are reported via DMCrashNoteAppExit -> MSBDCrashJoinTracker.
    if ([app isEqualToString:@"JetsamEvent"]) return NO;

    // JetsamEvent (298): only accepted when header names an actual foreground user app itself.
    if ([bug isEqualToString:@"298"]) {
        return (app.length > 0 && isForegroundProcess) ? isForegroundProcess(app, pid) : NO;
    }

    // Standard crash (309) or watchdog stackshot (409):
    if (![bug isEqualToString:@"309"] && ![bug isEqualToString:@"409"]) return NO;
    if (!includeDaemons) {
        if (MSBDCrashIsKnownBackgroundDaemon(app)) return NO;
        // If caller supplies a foreground/user-app predicate, reject non-foreground daemons without UI bundles.
        if (isForegroundProcess && ![app isEqualToString:@"SpringBoard"] && ![app isEqualToString:@"backboardd"]) {
            if (!isForegroundProcess(app, pid)) return NO;
        }
    }
    return YES;
}

// ---- 2. Report Summary & Tweak Attribution (reusing CrashBlame.h) ----
@interface MSBDCrashSummary : NSObject
@property (nonatomic, copy) NSString *procName;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic) int pid;
@property (nonatomic, copy) NSString *headline;
@property (nonatomic, copy) NSString *plainCause;
@property (nonatomic, copy) NSString *whereText;
@property (nonatomic, copy) NSArray<NSString *> *tweaksOnStack;
@property (nonatomic, copy) NSArray<NSString *> *tweaksLoaded;
@property (nonatomic) BOOL oursInvolved;
@property (nonatomic) BOOL isWatchdog;
@property (nonatomic) BOOL isLaunchRefusal;
@property (nonatomic) BOOL isForegroundJetsam;
@property (nonatomic) BOOL canReopen;
@property (nonatomic) BOOL byDyld;           // (514b: ended by dyld before its first line ran: a library is missing)
@end

#ifndef MSBD_CRASH_RULE_NO_IMPL
@implementation MSBDCrashSummary
@end
#endif

// ---- 2a. Which images are tweaks (1.8.9.3) ----
// CrashBlame.h's image kinds were made for SpringBoard, where every image that is not Apple's got there by injection. In an app they are not
// enough: 1.8.9.2 listed a virtual machine app's own emulator framework and the app itself as "Tweaks on stack". A tweak here is a non-Apple
// image that is not ours, not jailbreak infrastructure, not inside the crashing process's own bundle (its executable, Frameworks/, PlugIns/), and
// either in a tweak folder (TweakInject, MobileSubstrate DynamicLibraries) or anywhere in the jailbreak's root while the process itself is not
// from there: an App Store, TrollStore or system app only gets jailbreak code through a tweak (a tweak's framework, a library it loads, its
// settings page). In a process from the jailbreak's root (Sileo, a tool), its jailbreak libraries are its own linked code. Anything else (an app
// container, /Applications) is not a tweak.
static inline NSString *MSBDCrashNormPath(NSString *p) {
    if (![p isKindOfClass:[NSString class]]) return @"";
    return [p hasPrefix:@"/private/var/"] ? [p substringFromIndex:8] : p;   // (reports name /private/var/..., /var is its link)
}
static inline BOOL MSBDCrashPathInJailbreakRoot(NSString *p) {   // (p normalized; rootless: Dopamine, palera1n, roothide)
    return [p hasPrefix:@"/var/jb/"] || ([p hasPrefix:@"/private/preboot/"] && [p containsString:@"/procursus/"]) || [p containsString:@"/.jbroot-"];
}
static inline BOOL MSBDCrashPathInTweakFolder(NSString *p) {
    return [p containsString:@"/TweakInject/"] || [p containsString:@"/MobileSubstrate/DynamicLibraries/"];
}
// The crashing process's own code: its outermost bundle ("/var/.../X.app/", an extension's host app too) or, for a tool, its executable; nil
// when the report names no process path.
static inline NSString *MSBDCrashOwnCodeRoot(NSDictionary *body) {
    NSString *proc = [body isKindOfClass:[NSDictionary class]] ? MSBDCrashNormPath(body[@"procPath"]) : @"";
    if (!proc.length) return nil;
    NSRange r = [proc rangeOfString:@".app/"];
    return r.location != NSNotFound ? [proc substringToIndex:NSMaxRange(r)] : proc;
}
static inline BOOL MSBDCrashImageIsTweak(NSString *path, NSString *ownRoot, BOOL procInJailbreak) {
    NSString *p = MSBDCrashNormPath(path);
    if (!p.length) return NO;
    if (ownRoot.length && ([ownRoot hasSuffix:@"/"] ? [p hasPrefix:ownRoot] : [p isEqualToString:ownRoot])) return NO;
    if (MSBDCrashPathInTweakFolder(p)) return YES;
    return MSBDCrashPathInJailbreakRoot(p) && !procInJailbreak;
}

static inline MSBDCrashSummary *MSBDCrashReporterSummarizeBody(NSDictionary *body, NSString *crashMapText, NSString *deathRecordReason) {
    if (![body isKindOfClass:[NSDictionary class]]) return nil;
    MSBDCrashSummary *sum = [MSBDCrashSummary new];
    NSString *proc = [body[@"procName"] isKindOfClass:[NSString class]] ? body[@"procName"] : @"App";
    NSString *bid = @"";
    if ([body[@"coalitionName"] isKindOfClass:[NSString class]]) bid = body[@"coalitionName"];
    if ([body[@"bundleInfo"] isKindOfClass:[NSDictionary class]] && [body[@"bundleInfo"][@"CFBundleIdentifier"] isKindOfClass:[NSString class]]) {
        bid = body[@"bundleInfo"][@"CFBundleIdentifier"];
    }
    sum.procName = proc;
    sum.appName = proc;
    sum.bundleID = bid;
    sum.pid = [body[@"pid"] respondsToSelector:@selector(intValue)] ? [body[@"pid"] intValue] : 0;
    sum.isWatchdog = MSBDBlameIsWatchdog(body);
    NSDictionary *term = [body[@"termination"] isKindOfClass:[NSDictionary class]] ? body[@"termination"] : nil;
    sum.byDyld = [term[@"namespace"] isEqual:@"DYLD"];
    sum.canReopen = bid.length > 0 && ![proc isEqualToString:@"SpringBoard"] && ![proc isEqualToString:@"backboardd"] && ![bid isEqualToString:@"com.apple.springboard"];
    sum.headline = [NSString stringWithFormat:@"%@ quit unexpectedly.", proc];

    NSArray<NSString *> *deathLine = MSBDCauseLineFor(body);
    if (!deathLine && deathRecordReason.length) {
        deathLine = @[@"0", @"0", @"0", @"-", deathRecordReason, @"-"];
    }
    sum.plainCause = MSBDBlameCauseText(body, deathLine);
    sum.whereText = MSBDBlameWhere(body);

    // Collect tweaks on crashing stack (exception backtrace first, then faulting thread; collapsing stack-overflow recursion).
    NSArray *images = nil, *extra = nil;
    MSBDBlameImageLists(body, &images, &extra);
    NSUInteger imageCount = MAX(images.count, extra.count);

    NSArray *threads = [body[@"threads"] isKindOfClass:[NSArray class]] ? body[@"threads"] : nil;
    NSArray *faultFrames = nil;
    id ft = body[@"faultingThread"];
    if ([ft isKindOfClass:[NSNumber class]] && [ft unsignedIntegerValue] < threads.count && [threads[[ft unsignedIntegerValue]] isKindOfClass:[NSDictionary class]]) {
        faultFrames = threads[[ft unsignedIntegerValue]][@"frames"];
    }
    if (![faultFrames isKindOfClass:[NSArray class]]) {
        for (NSDictionary *t in threads) {
            if ([t isKindOfClass:[NSDictionary class]] && [t[@"triggered"] boolValue] && [t[@"frames"] isKindOfClass:[NSArray class]]) {
                faultFrames = t[@"frames"];
                break;
            }
        }
    }
    NSArray *excFrames = [body[@"lastExceptionBacktrace"] isKindOfClass:[NSArray class]] ? body[@"lastExceptionBacktrace"] : nil;
    NSString *ownRoot = MSBDCrashOwnCodeRoot(body);
    BOOL procInJailbreak = ownRoot.length && MSBDCrashPathInJailbreakRoot(ownRoot);

    NSMutableOrderedSet<NSString *> *onStack = [NSMutableOrderedSet orderedSet];
    NSMutableSet<NSString *> *onStackRawNames = [NSMutableSet set];
    BOOL oursFound = NO;

    for (NSArray *frames in @[excFrames ?: @[], faultFrames ?: @[]]) {
        if (!frames.count) continue;
        NSSet<NSString *> *cycle = MSBDBlameRecursion(frames);
        BOOL nonAppleInCycle = NO;
        if (cycle) {
            for (NSDictionary *f in frames) {
                if (![f isKindOfClass:[NSDictionary class]] || ![cycle containsObject:MSBDBlameFrameKey(f) ?: @""]) continue;
                NSUInteger idx = [f[@"imageIndex"] isKindOfClass:[NSNumber class]] ? [f[@"imageIndex"] unsignedIntegerValue] : NSNotFound;
                if (idx >= imageCount) continue;
                NSString *p = nil, *n = MSBDBlameImageAt(images, extra, idx, &p);
                MSBDImgKind ck = MSBDBlameImageKind(p, n);   // (the app's own code recursing is not a tweak's cycle: it must not hide tweaks below it)
                if (ck != kMSBDImgApple && !MSBDBlameIsInfra(p, n) && (ck != kMSBDImgOther || MSBDCrashImageIsTweak(p, ownRoot, procInJailbreak))) { nonAppleInCycle = YES; break; }
            }
            if (!nonAppleInCycle) cycle = nil;
        }
        for (NSUInteger k = MSBDBlameFirstFrame(frames); k < frames.count; k++) {
            NSDictionary *f = frames[k];
            if (![f isKindOfClass:[NSDictionary class]] || ![f[@"imageIndex"] isKindOfClass:[NSNumber class]]) continue;
            if (cycle && ![cycle containsObject:MSBDBlameFrameKey(f) ?: @""]) continue;
            NSUInteger idx = [f[@"imageIndex"] unsignedIntegerValue];
            if (idx >= imageCount) continue;
            NSString *path = nil, *name = MSBDBlameImageAt(images, extra, idx, &path);
            MSBDImgKind kind = MSBDBlameImageKind(path, name);
            if (kind == kMSBDImgOurs) {
                oursFound = YES;
                BOOL pass = MSBDBlameTransparent(crashMapText, idx < images.count ? images[idx] : nil, name ?: path.lastPathComponent, f);
                NSString *label = [NSString stringWithFormat:@"MacStatusBar&Dock (%@%@%@)",
                                   name ?: @"MacStatusBar",
                                   pass ? @", pass-through hook" : @"",
                                   cycle ? @", recursion cycle" : @""];
                [onStack addObject:label];
                if (name.length) [onStackRawNames addObject:name];
            } else if (kind == kMSBDImgOther && !MSBDBlameIsInfra(path, name) && MSBDCrashImageIsTweak(path, ownRoot, procInJailbreak)) {
                NSString *clean = [(name.length ? name : path.lastPathComponent) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                if (!clean.length) continue;
                if (MSBDBlameIsEngine(clean)) {
                    [onStack addObject:[NSString stringWithFormat:@"%@ (window engine)", clean]];
                } else {
                    [onStack addObject:cycle ? [NSString stringWithFormat:@"%@ (recursion cycle)", clean] : clean];
                }
                [onStackRawNames addObject:clean];
            }
        }
    }

    // Check crash text / exception reason for our class or domain names even on Apple-only stacks (coexistence-is-ours).
    NSMutableArray<NSString *> *texts = [NSMutableArray array];
    for (NSString *key in @[@"exception", @"asi", @"termination", @"exceptionReason"]) MSBDBlameCollectText(body[key], texts, 0);
    if (deathRecordReason.length) [texts addObject:deathRecordReason];
    if (sum.plainCause.length) [texts addObject:sum.plainCause];
    for (NSString *txt in texts) {
        NSString *word = MSBDBlameOurWordIn(txt);
        if (word.length) {
            oursFound = YES;
            BOOL alreadyNamedOurs = NO;
            for (NSString *s in onStack) if ([s hasPrefix:@"MacStatusBar&Dock"]) { alreadyNamedOurs = YES; break; }
            if (!alreadyNamedOurs) {
                [onStack addObject:[NSString stringWithFormat:@"MacStatusBar&Dock (referenced: %@)", word]];
            }
            break;
        }
    }

    // Other tweaks loaded in process but NOT on crashing stacks (MSBDBlameOthersInReport's names, by the same rule as the stack: not the app's own).
    NSMutableOrderedSet<NSString *> *loadedOnly = [NSMutableOrderedSet orderedSet];
    for (NSUInteger i = 0; i < imageCount && i < 4096; i++) {
        NSString *p = nil, *n = MSBDBlameImageAt(images, extra, i, &p);
        NSString *other = MSBDBlameOtherTweakName(p, n);
        if (other && MSBDCrashImageIsTweak(p, ownRoot, procInJailbreak) && ![onStackRawNames containsObject:other]) [loadedOnly addObject:other];
    }
    NSArray *stackshotOthers = [body[@"msbdStackshotOthers"] isKindOfClass:[NSArray class]] ? body[@"msbdStackshotOthers"] : nil;
    for (id other in stackshotOthers) {
        if ([other isKindOfClass:[NSString class]] && ![onStackRawNames containsObject:other]) [loadedOnly addObject:other];
    }
    for (NSUInteger i = 0; i < imageCount; i++) {
        NSString *p = nil, *n = MSBDBlameImageAt(images, extra, i, &p);
        if (MSBDBlameImageKind(p, n) == kMSBDImgOurs && !oursFound) {
            [loadedOnly addObject:[NSString stringWithFormat:@"MacStatusBar&Dock (%@)", n ?: @"loaded"]];
        }
    }

    sum.oursInvolved = oursFound;
    sum.tweaksOnStack = onStack.array;
    sum.tweaksLoaded = loadedOnly.array;
    return sum;
}

static inline void MSBDCrashReporterApplyDisplayName(MSBDCrashSummary *sum, NSString *displayName) {
    if (!sum || ![displayName isKindOfClass:[NSString class]]) return;
    NSString *trimmed = [displayName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmed.length) return;
    sum.appName = trimmed;
    if (!sum.isLaunchRefusal && !sum.isForegroundJetsam) {
        sum.headline = [NSString stringWithFormat:@"%@ quit unexpectedly.", trimmed];
    }
}

static inline MSBDCrashSummary *MSBDCrashReporterSummarizeData(NSData *ipsData, NSString *crashMapText, NSString *deathRecordReason) {
    NSDictionary *body = MSBDBlameBodyFromData(ipsData);
    return MSBDCrashReporterSummarizeBody(body, crashMapText, deathRecordReason);
}

static inline BOOL MSBDCrashSummaryAllowedForUserPopup(MSBDCrashSummary *sum, NSDictionary *body,
                                                       BOOL includeDaemons,
                                                       NSSet<NSString *> *knownUserBundles,
                                                       NSSet<NSString *> *knownUserNames) {
    if (!sum || [sum.procName isEqualToString:@"JetsamEvent"]) return NO;
    if (includeDaemons) return YES;
    if ([sum.procName isEqualToString:@"SpringBoard"] || [sum.procName isEqualToString:@"backboardd"] ||
        [sum.bundleID isEqualToString:@"com.apple.springboard"]) {
        return YES;
    }
    if (MSBDCrashIsKnownBackgroundDaemon(sum.procName)) return NO;
    NSString *procPath = ([body isKindOfClass:[NSDictionary class]] && [body[@"procPath"] isKindOfClass:[NSString class]]) ? body[@"procPath"] : @"";
    if ([procPath containsString:@".appex/"] || [procPath containsString:@".xpc/"] ||
        [procPath hasPrefix:@"/usr/libexec/"] || [procPath hasPrefix:@"/System/Library/PrivateFrameworks/"]) {
        return NO;
    }
    if (knownUserBundles.count > 0 || knownUserNames.count > 0) {
        if (sum.bundleID.length > 0) return [knownUserBundles containsObject:sum.bundleID];
        return [knownUserNames containsObject:sum.procName];
    }
    return YES;
}

// ---- 3. Provisioning Profile Expiry Helper & 900 ms Exit / .ips Join ----
static inline NSDate *MSBDProvisionExpirationDate(NSData *mobileprovisionData) {
    if (!mobileprovisionData.length || mobileprovisionData.length > (4u << 20)) return nil;
    const char *bytes = (const char *)mobileprovisionData.bytes;
    size_t len = mobileprovisionData.length;
    const char *xmlStart = NULL;
    for (size_t i = 0; i + 6 <= len; i++) {
        if (bytes[i] == '<' && memcmp(bytes + i, "<?xml ", 6) == 0) { xmlStart = bytes + i; break; }
    }
    if (!xmlStart) return nil;
    size_t rem = len - (size_t)(xmlStart - bytes);
    const char *xmlEnd = NULL;
    for (size_t i = 0; i + 8 <= rem; i++) {
        if (xmlStart[i] == '<' && memcmp(xmlStart + i, "</plist>", 8) == 0) { xmlEnd = xmlStart + i + 8; break; }
    }
    if (!xmlEnd) return nil;
    NSData *plistData = [NSData dataWithBytesNoCopy:(void *)xmlStart length:(size_t)(xmlEnd - xmlStart) freeWhenDone:NO];
    NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:plistData options:NSPropertyListImmutable format:NULL error:nil];
    if (![plist isKindOfClass:[NSDictionary class]]) return nil;
    NSDate *exp = plist[@"ExpirationDate"];
    return [exp isKindOfClass:[NSDate class]] ? exp : nil;
}

// XNU OS_REASON_* domains: 1=JETSAM, 2=SIGNAL, 3=CODESIGNING, 6=DYLD, 10=SPRINGBOARD
enum {
    kMSBDRBSDomainJetsam      = 1,
    kMSBDRBSDomainSignal      = 2,
    kMSBDRBSDomainCodesigning = 3,
    kMSBDRBSDomainDyld        = 6,
    kMSBDRBSDomainSpringBoard = 10
};

@interface MSBDPendingExit : NSObject
@property (nonatomic) int pid;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic) double processAge;
@property (nonatomic) double exitTime;
@property (nonatomic) unsigned domain;
@property (nonatomic) unsigned long long code;
@property (nonatomic) BOOL wasForeground;
@property (nonatomic) BOOL hasExpiredProvision;
@property (nonatomic, copy) NSString *expiredDateString;
@property (nonatomic) BOOL isAdHocOrCoreTrust;
@end

@interface MSBDCrashJoinTracker : NSObject
- (void)noteUserInitiatedQuitForBundle:(NSString *)bundleID pid:(int)pid at:(double)now;
- (BOOL)wasUserInitiatedQuitForBundle:(NSString *)bundleID pid:(int)pid at:(double)now;
- (void)noteProcessExit:(MSBDPendingExit *)exitEvent;
// Merges matching pending exit into ipsSummary if one arrived within 900 ms / 3 s, removing the pending exit so only 1 alert fires.
- (BOOL)consumeMatchingExitForIPS:(MSBDCrashSummary *)ipsSummary at:(double)now;
// Emits synthetic launch-refusal / silent-kill summaries for pending exits older than 0.90 s that received no .ips.
- (NSArray<MSBDCrashSummary *> *)flushMaturedSilentExitsAt:(double)now;
@end

#ifndef MSBD_CRASH_RULE_NO_IMPL
@implementation MSBDPendingExit
@end

@implementation MSBDCrashJoinTracker {
    NSMutableArray<NSDictionary *> *_userQuits;
    NSMutableArray<MSBDPendingExit *> *_pending;
}

- (instancetype)init {
    if ((self = [super init])) {
        _userQuits = [NSMutableArray array];
        _pending = [NSMutableArray array];
    }
    return self;
}

- (void)pruneUserQuitsAt:(double)now {
    NSMutableIndexSet *drop = [NSMutableIndexSet indexSet];
    [_userQuits enumerateObjectsUsingBlock:^(NSDictionary *d, NSUInteger idx, BOOL *stop) {
        if (now - [d[@"at"] doubleValue] > 5.0) [drop addIndex:idx];
    }];
    if (drop.count) [_userQuits removeObjectsAtIndexes:drop];
}

- (void)noteUserInitiatedQuitForBundle:(NSString *)bundleID pid:(int)pid at:(double)now {
    [self pruneUserQuitsAt:now];
    if (!bundleID.length && pid <= 0) return;
    [_userQuits addObject:@{
        @"bundleID": bundleID ?: @"",
        @"pid": @(pid),
        @"at": @(now)
    }];
    if (_userQuits.count > 16) [_userQuits removeObjectAtIndex:0];
}

- (BOOL)wasUserInitiatedQuitForBundle:(NSString *)bundleID pid:(int)pid at:(double)now {
    [self pruneUserQuitsAt:now];
    for (NSDictionary *d in _userQuits) {
        int qpid = [d[@"pid"] intValue];
        NSString *qbid = d[@"bundleID"];
        if (pid > 0 && qpid == pid) return YES;
        if (bundleID.length && [qbid isEqualToString:bundleID]) return YES;
    }
    return NO;
}

- (void)noteProcessExit:(MSBDPendingExit *)e {
    if (!e) return;
    if ([self wasUserInitiatedQuitForBundle:e.bundleID pid:e.pid at:e.exitTime]) return;
    // Ignore normal voluntary exit(0) and user-quit 0xdeadfa11.
    if (e.domain == 0 && e.code == 0) return;
    if (e.domain == kMSBDRBSDomainSpringBoard && e.code == 0xdeadfa11ULL) return;
    // Ignore background exits when process ran > 5.0 s (e.g. background Jetsam or suspend-exit).
    if (!e.wasForeground && e.processAge > 5.0) return;
    [_pending addObject:e];
}

- (BOOL)consumeMatchingExitForIPS:(MSBDCrashSummary *)ips at:(double)now {
    if (!ips) return NO;
    for (NSUInteger i = 0; i < _pending.count; i++) {
        MSBDPendingExit *e = _pending[i];
        BOOL pidMatch = (ips.pid > 0 && e.pid == ips.pid);
        BOOL bidMatch = (ips.bundleID.length > 0 && [e.bundleID isEqualToString:ips.bundleID] && fabs(now - e.exitTime) <= 3.0);
        if (pidMatch || bidMatch) {
            if (!ips.bundleID.length && e.bundleID.length) {
                ips.bundleID = e.bundleID;
                ips.canReopen = ![e.bundleID isEqualToString:@"com.apple.springboard"];
            }
            if (e.appName.length && ![e.appName isEqualToString:e.bundleID]) {
                MSBDCrashReporterApplyDisplayName(ips, e.appName);
            }
            [_pending removeObjectAtIndex:i];
            return YES;
        }
    }
    return NO;
}

- (NSArray<MSBDCrashSummary *> *)flushMaturedSilentExitsAt:(double)now {
    NSMutableArray<MSBDCrashSummary *> *out = [NSMutableArray array];
    NSMutableIndexSet *consumed = [NSMutableIndexSet indexSet];
    for (NSUInteger i = 0; i < _pending.count; i++) {
        MSBDPendingExit *e = _pending[i];
        if (now - e.exitTime < 0.90) continue;
        [consumed addIndex:i];
        NSString *name = e.appName.length ? e.appName : (e.bundleID.length ? e.bundleID : @"App");
        MSBDCrashSummary *s = nil;

        if (e.domain == kMSBDRBSDomainCodesigning || (e.domain == kMSBDRBSDomainSignal && e.code == SIGKILL && e.processAge < 1.0 && (e.hasExpiredProvision || e.isAdHocOrCoreTrust))) {
            s = [MSBDCrashSummary new];
            s.procName = name; s.bundleID = e.bundleID ?: @""; s.pid = e.pid;
            s.isLaunchRefusal = YES; s.canReopen = NO;
            s.headline = [NSString stringWithFormat:@"%@ could not be opened.", name];
            if (e.hasExpiredProvision) {
                s.plainCause = e.expiredDateString.length
                    ? [NSString stringWithFormat:@"The sideload provisioning profile for %@ expired on %@.", name, e.expiredDateString]
                    : [NSString stringWithFormat:@"The sideload provisioning profile for %@ has expired.", name];
            } else {
                s.plainCause = [NSString stringWithFormat:@"iPadOS blocked %@ at startup (AMFI / CoreTrust policy rejection). On iPadOS 16.7+, TrollStore apps need their CDHashes in the trust cache after each reboot.", name];
            }
        } else if (e.domain == kMSBDRBSDomainDyld) {
            s = [MSBDCrashSummary new];
            s.procName = name; s.bundleID = e.bundleID ?: @""; s.pid = e.pid;
            s.isLaunchRefusal = YES; s.canReopen = NO;
            s.headline = [NSString stringWithFormat:@"%@ could not be opened.", name];
            s.plainCause = [NSString stringWithFormat:@"%@ quit during startup because a required framework or symbol was missing (dyld code %llu).", name, e.code];
            s.byDyld = YES;
        } else if (e.domain == kMSBDRBSDomainJetsam && e.wasForeground && e.code != 9) {
            s = [MSBDCrashSummary new];
            s.procName = name; s.bundleID = e.bundleID ?: @""; s.pid = e.pid;
            s.isForegroundJetsam = YES; s.canReopen = e.bundleID.length > 0;
            s.headline = [NSString stringWithFormat:@"%@ closed for low memory.", name];
            s.plainCause = [NSString stringWithFormat:@"iPadOS closed %@ because free memory ran out.", name];
        } else if (e.domain == kMSBDRBSDomainSpringBoard && e.code == 0x8badf00dULL && e.wasForeground) {
            s = [MSBDCrashSummary new];
            s.procName = name; s.bundleID = e.bundleID ?: @""; s.pid = e.pid;
            s.isWatchdog = YES; s.canReopen = e.bundleID.length > 0;
            s.headline = [NSString stringWithFormat:@"%@ quit unexpectedly.", name];
            s.plainCause = [NSString stringWithFormat:@"%@ took too long to respond and was closed by iPadOS.", name];
        }
        if (s) {
            s.tweaksOnStack = @[];
            s.tweaksLoaded = @[];
            [out addObject:s];
        }
    }
    if (consumed.count) [_pending removeObjectsAtIndexes:consumed];
    return out;
}
@end
#endif

// ---- 4. Rate Limiter & Crash-Loop Breaker ----
typedef enum {
    MSBDRateShowNew        = 1,
    MSBDRateCoalesceUpdate = 2,
    MSBDRateStormSummary   = 3,
    MSBDRateSuppressed     = 4
} MSBDRateDecision;

@interface MSBDCrashRateLimiter : NSObject
- (MSBDRateDecision)evaluateBundle:(NSString *)bundleKey at:(double)now outCount:(int *)outCount outDefaultIgnore:(BOOL *)outDefaultIgnore;
@end

#ifndef MSBD_CRASH_RULE_NO_IMPL
@implementation MSBDCrashRateLimiter {
    NSMutableDictionary<NSString *, NSMutableDictionary *> *_perApp;
    NSMutableArray<NSNumber *> *_globalPopupTimes;
    double _stormPausedUntil;
}

- (instancetype)init {
    if ((self = [super init])) {
        _perApp = [NSMutableDictionary dictionary];
        _globalPopupTimes = [NSMutableArray array];
        _stormPausedUntil = -1e9;
    }
    return self;
}

- (MSBDRateDecision)evaluateBundle:(NSString *)bundleKey at:(double)now outCount:(int *)outCount outDefaultIgnore:(BOOL *)outDefaultIgnore {
    NSString *key = bundleKey.length ? bundleKey : @"_unknown_";
    NSMutableDictionary *rec = _perApp[key];
    if (rec && (now - [rec[@"firstAt"] doubleValue]) <= 60.0) {
        int count = [rec[@"count"] intValue] + 1;
        rec[@"count"] = @(count);
        rec[@"lastAt"] = @(now);
        if (outCount) *outCount = count;
        if (outDefaultIgnore) *outDefaultIgnore = (count >= 3);
        return MSBDRateCoalesceUpdate;
    }

    // Prune global popups older than 120 s.
    NSMutableIndexSet *drop = [NSMutableIndexSet indexSet];
    [_globalPopupTimes enumerateObjectsUsingBlock:^(NSNumber *ts, NSUInteger idx, BOOL *stop) {
        if (now - ts.doubleValue > 120.0) [drop addIndex:idx];
    }];
    if (drop.count) [_globalPopupTimes removeObjectsAtIndexes:drop];

    if (now < _stormPausedUntil) {
        if (outCount) *outCount = 1;
        if (outDefaultIgnore) *outDefaultIgnore = YES;
        return MSBDRateSuppressed;
    }
    if (_globalPopupTimes.count >= 3) {
        _stormPausedUntil = now + 120.0;
        if (outCount) *outCount = (int)_globalPopupTimes.count + 1;
        if (outDefaultIgnore) *outDefaultIgnore = YES;
        return MSBDRateStormSummary;
    }

    _perApp[key] = [@{ @"firstAt": @(now), @"lastAt": @(now), @"count": @1 } mutableCopy];
    [_globalPopupTimes addObject:@(now)];
    if (outCount) *outCount = 1;
    if (outDefaultIgnore) *outDefaultIgnore = NO;
    return MSBDRateShowNew;
}
@end
#endif

// ---- 5. 3-Tier Lazy On-Device Symbolicator ----

// Tier 1: Shared-cache / in-process dladdr with PAC bit stripping.
static inline NSString *MSBDSpinSymResolveAddress(uint64_t rawTargetVA, uint64_t rangeMinVA, uint64_t rangeMaxVA) {
    uint64_t cleanVA = MSBDStripPAC64(rawTargetVA);
    if (rangeMaxVA > rangeMinVA && (cleanVA < rangeMinVA || cleanVA >= rangeMaxVA)) return nil;
    Dl_info di;
    memset(&di, 0, sizeof(di));
    if (!dladdr((const void *)(uintptr_t)cleanVA, &di) || !di.dli_sname || !di.dli_saddr) return nil;
    if (strcmp(di.dli_sname, "<redacted>") == 0) return nil;
    uint64_t symStart = MSBDStripPAC64((uint64_t)(uintptr_t)di.dli_saddr);
    if (cleanVA < symStart) return nil;
    uint64_t off = cleanVA - symStart;
    if (off > 65536ULL) {
        return [NSString stringWithFormat:@"%s + %llu (nearest export)", di.dli_sname, off];
    }
    return [NSString stringWithFormat:@"%s + %llu", di.dli_sname, off];
}

// Tier 2: Safe runtime Objective-C IMP table lookup for non-shared-cache images (recovers strip -x local Objective-C methods
// without raw classlist section pointer dereferencing on arm64e PAC or dyld shared-cache / unrealized Swift classes).
static inline BOOL MSBDPathIsInDyldSharedCache(const char *path) {
    if (!path || !path[0]) return NO;
    if (&_dyld_shared_cache_contains_path != NULL && _dyld_shared_cache_contains_path(path)) return YES;
    if (strncmp(path, "/System/Library/", 16) == 0) return YES;
    if (strncmp(path, "/usr/lib/", 9) == 0 && strstr(path, "Tweak") == NULL && strstr(path, "/jb/") == NULL) return YES;
    return NO;
}

static inline NSArray<NSDictionary *> *MSBDBuildObjCImpTableForHeader(const struct mach_header_64 *hdr) {
    if (!hdr || hdr->magic != MH_MAGIC_64) return @[];
    Dl_info di;
    memset(&di, 0, sizeof(di));
    if (!dladdr((const void *)hdr, &di) || !di.dli_fname || MSBDPathIsInDyldSharedCache(di.dli_fname)) return @[];

    unsigned int clsCount = 0;
    const char **clsNames = objc_copyClassNamesForImage(di.dli_fname, &clsCount);
    if (!clsNames || clsCount == 0) {
        if (clsNames) free(clsNames);
        return @[];
    }
    unsigned int limit = clsCount < 1024u ? clsCount : 1024u;
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
    for (unsigned int i = 0; i < limit; i++) {
        const char *clsName = clsNames[i];
        if (!clsName || !clsName[0]) continue;
        Class cls = objc_lookUpClass(clsName);
        if (!cls) continue;
        Class pair[2] = { cls, object_getClass((id)cls) };
        const char prefix[2] = { '-', '+' };
        for (int mKind = 0; mKind < 2; mKind++) {
            if (!pair[mKind]) continue;
            unsigned int mc = 0;
            Method *methods = class_copyMethodList(pair[mKind], &mc);
            if (!methods) continue;
            for (unsigned int m = 0; m < mc; m++) {
                IMP imp = method_getImplementation(methods[m]);
                SEL sel = method_getName(methods[m]);
                if (!imp || !sel) continue;
                uint64_t impVA = MSBDStripPAC64((uint64_t)(uintptr_t)imp);
                [entries addObject:@{
                    @"start": @(impVA),
                    @"name": [NSString stringWithFormat:@"%c[%s %s]", prefix[mKind], clsName, sel_getName(sel)]
                }];
            }
            free(methods);
        }
    }
    free(clsNames);
    return entries;
}

static inline NSString *MSBDObjCResolveInTable(NSArray<NSDictionary *> *table, uint64_t rawTargetVA) {
    if (!table.count) return nil;
    uint64_t targetVA = MSBDStripPAC64(rawTargetVA);
    uint64_t bestStart = 0;
    NSString *bestBase = nil;
    for (NSDictionary *e in table) {
        uint64_t impVA = [e[@"start"] unsignedLongLongValue];
        if (targetVA >= impVA && (targetVA - impVA) < 4096ULL && impVA >= bestStart) {
            bestStart = impVA;
            bestBase = e[@"name"];
        }
    }
    return bestBase ? [NSString stringWithFormat:@"%@ + %llu", bestBase, targetVA - bestStart] : nil;
}

static inline NSString *MSBDObjCResolveInHeader(const struct mach_header_64 *hdr, uint64_t rawTargetVA) {
    return MSBDObjCResolveInTable(MSBDBuildObjCImpTableForHeader(hdr), rawTargetVA);
}

// Tier 3: Bounded pread LC_SYMTAB reader on disk (NEVER dlopen!).
// Validates every fat/Mach-O/symtab/strtab offset against slice bounds and caps reads at <= 2 MB.
// MSBDLoadMachOSymTable loads a file's symbol table once so multi-frame backtraces do at most 1 file open per image.
static inline id MSBDLoadMachOSymTable(NSString *path, NSString *wantUUIDLower) {
    if (!path.length) return nil;
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return nil;

    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size < (off_t)sizeof(struct mach_header_64) || st.st_size > (64LL << 20)) {
        close(fd);
        return nil;
    }
    uint64_t fileSize = (uint64_t)st.st_size;

    uint8_t headBuf[4096];
    ssize_t headRead = pread(fd, headBuf, sizeof(headBuf), 0);
    if (headRead < (ssize_t)sizeof(struct mach_header_64)) {
        close(fd);
        return nil;
    }

    uint64_t sliceOffsets[8];
    uint64_t sliceSizes[8];
    size_t sliceCount = 0;
    uint32_t magic = *(const uint32_t *)headBuf;

    if (magic == FAT_CIGAM || magic == FAT_MAGIC) {
        if ((size_t)headRead < sizeof(struct fat_header)) { close(fd); return nil; }
        const struct fat_header *fh = (const struct fat_header *)headBuf;
        uint32_t nfat = (magic == FAT_CIGAM) ? OSSwapBigToHostInt32(fh->nfat_arch) : fh->nfat_arch;
        if (nfat == 0 || nfat > 8 || sizeof(struct fat_header) + (size_t)nfat * sizeof(struct fat_arch) > (size_t)headRead) {
            close(fd);
            return nil;
        }
        const struct fat_arch *archs = (const struct fat_arch *)(headBuf + sizeof(struct fat_header));
        for (uint32_t i = 0; i < nfat; i++) {
            uint64_t off = (magic == FAT_CIGAM) ? OSSwapBigToHostInt32(archs[i].offset) : archs[i].offset;
            uint64_t sz  = (magic == FAT_CIGAM) ? OSSwapBigToHostInt32(archs[i].size)   : archs[i].size;
            if (off < fileSize && sz >= sizeof(struct mach_header_64) && off + sz <= fileSize) {
                sliceOffsets[sliceCount] = off;
                sliceSizes[sliceCount] = sz;
                sliceCount++;
            }
        }
    } else if (magic == MH_MAGIC_64) {
        sliceOffsets[0] = 0;
        sliceSizes[0] = fileSize;
        sliceCount = 1;
    }

    NSDictionary *loadedTable = nil;
    const uint64_t kMaxReadCap = 2ULL << 20; // 2 MB cap per slice symbol table

    for (size_t s = 0; s < sliceCount && !loadedTable; s++) {
        uint64_t sOff = sliceOffsets[s], sSize = sliceSizes[s];
        struct mach_header_64 mh;
        if (pread(fd, &mh, sizeof(mh), (off_t)sOff) != (ssize_t)sizeof(mh) || mh.magic != MH_MAGIC_64) continue;
        if (mh.sizeofcmds > (1u << 20) || sizeof(mh) + (uint64_t)mh.sizeofcmds > sSize) continue;

        uint8_t *cmds = (uint8_t *)malloc(mh.sizeofcmds);
        if (!cmds) continue;
        if (pread(fd, cmds, mh.sizeofcmds, (off_t)(sOff + sizeof(mh))) != (ssize_t)mh.sizeofcmds) {
            free(cmds);
            continue;
        }

        BOOL uuidMatched = !wantUUIDLower.length;
        uint64_t textVMAddr = 0;
        BOOL haveText = NO;
        struct symtab_command symCmd = {0};
        BOOL haveSym = NO;

        uint64_t p = 0;
        for (uint32_t c = 0; c < mh.ncmds && p + sizeof(struct load_command) <= mh.sizeofcmds; c++) {
            const struct load_command *lc = (const struct load_command *)(cmds + p);
            if (lc->cmdsize < sizeof(struct load_command) || p + lc->cmdsize > mh.sizeofcmds) break;
            if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command)) {
                const struct uuid_command *uc = (const struct uuid_command *)lc;
                NSString *u = [[[NSUUID alloc] initWithUUIDBytes:uc->uuid].UUIDString lowercaseString];
                if (wantUUIDLower.length && [u isEqualToString:wantUUIDLower]) uuidMatched = YES;
            } else if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
                const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
                if (strncmp(seg->segname, "__TEXT", 16) == 0) {
                    textVMAddr = seg->vmaddr;
                    haveText = YES;
                }
            } else if (lc->cmd == LC_SYMTAB && lc->cmdsize >= sizeof(struct symtab_command)) {
                symCmd = *(const struct symtab_command *)lc;
                haveSym = YES;
            }
            p += lc->cmdsize;
        }
        free(cmds);

        if (!uuidMatched || !haveText || !haveSym || symCmd.nsyms == 0 || symCmd.strsize == 0) continue;

        uint64_t symBytes = (uint64_t)symCmd.nsyms * sizeof(struct nlist_64);
        uint64_t strBytes = (uint64_t)symCmd.strsize;
        if (symBytes > kMaxReadCap || strBytes > kMaxReadCap || symBytes + strBytes > kMaxReadCap) continue;
        if ((uint64_t)symCmd.symoff > sSize || symBytes > sSize - (uint64_t)symCmd.symoff) continue;
        if ((uint64_t)symCmd.stroff > sSize || strBytes > sSize - (uint64_t)symCmd.stroff) continue;

        struct nlist_64 *syms = (struct nlist_64 *)malloc((size_t)symBytes);
        char *strs = (char *)malloc((size_t)strBytes + 1);
        if (!syms || !strs) { free(syms); free(strs); continue; }

        if (pread(fd, syms, (size_t)symBytes, (off_t)(sOff + symCmd.symoff)) == (ssize_t)symBytes &&
            pread(fd, strs, (size_t)strBytes, (off_t)(sOff + symCmd.stroff)) == (ssize_t)strBytes) {
            strs[strBytes] = '\0';
            NSMutableArray<NSDictionary *> *list = [NSMutableArray array];
            for (uint32_t i = 0; i < symCmd.nsyms; i++) {
                if ((syms[i].n_type & N_STAB) != 0) continue;
                if ((syms[i].n_type & N_TYPE) != N_SECT) continue;
                uint32_t strx = syms[i].n_un.n_strx;
                if (strx == 0 || strx >= symCmd.strsize) continue;
                const char *nm = strs + strx;
                if (nm[0] == '\0' || strcmp(nm, "<redacted>") == 0) continue;
                if (nm[0] == '_') nm++;
                NSString *symStr = [NSString stringWithUTF8String:nm];
                if (symStr.length) {
                    [list addObject:@{ @"vm": @(syms[i].n_value), @"name": symStr }];
                }
            }
            if (list.count > 0) {
                loadedTable = @{ @"textVM": @(textVMAddr), @"syms": list };
            }
        }
        free(syms);
        free(strs);
    }

    close(fd);
    return loadedTable;
}

static inline NSString *MSBDMachOSymTableResolve(id tableObj, uint64_t imageOffset) {
    if ([tableObj isKindOfClass:[NSString class]]) return (NSString *)tableObj;
    if (![tableObj isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *table = (NSDictionary *)tableObj;
    uint64_t textVMAddr = [table[@"textVM"] unsignedLongLongValue];
    NSArray<NSDictionary *> *syms = table[@"syms"];
    if (!syms.count) return nil;
    uint64_t targetVM = textVMAddr + imageOffset;
    uint64_t bestSymVM = 0;
    NSString *bestSymName = nil;
    for (NSDictionary *entry in syms) {
        uint64_t val = [entry[@"vm"] unsignedLongLongValue];
        if (val <= targetVM && (targetVM - val) < 65536ULL && val >= bestSymVM) {
            bestSymVM = val;
            bestSymName = entry[@"name"];
        }
    }
    return bestSymName ? [NSString stringWithFormat:@"%@ + %llu", bestSymName, targetVM - bestSymVM] : nil;
}

static inline NSString *MSBDMachOPreadResolve(NSString *path, NSString *wantUUIDLower, uint64_t imageOffset) {
    return MSBDMachOSymTableResolve(MSBDLoadMachOSymTable(path, wantUUIDLower), imageOffset);
}

// ---- 6. Privacy Sanitizer ----
static inline NSString *MSBDCrashRepSanitize(NSString *raw) {
    if (!raw.length) return @"";
    // Strip quoted view / Sticky Notes user text per line via CauseHide.h without truncating subsequent lines of a full report.
    NSArray<NSString *> *lines = [raw componentsSeparatedByString:@"\n"];
    NSMutableArray<NSString *> *cleanLines = [NSMutableArray arrayWithCapacity:lines.count];
    for (NSString *ln in lines) {
        [cleanLines addObject:MSBDCauseHideText(ln) ?: @""];
    }
    NSString *s = [cleanLines componentsJoinedByString:@"\n"];

    static NSArray<NSArray<NSString *> *> *rules;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        rules = @[
            // App, Bundle, AppGroup, PluginKitPlugin, and SystemGroup Container UUIDs
            @[@"(/[Cc]ontainers/(?:Data|Bundle|Shared)/(?:Application|AppGroup|PluginKitPlugin|SystemGroup|InternalDaemon)/)[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}", @"$1<AppUUID>"],
            // macOS / host /Users/<username>/ paths
            @[@"/Users/[A-Za-z0-9._-]+/", @"/Users/<redacted>/"],
            // Wi-Fi / Bluetooth MAC addresses
            @[@"\\b(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\\b", @"<MAC>"],
            // Explicit UDID / Serial JSON or key-value fields
            @[@"(\"(?:udid|UniqueDeviceID|serialNumber|SerialNumber)\"\\s*:\\s*\")[^\"]+(\")", @"$1<redacted>$2"],
            // Classic 40-hex or modern 8-16 hex UDIDs
            @[@"\\b0000[0-9A-Fa-f]{4}-[0-9A-Fa-f]{16}\\b", @"<UDID>"],
            @[@"\\b[0-9A-Fa-f]{40}\\b", @"<UDID>"]
        ];
    });

    for (NSArray<NSString *> *pair in rules) {
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pair[0] options:0 error:nil];
        if (re) s = [re stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:pair[1]];
    }
    return s;
}

#endif
