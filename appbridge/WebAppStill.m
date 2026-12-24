// WebAppStill.m -- Web Apps (505): the web app's own half of giving back a hidden web app's picture memory (the rule and its reasons:
// common/WebAppHiddenHelperRule.h; SpringBoard's half: statusbar/MSBDWebAppUnload.m). Runs in a web app's own process only (local.webapp.<hex>);
// anywhere else the constructor returns at once.
//  - The engine's graphics helper: its pid from the app layer's own note when a child starts ("GeckoRuntime.ChildProcessDidStart", type "gpu"),
//    its start from the kernel, so SpringBoard can tell it from a later process with the same pid.
//  - When the window hides: one picture of the page's own view (iPadOS's snapshot view: it stands in the display server, never on the disk, and
//    not even the web app can read it); the pages are asked what they would lose (webapps/cookies/WebAppsPacer.sys.mjs, WebAppsPages); then the state is said. A short background
//    task keeps the app awake for that and ends with it. Without SpringBoard's word (a locked or protected web app, the switch off, an older
//    version there) none of it happens.
//  - The picture is shown only when the helper really ended: put over the page before the window is back, taken away by the rule once the new
//    helper's picture stands. A web app whose helper stayed throws it away unseen. Nothing runs while the web app is in front or asleep.
//  - Debug builds write what they did to /tmp/msb-webstill.log; /tmp/msb-webstill-hold holds the seconds (1-20) the web app is kept awake after
//    it hid (the measuring row).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <os/lock.h>
#include <stdlib.h>
#include <sys/sysctl.h>
#include "../common/WebAppsRule.h"
#include "../common/WebAppVsyncRule.h"
#include "../common/WebAppHiddenHelperRule.h"

#if MSBD_WEBAPPS_SHIPPED && MSBD_WEBAPP_HELPER_ENDS

#if DEBUG
static void WSLogLine(NSString *line) {
    FILE *f = fopen("/tmp/msb-webstill.log", "a");
    if (!f) return;
    fprintf(f, "%.3f [%d] %s\n", [[NSDate date] timeIntervalSince1970], getpid(), line.UTF8String);
    fclose(f);
}
#define WSLog(...) WSLogLine([NSString stringWithFormat:__VA_ARGS__])
#else
#define WSLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

// ---- the graphics helper ------------------------------------------------------------------------------------------------------------------
static os_unfair_lock gWSLock = OS_UNFAIR_LOCK_INIT;
static int gWSHelperPid;         // (under the lock: the engine reports a child on the thread that started it)
static double gWSHelperStart;

// When a process started (seconds since 1970, whole), 0: no such process.
static double WSStartOf(int pid) {
    if (pid <= 0) return 0;
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len < sizeof kp || kp.kp_proc.p_pid != pid) return 0;
    return (double)kp.kp_proc.p_starttime.tv_sec;
}
static void WSChildStarted(NSNotification *n) {
    NSNumber *pid = n.userInfo[@"pid"]; NSString *type = n.userInfo[@"processType"];
    if (![pid isKindOfClass:[NSNumber class]] || ![type isKindOfClass:[NSString class]] || ![type isEqualToString:@"gpu"]) return;
    double start = WSStartOf(pid.intValue);
    os_unfair_lock_lock(&gWSLock);
    gWSHelperPid = pid.intValue; gWSHelperStart = start;
    os_unfair_lock_unlock(&gWSLock);
    WSLog(@"graphics helper %d, started %.0f", pid.intValue, start);
}
static void WSHelper(int *pid, double *start) {
    os_unfair_lock_lock(&gWSLock);
    *pid = gWSHelperPid; *start = gWSHelperStart;
    os_unfair_lock_unlock(&gWSLock);
}
static BOOL WSHelperThere(int pid, double start) { return pid > 0 && start > 0 && WSStartOf(pid) == start; }

