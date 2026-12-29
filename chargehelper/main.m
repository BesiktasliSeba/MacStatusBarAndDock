// msbdcharge -- MacStatusBar&Dock's Charge Limit helper (1.7.8 item 5, plans/battery-charging.md; decisions: common/ChargeLimit.h). A root launchd
// job of its own (com.besiktasliseba.chargelimit, KeepAlive), so a fault here cannot touch the root helper's other jobs and the other way round.
//
// How it stops charging, per charger (read on the four iPads, 1 Nov 2026, "does each chip obey"):
//   SMC iPads (AppleSmartBattery: M1, A12Z): powerd's own "ChargeInhibit" power assertion. powerd turns it into IsCharging = false on the battery
//     service, allows it for root without any entitlement, and drops it the moment our process ends (any end, even SIGKILL): charging comes back
//     by itself (M1: a top-off of +495 mA stopped within 20 s, held, released cleanly).
//   PMU iPads (AppleARMPMUCharger: A9X, A10X): their charger driver does not keep powerd's IsCharging = false (the iPad 2 went on charging at
//     1.0-1.6 A under it); it keeps Apple's own Optimized Battery Charging key, PredictiveChargingInhibit, on the battery service (iPad 2: +1279 mA
//     -> 0 in 30 s, held, released -> charging in 20 s). That key does not end with our process: it is cleared first thing at every start
//     (launchd starts us again within seconds after any end), at SIGTERM (launchctl unload: the package's prerm), and by --reset (the prerm).
//   iPadOS 18 (the SMC iPads whose SMC has CHLS: the A12Z): their battery driver ignores powerd's IsCharging = false; the hold there is a policy
//     of powerd's own SOC-limit service (what the iPhone's 80 % Limit uses), which powerd writes to the SMC key CHLS (below: "iPadOS 18's own
//     charge limit"). It outlives our process: its token is kept and it is removed at every let-go and at every start.
//   Coming down (the adapter cut so the iPad runs from its battery while plugged in; unless switched off, MSBD_CHARGE_COMEDOWN_KEY): powerd's
//     "DisableInflow" assertion on both kinds (obeyed on all four; ends with our process). While it is up the SMC iPads read the cable as out (AppleRawExternalConnected 0) but keep the adapter's
//     details (A12Z: 13 W before and during the cut), and its end looks like plugging in to iPadOS (the A12Z lit its Lock Screen for ~9 s).
// Nothing else is ever written by us: no SMC key (CHLS is powerd's own write, on our policy), no PMU register, none of Apple's preferences.
//
// What powerd forgets when it restarts (an assertion of ours) the driver keeps (the hold or cut it set): the helper checks with powerd that its
// assertions are still held and raises them again, and a hold or cut showing in the battery service that nobody holds is raised and let go once,
// so powerd writes "allowed" back to the driver (BattSafePro's fix for the same).
//
//   msbdcharge            the job (launchd)
//   msbdcharge --reset    charging back to iPadOS's own: PredictiveChargingInhibit cleared, a hold or an adapter cut still showing raised and let go
//                         (so powerd writes "allowed" to the battery), nothing left held. For the package's prerm. Run by hand while the job
//                         runs (its lock held): the job's own levers are left to it (its policies, the PMU key, its published state).
//   msbdcharge --stop     the job lets go of its hold, cut and stay-awake now and holds nothing until it is stopped (2 minutes at most); waits up
//                         to 3 s for it to say so. For the package's prerm, before it stops the job.
//   msbdcharge --status   what it reads and would do now (read only)
//   msbdcharge --poke     the job looks again now (posts our settings notification, as Settings does after a change)
//   msbdcharge --settings the charge settings as a fresh process reads them, one line (the job's own reader once cfprefsd has started over)
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <notify.h>
#import <signal.h>
#import <unistd.h>
#import <spawn.h>
#import <dlfcn.h>
#import <sys/stat.h>
#import <sys/wait.h>
#import <sys/file.h>
#import <fcntl.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#include "../common/SteadyClock.h"   // (every "since" in here: the wall clock set back held a cut and kept the iPad awake on battery, 699)
#import "../common/ChargeLimit.h"
#import "../common/SleepGuard.h"
#import "../common/DeviceGate.h"
#import "../common/VersionGate.h"

#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif

typedef uint32_t IOPMAssertionID;
extern IOReturn IOPMAssertionCreateWithProperties(CFDictionaryRef properties, IOPMAssertionID *assertionID);
extern IOReturn IOPMAssertionRelease(IOPMAssertionID assertionID);
extern IOReturn IOPMCopyAssertionsByProcess(CFDictionaryRef *assertionsByPID);
extern CFRunLoopSourceRef IOPSNotificationCreateRunLoopSource(void (*callback)(void *context), void *context);

#ifndef kStateDir   // (the Mac tests run the job on a simulated iPad, tools/chargejob-sim.h, with these in a folder of their own)
#define kStateDir "/var/jb/var/lib/macstatusbaranddock"
#endif
#define kStateFile kStateDir "/chargelimit.plist"
#ifndef kLogFile
#define kLogFile "/var/jb/var/log/msbdcharge.log"
#endif
#ifndef kSafeModeFile
#define kSafeModeFile "/var/mobile/.eksafemode"
#endif
#ifndef kOffMarkerFile
#define kOffMarkerFile "/var/jb/var/lib/sshtoggled-engines/msb-off-restored"
#endif

