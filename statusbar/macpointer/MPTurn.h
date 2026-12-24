// MPTurn.h -- iPadOS 16 to 18 (1.9.5, 520): pointeruid's side of common/TVTurnPointer.h, the pointer while an extended display stands turned. Every event of
// the pointer's comes by here before iPadOS's own code: the rule says where the hand has the pointer, the event gets that place, so the arrow is drawn there
// and nowhere else, and iPadOS's pointer is put there by the call pointeruid itself uses for its glide -- in the desktop's own upright points, iPadOS turns
// them into the panel's. Nothing is loaded into backboardd. Until SpringBoard says a turned display for the first time, nothing is hooked here.
#pragma once
#if MSBD_TV_TURN
#import <objc/message.h>
#include <substrate.h>
#include <signal.h>
#include <errno.h>
#include <mach/mach_time.h>
#include "../../common/TVTurnPointer.h"
static MSBDTurn gTurn; static MSBDTurnSure gTurnSure; static int gTurnWay;   // (gTurnWay: the way SpringBoard wants; gTurn has the one that is on)
static int gTurnPlanTok, gTurnPadTok, gTurnHandTok, gTurnHostTok, gTurnHereTok, gTurnLiveTok, gTurnBeatTok, gTurnHandSaid;
static struct { uint32_t cid; int on; } gTurnCids[2]; static unsigned gTurnCidN;   // (the contexts of the last events, and whose they are)
static void (*o_MPTurnEvent)(id, SEL, id, void *); static uint64_t (*gTurnStamp)(void *); static MSBDTurnBeat gTurnBeat;
static id (*gTurnAttrs)(void *); static double (*gTurnFloat)(void *, uint32_t); static void (*gTurnSetFloat)(void *, uint32_t, double);
static SEL gTurnSelX, gTurnSelY, gTurnSelToken, gTurnSelCid, gTurnSelContext, gTurnSelPut; static BOOL gTurnFloats;   // (gTurnFloats: the motion's numbers are floats)
#if DEBUG
static long (*gTurnInt)(void *, uint32_t); static BOOL gTurnSays;   // (plan bit 60, debug builds: a line for each event)
static void MPTurnAt(int on, double x, double y) {   // (for the lab's driver: which display, 8ths of a point + 4096, a count)
    static int tok; static uint64_t n; if (!tok && notify_register_check("com.besiktasliseba.macpointer.turnat", &tok) != NOTIFY_STATUS_OK) return;
    notify_set_state(tok, 1ull << 63 | (uint64_t)(on == MSBDCrossTV) << 62 | (++n & 0x3fff) << 40 | ((uint64_t)((x + 4096) * 8) & 0xfffff) << 20 | ((uint64_t)((y + 4096) * 8) & 0xfffff));
}
static void MPTurnInPictures(id self) {   // (and the arrow in the pictures taken of a display: iPadOS keeps it out of them)
    static BOOL now; if (now == gTurnSays) return; now = gTurnSays;
    NSDictionary *all = MPIvar(self, "_displayContextsByDisplay"); SEL b = NSSelectorFromString(@"_bindingLayer"), m = NSSelectorFromString(@"setDisableUpdateMask:");
    for (id c in all.allValues) {
        id w = MPIvar(c, "_pointerRenderingWindow"), l = [w respondsToSelector:b] ? ((id (*)(id, SEL))objc_msgSend)(w, b) : nil;
        if ([l respondsToSelector:m]) { ((void (*)(id, SEL, unsigned))objc_msgSend)(l, m, now ? 0 : 0x20); [CATransaction flush]; }
    }
}
#endif

