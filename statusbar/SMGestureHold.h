// SMGestureHold.h -- a switcher gesture's stage is left alone until the gesture's transition is over (1.4.5, GitHub issue #7). Included by
// SMEngineAPI.h just before the stage writes it gates (DMSMReplaceStage, DMSMRequestPlan); the finalize paths (SMHome.h, SMDesktop.h, SMLimit.h)
// and DMSMWindowAction (StatusBar.x) ask it too. Plain Objective-C (the Mac tests include SMEngineAPI.h); SpringBoard's side -- the gesture
// transaction's hooks -- is SMGestureHook.h.
// SpringBoard's Home gesture takes the stage under the finger as it begins (-[SBHomeGestureSwitcherModifier _selectedAppLayout], Reduce Motion's
// modifier the same) and, until the gesture's workspace transaction is over, finds that stage again with -indexOfObject: in the switcher's list,
// with no not-found check (-appLayoutsToCacheSnapshots -> -appLayoutsToCacheSnapshotsWithVisibleRange:{index, 1}...; 16.7.7 SpringBoard +0x581074
// and +0x20a2b0, disassembled). A stage that left the list meanwhile gives NSNotFound -> -[NSArray subarrayWithRange:] throws -> SIGABRT (iPad 2
// 16.7.7, 13 Oct; 16.1.1 asserts in the same method instead, SBHomeGestureSwitcherModifier.m:1358, issue #7). A stage leaves the list when a stage
// sharing a window with it is put in front (-[SBMainSwitcherControllerCoordinator _addAppLayoutToFront:removeAppLayout:] drops every stage that
// -containsAnyItemFromSet: of the new one -- one window, one stage) or when it is replaced in the model (-replaceAppLayout:withAppLayout:).
// So while a gesture's transaction runs, no write of ours changes a stage it holds: the stage on screen when it began and the stages its own end
// comes from and goes to. Such a write waits for the transaction's end (DMSMAfterGesture) and then runs as it would have; writes that touch no
// held stage (another Mac Switcher desktop's windows) go ahead at once.
#pragma once
#ifndef DMSM_GH_LINK
#define DMSM_GH_LINK static   // (1.9.0.0 M08 split: the Stage Manager module's unit that owns this header defines it once for all its files; elsewhere -- the Mac tests, one file -- file-local as before)
#endif
#include <QuartzCore/QuartzCore.h>   // (CACurrentMediaTime)
#include "SMGestureCap.h"            // (a window's live resize that never completes: let go a moment after its finger lifted, 1.8.0 item 7)
#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { } while (0)   // (the Mac tests that build SMEngineAPI.h; StatusBar.x's own marker is the one that ships)
#endif

DMSM_GH_LINK NSHashTable *gSMGestureTxs;                       // (the gesture transactions running now: SpringBoard's, weak)
DMSM_GH_LINK NSMutableSet<NSString *> *gSMGestureHeld;         // (the windows of the stages they hold: their identifiers)
DMSM_GH_LINK NSMutableArray<NSArray *> *gSMAfterGesture;       // (the writes waiting for their end: @[what, block, when queued, the user's own])
DMSM_GH_LINK CFTimeInterval gSMGestureSince = 0;
DMSM_GH_LINK BOOL gSMGestureHooked = NO;                       // (the transaction's begin and end are seen: else the fallback below)
DMSM_GH_LINK CFTimeInterval gSMGestureFallbackUntil = 0;       // (no hooks: a gesture's own end counts as running for a moment -- see DMSMGestureLive)
static const CFTimeInterval kSMAfterGestureMaxWait = 3.0;   // (a write of the engine's own still waiting this long is no longer what the user wants;
                                                             //  the user's own actions have no such limit: DMSMAfterGestureUsers)
static const CFTimeInterval kSMGestureFallbackHold = 1.2;
DMSM_GH_LINK NSSet *DMSMCardsHeld(void);                       // (SMCards.h: the stages the main switcher's gesture modifiers hold now; nil: none)
DMSM_GH_LINK CFTimeInterval gSMGestureEndedAt = 0;             // (the last gesture's transaction ended then: DMSMGestureModifierHolds)
static const CFTimeInterval kSMModifierHoldMax = 5.0;

