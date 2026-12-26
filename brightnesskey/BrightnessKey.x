// BrightnessKeyTweak
//
// Keyboard shortcuts for the two brightness levels, both needing Shift held:
//   Shift + Option (Alt)  ->  keyboard backlight brighter      (was: screen brighter)
//   Shift + Control       ->  keyboard backlight dimmer        (was: screen dimmer)
//   Shift + = (+)         ->  screen brighter
//   Shift + - (_)         ->  screen dimmer
//
// Loaded into every UIKit process (filter com.apple.UIKit), because plain keys such as = and - only reach the app
// that has keyboard focus:
//  - Every process: Shift + the =/+ key or the -/_ key is swallowed (down and up, so no "+" or "_" is typed) and
//    posts a Darwin notification; SpringBoard changes the screen brightness. Held keys auto-repeat, so holding
//    ramps the brightness. Combinations that also hold Control, Option, Command or Globe are left alone (Globe since 1.8.7: Globe-Shift-= is
//    free for a shortcut of yours, common/KeyboardChords.h), and so is Shift + = or - when one of your own shortcuts (KeyPilot's) is on it.
//    Known limit: this runs in the focused app, and our loader keeps every app-side part out of the recovery apps
//    (Sileo, Zebra, Filza, TrollStore and the like), so Shift + =/- does not change the brightness while one of those
//    is in front. (The backlight combo below is handled in SpringBoard, so it works whatever is in front.)
//  - SpringBoard only: the Shift + Option / Shift + Control modifier combos, which SpringBoard sees itself, change
//    the keyboard backlight through CoreBrightness' KeyboardBrightnessClient (the same client Control Center's
//    "Keyboard Brightness" slider uses).
//
// Settings > Keyboard (shown while a hardware keyboard is attached) has one switch per function (both off for a new install). SpringBoard reads
// the switches and publishes them as Darwin notification STATE (1 = on; unset = off) and, since 1.8.9.3, posts their names; every process keeps
// its copy, read again at that post (common/NotifyCache.h: a key press never waits on notifyd -- SpringBoard asked it on every key
// before), so a switch takes effect at once, in every app, with no respring. A switched-off
// combination is not touched at all: the key reaches the app as usual (so + and _ type normally again).
//
// Debug: `touch /tmp/brightnesskey-debug` makes SpringBoard write /tmp/brightnesskey.log (keys seen, backlight state
// after each change, and any call Control Center makes to the keyboard brightness client).

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <dlfcn.h>
#include <notify.h>
#include <sys/stat.h>
#include "../common/ModifierTap.h"   // (1.8.3: while Window Tiling Keys are offered, Shift + Option / Control act at their key's release, never inside a shortcut)
#include "../common/KeyboardChords.h"   // (1.8.7: the same while one of your own shortcuts starts with them; Shift + =/- left to yours)
#include "../common/NotifyCache.h"      // (1.8.9.3: the switches kept in the process, gBKScreen / gBKBacklight)
#include <unistd.h>

@interface UIPhysicalKeyboardEvent : UIEvent
- (long long)_modifierFlags;
- (unsigned short)_keyCode;
- (BOOL)_isKeyDown;
@end

@interface UIDevice (Category)
@property float _backlightLevel;
@end

@interface SBDisplayBrightnessController : NSObject
- (void)setBrightnessLevel:(float)arg1 animated:(BOOL)animated;
@end

#define SHIFT_FLAG   0x20000
#define CONTROL_FLAG 0x40000
#define OPTION_FLAG  0x80000
#define COMMAND_FLAG 0x100000
#define GLOBE_FLAG   0x800000
#define CONTROL_KEYCODE 224   // left Control
#define OPTION_KEYCODE  226   // left Option
#define KEY_MINUS  45         // HID 0x2D  - and _
#define KEY_EQUALS 46         // HID 0x2E  = and +
#define BRIGHTNESS_STEP 0.0625f
#define BACKLIGHT_STEP  0.0625f

#define kScreenUp   "com.besiktasliseba.brightnesskeytweak.screen.up"
#define kScreenOnState     "com.besiktasliseba.brightnesskeytweak.screen.enabled"       // notification state: 1 = switched on in Settings (unset = off)
#define kBacklightOnState  "com.besiktasliseba.brightnesskeytweak.backlight.enabled"
#define kPrefsChanged      "com.besiktasliseba.brightnesskeytweak/prefsChanged"          // posted by the Settings switches
#define kPrefsDomain       CFSTR("com.besiktasliseba.brightnesskeytweak")
#define kScreenDown "com.besiktasliseba.brightnesskeytweak.screen.down"