// ---- log (a few lines per change; kept under 256 KB, one old copy)
static void Log(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void Log(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *line = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    struct stat st;
    if (stat(kLogFile, &st) == 0 && st.st_size > 256 * 1024) rename(kLogFile, kLogFile ".old");
    FILE *f = fopen(kLogFile, "a");
    if (!f) return;
    char when[32]; time_t now = (time_t)[NSDate date].timeIntervalSince1970; struct tm tm; localtime_r(&now, &tm);
    strftime(when, sizeof when, "%Y-%m-%d %H:%M:%S", &tm);   // (no date formatter made for every line)
    fprintf(f, "%s %s\n", when, line.UTF8String);
    fclose(f);
}

// ---- the battery service
static io_service_t gBattery;
static BOOL gPMU;   // AppleARMPMUCharger (A9X, A10X): the hold is PredictiveChargingInhibit; else (AppleSmartBattery) powerd's ChargeInhibit
static BOOL FindBattery(void) {
    if (gBattery) return YES;
    gBattery = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"));
    if (gBattery) { gPMU = NO; return YES; }
    gBattery = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleARMPMUCharger"));
    if (gBattery) { gPMU = YES; return YES; }
    return NO;
}
static NSDictionary *BatteryProps(void) {
    if (!FindBattery()) return nil;
    CFMutableDictionaryRef p = NULL;
    if (IORegistryEntryCreateCFProperties(gBattery, &p, kCFAllocatorDefault, 0) != KERN_SUCCESS || !p) return nil;
    return (__bridge_transfer NSDictionary *)p;
}
static int Int(NSDictionary *d, NSString *k) { id v = d[k]; return [v respondsToSelector:@selector(intValue)] ? [v intValue] : -1; }
static int BatterySoc(NSDictionary *b) {
    int cur = Int(b, @"CurrentCapacity"), max = Int(b, @"MaxCapacity");
    if (max <= 0 && cur > 100) max = Int(b, @"DesignCapacity");
    return MSBDChargePercentFromCapacity(cur, max);
}
static long long LL(id v) { return [v respondsToSelector:@selector(longLongValue)] ? [v longLongValue] : -1; }
static NSDictionary *Dict(id v) { return [v isKindOfClass:[NSDictionary class]] ? v : nil; }
// an adapter cut showing in the battery service (ours or one left behind): common/ChargeLimit.h
static int CutShown(NSDictionary *b) {
    NSDictionary *cd = Dict(b[@"ChargerData"]);
    id ncr = cd[@"NotChargingReason"];
    uint64_t reason = [ncr respondsToSelector:@selector(unsignedLongLongValue)] ? [ncr unsignedLongLongValue] : 0;
    return MSBDChargeCutShown(Int(b, @"AppleRawExternalConnected"), Int(b, @"ExternalConnected"), reason,
                              cd[@"ChargerInhibitReason"] ? LL(cd[@"ChargerInhibitReason"]) : -1);
}
// the adapter as the battery service describes it (kept while our cut is up on the SMC iPads: common/ChargeLimit.h)
static MSBDChargeAdapter AdapterNow(NSDictionary *b) {
    NSDictionary *ad = Dict(b[@"AdapterDetails"]);
    MSBDChargeAdapter a = { ad[@"Watts"] ? LL(ad[@"Watts"]) : 0, ad[@"FamilyCode"] ? LL(ad[@"FamilyCode"]) : 0, ad[@"AdapterID"] ? LL(ad[@"AdapterID"]) : 0,
                            [ad[@"Description"] isKindOfClass:[NSString class]] ? [(NSString *)ad[@"Description"] hash] : 0 };
    if (a.watts < 0) a.watts = 0;
    return a;
}
static IOReturn SetPredictiveInhibit(BOOL on) {
    if (!FindBattery() || !gPMU) return kIOReturnUnsupported;
    return IORegistryEntrySetCFProperties(gBattery, (__bridge CFTypeRef)@{ @"PredictiveChargingInhibit": on ? @YES : @NO });
}

// ---- powerd's assertions
static IOPMAssertionID gHold, gDown;
static BOOL gPCIOn;
static IOPMAssertionID Raise(NSString *type, NSString *name) {
    IOPMAssertionID a = 0;
    IOReturn r = IOPMAssertionCreateWithProperties((__bridge CFDictionaryRef)@{ @"AssertType": type, @"AssertName": name, @"AssertLevel": @255 }, &a);
    if (r != kIOReturnSuccess) { Log(@"%@ not raised: 0x%x", type, r); return 0; }
    return a;
}
static BOOL Lower(IOPMAssertionID *a) {
    if (!*a) return NO;
    IOReturn r = IOPMAssertionRelease(*a);
    *a = 0;
    return r == kIOReturnSuccess;
}
// What powerd holds for this process now: the kinds and the names of its assertions (a powerd that started again knows none of ours). nil: no
// answer -- taken as all held, so nothing is raised twice; the next check asks again.
static NSSet *PowerdHolds(void) {
    CFDictionaryRef all = NULL;
    if (IOPMCopyAssertionsByProcess(&all) != kIOReturnSuccess || !all) return nil;
    NSDictionary *byPID = (__bridge_transfer NSDictionary *)all;
    NSMutableSet *held = [NSMutableSet set];
    id mine = byPID[@(getpid())];
    for (NSDictionary *a in [mine isKindOfClass:[NSArray class]] ? mine : @[]) {
        if (![a isKindOfClass:[NSDictionary class]]) continue;
        if ([a[@"AssertType"] isKindOfClass:[NSString class]]) [held addObject:a[@"AssertType"]];
        if ([a[@"AssertName"] isKindOfClass:[NSString class]]) [held addObject:a[@"AssertName"]];
    }
    return held;
}

// ---- the stay-awake (charging toward the limit, coming down: the job must be awake to see the limit reached)
// iPadOS 16-18 drop a daemon's PreventUserIdleSystemSleep about 10 minutes after it is raised, with the display off on battery (iPad 2 16.7.7,
// 17.5.1, A12Z 18.5, 2 Nov: the job's went 9-20 minutes after each raise, whether powerd had made it at once or IOKit handed it over later;
// 15.6.1 kept it), and the iPad then sleeps: past the limit while charging to it, for days while coming down. (SystemIsActive is not dropped,
// but it does not keep the iPad awake either: it slept with one held.) So the stay-awake is renewed every 5 minutes, overlapping: a new one is
// raised under the other name, and the old one let go only once powerd lists the new one (IOKit hands a process's later assertions over within
// about a minute) -- none gets old enough to be dropped, and there is never a moment with none.
static IOPMAssertionID gAwake, gAwakeNext;   // the stay-awake, and the one taking over from it
static int gAwakeSlot = 1, gAwakeNextSlot;   // which name each has: "... (stay awake 1)" / "(stay awake 2)"
static double gAwakeSince, gAwakeNextSince;
static int gAwakeNotListed;                  // renewals in a row whose new one powerd never listed (said once, retried slower)
static NSString *AwakeName(int slot) { return [NSString stringWithFormat:@"MacStatusBar&Dock Charge Limit (stay awake %d)", slot]; }
static void StayAwakeOff(void) { Lower(&gAwake); Lower(&gAwakeNext); gAwakeNotListed = 0; }
// A powerd that started again (2 Nov, iPad 2 16.7.7, launchctl kickstart): it knows none of our assertions and does not answer a process's
// "what do I hold" (IOPMCopyAssertionsByProcess fails) until that process has made one with it -- so the job's checks only ever got "no
// answer" and raised nothing again: the cut stayed in the driver, unknown to powerd, and the stay-awake was simply gone. Two looks in a row
// without an answer: each of ours raised anew (the new one first, the old one let go after: a cut or a hold never blinks off, which would
// look like plugging in), at most once every 10 minutes.
static double gLastRefresh;
static int gNoAnswer;
static void RaiseAgainAfter(IOPMAssertionID *a, NSString *type, NSString *name) {
    if (!*a) return;
    IOPMAssertionID fresh = Raise(type, name), old = *a;
    if (!fresh) return;   // (kept: Raise said why)
    *a = fresh; IOPMAssertionRelease(old);
}
static void StayAwake(NSSet *held, double now) {
    if (!gAwake) { gAwake = Raise(@"PreventUserIdleSystemSleep", AwakeName(gAwakeSlot)); gAwakeSince = now; return; }
    if (!held) return;   // (powerd did not answer: as it is, asked again at the next look)
    if (gAwakeNext) {
        if ([held containsObject:AwakeName(gAwakeNextSlot)]) {   // the new one is held: the old one goes
            Lower(&gAwake); gAwake = gAwakeNext; gAwakeSlot = gAwakeNextSlot; gAwakeSince = gAwakeNextSince; gAwakeNext = 0; gAwakeNotListed = 0;
#if DEBUG
            Log(@"stay-awake renewed (%@)", AwakeName(gAwakeSlot));
#endif
            return;
        }
        if (now - gAwakeNextSince < 180) return;   // (not handed over yet: the old one stays meanwhile)
#if DEBUG
        if (!gAwakeNotListed) Log(@"powerd did not list the new stay-awake within 3 minutes: raised again");
#endif
        gAwakeNotListed++;
        Lower(&gAwakeNext);
    }
    if (now - gAwakeSince > 120 && ![held containsObject:AwakeName(gAwakeSlot)]) {   // the one we hold is gone (a restarted powerd, or dropped)
        Log(@"powerd does not hold our stay-awake (restarted, or dropped): raised again");
        Lower(&gAwake); gAwakeSlot = 3 - gAwakeSlot; gAwake = Raise(@"PreventUserIdleSystemSleep", AwakeName(gAwakeSlot)); gAwakeSince = now; return;
    }
    if (now - gAwakeSince >= 300 * (gAwakeNotListed > 2 ? 3 : 1)) {   // renewed every 5 minutes (every 15 after three that powerd never listed)
        gAwakeNextSlot = 3 - gAwakeSlot; gAwakeNext = Raise(@"PreventUserIdleSystemSleep", AwakeName(gAwakeNextSlot)); gAwakeNextSince = now;
    }
}
// A hold or an adapter cut raised and let go at once: powerd's lower handler writes "charging allowed" (IsCharging) / "adapter connected"
// (ExternalConnected) back to the battery service -- what clears one that a restarted powerd left in the driver. When another process holds
// the same kind, nothing changes (powerd only acts when the last one goes).
// (1.8.9.8: one of a cut is the end of a cut too -- powerd writes "adapter connected", iPadOS takes it for a plug-in: SpringBoard is told first, as
//  CutOff does, so the same adapter's return stays quiet: statusbar/ChargeQuiet.x)
static void CutPulseNote(NSString *type) { if ([type isEqualToString:@"DisableInflow"]) notify_post(MSBD_CHARGE_CUT_ENDING); }
static BOOL Pulse(NSString *type) { CutPulseNote(type); IOPMAssertionID a = Raise(type, @"MacStatusBar&Dock Charge Limit (reset)"); if (!a) return NO; Lower(&a); return YES; }
// The same for --reset, where powerd may just have been started over and answers only some seconds later: tried each second until powerd takes
// it, 10 s at most. NO: never taken.
static BOOL PulseOncePowerdAnswers(NSString *type) {
    CutPulseNote(type);
    for (int i = 0; i < 10; i++) {
        if (i) sleep(1);
        IOPMAssertionID a = 0;
        if (IOPMAssertionCreateWithProperties((__bridge CFDictionaryRef)@{ @"AssertType": type, @"AssertName": @"MacStatusBar&Dock Charge Limit (reset)", @"AssertLevel": @255 },
                                              &a) == kIOReturnSuccess) { IOPMAssertionRelease(a); return YES; }
    }
    Log(@"%@ not raised: powerd did not answer for 10 s", type);
    return NO;
}

// ---- iPadOS 18's own charge limit (1.8.6; plans/release-1.8.7.md "Charge Limit on iPadOS 18")
// On 18.5 the SMC battery driver ignores powerd's IsCharging = false: the A12Z charged at 1.3-2.8 A under ChargeInhibit on a 7 W and a 17 W
// charger. iPadOS 18 stops charging at a level through powerd's own SOC-limit service (com.apple.iokit.powerdxpc, "chargeSocLimit"), which writes
// the SMC key CHLS: what the iPhone's 80 % Limit uses. powerd offers it only where the SMC has CHLS; there the hold is a policy of ours. A policy
// outlives the process that set it (powerd lists it as "Terminated" and keeps it until it is removed or the iPad restarts; it archives them per
// boot session, so a powerd started over may well still have it), so each token is kept in the state file before its policy is set, and every
// start and --reset removes the ones kept (ResetCharging); the job removes its own at every let-go (HoldOff, --stop, SIGTERM, the idle end). A
// token stays kept until its policy is removed or powerd lists no policy of ours it could be: one powerd did not take (no answer, a powerd just
// started over) is tried again at each look, and the job does not end while one is left (SocRemoveLeftovers, EndIdle). Elsewhere (the M1, the
// PMU iPads) the hold is as before.
static int gSoc;                 // 1: the hold is powerd's SOC-limit policy (decided once at start, logged)
static NSString *gSocToken;      // our policy now (nil: none)
static int gSocAt = -1;          // the level it was set to
static int gSocWant = -1;        // the level the hold asks for (Evaluate)
static NSMutableDictionary *gState;
static void SaveState(void);
#define kSocReason "MacStatusBar&Dock Charge Limit"
#ifndef MSBD_CHARGE_SOC_SIM
// libxpc's C calls, looked up at run time (no xpc header in the SDK); every object we get back is released.
typedef void *MSBDXPC;
static struct {
    MSBDXPC (*dictCreate)(const char *const *, const MSBDXPC *, size_t);
    void (*setInt)(MSBDXPC, const char *, int64_t); void (*setBool)(MSBDXPC, const char *, bool); void (*setString)(MSBDXPC, const char *, const char *);
    void (*setValue)(MSBDXPC, const char *, MSBDXPC);
    MSBDXPC (*getValue)(MSBDXPC, const char *); const char *(*getString)(MSBDXPC, const char *); uint64_t (*getUInt)(MSBDXPC, const char *);
    size_t (*arrayCount)(MSBDXPC); MSBDXPC (*arrayGet)(MSBDXPC, size_t);
    MSBDXPC (*connect)(const char *, void *, uint64_t); void (*setHandler)(MSBDXPC, void (^)(MSBDXPC)); void (*resume)(MSBDXPC);
    MSBDXPC (*sendSync)(MSBDXPC, MSBDXPC); const void *(*type)(MSBDXPC); void (*release)(MSBDXPC);
    const void *typeDict, *typeArray;
    MSBDXPC conn; int ready;
} X;
static BOOL SocXPC(void) {
    if (X.ready) return X.ready > 0;
    X.ready = -1;
    void *h = RTLD_DEFAULT;
    X.dictCreate = dlsym(h, "xpc_dictionary_create"); X.setInt = dlsym(h, "xpc_dictionary_set_int64"); X.setBool = dlsym(h, "xpc_dictionary_set_bool");
    X.setString = dlsym(h, "xpc_dictionary_set_string"); X.setValue = dlsym(h, "xpc_dictionary_set_value"); X.getValue = dlsym(h, "xpc_dictionary_get_value");
    X.getString = dlsym(h, "xpc_dictionary_get_string"); X.getUInt = dlsym(h, "xpc_dictionary_get_uint64"); X.arrayCount = dlsym(h, "xpc_array_get_count");
    X.arrayGet = dlsym(h, "xpc_array_get_value"); X.connect = dlsym(h, "xpc_connection_create_mach_service"); X.setHandler = dlsym(h, "xpc_connection_set_event_handler");
    X.resume = dlsym(h, "xpc_connection_resume"); X.sendSync = dlsym(h, "xpc_connection_send_message_with_reply_sync"); X.type = dlsym(h, "xpc_get_type");
    X.release = dlsym(h, "xpc_release"); X.typeDict = dlsym(h, "_xpc_type_dictionary"); X.typeArray = dlsym(h, "_xpc_type_array");
    if (!X.dictCreate || !X.setInt || !X.setBool || !X.setString || !X.setValue || !X.getValue || !X.getString || !X.getUInt || !X.arrayCount || !X.arrayGet ||
        !X.connect || !X.setHandler || !X.resume || !X.sendSync || !X.type || !X.release || !X.typeDict || !X.typeArray) return NO;
    X.conn = X.connect("com.apple.iokit.powerdxpc", NULL, 0);
    if (!X.conn) return NO;
    X.setHandler(X.conn, ^(MSBDXPC e) { (void)e; });
    X.resume(X.conn);
    X.ready = 1;
    return YES;
}
// One request: the inner dictionary under "chargeSocLimit". The reply (a dictionary whose returnCode is 0) or NULL: the caller releases it.
static MSBDXPC SocRequest(int64_t action, const char *token, int soc) {
    if (!SocXPC()) return NULL;
    MSBDXPC in = X.dictCreate(NULL, NULL, 0), msg = X.dictCreate(NULL, NULL, 0);
    X.setInt(in, "chargeSocLimitAction", action);
    if (token) X.setString(in, "chargeSocLimitToken", token);
    if (action == 3) {
        X.setInt(in, "chargeSocLimitSoc", soc); X.setBool(in, "chargeSocLimitDrain", false); X.setBool(in, "chargeSocLimitNoChargeToFull", true);
        X.setString(in, "chargeSocLimitReason", kSocReason);
    }
    X.setValue(msg, "chargeSocLimit", in);
    MSBDXPC r = X.sendSync(X.conn, msg);
    X.release(msg); X.release(in);
    if (r && (X.type(r) != X.typeDict || X.getUInt(r, "returnCode") != 0)) { X.release(r); r = NULL; }
    return r;
}
static BOOL SocQueryOurs(int *ours) {   // action 4: the policies powerd has now; how many are ours (by their reason). NO: no such service here
    MSBDXPC r = SocRequest(4, NULL, 0);
    if (!r) return NO;
    int n = 0;
    MSBDXPC a = X.getValue(r, "chargeSocLimit");
    if (a && X.type(a) == X.typeArray)
        for (size_t i = 0; i < X.arrayCount(a); i++) {
            MSBDXPC p = X.arrayGet(a, i);
            const char *why = p && X.type(p) == X.typeDict ? X.getString(p, "chargeSocLimitReason") : NULL;
            if (why && !strcmp(why, kSocReason)) n++;
        }
    X.release(r);
    if (ours) *ours = n;
    return YES;
}
static NSString *SocCreate(void) {   // action 1: a new policy's token
    MSBDXPC r = SocRequest(1, NULL, 0);
    if (!r) return nil;
    const char *t = X.getString(r, "chargeSocLimitToken");
    NSString *tok = t && *t ? @(t) : nil;
    X.release(r);
    return tok;
}
static BOOL SocSet(NSString *tok, int soc) { MSBDXPC r = SocRequest(3, tok.UTF8String, soc); if (r) X.release(r); return r != NULL; }
static BOOL SocRemove(NSString *tok) { MSBDXPC r = SocRequest(2, tok.UTF8String, 0); if (r) X.release(r); return r != NULL; }
#else
static BOOL SocQueryOurs(int *ours);
static NSString *SocCreate(void);
static BOOL SocSet(NSString *tok, int soc);
static BOOL SocRemove(NSString *tok);
#endif
// The tokens kept (the state file's "socTokens"): added before the policy is set, dropped once removed.
static void SocKeep(NSDictionary *st, NSString *tok, BOOL add) {
    NSMutableDictionary *s = (NSMutableDictionary *)st;
    NSMutableArray *a = [NSMutableArray array];
    for (id t in [s[@"socTokens"] isKindOfClass:[NSArray class]] ? s[@"socTokens"] : @[]) if ([t isKindOfClass:[NSString class]] && ![t isEqual:tok]) [a addObject:t];
    if (add) [a addObject:tok];
    if (a.count) s[@"socTokens"] = a; else [s removeObjectForKey:@"socTokens"];
}
// The kept policies other than `live` (the job's own now; nil: none) removed. A token is dropped from the list once its policy is removed, or once
// powerd answers and lists no policy of ours beyond the live one (liveListed: 1 when the live one is set, so listed by our reason): a token from
// before a restart of the iPad, or one powerd lost, has nothing left to remove. A removal powerd did not take while it lists more of ours, or with
// no answer at all, keeps the token: tried again later. Nothing is asked when no token but the live one is kept.
typedef struct { int removed, dropped; NSUInteger left; BOOL changed; } SocKept;
static SocKept SocRemoveKept(NSMutableDictionary *st, NSString *live, int liveListed) {
    SocKept k = { 0, 0, 0, NO };
    NSMutableArray *keep = [NSMutableArray array], *failed = [NSMutableArray array];
    for (id t in [st[@"socTokens"] isKindOfClass:[NSArray class]] ? st[@"socTokens"] : @[]) {
        if (![t isKindOfClass:[NSString class]]) { k.changed = YES; continue; }
        if ([t isEqual:live]) { [keep addObject:t]; continue; }
        if (SocRemove(t)) { k.removed++; k.changed = YES; } else { [keep addObject:t]; [failed addObject:t]; }
    }
    int ours = 0;
    if (failed.count && SocQueryOurs(&ours) && ours <= liveListed) {
        [keep removeObjectsInArray:failed]; k.dropped = (int)failed.count; [failed removeAllObjects]; k.changed = YES;
    }
    k.left = failed.count;
    if (k.changed) { if (keep.count) st[@"socTokens"] = keep; else [st removeObjectForKey:@"socTokens"]; }
    return k;
}
static NSUInteger SocKeptCount(NSDictionary *st) { return [st[@"socTokens"] isKindOfClass:[NSArray class]] ? [st[@"socTokens"] count] : 0; }
static void SocHoldOn(int at, BOOL again) {
    if (at < 1) at = 1;
    if (gSocToken && gSocAt == at && !again) return;
    if (gSocToken && SocSet(gSocToken, at)) { if (gSocAt != at || again) Log(@"iPadOS's charge limit set to %d %%%@", at, again ? @" (again)" : @""); gSocAt = at; return; }
    if (gSocToken) {   // (not taken: powerd has no policy with this token now, or did not answer. A new one; the old token stays kept, removed later if
                       //  powerd still has it: SocRemoveLeftovers)
        Log(@"iPadOS's charge limit: powerd did not take our policy at %d %%: a new one", at);
        gSocToken = nil; gSocAt = -1;
    }
    NSString *t = SocCreate();
    if (!t) { Log(@"iPadOS's charge limit: powerd gave no policy"); return; }
    gSocToken = t;
    if (gState) { SocKeep(gState, t, YES); SaveState(); }   // (kept before it is set: a policy outlives the job)
    if (SocSet(t, at)) { Log(@"iPadOS's charge limit set to %d %%%@", at, again ? @" (again)" : @""); gSocAt = at; }
    else Log(@"iPadOS's charge limit: setting %d %% failed", at);
}
static void SocHoldOff(void) {
    if (!gSocToken) return;
    if (SocRemove(gSocToken)) { Log(@"iPadOS's charge limit removed"); if (gState) { SocKeep(gState, gSocToken, NO); SaveState(); } }
    else Log(@"iPadOS's charge limit: removing it failed (kept: tried again at each look, and the job does not end before)");
    gSocToken = nil; gSocAt = -1;
}
// The job's look at the kept policies that are not its own now (one whose removal powerd did not take, an earlier run's): removed (SocRemoveKept).
// gSocLeft: how many are still to be removed; the job looks every minute and does not end while one is left (EndIdle).
static NSUInteger gSocLeft;
static void SocRemoveLeftovers(void) {
    if (!gState) return;
    SocKept k = SocRemoveKept(gState, gSocToken, gSocToken && gSocAt >= 0);
    if (k.changed) SaveState();
    if (k.removed) Log(@"iPadOS's charge limit: %d kept policy of ours removed", k.removed);
    if (k.dropped) Log(@"iPadOS's charge limit: %d kept token dropped (powerd lists no such policy of ours)", k.dropped);
    if (k.left && k.left != gSocLeft) Log(@"iPadOS's charge limit: %lu kept policy of ours not removed yet (powerd did not take it): tried again each minute", (unsigned long)k.left);
    gSocLeft = k.left;
}
// A powerd just started over answers some seconds later (the Sleep Guard tells the job right after its kickstart): waited for, 10 s at most.
static BOOL SocWaitPowerd(void) {
    for (int i = 0; i < 10; i++) { if (i) sleep(1); if (SocQueryOurs(NULL)) return YES; }
    return NO;
}

// ---- the SMC's own charge inhibit (275, 1.9.0): where powerd's ChargeInhibit does not reach the charger
// The M2 on 16.6 (an SMC iPad with no SOC-limit service, no CHLS in its SMC) charged at 1.67-1.80 A for 4 minutes with powerd holding a
// ChargeInhibit, its SMC's charge keys untouched (CHTE, CH0B 0: powerd writes "not charging" to the battery driver only, which this SMC does
// not obey, as an iPadOS 18 SOC iPad's did), while powerd's DisableInflow set the SMC's CHIE and the cut took within 30 s (15 Dec). Its SMC has
// CHTE, the charge-inhibit key of the Apple Silicon SMC (a ui32: 1 = no charging, the adapter still powers iPad), written through the AppleSMC
// user client (entitlement com.apple.private.applesmc.user-access, as powerd and smcDiagnose have it). So where the hold's self-check finds
// powerd's hold letting charge in (MSBDChargeHoldToSmc), the hold moves to CHTE for the rest of the job's run and is checked again the same way
// (one that does not take there either is given up as before). Where it took, the move is remembered for this iPadOS build (state "smcHold",
// MSBDChargeHoldKnownIgnored's 7 days, renewed while it holds): a job started again -- a package upgrade, a respring's restart, a crash -- holds
// with CHTE at once, and its holds remembered as not taking are those of CHTE (HoldKey "|chte"), so the one of powerd's hold no longer stands
// in for it (M2, 14 Dec 23:47: a restart found powerd's hold remembered as not taking and dropped the come-down for the plug-in).
// CHTE outlives the job (and powerd's restarts), so the job writes it back to 0 at every let-go of the hold, --stop, SIGTERM and its idle end,
// and marks it in the state file before it writes 1 ("chteSet"): every start and --reset write back one marked, or any CHTE not 0 where powerd
// offers no SOC-limit service (nothing else on these iPads writes it).
static NSString *HelperBuild(void);
static int gSmcHold;     // 1: the hold in this run is CHTE
static BOOL gChteOn;     // we wrote CHTE = 1 and have not written it back
static BOOL gSmcTookLogged;   // (said once per run: CHTE seen to take)
#ifndef MSBD_CHARGE_SMC_SIM
typedef struct { uint32_t dataSize, dataType; uint8_t dataAttributes; } SmcKeyInfo;
typedef struct {   // (the AppleSMC user client's call 2 argument, as every open SMC reader lays it out: 80 bytes)
    uint32_t key; uint8_t vers[6]; uint8_t pLimit[16]; SmcKeyInfo keyInfo; uint8_t result, status, data8; uint32_t data32; uint8_t bytes[32];
} SmcParam;
static io_connect_t gSmcConn;
static int gSmcChte = -1;   // CHTE here and writable: -1 not looked at yet, 0 no, 1 yes
static kern_return_t SmcCall(const char *key, uint8_t op, uint32_t size, const uint8_t *in, SmcParam *out) {
    SmcParam p = {0}; size_t n = sizeof *out;
    p.key = (uint32_t)key[0] << 24 | (uint32_t)key[1] << 16 | (uint32_t)key[2] << 8 | (uint32_t)key[3];
    p.data8 = op; p.keyInfo.dataSize = size;
    if (in && size <= sizeof p.bytes) memcpy(p.bytes, in, size);
    memset(out, 0, sizeof *out);
    kern_return_t kr = IOConnectCallStructMethod(gSmcConn, 2, &p, sizeof p, out, &n);
    return kr ? kr : out->result ? kIOReturnError : KERN_SUCCESS;
}
static int gSmcOpened = -1;   // the AppleSMC user client: -1 not tried yet, 0 not to be had, 1 open (304: CHTE and AC-W share it)
static BOOL SmcOpen(void) {
    if (gSmcOpened >= 0) return gSmcOpened == 1;
    gSmcOpened = 0;
    io_service_t s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSMC"));
    if (!s) return NO;
    kern_return_t kr = IOServiceOpen(s, mach_task_self(), 0, &gSmcConn);
    IOObjectRelease(s);
    if (kr != KERN_SUCCESS) { gSmcConn = 0; return NO; }
    gSmcOpened = 1;
    return YES;
}
// 304: AC-W, the port iPad takes its power from (common/ChargeLimit.h MSBDChargeSmcTrustStep): -2 no reading (no such key, not a signed integer
// of 1, 2 or 4 bytes, or the call failed), -1 no adapter, else the port. Read, never written.
static int gSmcAcwSize = -1;   // its size when it is a signed integer (si8 / si16 / si32): -1 not looked at yet, 0 not usable here
static int SmcAdapterPort(void) {
    SmcParam out;
    if (gSmcAcwSize < 0) {
        gSmcAcwSize = 0;
        if (!SmcOpen() || SmcCall("AC-W", 9, 0, NULL, &out) != KERN_SUCCESS) return -2;   // (9: the key's info)
        uint32_t t = out.keyInfo.dataType, z = out.keyInfo.dataSize;
        if ((z == 1 && t == ('s' << 24 | 'i' << 16 | '8' << 8 | ' ')) || (z == 2 && t == ('s' << 24 | 'i' << 16 | '1' << 8 | '6')) ||
            (z == 4 && t == ('s' << 24 | 'i' << 16 | '3' << 8 | '2'))) gSmcAcwSize = (int)z;
    }
    if (!gSmcAcwSize || SmcCall("AC-W", 5, (uint32_t)gSmcAcwSize, NULL, &out) != KERN_SUCCESS) return -2;   // (5: read)
    // (little-endian, as CHTE reads)
    return gSmcAcwSize == 1 ? (int)(int8_t)out.bytes[0] : gSmcAcwSize == 2 ? (int)(int16_t)(out.bytes[0] | out.bytes[1] << 8)
                            : (int)(int32_t)(out.bytes[0] | out.bytes[1] << 8 | out.bytes[2] << 16 | (uint32_t)out.bytes[3] << 24);
}
static BOOL SmcChteHere(void) {
    if (gSmcChte >= 0) return gSmcChte == 1;
    gSmcChte = 0;
    if (!SmcOpen()) return NO;
    SmcParam out;
    if (SmcCall("CHTE", 9, 0, NULL, &out) != KERN_SUCCESS) return NO;   // (9: the key's info)
    // (a ui32 that can be written: attribute bit 0x40)
    if (out.keyInfo.dataSize == 4 && out.keyInfo.dataType == ('u' << 24 | 'i' << 16 | '3' << 8 | '2') && (out.keyInfo.dataAttributes & 0x40)) gSmcChte = 1;
    return gSmcChte == 1;
}
static int SmcChteRead(void) {   // -1: no reading
    SmcParam out;
    if (!SmcChteHere() || SmcCall("CHTE", 5, 4, NULL, &out) != KERN_SUCCESS) return -1;   // (5: read)
    return (int)(out.bytes[0] | out.bytes[1] << 8 | out.bytes[2] << 16 | (uint32_t)out.bytes[3] << 24);
}
static BOOL SmcChteWrite(int v) {
    uint8_t b[4] = { (uint8_t)v, 0, 0, 0 };
    SmcParam out;
    return SmcChteHere() && SmcCall("CHTE", 6, 4, b, &out) == KERN_SUCCESS;   // (6: write)
}
#else
static BOOL SmcChteHere(void);
static int SmcChteRead(void);
static BOOL SmcChteWrite(int v);
static int SmcAdapterPort(void);
#endif
// CHTE written and read back (on: marked in the state file first; off: the mark dropped once it reads 0). YES: it reads what was asked.
static BOOL SmcHoldSet(BOOL on) {
    if (on && gState && ![gState[@"chteSet"] boolValue]) { gState[@"chteSet"] = @YES; SaveState(); }
    BOOL ok = SmcChteWrite(on ? 1 : 0) && SmcChteRead() == (on ? 1 : 0);
    if (on) { gChteOn = YES; if (!ok) Log(@"the SMC's charge inhibit (CHTE): writing 1 failed (read %d)", SmcChteRead()); }
    else if (ok) { gChteOn = NO; if (gState && gState[@"chteSet"]) { [gState removeObjectForKey:@"chteSet"]; SaveState(); } }
    else {
        Log(@"the SMC's charge inhibit (CHTE): writing it back to 0 failed (read %d): tried again", SmcChteRead());
#ifndef MSBD_CHARGE_SMC_SIM
        if (gSmcChte != 1) { gSmcChte = -1; if (gSmcOpened != 1) gSmcOpened = -1; }   // (660: the SMC was not to be had just now: looked for anew at the next try)
#endif
    }
    return ok;
}
// The key a move to CHTE is remembered by: this build of the job and the iPadOS build (powerd's hold not reaching the charger is the iPadOS's)
static NSString *SmcHoldKey(void) {
    char build[32] = ""; size_t n = sizeof build - 1;
    if (sysctlbyname("kern.osversion", build, &n, NULL, 0) != 0) build[0] = 0;
    return [NSString stringWithFormat:@"%@|%s", HelperBuild(), build];
}

static void HoldOn(NSSet *held) {
    if (gSoc) { SocHoldOn(gSocWant, held == nil); return; }
    if (gSmcHold) {   // (read back at each look: one the SMC dropped -- a restart of its own -- written again)
        int v = SmcChteRead();
        if (!gChteOn || held == nil || v != 1) {
            if (gChteOn && v != 1) Log(@"the SMC's charge inhibit (CHTE) reads %d, not 1: written again", v);
            SmcHoldSet(YES);
        }
        return;
    }
    if (gPMU) {
        if (!gPCIOn) { IOReturn r = SetPredictiveInhibit(YES); gPCIOn = r == kIOReturnSuccess; if (!gPCIOn) Log(@"PredictiveChargingInhibit not set: 0x%x", r); }
    } else {
        if (gHold && held && ![held containsObject:@"ChargeInhibit"]) { Log(@"powerd no longer holds our hold (restarted?): raised again"); Lower(&gHold); }
        if (!gHold) gHold = Raise(@"ChargeInhibit", @"MacStatusBar&Dock Charge Limit (on hold)");
    }
}
static BOOL gLastHoldOffReleased;
static void HoldOff(void) {
    BOOL hadSoc = gSocToken != nil;
    SocHoldOff();
    BOOL hadChte = gChteOn;
    if (gChteOn) SmcHoldSet(NO);
    if (gPMU) { gLastHoldOffReleased = gPCIOn || hadSoc; if (gPCIOn) { SetPredictiveInhibit(NO); gPCIOn = NO; } }
    else gLastHoldOffReleased = Lower(&gHold) || hadSoc || hadChte;
}
static double gOwnCutEnded;
// (SpringBoard is told first: the power coming back is not a new connection, so no charging chime and no Lock Screen lit for it -- statusbar/ChargeQuiet.x)
static void CutOff(double now) { if (gDown) { notify_post(MSBD_CHARGE_CUT_ENDING); Lower(&gDown); gOwnCutEnded = now; } }

// ---- a hold or cut of ours that no job holds any more (common/ChargeLimit.h MSBDChargeLeftoverKind): what powerd lists by our name under another
// pid -- but not one of a live msbdcharge (the job, while --reset is run by hand; a helper's raise-and-let-go under way): its owner lets go of it.
extern int proc_name(int pid, void *buffer, uint32_t buffersize);
static BOOL LiveChargeProcess(int pid) {
    char name[64] = "";
    return pid > 0 && (kill(pid, 0) == 0 || errno == EPERM) && proc_name(pid, name, sizeof name) > 0 && !strcmp(name, "msbdcharge");
}
typedef struct { int hold, cut, failed; NSString *what; } Leftovers;
static Leftovers FindLeftovers(void) {
    Leftovers l = { 0, 0, 0, @"" };
    CFDictionaryRef all = NULL;
    if (IOPMCopyAssertionsByProcess(&all) != kIOReturnSuccess || !all) { l.failed = 1; return l; }
    NSDictionary *byPID = (__bridge_transfer NSDictionary *)all;
    NSMutableArray *what = [NSMutableArray array];
    for (id pid in byPID) {
        if (![pid respondsToSelector:@selector(intValue)]) continue;
        for (NSDictionary *a in [byPID[pid] isKindOfClass:[NSArray class]] ? byPID[pid] : @[]) {
            if (![a isKindOfClass:[NSDictionary class]] || ![a[@"AssertType"] isKindOfClass:[NSString class]] || ![a[@"AssertName"] isKindOfClass:[NSString class]]) continue;
            int kind = MSBDChargeLeftoverKind([a[@"AssertType"] UTF8String], [a[@"AssertName"] UTF8String], [pid intValue], getpid());
            if (!kind || LiveChargeProcess([pid intValue])) continue;
            if (kind == 1) l.hold = 1; else l.cut = 1;
            [what addObject:[NSString stringWithFormat:@"%@ \"%@\" (pid %@, listed as %@)", a[@"AssertType"], a[@"AssertName"], pid,
                             [a[@"Process Name"] isKindOfClass:[NSString class]] ? a[@"Process Name"] : @"?"]];
        }
    }
    l.what = [what componentsJoinedByString:@"; "];
    return l;
}
// What the Sleep Guard waits for before it starts powerd over (common/SleepGuard.h), read the way it reads them. The screen: SpringBoard's own
// "com.apple.springboard.hasBlankedScreen" (state 1 = blank); no answer counts as on.
static BOOL ScreenOff(void) {
    static int token; static BOOL registered;
    if (!registered) registered = notify_register_check("com.apple.springboard.hasBlankedScreen", &token) == NOTIFY_STATUS_OK;
    uint64_t blank = 0;
    return registered && notify_get_state(token, &blank) == NOTIFY_STATUS_OK && blank != 0;
}
// Keep-awake assertions of live processes that a powerd restart would drop (MSBDSGLiveOther: a download, a backup, audio; not powerd's own, not
// a Charge Limit job's -- ours are raised anew at once): how many, and which in *what. -1: powerd did not answer (counted as some: wait). Owners
// are told apart by pid and name only, not by start time: an owner counts as live more often, and waiting is the safe side.
static int LiveKeepAwake(NSString **what) {
    CFDictionaryRef all = NULL;
    if (IOPMCopyAssertionsByProcess(&all) != kIOReturnSuccess || !all) return -1;
    NSDictionary *byPID = (__bridge_transfer NSDictionary *)all;
    double now = MSBDSteadyNow();
    NSMutableArray *live = [NSMutableArray array];
    for (id pid in byPID) {
        if (![pid respondsToSelector:@selector(intValue)] || [pid intValue] == getpid()) continue;
        int p = [pid intValue];
        BOOL exists = p > 0 && (kill(p, 0) == 0 || errno == EPERM);
        char proc[64] = "";
        if (exists) proc_name(p, proc, sizeof proc);
        for (NSDictionary *a in [byPID[pid] isKindOfClass:[NSArray class]] ? byPID[pid] : @[]) {
            if (![a isKindOfClass:[NSDictionary class]]) continue;
            NSString *type = [a[@"AssertType"] isKindOfClass:[NSString class]] ? a[@"AssertType"] : @"";
            NSString *owner = [a[@"Process Name"] isKindOfClass:[NSString class]] ? a[@"Process Name"] : @"";
            long level = [a[@"AssertLevel"] respondsToSelector:@selector(longValue)] ? [a[@"AssertLevel"] longValue] : 0;
            int gone = MSBDSGOwnerGone(p, exists, proc, owner.UTF8String, 0, -1, 0, now);
            if (MSBDSGLiveOther(type.UTF8String, level, gone, !strcmp(proc, "powerd") || [owner isEqualToString:@"powerd"], *proc ? proc : owner.UTF8String))
                [live addObject:[NSString stringWithFormat:@"%@ \"%@\" (%@ %d)", type, a[@"AssertName"], owner, p]];
        }
    }
    if (what) *what = [live componentsJoinedByString:@"; "];
    return (int)live.count;
}
// powerd started over: the only way an assertion of a process that is gone goes (the Sleep Guard's way, macsettings/sshtoggled/
// SleepGuardDaemon.h). It drops every assertion -- libIOKit hands a live process's async ones to the new powerd, the others go unless their
// owner raises them again -- and every scheduled wake: those are copied first and scheduled again (still ahead, not back already: same time,
// id and type, so their owner can still cancel them). The battery keeps what powerd last wrote to it: the caller raises and lets go what was
// left (Pulse), so the new powerd writes "allowed". IOKit's wake calls looked up, as the Sleep Guard does (none: the wakes are not put back).
extern char **environ;
static NSString *WakeKey(NSDictionary *e) {
    return [NSString stringWithFormat:@"%@|%@|%.3f", e[@"scheduledby"], e[@"eventtype"], [(NSDate *)e[@"time"] timeIntervalSinceReferenceDate]];
}
static BOOL WakeUsable(id e) {
    return [e isKindOfClass:[NSDictionary class]] && [e[@"time"] isKindOfClass:[NSDate class]] && [e[@"scheduledby"] isKindOfClass:[NSString class]]
        && [e[@"eventtype"] isKindOfClass:[NSString class]];
}
// A program run and waited for, 15 s at most (looked at every 100 ms): one that hangs is killed and counts as failed -- this is the job's only
// thread, and what it holds would stay as it is meanwhile (a cut nobody ends at the limit, a stop note not heard). YES: it exited 0.
static BOOL RunWaited(const char *path, char *const argv[]) {
    pid_t pid = 0; int st = -1;
    if (posix_spawn(&pid, path, NULL, NULL, argv, environ) != 0) return NO;
    for (int i = 0; i < 150; i++) {
        pid_t w = waitpid(pid, &st, WNOHANG);
        if (w == pid) return WIFEXITED(st) && WEXITSTATUS(st) == 0;
        if (w < 0 && errno != EINTR) return NO;
        usleep(100000);
    }
    kill(pid, SIGKILL);
    for (int i = 0; i < 20 && waitpid(pid, &st, WNOHANG) == 0; i++) usleep(100000);   // (reaped once it is gone)
    Log(@"%s did not finish within 15 s: stopped", argv[0]);
    return NO;
}
static BOOL RestartPowerd(NSString **result) {
    CFArrayRef (*copyWakes)(void) = (CFArrayRef (*)(void))dlsym(RTLD_DEFAULT, "IOPMCopyScheduledPowerEvents");
    IOReturn (*schedule)(CFDateRef, CFStringRef, CFStringRef) = (IOReturn (*)(CFDateRef, CFStringRef, CFStringRef))dlsym(RTLD_DEFAULT, "IOPMSchedulePowerEvent");
    CFArrayRef w0 = copyWakes ? copyWakes() : NULL;
    NSArray *before = w0 ? CFBridgingRelease(w0) : @[];
    const char *lc = access("/var/jb/usr/bin/launchctl", X_OK) == 0 ? "/var/jb/usr/bin/launchctl" : "/bin/launchctl";
    char *argv[] = { (char *)"launchctl", (char *)"kickstart", (char *)"-k", (char *)"system/com.apple.powerd", NULL };
    BOOL ok = RunWaited(lc, argv);
    sleep(3);   // (powerd up again)
    // (a wake refused -- a powerd not answering yet -- is tried again, up to 3 more times 2 s apart: those not back are scheduled each time)
    int again = 0, refused = 0;
    for (int tries = 0; tries < 4 && (!tries || refused); tries++) {
        if (tries) sleep(2);
        CFArrayRef w1 = copyWakes ? copyWakes() : NULL;
        NSMutableSet *have = [NSMutableSet set];
        for (id e in w1 ? CFBridgingRelease(w1) : @[]) if (WakeUsable(e)) [have addObject:WakeKey(e)];
        double t = [NSDate date].timeIntervalSinceReferenceDate;
        refused = 0;
        for (id e in before) {
            if (!WakeUsable(e) || [(NSDate *)e[@"time"] timeIntervalSinceReferenceDate] <= t + 2 || [have containsObject:WakeKey(e)]) continue;
            [have addObject:WakeKey(e)];
            if (schedule && schedule((__bridge CFDateRef)e[@"time"], (__bridge CFStringRef)e[@"scheduledby"], (__bridge CFStringRef)e[@"eventtype"]) == kIOReturnSuccess) again++;
            else refused++;
        }
    }
    if (result) *result = [NSString stringWithFormat:@"powerd %@; scheduled wakes: %lu before, %d scheduled again%@", ok ? @"started over" : @"NOT started over (launchctl failed)",
                           (unsigned long)before.count, again, refused ? [NSString stringWithFormat:@", %d refused", refused] : @""];
    return ok;
}

// Charging back to iPadOS's own, whatever an earlier run left: the inhibit key cleared (PMU); a hold still showing in the battery service (on the
// cable, not charging though well under full) raised and let go at once. A cut still showing: the same, but only for the prerm's --reset, and
// only once it has had 15 s to end by itself (a cut ends some seconds after its owner lets it go, and each end of a cut lights the Lock Screen);
// at a start the job's own check (Evaluate) lets one go once it has shown for a minute. The prerm's --reset also clears a hold or cut of ours that
// powerd still lists 10 s after the job was stopped (it kept it after its owner was gone: it would keep charging off for good -- F3 on the M1):
// powerd started over and looked at again (one still listed -- the restart failed -- is started over once more), each kind that was left raised
// and let go once the new powerd answers (it can take some seconds). And --reset reads the battery again after its raise-and-let-go, and does it
// once more while a hold or cut still shows (up to 3 more times, 5 s apart): one the new powerd missed would leave F3 with the job removed.
// jobRuns: --reset run by hand while a job runs (it holds the job lock): what is the job's own -- the PMU key, its policies of iPadOS's charge
// limit (its live one among the kept tokens: removed, the A12Z charged past the limit with the job still saying "on hold") -- is left to it, as
// FindLeftovers leaves a live job's assertions; the job removes its own kept tokens but the live one itself (SocRemoveLeftovers).
static void ResetCharging(NSString *why, BOOL cuts, BOOL jobRuns) {
    FindBattery();
    if (gPMU && !jobRuns) SetPredictiveInhibit(NO);
    gPCIOn = NO;
    BOOL leftCut = NO;
    NSMutableArray *cleared = [NSMutableArray array];
    // iPadOS 18's charge limit: the policies an earlier run kept the tokens of (it outlives its process) removed first (SocRemoveKept). A token is
    // dropped only once its policy is removed or powerd lists none of ours it could be (a restart of the iPad since); one powerd did not take
    // stays kept: --reset tries for 10 s (powerd may just have been started over), the job's start leaves it to the job's looks.
    NSMutableDictionary *st = jobRuns ? nil : [NSMutableDictionary dictionaryWithContentsOfFile:@kStateFile];
    NSUInteger toks = SocKeptCount(st);
    if (toks) {
        SocKept k = SocRemoveKept(st, nil, 0);
        int removed = k.removed, dropped = k.dropped;
        for (int i = 0; cuts && k.left && i < 10; i++) { sleep(1); k = SocRemoveKept(st, nil, 0); removed += k.removed; dropped += k.dropped; }
        mkdir(kStateDir, 0755); [st writeToFile:@kStateFile atomically:YES];
        [cleared addObject:[NSString stringWithFormat:@"iPadOS's charge limit of an earlier run: %d of %lu removed%@%@", removed, (unsigned long)toks,
                            dropped ? [NSString stringWithFormat:@", %d dropped (powerd lists no such policy of ours)", dropped] : @"",
                            k.left ? [NSString stringWithFormat:@", %lu kept to be removed (powerd did not take it)", (unsigned long)k.left] : @""]];
    }
    gSocToken = nil; gSocAt = -1;
    // (275: the SMC's charge inhibit an earlier run left -- one it marked, or any not 0 where powerd offers no SOC-limit service -- written back)
    if (!jobRuns && !gPMU) {
        int chte = SmcChteRead();
        BOOL marked = [st[@"chteSet"] boolValue];
        if (chte > 0 && (marked || !SocQueryOurs(NULL))) {
            BOOL ok = SmcChteWrite(0) && SmcChteRead() == 0;
            [cleared addObject:[NSString stringWithFormat:@"the SMC's charge inhibit (CHTE) at %d%@: %@", chte, marked ? @" (ours)" : @"",
                                ok ? @"written back to 0" : @"writing it back FAILED"]];
            if (ok) chte = 0;
        }
        if (marked && chte == 0) { [st removeObjectForKey:@"chteSet"]; mkdir(kStateDir, 0755); [st writeToFile:@kStateFile atomically:YES]; }
        if (chte == 0) gChteOn = NO;
    }
    if (cuts) {
        Leftovers lo = FindLeftovers();
        for (int i = 0; i < 10 && (lo.hold || lo.cut); i++) { sleep(1); lo = FindLeftovers(); }
        for (int n = 0; n < 2 && (lo.hold || lo.cut); n++) {
            NSString *r = nil;
            // (a job still running -- --reset run by hand -- is told, as after the Sleep Guard's restart, and raises its own anew before the
            // raise-and-let-go below: it would otherwise write "allowed" under the job's hold, which the restart dropped)
            if (RestartPowerd(&r)) { notify_post(MSBD_SG_POWERD); sleep(1); }
            if (lo.hold) PulseOncePowerdAnswers(@"ChargeInhibit");
            if (lo.cut) { PulseOncePowerdAnswers(@"DisableInflow"); leftCut = YES; }
            [cleared addObject:[NSString stringWithFormat:@"%@; %@", lo.what, r]];
            lo = FindLeftovers();
        }
        if (lo.hold || lo.cut) [cleared addObject:[NSString stringWithFormat:@"still listed: %@", lo.what]];
    }
    NSDictionary *b = BatteryProps();
    BOOL holdLeft = NO, cutLeft = NO;
    for (int i = 0; i < (cuts ? 4 : 1); i++) {
        if (i) { sleep(5); b = BatteryProps(); }
        int soc = BatterySoc(b);
        NSDictionary *cd = Dict(b[@"ChargerData"]);
        uint64_t ncr = [cd[@"NotChargingReason"] respondsToSelector:@selector(unsignedLongLongValue)] ? [cd[@"NotChargingReason"] unsignedLongLongValue] : 0;
        BOOL hold = (ncr & MSBD_NCR_INHIBIT) != 0 ||
                    (Int(b, @"AppleRawExternalConnected") == 1 && Int(b, @"IsCharging") == 0 && Int(b, @"FullyCharged") != 1 && soc >= 0 && soc < 95), cut = NO;
        if (hold) { holdLeft = YES; if (gPMU && !jobRuns) SetPredictiveInhibit(NO); if (cuts) PulseOncePowerdAnswers(@"ChargeInhibit"); else Pulse(@"ChargeInhibit"); }
        if (cuts) {
            if (!i && !leftCut) for (int j = 0; j < 15 && b && CutShown(b); j++) { sleep(1); b = BatteryProps(); }
            cut = b && CutShown(b);
            if (cut) { cutLeft = YES; PulseOncePowerdAnswers(@"DisableInflow"); }
        }
        if (!hold && !cut) break;
    }
    if (why || holdLeft || cutLeft || cleared.count)
        Log(@"charging reset (%@%@)%@%@%@", why ?: @"start", jobRuns ? @"; a job is running: its own hold left to it" : @"", holdLeft ? @": a hold was showing in the battery service" : @"", cutLeft ? @": an adapter cut was showing" : @"",
            cleared.count ? [@": left with powerd after its owner was gone: " stringByAppendingString:[cleared componentsJoinedByString:@"; then "]] : @"");
}

// ---- what the tweak's settings say (read as mobile: this job runs as root): the limit, whether to come down to it, Run on Power Adapter, and the
// tweak's own switches (only asked when SpringBoard has not said whether it runs: TweakMeantToRun)
typedef struct { int limit; BOOL comeDown, runOnAdapter, meantToRun; } ChargeSettings;
// Read by this process. gate: the tweak's switches too (meantToRun; else left NO).
static ChargeSettings SettingsHere(BOOL gate) {
    ChargeSettings s = { kMSBDChargeLimitOff, kMSBDChargeComeDownDefault, NO, NO };
    CFStringRef d = CFSTR(MSBD_CHARGE_DOMAIN);
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_LIMIT_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); s.limit = MSBDChargeLimitFromPref(n); }
    if (v) CFRelease(v);