static NSString *MPTurnNameOf(id context) {   // (the external display's identifier; nil for the iPad's own, as iPadOS passes it)
    id d = MPIvar(context, "_display"); SEL s = @selector(hardwareIdentifier);
    NSString *n = [d respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(d, s) : nil;
    return [n isKindOfClass:[NSString class]] && n.length ? n : nil;
}
static void MPTurnHand(void) {   // (for way 1's program: which turn the motion gets now)
    int t = MSBDTurnHandNow(&gTurn); if (t == gTurnHandSaid) return;
    gTurnHandSaid = t; notify_set_state(gTurnHandTok, (uint64_t)t); notify_post(MSBD_TURN_HAND);
}
static void MPTurnHere(void) { notify_set_state(gTurnHereTok, gTurnSure.here ? (uint64_t)getpid() : 0); notify_post(MSBD_TURN_HERE); }   // (SpringBoard moves the display out of iPadOS's reach only with this)
static void MPTurnLive(void) {   // (way 1's program has started or ended; its end is seen here as well, should nobody be left to say so)
    static dispatch_source_t end; static uint64_t of, gone;
    uint64_t pid = 0; notify_get_state(gTurnLiveTok, &pid); if (pid && (pid == gone || (kill((pid_t)pid, 0) != 0 && errno == ESRCH))) pid = 0;
    if (pid != of) {
        if (end) { dispatch_source_cancel(end); end = nil; }
        of = pid;
        if (pid) {
            end = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
            dispatch_source_set_event_handler(end, ^{ gone = pid; MPTurnLive(); }); dispatch_resume(end);
        }
    }
    MSBDTurnSetWay(&gTurn, gTurnWay && pid); MPTurnHand();
#if DEBUG
    MPLog([NSString stringWithFormat:@"turn: the program %llu, way %d", pid, gTurn.plan.way]);
#endif
}
// SpringBoard ended with a turned display (a crash, Safe Mode, our part taken out): its word stays, the display lies again. Asked whenever a display shows
// a context not seen before, and SpringBoard's end makes all of them new.
static BOOL MPTurnHostGone(void) { uint64_t pid = 0; notify_get_state(gTurnHostTok, &pid); return !pid || (kill((pid_t)pid, 0) != 0 && errno == ESRCH); }
static int MPTurnDisplayOf(id self, id attributes) {   // MSBDCrossPad, MSBDCrossTV, -1 = not known
    id token = [attributes respondsToSelector:gTurnSelToken] ? ((id (*)(id, SEL))objc_msgSend)(attributes, gTurnSelToken) : nil;
    uint32_t cid = [token respondsToSelector:gTurnSelCid] ? ((uint32_t (*)(id, SEL))objc_msgSend)(token, gTurnSelCid) : 0;
    if (!cid) return -1;
    for (int i = 0; i < 2; i++) if (gTurnCids[i].cid == cid) return gTurnCids[i].on;
    if (MPTurnHostGone()) { MSBDTurnPlan none = { 0 }; MSBDTurnSetPlan(&gTurn, none); MPTurnHand(); return -1; }
    id c = ((id (*)(id, SEL, uint32_t))objc_msgSend)(self, gTurnSelContext, cid); if (!c) return -1;
    int on = MPTurnNameOf(c) ? MSBDCrossTV : MSBDCrossPad;
    unsigned i = gTurnCidN++ & 1; gTurnCids[i].cid = cid; gTurnCids[i].on = on;
    return on;
}
static void MPTurnPut(id self) {   // (iPadOS's pointer to where the rule has it)
    static id svc; static Class pc;
    if (!svc) { Class c = objc_getClass("BKSMousePointerService"); svc = ((id (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(@"sharedInstance")); pc = objc_getClass("BKSContextRelativePoint"); }
    NSDictionary *all = MPIvar(self, "_displayContextsByDisplay"); if (![all isKindOfClass:[NSDictionary class]]) return;
    for (id c in all.allValues) {
        NSString *name = MPTurnNameOf(c); if ((name != nil) != (gTurn.at.on == MSBDCrossTV)) continue;
        id w = MPIvar(c, "_pointerRenderingWindow"); SEL s = @selector(_contextId);
        uint32_t cid = [w respondsToSelector:s] ? ((uint32_t (*)(id, SEL))objc_msgSend)(w, s) : 0; if (!cid) return;
        CGPoint p = CGPointMake(gTurn.at.x, gTurn.at.y);
        if (!name) { MSBDTVPt u = MSBDTurnUpright(&gTurn.plan, p.x, p.y); p = CGPointMake(u.x, u.y); }
        id at = ((id (*)(id, SEL, CGPoint, uint32_t))objc_msgSend)([pc alloc], NSSelectorFromString(@"initWithPoint:contextID:"), p, cid);
        if (at) ((void (*)(id, SEL, id, id, id, int))objc_msgSend)(svc, gTurnSelPut, at, name, nil, -1);
        return;
    }
}
static double MPTurnMotion(id a, SEL s) { return gTurnFloats ? ((float (*)(id, SEL))objc_msgSend)(a, s) : ((double (*)(id, SEL))objc_msgSend)(a, s); }
static void MPTurnTake(id self, void *event) {
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    id a = gTurnAttrs(event); if (![a respondsToSelector:gTurnSelX] || ![a respondsToSelector:gTurnSelY]) return;   // (another kind of event has none)
    int on = MPTurnDisplayOf(self, a); if (on < 0) { if (gTurn.plan.on && MSBDTurnSureNow(&gTurnSure, 0, 0)) MPTurnHere(); return; }
    double x = gTurnFloat(event, 0x110000), y = gTurnFloat(event, 0x110001), t = (double)mach_absolute_time() * tb.numer / tb.denom / 1e9;
    MSBDTVPt p = { x, y }, d = { MPTurnMotion(a, gTurnSelX), MPTurnMotion(a, gTurnSelY) };
#if DEBUG
    if (gTurnSays) MPTurnInPictures(self);
    if (!gTurn.plan.on) {   // (Standard: iPadOS's own way, to compare with)
        MPLog([NSString stringWithFormat:@"T %.4f %.4f %d %.2f %.2f %.2f %.2f -1 0 0 0 %ld 0", gTurnStamp ? (double)gTurnStamp(event) * tb.numer / tb.denom / 1e9 : 0, t, on, x, y, d.x, d.y, gTurnInt ? gTurnInt(event, 0x110003) : -1]);
        MPTurnAt(on, x, y); return;
    }
#endif
    if (on == MSBDCrossPad) p = MSBDTurnHeld(&gTurn.plan, x, y);
    if (gTurnHandSaid) {
        if ((d.x != 0 || d.y != 0) && gTurnStamp) { uint64_t w = MSBDTurnBeatAt(&gTurnBeat, (uint64_t)((double)gTurnStamp(event) * tb.numer / tb.denom)); if (w) notify_set_state(gTurnBeatTok, w); }
        d = MSBDTVMotionFromPanel(gTurnHandSaid, d);   // (turned before iPadOS saw it: back to the hand's)
    }
    int did = MSBDTurnEvent(&gTurn, on, p.x, p.y, d.x, d.y, t);
    if (did & MSBDTurnPlace) { gTurnSetFloat(event, 0x110000, gTurn.at.x); gTurnSetFloat(event, 0x110001, gTurn.at.y); }
    if (did & MSBDTurnPut) MPTurnPut(self);
    MPTurnHand(); if (MSBDTurnSureNow(&gTurnSure, 1, did)) MPTurnHere();
#if DEBUG
    if (gTurnSays) MPTurnAt(gTurn.at.on, gTurn.at.x, gTurn.at.y);
    if (gTurnSays) MPLog([NSString stringWithFormat:@"T %.4f %.4f %d %.2f %.2f %.2f %.2f %d %.2f %.2f %d %ld %.0f", gTurnStamp ? (double)gTurnStamp(event) * tb.numer / tb.denom / 1e9 : 0, t, on, x, y, d.x, d.y, gTurn.at.on, gTurn.at.x, gTurn.at.y, did,
                          gTurnInt ? gTurnInt(event, 0x110003) : -1, ((double)mach_absolute_time() * tb.numer / tb.denom / 1e9 - t) * 1e6]);
#endif
}
static void MPTurnEvent(id self, SEL _cmd, id from, void *event) {
    if (event && gTurn.plan.on) MPTurnTake(self, event);
#if DEBUG
    else if (event && gTurnSays) MPTurnTake(self, event);
    else if (event) MPTurnInPictures(self);
#endif
    o_MPTurnEvent(self, _cmd, from, event);
}
static BOOL MPTurnShape(Class c, SEL s, const char *want) {   // (a method that is there with these types, frame offsets left out)
    Method m = c ? class_getInstanceMethod(c, s) : NULL; if (!m) return NO;
    char have[64]; size_t n = 0;
    for (const char *t = method_getTypeEncoding(m); t && *t && n + 1 < sizeof have; t++) if (!(*t >= '0' && *t <= '9')) have[n++] = *t;
    have[n] = 0; return strcmp(have, want) == 0;
}
static BOOL MPTurnHas(const char *cls, const char *ivar) { Class c = objc_getClass(cls); Ivar v = c ? class_getInstanceVariable(c, ivar) : NULL; const char *t = v ? ivar_getTypeEncoding(v) : NULL; return t && t[0] == '@'; }
static BOOL MPTurnInstall(void) {   // (once; all of it as read from 16.6, 17.5.1 and 18.5, or nothing is hooked)
    static BOOL done, ok; if (done) return ok; done = YES;
    gTurnAttrs = dlsym(RTLD_DEFAULT, "BKSHIDEventGetPointerAttributes"); gTurnFloat = dlsym(RTLD_DEFAULT, "IOHIDEventGetFloatValue"); gTurnSetFloat = dlsym(RTLD_DEFAULT, "IOHIDEventSetFloatValue"); gTurnStamp = dlsym(RTLD_DEFAULT, "IOHIDEventGetTimeStamp");
#if DEBUG
    gTurnInt = dlsym(RTLD_DEFAULT, "IOHIDEventGetIntegerValue");
#endif
    gTurnSelX = NSSelectorFromString(@"acceleratedRelativePositionX"); gTurnSelY = NSSelectorFromString(@"acceleratedRelativePositionY");
    gTurnSelToken = NSSelectorFromString(@"token"); gTurnSelCid = NSSelectorFromString(@"_identifierOfCAContext"); gTurnSelContext = NSSelectorFromString(@"_displayContextForPointerEventContextID:");
    gTurnSelPut = NSSelectorFromString(@"setContextRelativePointerPosition:onDisplay:withAnimationParameters:restrictingToPID:");
    Class c = objc_getClass("PUIDPointerController"), a = objc_getClass("BKSHIDEventPointerAttributes"); SEL ev = NSSelectorFromString(@"pointerEventStreamProvider:didReceivePointerEvent:");
    BOOL f = MPTurnShape(a, gTurnSelX, "f@:") && MPTurnShape(a, gTurnSelY, "f@:"), d = MPTurnShape(a, gTurnSelX, "d@:") && MPTurnShape(a, gTurnSelY, "d@:");
    Method m = c ? class_getInstanceMethod(c, ev) : NULL;
    BOOL place = MPTurnShape(objc_getClass("BKSContextRelativePoint"), NSSelectorFromString(@"initWithPoint:contextID:"), "@@:{CGPoint=dd}I"), put = MPTurnShape(objc_getClass("BKSMousePointerService"), gTurnSelPut, "v@:@@@i");
    BOOL names = MPTurnHas("PUIDPointerController", "_displayContextsByDisplay") && MPTurnHas("PUIDDisplayContext", "_display") && MPTurnHas("PUIDDisplayContext", "_pointerRenderingWindow") && [UIWindow instancesRespondToSelector:@selector(_contextId)]
        && [c instancesRespondToSelector:gTurnSelContext] && method_getNumberOfArguments(class_getInstanceMethod(c, gTurnSelContext)) == 3 && [objc_getClass("BKSMousePointerService") respondsToSelector:NSSelectorFromString(@"sharedInstance")];
    if (!gTurnAttrs || !gTurnFloat || !gTurnSetFloat || !m || method_getNumberOfArguments(m) != 4 || !(f || d) || !place || !put || !names) {
#if DEBUG
        MPLog([NSString stringWithFormat:@"turn: not as expected here (event %d, motion f %d d %d, place %d, put %d, names %d): the pointer stays iPadOS's own", m != NULL, f, d, place, put, names]);
#endif
        return NO; }
    gTurnFloats = f;
    if (notify_register_check(MSBD_TURN_HERE, &gTurnHereTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_TURN_BEAT, &gTurnBeatTok) != NOTIFY_STATUS_OK || notify_register_dispatch(MSBD_TURN_LIVE, &gTurnLiveTok, dispatch_get_main_queue(), ^(int t) { MPTurnLive(); }) != NOTIFY_STATUS_OK) return NO;
    MSHookMessageEx(c, ev, (IMP)MPTurnEvent, (IMP *)&o_MPTurnEvent);
    return ok = o_MPTurnEvent != NULL;
}
static void MPTurnPlanRead(void) {
    uint64_t plan = 0, pad = 0; notify_get_state(gTurnPlanTok, &plan); notify_get_state(gTurnPadTok, &pad);
    if ((plan & 1) || plan >> 60 ? !MPTurnInstall() : !o_MPTurnEvent) return;   // (bit 60: debug builds only)
    MSBDTurnPlan p = MSBDTurnPlanOf(plan, pad); if (p.on && MPTurnHostGone()) p.on = 0;
#if DEBUG
    gTurnSays = (plan >> 60) & 1; MPLog([NSString stringWithFormat:@"turn: plan on %d turn %d way %d, display %.0fx%.0f side %d offset %.0f, iPad %.0fx%.0f held %d", p.on, p.turn, p.way, p.cross.tvW, p.cross.tvH, p.cross.side, p.cross.offset, p.cross.padW, p.cross.padH, p.padTurn]);
#endif
    gTurnWay = p.way; p.way = 0; MSBDTurnSetPlan(&gTurn, p); memset(gTurnCids, 0, sizeof gTurnCids);
    if (!p.on && gTurnSure.here) { memset(&gTurnSure, 0, sizeof gTurnSure); MPTurnHere(); } else if (gTurnSure.fails >= 3) gTurnSure.fails = 0;   // (another plan: tried again)
    MPTurnLive();
}
static void MPTurnOpen(void) {   // (from the constructor, iPadOS 16 and later)
    if (notify_register_check(MSBD_TURN_PAD, &gTurnPadTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_TURN_HAND, &gTurnHandTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_TURN_HOST, &gTurnHostTok) != NOTIFY_STATUS_OK) return;
    if (notify_register_dispatch(MSBD_TURN_PLAN, &gTurnPlanTok, dispatch_get_main_queue(), ^(int t) { MPTurnPlanRead(); }) != NOTIFY_STATUS_OK) return;
    dispatch_async(dispatch_get_main_queue(), ^{ notify_set_state(gTurnHandTok, 0); MPTurnPlanRead(); });   // (a display already turned: pointeruid was started again)
}
#endif
