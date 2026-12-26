// TabMuteTweak — the Tab key on a hardware keyboard toggles Mute, systemwide.
//
// Loaded into every UIKit process (filter com.apple.UIKit, like GraveEscapeTweak), in two parts:
//
//  1. Every app (and SpringBoard itself): a plain Tab press arrives in -[UIApplication sendEvent:] as a
//     UIPhysicalKeyboardEvent with _keyCode 43 (HID usage 0x2B). We swallow the key-down and key-up so the app never
//     sees Tab, and on the first key-down (not on auto-repeat) post a Darwin notification.
//  2. SpringBoard only: on that notification, flip ONE shared "muted" state and apply it everywhere:
//       - the sound: -[AVSystemController toggleActiveCategoryMuted] (set, not toggled, so it never gets out of step);
//       - the ringer mute (-[SBRingerControl setRingerMuted:]), which is what SingleMute's status bar icon and Control
//         Center's mute control show, so they always agree with the Tab key;
//       - the volume HUD, shown with the muted look (crossed-out speaker, empty bar) or the normal look. The HUD reads its
//         level from -[SBVolumeControl elasticValueViewControllerCurrentValue:]; while we are showing "muted" that
//         returns 0, exactly what the stock HUD does at volume 0.
//     The other direction: when the ringer mute is changed by something else (Control Center, SingleMute, the mute
//     switch) the sound mute follows. SpringBoard also restores the saved ringer state a moment after every respring;
//     that is ignored (first ReadyDelay seconds, and only real changes count), or every respring would mute the audio.
//     The apps cannot do any of this themselves; these controllers belong to SpringBoard.
//
// Only a bare Tab is taken. With Shift, Control, Option, Command or Globe held (Shift+Tab, Cmd+Tab app switching, Ctrl+Tab in
// browsers; Globe since 1.8.7, so Globe-Tab is free for a shortcut of yours) the key is left alone. Caps Lock is ignored. A bare Tab one of your
// own shortcuts is on (KeyPilot's: Custom Shortcuts need a modifier) is left to it (common/KeyboardChords.h, SpringBoard's kMSBDKCYoursState).
//
// The Settings switch (Settings > Keyboard, shown while a hardware keyboard is attached; off for a new install): apps cannot easily read
// Settings' data, so SpringBoard reads the switch and publishes it as Darwin notification state (kEnabledState, 1 = on; unset = off) and, since
// 1.8.9.3, posts that name; every process keeps its copy, read again at that post (common/NotifyCache.h), so a key never waits on notifyd (one
// message to notifyd on every key before). Flipping the switch therefore takes effect at once, in every app, with no respring.
//
// Apps that need Tab (a terminal, a virtual machine) can be excluded below.

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <string.h>
#import <dlfcn.h>
#include <notify.h>
#include "../common/KeyboardChords.h"   // (a bare Tab that is one of your own shortcuts: kMSBDKCYoursState)
#include "../common/TabMuteRule.h"
#include "../common/NotifyCache.h"      // (1.8.9.3: the switch kept in the process, gTMSwitch)

#define kHIDTab 43                // HID keyboard usage 0x2B
#define kBlockingModifiers 0x9E0000   // Shift 0x20000, Control 0x40000, Option 0x80000, Command 0x100000, Globe 0x800000
#define kToggleNotification "com.besiktasliseba.tabmutetweak.toggle"
#define kEnabledState       "com.besiktasliseba.tabmutetweak.enabled"        // notification state: 1 = switched on in Settings (unset = off)
#define kPrefsChanged       "com.besiktasliseba.tabmutetweak/prefsChanged"   // posted by the Settings switch
#define kPrefsDomain        CFSTR("com.besiktasliseba.tabmutetweak")

@interface UIPhysicalKeyboardEvent : UIEvent
- (long long)_keyCode;
- (long long)_modifierFlags;
- (BOOL)_isKeyDown;
- (BOOL)_isARepeat;
@end

static BOOL InSpringBoard(void) {
    static BOOL v;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ v = strcmp(getprogname(), "SpringBoard") == 0; });
    return v;
}

