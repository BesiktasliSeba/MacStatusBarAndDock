// TVTurn.h -- Settings > Displays > Rotation for an extended display, iPadOS 16 to 18 (1.9.5, 520). Included by MSBDDisplayRegistry.m after MoreSpace.h; the
// rules are plain C (common/TVRotation.h, common/TVTurnPointer.h; tools/test-tvrotation.sh, tools/test-tvturnpointer.sh).
//  - The TV or monitor stands upright, the desktop fills it upright. SpringBoard works out each display's size in one place (its display controller's
//    transform of the display's configuration): there width and height are exchanged, so everything on the display is laid out for the upright size from
//    the start: wallpaper, menu bar, Dock, windows. What the panel gets is turned back by one transform on each root window of that display; the
//    display itself keeps its own picture size and rate. No picture is copied, no other process has anything of this.
//  - A display that is there already is laid out again by iPadOS's own step for a changed display: its controller is asked for an update of its picture, which works
//    out the sizes, the root windows and then SpringBoard's scene there, and with it everything on it. (The sizes alone: the desktop keeps lying, cut off.)
//  - Windows: iPadOS makes room for them as if every display but the iPad's own were lying, whatever its size says; the turned one's real room goes in there.
//  - Kept per display ("<display>/disp/turn"). A choice in Settings comes as "<display>/disp/turnRequest": the display goes black, turns, and a question on the
//    iPad asks to keep it. Only Keep writes the turn: no answer for 15 s, a pulled cable, a respring or a crash leave the old one.
//  - The pointer: iPadOS lays the hand's motion on the panel as it stands in the ground. A small program turns the motion before iPadOS has it
//    (tvpointerhelper/main.c, asked for from here, started and ended by the root helper), pointeruid carries the pointer over the edges and puts it right by
//    itself while the program does not run (statusbar/macpointer/MPTurn.h); it gets the display's upright size, its place and the iPad's from here, as
//    Darwin words. iPadOS itself is told of the display out of the iPad's reach, as it would cross at the panel's edges -- only while pointeruid says that
//    its part has the pointer in hand: without it the way over stays iPadOS's own.
//  - Standard costs nothing: no hook, no word, no timer until a display is turned for the first time. Display Settings off: every display stands as built.
#pragma once
#if MSBD_TV_TURN
#include <os/lock.h>
#include "../common/TVTurnPointer.h"
extern long DMRealInterfaceOrientation(void);
#define MSBD_TV_TURN_BLACK 0.25   // s to black, and back
#define MSBD_TV_TURN_DARK 0.9     // s black: iPadOS lays the display's windows out anew meanwhile
#define MSBD_TV_TURN_LATE 20      // tenths of a second more, at most, until SpringBoard's scene there has the display's size
#define MSBD_TV_TURN_UPDATE 2     // -requestUpdate:'s bit for the picture (1: only the display's settings)

static os_unfair_lock gDMTurnLock = OS_UNFAIR_LOCK_INIT;   // (iPadOS may ask for a display's size on another thread: the next three lines)
static NSDictionary<NSString *, NSNumber *> *gDMTurnTable;   // display key -> its turn now, the one on trial included; nil: none turned
static NSDictionary<NSString *, NSDictionary *> *gDMTurnInfos; static NSDictionary<NSString *, NSString *> *gDMTurnIds;   // (the remembered displays, for a cable display whose id is new)
static int gDMTurnTook; static NSString *gDMTurnHardware;   // the turn the display's size was last worked out for, and the display's id now

static NSString *gDMTurnTry; static int gDMTurnTryWas, gDMTurnTryNow; static double gDMTurnTryAt;   // the turn on trial: its display, the kept turn, the asked one, since when (CACurrentMediaTime)
static NSTimer *gDMTurnTimer; static __weak UIView *gDMTurnQuestion;
static BOOL gDMTurnGoing;                                    // between black and black
static int gDMTurnSide = MSBDCrossAbove; static double gDMTurnOffset; static BOOL gDMTurnPlaced;   // the user's arrangement, as iPadOS last had it
static pid_t gDMTurnHere; static dispatch_source_t gDMTurnHereEnd; static int gDMTurnHereTok;   // pointeruid, while its part has the pointer in hand
static int gDMTurnWay = 1;                                   // TVTurnPointer.h's two ways
static NSString *gDMTurnLike, *gDMTurnLikeId;                // (under the lock) a turned display known only by its likeness, and the id it came with: asked about again
static NSString *gDMTurnAsked;                               // the display of the question now, when it is about that
static NSString *gDMTurnNot;                                 // nobody answered it: that display stands as built while it stays connected, its kept turn waits
#if DEBUG
static BOOL gDMTurnSays;
#endif
static void DMTVTurnGo(NSString *why, void (^then)(void));
static void DMTVTurnPlan(NSString *why);
static void DMTVTurnFollow(NSString *why);
static BOOL DMTVTurnLocked(void) {
    id m = MSBDDispGet(objc_getClass("SBLockScreenManager"), "sharedInstance"); return MSBDDispGetBool(m, "isUILocked") == 1 || DMCoverSheetShown();   // (an iPad without a passcode is not "locked" behind its Lock Screen)
}

static id DMTVTurnIvar(id o, const char *name) {
    Ivar v = o ? class_getInstanceVariable(object_getClass(o), name) : NULL; const char *t = v ? ivar_getTypeEncoding(v) : NULL;
    return t && t[0] == '@' ? object_getIvar(o, v) : nil;
}
static NSNumber *DMTVTurnStored(NSString *display, const char *key) {
    char k[MSBD_DISP_FLAT_MAX + 1];
    id v = MSBDDispFlatKey(k, sizeof k, display.UTF8String, "disp", key) ? gDMDispCache[display][@(k)] : nil;
    return [v isKindOfClass:[NSNumber class]] ? v : nil;
}
static int DMTVTurnKept(NSString *display) { return gDMDispLayerOn ? MSBDTVTurnOf([DMTVTurnStored(display, MSBD_TV_TURN_KEY) longValue]) : 0; }

