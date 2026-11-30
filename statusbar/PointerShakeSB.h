// PointerShakeSB.h -- Shake Pointer to Locate, SpringBoard's half (1.8.9.2).
// Included into StatusBar.x right after ResizeFact.h. Watches pointer hover coordinates on each screen's _UISystemGestureWindow
// using DMPtrHoverRecognizer (prevents nothing, zero callbacks while resting) only when Shake Pointer to Locate is enabled,
// not crash-skipped, and a mouse or trackpad is attached. Normal glides run MSBDPtrShakeStep in place with zero allocations and
// zero IPC; only an actual rapid back-and-forth shake posts MSBD_SHAKE_NOTE to pointeruid and arms a one-shot 0.42 s stop check.
#pragma once
#include "../common/PointerShake.h"
#include "../common/PointerFade.h"

static BOOL DMPtrShakeSkipped(void) {
    static int s = -1;
    if (s < 0) s = MSBDCrashSkipped("shakePointer");
    return s != 0;
}

static BOOL gDMShakeOn = NO;
static uint64_t gDMShakeSaid = UINT64_MAX;
static uint32_t gDMShakeGen = 0;
static MSBDPtrShake gDMShakeState[2];
static BOOL gDMShakePollPending = NO;
static const void *kDMShakeHoverKey = &kDMShakeHoverKey;

static __attribute__((noinline)) void DMPtrShakeSay(uint64_t word) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (word == gDMShakeSaid) return;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_SHAKE_NOTE, &token) != NOTIFY_STATUS_OK) {
        token = NOTIFY_TOKEN_INVALID;
        return;
    }
    gDMShakeSaid = word;
    notify_set_state(token, word);
    notify_post(MSBD_SHAKE_NOTE);
}

static void DMPtrShakeArmIdlePoll(void);

static __attribute__((noinline)) void DMPtrShakePollIdle(void) {
    gDMShakePollPending = NO;
    if (!gDMShakeOn) return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL anyStillActive = NO;
    for (unsigned d = 0; d < 2; d++) {
        if (MSBDPtrShakePoll(&gDMShakeState[d], now) == MSBD_SHAKE_STOP) {
            if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == d) {
                DMPtrShakeSay(0ULL);
            }
        }
        if (gDMShakeState[d].shaking) anyStillActive = YES;
    }
    if (anyStillActive) DMPtrShakeArmIdlePoll();
}

static void DMPtrShakeArmIdlePoll(void) {
    if (gDMShakePollPending) return;
    gDMShakePollPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMPtrShakePollIdle();
    });
}

static void DMPtrShakeClearAll(void) {
    for (unsigned d = 0; d < 2; d++) MSBDPtrShakeReset(&gDMShakeState[d]);
    if (gDMShakeSaid != 0ULL && gDMShakeSaid != UINT64_MAX) DMPtrShakeSay(0ULL);
}

static void DMPtrShakeWatchFade(void) {
    static int fadeToken = NOTIFY_TOKEN_INVALID;
    if (fadeToken != NOTIFY_TOKEN_INVALID) return;
    notify_register_dispatch(kMSBDPointerFadeNote, &fadeToken, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = 0;
        notify_get_state(t, &v);
        if (v) DMPtrShakeClearAll();
    });
}

static __attribute__((noinline)) void DMPtrShakeHoverSeen(UIHoverGestureRecognizer *g) {
    if (!gDMShakeOn || !g) return;
    UIView *v = g.view;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    UIScreen *scr = w ? w.screen : nil;
    if (!v || !scr) return;
    unsigned disp = (scr != [UIScreen mainScreen]) ? 1u : 0u;
    UIGestureRecognizerState st = g.state;
    if (st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled || st == UIGestureRecognizerStateFailed) {
        if (MSBDPtrShakeCancel(&gDMShakeState[disp]) == MSBD_SHAKE_STOP) {
            if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == disp) DMPtrShakeSay(0ULL);
        }
        return;
    }
    if (st != UIGestureRecognizerStateBegan && st != UIGestureRecognizerStateChanged) return;
    CGPoint pt = [v convertPoint:[g locationInView:v] toCoordinateSpace:scr.fixedCoordinateSpace];
    CFTimeInterval now = CACurrentMediaTime();
    MSBDPtrShakeAction act = MSBDPtrShakeStep(&gDMShakeState[disp], pt.x, pt.y, now);
    if (act == MSBD_SHAKE_START || act == MSBD_SHAKE_RENEW) {
        if (!++gDMShakeGen) ++gDMShakeGen;
        DM_FEATURE_MARK("shake-pointer-to-locate");
        DMPtrShakeSay(MSBDPtrShakePack(1, disp, gDMShakeGen));
        DMPtrShakeArmIdlePoll();
    } else if (act == MSBD_SHAKE_STOP) {
        if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == disp) DMPtrShakeSay(0ULL);
    }
}