// ---- what SpringBoard says and hears ------------------------------------------------------------------------------------------------------
static NSString *gWSBundle;
static BOOL WSStillAllowed(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID
        && notify_register_check([@kMSBDWebAppStillAllowedPrefix stringByAppendingString:gWSBundle].UTF8String, &token) != NOTIFY_STATUS_OK) {
        token = NOTIFY_TOKEN_INVALID;
        return NO;
    }
    uint64_t v = 0;
    return notify_get_state(token, &v) == NOTIFY_STATUS_OK && v == 1;
}
static void WSSay(uint64_t raw) {
    static int token = NOTIFY_TOKEN_INVALID;
    static uint64_t said;
    if (token == NOTIFY_TOKEN_INVALID
        && notify_register_check([@kMSBDWebAppHelperStatePrefix stringByAppendingString:gWSBundle].UTF8String, &token) != NOTIFY_STATUS_OK) {
        token = NOTIFY_TOKEN_INVALID;
        return;
    }
    if (raw == said) return;
    if (notify_set_state(token, raw) != NOTIFY_STATUS_OK) return;
    said = raw;
    if (raw) notify_post(kMSBDWebAppHelperStateChanged);   // (nothing to do for SpringBoard when it is taken back: the web app is shown)
}

// ---- the picture --------------------------------------------------------------------------------------------------------------------------
static UIView *gWSStill;                  // the page's picture (nil: none). It stands in the display server; the app may show it but not read it
static CGSize gWSSize;                    // in points, as the page's view was
static CALayer *gWSCover;                 // what holds it over the page: the page's size now, cut at its edges
static __weak UIView *gWSPage;            // the page's view it was taken of
static BOOL gWSHidden, gWSBack;           // hidden now; on the way back with the picture shown
static unsigned long gWSTurn;             // (one hide or one way back: what was started before the next one does nothing any more)
static int gWSHidHelper; static double gWSHidStart, gWSBackAt, gWSFirstPictureAt;
static uint32_t gWSHidContext;            // the hosted layer the old helper drew into
static dispatch_source_t gWSHelperEnd;
static UIBackgroundTaskIdentifier gWSTask;

// The page's view: the engine's own view (nsWindow's ChildView), the largest one shown.
static UIView *WSPageIn(UIView *v, Class page) {
    if (v.hidden || v.alpha < 0.01) return nil;
    if ([v isKindOfClass:page]) return v;
    UIView *best = nil;
    for (UIView *s in v.subviews) {
        UIView *p = WSPageIn(s, page);
        if (p && (!best || p.bounds.size.width * p.bounds.size.height > best.bounds.size.width * best.bounds.size.height)) best = p;
    }
    return best;
}
static UIView *WSPage(BOOL *covered) {
    Class page = objc_getClass("ChildView");
    UIView *best = nil;
    if (covered) *covered = NO;
    if (!page) return nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w.hidden) continue;
            if (covered && w.rootViewController.presentedViewController) *covered = YES;   // (a file chooser, a full-screen video, a sheet, a question)
            UIView *p = WSPageIn(w, page);
            if (p && (!best || p.bounds.size.width * p.bounds.size.height > best.bounds.size.width * best.bounds.size.height)) best = p;
        }
    }
    return best;
}
// The hosted layer the graphics helper draws into (0: none).
static uint32_t WSContextIn(CALayer *l, Class host, int depth) {
    if ([l isKindOfClass:host]) return ((uint32_t (*)(id, SEL))objc_msgSend)(l, sel_registerName("contextId"));
    if (depth <= 0) return 0;
    for (CALayer *s in l.sublayers) { uint32_t c = WSContextIn(s, host, depth - 1); if (c) return c; }
    return 0;
}
static uint32_t WSContext(UIView *page) {
    Class host = objc_getClass("CALayerHost");
    return page && host && [host instancesRespondToSelector:sel_registerName("contextId")] ? WSContextIn(page.layer, host, 6) : 0;
}