static MSBDNotifyWord gTMSwitch;   // (kEnabledState, watched from the constructor: read again at each post of it)
static BOOL TabMuteSwitchedOff(void) {   // (off unless SpringBoard has published "on": a new install starts off)
    return MSBDNotifyWordLive(&gTMSwitch) != 1;
}

// A bare Tab is one of your own shortcuts (SpringBoard's state for the key tweaks), asked at a Tab press only.
static BOOL TabIsYours(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(kMSBDKCYoursState, &token) != NOTIFY_STATUS_OK) { token = NOTIFY_TOKEN_INVALID; return NO; }
    uint64_t st = 0;
    return notify_get_state(token, &st) == NOTIFY_STATUS_OK && (st & kMSBDKCYoursTab);
}

static BOOL AppIsExcluded(void) {
    static BOOL excluded;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *bid = NSBundle.mainBundle.bundleIdentifier ?: @"";
        excluded = MSBDTabMuteBundleTakesTab(bid.UTF8String);
    });
    return excluded;
}

// Hardening: the four private key-event getters are checked once (per process) before they are ever called; on an iPadOS build without them
// Tab simply passes through untouched instead of crashing every app.
static BOOL KeyEventAPIPresent(void) {
    static BOOL ok;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class c = NSClassFromString(@"UIPhysicalKeyboardEvent");
        ok = c && [c instancesRespondToSelector:@selector(_keyCode)] && [c instancesRespondToSelector:@selector(_modifierFlags)]
            && [c instancesRespondToSelector:@selector(_isKeyDown)] && [c instancesRespondToSelector:@selector(_isARepeat)];
    });
    return ok;
}

// Full Keyboard Access (Settings > Accessibility > Keyboards) moves around with Tab: while it is on, Tab is left to it (1.3.3, audit L-10). Asked
// through the accessibility library's own switch; where that is not there, nothing changes.
static BOOL FullKeyboardAccessOn(void) {
    static Boolean (*fn)(void);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *h = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY); if (h) fn = (Boolean (*)(void))dlsym(h, "_AXSFullKeyboardAccessEnabled"); });
    return fn && fn();
}

static UIWindow *TabActiveKeyWindow(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return nil;
    SEL kbTarget = NSSelectorFromString(@"_isTargetOfKeyboardEventDeferringEnvironment");
    UIWindowScene *only = nil; NSUInteger active = 0;
    for (UIScene *sc in app.connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || sc.activationState != UISceneActivationStateForegroundActive) continue;
        UIWindowScene *ws = (UIWindowScene *)sc;
        active++; only = ws;
        BOOL target = NO;
        @try { target = [ws respondsToSelector:kbTarget] && ((BOOL (*)(id, SEL))objc_msgSend)(ws, kbTarget); } @catch (id e) { target = NO; }
        if (target) for (UIWindow *w in ws.windows) if (!w.hidden && w.isKeyWindow) return w;
    }
    if (active == 1) for (UIWindow *w in only.windows) if (!w.hidden && w.isKeyWindow) return w;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in app.windows) if (!w.hidden && w.isKeyWindow) return w;
    return app.keyWindow;
#pragma clang diagnostic pop
}

static BOOL TabResponderEditableText(UIResponder *r) {
    if (!r || ![r conformsToProtocol:@protocol(UITextInput)]) return NO;
    if ([r isKindOfClass:[UIView class]]) {
        UIView *v = (UIView *)r;
        if (v.hidden || v.alpha < 0.01 || !v.userInteractionEnabled) return NO;
    }
    if ([r isKindOfClass:[UITextView class]]) return ((UITextView *)r).isEditable;
    if ([r isKindOfClass:[UITextField class]]) return ((UITextField *)r).isEnabled;
    NSString *cls = NSStringFromClass([r class]) ?: @"";
    if ([cls hasPrefix:@"WK"]) {
        // WebKit's content view conforms to UITextInput even while reading a static page; ask its own keyboard-focus getter (never the pasteboard).
        SEL req = NSSelectorFromString(@"_requiresKeyboardWhenFirstResponder");
        if ([r respondsToSelector:req]) return ((BOOL (*)(id, SEL))objc_msgSend)(r, req);
        SEL ed = @selector(isEditable);
        return [r respondsToSelector:ed] && ((BOOL (*)(id, SEL))objc_msgSend)(r, ed);
    }
    SEL ed = @selector(isEditable);
    if ([r respondsToSelector:ed]) return ((BOOL (*)(id, SEL))objc_msgSend)(r, ed);
    return YES;
}