static BOOL InSpringBoard(void) {
    static BOOL v;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ v = strcmp(getprogname(), "SpringBoard") == 0; });
    return v;
}

// Is this function switched off in Settings? Checked on every key press, in whichever process sees the key: the copy kept here (off unless
// SpringBoard has published "on": a new install starts off). The screen keys' switch in every process, the backlight keys' in SpringBoard only
// (their keys are SpringBoard's); watched from the constructor.
static MSBDNotifyWord gBKScreen, gBKBacklight;
static BOOL ScreenKeysOff(void)   { return MSBDNotifyWordLive(&gBKScreen) != 1; }
static BOOL BacklightKeysOff(void) { return MSBDNotifyWordLive(&gBKBacklight) != 1; }
// SpringBoard's state for the key tweaks (common/KeyboardChords.h kMSBDKCYoursState), read where it is asked: at a Shift + =/- press.
static uint64_t YoursState(void) {
    static int t = 0;
    if (!t && notify_register_check(kMSBDKCYoursState, &t) != NOTIFY_STATUS_OK) { t = 0; return 0; }
    uint64_t st = 0;
    return notify_get_state(t, &st) == NOTIFY_STATUS_OK ? st : 0;
}

#if DEBUG   // (the /tmp/brightnesskey-debug log exists only in debug builds; in a release build the calls and their arguments compile away)
static void DebugWrite(NSString *line) {
    if (access("/tmp/brightnesskey-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/brightnesskey.log", "a");
    if (f) { fprintf(f, "%.3f %s\n", CACurrentMediaTime(), line.UTF8String); fclose(f); }
}
#define Debug(...) DebugWrite(__VA_ARGS__)
#else
#define Debug(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif

// ---- screen brightness (SpringBoard) --------------------------------------------------------------------
static SBDisplayBrightnessController *gBrightnessController = nil;

static void AdjustScreenBrightness(float delta) {
    // Hardening: the private class and both calls are checked before use (an iPadOS build without them: the keys do nothing instead of crashing).
    Class bc = NSClassFromString(@"SBDisplayBrightnessController");
    if (!bc || ![bc instancesRespondToSelector:@selector(setBrightnessLevel:animated:)] || ![[UIDevice currentDevice] respondsToSelector:@selector(_backlightLevel)]) return;
    if (!gBrightnessController) gBrightnessController = [bc new];
    float current = [[%c(UIDevice) currentDevice] _backlightLevel];
    float target = current + delta;
    if (target < 0.0f) target = 0.0f;
    if (target > 1.0f) target = 1.0f;
    [gBrightnessController setBrightnessLevel:target animated:NO];
    Debug([NSString stringWithFormat:@"[screen] %.4f -> %.4f", current, target]);
}

// ---- keyboard backlight (SpringBoard) -------------------------------------------------------------------
static id gKBClient = nil;
static unsigned long long gKBID = 0;
static float gKBLevel = -1.0f;      // the level we last asked for; -1 = not known yet
static BOOL gKBAutoOff = NO;

static NSString *KBState(void) {
    for (NSString *n in @[@"brightnessForKeyboard:", @"isAutoBrightnessEnabledForKeyboard:", @"isBacklightDimmedOnKeyboard:", @"isBacklightSuppressedOnKeyboard:"])
        if (![gKBClient respondsToSelector:NSSelectorFromString(n)]) return @"(state not readable)";
    float b = ((float (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"brightnessForKeyboard:"), gKBID);
    BOOL a = ((BOOL (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"isAutoBrightnessEnabledForKeyboard:"), gKBID);
    BOOL d = ((BOOL (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"isBacklightDimmedOnKeyboard:"), gKBID);
    BOOL s = ((BOOL (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"isBacklightSuppressedOnKeyboard:"), gKBID);
    return [NSString stringWithFormat:@"brightness=%.4f auto=%d dimmed=%d suppressed=%d", b, a, d, s];
}

@interface NSObject (BKKeyboardClient)
- (id)copyKeyboardBacklightIDs;   // (declared so ARC knows the copy rule: the array is handed over owned, not leaked)
@end
static BOOL EnsureKeyboardClient(void) {
    if (!gKBClient) {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY);
        Class c = NSClassFromString(@"KeyboardBrightnessClient");
        // Hardening: every private call the backlight keys make is checked once; if one is missing, the client is never created.
        if (!c) return NO;
        for (NSString *n in @[@"copyKeyboardBacklightIDs", @"brightnessForKeyboard:", @"enableAutoBrightness:forKeyboard:", @"setBrightness:forKeyboard:"])
            if (![c instancesRespondToSelector:NSSelectorFromString(n)]) return NO;
        gKBClient = [[c alloc] init];
        if (!gKBClient) return NO;
    }
    if (gKBID == 0) {   // (asked again while no keyboard with a backlight was found: one attached after the first ask is used, 1.3.7)
        id ids = [gKBClient copyKeyboardBacklightIDs];
        if ([ids isKindOfClass:[NSArray class]] && [ids count]) gKBID = [[ids firstObject] unsignedLongLongValue];
        Debug([NSString stringWithFormat:@"[kb] client ready, keyboard id %llu", gKBID]);
    }
    return gKBID != 0;
}
// Automatic keyboard brightness, given back (1.3.7, audit L-12): the backlight keys switch it off at their first use (manual levels need that),
// which used to last for good -- switching the keys off in Settings left the Magic Keyboard on manual. Now the switch-off is noted (only when it
// was on), and when the keys are off -- switched off, or at SpringBoard's start -- it is switched back on and the note cleared. A removal too: the root
// helper tells the SpringBoard that still runs us (sshtoggled --uninstall, 708).
#define kAutoTakenOffKey CFSTR("autoBrightnessTakenOff")
static BOOL AutoTakenOff(void) {
    CFPreferencesAppSynchronize(kPrefsDomain);
    CFPropertyListRef v = CFPreferencesCopyValue(kAutoTakenOffKey, kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static void SetAutoTakenOff(BOOL taken) {
    CFPreferencesSetValue(kAutoTakenOffKey, taken ? kCFBooleanTrue : NULL, kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static void GiveBackAutoBrightness(void) {
    if (!AutoTakenOff()) return;
    if (!EnsureKeyboardClient()) { Debug(@"[kb] automatic brightness to give back, but no keyboard with a backlight now: later"); return; }
    BOOL ok = ((BOOL (*)(id, SEL, BOOL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"enableAutoBrightness:forKeyboard:"), YES, gKBID);
    gKBAutoOff = NO; gKBLevel = -1.0f;
    if (ok) SetAutoTakenOff(NO);
    Debug([NSString stringWithFormat:@"[kb] backlight keys off: automatic keyboard brightness given back (ok=%d) | %@", ok, KBState()]);
}

// The strategy while I find out what works: /tmp/brightnesskey-mode says "manual" (turn auto-brightness off the first
// time, then set levels) or "auto" (leave auto-brightness on and just set levels). Default: manual.
static BOOL WantManualMode(void) {
#if !DEBUG
    return YES;   // (release: the default, manual; the /tmp switch is a debug-only experiment)
#endif
    NSString *m = [NSString stringWithContentsOfFile:@"/tmp/brightnesskey-mode" encoding:NSUTF8StringEncoding error:nil];
    return ![m hasPrefix:@"auto"];
}

static void AdjustKeyboardBacklight(float delta) {
    if (!EnsureKeyboardClient()) { Debug(@"[kb] no keyboard backlight available"); return; }
    if (gKBLevel < 0.0f) {
        gKBLevel = ((float (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"brightnessForKeyboard:"), gKBID);
        Debug([NSString stringWithFormat:@"[kb] starting level read as %.4f", gKBLevel]);
    }
    if (WantManualMode() && !gKBAutoOff) {
        SEL isAuto = NSSelectorFromString(@"isAutoBrightnessEnabledForKeyboard:");
        BOOL wasAuto = [gKBClient respondsToSelector:isAuto] ? ((BOOL (*)(id, SEL, unsigned long long))objc_msgSend)(gKBClient, isAuto, gKBID) : YES;
        ((void (*)(id, SEL, BOOL, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"enableAutoBrightness:forKeyboard:"), NO, gKBID);
        gKBAutoOff = YES;
        if (wasAuto) SetAutoTakenOff(YES);   // (given back when the keys are switched off: GiveBackAutoBrightness)
    }
    float target = gKBLevel + delta;
    if (target < 0.0f) target = 0.0f;
    if (target > 1.0f) target = 1.0f;
    gKBLevel = target;
    BOOL ok = ((BOOL (*)(id, SEL, float, unsigned long long))objc_msgSend)(gKBClient, NSSelectorFromString(@"setBrightness:forKeyboard:"), target, gKBID);
    Debug([NSString stringWithFormat:@"[kb] asked for %.4f (ok=%d) | right away: %@", target, ok, KBState()]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        Debug([NSString stringWithFormat:@"[kb]   0.5 s later for %.4f: %@", target, KBState()]);
    });
}

// ---- keys ------------------------------------------------------------------------------------------------
static unsigned short gLastCode = 0;
static unsigned long long gLastFlags = 0;
// Window Tiling Keys (Settings > Keyboard, 1.8.3): Globe-Control-Shift-arrows hold Shift and Control (and Option) too, so with them on the backlight
// chords wait for their key's release and are dropped when any other key went down meanwhile (common/ModifierTap.h). SpringBoard only.
static BOOL gDeferChords = NO;
static BOOL gKeysOffered = NO, gYoursWait = NO;   // (the window keys offered; a shortcut of yours starting with Shift + Option / Control)
static MSBDModTap gChordTap;
// (only while SpringBoard offers the window keys -- their switch on and a window engine of ours running, MacStatusBarCore's state --; else the old
//  path, as in 1.8.2.2)
static void ReadWindowKeysOffered(int token) {
    uint64_t st = 0;
    BOOL on = token && notify_get_state(token, &st) == NOTIFY_STATUS_OK && MSBDWindowKeysOfferedIn(st, getpid());
    gKeysOffered = on;
    gDeferChords = gKeysOffered || gYoursWait;
    if (!gDeferChords) gChordTap.armed = false;
}
// One of your own shortcuts starts with Shift + Option or Shift + Control (SpringBoard's state, common/KeyboardChords.h): the chords wait the same.
static void ReadYoursWait(int token) {
    uint64_t st = 0;
    gYoursWait = token && notify_get_state(token, &st) == NOTIFY_STATUS_OK && (st & kMSBDKCYoursBacklightWaits);
    gDeferChords = gKeysOffered || gYoursWait;
    if (!gDeferChords) gChordTap.armed = false;
}

// Hardening: the private key-event getters are checked once per process before they are ever called.
static BOOL KeyEventAPIPresent(void) {
    static BOOL ok;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class c = NSClassFromString(@"UIPhysicalKeyboardEvent");
        ok = c && [c instancesRespondToSelector:@selector(_keyCode)] && [c instancesRespondToSelector:@selector(_modifierFlags)] && [c instancesRespondToSelector:@selector(_isKeyDown)];
    });
    return ok;
}

%group BKKeys
%hook UIApplication
- (void)sendEvent:(UIEvent *)event {
    if ([event isKindOfClass:%c(UIPhysicalKeyboardEvent)] && KeyEventAPIPresent()) {
        UIPhysicalKeyboardEvent *key = (UIPhysicalKeyboardEvent *)event;
        unsigned long long flags = (unsigned long long)[key _modifierFlags];
        unsigned short code = [key _keyCode];

        // Shift + = / Shift + -: screen brightness, in every process (swallowed so nothing is typed), unless it is one of your own shortcuts
        // (its way up goes where its way down went: with fast typing, a = followed by a capital, Shift was held at the way up only, and the app never saw
        //  the key let go, 696)
        if (code == KEY_EQUALS || code == KEY_MINUS) {
            static unsigned taken;   // (which of the two was taken at its way down)
            unsigned bit = code == KEY_EQUALS ? 1 : 2;
            BOOL down = [key _isKeyDown], ours = down ? (flags & SHIFT_FLAG) && !(flags & (CONTROL_FLAG | OPTION_FLAG | COMMAND_FLAG | GLOBE_FLAG)) && !ScreenKeysOff()
                                                        && !MSBDKCScreenKeyYours(YoursState(), code) : (taken & bit) != 0;
            taken = down && ours ? taken | bit : taken & ~bit;
            if (ours) {
                if (down) notify_post(code == KEY_EQUALS ? kScreenUp : kScreenDown);
                return;
            }
        }

        // Shift + Option / Shift + Control: keyboard backlight, seen by SpringBoard
        if (InSpringBoard() && !BacklightKeysOff()) {
            BOOL isDuplicate = (code == gLastCode && flags == gLastFlags);
            gLastCode = code;
            gLastFlags = flags;
            // (Window Tiling Keys offered: the chord at its key's release, as a tap -- the key down waits, swallowed as before; another key ends it, and
            //  with both chord keys held -- this event's flags -- neither is a tap, however often the event is handed over: ModifierTap.h)
            if (gDeferChords) {
                BOOL chord = (flags & SHIFT_FLAG) && !(flags & (COMMAND_FLAG | GLOBE_FLAG)) && (code == OPTION_KEYCODE || code == CONTROL_KEYCODE);
                if ([key _isKeyDown]) {
                    if (MSBDModTapDown(&gChordTap, code, chord, MSBDModTapOtherHeld(code, flags), YES) == kMSBDModTapWait) { Debug(@"[key] Shift+Option/Control down: waits for its release (Window Tiling Keys offered)"); return; }
                } else if (MSBDModTapUp(&gChordTap, code) == kMSBDModTapActOnRelease) {
                    Debug([NSString stringWithFormat:@"[key] Shift+%@ released (a tap) -> keyboard backlight %@", code == OPTION_KEYCODE ? @"Option" : @"Control", code == OPTION_KEYCODE ? @"up" : @"down"]);
                    AdjustKeyboardBacklight(code == OPTION_KEYCODE ? BACKLIGHT_STEP : -BACKLIGHT_STEP);
                }
                %orig;
                return;
            }
            // (on the key going down only: Option's or Control's release -- Shift still held, flags without that key, so not a duplicate --
            //  stepped the backlight a second time, two steps per press; 17.5.1, 24 Oct)
            // (nor with Command or Globe held: the start of another shortcut, 657)
            if (!isDuplicate && (flags & SHIFT_FLAG) && !(flags & (COMMAND_FLAG | GLOBE_FLAG)) && [key _isKeyDown]) {
                if (code == OPTION_KEYCODE) {
                    Debug(@"[key] Shift+Option -> keyboard backlight up");
                    AdjustKeyboardBacklight(BACKLIGHT_STEP);
                    return;
                }
                if (code == CONTROL_KEYCODE) {
                    Debug(@"[key] Shift+Control -> keyboard backlight down");
                    AdjustKeyboardBacklight(-BACKLIGHT_STEP);
                    return;
                }
            }
        }
    }
    %orig;
}
%end
%end
// The key hook goes in when a switch this process acts on is first seen on (1.8.9.3): the screen keys' in any process, the backlight
// keys' in SpringBoard (their keys are SpringBoard's). Both off, the default: no hook at all -- it ran for every event of every app, touches too.
// Off again: it stays and lets the keys through (ScreenKeysOff / BacklightKeysOff), as before. (Main queue: a switch's handler, or SpringBoard's
// PublishSwitches.)
static BOOL gBKKeysIn = NO;
static void BKFollowSwitches(void) {
    BOOL want = !ScreenKeysOff() || (InSpringBoard() && !BacklightKeysOff());
    if (want && !gBKKeysIn) { gBKKeysIn = YES; %init(BKKeys); }
}

// What Control Center's own Keyboard Brightness slider does (debug only): log every call to the client.
// (Compiled and installed only in DEBUG builds: a named group whose %init is also under DEBUG, see the release hardening plan.)
#if DEBUG
%group KBClientLogging
%hook KeyboardBrightnessClient
- (BOOL)setBrightness:(float)b forKeyboard:(unsigned long long)k {
    BOOL r = %orig;
    Debug([NSString stringWithFormat:@"[client] setBrightness:%.4f forKeyboard -> %d", b, r]);
    return r;
}
- (BOOL)setBrightness:(float)b fadeSpeed:(int)speed commit:(BOOL)commit forKeyboard:(unsigned long long)k {
    BOOL r = %orig;
    Debug([NSString stringWithFormat:@"[client] setBrightness:%.4f fadeSpeed:%d commit:%d -> %d", b, speed, commit, r]);
    return r;
}
- (BOOL)enableAutoBrightness:(BOOL)on forKeyboard:(unsigned long long)k {
    BOOL r = %orig;
    Debug([NSString stringWithFormat:@"[client] enableAutoBrightness:%d -> %d", on, r]);
    return r;
}
- (BOOL)suspendIdleDimming:(BOOL)on forKeyboard:(unsigned long long)k {
    BOOL r = %orig;
    Debug([NSString stringWithFormat:@"[client] suspendIdleDimming:%d -> %d", on, r]);
    return r;
}
%end
%end
#endif

static void PublishSwitches(void) {
    static int screenToken = 0, backlightToken = 0;
    if (!screenToken) notify_register_check(kScreenOnState, &screenToken);
    if (!backlightToken) notify_register_check(kBacklightOnState, &backlightToken);
    CFPreferencesAppSynchronize(kPrefsDomain);
    BOOL screenOn = NO, backlightOn = NO;   // off until switched on (Settings > Keyboard)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("screenKeysEnabled"), kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) screenOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR("backlightKeysEnabled"), kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) backlightOn = CFBooleanGetValue(v); CFRelease(v); }
    notify_set_state(screenToken, screenOn ? 1 : 0);
    notify_set_state(backlightToken, backlightOn ? 1 : 0);
    gBKScreen.value = screenOn ? 1 : 0; gBKBacklight.value = backlightOn ? 1 : 0;   // (SpringBoard's own copies at once: read right after this)
    notify_post(kScreenOnState); notify_post(kBacklightOnState);   // (the apps' copies)
    BKFollowSwitches();
    Debug([NSString stringWithFormat:@"[prefs] screen keys %@, backlight keys %@", screenOn ? @"on" : @"off", backlightOn ? @"on" : @"off"]);
}

%ctor {
    MSBDNotifyWordWatch(&gBKScreen, kScreenOnState, NULL, dispatch_get_main_queue(), ^(uint64_t v) { (void)v; BKFollowSwitches(); });   // (the switches, kept: ScreenKeysOff, BacklightKeysOff)
    if (InSpringBoard()) MSBDNotifyWordWatch(&gBKBacklight, kBacklightOnState, NULL, dispatch_get_main_queue(), ^(uint64_t v) { (void)v; BKFollowSwitches(); });
    BKFollowSwitches();   // (the key hook where a switch is on already; else at its first "on")
    if (!InSpringBoard()) return;
    static int upToken = 0, downToken = 0, prefsToken = 0;
    static int removingToken = 0;
    notify_register_dispatch("com.besiktasliseba.brightnesskeytweak/removing", &removingToken, dispatch_get_main_queue(), ^(int t) { GiveBackAutoBrightness(); });
    notify_register_dispatch(kPrefsChanged, &prefsToken, dispatch_get_main_queue(), ^(int t) { PublishSwitches(); if (BacklightKeysOff()) GiveBackAutoBrightness(); });
    PublishSwitches();
    static int keysToken = 0, usedToken = 0, yoursToken = 0;   // (Window Tiling Keys: offered or not, and each key that ran -- no tap for the chord it began with)
    if (notify_register_dispatch(kMSBDWindowKeysOfferedNote, &keysToken, dispatch_get_main_queue(), ^(int t) { ReadWindowKeysOffered(t); }) == NOTIFY_STATUS_OK) ReadWindowKeysOffered(keysToken);
    notify_register_dispatch(kMSBDModTapUsedNote, &usedToken, dispatch_get_main_queue(), ^(int t) { MSBDModTapUsed(&gChordTap); });
    if (notify_register_dispatch(kMSBDKCYoursState, &yoursToken, dispatch_get_main_queue(), ^(int t) { ReadYoursWait(t); }) == NOTIFY_STATUS_OK) ReadYoursWait(yoursToken);
    // (automatic keyboard brightness still to give back from before -- the keys switched off while SpringBoard was not running, or no keyboard was
    //  there --: a little after the start, not from the constructor)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (BacklightKeysOff()) GiveBackAutoBrightness(); });
    notify_register_dispatch(kScreenUp, &upToken, dispatch_get_main_queue(), ^(int t) { AdjustScreenBrightness(BRIGHTNESS_STEP); });
    notify_register_dispatch(kScreenDown, &downToken, dispatch_get_main_queue(), ^(int t) { AdjustScreenBrightness(-BRIGHTNESS_STEP); });
    dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY);
#if DEBUG
    if (NSClassFromString(@"KeyboardBrightnessClient")) { %init(KBClientLogging); }
#endif
}