static void WSForget(void) {
    [gWSCover removeFromSuperlayer];
    [gWSStill.layer removeFromSuperlayer];
    gWSCover = nil;
    gWSStill = nil;
    gWSBack = NO;
    if (gWSHelperEnd) { dispatch_source_cancel(gWSHelperEnd); gWSHelperEnd = nil; }
}
// One picture of the page as it stands, by iPadOS's own snapshot view. It is the only one an app gets that has the graphics helper's drawing in
// it: iPadOS leaves another process's drawing out of every picture the app itself could read (drawViewHierarchyInRect: a white page).
// nil: the page has no helper's layer now, or iPadOS gave none.
static UIView *WSTake(UIView *page) {
    if (!page.window || !WSContext(page)) return nil;
    UIView *v = [page snapshotViewAfterScreenUpdates:NO];
    return v.layer.contents ? v : nil;
}
// The page may stand in another size than its picture: the picture fills it then (MSBDWebAppStillScale), cut at the page's edges. Looked at with
// every look on the way back: the new size can come after the picture.
static void WSFit(void) {
    CGSize now = gWSPage.bounds.size;
    CGFloat k = MSBDWebAppStillScale(gWSSize.width, gWSSize.height, now.width, now.height);
    if (!gWSCover || k <= 0 || CGSizeEqualToSize(now, gWSCover.bounds.size)) return;
    if (k != 1) WSLog(@"the page is %.0f x %.0f now, its picture %.0f x %.0f: enlarged %.2f times", now.width, now.height, gWSSize.width, gWSSize.height, k);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    gWSCover.frame = (CGRect){ CGPointZero, now };
    gWSStill.layer.frame = CGRectMake(0, 0, gWSSize.width * k, gWSSize.height * k);
    [CATransaction commit];
}
// Over the page, in its own view's layer (no view: touches and keys go to the page as always).
static void WSShow(void) {
    UIView *page = gWSPage;
    CALayer *l = gWSStill.layer;
    if (l && !WSStillAllowed()) { WSForget(); return; }   // (locked since it was taken: not drawn, nor left standing, common/HiddenApps.h)
    if (!l || l.superlayer || !page.window) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    gWSCover = [CALayer layer];
    gWSCover.masksToBounds = YES;
    gWSCover.zPosition = 1000;
    [gWSCover addSublayer:l];
    [page.layer addSublayer:gWSCover];
    WSFit();
    [CATransaction commit];
    WSLog(@"the picture is over the page");
}