// ---- which turn a display has (any thread) ----
static void DMTVTurnTable(void) {   // (main queue: a setting read again, a trial begun or over)
    NSMutableDictionary *t = [NSMutableDictionary dictionary];
    for (NSString *d in gDMDispCache) { int k = [d isEqualToString:gDMTurnNot] ? 0 : DMTVTurnKept(d); if (k) t[d] = @(k); }
    if (gDMTurnTry && gDMDispLayerOn) t[gDMTurnTry] = @(gDMTurnTryNow);
    NSDictionary *was = nil, *wasInfos = nil, *wasIds = nil;   // (let go outside the lock)
    os_unfair_lock_lock(&gDMTurnLock);
    was = gDMTurnTable; wasInfos = gDMTurnInfos; wasIds = gDMTurnIds;
    gDMTurnTable = t.count ? [t copy] : nil; gDMTurnInfos = t.count ? gDMDispInfos : nil; gDMTurnIds = t.count ? gDMDispRelinked : nil;
    os_unfair_lock_unlock(&gDMTurnLock);
    (void)was; (void)wasInfos; (void)wasIds;
}
// The display a configuration stands for: its id; a remembered display that had this id before; else the one remembered display that reads like it (DisplayPrefs.h's
// relink: a cable TV's id is new at each connect, and its size is asked for before there is a screen).
static NSString *DMTVTurnKeyOf(id cfg, NSDictionary *infos, NSDictionary *ids, NSString *__strong *read, BOOL *like) {   // (*read: the id it came with; *like: only the likeness says so)
    if (MSBDDispGetBool(cfg, "isExternal") != 1) return nil;
    NSString *hw = MSBDDispStr(MSBDDispGet(cfg, "hardwareIdentifier")), *u = MSBDDispIdUsable(hw.UTF8String) ? nil : MSBDDispStr(MSBDDispGet(MSBDDispCADisplayOfConfig(cfg), "uniqueId"));
    char key[96]; if (MSBDDispKeyFrom(0, hw.UTF8String, u.UTF8String, key, sizeof key) == kMSBDDispKeyMain) return nil;
    NSString *k = @(key); if (read) *read = k;
    if (infos[k] || ![k hasPrefix:@"u-"]) return k;
    if (ids[k]) return ids[k];
    NSString *fp = infos.count ? DMDispFingerprintOfConfig(cfg) : nil, *one = nil; int n = 0;
    if (fp) for (NSString *d in infos) if ([infos[d][@MSBD_DISP_FP_KEY] isEqual:fp] && !MSBDDispEdidOther(k.UTF8String, d.UTF8String)) { one = d; n++; }   // (a second one of the same make is another display, as for the registry: it came up turned, and went black to turn back, 691)
    if (n == 1 && like) *like = YES;
    return n == 1 ? one : k;
}
static int DMTVTurnOfConfig(id cfg) {
    os_unfair_lock_lock(&gDMTurnLock); NSDictionary *t = gDMTurnTable, *infos = gDMTurnInfos, *ids = gDMTurnIds; os_unfair_lock_unlock(&gDMTurnLock);
    if (!t) return 0;
    BOOL like = NO; NSString *read = nil, *k = DMTVTurnKeyOf(cfg, infos, ids, &read, &like), *old = nil, *oldId = nil; int turn = k ? MSBDTVTurnOf([t[k] longValue]) : 0;
    if (!turn) return 0;
    os_unfair_lock_lock(&gDMTurnLock); old = gDMTurnLike; oldId = gDMTurnLikeId;
    if (like) { gDMTurnLike = k; gDMTurnLikeId = read; } else if (gDMTurnLike && ![gDMTurnLikeId isEqualToString:read]) gDMTurnLike = gDMTurnLikeId = nil;   // (another display since)
    os_unfair_lock_unlock(&gDMTurnLock); (void)old; (void)oldId;
    return turn;
}

