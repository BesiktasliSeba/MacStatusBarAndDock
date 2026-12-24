// MPCarry.h -- iPadOS 15 only (1.9.4, 459): pointeruid's side of common/PointerCarry.h. While SpringBoard has a desktop on an external display, every event of
// the pointer goes through the crossing rule here first; on the display the arrow is a layer of ours, moved at the event itself with iPadOS's own
// spring (17 ms, no overshoot), and the real pointer waits in the iPad's middle: SpringBoard puts it there, pointeruid holds it, each with the right it has.
// Nothing here is loaded into backboardd. If pointeruid ends, iPadOS drops the hold and the layer with it and shows its pointer again; SpringBoard sees the
// pid gone and takes its shield down. Until a desktop is on the display for the first time nothing is hooked and no layer exists.
#pragma once
#if MSBD_EXT15
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#include <mach/mach_time.h>
#include <substrate.h>   // (Logos writes it in only at the first %hook, which comes later)
#include <signal.h>
#include <errno.h>
#include "../../common/PointerCarry.h"
#ifndef MSBD_CACONTEXT
#define MSBD_CACONTEXT
@interface CAContext : NSObject
+ (instancetype)remoteContextWithOptions:(NSDictionary *)o;
@property (strong) CALayer *layer; @property (readonly) uint32_t contextId;
- (void)invalidate;
@end
#endif
static MSBDCarry gCarry;
static int gCarryPlanTok, gCarryPadTok, gCarryAskTok, gCarryPlaceTok, gCarryLayerTok, gCarryHostTok, gCarryPutTok;
static CAContext *gCarryCtx; static CALayer *gCarryAt, *gCarryArt; static uint32_t gCarryArtId;   // (our layer for the display; the place; SpringBoard's arrow on it)
static id gCarryHeld; static CADisplayLink *gCarryLink; static double gCarrySaidAt; static unsigned gCarryCount, gCarryHeard;
static void MPApplyVisibility(void);
#if DEBUG
#define MPCLOG(...) MPLog([NSString stringWithFormat:@"%.3f carry: %@", CACurrentMediaTime(), [NSString stringWithFormat:__VA_ARGS__]])
#else
#define MPCLOG(...) do {} while (0)
#endif
static double MPCarrySeconds(uint64_t ticks) { static mach_timebase_info_data_t b; if (!b.denom) mach_timebase_info(&b); return (double)ticks * b.numer / b.denom / 1e9; }   // (CACurrentMediaTime's clock)

