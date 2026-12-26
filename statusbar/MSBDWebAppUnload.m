// MSBDWebAppUnload.m -- Web Apps (1.9.0, F9 WA4, layer L3b): SpringBoard unloads hidden web apps. The rule (who, when, never) is
// common/WebAppUnload.h's, tested on the Mac (tools/test-webappunload.sh); this file only reads SpringBoard's facts for it and acts.
//
//  - Started once, the first time a web app is in front (MSBDWebAppUnloadNoteFront, MSBDCoreInit.x's tick): with no web app ever in front
//    nothing here runs or listens (W10). Then: one Darwin notification (kMSBDWebAppStateChanged, posted by the apps), MemoryPressure.h's one
//    lazy memory warning source, and at most one dispatch_after to the next app due. No repeating timer.
//  - Facts per running web app (SBApplicationController's running apps whose id is a web app id): its process state (pid, a scene in the
//    foreground, running or suspended -- read in the shape it has, else unknown), where the window engine has it (MSBDWindowAppPlacement: a
//    window on screen, or every window minimized or on another desktop -- Aerial keeps such an app in the foreground: 289c), its published state
//    (notify_get_state of its own name), SpringBoard's now playing app and whether it really plays (SBMediaController; a paused app stays the
//    now playing app: 289b-A6), when its media was last seen to stop (kept here), Keep Running in its record entry (root's record, read at each
//    decision). MediaRemote's "now playing app started or stopped playing" decides again 1 s later (registered with the rest, at the start).
//  - The unload: RunningBoard's terminate request for that pid (no report), as MSBDForceQuit.x's orphan path asks it. Not the user's quit (its
//    App Switcher card stays: SwitcherStale.h takes cards only after a quit or a crash) and not a crash. The app opens where it was.
//  - 505: a hidden web app that iPadOS has suspended gives back its graphics helper (110 to 150 MB) and keeps its page: the same decision asks
//    common/WebAppHiddenHelperRule.h too, with what the web app says about its helper (appbridge/WebAppStill.m), and ends exactly that process --
//    one inside the web app's own bundle, started when the web app says it did. No timer of its own: the next look is on the one above. A web app
//    is told that it may keep a still picture of its page when it comes to the front, and again at each decision (never a hidden or locked one).
//  - 529: while the iPad is locked or its screen is off no web app is unloaded, and that time does not count (WULockNote): only a memory warning goes on.
//  - Debug builds: /tmp/msb-webunload-after holds the minutes' replacement in seconds (20-7200) for device rows, and with /tmp/msb-webhelper-soon
//    there a graphics helper is ended after the short wait; every decision is logged
//    ("[webunload]").
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <unistd.h>
#include <sys/sysctl.h>
#include <dlfcn.h>
#include "../common/WebAppsRule.h"
#include "../common/WebAppRecord.h"
#include "../common/WebAppUnload.h"
#include "../common/MemoryPressure.h"
#include "../common/WebAppHiddenHelperRule.h"
#include "../common/HiddenApps.h"
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);

#if DEBUG
__attribute__((visibility("hidden"))) void MSBDCoreLogWrite(NSString *line);
#define WULog(...) MSBDCoreLogWrite([@"[webunload] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define WULog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

#if MSBD_WEBAPPS_SHIPPED

static BOOL gWUStarted;
static int gWUNotifyToken;
static NSMutableDictionary<NSString *, NSNumber *> *gWUStateTokens;   // (bundle id -> its state name's token; main thread only)
static unsigned long gWUTimerGeneration;
static BOOL gWUPressureRound;
static NSMutableSet<NSString *> *gWUMediaPlaying;                      // (apps seen with media playing at the last decision; main thread)
static NSMutableDictionary<NSString *, NSNumber *> *gWUMediaStoppedAt; // (bundle id -> when its media was seen to stop, seconds since 1970)
static unsigned long gWUMediaNoteGeneration;
static NSMutableDictionary<NSString *, NSNumber *> *gWUHelperTokens;   // (505: bundle id -> its helper state's token; main thread only)
static NSMutableDictionary<NSString *, NSNumber *> *gWUStillTokens;    // (505: bundle id -> the token of "it may keep a still picture")
static NSMutableDictionary<NSString *, NSNumber *> *gWUHelperEndedAt;  // (505: bundle id -> when its helper was last ended, seconds since 1970)
static double gWULockedAt;                                             // (529: locked, or the screen off, since then; seconds since 1970, 0: not now)
static NSDictionary<NSString *, NSArray<NSNumber *> *> *gWULockedFor;    // (529: the locks since each web app hid: MSBDWebAppLockOver)

