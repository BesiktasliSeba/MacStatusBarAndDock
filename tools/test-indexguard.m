// test-indexguard.m -- built by test-indexguard.sh with the loop guard of Settings' list of tweak settings as it is in macsettings/TweakSearch.x (cut
// out: the mark, the start's look, the switches, the first build) and common/IndexGuard.h. Preferences and notifications in memory; the clock is the
// test's own; crash reports are empty files in a folder of the test's, put there when they are due. One Start() is one start of Settings.
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <notify.h>
#import <stdatomic.h>
#import <sys/stat.h>
#import <unistd.h>

static double gNow = 1790000000.0;
static char gReports[1024];
static NSMutableDictionary<NSString *, NSMutableDictionary *> *gPrefs;
static NSMutableArray<NSString *> *gPosted, *gLog;
static CFPropertyListRef TCopyValue(CFStringRef key, CFStringRef app, CFStringRef user, CFStringRef host) {
    id v = gPrefs[(__bridge NSString *)app][(__bridge NSString *)key];
    return v ? CFBridgingRetain(v) : NULL;
}
static CFPropertyListRef TCopyAppValue(CFStringRef key, CFStringRef app) { return TCopyValue(key, app, NULL, NULL); }
static Boolean TSync(CFStringRef app, CFStringRef user, CFStringRef host) { return true; }
static dispatch_block_t gAtWrite, gAtSync;   // (what the main thread does at the very moment the mark is written: the mark is made on the work's own queue)
static void Once(dispatch_block_t __strong *b) { dispatch_block_t now = *b; *b = nil; if (now) now(); }
static Boolean TAppSync(CFStringRef app) { Once(&gAtSync); return true; }
static void TSetValue(CFStringRef key, CFPropertyListRef value, CFStringRef app, CFStringRef user, CFStringRef host) {
    NSString *d = (__bridge NSString *)app;
    if (!gPrefs[d]) gPrefs[d] = [NSMutableDictionary dictionary];
    gPrefs[d][(__bridge NSString *)key] = (__bridge id)value;
}
static void TSetAppValue(CFStringRef key, CFPropertyListRef value, CFStringRef app) {
    if (CFEqual(key, CFSTR("tweakIndexLeft"))) Once(&gAtWrite);
    TSetValue(key, value, app, NULL, NULL);
}
static uint32_t TNotifyPost(const char *name) { [gPosted addObject:@(name)]; return 0; }
static double gAfter; static dispatch_block_t gBlock;   // (the one thing a start puts off: its first build)
static void TAfter(double seconds, dispatch_block_t b) { gAfter = seconds; gBlock = [b copy]; }
#define CFPreferencesCopyValue TCopyValue
#define CFPreferencesCopyAppValue TCopyAppValue
#define CFPreferencesSynchronize TSync
#define CFPreferencesAppSynchronize TAppSync
#define CFPreferencesSetValue TSetValue
#define CFPreferencesSetAppValue TSetAppValue
#define notify_post TNotifyPost
#define dispatch_time(when, delta) ((double)(delta) / (double)NSEC_PER_SEC)
#define dispatch_after(when, queue, ...) TAfter((when), __VA_ARGS__)

#define kMTSSettingsDomain CFSTR("com.besiktasliseba.macsettings")
#define kMTSBarDomain CFSTR("com.besiktasliseba.macstatusbar")
#define MSBD_INDEX_DOMAIN     kMTSSettingsDomain
#define MSBD_INDEX_BAR_DOMAIN kMTSBarDomain
#define MSBD_INDEX_REPORTS    gReports
#define MSBD_INDEX_NOW()      (gNow)
#include "IndexGuard.h"