// ---- iPadOS's own steps ----
static __thread int tDMTurnAsked;   // (inside the transform of an external display's configuration: its turn + 1)
static void (*o_DMTurnTransform)(id, SEL, id, id); static void (*o_DMTurnSize)(id, SEL, CGSize, CGRect, CGRect);
static void (*o_DMTurnRoot)(id, SEL, id, id, id); static id (*o_DMTurnArrange)(id, SEL, id, id, uint32_t, double);
static CGRect DMTVTurnSwap(int turn, CGRect r) { double x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height; MSBDTVSwapped(turn, &x, &y, &w, &h); return CGRectMake(x, y, w, h); }
static void h_DMTurnTransform(id self, SEL _cmd, id config, id builder) {
    int was = tDMTurnAsked; tDMTurnAsked = MSBDDispGetBool(config, "isExternal") == 1 ? DMTVTurnOfConfig(config) + 1 : 0;
    if (tDMTurnAsked) { NSString *hw = [MSBDDispStr(MSBDDispGet(config, "hardwareIdentifier")) copy], *old = nil; os_unfair_lock_lock(&gDMTurnLock); old = gDMTurnHardware; gDMTurnHardware = hw; os_unfair_lock_unlock(&gDMTurnLock); (void)old; }
    o_DMTurnTransform(self, _cmd, config, builder);
    tDMTurnAsked = was;
}
static void h_DMTurnSize(id self, SEL _cmd, CGSize pixels, CGRect native, CGRect bounds) {
    if (tDMTurnAsked) {   // (the pixel size stays the panel's: it is what the display is driven with)
        int t = tDMTurnAsked - 1; native = DMTVTurnSwap(t, native); bounds = DMTVTurnSwap(t, bounds);
        os_unfair_lock_lock(&gDMTurnLock); gDMTurnTook = t; os_unfair_lock_unlock(&gDMTurnLock);
        DMLog([NSString stringWithFormat:@"[tvturn] the display's size: %d quarters, %.0f x %.0f px, %.0f x %.0f pt", t, native.size.width, native.size.height, bounds.size.width, bounds.size.height]);
    }
    o_DMTurnSize(self, _cmd, pixels, native, bounds);
}
// The sizes a screen has now: its panel's pixels, and the pixels its desktop is laid out in (exchanged on an upright one, its free edges taken off). Asked of the
// screen itself: at a change iPadOS works out more than the one configuration that is shown (16.6: another for 1920 x 1080 after it).
static BOOL DMTVTurnSizes(UIScreen *s, CGSize *panel, CGRect *native) {
    id cfg = MSBDDispGet(s, "displayConfiguration"); SEL p = NSSelectorFromString(@"pixelSize"), n = NSSelectorFromString(@"_nativeBounds");
    if (![cfg respondsToSelector:p] || ![cfg respondsToSelector:n]) return NO;
    *panel = ((CGSize (*)(id, SEL))[cfg methodForSelector:p])(cfg, p); *native = ((CGRect (*)(id, SEL))[cfg methodForSelector:n])(cfg, n); return native->size.width > 0 && native->size.height > 0;
}
// A root window of the turned display: the transform that lays its upright picture on the panel. Plain while the screen still has the size of another turn (the
// moment of the change, behind black).
static void DMTVTurnRootWindow(UIWindow *w) {
    UIScreen *s = nil; @try { s = w.screen; } @catch (id e) {}
    if (!s || s == [UIScreen mainScreen]) return;
    os_unfair_lock_lock(&gDMTurnLock); int t = gDMTurnTook; os_unfair_lock_unlock(&gDMTurnLock);
    CGSize b = s.bounds.size, p = CGSizeZero; CGRect r = CGRectZero; CGAffineTransform want = CGAffineTransformIdentity;
    BOOL sizes = t && b.width > 0 && DMTVTurnSizes(s, &p, &r) && fabs(b.width * r.size.height - b.height * r.size.width) < 0.01 * b.width * r.size.height;
    if (sizes && (p.width == p.height || ((r.size.width > r.size.height) != (p.width > p.height)) == MSBDTVUpright(t))) {
        MSBDTVMatrix m = MSBDTVRootMatrix(t, r.origin.x, r.origin.y, r.size.width, r.size.height); want = CGAffineTransformMake(m.a, m.b, m.c, m.d, m.tx, m.ty);
    }
    SEL now = NSSelectorFromString(@"_additionalRootLayerAffineTransform"); CGAffineTransform have = ((CGAffineTransform (*)(id, SEL))[w methodForSelector:now])(w, now);
    if (!CGAffineTransformEqualToTransform(have, want)) ((void (*)(id, SEL, CGAffineTransform))objc_msgSend)(w, NSSelectorFromString(@"_setAdditionalRootLayerAffineTransform:"), want);
}
static void h_DMTurnRoot(id self, SEL _cmd, id root, id scene, id transform) {   // (each time a root window sets its layers up: a new one is right from its first picture on)
    DMTVTurnRootWindow(self);
    o_DMTurnRoot(self, _cmd, root, scene, transform);
}
static void DMTVTurnRootWindows(void) {
    Class c = objc_getClass("_UIRootWindow");
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) {
        if (![w isKindOfClass:c]) continue;
        DMTVTurnRootWindow(w);
        UIScreen *s = w.screen; CGSize b = s.bounds.size, h = w.bounds.size;   // (iPadOS's own window for its edge gestures keeps the lying size it was made with)
        if (s != [UIScreen mainScreen] && b.width != b.height && h.width == b.height && h.height == b.width) w.frame = s.bounds;
    }
}
// The room for windows on the turned display: iPadOS hands on the longer side as the width (up to 17 for a window's frame, up to 18 for the sizes windows can
// have; 16.7.7 as 16.6). Only that very room is changed: the iPad's own, and what already stands upright, pass as they are.
static CGRect DMTVTurnRoom(CGRect r) {
    if (r.size.width <= r.size.height || CGSizeEqualToSize(r.size, [UIScreen mainScreen].bounds.size)) return r;
    os_unfair_lock_lock(&gDMTurnLock); int t = gDMTurnTook; os_unfair_lock_unlock(&gDMTurnLock);
    if (!MSBDTVUpright(t)) return r;
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen] && MSBDTVRoomLies(t, s.bounds.size.width, s.bounds.size.height, r.size.width, r.size.height)) return CGRectMake(r.origin.y, r.origin.x, r.size.height, r.size.width);
    return r;
}
static id (*o_DMTurnLimits)(id, SEL, CGRect, CGRect, long long, double, double, BOOL, BOOL, BOOL, BOOL), (*o_DMTurnLimits18)(id, SEL, CGRect, CGRect, long long, double, double, BOOL, BOOL, BOOL, BOOL, BOOL, BOOL);
static CGRect (*o_DMTurnFrame)(id, SEL, long long, id, CGRect, long long, id, double, double, BOOL, BOOL, BOOL), (*o_DMTurnBounds)(id, SEL, id, long long);
static id h_DMTurnLimits(id self, SEL _cmd, CGRect room, CGRect native, long long o, double dock, double bar, BOOL full, BOOL noStrip, BOOL noDock, BOOL pad) {
    return o_DMTurnLimits(self, _cmd, pad ? room : DMTVTurnRoom(room), native, o, dock, bar, full, noStrip, noDock, pad);
}
static id h_DMTurnLimits18(id self, SEL _cmd, CGRect room, CGRect native, long long o, double dock, double bar, BOOL full, BOOL noStrip, BOOL noDock, BOOL pad, BOOL lays, BOOL adds) {
    return o_DMTurnLimits18(self, _cmd, pad ? room : DMTVTurnRoom(room), native, o, dock, bar, full, noStrip, noDock, pad, lays, adds);
}
static CGRect h_DMTurnFrame(id self, SEL _cmd, long long role, id layout, CGRect room, long long o, id limits, double dock, double scale, BOOL on, BOOL noStrip, BOOL noDock) {
    return o_DMTurnFrame(self, _cmd, role, layout, DMTVTurnRoom(room), o, limits, dock, scale, on, noStrip, noDock);
}
static CGRect h_DMTurnBounds(id self, SEL _cmd, id scene, long long o) { return DMTVTurnRoom(o_DMTurnBounds(self, _cmd, scene, o)); }
#define DM_TURN_LIMITS @"layoutAttributesForContainerBounds:nativeContainerReferencePixelBounds:interfaceOrientation:floatingDockHeight:statusBarHeight:requiresFullScreen:prefersStripHidden:prefersDockHidden:isEmbeddedDisplay:"
#define DM_TURN_LIMITS18 DM_TURN_LIMITS @"isAutoLayoutEnabled:isAdditiveModelEnabled:"
#define DM_TURN_FRAME @"frameForLayoutRole:inAppLayout:containerBounds:containerOrientation:chamoisLayoutAttributes:floatingDockHeight:screenScale:isChamoisWindowingUIEnabled:prefersStripHidden:prefersDockHidden:"
#define DM_TURN_BOUNDS @"_containerBoundsForWindowScene:containerOrientation:"
#define DM_TURN_RECT "{CGRect={CGPoint=dd}{CGSize=dd}}"
// Where the display stands beside the iPad, as SpringBoard tells the pointer's own arrangement: noted for ours, and passed on far along the same edge while the
// display is turned: iPadOS then never crosses by itself.
static id h_DMTurnArrange(id self, SEL _cmd, NSString *display, NSString *beside, uint32_t edge, double offset) {
    static const int side[4] = { MSBDCrossLeft, MSBDCrossAbove, MSBDCrossRight, MSBDCrossBelow };   // (iPadOS's edges: 0 left, 1 top, 2 right, 3 bottom)
    os_unfair_lock_lock(&gDMTurnLock); int t = gDMTurnTook; NSString *hw = gDMTurnHardware; os_unfair_lock_unlock(&gDMTurnLock);
    BOOL ours = hw && edge < 4 && [display isKindOfClass:[NSString class]] && [display caseInsensitiveCompare:hw] == NSOrderedSame, other = hw && !ours && edge < 4 && [beside isKindOfClass:[NSString class]] && [beside caseInsensitiveCompare:hw] == NSOrderedSame;
    if (ours || other) {
        gDMTurnSide = ours ? side[edge] : (side[edge] + 2) % 4; gDMTurnOffset = ours ? offset : -offset; gDMTurnPlaced = YES;
        DMLog([NSString stringWithFormat:@"[tvturn] arrangement: %s, %.0f points along%@", MSBDCrossSideTitle(gDMTurnSide), gDMTurnOffset, t && gDMTurnHere ? @" (iPadOS is told of it out of reach)" : @""]);
        if (t && gDMTurnHere) offset += 10000;
        if (t) { dispatch_async(dispatch_get_main_queue(), ^{ DMTVTurnPlan(@"the arrangement"); }); }
    }
    return o_DMTurnArrange(self, _cmd, display, beside, edge, offset);
}
static BOOL DMTVTurnShape(Class c, NSString *sel, const char *want) {   // (there, with these types; frame offsets left out)
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(sel)) : NULL; if (!m) return NO;
    char have[160]; size_t n = 0;
    for (const char *t = method_getTypeEncoding(m); t && *t && n + 1 < sizeof have; t++) if (!(*t >= '0' && *t <= '9')) have[n++] = *t;
    have[n] = 0; return strcmp(have, want) == 0;
}
static BOOL DMTVTurnShapeB(Class c, NSString *sel, const char *want, int bools) {   // (the same with so many BOOLs at the end)
    char t[160]; size_t n = strlcpy(t, want, sizeof t); for (int i = 0; i < bools && n + 1 < sizeof t; i++) n = strlcat(t, @encode(BOOL), sizeof t);
    return DMTVTurnShape(c, sel, t);
}
static BOOL DMTVTurnFits(void) {   // (all of it as read from 16.6, 17.5.1 and 18.5; Settings greys the row out without it, DMDispInfoNow)
    static int fits; if (fits) return fits > 0;
    Class c = objc_getClass("SBSceneHostingDisplayController"), b = objc_getClass("FBSDisplayConfigurationBuilder"), w = objc_getClass("_UIRootWindow"), a = objc_getClass("BKSDisplayArrangementItem"), m = objc_getClass("SBDisplayManager"), g = objc_getClass("FBSDisplayConfiguration"), l = objc_getClass("SBSwitcherChamoisSettings"), f = objc_getClass("SBDisplayItemLayoutAttributesCalculator");
    Ivar map = m ? class_getInstanceVariable(m, "_identityToControllerMap") : NULL, items = m ? class_getInstanceVariable(m, "_rootIdentityToDisplayArrangementItems") : NULL, cfg = c ? class_getInstanceVariable(c, "_currentConfiguration") : NULL;
    NSString *no = !DMTVTurnShape(c, @"transformDisplayConfiguration:withBuilder:", "v@:@@") || !DMTVTurnShape(c, @"requestUpdate:", "v@:Q") || !map || !cfg ? @"the display's controller"
        : !DMTVTurnShape(b, @"setPixelSize:nativeBounds:bounds:", "v@:{CGSize=dd}{CGRect={CGPoint=dd}{CGSize=dd}}{CGRect={CGPoint=dd}{CGSize=dd}}") || !DMTVTurnShape(g, @"_nativeBounds", "{CGRect={CGPoint=dd}{CGSize=dd}}@:") || !DMTVTurnShape(g, @"pixelSize", "{CGSize=dd}@:") ? @"its size"
        : !DMTVTurnShape(w, @"_configureRootLayer:sceneTransformLayer:transformLayer:", "v@:@@@") || !DMTVTurnShape(w, @"_setAdditionalRootLayerAffineTransform:", "v@:{CGAffineTransform=dddddd}") || !DMTVTurnShape(w, @"_additionalRootLayerAffineTransform", "{CGAffineTransform=dddddd}@:") ? @"the root windows"
        : !DMTVTurnShape(a, @"initWithDisplayUUID:relativeToDisplayUUID:alongEdge:atOffset:", "@@:@@Id") || !DMTVTurnShape(m, @"_setDisplayArrangementItem:forDisplay:", "v@:@@") || !items ? @"the arrangement"
        : !(DMTVTurnShapeB(l, DM_TURN_LIMITS, "@@:" DM_TURN_RECT DM_TURN_RECT "qdd", 4) || DMTVTurnShapeB(l, DM_TURN_LIMITS18, "@@:" DM_TURN_RECT DM_TURN_RECT "qdd", 6))
          || !(DMTVTurnShape(f, DM_TURN_BOUNDS, DM_TURN_RECT "@:@q") || DMTVTurnShapeB(f, DM_TURN_FRAME, DM_TURN_RECT "@:q@" DM_TURN_RECT "q@dd", 3)) ? @"the room for windows" : nil;
    if (no) DMLog([NSString stringWithFormat:@"[tvturn] not as expected here (%@): no Rotation on this iPadOS", no]);
    fits = no ? -1 : 1; return !no;
}
static void DMTVTurnArrangeAgain(void);
static void DMTVTurnHere(void) {   // (pointeruid's word: the display goes out of iPadOS's reach, or back into it)
    uint64_t pid = 0; notify_get_state(gDMTurnHereTok, &pid); if (pid && kill((pid_t)pid, 0) != 0 && errno == ESRCH) pid = 0;
    if ((pid_t)pid == gDMTurnHere) return;
    if (gDMTurnHereEnd) { dispatch_source_cancel(gDMTurnHereEnd); gDMTurnHereEnd = nil; }
    gDMTurnHere = (pid_t)pid;
    if (pid) {   // (pointeruid ended, and perhaps comes back without our part: at once, whatever its word says)
        gDMTurnHereEnd = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
        dispatch_source_set_event_handler(gDMTurnHereEnd, ^{ if (gDMTurnHere == (pid_t)pid) { gDMTurnHere = 0; DMLog(@"[tvturn] pointeruid ended"); DMTVTurnArrangeAgain(); } });
        dispatch_resume(gDMTurnHereEnd);
    }
    DMLog(gDMTurnHere ? @"[tvturn] pointeruid has the pointer in hand" : @"[tvturn] pointeruid does not have the pointer in hand: the way over stays iPadOS's own");
    DMTVTurnArrangeAgain();
}
static BOOL DMTVTurnHooks(void) {   // (once, when a display is turned for the first time: all of it or none)
    static int state; if (state) return state > 0;
    state = -1; if (!DMTVTurnFits()) return NO;
    Class c = objc_getClass("SBSceneHostingDisplayController"), b = objc_getClass("FBSDisplayConfigurationBuilder"), w = objc_getClass("_UIRootWindow"), a = objc_getClass("BKSDisplayArrangementItem"), l = objc_getClass("SBSwitcherChamoisSettings"), f = objc_getClass("SBDisplayItemLayoutAttributesCalculator");
    MSHookMessageEx(c, NSSelectorFromString(@"transformDisplayConfiguration:withBuilder:"), (IMP)h_DMTurnTransform, (IMP *)&o_DMTurnTransform);
    MSHookMessageEx(b, NSSelectorFromString(@"setPixelSize:nativeBounds:bounds:"), (IMP)h_DMTurnSize, (IMP *)&o_DMTurnSize);
    MSHookMessageEx(w, NSSelectorFromString(@"_configureRootLayer:sceneTransformLayer:transformLayer:"), (IMP)h_DMTurnRoot, (IMP *)&o_DMTurnRoot);
    MSHookMessageEx(a, NSSelectorFromString(@"initWithDisplayUUID:relativeToDisplayUUID:alongEdge:atOffset:"), (IMP)h_DMTurnArrange, (IMP *)&o_DMTurnArrange);
    if (class_getInstanceMethod(l, NSSelectorFromString(DM_TURN_LIMITS18))) MSHookMessageEx(l, NSSelectorFromString(DM_TURN_LIMITS18), (IMP)h_DMTurnLimits18, (IMP *)&o_DMTurnLimits18);   // (iPadOS 18)
    else MSHookMessageEx(l, NSSelectorFromString(DM_TURN_LIMITS), (IMP)h_DMTurnLimits, (IMP *)&o_DMTurnLimits);
    if (class_getInstanceMethod(f, NSSelectorFromString(DM_TURN_BOUNDS))) MSHookMessageEx(f, NSSelectorFromString(DM_TURN_BOUNDS), (IMP)h_DMTurnBounds, (IMP *)&o_DMTurnBounds);   // (17 and 18: one place for all of them)
    else MSHookMessageEx(f, NSSelectorFromString(DM_TURN_FRAME), (IMP)h_DMTurnFrame, (IMP *)&o_DMTurnFrame);
    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenModeDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMTVTurnRootWindows(); DMTVTurnPlan(@"the display's size changed"); }];
    static int lock;
    notify_register_dispatch(MSBD_TURN_HERE, &gDMTurnHereTok, dispatch_get_main_queue(), ^(int t) { DMTVTurnHere(); });
    notify_register_dispatch("com.apple.springboard.lockstate", &lock, dispatch_get_main_queue(), ^(int t) { DMTVTurnFollow(@"locked or unlocked"); });
    dispatch_async(dispatch_get_main_queue(), ^{ DMTVTurnHere(); });
    state = 1; DMLog(@"[tvturn] ready");
    return YES;
}

