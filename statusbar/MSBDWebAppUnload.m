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
//  - Debug builds: /tmp/msb-webunload-after holds the minutes' replacement in seconds (20-7200) for device rows; every decision is logged
//    ("[webunload]").
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <sys/sysctl.h>
#include <dlfcn.h>
#include "../common/WebAppsRule.h"
#include "../common/WebAppRecord.h"
#include "../common/WebAppUnload.h"
#include "../common/MemoryPressure.h"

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

static uint64_t WUStateOf(NSString *bid) {
    if (!gWUStateTokens) gWUStateTokens = [NSMutableDictionary dictionary];
    NSNumber *t = gWUStateTokens[bid];
    int token = 0;
    if (t) token = t.intValue;
    else {
        NSString *name = [@kMSBDWebAppStatePrefix stringByAppendingString:bid];
        if (notify_register_check(name.UTF8String, &token) != NOTIFY_STATUS_OK) return 0;
        gWUStateTokens[bid] = @(token);
    }
    uint64_t v = 0;
    return notify_get_state(token, &v) == NOTIFY_STATUS_OK ? v : 0;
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
                              [MSBDWebAppEntryForID(record, bid)[@"keepRunning"] isEqual:@YES], 0 };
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
        WULog(@"(%@) %@ pid %d: %s%@%@", reason, bid, pid, why, v == MSBDWAUnloadLater ? [NSString stringWithFormat:@" (due in %.0f s)", due - now] : @"",
              f.windows == kMSBDWAWindowsHidden ? (MSBDWebAppEngineHoldsForeground(&f) ? @" [windows minimized; its engine keeps it in the foreground]" : @" [windows minimized]") : @"");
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
    if (gWUStarted || !MSBDWebAppIsID(bundleID)) return;
    if (![NSThread isMainThread]) { NSString *b = [bundleID copy]; dispatch_async(dispatch_get_main_queue(), ^{ MSBDWebAppUnloadNoteFront(b); }); return; }
    WUStart();
}

#else
void MSBDWebAppUnloadNoteFront(NSString *bundleID) { (void)bundleID; }
#if DEBUG
void MSBDWebAppUnloadDebugTrigger(BOOL pressure) { (void)pressure; }
#endif
#endif
