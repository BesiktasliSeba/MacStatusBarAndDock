// AlertQueue.h -- one rule for every alert of ours in SpringBoard (layering audit F7, 2026-09-26).
// Our alerts (engine warnings and "Respring to Finish Switching Engines" in the status bar part, the welcome, the crash guard's notice in the
// loader, "MacStatusBar Is Off" in the Dock part) each sit on a window of their own above everything, the Lock Screen included. Two rules:
//  - one at a time: every alert window is marked (MSBD_ALERT_ID), and an alert waits while another marked window is up. The parts are separate
//    libraries, so the shared state is SpringBoard's own window list, not a variable.
//  - never over the Lock Screen: an alert is not shown while locked, and one that is up closes as soon as the iPad locks, the screen goes off or
//    the Cover Sheet (Lock Screen / Notification Center) comes down; the caller decides whether it comes back after the unlock.
//  - never during Guided Access (1.3.7, audit M-7): the same as locked -- an alert waits until the session ends, one that is up is put away, and
//    the caller decides whether it comes back (a Respring button must never work while the iPad is kept in one app).
#pragma once
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <notify.h>
#include <dlfcn.h>
#import "GuidedAccess.h"
#include "AlertRoom.h"   // (370: the keyboard's room under a text-field alert in a turned SpringBoard)

#define MSBD_ALERT_ID @"MSBDAlertWindow"