#if DEBUG
    v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_TEST_LIMIT_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); if (MSBDChargeTestLimit(n)) s.limit = n; }
    if (v) CFRelease(v);
#endif
    v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_COMEDOWN_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    s.comeDown = v && CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue((CFBooleanRef)v) : kMSBDChargeComeDownDefault;
    if (v) CFRelease(v);
    // Run on Power Adapter (common/ChargeLimit.h MSBDChargeAdapterLimit): on only when set (missing = off)
    v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_ADAPTER_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    s.runOnAdapter = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)v);
    if (v) CFRelease(v);
    if (gate) {   // (the root helper's TweakMeantToRun: a tested iPadOS on unless in the crash guard's safe mode, an untested one only with Enable Anyway)
        CFStringRef domain = CFSTR(MSBD_GATE_DOMAIN);
        CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFStringRef key = MSBDVersionTested() ? CFSTR(MSBD_SAFE_KEY) : CFSTR(MSBD_GATE_KEY);
        v = CFPreferencesCopyValue(key, domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
        if (v) CFRelease(v);
        s.meantToRun = MSBDVersionTested() ? !on : on;
    }
    return s;
}
// After cfprefsd starts over (killall cfprefsd, which many package scripts run: installing another tweak is enough; or iPadOS ending it), a
// long-running process's copy of another user's settings is never refreshed again: CoreFoundation keeps it as it was (1.3.3: the root helper
// sshtoggled went on applying the window engine picked before such a restart, iPad 2 16.7.7). The job read on from that copy, so a Charge Limit
// switched off or changed in Settings, Run on Power Adapter switched off, or the tweak's safe mode, was ignored until a reboot: the iPad still
// stopped at the old limit, and the job never ended (audit M2 of 1.8.7.2). sshtoggled starts over as a fresh process then; the job can't (its
// hold, its cut and its stay-awake are powerd's assertions of this process, which a new process image lets go of: charging would come on for a
// moment, and the end of a cut lights the Lock Screen). So the job notes the cfprefsd processes its copy may belong to (each as pid@start/uid,
// sshtoggled's way of telling a restart: below), and once one of them is gone it reads the settings through a fresh process of its own
// (msbdcharge --settings), which reads them as cfprefsd has them now -- at every look from then on, as the copy here stays old for good. (This
// works around CoreFoundation's behaviour, as sshtoggled's start over does. cfprefsd's files are no answer: it writes a change there only seconds
// later.)
#ifndef MSBD_CHARGE_PREFSD_SIM   // (tools/chargejob-sim.h plays cfprefsd)
static NSString *PrefsDaemonSignature(void) {   // every running cfprefsd as "pid@start/uid", sorted (sshtoggled's own); nil when the process list cannot be read
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || len == 0) return nil;
    len += 32 * sizeof(struct kinfo_proc);   // (room for processes started in between)
    struct kinfo_proc *procs = malloc(len);
    if (!procs) return nil;
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    BOOL ok = sysctl(mib, 3, procs, &len, NULL, 0) == 0;
    if (ok) for (size_t i = 0; i < len / sizeof(struct kinfo_proc); i++) {
        if (strcmp(procs[i].kp_proc.p_comm, "cfprefsd") != 0) continue;
        [found addObject:[NSString stringWithFormat:@"%d@%ld/%u", procs[i].kp_proc.p_pid, (long)procs[i].kp_proc.p_starttime.tv_sec, procs[i].kp_eproc.e_pcred.p_ruid]];
    }
    free(procs);
    if (!ok) return nil;
    [found sortUsingSelector:@selector(compare:)];
    return [found componentsJoinedByString:@","];
}
#else
static NSString *PrefsDaemonSignature(void);
#endif
// (Review of the M2 fix: the job noted the cfprefsd processes once, before its first read, and took any later difference for a restart. A
//  cfprefsd that only appears -- mobile's own, started after the job at boot -- made the copy old for the job's whole life: a process started
//  at every look. And with none listed before the first read (none running yet, or no process list) nothing was noted until a later read, which
//  then took a cfprefsd started over in between for the copy's own: the restart was never seen.)
// The copy is live while every cfprefsd it may belong to still runs: the ones listed before the job's first read and after each of its reads
// (one a read starts is listed after it). One of them gone (ended, or started over: a new pid) makes it old; one that only appears is added, as
// it may serve a later read. When that cannot be known -- nothing listed before the first read, or no process list after a read -- the copy
// counts as old: that costs a short process per look, a copy taken for live when it is old leaves charging at the wrong level.
static BOOL gIsJob;                 // (this process is the job; a command -- --status, --settings -- is a fresh process: its copy is new)
static NSMutableSet<NSString *> *gPrefsDaemons;   // the cfprefsd processes the job's copy may belong to, as "pid@start/uid" (nil: no read yet)
static BOOL gPrefsCopyOld;          // one of them is gone (or that could not be known): the copy here is old for good
static NSSet<NSString *> *PrefsDaemonSet(NSString *list) { return list.length ? [NSSet setWithArray:[list componentsSeparatedByString:@","]] : [NSSet set]; }
static void PrefsCopyIsOld(NSString *why) {
    gPrefsCopyOld = YES;
    Log(@"%@: the settings are read by a fresh process from now on (this one's copy is not refreshed any more)", why);
}
// Before a read: is the copy old? The job's first read lists the cfprefsd processes first (one that starts over during the read is gone after it).
static BOOL PrefsCopyOld(void) {
    if (gPrefsCopyOld || !gIsJob || gPrefsDaemons) return gPrefsCopyOld;
    NSString *before = PrefsDaemonSignature();
    if (before.length) gPrefsDaemons = [PrefsDaemonSet(before) mutableCopy];
    else PrefsCopyIsOld([NSString stringWithFormat:@"no cfprefsd could be listed before the job's first read (%@)", before ? @"none running" : @"no process list"]);
    return gPrefsCopyOld;
}
// After a read here: the cfprefsd processes listed again. YES: the copy is old (now or before): the read is done again by a fresh process.
static BOOL PrefsGoneAfterRead(void) {
    if (gPrefsCopyOld || !gIsJob) return gPrefsCopyOld;
    NSString *now = PrefsDaemonSignature();
    NSSet<NSString *> *running = PrefsDaemonSet(now);
    if (now && [gPrefsDaemons isSubsetOfSet:running]) { [gPrefsDaemons unionSet:running]; return NO; }
    if (!now) PrefsCopyIsOld(@"no process list after a read of the job's (a cfprefsd it started is not known)");
    else PrefsCopyIsOld([NSString stringWithFormat:@"cfprefsd started over since the job began (%@ -> %@)",
                         [[gPrefsDaemons.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","], now.length ? now : @"none running"]);
    return YES;
}
// The settings as a fresh process of the job's own reads them (msbdcharge --settings: one line), waited for 5 s at most (looked at every 10 ms:
// it takes some milliseconds); one that hangs is killed. NO: no answer.
static BOOL SettingsFromFreshProcess(ChargeSettings *out) {
    char path[PATH_MAX]; uint32_t size = sizeof path;
    if (_NSGetExecutablePath(path, &size) != 0) snprintf(path, sizeof path, "%s", "/var/jb/usr/libexec/msbdcharge");
    int p[2];
    if (pipe(p) != 0) return NO;
    fcntl(p[0], F_SETFD, FD_CLOEXEC); fcntl(p[1], F_SETFD, FD_CLOEXEC);
    posix_spawn_file_actions_t fa; posix_spawnattr_t at;
    posix_spawn_file_actions_init(&fa); posix_spawnattr_init(&at);
    posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_adddup2(&fa, p[1], 1);
    posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
    posix_spawnattr_setflags(&at, POSIX_SPAWN_CLOEXEC_DEFAULT);   // (nothing else of the job's is handed down)
    char *argv[] = { (char *)"msbdcharge", (char *)"--settings", NULL };
    pid_t pid = 0;
    int r = posix_spawn(&pid, path, &fa, &at, argv, environ);
    if (r != 0 && strcmp(path, "/var/jb/usr/libexec/msbdcharge") != 0)
        r = posix_spawn(&pid, "/var/jb/usr/libexec/msbdcharge", &fa, &at, argv, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    close(p[1]);
    if (r != 0) { close(p[0]); return NO; }
    int st = -1, ended = 0;
    for (int i = 0; i < 500 && !ended; i++) {
        pid_t w = waitpid(pid, &st, WNOHANG);
        if (w == pid) ended = 1;
        else if (w < 0 && errno != EINTR) break;
        else usleep(10000);
    }
    if (!ended) {
        kill(pid, SIGKILL);
        for (int i = 0; i < 20 && waitpid(pid, &st, WNOHANG) == 0; i++) usleep(100000);   // (reaped once it is gone)
    }
    char line[128] = "";   // (its one line is in the pipe once it has ended)
    ssize_t n = ended && WIFEXITED(st) && WEXITSTATUS(st) == 0 ? read(p[0], line, sizeof line - 1) : -1;
    close(p[0]);
    int l = -1, c = -1, a = -1, m = -1;
    if (n <= 0 || sscanf(line, "msbdcharge-settings %d %d %d %d", &l, &c, &a, &m) != 4 || l < 1 || l > kMSBDChargeLimitOff || ((c | a | m) & ~1)) return NO;
    *out = (ChargeSettings){ l, c, a, m };
    return YES;
}
// The settings now: read here while the copy is live, then by a fresh process (no answer: the last ones it gave, else this copy).
static ChargeSettings gFresh;
static BOOL gFreshGot, gFreshFailing;
static ChargeSettings SettingsRead(BOOL gate) {
    if (!PrefsCopyOld()) {
        ChargeSettings here = SettingsHere(gate);
        if (!PrefsGoneAfterRead()) return here;   // (else a cfprefsd of the copy's went before this read or during it: read anew below)
    }
    ChargeSettings s;
    if (SettingsFromFreshProcess(&s)) {
        if (gFreshFailing) { gFreshFailing = NO; Log(@"the settings are read by a fresh process again"); }
        gFresh = s; gFreshGot = YES;
        return s;
    }
    if (!gFreshFailing) {
        gFreshFailing = YES;
        Log(@"the settings could not be read by a fresh process: %@ (tried again at each look)", gFreshGot ? @"the last ones it read are used" : @"this process's own copy is used");
    }
    return gFreshGot ? gFresh : SettingsHere(gate);
}
// The tweak meant to run (the root helper's TweakMeantToRun): SpringBoard's decision at its start when it has made one, else the switches as mobile.
static BOOL OffMarkerPresent(void) {
    struct stat st;
#ifdef MSBD_CHARGE_LOCK_SIM
    return lstat(kOffMarkerFile, &st) == 0 && S_ISREG(st.st_mode);
#else
    return lstat(kOffMarkerFile, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0;
#endif
}
static BOOL TweakMeantToRun(void) {
    if (access(kSafeModeFile, F_OK) == 0 || OffMarkerPresent()) return NO;
    uint64_t sb = MSBDGateReadState(MSBD_GATE_STATE);
    if (sb) return sb == 2;
    return SettingsRead(YES).meantToRun;
}

// ---- our own state across runs
static NSMutableDictionary *gState;
static void SaveState(void) {
    mkdir(kStateDir, 0755);
    [gState writeToFile:@kStateFile atomically:YES];
}
static double StateDouble(NSString *k) { return [gState[k] respondsToSelector:@selector(doubleValue)] ? [gState[k] doubleValue] : 0; }

// ---- the decision, applied
static int gPrev = kMSBDChargeAllow, gRunning = 1;
static double gIdleSince;   // (a start loop: idle since then, MSBDChargeLoopOver)
static double gActionSince, gLastPulse, gCutSeenSince, gFullSince, gLastLoggedFull;
static BOOL gHoldPulsed, gCutPulsed;           // the self-checks' one raise-and-let-go per episode (a second would not help: something else is the cause)
// Why iPad is not charging on the adapter (1.8.8.1 BATTWHY, common/ChargeWhy.h), published with the state for Settings' footer: how long the
// battery has not charged with the cable in and no adapter cut, how long it has given 100 mA or more then, when the job's own hold or cut last
// ended (MSBDBattWhyClock, as the battery menu keeps it), and the reason the log last said.
static MSBDBattWhyClock gWhyClock;
static int gWhyLogged;
static double gNoChargeSince;
static BOOL gStayAwakePaused;
// The hold and the cut checked against the battery (common/ChargeLimit.h MSBDChargeLeverCheck), [0] the hold, [1] the cut: when it went up, since
// when charge has gone in while it is up (this stretch; 0: none now), when it was raised again in this stretch (0: not yet), the level when the
// stretch began, the last look at it (0: not up then), and when it was raised again in this plug-in (the last MSBD_CHARGE_LEVER_RAISES times: those
// of the last 6 hours count, MSBDChargeLeverRaisesSince; the oldest slot taken for the next). Given up for the plug-in:
static double gLeverUp[2], gLeverIn[2], gLeverAgain[2], gLeverLook[2], gLeverRaiseAt[2][MSBD_CHARGE_LEVER_RAISES];
static int gLeverSoc[2];
static BOOL gHoldIgnored, gCutIgnored;
// In this plug-in: the hold was seen to take (MSBDChargeHoldSeenTaking: a give-up after it is for the plug-in only); a hold remembered as not
// taking with this adapter is tried again (MSBDChargeIn holdRetried)
static BOOL gHoldTook, gHoldRetried;
// This job's own build: the UUID the linker gave its executable (another build of msbdcharge, another UUID); "?" when it cannot be read.
static NSString *HelperBuild(void) {
    static NSString *build;
    if (build) return build;
    // (the job's own executable: _mh_execute_header. Image 0 of dyld's list is not it on the iPad -- c02 and c03, two builds, read the same
    //  build there, so a hold remembered as not taking stayed remembered for a new build, A12Z 10 Nov)
    extern const struct mach_header_64 _mh_execute_header;
    const struct mach_header_64 *h = &_mh_execute_header;
    const uint8_t *p = h && h->magic == MH_MAGIC_64 ? (const uint8_t *)(h + 1) : NULL;
    for (uint32_t i = 0; p && i < h->ncmds && !build; i++) {
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command)) {
            const uint8_t *u = ((const struct uuid_command *)lc)->uuid;
            NSMutableString *s = [NSMutableString string];
            for (int j = 0; j < 16; j++) [s appendFormat:@"%02x", u[j]];
            build = s;
        }
        p += lc->cmdsize;
    }
    return build ?: (build = @"?");
}
// What a hold that did not take is remembered for (common/ChargeLimit.h MSBDChargeHoldKnownIgnored): this build of the job (a later one may hold
// where this one could not: another lever for 18.5), the iPadOS build, the adapter (its kind and name: USB-C PD chargers share both, so "another
// adapter" here is a brick against a PD charger, not one PD charger against another).
static NSString *HoldKey(NSDictionary *b) {
    char build[32] = ""; size_t n = sizeof build - 1;
    if (sysctlbyname("kern.osversion", build, &n, NULL, 0) != 0) build[0] = 0;
    NSDictionary *ad = Dict(b[@"AdapterDetails"]);
    // (and the hold this iPad uses: one remembered as not taking with powerd's ChargeInhibit never stands for iPadOS's own charge limit)
    // (275: and one remembered with powerd's hold never stands for the SMC's own charge inhibit: "|chte")
    return [NSString stringWithFormat:@"%@%@|%s|%llx|%@", HelperBuild(), gSoc ? @"|soc" : gSmcHold ? @"|chte" : @"", build, (unsigned long long)AdapterNow(b).familyCode,
            [ad[@"Description"] isKindOfClass:[NSString class]] ? ad[@"Description"] : @""];
}
static int gAdapterLevel = -1;                 // Run on Power Adapter: the level this plug-in holds (where the battery was when the cable went in or
                                               // the option was switched on; -1: not on, or not on power)
static double gPlugOutSince;                   // 251: when the cable was first read out (0: in), and the adapter at the last look that read it in
static MSBDChargeAdapter gPlugOutAdapter;      // (common/ChargeLimit.h MSBDChargePlugInOver: the plug-in's own memory ends with it, not at a blip)
static MSBDChargeAdapter gCutAdapter;          // the adapter when our cut went up
static double gCutStarted, gCutEndedOut;       // when our last cut went up; when one ended because the cable read as out
static BOOL gCutMisread;                       // a cut ended as "cable out" but the cable read in right after: no new cut until it really comes out
static MSBDChargeSmcTrust gSmcTrust;           // 304: whether the SMC's AC-W follows the cable here (common/ChargeLimit.h MSBDChargeSmcTrustStep)
static int gSmcPort = -2;                      // ... AC-W at the last look that read it (-2: none read)
static BOOL gSmcOutSaid, gSmcDoubtSaid;        // (said once: per cut; per run)
static BOOL gAwakeRefusedSaid;                 // (said once while it lasts: no stay-awake on the battery, MSBDChargeAwakeOnBattery)
static void SmcWatch(BOOL on);                 // (the SMC looked at every 10 s while the cut is up: below Evaluate)
// 1.8.9.8 (179): the power source gone and back (common/ChargeLimit.h MSBDChargeBlipStep), and the mark for one that does it again and again
static MSBDChargeBlips gBlips;
static MSBDChargeAdapter gBlipAwayRead;        // what the battery service said while it was away (the log)
static NSString *gBlipAwayBy;                  // the look that first saw it away (218b: the log says what saw an unplug, and when)
static void BattServiceWatch(BOOL on);         // (218b: the battery service's own notes while our cut is up; below Evaluate)
static BOOL gUnstable, gUnstableLetGo;         // the source marked unstable for this plug-in; its cut reached the floor and let go
static MSBDChargeAdapter gUnstableAdapter;     // the adapter it was marked with
static double gUnstableOutSince, gUnstableSteadySince;   // marked, and the cable out since (0: in); steady on the adapter without our cut since
static uint64_t gPublished = UINT64_MAX;
static dispatch_source_t gTimer;
static int gTimerFast = -1;
static void SetTimer(int fast) {   // every minute on power with a limit on, else every 15 minutes (the power-source notification brings the rest)
    if (!gTimer || fast == gTimerFast) return;
    gTimerFast = fast;
    uint64_t every = (fast ? 60 : 900) * NSEC_PER_SEC;
    dispatch_source_set_timer(gTimer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)every), every, every / 6);
}
static int gStateToken;
static NSString *const kActionNames[] = { @"charging allowed", @"on hold", @"coming down" };
static double gLeftoverSince;   // a hold or cut of an earlier job first seen with powerd (0: none now)
static double gLeftoverInWaySince;   // ... first seen in the way (MSBDChargeLeftoverInTheWay; 0: not in the way now)
static const char *gLeftoverWhy;     // why it was last not cleared (said once per reason)
// powerd started over (by the job for a leftover, or by the Sleep Guard): it knows none of the job's assertions, and the battery keeps the hold or
// cut they set, so a death of the job now would leave it there with nobody to let go of it. Each of ours raised anew at once (the new one first:
// a cut or hold never blinks off), and the self-checks may raise and let go again.
static void PowerdStartedOver(void) {
    // (iPadOS's charge limit: powerd archives its policies per boot session, so ours may still be there. Once the new powerd answers, set again on
    //  its own token; a new policy only if powerd does not take that one, the old token kept until it is removed: SocHoldOn, SocRemoveLeftovers)
    if (gSocToken) { SocWaitPowerd(); SocHoldOn(gSocWant, YES); }
    RaiseAgainAfter(&gHold, @"ChargeInhibit", @"MacStatusBar&Dock Charge Limit (on hold)");
    RaiseAgainAfter(&gDown, @"DisableInflow", @"MacStatusBar&Dock Charge Limit (coming down to the limit)");
    Lower(&gAwakeNext);
    RaiseAgainAfter(&gAwake, @"PreventUserIdleSystemSleep", AwakeName(gAwakeSlot)); gAwakeSince = MSBDSteadyNow();
    gHoldPulsed = gCutPulsed = NO; gLastPulse = 0; gLastRefresh = gAwakeSince; gNoAnswer = 0;
}