// Where the window engine has the app (MSBDWindowState.x, 289c): kMSBDWAWindows*.
__attribute__((visibility("hidden"))) int MSBDWindowAppPlacement(NSString *bundle);

static id WUCall(id o, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    return o && [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
static BOOL WUShape(Class c, SEL s, const char *enc) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}

// The seconds hidden before an unload: the rule's minutes by the iPad's memory; debug builds take /tmp/msb-webunload-after (20-7200 s).
static double WUAfter(void) {
#if DEBUG
    NSString *t = [NSString stringWithContentsOfFile:@"/tmp/msb-webunload-after" encoding:NSUTF8StringEncoding error:nil];
    int v = t ? [t intValue] : 0;
    if (v >= 20 && v <= 7200) return v;
#endif
    return MSBDWebAppUnloadAfter([NSProcessInfo processInfo].physicalMemory);
}

// The running web apps: bundle id -> SBApplication.
static NSDictionary<NSString *, id> *WURunningWebApps(void) {
    id controller = WUCall((id)objc_getClass("SBApplicationController"), @"sharedInstance");
    id running = WUCall(controller, @"runningApplications");
    if (![running respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)]) return @{};
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (id app in (id<NSFastEnumeration>)running) {
        NSString *bid = [app respondsToSelector:@selector(bundleIdentifier)] ? [app valueForKey:@"bundleIdentifier"] : nil;
        if (MSBDWebAppIsID(bid)) out[bid] = app;
    }
    return out;
}

// SpringBoard's process state of an app (-[SBApplication processState]: "pid: 80747; taskState: Running; visibility: Background" in
// SpringBoard's own log), in the shapes dock/RunningIndicator.m reads: pid, a scene in the foreground, and running (1) / suspended (0) / unknown
// (-1). (In the foreground is not on screen where a window engine keeps a minimized window's app there: the rule asks MSBDWindowAppPlacement too.)
static BOOL WUProcess(id app, int *pid, BOOL *foreground, int *taskRunning) {
    *pid = 0; *foreground = NO; *taskRunning = -1;
    SEL stateSel = NSSelectorFromString(@"processState"), pidSel = NSSelectorFromString(@"pid"), fgSel = NSSelectorFromString(@"isForeground");
    if (!WUShape(object_getClass(app), stateSel, "@16@0:8")) return NO;
    id st = ((id (*)(id, SEL))objc_msgSend)(app, stateSel);
    if (!st || !WUShape(object_getClass(st), pidSel, "i16@0:8") || !WUShape(object_getClass(st), fgSel, "B16@0:8")) return NO;
    *pid = ((int (*)(id, SEL))objc_msgSend)(st, pidSel);
    *foreground = ((BOOL (*)(id, SEL))objc_msgSend)(st, fgSel);
    NSString *d = [st description];
    if ([d rangeOfString:@"taskState: Running"].location != NSNotFound) *taskRunning = 1;
    else if ([d rangeOfString:@"taskState: Suspended"].location != NSNotFound) *taskRunning = 0;
    return YES;
}

static BOOL WUToken(NSMutableDictionary<NSString *, NSNumber *> *__strong *kept, NSString *prefix, NSString *bid, int *token) {
    if (!*kept) *kept = [NSMutableDictionary dictionary];
    NSNumber *t = (*kept)[bid];
    if (t) { *token = t.intValue; return YES; }
    if (notify_register_check([prefix stringByAppendingString:bid].UTF8String, token) != NOTIFY_STATUS_OK) return NO;
    (*kept)[bid] = @(*token);
    return YES;
}
static uint64_t WUStateIn(NSMutableDictionary<NSString *, NSNumber *> *__strong *kept, NSString *prefix, NSString *bid) {
    int token = 0; uint64_t v = 0;
    return WUToken(kept, prefix, bid, &token) && notify_get_state(token, &v) == NOTIFY_STATUS_OK ? v : 0;
}
static uint64_t WUStateOf(NSString *bid) { return WUStateIn(&gWUStateTokens, @kMSBDWebAppStatePrefix, bid); }

