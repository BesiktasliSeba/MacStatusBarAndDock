// test-lockedkeys.m -- a hardware keyboard's keys while the Lock Screen or the Cover Sheet shows (common/LockedKeys.h, 1.9.5.2): the shipped functions,
// cut out of the modules by test-lockedkeys.sh (CUT), run on stand-ins of UIKit's classes. A small world of a lock, a Cover Sheet, the screen, an app
// in front, two windows of ours with a text view each and the desktop goes through many random evenings; keys are pressed all the time.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include "../common/LockedKeys.h"

typedef double CGFloat;
static int gFails, gChecks;
#define CHECK(c, ...) do { gChecks++; if (!(c)) { if (gFails++ < 12) { printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } } while (0)

// ---- stand-ins ----
@class UIWindow, UIView;
@interface UIResponder : NSObject
- (BOOL)isFirstResponder; - (BOOL)becomeFirstResponder; - (BOOL)resignFirstResponder;
@end
@interface UIView : UIResponder
@property (nonatomic, weak) UIView *superview; @property (nonatomic, strong) NSMutableArray<UIView *> *subviews;
@property (nonatomic) BOOL hidden; @property (nonatomic) CGFloat alpha;
- (UIWindow *)window; - (BOOL)isDescendantOfView:(UIView *)v; - (void)addSubview:(UIView *)v; - (void)removeFromSuperview; - (BOOL)endEditing:(BOOL)f;
@end
@interface UIViewController : NSObject
@property (nonatomic, strong) UIViewController *presentedViewController; @end
@implementation UIViewController @end
@interface UIWindow : UIView
@property (nonatomic, strong) UIResponder *firstResponder; @property (nonatomic, strong) UIViewController *rootViewController; @property (nonatomic, strong) id windowScene;
- (BOOL)isKeyWindow; - (void)makeKeyWindow;
@end
static UIWindow *gKeyWindow;
@implementation UIResponder
- (BOOL)isFirstResponder { UIWindow *w = [self isKindOfClass:[UIView class]] ? [(UIView *)self window] : nil; return w && w.firstResponder == self; }
- (BOOL)becomeFirstResponder { UIWindow *w = [self isKindOfClass:[UIView class]] ? [(UIView *)self window] : nil; if (!w) return NO; w.firstResponder = self; return YES; }
- (BOOL)resignFirstResponder { UIWindow *w = [self isKindOfClass:[UIView class]] ? [(UIView *)self window] : nil; if (w && w.firstResponder == self) w.firstResponder = nil; return YES; }
@end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _subviews = [NSMutableArray array]; _alpha = 1; } return self; }
- (UIWindow *)window { for (UIView *v = self; v; v = v.superview) if ([v isKindOfClass:[UIWindow class]]) return (UIWindow *)v; return nil; }
- (BOOL)isDescendantOfView:(UIView *)o { for (UIView *v = self; v; v = v.superview) if (v == o) return YES; return NO; }
- (void)addSubview:(UIView *)v { [v removeFromSuperview]; [_subviews addObject:v]; v.superview = self; }
- (void)removeFromSuperview { [self resignFirstResponder]; [self.superview.subviews removeObjectIdenticalTo:self]; self.superview = nil; }
- (BOOL)endEditing:(BOOL)f { UIWindow *w = self.window; UIResponder *r = w.firstResponder; if ([r isKindOfClass:[UIView class]] && [(UIView *)r isDescendantOfView:self]) w.firstResponder = nil; return YES; }
@end
@implementation UIWindow
- (instancetype)init { if ((self = [super init])) { _rootViewController = [UIViewController new]; _windowScene = @"scene"; } return self; }
- (BOOL)isKeyWindow { return gKeyWindow == self; }
- (void)makeKeyWindow { gKeyWindow = self; }
@end
@interface UITextView : UIView @property (nonatomic) int typed; @end
@implementation UITextView @end
@interface UITextField : UIView @end
@implementation UITextField @end
@interface UIResponder (DMNativeFirst) + (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w; @end
@implementation UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w { UIResponder *r = w.firstResponder; return [r isKindOfClass:[UITextField class]] || [r isKindOfClass:[UITextView class]]; }
@end
@interface UIKeyCommand : NSObject @end
@implementation UIKeyCommand @end
@interface DMNativeWindow : UIView @property (nonatomic, strong) UITextView *text; @property (nonatomic) int keys; - (NSArray *)dm_keyCommands; @end
@implementation DMNativeWindow - (NSArray *)dm_keyCommands { return @[[UIKeyCommand new]]; } @end
@interface DMNativeKeyView : UIView - (NSArray<UIKeyCommand *> *)keyCommands; @end
@interface SBApplication : NSObject @property (nonatomic, copy) NSString *bundleIdentifier; @end
@implementation SBApplication @end
typedef struct { int hostLayerTakesKey, keyCatcherTakesFirstResponder; } MSBDPinNativeKeyFocus;
static MSBDPinNativeKeyFocus MSBDPinDecideNativeKeyFocus(int typing, int modal) { return (MSBDPinNativeKeyFocus){ typing, !typing && !modal }; }

// ---- the world ----
static BOOL gUILocked, gCover, gDMScreenOff, gStart, gNew;   // (gUILocked: what iPadOS reports; an iPad without a passcode reports none)
static SBApplication *gFront;
static int gLocks;                                            // (SpringBoard's focus locks held by ours)
static BOOL gHardware = YES;
static int gAsked;                                            // (the front window asked to take the keys)
static BOOL WorldLocked(void) { return gUILocked || gCover || gDMScreenOff; }
static id gNativeFocusLock, gDesktopKeysLock;
static NSString *gNativeFrontAtActivation;
static DMNativeWindow *gNativeActive;
static UIWindow *gNativeLayer, *gNativePinnedLayer;
static DMNativeKeyView *gNativeKeys;
static void DMLog(NSString *s) {}
#define DM_FEATURE_MARK(x) do {} while (0)
#define DMTestFlag(p) 0
#define MSBD_INTERNAL
#define MSBD_EXT15 0
static id MSBDFocusLock(id scene, NSString *why, NSString **how) { if (how) *how = @"t"; gLocks++; return [NSObject new]; }
static void MSBDFocusUnlock(id l) { if (l) gLocks--; }
static id DMSBManager(const char *n) { return @"mgr"; }
static BOOL DMLockUp(id m) { return gUILocked; }
static BOOL DMCoverSheetShown(void) { return gCover; }
static BOOL DMNewOS(void) { return gNew; }
static BOOL DMStarting(void) { return gStart; }
static BOOL DMBarLockedNow(void) { return gUILocked || gCover; }
static SBApplication *DMActiveApp(void) { return WorldLocked() && (arc4random() & 1) ? nil : gFront; }   // (behind the Lock Screen it may answer none)
static DMNativeWindow *DMNativeActiveApp(void) { return gNativeActive && !gNativeActive.hidden && !gNativeLayer.hidden ? gNativeActive : nil; }
static BOOL DMHardwareKeyboardAttached(void) { return gHardware; }
static BOOL DMDesktopKeysElsewhere(void) { return NO; }
static BOOL gDesktopKeysToNative;
static BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why) { gAsked++; return YES; }
@interface DMDesktop : UIView { @public BOOL _hasKeys; BOOL typing; int keys; }
- (BOOL)dm_hasKeys; - (BOOL)dm_ownsKeys; - (void)dm_setHasKeys:(BOOL)h; - (void)dm_typingEnd:(NSString *)why; - (BOOL)dm_handleKey:(id)k;
@end
static DMDesktop *gDesktop;
static BOOL DMDesktopHasKeysNow(void) { return gDesktop && [gDesktop dm_hasKeys]; }
static BOOL MSBDKeysLocked(void);
static void DMNativeKeysForLock(BOOL locked);
static void DMDesktopKeysForLock(BOOL locked);
#define MSBDNativeKeysForLock DMNativeKeysForLock
#define MSBDDesktopKeysForLock DMDesktopKeysForLock
@interface UIKey : NSObject @end
@implementation UIKey @end
@interface UIPress : NSObject @property (nonatomic, strong) UIKey *key; @end
@implementation UIPress @end
static int gOrig;
static BOOL DMNativeHandlePress(UIPress *p) { DMNativeWindow *w = DMNativeActiveApp(); if (!w) return NO; w.keys++; return YES; }
#include CUT
static BOOL MSBDKeysLocked(void) { return DMKeysLocked(); }
@implementation DMDesktop
- (BOOL)dm_hasKeys { return _hasKeys || typing || (!gNativeActive && !gFront); }
- (BOOL)dm_ownsKeys { return _hasKeys; }
- (void)dm_setHasKeys:(BOOL)h { _hasKeys = h; DMDesktopKeysFocus(h); }
- (void)dm_typingEnd:(NSString *)why { typing = NO; }
- (BOOL)dm_handleKey:(id)k { keys++; return YES; }
@end