static void Publish(uint64_t w) {
    if (w == gPublished) return;
    gPublished = w;
    if (!gStateToken && notify_register_check(MSBD_CHARGE_STATE, &gStateToken) != NOTIFY_STATUS_OK) { gStateToken = 0; return; }
    notify_set_state(gStateToken, w);
    notify_post(MSBD_CHARGE_STATE);
}

// ---- told to stop (msbdcharge --stop: the package's prerm, right before its launchctl unload)
// Dopamine's launchctl unload ended the job without a SIGTERM it sees (launchd took it for a job that tracks transactions and had none open: such
// a job gets SIGKILL at once; its plist has transactions off now, so a stop sends SIGTERM first, but the prerm stopping it can be an older
// package's), so whatever it still held was left to powerd to let go at its death -- and
// powerd does not always: the M1 kept three "Charge Limit (on hold)" holds after the jobs that raised them were gone (5-7 Nov), listed under
// dead pids with other programs' names (dasd, backboardd: pids it still had a record of from a process before ours, whose end it had already
// seen), and with the job removed charging stayed off until a reboot (regression-1.8.2-m1.md F3). So the prerm asks first: the job lets go of
// its hold (the PMU key too), its cut (SpringBoard told, as always) and its stay-awake itself, publishes "no job" -- what --stop waits for --
// and raises nothing until it is stopped (common/ChargeLimit.h MSBDChargeStopping).
static double gStopAsked;
static void LetGoForStop(BOOL first) {
    double now = MSBDSteadyNow();
    if (first) gStopAsked = now;
    if (gPMU) SetPredictiveInhibit(NO);
    SocHoldOff();
    if (gChteOn) SmcHoldSet(NO);
    gPCIOn = NO; Lower(&gHold); CutOff(now); StayAwakeOff(); BattServiceWatch(NO);
    gNoChargeSince = 0; gStayAwakePaused = NO;
    gPrev = kMSBDChargeAllow;
    Publish(0);
    if (first) Log(@"letting go of everything: the package stops the job (msbdcharge --stop)");
}

// What the battery service says about why it does not charge (common/ChargeWhy.h MSBDBattWhyIn), from the look's own reading: the battery menu
// reads the same keys from SpringBoard. iPadOS's Optimized Battery Charging is not read here (false on all four iPads: PowerUI's unsupported
// manager on iPad; the menu reads it).
static MSBDBattWhyIn WhyIn(NSDictionary *b, int onAdapter) {
    NSDictionary *cd = Dict(b[@"ChargerData"]);
    id ncr = cd[@"NotChargingReason"], inhibit = cd[@"ChargerInhibitReason"];
    MSBDBattWhyIn in = { .onAdapter = onAdapter, .charging = Int(b, @"IsCharging"), .ampKnown = [b[@"Amperage"] isKindOfClass:[NSNumber class]], .amp = Int(b, @"Amperage"),
                         .full = Int(b, @"FullyCharged"), .soc = BatterySoc(b), .ext = Int(b, @"ExternalConnected"), .raw = Int(b, @"AppleRawExternalConnected"),
                         .watts = (int)AdapterNow(b).watts, .ncrKnown = [ncr isKindOfClass:[NSNumber class]], .ncr = [ncr isKindOfClass:[NSNumber class]] ? [ncr unsignedLongLongValue] : 0,
                         .inhibit = [inhibit isKindOfClass:[NSNumber class]] ? [inhibit longLongValue] : -1, .tempKnown = [b[@"Temperature"] isKindOfClass:[NSNumber class]],
                         .tempCC = Int(b, @"Temperature"), .pmu = gPMU, .obc = -1 };
    return in;
}