// ---- 505: a hidden web app's graphics helper -----------------------------------------------------------------------------------------------
// May this web app keep a still picture of its page while it is hidden? Said to it, and the answer used here too.
static BOOL WUStillAllowed(NSString *bid) {
    BOOL yes = MSBD_WEBAPP_HELPER_ENDS && MSBDAppPictureAllowed(bid);
    int token = 0; uint64_t was = 0;
    if (WUToken(&gWUStillTokens, @kMSBDWebAppStillAllowedPrefix, bid, &token) && notify_get_state(token, &was) == NOTIFY_STATUS_OK && was != (yes ? 1 : 0))
        notify_set_state(token, yes ? 1 : 0);
    return yes;
}
// The process the web app calls its helper: running, a program inside this web app's own bundle, started when the web app says.
static BOOL WUHelperIsIts(NSString *bid, MSBDWebAppHelperState s) {
    if (s.pid <= 1) return NO;
    char path[1024]; path[0] = 0;
    if (proc_pidpath(s.pid, path, sizeof path) <= 0) return NO;
    if (![@(path) containsString:[NSString stringWithFormat:@"/%@.app/PlugIns/", bid]]) return NO;
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, s.pid };
    return sysctl(mib, 4, &kp, &len, NULL, 0) == 0 && len >= sizeof kp && kp.kp_proc.p_pid == s.pid && (uint32_t)kp.kp_proc.p_starttime.tv_sec == s.startedAt;
}

// SpringBoard's now playing app and whether it plays (-[SBMediaController isPlaying], read in the shape it has): 1 playing, 0 paused or
// stopped, -1 not readable. A paused app stays the now playing app (its player in Control Center): only playing counts (289b-A6).
static NSString *WUNowPlaying(int *playing) {
    *playing = -1;
    id mc = WUCall((id)objc_getClass("SBMediaController"), @"sharedInstance");
    id app = WUCall(mc, @"nowPlayingApplication");
    id bid = WUCall(app, @"bundleIdentifier");
    if (![bid isKindOfClass:[NSString class]]) return nil;
    SEL isPlaying = NSSelectorFromString(@"isPlaying");
    if (WUShape(object_getClass(mc), isPlaying, "B16@0:8")) *playing = ((BOOL (*)(id, SEL))objc_msgSend)(mc, isPlaying) ? 1 : 0;
    return bid;
}

// iPadOS's memory pressure now: 1 normal, 2 warning, 4 critical (0: not readable).
static int WUPressureLevel(void) {
    int level = 0; size_t len = sizeof level;
    return sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &len, NULL, 0) == 0 ? level : 0;
}

// RunningBoard's terminate request for the app's process (MSBDForceQuit.x's orphan path asks it the same way), no crash report.
static BOOL WUTerminate(int pid, NSString *explanation) {
    Class idCls = objc_getClass("RBSProcessIdentifier"), predCls = objc_getClass("RBSProcessPredicate");
    Class ctxCls = objc_getClass("RBSTerminateContext"), reqCls = objc_getClass("RBSTerminateRequest");
    SEL sId = NSSelectorFromString(@"identifierWithPid:"), sPred = NSSelectorFromString(@"predicateMatchingIdentifier:");
    SEL sInit = NSSelectorFromString(@"initWithExplanation:"), sRep = NSSelectorFromString(@"setReportType:");
    SEL sReq = NSSelectorFromString(@"initWithPredicate:context:"), sExec = NSSelectorFromString(@"execute:");
    if (pid <= 0 || !idCls || !predCls || !ctxCls || !reqCls || ![idCls respondsToSelector:sId] || ![predCls respondsToSelector:sPred]
        || ![ctxCls instancesRespondToSelector:sInit] || ![reqCls instancesRespondToSelector:sReq] || ![reqCls instancesRespondToSelector:sExec]) return NO;
    BOOL ok = NO;
    @try {
        id rbsId = ((id (*)(id, SEL, int))objc_msgSend)(idCls, sId, pid);
        id pred = rbsId ? ((id (*)(id, SEL, id))objc_msgSend)(predCls, sPred, rbsId) : nil;
        id ctx = pred ? ((id (*)(id, SEL, id))objc_msgSend)([ctxCls alloc], sInit, explanation) : nil;
        if (ctx && [ctx respondsToSelector:sRep]) ((void (*)(id, SEL, unsigned long long))objc_msgSend)(ctx, sRep, 0ULL);
        id req = (pred && ctx) ? ((id (*)(id, SEL, id, id))objc_msgSend)([reqCls alloc], sReq, pred, ctx) : nil;
        NSError *err = nil;
        ok = req && ((BOOL (*)(id, SEL, NSError **))objc_msgSend)(req, sExec, &err);
        if (!ok) WULog(@"terminate request for pid %d refused: %@", pid, err);
    } @catch (id e) { ok = NO; }
    return ok;
}

