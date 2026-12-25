// Ext15Carry.h -- SpringBoard's side of common/PointerCarry.h (iPadOS 15, 1.9.4, 459), written into Ext15Desktop.m (it uses its state). iPadOS's own pointer
// program carries the pointer on the external display and decides at each event which display it is on. Here: what stands where is said to it; its layer is
// shown above everything on the display, with our arrow's picture riding on it; and at each picture of the display the place is read once, for what lies
// under the pointer. The shield takes the clicks and the scrolling as before; its motion is not used, nor are the holds at the edges.
// Without pointeruid's answer (another pointer library, a part of iPadOS not as read, pointeruid gone) everything goes the way it went before 1.9.4.
#include "../common/PointerCarry.h"
#include "../common/CrashReports.h"
#include <signal.h>
#include <errno.h>
#ifndef MSBD_CACONTEXT
#define MSBD_CACONTEXT
@interface CAContext : NSObject
+ (instancetype)remoteContextWithOptions:(NSDictionary *)o;
@property (strong) CALayer *layer; @property (readonly) uint32_t contextId;
- (void)invalidate;
@end
#endif
static int gCarryPlanTok, gCarryPadTok, gCarryAskTok, gCarryPlaceTok, gCarryLayerTok, gCarryHostTok, gCarryPutTok;
static uint64_t gCarryPlanSaid, gCarryPadSaid, gCarryWord; static uint32_t gCarryLayer; static int gCarryPid, gCarryFalls; static unsigned gCarryAsked; static CFTimeInterval gCarryAskedAt;
static CALayer *gCarryHost;   // pointeruid's layer, shown in the cursor's window
static CAContext *gArrowCtx; static UIView *gArrowHome; static UIImageView *gArrowKept;   // our arrow's picture in a layer of its own that pointeruid's carries
static BOOL gCarryWanted = YES;   // (ext15_carry_0: the way it went before, for measuring)
static double gCarrySlack = 0;    // (ext15_slack_<points>: PointerCross.h)
static BOOL XTVWatchesRun(BOOL desktopUp, BOOL locked, BOOL blanked); static void XShieldUp(void); static void XCursorLinkWake(void); static void XStayOver(void);