static NSDictionary *gPrefetchedBatteryProps;
static MSBDChargePowerSnap gLastPowerSnap;
static double gLastEvalAt;
static MSBDChargePowerSnap PowerSnapFrom(NSDictionary *b) {
    if (!b) return (MSBDChargePowerSnap){0};
    NSDictionary *cd = Dict(b[@"ChargerData"]);
    id ncr = cd[@"NotChargingReason"], inhibit = cd[@"ChargerInhibitReason"];
    int isCharging = Int(b, @"IsCharging") == 1, amp = Int(b, @"Amperage");
    BOOL ampRead = [b[@"Amperage"] respondsToSelector:@selector(intValue)];
    BOOL tempKnown = [b[@"Temperature"] isKindOfClass:[NSNumber class]];
    MSBDChargePowerSnap s = {
        .valid = 1, .soc = BatterySoc(b), .raw = Int(b, @"AppleRawExternalConnected") == 1,
        .ext = Int(b, @"ExternalConnected") == 1, .isCharging = isCharging, .full = Int(b, @"FullyCharged") == 1,
        .chargeIn = (ampRead && amp > 100) || isCharging ? 1 : ampRead ? 0 : -1,
        .draining = ampRead ? (amp <= MSBD_WHY_DRAIN_MA ? 1 : 0) : -1, .cutShown = CutShown(b) != 0,
        .ncrKnown = [ncr isKindOfClass:[NSNumber class]], .ncr = [ncr isKindOfClass:[NSNumber class]] ? [ncr unsignedLongLongValue] : 0,
        .inhibit = [inhibit isKindOfClass:[NSNumber class]] ? [inhibit longLongValue] : -1,
        .tempBand = MSBDChargeTempBand(tempKnown, Int(b, @"Temperature")),
        .positiveAmp = gWhyClock.ours ? 0 : (ampRead ? (amp > 0 ? 1 : 0) : -1), .adapter = AdapterNow(b)
    };
    return s;
}
static int PowerTimedDue(double now) {
    if (MSBDChargeStopping(gStopAsked, now) || MSBDChargeThresholdCrossed(gStopAsked, MSBD_CHARGE_STOP_SECONDS, gLastEvalAt, now)) return 1;
    if (gBlips.graced && MSBDChargeThresholdCrossed(gBlips.awaySince, MSBD_CHARGE_BLIP_GRACE, gLastEvalAt, now)) return 1;   // (the blip grace over)
    if (MSBDChargeThresholdCrossed(gOwnCutEnded, 30.0, gLastEvalAt, now) || MSBDChargeThresholdCrossed(gOwnCutEnded, 60.0, gLastEvalAt, now)) return 1;
    if (MSBDChargeThresholdCrossed(gCutSeenSince, 60.0, gLastEvalAt, now) || MSBDChargeThresholdCrossed(gLeftoverInWaySince, 60.0, gLastEvalAt, now)) return 1;
    if (MSBDChargeThresholdCrossed(gActionSince, 180.0, gLastEvalAt, now)) return 1;
    for (int k = 0; k < 2; k++) {
        if (MSBDChargeThresholdCrossed(gLeverUp[k], 120.0, gLastEvalAt, now) ||
            MSBDChargeThresholdCrossed(gLeverIn[k], 120.0, gLastEvalAt, now) ||
            MSBDChargeThresholdCrossed(gLeverAgain[k], 120.0, gLastEvalAt, now)) return 1;
    }
    if (!gWhyClock.ours) {
        if (MSBDChargeThresholdCrossed(gWhyClock.oursEndedAt, MSBD_WHY_WAIT, gLastEvalAt, now)) return 1;
        if (!MSBDBattWhyOursEnded(gWhyClock.oursEndedAt, now) &&
            (MSBDChargeThresholdCrossed(gWhyClock.notChargingSince, MSBD_WHY_WAIT, gLastEvalAt, now) ||
             MSBDChargeThresholdCrossed(gWhyClock.drainingSince, MSBD_WHY_WAIT, gLastEvalAt, now))) return 1;
    }
    if (gUnstable && gUnstableSteadySince > 0 && MSBDChargeThresholdCrossed(gUnstableSteadySince, MSBD_CHARGE_UNSTABLE_STEADY, gLastEvalAt, now)) return 1;
    if (gNoChargeSince > 0 && MSBDChargeThresholdCrossed(gNoChargeSince, MSBD_WHY_WAIT, gLastEvalAt, now)) return 1;
    return 0;
}

static void Evaluate(NSString *why) { @autoreleasepool {   // (run-loop callbacks have no pool of their own, and the job runs for weeks)
    NSDictionary *b = gPrefetchedBatteryProps ?: BatteryProps();
    gPrefetchedBatteryProps = nil;
    double now = MSBDSteadyNow();
    gLastPowerSnap = PowerSnapFrom(b);
    gLastEvalAt = now;
    if (MSBDChargeStopping(gStopAsked, now)) { LetGoForStop(NO); return; }   // (about to be stopped: nothing raised again)
    if (gStopAsked > 0) { gStopAsked = 0; Log(@"still running 2 minutes after --stop (the package step failed?): back at work"); }
    if (!gRunning && MSBDChargeLoopOver(gIdleSince, now)) { gRunning = 1; gIdleSince = 0; Log(@"an hour without another start: back at work"); }
    if (!b) { SetTimer(1); HoldOff(); gNoChargeSince = 0; gStayAwakePaused = NO; CutOff(now); StayAwakeOff(); BattServiceWatch(NO); Publish(0); return; }
    int soc = BatterySoc(b), isCharging = Int(b, @"IsCharging") == 1, full = Int(b, @"FullyCharged") == 1, amp = Int(b, @"Amperage");
    int raw = Int(b, @"AppleRawExternalConnected") == 1;
    // On the cable: the raw reading -- except while our cut is up, and for 30 s after we let it go (the SMC iPads read the cable as out until
    // they settle, ~10 s on the A12Z): then in while the adapter is the one seen when the cut went up (common/ChargeLimit.h).
    BOOL ourCut = (gDown && gPrev == kMSBDChargeDown) || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30);
    MSBDChargeAdapter adapter = AdapterNow(b);
    int plugged = MSBDChargePlugged(raw, ourCut, gCutAdapter, adapter);
    // 304: the SMC's own word on the adapter (AC-W) where it has followed the cable in this run (MSBDChargeSmcTrustStep), read on the SMC iPads
    // while the cable reads in or our cut is up: under the cut its "no adapter" is the cable out, whatever the battery service still reads of the
    // plug-in's adapter (the M2 on 16.6 read it for 50 minutes after the cable came out: MSBDChargePluggedUnderCut)
    int smcPort = !gPMU && gBattery && (raw || ourCut) ? SmcAdapterPort() : -2;
    int smcTrustWas = gSmcTrust.trust, smcStrikesWas = gSmcTrust.strikes;
    MSBDChargeSmcTrustStep(&gSmcTrust, raw, ourCut, CutShown(b), gDown != 0, smcPort, now);
    if ((gSmcTrust.strikes > smcStrikesWas && !gSmcDoubtSaid) || (gSmcTrust.trust == 2 && smcTrustWas != 2)) {
        gSmcDoubtSaid = YES;
        Log(@"the SMC's AC-W reads no adapter with the cable in (%d): its word on the cable is %@", smcPort,
            gSmcTrust.trust == 2 ? @"not used in this run (twice in a row, 10 s or more apart)" :
            gSmcTrust.trust == 1 ? @"still used (once: an adapter settling?; twice in a row and it is not used in this run)" : @"not used until it reads an adapter with the cable in");
    }
    if (smcPort >= -1) gSmcPort = smcPort;
    int smcSays = MSBDChargeSmcSays(&gSmcTrust, smcPort);
    if (smcSays == 1) gSmcOutSaid = NO;
    if (plugged && !MSBDChargePluggedUnderCut(plugged, raw, ourCut, smcSays)) {   // (315: only a cable read in that the SMC takes out)
        if (!gSmcOutSaid) {
            gSmcOutSaid = YES;
            Log(@"the SMC reads no adapter (AC-W %d) while the battery service still reads the plug-in's (%lld W, kind %llx) under our cut: the cable counts as out",
                smcPort, adapter.watts, (unsigned long long)adapter.familyCode);
        }
        plugged = 0;
    }
    int pluggedRead = plugged;   // (251: the cable as read, before the blip grace below)
    // The power source gone and back (common/ChargeLimit.h MSBDChargeBlipStep, 1.8.9.8): while our cut or hold is up, the adapter gone counts as
    // in for MSBD_CHARGE_BLIP_GRACE (looked at again when it ends) -- nothing let go, no new plug-in; the same adapter back by then is a blip, and
    // the cable is out only once the grace has passed with no adapter, or another adapter is in. (It took the place of 1.8.6's 15 s for iPadOS's
    // charge limit alone: an 18.5 iPad under it read the cable as out for a moment, 10 Nov; on 9 Dec an under-powered hub's drop during the cut
    // was taken for the cable coming out.) Counted in every state: the self-check, and the mark of a source that does it again and again.
    BOOL oursUp = gPrev == kMSBDChargeDown || gPrev == kMSBDChargeHold;
    int blip = MSBDChargeBlipStep(&gBlips, plugged, oursUp, adapter, now);
    if (gBlips.awaySince == now) { gBlipAwayRead = adapter; gBlipAwayBy = why ?: @"check"; }
    if (blip == kMSBDBlipAway) {
        if (gBlips.awaySince == now)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((MSBD_CHARGE_BLIP_GRACE + 1) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Evaluate(@"power source away"); });
        plugged = 1;
    } else if (blip == kMSBDBlipBack) {
        Log(@"power blip %d (the adapter away %.0f s, read as %lld W, kind %llx meanwhile; seen away by: %@)%@", gBlips.count, gBlips.away, gBlipAwayRead.watts,
            (unsigned long long)gBlipAwayRead.familyCode, gBlipAwayBy ?: @"check", gPrev == kMSBDChargeDown ? @": the cut kept" : gPrev == kMSBDChargeHold ? @": the hold kept" : @"");
        // (the hub's return before iPadOS shows the cut again -- ~20 s on 9 Dec -- lets iPad draw meanwhile: the cut raised anew, the new one first,
        //  so it never blinks off)
        if (gPrev == kMSBDChargeDown && gDown && !CutShown(b)) {
            RaiseAgainAfter(&gDown, @"DisableInflow", @"MacStatusBar&Dock Charge Limit (coming down to the limit)");
            Log(@"  ... the cut does not show yet after it: raised again");
        }
    } else if (blip == kMSBDBlipOut) {
        // (218b: from when, and seen away by which look -- the battery service's note at the unplug, iPadOS's power note, or the minute's check)
        char from[16] = ""; time_t away = (time_t)gBlips.awaySince; struct tm tm; localtime_r(&away, &tm); strftime(from, sizeof from, "%H:%M:%S", &tm);
        Log(@"the cable came out (%@; seen away by: %@; adapter %lld W, kind %llx before, %lld W, kind %llx now)", plugged ? @"another adapter came in" :
            [NSString stringWithFormat:@"no adapter for %.0f s from %s", MSBD_CHARGE_BLIP_GRACE, from], gBlipAwayBy ?: @"check",
            gBlips.before.watts, (unsigned long long)gBlips.before.familyCode, adapter.watts, (unsigned long long)adapter.familyCode);
        if (plugged) { plugged = 0; dispatch_async(dispatch_get_main_queue(), ^{ Evaluate(@"another adapter"); }); }   // (out first: then the new plug-in)
    }
    // A source that goes away and comes back again and again (MSBDChargeSourceUnstable): marked for this plug-in, with the adapter it is seen with
    // (MSBDChargeUnstableKept: gone with another adapter, out for 2 minutes, a day without a blip, or 30 steady minutes on the adapter without our cut)
    if (blip == kMSBDBlipBack && !gUnstable && MSBDChargeSourceUnstable(&gBlips, now)) {
        gUnstable = YES; gUnstableLetGo = NO; gUnstableAdapter = adapter; gUnstableOutSince = gUnstableSteadySince = 0;
        Log(@"the power source is unstable: %d blips in 10 minutes (adapter %lld W, kind %llx): %@", MSBDChargeBlipsWithin(&gBlips, now, MSBD_CHARGE_UNSTABLE_WINDOW),
            adapter.watts, (unsigned long long)adapter.familyCode, @"at or above the limit the battery is used instead of a hold (the cut keeps it quiet), down to the floor");
    }
    if (gUnstable && blip != kMSBDBlipAway) {   // (in the grace the adapter read is the source away -- 3 W, kind 0 -- or one under our cut: not a look)
        if (!plugged && !gUnstableOutSince) gUnstableOutSince = now;
        double sinceBlip = MSBDChargeSinceLastBlip(&gBlips, now);
        if (!MSBDChargeUnstableKept(gUnstableAdapter, sinceBlip >= 0 ? now - sinceBlip : 0, plugged, adapter, gUnstableOutSince, now)) {
            Log(@"the power source is no longer marked unstable (%@)", sinceBlip < 0 || sinceBlip > MSBD_CHARGE_UNSTABLE_KEEP ? @"no blip for a day" :
                gUnstableOutSince > 0 && now - gUnstableOutSince > MSBD_CHARGE_UNSTABLE_OUT ? @"the cable out for 2 minutes" : @"another adapter");
            gUnstable = gUnstableLetGo = NO; gUnstableOutSince = gUnstableSteadySince = 0;
        } else {
            if (plugged) gUnstableOutSince = 0;
            if (MSBDChargeUnstableSteadyStep(&gUnstableSteadySince, plugged, ourCut, blip == kMSBDBlipNone, now)) {
                Log(@"the power source is no longer marked unstable (steady on the adapter for 30 minutes)");
                gUnstable = gUnstableLetGo = NO; gUnstableOutSince = gUnstableSteadySince = 0;
            }
        }
    }
    // 251: the plug-in over (common/ChargeLimit.h MSBDChargePlugInOver): out for longer than the blip grace, or another adapter in. What belongs to
    // the plug-in (below: what did not take, what the hold was seen to do, Charge to Full Now, Run on Power Adapter's level) ends then, not at a
    // look that falls in a drop of the source while nothing of ours is up (the cable read out for those 2-7 s). Timed from the cable as read, the
    // grace or not: an unplug of 21-60 s during our hold that no look saw end its grace is a new plug-in at the look that sees the cable back.
    if (!pluggedRead && gPlugOutSince <= 0) { gPlugOutSince = gBlips.awaySince > 0 && gBlips.awaySince <= now ? gBlips.awaySince : now; gPlugOutAdapter = gBlips.before; }
    BOOL plugInOver = blip == kMSBDBlipOut || MSBDChargePlugInOver(pluggedRead, gPlugOutSince, now, gPlugOutAdapter, adapter);
    if (pluggedRead) gPlugOutSince = 0;
    if (ourCut && !plugged) {
        // (304: the SMC's no adapter is the cable out for real: the same adapter back later is a plug-in, never "read as out but is in")
        gCutEndedOut = smcSays == 0 ? 0 : now;
        Log(@"the cable came out during the cut (adapter %lld W, kind %llx -> %lld W, kind %llx%@)", gCutAdapter.watts, (unsigned long long)gCutAdapter.familyCode,
            adapter.watts, (unsigned long long)adapter.familyCode, smcSays == 0 ? @"; the SMC: no adapter" : @"");
    }
    if (!ourCut && raw && gCutEndedOut > 0) {
        // (1.8.9.8: not for an unstable source -- its own rule cuts -- nor for another adapter: a real unplug and plug-in)
        if (now - gCutEndedOut < 180 && !gUnstable && (gCutAdapter.watts <= 0 || MSBDChargeSameAdapter(gCutAdapter, adapter))) {
            gCutMisread = YES; Log(@"the cable read as out during the cut but is in: no new cut until it comes out");
        }
        gCutEndedOut = 0;
    }
    if (!raw && !gDown && gCutMisread && !CutShown(b)) gCutMisread = NO;   // (really out: no cut of any kind up)
    if (plugInOver && (gHoldIgnored || gCutIgnored)) {   // (what did not take is tried again at the next plug-in: another adapter, another level)
        gHoldIgnored = gCutIgnored = NO; Log(@"cable out: the hold and the cut will be tried again at the next plug-in");
    }
    if (plugInOver) { gHoldTook = gHoldRetried = NO; memset(gLeverRaiseAt, 0, sizeof gLeverRaiseAt); }   // (the plug-in's own: what it saw of the hold)
    ChargeSettings cs = SettingsRead(NO);   // (once per look: after a cfprefsd restart each read is a process of its own)
    BOOL comeDown = cs.comeDown;
    int limit = cs.limit;
    BOOL limitOn = MSBDChargeLimitOn(limit), runOnAdapterSet = cs.runOnAdapter;
    // A hold given up (for this plug-in, and remembered: MSBDChargeHoldKnownIgnored) is tried again when a charge setting changes -- the Charge
    // Limit, coming down, Run on Power Adapter -- as compared with what the job last saw (kept in the state file across starts). Not at every note
    // of the tweak's settings: about 50 rows of Status Bar, Windows and Live Activities post the same one, and each would have taken the A12Z
    // down from 90 % again for hours only to fail at 80 %. (No record yet, a first start or an older build's state: kept as it is.)
    NSString *chargeSettings = [NSString stringWithFormat:@"%d|%d|%d", limit, comeDown, runOnAdapterSet];
    if (![gState[@"chargeSettings"] isEqual:chargeSettings]) {
        NSString *was = [gState[@"chargeSettings"] isKindOfClass:[NSString class]] ? gState[@"chargeSettings"] : nil;
        // A change made in Settings is planned again now, and may start a cut at once: the limit of one cut start per 30 minutes is against cuts
        // that come and go by themselves, not against the user's own change (17.5 load test, 10 Nov: Run on Power Adapter switched off at 98 %
        // with an 80 % limit stayed on hold, silently, until the job was restarted, because a cut had started 30 minutes before).
        if (was) {
            gCutStarted = 0; gHoldTook = NO; memset(gLeverRaiseAt[0], 0, sizeof gLeverRaiseAt[0]);
            Log(@"a charge setting changed (%@ -> %@, as limit|coming down|run on power adapter): planned again now", was, chargeSettings);
        }
        if (was && (gHoldIgnored || gState[@"holdIgnored"])) {
            gHoldIgnored = gHoldRetried = NO; [gState removeObjectForKey:@"holdIgnored"]; Log(@"a charge setting changed: the hold will be tried again");
        }
        gState[@"chargeSettings"] = chargeSettings; SaveState();
    }
    // A hold remembered as not taking with this adapter is not skipped: tried again in this plug-in when it is due, held where the battery is (no
    // cut, not kept awake: common/ChargeLimit.h MSBDChargeIn holdRetried) -- forgotten once it takes, given up and remembered anew where it does not.
    // (1.8.7.3-1.8.7.4 gave it up at every plug-in and start for 7 days, the hold never up again, so nothing could show it takes: GitHub issue #13.)
    NSDictionary *known = Dict(gState[@"holdIgnored"]);
    if (plugged && !gHoldIgnored && !gHoldRetried && known && MSBDChargeHoldKnownIgnored([known[@"key"] isKindOfClass:[NSString class]] ? [known[@"key"] UTF8String] : "",
                                                                         [known[@"at"] respondsToSelector:@selector(doubleValue)] ? [known[@"at"] doubleValue] : 0, HoldKey(b).UTF8String, now)) {
        gHoldRetried = YES;
        Log(@"the hold did not take with this adapter %.1f days ago: it is tried again in this plug-in once it is due (held where the battery is, under 95 %%: no cut, kept awake only for its check)",
            (now - [known[@"at"] doubleValue]) / 86400);
    }
    // full on power: remembered (the monthly full charge counts from it), and how long it has been full (the full charge's hour)
    // (251: the hour at full goes on through a drop of the source -- a look in it reads the cable out and FullyCharged may read 0 for a moment -- and
    //  starts over only when the level is under 100 % on the cable or the plug-in is over; a hub that drops every few minutes kept the monthly full
    //  charge at 100 % for as long as it dropped)
    if (plugged && soc >= 100 && full) {
        if (!gFullSince) gFullSince = now;
        if (now - gLastLoggedFull > 3600) { gState[@"lastFull"] = @(now); SaveState(); gLastLoggedFull = now; }
    } else if (plugInOver || (plugged && soc < 100)) gFullSince = 0;
    if (plugInOver && [gState[@"fullNow"] boolValue]) { [gState removeObjectForKey:@"fullNow"]; SaveState(); Log(@"Charge to Full Now ended (cable out)"); }
    BOOL calibrating = [gState[@"calibrating"] boolValue];
    if (calibrating && !comeDown) { calibrating = NO; [gState removeObjectForKey:@"calibrating"]; SaveState(); Log(@"monthly full charge: dropped (coming down is off)"); }
    if (!calibrating && plugged && MSBDChargeCalibrationDue(now, StateDouble(@"lastFull"), StateDouble(@"firstStart"), limitOn && comeDown)) {
        calibrating = YES; gState[@"calibrating"] = @YES; SaveState();
        Log(@"monthly full charge: due (last full %.0f days ago)", (now - MAX(StateDouble(@"lastFull"), StateDouble(@"firstStart"))) / 86400);
    }
    if (calibrating && MSBDChargeCalibrationDone(gFullSince, now)) {
        calibrating = NO; [gState removeObjectForKey:@"calibrating"]; gState[@"lastFull"] = @(now); SaveState(); Log(@"monthly full charge: done (an hour at 100 %%)");
    }
    // Run on Power Adapter: the level this plug-in holds, the limit the decision works to (never above the Charge Limit: above it, the limit's own
    // coming down; else no cut -- the level only goes down by a load the adapter cannot carry). The monthly full charge (only with a Charge Limit
    // and coming down on) leaves the battery full, so the level held becomes full: capped at the limit, it comes back down to the limit after it,
    // as Settings says ("then back to 80%", "up to 80%") -- not held at 100 % for the rest of the plug-in.
    // (251: the level kept through a blip -- MSBDChargePlugInOver -- and taken anew only at a new plug-in or when the option is switched on; under the
    //  floor, MSBD_CHARGE_ADAPTER_FLOOR, the battery is charged to the floor first, then held there)
    BOOL onAdapter = plugged && runOnAdapterSet;
    if (!runOnAdapterSet || plugInOver) gAdapterLevel = -1;
    if (onAdapter && gAdapterLevel < 0) {
        gAdapterLevel = soc;
        int at = MSBDChargeAdapterLimit(limit, 1, soc);
        if (soc >= 0 && soc < at) Log(@"Run on Power Adapter: the battery at %d %% while plugged in: charged to %d %% first, then held there", soc, at);
        else Log(@"Run on Power Adapter: the battery held at %d %% while plugged in", at);
    }
    if (onAdapter && calibrating && limitOn && gAdapterLevel < 100) {
        gAdapterLevel = 100; Log(@"Run on Power Adapter: the monthly full charge, then back down to the Charge Limit (%d %%)", limit);
    }
    int holdAt = MSBDChargeAdapterLimit(limit, onAdapter, gAdapterLevel);
    BOOL holdOn = MSBDChargeLimitOn(holdAt), comeDownTo = comeDown && holdAt == limit;
    // Charge going in: an Amperage reading over 100 mA, or the battery saying it charges (IsCharging 1: the A12Z under its ignored hold). None: an
    // Amperage reading of at most 100 mA, IsCharging not 1. No Amperage reading and IsCharging not 1: unknown, never "it takes" (common/
    // ChargeLimit.h MSBDChargeLeverCheck). Charge going in under our hold: its check is under way, the iPad kept awake for it (MSBDChargeIn holdChecked).
    BOOL ampRead = [b[@"Amperage"] respondsToSelector:@selector(intValue)];
    int chargeIn = (ampRead && amp > 100) || isCharging ? 1 : ampRead ? 0 : -1;
    MSBDChargeIn in = { holdAt, soc, plugged, [gState[@"fullNow"] boolValue] || calibrating, gPrev, gRunning && MSBDIsIPad() && TweakMeantToRun(),
                        MSBDChargeCutAllowed(now, gCutStarted, gCutMisread), comeDownTo, gHoldIgnored, gCutIgnored,
                        gPrev == kMSBDChargeHold && (gLeverIn[0] > 0 || (gLeverUp[0] > 0 && now - gLeverUp[0] < 120)), gHoldRetried,
                        gPrev == kMSBDChargeHold && chargeIn != 0, 0, gUnstable, gUnstableLetGo };
    MSBDChargeOut o = MSBDChargeDecide(in);
    if (o.action != gPrev) {
        Log(@"%@ (%@): battery %d %%, cable %d%@, limit %@%@%@, %@", kActionNames[o.action], why ?: @"check", soc, plugged, raw == plugged ? @"" : @" (read as out: our cut)",
            limitOn ? [NSString stringWithFormat:@"%d %%", limit] : @"off", limitOn && !comeDown ? @" (no coming down)" : @"",
            onAdapter ? [NSString stringWithFormat:@", Run on Power Adapter at %d %%", holdAt] : @"",
            gPMU ? @"PMU charger: PredictiveChargingInhibit" : gSoc ? @"SMC charger: iPadOS's charge limit" : gSmcHold ? @"SMC charger: CHTE" : @"SMC charger: ChargeInhibit");
        if (o.state == kMSBDChargeStateUnstable) Log(@"  ... the power source is unstable: the battery is used down to %d %%, then charging back to %d %% (held at the limit)", MSBDChargeUnstableFloor(holdAt), holdAt);
        gActionSince = now;
    }
    // iPadOS's charge limit holds at a level: the level held (the limit, Run on Power Adapter's), or where the battery is when that is lower
    // (the hold's band below the limit) -- set when the hold begins or its level changes, not after every reading under it
    if (gSoc && o.action == kMSBDChargeHold && (gPrev != kMSBDChargeHold || gSocWant < 0 || (gSocAt >= 0 && holdAt != gSocAt && soc >= holdAt)))
        gSocWant = soc >= holdAt ? holdAt : MAX(soc, 1);
    NSSet *held = gHold || gDown || gAwake || gAwakeNext ? PowerdHolds() : [NSSet set];
    BOOL hadLiveHold = (gHold && (!held || [held containsObject:@"ChargeInhibit"])) || gPCIOn || gSocToken != nil;
    BOOL hadLiveCut = gDown && (!held || [held containsObject:@"DisableInflow"]);
    BOOL wantCharge = limitOn || runOnAdapterSet;
    NSDictionary *cdEval = Dict(b[@"ChargerData"]);
    uint64_t evalNcr = [cdEval[@"NotChargingReason"] respondsToSelector:@selector(unsignedLongLongValue)] ? [cdEval[@"NotChargingReason"] unsignedLongLongValue] : 0;
    if (held) gNoAnswer = 0;
    else if (++gNoAnswer >= 2 && now - gLastRefresh >= 600) {   // (powerd started again: see RaiseAgainAfter)
        gLastRefresh = now; gNoAnswer = 0;
        Log(@"powerd does not answer for our assertions (started again?): each raised anew");
        RaiseAgainAfter(&gHold, @"ChargeInhibit", @"MacStatusBar&Dock Charge Limit (on hold)");
        RaiseAgainAfter(&gDown, @"DisableInflow", @"MacStatusBar&Dock Charge Limit (coming down to the limit)");
        Lower(&gAwakeNext);
        RaiseAgainAfter(&gAwake, @"PreventUserIdleSystemSleep", AwakeName(gAwakeSlot)); gAwakeSince = now;
    }
    if (gUnstable && !gUnstableLetGo && gPrev == kMSBDChargeDown && o.action != kMSBDChargeDown && plugged && comeDownTo && !gCutIgnored) {
        gUnstableLetGo = YES;
        Log(@"the power source is unstable and the battery is down to %d %% (the floor %d %%): the cut lets go, once; charging back to %d %% (held at the limit, no second cut)", soc,
            MSBDChargeUnstableFloor(holdAt), holdAt);
    }
    switch (o.action) {
        case kMSBDChargeHold: HoldOn(held); CutOff(now); break;   // (the hold first, then the cut let go: no moment of charging between)
        case kMSBDChargeDown:
            if (gDown && held && ![held containsObject:@"DisableInflow"]) { Log(@"powerd no longer holds our cut (restarted?): raised again"); Lower(&gDown); }
            if (!gDown) {
                if (gPrev != kMSBDChargeDown) {
                    gCutAdapter = adapter; gCutStarted = now; gSmcOutSaid = NO; gUnstableSteadySince = 0;
                    Log(@"adapter when the cut goes up: %lld W, kind %llx, ID %lld; the SMC's AC-W %@", adapter.watts, (unsigned long long)adapter.familyCode, adapter.adapterID,
                        smcPort < -1 ? @"not read" : [NSString stringWithFormat:@"%d (%@)", smcPort, gSmcTrust.trust != 1 ? @"not used: it has not read an adapter with the cable in" :
                                                      gSmcTrust.cutSeen ? @"it follows the cable: looked at during the cut" :
                                                      @"it follows the cable: looked at during the cut, used once it reads the adapter under it"]);
                }
                gDown = Raise(@"DisableInflow", @"MacStatusBar&Dock Charge Limit (coming down to the limit)");
            }
            HoldOff(); break;
        default: {
            BOOL wasHold = gHold != 0;
            HoldOff();
            if (wasHold && !gLastHoldOffReleased) hadLiveHold = NO;
            if (gDown) {
                notify_post(MSBD_CHARGE_CUT_ENDING);
                if (Lower(&gDown) && hadLiveCut) gOwnCutEnded = now;
            }
            if (gPMU && MSBDChargePMUHoldShown(Int(b, @"ChargingOverride"), evalNcr)) SetPredictiveInhibit(NO);
            break;
        }
    }
    // A hold or cut of ours that no job holds any more, cleared only while it visibly blocks what this job does with the cable in (common/
    // ChargeLimit.h MSBDChargeLeftoverInTheWay) and by the Sleep Guard's own rule (common/SleepGuard.h MSBDSGDecide): in the way for a minute, the
    // screen off, no live keep-awake assertion of another process (the restart drops those too), at most once in 30 minutes and 6 times a day (the
    // clears kept in the state file across starts). One that blocks nothing -- off the cable, or on a charger that ignores the hold -- stays.
    Leftovers lo = FindLeftovers();
    if (lo.hold || lo.cut) {
        if (!gLeftoverSince) { gLeftoverSince = now; Log(@"a hold or cut of an earlier job is still with powerd: %@", lo.what); }
    } else if (!lo.failed && gLeftoverSince) { gLeftoverSince = 0; Log(@"no hold or cut of an earlier job with powerd any more"); }
    BOOL inWay = MSBDChargeLeftoverInTheWay(lo.hold, lo.cut, o.action, raw, adapter.watts > 0 && adapter.familyCode != 0,
                                            Int(b, @"IsCharging") == 0 && amp <= 100, full, soc, CutShown(b)) != 0;