static void WUEvaluate(BOOL pressure, NSString *reason);

// May somebody be using the iPad now (kMSBDWALock*, the rule's reason)? SpringBoard's "UI locked" alone is not enough: without a passcode it says no
// while the Lock Screen is still down (15.6.1). What was held meanwhile is decided once after the unlock (gWUHeldByLock, WULockLook).
__attribute__((visibility("hidden"))) BOOL MSBDCoreCoverSheetShown(void);
static BOOL gWUHeldByLock;
static int gWUScreenToken;   // (the state word "screen blanked", registered in WUStart)
static int WULockNow(void) {
    id lm = WUCall((id)objc_getClass("SBLockScreenManager"), @"sharedInstance");
    SEL s = NSSelectorFromString(@"isUILocked");
    BOOL ui = WUShape(object_getClass(lm), s, "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(lm, s);
    uint64_t blank = 0;
    BOOL off = gWUScreenToken && notify_get_state(gWUScreenToken, &blank) == NOTIFY_STATUS_OK && blank != 0;
    return MSBDWebAppLockNow(ui, off, MSBDCoreCoverSheetShown());
}
// 529: is the iPad locked now? The moment it begins is noted, and when it is over each hidden web app gets the time that went by.
static int WULockNote(void) {
    int lock = WULockNow();
    double now = [[NSDate date] timeIntervalSince1970];
    if (lock == kMSBDWALockLocked) { if (!gWULockedAt) gWULockedAt = now; return lock; }
    if (!gWULockedAt) return lock;
    NSMutableDictionary<NSString *, NSNumber *> *hidden = [NSMutableDictionary dictionary];
    for (NSString *bid in WURunningWebApps()) hidden[bid] = @(MSBDWebAppStateFrom(WUStateOf(bid)).hiddenSince);
    gWULockedFor = MSBDWebAppLockOver(gWULockedFor, hidden, gWULockedAt, now);
    WULog(@"the iPad was locked for %.0f s: not counted for %lu hidden web apps", now - gWULockedAt, (unsigned long)gWULockedFor.count);
    gWULockedAt = 0;
    return lock;
}
// The Lock Screen came or went, the screen went on or off: noted, and a moment to look when a web app or a helper waits for it (2 s: the app in front
// is back then).
static void WULockLook(void) {
    WULockNote();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        WULockNote();
        if (gWUHeldByLock && WULockNow() != kMSBDWALockLocked) { gWUHeldByLock = NO; WUEvaluate(NO, @"unlocked"); }
    });
}

