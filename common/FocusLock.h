// FocusLock.h -- SpringBoard takes the keyboard focus for one of its own windows (our menus and panels, Finder's windows, the desktop's rename, the
// Wi-Fi password sheet, the Mac Switcher, the Dock's Downloads search) and gives it back when the returned lock is invalidated (MSBDFocusUnlock).
// SpringBoard only. Normally the front app holds the focus: without this, a hardware keyboard's keys go to the app, not to our field.
// Whichever call this iPadOS has, each checked (selector and type encoding) before it is made; the first that fits is used:
//   16/17: -[SBWorkspaceKeyboardFocusController/SBKeyboardFocusCoordinator lockFocusToSpringBoardWindowScene:forReason:] (a string reason)
//   15:    -lockFocusToSpringBoardForReason: (a string reason)
//   18:    -[SBKeyboardFocusCoordinator focusLockSpringBoardWindowScene:forReason:] (@32@0:8@16@24 on 18.5). Its reason is an
//          SBKeyboardFocusLockReason, a class with factory reasons only (+activeTransientOverlay, +systemModalAlert, +keyShortcutHUD, +floatingDock,
//          +appSwitcher, ...) and no initialiser that takes a string: a string there would be sent messages it does not answer. We take
//          +activeTransientOverlay (a transient overlay over the apps is what our windows are), else +systemModalAlert. The lock it returns is a
//          _BSCompoundAssertionAcquisitionReference: each holder invalidates its own.
//          The Mac Switcher stands in for iPadOS's App Switcher and takes the App Switcher's own reason, +appSwitcher (what
//          -[SBMainSwitcherControllerCoordinator _lockKeyboardFocusForSwitcherController:] locks with), else the overlays' (MSBDFocusLockSwitcher;
//          1.9.3). Why it matters, read in 18.5's SpringBoard: each display has its own focus member, and with Stage Manager and a second display
//          SBEmbeddedChamoisKeyboardFocusCoalition chooses between them each time a member asks or a lock changes
//          (-updatePolicyForArbitrationRequestFromMember:reason:). A lock reason of strength 2 (+appSwitcher, +commandTab, +systemModalAlert,
//          +controlCenter, +coverSheet) keeps its display against a display without one; with strength 1 or none on both sides, the display whose
//          strength-1 reason is new since the last choice wins, else the member that asked. +activeTransientOverlay is strength 1, so a lock with it
//          wins only while it is new: the other display's next request (its app asking the keyboard arbiter for the keys, its scene leaving or
//          coming, the pointer moving there) takes the focus back. A second lock with the same reason taken while the first is held never counts as
//          new: reasons are equal by name and strength (-[SBKeyboardFocusLockReason isEqual:]), so the display's preferences stay equal
//          (-[SBKeyboardFocusCoalitionMember updateCoalitionPreferencesWithReason:] keeps the old object, its old time).
//   16 and 17 with a second display (read in 16.6's and 17.5.1's -[SBWorkspaceKeyboardFocusController
//          _keyboardFocusPolicyForCurrentUIStateWithAppFocusTarget:]): a lock counts only while the scene it names is the one of the display the
//          focused app is on, or of the display used last. A lock on any other scene is taken and passed over, and the app keeps the keys. The
//          scene that counts then is also UIKit's: its key window is the application's, so UIKit types into the field that has it there. On 18 only
//          the iPad's own scene works. MSBDFocusLockOnDisplay is the lock for something of ours on a display that is not the iPad's.
// Anything missing or of another shape: nil, nothing is called (the field then simply gets no hardware keys while an app holds the focus).
#pragma once
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