static BOOL TabFocusedTargetKeepsTab(void) {
    @try {
        UIWindow *win = TabActiveKeyWindow();
        if (!win) return NO;
        SEL frSel = NSSelectorFromString(@"firstResponder");
        UIResponder *fr = [win respondsToSelector:frSel] ? ((id (*)(id, SEL))objc_msgSend)(win, frSel) : nil;
        if (![fr isKindOfClass:[UIResponder class]]) fr = nil;
        BOOL editable = fr ? TabResponderEditableText(fr) : NO;
        BOOL termOrCode = NO, bareTabCmd = NO;
        BOOL inSB = InSpringBoard();
        UIResponder *start = fr ?: (UIResponder *)win.rootViewController ?: (UIResponder *)win;
        int depth = 0;
        for (UIResponder *x = start; x && depth < 64; x = x.nextResponder, depth++) {
            NSString *cls = NSStringFromClass([x class]);
            if (!termOrCode && cls.length && MSBDTabMuteResponderClassTakesTab(cls.UTF8String)) termOrCode = YES;
            if (!inSB && !bareTabCmd) {
                NSArray<UIKeyCommand *> *kcs = nil;
                @try { kcs = x.keyCommands; } @catch (id e) { kcs = nil; }
                for (UIKeyCommand *c in kcs) {
                    if (![c isKindOfClass:[UIKeyCommand class]]) continue;
                    if ([c.input isEqualToString:@"	"] && (c.modifierFlags & kBlockingModifiers) == 0) { bareTabCmd = YES; break; }
                }
            }
            if (termOrCode && (inSB || bareTabCmd)) break;
        }
        return MSBDTabMuteKept(AppIsExcluded(), editable, termOrCode, inSB, bareTabCmd);
    } @catch (id e) {
        return NO;
    }
}

static MSBDTabMuteState gTMState;
__attribute__((noinline)) static BOOL TabShouldSwallowKeyEvent(UIEvent *event) {
    if (!KeyEventAPIPresent() || ![event isKindOfClass:%c(UIPhysicalKeyboardEvent)]) return NO;
    UIPhysicalKeyboardEvent *key = (UIPhysicalKeyboardEvent *)event;
    if ([key _keyCode] != kHIDTab || ([key _modifierFlags] & kBlockingModifiers) != 0) return NO;
    BOOL isDown = [key _isKeyDown];
    BOOL canTake = NO, keeps = NO;
    if (isDown && !TabMuteSwitchedOff() && !AppIsExcluded() && !FullKeyboardAccessOn() && !TabIsYours()) {
        canTake = YES;
        keeps = TabFocusedTargetKeepsTab();
    }
    bool postToggle = false;
    bool swallow = MSBDTabMuteOnTabEvent(&gTMState, (uintptr_t)(__bridge void *)event, event.timestamp,
                                         isDown, [key _isARepeat], canTake, keeps, &postToggle);
    if (postToggle) notify_post(kToggleNotification);
    return swallow ? YES : NO;
}

// Hardware keys arrive in -[UIApplication handleKeyUIEvent:] before UIKit's focus system turns bare Tab into a focus-movement UIPressesEvent
// without calling -[UIApplication sendEvent:] (empty Home Screen in SpringBoard on older iPadOS). Both paths share TabShouldSwallowKeyEvent
// with event-pointer deduplication so mute never double-toggles when UIKit calls both.
static void (*oTMHandleKeyUIEvent)(UIApplication *, SEL, UIEvent *);
static void hTMHandleKeyUIEvent(UIApplication *self, SEL _cmd, UIEvent *event) {
    if (TabShouldSwallowKeyEvent(event)) return;
    oTMHandleKeyUIEvent(self, _cmd, event);
}
static void InstallHandleKeyUIEvent(void) {
    Class cls = objc_getClass("UIApplication");
    SEL sel = NSSelectorFromString(@"handleKeyUIEvent:");
    Method m = cls ? class_getInstanceMethod(cls, sel) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (enc && enc[0] == 'v') MSHookMessageEx(cls, sel, (IMP)hTMHandleKeyUIEvent, (IMP *)&oTMHandleKeyUIEvent);
}

