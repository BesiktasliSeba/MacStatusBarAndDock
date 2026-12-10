// ChargeQuiet.x -- the end of the Charge Limit's adapter cut kept quiet (1.7.8 item 5; the job: chargehelper/, its notes: common/ChargeLimit.h).
// When the job lets go of its adapter cut (coming down has reached the limit), iPadOS takes the power coming back for a new connection: the
// charging chime, and the Lock Screen lit for its charging UI (the A12Z lit it for ~9 s, 1 Nov). The job posts MSBD_CHARGE_CUT_ENDING right
// before it lets go. For the next 20 s SpringBoard's chime (-[SBUIController playChargingChimeIfAppropriate]) and its screen wake for a power
// change (-possiblyWakeForPowerStatusChangeWithUnlockSource:) are skipped -- the same two methods on 16.7.7 and 17.5.1 (read 2 Nov) -- unless
// another adapter is in by then: the battery service's AdapterDetails (kept through the cut on every iPad) differ from those seen at the note,
// so a real plug-in of another charger chimes and wakes as always. Each hook goes in only where its method is, with the types it was read with.
// 1.8.9.8 (179): also, while the Charge Limit is on, the same adapter back within 30 s of going -- a blip of an under-powered hub or dock, which
// collapses whenever iPad draws from it: an 18.5 iPad, 9 Dec, ~200 chimes in 80 minutes -- and every return of it for 10 minutes after two such within 2
// minutes, and any return of it while the job says its cut is up (a job that ended mid-cut lets the power back in without its note): the rule is
// common/ChargeLimit.h MSBDChargeReplugQuiet. What it needs -- the adapter while on power, when the power went -- is read at iPadOS's power notes.
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <notify.h>
#import <unistd.h>
#import "../common/ChargeLimit.h"