// ---- hiding -------------------------------------------------------------------------------------------------------------------------------
static void WSTaskEnd(void) {
    if (gWSTask == UIBackgroundTaskInvalid) return;
    UIBackgroundTaskIdentifier t = gWSTask;
    gWSTask = UIBackgroundTaskInvalid;
    [UIApplication.sharedApplication endBackgroundTask:t];
}
static BOOL WSMicrophone(void) {   // (a call or a recording: the sound session says so; asked only where the engine has made one)
    Class c = objc_getClass("AVAudioSession");
    SEL shared = sel_registerName("sharedInstance"), cat = sel_registerName("category");
    id s = [c respondsToSelector:shared] ? ((id (*)(id, SEL))objc_msgSend)((id)c, shared) : nil;
    NSString *k = [s respondsToSelector:cat] ? ((id (*)(id, SEL))objc_msgSend)(s, cat) : nil;
    return [k isKindOfClass:[NSString class]] && ([k isEqualToString:@"AVAudioSessionCategoryPlayAndRecord"] || [k isEqualToString:@"AVAudioSessionCategoryRecord"]);
}
static void WSAnswered(unsigned long turn, double hidAt, BOOL covered);
static void WSBackWithout(unsigned long turn);
static void WSWaitForPages(unsigned long turn, double hidAt, BOOL covered) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(50 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ WSAnswered(turn, hidAt, covered); });
}
// The pages were asked when the web app hid. One that stays awake after that (music, a long download) runs its pages on: a drawing may have come,
// and the picture shows an old page. So after 40 s awake the answer and the picture are taken back, and its helper stays until the next hide.
// (Counted in steps: a suspended web app does not count on, and one that iPadOS wakes for a moment counts one step, not the time it slept.)
static void WSStayedAwake(unsigned long turn, int left) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (turn != gWSTurn || !gWSHidden || !gWSStill || !WSHelperThere(gWSHidHelper, gWSHidStart)) return;
        if (left > 0) { WSStayedAwake(turn, left - 1); return; }
        WSLog(@"hidden but awake: the helper stays");
        WSSay(0); WSForget();
    });
}
static void WSAnswered(unsigned long turn, double hidAt, BOOL covered) {
    if (turn != gWSTurn) return;
    double now = [[NSDate date] timeIntervalSince1970];
    int bits = 0;
    BOOL said = MSBDWebAppPagesAnswer(getenv(kMSBDWAPagesEnvName), hidAt, &bits);
    if (!said && now - hidAt < kMSBDWAPagesLongest) { WSWaitForPages(turn, hidAt, covered); return; }
    MSBDWebAppHideFacts f = { !WSStillAllowed(), (bits & kMSBDWAPageCanvas) != 0, (bits & kMSBDWAPageVideo) != 0,
                              (bits & kMSBDWAPageCapture) || WSMicrophone(), covered, gWSHidHelper, gWSHidStart };
    BOOL sure = said && !(bits & kMSBDWAPageUnsure);
    WSLog(@"hidden: pages %s (bits %d), covered %d, picture %d, helper %d", said ? "answered" : "did not answer", bits, covered, gWSStill != nil, gWSHidHelper);
    // (not sure what the pages would lose: nothing is said. The web app keeps its helper then, and so when something in it needs the helper: no
    //  picture is kept that nobody will show)
    uint64_t raw = sure ? MSBDWebAppHelperStateFor(&f, gWSStill != nil) : 0;
    if (!raw || (MSBDWebAppHelperStateFrom(raw).flags & kMSBDWAHelperBusy)) WSForget();
    WSSay(raw);
    if (raw && gWSStill) WSStayedAwake(turn, 40);
    double hold = 0;
#if DEBUG
    hold = [[NSString stringWithContentsOfFile:@"/tmp/msb-webstill-hold" encoding:NSUTF8StringEncoding error:nil] doubleValue];
    if (!(hold >= 1 && hold <= 20)) hold = 0;
#endif
    if (hold > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(hold * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (turn == gWSTurn) WSTaskEnd(); });
    else WSTaskEnd();
}
static void WSHid(void) {
    if (gWSHidden) return;
    gWSHidden = YES;
    unsigned long turn = ++gWSTurn;
    double hidAt = [[NSDate date] timeIntervalSince1970];
    int pid = 0; double start = 0;
    WSHelper(&pid, &start);
    BOOL covered = NO;
    // (hidden again before a new helper has drawn: the picture over the page is still the last thing the page showed. It stays, for iPadOS's own
    //  picture of the app and for the next way back; nothing is said, so SpringBoard ends nothing)
    if (gWSBack && gWSStill && !gWSFirstPictureAt && WSStillAllowed()) { gWSBack = NO; WSSay(0); return; }
    UIView *page = WSPage(&covered);
    if (!WSStillAllowed() || !WSHelperThere(pid, start) || !page || page.bounds.size.width < 50 || page.bounds.size.height < 50) {
        WSLog(@"hidden: nothing kept (allowed %d, helper %d, page %d)", WSStillAllowed(), pid, page != nil);
        WSForget(); WSSay(0);
        return;
    }
    WSTaskEnd();
    gWSTask = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"msbd.webapp.still" expirationHandler:^{ WSTaskEnd(); }];
    CFTimeInterval t = CACurrentMediaTime();
    UIView *still = WSTake(page);
    WSForget();   // (after the picture: hidden again while the last one still stood over the page, it is in this one)
    gWSHidHelper = pid; gWSHidStart = start; gWSPage = page; gWSHidContext = WSContext(page);
    WSLog(@"picture %s in %.0f ms", still ? "taken" : "NOT taken", (CACurrentMediaTime() - t) * 1000);
    if (still) {
        gWSStill = still; gWSSize = page.bounds.size;
        // (the helper's end is heard the next time the web app runs at all -- also when iPadOS wakes it unseen for a new App Switcher picture --,
        //  and the picture is in place from then on)
        gWSHelperEnd = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
        if (gWSHelperEnd) {
            dispatch_source_set_event_handler(gWSHelperEnd, ^{
                WSLog(@"the helper ended");
                if (turn == gWSTurn && gWSHidden) WSShow();
                else if (turn + 1 == gWSTurn && !gWSHidden && !gWSBack && gWSStill) WSBackWithout(gWSTurn);
            });
            dispatch_resume(gWSHelperEnd);
        }
    }
    WSWaitForPages(turn, hidAt, covered);
}