%group TMKeys
%hook UIApplication
- (void)sendEvent:(UIEvent *)event {
    if (TabShouldSwallowKeyEvent(event)) return;
    %orig;
}
%end
%end
// The key hooks (sendEvent: and handleKeyUIEvent:) go in when the switch is first seen on in this process (1.8.9.3): off, the
// default, no hook at all -- they ran for every event of every app, touches too. Off again: they stay and let every key through
// (TabMuteSwitchedOff), as before. (Main queue: the switch's handler, or SpringBoard's PublishSwitch.)
static BOOL gTMKeysIn = NO;
static void TMFollowSwitch(void) {
    BOOL on = !TabMuteSwitchedOff();
    if (on && !gTMKeysIn) { gTMKeysIn = YES; %init(TMKeys); InstallHandleKeyUIEvent(); }
}

// ---- SpringBoard: do the muting ---------------------------------------------------------------------------
#define kReadyDelay 20.0   // seconds after launch during which ringer changes are treated as the startup restore

static id gVolumeControl = nil;      // SBVolumeControl, captured when SpringBoard creates it
static id gRingerControl = nil;      // SBRingerControl, likewise
static BOOL gMuted = NO;             // our shared "muted" state
static BOOL gIgnoreRingerChange = NO;
static BOOL gHUDShowsMuted = NO;
static NSInteger gHUDGeneration = 0;
static CFTimeInterval gReadyAt = 0;
static int gLastRinger = -1;

#if DEBUG   // (the /tmp/tabmute-debug log exists only in debug builds; in a release build the calls and their arguments compile away)
static void DebugWrite(NSString *line) {
    if (access("/tmp/tabmute-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/tabmute.log", "a");
    if (f) { fprintf(f, "%.3f %s\n", CACurrentMediaTime(), line.UTF8String); fclose(f); }
}
#define Debug(...) DebugWrite(__VA_ARGS__)
#else
#define Debug(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif

static id AVController(void) {
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", RTLD_LAZY);
    Class av = NSClassFromString(@"AVSystemController");
    return av ? ((id (*)(id, SEL))objc_msgSend)((id)av, NSSelectorFromString(@"sharedAVSystemController")) : nil;
}

// Makes the sound mute equal to `want`. Only toggles when it differs, so calling it twice is harmless.
// (While nothing is playing the system has no sound to mute and ignores this; the ringer and HUD still follow.)
static void SetSoundMuted(BOOL want) {
    id av = AVController();
    SEL getter = NSSelectorFromString(@"getActiveCategoryMuted:"), toggle = NSSelectorFromString(@"toggleActiveCategoryMuted");
    if (!av || ![av respondsToSelector:getter] || ![av respondsToSelector:toggle]) return;
    BOOL now = NO;
    ((BOOL (*)(id, SEL, BOOL *))objc_msgSend)(av, getter, &now);
    if (now != want) ((void (*)(id, SEL))objc_msgSend)(av, toggle);
}

// The ringer control: the one SpringBoard made (captured at its creation, below), else asked of SpringBoard (-[SpringBoard ringerControl]).
static id RingerControl(void) {
    if (!gRingerControl) {
        id app = [UIApplication sharedApplication];
        SEL rc = NSSelectorFromString(@"ringerControl");
        if ([app respondsToSelector:rc]) gRingerControl = ((id (*)(id, SEL))objc_msgSend)(app, rc);
    }
    return gRingerControl;
}
static void SetRingerMuted(BOOL want) {
    id rc = RingerControl();
    SEL setMuted = NSSelectorFromString(@"setRingerMuted:"), setMuted4 = NSSelectorFromString(@"setRingerMuted:withFeedback:reason:clientType:");
    if (!rc) return;
    gIgnoreRingerChange = YES;   // this is our own change, not one to mirror back
    if ([rc respondsToSelector:setMuted]) ((void (*)(id, SEL, BOOL))objc_msgSend)(rc, setMuted, want);
    // (iPadOS 17/18: only the four-argument setter is left -- v36@0:8B16B20@24I32 on 17.5.1 and 18.5. No feedback: our own HUD shows the change.)
    else if ([rc respondsToSelector:setMuted4]) ((void (*)(id, SEL, BOOL, BOOL, id, unsigned int))objc_msgSend)(rc, setMuted4, want, NO, @"TabMute", 0);
    gIgnoreRingerChange = NO;
    gLastRinger = want ? 1 : 0;
}

// The stock volume HUD, with the muted look while gHUDShowsMuted is set.
static void ShowVolumeHUD(BOOL muted) {
    SEL present = NSSelectorFromString(@"_presentVolumeHUDWithVolume:");
    SEL effective = NSSelectorFromString(@"_effectiveVolume");
    if (![gVolumeControl respondsToSelector:present] || (!muted && ![gVolumeControl respondsToSelector:effective])) return;   // (no HUD rather than a wrong one)
    gHUDShowsMuted = muted;
    NSInteger generation = ++gHUDGeneration;
    float volume = muted ? 0.0f : ((float (*)(id, SEL))objc_msgSend)(gVolumeControl, effective);
    ((void (*)(id, SEL, float))objc_msgSend)(gVolumeControl, present, volume);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (generation == gHUDGeneration) gHUDShowsMuted = NO;   // the HUD is gone by now; back to real levels
    });
}