// ---- the display now (main queue) ----
// SpringBoard's controller of an external display with a desktop of its own, and that display's configuration; nil while there is none (a mirror has another).
static NSArray *DMTVTurnControllers(void) {   // (iPadOS keeps two for the one display, one for a desktop on it and one for an app's own picture, in no order; one has it in hand)
    NSDictionary *all = DMTVTurnIvar(MSBDDispGet([UIApplication sharedApplication], "displayManager"), "_identityToControllerMap"); Class k = objc_getClass("SBSceneHostingDisplayController"); NSMutableArray *a = [NSMutableArray array];
    if (k && [all respondsToSelector:@selector(objectEnumerator)]) for (id info in [(NSDictionary *)all objectEnumerator]) {
        id c = [info isKindOfClass:k] ? info : MSBDDispGet(info, "displayController");
        if ([c isKindOfClass:k] && MSBDDispGetBool(DMTVTurnIvar(c, "_currentConfiguration"), "isExternal") == 1) [a addObject:c];
    }
    return a;
}
static id DMTVTurnController(id *config) { id c = DMTVTurnControllers().firstObject; if (c && config) *config = DMTVTurnIvar(c, "_currentConfiguration"); return c; }
static NSString *DMTVTurnDisplay(void) { id cfg = nil; return DMTVTurnController(&cfg) ? DMTVTurnKeyOf(cfg, gDMDispInfos, gDMDispRelinked, NULL, NULL) : nil; }
static UIScreen *DMTVTurnScreen(void) {   // (the screen with SpringBoard's scene on it)
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen] && DMSceneLayerSceneOf(s)) return s;
    return nil;
}
static int DMTVTurnHeldOf(long o) { return o == UIInterfaceOrientationLandscapeRight ? 1 : o == UIInterfaceOrientationPortraitUpsideDown ? 2 : o == UIInterfaceOrientationLandscapeLeft ? 3 : 0; }
static void DMTVTurnRun(BOOL want, NSString *why) {   // (the program that turns the hand's motion: only while a display stands turned and the iPad is unlocked)
    static int tok; static BOOL said; if (want == said || (!tok && notify_register_check(MSBD_TURN_RUN, &tok) != NOTIFY_STATUS_OK)) return;
    said = want; notify_set_state(tok, want ? (uint64_t)getpid() : 0); notify_post(MSBD_TURN_RUN);
    DMLog([NSString stringWithFormat:@"[tvturn] the pointer's program %@ (%@)", want ? @"wanted" : @"not wanted", why]);
}
// What pointeruid is told (common/TVTurnPointer.h). Nothing until a display is turned; 0 once none is.
static void DMTVTurnPlan(NSString *why) {
    static int plan, pad, host; static uint64_t saidPlan, saidPad;
    os_unfair_lock_lock(&gDMTurnLock); int t = gDMTurnTook; os_unfair_lock_unlock(&gDMTurnLock);
    UIScreen *tv = t && !gDMInCtor ? DMTVTurnScreen() : nil; MSBDTurnPlan p = { 0 };
    if (tv && gDMTurnPlaced) {
        CGSize b = tv.bounds.size, i = [UIScreen mainScreen].fixedCoordinateSpace.bounds.size; int held = DMTVTurnHeldOf(DMRealInterfaceOrientation()); double corner = 0;
        @try { corner = [[[UIScreen mainScreen] valueForKey:@"_displayCornerRadius"] doubleValue]; } @catch (id e) {}
        MSBDTurnPlan q = { 1, t, gDMTurnWay, held, { held & 1 ? i.height : i.width, held & 1 ? i.width : i.height, b.width, b.height, gDMTurnSide, 0, corner, 0, 1, round(gDMTurnOffset) } }; p = q;
    }
    DMTVTurnRun(p.on && gDMTurnWay && !DMTVTurnLocked(), why);
    uint64_t w = MSBDTurnPlanWord(&p), d = p.on ? MSBDTurnPadWord(&p) : 0;
#if DEBUG
    if (gDMTurnSays) w |= 1ull << 60;
#endif
    if (w == saidPlan && d == saidPad) return;
    if (!host && (notify_register_check(MSBD_TURN_PAD, &pad) != NOTIFY_STATUS_OK || notify_register_check(MSBD_TURN_PLAN, &plan) != NOTIFY_STATUS_OK || notify_register_check(MSBD_TURN_HOST, &host) != NOTIFY_STATUS_OK)) return;
    saidPlan = w; saidPad = d;
    notify_set_state(host, w ? (uint64_t)getpid() : 0); notify_set_state(pad, d); notify_set_state(plan, w); notify_post(MSBD_TURN_PLAN);
    DMLog([NSString stringWithFormat:@"[tvturn] the pointer's plan (%@): %@", why, w ? [NSString stringWithFormat:@"%d quarters, display %.0f x %.0f %s %.0f, iPad %.0f x %.0f held %d, way %d", t, p.cross.tvW, p.cross.tvH, MSBDCrossSideTitle(p.cross.side), p.cross.offset, p.cross.padW, p.cross.padH, p.padTurn, p.way] : @"none"]);
}
// The arrangement said again to the pointer's own system (it takes an equal one for known).
static void DMTVTurnArrangeAgain(void) {
    id dm = MSBDDispGet([UIApplication sharedApplication], "displayManager"); NSDictionary *items = DMTVTurnIvar(dm, "_rootIdentityToDisplayArrangementItems"); SEL s = NSSelectorFromString(@"_setDisplayArrangementItem:forDisplay:");
    if (![items isKindOfClass:[NSDictionary class]] || ![dm respondsToSelector:s]) return;
    items = [items copy];
    DMLog([NSString stringWithFormat:@"[tvturn] the arrangement said again, %lu displays", (unsigned long)[(NSDictionary *)items count]]);
    for (id display in items) { ((void (*)(id, SEL, id, id))objc_msgSend)(dm, s, nil, display); ((void (*)(id, SEL, id, id))objc_msgSend)(dm, s, items[display], display); }
}