// ---- the way back -------------------------------------------------------------------------------------------------------------------------
static void WSLook(unsigned long turn) {
    if (turn != gWSTurn || !gWSBack) return;
    WSFit();
    double now = CACurrentMediaTime();
    if (!gWSFirstPictureAt) {
        uint32_t c = WSContext(gWSPage);
        if (c && c != gWSHidContext) { gWSFirstPictureAt = now; WSLog(@"the new helper's layer is there, %.0f ms after the way back", (now - gWSBackAt) * 1000); }
    }
    // (the pages' clock is the wall's, this one is the screen's)
    double painted = MSBDWebAppPagesPainted(getenv(kMSBDWAPaintedEnvName));
    if (painted > 0) painted += now - [[NSDate date] timeIntervalSince1970];
#if DEBUG
    static double saidPaint; if (painted > 0 && fabs(painted - saidPaint) > 0.005) { saidPaint = painted; WSLog(@"a paint reached the screen, %.0f ms after the way back", (painted - gWSBackAt) * 1000); }
#endif
    if (MSBDWebAppStillMayGo(now, gWSBackAt, NO, gWSFirstPictureAt, painted)) {
        WSLog(@"the picture goes, %.0f ms after the way back", (now - gWSBackAt) * 1000);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        WSForget();
        [CATransaction commit];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(30 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ WSLook(turn); });
}
static void WSBackWithout(unsigned long turn) {   // (shown again, and the helper is gone)
    gWSBack = YES;
    gWSBackAt = CACurrentMediaTime();
    gWSFirstPictureAt = 0;
    WSShow();
    WSLook(turn);
}
static void WSReturns(void) {
    if (!gWSHidden) return;
    gWSHidden = NO;
    unsigned long turn = ++gWSTurn;
    WSSay(0);
    WSTaskEnd();
    if (!gWSStill) { WSForget(); return; }
    if (MSBDWebAppStillMayGo(1, 1, WSHelperThere(gWSHidHelper, gWSHidStart), 0, 0)) {
        // (SpringBoard may have ended it this very moment: the picture is kept a second longer, unseen, and shown if the helper goes)
        WSLog(@"back: the helper is still there");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (turn == gWSTurn && !gWSBack) WSForget(); });
        return;
    }
    WSBackWithout(turn);
}

__attribute__((constructor)) static void WSInit(void) {
    CFBundleRef mainBundle = CFBundleGetMainBundle();
    CFStringRef bidRef = mainBundle ? CFBundleGetIdentifier(mainBundle) : NULL;
    char bid[64] = "";
    if (!bidRef || !CFStringGetCString(bidRef, bid, sizeof bid, kCFStringEncodingUTF8) || !MSBDWAVsyncIsWebAppBundleID(bid)) return;
    gWSBundle = @(bid);
    gWSTask = UIBackgroundTaskInvalid;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserverForName:@"GeckoRuntime.ChildProcessDidStart" object:nil queue:nil usingBlock:^(NSNotification *n) { WSChildStarted(n); }];
    [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { WSHid(); }];
    [nc addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { WSReturns(); }];
}

#endif