// Audio audit F14: whether things are muted right now, read at the key press instead of trusting gMuted, which starts NO after a respring (the
// ringer may still be muted, and the first Tab only "muted" again) and stays YES after a volume-up cleared the sound mute. The ringer mute is the
// state Control Center and the mute icon show; while something plays and its sound is not muted (volume-up), it counts as not muted, so the press
// mutes what is heard. Falls back to gMuted when the system can't be asked.
static BOOL CurrentlyMuted(void) {
    BOOL muted = gMuted;
    SEL isMuted = NSSelectorFromString(@"isRingerMuted"), isMutedAX = NSSelectorFromString(@"_accessibilityIsRingerMuted");
    // (where SpringBoard keeps it first -- SBAVSystemControllerCache, 17.5.1, signature checked -- then the ringer control's getter (15/16), then its
    //  accessibility one, which is not on every device: ios17 logic test F3)
    static id cache = nil; static BOOL cacheLooked = NO;
    if (!cacheLooked) {
        cacheLooked = YES;
        Class c = objc_getClass("SBAVSystemControllerCache");
        Method m = c ? class_getInstanceMethod(c, isMuted) : NULL;
        if (m && !strcmp(method_getTypeEncoding(m) ?: "", "B16@0:8") && [c respondsToSelector:@selector(sharedInstance)]) cache = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
    }
    id rc = RingerControl();
    if (cache) muted = ((BOOL (*)(id, SEL))objc_msgSend)(cache, isMuted);
    else if (rc && [rc respondsToSelector:isMuted]) muted = ((BOOL (*)(id, SEL))objc_msgSend)(rc, isMuted);
    else if (rc && [rc respondsToSelector:isMutedAX]) muted = ((BOOL (*)(id, SEL))objc_msgSend)(rc, isMutedAX);
    if (!muted) return NO;
    id av = AVController();
    SEL getter = NSSelectorFromString(@"getActiveCategoryMuted:"), attr = NSSelectorFromString(@"attributeForKey:");
    if (!av || ![av respondsToSelector:getter] || ![av respondsToSelector:attr]) return YES;
    id playing = ((id (*)(id, SEL, id))objc_msgSend)(av, attr, @"AVSystemController_AudioIsPlayingSomewhereAttribute");
    if (![playing respondsToSelector:@selector(boolValue)] || ![playing boolValue]) return YES;
    BOOL soundMuted = YES;
    ((BOOL (*)(id, SEL, BOOL *))objc_msgSend)(av, getter, &soundMuted);
    return soundMuted;
}

static void ToggleMute(void) {
    gMuted = !CurrentlyMuted();
    Debug([NSString stringWithFormat:@"[tab] muted -> %d", gMuted]);
    SetSoundMuted(gMuted);
    SetRingerMuted(gMuted);
    ShowVolumeHUD(gMuted);
}