// One web app's helper at a decision: ended now, or when to look again (0: not before something changes).
static double WUHelperDecide(NSString *bid, const MSBDWebAppFacts *u, double now, BOOL memoryShort, NSString *reason) {
#if DEBUG
    if (access("/tmp/msb-webhelper-soon", F_OK) == 0) memoryShort = YES;   // (device rows: the short wait)
#endif
    BOOL allowed = WUStillAllowed(bid);
    uint64_t raw = WUStateIn(&gWUHelperTokens, @kMSBDWebAppHelperStatePrefix, bid);
    if (!raw) return 0;
    MSBDWebAppState s = MSBDWebAppStateFrom(u->raw);
    MSBDWebAppHelperState h = MSBDWebAppHelperStateFrom(raw);
    BOOL its = (s.flags & kMSBDWAStateValid) && s.pid == u->runningPid;
    MSBDWebAppHelperFacts f = { raw, its && (s.flags & kMSBDWAStateHidden), its ? s.hiddenSince : 0,
                                MSBDWebAppMediaNow(s.flags, u->nowPlaying, u->taskRunning) || (s.flags & kMSBDWAStateDownload),
                                u->windows == kMSBDWAWindowsShown || (u->foreground && !MSBDWebAppEngineHoldsForeground(u)), u->taskRunning, !allowed,
                                WUHelperIsIts(bid, h), gWUHelperEndedAt[bid].doubleValue, memoryShort, (s.flags & kMSBDWAStateKeep) || u->recordKeep,
                                u->mediaStoppedAt > 0 ? u->mediaStoppedAt + kMSBDWebAppMediaGrace : 0, WULockNow() };
    double due = 0; const char *why = "";
    MSBDWAHelperVerdict v = MSBDWebAppHelperVerdictFor(&f, now, &due, &why);
    WULog(@"(%@) %@ graphics helper %d: %s%@", reason, bid, h.pid, why, v == MSBDWAHelperLater ? [NSString stringWithFormat:@" (due in %.0f s)", due - now] : @"");
    if (v == MSBDWAHelperLater) return due;
    if (v == MSBDWAHelperAfterUnlock) gWUHeldByLock = YES;
    if (v == MSBDWAHelperEndNow) {
        BOOL ok = WUTerminate(h.pid, @"web app hidden: its graphics helper gives back its memory, the page stays");
        if (ok) {
            if (!gWUHelperEndedAt) gWUHelperEndedAt = [NSMutableDictionary dictionary];
            gWUHelperEndedAt[bid] = @(now);
        }
        WULog(@"%@ graphics helper %d -> %@ (hidden %.0f s)", bid, h.pid, ok ? @"ended" : @"NOT ended", now - f.hiddenSince);
    }
    return 0;
}

static void WUScheduleAt(double dueAt) {
    double now = [[NSDate date] timeIntervalSince1970];
    double wait = MAX(1.0, dueAt - now + 1.0);
    unsigned long gen = ++gWUTimerGeneration;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gen == gWUTimerGeneration) WUEvaluate(NO, @"due");
    });
}