// ---- the evenings ----
static DMNativeWindow *gWins[2];
static UIPress *gPress;
static void Press(void) { PressesBegan([NSSet setWithObject:gPress], nil); }
static int OurKeys(void) { return gWins[0].keys + gWins[1].keys + gDesktop->keys; }
static BOOL OurTyping(void) { return [UIResponder dm_currentFirstResponderIsIn:gNativeLayer] || gDesktop->typing; }
static void Activate(DMNativeWindow *w) {   // (DMNativeSetActive's order)
    if (!w) DMNativeFocus(NO);
    if (w == gNativeActive) { if (w) DMNativeTakeKeys(w); return; }
    DMNativeWindow *was = gNativeActive;
    gNativeActive = w;
    if (was) [was endEditing:YES];
    if (w && !was) gNativeFrontAtActivation = gFront.bundleIdentifier ?: @"";
    if (w) { if ([gDesktop dm_ownsKeys]) { gDesktopKeysToNative = YES; [gDesktop dm_setHasKeys:NO]; gDesktopKeysToNative = NO; } gDesktop->typing = NO; DMNativeTakeKeys(w); }
    else { [gNativeLayer endEditing:YES]; [gNativeKeys resignFirstResponder]; DMNativeFocus(NO); }
}
static void Tick(void) {   // (the watcher's look: the lock first, then the front app, as DMNativeTick)
    DMKeysLockSync();
    if (gNativeFocusLock && !DMNativeActiveApp()) DMNativeFocus(NO);
    NSString *front = DMActiveApp().bundleIdentifier;
    if (gNativeActive && front.length && gNativeFrontAtActivation && ![front isEqualToString:gNativeFrontAtActivation]) Activate(nil);
    if (gDesktopKeysLock && ![DMActiveApp().bundleIdentifier ?: @"" isEqualToString:gDesktopKeysFront]) [gDesktop dm_setHasKeys:NO];
}
static void Reset(void) {
    if (gNativeFocusLock) gLocks--; if (gDesktopKeysLock) gLocks--;
    gNativeFocusLock = nil; gDesktopKeysLock = nil; gDesktopKeysFront = nil; gDesktopKeysHeld = nil; gNativeActive = nil; gNativeFrontAtActivation = nil; gNativeKeysHeld = NO; gNativeTypingWas = nil;
    gUILocked = gCover = gDMScreenOff = gStart = NO; gHardware = YES;
    gFront = [SBApplication new]; gFront.bundleIdentifier = @"a";
    gNativeLayer = [UIWindow new]; gNativePinnedLayer = nil; gKeyWindow = nil;
    gNativeKeys = [DMNativeKeyView new]; [gNativeLayer addSubview:gNativeKeys];
    for (int i = 0; i < 2; i++) { gWins[i] = [DMNativeWindow new]; gWins[i].text = [UITextView new]; [gWins[i] addSubview:gWins[i].text]; [gNativeLayer addSubview:gWins[i]]; }
    gDesktop = [DMDesktop new];
    gPress = [UIPress new]; gPress.key = [UIKey new];
}
static void Behind(const char *where) {   // nothing of ours takes a key now
    int k = OurKeys(), o = gOrig; Press();
    CHECK(OurKeys() == k && gOrig == o + 1, "%s: a key pressed there reached a window of ours or the desktop", where);
    CHECK([gNativeKeys keyCommands].count == 0, "%s: the window's shortcuts are still offered", where);
}
static void Quiet(const char *where) {   // ... and nothing is held
    CHECK(gLocks == 0, "%s: SpringBoard's focus is still held %d time(s) for ours", where, gLocks);
    CHECK(!OurTyping(), "%s: a field of ours still has the typing", where);
    CHECK(!gNativeKeys.isFirstResponder, "%s: the shortcuts' catcher is still the first responder", where);
}
static void LockHow(int how, BOOL on) {
    if (how == 0) gUILocked = on;                              // the Lock Screen, a passcode, the screen on
    if (how == 1) gCover = on;                                 // Notification Center, or the Lock Screen of an iPad without a passcode
    if (how == 2) { gDMScreenOff = on; gUILocked = on; if (on) DMKeysLockSync(); }   // the Lock button (DMScreenPowerChanged)
}
int main(void) { @autoreleasepool {
    // the rule itself
    for (int i = 0; i < 8; i++) CHECK(MSBDKeysLockedNow(i & 1, i & 2, i & 4) == (i != 0 ? MSBDKeysLockedNow(i & 1, i & 2, i & 4) : 0) && !!MSBDKeysLockedNow(i & 1, i & 2, i & 4) == (i != 0), "the question, case %d", i);
    for (int i = 0; i < 32; i++) {
        int l = i & 1, h = !!(i & 2), a = !!(i & 4), o = !!(i & 8), other = !!(i & 16);
        MSBDLockKeysStep s = MSBDLockKeysStepFor(l, h, a, o, other), want = l ? (a && (!h || o) ? kMSBDLockKeysGive : kMSBDLockKeysNothing) : !h ? kMSBDLockKeysNothing : !a ? kMSBDLockKeysForget : other ? kMSBDLockKeysWait : kMSBDLockKeysTake;
        CHECK(s == want, "the step for locked %d held %d active %d holding %d other app %d is %d, not %d", l, h, a, o, other, s, want);
    }
    const char *hows[] = { "the Lock Screen", "the Cover Sheet", "the screen off" };
    for (int how = 0; how < 3; how++) for (int on15 = 0; on15 < 2; on15++) {
        gNew = !on15;
        // a text window being typed in
        Reset(); Activate(gWins[0]); [gWins[0].text becomeFirstResponder]; Tick();
        int k = OurKeys(); Press(); CHECK(OurKeys() == k + 1 && gLocks == 1, "unlocked: the active window has its keys and SpringBoard's focus");
        LockHow(how, YES); Behind(hows[how]);   // (before any look of the watcher)
        Tick(); Tick(); Behind(hows[how]); Quiet(hows[how]);
        CHECK(gNativeActive == gWins[0], "%s: the window is still the active one", hows[how]);
        LockHow(how, NO); if (how == 2) gUILocked = NO; for (int t = 0; t < 3; t++) Tick();
        k = OurKeys(); Press();
        CHECK(OurKeys() == k + 1 && gLocks == 1 && gWins[0].text.isFirstResponder && gKeyWindow == gNativeLayer, "back from %s: the window has the keys, and its text the typing (keys %d, locks %d, typing %d)", hows[how], OurKeys() - k, gLocks, gWins[0].text.isFirstResponder);
        // Finder, nothing typed: its shortcuts
        Reset(); Activate(gWins[0]); Tick(); CHECK(gNativeKeys.isFirstResponder && [gNativeKeys keyCommands].count == 1, "unlocked: the shortcuts are offered");
        LockHow(how, YES); Behind(hows[how]); Tick(); Quiet(hows[how]);
        LockHow(how, NO); if (how == 2) gUILocked = NO; Tick();
        CHECK(gNativeKeys.isFirstResponder && gLocks == 1 && !gWins[0].text.isFirstResponder, "back from %s: the shortcuts again, and no typing nobody began", hows[how]);
        // the desktop: an icon selected, an app in front
        Reset(); [gDesktop dm_setHasKeys:YES]; Tick(); CHECK(gLocks == 1, "unlocked: the selection has SpringBoard's focus");
        LockHow(how, YES); Behind(hows[how]); Tick(); Tick(); Quiet(hows[how]);
        for (int t = 0; t < 4; t++) { [gDesktop dm_ownsKeys] ? DMDesktopKeysFocus(YES) : (void)0; } Quiet("the desktop asks again behind the lock");
        LockHow(how, NO); if (how == 2) gUILocked = NO; Tick();
        CHECK(gLocks == 1 && gDesktop->_hasKeys, "back from %s: the selection has the keys again (locks %d)", hows[how], gLocks);
        // ... another app came to the front behind it
        Reset(); [gDesktop dm_setHasKeys:YES]; Tick(); LockHow(how, YES); Tick();
        gFront = [SBApplication new]; gFront.bundleIdentifier = @"b"; gAsked = 0;
        LockHow(how, NO); if (how == 2) gUILocked = NO; Tick();
        CHECK(gLocks == 0 && !gDesktop->_hasKeys && gAsked == 1, "back from %s with another app in front: the keys are its (locks %d, asked %d)", hows[how], gLocks, gAsked);
        Reset(); Activate(gWins[0]); [gWins[0].text becomeFirstResponder]; Tick(); LockHow(how, YES); Tick();
        gFront = [SBApplication new]; gFront.bundleIdentifier = @"b";
        LockHow(how, NO); if (how == 2) gUILocked = NO; int taken = 0; for (int t = 0; t < 3; t++) { DMKeysLockSync(); taken += gLocks; Tick(); }
        CHECK(taken == 0 && gLocks == 0 && gNativeActive == nil && !OurTyping(), "back from %s with another app in front: our window never takes its keys", hows[how]);
        // a name edited on the desktop
        Reset(); gDesktop->typing = YES; LockHow(how, YES); Behind(hows[how]); Tick(); Quiet(hows[how]);
        // a window made active behind the lock, and a field that comes up there
        Reset(); LockHow(how, YES); Tick(); Activate(gWins[1]); Quiet("a window made active behind the lock"); Behind(hows[how]);
        [gWins[1].text becomeFirstResponder]; Tick(); Quiet("a field that came up behind the lock");
        gNativeFrontAtActivation = @"a"; LockHow(how, NO); if (how == 2) gUILocked = NO; Tick();
        CHECK(gLocks == 1 && gNativeActive == gWins[1], "back from %s: a window made active behind it has the keys now", hows[how]);
        // the active window goes behind the lock
        Reset(); Activate(gWins[0]); [gWins[0].text becomeFirstResponder]; LockHow(how, YES); Tick(); [gWins[0] removeFromSuperview]; Activate(nil);
        LockHow(how, NO); if (how == 2) gUILocked = NO; Tick();
        CHECK(gLocks == 0 && !OurTyping() && !gNativeKeysHeld, "back from %s: a window closed behind it takes nothing", hows[how]);
    }
    // SpringBoard starting on 17 and later: the start's own way of asking
    Reset(); gNew = YES; gStart = YES; gUILocked = YES; Activate(gWins[0]); Behind("SpringBoard starting on the Lock Screen"); gUILocked = NO; gStart = NO;
    // many evenings
    srandom(677);
    for (int round = 0; round < 20000; round++) {
        Reset(); gNew = random() & 1;
        for (int step = 0; step < 24; step++) {
            switch (random() % 11) {
                case 0: gUILocked = !gUILocked; break;
                case 1: gCover = !gCover; break;
                case 2: gDMScreenOff = !gDMScreenOff; if (gDMScreenOff) DMKeysLockSync(); break;
                case 3: Activate(gWins[random() & 1]); break;
                case 4: Activate(nil); break;
                case 5: if (!WorldLocked() && gNativeActive) [gNativeActive.text becomeFirstResponder]; break;
                case 6: if (!WorldLocked()) [gDesktop dm_setHasKeys:YES]; break;
                case 7: if (!WorldLocked()) gDesktop->typing = YES; break;
                case 8: { SBApplication *n = [SBApplication new]; n.bundleIdentifier = random() & 1 ? @"a" : @"b"; gFront = random() % 5 ? n : nil; break; }
                default: if (!gDMScreenOff) Tick(); break;
            }
            if (WorldLocked()) {
                Behind("an evening");
                if (gDMScreenOff) continue;
                Tick(); Quiet("an evening, after a look");
            }
        }
        gUILocked = gCover = gDMScreenOff = NO; Tick(); Tick(); Tick();
        CHECK(gLocks == (gNativeFocusLock != nil) + (gDesktopKeysLock != nil), "an evening's end: every focus lock has its owner");
        if (gNativeActive) { int k = OurKeys(); Press(); CHECK(OurKeys() == k + 1 && gNativeFocusLock, "an evening's end: the active window has its keys"); }
        CHECK(!gNativeKeysHeld && !gDesktopKeysHeld, "an evening's end: nothing is still waiting for the screen");
    }
    printf("%s  %d checks, %d failed\n", gFails ? "FAIL" : "PASS", gChecks, gFails);
    return gFails ? 1 : 0;
} }