#if MSBD_CHARGE_WEAK_SLEEP_SHIPPED
    DM_FEATURE_MARK("charge-weak-adapter-sleep");
    {
        int stAwake = o.state == kMSBDChargeStateToFull && calibrating && ![gState[@"fullNow"] boolValue] ? kMSBDChargeStateMonthlyFull : o.state;
        BOOL oursNow = stAwake == kMSBDChargeStateOnHold || stAwake == kMSBDChargeStateComingDown || stAwake == kMSBDChargeStateUnstable;
        double oursEndedPreview = gWhyClock.ours && !oursNow ? now : gWhyClock.oursEndedAt;
        int onAdapterPreview = plugged && !ourCut && !(gOwnCutEnded > 0 && now - gOwnCutEnded < 30) && !CutShown(b);
        MSBDBattWhyIn wiAwake = WhyIn(b, onAdapterPreview);
        wiAwake.ourHold = oursNow || MSBDBattWhyOursEnded(oursEndedPreview, now);
        if (o.action == kMSBDChargeAllow && stAwake == kMSBDChargeStateCharging && onAdapterPreview && !oursNow && !inWay &&
            wiAwake.charging == 0 && !MSBDChargeNetCurrentIn(wiAwake.charging, wiAwake.ampKnown, wiAwake.amp)) {
            if (gNoChargeSince <= 0) gNoChargeSince = now;
        } else {
            gNoChargeSince = 0;
        }
        double noChargeFor = gNoChargeSince > 0 ? now - gNoChargeSince : -1;
        in.noChargePause = MSBDChargeStayAwakePaused(o.action, stAwake, wiAwake, inWay, noChargeFor);
        o = MSBDChargeDecide(in);
        if (in.noChargePause && !o.keepAwake) {
            if (!gStayAwakePaused) {
                gStayAwakePaused = YES;
                Log(@"stay-awake paused: not charging at %d %% (%@, adapter %d W, reasons 0x%llx, %.0f s)",
                    soc, wiAwake.ampKnown ? [NSString stringWithFormat:@"%d mA", wiAwake.amp] : @"no current reading",
                    wiAwake.watts, wiAwake.ncr, noChargeFor > 0 ? noChargeFor : 0);
            }
        } else if (gStayAwakePaused) {
            gStayAwakePaused = NO;
            if (o.keepAwake)
                Log(@"stay-awake resumed: battery %d %% (%@, charging %d, adapter %d W)",
                    soc, wiAwake.ampKnown ? [NSString stringWithFormat:@"%d mA", wiAwake.amp] : @"no current reading",
                    wiAwake.charging, wiAwake.watts);
        }
    }