// One decision over every running web app. Without a warning: every app due is unloaded and the next one due is scheduled. With a warning:
// the hidden apps that may go, least recently used first, ONE now; 3 s later the next while iPadOS still says the memory is short.
static void WUEvaluate(BOOL pressure, NSString *reason) {
    NSDictionary<NSString *, id> *apps = WURunningWebApps();
    if (!gWUMediaPlaying) { gWUMediaPlaying = [NSMutableSet set]; gWUMediaStoppedAt = [NSMutableDictionary dictionary]; }
    for (NSString *bid in [gWUMediaStoppedAt allKeys]) if (!apps[bid]) [gWUMediaStoppedAt removeObjectForKey:bid];   // (ended apps forgotten)
    [gWUMediaPlaying intersectSet:[NSSet setWithArray:apps.allKeys]];
    if (!apps.count) { ++gWUTimerGeneration; return; }   // (nothing to wait for: a pending timer finds nothing)
    double now = [[NSDate date] timeIntervalSince1970], after = WUAfter(), next = 0;
    int lock = WULockNote();
    BOOL memoryShort = pressure || WUPressureLevel() > 1;
    int npPlaying = -1;
    NSString *playing = WUNowPlaying(&npPlaying), *w = nil;
    NSDictionary *record = MSBDWebAppRecordRead(kMSBDWebAppRecordFile, 0, &w);
    NSMutableArray<NSDictionary *> *now_ = [NSMutableArray array];
    for (NSString *bid in apps) {
        int pid = 0, taskRunning = -1; BOOL foreground = NO;
        BOOL known = WUProcess(apps[bid], &pid, &foreground, &taskRunning);
        if (!known) { WULog(@"%@: process state not readable, left alone", bid); continue; }
        uint64_t raw = WUStateOf(bid);
        MSBDWebAppFacts f = { raw, pid, foreground, MSBDWindowAppPlacement(bid), kMSBDWANowPlayingNo, taskRunning,
                              [MSBDWebAppEntryForID(record, bid)[@"keepRunning"] isEqual:@YES], 0,
                              lock == kMSBDWALockLocked, lock == kMSBDWALockCover,
                              MSBDWebAppLockedFor(gWULockedFor, bid, MSBDWebAppStateFrom(raw).hiddenSince, gWULockedAt, now), memoryShort };
        if ([playing isEqualToString:bid]) f.nowPlaying = npPlaying == 1 ? kMSBDWANowPlayingPlaying : npPlaying == 0 ? kMSBDWANowPlayingPaused : kMSBDWANowPlayingUnknown;
        {   // (when its media stopped: playing now, or seen playing at the last decision and not now; the app's flag and the now playing app alike)
            BOOL mediaNow = (MSBDWebAppStateFrom(raw).flags & kMSBDWAStateValid) && MSBDWebAppMediaNow(MSBDWebAppStateFrom(raw).flags, f.nowPlaying, MSBDWebAppEngineHoldsForeground(&f) ? -1 : taskRunning);
            double stopped = MSBDWebAppMediaStoppedAt(mediaNow, [gWUMediaPlaying containsObject:bid], gWUMediaStoppedAt[bid].doubleValue, now);
            if (mediaNow) [gWUMediaPlaying addObject:bid]; else [gWUMediaPlaying removeObject:bid];
            if (stopped > 0) gWUMediaStoppedAt[bid] = @(stopped); else [gWUMediaStoppedAt removeObjectForKey:bid];
            f.mediaStoppedAt = stopped;
        }
        double due = 0; const char *why = "";
        MSBDWAUnloadVerdict v = MSBDWebAppUnloadVerdictFor(&f, now, after, pressure, &due, &why);
        if (v == MSBDWAUnloadNow) [now_ addObject:@{ @"id": bid, @"pid": @(pid), @"since": @(MSBDWebAppStateFrom(raw).hiddenSince), @"why": @(why) }];
        else if (v == MSBDWAUnloadLater && (!next || due < next)) next = due;
        else if (v == MSBDWAUnloadAfterUnlock) gWUHeldByLock = YES;
        WULog(@"(%@) %@ pid %d: %s%@%@", reason, bid, pid, why, v == MSBDWAUnloadLater ? [NSString stringWithFormat:@" (due in %.0f s)", due - now] : @"",
              f.windows == kMSBDWAWindowsHidden ? (MSBDWebAppEngineHoldsForeground(&f) ? @" [windows minimized; its engine keeps it in the foreground]" : @" [windows minimized]") : @"");
        if (v != MSBDWAUnloadNow) {   // (505: it stays: its graphics helper may go)
            double look = WUHelperDecide(bid, &f, now, memoryShort, reason);
            if (look > 0 && (!next || look < next)) next = look;
        }
    }
    NSArray<NSString *> *order = MSBDWebAppPressureOrder(now_);
    if (pressure && order.count > 1) order = @[order.firstObject];
    for (NSString *bid in order) {
        NSDictionary *c = nil;
        for (NSDictionary *d in now_) if ([d[@"id"] isEqualToString:bid]) c = d;
        int pid = [c[@"pid"] intValue];
        NSString *expl = [NSString stringWithFormat:@"web app unloaded (%@)", c[@"why"]];
        BOOL ok = WUTerminate(pid, expl);
        WULog(@"%@ pid %d: %@ -> %@ (hidden %.0f s)", bid, pid, expl, ok ? @"ended" : @"NOT ended", now - [c[@"since"] doubleValue]);
    }
    if (pressure) {
        gWUPressureRound = order.count > 0;
        if (gWUPressureRound) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            gWUPressureRound = NO;
            int level = WUPressureLevel();
            if (level > 1) WUEvaluate(YES, [NSString stringWithFormat:@"memory still short (level %d)", level]);
        });
    }
    if (next > 0) WUScheduleAt(next);
}