// ---- the change ----
static UIView *DMTVTurnNoHit(id self, SEL _cmd, CGPoint p, UIEvent *e) { return nil; }
static UIWindow *DMTVTurnBlack(UIScreen *tv) {
    DMSceneLayerKind kind = { "MSBDTurnBlackWindow", (IMP)DMTVTurnNoHit, NULL, "tvturn" };
    UIWindow *w = tv ? DMSceneLayer(tv, @"turnblack", 100000, kind, nil) : nil; w.backgroundColor = [UIColor blackColor];
    double side = MSBDTVLong(tv.bounds.size.width, tv.bounds.size.height); if (w && w.frame.size.height != side) w.frame = CGRectMake(0, 0, side, side);   // (dark whichever way the display stands)
    return w;
}
static BOOL DMTVTurnLaid(void) {   // the display has its turn, and SpringBoard's scene on it the display's size
    id cfg = nil; if (!DMTVTurnController(&cfg)) return YES;
    os_unfair_lock_lock(&gDMTurnLock); int took = gDMTurnTook; os_unfair_lock_unlock(&gDMTurnLock);
    UIScreen *s = DMTVTurnScreen(); CGSize a = DMSceneLayerSceneOf(s).coordinateSpace.bounds.size, b = s.bounds.size;
    return DMTVTurnOfConfig(cfg) == took && (b.width == b.height || (b.height > b.width) == MSBDTVUpright(took)) && a.width == b.width && a.height == b.height;   // (the turn is noted a moment before the screen has it)
}
static BOOL DMTVTurnTaken(void) {   // the display stands as the table has it
    id cfg = nil; if (!DMTVTurnController(&cfg)) return NO;
    os_unfair_lock_lock(&gDMTurnLock); int took = gDMTurnTook; os_unfair_lock_unlock(&gDMTurnLock); return DMTVTurnOfConfig(cfg) == took;
}
static void DMTVTurnUnsaid(NSString *why);
static void DMTVTurnLight(UIWindow *black, int left, NSString *why, void (^then)(void)) {   // the picture back, once everything is laid out
    if (left > 0 && !DMTVTurnLaid()) { UIWindow *w = DMTVTurnBlack(DMTVTurnScreen()); w.alpha = 1; w.hidden = NO; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTVTurnLight(black, left - 1, why, then); }); return; }
    CGSize z = DMSceneLayerSceneOf(DMTVTurnScreen()).coordinateSpace.bounds.size; DMLog([NSString stringWithFormat:@"[tvturn] %@: laid out for %.0f x %.0f, %d tenths later%@", why, z.width, z.height, MSBD_TV_TURN_LATE - left, left > 0 ? @"" : @" (not all of it)"]);
    DMTVTurnRootWindows(); DMTVTurnPlan(why);
    gDMTurnGoing = NO; UIWindow *b = DMTVTurnBlack(DMTVTurnScreen()) ?: black.windowScene ? black : nil; b.hidden = NO; b.alpha = 1;
    [UIView animateWithDuration:MSBD_TV_TURN_BLACK animations:^{ b.alpha = 0; } completion:^(BOOL f) { if (!gDMTurnGoing) b.hidden = YES; }];
    if (then && gDMTurnTry && (!DMTVTurnController(NULL) || !DMTVTurnTaken())) DMTVTurnUnsaid(@"the display did not take it"); else if (then) then();   // (no question about a picture that did not turn, nor for a display unplugged meanwhile, 691)
    DMTVTurnFollow(@"after the change");   // (a setting that changed meanwhile)
}
// The display to the turn the table has for it: black, turned, laid out, back. `then` once the picture is there again.
static void DMTVTurnGo(NSString *why, void (^then)(void)) {
    if (!DMTVTurnController(NULL) || !DMTVTurnHooks()) { DMTVTurnTable(); if (then && gDMTurnTry) DMTVTurnUnsaid(@"no display to turn"); else if (then) then(); return; }   // (no question about a display that is gone, 705)
    if (gDMTurnGoing) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTVTurnGo(why, then); }); return; }
    if (!then && DMTVTurnTaken()) return;   // (it stands so already)
    gDMTurnGoing = YES;
    UIWindow *black = DMTVTurnBlack(DMTVTurnScreen()); black.alpha = 0; black.hidden = NO;
    void (^turn)(void) = ^{
        DMTVTurnTable();   // (iPadOS keeps what it worked out when the display connected: asked to work it all out again)
        for (id c in DMTVTurnControllers()) ((void (*)(id, SEL, NSUInteger))objc_msgSend)(c, NSSelectorFromString(@"requestUpdate:"), MSBD_TV_TURN_UPDATE);   // (the one without the display does nothing)
        for (NSNumber *at in @[@0.05, @0.3, @0.7, @1.5]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(at.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMTVTurnRootWindows(); if (at.doubleValue == 0.7) DMTVTurnArrangeAgain(); DMTVTurnPlan(why); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_TV_TURN_DARK * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTVTurnLight(black, MSBD_TV_TURN_LATE, why, then); });
    };
    DMLog([NSString stringWithFormat:@"[tvturn] %@: %@", why, black ? @"through black" : @"no scene on the display to darken"]);
    if (!black) { turn(); return; }
    [UIView animateWithDuration:MSBD_TV_TURN_BLACK animations:^{ black.alpha = 1; } completion:^(BOOL f) { turn(); }];
}