// A method's type encoding without frame offsets or quoted class names ("@32@0:8@16@24" -> "@@:@@").
__attribute__((unused)) static NSString *MSBDFocusBareTypes(Method m) {
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (!e) return nil;
    NSMutableString *s = [NSMutableString string];
    for (const char *p = e; *p; p++) {
        if (*p >= '0' && *p <= '9') continue;
        if (*p == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
        [s appendFormat:@"%c", *p];
    }
    return s;
}
__attribute__((unused)) static BOOL MSBDFocusHas(id obj, SEL sel, NSString *types) {
    if (!obj || ![obj respondsToSelector:sel]) return NO;
    return [MSBDFocusBareTypes(class_getInstanceMethod(object_getClass(obj), sel)) isEqualToString:types];
}
// SpringBoard's keyboard focus controller (SBWorkspaceKeyboardFocusController on 15 to 17, SBKeyboardFocusCoordinator on 18), or nil.
__attribute__((unused)) static id MSBDFocusController(void) {
    Class wsc = objc_getClass("SBMainWorkspace");
    if (!wsc || ![(id)wsc respondsToSelector:@selector(sharedInstance)]) return nil;
    id ws = ((id (*)(id, SEL))objc_msgSend)((id)wsc, @selector(sharedInstance));
    SEL k = NSSelectorFromString(@"keyboardFocusController");
    return [ws respondsToSelector:k] ? ((id (*)(id, SEL))objc_msgSend)(ws, k) : nil;
}
// The 18 reason's factories, in the order they are taken (one list for the lock and for its readiness check below).
__attribute__((unused)) static NSArray<NSString *> *MSBDFocusReasonFactories18(void) { return @[@"activeTransientOverlay", @"systemModalAlert"]; }
// The Mac Switcher's (the App Switcher's own reason first, see above; the overlays' after it, so a lock is still taken should it ever be gone).
__attribute__((unused)) static NSArray<NSString *> *MSBDFocusReasonFactoriesSwitcher18(void) { return [@[@"appSwitcher"] arrayByAddingObjectsFromArray:MSBDFocusReasonFactories18()]; }
// The 18 reason object: the first of factories that is there (see above), or nil. *name (optional): that factory.
__attribute__((unused)) static id MSBDFocusLockReason18(NSArray<NSString *> *factories, NSString **name) {
    if (name) *name = nil;
    Class rc = objc_getClass("SBKeyboardFocusLockReason");
    if (!rc) return nil;
    for (NSString *f in factories) {
        SEL fs = NSSelectorFromString(f);
        Method fm = class_getClassMethod(rc, fs);
        if (!fm || ![MSBDFocusBareTypes(fm) isEqualToString:@"@@:"]) continue;
        id r = ((id (*)(id, SEL))objc_msgSend)((id)rc, fs);
        if ([r isKindOfClass:rc]) { if (name) *name = f; return r; }
    }
    return nil;
}
// The lock for scene (the window's scene; the 15 call takes none), its 18 reason the first there of reasons18. why names it in SpringBoard's own
// focus logs on 15-17. *how (optional) says which call was made, for our log: "16", "15", "18 +<the reason>", or nil when none fits.
__attribute__((unused)) static id MSBDFocusLockAs(UIWindowScene *scene, NSString *why, NSArray<NSString *> *reasons18, NSString **how) {
    if (how) *how = nil;
    id kfc = MSBDFocusController();
    if (!kfc) return nil;
    SEL s16 = NSSelectorFromString(@"lockFocusToSpringBoardWindowScene:forReason:"), s15 = NSSelectorFromString(@"lockFocusToSpringBoardForReason:");
    SEL s18 = NSSelectorFromString(@"focusLockSpringBoardWindowScene:forReason:");
    id lock = nil;
    @try {
        if (scene && MSBDFocusHas(kfc, s16, @"@@:@@")) { lock = ((id (*)(id, SEL, id, id))objc_msgSend)(kfc, s16, scene, why); if (how) *how = @"16"; }
        else if (MSBDFocusHas(kfc, s15, @"@@:@")) { lock = ((id (*)(id, SEL, id))objc_msgSend)(kfc, s15, why); if (how) *how = @"15"; }
        else if (scene && MSBDFocusHas(kfc, s18, @"@@:@@")) {
            NSString *name = nil;
            id reason = MSBDFocusLockReason18(reasons18, &name);
            if (reason) { lock = ((id (*)(id, SEL, id, id))objc_msgSend)(kfc, s18, scene, reason); if (how) *how = [@"18 +" stringByAppendingString:name]; }
        }
    } @catch (NSException *e) { lock = nil; }
    return lock;
}
// The lock for one of our overlays (menus, panels, windows, a field being typed in): on 18 with the overlays' reason.
__attribute__((unused)) static id MSBDFocusLock(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockAs(scene, why, MSBDFocusReasonFactories18(), how); }
// The Mac Switcher's lock: on 18 with the App Switcher's own reason.
__attribute__((unused)) static id MSBDFocusLockSwitcher(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockAs(scene, why, MSBDFocusReasonFactoriesSwitcher18(), how); }
// Does a lock count only on the display in use (16 and 17: the call that names a scene and takes a string)?
__attribute__((unused)) static BOOL MSBDFocusLocksByDisplay(void) { return MSBDFocusHas(MSBDFocusController(), NSSelectorFromString(@"lockFocusToSpringBoardWindowScene:forReason:"), @"@@:@@"); }
// The lock for something of ours on an external display. By display (16 and 17): one on that display's scene and one on the iPad's, so SpringBoard
// keeps the keys also while the pointer rests on the iPad -- with one alone the app in use on the other display gets what is typed for us. Their
// reasons differ: SpringBoard keeps one scene per reason. Elsewhere (18) the iPad's scene, as before. Given back by MSBDFocusUnlock, whole.
__attribute__((unused)) static id MSBDFocusLockOnDisplay(UIWindowScene *display, UIWindowScene *ipad, NSString *why, NSString **how) {
    if (!MSBDFocusLocksByDisplay()) return MSBDFocusLock(ipad, why, how);
    id there = display ? MSBDFocusLock(display, why, how) : nil, here = ipad ? MSBDFocusLock(ipad, [why stringByAppendingString:@", the iPad's scene"], how) : nil;
    return there && here ? @[there, here] : there ?: here;
}
// The lock for something of ours that stands in `scene`, on whichever display that is (649, 650, 654): on the iPad's as MSBDFocusLock, on another one as above.
// Our menus and questions there named the iPad's scene alone, the settings panel and the Downloads stack the display's alone: one of the two is passed
// over (16 and 17: the iPad's, 18: the display's), and Esc and what was typed went to the app behind them.
__attribute__((unused)) static id MSBDFocusLockIn(UIWindowScene *scene, NSString *why, NSString **how) {
    UIScreen *pad = [UIScreen mainScreen];
    if (!scene || !scene.screen || scene.screen == pad) return MSBDFocusLock(scene, why, how);
    UIWindowScene *ipad = nil;
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes)
        if (!ipad && [s isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)s).screen == pad) ipad = (UIWindowScene *)s;
    return MSBDFocusLockOnDisplay(scene, ipad, why, how);
}
// Gives a lock back (nil: nothing), or each of them.
__attribute__((unused)) static void MSBDFocusUnlock(id lock) {
    if ([lock isKindOfClass:[NSArray class]]) { for (id l in (NSArray *)lock) MSBDFocusUnlock(l); return; }
    if (lock && [lock respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(lock, @selector(invalidate));
}
// iPadOS 18+: is the typed call above there, with a reason to give it? Class lookups only (nothing is made, called or initialised), so it can be
// asked at any time, before SpringBoard is up. The features whose fields or keys need SpringBoard to hold the focus (the Mac Switcher, the Wi-Fi
// menu's password sheet, the desktop's rename) go on on 18+ only with it (15-17 keep their own calls, unchanged).
__attribute__((unused)) static BOOL MSBDFocusLock18Ready(void) {
    Class kc = objc_getClass("SBKeyboardFocusCoordinator"), rc = objc_getClass("SBKeyboardFocusLockReason");
    if (!kc || !rc) return NO;
    Method m = class_getInstanceMethod(kc, NSSelectorFromString(@"focusLockSpringBoardWindowScene:forReason:"));
    if (!m || ![MSBDFocusBareTypes(m) isEqualToString:@"@@:@@"]) return NO;
    for (NSString *f in MSBDFocusReasonFactories18()) {
        Method fm = class_getClassMethod(rc, NSSelectorFromString(f));
        if (fm && [MSBDFocusBareTypes(fm) isEqualToString:@"@@:"]) return YES;
    }
    return NO;
}