static void CQLog(NSString *line) {   // (debug builds only)
#if DEBUG
    if (access("/tmp/macstatusbar-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/macstatusbar.log", "a"); if (!f) return;
    NSData *d = [[NSString stringWithFormat:@"[chargequiet] %@\n", line] dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES];
    if (d.length) fwrite(d.bytes, 1, d.length, f);
    fclose(f);
#else
    (void)line;
#endif
}

#define kCQWindow MSBD_CHARGE_QUIET_SECONDS   // seconds after the job's note
static CFAbsoluteTime gCQCutEndAt;      // the job's last "cut ending" note
static MSBDChargeAdapter gCQAdapterAtEnd;
static MSBDChargeReplug gCQReplug;      // the adapter while on power, when the power went, the last quiet returns (MSBDChargeReplugQuiet)
static int gCQStateToken;               // the job's state word (MSBD_CHARGE_STATE)

static io_service_t CQBattery(void) {   // (looked up once: SpringBoard reads it at every power note while the Charge Limit is on)
    static io_service_t s;
    if (s) return s;
    s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"));
    if (!s) s = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleARMPMUCharger"));
    return s;
}
// The adapter as the battery service describes it (the job reads the same, chargehelper/main.m AdapterNow).
static MSBDChargeAdapter CQAdapterNow(void) {
    MSBDChargeAdapter a = { 0, 0, 0, 0 };
    io_service_t s = CQBattery();
    if (!s) return a;
    CFTypeRef v = IORegistryEntryCreateCFProperty(s, CFSTR("AdapterDetails"), kCFAllocatorDefault, 0);
    NSDictionary *ad = (__bridge_transfer id)v;
    if (![ad isKindOfClass:[NSDictionary class]]) return a;
    a.watts = [ad[@"Watts"] respondsToSelector:@selector(longLongValue)] ? [ad[@"Watts"] longLongValue] : 0;
    a.familyCode = [ad[@"FamilyCode"] respondsToSelector:@selector(longLongValue)] ? [ad[@"FamilyCode"] longLongValue] : 0;
    a.adapterID = [ad[@"AdapterID"] respondsToSelector:@selector(longLongValue)] ? [ad[@"AdapterID"] longLongValue] : 0;
    a.descriptionHash = [ad[@"Description"] isKindOfClass:[NSString class]] ? [(NSString *)ad[@"Description"] hash] : 0;
    if (a.watts < 0) a.watts = 0;
    return a;
}
// iPadOS's ExternalConnected (what its chime follows): 1, 0, -1 not read
static int CQConnected(void) {
    io_service_t s = CQBattery();
    if (!s) return -1;
    CFTypeRef v = IORegistryEntryCreateCFProperty(s, CFSTR("ExternalConnected"), kCFAllocatorDefault, 0);
    id n = (__bridge_transfer id)v;
    return [n respondsToSelector:@selector(boolValue)] ? [n boolValue] : -1;
}
// The job's word: the Charge Limit on (a limit or Run on Power Adapter's level, the job running); its cut up (coming down, an unstable source)
static uint64_t CQWord(void) {
    uint64_t w = 0;
    if (gCQStateToken) notify_get_state(gCQStateToken, &w);
    return w;
}
static BOOL CQLimitOn(uint64_t w) { return ((w >> 17) & 1) && MSBDChargeLimitOn(MSBDChargeWordLimit(w)); }
static BOOL CQCutUp(uint64_t w) {
    int st = MSBDChargeWordState(w);
    return CQLimitOn(w) && MSBDChargeWordPlugged(w) && (st == kMSBDChargeStateComingDown || st == kMSBDChargeStateUnstable);
}
static void CQPowerSeen(void) {   // (iPadOS's power note: the adapter while on power, when the power went; nothing read with the Charge Limit off)
    if (!CQLimitOn(CQWord())) return;
    int c = CQConnected();
    if (c < 0) return;
    MSBDChargeReplugSeen(&gCQReplug, c, CQAdapterNow(), CFAbsoluteTimeGetCurrent());
}

// The same adapter back within 30 s of going, a storm of such returns, or a return while the job says its cut is up (1.8.9.8): quiet.
static BOOL CQQuietReplug(NSString *what) {
    uint64_t w = CQWord();
    if (!CQLimitOn(w)) return NO;
    CFAbsoluteTime t = CFAbsoluteTimeGetCurrent();
    MSBDChargeAdapter now = CQAdapterNow();
    double went = gCQReplug.wentAt;
    if (!MSBDChargeReplugQuiet(&gCQReplug, 1, CQCutUp(w), now, t)) return NO;
    CQLog([NSString stringWithFormat:@"%@: the same adapter back %@: skipped", what,
           CQCutUp(w) ? @"while the Charge Limit's cut is up" : went > 0 && t - went <= MSBD_CHARGE_REPLUG_QUIET ? [NSString stringWithFormat:@"%.1f s after it went", t - went] : @"inside a storm of returns"]);
    return YES;
}
// Inside the window after our own cut ended, with the same adapter: quiet.
static BOOL CQQuiet(NSString *what) {
    if (gCQCutEndAt <= 0) return CQQuietReplug(what);
    CFAbsoluteTime since = CFAbsoluteTimeGetCurrent() - gCQCutEndAt;
    if (since < 0 || since > kCQWindow) return CQQuietReplug(what);
    MSBDChargeAdapter now = CQAdapterNow();
    if (!MSBDChargeQuietAfterCut(since, gCQAdapterAtEnd, now)) {
        CQLog([NSString stringWithFormat:@"%@ %.1f s after our cut ended, but another adapter is in (%lld W, kind %llx): as always", what, since, now.watts,
               (unsigned long long)now.familyCode]);
        return NO;
    }
    CQLog([NSString stringWithFormat:@"%@ %.1f s after our cut ended (the same adapter): skipped", what, since]);
    return YES;
}

%group CQChime
%hook SBUIController
- (void)playChargingChimeIfAppropriate {
    if (CQQuiet(@"the charging chime")) return;
    %orig;
}
%end
%end

%group CQWake
%hook SBUIController
- (void)possiblyWakeForPowerStatusChangeWithUnlockSource:(int)source {   // (an int on 15.6.1-18.5, IPSW-read; the run-time check takes any one integer: MSBDChargeQuietInit)
    if (CQQuiet(@"the screen wake for a power change")) return;
    %orig;
}
%end
%end

static BOOL CQHas(Class c, const char *sel, const char *const *types) {
    Method m = c ? class_getInstanceMethod(c, sel_registerName(sel)) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    for (int i = 0; t && types[i]; i++) if (!strcmp(t, types[i])) return YES;
    if (m) CQLog([NSString stringWithFormat:@"-[SBUIController %s] has types %s: not hooked", sel, t ?: "?"]);
    return NO;
}

// Called from StatusBar.x's start (after the tweak's own on / off): SpringBoard only.
__attribute__((visibility("default"))) void MSBDChargeQuietInit(void) {
    Class ui = objc_getClass("SBUIController");
    if (!ui) return;
    static const char *const chimeTypes[] = { "v16@0:8", NULL };
    static const char *const wakeTypes[] = { "v24@0:8q16", "v24@0:8Q16", "v20@0:8i16", "v20@0:8I16", NULL };   // (void, one integer)
    BOOL chime = CQHas(ui, "playChargingChimeIfAppropriate", chimeTypes), wake = CQHas(ui, "possiblyWakeForPowerStatusChangeWithUnlockSource:", wakeTypes);
    if (chime) %init(CQChime);
    if (wake) %init(CQWake);
    if (!chime && !wake) return;
    static int token, power;
    notify_register_check(MSBD_CHARGE_STATE, &gCQStateToken);
    notify_register_dispatch("com.apple.system.powersources", &power, dispatch_get_main_queue(), ^(int t) { CQPowerSeen(); });
    CQPowerSeen();
    notify_register_dispatch(MSBD_CHARGE_CUT_ENDING, &token, dispatch_get_main_queue(), ^(int t) {
        gCQCutEndAt = CFAbsoluteTimeGetCurrent();
        gCQAdapterAtEnd = CQAdapterNow();
        CQLog([NSString stringWithFormat:@"the Charge Limit's cut ends: chime and power wake quiet for %.0f s (adapter %lld W, kind %llx)", kCQWindow,
               gCQAdapterAtEnd.watts, (unsigned long long)gCQAdapterAtEnd.familyCode]);
    });
    CQLog([NSString stringWithFormat:@"installed (chime %d, wake %d)", chime, wake]);
}