// ---- the question ----
static void DMTVTurnEnd(BOOL keep, NSString *why) {
    NSString *d = gDMTurnTry; if (!d) return;
    int now = gDMTurnTryNow, was = gDMTurnTryWas;
    [gDMTurnTimer invalidate]; gDMTurnTimer = nil; gDMTurnTry = nil;
    UIView *q = gDMTurnQuestion; gDMTurnQuestion = nil; if (q && gOverlay == q) DMCloseOverlay();   // (only its own card)
    DMLog([NSString stringWithFormat:@"[tvturn] %@: %d quarters %@ (%@)", d, keep ? now : was, keep ? @"kept" : @"again", why]);
    if (keep || [gDMTurnAsked isEqualToString:d]) { gDMTurnNot = nil; MSBDDispStoreWrite(d, "disp", MSBD_TV_TURN_KEY, keep && now ? @(now) : nil, NO, nil); }   // (Revert for a display like the one that was turned: Standard)
    gDMTurnAsked = nil;
    DMDispWrite(d, "disp", MSBD_TV_TURN_TRY_KEY, nil, NO, nil);   // (the settings read again)
    DMTVTurnTable();
    if (!keep && now != was) DMTVTurnGo(@"back to the kept turn", nil);
}
static void DMTVTurnUnsaid(NSString *why) {   // the old turn again without an answer: nobody said no either, what was kept stays kept
    if (gDMTurnAsked) { gDMTurnNot = gDMTurnAsked; gDMTurnAsked = nil; }
    DMTVTurnEnd(NO, why);
}
static void DMTVTurnAsk(void) {
    if (!gDMTurnTry) return;
    gDMTurnTryAt = CACurrentMediaTime();
    __block __weak UILabel *line = nil;
    NSString *(^left)(void) = ^{ return [NSString stringWithFormat:@"It goes back in %d seconds.", MAX(0, (int)ceil(MSBD_TV_TURN_SECONDS - (CACurrentMediaTime() - gDMTurnTryAt)))]; };
    void (^show)(void) = ^{
        if (!DMKeepCardMayShow()) return;   // (locked while the picture was turning: the question comes with the unlock, below)
        UILabel *l = nil; UIControl *o = DMKeepCard(@"Keep this rotation?", &l, ^(BOOL keep) { DMTVTurnEnd(keep, @"the answer"); });
        if (o) { gDMTurnQuestion = o; line = l; l.text = left(); }
    };
    show();
    [gDMTurnTimer invalidate];
    gDMTurnTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        if (!gDMTurnTry) { [t invalidate]; return; }
        if (gDMTurnAsked && DMTVTurnLocked()) { gDMTurnTryAt = CACurrentMediaTime(); return; }   // (asked by itself when the display connected: nobody can answer yet)
        line.text = left();
        BOOL there = [DMTVTurnDisplay() isEqualToString:gDMTurnTry];
        if (!there) gDMTurnAsked = nil;   // (pulled out: no answer about it, the kept turn stays for the next time)
        if (MSBDTVTurnNow(-1, 1, 0, CACurrentMediaTime() - gDMTurnTryAt, there) < 0) {
            DMTVTurnUnsaid(there ? @"no answer" : @"the display is gone"); return;
        }
        if (!gDMTurnQuestion.superview && !gOverlay && DMKeepCardMayShow()) show();   // (another menu or dialog had taken its place, or the screen went off)
    }];
    if (gDMTurnAsked) MSBDCoreGateTimer(gDMTurnTimer);   // (asked by itself: it waits for the unlock, and with the screen off without a look, 677: it looked twice a second all night)
}
// A turn chosen in Settings, for the display that is connected. While the display is dark for the change before, the choice waits: that change asks
// its question about its own turn. Of several made meanwhile the last one counts.
static unsigned gDMTurnChoice;
static void DMTVTurnTake(NSString *display, int want, unsigned n) {
    if (n != gDMTurnChoice) return;
    if (gDMTurnGoing) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTVTurnTake(display, want, n); }); return; }
    if (![DMTVTurnDisplay() isEqualToString:display]) { DMLog([NSString stringWithFormat:@"[tvturn] %@ has no desktop of its own now: nothing turned", display]); return; }
    BOOL trying = [gDMTurnTry isEqualToString:display], not = [gDMTurnNot isEqualToString:display], asked = not || (trying && gDMTurnAsked); int kept = asked ? 0 : DMTVTurnKept(display);
    if (want == (trying ? gDMTurnTryNow : kept)) {
        if (not && !trying) { gDMTurnNot = nil; DMDispWrite(display, "disp", MSBD_TV_TURN_KEY, nil, NO, nil); }   // (Standard chosen for a display that stands so without an answer)
        return;
    }
    if (want == kept) { DMTVTurnEnd(NO, @"the kept turn chosen again"); return; }
    if (!DMTVTurnHooks()) return;
    DM_FEATURE_MARK("tv-turn");
    [gDMTurnTimer invalidate]; gDMTurnTimer = nil; UIView *q = gDMTurnQuestion; gDMTurnQuestion = nil; if (q && gOverlay == q) DMCloseOverlay();
    gDMTurnAsked = asked ? display : nil; gDMTurnTry = display; gDMTurnTryWas = kept; gDMTurnTryNow = want; gDMTurnTryAt = CACurrentMediaTime();
    DMDispWrite(display, "disp", MSBD_TV_TURN_TRY_KEY, @{ @"turn": @(want), @"at": @((long)time(NULL)) }, NO, nil);
    DMTVTurnGo([NSString stringWithFormat:@"%d quarters on trial", want], ^{ DMTVTurnAsk(); });
}
static void DMTVTurnSet(NSString *display, int want) { DMTVTurnTake(display, want, ++gDMTurnChoice); }
// Settings' requests (it has no display of its own to turn): taken, the key deleted. `drop`: SpringBoard has just started, a request or a trial from before is over.
static void DMTVTurnRequests(BOOL drop) {
    for (NSString *d in gDMDispCache.allKeys) {
        char k[MSBD_DISP_FLAT_MAX + 1], y[MSBD_DISP_FLAT_MAX + 1];
        id v = MSBDDispFlatKey(k, sizeof k, d.UTF8String, "disp", MSBD_TV_TURN_ASK_KEY) ? gDMDispCache[d][@(k)] : nil;
        id try = MSBDDispFlatKey(y, sizeof y, d.UTF8String, "disp", MSBD_TV_TURN_TRY_KEY) ? gDMDispCache[d][@(y)] : nil;
        if (drop && try) MSBDDispStoreWrite(d, "disp", MSBD_TV_TURN_TRY_KEY, nil, NO, nil);
        if (!v) continue;
        MSBDDispStoreWrite(d, "disp", MSBD_TV_TURN_ASK_KEY, nil, NO, nil);
        if (drop || ![v isKindOfClass:[NSNumber class]] || [v longValue] < 0 || [v longValue] > 3) continue;
        DMLog([NSString stringWithFormat:@"[tvturn] %@: Settings asks for %@ quarters", d, v]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMTVTurnSet(d, [v intValue]); });
    }
}
// Main queue: a setting changed (DMDispReload ran), a display came or went, the iPad was locked or unlocked. A display that connects gets its turn from the
// hooks; here only a turn that changed under a connected one (Display Settings switched off or on), a window that missed it, and the question about a
// display that only looks like the one that was turned.
static void DMTVTurnFollow(NSString *why) {
    if (@available(iOS 16.0, *)) {} else return;   // (iPadOS 15 has its own desktop, and its own Rotation)
    if (gDMInCtor) return;
    DMTVTurnRequests(NO);
    if (gDMTurnTry && !gDMDispLayerOn) { gDMTurnAsked = nil; DMTVTurnEnd(NO, @"Display Settings switched off"); return; }
    if (gDMTurnNot && !gDMTurnGoing && ![DMTVTurnDisplay() isEqualToString:gDMTurnNot]) gDMTurnNot = nil;   // (gone: asked again when it comes back)
    DMTVTurnTable();
    os_unfair_lock_lock(&gDMTurnLock); BOOL any = gDMTurnTable != nil; int took = gDMTurnTook; NSString *like = gDMTurnLike; os_unfair_lock_unlock(&gDMTurnLock);
    if (!any && !o_DMTurnTransform) return;   // (no display was ever turned)
    if (!DMTVTurnHooks()) return;
    id cfg = nil; id c = DMTVTurnController(&cfg);
    static int again;   // (a display that does not take its turn is not asked for ever: three times until it has one or is gone)
    if (!c || DMTVTurnOfConfig(cfg) == took) again = 0;
    else if (!gDMTurnGoing && again < 3) { again++; DMTVTurnGo(why, nil); return; }
    if (c && took) DMTVTurnRootWindows();
    if (c && !gDMTurnPlaced && took) DMTVTurnArrangeAgain();
    if (like && c && !gDMTurnGoing && !gDMTurnTry && !DMTVTurnLocked()) {   // (it may be another TV of the same make: kept only when somebody says so)
        os_unfair_lock_lock(&gDMTurnLock); gDMTurnLike = gDMTurnLikeId = nil; os_unfair_lock_unlock(&gDMTurnLock);
        if (took && [DMTVTurnDisplay() isEqualToString:like]) {
            DMLog([NSString stringWithFormat:@"[tvturn] %@ is known by its likeness only: asked again", like]);
            gDMTurnTry = gDMTurnAsked = like; gDMTurnTryWas = 0; gDMTurnTryNow = took; DMTVTurnAsk();
        }
    }
    DMTVTurnPlan(why);
}
static void DMTVTurnInit(void) {   // (from the constructor: UIKit and SpringBoard's objects are not asked yet)
    if (@available(iOS 16.0, *)) {} else return;
    DMTVTurnRequests(YES); DMTVTurnTable();
    static const char *const words[2] = { MSBD_TURN_RUN, MSBD_TURN_PLAN };   // (what a SpringBoard before this one had said, a crash with a turned display: taken back)
    for (int i = 0; i < 2; i++) { int t = 0; uint64_t w = 0; if (notify_register_check(words[i], &t) != NOTIFY_STATUS_OK) continue; notify_get_state(t, &w); if (w) { notify_set_state(t, 0); notify_post(words[i]); } notify_cancel(t); }
    if (gDMTurnTable) DMTVTurnHooks();   // (a display that is there already: its first size is asked for later)
}
#if DEBUG
static BOOL DMTVTurnTrigger(NSString *cmd) {   // tvturn_<0-3> (as Settings asks), tvturn_keep, tvturn_back, tvturn_way_<0|1>, tvturn_log_<0|1>, tvturn_state
    NSString *a = [cmd hasPrefix:@"tvturn_"] ? [cmd substringFromIndex:7] : nil, *d = DMTVTurnDisplay(); if (!a) return NO;
    if ([a isEqualToString:@"keep"]) DMTVTurnEnd(YES, @"trigger"); else if ([a isEqualToString:@"back"]) DMTVTurnEnd(NO, @"trigger");
    else if ([a hasPrefix:@"way_"]) { gDMTurnWay = [[a substringFromIndex:4] intValue] != 0; DMTVTurnPlan(@"trigger"); }
    else if ([a hasPrefix:@"log_"]) { gDMTurnSays = [[a substringFromIndex:4] intValue] != 0; DMTVTurnPlan(@"trigger"); }
    else if (a.length == 1 && d) DMDispWrite(d, "disp", MSBD_TV_TURN_ASK_KEY, @([a intValue]), NO, nil);
    UIScreen *s = DMTVTurnScreen(); CGSize panel = CGSizeZero; CGRect told = CGRectZero; DMTVTurnSizes(s, &panel, &told); NSMutableString *w = [NSMutableString string]; Class k = objc_getClass("_UIRootWindow");
    for (UIWindow *x in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) if ([x isKindOfClass:k] && x.screen != [UIScreen mainScreen]) {
        CGAffineTransform m = ((CGAffineTransform (*)(id, SEL))objc_msgSend)(x, NSSelectorFromString(@"_additionalRootLayerAffineTransform")); [w appendFormat:@" | %@ %@ screen %@ m [%.0f %.0f %.0f %.0f %.0f %.0f]", NSStringFromClass([x class]), NSStringFromCGRect(x.bounds), NSStringFromCGRect(x.screen.bounds), m.a, m.b, m.c, m.d, m.tx, m.ty]; }
    DMLog([NSString stringWithFormat:@"[tvturn] state: %@ kept %d took %d size %@ trial %@ %d->%d screen %@ x%.1f native %@ placed %d %s %.0f way %d%@", d, d ? DMTVTurnKept(d) : -1, gDMTurnTook, NSStringFromCGRect(told), gDMTurnTry, gDMTurnTryWas, gDMTurnTryNow,
           NSStringFromCGRect(s.bounds), s.scale, NSStringFromCGRect(s.nativeBounds), gDMTurnPlaced, MSBDCrossSideTitle(gDMTurnSide), gDMTurnOffset, gDMTurnWay, w]);
    return YES;
}
#endif
#endif