DMSM_GH_LINK void DMSMGestureFlushSoon(void);
DMSM_GH_LINK void DMSMGestureFlush(void);
// A transaction's getter of no arguments with that return type ('@', 'B'): asked only when it is there in that shape.
DMSM_GH_LINK BOOL DMSMGTGetter(id t, SEL s, char ret) {
    Method m = t ? class_getInstanceMethod(object_getClass(t), s) : NULL;
    if (!m || method_getNumberOfArguments(m) != 2) return NO;
    char r[8] = {0};
    method_getReturnType(m, r, sizeof r);
    return r[0] == ret;
}
// Whether a gesture transaction still holds its stage (SMGestureCap.h): a live resize (-isLiveResize, SBFluidSwitcherGestureWorkspaceTransaction's)
// is let go once its finger -- the state of its own recognizer, SBSystemGestureWorkspaceTransaction's -gestureRecognizer: began or changed is
// down -- has been up for the cap; every other transaction holds until SpringBoard completes it (DMSMGTDidComplete) or drops it. 16.7.7's shapes,
// read on the iPad 2; a getter missing or of another shape keeps today's wait, and so does a recognizer that is not there or does not answer -state
// (the finger counts as down: SMGestureCap.h MSBDGestureFingerDown).
static const void *kSMGTUpSinceKey = &kSMGTUpSinceKey;
#if DEBUG
DMSM_GH_LINK NSMutableArray *gSMGTStuck;   // (debug /tmp/msb-gesture-stuck: a live resize SpringBoard completed, kept as one that never did -- the 18.5 story)
#endif
DMSM_GH_LINK BOOL DMSMGestureTxHolds(id t, BOOL complete) {
#if DEBUG
    if (complete && [gSMGTStuck containsObject:t]) complete = NO;
    if (DMTestFlag("/tmp/msb-gesture-nocap")) return !complete;   // (debug: as before 1.8.0, no cap)
#endif
    SEL lr = NSSelectorFromString(@"isLiveResize"), gr = NSSelectorFromString(@"gestureRecognizer"), st = NSSelectorFromString(@"state");
    BOOL live = !complete && DMSMGTGetter(t, lr, 'B') && ((BOOL (*)(id, SEL))objc_msgSend)(t, lr);
    if (!live) return MSBDGestureTxHolds(complete, NO, YES, 0, 0);
    BOOL down = YES;
    if (DMSMGTGetter(t, gr, '@')) {
        id r = ((id (*)(id, SEL))objc_msgSend)(t, gr);
        BOOL readable = r && [r respondsToSelector:st];
        down = MSBDGestureFingerDown(readable, readable ? ((long long (*)(id, SEL))objc_msgSend)(r, st) : 0);   // (began, changed: on it; possible, ended, cancelled, failed: up; no recognizer: down)
    }
    CFTimeInterval now = CACurrentMediaTime();
    double up = MSBDGestureUpSince(down, [objc_getAssociatedObject(t, kSMGTUpSinceKey) doubleValue], now);
    objc_setAssociatedObject(t, kSMGTUpSinceKey, up > 0 ? @(up) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (MSBDGestureTxHolds(complete, YES, down, up, now)) return YES;
#if DEBUG
    [gSMGTStuck removeObject:t];
#endif
    DM_FEATURE_MARK("sm-gesture-lifted-cap");
    DMLog([NSString stringWithFormat:@"[smgesture] SpringBoard's %@ has not completed %.1f s after its finger lifted: it no longer holds its stage, the %lu write(s) waiting for it run", NSStringFromClass(object_getClass(t)), now - up, (unsigned long)gSMAfterGesture.count]);
    return NO;
}
// While writes wait for a live resize, its hold is looked at again every half second: the cap lets them go without a write or a gesture asking.
DMSM_GH_LINK BOOL gSMGestureWatchSoon = NO;
DMSM_GH_LINK BOOL DMSMGestureLive(void);
DMSM_GH_LINK void DMSMGestureWatchCap(void) {
    if (gSMGestureWatchSoon || !gSMGestureHooked || !gSMAfterGesture.count) return;
    gSMGestureWatchSoon = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gSMGestureWatchSoon = NO;
        if (gSMAfterGesture.count && DMSMGestureLive()) DMSMGestureWatchCap();   // (DMSMGestureLive runs the writes once the last transaction let go)
    });
}
DMSM_GH_LINK NSSet<NSString *> *DMSMStageWindowIds(id stage) {
    NSMutableSet<NSString *> *ids = [NSMutableSet set];
    for (id it in DMSMStageItemsMap(stage)) { NSString *u = DMSMItemUid(it); if (u) [ids addObject:u]; }
    return ids;
}
// A gesture's transaction is running now (also: the fallback's moment after a gesture's own end, when the hooks are not there).
DMSM_GH_LINK BOOL DMSMGestureLive(void) {
    if (!gSMGestureHooked) return CACurrentMediaTime() < gSMGestureFallbackUntil;
    // (a transaction counts as long as it is there and not complete -- however long the finger stays down: SpringBoard's gesture holds its stage
    //  all that time. One that completed without our end hook, or went away, is dropped; then the writes it held run -- else they waited for the
    //  next gesture: review of r5)
    NSUInteger n = 0, dropped = 0;
    for (id t in gSMGestureTxs.allObjects) {
        SEL done = NSSelectorFromString(@"isComplete");
        BOOL complete = [t respondsToSelector:done] && ((BOOL (*)(id, SEL))objc_msgSend)(t, done);
        if (!DMSMGestureTxHolds(t, complete)) { [gSMGestureTxs removeObject:t]; dropped++; continue; }   // (complete, or a live resize up long enough)
        n++;
    }
    if (dropped) gSMGestureEndedAt = CACurrentMediaTime();
    static NSUInteger lastN = 0;
    BOOL ended = lastN > 0 && n == 0 && (dropped || gSMGestureTxs.count == 0);
    lastN = n;
    if (ended && gSMAfterGesture.count) dispatch_async(dispatch_get_main_queue(), ^{ DMSMGestureFlush(); });
    return n > 0;
}
DMSM_GH_LINK void DMSMGestureHold(id stage) {   // (a stage the running gesture holds: its windows)
    if (!DMSMIsStage(stage) || !DMSMGestureLive()) return;
    if (!gSMGestureHeld) gSMGestureHeld = [NSMutableSet set];
    [gSMGestureHeld unionSet:DMSMStageWindowIds(stage)];
}
DMSM_GH_LINK BOOL DMSMGestureHoldsAny(NSSet<NSString *> *ids) {
    return ids.count && DMSMGestureLive() && [gSMGestureHeld intersectsSet:ids];
}
DMSM_GH_LINK BOOL DMSMGestureHoldsStage(id stage) { return DMSMIsStage(stage) && DMSMGestureHoldsAny(DMSMStageWindowIds(stage)); }
// The gesture's transaction is over, its modifier is not (GitHub #12, 16.3.1): after a hold into the App Switcher SpringBoard's modifier stays in the main
// switcher's tree until the switcher has settled and goes on looking its stage up in the list with no not-found check (-[SBHomeGestureToSwitcherSwitcherModifier
// appLayoutsToCacheSnapshots]). A card tapped in that moment, joined to the desktop, made a new stage sharing the held stage's windows: SpringBoard dropped the
// held one, and the range exception followed. So a stage a gesture's modifier holds counts as held (DMSMCardsHeld, the reading the App Switcher's cards use) --
// for a few seconds after a gesture's end only: a modifier kept for good (an iPadOS not read) holds nothing back.
DMSM_GH_LINK BOOL DMSMGestureModifierHolds(void) {
    if (gSMGestureEndedAt <= 0 || CACurrentMediaTime() - gSMGestureEndedAt > kSMModifierHoldMax) return NO;
    return DMSMCardsHeld().count > 0;
}
// A transition context that is a switcher gesture's own end ("FinalFluidSwitcherGestureAction", read on 16.7.7), or any context while one runs or while its
// modifier still holds a stage (above).
DMSM_GH_LINK BOOL DMSMGestureCtx(id ctx) {
    if (DMSMGestureLive()) return YES;
    if (DMSMGestureModifierHolds()) {
        DMLog(@"[smgesture] the gesture's transaction is over, its modifier still holds a stage: this context counts as the gesture's");
        return YES;
    }
    SEL rq = NSSelectorFromString(@"request"), lb = NSSelectorFromString(@"eventLabel");
    id req = ctx && [ctx respondsToSelector:rq] ? ((id (*)(id, SEL))objc_msgSend)(ctx, rq) : nil;
    id label = req && [req respondsToSelector:lb] ? ((id (*)(id, SEL))objc_msgSend)(req, lb) : nil;
    BOOL final = [label isKindOfClass:[NSString class]] && [label isEqualToString:@"FinalFluidSwitcherGestureAction"];
    if (final && !gSMGestureHooked) gSMGestureFallbackUntil = CACurrentMediaTime() + kSMGestureFallbackHold;
    return final;
}
// The write runs once no gesture's transaction runs: queued in order while one does, else on the next turn of the main queue (never inside the
// SpringBoard call we were asked from -- the 1.4.1 "21:32" lesson).
DMSM_GH_LINK BOOL DMSMAfterGestureIsUsers(NSArray *w) { return w.count > 3 && [w[3] boolValue]; }
DMSM_GH_LINK void DMSMAfterGestureAs(NSString *what, dispatch_block_t block, BOOL users) {
    if (!block) return;
    if (!gSMAfterGesture) gSMAfterGesture = [NSMutableArray array];
    [gSMAfterGesture addObject:@[what ?: @"a write", [block copy], @(CACurrentMediaTime()), @(users)]];
    DMLog([NSString stringWithFormat:@"[smgesture] %@: right after the switcher gesture's transition (it holds that stage)%@", what ?: @"a write", users ? @" -- the user's own: kept until it can run" : @""]);
    DMSMGestureFlushSoon();
}
DMSM_GH_LINK void DMSMAfterGesture(NSString *what, dispatch_block_t block) { DMSMAfterGestureAs(what, block, NO); }
// The same, once per gesture: SpringBoard finalizes a transition's context more than once (two "roles already set" lines per transition), and
// each would queue the same join or Home again -- the later one replaces the earlier (the iPad 2 asked for the same join twice, r1).
DMSM_GH_LINK void DMSMAfterGestureOnce(NSString *what, dispatch_block_t block) {
    for (NSArray *w in [gSMAfterGesture copy]) if ([w[0] isEqualToString:what] && !DMSMAfterGestureIsUsers(w)) [gSMAfterGesture removeObject:w];
    DMSMAfterGesture(what, block);
}
// The user's own action -- a real Home (an empty Mac Switcher desktop, the desktop's last window), a window's red or yellow light, Force Quit, the
// Window menu --: never dropped. It waits for the end of the gesture's transition whatever the time (no kSMAfterGestureMaxWait), a gesture that
// begins before it ran just pushes it back to that gesture's end (DMSMGTBegin), and the same action asked for again meanwhile (a second click on
// the same light) is one action: the first one stands (1.5.2 logic test L3, code review CR3: both runs saw "the last window", both asked for a
// real Home, and the second acted on a window already closing). Only the user's own queued actions count as the same: the engine's queued write of
// that name (its own "removeFromSet on K", say) can still be left after kSMAfterGestureMaxWait -- merged into it, the user's yellow light went with
// it (1.5.2 logic recheck R2).
DMSM_GH_LINK void DMSMAfterGestureUsers(NSString *what, dispatch_block_t block) {
    for (NSArray *w in gSMAfterGesture) if (DMSMAfterGestureIsUsers(w) && [w[0] isEqualToString:what]) { DMLog([NSString stringWithFormat:@"[smgesture] %@: asked for again while it waits -- one action", what]); return; }
    DMSMAfterGestureAs(what, block, YES);
}
DMSM_GH_LINK void DMSMGestureFlush(void) {
    if (DMSMGestureLive()) {   // (another gesture began meanwhile: its end flushes; without the hooks, the moment after it)
        if (!gSMGestureHooked) DMSMGestureFlushSoon();
        return;
    }
    if (gSMAfterGesture.count && DMSMGestureModifierHolds()) {   // (its modifier still holds a stage: a write now would drop that stage from under it -- GitHub #12)
        static BOOL again = NO;
        if (!again) {
            again = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ again = NO; DMSMGestureFlush(); });
        }
        return;
    }
    gSMGestureHeld = nil;
    NSArray<NSArray *> *todo = gSMAfterGesture;
    gSMAfterGesture = nil;
    CFTimeInterval now = CACurrentMediaTime();
    for (NSArray *w in todo) {
        if (!DMSMAfterGestureIsUsers(w) && now - [w[2] doubleValue] > kSMAfterGestureMaxWait) { DMLog([NSString stringWithFormat:@"[smgesture] %@: asked for %.1f s ago -- left", w[0], now - [w[2] doubleValue]]); continue; }
        @try { ((dispatch_block_t)w[1])(); }
        @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[smgesture] %@ after the gesture failed: %@", w[0], e.reason]); }
    }
}
DMSM_GH_LINK void DMSMGestureFlushSoon(void) {
    if (!gSMAfterGesture.count) return;
    if (gSMGestureHooked) { if (!DMSMGestureLive()) dispatch_async(dispatch_get_main_queue(), ^{ DMSMGestureFlush(); }); else DMSMGestureWatchCap(); return; }
    CFTimeInterval wait = MAX(0.0, gSMGestureFallbackUntil - CACurrentMediaTime());
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((wait + 0.02) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMGestureFlush(); });
}