static id MPCarryService(void) { Class c = objc_getClass("BKSMousePointerService"); SEL s = NSSelectorFromString(@"sharedInstance"); return [c respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(c, s) : nil; }
// iPadOS's own pointer to where the rule wants it (c->putX, putY), out of sight. SpringBoard does it: backboardd takes this call only from a program with
// com.apple.backboardd.pointerAutomation, which SpringBoard has and pointeruid has not (from pointeruid it does nothing, measured on 15.6.1).
static void MPCarryPut(void) {
    static unsigned n; double x, y; MSBDCarryUpright(&gCarry.plan, gCarry.putX, gCarry.putY, &x, &y);
    if (isnan(x) || isnan(y)) return;
    notify_set_state(gCarryPutTok, MSBDCarryPlaceWord((MSBDCrossPoint){ MSBDCrossPad, x, y }, ++n, 0)); notify_post(MSBD_CARRY_PUT);
}
static void MPCarryPutDone(void) { notify_set_state(gCarryPutTok, 0); }   // (arrived: one still on its way does nothing any more)
// iPadOS's own hold: its pointer stands still, its events and the motion in them go on. No put is taken meanwhile, so the middle comes first (the rule's
// parking), and letting go comes before the put that brings it back. Without the hold (nil) the pointer moves unseen under SpringBoard's shield: the motion
// we count is the events' own, nothing of it is lost by that.
static void MPCarryHold(BOOL on) {
    if (!on) { id h = gCarryHeld; gCarryHeld = nil; if ([h respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(h, @selector(invalidate)); return; }
    id svc = MPCarryService(); SEL s = NSSelectorFromString(@"pointerSuppressionAssertionOnDisplay:forReason:withOptionsMask:");
    if (gCarryHeld || ![svc respondsToSelector:s]) return;
    NSString *uid = nil; @try { uid = [[objc_getClass("CADisplay") valueForKey:@"mainDisplay"] valueForKey:@"uniqueId"]; } @catch (id e) {}
    @try { gCarryHeld = ((id (*)(id, SEL, id, id, unsigned long long))objc_msgSend)(svc, s, [uid isKindOfClass:[NSString class]] && uid.length ? uid : @"<main>", @"the pointer is on the external display", 2ULL); }   // (2: hold its place)
    @catch (id e) { MPCLOG(@"hold threw %@", e); }
    MPCLOG(@"hold %@, %.1f ms after the crossing", gCarryHeld ? @"on" : @"not given", 1000 * (CACurrentMediaTime() - gCarry.since));
}
// The arrow to its place on the display. Between two events the display's own picture rate falls anywhere: each step is a spring of iPadOS's own stiffness
// added to the ones before it, worked out by the render server at each picture, so the steps come out even there. It starts 4 ms after the event happened,
// not when it reached us (a millisecond earlier or later each time): reckoned for 125 events a second on 60 Hz, 1.3 % uneven and 13 ms behind the hand;
// from the arrival 4 %; the line drawn before 1.9.4 2 %, but 16 ms behind and shown a picture later on top of that.
static double gCarryEventAt; static double gCarryLateSum, gCarryLateMax; static int gCarryLateN;   // (the event being drawn; how late they reach us, for the log)
static void MPCarryDraw(BOOL jump) {
    double x, y; MSBDCarryPixel(&gCarry.plan, gCarry.at, &x, &y);
    CGPoint was = gCarryAt.position, to = CGPointMake(x, y);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    if (gCarryAt.hidden) { gCarryAt.hidden = NO; jump = YES; }
    gCarryAt.position = to;
    if (jump) [gCarryAt removeAllAnimations];
    else if (!CGPointEqualToPoint(was, to)) {
        const double w = 2 * M_PI / 0.017;
        CASpringAnimation *a = [CASpringAnimation animationWithKeyPath:@"position"];
        a.additive = YES; a.mass = 1; a.stiffness = w * w; a.damping = 2 * w; a.duration = 0.03;
        a.fromValue = [NSValue valueWithCGPoint:CGPointMake(was.x - to.x, was.y - to.y)]; a.toValue = [NSValue valueWithCGPoint:CGPointZero];
        double now = CACurrentMediaTime(), at = gCarryEventAt + 0.004;
        if (at > now && at < now + 0.008) { a.beginTime = [gCarryAt convertTime:at fromLayer:nil]; a.fillMode = kCAFillModeBackwards; }
        [gCarryAt addAnimation:a forKey:nil];
    }
    [CATransaction commit]; [CATransaction flush];
}
// SpringBoard reads the place at each picture of the display while it changes; a note wakes it when it starts to, and at each crossing.
static void MPCarrySay(BOOL wake) {
    double now = CACurrentMediaTime();
    notify_set_state(gCarryPlaceTok, MSBDCarryPlaceWord(MSBDCrossShown(&gCarry.plan.cross, gCarry.at), ++gCarryCount, gCarryHeard));
    if (wake || now - gCarrySaidAt > 0.1) notify_post(MSBD_CARRY_PLACE);
    gCarrySaidAt = now;
}
static void MPCarryShown(void) {   // (back on the iPad for good: iPadOS's pointer is where it belongs, the display's arrow goes)
#if DEBUG
    BOOL was = gCarryHid;
#endif
    MPCarryPutDone(); gCarryHid = NO; MPApplyVisibility();
#if DEBUG
    if (was) { UIView *root = MPIvar(gMPController, "_pointerRootView"); MPCLOG(@"iPadOS's pointer is seen again (its picture hidden: %d)", root.hidden); }
#endif
    [CATransaction begin]; [CATransaction setDisableActions:YES]; gCarryAt.hidden = YES; [gCarryAt removeAllAnimations]; [CATransaction commit]; [CATransaction flush];
}
static void MPCarryStartGlide(void); static void MPCarryEnd(void);
// SpringBoard ended while the pointer was on the display (a crash, a respring, Safe Mode, where nobody of ours comes back): the pointer is the iPad's again.
static void MPCarryWatchHost(void) {
    static BOOL on; if (on) return; on = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        on = NO; if (gCarry.at.on != MSBDCrossTV) return;
        uint64_t pid = 0; notify_get_state(gCarryHostTok, &pid);
        if (pid && kill((pid_t)pid, 0) != 0 && errno == ESRCH) { MPCLOG(@"SpringBoard %llu is gone", pid); MPCarryEnd(); return; }
        MPCarryWatchHost();
    });
}
static void MPCarryAct(int did);
static void MPCarryWaits(void) {   // (MSBDCarryWait: after each crossing; one of an earlier crossing does no harm)
    for (int i = 0; i < 4; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((const double[]){ 2, 5, 10, 25 }[i] * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        int did = MSBDCarryWait(&gCarry, CACurrentMediaTime()); MPCarryAct(did);
        if (did & MSBDCarryLanded) { MPCLOG(@"no event since the crossing back: the pointer is shown"); MPCarryShown(); }
    });
}
static void MPCarryAct(int did) {   // (all but MSBDCarryLanded, which waits for iPadOS's own update)
    if (!did) return;
    BOOL onTV = gCarry.at.on == MSBDCrossTV;
    if (onTV && (did & MSBDCarryMoved)) MPCarryDraw((did & MSBDCarryToTV) != 0);
    if (did & (MSBDCarryToTV | MSBDCarryToPad)) MPCarrySay(YES); else if (onTV && (did & MSBDCarryMoved)) MPCarrySay(NO);
    if (did & MSBDCarryToTV) { gCarryHid = YES; MPApplyVisibility(); MPCarryWatchHost(); }
    if (did & MSBDCarryToPad) MPCarryHold(NO);
    if (did & MSBDCarryPut) MPCarryPut();
    if (did & MSBDCarryHold) { MPCarryPutDone(); MPCarryHold(YES); }
    if (did & (MSBDCarryToTV | MSBDCarryToPad)) MPCarryWaits();
    if (did & MSBDCarryGlides) MPCarryStartGlide();
    if (did & (MSBDCarryToTV | MSBDCarryToPad)) MPCLOG(@"to the %s at %.1f, %.1f%@", onTV ? "display" : "iPad", gCarry.at.x, gCarry.at.y, gCarry.gliding ? @" in a glide" : @"");
}
// The glide's steps, at the iPad's pictures.
@interface MPCarryGlider : NSObject @end
@implementation MPCarryGlider
- (void)tick:(CADisplayLink *)l {
    int did = MSBDCarryGlide(&gCarry, CACurrentMediaTime()); MPCarryAct(did); if (did & MSBDCarryLanded) MPCarryShown();
    if (!gCarry.gliding) { [l invalidate]; if (gCarryLink == l) gCarryLink = nil; }
}
@end
static void MPCarryStartGlide(void) {
    [gCarryLink invalidate];
    static MPCarryGlider *g; if (!g) g = [MPCarryGlider new];
    gCarryLink = [CADisplayLink displayLinkWithTarget:g selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gCarryLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [gCarryLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

// ---- the events ----
static void (*o_MPCarryEvent)(id, SEL, id, void *);
static BOOL (*o_MPCarryDecelerate)(id, SEL, void *, void *);
static id (*gCarryAttrs)(void *); static double (*gCarryFloat)(void *, uint32_t); static long (*gCarryInt)(void *, uint32_t); static uint64_t (*gCarryStamp)(void *);
static BOOL gCarryFloats; static SEL gCarrySelX, gCarrySelY, gCarrySelFingers, gCarrySelRate;   // (gCarryFloats: the motion's numbers are floats, not doubles)
static double MPCarryNumber(id a, SEL s) { return gCarryFloats ? ((float (*)(id, SEL))objc_msgSend)(a, s) : ((double (*)(id, SEL))objc_msgSend)(a, s); }
static void MPCarryEvent(id self, SEL _cmd, id from, void *event) {
    int did = 0;
    if (event && gCarry.plan.on) {
        id a = gCarryAttrs(event);
        if ([a respondsToSelector:gCarrySelX] && [a respondsToSelector:gCarrySelY]) {   // (another kind of event has none)
            double rate = gCarrySelRate ? ((double (*)(id, SEL))objc_msgSend)(self, gCarrySelRate) : 0;
            if (!(rate > 0.9 && rate < 0.999)) rate = MSBDGlideRate(1);
            int fingers = [a respondsToSelector:gCarrySelFingers] ? (int)((long long (*)(id, SEL))objc_msgSend)(a, gCarrySelFingers) : 0;
            gCarryEventAt = MPCarrySeconds(gCarryStamp(event));
            double late = CACurrentMediaTime() - gCarryEventAt; gCarryLateSum += late; gCarryLateMax = MAX(gCarryLateMax, late); gCarryLateN++;
            did = MSBDCarryEvent(&gCarry, gCarryFloat(event, 0x110000), gCarryFloat(event, 0x110001), MPCarryNumber(a, gCarrySelX), MPCarryNumber(a, gCarrySelY),
                                 gCarryEventAt, gCarryInt(event, 0x110003) != 0, fingers, rate);
            MPCarryAct(did);
            gCarryEventAt = 0;
            if (did & (MSBDCarryToTV | MSBDCarryToPad)) { MPCLOG(@"%d events since the last crossing reached us %.1f ms after they happened, %.1f at most, on %@ thread", gCarryLateN, 1000 * gCarryLateSum / MAX(1, gCarryLateN), 1000 * gCarryLateMax, [NSThread isMainThread] ? @"the main" : @"ANOTHER"); gCarryLateSum = gCarryLateMax = 0; gCarryLateN = 0; }
        }
    }
    o_MPCarryEvent(self, _cmd, from, event);
    if (did & MSBDCarryLanded) MPCLOG(@"iPadOS's pointer is there, %.1f ms after the crossing, %.2f points behind the hand", 1000 * (gCarry.last - gCarry.since), gCarry.landOff);
    if (did & MSBDCarryLanded) MPCarryShown();   // (iPadOS has moved its pointer's picture to the new place now)
}
static BOOL MPCarryDecelerate(id self, SEL _cmd, void *event, void *before) {   // (iPadOS's own glide of the held pointer: ours goes instead)
    if (gCarry.plan.on && (gCarry.at.on == MSBDCrossTV || gCarry.gliding || gCarry.landing)) return YES;
    return o_MPCarryDecelerate(self, _cmd, event, before);
}
static BOOL MPCarryInstall(void) {   // (once; all of it is there and as read from 15.6.1, or nothing is hooked)
    static BOOL done, ok; if (done) return ok; done = YES;
    gCarryAttrs = dlsym(RTLD_DEFAULT, "BKSHIDEventGetPointerAttributes"); gCarryFloat = dlsym(RTLD_DEFAULT, "IOHIDEventGetFloatValue");
    gCarryInt = dlsym(RTLD_DEFAULT, "IOHIDEventGetIntegerValue"); gCarryStamp = dlsym(RTLD_DEFAULT, "IOHIDEventGetTimeStamp");
    Class c = objc_getClass("PUIDPointerController"), at = objc_getClass("BKSHIDEventPointerAttributes");
    SEL ev = NSSelectorFromString(@"pointerEventStreamProvider:didReceivePointerEvent:"), de = NSSelectorFromString(@"_performDecelerationAnimationWithPointerParentEvent:previousEvent:"), ra = NSSelectorFromString(@"_decelerationRate");
    gCarrySelX = NSSelectorFromString(@"acceleratedRelativePositionX"); gCarrySelY = NSSelectorFromString(@"acceleratedRelativePositionY"); gCarrySelFingers = NSSelectorFromString(@"fingerDownCount");
    Method me = c ? class_getInstanceMethod(c, ev) : NULL, md = c ? class_getInstanceMethod(c, de) : NULL, mr = c ? class_getInstanceMethod(c, ra) : NULL, mx = at ? class_getInstanceMethod(at, gCarrySelX) : NULL;
    char x = mx ? method_getTypeEncoding(mx)[0] : 0, r = mr ? method_getTypeEncoding(mr)[0] : 0, b = md ? method_getTypeEncoding(md)[0] : 0;
    if (!gCarryAttrs || !gCarryFloat || !gCarryInt || !gCarryStamp || !me || method_getNumberOfArguments(me) != 4 || !md || method_getNumberOfArguments(md) != 4 || (b != 'B' && b != 'c') || (x != 'd' && x != 'f')) {
        MPCLOG(@"not as expected here (event %d, glide %d, motion %c): SpringBoard keeps its own way", me != NULL, md != NULL, x ?: '-'); return NO; }
    gCarryFloats = x == 'f'; if (r == 'd') gCarrySelRate = ra;
    MSHookMessageEx(c, ev, (IMP)MPCarryEvent, (IMP *)&o_MPCarryEvent); MSHookMessageEx(c, de, (IMP)MPCarryDecelerate, (IMP *)&o_MPCarryDecelerate);
    return ok = o_MPCarryEvent != NULL && o_MPCarryDecelerate != NULL;
}
static BOOL MPCarryLayer(void) {   // (our layer for the display, once; its number and our pid to SpringBoard)
    if (gCarryCtx) return YES;
    Class c = objc_getClass("CAContext"), h = objc_getClass("CALayerHost");
    if (!h || ![c respondsToSelector:@selector(remoteContextWithOptions:)]) return NO;
    gCarryCtx = [c remoteContextWithOptions:@{}]; if (!gCarryCtx.contextId) { gCarryCtx = nil; return NO; }
    CALayer *root = [CALayer layer]; gCarryAt = [CALayer layer]; gCarryArt = [h layer];
    gCarryAt.anchorPoint = gCarryArt.anchorPoint = CGPointZero; gCarryAt.hidden = YES;
    [gCarryAt addSublayer:gCarryArt]; [root addSublayer:gCarryAt]; gCarryCtx.layer = root;
    [CATransaction flush];
    notify_set_state(gCarryPlaceTok, MSBDCarryPlaceWord((MSBDCrossPoint){ MSBDCrossPad, 0, 0 }, ++gCarryCount, 0));   // (what an earlier pointeruid said is over)
    return YES;
}
static void MPCarryEnd(void) { MSBDCarryPlan none = { 0 }; MPCarryAct(MSBDCarrySetPlan(&gCarry, none)); MPCarryShown(); }
static void MPCarryPlanRead(void) {
    uint64_t plan = 0, pad = 0; notify_get_state(gCarryPlanTok, &plan); notify_get_state(gCarryPadTok, &pad);
    if (!(plan & 1) && !gCarryCtx) return;   // (no desktop on an external display since we started: nothing of this exists)
    // (said before the first of it runs: if that ended us, SpringBoard sees whose pid is gone and stops asking, MSBD_CARRY_FALLS)
    if ((plan & 1) && !gCarryCtx) { notify_set_state(gCarryLayerTok, MSBDCarryLayerWord(0, getpid())); notify_post(MSBD_CARRY_LAYER); }
    if ((plan & 1) && (!MPCarryInstall() || !MPCarryLayer())) return;
    if (plan & 1) {
        static BOOL said; if (!said) { said = YES; notify_set_state(gCarryLayerTok, MSBDCarryLayerWord(gCarryCtx.contextId, getpid())); notify_post(MSBD_CARRY_LAYER); MPCLOG(@"layer %u said", gCarryCtx.contextId); }
    }
    uint32_t art = (uint32_t)pad;
    if (art != gCarryArtId) { gCarryArtId = art; [CATransaction begin]; [CATransaction setDisableActions:YES]; [gCarryArt setValue:@(art) forKey:@"contextId"]; [CATransaction commit]; }
    int did = MSBDCarrySetPlan(&gCarry, MSBDCarryPlanOf(plan, pad));
    MPCarryAct(did); if ((did & MSBDCarryLanded) || (gCarryHid && !gCarry.plan.on)) MPCarryShown();   // (without a plan the pointer is never out of sight)
}
static void MPCarryAskRead(void) {
    uint64_t w = 0; notify_get_state(gCarryAskTok, &w); if (!(w & 1)) return;
    gCarryHeard = MSBDCarryCountOf(w);
    MPCarryAct(MSBDCarryAsk(&gCarry, MSBDCarryPlaceOf(w), CACurrentMediaTime())); MPCarrySay(YES);
}
static void MPCarryOpen(void) {   // (from the constructor, iPadOS 15 only)
    if (notify_register_check(MSBD_CARRY_PAD, &gCarryPadTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_CARRY_PLACE, &gCarryPlaceTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_CARRY_PUT, &gCarryPutTok) != NOTIFY_STATUS_OK
        || notify_register_check(MSBD_CARRY_LAYER, &gCarryLayerTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_CARRY_HOST, &gCarryHostTok) != NOTIFY_STATUS_OK) return;
    notify_register_dispatch(MSBD_CARRY_PLAN, &gCarryPlanTok, dispatch_get_main_queue(), ^(int t) { MPCarryPlanRead(); });
    notify_register_dispatch(MSBD_CARRY_ASK, &gCarryAskTok, dispatch_get_main_queue(), ^(int t) { MPCarryAskRead(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MPCarryPlanRead(); });   // (a desktop already there: pointeruid was started again)
}
#endif