static NSString *S(CFStringRef d) { return (__bridge NSString *)d; }
static id Get(CFStringRef d, NSString *k) { return gPrefs[S(d)][k]; }
static void Put(CFStringRef d, NSString *k, id v) { TSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, d, NULL, NULL); }
static void MTSLog(NSString *line) { [gLog addObject:line]; }
static int MTIGuardKind(id mark) {   // (common/TweakIndex.h's, whose test is test-tweakindex)
    if (![mark isKindOfClass:[NSNumber class]]) return 0;
    if (CFGetTypeID((__bridge CFTypeRef)mark) == CFBooleanGetTypeID()) return [mark boolValue] ? 2 : 0;
    int kind = [mark intValue];
    return kind == 1 ? 1 : kind ? 2 : 0;
}
static BOOL MTSBool(CFStringRef key, CFStringRef domain, BOOL fallback) { id v = Get(domain, S(key)); return v ? [v boolValue] : fallback; }
static BOOL MTSSpotlightSwitch(void) { return MTSBool(CFSTR("spotlightTweakSettings"), kMTSBarDomain, NO); }
static NSString *MTSStoredString(CFStringRef key) { id v = Get(kMTSSettingsDomain, S(key)); return [v isKindOfClass:[NSString class]] ? v : nil; }
static _Atomic bool gMTSTweaksOn, gMTSOwnOn, gMTSSpotOn;
static BOOL gMTSResultsOK = YES;
static int gBuilt;   // (builds this start began)
static void MTSRebuild(NSString *why);
#include "idx-real.inc"
static void MTSRebuild(NSString *why) {   // (as the real one begins: tools/test-indexguard.sh checks its lines)
#ifndef IDX_OLD
    if (gMTSGuardWaits) return;
#endif
    BOOL others = atomic_load(&gMTSTweaksOn) || atomic_load(&gMTSSpotOn);
    if (!gMTSOwnOn && !others) return;
    gBuilt = others ? 2 : 1;
    MTSGuardMark(gBuilt);
}
#ifdef IDX_OLD   // (the guard up to 1.9.4: one look at the start, every end counts, nothing said)
static void MTSGuardLeft(BOOL left) {}
static BOOL MTSGuardLeftOwnOut(void) { return !gMTSOwnOn; }
static void MTSGuardOwnAgain(void) {}
static void MTSFirstBuild(void) { TAfter(1.5, ^{ MTSRebuild(@"Settings started"); }); }
#endif