#endif
    // 304: no stay-awake on the battery, whatever the decision's cable says (common/ChargeLimit.h MSBDChargeAwakeOnBattery: the SMC's no adapter,
    // or the cable read out with no cut of ours up, showing or just ended, and no blip grace)
    if (o.keepAwake && MSBDChargeAwakeOnBattery(smcSays, raw, Int(b, @"ExternalConnected") == 1, ourCut, CutShown(b) != 0, gBlips.graced)) {
        o.keepAwake = 0;
        if (!gAwakeRefusedSaid) {
            gAwakeRefusedSaid = YES;
            Log(@"no stay-awake: on the battery (%@; %@ at %d %%)", smcSays == 0 ? @"the SMC reads no adapter" : @"the cable reads out, no cut of ours",
                kActionNames[o.action], soc);
        }
    } else gAwakeRefusedSaid = NO;
    if (o.keepAwake) StayAwake(held, now); else StayAwakeOff();
    BOOL offLeftover = !wantCharge && (lo.hold || lo.cut || (lo.failed && gLeftoverInWaySince > 0));
    if (!inWay && !offLeftover && !(lo.failed && gLeftoverInWaySince > 0)) { gLeftoverInWaySince = 0; gLeftoverWhy = NULL; }
    else {
        if (!gLeftoverInWaySince) gLeftoverInWaySince = now;
        NSMutableArray *clears = [NSMutableArray array];
        for (id c in [gState[@"leftoverClears"] isKindOfClass:[NSArray class]] ? gState[@"leftoverClears"] : @[])
            if ([c respondsToSelector:@selector(doubleValue)] && now - MIN([c doubleValue], now) <= 86400) [clears addObject:@(MIN([c doubleValue], now))];
        double last = clears.count ? [[clears valueForKeyPath:@"@max.doubleValue"] doubleValue] : 0, oldest = clears.count ? [[clears valueForKeyPath:@"@min.doubleValue"] doubleValue] : 0;
        NSString *liveWhat = nil;
        int live = LiveKeepAwake(&liveWhat);
        BOOL urgentOff = inWay && (!wantCharge || !in.running);
        double since = urgentOff && [why isEqualToString:@"settings"] ? now - kMSBDSGConfirmSeconds : gLeftoverInWaySince;
        const char *whyWait = "";
        if (MSBDSGDecide(since, now, ScreenOff(), live < 0 ? 1 : live, 1, last, (int)clears.count, oldest, &whyWait, NULL) != kMSBDSGClear) {
            if (now - gLeftoverInWaySince >= 60 && (!gLeftoverWhy || strcmp(whyWait, gLeftoverWhy))) {
                gLeftoverWhy = whyWait;
                Log(@"a hold or cut of an earlier job keeps %@: not cleared yet (%s%@)", lo.hold ? @"charging off" : @"the adapter cut", whyWait,
                    live > 0 ? [@": " stringByAppendingString:liveWhat] : live < 0 ? @": powerd did not answer" : @"");
            }
        } else {
            [clears addObject:@(now)]; gState[@"leftoverClears"] = clears; SaveState();   // (counted first: the limits hold even if the job starts over now)
            NSString *r = nil; RestartPowerd(&r);
            PowerdStartedOver();
            if (lo.hold && !gHold && PulseOncePowerdAnswers(@"ChargeInhibit")) gHoldPulsed = YES;   // (the new powerd writes "charging allowed" / "adapter connected" to the battery)
            if (lo.cut && !gDown && PulseOncePowerdAnswers(@"DisableInflow")) gCutPulsed = YES;
            Leftovers after = FindLeftovers();
            b = BatteryProps() ?: b;
            isCharging = Int(b, @"IsCharging") == 1; full = Int(b, @"FullyCharged") == 1; amp = Int(b, @"Amperage");
            ampRead = [b[@"Amperage"] respondsToSelector:@selector(intValue)]; chargeIn = (ampRead && amp > 100) || isCharging ? 1 : ampRead ? 0 : -1;
            cdEval = Dict(b[@"ChargerData"]);
            evalNcr = [cdEval[@"NotChargingReason"] respondsToSelector:@selector(unsignedLongLongValue)] ? [cdEval[@"NotChargingReason"] unsignedLongLongValue] : 0;
            Log(@"cleared what an earlier job left with powerd (%@): %@; left now: %@", lo.what, r, after.hold || after.cut ? after.what : @"nothing");
            gLeftoverSince = after.hold || after.cut || after.failed ? MSBDSteadyNow() : 0;
            gLeftoverInWaySince = 0; gLeftoverWhy = NULL;
        }
    }
    // The hold and the cut checked against the battery: charge still going in, raised again once (old one first: powerd writes "inhibited" to the
    // battery anew; the cut's end is kept quiet as always), then given up for the plug-in -- and decided again at once without it. Charge going in:
    // chargeIn, read before the decision.
    NSString *inNow = ampRead ? [NSString stringWithFormat:@"%d mA in", amp] : isCharging ? @"charging (no current reading)" : @"no current reading";
    BOOL gaveUp = NO;
    for (int k = 0; k < 2; k++) {
        BOOL up = o.action == (k ? kMSBDChargeDown : kMSBDChargeHold);
        if (!up) { gLeverUp[k] = gLeverIn[k] = gLeverAgain[k] = gLeverLook[k] = 0; continue; }
        if (!gLeverUp[k]) gLeverUp[k] = now;
        // (no look for a while -- the iPad was asleep: the stretch under way is not one the job saw go on; checked anew from this look)
        if (gLeverLook[k] > 0 && now - gLeverLook[k] > MSBD_CHARGE_LEVER_GAP && (gLeverIn[k] > 0 || gLeverAgain[k] > 0)) {
            Log(@"self-check: no look %@ for %.0f s (asleep): checked anew from now", k ? @"at the cut" : @"at the hold", now - gLeverLook[k]);
            gLeverIn[k] = gLeverAgain[k] = 0;
        }
        gLeverLook[k] = now;
        // A stretch of charge going in is checked from its own start (its level, raised again first); none going in ends it: it takes (again)
        if (!chargeIn) gLeverIn[k] = gLeverAgain[k] = 0; else if (!gLeverIn[k]) { gLeverIn[k] = now; gLeverSoc[k] = soc; }
        if (!k && MSBDChargeHoldSeenTaking(chargeIn, now - gLeverUp[0], full, soc)) {
            gHoldTook = YES; gHoldRetried = NO;
            if (gState[@"holdIgnored"] && [Dict(gState[@"holdIgnored"])[@"key"] isEqual:HoldKey(b)]) {
                [gState removeObjectForKey:@"holdIgnored"]; SaveState(); Log(@"the hold takes with this adapter now: no longer remembered as not taking");
            }
            // (275: the SMC's charge inhibit seen to take: remembered for this iPadOS build, renewed at most once an hour while it holds)
            NSDictionary *sh = Dict(gState[@"smcHold"]);
            if (gSmcHold && (!gSmcTookLogged || ![sh[@"key"] isEqual:SmcHoldKey()] || now - [sh[@"at"] doubleValue] > 3600 || now < [sh[@"at"] doubleValue])) {
                if (!gSmcTookLogged) { gSmcTookLogged = YES; Log(@"the SMC's charge inhibit (CHTE) takes: remembered for this iPadOS build (the next starts hold with it at once)"); }
                gState[@"smcHold"] = @{ @"key": SmcHoldKey(), @"at": @(now) };
                SaveState();
            }
        }
        int raises = MSBDChargeLeverRaisesSince(gLeverRaiseAt[k], MSBD_CHARGE_LEVER_RAISES, now);
        int v = MSBDChargeLeverCheck(chargeIn, chargeIn ? now - MAX(gLeverIn[k], gLeverUp[k]) : 0, gLeverAgain[k] > 0, gLeverAgain[k] > 0 ? now - gLeverAgain[k] : 0,
                                     soc - gLeverSoc[k], raises);
        if (v == kMSBDLeverRaiseAgain) {
            int slot = 0;
            for (int i = 1; i < MSBD_CHARGE_LEVER_RAISES; i++) if (gLeverRaiseAt[k][i] < gLeverRaiseAt[k][slot]) slot = i;
            gLeverAgain[k] = gLeverRaiseAt[k][slot] = now; raises++;
            Log(@"self-check: %@ %@: raised again (%d of %d in 6 hours)", inNow, k ? @"during the cut" : @"while on hold", raises, MSBD_CHARGE_LEVER_RAISES);
            if (k) { CutOff(now); gDown = Raise(@"DisableInflow", @"MacStatusBar&Dock Charge Limit (coming down to the limit)"); }
            else { if (gPMU) { SetPredictiveInhibit(NO); gPCIOn = NO; } else Lower(&gHold); HoldOn(nil); }
        } else if (v == kMSBDLeverIgnored && !k && MSBDChargeHoldToSmc(chargeIn, gPMU, gSoc, gSmcHold, gHoldTook, SmcChteHere())) {
            // (275: powerd's hold lets charge in on an SMC iPad whose SMC has CHTE: the hold moves there, checked again from now as a new hold)
            Lower(&gHold); gSmcHold = 1;
            BOOL ok = SmcHoldSet(YES);
            // (remembered at once for this iPadOS build: a job started again before CHTE is seen to take -- a come-down under way -- holds with it
            //  at once instead of checking powerd's hold again; one that CHTE does not take either is given up and remembered with "|chte")
            gState[@"smcHold"] = @{ @"key": SmcHoldKey(), @"at": @(now) }; SaveState();
            Log(@"the hold does not take with powerd's ChargeInhibit here (%@, battery %d %%, up %.0f s): the SMC's own charge inhibit (CHTE) instead%@",
                inNow, soc, now - gLeverUp[0], ok ? @"" : @" (writing it failed: the check decides)");
            gLeverUp[0] = now; gLeverIn[0] = gLeverAgain[0] = gLeverLook[0] = 0; memset(gLeverRaiseAt[0], 0, sizeof gLeverRaiseAt[0]);
        } else if (v == kMSBDLeverIgnored) {
            // (remembered for the adapter only when charge was seen going in and the hold was never seen to take in this plug-in; unknown, or a hold
            //  that took and then let charge in again and again: this plug-in only)
            BOOL remember = !k && chargeIn > 0 && !gHoldTook;
            if (k) gCutIgnored = YES;
            else { gHoldIgnored = YES; gHoldRetried = NO; if (remember) { gState[@"holdIgnored"] = @{ @"key": HoldKey(b), @"at": @(now) }; SaveState(); } }
            MSBDChargeAdapter ad = AdapterNow(b);
            NSDictionary *adDict = Dict(b[@"AdapterDetails"]);
            Log(@"the %@ %@: %@, battery %d %% (%d %% when charge began going in %.0f s ago; up %.0f s, %d of %d raise-agains in 6 hours used), adapter %lld W, kind %llx, \"%@\": %@ until the cable comes out%@",
                k ? @"adapter cut" : @"hold", chargeIn > 0 ? @"does not take here" : @"cannot be checked here", inNow, soc, gLeverSoc[k], now - gLeverIn[k],
                now - gLeverUp[k], raises, MSBD_CHARGE_LEVER_RAISES, ad.watts, (unsigned long long)ad.familyCode,
                [adDict[@"Description"] isKindOfClass:[NSString class]] ? adDict[@"Description"] : @"", k ? @"held where it is instead" : @"iPadOS charges as always",
                k ? @"" : remember ? @"; remembered for this adapter" : chargeIn > 0 ? @"; not remembered (it took earlier in this plug-in)" : @"");
            gLeverUp[k] = gLeverIn[k] = gLeverAgain[k] = gLeverLook[k] = 0;
            gaveUp = YES;
        }
    }
    // Why the battery does not charge on the adapter (common/ChargeWhy.h; the battery menu decides the same in SpringBoard), timed from the first
    // look that saw it not charging with the cable in and no cut, published with the state for Settings' footer. The job's own hold and cut, and
    // the 3 minutes after one ends (this look's reading was taken before it let go: its bit, the battery's wait after it): none.
    int st = o.state == kMSBDChargeStateToFull && calibrating && ![gState[@"fullNow"] boolValue] ? kMSBDChargeStateMonthlyFull : o.state;
    int onAdapterNow = plugged && !ourCut && !CutShown(b);
    MSBDBattWhyOurs(&gWhyClock, now, st == kMSBDChargeStateOnHold || st == kMSBDChargeStateComingDown || st == kMSBDChargeStateUnstable);
    MSBDBattWhyIn wi = WhyIn(b, onAdapterNow);
    MSBDBattWhyTick(&gWhyClock, now, onAdapterNow && wi.charging == 0 && !MSBDBattWhyCharging(wi), wi.ampKnown ? wi.amp <= MSBD_WHY_DRAIN_MA : -1);
    MSBDBattWhyTimes(&gWhyClock, now, &wi);
    int whyNot = MSBDBattWhyDecide(wi);
    NSString *current = wi.ampKnown ? [NSString stringWithFormat:@"%d mA", wi.amp] : @"no current reading";
    if (whyNot != gWhyLogged) {
        gWhyLogged = whyNot;
        if (!whyNot) Log(@"not charging on the adapter: nothing to say now (charging, off the adapter, the job's own hold or cut or the 3 minutes after one, or under 3 minutes)");
        else Log(@"not charging on the adapter: %s (battery %d %%, %@, adapter %d W, reasons 0x%llx / %lld, %@ C, not charging for %.0f s, the battery giving 100 mA or more for %.0f s)", MSBDBattWhyName(whyNot), soc,
                 current, wi.watts, wi.ncr, wi.inhibit, wi.tempKnown ? [NSString stringWithFormat:@"%.2f", wi.tempCC / 100.0] : @"-", wi.notChargingFor, wi.drainingFor > 0 ? wi.drainingFor : 0);
    }
    gLastPowerSnap = PowerSnapFrom(b);
    // self-checks. Allowed but not charging well under full (a hold left in the driver): raised and let go, once while it lasts.
    BOOL explicitHoldOff = o.action == kMSBDChargeAllow && (!wantCharge || !in.running) && !hadLiveHold && !gHold && !gLeftoverSince &&
                           ((evalNcr & MSBD_NCR_INHIBIT) != 0 ||
                            (plugged && !isCharging && !full && soc >= 0 && soc < 95 && !MSBDBattWhyOursEnded(gWhyClock.oursEndedAt, now)));
    // (1.8.9.8: not when the power is short, after a blip of the source, or on an unstable one -- MSBDChargePulseSkipped: as off the cable for it)
    int pulsePlugged = plugged && !MSBDChargePulseSkipped(evalNcr, MSBDChargeSinceLastBlip(&gBlips, now), gUnstable);
    if (explicitHoldOff || MSBDChargeNeedsPulse(o.action, pulsePlugged, isCharging, full, soc, now - gActionSince, now - gLastPulse)) {
        if (!gHoldPulsed) {
            if (gPMU) SetPredictiveInhibit(NO);
            if (explicitHoldOff ? PulseOncePowerdAnswers(@"ChargeInhibit") : Pulse(@"ChargeInhibit")) {
                gHoldPulsed = YES; gLastPulse = MSBDSteadyNow();
                Log(@"self-check: not charging at %d %% though allowed (adapter %d W, %@, reasons 0x%llx; why: %s): hold raised and let go", soc, wi.watts, current, wi.ncr, MSBDBattWhyName(whyNot));
            }
        }
    } else if (o.action != kMSBDChargeAllow || isCharging || !plugged) gHoldPulsed = NO;
    // A cut showing that is not ours (left by a powerd that restarted while ours was up): let go once it has shown for a minute (ours takes some
    // seconds to clear after we let it go), once while it lasts.
    if (!gDown && now - gOwnCutEnded >= 60 && CutShown(b)) {
        if (!gCutSeenSince) gCutSeenSince = now;
        if (now - gCutSeenSince >= 60 && !gCutPulsed) {
            if (Pulse(@"DisableInflow")) { gCutPulsed = YES; Log(@"self-check: an adapter cut nobody holds was showing: raised and let go"); }
        }
    } else { gCutSeenSince = 0; if (gDown || !CutShown(b)) gCutPulsed = NO; }
    if ((!wantCharge || !in.running) && !gDown && !gLeftoverSince && (gOwnCutEnded <= 0 || now - gOwnCutEnded >= 30) && CutShown(b) && !gCutPulsed) {
        if (PulseOncePowerdAnswers(@"DisableInflow")) {
            gCutPulsed = YES; gCutSeenSince = 0;
            Log(@"self-check: an adapter cut nobody holds was showing: raised and let go");
        }
    }
    SocRemoveLeftovers();   // (a kept policy that is not the hold now: removed, looked at every minute until it is)
    gPrev = o.action;
    SetTimer((plugged && holdOn && in.running) || gCutSeenSince > 0 || gLeftoverInWaySince > 0 || gSocLeft > 0 || ((!wantCharge || !in.running) && (lo.failed || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30))));   // (switched off: as with no limit, 682)
    // (218b: the battery service's own notes while our cut is up, in the 30 s after it ends and through the blip grace: common/ChargeLimit.h)
    BattServiceWatch(MSBDChargeServiceWatchOn(gDown && o.action == kMSBDChargeDown, gOwnCutEnded > 0 ? now - gOwnCutEnded : -1, gBlips.graced));
    SmcWatch(MSBDChargeSmcWatchOn(gSmcTrust.trust, gDown && o.action == kMSBDChargeDown));   // (304)
    Publish(MSBDChargeStateWord(st, holdAt, plugged) | MSBDChargeWhyBits(whyNot, wi.watts));
    if (gaveUp) Evaluate(@"given up");   // (without what does not take, at once)
} }

