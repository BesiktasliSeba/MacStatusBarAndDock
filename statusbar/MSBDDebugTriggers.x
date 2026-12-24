// FEATURE: debug-triggers
// MSBDDebugTriggers.x -- M15 diagnostic triggers, probes, and synthetic HID helpers (#if DEBUG only; 0 bytes in FINALPACKAGE=1).
// Linked into MacStatusBarCore.dylib ONLY when FINALPACKAGE != 1 (statusbar/Makefile); retired in Setup Step 9 by msbdctl.

#if DEBUG
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"

#import "MSBDDebugBridge.h"
MSBD_INTERNAL void MSBDSystemMenusLogAboutState(void);   // (174, MSBDSystemMenus.m: the trigger "aboutstate")
MSBD_INTERNAL void MSBDLeg_FB06MeshProbe(NSString *cmd);   // (FB06 probe P4, MSBDLegacyEngines.x: the triggers "fb06mesh_<bundle>" / "fb06mesh_off")
MSBD_INTERNAL void MSBDFinderDropCascadeTest(NSString *spec);   // (261, MSBDNativeWindowFinder.m section DropCascade.h: the trigger "ncas_<what>")

static CFTimeInterval gIdleQuietUntil = 0;
static CFTimeInterval gSMRefUntil = 0;
static CGPoint gSMRefTouchPt = {-1, -1};
static long gSMRefTouchPhase = -1;

// ---- R0_fwd ----
static void DMIdleProbe(void);   // (debug, defined at the end)
static void DMIdleSample(double seconds);   // (debug, defined at the end)
static void DMHangWatch(double seconds);   // (debug, defined at the end)
MSBD_INTERNAL void DMSpanSample(BOOL start, NSString *what);   // (debug, defined at the end: what the main thread waits on inside one call)
static void DMSnapLogHook(void);   // (debug, defined at the end: logs CARenderServerSnapshot's options, F5)
static double gHangWatchLimit = 1.5;   // (stallwatch_: a lower limit for the next watch)
static NSString *DMSampleSym(uintptr_t a);
static void DMRenderFramesLog(double seconds, NSString *what);
static uint32_t DMRenderFrames(void);
static void DMIdleRenderBisect(NSUInteger i, NSArray<UIWindow *> *list);
static void DMIdleChanges(double seconds);   // (debug, defined at the end)
static void DMIdleWindowBisect(NSUInteger i, NSArray<UIWindow *> *list);

// ---- R1_watch ----
// ---- passive watcher (only while /tmp/macstatusbar-watch exists): who hides or fades the status bar? ----
MSBD_INTERNAL BOOL DMWatching(void) {
    static time_t lastCheck = 0;
    static BOOL on = NO;
    time_t now = time(NULL);
    if (now != lastCheck) { lastCheck = now; on = DMTestFlag("/tmp/macstatusbar-watch"); }
    return on;
}

MSBD_INTERNAL void DMWatchLog(NSString *what, id view, double value) {
    static int budget = 600;
    if (budget <= 0 || !DMWatching()) return;
    budget--;
    NSArray *syms = [NSThread callStackSymbols];
    NSMutableArray *images = [NSMutableArray array];
    for (NSUInteger i = 2; i < syms.count && images.count < 7; i++) {
        NSMutableArray *parts = [NSMutableArray array];
        for (NSString *p in [syms[i] componentsSeparatedByString:@" "]) if (p.length) [parts addObject:p];
        if (parts.count >= 2) [images addObject:parts[1]];   // the image (SpringBoard, BigSurCenter.dylib, ...)
    }
    id cc = DMControlCenterController();
    DMLog([NSString stringWithFormat:@"[watch] %@ %p -> %.2f  cc(P=%@ V=%@)  via %@", what, view, value,
           DMBoolStr(cc, @"isPresented"), DMBoolStr(cc, @"isVisible"), [images componentsJoinedByString:@" < "]]);
}

// ---- R2_perf ----
// ---- performance measurement (watcher plan step 0; measurement only) ----
// /tmp/msb-perf switches the timing on WITHOUT the debug extras that /tmp/macstatusbar-debug turns on inside the timed code (the debug flag still
// implies it). Each section of the two watchers is timed and a summary is logged every 10 s: "[perf] 10 s: <section> avg .. max .. (n ..), ...".
MSBD_INTERNAL BOOL DMPerfOn(void) {   // (read once a second)
    static time_t at = 0; static BOOL on = NO; time_t now = time(NULL);
    if (now != at) { at = now; on = DMTestFlag("/tmp/msb-perf") || DMTestFlag("/tmp/macstatusbar-debug"); }
    return on;
}
static DMPerfSlot gPerf[48]; static int gPerfCount = 0;
MSBD_INTERNAL DMPerfSlot *DMPerfSlotFor(const char *name) {
    for (int i = 0; i < gPerfCount; i++) if (gPerf[i].name == name) return &gPerf[i];
    if (gPerfCount < 48) { gPerf[gPerfCount].name = name; return &gPerf[gPerfCount++]; }
    return NULL;
}
MSBD_INTERNAL void DMPerfReport(void) {
    static CFTimeInterval last = 0; CFTimeInterval now = CACurrentMediaTime();
    if (!DMPerfOn()) return;
    if (last == 0) { last = now; return; }
    if (now - last < 10.0) return;
    last = now;
    NSMutableString *line = [NSMutableString stringWithFormat:@"[perf] 10 s: snapshot stages %d hit / %d built, windows %d hit / %d built;", gDMSnapHits, gDMSnapMisses, gDMSnapWinHits, gDMSnapWinMisses];
    gDMSnapHits = gDMSnapMisses = gDMSnapWinHits = gDMSnapWinMisses = 0;
    for (int i = 0; i < gPerfCount; i++) if (gPerf[i].n) {
        [line appendFormat:@" %s avg %.2f max %.1f (n %d),", gPerf[i].name, gPerf[i].sum / gPerf[i].n, gPerf[i].max, gPerf[i].n];
        gPerf[i].sum = gPerf[i].max = 0; gPerf[i].n = 0;
    }
    DMLog(line);
}

// ---- R3a_inject ----
// The window/scene context a synthetic touch should be stamped as belonging to. WebKit's own reference
// always uses `keyWindow` because its target is a normal single-window app; SpringBoard hosts upwards of a
// dozen windows at once (Home Screen, status bar, each MilkyWay/Aerial window, menus, the Dock, ...), and
// `keyWindow` is not reliable there (it can be nil, or an unrelated window). LIVE-CONFIRMED FIX (2026-09-23):
// an earlier version of this used a single global fallback (keyWindow, then "first visible window with a
// context" from an unordered enumeration) regardless of where the touch actually was -- that version's
// touches were provably reaching *some* real UIKit responder (`DMFocusCatcher`'s plain `touchesBegan:`,
// which does not care which window it is in, did react to an injected touch), but never any tap/button
// target that needs `-_enqueueHIDEvent:` to land in the SAME window whose own hit-testing finds it (every
// `UIControl`/icon tap tried came back negative, even at coordinates independently confirmed correct with
// the read-only `pointhunt_` trigger) -- consistent with the context stamp routing to the wrong window's
// queue while a same-process, no-context-needed responder still happened to be reachable. This version
// resolves the SAME window a real touch would hit-test to at that exact point (identical approach to the
// existing `hittest` debug trigger: topmost by window level whose bounds actually contain the point), so
// the stamped context always matches where the event needs to be examined.
static uint32_t DMTouchContextID(CGPoint p) {
    SEL ctxSel = NSSelectorFromString(@"_contextId");
    NSArray<UIWindow *> *windows = [[UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]
        sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) {
            return a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedAscending;
        }];
    for (UIWindow *w in windows) {
        if (w.hidden || w.alpha < 0.01 || ![w respondsToSelector:ctxSel]) continue;
        CGPoint local = [w convertPoint:p fromWindow:nil];
        if (![w pointInside:local withEvent:nil]) continue;
        uint32_t cid = ((unsigned (*)(id, SEL))objc_msgSend)(w, ctxSel);
        if (cid) return cid;
    }
    // Nothing at that exact point (e.g. it is just past every window's edge) -- fall back to whatever
    // window has a context at all, so the event still has somewhere valid to go.
    for (UIWindow *w in windows) {
        if (w.hidden || ![w respondsToSelector:ctxSel]) continue;
        uint32_t cid = ((unsigned (*)(id, SEL))objc_msgSend)(w, ctxSel);
        if (cid) return cid;
    }
    return 0;
}

// EXPERIMENTAL (2026-09-23, testing a specific theory): every UIControl/tap-gesture target tried tonight
// missed (menu rows, a status bar button, a Home Screen icon, a window's own traffic-light buttons) while
// a plain `touchesBegan:`-only responder (DMFocusCatcher) reacted correctly -- consistent with real
// hit-testing consulting a location UIKit was never actually given, rather than the raw finger event's x/y
// this file already sets correctly. `BKSHIDEventDigitizerAttributes` (read-only introspected via
// `methsearch_BKSHIDEventDigitizerAttributes` and `...PathAttributes`, both real, tonight) carries a
// `pathAttributes` array of per-finger `BKSHIDEventDigitizerPathAttributes`, each with its OWN
// `hitTestLocation` -- entirely separate from the finger IOHIDEvent's own x/y. This sets it to the same
// point, once per phase, so a real hit-test path (if one specifically reads this instead of, or in
// addition to, the raw event) has a location to work with.
//
// SAFETY: `BKSHIDEventDigitizerPathAttributes` needs alloc/init to construct, which is normally a red flag
// per this project's own rules -- but unlike the `SBFloatingDockBehaviorAssertion` precedent that crashed
// SpringBoard (a lifecycle-managed object whose `dealloc` assumed a prior add/remove pairing this project
// never gave it), everything found on this class via read-only `methsearch_` is a plain value object: only
// property getters/setters (`touchIdentifier`, `hitTestLocation`, `zGradient`, ...), `isEqual:`,
// `copyWithZone:`, `appendDescriptionToFormatter:` -- no register/unregister pair, no assertion semantics,
// nothing that looks like it expects a matched teardown call. Built as a SINGLE instance per phase (never
// looped), wrapped in `@try`/`@catch`, and every step logged so a failure is immediately visible in
// `/tmp/macstatusbar.log` rather than silent.
static void DMSetDigitizerHitTestLocation(void *handEvent, CGPoint p, DMTouchPhase phase) {
    static Class pathAttrsClass = Nil;
    static BOOL classChecked = NO;
    if (!classChecked) {
        classChecked = YES;
        pathAttrsClass = objc_getClass("BKSHIDEventDigitizerPathAttributes");
        DMLog([NSString stringWithFormat:@"[touch2][hittest-loc] BKSHIDEventDigitizerPathAttributes class %@", pathAttrsClass ? @"found" : @"MISSING"]);
    }
    if (!pathAttrsClass) return;
    @try {
        id attrs = BKSHIDEventGetDigitizerAttributes(handEvent);
        if (!attrs) { DMLog(@"[touch2][hittest-loc] BKSHIDEventGetDigitizerAttributes returned nil"); return; }

        id pathAttrs = [[pathAttrsClass alloc] init];
        if (!pathAttrs) { DMLog(@"[touch2][hittest-loc] alloc/init of path attributes failed"); return; }

        if ([pathAttrs respondsToSelector:@selector(setTouchIdentifier:)])
            [pathAttrs setValue:@(2) forKey:@"touchIdentifier"];   // matches the finger's own identity/index (2) used above
        if ([pathAttrs respondsToSelector:@selector(setHitTestLocation:)])
            [pathAttrs setValue:[NSValue valueWithCGPoint:p] forKey:@"hitTestLocation"];

        if ([attrs respondsToSelector:@selector(setPathAttributes:)])
            [attrs setValue:@[pathAttrs] forKey:@"pathAttributes"];

        static int loggedCount = 0;
        if (loggedCount++ < 8) {
            DMLog([NSString stringWithFormat:@"[touch2][hittest-loc] phase %d set hitTestLocation %@ on path attrs, attached to hand attrs %@",
                   (int)phase, NSStringFromCGPoint(p), attrs]);
        }
    } @catch (NSException *e) {
        DMLog([NSString stringWithFormat:@"[touch2][hittest-loc] EXCEPTION: %@ -- %@", e.name, e.reason]);
    }
}

// One IOHIDEvent (hand + one appended finger) for one phase of a touch, delivered straight into this
// process's own UIApplication event queue. p is a plain screen point (UIScreen.mainScreen's coordinate
// space, same as everywhere else in this file) -- no coordinate-system guessing needed, unlike the old
// system-dispatch attempt's `map` parameter.
static void DMSendDigitizerPhase(CGPoint p, DMTouchPhase phase) {
    static void *(*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void *(*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void (*append)(void *, void *, uint32_t) = NULL;
    static void (*setInt)(void *, uint32_t, int) = NULL;
    static void (*setFloat)(void *, uint32_t, double) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*sysDispatch)(HIDClientRef2, void *) = NULL;
    static HIDClientRef2 sysClient = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(iokit, "IOHIDEventCreateDigitizerEvent");
        createFinger = dlsym(iokit, "IOHIDEventCreateDigitizerFingerEvent");
        append = dlsym(iokit, "IOHIDEventAppendEvent");
        setInt = dlsym(iokit, "IOHIDEventSetIntegerValue");
        setFloat = dlsym(iokit, "IOHIDEventSetFloatValue");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID");
        sysDispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) sysClient = create(kCFAllocatorDefault);
        DMLog([NSString stringWithFormat:@"[touch2] hand=%d finger=%d append=%d setInt=%d setFloat=%d enqueue=%d sysClient=%d sysDispatch=%d",
               createHand != NULL, createFinger != NULL, append != NULL, setInt != NULL, setFloat != NULL,
               [[UIApplication sharedApplication] respondsToSelector:NSSelectorFromString(@"_enqueueHIDEvent:")],
               sysClient != NULL, sysDispatch != NULL]);
    });
    if (!createHand || !createFinger || !append) return;
    UIApplication *app = [UIApplication sharedApplication];
    SEL enqueueSel = NSSelectorFromString(@"_enqueueHIDEvent:");
    BOOL canEnqueue = [app respondsToSelector:enqueueSel];
    uint32_t contextID = DMTouchContextID(p);
    if (!contextID) { DMLog(@"[touch2] no window context available"); return; }

    // kIOHIDDigitizerEventTouch=0x2, ...Position=0x4, ...Identity=0x20, ...Attribute=0x40 (from the real
    // IOHIDEventTypes.h enum, cross-checked against KIF's and WebKit's own copies of the same header).
    uint32_t mask; BOOL hasFinger;
    switch (phase) {
        case DMTouchDown: mask = 0x2 | 0x20; hasFinger = YES; break;                 // touch | identity, range still up
        case DMTouchMove: mask = 0x4 | 0x40; hasFinger = YES; break;                 // position | attribute
        default:          mask = 0x2 | 0x20; hasFinger = NO;  break;                 // touch | identity, lifting
    }
    BOOL handTouching = hasFinger;   // "hand" (the whole gesture) is touching whenever the finger is down or moving

    uint64_t now = mach_absolute_time();
    void *hand = createHand(kCFAllocatorDefault, now, 3 /* kIOHIDDigitizerTransducerTypeHand */, 0, 0, mask, 0, 0, 0, 0, 0, 0, NO, handTouching, 0);
    if (!hand) return;
    if (setInt) setInt(hand, 0xb0019, 1);   // kIOHIDEventFieldDigitizerIsDisplayIntegrated

    void *finger = createFinger(kCFAllocatorDefault, now, 2, 2, mask, p.x, p.y, 0, 0, 0, hasFinger, hasFinger, 0);
    if (finger) {
        if (setFloat) {
            setFloat(finger, 0xb0014, 5.0);   // kIOHIDEventFieldDigitizerMajorRadius
            setFloat(finger, 0xb0015, 5.0);   // kIOHIDEventFieldDigitizerMinorRadius
            setFloat(finger, 0xb001a, 0.0);   // kIOHIDEventFieldDigitizerQualityRadiiAccuracy
        }
        append(hand, finger, 0);
        CFRelease(finger);
    }

    // Stamp the target window/scene context either way (harmless for the system-dispatch path, required
    // for -_enqueueHIDEvent:). Two delivery paths are tried because it is not yet confirmed on 15.6.1 which
    // one UIKit actually honours for a self-injected digitizer event: -_enqueueHIDEvent: is what WebKit's
    // own real-device UI test harness uses (see the long comment above), but that harness runs inside a
    // process launched under testmanagerd, which may carry a debugger/test entitlement that plain SpringBoard
    // does not have even under a jailbreak's codesign bypass -- if so it would silently no-op exactly like
    // what was observed live (no crash, no effect). The system-wide client dispatch is what the working
    // keyboard injection above already uses successfully on this exact device, so pairing it with the same
    // context stamp (which the OLD, broken touch attempt never set) is the other real candidate.
    BKSHIDEventSetDigitizerInfo(hand, contextID, 0, 0, NULL, 0, 0);
    if (setSender) setSender(hand, 0xDEFACEDBEEFFECE5ULL);
    DMSetDigitizerHitTestLocation(hand, p, phase);
    // Only ONE delivery path is used per call, not both: sending the same down/up through two independent
    // pipelines (the system-wide HID client AND direct in-process enqueue) risks UIKit seeing two unrelated
    // touch-tracking sessions instead of one continuous gesture, which would explain a real, reproducible
    // symptom found live -- DMFocusCatcher's plain `touchesBegan:` (fires on contact alone, no down/up
    // continuity needed) reacted correctly to an injected touch, but every `UIControl`/tap-gesture target
    // tried (menu rows, a status bar button, a Home Screen icon) did not, even at coordinates independently
    // confirmed correct via the read-only `pointhunt_` trigger. `-_enqueueHIDEvent:` alone is what WebKit's
    // own real-device UI test harness uses for exactly this (real taps AND drags), so it is tried first,
    // cleanly, with the system-wide dispatch only as a fallback if this process ever lacks the selector,
    // rather than sent alongside it.
    if (canEnqueue) {
        ((void (*)(id, SEL, void *))objc_msgSend)(app, enqueueSel, hand);
    } else if (sysClient && sysDispatch) {
        DMLog(@"[touch2] no _enqueueHIDEvent:, falling back to system-wide dispatch");
        sysDispatch(sysClient, hand);
    }
    CFRelease(hand);
}

// ---- single tap: down, a short real hold, up ----
static void DMInjectTap(CGPoint p) {
    DMLog([NSString stringWithFormat:@"[touch2] tap at (%.0f, %.0f)", p.x, p.y]);
    dispatch_async(dispatch_get_main_queue(), ^{
        DMSendDigitizerPhase(p, DMTouchDown);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(70 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            DMSendDigitizerPhase(p, DMTouchUp);
            DMLog(@"[touch2] tap complete");
        });
    });
}

// ---- drag: down at `from`, a real-time-paced sequence of move events tracing a straight line to `to`
// over `durationMs`, then up. Steps are ~16ms apart (60Hz, matching a real touch's report rate) so a
// resize handle or a system gesture recognizer that looks at velocity/duration sees a real-looking drag,
// not a single instantaneous jump. Chained via dispatch_after on the main queue (never blocks/sleeps a
// thread) because -_enqueueHIDEvent: -- like any UIApplication/UIKit call -- must happen on the main thread. ----
static void DMInjectDragStep(CGPoint from, CGPoint to, int stepIndex, int stepCount, double stepMs) {
    if (stepIndex <= 0) {
        DMSendDigitizerPhase(from, DMTouchDown);
    } else if (stepIndex >= stepCount) {
        DMSendDigitizerPhase(to, DMTouchUp);
        DMLog(@"[touch2] drag complete");
        return;
    } else {
        double t = (double)stepIndex / (double)stepCount;
        DMSendDigitizerPhase(CGPointMake(from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t), DMTouchMove);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(stepMs * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        DMInjectDragStep(from, to, stepIndex + 1, stepCount, stepMs);
    });
}
static void DMInjectDrag(CGPoint from, CGPoint to, double durationMs) {
    int stepCount = MAX(2, (int)(durationMs / 16.0));
    double stepMs = durationMs / stepCount;
    DMLog([NSString stringWithFormat:@"[touch2] drag (%.0f,%.0f) -> (%.0f,%.0f) over %.0fms, %d steps",
           from.x, from.y, to.x, to.y, durationMs, stepCount]);
    dispatch_async(dispatch_get_main_queue(), ^{
        DMInjectDragStep(from, to, 0, stepCount, stepMs);
    });
}

// ---- R3b_ready ----
// The first injected touch after SpringBoard starts used to go wrong (it landed at (0, 768), and once it stayed down: a long press on the Dock
// put the Home Screen into jiggle mode) -- the one-time look-up of the touch screen's sender ID ran while that first touch was being sent. So the
// set-up is done first and the first touch goes 0.4 s later; every later touch goes at once.
MSBD_INTERNAL void DMSysTouchReady(void (^go)(void)) {
    static BOOL warm = NO;
    if (warm) { go(); return; }
    warm = YES;
    DMSysTouch(CGPointZero, DMTouchWarm);
    // and a first, throw-away tap where it does nothing -- the first touch itself still got lost now and then (iPad 2: a red light press that did
    // nothing). It used to go to the empty middle of the status bar (y = 6); in landscape, right after a respring, that first touch at the top edge
    // brought the Cover Sheet down (iPad 2 cross-test, reproduced twice). Now it goes to the middle of the screen, onto a small invisible window of
    // ours that swallows it, so it can do nothing in any orientation.
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGPoint idle = CGPointMake(round(sc.width / 2.0), round(sc.height / 2.0));
    static UIWindow *shield = nil;
    {
        UIWindowScene *scene = MSBDMainWindowScene();   // (on the iPad's own screen, where the throw-away touch goes)
        shield = scene ? [[UIWindow alloc] initWithWindowScene:scene] : [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds]; DMSnapInvalidate();
        shield.frame = CGRectMake(idle.x - 60.0, idle.y - 60.0, 120.0, 120.0);
        shield.windowLevel = 100000.0;
        UIViewController *vc = [UIViewController new];
        UIControl *eat = [[UIControl alloc] initWithFrame:shield.bounds];
        eat.backgroundColor = [UIColor colorWithWhite:0 alpha:0.011];   // (not clear: a clear view can let the touch through)
        [eat addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMLog(@"[touchsys] the throw-away tap landed on our shield"); }] forControlEvents:UIControlEventTouchDown];
        vc.view = eat;
        shield.rootViewController = vc;
        shield.hidden = NO;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ shield.hidden = YES; shield = nil; });
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSysTouch(idle, DMTouchDown); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.28 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSysTouch(idle, DMTouchUp); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSysTouch(idle, DMTouchUp); });
    DMLog([NSString stringWithFormat:@"[touchsys] set up (first injected touch since SpringBoard started): a throw-away tap at %@, then the real one in 0.9 s", NSStringFromCGPoint(idle)]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), go);
}

// ---- R3c_tapdrag ----
static double gSysTapHoldMs = 80;   // tapsys_<x>_<y>_<ms>: how long the finger stays down (default 80 ms)
static void DMSysTap(CGPoint p) {
    DMLog([NSString stringWithFormat:@"[touchsys] tap at (%.0f, %.0f), orientation %ld", p.x, p.y, DMRealInterfaceOrientation()]);
    DMSysTouch(p, DMTouchDown);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(gSysTapHoldMs * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTouch(p, DMTouchUp); DMSysTouchSecondUp(p); });
}
static double gSysDragEndHoldMs = 0;   // (dragsys_'s 7th value: the finger rests at the end before it lifts -- spring-loaded folders, hovering)
static int gSysDragCurve = 0;          // (dragedge_ / dragmulti_: 1 = ease out, the finger slows down before it stops, as a real one does before a hold; 2 = rise, then a sideways flick)
static int gSysDragFingers = 1;        // (dragmulti_: that many fingers side by side, kSysDragSpread apart, all moving together)
static const double kSysDragSpread = 70.0;
static void DMSysDragAt(CGPoint c, int fingers, DMTouchPhase phase) {
    CGPoint pts[5];
    int n = MAX(1, MIN(fingers, 5));
    for (int i = 0; i < n; i++) pts[i] = CGPointMake(c.x + (i - (n - 1) / 2.0) * kSysDragSpread, c.y);
    DMSysTouchN(pts, n, phase);
}
static void DMSysDrag(CGPoint from, CGPoint to, double ms, double holdMs) {   // holdMs: the finger rests first (a table's grab handle, a long press)
    int steps = MAX(4, (int)(ms / 8.0));   // (8 ms: the touch screen reports at 120 Hz)
    int curve = gSysDragCurve, fingers = gSysDragFingers; gSysDragCurve = 0; gSysDragFingers = 1;
    DMLog([NSString stringWithFormat:@"[touchsys] drag (%.0f,%.0f) -> (%.0f,%.0f) in %.0f ms after a %.0f ms hold%@%@", from.x, from.y, to.x, to.y, ms, holdMs, curve ? @", easing out" : @"", fingers > 1 ? [NSString stringWithFormat:@", %d fingers", fingers] : @""]);
    DMSysDragAt(from, fingers, DMTouchDown);
    for (int i = 1; i <= steps; i++) {
        double t = (double)i / steps;
        if (curve == 1) t = 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t);   // (ease out: fast at first, slowing to a stop)
        CGPoint q = CGPointMake(from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t);
        if (curve == 2) q = t <= 0.25 ? CGPointMake(from.x, from.y + (to.y - from.y) * t / 0.25) : CGPointMake(from.x + (to.x - from.x) * (t - 0.25) / 0.75, to.y);   // (rise, then a sideways flick: a real side swipe from the bottom edge)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((holdMs + ms / steps * i) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(q, fingers, DMTouchMove); });
    }
    double endHold = gSysDragEndHoldMs; gSysDragEndHoldMs = 0;
    for (double t = 8; t < endHold; t += 8)   // (resting: the exact same point every frame -- the touch stays alive at a true zero velocity, so
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((holdMs + ms + t) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(to, fingers, DMTouchMove); });   //  the pause is read as a pause, not as a sideways arc from any wobble)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((holdMs + ms + 16 + endHold) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        DMSysDragAt(to, fingers, DMTouchUp);
        if (fingers == 1) DMSysTouchSecondUp(to);
        else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(to, fingers, DMTouchUp); });
    });
}

// ---- R3d_keys ----
// ---- debug (Keyboard Phase): keys_<spec> presses keys like a hardware keyboard, for tests ----
// spec: tokens separated by ','; a token is modifiers joined with '-' then the key, e.g. "c-space" (Cmd+Space), "c-tab", "c-h", "g-h" (globe+H),
// "s-a", "hello" (types the letters one by one), "ret", "esc", "del", "up"/"down"/"left"/"right", "p<ms>" pauses, "hold-c-<ms>" holds Cmd.
// Modifiers: c Cmd, s Shift, a Option, t Control, g globe/Fn. Only while a hardware keyboard is attached, unless the spec starts with "force," (see DMPostKey).
static void DMPostKeyRaw(uint32_t page, uint32_t usage, BOOL down) {
    static HIDClientRef client = NULL;
    static void *(*createKey)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, int, uint32_t) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*dispatchEv)(HIDClientRef, void *) = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createKey = dlsym(iokit, "IOHIDEventCreateKeyboardEvent");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID");
        dispatchEv = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) client = create(kCFAllocatorDefault);
    });
    if (!client || !createKey || !dispatchEv) return;
    void *event = createKey(kCFAllocatorDefault, mach_absolute_time(), page, usage, down, 0);
    if (!event) return;
    if (setSender) setSender(event, DMKeyboardSenderID());
    dispatchEv(client, event);
    CFRelease(event);
}
static uint32_t DMUsageForKeyName(NSString *k) {
    if (k.length == 1) {
        unichar ch = [k characterAtIndex:0];
        if (ch >= 'a' && ch <= 'z') return 0x04 + (ch - 'a');
        if (ch >= '1' && ch <= '9') return 0x1E + (ch - '1');
        if (ch == '0') return 0x27;
        if (ch == '_') return 0x2C;   // (a space inside a word: "_")
        if (ch == '.') return 0x37;
        if (ch == '/') return 0x38;
        if (ch == '`') return 0x35;
    }
    if ([k isEqualToString:@"left"]) return 0x50;   // (the Left Arrow's usage -- the table below said 0x4E, Page Down: keys_t-left sent Control-Page Down)
    if ([k isEqualToString:@"pgdn"]) return 0x4E;
    NSDictionary *named = @{@"ret": @0x28, @"esc": @0x29, @"del": @0x2A, @"tab": @0x2B, @"space": @0x2C, @"right": @0x4F, @"left": @0x4E, @"down": @0x51, @"up": @0x52,
                            @"f1": @0x3A, @"caps": @0x39, @"period": @0x37, @"slash": @0x38, @"grave": @0x35, @"comma": @0x36, @"equal": @0x2E, @"minus": @0x2D,
                            @"nonus": @0x64};   // (nonus: the ISO extra key, HID 0x64 -- an Apple ISO keyboard's top-left key)
    NSNumber *n = named[k];
    return n ? n.unsignedIntValue : 0;
}
static void DMKeysSpec(NSString *spec) {
    BOOL force = [spec hasPrefix:@"force,"];
    if (force) spec = [spec substringFromIndex:6];
    if (!force && !DMHardwareKeyboardAttached()) { DMLog(@"[keys] keys_ skipped: no hardware keyboard (use keys_force,...)"); return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        for (NSString *tok in [spec componentsSeparatedByString:@","]) {
            if (!tok.length) continue;
            if ([tok hasPrefix:@"p"] && tok.length > 1 && isdigit([tok characterAtIndex:1])) { usleep((useconds_t)([[tok substringFromIndex:1] intValue] * 1000)); continue; }
            BOOL hold = [tok hasPrefix:@"hold-"];
            NSArray *parts = [(hold ? [tok substringFromIndex:5] : tok) componentsSeparatedByString:@"-"];
            NSString *key = parts.lastObject;
            NSMutableArray *mods = [NSMutableArray array];   // (page, usage) pairs
            for (NSUInteger i = 0; i + 1 < parts.count; i++) {
                NSString *m = parts[i];
                if ([m isEqualToString:@"c"]) [mods addObject:@[@7, @0xE3]];
                else if ([m isEqualToString:@"s"]) [mods addObject:@[@7, @0xE1]];
                else if ([m isEqualToString:@"a"]) [mods addObject:@[@7, @0xE2]];
                else if ([m isEqualToString:@"t"]) [mods addObject:@[@7, @0xE0]];
                else if ([m isEqualToString:@"g"]) [mods addObject:@[@0xFF, @0x03]];   // Apple vendor top-case page: Fn / globe
            }
            for (NSArray *m in mods) { DMPostKeyRaw([m[0] unsignedIntValue], [m[1] unsignedIntValue], YES); usleep(15000); }
            if (hold) { usleep((useconds_t)([key intValue] * 1000)); }
            else if (mods.count == 0 && key.length > 1 && !DMUsageForKeyName(key)) {   // a word: its letters one by one
                for (NSUInteger i = 0; i < key.length; i++) {
                    uint32_t u = DMUsageForKeyName([key substringWithRange:NSMakeRange(i, 1)]);
                    if (!u) continue;
                    DMPostKeyRaw(7, u, YES); usleep(12000); DMPostKeyRaw(7, u, NO); usleep(25000);
                }
            } else {
                uint32_t u = DMUsageForKeyName(key);
                if (u) { DMPostKeyRaw(7, u, YES); usleep(20000); DMPostKeyRaw(7, u, NO); usleep(15000); }
                else if (!mods.count) DMLog([NSString stringWithFormat:@"[keys] unknown key %@", key]);
            }
            for (NSArray *m in mods.reverseObjectEnumerator) { DMPostKeyRaw([m[0] unsignedIntValue], [m[1] unsignedIntValue], NO); usleep(15000); }
            usleep(60000);
        }
        DMLog([NSString stringWithFormat:@"[keys] keys_ sent: %@%@", force ? @"(forced) " : @"", spec]);
    });
}

// ---- R4_testmach ----
// ---- debug aids (only while /tmp/macstatusbar-debug exists) ----
static BOOL DMDebugOn(void) { return DMTestFlag("/tmp/macstatusbar-debug"); }

// ---- external display (HDMI / AirPlay) evidence, log only (debug builds, while the debug flag exists) ----
// On iPadOS 15 SpringBoard gives the external display to ONE app: SBExternalDisplayController adds an update to every main-display
// transition (-slaveTransactionsForTransitionRequest:) and SBExternalDisplayPresenter -updateToConfiguration:withForegroundApp: hosts that
// app's external-display scene (its UIWindowSceneSessionRoleExternalDisplay scene; the app sees UIScreen didConnect / a new UIWindowScene).
// The foreground app comes from the main display's layout (the full-screen app); an app inside a window is not part of that layout.
// These hooks only log what SpringBoard decides ([extdisplay]), for the hand test with a TV/monitor connected.
static NSString *DMExtAppName(id app) { if (!app) return @"(none)"; NSString *b = nil; @try { b = [app valueForKey:@"bundleIdentifier"]; } @catch (id e) {} return b ?: NSStringFromClass([app class]); }
static NSString *DMExtFrontWindowBundle(void);
%group ExtDisplayLog
%hook SBExternalDisplayPresenter
- (id)updateToConfiguration:(id)config withForegroundApp:(id)app {
    if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] presenter update: foreground app %@ (full-screen app %@, front window %@), config %@", DMExtAppName(app), DMExtAppName(DMFrontApp()), DMExtFrontWindowBundle(), config ? NSStringFromClass([config class]) : @"nil"]);
    return %orig;
}
%end
%hook SBExternalDisplayController
- (BOOL)_application:(id)app canAccessDisplay:(id)display {
    BOOL r = %orig;
    if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] can %@ use the display: %d", DMExtAppName(app), r]);
    return r;
}
- (BOOL)_shouldConnectDisplayNow:(id)x {
    BOOL r = %orig;
    if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] connect the display now: %d", r]);
    return r;
}
%end
%hook SBExternalDisplayManager
- (void)displayMonitor:(id)m didConnectIdentity:(id)identity withConfiguration:(id)config {
    if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] display connected: %@", identity]);
    %orig;
}
- (void)displayMonitor:(id)m willDisconnectIdentity:(id)identity {
    if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] display disconnecting: %@", identity]);
    %orig;
}
%end
%end
static NSString *DMExtFrontWindowBundle(void) { UIView *st = DMTopStage(); return st ? (DMStageBundle(st) ?: @"?") : @"(none)"; }
static void DMExtDisplayLogInit(void) {
    struct { const char *cls, *sel, *types; } need[] = {
        {"SBExternalDisplayPresenter", "updateToConfiguration:withForegroundApp:", "@32@0:8@16@24"},
        {"SBExternalDisplayController", "_application:canAccessDisplay:", "B32@0:8@16@24"},
        {"SBExternalDisplayController", "_shouldConnectDisplayNow:", "B24@0:8@16"},
        {"SBExternalDisplayManager", "displayMonitor:didConnectIdentity:withConfiguration:", "v40@0:8@16@24@32"},
        {"SBExternalDisplayManager", "displayMonitor:willDisconnectIdentity:", "v32@0:8@16@24"}};
    for (size_t i = 0; i < sizeof(need) / sizeof(need[0]); i++) {
        Class c = objc_getClass(need[i].cls); Method m = c ? class_getInstanceMethod(c, sel_registerName(need[i].sel)) : NULL;
        if (!m || strcmp(method_getTypeEncoding(m), need[i].types) != 0) { DMLog([NSString stringWithFormat:@"[extdisplay] %s %s not as expected: no display logging", need[i].cls, need[i].sel]); return; }
    }
    %init(ExtDisplayLog);
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification, UIScreenModeDidChangeNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            if (DMDebugOn()) DMLog([NSString stringWithFormat:@"[extdisplay] SpringBoard %@: %@ (screens now %lu)", note.name, note.object, (unsigned long)[UIScreen screens].count]);
        }];
}

// Debug (1.6.0, the app icon left behind after an Aerial -> Stage Manager engine switch: A12Z 27 Oct, iPad 2 28 Oct): the icon-zoom overlays the
// window cards get and lose, and the Dock icons hidden for a zoom, with who asked them (flag /tmp/msb-iconzoomwatch); iconzoomstate_<bundle> reads
// that app's icon views and the cards' overlays now.
@interface SBFluidSwitcherSpaceOverlayAccessoryView : UIView
@end
static void DMIconZoomCallers(NSString *what) {
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
    DMLog(what);
    NSMutableArray<NSNumber *> *a = [NSMutableArray array];
    for (NSUInteger i = 1; i < ret.count && i < 9; i++) [a addObject:ret[i]];
    dispatch_async(dispatch_get_main_queue(), ^{ for (NSNumber *n in a) DMSymbolize(n.unsignedLongLongValue); });
}
static NSMapTable<CADisplayLink *, NSString *> *gDMLinkTargets;   // (debug: each display link's target class and selector)
static NSMapTable<CADisplayLink *, NSString *> *gDMLinks;   // (debug, idleprobe: every display link added to a run loop, and who added it)
// Debug (Reddit, iPad 6 15.7, 11 Nov: a huge Apple logo with the corner-swipe screenshot): the corner swipe's screenshot path on 15+, for device
// tests. A touch injected at a bottom corner has no edge type (the touch screen's firmware gives a real finger one), and UIKit's edge-type feature
// fails every corner swipe at its first touch (the recognizer's debugDictionary: _UISEEdgeTypeFailGestureFeature failed, M1 15.6.1). With the test
// flag /tmp/msb-forcecorner: such a touch gets the back-projection type (1); every corner finger gesture but the screenshot's bottom-left one fails
// at its first touch (Quick Note's never opens); SpringBoard's corner classifier and the recognizer's -_shouldBegin, which still say no to the
// injected touch, are made to say yes; SpringBoard's own corner gesture runs from there up to its placeholder chrome (its commit is not reached
// this way: the editor never opens). shotprobe (with the debug flag): the corner recognizers' states, and the placeholder chrome's status bar with
// our logo in it at each layout of the gesture's root view controller. Debug builds only (the whole group and its %init are under #if DEBUG).
static void DMShotProbeDump(UIViewController *vc, NSString *why) {   // (logged when what it reads changed: the root lays out at every frame of the gesture)
    Ivar iv = class_getInstanceVariable([vc class], "_chromePlaceholderStatusBar");
    UIView *bar = iv ? object_getIvar(vc, iv) : nil;
    NSMutableString *out = [NSMutableString stringWithFormat:@"[shotprobe] %@: placeholder status bar %@ %p frame %@ window %@", why, bar ? NSStringFromClass([bar class]) : @"none", bar, bar ? NSStringFromCGRect(bar.frame) : @"-", bar.window ? NSStringFromClass([bar.window class]) : @"-"];
    for (UIView *u = bar.superview; u && out.length < 1400; u = u.superview) [out appendFormat:@" < %@ %@", NSStringFromClass([u class]), NSStringFromCGRect(u.frame)];
    NSMutableArray *st = bar ? [NSMutableArray arrayWithObject:bar] : [NSMutableArray array];
    Class fgc = DMSBClass("_UIStatusBarForegroundView");
    for (int n = 0; st.count && n < 400; n++) {
        UIView *v = st.lastObject; [st removeLastObject];
        if (fgc && [v isKindOfClass:fgc]) {
            UILabel *logo = objc_getAssociatedObject(v, kLogoKey);
            [out appendFormat:@"\n[shotprobe]   foreground %p bounds %@; our logo %@ font %.1f pt hidden %d; the bar's height for our items %.1f", v, NSStringFromCGRect(v.bounds), logo ? NSStringFromCGRect(logo.frame) : @"none", logo.font.pointSize, logo.hidden, DMBarCopyHeight(v)];
        }
        for (UIView *c in v.subviews) [st addObject:c];
    }
    static NSString *last; if ([out isEqualToString:last] && ![why hasPrefix:@"before"]) return;
    last = [out copy]; DMLog(out);
}
%group ShotProbe
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
    // (the test flag: a touch injected at a bottom corner carries no edge type -- the touch screen's firmware sets it on a real finger -- and UIKit's
    //  edge-type feature fails every corner swipe at once (debugDictionary: _UISEEdgeTypeFailGestureFeature failed). Given the back-projection type,
    //  1, UIKit works out the touched edges itself and that feature passes; the classifier and -_shouldBegin below still need the flag.)
    if (event.type == UIEventTypeTouches && DMTestFlag("/tmp/msb-forcecorner")) {
        SEL get = NSSelectorFromString(@"_edgeType"), set = NSSelectorFromString(@"_setEdgeType:");
        for (UITouch *t in event.allTouches) {
            if (t.phase != UITouchPhaseBegan || !t.window || ![t respondsToSelector:get] || ![t respondsToSelector:set]) continue;
            if (((long (*)(id, SEL))objc_msgSend)(t, get) != 0) continue;
            UIScreen *sc = t.window.screen; CGPoint p = [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:sc.coordinateSpace]; CGSize b = sc.bounds.size;
            if (p.y < b.height - 40.0 || (p.x > 40.0 && p.x < b.width - 40.0)) continue;
            ((void (*)(id, SEL, long))objc_msgSend)(t, set, 1);
            DMLog([NSString stringWithFormat:@"[shotprobe] the test flag gives the touch at %@ (screen) the back-projection edge type", NSStringFromCGPoint(p)]);
        }
    }
    %orig;
}
%end
%hook SBCornerFingerGestureClassifier
- (BOOL)classifySwipeWithOffsettedAngle:(double)angle distanceToCorner:(double)d portrait:(BOOL)portrait {
    // (the test flag: SpringBoard's classifier of a corner swipe's path says no to the injected one -- the edge type above is not the only thing a
    //  real finger brings -- and says yes with the flag, so the screenshot's own path runs from the gesture's start)
    BOOL r = %orig;
    if (!DMTestFlag("/tmp/msb-forcecorner")) return r;
    DMLog([NSString stringWithFormat:@"[shotprobe] corner classifier: angle %.3f distance %.1f portrait %d -> %d%@", angle, d, portrait, r, r ? @"" : @" (the test flag says yes)"]);
    return YES;
}
%end
%hook SBCornerFingerPanGestureRecognizer
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    %orig;
    if (!DMTestFlag("/tmp/msb-forcecorner")) return;
    {   // (the test flag: only the screenshot's bottom-left finger gesture may run -- every other corner finger gesture, Quick Note's among them, fails
        //  at once, so a forced classifier never opens Quick Note: M1, 12 Nov 00:14, it did)
        id mgr = DMCall([UIApplication sharedApplication], @"interactiveScreenshotGestureManager");
        Ivar iv = mgr ? class_getInstanceVariable([mgr class], "_bottomLeftFingerGestureRecognizer") : NULL;
        if (!iv || object_getIvar(mgr, iv) != self) { ((UIGestureRecognizer *)self).state = UIGestureRecognizerStateFailed; return; }
    }
    UITouch *t = touches.anyObject;
    SEL et = NSSelectorFromString(@"_edgeType"), ea = NSSelectorFromString(@"_edgeAim");
    long edge = [t respondsToSelector:et] ? ((long (*)(id, SEL))objc_msgSend)(t, et) : -1, aim = [t respondsToSelector:ea] ? ((long (*)(id, SEL))objc_msgSend)(t, ea) : -1;
    DMLog([NSString stringWithFormat:@"[shotprobe] corner %p touches began: state %ld, at %@ in %@, edge type %ld aim %ld, type %ld radius %.1f", self, (long)((UIGestureRecognizer *)self).state, NSStringFromCGPoint([t locationInView:nil]), NSStringFromClass([t.window class]), edge, aim, (long)t.type, t.majorRadius]);
}
- (BOOL)_shouldBegin {
    BOOL r = %orig;
    if (r || !DMTestFlag("/tmp/msb-forcecorner")) return r;
    DMLog([NSString stringWithFormat:@"[shotprobe] corner %p: SpringBoard said it should not begin; the test flag lets it", self]);   // (only the screenshot's one is left: touchesBegan above)
    return YES;
}
- (void)setState:(UIGestureRecognizerState)st {
    UIGestureRecognizerState prev = ((UIGestureRecognizer *)self).state;
    %orig;
    UIGestureRecognizerState cur = ((UIGestureRecognizer *)self).state;
    if (cur != prev && DMTestFlag("/tmp/msb-forcecorner")) DMLog([NSString stringWithFormat:@"[shotprobe] corner %p state %ld -> %ld (asked %ld)", self, (long)prev, (long)cur, (long)st]);
}
%end
%hook SBInteractiveScreenshotGestureRootViewController
- (void)viewDidLayoutSubviews {
    %orig;
    DMShotProbeDump((UIViewController *)self, @"root layout");
}
- (void)removePlaceholderChrome {
    DMShotProbeDump((UIViewController *)self, @"before the placeholder chrome goes");
    %orig;
}
%end
%end
%group DMDebugHooks
// Debug (iPad 2, 27 Sep: after a quiet while, the first tap on a Dock icon launches nothing -- our outside-touch watcher sees it already cancelled,
// at {0, 0}): the first touch after 20 s without touches is followed for 3 s -- every phase, the window and view it is on, and each gesture
// recognizer on it with its state after SpringBoard handled the event; an icon's touchesCancelled in that time logs who cancelled it.
// Widened: also after 8 s idle, the first touches after SpringBoard starts / each unlock, and any touch that begins exactly on a screen edge;
// with the raw IOHIDEvent (sender, age, normalised digitizer coordinates) and the visible windows.
static CFTimeInterval gDMLastTouchAt = 0, gDMTouchWatchUntil = 0;
// The raw IOHIDEvent behind a touch event: the hand event and each finger (normalised 0..1 digitizer coordinates, masks, range/touch), its sender
// (the touch screen's registry ID for a real finger) and how old it is -- tells a real digitizer report from a synthesized one, and whether a wrong
// location (the {0, 0} / y = 0 first touches) already came from backboardd or appeared later in UIKit.
MSBD_INTERNAL NSString *DMHIDTouchDesc(UIEvent *event) {
    static double (*getF)(void *, uint32_t); static long (*getI)(void *, uint32_t); static CFArrayRef (*kids)(void *);
    static uint64_t (*sender)(void *); static uint64_t (*stamp)(void *); static uint32_t (*type)(void *);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        getF = dlsym(iokit, "IOHIDEventGetFloatValue"); getI = dlsym(iokit, "IOHIDEventGetIntegerValue"); kids = dlsym(iokit, "IOHIDEventGetChildren");
        sender = dlsym(iokit, "IOHIDEventGetSenderID"); stamp = dlsym(iokit, "IOHIDEventGetTimeStamp"); type = dlsym(iokit, "IOHIDEventGetType");
    });
    SEL hs = NSSelectorFromString(@"_hidEvent");
    void *e = [event respondsToSelector:hs] ? ((void *(*)(id, SEL))objc_msgSend)(event, hs) : NULL;
    if (!e || !getF || !getI || !kids || !sender || !stamp || !type) return @"hid none";
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    double ageMs = (double)(mach_absolute_time() - stamp(e)) * tb.numer / tb.denom / 1e6;
    NSMutableString *m = [NSMutableString stringWithFormat:@"hid type %u sender 0x%llx age %.1f ms", type(e), sender(e), ageMs];
    if (type(e) == 11) {
        [m appendFormat:@" hand x %.4f y %.4f mask 0x%lx range %ld touch %ld dtype %ld", getF(e, 0xb0000), getF(e, 0xb0001), getI(e, 0xb0007), getI(e, 0xb0008), getI(e, 0xb0009), getI(e, 0xb0004)];
        CFArrayRef k = kids(e);
        for (CFIndex i = 0; k && i < CFArrayGetCount(k) && i < 6; i++) {
            void *c = (void *)CFArrayGetValueAtIndex(k, i);
            if (type(c) != 11) { [m appendFormat:@" | child type %u", type(c)]; continue; }
            [m appendFormat:@" | finger id %ld idx %ld x %.4f y %.4f mask 0x%lx range %ld touch %ld r %.3f", getI(c, 0xb0006), getI(c, 0xb0005), getF(c, 0xb0000), getF(c, 0xb0001), getI(c, 0xb0007), getI(c, 0xb0008), getI(c, 0xb0009), getF(c, 0xb0014)];
        }
    }
    return m;
}
// (debug /tmp/msb-cornerwatch: a touch near a Stage Manager window's bottom corner -- which view it hits and which gesture recognizers see it, as it
//  begins, moves and ends: the left resize corner did nothing while the right one resized, iPad 2 29 Sep)
#if DEBUG
@class SBAppSwitcherPageView;
static void DMCornerWatch(UIEvent *event) {
    for (UITouch *t in event.allTouches) {
        static char kCornerKey;
        NSString *corner = objc_getAssociatedObject(t, &kCornerKey);
        if (t.phase == UITouchPhaseBegan) {
            CGPoint p = [t locationInView:nil];
            NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
            for (NSString *b in frames) {
                CGRect f = frames[b].CGRectValue;
                if (fabs(p.y - CGRectGetMaxY(f)) > 40.0) continue;
                if (fabs(p.x - CGRectGetMinX(f)) <= 40.0) corner = [b stringByAppendingString:@" LEFT"];
                else if (fabs(p.x - CGRectGetMaxX(f)) <= 40.0) corner = [b stringByAppendingString:@" RIGHT"];
            }
            if (!corner) continue;
            objc_setAssociatedObject(t, &kCornerKey, corner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSMutableString *chain = [NSMutableString string];
            int n = 0; for (UIView *v = t.view; v && n < 6; v = v.superview, n++) [chain appendFormat:@"%@%@ ", NSStringFromClass([v class]), v.userInteractionEnabled ? @"" : @"(no-ui)"];
            DMLog([NSString stringWithFormat:@"[corner] %@ began at %@, window %@, view chain: %@", corner, NSStringFromCGPoint(p), NSStringFromClass([t.window class]), chain]);
            UIView *card = DMSMCardFor([corner componentsSeparatedByString:@" "].firstObject);
            UIView *page = card ? (UIView *)DMSMPageViewOf(card) : nil;
            for (UIView *g in page.subviews) {
                if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
                Ivar ci = class_getInstanceVariable([g class], "_corner");
                long long cv = ci ? *(long long *)((char *)(__bridge void *)g + ivar_getOffset(ci)) : -1;
                DMLog([NSString stringWithFormat:@"[corner]   grabber corner %lld frame %@ in page %@ alpha %.2f hidden %d ui %d", cv, NSStringFromCGRect(g.frame), NSStringFromCGRect(page.bounds), g.alpha, g.hidden, g.userInteractionEnabled]);
            }
        }
        if (!corner) continue;
        if (t.phase == UITouchPhaseBegan || t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled || (t.phase == UITouchPhaseMoved && arc4random_uniform(8) == 0)) {
            NSMutableString *g = [NSMutableString string];
            for (UIGestureRecognizer *r in t.gestureRecognizers) [g appendFormat:@"%@%@(%ld on %@) ", NSStringFromClass([r class]), r.name ? [NSString stringWithFormat:@"'%@'", r.name] : @"", (long)r.state, NSStringFromClass([r.view class])];
            DMLog([NSString stringWithFormat:@"[corner] %@ phase %ld at %@: %@", corner, (long)t.phase, NSStringFromCGPoint([t locationInView:nil]), g]);
        }
    }
}
#endif
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
#if DEBUG
    if (event.type == UIEventTypeTouches && DMTestFlag("/tmp/msb-cornerwatch") && DMSMEngine()) DMCornerWatch(event);
#endif
    BOOL watch = NO, began = NO, edge = NO;
    NSString *why = nil;
    if (event.type == UIEventTypeTouches && DMTestFlag("/tmp/macstatusbar-debug") && !DMTestFlag("/tmp/msb-notouchwatch")) {   // (/tmp/msb-notouchwatch: off, for timing tests)
        CFTimeInterval now = CACurrentMediaTime();
        CGSize sc = [UIScreen mainScreen].bounds.size;
        BOOL anyDown = NO;
        for (UITouch *t in event.allTouches) {
            if (t.phase != UITouchPhaseBegan) { if (t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled) anyDown = YES; continue; }
            anyDown = YES; began = YES;
            CGPoint p = [t locationInView:nil];
            if (p.x <= 0.5 || p.y <= 0.5 || p.x >= sc.width - 0.5 || p.y >= sc.height - 0.5) edge = YES;
        }
        if (began && gDMLastTouchAt > 0 && now - gDMLastTouchAt > 8.0) why = [NSString stringWithFormat:@"first touch after %.0f s without touches", now - gDMLastTouchAt];
        else if (began && gDMTouchWatchArm > 0) why = [NSString stringWithFormat:@"a first touch after %@ (%d left)", gDMTouchWatchWhy, gDMTouchWatchArm - 1];
        else if (edge) why = @"a touch that begins exactly on the screen edge";
        else {   // a touch cancelled outside the traced time: logged too (rate-limited), with its raw event (a digitizer cancel has mask bit 0x80)
            static CFTimeInterval minute = 0; static int n = 0;
            for (UITouch *t in event.allTouches) if (t.phase == UITouchPhaseCancelled) {
                if (now - minute > 60.0) { minute = now; n = 0; }
                if (n++ < 10) DMLog([NSString stringWithFormat:@"[touchwatch] touch cancelled at %@ in %@ (last down event %.0f ms before); event %@", NSStringFromCGPoint([t locationInView:nil]), NSStringFromClass([t.window class]), (CACurrentMediaTime() - gDMLastTouchAt) * 1000.0, DMHIDTouchDesc(event)]);
                break;
            }
        }
        if (why) {
            if (gDMTouchWatchArm > 0 && began) gDMTouchWatchArm--;
            gDMTouchWatchUntil = now + 3.0;
            NSMutableString *wl = [NSMutableString string];
            for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.alpha > 0.01) [wl appendFormat:@" %@(%.0f)", NSStringFromClass([w class]), w.windowLevel];
            DMLog([NSString stringWithFormat:@"[touchwatch] %@; windows:%@", why, wl]);
        }
        if (anyDown) gDMLastTouchAt = now;
        watch = now < gDMTouchWatchUntil;
    }
    static int hidLines = 0;
    if (watch) {   // before SpringBoard handles it (the gesture states below are after)
        if (began || edge || hidLines < 4) DMLog([NSString stringWithFormat:@"[touchwatch] event %@", DMHIDTouchDesc(event)]);
        hidLines = began ? 0 : hidLines + 1;
    }
    %orig;
    if (event.type == UIEventTypeTouches && CACurrentMediaTime() < gSMRefUntil) {
        for (UITouch *t in event.allTouches) {
            UIWindow *tw = t.window;
            UIScreen *ts = tw.screen ?: [UIScreen mainScreen];
            gSMRefTouchPt = tw ? [tw convertPoint:[t locationInView:tw] toCoordinateSpace:ts.coordinateSpace] : [t locationInView:nil];
            gSMRefTouchPhase = (long)t.phase;
            break;
        }
    }
    if (!watch) return;
    for (UITouch *t in event.allTouches) {
        NSMutableString *m = [NSMutableString stringWithFormat:@"[touchwatch] phase %ld type %ld at %@ (precise %@) t-age %.1f ms tap %lu r %.1f window %@ view %@ gestures:", (long)t.phase, (long)t.type,
            NSStringFromCGPoint([t locationInView:nil]), NSStringFromCGPoint([t preciseLocationInView:nil]), (CACurrentMediaTime() - t.timestamp) * 1000.0, (unsigned long)t.tapCount, t.majorRadius,
            NSStringFromClass([t.window class]), NSStringFromClass([t.view class])];
        for (UIGestureRecognizer *g in t.gestureRecognizers) [m appendFormat:@" %@(%ld)", NSStringFromClass([g class]), (long)g.state];
        DMLog(m);
        // (the system gesture window's recognisers: who they belong to -- delegate, name, action -- for the Stage Manager conflicts)
        if (t.phase == UITouchPhaseBegan && [NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"] && DMTestFlag("/tmp/msb-grwatch"))
            for (UIGestureRecognizer *g in t.gestureRecognizers) {
                NSString *d = [g description]; NSRange r = [d rangeOfString:@"target="];
                DMLog([NSString stringWithFormat:@"[grwatch] %@ name %@ delegate %@ view %@ %@", NSStringFromClass([g class]), g.name, NSStringFromClass([(id)g.delegate class]), NSStringFromClass([g.view class]), r.location != NSNotFound ? [d substringFromIndex:r.location] : @""]);
            }
    }
}
%end
%hook SBIconView
- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    if (CACurrentMediaTime() < gDMTouchWatchUntil) {
        DMLog(@"[touchwatch] an icon's touches were cancelled; by:");
        NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
        for (NSUInteger i = 1; i < ret.count && i < 10; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    }
    %orig;
}
- (void)setAllIconElementsButLabelHidden:(BOOL)hidden {
    %orig;
    UIView *v = (UIView *)self;
    if (DMTestFlag("/tmp/msb-iconzoomwatch") && v.window)
        DMIconZoomCallers([NSString stringWithFormat:@"[iconzoom] icon %@ in %@: all but its label %@", [[self valueForKey:@"icon"] valueForKey:@"applicationBundleID"] ?: @"?", NSStringFromClass([v.window class]), hidden ? @"HIDDEN" : @"shown"]);
}
%end
%hook SBFluidSwitcherSpaceOverlayAccessoryView
- (void)configureOverlayForIconZoomWithView:(id)view crossfadeViews:(id)views {
    %orig;
    if (DMTestFlag("/tmp/msb-iconzoomwatch"))
        DMIconZoomCallers([NSString stringWithFormat:@"[iconzoom] overlay ON %p frame %@ with %@ (%lu crossfade views)", self, NSStringFromCGRect(((UIView *)self).frame), NSStringFromClass([view class]), [views respondsToSelector:@selector(count)] ? (unsigned long)[views count] : 0UL]);
}
- (void)removeIconOverlay {
    if (DMTestFlag("/tmp/msb-iconzoomwatch")) DMLog([NSString stringWithFormat:@"[iconzoom] overlay off %p", self]);
    %orig;
}
- (void)prepareForReuse {
    if (DMTestFlag("/tmp/msb-iconzoomwatch")) DMLog([NSString stringWithFormat:@"[iconzoom] accessory %p prepared for reuse", self]);
    %orig;
}
%end
%hook CADisplayLink
+ (CADisplayLink *)displayLinkWithTarget:(id)target selector:(SEL)sel {
    CADisplayLink *l = %orig;
    if (!gDMLinkTargets) gDMLinkTargets = [NSMapTable weakToStrongObjectsMapTable];
    if (l) [gDMLinkTargets setObject:[NSString stringWithFormat:@"%@ %@", NSStringFromClass([target class]), NSStringFromSelector(sel)] forKey:l];
    return l;
}
- (void)addToRunLoop:(NSRunLoop *)runloop forMode:(NSRunLoopMode)mode {
    %orig;
    if (!gDMLinks) gDMLinks = [NSMapTable weakToStrongObjectsMapTable];
    if (![gDMLinks objectForKey:self]) {   // (the caller's return addresses only, named when the idle probe reads them: -callStackSymbols named every frame
                                           //  of the stack on each new display link -- ~1-6 ms each, 6 ms of every Control Center open: smoothness audit)
        NSArray<NSNumber *> *ra = [NSThread callStackReturnAddresses];
        NSMutableString *line = [NSMutableString string];
        for (NSUInteger i = 1; i < MIN(ra.count, (NSUInteger)8); i++) [line appendFormat:@"%@0x%016llx", i > 1 ? @" | " : @"", ra[i].unsignedLongLongValue];
        [gDMLinks setObject:line forKey:self];
    }
}
%end
%hook SpringBoard
- (void)pressesBegan:(NSSet *)presses withEvent:(UIPressesEvent *)event {
    if (DMDebugOn()) {
        for (UIPress *p in presses)
            DMLog(DMKeyLogHides(p) ? @"[keyrecv] SpringBoard got a typed key (a text input has the typing)" : [NSString stringWithFormat:@"[keyrecv] SpringBoard got key usage 0x%02lx modifiers 0x%lx", (long)p.key.keyCode, (long)p.key.modifierFlags]);
    }
    %orig;
}
%end
%end

// Debug only (trigger a5trace_<bundle>_<seconds>): who moves that Aerial stage? Aerial 5.0 may not be hooked, so its stage's CALayer position/bounds setters
// (QuartzCore, not Aerial) are hooked once, at runtime, and log the call stack while the trace window is open -- then decode_ turns Aerial's offsets into names.
static __weak CALayer *gTraceLayer = nil;
static CFTimeInterval gTraceUntil = 0;
static int gTraceCount = 0;
static void (*o_layerSetPosition)(id, SEL, CGPoint) = NULL;
static void (*o_layerSetBounds)(id, SEL, CGRect) = NULL;
// (debug: a return address as the Objective-C method it lies in -- nearest method start below it among Apple's images, whose symbols are stripped: built once, DMStackNamesPrepare)
static NSMutableArray<NSNumber *> *gStackNameAddrs; static NSMutableDictionary<NSNumber *, NSString *> *gStackNames;
static void DMStackNamesPrepare(void) {
    if (gStackNames) return;
    gStackNames = [NSMutableDictionary dictionary];
    NSArray *want = @[@"/SpringBoard", @"/SpringBoardFoundation", @"/UIKitCore", @"/BaseBoardUI", @"/SpringBoardHome"];
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *path = _dyld_get_image_name(i);
        BOOL ok = NO; NSString *ps = path ? [NSString stringWithUTF8String:path] : @""; for (NSString *w in want) if ([ps hasSuffix:w]) ok = YES;
        if (!ok) continue;
        unsigned n = 0; const char **names = objc_copyClassNamesForImage(path, &n);
        for (unsigned c = 0; c < n; c++) {
            Class k = objc_getClass(names[c]);
            for (int meta = 0; k && meta < 2; meta++) {
                Class kk = meta ? object_getClass(k) : k;
                unsigned nm = 0; Method *ms = class_copyMethodList(kk, &nm);
                for (unsigned j = 0; j < nm; j++) gStackNames[@((uintptr_t)method_getImplementation(ms[j]))] = [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', names[c], sel_getName(method_getName(ms[j]))];
                free(ms);
            }
        }
        free(names);
    }
    gStackNameAddrs = [[[gStackNames allKeys] sortedArrayUsingSelector:@selector(compare:)] mutableCopy];
    DMLog([NSString stringWithFormat:@"[a5trace] %lu method starts known", (unsigned long)gStackNameAddrs.count]);
}
static NSString *DMStackNameOf(uintptr_t a) {
    Dl_info si; memset(&si, 0, sizeof si);
    if (!dladdr((const void *)a, &si) || !si.dli_fbase) return [NSString stringWithFormat:@"0x%lx", (unsigned long)a];
    NSString *img = [[NSString stringWithUTF8String:si.dli_fname ?: ""] lastPathComponent];
    NSUInteger lo = 0, hi = gStackNameAddrs.count;
    while (lo < hi) { NSUInteger mid = (lo + hi) / 2; if (gStackNameAddrs[mid].unsignedLongValue <= a) lo = mid + 1; else hi = mid; }
    uintptr_t st = lo ? gStackNameAddrs[lo - 1].unsignedLongValue : 0;
    Dl_info sj; memset(&sj, 0, sizeof sj);
    if (st && a - st < 0x8000 && dladdr((const void *)st, &sj) && sj.dli_fbase == si.dli_fbase) return [NSString stringWithFormat:@"%@ %@+0x%lx", img, gStackNames[@(st)], (unsigned long)(a - st)];
    return [NSString stringWithFormat:@"%@ %s +0x%lx", img, si.dli_sname ?: "?", (unsigned long)(a - (uintptr_t)si.dli_fbase)];
}
static void DMTraceLayerChange(CALayer *layer, NSString *what) {
    if (layer != gTraceLayer || CACurrentMediaTime() > gTraceUntil || gTraceCount >= 160) return;
    gTraceCount++;
    NSMutableString *s = [NSMutableString stringWithFormat:@"[a5trace] %@ (UIView animations %d, inherited %.2f s, actions off %d)", what, [UIView areAnimationsEnabled], [UIView inheritedAnimationDuration], [CATransaction disableActions]];
    if (gStackNames) {
        NSArray<NSNumber *> *ra = [NSThread callStackReturnAddresses];
        for (NSUInteger i = 2; i < ra.count && i < 26; i++) [s appendFormat:@"\n    %@", DMStackNameOf(ra[i].unsignedLongValue)];
    } else {
        NSArray *stack = [NSThread callStackSymbols];
        for (NSUInteger i = 2; i < stack.count && i < 14; i++) [s appendFormat:@"\n    %@", stack[i]];
    }
    DMLog(s);
}
static void h_layerSetPosition(id self, SEL _cmd, CGPoint p) { DMTraceLayerChange(self, [NSString stringWithFormat:@"position %@", NSStringFromCGPoint(p)]); o_layerSetPosition(self, _cmd, p); }
static void h_layerSetBounds(id self, SEL _cmd, CGRect b) { DMTraceLayerChange(self, [NSString stringWithFormat:@"bounds %@", NSStringFromCGRect(b)]); o_layerSetBounds(self, _cmd, b); }
static void (*o_layerSetNeedsLayout)(id, SEL) = NULL;
static void h_layerSetNeedsLayout(id self, SEL _cmd) { DMTraceLayerChange(self, @"setNeedsLayout"); o_layerSetNeedsLayout(self, _cmd); }
static void (*o_layerSetTransform)(id, SEL, CATransform3D) = NULL;
static void h_layerSetTransform(id self, SEL _cmd, CATransform3D t) { DMTraceLayerChange(self, [NSString stringWithFormat:@"transform a=%.3f b=%.3f c=%.3f d=%.3f", t.m11, t.m12, t.m21, t.m22]); o_layerSetTransform(self, _cmd, t); }
static void (*o_layerSetAffine)(id, SEL, CGAffineTransform) = NULL;
static void h_layerSetAffine(id self, SEL _cmd, CGAffineTransform t) { DMTraceLayerChange(self, [NSString stringWithFormat:@"affine transform %@", NSStringFromCGAffineTransform(t)]); o_layerSetAffine(self, _cmd, t); }
static void (*o_layerAddAnim)(id, SEL, id, id) = NULL;
static void h_layerAddAnim(id self, SEL _cmd, id a, id key) {
    if (self == gTraceLayer) DMTraceLayerChange(self, [NSString stringWithFormat:@"addAnimation %@ %@ begin %.3f (now %.3f) duration %.2f additive %d fill %@ from %@", key, NSStringFromClass([a class]), [(CAAnimation *)a beginTime], CACurrentMediaTime(), [(CAAnimation *)a duration], [a respondsToSelector:@selector(isAdditive)] ? [(CAPropertyAnimation *)a isAdditive] : 0, [(CAAnimation *)a fillMode], [a respondsToSelector:@selector(fromValue)] ? [(CABasicAnimation *)a fromValue] : @"-"]);
    o_layerAddAnim(self, _cmd, a, key);
}
static double gTraceNextSecs = 0;   // a5tracenext_: trace the next new window (armed), for this long
static void DMInstallLayerTrace(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        MSHookMessageEx([CALayer class], @selector(setPosition:), (IMP)h_layerSetPosition, (IMP *)&o_layerSetPosition);
        MSHookMessageEx([CALayer class], @selector(setBounds:), (IMP)h_layerSetBounds, (IMP *)&o_layerSetBounds);
        MSHookMessageEx([CALayer class], @selector(setTransform:), (IMP)h_layerSetTransform, (IMP *)&o_layerSetTransform);
        MSHookMessageEx([CALayer class], @selector(setNeedsLayout), (IMP)h_layerSetNeedsLayout, (IMP *)&o_layerSetNeedsLayout);
        MSHookMessageEx([CALayer class], @selector(setAffineTransform:), (IMP)h_layerSetAffine, (IMP *)&o_layerSetAffine);
        MSHookMessageEx([CALayer class], @selector(addAnimation:forKey:), (IMP)h_layerAddAnim, (IMP *)&o_layerAddAnim);
    });
}

// `echo key > /tmp/macstatusbar-trigger` runs a test; or a file of its own per command in /tmp/macstatusbar-trigger.d/, so two writers never
// replace each other's command (289c). How a new command is told: common/TriggerDrops.h.
// Reads memory for the reverse-engineering triggers (decode_, memdump_) through the kernel: an unmapped or protected address fails instead of
// crashing SpringBoard (29 Sep: decode_ followed a -1 pointer, SIGSEGV, Safe Mode on the iPad 2).
static BOOL DMSafeRead(uintptr_t addr, void *out, size_t len) {
    if (!addr || !out || !len) return NO;
    vm_size_t got = 0;
    return vm_read_overwrite(mach_task_self(), (vm_address_t)addr, (vm_size_t)len, (vm_address_t)out, &got) == KERN_SUCCESS && got == len;
}
#include "../common/AppIconFormat.h"   // (E33: iconsizes_)
#include "../common/TriggerDrops.h"   // (289c: how a new trigger is told, and the drop folder)
static void DMRunTrigger(NSString *cmd);
__attribute__((visibility("hidden"))) void MSBDWebAppUnloadDebugTrigger(BOOL pressure);   // (1.9.0 Web Apps WA4: MSBDWebAppUnload.m, debug builds)
static void DMRunTriggerFile(NSString *path, NSString *from) {
    NSString *cmd = [[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil]
                     stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!cmd.length) return;
    { NSRange u = [cmd rangeOfString:@"_"]; DMLog([NSString stringWithFormat:@"[trigger] %@%@", u.location == NSNotFound ? cmd : [cmd substringToIndex:u.location], from ?: @""]); }   // (the command's name only, never its arguments)
    DMRunTrigger(cmd);
}
static BOOL gTriggerPolled = NO;   // NO: the first poll takes any leftover trigger (file or drop folder) as run
static MSBDTriggerFileID gLastTrigger, gTriggerDropDir;
static NSMutableDictionary<NSString *, NSString *> *gTriggerDropsRun;
MSBD_INTERNAL void MSBDDebugCheckTrigger(void) {
    if (!DMDebugOn()) return;
    BOOL firstPoll = !gTriggerPolled;
    gTriggerPolled = YES;
    if (MSBDTriggerFileIsNew("/tmp/macstatusbar-trigger", &gLastTrigger, firstPoll)) DMRunTriggerFile(@"/tmp/macstatusbar-trigger", nil);
    if (!gTriggerDropsRun) gTriggerDropsRun = [NSMutableDictionary dictionary];
    for (NSString *path in MSBDTriggerDropsDue(@"/tmp/macstatusbar-trigger.d", gTriggerDropsRun, &gTriggerDropDir, firstPoll, 16))
        DMRunTriggerFile(path, @" (drop folder)");
}
// seq:<ms>|<cmd>;<ms>|<cmd>...: several triggers from one write, each run <ms> after the write (timed measurements: start a recorder, then act)
// ---- debug: who holds this object? (refs_<hex address>) -- the heap blocks that contain a pointer to it, with their class when they are objects.
#import <malloc/malloc.h>
typedef struct { uintptr_t target; uintptr_t hits[600][3]; int n; } DMRefScan;   // (block, size, offset); filled without allocating
static void DMRefRanges(task_t task, void *ctx, unsigned type, vm_range_t *ranges, unsigned count) {
    DMRefScan *scan = ctx;
    for (unsigned i = 0; i < count && scan->n < 600; i++) {
        uintptr_t *p = (uintptr_t *)ranges[i].address; size_t words = ranges[i].size / sizeof(uintptr_t);
        for (size_t k = 0; k < words; k++) if ((p[k] & 0x0000000FFFFFFFFFULL) == scan->target) { scan->hits[scan->n][0] = ranges[i].address; scan->hits[scan->n][1] = ranges[i].size; scan->hits[scan->n][2] = k * sizeof(uintptr_t); scan->n++; break; }
    }
}
static kern_return_t DMRefRead(task_t task, vm_address_t address, vm_size_t size, void **local) { *local = (void *)address; return KERN_SUCCESS; }
static NSString *DMRefsTo(uintptr_t target) {
    static DMRefScan scan; memset(&scan, 0, sizeof(scan)); scan.target = target & 0x0000000FFFFFFFFFULL;
    vm_address_t *zones = NULL; unsigned zc = 0;
    if (malloc_get_all_zones(mach_task_self(), DMRefRead, &zones, &zc) != KERN_SUCCESS) return @"no zones";
    unsigned n = zc > 16 ? 16 : zc; malloc_zone_t *zs[16];
    for (unsigned z = 0; z < n; z++) zs[z] = (malloc_zone_t *)zones[z];
    for (unsigned z = 0; z < n; z++) {
        malloc_zone_t *zone = zs[z];
        if (!zone || !zone->introspect || !zone->introspect->enumerator) continue;
        if (zone->introspect->force_lock) zone->introspect->force_lock(zone);
        zone->introspect->enumerator(mach_task_self(), &scan, MALLOC_PTR_IN_USE_RANGE_TYPE, (vm_address_t)zone, DMRefRead, DMRefRanges);
        if (zone->introspect->force_unlock) zone->introspect->force_unlock(zone);
    }
    unsigned cc = 0; Class *classes = objc_copyClassList(&cc);
    NSMutableSet *known = [NSMutableSet setWithCapacity:cc];
    for (unsigned i = 0; i < cc; i++) [known addObject:[NSValue valueWithPointer:(__bridge void *)classes[i]]];
    free(classes);
    NSMutableString *out = [NSMutableString string];
    for (int i = 0; i < scan.n; i++) {
        uintptr_t isa = *(uintptr_t *)scan.hits[i][0] & 0x0000000FFFFFFFF8ULL;
        NSString *cls = [known containsObject:[NSValue valueWithPointer:(void *)isa]] ? NSStringFromClass((__bridge Class)(void *)isa) : @"?";
        NSString *extra = @"";
        if (([cls hasPrefix:@"_UIStatusBar"] || (DMSBUseSTUI() && [cls hasPrefix:@"STUIStatusBar"])) && ([cls hasSuffix:@"Item"] || [cls hasSuffix:@"ItemState"])) continue;   // (the bar's own items and their states point back at it)
        if ([cls hasPrefix:@"NS"] && [cls hasSuffix:@"LayoutConstraint"]) continue;
        if ([cls hasSuffix:@"Block__"]) {   // a block: whose code it runs
            void *invoke = *(void **)(scan.hits[i][0] + 16); Dl_info info;
            #if __has_feature(ptrauth_calls)
            invoke = __builtin_ptrauth_strip(invoke, 0);
            #endif
            if (dladdr(invoke, &info)) extra = [NSString stringWithFormat:@" runs %s+0x%lx in %s (image offset 0x%lx)", info.dli_sname ?: "?", (unsigned long)((uintptr_t)invoke - (uintptr_t)info.dli_saddr), info.dli_fname ? strrchr(info.dli_fname, '/') + 1 : "?", (unsigned long)((uintptr_t)invoke - (uintptr_t)info.dli_fbase)];
        }
        [out appendFormat:@"\n  0x%lx (%lu bytes, at +%lu) %@%@", (unsigned long)scan.hits[i][0], (unsigned long)scan.hits[i][1], (unsigned long)scan.hits[i][2], cls, extra];
    }
    return out.length ? out : @" none";
}
// The external display's picture from the render server (debug: seeing the TV without a camera).
static void DMCaptureExternalDisplay(void) {
    id disp = nil;
    for (id d in DMCall(objc_getClass("CADisplay"), @"displays")) {
        SEL ext = NSSelectorFromString(@"isExternal");
        if ([d respondsToSelector:ext] && ((BOOL (*)(id, SEL))objc_msgSend)(d, ext)) { disp = d; break; }
    }
    if (!disp) { DMLog(@"[tvshot] no external display"); return; }
    NSString *name = DMCall(disp, @"name");
    id mode = DMCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    if (w <= 0 || h <= 0 || w > 8000 || h > 8000) { DMLog([NSString stringWithFormat:@"[tvshot] odd size %ld x %ld", w, h]); return; }
    // (the picture as SpringBoard draws it: a 4K TV at 2560 x 1440 points is drawn at 2x, 5120 x 2880, and scaled to its 3840 x 2160 mode on the way out;
    //  a surface of the mode's size held only the top left 1920 x 1080 points -- A12Z, 10 Nov: no status icons, no Dock. The extended screen's own
    //  pixels when they are more than the mode's)
    long mw = w, mh = h;
    for (UIScreen *sc in [UIScreen screens]) {
        if (sc == [UIScreen mainScreen] || sc.mirroredScreen) continue;
        CGSize n = sc.nativeBounds.size; if ((n.width > n.height) != (mw > mh)) n = CGSizeMake(n.height, n.width);   // (a turned display: the picture lies)
        if (n.width > w && n.height > h && n.width <= 8000 && n.height <= 8000 && fabs(n.width / n.height - (double)mw / (double)mh) < 0.01) { w = (long)n.width; h = (long)n.height; }
    }
    void (*render)(mach_port_t, CFStringRef, void *, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    void *(*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    int (*lock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceLock");
    int (*unlock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceUnlock");
    void *(*baseOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBaseAddress");
    size_t (*rowOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBytesPerRow");
    if (!render || !create || !lock || !unlock || !baseOf || !rowOf) { DMLog(@"[tvshot] render server functions missing"); return; }
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                             @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA'), @"IOSurfaceIsGlobal": @YES };
    void *surf = create((__bridge CFDictionaryRef)props);
    if (!surf) { DMLog(@"[tvshot] no surface"); return; }
    render(0, (__bridge CFStringRef)name, surf, 0, 0);
    lock(surf, 1, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef src = CGBitmapContextCreate(baseOf(surf), (size_t)w, (size_t)h, 8, rowOf(surf), cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
    unlock(surf, 1, NULL);
    BOOL ok = NO;
    if (full) {
        CGContextRef dst = CGBitmapContextCreate(NULL, (size_t)(w / 2), (size_t)(h / 2), 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
        CGContextDrawImage(dst, CGRectMake(0, 0, w / 2, h / 2), full);
        CGImageRef small = CGBitmapContextCreateImage(dst);
        ok = [UIImagePNGRepresentation([UIImage imageWithCGImage:small]) writeToFile:@"/tmp/macstatusbar-tv.png" atomically:NO];
        CGImageRelease(small); CGContextRelease(dst); CGImageRelease(full);
    }
    if (src) CGContextRelease(src);
    CGColorSpaceRelease(cs); CFRelease(surf);
    DMLog([NSString stringWithFormat:@"[tvshot] %@ (%ld x %ld, mode %ld x %ld): %@", name, w, h, mw, mh, ok ? @"written /tmp/macstatusbar-tv.png" : @"FAILED"]);
}
// burst_<frames>_<ms>_<div>[_<x>_<y>_<w>_<h>][|<trigger>] (debug): the iPad's own screen, frame by frame, from the render server on a background
// queue -- what an animation really shows (a stray line, a flash, a jump), which one rawshot can't catch. Every <ms> ms, <frames> frames of the
// native (portrait) framebuffer, the part x y w h (native pixels; default all), shrunk <div> times, kept in memory and written once the burst is over
// to /tmp/msb-burst/f000.png ... with each frame's time in the log. <trigger>: run 0.12 s after the first frame (a tapsys_ that starts the animation).
static void DMBurstCapture(int frames, double ms, int div, CGRect crop, NSString *then) {
    static BOOL busy = NO;
    if (busy) { DMLog(@"[burst] one is running"); return; }
    id disp = DMCall(objc_getClass("CADisplay"), @"mainDisplay");
    NSString *name = DMCall(disp, @"name");
    id mode = DMCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, void *, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    void *(*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    int (*lock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceLock");
    int (*unlock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceUnlock");
    void *(*baseOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBaseAddress");
    size_t (*rowOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBytesPerRow");
    if (![name isKindOfClass:[NSString class]] || w <= 0 || h <= 0 || w > 8000 || h > 8000 || !render || !create || !lock || !unlock || !baseOf || !rowOf) { DMLog(@"[burst] no display or render server functions"); return; }
    if (CGRectIsEmpty(crop)) crop = CGRectMake(0, 0, w, h);
    crop = CGRectIntersection(crop, CGRectMake(0, 0, w, h));
    frames = MAX(1, MIN(frames, 120)); div = MAX(1, MIN(div, 8)); ms = MAX(8.0, ms);
    size_t ow = (size_t)(crop.size.width / div), oh = (size_t)(crop.size.height / div);
    if (ow * oh * 4 * (size_t)frames > 160u * 1024u * 1024u) { DMLog(@"[burst] too much memory: fewer frames, a smaller part or a bigger divisor"); return; }
    busy = YES;
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                             @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA'), @"IOSurfaceIsGlobal": @YES };
    void *surf = create((__bridge CFDictionaryRef)props);
    if (!surf) { busy = NO; DMLog(@"[burst] no surface"); return; }
    NSString *cmdThen = [then copy];
    DMLog([NSString stringWithFormat:@"[burst] %d frames every %.0f ms of %@ (%ld x %ld), part %@ / %d%@", frames, ms, name, w, h, NSStringFromCGRect(crop), div, cmdThen.length ? [@", then " stringByAppendingString:cmdThen] : @""]);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        NSMutableArray *images = [NSMutableArray array];
        NSMutableArray<NSNumber *> *times = [NSMutableArray array];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CFTimeInterval t0 = CACurrentMediaTime();
        for (int i = 0; i < frames; i++) {
            CFTimeInterval due = t0 + i * ms / 1000.0, now = CACurrentMediaTime();
            if (due > now) usleep((useconds_t)((due - now) * 1e6));
            if (i == 0 && cmdThen.length) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRunTrigger(cmdThen); });
            CFTimeInterval at = CACurrentMediaTime();
            render(0, (__bridge CFStringRef)name, surf, 0, 0);
            lock(surf, 1, NULL);
            CGContextRef src = CGBitmapContextCreate(baseOf(surf), (size_t)w, (size_t)h, 8, rowOf(surf), cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
            CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
            unlock(surf, 1, NULL);
            if (full) {
                CGImageRef part = CGImageCreateWithImageInRect(full, crop);
                CGContextRef dst = CGBitmapContextCreate(NULL, ow, oh, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
                if (part && dst) { CGContextSetInterpolationQuality(dst, kCGInterpolationMedium); CGContextDrawImage(dst, CGRectMake(0, 0, ow, oh), part); }
                CGImageRef small = dst ? CGBitmapContextCreateImage(dst) : NULL;
                if (small) { [images addObject:(__bridge_transfer id)small]; [times addObject:@((at - t0) * 1000.0)]; }
                if (dst) CGContextRelease(dst);
                if (part) CGImageRelease(part);
                CGImageRelease(full);
            }
            if (src) CGContextRelease(src);
        }
        CGColorSpaceRelease(cs);
        CFRelease(surf);
        [[NSFileManager defaultManager] removeItemAtPath:@"/tmp/msb-burst" error:nil];
        [[NSFileManager defaultManager] createDirectoryAtPath:@"/tmp/msb-burst" withIntermediateDirectories:YES attributes:nil error:nil];
        NSMutableString *tl = [NSMutableString string];
        for (NSUInteger i = 0; i < images.count; i++) {
            @autoreleasepool {
                UIImage *img = [UIImage imageWithCGImage:(__bridge CGImageRef)images[i]];
                [UIImagePNGRepresentation(img) writeToFile:[NSString stringWithFormat:@"/tmp/msb-burst/f%03lu.png", (unsigned long)i] atomically:NO];
            }
            [tl appendFormat:@"%@%.0f", i ? @" " : @"", times[i].doubleValue];
        }
        dispatch_async(dispatch_get_main_queue(), ^{ busy = NO; DMLog([NSString stringWithFormat:@"[burst] done: %lu frames written to /tmp/msb-burst (ms: %@)", (unsigned long)images.count, tl]); });
    });
}
// ---- debug: the hardware keyboard's trackpad, injected (dragpad_) -- the trackpad's multi-finger system gestures without a hand on it ----
// Fingers on the trackpad's own surface (0..1, x to the right, y down, as a digitizer reports them), sent AS the trackpad: its HID service's
// registry ID is the sender (the multi-point digitizer that is not built in), and the events are not display-integrated -- the same way the touch
// screen's sender makes backboardd route DMSysTouchN like a finger. Whatever backboardd then makes of it (pointer, scroll, a system gesture) is what
// a real touch on the trackpad gets.
MSBD_INTERNAL uint64_t DMTrackpadSenderID(void) {
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
    CFArrayRef (*copyServices)(HIDClientRef2) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
    CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
    CFTypeRef (*regID)(void *) = dlsym(iokit, "IOHIDServiceClientGetRegistryID");
    if (!create || !copyServices || !copyProp || !regID) return 0;
    HIDClientRef2 c = create(kCFAllocatorDefault);
    CFArrayRef list = c ? copyServices(c) : NULL;
    uint64_t found = 0;
    for (CFIndex i = 0; list && i < CFArrayGetCount(list) && !found; i++) {
        void *svc = (void *)CFArrayGetValueAtIndex(list, i);
        NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
        NSNumber *builtIn = CFBridgingRelease(copyProp(svc, CFSTR("Built-In")));
        if (page.intValue != 13 || (usage.intValue != 5 && usage.intValue != 12) || builtIn.boolValue) continue;   // (Touch Pad / Multiple Point Digitizer, external)
        CFTypeRef r = regID(svc);
        if (r && CFGetTypeID(r) == CFNumberGetTypeID()) found = [(__bridge NSNumber *)r unsignedLongLongValue];
    }
    if (list) CFRelease(list);
    if (c) CFRelease(c);
    return found;
}
MSBD_INTERNAL void DMPadTouchN(uint64_t sender, const CGPoint *pts, int count, DMTouchPhase phase) {
    static void *(*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void *(*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void (*append)(void *, void *, uint32_t) = NULL;
    static void (*setInt)(void *, uint32_t, int) = NULL;
    static void (*setFloat)(void *, uint32_t, double) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*sysDispatch)(HIDClientRef2, void *) = NULL;
    static HIDClientRef2 client = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(iokit, "IOHIDEventCreateDigitizerEvent");
        createFinger = dlsym(iokit, "IOHIDEventCreateDigitizerFingerEvent");
        append = dlsym(iokit, "IOHIDEventAppendEvent");
        setInt = dlsym(iokit, "IOHIDEventSetIntegerValue");
        setFloat = dlsym(iokit, "IOHIDEventSetFloatValue");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID");
        sysDispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) client = create(kCFAllocatorDefault);
    });
    if (!createHand || !createFinger || !append || !client || !sysDispatch || !sender || count < 1 || count > 5 || !pts) return;
    uint32_t mask; BOOL down;
    switch (phase) {
        case DMTouchDown: mask = 0x2 | 0x20; down = YES; break;
        case DMTouchMove: mask = 0x4 | 0x40; down = YES; break;
        default:          mask = 0x2 | 0x20; down = NO;  break;
    }
    double cx = 0, cy = 0;
    for (int i = 0; i < count; i++) { cx += pts[i].x / count; cy += pts[i].y / count; }
    uint64_t now = mach_absolute_time();
    void *hand = createHand(kCFAllocatorDefault, now, 3, 0, 0, mask, 0, cx, cy, 0, 0, 0, NO, down, 0);
    if (!hand) return;
    if (setInt) setInt(hand, 0xb0019, 0);   // (not display-integrated: a trackpad)
    for (int i = 0; i < count; i++) {
        void *finger = createFinger(kCFAllocatorDefault, now, 2 + (uint32_t)i, 2 + (uint32_t)i, mask, pts[i].x, pts[i].y, 0, down ? 0.5 : 0, 0, down, down, 0);
        if (!finger) continue;
        if (setFloat) { setFloat(finger, 0xb0014, 0.04); setFloat(finger, 0xb0015, 0.04); }
        if (setInt) setInt(finger, 0xb0019, 0);
        append(hand, finger, 0);
        CFRelease(finger);
    }
    if (setSender) setSender(hand, sender);
    sysDispatch(client, hand);
    CFRelease(hand);
}
// fingers side by side (0.12 of the trackpad apart) move together from `from` to `to` (trackpad 0..1) in ms, then lift
static void DMPadDrag(int fingers, CGPoint from, CGPoint to, double ms) {
    uint64_t sender = DMTrackpadSenderID();
    if (!sender) { DMLog(@"[padsys] no trackpad (no external multi-point digitizer service): nothing sent"); return; }
    int n = MAX(1, MIN(fingers, 5));
    void (^send)(CGPoint, DMTouchPhase) = ^(CGPoint c, DMTouchPhase ph) {
        CGPoint p[5];
        for (int i = 0; i < n; i++) p[i] = CGPointMake(MIN(1.0, MAX(0.0, c.x + (i - (n - 1) / 2.0) * 0.12)), MIN(1.0, MAX(0.0, c.y)));
        DMPadTouchN(sender, p, n, ph);
    };
    int steps = MAX(4, (int)(ms / 8.0));
    DMLog([NSString stringWithFormat:@"[padsys] %d fingers on the trackpad (sender 0x%llx): (%.2f,%.2f) -> (%.2f,%.2f) in %.0f ms", n, sender, from.x, from.y, to.x, to.y, ms]);
    send(from, DMTouchDown);
    for (int i = 1; i <= steps; i++) {
        double t = (double)i / steps;
        CGPoint q = CGPointMake(from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms / steps * i * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ send(q, DMTouchMove); });
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((ms + 16) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ send(to, DMTouchUp); });
}
// (Stage Manager engine, M-2) a window named in a trigger: "<bundle>" (the app's newest window, as a caller that knows only the app) or
// "<bundle>@<n>" -- the app's n-th newest window over every recent stage (1 = its newest; smwins lists them).
static NSString *DMSMDebugKey(NSString *arg) {
    NSRange at = [arg rangeOfString:@"@"];
    if (at.location == NSNotFound) return arg;
    NSString *b = [arg substringToIndex:at.location];
    NSInteger n = [[arg substringFromIndex:at.location + 1] integerValue];
    NSMutableArray<NSDictionary *> *mine = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (id al in DMSMRecentStages()) {
        NSDictionary *m = DMSMStageItemsMap(al);
        for (id it in m) {
            NSString *k = DMSMItemKey(it);
            if (!k || ![DMSMItemBundle(it) isEqualToString:b] || [seen containsObject:k]) continue;
            [seen addObject:k]; [mine addObject:@{@"k": k, @"t": @(DMSMAttrTimeOr(m[it], 0))}];
        }
    }
    [mine sortUsingComparator:^NSComparisonResult(NSDictionary *x, NSDictionary *y) { return [y[@"t"] compare:x[@"t"]]; }];
    if (n < 1 || n > (NSInteger)mine.count) { DMLog([NSString stringWithFormat:@"[smwin] %@: no window %ld of %@ (%lu)", arg, (long)n, b, (unsigned long)mine.count]); return [b stringByAppendingString:@"|none"]; }
    return mine[n - 1][@"k"];
}
// smwins: every recent stage's windows (key, role, interaction time, sizing policy) and which is in front, the minimized ones (read-only, M-2)
MSBD_INTERNAL void DMSMDebugWindows(void) {
    NSMutableString *o = [NSMutableString stringWithFormat:@"[smwins] per window %d; front %@; full screen %@; on screen %@; minimized %@", DMSMPerWindow(),
                          DMSMKeyText(DMSMFrontWindowKey()), DMSMKeyText(DMSMFullScreenKey()), [DMSMWindowKeys() componentsJoinedByString:@", "] ?: @"-",
                          [[[DMSMMinimizedSet() allObjects] sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]];
    NSUInteger i = 0;
    for (id al in DMSMRecentStages()) {
        if (i++ >= 8) break;
        NSDictionary *m = DMSMStageItemsMap(al);
        NSMutableArray *w = [NSMutableArray array];
        for (id it in m) {
            DMSMAttributedSize sz; CGPoint c = CGPointZero;
            NSString *geo = DMSMAttrAttributedSize(m[it], &sz) && DMSMAttrCenter(m[it], &c) ? [NSString stringWithFormat:@", size %.3f x %.3f of %.0f x %.0f, centre %.3f %.3f", sz.normalizedSize.width, sz.normalizedSize.height, sz.referenceBounds.size.width, sz.referenceBounds.size.height, c.x, c.y] : @"";
            [w addObject:[NSString stringWithFormat:@"%@ (role %lld, t %lld, policy %ld%@)", DMSMItemKey(it) ?: @"?", DMSMRoleOr(al, it, -1), DMSMAttrTimeOr(m[it], -1), DMSMPolicyOf(m[it]), geo]];
        }
        [o appendFormat:@"\n  stage %lu%@: %@", (unsigned long)i, DMSMIsMainIdentity(DMSMStageDisplayIdentity(al)) ? @"" : @" (other display)", [w componentsJoinedByString:@"; "]];
    }
    DMLog(o);
}
#if DEBUG
// stockwatch_<s> (debug): for <s> seconds, every display frame: is a visible status bar copy (window not hidden, alpha > 0) showing iOS's own leading
// region (a time label there) while not ours yet? The first such frame is logged with its time, and a summary at the end -- the "stock flash" check.
@interface DMStockWatch : NSObject
@property (nonatomic) CFTimeInterval until, startedAt;
@property (nonatomic) int frames, stockFrames;
@property (nonatomic) BOOL logged;
@end
@implementation DMStockWatch
- (void)tick:(CADisplayLink *)link {
    self.frames++;
    for (UIView *fg in gAllBarCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || fg.alpha < 0.01 || fg.bounds.size.width < 300.0 || objc_getAssociatedObject(fg, kLogoKey)) continue;
        BOOL hidden = NO; for (UIView *x = fg; x; x = x.superview) if (x.hidden || x.alpha < 0.01) { hidden = YES; break; }
        if (hidden) continue;
        UIView *c = DMLeadingContainer(fg), *t = c ? DMFirstStringView(c) : nil;
        if (!t || t.hidden || t.alpha < 0.01) continue;
        self.stockFrames++;
        if (!self.logged) { self.logged = YES; DMLog([NSString stringWithFormat:@"[stockwatch] FIRST stock frame %.3f s after the start: copy %p in %@ (time \"%@\")", CACurrentMediaTime() - self.startedAt, fg, NSStringFromClass([w class]), [(UILabel *)t text]]); }
        break;
    }
    if (CACurrentMediaTime() > self.until) {
        DMLog([NSString stringWithFormat:@"[stockwatch] done: %d frames, %d showed a stock status bar copy", self.frames, self.stockFrames]);
        [link invalidate];
    }
}
@end
static void DMStockWatchStart(double secs) {
    DMStockWatch *sw = [DMStockWatch new];
    sw.startedAt = CACurrentMediaTime(); sw.until = sw.startedAt + MIN(120.0, MAX(1.0, isfinite(secs) ? secs : 10.0));
    CADisplayLink *l = [CADisplayLink displayLinkWithTarget:sw selector:@selector(tick:)];
    [l addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog([NSString stringWithFormat:@"[stockwatch] watching for %.0f s", sw.until - sw.startedAt]);
}
#endif
#if DEBUG
// swtrace_<s> (debug, read-only): every call that takes an app layout or a window out of the App Switcher's model -- the switcher coordinator's
// removals and the model's / recents' own (SBAppSwitcherModel, SBRecentAppLayouts) -- with what it names and the images on the stack, to compare a
// real swipe-up in the App Switcher with our red light and Force Quit (the black "ghost" cards on 17/18, 1.5.2 item 4).
static CFTimeInterval gSWTraceUntil;
static BOOL DMSWTracing(void) { return CACurrentMediaTime() < gSWTraceUntil; }
static NSString *DMSymName(uintptr_t a);   // (below: the Objective-C method a code address is in)
static NSData *DMSymTable(const char *image);
MSBD_INTERNAL NSString *DMSWStack(void) {
    NSMutableArray *imgs = [NSMutableArray array];
    NSArray<NSNumber *> *addrs = [NSThread callStackReturnAddresses];
    for (NSUInteger i = 2; i < addrs.count && imgs.count < 14; i++) {
        Dl_info di; if (!dladdr((void *)addrs[i].unsignedLongValue, &di) || !di.dli_fname) continue;
        const char *sl = strrchr(di.dli_fname, '/'); const char *img = sl ? sl + 1 : di.dli_fname;
        if (strstr(img, "MacStatusBarCore") || strstr(img, "libdispatch") || strstr(img, "CoreFoundation")) continue;
        [imgs addObject:DMSymName((uintptr_t)addrs[i].unsignedLongValue)];
    }
    return [imgs componentsJoinedByString:@" < "];
}
MSBD_INTERNAL NSString *DMSWDescribe(id o) {   // (an app layout: its windows' apps; a display item: its app; an array: each)
    if (!o) return @"nil";
    if ([o isKindOfClass:[NSArray class]] || [o isKindOfClass:[NSSet class]]) { NSMutableArray *a = [NSMutableArray array]; for (id x in o) [a addObject:DMSWDescribe(x)]; return [NSString stringWithFormat:@"[%@]", [a componentsJoinedByString:@", "]]; }
    if ([o respondsToSelector:NSSelectorFromString(@"allItems")]) {
        NSMutableArray *a = [NSMutableArray array];
        for (id it in (DMCall(o, @"allItems") ?: @[])) { id b = [it respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(it, @"bundleIdentifier") : nil; [a addObject:b ?: @"?"]; }
        return [NSString stringWithFormat:@"layout %p {%@}", o, [a componentsJoinedByString:@" + "]];
    }
    if ([o respondsToSelector:NSSelectorFromString(@"bundleIdentifier")]) return [NSString stringWithFormat:@"item %@", DMCall(o, @"bundleIdentifier")];
    return NSStringFromClass([o class]);
}
static void DMSWLog(NSString *what) { if (DMSWTracing()) DMLog([NSString stringWithFormat:@"[swtrace] %@ <- %@", what, DMSWStack()]); }
static BOOL (*o_SWDelForItem)(id, SEL, id);
static BOOL DMSWDelForItem(id self, SEL _cmd, id item) { DMSWLog([NSString stringWithFormat:@"coordinator deleteAppLayoutForDisplayItem: %@", DMSWDescribe(item)]); BOOL r = o_SWDelForItem(self, _cmd, item); if (DMSWTracing()) DMLog([NSString stringWithFormat:@"[swtrace]   ... deleteAppLayoutForDisplayItem: returned %d", r]); return r; }
static void (*o_SWRemItem2)(id, SEL, id, long long);
static void DMSWRemItem2(id self, SEL _cmd, id item, long long reason) { DMSWLog([NSString stringWithFormat:@"coordinator _removeDisplayItem: %@ forReason: %lld", DMSWDescribe(item), reason]); o_SWRemItem2(self, _cmd, item, reason); }
static void (*o_SWRemItem3)(id, SEL, id, long long, id);
static void DMSWRemItem3(id self, SEL _cmd, id item, long long reason, id pref) { DMSWLog([NSString stringWithFormat:@"coordinator _removeDisplayItem: %@ forReason: %lld preferred: %@", DMSWDescribe(item), reason, DMSWDescribe(pref)]); o_SWRemItem3(self, _cmd, item, reason, pref); }
static void (*o_SWRemItem4)(id, SEL, id, long long, id, id);
static void DMSWRemItem4(id self, SEL _cmd, id item, long long reason, id pref, id origin) { DMSWLog([NSString stringWithFormat:@"coordinator _removeDisplayItem: %@ forReason: %lld preferred: %@ originating: %@", DMSWDescribe(item), reason, DMSWDescribe(pref), origin ? NSStringFromClass([origin class]) : @"nil"]); o_SWRemItem4(self, _cmd, item, reason, pref, origin); }
static void (*o_SWRemLayout)(id, SEL, id, long long);
static void DMSWRemLayout(id self, SEL _cmd, id al, long long reason) { DMSWLog([NSString stringWithFormat:@"coordinator _removeAppLayout: %@ forReason: %lld", DMSWDescribe(al), reason]); o_SWRemLayout(self, _cmd, al, reason); }
static void (*o_SWRemForItem)(id, SEL, id, BOOL);
static void DMSWRemForItem(id self, SEL _cmd, id item, BOOL destroy) { DMSWLog([NSString stringWithFormat:@"coordinator removeAppLayoutForDisplayItem: %@ shouldDestroyScene: %d", DMSWDescribe(item), destroy]); o_SWRemForItem(self, _cmd, item, destroy); }
static void (*o_SWDelBundle)(id, SEL, id);
static void DMSWDelBundle(id self, SEL _cmd, id b) { DMSWLog([NSString stringWithFormat:@"coordinator _deleteAppLayoutsMatchingBundleIdentifier: %@", b]); o_SWDelBundle(self, _cmd, b); }
static void (*o_SWContentDeleted)(id, SEL, id, id, id, long long);
static void DMSWContentDeleted(id self, SEL _cmd, id cc, id item, id al, long long reason) { DMSWLog([NSString stringWithFormat:@"coordinator switcherContentController: %@ deletedDisplayItem: %@ inAppLayout: %@ forReason: %lld", cc ? NSStringFromClass([cc class]) : @"nil", DMSWDescribe(item), DMSWDescribe(al), reason]); o_SWContentDeleted(self, _cmd, cc, item, al, reason); }
static void (*o_SWModelRemove)(id, SEL, id);
static void DMSWModelRemove(id self, SEL _cmd, id al) { DMSWLog([NSString stringWithFormat:@"SBAppSwitcherModel remove: %@", DMSWDescribe(al)]); o_SWModelRemove(self, _cmd, al); }
static void (*o_SWModelRemoveMany)(id, SEL, id);
static void DMSWModelRemoveMany(id self, SEL _cmd, id als) { DMSWLog([NSString stringWithFormat:@"SBAppSwitcherModel removeAppLayouts: %@", DMSWDescribe(als)]); o_SWModelRemoveMany(self, _cmd, als); }
static void (*o_SWModelReplace)(id, SEL, id, id);
static void DMSWModelReplace(id self, SEL _cmd, id a, id b) { DMSWLog([NSString stringWithFormat:@"SBAppSwitcherModel replaceAppLayout: %@ withAppLayout: %@", DMSWDescribe(a), DMSWDescribe(b)]); o_SWModelReplace(self, _cmd, a, b); }
static void (*o_SWModelFront)(id, SEL, id);
static void DMSWModelFront(id self, SEL _cmd, id al) { DMSWLog([NSString stringWithFormat:@"SBAppSwitcherModel addToFront: %@", DMSWDescribe(al)]); o_SWModelFront(self, _cmd, al); }
static void (*o_SWRecRemove)(id, SEL, id);
static void DMSWRecRemove(id self, SEL _cmd, id al) { DMSWLog([NSString stringWithFormat:@"SBRecentAppLayouts remove: %@", DMSWDescribe(al)]); o_SWRecRemove(self, _cmd, al); }
static void (*o_SWRecRemoveMany)(id, SEL, id);
static void DMSWRecRemoveMany(id self, SEL _cmd, id als) { DMSWLog([NSString stringWithFormat:@"SBRecentAppLayouts removeAppLayouts: %@", DMSWDescribe(als)]); o_SWRecRemoveMany(self, _cmd, als); }
static void (*o_SWRecReplace)(id, SEL, id, id);
static void DMSWRecReplace(id self, SEL _cmd, id a, id b) { DMSWLog([NSString stringWithFormat:@"SBRecentAppLayouts replaceAppLayout: %@ withAppLayout: %@", DMSWDescribe(a), DMSWDescribe(b)]); o_SWRecReplace(self, _cmd, a, b); }
static void (*o_SWRecFront)(id, SEL, id);
static void DMSWRecFront(id self, SEL _cmd, id al) { DMSWLog([NSString stringWithFormat:@"SBRecentAppLayouts addToFront: %@", DMSWDescribe(al)]); o_SWRecFront(self, _cmd, al); }
static void (*o_SWRecAddAt)(id, SEL, id, unsigned long long);
static void DMSWRecAddAt(id self, SEL _cmd, id al, unsigned long long i) { DMSWLog([NSString stringWithFormat:@"SBRecentAppLayouts addAppLayout: %@ atIndex: %llu", DMSWDescribe(al), i]); o_SWRecAddAt(self, _cmd, al, i); }
// ptrtrace_<s> (debug, read-only): SpringBoard's system pointer interaction for window cards -- which registered view a pointer request reaches,
// what the page view answers and the edge-resize helper's band (frame, inner / outer / corner lengths, the hovered edge): item 7 of 1.5.2.
static CFTimeInterval gPTRTraceUntil;
static id (*o_PTRMgrRegion)(id, SEL, id, id, id, id);
static id DMPTRMgrRegion(id self, SEL _cmd, id inter, id win, id req, id def) {
    id r = o_PTRMgrRegion(self, _cmd, inter, win, req, def);
    if (CACurrentMediaTime() < gPTRTraceUntil) {
        CGPoint loc = [req respondsToSelector:@selector(location)] ? [(UIPointerRegionRequest *)req location] : CGPointZero;
        UIView *av = [self respondsToSelector:NSSelectorFromString(@"activePointerRegionView")] ? DMCall(self, @"activePointerRegionView") : nil;
        DMLog([NSString stringWithFormat:@"[ptrtrace] manager: request at %@ in %@ -> %@ %@ (active view %@)", NSStringFromCGPoint(loc), NSStringFromClass([win class]), r ? NSStringFromCGRect([(UIPointerRegion *)r rect]) : @"nil",
            r ? [(UIPointerRegion *)r identifier] : @"", av ? NSStringFromClass([av class]) : @"none"]);
    }
    return r;
}
static BOOL (*o_PTRPageBegin)(id, SEL, id, CGPoint, id);
static BOOL DMPTRPageBegin(id self, SEL _cmd, id req, CGPoint loc, id view) {
    BOOL r = o_PTRPageBegin(self, _cmd, req, loc, view);
    if (CACurrentMediaTime() < gPTRTraceUntil) DMLog([NSString stringWithFormat:@"[ptrtrace] page %p: should begin at %@ for %@ -> %d", self, NSStringFromCGPoint(loc), NSStringFromClass([view class]), r]);
    return r;
}
static BOOL (*o_PTRHelper)(id, SEL, CGPoint, CGRect, double, double, double, unsigned long long, unsigned long long *, CGRect *);
static BOOL DMPTRHelper(id self, SEL _cmd, CGPoint loc, CGRect frame, double inner, double outer, double corner, unsigned long long occupied, unsigned long long *edge, CGRect *region) {
    BOOL r = o_PTRHelper(self, _cmd, loc, frame, inner, outer, corner, occupied, edge, region);
    if (CACurrentMediaTime() < gPTRTraceUntil) DMLog([NSString stringWithFormat:@"[ptrtrace] helper: %@ in frame %@ inner %.1f outer %.1f corner %.1f occupied %llu -> %d edge %llu region %@", NSStringFromCGPoint(loc), NSStringFromCGRect(frame), inner, outer, corner, occupied, r, edge ? *edge : 0, region ? NSStringFromCGRect(*region) : @"-"]);
    return r;
}
static void DMPTRTraceStart(double secs) {
    static BOOL hooked = NO;
    if (!hooked) {
        hooked = YES;
        Class mgr = objc_getClass("SBSystemPointerInteractionManager"), page = objc_getClass("SBAppSwitcherPageView"), helper = objc_getClass("SBEdgeResizeSystemPointerInteractionHelper");
        SEL s1 = sel_registerName("pointerInteraction:window:regionForRequest:defaultRegion:"), s2 = sel_registerName("shouldBeginPointerInteractionRequest:atLocation:forView:");
        SEL s3 = sel_registerName("shouldBeginPointerInteractionAtLocation:frame:innerLengthOfInteractionRegion:outerLengthOfInteractionRegion:cornerLengthOfInteractionRegion:occupiedCorners:hoveringOverEdge:pointerRegion:");
        if (mgr && class_getInstanceMethod(mgr, s1)) MSHookMessageEx(mgr, s1, (IMP)DMPTRMgrRegion, (IMP *)&o_PTRMgrRegion);
        if (page && class_getInstanceMethod(page, s2)) MSHookMessageEx(page, s2, (IMP)DMPTRPageBegin, (IMP *)&o_PTRPageBegin);
        if (helper && class_getClassMethod(helper, s3)) MSHookMessageEx(object_getClass((id)helper), s3, (IMP)DMPTRHelper, (IMP *)&o_PTRHelper);
        DMLog([NSString stringWithFormat:@"[ptrtrace] hooks: manager %d page %d helper %d", o_PTRMgrRegion != NULL, o_PTRPageBegin != NULL, o_PTRHelper != NULL]);
    }
    gPTRTraceUntil = CACurrentMediaTime() + MIN(600.0, MAX(1.0, isfinite(secs) ? secs : 60.0));
}
static void DMSWTraceStart(double secs) {
    static BOOL hooked = NO;
    if (!hooked) {
        hooked = YES;
        // (iPadOS 15: the same calls live on SBMainSwitcherViewController -- methsearch_ on the M1, the same type encodings)
        Class co = objc_getClass("SBMainSwitcherControllerCoordinator") ?: objc_getClass("SBMainSwitcherViewController"), mo = objc_getClass("SBAppSwitcherModel"), re = objc_getClass("SBRecentAppLayouts");
        struct { Class c; const char *sel; void *fn; void **orig; const char *enc; } rows[] = {
            { co, "deleteAppLayoutForDisplayItem:", (void *)DMSWDelForItem, (void **)&o_SWDelForItem, "B24@0:8@16" },
            { co, "_removeDisplayItem:forReason:", (void *)DMSWRemItem2, (void **)&o_SWRemItem2, "v32@0:8@16q24" },
            { co, "_removeDisplayItem:forReason:preferredAppLayoutForRemovalAnimationIfAny:", (void *)DMSWRemItem3, (void **)&o_SWRemItem3, "v40@0:8@16q24@32" },
            { co, "_removeDisplayItem:forReason:preferredAppLayoutForRemovalAnimationIfAny:originatingSwitcherContentController:", (void *)DMSWRemItem4, (void **)&o_SWRemItem4, "v48@0:8@16q24@32@40" },
            { co, "_removeAppLayout:forReason:", (void *)DMSWRemLayout, (void **)&o_SWRemLayout, "v32@0:8@16q24" },
            { co, "removeAppLayoutForDisplayItem:shouldDestroyScene:", (void *)DMSWRemForItem, (void **)&o_SWRemForItem, "v28@0:8@16B24" },
            { co, "_deleteAppLayoutsMatchingBundleIdentifier:", (void *)DMSWDelBundle, (void **)&o_SWDelBundle, "v24@0:8@16" },
            { co, "switcherContentController:deletedDisplayItem:inAppLayout:forReason:", (void *)DMSWContentDeleted, (void **)&o_SWContentDeleted, "v48@0:8@16@24@32q40" },
            { mo, "remove:", (void *)DMSWModelRemove, (void **)&o_SWModelRemove, "v24@0:8@16" },
            { mo, "removeAppLayouts:", (void *)DMSWModelRemoveMany, (void **)&o_SWModelRemoveMany, "v24@0:8@16" },
            { mo, "replaceAppLayout:withAppLayout:", (void *)DMSWModelReplace, (void **)&o_SWModelReplace, "v32@0:8@16@24" },
            { mo, "addToFront:", (void *)DMSWModelFront, (void **)&o_SWModelFront, "v24@0:8@16" },
            { re, "remove:", (void *)DMSWRecRemove, (void **)&o_SWRecRemove, "v24@0:8@16" },
            { re, "removeAppLayouts:", (void *)DMSWRecRemoveMany, (void **)&o_SWRecRemoveMany, "v24@0:8@16" },
            { re, "replaceAppLayout:withAppLayout:", (void *)DMSWRecReplace, (void **)&o_SWRecReplace, "v32@0:8@16@24" },
            { re, "addToFront:", (void *)DMSWRecFront, (void **)&o_SWRecFront, "v24@0:8@16" },
            { re, "addAppLayout:atIndex:", (void *)DMSWRecAddAt, (void **)&o_SWRecAddAt, "v32@0:8@16Q24" },
        };
        for (size_t i = 0; i < sizeof rows / sizeof rows[0]; i++) {
            Method m = rows[i].c ? class_getInstanceMethod(rows[i].c, sel_registerName(rows[i].sel)) : NULL;
            if (!m) { DMLog([NSString stringWithFormat:@"[swtrace] %s: not there, not traced", rows[i].sel]); continue; }
            if (rows[i].enc && strcmp(method_getTypeEncoding(m), rows[i].enc) != 0) { DMLog([NSString stringWithFormat:@"[swtrace] %s: %s, not as expected, not traced", rows[i].sel, method_getTypeEncoding(m)]); continue; }
            MSHookMessageEx(rows[i].c, sel_registerName(rows[i].sel), (IMP)rows[i].fn, (IMP *)rows[i].orig);
        }
    }
    for (NSString *img in @[@"/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", @"/System/Library/PrivateFrameworks/SpringBoardHome.framework/SpringBoardHome",
                            @"/System/Library/PrivateFrameworks/SpringBoardFoundation.framework/SpringBoardFoundation", @"/System/Library/PrivateFrameworks/BaseBoard.framework/BaseBoard",
                            @"/System/Library/PrivateFrameworks/FrontBoard.framework/FrontBoard"]) DMSymTable(img.UTF8String);   // (built now, not inside a transition)
    double s = MIN(600.0, MAX(1.0, isfinite(secs) ? secs : 60.0));
    gSWTraceUntil = CACurrentMediaTime() + s;
    DMLog([NSString stringWithFormat:@"[swtrace] on for %.0f s", s]);
}
// kbtrace_<s> (debug, read-only): who asks for the keyboard focus -- SpringBoard's user focus requests (with the methods on the stack), the keyboard
// arbiter's focus requests by client (in SpringBoard's process; KeyboardArbiter.framework) and the transient overlay transactions around them: the
// Spotlight keyboard over Stage Manager windows (1.7.0, SMSpotKeyboard.h). Every hook returns what Apple's method does.
static CFTimeInterval gKBTraceUntil;
static BOOL DMKBTracing(void) { return CACurrentMediaTime() < gKBTraceUntil; }
static NSString *DMKBHandleName(id h) {   // (an arbiter client handle: its app and pid)
    if (!h) return @"nil";
    NSString *b = [h respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(h, @"bundleIdentifier") : nil;
    int pid = [h respondsToSelector:NSSelectorFromString(@"processIdentifier")] ? ((int (*)(id, SEL))objc_msgSend)(h, NSSelectorFromString(@"processIdentifier")) : -1;
    return [NSString stringWithFormat:@"%@ (pid %d)", b ?: NSStringFromClass([h class]), pid];
}
static void (*o_KBUserFocus)(id, SEL, id, id, id);
static void DMKBUserFocus(id self, SEL _cmd, id scene, id reason, id completion) {
    if (DMKBTracing()) DMLog([NSString stringWithFormat:@"[kbtrace] user focus request for %@ (%@) <- %@", [scene valueForKey:@"identifier"], reason, DMSWStack()]);
    o_KBUserFocus(self, _cmd, scene, reason, completion);
}
static void (*o_KBFocusApp3)(id, SEL, int, id, id);
static void DMKBFocusApp3(id self, SEL _cmd, int pid, id ctx, id completion) {
    if (DMKBTracing()) DMLog([NSString stringWithFormat:@"[kbtrace] arbiter: %@ asks focus for pid %d (context %@)", DMKBHandleName(self), pid, ctx]);
    o_KBFocusApp3(self, _cmd, pid, ctx, completion);
}
static void (*o_KBFocusApp4)(id, SEL, int, id, BOOL, id);
static void DMKBFocusApp4(id self, SEL _cmd, int pid, id ctx, BOOL steal, id completion) {
    if (DMKBTracing()) DMLog([NSString stringWithFormat:@"[kbtrace] arbiter: %@ asks focus for pid %d, stealing the keyboard %d (context %@)", DMKBHandleName(self), pid, steal, ctx]);
    o_KBFocusApp4(self, _cmd, pid, ctx, steal, completion);
}
static void (*o_KBHandlerFocus)(id, SEL, id, BOOL);
static void DMKBHandlerFocus(id self, SEL _cmd, id handler, BOOL steal) {
    if (DMKBTracing()) DMLog([NSString stringWithFormat:@"[kbtrace] arbiter: focus requested by %@, steal %d", DMKBHandleName(handler), steal]);
    o_KBHandlerFocus(self, _cmd, handler, steal);
}
static void (*o_KBTxBegin[2])(id, SEL), (*o_KBTxDone[2])(id, SEL);
static void DMKBTxBegin0(id self, SEL _cmd) { if (DMKBTracing()) DMLog(@"[kbtrace] transient overlay presentation begins"); o_KBTxBegin[0](self, _cmd); }
static void DMKBTxDone0(id self, SEL _cmd) { if (DMKBTracing()) DMLog(@"[kbtrace] transient overlay presentation completes"); o_KBTxDone[0](self, _cmd); }
static void DMKBTxBegin1(id self, SEL _cmd) { if (DMKBTracing()) DMLog(@"[kbtrace] transient overlay dismissal begins"); o_KBTxBegin[1](self, _cmd); }
static void DMKBTxDone1(id self, SEL _cmd) { if (DMKBTracing()) DMLog(@"[kbtrace] transient overlay dismissal completes"); o_KBTxDone[1](self, _cmd); }
static void DMKBTraceStart(double secs) {
    static BOOL hooked = NO;
    if (!hooked) {
        hooked = YES;
        Class kfc = objc_getClass("SBWorkspaceKeyboardFocusController"), handle = objc_getClass("_UIKeyboardArbiterClientHandle"), arb = objc_getClass("_UIKeyboardArbiter");
        Class pre = objc_getClass("SBTransientOverlayPresentWorkspaceTransaction"), dis = objc_getClass("SBTransientOverlayDismissWorkspaceTransaction");
        struct { Class c; const char *sel; void *fn; void **orig; const char *enc; } rows[] = {
            { kfc, "userFocusRequestForScene:reason:completion:", (void *)DMKBUserFocus, (void **)&o_KBUserFocus, "v40@0:8@16@24@?32" },
            { handle, "focusApplicationWithProcessIdentifier:context:onCompletion:", (void *)DMKBFocusApp3, (void **)&o_KBFocusApp3, "v36@0:8i16@20@?28" },
            { handle, "focusApplicationWithProcessIdentifier:context:stealingKeyboard:onCompletion:", (void *)DMKBFocusApp4, (void **)&o_KBFocusApp4, "v40@0:8i16@20B28@?32" },
            { arb, "handlerRequestedFocus:shouldStealKeyboard:", (void *)DMKBHandlerFocus, (void **)&o_KBHandlerFocus, "v28@0:8@16B24" },
            { pre, "_begin", (void *)DMKBTxBegin0, (void **)&o_KBTxBegin[0], "v16@0:8" }, { pre, "_didComplete", (void *)DMKBTxDone0, (void **)&o_KBTxDone[0], "v16@0:8" },
            { dis, "_begin", (void *)DMKBTxBegin1, (void **)&o_KBTxBegin[1], "v16@0:8" }, { dis, "_didComplete", (void *)DMKBTxDone1, (void **)&o_KBTxDone[1], "v16@0:8" },
        };
        for (size_t i = 0; i < sizeof rows / sizeof rows[0]; i++) {
            Method m = rows[i].c ? class_getInstanceMethod(rows[i].c, sel_registerName(rows[i].sel)) : NULL;
            if (!m || strcmp(method_getTypeEncoding(m), rows[i].enc) != 0) { DMLog([NSString stringWithFormat:@"[kbtrace] %s: %s, not traced", rows[i].sel, m ? method_getTypeEncoding(m) : "not there"]); continue; }
            MSHookMessageEx(rows[i].c, sel_registerName(rows[i].sel), (IMP)rows[i].fn, (IMP *)rows[i].orig);
        }
        for (NSString *img in @[@"/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", @"/System/Library/PrivateFrameworks/FrontBoard.framework/FrontBoard",
                                @"/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore"]) DMSymTable(img.UTF8String);   // (built now, not inside a transition)
    }
    double s = MIN(600.0, MAX(1.0, isfinite(secs) ? secs : 60.0));
    gKBTraceUntil = CACurrentMediaTime() + s;
    DMLog([NSString stringWithFormat:@"[kbtrace] on for %.0f s", s]);
}
// dotstrace_<s> (debug, read-only): every -[SBTopAffordanceDotsView setAlpha:] (the three multitasking dots inside SpringBoard's top affordance view)
// with the value and the methods on the stack -- who keeps the dots at alpha 0 with Hide Multitasking Dots off (Aerial / Zetsu on 16, 1.6.0).
static CFTimeInterval gDotsTraceUntil;
MSBD_INTERNAL NSString *DMSWStack(void);
static void (*o_TAAutoHides)(id, SEL, BOOL);
static void DMTAAutoHides(id self, SEL _cmd, BOOL v) {   // (-[SBTopAffordanceViewController setAutoHides:], while tracing)
    if (CACurrentMediaTime() < gDotsTraceUntil) DMLog([NSString stringWithFormat:@"[dotstrace] %@ %p setAutoHides:%d <- %@", NSStringFromClass([self class]), self, v, DMSWStack()]);
    o_TAAutoHides(self, _cmd, v);
}
static void DMDotsTraceStart(double secs) {
    static BOOL hooked;
    Class ta = objc_getClass("SBTopAffordanceViewController");
    Method m = ta ? class_getInstanceMethod(ta, sel_registerName("setAutoHides:")) : NULL;
    if (!hooked && m && !strcmp(method_getTypeEncoding(m), "v20@0:8B16")) { hooked = YES; MSHookMessageEx(ta, sel_registerName("setAutoHides:"), (IMP)DMTAAutoHides, (IMP *)&o_TAAutoHides); }
    for (UIView *aff in gDotsViews.allObjects ?: @[]) {   // (each affordance seen: its controller's auto-hide now, and whose it is)
        UIResponder *r = aff.nextResponder;
        id vc = [r isKindOfClass:[UIViewController class]] ? r : nil;
        BOOL ah = vc && [vc respondsToSelector:sel_registerName("autoHides")] ? ((BOOL (*)(id, SEL))objc_msgSend)(vc, sel_registerName("autoHides")) : NO;
        NSMutableString *chain = [NSMutableString string];
        for (UIViewController *p = ((UIViewController *)vc).parentViewController; p && chain.length < 400; p = p.parentViewController) [chain appendFormat:@" < %@", NSStringFromClass([p class])];
        DMLog([NSString stringWithFormat:@"[dotstrace] affordance %p in window %@: %@ autoHides %d%@", aff, NSStringFromClass([aff.window class]), NSStringFromClass([vc class]), ah, chain]);
    }
    for (NSString *img in @[@"/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", @"/System/Library/PrivateFrameworks/SpringBoardFoundation.framework/SpringBoardFoundation",
                            @"/System/Library/Frameworks/UIKit.framework/UIKit", @"/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore"]) DMSymTable(img.UTF8String);
    double s = MIN(600.0, MAX(1.0, isfinite(secs) ? secs : 60.0));
    gDotsTraceUntil = CACurrentMediaTime() + s;
    DMLog([NSString stringWithFormat:@"[dotstrace] on for %.0f s", s]);
}
#endif
#if DEBUG
// lockcycle_<s> (debug): a whole lock / wake / unlock cycle run INSIDE SpringBoard (no network needed): power press, <s> seconds locked (2-120), Home
// press to wake, a bottom-edge swipe up to open (portrait, then landscape coordinates, up to 4 tries), the result logged, brightness 0. The 17.5
// iPad's Wi-Fi sleeps once it is locked (24 Oct: unreachable for 12 min after a power press), so a wake sent over ssh never arrived; the CPU is kept
// awake for the cycle with a power assertion so the timers fire on time.
static uint32_t gLockCycleAssertion = 0;
static void DMLockCycleFinish(BOOL ok, int tries) {
    id m = DMSBManager("SBLockScreenManager");
    DMLog([NSString stringWithFormat:@"[lockcycle] %@ after %d tries: isUILocked %d, Cover Sheet %d", ok ? @"UNLOCKED" : @"STILL LOCKED", tries, DMLockUp(m), DMCoverSheetShown()]);
    if (tries > 0) DMRunTrigger(@"brightness_0");   // (only after a wake of ours)
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    int (*rel)(uint32_t) = iokit ? (int (*)(uint32_t))dlsym(iokit, "IOPMAssertionRelease") : NULL;
    if (gLockCycleAssertion && rel) rel(gLockCycleAssertion);
    gLockCycleAssertion = 0;
}
MSBD_INTERNAL void DMLockCycleStep(int tries) {
    id m = DMSBManager("SBLockScreenManager");
    if (!DMLockUp(m) && !DMCoverSheetShown() && (tries > 0 || DMProcessAge() > 10.0)) { DMLockCycleFinish(YES, tries); return; }   // (unlocked: done)
    if (tries == 0 && !DMLockUp(m)) { DMLockCycleFinish(YES, 0); return; }   // (never a Home press or a swipe on an unlocked iPad, even with the Cover Sheet down)
    if (tries >= 4) { DMLockCycleFinish(NO, tries); return; }
    int t = tries + 1;
    DMRunTrigger(@"hidbutton_0c_40_90");   // (wake; on this Lock Screen a Home press alone does not open it)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMRunTrigger(t % 2 ? @"mswpath_e_512,1365_512,700,300" : @"mswpath_e_683,1023_683,520,300");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLockCycleStep(t); });
    });
}
static void DMLockCycleStart(double secs) {
    secs = MIN(120.0, MAX(2.0, isfinite(secs) ? secs : 8.0));
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    int (*mk)(CFStringRef, uint32_t, CFStringRef, uint32_t *) = iokit ? (int (*)(CFStringRef, uint32_t, CFStringRef, uint32_t *))dlsym(iokit, "IOPMAssertionCreateWithName") : NULL;
    int rc = -1;
    if (mk && !gLockCycleAssertion) {
        rc = mk(CFSTR("PreventUserIdleSystemSleep"), 255, CFSTR("MacStatusBar lock cycle (debug)"), &gLockCycleAssertion);
        if (rc != 0) { gLockCycleAssertion = 0; rc = mk(CFSTR("NoIdleSleepAssertion"), 255, CFSTR("MacStatusBar lock cycle (debug)"), &gLockCycleAssertion); if (rc != 0) gLockCycleAssertion = 0; }
    }
    DMLog([NSString stringWithFormat:@"[lockcycle] locking for %.0f s (power assertion %@)", secs, gLockCycleAssertion ? @"held" : [NSString stringWithFormat:@"not held, rc %d", rc]]);
    DMRunTrigger(@"hidbutton_0c_30_90");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(secs * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLog(@"[lockcycle] waking"); DMLockCycleStep(0); });
}
// fstrace_<seconds> (debug, read-only): who gives a Stage Manager window which sizing policy.
// iPadOS 17 port, round 2: our full-screen request (maximized, full width and height) was stored back as snap-to-grid. For <seconds>, every
// attributes object SpringBoard makes with policy 2 or with full width and height, every policy change, and every attributes write into a
// transition context, is logged with the methods on the stack (DMSymName: the nearest Objective-C method start in its image, one sorted table
// per image, built once). Nothing is changed: each hook returns what Apple's method returned.
typedef struct { uintptr_t imp; const char *cls; SEL sel; BOOL meta; } DMSymEnt;
static NSMutableDictionary<NSString *, NSData *> *gSymTables;
static int DMSymCmp(const void *a, const void *b) { uintptr_t x = ((const DMSymEnt *)a)->imp, y = ((const DMSymEnt *)b)->imp; return x < y ? -1 : (x > y ? 1 : 0); }
static NSData *DMSymTable(const char *image) {
    NSString *key = @(image);
    @synchronized ([NSObject class]) {
        if (!gSymTables) gSymTables = [NSMutableDictionary dictionary];
        NSData *have = gSymTables[key];
        if (have) return have;
        NSMutableData *d = [NSMutableData data];
        unsigned n = 0; const char **names = objc_copyClassNamesForImage(image, &n);
        for (unsigned i = 0; i < n; i++) {
            Class c = objc_getClass(names[i]); if (!c) continue;
            for (int meta = 0; meta < 2; meta++) {
                Class k = meta ? object_getClass((id)c) : c;
                unsigned mc = 0; Method *ms = class_copyMethodList(k, &mc);
                for (unsigned j = 0; j < mc; j++) {
                    DMSymEnt e = { (uintptr_t)method_getImplementation(ms[j]) & 0x0000000FFFFFFFFFULL, class_getName(c), method_getName(ms[j]), (BOOL)meta };
                    [d appendBytes:&e length:sizeof e];
                }
                free(ms);
            }
        }
        free(names);
        if (d.length) qsort(d.mutableBytes, d.length / sizeof(DMSymEnt), sizeof(DMSymEnt), DMSymCmp);
        gSymTables[key] = d;
        return d;
    }
}
static NSString *DMSymName(uintptr_t a) {
    a &= 0x0000000FFFFFFFFFULL;
    Dl_info info; memset(&info, 0, sizeof info);
    if (!a || !dladdr((void *)a, &info) || !info.dli_fname) return [NSString stringWithFormat:@"%lx (no image)", (unsigned long)a];
    const char *img = strrchr(info.dli_fname, '/') ? strrchr(info.dli_fname, '/') + 1 : info.dli_fname;
    unsigned long off = (unsigned long)(a - ((uintptr_t)info.dli_fbase & 0x0000000FFFFFFFFFULL));
    NSData *t = DMSymTable(info.dli_fname);
    const DMSymEnt *e = (const DMSymEnt *)t.bytes; size_t lo = 0, hi = t.length / sizeof(DMSymEnt);
    while (lo < hi) { size_t mid = (lo + hi) / 2; if (e[mid].imp <= a) lo = mid + 1; else hi = mid; }
    if (lo == 0) return [NSString stringWithFormat:@"%s+0x%lx%@", img, off, info.dli_sname ? [NSString stringWithFormat:@" (%s)", info.dli_sname] : @""];
    const DMSymEnt *b = &e[lo - 1];
    return [NSString stringWithFormat:@"%c[%s %s]+%lu (%s+0x%lx)", b->meta ? '+' : '-', b->cls, sel_getName(b->sel), (unsigned long)(a - b->imp), img, off];
}
static CFTimeInterval gFSTraceUntil = 0;
static int gFSTraceLeft = 0;
static BOOL DMFSTracing(void) { return gFSTraceLeft > 0 && CACurrentMediaTime() < gFSTraceUntil; }
static void DMFSTrace(NSString *what) {
    if (!DMFSTracing()) return;
    gFSTraceLeft--;
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
    NSMutableString *s = [NSMutableString stringWithFormat:@"[fstrace] %@ (%@ thread)", what, [NSThread isMainThread] ? @"main" : @"another"];
    for (NSUInteger i = 1; i < ret.count && i < 18; i++) [s appendFormat:@"\n    %@", DMSymName((uintptr_t)ret[i].unsignedLongLongValue)];
    DMLog(s);
}
static NSString *DMFSAttrText(id a) {
    if (!a) return @"nil";
    DMSMAttributedSize s; memset(&s, 0, sizeof s);
    BOOL haveSize = DMSMAttrAttributedSize(a, &s);
    BOOL managed = NO; BOOL haveManaged = DMSMAttrSystemManaged(a, &managed);
    return [NSString stringWithFormat:@"%p policy %lld size %@ type %lld, time %lld, managed %@", a, DMSMPolicyOr(a, -1), haveSize ? NSStringFromCGSize(s.normalizedSize) : @"?", haveSize ? s.type : -1LL,
        (long long)DMSMAttrTimeOr(a, -1), haveManaged ? (managed ? @"yes" : @"no") : @"?"];
}
static id (*o_FSModPolicy)(id, SEL, long long);
static id DMFSModPolicy(id self, SEL _cmd, long long p) {
    id r = o_FSModPolicy(self, _cmd, p);
    if (DMFSTracing()) { long long old = DMSMPolicyOr(self, -1); if (old != p) DMFSTrace([NSString stringWithFormat:@"policy %lld -> %lld: %@ -> %@", old, p, DMFSAttrText(self), DMFSAttrText(r)]); }
    return r;
}
static id (*o_FSModSize)(id, SEL, DMSMAttributedSize);
static id DMFSModSize(id self, SEL _cmd, DMSMAttributedSize s) {
    id r = o_FSModSize(self, _cmd, s);
    if (DMFSTracing() && (s.type == 3 || DMSMPolicyOr(self, -1) == 2)) DMFSTrace([NSString stringWithFormat:@"size %@ type %lld put on %@ -> %@", NSStringFromCGSize(s.normalizedSize), s.type, DMFSAttrText(self), DMFSAttrText(r)]);
    return r;
}
static id (*o_FSInit9)(id, SEL, long long, long long, long long, DMSMAttributedSize, CGPoint, long long, DMSMAttributedSize, CGPoint, BOOL);
static id DMFSInit9(id self, SEL _cmd, long long o, long long t, long long p, DMSMAttributedSize s, CGPoint c, long long occ, DMSMAttributedSize us, CGPoint peek, BOOL managed) {
    id r = o_FSInit9(self, _cmd, o, t, p, s, c, occ, us, peek, managed);
    if (DMFSTracing() && (p == 2 || s.type == 3)) DMFSTrace([NSString stringWithFormat:@"new attributes (9): policy %lld size %@ type %lld centre %@ occlusion %lld peek %@ managed %d time %lld -> %p", p, NSStringFromCGSize(s.normalizedSize), s.type, NSStringFromCGPoint(c), occ, NSStringFromCGPoint(peek), managed, t, r]);
    return r;
}
static id (*o_FSInit5)(id, SEL, long long, long long, long long, DMSMAttributedSize, CGPoint);
static id DMFSInit5(id self, SEL _cmd, long long o, long long t, long long p, DMSMAttributedSize s, CGPoint c) {
    id r = o_FSInit5(self, _cmd, o, t, p, s, c);
    if (DMFSTracing() && (p == 2 || s.type == 3)) DMFSTrace([NSString stringWithFormat:@"new attributes (5): policy %lld size %@ type %lld centre %@ time %lld -> %p", p, NSStringFromCGSize(s.normalizedSize), s.type, NSStringFromCGPoint(c), t, r]);
    return r;
}
static id (*o_FSInitPlist)(id, SEL, id);
static id DMFSInitPlist(id self, SEL _cmd, id plist) {
    id r = o_FSInitPlist(self, _cmd, plist);
    if (DMFSTracing()) { long long p = DMSMPolicyOr(r, -1); DMSMAttributedSize s; if (p == 2 || (DMSMAttrAttributedSize(r, &s) && s.type == 3)) DMFSTrace([NSString stringWithFormat:@"attributes from a plist: %@", DMFSAttrText(r)]); }
    return r;
}
static void (*o_FSCtxSetAttrs)(id, SEL, id, id);
static void DMFSCtxSetAttrs(id self, SEL _cmd, id attrs, id entity) {
    o_FSCtxSetAttrs(self, _cmd, attrs, entity);
    if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"context %p (%@) gets %@ for %@", self, NSStringFromClass([self class]), DMFSAttrText(attrs), DMSMEntityUid(entity) ?: NSStringFromClass([entity class])]);
}
static unsigned long long (*o_FSSupported)(id, SEL, long long, long long);
static unsigned long long DMFSSupported(id self, SEL _cmd, long long content, long long container) {
    unsigned long long r = o_FSSupported(self, _cmd, content, container);
    if (DMFSTracing()) {
        static int n = 0;
        if (n++ < 12) DMLog([NSString stringWithFormat:@"[fstrace] supported sizing policies of %@ (content %lld, container %lld): 0x%llx", DMCall(self, @"sceneIdentifier") ?: NSStringFromClass([self class]), content, container, r]);
    }
    return r;
}
static NSString *DMFSSpaceText(id space) {
    NSMutableString *s = [NSMutableString string];
    for (id it in DMSMSpaceItems(space)) {
        CGPoint p = CGPointZero; CGSize z = CGSizeZero;
        DMSMItemPosition(it, &p); DMSMItemSize(it, &z);
        id di = [it respondsToSelector:NSSelectorFromString(@"displayItem")] ? DMCall(it, @"displayItem") : nil;
        NSString *b = [di respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(di, @"bundleIdentifier") : @"?";
        [s appendFormat:@" %@ %@ at %@;", [b componentsSeparatedByString:@"."].lastObject, NSStringFromCGSize(z), NSStringFromCGPoint(p)];
    }
    return s;
}
static id (*o_FSAutoLayout)(id, SEL, id, id, id, unsigned long long);
static id DMFSAutoLayout(id self, SEL _cmd, id space, id prev, id cfg, unsigned long long opt) {
    NSString *in = DMFSTracing() ? DMFSSpaceText(space) : nil;
    id r = o_FSAutoLayout(self, _cmd, space, prev, cfg, opt);
    if (in) {
        static int n = 0;
        CGRect b = CGRectNull; DMSMCfgBounds(cfg, &b);
        if (n++ < 16) DMLog([NSString stringWithFormat:@"[fstrace] auto-layout (options %llu, previous %d, container %@): in%@ -> out%@", opt, prev != nil, NSStringFromCGRect(b), in, DMFSSpaceText(r)]);
    }
    return r;
}
static void (*o_FSUpdateChamois)(id, SEL, id);
static void DMFSUpdateChamois(id self, SEL _cmd, id arg) {
    if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SpringBoard _updateChamoisWindowingUIEnabledIfNeededForTest:] %@", arg ? NSStringFromClass([arg class]) : @"nil"]);
    o_FSUpdateChamois(self, _cmd, arg);
}
static void (*o_FSSetChamoisUI)(id, SEL, BOOL);
static void DMFSSetChamoisUI(id self, SEL _cmd, BOOL on) {
    if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SBSwitcherController setChamoisWindowingUIEnabled:%d] on %p", on, self]);
    o_FSSetChamoisUI(self, _cmd, on);
}
// (iPadOS 18: the Stage Manager switch path moved -- SBSwitcherController owns the window management style and tells the coordinator; traced to
//  place the switch-off wait there, A12Z 24 Oct)
static long long DMFSStyleOf(id sc) {   // (the style is an unsigned integer: asked with its own type, never through DMCall)
    SEL s = NSSelectorFromString(@"windowManagementStyle");
    Method m = sc ? class_getInstanceMethod(object_getClass(sc), s) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m), "Q16@0:8") != 0) return -1;
    return (long long)((unsigned long long (*)(id, SEL))objc_msgSend)(sc, s);
}
static void (*o_FSSetChamoisMT)(id, SEL, BOOL);
static void DMFSSetChamoisMT(id self, SEL _cmd, BOOL on) {
    if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SBSwitcherController setChamoisMultitaskingEnabled:%d] on %p (style before %lld)", on, self, DMFSStyleOf(self)]);
    o_FSSetChamoisMT(self, _cmd, on);
    if (DMFSTracing()) DMLog([NSString stringWithFormat:@"[fstrace]   ... style after %lld", DMFSStyleOf(self)]);
}
static void (*o_FSWillStyle)(id, SEL, id);
static void DMFSWillStyle(id self, SEL _cmd, id sc) { if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SBMainSwitcherControllerCoordinator switcherControllerWillUpdateWindowManagementStyle:%p] (style %lld)", sc, DMFSStyleOf(sc)]); o_FSWillStyle(self, _cmd, sc); }
static void (*o_FSDidStyle)(id, SEL, id);
static void DMFSDidStyle(id self, SEL _cmd, id sc) { if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SBMainSwitcherControllerCoordinator switcherControllerDidUpdateWindowManagementStyle:%p] (style %lld)", sc, DMFSStyleOf(sc)]); o_FSDidStyle(self, _cmd, sc); }
static void (*o_FSNoteStyle)(id, SEL);
static void DMFSNoteStyle(id self, SEL _cmd) { if (DMFSTracing()) DMFSTrace([NSString stringWithFormat:@"-[SBFluidSwitcherViewController noteWindowManagementStyleDidChange] on %p", self]); o_FSNoteStyle(self, _cmd); }
static void DMFSTraceStart(double secs) {
    static BOOL hooked = NO;
    Class ac = objc_getClass("SBDisplayItemLayoutAttributes"), cc = objc_getClass("SBWorkspaceApplicationSceneTransitionContext");
    if (!hooked && ac) {
        hooked = YES;
        struct { Class c; const char *sel; void *fn; void **orig; const char *enc; } rows[] = {
            { objc_getClass("SBDeviceApplicationSceneHandle"), "_supportedSizingPoliciesForContentOrientation:containerOrientation:", (void *)DMFSSupported, (void **)&o_FSSupported, "Q32@0:8q16q24" },
            { objc_getClass("SpringBoard"), "_updateChamoisWindowingUIEnabledIfNeededForTest:", (void *)DMFSUpdateChamois, (void **)&o_FSUpdateChamois, "v24@0:8@16" },
            { objc_getClass("SBSwitcherController"), "setChamoisWindowingUIEnabled:", (void *)DMFSSetChamoisUI, (void **)&o_FSSetChamoisUI, "v20@0:8B16" },
            { objc_getClass("SBContinuousExposeAutoLayoutController"), "spaceByPerformingAutoLayoutWithSpace:previousSpace:configuration:options:", (void *)DMFSAutoLayout, (void **)&o_FSAutoLayout, NULL },
            { ac, "attributesByModifyingSizingPolicy:", (void *)DMFSModPolicy, (void **)&o_FSModPolicy, "@24@0:8q16" },
            { ac, "attributesByModifyingAttributedSize:", (void *)DMFSModSize, (void **)&o_FSModSize, "@72@0:8{SBDisplayItemAttributedSize={CGSize=dd}{CGRect={CGPoint=dd}{CGSize=dd}}q}16" },
            { ac, "initWithContentOrientation:lastInteractionTime:sizingPolicy:attributedSize:normalizedCenter:occlusionState:attributedUserSizeBeforeOverlapping:unoccludedPeekingCenter:positionIsSystemManaged:", (void *)DMFSInit9, (void **)&o_FSInit9, "@196@0:8q16q24q32{SBDisplayItemAttributedSize={CGSize=dd}{CGRect={CGPoint=dd}{CGSize=dd}}q}40{CGPoint=dd}96q112{SBDisplayItemAttributedSize={CGSize=dd}{CGRect={CGPoint=dd}{CGSize=dd}}q}120{CGPoint=dd}176B192" },
            { ac, "initWithContentOrientation:lastInteractionTime:sizingPolicy:attributedSize:normalizedCenter:", (void *)DMFSInit5, (void **)&o_FSInit5, "@112@0:8q16q24q32{SBDisplayItemAttributedSize={CGSize=dd}{CGRect={CGPoint=dd}{CGSize=dd}}q}40{CGPoint=dd}96" },
            { ac, "initWithPlistRepresentation:", (void *)DMFSInitPlist, (void **)&o_FSInitPlist, "@24@0:8@16" },
            { cc, "setRequestedLayoutAttributes:forEntity:", (void *)DMFSCtxSetAttrs, (void **)&o_FSCtxSetAttrs, "v32@0:8@16@24" },
            { objc_getClass("SBSwitcherController"), "setChamoisMultitaskingEnabled:", (void *)DMFSSetChamoisMT, (void **)&o_FSSetChamoisMT, "v20@0:8B16" },
            { objc_getClass("SBMainSwitcherControllerCoordinator"), "switcherControllerWillUpdateWindowManagementStyle:", (void *)DMFSWillStyle, (void **)&o_FSWillStyle, "v24@0:8@16" },
            { objc_getClass("SBMainSwitcherControllerCoordinator"), "switcherControllerDidUpdateWindowManagementStyle:", (void *)DMFSDidStyle, (void **)&o_FSDidStyle, "v24@0:8@16" },
            { objc_getClass("SBFluidSwitcherViewController"), "noteWindowManagementStyleDidChange", (void *)DMFSNoteStyle, (void **)&o_FSNoteStyle, "v16@0:8" },
        };
        for (size_t i = 0; i < sizeof rows / sizeof rows[0]; i++) {
            Method m = rows[i].c ? class_getInstanceMethod(rows[i].c, sel_registerName(rows[i].sel)) : NULL;
            if (!m) { DMLog([NSString stringWithFormat:@"[fstrace] %s: not there, not traced", rows[i].sel]); continue; }
            if (rows[i].enc && strcmp(method_getTypeEncoding(m), rows[i].enc) != 0) { DMLog([NSString stringWithFormat:@"[fstrace] %s: %s, not as expected, not traced", rows[i].sel, method_getTypeEncoding(m)]); continue; }
            MSHookMessageEx(rows[i].c, sel_registerName(rows[i].sel), (IMP)rows[i].fn, (IMP *)rows[i].orig);
        }
    }
    CFTimeInterval t0 = CACurrentMediaTime();
    DMSymTable("/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard");   // (built now, not inside a transition)
    DMSymTable("/System/Library/PrivateFrameworks/SpringBoardFoundation.framework/SpringBoardFoundation");
    DMSymTable("/System/Library/PrivateFrameworks/FrontBoard.framework/FrontBoard");
    gFSTraceLeft = 60;
    gFSTraceUntil = CACurrentMediaTime() + MIN(120.0, MAX(1.0, isfinite(secs) ? secs : 15.0));
    DMLog([NSString stringWithFormat:@"[fstrace] on for %.0f s (tables %.0f ms)", MIN(120.0, MAX(1.0, isfinite(secs) ? secs : 15.0)), (CACurrentMediaTime() - t0) * 1000]);
}
#endif
#if DEBUG
// smstrips / smstripwatch_<s> (debug, read-only): the Stage Manager engine's top bar -- every status bar copy in a window card (its app, a full-size
// card, the top full-screen card, the menu bar by DMSMStripIsMenuBar, its opacity and the opacity it shows with) and the screen's own bar, and which
// one shows now. "NONE" = no top bar on the screen.
static CGFloat DMSMDebugShownAlpha(UIView *v) {   // (its own opacity times every ancestor's, as drawn now: presentation values)
    CGFloat a = 1.0;
    for (UIView *x = v; x; x = x.superview) {
        if (x.hidden) return 0.0;
        CALayer *p = x.layer.presentationLayer ?: x.layer;
        a *= p.opacity;
    }
    return a;
}
static NSString *DMSMDebugStrips(NSString **verdict, BOOL coarse) {
    NSMutableArray *parts = [NSMutableArray array];
    NSString *shown = nil;
    for (UIView *fg in gAllBarCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || fg.bounds.size.width <= 300.0) continue;
        NSString *wc = NSStringFromClass([w class]);
        BOOL main = [wc isEqualToString:@"UIStatusBarWindow"] || [wc isEqualToString:@"SBStatusBarWindow"], sw = [wc isEqualToString:@"SBMainSwitcherWindow"];
        if (!main && !sw) continue;
        CGFloat vis = DMSMDebugShownAlpha(fg);
        NSString *who = @"screen";
        if (!main) {
            UIView *card = DMSMCardOfView(fg);   // (the window card it is in, as everywhere: code review CR10)
            NSString *b = card ? DMSMCardBundle(card) : nil;
            NSUInteger idx = card ? [card.superview.subviews indexOfObjectIdenticalTo:card] : NSNotFound;
            who = [NSString stringWithFormat:@"%@#%ld%@%@%@", b ?: @"?", idx == NSNotFound ? -1L : (long)idx, DMSMCardIsFullSize(card) ? @" full" : @"", DMSMInFullScreenCard(fg) ? @" top" : @"", DMSMStripIsMenuBar(fg) ? @" menubar" : @""];
        }
        BOOL ours = [gCopies containsObject:fg], held = [objc_getAssociatedObject(fg, kHoldKey) boolValue];
        [parts addObject:[NSString stringWithFormat:coarse ? @"%@ a%.1f v%.1f%@%@" : @"%@ a%.2f v%.2f%@%@", who, fg.alpha, vis, ours ? @"" : @" notours", held ? @" held" : @""]];
        if (vis > 0.5 && !shown) shown = main ? @"the screen's bar" : who;
    }
    if (verdict) *verdict = shown;
    return [parts componentsJoinedByString:@" | "];
}
#endif
#if DEBUG
#endif
// ---- debug: a launch's transition context write by write (ctxtrace_<s>, GitHub #10 follow-up): which of SpringBoard's builders names the window it
// activates, and where -- the activating window, the roles, a context of its own -- each with the object's address, so the finalize line (the
// launch join's [smctx]) can be matched. Hooks go in at the first use and only log, while the time asked for runs.
static CFTimeInterval gCtxTraceUntil = 0;
static void (*o_CTSetAct)(id, SEL, id), (*o_CTSetRole)(id, SEL, id, long long), (*o_CTSetAppCtx)(id, SEL, id), (*o_CTModify)(id, SEL, id), (*o_CTFront)(id, SEL, id);
static void (*o_CTActivateWE)(id, SEL, id, id, id, id);
MSBD_INTERNAL NSString *DMCtxTraceName(id e) {
    if (!e) return @"nil";
    SEL ap = NSSelectorFromString(@"application");
    id app = [e respondsToSelector:ap] ? ((id (*)(id, SEL))objc_msgSend)(e, ap) : nil;
    id b = [app respondsToSelector:@selector(bundleIdentifier)] ? [app bundleIdentifier] : nil;
    return b ? [NSString stringWithFormat:@"%@ (%p)", b, e] : [NSString stringWithFormat:@"%@ %p", NSStringFromClass([e class]), e];
}
MSBD_INTERNAL BOOL DMCtxTraceOn(void) { return CACurrentMediaTime() < gCtxTraceUntil; }
static void h_CTSetAct(id self, SEL _cmd, id e) { if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] context %p setActivatingEntity: %@", self, DMCtxTraceName(e)]); o_CTSetAct(self, _cmd, e); }
static void h_CTSetRole(id self, SEL _cmd, id e, long long r) { if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] context %p setEntity: %@ forLayoutRole: %lld", self, DMCtxTraceName(e), r]); o_CTSetRole(self, _cmd, e, r); }
static void h_CTFront(id self, SEL _cmd, id e) { if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] context %p _setRequestedFrontmostEntity: %@", self, DMCtxTraceName(e)]); o_CTFront(self, _cmd, e); }
static void h_CTSetAppCtx(id self, SEL _cmd, id c) { if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] request %p (%@) setApplicationContext: %p", self, NSStringFromClass([self class]), c]); o_CTSetAppCtx(self, _cmd, c); }
static void h_CTModify(id self, SEL _cmd, id block) {
    if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] request %p (%@) modifyApplicationContext: begins", self, NSStringFromClass([self class])]);
    o_CTModify(self, _cmd, block);
    if (DMCtxTraceOn()) DMLog([NSString stringWithFormat:@"[ctxtrace] request %p modifyApplicationContext: done", self]);
}
static void h_CTActivateWE(id self, SEL _cmd, id entity, id icon, id location, id validator) {   // (-[SBUIController _activateWorkspaceEntity:fromIcon:location:validator:])
    if (DMCtxTraceOn()) {
        SEL d = NSSelectorFromString(@"deviceApplicationSceneEntity");
        id dev = [entity respondsToSelector:d] ? ((id (*)(id, SEL))objc_msgSend)(entity, d) : nil;
        DMLog([NSString stringWithFormat:@"[ctxtrace] SBUIController activates entity %@ (its device scene entity %@), icon %@, location %@, validator %@", DMCtxTraceName(entity), DMCtxTraceName(dev), icon ? NSStringFromClass([icon class]) : @"nil", location ?: @"nil", validator ? @"yes" : @"no"]);
    }
    o_CTActivateWE(self, _cmd, entity, icon, location, validator);
}
static void DMCtxTraceFor(double s) {
    static BOOL hooked = NO;
    if (!hooked) {
        hooked = YES;
        Class c = objc_getClass("SBWorkspaceApplicationSceneTransitionContext"), r = objc_getClass("SBWorkspaceTransitionRequest");
        struct { Class k; const char *sel; IMP h; IMP *o; const char *enc; } t[] = {
            { c, "setActivatingEntity:", (IMP)h_CTSetAct, (IMP *)&o_CTSetAct, "v24@0:8@16" },
            { c, "setEntity:forLayoutRole:", (IMP)h_CTSetRole, (IMP *)&o_CTSetRole, "v32@0:8@16q24" },
            { c, "_setRequestedFrontmostEntity:", (IMP)h_CTFront, (IMP *)&o_CTFront, "v24@0:8@16" },
            { r, "setApplicationContext:", (IMP)h_CTSetAppCtx, (IMP *)&o_CTSetAppCtx, "v24@0:8@16" },
            { r, "modifyApplicationContext:", (IMP)h_CTModify, (IMP *)&o_CTModify, "v24@0:8@?16" },
            { objc_getClass("SBUIController"), "_activateWorkspaceEntity:fromIcon:location:validator:", (IMP)h_CTActivateWE, (IMP *)&o_CTActivateWE, "v48@0:8@16@24@32@?40" },
        };
        for (size_t i = 0; i < sizeof t / sizeof t[0]; i++) {
            Method m = t[i].k ? class_getInstanceMethod(t[i].k, sel_registerName(t[i].sel)) : NULL;
            const char *enc = m ? method_getTypeEncoding(m) : NULL;
            if (!enc || strcmp(enc, t[i].enc)) { DMLog([NSString stringWithFormat:@"[ctxtrace] %s: %s -- not traced", t[i].sel, enc ?: "missing"]); continue; }
            MSHookMessageEx(t[i].k, sel_registerName(t[i].sel), t[i].h, t[i].o);
        }
    }
    gCtxTraceUntil = CACurrentMediaTime() + MAX(1.0, MIN(s, 120.0));
    DMLog([NSString stringWithFormat:@"[ctxtrace] on for %.0f s", MAX(1.0, MIN(s, 120.0))]);
}
#if DEBUG
// hsread: the Home Screen against the Dock (Settings > Dock > Position, 1.8.2): the Dock's platter on the screen, the root folder's view, scroll view and page
// dots, every page's icon list (frame and insets, its grid) and each icon view, folder and widget where it lies on the screen when its page shows, with how many
// reach under the Dock; page 1's desktop files too. Read-only.
static NSString *DMHSRectText(CGRect r) { return CGRectIsNull(r) ? @"-" : [NSString stringWithFormat:@"%.1f,%.1f %.1fx%.1f", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
// (a struct as its type encoding lays it out: every number in order, the nesting kept, from a buffer that method filled)
static const char *DMHSStructText(const char *enc, const uint8_t *buf, size_t *off, NSMutableString *out) {
    while (*enc && *enc != '}') {
        char c = *enc;
        if (c == '{') {
            const char *eq = strchr(enc, '='); if (!eq) return enc + strlen(enc);
            [out appendString:@"{"]; enc = DMHSStructText(eq + 1, buf, off, out); [out appendString:@"}"]; if (*enc == '}') enc++;
            continue;
        }
        size_t sz = 0, al = 0;
        switch (c) { case 'd': sz = al = 8; break; case 'f': sz = al = 4; break; case 'q': case 'Q': sz = al = 8; break; case 'i': case 'I': sz = al = 4; break; case 's': case 'S': sz = al = 2; break; case 'c': case 'C': case 'B': sz = al = 1; break; default: break; }
        if (!sz) { enc++; continue; }
        *off = (*off + al - 1) / al * al;
        if (c == 'd') [out appendFormat:@"%.1f ", *(const double *)(buf + *off)];
        else if (c == 'f') [out appendFormat:@"%.1f ", *(const float *)(buf + *off)];
        else if (c == 'q') [out appendFormat:@"%lld ", *(const long long *)(buf + *off)];
        else if (c == 'Q') { unsigned long long v = *(const unsigned long long *)(buf + *off); if (v > 1000000) [out appendString:@"big "]; else [out appendFormat:@"%llu ", v]; }
        else if (c == 'i' || c == 'I') [out appendFormat:@"%d ", *(const int *)(buf + *off)];
        else if (c == 's' || c == 'S') [out appendFormat:@"%u ", (unsigned)*(const unsigned short *)(buf + *off)];
        else [out appendFormat:@"%u ", (unsigned)*(const unsigned char *)(buf + *off)];
        *off += sz; enc++;
    }
    return enc;
}
// (a method that fills a struct through its pointer argument -- v24@0:8^{...}16, or with one more integer argument --: its numbers, read-only)
static NSString *DMHSFilled(id obj, NSString *selName, BOOL extraArg, unsigned long long arg) {
    SEL sel = NSSelectorFromString(selName);
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    const char *ps = enc ? strstr(enc, "^{") : NULL;
    if (!ps || enc[0] != 'v' || method_getNumberOfArguments(m) != (extraArg ? 4u : 3u)) return @"-";
    if (extraArg) { char t[8] = {0}; method_getArgumentType(m, 3, t, sizeof t); if (t[0] != 'Q' && t[0] != 'q') return @"-"; }
    NSUInteger size = 0, align = 0;
    const char *se = ps + 1; int depth = 0; const char *e = se;
    for (; *e; e++) { if (*e == '{') depth++; else if (*e == '}' && --depth == 0) { e++; break; } }
    NSString *structEnc = [[NSString alloc] initWithBytes:se length:(NSUInteger)(e - se) encoding:NSASCIIStringEncoding];
    @try { NSGetSizeAndAlignment(structEnc.UTF8String, &size, &align); } @catch (id x) { return @"?"; }
    if (!size || size > 4096) return @"?";
    uint8_t *buf = calloc(1, size + 64);
    if (extraArg) ((void (*)(id, SEL, void *, unsigned long long))objc_msgSend)(obj, sel, buf, arg);
    else ((void (*)(id, SEL, void *))objc_msgSend)(obj, sel, buf);
    NSMutableString *out = [NSMutableString string]; size_t off = 0;
    const char *eq = strchr(structEnc.UTF8String, '=');
    if (eq) DMHSStructText(eq + 1, buf, &off, out);
    free(buf);
    return out;
}
static NSString *DMHSInsetsOf(id obj, NSString *selName, BOOL withOrientation, long long o) {
    SEL sel = NSSelectorFromString(selName);
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    if (!m || strncmp(method_getTypeEncoding(m) ?: "", "{UIEdgeInsets", 13)) return @"-";
    UIEdgeInsets i = withOrientation ? ((UIEdgeInsets (*)(id, SEL, long long))objc_msgSend)(obj, sel, o) : ((UIEdgeInsets (*)(id, SEL))objc_msgSend)(obj, sel);
    return [NSString stringWithFormat:@"%.1f,%.1f,%.1f,%.1f", i.top, i.left, i.bottom, i.right];
}
static void DMHSRead(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    UIViewController *rfc = DMCall(im, @"rootFolderController");
    if (![rfc isKindOfClass:[UIViewController class]] || !rfc.isViewLoaded) { DMLog(@"[hsread] no root folder controller"); return; }
    UIScreen *screen = [UIScreen mainScreen]; id<UICoordinateSpace> scs = screen.coordinateSpace; CGSize S = screen.bounds.size;
    CGRect platter = CGRectNull;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || (w.screen && w.screen != screen)) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"]) { if (!v.hidden) platter = [v convertRect:v.bounds toCoordinateSpace:scs]; continue; } [todo addObjectsFromArray:v.subviews]; }
    }
    id dc = DMFloatingDockController();
    BOOL presented = [dc respondsToSelector:NSSelectorFromString(@"isFloatingDockPresented")] && ((BOOL (*)(id, SEL))objc_msgSend)(dc, NSSelectorFromString(@"isFloatingDockPresented"));
    int side = DMDockSideNow(S);
    double (*atBottom)(void) = (double (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockHeightAtBottom");
    // (the band the Dock takes at its side, the gap kept: what nothing of the Home Screen may reach into)
    CGRect band = CGRectNull;
    if (side && !CGRectIsNull(platter)) band = side == MSBDDockLeft ? CGRectMake(0, 0, CGRectGetMaxX(platter) + kMSBDDockSideGap, S.height) : CGRectMake(CGRectGetMinX(platter) - kMSBDDockSideGap, 0, S.width - CGRectGetMinX(platter) + kMSBDDockSideGap, S.height);
    UIView *rfv = DMCall(rfc, @"rootFolderView") ?: DMCall(rfc, @"folderView");
    NSMutableString *o = [NSMutableString stringWithFormat:@"[hsread] screen %.0fx%.0f orientation %ld side %d dock platter %@ presented %d strip %.1f at-bottom height %.1f; Apple's floatingDockHeight %.1f; root view %@ %@", S.width, S.height, (long)DMRealInterfaceOrientation(), side,
        DMHSRectText(platter), presented, side ? DMDockSideStripNow(S, side) : 0.0, atBottom ? atBottom() : -2.0, DMSpringBoardDockHeight(), NSStringFromClass([rfv class]), rfv ? DMHSRectText([rfv convertRect:rfv.bounds toCoordinateSpace:scs]) : @"-"];
    SEL ext = NSSelectorFromString(@"externalDockHeightForRootFolderController:"), mext = NSSelectorFromString(@"maxExternalDockHeightForRootFolderController:");
    if ([im respondsToSelector:ext]) [o appendFormat:@"; asked: external Dock height %.1f, max %.1f", ((double (*)(id, SEL, id))objc_msgSend)(im, ext, rfc), [im respondsToSelector:mext] ? ((double (*)(id, SEL, id))objc_msgSend)(im, mext, rfc) : -1.0];
    for (NSString *k in @[@"dockHeight", @"dockOffscreenFraction", @"isDockExternal", @"dockEdge"]) {
        Method m = rfv ? class_getInstanceMethod([rfv class], NSSelectorFromString(k)) : NULL;
        const char *enc = m ? method_getTypeEncoding(m) : NULL;
        if (enc && enc[0] == 'd') [o appendFormat:@"; %@ %.1f", k, ((double (*)(id, SEL))objc_msgSend)(rfv, NSSelectorFromString(k))];
        else if (enc && (enc[0] == 'B' || enc[0] == 'q' || enc[0] == 'Q')) [o appendFormat:@"; %@ %lld", k, (long long)((long long (*)(id, SEL))objc_msgSend)(rfv, NSSelectorFromString(k))];
    }
    if (rfv) for (NSNumber *edge in @[@4, @2, @8]) [o appendFormat:@"\n[hsread] Apple's root metrics, Dock edge %@: %@", edge, DMHSFilled(rfv, @"getMetrics:dockEdge:", YES, edge.unsignedLongLongValue)];
    if (rfv) [o appendFormat:@"\n[hsread] Apple's root metrics now: %@", DMHSFilled(rfv, @"getMetrics:", NO, 0)];
    UIScrollView *scroll = nil;
    NSMutableArray<UIView *> *todo = rfv ? [NSMutableArray arrayWithArray:rfv.subviews] : [NSMutableArray array];
    NSMutableString *kids = [NSMutableString string];
    for (UIView *k in rfv.subviews) [kids appendFormat:@" %@%@ %@;", NSStringFromClass([k class]), k.hidden || k.alpha < 0.01 ? @"(hidden)" : @"", DMHSRectText([k convertRect:k.bounds toCoordinateSpace:scs])];
    for (NSUInteger i = 0; i < todo.count && i < 400 && !scroll; i++) { UIView *v = todo[i]; if ([v isKindOfClass:objc_getClass("SBIconScrollView")]) scroll = (UIScrollView *)v; else [todo addObjectsFromArray:v.subviews]; }
    [o appendFormat:@"\n[hsread] root view's children:%@", kids];
    NSMutableString *dots = [NSMutableString string];
    [todo removeAllObjects]; if (rfv) [todo addObject:rfv];
    for (NSUInteger i = 0; i < todo.count && i < 600; i++) {
        UIView *v = todo[i]; NSString *cn = NSStringFromClass([v class]);
        if ([cn containsString:@"PageControl"] || [cn containsString:@"ScrollAccessory"]) { CGRect r = [v convertRect:v.bounds toCoordinateSpace:scs]; [dots appendFormat:@" %@%@ %@%@;", cn, v.hidden || v.alpha < 0.01 ? @"(hidden)" : @"", DMHSRectText(r), !CGRectIsNull(band) && CGRectIntersectsRect(r, band) && !v.hidden ? @" UNDER THE DOCK" : @""]; continue; }
        if (![v isKindOfClass:[UIScrollView class]]) [todo addObjectsFromArray:v.subviews];
    }
    [o appendFormat:@"\n[hsread] page dots:%@", dots.length ? dots : @" none found"];
    if (!scroll) { [o appendString:@"\n[hsread] no icon scroll view"]; DMLog(o); return; }
    CGFloat pw = scroll.bounds.size.width;
    [o appendFormat:@"\n[hsread] scroll %@ on screen %@ offset %.1f,%.1f content %.0fx%.0f inset %@", NSStringFromClass([scroll class]), DMHSRectText([scroll convertRect:scroll.bounds toCoordinateSpace:scs]), scroll.contentOffset.x, scroll.contentOffset.y, scroll.contentSize.width, scroll.contentSize.height, NSStringFromUIEdgeInsets(scroll.contentInset)];
    Class lc = objc_getClass("SBIconListView"), ic = objc_getClass("SBIconView");
    NSMutableArray<UIView *> *lists = [NSMutableArray array];
    for (UIView *l in scroll.subviews) if (lc && [l isKindOfClass:lc]) [lists addObject:l];
    [lists sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.x < b.frame.origin.x ? NSOrderedAscending : a.frame.origin.x > b.frame.origin.x ? NSOrderedDescending : NSOrderedSame; }];
    NSUInteger totalIcons = 0, totalUnder = 0, totalModel = 0, totalModelUnder = 0;
    for (UIView *l in lists) {
        long page = pw > 0 ? lround(l.frame.origin.x / pw) : 0;
        CGFloat dx = scroll.bounds.origin.x - page * pw;   // (where it lies when its page shows)
        CGRect lr = CGRectOffset([scroll convertRect:l.frame toCoordinateSpace:scs], dx, 0);
        NSString *ins = @"-";
        Method mi = class_getInstanceMethod([l class], NSSelectorFromString(@"layoutInsets"));
        if (mi && !strncmp(method_getTypeEncoding(mi) ?: "", "{UIEdgeInsets", 13)) ins = NSStringFromUIEdgeInsets(((UIEdgeInsets (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"layoutInsets")));
        NSString *grid = @"";
        for (NSString *k in @[@"iconColumnsForCurrentOrientation", @"iconRowsForCurrentOrientation"]) {
            Method m = class_getInstanceMethod([l class], NSSelectorFromString(k));
            if (m && strchr("QqIi", (method_getTypeEncoding(m) ?: "?")[0])) grid = [grid stringByAppendingFormat:@"%@%llu", grid.length ? @"x" : @"", (unsigned long long)((unsigned long long (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(k))];
        }
        NSMutableString *icons = [NSMutableString string];
        NSUInteger n = 0, under = 0; CGFloat minX = INFINITY, maxX = -INFINITY, minY = INFINITY, maxY = -INFINITY, clear = INFINITY;
        for (UIView *v in l.subviews) {
            if (!ic || ![v isKindOfClass:ic] || v.hidden || v.alpha < 0.01 || v.bounds.size.width < 5.0) continue;
            CGRect r = CGRectOffset([v convertRect:v.bounds toCoordinateSpace:scs], dx, 0);
            CGRect img = r;
            Method fm = class_getInstanceMethod([v class], NSSelectorFromString(@"iconImageFrame"));
            if (fm && !strncmp(method_getTypeEncoding(fm) ?: "", "{CGRect", 7)) img = CGRectOffset([v convertRect:((CGRect (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"iconImageFrame")) toCoordinateSpace:scs], dx, 0);
            id icon = DMCall(v, @"icon");
            NSString *kind = [icon isKindOfClass:objc_getClass("SBFolderIcon")] ? @"F" : [NSStringFromClass([icon class]) containsString:@"Widget"] ? @"W" : [icon isKindOfClass:objc_getClass("SBApplicationIcon")] ? @"a" : @"?";
            BOOL hit = !CGRectIsNull(band) && CGRectIntersectsRect(r, band);
            n++; if (hit) under++;
            minX = MIN(minX, CGRectGetMinX(img)); maxX = MAX(maxX, CGRectGetMaxX(img)); minY = MIN(minY, CGRectGetMinY(img)); maxY = MAX(maxY, CGRectGetMaxY(img));
            if (side == MSBDDockLeft && !CGRectIsNull(band)) clear = MIN(clear, CGRectGetMinX(r) - CGRectGetMaxX(band));
            if (side == MSBDDockRight && !CGRectIsNull(band)) clear = MIN(clear, CGRectGetMinX(band) - CGRectGetMaxX(r));
            [icons appendFormat:@" %@%@ %.1f,%.1f,%.1fx%.1f", kind, hit ? @"!" : @"", img.origin.x, img.origin.y, img.size.width, img.size.height];
        }
        totalIcons += n; totalUnder += under;
        [o appendFormat:@"\n[hsread] page %ld: %@ on screen %@ insets %@ grid %@ icons %lu, under the Dock %lu%@; images x %.1f..%.1f y %.1f..%.1f", page + 1, NSStringFromClass([l class]), DMHSRectText(lr), ins, grid.length ? grid : @"?", (unsigned long)n, (unsigned long)under,
            isfinite(clear) ? [NSString stringWithFormat:@" (nearest view %.1f from the Dock's band)", clear] : @"", minX, maxX, minY, maxY];
        [o appendFormat:@"\n[hsread]   p%ld:%@", page + 1, icons];
        {   // (the list's insets as SpringBoard asks them, and every icon of its model where the list puts it -- shown or not)
            long long lo = [l respondsToSelector:NSSelectorFromString(@"layoutOrientation")] ? ((long long (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"layoutOrientation")) : 0;
            long long mode = [l respondsToSelector:NSSelectorFromString(@"layoutInsetsMode")] ? ((long long (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"layoutInsetsMode")) : -1;
            [o appendFormat:@"\n[hsread]   p%ld list: orientation %lld, layoutInsetsForOrientation %@, additional %@, mode %lld, layout %@; metrics parameters: %@", page + 1, lo, DMHSInsetsOf(l, @"layoutInsetsForOrientation:", YES, lo), DMHSInsetsOf(l, @"additionalLayoutInsets", NO, 0), mode,
                NSStringFromClass([DMCall(l, @"layout") class]), DMHSFilled(l, @"getLayoutMetricsParameters:", NO, 0)];
            NSArray *micons = DMCall(DMCall(l, @"model"), @"icons");
            SEL rfi = NSSelectorFromString(@"rectForIcon:");
            Method rm = class_getInstanceMethod([l class], rfi);
            if ([micons isKindOfClass:[NSArray class]] && rm && !strncmp(method_getTypeEncoding(rm) ?: "", "{CGRect", 7)) {
                NSMutableString *ms = [NSMutableString string]; NSUInteger mu = 0;
                for (id icon in micons) {
                    CGRect r = ((CGRect (*)(id, SEL, id))objc_msgSend)(l, rfi, icon);
                    CGRect sr = CGRectOffset([l convertRect:r toCoordinateSpace:scs], dx, 0);
                    BOOL hit = !CGRectIsNull(band) && CGRectIntersectsRect(sr, band); if (hit) mu++;
                    NSString *kind = [icon isKindOfClass:objc_getClass("SBFolderIcon")] ? @"F" : [NSStringFromClass([icon class]) containsString:@"Widget"] ? @"W" : [icon isKindOfClass:objc_getClass("SBApplicationIcon")] ? @"a" : @"?";
                    [ms appendFormat:@" %@%@ %.1f,%.1f,%.1fx%.1f", kind, hit ? @"!" : @"", sr.origin.x, sr.origin.y, sr.size.width, sr.size.height];
                }
                totalModel += micons.count; totalModelUnder += mu;
                [o appendFormat:@"\n[hsread]   p%ld model %lu icons, under the Dock %lu:%@", page + 1, (unsigned long)micons.count, (unsigned long)mu, ms];
            }
        }
        Class dk = objc_getClass("DMDesktop"), dik = objc_getClass("DMDesktopItemView");
        for (UIView *d in l.subviews) {
            if (!dk || ![d isKindOfClass:dk]) continue;
            NSUInteger dn = 0, du = 0; NSMutableString *fs = [NSMutableString string];
            for (UIView *it in d.subviews) {
                if (!dik || ![it isKindOfClass:dik] || it.hidden) continue;
                CGRect r = CGRectOffset([it convertRect:it.bounds toCoordinateSpace:scs], dx, 0);
                BOOL hit = !CGRectIsNull(band) && CGRectIntersectsRect(r, band);
                dn++; if (hit) du++;
                [fs appendFormat:@" %@%.1f,%.1f", hit ? @"!" : @"", CGRectGetMidX(r), CGRectGetMidY(r)];
            }
            [o appendFormat:@"\n[hsread]   desktop on page %ld: %@ files %lu, under the Dock %lu; centres:%@", page + 1, DMHSRectText(CGRectOffset([d convertRect:d.bounds toCoordinateSpace:scs], dx, 0)), (unsigned long)dn, (unsigned long)du, fs];
        }
    }
    [o appendFormat:@"\n[hsread] total: %lu icon views on %lu pages, %lu under the Dock; model: %lu icons, %lu under the Dock", (unsigned long)totalIcons, (unsigned long)lists.count, (unsigned long)totalUnder, (unsigned long)totalModel, (unsigned long)totalModelUnder];
    DMLog(o);
}
// hshit: the page that shows, by code (no touches sent): a touch at each icon's middle -- what the window's hit test reaches -- and a drop there -- the grid place
// the list's own -coordinateAtPoint: gives and the icon it holds -- each against that icon (a drag in Edit Home Screen ends by those two). Read-only.
static void DMHSHit(void) {
    UIView *rfv = DMCall(DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"rootFolderController"), @"rootFolderView");
    UIScreen *screen = [UIScreen mainScreen]; id<UICoordinateSpace> scs = screen.coordinateSpace;
    UIScrollView *scroll = nil;
    NSMutableArray<UIView *> *todo = rfv ? [NSMutableArray arrayWithObject:rfv] : [NSMutableArray array];
    for (NSUInteger i = 0; i < todo.count && i < 400 && !scroll; i++) { UIView *v = todo[i]; if ([v isKindOfClass:objc_getClass("SBIconScrollView")]) scroll = (UIScrollView *)v; else [todo addObjectsFromArray:v.subviews]; }
    if (!scroll || !rfv.window) { DMLog(@"[hshit] no Home Screen"); return; }
    Class lc = objc_getClass("SBIconListView"), ic = objc_getClass("SBIconView");
    SEL cap = NSSelectorFromString(@"coordinateAtPoint:"), iac = NSSelectorFromString(@"iconAtCoordinate:metrics:"), lm = NSSelectorFromString(@"layoutMetrics");
    typedef struct { long long a, b; } DMHSCoord;
    NSUInteger n = 0, touchOK = 0, dropOK = 0, dropAsked = 0; NSMutableString *bad = [NSMutableString string];
    for (UIView *l in scroll.subviews) {
        if (!lc || ![l isKindOfClass:lc] || l.hidden || !CGRectIntersectsRect(l.frame, scroll.bounds)) continue;
        Method mc = class_getInstanceMethod(object_getClass(l), cap), mi = class_getInstanceMethod(object_getClass(l), iac);
        BOOL canDrop = mc && mi && !strcmp(method_getTypeEncoding(mc) ?: "", "{SBIconCoordinate=qq}32@0:8{CGPoint=dd}16") && !strcmp(method_getTypeEncoding(mi) ?: "", "@40@0:8{SBIconCoordinate=qq}16@32") && [l respondsToSelector:lm];
        id metrics = canDrop ? DMCall(l, @"layoutMetrics") : nil;
        for (UIView *v in l.subviews) {
            if (!ic || ![v isKindOfClass:ic] || v.hidden || v.alpha < 0.01) continue;
            CGRect r = [v convertRect:v.bounds toCoordinateSpace:scs];
            CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
            if (!CGRectContainsPoint(screen.bounds, c)) continue;
            n++;
            UIView *hit = [rfv.window hitTest:[rfv.window convertPoint:c fromCoordinateSpace:scs] withEvent:nil];
            BOOL t = hit && [hit isDescendantOfView:v]; if (t) touchOK++;
            BOOL d = NO;
            if (metrics) {
                dropAsked++;
                DMHSCoord co = ((DMHSCoord (*)(id, SEL, CGPoint))objc_msgSend)(l, cap, [l convertPoint:c fromCoordinateSpace:scs]);
                id at = ((id (*)(id, SEL, DMHSCoord, id))objc_msgSend)(l, iac, co, metrics);
                d = at && at == DMCall(v, @"icon"); if (d) dropOK++;
            }
            if (!t || (metrics && !d)) [bad appendFormat:@" icon at %.0f,%.0f: touch %@, drop %@;", c.x, c.y, t ? @"ok" : NSStringFromClass([hit class]), metrics ? (d ? @"ok" : @"ANOTHER PLACE") : @"-"];
        }
    }
    DMLog([NSString stringWithFormat:@"[hshit] %lu icons on the page that shows: a touch at the middle reaches the icon for %lu, a drop there lands on its own place for %lu of %lu%@", (unsigned long)n, (unsigned long)touchOK, (unsigned long)dropOK, (unsigned long)dropAsked, bad]);
}
#endif
// ---- debug (264b): dockslide -- the Dock's frame on screen, frame by frame, while a window opens or closes ----
// dockslidehooks: every BOOL / double / integer getter (no arguments) whose name has "Dock" in it, of SpringBoard's switcher modifiers, the
// switcher and the floating Dock's classes, logs a change of its answer (per object) while a trace runs; installed once, nothing else changes
// (the original answer is returned as it was). dockslide_<seconds>: a display link at the screen's top rate samples the iPad's Dock platter as
// drawn (presentation layers: frame in screen points + its effective opacity), the Dock window's hidden / alpha, the controller's
// presented flag and its active behavior assertion; every change of the controller's assertions (level, progress, gesture, reason) is an
// event. Written at the end: /tmp/dockslide.tsv (samples), /tmp/dockslide-events.txt (events). Read only: nothing is created in SpringBoard.
typedef struct { double t, wall; float x, y, w, h, op, walpha; uint8_t whidden, presented, found; int16_t active; int8_t aio, ifo0, ifo1, udev; } DMSlideSample;
static DMSlideSample *gSlideBuf; static int gSlideN = 0, gSlideCap = 0;
static CFTimeInterval gSlideUntil = 0;
static NSMutableArray<NSString *> *gSlideEvents;
static CADisplayLink *gSlideLink;
static NSMutableArray *gSlideSeenAsserts;   // (the assertions seen, by first sight: their index is the sample's "active" column)
static NSString *gSlideLastAsserts;
static double DMSlideWallMs(void) { struct timeval tv; gettimeofday(&tv, NULL); return (double)tv.tv_sec * 1000.0 + tv.tv_usec / 1000.0; }
static void DMSlideEvent(NSString *what) {
    if (CACurrentMediaTime() > gSlideUntil || !gSlideEvents || gSlideEvents.count > 8000) return;
    [gSlideEvents addObject:[NSString stringWithFormat:@"%.4f\t%.1f\t%@", CACurrentMediaTime(), DMSlideWallMs(), what]];
}
static BOOL DMSlideShape(id o, const char *sel, const char *enc) {
    Method m = o ? class_getInstanceMethod(object_getClass(o), sel_registerName(sel)) : NULL;
    return m && method_getTypeEncoding(m) && !strcmp(method_getTypeEncoding(m), enc);
}
static NSString *DMSlideAssertText(id a) {
    if (!a) return @"-";
    unsigned long long lv = DMSlideShape(a, "level", "Q16@0:8") ? ((unsigned long long (*)(id, SEL))objc_msgSend)(a, sel_registerName("level")) : 999;
    double pr = DMSlideShape(a, "progress", "d16@0:8") ? ((double (*)(id, SEL))objc_msgSend)(a, sel_registerName("progress")) : -1;
    BOOL gp = DMSlideShape(a, "gesturePossible", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(a, sel_registerName("gesturePossible"));
    id rs = DMSlideShape(a, "reason", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(a, sel_registerName("reason")) : nil;
    NSUInteger idx = [gSlideSeenAsserts indexOfObjectIdenticalTo:a];
    if (idx == NSNotFound) { [gSlideSeenAsserts addObject:a]; idx = gSlideSeenAsserts.count - 1; }
    return [NSString stringWithFormat:@"#%lu level %llu progress %.2f gesture %d reason \"%@\"", (unsigned long)idx, lv, pr, gp, rs ?: @"-"];
}
// The controller's assertions by level (its _floatingDockBehaviorAssertionsByLevel C array of pointer arrays, read only in that exact shape).
static NSString *DMSlideAssertList(id ctrl) {
    Ivar iv = ctrl ? class_getInstanceVariable(object_getClass(ctrl), "_floatingDockBehaviorAssertionsByLevel") : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    int levels = 0;
    if (!t || sscanf(t, "[%d@\"NSPointerArray\"]", &levels) != 1 || levels <= 0 || levels > 64) return @"(levels not readable)";
    __unsafe_unretained id *byLevel = (__unsafe_unretained id *)(void *)((char *)(__bridge void *)ctrl + ivar_getOffset(iv));
    NSMutableString *o = [NSMutableString string];
    for (int i = 0; i < levels; i++) {
        id e = byLevel[i];
        if (![e isKindOfClass:[NSPointerArray class]]) continue;
        NSPointerArray *pa = e;
        for (NSUInteger k = 0; k < pa.count; k++) { id a = (__bridge id)[pa pointerAtIndex:k]; if (a) [o appendFormat:@" [%d] %@;", i, DMSlideAssertText(a)]; }
    }
    return o;
}
static UIWindow *DMSlideDockWindow(UIView **platterOut) {
    Class platter = objc_getClass("SBFloatingDockPlatterView");
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || (w.screen && w.screen != [UIScreen mainScreen])) continue;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w];
        while (q.count) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (platter && [v isKindOfClass:platter]) { if (platterOut) *platterOut = v; return w; }
            [q addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
// SpringBoard's orientations as the launch transaction compares them (-[SBToAppsWorkspaceTransaction transactionWillBeginLayoutTransition:], 16.6):
// its active interface orientation, the interface orientation for the device's current orientation (both answers of that getter) and UIDevice's.
static void DMSlideOrients(int8_t *aio, int8_t *ifo0, int8_t *ifo1, int8_t *udev) {
    id app = [UIApplication sharedApplication];
    *aio = DMSlideShape(app, "activeInterfaceOrientation", "q16@0:8") ? (int8_t)((long long (*)(id, SEL))objc_msgSend)(app, sel_registerName("activeInterfaceOrientation")) : -1;
    Method fm = app ? class_getInstanceMethod(object_getClass(app), sel_registerName("interfaceOrientationForCurrentDeviceOrientation:")) : NULL;
    char rt[8] = {0}, at[8] = {0};
    if (fm) { method_getReturnType(fm, rt, sizeof rt); method_getArgumentType(fm, 2, at, sizeof at); }
    BOOL f = fm && method_getNumberOfArguments(fm) == 3 && (rt[0] == 'q' || rt[0] == 'Q') && (at[0] == 'B' || at[0] == 'c' || at[0] == 'q' || at[0] == 'Q');
    *ifo0 = f ? (int8_t)((long long (*)(id, SEL, long long))objc_msgSend)(app, sel_registerName("interfaceOrientationForCurrentDeviceOrientation:"), 0LL) : -1;   // (a whole register: right for a BOOL too)
    *ifo1 = f ? (int8_t)((long long (*)(id, SEL, long long))objc_msgSend)(app, sel_registerName("interfaceOrientationForCurrentDeviceOrientation:"), 1LL) : -1;
    *udev = (int8_t)[UIDevice currentDevice].orientation;
}
// SpringBoard's own rotation state (264b: why it stays in portrait after a respring while the device reports landscape): zero-argument
// B / q getters by name (type-checked) and a few instance variables (an object's class and count, a BOOL or an integer). Read only.
static NSString *DMSlideRotationState(void) {
    id app = [UIApplication sharedApplication];
    NSMutableString *o = [NSMutableString string];
    for (NSString *g in @[@"wantsOrientationEvents", @"isCurrentlyDeferringOrientationUpdates", @"homeScreenSupportsRotation", @"deviceOrientationForDeferredUpdateIfAny",
                          @"_currentNonFlatDeviceOrientation", @"startupInterfaceOrientation", @"_bootOrientation", @"homeScreenRotationStyle", @"_frontMostAppOrientation",
                          @"activeInterfaceOrientationWithoutConsideringTransientOverlays"]) {
        Method m = app ? class_getInstanceMethod(object_getClass(app), NSSelectorFromString(g)) : NULL;
        char rt[8] = {0};
        if (m) method_getReturnType(m, rt, sizeof rt);
        if (!m || method_getNumberOfArguments(m) != 2) { [o appendFormat:@" %@=?", g]; continue; }
        if (rt[0] == 'B' || rt[0] == 'c') [o appendFormat:@" %@=%d", g, ((BOOL (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(g))];
        else if (rt[0] == 'q' || rt[0] == 'Q') [o appendFormat:@" %@=%lld", g, ((long long (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(g))];
        else [o appendFormat:@" %@=(%s)", g, rt];
    }
    for (NSString *n in @[@"_disableActiveOrientationChangeAssertions", @"_deferOrientationUpdatesForKeybagAssertion", @"_activeInterfaceOrientationOverrideStack",
                          @"_hasDeviceOrientationChangePendedDuringStartupTransition", @"_deviceOrientationChangePendedDuringStartupTransition", @"_wantsOrientationEvents",
                          @"_springBoardRequestsAccelerometerEvents", @"_mainTransientOverlayPresentationManagerInterfaceOrientation", @"_activeInterfaceOrientation"]) {
        Ivar v = app ? class_getInstanceVariable(object_getClass(app), n.UTF8String) : NULL;
        const char *t = v ? ivar_getTypeEncoding(v) : NULL;
        if (!t) { [o appendFormat:@" %@=?", n]; continue; }
        uint8_t *base = (uint8_t *)(__bridge void *)app + ivar_getOffset(v);
        if (t[0] == '@') {
            id x = object_getIvar(app, v);
            NSString *cnt = [x respondsToSelector:@selector(count)] ? [NSString stringWithFormat:@" count %lu", (unsigned long)((NSUInteger (*)(id, SEL))objc_msgSend)(x, @selector(count))] : @"";
            [o appendFormat:@" %@=%@%@", n, x ? NSStringFromClass([x class]) : @"nil", cnt];
            if ([x isKindOfClass:[NSHashTable class]] || [x isKindOfClass:[NSArray class]] || [x isKindOfClass:[NSSet class]] || [x isKindOfClass:[NSPointerArray class]]) {
                NSArray *all = [x isKindOfClass:[NSHashTable class]] ? [(NSHashTable *)x allObjects] : [x isKindOfClass:[NSSet class]] ? [(NSSet *)x allObjects] : [x isKindOfClass:[NSPointerArray class]] ? [(NSPointerArray *)x allObjects] : x;
                int k = 0;
                for (id e in all) { if (k++ >= 4) break; [o appendFormat:@" [%@ %@]", NSStringFromClass([e class]), [e respondsToSelector:NSSelectorFromString(@"reason")] ? ((id (*)(id, SEL))objc_msgSend)(e, NSSelectorFromString(@"reason")) : @""]; }
            } else if (x && [x respondsToSelector:NSSelectorFromString(@"reason")]) [o appendFormat:@" (%@)", ((id (*)(id, SEL))objc_msgSend)(x, NSSelectorFromString(@"reason"))];
        } else if (t[0] == 'B' || t[0] == 'c') [o appendFormat:@" %@=%d", n, *(BOOL *)base];
        else if (t[0] == 'q' || t[0] == 'Q') [o appendFormat:@" %@=%lld", n, *(long long *)base];
        else [o appendFormat:@" %@=(%s)", n, t];
    }
    return o;
}
static void DMSlideFinish(void) {
    [gSlideLink invalidate]; gSlideLink = nil;
    NSMutableString *o = [NSMutableString stringWithFormat:@"# dockslide: %d samples, scale %.1f, screen %@\nt\twall_ms\tfound\tx\ty\tw\th\topacity\twin_hidden\twin_alpha\tpresented\tactive\taio\tifo0\tifo1\tudev\n",
                          gSlideN, [UIScreen mainScreen].scale, NSStringFromCGSize([UIScreen mainScreen].bounds.size)];
    for (int i = 0; i < gSlideN; i++) {
        DMSlideSample *s = &gSlideBuf[i];
        [o appendFormat:@"%.4f\t%.1f\t%d\t%.2f\t%.2f\t%.2f\t%.2f\t%.3f\t%d\t%.3f\t%d\t%d\t%d\t%d\t%d\t%d\n", s->t, s->wall, s->found, s->x, s->y, s->w, s->h, s->op, s->whidden, s->walpha, s->presented, s->active, s->aio, s->ifo0, s->ifo1, s->udev];
    }
    [o writeToFile:@"/tmp/dockslide.tsv" atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [[gSlideEvents componentsJoinedByString:@"\n"] writeToFile:@"/tmp/dockslide-events.txt" atomically:YES encoding:NSUTF8StringEncoding error:nil];
    DMLog([NSString stringWithFormat:@"[dockslide] done: %d samples, %lu events -> /tmp/dockslide.tsv, /tmp/dockslide-events.txt", gSlideN, (unsigned long)gSlideEvents.count]);
}
@interface DMSlideTicker : NSObject
- (void)tick:(CADisplayLink *)link;
@end
@implementation DMSlideTicker
- (void)tick:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > gSlideUntil || gSlideN >= gSlideCap) { DMSlideFinish(); return; }
    DMSlideSample s; memset(&s, 0, sizeof(s));
    s.t = now; s.wall = DMSlideWallMs();
    UIView *platter = nil;
    UIWindow *w = DMSlideDockWindow(&platter);
    if (w && platter) {
        CALayer *pl = platter.layer.presentationLayer ?: platter.layer, *wl = w.layer.presentationLayer ?: w.layer;
        CGRect r = [pl convertRect:pl.bounds toLayer:wl];
        r = [w convertRect:r toCoordinateSpace:(w.screen ?: [UIScreen mainScreen]).coordinateSpace];
        float op = 1.0f;
        for (CALayer *l = pl; l; l = l.superlayer) { op *= l.opacity; if (l == wl) break; }
        s.found = 1; s.x = r.origin.x; s.y = r.origin.y; s.w = r.size.width; s.h = r.size.height; s.op = op;
        s.whidden = w.hidden; s.walpha = w.alpha;
    }
    id ctrl = DMFloatingDockController();
    s.presented = DMSlideShape(ctrl, "isFloatingDockPresented", "B16@0:8") && ((BOOL (*)(id, SEL))objc_msgSend)(ctrl, sel_registerName("isFloatingDockPresented"));
    id active = DMSlideShape(ctrl, "activeAssertion", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(ctrl, sel_registerName("activeAssertion")) : nil;
    NSString *list = DMSlideAssertList(ctrl);
    NSString *act = DMSlideAssertText(active);
    s.active = active ? (int16_t)[gSlideSeenAsserts indexOfObjectIdenticalTo:active] : -1;
    NSString *both = [NSString stringWithFormat:@"active %@ | all:%@", act, list];
    if (![both isEqualToString:gSlideLastAsserts]) { gSlideLastAsserts = both; DMSlideEvent([@"[asserts] " stringByAppendingString:both]); }
    DMSlideOrients(&s.aio, &s.ifo0, &s.ifo1, &s.udev);
    gSlideBuf[gSlideN++] = s;
}
@end
static DMSlideTicker *gSlideTicker;
static void DMSlideStart(double seconds) {
    if (seconds <= 0 || seconds > 30) seconds = 8;
    if (gSlideLink) { [gSlideLink invalidate]; gSlideLink = nil; }
    gSlideCap = (int)(seconds * 130) + 16;
    free(gSlideBuf); gSlideBuf = calloc((size_t)gSlideCap, sizeof(DMSlideSample)); gSlideN = 0;
    gSlideEvents = [NSMutableArray array]; gSlideSeenAsserts = [NSMutableArray array]; gSlideLastAsserts = nil;
    gSlideUntil = CACurrentMediaTime() + seconds;
    if (!gSlideTicker) gSlideTicker = [DMSlideTicker new];
    gSlideLink = [CADisplayLink displayLinkWithTarget:gSlideTicker selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gSlideLink.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    else gSlideLink.preferredFramesPerSecond = 120;
    [gSlideLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog([NSString stringWithFormat:@"[dockslide] tracing the Dock for %.1f s (max fps %ld)", seconds, (long)[UIScreen mainScreen].maximumFramesPerSecond]);
}
// The getters' hooks: one block per hooked method holds that method's original; a change of the answer (per object) is an event during a trace.
static NSMutableDictionary<NSString *, NSNumber *> *gSlideLastAnswer;
static void DMSlideAnswer(id me, const char *cls, SEL sel, double v) {
    if (CACurrentMediaTime() > gSlideUntil) return;
    if (!gSlideLastAnswer) gSlideLastAnswer = [NSMutableDictionary dictionary];
    NSString *key = [NSString stringWithFormat:@"%p %s", me, sel_getName(sel)];
    NSNumber *was = gSlideLastAnswer[key];
    if (was && was.doubleValue == v) return;
    gSlideLastAnswer[key] = @(v);
    DMSlideEvent([NSString stringWithFormat:@"[answer] %@ %p (%s) -%s = %g%@", NSStringFromClass(object_getClass(me)), me, cls, sel_getName(sel), v, was ? @"" : @" (first)"]);
}
static void (*o_DMSlideTWBLT)(id, SEL, id);
static void DMSlideTWBLT(id self, SEL _cmd, id t) {
    int8_t aio, ifo0, ifo1, udev; DMSlideOrients(&aio, &ifo0, &ifo1, &udev);
    id ctx = DMSlideShape(t, "transitionContext", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(t, sel_registerName("transitionContext")) : nil;
    id to = DMSlideShape(ctx, "layoutState", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(ctx, sel_registerName("layoutState")) : nil;
    id from = DMSlideShape(ctx, "previousLayoutState", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(ctx, sel_registerName("previousLayoutState")) : nil;
    long long te = DMSlideShape(to, "unlockedEnvironmentMode", "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(to, sel_registerName("unlockedEnvironmentMode")) : -1;
    long long fe = DMSlideShape(from, "unlockedEnvironmentMode", "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(from, sel_registerName("unlockedEnvironmentMode")) : -1;
    long long to_o = DMSlideShape(to, "interfaceOrientation", "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(to, sel_registerName("interfaceOrientation")) : -1;
    long long fr_o = DMSlideShape(from, "interfaceOrientation", "q16@0:8") ? ((long long (*)(id, SEL))objc_msgSend)(from, sel_registerName("interfaceOrientation")) : -1;
    NSString *line = [NSString stringWithFormat:@"[twblt] %@ %p: env %lld -> %lld, layout orientation %lld -> %lld; SpringBoard active %d, for the device's orientation %d (ignoring style %d), UIDevice %d",
                      NSStringFromClass(object_getClass(self)), self, fe, te, fr_o, to_o, aio, ifo0, ifo1, udev];
    DMLog(line); DMSlideEvent(line);
    o_DMSlideTWBLT(self, _cmd, t);
    id a = DMSlideShape(self, "floatingDockBehaviorAssertion", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(self, sel_registerName("floatingDockBehaviorAssertion")) : nil;
    NSString *after = [NSString stringWithFormat:@"[twblt] %p: its Dock assertion after %@", self, a ? [[a description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"(none)"];
    DMLog(after); DMSlideEvent(after);
}
static void DMSlideInstallHooks(void) {
    static int installed = 0;
    if (!installed) {
        Class tc = objc_getClass("SBToAppsWorkspaceTransaction");
        Method tm = tc ? class_getInstanceMethod(tc, sel_registerName("transactionWillBeginLayoutTransition:")) : NULL;
        if (tm && !strcmp(method_getTypeEncoding(tm), "v24@0:8@16")) MSHookMessageEx(tc, sel_registerName("transactionWillBeginLayoutTransition:"), (IMP)DMSlideTWBLT, (IMP *)&o_DMSlideTWBLT);
        DMLog([NSString stringWithFormat:@"[dockslide] transaction hook %@", o_DMSlideTWBLT ? @"in" : @"NOT in (shape)"]);
    }
    if (installed) { DMLog([NSString stringWithFormat:@"[dockslide] getter hooks already in (%d)", installed]); return; }
    unsigned nc = 0;
    const char **names = objc_copyClassNamesForImage("/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", &nc);
    NSMutableArray *done = [NSMutableArray array];
    for (unsigned i = 0; i < nc && installed < 400; i++) {
        NSString *cn = @(names[i]);
        if (![cn containsString:@"Modifier"] && ![cn containsString:@"Switcher"] && ![cn containsString:@"FloatingDock"] && ![cn containsString:@"Chamois"]) continue;
        Class c = objc_getClass(names[i]);
        unsigned nm = 0; Method *ms = c ? class_copyMethodList(c, &nm) : NULL;
        for (unsigned j = 0; j < nm; j++) {
            SEL sel = method_getName(ms[j]);
            const char *sn = sel_getName(sel), *enc = method_getTypeEncoding(ms[j]);
            if (!enc || strchr(sn, ':') || !strcasestr(sn, "dock")) continue;
            const char *cname = names[i];
            IMP *slot = calloc(1, sizeof(IMP));
            IMP rep = NULL;
            if (!strcmp(enc, "B16@0:8")) rep = imp_implementationWithBlock(^BOOL(id me) { BOOL r = ((BOOL (*)(id, SEL))*slot)(me, sel); DMSlideAnswer(me, cname, sel, r); return r; });
            else if (!strcmp(enc, "d16@0:8")) rep = imp_implementationWithBlock(^double(id me) { double r = ((double (*)(id, SEL))*slot)(me, sel); DMSlideAnswer(me, cname, sel, r); return r; });
            else if (!strcmp(enc, "q16@0:8")) rep = imp_implementationWithBlock(^long long(id me) { long long r = ((long long (*)(id, SEL))*slot)(me, sel); DMSlideAnswer(me, cname, sel, (double)r); return r; });
            else if (!strcmp(enc, "Q16@0:8")) rep = imp_implementationWithBlock(^unsigned long long(id me) { unsigned long long r = ((unsigned long long (*)(id, SEL))*slot)(me, sel); DMSlideAnswer(me, cname, sel, (double)r); return r; });
            if (!rep) { free(slot); continue; }
            MSHookMessageEx(c, sel, rep, slot);
            if (!*slot) { free(slot); continue; }
            installed++;
            [done addObject:[NSString stringWithFormat:@"-[%@ %s] %s", cn, sn, enc]];
        }
        free(ms);
    }
    free(names);
    DMLog([NSString stringWithFormat:@"[dockslide] %d getter hooks in:\n  %@", installed, [done componentsJoinedByString:@"\n  "]]);
}
static void DMRunTrigger(NSString *cmd) {
    if ([cmd hasPrefix:@"seq:"]) {
        for (NSString *part in [[cmd substringFromIndex:4] componentsSeparatedByString:@";"]) {
            NSRange bar = [part rangeOfString:@"|"];
            if (bar.location == NSNotFound) continue;
            double ms = [[part substringToIndex:bar.location] doubleValue];
            NSString *sub = [part substringFromIndex:bar.location + 1];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[trigger] (seq) %@", sub]); DMRunTrigger(sub); });
        }
        return;
    }
    if ([cmd isEqualToString:@"key"]) DMSendShortcut(HID_KEY_F, NO);
#if DEBUG
    else if ([cmd isEqualToString:@"webunload_now"] || [cmd isEqualToString:@"webunload_pressure"]) MSBDWebAppUnloadDebugTrigger([cmd isEqualToString:@"webunload_pressure"]);   // (1.9.0 Web Apps WA4 rows: the unloading's decision now, or a memory warning's round, MSBDWebAppUnload.m)
    else if ([cmd isEqualToString:@"appsizes"] || [cmd hasPrefix:@"appsize_"]) DMAppSizeDebugTrigger(cmd);   // appsizes / appsize_<bundle>: App Window Sizes as SpringBoard holds it (1.8.8, read only)
    else if ([cmd hasPrefix:@"sbhover_"]) {   // sbhover_<x>_<y> | sbhover_off: the pointer resting there, as the main status bar sees it (debug): its own pointer
                                             // interaction asked for the region at that screen point and that region entered, the way UIKit does when a
                                             // pointer hovers (-pointerInteraction:regionForRequest:defaultRegion:, then -pointerInteraction:willEnterRegion:animator:,
                                             // which makes it the bar's -hoveredActionable); _off: the region exited. Then a tap there is what a click is.
        UIView *fg = DMFindForegroundView(DMStatusBarWindow());
        UIView *bar = fg.superview;
        id inter = [bar respondsToSelector:@selector(pointerInteraction)] ? DMCall(bar, @"pointerInteraction") : nil;
        SEL ask = NSSelectorFromString(@"pointerInteraction:regionForRequest:defaultRegion:"), enter = NSSelectorFromString(@"pointerInteraction:willEnterRegion:animator:"),
            leave = NSSelectorFromString(@"pointerInteraction:willExitRegion:animator:"), hovered = NSSelectorFromString(@"hoveredActionable");
        if (!inter || ![bar respondsToSelector:ask] || ![bar respondsToSelector:enter] || ![bar respondsToSelector:leave]) { DMLog([NSString stringWithFormat:@"[sbhover] no pointer regions on %@ (interaction %@)", NSStringFromClass([bar class]), inter]); return; }
        static UIPointerRegion *last;
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if ([q.firstObject isEqualToString:@"off"]) {
            if (last) ((void (*)(id, SEL, id, id, id))objc_msgSend)(bar, leave, inter, last, nil);
            last = nil;
        } else if (q.count >= 2) {
            CGPoint p = [bar convertPoint:CGPointMake([q[0] doubleValue], [q[1] doubleValue]) fromCoordinateSpace:(bar.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
            UIPointerRegionRequest *req = [[UIPointerRegionRequest alloc] init];
            SEL setLoc = NSSelectorFromString(@"setLocation:");
            if ([req respondsToSelector:setLoc]) ((void (*)(id, SEL, CGPoint))objc_msgSend)(req, setLoc, p);
            UIPointerRegion *def = [UIPointerRegion regionWithRect:bar.bounds identifier:nil];
            UIPointerRegion *r = nil;
            @try { r = ((id (*)(id, SEL, id, id, id))objc_msgSend)(bar, ask, inter, req, def); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[sbhover] region request threw %@", e.reason]); }
            if (r) { ((void (*)(id, SEL, id, id, id))objc_msgSend)(bar, enter, inter, r, nil); last = r; }
            DMLog([NSString stringWithFormat:@"[sbhover] %@ in the bar: region %@ id %@", NSStringFromCGPoint(p), r ? NSStringFromCGRect(r.rect) : @"none", r ? (id)r.identifier : @"-"]);
        }
        id h = [bar respondsToSelector:hovered] ? DMCall(bar, @"hoveredActionable") : nil;
        id hid = [h respondsToSelector:@selector(identifier)] ? DMCall(h, @"identifier") : nil;
        DMLog([NSString stringWithFormat:@"[sbhover] the bar's hovered actionable: %@ %@ (hover action %d, action %d)", h ? NSStringFromClass([h class]) : @"none", hid ?: @"",
            [h respondsToSelector:NSSelectorFromString(@"hoverAction")] && DMCall(h, @"hoverAction") != nil, [h respondsToSelector:@selector(action)] && DMCall(h, @"action") != nil]);
    }
    else if ([cmd hasPrefix:@"sbfakebt_"]) {   // sbfakebt_<state>_<percent> | sbfakebt_off (debug, 1.8.7.9 row D0; 15 to 18 since 1.8.8.1.1): iPadOS's own
        DMAPFakeBarItem([cmd substringFromIndex:9]);   // Bluetooth item in each bar of ours, through the bar's overlay data (AirPodsMenu.h)
    }
    else if ([cmd isEqualToString:@"battinfo"] || [cmd hasPrefix:@"battcharge_"]) {   // battinfo: every battery view in every window -- its bar's provider, our mark,
        // iOS's size category, charging state, place on the screen, intrinsic size and layers (outline, pin, fill, bolt); battcharge_<state> / battcharge_back:
        // (test) that charging state on every battery of a bar, so its bolt is drawn as when charging, then each one's own back (debug, 1.7.3 item 14)
        BOOL charge = [cmd hasPrefix:@"battcharge_"];
        NSString *arg = charge ? [cmd substringFromIndex:11] : nil;
        static const void *kBattOwnStateKey = &kBattOwnStateKey;
        Class bv = objc_getClass("_UIBatteryView"), sbv = objc_getClass("_UIStatusBarBatteryView");
        SEL cs = NSSelectorFromString(@"chargingState"), ss = NSSelectorFromString(@"setChargingState:"), is = NSSelectorFromString(@"iconSize");
        __block int n = 0;
        __block void (^walk)(UIView *);
        void (^w)(UIView *) = ^(UIView *v) {
            if ((bv && [v isKindOfClass:bv]) || (sbv && [v isKindOfClass:sbv])) {
                n++;
                id vp = nil;
                for (UIView *u = v.superview; u && !vp; u = u.superview) vp = DMBarSizeObjectOf(u, "visualProvider");
                long state = [v respondsToSelector:cs] ? ((long (*)(id, SEL))objc_msgSend)(v, cs) : -9;
                if (charge && vp && [v respondsToSelector:ss]) {
                    NSNumber *own = objc_getAssociatedObject(v, kBattOwnStateKey);
                    if ([arg isEqualToString:@"back"]) {
                        if (own) ((void (*)(id, SEL, long))objc_msgSend)(v, ss, own.longValue);
                        objc_setAssociatedObject(v, kBattOwnStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    } else {
                        if (!own) objc_setAssociatedObject(v, kBattOwnStateKey, @(state), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                        ((void (*)(id, SEL, long))objc_msgSend)(v, ss, (long)arg.integerValue);
                    }
                    [v setNeedsLayout]; [v layoutIfNeeded];
                    state = ((long (*)(id, SEL))objc_msgSend)(v, cs);
                }
                CGRect onScreen = v.window ? [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace] : CGRectNull;
                NSMutableString *layers = [NSMutableString string];
                for (CALayer *l in v.layer.sublayers) {
                    [layers appendFormat:@" %@ %@", NSStringFromClass([l class]), NSStringFromCGRect(l.frame)];
                    if ([l isKindOfClass:[CAShapeLayer class]] && ((CAShapeLayer *)l).path)
                        [layers appendFormat:@" path %@ line %.3f", NSStringFromCGRect(CGPathGetBoundingBox(((CAShapeLayer *)l).path)), ((CAShapeLayer *)l).lineWidth];
                    if (!CATransform3DIsIdentity(l.transform)) [layers appendFormat:@" scale %.4f", l.transform.m11];
                    if (l.hidden || l.opacity < 0.01) [layers appendString:@" (hidden)"];
                    [layers appendString:@";"];
                }
                DMLog([NSString stringWithFormat:@"[battinfo] %@ %p (window %@%@, alpha %.2f%@): bar %@, mark x %.3f, icon size %ld, charging %ld, on the screen %@, intrinsic %@, layers:%@",
                       NSStringFromClass([v class]), v, NSStringFromClass([v.window class]), v.window.hidden ? @" hidden" : @"", v.alpha, v.hidden ? @" hidden" : @"",
                       vp ? NSStringFromClass([vp class]) : @"none", DMBarSizeBatteryScale(v), [v respondsToSelector:is] ? ((long (*)(id, SEL))objc_msgSend)(v, is) : -9L, state,
                       NSStringFromCGRect(onScreen), NSStringFromCGSize(v.intrinsicContentSize), layers]);
            }
            for (UIView *c in v.subviews) walk(c);
        };
        walk = w;
        for (UIWindow *win in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) walk(win);
        walk = nil;
        DMLog([NSString stringWithFormat:@"[battinfo] %d battery view(s)", n]);
    }
#endif
    else if ([cmd isEqualToString:@"sbregions"]) {   // sbregions: (debug) the main status bar's own regions and display item states -- which item iOS shows, and why not (read-only)
        UIView *fg = DMFindForegroundView(DMStatusBarWindow());
        id bar = fg.superview;
        NSDictionary *regions = nil; @try { regions = [bar valueForKey:@"regions"]; } @catch (id e) {}
        if (![regions isKindOfClass:[NSDictionary class]]) { DMLog([NSString stringWithFormat:@"[sbregions] no regions on %@", NSStringFromClass([bar class])]); return; }
        for (id rid in regions) {
            id r = regions[rid];
            id en = nil, items = nil, lay = nil, guide = nil, view = nil;
            @try { en = [r valueForKey:@"enabled"]; } @catch (id e) {}
            @try { items = [r valueForKey:@"displayItems"]; } @catch (id e) {}
            @try { lay = [r valueForKey:@"layout"]; } @catch (id e) {}
            @try { guide = [r valueForKey:@"layoutItem"]; } @catch (id e) {}
            @try { view = [r valueForKey:@"contentView"]; } @catch (id e) {}
            NSMutableString *m = [NSMutableString stringWithFormat:@"[sbregions] %@ enabled %@ layout %@ guide %@ view %p %@ transform tx %.1f:", rid, en, lay ? NSStringFromClass([lay class]) : @"-",
                [guide isKindOfClass:[UILayoutGuide class]] ? NSStringFromCGRect(((UILayoutGuide *)guide).layoutFrame) : @"-", view, [view isKindOfClass:[UIView class]] ? NSStringFromCGRect(((UIView *)view).frame) : @"-",
                [view isKindOfClass:[UIView class]] ? ((UIView *)view).transform.tx : 0.0];
            for (id it in ([items respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)] ? items : @[])) {
                id iid = nil, ien = nil, ifl = nil, iv = nil;
                @try { iid = [it valueForKey:@"identifier"]; } @catch (id e) {}
                @try { ien = [it valueForKey:@"enabled"]; } @catch (id e) {}
                @try { ifl = [it valueForKey:@"floating"]; } @catch (id e) {}
                @try { iv = [it valueForKey:@"view"]; } @catch (id e) {}
                [m appendFormat:@" %@(enabled %@ floating %@ view %@ in %p)", iid, ien, ifl, iv ? NSStringFromClass([iv class]) : @"-", [iv isKindOfClass:[UIView class]] ? ((UIView *)iv).superview : nil];
            }
            DMLog(m);
        }
        id states = nil; @try { states = [bar valueForKey:@"displayItemStates"]; } @catch (id e) {}
        if ([states isKindOfClass:[NSDictionary class]]) for (id k in states) {
            NSString *d = [states[k] description];
            if ([[k description] rangeOfString:@"Time" options:NSCaseInsensitiveSearch].location != NSNotFound || [[k description] rangeOfString:@"Date" options:NSCaseInsensitiveSearch].location != NSNotFound)
                DMLog([NSString stringWithFormat:@"[sbregions] state %@: %@", k, [d stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
        }
    }
#if DEBUG
    else if ([cmd isEqualToString:@"crashothers"]) {   // crashothers (1.8.7.7, GitHub #14, device row D2): the tweaks the crash guard's helper finds installed for SpringBoard, Choicy applied (CrashBlame.h MSBDBlameOthersInstalled); no crash
        void *h = dlopen("/var/jb/usr/lib/MacStatusBarAndDock/MacCrashBlame.dylib", RTLD_NOW | RTLD_LOCAL);
        int (*others)(char *, size_t) = h ? (int (*)(char *, size_t))dlsym(h, "MSBDCrashOthers") : NULL;
        char list[4096] = "";
        int n = others ? others(list, sizeof list) : -1;
        DMLog([NSString stringWithFormat:@"[crashothers] %@", n < 0 ? @"helper not available" : [NSString stringWithFormat:@"%d installed for SpringBoard: %s", n, list]]);
    }
#endif
    else if ([cmd isEqualToString:@"rtlinfo"]) {   // rtlinfo: right-to-left evidence (1.3.3, H-1) -- the layout direction, each status bar copy's regions, the Home Screen's icon lists and the Dock's icons (read-only)
        UIApplication *app = [UIApplication sharedApplication];
        DMLog([NSString stringWithFormat:@"[rtlinfo] app direction %ld (1 = right-to-left), languages %@, locale %@", (long)app.userInterfaceLayoutDirection,
               [[NSLocale preferredLanguages] componentsJoinedByString:@","], [NSLocale currentLocale].localeIdentifier]);
        NSMutableArray *fgs = [NSMutableArray arrayWithArray:gCopies.allObjects ?: @[]];
        UIView *mainFg = DMFindForegroundView(DMStatusBarWindow());
        if (mainFg && ![fgs containsObject:mainFg]) [fgs addObject:mainFg];
        Class sv = DMSBClass("_UIStatusBarStringView");
        for (UIView *fg in fgs) {
            NSMutableString *m = [NSMutableString stringWithFormat:@"[rtlinfo] copy %p in %@ (hidden %d) width %.0f direction %ld alpha %.2f logo %d hold %d gaveup %d noclock %d; regions:", fg, NSStringFromClass([fg.window class]), fg.window.hidden, fg.bounds.size.width,
                (long)fg.effectiveUserInterfaceLayoutDirection, fg.alpha, objc_getAssociatedObject(fg, kLogoKey) != nil, [objc_getAssociatedObject(fg, kHoldKey) boolValue], objc_getAssociatedObject(fg, kHoldGaveUpKey) != nil, objc_getAssociatedObject(fg, kNoClockLayoutKey) != nil];
            UIView *lead = DMLeadingContainer(fg), *trail = DMTrailingContainer(fg);
            for (UIView *r in fg.subviews) {
                if (![NSStringFromClass([r class]) isEqualToString:@"UIView"]) continue;
                [m appendFormat:@"\n   region %@ laid out %@ shift %.1f%@%@:", NSStringFromCGRect(r.frame), NSStringFromCGRect(DMBarUntransformed(r)), r.transform.tx, r == lead ? @" LEADING" : @"", r == trail ? @" TRAILING" : @""];
                for (UIView *x in r.subviews) {
                    NSString *t = [x isKindOfClass:sv] ? [NSString stringWithFormat:@" \"%@\"", [(UILabel *)x text]] : @"";
                    [m appendFormat:@" %@%@ x %.0f..%.0f a %.2f%@;", NSStringFromClass([x class]), t, CGRectGetMinX([r convertRect:x.frame toView:fg]), CGRectGetMaxX([r convertRect:x.frame toView:fg]), x.alpha, x.hidden ? @" hidden" : @""];
                }
            }
            DMLog(m);
        }
        UIView *page1 = DMDesktopFindPageOne();
        UIView *scroll = page1.superview;
        NSMutableString *h = [NSMutableString stringWithFormat:@"[rtlinfo] home: page one %@ in %@ (offset %@, direction %ld, transform %@); lists:", page1 ? NSStringFromCGRect(page1.frame) : @"none",
            NSStringFromClass([scroll class]), scroll ? NSStringFromCGPoint(((UIScrollView *)scroll).contentOffset) : @"-", (long)scroll.effectiveUserInterfaceLayoutDirection, NSStringFromCGAffineTransform(scroll.transform)];
        id rfc = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"rootFolderController");
        NSArray *lists = DMCall(DMCall(rfc, @"folder"), @"lists");   // (the root folder's pages, in order: index 0 is page 1)
        for (UIView *l in scroll.subviews) {
            if (![l isKindOfClass:objc_getClass("SBIconListView")]) continue;
            id model = DMCall(l, @"model");
            NSUInteger idx = [lists isKindOfClass:[NSArray class]] && model ? [lists indexOfObjectIdenticalTo:model] : NSNotFound;
            [h appendFormat:@" %@ x %.0f%@ (page %@);", NSStringFromClass([l class]), l.frame.origin.x, l.hidden ? @" hidden" : @"", idx == NSNotFound ? @"?" : @(idx + 1)];
        }
        id rfv = DMCall(rfc, @"rootFolderView") ?: DMCall(rfc, @"folderView");
        for (NSString *selName in @[@"currentPageIndex", @"firstIconPageIndex", @"defaultPageIndex", @"leadingCustomViewPageIndex"]) {
            SEL q = NSSelectorFromString(selName);
            if ([rfv respondsToSelector:q]) [h appendFormat:@" %@ %ld;", selName, ((long (*)(id, SEL))objc_msgSend)(rfv, q)];
        }
        SEL atIdx = NSSelectorFromString(@"iconListViewAtIndex:");
        if ([rfv respondsToSelector:atIdx]) { UIView *l0 = ((id (*)(id, SEL, long))objc_msgSend)(rfv, atIdx, 0); [h appendFormat:@" iconListViewAtIndex:0 = %@ x %.0f;", NSStringFromClass([l0 class]), l0.frame.origin.x]; }
        DMLog(h);
        Class dockList = objc_getClass("SBFloatingDockIconListView");
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) containsString:@"FloatingDock"]) continue;
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject];
                if (dockList && [v isKindOfClass:dockList]) {
                    NSMutableString *d = [NSMutableString stringWithFormat:@"[rtlinfo] dock list %@ direction %ld (icon: its place in the Dock's list, then x on the screen):", NSStringFromCGRect([v convertRect:v.bounds toView:nil]), (long)v.effectiveUserInterfaceLayoutDirection];
                    NSArray *icons = DMCall(DMCall(v, @"model"), @"icons");
                    for (UIView *iv in v.subviews) {
                        id icon = nil; @try { icon = [iv valueForKey:@"icon"]; } @catch (id e) {}
                        NSUInteger idx = icon && [icons isKindOfClass:[NSArray class]] ? [icons indexOfObjectIdenticalTo:icon] : NSNotFound;
                        [d appendFormat:@" %@ x %.0f;", idx == NSNotFound ? @"?" : @(idx), [iv convertRect:iv.bounds toView:nil].origin.x];
                    }
                    DMLog(d);
                    continue;
                }
                [todo addObjectsFromArray:v.subviews];
            }
        }
    }
    else if ([cmd isEqualToString:@"bannerstyle_state"]) {   // bannerstyle_state: Banner Style -- the rule's answer and inputs, SpringBoard's word for Settings (BannerStyleSB.h), read afresh
        gDMBannerChosen = kMSBDBannerNone; gDMBannerPublished = 0;
        DMBannerStyleLook(@"bannerstyle_state");
        DMLog([NSString stringWithFormat:@"[bannerstyle] state 0x%llx published; a switch for the helper due %d; Destra user-off %d; ours on %d", gDMBannerPublished, DMBannerStyleSwitchDue(),
               MSBDExUserOffNow(kMSBDDestraLib), DMBannersOn()]);
    }
    else if ([cmd isEqualToString:@"ccstyle_state"]) {   // ccstyle_state: Control Center Style -- the rule's answer and inputs, SpringBoard's word for Settings (CCStyleSB.h), read afresh
        gDMCCStyleChosen = kMSBDCCStyleNone; gDMCCStylePublished = 0;
        DMCCStyleLook(@"ccstyle_state");
        DMLog([NSString stringWithFormat:@"[ccstyle] state 0x%llx published; a switch for the helper due %d; BigSurCenter user-off %d", gDMCCStylePublished, DMCCStyleSwitchDue(), MSBDExUserOffNow(@"BigSurCenter")]);
    }
    else if ([cmd isEqualToString:@"ccgrabber"]) {   // ccgrabber: Control Center's header line (Hide Grabber, MacCCGrabber) in the views CC keeps built -- laid out again, then read (CC not opened)
        Class hc = objc_getClass("CCUIHeaderPocketView");
        int n = 0;
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject];
                if (hc && [v isKindOfClass:hc]) {
                    [v setNeedsLayout]; [v layoutIfNeeded];
                    UIView *line = nil; @try { line = [v valueForKey:@"_headerLineView"]; } @catch (id e) {}
                    DMLog([NSString stringWithFormat:@"[ccgrabber] header in %@ (hidden window %d): line %@ hidden %d", NSStringFromClass([w class]), w.hidden, line ? NSStringFromClass([line class]) : @"none", line.hidden]);
                    n++; continue;
                }
                [todo addObjectsFromArray:v.subviews];
            }
        }
        if (!n) DMLog(@"[ccgrabber] no Control Center header built yet");
    }
    else if ([cmd hasPrefix:@"dockapplib_"]) {   // dockapplib_<0|1>: Settings' "Show App Library in Dock", the way its switch sets it (SBFloatingDockDefaults appLibraryEnabled; iPadOS 15 keeps it under another key than 16's SBAppLibraryInDockEnabled)
        id d = DMCall(DMCall(objc_getClass("SBDefaults"), @"localDefaults"), @"floatingDockDefaults");
        SEL get = NSSelectorFromString(@"appLibraryEnabled"), set = NSSelectorFromString(@"setAppLibraryEnabled:");
        if ([d respondsToSelector:get] && [d respondsToSelector:set]) {
            BOOL before = ((BOOL (*)(id, SEL))objc_msgSend)(d, get);
            ((void (*)(id, SEL, BOOL))objc_msgSend)(d, set, [[cmd substringFromIndex:11] boolValue]);
            DMLog([NSString stringWithFormat:@"[debug] App Library in Dock: %d -> %d", before, ((BOOL (*)(id, SEL))objc_msgSend)(d, get)]);
        } else DMLog(@"[debug] App Library in Dock: no floating Dock defaults here");
    }
    else if ([cmd isEqualToString:@"folder"]) DMOpenJailbreakFolder();
    else if ([cmd isEqualToString:@"home"]) DMMinimize();
    else if ([cmd isEqualToString:@"idleprobe"]) DMIdleProbe();
    else if ([cmd hasPrefix:@"idlechanges_"]) DMIdleChanges([[cmd substringFromIndex:12] doubleValue]);   // idlechanges_<s>: which layers change while idle (debug)
    else if ([cmd hasPrefix:@"rsframes_"]) DMRenderFramesLog([[cmd substringFromIndex:9] doubleValue], @"now");   // rsframes_<s>: render server frames per second (debug)
    else if ([cmd hasPrefix:@"amdbg_"]) DMAMDebugTrigger(cmd);   // amdbg_...: Activity Monitor in the Dock, App Library search typing, the app-folder scan (ActMonDock.h)
    else if ([cmd hasPrefix:@"methods_"]) {   // methods_<Class>: its instance methods and ivars, names only (debug)
        Class c = objc_getClass([[cmd substringFromIndex:8] UTF8String]);
        unsigned n = 0; Method *m = c ? class_copyMethodList(c, &n) : NULL; NSMutableArray *names = [NSMutableArray array];
        for (unsigned i = 0; i < n; i++) [names addObject:NSStringFromSelector(method_getName(m[i]))];
        free(m);
        unsigned ni = 0; Ivar *iv = c ? class_copyIvarList(c, &ni) : NULL; NSMutableArray *ivs = [NSMutableArray array];
        for (unsigned i = 0; i < ni; i++) [ivs addObject:[NSString stringWithFormat:@"%s %s", ivar_getName(iv[i]), ivar_getTypeEncoding(iv[i])]];
        free(iv);
        DMLog([NSString stringWithFormat:@"[methods] %@ (super %@): %@\n[methods] ivars: %@", c, class_getSuperclass(c), [names componentsJoinedByString:@" "], [ivs componentsJoinedByString:@", "]]);
    }
    else if ([cmd hasPrefix:@"impowner_"]) {   // impowner_<Class>|<selector>: the library whose code runs for that instance method now -- whose hook is outermost (debug)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"|"];
        Class c = q.count == 2 ? objc_getClass([q[0] UTF8String]) : Nil;
        Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(q[1])) : NULL;
        Dl_info info = {0};
        BOOL found = m && dladdr(ptrauth_strip((const void *)method_getImplementation(m), ptrauth_key_function_pointer), &info) && info.dli_fname;
        DMLog([NSString stringWithFormat:@"[impowner] %@: %s (%s)", cmd, found ? (strrchr(info.dli_fname, '/') ? strrchr(info.dli_fname, '/') + 1 : info.dli_fname) : "no method",
                                         found && info.dli_sname ? info.dli_sname : "-"]);
    }
    else if ([cmd hasPrefix:@"iconzoomstate_"]) {   // iconzoomstate_<bundle>: that app's icon views (all but the label hidden, image alpha) and the cards' icon overlays (debug)
        NSString *want = [cmd substringFromIndex:14];
        Class iv = objc_getClass("SBIconView"), acc = objc_getClass("SBFluidSwitcherSpaceOverlayAccessoryView");
        __block void (^walk)(UIView *);
        void (^w2)(UIView *) = ^(UIView *v) {
            if (iv && [v isKindOfClass:iv]) {
                NSString *b = nil; @try { b = [[v valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
                if ([b isEqualToString:want]) {
                    BOOL allHidden = [v respondsToSelector:@selector(allIconElementsButLabelHidden)] && ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(allIconElementsButLabelHidden));
                    double ia = [v respondsToSelector:NSSelectorFromString(@"iconImageAlpha")] ? ((double (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"iconImageAlpha")) : -1;
                    double ea = [v respondsToSelector:NSSelectorFromString(@"effectiveIconImageAlpha")] ? ((double (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"effectiveIconImageAlpha")) : -1;
                    DMLog([NSString stringWithFormat:@"[iconzoom] state: icon view %p in %@ frame %@ hidden %d alpha %.2f: all but label hidden %d, image alpha %.2f, effective %.2f", v, NSStringFromClass([v.window class]), NSStringFromCGRect(v.frame), v.hidden, v.alpha, allHidden, ia, ea]);
                }
            }
            if (acc && [v isKindOfClass:acc]) {
                id ov = nil; @try { ov = [v valueForKey:@"_iconOverlayView"]; } @catch (id e) {}
                if (ov) DMLog([NSString stringWithFormat:@"[iconzoom] state: card accessory %p frame %@ has an icon overlay %@ (alpha %.2f hidden %d)", v, NSStringFromCGRect(v.frame), NSStringFromClass([ov class]), [(UIView *)ov alpha], [(UIView *)ov isHidden]]);
            }
            for (UIView *c in v.subviews) walk(c);
        };
        walk = w2;
        for (UIWindow *win in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) walk(win);
        DMLog(@"[iconzoom] state: done");
    }
    else if ([cmd hasPrefix:@"findviews_"]) {   // findviews_<class name part>: every view in every window (hidden ones too) whose class contains it (debug)
        NSString *part = [cmd substringFromIndex:10];
        __block int found = 0;
        __block void (^walk)(UIView *, UIWindow *);
        void (^w2)(UIView *, UIWindow *) = ^(UIView *v, UIWindow *win) {
            if ([NSStringFromClass([v class]) containsString:part] && found < 30) {
                found++;
                NSString *chain = @""; for (UIView *u = v.superview; u && chain.length < 300; u = u.superview) chain = [chain stringByAppendingFormat:@" < %@%@", NSStringFromClass([u class]), u.hidden ? @"(h)" : @""];
                DMLog([NSString stringWithFormat:@"[findviews] %@ %p hidden %d alpha %.2f window %@ (hidden %d) frame %@%@", NSStringFromClass([v class]), v, v.hidden, v.alpha, NSStringFromClass([win class]), win.hidden, NSStringFromCGRect(v.frame), chain]);
            }
            for (UIView *c in v.subviews) walk(c, win);
        };
        walk = w2;
        for (UIWindow *win in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) walk(win, win);
        walk = nil;
        DMLog([NSString stringWithFormat:@"[findviews] %d found", found]);
    }
    else if ([cmd hasPrefix:@"datevccall_"]) {   // datevccall_<_updateState|_stopUpdateTimer|_startUpdateTimer>: call that on the Lock Screen clock's controller (debug)
        NSString *m = [cmd substringFromIndex:11];
        id dvc = DMCall(DMCall(DMSBManager("SBLockScreenManager"), @"coverSheetViewController"), @"dateViewController");
        if ([@[@"_updateState", @"_stopUpdateTimer", @"_startUpdateTimer"] containsObject:m] && [dvc respondsToSelector:NSSelectorFromString(m)]) ((void (*)(id, SEL))objc_msgSend)(dvc, NSSelectorFromString(m));
        DMLog([NSString stringWithFormat:@"[datevc] called %@ on %p", m, dvc]);
    }
    else if ([cmd isEqualToString:@"datevc"]) {   // datevc: the Lock Screen clock's controller state (its precise clock timer runs while it thinks it is visible; debug)
        id mgr = DMSBManager("SBLockScreenManager");
        id cs = DMCall(mgr, @"coverSheetViewController");
        id dvc = DMCall(cs, @"dateViewController");
        NSMutableString *line = [NSMutableString stringWithFormat:@"[datevc] cover sheet %p, date controller %p", cs, dvc];
        for (NSString *k in @[@"_isVisible", @"_screenOff", @"_disablesUpdates", @"_timerToken", @"_minuteHandlerToken"]) {
            id v = nil; @try { v = [dvc valueForKey:k]; } @catch (id e) { v = @"?"; }
            [line appendFormat:@", %@ %@", k, v];
        }
        UIViewController *vc = dvc; [line appendFormat:@", view loaded %d, in window %d", vc.isViewLoaded, vc.isViewLoaded && vc.view.window != nil];
        DMLog(line);
    }
    else if ([cmd isEqualToString:@"clocktimer"]) {   // clocktimer: who is subscribed to SBUIPreciseClockTimer (its per-frame link runs while anyone is; debug)
        id t = DMCall(objc_getClass("SBUIPreciseClockTimer"), @"sharedInstance");
        NSDictionary *h = nil; @try { h = [t valueForKey:@"_minuteUpdateHandlers"]; } @catch (id e) {}
        for (id k in h) {
            id blk = h[k];
            void *invoke = blk ? ((void **)(__bridge void *)blk)[2] : NULL;   // (a block: isa, flags + reserved, invoke)
            DMLog([NSString stringWithFormat:@"[clocktimer] handler %@: %@", k, invoke ? DMSampleSym((uintptr_t)ptrauth_strip(invoke, ptrauth_key_asia)) : @"?"]);
        }
        CADisplayLink *l = nil; @try { l = [t valueForKey:@"_displayLink"]; } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[clocktimer] %lu handlers, link %@", (unsigned long)h.count, l ? (l.paused ? @"paused" : @"RUNNING") : @"none"]);
    }
    else if ([cmd hasPrefix:@"sharedivars_"]) {   // sharedivars_<Class>: the object ivars of +[Class sharedInstance] (read-only, debug)
        Class c = objc_getClass([[cmd substringFromIndex:12] UTF8String]);
        id o = (c && [c respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance)) : nil;
        for (Class k = object_getClass(o); o && k && k != [NSObject class]; k = class_getSuperclass(k)) {
            unsigned n = 0; Ivar *iv = class_copyIvarList(k, &n);
            for (unsigned i = 0; i < n; i++) {
                const char *t = ivar_getTypeEncoding(iv[i]);
                NSString *val = @"(not an object)";
                if (t && t[0] == '@') { id v = object_getIvar(o, iv[i]); NSString *d = [v description] ?: @"nil"; val = [NSString stringWithFormat:@"%@: %@", v ? NSStringFromClass([v class]) : @"-", d.length > 600 ? [d substringToIndex:600] : d]; }
                DMLog([NSString stringWithFormat:@"[ivars] %@.%s = %@", NSStringFromClass(k), ivar_getName(iv[i]), val]);
            }
            free(iv);
        }
        if (!o) DMLog(@"[ivars] no shared instance");
    }
    else if ([cmd hasPrefix:@"linkfps_"]) {   // linkfps_<target class>_<fps>: set preferredFramesPerSecond of the running display links with that target (debug experiment)
        NSArray *a = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (a.count >= 2) for (CADisplayLink *l in gDMLinks.keyEnumerator.allObjects) if ([[gDMLinkTargets objectForKey:l] hasPrefix:a[0]]) {
            l.preferredFramesPerSecond = [a[1] integerValue];
            DMLog([NSString stringWithFormat:@"[links] %@ now %ld fps", [gDMLinkTargets objectForKey:l], (long)l.preferredFramesPerSecond]);
        }
    }
    else if ([cmd isEqualToString:@"linkinfo"]) {   // linkinfo: every display link we saw added, with its adder's stack symbolised (debug)
        for (CADisplayLink *l in gDMLinks.keyEnumerator.allObjects) {
            NSMutableArray *syms = [NSMutableArray array];
            for (NSString *part in [[gDMLinks objectForKey:l] componentsSeparatedByString:@" | "]) {
                unsigned long long a = 0; [[NSScanner scannerWithString:part] scanHexLongLong:&a];
                [syms addObject:a ? DMSampleSym((uintptr_t)a) : part];
            }
            DMLog([NSString stringWithFormat:@"[links] %@ %ld fps, target %@: %@", l.paused ? @"paused " : @"RUNNING", (long)l.preferredFramesPerSecond, [gDMLinkTargets objectForKey:l] ?: @"?", [syms componentsJoinedByString:@" < "]]);
        }
    }
    else if ([cmd isEqualToString:@"idleexp_rswindows"]) DMIdleRenderBisect(0, nil);   // each window hidden in turn, render server frames counted (debug)
    else if ([cmd hasPrefix:@"hangwatch_"]) DMHangWatch([[cmd substringFromIndex:10] doubleValue]);
    else if ([cmd hasPrefix:@"stallwatch_"]) {   // stallwatch_<s>_<ms>: like hangwatch_, sampling the first main-thread stall longer than <ms> (debug)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        gHangWatchLimit = q.count > 1 ? MAX(0.1, [q[1] doubleValue] / 1000.0) : 0.3;
        DMHangWatch([q[0] doubleValue]);
    }   // hangwatch_<s>: a main-thread hang is sampled and logged from the background (debug)
    else if ([cmd hasPrefix:@"idlesample_"]) DMIdleSample([[cmd substringFromIndex:11] doubleValue]);   // idlesample_<s>: main-thread stack sampler (debug)
    else if ([cmd hasPrefix:@"idleexp_"]) {   // idleexp_<orientoff|orienton|timersoff|timerson>: experiments for idleprobe (debug)
        NSString *w = [cmd substringFromIndex:8];
        if ([w isEqualToString:@"runloop"]) {   // the main run loop's own description (every source, timer and observer with its callout) -> /tmp/msb-runloop.txt
            NSString *d = CFBridgingRelease(CFCopyDescription(CFRunLoopGetMain()));
            [d writeToFile:@"/tmp/msb-runloop.txt" atomically:YES encoding:NSUTF8StringEncoding error:nil];
        }
        else if ([w isEqualToString:@"aerialhide"] || [w isEqualToString:@"aerialshow"]) {   // Aerial's window layer hidden / shown (to see what it costs while idle)
            for (UIWindow *aw in DMAllWindows()) if ([NSStringFromClass([aw class]) isEqualToString:@"AerialWindow"]) aw.hidden = [w isEqualToString:@"aerialhide"];
        }
        else if ([w isEqualToString:@"quiet"]) {   // the tick and the 0.2 s watcher do nothing for 6 s; the probe runs in the middle
            gIdleQuietUntil = CACurrentMediaTime() + 6.0;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMIdleProbe(); });
        }
        else if ([w isEqualToString:@"windows"]) DMIdleWindowBisect(0, nil);   // each visible window hidden for 2.5 s in turn, main run loop wakes counted
        else if ([w hasPrefix:@"links"]) {   // idleexp_linksoff / idleexp_linkson / idleexp_linksoff<k>: pause every running display link (or the k-th) we saw added
            static NSMutableArray<CADisplayLink *> *pausedByUs; if (!pausedByUs) pausedByUs = [NSMutableArray array];
            if ([w isEqualToString:@"linkson"]) { for (CADisplayLink *l in pausedByUs) l.paused = NO; [pausedByUs removeAllObjects]; }
            else {
                NSString *rest = [w substringFromIndex:8]; int k = 0;
                for (CADisplayLink *l in gDMLinks.keyEnumerator.allObjects) if (!l.paused) {
                    k++;
                    if (rest.length && rest.intValue != k) continue;
                    l.paused = YES; [pausedByUs addObject:l];
                    DMLog([NSString stringWithFormat:@"[idle] paused link %d (%ld fps) %@", k, (long)l.preferredFramesPerSecond, [[gDMLinks objectForKey:l] substringToIndex:MIN((NSUInteger)160, [gDMLinks objectForKey:l].length)]]);
                }
            }
        }
        else if ([w isEqualToString:@"orientoff"]) DMOrientationFeedWant(NO);
        else if ([w isEqualToString:@"orienton"]) DMOrientationFeedWant(YES);
        else if ([w isEqualToString:@"timersoff"] || [w isEqualToString:@"timerson"]) {
            BOOL off = [w isEqualToString:@"timersoff"];
            for (NSTimer *t in gDMGatedTimers.allObjects) if (t.valid) t.fireDate = off ? [NSDate distantFuture] : [NSDate dateWithTimeIntervalSinceNow:0.05];
        }
        DMLog([NSString stringWithFormat:@"[idle] experiment %@ (%lu gated timers, orientation notifications %d)", w, (unsigned long)gDMGatedTimers.count, [UIDevice currentDevice].generatesDeviceOrientationNotifications]);
    }   // idleprobe: what keeps the screen drawing while idle (running per-frame watchers, animated layers, run loop wakes)
    else if ([cmd hasPrefix:@"appmenu_"] || [cmd isEqualToString:@"appmenusask"] || [cmd hasPrefix:@"appmenupick_"]) {   // the app's own menus (AppMenus.h, debug):
        // appmenusask: ask the app in front again and log its menus; appmenu_<slot>: open that title's menu; appmenupick_<menu>_<n>: pick its n-th row (0 = first, separators not counted)
        NSString *bundle = [DMActiveApp() bundleIdentifier];
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300) { fg = v; break; }
        if ([cmd isEqualToString:@"appmenusask"]) {
            DMAMAsk(bundle, YES);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                NSMutableString *o = [NSMutableString stringWithFormat:@"[appmenus] %@: shown %@ |", bundle, [(NSArray *)objc_getAssociatedObject(fg, kAMShownKey) componentsJoinedByString:@","]];
                for (NSDictionary *m in gAMSnap[bundle][@"m"]) { [o appendFormat:@" %@:", m[@"t"]]; for (NSDictionary *r in m[@"r"]) if (!r[@"s"]) [o appendFormat:@" %08x%@%@", [r[@"x"] unsignedIntValue], r[@"h"] ? [@" " stringByAppendingString:r[@"h"]] : @"", [r[@"e"] boolValue] ? @"" : @"(off)"]; }   // (rows by key, not title: L9)
                DMLog(o);
            });
        } else if ([cmd hasPrefix:@"appmenu_"]) {
            NSInteger i = [[cmd substringFromIndex:8] integerValue];
            UIButton *b = (fg && i >= 0 && i < kMSBDAppMenuSlots) ? objc_getAssociatedObject(fg, &gAMButtonKeys[i]) : nil;
            if (b && !b.hidden) DMOpenAppOwnMenu(b); else DMLog([NSString stringWithFormat:@"[appmenus] slot %ld not shown", (long)i]);
        } else {
            NSArray *a = [[cmd substringFromIndex:12] componentsSeparatedByString:@"_"];
            NSInteger n = a.count > 1 ? [a[1] integerValue] : 0, seen = 0;
            for (id r in (a.count ? DMAMRows(bundle, a[0]) : @[])) {
                if (![r isKindOfClass:[DMRow class]]) continue;
                if (seen++ != n) continue;
                DMLog([NSString stringWithFormat:@"[appmenus] debug pick: %@ > row %ld (enabled %d)", a[0], (long)n, ((DMRow *)r).enabled]);   // (its place, not its title: L9)
                if (((DMRow *)r).enabled && ((DMRow *)r).handler) ((DMRow *)r).handler();
                break;
            }
        }
    }
    else if ([cmd isEqualToString:@"edit"] || [cmd isEqualToString:@"finder"] || [cmd isEqualToString:@"app"] || [cmd isEqualToString:@"go"]) {
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300) { fg = v; break; }
        UIButton *b = fg ? objc_getAssociatedObject(fg, [cmd isEqualToString:@"edit"] ? kEditButtonKey : ([cmd isEqualToString:@"go"] ? kGoButtonKey : kAppButtonKey)) : nil;
        if (b) { if ([cmd isEqualToString:@"edit"]) DMOpenEditMenu(b); else if ([cmd isEqualToString:@"go"]) DMOpenGoMenu(b); else DMOpenAppMenu(b); }
    }
    else if ([cmd hasPrefix:@"todayhit_"]) {   // todayhit_<x>_<y>: what in the menu window a touch there would hit, and the Today list's scroll state (debug)
        NSArray *a = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        UIView *hit = (gMenuWindow && a.count >= 2) ? [gMenuWindow hitTest:CGPointMake([a[0] doubleValue], [a[1] doubleValue]) withEvent:nil] : nil;
        NSMutableString *chain = [NSMutableString string];
        for (UIView *u = hit; u && chain.length < 900; u = u.superview) [chain appendFormat:@" < %@", NSStringFromClass([u class])];
        UIScrollView *tl = gTodayList;
        UIView *ov = gOverlay; CGPoint pp = CGPointMake([a[0] doubleValue], [a[1] doubleValue]);
        UIView *h2 = ov ? [ov hitTest:[ov.window convertPoint:pp toView:ov] withEvent:nil] : nil;
        DMLog([NSString stringWithFormat:@"[todayhit] %@ | overlay %@ in %@ (window %@ %@ hidden %d, menu window %@) alpha %.2f frame %@, direct hit %@ | list offset %@", chain, ov, NSStringFromClass([ov.superview class]), NSStringFromClass([ov.window class]), NSStringFromCGRect(ov.window.frame), ov.window.hidden, gMenuWindow, ov.alpha, NSStringFromCGRect(ov.frame), NSStringFromClass([h2 class]), NSStringFromCGPoint(tl.contentOffset)]);
    }
    else if ([cmd hasPrefix:@"todayrec_"]) {   // todayrec_<seconds>: every frame the Today list's offset/size/insets change, logged (debug: scroll loops)
        double secs = MAX(0.5, [[cmd substringFromIndex:9] doubleValue]);
        gTodayProbeOn = ![cmd hasSuffix:@"_q"];   // (todayrec_<s>_q: no stack probe, so its symbol lookups cannot stall frames)
        if (gTodayProbeOn) DMInitTodayOffsetProbe();
        UIScrollView *tl = gTodayList;
        DMLog([NSString stringWithFormat:@"[todayrec] list %@ delegate %@ frame %@ content %@ inset %@ adjusted %@ behaviour %ld", tl, NSStringFromClass([tl.delegate class]), NSStringFromCGRect(tl.frame), NSStringFromCGSize(tl.contentSize), NSStringFromUIEdgeInsets(tl.contentInset), NSStringFromUIEdgeInsets(tl.adjustedContentInset), (long)tl.contentInsetAdjustmentBehavior]);
        CFTimeInterval t0 = CACurrentMediaTime();
        __block NSString *last = nil;
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL {
            UIScrollView *l = gTodayList;
            if (!l || CACurrentMediaTime() - t0 > secs) { gTodayProbeOn = NO; DMLog(@"[todayrec] done"); return NO; }
            NSString *s = [NSString stringWithFormat:@"off %.1f size %.0f inset %.0f/%.0f frame %.0f,%.0f h%.0f trk %d drg %d dec %d", l.contentOffset.y, l.contentSize.height, l.adjustedContentInset.top, l.adjustedContentInset.bottom, l.frame.origin.y, [l convertPoint:CGPointZero toView:nil].y, l.frame.size.height, l.tracking, l.dragging, l.decelerating];
            if (![s isEqualToString:last]) { last = s; DMLog([NSString stringWithFormat:@"[todayrec] %.3f %@", CACurrentMediaTime() - t0, s]); }
            return YES;
        };
        [bl start];
    }
    else if ([cmd isEqualToString:@"todaystock"] || [cmd isEqualToString:@"todaystockoff"]) {   // SpringBoard's own Home Screen Today View (overlay) up / away (debug: is it intact?)
        id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
        BOOL on = [cmd isEqualToString:@"todaystock"];
        SEL sel = NSSelectorFromString(on ? @"presentTodayOverlayForIconManager:" : @"dismissTodayOverlay");
        if (on && [ic respondsToSelector:sel]) ((void (*)(id, SEL, id))objc_msgSend)(ic, sel, DMCall(ic, @"iconManager"));
        else if (!on && [ic respondsToSelector:sel]) ((void (*)(id, SEL))objc_msgSend)(ic, sel);
        DMLog([NSString stringWithFormat:@"[today] stock Home Screen Today View %@", on ? @"asked to show" : @"asked away"]);
    }
    else if ([cmd isEqualToString:@"endedit"]) {   // endedit: leave the Home Screen's jiggle mode (debug)
        id im = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
        if ([im respondsToSelector:@selector(setEditing:)]) ((void (*)(id, SEL, BOOL))objc_msgSend)(im, @selector(setEditing:), NO);
        DMLog(@"[debug] Home Screen editing ended");
    }
    else if ([cmd isEqualToString:@"todaytree"]) {   // todaytree: the borrowed Today View's views (class, frame, background, alpha) -- debug
        UIView *root = gTodayVC.view;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[todaytree] panel %@", NSStringFromCGRect(gTodayPanel.frame)];
        NSMutableArray *st = root ? [NSMutableArray arrayWithObject:@[root, @0]] : [NSMutableArray array];
        while (st.count) {
            NSArray *e = st.lastObject; [st removeLastObject];
            UIView *v = e[0]; int d = [e[1] intValue];
            [o appendFormat:@"\n%*s%@ %@ bg %@ a %.2f%@", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.backgroundColor ? [v.backgroundColor description] : @"-", v.alpha, v.hidden ? @" hidden" : @""];
            if (d < 7) for (UIView *c in [v.subviews reverseObjectEnumerator]) if (c.bounds.size.width > 20) [st addObject:@[c, @(d + 1)]];
        }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"todayvcinfo"]) {   // todayvcinfo: read-only: the Today View controller's parent chain and the view controllers above our panel's host
        id icc = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
        UIViewController *vc = [icc respondsToSelector:NSSelectorFromString(@"homeScreenTodayViewController")] ? DMCall(icc, @"homeScreenTodayViewController") : DMCall(icc, @"todayViewController");
        NSMutableString *chain = [NSMutableString string];
        if ([vc isKindOfClass:[UIViewController class]]) for (UIViewController *p = vc; p; p = p.parentViewController) [chain appendFormat:@" > %@%@", NSStringFromClass([p class]), p.presentingViewController ? @"(presented)" : @""];
        UIView *v = [vc isKindOfClass:[UIViewController class]] ? vc.view : nil;
        UIView *host = gMenuWindow ? DMMenuHost() : nil;
        id anc = [host respondsToSelector:NSSelectorFromString(@"_viewControllerForAncestor")] ? DMCall(host, @"_viewControllerForAncestor") : nil;
        id sup = [v.superview respondsToSelector:NSSelectorFromString(@"_viewControllerForAncestor")] ? DMCall(v.superview, @"_viewControllerForAncestor") : nil;
        if (v) {   // a shallow tree of the controller's view (read-only)
            NSMutableString *o = [NSMutableString stringWithString:@"[todayvcinfo] view tree:"];
            NSMutableArray *st = [NSMutableArray arrayWithObject:@[v, @0]];
            int n = 0;
            while (st.count && n < 40) {
                NSArray *e = st.lastObject; [st removeLastObject]; UIView *x = e[0]; int d = [e[1] intValue]; n++;
                [o appendFormat:@"\n%*s%@ %@ a %.2f%@ (%lu)", d * 2, "", NSStringFromClass([x class]), NSStringFromCGRect(x.frame), x.alpha, x.hidden ? @" hidden" : @"", (unsigned long)x.subviews.count];
                if (d < 4) for (UIView *c in [x.subviews reverseObjectEnumerator]) [st addObject:@[c, @(d + 1)]];
            }
            DMLog(o);
        }
        { id icx = DMCall(objc_getClass("SBIconController"), @"sharedInstance"); SEL ov = NSSelectorFromString(@"isTodayOverlayPresented");
          DMLog([NSString stringWithFormat:@"[todayvcinfo] effective alpha %.2f, window hidden %d, overlay presented %d", v ? DMEffectiveAlpha(v) : -1.0, v.window.hidden, [icx respondsToSelector:ov] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(icx, ov) : -1]); }
        DMLog([NSString stringWithFormat:@"[todayvcinfo] vc chain%@; view in %@ (window %@, its ancestor vc %@); menu host %@ in %@ root %@, ancestor vc %@", chain, NSStringFromClass([v.superview class]), NSStringFromClass([v.window class]), sup ? NSStringFromClass([sup class]) : @"-", NSStringFromClass([host class]), NSStringFromClass([host.window class]), host.window.rootViewController ? NSStringFromClass([host.window.rootViewController class]) : @"-", anc ? NSStringFromClass([anc class]) : @"-"]);
    }
    else if ([cmd isEqualToString:@"today"]) DMToggleTodayViewFrom(nil);   // today: what tapping the status bar clock does
    else if ([cmd isEqualToString:@"todaypanel"]) {   // todaypanel: our Today panel only (open, or closed when open) -- never the Cover Sheet fallback the clock has on iPadOS 16 (tests)
        if (gTodayVC) { DMCloseOverlay(); DMLog(@"[today] (test) panel closed"); return; }
        UIButton *clockBtn = nil;
        for (UIView *fg in gCopies.allObjects) {
            UIButton *b = objc_getAssociatedObject(fg, kClockButtonKey);
            if (fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5 && b && !b.hidden && b.bounds.size.width > 10.0) clockBtn = b;
        }
        if (gOverlay) DMCloseOverlay();
        BOOL ok = clockBtn && DMOpenTodayPanel(clockBtn);
        DMLog([NSString stringWithFormat:@"[today] (test) panel %@", ok ? @"opened" : @"NOT opened (nothing else done)"]);
    }
    else if ([cmd hasPrefix:@"tnpost_"]) {   // tnpost_<n>[_<destinations>]: n test notifications "MSB Test k" for Settings (default destinations 14)
        NSArray *a = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        gTNTestLong = [a.lastObject isEqualToString:@"long"];
        DMTNTestPost(MAX(1, MIN(20, [a[0] intValue])), a.count > 1 ? (unsigned long long)[a[1] longLongValue] : 14ULL, a.count > 2 && ![a[2] isEqualToString:@"long"] ? [a[2] longLongValue] : -1);
    }
    else if ([cmd isEqualToString:@"tnwithdraw"]) DMTNTestWithdraw();   // tnwithdraw: every test notification of ours withdrawn
    else if ([cmd isEqualToString:@"tninfo"]) DMTNTestInfo();
    else if ([cmd hasPrefix:@"tnswipe_"] || [cmd hasPrefix:@"tnpill_"] || [cmd hasPrefix:@"tnhover_"]) {   // tnswipe_<row>_<-1|1> / tnpill_<row> / tnhover_<row>_<0|1>: a card cleared the swipe's way, its Clear pill shown, its close mark shown (row from 0, top first; our test notifications only)
        NSArray *q = [cmd componentsSeparatedByString:@"_"];
        NSArray *rows = [gTNRows.allValues sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : NSOrderedDescending; }];
        NSInteger i = q.count > 1 ? [q[1] integerValue] : -1;
        DMTNRow *row = (i >= 0 && i < (NSInteger)rows.count) ? rows[i] : nil;
        if (!row || !DMTNIsTest(row.request)) DMLog(@"[tntest] no such row of ours");
        else if ([cmd hasPrefix:@"tnswipe_"]) DMTNSwipeAway(row, q.count > 2 && [q[2] integerValue] > 0 ? 1.0 : -1.0, 0.0, @"swiped away (test)");
        else if ([cmd hasPrefix:@"tnpill_"]) DMTNRowSettle(row, -DMTNReveal(row));
        else { BOOL on = q.count > 2 && [q[2] integerValue] > 0; row.xButton.alpha = on ? 1.0 : 0.0; }
    }
    else if ([cmd isEqualToString:@"tnsections"]) {   // tnsections: delivered notifications of Apple's own sections: count, times and distinct ids per section (no content, no third-party app names)
        BOOL was = gTodayNotifications; gTodayNotifications = YES;
        NSArray *reqs = DMTNRequests();
        gTodayNotifications = was;
        NSMutableDictionary<NSString *, NSMutableArray *> *by = [NSMutableDictionary dictionary];
        NSDateFormatter *df = [NSDateFormatter new]; df.dateFormat = @"HH:mm:ss";
        for (id r in reqs) {
            NSString *sec = DMCall(r, @"sectionIdentifier");
            if (![sec isKindOfClass:[NSString class]] || ![sec hasPrefix:@"com.apple."]) continue;
            NSDate *t = DMCall(r, @"timestamp"); NSString *nid = DMCall(r, @"notificationIdentifier");
            if (!by[sec]) by[sec] = [NSMutableArray array];
            [by[sec] addObject:[NSString stringWithFormat:@"%@ id %@", [t isKindOfClass:[NSDate class]] ? [df stringFromDate:t] : @"?", [nid isKindOfClass:[NSString class]] ? [nid substringToIndex:MIN((NSUInteger)8, nid.length)] : @"?"]];
        }
        for (NSString *sec in by) DMLog([NSString stringWithFormat:@"[tnsections] %@: %lu -- %@", sec, (unsigned long)by[sec].count, [by[sec] componentsJoinedByString:@", "]]);
        DMLog([NSString stringWithFormat:@"[tnsections] %lu requests in all", (unsigned long)reqs.count]);
    }
    else if ([cmd isEqualToString:@"tnsrc"]) DMTNTestSource();          // tnsrc: counts from each source (the box's, the bulletin server, the Cover Sheet's list)
    else if ([cmd isEqualToString:@"tnprobe"]) DMTNTestProbe();         // tnprobe: delivery flags (counts; flags of our test notifications)
    else if ([cmd hasPrefix:@"tnrec_"]) {   // tnrec_<s>: every frame, where the box and the widgets below it really are on screen (presentation layers)
        double secs = MAX(0.3, [[cmd substringFromIndex:6] doubleValue]);
        CFTimeInterval t0 = CACurrentMediaTime(); __block NSString *last = nil; __block int frames = 0;
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL {
            if (CACurrentMediaTime() - t0 > secs) { DMLog([NSString stringWithFormat:@"[tnrec] done (%d frames)", frames]); return NO; }
            frames++;
            UIStackView *st = gTNStack; UIView *box = gTNBox, *list = nil;
            for (UIView *u in st.arrangedSubviews) if ([u isKindOfClass:objc_getClass("SBIconListView")]) list = u;
            CALayer *bp = box.layer.presentationLayer ?: box.layer, *lp = list.layer.presentationLayer ?: list.layer, *pp = gTNPanel.layer.presentationLayer ?: gTNPanel.layer;
            NSMutableString *rows = [NSMutableString string];
            for (DMTNRow *r in gTNRows.allValues) { CALayer *rp = r.layer.presentationLayer ?: r.layer; [rows appendFormat:@" %.0f/%.2f", rp.frame.origin.y, rp.opacity]; }
            NSString *s2 = [NSString stringWithFormat:@"box h %.1f a %.2f | widgets y %.1f | panel h %.1f | rows%@", bp.bounds.size.height, bp.opacity, lp.frame.origin.y, pp.bounds.size.height, rows];
            if (![s2 isEqualToString:last]) { last = s2; DMLog([NSString stringWithFormat:@"[tnrec] %.3f %@", CACurrentMediaTime() - t0, s2]); }
            return YES;
        };
        [bl start];
    }           // tninfo: the notifications box's geometry and counts (titles of our test notifications only)
    else if ([cmd hasPrefix:@"kvpath_"]) {   // kvpath_<root>_<getter.getter...>: the class (and count, for a collection) at each step of a chain of zero-argument getters; roots: app, cs, or a class (its sharedInstance, or the class). Never contents.
        NSArray *a = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        NSString *root = a.firstObject; id o = nil;
        if ([root isEqualToString:@"app"]) o = [UIApplication sharedApplication];
        else if ([root isEqualToString:@"cs"]) o = DMCall(DMSBManager("SBCoverSheetPresentationManager"), @"coverSheetViewController");
        else { Class c = objc_getClass(root.UTF8String); o = DMCall(c, @"sharedInstance") ?: c; }
        NSMutableString *m = [NSMutableString stringWithFormat:@"[kvpath] %@ = %@", root, NSStringFromClass([o class])];
        if (a.count > 1) for (NSString *k in [a[1] componentsSeparatedByString:@"."]) {
            if ([k hasPrefix:@"#"]) { NSArray *arr = [o isKindOfClass:[NSArray class]] ? o : ([o respondsToSelector:@selector(allObjects)] ? [o allObjects] : nil); NSUInteger i = [[k substringFromIndex:1] integerValue]; o = i < arr.count ? arr[i] : nil; }
            else if ([o respondsToSelector:NSSelectorFromString(k)]) o = DMCall(o, k);
            else { id v = nil; @try { v = [o valueForKey:k]; } @catch (id e) {} if (!v) { [m appendFormat:@" .%@ -> (no such getter or ivar)", k]; break; } o = v; }
            [m appendFormat:@" .%@ -> %@", k, o ? NSStringFromClass([o class]) : @"nil"];
            if ([o respondsToSelector:@selector(count)] && ([o isKindOfClass:[NSArray class]] || [o isKindOfClass:[NSSet class]] || [o isKindOfClass:[NSDictionary class]] || [o isKindOfClass:[NSOrderedSet class]])) {
                id first = [o isKindOfClass:[NSDictionary class]] ? [[o allValues] firstObject] : ([o respondsToSelector:@selector(anyObject)] ? [o anyObject] : [o firstObject]);
                [m appendFormat:@" (count %lu, first a %@)", (unsigned long)[o count], first ? NSStringFromClass([first class]) : @"-"];
            }
        }
        DMLog(m);
    }
    else if ([cmd hasPrefix:@"cmethods_"]) {   // cmethods_<Class>: its class methods (names only)
        Class c = objc_getClass([[cmd substringFromIndex:9] UTF8String]);
        unsigned n = 0; Method *ms = c ? class_copyMethodList(object_getClass(c), &n) : NULL; NSMutableArray *names = [NSMutableArray array];
        for (unsigned i = 0; i < n; i++) [names addObject:NSStringFromSelector(method_getName(ms[i]))];
        free(ms);
        DMLog([NSString stringWithFormat:@"[cmethods] %@: %@", c, [names componentsJoinedByString:@" "]]);
    }
    else if ([cmd hasPrefix:@"ivartype_"]) {   // ivartype_<Class name>: every class with an instance variable of that type (names only)
        NSString *t = [NSString stringWithFormat:@"\"%@\"", [cmd substringFromIndex:9]];
        unsigned n = 0; Class *cl = objc_copyClassList(&n); NSMutableArray *hits = [NSMutableArray array];
        for (unsigned i = 0; i < n && hits.count < 40; i++) {
            unsigned ni = 0; Ivar *iv = class_copyIvarList(cl[i], &ni);
            for (unsigned j = 0; j < ni; j++) { const char *enc = ivar_getTypeEncoding(iv[j]); if (enc && strstr(enc, t.UTF8String)) [hits addObject:[NSString stringWithFormat:@"%s.%s", class_getName(cl[i]), ivar_getName(iv[j])]]; }
            free(iv);
        }
        free(cl);
        DMLog([NSString stringWithFormat:@"[ivartype] %@: %@", t, [hits componentsJoinedByString:@" "]]);
    }
    else if ([cmd isEqualToString:@"todayact"] || [cmd isEqualToString:@"todaydeact"]) {   // todayact / todaydeact: the Cover Sheet's own Today View switch, alone (tests)
        id cs = DMCall(DMSBManager("SBCoverSheetPresentationManager"), @"coverSheetViewController");
        SEL s = NSSelectorFromString([cmd isEqualToString:@"todayact"] ? @"activateTodayViewWithCompletion:" : @"deactivateTodayViewWithCompletion:");
        if ([cs respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(cs, s, ^{ DMLog(@"[today] (test) switch completed"); });
    }
    else if ([cmd isEqualToString:@"clockdiag"]) {   // clockdiag: every status bar copy of ours: its window, visibility, alpha and whether its clock is suppressed (tests)
        extern void DMClockDiag(void); DMClockDiag();
    }
    else if ([cmd isEqualToString:@"sofarelaunch"]) {   // sofarelaunch: SofaScore's quick relaunch right now, at its window's frame (tests)
        extern void DMSofaRelaunchNow(void); DMSofaRelaunchNow();
    }
    else if ([cmd hasPrefix:@"bglaunch_"]) {   // bglaunch_<bundle>: ask for a BACKGROUND (suspended) launch of that app, the way Background App Refresh does (tests)
        NSString *b = [cmd substringFromIndex:9];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            void *sbs = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
            int (*launch)(CFStringRef, Boolean) = sbs ? dlsym(sbs, "SBSLaunchApplicationWithIdentifier") : NULL;
            int r = launch ? launch((__bridge CFStringRef)b, true) : -1;
            dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[bglaunch] %@ -> %d", b, r]); });
        });
    }
    else if ([cmd hasPrefix:@"csopt_"]) {   // csopt_<n>: EXPERIMENT: bring the Cover Sheet down with setCoverSheetPresented:animated:options:<n>:withCompletion:
        id mgr = DMSBManager("SBCoverSheetPresentationManager");
        SEL s = NSSelectorFromString(@"setCoverSheetPresented:animated:options:withCompletion:");
        if ([mgr respondsToSelector:s]) ((void (*)(id, SEL, BOOL, BOOL, unsigned long long, id))objc_msgSend)(mgr, s, YES, YES, (unsigned long long)[[cmd substringFromIndex:6] longLongValue], nil);
    }
    else if ([cmd isEqualToString:@"idleupd"]) {   // idleupd: EXPERIMENT: ask the idle timer coordinator to re-evaluate
        id c = DMCall(objc_getClass("SBIdleTimerGlobalCoordinator"), @"sharedInstance");
        SEL s = NSSelectorFromString(@"_updateIdleTimerForReason:");
        if ([c respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(c, s, @"MacStatusBar test");
    }
    else if ([cmd isEqualToString:@"lockread"]) DMLog([NSString stringWithFormat:@"[lockread] %@", DMLockRead()]);   // lockread: the lock and the Cover Sheet as SpringBoard says now
    else if ([cmd hasPrefix:@"sget_"]) {   // sget_<Class>|<key.path>: read a value by KVC from that class's EXISTING sharedInstance (read-only; tests)
        NSArray *q = [[cmd substringFromIndex:5] componentsSeparatedByString:@"|"];
        id obj = q.count == 2 ? DMCall(objc_getClass([q[0] UTF8String]), @"sharedInstance") : nil;
        NSString *out = @"(no instance)";
        if (obj) { @try { out = [[obj valueForKeyPath:q[1]] description] ?: @"nil"; } @catch (NSException *e) { out = [NSString stringWithFormat:@"exception %@", e.name]; } }
        DMLog([NSString stringWithFormat:@"[sget] %@ = %@", cmd, [out substringToIndex:MIN(out.length, (NSUInteger)600)]]);
    }
    else if ([cmd hasPrefix:@"engine_"]) {   // engine_<aerial|zetsu>: what picking it on our Settings > Window Engine page does with Choicy installed (tests; respring after)
        NSString *engine = [cmd substringFromIndex:7];
        NSDictionary *libs = @{@"aerial": @[@"Aerial"], @"milkyway": @[@"MilkyWay4", @"MilkyWay3SubModule"], @"zetsu": @[@"Zetsu"]};
        if (!libs[engine]) return;
        CFPreferencesSetValue(CFSTR("windowEngine"), (__bridge CFStringRef)engine, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSMutableArray *keep = [libs[engine] mutableCopy], *deny = [NSMutableArray array];
        for (NSString *e in libs) if (![e isEqualToString:engine]) for (NSString *l in libs[e]) {
            NSString *base = [@"/var/jb/usr/lib/TweakInject" stringByAppendingPathComponent:l];
            if (access([base stringByAppendingString:@".dylib"].UTF8String, F_OK) == 0 || access([base stringByAppendingString:@".disabled"].UTF8String, F_OK) == 0) [deny addObject:l];
        }
        NSString *path = @"/var/jb/var/mobile/Library/Preferences/com.opa334.choicyprefs.plist";
        NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy] ?: [NSMutableDictionary new];
        NSMutableArray *global = [prefs[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]] ? [prefs[@"globalDeniedTweaks"] mutableCopy] : [NSMutableArray new];
        for (NSString *n in deny) if (![global containsObject:n]) [global addObject:n];
        for (NSString *n in keep) [global removeObject:n];
        prefs[@"globalDeniedTweaks"] = global;
        NSMutableDictionary *apps = [prefs[@"appSettings"] isKindOfClass:[NSDictionary class]] ? [prefs[@"appSettings"] mutableCopy] : nil;
        NSMutableDictionary *sb = [apps[@"com.apple.springboard"] isKindOfClass:[NSDictionary class]] ? [apps[@"com.apple.springboard"] mutableCopy] : nil;
        if ([sb[@"customTweakConfigurationEnabled"] boolValue]) {
            NSInteger mode = sb[@"allowDenyMode"] ? [sb[@"allowDenyMode"] integerValue] : 1;
            NSString *listKey = mode == 2 ? @"deniedTweaks" : @"allowedTweaks";
            NSMutableArray *list = [sb[listKey] isKindOfClass:[NSArray class]] ? [sb[listKey] mutableCopy] : [NSMutableArray new];
            NSArray *add = mode == 2 ? ([sb[@"overwriteGlobalTweakConfiguration"] boolValue] ? deny : @[]) : keep, *rem = mode == 2 ? keep : deny;
            for (NSString *n in add) if (![list containsObject:n]) [list addObject:n];
            for (NSString *n in rem) [list removeObject:n];
            sb[listKey] = list; apps[@"com.apple.springboard"] = sb; prefs[@"appSettings"] = apps;
        }
        BOOL ok = [prefs writeToFile:path atomically:YES];
        notify_post("com.opa334.choicyprefs/ReloadPrefs");
        DMLog([NSString stringWithFormat:@"[debug] engine %@ picked: Choicy denies %@ (written %d); respring to switch", engine, [deny componentsJoinedByString:@","], ok]);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"respringpend_"]) {   // respringpend_<n>: our Respring (as its button runs it, without the question) right after a preference write that is
        // NOT synchronized: respringPendTest = n is on disk after the restart only if the way SpringBoard quits lets a pending write through (1.7.4 item 6)
        CFPreferencesSetValue(CFSTR("respringPendTest"), (__bridge CFNumberRef)@([[cmd substringFromIndex:13] intValue]), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog([NSString stringWithFormat:@"[debug] respringPendTest = %d written, not synchronized: respring now", [[cmd substringFromIndex:13] intValue]]);
        DMRespringChecked();
    }
    else if ([cmd isEqualToString:@"icleanafter_respring"]) {   // Clean and Respring after a clean that freed 2 MB (4 files), with no iCleaner and nothing
        DMLog(@"[debug] iclean: Clean and Respring with a test answer");   // cleaned: the result kept, our respring, the result after it (1.8.8.1)
        DMFinderICleanRespring(@"ok freed=2\u00a0MB deleted=4 respring=0 test=1");
    }
#endif
    else if ([cmd hasPrefix:@"prefbool_"]) {   // prefbool_<domain>|<key>|<0|1>: write a boolean preference through cfprefsd the way a Settings switch does
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"|"];
        if (q.count == 3) {
            CFPreferencesSetValue((__bridge CFStringRef)q[1], [q[2] boolValue] ? kCFBooleanTrue : kCFBooleanFalse, (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[debug] %@ %@ = %d", q[0], q[1], [q[2] boolValue]]);
        }
    }
    else if ([cmd hasPrefix:@"prefstr_"]) {   // prefstr_<domain>|<key>|<text>: write a string preference through cfprefsd the way a Settings picker does
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"|"];
        if (q.count == 3) {
            CFPreferencesSetValue((__bridge CFStringRef)q[1], (__bridge CFStringRef)q[2], (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            notify_post([[q[0] stringByAppendingString:@"/prefsChanged"] UTF8String]);
            DMLog([NSString stringWithFormat:@"[debug] %@ %@ = %@", q[0], q[1], q[2]]);
        }
    }
    else if ([cmd isEqualToString:@"zkbmove"]) DMZetsuKeyboardOut(@"trigger");   // zkbmove: move a Zetsu window's keyboard host to the full-screen keyboard layer now
    else if ([cmd hasPrefix:@"mpdump_"]) {   // mpdump_<n>: ask MacPointer (in the sandboxed pointeruid, which cannot write files) for debug text n and pull it
        // over Darwin notification states, 512 bytes a page, into /tmp/macpointer.log. n: 1 = pointer classes, 2 = the live pointer view/layer tree.
        int n = [[cmd substringFromIndex:7] intValue];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            static int tCmd, tLen, tReq, tAck, tBuf[64]; static BOOL ready;
            if (!ready) { ready = YES; notify_register_check("com.besiktasliseba.macpointer.cmdarg", &tCmd); notify_register_check("com.besiktasliseba.macpointer.len", &tLen);
                notify_register_check("com.besiktasliseba.macpointer.pagereq", &tReq); notify_register_check("com.besiktasliseba.macpointer.pageack", &tAck);
                for (int i = 0; i < 64; i++) { char nm[64]; snprintf(nm, sizeof nm, "com.besiktasliseba.macpointer.buf.%d", i); notify_register_check(nm, &tBuf[i]); } }
            notify_set_state(tLen, 0); notify_set_state(tCmd, n); notify_post("com.besiktasliseba.macpointer.cmd");
            uint64_t len = 0; for (int w = 0; w < 100 && !len; w++) { usleep(20000); notify_get_state(tLen, &len); }
            NSMutableData *d = [NSMutableData data];
            for (uint64_t page = 0; page * 512 < len; page++) {
                notify_set_state(tAck, 0); notify_set_state(tReq, page); notify_post("com.besiktasliseba.macpointer.page");
                uint64_t ack = 0; for (int w = 0; w < 200 && ack != page + 1; w++) { usleep(2000); notify_get_state(tAck, &ack); }
                if (ack != page + 1) break;
                for (int i = 0; i < 64 && d.length < len; i++) { uint64_t v = 0; notify_get_state(tBuf[i], &v); [d appendBytes:&v length:MIN((NSUInteger)8, (NSUInteger)(len - d.length))]; }
            }
            [d writeToFile:@"/tmp/macpointer.log" atomically:NO];
            DMLog([NSString stringWithFormat:@"[debug] mpdump %d: %lu of %llu bytes -> /tmp/macpointer.log", n, (unsigned long)d.length, len]);
        });
    }
    else if ([cmd hasPrefix:@"banner_"]) DMBannerDebug([cmd substringFromIndex:7]);   // banner_close / banner_options / banner_hover: that hover button of the banner on screen (real handlers)
    else if ([cmd hasPrefix:@"idlemesa_"]) {   // idlemesa_<s>: SpringBoard's own Home Screen half step on a scratch descriptor of <s> seconds (SpringBoard's timer untouched): what it makes of it now
        id factory = nil;   // (SpringBoard's own factory: an ivar of the coordinator, or of SpringBoard itself)
        for (id owner in @[DMCall(objc_getClass("SBIdleTimerGlobalCoordinator"), @"sharedInstance") ?: [NSNull null], [UIApplication sharedApplication]])
            for (Class c = [owner class]; c && !factory && owner != [NSNull null]; c = class_getSuperclass(c)) { unsigned n = 0; Ivar *iv = class_copyIvarList(c, &n);
                for (unsigned i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(iv[i]); if (t && t[0] == '@') { id v = object_getIvar(owner, iv[i]); if ([v isKindOfClass:objc_getClass("SBIdleTimerDescriptorFactory")]) { factory = v; break; } } }
                free(iv); }
        id desc = [objc_getClass("SBIdleTimerDescriptor") new];
        SEL step = NSSelectorFromString(@"updateIdleTimerSettingsForUnlockedWithMesa:");
        double asked = [[cmd substringFromIndex:9] doubleValue];
        if (!factory || ![factory respondsToSelector:step] || ![desc respondsToSelector:NSSelectorFromString(@"setTotalInterval:")]) { DMLog([NSString stringWithFormat:@"[idle] test: factory %@, descriptor %@: nothing run", factory ? @"found" : @"not found", desc ? @"made" : @"not made"]); return; }
        ((void (*)(id, SEL, double))objc_msgSend)(desc, NSSelectorFromString(@"setTotalInterval:"), asked);
        BOOL changed = ((BOOL (*)(id, SEL, id))objc_msgSend)(factory, step, desc);
        DMLog([NSString stringWithFormat:@"[idle] test: the Home Screen step on %.0f s -> %.0f s (changed %d); a window in front %d (hooked %d), Apple's half forced %d",
               asked, ((double (*)(id, SEL))objc_msgSend)(desc, @selector(totalInterval)), changed, gDMIdleWindowFront, gDMIdleWindowHooked, DMTestFlag("/tmp/msb-idlehalf")]);
    }
    else if ([cmd isEqualToString:@"idletimeout"]) {   // idletimeout: the Auto-Lock time SpringBoard's idle timer really uses (read-only; MacSettings' long Auto-Lock times)
        id coord = DMCall(objc_getClass("SBIdleTimerGlobalCoordinator"), @"sharedInstance");
        id mon = nil;
        for (Class c = [coord class]; c && !mon; c = class_getSuperclass(c)) { unsigned n = 0; Ivar *iv = class_copyIvarList(c, &n);
            for (unsigned i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(iv[i]); if (t && t[0] == '@') { id v = object_getIvar(coord, iv[i]); if ([v isKindOfClass:objc_getClass("SBIdleTimerGlobalStateMonitor")]) { mon = v; break; } } }
            free(iv); }
        id t = [mon respondsToSelector:@selector(autoLockTimeout)] ? ((id (*)(id, SEL))objc_msgSend)(mon, @selector(autoLockTimeout)) : nil;   // (an NSNumber of seconds)
        BOOL never = [mon respondsToSelector:NSSelectorFromString(@"dontLockEver")] ? ((BOOL (*)(id, SEL))objc_msgSend)(mon, NSSelectorFromString(@"dontLockEver")) : NO;
        // (and what the timer really counts now -- its descriptor --, with the Home Screen half's two inputs and our reading: 1.7.3 item 8)
        id timer = DMCall(coord, @"idleTimer"), desc = DMCall(DMCall(timer, @"sourceTimer") ?: timer, @"descriptor");
        double total = [desc respondsToSelector:@selector(totalInterval)] ? ((double (*)(id, SEL))objc_msgSend)(desc, @selector(totalInterval)) : NAN;
        double warn = [desc respondsToSelector:@selector(warnInterval)] ? ((double (*)(id, SEL))objc_msgSend)(desc, @selector(warnInterval)) : NAN;
        id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance"), bio = DMCall(objc_getClass("SBUIBiometricResource"), @"sharedInstance");
        DMLog([NSString stringWithFormat:@"[idle] coordinator %@ monitor %@: autoLockTimeout %@ s, dontLockEver %d; the timer counts total %.0f s, warn %.0f s; SpringBoard active %@, biometrics %@; a window in front %d (hooked %d)",
               coord ? @"yes" : @"no", mon ? @"yes" : @"no", t, never, total, warn, DMBoolStr(ws, @"isSpringBoardActive"), DMBoolStr(bio, @"hasBiometricAuthenticationCapabilityEnabled"), gDMIdleWindowFront, gDMIdleWindowHooked]);
    }
    else if ([cmd hasPrefix:@"mainhang_"]) {   // mainhang_<seconds>: SpringBoard's main thread sleeps (a stuck SpringBoard: the system watchdog kills it after ~50 s) -- for a real watchdog report
        int secs = MAX(1, MIN(120, [[cmd substringFromIndex:9] intValue]));
        DMLog([NSString stringWithFormat:@"[hang] main thread sleeping %d s (test)", secs]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ sleep(secs); DMLog(@"[hang] main thread awake again"); });
    }
    else if ([cmd hasPrefix:@"vpnconfigtest_"]) {   // vpnconfigtest_<name part>: can SpringBoard change a VPN's Connect On Demand the way Settings does (NEConfigurationManager)? Loads the configurations, logs each VPN's name / on demand, and saves the one whose name contains <name part> back UNCHANGED (read-only test of the permission)
        NSString *want = [[cmd substringFromIndex:14] lowercaseString];
        Class cm = objc_getClass("NEConfigurationManager");
        id mgr = [cm respondsToSelector:@selector(sharedManager)] ? ((id (*)(id, SEL))objc_msgSend)(cm, @selector(sharedManager)) : nil;
        SEL load = NSSelectorFromString(@"loadConfigurationsWithCompletionQueue:handler:");
        DMLog([NSString stringWithFormat:@"[vpncfg] manager %@, load %d", mgr ? @"yes" : @"no", [mgr respondsToSelector:load]]);
        if ([mgr respondsToSelector:load]) ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, load, dispatch_get_main_queue(), ^(NSArray *configs, NSError *error) {
            DMLog([NSString stringWithFormat:@"[vpncfg] %lu configurations, error %@", (unsigned long)configs.count, error]);
            for (id c in configs) {
                id vpn = DMCall(c, @"VPN") ?: DMCall(c, @"appVPN");
                if (!vpn) continue;
                NSString *name = DMCall(c, @"name");
                BOOL od = [vpn respondsToSelector:NSSelectorFromString(@"isOnDemandEnabled")] && ((BOOL (*)(id, SEL))objc_msgSend)(vpn, NSSelectorFromString(@"isOnDemandEnabled"));
                DMLog([NSString stringWithFormat:@"[vpncfg] %@: %@ on demand %d", name, NSStringFromClass([vpn class]), od]);
                if (!want.length || ![name.lowercaseString containsString:want]) continue;
                SEL save = NSSelectorFromString(@"saveConfiguration:withCompletionQueue:handler:");
                if (![mgr respondsToSelector:save]) { DMLog(@"[vpncfg] no save method"); continue; }
                ((void (*)(id, SEL, id, id, id))objc_msgSend)(mgr, save, c, dispatch_get_main_queue(), ^(NSError *e) {
                    DMLog([NSString stringWithFormat:@"[vpncfg] save back unchanged: %@", e ? [NSString stringWithFormat:@"REFUSED (%@)", e] : @"ALLOWED"]);
                });
            }
        });
    }
    else if ([cmd isEqualToString:@"relaunchreq"]) {   // relaunchreq: a respring asked the way Control Center toggles and Settings ask (SBSRelaunchAction through FBSSystemService) -- the restart gate's test
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            Class actionClass = objc_getClass("SBSRelaunchAction"), serviceClass = objc_getClass("FBSSystemService");
            id action = actionClass ? ((id (*)(id, SEL, id, NSUInteger, id))objc_msgSend)(actionClass, NSSelectorFromString(@"actionWithReason:options:targetURL:"), @"RestartRenderServer", 4, nil) : nil;
            id service = serviceClass ? ((id (*)(id, SEL))objc_msgSend)(serviceClass, NSSelectorFromString(@"sharedService")) : nil;
            DMLog([NSString stringWithFormat:@"[vpnwarn] test: relaunch action %@ sent", action && service ? @"" : @"NOT"]);
            if (action && service) ((void (*)(id, SEL, id, id))objc_msgSend)(service, NSSelectorFromString(@"sendActions:withResult:"), [NSSet setWithObject:action], nil);
        });
    }
    else if ([cmd hasPrefix:@"vpnfake_"]) {   // vpnfake_<provider bundle id> / vpnfake_off: a VPN counts as connected through that tunnel provider (our icon, its menu, iOS's badge left out)
        NSString *provider = [cmd substringFromIndex:8];
        gVPNFakeProvider = [provider isEqualToString:@"off"] ? nil : provider;
        DMLog([NSString stringWithFormat:@"[vpn] test: %@", gVPNFakeProvider ? [@"connected through " stringByAppendingString:provider] : @"fake VPN off"]);
        DMRefreshVPNState();
    }
    else if ([cmd isEqualToString:@"trailtree"]) {   // trailtree: the status icons' container in every status bar copy: its shift and each icon view (class, frame, hidden, alpha), read-only
        for (UIView *fg in gCopies.allObjects) {
            UIView *trailing = objc_getAssociatedObject(fg, kTrailShiftKey);
            if (!trailing || !fg.window || fg.window.hidden) continue;
            NSMutableString *t = [NSMutableString stringWithFormat:@"[trailtree] fg %p width %.0f | trailing %@ frame %@ tx %.1f", fg, fg.bounds.size.width, NSStringFromClass([trailing class]), NSStringFromCGRect(trailing.frame), trailing.transform.tx];
            NSMutableArray *pending = [NSMutableArray arrayWithObject:@[trailing, @0]];
            while (pending.count) {
                NSArray *e = pending.lastObject; [pending removeLastObject];
                UIView *v = e[0]; int d = [e[1] intValue];
                if (v != trailing) [t appendFormat:@"\n  %*s%@ %@ in fg %@ hidden %d alpha %.2f", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGRect([v.superview convertRect:v.frame toView:fg]), v.hidden, v.alpha];
                if (d < 3) for (UIView *c in v.subviews.reverseObjectEnumerator) [pending addObject:@[c, @(d + 1)]];
            }
            DMLog(t);
        }
    }
    else if ([cmd hasPrefix:@"refs_"]) {   // refs_<hex address>: the heap blocks pointing at that object (class when an object) -- who keeps it alive (debug)
        uintptr_t a = (uintptr_t)strtoull([[cmd substringFromIndex:5] UTF8String], NULL, 16);
        if (a) DMLog([NSString stringWithFormat:@"[refs] 0x%lx is referenced from:%@", (unsigned long)a, DMRefsTo(a)]);
    }
    else if ([cmd isEqualToString:@"fsbar"]) {   // fsbar: the front full-screen app's scene view and every status bar copy -- their ancestors, which copy is inside it, and where (1.4.2 item 5, debug)
        NSString *fb = [DMFrontApp() bundleIdentifier];
        UIView *fsv = fb ? DMMSWFullScreenView(fb, NO) : nil;
        NSString *(^chain)(UIView *) = ^NSString *(UIView *v) {
            NSMutableArray *a = [NSMutableArray array];
            for (UIView *x = v; x && a.count < 40; x = x.superview) [a addObject:[NSString stringWithFormat:@"%@%@", NSStringFromClass([x class]), x.hidden ? @"(h)" : (x.alpha < 0.01 ? @"(a0)" : @"")]];
            return [a componentsJoinedByString:@" < "];
        };
        DMLog([NSString stringWithFormat:@"[fsbar] front %@ scene view %p %@ on screen %@: %@", fb ?: @"-", fsv, fsv ? NSStringFromCGRect(fsv.frame) : @"-",
            fsv ? NSStringFromCGRect([fsv convertRect:fsv.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace]) : @"-", fsv ? chain(fsv) : @"-"]);
        for (UIView *fg in gCopies.allObjects) {
            UIView *common = nil;
            for (UIView *x = fg; x && !common; x = x.superview) if (fsv && [fsv isDescendantOfView:x]) common = x;
            DMLog([NSString stringWithFormat:@"[fsbar] copy %p in %@: inside the scene view %d, common ancestor %@ %p, on screen %@, chain %@", fg, NSStringFromClass([fg.window class]),
                fsv ? [fg isDescendantOfView:fsv] : 0, common ? NSStringFromClass([common class]) : @"-", common,
                NSStringFromCGRect([fg convertRect:fg.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace]), chain(fg)]);
        }
    }
    else if ([cmd isEqualToString:@"barinfo"]) {   // barinfo: every status bar copy: its window, where it is on screen now (model and presentation), transforms (read-only)
        for (UIView *fg in gCopies.allObjects) {
            UIView *bar = fg.superview; CALayer *pl = bar.layer.presentationLayer;
            DMLog([NSString stringWithFormat:@"[barinfo] fg %p in %@ (level %.0f, hidden %d) screen %@ | bar %@ transform ty %.1f presentation ty %.1f pos %@ | windowHidden %d alpha %.2f", fg, NSStringFromClass([fg.window class]), fg.window.windowLevel, fg.window.hidden,
                NSStringFromCGRect([fg convertRect:fg.bounds toView:nil]), NSStringFromClass([bar class]), bar.transform.ty, pl ? CATransform3DGetAffineTransform(pl.transform).ty : -999, pl ? NSStringFromCGPoint(pl.position) : @"-", fg.window.hidden, fg.window.alpha]);
            if (!fg.window || DMTestFlag("/tmp/msb-barchain")) {   // a copy that is not in any window (or every copy, with the flag): where it hangs (ancestors, the view controller) -- to find who keeps it
                NSMutableString *chain = [NSMutableString string]; int n = 0;
                for (UIView *v = bar; v && n < 12; v = v.superview, n++) [chain appendFormat:@"%@%@", n ? @" < " : @"", NSStringFromClass([v class])];
                id vc = nil; @try { vc = ((id (*)(id, SEL))objc_msgSend)(bar, NSSelectorFromString(@"_viewControllerForAncestor")); } @catch (id e) {}
                DMLog([NSString stringWithFormat:@"[barinfo]   bar %p detached: %@ | controller %@ (parent %@) | bar retainCount-ish %lu", bar, chain, vc ? NSStringFromClass([vc class]) : @"-", [vc parentViewController] ? NSStringFromClass([[vc parentViewController] class]) : @"-", (unsigned long)CFGetRetainCount((__bridge CFTypeRef)bar)]);
            }
        }
    }
    else if ([cmd hasPrefix:@"ctxpresent_"]) {   // ctxpresent_<x>_<y>: the context menu of the view at that screen point opened at that point without a lift, the way a pointer's secondary click opens one (UIKit's -_presentMenuAtLocation:; debug, 1.7.5 item 5)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        CGPoint p = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
        UIView *hit = nil;
        NSArray *wins = [DMAllWindows() sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : (a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame); }];
        for (UIWindow *w in wins) {
            if (w.hidden || w.alpha < 0.01 || w.screen != [UIScreen mainScreen]) continue;
            UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:w.screen.coordinateSpace] withEvent:nil];
            if (h && h != w) { hit = h; break; }
        }
        UIContextMenuInteraction *cmi = nil;
        for (UIView *v = hit; v && !cmi; v = v.superview) for (id<UIInteraction> i in v.interactions) if ([(NSObject *)i isKindOfClass:[UIContextMenuInteraction class]]) { cmi = (UIContextMenuInteraction *)i; break; }
        SEL pres = NSSelectorFromString(@"_presentMenuAtLocation:");
        BOOL can = cmi && [cmi respondsToSelector:pres];
        DMLog([NSString stringWithFormat:@"[ctxpresent] %@ at %@ in %@: menu interaction %@ (%@)", NSStringFromClass([hit class]), NSStringFromCGPoint(p), NSStringFromClass([hit.window class]), cmi ? NSStringFromClass([cmi.view class]) : @"none", can ? @"opened" : @"no -_presentMenuAtLocation:"]);
        if (can) ((void (*)(id, SEL, CGPoint))objc_msgSend)(cmi, pres, [cmi.view convertPoint:p fromCoordinateSpace:cmi.view.window.screen.coordinateSpace]);
    }
    else if ([cmd isEqualToString:@"ctxtree"]) {   // ctxtree: the open context menu (Haptic Touch menu) in any window: compact tree with label fonts (read-only)
        UIView *menu = nil; UIWindow *inWin = nil;
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden) continue;
            NSMutableArray *st = [NSMutableArray arrayWithObject:w];
            while (st.count && !menu) { UIView *v = st.lastObject; [st removeLastObject]; if ([NSStringFromClass([v class]) isEqualToString:@"_UIContextMenuView"]) { menu = v; inWin = w; } [st addObjectsFromArray:v.subviews]; }
            if (menu) break;
        }
        DMLog([NSString stringWithFormat:@"[ctxtree] menu %@ in %@ (level %.0f)", menu ? NSStringFromCGRect([menu convertRect:menu.bounds toView:nil]) : @"none", NSStringFromClass([inWin class]), inWin.windowLevel]);
        __block void (^walk)(UIView *, int);
        void (^w2)(UIView *, int) = ^(UIView *v, int d) {
            NSString *extra = [v isKindOfClass:[UILabel class]] ? [NSString stringWithFormat:@" \"%@\" %@ %.1f", ((UILabel *)v).text, ((UILabel *)v).font.fontName, ((UILabel *)v).font.pointSize] : @"";
            if (d < 9) DMLog([NSString stringWithFormat:@"[ctxtree] %*s%@ %@ r%.1f a%.2f%@", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.layer.cornerRadius, v.alpha, extra]);
            if (d < 9 && ![v isKindOfClass:[UILabel class]]) for (UIView *c in v.subviews) walk(c, d + 1);
        };
        walk = w2;
        if (menu) walk(menu, 0);
        walk = nil;
    }
    else if ([cmd isEqualToString:@"alertgates"]) {   // alertgates: each gate of the engine warning / respring question (why an alert of ours is not showing; read-only)
        int lt = 0, bt = 0; uint64_t locked = 0, blank = 0;
        notify_register_check("com.apple.springboard.lockstate", &lt); notify_register_check("com.apple.springboard.hasBlankedScreen", &bt);
        if (lt) notify_get_state(lt, &locked);
        if (bt) notify_get_state(bt, &blank);
        id cs = MSBDAlertShared("SBCoverSheetPresentationManager");
        NSArray *acked = (__bridge_transfer NSArray *)CFPreferencesCopyValue(CFSTR("acknowledgedEngineWarnings"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSMutableString *libs = [NSMutableString string];
        for (NSString *lib in @[@"Aerial", @"Zetsu", @"MilkyWay4"]) { BOOL needed = NO; NSString *t = DMEngineWarningText(lib, @"", &needed); [libs appendFormat:@" %@ needed %d text %d;", lib, needed, t != nil]; }
        DMLog([NSString stringWithFormat:@"[alertgates] unlocked %d, lockstate %llu, blanked %llu, isUILocked %d, cover visible %d presented %d, busy %d, engine window %p, age %.1f s, acked %@,%@",
            DMScreenOnAndUnlocked(), locked, blank, MSBDAlertCallBool(MSBDAlertShared("SBLockScreenManager"), @"isUILocked"), MSBDAlertCallBool(cs, @"isVisible"), MSBDAlertCallBool(cs, @"isPresented"),
            MSBDAlertBusy(nil), gEngineWarningWindow, DMProcessAge(), acked, libs]);
    }
#if MSBD_EXT15
    else if ([cmd hasPrefix:@"ext15_"]) MSBExt15Command([cmd substringFromIndex:6], ^(NSString *line) { DMLog(line); });   // ext15_<cmd>: the iPadOS 15 TV desktop's probes and test drivers (Ext15Desktop.m)
#endif
    else if ([cmd isEqualToString:@"screens"]) {   // screens: every UIScreen (bounds, scale, orientation) and which windows (hidden ones too) live on each (read-only; external display)
        NSArray<UIScreen *> *all = [UIScreen screens];
        NSMutableString *out = [NSMutableString stringWithFormat:@"[screens] %lu screen(s); main %p", (unsigned long)all.count, [UIScreen mainScreen]];
        for (NSUInteger i = 0; i < all.count; i++) {
            UIScreen *sc = all[i];
            NSString *disp = nil; @try { disp = [[sc valueForKey:@"displayIdentity"] description]; } @catch (NSException *e) { disp = @"-"; }
            [out appendFormat:@"\n  screen %lu %p bounds %@ native %@ scale %.1f/%.1f coordinateSpace bounds %@ maxFPS %ld mirrored %p identity %@", (unsigned long)i, sc,
                NSStringFromCGRect(sc.bounds), NSStringFromCGRect(sc.nativeBounds), sc.scale, sc.nativeScale, NSStringFromCGRect(sc.fixedCoordinateSpace.bounds), (long)sc.maximumFramesPerSecond, sc.mirroredScreen, disp];
        }
        for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) {
            NSUInteger idx = [all indexOfObjectIdenticalTo:w.screen];
            UIWindowScene *ws = w.windowScene;
            [out appendFormat:@"\n  %@ screen %@ level %.0f hidden %d alpha %.2f frame %@ scene %@ %@ orient %ld", NSStringFromClass([w class]), idx == NSNotFound ? @"?" : @(idx), w.windowLevel, w.hidden, w.alpha,
                NSStringFromCGRect(w.frame), ws ? NSStringFromClass([ws class]) : @"-", ws.session.persistentIdentifier ?: @"", ws ? (long)ws.interfaceOrientation : 0L];
        }
        DMLog(out);
    }
    // ---- assistive features and Guided Access, for the device tests (1.3.7, audit M-3 / M-7; debug builds only, like every trigger) ----
    // axdump: every accessibility element of our UI on the screen (the visible status bar copies, an open menu or dialog, the Dock's Finder and
    //   Downloads icons, the desktop's icons, every set of traffic lights) with its label, value, hint, traits and screen frame;
    // axactivate_<label>: uses the element with that label as VoiceOver's double tap does; axescape: VoiceOver's escape gesture, asked of the open
    //   menu's first element and then of everything above it; axfocus: the element VoiceOver (or Switch Control) has in focus now;
    // axvo_<0|1> / axfka_<0|1>: VoiceOver / Full Keyboard Access on or off (the system settings themselves: put them back);
    // fakeguided_<0|1>: a Guided Access session played (MSBDGuidedAccessActive answers YES in debug builds, the change notification is posted).
    else if ([cmd isEqualToString:@"axdump"] || [cmd hasPrefix:@"axactivate_"] || [cmd isEqualToString:@"axescape"] || [cmd isEqualToString:@"axfocus"]) {
        NSMutableArray<UIView *> *found = [NSMutableArray array];
        NSMutableArray<NSString *> *where = [NSMutableArray array];
        __block void (^walk)(UIView *, NSString *, int);
        void (^walkBody)(UIView *, NSString *, int) = ^(UIView *v, NSString *w, int depth) {
            if (!v || v.hidden || v.alpha < 0.01 || v.accessibilityElementsHidden || depth > 14) return;
            if (v.isAccessibilityElement) { [found addObject:v]; [where addObject:w]; return; }
            for (UIView *sub in v.subviews) walk(sub, w, depth + 1);
        };
        walk = walkBody;
        for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) > 0.5) walk(fg, [NSString stringWithFormat:@"bar %@", NSStringFromClass([fg.window class])], 0);
        if (gOverlay) walk(gOverlay, @"menu", 0);
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:w];
            for (NSUInteger k = 0; k < q.count && k < 4000; k++) {
                UIView *x = q[k]; NSString *cn = NSStringFromClass([x class]);
                if (([cn isEqualToString:@"DMFinderIconView"] || [cn isEqualToString:@"DMDownloadsIconView"]) && !x.hidden) { [found addObject:x]; [where addObject:@"dock"]; continue; }
                if ([cn isEqualToString:@"DMDownloadsPanelView"]) { walk(x, @"downloads", 0); continue; }
                [q addObjectsFromArray:x.subviews];
            }
        }
        if (gDesktop && gDesktop.window && gDesktop.alpha > 0.01) walk(gDesktop, @"desktop", 0);
        if (gNativeLayer && !gNativeLayer.hidden) walk(gNativeLayer, @"native", 0);
        for (DMLightGroup *g in gLightGroups.allObjects) {
            UIView *c = g.container; if (!c.window || c.window.hidden) continue;
            NSMutableArray *names = [NSMutableArray array];
            for (UIView *dot in g.dots) { UIView *b = dot.superview; [names addObject:[NSString stringWithFormat:@"%@%@", b.accessibilityLabel ?: @"(none)", c.userInteractionEnabled ? @"" : @" (inert)"]]; }
            if (!names.count) continue;
            if ([cmd isEqualToString:@"axdump"]) DMLog([NSString stringWithFormat:@"[ax] lights in %@: %@", NSStringFromClass([c class]), [names componentsJoinedByString:@", "]]);
        }
        NSString *(^traits)(UIView *) = ^NSString *(UIView *v) {
            UIAccessibilityTraits t = v.accessibilityTraits; NSMutableArray *n = [NSMutableArray array];
            if (t & UIAccessibilityTraitButton) [n addObject:@"button"];
            if (t & UIAccessibilityTraitHeader) [n addObject:@"header"];
            if (t & UIAccessibilityTraitSelected) [n addObject:@"selected"];
            if (t & UIAccessibilityTraitNotEnabled) [n addObject:@"dimmed"];
            if (t & UIAccessibilityTraitStaticText) [n addObject:@"text"];
            if (t & UIAccessibilityTraitImage) [n addObject:@"image"];
            if (t & UIAccessibilityTraitAdjustable) [n addObject:@"adjustable"];
            return n.count ? [n componentsJoinedByString:@","] : @"-";
        };
        if ([cmd isEqualToString:@"axdump"]) {
            NSMutableString *out = [NSMutableString stringWithFormat:@"[ax] %lu elements%@", (unsigned long)found.count, DMAXRunning() ? @" (an assistive feature is running)" : @""];
            for (NSUInteger i = 0; i < found.count; i++) {
                UIView *v = found[i];
                [out appendFormat:@"\n  %@ | %@ | \"%@\" value \"%@\" hint \"%@\" [%@] %@%@", where[i], NSStringFromClass([v class]), v.accessibilityLabel ?: @"", DMStickyAXDumpValue(v) ?: v.accessibilityValue ?: @"", v.accessibilityHint ?: @"",
                    traits(v), NSStringFromCGRect(v.accessibilityFrame), v.accessibilityCustomActions.count ? [NSString stringWithFormat:@" actions %@", [[v.accessibilityCustomActions valueForKey:@"name"] componentsJoinedByString:@"/"]] : @""];
            }
            if (gOverlay) [out appendFormat:@"\n  menu modal %d, group \"%@\"", gOverlay.accessibilityViewIsModal, gOverlay.subviews.lastObject.accessibilityLabel ?: @""];
            DMLog(out);
        } else if ([cmd hasPrefix:@"axactivate_"]) {
            NSString *want = [cmd substringFromIndex:11];
            UIView *hit = nil; for (UIView *v in found) if ([v.accessibilityLabel isEqualToString:want]) { hit = v; break; }
            if (!hit) for (DMLightGroup *g in gLightGroups.allObjects) for (UIView *dot in g.dots) if (!hit && g.container.window && [dot.superview.accessibilityLabel isEqualToString:want]) hit = dot.superview;
            BOOL done = hit ? [hit accessibilityActivate] : NO;
            if (hit && !done && [hit isKindOfClass:[UIControl class]] && ((UIControl *)hit).enabled) { [(UIControl *)hit sendActionsForControlEvents:UIControlEventTouchUpInside]; done = YES; }   // (UIKit's own activation of a button: its action)
            DMLog([NSString stringWithFormat:@"[ax] activate \"%@\": %@", want, hit ? (done ? [NSString stringWithFormat:@"done (%@)", NSStringFromClass([hit class])] : @"refused") : @"no such element"]);
        } else if ([cmd isEqualToString:@"axescape"]) {
            UIView *start = nil; for (NSUInteger i = 0; i < found.count; i++) if ([where[i] isEqualToString:@"menu"] || [where[i] isEqualToString:@"downloads"]) { start = found[i]; break; }
            NSString *answered = @"nothing open";
            for (UIView *v = start; v; v = v.superview) if ([v accessibilityPerformEscape]) { answered = NSStringFromClass([v class]); break; }
            DMLog([NSString stringWithFormat:@"[ax] escape from %@: answered by %@", start ? NSStringFromClass([start class]) : @"-", answered]);
        } else {
            id f = UIAccessibilityFocusedElement(UIAccessibilityNotificationVoiceOverIdentifier) ?: UIAccessibilityFocusedElement(UIAccessibilityNotificationSwitchControlIdentifier);
            DMLog([NSString stringWithFormat:@"[ax] focus: %@ \"%@\"", f ? NSStringFromClass([f class]) : @"none", [f respondsToSelector:@selector(accessibilityLabel)] ? [f accessibilityLabel] : @""]);
        }
    }
    else if ([cmd hasPrefix:@"axvo_"] || [cmd hasPrefix:@"axfka_"]) {
        BOOL vo = [cmd hasPrefix:@"axvo_"];
        BOOL want = [[cmd substringFromIndex:vo ? 5 : 6] boolValue];
        void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
        void (*set)(BOOL) = ax ? (void (*)(BOOL))dlsym(ax, vo ? "_AXSVoiceOverTouchSetEnabled" : "_AXSFullKeyboardAccessSetEnabled") : NULL;
        Boolean (*get)(void) = ax ? (Boolean (*)(void))dlsym(ax, vo ? "_AXSVoiceOverTouchEnabled" : "_AXSFullKeyboardAccessEnabled") : NULL;
        if (set) set(want);
        DMLog([NSString stringWithFormat:@"[debug] %@ %@ (%@)", vo ? @"VoiceOver" : @"Full Keyboard Access", want ? @"on" : @"off", set ? (get ? (get() ? @"reads on" : @"reads off") : @"set") : @"no setter"]);
    }
    else if ([cmd hasPrefix:@"fakeguided_"]) {
        BOOL want = [[cmd substringFromIndex:11] boolValue];
        if (want) close(open("/tmp/msb-fake-guided", O_CREAT | O_WRONLY, 0644)); else unlink("/tmp/msb-fake-guided");
        [[NSNotificationCenter defaultCenter] postNotificationName:UIAccessibilityGuidedAccessStatusDidChangeNotification object:nil];
        DMLog([NSString stringWithFormat:@"[debug] Guided Access session played: %@ (answer now %d)", want ? @"on" : @"off", MSBDGuidedAccessActive()]);
    }
    else if ([cmd hasPrefix:@"axreducemotion_"]) {   // axreducemotion_<0|1>: Settings > Accessibility > Motion > Reduce Motion (the system setting itself, libAccessibility) -- for gesture tests; put it back
        void (*set)(BOOL) = (void (*)(BOOL))dlsym(RTLD_DEFAULT, "_AXSSetReduceMotionEnabled");
        BOOL (*get)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "_AXSReduceMotionEnabled");
        if (!set) { void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY); set = ax ? (void (*)(BOOL))dlsym(ax, "_AXSSetReduceMotionEnabled") : NULL; get = ax ? (BOOL (*)(void))dlsym(ax, "_AXSReduceMotionEnabled") : NULL; }
        BOOL want = [[cmd substringFromIndex:15] boolValue];
        if (set) set(want);
        DMLog([NSString stringWithFormat:@"[debug] Reduce Motion %@ (%@)", want ? @"on" : @"off", set ? (get ? (get() ? @"reads on" : @"reads off") : @"set") : @"no setter"]);
    }
    else if ([cmd isEqualToString:@"qlprobe"]) DMQuickLookProbe();   // qlprobe: PDFKit's visible part of each page in the Quick Look windows (Finder.h), read-only
    else if ([cmd isEqualToString:@"winlist"]) {   // winlist: every visible SpringBoard window (class, level, frame, alpha) and its root view controller (read-only)
        NSMutableString *out = [NSMutableString stringWithString:@"[winlist]"];
        for (UIWindow *w in DMAllWindows()) if (!w.hidden)
            [out appendFormat:@"\n  %@ level %.0f frame %@ alpha %.2f root %@ presented %@", NSStringFromClass([w class]), w.windowLevel, NSStringFromCGRect(w.frame), w.alpha, w.rootViewController ? NSStringFromClass([w.rootViewController class]) : @"-", w.rootViewController.presentedViewController ? NSStringFromClass([w.rootViewController.presentedViewController class]) : @"-"];
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"images_"]) {   // images_<substring>: loaded dylibs in SpringBoard whose path contains it (read-only)
        NSString *want = [cmd substringFromIndex:7]; NSMutableString *out = [NSMutableString stringWithFormat:@"[images] matching %@:", want];
        for (uint32_t i = 0; i < _dyld_image_count(); i++) { const char *n = _dyld_get_image_name(i); if (n && strcasestr(n, want.UTF8String)) [out appendFormat:@" %s", n]; }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"nstate_"]) {   // nstate_<name>: read a Darwin notification state (MacPointer in pointeruid reports through these)
        int tok = 0; uint64_t v = 0;
        if (notify_register_check([cmd substringFromIndex:7].UTF8String, &tok) == NOTIFY_STATUS_OK) { notify_get_state(tok, &v); notify_cancel(tok); }
        DMLog([NSString stringWithFormat:@"[debug] state %@ = %llu (0x%llx)", [cmd substringFromIndex:7], v, v]);
    }
    else if ([cmd hasPrefix:@"prefint_"]) {   // prefint_<domain>|<key>|<n|x.y|del>: write (or remove) a number preference through cfprefsd (tests; with a "." it is stored as a float, as a Settings slider does)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"|"];
        if (q.count == 3) {
            CFPreferencesSetValue((__bridge CFStringRef)q[1], [q[2] isEqualToString:@"del"] ? NULL : (__bridge CFNumberRef)([q[2] containsString:@"."] ? @([q[2] floatValue]) : @([q[2] integerValue])), (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[debug] %@ %@ = %@", q[0], q[1], q[2]]);
        }
    }
    else if ([cmd isEqualToString:@"ccsm"]) {   // ccsm: Control Center's Stage Manager button -- what its controller, its module and the setting say (debug, read-only)
        Class vcClass = objc_getClass("SBContinuousExposeModuleViewController");
        id sd = DMSwitcherDefaults();
        BOOL on = [sd respondsToSelector:NSSelectorFromString(@"chamoisWindowingEnabled")] ? ((BOOL (*)(id, SEL))objc_msgSend)(sd, NSSelectorFromString(@"chamoisWindowingEnabled")) : NO;
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                UIResponder *r = v.nextResponder;
                if (vcClass && [r isKindOfClass:vcClass]) {
                    UIViewController *vc = (UIViewController *)r;
                    BOOL sel = [vc respondsToSelector:NSSelectorFromString(@"isSelected")] ? ((BOOL (*)(id, SEL))objc_msgSend)(vc, NSSelectorFromString(@"isSelected")) : 9;
                    BOOL should = [vc respondsToSelector:NSSelectorFromString(@"_shouldShowToggleSelected")] ? ((BOOL (*)(id, SEL))objc_msgSend)(vc, NSSelectorFromString(@"_shouldShowToggleSelected")) : 9;
                    NSMutableArray *chain = [NSMutableArray array];
                    for (UIViewController *p = vc.parentViewController; p; p = p.parentViewController) {
                        NSString *d = NSStringFromClass([p class]);
                        if ([p respondsToSelector:NSSelectorFromString(@"contentModule")]) {
                            id m = ((id (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"contentModule"));
                            BOOL ms = [m respondsToSelector:NSSelectorFromString(@"isSelected")] ? ((BOOL (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"isSelected")) : 9;
                            d = [d stringByAppendingFormat:@"(module %@ selected %d)", NSStringFromClass([m class]), ms];
                        }
                        [chain addObject:d];
                    }
                    NSMutableArray *sub = [NSMutableArray array];
                    NSMutableArray *st2 = [NSMutableArray arrayWithObject:vc.view];
                    while (st2.count && sub.count < 30) {
                        UIView *u = st2.lastObject; [st2 removeLastObject]; [st2 addObjectsFromArray:u.subviews];
                        NSString *e = NSStringFromClass([u class]);
                        if ([u isKindOfClass:[UIControl class]]) e = [e stringByAppendingFormat:@"[sel %d]", ((UIControl *)u).selected];
                        [sub addObject:e];
                    }
                    DMLog([NSString stringWithFormat:@"[ccsm] setting %d; vc %@ selected %d shouldShowSelected %d; parents %@; views %@", on, NSStringFromClass([vc class]), sel, should,
                           [chain componentsJoinedByString:@" < "], [sub componentsJoinedByString:@" "]]);
                    continue;
                }
                [stack addObjectsFromArray:v.subviews];
            }
        }
    }
    else if ([cmd hasPrefix:@"prefplist_"]) {   // prefplist_<domain>|<key>|<plist file>: write the value stored under "value" in that file through cfprefsd (test clean-up: a list of dictionaries -- the Dock's recents -- put back exactly)
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"|"];
        NSDictionary *d = q.count == 3 ? [NSDictionary dictionaryWithContentsOfFile:q[2]] : nil;
        id v = d[@"value"];
        if (v) {
            CFPreferencesSetValue((__bridge CFStringRef)q[1], (__bridge CFPropertyListRef)v, (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        }
        DMLog([NSString stringWithFormat:@"[debug] prefplist %@ %@: %@", q.count > 0 ? q[0] : @"?", q.count > 1 ? q[1] : @"?", v ? [NSString stringWithFormat:@"written (%@)", NSStringFromClass([v class])] : @"no value in the file"]);
    }
    else if ([cmd hasPrefix:@"prefarray_"]) {   // prefarray_<domain>|<key>|<a,b,c>: write an array of strings through cfprefsd (tests: put a list such as goApps back exactly)
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"|"];
        if (q.count == 3) {
            NSArray *items = [q[2] length] ? [q[2] componentsSeparatedByString:@","] : @[];
            CFPreferencesSetValue((__bridge CFStringRef)q[1], (__bridge CFArrayRef)items, (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[debug] %@ %@ = %@", q[0], q[1], [items componentsJoinedByString:@", "]]);
        }
    }
    else if ([cmd isEqualToString:@"ptreffects"]) {   // ptreffects: whether our buttons and icons keep iPadOS's pointer effects now, and why (debug)
        int t = 0; uint64_t st = 0;
        if (notify_register_check(kMSBDMacPointerState, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &st); notify_cancel(t); }
        DMLog([NSString stringWithFormat:@"[ptreffects] iPadOS effects %d (MacPointer state %llu: 1 present, 2 standing down, 0 not said; kept %llu)", MSBDIPadPointerEffects(), st, MSBDMacPointerStateKept()]);
    }
    else if ([cmd hasPrefix:@"notifystate_"]) {   // notifystate_<name>|<value>: set a Darwin notification state and post the name (debug: e.g. GraveEscape's keyboard layout)
        NSArray *q = [[cmd substringFromIndex:12] componentsSeparatedByString:@"|"];
        int t = 0;
        if (q.count == 2 && notify_register_check([q[0] UTF8String], &t) == NOTIFY_STATUS_OK) {
            notify_set_state(t, strtoull([q[1] UTF8String], NULL, 0)); notify_post([q[0] UTF8String]); notify_cancel(t);
            DMLog([NSString stringWithFormat:@"[debug] notify state %@ = %@ (posted)", q[0], q[1]]);
        }
    }
    else if ([cmd hasPrefix:@"notify_"]) { notify_post([cmd substringFromIndex:7].UTF8String); DMLog([NSString stringWithFormat:@"[debug] posted %@", [cmd substringFromIndex:7]]); }   // notify_<name>: post that Darwin notification (what a Settings switch posts)
    else if ([cmd hasPrefix:@"prefdel_"]) {   // prefdel_<domain>|<key>: removes one stored setting (test clean-up: a test wrote it, the user never had it)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"|"];
        if (q.count == 2 && [q[0] length] && [q[1] length]) {
            CFPreferencesSetValue((__bridge CFStringRef)q[1], NULL, (__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize((__bridge CFStringRef)q[0], kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[debug] prefdel: %@ %@ removed", q[0], q[1]]);
        }
    }
    else if ([cmd hasPrefix:@"audiosim_"]) {   // audiosim_<bundle,bundle,...> | audiosim_off: pretend these apps are playing (single-source tests, debug)
        extern NSArray<NSString *> *gDMAudioSim;
        NSString *list = [cmd substringFromIndex:9];
        gDMAudioSim = [list isEqualToString:@"off"] ? nil : ([list isEqualToString:@"none"] ? @[] : [list componentsSeparatedByString:@","]);
        DMLog([NSString stringWithFormat:@"[debug] audiosim: %@", gDMAudioSim ?: @"off (the system's list)"]);
    }
    else if ([cmd hasPrefix:@"audioflag_"]) {   // audioflag_<0|1|none|off>: pretend the system's "audio is playing somewhere" flag says this (the Audio title's rule, debug)
        extern int gDMAudioFlagSim;
        NSString *f = [cmd substringFromIndex:10];
        gDMAudioFlagSim = [f isEqualToString:@"off"] ? -2 : [f isEqualToString:@"none"] ? -1 : [f intValue] ? 1 : 0;
        DMLog([NSString stringWithFormat:@"[debug] audioflag: %@", gDMAudioFlagSim == -2 ? @"off (the system's flag)" : gDMAudioFlagSim == -1 ? @"no answer" : gDMAudioFlagSim ? @"playing" : @"silent"]);
    }
    else if ([cmd hasPrefix:@"ringer_"]) {   // ringer_0 / ringer_1: the ringer unmuted / muted through SpringBoard's ringer control, as Control Center does (debug)
        BOOL want = [[cmd substringFromIndex:7] boolValue];
        SEL set = NSSelectorFromString(@"setRingerMuted:"), set4 = NSSelectorFromString(@"setRingerMuted:withFeedback:reason:clientType:");   // (17/18: only the second)
        DMReadRingerState();
        if ([gRingerControl respondsToSelector:set]) ((void (*)(id, SEL, BOOL))objc_msgSend)(gRingerControl, set, want);
        else if ([gRingerControl respondsToSelector:set4]) ((void (*)(id, SEL, BOOL, BOOL, id, unsigned int))objc_msgSend)(gRingerControl, set4, want, NO, @"MacStatusBar test", 0);
        DMLog([NSString stringWithFormat:@"[debug] ringer_%d (control %@)", want, gRingerControl ? @"found" : @"MISSING"]);
    }
    else if ([cmd isEqualToString:@"mutestate"]) {   // the mute icon in every status bar copy: shown or not, where, what colour (debug)
        DMReadRingerState();
        NSMutableString *out = [NSMutableString stringWithFormat:@"[mute] ringer muted %d, switch %d, Single Mute %@", gRingerMuted, gShowMuteIcon, MSBDOtherTweakDoing(kMSBDDupMuteIcon, YES) ? @"doing it" : @"no"];
        for (UIView *fg in gCopies.allObjects) {
            UIImageView *m = objc_getAssociatedObject(fg, kMuteIconKey);
            [out appendFormat:@"\n  %@ (window %@ hidden %d): icon %@", NSStringFromClass([fg.window class]), fg.window ? @"yes" : @"no", fg.window.hidden, m ? [NSString stringWithFormat:@"hidden %d frame %@ tint %@", m.hidden, NSStringFromCGRect(m.frame), m.tintColor] : @"none"];
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"audiomix_"]) {   // audiomix_0 / audiomix_1: Audio Mixing off / on, as the Audio menu's switch does (debug)
        BOOL on = [[cmd substringFromIndex:9] boolValue];
        CFPreferencesSetValue(CFSTR("mixAudio"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLoadPrefs();
        DMLog([NSString stringWithFormat:@"[audio] Audio Mixing switched %@ (debug)", on ? @"on" : @"off"]);
        DMAudioSingleSourceUpdate(gAudioPlayingBundleIDs, YES);
    }
    else if ([cmd hasPrefix:@"audiovol_"]) {   // audiovol_<bundle>_<0..1>: set that app's Audio-menu slider, as dragging it does (debug)
        NSString *rest = [cmd substringFromIndex:9]; NSRange u = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (u.location != NSNotFound) { NSString *bid = [rest substringToIndex:u.location]; float v = [[rest substringFromIndex:u.location + 1] floatValue];
            DMSetAudioVolumeAndNotify(bid, v, YES); DMLog([NSString stringWithFormat:@"[debug] audiovol %@ = %.2f", bid, v]); }
    }
    else if ([cmd hasPrefix:@"audiostate_"]) {   // audiostate_<bundle>: the multiplier MixAudio in that app would apply now (debug)
        NSString *bid = [cmd substringFromIndex:11];
        uint64_t st = 0; int t = DMAudioVolumeToken(bid); if (t) notify_get_state(t, &st);
        DMLog([NSString stringWithFormat:@"[debug] audiostate %@: %@ (saved slider %.2f, silenced %d, in a call %d, heard %@)", bid, st ? [NSString stringWithFormat:@"%.2f", (st - 1) / 1000000.0] : @"never set (1.00)", DMAudioVolumeForBundle(bid), DMAudioIsSourceMuted(bid), DMAudioInCall(bid), gDMAudioSource]);
    }
    else if ([cmd hasPrefix:@"ringvol"]) {   // ringvol / ringvol_<0..1>: read / set the ringer and alerts volume (system sounds play at it) -- keeps a test sound quiet (debug)
        id avsc = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
        SEL setSel = NSSelectorFromString(@"setVolumeTo:forCategory:"), getSel = NSSelectorFromString(@"getVolume:forCategory:");
        if (cmd.length > 8 && [avsc respondsToSelector:setSel]) ((BOOL (*)(id, SEL, float, id))objc_msgSend)(avsc, setSel, [[cmd substringFromIndex:8] floatValue], @"Ringtone");
        float vol = -1;
        if ([avsc respondsToSelector:getSel]) ((BOOL (*)(id, SEL, float *, id))objc_msgSend)(avsc, getSel, &vol, @"Ringtone");
        DMLog([NSString stringWithFormat:@"[debug] ringvol: ringer volume %.2f", vol]);
    }
    else if ([cmd hasPrefix:@"sysvol"]) {   // sysvol / sysvol_<0..1>: read / set the media volume (what the volume buttons change) -- keeps test audio quiet (debug)
        id avsc = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
        SEL setSel = NSSelectorFromString(@"setVolumeTo:forCategory:"), getSel = NSSelectorFromString(@"getVolume:forCategory:");
        if (cmd.length > 7 && [avsc respondsToSelector:setSel]) ((BOOL (*)(id, SEL, float, id))objc_msgSend)(avsc, setSel, [[cmd substringFromIndex:7] floatValue], @"Audio/Video");
        float vol = -1;
        if ([avsc respondsToSelector:getSel]) ((BOOL (*)(id, SEL, float *, id))objc_msgSend)(avsc, getSel, &vol, @"Audio/Video");
        DMLog([NSString stringWithFormat:@"[debug] sysvol: media volume %.2f", vol]);
    }
    else if ([cmd isEqualToString:@"nowplaying"] || [cmd hasPrefix:@"mrcmd_"]) {   // nowplaying: the system's Now Playing app (the Lock Screen / Control Center player) and whether it plays -- pid and bundle only, never the track; mrcmd_<n>: send MediaRemote command n to it as the Control Center player does (0 play, 1 pause, 2 toggle) (debug)
        static void *mr; if (!mr) mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        void (*getPid)(dispatch_queue_t, void (^)(int)) = mr ? (void (*)(dispatch_queue_t, void (^)(int)))dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationPID") : NULL;
        void (*getPlaying)(dispatch_queue_t, void (^)(Boolean)) = mr ? (void (*)(dispatch_queue_t, void (^)(Boolean)))dlsym(mr, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") : NULL;
        Boolean (*send)(uint32_t, CFDictionaryRef) = mr ? (Boolean (*)(uint32_t, CFDictionaryRef))dlsym(mr, "MRMediaRemoteSendCommand") : NULL;
        if (!getPid || !getPlaying || !send) { DMLog(@"[nowplaying] MediaRemote functions missing"); return; }
        if ([cmd hasPrefix:@"mrcmd_"]) { uint32_t c = (uint32_t)[[cmd substringFromIndex:6] intValue]; Boolean ok = send(c, NULL); DMLog([NSString stringWithFormat:@"[nowplaying] command %u sent: %d", c, ok]); return; }
        getPid(dispatch_get_main_queue(), ^(int pid) {
            getPlaying(dispatch_get_main_queue(), ^(Boolean playing) {
                NSString *bid = nil;
                SEL pidSel = NSSelectorFromString(@"pid");
                for (id process in (NSArray *)DMCall(DMCall(objc_getClass("FBProcessManager"), @"sharedInstance"), @"allApplicationProcesses"))
                    if ([process respondsToSelector:pidSel] && ((int (*)(id, SEL))objc_msgSend)(process, pidSel) == pid) bid = [DMCall(process, @"bundleIdentifier") description];
                char name[64] = {0}; if (pid > 0) proc_name(pid, name, sizeof name);
                id avsc = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
                id disp = [avsc respondsToSelector:NSSelectorFromString(@"attributeForKey:")] ? ((id (*)(id, SEL, id))objc_msgSend)(avsc, NSSelectorFromString(@"attributeForKey:"), @"AVSystemController_NowPlayingAppDisplayIDAttribute") : nil;
                DMLog([NSString stringWithFormat:@"[nowplaying] app pid %d (%s) %@, playing %d; audio controller says %@", pid, name, bid ?: @"-", playing, disp ?: @"-"]);
            });
        });
    }
    else if ([cmd isEqualToString:@"audiomenu"]) {   // audiomenu: open the status bar's Audio menu (MixAudio's per-app sliders)
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300) { fg = v; break; }
        UIButton *b = fg ? objc_getAssociatedObject(fg, kAudioButtonKey) : nil;
        DMLog([NSString stringWithFormat:@"[debug] audiomenu: button %@", b ? @"found" : @"missing (no Audio title showing)"]);
        if (b) DMOpenAudioMenu(b);
    }
    else if ([cmd isEqualToString:@"apple"]) {
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300) { fg = v; break; }
        UIButton *b = fg ? objc_getAssociatedObject(fg, kButtonKey) : nil;
        if (b) DMOpenMenu(b);
    }
    else if ([cmd hasPrefix:@"frames_"]) {   // frames_<count>_<interval ms>: save a burst of half-size screenshots to /tmp/msbframe-NN.png
        NSArray *parts = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        int count = [parts.firstObject intValue]; double gap = parts.count > 1 ? [parts[1] doubleValue] / 1000.0 : 0.15;
        for (int i = 0; i < count; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * gap * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
            UIWindow *host = DMStatusBarWindow();
            if (!snap || !host) return;
            [host addSubview:snap];
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 0.5;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:snap.bounds.size format:fmt];
            UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [snap drawViewHierarchyInRect:snap.bounds afterScreenUpdates:YES]; }];
            [snap removeFromSuperview];
            [UIImagePNGRepresentation(img) writeToFile:[NSString stringWithFormat:@"/tmp/msbframe-%02d.png", i] atomically:NO];
        });
    }
    else if ([cmd hasPrefix:@"flashwatch_"]) {   // flashwatch_<seconds>: log the screen's brightness ~30 times a second (a white flash on a dark app shows as a spike)
        DMWatchBrightness([[cmd substringFromIndex:11] doubleValue]);
    }
    else if ([cmd hasPrefix:@"whitewatch_"]) {   // whitewatch_<seconds>: log every big light-coloured view that appears on screen, per display frame
        DMWatchWhite([[cmd substringFromIndex:11] doubleValue]);
    }
    else if ([cmd hasPrefix:@"dockrec_"]) DMRecordDockRecents([[cmd substringFromIndex:8] doubleValue]);   // dockrec_<seconds>: the Dock's recents, per frame, on change
    else if ([cmd hasPrefix:@"arecord_"]) {   // arecord_<seconds>: log the on-screen (presentation) frame of every stage on each display frame
        DMRecordStages([[cmd substringFromIndex:8] doubleValue]);
    }
    else if ([cmd hasPrefix:@"tvdocktap_"]) {   // tvdocktap_<bundle>: tap that app's icon in a Dock on another display (the TV) through the icon's own tap handler (debug; 1.8.6 TV rows)
        NSString *bid = [cmd substringFromIndex:10];
        UIView *hit = nil;
        for (UIWindow *w in DMAllWindows()) {
            if (!w.screen || w.screen == [UIScreen mainScreen] || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count && !hit) {
                UIView *v = todo.lastObject; [todo removeLastObject];
                if ([NSStringFromClass([v class]) isEqualToString:@"SBIconView"] && [DMIconViewApp(v) isEqual:bid] && !v.hidden) { hit = v; break; }
                [todo addObjectsFromArray:v.subviews];
            }
            if (hit) break;
        }
        SEL mods = NSSelectorFromString(@"_handleTapWithModifierFlags:"), plain = NSSelectorFromString(@"_handleTap");
        DMLog([NSString stringWithFormat:@"[tvdocktap] %@: icon %@ on %@", bid, hit ? @"found" : @"NOT found", hit ? NSStringFromCGRect(hit.window.screen.bounds) : @"-"]);
        if (hit && [hit respondsToSelector:mods]) ((void (*)(id, SEL, long long))objc_msgSend)(hit, mods, 0);
        else if (hit && [hit respondsToSelector:plain]) ((void (*)(id, SEL))objc_msgSend)(hit, plain);
    }
    else if ([cmd hasPrefix:@"tvhome_"]) {   // tvhome_<home|empty>[_<mode>]: the TV's desktop emptied by a transition on its own display (debug; 1.8.6 TV, the last window's close)
        NSArray *a = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        UIScreen *tv = nil; for (UIScreen *sc in [UIScreen screens]) if (sc != [UIScreen mainScreen]) tv = sc;
        gDMSMDisplayHomeMode = a.count > 1 ? [a[1] longLongValue] : 0;
        BOOL ok = tv ? DMSMRequestDisplayHome(DMSMIdentityOfScreen(tv), @"tvhome trigger", [a.firstObject isEqualToString:@"empty"]) : NO;
        gDMSMDisplayHomeMode = 0;
        DMLog([NSString stringWithFormat:@"[tvhome] %@: %@", [cmd substringFromIndex:7], tv ? (ok ? @"asked" : @"NOT asked") : @"no TV"]);
    }
    else if ([cmd hasPrefix:@"tvlib_"]) {   // tvlib_<open|state>: another display's (the TV's) App Library shown through its own presenter, or whether it is shown (debug; 1.8.6 row 39)
        SEL mlc = NSSelectorFromString(@"modalLibraryController"), lp = NSSelectorFromString(@"libraryPresenter");
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)sc).screen == [UIScreen mainScreen] || ![sc respondsToSelector:mlc]) continue;
            id ctrl = ((id (*)(id, SEL))objc_msgSend)(sc, mlc);
            id pr = [ctrl respondsToSelector:lp] ? ((id (*)(id, SEL))objc_msgSend)(ctrl, lp) : nil;
            SEL showing = NSSelectorFromString(@"isPresentingLibrary"), present = NSSelectorFromString(@"presentLibraryWithAnimation:completion:");
            BOOL shown = [pr respondsToSelector:showing] && ((BOOL (*)(id, SEL))objc_msgSend)(pr, showing);
            if ([[cmd substringFromIndex:6] isEqualToString:@"open"] && !shown && [pr respondsToSelector:present]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(pr, present, YES, nil);
            DMLog([NSString stringWithFormat:@"[tvlib] %@: scene on %@, controller %@, presenter %@, shown %d", [cmd substringFromIndex:6], NSStringFromCGRect(((UIWindowScene *)sc).screen.bounds), ctrl ? NSStringFromClass([ctrl class]) : @"none", pr ? NSStringFromClass([pr class]) : @"none", shown]);
        }
    }
    else if ([cmd hasPrefix:@"snapcheck_"]) {   // snapcheck_<bundle>_<dx>_<dy>: where that window's title-bar drop by (dx, dy) would snap (its screen's points; read-only, debug; 1.8.6 row 22)
        NSArray *a = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        NSString *key = nil;
        for (NSString *k in DMSMWindowKeys()) if (a.count >= 3 && [DMSMKeyBundle(k) isEqualToString:a[0]]) key = k;
        UIView *card = key ? DMSMCardFor(key) : nil;
        CGPoint at = CGPointZero;
        BOOL snapped = card && DMSMSnapMoveTarget(key, card, CGPointMake([a[1] doubleValue], [a[2] doubleValue]), &at);
        CGSize sz = (card.window.screen ?: [UIScreen mainScreen]).bounds.size;
        CGRect on = card ? [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull;
        DMLog([NSString stringWithFormat:@"[snapcheck] %@: card %@ on a %@ screen, drop by %@ %@ -> %@", a.firstObject, NSStringFromCGRect(on), NSStringFromCGSize(sz), a.count >= 3 ? a[1] : @"?", a.count >= 3 ? a[2] : @"?",
               snapped ? [NSString stringWithFormat:@"snapped, window middle at %.0f %.0f", at.x * sz.width, at.y * sz.height] : @"not snapped"]);
    }
    else if ([cmd hasPrefix:@"tvdel_"]) {   // tvdel_<bundle>: that app's window in a stage on another display taken out as the App Switcher closes one (debug; 1.8.6 TV, the last window's close)
        NSString *bid = [cmd substringFromIndex:6];
        id item = nil;
        for (id al in DMSMRecentStages()) {
            if (DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
            for (id it in DMSMStageItemsMap(al)) if ([DMSMKeyBundle(DMSMItemKey(it)) isEqualToString:bid]) item = it;
            if (item) break;
        }
        id coord = DMSMCoordinator(); SEL del = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
        BOOL done = NO;
        if (item && [coord respondsToSelector:del] && DMSMSigOK(coord, del, DMSMExpect(@encode(BOOL), @encode(id), NULL), "deleteAppLayoutForDisplayItem:")) done = ((BOOL (*)(id, SEL, id))objc_msgSend)(coord, del, item);
        DMLog([NSString stringWithFormat:@"[tvdel] %@: item %@, deleted %d", bid, item ? @"found" : @"NOT found", done]);
    }
    else if ([cmd isEqualToString:@"tvshot"]) DMCaptureExternalDisplay();   // tvshot: what the external display (TV) shows -> /tmp/macstatusbar-tv.png (half size)
    else if ([cmd isEqualToString:@"sbdiag"]) DMSBDiagFlush();   // sbdiag: write the status bar diagnostic record now (untested iPadOS, or debug with /tmp/msb-diag-test)
    else if ([cmd isEqualToString:@"rawshot"]) {   // the framebuffer as it really is (UIKit's own screen capture, native orientation) -> /tmp/macstatusbar-raw.png
        // (_UICreateScreenUIImage is a Create function: the caller owns the image. Called through a plain UIImage-returning pointer, ARC retained it
        //  once more and it was never freed -- about 15 MB of SpringBoard memory per capture (904 MB on the M1 after a test run, 30 Sep). Taken as a
        //  CF object and handed to ARC exactly once.)
        CFTypeRef (*grab)(void) = (CFTypeRef (*)(void))dlsym(RTLD_DEFAULT, "_UICreateScreenUIImage");
        BOOL ok = NO; CGSize sz = CGSizeZero; BOOL got = NO;
        @autoreleasepool {
            UIImage *img = grab ? (UIImage *)CFBridgingRelease(grab()) : nil;
            got = img != nil; if (img) sz = img.size;
            ok = img && [UIImagePNGRepresentation(img) writeToFile:@"/tmp/macstatusbar-raw.png" atomically:NO];
        }
        DMLog([NSString stringWithFormat:@"[debug] raw screen capture %@ (%@)", ok ? @"written" : @"FAILED", got ? NSStringFromCGSize(sz) : @"no image"]);
    }
    else if ([cmd isEqualToString:@"dylibs"]) {   // dylibs: every tweak library loaded into SpringBoard (read-only) -- which window engines really load
        NSMutableArray *names = [NSMutableArray array];
        for (uint32_t i = 0; i < _dyld_image_count(); i++) {
            const char *p = _dyld_get_image_name(i);
            if (p && (strstr(p, "DynamicLibraries") || strstr(p, "TweakInject"))) [names addObject:[@(p) lastPathComponent]];
        }
        DMLog([NSString stringWithFormat:@"[dylibs] %lu tweak libraries: %@", (unsigned long)names.count, [names componentsJoinedByString:@" "]]);
    }
    else if ([cmd hasPrefix:@"hooks_"]) {   // hooks_<library name part>: the Objective-C methods of other images' classes whose code lies in that loaded library -- its hooks (read-only)
        const char *want = [cmd substringFromIndex:6].UTF8String; uintptr_t lo = 0, hi = 0; const char *path = NULL;
        for (uint32_t i = 0; i < _dyld_image_count() && !lo; i++) {
            const char *p = _dyld_get_image_name(i); const struct mach_header_64 *h = (const struct mach_header_64 *)_dyld_get_image_header(i);
            if (!p || !h || !strstr(p, want) || h->magic != MH_MAGIC_64) continue;
            const struct load_command *lc = (const struct load_command *)(h + 1);
            for (uint32_t k = 0; k < h->ncmds; k++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize))
                if (lc->cmd == LC_SEGMENT_64 && !strcmp(((const struct segment_command_64 *)lc)->segname, "__TEXT")) {
                    const struct segment_command_64 *sg = (const struct segment_command_64 *)lc;
                    lo = (uintptr_t)sg->vmaddr + (uintptr_t)_dyld_get_image_vmaddr_slide(i); hi = lo + (uintptr_t)sg->vmsize; path = p;
                }
        }
        if (!lo) DMLog([NSString stringWithFormat:@"[hooks] no loaded library named like '%s'", want]);
        else {
            unsigned int nc = 0, no = 0; Class *cs = objc_copyClassList(&nc); const char **own = objc_copyClassNamesForImage(path, &no);
            NSMutableSet *mine = [NSMutableSet set]; for (unsigned int i = 0; i < no; i++) [mine addObject:@(own[i])];
            NSMutableArray *hooks = [NSMutableArray array];
            for (unsigned int i = 0; i < nc; i++) {
                if ([mine containsObject:@(class_getName(cs[i]))]) continue;   // (the library's own classes: its code, not hooks)
                for (int meta = 0; meta < 2; meta++) {
                    unsigned int mc = 0; Method *ms = class_copyMethodList(meta ? object_getClass(cs[i]) : cs[i], &mc);
                    for (unsigned int j = 0; j < mc; j++) {
                        uintptr_t imp = (uintptr_t)ptrauth_strip((void *)method_getImplementation(ms[j]), ptrauth_key_function_pointer);
                        if (imp >= lo && imp < hi) [hooks addObject:[NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', class_getName(cs[i]), sel_getName(method_getName(ms[j]))]];
                    }
                    free(ms);
                }
            }
            free(cs); free(own);
            [hooks sortUsingSelector:@selector(compare:)];
            DMLog([NSString stringWithFormat:@"[hooks] %s: %lu method(s) of other classes run its code: %@", strrchr(path, '/') ? strrchr(path, '/') + 1 : path, (unsigned long)hooks.count, [hooks componentsJoinedByString:@" "]]);
        }
    }
    else if ([cmd isEqualToString:@"kbfocus"]) {   // kbfocus: which host shows the keyboard, every keyboard host with its owner, and SpringBoard's keyboard focus (read-only)
        NSMutableString *out = [NSMutableString stringWithString:@"[kbfocus]"];
        UIView *shown = DMKeyboardPresentingHost();
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) {
                    id owner = DMKeyboardHostOwningScene(v);
                    Ivar pi = class_getInstanceVariable([v class], "_isPaired"), ti = class_getInstanceVariable([v class], "_keyboardPreferredHostIdentity");
                    BOOL paired = pi ? *(BOOL *)((uint8_t *)(__bridge void *)v + ivar_getOffset(pi)) : NO;
                    id pref = ti ? object_getIvar(v, ti) : nil;
                    [out appendFormat:@"\n  host %p in %@ (level %.1f) owner %@ paired %d preferred %@%@", v, NSStringFromClass([w class]), w.windowLevel, [owner valueForKey:@"identifier"], paired, pref, v == shown ? @"  <-- SHOWS THE KEYBOARD" : @""];
                    continue;
                }
                if ([NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) continue;
                [stack addObjectsFromArray:v.subviews];
            }
        }
        id kfc = DMKeyboardFocusController();
        int pid = [kfc respondsToSelector:NSSelectorFromString(@"presentingKeyboardProcessIdentifier")] ? ((int (*)(id, SEL))objc_msgSend)(kfc, NSSelectorFromString(@"presentingKeyboardProcessIdentifier")) : -1;
        id ext = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc, @"externalSceneWithFocus") : nil;
        Ivar tsi = kfc ? class_getInstanceVariable([kfc class], "_targetSceneForKeyboardFocusDeferring") : NULL;
        id target = tsi ? object_getIvar(kfc, tsi) : nil;
        [out appendFormat:@"\n  focus: presenting keyboard pid %d, external scene with focus %@, deferring target scene %@", pid, [ext valueForKey:@"identifier"], [target valueForKey:@"identifier"]];
        @try { [out appendFormat:@"\n  controller: %@", [kfc description]]; } @catch (id e) {}
        {   // (the keyboard gate, DMKeyboardFocusBehindWindows: the apps it keeps from the keys, the active app, the apps it held back, its assertions)
            NSSet *behind = nil; NSString *active = nil;
            DMKBGateList(&behind, &active);
            os_unfair_lock_lock(&gKBGateLock);
            NSArray *held = [gKBHeldBack allObjects] ?: @[];
            os_unfair_lock_unlock(&gKBGateLock);
            [out appendFormat:@"\n  gate: behind %@, active %@, held back %@, prevent-focus assertions %lu", behind.count ? [behind.allObjects componentsJoinedByString:@" "] : @"none",
                active ?: @"none", held.count ? [held componentsJoinedByString:@" "] : @"none", (unsigned long)gKBBehind.count];
        }
        for (NSString *b in @[@"com.apple.mobilenotes", @"com.apple.mobilesafari"]) { SBApplication *a = DMAppForBundle(b); [out appendFormat:@"\n  pid of %@ = %d", b, a ? ((int (*)(id, SEL))objc_msgSend)(DMCall(a, @"processState"), NSSelectorFromString(@"pid")) : -1]; }
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"kbapi"]) {   // kbapi: the keyboard gate's calls on this iPadOS -- each there or not, its type encoding and image (read-only; 1.7.4 item 2)
        NSMutableString *out = [NSMutableString stringWithFormat:@"[kbapi] iPadOS %@, focus controller %@, arbiter seen %@", [[NSProcessInfo processInfo] operatingSystemVersionString],
            NSStringFromClass([DMKeyboardFocusController() class]), gKBArbiter ? NSStringFromClass([gKBArbiter class]) : @"not yet"];
        Class kfcClass = [DMKeyboardFocusController() class], arb = objc_getClass("_UIKeyboardArbiter"), handle = objc_getClass("_UIKeyboardArbiterClientHandle");
        struct { Class c; const char *sel; } rows[] = {
            { kfcClass, "userFocusRequestForScene:reason:" }, { kfcClass, "userFocusRequestForScene:reason:completion:" }, { kfcClass, "preventFocusForSceneWithIdentityToken:reason:" },
            { kfcClass, "externalSceneWithFocus" }, { kfcClass, "presentingKeyboardProcessIdentifier" }, { kfcClass, "lockFocusToSpringBoardWindowScene:forReason:" },
            { kfcClass, "lockFocusToSpringBoardForReason:" }, { kfcClass, "focusLockSpringBoardWindowScene:forReason:" },
            { arb, "handlerRequestedFocus:shouldStealKeyboard:" }, { arb, "updateKeyboardStatus:fromHandler:" }, { arb, "handlerForBundleID:" }, { arb, "handlerForPID:" },
            { arb, "presentingKeyboardProcessIdentifier" }, { arb, "_activeHandleForFocusEvaluation" },
            { handle, "active" }, { handle, "wantedState" }, { handle, "bundleIdentifier" }, { handle, "processIdentifier" },
        };
        for (size_t i = 0; i < sizeof rows / sizeof rows[0]; i++) {
            Method m = rows[i].c ? class_getInstanceMethod(rows[i].c, sel_registerName(rows[i].sel)) : NULL;
            Dl_info di = {0}; IMP imp = m ? method_getImplementation(m) : NULL;
            if (imp) dladdr(ptrauth_strip((const void *)imp, ptrauth_key_function_pointer), &di);
            [out appendFormat:@"\n  %@ %s: %s%s%s", rows[i].c ? NSStringFromClass(rows[i].c) : @"(no class)", rows[i].sel, m ? method_getTypeEncoding(m) : "NOT THERE",
                di.dli_fname ? " in " : "", di.dli_fname ? strrchr(di.dli_fname, '/') + 1 : ""];
        }
        Ivar q = arb ? class_getInstanceVariable(arb, "_queue") : NULL;
        [out appendFormat:@"\n  _UIKeyboardArbiter _queue: %s", q ? ivar_getTypeEncoding(q) : "NOT THERE"];
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"kbrefocus_"]) {   // kbrefocus_<bundle>: ask SpringBoard to give keyboard focus to that app's scene (what a tap in it does)
        id scene = DMSceneForBundle([cmd substringFromIndex:10]);
        id kfc = DMKeyboardFocusController();
        SEL sel = NSSelectorFromString(@"userFocusRequestForScene:reason:");
        if (scene && [kfc respondsToSelector:sel]) ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, sel, scene, @"MacStatusBar debug");
        DMLog([NSString stringWithFormat:@"[kbfocus] focus requested for %@ (scene %@)", [cmd substringFromIndex:10], [scene valueForKey:@"identifier"]]);
    }
    else if ([cmd isEqualToString:@"kbscenes"]) {   // kbscenes: which scenes Aerial's keyboard host is bound to, and every keyboard scene SpringBoard has (read-only)
        NSMutableString *out = [NSMutableString stringWithString:@"[kbscenes]"];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
            for (UIView *v in w.subviews) {
                if (![NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) continue;
                for (NSString *n in @[@"_owningScene", @"_keyboardScene"]) {
                    Ivar iv = class_getInstanceVariable([v class], n.UTF8String);
                    id val = iv ? object_getIvar(v, iv) : nil;
                    id client = nil; @try { client = [val valueForKey:@"clientProcess"]; } @catch (id e) {}
                    [out appendFormat:@"\n  host %@ = %@ client %@", n, val ? [NSString stringWithFormat:@"%p %@", val, [val valueForKey:@"identifier"]] : @"nil", client];
                }
            }
        }
        id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        id all = nil; @try { all = [mgr valueForKey:@"scenes"]; } @catch (id e) {}
        if ([all respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)])
            for (id sc in all) {
                NSString *ident = nil; @try { ident = [sc valueForKey:@"identifier"]; } @catch (id e) {}
                if (![ident.lowercaseString containsString:@"keyboard"]) continue;
                id client = nil; @try { client = [sc valueForKey:@"clientProcess"]; } @catch (id e) {}
                [out appendFormat:@"\n  scene %p %@ client %@", sc, ident, client];
            }
        else [out appendFormat:@"\n  (no scene list: %@)", NSStringFromClass([all class])];
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"kblayers"]) {   // kblayers: the layer tree inside Aerial's keyboard window (class, frame, hidden, and the hosted context id of CALayerHosts), read-only
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
            NSMutableString *out = [NSMutableString stringWithString:@"[kblayers]"];
            __block void (^walk)(CALayer *, int) = nil;
            void (^walker)(CALayer *, int) = ^(CALayer *l, int d) {
                NSString *extra = @"";
                if ([l respondsToSelector:NSSelectorFromString(@"contextId")]) extra = [NSString stringWithFormat:@" contextId %u", ((unsigned int (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"contextId"))];
                [out appendFormat:@"\n%*s%@ %@ hidden %d opacity %.2f sublayers %lu%@", d * 2, "", NSStringFromClass([l class]), NSStringFromCGRect(l.frame), l.hidden, l.opacity, (unsigned long)l.sublayers.count, extra];
                if (d < 8) for (CALayer *c in l.sublayers) walk(c, d + 1);
            };
            walk = walker;
            walker(w.layer, 0);
            DMLog(out);
        }
    }
    else if ([cmd isEqualToString:@"thermal"]) {   // thermal: the device's thermal state (0 nominal, 1 fair, 2 serious, 3 critical) and battery temperature, read-only
        long state = (long)[NSProcessInfo processInfo].thermalState;
        double tempC = -1;
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        if (iokit) {
            CFMutableDictionaryRef (*matching)(const char *) = (CFMutableDictionaryRef (*)(const char *))dlsym(iokit, "IOServiceMatching");
            unsigned int (*getService)(unsigned int, CFDictionaryRef) = (unsigned int (*)(unsigned int, CFDictionaryRef))dlsym(iokit, "IOServiceGetMatchingService");
            CFTypeRef (*getProp)(unsigned int, CFStringRef, CFAllocatorRef, unsigned int) = (CFTypeRef (*)(unsigned int, CFStringRef, CFAllocatorRef, unsigned int))dlsym(iokit, "IORegistryEntryCreateCFProperty");
            int (*release)(unsigned int) = (int (*)(unsigned int))dlsym(iokit, "IOObjectRelease");
            if (matching && getService && getProp && release) {
                unsigned int svc = getService(0, matching("AppleSmartBattery"));   // (the matching dictionary is consumed)
                if (svc) {
                    CFTypeRef t = getProp(svc, CFSTR("Temperature"), kCFAllocatorDefault, 0);
                    if (t && CFGetTypeID(t) == CFNumberGetTypeID()) { int v = 0; CFNumberGetValue((CFNumberRef)t, kCFNumberIntType, &v); tempC = v / 100.0; }
                    if (t) CFRelease(t);
                    release(svc);
                }
            }
        }
        DMLog([NSString stringWithFormat:@"[thermal] state %ld (0 nominal, 1 fair, 2 serious, 3 critical), battery %.1f C, low power %d", state, tempC, [NSProcessInfo processInfo].isLowPowerModeEnabled]);
    }
    else if ([cmd isEqualToString:@"outsidetap"]) { extern void DMOutsideTouch(void); DMOutsideTouch(); }   // what a touch on the Home Screen / Dock outside the windows does
    else if ([cmd isEqualToString:@"a5resolve"]) {   // a5resolve: the Aerial 5 role resolver on the build that is loaded, as a dry run -- which roles it finds and which not (read-only; the integration is not switched on)
        NSMutableDictionary<NSString *, NSString *> *keepMap = gAerialSelMap; BOOL keepT = gAerialMinimizeTakesTransform;
        NSMutableArray<NSString *> *missing = [NSMutableArray array];
        BOOL ok = DMAerialResolveObfuscated(missing);
        NSMutableArray *pairs = [NSMutableArray array];
        if (ok) for (NSString *k in [gAerialSelMap.allKeys sortedArrayUsingSelector:@selector(compare:)]) [pairs addObject:[NSString stringWithFormat:@"%@=%@", k, gAerialSelMap[k]]];
        DMLog([NSString stringWithFormat:@"[a5resolve] image UUID %@ (tested label %@): %@%@", DMAerialImageUUID() ?: @"?", MSBDEngineBuildLabel(@"Aerial", DMAerialImageUUID() ?: @"") ?: @"none", ok ? @"every role resolved: " : @"NOT resolved, missing: ", ok ? [pairs componentsJoinedByString:@" "] : [missing componentsJoinedByString:@", "]]);
        if (ok) DMLog([NSString stringWithFormat:@"[a5resolve] minimize takes a transform: %d", gAerialMinimizeTakesTransform]);
        gAerialSelMap = keepMap; gAerialMinimizeTakesTransform = keepT;
    }
    else if ([cmd hasPrefix:@"imgdump_"]) {   // imgdump_<part of an image path>: every class of that loaded image, its superclass, methods (with type encodings) and ivars -> /tmp/msb-imgdump.txt (read-only: no message is sent to these classes)
        NSString *want = [cmd substringFromIndex:8];
        NSMutableString *o = [NSMutableString string];
        for (uint32_t i = 0; i < _dyld_image_count(); i++) {
            const char *p = _dyld_get_image_name(i);
            if (!p || !want.length || !strstr(p, want.UTF8String)) continue;
            unsigned int n = 0; const char **names = objc_copyClassNamesForImage(p, &n);
            [o appendFormat:@"image %s: %u classes\n", p, n];
            for (unsigned int c = 0; c < n; c++) {
                Class cls = objc_lookUpClass(names[c]);
                if (!cls) continue;
                Class sup = class_getSuperclass(cls);
                [o appendFormat:@"class %s : %s\n", names[c], sup ? class_getName(sup) : "-"];
                for (int meta = 0; meta < 2; meta++) {
                    Class k = meta ? object_getClass((id)cls) : cls;
                    unsigned int mc = 0; Method *ms = class_copyMethodList(k, &mc);
                    for (unsigned int m = 0; m < mc; m++) [o appendFormat:@"  %c%s %s\n", meta ? '+' : '-', sel_getName(method_getName(ms[m])), method_getTypeEncoding(ms[m]) ?: ""];
                    free(ms);
                }
                unsigned int ic = 0; Ivar *iv = class_copyIvarList(cls, &ic);
                for (unsigned int v = 0; v < ic; v++) [o appendFormat:@"  ivar %s %s\n", ivar_getName(iv[v]) ?: "?", ivar_getTypeEncoding(iv[v]) ?: ""];
                free(iv);
            }
            free(names);
        }
        BOOL wrote = [o writeToFile:@"/tmp/msb-imgdump.txt" atomically:YES encoding:NSUTF8StringEncoding error:nil];
        DMLog([NSString stringWithFormat:@"[imgdump] %@: %lu bytes written to /tmp/msb-imgdump.txt (%d)", want, (unsigned long)o.length, wrote]);
    }
    else if ([cmd isEqualToString:@"a5swallow"]) { unlink("/tmp/msb-a5-heldoff"); gA5PrefsState = 1; DMAerial5SwallowPrefs(@"a5swallow trigger"); }   // hold Aerial 5.0's settings now (as when it becomes our engine)
    else if ([cmd isEqualToString:@"a5giveback"]) {   // give the user's own back now (as when it stops being our engine) and leave them (flag /tmp/msb-a5-heldoff) until a5swallow or the next SpringBoard start
        int fd = open("/tmp/msb-a5-heldoff", O_CREAT | O_WRONLY, 0644); if (fd >= 0) close(fd);
        gA5PrefsState = 2; DMAerial5GiveBackPrefs(@"a5giveback trigger");
    }
    else if ([cmd hasPrefix:@"a5pref_"]) {   // a5pref_<key>_<int|del>: set (or remove) one of Aerial 5.0's own settings and tell it to reload -- for testing
        NSString *rest = [cmd substringFromIndex:7];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (us.location != NSNotFound) {
            NSString *key = [rest substringToIndex:us.location], *val = [rest substringFromIndex:us.location + 1];
            CFStringRef domain = CFSTR("jp.uzra.aerial");
            if ([val isEqualToString:@"del"]) CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, domain);
            else CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)@([val intValue]), domain);
            CFPreferencesAppSynchronize(domain);
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("jp.uzra.aerial/ReloadPrefs"), NULL, NULL, true);
            CFArrayRef keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            DMLog([NSString stringWithFormat:@"[a5pref] %@ = %@ (reload posted); keys now: %@", key, val, (__bridge_transfer NSArray *)keys]);
        }
    }
    else if ([cmd hasPrefix:@"a5drag_"]) {   // a5drag_<bundle>: the window's recognisers and the drag decision for sample points
        UIView *stage = DMStageForBundle([cmd substringFromIndex:7]);
        if (stage) {
            NSMutableString *out = [NSMutableString string];
            for (UIGestureRecognizer *g in stage.gestureRecognizers) [out appendFormat:@" %@(enabled %d state %ld delegate %@)", NSStringFromClass([g class]), g.enabled, (long)g.state, NSStringFromClass([g.delegate class])];
            UIView *inner = DMStageInnerView(stage);
            CGSize S = stage.bounds.size; CGFloat top = inner ? inner.frame.origin.y : 13.0;
            NSMutableString *dec = [NSMutableString string];
            for (NSValue *v in @[[NSValue valueWithCGPoint:CGPointMake(S.width / 2, top / 2)], [NSValue valueWithCGPoint:CGPointMake(30, top / 2)], [NSValue valueWithCGPoint:CGPointMake(S.width / 2, top + 20)], [NSValue valueWithCGPoint:CGPointMake(S.width / 2, S.height / 2)], [NSValue valueWithCGPoint:CGPointMake(S.width / 2, S.height - 8)], [NSValue valueWithCGPoint:CGPointMake(3, S.height / 2)]])
                [dec appendFormat:@" %@=%@", NSStringFromCGPoint(v.CGPointValue), DMA5DragAllowedAt(stage, v.CGPointValue) ? @"drag" : @"no-drag"];
            DMLog([NSString stringWithFormat:@"[a5drag] %@ recognisers:%@ | scroll mask %ld | decisions:%@", [cmd substringFromIndex:7], out, (long)DMA5AerialDrag(stage).allowedScrollTypesMask, dec]);
        }
    }
    else if ([cmd hasPrefix:@"a5layers_"]) {   // a5layers_<seconds>: every display frame, logged when it changes: Aerial's window (level, hidden, alpha), each stage (presentation frame, opacity, hidden), our cover, the front app and the scene settings of each window's app (debug: what shows during a green / close / turn)
        double secs = MAX(0.5, MIN(8.0, [[cmd substringFromIndex:9] doubleValue]));
        CFTimeInterval t0 = CACurrentMediaTime();
        __block NSString *last = nil; __block int n = 0;
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL {
            CFTimeInterval t = CACurrentMediaTime() - t0;
            NSMutableString *s = [NSMutableString string];
            UIWindow *aw = DMAerialWindow();
            if (aw) { CALayer *pl = aw.layer.presentationLayer ?: aw.layer; [s appendFormat:@"AW lvl %.1f hid %d a %.2f", aw.windowLevel, aw.hidden, pl.opacity]; }
            for (UIView *st in DMAerialStages()) {
                CALayer *pl = st.layer.presentationLayer ?: st.layer;
                CGRect f = pl.frame;
                [s appendFormat:@" | %@ %.0f,%.0f %.0fx%.0f a %.2f hid %d min %d", [DMStageBundle(st) componentsSeparatedByString:@"."].lastObject, f.origin.x, f.origin.y, f.size.width, f.size.height, pl.opacity, st.hidden, DMStageMinimized(st)];
                id scene = DMSceneForBundle(DMStageBundle(st));
                id set = nil; @try { set = [scene valueForKey:@"settings"]; } @catch (id e) {}
                if (set) {
                    CGRect sf = ((CGRect (*)(id, SEL))objc_msgSend)(set, NSSelectorFromString(@"frame"));
                    long so = [set respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(set, NSSelectorFromString(@"interfaceOrientation")) : -1;
                    [s appendFormat:@" scene %.0fx%.0f o%ld", sf.size.width, sf.size.height, so];
                }
            }
            if (gStageCover) { CALayer *cl = gStageCover.layer.presentationLayer ?: gStageCover.layer; [s appendFormat:@" | cover a %.2f in %@ %@", cl.opacity, NSStringFromClass([gStageCover.window class]), NSStringFromCGRect(gStageCover.frame)]; }
            { UIWindow *sbw = DMStatusBarWindow(); if (sbw) [s appendFormat:@" | SBW %.0fx%.0f rot %.2f o%ld", sbw.bounds.size.width, sbw.bounds.size.height, atan2(sbw.transform.b, sbw.transform.a), DMRealInterfaceOrientation()]; }
            [s appendFormat:@" | front %@", [[DMFrontApp() bundleIdentifier] componentsSeparatedByString:@"."].lastObject ?: @"-"];
            if (![s isEqualToString:last]) { last = [s copy]; if (n++ < 160) DMLog([NSString stringWithFormat:@"[a5layers] %.3f %@", t, s]); }
            if (t < secs) return YES;
            DMLog([NSString stringWithFormat:@"[a5layers] done (%d changes)", n]);
            return NO;
        };
        [bl start];
    }
    else if ([cmd hasPrefix:@"cpusample_"]) DMCPUSample(MAX(1.0, MIN(120.0, [[cmd substringFromIndex:10] doubleValue])));   // cpusample_<seconds>: CPU, RAM and the busiest processes every 0.5 s (debug)
    else if ([cmd isEqualToString:@"rootscenes"]) {   // rootscenes: every scene picture SpringBoard shows (_UIScenePresentationView): its window, scene, frame on the screen and whether it can be seen (debug, read-only)
        for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) {
            NSMutableArray *q = [NSMutableArray arrayWithObject:w]; int n = 0;
            while (q.count && n < 3000) {
                UIView *v = q.firstObject; [q removeObjectAtIndex:0]; n++;
                if ([NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) {
                    id sc = nil; for (NSString *k in @[@"scene", @"_scene"]) { @try { sc = [v valueForKey:k]; } @catch (id e) {} if (sc) break; }
                    NSString *sid = nil; @try { sid = [sc valueForKey:@"identifier"]; } @catch (id e) {}
                    CGFloat a = 1.0; BOOL hid = NO; for (UIView *u = v; u; u = u.superview) { a *= u.alpha; hid = hid || u.hidden; }
                    CGRect onScreen = [v convertRect:v.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
                    BOOL fg = NO; @try { fg = DMSettingsForeground([sc valueForKey:@"settings"]); } @catch (id e) {}
                    DMLog([NSString stringWithFormat:@"[rootscenes] %@ (level %.0f, hidden %d): scene %@ fg %d, on screen %@, opacity along the way %.2f, hidden on the way %d, superview %@", NSStringFromClass([w class]), w.windowLevel, w.hidden, sid ?: @"?", fg, NSStringFromCGRect(onScreen), a, hid, NSStringFromClass([v.superview class])]);
                }
                [q addObjectsFromArray:v.subviews];
            }
        }
    }
    else if ([cmd hasPrefix:@"stagescene_"]) {   // stagescene_<bundle>: the scene that app's window really hosts (walked from its views now), the one remembered on it, and every scene FrontBoard has for the app (debug, read-only)
        NSString *b = [cmd substringFromIndex:11];
        UIView *stage = DMStageForBundle(b);
        DMWeakScene *box = stage ? objc_getAssociatedObject(stage, kStageSceneKey) : nil;
        id hosted = nil;
        NSMutableArray *queue = stage ? [NSMutableArray arrayWithObject:stage] : [NSMutableArray array]; int seen = 0;
        while (queue.count && seen < 400 && !hosted) {
            UIView *v = queue.firstObject; [queue removeObjectAtIndex:0]; seen++;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn containsString:@"ScenePresentationView"] || [cn containsString:@"SceneHostView"] || [cn containsString:@"SceneLayerHost"])
                for (NSString *k in @[@"scene", @"_scene"]) { id sc = nil; @try { sc = [v valueForKey:k]; } @catch (id e) {} if (DMIsSceneOfBundle(sc, b)) { hosted = sc; break; } }
            [queue addObjectsFromArray:v.subviews];
        }
        id prop = nil; for (NSString *k in @[@"scene", @"_scene"]) { @try { id sc = [stage valueForKey:k]; if (DMIsSceneOfBundle(sc, b)) { prop = sc; break; } } @catch (id e) {} }
        DMLog([NSString stringWithFormat:@"[stagescene] %@: stage %p, property scene %@, hosted now %@, remembered %@, DMSceneForBundle %@", b, stage, prop ? DMShortSceneID(prop) : @"-", hosted ? DMShortSceneID(hosted) : @"-", box.scene ? DMShortSceneID(box.scene) : @"-", DMSceneForBundle(b) ? DMShortSceneID(DMSceneForBundle(b)) : @"-"]);
        // (the objects themselves: one stale scene object among them -- an app's scene made again while its window kept the old one -- shows as a
        //  different address here, with FrontBoard's own scene for that identifier; each with whether it is valid and in the foreground)
        NSString *(^obj)(id) = ^NSString *(id sc) {
            if (!sc) return @"-";
            BOOL valid = YES, fg = NO; @try { valid = [[sc valueForKey:@"valid"] boolValue]; } @catch (id e) {} @try { fg = [[[sc valueForKey:@"settings"] valueForKey:@"foreground"] boolValue]; } @catch (id e) {}
            return [NSString stringWithFormat:@"%p (valid %d fg %d)", sc, valid, fg];
        };
        NSString *sid = nil; @try { sid = [prop ?: hosted valueForKey:@"identifier"]; } @catch (id e) {}
        id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance"); SEL byID = NSSelectorFromString(@"sceneWithIdentifier:");
        id fb = sid.length && [mgr respondsToSelector:byID] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, sid) : nil;
        DMLog([NSString stringWithFormat:@"[stagescene] %@ objects: property %@, hosted %@, remembered %@, DMSceneForBundle %@, FrontBoard's %@", b, obj(prop), obj(hosted), obj(box.scene), obj(DMSceneForBundle(b)), obj(fb)]);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"a5picleak_"]) {   // a5picleak_<bundle>: test -- a corner drag's picture left open with no drag on that window (its end never reached
                                              // us): the pass before the next commit must end it (DMA5PictureCheck)
        UIView *st = DMStageForBundle([cmd substringFromIndex:10]);
        if (st) DMA5PictureLeakTest(st); else DMLog(@"[a5resize] a5picleak: no such window");
    }
#endif
    else if ([cmd hasPrefix:@"a5call_"]) {   // a5call_<bundle>|<selector>: call one of Aerial's real-named void methods without arguments on that window (5.1's closeStageWithAnimation, splitStageToLeftHalf, ...; debug study, never a scrambled one)
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"|"];
        UIView *stage = q.count == 2 ? DMStageForBundle(q[0]) : nil;
        SEL sel = q.count == 2 ? NSSelectorFromString(q[1]) : NULL;
        Method m = stage && sel ? class_getInstanceMethod([stage class], sel) : NULL;
        if (!m || [q[1] hasPrefix:@"Aerial_"] || ![DMA5Types(method_getTypeEncoding(m)) isEqualToString:@"v@:"]) { DMLog([NSString stringWithFormat:@"[a5call] %@: no stage, no such method, or not a real-named v@: method", cmd]); return; }
        DMLog([NSString stringWithFormat:@"[a5call] %@ on %@: frame before %@", q[1], q[0], NSStringFromCGRect(stage.frame)]);
        ((void (*)(id, SEL))objc_msgSend)(stage, sel);
        DMLog([NSString stringWithFormat:@"[a5call] %@ returned: frame now %@, in a window %d", q[1], NSStringFromCGRect(stage.frame), stage.window != nil]);
        __weak UIView *ws = stage;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *s = ws; DMLog([NSString stringWithFormat:@"[a5call] 1 s later: %@", s ? [NSString stringWithFormat:@"frame %@, in a window %d, hidden %d, alpha %.2f", NSStringFromCGRect(s.frame), s.window != nil, s.hidden, s.alpha] : @"the stage is gone"]); });
    }
    else if ([cmd hasPrefix:@"a5min_"]) {   // a5min_<bundle>: ask Aerial itself to minimize that window (its resolved minimize, identity transform), to test the chip catch
        UIView *stage = DMStageForBundle([cmd substringFromIndex:6]);
        SEL sel = DMAerialSel(@"minimizeStage");
        if (stage && gAerialMinimizeTakesTransform && [stage respondsToSelector:sel]) {
            DMLog([NSString stringWithFormat:@"[a5min] asking Aerial to minimize %@", [cmd substringFromIndex:6]]);
            ((void (*)(id, SEL, CGAffineTransform))objc_msgSend)(stage, sel, CGAffineTransformIdentity);
            DMLog(@"[a5min] Aerial's minimize returned");
        } else DMLog(@"[a5min] no stage or no resolved minimize");
    }
    else if ([cmd hasPrefix:@"a5state_"]) {   // a5state_<bundle>_<x>_<y>_<w>_<h>: write Aerial's remembered frame for the current screen shape (_landscapeFrame / _portraitFrame) -- experiment
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count < 5) return;
        UIView *stage = DMStageForBundle(q[0]);
        CGSize sc = [UIScreen mainScreen].bounds.size;
        BOOL land = sc.width > sc.height;
        Ivar fr = stage ? class_getInstanceVariable([stage class], land ? "_landscapeFrame" : "_portraitFrame") : NULL;
        Ivar has = stage ? class_getInstanceVariable([stage class], land ? "_hasLandscapeState" : "_hasPortraitState") : NULL;
        if (!fr || !has || strncmp(ivar_getTypeEncoding(fr), "{CGRect", 7) || ivar_getTypeEncoding(has)[0] != 'B') { DMLog(@"[a5state] ivars missing or of another type"); return; }
        CGRect *slot = (CGRect *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(fr));
        BOOL *hasSlot = (BOOL *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(has));
        CGRect was = *slot;
        *slot = CGRectMake([q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue], [q[4] doubleValue]); *hasSlot = YES;
        Ivar tr = q.count > 5 ? class_getInstanceVariable([stage class], land ? "_landscapeTransform" : "_portraitTransform") : NULL;   // [_<scale>]: the remembered transform too
        if (tr && !strncmp(ivar_getTypeEncoding(tr), "{CGAffineTransform", 18)) { CGFloat k = [q[5] doubleValue]; *(CGAffineTransform *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(tr)) = CGAffineTransformMakeScale(k, k); }
        DMLog([NSString stringWithFormat:@"[a5state] %@ %s %@ -> %@%@", q[0], land ? "_landscapeFrame" : "_portraitFrame", NSStringFromCGRect(was), NSStringFromCGRect(*slot), tr ? [NSString stringWithFormat:@" at scale %@", q[5]] : @""]);
    }
    else if ([cmd hasPrefix:@"a5allivars_"]) {   // a5allivars_<bundle>: every scalar / rect / object-class ivar of that stage (whole class chain up to UIView) -- read-only
        UIView *stage = DMStageForBundle([cmd substringFromIndex:11]);
        if (!stage) { DMLog(@"[a5allivars] no such window"); return; }
        NSMutableString *out = [NSMutableString stringWithFormat:@"[a5allivars] %@ %@:", [cmd substringFromIndex:11], NSStringFromCGRect(stage.frame)];
        for (Class c = [stage class]; c && c != [UIView class]; c = class_getSuperclass(c)) {
            unsigned n = 0; Ivar *ivs = class_copyIvarList(c, &n);
            for (unsigned i = 0; i < n; i++) {
                const char *t = ivar_getTypeEncoding(ivs[i]); if (!t) continue;
                uint8_t *p = (uint8_t *)(__bridge void *)stage + ivar_getOffset(ivs[i]);
                NSString *v = nil;
                if (t[0] == 'B' || t[0] == 'c' || t[0] == 'C') v = [NSString stringWithFormat:@"%d", *(uint8_t *)p];
                else if (t[0] == 'i' || t[0] == 'I') v = [NSString stringWithFormat:@"%d", *(int *)p];
                else if (t[0] == 'q' || t[0] == 'Q' || t[0] == 'l' || t[0] == 'L') v = [NSString stringWithFormat:@"%lld", *(long long *)p];
                else if (t[0] == 'd') v = [NSString stringWithFormat:@"%.2f", *(double *)p];
                else if (t[0] == 'f') v = [NSString stringWithFormat:@"%.2f", *(float *)p];
                else if (!strncmp(t, "{CGRect", 7)) v = NSStringFromCGRect(*(CGRect *)p);
                else if (!strncmp(t, "{CGSize", 7)) v = NSStringFromCGSize(*(CGSize *)p);
                else if (!strncmp(t, "{CGPoint", 8)) v = NSStringFromCGPoint(*(CGPoint *)p);
                else if (!strncmp(t, "{CGAffineTransform", 18)) v = NSStringFromCGAffineTransform(*(CGAffineTransform *)p);
                else if (t[0] == '{') v = [NSString stringWithFormat:@"<%s>", t];
                else if (t[0] == '@') { id o = object_getIvar(stage, ivs[i]); v = o ? ([o isKindOfClass:[NSNumber class]] || [o isKindOfClass:[NSValue class]] || [o isKindOfClass:[NSString class]] ? [o description] : NSStringFromClass([o class])) : @"nil"; }
                if (v) [out appendFormat:@" %s@%ld=%@", ivar_getName(ivs[i]), (long)ivar_getOffset(ivs[i]), v];
            }
            free(ivs);
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"a5holder_"]) {   // a5holder_<bundle>[_<ivar>_<0|1>]: the app holder's margins in that stage (+ lock/trim state, minus handle); with an ivar: EXPERIMENT, set that BOOL ivar, lay out again, measure after 0.4 s
        NSArray *parts = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        UIView *stage = DMStageForBundle(parts[0]);
        if (!stage) { DMLog(@"[a5holder] no such window"); return; }
        void (^measure)(NSString *) = ^(NSString *when) {
            UIView *in = DMStageInnerView(stage); CGSize S = stage.bounds.size; CGRect h = in.frame;
            UIView *minus = DMStageValue(stage, @[@"_minusHandle"]);
            NSMutableString *iv = [NSMutableString string];
            for (NSString *n in @[@"_lockMode", @"_trimMode", @"_isTrimmingActive", @"_externalFrameMode", @"_minusHandleSwipeMode"]) {
                Ivar v = class_getInstanceVariable([stage class], n.UTF8String);
                if (v) [iv appendFormat:@" %@=%d", n, *(BOOL *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(v))];
            }
            DMLog([NSString stringWithFormat:@"[a5holder] %@ %@: margins %.1f/%.1f/%.1f/%.1f (holder %@ transform %@, stage bounds %@ transform %@) minus handle %@ hidden %d alpha %.2f;%@", parts[0], when,
                   h.origin.y, h.origin.x, S.height - CGRectGetMaxY(h), S.width - CGRectGetMaxX(h), NSStringFromCGRect(h), NSStringFromCGAffineTransform(in.transform), NSStringFromCGSize(S), NSStringFromCGAffineTransform(stage.transform),
                   [minus isKindOfClass:[UIView class]] ? NSStringFromCGRect(minus.frame) : @"-", [minus isKindOfClass:[UIView class]] ? minus.hidden : -1, [minus isKindOfClass:[UIView class]] ? minus.alpha : -1.0, iv]);
        };
        measure(@"now");
        if (parts.count >= 3) {
            Ivar v = class_getInstanceVariable([stage class], [parts[1] hasPrefix:@"_"] ? [parts[1] UTF8String] : [[@"_" stringByAppendingString:parts[1]] UTF8String]);
            if (!v) { DMLog(@"[a5holder] no such ivar"); return; }
            *(BOOL *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(v)) = [parts[2] intValue] != 0;
            [stage setNeedsLayout]; [stage layoutIfNeeded];
            measure(@"right after");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ measure(@"0.4 s later"); });
        }
    }
    else if ([cmd hasPrefix:@"a5ivars_"]) {   // a5ivars_<bundle>: that window's BOOL/int ivars related to minimize and the bottom handle
        UIView *stage = DMStageForBundle([cmd substringFromIndex:8]);
        NSMutableString *out = [NSMutableString string];
        for (NSString *n in @[@"_isMinimized", @"_minusHandleSwipeMode", @"_minusHandleSwipeCloseOnUp", @"_lockMode", @"_trimMode"]) {
            Ivar iv = stage ? class_getInstanceVariable([stage class], n.UTF8String) : NULL;
            if (iv) [out appendFormat:@" %@=%d", n, *(BOOL *)((uint8_t *)(__bridge void *)stage + ivar_getOffset(iv))];
        }
        DMLog([NSString stringWithFormat:@"[a5ivars] %@:%@ frame %@ hidden %d", [cmd substringFromIndex:8], out, stage ? NSStringFromCGRect(stage.frame) : @"-", stage.hidden]);
    }
    else if ([cmd hasPrefix:@"a5strip_"]) {   // a5strip_<bundle>: what a touch in the middle of that window's title strip hits, and which pans would see it
        UIView *stage = DMStageForBundle([cmd substringFromIndex:8]);
        UIWindow *win = stage.window;
        if (stage && win) {
            UIView *inner = DMStageInnerView(stage);
            CGPoint p = [stage convertPoint:CGPointMake(stage.bounds.size.width / 2.0, (inner ? inner.frame.origin.y : 13.0) / 2.0) toView:win];
            UIView *hit = [win hitTest:p withEvent:nil];
            NSMutableString *recs = [NSMutableString string];
            for (UIView *v = hit; v; v = v.superview) for (UIGestureRecognizer *g in v.gestureRecognizers) if ([g isKindOfClass:[UIPanGestureRecognizer class]]) [recs appendFormat:@" %@@%@(enabled %d)", NSStringFromClass([g class]), NSStringFromClass([v class]), g.enabled];
            DMLog([NSString stringWithFormat:@"[a5strip] strip middle %@ hits %@ %@; pans on the way up:%@", NSStringFromCGPoint(p), NSStringFromClass([hit class]), hit.accessibilityIdentifier ?: @"", recs]);
        }
    }
    else if ([cmd hasPrefix:@"a5shots_"]) {   // a5shots_<bundle>: open it as an Aerial window and save half-size screenshots at set times after -> /tmp/a5shot-NN.png
        NSString *bundle = [cmd substringFromIndex:8];
        DMAerialTrigger(bundle, DMNewWindowFrame());
        NSArray *times = @[@0.1, @0.2, @0.3, @0.45, @0.6, @0.8, @1.0, @1.3, @1.7, @2.2, @3.0];
        CFTimeInterval t0 = CACurrentMediaTime();
        for (NSUInteger i = 0; i < times.count; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([times[i] doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
            UIWindow *host = DMStatusBarWindow();
            if (!snap || !host) return;
            [host addSubview:snap];
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 0.5;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:snap.bounds.size format:fmt];
            UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [snap drawViewHierarchyInRect:snap.bounds afterScreenUpdates:YES]; }];
            [snap removeFromSuperview];
            [UIImagePNGRepresentation(img) writeToFile:[NSString stringWithFormat:@"/tmp/a5shot-%02lu.png", (unsigned long)i] atomically:NO];
            DMLog([NSString stringWithFormat:@"[a5shots] %02lu taken at %.2f s", (unsigned long)i, CACurrentMediaTime() - t0]);
        });
    }
    else if ([cmd hasPrefix:@"a5hit_"] || [cmd hasPrefix:@"a5press_"]) {   // a5hit_<bundle>_<0|1|2>: what a touch on that window's light would hit (+ its screen point); a5press_ also presses it if it is ours
        BOOL press = [cmd hasPrefix:@"a5press_"];
        NSString *rest = [cmd substringFromIndex:press ? 8 : 6];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        NSString *bundle = us.location != NSNotFound ? [rest substringToIndex:us.location] : rest;
        NSInteger which = us.location != NSNotFound ? [[rest substringFromIndex:us.location + 1] integerValue] : 0;
        UIView *stage = DMStageForBundle(bundle);
        DMStageLights *lights = stage ? objc_getAssociatedObject(stage, kStageLightsKey) : nil;
        UIButton *button = nil; for (UIView *v in lights.subviews) if ([v isKindOfClass:[UIButton class]] && v.tag == which) button = (UIButton *)v;
        UIWindow *win = stage.window;
        if (!button || !win) DMLog([NSString stringWithFormat:@"[a5hit] %@: no stage/lights/button (stage %d lights %d)", bundle, stage != nil, lights != nil]);
        else {
            CGPoint c = CGPointMake(CGRectGetMidX(button.bounds), CGRectGetMidY(button.bounds));
            CGPoint inWin = [button convertPoint:c toView:win];
            CGPoint onScreen = [win convertPoint:inWin toCoordinateSpace:win.screen.coordinateSpace];
            UIView *hit = [win hitTest:inWin withEvent:nil];
            BOOL ours = hit == button || [hit isDescendantOfView:button];
            NSMutableString *recs = [NSMutableString string];
            for (UIView *v = hit; v; v = v.superview) for (UIGestureRecognizer *g in v.gestureRecognizers) [recs appendFormat:@" %@@%@(cancels %d)", NSStringFromClass([g class]), NSStringFromClass([v class]), g.cancelsTouchesInView];
            DMLog([NSString stringWithFormat:@"[a5hit] %@ light %ld: window point %@ screen point %@ hits %@ (ours %d) hidden %d; recognizers on the way up:%@", bundle, (long)which, NSStringFromCGPoint(inWin), NSStringFromCGPoint(onScreen), NSStringFromClass([hit class]), ours, lights.hidden, recs]);
            if (press && ours) [button sendActionsForControlEvents:UIControlEventTouchUpInside];
        }
    }
    else if ([cmd hasPrefix:@"alight_"]) {   // alight_<0|1|2>: press red / yellow / green on the top Aerial stage
        UIView *stage = DMTopStage();
        if (stage) DMStageLightAction(stage, [[cmd substringFromIndex:7] integerValue]); else DMLog(@"[aerial] no stage for the light");
    }
    else if ([cmd isEqualToString:@"a5corners"]) DMA5CornersInfo();   // a5corners: each Aerial 5 window's app corners -- the clip on its app's picture or our mask, and where the fill is (read-only)
    else if ([cmd isEqualToString:@"astages"]) {   // Aerial stages, back to front
        DMLog([NSString stringWithFormat:@"[aerial] AerialCore %d, window %@", objc_getClass("AerialCore") != nil, DMAerialWindow() ? NSStringFromCGRect(DMAerialWindow().frame) : @"none"]);
        for (UIView *s in DMAerialStages()) {
            NSMutableString *iv = [NSMutableString string];
            unsigned n = 0; Ivar *ivars = class_copyIvarList([s class], &n);
            for (unsigned i = 0; i < n; i++) { const char *ty = ivar_getTypeEncoding(ivars[i]); [iv appendFormat:@" %s:%s", ivar_getName(ivars[i]), ty ? ty : "?"]; }
            free(ivars);
            DMLog([NSString stringWithFormat:@"[aerial] stage %@ frame %@ hidden %d alpha %.2f minimized %d layer level %.1f", DMStageBundle(s), NSStringFromCGRect(s.frame), s.hidden, s.alpha, DMStageMinimized(s), DMAerialWindow().windowLevel]);
            static BOOL dumped = NO; if (!dumped) { dumped = YES; DMLog([NSString stringWithFormat:@"[aerial] AerialStage ivars:%@", iv]); }
        }
    }
    else if ([cmd hasPrefix:@"rmset_"]) {   // rmset_<0|1>: switch Settings > Accessibility > Motion > Reduce Motion (tests of the spring paths; give the user's value back afterwards)
        void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
        void (*set)(Boolean) = ax ? (void (*)(Boolean))dlsym(ax, "_AXSSetReduceMotionEnabled") : NULL;
        BOOL was = UIAccessibilityIsReduceMotionEnabled();
        if (set) set([[cmd substringFromIndex:6] intValue] != 0);
        DMLog([NSString stringWithFormat:@"[rmset] Reduce Motion was %d, asked %@ (%@)", was, [cmd substringFromIndex:6], set ? @"set" : @"_AXSSetReduceMotionEnabled not found"]);
    }
    else if ([cmd hasPrefix:@"a5tracenext_"]) {   // a5tracenext_<seconds>: like a5trace_, for the NEXT new Aerial 5.0 window, from the moment it is first seen
        DMInstallLayerTrace();
        gTraceNextSecs = MAX(0.5, [[cmd substringFromIndex:12] doubleValue]);
        DMLog([NSString stringWithFormat:@"[a5trace] armed: the next new window is traced for %.1f s", gTraceNextSecs]);
    }
    else if ([cmd hasPrefix:@"a5trace_"]) {   // a5trace_<bundle>_<seconds>: log the call stack of every position/bounds change of that stage's layer (see DMTraceLayerChange)
        NSString *rest = [cmd substringFromIndex:8];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (us.location == NSNotFound) return;
        UIView *stage = DMStageForBundle([rest substringToIndex:us.location]);
        if (!stage) { DMLog(@"[a5trace] no such window"); return; }
        DMInstallLayerTrace();
        gTraceLayer = stage.layer; gTraceCount = 0;
        gTraceUntil = CACurrentMediaTime() + [[rest substringFromIndex:us.location + 1] doubleValue];
        DMLog([NSString stringWithFormat:@"[a5trace] tracing %@ (%@) for %@ s", [rest substringToIndex:us.location], NSStringFromCGRect(stage.frame), [rest substringFromIndex:us.location + 1]]);
    }
    else if ([cmd hasPrefix:@"a5wintrace_"]) {   // a5wintrace_<seconds>: the same for Aerial's own window (AerialWindow: its turn, position and bounds), 1.8.1 item 7
        UIWindow *w = DMAerialWindow();
        if (!w) { DMLog(@"[a5trace] no Aerial window"); return; }
        DMInstallLayerTrace(); DMStackNamesPrepare();
        gTraceLayer = w.layer; gTraceCount = 0;
        gTraceUntil = CACurrentMediaTime() + [[cmd substringFromIndex:11] doubleValue];
        DMLog([NSString stringWithFormat:@"[a5trace] tracing %@ (transform %@, frame %@) for %@ s", NSStringFromClass([w class]), NSStringFromCGAffineTransform(w.transform), NSStringFromCGRect(w.frame), [cmd substringFromIndex:11]]);
    }
    else if ([cmd hasPrefix:@"smcardtrace_"]) {   // smcardtrace_<bundle>_<seconds>: the same for that window's card (its item container's layer) in iPadOS's App Switcher, with its animations (1.8.1 item 7)
        NSString *rest = [cmd substringFromIndex:12];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        UIView *card = us.location == NSNotFound ? nil : DMSMCardFor(DMSMDebugKey([rest substringToIndex:us.location]));
        if (!card) { DMLog(@"[a5trace] no such card"); return; }
        DMInstallLayerTrace(); DMStackNamesPrepare();
        gTraceLayer = card.layer; gTraceCount = 0;
        gTraceUntil = CACurrentMediaTime() + [[rest substringFromIndex:us.location + 1] doubleValue];
        DMLog([NSString stringWithFormat:@"[a5trace] tracing the card %p (%@, its layer %@, superview %@ animations %@) of %@ for %@ s", card, NSStringFromCGRect(card.frame), NSStringFromClass([card.layer class]), NSStringFromClass([card.superview class]), card.layer.animationKeys, [rest substringToIndex:us.location], [rest substringFromIndex:us.location + 1]]);
    }
    else if ([cmd hasPrefix:@"a5ident_"]) {   // a5ident_<bundle>: give that stage an identity transform again (repair after an experiment)
        UIView *stage = DMStageForBundle([cmd substringFromIndex:8]);
        if (stage) stage.transform = CGAffineTransformIdentity;
        DMLog([NSString stringWithFormat:@"[a5ident] %@ -> %@", [cmd substringFromIndex:8], stage ? NSStringFromCGRect(stage.frame) : @"no window"]);
    }
    else if ([cmd hasPrefix:@"a5setf_"]) {   // a5setf_<x>_<y>_<w>_<h>: set the top stage's frame with no animation and log where Aerial takes it (setter / layout / later) -- experiment
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        UIView *stage = q.count >= 5 ? DMStageForBundle(q[4]) : DMAerialStages().lastObject;   // optional 5th part: which app's window
        if (q.count < 4 || !stage) return;
        CGRect target = CGRectMake([q[0] doubleValue], [q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue]);
        DMLog([NSString stringWithFormat:@"[a5setf] %@ before %@ transform %@ | superview %@ bounds %@ transform %@ | window %@ bounds %@ transform %@", DMStageBundle(stage), NSStringFromCGRect(stage.frame), NSStringFromCGAffineTransform(stage.transform),
               NSStringFromClass([stage.superview class]), NSStringFromCGRect(stage.superview.bounds), NSStringFromCGAffineTransform(stage.superview.transform), NSStringFromClass([stage.window class]), NSStringFromCGRect(stage.window.bounds), NSStringFromCGAffineTransform(stage.window.transform)]);
        stage.frame = target;
        DMLog([NSString stringWithFormat:@"[a5setf] right after the setter: %@", NSStringFromCGRect(stage.frame)]);
        [stage.superview layoutIfNeeded];
        DMLog([NSString stringWithFormat:@"[a5setf] after a layout pass: %@", NSStringFromCGRect(stage.frame)]);
        for (NSNumber *t in @[@0.05, @0.3, @1.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[a5setf] +%.2f s: %@", t.doubleValue, NSStringFromCGRect(stage.frame)]);
        });
    }
    else if ([cmd hasPrefix:@"alayout_"]) {   // alayout_<x>_<y>_<w>_<h>: put the top Aerial stage there (experiment)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        UIView *stage = DMAerialStages().lastObject;
        if (q.count < 4 || !stage) { DMLog(@"[aerial] no stage or bad args"); }
        else {
            CGRect target = CGRectMake([q[0] doubleValue], [q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue]);
            NSString *bid = DMStageBundle(stage);
            DMLog([NSString stringWithFormat:@"[aerial] moving stage %@ from %@ to %@", bid, NSStringFromCGRect(stage.frame), NSStringFromCGRect(target)]);
            if ([stage respondsToSelector:DMAerialSel(@"_bringStageToFrontIfNeeded")]) ((void (*)(id, SEL))objc_msgSend)(stage, DMAerialSel(@"_bringStageToFrontIfNeeded"));
            [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:1.0 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{
                stage.frame = target;
                [stage layoutIfNeeded];
                if ([stage respondsToSelector:DMAerialSel(@"adjustContentScaleToHost")]) ((void (*)(id, SEL))objc_msgSend)(stage, DMAerialSel(@"adjustContentScaleToHost"));
            } completion:^(BOOL finished) { DMLog([NSString stringWithFormat:@"[aerial] stage frame now %@", NSStringFromCGRect(stage.frame)]); }];
        }
    }
    else if ([cmd hasPrefix:@"tapsysid_"]) {   // tapsysid_<hex sender>_<x>_<y>: tapsys_ with another sender ID (iOS 15 experiments)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count >= 3) { gSysTouchSenderOverride = strtoull([q[0] UTF8String], NULL, 16); DMSysTap(CGPointMake([q[1] doubleValue], [q[2] doubleValue])); }
    }
    else if ([cmd isEqualToString:@"hidkbmap"]) {   // hidkbmap: every keyboard service's StandardType and key remap pairs (GraveEscape's HID mapping; read-only)
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        CFArrayRef (*copyServices)(HIDClientRef2) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
        CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
        HIDClientRef2 c = create ? create(kCFAllocatorDefault) : NULL;
        CFArrayRef list = (c && copyServices) ? copyServices(c) : NULL;
        NSMutableString *out = [NSMutableString stringWithString:@"[hidkbmap]"];
        for (CFIndex i = 0; list && copyProp && i < CFArrayGetCount(list); i++) {
            void *svc = (void *)CFArrayGetValueAtIndex(list, i);
            NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
            if (page.intValue != 1 || usage.intValue != 6) continue;
            id product = CFBridgingRelease(copyProp(svc, CFSTR("Product"))), type = CFBridgingRelease(copyProp(svc, CFSTR("StandardType")));
            id pairs = CFBridgingRelease(copyProp(svc, CFSTR("HIDKeyboardModifierMappingPairs")));
            [out appendFormat:@"\n  %@: StandardType %@, pairs %@", product, type, [[pairs description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]];
        }
        if (list) CFRelease(list);
        if (c) CFRelease(c);
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"hidall"]) {   // hidall: every HID service (usage page/usage/product/transport/registry ID), to find the trackpad or mouse (read-only)
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        CFArrayRef (*copyServices)(HIDClientRef2) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
        CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
        CFTypeRef (*regID)(void *) = dlsym(iokit, "IOHIDServiceClientGetRegistryID");
        HIDClientRef2 c = create ? create(kCFAllocatorDefault) : NULL;
        CFArrayRef list = (c && copyServices) ? copyServices(c) : NULL;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[hidall] %ld services", list ? (long)CFArrayGetCount(list) : -1L];
        for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
            void *svc = (void *)CFArrayGetValueAtIndex(list, i);
            NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
            id product = CFBridgingRelease(copyProp(svc, CFSTR("Product"))), transport = CFBridgingRelease(copyProp(svc, CFSTR("Transport")));
            NSNumber *rid = regID ? (__bridge NSNumber *)regID(svc) : nil;
            [out appendFormat:@"\n  page %@ usage %@ product %@ transport %@ registry 0x%llx", page, usage, product, transport, rid.unsignedLongLongValue];
        }
        if (list) CFRelease(list);
        if (c) CFRelease(c);
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"ahinfo"]) DMAutoHideDebugInfo();   // ahinfo: the auto-hiding status bar's state and every bar copy it moves
    else if ([cmd hasPrefix:@"ptrfake_"]) {   // ptrfake_<x>_<y> | ptrfake_off: a stand-in pointer position for the auto-hiding status bar (screen points; debug)
        NSArray *a = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        gSBFakePointer = a.count >= 2 ? CGPointMake([a[0] doubleValue], [a[1] doubleValue]) : CGPointMake(-1, -1);
        DMLog([NSString stringWithFormat:@"[autohide] fake pointer %@", NSStringFromCGPoint(gSBFakePointer)]);
        DMAutoHideRefreshTimerIfStarted();   // (a stand-in pointer counts as attached: the tick runs with it, 1.9.3)
    }
    else if ([cmd isEqualToString:@"ptrpos"]) {   // ptrpos: backboardd's global pointer position (debug)
        id svc = DMCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
        CGPoint p = svc ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel_registerName("globalPointerPosition")) : CGPointZero;
        DMLog([NSString stringWithFormat:@"[ptrpos] %@ (service %p, orientation %ld)", NSStringFromCGPoint(p), svc, (long)DMRealInterfaceOrientation()]);
    }
    else if ([cmd hasPrefix:@"ptrseq_"]) {   // ptrseq_<dx>_<dy>_<count>_<senderhex>: <count> relative pointer events 16 ms apart (a steady push/move; debug)
        NSArray *a = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (a.count >= 4) {
            double dx = [a[0] doubleValue], dy = [a[1] doubleValue]; int count = MAX(1, MIN(200, [a[2] intValue]));
            NSString *sender = a[3];
            for (int i = 0; i < count; i++)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    DMRunTrigger([NSString stringWithFormat:@"ptrmove_%g_%g_%@", dx, dy, sender]);
                });
            DMLog([NSString stringWithFormat:@"[ptrseq] %d events of (%g, %g)", count, dx, dy]);
        }
    }
    else if ([cmd hasPrefix:@"scrollsys_"]) {   // scrollsys_<dx>_<dy>_<count>_<senderhex>[_wheel]: a two-finger scroll from that HID sender (began, <count> changes 16 ms apart, ended; _wheel: plain wheel steps, no phases) -- debug, 1.7.9 scroll turn
        NSArray *a = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        if (a.count >= 4) {
            void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
            static HIDClientRef2 client; if (!client) { HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate"); client = create ? create(kCFAllocatorDefault) : NULL; }
            void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t) = dlsym(iokit, "IOHIDEventCreateScrollEvent");
            void (*setSender)(void *, uint64_t) = dlsym(iokit, "IOHIDEventSetSenderID");
            void (*setPhase)(void *, uint32_t) = dlsym(iokit, "IOHIDEventSetPhase");
            void (*sysDispatch)(HIDClientRef2, void *) = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
            double dx = [a[0] doubleValue], dy = [a[1] doubleValue]; int count = MAX(1, MIN(120, [a[2] intValue]));
            uint64_t sender = strtoull([a[3] UTF8String], NULL, 16);
            BOOL wheel = [a.lastObject isEqualToString:@"wheel"];
            void (^send)(double, double, uint32_t) = ^(double x, double y, uint32_t phase) {
                void *ev = (mk && client && sysDispatch) ? mk(kCFAllocatorDefault, mach_absolute_time(), x, y, 0, 0) : NULL;
                if (!ev) return;
                if (setSender && sender) setSender(ev, sender);
                if (setPhase && phase) setPhase(ev, phase);
                sysDispatch(client, ev); CFRelease(ev);
            };
            int steps = wheel ? count : count + 2;
            for (int i = 0; i < steps; i++)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (wheel) send(dx, dy, 0);
                    else if (i == 0) send(0, 0, 1);              // (began)
                    else if (i == steps - 1) send(0, 0, 4);      // (ended)
                    else send(dx, dy, 2);                        // (changed)
                });
            DMLog([NSString stringWithFormat:@"[scrollsys] %d %@ of (%g, %g) from sender 0x%llx (%@)", count, wheel ? @"wheel steps" : @"changes", dx, dy, sender, mk ? @"sent" : @"IOHIDEventCreateScrollEvent missing"]);
        }
    }
    else if ([cmd isEqualToString:@"scrollturn"]) {   // scrollturn: the scroll turn's state -- the hook, our windows' own and told orientations, the containers' turns (read-only; 1.7.9)
        Method m = class_getInstanceMethod(objc_getClass("UIScrollEvent"), NSSelectorFromString(@"_convertDeltaFromHIDDeviceSpaceToSceneReferenceSpaceIfNeeded:"));
        SEL ov = NSSelectorFromString(@"_overriddenInterfaceOrientation"), wo = NSSelectorFromString(@"_windowInterfaceOrientation");
        NSMutableString *out = [NSMutableString stringWithFormat:@"[scrollturn] hook %@ (%s), own getters %p / %p; menu container turn -> %d, native -> %d; screen %@ orientation %ld",
            o_DMScrollDeltaToFixed ? @"in" : @"OUT", m ? method_getTypeEncoding(m) : "missing", gDMScrollTurnOwnOverridden, gDMScrollTurnOwnWindowOrient,
            atomic_load(&gDMMenuScrollTurn), atomic_load(&gDMNativeScrollTurn), NSStringFromCGSize([UIScreen mainScreen].bounds.size), DMRealInterfaceOrientation()];
        for (UIWindow *w in @[gMenuWindow ?: (id)[NSNull null], gNativeLayer ?: (id)[NSNull null]]) {
            if (![w isKindOfClass:[UIWindow class]]) { [out appendString:@"; (window not made)"]; continue; }
            Method mine = class_getInstanceMethod(object_getClass(w), ov);
            long (^ask)(SEL) = ^long(SEL s) { return [w respondsToSelector:s] ? ((long (*)(id, SEL))objc_msgSend)(w, s) : -1; };
            [out appendFormat:@"; %s bounds %@ hidden %d: overridden %ld window %ld interface %ld (answered by %@)", class_getName(object_getClass(w)), NSStringFromCGSize(w.bounds.size), w.hidden,
                ask(ov), ask(wo), ask(NSSelectorFromString(@"interfaceOrientation")),
                mine && method_getImplementation(mine) == (IMP)DMScrollTurnOverridden ? @"ours for a turned scroll" : @"UIKit's"];
        }
        DMLog(out);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"scrollsynth_"]) {   // scrollsynth_<dx>_<dy>[_flip]: a trackpad scroll's delta as UIKit turns it for the open Today panel's list, on a scroll event made here
                                                  // and sent nowhere -- once with UIKit's own turn, once with the scroll turn (debug, 1.7.9: injected scrolls are not routed by backboardd)
        NSArray *a = [[cmd substringFromIndex:12] componentsSeparatedByString:@"_"];
        UIScrollView *list = gTodayList; UIWindow *w = gMenuWindow;
        Class se = objc_getClass("UIScrollEvent"), da = objc_getClass("BKSHIDEventPointerAttributes"), tk = objc_getClass("BKSHIDEventDeferringToken");   // (the event's own attributes: pointer attributes, digitizer attributes' kind)
        void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        void (*setAttrs)(void *, id) = bks ? dlsym(bks, "BKSHIDEventSetAttributes") : NULL;
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventCreateScrollEvent") : NULL;
        SEL initSel = NSSelectorFromString(@"_init"), setHID = NSSelectorFromString(@"_setHIDEvent:"), ctxSel = NSSelectorFromString(@"_contextId"), tokSel = NSSelectorFromString(@"tokenForIdentifierOfCAContext:");
        SEL accSel = NSSelectorFromString(@"acceleratedDelta"), inViewSel = NSSelectorFromString(@"_adjustedAcceleratedDeltaInView:"), wsSel = NSSelectorFromString(@"_windowServerHitTestWindow");
        if (a.count < 2 || !list || !w || !se || !da || !tk || !setAttrs || !mk || ![se instancesRespondToSelector:initSel] || ![tk respondsToSelector:tokSel] || ![w respondsToSelector:ctxSel]
            || ![se instancesRespondToSelector:accSel] || ![se instancesRespondToSelector:inViewSel]) {
            DMLog([NSString stringWithFormat:@"[scrollsynth] not here: list %p, menu window %p, classes %d %d %d, calls %d %d", list, w, se != Nil, da != Nil, tk != Nil, setAttrs != NULL, mk != NULL]);
            return;
        }
        Ivar attrsIvar = NULL; unsigned int n = 0; Ivar *ivs = class_copyIvarList(se, &n);
        for (unsigned int i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(ivs[i]); if (t && !strcmp(t, "@\"BKSHIDEventPointerAttributes\"")) { attrsIvar = ivs[i]; break; } }
        free(ivs);
        if (!attrsIvar) { DMLog(@"[scrollsynth] no pointer attributes on UIScrollEvent here"); return; }
        BOOL flip = [a.lastObject isEqualToString:@"flip"];
        double dx = [a[0] doubleValue], dy = [a[1] doubleValue];
        unsigned int ctx = ((unsigned int (*)(id, SEL))objc_msgSend)(w, ctxSel);
        id attrs = [da new];
        @try {
            [attrs setValue:((id (*)(id, SEL, unsigned int))objc_msgSend)(tk, tokSel, ctx) forKey:@"token"];
            [attrs setValue:@(0x40 | (flip ? 0x20 : 0)) forKey:@"options"];   // (the device-space delta, as the trackpad's come; 0x20: flipped)
            [attrs setValue:@11 forKey:@"source"];                            // (a trackpad: a continuous scroll)
            [attrs setValue:@100.0 forKey:@"digitizerSurfaceWidth"]; [attrs setValue:@70.0 forKey:@"digitizerSurfaceHeight"];
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[scrollsynth] attributes not set: %@", e.reason]); return; }
        void *ev = mk(kCFAllocatorDefault, mach_absolute_time(), dx, dy, 0, 0);
        if (!ev) { DMLog(@"[scrollsynth] no scroll event"); return; }
        setAttrs(ev, attrs);
        void (*uiEventSetHID)(id, SEL, void *) = (void (*)(id, SEL, void *))class_getMethodImplementation([UIEvent class], setHID);   // (UIEvent's own: UIScrollEvent's wants a pointer event inside)
        NSMutableString *out = [NSMutableString stringWithFormat:@"[scrollsynth] device delta %g,%g%@ into the Today list (menu window context %u, container turn %d):", dx, dy, flip ? @" flipped" : @"", ctx, atomic_load(&gDMMenuScrollTurn)];
        for (int pass = 0; pass < 2; pass++) {
            id e = ((id (*)(id, SEL))objc_msgSend)([se alloc], initSel);
            if (!e) continue;
            @try {
                uiEventSetHID(e, setHID, ev);
                object_setIvarWithStrongDefault(e, attrsIvar, attrs);
                gDMScrollTurnTestOff = (pass == 0);
                id named = ((id (*)(id, SEL))objc_msgSend)(e, wsSel);
                CGVector fixed = ((CGVector (*)(id, SEL))objc_msgSend)(e, accSel), inList = ((CGVector (*)(id, SEL, id))objc_msgSend)(e, inViewSel, list);
                gDMScrollTurnTestOff = NO;
                [out appendFormat:@" %@: named %@, screen-fixed %.1f,%.1f, in the list %.1f,%.1f;", pass == 0 ? @"UIKit's own turn" : @"with the scroll turn", NSStringFromClass([named class]), fixed.dx, fixed.dy, inList.dx, inList.dy];
                uiEventSetHID(e, setHID, NULL);
            } @catch (NSException *x) { gDMScrollTurnTestOff = NO; [out appendFormat:@" pass %d: %@;", pass, x.reason]; }
        }
        CFRelease(ev);
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"scrollhid_"]) {   // scrollhid_<x>_<y>_<dx>_<dy>_<count>[_dry|_send][_fixed|_norm][_w=<window class>]: a trackpad's two-finger scroll as SpringBoard gets one
        // from backboardd -- a scroll HID event with a pointer event inside (UIKitCore 17.6.1, -[UIScrollEvent _setHIDEvent:]), its pointer attributes
        // naming the window (the Home Screen's by default) -- at screen point x, y, handed to UIKit's own event queue (-[UIApplication _enqueueHIDEvent:]):
        // began, <count> changes of (dx, dy) 16 ms apart, ended. UIKit's whole path from there on is its own (the scroll event, the window's hit test, the
        // pans under the pointer, their delegates). _dry: nothing sent -- the event read by a UIScrollEvent of its own (window, place, deltas, the
        // recognisers it would reach, -_gestureRecognizersForWindow:), for each way of giving the pointer's place. (debug, 1.8.2: backboardd does not
        // route an injected scroll, test of the swipe down beside a window)
        NSArray *a = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        if (a.count < 5) { DMLog(@"[scrollhid] usage: scrollhid_<x>_<y>_<dx>_<dy>_<count>[_dry|_send][_fixed|_norm][_w=<window class>]"); return; }
        double x = [a[0] doubleValue], y = [a[1] doubleValue], dx = [a[2] doubleValue], dy = [a[3] doubleValue];
        int count = MAX(1, MIN(60, [a[4] intValue]));
        NSArray *opts = [a subarrayWithRange:NSMakeRange(5, a.count - 5)];
        BOOL dry = [opts containsObject:@"dry"];
        NSString *wantClass = @"SBHomeScreenWindow";
        for (NSString *o in opts) if ([o hasPrefix:@"w="] && o.length > 2) wantClass = [o substringFromIndex:2];
        UIWindow *target = nil;
        for (UIWindow *w in DMAllWindows()) if (!w.hidden && [NSStringFromClass([w class]) isEqualToString:wantClass]) { target = w; break; }
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        void *(*mkScroll)(CFAllocatorRef, uint64_t, double, double, double, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventCreateScrollEvent") : NULL;
        // (the pointer event inside: 18.5's IOKit has no IOHIDEventCreatePointerEvent -- the relative one makes the same pointer event, kIOHIDEventTypePointer,
        //  whose place fields are then written as the absolute place)
        void *(*mkPointer)(CFAllocatorRef, uint64_t, double, double, double, uint32_t, uint32_t, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventCreatePointerEvent") : NULL;
        if (!mkPointer && iokit) mkPointer = dlsym(iokit, "IOHIDEventCreateRelativePointerEvent");
        void (*setFloat)(void *, uint32_t, double) = iokit ? dlsym(iokit, "IOHIDEventSetFloatValue") : NULL;
        double (*getFloat)(void *, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventGetFloatValue") : NULL;
        uint32_t (*getType)(void *) = iokit ? dlsym(iokit, "IOHIDEventGetType") : NULL;
        void (*append)(void *, void *, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventAppendEvent") : NULL;
        void (*setPhase)(void *, uint32_t) = iokit ? dlsym(iokit, "IOHIDEventSetPhase") : NULL;
        void (*setAttrs)(void *, id) = bks ? dlsym(bks, "BKSHIDEventSetAttributes") : NULL;
        Class pa = objc_getClass("BKSHIDEventPointerAttributes"), tk = objc_getClass("BKSHIDEventDeferringToken"), se = objc_getClass("UIScrollEvent");
        SEL ctxSel = NSSelectorFromString(@"_contextId"), tokSel = NSSelectorFromString(@"tokenForIdentifierOfCAContext:"), enqSel = NSSelectorFromString(@"_enqueueHIDEvent:");
        if (!target || !mkScroll || !mkPointer || !append || !setPhase || !setAttrs || !pa || !tk || !se || ![target respondsToSelector:ctxSel] || ![tk respondsToSelector:tokSel]
            || ![[UIApplication sharedApplication] respondsToSelector:enqSel]) {
            DMLog([NSString stringWithFormat:@"[scrollhid] not here: window %@ %p, calls %d %d %d %d %d, classes %d %d %d, enqueue %d", wantClass, target, mkScroll != NULL, mkPointer != NULL, append != NULL,
                   setPhase != NULL, setAttrs != NULL, pa != Nil, tk != Nil, se != Nil, [[UIApplication sharedApplication] respondsToSelector:enqSel]]);
            return;
        }
        unsigned int ctx = ((unsigned int (*)(id, SEL))objc_msgSend)(target, ctxSel);
        id attrs = [pa new];
        @try {
            [attrs setValue:((id (*)(id, SEL, unsigned int))objc_msgSend)(tk, tokSel, ctx) forKey:@"token"];   // (the window the event is for: -_windowServerHitTestWindow)
            [attrs setValue:@11 forKey:@"source"];                                                              // (a pointer device: a trackpad with its surface, a continuous scroll)
            [attrs setValue:@100.0 forKey:@"digitizerSurfaceWidth"]; [attrs setValue:@70.0 forKey:@"digitizerSurfaceHeight"];
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[scrollhid] attributes not set: %@", e.reason]); return; }
        // (the pointer's place: interface points as given, or the screen's fixed space, or that normalized)
        UIScreen *scr = [UIScreen mainScreen];
        CGPoint (^place)(NSString *) = ^CGPoint(NSString *how) {
            if ([how isEqualToString:@"points"]) return CGPointMake(x, y);
            CGPoint f = [scr.coordinateSpace convertPoint:CGPointMake(x, y) toCoordinateSpace:scr.fixedCoordinateSpace];
            if ([how isEqualToString:@"fixed"]) return f;
            CGSize s = scr.fixedCoordinateSpace.bounds.size;
            return CGPointMake(s.width > 0 ? f.x / s.width : 0, s.height > 0 ? f.y / s.height : 0);
        };
        void *(^make)(uint32_t, double, double, CGPoint) = ^void *(uint32_t phase, double ddx, double ddy, CGPoint p) {
            uint64_t ts = mach_absolute_time();
            void *sc = mkScroll(kCFAllocatorDefault, ts, ddx, ddy, 0, 0), *pt = mkPointer(kCFAllocatorDefault, ts, p.x, p.y, 0, 0, 0, 0);
            if (!sc || !pt) { if (sc) CFRelease(sc); if (pt) CFRelease(pt); return NULL; }
            if (setFloat) { setFloat(pt, 17 << 16, p.x); setFloat(pt, (17 << 16) | 1, p.y); }   // (kIOHIDEventFieldPointerX / Y: the place)
            setPhase(sc, phase);
            setAttrs(pt, attrs); setAttrs(sc, attrs);   // (the pointer event's attributes: the scroll's kind; the event's: its window)
            append(sc, pt, 0); CFRelease(pt);
            return sc;
        };
        UIView *search = nil, *icons = nil;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:target];
        while (todo.count && (!search || !icons)) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            NSString *cn = NSStringFromClass([v class]);
            if (!search && [cn isEqualToString:@"SBSearchScrollView"]) search = v;
            if (!icons && [cn isEqualToString:@"SBIconScrollView"]) icons = v;
            [todo addObjectsFromArray:v.subviews];
        }
        NSString *mask = [NSString stringWithFormat:@"search view %@ pan mask %ld, icon scroll view %@ pan mask %ld", search ? @"found" : @"missing",
                          search ? (long)((UIScrollView *)search).panGestureRecognizer.allowedScrollTypesMask : -1L, icons ? @"found" : @"missing",
                          icons ? (long)((UIScrollView *)icons).panGestureRecognizer.allowedScrollTypesMask : -1L];
        if (dry) {
            SEL initSel = NSSelectorFromString(@"_init"), setHID = NSSelectorFromString(@"_setHIDEvent:"), wsSel = NSSelectorFromString(@"_windowServerHitTestWindow");
            SEL grSel = NSSelectorFromString(@"_gestureRecognizersForWindow:"), typeSel = NSSelectorFromString(@"_scrollType"), accSel = NSSelectorFromString(@"acceleratedDelta");
            SEL inViewSel = NSSelectorFromString(@"_adjustedAcceleratedDeltaInView:");
            NSMutableString *out = [NSMutableString stringWithFormat:@"[scrollhid] dry, point %.0f,%.0f into %@ (context %u); %@:", x, y, wantClass, ctx, mask];
            {   // (what was made: the two events' types and the pointer event's place read back)
                void *probe = make(1, 0, 0, CGPointMake(x, y));
                void *(*children)(void *) = dlsym(iokit, "IOHIDEventGetChildren");
                CFArrayRef kids = probe && children ? (CFArrayRef)children(probe) : NULL;
                void *kid = kids && CFArrayGetCount(kids) ? (void *)CFArrayGetValueAtIndex(kids, 0) : NULL;
                [out appendFormat:@" made: scroll event type %u, %ld child(ren), the first of type %u at %.1f,%.1f;", probe && getType ? getType(probe) : 0, kids ? (long)CFArrayGetCount(kids) : -1L,
                    kid && getType ? getType(kid) : 0, kid && getFloat ? getFloat(kid, 17 << 16) : -1, kid && getFloat ? getFloat(kid, (17 << 16) | 1) : -1];
                if (probe) CFRelease(probe);
            }
            for (NSString *how in @[@"points", @"fixed", @"norm"]) {
                CGPoint p = place(how);
                id e = [se instancesRespondToSelector:initSel] ? ((id (*)(id, SEL))objc_msgSend)([se alloc], initSel) : nil;
                void *began = make(1, 0, 0, p), *changed = make(2, dx, dy, p);
                if (!e || !began || !changed || ![e respondsToSelector:setHID]) { [out appendFormat:@" %@: no event;", how]; if (began) CFRelease(began); if (changed) CFRelease(changed); continue; }
                @try {
                    ((void (*)(id, SEL, void *))objc_msgSend)(e, setHID, began);
                    id named = [e respondsToSelector:wsSel] ? ((id (*)(id, SEL))objc_msgSend)(e, wsSel) : nil;
                    CGPoint loc = [e respondsToSelector:@selector(locationInView:)] ? ((CGPoint (*)(id, SEL, id))objc_msgSend)(e, @selector(locationInView:), target) : CGPointMake(-1, -1);
                    long long ph = [e respondsToSelector:@selector(phase)] ? ((long long (*)(id, SEL))objc_msgSend)(e, @selector(phase)) : -1;
                    Method tm = class_getInstanceMethod(se, typeSel); const char *te = tm ? method_getTypeEncoding(tm) : "";
                    long long kind = !tm ? -1 : (te[0] == 'B' || te[0] == 'c') ? (long long)((BOOL (*)(id, SEL))objc_msgSend)(e, typeSel) : ((long long (*)(id, SEL))objc_msgSend)(e, typeSel);
                    NSMutableArray *grs = [NSMutableArray array];
                    id set = [e respondsToSelector:grSel] ? ((id (*)(id, SEL, id))objc_msgSend)(e, grSel, target) : nil;
                    for (UIGestureRecognizer *g in ([set conformsToProtocol:@protocol(NSFastEnumeration)] ? set : @[]))
                        [grs addObject:[NSString stringWithFormat:@"%@ on %@", NSStringFromClass([g class]), NSStringFromClass([g.view class])]];
                    ((void (*)(id, SEL, void *))objc_msgSend)(e, setHID, changed);
                    CGVector acc = [e respondsToSelector:accSel] ? ((CGVector (*)(id, SEL))objc_msgSend)(e, accSel) : (CGVector){0, 0};
                    CGVector inSearch = search && [e respondsToSelector:inViewSel] ? ((CGVector (*)(id, SEL, id))objc_msgSend)(e, inViewSel, search) : (CGVector){0, 0};
                    [out appendFormat:@" %@ %.3f,%.3f: named %@, at %.1f,%.1f in it, phase %lld, kind %lld, delta %.1f,%.1f, in the search view %.1f,%.1f, reaches [%@];",
                        how, p.x, p.y, NSStringFromClass([named class]), loc.x, loc.y, ph, kind, acc.dx, acc.dy, inSearch.dx, inSearch.dy, [grs componentsJoinedByString:@", "]];
                    ((void (*)(id, SEL, void *))objc_msgSend)(e, setHID, NULL);
                } @catch (NSException *x) { [out appendFormat:@" %@: %@;", how, x.reason]; }
                CFRelease(began); CFRelease(changed);
            }
            DMLog(out);
            return;
        }
        NSString *how = [opts containsObject:@"fixed"] ? @"fixed" : [opts containsObject:@"norm"] ? @"norm" : @"points";
        CGPoint p = place(how);
        int steps = count + 2;
        // (_send: one UIScrollEvent of our own given each phase and sent with -[UIApplication sendEvent:], where UIKit's queue would not take it)
        BOOL direct = [opts containsObject:@"send"];
        SEL initSel = NSSelectorFromString(@"_init"), setHID = NSSelectorFromString(@"_setHIDEvent:"), cleanSel = NSSelectorFromString(@"_cleanupAfterDispatch");
        id own = direct && [se instancesRespondToSelector:initSel] && [se instancesRespondToSelector:setHID] ? ((id (*)(id, SEL))objc_msgSend)([se alloc], initSel) : nil;
        if (direct && !own) { DMLog(@"[scrollhid] no UIScrollEvent of our own here"); return; }
        for (int i = 0; i < steps; i++)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                uint32_t phase = i == 0 ? 1 : i == steps - 1 ? 4 : 2;   // (began, changed, ended)
                void *ev = make(phase, phase == 2 ? dx : 0, phase == 2 ? dy : 0, p);
                if (!ev) return;
                if (own) {
                    @try {
                        ((void (*)(id, SEL, void *))objc_msgSend)(own, setHID, ev);
                        [[UIApplication sharedApplication] sendEvent:(UIEvent *)own];
                        if ([own respondsToSelector:cleanSel]) ((void (*)(id, SEL))objc_msgSend)(own, cleanSel);
                        if (phase == 4) ((void (*)(id, SEL, void *))objc_msgSend)(own, setHID, NULL);
                    } @catch (NSException *x) { DMLog([NSString stringWithFormat:@"[scrollhid] sent phase %u: %@", phase, x.reason]); }
                } else ((void (*)(id, SEL, void *))objc_msgSend)([UIApplication sharedApplication], enqSel, ev);
                CFRelease(ev);
            });
        DMLog([NSString stringWithFormat:@"[scrollhid] %d changes of (%g, %g) at %.0f,%.0f (%@ %.3f,%.3f) into %@ (context %u), %@; %@", count, dx, dy, x, y, how, p.x, p.y, wantClass, ctx,
               own ? @"sent with -sendEvent:" : @"enqueued", mask]);
    }
    else if ([cmd isEqualToString:@"windowonscreen"]) {   // windowonscreen: the Dock's swipe down asks this (MSBDWindowOnScreen), with what it is made of (read-only; 1.8.2)
        BOOL MSBDWindowOnScreen(void);
        NSUInteger shown = 0; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) shown++;
        UIView *top = DMSMEngine() ? nil : DMTopStage();
        DMLog([NSString stringWithFormat:@"[windowonscreen] %d: engine %@, Stage Manager's window keys %@, top stage %@, native windows shown %lu (layer %@, away %d)", MSBDWindowOnScreen(),
               DMSMEngine() ? @"Stage Manager" : @[@"none", @"MilkyWay", @"Aerial", @"Zetsu"][DMActiveEngine()], DMSMEngine() ? [DMSMWindowKeys() componentsJoinedByString:@","] : @"-",
               top ? DMStageBundle(top) : @"none", (unsigned long)shown, gNativeLayer ? (gNativeLayer.hidden ? @"hidden" : @"shown") : @"none", gNativeAway]);
    }
#endif
    else if ([cmd hasPrefix:@"ptrmove_"]) {   // ptrmove_<dx>_<dy>_<senderhex>[_<buttons>][_abs]: inject one relative pointer (mouse) event from that HID sender (debug, MacPointer tests)
        NSArray *a = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (a.count >= 3) {
            void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
            static HIDClientRef2 client; if (!client) { HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate"); client = create ? create(kCFAllocatorDefault) : NULL; }
            BOOL absolute = [a.lastObject isEqualToString:@"abs"];
            void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t, uint32_t) = dlsym(iokit, absolute ? "IOHIDEventCreatePointerEvent" : "IOHIDEventCreateRelativePointerEvent");
            void (*setSender)(void *, uint64_t) = dlsym(iokit, "IOHIDEventSetSenderID");
            void (*sysDispatch)(HIDClientRef2, void *) = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
            uint64_t sender = strtoull([a[2] UTF8String], NULL, 16);
            uint32_t buttons = a.count >= 4 && ![a[3] isEqualToString:@"abs"] ? (uint32_t)[a[3] intValue] : 0;
            void *ev = (mk && client) ? mk(kCFAllocatorDefault, mach_absolute_time(), [a[0] doubleValue], [a[1] doubleValue], 0, buttons, 0) : NULL;
            if (ev) { if (setSender && sender) setSender(ev, sender); sysDispatch(client, ev); CFRelease(ev); }
            DMLog([NSString stringWithFormat:@"[ptrmove] %@ (%@, sender 0x%llx, buttons %u): %@", [cmd substringFromIndex:8], absolute ? @"absolute" : @"relative", sender, buttons, ev ? @"sent" : @"not created"]);
        }
    }
    else if ([cmd isEqualToString:@"hidservices"]) {   // hidservices: every HID service the event system has on the digitizer usage page (13), with its registry ID (read-only)
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        CFArrayRef (*copyServices)(HIDClientRef2) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
        CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
        CFTypeRef (*regID)(void *) = dlsym(iokit, "IOHIDServiceClientGetRegistryID");
        HIDClientRef2 c = create ? create(kCFAllocatorDefault) : NULL;
        CFArrayRef list = (c && copyServices) ? copyServices(c) : NULL;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[hidservices] %ld services", list ? (long)CFArrayGetCount(list) : -1L];
        for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
            void *svc = (void *)CFArrayGetValueAtIndex(list, i);
            NSNumber *page = copyProp ? CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))) : nil;
            if (page.intValue != 13) continue;
            NSNumber *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
            id product = CFBridgingRelease(copyProp(svc, CFSTR("Product")));
            id builtIn = CFBridgingRelease(copyProp(svc, CFSTR("Built-In")));
            id display = CFBridgingRelease(copyProp(svc, CFSTR("DisplayIntegrated")));
            NSNumber *rid = regID ? (__bridge NSNumber *)regID(svc) : nil;
            [out appendFormat:@"\n  usage %@ product %@ built-in %@ display %@ registry 0x%llx", usage, product, builtIn, display, rid.unsignedLongLongValue];
        }
        if (list) CFRelease(list);
        if (c) CFRelease(c);
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"tapdown0_"]) {   // tapdown0_<x>_<y>: an injected tap whose DOWN comes at the touch screen's own (0, 0) and whose lift is at x, y (the iPadOS 16 glitch after a respring with no window open)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count >= 2) {
            CGPoint p = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
            DMSysTouchReady(^{
                DMLog([NSString stringWithFormat:@"[touchsys] tap with its down at (0, 0), lift at %@", NSStringFromCGPoint(p)]);
                gDMSysTouchNativeZero = YES; DMSysTouch(p, DMTouchDown); gDMSysTouchNativeZero = NO;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(25 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTouch(p, DMTouchUp); DMSysTouchSecondUp(p); });
            });
        }
    }
    else if ([cmd hasPrefix:@"tapjump_"]) {   // tapjump_<x>_<y>: an injected tap with one move report at the touch screen's own (0, 0) in the middle (the iPadOS 16 glitch that [touchfix] drops)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count >= 2) {
            CGPoint p = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
            BOOL newID = q.count >= 3 && [q[2] isEqualToString:@"newid"];
            DMSysTouchReady(^{
                DMLog([NSString stringWithFormat:@"[touchsys] tap with a (0, 0) jump at %@%@", NSStringFromCGPoint(p), newID ? @" (the jump with a new finger identity)" : @""]);
                DMSysTouch(p, DMTouchDown);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(40 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ gDMSysTouchNativeZero = YES; if (newID) gDMSysTouchIdentity = 3; DMSysTouch(p, DMTouchMove); gDMSysTouchNativeZero = NO; gDMSysTouchIdentity = 2; });
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(80 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTouch(p, DMTouchUp); DMSysTouchSecondUp(p); });
            });
        }
    }
    else if ([cmd hasPrefix:@"tapsys_"]) {   // tapsys_<x>_<y>: a system-wide injected tap (routed by backboardd to whatever app is under the point) -- see DMSysTouch
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        gSysTapHoldMs = q.count >= 3 ? [q[2] doubleValue] : 80;
        if (q.count >= 2) { CGPoint p = CGPointMake([q[0] doubleValue], [q[1] doubleValue]); DMSysTouchReady(^{ DMSysTap(p); }); }
    }
    else if ([cmd hasPrefix:@"cardtap_"] || [cmd hasPrefix:@"cardswipe_"]) {   // cardtap_<bundle>: a real injected tap (DMSysTap) at the middle of that app's card in iPadOS's own App
                                              // Switcher, wherever the card is in this orientation (tests: item 11) -- the card found among the switcher's
                                              // visible item containers by its app layout's first app, its middle in screen points of the interface.
                                              // cardswipe_<bundle>: a real flick up from there instead, the way a card is swiped away (tests: item 14)
        BOOL swipe = [cmd hasPrefix:@"cardswipe_"];
        NSString *b = [cmd substringFromIndex:swipe ? 10 : 8];
        id sw = DMSwitcherController(), vc = nil;
        @try {
            SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
            UIWindowScene *scene = MSBDMainWindowScene();
            id sc = scene && [sw respondsToSelector:forScene] ? ((id (*)(id, SEL, id))objc_msgSend)(sw, forScene, scene) : sw;
            vc = [sc respondsToSelector:NSSelectorFromString(@"contentViewController")] ? DMCall(sc, @"contentViewController") : nil;
        } @catch (NSException *e) { vc = nil; }
        id vis = [vc respondsToSelector:NSSelectorFromString(@"visibleItemContainers")] ? DMCall(vc, @"visibleItemContainers") : nil;
        NSArray *conts = [vis isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)vis allValues] : ([vis isKindOfClass:[NSArray class]] ? vis : @[]);
        UIView *hit = nil;
        for (id c in conts) {
            if (![c isKindOfClass:[UIView class]] || ![c respondsToSelector:NSSelectorFromString(@"appLayout")]) continue;
            id layout = DMCall(c, @"appLayout"); id items = [layout respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(layout, @"allItems") : nil;
            if ([items isKindOfClass:[NSArray class]] && [items count] && [DMSMItemBundle([items firstObject]) isEqualToString:b]) { hit = c; break; }
        }
        if (!hit) DMLog([NSString stringWithFormat:@"[cardtap] no card of %@ (%lu visible, controller %@)", b, (unsigned long)conts.count, vc ? NSStringFromClass([vc class]) : @"none"]);
        else {
            CGRect r = [hit convertRect:hit.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
            CGPoint p = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
            DMLog([NSString stringWithFormat:@"[cardtap] %@'s card at %@: %@ at %@", b, NSStringFromCGRect(r), swipe ? @"flicked up" : @"tap", NSStringFromCGPoint(p)]);
            if (swipe) { CGPoint to = CGPointMake(p.x, p.y - r.size.height - 300.0); DMSysTouchReady(^{ gSysDragEndHoldMs = 0; DMSysDrag(p, to, 160, 0); }); }
            else { gSysTapHoldMs = 80; DMSysTouchReady(^{ DMSysTap(p); }); }
        }
    }
    else if ([cmd hasPrefix:@"tapsys2_"]) {   // tapsys2_<x>_<y>: two injected taps 220 ms apart (a double tap / double click, which two triggers can't send)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        gSysTapHoldMs = 60;
        if (q.count >= 2) { CGPoint p = CGPointMake([q[0] doubleValue], [q[1] doubleValue]); DMSysTouchReady(^{ DMSysTap(p); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(220 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTap(p); }); }); }
    }
    else if ([cmd hasPrefix:@"dragedge_"]) {   // dragedge_<mask hex>_<x1>_<y1>_<x2>_<y2>_<ms>_<end hold ms>: dragsys_ with extra event-mask bits ("from the edge": 400 / 800)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count >= 7) {
            unsigned m = 0; [[NSScanner scannerWithString:q[0]] scanHexInt:&m];
            CGPoint a = CGPointMake([q[1] doubleValue], [q[2] doubleValue]), b = CGPointMake([q[3] doubleValue], [q[4] doubleValue]);
            double ms = [q[5] doubleValue], endHold = [q[6] doubleValue];
            int curve = q.count >= 8 ? [q[7] intValue] : 0;
            DMSysTouchReady(^{
                gDMSysTouchExtraMask = m; gSysDragEndHoldMs = endHold; gSysDragCurve = curve; DMSysDrag(a, b, ms, 0);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((ms + endHold + 200) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ gDMSysTouchExtraMask = 0; });
            });
        }
    }
    else if ([cmd hasPrefix:@"dragmulti_"]) {   // dragmulti_<fingers>_<x1>_<y1>_<x2>_<y2>_<ms>_<end hold ms>[_<curve>]: that many fingers side by side (70 pt apart) move together (four-finger gestures)
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        if (q.count >= 7) {
            int fingers = [q[0] intValue];
            CGPoint a = CGPointMake([q[1] doubleValue], [q[2] doubleValue]), b = CGPointMake([q[3] doubleValue], [q[4] doubleValue]);
            double ms = [q[5] doubleValue], endHold = [q[6] doubleValue];
            int curve = q.count >= 8 ? [q[7] intValue] : 0;
            DMSysTouchReady(^{ gSysDragEndHoldMs = endHold; gSysDragCurve = curve; gSysDragFingers = fingers; DMSysDrag(a, b, ms, 0); });
        }
    }
    else if ([cmd hasPrefix:@"dragpad_"]) {   // dragpad_<fingers>_<x1>_<y1>_<x2>_<y2>_<ms>: that many fingers move together on the hardware keyboard's trackpad (0..1 of its surface, x to the right) -- its system gestures (DMPadDrag)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count >= 6) DMPadDrag([q[0] intValue], CGPointMake([q[1] doubleValue], [q[2] doubleValue]), CGPointMake([q[3] doubleValue], [q[4] doubleValue]), [q[5] doubleValue]);
    }
    else if ([cmd hasPrefix:@"dragpath_"]) {   // dragpath_<ms per leg>_<x0>_<y0>_<x1>_<y1>[_<x2>_<y2>...]: one finger down at the first point, on through each next one (a leg
                                               // each), a 300 ms rest at the last, then up -- a drag that goes in and comes back out (a corner held at the smallest a window may be)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count >= 5 && q.count % 2 == 1) {
            double leg = MAX(40.0, [q[0] doubleValue]);
            NSMutableArray<NSValue *> *pts = [NSMutableArray array];
            for (NSUInteger i = 1; i + 1 < q.count; i += 2) [pts addObject:[NSValue valueWithCGPoint:CGPointMake([q[i] doubleValue], [q[i + 1] doubleValue])]];
            DMSysTouchReady(^{
                DMLog([NSString stringWithFormat:@"[touchsys] drag through %lu points, %.0f ms a leg", (unsigned long)pts.count, leg]);
                DMSysDragAt(pts[0].CGPointValue, 1, DMTouchDown);
                int steps = MAX(4, (int)(leg / 8.0));   // (8 ms: the touch screen reports at 120 Hz)
                double at = 0;
                for (NSUInteger k = 1; k < pts.count; k++) {
                    CGPoint a = pts[k - 1].CGPointValue, b = pts[k].CGPointValue;
                    for (int i = 1; i <= steps; i++) {
                        double t = (double)i / steps; CGPoint c = CGPointMake(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((at + leg * t) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(c, 1, DMTouchMove); });
                    }
                    at += leg;
                }
                CGPoint last = pts.lastObject.CGPointValue;
                for (double h = 8; h < 300; h += 8) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((at + h) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(last, 1, DMTouchMove); });
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((at + 316) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysDragAt(last, 1, DMTouchUp); DMSysTouchSecondUp(last); });
            });
        }
    }
    else if ([cmd hasPrefix:@"dragsys_"]) {   // dragsys_<x1>_<y1>_<x2>_<y2>_<ms>[_<hold ms>]: a system-wide injected drag
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count >= 5) { CGPoint a = CGPointMake([q[0] doubleValue], [q[1] doubleValue]), b = CGPointMake([q[2] doubleValue], [q[3] doubleValue]); double ms = [q[4] doubleValue], hold = q.count >= 6 ? [q[5] doubleValue] : 0, endHold = q.count >= 7 ? [q[6] doubleValue] : 0; DMSysTouchReady(^{ gSysDragEndHoldMs = endHold; DMSysDrag(a, b, ms, hold); }); }
    }
    else if ([cmd hasPrefix:@"tap_"]) {   // tap_<x>_<y>: inject a real digitizer touch-down+up at a screen point (UIScreen.mainScreen coordinates)
        NSArray *q = [[cmd substringFromIndex:4] componentsSeparatedByString:@"_"];
        if (q.count >= 2) DMInjectTap(CGPointMake([q[0] doubleValue], [q[1] doubleValue]));
    }
    else if ([cmd hasPrefix:@"drag_"]) {   // drag_<x1>_<y1>_<x2>_<y2>_<durationMs>: inject a real digitizer drag (down, paced moves, up)
        NSArray *q = [[cmd substringFromIndex:5] componentsSeparatedByString:@"_"];
        if (q.count >= 5) DMInjectDrag(CGPointMake([q[0] doubleValue], [q[1] doubleValue]), CGPointMake([q[2] doubleValue], [q[3] doubleValue]), [q[4] doubleValue]);
    }
    else if ([cmd isEqualToString:@"ctxtest"]) {   // which window CONTEXT would the render server give a tap? (this is what routes touches inside apps)
        Class serverClass = objc_getClass("CAWindowServer");
        id server = [serverClass respondsToSelector:NSSelectorFromString(@"serverIfRunning")] ? ((id (*)(id, SEL))objc_msgSend)((id)serverClass, NSSelectorFromString(@"serverIfRunning")) : nil;
        NSArray *displays = [server valueForKey:@"displays"];
        id display = displays.firstObject;
        SEL at = NSSelectorFromString(@"contextIdAtPosition:");
        SEL at2 = NSSelectorFromString(@"contextIdAtPosition:excludingContextIds:");
        DMLog([NSString stringWithFormat:@"[ctxtest] server %@ display %@ responds contextIdAtPosition: %d, ...excluding: %d", server ? @"ok" : @"missing", display ? NSStringFromClass([display class]) : @"-", [display respondsToSelector:at], [display respondsToSelector:at2]]);
        NSMutableString *ids = [NSMutableString string];
        for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
            unsigned cid = 0; @try { cid = ((unsigned (*)(id, SEL))objc_msgSend)(w, NSSelectorFromString(@"_contextId")); } @catch (id e) {}
            if (!w.hidden && cid) [ids appendFormat:@" %@=%u(level %.0f)", NSStringFromClass([w class]), cid, w.windowLevel];
        }
        DMLog([NSString stringWithFormat:@"[ctxtest] visible window contexts:%@", ids]);
        DMLog([NSString stringWithFormat:@"[ctxtest] menu window context %u, overlay %@ (background alpha %.3f)", gMenuWindow ? ((unsigned (*)(id, SEL))objc_msgSend)(gMenuWindow, NSSelectorFromString(@"_contextId")) : 0, gOverlay ? @"present" : @"NONE", gOverlay ? CGColorGetAlpha(gOverlay.backgroundColor.CGColor) : -1.0]);
        CGSize screen = [UIScreen mainScreen].bounds.size;   // 1194 x 834 landscape
        CGPoint pts[] = { CGPointMake(600, 400), CGPointMake(300, 700), CGPointMake(1100, 300) };
        for (int i = 0; i < 3 && display; i++) {
            CGPoint landscape = pts[i];
            CGPoint natives[2] = { CGPointMake(landscape.y, screen.width - landscape.x), CGPointMake(screen.height - landscape.y, landscape.x) };   // the two rotations into the portrait panel
            for (int m = 0; m < 2; m++) {
                unsigned cid = 0;
                if ([display respondsToSelector:at]) cid = ((unsigned (*)(id, SEL, CGPoint))objc_msgSend)(display, at, natives[m]);
                else if ([display respondsToSelector:at2]) cid = ((unsigned (*)(id, SEL, CGPoint, id))objc_msgSend)(display, at2, natives[m], nil);
                DMLog([NSString stringWithFormat:@"[ctxtest] point %@ (native mapping %d %@) -> context %u", NSStringFromCGPoint(landscape), m, NSStringFromCGPoint(natives[m]), cid]);
            }
        }
    }
    else if ([cmd isEqualToString:@"hittest"]) {   // where would a tap in the middle of the screen go while a menu is open?
        DMLog([NSString stringWithFormat:@"[hittest] overlay %@ in window %@ (level %.1f) overlay frame %@", gOverlay ? @"present" : @"NONE", gOverlay ? NSStringFromClass([gOverlay.window class]) : @"-", gOverlay.window.windowLevel, gOverlay ? NSStringFromCGRect(gOverlay.frame) : @"-"]);
        CGPoint pts[] = { CGPointMake(600, 400), CGPointMake(300, 700), CGPointMake(1100, 300) };
        NSArray<UIWindow *> *windows = [[UIWindow allWindowsIncludingInternalWindows:NO onlyVisibleWindows:YES] sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedAscending; }];
        for (int i = 0; i < 3; i++) {
            for (UIWindow *w in windows) {
                if (w.hidden || w.alpha < 0.01 || ![w pointInside:[w convertPoint:pts[i] fromWindow:nil] withEvent:nil]) continue;
                UIView *hit = [w hitTest:[w convertPoint:pts[i] fromWindow:nil] withEvent:nil];
                if (hit) { DMLog([NSString stringWithFormat:@"[hittest] tap at %@ -> topmost taking it: window %@ (level %.1f) view %@ (%@)", NSStringFromCGPoint(pts[i]), NSStringFromClass([w class]), w.windowLevel, NSStringFromClass([hit class]), hit == gOverlay ? @"THE OVERLAY" : @"not the overlay"]); break; }
            }
        }
    }
    else if ([cmd isEqualToString:@"menurows"]) {   // menurows: every row of the open menu with its state (read-only)
        NSMutableArray *rows = [NSMutableArray array];
        NSMutableArray *stack = [NSMutableArray arrayWithObject:gOverlay ?: (UIView *)[UIView new]];
        while (stack.count) { UIView *v = stack.firstObject; [stack removeObjectAtIndex:0]; [stack addObjectsFromArray:v.subviews];
            if ([v isKindOfClass:[DMRow class]]) [rows addObject:[NSString stringWithFormat:@"%@%@%@", ((DMRow *)v).label.text, ((DMRow *)v).enabled ? @"" : @" (greyed)", ((DMRow *)v).checked ? @" (ticked)" : @""]]; }
        DMLog([NSString stringWithFormat:@"[menurows] %@", [rows componentsJoinedByString:@" | "]]);
    }
    else if ([cmd isEqualToString:@"winmenu"]) {
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300 && DMEffectiveAlpha(v) > 0.01) { fg = v; break; }
        UIButton *b = fg ? objc_getAssociatedObject(fg, kWinButtonKey) : nil;
        if (b) DMOpenWindowMenu(b); else DMLog(@"[debug] no Window button");
    }
    else if ([cmd isEqualToString:@"mwwins"]) {   // mwwins: every MilkyWay window in its layer, back to front (bundle, frame, hidden, alpha, our marks, the content size fitted, the scene) (debug)
        Class layerClass = objc_getClass("AXPassthroughWindow"), viewClass = objc_getClass("AXWindowView");
        UIWindow *layer = [layerClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)layerClass, @selector(sharedInstance)) : nil;
        NSMutableString *s = [NSMutableString stringWithFormat:@"[mwwins] layer %p, %lu subviews", layer, (unsigned long)layer.subviews.count];
        NSUInteger i = 0;
        for (UIView *v in layer.subviews) {
            i++;
            if (!viewClass || ![v isKindOfClass:viewClass]) { [s appendFormat:@"\n  %lu %@", (unsigned long)i, NSStringFromClass([v class])]; continue; }
            UIView *m = nil; id sc = nil; @try { m = [v valueForKey:@"mainView"]; sc = [v valueForKey:@"scene"]; } @catch (id e) {}
            NSValue *fit = objc_getAssociatedObject(v, kFitSizeKey);
            [s appendFormat:@"\n  %lu %@ %p frame %@ hidden %d alpha %.2f min %d away %d closing %d fit %@ main %@ scene %@", (unsigned long)i, [(AXWindowView *)v bundleIdentifier], v,
                NSStringFromCGRect(v.frame), v.hidden, v.alpha, DMWindowMinimized(v), [objc_getAssociatedObject(v, kMSWAwayKey) boolValue], [objc_getAssociatedObject(v, kStageClosingKey) boolValue],
                fit ? NSStringFromCGSize(fit.CGSizeValue) : @"-", [m isKindOfClass:[UIView class]] ? NSStringFromCGRect(m.frame) : @"-", [sc respondsToSelector:@selector(identifier)] ? [sc identifier] : @"-"];
        }
        DMLog(s);
    }
    else if ([cmd isEqualToString:@"mwgrip"]) {   // mwgrip: the top MilkyWay window's resize handle -- its recognisers (and the window's), every subview (hidden too), and what a touch hits on a 4 pt grid (debug)
        UIView *w = DMTopWindow(), *h = nil;
        @try { h = [w valueForKey:@"sizeChanger"]; } @catch (id e) {}
        if (![h isKindOfClass:[UIView class]]) { DMLog(@"[mwgrip] no handle"); return; }
        NSMutableString *s = [NSMutableString stringWithFormat:@"[mwgrip] handle %@ frame %@ uie %d", NSStringFromClass([h class]), NSStringFromCGRect(h.frame), h.userInteractionEnabled];
        for (UIView *v = h; v; v = v.superview) for (UIGestureRecognizer *g in v.gestureRecognizers) [s appendFormat:@"\n  rec on %@: %@ enabled %d delegate %@ cancels %d delaysBegan %d", NSStringFromClass([v class]), g, g.enabled, NSStringFromClass([(NSObject *)g.delegate class]), g.cancelsTouchesInView, g.delaysTouchesBegan];
        for (UIView *sub in h.subviews) [s appendFormat:@"\n  sub %@ frame %@ hidden %d uie %d alpha %.2f", NSStringFromClass([sub class]), NSStringFromCGRect(sub.frame), sub.hidden, sub.userInteractionEnabled, sub.alpha];
        for (int y = 2; y < 32; y += 4) { [s appendFormat:@"\n  y %2d:", y]; for (int x = 2; x < 32; x += 4) { UIView *hit = [w.window hitTest:[h convertPoint:CGPointMake(x, y) toView:w.window] withEvent:nil]; [s appendFormat:@" %@", hit == h ? @"H" : hit == w ? @"W" : hit ? [NSStringFromClass([hit class]) substringToIndex:MIN((NSUInteger)4, NSStringFromClass([hit class]).length)] : @"-"]; } }
        DMLog(s);
    }
    else if ([cmd isEqualToString:@"winstate"]) {   // what MilkyWay knows about the top window's geometry
        UIView *w = DMTopWindow();
        if (!w) { DMLog(@"[winstate] no window"); }
        else {
            NSMutableString *s = [NSMutableString stringWithFormat:@"[winstate] window %@ frame %@ bounds %@ transform %@", [(AXWindowView *)w bundleIdentifier], NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds), NSStringFromCGAffineTransform(w.transform)];
            for (NSString *key in @[@"contentViewFrame", @"oldFrame", @"prevFrame"]) {
                @try { id v = [w valueForKey:key]; [s appendFormat:@" | %@ %@", key, [v isKindOfClass:[NSValue class]] ? NSStringFromCGRect([v CGRectValue]) : v]; } @catch (id e) { [s appendFormat:@" | %@ ?", key]; }
            }
            for (NSString *key in @[@"contentView", @"mainView", @"titleBar", @"sizeChanger"]) {
                @try { UIView *v = [w valueForKey:key]; [s appendFormat:@" | %@ %@ frame %@ transform %@", key, NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGAffineTransform(v.transform)]; } @catch (id e) { [s appendFormat:@" | %@ ?", key]; }
            }
            {   // what is hosted inside: the presented layers and their sizes
                UIView *cv = nil; @try { cv = [w valueForKey:@"contentView"]; } @catch (id e) {}
                NSMutableString *tree = [NSMutableString string];
                NSMutableArray *stack = [NSMutableArray arrayWithObject:@[cv ?: [UIView new], @0]];
                while (stack.count) {
                    NSArray *entry = stack.lastObject; [stack removeLastObject];
                    UIView *v = entry[0]; int depth = [entry[1] intValue];
                    [tree appendFormat:@"\n      %*s%@ frame %@ bounds %@ transform %@ layer.bounds %@", depth * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), NSStringFromCGAffineTransform(v.transform), NSStringFromCGRect(v.layer.bounds)];
                    if (depth < 3) for (UIView *s in [v.subviews reverseObjectEnumerator]) [stack addObject:@[s, @(depth + 1)]];
                }
                [s appendString:tree];
            }
            @try {
                id scene = [w valueForKey:@"scene"];
                id settings = [scene valueForKey:@"settings"];
                [s appendFormat:@" | scene settings frame %@", [settings respondsToSelector:NSSelectorFromString(@"frame")] ? NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"))) : @"?"];
            } @catch (id e) {}
            DMLog(s);
        }
    }
    else if ([cmd hasPrefix:@"winpan"]) {   // winpan-<dx>-<dy>, e.g. winpan--300--100 is awkward, so: winpan dx dy written as winpan_m300_m100
        NSString *rest = [cmd substringFromIndex:[cmd hasPrefix:@"winpan_"] ? 7 : 6];
        NSArray *parts = [rest componentsSeparatedByString:@"_"];
        CGFloat dx = 0, dy = 0;
        if (parts.count == 2) {
            NSString *a = [parts[0] stringByReplacingOccurrencesOfString:@"m" withString:@"-"], *b = [parts[1] stringByReplacingOccurrencesOfString:@"m" withString:@"-"];
            dx = a.doubleValue; dy = b.doubleValue;
        }
        DMFakeResize(dx, dy);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"kpapi_"]) DMWindowAPITestCall([cmd substringFromIndex:6]);   // kpapi_<layout|null|home|env|offmain_<layout>|syms>: the window API called as KeyPilot calls it (WindowAPI.h)
    else if ([cmd isEqualToString:@"winkeys"] || [cmd hasPrefix:@"winkey_"]) DMWindowKeysDebug(cmd);   // winkeys / winkey_<n>: Window Tiling Keys (WindowKeys.h)
    else if ([cmd isEqualToString:@"cshort"] || [cmd hasPrefix:@"cshort_"]) DMCustomShortcutsDebug(cmd);   // cshort / cshort_<n>: Custom Shortcuts (CustomShortcuts.h)
#endif
    else if ([cmd hasPrefix:@"winlayout_"]) DMWindowLayout([cmd substringFromIndex:10]);   // winlayout_<name>: fill/center/left/right/top/bottom/topleft/topright/bottomleft/bottomright/small/large — the same thing the Window menu rows do, for testing the Sileo queue bug's full-screen->windowed repro
    else if ([cmd isEqualToString:@"cards"]) {   // cards: the App Switcher's card list from every place it can be read (read-only)
        id co = DMSwitcherController();
        DMLog([NSString stringWithFormat:@"[cards] controller %@: %@", co ? NSStringFromClass([co class]) : @"none", [[DMSwitcherBundleIDs(co) allObjects] componentsJoinedByString:@", "]]);
        id rc = DMCall(co, @"recentAppLayoutsController");
        SEL inc = NSSelectorFromString(@"recentsIncludingHiddenAppLayouts:");
        for (int hidden = 0; hidden < 2; hidden++) if ([rc respondsToSelector:inc]) {
            NSArray *l = ((id (*)(id, SEL, BOOL))objc_msgSend)(rc, inc, (BOOL)hidden);
            NSMutableArray *b = [NSMutableArray array];
            for (id layout in l) for (id item in (DMCall(layout, @"allItems") ?: @[])) { NSString *bid = DMCall(item, @"bundleIdentifier"); if (bid) [b addObject:bid]; }
            DMLog([NSString stringWithFormat:@"[cards] %@ recents (hidden %d): %lu layouts: %@", NSStringFromClass([rc class]), hidden, (unsigned long)l.count, [b componentsJoinedByString:@", "]]);
        }
        DMLog([NSString stringWithFormat:@"[cards] running: %@", [[DMLiveRunningBundleIDs() allObjects] componentsJoinedByString:@", "]]);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"passon_"]) {   // passon_<bundle>_<dx>_<dy>_<rounds>: the pass-on's own send by hand (DMPassWindowFrameToShownScene: Aerial gave the window's frame to
                                            // another scene of the app, which iPadOS 15 refuses to make for Maps on the M1) -- the window's frame on the screen moved by
                                            // dx, dy, sent to the scene its window shows as the pass-on sends it, <rounds> times 0.6 s apart: what the scene has after each,
                                            // the frame turned once and twice into the display's space, and whether the pass-on's own check would send it again
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        NSString *b = q.firstObject;
        UIView *stage = b.length ? DMStageForBundle(b) : nil;
        id shown = stage ? DMStageScene(stage, b) : nil, cs = nil;
        @try { cs = [shown valueForKey:@"settings"]; } @catch (id e) {}
        SEL fs = NSSelectorFromString(@"frame"), os = NSSelectorFromString(@"interfaceOrientation");
        if (q.count < 4 || ![cs respondsToSelector:fs] || ![cs respondsToSelector:os]) { DMLog([NSString stringWithFormat:@"[passon] %@: no window scene (stage %d)", b, stage != nil]); return; }
        CGRect cur = ((CGRect (*)(id, SEL))objc_msgSend)(cs, fs); long o = ((long (*)(id, SEL))objc_msgSend)(cs, os);
        CGRect on = DMWindowFrameTurns(shown, cur, o) ? DMWindowFrameOnScreen(cur, o) : cur;
        CGRect f = CGRectOffset(on, [q[1] doubleValue], [q[2] doubleValue]);
        int rounds = MAX(1, MIN(10, [q[3] intValue]));
        DMLog([NSString stringWithFormat:@"[passon] %@: scene %@ has %@ (on the screen %@, orientation %ld); the window frame %@ goes to it %d times", b, DMShortSceneID(shown),
               NSStringFromCGRect(cur), NSStringFromCGRect(on), o, NSStringFromCGRect(f), rounds]);
        __weak id ws = shown;
        for (int i = 0; i < rounds; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id sc = ws; if (!sc) return;
            CGRect (^now)(void) = ^CGRect { CGRect r = CGRectNull; @try { r = ((CGRect (*)(id, SEL))objc_msgSend)([sc valueForKey:@"settings"], fs); } @catch (id e) {} return r; };
            BOOL (^has)(CGRect) = ^BOOL(CGRect r) { return DMSceneHasWindowFrame(sc, r, f, o); };   // (the pass-on's own check)
            CGRect before = now(); BOOL had = has(before);
            if (!had) DMSetSceneFrame(sc, f);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                CGRect after = now();
                DMLog([NSString stringWithFormat:@"[passon] round %d: had %@, %@; now %@ (turned once %@, twice %@): the pass-on would %@", i + 1, NSStringFromCGRect(before),
                       had ? @"the frame as sent: nothing sent" : @"sent as the pass-on sends it", NSStringFromCGRect(after), NSStringFromCGRect(DMWindowFrameForApp(f, o)),
                       NSStringFromCGRect(DMWindowFrameForApp(DMWindowFrameForApp(f, o), o)), has(after) ? @"leave it (it has it, as sent)" : @"send it again"]);
            });
        });
    }
#endif
    else if ([cmd hasPrefix:@"scenes_"]) {   // scenes_<bundle>: every FrontBoard scene of that app (read-only)
        NSString *bid = [cmd substringFromIndex:7];
        id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        SEL q = NSSelectorFromString(@"scenesPassingTest:");
        NSArray *list = [mgr respondsToSelector:q] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { NSString *i = DMCall(sc, @"identifier"); return [i containsString:bid]; }) : nil;
        DMLog([NSString stringWithFormat:@"[scenes] %@: %lu FrontBoard scenes", bid, (unsigned long)list.count]);
        for (id sc in list) {
            id st = DMCall(sc, @"settings");
            NSString *pid = nil; @try { pid = [st valueForKey:@"persistenceIdentifier"]; } @catch (id e) {}
            BOOL fg = NO; @try { fg = [[st valueForKey:@"foreground"] boolValue]; } @catch (id e) {}
            CGRect f = CGRectZero; @try { f = [[st valueForKey:@"frame"] CGRectValue]; } @catch (id e) {}
            BOOL valid = YES; @try { valid = [[sc valueForKey:@"valid"] boolValue]; } @catch (id e) {}
            DMLog([NSString stringWithFormat:@"[scenes]   %@ fg %d valid %d frame %@ persistence %@", [DMCall(sc, @"identifier") stringByReplacingOccurrencesOfString:@"sceneID:" withString:@""], fg, valid, NSStringFromCGRect(f), pid]);
        }
    }
    else if ([cmd isEqualToString:@"ctxstate"]) {   // ctxstate: every window's presented view controller chain (how a Haptic Touch menu is presented), read-only
        UIWindow *in = nil; UIViewController *m = DMAnyContextMenuVC(&in);
        DMLog([NSString stringWithFormat:@"[ctxstate] menu seen by DMAnyContextMenuVC: %@ in %@, dismissing %d; waiting %lu", m ? NSStringFromClass([m class]) : @"none", in ? NSStringFromClass([in class]) : @"-", m.isBeingDismissed, (unsigned long)gCtxWaiting.count]);
        for (UIWindow *w in DMAllWindows()) {
            NSMutableString *chain = [NSMutableString string];
            UIViewController *vc = w.rootViewController;
            for (int n = 0; vc && n < 8; n++) { UIViewController *p2 = vc.presentedViewController; if (!p2 || p2 == vc) break; [chain appendFormat:@" -> %@%@", NSStringFromClass([p2 class]), p2.isBeingDismissed ? @"(dismissing)" : @""]; vc = p2; }
            BOOL menuView = NO;
            NSMutableArray *st = [NSMutableArray arrayWithObject:w];
            for (int n = 0; st.count && n < 4000 && !menuView; n++) { UIView *v = st.lastObject; [st removeLastObject]; if ([NSStringFromClass([v class]) containsString:@"ContextMenu"]) menuView = YES; [st addObjectsFromArray:v.subviews]; }
            if (chain.length || menuView) DMLog([NSString stringWithFormat:@"[ctxstate] %@ (level %.0f hidden %d) root %@%@%@", NSStringFromClass([w class]), w.windowLevel, w.hidden, NSStringFromClass([w.rootViewController class]), chain, menuView ? @" [has a ContextMenu view]" : @""]);
        }
    }
    else if ([cmd hasPrefix:@"gesturetree_"]) {   // gesturetree_<bundle>: interactions and gesture recognizers inside that app's Zetsu window (read-only)
        UIWindow *zw = DMZetsuWindowFor([cmd substringFromIndex:12]);
        NSMutableArray *st = zw ? [NSMutableArray arrayWithObject:zw] : [NSMutableArray array];
        for (int n = 0; st.count && n < 3000; n++) {
            UIView *v = st.firstObject; [st removeObjectAtIndex:0];
            NSMutableArray *bits = [NSMutableArray array];
            for (id<UIInteraction> i in v.interactions) [bits addObject:NSStringFromClass([(NSObject *)i class])];
            for (UIGestureRecognizer *g in v.gestureRecognizers) {
                NSString *d = [g description]; NSRange r = [d rangeOfString:@"action="];
                [bits addObject:[NSString stringWithFormat:@"%@%@%@", NSStringFromClass([g class]), g.enabled ? @"" : @"(off)", r.location != NSNotFound ? [@" " stringByAppendingString:[d substringWithRange:NSMakeRange(r.location, MIN((NSUInteger)90, d.length - r.location))]] : @""]];
            }
            if (bits.count) DMLog([NSString stringWithFormat:@"[gesturetree] %@ %@: %@", NSStringFromClass([v class]), NSStringFromCGRect([v convertRect:v.bounds toView:nil]), [bits componentsJoinedByString:@" | "]]);
            [st addObjectsFromArray:v.subviews];
        }
        DMLog([NSString stringWithFormat:@"[gesturetree] done (%@)", zw ? @"window found" : @"no Zetsu window"]);
    }
    else if ([cmd isEqualToString:@"previewguardtest"]) {   // previewguardtest: a menu preview target whose container is not in a window (the iPad 2 crash); with the guard it is replaced, without it UIKit raises (caught here)
        UIView *detached = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 40, 40)];
        @try {
            UIPreviewTarget *t = [[UIPreviewTarget alloc] initWithContainer:detached center:CGPointMake(20, 20) transform:CGAffineTransformIdentity];
            DMLog([NSString stringWithFormat:@"[ctxmenu] test: preview target made, container %@ (in a window: %d)", NSStringFromClass([t.container class]), t.container.window != nil]);
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ctxmenu] test: UIKit raised %@: %@", e.name, e.reason]); }
    }
    else if ([cmd hasPrefix:@"sceneid_"]) {   // sceneid_<bundle>: the scene object's own pointer identity + window ptr, to test whether a full-screen->windowed conversion swaps/recreates it (the Sileo queue bug's working theory)
        NSString *bid = [cmd substringFromIndex:8];
        id scene = DMSceneForBundle(bid);
        UIView *stage = DMStageForBundle(bid);
        id stageScene = nil;
        @try { stageScene = [stage valueForKey:@"scene"]; } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[sceneid] %@: DMSceneForBundle=%p stage=%p stage.scene=%p (equal to DMSceneForBundle: %d) DMStageScene=%p (%@)", bid, scene, stage, stageScene, scene == stageScene, DMStageScene(stage, bid), DMShortSceneID(DMStageScene(stage, bid))]);
    }
    else if ([cmd isEqualToString:@"sceneinfo"]) {   // the windowed app's scene and the front app's scene: orientation mode and frame
        void (^describe)(NSString *, id) = ^(NSString *label, id scene) {
            if (!scene) { DMLog([NSString stringWithFormat:@"[sceneinfo] %@: no scene", label]); return; }
            @try {
                id settings = [scene valueForKey:@"settings"];
                long long mode = -1; if ([settings respondsToSelector:NSSelectorFromString(@"interfaceOrientationMode")]) mode = ((long long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientationMode"));
                CGRect frame = [settings respondsToSelector:NSSelectorFromString(@"frame")] ? ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")) : CGRectZero;
                DMLog([NSString stringWithFormat:@"[sceneinfo] %@: %@ orientationMode %lld frame %@", label, [scene valueForKey:@"identifier"], mode, NSStringFromCGRect(frame)]);
            } @catch (id e) { DMLog([NSString stringWithFormat:@"[sceneinfo] %@: exception", label]); }
        };
        UIView *w = DMTopWindow();
        describe(@"windowed", w ? [w valueForKey:@"scene"] : nil);
        SBApplication *front = DMFrontApp();
        id mainScene = nil;
        for (NSString *k in @[@"mainScene", @"_mainScene", @"scene"]) { @try { mainScene = [front valueForKey:k]; } @catch (id e) {} if (mainScene) break; }
        describe(@"front app", mainScene);
    }
    else if ([cmd hasPrefix:@"frontscene_"]) {   // frontscene_<x>_<y>_<w>_<h>_<swap 0/1>: move the FULL-SCREEN app's scene to that frame (no MilkyWay window involved)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        NSString *bid = [DMFrontApp() bundleIdentifier];
        id scene = nil;
        scene = bid.length ? DMSceneForBundle(bid) : nil;
        if (q.count < 5 || !scene) { DMLog([NSString stringWithFormat:@"[frontscene] no scene for %@ (known: %lu)", bid, (unsigned long)gSceneByID.count]); }
        else {
            CGFloat w = [q[2] doubleValue], h = [q[3] doubleValue];
            CGRect frame = [q[4] boolValue] ? CGRectMake([q[0] doubleValue], [q[1] doubleValue], h, w) : CGRectMake([q[0] doubleValue], [q[1] doubleValue], w, h);
            BOOL ok = DMSetSceneFrame(scene, frame);
            DMLog([NSString stringWithFormat:@"[frontscene] %@ scene frame %@ sent=%d", bid, NSStringFromCGRect(frame), ok]);
        }
    }
    else if ([cmd hasPrefix:@"clsmethods_"]) {   // clsmethods_<Class>_<keyword>: selectors of that class (and its superclasses) containing the keyword
        NSArray *parts = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        if (parts.count == 2) {
            for (Class c = objc_getClass([parts[0] UTF8String]); c && c != [NSObject class]; c = class_getSuperclass(c)) {
                unsigned n = 0; Method *ms = class_copyMethodList(c, &n);
                NSMutableArray *hits = [NSMutableArray array];
                for (unsigned i = 0; i < n; i++) { NSString *s = NSStringFromSelector(method_getName(ms[i])); if ([s rangeOfString:parts[1] options:NSCaseInsensitiveSearch].location != NSNotFound) [hits addObject:s]; }
                free(ms);
                if (hits.count) DMLog([NSString stringWithFormat:@"[clsmethods] %@: %@", NSStringFromClass(c), [hits componentsJoinedByString:@" "]]);
            }
        }
    }
    else if ([cmd isEqualToString:@"deacttest"]) {   // which bit is which deactivation reason
        UIView *w = DMTopWindow();
        id scene = w ? [w valueForKey:@"scene"] : nil;
        id settings = scene ? [scene valueForKey:@"settings"] : nil;
        SEL setter = NSSelectorFromString(@"setDeactivationReasons:");
        DMLog([NSString stringWithFormat:@"[deacttest] settings %@ responds %d", NSStringFromClass([settings class]), [settings respondsToSelector:setter]]);
        for (int bit = 0; bit < 40 && settings; bit++) {
            id m = [settings mutableCopy];
            if (![m respondsToSelector:setter]) break;
            ((void (*)(id, SEL, unsigned long long))objc_msgSend)(m, setter, 1ULL << bit);
            NSString *d = [NSString stringWithFormat:@"%@", m];
            NSRange r = [d rangeOfString:@"deactivationReasons = "];
            if (r.location != NSNotFound) DMLog([NSString stringWithFormat:@"[deacttest] bit %d (%llu) -> %@", bit, 1ULL << bit, [[d substringFromIndex:r.location] componentsSeparatedByString:@";"][0]]);
        }
    }
    else if ([cmd isEqualToString:@"modetest"]) {   // which number is which interfaceOrientationMode
        UIView *w = DMTopWindow();
        id scene = w ? [w valueForKey:@"scene"] : nil;
        id settings = scene ? [scene valueForKey:@"settings"] : nil;
        for (long long v = 0; v <= 4 && settings; v++) {
            id m = [settings mutableCopy];
            if (![m respondsToSelector:NSSelectorFromString(@"setInterfaceOrientationMode:")]) { DMLog(@"[modetest] no setter"); break; }
            ((void (*)(id, SEL, long long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientationMode:"), v);
            NSString *d = [NSString stringWithFormat:@"%@", m];
            NSRange r = [d rangeOfString:@"interfaceOrientationMode = "];
            DMLog([NSString stringWithFormat:@"[modetest] %lld -> %@", v, r.location != NSNotFound ? [[d substringFromIndex:r.location] componentsSeparatedByString:@";"][0] : @"(not in description)"]);
        }
        for (NSNumber *n in @[@99, @100, @101, @102, @200]) {
            long long v = n.longLongValue;
            id m = [settings mutableCopy];
            ((void (*)(id, SEL, long long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientationMode:"), v);
            NSString *d = [NSString stringWithFormat:@"%@", m];
            NSRange r = [d rangeOfString:@"interfaceOrientationMode = "];
            DMLog([NSString stringWithFormat:@"[modetest] %lld -> %@", v, r.location != NSNotFound ? [[d substringFromIndex:r.location] componentsSeparatedByString:@";"][0] : @"(not in description)"]);
        }
    }
    else if ([cmd hasPrefix:@"scenetest_"]) {   // scenetest_<w>_<h>[_<orientation>]: push a new frame to the top window's FBScene the way Aerial does
        NSArray *parts = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        UIView *w = DMTopWindow();
        id scene = w ? [w valueForKey:@"scene"] : nil;
        if (!scene || parts.count < 2) { DMLog(@"[scene] no window/scene or bad args"); }
        else {
            CGRect frame = CGRectMake(0, 0, [parts[0] doubleValue], [parts[1] doubleValue]);
            NSMutableString *info = [NSMutableString stringWithFormat:@"[scene] %@ responds:", NSStringFromClass([scene class])];
            for (NSString *s in @[@"settings", @"clientSettings", @"updateSettings:", @"updateSettings:withTransitionContext:", @"updateSettings:withTransitionContext:completion:", @"mutableSettings", @"accessibilitySceneFrame"])
                [info appendFormat:@" %@=%d", s, [scene respondsToSelector:NSSelectorFromString(s)]];
            DMLog(info);
            @try {
                id settings = [scene valueForKey:@"settings"];
                id mutable = [settings mutableCopy];
                DMLog([NSString stringWithFormat:@"[scene] settings %@ mutable %@ frame before %@", NSStringFromClass([settings class]), NSStringFromClass([mutable class]), NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")))]);
                ((void (*)(id, SEL, CGRect))objc_msgSend)(mutable, NSSelectorFromString(@"setFrame:"), frame);
                if (parts.count > 2 && [mutable respondsToSelector:NSSelectorFromString(@"setInterfaceOrientation:")])
                    ((void (*)(id, SEL, long long))objc_msgSend)(mutable, NSSelectorFromString(@"setInterfaceOrientation:"), [parts[2] longLongValue]);
                SEL two = NSSelectorFromString(@"updateSettings:withTransitionContext:");
                SEL one = NSSelectorFromString(@"updateSettings:");
                if ([scene respondsToSelector:two]) { ((void (*)(id, SEL, id, id))objc_msgSend)(scene, two, mutable, nil); DMLog(@"[scene] updateSettings:withTransitionContext: sent"); }
                else if ([scene respondsToSelector:one]) { ((void (*)(id, SEL, id))objc_msgSend)(scene, one, mutable); DMLog(@"[scene] updateSettings: sent"); }
                else DMLog(@"[scene] no update selector");
            } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[scene] exception %@", e]); }
        }
    }
    else if ([cmd hasPrefix:@"scenefit_"]) {   // scenefit_<a>_<b>: scene frame a x b, content shown 1:1 (calibration)
        NSArray *parts = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        UIView *w = DMTopWindow();
        id scene = w ? [w valueForKey:@"scene"] : nil;
        if (scene && parts.count == 2) {
            BOOL ok = DMSetSceneFrame(scene, CGRectMake(0, 0, [parts[0] doubleValue], [parts[1] doubleValue]));
            UIView *content = [w valueForKey:@"contentView"], *main = [w valueForKey:@"mainView"];
            content.transform = CGAffineTransformIdentity;
            content.frame = CGRectMake(0, 0, main.bounds.size.width, main.bounds.size.height);
            DMLog([NSString stringWithFormat:@"[scenefit] frame %@x%@ sent=%d, main %@", parts[0], parts[1], ok, NSStringFromCGSize(main.bounds.size)]);
        }
    }
    else if ([cmd isEqualToString:@"winrotate"]) {   // experiment: MilkyWay's own rotate
        UIView *w = DMTopWindow();
        if (w) { DMLog([NSString stringWithFormat:@"[mw] rotateWindow: on %@", NSStringFromCGRect(w.frame)]); ((void (*)(id, SEL, id))objc_msgSend)(w, NSSelectorFromString(@"rotateWindow:"), nil); }
    }
    else if ([cmd isEqualToString:@"winfit"]) { UIView *w = DMTopWindow(); if (w) DMFitWindowContent(w, YES); }
    else if ([cmd isEqualToString:@"winfitb"]) { UIView *w = DMTopWindow(); if (w) DMFitWindowContent(w, NO); }
    else if ([cmd isEqualToString:@"winupdate"]) {   // experiment: tell MilkyWay the content area changed
        UIView *w = DMTopWindow();
        UIView *main = w ? [w valueForKey:@"mainView"] : nil;
        if (main) {
            CGRect r = main.frame;
            DMLog([NSString stringWithFormat:@"[winstate] calling updateContentViewFrame: %@", NSStringFromCGRect(r)]);
            ((void (*)(id, SEL, CGRect))objc_msgSend)(w, NSSelectorFromString(@"updateContentViewFrame:"), r);
        }
    }
    else if ([cmd hasPrefix:@"layout-"]) DMWindowLayout([cmd substringFromIndex:7]);
    else if ([cmd isEqualToString:@"active"]) DMLog([NSString stringWithFormat:@"[debug] active app %@, front app %@, windows in front %d, top window %@", [DMActiveApp() bundleIdentifier], [DMFrontApp() bundleIdentifier], DMWindowsInFront(), [(AXWindowView *)DMTopWindow() bundleIdentifier]]);
    else if ([cmd isEqualToString:@"close"]) DMCloseOverlay();
    else if ([cmd isEqualToString:@"light"]) gDebugStyle = 1;
    else if ([cmd isEqualToString:@"dark"]) gDebugStyle = 2;
    else if ([cmd isEqualToString:@"system"]) gDebugStyle = 0;
    else if ([cmd hasPrefix:@"a5borigin_"]) {   // a5borigin_<bundle>_<oy>: EXPERIMENT: move the stage's bounds origin (its content shifts, its frame stays) and log where Aerial lays the holder out
        NSString *rest = [cmd substringFromIndex:10];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (us.location == NSNotFound) return;
        UIView *stage = DMStageForBundle([rest substringToIndex:us.location]);
        if (!stage) return;
        CGRect b = stage.bounds; b.origin.y = [[rest substringFromIndex:us.location + 1] doubleValue]; stage.bounds = b;
        [stage setNeedsLayout]; [stage layoutIfNeeded];
        __weak UIView *ws = stage;
        for (NSNumber *t in @[@0.0, @0.3, @1.5]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *st = ws; if (!st) return;
            UIView *in = DMStageInnerView(st);
            DMLog([NSString stringWithFormat:@"[a5borigin] +%.1f s: stage frame %@ bounds %@ holder %@ handles BL %@", t.doubleValue, NSStringFromCGRect(st.frame), NSStringFromCGRect(st.bounds), NSStringFromCGRect(in.frame), NSStringFromCGRect(((UIView *)DMStageValue(st, @[@"_handleBL"])).frame)]);
        });
    }
    else if ([cmd hasPrefix:@"smgeo_"]) {   // smgeo_<bundle>_<cx>_<cy>[_<w>_<h>]: Stage Manager -- move (and size) that window: normalized center / size
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        if (q.count < 3) return;
        DMSMSetWindowGeometry(DMSMDebugKey(q[0]), CGPointMake([q[1] doubleValue], [q[2] doubleValue]), q.count >= 5 ? CGSizeMake([q[3] doubleValue], [q[4] doubleValue]) : CGSizeZero);
    }
    else if ([cmd isEqualToString:@"smchrome"]) {   // smchrome: the title bar pass on every window card now, with why (debug)
        Class cc = objc_getClass("SBFluidSwitcherItemContainer");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            for (NSUInteger i = 0; i < todo.count && i < 3000; i++) {
                UIView *v = todo[i];
                if (cc && [v isKindOfClass:cc]) {
                    DMSMChrome(v);
                    UIView *bar = objc_getAssociatedObject(v, kSMBarKey);
                    DMLog([NSString stringWithFormat:@"[smchrome] card %@ (%@) id %@ window %@ frame %@ tr %@ -> bar %@", NSStringFromClass([v class]), DMSMCardBundle(v), v.accessibilityIdentifier, NSStringFromClass([v.window class]), NSStringFromCGRect(v.frame), NSStringFromCGAffineTransform(v.transform), bar ? (bar.hidden ? @"hidden" : NSStringFromCGRect(bar.frame)) : @"none"]);
                }
                [todo addObjectsFromArray:v.subviews];
            }
        }
    }
#if DEBUG
    else if ([cmd hasPrefix:@"fstrace_"]) DMFSTraceStart([[cmd substringFromIndex:8] doubleValue]);   // fstrace_<seconds>: who gives a window which sizing policy (read-only)
    else if ([cmd hasPrefix:@"swtrace_"]) DMSWTraceStart([[cmd substringFromIndex:8] doubleValue]);
    else if ([cmd hasPrefix:@"kbtrace_"]) DMKBTraceStart([[cmd substringFromIndex:8] doubleValue]);   // kbtrace_<seconds>: who asks for the keyboard focus (read-only)
    else if ([cmd hasPrefix:@"dotstrace_"]) DMDotsTraceStart([[cmd substringFromIndex:10] doubleValue]);   // dotstrace_<seconds>: who sets the multitasking dots' alpha (read-only)   // swtrace_<seconds>: who takes app layouts / windows out of the App Switcher (read-only)
    else if ([cmd hasPrefix:@"ptrtrace_"]) DMPTRTraceStart([[cmd substringFromIndex:9] doubleValue]);   // ptrtrace_<seconds>: the system pointer interaction's window-edge resize zones (read-only)
    else if ([cmd hasPrefix:@"stubsel_"]) {   // stubsel_<base hex>_<offset hex>,...: the selector each objc_msgSend stub at base+offset sends (adrp/ldr x1 decoded; debug, read-only)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        uintptr_t base = (uintptr_t)strtoull([q[0] UTF8String], NULL, 16);
        NSMutableString *out = [NSMutableString stringWithString:@"[stubsel]"];
        for (NSString *o in [q[1] componentsSeparatedByString:@","]) {
            uintptr_t a = base + (uintptr_t)strtoull(o.UTF8String, NULL, 16);
            Dl_info di; if (!dladdr((void *)a, &di)) { [out appendFormat:@" %@=?", o]; continue; }
            const uint32_t *ins = (const uint32_t *)a;
            const char *name = NULL;
            for (int i = 0; i < 6 && !name; i++) {   // (find "adrp x1" then "ldr x1, [x1, #imm]")
                uint32_t w = ins[i];
                if ((w & 0x9F00001F) == 0x90000001) {
                    int64_t imm = ((int64_t)((w >> 5) & 0x7FFFF) << 2) | ((w >> 29) & 3);
                    if (imm & (1LL << 20)) imm -= (1LL << 21);
                    uintptr_t page = ((uintptr_t)&ins[i] & ~(uintptr_t)0xFFF) + (uintptr_t)(imm << 12);
                    uint32_t l = ins[i + 1];
                    if ((l & 0xFFC003FF) == 0xF9400021) {
                        uintptr_t ref = page + (((l >> 10) & 0xFFF) * 8);
                        SEL sel = *(SEL *)ref;
                        name = sel ? sel_getName(sel) : NULL;
                    }
                }
            }
            [out appendFormat:@" %@=%s", o, name ?: (di.dli_sname ?: "?")];
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"ptrask_"]) {   // ptrask_<x>_<y>: ask SpringBoard's system pointer interaction manager for the region at that screen point (interface orientation), as a
                                             // pointer hovering there would (a synthetic region request on the switcher window; debug -- with ptrtrace_ on, the page / helper lines follow)
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        UIWindow *win = nil; for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBMainSwitcherWindow"]) { win = w; break; }
        id mgr = win.windowScene && [win.windowScene respondsToSelector:NSSelectorFromString(@"systemPointerInteractionManager")] ? DMCall(win.windowScene, @"systemPointerInteractionManager") : nil;
        SEL ask = NSSelectorFromString(@"pointerInteraction:window:regionForRequest:defaultRegion:");
        if (q.count < 2 || !win || ![mgr respondsToSelector:ask]) { DMLog([NSString stringWithFormat:@"[ptrask] no switcher window (%@) or manager (%@)", win, mgr]); return; }
        CGPoint sp = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
        CGPoint wp = [win convertPoint:sp fromCoordinateSpace:(win.screen ?: [UIScreen mainScreen]).coordinateSpace];
        UIPointerInteraction *inter = nil; for (id i in win.interactions) if ([i isKindOfClass:[UIPointerInteraction class]]) { inter = i; break; }
        if (!inter) { static UIPointerInteraction *spare; if (!spare) spare = [[UIPointerInteraction alloc] initWithDelegate:nil]; inter = spare; }
        UIPointerRegionRequest *req = [[UIPointerRegionRequest alloc] init];
        SEL setLoc = NSSelectorFromString(@"setLocation:");
        if ([req respondsToSelector:setLoc]) ((void (*)(id, SEL, CGPoint))objc_msgSend)(req, setLoc, wp);
        UIPointerRegion *def = [UIPointerRegion regionWithRect:win.bounds identifier:nil];
        id r = nil; @try { r = ((id (*)(id, SEL, id, id, id, id))objc_msgSend)(mgr, ask, inter, win, req, def); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ptrask] threw %@", e.reason]); }
        UIView *av = [mgr respondsToSelector:NSSelectorFromString(@"activePointerRegionView")] ? DMCall(mgr, @"activePointerRegionView") : nil;
        id style = nil;
        SEL st = NSSelectorFromString(@"pointerInteraction:window:styleForRegion:");
        if (r && [mgr respondsToSelector:st]) @try { style = ((id (*)(id, SEL, id, id, id))objc_msgSend)(mgr, st, inter, win, r); } @catch (NSException *e) {}
        DMLog([NSString stringWithFormat:@"[ptrask] screen %@ (window %@): region %@ id %@, active view %@, style %@", NSStringFromCGPoint(sp), NSStringFromCGPoint(wp), r ? NSStringFromCGRect([(UIPointerRegion *)r rect]) : @"nil",
            r ? [(UIPointerRegion *)r identifier] : @"-", av ? NSStringFromClass([av class]) : @"none", style ? [[style description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"nil"]);
        {   // (the resize gesture's side: the container SpringBoard would resize with the pointer now, and the padded hit rect its gesture uses)
            UIView *front = DMSMCardFor(DMSMFrontWindowKey());
            id svc = front && [front respondsToSelector:@selector(delegate)] ? DMCall(front, @"delegate") : nil;   // (the switcher: the containers' delegate)
            if (![svc respondsToSelector:NSSelectorFromString(@"itemContainerToResizeUsingPointer")]) { svc = nil; for (UIViewController *vc = win.rootViewController; vc && !svc; ) { if ([NSStringFromClass([vc class]) containsString:@"FluidSwitcherViewController"]) svc = vc; vc = vc.childViewControllers.firstObject; } }
            id gm = svc && [svc respondsToSelector:NSSelectorFromString(@"_gestureManager")] ? DMCall(svc, @"_gestureManager") : nil;
            SEL pad = NSSelectorFromString(@"_paddedHitTestRectForItemContainer:forPointerTouch:");
            CGRect pr = gm && front && [gm respondsToSelector:pad] ? ((CGRect (*)(id, SEL, id, BOOL))objc_msgSend)(gm, pad, front, YES) : CGRectNull;
            id resizing = svc && [svc respondsToSelector:NSSelectorFromString(@"itemContainerToResizeUsingPointer")] ? DMCall(svc, @"itemContainerToResizeUsingPointer") : nil;
            SEL hov = NSSelectorFromString(@"pointerIsHoveringOverEdge");
            unsigned long long edge = front && [front respondsToSelector:hov] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(front, hov) : 0;
            DMLog([NSString stringWithFormat:@"[ptrask]   front card %@ (frame %@): hovering edge %llu, container to resize with the pointer %@, padded pointer hit rect %@ (in %@)", front ? DMSMCardKey(front) : @"-",
                front ? NSStringFromCGRect(front.frame) : @"-", edge, resizing ? DMSMCardKey(resizing) ?: NSStringFromClass([resizing class]) : @"none", NSStringFromCGRect(pr), front.superview ? NSStringFromClass([front.superview class]) : @"-"]);
        }
        SEL exitSel = NSSelectorFromString(@"pointerInteraction:window:willExitRegion:animator:");
        if (r && [mgr respondsToSelector:exitSel] && ![q.lastObject isEqualToString:@"stay"]) @try { ((void (*)(id, SEL, id, id, id, id))objc_msgSend)(mgr, exitSel, inter, win, r, nil); } @catch (NSException *e) {}
    }
    else if ([cmd isEqualToString:@"ptrstate"]) DMSMDebugPtrState();   // ptrstate: per window with our title bar, the edge its container marks as hovered, the window
                                                                     // SpringBoard would resize with the next pointer press, and whether our bar's drag leaves a pointer press alone now (read-only)
    else if ([cmd hasPrefix:@"openurl_"]) DMOpenURL([cmd substringFromIndex:8], @"debug trigger");   // openurl_<url>: open a URL as our menus do, e.g. a Settings page
                                                                                                    // (prefs:root=MSBD_PL_MacStatusBarPrefs&path=...; debug)
    else if ([cmd hasPrefix:@"uiopenurl_"]) {   // uiopenurl_<url>: open a URL with -[UIApplication openURL:options:completionHandler:] in SpringBoard, as the crash notice's Report a Problem does (loader/CrashNotice.m)
        NSURL *u = [NSURL URLWithString:[cmd substringFromIndex:10]];
        [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:^(BOOL ok) { DMLog([NSString stringWithFormat:@"[debug] uiopenurl %@: %d", u.scheme, ok]); }];
    }
#endif
    else if ([cmd hasPrefix:@"smzoom_"]) DMSMToggleZoom(DMSMDebugKey([cmd substringFromIndex:7]));   // smzoom_<bundle>[@<n>]: the green button's Zoom toggle on that window
    else if ([cmd hasPrefix:@"smfront_"]) DMSMBringToFront(DMSMDebugKey([cmd substringFromIndex:8]));   // smfront_<bundle>[@<n>]: that window to the front of its stage, as a Dock tap on an app already there brings it (DMSMAddToStage)
    else if ([cmd isEqualToString:@"smwins"]) DMSMDebugWindows();   // smwins: every recent stage's windows by key (M-2), front, full screen, minimized
#if DEBUG
    else if ([cmd isEqualToString:@"iconsub"]) {   // iconsub: the icons' own layer sublayer transforms, counted by value (Atria's icon scale lies there, a side Dock's turn on top): the Home Screen's page on screen and the Dock -- read-only, no names
        Class ic = objc_getClass("SBIconView");
        NSMutableString *o = [NSMutableString stringWithString:@"[iconsub]"];
        void (^count)(NSString *, NSArray<UIView *> *) = ^(NSString *what, NSArray<UIView *> *views) {
            NSMutableDictionary<NSString *, NSNumber *> *seen = [NSMutableDictionary dictionary]; NSUInteger n = 0;
            for (UIView *v in views) {
                if (!ic || ![v isKindOfClass:ic] || v.hidden) continue;
                CATransform3D t = v.layer.sublayerTransform; n++;
                NSString *k = [NSString stringWithFormat:@"{%.4f %.4f %.4f %.4f}", t.m11, t.m12, t.m21, t.m22];
                seen[k] = @(seen[k].integerValue + 1);
            }
            [o appendFormat:@" %@: %lu icons", what, (unsigned long)n];
            for (NSString *k in [seen.allKeys sortedArrayUsingSelector:@selector(compare:)]) [o appendFormat:@" %@ x%@", k, seen[k]];
            [o appendString:@";"];
        };
        UIViewController *rfc = DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"rootFolderController");
        UIView *rfv = DMCall(rfc, @"rootFolderView") ?: DMCall(rfc, @"folderView");
        UIView *list = DMCall(rfv, @"currentIconListView");
        count(@"the Home Screen's page on screen", [list isKindOfClass:[UIView class]] ? list.subviews : @[]);
        NSMutableArray<UIView *> *dock = [NSMutableArray array];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if (ic && [v isKindOfClass:ic]) [dock addObject:v]; else [todo addObjectsFromArray:v.subviews]; }
        }
        count(@"the Dock", dock);
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"dsdock"]) {   // dsdock: every Dock icon: where it is on the screen, and what a touch at its middle would reach through the turned Dock
        Class ic = objc_getClass("SBIconView");
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            id<UICoordinateSpace> scr = w.screen.coordinateSpace;
            NSMutableString *o = [NSMutableString stringWithFormat:@"[dsdock] window %@ hidden %d level %.0f transform %@", NSStringFromCGRect(w.bounds), w.hidden, w.windowLevel, NSStringFromCGAffineTransform(w.transform)];
            UIViewController *root = w.rootViewController;
            for (UIViewController *child in root.childViewControllers) if ([child isKindOfClass:objc_getClass("SBFloatingDockRootViewController")]) root = child;   // (15.6.1: a child of the window's own)
            id dvc = nil; @try { dvc = [root valueForKey:@"floatingDockViewController"]; } @catch (id x) {}
            UIView *host = [dvc isKindOfClass:[UIViewController class]] ? ((UIViewController *)dvc).view : nil;
            UIView *dv = nil; @try { dv = [dvc valueForKey:@"dockView"]; } @catch (id x) {}
            [o appendFormat:@"\n  root view %@ bounds %@; host %@ bounds %@ center %@ transform %@; dock view bounds %@ center %@ transform %@; on screen %@", NSStringFromClass([root.view class]), NSStringFromCGRect(root.view.bounds), NSStringFromClass([host class]), NSStringFromCGRect(host.bounds), NSStringFromCGPoint(host.center), NSStringFromCGAffineTransform(host.transform), NSStringFromCGRect(dv.bounds), NSStringFromCGPoint(dv.center), NSStringFromCGAffineTransform(dv.transform), dv ? NSStringFromCGRect([dv convertRect:dv.bounds toCoordinateSpace:scr]) : @"-"];
            NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w]; int n = 0, bad = 0;
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject];
                NSString *cn = NSStringFromClass([v class]);
                if ([cn isEqualToString:@"SBFloatingDockPlatterView"]) [o appendFormat:@"\n  platter bounds %@ on screen %@", NSStringFromCGRect(v.bounds), NSStringFromCGRect([v convertRect:v.bounds toCoordinateSpace:scr])];
                BOOL isIcon = (ic && [v isKindOfClass:ic]) || [cn isEqualToString:@"DMFinderIconView"] || [cn isEqualToString:@"DMDownloadsIconView"] || [cn isEqualToString:@"DMTrashIconView"];
                if (!isIcon) { [todo addObjectsFromArray:v.subviews]; continue; }
                if (v.hidden || v.bounds.size.width < 5.0) continue;
                CGRect r = [v convertRect:v.bounds toCoordinateSpace:scr];
                CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
                UIView *hit = [w hitTest:[w convertPoint:c fromCoordinateSpace:scr] withEvent:nil];
                UIView *a = hit; while (a && a != v) a = a.superview;
                id icon = nil; if (ic && [v isKindOfClass:ic]) @try { icon = [v valueForKey:@"icon"]; } @catch (id x) {}
                NSString *name = nil; @try { name = [icon valueForKey:@"applicationBundleID"]; } @catch (id x) {}
                n++; if (!a) bad++;
                [o appendFormat:@"\n  %@ %@ on screen %.0f,%.0f %.0f x %.0f; a touch at its middle reaches %@ (%@)", cn, name ?: NSStringFromClass([icon class]), r.origin.x, r.origin.y, r.size.width, r.size.height, NSStringFromClass([hit class]), a ? @"ok" : @"ANOTHER VIEW"];
            }
            [o appendFormat:@"\n  %d icons, %d reached by a touch at their middle", n, n - bad];
            DMLog(o);
        }
    }
    else if ([cmd isEqualToString:@"dsptr"]) {   // dsptr: the pointer on the screen, Apple's pointer reveal and whether the Dock is out
        id svc = DMCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
        CGPoint n = svc ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel_registerName("globalPointerPosition")) : CGPointZero;
        long or = DMRealInterfaceOrientation(); CGSize s = [UIScreen mainScreen].bounds.size, nat = CGSizeMake(MIN(s.width, s.height), MAX(s.width, s.height));
        CGPoint p = MSBDDockPointerOnScreen(n, or, nat);
        id ctrl = DMFloatingDockController();
        NSMutableString *o = [NSMutableString stringWithFormat:@"[dsptr] pointer native %@ -> screen %@, orientation %ld; controller %@", NSStringFromCGPoint(n), NSStringFromCGPoint(p), or, NSStringFromClass([ctrl class])];
        #define DSB(name) ([ctrl respondsToSelector:NSSelectorFromString(@name)] && ((BOOL (*)(id, SEL))objc_msgSend)(ctrl, NSSelectorFromString(@name)))
        [o appendFormat:@", presented %d, fully %d, by pointer %d", DSB("isFloatingDockPresented"), DSB("isFloatingDockFullyPresented"), DSB("wasFloatingDockPresentedByPointer")];
        #undef DSB
        Ivar iv = ctrl ? class_getInstanceVariable(object_getClass(ctrl), "_presentFloatingDockIndirectPanGestureRecognizer") : NULL;
        id g = iv ? object_getIvar(ctrl, iv) : nil;
        if (g) {
            unsigned long e = [g respondsToSelector:NSSelectorFromString(@"edges")] ? ((unsigned long (*)(id, SEL))objc_msgSend)(g, NSSelectorFromString(@"edges")) : 0;
            unsigned long ae = [g respondsToSelector:NSSelectorFromString(@"activatedEdge")] ? ((unsigned long (*)(id, SEL))objc_msgSend)(g, NSSelectorFromString(@"activatedEdge")) : 0;
            [o appendFormat:@"; recognizer %@ edges %lu activated %lu state %ld view %@ enabled %d", NSStringFromClass([g class]), e, ae, (long)((UIGestureRecognizer *)g).state, NSStringFromClass([((UIGestureRecognizer *)g).view class]), ((UIGestureRecognizer *)g).enabled];
        } else [o appendString:@"; no recognizer"];
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"hsread"]) DMHSRead();
    else if ([cmd isEqualToString:@"hshit"]) DMHSHit();   // hshit: the page that shows: a touch and a drop at each icon's middle, by code (read-only)   // hsread: the Home Screen's pages, icons, folders, widgets and page dots against the Dock at its side (read-only)
    else if ([cmd isEqualToString:@"dsread"]) {   // dsread: every open window of the stage as drawn on the screen, against the screen, the usable area and Stage Manager's stage area
        CGSize scr = [UIScreen mainScreen].bounds.size;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[dsread] screen %@ side %d usable %@ desk %@", NSStringFromCGSize(scr), DMDockSideNow(scr), NSStringFromCGRect(DMUsableArea()), NSStringFromCGRect(DMSMUsableAreaForIdentity(nil, NULL))];
        NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
        for (NSString *k in frames) {
            CGRect f = frames[k].CGRectValue;
            [o appendFormat:@"\n  %@ window %@ -> x %.1f..%.1f y %.1f..%.1f (right gap %.1f, bottom gap %.1f, left gap %.1f)", DMSMKeyText(k), NSStringFromCGRect(f), CGRectGetMinX(f), CGRectGetMaxX(f), CGRectGetMinY(f), CGRectGetMaxY(f), scr.width - CGRectGetMaxX(f), scr.height - CGRectGetMaxY(f), CGRectGetMinX(f)];
        }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"smfit"]) DMSMFitDebugState();   // smfit: Fit to Window's memory with the Stage Manager engine -- the tiles, No Fit, full screen's, the desktops remembered (read-only)
    else if ([cmd isEqualToString:@"smgtx"]) {   // smgtx: the switcher gesture transactions the gesture hold counts (SMGestureHold.h) and SpringBoard's own words for each (read-only)
        NSArray *txs = gSMGestureTxs.allObjects;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[smgesture] %lu transaction(s) held, %lu write(s) waiting, hooked %d", (unsigned long)txs.count, (unsigned long)gSMAfterGesture.count, gSMGestureHooked];
        for (id t in txs) { NSString *d = [[t description] stringByReplacingOccurrencesOfString:@"\n" withString:@" | "]; [out appendFormat:@"\n  %@ %p: %@", NSStringFromClass([t class]), t, [d substringToIndex:MIN(d.length, (NSUInteger)1200)]]; }
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"snapinfo"]) {   // snapinfo: what a window let go now would snap against (1.7.3 item 3): the desktop, every window as drawn, the distances; Stage Manager's own snap padding (read-only)
        NSMutableArray *lines = [NSMutableArray array];
        if (DMSMEngine()) {
            NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
            for (NSString *k in frames) [lines addObject:[NSString stringWithFormat:@"%@ %@", DMSMKeyText(k), NSStringFromCGRect(frames[k].CGRectValue)]];
            [lines addObject:[NSString stringWithFormat:@"desktop %@", NSStringFromCGRect(DMSMUsableAreaForIdentity(nil, NULL))]];
        } else {
            for (UIView *st in DMAerialStages()) [lines addObject:[NSString stringWithFormat:@"%@ %@%@", DMStageBundle(st), NSStringFromCGRect(DMSnapWindowOf(st)), DMStageMinimized(st) || st.hidden ? @" (minimized / hidden: not a neighbour)" : @""]];
            [lines addObject:[NSString stringWithFormat:@"desktop %@", NSStringFromCGRect(DMUsableArea())]];
        }
        id sw = DMCall(objc_getClass("SBAppSwitcherDomain"), @"rootSettings"), cs = DMCall(sw, @"chamoisSettings"), pad = DMCall(cs, @"embeddedDisplaySnapPaddingSettings");
        NSString *apple = @"-";
        @try { if (pad) apple = [NSString stringWithFormat:@"edgePadding %@, singleAppCenterPadding %@, multiAppCenterPadding %@, fullScreenSnapPadding %@", [pad valueForKey:@"edgePadding"], [pad valueForKey:@"singleAppCenterPadding"], [pad valueForKey:@"multiAppCenterPadding"], [pad valueForKey:@"fullScreenSnapPadding"]]; } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[snapinfo] engine %d (SM %d), off %d; ours: move %.0f, resize %.0f, gap %.0f; Stage Manager's own snap padding: %@\n[snapinfo] %@", (int)DMActiveEngine(), DMSMEngine(), DMSnapOff(), kMSBDSnapMoveDistance, kMSBDSnapResizeDistance, kMSBDSnapGap, apple, [lines componentsJoinedByString:@"\n[snapinfo] "]]);
    }
    else if ([cmd isEqualToString:@"turninfo"]) {   // turninfo: what a turn would do with each window now (1.7.4, TurnPlace.h): its frame, the layout noted, the places kept per shape (read-only)
        NSMutableArray *lines = [NSMutableArray array];
        CGSize scr = [UIScreen mainScreen].bounds.size;
        if (DMSMEngine()) {
            NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
            for (NSString *k in frames) [lines addObject:[NSString stringWithFormat:@"on screen %@ %@", DMSMKeyText(k), NSStringFromCGRect(frames[k].CGRectValue)]];
            for (NSString *k in gSMTurnFrames) [lines addObject:[NSString stringWithFormat:@"kept %@: layout %@, P %@, L %@", DMSMKeyText(k), DMSMTurnLayouts()[k] ?: @"-",
                gSMTurnFrames[k][@"P"] ? NSStringFromCGRect([gSMTurnFrames[k][@"P"] CGRectValue]) : @"-", gSMTurnFrames[k][@"L"] ? NSStringFromCGRect([gSMTurnFrames[k][@"L"] CGRectValue]) : @"-"]];
            for (NSString *k in DMSMTurnLayouts()) if (!gSMTurnFrames[k]) [lines addObject:[NSString stringWithFormat:@"kept %@: layout %@ (no place noted since the start)", DMSMKeyText(k), gSMTurnLayout[k]]];
            for (id al in DMSMRecentStages()) {
                if (!DMSMIsMainIdentity(DMSMStageDisplayIdentity(al))) continue;
                NSDictionary *m = DMSMStageItemsMap(al);
                for (id it in m) {
                    DMSMAttributedSize sz = { CGSizeZero, CGRectZero, 0 }; CGPoint c = CGPointZero;
                    BOOL hs = DMSMAttrAttributedSize(m[it], &sz), hc = DMSMAttrCenter(m[it], &c);
                    CGSize pts = hs ? DMSMFitSizeInPoints(sz.normalizedSize, sz.referenceBounds, sz.type, scr) : CGSizeZero;
                    [lines addObject:[NSString stringWithFormat:@"stage %p %@: %@ x %@ pt at centre %@ (full screen %d, minimized %d)", al, DMSMKeyText(DMSMItemKey(it)), hs ? @(round(pts.width)) : @"?", hs ? @(round(pts.height)) : @"?",
                        hc ? NSStringFromCGPoint(CGPointMake(round(c.x * scr.width), round(c.y * scr.height))) : @"?", DMSMAttrsFullScreen(m[it]), DMSMIsMinimized(DMSMItemKey(it))]];
                }
            }
            [lines addObject:[NSString stringWithFormat:@"desktop %@", NSStringFromCGRect(DMSMUsableAreaForIdentity(nil, NULL))]];
        } else {
            for (UIView *st in DMAerialStagesAll()) {
                NSDictionary *by = objc_getAssociatedObject(st, kStageByOrientKey);
                [lines addObject:[NSString stringWithFormat:@"%@ %@ (drawn %@)%@: layout %@, P %@, L %@", DMStageBundle(st), NSStringFromCGRect(st.frame), NSStringFromCGRect(DMSnapWindowOf(st)),
                    DMStageMinimized(st) || st.hidden ? @" minimized / hidden" : @"", objc_getAssociatedObject(st, kStageLayoutNameKey) ?: @"-",
                    by[@"P"] ? NSStringFromCGRect([by[@"P"] CGRectValue]) : @"-", by[@"L"] ? NSStringFromCGRect([by[@"L"] CGRectValue]) : @"-"]];
            }
            for (int i = 0; i < kMSBDTurnLayoutCount; i++) [lines addObject:[NSString stringWithFormat:@"layout %s %@", kMSBDTurnLayouts[i], NSStringFromCGRect(DMLayoutFrame(@(kMSBDTurnLayouts[i])))]];
        }
        DMLog([NSString stringWithFormat:@"[turninfo] screen %@, engine %d (SM %d)\n[turninfo] %@", NSStringFromCGSize(scr), (int)DMActiveEngine(), DMSMEngine(), [lines componentsJoinedByString:@"\n[turninfo] "]]);
    }
#endif
    else if ([cmd hasPrefix:@"burst_"]) {   // burst_<frames>_<ms>_<div>[_<x>_<y>_<w>_<h>][|<trigger>]: the screen frame by frame (DMBurstCapture)
        NSString *rest = [cmd substringFromIndex:6], *then = nil;
        NSRange bar = [rest rangeOfString:@"|"];
        if (bar.location != NSNotFound) { then = [rest substringFromIndex:bar.location + 1]; rest = [rest substringToIndex:bar.location]; }
        NSArray *q = [rest componentsSeparatedByString:@"_"];
        if (q.count >= 3) {
            CGRect crop = q.count >= 7 ? CGRectMake([q[3] doubleValue], [q[4] doubleValue], [q[5] doubleValue], [q[6] doubleValue]) : CGRectZero;
            DMBurstCapture([q[0] intValue], [q[1] doubleValue], [q[2] intValue], crop, then);
        }
    }
    else if ([cmd isEqualToString:@"smbars"]) DMSMDebugBars();   // smbars: every shown title bar: its window, the card on the screen and each light's centre (screen points, as tapsys_ takes them)
    else if ([cmd hasPrefix:@"smptr_"]) {   // smptr_<x>_<y0>_<y1>_<step>: the front window's pointer regions down a column (page view points: x, y from y0 to y1), as SpringBoard's
                                            // system pointer interaction asks its page view (-regionAtLocation:forView:) -- the resize edge zones; then the region is left (debug)
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        UIView *card = q.count >= 4 ? DMSMCardFor(DMSMFrontWindowKey()) : nil;
        UIView *page = card ? (UIView *)DMSMPageViewOf(card) : nil;
        SEL reg = NSSelectorFromString(@"regionAtLocation:forView:"), ins = NSSelectorFromString(@"pointerInteractionHitTestInsetsForView:"), exitSel = NSSelectorFromString(@"pointerWillExitRegion");
        if (!page || ![page respondsToSelector:reg]) { DMLog([NSString stringWithFormat:@"[smptr] no front window page with regions (%@)", page]); return; }
        UIEdgeInsets e = [page respondsToSelector:ins] ? ((UIEdgeInsets (*)(id, SEL, id))objc_msgSend)(page, ins, page) : UIEdgeInsetsZero;
        CGRect pb = page.bounds;
        DMLog([NSString stringWithFormat:@"[smptr] %@: page %@ (in card %@), hit test insets %@, padding %@, touch corners %@", DMSMKeyText(DMSMFrontWindowKey()), NSStringFromCGRect(pb), NSStringFromCGRect([page convertRect:pb toView:card]), NSStringFromUIEdgeInsets(e),
            DMCall(page, @"pointerInteractionHitTestPadding") ?: @"?", [page respondsToSelector:NSSelectorFromString(@"allowedTouchResizeCorners")] ? @(((unsigned long long (*)(id, SEL))objc_msgSend)(page, NSSelectorFromString(@"allowedTouchResizeCorners"))) : @"?"]);
        double x = [q[0] doubleValue], y0 = [q[1] doubleValue], y1 = [q[2] doubleValue], st = MAX(0.5, [q[3] doubleValue]);
        id container = DMSMCardOfView(page);
        SEL hov = NSSelectorFromString(@"pointerIsHoveringOverEdge");
        for (double y = y0; y <= y1 + 0.001; y += st) {
            id r = nil; @try { r = ((id (*)(id, SEL, CGPoint, id))objc_msgSend)(page, reg, CGPointMake(x, y), page); } @catch (NSException *ex) { r = nil; }
            unsigned long long edge = [container respondsToSelector:hov] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(container, hov) : 0;
            NSString *rs = r ? [NSString stringWithFormat:@"%@ %@ id %@", NSStringFromClass([r class]), [r respondsToSelector:@selector(rect)] ? NSStringFromCGRect([(UIPointerRegion *)r rect]) : @"?", [r respondsToSelector:@selector(identifier)] ? [(UIPointerRegion *)r identifier] : @"?"] : @"none";
            DMLog([NSString stringWithFormat:@"[smptr]   (%.1f, %.1f): %@ | hovering edge %llu", x, y, rs, edge]);
        }
        if ([page respondsToSelector:exitSel]) ((void (*)(id, SEL))objc_msgSend)(page, exitSel);
    }
    else if ([cmd isEqualToString:@"zhosts"]) {   // zhosts: the Zetsu card observers the guard wrapped (ZetsuGuard.h) and not yet let go: each card, live or gone
        NSMutableArray *lines = [NSMutableArray array];
        @autoreleasepool {
            for (id box in gMSBDZetsuHosts.allObjects) [lines addObject:[box description]];
        }
        DMLog([NSString stringWithFormat:@"[zhosts] guard %@, %lu wrapped: %@", o_ZGAddBlock ? @"on" : @"off", (unsigned long)lines.count, lines.count ? [lines componentsJoinedByString:@"; "] : @"none"]);
    }
    else if ([cmd hasPrefix:@"smnewwin_"]) {   // smnewwin_<bundle>: that app asks for a new window of its own (MacAppBridge, debug: what "Open in New Window" asks)
        NSString *b = [cmd substringFromIndex:9];
        uint32_t hash = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[80]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.newwindow.%08x", hash);
        notify_post(name);
        DMLog([NSString stringWithFormat:@"[smwin] %@ asked for a new window of its own (%s)", b, name]);
    }
    else if ([cmd hasPrefix:@"smpolicy_"]) {   // smpolicy_<bundle>_<policy>: Stage Manager study -- request that window again with its attributes' sizing policy set to <policy> (2 = maximized) and size of a snap-to-grid window
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        DMSMRequestWindow(DMSMDebugKey(q[0]), nil, [q[1] integerValue]);
    }
    else if ([cmd hasPrefix:@"smmenu_"]) {   // smmenu_<bundle>[@<n>]: Stage Manager study -- that window's "..." menu as it is now (titles, action selectors that are set)
        id vc = DMSMTopAffordanceFor(DMSMDebugKey([cmd substringFromIndex:7]));
        UIMenu *m = DMCall(vc, @"menu");
        NSMutableString *out = [NSMutableString stringWithFormat:@"[smmenu] %@: %@", [cmd substringFromIndex:7], vc ? @"" : @"no controller"];
        NSMutableArray *todo = [NSMutableArray array];
        if ([m isKindOfClass:[UIMenu class]]) [todo addObject:@[m, @0]];
        while (todo.count) {
            NSArray *e0 = todo.firstObject; [todo removeObjectAtIndex:0];
            for (UIMenuElement *e in ((UIMenu *)e0[0]).children) {
                [out appendFormat:@"\n  %*s%@ (%@)", [e0[1] intValue] * 2, "", e.title, NSStringFromClass([e class])];
                if ([e isKindOfClass:[UIMenu class]]) [todo addObject:@[e, @([e0[1] intValue] + 1)]];
            }
        }
        for (NSString *a in @[@"close", @"fullScreen", @"maximization", @"removeFromSet", @"addToSet", @"moveToDisplay", @"slideOver", @"splitView"]) {
            id act = DMCall(vc, [a stringByAppendingString:@"Action"]);
            [out appendFormat:@"\n  %@Action: %@", a, [act isKindOfClass:[UIAction class]] ? [(UIAction *)act title] : @"-"];
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"appvol_"]) {   // appvol_<bundle>_<0..1>: that app's volume in the Audio menu, as its slider sets it (MixAudio tests)
        NSString *rest = [cmd substringFromIndex:7]; NSRange u = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (u.location != NSNotFound) { NSString *b = [rest substringToIndex:u.location]; float v = [[rest substringFromIndex:u.location + 1] floatValue];
            DMSetAudioVolumeAndNotify(b, v, YES); DMLog([NSString stringWithFormat:@"[appvol] %@ -> %.2f", b, v]); }
    }
    else if ([cmd hasPrefix:@"smwin_"]) {   // smwin_<bundle>_<close|removeFromSet|red>: OUR window action (DMSMWindowAction); red: the red light's (DMSMRedLight)
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        if (q.count >= 2) { NSString *k = DMSMDebugKey(q[0]); BOOL red = [q[1] isEqualToString:@"red"]; DMLog([NSString stringWithFormat:@"[smwin] %@ %@: %@", DMSMKeyText(k), q[1], (red ? DMSMRedLight(k) : DMSMWindowAction(k, q[1])) ? @"done" : @"not available"]); }
    }
    else if ([cmd hasPrefix:@"smaction_"]) {   // smaction_<bundle>_<close|fullScreen|maximization|removeFromSet|addToSet|moveToDisplay>: Stage Manager study -- run that window's own "..." menu action
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        id vc = DMSMTopAffordanceFor(DMSMDebugKey(q[0]));
        id action = vc ? DMCall(vc, [q[1] stringByAppendingString:@"Action"]) : nil;
        DMLog([NSString stringWithFormat:@"[smaction] %@ %@: controller %@ action %@", q[0], q[1], vc ? @"found" : @"NOT found", action]);
        if ([action isKindOfClass:[UIAction class]]) DMSMRunAction(action, vc);
    }
    else if ([cmd hasPrefix:@"smopen_"]) {   // smopen_<bundle>_<x>_<y>[_<role>]: Stage Manager study -- open an app through a workspace transition with requested layout attributes (a copy of the front window's, center (x, y) normalized), in layout role <role> (default 1)
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (q.count < 3) return;
        NSString *bundle = q[0]; CGPoint c = CGPointMake([q[1] doubleValue], [q[2] doubleValue]);
        long role = q.count > 3 ? [q[3] integerValue] : 1;
        @try {
            id app = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bundle);
            id entity = app ? ((id (*)(id, SEL, id))objc_msgSend)([objc_getClass("SBDeviceApplicationSceneEntity") alloc], NSSelectorFromString(@"initWithApplicationForMainDisplay:"), app) : nil;
            id coord = DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance");
            id al = [DMCall(coord, @"recentAppLayouts") firstObject];
            id item = [[DMCall(al, @"itemsToLayoutAttributesMap") allKeys] firstObject];
            id base = item ? ((id (*)(id, SEL, id))objc_msgSend)(al, NSSelectorFromString(@"layoutAttributesForItem:"), item) : nil;
            id attrs = base ? ((id (*)(id, SEL, CGPoint))objc_msgSend)(base, NSSelectorFromString(@"attributesByModifyingNormalizedCenter:"), c) : nil;
            DMLog([NSString stringWithFormat:@"[smopen] %@ entity %@ role %ld attrs %@", bundle, NSStringFromClass([entity class]), role, [[attrs description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
            if (!entity) return;
            id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
            void (^builder)(id) = ^(id req) {
                if ([req respondsToSelector:NSSelectorFromString(@"setEventLabel:")]) ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"setEventLabel:"), @"MSBDStageStudyOpen");
                void (^ctxBlock)(id) = ^(id ctx) {
                    ((void (*)(id, SEL, id, long))objc_msgSend)(ctx, NSSelectorFromString(@"setEntity:forLayoutRole:"), entity, role);
                    if (attrs) ((void (*)(id, SEL, id, id))objc_msgSend)(ctx, NSSelectorFromString(@"setRequestedLayoutAttributes:forEntity:"), attrs, entity);
                };
                ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"modifyApplicationContext:"), ctxBlock);
            };
            ((void (*)(id, SEL, id))objc_msgSend)(ws, NSSelectorFromString(@"requestTransitionWithBuilder:"), builder);
            DMLog(@"[smopen] transition requested");
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smopen] refused: %@", e.reason]); }
    }
    else if ([cmd hasPrefix:@"splitopen_"]) {   // splitopen_<bundle>: Split View -- the full-screen app in front with <bundle> beside it (layout role 2), through the
                                                 // workspace's own request, no layout attributes (tests: 1.5.2 code review CR9, a Split View card)
        NSString *bundle = [cmd substringFromIndex:10];
        // (iPadOS 18: this bare request leaves SpringBoard's Split View swap modifier with no app layouts, and its next layout pass throws
        //  -[SBDosidoSwitcherModifier visibleAppLayouts] NSRangeException: SpringBoard crashed, A12Z 18.5, 1.6.0. There, use the dots' own menu.
        //  iPadOS 16 the same: an NSRangeException in the request (caught here) and SpringBoard aborted right after, into Safe Mode -- iPad 2,
        //  16.7.7, Zetsu engine, Clock full screen, 1.6.0. Only 15 is known to take it.)
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) { DMLog(@"[splitopen] refused on iPadOS 16 and later (SpringBoard crashes on this request): use the dots' Split View"); return; }
        @try {
            id appc = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
            SEL byId = NSSelectorFromString(@"applicationWithBundleIdentifier:"), init = NSSelectorFromString(@"initWithApplicationForMainDisplay:");
            id app = [appc respondsToSelector:byId] ? ((id (*)(id, SEL, id))objc_msgSend)(appc, byId, bundle) : nil;
            id front = DMFrontApp();
            Class E = objc_getClass("SBDeviceApplicationSceneEntity");
            id e1 = front && [E instancesRespondToSelector:init] ? ((id (*)(id, SEL, id))objc_msgSend)([E alloc], init, front) : nil;
            id e2 = app && [E instancesRespondToSelector:init] ? ((id (*)(id, SEL, id))objc_msgSend)([E alloc], init, app) : nil;
            DMLog([NSString stringWithFormat:@"[splitopen] %@ beside %@: entities %d %d", bundle, [front bundleIdentifier], e1 != nil, e2 != nil]);
            if (!e1 || !e2) return;
            id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
            void (^builder)(id) = ^(id req) {
                if ([req respondsToSelector:NSSelectorFromString(@"setEventLabel:")]) ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"setEventLabel:"), @"MSBDSplitOpen");
                void (^ctxBlock)(id) = ^(id ctx) {
                    ((void (*)(id, SEL, id, long))objc_msgSend)(ctx, NSSelectorFromString(@"setEntity:forLayoutRole:"), e1, 1);
                    ((void (*)(id, SEL, id, long))objc_msgSend)(ctx, NSSelectorFromString(@"setEntity:forLayoutRole:"), e2, 2);
                };
                ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"modifyApplicationContext:"), ctxBlock);
            };
            ((void (*)(id, SEL, id))objc_msgSend)(ws, NSSelectorFromString(@"requestTransitionWithBuilder:"), builder);
            DMLog(@"[splitopen] transition requested");
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[splitopen] refused: %@", e.reason]); }
    }
    else if ([cmd hasPrefix:@"smmove_"]) {   // smmove_<x>_<y>: Stage Manager study -- the front stage's first window moved to the normalized center (x, y) through the same request Stage Manager's own drags submit
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        CGPoint c = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
        @try {
            id coord = DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance");
            id sc = DMCall(coord, @"_activeDisplaySwitcherController");
            id content = DMCall(sc, @"contentViewController");
            id al = [DMCall(coord, @"recentAppLayouts") firstObject];
            id item = [[DMCall(al, @"itemsToLayoutAttributesMap") allKeys] firstObject];
            id attrs = item ? ((id (*)(id, SEL, id))objc_msgSend)(al, NSSelectorFromString(@"layoutAttributesForItem:"), item) : nil;
            id moved = attrs ? ((id (*)(id, SEL, CGPoint))objc_msgSend)(attrs, NSSelectorFromString(@"attributesByModifyingNormalizedCenter:"), c) : nil;
            id newAl = moved ? ((id (*)(id, SEL, id, id))objc_msgSend)(al, NSSelectorFromString(@"appLayoutByModifyingLayoutAttributes:forItem:"), moved, item) : nil;
            id req = [objc_getClass("SBMutableSwitcherTransitionRequest") new];
            if (newAl) ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"setAppLayout:"), newAl);
            SEL perform = NSSelectorFromString(@"switcherContentController:performTransitionWithRequest:gestureInitiated:");
            DMLog([NSString stringWithFormat:@"[smmove] coord %d sc %@ content %@ item %@ -> center %@ (was %@)", coord != nil, NSStringFromClass([sc class]), NSStringFromClass([content class]), DMCall(item, @"bundleIdentifier"), NSStringFromCGPoint(c), attrs ? NSStringFromCGPoint(((CGPoint (*)(id, SEL))objc_msgSend)(attrs, NSSelectorFromString(@"normalizedCenter"))) : @"-"]);
            if (newAl && content && [coord respondsToSelector:perform]) ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(coord, perform, content, req, NO);
            DMLog(@"[smmove] request submitted");
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smmove] refused: %@", e.reason]); }
    }
#if DEBUG
    else if ([cmd isEqualToString:@"smfloor"]) DMSMDeskDebugFloor();   // smfloor: the switcher's Home Screen answers, content reasons, pass-through (read-only, SMDesktop.h)
    else if ([cmd isEqualToString:@"smlimit"]) DMSMLimitDebug();   // smlimit: the window roles, Apple's limit as asked now, the stage on screen's windows and roles (read-only, SMLimit.h)
    else if ([cmd isEqualToString:@"smhome"]) DMSMHomeDebug();   // smhome: what the Home rule would do now -- environment, the desktop on screen, the plan (read-only, SMHome.h)
    else if ([cmd isEqualToString:@"smrealhome"]) DMSMGoHomeForReal(@"debug trigger");
    else if ([cmd hasPrefix:@"layerspeed_"]) {   // layerspeed_<f>: the switcher window's and the status bar window's layer speed (debug: slower animations, as without a speed-up tweak; 1 = back)
        float f = MAX(0.05f, MIN(4.0f, [[cmd substringFromIndex:11] floatValue]));
        for (UIWindow *w in DMAllWindows()) {
            NSString *c = NSStringFromClass([w class]);
            if ([c isEqualToString:@"SBMainSwitcherWindow"] || [c isEqualToString:@"UIStatusBarWindow"]) w.layer.speed = f;
        }
        DMLog([NSString stringWithFormat:@"[debug] switcher / status bar window layer speed %.2f", f]);
    }
    else if ([cmd isEqualToString:@"smrefreshbars"]) { DMLog(@"[smstrips] DMSMRefreshBars now (debug: a front-window change landing at this moment)"); DMSMRefreshBars(); }   // smrealhome: our own real Home, as an empty Mac Switcher desktop asks for it (SMHome.h; waits for a running switcher gesture)
    else if ([cmd isEqualToString:@"smstripshown"]) DMLog([NSString stringWithFormat:@"[smstripshown] %@", DMSMStripStateText()]);   // smstripshown: each switcher's strip presented or not, Apple's own answer (read-only)
    else if ([cmd isEqualToString:@"smstrips"]) {   // smstrips: the top bar now -- every status bar copy in a window card and the screen's own (read-only)
        NSString *verdict = nil, *s = DMSMDebugStrips(&verdict, NO);
        DMLog([NSString stringWithFormat:@"[smstrips] front %@ | top bar: %@ | %@", DMSMKeyText(DMSMFrontWindowKey()), verdict ?: @"NONE", s]);
    }
    else if ([cmd hasPrefix:@"smstripwatch_"]) {   // smstripwatch_<s>: the same every frame for s seconds, a line whenever it changes (read-only)
        double secs = MIN(30.0, MAX(0.5, [[cmd substringFromIndex:13] doubleValue]));
        CFTimeInterval t0 = CACurrentMediaTime();
        __block NSString *last = nil;
        [NSTimer scheduledTimerWithTimeInterval:1.0 / 60.0 repeats:YES block:^(NSTimer *t) {
            NSString *verdict = nil, *s = DMSMDebugStrips(&verdict, YES);
            NSString *line = [NSString stringWithFormat:@"top bar %@ | %@", verdict ?: @"NONE", s];
            if (![line isEqualToString:last]) { last = line; DMLog([NSString stringWithFormat:@"[smstrips] +%.0f ms %@", (CACurrentMediaTime() - t0) * 1000, line]); }
            if (CACurrentMediaTime() - t0 > secs) { [t invalidate]; DMLog(@"[smstrips] watch over"); }
        }];
    }
    else if ([cmd isEqualToString:@"smcmdh"]) {   // smcmdh: what Cmd-H runs -- -[SpringBoard _handleGotoHomeScreenShortcut:], the Home button's single-press actions (debug)
        id sb = [UIApplication sharedApplication];
        SEL hs = NSSelectorFromString(@"_handleGotoHomeScreenShortcut:");
        BOOL can = [sb respondsToSelector:hs] && DMSMSigOK(sb, hs, DMSMSigVoidObj(), "_handleGotoHomeScreenShortcut:");
        DMLog([NSString stringWithFormat:@"[smhome] Cmd-H's own path (debug): %@", can ? @"asked" : @"not here"]);
        if (can) ((void (*)(id, SEL, id))objc_msgSend)(sb, hs, nil);
    }
#endif
    else if ([cmd isEqualToString:@"smsettings"] || [cmd hasPrefix:@"smref_"]) {
        // smsettings | smref_<bundle>_<seconds>: Apple Stage Manager (18.5) reference dump + 120 Hz frame-by-frame telemetry (225e ADD 2)
        id fdom = DMCall(objc_getClass("SBFluidSwitcherDomain"), @"rootSettings");
        id anim = DMCall(fdom, @"animationSettings");
        id chamois = nil; @try { chamois = [fdom valueForKey:@"chamoisSettings"]; } @catch (id e) {}
        for (NSArray *pair in @[@[@"anim", anim ?: [NSNull null]], @[@"chamois", chamois ?: [NSNull null]]]) {
            id obj = pair[1]; if (obj == [NSNull null]) continue;
            unsigned pc = 0; objc_property_t *props = class_copyPropertyList([obj class], &pc);
            for (unsigned i = 0; i < pc; i++) {
                NSString *pn = @(property_getName(props[i]));
                id val = nil; @try { val = [obj valueForKey:pn]; } @catch (id e) { continue; }
                if (!val) continue;
                NSString *vc = NSStringFromClass([val class]);
                if ([vc containsString:@"FluidBehavior"] || [pn.lowercaseString containsString:@"resize"] || [pn.lowercaseString containsString:@"layout"] || [pn.lowercaseString containsString:@"corner"] || [pn.lowercaseString containsString:@"shadow"] || [pn.lowercaseString containsString:@"snap"] || [pn.lowercaseString containsString:@"window"]) {
                    if ([val respondsToSelector:NSSelectorFromString(@"response")] && [val respondsToSelector:NSSelectorFromString(@"dampingRatio")]) {
                        double resp = ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"response"));
                        double damp = ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"dampingRatio"));
                        double tresp = [val respondsToSelector:NSSelectorFromString(@"trackingResponse")] ? ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"trackingResponse")) : -1;
                        double tdamp = [val respondsToSelector:NSSelectorFromString(@"trackingDampingRatio")] ? ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"trackingDampingRatio")) : -1;
                        double smooth = [val respondsToSelector:NSSelectorFromString(@"inertialTargetSmoothingRatio")] ? ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"inertialTargetSmoothingRatio")) : -1;
                        double decel = [val respondsToSelector:NSSelectorFromString(@"inertialProjectionDeceleration")] ? ((double (*)(id, SEL))objc_msgSend)(val, NSSelectorFromString(@"inertialProjectionDeceleration")) : -1;
                        DMLog([NSString stringWithFormat:@"[smref-set] %@.%@ (%@): resp=%.4f damp=%.4f trackResp=%.4f trackDamp=%.4f smooth=%.4f decel=%.5f", pair[0], pn, vc, resp, damp, tresp, tdamp, smooth, decel]);
                    } else if ([val isKindOfClass:[NSNumber class]]) {
                        DMLog([NSString stringWithFormat:@"[smref-set] %@.%@ = %@", pair[0], pn, val]);
                    }
                }
            }
            if (props) free(props);
        }
        id coord = DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance");
        id la = nil; @try { la = [coord valueForKey:@"chamoisLayoutAttributes"]; } @catch (id e) {}
        if (la) {
            unsigned pc = 0; objc_property_t *props = class_copyPropertyList([la class], &pc);
            NSMutableString *ls = [NSMutableString stringWithString:@"[smref-la]"];
            for (unsigned i = 0; i < pc; i++) {
                NSString *pn = @(property_getName(props[i]));
                @try { id v = [la valueForKey:pn]; if (v) [ls appendFormat:@" %@=%@", pn, [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]; } @catch (id e) {}
            }
            if (props) free(props);
            DMLog(ls);
        }
        if ([cmd hasPrefix:@"smref_"]) {
            NSString *rest = [cmd substringFromIndex:6];
            NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
            if (us.location == NSNotFound) return;
            NSString *bundle = [rest substringToIndex:us.location];
            double secs = MAX(0.4, [[rest substringFromIndex:us.location + 1] doubleValue]);
            id sc0 = MSBDCoreFrontBoardSceneForBundle(bundle);
            id pm0 = sc0 ? DMCall(sc0, @"uiPresentationManager") : nil;
            DMLog([NSString stringWithFormat:@"[smref-scene] %@ scene=%@ pm=%@ createPrio=%d snapView=%d",
                   bundle, NSStringFromClass([sc0 class]), NSStringFromClass([pm0 class]),
                   [pm0 respondsToSelector:NSSelectorFromString(@"createPresenterWithIdentifier:priority:")],
                   [pm0 respondsToSelector:NSSelectorFromString(@"snapshotPresentationView")]]);
            UIView *card0 = DMSMCardFor(DMSMDebugKey(bundle));
            if (card0) {
                NSMutableString *tree = [NSMutableString stringWithFormat:@"[smref-tree] card=%@ %@", NSStringFromClass([card0 class]), NSStringFromCGRect(card0.frame)];
                NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:card0];
                for (int k = 0; q.count && k < 45; k++) {
                    UIView *v = q.firstObject; [q removeObjectAtIndex:0];
                    CALayer *l = v.layer;
                    if (l.cornerRadius > 0.1 || l.shadowOpacity > 0.001 || [NSStringFromClass([v class]) containsString:@"Shadow"] || [NSStringFromClass([v class]) containsString:@"Scene"] || [NSStringFromClass([v class]) containsString:@"Page"] || [NSStringFromClass([v class]) containsString:@"Content"]) {
                        [tree appendFormat:@"\n  %@ frame=%@ r=%.1f(mc=%lu) shOp=%.3f shRad=%.1f shOff=%@ alpha=%.2f clips=%d",
                         NSStringFromClass([v class]), NSStringFromCGRect(v.frame), l.cornerRadius, (unsigned long)l.maskedCorners,
                         l.shadowOpacity, l.shadowRadius, NSStringFromCGSize(l.shadowOffset), v.alpha, v.clipsToBounds];
                    }
                    [q addObjectsFromArray:v.subviews];
                }
                DMLog(tree);
            }
            CFTimeInterval t0 = CACurrentMediaTime();
            gSMRefUntil = t0 + secs + 0.2;
            gSMRefTouchPt = CGPointMake(-1, -1); gSMRefTouchPhase = -1;
            __block int idx = 0;
            __block CFTimeInterval prevT = t0;
            __block uint32_t prevRS = DMRenderFrames();
            NSMutableArray<NSString *> *rows = [NSMutableArray arrayWithCapacity:260];
            DMBlockLink *bl = [DMBlockLink new];
            bl.block = ^BOOL {
                CFTimeInterval now = CACurrentMediaTime();
                double tms = (now - t0) * 1000.0, dtms = (now - prevT) * 1000.0;
                prevT = now;
                uint32_t rsNow = DMRenderFrames(), rsD = rsNow - prevRS; prevRS = rsNow;
                UIView *card = DMSMCardFor(DMSMDebugKey(bundle));
                UIView *page = card ? (UIView *)DMSMPageViewOf(card) : nil;
                CALayer *cpl = card.layer.presentationLayer ?: card.layer;
                CALayer *ppl = page.layer.presentationLayer ?: page.layer;
                CGRect cf = card && card.superview ? [card.superview convertRect:cpl.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace] : CGRectZero;
                CGRect mf = card && card.superview ? [card.superview convertRect:card.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace] : CGRectZero;
                CGFloat cr = ppl.cornerRadius;
                CGFloat shOp = 0, shRad = 0, shOffY = 0;
                UIView *svFound = nil;
                if (page) {
                    for (UIView *sub in page.subviews) {
                        CALayer *sl = sub.layer.presentationLayer ?: sub.layer;
                        if (sl.shadowOpacity > shOp) { shOp = sl.shadowOpacity; shRad = sl.shadowRadius; shOffY = sl.shadowOffset.height; }
                        if ([NSStringFromClass([sub class]) containsString:@"Shadow"]) { svFound = sub; if (sl.opacity > shOp) shOp = sl.opacity; }
                        if (sl.cornerRadius > cr) cr = sl.cornerRadius;
                    }
                }
                if (cpl.shadowOpacity > shOp) { shOp = cpl.shadowOpacity; shRad = cpl.shadowRadius; shOffY = cpl.shadowOffset.height; }
                id sc = MSBDCoreFrontBoardSceneForBundle(bundle);
                id st = nil; @try { st = [sc valueForKey:@"settings"]; } @catch (id e) {}
                CGRect sf = [st respondsToSelector:NSSelectorFromString(@"frame")] ? ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame")) : CGRectZero;
                CGFloat sx = 1.0, sy = 1.0;
                if (card) {
                    NSMutableArray<UIView *> *sq = [NSMutableArray arrayWithObject:card];
                    for (int k = 0; sq.count && k < 30; k++) {
                        UIView *v = sq.firstObject; [sq removeObjectAtIndex:0];
                        if ([NSStringFromClass([v class]) containsString:@"SceneView"] || [NSStringFromClass([v class]) containsString:@"ScenePresentation"]) {
                            CALayer *vl = v.layer.presentationLayer ?: v.layer;
                            sx = [[vl valueForKeyPath:@"transform.scale.x"] doubleValue];
                            sy = [[vl valueForKeyPath:@"transform.scale.y"] doubleValue];
                            break;
                        }
                        [sq addObjectsFromArray:v.subviews];
                    }
                }
                [rows addObject:[NSString stringWithFormat:@"[smref] f=%03d t=%.1f dt=%.2f rs=%u tx=%.1f ty=%.1f ph=%ld px=%.1f py=%.1f pw=%.1f ph=%.1f mx=%.1f my=%.1f mw=%.1f mh=%.1f cr=%.2f sh=%.3f sr=%.1f sy=%.1f sc=%.0fx%.0f vs=%.3fx%.3f sv=%@",
                                 idx++, tms, dtms, rsD, gSMRefTouchPt.x, gSMRefTouchPt.y, gSMRefTouchPhase,
                                 cf.origin.x, cf.origin.y, cf.size.width, cf.size.height,
                                 mf.origin.x, mf.origin.y, mf.size.width, mf.size.height,
                                 cr, shOp, shRad, shOffY, sf.size.width, sf.size.height, sx, sy, svFound ? NSStringFromClass([svFound class]) : @"-"]];
                if (now - t0 < secs) return YES;
                gSMRefUntil = 0;
                for (NSString *r in rows) DMLog(r);
                DMLog([NSString stringWithFormat:@"[smref] DONE %lu frames over %.3f s (avg %.1f fps)", (unsigned long)rows.count, now - t0, rows.count / MAX(0.01, now - t0)]);
                return NO;
            };
            [bl start];
            if (@available(iOS 15.0, *)) bl.link.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
        }
    }
    else if ([cmd hasPrefix:@"cgref_"]) {   // cgref_<seconds>[|<trigger>]: 120 Hz ProMotion frame-timing & presentationLayer curve probe for our 225e corner drag (debug)
        NSString *rest = [cmd substringFromIndex:6], *cmdThen = nil;
        NSRange bar = [rest rangeOfString:@"|"];
        if (bar.location != NSNotFound) { cmdThen = [rest substringFromIndex:bar.location + 1]; rest = [rest substringToIndex:bar.location]; }
        double secs = MAX(0.4, [rest doubleValue]);
        CFTimeInterval t0 = CACurrentMediaTime();
        gSMRefUntil = t0 + secs + 0.2;
        gSMRefTouchPt = CGPointMake(-1, -1); gSMRefTouchPhase = -1;
        if (cmdThen.length) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRunTrigger(cmdThen); });
        __block int idx = 0, activeCount = 0, motionCount = 0, droppedCount = 0;
        __block uint32_t motionRS = 0;
        __block BOOL wasOverlayUp = NO;
        __block CGRect prevBF = CGRectZero;
        __block CFTimeInterval prevT = t0;
        __block uint32_t prevRS = DMRenderFrames();
        NSMutableArray<NSString *> *rows = [NSMutableArray arrayWithCapacity:200];
        NSMutableArray<NSNumber *> *motionDts = [NSMutableArray arrayWithCapacity:160];
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL {
            CFTimeInterval now = CACurrentMediaTime();
            double tms = (now - t0) * 1000.0, dtms = (now - prevT) * 1000.0;
            prevT = now;
            uint32_t rsNow = DMRenderFrames(), rsD = rsNow - prevRS; prevRS = rsNow;
            UIWindow *host = DMStatusBarWindow();
            UIView *ov = nil, *box = nil, *clip = nil;
            for (UIView *sub in host.subviews) {
                if ([sub.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabOverlay"]) { ov = sub; break; }
            }
            if (ov && !ov.hidden && ov.alpha > 0.01) {
                for (UIView *sub in ov.subviews) if ([sub.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabBox"]) { box = sub; break; }
                for (UIView *sub in box.subviews) if ([sub.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabClip"]) { clip = sub; break; }
                int live = 0;
                for (UIView *sub in clip.subviews) {
                    for (UIView *ps in sub.subviews) if ([ps.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabLivePortal"]) { live = 1; break; }
                }
                CALayer *bpl = box.layer.presentationLayer ?: box.layer;
                CALayer *cpl = clip.layer.presentationLayer ?: clip.layer;
                CGRect bf = box && ov ? [ov convertRect:bpl.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace] : CGRectZero;
                CGFloat cr = cpl ? cpl.cornerRadius : 0.0;
                CGFloat shOp = bpl ? bpl.shadowOpacity : 0.0;
                double maxDelta = MAX(MAX(fabs(bf.origin.x - prevBF.origin.x), fabs(bf.origin.y - prevBF.origin.y)),
                                      MAX(fabs(bf.size.width - prevBF.size.width), fabs(bf.size.height - prevBF.size.height)));
                double stepPerVSync = maxDelta / (double)MAX(1U, rsD);
                BOOL moved = !wasOverlayUp || stepPerVSync > 0.25 || gSMRefTouchPhase == 0 || gSMRefTouchPhase == 1;
                activeCount++;
                if (wasOverlayUp && moved) {
                    motionCount++;
                    motionRS += rsD;
                    [motionDts addObject:@(dtms)];
                    if (dtms > 12.5) droppedCount++;
                }
                wasOverlayUp = YES;
                prevBF = bf;
                [rows addObject:[NSString stringWithFormat:@"[cgref] f=%03d t=%.1f dt=%.2f rs=%u tx=%.1f ty=%.1f ph=%ld px=%.1f py=%.1f pw=%.1f ph=%.1f cr=%.2f sh=%.3f live=%d mv=%d",
                                 idx, tms, dtms, rsD, gSMRefTouchPt.x, gSMRefTouchPt.y, gSMRefTouchPhase,
                                 bf.origin.x, bf.origin.y, bf.size.width, bf.size.height, cr, shOp, live, moved ? 1 : 0]];
            } else {
                wasOverlayUp = NO;
            }
            idx++;
            if (now - t0 < secs) return YES;
            gSMRefUntil = 0;
            NSArray<NSNumber *> *sorted = [motionDts sortedArrayUsingSelector:@selector(compare:)];
            NSUInteger n = sorted.count;
            double med = n ? (n % 2 ? sorted[n / 2].doubleValue : 0.5 * (sorted[n / 2 - 1].doubleValue + sorted[n / 2].doubleValue)) : 0.0;
            double p95 = n ? sorted[MIN(n - 1, (NSUInteger)((double)n * 0.95))].doubleValue : 0.0;
            double mx = n ? sorted.lastObject.doubleValue : 0.0;
            double fps = med > 0.01 ? 1000.0 / med : 0.0;
            [rows addObject:[NSString stringWithFormat:@"[cgref] SUMMARY active_frames=%d motion_frames=%d median_dt=%.2fms (%.1ffps) p95_dt=%.2fms max_dt=%.2fms rs_sum=%u dropped_frames=%d",
                             activeCount, motionCount, med, fps, p95, mx, motionRS, droppedCount]];
            DMLog([rows componentsJoinedByString:@"\n"]);
            return NO;
        };
        [bl start];
        if (@available(iOS 15.0, *)) bl.link.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
    }
    else if ([cmd hasPrefix:@"cgstate"]) {   // cgstate[_<bundle>]: read-only corner-drag overlay count in status bar window (237 B1), drawn window frame (237 S7), and visible non-engine scene views (237 S2)
        UIWindow *host = DMStatusBarWindow();
        int ovTotal = 0, ovVisible = 0;
        for (UIView *sv in host.subviews) {
            if ([sv.accessibilityIdentifier isEqualToString:@"MSBDCornerGrabOverlay"]) {
                ovTotal++;
                if (!sv.hidden && sv.alpha > 0.01) ovVisible++;
            }
        }
        NSString *b = [cmd hasPrefix:@"cgstate_"] ? [cmd substringFromIndex:8] : nil;
        NSString *drawnStr = @"none";
        if (b.length) {
            id<UICoordinateSpace> sp = [UIScreen mainScreen].coordinateSpace;
            DMEngine e = DMActiveEngine();
            if (e == DMEngineAerial || e == DMEngineZetsu) {
                UIView *st = DMStageForBundle(b);
                if (st) {
                    UIView *ch = nil;
                    for (UIView *sv in st.subviews) if ([sv.accessibilityIdentifier isEqualToString:@"MSBChrome"]) { ch = sv; break; }
                    UIView *target = (ch && !ch.hidden) ? ch : st;
                    drawnStr = NSStringFromCGRect([target convertRect:target.bounds toCoordinateSpace:sp]);
                }
            } else if (e == DMEngineMilkyWay) {
                UIView *mw = DMFindMilkyWayWindow(b);
                if (mw) drawnStr = NSStringFromCGRect([mw convertRect:mw.bounds toCoordinateSpace:sp]);
            }
        }
        DMLog([NSString stringWithFormat:@"[cgstate] overlays=%d visible=%d drawn=%@", ovTotal, ovVisible, drawnStr]);
    }
    else if ([cmd hasPrefix:@"smdump"]) {   // smdump[_<n>]: Stage Manager study -- the first n (default 3) recent app layouts (stages) with their items' layout attributes and display ordinal (read-only)
        int n = [cmd hasPrefix:@"smdump_"] ? MAX(1, [[cmd substringFromIndex:7] intValue]) : 3;
        id coord = DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance");
        NSArray *layouts = DMCall(coord, @"recentAppLayouts");
        DMLog([NSString stringWithFormat:@"[smdump] %lu recent app layouts", (unsigned long)layouts.count]);
        int i = 0;
        for (id al in layouts) {
            if (i++ >= n) break;
            NSString *d = [[al description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
            DMLog([NSString stringWithFormat:@"[smdump] #%d %@", i, d.length > 1500 ? [d substringToIndex:1500] : d]);
            NSDictionary *map = DMCall(al, @"itemsToLayoutAttributesMap");
            SEL roleSel = NSSelectorFromString(@"layoutRoleForItem:");
            for (id item in map) DMLog([NSString stringWithFormat:@"[smdump]    role %ld", [al respondsToSelector:roleSel] ? ((long (*)(id, SEL, id))objc_msgSend)(al, roleSel, item) : -1L]);
            for (id item in map) DMLog([NSString stringWithFormat:@"[smdump]    %@ (policy %ld) -> %@", DMCall(item, @"bundleIdentifier") ?: item, [map[item] respondsToSelector:NSSelectorFromString(@"sizingPolicy")] ? ((long (*)(id, SEL))objc_msgSend)(map[item], NSSelectorFromString(@"sizingPolicy")) : -1L, [[map[item] description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
            for (id item in map) { DMSMAttributedSize sz = ((DMSMAttributedSize (*)(id, SEL))objc_msgSend)(map[item], NSSelectorFromString(@"attributedSize"));
                DMLog([NSString stringWithFormat:@"[smdump]    %@ size %@ type %lld of reference %@ (display %@)", DMCall(item, @"bundleIdentifier"), NSStringFromCGSize(sz.normalizedSize), sz.type, NSStringFromCGRect(sz.referenceBounds), DMCall(al, @"preferredDisplayIdentity")]); }
        }
    }
    else if ([cmd isEqualToString:@"ptranimreset"]) {   // ptranimreset: test clean-up -- Pointer Animations given back as for the iPadOS pointer, our record
                                                       // gone, and nothing applied again until the next SpringBoard start (debug)
        extern void DMPointerAnimTestReset(void);
        DMPointerAnimTestReset();
    }
    else if ([cmd hasPrefix:@"smanswer_"]) {   // smanswer_<button title>: press that button of our Stage Manager question, as a tap would (debug: consent tests)
        NSString *title = [cmd substringFromIndex:9];
        UIAlertController *a = (UIAlertController *)gSMConsentWindow.rootViewController.presentedViewController;
        BOOL pressed = NO;
        if ([a isKindOfClass:[UIAlertController class]]) for (UIAlertAction *act in a.actions) if ([act.title isEqualToString:title]) {
            void (^h)(UIAlertAction *) = nil; @try { h = [act valueForKey:@"handler"]; } @catch (id e) {}
            [a dismissViewControllerAnimated:NO completion:nil];
            if (h) h(act);
            pressed = YES; break;
        }
        DMLog([NSString stringWithFormat:@"[smanswer] %@: %@", title, pressed ? @"pressed" : (a ? @"no such button" : @"no question up")]);
    }
    else if ([cmd hasPrefix:@"stagemgr_"]) {   // stagemgr_<0|1|get>: read or set SpringBoard's Stage Manager setting (as Settings / Control Center would) -- tests the hold
        id sd = DMSwitcherDefaults();
        SEL get = NSSelectorFromString(@"chamoisWindowingEnabled"), set = NSSelectorFromString(@"setChamoisWindowingEnabled:");
        if (![sd respondsToSelector:get]) { DMLog(@"[stagemgr] no Stage Manager setting here"); return; }
        NSString *arg = [cmd substringFromIndex:9];
        if ([arg isEqualToString:@"forget"]) {   // (test clean-up: drop the remembered "the user had it on")
            CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        }
        else if ([arg hasPrefix:@"ever"] && [sd respondsToSelector:NSSelectorFromString(@"setChamoisEverEnabled:")])   // stagemgr_ever<0|1>: Apple's "ever enabled" mark (test the first switch-on)
            ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, NSSelectorFromString(@"setChamoisEverEnabled:"), [[arg substringFromIndex:4] boolValue]);
        else if (![arg isEqualToString:@"get"]) ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, [arg boolValue]);
        SEL ever = NSSelectorFromString(@"chamoisEverEnabled");
        DMLog([NSString stringWithFormat:@"[stagemgr] setting now %d (ever enabled %@)", ((BOOL (*)(id, SEL))objc_msgSend)(sd, get), DMBoolStr(sd, NSStringFromSelector(ever))]);
    }
    else if ([cmd hasPrefix:@"zflex_"]) {   // zflex_<bundle>: EXPERIMENT: lay the app out at its Zetsu window's content size (scene frame = content area, picture 1:1) instead of Zetsu's scaled full-screen picture
        NSString *b = [cmd substringFromIndex:6];
        UIWindow *w = DMZetsuWindowFor(b);
        UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
        UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
        id scene = DMSceneForBundle(b);
        if (!w || !content || !scene) { DMLog([NSString stringWithFormat:@"[zflex] %@: window %d content %d scene %d", b, w != nil, content != nil, scene != nil]); return; }
        CGRect r = [host convertRect:host.bounds toCoordinateSpace:w.screen.coordinateSpace];
        if (!gZetsuFlexFrames) gZetsuFlexFrames = [NSMutableDictionary dictionary];
        gZetsuFlexFrames[b] = [NSValue valueWithCGRect:r];
        BOOL ok = DMSetSceneFrame(scene, r);
        content.transform = CGAffineTransformIdentity;
        content.bounds = CGRectMake(0, 0, host.bounds.size.width, host.bounds.size.height);
        content.center = CGPointMake(host.bounds.size.width / 2.0, host.bounds.size.height / 2.0);
        DMLog([NSString stringWithFormat:@"[zflex] %@: scene frame %@ (%d), content %@ class %@", b, NSStringFromCGRect(r), ok, NSStringFromCGRect(content.frame), NSStringFromClass([content class])]);
    }
    else if ([cmd hasPrefix:@"real_"]) {   // real_<light0|light1|light2|bar|grip|content|gripl>_<bundle>[_<dx>_<dy>]: a REAL injected tap / drag on that part of that window (any engine), found from our own views
        NSArray *q = [[cmd substringFromIndex:5] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        NSString *part = q[0], *bundle = q[1];
        CGFloat dx = q.count > 3 ? [q[2] doubleValue] : 0, dy = q.count > 3 ? [q[3] doubleValue] : 0;
        UIView *stage = DMStageForBundle(bundle);
        if (!stage) { DMLog([NSString stringWithFormat:@"[real] %@: no window", bundle]); return; }
        // (never tap where a window is not showing: a tap meant for a hidden window's title bar once hit the full-screen app behind it -- Reminders'
        // Edit button -- in the iPad 2 cross-test)
        if (stage.hidden || !stage.window || stage.window.hidden || DMEffectiveAlpha(stage) < 0.5 || DMStageMinimized(stage)) { DMLog([NSString stringWithFormat:@"[real] %@: its window is not showing: no tap", bundle]); return; }
        UIView *lights = objc_getAssociatedObject(stage, kStageLightsKey) ?: objc_getAssociatedObject(stage, kZetsuLightsKey);
        UIView *ref = nil; CGPoint local = CGPointZero;
        if ([part hasPrefix:@"light"]) { NSInteger n = [[part substringFromIndex:5] integerValue]; for (UIView *b in lights.subviews) if ([b isKindOfClass:[UIButton class]] && b.tag == n) ref = b; local = CGPointMake(ref.bounds.size.width / 2.0, ref.bounds.size.height / 2.0); }
        else if ([part isEqualToString:@"bar"]) { ref = lights; local = CGPointMake(lights.bounds.size.width + 120.0, lights.bounds.size.height / 2.0); }
        else if ([part isEqualToString:@"grip"] || [part isEqualToString:@"gripl"]) {
            BOOL l = [part isEqualToString:@"gripl"];
            ref = objc_getAssociatedObject(stage, l ? kA5GripBLKey : kA5GripBRKey) ?: objc_getAssociatedObject(stage, l ? kZetsuGripLKey : kZetsuGripRKey) ?: objc_getAssociatedObject(stage, l ? kStageGripBLKey : kStageGripBRKey);
            if (ref.subviews.count) { UIView *g = ref.subviews.firstObject; local = g.center; } else local = CGPointMake(ref.bounds.size.width / 2.0, ref.bounds.size.height / 2.0);
        }
        else if ([part isEqualToString:@"content"]) { ref = DMStageInnerView(stage); if (!ref) { @try { ref = [DMZetsuController((UIWindow *)stage) valueForKey:@"hosts"]; } @catch (id e) {} } local = CGPointMake(ref.bounds.size.width / 2.0, ref.bounds.size.height / 2.0); }
        if (![ref isKindOfClass:[UIView class]] || !ref.window) { DMLog([NSString stringWithFormat:@"[real] %@ %@: part not found", bundle, part]); return; }
        CGPoint p = [ref.window convertPoint:[ref convertPoint:local toView:nil] toCoordinateSpace:ref.window.screen.coordinateSpace];
        DMLog([NSString stringWithFormat:@"[real] %@ %@ at screen %@ %@", bundle, part, NSStringFromCGPoint(p), (dx || dy) ? [NSString stringWithFormat:@"dragged by %.0f,%.0f", dx, dy] : @"tapped"]);
        if (dx || dy) { CGPoint e = CGPointMake(p.x + dx, p.y + dy); DMSysTouchReady(^{ DMSysDrag(p, e, 450, 0); }); }
        else DMSysTouchReady(^{ DMSysTap(p); });
    }
    else if ([cmd hasPrefix:@"zclose_"]) { UIWindow *zw = DMZetsuWindowFor([cmd substringFromIndex:7]); if (zw) DMZetsuClose(zw); else DMLog(@"[zclose] no window"); }   // zclose_<bundle>: Zetsu's own close (the app keeps running)
    else if ([cmd isEqualToString:@"screenwake"]) {   // screenwake: turn the screen on (the second "wake" below is shadowed by the stages' one)
        SBBacklightController *bl = DMShared("SBBacklightController", @selector(sharedInstance));
        if ([bl respondsToSelector:@selector(turnOnScreenFullyWithBacklightSource:)]) [bl turnOnScreenFullyWithBacklightSource:1];
        DMLog(@"[debug] screen wake requested");
    }
    else if ([cmd hasPrefix:@"stockwatch_"]) DMStockWatchStart([[cmd substringFromIndex:11] doubleValue]);   // stockwatch_<s>: count display frames that show a stock status bar copy (debug)
    else if ([cmd hasPrefix:@"lockcycle_"]) DMLockCycleStart([[cmd substringFromIndex:10] doubleValue]);   // lockcycle_<s>: lock, <s> s, wake + unlock, all inside SpringBoard (DMLockCycleStart)
    else if ([cmd hasPrefix:@"hidbutton_"]) {   // hidbutton_<page>_<usage>_<ms>: an injected HID button press (0x0c/0x40 = Home/Menu, 0x0c/0x30 = Power) -- wakes / unlocks for tests
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        uint32_t page = (uint32_t)strtoul([q[0] UTF8String], NULL, 16), usage = (uint32_t)strtoul([q[1] UTF8String], NULL, 16);
        double ms = q.count > 2 ? [q[2] doubleValue] : 90;
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        void *(*createKey)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, int, uint32_t) = dlsym(iokit, "IOHIDEventCreateKeyboardEvent");
        void (*disp)(void *, void *) = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        void *(*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        static void *client = NULL; if (!client && create) client = create(kCFAllocatorDefault);
        if (!createKey || !disp || !client) return;
        void *down = createKey(kCFAllocatorDefault, mach_absolute_time(), page, usage, 1, 0);
        if (down) { disp(client, down); CFRelease(down); }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            void *up = createKey(kCFAllocatorDefault, mach_absolute_time(), page, usage, 0, 0);
            if (up) { disp(client, up); CFRelease(up); }
        });
        DMLog([NSString stringWithFormat:@"[hid] button page 0x%x usage 0x%x pressed for %.0f ms", page, usage, ms]);
    }
    else if ([cmd isEqualToString:@"closeall"]) {   // closeall: every window closed the red light's way (the app is quit), any engine -- test set-up
        for (UIView *st in [DMAerialStages() copy]) { NSString *b = DMStageBundle(st); if (b.length) DMForceQuitBundle(b); }
        DMLog(@"[debug] closeall: every window's app quit");
    }
    else if ([cmd isEqualToString:@"fitcheck"]) {   // fitcheck: is every Fit to Window tile exactly in its slot? one line: ok/BAD + details (tests)
        NSMutableString *out = [NSMutableString string]; BOOL good = YES;
        for (NSString *b in gFitGroup) {
            UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b), cur = st.frame;
            BOOL ok = st && !CGRectIsNull(f) && fabs(f.origin.x - cur.origin.x) <= 1.0 && fabs(f.origin.y - cur.origin.y) <= 1.0 && fabs(f.size.width - cur.size.width) <= 1.0 && fabs(f.size.height - cur.size.height) <= 1.0;
            if (!ok) good = NO;
            [out appendFormat:@" %@=%@%@", [b componentsSeparatedByString:@"."].lastObject, gFitSlots[b], ok ? @"" : [NSString stringWithFormat:@"(BAD %@ want %@)", NSStringFromCGRect(cur), NSStringFromCGRect(f)]];
        }
        NSMutableString *others = [NSMutableString string];
        for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && ![gFitGroup containsObject:b]) [others appendFormat:@" %@%@", [b componentsSeparatedByString:@"."].lastObject, DMStageMinimized(st) || st.hidden ? @"(min)" : @""]; }
        DMLog([NSString stringWithFormat:@"[fitcheck] %@ group %lu:%@ | not tiled:%@", good ? @"ok" : @"BAD", (unsigned long)gFitGroup.count, out, others]);
    }
    else if ([cmd hasPrefix:@"placewin_"]) {   // placewin_<bundle>_<layout name>: put THAT app's window at a layout (fill/center/left/...), whichever app is active -- test setups
        NSString *rest = [cmd substringFromIndex:9];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (us.location == NSNotFound) return;
        NSString *bundle = [rest substringToIndex:us.location], *name = [rest substringFromIndex:us.location + 1];
        UIView *stage = DMStageForBundle(bundle); CGRect target = DMLayoutFrame(name);
        if (!stage || CGRectIsNull(target)) { DMLog([NSString stringWithFormat:@"[placewin] %@: no window or no layout %@", bundle, name]); return; }
        DMFitGroupForget(bundle);
        DMSetStageIntent(stage, target);
        DMAerialMoveStage(stage, target, ^{ DMRememberStageFrame(stage); });
        DMLog([NSString stringWithFormat:@"[placewin] %@ -> %@ %@ (window %@)", bundle, name, NSStringFromCGRect(target), NSStringFromCGRect(DMLayoutFrameWindow(name))]);
    }
    else if ([cmd hasPrefix:@"a5host_"]) {   // a5host_<bundle>_<x>_<y>_<w>_<h>_<radius>_<masked>: EXPERIMENT: write the app holder's frame / corner radius / masked corners (w<=0: frame untouched), then log what Aerial leaves of it
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (q.count < 7) return;
        UIView *stage = DMStageForBundle(q[0]); UIView *in = stage ? DMStageInnerView(stage) : nil;
        if (!in) { DMLog(@"[a5host] no such window"); return; }
        CGRect f = CGRectMake([q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue], [q[4] doubleValue]);
        if (f.size.width > 50 && f.size.height > 50) in.frame = f;
        in.layer.cornerRadius = [q[5] doubleValue]; in.layer.maskedCorners = (CACornerMask)[q[6] integerValue];
        __weak UIView *wi = in;
        for (NSNumber *t in @[@0.0, @0.05, @0.3, @1.0, @3.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *v = wi; if (!v) return;
            DMLog([NSString stringWithFormat:@"[a5host] +%.2f s: holder %@ radius %.1f masked %lu clips %d", t.doubleValue, NSStringFromCGRect(v.frame), v.layer.cornerRadius, (unsigned long)v.layer.maskedCorners, v.clipsToBounds]);
        });
    }
    else if ([cmd hasPrefix:@"sysstyle_"]) {   // sysstyle_<1 light|2 dark>: the SYSTEM appearance (like Control Center's Dark Mode button), through SpringBoard's own arbiter singleton
        long long want = [[cmd substringFromIndex:9] longLongValue];
        Class c = objc_getClass("UIUserInterfaceStyleArbiter");
        id arb = [c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance)) : nil;
        SEL cur = NSSelectorFromString(@"currentStyle"), tog = NSSelectorFromString(@"toggleCurrentStyle");
        if (!arb || ![arb respondsToSelector:cur] || ![arb respondsToSelector:tog]) { DMLog(@"[sysstyle] no arbiter"); return; }
        long long now = ((long long (*)(id, SEL))objc_msgSend)(arb, cur);
        if (now != want && (want == 1 || want == 2)) ((void (*)(id, SEL))objc_msgSend)(arb, tog);
        DMLog([NSString stringWithFormat:@"[sysstyle] was %lld, wanted %lld -> now %lld", now, want, ((long long (*)(id, SEL))objc_msgSend)(arb, cur)]);
    }
    else if ([cmd isEqualToString:@"caps"]) {   // read-only: which sleep/lock related methods exist here (nothing is called)
        SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
        for (NSString *s in @[@"_simulateLockButtonPress", @"_simulateHomeButtonPress", @"_accessibilityLockDevice", @"lockDevice", @"_lockButtonDown:", @"_lockButtonUp:"])
            DMLog([NSString stringWithFormat:@"[caps] SpringBoard responds to %@: %d", s, [sb respondsToSelector:NSSelectorFromString(s)]]);
        for (NSString *cn in @[@"SBUserAgent", @"SBLockScreenManager", @"SBBacklightController", @"SBLockHardwareButton", @"SBLockHardwareButtonActions"]) {
            Class c = objc_getClass(cn.UTF8String);
            if (!c) { DMLog([NSString stringWithFormat:@"[caps] class %@ missing", cn]); continue; }
            NSMutableArray *names = [NSMutableArray array];
            for (int meta = 0; meta < 2; meta++) {
                unsigned n = 0; Method *ms = class_copyMethodList(meta ? object_getClass(c) : c, &n);
                for (unsigned i = 0; i < n; i++) {
                    NSString *m = NSStringFromSelector(method_getName(ms[i]));
                    for (NSString *k in @[@"lock", @"dim", @"sleep", @"shared", @"screenOff", @"turnOff", @"backlight"])
                        if ([m localizedCaseInsensitiveContainsString:k]) { [names addObject:[(meta ? @"+" : @"-") stringByAppendingString:m]]; break; }
                }
                free(ms);
            }
            DMLog([NSString stringWithFormat:@"[caps] %@: %@", cn, [names componentsJoinedByString:@" "]]);
        }
    }
    else if ([cmd hasPrefix:@"seq-"]) {   // seq-green | seq-window: run a transition and capture the screen at several moments
        NSString *what = [cmd substringFromIndex:4];
        NSArray *offsets = @[@0.05, @0.20, @0.35, @0.50, @0.70, @0.95, @1.25, @1.7];
        for (NSUInteger i = 0; i < offsets.count; i++) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([offsets[i] doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
                UIWindow *host = DMStatusBarWindow();
                if (!snap || !host) return;
                [host addSubview:snap];
                UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 0.4;
                UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:snap.bounds.size format:fmt];
                UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [snap drawViewHierarchyInRect:snap.bounds afterScreenUpdates:YES]; }];
                [UIImagePNGRepresentation(img) writeToFile:[NSString stringWithFormat:@"/tmp/macstatusbar-seq-%lu.png", (unsigned long)i] atomically:YES];
                [snap removeFromSuperview];
            });
        }
        if ([what isEqualToString:@"green"]) DMLightAction(2);
        else if ([what isEqualToString:@"window"]) {
            NSString *bid = [[DMActiveApp() bundleIdentifier] length] ? [DMActiveApp() bundleIdentifier] : @"com.apple.Preferences";
            UIView *w = DMFindMilkyWayWindow(bid);
            if (w) ((void (*)(id, SEL, id))objc_msgSend)(w, NSSelectorFromString(@"maxButtonAction:"), nil);
        }
    }
    else if ([cmd isEqualToString:@"menuwins"] || [cmd isEqualToString:@"menubase"]) {   // report view classes that APPEAR after the baseline
        static NSMutableSet *baseline = nil;
        BOOL reset = [cmd isEqualToString:@"menubase"];
        if (reset || !baseline) baseline = [NSMutableSet set];
        NSMutableSet *now = [NSMutableSet set];
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden) continue;
            NSMutableArray *names = [NSMutableArray array];
            DMCollectClassNames(w, 0, names);
            [now addObject:[NSString stringWithFormat:@"WINDOW %@ level %.1f", NSStringFromClass([w class]), w.windowLevel]];
            for (NSString *n in names) [now addObject:[NSString stringWithFormat:@"%@ (level %.1f): %@", NSStringFromClass([w class]), w.windowLevel, n]];
        }
        if (!reset) {
            NSMutableSet *fresh = [now mutableCopy]; [fresh minusSet:baseline];
            int shown = 0;
            for (NSString *s in [[fresh allObjects] sortedArrayUsingSelector:@selector(compare:)]) if (shown++ < 25) DMLog([NSString stringWithFormat:@"[menuwins] NEW %@", s]);
        }
        [baseline unionSet:now];
        if (reset) DMLog(@"[menuwins] baseline recorded");
    }
    else if ([cmd isEqualToString:@"winmin"]) {   // press MilkyWay's own orange button on its first window
        Class viewClass = objc_getClass("AXWindowView");
        UIView *target = nil;
        for (UIView *v in DMMilkyWayLayer().subviews) if (viewClass && [v isKindOfClass:viewClass]) { target = v; break; }
        if (target) {
            DMLog([NSString stringWithFormat:@"[debug] pressing orange on %@ (frame before %@)", [(AXWindowView *)target bundleIdentifier], NSStringFromCGRect(target.frame)]);
            UIControl *orange = [target valueForKey:@"minButton"];   // a real press of the button, so its own target/action is what runs
            if ([orange isKindOfClass:[UIControl class]]) [orange sendActionsForControlEvents:UIControlEventTouchUpInside];
            else DMLog(@"[debug] no minButton control");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMLog([NSString stringWithFormat:@"[debug] after orange: frame %@ hidden %d alpha %.2f, %lu windows, front %@", NSStringFromCGRect(target.frame), target.hidden, target.alpha, (unsigned long)DMMilkyWayWindowCount(), [DMFrontApp() bundleIdentifier]]);
            });
        } else DMLog(@"[debug] no window to press orange on");
    }
    else if ([cmd isEqualToString:@"methods"]) {   // list launch-related selectors of the classes that start apps
        for (NSString *cn in @[@"SBMainWorkspace", @"SBWorkspace", @"SBUIController", @"SBApplicationIcon", @"SBIcon", @"SBIconController", @"SBApplication", @"SBSceneManagerCoordinator", @"SBAppSwitcherController", @"SBMainSwitcherViewController", @"SBWorkspaceEntity", @"SBApplicationSceneEntity", @"SBWorkspaceTransitionRequest", @"SBMainWorkspaceTransitionRequest", @"SBLaunchAppWorkspaceTransaction", @"SBFluidSwitcherViewController"]) {
            Class c = objc_getClass(cn.UTF8String);
            if (!c) { DMLog([NSString stringWithFormat:@"[methods] %@ missing", cn]); continue; }
            for (int meta = 0; meta < 2; meta++) {
                unsigned n = 0;
                Method *ms = class_copyMethodList(meta ? object_getClass(c) : c, &n);
                NSMutableArray *names = [NSMutableArray array];
                for (unsigned i = 0; i < n; i++) {
                    NSString *s = NSStringFromSelector(method_getName(ms[i]));
                    if ([s rangeOfString:@"activate" options:NSCaseInsensitiveSearch].location != NSNotFound || [s rangeOfString:@"launch" options:NSCaseInsensitiveSearch].location != NSNotFound || [s rangeOfString:@"transitionRequest" options:NSCaseInsensitiveSearch].location != NSNotFound || [s rangeOfString:@"requestTransition" options:NSCaseInsensitiveSearch].location != NSNotFound || [s rangeOfString:@"openApp" options:NSCaseInsensitiveSearch].location != NSNotFound) [names addObject:s];
                }
                free(ms);
                if (names.count) DMLog([NSString stringWithFormat:@"[methods] %@%@: %@", meta ? @"+" : @"-", cn, [names componentsJoinedByString:@"  "]]);
            }
        }
    }
    else if ([cmd hasPrefix:@"amangle"]) {   // amangle[_<dx>_<dy>]: shove every window aside (as a screen change might), then run Aerial's fit-to-screen on it
        NSArray *q = [cmd componentsSeparatedByString:@"_"];
        CGFloat dx = q.count > 2 ? [q[1] doubleValue] : 60.0, dy = q.count > 2 ? [q[2] doubleValue] : 40.0;
        for (UIView *s in DMAerialStages()) {
            gStageFrameBypass = YES; s.frame = CGRectOffset(s.frame, dx, dy); gStageFrameBypass = NO;
            DMLog([NSString stringWithFormat:@"[debug] %@ shoved to %@", DMStageBundle(s), NSStringFromCGRect(s.frame)]);
            SEL fit = DMAerialSel(@"_adjustStageToFitScreenIfNeeded");
            if ([s respondsToSelector:fit]) ((void (*)(id, SEL))objc_msgSend)(s, fit);
        }
    }
    else if ([cmd hasPrefix:@"switcher_"]) {   // switcher_<source>: toggle the App Switcher (like the Home gesture / Dock swipe)
        long long src = [[cmd substringFromIndex:9] longLongValue];
        id vc = DMCall(objc_getClass("SBMainSwitcherViewController"), @"sharedInstance");
        SEL sel = NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:");
        DMLog([NSString stringWithFormat:@"[debug] switcher %lld: %@ responds %d", src, vc, [vc respondsToSelector:sel]]);
        if ([vc respondsToSelector:sel]) ((void (*)(id, SEL, long long, BOOL))objc_msgSend)(vc, sel, src, YES);
        else {   // iPadOS 16: the coordinator, per window scene
            id co = DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance");
            SEL sel16 = NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:");
            id scene = DMStatusBarWindow().windowScene;
            BOOL ok = [co respondsToSelector:sel16] && scene ? ((BOOL (*)(id, SEL, long long, BOOL, id))objc_msgSend)(co, sel16, src, YES, scene) : NO;
            DMLog([NSString stringWithFormat:@"[debug] switcher (iOS 16 coordinator %@, scene %@): %d", co, scene, ok]);
            if (![co respondsToSelector:sel16] && [scene respondsToSelector:NSSelectorFromString(@"switcherController")]) {   // (iPadOS 18: the scene's own switcher controller)
                id sc = DMCall(scene, @"switcherController");
                SEL sel18 = NSSelectorFromString(@"toggleMainSwitcherWithSource:animated:");
                Method m18 = sc ? class_getInstanceMethod(object_getClass(sc), sel18) : NULL;
                BOOL ok18 = m18 && strcmp(method_getTypeEncoding(m18), "B28@0:8q16B24") == 0 ? ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(sc, sel18, src, YES) : NO;
                DMLog([NSString stringWithFormat:@"[debug] switcher (iPadOS 18 scene switcher controller %@): %d", sc, ok18]);
            }
        }
    }
    else if ([cmd hasPrefix:@"fq_"]) {   // fq_<bundle id>: force quit an app the way the menu / a card swipe does
        NSString *bid = [cmd substringFromIndex:3];
        id app = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bid);
        DMLog([NSString stringWithFormat:@"[debug] force quit %@ -> %@", bid, app]);
        if (app) DMForceQuit((SBApplication *)app);
    }
    else if ([cmd hasPrefix:@"library_"]) {   // library_<0|1>: App Library up / away (iOS 15: -presentLibraryAnimated:...; iOS 16: the calls the Dock's button uses)
        BOOL up = [[cmd substringFromIndex:8] boolValue];
        DMLog([NSString stringWithFormat:@"[debug] app library %d: %@", up, DMLibraryShowCall(up) ?: @"no call found"]);
    }
    else if ([cmd isEqualToString:@"libstate"]) {   // libstate: every App Library "is it showing" answer (read-only)
        id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
        id mgr = DMCall(ic, @"iconManager");
        NSMutableString *out = [NSMutableString stringWithFormat:@"DMLibraryVisible %d", DMLibraryVisible()];
        for (NSString *n in @[@"isOverlayLibraryViewVisible", @"isLibraryViewControllerVisible", @"isMainDisplayLibraryViewVisible", @"isOverlayTodayOrLibraryViewVisible", @"isTodayOverlaySpotlightVisible", @"isMainDisplayLibraryViewVisibilityTransitioning"])
            for (id o in @[ic ?: [NSNull null], mgr ?: [NSNull null]]) { SEL q = NSSelectorFromString(n); if ([o respondsToSelector:q]) [out appendFormat:@", %@.%@ %d", o == ic ? @"ic" : @"mgr", n, ((BOOL (*)(id, SEL))objc_msgSend)(o, q)]; }
        UIViewController *lib = nil; @try { lib = [mgr valueForKey:@"overlayLibraryViewController"]; } @catch (id e) {}
        [out appendFormat:@", overlayLibraryViewController %@ (view in window %d, hidden %d)", lib ? NSStringFromClass([lib class]) : @"nil", lib.viewIfLoaded.window != nil, lib.viewIfLoaded.hidden];
        DMLog([@"[libstate] " stringByAppendingString:out]);
    }
    else if ([cmd isEqualToString:@"winlist"]) {   // every window with its level, sorted: who is above whom
        NSArray *all = [DMAllWindows() sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel < b.windowLevel ? NSOrderedAscending : (a.windowLevel > b.windowLevel ? NSOrderedDescending : NSOrderedSame); }];
        for (UIWindow *w in all) DMLog([NSString stringWithFormat:@"[winlist] %8.1f %-42@ hidden %d alpha %.2f frame %@", w.windowLevel, NSStringFromClass([w class]), w.hidden, w.alpha, NSStringFromCGRect(w.frame)]);
    }
    else if ([cmd isEqualToString:@"locknow"]) {   // actually locks the device (SBSLockDevice via SpringBoardServices, dlsym'd), for testing the Lock Screen
        void (*lockFn)(void) = dlsym(RTLD_DEFAULT, "SBSLockDevice");
        if (lockFn) lockFn(); else DMLog(@"[debug] SBSLockDevice not found");
    }
    else if ([cmd isEqualToString:@"lockstim"]) {   // what Aerial does when the screen locks: minimizeStage on every window (without locking the iPad)
        gLockingUntil = CACurrentMediaTime() + 2.0;
        for (UIView *s in DMAerialStages()) if ([s respondsToSelector:NSSelectorFromString(@"minimizeStage")]) ((void (*)(id, SEL))objc_msgSend)(s, NSSelectorFromString(@"minimizeStage"));
    }
    else if ([cmd isEqualToString:@"appstates"]) {   // SpringBoard's process state of every windowed app
        for (UIView *s in DMAerialStages()) {
            NSString *bid = DMStageBundle(s);
            id app = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bid);
            id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
            DMLog([NSString stringWithFormat:@"[appstate] %@ %@ | %@", bid, ps, [app respondsToSelector:NSSelectorFromString(@"isRunning")] ? @"" : @""]);
        }
        DMLog([NSString stringWithFormat:@"[appstate] front app: %@", [DMFrontApp() bundleIdentifier]]);
    }
    else if ([cmd hasPrefix:@"orient_"]) {   // orient_p / orient_l / orient_r / orient_off: turn the whole interface (rotation-lock override), for testing
        NSString *which = [cmd substringFromIndex:7];
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        long long o = [which isEqualToString:@"p"] ? 1 : ([which isEqualToString:@"r"] ? 3 : 4);
        if ([which isEqualToString:@"off"]) {
            SEL off = NSSelectorFromString(@"disableLockOverrideForReason:");
            DMLog([NSString stringWithFormat:@"[orient] release override: responds %d", [mgr respondsToSelector:off]]);
            if ([mgr respondsToSelector:off]) ((void (*)(id, SEL, id))objc_msgSend)(mgr, off, @"macstatusbar-test");
            else {   // iOS 15.6.1 has no -disableLockOverrideForReason:, only -setLockOverrideEnabled:forReason:
                SEL set = NSSelectorFromString(@"setLockOverrideEnabled:forReason:");
                DMLog([NSString stringWithFormat:@"[orient] release via setLockOverrideEnabled:NO: responds %d", [mgr respondsToSelector:set]]);
                if ([mgr respondsToSelector:set]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(mgr, set, NO, @"macstatusbar-test");
            }
        } else {
            SEL on = NSSelectorFromString(@"enableLockOverrideForReason:forceOrientation:");
            DMLog([NSString stringWithFormat:@"[orient] force %lld: responds %d", o, [mgr respondsToSelector:on]]);
            if ([mgr respondsToSelector:on]) ((void (*)(id, SEL, id, long long))objc_msgSend)(mgr, on, @"macstatusbar-test", o);
        }
    }
    else if ([cmd isEqualToString:@"orientstate"]) {   // read-only: what SBOrientationLockManager currently thinks (its own succinctDescription plus each individual query method) -- diagnostic only, calls nothing that changes state
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        if (!mgr) { DMLog(@"[orientstate] no SBOrientationLockManager instance"); return; }
        SEL sels[] = { NSSelectorFromString(@"succinctDescription"), NSSelectorFromString(@"description") };
        for (int i = 0; i < 2; i++) if ([mgr respondsToSelector:sels[i]]) DMLog([NSString stringWithFormat:@"[orientstate] %@: %@", NSStringFromSelector(sels[i]), ((id (*)(id, SEL))objc_msgSend)(mgr, sels[i])]);
        NSArray<NSString *> *boolGetters = @[@"lockOverrideEnabled", @"isUserLocked", @"isEffectivelyLocked"];
        for (NSString *g in boolGetters) { SEL s = NSSelectorFromString(g); if ([mgr respondsToSelector:s]) DMLog([NSString stringWithFormat:@"[orientstate] %@ = %d", g, ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s)]); }
        NSArray<NSString *> *intGetters = @[@"effectiveLockedOrientation", @"deviceOrientationAsFarAsAppsAreConcerned", @"userLockOrientation"];
        for (NSString *g in intGetters) { SEL s = NSSelectorFromString(g); if ([mgr respondsToSelector:s]) DMLog([NSString stringWithFormat:@"[orientstate] %@ = %lld", g, ((long long (*)(id, SEL))objc_msgSend)(mgr, s)]); }
        DMLog([NSString stringWithFormat:@"[orientstate] UIScreen bounds %@, statusBarOrientation %ld, DMRealInterfaceOrientation %ld",
               NSStringFromCGSize([UIScreen mainScreen].bounds.size), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation")), DMRealInterfaceOrientation()]);
        {   // Keyboard Phase: the other readings of the interface orientation, to find one that is right after a respring in landscape
            long aio = [[UIApplication sharedApplication] respondsToSelector:NSSelectorFromString(@"activeInterfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation")) : -1;
            NSMutableString *ws = [NSMutableString string];
            for (UIWindow *w in DMAllWindows()) { NSString *c = NSStringFromClass([w class]); if (([c isEqualToString:@"SBHomeScreenWindow"] || DMSBIsBarWindowName(c) || [c isEqualToString:@"SBFloatingDockWindow"]) && w.windowScene) [ws appendFormat:@" %@ scene %ld;", c, (long)w.windowScene.interfaceOrientation]; }
            DMLog([NSString stringWithFormat:@"[orientstate] activeInterfaceOrientation %ld, device %ld,%@", aio, (long)[UIDevice currentDevice].orientation, ws]);
        }
    }
    else if ([cmd hasPrefix:@"sysvol"]) {   // sysvol: read the system volumes; sysvol_<0..1>: set the media volume (tests keep it low); sysvolring_<0..1>: the ringer volume (debug)
        id avsc = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
        SEL get = NSSelectorFromString(@"getActiveCategoryVolume:andName:"), set = NSSelectorFromString(@"setActiveCategoryVolumeTo:");
        (void)set;
        if ([cmd hasPrefix:@"sysvolring_"] && [avsc respondsToSelector:NSSelectorFromString(@"setVolumeTo:forCategory:")]) ((BOOL (*)(id, SEL, float, NSString *))objc_msgSend)(avsc, NSSelectorFromString(@"setVolumeTo:forCategory:"), [[cmd substringFromIndex:11] floatValue], @"Ringtone");
        SEL setCat = NSSelectorFromString(@"setVolumeTo:forCategory:"), getCat = NSSelectorFromString(@"getVolume:forCategory:");
        if ([cmd hasPrefix:@"sysvol_"] && [avsc respondsToSelector:setCat]) ((BOOL (*)(id, SEL, float, NSString *))objc_msgSend)(avsc, setCat, [[cmd substringFromIndex:7] floatValue], @"Audio/Video");
        float vol = -1, media = -1; NSString *name = nil;
        if ([avsc respondsToSelector:get]) ((BOOL (*)(id, SEL, float *, NSString **))objc_msgSend)(avsc, get, &vol, &name);
        if ([avsc respondsToSelector:getCat]) ((BOOL (*)(id, SEL, float *, NSString *))objc_msgSend)(avsc, getCat, &media, @"Audio/Video");
        DMLog([NSString stringWithFormat:@"[debug] sysvol: active %.2f (%@), media %.2f", vol, name, media]);
    }
    else if ([cmd hasPrefix:@"mrcmd_"]) {   // mrcmd_<n>: MRMediaRemoteSendCommand(n) to the Now Playing app, what Control Center's player sends (0 play, 1 pause, 2 toggle) (debug)
        Boolean (*send)(uint32_t, CFDictionaryRef) = (Boolean (*)(uint32_t, CFDictionaryRef))dlsym(dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY), "MRMediaRemoteSendCommand");
        uint32_t c = (uint32_t)[[cmd substringFromIndex:6] intValue];
        Boolean ok = (send && c <= 2) ? send(c, NULL) : 0;
        DMLog([NSString stringWithFormat:@"[debug] mrcmd %u sent: %d", c, ok]);
    }
    else if ([cmd hasPrefix:@"iconsizes_"]) {   // iconsizes_<bundle id>: the app icon sizes SpringBoard gives, and what an 18 pt row gets (read-only; E33)
        NSString *bid = [cmd substringFromIndex:10];
        SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        CGFloat sc = [UIScreen mainScreen].scale;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[iconsizes] %@ at %.0fx:", bid, sc];
        for (int f = 0; f <= 2 && [UIImage respondsToSelector:sel]; f += 2) {
            UIImage *i = ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)([UIImage class], sel, bid, f, sc);
            CGImageRef cg = i.CGImage;
            [out appendFormat:@" format %d = %.0fx%.0f pt, %zu bytes;", f, i.size.width, i.size.height, cg ? CGImageGetBytesPerRow(cg) * CGImageGetHeight(cg) : (size_t)0];
        }
        [out appendFormat:@" an 18 pt row gets %.0f pt", MSBDAppIconImage(bid, 18.0, sc).size.width];
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"audiosessions"]) {   // read-only: what the system's audio controller says is playing right now (shared singleton, getters only)
        id avsc = DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController");
        SEL get = NSSelectorFromString(@"attributeForKey:");
        if (!avsc || ![avsc respondsToSelector:get]) { DMLog(@"[audiosessions] no AVSystemController"); return; }
        for (NSString *k in @[@"PlayingSessionsDescriptionAttribute", @"AVSystemController_PlayingSessionsDescriptionAttribute", @"AVSystemController_AudioIsPlayingSomewhereAttribute",
                              @"AVSystemController_SomeClientIsPlayingLongFormAudioAttribute", @"AVSystemController_NowPlayingAppIsPlayingAttribute",
                              @"AVSystemController_NowPlayingAppDisplayIDAttribute", @"AVSystemController_SubscribeToNotificationsAttribute",
                              @"AVSystemController_NotificationsToRegisterAttribute"]) {
            id v = ((id (*)(id, SEL, id))objc_msgSend)(avsc, get, k);
            DMLog([NSString stringWithFormat:@"[audiosessions] %@ = (%@) %@", k, v ? NSStringFromClass([v class]) : @"nil", v]);
        }
        unsigned int n = 0;   // the controller's own method names, to see how subscribing works on this build (names only, nothing called)
        Method *methods = class_copyMethodList([avsc class], &n);
        NSMutableArray *names = [NSMutableArray array];
        for (unsigned int i = 0; i < n; i++) { NSString *m = NSStringFromSelector(method_getName(methods[i])); if ([m rangeOfString:@"otif" options:NSCaseInsensitiveSearch].location != NSNotFound || [m rangeOfString:@"ubscri"].location != NSNotFound || [m hasPrefix:@"setAttribute"]) [names addObject:m]; }
        free(methods);
        DMLog([NSString stringWithFormat:@"[audiosessions] %@ methods: %@", NSStringFromClass([avsc class]), [names componentsJoinedByString:@" "]]);
    }
    else if ([cmd isEqualToString:@"simstalemenu"]) {   // test-only: since a real device rotation can't be simulated (confirmed earlier -- forcing SBOrientationLockManager
        // doesn't drive the real screen), this exercises DMCloseMenuIfOrientationStale()'s own logic directly instead: pretends the currently-open menu was built
        // for the OTHER orientation than the live one, then calls the exact same check the 0.2 s ticker calls, to confirm it actually closes the menu. Only ever
        // touches its own tracking variable (gMenuRotatorBuiltForOrientation) and the same DMCloseOverlay() every normal close already uses.
        long live = DMRealInterfaceOrientation();
        long fake = (live == 3) ? 4 : 3;
        gMenuRotatorBuiltForOrientation = fake;
        DMLog([NSString stringWithFormat:@"[simstalemenu] live orientation %ld, pretending the open menu was built for %ld, then checking", live, fake]);
        DMCloseMenuIfOrientationStale();   // twice: an orientation-only mismatch has to hold for two ticks before it closes
        DMCloseMenuIfOrientationStale();
    }
    else if ([cmd isEqualToString:@"orientunlock"]) {   // best-effort real release: try every plausible "clear the override" method this build actually has, in order, read-only until one is found to respond
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        if (!mgr) { DMLog(@"[orientunlock] no SBOrientationLockManager instance"); return; }
        SEL removeReason = NSSelectorFromString(@"_removeLockOverrideReason:");
        SEL setEnabled = NSSelectorFromString(@"setLockOverrideEnabled:forReason:");
        SEL unlock = NSSelectorFromString(@"unlock");
        SEL resync = NSSelectorFromString(@"updateLockOverrideForCurrentDeviceOrientation");
        DMLog([NSString stringWithFormat:@"[orientunlock] available: _removeLockOverrideReason: %d, setLockOverrideEnabled:forReason: %d, unlock %d, updateLockOverrideForCurrentDeviceOrientation %d",
               [mgr respondsToSelector:removeReason], [mgr respondsToSelector:setEnabled], [mgr respondsToSelector:unlock], [mgr respondsToSelector:resync]]);
        // Every reason string any debug trigger in this file has ever used to add an override (orient_/orient2_/orient3_) -- confirmed live
        // (2026-09-23) that `unlock` and `setLockOverrideEnabled:NO forReason:` do NOT clear a reason-specific override despite responding to
        // both selectors; only calling `_removeLockOverrideReason:` with the EXACT reason string that added it actually clears it. Removing all
        // of them here regardless of which trigger is calling makes this a genuine "clear everything this file could possibly have set" reset.
        for (NSString *reason in @[@"macstatusbar-test", @"macstatusbar-test2", @"macstatusbar-a", @"macstatusbar-b"]) {
            if ([mgr respondsToSelector:removeReason]) { ((void (*)(id, SEL, id))objc_msgSend)(mgr, removeReason, reason); DMLog([NSString stringWithFormat:@"[orientunlock] called _removeLockOverrideReason:@\"%@\"", reason]); }
            if ([mgr respondsToSelector:setEnabled]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(mgr, setEnabled, NO, reason);
        }
        if ([mgr respondsToSelector:unlock]) { ((void (*)(id, SEL))objc_msgSend)(mgr, unlock); DMLog(@"[orientunlock] called unlock"); }
        if ([mgr respondsToSelector:resync]) { ((void (*)(id, SEL))objc_msgSend)(mgr, resync); DMLog(@"[orientunlock] called updateLockOverrideForCurrentDeviceOrientation"); }
    }
    else if ([cmd isEqualToString:@"smnotice_show"]) { gSMEngineNoticeForce = YES; DMLog(@"[smnotice] debug: shown at the next check (within 1 s)"); }
    else if ([cmd isEqualToString:@"smnotice_reset"]) {   // the Stage Manager engine notice counts as never shown (it comes after a respring)
        CFPreferencesSetValue(CFSTR("stageManagerEngineNoticeShown"), NULL, CFSTR("com.besiktasliseba.macstatusbaranddock"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbaranddock"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog(@"[smnotice] debug: reset (respring to see it)");
    }
    else if ([cmd isEqualToString:@"extnotice_show"]) { gExtNoticeForce = YES; DMLog(@"[extnotice] debug: shown at the next check (within 1 s)"); }
    else if ([cmd isEqualToString:@"extnotice_reset"]) {   // the notice counts as never shown (it comes on the next connect, after a respring)
        CFPreferencesSetValue(CFSTR("extDisplayNoticeShown"), NULL, CFSTR("com.besiktasliseba.macstatusbaranddock"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbaranddock"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog(@"[extnotice] debug: reset (respring, then connect the display)");
    }
    else if ([cmd isEqualToString:@"extinfo"]) {   // extinfo: external displays -- screens, SpringBoard's scenes, each status bar copy's screen and clock, our menu windows, Control Center's per-scene methods (read-only)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIScreen *s in [UIScreen screens]) DMLog([NSString stringWithFormat:@"[extinfo] screen %p %@ scale %.1f main %d display key %@", s, NSStringFromCGRect(s.bounds), s.scale, s == [UIScreen mainScreen], DMDispKeyOfScreen(s) ?: @"(the iPad's: none)"]);
#pragma clang diagnostic pop
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
            DMLog([NSString stringWithFormat:@"[extinfo] scene %@ %p state %ld screen %@", NSStringFromClass([sc class]), sc, (long)sc.activationState,
                   [sc isKindOfClass:[UIWindowScene class]] ? [NSString stringWithFormat:@"%p %@", ((UIWindowScene *)sc).screen, NSStringFromCGRect(((UIWindowScene *)sc).screen.bounds)] : @"-"]);
        for (UIView *fg in gCopies.allObjects) {
            UIView *container = DMLeadingContainer(fg); UIView *timeL = container ? DMFirstStringView(container) : nil;
            DMLog([NSString stringWithFormat:@"[extinfo] copy %p in %@ (hidden %d) external %@ alpha %.2f clock suppressed %d time alpha %.2f text %@", fg, NSStringFromClass([fg.window class]), fg.window.hidden,
                   DMExternalScreenOf(fg) ? NSStringFromCGRect(DMExternalScreenOf(fg).bounds) : @"no", DMEffectiveAlpha(fg), [objc_getAssociatedObject(fg, kClockSuppressedKey) boolValue], timeL.alpha,
                   [timeL respondsToSelector:@selector(text)] ? [(id)timeL text] : @"-"]);
        }
        for (UIWindow *w in gExtMenuWindows) DMLog([NSString stringWithFormat:@"[extinfo] external menu window %p %@ hidden %d scene %p overlay here %d", w, NSStringFromCGRect(w.bounds), w.hidden, w.windowScene, gOverlay.window == w]);
        Class ccc = objc_getClass("SBControlCenterController");
        unsigned n = 0; Method *ms = ccc ? class_copyMethodList(ccc, &n) : NULL;
        NSMutableString *sels = [NSMutableString string];
        for (unsigned i = 0; i < n; i++) { NSString *nm = NSStringFromSelector(method_getName(ms[i])); if ([nm rangeOfString:@"cene" options:0].location != NSNotFound || [nm rangeOfString:@"isplay"].location != NSNotFound || [nm hasPrefix:@"present"] || [nm hasPrefix:@"_present"]) [sels appendFormat:@" %@", nm]; }
        if (ms) free(ms);
        DMLog([NSString stringWithFormat:@"[extinfo] SBControlCenterController:%@", sels]);
    }
    else if ([cmd isEqualToString:@"orientinfo"]) {   // where everything is now
        CGSize s = [UIScreen mainScreen].bounds.size;
        DMLog([NSString stringWithFormat:@"[orientinfo] screen bounds %@, statusBarOrientation %ld, aerial window %@, menu window %@", NSStringFromCGSize(s), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation")), NSStringFromCGRect(DMAerialWindow().frame), NSStringFromCGRect(gMenuWindow.frame)]);
        DMLog([NSString stringWithFormat:@"[orientinfo] usable area %@", NSStringFromCGRect(DMUsableArea())]);
        if (gMenuWindow) {
            id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
            DMLog([NSString stringWithFormat:@"[orientinfo] menu window transform %@, origin -> screen %@, (100,0) -> screen %@, interfaceOrientation %ld", NSStringFromCGAffineTransform(gMenuWindow.transform),
                   NSStringFromCGPoint([gMenuWindow convertPoint:CGPointZero toCoordinateSpace:scr]), NSStringFromCGPoint([gMenuWindow convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr]),
                   [gMenuWindow respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(gMenuWindow, NSSelectorFromString(@"interfaceOrientation")) : -1L]);
        }
        for (UIWindow *dw in DMAllWindows()) {
            if (![NSStringFromClass([dw class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:dw];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                NSString *cn = NSStringFromClass([v class]);
                if ([cn isEqualToString:@"SBFloatingDockPlatterView"] || [cn isEqualToString:@"SBFloatingDockView"])
                    DMLog([NSString stringWithFormat:@"[orientinfo] %@ frame in dock window %@ (hidden %d)", cn, NSStringFromCGRect([v.superview convertRect:v.frame toView:dw]), v.hidden]);
            }
        }
        for (UIView *st in DMAerialStages()) DMLog([NSString stringWithFormat:@"[orientinfo] stage %@ %@", DMStageBundle(st), NSStringFromCGRect(st.frame)]);
    }
    else if ([cmd isEqualToString:@"vcorient"]) {   // vcorient: each visible window's root view controller and the orientations it supports -- read-only
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden) continue;
            UIViewController *vc = w.rootViewController;
            unsigned long mask = vc ? (unsigned long)[vc supportedInterfaceOrientations] : 0;
            BOOL autorot = vc ? [vc shouldAutorotate] : NO;
            DMLog([NSString stringWithFormat:@"[vcorient] %@ level %.1f root %@ supported mask %lu autorotate %d", NSStringFromClass([w class]), w.windowLevel, vc ? NSStringFromClass([vc class]) : @"-", mask, autorot]);
        }
    }
    else if ([cmd isEqualToString:@"sceneorient"]) {   // sceneorient: every known app scene's orientation, foreground and the orientations its app says it supports -- read-only
        for (NSString *sid in [gSceneByID allKeys]) {
            id scene = gSceneByID[sid].scene; if (!scene) continue;
            id st = nil, cl = nil; @try { st = [scene valueForKey:@"settings"]; cl = [scene valueForKey:@"clientSettings"]; } @catch (id e) {}
            long o = [st respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation")) : -1;
            unsigned long mask = [cl respondsToSelector:NSSelectorFromString(@"supportedInterfaceOrientations")] ? ((unsigned long (*)(id, SEL))objc_msgSend)(cl, NSSelectorFromString(@"supportedInterfaceOrientations")) : 999;
            long co = [cl respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(cl, NSSelectorFromString(@"interfaceOrientation")) : -1;
            DMLog([NSString stringWithFormat:@"[sceneorient] %@: settings orientation %ld foreground %d, client orientation %ld supported mask %lu (as used: %lu)", sid, o, DMSettingsForeground(st), co, mask, DMSceneSupportedOrientations(scene)]);
        }
    }
    else if ([cmd isEqualToString:@"iconlayout"]) {   // iconlayout: the Home Screen's scroll views and icon lists (frames in the window, offsets) -- read-only
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) continue;
            DMLog([NSString stringWithFormat:@"[iconlayout] window frame %@ bounds %@ transform %@", NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds), NSStringFromCGAffineTransform(w.transform)]);
            NSMutableArray *queue = [NSMutableArray arrayWithObject:w]; int n = 0;
            while (queue.count && n < 60) {
                UIView *v = queue[0]; [queue removeObjectAtIndex:0];
                NSString *c = NSStringFromClass([v class]);
                BOOL scroll = [v isKindOfClass:[UIScrollView class]], list = [c containsString:@"IconListView"] || [c containsString:@"RootFolderView"] || [c containsString:@"FolderView"];
                if ((scroll || list) && !v.hidden) {
                    n++;
                    CGRect inWin = [v convertRect:v.bounds toView:w];
                    NSString *extra = scroll ? [NSString stringWithFormat:@" offset %@ size %@ inset %@", NSStringFromCGPoint(((UIScrollView *)v).contentOffset), NSStringFromCGSize(((UIScrollView *)v).contentSize), NSStringFromUIEdgeInsets(((UIScrollView *)v).contentInset)] : @"";
                    DMLog([NSString stringWithFormat:@"[iconlayout] %@ %p frame %@ in window %@ alpha %.2f subviews %lu%@", c, v, NSStringFromCGRect(v.frame), NSStringFromCGRect(inWin), v.alpha, (unsigned long)v.subviews.count, extra]);
                    if ([c containsString:@"IconListView"] && v.subviews.count) {
                        NSMutableString *icons = [NSMutableString string];
                        for (UIView *iv in v.subviews) [icons appendFormat:@" (%.0f,%.0f %.0fx%.0f%@)", iv.frame.origin.x, iv.frame.origin.y, iv.frame.size.width, iv.frame.size.height, iv.hidden ? @" h" : @""];
                        DMLog([NSString stringWithFormat:@"[iconlayout]   icons (list transform %@):%@", NSStringFromCGAffineTransform(v.transform), icons]);
                    }
                    if ([c isEqualToString:@"SBIconListView"]) {   // the model's icon count and the rows / columns the list thinks are visible
                        NSUInteger count = 0; @try { count = [[v valueForKey:@"icons"] count]; } @catch (id e) {}
                        NSRange vr = {0, 0}, vc = {0, 0}; NSUInteger shown = 0;
                        if ([v respondsToSelector:NSSelectorFromString(@"visibleRowRange")]) vr = ((NSRange (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"visibleRowRange"));
                        if ([v respondsToSelector:NSSelectorFromString(@"visibleColumnRange")]) vc = ((NSRange (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"visibleColumnRange"));
                        if ([v respondsToSelector:NSSelectorFromString(@"numberOfDisplayedIconViews")]) shown = ((NSUInteger (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"numberOfDisplayedIconViews"));
                        DMLog([NSString stringWithFormat:@"[iconlayout]   model icons %lu, displayed icon views %lu, visible rows %@, visible columns %@", (unsigned long)count, (unsigned long)shown, NSStringFromRange(vr), NSStringFromRange(vc)]);
                    }
                }
                if (![c containsString:@"IconView"]) [queue addObjectsFromArray:v.subviews];
            }
        }
    }
    else if ([cmd isEqualToString:@"clocktree"]) { extern void DMClockTree(void); DMClockTree(); }
    else if ([cmd hasPrefix:@"wintree_"]) {   // wintree_<window class>: that window's view tree (transforms included)
        NSString *cls = [cmd substringFromIndex:8];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:cls]) continue;
            DMLog([NSString stringWithFormat:@"[atree] ==== window %@ level %.1f frame %@ bounds %@ transform %@", cls, w.windowLevel, NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds), NSStringFromCGAffineTransform(w.transform)]);
            DMDumpViewTree(w, 0);
        }
    }
    else if ([cmd hasPrefix:@"pilltf_"]) {   // pilltf_<scale>_<tx>_<ty>: transform of the hosted keyboard window (empirical placement of the pill)
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (q.count >= 3) for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBMedusaHostedKeyboardWindow"]) continue;
            CGFloat s = [q[0] doubleValue];
            w.transform = CGAffineTransformMake(s, 0, 0, s, [q[1] doubleValue], [q[2] doubleValue]);
            DMLog([NSString stringWithFormat:@"[pill] window transform %@ frame now %@", NSStringFromCGAffineTransform(w.transform), NSStringFromCGRect(w.frame)]);
        }
    }
    else if ([cmd hasPrefix:@"pillfx_"]) {   // pillfx_<w|c|h|off>: an obvious filter (invert) on the hosted keyboard's window / container / layer host, to see which level takes effect
        NSString *level = [cmd substringFromIndex:7];
        Class fc = objc_getClass("CAFilter");
        id inv = fc ? ((id (*)(id, SEL, id))objc_msgSend)((id)fc, NSSelectorFromString(@"filterWithType:"), @"colorInvert") : nil;
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBMedusaHostedKeyboardWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            if ([level isEqualToString:@"w"]) w.layer.filters = @[inv];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                NSString *cn = NSStringFromClass([v class]);
                BOOL on = ![level isEqualToString:@"off"];
                if (([level isEqualToString:@"c"] && [cn isEqualToString:@"_UISceneLayerHostContainerView"]) || ([level isEqualToString:@"h"] && [cn isEqualToString:@"_UIContextLayerHostView"]) || [level isEqualToString:@"off"])
                    v.layer.filters = on ? @[inv] : nil;
                [stack addObjectsFromArray:v.subviews];
            }
            if ([level isEqualToString:@"off"]) w.layer.filters = nil;
            DMLog([NSString stringWithFormat:@"[pill] test filter %@ (inverter %@)", level, inv]);
        }
    }
    else if ([cmd hasPrefix:@"pillhide_"]) {   // pillhide_<0|1>: hide / show the hosted keyboard scene view (to see whether it draws the pill)
        BOOL hide = [[cmd substringFromIndex:9] boolValue];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBMedusaHostedKeyboardWindow"]) continue;
            w.alpha = hide ? 0.0 : 1.0;
            DMLog([NSString stringWithFormat:@"[pill] medusa keyboard window alpha %.0f", w.alpha]);
        }
    }
    else if ([cmd isEqualToString:@"iconreload"]) {   // iconreload: the Home Screen's icons reloaded as SnowBoard does it, without the -layout iPadOS sends after it (MSBDIconZoom.m)
        id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
        SEL s = NSSelectorFromString(@"reloadIcons");
        if ([model respondsToSelector:s]) ((void (*)(id, SEL))objc_msgSend)(model, s);
        DMLog([NSString stringWithFormat:@"[iconreload] %@", [model respondsToSelector:s] ? @"done" : @"no icon model with -reloadIcons here"]);
    }
    else if ([cmd isEqualToString:@"spotlight"]) {   // opens / closes Spotlight (its search field takes the keyboard)
        SpringBoard *sbApp = (SpringBoard *)[UIApplication sharedApplication];
        SEL s = NSSelectorFromString(@"_toggleSearch");
        if ([sbApp respondsToSelector:s]) ((void (*)(id, SEL))objc_msgSend)(sbApp, s);
    }
    else if ([cmd hasPrefix:@"spotpref_"]) {   // spotpref_<actions|windows|tweaks>_<0|1>: a Spotlight switch, as Settings sets it (SpotlightBridge.h)
        NSArray *q = [[cmd substringFromIndex:9] componentsSeparatedByString:@"_"];
        NSDictionary *keys = @{@"actions": @"spotlightActions", @"windows": @"spotlightWindows", @"tweaks": @"spotlightTweakSettings"};
        if (q.count == 2 && keys[q[0]]) {
            CFPreferencesSetValue((__bridge CFStringRef)keys[q[0]], [q[1] boolValue] ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
            DMLog([NSString stringWithFormat:@"[debug] %@ = %d", keys[q[0]], [q[1] boolValue]]);
        }
    }
    else if ([cmd isEqualToString:@"spotwrite"]) DMSpotWrite(@"trigger");   // spotwrite: the list for the Spotlight app written now
    else if ([cmd isEqualToString:@"spotrows"]) {   // spotrows: the last list's rows (titles and lines under them; names only)
        NSMutableString *o = [NSMutableString stringWithFormat:@"[spotlight] list %llu (%@): %lu rows, Spotlight %@", (unsigned long long)gSpotGen,
                              gSpotItems ? [NSString stringWithFormat:@"%.0f s old", CACurrentMediaTime() - gSpotWrittenAt] : @"none", (unsigned long)gSpotItems.count, DMSpotlightShown() ? @"up" : @"not up"];
        for (NSUInteger i = 0; i < gSpotItems.count; i++) [o appendFormat:@"\n  %lu %@ \"%@\" -- %@%@", (unsigned long)i, gSpotItems[i][@"g"], gSpotItems[i][@"t"], gSpotItems[i][@"d"], gSpotItems[i][@"b"] ? [@" app " stringByAppendingString:gSpotItems[i][@"b"]] : @""];
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"spotpick_"]) {   // spotpick_<row>: as if that row of the last list were picked in Spotlight (Spotlight must be up)
        DMSpotPicked((gSpotGen << 32) | (uint64_t)[[cmd substringFromIndex:9] longLongValue]);
    }
    else if ([cmd isEqualToString:@"jbinfo"]) {   // jbinfo: what About This iPad and the Shut Down question say about the jailbreak (JailbreakInfo.h)
        DMLog([NSString stringWithFormat:@"[about] jailbreak: %@ / Shut Down: %@", DMJailbreakTitle(), DMJailbreakAfterRestart()]);
    }
    else if ([cmd hasPrefix:@"cc_"]) {   // cc_1 / cc_0: Control Center down / up
        BOOL up = [[cmd substringFromIndex:3] boolValue];
        id cc = DMControlCenterController();
        NSArray *names = up ? @[@"presentAnimated:", @"_presentAnimated:", @"presentAnimated:completion:"] : @[@"dismissAnimated:", @"_dismissAnimated:", @"dismissAnimated:completion:"];
        for (NSString *n in names) {
            SEL sel = NSSelectorFromString(n);
            if (![cc respondsToSelector:sel]) continue;
            DMLog([NSString stringWithFormat:@"[cc] %@ via %@", up ? @"presenting" : @"dismissing", n]);
            if ([n hasSuffix:@"completion:"]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(cc, sel, YES, nil); else ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, sel, YES);
            break;
        }
    }
    else if ([cmd hasPrefix:@"ccscale_"]) {   // ccscale_<k>: set the Control Center panel scale live and re-apply (logs the sizes it finds)
        gCCScale = MIN(1.0, MAX(0.5, [[cmd substringFromIndex:8] doubleValue]));
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                if ([NSStringFromClass([v class]) isEqualToString:@"SCContentView"]) {
                    DMScaleControlCenterPanel(v);
                    DMLog([NSString stringWithFormat:@"[ccscale] scale %.2f: container bounds %@ frame %@, content bounds %@", gCCScale, NSStringFromCGRect(v.superview.bounds), NSStringFromCGRect(v.superview.frame), NSStringFromCGRect(v.bounds)]);
                }
            }
        }
    }
    else if ([cmd hasPrefix:@"winhide_"]) {   // winhide_<window class>_<0|1>: hide (1) or show (0) every window of that class -- experiment, e.g. to see what is behind Aerial's layer
        NSString *rest = [cmd substringFromIndex:8];
        NSRange us = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (us.location == NSNotFound) return;
        NSString *cls = [rest substringToIndex:us.location]; BOOL hide = [[rest substringFromIndex:us.location + 1] boolValue];
        for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:cls]) { w.hidden = hide; DMLog([NSString stringWithFormat:@"[winhide] %@ hidden %d", cls, hide]); }
    }
    else if ([cmd hasPrefix:@"wintf_"]) {   // wintf_<window class>_<a>_<b>_<c>_<d>: set that window's transform (rotation part) -- experiment
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        if (q.count < 5) return;
        for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:q[0]]) {
            w.transform = CGAffineTransformMake([q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue], [q[4] doubleValue], 0, 0);
            DMLog([NSString stringWithFormat:@"[wintf] %@ transform %@ frame %@ bounds %@", q[0], NSStringFromCGAffineTransform(w.transform), NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds)]);
        }
    }
#if DEBUG
    else if ([cmd hasPrefix:@"scenecreate_"]) gSceneCreateLogs = [[cmd substringFromIndex:12] intValue];
#endif
    else if ([cmd hasPrefix:@"scenestack_"]) gSceneStackLogs = [[cmd substringFromIndex:11] intValue];
    else if ([cmd hasPrefix:@"swstack_"]) gSwitcherStackLogs = [[cmd substringFromIndex:8] intValue];   // swstack_<n>: log who creates the next n switcher transition events   // scenestack_<n>: log who sends the next n app-scene updates
    else if ([cmd hasPrefix:@"fit_"]) {   // fit_<0|1>: switch Fit to Window like its menu row (the 0.6 s watcher then spreads / tiles the windows)
        BOOL on = [[cmd substringFromIndex:4] boolValue];
        DMSetFitEnabled(on);
        DMLog([NSString stringWithFormat:@"[window] Fit to Window switched %@ (trigger)", on ? @"on" : @"off"]);
    }
    else if ([cmd hasPrefix:@"menurow_"]) {   // menurow_<title>: press the row with that title in the open menu (the real handler path)
        NSString *title = [[cmd substringFromIndex:8] stringByReplacingOccurrencesOfString:@"-" withString:@" "];
        NSMutableArray *stack = [NSMutableArray arrayWithObject:gOverlay ?: (UIView *)[UIView new]];
        BOOL found = NO;
        while (stack.count && !found) {
            UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
            if ([v isKindOfClass:[DMRow class]] && [((DMRow *)v).label.text isEqual:title] && ((DMRow *)v).handler) { ((DMRow *)v).handler(); found = YES; }
        }
        DMLog([NSString stringWithFormat:@"[menurow] %@: %@", title, found ? @"pressed" : @"not found"]);
    }
    else if ([cmd isEqualToString:@"aboutthis"]) {   // aboutthis: show the About This iPad panel
        UIView *h = DMMenuHost(); if (h) DMShowAbout(h);
    }
    else if ([cmd hasPrefix:@"fb06mesh_"]) MSBDLeg_FB06MeshProbe(cmd);   // fb06mesh_<bundle> | fb06mesh_off: FB06 probe P4, a funnel mesh on that app's window (debug)
    else if ([cmd isEqualToString:@"aboutstate"]) MSBDSystemMenusLogAboutState();   // aboutstate: About This iPad's window -- open, its desktop, frame, flags (174)
    else if ([cmd hasPrefix:@"sidechoice_"]) {   // sidechoice_<left|right>: press that half of the "which side?" prompt
        NSString *side = [cmd substringFromIndex:11];
        NSMutableArray<UIControl *> *panels = [NSMutableArray array];
        for (UIView *v in gOverlay.subviews) if ([v isKindOfClass:[UIControl class]]) [panels addObject:(UIControl *)v];
        UIControl *pick = panels.count >= 2 ? ([side isEqualToString:@"left"] ? panels[0] : ([side isEqualToString:@"right"] ? panels[1] : (panels.count >= 3 ? panels[2] : nil))) : nil;   // (sidechoice_nofit: the No Fit button)
        [pick sendActionsForControlEvents:UIControlEventTouchUpInside];
        DMLog([NSString stringWithFormat:@"[sidechoice] %@: %@", side, pick ? @"pressed" : @"no prompt"]);
    }
    else if ([cmd hasPrefix:@"a5burst_"]) {   // a5burst_<bundle>: open that app (the normal open path) and log, on EVERY display frame for 1 s, each new window's on-screen
        // state: presentation opacity and scale, whether our chrome is there and whether Aerial's own frosted material still shows -- the evidence for "Aerial's own look
        // shows first" (a frame with opacity > 0 and no chrome / Aerial's material is a frame of Aerial's look on screen).
        NSString *bundle = [cmd substringFromIndex:8];
        BOOL all = [bundle hasPrefix:@"all"];   // a5burst_all<seconds>: no app opened; every window watched (for turns, focus changes, minimize/restore)
        double secs = all && bundle.length > 3 ? [[bundle substringFromIndex:3] doubleValue] : 1.0;
        NSMutableSet *before = [NSMutableSet set]; if (!all) for (UIView *st in DMAerialStages()) [before addObject:[NSValue valueWithNonretainedObject:st]];
        CFTimeInterval t0 = CACurrentMediaTime();
        __block int n = 0, bad = 0;
        NSMutableArray<UIImage *> *pics = [NSMutableArray array];
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL {
            CFTimeInterval t = CACurrentMediaTime() - t0;
            NSMutableString *info = [NSMutableString string];
            for (UIView *st in DMAerialStages()) {
                if ([before containsObject:[NSValue valueWithNonretainedObject:st]]) continue;
                if (!all && pics.count < 16 && n % 2 == 0) {   // every other frame: the window as drawn now (UIWindow's own coordinates: the whole Aerial window, 1/4 size)
                    UIWindow *aw = st.window;
                    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 0.5;
                    CGSize sz = aw.bounds.size;
                    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(sz.width / 2, sz.height / 2) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c) {
                        [[UIColor colorWithWhite:0.5 alpha:1] setFill]; UIRectFill(CGRectMake(0, 0, sz.width / 2, sz.height / 2));
                        [aw drawViewHierarchyInRect:CGRectMake(0, 0, sz.width / 2, sz.height / 2) afterScreenUpdates:NO]; }];
                    if (img) [pics addObject:img];
                }
                CALayer *pl = st.layer.presentationLayer;
                UIView *chrome = objc_getAssociatedObject(st, kA5ChromeKey);
                int effects = 0; for (UIView *v in st.subviews) if ([v isKindOfClass:[UIVisualEffectView class]] && !v.hidden) effects++;
                float op = pl ? pl.opacity : 0; for (UIView *v = st.superview; v && pl; v = v.superview) op *= v.layer.presentationLayer ? v.layer.presentationLayer.opacity : v.layer.opacity;
                UIView *hh = DMStageInnerView(st); CALayer *hpl = hh.layer.presentationLayer;
                BOOL aerialLook = op > 0.01 && !DMStageMinimized(st) && (!chrome || chrome.hidden || effects > 0 || (hpl && hpl.maskedCorners != 0 && hpl.cornerRadius > 0.5));
                if (aerialLook) bad++;
                {   // the app holder's corners (Aerial rounds it; our theme squares the top): radius / masked corners / our mask, and any rounded big view in it
                    UIView *in = DMStageInnerView(st);
                    [info appendFormat:@" holder r %.1f corners %lu mask %@ clips %d", in.layer.cornerRadius, (unsigned long)in.layer.maskedCorners, in.layer.mask ? @"yes" : @"no", in.layer.masksToBounds];
                    for (UIView *v in in.subviews) if (v.layer.cornerRadius > 0.5) [info appendFormat:@" sub %@ r %.1f corners %lu", NSStringFromClass([v class]), v.layer.cornerRadius, (unsigned long)v.layer.maskedCorners];
                    CALayer *ipl = in.layer.presentationLayer; if (ipl) [info appendFormat:@" (on screen r %.1f corners %lu)", ipl.cornerRadius, (unsigned long)ipl.maskedCorners];
                    NSMutableArray *q = [NSMutableArray arrayWithArray:st.subviews];
                    for (int k = 0; q.count && k < 40; k++) { UIView *v = q.firstObject; [q removeObjectAtIndex:0];
                        if (v.layer.cornerRadius > 0.5 && !v.hidden && v.bounds.size.width > 100) [info appendFormat:@" [%@ %@ r %.0f c %lu clip %d bg %@ id %@]", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.layer.cornerRadius, (unsigned long)v.layer.maskedCorners, v.clipsToBounds, v.backgroundColor ? @"y" : @"n", v.accessibilityIdentifier ?: @""];
                        if (v.subviews.count < 8) [q addObjectsFromArray:v.subviews]; }
                }
                [info appendFormat:@" | %@ opacity %.2f scale %.2f chrome %@ aerial-material %d%@", DMStageBundle(st), op, pl ? [[pl valueForKeyPath:@"transform.scale.x"] doubleValue] : -1,
                     chrome ? (chrome.hidden ? @"hidden" : @"yes") : @"NO", effects, aerialLook ? @"  <-- AERIAL'S LOOK ON SCREEN" : @""];
            }
            if (n < 70 && (!all || [info containsString:@"AERIAL'S LOOK"])) DMLog([NSString stringWithFormat:@"[a5burst] frame %d at %.3f s%@", n, t, info]);
            n++;
            if (t < secs) return YES;
            if (pics.count) {
                NSUInteger cols = 4, rows = (pics.count + cols - 1) / cols; CGSize cell = pics.firstObject.size;
                UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 1.0;
                UIImage *sheet = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(cell.width * cols, cell.height * rows) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c) {
                    for (NSUInteger i = 0; i < pics.count; i++) [pics[i] drawAtPoint:CGPointMake((i % cols) * cell.width, (i / cols) * cell.height)]; }];
                [UIImagePNGRepresentation(sheet) writeToFile:@"/tmp/macstatusbar-burst.png" atomically:NO];
            }
            DMLog([NSString stringWithFormat:@"[a5burst] done: %d frames, %d with Aerial's own look on screen, %lu pictures", n, bad, (unsigned long)pics.count]);
            return NO;
        };
        [bl start];
        if (!all) DMOpenApp(bundle);
    }
    else if ([cmd isEqualToString:@"zgeo"]) {   // zgeo: every Zetsu window's geometry -- window, Zetsu's host and content (on screen), the flex frame we asked for, the scene's real settings
        for (UIWindow *w in DMZetsuWindows()) {
            NSString *b = DMZetsuWindowBundle(w);
            UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
            UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
            id<UICoordinateSpace> scr = w.screen.coordinateSpace;
            id sc = b.length ? DMSceneForBundle(b) : nil; id st = nil; @try { st = [sc valueForKey:@"settings"]; } @catch (id e) {}
            CGRect sf = [st respondsToSelector:NSSelectorFromString(@"frame")] ? ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame")) : CGRectNull;
            long so = [st respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation")) : -1;
            NSMutableString *layers = [NSMutableString string];
            NSMutableArray *q = [NSMutableArray arrayWithObject:content.layer ?: [CALayer layer]];
            for (int n = 0; q.count && n < 12; n++) { CALayer *l = q.firstObject; [q removeObjectAtIndex:0]; [layers appendFormat:@" %@%@ pos %@ mask %d delegate %@;", NSStringFromClass([l class]), NSStringFromCGRect(l.bounds), NSStringFromCGPoint(l.position), l.masksToBounds, NSStringFromClass([l.delegate class])]; [q addObjectsFromArray:l.sublayers ?: @[]]; }
            for (UIView *v = content.superview; v && v != w; v = v.superview) [layers appendFormat:@" <- %@ %@ clips %d", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.clipsToBounds];
            {   // what takes a touch at each grip (the view hit-tested there), and the order of the window's top-level views
                for (int side = 0; side < 2; side++) {
                    UIView *box = objc_getAssociatedObject(w, side == 0 ? kZetsuGripLKey : kZetsuGripRKey);
                    if (!box.superview) { [layers appendFormat:@" | grip %d: none", side]; continue; }
                    CGPoint c = [box convertPoint:CGPointMake(16, 16) toView:w];
                    UIView *hit = [w hitTest:c withEvent:nil];
                    [layers appendFormat:@" | grip %d at %@ (in %@, hidden %d alpha %.2f) -> hit %@", side, NSStringFromCGRect([box convertRect:box.bounds toView:w]), NSStringFromClass([box.superview class]), box.hidden, box.alpha, hit == box ? @"GRIP" : NSStringFromClass([hit class])];
                }
                UIView *root = objc_getAssociatedObject(w, kZetsuGripRKey) ? ((UIView *)objc_getAssociatedObject(w, kZetsuGripRKey)).superview : nil;
                for (UIView *v in root.subviews) [layers appendFormat:@" / %@%@%@", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.hidden ? @"(hidden)" : @""];
            }
            DMLog([NSString stringWithFormat:@"[zgeo] %@ window %@ | host on screen %@ bounds %@ | content bounds %@ t %@ center %@ class %@ | flex %@ | scene frame %@ orientation %ld | layers%@",
                   b, NSStringFromCGRect(w.frame), NSStringFromCGRect([host convertRect:host.bounds toCoordinateSpace:scr]), NSStringFromCGSize(host.bounds.size),
                   NSStringFromCGSize(content.bounds.size), NSStringFromCGAffineTransform(content.transform), NSStringFromCGPoint(content.center), NSStringFromClass([content class]),
                   gZetsuFlexFrames[b] ? NSStringFromCGRect(gZetsuFlexFrames[b].CGRectValue) : @"-", NSStringFromCGRect(sf), so, layers]);
        }
    }
    else if ([cmd hasPrefix:@"viewinfo_"]) {   // viewinfo_<Class>: the first such view anywhere, its subviews (2 levels) and superviews, with their look (debug)
        Class c = NSClassFromString([cmd substringFromIndex:9]);
        UIView *found = nil;
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *st = [NSMutableArray arrayWithObject:w];
            while (st.count && !found) { UIView *v = st.lastObject; [st removeLastObject]; if (c && [v isKindOfClass:c]) found = v; else [st addObjectsFromArray:v.subviews]; }
            if (found) break;
        }
        NSString *(^desc)(UIView *) = ^NSString *(UIView *v) {
            NSString *fx = [v isKindOfClass:[UIVisualEffectView class]] ? [((UIVisualEffectView *)v).effect description] : @"";
            return [NSString stringWithFormat:@"%@ %@ bg %@ a %.2f r %.1f clip %d shadow %.2f/%.0f %@", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.backgroundColor ?: @"-", v.alpha, v.layer.cornerRadius, v.clipsToBounds, v.layer.shadowOpacity, v.layer.shadowRadius, fx];
        };
        NSMutableString *o = [NSMutableString stringWithFormat:@"[viewinfo] %@", found ? desc(found) : @"none"];
        for (UIView *u = found.superview; u && o.length < 3000; u = u.superview) [o appendFormat:@"\n  up: %@", desc(u)];
        for (UIView *u in found.subviews) { [o appendFormat:@"\n  down: %@", desc(u)]; for (UIView *u2 in u.subviews) [o appendFormat:@"\n    down: %@", desc(u2)]; }
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"kbled_"]) {   // kbled_<0|1>: the Caps Lock light of external keyboards (a harmless output report: keeps a Bluetooth keyboard's link awake; debug)
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        void (*match)(HIDClientRef2, CFDictionaryRef) = dlsym(iokit, "IOHIDEventSystemClientSetMatching");
        CFArrayRef (*copyServices)(HIDClientRef2) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
        CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
        Boolean (*setProp)(void *, CFStringRef, CFTypeRef) = dlsym(iokit, "IOHIDServiceClientSetProperty");
        // (a fresh client every time: a kept one never saw a keyboard that connected after it was made, so the blink reached nothing)
        HIDClientRef2 c = create ? create(kCFAllocatorDefault) : NULL; if (c && match) match(c, (__bridge CFDictionaryRef)@{@"PrimaryUsagePage": @1, @"PrimaryUsage": @6});
        CFArrayRef list = (c && copyServices) ? copyServices(c) : NULL;
        BOOL on = [[cmd substringFromIndex:6] intValue] == 1;
        NSMutableString *o = [NSMutableString stringWithFormat:@"[kbled] %@:", on ? @"on" : @"off"];
        for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
            void *svc = (void *)CFArrayGetValueAtIndex(list, i);
            NSString *transport = CFBridgingRelease(copyProp(svc, CFSTR("Transport")));
            if (![transport containsString:@"Bluetooth"]) continue;
            Boolean ok = setProp ? setProp(svc, CFSTR("HIDCapsLockLED"), on ? kCFBooleanTrue : kCFBooleanFalse) : false;
            [o appendFormat:@" %@ -> %d", CFBridgingRelease(copyProp(svc, CFSTR("Product"))), ok];
        }
        [o appendFormat:@" (%ld keyboard services)", list ? (long)CFArrayGetCount(list) : -1L];
        if (list) CFRelease(list);
        if (c) CFRelease(c);
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"scenefg_"]) {   // scenefg_<bundle>: that app's scenes we know and whether each is in the foreground (debug)
        NSString *b = [cmd substringFromIndex:8];
        NSMutableString *o = [NSMutableString stringWithFormat:@"[scenefg] %@:", b];
        for (NSString *sid in [gSceneByID allKeys]) {
            if (![sid containsString:b]) continue;
            id sc = gSceneByID[sid].scene; id st = nil; @try { st = [sc valueForKey:@"settings"]; } @catch (id e) {}
            [o appendFormat:@" %@ alive %d foreground %d;", sid, sc != nil, st ? DMSettingsForeground(st) : -1];
        }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"sbmem"]) DMLog([NSString stringWithFormat:@"[sbmem] SpringBoard footprint %.1f MB", DMFootprintBytes(getpid()) / 1048576.0]);   // sbmem: SpringBoard's memory now
    else if ([cmd isEqualToString:@"menutitles"]) {   // menutitles: every menu title on the screen, as "name x y" centres in screen points (for finger-tap stress tests)
        NSMutableString *o = [NSMutableString stringWithString:@"[menutitles]"];
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey, kWiFiButtonKey, kClockButtonKey,
                               kBattButtonKey, kAirPodsButtonKey, kCCButtonKey, kSpotButtonKey, DM_AM_BUTTONS };
        // (one name per key, in the same order: the list once had 9 names for 11 keys and read past its end -- an exception in SpringBoard)
        static const char *names[] = { "apple", "app", "file", "edit", "view", "go", "window", "display", "audio", "ssh", "vpn", "wifi", "clock", "battery", "airpods", "cc", "spotlight",
                                       "appmenu0", "appmenu1", "appmenu2", "appmenu3", "appmenu4", "appmenu5", "appmenu6" };
        _Static_assert(sizeof(names) / sizeof(names[0]) == sizeof(keys) / sizeof(keys[0]), "menutitles: one name per key");
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.hidden || DMEffectiveAlpha(fg) < 0.5) continue;
            for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
                UIButton *b = objc_getAssociatedObject(fg, keys[i]);
                if (!b || b.hidden || b.frame.size.width < 1.0) continue;
                CGRect r = DMTitleRectOnScreen(fg, b.frame);
                [o appendFormat:@" %s=%.0f,%.0f", names[i], CGRectGetMidX(r), CGRectGetMidY(r)];
            }
            break;
        }
        DMLog(o);
    }
    else if ([cmd isEqualToString:@"menucheck"]) {   // menucheck: regression check -- opens every status bar menu from every visible status bar copy, one after another
        // (0.5 s apart), and [menugeo] asserts each menu hangs directly under its title on the screen; ends with a PASS/FAIL count and the menu closed.
        NSMutableArray *jobs = [NSMutableArray array];
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey, kWiFiButtonKey, kBattButtonKey, kAirPodsButtonKey, DM_AM_BUTTONS };
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.hidden || fg.alpha < 0.01) continue;
            for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
                UIButton *b = objc_getAssociatedObject(fg, keys[i]);
                if (b && !b.hidden && b.frame.size.width > 1.0) [jobs addObject:b];
            }
        }
        gMenuCheckPass = gMenuCheckFail = 0;
        DMLog([NSString stringWithFormat:@"[menucheck] %lu menus to open", (unsigned long)jobs.count]);
        for (NSUInteger j = 0; j <= jobs.count; j++) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * j * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMRemoveOverlayNow();
                if (j == jobs.count) { DMLog([NSString stringWithFormat:@"[menucheck] done: %d PASS, %d FAIL", gMenuCheckPass, gMenuCheckFail]); return; }
                UIButton *b = jobs[j]; UIView *fg = b.superview;
                if (!fg) return;
                if (b == objc_getAssociatedObject(fg, kSSHButtonKey)) DMOpenSSHMenu(b);
                else if (b == objc_getAssociatedObject(fg, kVPNButtonKey)) DMOpenVPNMenu(b);
                else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
                else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
                else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
                else DMOpenMenuForButton(b);
            });
        }
    }
#if DEBUG
    else if ([cmd hasPrefix:@"menusweep_"]) {   // menusweep_<ms>_<steps>: the pointer sweeping along the left-hand titles with a menu open -- each step is what the hover switch
                                               // does (DMAttachMenuHover: DMRemoveOverlayNow, then that title's menu), <ms> apart, left to right and back; then the menu closes
        NSArray *a = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        double ms = a.count > 0 ? MAX(30.0, [a[0] doubleValue]) : 150.0;
        int steps = a.count > 1 ? MAX(1, MIN(200, [a[1] intValue])) : 12;
        NSMutableArray<UIButton *> *titles = [NSMutableArray array];
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, DM_AM_BUTTONS };
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.hidden || DMEffectiveAlpha(fg) < 0.5) continue;
            for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
                UIButton *b = objc_getAssociatedObject(fg, keys[i]);
                if (b && !b.hidden && b.frame.size.width > 1.0) [titles addObject:b];
            }
            break;
        }
        [titles sortUsingComparator:^NSComparisonResult(UIButton *x, UIButton *y) { return [@(x.frame.origin.x) compare:@(y.frame.origin.x)]; }];
        if (titles.count < 2) DMLog(@"[menusweep] fewer than two titles: nothing done");
        else {
            DMLog([NSString stringWithFormat:@"[menusweep] %d steps %.0f ms apart over %lu titles", steps, ms, (unsigned long)titles.count]);
            NSUInteger n = titles.count, period = 2 * (n - 1);
            for (int k = 0; k <= steps; k++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(k * ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
                if (k == steps) { DMLog(@"[menusweep] done: closed"); DMCloseOverlay(); return; }
                NSUInteger ph = (NSUInteger)k % period, idx = ph < n ? ph : period - ph;
                UIButton *b = titles[idx];
                if (!b.superview) return;
                if (k) DMRemoveOverlayNow();   // (the first step opens the first menu, as a click on its title)
                DMOpenMenuForButton(b);
            });
        }
    }
    else if ([cmd isEqualToString:@"menukeys_hold"]) {   // menukeys_hold: the open menu's lease is no longer renewed, the menu stays (as if SpringBoard had stopped
                                                         // mid-menu): kMSBDMenuKeysStaleMs later the app's keys are its own again (common/MenuKeys.h)
        [gMenuKeysRenew invalidate]; gMenuKeysRenew = nil;
        DMLog([NSString stringWithFormat:@"[overlay] menu keys: the lease is no longer renewed (menu %@, keys with %@)", gOverlay ? @"open" : @"closed", gMenuKeysInApp ? gMenuKeysApp : @"SpringBoard"]);
    }
    else if ([cmd hasPrefix:@"wifi"] && DMWiFiTrigger(cmd)) {}   // the Wi-Fi menu's tests (WiFiMenu.h)
    else if ([cmd hasPrefix:@"battmenu"] && DMBattTrigger(cmd)) {}   // the battery menu's and the Control Center icon's tests (BatteryMenu.h)
    else if ([cmd hasPrefix:@"pod"] && DMAPTrigger(cmd)) {}   // the AirPods menu's tests: podfake_<kind>, podmenu, podmenu_rows, podmenu_probe, podmenu_pref_, podmenu_ax (AirPodsMenu.h)
    else if ([cmd hasPrefix:@"la_"] && DMLATrigger(cmd)) {}   // Live Activities in the menu bar: tests, made-up activities and the read-only probe (LiveActivities.h, LiveActivityApps.h)
    else if ([cmd hasPrefix:@"ff"] && DMFFTrigger(cmd)) {}   // the Finder menu's attached folders: ffstate, ffattach_, ffdetach_, ffopen_, ffmove_, ffrename_, ffmenu (FinderFolders.h)
    else if ([cmd hasPrefix:@"mswsm_"] && DMMSWSMTrigger(cmd)) {}   // the Mac Switcher's Stage Manager desktops (MacSwitcherSM.h)
    else if ([cmd hasPrefix:@"msw"] && DMMSWTrigger(cmd)) {}     // the Mac Switcher's tests and probes (MacSwitcher.h)
    else if ([cmd hasPrefix:@"wincard"] && DMWinCardTrigger(cmd)) {}   // the windows' App Switcher cards (WindowCards.h)
    else if ([cmd hasPrefix:@"rstrip"] && DMRStripTrigger(cmd)) {}   // the recent windows strip: rstrip, rstrip_reveal, rstrip_edge, rstrip_pick_<n> (RecentStrip.h)
    else if ([cmd hasPrefix:@"smcards"] && DMSMCardsTrigger(cmd)) {}   // the App Switcher's cards with the Stage Manager engine (SMCards.h)
    else if ([cmd hasPrefix:@"tvturn_"] && DMTVTurnTrigger(cmd)) {}   // Rotation of an extended display (TVTurn.h)
    else if ([cmd hasPrefix:@"dset_"] && DMDispSettingsTrigger(cmd)) {}   // Display Settings: dset_open_ipad / _tv, dset_state, dset_set_<ROW>_<v>, dset_reset_<ROW>, dset_useipad_ask / _ok, dset_close (DisplaySettings.h)
    else if (([cmd hasPrefix:@"lockpage_"] || [cmd hasPrefix:@"deskview_"]) && DMLockFirstPageTrigger(cmd)) {}   // Fix View to First Page and Desktop View menu tests (LockFirstPage.h)
    else if ([cmd isEqualToString:@"rzinfo"]) DMRZInfo();   // rzinfo: macOS's resize pointers -- the engines' grips, the recognizers, the fact (ResizeFact.h; read-only)
    else if ([cmd isEqualToString:@"handlesinfo"]) DMShowResizeHandlesInfo();   // handlesinfo: Show Resize Handles -- every window's handle mark and touch box (ShowResizeHandles.h; read-only)
    else if ([cmd hasPrefix:@"ptrshake"] && DMPtrShakeTrigger(cmd)) {}   // ptrshake_info / ptrshake_sim (PointerShakeSB.h)
    else if ([cmd isEqualToString:@"ptrinfo"]) DMPtrInfo();   // ptrinfo: the pointer's place with another display -- the iPad's region, the hovers (PointerRegion.h; read-only)
    else if (([cmd hasPrefix:@"disp"] || [cmd hasPrefix:@"tvdesk_"] || [cmd hasPrefix:@"dockhide_"] || [cmd hasPrefix:@"tvhover_"]) && DMDispSpikeTrigger(cmd)) {}   // the 1.8.7 per-display spike: dispinfo, dispscale_, tvdesk_, dockhide_, tvhover_ (DisplaySpike.h)
#endif
    else if ([cmd isEqualToString:@"sshmenu"]) {   // sshmenu: open the menu of the SSH icon in the status bar
        for (UIView *fg in gCopies.allObjects) {
            UIButton *b = objc_getAssociatedObject(fg, kSSHButtonKey);
            if (b && fg.window && !fg.window.hidden) { DMOpenSSHMenu(b); break; }
        }
    }
    else if ([cmd hasPrefix:@"brightuser_"]) {   // brightuser_<0...1>: the screen brightness as the user sets it (the brightness keys' way, BrightnessKey.x). NOT kept through a
        // respring: SpringBoard applies the stored level (com.apple.springboard SBBacklightLevel2) at its start, with Auto-Brightness on top (A12Z 18.5, 27 Oct)
        double level = MIN(1.0, MAX(0.0, [[cmd substringFromIndex:11] doubleValue])), was = [UIScreen mainScreen].brightness;
        Class bc = objc_getClass("SBDisplayBrightnessController");
        SEL set = NSSelectorFromString(@"setBrightnessLevel:animated:");
        Method m = bc ? class_getInstanceMethod(bc, set) : NULL;
        BOOL ok = m && [DMSMSigOfMethod(m) isEqualToString:@"B@:fB"];
        if (ok) { id ctl = [bc new]; ok = ((BOOL (*)(id, SEL, float, BOOL))objc_msgSend)(ctl, set, (float)level, NO); }
        DMLog([NSString stringWithFormat:@"[brightness] user level set to %.2f: %@ (was %.2f, now %.2f)", level, m ? (ok ? @"done" : @"refused") : @"no SBDisplayBrightnessController", was, [UIScreen mainScreen].brightness]);
    }
    else if ([cmd hasPrefix:@"brightness_"]) {   // brightness_<0...1>: the screen brightness
        BOOL restore = [[cmd substringFromIndex:11] isEqualToString:@"restore"];   // brightness_restore: auto-brightness back on, a normal level
        double level = restore ? 0.66 : [[cmd substringFromIndex:11] doubleValue], was = [UIScreen mainScreen].brightness;   // (was: the level before, read first)
        void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        { float (*gc)(void) = bks ? dlsym(bks, "BKSDisplayBrightnessGetCurrent") : NULL; if (gc) DMLog([NSString stringWithFormat:@"[brightness] before: backboardd %.3f, UIScreen %.3f", gc(), was]); }
        void (*setBrightness)(float, int) = bks ? dlsym(bks, "BKSDisplayBrightnessSet") : NULL;
        void (*setAuto)(int) = bks ? dlsym(bks, "BKSDisplayBrightnessSetAutoBrightnessEnabled") : NULL;
        if (setAuto && ([[NSFileManager defaultManager] fileExistsAtPath:@"/tmp/msb-brightness-autooff"] || restore)) setAuto(restore ? 1 : 0);   // (auto-brightness is left as the user has it, unless asked)
        if (setBrightness) setBrightness((float)level, 1);
        else [UIScreen mainScreen].brightness = level;
        float (*getCurrent)(void) = bks ? dlsym(bks, "BKSDisplayBrightnessGetCurrent") : NULL;
        float bl = [[UIDevice currentDevice] respondsToSelector:NSSelectorFromString(@"_backlightLevel")] ? ((float (*)(id, SEL))objc_msgSend)([UIDevice currentDevice], NSSelectorFromString(@"_backlightLevel")) : -1.0f;
        DMLog([NSString stringWithFormat:@"[brightness] set to %.2f via %@ (was %.2f, now %.2f; backboardd %.3f, backlight %.3f)", level, setBrightness ? @"BackBoardServices" : @"UIScreen", was, [UIScreen mainScreen].brightness, getCurrent ? getCurrent() : -1.0f, bl]);
    }
    else if ([cmd hasPrefix:@"autobright_"]) {   // autobright_<0|1>: auto-brightness off / on (debug; to put back what the user had)
        void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        void (*setAuto)(int) = bks ? dlsym(bks, "BKSDisplayBrightnessSetAutoBrightnessEnabled") : NULL;
        int on = [[cmd substringFromIndex:11] intValue] == 1;
        if (setAuto) setAuto(on);
        DMLog([NSString stringWithFormat:@"[brightness] auto-brightness %@ (%d)", on ? @"on" : @"off", setAuto != NULL]);
    }
    else if ([cmd isEqualToString:@"savewindows"]) { DMSaveWindowState(); DMLog(@"[restore] state saved"); }
    else if ([cmd hasPrefix:@"unlockpass_"]) {   // unlockpass_<code>: unlock with the passcode (the owner gave it for testing on the second iPad)
        NSString *code = [cmd substringFromIndex:11];
        id mgr = DMSBManager("SBLockScreenManager");
        for (NSString *n in @[@"attemptUnlockWithPasscode:finishUIUnlock:", @"_attemptUnlockWithPasscode:finishUIUnlock:"]) {
            SEL sel = NSSelectorFromString(n);
            if (![mgr respondsToSelector:sel]) continue;
            BOOL ok = ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(mgr, sel, code, YES);
            DMLog([NSString stringWithFormat:@"[unlock] %@ -> %d", n, ok]);
            break;
        }
    }
    else if ([cmd hasPrefix:@"devorient_"]) {   // devorient_<0..6>: fake the PHYSICAL device orientation in backboardd (the XCUITest rotation path) -- works with the iPad lying flat; 0 = back to the real sensor
        long o = [[cmd substringFromIndex:10] integerValue];
        void (*setAuto)(long) = (void (*)(long))dlsym(RTLD_DEFAULT, "BKSHIDServicesSetDeviceOrientationForAutomation");
        long (*getCur)(void) = (long (*)(void))dlsym(RTLD_DEFAULT, "BKSHIDGetCurrentDeviceOrientation");
        DMLog([NSString stringWithFormat:@"[devorient] set %ld: function %p, backboardd device orientation before %ld, UIDevice %ld", o, setAuto, getCur ? getCur() : -1, (long)[UIDevice currentDevice].orientation]);
        if (setAuto) setAuto(o);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[devorient] after: backboardd %ld, UIDevice %ld, screen %@, statusBarOrientation %ld, aerial window %@", getCur ? getCur() : -1, (long)[UIDevice currentDevice].orientation,
                   NSStringFromCGSize([UIScreen mainScreen].bounds.size), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation")), NSStringFromCGRect(DMAerialWindow().frame)]);
        });
    }
    else if ([cmd hasPrefix:@"sbrot_"]) {   // sbrot_reset: -[SpringBoard _resetForceRotate]. sbrot_<n> (_forceRotateToOrientation:withCompletion:) is DISABLED: it asserts
        // "Failed to force orientation" when a turn takes over 1 s, which crashed SpringBoard twice on the iPad 2 (iOS 16). Use rot_<n> instead.
        id app = [UIApplication sharedApplication];
        if ([[cmd substringFromIndex:6] isEqualToString:@"reset"]) {
            SEL s = NSSelectorFromString(@"_resetForceRotate");
            if ([app respondsToSelector:s]) ((void (*)(id, SEL))objc_msgSend)(app, s);
            DMLog([NSString stringWithFormat:@"[sbrot] reset (responds %d)", [app respondsToSelector:s]]);
        } else DMLog(@"[sbrot] disabled (it can crash SpringBoard): use rot_<1..4> / rot_off");
    }
    else if ([cmd hasPrefix:@"rot_"]) {   // rot_<1..4>: turn the screen with the user's rotation lock (unlock, 0.5 s, lock:o) -- works lying flat; rot_off: the user's own lock state back
        // (lock: while already locked, or in the same run-loop turn as unlock, does not turn anything). The user's lock state before the first rot_ is kept in
        // /tmp/msb-rot-userlock ("<locked> <orientation>") until rot_off.
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        SEL lockSel = NSSelectorFromString(@"lock:"), unlockSel = NSSelectorFromString(@"unlock"), isLockedSel = NSSelectorFromString(@"isUserLocked"), userOSel = NSSelectorFromString(@"userLockOrientation");
        if (![mgr respondsToSelector:lockSel] || ![mgr respondsToSelector:unlockSel] || ![mgr respondsToSelector:isLockedSel]) { DMLog(@"[rot] no lock:/unlock on this build"); return; }
        NSString *arg = [cmd substringFromIndex:4];
        NSString *stateFile = @"/tmp/msb-rot-userlock";
        BOOL locked = ((BOOL (*)(id, SEL))objc_msgSend)(mgr, isLockedSel);
        long long userO = [mgr respondsToSelector:userOSel] ? ((long long (*)(id, SEL))objc_msgSend)(mgr, userOSel) : 0;
        if ([arg isEqualToString:@"off"]) {
            NSArray *saved = [[NSString stringWithContentsOfFile:stateFile encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@" "];
            BOOL wasLocked = saved.count == 2 && [saved[0] intValue] == 1; long long wasO = saved.count == 2 ? [saved[1] longLongValue] : 0;
            if (locked) ((void (*)(id, SEL))objc_msgSend)(mgr, unlockSel);
            if (wasLocked && wasO >= 1 && wasO <= 4)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ ((void (*)(id, SEL, long long))objc_msgSend)(mgr, lockSel, wasO); });
            unlink(stateFile.UTF8String);
            DMLog([NSString stringWithFormat:@"[rot] off: the user's rotation lock back to %@", wasLocked ? [NSString stringWithFormat:@"locked (%lld)", wasO] : @"unlocked"]);
            // (Keyboard Phase: checked again 1.5 s later and put right if anything -- a late lock: from a turn asked just before -- changed it back)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                BOOL nowLocked = ((BOOL (*)(id, SEL))objc_msgSend)(mgr, isLockedSel);
                if (nowLocked != wasLocked) {
                    if (wasLocked && wasO >= 1 && wasO <= 4) ((void (*)(id, SEL, long long))objc_msgSend)(mgr, lockSel, wasO); else ((void (*)(id, SEL))objc_msgSend)(mgr, unlockSel);
                    DMLog([NSString stringWithFormat:@"[rot] off: the lock was %@ again 1.5 s later: put back", nowLocked ? @"on" : @"off"]);
                } else DMLog([NSString stringWithFormat:@"[rot] off: verified, the user's lock is %@", nowLocked ? @"on" : @"off"]);
            });
            return;
        }
        BOOL unlockOnly = [arg isEqualToString:@"free"];   // (rot_free: the lock off until rot_off -- the screen follows the iPad, sbdevorient_<n> turns it)
        long long o = unlockOnly ? 0 : [arg longLongValue];
        if (!unlockOnly && (o < 1 || o > 4)) return;
        if (access(stateFile.UTF8String, F_OK) != 0) [[NSString stringWithFormat:@"%d %lld", locked, userO] writeToFile:stateFile atomically:YES encoding:NSUTF8StringEncoding error:nil];
        if (locked) ((void (*)(id, SEL))objc_msgSend)(mgr, unlockSel);
        if (unlockOnly) DMLog(@"[rot] free: the rotation lock is off until rot_off");
        else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ((void (*)(id, SEL, long long))objc_msgSend)(mgr, lockSel, o);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMLog([NSString stringWithFormat:@"[rot] %lld: screen %@ statusBarOrientation %ld", o, NSStringFromCGSize([UIScreen mainScreen].bounds.size), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"))]);
            });
        });
        if (!unlockOnly) DMLog([NSString stringWithFormat:@"[rot] %lld asked (was locked %d)", o, locked]);
        // Safety net (a test once left the iPad 2 locked in the wrong turn for the owner): 10 minutes after the last rot_ with no rot_off, the user's own
        // rotation lock state comes back by itself.
        static int rotGeneration = 0; int gen = ++rotGeneration;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(600 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gen != rotGeneration || access(stateFile.UTF8String, F_OK) != 0) return;
            DMLog(@"[rot] 10 minutes after the last turn with no rot_off: the user's rotation lock back");
            DMRunTrigger(@"rot_off");
        });
    }
    else if ([cmd hasPrefix:@"uidevorient_"] || [cmd hasPrefix:@"sbdevorient_"]) {   // uidevorient_<n>: -[UIDevice setOrientation:animated:] (posts the device-orientation notification a real turn posts); sbdevorient_<n>: -[SpringBoard _setDeviceOrientation:animated:logMessage:]
        BOOL sb = [cmd hasPrefix:@"sbdevorient_"];
        long o = [[cmd substringFromIndex:sb ? 12 : 12] integerValue];
        long before = (long)[UIDevice currentDevice].orientation;
        if (sb) {
            SEL sel = NSSelectorFromString(@"_setDeviceOrientation:animated:logMessage:");
            id app = [UIApplication sharedApplication];
            if ([app respondsToSelector:sel]) ((void (*)(id, SEL, long, BOOL, id))objc_msgSend)(app, sel, o, YES, @"macstatusbar-test");
            DMLog([NSString stringWithFormat:@"[devorient] SpringBoard _setDeviceOrientation %ld (responds %d), UIDevice before %ld", o, [app respondsToSelector:sel], before]);
        } else {
            SEL sel = NSSelectorFromString(@"setOrientation:animated:");
            UIDevice *dev = [UIDevice currentDevice];
            if ([dev respondsToSelector:sel]) ((void (*)(id, SEL, long, BOOL))objc_msgSend)(dev, sel, o, YES);
            DMLog([NSString stringWithFormat:@"[devorient] UIDevice setOrientation %ld (responds %d), before %ld", o, [dev respondsToSelector:sel], before]);
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[devorient] after: UIDevice %ld, screen %@, statusBarOrientation %ld, aerial window %@", (long)[UIDevice currentDevice].orientation,
                   NSStringFromCGSize([UIScreen mainScreen].bounds.size), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation")), NSStringFromCGRect(DMAerialWindow().frame)]);
        });
    }
    else if ([cmd isEqualToString:@"awinorient"]) {   // awinorient: Aerial's window layer -- its UIKit rotation state (getters only)
        UIWindow *w = DMAerialWindow();
        if (!w) { DMLog(@"[awinorient] no Aerial window"); return; }
        NSMutableString *out = [NSMutableString stringWithFormat:@"[awinorient] frame %@ bounds %@ transform %@ root %@", NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds), NSStringFromCGAffineTransform(w.transform), NSStringFromClass([w.rootViewController class])];
        for (NSString *g in @[@"interfaceOrientation", @"_windowInterfaceOrientation", @"_toWindowOrientation", @"_fromWindowOrientation", @"_orientationForRootTransform", @"_orientationForViewTransform"]) {
            SEL s = NSSelectorFromString(g); if ([w respondsToSelector:s]) [out appendFormat:@" %@=%ld", g, ((long (*)(id, SEL))objc_msgSend)(w, s)];
        }
        for (NSString *g in @[@"autorotates", @"_windowOwnsInterfaceOrientation", @"_windowOwnsInterfaceOrientationTransform", @"isInterfaceAutorotationDisabled", @"_shouldControlAutorotation", @"isRotating"]) {
            SEL s = NSSelectorFromString(g); if ([w respondsToSelector:s]) [out appendFormat:@" %@=%d", g, ((BOOL (*)(id, SEL))objc_msgSend)(w, s)];
        }
        UIView *root = w.subviews.firstObject;
        [out appendFormat:@" | first subview %@ frame %@ transform %@", NSStringFromClass([root class]), NSStringFromCGRect(root.frame), NSStringFromCGAffineTransform(root.transform)];
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"sbnote_"]) {   // sbnote_<o>: -[SpringBoard noteInterfaceOrientationChanged:o duration:0.3 updateMirroredDisplays:YES force:NO logMessage:] (the variant Aerial 5.0 watches)
        long o = [[cmd substringFromIndex:7] integerValue];
        SEL s = NSSelectorFromString(@"noteInterfaceOrientationChanged:duration:updateMirroredDisplays:force:logMessage:");
        id app = [UIApplication sharedApplication];
        if (o >= 1 && o <= 4 && [app respondsToSelector:s]) ((void (*)(id, SEL, long, double, BOOL, BOOL, id))objc_msgSend)(app, s, o, 0.3, YES, NO, @"macstatusbar-test");
        DMLog([NSString stringWithFormat:@"[sbnote] %ld responds %d -> aerial window %@", o, [app respondsToSelector:s], NSStringFromCGRect(DMAerialWindow().frame)]);
    }
    else if ([cmd hasPrefix:@"awinrot"]) {   // awinrot_sb: SpringBoard's own "follow the active interface orientation" on Aerial's window; awinrot_<o>: UIKit _updateToInterfaceOrientation:o duration:0.3 force:YES
        UIWindow *w = DMAerialWindow();
        NSString *arg = cmd.length > 8 ? [cmd substringFromIndex:8] : @"sb";
        if (!w) return;
        if ([arg isEqualToString:@"sb"]) {
            SEL s = NSSelectorFromString(@"sb_updateInterfaceOrientationFromActiveInterfaceOrientation");
            if ([w respondsToSelector:s]) ((void (*)(id, SEL))objc_msgSend)(w, s);
            DMLog([NSString stringWithFormat:@"[awinrot] sb_update... responds %d -> frame %@", [w respondsToSelector:s], NSStringFromCGRect(w.frame)]);
        } else if ([arg hasPrefix:@"r"]) {   // awinrot_r<o>: _setRotatableViewOrientation:o updateStatusBar:NO duration:0.3 force:YES (does not ask -autorotates)
            SEL s = NSSelectorFromString(@"_setRotatableViewOrientation:updateStatusBar:duration:force:");
            long o = [[arg substringFromIndex:1] integerValue];
            if (o >= 1 && o <= 4 && [w respondsToSelector:s]) ((void (*)(id, SEL, long, BOOL, double, BOOL))objc_msgSend)(w, s, o, NO, 0.3, YES);
            DMLog([NSString stringWithFormat:@"[awinrot] _setRotatableViewOrientation %ld responds %d -> frame %@", o, [w respondsToSelector:s], NSStringFromCGRect(w.frame)]);
        } else {
            SEL s = NSSelectorFromString(@"_updateToInterfaceOrientation:duration:force:");
            if ([w respondsToSelector:s]) ((void (*)(id, SEL, long, double, BOOL))objc_msgSend)(w, s, [arg integerValue], 0.3, YES);
            DMLog([NSString stringWithFormat:@"[awinrot] _updateToInterfaceOrientation %ld responds %d -> frame %@", (long)[arg integerValue], [w respondsToSelector:s], NSStringFromCGRect(w.frame)]);
        }
    }
    else if ([cmd hasPrefix:@"orient2_"]) {   // orient2_<1|3|4>: another way to force the interface orientation (private override with force)
        long o = [[cmd substringFromIndex:8] integerValue];
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        SEL add = NSSelectorFromString(@"_addLockOverrideReason:orientation:force:"), upd = NSSelectorFromString(@"updateLockOverrideForCurrentDeviceOrientation"), rm = NSSelectorFromString(@"_removeLockOverrideReason:");
        if ([mgr respondsToSelector:rm]) ((void (*)(id, SEL, id))objc_msgSend)(mgr, rm, @"macstatusbar-test2");
        if (o > 0 && [mgr respondsToSelector:add]) ((void (*)(id, SEL, id, long, BOOL))objc_msgSend)(mgr, add, @"macstatusbar-test2", o, YES);
        if ([mgr respondsToSelector:upd]) ((void (*)(id, SEL))objc_msgSend)(mgr, upd);
        DMLog([NSString stringWithFormat:@"[orient2] %ld: add %d update %d", o, [mgr respondsToSelector:add], [mgr respondsToSelector:upd]]);
    }
    else if ([cmd hasPrefix:@"orient3_"]) {   // orient3_<3|4>: try several ways of turning the interface, one after the other, logging the orientation after each
        long o = [[cmd substringFromIndex:8] integerValue];
        id mgr = DMCall(objc_getClass("SBOrientationLockManager"), @"sharedInstance");
        NSArray<void (^)(void)> *attempts = @[
            ^{ SEL sel = NSSelectorFromString(@"enableLockOverrideForReason:suggestOrientation:"); if ([mgr respondsToSelector:sel]) ((void (*)(id, SEL, id, long))objc_msgSend)(mgr, sel, @"macstatusbar-a", o); },
            ^{ SEL sel = NSSelectorFromString(@"setLockOverrideEnabled:forReason:"); if ([mgr respondsToSelector:sel]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(mgr, sel, YES, @"macstatusbar-b"); },
            ^{ @try { [[UIDevice currentDevice] setValue:@(o) forKey:@"orientation"]; } @catch (id e) {} },
            ^{ id ua = DMCall(objc_getClass("SBUIController"), @"sharedInstance"); SEL sel = NSSelectorFromString(@"_setRequiredInterfaceOrientation:"); if ([ua respondsToSelector:sel]) ((void (*)(id, SEL, long))objc_msgSend)(ua, sel, o); },
        ];
        for (NSUInteger i = 0; i < attempts.count; i++) {
            void (^attempt)(void) = attempts[i];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((1.0 + 3.0 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                attempt();
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    DMLog([NSString stringWithFormat:@"[orient3] attempt %lu: screen %@ statusBarOrientation %ld", (unsigned long)i, NSStringFromCGSize([UIScreen mainScreen].bounds.size), ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"))]);
                });
            });
        }
    }
    else if ([cmd hasPrefix:@"kbtf_"]) {   // kbtf_<a>_<d>_<tx>_<ty>: set Aerial's keyboard host transform by hand (touch /tmp/msb-kbfix-off first, or the fixer puts its own back) -- experiment
        NSArray *q = [[cmd substringFromIndex:5] componentsSeparatedByString:@"_"];
        if (q.count < 4) return;
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
            UIView *h0 = DMAerialKeyboardHostIn(w);
            for (UIView *h in h0 ? @[h0] : @[]) {
                UIView *v = h;
                if (q.count >= 5 && [q[4] isEqualToString:@"p"]) for (UIView *c in h.subviews) if ([NSStringFromClass([c class]) isEqualToString:@"_UIScenePresentationView"]) v = c;   // 5th part "p": the presentation view inside
                v.transform = CGAffineTransformMake([q[0] doubleValue], 0, 0, [q[1] doubleValue], [q[2] doubleValue], [q[3] doubleValue]);
                DMLog([NSString stringWithFormat:@"[kbtf] host transform %@ frame %@ clips %d, window clips %d", NSStringFromCGAffineTransform(v.transform), NSStringFromCGRect(v.frame), v.clipsToBounds, w.clipsToBounds]);
            }
        }
    }
    else if ([cmd isEqualToString:@"kbprobe"]) {   // kbprobe: what the hosted keyboard scene in Aerial's keyboard window is made of
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
            {   // geometry of the whole tree
                NSMutableArray *g = [NSMutableArray arrayWithObject:@[w, @0]];
                while (g.count) {
                    NSArray *e = g.lastObject; [g removeLastObject];
                    UIView *v = e[0]; int d = [e[1] intValue];
                    DMLog([NSString stringWithFormat:@"[kbgeo] %*s%@ frame %@ bounds %@ tf %@ layerT %@", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), NSStringFromCGAffineTransform(v.transform), NSStringFromCGRect(v.layer.bounds)]);
                    for (UIView *s in [v.subviews reverseObjectEnumerator]) [g addObject:@[s, @(d + 1)]];
                }
            }
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                NSString *cn = NSStringFromClass([v class]);
                if (![cn isEqualToString:@"_UIScenePresentationView"] && ![cn isEqualToString:@"_UIKeyboardLayerHostView"]) continue;
                NSMutableString *iv = [NSMutableString string];
                for (Class c = [v class]; c && c != [UIView class]; c = class_getSuperclass(c)) {
                    unsigned n = 0; Ivar *l = class_copyIvarList(c, &n);
                    for (unsigned i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(l[i]); [iv appendFormat:@" %@.%s:%s", NSStringFromClass(c), ivar_getName(l[i]), t ?: "?"]; }
                    free(l);
                }
                DMLog([NSString stringWithFormat:@"[kbprobe] %@ %p ivars:%@", cn, v, iv]);
                for (NSString *k in @[@"scene", @"_scene", @"presenter", @"_presenter", @"presentationManager", @"_presentationManager", @"sceneIdentifier", @"identifier", @"hostedScene"]) {
                    id val = nil; @try { val = [v valueForKey:k]; } @catch (id e) {}
                    if (val) DMLog([NSString stringWithFormat:@"[kbprobe]   %@ = %@ (%@)", k, NSStringFromClass([val class]), [[val description] length] > 300 ? [[val description] substringToIndex:300] : val]);
                }
            }
        }
    }
    else if ([cmd hasPrefix:@"kbscene_"]) {   // kbscene_<orientation>_<w>_<h>: give the keyboard scene that orientation and size (experiment)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                if (![NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) continue;
                id scene = nil; for (NSString *k in @[@"scene", @"_scene"]) { @try { scene = [v valueForKey:k]; } @catch (id e) {} if (scene) break; }
                if (!scene || q.count < 3) { DMLog(@"[kbscene] no scene found or bad arguments"); continue; }
                @try {
                    id settings = [scene valueForKey:@"settings"];
                    id m = [settings mutableCopy];
                    DMLog([NSString stringWithFormat:@"[kbscene] scene %@ settings %@ orientation %ld frame %@", NSStringFromClass([scene class]), NSStringFromClass([settings class]), [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : -1L, [settings respondsToSelector:NSSelectorFromString(@"frame")] ? NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"))) : @"-"]);
                    ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), [q[0] integerValue]);
                    ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), CGRectMake(0, 0, [q[1] doubleValue], [q[2] doubleValue]));
                    ((void (*)(id, SEL, id, id))objc_msgSend)(scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), m, nil);
                    DMLog(@"[kbscene] settings updated");
                } @catch (id e) { DMLog([NSString stringWithFormat:@"[kbscene] exception %@", e]); }
            }
        }
    }
    else if ([cmd hasPrefix:@"ccperf_"]) {   // ccperf_<opts>: present Control Center while timing every frame; opts: m = full-screen material off, v = panel blur off, n = nothing
        NSString *opts = [cmd substringFromIndex:7];
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                NSString *cn = NSStringFromClass([v class]);
                if ([opts containsString:@"m"] && [cn isEqualToString:@"MTMaterialView"] && v.bounds.size.width > 1000.0) { v.hidden = YES; DMLog(@"[ccperf] full-screen material hidden"); }
                if ([opts containsString:@"v"] && [cn isEqualToString:@"UIVisualEffectView"] && v.bounds.size.width > 300.0) { v.hidden = YES; DMLog(@"[ccperf] panel blur hidden"); }
            }
        }
        DMWatchFrameGaps(2.4);
        id cc = DMControlCenterController();
        if ([cc respondsToSelector:NSSelectorFromString(@"presentAnimated:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, NSSelectorFromString(@"presentAnimated:"), YES);
    }
    else if ([cmd hasPrefix:@"ccrec_"]) {   // ccrec_<seconds>: log the Control Center window's big views frame by frame
        gCCRecorder = [DMCCRecorder new];
        gCCRecorder.start = CACurrentMediaTime(); gCCRecorder.until = gCCRecorder.start + [[cmd substringFromIndex:6] doubleValue]; gCCRecorder.last = [NSMutableDictionary dictionary];
        gCCRecorder.link = [CADisplayLink displayLinkWithTarget:gCCRecorder selector:@selector(tick:)];
        [gCCRecorder.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        DMLog(@"[ccrec] start");
    }
    else if ([cmd hasPrefix:@"framegap_"]) {   // framegap_<seconds>: log every display frame that took much longer than it should (main thread stalls)
        DMWatchFrameGaps([[cmd substringFromIndex:9] doubleValue]);
    }
    else if ([cmd isEqualToString:@"screenwake"] || [cmd isEqualToString:@"wake"]) {   // screenwake / wake: turn the screen on (Phase 2b: "wake" used to be defined twice; the Aerial stage wake is now "wakestages")
        SBBacklightController *bl = DMShared("SBBacklightController", @selector(sharedInstance));
        if ([bl respondsToSelector:@selector(turnOnScreenFullyWithBacklightSource:)]) [bl turnOnScreenFullyWithBacklightSource:1];
        DMLog(@"[debug] screen wake requested");
    }
    else if ([cmd isEqualToString:@"wakestages"]) DMWakeAllStages(@"trigger");   // wakestages: wake every Aerial stage (was the shadowing "wake")
    else if ([cmd isEqualToString:@"appmin"]) DMMinimizeActiveApp();   // the app menu's Minimize
    else if ([cmd isEqualToString:@"fqall"]) DMForceQuitAll();
    else if ([cmd hasPrefix:@"atrigger_"]) {   // atrigger_<bundle id>: open that app as a window through Aerial directly (no toggle needed)
        CGRect target = DMNewWindowFrame();
        DMLog([NSString stringWithFormat:@"[debug] atrigger %@", [cmd substringFromIndex:9]]);
        DMAerialTrigger([cmd substringFromIndex:9], target);
    }
    else if ([cmd hasPrefix:@"scenedesc_"]) {   // scenedesc_<bundle id>: the live scene's settings, in full
        id scene = DMSceneForBundle([cmd substringFromIndex:10]);
        @try { DMLog([NSString stringWithFormat:@"[scenedesc] %@ settings:\n%@\nclient settings:\n%@", [cmd substringFromIndex:10], [scene valueForKey:@"settings"], [scene respondsToSelector:NSSelectorFromString(@"clientSettings")] ? [scene valueForKey:@"clientSettings"] : @"(none)"]); } @catch (id e) { DMLog(@"[scenedesc] exception"); }
    }
    else if ([cmd hasPrefix:@"atree_"]) {   // atree_<bundle id>: that window's view tree
        UIView *s = DMStageForBundle([cmd substringFromIndex:6]);
        DMLog([NSString stringWithFormat:@"[atree] ==== %@", [cmd substringFromIndex:6]]);
        if (s) DMDumpViewTree(s, 0);
    }
    else if ([cmd isEqualToString:@"atree"] || [cmd isEqualToString:@"afix"]) {   // the top window's view tree (afix: first ask Aerial to fit the content to the window)
        UIView *s = DMTopStage();
        if ([cmd isEqualToString:@"afix"] && s) { SEL fit = DMAerialSel(@"adjustContentScaleToHost"); if ([s respondsToSelector:fit]) ((void (*)(id, SEL))objc_msgSend)(s, fit); [s setNeedsLayout]; [s layoutIfNeeded]; }
        if (s) DMDumpViewTree(s, 0);
    }
    else if ([cmd hasPrefix:@"hitwin_"]) {   // hitwin_<x>_<y>: which window (highest level first) and view a touch at that screen point would reach (debug)
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        CGPoint pt = CGPointMake([q.firstObject doubleValue], [q.lastObject doubleValue]);
        NSArray<UIWindow *> *ws = [[UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES] sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : (a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame); }];
        NSMutableString *o = [NSMutableString stringWithFormat:@"[hitwin] %@:", NSStringFromCGPoint(pt)];
        int shown = 0;
        for (UIWindow *w in ws) {
            if (w.hidden || w.alpha < 0.01 || !w.userInteractionEnabled) continue;
            CGPoint lp = [w convertPoint:pt fromCoordinateSpace:w.screen.coordinateSpace];
            UIView *h = [w hitTest:lp withEvent:nil];
            if (!h) continue;
            [o appendFormat:@" | %@ (%.1f) -> %@", NSStringFromClass([w class]), w.windowLevel, NSStringFromClass([h class])];
            if (++shown >= 3) break;
        }
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"pointhunt_"]) {   // pointhunt_<x>_<y>: small views around that screen point, with their chain of parents
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        CGPoint pt = CGPointMake([q.firstObject doubleValue], [q.lastObject doubleValue]);
        for (UIWindow *w in DMAllWindows()) DMPointHunt(w, w, pt, @"");
        DMLog(@"[point] done");
    }
    else if ([cmd isEqualToString:@"arehost"] || [cmd isEqualToString:@"aensure"]) {   // try to wake every window's app: +[AerialCore rehost:] / -[AerialStage ensureSceneVisible]
        for (UIView *s in DMAerialStages()) {
            NSString *bid = DMStageBundle(s);
            if ([cmd isEqualToString:@"arehost"]) { ((void (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("AerialCore"), DMAerialSel(@"rehost:"), bid); }
            else if ([s respondsToSelector:DMAerialSel(@"ensureSceneVisible")]) ((void (*)(id, SEL))objc_msgSend)(s, DMAerialSel(@"ensureSceneVisible"));
            DMLog([NSString stringWithFormat:@"[debug] %@ %@", cmd, bid]);
        }
    }
    else if ([cmd hasPrefix:@"swipe_"]) {   // swipe_<map>_<x0>_<y0>_<x1>_<y1>_<ms>_<hold ms>: OLD pre-fix drag trigger, kept only as an alias to `drag_`.
        // `map` and `hold` are no longer needed: the old system-wide IOHIDEventSystemClientDispatchEvent path this
        // used required guessing a native-sensor coordinate mapping (and never worked on the M1 at all -- see the
        // long comment above DMSendDigitizerPhase). Use `drag_<x1>_<y1>_<x2>_<y2>_<durationMs>` directly instead.
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        if (q.count >= 6) {
            CGPoint a = CGPointMake([q[1] doubleValue], [q[2] doubleValue]), b = CGPointMake([q[3] doubleValue], [q[4] doubleValue]);
            DMLog([NSString stringWithFormat:@"[touch2] swipe_ is deprecated, forwarding to DMInjectDrag %@ -> %@", NSStringFromCGPoint(a), NSStringFromCGPoint(b)]);
            DMInjectDrag(a, b, [q[5] doubleValue]);
        }
    }
    else if ([cmd hasPrefix:@"classlist_"]) {   // classlist_<keyword>: the names of all classes containing it
        NSString *kw = [[cmd substringFromIndex:10] lowercaseString];
        unsigned n = 0; Class *all = objc_copyClassList(&n);
        NSMutableArray *names = [NSMutableArray array];
        for (unsigned i = 0; i < n; i++) { NSString *cn = NSStringFromClass(all[i]); if ([[cn lowercaseString] containsString:kw]) [names addObject:cn]; }
        free(all);
        [names sortUsingSelector:@selector(compare:)];
        DMLog([NSString stringWithFormat:@"[classes] %@: %@", kw, [names componentsJoinedByString:@" "]]);
    }
    else if ([cmd hasPrefix:@"sbget_"]) {   // sbget_<Class>_<selector>: [[Class sharedInstance] selector] as a number (BOOL / integer / pointer)
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        if (q.count >= 2) {
            id inst = DMCall(objc_getClass([q[0] UTF8String]), @"sharedInstance");
            SEL sel = NSSelectorFromString(q[1]);
            if (inst && [inst respondsToSelector:sel]) DMLog([NSString stringWithFormat:@"[sbget] %@ %@ = %ld", q[0], q[1], ((long (*)(id, SEL))objc_msgSend)(inst, sel)]);
            else DMLog([NSString stringWithFormat:@"[sbget] %@ %@: %@", q[0], q[1], inst ? @"no such method" : @"no shared instance"]);
        }
    }
    else if ([cmd isEqualToString:@"hidewindows"]) {   // hidewindows: hide the window layer the way a stuck App Switcher gesture leaves it (tests the recovery)
        UIWindow *layer = DMWindowLayer(); layer.hidden = YES;
        DMLog(@"[debug] window layer hidden by hand");
    }
#if DEBUG
    else if ([cmd hasPrefix:@"cct_"] && DMCCTDebugTrigger(cmd)) {}   // cct_api / _state / _ax / _btfake_<n> / _adfake_<mode> / _npfake_<n> / _page_<wifi|bt|ad|sound> / _tap_<...> / _level_<display|sound>_<v> / _row_<n>: our Control Center's Mac tiles (CCTiles.h)
    else if ([cmd hasPrefix:@"ccp_"]) DMCCPDebugTrigger(cmd);   // ccp_state / _tree / _check / _api / _open / _close / _expand_<module> / _detail_<tile> / _back / _gap_<s> / _apply: our own Control Center (CCPanel.h)
    else if ([cmd hasPrefix:@"c18m_"]) DMCC18DebugTrigger(cmd);   // c18m_state / _header / _ax / _tree_<depth> / _api / _tint / _fakeair_<1|0> / _relayout / _apply / _open / _close / _expand_<module> / _edit_<1|0>: our own Control Center on 18 (CC18Shape.h; _tint on 15-17 too)
    else if ([cmd hasPrefix:@"ccopen_"]) DMCCProbeOpen([[cmd substringFromIndex:7] boolValue]);   // ccopen_1 / ccopen_0: Control Center through its coordinator (18)
    else if ([cmd hasPrefix:@"ivpath_"]) DMCCProbeIvarPath([cmd substringFromIndex:7]);   // ivpath_<Class>|<ivar>.<ivar>...: walk by exact ivar names (else getters), read-only
    else if ([cmd hasPrefix:@"protomethods_"]) DMCCProbeProtocol([cmd substringFromIndex:13]);   // protomethods_<Protocol>: its methods, read-only
    else if ([cmd isEqualToString:@"ccsizes"]) DMCCProbeSizes();   // ccsizes: Control Center's module instances and their grid size classes (CCProbe.h), read-only
    else if ([cmd isEqualToString:@"ccsettings"]) DMCCProbeSettings();   // ccsettings: Control Center's module settings for a few modules (CCProbe.h), read-only
    else if ([cmd isEqualToString:@"refittop_again"]) gDMRefitTopAgain = YES;   // refittop_again: Stage Manager's re-fit of windows at the 24 pt bar's top runs once more on the next tick (its mark not asked; 1.7.2 item 9 tests)
    else if ([cmd isEqualToString:@"actmonwin"]) DMActivityMonitorOpen();   // actmonwin: open the Activity Monitor window (debug trigger until the menu/CC/Spotlight opens are wired)
    else if ([cmd hasPrefix:@"amrace_"]) {   // amrace_<k>: the 1.7.7 RC crash's sequence on the open Activity Monitor window (-dm_raceTest:, ActivityMonitor.h)
        for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) [(DMActivityMonitorWindow *)w dm_raceTest:[[cmd substringFromIndex:7] integerValue]];
    }
    else if ([cmd hasPrefix:@"actmon"]) DMActMonProbe();   // actmon: one read-only Activity-Monitor-shaped process table + readability counts (ActMonProbe.h)
    else if ([cmd isEqualToString:@"ccoffer"]) {   // ccoffer: what a tap on the tile drawn over Memory Magic's would offer (DMOfferRAMCPU), read-only
        id p = DMCCSettingsProvider();
        NSArray *now = p ? ((id (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"orderedUserEnabledModuleIdentifiers")) : nil, *list = DMRAMCPUInPlaceList(p);
        Method fm = class_getClassMethod(objc_getClass("CCSModuleSettingsProvider"), NSSelectorFromString(@"_configurationFileURL"));
        id file = fm ? ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("CCSModuleSettingsProvider"), method_getName(fm)) : nil;
        DMLog([NSString stringWithFormat:@"[ramcpu-offer] provider %@, file %@; %lu controls, Memory Magic at %ld, RAM & CPU at %ld; skipped %d; BigSurCenter %d; offer: %@",
            p ? NSStringFromClass([p class]) : @"none", [file isKindOfClass:[NSURL class]] ? [file path] : @"?", (unsigned long)now.count,
            [now isKindOfClass:[NSArray class]] && [now containsObject:kMSBDMemoryMagicID] ? (long)[now indexOfObject:kMSBDMemoryMagicID] : -1L,
            [now isKindOfClass:[NSArray class]] && [now containsObject:kMSBDCCModuleID] ? (long)[now indexOfObject:kMSBDCCModuleID] : -1L,
            MSBDCCModuleSkipped(), objc_getClass("SCContentViewController") != nil, DMRAMCPUOfferDeclined() ? @"none (Not Now before: not asked again)" : list ? [NSString stringWithFormat:@"%lu controls, RAM & CPU at %lu", (unsigned long)list.count, (unsigned long)[list indexOfObject:kMSBDCCModuleID]] : @"none"]);
    }
    else if ([cmd isEqualToString:@"ccoffertap"]) DMOfferRAMCPU();
    else if ([cmd isEqualToString:@"ccadd"]) DMCCAutoAddReport();   // ccadd: RAM & CPU added by itself (1.7.7 item 8): its marker, the user's lists and the room now (read-only)
    else if ([cmd isEqualToString:@"ccadd_now"]) { DMCCAutoAddInit(); gCCAutoAddUntold = 0; DMCCAutoAddMeasureNow(@"ccadd_now"); DMCCAutoAddDecide(@"ccadd_now"); }   // ccadd_now: measured now (Control Center open), the look at once (adds where due)
    else if ([cmd isEqualToString:@"ccadd_reset"]) { DMCCAutoAddMark(kMSBDCCAutoAddDone, nil); DMCCAutoAddMark(kMSBDCCAutoAddNoRoom, nil); DMCCAutoAddInit(); DMLog(@"[ccautoadd] test: marker taken away, looked at at the next close"); }   // ccadd_reset: as a new install (tests)
    else if ([cmd isEqualToString:@"ccadd_rects"]) DMCCAutoAddRects();   // ccadd_rects: every control's place in Apple's grid (read-only)
    else if ([cmd isEqualToString:@"ccadd_remove"]) DMCCAutoAddTestList(kMSBDCCModuleID, NO);   // ccadd_remove: RAM & CPU out of the user's list, as Settings' - (tests)
    else if ([cmd hasPrefix:@"ccadd_list_"]) DMCCAutoAddTestList([cmd substringFromIndex:11], YES);   // ccadd_list_<module id>: a control added at the end, as Settings' + (tests: filling Control Center)
    else if ([cmd hasPrefix:@"ccadd_unlist_"]) DMCCAutoAddTestList([cmd substringFromIndex:13], NO);   // ccadd_unlist_<module id>: a control taken out, as Settings' - (tests)
    else if ([cmd isEqualToString:@"ccgallery"]) DMALGalleryDump();   // ccgallery: the open "Add a Control" sheet's app sections (18, read-only)   // ccoffertap: what a tap on the tile drawn over Memory Magic's does (with /tmp/msb-ccoffer-fake: as if Memory Magic were in the list)
#endif
    else if ([cmd isEqualToString:@"cctexts"]) {   // cctexts: every label in the Control Center window (text, hidden, size, its enclosing tile)
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text.length) DMLog([NSString stringWithFormat:@"[cctext] \"%@\" hidden %d size %@ tile %@ (%@)", ((UILabel *)v).text, v.hidden, NSStringFromCGSize(v.bounds.size), NSStringFromClass([DMEnclosingTile(v, YES) class]), NSStringFromClass([v.superview class])]);
                if ([v isKindOfClass:[UILabel class]] && [((UILabel *)v).text containsString:@"RAM"]) {   // (the RAM module's labels: their ancestors, each with its frame)
                    NSMutableArray *chain = [NSMutableArray array];
                    for (UIView *x = v.superview; x && x != w && chain.count < 12; x = x.superview) [chain addObject:[NSString stringWithFormat:@"%@ %@", NSStringFromClass([x class]), NSStringFromCGRect(x.frame)]];
                    DMLog([NSString stringWithFormat:@"[cctext]   up from \"%@\": %@", ((UILabel *)v).text, [chain componentsJoinedByString:@" < "]]);
                }
            }
        }
        DMLog(@"[cctext] done");
    }
    else if ([cmd hasPrefix:@"bgscene_"]) {   // bgscene_<bundle>: send that app's scene to the background the way SpringBoard does (with a transition context); a window must refuse
        NSString *bid = [cmd substringFromIndex:8];
        id scene = DMSceneForBundle(bid);
        Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
        id settings = [scene valueForKey:@"settings"];
        id copy = [settings mutableCopy];
        if (scene && [copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), NO);
            ((void (*)(id, SEL, id, id))objc_msgSend)(scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), copy, ctxClass ? [[ctxClass alloc] init] : nil);
        }
        id after = [scene valueForKey:@"settings"];
        DMLog([NSString stringWithFormat:@"[debug] bgscene %@: scene %@, foreground now %d", bid, scene ? @"found" : @"NOT found", after ? DMSettingsForeground(after) : -1]);
    }
    else if ([cmd hasPrefix:@"hwkb_"]) {   // hwkb_<0|1>: pretend the hardware keyboard is gone / back, here and in every windowed app (their MacAppBridge, debug build)
        BOOL back = [cmd hasPrefix:@"hwkb_1"];
        gPretendNoHardwareKeyboard = !back;
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st); if (!b.length) continue;
            uint32_t hash = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
            char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.%s.%08x", back ? "hwon" : "hwoff", hash);
            notify_post(name);
        }
        DMLog([NSString stringWithFormat:@"[debug] hardware keyboard pretended %@", back ? @"back" : @"gone"]);
    }
    else if ([cmd hasPrefix:@"hwlist_"]) {   // hwlist_<bundle>: the app lists its keyboard methods with "hardware" in their name into its own tmp folder
        NSString *b = [cmd substringFromIndex:7];
        uint32_t hash = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.list.%08x", hash);
        notify_post(name);
    }
    else if ([cmd isEqualToString:@"kbstate"]) { gKbLogAgain = YES; }   // kbstate: log the keyboard state now, even if nothing changed
#if DEBUG
    else if ([cmd isEqualToString:@"kbremote"]) {   // kbremote: UIKit's record of the keyboard on the screen, whichever process shows it (_UIRemoteKeyboards' current state; read-only, debug)
        id shared = DMCall(objc_getClass("_UIRemoteKeyboards"), @"sharedRemoteKeyboards");
        id st = shared ? DMCall(shared, @"currentState") : nil;
        DMLog([NSString stringWithFormat:@"[kbremote] measured %.0f pt; state %@", DMRemoteKeyboardHeight(), [[[st description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] substringToIndex:MIN((NSUInteger)900, [[st description] length])]]);
    }
    else if ([cmd isEqualToString:@"kbnotes"]) { DMKeyboardDockWatchFlag(); DMLog(@"[kbdock] keyboard notifications watched (debug)"); }   // kbnotes: log SpringBoard's keyboard notifications from now on (debug)
    else if ([cmd isEqualToString:@"kbmedusa"]) {   // kbmedusa: SpringBoard's hosted keyboard window -- its scene, the scene's frame and client settings (read-only, debug)
        for (UIWindow *w in DMAllWindows()) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBMedusaHostedKeyboardWindow"]) continue;
            NSMutableArray *st = [NSMutableArray arrayWithObject:w];
            while (st.count) {
                UIView *v = st.lastObject; [st removeLastObject]; [st addObjectsFromArray:v.subviews];
                if (![NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) continue;
                id scene = nil; @try { scene = [v valueForKey:@"scene"]; } @catch (id e) {}
                id cs = nil, se = nil; @try { cs = [scene valueForKey:@"clientSettings"]; se = [scene valueForKey:@"settings"]; } @catch (id e) {}
                NSString *d = [[[cs description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] substringToIndex:MIN((NSUInteger)1800, [[cs description] length])];
                DMLog([NSString stringWithFormat:@"[kbmedusa] window level %.0f hidden %d transform %@: scene %@ frame %@ client settings %@", w.windowLevel, w.hidden, NSStringFromCGAffineTransform(w.transform), [scene valueForKey:@"identifier"], [se respondsToSelector:NSSelectorFromString(@"frame")] ? NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(se, NSSelectorFromString(@"frame"))) : @"?", d]);
            }
        }
    }
#endif
    else if ([cmd hasPrefix:@"keys_"]) DMKeysSpec([cmd substringFromIndex:5]);   // keys_<spec>: press keys like a hardware keyboard (see DMKeysSpec)
    else if ([cmd hasPrefix:@"btkb_"]) {   // btkb_list / btkb_off / btkb_on: list paired Bluetooth devices, or disconnect / connect the paired keyboard(s) only (Keyboard Phase tests)
        dlopen("/System/Library/PrivateFrameworks/BluetoothManager.framework/BluetoothManager", RTLD_LAZY);
        id bm = DMCall(objc_getClass("BluetoothManager"), @"sharedInstance");
        NSMutableArray *paired = [NSMutableArray array];
        for (NSString *sel in @[@"connectedDevices", @"pairedDevices"]) {   // (a device paired after SpringBoard started shows up in connectedDevices first)
            NSArray *l = [bm respondsToSelector:NSSelectorFromString(sel)] ? DMCall(bm, sel) : nil;
            for (id d in l) if (![paired containsObject:d]) [paired addObject:d];
        }
        NSString *what = [cmd substringFromIndex:5];
        if ([what hasPrefix:@"power"]) {   // btkb_power0 / btkb_power1: Bluetooth itself off / on (the only way to drop a Bluetooth LE keyboard from here)
            BOOL on = [what hasSuffix:@"1"];
            if ([bm respondsToSelector:NSSelectorFromString(@"setPowered:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(bm, NSSelectorFromString(@"setPowered:"), on);
            if ([bm respondsToSelector:NSSelectorFromString(@"setEnabled:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(bm, NSSelectorFromString(@"setEnabled:"), on);
            DMLog([NSString stringWithFormat:@"[btkb] Bluetooth switched %@", on ? @"on" : @"off"]);
            return;
        }
        for (id d in paired) {
            NSString *name = [d respondsToSelector:NSSelectorFromString(@"name")] ? DMCall(d, @"name") : @"?";
            unsigned major = [d respondsToSelector:NSSelectorFromString(@"majorClass")] ? ((unsigned (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"majorClass")) : 0;
            unsigned minor = [d respondsToSelector:NSSelectorFromString(@"minorClass")] ? ((unsigned (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"minorClass")) : 0;
            BOOL conn = [d respondsToSelector:NSSelectorFromString(@"connected")] ? ((BOOL (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"connected")) : NO;
            BOOL keyboard = (major == 0x500 && (minor & 0x40)) || [name.lowercaseString containsString:@"keyboard"];
            DMLog([NSString stringWithFormat:@"[btkb] %@ major 0x%x minor 0x%x connected %d keyboard %d", name, major, minor, conn, keyboard]);
            if (!keyboard) continue;
            if ([what isEqualToString:@"off"] && conn && [d respondsToSelector:NSSelectorFromString(@"disconnect")]) { ((void (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"disconnect")); DMLog([NSString stringWithFormat:@"[btkb] disconnecting %@", name]); }
            if ([what isEqualToString:@"on"] && !conn && [d respondsToSelector:NSSelectorFromString(@"connect")]) { ((void (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"connect")); DMLog([NSString stringWithFormat:@"[btkb] connecting %@", name]); }
        }
        if (!paired.count) DMLog(@"[btkb] BluetoothManager not available (or no devices)");
    }
    else if ([cmd hasPrefix:@"focusapp_"]) {   // focusapp_<bundle>: ask that app (its MacAppBridge, debug build) to focus a text field, so its keyboard comes up without a touch
        NSString *b = [cmd substringFromIndex:9];
        uint32_t hash = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.focus.%08x", hash);
        notify_post(name);
        DMLog([NSString stringWithFormat:@"[debug] focus asked of %@", b]);
    }
    else if ([cmd isEqualToString:@"swaphalfprompt"]) DMSwapHalfWithQuarter();   // the chooser overlay
    else if ([cmd hasPrefix:@"swapwin_"]) DMSwapWindows([[cmd substringFromIndex:8] isEqualToString:@"h"]);   // swapwin_h / swapwin_v: Swap Left and Right / Top and Bottom
    else if ([cmd hasPrefix:@"swaphalf_"] && DMSMEngine()) {   // (Stage Manager engine)
        NSString *hb = nil, *hs = nil; NSArray *qb = nil, *qs = nil; NSInteger i = [[cmd substringFromIndex:9] integerValue];
        if (DMSMHalfQuarterPlan(&hb, &hs, &qb, &qs) && i >= 0 && i < 2) DMSMApplyLayouts(@{hb: qs[i], qb[i]: hs}); else DMLog(@"[window] no half + two quarters to swap");
    }
    else if ([cmd hasPrefix:@"swaphalf_"]) {   // swaphalf_<0|1>: swap the half with that quarter at once
        UIView *half = nil; NSString *halfSlot = nil; NSArray<UIView *> *quarters = nil; NSArray<NSString *> *slots = nil;
        NSInteger i = [[cmd substringFromIndex:9] integerValue];
        if (DMHalfQuarterPlan(&half, &halfSlot, &quarters, &slots) && i >= 0 && i < 2) DMApplyHalfQuarterSwap(half, halfSlot, quarters[i], slots[i]); else DMLog(@"[window] no half + two quarters to swap");
    }
    else if ([cmd hasPrefix:@"simtouch_"]) {   // simtouch_<bundle>: simulate that app posting "touched" to SpringBoard (the debug MacAppBridge trigger only goes the other way)
        DMRaiseStageForBundle([cmd substringFromIndex:9]);
    }
    else if ([cmd hasPrefix:@"bridge_"]) {   // bridge_<action>_<bundle>: post "com.besiktasliseba.appbridge.<action>.<hash>" (debug bridge actions: traits, tap, focus, ...)
        NSRange us = [cmd rangeOfString:@"_" options:0 range:NSMakeRange(7, cmd.length - 7)];
        if (us.location != NSNotFound) {
            NSString *action = [cmd substringWithRange:NSMakeRange(7, us.location - 7)], *b = [cmd substringFromIndex:us.location + 1];
            uint32_t hash = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
            char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.%s.%08x", action.UTF8String, hash);
            notify_post(name);
            DMLog([NSString stringWithFormat:@"[debug] bridge %@ asked of %@", action, b]);
        }
    }
    else if ([cmd hasPrefix:@"ctxmenutest2_"]) {   // ctxmenutest2_<bundle>: like ctxmenutest_ but calls the OTHER context-menu delegate method,
        // -contextMenuInteraction:configurationForMenuAtLocation: (the one that BUILDS the base UIContextMenuConfiguration, vs. overrideSuggestedActionsForConfiguration:
        // which only edits an already-built one) -- read-only, same real-hook-chain-without-a-touch technique as ctxmenutest_, investigating which of the
        // two methods Zetsu's own Home Screen icon hook actually lives on.
        NSString *bundleID = [cmd substringFromIndex:13];
        Class iconViewClass = objc_getClass("SBIconView");
        Class dockWindowClass = objc_getClass("SBFloatingDockWindow");
        SEL iconSel = NSSelectorFromString(@"icon");
        NSMutableArray<UIView *> *matches = [NSMutableArray array];
        NSMutableArray<NSString *> *matchWindows = [NSMutableArray array];
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                [stack addObjectsFromArray:v.subviews];
                if (!iconViewClass || ![v isKindOfClass:iconViewClass] || ![v respondsToSelector:iconSel]) continue;
                id icon = ((id (*)(id, SEL))objc_msgSend)(v, iconSel);
                for (NSString *idKey in @[@"bundleIdentifier", @"applicationBundleID", @"leafIdentifier"]) {
                    if (![icon respondsToSelector:NSSelectorFromString(idKey)]) continue;
                    NSString *val = [icon valueForKey:idKey];
                    if ([val isEqualToString:bundleID]) { [matches addObject:v]; [matchWindows addObject:NSStringFromClass([w class])]; break; }
                }
            }
        }
        if (!matches.count) { DMLog([NSString stringWithFormat:@"[ctxmenutest2] %@: no live SBIconView found anywhere", bundleID]); }
        else {
            DMLog([NSString stringWithFormat:@"[ctxmenutest2] %@: found %lu icon view(s) in windows: %@", bundleID, (unsigned long)matches.count, [matchWindows componentsJoinedByString:@", "]]);
            SEL sel = NSSelectorFromString(@"contextMenuInteraction:configurationForMenuAtLocation:");
            for (NSUInteger i = 0; i < matches.count; i++) {
                UIView *found = matches[i];
                BOOL isDock = dockWindowClass && [found.window isKindOfClass:dockWindowClass];
                if (![found respondsToSelector:sel]) { DMLog([NSString stringWithFormat:@"[ctxmenutest2]   [%@]%@ does not respond to the selector", matchWindows[i], isDock ? @" (DOCK)" : @""]); continue; }
                id result = ((id (*)(id, SEL, id, CGPoint))objc_msgSend)(found, sel, nil, CGPointZero);
                DMLog([NSString stringWithFormat:@"[ctxmenutest2]   [%@]%@ result %@ class=%@", matchWindows[i], isDock ? @" (DOCK)" : @"", result, result ? NSStringFromClass([result class]) : @"nil"]);
                if ([result respondsToSelector:@selector(identifier)]) DMLog([NSString stringWithFormat:@"[ctxmenutest2]     identifier=%@", [result valueForKey:@"identifier"]]);
                // The identifier/description alone never shows the actual menu: that only exists inside the configuration's own `actionProvider`
                // block (public UIContextMenuConfiguration API since iOS 13), which builds the real UIMenu lazily. Calling it ourselves with an
                // empty suggested-elements array is the same as what UIKit itself would do right before presenting -- read-only, no alloc/init of
                // anything private: `actionProvider` is a public property, invoking a block we were already handed, and any UIMenu/UIAction the
                // block builds are ordinary public UIKit factory objects.
                if ([result respondsToSelector:NSSelectorFromString(@"actionProvider")]) {
                    UIContextMenuActionProvider provider = [result valueForKey:@"actionProvider"];
                    if (provider) {
                        UIMenu *menu = provider(@[]);
                        void (^dump)(UIMenu *, int) = nil;
                        __block void (^dumpRef)(UIMenu *, int) = nil;
                        dump = ^(UIMenu *m, int depth) {
                            DMLog([NSString stringWithFormat:@"[ctxmenutest2]     %*sUIMenu title=\"%@\" identifier=%@ options=%lu", depth * 2, "", m.title, m.identifier, (unsigned long)m.options]);
                            for (id el in m.children) {
                                if ([el isKindOfClass:[UIMenu class]]) { dumpRef(el, depth + 1); continue; }
                                NSString *title = [el respondsToSelector:@selector(title)] ? [el valueForKey:@"title"] : @"?";
                                NSString *subtitle = [el respondsToSelector:NSSelectorFromString(@"subtitle")] ? [el valueForKey:@"subtitle"] : nil;
                                NSInteger attrs = [el respondsToSelector:@selector(attributes)] ? [[el valueForKey:@"attributes"] integerValue] : -1;
                                DMLog([NSString stringWithFormat:@"[ctxmenutest2]       %*s- %@ title=\"%@\" subtitle=%@ attributes=%ld", depth * 2, "", NSStringFromClass([el class]), title, subtitle, (long)attrs]);
                            }
                        };
                        dumpRef = dump;
                        if (menu) dump(menu, 0); else DMLog(@"[ctxmenutest2]     actionProvider returned nil for an empty suggested-elements array");
                    } else DMLog(@"[ctxmenutest2]     actionProvider is nil");
                }
            }
        }
    }
    else if ([cmd isEqualToString:@"zflexscale"]) {   // DIAG: scale the front Zetsu window's content the way Zetsu does (the watcher puts it back): checks zflexwatch_
        for (UIWindow *w in DMZetsuAllWindows()) {
            if (w.hidden || DMStageMinimized(w)) continue;
            UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
            UIView *c = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
            if (!c) continue;
            CGSize hs = host.bounds.size;
            c.bounds = CGRectMake(0, 0, 768, 1024); c.transform = CGAffineTransformMakeScale(hs.width / 768.0, hs.height / 1024.0);
            DMLog([NSString stringWithFormat:@"[zflexscale] %@ content scaled", DMZetsuWindowBundle(w)]);
        }
    }
    else if ([cmd hasPrefix:@"zflexwatch_"]) {   // zflexwatch_<seconds>: every display frame, what is really on screen (presentation layers) in each Zetsu window's app area: counts frames where the content is scaled or not the host's size
        double secs = [[cmd substringFromIndex:11] doubleValue]; if (secs <= 0 || secs > 30) secs = 5;
        CFTimeInterval end = CACurrentMediaTime() + secs;
        __block int frames = 0, bad = 0; __block NSMutableString *firstBad = [NSMutableString string];
        DMBlockLink *bl = [DMBlockLink new];
        bl.block = ^BOOL{
            frames++;
            for (UIWindow *w in DMZetsuAllWindows()) {
                if (w.hidden || DMStageMinimized(w)) continue;
                UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
                if (![host isKindOfClass:[UIView class]]) continue;
                CALayer *hp = host.layer.presentationLayer ?: host.layer;
                for (UIView *c in host.subviews) {
                    // (an EMPTY picture view draws nothing: while the keyboard is up Zetsu adds a second one, scaled like its full-screen picture,
                    // for the keyboard -- whose host we move out into ZetsuKeyboard -- so it stays empty; counting it made every frame "bad", M1 26 Sep)
                    if (!c.subviews.count && !c.layer.sublayers.count) continue;
                    CALayer *cp = c.layer.presentationLayer ?: c.layer;
                    CGAffineTransform t = CATransform3DGetAffineTransform(cp.transform);
                    CGRect onScreen = CGRectApplyAffineTransform(CGRectMake(-cp.bounds.size.width * cp.anchorPoint.x, -cp.bounds.size.height * cp.anchorPoint.y, cp.bounds.size.width, cp.bounds.size.height), t);
                    onScreen.origin.x += cp.position.x; onScreen.origin.y += cp.position.y;
                    if (frames == 1 && firstBad.length < 400) [firstBad appendFormat:@" (first frame: %lu views, %@ %@ presentation %d)", (unsigned long)host.subviews.count, NSStringFromClass([c class]), NSStringFromCGRect(onScreen), c.layer.presentationLayer != nil];
                    // (Zetsu's scaled picture fills the window too -- bounds 768 x 1024 scaled down -- but the app inside it is laid out at the window's size,
                    // so it shows at a fraction of the window: the content's own bounds must be the window's size and unscaled)
                    Class lhc = objc_getClass("_UIContextLayerHostView");
                    if (lhc) for (UIView *lh in c.subviews) {
                        NSMutableArray *q = [NSMutableArray arrayWithObject:lh];
                        while (q.count) { UIView *x = q.lastObject; [q removeLastObject]; [q addObjectsFromArray:x.subviews];
                            if (![x isKindOfClass:lhc]) continue;
                            CALayer *xp = x.layer.presentationLayer ?: x.layer;
                            if (fabs(xp.bounds.size.width - hp.bounds.size.width) > 1.0 || fabs(xp.bounds.size.height - hp.bounds.size.height) > 1.0) {
                                bad++; if (firstBad.length < 600) [firstBad appendFormat:@" [frame %d layer host %@]", frames, NSStringFromCGSize(xp.bounds.size)];
                            }
                        }
                    }
                    if (!CGAffineTransformIsIdentity(t) || fabs(cp.bounds.size.width - hp.bounds.size.width) > 1.0 || fabs(cp.bounds.size.height - hp.bounds.size.height) > 1.0 || fabs(onScreen.origin.x) > 1.0 || fabs(onScreen.origin.y) > 1.0) {
                        bad++;
                        if (firstBad.length < 400) [firstBad appendFormat:@" [frame %d %@: %@ in %@]", frames, DMZetsuWindowBundle(w), NSStringFromCGRect(onScreen), NSStringFromCGSize(hp.bounds.size)];
                    }
                }
            }
            if (CACurrentMediaTime() < end) return YES;
            DMLog([NSString stringWithFormat:@"[zflexwatch] %d display frames, %d with a Zetsu app area not filling its window%@", frames, bad, firstBad]);
            return NO;
        };
        [bl start];
        DMLog([NSString stringWithFormat:@"[zflexwatch] watching %.0f s", secs]);
    }
    else if ([cmd hasPrefix:@"zetsuframe_"]) {   // zetsuframe_<w>_<h>: sets the live ZetsuWindow's frame to that size (origin kept), to test whether
        // Zetsu recomputes its own content scale transform to fit the new size (investigating the "looks weird/low-res" report -- its content is
        // rendered full native size then non-uniformly scaled to fit the window, confirmed via wintree_ZetsuWindow; testing whether a window sized
        // to the content's own native aspect ratio makes that scale uniform instead of stretching). Plain public frame property, no alloc/init.
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        Class c = objc_getClass("ZetsuWindow");
        UIWindow *found = nil;
        if (c && q.count >= 2) for (UIWindow *w in DMAllWindows()) if ([w isKindOfClass:c] && !w.hidden) found = w;
        if (!found) { DMLog(@"[zetsuframe] no live visible ZetsuWindow found"); }
        else {
            CGRect f = found.frame;
            CGFloat newW = [q[0] doubleValue], newH = [q[1] doubleValue];
            found.frame = CGRectMake(f.origin.x, f.origin.y, newW, newH);
            DMLog([NSString stringWithFormat:@"[zetsuframe] resized %@ -> %@", NSStringFromCGRect(f), NSStringFromCGRect(found.frame)]);
        }
    }
    else if ([cmd hasPrefix:@"zetsuresize_"]) {   // REMOVED: it drove ZetsuAppController -ZetsuResizeAction: with a scripted DMFakePan, and that
        // CRASHED SpringBoard (2026-09-23, SIGABRT inside Zetsu's own CardShrink(ZetsuWindow*, bool): +[NSArray arrayWithObjects:count:] with a nil
        // object -- Zetsu reads something from the gesture/touch that a fake pan does not have). Never call Zetsu's resize handler from outside;
        // DMZetsuSetFrame resizes a Zetsu window from outside instead (window frame + content scale).
        DMLog(@"[zetsuresize] removed: it crashed SpringBoard inside Zetsu (see the source)");
    }
    else if ([cmd hasPrefix:@"zetsulaunch_"]) {   // zetsulaunch_<bundle>: open that app in a Zetsu window via Zetsu's own shortcut type
        DMZetsuLaunch([cmd substringFromIndex:12]);
    }
    else if ([cmd hasPrefix:@"zwins_"]) {   // zwins_<bundle>: each Zetsu window of that app -- hidden, closing mark, its controller and whether the controller's view is in it (read-only)
        NSString *b = [cmd substringFromIndex:6];
        for (UIWindow *w in DMZetsuAllWindows()) {
            if (![DMZetsuWindowBundle(w) isEqualToString:b]) continue;
            id ctl = DMZetsuController(w); UIView *v = [ctl isKindOfClass:[UIViewController class]] ? ((UIViewController *)ctl).viewIfLoaded : nil;
            DMLog([NSString stringWithFormat:@"[zwins] %@ %p hidden %d closing %d rootVC %@ controller %p view in it %d frame %@", b, w, w.hidden, [objc_getAssociatedObject(w, kStageClosingKey) boolValue],
                   NSStringFromClass([w.rootViewController class]), ctl, v.window == w, NSStringFromCGRect(w.frame)]);
        }
        DMZetsuClosedWindow *c = gZetsuClosed[b];   // (its window closed last: is that controller still alive -- 1.7.4 item 16)
        if (c) DMLog([NSString stringWithFormat:@"[zwins] %@ closed %.0f ms ago, its controller %@%@", b, (CACurrentMediaTime() - c.at) * 1000.0, c.controller ? @"alive" : @"gone", c.asking ? @", a request waits" : @""]);
    }
    else if ([cmd hasPrefix:@"zcloseall_"]) {   // zcloseall_<bundle>: Zetsu's own close (DMZetsuClose) on every Zetsu window of that app, hidden ones too (test clean-up)
        NSString *b = [cmd substringFromIndex:10];
        for (UIWindow *w in [DMZetsuAllWindows() copy]) if ([DMZetsuWindowBundle(w) isEqualToString:b]) DMZetsuClose(w);
    }
    else if ([cmd hasPrefix:@"zlight_"]) {   // zlight_<0|1|2>: the front Zetsu window's own red / yellow / green (what its title-bar buttons call)
        UIView *top = DMTopStage();
        if (!DMIsZetsuWindow(top)) DMLog(@"[zlight] no Zetsu window in front");
        else DMStageLightAction(top, [[cmd substringFromIndex:7] integerValue]);
    }
    else if ([cmd isEqualToString:@"zorient"]) {   // zorient: the screen's, the device's and each ZetsuWindow's orientation (+ the status bar over a game)
        id app = [UIApplication sharedApplication];
        NSMutableString *out = [NSMutableString stringWithFormat:@"[zorient] screen %ld (real %ld), device %ld, bar over %@;",
            ((long (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"activeInterfaceOrientation")), DMRealInterfaceOrientation(),
            (long)[UIDevice currentDevice].orientation, gBarOverHidingApp ?: @"-"];
        for (UIWindow *w in DMZetsuAllWindows()) [out appendFormat:@" %@ %ld hidden %d frame %@ transform %@ minimized %d;", DMZetsuWindowBundle(w),
            [w respondsToSelector:NSSelectorFromString(@"_windowInterfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(w, NSSelectorFromString(@"_windowInterfaceOrientation")) : -1L,
            w.hidden, NSStringFromCGRect(w.frame), NSStringFromCGAffineTransform(w.transform), DMStageMinimized(w)];   // (the transform: Zetsu's title-bar watcher acts only on identity, code review 1.8.2.2, 7)
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"zetsuinfo"]) {   // zetsuinfo: every ZetsuWindow (shown or not), back to front, with its state
        NSMutableString *out = [NSMutableString stringWithFormat:@"[zetsuinfo] installed %d, engine %d, order %@, top stage %@, windows own bar %d, windows:", DMZetsuInstalled(), (int)DMActiveEngine(),
            [gZetsuOrder componentsJoinedByString:@" < "], DMStageBundle(DMTopStage()), DMWindowsOwnStatusBar()];
        for (UIWindow *w in DMZetsuAllWindows()) {
            [out appendFormat:@"\n  %@", DMZetsuDescribe(w)];
            NSMutableArray *views = [NSMutableArray arrayWithObject:w];
            while (views.count) {
                UIView *v = views.lastObject; [views removeLastObject];
                [views addObjectsFromArray:v.subviews];
                for (UIGestureRecognizer *g in v.gestureRecognizers) [out appendFormat:@"\n    gesture on %@: %@", NSStringFromClass([v class]), g.description];
            }
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"dlsym_"]) {   // dlsym_<symbol>: where an exported function or variable is (address, image, offset) -- read-only
        NSString *name = [cmd substringFromIndex:6];
        void *p = dlsym(RTLD_DEFAULT, name.UTF8String);
        void *q = p ? ptrauth_strip(p, ptrauth_key_function_pointer) : NULL;
        Dl_info info; memset(&info, 0, sizeof info); if (q) dladdr(q, &info);
        DMLog([NSString stringWithFormat:@"[dlsym] %@: %p image %s offset 0x%lx", name, q, info.dli_fname ?: "?", q && info.dli_fbase ? (unsigned long)((uintptr_t)q - (uintptr_t)info.dli_fbase) : 0UL]);
    }
    else if ([cmd hasPrefix:@"methodenc_"]) {   // methodenc_<Class>|<selector>: a method's type encoding and code address (instance, else class method) -- read-only
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"|"];
        Class c = q.count == 2 ? objc_getClass([q[0] UTF8String]) : Nil;
        SEL sel = q.count == 2 ? NSSelectorFromString(q[1]) : NULL;
        Method m = c && sel ? class_getInstanceMethod(c, sel) : NULL;
        BOOL meta = NO;
        if (!m && c && sel) { m = class_getClassMethod(c, sel); meta = m != NULL; }
        void *imp = m ? ptrauth_strip((void *)method_getImplementation(m), ptrauth_key_function_pointer) : NULL;
        Dl_info info; memset(&info, 0, sizeof info); if (imp) dladdr(imp, &info);
        DMLog([NSString stringWithFormat:@"[methodenc] %@%@: %s imp %p image %s offset 0x%lx", meta ? @"+" : @"-", [cmd substringFromIndex:10], m ? method_getTypeEncoding(m) : "(none)", imp, info.dli_fname ?: "?", imp && info.dli_fbase ? (unsigned long)((uintptr_t)imp - (uintptr_t)info.dli_fbase) : 0UL]);
    }
    else if ([cmd isEqualToString:@"snaphook"]) DMSnapLogHook();   // snaphook: log every CARenderServerSnapshot (its options, thread, time) while /tmp/msw-snaplog exists (F5)
    else if ([cmd isEqualToString:@"medusacensus"]) {   // medusacensus (264c, review 268 F1): every app's -isMedusaCapable as SpringBoard now answers it (all hooks,
        // ours and TrollPad's, in the chain; our hook's own [medusa] line says what it got and gave) beside its Info.plist's conditions -- read-only
        id ctl = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
        id all = [ctl respondsToSelector:NSSelectorFromString(@"allApplications")] ? DMCall(ctl, @"allApplications") : nil;
        SEL cap = NSSelectorFromString(@"isMedusaCapable");
        NSDictionary *bits = @{ @"UIInterfaceOrientationPortrait": @(1 << 1), @"UIInterfaceOrientationPortraitUpsideDown": @(1 << 2),
                                @"UIInterfaceOrientationLandscapeRight": @(1 << 3), @"UIInterfaceOrientationLandscapeLeft": @(1 << 4) };
        int n = 0, yes = 0;
        for (id app in ([all isKindOfClass:[NSArray class]] ? all : @[])) {
            NSString *b = [app respondsToSelector:@selector(bundleIdentifier)] ? [app bundleIdentifier] : nil;
            if (![b isKindOfClass:[NSString class]] || ![app respondsToSelector:cap]) continue;
            BOOL a = ((BOOL (*)(id, SEL))objc_msgSend)(app, cap);
            Class pc = NSClassFromString(@"LSApplicationProxy"); SEL mk = NSSelectorFromString(@"applicationProxyForIdentifier:");
            id proxy = (pc && [(id)pc respondsToSelector:mk]) ? ((id (*)(id, SEL, id))objc_msgSend)((id)pc, mk, b) : nil;
            NSURL *url = nil; @try { url = [proxy valueForKey:@"bundleURL"]; } @catch (id e) {}
            NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
            id o = info[@"UISupportedInterfaceOrientations~ipad"] ?: info[@"UISupportedInterfaceOrientations"];
            int mask = 0; if ([o isKindOfClass:[NSArray class]]) for (id x in (NSArray *)o) if ([x isKindOfClass:[NSString class]]) mask |= [bits[x] intValue];
            id rf = info[@"UIRequiresFullScreen~ipad"] ?: info[@"UIRequiresFullScreen"];
            id fam = info[@"UIDeviceFamily"];
            BOOL launch = info[@"UILaunchStoryboardName~ipad"] || info[@"UILaunchStoryboardName"] || info[@"UILaunchStoryboards~ipad"] || info[@"UILaunchStoryboards"] || info[@"UILaunchScreen~ipad"] || info[@"UILaunchScreen"];
            DMLog([NSString stringWithFormat:@"[medusacensus] %@ answer %d | plist %d UIRequiresFullScreen %d orientations 0x%x family %@ launch screen %d hidden %d", b, a, info != nil,
                   [rf respondsToSelector:@selector(boolValue)] && [rf boolValue], mask, [fam isKindOfClass:[NSArray class]] ? [(NSArray *)fam componentsJoinedByString:@","] : ([fam description] ?: @"-"), launch,
                   [info[@"SBAppTags"] isKindOfClass:[NSArray class]] && [(NSArray *)info[@"SBAppTags"] containsObject:@"hidden"]]);
            n++; yes += a;
        }
        DMLog([NSString stringWithFormat:@"[medusacensus] %d apps, %d resizable", n, yes]);
    }
    else if ([cmd hasPrefix:@"impof_"]) {   // impof_<Class>_<selector>: where that method's code is (image + offset), for reading it in a disassembly -- read-only
        NSString *rest = [cmd substringFromIndex:6];
        NSRange r = [rest rangeOfString:@"_"];
        Class c = r.location != NSNotFound ? objc_getClass([[rest substringToIndex:r.location] UTF8String]) : Nil;
        SEL sel = r.location != NSNotFound ? NSSelectorFromString([rest substringFromIndex:r.location + 1]) : NULL;
        Method m = c && sel ? class_getInstanceMethod(c, sel) : NULL;
        if (!m && c && sel) m = class_getClassMethod(c, sel);
        IMP imp = m ? method_getImplementation(m) : NULL;
        if (imp) imp = (IMP)ptrauth_strip((void *)imp, ptrauth_key_function_pointer);   // (the address itself, without its pointer signature)
        Dl_info info; memset(&info, 0, sizeof info);
        if (imp) dladdr((const void *)imp, &info);
        DMLog([NSString stringWithFormat:@"[impof] %@: imp %p image %s offset 0x%lx", rest, imp, info.dli_fname ?: "?", imp && info.dli_fbase ? (unsigned long)((uintptr_t)imp - (uintptr_t)info.dli_fbase) : 0UL]);
    }
    else if ([cmd hasPrefix:@"ivaroffs_"]) {   // ivaroffs_<Class>: every instance variable of the class and its superclasses with its offset (read-only; for reading a disassembly)
        NSMutableString *o = [NSMutableString stringWithFormat:@"[ivaroffs] %@:", [cmd substringFromIndex:9]];
        for (Class c = objc_getClass([[cmd substringFromIndex:9] UTF8String]); c; c = class_getSuperclass(c)) {
            unsigned ni = 0; Ivar *iv = class_copyIvarList(c, &ni);
            for (unsigned i = 0; i < ni; i++) [o appendFormat:@" %ld=%s.%s", (long)ivar_getOffset(iv[i]), class_getName(c), ivar_getName(iv[i])];
            free(iv);
            if (c == [NSObject class]) break;
        }
        DMLog(o);
    }
    else if ([cmd hasPrefix:@"iconinfo_"]) {   // iconinfo_<bundle>: every icon view of that app: where it is, its label accessory (iOS's beta/updated dot) and its small subviews (read-only)
        NSString *bundleID = [cmd substringFromIndex:9];
        Class iconViewClass = objc_getClass("SBIconView");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                if (![v isKindOfClass:iconViewClass]) { [stack addObjectsFromArray:v.subviews]; continue; }
                id icon = [v respondsToSelector:NSSelectorFromString(@"icon")] ? DMCall(v, @"icon") : nil;
                NSString *bid = nil; @try { bid = [icon valueForKey:@"applicationBundleID"]; } @catch (id e) {}
                if (![bid isEqual:bundleID]) continue;
                long long cur = -1, shown = -1; BOOL allows = NO, hiddenAcc = NO;
                if ([v respondsToSelector:NSSelectorFromString(@"currentLabelAccessoryType")]) cur = ((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"currentLabelAccessoryType"));
                if ([v respondsToSelector:NSSelectorFromString(@"displayedLabelAccessoryType")]) shown = ((long long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"displayedLabelAccessoryType"));
                if ([v respondsToSelector:NSSelectorFromString(@"allowsLabelAccessoryView")]) allows = ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"allowsLabelAccessoryView"));
                if ([v respondsToSelector:NSSelectorFromString(@"isLabelAccessoryHidden")]) hiddenAcc = ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"isLabelAccessoryHidden"));
                NSMutableString *subs = [NSMutableString string];
                NSMutableArray *st2 = [NSMutableArray arrayWithArray:v.subviews];
                while (st2.count) {
                    UIView *u = st2.firstObject; [st2 removeObjectAtIndex:0];
                    [st2 addObjectsFromArray:u.subviews];
                    if (u.bounds.size.width > 30.0 && u.bounds.size.height > 30.0) continue;   // (small views only: dots, badges)
                    CGRect r = [u convertRect:u.bounds toView:v];
                    [subs appendFormat:@" | %@ %@ hidden %d alpha %.2f bg %@", NSStringFromClass([u class]), NSStringFromCGRect(r), u.hidden, u.alpha, u.backgroundColor];
                }
                id loc = nil; @try { loc = [v valueForKey:@"location"]; } @catch (id e) {}
                BOOL should = [v respondsToSelector:NSSelectorFromString(@"shouldShowLabelAccessoryView")] && ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"shouldShowLabelAccessoryView"));
                Method sm = class_getInstanceMethod([v class], NSSelectorFromString(@"shouldShowLabelAccessoryView")); Dl_info di = {0};
                if (sm) dladdr(ptrauth_strip((void *)method_getImplementation(sm), ptrauth_key_function_pointer), &di);
                DMLog([NSString stringWithFormat:@"[iconinfo] location %@, shouldShow %d (implemented in %s)", loc, should, di.dli_fname ?: "?"]);
                DMLog([NSString stringWithFormat:@"[iconinfo] %@ in %@ at %@ (window %@): label accessory current %lld displayed %lld allows %d hidden %d; small subviews:%@", bid, NSStringFromClass([v.superview class]), NSStringFromCGRect([v convertRect:v.bounds toView:nil]), NSStringFromClass([w class]), cur, shown, allows, hiddenAcc, subs]);
            }
        }
        DMLog(@"[iconinfo] done");
    }
    else if ([cmd hasPrefix:@"iconmenu_"] || [cmd hasPrefix:@"iconaction_"]) {   // iconmenu_<bundle>: titles in that app icon's long-press menu; iconaction_<bundle>_<Title-With-Dashes>: run that item's own handler (what a finger tap runs)
        BOOL run = [cmd hasPrefix:@"iconaction_"];
        NSString *rest = [cmd substringFromIndex:run ? 11 : 9];
        NSString *bundleID = rest, *title = nil;
        if (run) { NSRange us = [rest rangeOfString:@"_"]; if (us.location == NSNotFound) return; bundleID = [rest substringToIndex:us.location]; title = [[rest substringFromIndex:us.location + 1] stringByReplacingOccurrencesOfString:@"-" withString:@" "]; }
        Class iconViewClass = objc_getClass("SBIconView");
        SEL iconSel = NSSelectorFromString(@"icon");
        NSMutableArray<UIView *> *cands = [NSMutableArray array];
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                [stack addObjectsFromArray:v.subviews];
                if (!iconViewClass || ![v isKindOfClass:iconViewClass] || ![v respondsToSelector:iconSel] || !v.window) continue;
                id icon = ((id (*)(id, SEL))objc_msgSend)(v, iconSel);
                for (NSString *idKey in @[@"bundleIdentifier", @"applicationBundleID", @"leafIdentifier"])
                    if ([icon respondsToSelector:NSSelectorFromString(idKey)] && [[icon valueForKey:idKey] isEqual:bundleID]) { [cands addObject:v]; break; }
            }
        }
        UIView *found = nil; UIMenu *menu = nil;
        SEL sel = NSSelectorFromString(@"contextMenuInteraction:configurationForMenuAtLocation:");
        for (UIView *v in cands) {   // several copies of an icon can exist (Home Screen, Dock, App Library): the first one with a real menu
            id result = [v respondsToSelector:sel] ? ((id (*)(id, SEL, id, CGPoint))objc_msgSend)(v, sel, nil, CGPointZero) : nil;
            UIContextMenuActionProvider provider = [result respondsToSelector:NSSelectorFromString(@"actionProvider")] ? [result valueForKey:@"actionProvider"] : nil;
            UIMenu *m = provider ? provider(@[]) : nil;
            SEL endSel = NSSelectorFromString(@"contextMenuInteraction:willEndForConfiguration:animator:");   // as when a menu closes: otherwise the icon thinks its menu is still up and returns none next time
            if (result && [v respondsToSelector:endSel]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(v, endSel, nil, result, nil);
            if (m.children.count) { found = v; menu = m; break; }
        }
        if (!found) { DMLog([NSString stringWithFormat:@"[iconmenu] %@: no icon view with a menu (%lu copies)", bundleID, (unsigned long)cands.count]); return; }
        NSMutableArray *titles = [NSMutableArray array];
        __block UIAction *hit = nil;
        __block void (^walk)(UIMenu *) = nil;
        void (^walker)(UIMenu *) = ^(UIMenu *m) {
            for (id el in m.children) {
                if ([el isKindOfClass:[UIMenu class]]) { walk(el); continue; }
                NSString *t = [el respondsToSelector:@selector(title)] ? [el valueForKey:@"title"] : nil;
                if (t && [el isKindOfClass:[UIAction class]]) {   // who made it: the image its handler block's code lives in
                    id h = nil; @try { h = [el valueForKey:@"handler"]; } @catch (id e) {}
                    struct { void *isa; int flags; int reserved; void *invoke; } *blk = (__bridge void *)h;
                    Dl_info di; const char *img = (blk && blk->invoke && dladdr(blk->invoke, &di) && di.dli_fname) ? strrchr(di.dli_fname, '/') : NULL;
                    [titles addObject:[NSString stringWithFormat:@"%@ [%s]", t, img ? img + 1 : "?"]];
                } else if (t) [titles addObject:t];
                if (title && [t isEqualToString:title] && [el isKindOfClass:[UIAction class]]) hit = el;
            }
        };
        walk = walker;
        if (menu) walker(menu);
        DMLog([NSString stringWithFormat:@"[iconmenu] %@ (%@): %@", bundleID, NSStringFromClass([found class]), [titles componentsJoinedByString:@" | "]]);
        if ([found respondsToSelector:NSSelectorFromString(@"applicationShortcutItems")]) {   // the shortcut items behind them: type and title
            NSMutableArray *its = [NSMutableArray array];
            for (id it in (DMCall(found, @"applicationShortcutItems") ?: @[])) [its addObject:[NSString stringWithFormat:@"%@ = \"%@\"", DMCall(it, @"type"), DMCall(it, @"localizedTitle")]];
            DMLog([NSString stringWithFormat:@"[iconmenu] shortcut items: %@", [its componentsJoinedByString:@" | "]]);
        }
        if (run) {
            UIActionHandler handler = hit ? [hit valueForKey:@"handler"] : nil;
            DMLog([NSString stringWithFormat:@"[iconmenu] running \"%@\": %@", title, handler ? @"found" : @"NOT found"]);
            if (handler) handler(hit);
        }
    }
    else if ([cmd hasPrefix:@"openapp_"]) DMOpenApp([cmd substringFromIndex:8]);   // openapp_<bundle>: open an app the way our menus do (debug)
    else if ([cmd hasPrefix:@"openfull_"]) DMOpenFullScreen([cmd substringFromIndex:9]);   // openfull_<bundle>: open an app full screen, not in a window (debug: the window API's environment 3)
    else if ([cmd hasPrefix:@"prewarmforget_"]) DMPrewarmQuitClear([cmd substringFromIndex:14]);   // prewarmforget_<bundle>: off the prewarm quit set (debug: a test's leftover)
    else if ([cmd hasPrefix:@"fopen_"]) [DMFinderFront() dm_openNamed:[cmd substringFromIndex:6]];   // fopen_<name>: open that item in the front Finder window, as a double click (debug)
    else if ([cmd isEqualToString:@"fview"]) [DMFinderFront() dm_toggleView];
    else if ([cmd hasPrefix:@"fdo_"]) [DMFinderFront() dm_debugDo:[cmd substringFromIndex:4]];   // fdo_<action>[:<arg>]: a file operation in the front Finder window (Finder.h -dm_debugDo:)
    else if ([cmd isEqualToString:@"fdump"]) [DMFinderFront() dm_dump];
    else if ([cmd hasPrefix:@"fshare_"]) [DMFinderFront() dm_shareNamed:[cmd substringFromIndex:7]];   // fshare_<name>: Share… for that item in the front Finder window (debug)
    else if ([cmd isEqualToString:@"fdismiss"]) [gNativeLayer.rootViewController dismissViewControllerAnimated:YES completion:nil];   // fdismiss: close what is presented over Finder (debug)   // fview: List <-> Icons in the front Finder window (debug)
    else if ([cmd hasPrefix:@"fnew_"]) DMFinderOpen([cmd substringFromIndex:5], YES);   // fnew_<path>: a new Finder window (debug)
    else if ([cmd hasPrefix:@"ownkb_"]) {   // ownkb_<x>_<y>: is that screen point on our own keyboard (DMPointOnOwnKeyboard)? With every keyboard host view's rectangle (debug)
        NSArray *q = [[cmd substringFromIndex:6] componentsSeparatedByString:@"_"];
        CGPoint p = q.count == 2 ? CGPointMake([q[0] doubleValue], [q[1] doubleValue]) : CGPointZero;
        NSMutableString *out = [NSMutableString stringWithFormat:@"[ownkb] %@: on our keyboard %d (frame %@, lock %d)", NSStringFromCGPoint(p), DMPointOnOwnKeyboard(p), NSStringFromCGRect(gOwnKeyboardFrame), gNativeFocusLock != nil];
        Class host = objc_getClass("UIInputSetHostView");
        for (UIWindow *w in DMAllWindows()) {
            NSString *c = NSStringFromClass([w class]);
            if (![c containsString:@"RemoteKeyboard"] && ![c containsString:@"TextEffects"]) continue;
            NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (host && [v isKindOfClass:host]) {
                    [out appendFormat:@"; %@ host %@ hidden %d alpha %.2f bounds %@ in screen %@", c, NSStringFromCGRect(v.frame), v.hidden, v.alpha, NSStringFromCGRect(v.bounds),
                        NSStringFromCGRect([v convertRect:v.bounds toCoordinateSpace:(w.screen ?: [UIScreen mainScreen]).coordinateSpace])];
                    if (DMKeyboardHostIsWholeScreen(v)) [out appendString:@" (whole screen)"];
                    else if (DMKeyboardHostIsContainer(v)) [out appendString:@" (container)"];
                } }
            CGPoint wp = [w convertPoint:p fromCoordinateSpace:(w.screen ?: [UIScreen mainScreen]).coordinateSpace];   // (what the window shows there: DMKeyboardWindowHit)
            UIView *h = nil; @try { h = [w hitTest:wp withEvent:nil]; } @catch (id e) {}
            [out appendFormat:@"; %@ %p hit %@ %@ -> keyboard %d", c, w, h ? NSStringFromClass([h class]) : @"nil", h ? NSStringFromCGRect(h.frame) : @"", DMKeyboardWindowHit(w, wp) != nil];
        }
        DMLog(out);
    }
#if DEBUG
    else if ([cmd hasPrefix:@"deskpref_"]) {   // deskpref_<0|1>: Show Desktop Icons off / on, as the Settings switch does
        CFPreferencesSetValue(CFSTR("desktopIcons"), [[cmd substringFromIndex:9] boolValue] ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    }
    else if ([cmd hasPrefix:@"desknames_"]) {   // desknames_<0|1>: Hide Desktop Icon Names off / on, as the Settings switch does (unset when 0: its default)
        CFPreferencesSetValue(CFSTR("desktopHideNames"), [[cmd substringFromIndex:10] boolValue] ? kCFBooleanTrue : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    }
    else if ([cmd hasPrefix:@"deskcorner_"]) {   // deskcorner_<fraction|none>: App Icon Corner Radius set to that fraction, or never set (Match Home Screen Icons)
        NSString *a = [cmd substringFromIndex:11];
        CFPreferencesSetValue(CFSTR(MSBD_DESKTOP_CORNER_KEY), [a isEqualToString:@"none"] ? NULL : (__bridge CFNumberRef)@(a.doubleValue), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    }
    else if ([cmd hasPrefix:@"text_"]) {   // text_open:<path> | text_type:<text> | text_save | text_state | text_close: the front text window (debug)
        NSString *a = [cmd substringFromIndex:5]; DMTextWindow *tw = nil;
        for (DMNativeWindow *w in [gNativeWindows reverseObjectEnumerator]) if ([w isKindOfClass:[DMTextWindow class]]) { tw = (DMTextWindow *)w; break; }
        if ([a hasPrefix:@"open:"]) DMLog([NSString stringWithFormat:@"[text] test open: %d", DMTextWindowOpen([a substringFromIndex:5], ^{ DMLog(@"[text] test open: not a text file for the window"); })]);
        else if ([a hasPrefix:@"type:"]) [tw dm_debugType:[a substringFromIndex:5]];
        else if ([a isEqualToString:@"save"]) [tw dm_save];
        else if ([a isEqualToString:@"close"]) [tw close];
        else DMLog([NSString stringWithFormat:@"[text] test state: %@", tw ? [tw dm_debugState] : @"no text window"]);
    }
    else if ([cmd hasPrefix:@"desk_"]) { if (gDesktop) [gDesktop dm_debug:[cmd substringFromIndex:5]]; else DMLog(@"[desktop] test: no desktop"); }   // desk_<what>[:<arg>]: Desktop.h -dm_debug:
    else if ([cmd hasPrefix:@"trash_"]) DMDockTrashTest([cmd substringFromIndex:6]);   // trash_<what>[:<arg>]: the Dock's Trash, Finder's side (DockTrash.h -- state, open, empty, button, drag)
    else if ([cmd hasPrefix:@"ncas_"]) MSBDFinderDropCascadeTest([cmd substringFromIndex:5]);   // ncas_<what>: a drag through the nested folder menus (261, DropCascade.h)
    else if ([cmd hasPrefix:@"fdragto_"]) DMFinderTestDragTo([cmd substringFromIndex:8]);   // fdragto_<name>|<x>,<y>: drag that item of the front Finder window there and drop it (Finder.h)
    else if ([cmd hasPrefix:@"fdlicon_"]) {   // fdlicon_<x>_<y>: is the Dock's Downloads stack a drop target at that screen point (Finder.h DMFDDownloadsIconAt)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        CGPoint sp = q.count >= 2 ? CGPointMake([q[0] doubleValue], [q[1] doubleValue]) : CGPointZero;
        Class c = NSClassFromString(@"DMDownloadsIconView");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (c && [v isKindOfClass:c]) DMLog([NSString stringWithFormat:@"[finder] test: stack icon in %@ (hidden %d alpha %.2f, window hidden %d) at %@", NSStringFromClass([w class]), v.hidden, v.alpha, w.hidden, NSStringFromCGRect([v convertRect:v.bounds toCoordinateSpace:w.screen.coordinateSpace])]); }
        }
        UIView *icon = DMFDDownloadsIconAt(sp);
        DMLog([NSString stringWithFormat:@"[finder] test: Downloads stack at %@: %@, folder %@", NSStringFromCGPoint(sp), icon ? @"yes" : @"no", icon ? (DMFDIconFolder(icon) ? @"named" : @"none") : @"-"]);
    }
#endif
    else if ([cmd hasPrefix:@"fwin"]) {   // fwin / fwin_<path>: a Finder window (debug)
        NSString *p = cmd.length > 5 ? [cmd substringFromIndex:5] : nil;
        DMFinderOpen(p, NO);
    }
    else if ([cmd hasPrefix:@"memdump_"]) {   // memdump_<image name suffix>_<hex offset>_<len> or memdump_@_<hex address>_<len>: copy loaded bytes to /tmp/msb-mem.bin (read-only; for offline disassembly)
        NSArray *q = [[cmd substringFromIndex:8] componentsSeparatedByString:@"_"];
        if (q.count < 3) return;
        uintptr_t base = 0;
        if (![q[0] isEqualToString:@"@"]) {
            for (uint32_t i = 0; i < _dyld_image_count(); i++) {
                const char *n = _dyld_get_image_name(i);
                if (n && [[NSString stringWithUTF8String:n] hasSuffix:[@"/" stringByAppendingString:q[0]]]) { base = (uintptr_t)_dyld_get_image_header(i); break; }
            }
            if (!base) { DMLog([NSString stringWithFormat:@"[memdump] image %@ not found", q[0]]); return; }
        }
        unsigned long long off = strtoull([q[1] UTF8String], NULL, 16);
        NSUInteger len = MIN((NSUInteger)[q[2] integerValue], (NSUInteger)65536);
        const void *p = (const void *)(base + (uintptr_t)off);
        Dl_info info; memset(&info, 0, sizeof info); dladdr(p, &info);
        if (!info.dli_fbase) { DMLog(@"[memdump] address is not inside a loaded image, refused"); return; }
        NSMutableData *md = [NSMutableData dataWithLength:len];
        if (!DMSafeRead((uintptr_t)p, md.mutableBytes, len)) { DMLog(@"[memdump] those bytes are not all readable, refused"); return; }
        [md writeToFile:@"/tmp/msb-mem.bin" atomically:NO];
        DMLog([NSString stringWithFormat:@"[memdump] %lu bytes at %p (image %s base %p, image offset 0x%lx, symbol %s)", (unsigned long)len, p, info.dli_fname, info.dli_fbase, (unsigned long)((uintptr_t)p - (uintptr_t)info.dli_fbase), info.dli_sname ?: "?"]);
    }
    else if ([cmd hasPrefix:@"decode_"]) {   // decode_<hex address>_<instruction count>: names what arm64 code references (selector stubs, class refs, strings) -- read-only, for reverse engineering
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];   // decode_<hex address>_<n> or decode_<image name>_<hex offset>_<n>
        if (q.count < 2) return;
        uintptr_t start = (uintptr_t)strtoull([q[0] UTF8String], NULL, 16);
        if (q.count >= 3) {
            start = 0;
            for (uint32_t i = 0; i < _dyld_image_count(); i++) {
                const char *n = _dyld_get_image_name(i);
                if (n && [[NSString stringWithUTF8String:n] hasSuffix:[@"/" stringByAppendingString:q[0]]]) { start = (uintptr_t)_dyld_get_image_header(i) + (uintptr_t)strtoull([q[1] UTF8String], NULL, 16); break; }
            }
            if (!start) { DMLog(@"[decode] image not found"); return; }
            q = @[q[0], q[2]];
        }
        int count = MIN([q[1] intValue], 400);
        Dl_info si; memset(&si, 0, sizeof si);
        if (!dladdr((const void *)start, &si) || !si.dli_fbase) { DMLog(@"[decode] not inside an image, refused"); return; }
        uintptr_t regPage[32] = {0};
        NSString *(^describe)(uintptr_t) = ^NSString *(uintptr_t a) {
            Dl_info d; memset(&d, 0, sizeof d);
            if (!a || !dladdr((const void *)a, &d)) return @"(unmapped)";
            NSMutableString *s = [NSMutableString stringWithFormat:@"%s+0x%lx", d.dli_sname ?: "?", (unsigned long)(a - (uintptr_t)d.dli_saddr)];
            char c[64] = {0}; int ok = DMSafeRead(a, c, 60) || DMSafeRead(a, c, 8), n = 0;   // (copied through the kernel: an unmapped address is just "not a string")
            for (; ok && n < 60 && c[n]; n++) if (c[n] < 32 || c[n] > 126) { ok = 0; break; }
            if (ok && n > 2) [s appendFormat:@" str\"%.*s\"", n, c];
            return s;
        };
        NSMutableString *out = [NSMutableString stringWithFormat:@"[decode] %p (%s):", (void *)start, si.dli_fname];
        for (int i = 0; i < count; i++) {
            uintptr_t pc = start + 4 * i;
            uint32_t ins = 0;
            if (!DMSafeRead(pc, &ins, 4)) { [out appendFormat:@"\n  %lx: (unreadable)", (unsigned long)(pc - (uintptr_t)si.dli_fbase)]; break; }
            if ((ins & 0x9F000000) == 0x90000000) {   // adrp
                int rd = ins & 31; int64_t imm = ((int64_t)((ins >> 5) & 0x7FFFF) << 2) | ((ins >> 29) & 3);
                if (imm & (1LL << 20)) imm -= (1LL << 21);
                regPage[rd] = (pc & ~(uintptr_t)0xFFF) + (uintptr_t)(imm << 12);
            } else if ((ins & 0xFFC00000) == 0xF9400000) {   // ldr xT, [xN, #imm]
                int rn = (ins >> 5) & 31; uintptr_t a = regPage[rn] + ((ins >> 10) & 0xFFF) * 8;
                if (regPage[rn]) {
                    uintptr_t v = 0; DMSafeRead(a, &v, sizeof v);
                    [out appendFormat:@"\n  %lx: ldr x%d [%@] -> 0x%lx %@", (unsigned long)(pc - (uintptr_t)si.dli_fbase), (int)(ins & 31), describe(a), (unsigned long)v, v < 0x100000 ? @"" : describe(v)];
                }
            } else if ((ins & 0xFFC00000) == 0xB9800000 || (ins & 0xFFC00000) == 0xB9400000) {   // ldrsw / ldr w, [xN, #imm] (ivar offsets are 32-bit)
                int rn = (ins >> 5) & 31; uintptr_t a = regPage[rn] + ((ins >> 10) & 0xFFF) * 4;
                if (regPage[rn]) [out appendFormat:@"\n  %lx: ldr32 w%d [%@] -> %d", (unsigned long)(pc - (uintptr_t)si.dli_fbase), (int)(ins & 31), describe(a), ({ int32_t w = 0; DMSafeRead(a, &w, 4); w; })];
            } else if ((ins & 0xFFC00000) == 0x91000000) {   // add xD, xN, #imm
                int rn = (ins >> 5) & 31; uintptr_t a = regPage[rn] + ((ins >> 10) & 0xFFF);
                if (regPage[rn]) {
                    NSString *extra = @"";
                    Dl_info d2; memset(&d2, 0, sizeof d2);
                    if (dladdr((const void *)a, &d2)) { uintptr_t cstr = 0; DMSafeRead(a + 16, &cstr, sizeof cstr); Dl_info d3; memset(&d3, 0, sizeof d3); if (cstr && dladdr((const void *)cstr, &d3)) extra = [@" cfstr? " stringByAppendingString:describe(cstr)]; }
                    [out appendFormat:@"\n  %lx: add -> %@%@", (unsigned long)(pc - (uintptr_t)si.dli_fbase), describe(a), extra];
                    regPage[rn] = 0;
                }
            } else if ((ins & 0xFC000000) == 0x94000000 || (ins & 0xFC000000) == 0x14000000) {   // bl / b
                int64_t imm = ins & 0x3FFFFFF; if (imm & (1 << 25)) imm -= (1 << 26);
                uintptr_t t = pc + (uintptr_t)(imm * 4);
                NSString *what = describe(t);
                uint32_t s0 = 0, s1 = 0; DMSafeRead(t, &s0, 4); DMSafeRead(t + 4, &s1, 4);   // objc_msgSend$sel stub: adrp x1 ; ldr x1, [x1, #off]
                if ((s0 & 0x9F00001F) == 0x90000001 && (s1 & 0xFFC003FF) == 0xF9400021) {
                    int64_t im = ((int64_t)((s0 >> 5) & 0x7FFFF) << 2) | ((s0 >> 29) & 3); if (im & (1LL << 20)) im -= (1LL << 21);
                    uintptr_t selref = (t & ~(uintptr_t)0xFFF) + (uintptr_t)(im << 12) + ((s1 >> 10) & 0xFFF) * 8;
                    uintptr_t selp = 0; char sn[128] = {0};
                    if (DMSafeRead(selref, &selp, sizeof selp) && selp && (DMSafeRead(selp, sn, 127) || DMSafeRead(selp, sn, 32))) what = [NSString stringWithFormat:@"msgSend$%s", sn];
                }
                [out appendFormat:@"\n  %lx: %s %@", (unsigned long)(pc - (uintptr_t)si.dli_fbase), (ins & 0x80000000) ? "bl" : "b", what];
            }
        }
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"zetsuopen_"]) {   // zetsuopen_<bundle>: finds that app's real "Zetsu" Home Screen Haptic Touch action (built the
        // same way ctxmenutest2_ found it) and calls its own `handler` block directly -- `handler` is a plain public, readable UIAction property
        // (UIActionHandler, since iOS 13), so this invokes the EXACT closure UIKit itself would call on a real tap, not a reimplementation of
        // what it does. No alloc/init of anything Zetsu owns; Zetsu's own code does all the window creation, same as when the user taps it.
        NSString *bundleID = [cmd substringFromIndex:10];
        Class iconViewClass = objc_getClass("SBIconView");
        SEL iconSel = NSSelectorFromString(@"icon");
        UIView *found = nil;
        for (UIWindow *w in DMAllWindows()) {
            if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;   // Zetsu's item is Home-Screen-only, confirmed earlier
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count && !found) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                [stack addObjectsFromArray:v.subviews];
                if (!iconViewClass || ![v isKindOfClass:iconViewClass] || ![v respondsToSelector:iconSel]) continue;
                id icon = ((id (*)(id, SEL))objc_msgSend)(v, iconSel);
                for (NSString *idKey in @[@"bundleIdentifier", @"applicationBundleID", @"leafIdentifier"]) {
                    if (![icon respondsToSelector:NSSelectorFromString(idKey)]) continue;
                    if ([[icon valueForKey:idKey] isEqualToString:bundleID]) { found = v; break; }
                }
            }
        }
        if (!found) { DMLog([NSString stringWithFormat:@"[zetsuopen] %@: no live Home Screen SBIconView found", bundleID]); }
        else {
            SEL sel = NSSelectorFromString(@"contextMenuInteraction:configurationForMenuAtLocation:");
            id result = [found respondsToSelector:sel] ? ((id (*)(id, SEL, id, CGPoint))objc_msgSend)(found, sel, nil, CGPointZero) : nil;
            UIContextMenuActionProvider provider = [result respondsToSelector:NSSelectorFromString(@"actionProvider")] ? [result valueForKey:@"actionProvider"] : nil;
            UIMenu *menu = provider ? provider(@[]) : nil;
            __block UIAction *zetsuAction = nil;
            void (^find)(UIMenu *) = nil; __block void (^findRef)(UIMenu *) = nil;
            find = ^(UIMenu *m) {
                for (id el in m.children) {
                    if ([el isKindOfClass:[UIMenu class]]) { findRef(el); continue; }
                    if ([el respondsToSelector:@selector(title)] && [[el valueForKey:@"title"] isEqualToString:@"Zetsu"]) zetsuAction = el;
                }
            };
            findRef = find;
            if (menu) find(menu);
            if (!zetsuAction) { DMLog([NSString stringWithFormat:@"[zetsuopen] %@: no \"Zetsu\" action found in the built menu (menu %@)", bundleID, menu]); }
            else {
                UIActionHandler handler = [zetsuAction valueForKey:@"handler"];
                DMLog([NSString stringWithFormat:@"[zetsuopen] %@: found the Zetsu action, handler %@ -- invoking", bundleID, handler]);
                if (handler) handler(zetsuAction);
            }
        }
    }
    else if ([cmd hasPrefix:@"ctxmenutest_"]) {   // ctxmenutest_<bundle>: directly invokes -_contextMenuInteraction:overrideSuggestedActionsForConfiguration:
        // on a live Home Screen SBIconView for the given bundle, WITHOUT a real touch -- the hook bodies in AppSizeMenu.x/FolderMenu.x never
        // read the interaction/configuration parameters, only `self`, so a direct call exercises the exact same hook chain a real Haptic
        // Touch does (down to Apple's own %orig at the bottom), just skipping UIKit's own menu presentation at the end.
        // BUG FIXED: this used to stop at the FIRST matching icon view found across ALL windows -- for a Dock-only app, SpringBoard can still
        // keep a recycled/cached SBIconView instance around in SBHomeScreenWindow's own hierarchy even though it is never actually shown
        // there, so this could silently test the wrong instance and never really exercise the Dock's own icon view. Now logs which window
        // each candidate was found in, and specifically prefers one found inside SBFloatingDockWindow when testing a Dock app.
        NSString *bundleID = [cmd substringFromIndex:12];
        Class iconViewClass = objc_getClass("SBIconView");
        Class dockWindowClass = objc_getClass("SBFloatingDockWindow");
        SEL iconSel = NSSelectorFromString(@"icon");
        NSMutableArray<UIView *> *matches = [NSMutableArray array];
        NSMutableArray<NSString *> *matchWindows = [NSMutableArray array];
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                [stack addObjectsFromArray:v.subviews];
                if (!iconViewClass || ![v isKindOfClass:iconViewClass] || ![v respondsToSelector:iconSel]) continue;
                id icon = ((id (*)(id, SEL))objc_msgSend)(v, iconSel);
                for (NSString *idKey in @[@"bundleIdentifier", @"applicationBundleID", @"leafIdentifier"]) {
                    if (![icon respondsToSelector:NSSelectorFromString(idKey)]) continue;
                    NSString *val = [icon valueForKey:idKey];
                    if ([val isEqualToString:bundleID]) { [matches addObject:v]; [matchWindows addObject:NSStringFromClass([w class])]; break; }
                }
            }
        }
        if (!matches.count) { DMLog([NSString stringWithFormat:@"[ctxmenutest] %@: no live SBIconView found anywhere", bundleID]); }
        else {
            DMLog([NSString stringWithFormat:@"[ctxmenutest] %@: found %lu icon view(s) in windows: %@", bundleID, (unsigned long)matches.count, [matchWindows componentsJoinedByString:@", "]]);
            SEL sel = @selector(_contextMenuInteraction:overrideSuggestedActionsForConfiguration:);
            for (NSUInteger i = 0; i < matches.count; i++) {
                UIView *found = matches[i];
                BOOL isDock = dockWindowClass && [found.window isKindOfClass:dockWindowClass];
                if (![found respondsToSelector:sel]) { DMLog([NSString stringWithFormat:@"[ctxmenutest]   [%@]%@ does not respond to the selector", matchWindows[i], isDock ? @" (DOCK)" : @""]); continue; }
                id result = ((id (*)(id, SEL, id, id))objc_msgSend)(found, sel, nil, nil);
                NSMutableString *out = [NSMutableString stringWithFormat:@"[ctxmenutest]   [%@]%@ result class=%@", matchWindows[i], isDock ? @" (DOCK)" : @"", NSStringFromClass([result class])];
                if ([result isKindOfClass:[NSArray class]]) {
                    [out appendFormat:@", count=%lu", (unsigned long)[(NSArray *)result count]];
                    for (id item in (NSArray *)result) [out appendFormat:@"\n     - %@ title=%@", NSStringFromClass([item class]), [item respondsToSelector:@selector(title)] ? [item valueForKey:@"title"] : nil];
                }
                DMLog(out);
            }
        }
    }
    else if ([cmd hasPrefix:@"asmtest_"]) {   // asmtest_<bundle>: reproduces AppSizeMenu.x's exact ASMSizeText logic here for a chosen bundle, to see the real values
        NSString *bundleID = [cmd substringFromIndex:8];
        Class proxyClass = NSClassFromString(@"LSApplicationProxy");
        SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:");
        id proxy = (proxyClass && [(id)proxyClass respondsToSelector:make]) ? ((id (*)(id, SEL, id))objc_msgSend)((id)proxyClass, make, bundleID) : nil;
        if (!proxy) { DMLog([NSString stringWithFormat:@"[asmtest] %@: no proxy found", bundleID]); }
        else {
            id staticU = [proxy respondsToSelector:@selector(staticDiskUsage)] ? [proxy valueForKey:@"staticDiskUsage"] : nil;
            id dynamicU = [proxy respondsToSelector:@selector(dynamicDiskUsage)] ? [proxy valueForKey:@"dynamicDiskUsage"] : nil;
            DMLog([NSString stringWithFormat:@"[asmtest] %@: proxy found (%@), staticDiskUsage=%@ (%@), dynamicDiskUsage=%@ (%@)",
                   bundleID, NSStringFromClass([proxy class]), staticU, NSStringFromClass([staticU class]), dynamicU, NSStringFromClass([dynamicU class])]);
        }
    }
    else if ([cmd isEqualToString:@"appstoreupdates"]) DMAppStoreUpdates();   // the same thing "Check for Updates…" runs, for testing without navigating menus
    else if ([cmd isEqualToString:@"minimizeall"]) DMMinimizeAllWindowsOn([UIScreen mainScreen]);   // the same thing the iPad's "Minimize All Windows" runs, for testing without navigating menus
    else if ([cmd hasPrefix:@"cmdtab_"]) {   // cmdtab_<n>: iPadOS's Command-Tab without a keyboard (tests): its switcher brought up as Command-Tab does, Tab n
                                             // times, then Command let go -- -launchCurrentSelectedApplication, the path our SBCommandTabController hook takes
        NSInteger n = MAX(1, [[cmd substringFromIndex:7] integerValue]);
        Class c = objc_getClass("SBCommandTabController");
        id ct = c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? ((id (*)(id, SEL))objc_msgSend)((id)c, NSSelectorFromString(@"sharedInstance")) : nil;
        Class k = ct ? object_getClass(ct) : Nil;
        if (!ct || !DMMSWHasMethod(k, @"_activateWithForwardDirection:", @"v@:B") || !DMMSWHasMethod(k, @"next", @"v@:") || !DMMSWHasMethod(k, @"launchCurrentSelectedApplication", @"v@:")) {
            DMLog(@"[cmdtab] cmdtab_: iPadOS's Command-Tab controller is not as expected here"); return;
        }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(ct, NSSelectorFromString(@"_activateWithForwardDirection:"), YES);
        for (NSInteger i = 1; i < n; i++) ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"next"));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id vc = nil; Ivar iv = class_getInstanceVariable(object_getClass(ct), "_commandTabViewController"); if (iv) vc = object_getIvar(ct, iv);
            id item = DMCmdTabSelectedItem(vc);
            DMLog([NSString stringWithFormat:@"[cmdtab] cmdtab_%ld: Command let go on %@", (long)n, [item respondsToSelector:@selector(bundleIdentifier)] ? [item bundleIdentifier] : item]);
            ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"launchCurrentSelectedApplication"));
        });
    }
#if MSBD_EXT15
    else if ([cmd hasPrefix:@"cmdtabto_"]) {   // cmdtabto_<bundle>: as cmdtab_, but Tab until that app is marked, two seconds to look at the strip, then Command
                                               // let go on it; the app is not in the strip: put away, nothing opened
        NSString *want = [cmd substringFromIndex:9];
        Class c = objc_getClass("SBCommandTabController");
        id ct = c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? ((id (*)(id, SEL))objc_msgSend)((id)c, NSSelectorFromString(@"sharedInstance")) : nil;
        Class k = ct ? object_getClass(ct) : Nil;
        if (!ct || !DMMSWHasMethod(k, @"_activateWithForwardDirection:", @"v@:B") || !DMMSWHasMethod(k, @"next", @"v@:") || !DMMSWHasMethod(k, @"launchCurrentSelectedApplication", @"v@:")) {
            DMLog(@"[cmdtab] cmdtabto_: iPadOS's Command-Tab controller is not as expected here"); return;
        }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(ct, NSSelectorFromString(@"_activateWithForwardDirection:"), YES);
        __block NSInteger left = 24;
        [NSTimer scheduledTimerWithTimeInterval:0.12 repeats:YES block:^(NSTimer *t) {
            id vc = nil; Ivar iv = class_getInstanceVariable(object_getClass(ct), "_commandTabViewController"); if (iv) vc = object_getIvar(ct, iv);
            id item = DMCmdTabSelectedItem(vc);
            if ([item respondsToSelector:@selector(bundleIdentifier)] && [[item bundleIdentifier] isEqualToString:want]) {
                [t invalidate];
                DMLog([NSString stringWithFormat:@"[cmdtab] cmdtabto_: %@ is marked, Command let go in 2 s", want]);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (![[DMCmdTabSelectedItem(vc) bundleIdentifier] isEqualToString:want]) { DMLog(@"[cmdtab] cmdtabto_: another app is marked now: nothing opened"); return; }
                    ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"launchCurrentSelectedApplication"));
                });
                return;
            }
            if (--left > 0) { ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"next")); return; }
            [t invalidate];
            BOOL gone = NO;
            for (NSString *n in @[@"dismiss", @"_dismiss", @"cancel", @"_cancel"]) if (!gone && DMMSWHasMethod(k, n, @"v@:")) { gone = YES; ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(n)); }
            DMLog([NSString stringWithFormat:@"[cmdtab] cmdtabto_: %@ is not in the strip: nothing opened, the strip %@", want, gone ? @"is put away" : @"stays (Esc)"]);
        }];
    }
#endif
    else if ([cmd hasPrefix:@"iconlaunch_"]) {   // iconlaunch_<bundle>: launch the app the way an icon does (SBIcon launchFromLocation:context:), like an App Library or folder icon
        NSString *bid = [cmd substringFromIndex:11];
        id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
        id icon = ((id (*)(id, SEL, id))objc_msgSend)(model, NSSelectorFromString(@"applicationIconForBundleIdentifier:"), bid);
        SEL sel = NSSelectorFromString(@"launchFromLocation:context:");
        DMLog([NSString stringWithFormat:@"[debug] iconlaunch %@: icon %@ responds %d", bid, icon, [icon respondsToSelector:sel]]);
        if ([icon respondsToSelector:sel]) ((void (*)(id, SEL, id, id))objc_msgSend)(icon, sel, @"SBIconLocationAppLibrary", nil);
    }
    else if ([cmd hasPrefix:@"launchtime_"]) {   // launchtime_<bundle>: open the app as Spotlight or a link does (LaunchServices, the tail of DMOpenApp, never
        // as a window of ours), timed: the seconds to the app in front with its first frame drawn (FrontBoard's content state, DMWhenAppDrawn) --
        // what a prewarm saves (1.7.5 item 6: the same app prewarmed or not; whether it was is read from outside, ActivePrewarm=1 in its environment)
        NSString *bid = [cmd substringFromIndex:11];
        id app = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bid);
        int pid = 0; @try { pid = [[[app valueForKey:@"processState"] valueForKey:@"pid"] intValue]; } @catch (id e) {}
        CFTimeInterval t0 = CACurrentMediaTime();
        DMWhenAppDrawn(bid, YES, 15.0, ^(BOOL ready) {
            DMLog([NSString stringWithFormat:@"[launchtime] %@: %@ %.3f s after the launch", bid, ready ? @"in front, first frame drawn" : @"NOT drawn (15 s timeout)", CACurrentMediaTime() - t0]);
        });
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            LSApplicationWorkspace *ws = [objc_getClass("LSApplicationWorkspace") defaultWorkspace];
            BOOL ok = [ws respondsToSelector:@selector(openApplicationWithBundleID:)] && [ws openApplicationWithBundleID:bid];
            DMLog([NSString stringWithFormat:@"[launchtime] %@: opened %d, %.3f s after the ask (SpringBoard's process before: %d)", bid, ok, CACurrentMediaTime() - t0, pid]);
        });
    }
    else if ([cmd hasPrefix:@"launchvia_"]) {   // launchvia_<how>_<bundle or url>: open an app through one of the ways other launchers do (GitHub #10, a launcher tweak):
        // ls (LaunchServices -openApplicationWithBundleID:), fbs (FrontBoard's FBSOpenApplicationService), sbapp (-[SpringBoard
        // launchApplicationWithIdentifier:suspended:]), sbui / sbuiicon (-[SBUIController activateApplication:fromIcon:location:activationSettings:actions:],
        // without an icon / with the app's icon at the Home Screen), icon (-[SBIcon launchFromLocation:context:], the icon's own launch without its view's tap), url (-[UIApplication
        // openURL:options:completionHandler:] in SpringBoard) -- never our menus' or the Dock's own paths
        NSString *rest = [cmd substringFromIndex:10];
        NSRange us = [rest rangeOfString:@"_"];
        NSString *how = us.location != NSNotFound ? [rest substringToIndex:us.location] : rest, *what = us.location != NSNotFound ? [rest substringFromIndex:us.location + 1] : @"";
        id app = what.length ? ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), what) : nil;
        if ([how isEqualToString:@"ls"]) dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            LSApplicationWorkspace *ws = [objc_getClass("LSApplicationWorkspace") defaultWorkspace];
            BOOL ok = [ws respondsToSelector:@selector(openApplicationWithBundleID:)] && [ws openApplicationWithBundleID:what];
            DMLog([NSString stringWithFormat:@"[launchvia] ls %@: %d", what, ok]);
        });
        else if ([how isEqualToString:@"fbs"]) dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            Class c = objc_getClass("FBSOpenApplicationService");
            SEL mk = NSSelectorFromString(@"serviceWithDefaultShellEndpoint"), open = NSSelectorFromString(@"openApplication:withOptions:completion:");
            id svc = [c respondsToSelector:mk] ? ((id (*)(id, SEL))objc_msgSend)(c, mk) : nil;
            if (![svc respondsToSelector:open]) { DMLog(@"[launchvia] fbs: no FBSOpenApplicationService here"); return; }
            ((void (*)(id, SEL, id, id, id))objc_msgSend)(svc, open, what, nil, ^(id process, NSError *err) { DMLog([NSString stringWithFormat:@"[launchvia] fbs %@: process %@ error %@", what, process ? @"yes" : @"no", err.localizedDescription ?: @"none"]); });
        });
        else if ([how isEqualToString:@"sbapp"]) {
            SEL l = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
            id sb = [UIApplication sharedApplication];
            BOOL ok = [sb respondsToSelector:l] && ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(sb, l, what, NO);
            DMLog([NSString stringWithFormat:@"[launchvia] sbapp %@: %d", what, ok]);
        }
        else if ([how isEqualToString:@"sbui"] || [how isEqualToString:@"sbuiicon"]) {   // (sbuiicon: with the app's icon and the Home Screen as the location, as a launcher passes them)
            id ui = DMCall(objc_getClass("SBUIController"), @"sharedInstance");
            SEL a = NSSelectorFromString(@"activateApplication:fromIcon:location:activationSettings:actions:");
            BOOL can = app && [ui respondsToSelector:a] && DMSMSigOK(ui, a, DMSMExpect(@encode(void), @encode(id), @encode(id), @encode(id), @encode(id), @encode(id), NULL), "activateApplication:fromIcon:location:activationSettings:actions:");
            id icon = nil;
            if ([how isEqualToString:@"sbuiicon"]) {
                id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
                SEL ai = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
                icon = [model respondsToSelector:ai] ? ((id (*)(id, SEL, id))objc_msgSend)(model, ai, what) : nil;
            }
            if (can) ((void (*)(id, SEL, id, id, id, id, id))objc_msgSend)(ui, a, app, icon, icon ? @"SBIconLocationRoot" : nil, nil, nil);
            DMLog([NSString stringWithFormat:@"[launchvia] %@ %@: %@", how, what, can ? (icon || [how isEqualToString:@"sbui"] ? @"asked" : @"asked, no icon found") : @"not here (app or method)"]);
        }
        else if ([how isEqualToString:@"icon"]) {
            id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
            SEL ai = NSSelectorFromString(@"applicationIconForBundleIdentifier:"), lf = NSSelectorFromString(@"launchFromLocation:context:");
            id icon = [model respondsToSelector:ai] ? ((id (*)(id, SEL, id))objc_msgSend)(model, ai, what) : nil;
            if ([icon respondsToSelector:lf]) ((void (*)(id, SEL, id, id))objc_msgSend)(icon, lf, @"SBIconLocationRoot", nil);
            DMLog([NSString stringWithFormat:@"[launchvia] icon %@: %@", what, [icon respondsToSelector:lf] ? @"asked" : @"no icon"]);
        }
        else if ([how isEqualToString:@"url"]) {
            NSURL *u = [NSURL URLWithString:what];
            if (u) [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:^(BOOL ok) { DMLog([NSString stringWithFormat:@"[launchvia] url %@: %d", what, ok]); }];
            else DMLog(@"[launchvia] url: not a URL");
        }
        else DMLog([NSString stringWithFormat:@"[launchvia] %@: unknown way (ls, fbs, sbapp, sbui, sbuiicon, icon, url)", how]);
    }
    else if ([cmd isEqualToString:@"windowedstate"]) {   // windowedstate: the toggles and the windows
        DMLog([NSString stringWithFormat:@"[debug] windowedstate: engine %d, open as windows %d, fit %d, aerial toggle %d, stages %lu, front %@, level %.1f alpha %.2f hidden %d", (int)DMActiveEngine(), DMWindowedLaunchOn(), DMFitEnabled(), DMAerialToggleOn(), (unsigned long)DMAerialStages().count, [DMFrontApp() bundleIdentifier], DMWindowLayer().windowLevel, DMWindowLayer().alpha, DMWindowLayer().hidden]);
        for (UIView *st in DMAerialStages()) DMLog([NSString stringWithFormat:@"[debug]   stage %@ frame %@ hidden %d alpha %.2f minimized %d", DMStageBundle(st), NSStringFromCGRect(st.frame), st.hidden, st.alpha, DMStageMinimized(st)]);
    }
    else if ([cmd hasPrefix:@"unlocktry_"]) {   // unlocktry_<mode>_<source>
        NSArray *q = [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"];
        id mgr = DMSBManager("SBLockScreenManager");
        if (q.count >= 2 && mgr) {
            int mode = [q[0] intValue], n = [q[1] intValue];
            DMLog([NSString stringWithFormat:@"[lock] try mode %d source %d: locked before %d", mode, n, DMLockUp(mgr)]);
            DMTryUnlock(mgr, mode, n);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[lock] try mode %d source %d: locked after %d", mode, n, DMLockUp(mgr)]); });
        }
    }
    else if ([cmd hasPrefix:@"hookedby_"]) {   // hookedby_<dylib name part>: SpringBoard/FrontBoard/UIKit methods whose code lives in that dylib (i.e. it replaced them) -- read-only
        NSString *want = [cmd substringFromIndex:9];
        int found = 0;
        for (NSString *img in @[@"/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", @"/System/Library/PrivateFrameworks/SpringBoardHome.framework/SpringBoardHome",
                                @"/System/Library/PrivateFrameworks/FrontBoard.framework/FrontBoard", @"/System/Library/PrivateFrameworks/SpringBoardFoundation.framework/SpringBoardFoundation",
                                @"/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore", @"/System/Library/PrivateFrameworks/FrontBoardServices.framework/FrontBoardServices"]) {
            unsigned int n = 0; const char **names = objc_copyClassNamesForImage(img.UTF8String, &n);
            for (unsigned int i = 0; i < n && found < 400; i++) {
                Class c = objc_getClass(names[i]); if (!c) continue;
                for (int meta = 0; meta < 2; meta++) {
                    Class k = meta ? object_getClass((id)c) : c;
                    unsigned int mc = 0; Method *ms = class_copyMethodList(k, &mc);
                    for (unsigned int j = 0; j < mc; j++) {
                        Dl_info info;
                        if (dladdr((void *)method_getImplementation(ms[j]), &info) && info.dli_fname && strstr(info.dli_fname, want.UTF8String)) {
                            found++;
                            DMLog([NSString stringWithFormat:@"[hookedby] %c[%s %s]", meta ? '+' : '-', names[i], sel_getName(method_getName(ms[j]))]);
                        }
                    }
                    free(ms);
                }
            }
            free(names);
        }
        DMLog([NSString stringWithFormat:@"[hookedby] %d method(s) run code from %@", found, want]);
    }
    else if ([cmd hasPrefix:@"stagescale_"]) {   // stagescale_<bundle>_<k>: give a window a lasting scale k (test for a window left scaled)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        UIView *st = q.count == 2 ? DMStageForBundle(q[0]) : nil; CGFloat k = [q.lastObject doubleValue];
        if (st && k > 0.1) { st.transform = CGAffineTransformMakeScale(k, k); DMLog([NSString stringWithFormat:@"[stagescale] %@ at %.2f, frame %@", q[0], k, NSStringFromCGRect(st.frame)]); }
    }
    else if ([cmd hasPrefix:@"appnote_"]) {   // appnote_<bundle>_<action>: post MacAppBridge's "<action>" notification to that app (e.g. viewtree: its windows and view frames, class names only)
        NSString *rest = [cmd substringFromIndex:8]; NSRange r = [rest rangeOfString:@"_" options:NSBackwardsSearch];
        if (r.location != NSNotFound) { DMPostAppBridgeAction([rest substringToIndex:r.location], [rest substringFromIndex:r.location + 1]); DMLog([NSString stringWithFormat:@"[appnote] %@", rest]); }
    }
    else if ([cmd hasPrefix:@"tintof_"]) {   // tintof_<bundle>: the accent colour that app published for its resize grips (read-only)
        NSString *b = [cmd substringFromIndex:7]; uint32_t hash = 2166136261u;
        for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[80]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.tint.%08x", hash);
        int t = 0; uint64_t st = 0; notify_register_check(name, &t); notify_get_state(t, &st); notify_cancel(t);
        DMLog([NSString stringWithFormat:@"[tintof] %@: valid %d rgba %llu %llu %llu %llu", b, (int)((st >> 32) & 1), (st >> 24) & 0xff, (st >> 16) & 0xff, (st >> 8) & 0xff, st & 0xff]);
    }
    else if ([cmd hasPrefix:@"stagetf_"]) {   // stagetf_<bundle>: a window's live transform, bounds, centre, frame and presentation (read-only)
        UIView *st = DMStageForBundle([cmd substringFromIndex:8]);
        CALayer *pl = st.layer.presentationLayer;
        CGAffineTransform t = st.transform;
        DMLog([NSString stringWithFormat:@"[stagetf] %@: transform [%.3f %.3f %.3f %.3f %.1f %.1f] bounds %@ center %@ frame %@ presentation %@ zooming %d", [cmd substringFromIndex:8], t.a, t.b, t.c, t.d, t.tx, t.ty, NSStringFromCGRect(st.bounds), NSStringFromCGPoint(st.center), NSStringFromCGRect(st.frame), pl ? NSStringFromCGRect(pl.frame) : @"-", st ? DMStageStillZooming(st) : -1]);
    }
    else if ([cmd hasPrefix:@"stormtest_"]) {   // stormtest_<bundle>: send that app's scene its own current settings 30 times without a transition (storm brake test)
        NSString *bundle = [cmd substringFromIndex:10]; id scene = nil;
        for (NSString *sid in gSceneByID) if ([sid containsString:bundle]) { scene = ((DMWeakScene *)gSceneByID[sid]).scene; if (scene) break; }
        id cur = nil; @try { cur = [scene valueForKey:@"settings"]; } @catch (id e) {}
        id m = [cur respondsToSelector:@selector(mutableCopy)] ? [cur mutableCopy] : nil;
        SEL up = NSSelectorFromString(@"updateSettings:withTransitionContext:");
        DMLog([NSString stringWithFormat:@"[stormtest] %@: scene %p, settings %@, copy equal %d", bundle, scene, NSStringFromClass([cur class]), m ? [[m copy] isEqual:m] : -1]);
        if (m && [scene respondsToSelector:up]) for (int i = 0; i < 30; i++) ((void (*)(id, SEL, id, id))objc_msgSend)(scene, up, [m mutableCopy], nil);
        DMLog([NSString stringWithFormat:@"[stormtest] %@: 30 sent", bundle]);
    }
    else if ([cmd hasPrefix:@"symbolize_"]) {   // symbolize_<hex>_<hex>...: name the Objective-C method each code address is in (nearest method start in its image) -- read-only
        for (NSString *hex in [[cmd substringFromIndex:10] componentsSeparatedByString:@"_"]) DMSymbolize(strtoull(hex.UTF8String, NULL, 16));
    }
    else if ([cmd hasPrefix:@"ctxtrace_"]) DMCtxTraceFor([[cmd substringFromIndex:9] doubleValue]);   // ctxtrace_<s>: for <s> seconds, every write of a launch's transition context (activating window, roles, requests) with the context's address -- read-only
    else if ([cmd hasPrefix:@"blscan_"]) {   // blscan_<image name suffix>_<hex offset>: every b / bl in that image's code to that offset (an objc_msgSend$<selector> stub, a function),
        // each named by the method it is in (as symbolize_) -- who calls a method, for reading a disassembly; read-only
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        if (q.count < 2) return;
        const struct mach_header_64 *mh = NULL;
        for (uint32_t i = 0; i < _dyld_image_count() && !mh; i++) {
            const char *n = _dyld_get_image_name(i);
            if (n && [[NSString stringWithUTF8String:n] hasSuffix:[@"/" stringByAppendingString:q[0]]]) mh = (const struct mach_header_64 *)_dyld_get_image_header(i);
        }
        if (!mh || mh->magic != MH_MAGIC_64) { DMLog(@"[blscan] image not found"); return; }
        const uint32_t *text = NULL; unsigned long size = 0;
        const struct load_command *lc = (const struct load_command *)(mh + 1);
        for (uint32_t i = 0; i < mh->ncmds && !text; i++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize)) {
            if (lc->cmd != LC_SEGMENT_64 || strcmp(((const struct segment_command_64 *)lc)->segname, "__TEXT")) continue;
            const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
            const struct section_64 *sec = (const struct section_64 *)(seg + 1);
            for (uint32_t j = 0; j < seg->nsects; j++) if (!strcmp(sec[j].sectname, "__text")) { text = (const uint32_t *)((uintptr_t)mh + (uintptr_t)(sec[j].addr - seg->vmaddr)); size = (unsigned long)sec[j].size; }
        }
        uintptr_t target = (uintptr_t)mh + (uintptr_t)strtoull([q[1] UTF8String], NULL, 16);
        int hits = 0;
        for (unsigned long i = 0; text && i < size / 4 && hits < 60; i++) {
            uint32_t ins = text[i];
            if ((ins & 0x7C000000) != 0x14000000) continue;   // (b / bl)
            int64_t imm = ins & 0x3FFFFFF; if (imm & (1 << 25)) imm -= (1 << 26);
            uintptr_t pc = (uintptr_t)&text[i];
            if (pc + (uintptr_t)(imm * 4) != target) continue;
            hits++;
            DMLog([NSString stringWithFormat:@"[blscan] %s at 0x%lx", (ins & 0x80000000) ? "bl" : "b", (unsigned long)(pc - (uintptr_t)mh)]);
            DMSymbolize(pc);
        }
        DMLog([NSString stringWithFormat:@"[blscan] %d call(s) of 0x%@ found (code %lu bytes)", hits, q[1], size]);
    }
    else if ([cmd hasPrefix:@"methodhunt_"]) {   // methodhunt_<Class>_<keyword>: the methods (instance and class) of a class and its superclasses whose name contains the keyword
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        Class c = q.count >= 2 ? objc_getClass([q[0] UTF8String]) : Nil;
        NSString *kw = q.count >= 2 ? [q[1] lowercaseString] : @"";
        if (!c) DMLog([NSString stringWithFormat:@"[methods] class %@ not found", q.firstObject]);
        for (Class k = c; k; k = class_getSuperclass(k)) {
            for (int meta = 0; meta < 2; meta++) {
                unsigned n = 0; Method *l = class_copyMethodList(meta ? object_getClass(k) : k, &n);
                for (unsigned i = 0; i < n; i++) {
                    NSString *name = NSStringFromSelector(method_getName(l[i]));
                    if ([[name lowercaseString] containsString:kw]) DMLog([NSString stringWithFormat:@"[methods] %@ %@[%@ %@]", NSStringFromClass(c), meta ? @"+" : @"-", NSStringFromClass(k), name]);
                }
                free(l);
            }
        }
        DMLog(@"[methods] done");
    }
    else if ([cmd hasPrefix:@"classhunt_"]) {   // classhunt_<keyword>: every view whose class name contains it
        NSString *kw = [cmd substringFromIndex:10];
        for (UIWindow *w in DMAllWindows()) DMFindByClass(w, kw, 0, w);
        DMLog([NSString stringWithFormat:@"[class] search for \"%@\" done", kw]);
    }
    else if ([cmd hasPrefix:@"cover_"]) {   // cover_<0|1>: pull the Cover Sheet down / put it away
        BOOL up = [[cmd substringFromIndex:6] boolValue];
        id mgr = DMSBManager("SBCoverSheetPresentationManager");
        SEL sel = NSSelectorFromString(@"setCoverSheetPresented:animated:withCompletion:");
        DMLog([NSString stringWithFormat:@"[debug] cover sheet %d: manager %@ responds %d", up, mgr, [mgr respondsToSelector:sel]]);
        if ([mgr respondsToSelector:sel]) ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(mgr, sel, up, YES, nil);
    }
    else if ([cmd hasPrefix:@"itap_"]) {   // itap_<bundle id>: what tapping that app's icon does (Aerial's toggle hooks -[SBIconView _handleTap])
        NSString *bid = [cmd substringFromIndex:5];
        id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
        id icon = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(ic, @"model"), NSSelectorFromString(@"expectedIconForDisplayIdentifier:"), bid);
        id iv = nil;
        for (UIWindow *w in DMAllWindows()) if (!iv) iv = DMFindIconView(w, bid);
        DMLog([NSString stringWithFormat:@"[debug] itap %@: icon %@ view %@ toggle %d", bid, icon, iv, DMAerialToggleOn()]);
        if (DMTestFlag("/tmp/macstatusbar-hunt"))
            for (NSNumber *ms in @[@200, @450, @700, @950, @1200]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms.intValue * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMWhiteHuntAll([NSString stringWithFormat:@"%d ms after the tap", ms.intValue]); });
        if ([iv respondsToSelector:NSSelectorFromString(@"_handleTap")]) ((void (*)(id, SEL))objc_msgSend)(iv, NSSelectorFromString(@"_handleTap"));
    }
    else if ([cmd hasPrefix:@"fsonly_"]) DMLog([NSString stringWithFormat:@"[fullscreenonly] %@: %@ (engine %d, Stage Manager engine %d)", [cmd substringFromIndex:7], DMAppNeedsFullScreen([cmd substringFromIndex:7]) ? @"full screen only" : @"may be a window", (int)DMActiveEngine(), DMSMEngine()]);   // fsonly_<bundle id>: the full-screen-only rule's answer (debug)
    else if ([cmd hasPrefix:@"fsapp_"]) DMOpenAppFullScreen([cmd substringFromIndex:6]);   // fsapp_<bundle id>: the app full screen the way its window's green light does it, on every engine (debug)
    else if ([cmd hasPrefix:@"awindow_"]) {   // awindow_<bundle id>: our menus' windowed launch
        NSString *bid = [cmd substringFromIndex:8];
        BOOL opened;
        if (DMActiveEngine() == DMEngineMilkyWay) { DMLaunchAsWindow(bid); opened = YES; } else opened = DMWindowedLaunch(bid);
        DMLog([NSString stringWithFormat:@"[debug] awindow %@ -> %d", bid, opened]);
    }
    else if ([cmd isEqualToString:@"tapicon"]) {   // what tapping the Settings icon on the Home Screen calls
        id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
        id model = DMCall(ic, @"model");
        id icon = ((id (*)(id, SEL, id))objc_msgSend)(model, NSSelectorFromString(@"expectedIconForDisplayIdentifier:"), @"com.apple.Preferences");
        DMLog([NSString stringWithFormat:@"[debug] tapicon: icon %@", icon]);
        if (icon) ((void (*)(id, SEL, id, id))objc_msgSend)(icon, NSSelectorFromString(@"launchFromLocation:context:"), @"SBIconLocationRoot", nil);
    }
    else if ([cmd isEqualToString:@"closewindows"]) {
        UIWindow *layer = DMMilkyWayLayer();
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in [layer.subviews copy]) if (viewClass && [v isKindOfClass:viewClass]) [(AXWindowView *)v closeButtonAction:nil];
        DMLog(@"[debug] closed all MilkyWay windows");
        if (DMActiveEngine() == DMEngineAerial) for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length) { DMAerialClose(b); DMLog([NSString stringWithFormat:@"[debug] closed the Aerial window %@", b]); } }
    }
    else if ([cmd isEqualToString:@"togglewindows"]) DMToggleWindowsForward();
    else if ([cmd hasPrefix:@"surface_"]) DMLog([NSString stringWithFormat:@"[debug] surface %@: %d", [cmd substringFromIndex:8], DMSurfaceWindowForApp([cmd substringFromIndex:8])]);   // surface_<bundle>: what launching an app with a window does (un-minimize, bring forward)
    else if ([cmd hasPrefix:@"setwindowedlaunch_"]) {   // setwindowedlaunch_0 / setwindowedlaunch_1: for testing full-screen-launch repros without hunting through menus
        NSString *v = [cmd substringFromIndex:18];
        DMSetWindowedLaunch([v boolValue]);
        DMLog([NSString stringWithFormat:@"[debug] windowed launch set to %@", v]);
    }
    else if ([cmd hasPrefix:@"smcheck_"]) {   // smcheck_<none|selector|encoding|optional|hook|layout16|layout17>: the engine's self-check run again with that simulated difference (layoutNN: that layout engine's table; optional: -appLayoutByRemovingItemInLayoutRole: missing, as on 16.2-16.3) -- read-only, nothing changes
        NSString *sim = [cmd substringFromIndex:8];
        NSUInteger checked = 0;
        NSArray *opt = nil, *off = nil; NSDictionary *vars = nil; double sizedT = 0;   // (optional rows and variants: reported, never recorded -- smcheck_optional shows the iPadOS 16.2-16.3 case)
        NSArray *bad = DMSMCheckAPIFull([sim isEqualToString:@"none"] ? nil : sim, &checked, &opt, &off, NULL, &vars, &sizedT);
        NSArray *hooks = DMSMHooksNotInstalled(DMSMHookedIMPs(), [sim isEqualToString:@"hook"]);   // (the current IMPs against themselves: every hook "not installed" -- shows the comparison works)
        int gen = [sim hasPrefix:@"layout"] ? DMSMLayoutGenFor(sim) : DMSMLayoutGen();
        DMLog([NSString stringWithFormat:@"[smcheck] (trigger, simulating %@; layout engine table %@, the running engine's: %@) API: %lu checked, %lu different: %@ | optional not here: %@, features off: %@ | another iPadOS's way: %@ | hooks compared with themselves: %lu of %lu flagged", sim, DMSMLayoutName(gen), DMSMLayoutName(DMSMLayoutGen()), (unsigned long)checked,
               (unsigned long)bad.count, [bad componentsJoinedByString:@"; "], [opt componentsJoinedByString:@"; "] ?: @"", [off componentsJoinedByString:@"; "] ?: @"", [DMSMOtherWays(vars) componentsJoinedByString:@"; "] ?: @"", (unsigned long)hooks.count, (unsigned long)DMSMHookedIMPs().count]);
    }
    else if ([cmd hasPrefix:@"sbsettings_"]) DMOpenStatusBarSettings((uint32_t)[[cmd substringFromIndex:11] intValue]);   // sbsettings_<0|1|2|3>: Settings on our Status Bar page / Go apps / the Window Engine picker / the Windows & Multitasking page
    else if ([cmd hasPrefix:@"appform_"]) {   // appform_<bundle>: how that app shows now on the running engine -- a window (where) or full screen -- and what is in front (read-only)
        NSString *b = [cmd substringFromIndex:8], *form = @"no window";
        DMEngine e = DMActiveEngine();
        if (DMSMEngine()) {
            id attrs = nil; id item = DMSMItemFor(DMSMStageOf(b), b, &attrs);
            NSString *fk = DMSMFrontWindowKey(), *fs = DMSMFullScreenKey();
            if (item && attrs) form = [NSString stringWithFormat:@"Stage Manager %@, %@%@", DMSMAttrsFullScreen(attrs) ? @"FULL SCREEN" : @"WINDOW",
                                       fk && [DMSMKeyBundle(fk) isEqualToString:b] ? @"the front window" : [NSString stringWithFormat:@"not the front window (front %@)", DMSMKeyText(fk)],
                                       fs && [DMSMKeyBundle(fs) isEqualToString:b] ? @", the stage's full-screen window" : @""];
            else form = @"no Stage Manager window";
        } else if (e == DMEngineAerial || e == DMEngineZetsu) {
            UIView *st = DMStageForBundle(b);
            if (st) form = [NSString stringWithFormat:@"%@ WINDOW %@%@", e == DMEngineAerial ? @"Aerial" : @"Zetsu", NSStringFromCGRect([st convertRect:st.bounds toView:nil]), DMStageMinimized(st) ? @" (minimized)" : @""];
        } else if (e == DMEngineMilkyWay) {
            UIView *mw = DMFindMilkyWayWindow(b);
            if (mw) form = [NSString stringWithFormat:@"MilkyWay WINDOW %@", NSStringFromCGRect(mw.frame)];
        }
        NSString *front = [DMFrontApp() bundleIdentifier];
        DMLog([NSString stringWithFormat:@"[appform] %@: %@%@; front app %@, active app %@, windows in front %d, Finder active %d, Open Apps as Windows %d", b, form,
               !DMSMEngine() && [form isEqualToString:@"no window"] && [front isEqualToString:b] ? @" (FULL SCREEN, the front app)" : @"",
               front ?: @"none", [DMActiveApp() bundleIdentifier] ?: @"none", DMWindowsInFront(), DMNativeActiveApp() != nil, DMWindowedLaunchOn()]);
    }
    else if ([cmd hasPrefix:@"opennorm_"]) DMOpenApp([cmd substringFromIndex:9]);   // opennorm_<bundle>: the normal open path (unlike iconlaunch_, which bypasses windowed-launch entirely)
    else if ([cmd isEqualToString:@"dockclasses"]) {   // every registered class with "Dock" in its name, and its methods matching keywords relevant to keeping it visible/forward
        NSMutableString *out = [NSMutableString stringWithString:@"dock classes:"];
        int numClasses = objc_getClassList(NULL, 0);
        Class *classes = (Class *)malloc(sizeof(Class) * (unsigned long)numClasses);
        numClasses = objc_getClassList(classes, numClasses);
        NSArray<NSString *> *keywords = @[@"visible", @"show", @"hide", @"present", @"keep", @"assertion", @"interaction", @"dismiss", @"autohide", @"reveal", @"forward", @"raise"];
        for (int i = 0; i < numClasses; i++) {
            NSString *name = NSStringFromClass(classes[i]);
            if ([name rangeOfString:@"dock" options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
            [out appendFormat:@"\n%@:", name];
            for (int meta = 0; meta < 2; meta++) {
                unsigned n = 0; Method *l = class_copyMethodList(meta ? object_getClass(classes[i]) : classes[i], &n);
                for (unsigned m = 0; m < n; m++) {
                    NSString *sel = NSStringFromSelector(method_getName(l[m]));
                    for (NSString *kw in keywords) if ([sel rangeOfString:kw options:NSCaseInsensitiveSearch].location != NSNotFound) { [out appendFormat:@"\n  %@%@", meta ? @"+" : @"-", sel]; break; }
                }
                free(l);
            }
        }
        free(classes);
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"classearch_"]) {   // classearch_<keyword>: every registered class whose NAME contains <keyword>, with its ivars — read-only, instantiates nothing, safe to reuse for any future search
        NSString *keyword = [cmd substringFromIndex:11];
        NSMutableString *out = [NSMutableString stringWithFormat:@"classes matching \"%@\":", keyword];
        int numClasses = objc_getClassList(NULL, 0);
        Class *classes = (Class *)malloc(sizeof(Class) * (unsigned long)numClasses);
        numClasses = objc_getClassList(classes, numClasses);
        for (int i = 0; i < numClasses; i++) {
            NSString *name = NSStringFromClass(classes[i]);
            if ([name rangeOfString:keyword options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
            [out appendFormat:@"\n%@ (superclass %@)", name, NSStringFromClass(class_getSuperclass(classes[i])) ?: @"?"];
            unsigned n = 0; Ivar *ivars = class_copyIvarList(classes[i], &n);
            for (unsigned m = 0; m < n; m++) [out appendFormat:@"\n  ivar %s (%s)", ivar_getName(ivars[m]), ivar_getTypeEncoding(ivars[m])];
            free(ivars);
        }
        free(classes);
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"smcorners"]) DMSMLogCorners();   // smcorners: each Stage Manager window card's corner state -- read-only
    else if ([cmd hasPrefix:@"smforward_"]) DMSMWindowsForward([[cmd substringFromIndex:10] boolValue]);   // smforward_1: Bring All to Front, _0: Send All to Back (test)
    else if ([cmd hasPrefix:@"openwin_"]) DMSetWindowedLaunch([[cmd substringFromIndex:8] boolValue]);   // openwin_0/1: Open Apps as Windows (test)
    else if ([cmd isEqualToString:@"smdisplays"]) {   // smdisplays: each screen's display configuration / identity, and each recent stage's display (read-only)
        for (UIScreen *sc in [UIScreen screens]) {
            id cfg = [sc respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(sc, @"displayConfiguration") : nil;
            DMLog([NSString stringWithFormat:@"[smdisplays] screen %@ %@: configuration %@ identity %@", sc, NSStringFromCGRect(sc.bounds), [cfg class], cfg ? DMCall(cfg, @"identity") : nil]);
        }
        for (id al in DMCall(DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance"), @"recentAppLayouts")) {
            NSMutableArray *bs = [NSMutableArray array];
            for (id it in DMCall(al, @"itemsToLayoutAttributesMap")) [bs addObject:DMCall(it, @"bundleIdentifier") ?: @"?"];
            DMLog([NSString stringWithFormat:@"[smdisplays] stage %@ ordinal %ld identity %@", [bs componentsJoinedByString:@","], ((long (*)(id, SEL))objc_msgSend)(al, NSSelectorFromString(@"preferredDisplayOrdinal")), DMCall(al, @"preferredDisplayIdentity")]);
        }
    }
    else if ([cmd hasPrefix:@"smfull_"]) DMSMSetFullScreenInStage(DMSMDebugKey([cmd substringFromIndex:7]), YES);   // smfull_<bundle>: that window full screen inside its stage (test)
    else if ([cmd hasPrefix:@"dockslide_"]) DMSlideStart([[cmd substringFromIndex:10] doubleValue]);   // dockslide_<seconds>: the Dock as drawn, frame by frame (264b, read only)
    else if ([cmd isEqualToString:@"dockslidehooks"]) DMSlideInstallHooks();   // dockslidehooks: log the Dock getters' answers and the app transitions' Dock decisions during a trace (264b)
    else if ([cmd isEqualToString:@"orientnow"]) { int8_t a1, b1, c1, d1; DMSlideOrients(&a1, &b1, &c1, &d1); DMLog([NSString stringWithFormat:@"[orientnow] SpringBoard active %d, for the device's orientation %d (ignoring style %d), UIDevice %d;%@", a1, b1, c1, d1, DMSlideRotationState()]); }   // orientnow: SpringBoard's active orientation, the one for the device's, UIDevice's, and its rotation state (264b, read only)
    else if ([cmd hasPrefix:@"sbdevchanged_"]) {   // sbdevchanged_<n>: -[SpringBoard _deviceOrientationChanged:n], the handler a new reading of the sensor reaches (264b; changes state)
        long n = [[cmd substringFromIndex:13] integerValue];
        id app = [UIApplication sharedApplication];
        SEL sel = NSSelectorFromString(@"_deviceOrientationChanged:");
        Method m = app ? class_getInstanceMethod(object_getClass(app), sel) : NULL;
        char at[8] = {0};
        if (m) method_getArgumentType(m, 2, at, sizeof at);
        BOOL ok = m && method_getNumberOfArguments(m) == 3 && (at[0] == 'q' || at[0] == 'Q') && n >= 1 && n <= 6;
        if (ok) ((void (*)(id, SEL, long long))objc_msgSend)(app, sel, (long long)n);
        int8_t a1, b1, c1, d1; DMSlideOrients(&a1, &b1, &c1, &d1);
        DMLog([NSString stringWithFormat:@"[sbdevchanged] %ld sent %d; now SpringBoard active %d, for the device's orientation %d, UIDevice %d", n, ok, a1, b1, d1]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            int8_t a2, b2, c2, d2; DMSlideOrients(&a2, &b2, &c2, &d2);
            DMLog([NSString stringWithFormat:@"[sbdevchanged] 1.5 s later: SpringBoard active %d, for the device's orientation %d, UIDevice %d", a2, b2, d2]);
        });
    }
    else if ([cmd hasPrefix:@"selhunt_"]) {   // selhunt_<keyword>: every method (instance and class) of every class in SpringBoard.framework whose name contains <keyword> -- read-only
        NSString *kw = [cmd substringFromIndex:8];
        NSMutableString *out = [NSMutableString stringWithFormat:@"[selhunt] %@:", kw];
        unsigned nc = 0;
        const char **names = objc_copyClassNamesForImage("/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", &nc);
        for (unsigned i = 0; i < nc; i++) {
            Class c = objc_getClass(names[i]);
            for (int meta = 0; meta < 2 && c; meta++) {
                Class k = meta ? object_getClass((id)c) : c;
                unsigned nm = 0; Method *ms = class_copyMethodList(k, &nm);
                for (unsigned j = 0; j < nm; j++) {
                    NSString *sel = NSStringFromSelector(method_getName(ms[j]));
                    if ([sel rangeOfString:kw options:NSCaseInsensitiveSearch].location != NSNotFound) [out appendFormat:@"\n  %c[%s %@]", meta ? '+' : '-', names[i], sel];
                }
                free(ms);
            }
        }
        free(names);
        DMLog(out);
    }
    else if ([cmd hasPrefix:@"methsearch_"]) {   // methsearch_<ExactClassName>: every instance method of that one class (name + full type encoding) — read-only, instantiates nothing
        Class c = objc_getClass([[cmd substringFromIndex:11] UTF8String]);
        NSMutableString *out = [NSMutableString stringWithFormat:@"methods of %@:", [cmd substringFromIndex:11]];
        if (!c) [out appendString:@"\nclass not found"];
        else {
            unsigned n = 0; Method *l = class_copyMethodList(c, &n);
            for (unsigned m = 0; m < n; m++) [out appendFormat:@"\n  -%@  (%s)", NSStringFromSelector(method_getName(l[m])), method_getTypeEncoding(l[m])];
            free(l);
        }
        DMLog(out);
    }
    // dockassertlevels was removed: it created and immediately discarded SBFloatingDockBehaviorAssertion instances in a tight loop to probe
    // valid "atLevel" values, and one of those discards crashed SpringBoard (SIGSEGV in objc_release while draining an autorelease pool —
    // confirmed by a real crash log). A private class's init not throwing is not proof it is safe to deallocate unused; do not recreate this.
    else if ([cmd isEqualToString:@"dockassertsig"]) {   // read-only: the real type encoding of every argument of SBFloatingDockBehaviorAssertion's init, so values are not guessed blind — safe, instantiates nothing
        Class c = objc_getClass("SBFloatingDockBehaviorAssertion");
        SEL sel = NSSelectorFromString(@"initWithFloatingDockController:visibleProgress:animated:gesturePossible:atLevel:reason:withCompletion:");
        NSMutableString *out = [NSMutableString stringWithString:@"assertion init signature:"];
        if (!c || ![c instancesRespondToSelector:sel]) { DMLog(@"dockassertsig: not found"); }
        else {
            NSMethodSignature *sig = [c instanceMethodSignatureForSelector:sel];
            [out appendFormat:@"\nreturn type: %s, arg count %lu", sig.methodReturnType, (unsigned long)sig.numberOfArguments];
            for (NSUInteger i = 0; i < sig.numberOfArguments; i++) [out appendFormat:@"\n  arg %lu: %s", (unsigned long)i, [sig getArgumentTypeAtIndex:i]];
            DMLog(out);
        }
    }
    else if ([cmd isEqualToString:@"dockcontroller"]) {   // where an SBFloatingDockController instance can be reached from (ivar search from a few likely roots)
        Class target = objc_getClass("SBFloatingDockController");
        NSMutableString *out = [NSMutableString stringWithString:@"dock controller search:"];
        if (!target) { DMLog(@"dockcontroller: class not found"); }
        else {
            NSArray<NSString *> *rootClassNames = @[@"SBIconController", @"SBHomeScreenController", @"SBWorkspaceHomeScreenController", @"SBFloatingDockWindow"];
            for (NSString *rootName in rootClassNames) {
                Class rc = objc_getClass(rootName.UTF8String);
                if (!rc) { [out appendFormat:@"\n%@: class not found", rootName]; continue; }
                id root = [rc respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)rc, @selector(sharedInstance)) : nil;
                if (!root && [rootName isEqualToString:@"SBFloatingDockWindow"]) {
                    for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) { root = w; break; }
                }
                [out appendFormat:@"\n%@: root %@", rootName, root ? @"found" : @"NOT found"];
                if (!root) continue;
                // shallow ivar walk (depth 2), same idea as DockMagnification's App Library presenter search
                NSMutableArray *frontier = [NSMutableArray arrayWithObject:root];
                NSMutableSet *seen = [NSMutableSet set];
                for (int depth = 0; depth < 3 && frontier.count; depth++) {
                    NSMutableArray *next = [NSMutableArray array];
                    for (id obj in frontier) {
                        if (!obj || [seen containsObject:[NSValue valueWithNonretainedObject:obj]]) continue;
                        [seen addObject:[NSValue valueWithNonretainedObject:obj]];
                        for (Class c = [obj class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {
                            unsigned count = 0; Ivar *ivars = class_copyIvarList(c, &count);
                            for (unsigned i = 0; i < count; i++) {
                                const char *type = ivar_getTypeEncoding(ivars[i]);
                                if (!type || type[0] != '@') continue;
                                id value = object_getIvar(obj, ivars[i]);
                                if (!value) continue;
                                if ([value isKindOfClass:target]) { [out appendFormat:@"\n  -> found via %@.%s (depth %d)", NSStringFromClass([obj class]), ivar_getName(ivars[i]), depth]; }
                                else if ([NSStringFromClass([value class]) hasPrefix:@"SB"]) [next addObject:value];
                            }
                            free(ivars);
                        }
                    }
                    frontier = next;
                }
            }
        }
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"dockctrlstate"]) {   // read-only: reach the live SBFloatingDockController via SBIconController.sharedInstance._floatingDockController
        // (confirmed shortest path by the "dockcontroller" trigger above, depth 0) and log its own state getters. No alloc/init of
        // anything -- SBIconController's sharedInstance is a singleton accessor, the controller is an ivar it already owns, and every
        // method called here is a plain getter with no side effects. Sanity check before ever considering a mutating call on this object
        // (the exact class family behind both Safe Mode incidents tonight).
        Class icClass = objc_getClass("SBIconController");
        id ic = (icClass && [(id)icClass respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)((id)icClass, @selector(sharedInstance)) : nil;
        id ctrl = ic ? DMFloatingDockController() : nil;
        if (!ctrl) { DMLog(@"[dockctrl] SBFloatingDockController not reachable"); }
        else {
            BOOL presented = [ctrl respondsToSelector:@selector(isFloatingDockPresented)] ? ((BOOL (*)(id, SEL))objc_msgSend)(ctrl, @selector(isFloatingDockPresented)) : NO;
            BOOL fully = [ctrl respondsToSelector:@selector(isFloatingDockFullyPresented)] ? ((BOOL (*)(id, SEL))objc_msgSend)(ctrl, @selector(isFloatingDockFullyPresented)) : NO;
            DMLog([NSString stringWithFormat:@"[dockctrl] found %@, isFloatingDockPresented=%d isFloatingDockFullyPresented=%d, floatingDockHeight %.1f", NSStringFromClass([ctrl class]), presented, fully, DMSpringBoardDockHeight()]);
        }
    }
    else if ([cmd isEqualToString:@"dockctrlpresent"]) {   // calls -presentFloatingDockIfDismissedAnimated:completionHandler: on the SAME live controller object above --
        // a single call, not a loop, with a plain empty completion block. This does NOT alloc/init an SBFloatingDockBehaviorAssertion
        // ourselves (the thing that crashed SpringBoard twice tonight): it asks the controller to manage its own assertion internally,
        // the same internal machinery it already uses correctly for folders/library/3D-touch menus over a full-screen app.
        Class icClass = objc_getClass("SBIconController");
        id ic = (icClass && [(id)icClass respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)((id)icClass, @selector(sharedInstance)) : nil;
        id ctrl = ic ? DMFloatingDockController() : nil;
        SEL presentSel = @selector(presentFloatingDockIfDismissedAnimated:completionHandler:);
        if (!ctrl || ![ctrl respondsToSelector:presentSel]) { DMLog(@"[dockctrl] present: controller or selector not available"); }
        else {
            DMLog(@"[dockctrl] calling presentFloatingDockIfDismissedAnimated:YES completionHandler:...");
            ((void (*)(id, SEL, BOOL, id))objc_msgSend)(ctrl, presentSel, YES, ^{ DMLog(@"[dockctrl] present completion fired"); });
        }
    }
    else if ([cmd isEqualToString:@"dockctrldismiss"]) {   // counterpart: -dismissFloatingDockIfPresentedAnimated:completionHandler:, same object, same single-call pattern.
        Class icClass = objc_getClass("SBIconController");
        id ic = (icClass && [(id)icClass respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)((id)icClass, @selector(sharedInstance)) : nil;
        id ctrl = ic ? DMFloatingDockController() : nil;
        SEL dismissSel = @selector(dismissFloatingDockIfPresentedAnimated:completionHandler:);
        if (!ctrl || ![ctrl respondsToSelector:dismissSel]) { DMLog(@"[dockctrl] dismiss: controller or selector not available"); }
        else {
            DMLog(@"[dockctrl] calling dismissFloatingDockIfPresentedAnimated:YES completionHandler:...");
            ((void (*)(id, SEL, BOOL, id))objc_msgSend)(ctrl, dismissSel, YES, ^{ DMLog(@"[dockctrl] dismiss completion fired"); });
        }
    }
    else if ([cmd isEqualToString:@"kbprobe2"]) {   // kbprobe2: every keyboard layer host (engine keyboard windows, SpringBoard's), its remote keyboard scene's settings and client settings (H-3 study, read-only)
        NSMutableString *o = [NSMutableString stringWithString:@"[kbprobe2]"];
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                NSString *cn = NSStringFromClass([v class]);
                if ([cn isEqualToString:@"UIInputSetHostView"]) { [o appendFormat:@"\n %@ in %@: frame %@ in window, hidden %d alpha %.2f", cn, NSStringFromClass([w class]), NSStringFromCGRect([v.superview convertRect:v.frame toView:w]), v.hidden, v.alpha]; continue; }
                if (![cn isEqualToString:@"_UIScenePresentationView"]) continue;
                id scene = nil; @try { scene = [v valueForKey:@"scene"]; } @catch (id e) {}
                NSString *ident = [scene respondsToSelector:NSSelectorFromString(@"identifier")] ? [scene valueForKey:@"identifier"] : nil;
                if (![ident containsString:@"keyboard"]) continue;
                id st = nil, cl = nil; @try { st = [scene valueForKey:@"settings"]; cl = [scene valueForKey:@"clientSettings"]; } @catch (id e) {}
                NSString *sd = [[[st description] componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
                NSString *cd = [[[cl description] componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
                [o appendFormat:@"\n scene %@ in %@ (window hidden %d alpha %.2f, view hidden %d alpha %.2f)\n  settings %@\n  client %@", ident, NSStringFromClass([w class]), w.hidden, w.alpha, v.hidden, v.alpha,
                    sd.length > 900 ? [sd substringToIndex:900] : sd, cd.length > 1400 ? [cd substringToIndex:1400] : cd];
            }
        }
        DMLog(o);
    }
#if DEBUG   // (K-5 test triggers: debug builds only)
    else if ([cmd isEqualToString:@"k5lockonce"]) {   // K-5 test: every status bar copy lays out once with the locked look although unlocked (as one laid out in a Lock Screen moment), then the flag goes
        gDMBarForceLockedOnce = YES;
        for (UIView *fg in gCopies.allObjects) { [fg setNeedsLayout]; [fg layoutIfNeeded]; }
        gDMBarForceLockedOnce = NO;
        DMLog([NSString stringWithFormat:@"[k5] %lu status bar copies laid out locked while isUILocked %d, Cover Sheet %d", (unsigned long)gCopies.count, DMLockUp(DMSBManager("SBLockScreenManager")), DMCoverSheetShown()]);
    }
    else if ([cmd isEqualToString:@"k5bars"]) {   // K-5 test: each status bar copy on screen -- its last layout locked or not, and whether its menu titles / lights show
        NSMutableString *o = [NSMutableString stringWithFormat:@"[k5] isUILocked %d, Cover Sheet %d, barLockedNow %d:", DMLockUp(DMSBManager("SBLockScreenManager")), DMCoverSheetShown(), DMBarLockedNow()];
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.alpha < 0.01) continue;
            UIView *app = objc_getAssociatedObject(fg, kAppLabelKey), *lights = objc_getAssociatedObject(fg, kLightsKey);
            [o appendFormat:@" | %@ laid %@, app title %@, lights %@", NSStringFromClass([fg.window class]), objc_getAssociatedObject(fg, kBarLaidOutLockedKey) ?: @"-", !app ? @"none" : app.hidden ? @"hidden" : @"shown", !lights ? @"none" : lights.hidden ? @"hidden" : @"shown"];
            {   // (B69: which display, the title it shows and the front its display gives: the per-display rows of 1.8.8.2)
                SBApplication *fa = nil; NSString *fk = nil; BOOL nl = NO, nat = NO;
                int way = DMBarFrontOn(DMExternalScreenOf(fg), &fa, &fk, &nl, &nat);
                [o appendFormat:@" [%@, \"%@\", way %d, front %@, lights key %@]", DMExternalScreenOf(fg) ? @"other display" : @"iPad", [app isKindOfClass:[UILabel class]] ? ((UILabel *)app).text : @"-",
                    way, fk ? DMSMKeyText(fk) : ([fa bundleIdentifier] ?: @"none"), [lights isKindOfClass:[DMLights class]] ? (((DMLights *)lights).barKey ?: @"-") : @"-"];
            }
        }
        if (DMSMEngine())   // (B81: the display in use and the active window, the per-display rows of 1.8.8.2)
            [o appendFormat:@" | in use: %@, active window %@, held %.1f s more", DMSMIsMainIdentity(DMBarFrontInUseIdentity()) ? @"the iPad" : @"the other display", DMSMKeyText(DMSMFrontWindowKey()) ?: @"none",
                MAX(0.0, gDMInUse.holdUntil - CACurrentMediaTime())];
        DMLog(o);
    }
#endif
    else if ([cmd isEqualToString:@"dumpwindows"]) {   // every real window (not internal ones like keyboards/effects): class, level, frame, hidden, alpha — for studying what keeps the Dock forward
        NSMutableString *out = [NSMutableString stringWithString:@"windows:"];
        for (UIWindow *w in DMAllWindows()) {
            [out appendFormat:@"\n%@ level=%.1f frame=%@ hidden=%d alpha=%.2f", NSStringFromClass([w class]), w.windowLevel, NSStringFromCGRect(w.frame), w.hidden, w.alpha];
        }
        DMLog(out);
    }
    else if ([cmd isEqualToString:@"levels"]) {
        UIWindow *l = DMMilkyWayLayer();
        DMLog([NSString stringWithFormat:@"[debug] MilkyWay layer level %.1f (desired %.1f), %lu windows, pinned %d, front %@", l.windowLevel, DMDesiredWindowLevel(), (unsigned long)DMMilkyWayWindowCount(), gWindowsPinnedForward, [DMFrontApp() bundleIdentifier]]);
    }
    else if ([cmd isEqualToString:@"windowshot"]) {   // MilkyWay's window layer -> /tmp/macstatusbar-window.png
        Class c = objc_getClass("AXPassthroughWindow");
        UIWindow *w = [c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)c, @selector(sharedInstance)) : nil;
        if (w) {
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 2.0;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:w.bounds.size format:fmt];
            UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [[UIColor colorWithWhite:0.3 alpha:1] setFill]; UIRectFill(w.bounds); [w drawViewHierarchyInRect:w.bounds afterScreenUpdates:NO]; }];
            [UIImagePNGRepresentation(img) writeToFile:@"/tmp/macstatusbar-window.png" atomically:YES];
            DMLog([NSString stringWithFormat:@"[debug] window shot %@", NSStringFromCGRect(w.bounds)]);
        } else DMLog(@"[debug] no MilkyWay window layer");
    }
    else if ([cmd isEqualToString:@"screenshot"]) {   // does a screen snapshot view capture the app? -> /tmp/macstatusbar-screen.png
        UIView *snap = [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
        DMLog([NSString stringWithFormat:@"[debug] screen snapshot view %@ frame %@", NSStringFromClass([snap class]), NSStringFromCGRect(snap.frame)]);
        // LIVE-CONFIRMED BUG (2026-09-23): picking "whichever status bar copy window happens to be non-hidden first" can land on
        // SBMainSwitcherWindow (portrait bounds, rotated content) instead of the real upright UIStatusBarWindow — seen live as a
        // sideways screenshot with two MilkyWay windows open. DMStatusBarWindow() is the same explicit, correct lookup the cover
        // code already relies on for this exact reason (see its own comment): always use it here too, not a "first visible" guess.
        UIWindow *host = DMStatusBarWindow();
        if (snap && host) {
            [host addSubview:snap];
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat]; fmt.scale = 1.0;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:snap.bounds.size format:fmt];
            UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [snap drawViewHierarchyInRect:snap.bounds afterScreenUpdates:YES]; }];
            [UIImagePNGRepresentation(img) writeToFile:@"/tmp/macstatusbar-screen.png" atomically:YES];
            [snap removeFromSuperview];
            DMLog(@"[debug] screen snapshot written");
        }
    }
    else if ([cmd isEqualToString:@"red"]) DMLightAction(0);
    else if ([cmd isEqualToString:@"orange"]) DMLightAction(1);
    else if ([cmd isEqualToString:@"green"]) DMLightAction(2);
    else if ([cmd isEqualToString:@"sleep"]) DMSleep();
    else if ([cmd isEqualToString:@"screen"]) {
        SBBacklightController *bl = DMShared("SBBacklightController", @selector(sharedInstance));
        DMLog([NSString stringWithFormat:@"[debug] screenIsOn=%d", [bl respondsToSelector:@selector(screenIsOn)] ? [bl screenIsOn] : -1]);
    }
    else if ([cmd isEqualToString:@"switch"]) {   // open Finder/app menu, then switch to Edit as a hover would
        UIView *fg = nil;
        for (UIView *v in gCopies.allObjects) if (v.window && !v.window.hidden && v.bounds.size.width > 300) { fg = v; break; }
        UIButton *a = fg ? objc_getAssociatedObject(fg, kAppButtonKey) : nil, *e = fg ? objc_getAssociatedObject(fg, kEditButtonKey) : nil;
        if (a && e) { DMOpenAppMenu(a); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRemoveOverlayNow(); DMOpenMenuForButton(e); }); }
    }
}

// The frontmost app and the seconds change without the status bar laying out, so check
// four times a second and nudge every visible status bar copy when either changes.

// Debug aid (only if /tmp/macstatusbar-debug exists): save a picture of the visible status bar so the
// result can be checked without touching the iPad. Changes nothing on screen.
MSBD_INTERNAL void MSBDDebugSnapshot(void) {
    for (UIView *fg in gCopies.allObjects) {
        if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0) continue;
        BOOL hidden = NO;
        for (UIView *x = fg; x; x = x.superview) if (x.hidden || x.alpha < 0.01) { hidden = YES; break; }
        if (hidden) continue;
        UIView *bar = gOverlay ? DMHostFor(fg) : fg.superview;   // whole screen area while a menu is open
        UIColor *tc = [(UILabel *)objc_getAssociatedObject(fg, kLogoKey) textColor];
        CGFloat r = 1, g = 1, b = 1;
        [tc getRed:&r green:&g blue:&b alpha:NULL];
        UIColor *bg = (0.299 * r + 0.587 * g + 0.114 * b > 0.5) ? [UIColor colorWithWhite:0.15 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
        fmt.scale = gOverlay ? 2.0 : 3.0;
        UIGraphicsImageRenderer *rend = [[UIGraphicsImageRenderer alloc] initWithSize:bar.bounds.size format:fmt];
        UIImage *img = [rend imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [bg setFill];
            UIRectFill(bar.bounds);
            if (![bar drawViewHierarchyInRect:bar.bounds afterScreenUpdates:NO]) [bar.layer renderInContext:ctx.CGContext];
        }];
        [UIImagePNGRepresentation(img) writeToFile:@"/tmp/macstatusbar-bar.png" atomically:YES];
        return;
    }
}



// While /tmp/macstatusbar-watch exists: log each status bar copy's visibility whenever it changes.
MSBD_INTERNAL void MSBDDebugWatchState(void) {
    static NSMapTable *last = nil;
    if (!last) last = [NSMapTable weakToStrongObjectsMapTable];
    id cc = DMControlCenterController();
    NSMutableString *ccwin = [NSMutableString string];
    for (UIWindow *w in DMAllWindows()) {
        NSString *n = NSStringFromClass([w class]);
        if ([n containsString:@"ControlCenter"] || [n containsString:@"CCUI"]) [ccwin appendFormat:@" %@(h%d a%.2f)", n, w.hidden, w.alpha];
    }
    NSString *ccState = [NSString stringWithFormat:@"cc[presented=%@ visible=%@ animating=%@]%@",
        DMBoolStr(cc, @"isPresented"), DMBoolStr(cc, @"isVisible"), DMBoolStr(cc, @"isTransitioning"), ccwin];
    for (UIView *fg in gCopies.allObjects) {
        if (!fg.window) continue;
        UIView *container = DMLeadingContainer(fg);
        UIView *timeL = container ? DMFirstStringView(container) : nil;
        UIView *dateL = container ? DMDateStringView(container) : nil;
        UILabel *appL = objc_getAssociatedObject(fg, kAppLabelKey);
        UIView *bar = fg.superview, *modern = bar.superview;
        NSMutableString *strs = [NSMutableString string];
        for (UIView *s in container.subviews)
            if ([s isKindOfClass:DMSBClass("_UIStatusBarStringView")])
                [strs appendFormat:@"%@[\"%@\" a%.2f h%d x%.0f w%.0f]", s == timeL ? @"T" : (s == dateL ? @"D" : @"?"),
                 [(UILabel *)s text], s.alpha, s.hidden, s.center.x, s.bounds.size.width];
        NSString *sig = [NSString stringWithFormat:@"strs{%@} %@ win(h%d a%.2f) fgW=%.0f fgA=%.2f/h%d barA=%.2f/h%d modernA=%.2f/h%d date(a%.2f h%d \"%@\") proxy(h%d \"%@\") app(h%d \"%@\")",
            strs, NSStringFromClass([fg.window class]), fg.window.hidden, fg.window.alpha, fg.bounds.size.width, fg.alpha, fg.hidden,
            bar.alpha, bar.hidden, modern.alpha, modern.hidden,
            dateL.alpha, dateL.hidden, [(UILabel *)dateL text],
            ((UILabel *)objc_getAssociatedObject(fg, kDateProxyKey)).hidden, ((UILabel *)objc_getAssociatedObject(fg, kDateProxyKey)).text,
            appL.hidden, appL.text];
        NSString *old = [last objectForKey:fg];
        NSString *full = [ccState stringByAppendingString:sig];
        if (![full isEqualToString:old]) {
            [last setObject:full forKey:fg];
            DMLog([NSString stringWithFormat:@"[watch] %p %@ %@", fg, ccState, sig]);
        }
    }
}


// While /tmp/macstatusbar-flash exists: every screen frame, log any change in what is really on screen
// for the date, our stand-in date and the app name (animated values, not the model ones).
static NSString *DMColorHex(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, al = 0;
    if (!c || ![c getRed:&r green:&g blue:&b alpha:&al]) { CGFloat w = 0; if (c && [c getWhite:&w alpha:&al]) r = g = b = w; else return @"-"; }
    return [NSString stringWithFormat:@"%02x%02x%02x", (int)(r * 255), (int)(g * 255), (int)(b * 255)];
}
static NSString *DMFlashDescribe(UIView *v, BOOL withText) {
    if (!v) return @"none";
    CGRect r = [v convertRect:v.bounds toView:nil];
    NSString *color = [v respondsToSelector:@selector(textColor)] ? DMColorHex([(UILabel *)v textColor]) : @"-";
    return [NSString stringWithFormat:@"a%.2f c%@ x%.0f y%.0f%@", DMEffectiveAlpha(v), color, r.origin.x, r.origin.y,
            withText ? [NSString stringWithFormat:@" \"%@\"", [(UILabel *)v text]] : @""];
}
@interface DMFlashRecorder : NSObject
- (void)frame:(CADisplayLink *)link;
@end
static CADisplayLink *gFlashLink = nil;
static NSMapTable *gFlashLast = nil;
@implementation DMFlashRecorder
- (void)frame:(CADisplayLink *)link {
    if (!gFlashLast) gFlashLast = [NSMapTable weakToStrongObjectsMapTable];
    for (UIView *fg in gCopies.allObjects) {
        if (!fg.window || fg.window.hidden || DMEffectiveAlpha(fg) < 0.02) { [gFlashLast removeObjectForKey:fg]; continue; }
        UIView *container = DMLeadingContainer(fg);
        UIView *timeL = container ? DMFirstStringView(container) : nil;
        UIView *dateL = container ? DMDateStringView(container) : nil;
        UIView *proxy = objc_getAssociatedObject(fg, kDateProxyKey);
        UIView *appL = objc_getAssociatedObject(fg, kAppLabelKey);
        CGFloat dateVis = MAX(dateL ? DMEffectiveAlpha(dateL) : 0.0, (proxy && DMEffectiveAlpha(proxy) > 0) ? DMEffectiveAlpha(proxy) : 0.0);
        NSString *sig = [NSString stringWithFormat:@"%@ | DATEVIS=%.2f | date[%@] | proxy[%@] | time[%@] | app[%@]",
            NSStringFromClass([fg.window class]), dateVis, DMFlashDescribe(dateL, YES), DMFlashDescribe(proxy, NO),
            DMFlashDescribe(timeL, NO), DMFlashDescribe(appL, YES)];
        if ([sig isEqualToString:[gFlashLast objectForKey:fg]]) continue;
        [gFlashLast setObject:sig forKey:fg];
        DMLog([NSString stringWithFormat:@"[frame %.3f] %p %@", link.timestamp, fg, sig]);
    }
}
@end
MSBD_INTERNAL void MSBDDebugUpdateFlashRecorder(void) {
    BOOL want = DMTestFlag("/tmp/macstatusbar-flash");
    if (want && !gFlashLink) {
        gFlashLink = [CADisplayLink displayLinkWithTarget:[DMFlashRecorder new] selector:@selector(frame:)];
        [gFlashLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        DMLog(@"[flash] recorder started");
    } else if (!want && gFlashLink) {
        [gFlashLink invalidate];
        gFlashLink = nil;
        DMLog(@"[flash] recorder stopped");
    }
}

// ---- R5_polloff ----
MSBD_INTERNAL void MSBDDebugPollWhileOff(void) {
    static BOOL polling = NO; if (polling) return; polling = YES;
    __block void (^poll)(void);
    poll = ^{
        if (!gDMScreenOff || !DMTestFlag("/tmp/macstatusbar-debug")) { polling = NO; poll = nil; return; }
        DMCheckTrigger();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
    };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
}

// ---- R6_killscene ----
// Debug (trigger scenecreate_<n>): which code creates the next n FrontBoard scenes -- the images on the call stack (read-only; logs only).
// The hooks are installed in debug builds only (DMContextMenusInit).
static void DMLogSceneCreator(NSString *what) {
    if (gSceneCreateLogs <= 0) return;
    gSceneCreateLogs--;
    NSMutableArray *imgs = [NSMutableArray array];
    NSArray<NSNumber *> *addrs = [NSThread callStackReturnAddresses];
    for (NSUInteger i = 1; i < addrs.count && imgs.count < 16; i++) {
        Dl_info di; if (!dladdr((void *)addrs[i].unsignedLongValue, &di) || !di.dli_fname) continue;
        const char *sl = strrchr(di.dli_fname, '/'); NSString *n = [NSString stringWithUTF8String:sl ? sl + 1 : di.dli_fname];
        if (di.dli_sname) n = [n stringByAppendingFormat:@"(%s)", di.dli_sname];
        if (![imgs.lastObject isEqual:n]) [imgs addObject:n];
    }
    DMLog([NSString stringWithFormat:@"[scenecreate] %@ <- %@", what, [imgs componentsJoinedByString:@" < "]]);
}
// Debug (/tmp/msb-killtrace at the start): every termination SpringBoard asks for -- the switcher's own kill, ours, FrontBoard's -- with its reason,
// report flag, description and the images on the call stack, to compare the App Switcher's swipe-up kill with our close paths (read-only).
static NSString *DMKillTraceStack(void) {
    NSMutableArray *imgs = [NSMutableArray array];
    NSArray<NSNumber *> *addrs = [NSThread callStackReturnAddresses];
    for (NSUInteger i = 2; i < addrs.count && imgs.count < 14; i++) {
        Dl_info di; if (!dladdr((void *)addrs[i].unsignedLongValue, &di) || !di.dli_fname) continue;
        const char *sl = strrchr(di.dli_fname, '/'); NSString *n = [NSString stringWithUTF8String:sl ? sl + 1 : di.dli_fname];
        if (di.dli_sname) n = [n stringByAppendingFormat:@"(%s)", di.dli_sname];
        if (![imgs.lastObject isEqual:n]) [imgs addObject:n];
    }
    return [imgs componentsJoinedByString:@" < "];
}
%group KillTraceDebug
%hook SBMainSwitcherControllerCoordinator
- (void)switcherContentController:(id)c deletedDisplayItem:(id)item inAppLayout:(id)layout forReason:(long long)reason {
    DMLog([NSString stringWithFormat:@"[killtrace] switcher deleted %@ for reason %lld", DMCall(item, @"bundleIdentifier") ?: item, reason]);
    %orig;
}
%end
%hook SBFluidSwitcherViewController
- (void)killContainer:(id)container forReason:(long long)reason {
    DMLog([NSString stringWithFormat:@"[killtrace] switcher killContainer for reason %lld", reason]);
    %orig;
}
%end
%hook FBApplicationProcess
- (void)killForReason:(long long)reason andReport:(BOOL)report withDescription:(id)desc completion:(id)completion {
    DMLog([NSString stringWithFormat:@"[killtrace] FBApplicationProcess %@ killForReason %lld report %d description \"%@\" <- %@", DMCall(self, @"bundleIdentifier"), reason, report, desc, DMKillTraceStack()]);
    %orig;
}
- (void)killForReason:(long long)reason andReport:(BOOL)report withDescription:(id)desc {
    DMLog([NSString stringWithFormat:@"[killtrace] FBApplicationProcess %@ killForReason %lld report %d description \"%@\" (no completion) <- %@", DMCall(self, @"bundleIdentifier"), reason, report, desc, DMKillTraceStack()]);
    %orig;
}
%end
%hook FBProcess
- (void)_terminateWithRequest:(id)request completion:(id)completion {
    DMLog([NSString stringWithFormat:@"[killtrace] FBProcess %@ terminate request %@", DMCall(self, @"bundleIdentifier"), [[request description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
    %orig;
}
%end
%hookf(void, BKSTerminateApplicationForReasonAndReportWithDescription, NSString *bundleID, int reasonID, bool report, NSString *description) {
    DMLog([NSString stringWithFormat:@"[killtrace] BKSTerminate %@ reason %d report %d description \"%@\" <- %@", bundleID, reasonID, report, description, DMKillTraceStack()]);
    %orig;
}
%end
%group SceneCreateDebug
%hook FBSceneManager
- (id)createSceneWithDefinition:(id)d initialParameters:(id)p {
    id r = %orig;
    DMLogSceneCreator(DMCall(r, @"identifier"));
    return r;
}
- (id)createSceneWithIdentifier:(id)i parameters:(id)p clientProvider:(id)c transitionContext:(id)t {
    id r = %orig;
    DMLogSceneCreator(i);
    return r;
}
- (id)createSceneWithIdentifier:(id)i settings:(id)st initialClientSettings:(id)cs clientProvider:(id)c transitionContext:(id)t {
    id r = %orig;
    DMLogSceneCreator(i);
    return r;
}
- (id)createSceneWithDefinition:(id)d {
    id r = %orig;
    DMLogSceneCreator(DMCall(r, @"identifier"));
    return r;
}
%end
%end

// ---- R7_idleprobe ----
// Debug (trigger idleprobe): why the screen keeps drawing on an idle Home Screen. Logs our per-frame watchers' state, every layer in every visible
// window that has an animation running (with its duration / repeat count), and how often the main run loop wakes over 3 s.
static void DMIdleProbeLayer(CALayer *l, NSString *win, int depth, int *lines) {
    if (*lines > 80 || depth > 40) return;
    NSArray *keys = l.animationKeys;
    if (keys.count) {
        NSMutableArray *d = [NSMutableArray array];
        for (NSString *k in keys) {
            CAAnimation *a = [l animationForKey:k];
            NSString *path = [a isKindOfClass:[CAPropertyAnimation class]] ? ((CAPropertyAnimation *)a).keyPath : @"-";
            [d addObject:[NSString stringWithFormat:@"%@(%@ %@ dur %.2f repeat %.0f speed %.1f begin %.1f)", k, NSStringFromClass([a class]), path, a.duration, a.repeatCount, a.speed, a.beginTime]];
        }
        id del = l.delegate;
        UIView *v = [del isKindOfClass:[UIView class]] ? del : nil;
        NSString *chain = @"";
        for (UIView *u = v.superview; u && chain.length < 160; u = u.superview) chain = [chain stringByAppendingFormat:@" < %@", NSStringFromClass([u class])];
        DMLog([NSString stringWithFormat:@"[idle] %@: %@ (%@) frame %@ hidden %d: %@%@", win, NSStringFromClass([l class]), del ? NSStringFromClass([del class]) : @"-", NSStringFromCGRect(l.frame), l.hidden, [d componentsJoinedByString:@", "], chain]);
        (*lines)++;
    }
    for (CALayer *c in [l.sublayers copy]) DMIdleProbeLayer(c, win, depth + 1, lines);
}
static void DMIdleWindowBisect(NSUInteger i, NSArray<UIWindow *> *list) {
    if (!list) {
        NSMutableArray *l = [NSMutableArray array];
        for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) [l addObject:w];
        list = l;
    }
    if (i >= list.count) { DMLog(@"[idle] window bisect done"); return; }
    UIWindow *w = list[i];
    __block int wakes = 0;
    CFRunLoopObserverRef obs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopAfterWaiting, true, 0, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { wakes++; });
    BOOL wasHidden = w.hidden;
    w.hidden = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes); CFRelease(obs);
        w.hidden = wasHidden;
        DMLog([NSString stringWithFormat:@"[idle] without %@ (level %.0f): %.0f wakes/s", NSStringFromClass([w class]), w.windowLevel, wakes / 2.0]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMIdleWindowBisect(i + 1, list); });
    });
}
// Debug (trigger idlesample_<seconds>): what the main thread is doing while the Home Screen sits idle. A background thread suspends the main
// thread every 2 ms, records its program counter and frame-pointer chain into a preallocated buffer (nothing is allocated while it is
// suspended), and resumes it. Samples whose top frame is the kernel wait (mach_msg) are idle and skipped; the rest are grouped by stack and
// the most common are logged, symbolised with dladdr afterwards.
#define DM_SAMPLE_MAX 6000
#define DM_SAMPLE_DEPTH 24
static uintptr_t gSampleFrames[DM_SAMPLE_MAX][DM_SAMPLE_DEPTH];
static int gSampleDepth[DM_SAMPLE_MAX];
static mach_port_t gSampleMainThread = MACH_PORT_NULL;
static uintptr_t gSampleStackHi = 0, gSampleStackLo = 0;   // (the main thread's stack, noted in %ctor)
static NSString *DMSampleSym(uintptr_t a) {
    Dl_info i; if (!dladdr((void *)a, &i)) return [NSString stringWithFormat:@"%lx", (unsigned long)a];
    const char *img = i.dli_fname ? strrchr(i.dli_fname, '/') : NULL; img = img ? img + 1 : (i.dli_fname ?: "?");
    return [NSString stringWithFormat:@"%s`%s+%lu", img, i.dli_sname ?: "?", (unsigned long)(a - (uintptr_t)(i.dli_saddr ?: i.dli_fbase))];
}
static void DMIdleSampleEx(double seconds, BOOL fromHere);
static void DMIdleSample(double seconds) { DMIdleSampleEx(seconds, NO); }
// (debug, trigger hangwatch_<s>) for <s> seconds: a background watcher pings the main thread every 0.25 s; when it has not answered for 1.5 s
// (SpringBoard hung), the main thread's stacks are sampled for 1 s and logged from the background (the main thread cannot log then). Once.
static void DMHangWatch(double seconds) {
    __block volatile double lastSeen = CACurrentMediaTime();
    double limit = gHangWatchLimit; gHangWatchLimit = 1.5;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        CFTimeInterval end = CACurrentMediaTime() + seconds;
        BOOL fired = NO;
        while (CACurrentMediaTime() < end && !fired) {
            dispatch_async(dispatch_get_main_queue(), ^{ lastSeen = CACurrentMediaTime(); });
            usleep(limit < 1.0 ? 50000 : 250000);
            if (CACurrentMediaTime() - lastSeen > limit) { fired = YES; DMLog([NSString stringWithFormat:@"[hangwatch] the main thread has not answered for %.2f s: sampling it", limit]); DMIdleSampleEx(1.0, YES); }
        }
        if (!fired) DMLog(@"[hangwatch] done: no hang");
    });
}
static void DMIdleSampleEx(double seconds, BOOL fromHere) {
    if (!gSampleMainThread) return;
    mach_port_t main = gSampleMainThread;
    uintptr_t stackHi = gSampleStackHi, stackLo = gSampleStackLo;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        int n = 0, total = 0, idle = 0;
        CFTimeInterval end = CACurrentMediaTime() + seconds;
        while (CACurrentMediaTime() < end && n < DM_SAMPLE_MAX) {
            usleep(2000);
            if (thread_suspend(main) != KERN_SUCCESS) break;
            arm_thread_state64_t st; mach_msg_type_number_t cnt = ARM_THREAD_STATE64_COUNT;
            if (thread_get_state(main, ARM_THREAD_STATE64, (thread_state_t)&st, &cnt) == KERN_SUCCESS) {
                int d = 0;
#if __DARWIN_OPAQUE_ARM_THREAD_STATE64   // (raw fields, only stripped: no authentication that could trap)
                void *pc = st.__opaque_pc, *lr0 = st.__opaque_lr; uintptr_t fp = (uintptr_t)st.__opaque_fp;
#else
                void *pc = (void *)st.__pc, *lr0 = (void *)st.__lr; uintptr_t fp = (uintptr_t)st.__fp;
#endif
                gSampleFrames[n][d++] = (uintptr_t)ptrauth_strip(pc, ptrauth_key_asia);
                gSampleFrames[n][d++] = (uintptr_t)ptrauth_strip(lr0, ptrauth_key_asia);
                fp = (uintptr_t)ptrauth_strip((void *)fp, ptrauth_key_asda);
                while (fp >= stackLo && fp + 16 <= stackHi && !(fp & 7) && d < DM_SAMPLE_DEPTH) {   // (only inside the main thread's stack)
                    uintptr_t *f = (uintptr_t *)fp;
                    uintptr_t next = f[0], lr = (uintptr_t)ptrauth_strip((void *)f[1], ptrauth_key_asia);
                    if (!lr) break;
                    gSampleFrames[n][d++] = lr;
                    if (next <= fp) break;
                    fp = next;
                }
                gSampleDepth[n] = d; n++;
            }
            thread_resume(main);
            total++;
        }
        NSMutableDictionary<NSString *, NSNumber *> *counts = [NSMutableDictionary dictionary];
        NSMutableDictionary<NSString *, NSNumber *> *frames = [NSMutableDictionary dictionary];   // every frame (not only the top) that shows up in busy samples
        for (int k = 0; k < n; k++) {
            NSString *top = DMSampleSym(gSampleFrames[k][0]);
            if ([top containsString:@"mach_msg_trap"] || [top containsString:@"mach_msg2_trap"]) { idle++; continue; }
            NSMutableArray *parts = [NSMutableArray array];
            NSMutableSet *seen = [NSMutableSet set];
            for (int j = 0; j < gSampleDepth[k]; j++) {
                NSString *sym = DMSampleSym(gSampleFrames[k][j]);
                if (j < 14) [parts addObject:sym];
                NSRange plus = [sym rangeOfString:@"+" options:NSBackwardsSearch];
                NSString *fn = plus.location != NSNotFound ? [sym substringToIndex:plus.location] : sym;
                if (![seen containsObject:fn]) { [seen addObject:fn]; frames[fn] = @(frames[fn].intValue + 1); }
            }
            NSString *key = [parts componentsJoinedByString:@" < "];
            counts[key] = @(counts[key].intValue + 1);
        }
        NSArray *byCount = [counts keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return [b compare:a]; }];
        NSArray *fnByCount = [frames keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return [b compare:a]; }];
        NSMutableString *out = [NSMutableString stringWithFormat:@"[sample] %.1f s: %d samples, %d idle (in mach_msg), %d busy\n", seconds, total, idle, n - idle];
        for (NSUInteger k = 0; k < MIN(fnByCount.count, (NSUInteger)60); k++) [out appendFormat:@"[sample] fn %@ x%@\n", fnByCount[k], frames[fnByCount[k]]];
        for (NSUInteger k = 0; k < MIN(byCount.count, (NSUInteger)25); k++) [out appendFormat:@"[sample] stack x%@: %@\n", counts[byCount[k]], byCount[k]];
        if (fromHere) DMLog(out); else dispatch_async(dispatch_get_main_queue(), ^{ DMLog(out); });
    });
}
// Debug (F5, 7 Oct): what SpringBoard's main thread waits on inside ONE call -- a picture of a window or of the screen on the Mac Switcher's paths.
// DMSpanSample(YES, nil) starts a background sampler of the main thread (every 0.5 ms; kernel waits are KEPT -- a synchronous message to another
// process is exactly what is looked for); DMSpanSample(NO, what) ends it, and when the span took at least 30 ms its stacks are logged, Objective-C
// frames named by the nearest method of their image (dladdr names only the exported C symbols). Armed while /tmp/msw-span exists.
#define DM_SPAN_MAX 8000
#define DM_SPAN_DEPTH 40
static uintptr_t gSpanFrames[DM_SPAN_MAX][DM_SPAN_DEPTH];
static int gSpanDepth[DM_SPAN_MAX];
static volatile int gSpanState = 0;   // 0 idle, 1 sampling, 2 asked to stop, 3 reporting
static CFTimeInterval gSpanT0 = 0, gSpanT1 = 0;
static NSString *gSpanWhat;
static NSMutableDictionary<NSString *, NSArray *> *gSpanImageMethods;   // image path -> its methods, sorted by address: [imp, name]
static NSString *DMSpanSym(uintptr_t a) {
    Dl_info i; memset(&i, 0, sizeof i);
    if (!dladdr((void *)a, &i)) return [NSString stringWithFormat:@"%lx", (unsigned long)a];
    const char *img = i.dli_fname ? strrchr(i.dli_fname, '/') : NULL; img = img ? img + 1 : (i.dli_fname ?: "?");
    NSString *best = nil; uintptr_t bestImp = 0;
    if (i.dli_fname) {
        NSString *path = @(i.dli_fname);
        if (!gSpanImageMethods) gSpanImageMethods = [NSMutableDictionary dictionary];
        NSArray *list = gSpanImageMethods[path];
        if (!list) {
            NSMutableArray *m = [NSMutableArray array];
            unsigned n = 0; const char **names = objc_copyClassNamesForImage(i.dli_fname, &n);
            for (unsigned k = 0; k < n; k++) {
                Class c = objc_getClass(names[k]); if (!c) continue;
                for (int meta = 0; meta < 2; meta++) {
                    Class cc = meta ? object_getClass(c) : c;
                    unsigned mc = 0; Method *ml = class_copyMethodList(cc, &mc);
                    for (unsigned j = 0; j < mc; j++) {
                        uintptr_t imp = (uintptr_t)ptrauth_strip((void *)method_getImplementation(ml[j]), ptrauth_key_function_pointer);
                        if (imp < (uintptr_t)i.dli_fbase) continue;   // (hooked elsewhere)
                        [m addObject:@[@(imp), [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', names[k], sel_getName(method_getName(ml[j]))]]];
                    }
                    free(ml);
                }
            }
            free(names);
            list = [m sortedArrayUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) { return [x[0] compare:y[0]]; }];
            gSpanImageMethods[path] = list;
        }
        NSInteger lo = 0, hi = (NSInteger)list.count - 1, at = -1;
        while (lo <= hi) { NSInteger mid = (lo + hi) / 2; if ([list[mid][0] unsignedLongValue] <= a) { at = mid; lo = mid + 1; } else hi = mid - 1; }
        if (at >= 0) { bestImp = [list[at][0] unsignedLongValue]; best = list[at][1]; }
    }
    uintptr_t symAddr = (uintptr_t)i.dli_saddr;
    if (best && bestImp >= symAddr && a - bestImp < 0x6000) return [NSString stringWithFormat:@"%s`%@+%lu", img, best, (unsigned long)(a - bestImp)];
    return [NSString stringWithFormat:@"%s`%s+%lu", img, i.dli_sname ?: "?", (unsigned long)(a - (uintptr_t)(i.dli_saddr ?: i.dli_fbase))];
}
MSBD_INTERNAL void DMSpanSample(BOOL start, NSString *what) {
    if (!start) {
        if (gSpanState != 1) return;
        gSpanWhat = [what copy] ?: @"?"; gSpanT1 = CACurrentMediaTime();
        gSpanState = 2;
        return;
    }
    if (gSpanState != 0 || !gSampleMainThread || !DMTestFlag("/tmp/msw-span")) return;
    gSpanState = 1; gSpanT0 = CACurrentMediaTime();
    mach_port_t main = gSampleMainThread;
    uintptr_t stackHi = gSampleStackHi, stackLo = gSampleStackLo;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        int n = 0;
        while (gSpanState == 1 && n < DM_SPAN_MAX) {
            if (thread_suspend(main) != KERN_SUCCESS) break;
            arm_thread_state64_t st; mach_msg_type_number_t cnt = ARM_THREAD_STATE64_COUNT;
            if (thread_get_state(main, ARM_THREAD_STATE64, (thread_state_t)&st, &cnt) == KERN_SUCCESS) {
                int d = 0;
#if __DARWIN_OPAQUE_ARM_THREAD_STATE64
                void *pc = st.__opaque_pc, *lr0 = st.__opaque_lr; uintptr_t fp = (uintptr_t)st.__opaque_fp;
#else
                void *pc = (void *)st.__pc, *lr0 = (void *)st.__lr; uintptr_t fp = (uintptr_t)st.__fp;
#endif
                gSpanFrames[n][d++] = (uintptr_t)ptrauth_strip(pc, ptrauth_key_asia);
                gSpanFrames[n][d++] = (uintptr_t)ptrauth_strip(lr0, ptrauth_key_asia);
                fp = (uintptr_t)ptrauth_strip((void *)fp, ptrauth_key_asda);
                while (fp >= stackLo && fp + 16 <= stackHi && !(fp & 7) && d < DM_SPAN_DEPTH) {
                    uintptr_t *f = (uintptr_t *)fp;
                    uintptr_t next = f[0], lr = (uintptr_t)ptrauth_strip((void *)f[1], ptrauth_key_asia);
                    if (!lr) break;
                    gSpanFrames[n][d++] = lr;
                    if (next <= fp) break;
                    fp = next;
                }
                gSpanDepth[n] = d; n++;
            }
            thread_resume(main);
            usleep(500);
        }
        while (gSpanState == 1) usleep(1000);   // (the sample buffer is full: wait for the end)
        gSpanState = 3;
        double ms = (gSpanT1 - gSpanT0) * 1000.0;
        if (ms >= 30.0 && n > 0) {
            NSMutableDictionary<NSString *, NSNumber *> *stacks = [NSMutableDictionary dictionary], *fns = [NSMutableDictionary dictionary], *tops = [NSMutableDictionary dictionary];
            NSMutableDictionary<NSNumber *, NSString *> *symCache = [NSMutableDictionary dictionary];
            NSString *(^sym)(uintptr_t) = ^NSString *(uintptr_t a) { NSString *s = symCache[@(a)]; if (!s) { s = DMSpanSym(a); symCache[@(a)] = s; } return s; };
            int idle = 0;
            for (int k = 0; k < n; k++) {
                BOOL waiting = NO;   // (the run loop's own wait: nothing to do -- left out of the counts)
                for (int j = 0; j < gSpanDepth[k] && j < 7; j++) if ([sym(gSpanFrames[k][j]) hasPrefix:@"CoreFoundation`CFRunLoopRunSpecific"]) { waiting = YES; break; }
                if (waiting) { idle++; continue; }
                NSMutableArray *parts = [NSMutableArray array]; NSMutableSet *seen = [NSMutableSet set];
                for (int j = 0; j < gSpanDepth[k]; j++) {
                    NSString *s = sym(gSpanFrames[k][j]);
                    if (j < 22) [parts addObject:s];
                    NSRange plus = [s rangeOfString:@"+" options:NSBackwardsSearch];
                    NSString *fn = plus.location != NSNotFound ? [s substringToIndex:plus.location] : s;
                    if (j == 0) tops[fn] = @(tops[fn].intValue + 1);
                    if (![seen containsObject:fn]) { [seen addObject:fn]; fns[fn] = @(fns[fn].intValue + 1); }
                }
                NSString *key = [parts componentsJoinedByString:@" < "];
                stacks[key] = @(stacks[key].intValue + 1);
            }
            NSArray *byStack = [stacks keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *x, NSNumber *y) { return [y compare:x]; }];
            NSArray *byFn = [fns keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *x, NSNumber *y) { return [y compare:x]; }];
            NSArray *byTop = [tops keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *x, NSNumber *y) { return [y compare:x]; }];
            NSMutableString *out = [NSMutableString stringWithFormat:@"[span] %@: %.1f ms, %d samples (%d idle in the run loop's wait, left out)\n", gSpanWhat, ms, n, idle];
            for (NSUInteger k = 0; k < MIN(byTop.count, (NSUInteger)8); k++) [out appendFormat:@"[span] top %@ x%@\n", byTop[k], tops[byTop[k]]];
            for (NSUInteger k = 0; k < MIN(byFn.count, (NSUInteger)70); k++) [out appendFormat:@"[span] fn %@ x%@\n", byFn[k], fns[byFn[k]]];
            for (NSUInteger k = 0; k < MIN(byStack.count, (NSUInteger)10); k++) [out appendFormat:@"[span] stack x%@: %@\n", stacks[byStack[k]], byStack[k]];
            DMLog(out);
        }
        gSpanState = 0;
    });
}
// Debug (F5, trigger snaphook): every CARenderServerSnapshot -- UIKit's pictures and ours -- logged with its options, thread and time while
// /tmp/msw-snaplog exists (BOOL CARenderServerSnapshot(mach_port_t, NSDictionary *), read from UIKit 15.6.1). Installed once, on demand.
static BOOL (*o_CARSSnapshot)(mach_port_t, NSDictionary *);
static BOOL DMCARSSnapshotLog(mach_port_t port, NSDictionary *d) {
    if (!DMTestFlag("/tmp/msw-snaplog")) return o_CARSSnapshot(port, d);
    CFTimeInterval t0 = CACurrentMediaTime();
    BOOL ok = o_CARSSnapshot(port, d);
    NSMutableString *keys = [NSMutableString string];   // (every key but the context list in short, then the list as context ids: +t = with a transform of its own)
    for (id k in d) {
        id v = d[k];
        if ([v isKindOfClass:[NSArray class]]) {
            [keys appendFormat:@" %@=[", k];
            for (id e in (NSArray *)v) if ([e isKindOfClass:[NSDictionary class]]) { NSDictionary *ed = e; id cid = nil; for (id ek in ed) if ([[ek description] containsString:@"ontext"]) cid = ed[ek]; [keys appendFormat:@"%@%@ ", cid, ed.count > 1 ? @"+t" : @""]; }
            [keys appendString:@"]"];
        } else if (![v isKindOfClass:[NSValue class]] || [v isKindOfClass:[NSNumber class]]) [keys appendFormat:@" %@=%@", k, [[v description] substringToIndex:MIN((NSUInteger)60, [v description].length)]];
    }
    NSString *desc = keys;
    for (id k in d) { id v = d[k]; if ([v isKindOfClass:[NSValue class]] && !strcmp([v objCType], @encode(CATransform3D))) { CATransform3D t = [v CATransform3DValue];
        desc = [desc stringByAppendingFormat:@" | %@ = [%g %g %g %g; %g %g %g %g; %g %g %g %g; %g %g %g %g]", k, t.m11, t.m12, t.m13, t.m14, t.m21, t.m22, t.m23, t.m24, t.m31, t.m32, t.m33, t.m34, t.m41, t.m42, t.m43, t.m44]; } }
    if (desc.length > 1600) desc = [desc substringFromIndex:desc.length - 1600];
    DMLog([NSString stringWithFormat:@"[snaplog] %@ thread, port %u, %.1f ms, ok %d: %@", [NSThread isMainThread] ? @"main" : @"background", port, (CACurrentMediaTime() - t0) * 1000.0, ok, desc]);
    return ok;
}
static void DMSnapLogHook(void) {
    static BOOL done = NO;
    if (done) { DMLog(@"[snaplog] already hooked"); return; }
    void *f = dlsym(RTLD_DEFAULT, "CARenderServerSnapshot");
    if (!f) { DMLog(@"[snaplog] CARenderServerSnapshot not found"); return; }
    MSHookFunction(f, (void *)DMCARSSnapshotLog, (void **)&o_CARSSnapshot);
    done = YES;
    DMLog(@"[snaplog] CARenderServerSnapshot hooked (logs while /tmp/msw-snaplog exists)");
}
// Debug (trigger idlechanges_<seconds>): which layers change while the Home Screen sits idle. CALayer's setters are hooked once, at runtime, and
// count (main thread only, real changes only) per layer class / view class for the given time; the busiest are logged.
static CFTimeInterval gChangesUntil = 0;
static NSMutableDictionary<NSString *, NSNumber *> *gChanges;
static void DMCountChange(CALayer *l, const char *what) {
    if (CACurrentMediaTime() > gChangesUntil || !pthread_main_np()) return;
    id d = l.delegate;
    NSString *owner = d ? NSStringFromClass([d class]) : @"-";
    NSString *sup = @"";
    if ([d isKindOfClass:[UIView class]]) { UIView *v = d; sup = [NSString stringWithFormat:@" in %@ < %@ (%@)", NSStringFromClass([v.superview class]), NSStringFromClass([v.superview.superview class]), NSStringFromClass([v.window class])]; }
    else if (l.superlayer) { id sd = l.superlayer.delegate; sup = [NSString stringWithFormat:@" in layer of %@", sd ? NSStringFromClass([sd class]) : NSStringFromClass([l.superlayer class])]; }
    NSString *k = [NSString stringWithFormat:@"%s %@/%@%@", what, NSStringFromClass([l class]), owner, sup];
    gChanges[k] = @(gChanges[k].intValue + 1);
}
static void (*oc_setPosition)(id, SEL, CGPoint); static void hc_setPosition(CALayer *self, SEL c, CGPoint p) { if (CACurrentMediaTime() < gChangesUntil && !CGPointEqualToPoint(self.position, p)) DMCountChange(self, "position"); oc_setPosition(self, c, p); }
static void (*oc_setBounds)(id, SEL, CGRect); static void hc_setBounds(CALayer *self, SEL c, CGRect r) { if (CACurrentMediaTime() < gChangesUntil && !CGRectEqualToRect(self.bounds, r)) DMCountChange(self, "bounds"); oc_setBounds(self, c, r); }
static void (*oc_setOpacity)(id, SEL, float); static void hc_setOpacity(CALayer *self, SEL c, float o) { if (CACurrentMediaTime() < gChangesUntil && self.opacity != o) DMCountChange(self, "opacity"); oc_setOpacity(self, c, o); }
static void (*oc_setHidden)(id, SEL, BOOL); static void hc_setHidden(CALayer *self, SEL c, BOOL h) { if (CACurrentMediaTime() < gChangesUntil && self.hidden != h) DMCountChange(self, "hidden"); oc_setHidden(self, c, h); }
static void (*oc_setTransform)(id, SEL, CATransform3D); static void hc_setTransform(CALayer *self, SEL c, CATransform3D t) { if (CACurrentMediaTime() < gChangesUntil && !CATransform3DEqualToTransform(self.transform, t)) DMCountChange(self, "transform"); oc_setTransform(self, c, t); }
static void (*oc_setContents)(id, SEL, id); static void hc_setContents(CALayer *self, SEL c, id x) { if (CACurrentMediaTime() < gChangesUntil && self.contents != x) DMCountChange(self, "contents"); oc_setContents(self, c, x); }
static void (*oc_setNeedsDisplay)(id, SEL); static void hc_setNeedsDisplay(CALayer *self, SEL c) { DMCountChange(self, "setNeedsDisplay"); oc_setNeedsDisplay(self, c); }
static void (*oc_setNeedsLayout)(id, SEL); static void hc_setNeedsLayout(CALayer *self, SEL c) { DMCountChange(self, "setNeedsLayout"); oc_setNeedsLayout(self, c); }
static void (*oc_addAnimation)(id, SEL, id, id); static void hc_addAnimation(CALayer *self, SEL c, CAAnimation *a, NSString *k) { if (CACurrentMediaTime() < gChangesUntil) DMCountChange(self, [[NSString stringWithFormat:@"addAnimation(%@ %@)", k, [a isKindOfClass:[CAPropertyAnimation class]] ? ((CAPropertyAnimation *)a).keyPath : NSStringFromClass([a class])] UTF8String]); oc_addAnimation(self, c, a, k); }
static void (*oc_setBackgroundColor)(id, SEL, CGColorRef); static void hc_setBackgroundColor(CALayer *self, SEL c, CGColorRef x) { if (CACurrentMediaTime() < gChangesUntil && !CGColorEqualToColor(self.backgroundColor, x)) DMCountChange(self, "backgroundColor"); oc_setBackgroundColor(self, c, x); }
static void (*oc_setFilters)(id, SEL, id); static void hc_setFilters(CALayer *self, SEL c, id x) { if (CACurrentMediaTime() < gChangesUntil) DMCountChange(self, "filters"); oc_setFilters(self, c, x); }
static void DMIdleChanges(double seconds) {
    static BOOL hooked; if (!hooked) {
        hooked = YES; Class L = [CALayer class];
        MSHookMessageEx(L, @selector(setPosition:), (IMP)hc_setPosition, (IMP *)&oc_setPosition);
        MSHookMessageEx(L, @selector(setBounds:), (IMP)hc_setBounds, (IMP *)&oc_setBounds);
        MSHookMessageEx(L, @selector(setOpacity:), (IMP)hc_setOpacity, (IMP *)&oc_setOpacity);
        MSHookMessageEx(L, @selector(setHidden:), (IMP)hc_setHidden, (IMP *)&oc_setHidden);
        MSHookMessageEx(L, @selector(setTransform:), (IMP)hc_setTransform, (IMP *)&oc_setTransform);
        MSHookMessageEx(L, @selector(setContents:), (IMP)hc_setContents, (IMP *)&oc_setContents);
        MSHookMessageEx(L, @selector(setNeedsDisplay), (IMP)hc_setNeedsDisplay, (IMP *)&oc_setNeedsDisplay);
        MSHookMessageEx(L, @selector(setNeedsLayout), (IMP)hc_setNeedsLayout, (IMP *)&oc_setNeedsLayout);
        MSHookMessageEx(L, @selector(addAnimation:forKey:), (IMP)hc_addAnimation, (IMP *)&oc_addAnimation);
        MSHookMessageEx(L, @selector(setBackgroundColor:), (IMP)hc_setBackgroundColor, (IMP *)&oc_setBackgroundColor);
        MSHookMessageEx(L, NSSelectorFromString(@"setFilters:"), (IMP)hc_setFilters, (IMP *)&oc_setFilters);
    }
    gChanges = [NSMutableDictionary dictionary];
    gChangesUntil = CACurrentMediaTime() + seconds;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((seconds + 0.2) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSArray *keys = [gChanges keysSortedByValueUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return [b compare:a]; }];
        NSMutableString *out = [NSMutableString stringWithFormat:@"[changes] %.1f s: %lu kinds\n", seconds, (unsigned long)keys.count];
        for (NSUInteger k = 0; k < MIN(keys.count, (NSUInteger)40); k++) [out appendFormat:@"[changes] x%@ %@\n", gChanges[keys[k]], keys[k]];
        DMLog(out);
    });
}
// Debug: how many frames the render server (backboardd) draws per second (CARenderServerGetFrameCounter; 0 if it cannot be asked).
static uint32_t DMRenderFrames(void) {
    static uint32_t (*fn)(mach_port_t); static BOOL tried;
    if (!tried) { tried = YES; fn = (uint32_t (*)(mach_port_t))dlsym(RTLD_DEFAULT, "CARenderServerGetFrameCounter"); }
    return fn ? fn(MACH_PORT_NULL) : 0;
}
// Debug (trigger rsframes_<seconds>): render server frames per second over that time.
static void DMRenderFramesLog(double seconds, NSString *what) {
    uint32_t a = DMRenderFrames(); CFTimeInterval t0 = CACurrentMediaTime();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        uint32_t b = DMRenderFrames();
        DMLog([NSString stringWithFormat:@"[rsframes] %@: %.1f frames/s (%u over %.1f s)", what ?: @"", (b - a) / (CACurrentMediaTime() - t0), b - a, CACurrentMediaTime() - t0]);
    });
}
// Debug (trigger idleexp_rswindows): each visible window hidden for 2.5 s in turn, render server frames counted (what keeps backboardd drawing)
static void DMIdleRenderBisect(NSUInteger i, NSArray<UIWindow *> *list) {
    if (!list) { NSMutableArray *l = [NSMutableArray array]; for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) [l addObject:w]; list = l; }
    if (i >= list.count) { DMLog(@"[rsframes] window bisect done"); return; }
    UIWindow *w = list[i]; BOOL was = w.hidden; w.hidden = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMRenderFramesLog(2.0, [NSString stringWithFormat:@"without %@ (level %.0f)", NSStringFromClass([w class]), w.windowLevel]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            w.hidden = was;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMIdleRenderBisect(i + 1, list); });
        });
    });
}
static void DMIdleProbe(void) {
    DMLog([NSString stringWithFormat:@"[idle] a5 frame watcher %@ (%lu windows cached), clock balancer %@ (%lu visible bars), drawn watches %lu, startup watcher %@, flash recorder %@",
           gA5FrameLink ? (gA5FrameLink.paused ? @"paused" : @"RUNNING") : @"none", (unsigned long)gA5StageCache.count, gBalanceLink ? @"RUNNING" : @"none",
           (unsigned long)DMVisibleCopies().count, (unsigned long)gDrawnWatches.count, gStartupLink ? @"RUNNING" : @"none", gFlashLink ? @"RUNNING" : @"none"]);
    for (UIView *st in gA5StageCache.allObjects) DMLog([NSString stringWithFormat:@"[idle] a5 window %@: hidden %d, in a window %d, alpha %.2f", DMStageBundle(st), st.hidden, st.window != nil, st.alpha]);
    for (CADisplayLink *l in gDMLinks.keyEnumerator.allObjects) if (!l.paused)
        DMLog([NSString stringWithFormat:@"[idle] display link RUNNING (%ld fps wanted) target? added by: %@", (long)l.preferredFramesPerSecond, [gDMLinks objectForKey:l]]);
    int lines = 0;
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES])
        DMIdleProbeLayer(w.layer, [NSString stringWithFormat:@"%@ (level %.0f)", NSStringFromClass([w class]), w.windowLevel], 0, &lines);
    DMLog([NSString stringWithFormat:@"[idle] %d animated layers listed", lines]);
    __block int wakes = 0, timers = 0, sources = 0;
    static double stamps[1200]; __block int nStamps = 0;
    CFRunLoopObserverRef obs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopAfterWaiting | kCFRunLoopBeforeTimers | kCFRunLoopBeforeSources, true, 0,
        ^(CFRunLoopObserverRef o, CFRunLoopActivity a) {
            if (a == kCFRunLoopAfterWaiting) { wakes++; if (nStamps < 1200) stamps[nStamps++] = CACurrentMediaTime(); }
            else if (a == kCFRunLoopBeforeTimers) timers++; else sources++;
        });
    CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
        CFRelease(obs);
        DMLog([NSString stringWithFormat:@"[idle] main run loop over 3 s: %d wakes (%.0f/s), %d passes, %d source passes", wakes, wakes / 3.0, timers, sources]);
        int hist[8] = {0}; const double edges[7] = {2, 6, 7.5, 9.5, 15, 18, 40};   // ms: <2, 2-6, 6-7.5, 7.5-9.5 (120 Hz), 9.5-15, 15-18 (60 Hz), 18-40, >40
        for (int k = 1; k < nStamps; k++) { double d = (stamps[k] - stamps[k - 1]) * 1000.0; int b = 0; while (b < 7 && d >= edges[b]) b++; hist[b]++; }
        DMLog([NSString stringWithFormat:@"[idle] gaps between wakes (ms): <2 %d, 2-6 %d, 6-7.5 %d, 7.5-9.5 %d, 9.5-15 %d, 15-18 %d, 18-40 %d, >40 %d", hist[0], hist[1], hist[2], hist[3], hist[4], hist[5], hist[6], hist[7]]);
    });
}

MSBD_INTERNAL CFTimeInterval MSBDDebugIdleQuietUntil(void) { return gIdleQuietUntil; }
MSBD_INTERNAL CFTimeInterval MSBDDebugDotsTraceUntil(void) { return gDotsTraceUntil; }

MSBD_INTERNAL void MSBDDebugArmNextStageTrace(CALayer *layer) {
    if (gTraceNextSecs > 0) {
        gTraceLayer = layer;
        gTraceCount = 0;
        gTraceUntil = CACurrentMediaTime() + gTraceNextSecs;
        gTraceNextSecs = 0;
    }
}

MSBD_INTERNAL void MSBDDebugInitSceneAndKillHooks(void) {
    if (objc_getClass("FBSceneManager")) %init(SceneCreateDebug);
    if (DMTestFlag("/tmp/msb-killtrace")) %init(KillTraceDebug);
    if (DMTestFlag("/tmp/msb-scenecreate-start")) gSceneCreateLogs = 40;
    if (DMTestFlag("/tmp/msb-cpusample")) dispatch_async(dispatch_get_main_queue(), ^{ DMCPUSample(60.0); });
}

MSBD_INTERNAL void MSBDDebugTriggersInitInCtor(void) {
    gSampleMainThread = mach_thread_self();
    gSampleStackHi = (uintptr_t)pthread_get_stackaddr_np(pthread_self());
    gSampleStackLo = gSampleStackHi - pthread_get_stacksize_np(pthread_self());
    if (!MSBDCtorSkip("debughooks")) %init(DMDebugHooks);
    if (objc_getClass("SBCornerFingerPanGestureRecognizer") && objc_getClass("SBInteractiveScreenshotGestureRootViewController") && !MSBDCtorSkip("shotprobe")) {
        %init(ShotProbe);
        DMLog(@"[shotprobe] hooks in");
    }
    if (!MSBDCtorSkip("extdisplaylog")) DMExtDisplayLogInit();
}

#pragma clang diagnostic pop
#endif // DEBUG