// ---- one start of Settings -----------------------------------------------------------------------------------------------------------------------
static NSMutableArray<NSArray *> *gDue;   // (reports on their way: when, name)
static void Clock(double to) {
    for (NSArray *d in [gDue copy]) if ([d[0] doubleValue] <= to) { [[NSFileManager defaultManager] createFileAtPath:[@(gReports) stringByAppendingPathComponent:d[1]] contents:[NSData data] attributes:nil]; [gDue removeObject:d]; }
    gNow = to;
}
static NSString *Stamp(double at) {
    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; f.dateFormat = @"yyyy-MM-dd-HHmmss";
    return [f stringFromDate:[NSDate dateWithTimeIntervalSince1970:at]];
}
static void Report(double crash, double late, NSString *proc) { [gDue addObject:@[@(crash + late), [NSString stringWithFormat:@"%@-%@.ips", proc, Stamp(crash)]]]; Clock(gNow); }
static double gBegan;      // (when this start began)
static double gWaited;     // (how long it waited before its first build, 0: it never built)
static dispatch_block_t gBefore;   // (what happens between the start and its first build)
static void Start(void) {  // (up to its first build, which stays under way)
    gBegan = gNow; gBuilt = 0; gWaited = 0; gBlock = nil;
    [gPosted removeAllObjects]; [gLog removeAllObjects];
#ifndef IDX_OLD
    atomic_store(&gMTSGuardBusy, 0); gMTSGuardWaits = NO;
#endif
#ifdef IDX_AWAY
    atomic_store(&gMTSGuardAway, 0);
#endif
    MTSGuardAtStart();
    gMTSOwnOn = MTSOwnListedAtStart();
    MTSReadSwitches();
    MTSFirstBuild();
    if (gBlock) { double a = gAfter; dispatch_block_t b = gBlock; gBlock = nil; Once(&gBefore); Clock(gBegan + a); b(); if (gBuilt) gWaited = a; }
}
static void Done(void) { Clock(gNow + 0.4); MTSGuardMark(0); Clock(gNow + 60); }     // (the work done; the next start a minute later)
static void Quit(void) { Clock(gNow + 5); }                                          // (quit with Settings in front while the work runs)
static void Leave(void) { Clock(gNow + 3); MTSGuardLeft(YES); Clock(gNow + 600); }   // (to the Home Screen; iPadOS ends it there later)
static void Crash(double late) { Clock(gNow + 0.2); if (late >= 0) Report(gNow, late, @"Preferences"); Clock(gNow + 1); }   // (opened again 1 s later)
static BOOL TweaksOn(void) { return [Get(kMTSSettingsDomain, @"sidebarTweaks") boolValue]; }
static BOOL SpotOn(void) { return [Get(kMTSBarDomain, @"spotlightTweakSettings") boolValue]; }
static void Fresh(BOOL tweaks, BOOL spot) {
    gPrefs = [NSMutableDictionary dictionary]; gDue = [NSMutableArray array];
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:@(gReports) error:nil]) unlink([@(gReports) stringByAppendingPathComponent:f].fileSystemRepresentation);
    gNow += 100000;
    if (tweaks) Put(kMTSSettingsDomain, @"sidebarTweaks", @YES);
    if (spot) Put(kMTSBarDomain, @"spotlightTweakSettings", @YES);
}
static int Loop(double late, int most) {   // (a real crash loop: the start that finds the work switched off, 0: none of `most`)
    for (int k = 1; k <= most; k++) {
        Start();
        if (!TweaksOn() && !SpotOn()) return k;
        if (!gBuilt) return -k;   // (nothing built, nothing said)
        Crash(late);
    }
    return 0;
}
static int gFail;
#define CHECK(ok, ...) do { BOOL k_ = (ok); if (!k_) gFail++; printf("%s  %s\n", k_ ? "PASS" : "FAIL", [NSString stringWithFormat:@__VA_ARGS__].UTF8String); } while (0)