@interface DMPtrShakeSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMPtrShakeSink
- (void)hover:(UIHoverGestureRecognizer *)g { DMPtrShakeHoverSeen(g); }
@end

static __attribute__((noinline)) void DMPtrShakeFollow(BOOL prefOn) {
    static BOOL clearedBoot = NO;
    if (!clearedBoot && prefOn) {
        clearedBoot = YES;
        DMPtrShakeSay(0ULL);
    }
    BOOL want = prefOn && gDMPointerAttached && !DMPtrShakeSkipped();
    static DMPtrShakeSink *sink;
    if (want && !sink) sink = [DMPtrShakeSink new];
    NSUInteger changedWins = 0, totalWins = 0;
    if (want || gDMShakeOn) {
        for (UIWindow *w in DMAllWindows()) {
            if (!w.screen || ![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
            UIHoverGestureRecognizer *h = objc_getAssociatedObject(w, kDMShakeHoverKey);
            if (want && !h) {
                h = [[DMPtrHoverRecognizer alloc] initWithTarget:sink action:@selector(hover:)];
                h.cancelsTouchesInView = NO;
                h.delaysTouchesBegan = NO;
                h.delaysTouchesEnded = NO;
                [w addGestureRecognizer:h];
                objc_setAssociatedObject(w, kDMShakeHoverKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                changedWins++;
            } else if (!want && h) {
                [w removeGestureRecognizer:h];
                objc_setAssociatedObject(w, kDMShakeHoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                changedWins++;
            }
            if (want) totalWins++;
        }
    }
    if (want != gDMShakeOn) {
        gDMShakeOn = want;
        for (unsigned d = 0; d < 2; d++) MSBDPtrShakeReset(&gDMShakeState[d]);
        DMPtrShakeSay(0ULL);
        if (want) DMPtrShakeWatchFade();
        DMLog([NSString stringWithFormat:@"[ptrshake] Shake Pointer to Locate %@ (%lu system gesture window(s))",
               want ? @"on" : @"off", (unsigned long)(want ? totalWins : changedWins)]);
    } else if (want && changedWins) {
        DMLog([NSString stringWithFormat:@"[ptrshake] attached recognizer to %lu new system gesture window(s)", (unsigned long)changedWins]);
    }
}

#if DEBUG
static BOOL DMPtrShakeTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"ptrshake_info"]) {
        NSUInteger attached = 0;
        for (UIWindow *w in DMAllWindows()) {
            if ([NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"] && objc_getAssociatedObject(w, kDMShakeHoverKey)) attached++;
        }
        DMLog([NSString stringWithFormat:@"[ptrshake] info: on %d skipped %d attachedWins %lu said 0x%llx shaking {%d,%d}",
               gDMShakeOn, DMPtrShakeSkipped(), (unsigned long)attached,
               gDMShakeSaid == UINT64_MAX ? 0ULL : gDMShakeSaid, gDMShakeState[0].shaking, gDMShakeState[1].shaking]);
        return YES;
    }
    if ([cmd isEqualToString:@"ptrshake_sim"] || [cmd isEqualToString:@"ptrshake_sim_ext"]) {
        unsigned disp = [cmd hasSuffix:@"_ext"] ? 1u : 0u;
        MSBDPtrShakeReset(&gDMShakeState[disp]);
        CFTimeInterval base = CACurrentMediaTime() - 0.30;
        MSBDPtrShakeAction lastAct = MSBD_SHAKE_NONE;
        for (int i = 0; i <= 36; i++) {
            double t = base + (double)i / 120.0;
            double cycle = fmod((double)i / 120.0, 0.12);
            double frac = cycle <= 0.06 ? (cycle / 0.06) : (1.0 - (cycle - 0.06) / 0.06);
            MSBDPtrShakeAction a = MSBDPtrShakeStep(&gDMShakeState[disp], 400.0 + 65.0 * frac, 300.0, t);
            if (a == MSBD_SHAKE_START || a == MSBD_SHAKE_RENEW) lastAct = a;
        }
        if (lastAct == MSBD_SHAKE_START || lastAct == MSBD_SHAKE_RENEW) {
            if (!++gDMShakeGen) ++gDMShakeGen;
            DMPtrShakeSay(MSBDPtrShakePack(1, disp, gDMShakeGen));
            DMPtrShakeArmIdlePoll();
            DMLog([NSString stringWithFormat:@"[ptrshake] simulated shake triggered on display %u (gen %u)", disp, gDMShakeGen]);
        }
        return YES;
    }
    return NO;
}
#endif