static inline NSArray<UIWindow *> *MSBDAlertAllWindows(void) {
    SEL allSel = NSSelectorFromString(@"allWindowsIncludingInternalWindows:onlyVisibleWindows:");   // (UIKit's private list: every window of the process)
    if ([UIWindow respondsToSelector:allSel]) return ((NSArray *(*)(id, SEL, BOOL, BOOL))objc_msgSend)([UIWindow class], allSel, YES, NO);
    NSMutableArray *all = [NSMutableArray array];
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) if ([sc isKindOfClass:[UIWindowScene class]]) [all addObjectsFromArray:((UIWindowScene *)sc).windows];
    return all;
}
// Is an alert of ours on screen (from any of our libraries)? `except`: the caller's own window, not counted.
static inline BOOL MSBDAlertBusy(UIWindow *except) {
    for (UIWindow *w in MSBDAlertAllWindows())
        if (w != except && !w.hidden && [w.accessibilityIdentifier isEqualToString:MSBD_ALERT_ID]) return YES;
    return NO;
}
static inline BOOL MSBDAlertCallBool(id obj, NSString *name) {
    SEL s = NSSelectorFromString(name);
    return obj && [obj respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(obj, s);
}
static inline id MSBDAlertShared(const char *cls) {
    Class c = objc_getClass(cls);
    SEL s = NSSelectorFromString(@"sharedInstance");
    // (iPadOS 17+: +sharedInstanceIfExists, as SpringBoard asks -- an early +sharedInstance crashes there; issue #1. 15/16: as before)
    SEL e = NSSelectorFromString(@"sharedInstanceIfExists");
    if (c && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17 && [c respondsToSelector:e]) return ((id (*)(id, SEL))objc_msgSend)((id)c, e);
    return c && [c respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)((id)c, s) : nil;
}
// Locked, screen off, the Cover Sheet (Lock Screen / Notification Center) showing, or a Guided Access session running.
static inline BOOL MSBDAlertLockedOrCovered(void) {
    if (MSBDGuidedAccessActive()) return YES;
    static int lockToken = 0, blankToken = 0;
    if (!lockToken) notify_register_check("com.apple.springboard.lockstate", &lockToken);
    if (!blankToken) notify_register_check("com.apple.springboard.hasBlankedScreen", &blankToken);
    uint64_t locked = 0, blank = 0;
    if (lockToken) notify_get_state(lockToken, &locked);
    if (blankToken) notify_get_state(blankToken, &blank);
    if (blank) return YES;
    // com.apple.springboard.lockstate stays 1 after a respring with "Skip Lock Screen After Respring" (the passcode has not been entered since, but
    // the Home Screen is up and usable): taken as "locked", the engine warning and the "Respring to Finish Switching Engines" question never showed
    // after a respring until a lock and unlock (iPad 2, 26 Sep). SpringBoard's own UI lock state decides when it is available; the raw lock state
    // only when it is not.
    id lm = MSBDAlertShared("SBLockScreenManager");
    if (lm && [lm respondsToSelector:NSSelectorFromString(@"isUILocked")]) { if (MSBDAlertCallBool(lm, @"isUILocked")) return YES; }
    else if (locked) return YES;
    id cs = MSBDAlertShared("SBCoverSheetPresentationManager");
    return MSBDAlertCallBool(cs, @"isVisible") || MSBDAlertCallBool(cs, @"isPresented");
}
// SpringBoard's window scene on the iPad's own screen. With an external display (iPadOS 16: TrollPad's extended display or Stage Manager) SpringBoard
// also has scenes on the TV, and "the first window scene" could be one of those: an alert (or another window of ours) then opened on the TV, or on
// a TV scene nobody looks at. The first window scene on the main screen is taken; without an external display every scene is on the main screen,
// so this is the same scene as before. Falls back to the first window scene of any screen.
static inline UIWindowScene *MSBDMainWindowScene(void) {
    UIWindowScene *first = nil;
    UIScreen *main = [UIScreen mainScreen];
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        if (!first) first = (UIWindowScene *)sc;
        UIScreen *s = nil;
        @try { s = ((UIWindowScene *)sc).screen; } @catch (id e) {}
        if (!s || s == main) return (UIWindowScene *)sc;
    }
    return first;
}
// ---- the keyboard's room under a text-field alert in a turned SpringBoard (370; the rule and its why: AlertRoom.h) --------------------------------
// Our alert windows are of one class made at run time (MSBDAlertHostWindow, UIWindow's subclass; several libraries include this header, so it is
// looked up first): each keeps the frames of the keyboard notifications whose frames are in the window scene's space (End and Begin, and the
// keyboard already up when it came), and its convertRect:fromCoordinateSpace: takes such a frame from the scene's space instead of the screen's
// turned space, only while the two disagree, on the iPad's own screen. Nothing runs at rest: the window observes only while it exists.
static inline const void *MSBDAlertKBKey(void) { return (const void *)sel_registerName("msbd_kbFrames"); }   // (one key in every library)
static inline void MSBDAlertKBKeep(UIWindow *w, CGRect r) {
    if (!w || !MSBDAlertRectFinite(r) || r.size.width <= 0.0 || r.size.height <= 0.0) return;
    NSMutableArray<NSValue *> *kept = objc_getAssociatedObject(w, MSBDAlertKBKey());
    if (!kept) { kept = [NSMutableArray array]; objc_setAssociatedObject(w, MSBDAlertKBKey(), kept, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    [kept addObject:[NSValue valueWithCGRect:r]];
    while (kept.count > 8) [kept removeObjectAtIndex:0];
}
static inline BOOL MSBDAlertKBSeen(UIWindow *w, CGRect r) {
    for (NSValue *v in (NSArray<NSValue *> *)objc_getAssociatedObject(w, MSBDAlertKBKey())) if (MSBDAlertKeyboardFrameIs(v.CGRectValue, r)) return YES;
    return NO;
}
// The window's scene space when it disagrees with the screen's turned space (on the main thread, the iPad's own screen), else nil.
static inline id<UICoordinateSpace> MSBDAlertTurnedSceneSpace(UIWindow *w) {
    if (![NSThread isMainThread]) return nil;
    UIScreen *screen = w.screen;
    UIWindowScene *scene = w.windowScene;
    if (!screen || screen != [UIScreen mainScreen] || !scene) return nil;
    id<UICoordinateSpace> sceneSpace = scene.coordinateSpace, turned = screen.coordinateSpace;
    if (!sceneSpace || !turned) return nil;
    CGRect probe = MSBDAlertSpaceProbe();
    return MSBDAlertSpacesAgree(probe, [sceneSpace convertRect:probe toCoordinateSpace:turned]) ? nil : sceneSpace;
}
// Which space a keyboard frame is in (AlertRoom.h): 1 the scene's, 0 the turned one, -1 cannot tell.
static inline int MSBDAlertKBSpace(UIWindow *w, id<UICoordinateSpace> sceneSpace, CGRect r) {
    if (!MSBDAlertRectFinite(r)) return -1;
    UIScreen *screen = w.screen;
    return MSBDAlertKeyboardFrameSpace(r, [sceneSpace convertRect:r toCoordinateSpace:screen.coordinateSpace], screen.bounds);
}
static inline BOOL MSBDAlertKBRect(id v, CGRect *r) {
    if (![v isKindOfClass:[NSValue class]] || strcmp([(NSValue *)v objCType], @encode(CGRect))) return NO;
    *r = [(NSValue *)v CGRectValue];
    return YES;
}
// Frames of no height right after the docked keyboard (1.9.2, AlertRoom.h MSBDAlertSliverStandsIn): the window keeps the docked keyboard's last
// frame in the scene's space and when it came, and the frames of no height that stand for it (until "will hide" or a keyboard in the turned space).
// Whose keyboard a message is about counts (UIKeyboardIsLocalUserInfoKey; `local`): while the docked keyboard is this app's own, another app's "will
// hide" or keyboard does not end it, and its frames of no height stand for ours whenever they come (AlertRoom.h).
static inline const void *MSBDAlertKBDockedKey(void) { return (const void *)sel_registerName("msbd_kbDocked"); }   // (one key in every library)
static inline void MSBDAlertKBDockedNote(UIWindow *w, NSString *name, BOOL local, BOOL he, CGRect e, int endSpace) {
    double now = [NSProcessInfo processInfo].systemUptime;
    NSMutableDictionary *d = objc_getAssociatedObject(w, MSBDAlertKBDockedKey());
    BOOL another = d && !local && [d[@"local"] boolValue];   // (our own docked keyboard is up, this is about another app's)
    if (!another && ([name isEqualToString:UIKeyboardWillHideNotification] || (he && endSpace == 0))) {   // (the keyboard goes, or is in the turned space)
        if (d) objc_setAssociatedObject(w, MSBDAlertKBDockedKey(), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!he) return;
    if (endSpace == 1) {   // (the docked keyboard on the screen, its frame in the scene's space)
        if (another) return;
        if (!d) { d = [NSMutableDictionary dictionary]; objc_setAssociatedObject(w, MSBDAlertKBDockedKey(), d, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        d[@"frame"] = [NSValue valueWithCGRect:e];
        d[@"at"] = @(now);
        d[@"local"] = @(local);
        return;
    }
    if (!d || !MSBDAlertRectIsSliver(e)) return;
    NSMutableArray<NSValue *> *slivers = d[@"slivers"];
    if (!slivers) d[@"slivers"] = slivers = [NSMutableArray array];
    for (NSUInteger i = slivers.count; i-- > 0;) if (MSBDAlertSameRect(slivers[i].CGRectValue, e)) [slivers removeObjectAtIndex:i];
    if (MSBDAlertSliverStandsIn(e, [d[@"frame"] CGRectValue], now - [d[@"at"] doubleValue], another)) [slivers addObject:[NSValue valueWithCGRect:e]];
    while (slivers.count > 8) [slivers removeObjectAtIndex:0];
}
// Does `r` stand for the docked keyboard (a frame of no height kept above)? Its frame in the scene's space, in `docked`.
static inline BOOL MSBDAlertKBStandIn(UIWindow *w, CGRect r, CGRect *docked) {
    NSDictionary *d = objc_getAssociatedObject(w, MSBDAlertKBDockedKey());
    if (!d || !MSBDAlertRectIsSliver(r)) return NO;
    for (NSValue *v in (NSArray<NSValue *> *)d[@"slivers"]) if (MSBDAlertSameRect(v.CGRectValue, r)) { *docked = [d[@"frame"] CGRectValue]; return YES; }
    return NO;
}
static inline void MSBDAlertKBNote(id self, SEL _cmd, NSNotification *n) {
    (void)_cmd;
    id<UICoordinateSpace> sceneSpace = MSBDAlertTurnedSceneSpace(self);
    if (!sceneSpace) return;
    CGRect e = CGRectNull, b = CGRectNull;
    BOOL he = MSBDAlertKBRect(n.userInfo[UIKeyboardFrameEndUserInfoKey], &e), hb = MSBDAlertKBRect(n.userInfo[UIKeyboardFrameBeginUserInfoKey], &b);
    int endSpace = he ? MSBDAlertKBSpace(self, sceneSpace, e) : -1;
    id mine = n.userInfo[UIKeyboardIsLocalUserInfoKey];
    MSBDAlertKBDockedNote(self, n.name, ![mine respondsToSelector:@selector(boolValue)] || [mine boolValue], he, e, endSpace);   // (1.9.2: before the test below; a frame of no height tells no space)
    int space = MSBDAlertNotificationSpace(endSpace, hb ? MSBDAlertKBSpace(self, sceneSpace, b) : -1);
    if (space != 1) return;   // (the turned space, or cannot tell: UIKit's own reading)
    if (he) MSBDAlertKBKeep(self, e);
    if (hb) MSBDAlertKBKeep(self, b);
}
// The keyboard already up when the alert comes: UIKit's alert takes UIKeyboardSceneDelegate's visibleFrameInView:nil then (the same test).
static inline void MSBDAlertKBKeepVisible(UIWindow *w) {
    id<UICoordinateSpace> sceneSpace = MSBDAlertTurnedSceneSpace(w);
    Class c = objc_getClass("UIKeyboardSceneDelegate");
    SEL act = sel_registerName("activeKeyboardSceneDelegate"), vis = sel_registerName("visibleFrameInView:");
    Method am = (sceneSpace && c) ? class_getClassMethod(c, act) : NULL;
    if (!am || strcmp(method_getTypeEncoding(am), "@16@0:8")) return;
    id ksd = ((id (*)(id, SEL))method_getImplementation(am))((id)c, act);
    Method vm = ksd ? class_getInstanceMethod(object_getClass(ksd), vis) : NULL;
    const char *vt = vm ? method_getTypeEncoding(vm) : NULL;
    if (!vt || strncmp(vt, "{CGRect=", 8)) return;
    CGRect r = ((CGRect (*)(id, SEL, id))method_getImplementation(vm))(ksd, vis, nil);
    if (MSBDAlertKBSpace(w, sceneSpace, r) == 1) MSBDAlertKBKeep(w, r);
}
static inline CGRect MSBDAlertWindowConvert(id self, SEL cmd, CGRect r, id<UICoordinateSpace> space) {
    CGRect (*base)(id, SEL, CGRect, id<UICoordinateSpace>) = (CGRect (*)(id, SEL, CGRect, id<UICoordinateSpace>))class_getMethodImplementation([UIWindow class], cmd);
    UIWindow *w = self;
    if (space && [NSThread isMainThread] && MSBDAlertKBSeen(w, r) && space == (id)w.screen.coordinateSpace) {
        id<UICoordinateSpace> sceneSpace = MSBDAlertTurnedSceneSpace(w);
        if (sceneSpace) return base(self, cmd, r, sceneSpace);   // (the keyboard's frame where it is: the scene's space)
    }
    CGRect docked = CGRectNull;
    if (space && [NSThread isMainThread] && MSBDAlertKBStandIn(w, r, &docked) && space == (id)w.screen.coordinateSpace) {
        id<UICoordinateSpace> sceneSpace = MSBDAlertTurnedSceneSpace(w);
        if (sceneSpace) return base(self, cmd, docked, sceneSpace);   // (1.9.2: a frame of no height right after the docked keyboard: that keyboard)
    }
    return base(self, cmd, r, space);
}
static inline Class MSBDAlertWindowClass(void) {
    Class k = objc_lookUpClass("MSBDAlertHostWindow");
    if (k) return k;
    SEL conv = @selector(convertRect:fromCoordinateSpace:);
    Method m = class_getInstanceMethod([UIWindow class], conv);
    if (!m || strncmp(method_getTypeEncoding(m), "{CGRect=", 8)) return [UIWindow class];   // (not as read: plain windows, UIKit's own conversion)
    k = objc_allocateClassPair([UIWindow class], "MSBDAlertHostWindow", 0);
    if (!k) return objc_lookUpClass("MSBDAlertHostWindow") ?: [UIWindow class];
    class_addMethod(k, conv, (IMP)MSBDAlertWindowConvert, method_getTypeEncoding(m));
    class_addMethod(k, sel_registerName("msbd_kbNote:"), (IMP)MSBDAlertKBNote, "v24@0:8@16");
    objc_registerClassPair(k);
    return k;
}
// A marked alert window at `level`, shown (empty: the caller presents its UIAlertController on the root view controller). On the iPad's own screen.
static inline UIWindow *MSBDMakeAlertWindow(CGFloat level) {
    UIWindowScene *scene = MSBDMainWindowScene();
    Class wc = MSBDAlertWindowClass();
    UIWindow *w = scene ? [(UIWindow *)[wc alloc] initWithWindowScene:scene] : [(UIWindow *)[wc alloc] initWithFrame:[UIScreen mainScreen].bounds];
    w.accessibilityIdentifier = MSBD_ALERT_ID;
    w.windowLevel = level;
    w.backgroundColor = [UIColor clearColor];
    w.rootViewController = [UIViewController new];
    if (wc != [UIWindow class]) {   // (370: the keyboard's frames, kept before UIKit's alert reads them -- this window observes first)
        SEL note = sel_registerName("msbd_kbNote:");
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        NSString * const *priv = (NSString * const *)dlsym(RTLD_DEFAULT, "UIKeyboardPrivateWillChangeFrameNotification");
        if (priv && [*priv isKindOfClass:[NSString class]]) [nc addObserver:w selector:note name:*priv object:nil];
        for (NSString *name in @[UIKeyboardWillShowNotification, UIKeyboardWillChangeFrameNotification, UIKeyboardDidChangeFrameNotification, UIKeyboardWillHideNotification])
            [nc addObserver:w selector:note name:name object:nil];
        MSBDAlertKBKeepVisible(w);
    }
    w.hidden = NO;
    return w;
}
// Watches a shown alert window (twice a second, only while it is up): when the iPad locks, the screen goes off or the Cover Sheet comes down, the
// alert is put away without animation and its window hidden, and `closed` runs (the caller clears its own reference and decides about showing it
// again after the unlock). Nothing runs once the window is hidden or gone by other means (a button).
static inline void MSBDAlertCloseOnLock(UIWindow *window, void (^closed)(void)) {
    __weak UIWindow *weakW = window;
    __block void (^check)(void);
    void (^body)(void) = ^{
        UIWindow *w = weakW;
        if (!w || w.hidden) { check = nil; return; }
        if (MSBDAlertLockedOrCovered()) {
            UIViewController *root = w.rootViewController;
            if (root.presentedViewController) [root dismissViewControllerAnimated:NO completion:nil];
            w.hidden = YES;
            check = nil;
            if (closed) closed();
            return;
        }
        void (^again)(void) = check;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
    };
    check = body;
    dispatch_async(dispatch_get_main_queue(), body);
}