static int gCarrySide;            // Settings > Displays > Arrangement
static void XCarrySideRead(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_TV_SIDE_KEY), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    long n = 0; if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberLongType, &n);
    if (v) CFRelease(v);
    gCarrySide = MSBDCrossSideOf(n);
}
static BOOL gCarryAway;           // a window held on the display while the pointer has gone on to the iPad: it follows when the button comes up
static BOOL XWindowHeld(void);    // (is a window of the display being moved: Ext15Desktop.m)
static BOOL XPidThere(int pid) { return pid > 0 && (kill(pid, 0) == 0 || errno == EPERM); }
static BOOL XCarried(void) { return gCarryWanted && gCarryHost && gArrowCtx && gTVRoot; }
// What stands where, said when it changed: asked 10 times a second by the edge watch, and at each crossing.
static void XCarrySay(void) {
    if (!gCarryPlanTok) return;
    MSBDCarryPlan p = { 0 }; UIScreen *s = [UIScreen mainScreen]; uint32_t art = 0;
    if (gCarryWanted && gTVRoot && XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked)) {
        CGSize tv = gTVRoot.bounds.size, pad = s.bounds.size; double k = XPointerGain(), corner = 0;
        @try { corner = [[s valueForKey:@"_displayCornerRadius"] doubleValue]; } @catch (id e) {}
        CGPoint o = [s.fixedCoordinateSpace convertPoint:CGPointZero toCoordinateSpace:s.coordinateSpace], r = [s.fixedCoordinateSpace convertPoint:CGPointMake(1, 0) toCoordinateSpace:s.coordinateSpace];
        p.on = 1; p.gain = (int)k; p.turn = MSBDCarryTurnOf(r.x - o.x, r.y - o.y);
        p.cross = (MSBDCrossPlan){ pad.width, pad.height, tv.width / k, tv.height / k, gCarrySide, 0.5, corner, gCarrySlack };
        p.heldCrosses = XWindowHeld();   // (a window goes over with the pointer; text being marked, a slider and the like stay on their display)
        p.shutPad = XMenuOpenOn(s); p.shutTV = XMenuOpenOn(gTVWindow.screen);
        if (gCarryHost && gArrowCtx) art = gArrowCtx.contextId;
    }
    uint64_t plan = MSBDCarryPlanWord(&p), padw = p.on ? MSBDCarryPadWord(&p, art) : 0;
    if (plan == gCarryPlanSaid && padw == gCarryPadSaid) return;
    gCarryPlanSaid = plan; gCarryPadSaid = padw;
    notify_set_state(gCarryPadTok, padw); notify_set_state(gCarryPlanTok, plan); notify_post(MSBD_CARRY_PLAN);
    XL(@"[ext15] carry: said on %d, iPad %.0f x %.0f turn %d, display %.0f x %.0f x%d, menus %d %d, arrow %u, %s", p.on, p.cross.padW, p.cross.padH, p.turn, p.cross.tvW, p.cross.tvH, p.gain, p.shutPad, p.shutTV, art, MSBDCrossSideTitle(p.cross.side));
}
static void XCarryAsk(int on, double x, double y) {   // (points of motion on the display, or the iPad's points as it is held)
    if (++gCarryAsked > 255) gCarryAsked = 1;
    gCarryAskedAt = CACurrentMediaTime();
    notify_set_state(gCarryAskTok, MSBDCarryPlaceWord((MSBDCrossPoint){ on, x, y }, gCarryAsked, 0)); notify_post(MSBD_CARRY_ASK);
}
// The arrow as it is at rest, for the next time it comes over: it must be right before anybody of us has heard of the crossing.
static void XArrowRest(void) {
    if (!gArrowKept) return;
    XPointerRead();
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    [gArrowKept.layer removeAllAnimations]; for (UIView *v in gArrowKept.subviews.copy) [v removeFromSuperview];
    UIImage *img = XCursorArrow(NO);
    gArrowKept.transform = CGAffineTransformIdentity; gArrowKept.alpha = 1; gArrowKept.image = img; gArrowKept.bounds = (CGRect){CGPointZero, img.size};
    gArrowKept.layer.anchorPoint = gArrowTip; gArrowKept.layer.position = CGPointZero;
    [CATransaction commit];
}
// pointeruid's layer onto the display, ours into it; or both gone.
static void XCarryShow(void) {
    uint32_t layer = gCarryWanted && gTVWindow && XPidThere(gCarryPid) ? gCarryLayer : 0;
    if (!layer) {
        if (!gCarryHost) return;
        [gCarryHost removeFromSuperlayer]; gCarryHost = nil;
        [gArrowCtx invalidate]; gArrowCtx = nil; gArrowHome = nil; gArrowKept = nil;
        XL(@"[ext15] carry: off");
        return;
    }
    if (!gArrowCtx) {
        Class c = objc_getClass("CAContext"); if (![c respondsToSelector:@selector(remoteContextWithOptions:)]) return;
        gArrowCtx = [c remoteContextWithOptions:@{}]; if (!gArrowCtx.contextId) { gArrowCtx = nil; return; }
        gArrowHome = [[UIView alloc] initWithFrame:CGRectZero]; gArrowKept = [[UIImageView alloc] initWithFrame:CGRectZero];
        [gArrowHome addSubview:gArrowKept]; gArrowCtx.layer = gArrowHome.layer;
    }
    if (!gOnTV || !gStayCarried) XArrowRest(); else if (gTVCursor != gArrowKept) { XArrowRest(); gTVCursor = gArrowKept; gCursorShape = 0; }   // (on the display it keeps its shape, and stays away when it rested)
    if (!gCarryHost) { Class h = objc_getClass("CALayerHost"); gCarryHost = [h layer]; gCarryHost.anchorPoint = CGPointZero; gCarryHost.position = CGPointZero; }
    if ([[gCarryHost valueForKey:@"contextId"] unsignedIntValue] != layer) [gCarryHost setValue:@(layer) forKey:@"contextId"];
    CALayer *top = XCursorLayer().layer; if (gCarryHost.superlayer != top) [top addSublayer:gCarryHost];
    [CATransaction flush];
    XL(@"[ext15] carry: pointeruid %d's layer %u is on the display, our arrow is %u", gCarryPid, layer, gArrowCtx.contextId);
}
static void XCarryLayerRead(void) {
    uint64_t w = 0; notify_get_state(gCarryLayerTok, &w);
    gCarryLayer = MSBDCarryLayerOf(w); gCarryPid = MSBDCarryPidOf(w);
    if (!XPidThere(gCarryPid)) gCarryPid = 0;   // (an earlier pointeruid's word)
    XCarryShow(); XCarrySay();
}
// Over, and back: what the crossing means for SpringBoard (the arrow itself is on its way already).
static void XCarryOver(CGPoint px) {
    gStayCarried = YES; gTVCursorPos = px;
    XCursor(YES); XShieldUp(); XStayOver();
    XL(@"[ext15] pointer ON THE TV (carried) at %@", NSStringFromCGPoint(px));
}
static void XCarryRead(void) {   // the newest place said; also asked when a button goes down (it counts where the pointer is now, not where the last picture had it)
    uint64_t w = 0; notify_get_state(gCarryPlaceTok, &w);
    if (!(w & 1) || w == gCarryWord || !XCarried()) return;
    if (gCarryAsked && MSBDCarryHeardOf(w) != gCarryAsked && CACurrentMediaTime() - gCarryAskedAt < 0.5) return;   // (said before our last wish)
    gCarryWord = w;
    MSBDCrossPoint at = MSBDCarryPlaceOf(w); CGFloat k = XPointerGain(); CGSize s = gTVRoot.bounds.size;
    if (at.on != MSBDCrossTV) {
        if (!gOnTV || !gStayCarried) return;
        if (gPress.down && XWindowHeld()) { if (!gCarryAway) XL(@"[ext15] carry: the pointer is over the border with a window held"); gCarryAway = YES; return; }
        XLeaveTV(-1); return; }
    gCarryAway = NO;
    CGPoint px = CGPointMake(MIN(at.x * k, s.width - 1), MIN(at.y * k, s.height - 1));
    if (!gOnTV) XCarryOver(px);
    gTVCursorPos = px;
}
// The display's picture: the place once, and everything under the pointer once. NO: not carried, the arrow's old way goes on.
static BOOL XCarryTick(CADisplayLink *l) {
    if (!XCarried()) return NO;
    double now = CACurrentMediaTime(); static CGPoint seen;
    XCarryRead();
    if (!gOnTV) { l.paused = YES; return YES; }
    if (!CGPointEqualToPoint(seen, gTVCursorPos)) {
        seen = gTVCursorPos; gCurLastEvent = now; gVisitEvents++;
        if (gCursorFaded) XCursorFade(NO);
        if (gPress.down) [(MSBExt15ShieldView *)gShield.subviews.firstObject press:nil phase:1]; else XCursorShaken(gTVCursorPos);
        XCursorFrameWork(gTVCursorPos);
    }
    if (now - gCurLastEvent > 0.3) l.paused = YES;   // (pointeruid's note wakes it: it posts one when it says something after 0.1 s of silence)
    return YES;
}
#ifndef MSBD_CARRY_REPORTS   // (the Mac test has its own)
#define MSBD_CARRY_REPORTS "/var/mobile/Library/Logs/CrashReporter"
#endif
static double gCarryFellAt;   // (when pointeruid ended last, seconds since 1970)
// 10 times a second while the desktop is up (the edge watch). YES: the pointer's crossings are pointeruid's business.
static BOOL XCarryWatch(void) {
    if (gCarryPid && !XPidThere(gCarryPid)) {   // (pointeruid ended: iPadOS has its pointer on the iPad again)
        double now = (double)time(NULL);
        gCarryFalls = MSBDCarryFallsNow(gCarryFalls, gCarryFellAt, now, gCarryFalls && MSBDCrashReportsBetween(MSBD_CARRY_REPORTS, "pointeruid", gCarryFellAt - 5, gCarryFellAt + 60) > 0);
        gCarryFellAt = now; if (gCarryFalls >= MSBD_CARRY_FALLS) gCarryWanted = NO;   // (never a pointer that goes away again and again)
        XL(@"[ext15] carry: pointeruid %d is gone (%d), %@", gCarryPid, gCarryFalls, gCarryWanted ? @"the next one carries it" : @"the pointer goes its old way until the next SpringBoard");
        if (gOnTV && gStayCarried) XLeaveTV(-1);
        gCarryLayer = 0; gCarryPid = 0; XCarryShow();
    }
    XCarrySay();
    return XCarried();
}
static void XCarryOpen(void) {   // (once, with the first desktop on a display)
    if (gCarryPlanTok) return;
    if (notify_register_check(MSBD_CARRY_PAD, &gCarryPadTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_CARRY_ASK, &gCarryAskTok) != NOTIFY_STATUS_OK
        || notify_register_check(MSBD_CARRY_HOST, &gCarryHostTok) != NOTIFY_STATUS_OK || notify_register_check(MSBD_CARRY_PLAN, &gCarryPlanTok) != NOTIFY_STATUS_OK) { gCarryPlanTok = 0; return; }
    notify_set_state(gCarryHostTok, (uint64_t)getpid()); XCarrySideRead();
    notify_register_dispatch(MSBD_CARRY_LAYER, &gCarryLayerTok, dispatch_get_main_queue(), ^(int t) { XCarryLayerRead(); });
    notify_register_dispatch(MSBD_CARRY_PLACE, &gCarryPlaceTok, dispatch_get_main_queue(), ^(int t) {
        if (!XCarried()) return;
        XCarryRead(); if (!gOnTV) return;
        gCurLastEvent = CACurrentMediaTime(); XCursorLinkWake();
    });
    // iPadOS's pointer to a place, for pointeruid: at once and never behind this process's main thread, for between two events it has to be there.
    notify_register_dispatch(MSBD_CARRY_PUT, &gCarryPutTok, dispatch_queue_create("com.besiktasliseba.ext15.put", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0)), ^(int t) {
        uint64_t w = 0; notify_get_state(t, &w); if (!(w & 1) || !gCarryWanted || !gCarryPid) return;
        MSBDCrossPoint p = MSBDCarryPlaceOf(w); XWarpGlobal(CGPointMake(p.x, p.y));
    });
    XCarryLayerRead();   // (pointeruid may have said it to the SpringBoard before this one)
}