static void PowerLook(NSString *why) {   // (a note: looked at when what the job acts on changed, or a time it waits for has come)
    NSDictionary *b = BatteryProps();
    double now = MSBDSteadyNow();
    MSBDChargePowerSnap cur = PowerSnapFrom(b);
    if (!MSBDChargePowerShouldEvaluate(&gLastPowerSnap, &cur, gLastEvalAt, now, gTimerFast == 1, PowerTimedDue(now))) return;
    gPrefetchedBatteryProps = b;
    Evaluate(why);
    gPrefetchedBatteryProps = nil;
}
static void PowerSourceChanged(void *ctx) { @autoreleasepool { PowerLook(@"power source"); } }
// ---- 304: the SMC looked at while the cut is up (common/ChargeLimit.h MSBDChargeSmcWatchOn): an unplug under the cut changes nothing iPadOS
// notes and, on the M2, nothing the battery service says; the SMC's AC-W does. Every MSBD_CHARGE_SMC_LOOK s, one read of one key; a change between
// an adapter and none is looked at at once. Ends at the first tick after the cut is over (and with the job: nothing at rest).
static BOOL gSmcWatchArmed;
static void SmcWatchTick(void) { @autoreleasepool {
    gSmcWatchArmed = NO;
    if (!MSBDChargeSmcWatchOn(gSmcTrust.trust, gDown && gPrev == kMSBDChargeDown)) return;
    int port = SmcAdapterPort();
    MSBDChargeSmcCutLook(&gSmcTrust, gDown != 0, port);   // (315: the adapter read under the cut: its word counts there)
    BOOL changed = port >= -1 && gSmcPort >= -1 && (port >= 0) != (gSmcPort >= 0);
    if (port >= -1) gSmcPort = port;   // (315: the tick's own reading, so a change is looked at once)
    if (changed) Evaluate(@"the SMC");
    SmcWatch(MSBDChargeSmcWatchOn(gSmcTrust.trust, gDown && gPrev == kMSBDChargeDown));
} }
static void SmcWatch(BOOL on) {
    if (!on || gSmcWatchArmed) return;
    gSmcWatchArmed = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_CHARGE_SMC_LOOK * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ SmcWatchTick(); });
}
// ---- 218b: the battery service's own notes while our cut is up (common/ChargeLimit.h MSBDChargeServiceWatchOn: why iPadOS's note does not tell
// the job of an unplug then). IOKit's interest note on the battery service the job reads (AppleSmartBattery, AppleARMPMUCharger), on the main run
// loop: a note whose adapter, cable or ExternalConnected differs from the job's last look (three properties read, not the whole service) is looked
// at at once; one after the watch is no longer wanted (the 30 s after the cut, the grace over: the next look may be 15 minutes off) ends it.
static IONotificationPortRef gBattNotePort;
static io_object_t gBattNote;   // the interest note while the watch is on (0: off)
static void BatteryServiceNote(void *refcon, io_service_t service, uint32_t type, void *arg) { @autoreleasepool {
    double now = MSBDSteadyNow();
    if (!MSBDChargeServiceWatchOn(gDown && gPrev == kMSBDChargeDown, gOwnCutEnded > 0 ? now - gOwnCutEnded : -1, gBlips.graced)) { BattServiceWatch(NO); return; }
    NSMutableDictionary *few = [NSMutableDictionary dictionary];
    for (NSString *k in @[ @"AdapterDetails", @"AppleRawExternalConnected", @"ExternalConnected" ]) {
        CFTypeRef v = IORegistryEntryCreateCFProperty(service, (__bridge CFStringRef)k, kCFAllocatorDefault, 0);
        if (v) few[k] = (__bridge_transfer id)v;
    }
    if (!MSBDChargeServiceNoteLooks(&gLastPowerSnap, Int(few, @"AppleRawExternalConnected") == 1, Int(few, @"ExternalConnected") == 1, AdapterNow(few))) return;
    PowerLook(@"the battery service");
} }
static void BattServiceWatch(BOOL on) {
    if (on == (gBattNote != 0)) return;
    if (!on) { IOObjectRelease(gBattNote); gBattNote = 0; return; }
    if (!FindBattery()) return;
    if (!gBattNotePort) {
        gBattNotePort = IONotificationPortCreate(kIOMasterPortDefault);
        CFRunLoopSourceRef src = gBattNotePort ? IONotificationPortGetRunLoopSource(gBattNotePort) : NULL;
        if (src) CFRunLoopAddSource(CFRunLoopGetMain(), src, kCFRunLoopDefaultMode);
    }
    io_object_t n = 0;
    if (gBattNotePort && IOServiceAddInterestNotification(gBattNotePort, gBattery, kIOGeneralInterest, BatteryServiceNote, NULL, &n) == KERN_SUCCESS && n) { gBattNote = n; return; }
    static BOOL told = NO;
    if (!told) { told = YES; Log(@"the battery service's notes cannot be had: during the cut an unplug is seen at the next look"); }
}
// ---- nothing set: the job ends (1.8.6, the public line: no root job runs for someone who never sets a Charge Limit or Run on Power Adapter).
// launchd restarts it after any other end, a crash or a memory kill (KeepAlive SuccessfulExit false; with pressured exit and transactions off in
// the job's plist: else launchd on iPadOS 15-18 lets the kernel end it from the idle band and never starts it again, tools/test-chargelimit.sh);
// the root helper starts it when one of the two is set (sshtoggled ChargeJobKick), and every start lets go of anything an earlier run left
// first (ResetCharging, main).
#ifndef MSBD_CHARGE_IDLE_EXIT
#define MSBD_CHARGE_IDLE_EXIT() exit(0)   // (tools/chargejob-sim.h, which runs this job inside a test process, ends only the simulated job)
#endif
// One job at a time (A12Z load test, 10 Nov: an unknown word on the command line ran a second job beside launchd's for ~70 s, and it moved the
// adapter cut): the job takes an exclusive lock on a file in its state folder before it touches any lever, and keeps it for its life (the lock
// ends with the process, a crash too). A second job finds it taken and ends without touching anything; --stop, --reset, --status and --poke talk
// to the running one (notes) or read, as before, and take no lock; --reset takes it while it runs, and leaves the levers of a job that holds it to
// that job (ResetCharging).
#ifndef MSBD_CHARGE_LOCK_SIM
static BOOL JobLockTake(void) {
    static int fd = -1;
    if (fd >= 0) return YES;
    mkdir(kStateDir, 0755);
    // (root's alone: flock asks for no write access, so whoever could OPEN a 0644 lock for reading could hold it -- the job then ended at every
    //  start, launchd tried again every 10 s, and --reset took that holder for a running job. fchmod: the lock of an earlier version is 0644.)
    int f = open(kStateDir "/chargelimit.lock", O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (f >= 0) fchmod(f, 0600);
    if (f < 0) return YES;   // (no lock file can be made: run as before rather than leave the limit unheld)
    if (flock(f, LOCK_EX | LOCK_NB) != 0) { close(f); return NO; }
    fd = f;   // (kept open: the lock lasts as long as this job)
    return YES;
}
static void JobLockRelease(void) {}   // (the process ends right after: its lock with it)
#else
static BOOL JobLockTake(void);
static void JobLockRelease(void);
#endif
static BOOL ChargeWanted(void) {
    if (!MSBDIsIPad()) return NO;
    ChargeSettings s = SettingsRead(NO);
    return MSBDChargeLimitOn(s.limit) || s.runOnAdapter;
}
static void EndIdle(NSString *why) {
    // only once nothing of ours is raised (a cut ending is given its 30 s to settle, as Evaluate does) and no kept policy of iPadOS's charge limit
    // is left to remove (it would keep charging stopped at its level with the job gone): else the next tick looks again
    double now = MSBDSteadyNow();
    SocRemoveLeftovers();
    if (gChteOn) SmcHoldSet(NO);
    if (gHold || gDown || gAwake || gAwakeNext || gPCIOn || gSocToken || gSocLeft || gChteOn || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30)) return;
    Leftovers idleLo = FindLeftovers();
    if (idleLo.hold || idleLo.cut || gLeftoverInWaySince > 0 || (gCutSeenSince > 0 && !gCutPulsed)) return;
    if (gPMU) SetPredictiveInhibit(NO);
    NSDictionary *idleBatt = BatteryProps();
    if (idleBatt && CutShown(idleBatt) && !gCutPulsed) {
        if (!PulseOncePowerdAnswers(@"DisableInflow")) return;
        gCutPulsed = YES;
        Log(@"charging reset (%@): an adapter cut was showing", why ?: @"idle");
        if (idleLo.failed) {
            idleLo = FindLeftovers();
            if (idleLo.hold || idleLo.cut) return;
        }
    }
    if (idleLo.failed) return;
    if (gStateToken) { notify_set_state(gStateToken, 0); notify_post(MSBD_CHARGE_STATE); }
    if (gState) { [gState removeObjectForKey:@"starts"]; SaveState(); }   // (a clean end is no start loop)
    Log(@"no Charge Limit or Run on Power Adapter set (%@): the job ends", why);
    MSBD_CHARGE_IDLE_EXIT();
}
// ---- the copy old for good no more (1.8.9.3): once cfprefsd started over, the job read its settings through a fresh process of its own at
// every look until the next reboot (a process started every minute while it holds, every few seconds of power events on 1.8.9.1). As the root
// helper does (sshtoggled's start-over), the job starts over as a fresh process itself (exec: the same pid, launchd keeps the job) -- only when that
// changes nothing: nothing of ours held (as EndIdle), no self-check or --stop under way, the cable out (nothing of a plug-in to keep), not idle
// for a start loop, and at most once every 10 minutes (cfprefsd may still be starting over). The fresh job (--fresh-copy) lets go of nothing
// (this one held nothing) and counts no start. Where it cannot start over, the settings stay read by a fresh process, as before.
#ifndef MSBD_CHARGE_FRESH_START
#define MSBD_CHARGE_FRESH_START(path, argv) execv(path, argv)   // (tools/chargejob-sim.h plays it)
#endif
static double gFreshStartAt;   // (this job's own fresh start, or one that failed: when; 0: none)
static void FreshCopyIfIdle(NSString *why) {
    if (!gPrefsCopyOld || !gIsJob || !gRunning) return;
    double now = MSBDSteadyNow();
    if (gFreshStartAt > 0 && now - gFreshStartAt < 600) return;
    if (gStopAsked > 0 || MSBDChargeStopping(gStopAsked, now)) return;
    if (gHold || gDown || gAwake || gAwakeNext || gPCIOn || gSocToken || gSocLeft || gChteOn || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30)) return;   // (as EndIdle)
    if (gCutSeenSince > 0 || gLeftoverInWaySince > 0) return;   // (a self-check under way)
    NSDictionary *b = BatteryProps();
    if (!b || Int(b, @"AppleRawExternalConnected") != 0) return;
    char path[PATH_MAX]; uint32_t size = sizeof path;
    if (_NSGetExecutablePath(path, &size) != 0) snprintf(path, sizeof path, "%s", "/var/jb/usr/libexec/msbdcharge");
    Log(@"%@: the settings copy is old (cfprefsd started over) and nothing is held, the cable out: the job starts over as a fresh process", why);
    char *argv[] = { (char *)"msbdcharge", (char *)"--fresh-copy", NULL };
    MSBD_CHARGE_FRESH_START(path, argv);
    Log(@"starting over failed (%s): the settings stay read by a fresh process (tried again in 10 minutes)", strerror(errno));
    gFreshStartAt = now;
}
static void Terminate(int sig) {
    // launchctl unload (the prerm) or a shutdown: nothing of ours left behind (the assertions would end with us anyway; the PMU key would not)
    if (gPMU) SetPredictiveInhibit(NO);
    SocHoldOff();
    if (gChteOn) SmcHoldSet(NO);
    if (gDown) notify_post(MSBD_CHARGE_CUT_ENDING);
    Lower(&gHold); Lower(&gDown); StayAwakeOff();
    if (gStateToken) { notify_set_state(gStateToken, 0); notify_post(MSBD_CHARGE_STATE); }
    Log(@"stopped (signal %d)", sig);
    exit(0);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc > 1 && !strcmp(argv[1], "--reset")) {
            // (the prerm, after the job was unloaded: its hold and cut have already ended with it; the inhibit key does not end by itself. Nor
            // does the state it published: Dopamine's launchctl unload stopped an older version's job without a SIGTERM it sees, and the name keeps its last value
            // while SpringBoard and Settings watch it -- "on hold" would stay on the battery and in Settings (M1, 2 Nov): set to "no job".)
            // (run by hand while the job runs: the job lock is taken by it. Its own levers are left to it -- ResetCharging -- and its published state
            // stays: "no job" would stay in Settings and on the battery while it holds, as it publishes only a change)
            BOOL jobRuns = !JobLockTake();
            for (int i = 0; jobRuns && i < 20; i++) { usleep(100000); jobRuns = !JobLockTake(); }
            ResetCharging(@"--reset", YES, jobRuns);
            if (!jobRuns) {   // (the package restarts the job: no start loop, common/ChargeLimit.h MSBDChargeStartLoop)
                NSMutableDictionary *st = [NSMutableDictionary dictionaryWithContentsOfFile:@kStateFile];
                if (st[@"starts"]) { [st removeObjectForKey:@"starts"]; [st writeToFile:@kStateFile atomically:YES]; }
            }
            int socLeft = 0;
            NSUInteger kept = SocKeptCount([NSDictionary dictionaryWithContentsOfFile:@kStateFile]);
            if (SocQueryOurs(&socLeft) && socLeft) {
                if (jobRuns) printf("iPadOS's charge limit: %d policies of ours with powerd, left to the running job\n", socLeft);
                else printf("iPadOS's charge limit: %d policies of ours still with powerd (%lu kept to be removed by the job's next start; one with no token kept ends at a restart of the iPad)\n",
                            socLeft, (unsigned long)kept);
            }
            int t = 0;
            if (!jobRuns && notify_register_check(MSBD_CHARGE_STATE, &t) == NOTIFY_STATUS_OK) { notify_set_state(t, 0); notify_post(MSBD_CHARGE_STATE); notify_cancel(t); }
            if (!jobRuns) JobLockRelease();
            printf(jobRuns ? "charging reset (a job is running: its own hold left to it)\n" : "charging reset\n"); return 0;
        }
        if (argc > 1 && !strcmp(argv[1], "--poke")) { notify_post(MSBD_CHARGE_PREFS_CHANGED); return 0; }
        if (argc > 1 && !strcmp(argv[1], "--settings")) {   // (the job's reader after a cfprefsd restart, SettingsRead: a fresh process, a fresh copy)
            ChargeSettings s = SettingsHere(YES);
            printf("msbdcharge-settings %d %d %d %d\n", s.limit, s.comeDown ? 1 : 0, s.runOnAdapter ? 1 : 0, s.meantToRun ? 1 : 0);
            return 0;
        }
        if (argc > 1 && !strcmp(argv[1], "--stop")) {
            // (the prerm, right before it stops the job: see LetGoForStop. A job that is not running has published nothing, or "no job" since the
            // last --reset: no wait then. One that does not answer in 3 s: the prerm goes on, and its --reset looks at what is left.)
            int t = 0; uint64_t w = 0;
            BOOL registered = notify_register_check(MSBD_CHARGE_STATE, &t) == NOTIFY_STATUS_OK;
            notify_post(MSBD_CHARGE_STOP);
            for (int i = 0; registered && i < 30; i++) { notify_get_state(t, &w); if (!((w >> 17) & 1)) break; usleep(100000); }
            if (registered) notify_cancel(t);
            printf("%s\n", (w >> 17) & 1 ? "the job did not say it let go within 3 s" : "the job holds nothing");
            return 0;
        }
        if (argc > 1 && !strcmp(argv[1], "--status")) {   // (one line each: the battery, the job's published state, powerd's view of ours)
            NSDictionary *b = BatteryProps(), *cd = Dict(b[@"ChargerData"]);
            MSBDChargeAdapter a = AdapterNow(b);
            ChargeSettings cs = SettingsRead(NO); BOOL comeDown = cs.comeDown; int limit = cs.limit;
            printf("battery %s (%s): %d %%, cable %d, connected %d, charging %d, full %d, %d mA, adapter %lld W, cut showing %d, reasons 0x%llx / 0x%llx; limit %d, coming down %d, run on power adapter %d; tweak meant to run %d\n",
                   gBattery ? "found" : "not found", gPMU ? "PMU" : "SMC", BatterySoc(b), Int(b, @"AppleRawExternalConnected"), Int(b, @"ExternalConnected"),
                   Int(b, @"IsCharging"), Int(b, @"FullyCharged"), Int(b, @"Amperage"), a.watts, b ? CutShown(b) : -1,
                   [cd[@"NotChargingReason"] respondsToSelector:@selector(unsignedLongLongValue)] ? [cd[@"NotChargingReason"] unsignedLongLongValue] : 0ULL,
                   (unsigned long long)(cd[@"ChargerInhibitReason"] ? LL(cd[@"ChargerInhibitReason"]) : 0), limit, comeDown, cs.runOnAdapter, TweakMeantToRun());
            int t = 0; uint64_t w = 0;
            if (notify_register_check(MSBD_CHARGE_STATE, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &w); notify_cancel(t); }
            printf("published state %d, limit %d, on power %d, job running %d; not charging on the adapter: %s", MSBDChargeWordState(w), MSBDChargeWordLimit(w), MSBDChargeWordPlugged(w),
                   (int)((w >> 17) & 1), MSBDBattWhyName(MSBDChargeWordWhy(w)));
            if (MSBDChargeWordWatts(w)) printf(" (adapter %d W)", MSBDChargeWordWatts(w));
            printf("\n");
            CFDictionaryRef all = NULL; NSMutableArray *ours = [NSMutableArray array];
            if (IOPMCopyAssertionsByProcess(&all) == kIOReturnSuccess && all) {
                NSDictionary *byPID = (__bridge_transfer NSDictionary *)all;
                for (id pid in byPID) for (NSDictionary *as in [byPID[pid] isKindOfClass:[NSArray class]] ? byPID[pid] : @[])
                    if ([as isKindOfClass:[NSDictionary class]] && [as[@"AssertName"] isKindOfClass:[NSString class]] && [as[@"AssertName"] hasPrefix:@"MacStatusBar&Dock Charge Limit"])
                        [ours addObject:[NSString stringWithFormat:@"%@ (pid %@)", as[@"AssertType"], pid]];
                printf("powerd holds for the Charge Limit: %s\n", ours.count ? [ours componentsJoinedByString:@", "].UTF8String : "nothing");
            } else printf("powerd holds for the Charge Limit: (no answer)\n");
            int socOurs = 0;
            BOOL socHere = SocQueryOurs(&socOurs);
            printf("iPadOS's charge limit: %s", socHere ? "offered here" : "not offered here");
            if (socHere) printf(", policies of ours %d", socOurs);
            printf("\n");
            // the hold remembered as not taking (the job's state file), and this adapter's key (HoldKey, with the hold the job uses on this iPad)
            // (275: the SMC's own charge inhibit: its value, whether the job set it, and whether the hold moved to it on this iPadOS build)
            NSDictionary *stFile = [NSDictionary dictionaryWithContentsOfFile:@kStateFile], *smcKnown = Dict(stFile[@"smcHold"]);
            int chte = gBattery && !gPMU ? SmcChteRead() : -1;
            double smcAt = [smcKnown[@"at"] respondsToSelector:@selector(doubleValue)] ? [smcKnown[@"at"] doubleValue] : 0, nowS = MSBDSteadyNow();
            BOOL smcApplies = chte >= 0 && !socHere && [smcKnown[@"key"] isKindOfClass:[NSString class]] &&
                              MSBDChargeHoldKnownIgnored([smcKnown[@"key"] UTF8String], smcAt, SmcHoldKey().UTF8String, nowS);
            printf("the SMC's charge inhibit (CHTE): %s%s; the hold moved to it: %s\n", chte < 0 ? "not here" : chte ? "1 (charging inhibited)" : "0",
                   [stFile[@"chteSet"] boolValue] ? " (set by the job)" : "",
                   !smcKnown ? "no" : [NSString stringWithFormat:@"%@, %.1f days ago%@", smcKnown[@"key"], (nowS - smcAt) / 86400,
                                       smcApplies ? @" (applies: the job holds with it)" : @" (not this build, or more than 7 days ago)"].UTF8String);
            // (304: the SMC's own word on the adapter: the cable under the job's cut, where it follows the cable)
            if (gBattery && !gPMU) {
                int acw = SmcAdapterPort();
                printf("the SMC's adapter port (AC-W): %s\n", acw < -1 ? "not here" : acw < 0 ? "-1 (no adapter)" : [NSString stringWithFormat:@"%d (an adapter)", acw].UTF8String);
            }
            int jobSoc = gSoc, jobSmc = gSmcHold; gSoc = gBattery && !gPMU && socHere; gSmcHold = !gSoc && smcApplies;
            NSString *key = b ? HoldKey(b) : @"(no battery reading)";
            gSoc = jobSoc; gSmcHold = jobSmc;
            NSDictionary *known = Dict([NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"holdIgnored"]);
            NSString *was = [known[@"key"] isKindOfClass:[NSString class]] ? known[@"key"] : nil;
            double at = [known[@"at"] respondsToSelector:@selector(doubleValue)] ? [known[@"at"] doubleValue] : 0, nowT = MSBDSteadyNow();
            if (!was.length) printf("hold remembered as not taking: none (this adapter: %s)\n", key.UTF8String);
            else printf("hold remembered as not taking: %s, %.1f days ago: %s (this adapter: %s)\n", was.UTF8String, (nowT - at) / 86400,
                        MSBDChargeHoldKnownIgnored(was.UTF8String, at, key.UTF8String, nowT) ? "applies to this adapter (tried again when the hold is due)" : "not this adapter, or more than 7 days ago",
                        key.UTF8String);
            return 0;
        }
        BOOL fresh = argc > 1 && !strcmp(argv[1], "--fresh-copy");   // (the job started over as a fresh process: FreshCopyIfIdle)
        if (argc > 1 && !fresh) {   // (any other word: how to use it, and nothing touched -- an unknown one used to start a second job, 10 Nov)
            BOOL help = !strcmp(argv[1], "--help") || !strcmp(argv[1], "-h");
            fprintf(help ? stdout : stderr, "usage: msbdcharge [--status | --stop | --reset | --poke]\n"
                    "  with no argument: the Charge Limit's job, as launchd runs it (one at a time)\n");
            return help ? 0 : 2;
        }
        if (!JobLockTake()) {   // (another job holds the levers: this one touches nothing. Not 0: launchd's own job, if it was refused, is tried again)
            Log(@"another Charge Limit job is running: this one ends without touching anything");
            fprintf(stderr, "msbdcharge: another Charge Limit job is running\n");
            return 3;
        }
        gIsJob = YES;   // (its reads of the settings follow cfprefsd's restarts: PrefsCopyOld)
        // First of all, before anything that could fail: what an earlier run can have left (the PMU key, a hold in the driver) is let go. (A fresh
        // start of this job: the one before held nothing, FreshCopyIfIdle.)
        if (fresh) { gFreshStartAt = MSBDSteadyNow(); Log(@"started over as a fresh process (cfprefsd had started over): settings read anew"); }
        else ResetCharging(nil, NO, NO);
        // (660: a charge inhibit of an earlier run (CHTE) that could not be written back just now is still ours: tried again at every look, whether
        //  something is set or not. Forgotten at the start, the iPad did not charge any more: with the limit on the job took charging for allowed,
        //  with it off the job ended at once)
        gChteOn = !gPMU && [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue];
        // (nothing set: nothing to hold. "No job" published, as --reset does, and no start counted. Unless a kept policy of iPadOS's charge limit
        //  could not be removed yet, or that charge inhibit: the job runs until it is, then ends -- EndIdle)
        if (!ChargeWanted() && !SocKeptCount([NSDictionary dictionaryWithContentsOfFile:@kStateFile]) && !gChteOn) {
            Leftovers startLo = FindLeftovers();
            for (int i = 0; startLo.failed && i < 10; i++) { sleep(1); startLo = FindLeftovers(); }
            if (!startLo.failed && !startLo.hold && !startLo.cut) {
                NSDictionary *sb = BatteryProps();
                BOOL cutCleared = YES;
                if (sb && CutShown(sb)) {
                    cutCleared = PulseOncePowerdAnswers(@"DisableInflow");
                    if (cutCleared) Log(@"charging reset (start): an adapter cut was showing");
                }
                if (cutCleared) {
                    JobLockRelease();
                    int t = 0;
                    if (notify_register_check(MSBD_CHARGE_STATE, &t) == NOTIFY_STATUS_OK) { notify_set_state(t, 0); notify_post(MSBD_CHARGE_STATE); notify_cancel(t); }
                    return 0;
                }
            }
        }
        // SIGTERM (launchctl unload: the prerm), SIGINT, SIGHUP: handled on the main queue, not inside the signal handler (IOKit and Foundation)
        static dispatch_source_t signals[3];
        const int sigs[3] = { SIGTERM, SIGINT, SIGHUP };
        for (int i = 0; i < 3; i++) {
            int sig = sigs[i];
            signal(sig, SIG_IGN);
            signals[i] = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, (uintptr_t)sig, 0, dispatch_get_main_queue());
            dispatch_source_set_event_handler(signals[i], ^{ Terminate(sig); });
            dispatch_resume(signals[i]);
        }
        gState = [NSMutableDictionary dictionaryWithContentsOfFile:@kStateFile] ?: [NSMutableDictionary dictionary];
        double now = MSBDSteadyNow();
        if (!StateDouble(@"firstStart")) gState[@"firstStart"] = @(now);
        // a start loop (5 starts in 10 minutes): idle for this run, holding nothing (a fresh start is no new start)
        NSMutableArray *starts = [NSMutableArray array];
        for (id s in [gState[@"starts"] isKindOfClass:[NSArray class]] ? gState[@"starts"] : @[]) if ([s respondsToSelector:@selector(doubleValue)] && now - [s doubleValue] <= 600) [starts addObject:s];
        if (!fresh) [starts addObject:@(now)];
        gState[@"starts"] = starts;
        SaveState();
        double times[8] = {0}; int n = 0;
        for (id s in starts) if (n < 8) times[n++] = [s doubleValue];
        if (MSBDChargeStartLoop(times, n, now)) { gRunning = 0; gIdleSince = now; Log(@"started %d times in 10 minutes: holding nothing for an hour", n); }
        // the hold on this iPad: iPadOS's own charge limit where powerd offers it (an SMC iPad whose SMC has CHLS: the A12Z on 18), else as before
        // (the battery found first, whatever start this is: a fresh start skips ResetCharging, whose FindBattery was the only one before this
        //  line, and the hold was then chosen with no battery -- powerd's ChargeInhibit on iPadOS 18, which its charger ignores: 100 %)
        FindBattery();
        gSoc = 0; gSocWant = -1;
        if (gBattery && !gPMU && SocQueryOurs(NULL)) gSoc = 1;
        // (275: the SMC's own charge inhibit where a hold with it was seen to take on this iPadOS build: at once, no check of powerd's first)
        gSmcHold = 0;
        NSDictionary *smcKnown = Dict(gState[@"smcHold"]);
        double smcAt = [smcKnown[@"at"] respondsToSelector:@selector(doubleValue)] ? [smcKnown[@"at"] doubleValue] : 0;
        if (gBattery && !gPMU && !gSoc && [smcKnown[@"key"] isKindOfClass:[NSString class]] &&
            MSBDChargeHoldKnownIgnored([smcKnown[@"key"] UTF8String], smcAt, SmcHoldKey().UTF8String, now) && SmcChteHere()) gSmcHold = 1;
        Log(@"started (%@ charger, %@)%@", !gBattery ? @"no" : gPMU ? @"PMU" : @"SMC", gRunning ? @"running" : @"idle",
            gPMU || !gBattery ? @"" : gSoc ? @": the hold is iPadOS's own charge limit" :
            gSmcHold ? [NSString stringWithFormat:@": the hold is the SMC's own charge inhibit (CHTE; powerd's ChargeInhibit did not reach the charger here, seen %.1f days ago)", (now - smcAt) / 86400] :
            @": the hold is powerd's ChargeInhibit");
        if (!MSBDIsIPad()) Log(@"not an iPad: nothing to do");
        CFRunLoopSourceRef src = IOPSNotificationCreateRunLoopSource(PowerSourceChanged, NULL);
        if (src) { CFRunLoopAddSource(CFRunLoopGetMain(), src, kCFRunLoopDefaultMode); CFRelease(src); }
        int t1 = 0, t2 = 0, t3 = 0, t4 = 0;
        // (the tweak-wide settings note: posted by the charge rows and by every other row of the tweak. Evaluate looks at the charge settings'
        // values: a hold given up is tried again only when one of them changed)
        notify_register_dispatch(MSBD_CHARGE_PREFS_CHANGED, &t1, dispatch_get_main_queue(), ^(int t) { Evaluate(@"settings"); if (!ChargeWanted()) EndIdle(@"settings"); });
        notify_register_dispatch(MSBD_CHARGE_FULL_NOW, &t2, dispatch_get_main_queue(), ^(int t) {
            gState[@"fullNow"] = @YES; SaveState(); Log(@"Charge to Full Now"); Evaluate(@"Charge to Full Now");
        });
        notify_register_dispatch(MSBD_CHARGE_FULL_CANCEL, &t3, dispatch_get_main_queue(), ^(int t) {
            [gState removeObjectForKey:@"fullNow"]; [gState removeObjectForKey:@"calibrating"]; SaveState(); Log(@"back to the limit"); Evaluate(@"back to the limit");
        });
        notify_register_dispatch(MSBD_GATE_STATE, &t4, dispatch_get_main_queue(), ^(int t) { Evaluate(@"tweak on/off"); });
        int t5 = 0, t6 = 0;
        notify_register_dispatch(MSBD_CHARGE_STOP, &t5, dispatch_get_main_queue(), ^(int t) { LetGoForStop(YES); });
        notify_register_dispatch(MSBD_SG_POWERD, &t6, dispatch_get_main_queue(), ^(int t) {
            if (MSBDChargeStopping(gStopAsked, MSBDSteadyNow())) return;
            PowerdStartedOver(); Log(@"powerd was started over (the Sleep Guard, or msbdcharge --reset): ours raised anew"); Evaluate(@"powerd started over");
        });
        gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_event_handler(gTimer, ^{ Evaluate(nil); if (!ChargeWanted()) EndIdle(@"tick"); FreshCopyIfIdle(@"tick"); });
        SetTimer(1);
        dispatch_resume(gTimer);
        Evaluate(@"start");
        CFRunLoopRun();
    }
    return 0;
}