int main(int argc, char **argv) {
    @autoreleasepool {
        strlcpy(gReports, argv[1], sizeof(gReports));
        gPosted = [NSMutableArray array]; gLog = [NSMutableArray array];
        setenv("TZ", "UTC", 1); tzset(); [NSTimeZone setDefaultTimeZone:[NSTimeZone timeZoneWithName:@"UTC"]];

        printf("-- ends that are no crash\n");
        Fresh(YES, YES);
        for (int i = 0; i < 2; i++) { Start(); Quit(); }
        Start();
        CHECK(TweaksOn() && SpotOn(), "Settings quit twice while the list is handed to Spotlight: both switches stay on");
        CHECK(gBuilt == 2 && gWaited > 1.5, "... the third start waits for a report that could still come (%.1f s), then builds the list", gWaited);
        Done(); Start();
        CHECK(gBuilt == 2 && gWaited == 1.5 && !Get(kMTSSettingsDomain, @"tweakIndexRow")[@"ends"], "... done once: the next start builds it at once again, no end counted");
        Fresh(YES, YES);
        BOOL waited = NO;
        for (int i = 0; i < 9; i++) { Start(); waited |= gWaited != 1.5; Leave(); }
        Start();
        CHECK(TweaksOn() && SpotOn() && gBuilt == 2 && !waited, "left for the Home Screen nine times in a row, ended there: nothing switched off, no start waits");
        Fresh(YES, YES);
        waited = NO;
        for (int i = 0; i < 9; i++) { gBefore = ^{ MTSGuardLeft(YES); }; Start(); waited |= gWaited != 1.5; Clock(gNow + 600); }
        Start();
        CHECK(TweaksOn() && SpotOn() && gBuilt == 2 && !waited, "left for the Home Screen before the list is begun, nine times in a row, ended there: nothing switched off, no start waits");
        Fresh(YES, YES);
        for (int i = 0; i < 2; i++) { gBefore = ^{ MTSGuardLeft(YES); }; Start(); MTSGuardLeft(NO); Quit(); }
        Start();
        CHECK(TweaksOn() && gWaited > 1.5, "... but back in Settings before the end: that end counts as one in front again (the third start waits %.1f s)", gWaited);
        Fresh(YES, YES);
        waited = NO;
        for (int i = 0; i < 9; i++) { gBefore = ^{ gAtWrite = ^{ MTSGuardLeft(YES); }; }; Start(); waited |= gWaited != 1.5; Clock(gNow + 600); }
        for (int i = 0; i < 9; i++) { gBefore = ^{ gAtSync = ^{ MTSGuardLeft(YES); }; }; Start(); waited |= gWaited != 1.5; Clock(gNow + 600); }
        CHECK(TweaksOn() && SpotOn() && !waited, "left at the very moment the mark is made, eighteen times: none of them counts as one in front");
        Fresh(YES, NO);
        Start(); Quit(); Start(); Crash(0.5); Start();
        CHECK(TweaksOn() && gBuilt == 2, "one quit and one crash: a single crash switches nothing off");
        Fresh(YES, NO);
        Start(); Clock(gNow + 1); Report(gNow, 0, @"Preferences.cpu_resource"); Report(gNow, 0, @"PreferencesHelper"); Report(gNow, 0, @"SpringBoard"); Quit(); Start(); Quit(); Start();
        CHECK(TweaksOn(), "other reports of that time are no crash of Settings");
        Fresh(YES, NO);
        Report(gNow - 500, 0, @"Preferences"); Report(gNow - 400, 0, @"Preferences"); Start(); Quit(); Start(); Quit(); Start();
        CHECK(TweaksOn(), "crashes of Settings before the row began are not counted");

        printf("-- a real crash loop, to its end\n");
        Fresh(YES, YES);
        int at = Loop(0.3, 12);
        CHECK(at == 3 && gBuilt == 1, "each crash with its report at once: off at the third start, which lists our own settings alone (as up to 1.9.4: %d)", at);
        CHECK([gPosted containsObject:@"com.besiktasliseba.macsettings/searchChanged"] && [gPosted containsObject:@"com.besiktasliseba.macstatusbar/prefsChanged"], "... and the rest of the tweak is told");
        CHECK(MSBDIndexGuardOff(kMSBDIndexSearch) && MSBDIndexGuardOff(kMSBDIndexSpotlight), "... Settings says so at both switches");
        Clock(gNow + 60); Start();
        CHECK(!TweaksOn() && !SpotOn() && gBuilt == 1 && gWaited == 1.5, "... and the start after it lists our own settings, without waiting");
        Fresh(YES, YES);
        at = Loop(4.0, 12);
        CHECK(at == 3 && gBuilt == 1 && gWaited == kMSBDIndexReportBy, "each report 4 s late, Settings opened again 1 s after the crash: still off at the third start, before that work begins (%d)", at);
        Fresh(NO, YES);
        at = Loop(0.3, 12);
        CHECK(at == 3 && !MSBDIndexGuardOff(kMSBDIndexSearch) && MSBDIndexGuardOff(kMSBDIndexSpotlight), "only Tweak Settings Pages was on: off at the third start too, and only that switch says why (%d)", at);
        Fresh(YES, NO);
        at = Loop(-1, 12);
        CHECK(at == 6 && MSBDIndexGuardOff(kMSBDIndexSearch), "no report is ever written: off all the same, at the sixth start (%d)", at);
        Fresh(YES, NO);
        Start(); Crash(0.3); Start(); Done(); Start(); Crash(0.3); Start();
        CHECK(TweaksOn() && gBuilt == 2, "a crash, a start that finished, a crash: two rows of one, nothing switched off");
        Start(); Crash(0.3); Start();
        BOOL off = !TweaksOn();
        CHECK(off, "... the second crash of one row: off");

        printf("-- the way back\n");
        Put(kMTSSettingsDomain, @"sidebarTweaks", @YES);
        CHECK(off && MSBDIndexGuardStored() && !MSBDIndexGuardOff(kMSBDIndexSearch), "a switch that is on says nothing, also before the guard has taken its word back");
        MTSReadSwitches(); MTSRebuild(@"a switch changed");
        CHECK(off && !MSBDIndexGuardOff(kMSBDIndexSearch) && !Get(kMTSSettingsDomain, @"tweakIndexGuardOff") && gBuilt == 2, "switched on again: the line goes, the list is built at once");
        Done(); Put(kMTSSettingsDomain, @"sidebarTweaks", @NO); MTSReadSwitches();
        CHECK(off && !MSBDIndexGuardOff(kMSBDIndexSearch), "... switched off by hand later: nothing said");
        Put(kMTSSettingsDomain, @"sidebarTweaks", @YES); MTSReadSwitches();
        Start(); Crash(0.3); Start();
        CHECK(off && TweaksOn() && gBuilt == 2, "... and a new crash is a first one");

        printf("-- our own settings alone\n");
        Fresh(NO, NO);
        for (int i = 0; i < 2; i++) { Start(); Quit(); }
        Start();
        CHECK(gBuilt == 1 && !MTSGuardLeftOwnOut(), "Settings quit twice: our own settings stay in the search");
        Fresh(NO, NO);
        for (int i = 0; i < 2; i++) { Start(); Crash(0.3); }
        Start();
        CHECK(!gBuilt && MTSGuardLeftOwnOut(), "two crashes: left out at the third start, as before");
        CHECK([gPosted containsObject:@MSBD_INDEX_PAGE_NOTE], "... and an open General page is told");
        Clock(gNow + 60); Start();
        CHECK(!gBuilt && MTSGuardLeftOwnOut(), "... and they stay out while this build is installed");
        MTSGuardOwnAgain();
        CHECK(gBuilt == 1 && !MTSGuardLeftOwnOut() && !Get(kMTSSettingsDomain, @"tweakIndexOwnOff"), "Search Field in Settings switched on: tried again at once");
        Done(); Put(kMTSSettingsDomain, @"tweakIndexOwnOff", @"another build"); Start();
        CHECK(gBuilt == 1 && !MTSGuardLeftOwnOut(), "an update tries again by itself, as before");
        Fresh(YES, NO);
        Start(); Crash(0.3); Put(kMTSSettingsDomain, @"sidebarTweaks", @NO); Start(); Crash(0.3); Start();
        CHECK(gBuilt == 1 && !MTSGuardLeftOwnOut(), "a crash with other tweaks' settings, one without: two rows of one");

        printf("-- what is stored\n");
        Fresh(YES, YES);
        Put(kMTSSettingsDomain, @"tweakIndexBusy", @2); Put(kMTSSettingsDomain, @"tweakIndexDeaths", @1);
        Report(gNow - 30, 0, @"Preferences"); Report(gNow - 60, 0, @"Preferences");
        Start();
        CHECK(TweaksOn() && SpotOn() && gBuilt == 2 && !Get(kMTSSettingsDomain, @"tweakIndexDeaths"), "a mark and a count of 1.9.4 with two crashes before the update: this version starts clean");
        Quit(); Start();
        CHECK(TweaksOn() && SpotOn() && gBuilt == 2, "... and after one more quit they are not counted either");
        Fresh(YES, NO);
        Put(kMTSSettingsDomain, @"tweakIndexBusy", @2); Put(kMTSSettingsDomain, @"tweakIndexRow", @{@"since": @"x", @"ends": @[], @"front": @(NAN)}); Put(kMTSSettingsDomain, @"tweakIndexGuardOff", @"x");
        Start();
        CHECK(TweaksOn() && gBuilt == 2, "nonsense in the stored row: a new row");
    }
    printf("%s\n", gFail ? "test-indexguard: FAILED" : "test-indexguard: the rule and the real code pass");
    return gFail ? 1 : 0;
}