// Someone else (Control Center, SingleMute, the mute switch) changed the ringer mute: the sound follows.
static void RingerChangedElsewhere(BOOL muted) {
    int now = muted ? 1 : 0;
    BOOL changed = (now != gLastRinger);
    gLastRinger = now;
    if (gIgnoreRingerChange || !changed || CACurrentMediaTime() < gReadyAt || TabMuteSwitchedOff()) return;   // (switched off: the ringer is left to itself)
    Debug([NSString stringWithFormat:@"[ringer] changed elsewhere -> %d, sound follows", now]);
    gMuted = muted;
    SetSoundMuted(muted);
}

%group SpringBoardHooks

%hook SBVolumeControl
- (id)initWithHUDController:(id)hud ringerControl:(id)ringer telephonyManager:(id)telephony conferenceManager:(id)conference {
    id me = %orig;
    gVolumeControl = me;
    if (!gRingerControl && ringer) gRingerControl = ringer;   // (iPadOS 17+: SBRingerControl's own initializer below is gone; this one hands it over)
    return me;
}
- (float)elasticValueViewControllerCurrentValue:(id)controller {
    return gHUDShowsMuted ? 0.0f : %orig;
}
%end

%hook SBRingerControl
- (id)initWithHUDController:(id)hud soundController:(id)sound {
    id me = %orig;
    gRingerControl = me;
    return me;
}
- (void)setRingerMuted:(BOOL)muted {
    %orig;
    RingerChangedElsewhere(muted);
}
%end

%end
// iPadOS 17/18: the ringer is set through the four-argument setter only (17.5.1 and 18.5: v36@0:8B16B20@24I32). Installed only where the old one-argument
// setter is gone, so a change is never mirrored twice.
%group Ringer17
%hook SBRingerControl
- (void)setRingerMuted:(BOOL)muted withFeedback:(BOOL)feedback reason:(id)reason clientType:(unsigned int)clientType {
    %orig;
    if (!gRingerControl) gRingerControl = self;
    RingerChangedElsewhere(muted);
}
%end
%end

static void PublishSwitch(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(kEnabledState, &token) != NOTIFY_STATUS_OK) token = NOTIFY_TOKEN_INVALID;
    CFPreferencesAppSynchronize(kPrefsDomain);
    BOOL enabled = NO;   // off until switched on (Settings > Keyboard)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("enabled"), kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) enabled = CFBooleanGetValue(v);
        CFRelease(v);
    }
    if (token != NOTIFY_TOKEN_INVALID) notify_set_state(token, enabled ? 1 : 0);
    gTMSwitch.value = enabled ? 1 : 0;   // (SpringBoard's own copy at once; the apps' at the post)
    if (!enabled && gMuted) { gMuted = NO; SetSoundMuted(NO); }   // (switched off while muted: the sound comes back. Control Center's bell changes the ringer alone, and with the switch off nothing let the sound follow it: silent until a volume key, 694)
    notify_post(kEnabledState);
    TMFollowSwitch();
}

%ctor {
    MSBDNotifyWordWatch(&gTMSwitch, kEnabledState, NULL, dispatch_get_main_queue(), ^(uint64_t v) { (void)v; TMFollowSwitch(); });   // (the switch, kept: TabMuteSwitchedOff)
    TMFollowSwitch();   // the UIApplication hook, in every process where the switch is on (else at its first "on")
    if (!InSpringBoard()) return;
    %init(SpringBoardHooks);
    Class ringer = objc_getClass("SBRingerControl");
    if (ringer && ![ringer instancesRespondToSelector:NSSelectorFromString(@"setRingerMuted:")] && [ringer instancesRespondToSelector:NSSelectorFromString(@"setRingerMuted:withFeedback:reason:clientType:")]) %init(Ringer17);
    gReadyAt = CACurrentMediaTime() + kReadyDelay;
    static int toggleToken = NOTIFY_TOKEN_INVALID, prefsToken = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(kToggleNotification, &toggleToken, dispatch_get_main_queue(), ^(int t) { ToggleMute(); });
    notify_register_dispatch(kPrefsChanged, &prefsToken, dispatch_get_main_queue(), ^(int t) { PublishSwitch(); });
    PublishSwitch();
}