static void WUStart(void) {
    if (gWUStarted) return;
    gWUStarted = YES;
    notify_register_dispatch(kMSBDWebAppStateChanged, &gWUNotifyToken, dispatch_get_main_queue(), ^(int token) {
        (void)token;
        WUEvaluate(NO, @"a web app's state changed");
    });
#if MSBD_WEBAPP_HELPER_ENDS
    {   // (505: said a moment after the web app hid, once its picture is packed and its pages have answered)
        static int token;
        notify_register_dispatch(kMSBDWebAppHelperStateChanged, &token, dispatch_get_main_queue(), ^(int t) { (void)t; WUEvaluate(NO, @"a web app's graphics helper"); });
    }
#endif
    {   // (505b, 529: nothing is ended while the iPad is locked)
        static int lockToken;
        notify_register_dispatch("com.apple.springboard.lockstate", &lockToken, dispatch_get_main_queue(), ^(int t) { (void)t; WULockLook(); });
        notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &gWUScreenToken, dispatch_get_main_queue(), ^(int t) { (void)t; WULockLook(); });
    }
    MSBDOnMemoryPressure(^{ if (!gWUPressureRound) WUEvaluate(YES, @"memory warning"); });
    {   // the now playing app started or stopped playing (289b-A6: a pause must count, not 5 min later): MediaRemote's own notification, its name
        // read from the framework (as Control Center's tiles read it); one decision 1 s later for a burst
        void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        void (*reg)(dispatch_queue_t) = mr ? (void (*)(dispatch_queue_t))dlsym(mr, "MRMediaRemoteRegisterForNowPlayingNotifications") : NULL;
        void **note = mr ? dlsym(mr, "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification") : NULL;
        id noteName = note ? (__bridge id)*note : nil;
        NSString *name = [noteName isKindOfClass:[NSString class]] ? noteName : nil;
        if (reg && name) {
            reg(dispatch_get_main_queue());
            [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                unsigned long gen = ++gWUMediaNoteGeneration;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (gen == gWUMediaNoteGeneration) WUEvaluate(NO, @"the now playing app started or stopped playing");
                });
            }];
        } else WULog(@"MediaRemote's playing notification not found: a pause is seen at the next decision (within 5 min)");
    }
    WULog(@"started (unload after %.0f s hidden)", WUAfter());
    WUEvaluate(NO, @"start");
}

#if DEBUG
// The debug triggers "webunload_now" / "webunload_pressure" (MSBDDebugTriggers.x, device rows): start if not yet, then one decision, or the round
// a memory warning runs (the warning itself cannot be made without squeezing the iPad's memory).
void MSBDWebAppUnloadDebugTrigger(BOOL pressure) {
    WUStart();
    WUEvaluate(pressure, pressure ? @"debug trigger: a memory warning's round" : @"debug trigger: decide now");
}
#endif

// SpringBoard's process state of an app as read above, for MSBDWebAppLinks.m (Reynard's start after a web app's link, 273d).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppProcessOf(id app, int *pid, BOOL *onScreen, int *taskRunning) { return WUProcess(app, pid, onScreen, taskRunning); }

void MSBDWebAppUnloadNoteFront(NSString *bundleID) {
    if (!MSBDWebAppIsID(bundleID)) return;
    if (![NSThread isMainThread]) { NSString *b = [bundleID copy]; dispatch_async(dispatch_get_main_queue(), ^{ MSBDWebAppUnloadNoteFront(b); }); return; }
    WUStillAllowed(bundleID);
    WUStart();
}

// SpringBoard started again with web apps still running (it was ended for want of memory itself, say): none of them had been in front since, so nothing watched
// them, and hidden ones kept their hundreds of megabytes just when memory was shortest (695). Looked at once, 20 s after the start; none runs: nothing.
void MSBDWebAppUnloadNoteStart(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSArray<NSString *> *running = WURunningWebApps().allKeys;
        for (NSString *bid in running) WUStillAllowed(bid);
        if (running.count) WUStart();
    });
}

#else
void MSBDWebAppUnloadNoteStart(void) {}
void MSBDWebAppUnloadNoteFront(NSString *bundleID) { (void)bundleID; }
#if DEBUG
void MSBDWebAppUnloadDebugTrigger(BOOL pressure) { (void)pressure; }
#endif
#endif
