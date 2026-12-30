// MSBDInputRouter.x -- the Input Router, Pointer, Shortcuts & Window API module of MacStatusBarCore (Wave 2 M10):
// MacPointerIcons, keyboard shortcuts & touch injection, PointerRegion.h, PointerPull, the MacPointer bridge,
// native window scroll routing & trackpad scroll turn, DMNativeHooks & DMNativeSysGestures, ResizeFact.h,
// PointerShakeSB.h, WindowAPI.h (KeyPilot V1), WindowKeys.h, CustomShortcuts.h, and Command-Q.
// Mechanical move from StatusBar.x and those headers; 0 ungrouped hooks, no %ctor.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M10)
#define MSBD_INPUT_MODULE_TU 1
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "MSBDCoreInternal.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDMacSwitcher.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDebugTriggers.h"
#include "WindowAPIRule.h"
#include "WindowKeysRule.h"
#include "TitleBarRule.h"
#include "WindowMinSize.h"
#include "SMWindowKey.h"
#include "../common/KeysLetGo.h"
#include "../common/CrossPartAPI.h"
#include "../common/CrashGuard.h"
#include "../common/AerialTap.h"   // (Aerial's switch off for the length of a tap)
#include "../common/MacPointerActive.h"
#include "../common/MacPointerStatus.h"
#include "../common/PointerHost.h"   // (whose word it is that the pointer is hidden)
#include "../common/MacResizeCursor.h"
#include "../common/BarAutoHide.h"
#include "../common/PointerAnim.h"
#include "../common/PointerFade.h"
#include "../common/PointerRegion.h"
#include "../common/PointerShake.h"
#include "../common/ScrollTurn.h"
#include "../common/SceneDesktopRule.h"
#include "../common/ModifierTap.h"
#include "../common/CustomShortcutsRule.h"
#include "../common/KeyboardChords.h"
#include "../common/ChoicePage.h"
#include "../common/InputDevices.h"
#include "../common/ChoicyLets.h"   // (another tweak: does Choicy let it in here)
#include "../common/GuidedAccess.h"
#include "../common/ReduceMotion.h"
#include "../common/DockSide.h"
#include "../common/HomeFolderRule.h"
#include "../common/IdlePulse.h"   // (the pointer bridge backs off between changes: the shared idle rule)
#pragma clang diagnostic pop
#import "MSBDInputRouterCore.h"
#import "MSBDInputRouter.h"
#import "MSBDTilePlace.h"

// ---- the forward declarations StatusBar.x gave this code before it was moved ----
static void DMRZFollow(BOOL styleMac);   // (ResizeFact.h, 1.8.9 F51: macOS's resize pointers on or off with the Mac pointer)
static void DMRZGripDrag(CGPoint p, UIScreen *s, UIGestureRecognizerState st);   // (ResizeFact.h, 1.8.9 F51b: a grip's drag point, from our engines' drags)
static void DMPtrShakeFollow(BOOL prefOn);   // (PointerShakeSB.h, 1.8.9.2: Shake Pointer to Locate)
#if DEBUG
static void DMRZInfo(void);   // (ResizeFact.h, 1.8.9 F51b: the rzinfo trigger)
static BOOL DMPtrShakeTrigger(NSString *cmd);   // (PointerShakeSB.h, 1.8.9.2: ptrshake_info / ptrshake_sim)
#endif
static void DMTitleRecordEngineTo(UIView *v, CGRect to);
static void DMTitleRecordSMTo(NSString *key, id stage, CGRect to);
static void DMTitleRecordSMPlan(NSDictionary *plan, id stage);
static void DMTitleRecordMovedView(UIView *v);
static void DMTitleRecordMovedSM(NSString *key);
static void DMTitleRecordSnapSettledView(UIView *v, CGRect finalFrame);
static void DMTitleRecordSnapSettledSM(NSString *smKey, CGRect finalWindowFrame);
static void DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame);
static void DMTitleRecordFollowDesktopSM(NSString *smKey, CGRect wasFrame, CGRect newFrame);
static void DMTitleRecordFollowDesktopSMLayouts(NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSValue *> *wasFrames, id stage);
static BOOL DMTitleRecordSMAny(void);   // (WindowKeys.h: a Stage Manager window has a title bar's frame from before)
static void DMWindowKeysApply(void);
static void DMWindowKeysPublish(void);   // (WindowKeys.h: the keys offered or not, for the volume and backlight chords)
static void DMKeyPilotOpenWatch(void);   // (WindowAPI.h: Settings' KeyPilot OPEN, when Settings cannot open the app)
static void DMCustomShortcutsStart(void);   // (CustomShortcuts.h: Custom Shortcuts, 1.8.5 item 2)
static void DMKCYoursNone(void);           // (CustomShortcuts.h: not started, nothing of the key tweaks' is yours -- 1.8.7)
static void DMCSFrontChanged(void);   // (CustomShortcuts.h: an app came to the front: the apps' states checked, a recording Settings left ended)
static void DMCSKeyboardTick(void);   // (CustomShortcuts.h: a hardware keyboard came or went: the apps' wanted state follows)
static void DMWinPrevNoteActive(NSString *bundleID, NSString *smKey);   // (WindowAPI.h: Return to Previous Size's record of the window's frame before a tile)
static BOOL DMDownloadsPanelTakesEsc(NSSet<UIPress *> *presses);   // (with the native windows' key handling, below)
static BOOL DMSpringBoardTakesCmdQPresses(NSSet<UIPress *> *presses);
static void DMQuitInstallCmdQShortcut(void);
static BOOL DMCSRecording(void);
static void DMNativeLayout(DMNativeWindow *w, NSString *name);   // (WindowAPI.h: one of the Window menu's layouts for one of our windows)
static void DMQuitPublishCmdQYours(void);
static BOOL gQuitListens;   // (this SpringBoard quits on the apps' Command-Q: DMQuitInstallCmdQShortcut ran. It does not with the "switcher" piece left out after a crash, and then the key is the apps' own)
static void DMScrollTurnWindowClass(Class sub);   // (our two window classes answer it for that turn: near DMScrollRoutingInit)
static IMP gDMScrollTurnOwnOverridden = NULL, gDMScrollTurnOwnWindowOrient = NULL;   // (the windows' own answers, their base class's: DMScrollTurnWindowClass)
static CGVector (*o_DMScrollDeltaToFixed)(id, SEL, CGVector) = NULL;   // (UIKit's turn of a scroll's delta, hooked once its shape is checked: DMScrollTurnInit)
static long DMScrollTurnOverridden(id self, SEL _cmd);
#if DEBUG
static BOOL gDMScrollTurnTestOff = NO;   // (scrollsynth_: UIKit's own turn for one pass, to compare)
#endif

%group MacPointerIcons
%hook SBIconView
- (id)pointerInteraction:(id)interaction styleForRegion:(id)region {
    if (!DMButtonPointerEffects()) return nil;
    return %orig;
}
%end
%end

// ---- keyboard shortcuts sent to whatever app is in front ----
// The status bar lives in SpringBoard, so Cut/Copy/Paste cannot be called in the app directly. Instead
// this posts the same hardware-keyboard events an external keyboard would, and the app handles them
// exactly like a real Cmd+C.
#ifndef HIDCLIENTREF_DEFINED
#define HIDCLIENTREF_DEFINED 1
typedef void *HIDClientRef;
#endif
// The sender the posted key events carry: the attached keyboard's own (its HID service's registry ID, as the touch screen's is used for injected
// touches -- DMTouchscreenSenderID), so the system takes them as that keyboard's keys. A fixed id (0x8000000817319372, an external keyboard's on the
// first test iPad) was used before: iPadOS 18.5 drops events from a sender that is no service of its own (A12Z, 24 Oct: nothing arrived, not even
// in SpringBoard with the Home Screen in front). Looked up again whenever the keyboard may have changed (a few seconds apart at most); no keyboard
// service found: the old id.
static uint64_t DMKeyboardSenderID(void) {
    static uint64_t sender = 0; static CFTimeInterval askedAt = -100.0;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - askedAt < 5.0 && sender) return sender;
    askedAt = now;
    uint64_t found = 0;
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    HIDClientRef (*create)(CFAllocatorRef) = iokit ? dlsym(iokit, "IOHIDEventSystemClientCreate") : NULL;
    CFArrayRef (*copyServices)(HIDClientRef) = iokit ? dlsym(iokit, "IOHIDEventSystemClientCopyServices") : NULL;
    CFTypeRef (*copyProp)(void *, CFStringRef) = iokit ? dlsym(iokit, "IOHIDServiceClientCopyProperty") : NULL;
    CFTypeRef (*regID)(void *) = iokit ? dlsym(iokit, "IOHIDServiceClientGetRegistryID") : NULL;
    HIDClientRef c = create && copyServices && copyProp && regID ? create(kCFAllocatorDefault) : NULL;
    CFArrayRef list = c ? copyServices(c) : NULL;
    for (CFIndex i = 0; list && i < CFArrayGetCount(list) && !found; i++) {
        void *svc = (void *)CFArrayGetValueAtIndex(list, i);
        NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
        NSNumber *builtIn = CFBridgingRelease(copyProp(svc, CFSTR("Built-In")));
        if (![page isKindOfClass:[NSNumber class]] || ![usage isKindOfClass:[NSNumber class]] || page.intValue != 1 || usage.intValue != 6) continue;   // (Generic Desktop / Keyboard)
        if ([builtIn isKindOfClass:[NSNumber class]] && builtIn.boolValue) continue;   // (an external keyboard only)
        CFTypeRef r = regID(svc);
        uint64_t v = (r && CFGetTypeID(r) == CFNumberGetTypeID()) ? [(__bridge NSNumber *)r unsignedLongLongValue] : 0;
        if (v && v < 0x1000000000ULL) found = v;   // (real registry IDs are small, 0x1_0000_xxxx: DMTouchscreenSenderID)
    }
    if (list) CFRelease(list);
    if (c) CFRelease(c);
    uint64_t now64 = found ?: 0x8000000817319372ULL;
    if (now64 != sender) DMLog([NSString stringWithFormat:@"[keys] key events are sent as %@ (sender 0x%llx)", found ? @"the attached keyboard" : @"the old fixed keyboard id", now64]);
    sender = now64;
    return sender;
}
static void DMPostKey(uint32_t usage, BOOL down) {
    static HIDClientRef client = NULL;
    static void *(*createKey)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, int, uint32_t) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*dispatch)(HIDClientRef, void *) = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createKey = dlsym(iokit, "IOHIDEventCreateKeyboardEvent");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID");
        dispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) client = create(kCFAllocatorDefault);
        DMLog([NSString stringWithFormat:@"[keys] client=%d createKey=%d setSender=%d dispatch=%d", client != NULL, createKey != NULL, setSender != NULL, dispatch != NULL]);
    });
    if (!client || !createKey || !dispatch) return;
    if (!DMHardwareKeyboardAttached()) return;   // fake keyboard events make apps hide their on-screen keyboard
    void *event = createKey(kCFAllocatorDefault, mach_absolute_time(), 0x07, usage, down, 0);   // usage page 7: keyboard
    if (!event) return;
    if (setSender) setSender(event, DMKeyboardSenderID());   // the attached keyboard's id (DMKeyboardSenderID)
    dispatch(client, event);
    CFRelease(event);
}

// ---- real touch injection: a genuine digitizer event, not a simulated gesture-recognizer call ----
// The FIRST attempt (this project's earlier `DMPostTouch`, and the `tap_x_y_2`/`tap_x_y_m` triggers other
// agents tried tonight on the other devices) built the same kind of IOHIDEvent as the working keyboard
// injection above and dispatched it the same way -- IOHIDEventSystemClientCreate
// + IOHIDEventSystemClientDispatchEvent -- and it worked on the second iPad (iPadOS 16.7.7) but never on the
// M1 (iPadOS 15.6.1). Root cause, found by reading Apple's OWN on-device UI test harness (WebKit's
// HIDEventGenerator.mm, the code WebKitTestRunner uses to drive real iOS hardware in Apple's CI): that whole
// system-wide dispatch path is a red herring for touches. WebKit builds the identical kind of IOHIDEvent
// (hand event + appended finger child event) but NEVER calls IOHIDEventSystemClientDispatchEvent with it --
// it stamps the event with `BKSHIDEventSetDigitizerInfo(event, contextID, ...)` (contextID = the target
// window's private `_contextId`, i.e. which window/scene the touch belongs to) and hands it straight to
// that PROCESS'S OWN `UIApplication` via the private `-_enqueueHIDEvent:` -- the exact same call backboardd
// itself makes once it has already decided which app a real touch belongs to. Keyboard events have no
// coordinate and get broadcast/routed by focus, which is why the generic system dispatch already worked for
// them; touches are inherently positional and (at least on 15.6.1) the generic system-wide path silently
// drops them without this context stamp. Since MacStatusBar's trigger code runs INSIDE SpringBoard, calling
// `-_enqueueHIDEvent:` on SpringBoard's own `[UIApplication sharedApplication]` delivers a touch exactly the
// way a real finger would to anything SpringBoard itself renders (Home Screen icons, Dock, Haptic Touch
// menus, Aerial/MilkyWay window resize handles -- all SpringBoard-hosted) with full hit-testing and gesture
// recognizer competition. It does NOT reach a separate app process (e.g. SofaScore) -- that needs the same
// `-_enqueueHIDEvent:` call made from INSIDE that app's own process (MacAppBridge, which already injects
// into every app, is the natural place to add it; not done here since this project is SpringBoard-only).
//
// Field values below are copied field-for-field from `-[HIDEventGenerator _createIOHIDEventType:]`, the
// exact method WebKit's touchDown:/moveToPoints:/liftUp: (i.e. tap AND drag) funnel through.
#ifndef MSBD_DMTOUCHPHASE_DEFINED
#define MSBD_DMTOUCHPHASE_DEFINED 1
typedef enum { DMTouchDown, DMTouchMove, DMTouchUp, DMTouchWarm } DMTouchPhase;
#endif


// ---- system-wide touch injection (debug; tapsys_ / dragsys_): the touch goes to backboardd, which routes it like a real finger ----
// DMSendDigitizerPhase above enqueues the event into SpringBoard's own UIApplication, so it can only ever reach SpringBoard's windows -- never an app
// shown in an Aerial window (another process). Here the same digitizer event (hand + finger) is dispatched system-wide with the position NORMALISED
// (0..1) in the display's native portrait space, with no SpringBoard context stamp, so backboardd hit-tests it and delivers it to whichever
// process owns that point.
static uint64_t gSysTouchSenderOverride = 0;   // debug (tapsysid_): try another sender ID
// The sender ID must be the built-in touch screen's own HID service (its registry ID): iOS 15 (M1) drops a digitizer event from any other sender -- with
// the fixed 0x10000027F nothing reached any app, with the M1's touch screen ID (0x1000007b3, found by the hidservices trigger) taps landed exactly. iOS 16
// (iPad 2) accepted 0x10000027F. So it is looked up once: the event system's service on usage page 13 (digitizer), usage 4 (touch screen), built in; the
// old constant stays as the fallback.
static uint64_t DMTouchscreenSenderID(void *client) {
    static uint64_t sender = 0;
    if (sender) return sender;
    sender = 0x000000010000027FULL;
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    CFArrayRef (*copyServices)(void *) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
    CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
    CFTypeRef (*regID)(void *) = dlsym(iokit, "IOHIDServiceClientGetRegistryID");
    CFArrayRef list = (client && copyServices && copyProp && regID) ? copyServices(client) : NULL;
    for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
        void *svc = (void *)CFArrayGetValueAtIndex(list, i);
        NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
        NSNumber *builtIn = CFBridgingRelease(copyProp(svc, CFSTR("Built-In")));
        if (page.intValue != 13 || usage.intValue != 4 || (builtIn && !builtIn.boolValue)) continue;
        CFTypeRef r = regID(svc);
        uint64_t v = (r && CFGetTypeID(r) == CFNumberGetTypeID()) ? [(__bridge NSNumber *)r unsignedLongLongValue] : 0;
        DMLog([NSString stringWithFormat:@"[touchsys] touch screen candidate: built-in %@, registry ID 0x%llx", builtIn, v]);
        // (iPad 2, after a long idle: this once gave a different nonsense value on every start, 0x109296e300000 / 0x13b0577300000, and every
        // injected touch went nowhere; real registry IDs are small, 0x1_0000_xxxx)
        if (v && v < 0x1000000000ULL) { sender = v; break; }
    }
    if (list) CFRelease(list);
    DMLog([NSString stringWithFormat:@"[touchsys] touch screen sender ID 0x%llx", sender]);
    return sender;
}
static BOOL gDMSysTouchNativeZero = NO;
static uint32_t gDMSysTouchIdentity = 2;   // (tapjump_<x>_<y>_newid: the (0, 0) report comes with another finger identity, like the 20:21 miss)
static uint32_t gDMSysTouchIndex = 2;      // (the finger's path index: 2, or the touch fix's replay's own, kDMTFReplayIndex)
static uint32_t gDMSysTouchExtraMask = 0;   // (dragedge_: extra digitizer event-mask bits, e.g. 0x400 / 0x800 "from the edge", so SpringBoard's edge gestures take it)
static void DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase);
static void DMSysTouch(CGPoint screenPoint, DMTouchPhase phase) { DMSysTouchN(&screenPoint, 1, phase); }
// count fingers at once (one hand event with a finger child each, identities 2, 3, ...): the four-finger system gestures (dragmulti_)
static void DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase) {
    static void *(*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void *(*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t) = NULL;
    static void (*append)(void *, void *, uint32_t) = NULL;
    static void (*setInt)(void *, uint32_t, int) = NULL;
    static void (*setFloat)(void *, uint32_t, double) = NULL;
    static void (*setSender)(void *, uint64_t) = NULL;
    static void (*sysDispatch)(HIDClientRef2, void *) = NULL;
    static HIDClientRef2 sysClient = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(iokit, "IOHIDEventCreateDigitizerEvent");
        createFinger = dlsym(iokit, "IOHIDEventCreateDigitizerFingerEvent");
        append = dlsym(iokit, "IOHIDEventAppendEvent");
        setInt = dlsym(iokit, "IOHIDEventSetIntegerValue");
        setFloat = dlsym(iokit, "IOHIDEventSetFloatValue");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID");
        sysDispatch = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        HIDClientRef2 (*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
        if (create) sysClient = create(kCFAllocatorDefault);
    });
    if (!createHand || !createFinger || !append || !sysClient || !sysDispatch) { DMLog(@"[touchsys] IOKit functions missing"); return; }
    if (phase == DMTouchWarm) { DMTouchscreenSenderID(sysClient); return; }   // only the one-time set-up (see DMSysTouchReady)
    if (count < 1 || count > 5 || !points) return;
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGSize native = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
    double fx[5], fy[5], cx = 0, cy = 0;
    for (int i = 0; i < count; i++) {
        CGPoint n = DMScreenToNative(points[i], DMRealInterfaceOrientation(), native);
        fx[i] = n.x / native.width; fy[i] = n.y / native.height;
        if (gDMSysTouchNativeZero) fx[i] = fy[i] = 0.0;   // (tapjump_: the touch screen's bogus mid-touch report at its own (0, 0))
        cx += fx[i] / count; cy += fy[i] / count;
    }
    uint32_t mask; BOOL down;
    switch (phase) {
        case DMTouchDown: mask = 0x2 | 0x20; down = YES; break;
        case DMTouchMove: mask = 0x4 | 0x40; down = YES; break;
        default:          mask = 0x2 | 0x20; down = NO;  break;
    }
    mask |= gDMSysTouchExtraMask;
    uint64_t now = mach_absolute_time();
    void *hand = createHand(kCFAllocatorDefault, now, 3, 0, 0, mask, 0, count == 1 ? fx[0] : cx, count == 1 ? fy[0] : cy, 0, 0, 0, NO, down, 0);
    if (!hand) return;
    if (setInt) setInt(hand, 0xb0019, 1);   // display integrated
    for (int i = 0; i < count; i++) {
        void *finger = createFinger(kCFAllocatorDefault, now, gDMSysTouchIndex + (uint32_t)i, gDMSysTouchIdentity + (uint32_t)i, mask, fx[i], fy[i], 0, down ? 0.5 : 0, 0, down, down, 0);
        if (!finger) continue;
        if (setFloat) { setFloat(finger, 0xb0014, 0.04); setFloat(finger, 0xb0015, 0.04); }
        append(hand, finger, 0);
        CFRelease(finger);
    }
    if (setSender) setSender(hand, gSysTouchSenderOverride ? gSysTouchSenderOverride : DMTouchscreenSenderID(sysClient));
    sysDispatch(sysClient, hand);
    CFRelease(hand);
}
// The first touches after SpringBoard starts can also lose their finger-up (seen twice on the iPad 2: a tap became a long press and put the Home
// Screen into jiggle mode; a tap on a title bar stayed down and the NEXT tap dragged that window across the screen). For the first few touches the
// finger-up is sent a second time 120 ms later: a lone extra finger-up with no finger down does nothing.
static void DMSysTouchSecondUp(CGPoint p) {
    static int count = 0;
    if (count++ >= 4) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSysTouch(p, DMTouchUp); });
}

#define HID_KEY_A 0x04
#define HID_KEY_C 0x06
#define HID_KEY_F 0x09
#define HID_KEY_V 0x19
#define HID_KEY_X 0x1B
#define HID_KEY_Z 0x1D
#define HID_LEFT_SHIFT 0xE1
#define HID_LEFT_COMMAND 0xE3

static void DMSendShortcut(uint32_t usage, BOOL shift) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        if (shift) DMPostKey(HID_LEFT_SHIFT, YES);
        DMPostKey(HID_LEFT_COMMAND, YES);
        usleep(15000);
        DMPostKey(usage, YES);
        usleep(15000);
        DMPostKey(usage, NO);
        usleep(15000);
        DMPostKey(HID_LEFT_COMMAND, NO);
        if (shift) DMPostKey(HID_LEFT_SHIFT, NO);
        DMLog([NSString stringWithFormat:@"[keys] sent %@Cmd+usage 0x%02x", shift ? @"Shift+" : @"", usage]);
    });
}


// What kind of thing is on the clipboard, WITHOUT reading it. Reading the contents (pb.strings, pb.string, ...) makes
// iOS announce "pasted from ..." every time, and this runs whenever the Edit menu is opened or hovered. numberOfItems
// and the hasStrings/hasImages/hasURLs checks do not trigger that notice.
static NSString *DMClipboardSummary(void) {
    UIPasteboard *pb = [UIPasteboard generalPasteboard];
    if (pb.numberOfItems == 0) return @"Clipboard is empty";
    if (pb.hasStrings) return @"Clipboard: text";
    if (pb.hasImages) return @"Clipboard: image";
    if (pb.hasURLs) return @"Clipboard: link";
    return @"Clipboard: other data";
}

// ==== SECTION: PointerRegion.h ====
// statusbar/PointerRegion.h -- the pointer's place while another display shares it (1.8.7, the iPad 2's AirPlay B pass: rows 14 and 6.6; the rules in
// common/PointerRegion.h, Mac test tools/test-pointerregion.sh). Included by StatusBar.x before the Mac Switcher.
//  - the iPad's own region in backboardd's pointer space, learned from a hover on the iPad's own screen (DMPtrIPadNative): what the auto-hiding menu bar
//    (DMAutoHidePollPointer), the menu bar over a full-screen app (BarReveal.h) and the Dock part (exported, MSBDPointerOnIPad) read the pointer by;
//  - when the pointer was last on another display (DMPtrOtherDisplayAt): a push at the iPad's bottom edge right after it is not the Mac Switcher's.
// Both from one hover recognizer on SpringBoard's system gestures window of each display (_UISystemGestureWindow: every pointer move on that display
// reaches it, over app windows too -- read on the A12Z's TV, 11 Nov), there only while another display has one: with the iPad alone nothing is added and
// the iPad's region is the space's origin, as before. A piece of the status bar for the crash guard (tools/crashmap-rules.txt, pointerRegion): turned
// off after a crash in it, and then nothing here runs (the iPad's region read as before 1.8.7).
#include "../common/PointerRegion.h"
#define MSBD_PTR_REGION_PIECE "pointerRegion"   // (no Settings row: the crash guard turns it off as a piece, its target in tools/crashmap-rules.txt, until Turn Back On)
static MSBDPtrRegion gDMPtrRegion = { 1, 0, 0.0, 0.0, 0, 0.0, 0.0 };   // (no other display: the iPad's region at the origin)
static CFTimeInterval gDMPtrOtherAt = 0;   // the pointer last on another display (a hover there, or its leaving it)
static CGPoint gDMPtrIPadLast = {NAN, NAN};   // the iPad's own hover: its last native point (the screen's fixed portrait space) ...
static CFTimeInterval gDMPtrIPadLastAt = 0;   // ... and when
static CFTimeInterval gDMPtrAnyAt = 0;   // the last hover on any display (a reading counts only with none since: the pointer did not move)
static BOOL DMPtrSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped(MSBD_PTR_REGION_PIECE); return s != 0; }
static CGSize DMPtrIPadNativeSize(void) { return [UIScreen mainScreen].fixedCoordinateSpace.bounds.size; }
// backboardd's position as the iPad's own native point: 1 on the iPad (n), 0 elsewhere, -1 not known yet (another display attached, not learned).
static int DMPtrIPadNative(CGPoint g, CGPoint *n) {
    double x = NAN, y = NAN; CGSize s = DMPtrIPadNativeSize();
    int r = MSBDPtrOnIPad(&gDMPtrRegion, g.x, g.y, s.width, s.height, &x, &y);
    if (n) *n = CGPointMake(x, y);
    return r;
}
static CFTimeInterval DMPtrOtherDisplayAt(void) { return gDMPtrOtherAt; }
// For the Dock part (dock/Dock.x, looked up once): the same answer in plain C.
__attribute__((visibility("default"))) int MSBDPointerOnIPad(double gx, double gy, double *nx, double *ny) {
    CGPoint n; int r = DMPtrIPadNative(CGPointMake(gx, gy), &n);
    if (nx) *nx = n.x;
    if (ny) *ny = n.y;
    return r;
}
// A reading of the region: backboardd's position, off the main thread, against the iPad's hover point it was asked for; counted only if no newer hover
// came meanwhile (the pointer did not move). A first reading waits for a second of the same rest (0.3 s later). Unknown: at most 5 a second; known: one
// every 2 s, which also follows an arrangement changed in Settings.
static void DMPtrLearnRead(void) {
    static dispatch_queue_t q; static BOOL busy; static CFTimeInterval lastAt = -10;
    if (busy || DMPtrSkipped() || !gDMPtrRegion.other || isnan(gDMPtrIPadLast.x)) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - lastAt < (gDMPtrRegion.known && !gDMPtrRegion.cand ? 2.0 : 0.2)) return;
    lastAt = now; busy = YES;
    CGPoint n0 = gDMPtrIPadLast; CFTimeInterval t0 = gDMPtrAnyAt;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macstatusbar.pointerregion", DISPATCH_QUEUE_SERIAL);
    dispatch_async(q, ^{
        Class c = objc_getClass("BKSMousePointerService");
        id svc = c && [(id)c respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)c, @selector(sharedInstance)) : nil;
        SEL gp = sel_registerName("globalPointerPosition");
        Method m = svc ? class_getInstanceMethod(object_getClass(svc), gp) : NULL;
        BOOL known = m && !strcmp(method_getTypeEncoding(m) ?: "", "{CGPoint=dd}16@0:8");
        CGPoint g = known ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, gp) : CGPointMake(NAN, NAN);
        dispatch_async(dispatch_get_main_queue(), ^{
            busy = NO;
            if (gDMPtrAnyAt != t0 || isnan(g.x) || !gDMPtrRegion.other) return;   // (it moved meanwhile, on any display, or the display went: the next hover asks again)
            if (MSBDPtrRegionLearn(&gDMPtrRegion, g.x, g.y, n0.x, n0.y))
                DMLog([NSString stringWithFormat:@"[ptrregion] the iPad's region in the pointer's space starts at {%.0f, %.0f} (backboardd %@, the iPad's own %@)", gDMPtrRegion.ox, gDMPtrRegion.oy, NSStringFromCGPoint(g), NSStringFromCGPoint(n0)]);
            if (gDMPtrRegion.cand) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gDMPtrAnyAt == t0) { lastAt = -10; DMPtrLearnRead(); }   // (the same rest: its second reading)
            });
        });
    });
}
static unsigned long gDMPtrSeen[2];   // (debug counts: hovers on the iPad, on another display)
// A hover of a view of ours or of SpringBoard's (g.view): on another display, when the pointer was there; on the iPad, its own native point -- the
// auto-hide zone while the region is not known and, from a system gestures window (learn), a reading of the region. Fed by those windows' hovers below
// and by the iPad's own menu bar copies and top-edge strip (StatusBar.x DMStatusBarHover, DMPtrStripHover), which see the pointer where the bar is shown
// or hidden: zone only, as the strip's window lies turned on the screen and its point across the edge came back wrong (d22: its x along the edge).
// A system gestures window is a UIWindow, whose -window is nil: its own screen (d21 / d22: every such hover was dropped for that).
static void DMPtrHoverSeen(UIHoverGestureRecognizer *g, BOOL learn) {
    UIView *v = g.view;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    UIScreen *s = w.screen;
    if (!s || DMPtrSkipped()) return;
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    CFTimeInterval now = CACurrentMediaTime();
    gDMPtrAnyAt = now;
    if (s != [UIScreen mainScreen]) {   // (another display's: the pointer there until now, its leaving included)
        gDMPtrSeen[1]++; gDMPtrOtherAt = now;
        if (learn) DMAutoHideTVSystemHover(g, inside);   // (its system gestures window sees every move there, over a full-screen app too: the TV's bar reads it)
        return;
    }
    if (!gDMPtrRegion.other) return;   // (the iPad alone: its region is the origin, nothing to learn or stand in for)
    gDMPtrSeen[0]++;
    if (inside) DMAutoHideTVPointerOnIPad();
    if (!inside) { gDMPtrIPadLastAt = now; DMAutoHideIPadHover(CGPointZero, NO); return; }
    CGPoint n = [v convertPoint:[g locationInView:v] toCoordinateSpace:s.fixedCoordinateSpace];
    DMAutoHideIPadHover(n, YES);
    if (!learn) return;
    gDMPtrIPadLast = n; gDMPtrIPadLastAt = now;
    // (read only once the pointer has rested 0.2 s: backboardd's position runs a frame or so ahead of the hover UIKit hands us, so a reading taken
    //  while it moves is off by the move -- d24 learned {-1433, 597} for a moment from two such readings at one speed)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gDMPtrAnyAt == now) DMPtrLearnRead(); });
}
// Our hover on a system gestures window never stands in the way of iPadOS's own gestures there: a recognizer that begins may keep another on its view
// from beginning, and with ours on the iPad's window iPadOS's pointer push at the bottom edge (its indirect pan) no longer began (A12Z, d21-d23). It can
// prevent none and be prevented by none: it only watches.
@interface DMPtrHoverRecognizer : UIHoverGestureRecognizer
@end
@implementation DMPtrHoverRecognizer
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other { return NO; }
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)other { return NO; }
@end
@interface DMPtrHover : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMPtrHover
- (void)hover:(UIHoverGestureRecognizer *)g { DMPtrHoverSeen(g, YES); }
@end
static const void *kDMPtrHoverKey = &kDMPtrHoverKey;
// The hovers on each display's system gestures window while another display has one; none (and the region at the origin) with the iPad alone. A
// display that came or went (screensChanged): the region is learned again.
static void DMPtrHoversUpdate(BOOL screensChanged) {
    if (DMPtrSkipped()) return;
    NSMutableArray<UIWindow *> *wins = [NSMutableArray array];
    BOOL other = NO;
    for (UIWindow *w in DMAllWindows()) {
        if (!w.screen || ![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
        [wins addObject:w];
        if (w.screen != [UIScreen mainScreen]) other = YES;
    }
    if (screensChanged || (other ? 1 : 0) != gDMPtrRegion.other) {
        BOOL was = gDMPtrRegion.other || gDMPtrRegion.ox != 0 || gDMPtrRegion.oy != 0;
        MSBDPtrRegionReset(&gDMPtrRegion, other);
        if (other || was) DMLog([NSString stringWithFormat:@"[ptrregion] %@: the iPad's region in the pointer's space %@", other ? @"another display shares the pointer" : @"the iPad alone", other ? @"to be learned from its own hover" : @"at the origin"]);
    }
    static DMPtrHover *sink;
    if (!sink) sink = [DMPtrHover new];
    for (UIWindow *w in wins) {
        UIHoverGestureRecognizer *h = objc_getAssociatedObject(w, kDMPtrHoverKey);
        if (other && !h) {
            h = [[DMPtrHoverRecognizer alloc] initWithTarget:sink action:@selector(hover:)];
            h.cancelsTouchesInView = NO; h.delaysTouchesBegan = NO; h.delaysTouchesEnded = NO;
            [w addGestureRecognizer:h];
            objc_setAssociatedObject(w, kDMPtrHoverKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (!other && h) {
            [w removeGestureRecognizer:h];
            objc_setAssociatedObject(w, kDMPtrHoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}
#if DEBUG
// ptrinfo (debug, read-only): the region, the last hovers, and the hovers' windows.
static void DMPtrInfo(void) {
    CFTimeInterval now = CACurrentMediaTime();
    NSMutableString *o = [NSMutableString stringWithFormat:@"[ptrregion] info: skipped %d other %d known %d origin {%.0f, %.0f} cand %d {%.0f, %.0f}; hovers seen iPad %lu other %lu; last on another display %.1f s ago, the iPad's last %@ %.1f s ago",
        DMPtrSkipped(), gDMPtrRegion.other, gDMPtrRegion.known, gDMPtrRegion.ox, gDMPtrRegion.oy, gDMPtrRegion.cand, gDMPtrRegion.cx, gDMPtrRegion.cy, gDMPtrSeen[0], gDMPtrSeen[1],
        gDMPtrOtherAt > 0 ? now - gDMPtrOtherAt : -1.0, NSStringFromCGPoint(gDMPtrIPadLast), gDMPtrIPadLastAt > 0 ? now - gDMPtrIPadLastAt : -1.0];
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) containsString:@"Gesture"]) continue;
        UIHoverGestureRecognizer *h = objc_getAssociatedObject(w, kDMPtrHoverKey);
        [o appendFormat:@"\n  %@ %p on %@ hidden %d level %.0f: our hover %@ (state %ld, enabled %d)", NSStringFromClass([w class]), w, w.screen == [UIScreen mainScreen] ? @"the iPad" : @"another display", w.hidden, w.windowLevel, h ? @"on" : @"none", (long)h.state, h.enabled];
    }
    DMLog(o);
}
#endif
// At the start and whenever a display comes or goes (its system gestures window comes a moment after the screen: asked again).
static void DMPtrStart(void) {
    static BOOL started = NO;
    if (started || DMPtrSkipped()) return;
    started = YES;
    DMPtrHoversUpdate(YES);
    for (NSString *name in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            DMPtrHoversUpdate(YES);
            for (NSNumber *d in @[@0.6, @2.5, @6.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPtrHoversUpdate(NO); });
        }];
}
// ==== END SECTION: PointerRegion.h ====

// ===== optional: no Cover Sheet pull-down from the pointer at the top edge ===
// The Cover Sheet's gesture delegate keeps separate recognizers for touch (presentGestureRecognizer) and for the
// pointer (indirectPresentGestureRecognizer). Refusing to let the pointer one begin stops pushing the pointer against
// the top edge from pulling the Cover Sheet down, while a finger swipe from the top and clicking the status bar
// icons still work. Only the "present" gesture is blocked, not the dismiss one.
@interface SBCoverSheetSystemGesturesDelegate : NSObject
- (UIGestureRecognizer *)indirectPresentGestureRecognizer;
@end

// Its own group, so the stock status bar keeps it too (StockBar.h: DMPointerPullInit, with its own reader of the one setting).
%group PointerPull
%hook SBCoverSheetSystemGesturesDelegate
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {
    UIGestureRecognizer *indirect = [self respondsToSelector:@selector(indirectPresentGestureRecognizer)] ? [self indirectPresentGestureRecognizer] : nil;   // (a private selector: guarded)
#if MSBD_EXT15
    if (DM_EXT15 && gr != nil && indirect && gr == indirect && MSBExt15PointerPushedTop(gr)) return NO;   // the iPadOS 15 TV desktop is up: the push at the top edge crosses to the TV, no Cover Sheet
#endif
    if (!gStockBar && gr != nil && indirect && gr == indirect && DMBarRevealPointerPull()) return NO;   // a full-screen app that hides the bar: the push shows it over the app (BarReveal.h)
    if (!gStockBar && gr != nil && indirect && gr == indirect && DMAutoHideHandlePointerPull()) return NO;   // auto-hiding status bar: the push shows our bar instead (like macOS)
    if (gBlockPointerPull && gr != nil && indirect && gr == indirect) return NO;
    BOOL r = %orig;
    if (DMTestFlag("/tmp/msb-cs-trace")) DMLog([NSString stringWithFormat:@"[cstrace] shouldBegin %@ -> %d", gr, r]);
    return r;
}
%end
%end
static void DMPointerPullInit(void) { static BOOL done; if (done) return; done = YES; %init(PointerPull); }
// ===== end pointer pull =====

// ===== MacPointer bridge (M1 pipeline C6, 2026-09-24) ===========================================================================================
// The Mac pointer is drawn by MacPointer inside pointeruid (macpointer/MacPointer.x), which is sandboxed: it cannot read our preferences, and it does
// not know the interface orientation or which app is in front. SpringBoard publishes all of that as Darwin notification states and posts
// "com.besiktasliseba.macpointer.changed" whenever something changes: config (bit 0 = Pointer Style Mac, bit 3 = Use Pointer Control Style, bit 4 = Mac Resize Pointers, bits 8-15 = old size setting, unused), orient (1-4), hide
// (1 = Virtual Mac is in front and "Hide in Virtual Mac" is on). It also publishes "com.besiktasliseba.macpointer.device" (1 = a trackpad or mouse is
// attached; MacSettings shows its Settings "Pointer" row only then) with "com.besiktasliseba.macpointer.device.changed".
static BOOL gDMPointerAttached = NO;   // a trackpad or mouse is attached (DMPointerDeviceCheck; read by the auto-hiding status bar)
static CFTimeInterval gDMPtrChangedAt = 0.0;   // (last config / orientation / hide / device change or event)
static BOOL gDMPointerStarted = NO, gDMPointerTicking = NO, gDMPointerWakeQueued = NO;
static void DMPointerBridgeSchedule(void);
static void DMPointerBridgePlan(void);
static void DMPointerBridgeWake(void);
static void DMPointerDeviceApply(uint64_t attached) {   // (main queue)
    static uint64_t last = UINT64_MAX; static int tDevice;
    gDMPointerAttached = attached == 1;
    if (attached != last) {
        last = attached;
        if (!tDevice) notify_register_check("com.besiktasliseba.macpointer.device", &tDevice);
        notify_set_state(tDevice, attached);
        notify_post("com.besiktasliseba.macpointer.device.changed");
        DMLog([NSString stringWithFormat:@"[pointer] trackpad or mouse attached: %llu", attached]);
        MSBDIdleTouch(&gDMPtrChangedAt, CACurrentMediaTime());
        DMAutoHideRefreshTimerIfStarted();   // (1.9.3: the auto-hide tick runs only with a pointer -- started or let go now, MSBDBarAHTickWanted)
    }
    DMPointerBridgeSchedule();   // (a change: full pace for the settle, then idle)
}
// Is a trackpad or mouse attached? The system's own answer first (SpringBoard's pointer manager: what decides that the pointer is shown -- covers
// trackpads, mice, the Magic Keyboard and keyboards with a built-in trackpad that are one HID service, like the iPad 2's Bluetooth keyboard). Only
// if it cannot be asked, the HID services are scanned (on a background queue: touchpad 13/12 and mouse 1/2 usages, not built in). (Performance
// audit P4: the scan used to run every time and its answer was then thrown away.)
static void DMPointerDeviceCheck(void) {
    id mgr = DMCall([UIApplication sharedApplication], @"mousePointerManager");
    SEL sel = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    if ([mgr respondsToSelector:sel]) { DMPointerDeviceApply(((BOOL (*)(id, SEL))objc_msgSend)(mgr, sel) ? 1 : 0); return; }
    static dispatch_queue_t q; static void *client;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macpointer.device", DISPATCH_QUEUE_SERIAL);
    dispatch_async(q, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        CFArrayRef (*copyServices)(void *) = dlsym(iokit, "IOHIDEventSystemClientCopyServices");
        CFTypeRef (*copyProp)(void *, CFStringRef) = dlsym(iokit, "IOHIDServiceClientCopyProperty");
        if (!client) {
            void *(*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
            void (*setMatchingMultiple)(void *, CFArrayRef) = dlsym(iokit, "IOHIDEventSystemClientSetMatchingMultiple");
            client = create ? create(kCFAllocatorDefault) : NULL;
            if (client && setMatchingMultiple) setMatchingMultiple(client, (__bridge CFArrayRef)@[@{@"PrimaryUsagePage": @13, @"PrimaryUsage": @12}, @{@"PrimaryUsagePage": @1, @"PrimaryUsage": @2}]);
        }
        if (!client || !copyServices || !copyProp) return;
        CFArrayRef list = copyServices(client);
        uint64_t attached = 0;
        for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
            void *svc = (void *)CFArrayGetValueAtIndex(list, i);
            NSNumber *page = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsagePage"))), *usage = CFBridgingRelease(copyProp(svc, CFSTR("PrimaryUsage")));
            NSNumber *builtIn = CFBridgingRelease(copyProp(svc, CFSTR("Built-In")));
            if (builtIn.boolValue) continue;
            if ((page.intValue == 13 && usage.intValue == 12) || (page.intValue == 1 && usage.intValue == 2)) { attached = 1; break; }
            // A keyboard with a built-in trackpad can be one HID service whose primary usage is the keyboard (iPad 2: "Bluetooth Keyboard"): its
            // pointer is only in its list of usages.
            NSArray *pairs = CFBridgingRelease(copyProp(svc, CFSTR("DeviceUsagePairs")));
            BOOL pointer = NO;
            if ([pairs isKindOfClass:[NSArray class]]) for (NSDictionary *d in pairs) {
                if (![d isKindOfClass:[NSDictionary class]]) continue;
                int pg = [d[@"DeviceUsagePage"] intValue], us = [d[@"DeviceUsage"] intValue];
                if ((pg == 1 && (us == 1 || us == 2)) || (pg == 13 && (us == 5 || us == 12))) { pointer = YES; break; }
            }
            static BOOL toldPairs = NO;
            if (!toldPairs && page.intValue == 1 && usage.intValue == 6) { toldPairs = YES; DMLog([NSString stringWithFormat:@"[pointer] keyboard service usages: %@", pairs]); }
            if (pointer) { attached = 1; break; }
        }
        if (list) CFRelease(list);
        dispatch_async(dispatch_get_main_queue(), ^{ DMPointerDeviceApply(attached); });
    });
}
// ---- Pointer Animations off with the Mac pointer (1.5.1, KT) ------------------------------------------------------------------------------------
// iPadOS's own Settings > Accessibility > Pointer Control > Pointer Animations ("Allow the pointer to animate and adapt to elements on the screen";
// Apple's key PointerAllowAppCustomizationEnabled in com.apple.Accessibility: Settings' row, PointerCustomShapes, calls libAccessibility's
// _AXSPointerAllowAppCustomizationSetEnabled, which writes it and posts its change notification -- read from AccessibilitySettings on 17.5.1) makes the
// system snap and morph its pointer to elements; under the Mac arrow that showed as lag and glitches at the menu bar and elsewhere. Picking the Mac
// pointer (the default) turns it off, once: the Pointer page's footer says so (the user's consent), and the user's own value is kept. Turned back on by
// the user while the Mac pointer is on, it stays on (applied once per Mac-pointer period, never at every start). Whenever the Mac pointer is
// selected, with or without a mouse or trackpad (KT, 25 Oct). Given back -- only if it is still off as we left it -- when the user picks the iPadOS
// pointer, MacPointer stands down for another pointer tweak, the tweak is turned off (the constructor's off path), switched off in Choicy or iCleaner
// Pro (the root helper's off marker) or the package removed (sshtoggled --uninstall posts com.besiktasliseba.macpointer.removing); switched off or
// being removed, it is never applied again (DMPtrAnimOffOrRemoved), and the root helper gives it back too, as mobile, for a SpringBoard that does not
// run our code any more (logic test B1). Existing users with the Mac pointer get the switch-off once, on the update. Not there (another iPadOS):
// nothing is done.
static Boolean (*gDMAXAnimGet)(void);
static void (*gDMAXAnimSet)(Boolean);
static Boolean (*gDMAXReduceMotionGet)(void);   // (Reduce Motion, for DMPointerAnimFollow; without it that follow-up does nothing)
static BOOL DMAXAnimLoad(void) {
    static dispatch_once_t once; static BOOL ok = NO;
    dispatch_once(&once, ^{
        void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
        gDMAXAnimGet = ax ? (Boolean (*)(void))dlsym(ax, "_AXSPointerAllowAppCustomizationEnabled") : NULL;
        gDMAXAnimSet = ax ? (void (*)(Boolean))dlsym(ax, "_AXSPointerAllowAppCustomizationSetEnabled") : NULL;
        gDMAXReduceMotionGet = ax ? (Boolean (*)(void))dlsym(ax, "_AXSReduceMotionEnabled") : NULL;
        ok = gDMAXAnimGet && gDMAXAnimSet;
        if (!ok) DMLog(@"[ptranim] Pointer Animations' setting is not there on this iPadOS: left alone");
    });
    return ok;
}
static BOOL DMPointerAnimPref(CFStringRef key, BOOL *present) {
    CFPropertyListRef v = CFPreferencesCopyValue(key, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (present) *present = v != NULL;
    if (v) CFRelease(v);
    return on;
}
static BOOL gDMPtrAnimHeld = NO;   // (debug: ptranimreset -- nothing more applied until the next SpringBoard start)
static BOOL gDMPtrAnimRemoving = NO;   // (the package is being removed: sshtoggled --uninstall posted com.besiktasliseba.macpointer.removing)
// Switched off (the root helper's off marker: Choicy or iCleaner Pro) or being removed (the notification, or the loader already gone): the pointer
// is not ours any more, whatever Pointer Style says. Until 1.5.1's logic test (B1) the give-back for these lived only in DMStageManagerWatch -- which
// never runs on iPadOS 15 nor with the stock status bar -- and the bridge's 30 s refresh turned Pointer Animations off again after any give-back,
// the removal's too, so the user's value was lost once the package was gone.
static BOOL DMPtrAnimOffOrRemoved(void) {
    return gDMPtrAnimRemoving || access("/var/jb/var/lib/sshtoggled-engines/msb-off-restored", F_OK) == 0
        || access("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib", F_OK) != 0;
}
// ---- 1.7.0: Apple's Reduce Motion switch turns Pointer Animations on with it (common/PointerAnim.h DMPtrAnimAfterLook, Mac-tested) ----
// While the Mac pointer's switch-off of this period holds, every look (the 2 s check, and half a second after UIKit's Reduce Motion notice) compares
// Reduce Motion and Pointer Animations with the last look: Apple's "on" that came with Reduce Motion going off is taken back; a change the user made
// is recorded as theirs (axPointerAnimUserOn, so a respring never forgets it) and stands. The first look after a start or a new period only notes them.
static BOOL gDMPtrLookHave = NO, gDMPtrLookRM = NO, gDMPtrLookPA = NO;
static CFTimeInterval gDMRMNoticedAt = -100.0;   // (UIKit's Reduce Motion change notice in SpringBoard: DMPointerBridgeStart)
static void DMPointerAnimFollow(void) {
    if (!gDMAXReduceMotionGet) return;
    BOOL rm = gDMAXReduceMotionGet(), pa = gDMAXAnimGet();
    if (!gDMPtrLookHave) { gDMPtrLookHave = YES; gDMPtrLookRM = rm; gDMPtrLookPA = pa; return; }
    if (rm == gDMPtrLookRM && pa == gDMPtrLookPA) return;   // (the usual case: nothing changed)
    BOOL userOn = DMPointerAnimPref(CFSTR("axPointerAnimUserOn"), NULL);
    DMPtrAnimLook l = DMPtrAnimAfterLook(gDMPtrLookRM, gDMPtrLookPA, rm, pa, CACurrentMediaTime() - gDMRMNoticedAt < 3.0, userOn);
    if (l.userOn != userOn) {
        CFPreferencesSetValue(CFSTR("axPointerAnimUserOn"), l.userOn ? kCFBooleanTrue : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    if (l.set == 1) {
        gDMAXAnimSet(false);
        DM_FEATURE_MARK("pointer-animations-after-reduce-motion");
    }
    DMLog([NSString stringWithFormat:@"[ptranim] Reduce Motion %@ -> %@, Pointer Animations %@ -> %@: %@", gDMPtrLookRM ? @"on" : @"off", rm ? @"on" : @"off",
           gDMPtrLookPA ? @"on" : @"off", pa ? @"on" : @"off", l.set == 1 ? @"Apple's Reduce Motion switch turned them on with it -- off again (the Mac pointer)"
           : l.by == 2 ? @"the user's own change, theirs" : l.by == 1 ? (pa ? @"Apple's Reduce Motion switch, as the user had them: left on" : @"Apple's Reduce Motion switch: left off")
           : @"unchanged"]);
    gDMPtrLookRM = rm; gDMPtrLookPA = l.set == 1 ? NO : pa;
}
static void DMPointerAnimSync(BOOL macPointer, NSString *why) {
    if (gDMPtrAnimHeld || !DMAXAnimLoad()) return;
    if (macPointer && DMPtrAnimOffOrRemoved()) { macPointer = NO; why = @"switched off or removed"; }   // (never applied then, whoever asks)
    BOOL savedPresent = NO;
    BOOL applied = DMPointerAnimPref(CFSTR("axPointerAnimApplied"), NULL), saved = DMPointerAnimPref(CFSTR("axPointerAnimSaved"), &savedPresent);
    if (macPointer && applied) { DMPointerAnimFollow(); return; }   // (the usual case: only Apple's Reduce Motion switch is watched)
    if (!macPointer && !applied) return;   // (nothing to decide, Apple's setting not even read)
    BOOL now = gDMAXAnimGet();
    DMPtrAnimStep st = DMPtrAnimDecide(macPointer, applied, savedPresent, saved, now);   // (common/PointerAnim.h, Mac-tested)
    // (the record that keeps the user's value is written BEFORE Pointer Animations go off, and cleared only AFTER they came back: a SpringBoard that
    //  ends in between -- a crash, a respring -- leaves the user's value stored, never lost; logic test W5)
    if (st.set == 2) gDMAXAnimSet(true);
    CFPreferencesSetValue(CFSTR("axPointerAnimApplied"), st.applied ? kCFBooleanTrue : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("axPointerAnimSaved"), st.keepSaved ? (st.saved ? kCFBooleanTrue : kCFBooleanFalse) : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("axPointerAnimUserOn"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (a new period, or none: the user's choice starts over)
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (st.set == 1) gDMAXAnimSet(false);
    gDMPtrLookHave = st.applied && gDMAXReduceMotionGet;   // (the look's starting point: Pointer Animations as this step left them)
    gDMPtrLookRM = gDMAXReduceMotionGet ? gDMAXReduceMotionGet() : NO; gDMPtrLookPA = st.set == 1 ? NO : now;
    if (macPointer) {
        DM_FEATURE_MARK("pointer-animations-off");
        DMLog([NSString stringWithFormat:@"[ptranim] the Mac pointer (%@): Pointer Animations %@ (the user's value, %@, kept)", why, st.set == 1 ? @"turned off" : @"already off", now ? @"on" : @"off"]);
    } else DMLog([NSString stringWithFormat:@"[ptranim] %@: Pointer Animations given back (%@)", why, st.set == 2 ? @"on again" : now ? @"the user had turned them on already" : @"they were off before"]);
}
#if DEBUG
void DMPointerAnimTestReset(void) {   // (the ptranimreset trigger)
    DMPointerAnimSync(NO, @"test clean-up");
    gDMPtrAnimHeld = YES;
    DMLog([NSString stringWithFormat:@"[ptranim] test clean-up: Pointer Animations %@, held until the next start", DMAXAnimLoad() ? (gDMAXAnimGet() ? @"on" : @"off") : @"(not there)"]);
}
#endif
// Pointer Animations follow the pointer (common/PointerAnim.h DMPtrAnimIsMacPointer, Mac-tested): off once whenever the Mac pointer is selected --
// with no mouse or trackpad too, and before MacPointer has said anything (KT, 25 Oct) --; given back for iPadOS's pointer, while the Mac pointer
// stands down for another pointer tweak (the pointer is not ours, common/MacPointerActive.h), and once we are switched off or being removed.
// Decided at every 2 s check of the bridge -- with either status bar style and on every iPadOS -- and at once when Pointer Style or MacPointer's
// state changes.
static BOOL gDMPtrStyleMac = YES;   // (Pointer Style, from the bridge's preferences read)
static BOOL gDMPtrResizeOn = NO;    // (Settings > Pointer > Mac Resize Pointers, the same read: never set, on on iPadOS 18 and off on 15-17 -- 1.8.9, KT 25 Nov)
static BOOL gDMPtrShakeOn = YES;    // (Settings > Pointer > Shake Pointer to Locate, on by default -- 1.8.9.2)
// MacPointer's last word kept over a reboot (common/MacPointerActive.h MSBDMacPointerStateKept, P1): "standing down" stored when it says 2, removed
// when it says 1; a 0 (not said since the boot) changes nothing. Written only on a change.
static void DMMacPointerKeepState(uint64_t said) {
    if (said != 1 && said != 2) return;   // (0: MacPointer has said nothing -- the saved value stands, MSBDMacPointerStateKept)
    // (the saved value read fresh each time, not cached for the run: a reset or a restore of the key from outside is put right at MacPointer's next
    //  live 1 or 2 -- the live answer always wins over the saved one; with a static copy it never was -- code review CR7. The in-process value is
    //  synchronized at least every 30 s, DMPointerBridgeTick)
    CFPropertyListRef p = CFPreferencesCopyValue(kMSBDMacPointerStandsDownKey, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int kept = p && CFGetTypeID(p) == CFBooleanGetTypeID() && CFBooleanGetValue(p) ? 1 : 0;
    if (p) CFRelease(p);
    int want = said == 2;
    if (want == kept) return;
    CFPreferencesSetValue(kMSBDMacPointerStandsDownKey, want ? kCFBooleanTrue : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DM_FEATURE_MARK("mac-pointer-state-kept");
    DMLog([NSString stringWithFormat:@"[ptranim] MacPointer %@: kept for the next boot", want ? @"stands down for another pointer tweak" : @"draws the pointer again"]);
}
static void DMPointerAnimTick(void) {
    DMMacPointerKeepState(MSBDMacPointerState());
    uint64_t state = MSBDMacPointerStateKept();
    BOOL offOrRemoved = DMPtrAnimOffOrRemoved();
    DMPointerAnimSync(DMPtrAnimIsMacPointer(gDMPtrStyleMac, state, offOrRemoved), offOrRemoved ? (gDMPtrAnimRemoving ? @"removal" : @"switched off or removed")
                      : !gDMPtrStyleMac ? @"Pointer Style iPadOS" : state == 2 ? @"the Mac pointer stands down for another pointer tweak" : @"Pointer Style Mac");
}
// Settings > Pointer and Report a Problem say what the Mac pointer is doing (1.8.8.2, GitHub #17; common/MacPointerStatus.h). MacPointer says its
// pid as it loads in pointeruid; SpringBoard says which pointeruid runs (MSBD_MP_PROCESS): with a trackpad or mouse attached, a pointeruid that has
// run for 5 s without MacPointer's word is one it is not running in (tweaks turned off for pointeruid, or not put into it). With the 2 s device check,
// only while a pointer is attached: one read of the kernel's process table for the pid MacPointer said; the whole table searched only when that is
// not a running pointeruid, at most every 10 s. Debug builds log MacPointer's word whenever it changes.
static BOOL DMPointerProcRead(int pid, double *startedAgo) {   // (a running pointeruid at that pid; how long ago it started)
    if (pid <= 0) return NO;
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    memset(&kp, 0, sizeof kp);
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len < sizeof kp || kp.kp_proc.p_pid != pid) return NO;
    if (strncmp(kp.kp_proc.p_comm, "pointeruid", sizeof kp.kp_proc.p_comm) != 0) return NO;
    if (startedAgo) { struct timeval now; gettimeofday(&now, NULL); *startedAgo = (double)(now.tv_sec - kp.kp_proc.p_starttime.tv_sec) + (now.tv_usec - kp.kp_proc.p_starttime.tv_usec) / 1e6; }
    return YES;
}
static int DMPointerProcFind(void) {   // (the pid of the pointeruid that runs; 0: none)
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
    if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) return 0;
    len += len / 8;   // (room for processes started in between)
    struct kinfo_proc *procs = malloc(len);
    int found = 0;
    if (procs && sysctl(mib, 4, procs, &len, NULL, 0) == 0)
        for (size_t i = 0; i < len / sizeof *procs; i++)
            if (procs[i].kp_proc.p_pid > 0 && strncmp(procs[i].kp_proc.p_comm, "pointeruid", sizeof procs[i].kp_proc.p_comm) == 0) { found = procs[i].kp_proc.p_pid; break; }
    free(procs);
    return found;
}
static void DMMacPointerProcessCheck(void) {
    static int token = 0, procPid = 0; static uint64_t said = 0, lastStatus = UINT64_MAX; static CFTimeInterval lastFind = -100;
    if (!gDMPointerAttached && !said) return;   // (1.8.8.2 review: no trackpad or mouse and the word already 0, most iPads at rest: nothing read)
    if (!token && notify_register_check(MSBD_MP_PROCESS, &token) != NOTIFY_STATUS_OK) token = 0;
    uint64_t status = MSBDMPReadState(MSBD_MP_STATUS);
    uint32_t mp = MSBDMPPid(status);
    BOOL mpRuns = gDMPointerAttached && mp > 0 && DMPointerProcRead((int)mp, NULL);
    double age = 0;
    if (gDMPointerAttached && !mpRuns && !DMPointerProcRead(procPid, &age)) {
        procPid = 0;
        if (CACurrentMediaTime() - lastFind >= 10.0) { lastFind = CACurrentMediaTime(); procPid = DMPointerProcFind(); if (!DMPointerProcRead(procPid, &age)) procPid = 0; }
    }
    uint64_t want = MSBDMPProcessWord(gDMPointerAttached, mp, mpRuns, mpRuns ? 0 : procPid, age, said);
    if (token && want != said) {
        said = want; notify_set_state(token, want); notify_post(MSBD_MP_PROCESS);
        DMLog([NSString stringWithFormat:@"[pointer] pointer process: %llu (MacPointer's pid %u: %@)", want, mp, !want ? @"no pointeruid seen" : want == mp ? @"running in it" : @"NOT running in it"]);
    }
    if (status != lastStatus) {
        lastStatus = status;
        DMLog([NSString stringWithFormat:@"[pointer] MacPointer says: pid %u, verdict %u, seen %u, missing 0x%x, now %u (%@)", mp, MSBDMPVerdict(status), MSBDMPSeen(status), MSBDMPMissing(status), MSBDMPNow(status),
               MSBDMPReportWords(gDMPtrStyleMac, status, want, MSBDMPOtherName())]);
    }
}
static BOOL gDMPointerPrefsStale = YES;
extern __attribute__((visibility("hidden"))) void MSBDDisp_DMTVTurnPlan(NSString *why);   // (MSBDDisplayRegistry.h, TVTurn.h)
static void DMPointerBridgeTick(void) {
    static int tConfig, tOrient, tHide; static uint64_t lastConfig = UINT64_MAX, lastOrient = UINT64_MAX, lastHide = UINT64_MAX;
    if (!tConfig) { MSBDPointerHostSay(); notify_register_check("com.besiktasliseba.macpointer.config", &tConfig); notify_register_check("com.besiktasliseba.macpointer.orient", &tOrient); notify_register_check("com.besiktasliseba.macpointer.hide", &tHide); }
    static CFTimeInterval lastPrefs = 0; static uint64_t config = 1 | (100 << 8); static BOOL hideInVM = YES;
    gDMPointerTicking = YES;
    gDMPointerWakeQueued = NO;
    if (gDMPointerPrefsStale || CACurrentMediaTime() - lastPrefs > 30.0) {
        gDMPointerPrefsStale = NO;   // preferences: every 30 s as a safety net (and at once after a change: the prefsChanged notification, DMPointerBridgeStart)
        lastPrefs = CACurrentMediaTime();
        BOOL on = YES; double size = 1.0;   // Pointer Style: "mac" (default) or "ipados" (the stock round pointer)
        CFPreferencesAppSynchronize(MSB_DOMAIN);
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("pointerStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFStringGetTypeID()) on = ![(__bridge NSString *)v isEqualToString:@"ipados"]; CFRelease(v); }
        v = CFPreferencesCopyValue(CFSTR("macPointerSize"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &size); CFRelease(v); }
        v = CFPreferencesCopyValue(CFSTR("macPointerHideInVirtualMac"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        hideInVM = YES; if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) hideInVM = CFBooleanGetValue(v); CFRelease(v); }
        BOOL useAX = NO;   // (Use Pointer Control Style, off by default: the classic Mac pointer)
        v = CFPreferencesCopyValue(CFSTR("macPointerUseAXStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) useAX = CFBooleanGetValue(v); CFRelease(v); }
        // (Mac Resize Pointers, 1.8.9: never set, on on iPadOS 18 and later, off on 15-17; the user's choice wins -- common/MacResizeCursor.h)
        static long osMajor = 0; if (!osMajor) osMajor = (long)[[NSProcessInfo processInfo] operatingSystemVersion].majorVersion;
        v = CFPreferencesCopyValue(CFSTR(MSBD_RZ_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL resize = MSBDResizePointersOn(MSBDResizePointersStored(v), osMajor);
        if (v) CFRelease(v);
        uint64_t pct = (uint64_t)llround(MAX(0.5, MIN(2.0, size)) * 100.0);
        config = (on ? 1 : 0) | (pct << 8) | (DMAutoHideActive() ? 4 : 0) | (useAX ? 8 : 0) | (on && resize ? MSBD_RZ_CONFIG_BIT : 0);   // (bit 2: the auto-hiding status bar wants to know where the pointer is; bit 3: Use Pointer Control Style; bit 4: Mac Resize Pointers, with the Mac pointer)
        gDMPtrStyleMac = on; gDMPtrResizeOn = resize; DMPointerAnimTick();   // (Pointer Animations: at once after a Pointer Style change)
        DMRZFollow(on);   // (macOS's resize pointers, ResizeFact.h: at once too)
        v = CFPreferencesCopyValue(CFSTR(MSBD_SHAKE_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        gDMPtrShakeOn = MSBDPtrShakeOn(MSBDPtrShakeStored(v)) != 0;
        if (v) CFRelease(v);
        DMPtrShakeFollow(gDMPtrShakeOn);
    }
    config = (config & ~(uint64_t)4) | (DMAutoHideActive() ? 4 : 0);
    uint64_t orient = (uint64_t)DMRealInterfaceOrientation();
    NSString *front = [DMFrontApp() bundleIdentifier];
    uint64_t hide = (hideInVM && [front isEqualToString:@"com.mac.virtual"]) ? 1 : 0;
    BOOL changed = NO;
    if (config != lastConfig) { lastConfig = config; notify_set_state(tConfig, config); changed = YES; }
    if (orient != lastOrient && orient >= 1 && orient <= 4) { lastOrient = orient; notify_set_state(tOrient, orient); changed = YES; MSBDDisp_DMTVTurnPlan(@"the iPad turned"); }   // (a turned display's pointer: TVTurn.h)
    if (hide != lastHide) { lastHide = hide; notify_set_state(tHide, hide); changed = YES; }
    if (changed) notify_post("com.besiktasliseba.macpointer.changed");
    if (changed) MSBDIdleTouch(&gDMPtrChangedAt, CACurrentMediaTime());
    static CFTimeInterval lastDeviceCheck = -10;
    if (CACurrentMediaTime() - lastDeviceCheck > 1.9) { lastDeviceCheck = CACurrentMediaTime(); DMPointerDeviceCheck(); DMPointerAnimTick(); DMMacPointerProcessCheck(); }   // every 2 s, at either pace
    static CFTimeInterval lastResizeFollow = -10;   // (macOS's resize pointers, ResizeFact.h: on / off with the Mac pointer, a gone owner's fact cleared -- every 2 s too)
    if (CACurrentMediaTime() - lastResizeFollow > 1.9) { lastResizeFollow = CACurrentMediaTime(); DMRZFollow(gDMPtrStyleMac); }
    static CFTimeInterval lastShakeFollow = -10;
    if (CACurrentMediaTime() - lastShakeFollow > 1.9) { lastShakeFollow = CACurrentMediaTime(); DMPtrShakeFollow(gDMPtrShakeOn); }
    gDMPointerTicking = NO;
    DMPointerBridgePlan();
}
// The bridge's pace (performance audit P4): every 0.25 s while a trackpad or mouse is attached, otherwise once a second (common/BarAutoHide.h
// MSBDPointerBridgePace; 1.9.3: the auto-hiding status bar's setting alone no longer keeps it at 0.25 s) -- and that only for the settle after a change
// or an event (MSBDIdleWakeAll). With nothing new it looks every 2 s, which is what its device check always waited for. Screen off leaves
// DMGateTimer's distantFuture park alone. The timer is made with 0.25 s; DMPointerBridgePlan moves its fireDate.
static NSTimer *gDMPointerTimer = nil;
static void DMPointerBridgePlan(void) {
    if (!gDMPointerTimer || !gDMPointerTimer.valid) return;   // (not started yet: DMPointerBridgeStart makes the first one)
    if (MSBDCoreIsScreenOff()) return;   // (screen off: DMGateTimer parked it; never overwrite the park)
    CFTimeInterval now = CACurrentMediaTime();
    NSTimeInterval delay = !MSBDIdleMayRest() ? MSBDPointerBridgePace(gDMPointerAttached)   // (no touch hook, nothing would wake it: as before)
                                              : MSBDIdleInterval(now - gDMPtrChangedAt, MSBDPointerBridgePace(gDMPointerAttached), 2.0, MSBD_IDLE_SETTLE);
    gDMPointerTimer.tolerance = delay > 0.5 ? 0.30 : 0.05;   // (idle tolerance 0.30 s; full rate 0.05 s)
    gDMPointerTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:delay];
}
static void DMPointerBridgeWake(void) {   // (from the core's events and hooks; never runs the tick inline before the hook's %orig)
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMPointerBridgeWake(); }); return; }
    if (!gDMPointerStarted || MSBDCoreIsScreenOff()) return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL rest = MSBDIdleAtRest(now - gDMPtrChangedAt, MSBD_IDLE_SETTLE);
    MSBDIdleTouch(&gDMPtrChangedAt, now);
    if (!gDMPointerTimer || !gDMPointerTimer.valid) return;
    gDMPointerTimer.tolerance = 0.05;
    if (!rest || gDMPointerTicking || gDMPointerWakeQueued) return;   // (at its full rate: the next look comes as soon as it always did)
    gDMPointerWakeQueued = YES;
    gDMPointerTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:0.1];   // (after the windows' and the bar's look, MSBDIdleWakeAll)
}
static void DMPointerBridgeSchedule(void) {
    DMPointerBridgePlan();
}
static void DMPointerBridgeStart(void) {
    static BOOL started; if (started) return; started = YES;
    gDMPointerStarted = YES;
    gDMPointerTimer = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *timer) { DMPointerBridgeTick(); }];
    gDMPointerTimer.tolerance = 0.05;   // (perf step 10: shared wakeups; the DMTick chain's dispatch_after already gets a default leeway of a tenth of its 0.25 s)
    DMGateTimer(gDMPointerTimer);
    static int prefsToken;   // a Settings change applies at once (not only at the next 2 s preferences read)
    notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &prefsToken, dispatch_get_main_queue(), ^(int tok) { gDMPointerPrefsStale = YES; if (!MSBDCoreIsScreenOff()) { DMPointerBridgeTick(); DMPointerBridgeSchedule(); } });
    static int presenceToken;   // (MacPointer says it draws or stands down: Pointer Animations follow at once)
    notify_register_dispatch(kMSBDMacPointerState, &presenceToken, dispatch_get_main_queue(), ^(int tok) { DMPointerAnimTick(); DMPointerBridgeWake(); });
    // (Reduce Motion changed: Apple's setter has set Pointer Animations with it by half a second later -- DMPointerAnimFollow looks then)
    [[NSNotificationCenter defaultCenter] addObserverForName:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        gDMRMNoticedAt = CACurrentMediaTime();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMPointerAnimTick(); DMPointerBridgeWake(); });
    }];
    // (a turn: the config word's orient bit and the status bar copies follow at once; both name the same change on 15-18)
    [[NSNotificationCenter defaultCenter] addObserverForName:UIDeviceOrientationDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        MSBDIdleWakeAll();
    }];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidChangeStatusBarOrientationNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        MSBDIdleWakeAll();
    }];
#pragma clang diagnostic pop
    [[NSRunLoop mainRunLoop] addTimer:gDMPointerTimer forMode:NSRunLoopCommonModes];
    DMPointerBridgeTick();
}
// ===== end MacPointer bridge =====================================================================================================================

// Native windows (NativeWindow.h): a touch in one makes it active, one in an app makes them inactive; the active one has the hardware keys first.
// Pointer scrolling over a native window (a trackpad's two-finger scroll, a mouse wheel). SpringBoard gets every pointer scroll as a global copy
// for its system gesture window, and -- when the window server's hit test at the pointer finds one of its windows -- a copy for that window too
// (M1, 15.6.1: over Finder, the global copy first, then the layer's, the same time; the global copy names the layer in its hit test). UIKit
// hands each copy to the window it is named for alone (-[UIScrollEvent _windows]; the recognisers are found by hit-testing only that window,
// -_gestureRecognizersForWindow:), so the layer's copy scrolls the list with UIKit's own drag and momentum, and the global copy reaches nothing.
// Where the window server does not see our layer under the pointer (iPad 2, iPadOS 16, 1 Oct: Finder's list never scrolled with a mouse), only
// the global copy comes. From 1 Oct to 1.7.1 a SpringBoard -sendEvent: hook moved the list by every global copy's delta itself
// (DMNativeScrollMove, below) -- also where the layer had its own copy, a second hand on the list beside UIKit's ("not smooth" with a trackpad
// while a finger was, KT, 1.7.2 item 6). Now a global copy whose hit test names our layer is left to the layer's own copy; one that comes alone
// names our layer instead (DMScrollWSWindow, a hook of -[UIScrollEvent _windowServerHitTestWindow]) and UIKit scrolls the list itself, with its
// momentum, as in every app.
// Whether a scroll the window server named for `named` is ours to route: the pointer over a native window (or a panel / sheet of one) that no window
// of SpringBoard's above our layer takes at that point, named for SpringBoard's system gesture window (or nothing), and not sent to the layer as
// well. Named for our layer it is UIKit's already; named for any other window -- Notification Center, Control Center, the switcher, a menu, an
// app -- it is that window's.
#if DEBUG
static BOOL DMScrollOldPath(void) { return access("/tmp/msb-scroll-oldpath", F_OK) == 0; }   // (tests: the 1.7.1 path, to compare)
static BOOL DMScrollNone(void) { return access("/tmp/msb-scroll-none", F_OK) == 0; }   // (tests: neither -- only what UIKit delivers by itself)
#else
static BOOL DMScrollOldPath(void) { return NO; }
static BOOL DMScrollNone(void) { return NO; }
#endif
// Whether the window server sends this scroll to our layer itself. A scroll SpringBoard gets as its global copy (named for the system gesture
// window) carries the window server's own hit test at the pointer (BKSHIDEventPointerAttributes -hitTestContexts); when that names our layer's
// context, the layer gets its own copy of the same event (named for the layer: UIKit scrolls the list itself, with its momentum). M1, 15.6.1:
// every trackpad scroll over Finder came twice, the global copy first, both with the same time; routed as well, the list ran at twice the speed.
static BOOL DMScrollAlsoToLayer(UIEvent *event, UIWindow *layer) {
    static Ivar attrsIvar; static Class hitClass; static BOOL looked;
    SEL ctxSel = @selector(contextID), pidSel = @selector(pid), listSel = @selector(hitTestContexts), layerCtxSel = NSSelectorFromString(@"_contextId");
    if (!looked) {
        looked = YES;
        Class c = objc_getClass("UIScrollEvent"), h = objc_getClass("BKSHIDEventHitTestClientContext");
        Ivar v = c ? class_getInstanceVariable(c, "_pointerAttributes") : NULL;
        Method mc = h ? class_getInstanceMethod(h, ctxSel) : NULL, mp = h ? class_getInstanceMethod(h, pidSel) : NULL, ml = class_getInstanceMethod([UIWindow class], layerCtxSel);
        if (v && !strcmp(ivar_getTypeEncoding(v) ?: "", "@\"BKSHIDEventPointerAttributes\"") && mc && !strcmp(method_getTypeEncoding(mc) ?: "", "I16@0:8")
            && mp && !strcmp(method_getTypeEncoding(mp) ?: "", "i16@0:8") && ml && !strcmp(method_getTypeEncoding(ml) ?: "", "I16@0:8")) { attrsIvar = v; hitClass = h; }
        else DMLog(@"[native] scroll routing: the window server's hit test is not readable here: every scroll named for the system gesture window is taken as the only one");
    }
    if (!attrsIvar || ![event isKindOfClass:objc_getClass("UIScrollEvent")]) return NO;
    id attrs = object_getIvar(event, attrsIvar);
    NSArray *hits = [attrs respondsToSelector:listSel] ? ((id (*)(id, SEL))objc_msgSend)(attrs, listSel) : nil;
    if (![hits isKindOfClass:[NSArray class]] || !hits.count) return NO;
    unsigned int mine = ((unsigned int (*)(id, SEL))objc_msgSend)(layer, layerCtxSel);
    for (id h in hits)
        if ([h isKindOfClass:hitClass] && ((int (*)(id, SEL))objc_msgSend)(h, pidSel) == getpid() && ((unsigned int (*)(id, SEL))objc_msgSend)(h, ctxSel) == mine) return mine != 0;
    return NO;
}
static BOOL DMNativeScrollIsOurs(UIEvent *event, UIWindow *named) {
    UIWindow *layer = gNativeLayer;
    SEL locSel = @selector(locationInView:);
    if (!layer || layer.hidden || layer.alpha < 0.01 || named == layer || ![event respondsToSelector:locSel]) return NO;
    // (faded out for the App Switcher / App Library / an icon menu: the scroll is theirs -- logic test H1, 1 Oct)
    if (gNativeAway || !gNativeRotator || gNativeRotator.alpha < 0.01 || !gNativeRotator.userInteractionEnabled) return NO;
    if (named && ![NSStringFromClass([named class]) isEqualToString:@"_UISystemGestureWindow"]) return NO;
    if (!DMScrollOldPath() && DMScrollAlsoToLayer(event, layer)) return NO;   // (the layer's own copy is UIKit's; tests: 1.7.1 took every global copy)
    if (named && named.screen != layer.screen) return NO;   // (a scroll on another display: its point is that display's)
    CGPoint p = ((CGPoint (*)(id, SEL, id))objc_msgSend)(event, locSel, layer);
    // (our own windows first, as a touch's test asks them, DMNativeWindowAtScreenPoint: most scrolls are over an app, where the layer answers nothing
    //  at once; only a point on a native window walks the windows above the layer, each hit-tested -- before, every scroll did, 60-120 a second)
    UIView *hit = DMNativeLayerHitTest(layer, @selector(hitTest:withEvent:), p, nil);
    if (!hit) return NO;
    CGPoint sp = [layer convertPoint:p toCoordinateSpace:layer.screen.coordinateSpace];
    if (DMNativeWindowTaking(sp, layer.windowLevel)) return NO;   // (a window of SpringBoard's above the layer takes that point: the Dock, a menu, an alert)
    BOOL inWindow = NO;
    for (UIView *v = hit; v && v != layer; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) { inWindow = YES; break; }
    return inWindow || (gOverlay && [gOverlay isDescendantOfView:layer]) || layer.rootViewController.presentedViewController;   // (a Finder item menu in the layer, or its modal)
}
#if MSBD_EXT15
// The same for our windows on an external display with Stage Manager (SceneDesktop.h): their layer there.
static BOOL DMSceneDeskScrollIsOurs(UIEvent *event, UIWindow *named, UIWindow *layer) {
    NSString *to = NSStringFromClass([named class]);   // (or the stage's window, which is over ours while an app is the active thing there)
    if ((![to isEqualToString:@"_UISystemGestureWindow"] && ![to containsString:@"SwitcherWindow"]) || DMScrollAlsoToLayer(event, layer)) return NO;
    if (!MSBDSceneDeskScrollAt(((CGPoint (*)(id, SEL, id))objc_msgSend)(event, @selector(locationInView:), layer))) return NO;
    static MSBDSceneDeskScroll last;   // (one scroll can come for both windows, with the same time: one of them, or the list runs at twice the speed)
    return MSBDSceneDeskScrollOnce(&last, event.timestamp, (__bridge const void *)named);
}
#endif
// -[UIScrollEvent _windowServerHitTestWindow] (@16@0:8): our layer for a scroll that is ours (DMNativeScrollIsOurs). UIKit asks it several times
// for each event (the windows to send it to, the recognisers to find, the event's location), so it is decided once per event: the first ask, on
// the main thread; the location the decision needs asks again inside it and gets the window server's own answer.
static id (*o_DMScrollWS)(id, SEL);
static os_unfair_lock gDMScrollWSLock = OS_UNFAIR_LOCK_INIT;
static void *gDMScrollWSHID; static NSTimeInterval gDMScrollWSTime; static BOOL gDMScrollWSOurs;   // (under the lock: the last event decided)
static BOOL gDMScrollRouted;   // (the hook is in: the old path below stays out)
static id DMScrollWSWindow(id self, SEL _cmd) {
    UIWindow *named = o_DMScrollWS(self, _cmd);
    static __thread BOOL deciding;
    UIWindow *layer = gNativeLayer;
    BOOL there = NO;
#if MSBD_EXT15
    if (DM_DISPDESK && !deciding) { UIWindow *t = MSBDSceneDeskScrollLayer(named); if (t) { layer = t; there = YES; } }
#endif
    if (deciding || !layer || named == layer) return named;
    void *hid = [self respondsToSelector:@selector(_hidEvent)] ? ((void *(*)(id, SEL))objc_msgSend)(self, @selector(_hidEvent)) : NULL;
    NSTimeInterval ts = ((UIEvent *)self).timestamp;
    os_unfair_lock_lock(&gDMScrollWSLock);
    BOOL known = hid && hid == gDMScrollWSHID && ts == gDMScrollWSTime, ours = gDMScrollWSOurs;
    os_unfair_lock_unlock(&gDMScrollWSLock);
    if (!known) {
        if (![NSThread isMainThread] || DMScrollOldPath() || DMScrollNone()) return named;
        deciding = YES;
#if MSBD_EXT15
        ours = there ? DMSceneDeskScrollIsOurs((UIEvent *)self, named, layer) : DMNativeScrollIsOurs((UIEvent *)self, named);
#else
        ours = DMNativeScrollIsOurs((UIEvent *)self, named);
#endif
        deciding = NO;
        os_unfair_lock_lock(&gDMScrollWSLock);
        gDMScrollWSHID = hid; gDMScrollWSTime = ts; gDMScrollWSOurs = ours;
        os_unfair_lock_unlock(&gDMScrollWSLock);
    }
    if (!ours) return named;
    DM_FEATURE_MARK("native-scroll-routing");
    return layer;
}
static void DMScrollRoutingInit(void) {
    Class c = objc_getClass("UIScrollEvent");
    SEL sel = NSSelectorFromString(@"_windowServerHitTestWindow");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    // (UIScrollEvent's own method, as checked on 15.6.1: [NSSet setWithObject:] of it is -_windows. Anything else: the old path below stays.)
    if (!m || strcmp(method_getTypeEncoding(m) ?: "", "@16@0:8") || ![c instancesRespondToSelector:@selector(_hidEvent)] || ![c instancesRespondToSelector:NSSelectorFromString(@"_windows")]) {
        DMLog([NSString stringWithFormat:@"[native] scroll routing: -[UIScrollEvent _windowServerHitTestWindow] is %s: the old scroll path stays", m ? method_getTypeEncoding(m) : "missing"]);
        return;
    }
    MSHookMessageEx(c, sel, (IMP)DMScrollWSWindow, (IMP *)&o_DMScrollWS);
    gDMScrollRouted = YES;
}
// A trackpad's or mouse's scroll in our turned containers (KT, A12Z 18.5, 1.7.9: in the Today panel a vertical two-finger scroll did nothing and
// a horizontal one moved the list up and down; common/ScrollTurn.h has why). UIKit turns a scroll's delta from the device's space into the screen's
// fixed one by the interface orientation of the window the scroll was sent to (-[UIScrollEvent
// _convertDeltaFromHIDDeviceSpaceToSceneReferenceSpaceIfNeeded:], which in SpringBoard asks the window's -_overriddenInterfaceOrientation; UIKitCore
// 17.5.1; 18.5 through _UIEventHIDGetInterfaceOrientationForEvent, the same getters). The menu window and the native windows' layer answer
// portrait while their container shows everything turned for the screen (on 18.5 the layer turns itself, the menu window does not). For that
// one turn of a scroll sent to one of them, while its container is turned (gDMMenuScrollTurn / gDMNativeScrollTurn), the window answers the
// orientation its content is shown in; everything else that asks the window keeps the window's own answer (the keyboard, the window's rotation).
// A scroll whose delta UIKit does not turn (its options say it is in the fixed space already) is untouched, as UIKit asks nothing then.
static __thread __unsafe_unretained id gDMScrollTurnFor = nil;   // (the window a scroll's delta is being turned for, on this thread)
static __thread int gDMScrollTurnTo = 0;
static long DMScrollTurnOverridden(id self, SEL _cmd) {
    if (gDMScrollTurnTo && self == gDMScrollTurnFor) return gDMScrollTurnTo;
    return ((long (*)(id, SEL))gDMScrollTurnOwnOverridden)(self, _cmd);
}
static long DMScrollTurnWindowOrient(id self, SEL _cmd) {
    if (gDMScrollTurnTo && self == gDMScrollTurnFor) return gDMScrollTurnTo;
    return ((long (*)(id, SEL))gDMScrollTurnOwnWindowOrient)(self, _cmd);
}
static NSString *DMScrollTurnShape(Method m) {   // (a method's type encoding without its offsets)
    NSMutableString *t = [NSMutableString string];
    for (const char *e = m ? method_getTypeEncoding(m) ?: "" : ""; *e; e++) if (*e < '0' || *e > '9') [t appendFormat:@"%c", *e];
    return t;
}
// Our two window classes (MSBMenuWindow, MSBNativeLayer), as they are made: the two orientation getters UIKit's turn asks, answered for that turn
// only. Both are SpringBoard's orientation window; another base, or getters of another shape, and the class is left as it was.
static void DMScrollTurnWindowClass(Class sub) {
    Class base = class_getSuperclass(sub);
    SEL ov = NSSelectorFromString(@"_overriddenInterfaceOrientation"), wo = NSSelectorFromString(@"_windowInterfaceOrientation");
    Method mo = base ? class_getInstanceMethod(base, ov) : NULL, mw = base ? class_getInstanceMethod(base, wo) : NULL;
    if (![DMScrollTurnShape(mo) isEqualToString:@"q@:"] || ![DMScrollTurnShape(mw) isEqualToString:@"q@:"]) {
        DMLog([NSString stringWithFormat:@"[scrollturn] %s: the window's orientation getters are %@ / %@ here, not q@: -- a trackpad's scroll is left to UIKit", class_getName(sub), mo ? DMScrollTurnShape(mo) : @"missing", mw ? DMScrollTurnShape(mw) : @"missing"]);
        return;
    }
    IMP io = method_getImplementation(mo), iw = method_getImplementation(mw);
    if ((gDMScrollTurnOwnOverridden && gDMScrollTurnOwnOverridden != io) || (gDMScrollTurnOwnWindowOrient && gDMScrollTurnOwnWindowOrient != iw)) {
        DMLog([NSString stringWithFormat:@"[scrollturn] %s is made from another window class (%s): left as it is", class_getName(sub), class_getName(base)]);
        return;
    }
    gDMScrollTurnOwnOverridden = io; gDMScrollTurnOwnWindowOrient = iw;
    class_addMethod(sub, ov, (IMP)DMScrollTurnOverridden, method_getTypeEncoding(mo));
    class_addMethod(sub, wo, (IMP)DMScrollTurnWindowOrient, method_getTypeEncoding(mw));
}
static CGVector DMScrollDeltaToFixed(id self, SEL _cmd, CGVector d) {
    static SEL wsSel; if (!wsSel) wsSel = NSSelectorFromString(@"_windowServerHitTestWindow");
    id w = ((id (*)(id, SEL))objc_msgSend)(self, wsSel);   // (as UIKit asks it: our routing names the native windows' layer for a scroll over them)
    int to = 0;
    if (w && w == gMenuWindow) to = atomic_load(&gDMMenuScrollTurn);
    else if (w && w == gNativeLayer) to = atomic_load(&gDMNativeScrollTurn);
    else if (w && w == gNativePinnedLayer) to = atomic_load(&gDMNativePinnedScrollTurn);   // (its own turn: it can lie unlike the native layer, GitHub #22)
    if (!to || !gDMScrollTurnOwnOverridden) return o_DMScrollDeltaToFixed(self, _cmd, d);   // (not turned, or the window class could not answer it)
#if DEBUG
    if (gDMScrollTurnTestOff || DMTestFlag("/tmp/msb-scrollturn-off")) return o_DMScrollDeltaToFixed(self, _cmd, d);   // (tests: UIKit's own turn, to compare)
#endif
    id wasFor = gDMScrollTurnFor; int wasTo = gDMScrollTurnTo;
    gDMScrollTurnFor = w; gDMScrollTurnTo = to;
    CGVector r = o_DMScrollDeltaToFixed(self, _cmd, d);
    gDMScrollTurnFor = wasFor; gDMScrollTurnTo = wasTo;
    DM_FEATURE_MARK("scroll-turn");
#if DEBUG
    if ([NSThread isMainThread] && DMTestFlag("/tmp/macstatusbar-debug")) {
        static CFTimeInterval last = 0;
        if (CACurrentMediaTime() - last > 0.5) { last = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[scrollturn] %@: delta %.1f,%.1f -> %.1f,%.1f in the screen's fixed space (turned by orientation %d, the window's own is %ld)", w == gMenuWindow ? @"menu window" : @"native windows", d.dx, d.dy, r.dx, r.dy, to, ((long (*)(id, SEL))gDMScrollTurnOwnOverridden)(w, NSSelectorFromString(@"_overriddenInterfaceOrientation"))]); }
    }
#endif
    return r;
}
static void DMScrollTurnInit(void) {
    // (15 turns these windows with the screen: their containers never turn. 16's UIKit turns the delta by the window SCENE's orientation, not the
    //  window's (16.7.7), which this does not answer: from 17, where it asks the window, as in 17.5.1 and 18.5.)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17) return;
    Class c = objc_getClass("UIScrollEvent");
    SEL sel = NSSelectorFromString(@"_convertDeltaFromHIDDeviceSpaceToSceneReferenceSpaceIfNeeded:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL, ws = c ? class_getInstanceMethod(c, NSSelectorFromString(@"_windowServerHitTestWindow")) : NULL;
    if (![DMScrollTurnShape(m) isEqualToString:@"{CGVector=dd}@:{CGVector=dd}"] || ![DMScrollTurnShape(ws) isEqualToString:@"@@:"]) {
        DMLog([NSString stringWithFormat:@"[scrollturn] -[UIScrollEvent _convertDeltaFromHIDDeviceSpaceToSceneReferenceSpaceIfNeeded:] is %@ here (window %@): a trackpad's scroll is left to UIKit", m ? DMScrollTurnShape(m) : @"missing", ws ? DMScrollTurnShape(ws) : @"missing"]);
        return;
    }
    MSHookMessageEx(c, sel, (IMP)DMScrollDeltaToFixed, (IMP *)&o_DMScrollDeltaToFixed);
}
// The old path, kept for an iPadOS where the hook cannot go in: the list under the pointer moved by the event's own delta (the user's scroll
// direction applied), turned from the screen's fixed orientation into the list's, kept within its content.
static BOOL DMNativeScrollMove(UIEvent *event) {
    UIWindow *layer = gNativeLayer;
    SEL locSel = @selector(locationInView:), adjSel = NSSelectorFromString(@"_adjustedAcceleratedDeltaInView:"), wsSel = NSSelectorFromString(@"_windowServerHitTestWindow");
    if ((!layer && !gNativePinnedLayer) || ![event respondsToSelector:adjSel] || ![event respondsToSelector:wsSel]) return NO;
    UIWindow *named = ((id (*)(id, SEL))objc_msgSend)(event, wsSel);
    UIView *hit = nil;
    if (gNativePinnedLayer && !gNativePinnedLayer.hidden && !gNativeAway && (!named || [NSStringFromClass([named class]) isEqualToString:@"_UISystemGestureWindow"])) {
        CGPoint pp = ((CGPoint (*)(id, SEL, id))objc_msgSend)(event, locSel, gNativePinnedLayer);
        UIView *ph = DMNativeLayerHitTest(gNativePinnedLayer, @selector(hitTest:withEvent:), pp, nil);
        if (ph && !DMNativeWindowTaking([gNativePinnedLayer convertPoint:pp toCoordinateSpace:gNativePinnedLayer.screen.coordinateSpace], gNativePinnedLayer.windowLevel)) {
            layer = gNativePinnedLayer;
            hit = ph;
        }
    }
    if (!hit) {
        if (!DMNativeScrollIsOurs(event, named)) return NO;
        CGPoint p = ((CGPoint (*)(id, SEL, id))objc_msgSend)(event, locSel, layer);
        hit = DMNativeLayerHitTest(layer, @selector(hitTest:withEvent:), p, nil);
    }
    UIScrollView *sv = nil;
    for (UIView *v = hit; v && v != layer; v = v.superview) if ([v isKindOfClass:[UIScrollView class]] && ((UIScrollView *)v).scrollEnabled) { sv = (UIScrollView *)v; break; }
    if (!sv) return YES;   // (over a native window (or its modal) but nothing scrollable there: the scroll is ours, nothing moves)
    // (the delta in the LAYER's space, turned into the scroll view's by UIKit's own point conversion: the layer keeps its portrait bounds and the
    //  content is turned inside it, and a delta asked for the scroll view itself came out sideways -- 3,0 for a wheel turn, iPad 2 1 Oct)
    CGVector dl = ((CGVector (*)(id, SEL, id))objc_msgSend)(event, adjSel, layer);
    // (the delta comes in the screen's FIXED (hardware, portrait) orientation: a vertical wheel turn read 9.7,0 in landscape on the iPad 2, the
    //  layer and the list sharing one space -- so it is turned from the fixed coordinate space into the list's)
    id<UICoordinateSpace> fixed = layer.screen.fixedCoordinateSpace;
    CGPoint a = [sv convertPoint:CGPointZero fromCoordinateSpace:fixed], b = [sv convertPoint:CGPointMake(dl.dx, dl.dy) fromCoordinateSpace:fixed];
    CGVector d = CGVectorMake(b.x - a.x, b.y - a.y);
    if (!isfinite(d.dx) || !isfinite(d.dy)) return YES;   // (a NaN offset would throw in CALayer: SpringBoard -- logic test L1)
    UIEdgeInsets in = sv.adjustedContentInset;
    CGFloat maxY = MAX(-in.top, sv.contentSize.height + in.bottom - sv.bounds.size.height), maxX = MAX(-in.left, sv.contentSize.width + in.right - sv.bounds.size.width);
    CGPoint o = sv.contentOffset;
    o.y = MIN(maxY, MAX(-in.top, o.y - d.dy));
    o.x = MIN(maxX, MAX(-in.left, o.x - d.dx));
    if (!CGPointEqualToPoint(o, sv.contentOffset)) [sv setContentOffset:o animated:NO];
#if DEBUG
    { static CFTimeInterval last = 0; if (DMTestFlag("/tmp/macstatusbar-debug") && CACurrentMediaTime() - last > 0.5) { last = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[scroll] %@ delta %.1f,%.1f (layer %.1f,%.1f) -> offset %@", NSStringFromClass([sv class]), d.dx, d.dy, dl.dx, dl.dy, NSStringFromCGPoint(o)]); } }
#endif
    return YES;
}
static BOOL DMNativeScrollEvent(UIEvent *event) { return (!gDMScrollRouted || DMScrollOldPath()) && !DMScrollNone() && DMNativeScrollMove(event); }   // (the old path: only without the hook)
// Esc while the Dock's Downloads panel is open and SpringBoard has the keys (the panel holds them while it is open, also over an app's window):
// the panel closes first, whatever window of ours is active (dock/Downloads.m MSBDDownloadsPanelEscape; found once with dlsym -- without the Dock
// tweak, nothing changes). Asked from both of SpringBoard's key hooks: the native windows' (Finder on, or a native window shown) and the menus' Esc
// (always there).
static BOOL DMDownloadsPanelTakesEsc(NSSet<UIPress *> *presses) {
    static BOOL (*esc)(void); static BOOL looked = NO;
    UIKeyModifierFlags mods = UIKeyModifierCommand | UIKeyModifierAlternate | UIKeyModifierControl | UIKeyModifierShift;
    for (UIPress *p in presses) {
        if (p.key.keyCode != UIKeyboardHIDUsageKeyboardEscape || (p.key.modifierFlags & mods)) continue;
        if (!looked) { looked = YES; esc = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelEscape"); }
        return esc && esc();
    }
    return NO;
}
#if MSBD_EXT15
// An app icon tapped while our desktop or a window of ours is an external display's active thing (1.9.4): that app comes forward and has the keys again,
// also the app that is already in front there, which SceneDesktop.h's tick cannot see change.
static void DMSceneDeskIconTapped(id icon) {
    if (!DM_DISPDESK || !MSBDSceneDeskBarOurs(nil)) return;
    NSString *b = DMIconViewApp(icon);
    if ([b isKindOfClass:[NSString class]] && b.length) MSBDNativeStepBack([NSString stringWithFormat:@"an app icon was tapped (%@)", b]);
}
#else
#define DMSceneDeskIconTapped(icon) do {} while (0)
#endif
%group DMNativeHooks
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
#if MSBD_EXT15
    if (DM_DISPDESK && event.type == UIEventTypeTouches) MSBDSceneDeskEvent(event);   // (our desktop on an external display with Stage Manager: what this press is for there)
#endif
    if ((long)event.type == 10 && ((gNativeLayer && !gNativeLayer.hidden) || (gNativePinnedLayer && !gNativePinnedLayer.hidden)) && DMNativeScrollEvent(event)) return;   // (UIEventTypeScroll: a mouse wheel / trackpad over a native window)
    if (event.type == UIEventTypeTouches && gNativeLayer && !gNativeLayer.hidden) DMNativeNotePress(event);   // (a press's buttons as it begins: a secondary click's menu, NativeWindow.h)
    else if (event.type == UIEventTypeTouches && gNativePinnedLayer && !gNativePinnedLayer.hidden) DMNativeNotePress(event);
    if (event.type == UIEventTypeTouches && ((gNativeLayer && !gNativeLayer.hidden) || (gNativePinnedLayer && !gNativePinnedLayer.hidden) || gDesktop))
        for (UITouch *t in event.allTouches) if (t.phase == UITouchPhaseBegan) {
            if ((gNativeLayer && !gNativeLayer.hidden) || (gNativePinnedLayer && !gNativePinnedLayer.hidden)) DMNativeTouchBegan(t);
            if (gDesktop) [gDesktop dm_touchBegan:t];   // (a touch away from the desktop's icons ends its selection, as a click elsewhere on a Mac)
            break;
        }
    if (event.type == UIEventTypeTouches && gDesktop) [gDesktop dm_event:event];   // (a finger that opened a desktop icon's menu and moves on: the icon's drag)
    %orig;
}
- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {
    if (DMDownloadsPanelTakesEsc(presses)) return;
#if MSBD_EXT15
    if (DM_DISPDESK) for (UIPress *p in presses) {
        if (MSBDSceneDeskPressKey(p)) return;
        if (!MSBDSceneDeskPressTyped(p)) continue;
        // (iPadOS types it into a field of ours on that display next: no key for the iPad's desktop or windows)
        %orig;
        return;
    }
#endif
    // (never behind the Lock Screen or the Cover Sheet: Command-Delete there moved the desktop's or Finder's selection to the Trash, 1.9.5.2)
    if ((gDesktop || gNativeActive) && MSBDKeysLocked() && !DMTestFlag("/tmp/msb-lockkeys-nopress")) {
        %orig;
        return;
    }
    // (the desktop first while it has the keys -- clicked last, a name edited on it, or nothing in front of it --, also with a native window active
    //  in front: the desktop is Finder's and a touch on it leaves the native windows active, 1.7.8. What it does not take goes on as usual, never to
    //  the native window: Space with nothing selected would Quick Look the Finder window's selection; a rename's typing is its field's)
    if (gDesktop && [gDesktop dm_hasKeys]) {
        for (UIPress *p in presses) if (p.key && [gDesktop dm_handleKey:p.key]) return;
        %orig;   // (Logos: nothing after %orig on its line)
        return;
    }
    if (gNativeActive) for (UIPress *p in presses) if (DMNativeHandlePress(p)) return;
    %orig;
}
%end
// An app icon tapped (the Dock, the Home Screen) while a native window is active: that app comes forward, as a Dock click does on a Mac -- also the
// app that was already in front when Finder became active, which the front-app watcher (DMNativeTick) can't see change (M1 30 Sep: Notes' Dock
// icon left Finder in front).
%hook SBIconView
- (void)_handleTap {
    DMSceneDeskIconTapped(self);
    if (gNativeActive) {
        NSString *b = DMIconViewApp(self);   // (none for Activity Monitor's icon: its tap opens a native window of ours)
        if ([b isKindOfClass:[NSString class]] && b.length) { DMLog([NSString stringWithFormat:@"[native] app icon tapped (%@): native windows inactive", b]); DMNativeSetActive(nil); }
    }
    %orig;
}
%end
%end
// iPadOS 17 handles an icon tap in -[SBIconView _handleTapWithModifierFlags:] and no longer calls -_handleTap, where two tap hooks of every engine
// sit: an app icon tapped while a native window is active makes the native windows inactive (DMNativeHooks, above), and with windowing off Aerial's
// own "open as windows" toggle is seen as off for the tap (WindowingOff). On 17 they run here too (17.5.1, 24 Oct: Clock's Dock icon showed its
// window but left Finder active in front of it). The window engines' own icon-tap work is in SpringBoard's activation (WindowLaunch), which 17
// still calls; the Stage Manager engine's 17 tap hook (DMSMHookIconTap17) wraps this one. The method missing or of another shape: nothing here.
__attribute__((visibility("hidden"))) BOOL MSBDAerialTapElsewhere(UIView *iconView, NSString *bundleID);   // (MSBDLegacyEngines.x: an app tapped on another display opens there)
static void (*o_IconTap17)(id, SEL, long long);
static void DMIconTap17(id self, SEL _cmd, long long flags) {
    DMSceneDeskIconTapped(self);
    if (gNativeActive) {
        NSString *b = DMIconViewApp(self);   // (none for Activity Monitor's icon: its tap opens a native window of ours)
        if ([b isKindOfClass:[NSString class]] && b.length) { DMLog([NSString stringWithFormat:@"[native] app icon tapped (%@, iPadOS 17): native windows inactive", b]); DMNativeSetActive(nil); }
    }
    if ((MSBDWin_DMWindowingIsOff() && DMAerialInstalled() && DMAerialToggleOn()) || MSBDAerialTapElsewhere((UIView *)self, DMIconViewApp(self))) {
        MSBDAerialTapBegins();
        o_IconTap17(self, _cmd, flags);
        MSBDAerialTapEnds();
        return;
    }
    o_IconTap17(self, _cmd, flags);
}
static void DMHookIconTap17Common(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBIconView");
    SEL s = NSSelectorFromString(@"_handleTapWithModifierFlags:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m) return;   // (16 and older: -_handleTap is the tap, hooked as it is)
    NSMutableString *t = [NSMutableString string];
    for (const char *e = method_getTypeEncoding(m) ?: ""; *e; e++) if (*e < '0' || *e > '9') [t appendFormat:@"%c", *e];
    if (![t isEqualToString:@"v@:q"]) { DMLog([NSString stringWithFormat:@"[icontap] -[SBIconView _handleTapWithModifierFlags:] is %@ here, not v@:q: left alone", t]); return; }
    MSHookMessageEx(c, s, (IMP)DMIconTap17, (IMP *)&o_IconTap17);
}
// A Home Screen folder the windows stepped aside for (DMHomeFolderShowing): an app icon tapped -- in the folder, in the Dock -- is the user going
// on to that app, also when it is the app already in front (the looks see no other app come forward then). At the tap's own recognizer action,
// where every icon tap starts, before 15/16's -_handleTap, 17's -_handleTapWithModifierFlags: and the engines' hooks on those (the Stage Manager
// engine's takes the tap without calling on). Not a folder's icon (it opens a folder), not while the Home Screen is being edited (no launch then).
// The method missing or of another shape: nothing here (the folder still counts only until it closes or another app comes to the front).
static void (*o_IconTapGesture)(id, SEL, id);
static void DMIconTapGesture(id self, SEL _cmd, id g) {
    if ([g isKindOfClass:[UIGestureRecognizer class]] && ((UIGestureRecognizer *)g).state == UIGestureRecognizerStateEnded) {
        id icon = DMCall(self, @"icon");
        if (icon && ![DMBoolStr(icon, @"isFolderIcon") isEqualToString:@"Y"] && ![DMBoolStr(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"isEditing") isEqualToString:@"Y"])
            DMHomeFolderMovedOn(@"an app icon was tapped");
    }
    o_IconTapGesture(self, _cmd, g);
}
static void DMHomeFolderTapInstall(void) {
    Class c = objc_getClass("SBIconView");
    SEL s = NSSelectorFromString(@"tapGestureDidChange:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    NSMutableString *t = [NSMutableString string];
    const char *types = m ? method_getTypeEncoding(m) : NULL;
    for (const char *e = types ?: ""; *e; e++) if (*e < '0' || *e > '9') [t appendFormat:@"%c", *e];
    if (![t isEqualToString:@"v@:@"]) { DMLog([NSString stringWithFormat:@"[folder] -[SBIconView tapGestureDidChange:] is %@ here, not v@:@: left alone", m ? t : @"missing"]); return; }
    MSHookMessageEx(c, s, (IMP)DMIconTapGesture, (IMP *)&o_IconTapGesture);
}
// The menu bar while a Home Screen folder is open (KT, A12Z 18.5, 1.7.9: "whenever I open a folder the status bar kind of shifts to the left behind
// the folder"; the M1's 1.7.9 regression, 15.6.1: with a folder left open behind an app launched from it the bar took no touches, and the first tap
// on a menu title closed the folder). iPadOS swaps the status bar for a stand-in while a folder is open (SpringBoardHome, 17.5.1): as a folder opens,
// its parent's -[SBFolderController _addFakeStatusBarView] hides the real bar (-_hideStatusBarForReason:animated:, through the folder delegate a
// status bar settings assertion at level 1, -[SBIconController iconManager:wantsToHideStatusBarForFolderController:animated:]) and puts a bar from
// SpringBoard's reuse pool into its own view, under the folder (-fakeStatusBarForFolderController:), until the folder closes -- also while it stays
// open behind an app launched from it. We dress that stand-in like any bar, but it is not the menu bar: it lies under the folder's background in the
// Home Screen's window (level -2), laid out from a pool bar (without its clock, so without our clock and Spotlight icon, the icons closed up), and the
// folder's background takes every touch on it (and closes the folder), while the real bar (UIStatusBarWindow, 999) is hidden. A Mac's menu bar stays
// on top whatever is open: with our bar the swap is not made, no real bar hidden for the folder and no stand-in. The bar's other hiding stays
// iPadOS's (the Home Screen's edit mode and the widget sheet hide it through the same calls, with their own reasons), and the folder's close takes
// away only what is there (-_removeFakeStatusBarAndAssertionIfExists). The folder opens, closes and stays open behind an app as before.
static void (*o_DMFolderAddFakeBar)(id, SEL);
static void DMFolderAddFakeBar(id self, SEL _cmd) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-folderbar-stock")) { DMLog(@"[folder] a folder opens: iPadOS's stand-in bar (test flag)"); o_DMFolderAddFakeBar(self, _cmd); return; }   // (tests: iPadOS's swap, to compare)
#endif
    static int told = 0;
    if (told < 3) { told++; DMLog(@"[folder] a folder opens: the menu bar stays over it (iPadOS's stand-in bar is not made)"); }
    DM_FEATURE_MARK("folder-keeps-bar");
}
static void DMFolderBarInstall(void) {
    Class c = objc_getClass("SBFolderController");
    SEL s = NSSelectorFromString(@"_addFakeStatusBarView"), undo = NSSelectorFromString(@"_removeFakeStatusBarAndAssertionIfExists");
    Method m = c ? class_getInstanceMethod(c, s) : NULL, u = c ? class_getInstanceMethod(c, undo) : NULL;
    NSMutableString *t = [NSMutableString string], *ut = [NSMutableString string];
    for (const char *e = m ? method_getTypeEncoding(m) ?: "" : ""; *e; e++) if (*e < '0' || *e > '9') [t appendFormat:@"%c", *e];
    for (const char *e = u ? method_getTypeEncoding(u) ?: "" : ""; *e; e++) if (*e < '0' || *e > '9') [ut appendFormat:@"%c", *e];
    if (![t isEqualToString:@"v@:"] || ![ut isEqualToString:@"v@:"]) {
        DMLog([NSString stringWithFormat:@"[folder] -[SBFolderController _addFakeStatusBarView] is %@ here (its undo %@), not v@:: iPadOS's stand-in bar stays for a folder", m ? t : @"missing", u ? ut : @"missing"]);
        return;
    }
    MSHookMessageEx(c, s, (IMP)DMFolderAddFakeBar, (IMP *)&o_DMFolderAddFakeBar);
}
// Native windows and Stage Manager (iPadOS 16). SpringBoard's system gestures see every touch -- also the ones UIKit gives our layer -- through
// the system gesture window, and Stage Manager's window gestures (SBFluidSwitcherGestureManager) only ask what window CARD lies under the
// finger, knowing nothing of a window above the cards: a tap in Finder brought the app under it forward (tapToBringItemContainerForward),
// a drag in Finder over an app's top edge moved that app (_unpinSplitViewApplicationGestureRecognizer) and cancelled Finder's touch, a
// corner resize resized the app below (iPad 2, 30 Sep). A touch that starts on a native window is that window's: those gestures never receive
// it. The multi-finger pinch to Home stays (it works anywhere). The Home / App Switcher swipes start at the screen's bottom edge, which a native
// window never covers (it stays above the Dock) -- a swipe starting on Finder next to the Dock opened the App Switcher, so they are left out too.
static BOOL DMNativeSystemGestureStays(id manager, UIGestureRecognizer *g) {
    static const char *keep[] = { "_fluidScrunchGestureRecognizer", "_indirectFloatingAppScrunchGestureRecognizer" };
    for (size_t i = 0; i < sizeof(keep) / sizeof(keep[0]); i++) {
        Ivar iv = class_getInstanceVariable(object_getClass(manager), keep[i]);
        if (iv && object_getIvar(manager, iv) == g) return YES;
    }
    return NO;
}
// A key of our own keyboard (shown for a field of ours: Finder's, a name on the desktop, the Wi-Fi sheet) is a key press, not a click on the app
// window under the keyboard: Stage Manager's tap-to-front gesture asks only what window card lies under the finger, and the "done" key that
// ended a name being edited brought the window under it forward (iPad 2, 16.7.7, 1.6.0). Only that gesture leaves such a touch: the Home and
// App Switcher swipes from the bottom edge, which the keyboard covers, stay.
static BOOL DMSMTapToFrontOnOwnKeyboard(id manager, UIGestureRecognizer *g, UITouch *t) {
    if (!DMDesktopOwnKeyboard() || !t) return NO;
    Ivar iv = class_getInstanceVariable(object_getClass(manager), "_tapToBringItemContainerForwardGestureRecognizer");
    if (!iv || object_getIvar(manager, iv) != g) return NO;
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    if (screen != [UIScreen mainScreen]) return NO;   // (our keyboard is on the iPad)
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    return DMPointOnOwnKeyboard(p);
}
%group DMNativeSysGestures   // (only where SpringBoard has these: see %ctor)
%hook SBFluidSwitcherGestureManager
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if (DMSMTapToFrontOnOwnKeyboard(self, g, touch)) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[native] a key of our own keyboard: Stage Manager's tap-to-front gesture left out");
        return NO;
    }
    if (DMSMTitleBarDragTouch(self, g, touch)) return NO;   // (1.7.4 item 13: a drag on our Stage Manager title bar is the bar's own)
    if (DMSMWindowDragLeavesTouch(self, g, touch)) return NO;   // (1.8.1, GitHub #10: nor the menu bar's, nor a full-screen window's under windows)
    // (the desktop's typing -- a name, a sticky note -- in its own window over the apps, the edit menu UIKit draws there: Desktop.h, 1.8.8.1)
    BOOL typing = DMDesktopTypingTouch(touch, NULL);
    DMNativeWindow *w = typing ? nil : DMNativeWindowForTouch(touch, NULL);
    if ((w || typing) && !DMNativeSystemGestureStays(self, g)) {
        static __weak UITouch *told;
        if (told != touch && DMTestFlag("/tmp/macstatusbar-debug")) { told = touch; DMLog([NSString stringWithFormat:@"[native] a touch on %@: Stage Manager's window gestures (%@...) left out", w ? w.title : @"the desktop's typing", g.name ?: NSStringFromClass([g class])]); }
        return NO;
    }
    return %orig;
}
// The screen-edge pulls (the Stage Manager strip on the left, Slide Over on the right, Home at the bottom) near a native window's title bar or
// resize corner: that drag is the window's -- a zoomed Finder's left resize corner lies 10 pt from the screen edge, and the edge pull took the
// drag (iPad 2 30 Sep). Elsewhere in a native window the edge pulls stay as they are. A sticky note's resize grips the same (1.8.8.1).
- (BOOL)grabberTongue:(id)tongue shouldReceiveTouch:(UITouch *)touch {
    BOOL chrome = NO;
    if ((DMNativeWindowForTouch(touch, &chrome) && chrome) || (DMDesktopTypingTouch(touch, &chrome) && chrome)) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[native] a drag on a native window's title bar / corner or a note's grip: the screen-edge pull left out");
        return NO;
    }
    return %orig;
}
%end
// An inactive native window sits behind the app windows; where no app window covers it, the switcher's full-screen content view still answered the
// hit test (it lies above the layer): the first touch on Finder only made it active, the tap / drag / button itself went nowhere (iPad 2 30 Sep).
// There the switcher window lets the touch through to the native window, as a Mac's first click on a window both activates it and acts.
%hook SBMainSwitcherWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *h = %orig;
    static BOOL inside = NO;
    UIWindow *me = (UIWindow *)self;
#if MSBD_EXT15
    if (DM_DISPDESK && h && event && MSBDSceneDeskUnderStage(me, h)) return nil;   // (an external display's empty stage: our windows and our desktop there lie under it)
#endif
    if (!h || !event || inside || !gNativeLayer || gNativeLayer.hidden || gNativeLayer.windowLevel >= me.windowLevel || (me.screen ?: [UIScreen mainScreen]) != gNativeLayer.screen) return h;
    if (h != me && h != me.rootViewController.view && ![NSStringFromClass([h class]) isEqualToString:@"SBFluidSwitcherContentView"]) return h;   // (an app window: its own)
    inside = YES;
    DMNativeWindow *w = DMNativeWindowAtScreenPoint([me convertPoint:point toCoordinateSpace:(me.screen ?: [UIScreen mainScreen]).coordinateSpace]);
    inside = NO;
    return w ? nil : h;
}
%end
// The Dock's window answers touches in a band ~18 pt ABOVE its platter (its swipe-up area): a resize from Finder's bottom corner next to the Dock
// went to the Dock and opened the App Switcher, and the bottom of a Finder window reaching the Dock could not be tapped (iPad 2 30 Sep). Above the
// platter, where an active native window is, the touch is the window's; the Dock keeps its platter, its icons (magnified ones reach higher) and
// the Downloads panel (the Dock window is raised over everything while it is open).
%hook SBFloatingDockWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *h = %orig;
    UIWindow *me = (UIWindow *)self;
    if (!h || !event || me.windowLevel > 1000.0) return h;
    if (!gDockMenuOpen && DMSMFree() && gSMKeyboardShown && (!me.screen || me.screen == [UIScreen mainScreen]) && !DMSMDockOwnsKeyboard()) {
        CGPoint ksp = [me convertPoint:point toCoordinateSpace:(me.screen ?: [UIScreen mainScreen]).coordinateSpace];
        if (CGRectContainsPoint(gSMKeyboardFrame, ksp)) return nil;
    }
    if (!gNativeActive || (me.screen ?: [UIScreen mainScreen]) != gNativeLayer.screen) return h;   // (gNativeActive and its layer are the iPad's: another display's Dock keeps its band, 1.9.5.3)
    for (UIView *v = h; v && v != me; v = v.superview) if ([NSStringFromClass([v class]) containsString:@"IconView"]) return h;
    // (a Dock icon's menu, open: every touch the Dock's window answers is the menu's -- its rows, and UIKit's fallback view that closes it on a touch
    //  anywhere else. Over an active native window both were let go to that window, so the menu stayed open and the window took the tap: Activity
    //  Monitor's menu over its own window, iPad 2 16.7.7, 1.7.7 fix round. gDockMenuOpen: the menu's container is in the Dock's window.)
    if (gDockMenuOpen) return h;
    UIView *platter = nil;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:me];
    Class pc = objc_getClass("SBFloatingDockPlatterView");
    for (int depth = 0; depth < 6 && todo.count && !platter && pc; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) { if ([v isKindOfClass:pc]) { platter = v; break; } [next addObjectsFromArray:v.subviews]; }
        todo = next;
    }
    if (!platter || platter.hidden) return h;
    id<UICoordinateSpace> scr = (me.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint sp = [me convertPoint:point toCoordinateSpace:scr];
    CGRect pr = [platter convertRect:platter.bounds toCoordinateSpace:scr];
    int dockSide = me.screen == [UIScreen mainScreen] ? DMDockSideNow(me.bounds.size) : MSBDDockBottom;   // (Settings > Dock > Position: the same band, on the screen's side of its inner edge)
    if (dockSide ? (dockSide == MSBDDockRight ? sp.x >= CGRectGetMinX(pr) : sp.x <= CGRectGetMaxX(pr)) : sp.y >= CGRectGetMinY(pr)) return h;
    return DMNativeWindowAtScreenPoint(sp) ? nil : h;
}
%end
%end
// Stage Manager's window gestures, told to leave the touches that are ours (DMNativeSysGestures): with the native windows (DMNativeHooksInit: Finder
// on, or the first native window shown; our own keyboard), and with the Stage Manager engine (our title bar's drag, 1.7.4 item 13) -- installed once,
// by whichever comes first.
static void DMNativeSysGesturesInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    if ([objc_getClass("SBFluidSwitcherGestureManager") instancesRespondToSelector:@selector(gestureRecognizer:shouldReceiveTouch:)]) %init(DMNativeSysGestures);
}
// The touch and key hooks every native window needs (NativeWindow.h: a touch in an app makes the native windows inactive and gives the keyboard back,
// their keys -- Command-W, Command-M, Esc -- and a trackpad's scroll over them), installed once: at the start or when switched on with Finder (its
// windows, and its desktop, which uses the same hooks), else the first time any native window comes on screen (-[DMNativeWindow show]). They were
// Finder's switch's alone, so with Finder off at the start Activity Monitor and Display Settings took SpringBoard's keyboard lock and nothing gave it
// back: typing in the app tapped next went nowhere, and the window's keys did nothing (1.8.7.4, audit M12 of 1.8.7.2). Once in, they stay (with no
// native window they do nothing).
static void DMNativeHooksInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    %init(DMNativeHooks);   // (native windows: touches and keys, NativeWindow.h)
    if (!DMCtorSkip("scrollroute")) DMScrollRoutingInit();   // (a trackpad's or wheel's scroll over a native window: UIKit scrolls it, DMScrollWSWindow)
    DMNativeSysGesturesInit();
    DMLog(@"[native] the native windows' touch and key hooks installed");
}

// ==== SECTION: ResizeFact.h ====
// ResizeFact.h -- macOS's resize pointers, SpringBoard's half (1.8.9, F51; plans/design-mac-resize-pointers.md). Included by StatusBar.x after
// SMResizeEdges.h; the rules and the glyphs are common/MacResizeCursor.h's, the drawing is MacPointer's (statusbar/macpointer/MacPointer.x).
//   SpringBoard knows which resize place the pointer is on and says it in one Darwin notification state (MSBD_RZ_NOTE: kind, position, the way the
//   window can go, the display); pointeruid draws macOS's resize cursor for it while iPadOS's pointer shows its own resize shape there.
//  - iPadOS 16-18, Apple's Stage Manager and our Stage Manager engine: a window's container marks the edge its resize band has under the pointer
//    (-[SBFluidSwitcherItemContainer _updateForPointerHoveringOverEdge:], 1 top, 2 bottom, 3 left, 4 right, 5-8 the corners; read on 18.5 in B0:
//    every pointer move over a window calls it, so only a change does anything). Edge 0 clears only the fact this container set (another window's
//    band may have begun first).
//  - Our window engines' grips (Aerial 3.0 / 5.x, Zetsu, MilkyWay4's handle; 1.8.9, F51b, KT 25 Nov "All engines in 1.8.9"; design section 12):
//    iPadOS gives SpringBoard no hover in an engine's window (B0, 15.6.1: every hover arrives in its system gestures window), so a watching
//    recognizer there reads each hover's point against the grips (below: DMRZGripHover). Its fact is its own evidence in pointeruid while fresh.
//  - Nothing at rest: the band hook goes in at the first switch-on (Mac Resize Pointers on -- Settings > Pointer, by default on iPadOS 18 and off
//    on 15-17, KT 25 Nov --, Pointer Style Mac, a trackpad or mouse attached, MacPointer drawing, the crash guard's piece not off) and passes
//    straight through while off; with the switch off from the start (DMRZFollow) nothing of this file runs: no hook, no recognizer, no word said.
//    A window that goes away clears its fact at the bridge's 2 s check (and pointeruid draws a band's glyph only over iPadOS's own resize shape or
//    a drag it latched, whatever the fact says; a grip's fact needs no shape there but lives on its lease -- MSBDResizeGripFresh -- and every
//    clear below).
// The crash guard's piece "resizePointers" (tools/crashmap-rules.txt): off, nothing of this runs (but the one clear of an earlier SpringBoard's
// word, DMRZFollow) and, with Mac Resize Pointers on, the pointer shows the Mac arrow at the edges (with it off: 1.8.8.4's look). A piece, not the
// switch: the switch's default is per iPadOS, which a crash map's pref target cannot say; Turn Back On ends it.
#include "../common/MacResizeCursor.h"
#include "../common/PointerFade.h"   // (F51b: the pointer's fade, said by pointeruid: a grip's fact goes with it)

#define MSBD_RZ_PIECE "resizePointers"   // (the crash guard turns it off as a piece until Turn Back On, whatever Mac Resize Pointers says)
static BOOL DMRZSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped(MSBD_RZ_PIECE); return s != 0; }
static BOOL gRZOn = NO;            // (the Mac pointer draws: facts are said)
static uint64_t gRZSaid = UINT64_MAX;   // (the word last said; 0 nothing; not known at the start: notifyd may still hold the last SpringBoard's word)
static __weak id gRZOwner = nil;   // (who set it: a window's container)
static unsigned gRZGen = 0;
static void DMRZSay(uint64_t w) {
    static int token = 0;
    if (w == gRZSaid) return;
    if (!token && notify_register_check(MSBD_RZ_NOTE, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    gRZSaid = w;
    notify_set_state(token, w);
    notify_post(MSBD_RZ_NOTE);
}
static unsigned DMRZDisplayOf(UIView *v) { UIScreen *s = v.window.screen; return s && s != [UIScreen mainScreen] ? 1 : 0; }
static CFTimeInterval gRZSaidAt = 0;   // (when a fact was last said: a grip's is said again every MSBD_RZ_GRIP_RESAY s, its lease)
static void DMRZSetAgain(id owner, MSBDResizeFact f, BOOL again) {   // (again: a new generation even for the same place -- a grip's lease)
    if (!gRZOn || !owner) return;
    if (!again && gRZOwner == owner && gRZSaid && MSBDResizeSamePlace(MSBDResizeUnpack(gRZSaid), f)) return;   // (the same place again)
    gRZSaidAt = CACurrentMediaTime();
    if (!++gRZGen) ++gRZGen;
    f.generation = gRZGen & 0xFFFF; if (!f.generation) f.generation = 1;
    gRZOwner = owner;
    DM_FEATURE_MARK("mac-resize-pointers");
    DMRZSay(MSBDResizePack(f));
#if DEBUG
    if (DMTestFlag("/tmp/msb-resizedebug") && !again) DMLog([NSString stringWithFormat:@"[resize] fact: kind %u position %u directions %u display %u source %u (%@ %p)", f.kind, f.position, f.directions, f.display, f.source, NSStringFromClass([owner class]), owner]);
#endif
}
static void DMRZSet(id owner, MSBDResizeFact f) { DMRZSetAgain(owner, f, NO); }
static void DMRZClear(id owner) {   // (only the fact this owner set; one whose owner is gone, by anyone)
    if (!gRZSaid) return;
    id cur = gRZOwner;
    if (owner && cur && owner != cur) return;
    gRZOwner = nil;
    DMRZSay(0);
#if DEBUG
    if (DMTestFlag("/tmp/msb-resizedebug")) DMLog([NSString stringWithFormat:@"[resize] fact cleared (%@ %p)", owner ? NSStringFromClass([owner class]) : @"-", owner]);
#endif
}

// ---- 16-18: a window's resize bands (Apple's Stage Manager and our engine) ----
// The way a band's edge can go (macOS's one-way arrows, common/MacResizeCursor.h MSBDResizeDirectionsFor): a window at Stage Manager's smallest
// width (320 pt: -[SBSwitcherChamoisLayoutAttributes minimumWindowWidth] on 16.7.7, 17.5.1 and 18.5) only grows that way; at our engine's smallest
// height on 17+ (300 pt, SMEngineAPI.h kSM17MinWindowHeight) only taller (Apple's own engine: its smallest height is not read, never one-way
// there); an edge at the screen's edge (the switcher's content view) only inward. The top never inward-only: how far a window's top may go under
// the menu bar is not known here.
static unsigned DMRZBandDirections(UIView *c, unsigned pos) {
    UIView *sup = c.superview;
    if (!sup || !CGAffineTransformIsIdentity(c.transform)) return MSBD_RZ_ALL;   // (a scaled window: its frame is not its size -- no one-way claim)
    CGRect f = [c convertRect:c.bounds toView:sup], area = sup.bounds;
    CGSize ws = c.window.bounds.size;   // (the screen's limits only when the container's parent is the whole window -- B0 18.5: the switcher's
                                        //  content view, 1366 x 1024; anything else: no inward claim)
    if (!c.window || fabs(area.size.width - ws.width) > 1.0 || fabs(area.size.height - ws.height) > 1.0 || fabs(area.origin.x) > 1.0 || fabs(area.origin.y) > 1.0) area = CGRectNull;
    else { area.origin.y -= 100000.0; area.size.height += 100000.0; }   // (no top limit)
    CGSize mn = CGSizeMake(kMSBDWindowMinWidth, DMSMEngine() && DMSMLayoutGen() == 17 ? kSM17MinWindowHeight : 0);
    return MSBDResizeDirectionsFor(pos, f, mn, area, 1.0);
}
static void (*o_RZHoverEdge)(id, SEL, unsigned long long);
static void DMRZHoverEdge(id self, SEL _cmd, unsigned long long edge) {
    o_RZHoverEdge(self, _cmd, edge);
    if (!gRZOn) return;   // (off: straight through)
    static __weak id lastC; static unsigned long long lastE = 0; static CGRect lastF;
    // (every pointer move over a window comes here: a change only -- of the window, its edge, or its size or place while its band is hovered, so a
    //  one-way arrow follows a resize in the same band)
    CGRect fr = edge && [self isKindOfClass:[UIView class]] ? ((UIView *)self).frame : CGRectZero;
    if (self == lastC && edge == lastE && (!edge || (gRZOwner == self && CGRectEqualToRect(fr, lastF)))) return;
    lastC = self; lastE = edge; lastF = fr;
    unsigned pos = MSBDResizePosOfSBEdge(edge);
    if (!pos || ![self isKindOfClass:[UIView class]]) { DMRZClear(self); return; }
    MSBDResizeFact f = { MSBD_RZ_FRAME, pos, DMRZBandDirections((UIView *)self, pos), DMRZDisplayOf((UIView *)self), MSBD_RZ_SRC_BAND, 0 };
    DMRZSet(self, f);
}
static void DMRZInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class ic = objc_getClass("SBFluidSwitcherItemContainer");
    SEL s = sel_registerName("_updateForPointerHoveringOverEdge:");
    Method m = ic ? class_getInstanceMethod(ic, s) : NULL;
    if (!m) { DMLog(@"[resize] no window resize bands to follow here (iPadOS 15, or the container's method is not here): the Mac arrow at every resize place"); return; }
    if (![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(unsigned long long), NULL)]) {
        DMLog([NSString stringWithFormat:@"[resize] the windows' hovered edge is not as written for here (%s): the Mac arrow at the edges", method_getTypeEncoding(m)]);
        return;
    }
    MSHookMessageEx(ic, s, (IMP)DMRZHoverEdge, (IMP *)&o_RZHoverEdge);
    DMLog(o_RZHoverEdge ? @"[resize] following the windows' resize bands (macOS's resize pointers)" : @"[resize] the hovered edge's hook did not go in");
}

// ---- our window engines' grips: Aerial 3.0 / 5.x, Zetsu, MilkyWay4, on every iPadOS they run (1.8.9, F51b; design section 12) ----
// iPadOS gives SpringBoard no hover in an engine's window, and pointeruid no resize shape at a grip (B0, 15.6.1: every hover SpringBoard gets
// arrives in its system gestures window -- also over the grips, as Began / Changed, Cancelled when the pointer fades; none while a button is down,
// one at once at the button-up; pointeruid's state stays the round pointer or the app's own shape). So SpringBoard watches the hovers it does get:
// a recognizer on each display's system gestures window (PointerRegion.h's DMPtrHoverRecognizer: it prevents nothing and is prevented by nothing),
// each hover's point read against the views that take our grips' touches, the front-most one only. Its fact (source GRIP) is its own evidence in
// pointeruid, on a lease (common/MacResizeCursor.h MSBDResizeGripFresh), so every way it could outlive the pointer on the grip is closed:
//  - a hover off every grip (on any display) clears it at once;
//  - while it stands, the last point is checked again every 0.2 s (the window closed, minimized, moved, covered, its desktop left: gone within
//    0.2 s; also after UIKit cancelled the hover for a layout) and the fact said again every 0.4 s (its lease: a SpringBoard that died or hangs
//    leaves no glyph after 1.2 s); a turn of the screen or a long rest on another display ends it (MSBDResizeGripCheckKeeps);
//  - during a drag of a grip (no hovers come then) the point is the drag's own, from our engines' drag code (DMRZGripDrag), and at its end the
//    grip is decided again at the release point (review 1.8.9 F51b, finding 1: a corner that could not follow left the press point on the grip);
//  - the pointer fading (pointeruid's word, common/PointerFade.h) clears it; the next hover decides again;
//  - off (Pointer Style iPadOS, no trackpad or mouse, MacPointer not drawing, the crash guard, no engine window with a live grip): no recognizer.
// Nothing of Aerial, Zetsu or MilkyWay4 is hooked, changed or added to: their views are read (frames, hidden, hit test) only.
@interface DMRZTaker : NSObject { @public __weak UIView *view; __weak UIView *win; __weak UIView *handle; unsigned pos; int kind; CGRect at, local; __weak UIScreen *screen; }
@end
@implementation DMRZTaker
@end
enum { DMRZKindAerial = 0, DMRZKindZetsu = 1, DMRZKindMilkyWay = 2 };
static NSArray<DMRZTaker *> *gRZTakers;    // (made at a hover's start and at most every 0.5 s while hovers come; their frames kept with them)
static CFTimeInterval gRZTakersAt = -10;
static BOOL gRZGripsOn = NO;               // (the recognizers are on the system gestures windows)
static CGPoint gRZGripLast;                // (the last hover's or drag's point, in its screen's space ...)
static CGRect gRZGripLastBounds;           // (... that screen's bounds then: a turn changes them)
static __weak UIScreen *gRZGripLastScreen;
static CFTimeInterval gRZHoverAt = -10;    // (the last hover on any display)
static __weak DMRZTaker *gRZGripShown;     // (the grip whose fact stands, by its last full test ...)
static CFTimeInterval gRZGripFullAt = -10; // (... and when that test ran: inside the same grip again within 0.05 s, no hit tests -- finding 5)
static BOOL gRZGripDragging = NO;          // (a drag of a grip whose fact stood at its start: its points are the drag's)
static NSTimer *gRZGripTimer;
#if DEBUG
static unsigned long gRZGripN; static double gRZGripUs, gRZGripMax;
#endif
// A window or a view's own window (a UIWindow's -window is nil: Zetsu's windows are UIWindows).
static UIWindow *DMRZWindowOf(UIView *v) { return [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window; }
static void DMRZTakerAdd(NSMutableArray *out, UIView *v, UIView *win, UIView *handle, unsigned pos, int kind) {
    if (![v isKindOfClass:[UIView class]] || !v.window || v.hidden) return;
    DMRZTaker *t = [DMRZTaker new];
    t->view = v; t->win = win; t->handle = handle; t->pos = pos; t->kind = kind;
    t->screen = v.window.screen;
    t->at = t->screen ? [v convertRect:v.bounds toCoordinateSpace:t->screen.coordinateSpace] : CGRectNull;
    t->local = CGRectNull;
    [out addObject:t];
}
// The views a grip's touch goes to (each about 32 pt), for the windows of the desktop on screen that are shown (not minimized, not closing or
// flying in): Aerial 5.x our DMA5GripBox at its stage's bottom corners (its hit test hands the touch to Aerial's own handle) and that handle itself
// (it stays touchable, alpha 0.011); Aerial 3.0 Aerial's own handles (our grip is only drawn there, DMStyleStage); Zetsu our DMZetsuGripBox; MilkyWay4
// its "sizeChanger", which our restyle makes the 32 pt box at the bottom right (DMRestyleWindowButtons). The same associations every engine's pass
// keeps (DMWindowedGripsOf).
static NSArray<DMRZTaker *> *DMRZTakersFind(void) {
    NSMutableArray<DMRZTaker *> *out = [NSMutableArray array];
    DMEngine e = DMActiveEngine();
    if (e == DMEngineNone) return out;
    Class mw = objc_getClass("AXWindowView");
    for (UIView *w in DMAerialStages()) {
        UIWindow *ww = DMRZWindowOf(w);
        if (!ww || ww.hidden || w.hidden || w.alpha < 0.05 || DMStageMinimized(w) || [objc_getAssociatedObject(w, kStageClosingKey) boolValue] || [objc_getAssociatedObject(w, kStageEnteringKey) boolValue]) continue;
        for (int side = 0; side < 2; side++) {
            unsigned pos = side == 0 ? (MSBD_RZ_BOTTOM | MSBD_RZ_LEFT) : (MSBD_RZ_BOTTOM | MSBD_RZ_RIGHT);
            if (e == DMEngineAerial) {
                UIView *h = DMStageValue(w, @[side == 0 ? @"_handleBL" : @"_handleBR"]);
                if (![h isKindOfClass:[UIView class]]) h = nil;
                DMA5GripBox *box = objc_getAssociatedObject(w, side == 0 ? kA5GripBLKey : kA5GripBRKey);
                if ([box isKindOfClass:[DMA5GripBox class]]) DMRZTakerAdd(out, box, w, box.handle ?: h, pos, DMRZKindAerial);   // (5.x)
                if (h && (box || objc_getAssociatedObject(w, side == 0 ? kStageGripBLKey : kStageGripBRKey))) DMRZTakerAdd(out, h, w, nil, pos, DMRZKindAerial);   // (5.x and 3.0)
            } else if (e == DMEngineZetsu) {
                DMRZTakerAdd(out, objc_getAssociatedObject(w, side == 0 ? kZetsuGripLKey : kZetsuGripRKey), w, nil, pos, DMRZKindZetsu);
            } else if (e == DMEngineMilkyWay && side == 1 && mw && [w isKindOfClass:mw]) {
                UIView *sc = nil; @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id x) {}
                if ([sc isKindOfClass:[UIView class]] && objc_getAssociatedObject(sc, kMWGripKey)) DMRZTakerAdd(out, sc, w, nil, pos, DMRZKindMilkyWay);   // (only once our restyle made it the corner box)
            }
        }
    }
    return out;
}
// A window's hit test at a screen point, read only; another tweak's -hitTest:withEvent: that throws counts as an answer (review 1.8.9 F51b,
// finding 7: a covered grip, never a crash).
static UIView *DMRZHitAt(UIWindow *w, CGPoint p, UIScreen *s, BOOL *threw) {
    if (threw) *threw = NO;
    @try { return [w hitTest:[w convertPoint:p fromCoordinateSpace:s.coordinateSpace] withEvent:nil]; } @catch (id x) { if (threw) *threw = YES; }
    return nil;
}
// A window above the grip's own that really takes a touch at this point of its screen: our Dock, a menu, an alert, a native window, Control Center,
// Zetsu's windows in front (each one back is 0.01 lower) -- NativeWindow.h DMNativeWindowTaking's rule, with the native layer counted and only that
// screen's windows. The engines' keyboard windows (AerialKeyboardWindow, ZetsuKeyboard, MilkyWay4's) hold a keyboard host as big as the screen: a
// keyboard view is never the answer, the keyboard on the screen is (its height, DMPlaceKeyboardPill's measure: the engines' keyboards span the
// screen's bottom edge over the windows).
static BOOL DMRZCoveredAt(CGPoint p, UIScreen *s, CGFloat level) {
    if (s == [UIScreen mainScreen] && gSoftKeyboardH > 1.0 && p.y >= s.bounds.size.height - gSoftKeyboardH) return YES;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.screen != s || w.windowLevel <= level || w.alpha < 0.01) continue;
        NSString *c = NSStringFromClass([w class]);
        if (DMSBIsBarWindowName(c) || [c isEqualToString:@"_UISystemGestureWindow"] || [c containsString:@"Recording"] || [c containsString:@"TextEffects"]
            || [c containsString:@"RemoteKeyboard"] || [c containsString:@"InputWindow"]) continue;
        BOOL threw = NO;
        UIView *h = DMRZHitAt(w, p, s, &threw);
        if (threw) return YES;
        if (!h || h == w || h == w.rootViewController.view) continue;
        NSString *hc = NSStringFromClass([h class]);
        if ([hc containsString:@"PassThrough"] || [hc containsString:@"Passthrough"] || [hc isEqualToString:@"SBFluidSwitcherContentView"] || [hc containsString:@"Keyboard"]) continue;
#if DEBUG
        if (DMTestFlag("/tmp/msb-resizedebug")) { static NSString *last; NSString *l = [NSString stringWithFormat:@"%@ (%.1f) %@", c, w.windowLevel, hc]; if (![l isEqualToString:last]) { last = l; DMLog([NSString stringWithFormat:@"[resize] a grip covered by %@", l]); } }
#endif
        return YES;
    }
    return NO;
}
// The grip a click at this screen point would go to, or nil: inside a taker's box, its window's own hit test gives it (a view inside it, or the
// handle it hands to) and no window above takes the point. Inside the grip of the last full test, within 0.05 s, that answer stands (no hit tests
// on every move in a grip; something new over it is seen at most 0.05 s later -- finding 5); a covered grip likewise.
static __weak DMRZTaker *gRZCovered;
static DMRZTaker *DMRZGripAt(CGPoint p, UIScreen *s, BOOL full) {
    CFTimeInterval now = CACurrentMediaTime();
    for (DMRZTaker *t in gRZTakers) {
        UIView *v = t->view;
        UIWindow *w = v.window;
        if (!w || t->screen != s || w.screen != s || v.hidden) continue;
        if (!CGRectContainsPoint(CGRectInset(t->at, -2.0, -2.0), p)) continue;   // (the frame kept with the list: a quick no; a moved window's box is read now)
        CGRect live = [v convertRect:v.bounds toCoordinateSpace:s.coordinateSpace];
        t->at = live;
        if (!CGRectContainsPoint(live, p)) continue;
        if (!full && now - gRZGripFullAt < 0.05) { if (t == gRZGripShown) return t; if (t == gRZCovered) continue; }
        UIView *hit = DMRZHitAt(w, p, s, NULL);
        UIView *h = t->handle;
        if (!hit || !(hit == v || [hit isDescendantOfView:v] || (h && hit == h))) { gRZCovered = t; gRZGripFullAt = now; continue; }
        gRZGripFullAt = now;
        if (DMRZCoveredAt(p, s, w.windowLevel)) { gRZCovered = t; return nil; }
        gRZCovered = nil;
        return t;
    }
    return nil;
}
// The way a grip's corner can go (macOS's one-way arrows), only where our own drag keeps that limit: outward at the engine's minimum both ways
// (WindowMinSize.h: Zetsu our grip's drag; MilkyWay4 our step after its own, sizeChangePan:; Aerial where its corner handle is watched and its
// drag values are there, DMA5CornerMinWatch / DMA5CornerOffsetAt); inward only on Zetsu, whose drag our code stops at the screen's edges
// (MSBDWindowCornerDrag), with both moving sides there. Aerial's and MilkyWay4's drags go past the screen's edges: never inward there. A scaled
// window (its frame is not its size): the double arrow.
static unsigned DMRZGripDirections(DMRZTaker *t) {
    UIView *w = t->win;
    if (!w || !CGAffineTransformIsIdentity(w.transform)) return MSBD_RZ_ALL;
    BOOL isWin = [w isKindOfClass:[UIWindow class]];
    if (!isWin && !w.superview) return MSBD_RZ_ALL;
    CGSize mn = CGSizeZero; CGRect area = CGRectNull;
    if (t->kind == DMRZKindZetsu) { mn = MSBDWindowMinSize(); UIScreen *s = isWin ? ((UIWindow *)w).screen : w.window.screen; if (isWin && s) area = s.bounds; }
    else if (t->kind == DMRZKindMilkyWay) mn = MSBDWindowMinSize();
    else {
        UIView *h = t->handle ?: t->view;
        if (objc_getAssociatedObject(h, &kA5MinWatchedKey) && DMA5CornerOffsetAt(w) && DMA5ResizeStartAt(w)) mn = DMEngineWindowMin();
    }
    if (mn.width <= 0 && CGRectIsNull(area)) return MSBD_RZ_ALL;
    return MSBDResizeDirectionsFor(t->pos, w.frame, mn, area, 1.0);
}
static BOOL DMRZGripFactStands(void) { return gRZSaid && gRZSaid != UINT64_MAX && MSBDResizeUnpack(gRZSaid).source == MSBD_RZ_SRC_GRIP; }
static void DMRZGripClear(void) {   // (a grip's fact only)
    gRZGripShown = nil;
    if (DMRZGripFactStands()) DMRZClear(gRZOwner);
}
static void DMRZGripTimerSet(BOOL on);
// The decision at a point of a screen (common/MacResizeCursor.h MSBDResizeGripAction): the grip's fact said, said again, cleared, or nothing.
// again: a hover inside the grip (said again at once); full: the whole test even inside the grip the last one found.
static void DMRZGripDecide(CGPoint p, UIScreen *s, BOOL again, BOOL full) {
    DMRZTaker *t = s ? DMRZGripAt(p, s, full) : nil;
    MSBDResizeFact f = { MSBD_RZ_FRAME, t ? t->pos : 0, t ? DMRZGripDirections(t) : 0, s != [UIScreen mainScreen] ? 1u : 0u, MSBD_RZ_SRC_GRIP, 0 };
    BOOL same = t && gRZOwner == t->view && DMRZGripFactStands() && MSBDResizeSamePlace(MSBDResizeUnpack(gRZSaid), f);
    switch (MSBDResizeGripAction(t != nil, same, again, CACurrentMediaTime() - gRZSaidAt, DMRZGripFactStands())) {
        case MSBD_RZ_GRIP_CLEAR: DMRZGripClear(); DMRZGripTimerSet(NO); return;
        case MSBD_RZ_GRIP_NOTHING: if (!t) { gRZGripShown = nil; DMRZGripTimerSet(NO); return; } break;
        case MSBD_RZ_GRIP_SAY: DMRZSetAgain(t->view, f, NO); break;
        case MSBD_RZ_GRIP_SAY_AGAIN: DMRZSetAgain(t->view, f, YES); break;
    }
    gRZGripShown = t;
    DMRZGripTimerSet(YES);
}
static void DMRZGripPointSet(CGPoint p, UIScreen *s) { gRZGripLast = p; gRZGripLastScreen = s; gRZGripLastBounds = s.bounds; }
// While a grip's fact stands: the last point checked in full every 0.2 s, the fact said again every 0.4 s (its lease in pointeruid). No other
// timer; none without a grip's fact.
static void DMRZGripTimerSet(BOOL on) {
    if (on == (gRZGripTimer != nil)) return;
    if (!on) { [gRZGripTimer invalidate]; gRZGripTimer = nil; return; }
    gRZGripTimer = [NSTimer timerWithTimeInterval:MSBD_RZ_GRIP_CHECK repeats:YES block:^(NSTimer *timer) {
        if (!gRZOn || !gRZGripsOn || !DMRZGripFactStands()) { gRZGripShown = nil; DMRZGripTimerSet(NO); return; }
        UIScreen *s = gRZGripLastScreen;
        if (!s || !MSBDResizeGripCheckKeeps(CGRectEqualToRect(s.bounds, gRZGripLastBounds), MSBDResizeUnpack(gRZSaid).display, CACurrentMediaTime() - gRZHoverAt)) {
            DMRZGripClear(); DMRZGripTimerSet(NO); return;
        }
        DMRZGripDecide(gRZGripLast, s, NO, YES);
    }];
    gRZGripTimer.tolerance = 0.04;
    [[NSRunLoop mainRunLoop] addTimer:gRZGripTimer forMode:NSRunLoopCommonModes];
}
// From our engines' grip drags (StatusBar.x: Aerial's corner minimum step, Zetsu's grip box, MilkyWay4's resize step), the drag's point on its
// screen: no hover comes while a button is down, so the 0.2 s check uses this point, and the end decides at the release point at once. Only a
// drag that began with a grip's fact standing (a pointer on that grip: a finger's drag of a grip changes nothing here).
static void DMRZGripDrag(CGPoint p, UIScreen *s, UIGestureRecognizerState st) {
    if (!gRZGripsOn || !s) return;
    if (st == UIGestureRecognizerStateBegan) gRZGripDragging = DMRZGripFactStands();
    if (!gRZGripDragging) return;
    DMRZGripPointSet(p, s);
    if (st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled || st == UIGestureRecognizerStateFailed) {
        gRZGripDragging = NO;
        DMRZGripDecide(p, s, NO, YES);
    }
}
static void DMRZGripHover(UIHoverGestureRecognizer *g) {
    if (!gRZOn || !gRZGripsOn) return;
#if DEBUG
    CFTimeInterval t0 = CACurrentMediaTime();
#endif
    UIView *v = g.view;
    UIWindow *w = DMRZWindowOf(v);   // (a system gestures window is a UIWindow: its own screen)
    UIScreen *s = w.screen;
    UIGestureRecognizerState st = g.state;
    if (s && (st == UIGestureRecognizerStateBegan || st == UIGestureRecognizerStateChanged)) {   // (Cancelled -- a fade, a layout -- has no point:
                                                                                                  //  the fact stays for the 0.2 s check and the fade)
        CFTimeInterval now = CACurrentMediaTime();
        gRZHoverAt = now; gRZGripDragging = NO;
        CGPoint lp = [g locationInView:v];
        if (st == UIGestureRecognizerStateBegan || now - gRZTakersAt > 0.5) {   // (the list, and each grip's frame in this window's own space)
            gRZTakers = DMRZTakersFind(); gRZTakersAt = now;
            for (DMRZTaker *t in gRZTakers) if (t->screen == s && !CGRectIsNull(t->at)) t->local = [v convertRect:t->at fromCoordinateSpace:s.coordinateSpace];
        }
        BOOL near = NO;   // (the quick no, in the window's own space: most hovers end here, no conversion at all -- cost, logic test 14)
        for (DMRZTaker *t in gRZTakers) if (t->screen == s && CGRectContainsPoint(CGRectInset(t->local, -4.0, -4.0), lp)) { near = YES; break; }
        if (!near && !DMRZGripFactStands()) { gRZGripShown = nil; DMRZGripTimerSet(NO); }
        else {
            CGPoint p = [v convertPoint:lp toCoordinateSpace:s.coordinateSpace];
            DMRZGripPointSet(p, s);
            DMRZGripDecide(p, s, YES, NO);
        }
    }
#if DEBUG
    double us = (CACurrentMediaTime() - t0) * 1e6; gRZGripN++; gRZGripUs += us; if (us > gRZGripMax) gRZGripMax = us;
#endif
}
@interface DMRZGripSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMRZGripSink
- (void)hover:(UIHoverGestureRecognizer *)g { DMRZGripHover(g); }
@end
static const void *kDMRZHoverKey = &kDMRZHoverKey;
// pointeruid's word on the pointer's fade (common/PointerFade.h): faded, the grip's fact goes (UIKit cancels the hover then too; the next hover
// decides again). Registered once, at the first switch-on.
static void DMRZGripWatchFade(void) {
    static BOOL done = NO; static int token = 0;
    if (done) return;
    done = YES;
    notify_register_dispatch(kMSBDPointerFadeNote, &token, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = 0;
        if (notify_get_state(t, &v) == NOTIFY_STATUS_OK && v == MSBDPointerFadeHidden && gRZGripsOn) { DMRZGripClear(); DMRZGripTimerSet(NO); }
    });
}
// On (the Mac pointer draws and an engine of ours has a shown window with a grip on the desktop on screen) or off: every 2 s and at once with the
// pointer's switch (DMRZFollow). The recognizers on each display's system gestures window, or none. At rest nothing is walked: while on, the
// windows' grips are looked for again only when a hover came since the last look (the next hover makes the list anyway); while off, only when
// windows exist (DMWindowWorkNeeded) -- review 1.8.9 F51b, finding 9.
static void DMRZGripsFollow(void) {
    static CFTimeInterval lookedAt = -10;
    BOOL want = gRZGripsOn;
    if (!gRZOn || DMActiveEngine() == DMEngineNone) want = NO;
    else if (!gRZGripsOn ? DMWindowWorkNeeded() : gRZHoverAt > lookedAt) {
        lookedAt = CACurrentMediaTime();
        NSArray<DMRZTaker *> *ts = DMRZTakersFind();
        want = ts.count > 0;
    } else if (!gRZGripsOn) want = NO;
    static DMRZGripSink *sink;
    if (want && !sink) sink = [DMRZGripSink new];
    NSUInteger n = 0, have = 0;
    if (want || gRZGripsOn) for (UIWindow *w in DMAllWindows()) {   // (a display that came gets its recognizer here)
        if (![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
        UIHoverGestureRecognizer *h = objc_getAssociatedObject(w, kDMRZHoverKey);
        if (want && !h) {
            h = [[DMPtrHoverRecognizer alloc] initWithTarget:sink action:@selector(hover:)];
            h.cancelsTouchesInView = NO; h.delaysTouchesBegan = NO; h.delaysTouchesEnded = NO;
            [w addGestureRecognizer:h];
            objc_setAssociatedObject(w, kDMRZHoverKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            n++;
        } else if (!want && h) {
            [w removeGestureRecognizer:h];
            objc_setAssociatedObject(w, kDMRZHoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            n++;
        }
        if (want) have++;
    }
    if (want != gRZGripsOn) {
        gRZGripsOn = want;
        if (want) { DMRZGripWatchFade(); gRZTakersAt = -10; DM_FEATURE_MARK("mac-resize-pointers-grips"); }
        else { DMRZGripClear(); DMRZGripTimerSet(NO); gRZTakers = nil; gRZGripDragging = NO; }
        DMLog([NSString stringWithFormat:@"[resize] our window engine's grips %@ (%lu system gestures window(s))", want ? @"followed: macOS's resize pointers at their corners" : @"not followed", (unsigned long)(want ? have : n)]);
    } else if (want && n) DMLog([NSString stringWithFormat:@"[resize] grips: %lu more system gestures window(s) watched (a display came)", (unsigned long)n]);
#if DEBUG
    if (gRZGripN && DMTestFlag("/tmp/msb-resizedebug")) {
        DMLog([NSString stringWithFormat:@"[resize] grips: %lu hovers, avg %.1f us, max %.0f us; %lu takers", gRZGripN, gRZGripUs / gRZGripN, gRZGripMax, (unsigned long)gRZTakers.count]);
        gRZGripN = 0; gRZGripUs = 0; gRZGripMax = 0;
    }
#endif
}
#if DEBUG
// rzinfo (debug, read-only): the grips' takers, the recognizers, the fact.
static void DMRZInfo(void) {
    NSMutableString *o = [NSMutableString stringWithFormat:@"[resize] info: on %d grips %d engine %d said 0x%llx (source %u) shown %p timer %d dragging %d; last point %@", gRZOn, gRZGripsOn, (int)DMActiveEngine(),
        gRZSaid == UINT64_MAX ? 0ULL : gRZSaid, gRZSaid == UINT64_MAX ? 0 : MSBDResizeUnpack(gRZSaid).source, gRZGripShown, gRZGripTimer != nil, gRZGripDragging, NSStringFromCGPoint(gRZGripLast)];
    for (DMRZTaker *t in DMRZTakersFind())
        [o appendFormat:@"\n  taker %@ %p kind %d pos %u at %@ (window %@ %@ level %.2f) handle %p directions %u", NSStringFromClass([t->view class]), t->view, t->kind, t->pos, NSStringFromCGRect(t->at),
            NSStringFromClass([t->win class]), NSStringFromCGRect(t->win.frame), t->view.window.windowLevel, t->handle, DMRZGripDirections(t)];
    for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"])
        [o appendFormat:@"\n  system gestures window %p on %@: our recognizer %@", w, w.screen == [UIScreen mainScreen] ? @"the iPad" : @"another display", objc_getAssociatedObject(w, kDMRZHoverKey) ? @"on" : @"none"];
    DMLog(o);
}
#endif

// ---- on / off: from the pointer bridge's 2 s check and at once after a Settings change (StatusBar.x DMPointerBridgeTick: Pointer Style and Mac
// Resize Pointers, gDMPtrResizeOn) ----
// MacPointer's word, read through a token kept for the run (MSBD_MP_STATUS, common/MacPointerStatus.h).
static uint64_t DMRZPointerStatus(void) {
    static int token = 0; uint64_t v = 0;
    if (!token && notify_register_check(MSBD_MP_STATUS, &token) != NOTIFY_STATUS_OK) { token = 0; return 0; }
    notify_get_state(token, &v);
    return v;
}
static void DMRZFollow(BOOL styleMac) {
    // (the first follow with Mac Resize Pointers on, whatever else is off -- the crash guard's piece too: whatever word an earlier SpringBoard left
    //  in notifyd goes, so pointeruid never draws it -- review 1.8.9 F51, finding 3; the switch's review, finding 1. Off: nothing said)
    static BOOL cleared = NO;
    if (!cleared && gDMPtrResizeOn) { cleared = YES; DMRZSay(0); }
    // (Mac Resize Pointers off -- Settings > Pointer, by default on iPadOS 15-17 -- or no trackpad or mouse: off, and nothing read, nothing said,
    //  nothing installed -- most iPads at rest)
    BOOL on = styleMac && gDMPtrResizeOn && gDMPointerAttached && !DMRZSkipped() && MSBDMPVerdictDraws(MSBDMPVerdict(DMRZPointerStatus()));
    if (on != gRZOn) {
        gRZOn = on;
        DMRZSay(0);   // (off: the fact goes; on: nothing left from before -- the clear above)
        if (on) DMRZInstall(); else gRZOwner = nil;
        DMLog([NSString stringWithFormat:@"[resize] macOS's resize pointers %@ (Mac Resize Pointers %@, Pointer Style %@, trackpad or mouse %@, MacPointer %@)", on ? @"on" : @"off",
            gDMPtrResizeOn ? @"on" : @"off", styleMac ? @"Mac" : @"iPadOS", gDMPointerAttached ? @"attached" : @"none", MSBDMPVerdictDraws(MSBDMPVerdict(DMRZPointerStatus())) ? @"draws" : @"does not draw"]);
        DMRZGripsFollow();   // (F51b: the engines' grips with it, at once)
        return;
    }
    if (!gRZOn) return;   // (off: nothing more -- no word, no window walked)
    if (gRZSaid) {   // (a window gone under the pointer, or taken out of its window: its fact goes)
        id o = gRZOwner;
        if (!o || ([o isKindOfClass:[UIView class]] && !((UIView *)o).window)) DMRZClear(nil);
    }
    DMRZGripsFollow();   // (F51b: an engine window with a grip came or went, a display came)
}
// ==== END SECTION: ResizeFact.h ====

// ==== SECTION: PointerShakeSB.h ====
// PointerShakeSB.h -- Shake Pointer to Locate, SpringBoard's half (1.8.9.2).
// Included into StatusBar.x right after ResizeFact.h. Watches pointer hover coordinates on each screen's _UISystemGestureWindow
// using DMPtrHoverRecognizer (prevents nothing, zero callbacks while resting) only when Shake Pointer to Locate is enabled,
// not crash-skipped, and a mouse or trackpad is attached. Normal glides run MSBDPtrShakeStep in place with zero allocations and
// zero IPC; only an actual rapid back-and-forth shake posts MSBD_SHAKE_NOTE to pointeruid and arms a one-shot 0.42 s stop check.
#include "../common/PointerShake.h"
#include "../common/PointerFade.h"

static BOOL DMPtrShakeSkipped(void) {
    static int s = -1;
    if (s < 0) s = MSBDCrashSkipped("shakePointer");
    return s != 0;
}

static BOOL gDMShakeOn = NO;
static uint64_t gDMShakeSaid = UINT64_MAX;
static uint32_t gDMShakeGen = 0;
static MSBDPtrShake gDMShakeState[2];
static BOOL gDMShakePollPending = NO;
static const void *kDMShakeHoverKey = &kDMShakeHoverKey;

static __attribute__((noinline)) void DMPtrShakeSay(uint64_t word) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (word == gDMShakeSaid) return;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_SHAKE_NOTE, &token) != NOTIFY_STATUS_OK) {
        token = NOTIFY_TOKEN_INVALID;
        return;
    }
    gDMShakeSaid = word;
    notify_set_state(token, word);
    notify_post(MSBD_SHAKE_NOTE);
}

static void DMPtrShakeArmIdlePoll(void);

static __attribute__((noinline)) void DMPtrShakePollIdle(void) {
    gDMShakePollPending = NO;
    if (!gDMShakeOn) return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL anyStillActive = NO;
    for (unsigned d = 0; d < 2; d++) {
        if (MSBDPtrShakePoll(&gDMShakeState[d], now) == MSBD_SHAKE_STOP) {
            if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == d) {
                DMPtrShakeSay(0ULL);
            }
        }
        if (gDMShakeState[d].shaking) anyStillActive = YES;
    }
    if (anyStillActive) DMPtrShakeArmIdlePoll();
}

static void DMPtrShakeArmIdlePoll(void) {
    if (gDMShakePollPending) return;
    gDMShakePollPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMPtrShakePollIdle();
    });
}

static void DMPtrShakeClearAll(void) {
    for (unsigned d = 0; d < 2; d++) MSBDPtrShakeReset(&gDMShakeState[d]);
    if (gDMShakeSaid != 0ULL && gDMShakeSaid != UINT64_MAX) DMPtrShakeSay(0ULL);
}

static void DMPtrShakeWatchFade(void) {
    static int fadeToken = NOTIFY_TOKEN_INVALID;
    if (fadeToken != NOTIFY_TOKEN_INVALID) return;
    notify_register_dispatch(kMSBDPointerFadeNote, &fadeToken, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = 0;
        notify_get_state(t, &v);
        if (v) DMPtrShakeClearAll();
    });
}

static __attribute__((noinline)) void DMPtrShakeHoverSeen(UIHoverGestureRecognizer *g) {
    if (!gDMShakeOn || !g) return;
    UIView *v = g.view;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    UIScreen *scr = w ? w.screen : nil;
    if (!v || !scr) return;
    unsigned disp = (scr != [UIScreen mainScreen]) ? 1u : 0u;
    UIGestureRecognizerState st = g.state;
    if (st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled || st == UIGestureRecognizerStateFailed) {
        if (MSBDPtrShakeCancel(&gDMShakeState[disp]) == MSBD_SHAKE_STOP) {
            if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == disp) DMPtrShakeSay(0ULL);
        }
        return;
    }
    if (st != UIGestureRecognizerStateBegan && st != UIGestureRecognizerStateChanged) return;
    CGPoint pt = [v convertPoint:[g locationInView:v] toCoordinateSpace:scr.fixedCoordinateSpace];
    CFTimeInterval now = CACurrentMediaTime();
    MSBDPtrShakeAction act = MSBDPtrShakeStep(&gDMShakeState[disp], pt.x, pt.y, now);
    if (act == MSBD_SHAKE_START || act == MSBD_SHAKE_RENEW) {
        if (!++gDMShakeGen) ++gDMShakeGen;
        DM_FEATURE_MARK("shake-pointer-to-locate");
        DMPtrShakeSay(MSBDPtrShakePack(1, disp, gDMShakeGen));
        DMPtrShakeArmIdlePoll();
    } else if (act == MSBD_SHAKE_STOP) {
        if (MSBDPtrShakeActive(gDMShakeSaid) && MSBDPtrShakeDisplay(gDMShakeSaid) == disp) DMPtrShakeSay(0ULL);
    }
}

@interface DMPtrShakeSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMPtrShakeSink
- (void)hover:(UIHoverGestureRecognizer *)g { DMPtrShakeHoverSeen(g); }
@end

static __attribute__((noinline)) void DMPtrShakeFollow(BOOL prefOn) {
    static BOOL clearedBoot = NO;
    if (!clearedBoot && prefOn) {
        clearedBoot = YES;
        DMPtrShakeSay(0ULL);
    }
    BOOL want = prefOn && gDMPointerAttached && !DMPtrShakeSkipped();
    static DMPtrShakeSink *sink;
    if (want && !sink) sink = [DMPtrShakeSink new];
    NSUInteger changedWins = 0, totalWins = 0;
    if (want || gDMShakeOn) {
        for (UIWindow *w in DMAllWindows()) {
            if (!w.screen || ![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
            UIHoverGestureRecognizer *h = objc_getAssociatedObject(w, kDMShakeHoverKey);
            if (want && !h) {
                h = [[DMPtrHoverRecognizer alloc] initWithTarget:sink action:@selector(hover:)];
                h.cancelsTouchesInView = NO;
                h.delaysTouchesBegan = NO;
                h.delaysTouchesEnded = NO;
                [w addGestureRecognizer:h];
                objc_setAssociatedObject(w, kDMShakeHoverKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                changedWins++;
            } else if (!want && h) {
                [w removeGestureRecognizer:h];
                objc_setAssociatedObject(w, kDMShakeHoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                changedWins++;
            }
            if (want) totalWins++;
        }
    }
    if (want != gDMShakeOn) {
        gDMShakeOn = want;
        for (unsigned d = 0; d < 2; d++) MSBDPtrShakeReset(&gDMShakeState[d]);
        DMPtrShakeSay(0ULL);
        if (want) DMPtrShakeWatchFade();
        DMLog([NSString stringWithFormat:@"[ptrshake] Shake Pointer to Locate %@ (%lu system gesture window(s))",
               want ? @"on" : @"off", (unsigned long)(want ? totalWins : changedWins)]);
    } else if (want && changedWins) {
        DMLog([NSString stringWithFormat:@"[ptrshake] attached recognizer to %lu new system gesture window(s)", (unsigned long)changedWins]);
    }
}

#if DEBUG
static BOOL DMPtrShakeTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"ptrshake_info"]) {
        NSUInteger attached = 0;
        for (UIWindow *w in DMAllWindows()) {
            if ([NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"] && objc_getAssociatedObject(w, kDMShakeHoverKey)) attached++;
        }
        DMLog([NSString stringWithFormat:@"[ptrshake] info: on %d skipped %d attachedWins %lu said 0x%llx shaking {%d,%d}",
               gDMShakeOn, DMPtrShakeSkipped(), (unsigned long)attached,
               gDMShakeSaid == UINT64_MAX ? 0ULL : gDMShakeSaid, gDMShakeState[0].shaking, gDMShakeState[1].shaking]);
        return YES;
    }
    if ([cmd isEqualToString:@"ptrshake_sim"] || [cmd isEqualToString:@"ptrshake_sim_ext"]) {
        unsigned disp = [cmd hasSuffix:@"_ext"] ? 1u : 0u;
        MSBDPtrShakeReset(&gDMShakeState[disp]);
        CFTimeInterval base = CACurrentMediaTime() - 0.30;
        MSBDPtrShakeAction lastAct = MSBD_SHAKE_NONE;
        for (int i = 0; i <= 36; i++) {
            double t = base + (double)i / 120.0;
            double cycle = fmod((double)i / 120.0, 0.12);
            double frac = cycle <= 0.06 ? (cycle / 0.06) : (1.0 - (cycle - 0.06) / 0.06);
            MSBDPtrShakeAction a = MSBDPtrShakeStep(&gDMShakeState[disp], 400.0 + 65.0 * frac, 300.0, t);
            if (a == MSBD_SHAKE_START || a == MSBD_SHAKE_RENEW) lastAct = a;
        }
        if (lastAct == MSBD_SHAKE_START || lastAct == MSBD_SHAKE_RENEW) {
            if (!++gDMShakeGen) ++gDMShakeGen;
            DMPtrShakeSay(MSBDPtrShakePack(1, disp, gDMShakeGen));
            DMPtrShakeArmIdlePoll();
            DMLog([NSString stringWithFormat:@"[ptrshake] simulated shake triggered on display %u (gen %u)", disp, gDMShakeGen]);
        }
        return YES;
    }
    return NO;
}
#endif
// ==== END SECTION: PointerShakeSB.h ====

// ==== SECTION: WindowAPI.h ====
// WindowAPI.h -- the window API, V1 (1.8.3 item 1): KeyPilot's bridge in this tweak, with the names, arguments and return codes its author gave it
// (wanghuangjie, KeyPilot integrations/MSBDKeyPilotBridge.inc, 4b2b247; the rules and codes: WindowAPIRule.h). Exported from MacStatusBarCore.dylib
// with default visibility (KeyPilot finds them with dlopen(RTLD_NOLOAD) / dlsym; the Makefile checks they are exported); called in SpringBoard on the
// main thread. Included at the end of StatusBar.x, where the engine's helpers are: the window goes where the Window menu puts it, by the same calls.
// What his bridge checked, against the code today: the layouts are the Window menu's (DMWindowLayout: the desktop beside a side Dock, the layouts
// kept as the Dock or the screen turns, Stage Manager's per-window layout); our own window in front (Finder) is laid out as the Window menu does it;
// Home is the user's Home with Home Minimizes Windows (every window minimized, each back with its own app, on every engine -- his bridge sent Stage
// Manager's windows away with the stage instead, and the next app opened brought them all back).
#include "WindowAPIRule.h"
#include "../common/ChoicePage.h"   // (KeyPilot's app and the Settings row's OPEN: kMSBDKeyPilotApp, kMSBDKeyPilotOpenNote)

// ---- what SpringBoard is doing ----
// Why a layout or Home must wait now (nil: it can go): what makes the Window menu unreachable, SpringBoard busy with a transition of its own, and
// whatever of ours is about to place the windows itself -- a layout asked then would be undone, or land in the frame of the shape before (review
// 1.8.3 F6): a Mac Switcher desktop sliding in, the windows coming back after a respring, a turn of the screen being applied (the other engines'
// layout notes held until the turn has placed the windows; Stage Manager settling after a turn or a transition of its own), a switcher gesture's
// transaction. (The workspace's transaction is Stage Manager's busy state as well, DMSMWorkspaceBusy.) The window keys wait the same way.
// passing (may be NULL): YES for a state that ends by itself in a moment -- a transition, a desktop sliding in, the windows coming back, a turn
// being applied -- (a title bar's double tap waits for it: TitleBarRule.h MSBDTitleTapWhen); NO for the rest.
static NSString *DMWindowAPIBusyWhyPassing(BOOL *passing) {
    if (passing) *passing = NO;
    if (DMSMHomeUILocked()) return @"locked";
    if (MSBDGuidedAccessActive()) return @"a Guided Access session";
    if (DMCoverSheetShown()) return @"the Lock Screen or Notification Center";
    if (DMSwitcherVisible()) return @"the App Switcher";
    if (gMSWOpen) return @"the Mac Switcher";
    if (DMControlCenterActive()) return @"Control Center";
    if (gOverlay) return @"a menu or question of ours";
    if (passing) *passing = YES;
    if (!DMWorkspaceIdle()) return @"a workspace transition";
    if (gMSWSwitching) return @"a Mac Switcher desktop sliding in";
    if (gRestoringWindowsFlag()) return @"the windows coming back after a respring";
    if (DMSMEngine()) {
        if (DMSMGestureLive()) return @"a switcher gesture";
        if (DMSMTurnSettling()) return @"Stage Manager settling after a turn or a transition";
    } else if (DMLayoutNotesHeld()) return @"a turn of the screen being applied";
    if (passing) *passing = NO;
    return nil;
}
static NSString *DMWindowAPIBusyWhy(void) { return DMWindowAPIBusyWhyPassing(NULL); }

static void DMWinPrevNoteNative(DMNativeWindow *w);   // (WindowKeys.h: Return to Previous Size's record, the window's frame before a tile -- while wanted)
static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to);   // (WindowKeys.h: the title bar's frame from before follows every placement of ours, P4-1)
// Our own windows (Finder, TextEdit): one of the Window menu's layouts, in the desktop above the Dock, kept for a turn (DMNativeRelayoutForTurn) --
// the Window menu's rows, the window API and the window keys.
static void DMNativeLayout(DMNativeWindow *w, NSString *name) {
#if MSBD_EXT15
    if (DM_DISPDESK && w && MSBDDisplayWinPlace(w, name)) return;   // (a window of ours on an external display: in that display's free area)
#endif
    if (w && !w.resizable) {   // (174: a window of a fixed size -- About This iPad -- takes only Center, at its own size: every other layout sizes it)
        if (!MSBDOwnWindowLayoutAllowed(0, name.UTF8String)) { DMLog([NSString stringWithFormat:@"[winapi] %@ for %@: not for a window of a fixed size", name, w.title ?: @"our window"]); return; }
        CGRect d = DMNativeDesktop(), c = w.frame;
        c.origin.x = round(CGRectGetMidX(d) - c.size.width / 2.0);
        c.origin.y = round(MAX(CGRectGetMinY(d), CGRectGetMidY(d) - c.size.height / 2.0));
        DMTitleRecordNativeTo(w, c);
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ w.frame = c; }, nil);
        return;
    }
    CGRect f = DMLayoutFrameInArea(name, DMNativeDesktop(), [UIScreen mainScreen].bounds.size);
    if (!w || CGRectIsNull(f) || CGRectIsEmpty(f)) return;
    if (MSBDWinIsTileName(name.UTF8String)) DMWinPrevNoteNative(w);
    DMTitleRecordNativeTo(w, f);   // (to Fill from elsewhere: the frame now is the way back; anywhere else: none)
    w.restoreFrame = CGRectNull;
    w.layoutName = [name isEqualToString:@"center"] ? nil : name;   // (kept for a turn: DMNativeRelayoutForTurn)
    MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ w.frame = f; }, nil);
}

// The window of ours that is in use: one on another display when that is the active one, else the iPad's.
static DMNativeWindow *DMOurWindowInUse(void) {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinActiveNow()) return MSBDDisplayWinActiveNow();
#endif
    return DMNativeActiveApp();
}

// ---- the front window at a layout: the Window menu's own ways ----
static void DMLayoutFrontWindow(NSString *name, NSString *why) {
#if MSBD_EXT15
    if (DM_EXT15 && name.length && MSBExt15KeyPlace(@[name], NO, why)) return;   // (a custom shortcut's or KeyPilot's layout, typed in a window on the iPadOS 15 TV desktop)
#endif
    DMNativeWindow *nw = DMNativeActiveApp();
#if MSBD_EXT15
    if (DM_DISPDESK) nw = MSBDDisplayWinActiveNow() ?: nw;
#endif
    DMLog([NSString stringWithFormat:@"[winapi] %@: %@ for %@", why, name, nw ? (nw.title ?: @"our window") : ([DMActiveApp() bundleIdentifier] ?: @"no app")]);
    if (nw) { DMNativeLayout(nw, name); return; }
    DMWindowLayout(name);
}

// ---- Home: the user's Home with Home Minimizes Windows, on every engine ----
static void DMWindowAPIHome(NSString *why) {
    DM_FEATURE_MARK("window-api-home");
    if (DMSMEngine()) {
        // (Stage Manager: unpinned windows of the desktop on screen are marked minimized, while pinned windows stay over the Home Screen)
        DMMinimizeNativeWindowsForHome();
        DMSMMinimizeUnpinnedForHome(why);
        return;
    }
    // (Aerial, Zetsu, MilkyWay4, no engine: unpinned windows minimized -- ours too --, then SpringBoard's Home: a full-screen app goes to the background)
    DMLog([NSString stringWithFormat:@"[winapi] %@: Home, %lu window(s) minimized", why, (unsigned long)(DMUnpinnedVisibleWindowCount() + DMNativeUnpinnedVisibleWindowCount())]);
    DMMinimizeAllForHome();
    DMMinimize();
}

// ---- V1, as KeyPilot calls it (KPWindowController.m: dlopen(RTLD_NOLOAD) + dlsym, on SpringBoard's main queue) ----
// Debug builds log each call and its answer ([winapi]).
__attribute__((visibility("default"), used)) int MSBDKeyPilotLayoutV1(const char *layout) {
    MSBDWinAPIFacts f = { .mainThread = [NSThread isMainThread] };
    NSString *busy = nil;
    if (f.mainThread && MSBDWinAPILayoutIndex(layout) >= 0) {
        busy = DMWindowAPIBusyWhy();
        f.busy = busy != nil;
        f.nativeFront = DMOurWindowInUse() != nil;
        f.engine = DMActiveEngine() != DMEngineNone || DMSMEngine();
        NSString *bundle = [DMActiveApp() bundleIdentifier];
#if MSBD_EXT15
        if (DM_EXT15 && MSBExt15KeyApp().length) bundle = MSBExt15KeyApp();   // (the window that would move is the one on the TV)
#endif
        f.activeApp = bundle.length > 0;
        f.fullScreenOnly = f.activeApp && DMAppNeedsFullScreen(bundle);
    }
    int status = MSBDWinAPILayoutStatus(layout, f);
    if (!f.mainThread) return status;   // (nothing of SpringBoard's is read off its main thread, not even to log)
    if (status != kMSBDWinAPIDispatched) {
        DMLog([NSString stringWithFormat:@"[winapi] layout %s asked for: %d%@", layout ?: "(null)", status, busy ? [NSString stringWithFormat:@" (%@)", busy] : @""]);
        return status;
    }
    DM_FEATURE_MARK("window-api-layout");
    DMLayoutFrontWindow(@(layout), @"the window API");
    return status;
}
static BOOL DMWindowAPIEnvironmentRead(long long *env);   // (below)
// Home once, whenever it is asked for (review 1.8.3 F10): KeyPilot's Cmd-H and iPadOS's own Cmd-H can both run, a press can be handed over twice.
// A second call within a second of the last, or while the last still waits, is the same Home: nothing more. SpringBoard in a transition of its own
// (iPadOS's Cmd-H Home among them) or our own Home press: it waits for its end, 0.1 s at a time for at most 2 s (WindowAPIRule.h MSBDWinAPIHomeStep),
// then the windows go and the Home comes -- at Home already, the windows only, no second Home (a Home press there would turn the Home Screen to its
// first page). Still busy after 2 s: nothing. The answer stays 0, as KeyPilot reads it.
static CFTimeInterval gWinAPIHomeAt = -100;
static BOOL gWinAPIHomeWaiting = NO;
static void DMWindowAPIMinimizeAll(NSString *why) {   // (at Home already: the unpinned windows still shown over the Home Screen go, ours too; pinned ones stay)
    DMLog([NSString stringWithFormat:@"[winapi] %@: at Home already -- %lu window(s) minimized, no second Home", why, (unsigned long)(DMUnpinnedVisibleWindowCount() + DMNativeUnpinnedVisibleWindowCount())]);
    DMMinimizeAllForHome();
}
static void DMWindowAPIHomeWhenFree(NSString *why, int tries) {
    BOOL locked = DMSMHomeUILocked() || MSBDGuidedAccessActive();   // (again at every step: the iPad may have locked while this waited, P2-6)
    BOOL busy = !locked && (!DMWorkspaceIdle() || DMHomeFromKeys() || DMHomeIsOurs() || (DMSMEngine() && DMSMGestureLive()));
    long long env = 0;
    BOOL atHome = !locked && !busy && DMWindowAPIEnvironmentRead(&env) && env == kMSBDWinEnvHome;
    int step = MSBDWinAPIHomeStep(locked, busy, atHome, tries);
    gWinAPIHomeWaiting = step == kMSBDWinHomeWait;
    if (step == kMSBDWinHomeWait) {
        if (!tries) DMLog([NSString stringWithFormat:@"[winapi] %@: SpringBoard is in a transition or a Home of its own: waiting for its end", why]);
        NSString *w = [why copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMWindowAPIHomeWhenFree(w, tries + 1); });
        return;
    }
    if (step == kMSBDWinHomeLockedNow) { DMLog([NSString stringWithFormat:@"[winapi] %@: the iPad is locked or in Guided Access now -- no Home", why]); return; }
    gWinAPIHomeAt = CACurrentMediaTime();
    if (step == kMSBDWinHomeMinimizeOnly) DMWindowAPIMinimizeAll(why);
    else if (step == kMSBDWinHomeFull) DMWindowAPIHome(why);
    else DMLog([NSString stringWithFormat:@"[winapi] %@: SpringBoard stayed busy for 2 s -- no Home", why]);
}
__attribute__((visibility("default"), used)) int MSBDKeyPilotHomeV1(void) {
    BOOL main = [NSThread isMainThread];
    int status = MSBDWinAPIHomeStatus(main, main && (DMSMHomeUILocked() || MSBDGuidedAccessActive()));
    if (!main) return status;
    if (status != kMSBDWinAPIDispatched) { DMLog([NSString stringWithFormat:@"[winapi] Home asked for: %d (locked)", status]); return status; }
    CFTimeInterval now = CACurrentMediaTime();
    if (gWinAPIHomeWaiting || MSBDWinAPIHomeAgain(now - gWinAPIHomeAt)) { DMLog([NSString stringWithFormat:@"[winapi] Home asked for again (%.2f s after the last%@): the same Home", now - gWinAPIHomeAt, gWinAPIHomeWaiting ? @", still waiting" : @""]); return status; }
    gWinAPIHomeAt = now;
    DMWindowAPIHomeWhenFree(@"the window API's Home", 0);
    return status;
}
// Where SpringBoard is, in its own word on every engine: the iPad's switcher's current unlocked environment mode (-_currentUnlockedEnvironmentMode:
// 15's one SBMainSwitcherViewController; 16-18 the iPad scene's switcher controller), else its layout state's, as Stage Manager's Home rule reads it.
// (His bridge read the layout state only, through the switcher coordinator that 15 does not have: on 15.6.1 every read was -1, also at Home.)
static BOOL DMWindowAPIEnvironmentRead(long long *env) {
    id sw = objc_getClass("SBMainSwitcherControllerCoordinator") ? DMSMHomeSwitcherController() : DMSwitcherController();
    SEL mode = NSSelectorFromString(@"_currentUnlockedEnvironmentMode");
    Method m = sw ? class_getInstanceMethod(object_getClass(sw), mode) : NULL;
    if (m && [DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(long long), NULL)]) { *env = ((long long (*)(id, SEL))objc_msgSend)(sw, mode); return YES; }
    id stage = nil;
    return DMSMHomeStateOf(DMSMHomeCurrentState(), env, &stage);
}
__attribute__((visibility("default"), used)) int MSBDKeyPilotHomeEnvironmentV1(void) {
    BOOL main = [NSThread isMainThread];
    if (!main) return MSBDWinAPIEnvironment(NO, NO, NO, 0);
    BOOL locked = DMSMHomeUILocked();
    long long env = 0;
    BOOL read = !locked && DMWindowAPIEnvironmentRead(&env);
    return MSBDWinAPIEnvironment(YES, locked, read, env);
}

// ---- KeyPilot's OPEN in Settings (Keyboard > Custom Shortcuts): when Settings cannot open its app itself, SpringBoard does -- the way every app of
// the Dock and our menus is opened (DMOpenApp; review 1.8.3 F4). Watched from the start. ----
static void DMKeyPilotOpenWatch(void) {
    static int token = 0;
    if (token) return;
    notify_register_dispatch(kMSBDKeyPilotOpenNote, &token, dispatch_get_main_queue(), ^(int t) {
        NSString *app = kMSBDKeyPilotApp;
#if DEBUG
        NSString *test = [[NSString stringWithContentsOfFile:@"/tmp/msb-kp-testapp" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (test.length) app = test;   // (the device check's stand-in, KeyboardSettings.x MSKPTestApp)
#endif
        if (!DMAppForBundle(app)) { DMLog([NSString stringWithFormat:@"[keypilot] asked to open %@, which is not installed: nothing opened", app]); return; }   // (review 1.8.3 P2-8: any process can post the note)
        DMLog([NSString stringWithFormat:@"[keypilot] Settings could not open %@ itself: opened from SpringBoard", app]);
        DMOpenApp(app);
    });
}

#if DEBUG
// The window API called as KeyPilot calls it (debug only; KPWindowController.m): MacStatusBarCore opened by its path with RTLD_NOLOAD (an image
// already loaded, never loaded anew), each function found by dlsym -- also through RTLD_DEFAULT, as its layout path asks first --, the answers
// logged ([kpapi]). kpapi_<layout> (any word: kpapi_nonsense is 2), kpapi_null (a NULL name), kpapi_hometwice (two back to back), kpapi_home (and the environment 1.5 s later, as its
// client reads it), kpapi_env, kpapi_offmain_<layout> (each of the three called off the main thread: 1, 1, -1), kpapi_syms (found or not).
static void DMWindowAPITestCall(NSString *what) {
    void *h = dlopen("/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib", RTLD_LAZY | RTLD_NOLOAD);
    int (*layout)(const char *) = h ? (int (*)(const char *))dlsym(h, "MSBDKeyPilotLayoutV1") : NULL;
    int (*home)(void) = h ? (int (*)(void))dlsym(h, "MSBDKeyPilotHomeV1") : NULL;
    int (*env)(void) = h ? (int (*)(void))dlsym(h, "MSBDKeyPilotHomeEnvironmentV1") : NULL;
    void *anyLayout = dlsym(RTLD_DEFAULT, "MSBDKeyPilotLayoutV1"), *anyHome = dlsym(RTLD_DEFAULT, "MSBDKeyPilotHomeV1"), *anyEnv = dlsym(RTLD_DEFAULT, "MSBDKeyPilotHomeEnvironmentV1");
    if ([what isEqualToString:@"syms"] || !layout || !home || !env) {
        Dl_info info = {0};
        if (layout) dladdr((void *)layout, &info);
        DMLog([NSString stringWithFormat:@"[kpapi] NOLOAD handle %@; by it: layout %p home %p environment %p; RTLD_DEFAULT: %p %p %p (%@); in %s", h ? @"found" : @"MISSING",
               layout, home, env, anyLayout, anyHome, anyEnv, (anyLayout == (void *)layout && anyHome == (void *)home && anyEnv == (void *)env) ? @"the same" : @"NOT the same", info.dli_fname ?: "?"]);
    }
    if (!layout || !home || !env) { if (h) dlclose(h); return; }
    if ([what isEqualToString:@"home"]) {
        int r = home();
        DMLog([NSString stringWithFormat:@"[kpapi] MSBDKeyPilotHomeV1() = %d", r]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[kpapi] 1.5 s later MSBDKeyPilotHomeEnvironmentV1() = %d (1 Home, 2 Switcher, 3 App)", env()]);
        });
    } else if ([what isEqualToString:@"hometwice"]) {   // (Home asked for twice back to back, as KeyPilot's Cmd-H and iPadOS's can come: one Home)
        int a = home(), b = home();
        DMLog([NSString stringWithFormat:@"[kpapi] MSBDKeyPilotHomeV1() twice: %d, %d", a, b]);
    } else if ([what isEqualToString:@"env"]) {
        DMLog([NSString stringWithFormat:@"[kpapi] MSBDKeyPilotHomeEnvironmentV1() = %d", env()]);
    } else if ([what hasPrefix:@"offmain_"]) {
        NSString *name = [what substringFromIndex:8];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            int a = layout(name.UTF8String), b = home(), c = env();
            dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[kpapi] off the main thread: layout(%@) = %d, home() = %d, environment() = %d", name, a, b, c]); });
        });
    } else if ([what isEqualToString:@"null"]) {
        DMLog([NSString stringWithFormat:@"[kpapi] MSBDKeyPilotLayoutV1(NULL) = %d", layout(NULL)]);
    } else if (![what isEqualToString:@"syms"]) {
        int r = layout(what.UTF8String);
        DMLog([NSString stringWithFormat:@"[kpapi] MSBDKeyPilotLayoutV1(\"%@\") = %d", what, r]);
    }
    dlclose(h);
}
#endif
// ==== END SECTION: WindowAPI.h ====

// ==== SECTION: WindowKeys.h ====
// WindowKeys.h -- Window Tiling Keys (Settings > Keyboard, 1.8.3 item 3; on for new installs since 1.8.7): macOS 15's fixed tiling shortcuts, the Globe key for
// the Mac's Fn (the set, the clashes and why: WindowKeysRule.h). Included at the end of StatusBar.x, after WindowAPI.h, whose ways they use: the
// Window menu's layouts for the front window, the arrangements of two and three windows, Return to Previous Size.
// Also here: Return to Previous Size's records (taken by the Window menu's layouts, StatusBar.x DMWindowLayout, and WindowAPI.h DMNativeLayout, only
// while something can go back with them: DMWinPrevWanted), the way back, Center at the window's own size, and the arrangements of two and three
// windows.
// The keys come from SpringBoard's own presses (below: Globe chords are handed to SpringBoard, never to its key commands), while the switch is on
// and a window engine of ours runs, or one of our own windows is the front one (the keys offered: told to the volume and backlight chords,
// DMWindowKeysPublish; our own windows with no engine as the Window menu and the window API lay them out, review 1.8.3 P2-9); iPadOS's own handling of the
// same keys (15's Split View for Globe-Control-Left / Right) does not run under them. Each key tells the chords it ran (common/ModifierTap.h: no
// volume step for the Globe and Control it began with). A row one of your own shortcuts lands on is yours (1.8.7, common/KeyboardChords.h: the
// press handed on to it, the row's key command left out of SpringBoard's list).
#include "WindowKeysRule.h"
#include "../common/ModifierTap.h"

// ---- Return to Previous Size: a window's frame before it was tiled (WindowKeysRule.h) ----
static char kWinPrevKey;   // (on an engine's window or one of ours: NSValue, its frame as the engine has it)
static NSMutableDictionary<NSString *, NSValue *> *gSMWinPrev;   // (Stage Manager: by window key, the whole window)
static NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gSMWinZoom;   // (Stage Manager: a title bar's Fill or Zoom, the frame from before and the Fill it was kept with, by window key: DMTitleRecordSMTo)
static BOOL DMWinTileFor(CGRect f, CGRect (^tile)(NSString *name)) {
    for (int i = 0; i < kMSBDWinTileCount; i++) if (MSBDWinNear(f, tile(@(kMSBDWinTiles[i])))) return YES;
    return NO;
}
static BOOL DMWinTiledEngine(CGRect f) { return DMWinTileFor(f, ^CGRect(NSString *n) { return DMLayoutFrame(n); }); }   // (the engine's frames: Aerial 5.x's stages)
static BOOL DMWinTiledSM(CGRect f, id stage) {
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
    return DMWinTileFor(f, ^CGRect(NSString *n) { return DMSMLayoutFrameIn(n, u, scr); });
}
static BOOL DMWinTiledNative(CGRect f) { CGRect d = DMNativeDesktop(); CGSize s = [UIScreen mainScreen].bounds.size; return DMWinTileFor(f, ^CGRect(NSString *n) { return DMLayoutFrameInArea(n, d, s); }); }
// Taken only while something can go back with them: the window keys' Globe-Control-R. With the switch off nothing is read or kept, as in 1.8.2.2
// (review 1.8.3 F7: every Window menu layout read the window's frame and stage for a record nothing could use, and Stage Manager's map grew with the
// keys of closed windows).
static BOOL DMWinPrevWanted(void) { return gWindowKeysOn || MSBDTileOn(); }   // (572: and a tiled window dragged away gets that size back;
// a title bar's Fill goes back with its own frame from before: TitleBarRule.h, regression F2)
static void DMWinPrevNoteView(UIView *v, BOOL tiledNow, CGRect now) {
    if (!DMWinPrevWanted()) return;
    if (v && MSBDWinPrevTake(tiledNow) && !CGRectIsNull(now)) objc_setAssociatedObject(v, &kWinPrevKey, [NSValue valueWithCGRect:now], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DMWinPrevNoteNative(DMNativeWindow *w) {   // (our own window, one of the Window menu's tiles: WindowAPI.h DMNativeLayout)
    if (w && DMWinPrevWanted()) DMWinPrevNoteView(w, DMWinTiledNative(w.frame), w.frame);
}
// (Stage Manager's maps hold the windows open now only: the records of closed windows go each time one is taken, read from every stage as Fit's
//  sweep reads them -- an app's key stays while a window of the app is there; a stage that cannot be read leaves the map as it is. Return to
//  Previous Size's, and the title bar's Zoom: review 1.8.3 P2-5)
static void DMSMRecordsPrune(NSMutableDictionary *map) {
    if (!map.count) return;
    NSArray *stages = DMSMRecentStages();
    if (!stages) return;
    NSMutableArray<NSString *> *present = [NSMutableArray array];
    for (id al in stages) {
        NSDictionary *m = DMSMStageItemsMap(al);
        if (!m) return;
        for (id it in m) { NSString *k = DMSMItemKey(it); if (!k.length) return; [present addObject:k]; }
    }
    for (NSString *k in [map allKeys]) {
        BOOL open = NO;
        for (NSString *w in present) if (DMSMKeyCovers(k, w)) { open = YES; break; }
        if (!open) [map removeObjectForKey:k];
    }
}
static void DMWinPrevPruneSM(void) { DMSMRecordsPrune(gSMWinPrev); }
static void DMWinPrevNoteSM(NSString *key, id stage) {
    if (!DMWinPrevWanted()) return;
    key = DMSMWindowKeyOf(key);   // (an app's key -- the front window was another app's: its newest window, as the open frames are keyed; audit 1.8.3 L3)
    NSValue *f = key ? DMSMOpenWindowFrames()[key] : nil;
    if (!f || !MSBDWinPrevTake(DMWinTiledSM(f.CGRectValue, stage))) return;
    DMWinPrevPruneSM();
    if (!gSMWinPrev) gSMWinPrev = [NSMutableDictionary dictionary];
    gSMWinPrev[key] = f;
}
// A layout of the Window menu's is about to move the active app's window (DMWindowLayout): its frame now, if it is in no tile.
static void DMWinPrevNoteActive(NSString *bundleID, NSString *smKey) {
    if (!bundleID.length || !DMWinPrevWanted()) return;
    if (DMSMEngine()) { DMWinPrevNoteSM(smKey, DMSMStageOf(smKey)); return; }
    UIView *v = DMActiveEngine() == DMEngineZetsu ? DMZetsuWindowFor(bundleID) : DMActiveEngine() == DMEngineAerial ? DMStageForBundle(bundleID) : DMFindMilkyWayWindow(bundleID);
    if (!v || v.hidden || DMStageMinimized(v) || DMWindowMinimized(v)) return;   // (full screen or away: no window to go back to)
    DMWinPrevNoteView(v, DMWinTiledEngine(v.frame), v.frame);
}
// ---- the title bar's frame from before (Fill's and Zoom's way back, TitleBarTap.h): in step with every placement of ours (TitleBarRule.h,
// review 1.8.3 P4-1) ----
// On an engine's window or one of ours (kWinZoomKey), and in gSMWinZoom by window key: @[the frame from before, the Fill frame it was kept with], in
// the frames the window's engine has (Aerial 5.x: its stage) -- and a third @YES when the window was behind the Dock then, as the user left it
// (gSMBehindDock, gBehindDock): Fill and Zoom take that mark as every place of ours does, and Back gives it back with the frame, so the window is
// behind the Dock as before, also at the next turn (1.8.7.5: Stage Manager's Back put it back lifted above the Dock, DMSMPlanFitted fitting it there).
static char kWinZoomKey;
static char kWinZoomSnapKey;
static NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gSMWinZoomSnap;
static NSArray<NSValue *> *DMTitleRecordPair(CGRect before, CGRect fill, BOOL behindDock) {
    NSArray<NSValue *> *r = @[[NSValue valueWithCGRect:before], [NSValue valueWithCGRect:fill]];
    return behindDock ? [r arrayByAddingObject:@YES] : r;
}
static BOOL DMTitleRecordIs(id r) { return [r isKindOfClass:[NSArray class]] && ([(NSArray *)r count] == 2 || [(NSArray *)r count] == 3); }
static BOOL DMTitleRecordBehind(NSArray *r) { return DMTitleRecordIs(r) && r.count == 3 && [r[2] isKindOfClass:[NSNumber class]] && [(NSNumber *)r[2] boolValue]; }
static void DMTitleRecordStoreView(UIView *V, id rec) { if (V) objc_setAssociatedObject(V, &kWinZoomKey, rec, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
static void DMTitleRecordStoreSM(NSString *smKey, id rec) {
    if (!smKey.length) return;
    if (!rec) { [gSMWinZoom removeObjectForKey:smKey]; return; }
    if (!gSMWinZoom) gSMWinZoom = [NSMutableDictionary dictionary];
    gSMWinZoom[smKey] = rec;
}
// A move or a resize by hand has ended: the frame from before is from before that move (dropped, unless a title-bar drag snaps straight back onto
// the very Fill / Zoom target it held: DMTitleRecordSnapSettled...).
static void DMTitleRecordMovedView(UIView *v) {
    if (!v) return;
    NSArray<NSValue *> *had = MSBDTitleKeepsFrames(gTitleDoubleTap) ? objc_getAssociatedObject(v, &kWinZoomKey) : nil;
    objc_setAssociatedObject(v, &kWinZoomSnapKey, DMTitleRecordIs(had) ? had : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(v, &kWinZoomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static BOOL DMTitleRecordSMAny(void) { return gSMWinZoom.count > 0; }
static void DMTitleRecordMovedSM(NSString *key) {
    key = DMSMWindowKeyOf(key);
    if (!key.length) return;
    NSArray<NSValue *> *had = (MSBDTitleKeepsFrames(gTitleDoubleTap) && gSMWinZoom.count) ? gSMWinZoom[key] : nil;
    if (DMTitleRecordIs(had)) { if (!gSMWinZoomSnap) gSMWinZoomSnap = [NSMutableDictionary dictionary]; gSMWinZoomSnap[key] = had; }
    else [gSMWinZoomSnap removeObjectForKey:key];
    if (gSMWinZoom.count) [gSMWinZoom removeObjectForKey:key];
}
static void DMTitleRecordSnapSettledView(UIView *v, CGRect finalFrame) {
    if (!v) return;
    NSArray<NSValue *> *had = objc_getAssociatedObject(v, &kWinZoomSnapKey);
    objc_setAssociatedObject(v, &kWinZoomSnapKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (MSBDTitleRecordKeepAfterSnap(MSBDTitleKeepsFrames(gTitleDoubleTap), DMTitleRecordIs(had), DMTitleRecordIs(had) && MSBDWinNear(finalFrame, had[1].CGRectValue)))
        DMTitleRecordStoreView(v, had);
}
static void DMTitleRecordSnapSettledSM(NSString *smKey, CGRect finalWindowFrame) {
    smKey = DMSMWindowKeyOf(smKey);
    if (!smKey.length || !gSMWinZoomSnap.count) return;
    NSArray<NSValue *> *had = gSMWinZoomSnap[smKey];
    [gSMWinZoomSnap removeObjectForKey:smKey];
    if (MSBDTitleRecordKeepAfterSnap(MSBDTitleKeepsFrames(gTitleDoubleTap), DMTitleRecordIs(had), DMTitleRecordIs(had) && MSBDWinNear(finalWindowFrame, had[1].CGRectValue)))
        DMTitleRecordStoreSM(smKey, had);
}
static void DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame) {
    if (!v) return;
    NSArray<NSValue *> *had = objc_getAssociatedObject(v, &kWinZoomKey);
    if (!MSBDTitleRecordFollowsDesktop(MSBDTitleKeepsFrames(gTitleDoubleTap), DMTitleRecordIs(had), DMTitleRecordIs(had) && MSBDWinNear(wasFrame, had[1].CGRectValue), !CGRectIsNull(newFrame) && !CGRectIsEmpty(newFrame))) return;
    DMTitleRecordStoreView(v, DMTitleRecordPair(had[0].CGRectValue, newFrame, DMTitleRecordBehind(had)));
}
static void DMTitleRecordFollowDesktopSM(NSString *smKey, CGRect wasFrame, CGRect newFrame) {
    smKey = DMSMWindowKeyOf(smKey);
    if (!smKey.length || !gSMWinZoom.count) return;
    NSArray<NSValue *> *had = gSMWinZoom[smKey];
    if (!MSBDTitleRecordFollowsDesktop(MSBDTitleKeepsFrames(gTitleDoubleTap), DMTitleRecordIs(had), DMTitleRecordIs(had) && MSBDWinNear(wasFrame, had[1].CGRectValue), !CGRectIsNull(newFrame) && !CGRectIsEmpty(newFrame))) return;
    DMTitleRecordStoreSM(smKey, DMTitleRecordPair(had[0].CGRectValue, newFrame, DMTitleRecordBehind(had)));
}
static void DMTitleRecordFollowDesktopSMLayouts(NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSValue *> *wasFrames, id stage) {
    if (!layouts.count || !gSMWinZoom.count || !MSBDTitleKeepsFrames(gTitleDoubleTap)) return;
    if (!stage) stage = DMSMWorkingStage();
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
    CGRect newFill = DMSMLayoutFrameIn(@"fill", u, scr);
    for (NSString *k in layouts) {
        if (![layouts[k] isEqualToString:@"fill"]) continue;
        NSValue *wf = wasFrames[k];
        if (wf) DMTitleRecordFollowDesktopSM(k, wf.CGRectValue, newFill);
    }
}
// A placement of ours is about to move this window from now to `to`; fill: the Fill frame where it is (the title bar's own Zoom: the zoomed frame,
// the one its record is kept with -- TitleBarRule.h, 1.8.4.1 item 1). (A setting that keeps no frames: dropped, and nothing read -- every placement
// of ours passes here.) Placed again at the very frame its record was kept with, while it is there (Center on a zoomed window): kept.
// behindDock: the window is behind the Dock now, as the user left it (kept with a record taken now).
static void DMTitleRecordView(UIView *v, CGRect now, CGRect to, CGRect fill, BOOL behindDock) {
    if (!v) return;
    NSArray<NSValue *> *had = objc_getAssociatedObject(v, &kWinZoomKey);
    BOOL stays = DMTitleRecordIs(had) && MSBDWinNear(to, had[1].CGRectValue) && MSBDWinNear(now, had[1].CGRectValue);
    int r = (CGRectIsNull(fill) || CGRectIsNull(to)) ? kMSBDTitleRecordDrop
          : MSBDTitleRecordOnPlaceAt(MSBDTitleKeepsFrames(gTitleDoubleTap), MSBDWinNear(to, fill), MSBDWinNear(now, fill), stays);
    if (r == kMSBDTitleRecordTake) objc_setAssociatedObject(v, &kWinZoomKey, DMTitleRecordPair(now, fill, behindDock), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    else if (r == kMSBDTitleRecordDrop) DMTitleRecordMovedView(v);
}
// (every placement of ours also takes the window's behind-the-Dock mark, as Stage Manager's places do -- StatusBar.x gBehindDock, 1.8.7.5 --, after its
//  record has kept it; the green light's way back to where the window was is the user's place: the mark stays. With no place of its own kept -- App
//  Window Sizes' forget took it while the window was open, 1.8.8 -- the way back puts it where a new window opens, a place of ours: taken, review R1)
static void DMTitleRecordEngineTo(UIView *v, CGRect to) {   // (Aerial, Zetsu, MilkyWay4: the engine's frames)
    if (!v) return;
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) DMTitleRecordMovedView(v);
    else DMTitleRecordView(v, v.frame, to, DMLayoutFrame(@"fill"), DMBehindDockHas(DMStageBundle(v)));
    if (!gPreferRememberedFrame) DMBehindDockPlacedByUs(v, @"placed by a layout or a place of ours");
    if (gPreferRememberedFrame && !gLastWindowFrames[DMStageBundle(v)]) DMBehindDockPlacedByUs(v, @"the green light's way back with no place of its own kept (App Window Sizes)");
}
static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to) {   // (our own windows: their Fill in the desktop above the Dock)
    if (!w) return;
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) { DMTitleRecordMovedView(w); return; }
    DMTitleRecordView(w, w.frame, to, DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size), NO);
}
// (Stage Manager: the whole window, title bar included. fill: the stage's Fill, or -- the title bar's own Zoom -- the zoomed frame, as above;
//  CGRectNull: the stage's Fill)
static void DMTitleRecordSMAt(NSString *key, id stage, CGRect to, CGRect fill) {
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) { DMTitleRecordMovedSM(key); return; }
    key = DMSMWindowKeyOf(key);
    if (!key.length) return;
    NSValue *now = DMSMOpenWindowFrames()[key];
    if (!stage) stage = DMSMStageOf(key);
    if (CGRectIsNull(fill)) { CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr); fill = DMSMLayoutFrameIn(@"fill", u, scr); }
    NSArray<NSValue *> *had = gSMWinZoom[key];
    BOOL stays = now && DMTitleRecordIs(had) && MSBDWinNear(to, had[1].CGRectValue) && MSBDWinNear(now.CGRectValue, had[1].CGRectValue);
    int r = (!now || CGRectIsNull(to) || CGRectIsNull(fill)) ? kMSBDTitleRecordDrop
          : MSBDTitleRecordOnPlaceAt(YES, MSBDWinNear(to, fill), MSBDWinNear(now.CGRectValue, fill), stays);
    if (r == kMSBDTitleRecordDrop) { [gSMWinZoom removeObjectForKey:key]; return; }
    if (r != kMSBDTitleRecordTake) return;
    DMSMRecordsPrune(gSMWinZoom);
    if (!gSMWinZoom) gSMWinZoom = [NSMutableDictionary dictionary];
    gSMWinZoom[key] = DMTitleRecordPair(now.CGRectValue, fill, DMSMKeySetHas(gSMBehindDock, key));   // (behind the Dock then: Back gives the mark back)
}
static void DMTitleRecordSMTo(NSString *key, id stage, CGRect to) { DMTitleRecordSMAt(key, stage, to, CGRectNull); }   // (every placement of ours: the stage's Fill)
// Stage Manager: a plan of layouts (key -> layout name) or places (key -> frame) about to be applied in a stage, each window as above.
static void DMTitleRecordSMPlan(NSDictionary *plan, id stage) {
    if (!plan.count || (!MSBDTitleKeepsFrames(gTitleDoubleTap) && !gSMWinZoom.count)) return;
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
    for (NSString *k in plan) {
        id v = plan[k];
        CGRect to = [v isKindOfClass:[NSValue class]] ? [v CGRectValue] : ([v isKindOfClass:[NSString class]] ? DMSMLayoutFrameIn(v, u, scr) : CGRectNull);
        DMTitleRecordSMTo(k, stage, to);
    }
}
// At a double tap: the frame from before, while it holds (MSBDTitleRecordHolds: the window still at the Fill frame it was kept with), else nil --
// and dropped.
static NSValue *DMTitleRecordHeldView(UIView *v, CGRect now, NSString *who) {
    NSArray<NSValue *> *rec = objc_getAssociatedObject(v, &kWinZoomKey);
    if (!DMTitleRecordIs(rec)) rec = nil;
    if (MSBDTitleRecordHolds(rec != nil, rec && MSBDWinNear(now, rec[1].CGRectValue))) return rec[0];
    if (rec) {
        objc_setAssociatedObject(v, &kWinZoomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[titlebar] %@: its frame from before (%@) was kept at Fill %@, it is at %@ now: dropped", who, NSStringFromCGRect(rec[0].CGRectValue), NSStringFromCGRect(rec[1].CGRectValue), NSStringFromCGRect(now)]);
    }
    return nil;
}
static NSValue *DMTitleRecordHeldSM(NSString *key, CGRect now) {
    NSArray<NSValue *> *rec = key ? gSMWinZoom[key] : nil;
    if (!DMTitleRecordIs(rec)) rec = nil;
    if (MSBDTitleRecordHolds(rec != nil, rec && MSBDWinNear(now, rec[1].CGRectValue))) return rec[0];
    if (key && gSMWinZoom[key]) {
        [gSMWinZoom removeObjectForKey:key];
        if (rec) DMLog([NSString stringWithFormat:@"[titlebar] %@: its frame from before (%@) was kept at Fill %@, it is at %@ now: dropped", DMSMKeyText(key), NSStringFromCGRect(rec[0].CGRectValue), NSStringFromCGRect(rec[1].CGRectValue), NSStringFromCGRect(now)]);
    }
    return nil;
}
// The record a double tap's Back goes with (read before Back drops it): was the window behind the Dock when it was taken?
static BOOL DMTitleRecordBehindView(UIView *v) { return v && DMTitleRecordBehind(objc_getAssociatedObject(v, &kWinZoomKey)); }
static BOOL DMTitleRecordBehindSM(NSString *key) { return key.length && DMTitleRecordBehind(gSMWinZoom[key]); }

// ---- a window let go in a place at the screen's edge, or dragged out of a tile (FB05 part B: MSBDWindowState.x MSBDTileDrag, DMSMTitleBar -dm_pan:) ----
// The records as the Window menu's layouts take them, but from before the drag: the window is under the finger by now, and Return to Previous Size and
// the title bar's Back go to where it stood. before, to: its engine's frames (ours: in our windows' layer; Stage Manager: the whole window).
static void DMTileNote(UIView *v, CGRect before, CGRect to) {
    BOOL ours = [v isKindOfClass:[DMNativeWindow class]];
    if (!v || CGRectIsNull(before)) return;
    DMWinPrevNoteView(v, ours ? DMWinTiledNative(before) : DMWinTiledEngine(before), before);
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) DMTitleRecordMovedView(v);
    else DMTitleRecordView(v, before, to, ours ? DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size) : DMLayoutFrame(@"fill"), !ours && DMBehindDockHas(DMStageBundle(v)));
    if (!ours) DMBehindDockPlacedByUs(v, @"let go in a place at the screen's edge");
}
static void DMTileNoteSM(NSString *key, id stage, CGRect before, CGRect to) {
    key = DMSMWindowKeyOf(key);
    if (!key.length || CGRectIsNull(before)) return;
    if (DMWinPrevWanted() && MSBDWinPrevTake(DMWinTiledSM(before, stage))) {
        DMWinPrevPruneSM();
        if (!gSMWinPrev) gSMWinPrev = [NSMutableDictionary dictionary];
        gSMWinPrev[key] = [NSValue valueWithCGRect:before];
    }
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr), fill = DMSMLayoutFrameIn(@"fill", u, scr);
    if (MSBDTitleKeepsFrames(gTitleDoubleTap) && MSBDWinNear(to, fill) && !MSBDWinNear(before, fill)) { DMSMRecordsPrune(gSMWinZoom); DMTitleRecordStoreSM(key, DMTitleRecordPair(before, fill, DMSMKeySetHas(gSMBehindDock, key))); }
    else DMTitleRecordMovedSM(key);
}
// Dragged out of its tile: the frame it had before it was tiled, once (the record goes with it, as Return to Previous Size takes it). CGRectNull: the
// window was in no tile, or nothing is known of the time before.
static CGRect DMTileWasBefore(UIView *v, CGRect before) {
    NSValue *rec = v ? objc_getAssociatedObject(v, &kWinPrevKey) : nil;
    BOOL tiled = rec && !CGRectIsNull(before) && ([v isKindOfClass:[DMNativeWindow class]] ? DMWinTiledNative(before) : DMWinTiledEngine(before));
    if (!rec || !tiled) return CGRectNull;
    objc_setAssociatedObject(v, &kWinPrevKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return rec.CGRectValue;
}
static CGRect DMTileWasBeforeSM(NSString *key, id stage, CGRect before) {
    key = DMSMWindowKeyOf(key);
    NSValue *rec = key.length ? gSMWinPrev[key] : nil;
    if (!rec || CGRectIsNull(before) || !DMWinTiledSM(before, stage)) return CGRectNull;
    [gSMWinPrev removeObjectForKey:key];
    return rec.CGRectValue;
}

// ---- Return to Previous Size: the front window back to its frame before it was tiled ----
static void DMWindowBackFromTile(NSString *why) {
    DMNativeWindow *nw = DMNativeActiveApp();
    if (nw) {
        NSValue *rec = objc_getAssociatedObject(nw, &kWinPrevKey);
        int act = MSBDWinPrevOnReturn(DMWinTiledNative(nw.frame), rec != nil);
        if (act != kMSBDWinPrevNothing) objc_setAssociatedObject(nw, &kWinPrevKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (act != kMSBDWinPrevBack) { DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ has no size from before a tile to go back to", why, nw.title ?: @"our window"]); return; }
        nw.restoreFrame = CGRectNull; nw.layoutName = nil;
        CGRect f = MSBDWinPrevBackFrame(rec.CGRectValue, DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size), nw.minSize);   // (inside today's desktop, audit 1.8.3 M5)
        DMTitleRecordNativeTo(nw, f);   // (a placement of ours: the title bar's frame from before follows it, P4-1)
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ nw.frame = f; }, nil);
        return;
    }
    NSString *bundleID = [DMActiveApp() bundleIdentifier];
    if (!bundleID.length) return;
    if (DMSMEngine()) {
        NSString *key = DMSMFrontWindowKey();
        if (![DMSMKeyBundle(key) isEqualToString:bundleID]) key = bundleID;
        key = DMSMWindowKeyOf(key);   // (the app's key: its newest window -- the open frames and the records are by window key; audit 1.8.3 L3)
        id stage = DMSMStageOf(key);
        NSValue *now = DMSMOpenWindowFrames()[key], *rec = gSMWinPrev[key];
        int act = MSBDWinPrevOnReturn(now && DMWinTiledSM(now.CGRectValue, stage), rec != nil);
        if (act != kMSBDWinPrevNothing) [gSMWinPrev removeObjectForKey:key];
        if (act != kMSBDWinPrevBack) { DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ has no size from before a tile to go back to", why, DMSMKeyText(key)]); return; }
        CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
        CGRect f = MSBDWinPrevBackFrame(rec.CGRectValue, DMSMLayoutFrameIn(@"fill", u, scr), CGSizeZero);   // (inside today's stage area -- Stage Manager keeps its own minimum --, audit 1.8.3 M5)
        DMTitleRecordSMTo(key, stage, f);   // (as above)
        BOOL ok = DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:f]}, stage);
        if (ok) DMSMFitLetGo(key);   // (placed by the user: no longer one of Fit to Window's tiles, as below)
        DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ back to %@ (%@)", why, DMSMKeyText(key), NSStringFromCGRect(f), ok ? @"done" : @"not in the stage"]);
        return;
    }
    UIView *v = DMActiveEngine() == DMEngineZetsu ? DMZetsuWindowFor(bundleID) : DMActiveEngine() == DMEngineAerial ? DMStageForBundle(bundleID) : DMFindMilkyWayWindow(bundleID);
    if (!v || v.hidden || DMStageMinimized(v) || DMWindowMinimized(v)) return;
    NSValue *rec = objc_getAssociatedObject(v, &kWinPrevKey);
    int act = MSBDWinPrevOnReturn(DMWinTiledEngine(v.frame), rec != nil);
    if (act != kMSBDWinPrevNothing) objc_setAssociatedObject(v, &kWinPrevKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (act != kMSBDWinPrevBack) { DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ has no size from before a tile to go back to", why, bundleID]); return; }
    CGRect f = MSBDWinPrevBackFrame(rec.CGRectValue, DMLayoutFrame(@"fill"), DMEngineWindowMin());   // (inside today's desktop, audit 1.8.3 M5)
    DMFitGroupForget(bundleID);   // (placed by the user: no longer one of Fit to Window's tiles, as a layout of its own)
    DMTitleRecordEngineTo(v, f);   // (as above)
    DMAerialMoveStage(v, f, nil);
    if (DMActiveEngine() == DMEngineAerial && gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(v, f, CACurrentMediaTime() + 1.5);   // (as a Window menu layout)
    DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ back to %@", why, bundleID, NSStringFromCGRect(f)]);
}

// ---- Center (Globe-Control-C, as macOS 15's): the front window at its own size, in the middle of the desktop (WindowKeysRule.h
// MSBDWinCenterKeepingSize). No tile: no record. The Window menu's Center and the window API's "center" stay the middle place at its size. ----
static void DMCenterFrontWindow(NSString *why) {
    DMNativeWindow *nw = DMNativeActiveApp();
    if (nw) {
        CGRect f = MSBDWinCenterKeepingSize(nw.frame, DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size));
        if (CGRectIsNull(f)) return;
        nw.restoreFrame = CGRectNull; nw.layoutName = nil;   // (in no layout now: a turn leaves it where it is, as a window moved by hand)
        DMTitleRecordNativeTo(nw, f);   // (a placement of ours: the title bar's frame from before follows it, P4-1)
        DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ centred at its size, %@", why, nw.title ?: @"our window", NSStringFromCGRect(f)]);
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ nw.frame = f; }, nil);
        return;
    }
    NSString *bundleID = [DMActiveApp() bundleIdentifier];
    if (!bundleID.length) return;
    if (DMSMEngine()) {
        NSString *key = DMSMFrontWindowKey();
        if (![DMSMKeyBundle(key) isEqualToString:bundleID]) key = bundleID;
        key = DMSMWindowKeyOf(key);   // (as above: Center found "no window" for an app's key, audit 1.8.3 L3)
        id stage = DMSMStageOf(key), attrs = nil;
        NSValue *now = DMSMOpenWindowFrames()[key];
        if (!now || !DMSMItemFor(stage, key, &attrs) || !attrs || DMSMAttrsFullScreen(attrs)) { DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ has no window to centre (full screen or away)", why, DMSMKeyText(key)]); return; }
        CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
        CGRect f = MSBDWinCenterKeepingSize(now.CGRectValue, DMSMLayoutFrameIn(@"fill", u, scr));
        if (CGRectIsNull(f)) return;
        for (NSString *k in [gSMTurnPlaced allKeys]) if (DMSMKeyCovers(key, k)) [gSMTurnPlaced removeObjectForKey:k];   // (placed now, as a layout)
        DMTitleRecordSMTo(key, stage, f);   // (as above)
        BOOL ok = DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:f]}, stage);
        if (ok) DMSMFitLetGo(key);   // (placed by the user: no longer one of Fit to Window's tiles, as below)
        DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ centred at its size, %@ (%@)", why, DMSMKeyText(key), NSStringFromCGRect(f), ok ? @"done" : @"not in the stage"]);
        return;
    }
    UIView *v = DMActiveEngine() == DMEngineZetsu ? DMZetsuWindowFor(bundleID) : DMActiveEngine() == DMEngineAerial ? DMStageForBundle(bundleID) : DMFindMilkyWayWindow(bundleID);
    if (!v || v.hidden || DMStageMinimized(v) || DMWindowMinimized(v)) { DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ has no window to centre (full screen or away)", why, bundleID]); return; }
    CGRect f = MSBDWinCenterKeepingSize(v.frame, DMLayoutFrame(@"fill"));   // (the engine's frames: Aerial 5.x's stage in its Fill stage is the window in its Fill)
    if (CGRectIsNull(f)) return;
    objc_setAssociatedObject(v, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (placed now, as a layout)
    DMFitGroupForget(bundleID);   // (placed by the user: no longer one of Fit to Window's tiles, as a layout of its own)
    DMTitleRecordEngineTo(v, f);   // (as above)
    DMAerialMoveStage(v, f, nil);
    if (DMActiveEngine() == DMEngineAerial && gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(v, f, CACurrentMediaTime() + 1.5);   // (as a Window menu layout)
    DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ centred at its size, %@", why, bundleID, NSStringFromCGRect(f)]);
}

// ---- the arrangements: the front window and the windows behind it, each to its tile (Globe-Control-Shift / Option-Shift arrows) ----
// The front window and the next windows on the desktop, newest first, each to its tile; fewer windows than tiles: the ones there are. Stage Manager:
// one request for all of them (as Fit to Window's tiles: one stage transition). The other engines: the front window as a layout of the Window menu's
// (also from full screen), the others moved as Swap does. Our own window in front: only it (the engines' windows are not ours to arrange with it).
static void DMArrangeWindows(const char *const *slots, int count, NSString *why) {
    if (count < 1 || !slots[0]) return;
    if (count < 2 || DMNativeActiveApp()) { DMLayoutFrontWindow(@(slots[0]), why); return; }
    NSString *front = [DMActiveApp() bundleIdentifier];
    if (!front.length) return;
    if (DMSMEngine()) {
        NSString *frontKey = DMSMFrontWindowKey();
        if (![DMSMKeyBundle(frontKey) isEqualToString:front]) frontKey = front;
        frontKey = DMSMWindowKeyOf(frontKey);   // (as above, audit 1.8.3 L3)
        id stage = DMSMStageOf(frontKey);
        NSDictionary *map = DMSMStageItemsMap(stage);
        NSSet *onScreen = [NSSet setWithArray:DMSMWindowKeys()];
        NSMutableArray *items = [NSMutableArray array];
        // (the windows behind: other apps' only -- every window of the front app is left out, as the other engines leave it out below, where an app
        //  has one window; two Safari windows and Notes: Safari next to Notes on every engine. Audit 1.8.3 L4: here only the front window was)
        for (id it in map) { NSString *k = DMSMItemKey(it); if (k && [onScreen containsObject:k] && ![DMSMKeyBundle(k) isEqualToString:front] && !DMSMAttrsFullScreen(map[it])) [items addObject:it]; }
        [items sortUsingComparator:^NSComparisonResult(id a, id b) {   // (newest first: the window behind the front one first)
            long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
            return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
        }];
        NSMutableArray<NSString *> *keys = [NSMutableArray arrayWithObject:frontKey];
        for (id it in items) { NSString *k = DMSMItemKey(it); if (k && (int)keys.count < count) [keys addObject:k]; }
        NSMutableDictionary<NSString *, NSString *> *plan = [NSMutableDictionary dictionary];
        for (NSUInteger i = 0; i < keys.count; i++) {
            if (!slots[i]) continue;
            DMWinPrevNoteSM(keys[i], stage);
            for (NSString *k in [gSMTurnPlaced allKeys]) if (DMSMKeyCovers(keys[i], k)) [gSMTurnPlaced removeObjectForKey:k];   // (a layout now, as DMWindowLayout's)
            plan[keys[i]] = @(slots[i]);
        }
        DMTitleRecordSMPlan(plan, stage);   // (each a placement of ours: the title bar's frame from before follows it, P4-1)
        BOOL ok = DMSMApplyLayoutsIn(plan, stage);
        if (ok) for (NSString *k in plan) DMSMFitLetGo(k);   // (each placed by a layout of its own: out of Fit to Window's tiles, as below)
        DMLog([NSString stringWithFormat:@"[winkeys] %@: %@ (%@)", why, plan, ok ? @"done" : @"not in the stage"]);
        return;
    }
    DMLayoutFrontWindow(@(slots[0]), why);
    NSMutableArray<UIView *> *behind = [NSMutableArray array];   // (front first)
    for (UIView *s in [DMAerialStages() reverseObjectEnumerator]) {
        NSString *b = DMStageBundle(s);
        if (s.hidden || DMStageMinimized(s) || DMWindowMinimized(s) || !b.length || [b isEqualToString:front]) continue;
        if ([objc_getAssociatedObject(s, kStageClosingKey) boolValue]) continue;
        [behind addObject:s];
    }
    gMoveKeepsOrder = YES;   // (the front window stays in front)
    NSMutableArray *done = [NSMutableArray array];
    for (NSUInteger i = 0; i < behind.count && (int)i + 1 < count; i++) {
        UIView *s = behind[i];
        NSString *slot = slots[i + 1] ? @(slots[i + 1]) : nil;
        CGRect f = slot ? DMLayoutFrame(slot) : CGRectNull;
        if (CGRectIsNull(f)) continue;
        DMWinPrevNoteView(s, DMWinTiledEngine(s.frame), s.frame);
        objc_setAssociatedObject(s, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a layout now, as DMWindowLayout's)
        DMFitGroupForget(DMStageBundle(s));   // (placed by a layout of its own: out of Fit to Window's tiles, as the front one)
        DMTitleRecordEngineTo(s, f);   // (as above; the front one through DMWindowLayout)
        DMAerialMoveStage(s, f, nil);
        if (DMActiveEngine() == DMEngineAerial && gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(s, f, CACurrentMediaTime() + 1.5);
        [done addObject:[NSString stringWithFormat:@"%@ %@", DMStageBundle(s), slot]];
    }
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[winkeys] %@: the windows behind %@ -> %@", why, front, done.count ? [done componentsJoinedByString:@", "] : @"none"]);
}


// How the keys reach SpringBoard (read on the M1, 15.6.1, with the keys_ tool's HID events):
//  - With an app in front the keyboard is the app's: backboardd hands SpringBoard only the keys its registered key commands name (as the Mac
//    Switcher's Control-arrows, MacSwitcher.h DMMSWKeysRefresh) and iPadOS's own system shortcuts. Globe-Control-Left, -Right and -Down came to
//    SpringBoard (iPadOS 15's own); Globe-Control-F, -C, -R and the Shift arrows went to the app. So our fifteen are key commands of
//    SpringBoard's own (-[SpringBoard keyCommands]), registered with backboardd again whenever the keys are offered or taken back.
//  - In SpringBoard they come as presses (-[SpringBoard pressesBegan:withEvent:], as VolumeGlobe reads its chords): a key command of SpringBoard's
//    with the Globe key never ran (5269ef7), Globe-Control-Left came as a press of key 0x50 with modifiers 0x840000. Each press is read as macOS
//    reads its shortcuts: the arrows by their place, F, C and R by the letter the keyboard layout types (WindowKeysRule.h MSBDWinKeyFor). A key
//    command that does run (another iPadOS) runs the same row, once.
// A press that is one of ours runs its row and is not handed on, so iPadOS's own handling of the same keys (15's Split View tiles for
// Globe-Control-Left / Right) does not run under it -- unless the row can't act now, then it is handed on (audit 1.8.3 L2); presses that came
// with it and are none of ours are handed on without it (review 1.8.3 F1: the
// whole set went on, ours too). Offered while the switch is on and a window engine of ours runs, or our own window is in front (P2-9). One press may come twice (VolumeGlobe.x: with an
// app in front): once.
static void (*o_WinKeysPressesBegan)(id, SEL, NSSet *, UIPressesEvent *);
static NSArray *(*o_WinKeysKeyCommands)(id, SEL);
static NSArray<UIKeyCommand *> *gWinKeyCmds;   // (one per row, kMSBDWinKeyRows' order)
static BOOL DMCSRecording(void);   // (CustomShortcuts.h: Settings records a shortcut -- the keys are Settings' then: no row runs, no key command of ours)
static BOOL DMWinKeysWanted(void) { return gWindowKeysOn && (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMOurWindowInUse() != nil); }
// A row's action, unless SpringBoard is busy (WindowAPI.h: as the window API waits). Once per key: the same row asked again within 0.15 s is the
// same key, reported both as a key command and as a press. YES: the key is ours -- it acted, or it is that same key again; NO: it can't act now
// (the switch off, SpringBoard busy -- the App Switcher, Control Center, one of our menus --, no engine of ours and none of our own windows in
// front), so a press goes on to whoever else wants it: iPadOS 15's own Split View keys among them (audit 1.8.3 L2: swallowed, it did nothing).
static BOOL DMWinKeyRun(size_t i) {
    if (i >= kMSBDWinKeyRowCount || !gWindowKeysOn) return NO;
    MSBDWinKeyAction a = kMSBDWinKeyRows[i].act;
    NSString *title = @(a.title);
    notify_post(kMSBDModTapUsedNote);   // (the Globe and Control it began with are no volume or backlight tap)
    NSString *busy = DMWindowAPIBusyWhy();
    if (busy) { DMLog([NSString stringWithFormat:@"[winkeys] %@: not now (%@): the key goes on", title, busy]); return NO; }
    if (!DMOurWindowInUse() && !(DMActiveEngine() != DMEngineNone || DMSMEngine())) return NO;   // (a Finder window on a display too: with no window of ours in use on the iPad its keys did nothing, 653)
    static size_t lastRow = (size_t)-1;
    static CFTimeInterval lastAt = -100;
    CFTimeInterval at = CACurrentMediaTime();
    if (i == lastRow && at - lastAt < 0.15) return YES;
    lastRow = i; lastAt = at;
    DM_FEATURE_MARK("window-tiling-keys");
#if MSBD_EXT15
    if (DM_EXT15) {   // (a window on the iPadOS 15 TV desktop has the keyboard: the key is about that window, on the TV)
        NSMutableArray<NSString *> *slots = [NSMutableArray array];
        if (a.kind == kMSBDWinKeyActCenter) [slots addObject:@"center"];
        else for (int s = 0; s < a.count && s < 3; s++) if (a.slots[s]) [slots addObject:@(a.slots[s])];
        if (MSBExt15KeyPlace(slots, a.kind == kMSBDWinKeyActPrevious, title)) return YES;
    }
    if (DM_DISPDESK && MSBDDisplayWinActiveNow()) {   // (a window of ours is the active one on an external display: the key is about that window, never an app's)
        NSString *slot = a.kind == kMSBDWinKeyActCenter ? @"center" : a.kind == kMSBDWinKeyActPrevious ? @"previous" : (a.kind == kMSBDWinKeyActLayout || a.kind == kMSBDWinKeyActArrange) && a.slots[0] ? @(a.slots[0]) : nil;
        if (slot) DMNativeLayout(MSBDDisplayWinActiveNow(), slot);
        return YES;
    }
#endif
    switch (a.kind) {
        case kMSBDWinKeyActLayout: DMLayoutFrontWindow(@(a.slots[0]), title); break;
        case kMSBDWinKeyActCenter: DMCenterFrontWindow(title); break;
        case kMSBDWinKeyActArrange: DMArrangeWindows(a.slots, a.count, title); break;
        case kMSBDWinKeyActPrevious: DMWindowBackFromTile(title); break;
        default: break;
    }
    return YES;
}
static void DMWinKeysPressesBegan(id self, SEL _cmd, NSSet<UIPress *> *presses, UIPressesEvent *event) {
    if (presses.count && DMWinKeysWanted()) {
        static NSTimeInterval lastTime = -1;
        static long lastCode = -1;
        NSMutableSet<UIPress *> *others = nil;   // (the presses that are none of ours: handed on)
        for (UIPress *p in presses) {
            UIKey *k = p.key;
            int row = k ? MSBDWinKeyRowFor(MSBDWinKeyFor((long)k.keyCode, k.charactersIgnoringModifiers.UTF8String), (unsigned long long)k.modifierFlags) : -1;
#if DEBUG
            if (k && ((unsigned long long)k.modifierFlags & (kMSBDModGlobe | kMSBDModControl))) DMLog([NSString stringWithFormat:@"[winkeys] press: key 0x%lx, types \"%@\", modifiers 0x%llx -> row %d", (long)k.keyCode, k.charactersIgnoringModifiers ?: @"", (unsigned long long)k.modifierFlags, row]);
#endif
            // (one of your own shortcuts on these keys: yours, handed on to it -- Custom Shortcuts' hook or KeyPilot's: KeyboardChords.h)
            if (row >= 0 && MSBDKCYoursTakes(&gKCYours, (long)k.keyCode, (unsigned long long)k.modifierFlags)) {
#if DEBUG
                DMLog([NSString stringWithFormat:@"[winkeys] row %d is one of your own shortcuts: handed on", row]);
#endif
                row = -1;
            }
            if (row >= 0 && DMCSRecording()) row = -1;   // (Settings records a shortcut: the press is its own, handed on -- review 1.8.7)
            if (row < 0) { if (!others) others = [NSMutableSet set]; [others addObject:p]; continue; }
            // (the same press handed over again: its time and key -- not the object, which UIKit hands out again for a later press: read on 15.6.1,
            //  VolumeGlobe's log, one press object for two taps 4 s apart)
            if (p.timestamp == lastTime && (long)k.keyCode == lastCode) continue;
            lastTime = p.timestamp; lastCode = (long)k.keyCode;
            if (!DMWinKeyRun((size_t)row)) { if (!others) others = [NSMutableSet set]; [others addObject:p]; }   // (it can't act now: handed on)
        }
        if (others.count == presses.count) { o_WinKeysPressesBegan(self, _cmd, presses, event); return; }   // (none of ours: as it came)
        if (others.count) o_WinKeysPressesBegan(self, _cmd, others, event);   // (ours taken out, the others handed on)
        return;
    }
    o_WinKeysPressesBegan(self, _cmd, presses, event);
}
// Our key commands in SpringBoard's own list while the keys are offered (for backboardd: the keys an app in front does not get), but the rows
// one of your own shortcuts lands on (its key command, or the app's own check, has them: KeyboardChords.h), and none while Settings records a
// shortcut (review 1.8.7: a key command of ours took Globe-Control-F from the recorder, Fill tiled Settings and the recording kept waiting).
static NSArray *DMWinKeysKeyCommands(id self, SEL _cmd) {
    NSArray *orig = o_WinKeysKeyCommands(self, _cmd);
    if (gWinKeyCmds.count != kMSBDWinKeyRowCount || !DMWinKeysWanted()) return orig;
    if (DMCSRecording()) return orig;   // (Settings records a shortcut: none of ours, so backboardd hands the keys to Settings -- review 1.8.7)
    NSMutableArray *all = [NSMutableArray arrayWithArray:[orig isKindOfClass:[NSArray class]] ? orig : @[]];
    for (size_t i = 0; i < kMSBDWinKeyRowCount; i++) if (!MSBDKCYoursTakesWinRow(&gKCYours, (int)i)) [all addObject:gWinKeyCmds[i]];
    return all;
}
// A key command of ours ran (its selector: dm_winKey<n>:): its row.
static void DMWinKeyCommandFired(id self, SEL _cmd, id sender) {
    MSBDIdleWakeAll();   // (a key is no touch)
    NSString *s = NSStringFromSelector(_cmd);
    if (s.length < 11) return;
    NSInteger i = [[s substringWithRange:NSMakeRange(9, s.length - 10)] integerValue];   // ("dm_winKey" n ":")
#if DEBUG
    DMLog([NSString stringWithFormat:@"[winkeys] key command %@ ran", s]);
#endif
    if (DMCSRecording()) return;   // (Settings records a shortcut: a registration not yet made again)
    if (i >= 0 && i < (NSInteger)kMSBDWinKeyRowCount && !MSBDKCYoursTakesWinRow(&gKCYours, (int)i)) DMWinKeyRun((size_t)i);   // (yours: its own key command runs)
}
static NSString *DMWinKeyInput(int key) {
    switch (key) {
        case kMSBDWinKeyLeft: return UIKeyInputLeftArrow;
        case kMSBDWinKeyRight: return UIKeyInputRightArrow;
        case kMSBDWinKeyUp: return UIKeyInputUpArrow;
        case kMSBDWinKeyDown: return UIKeyInputDownArrow;
        case kMSBDWinKeyF: return @"f";
        case kMSBDWinKeyC: return @"c";
        case kMSBDWinKeyR: return @"r";
        default: return nil;
    }
}
// backboardd takes SpringBoard's key commands only when UIKit registers them, at a first-responder change (-[UIApplication
// _updateSerializableKeyCommandsForResponder:], MacSwitcher.h): registered again each time the keys are offered or taken back (DMWindowKeysPublish).
// YES once done -- or when there is nothing to do here (no key commands of ours, UIKit's call not as read); NO while SpringBoard's application is
// not up yet (the switch is read in the constructor): asked again at the next tick.
static BOOL DMWindowKeysRegister(int offered) {
    if (gWinKeyCmds.count != kMSBDWinKeyRowCount) return YES;
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return NO;
    if (!DMMSWHasMethod(object_getClass(app), @"_updateSerializableKeyCommandsForResponder:", @"v@:@")) return YES;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(app, NSSelectorFromString(@"_updateSerializableKeyCommandsForResponder:"), nil); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[winkeys] the key commands' registration refused: %@", e.reason]); return YES; }
    DMLog([NSString stringWithFormat:@"[winkeys] key commands registered again: %@", offered == 1 ? @"Globe-Control with the arrows, F, C, R; with Shift; with Option-Shift" : offered == 2 ? @"none of ours (Settings records a shortcut)" : @"none of ours"]);
    return YES;
}
// Once, the first time the switch is on: SpringBoard's presses hooked and our key commands added to its list (their exact types only).
static void DMWindowKeysInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard");
    if (!DMMSWHasMethod(sb, @"pressesBegan:withEvent:", @"v@:@@")) { DMLog(@"[winkeys] SpringBoard's key handler differs here: no Window Tiling Keys"); return; }
    MSHookMessageEx(sb, @selector(pressesBegan:withEvent:), (IMP)DMWinKeysPressesBegan, (IMP *)&o_WinKeysPressesBegan);
    if (DMMSWHasMethod(sb, @"keyCommands", @"@@:")) {
        NSMutableArray *cmds = [NSMutableArray array];
        SEL prio = NSSelectorFromString(@"setWantsPriorityOverSystemBehavior:");   // (iPadOS 15+: before a text field's own arrow handling)
        for (size_t i = 0; i < kMSBDWinKeyRowCount; i++) {
            SEL sel = NSSelectorFromString([NSString stringWithFormat:@"dm_winKey%zu:", i]);
            class_addMethod(sb, sel, (IMP)DMWinKeyCommandFired, "v@:@");
            UIKeyCommand *c = [UIKeyCommand keyCommandWithInput:DMWinKeyInput(kMSBDWinKeyRows[i].key) modifierFlags:(UIKeyModifierFlags)kMSBDWinKeyRows[i].mods action:sel];
            if (!c) { cmds = nil; break; }
            c.discoverabilityTitle = @(kMSBDWinKeyRows[i].act.title);
            if ([c respondsToSelector:prio]) ((void (*)(id, SEL, BOOL))objc_msgSend)(c, prio, YES);
            [cmds addObject:c];
        }
        if (cmds.count == kMSBDWinKeyRowCount) {
            gWinKeyCmds = cmds;
            MSHookMessageEx(sb, @selector(keyCommands), (IMP)DMWinKeysKeyCommands, (IMP *)&o_WinKeysKeyCommands);
        } else DMLog(@"[winkeys] a key command could not be made: the keys reach SpringBoard only while it has the keyboard");
    } else DMLog(@"[winkeys] SpringBoard has no key commands of its own here: the keys reach it only while it has the keyboard");
    DMLog([NSString stringWithFormat:@"[winkeys] SpringBoard's presses read for Globe-Control with the arrows, F, C, R; with Shift; with Option-Shift (%lu key commands)", (unsigned long)gWinKeyCmds.count]);
}
// Whether the keys are offered now -- the switch on and a window engine of ours running, or our own window in front --, for the volume and backlight chords, which wait for their
// key's release only then (common/ModifierTap.h; review 1.8.3 F8: they waited with the switch on and no engine, for keys that could not act). Set as
// a state with SpringBoard's pid, posted when it changes: the switch read (DMWindowKeysApply), the engine known or changed (each tick: it settles a
// few seconds after a respring, DMActiveEngine).
static int gWinKeysRegistered = -1;   // (what backboardd was last told: 1 offered, 0 not, 2 offered but Settings records a shortcut; -1 to tell it again)
static void DMWindowKeysPublish(void) {
    static int token = 0, last = -1;
    int registered = gWinKeysRegistered;
    if (!token && notify_register_check(kMSBDWindowKeysOfferedNote, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    int now = DMWinKeysWanted() ? 1 : 0;
    if (now != last) {
        last = now;
        notify_set_state(token, MSBDWindowKeysOfferedState(now, getpid()));
        notify_post(kMSBDWindowKeysOfferedNote);
        DMLog([NSString stringWithFormat:@"[winkeys] the keys are %@ (the volume and backlight chords %@)", now ? @"offered" : @"not offered", now ? @"act at their release" : @"act as their key goes down"]);
    }
    int told = now && DMCSRecording() ? 2 : now;   // (a recording's start and end told too, also from the tick: Custom Shortcuts skipped by the crash guard)
    if (told != registered && DMWindowKeysRegister(told)) gWinKeysRegistered = told;   // (and backboardd told which keys SpringBoard takes from an app in front)
}
// Your own shortcuts changed (CustomShortcuts.h DMCSLoad), or a recording in Settings began or ended: the rows they take come out of the key
// commands, the others back in: told again.
static void DMWindowKeysYoursChanged(void) {
    gWinKeysRegistered = -1;
    DMWindowKeysPublish();
}
// Command-M with our Stage Manager: iPadOS's own key for it (-[SpringBoard _handleRemoveWindowFromSetShortcut:], the same on 16, 17 and 18) took the window out
// of its stage by itself: it faded where it stood, no Genie and no Scale Effect, and it was not marked as minimized. It is our Minimize now, as the yellow
// light and the menu's row are. What we cannot do goes on to iPadOS: the App Switcher, a stage on its way, no window (664, 25 Dec). With something of ours in
// front -- a menu, the Mac Switcher, our Control Center, a window that did not take the key itself, a sheet of it open -- or in a Guided Access session nothing
// happens, as on a Mac: iPadOS does not know of it and put the app behind it away (683).
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowAction(NSString *key, NSString *name);   // (MSBDStageManager.h)
static void (*o_MinimizeKey)(id, SEL, id);
static void DMMinimizeKey(id self, SEL _cmd, id command) {
    MSBDIdleWakeAll();   // (a key is no touch)
    if (DMSMEngine() && (DMOurWindowInUse() || gOverlay || gMSWOpen || gMSWSwitching || DMControlCenterActive() || MSBDGuidedAccessActive() || MSBDKeysLocked())) {
        DMLog(@"[winkeys] Command-M: something of ours is in front, or the iPad is locked: nothing behind it is minimized");
        return;
    }
    NSString *front = DMSMEngine() && !DMWindowAPIBusyWhy() ? DMSMFrontWindowKey() : nil;
    if (front.length && MSBDStage_DMSMWindowAction(front, @"removeFromSet")) {
        DM_FEATURE_MARK("sm-minimize-key");
        DMLog([NSString stringWithFormat:@"[winkeys] Command-M: %@ minimized", DMSMKeyText(front)]);
        return;
    }
    o_MinimizeKey(self, _cmd, command);
}
static void DMMinimizeKeyInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard");
    if (DMMSWHasMethod(sb, @"_handleRemoveWindowFromSetShortcut:", @"v@:@")) MSHookMessageEx(sb, NSSelectorFromString(@"_handleRemoveWindowFromSetShortcut:"), (IMP)DMMinimizeKey, (IMP *)&o_MinimizeKey);
}
// The switch read (DMLoadPrefs): the hook installed when first on; each press asks the switch and the engine. Off, the records go too.
static void DMWindowKeysApply(void) {
    DMMinimizeKeyInstall();   // (with the tiling keys off too)
    if (gWindowKeysOn) DMWindowKeysInstall();
    if (!DMWinPrevWanted()) gSMWinPrev = nil;
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) gSMWinZoom = nil;   // (the title bar's Fill / Zoom records go with the setting: review 1.8.3 P2-5)
    if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) gSMWinZoomSnap = nil;
    DMWindowKeysPublish();
}

#if DEBUG
// winkeys: the switch, whether the keys are taken now, SpringBoard's key commands with Globe or Control (read only). winkey_<n>: row n run as if its
// key was pressed (n as in kMSBDWinKeyRows; the arrangements and Globe-Control-R need windows to act on).
static void DMWindowKeysDebug(NSString *cmd) {
    if ([cmd isEqualToString:@"winkeys"]) {
        int t = 0; uint64_t st = 0;
        BOOL read = notify_register_check(kMSBDWindowKeysOfferedNote, &t) == NOTIFY_STATUS_OK && notify_get_state(t, &st) == NOTIFY_STATUS_OK;
        if (t) notify_cancel(t);
        NSMutableString *yours = [NSMutableString string];
        for (size_t i = 0; i < kMSBDWinKeyRowCount; i++) if (MSBDKCYoursTakesWinRow(&gKCYours, (int)i)) [yours appendFormat:@" %zu", i];
        NSMutableString *o = [NSMutableString stringWithFormat:@"[winkeys] switch %d, taken now %d, hooked %d, offered to the chords %@, records %lu on Stage Manager, rows yours:%@; SpringBoard's key commands with Globe or Control:",
                              gWindowKeysOn, DMWinKeysWanted(), o_WinKeysPressesBegan != NULL, read ? (MSBDWindowKeysOfferedIn(st, getpid()) ? @"yes" : @"no") : @"unread", (unsigned long)gSMWinPrev.count, yours.length ? yours : @" none"];
        for (UIKeyCommand *c in [[UIApplication sharedApplication] keyCommands]) {
            if (![c isKindOfClass:[UIKeyCommand class]] || !((unsigned long long)c.modifierFlags & (kMSBDModGlobe | kMSBDModControl))) continue;
            [o appendFormat:@"\n  %@ mod 0x%llx -> %@%@", c.input, (unsigned long long)c.modifierFlags, NSStringFromSelector(c.action), c.discoverabilityTitle.length ? [NSString stringWithFormat:@" (%@)", c.discoverabilityTitle] : @""];
        }
        DMLog(o);
    } else if ([cmd hasPrefix:@"winkey_"]) {
        NSInteger i = [[cmd substringFromIndex:7] integerValue];
        if (i >= 0) DMWinKeyRun((size_t)i);
    }
}
#endif
// ==== END SECTION: WindowKeys.h ====

// ==== SECTION: CustomShortcuts.h ====
// CustomShortcuts.h -- Custom Shortcuts (Settings > Keyboard, 1.8.5 item 2; on for new installs since 1.8.7): your own keyboard shortcuts, run in SpringBoard.
// Each opens an app, opens a URL, lays out the front window or goes Home. The rules (format, actions, clashes): common/CustomShortcutsRule.h. Based
// on KeyPilot by wanghuangjie (MIT; its notice there and in third_party/KeyPilot/LICENSE).
// Included at the end of StatusBar.x, after WindowAPI.h and WindowKeys.h, whose ways it uses: the window API's layouts and Home (the same calls
// KeyPilot makes), the way every app of the Dock and our menus is opened (DMOpenApp) and every link (DMOpenURL).
// How the keys come, three ways (the same key come two ways runs once: DMCSRunOnce, MSBDCSRunOnceNow):
//  - the app with the keyboard matches them itself (1.8.6, as KeyPilot does): MacAppBridge's key hook, in every UIKit app, reads the rules
//    SpringBoard publishes as Darwin states (DMCSPublishStates) and posts a rule's run name (DMCSRunFromApp); common/CustomShortcutsRule.h "In the
//    app with the keyboard". This is the way with an app in front: SpringBoard gets no keys then (1.8.5 had only the two below, and the shortcuts
//    worked on the Home Screen only: the KeyPilot author's report).
//  - SpringBoard's own presses (-[SpringBoard pressesBegan:withEvent:]): the Home Screen and our menus.
//  - one key command per shortcut in SpringBoard's own list, registered with backboardd again at each change (as Window Tiling Keys', WindowKeys.h):
//    the apps without our bridge (Sileo, Filza and the other recovery apps: loader/Loader.c). backboardd routes only chords with Command, Control or
//    Globe whose key UIKit names (DMCSKeyInput) to SpringBoard, so there only those work (Settings' page says so).
// Not run: with the switch off, while KeyPilot is installed (it runs its own; both would run each key), while Settings records a shortcut
// (kMSBDCSRecordingNote), or for a rule that is off.
// Yours over a built-in (1.8.7, common/KeyboardChords.h): the rules taken and KeyPilot's are read into gKCYours (DMCSLoad), which Window Tiling's
// rows and the Mac Switcher's Control-arrows leave to them, and published for the key tweaks in every app (kMSBDKCYoursState: the key left of 1,
// Tab, Shift + =/-, and the volume and backlight taps waiting for their release). With the switch on and no rule, nothing is yours: the state 0,
// as with the switch off, no hook, no key command, no key changed.
#include "../common/CustomShortcutsRule.h"
#include "../common/InputDevices.h"   // (MSBD_KEYBOARD_CHANGED only: GraphicsServices' post when a hardware keyboard comes or goes)

static NSArray<NSDictionary *> *gCSRules;      // (the usable rules, as read: MSBDCSRuleUsable)
static BOOL gCSSwitch;                          // (the switch)
static BOOL gCSKeyPilot;                        // (KeyPilot installed, read with the rules: its install resprings SpringBoard)
static NSArray<UIKeyCommand *> *gCSKeyCmds;     // (one per usable rule, gCSRules' order)
static unsigned gCSRunNames;                    // (the apps' run names registered: rules 0 to gCSRunNames - 1)
static void (*o_CSPressesBegan)(id, SEL, NSSet *, UIPressesEvent *);
static NSArray *(*o_CSKeyCommands)(id, SEL);

// KeyPilot runs in SpringBoard: its tweak is in place, and neither iCleaner Pro nor Choicy keeps it out. (Its app alone counted up to 1.9.5.2: with the tweak
// switched off nobody ran a shortcut, and our own keys stood back for KeyPilot's, 703.)
static BOOL DMCSKeyPilotInstalled(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-kp-testapp")) return YES;   // (the device check's stand-in, as Settings' KeyboardSettings.x MSKPTestApp: KeyPilot is never installed for a test)
#endif
    // (by access(), as every file this tweak looks for in SpringBoard: NSFileManager answered NO for the stand-in there, M1 15.6.1, k03)
    static const char *const libs[] = { "/var/jb/Library/MobileSubstrate/DynamicLibraries/KeyPilotHook.dylib", "/var/jb/usr/lib/TweakInject/KeyPilotHook.dylib" };
    for (size_t i = 0; i < sizeof(libs) / sizeof(libs[0]); i++) if (access(libs[i], F_OK) == 0) return MSBDChoicyLetsInNow(@"KeyPilotHook");
    return NO;
}
static BOOL DMCSRecording(void) {
    static int token = 0;
    if (!token && notify_register_check(kMSBDCSRecordingNote, &token) != NOTIFY_STATUS_OK) { token = 0; return NO; }
    uint64_t st = 0;
    return notify_get_state(token, &st) == NOTIFY_STATUS_OK && st != 0;
}
// Whether the shortcuts are taken now (each press asks; the key commands and the apps' wanted state follow at each change, DMCSPublish).
static BOOL DMCSWanted(void) { return MSBDCSWantedNow(gCSSwitch, gCSKeyPilot, (unsigned)gCSRules.count, DMCSRecording()) && !MSBDGuidedAccessActive(); }   // (in a Guided Access session the keys are its app's, 701)
// A hardware keyboard, as the run of a key an app posts needs one (DMCSRunFromApp): GraphicsServices' answer (DMHardwareKeyboardAttached; debug
// hwkb_0 pretends none). Debug builds: /tmp/msb-fakekb, the flag Settings' rows already take as a keyboard attached (common/InputDevices.h),
// answers yes here too, so the test iPads with no keyboard (keys_force injects keys without one) run the apps' path end to end.
static BOOL DMCSKeyboard(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-fakekb")) return YES;
#endif
    return DMHardwareKeyboardAttached();
}
// Whether SpringBoard runs a key an app posts now, and so the apps' wanted state (MSBDCSAppsWanted): both from this one answer, so an app keeps a
// key from itself only when SpringBoard will run it (1.8.6 i05: with no keyboard the app kept Option-J, SpringBoard refused it, the key was lost).
static BOOL DMCSAppsTaken(void) { return MSBDCSAppsWanted(DMCSWanted(), DMCSKeyboard()); }

// A rule's key as a key command's input (UIKit's names for the arrows; the character otherwise), or nil.
static NSString *DMCSKeyInput(NSDictionary *r) {
    long u = [r[@"keyCode"] longValue];
    switch (u) {
        case kMSBDCSHIDUp: return UIKeyInputUpArrow;
        case kMSBDCSHIDDown: return UIKeyInputDownArrow;
        case kMSBDCSHIDLeft: return UIKeyInputLeftArrow;
        case kMSBDCSHIDRight: return UIKeyInputRightArrow;
        case kMSBDCSHIDReturn: return @"\r";
        case kMSBDCSHIDTab: return @"\t";
        case kMSBDCSHIDSpace: return @" ";
        case kMSBDCSHIDDelete: return @"\b";
        default: break;
    }
    NSString *k = [r[@"key"] isKindOfClass:[NSString class]] ? r[@"key"] : @"";
    if (k.length == 1) return k.lowercaseString;
    if (u >= kMSBDCSHIDA && u <= kMSBDCSHIDZ) return [NSString stringWithFormat:@"%c", (char)('a' + u - kMSBDCSHIDA)];
    if (u >= kMSBDCSHID1 && u < kMSBDCSHID0) return [NSString stringWithFormat:@"%c", (char)('1' + u - kMSBDCSHID1)];
    if (u == kMSBDCSHID0) return @"0";
    return nil;
}

// A rule's action. SpringBoard's main thread.
static void DMCSRun(NSDictionary *r, NSUInteger i) {
    // (nothing opens at the Lock Screen: an app was started behind it, or it asked for the passcode for a link, 701)
    if (DMLockUp(DMSBManager("SBLockScreenManager"))) { DMLog(@"[shortcuts] the iPad is locked: nothing run"); return; }
    NSString *act = r[@"action"];
    const char *v = MSBDCSActionValue(act.UTF8String);
    notify_post(kMSBDModTapUsedNote);   // (a chord held for it is no volume or backlight tap, as a window key's: common/ModifierTap.h)
    DM_FEATURE_MARK("custom-shortcuts");
    switch (MSBDCSActionKind(act.UTF8String)) {
        case kMSBDCSActApp: {
            NSString *b = v ? @(v) : @"";
            if (!DMAppForBundle(b)) { DMLog([NSString stringWithFormat:@"[shortcuts] %lu: %@ is not installed: nothing opened", (unsigned long)i, b]); return; }
            DMLog([NSString stringWithFormat:@"[shortcuts] %lu: open %@", (unsigned long)i, b]);
            DMOpenApp(b);
            break;
        }
        case kMSBDCSActURL: {
            NSString *u = v ? @(v) : @"";
            if (![NSURL URLWithString:u]) { DMLog([NSString stringWithFormat:@"[shortcuts] %lu: not a URL: nothing opened", (unsigned long)i]); return; }
            DMOpenURL(u, @"custom shortcut");
            break;
        }
        case kMSBDCSActWindow: {
            int st = MSBDKeyPilotLayoutV1(v);
            DMLog([NSString stringWithFormat:@"[shortcuts] %lu: layout %s: %d", (unsigned long)i, v ?: "", st]);
            break;
        }
        case kMSBDCSActHome: {
            int st = MSBDKeyPilotHomeV1();
            DMLog([NSString stringWithFormat:@"[shortcuts] %lu: Home: %d", (unsigned long)i, st]);
            break;
        }
        default: break;
    }
}
// The rule a press is, or -1: its key (the HID usage, wherever the layout puts it, as KeyPilot matches) and its modifiers, Globe among them.
static NSInteger DMCSRuleFor(UIKey *k) {
    if (!k) return -1;
    unsigned long long m = MSBDCSMods((unsigned long long)k.modifierFlags);
    long u = (long)k.keyCode;
    for (NSUInteger i = 0; i < gCSRules.count; i++)
        if (MSBDCSSame([gCSRules[i][@"keyCode"] longValue], [gCSRules[i][@"modifiers"] unsignedLongLongValue], u, m)) return (NSInteger)i;
    return -1;
}
// Once per key, by the way it came (common/CustomShortcutsRule.h MSBDCSRunOnceNow): SpringBoard's own way (its presses and key commands), the same
// rule within 0.5 s of its last arrival is the same key (a press and a key command, a press handed over twice, or the key held: its repeats come
// every ~0.1 s and each moves the time on, so a held URL shortcut opens one tab, not one per repeat; review 1.8.5-k M2); the same rule come the
// other way with it is that key again; an app's post is once per press (the app keeps the repeats), so a second press there runs again at any
// pace (review 1.8.6, L: the app kept a second Option-J 0.3 s after the first and nothing ran).
static BOOL DMCSRunOnce(NSUInteger i, int way) {
    static MSBDCSRunOnceState once;
    if (i >= kMSBDCSMaxRules || !MSBDCSRunOnceNow(&once, (unsigned)i, way, CACurrentMediaTime() * 1000.0)) return YES;
    if (i < gCSRules.count) DMCSRun(gCSRules[i], i);
    return YES;
}
// A press that is one of the shortcuts runs it and is not handed on; the presses that came with it and are none of them are (WindowKeys.h's way).
static void DMCSPressesBegan(id self, SEL _cmd, NSSet<UIPress *> *presses, UIPressesEvent *event) {
    if (presses.count && DMCSWanted()) {
        static NSTimeInterval lastTime = -1;
        static long lastCode = -1;
        NSMutableSet<UIPress *> *others = nil;
        for (UIPress *p in presses) {
            NSInteger i = DMCSRuleFor(p.key);
            if (i < 0) { if (!others) others = [NSMutableSet set]; [others addObject:p]; continue; }
            if (p.timestamp == lastTime && (long)p.key.keyCode == lastCode) continue;   // (the same press handed over again)
            lastTime = p.timestamp; lastCode = (long)p.key.keyCode;
            if (!DMCSRunOnce((NSUInteger)i, kMSBDCSWaySpringBoard)) { if (!others) others = [NSMutableSet set]; [others addObject:p]; }
        }
        if (others.count == presses.count) { o_CSPressesBegan(self, _cmd, presses, event); return; }
        if (others.count) o_CSPressesBegan(self, _cmd, others, event);
        return;
    }
    o_CSPressesBegan(self, _cmd, presses, event);
}
static NSArray *DMCSKeyCommands(id self, SEL _cmd) {
    NSArray *orig = o_CSKeyCommands(self, _cmd);
    if (!gCSKeyCmds.count || !DMCSWanted()) return orig;
    NSMutableArray *all = [NSMutableArray arrayWithArray:[orig isKindOfClass:[NSArray class]] ? orig : @[]];
    [all addObjectsFromArray:gCSKeyCmds];
    return all;
}
// A key command of ours ran (dm_cshort<n>:): its rule.
static void DMCSKeyCommandFired(id self, SEL _cmd, id sender) {
    MSBDIdleWakeAll();   // (a key is no touch)
    NSString *s = NSStringFromSelector(_cmd);
    if (s.length < 10 || !DMCSWanted()) return;
    NSInteger i = [[s substringWithRange:NSMakeRange(9, s.length - 10)] integerValue];   // ("dm_cshort" n ":")
    if (i >= 0 && i < (NSInteger)gCSRules.count) DMCSRunOnce((NSUInteger)i, kMSBDCSWaySpringBoard);
}
// Once, the first time there is a shortcut to take: SpringBoard's presses and key commands hooked.
static BOOL DMCSInstall(void) {
    static int done = 0;   // (1 hooked, -1 can't be here)
    if (done) return done > 0;
    Class sb = objc_getClass("SpringBoard");
    if (!DMMSWHasMethod(sb, @"pressesBegan:withEvent:", @"v@:@@") || !DMMSWHasMethod(sb, @"keyCommands", @"@@:")) {
        DMLog(@"[shortcuts] SpringBoard's key handling differs here: no Custom Shortcuts");
        done = -1;
        return NO;
    }
    MSHookMessageEx(sb, @selector(pressesBegan:withEvent:), (IMP)DMCSPressesBegan, (IMP *)&o_CSPressesBegan);
    MSHookMessageEx(sb, @selector(keyCommands), (IMP)DMCSKeyCommands, (IMP *)&o_CSKeyCommands);
    done = 1;
    return YES;
}
// Our key commands, made again for the rules as read (selectors dm_cshort<n>: added to SpringBoard as needed, kMSBDCSMaxRules at most).
static void DMCSMakeKeyCommands(void) {
    Class sb = objc_getClass("SpringBoard");
    SEL prio = NSSelectorFromString(@"setWantsPriorityOverSystemBehavior:");   // (iPadOS 15+: before a text field's own handling)
    NSMutableArray *cmds = [NSMutableArray array];
    for (NSUInteger i = 0; i < gCSRules.count; i++) {
        NSString *in = DMCSKeyInput(gCSRules[i]);
        if (!in) continue;   // (a key with no input UIKit names: taken while SpringBoard has the keyboard only)
        SEL sel = NSSelectorFromString([NSString stringWithFormat:@"dm_cshort%lu:", (unsigned long)i]);
        class_addMethod(sb, sel, (IMP)DMCSKeyCommandFired, "v@:@");   // (already there: kept)
        UIKeyCommand *c = [UIKeyCommand keyCommandWithInput:in modifierFlags:(UIKeyModifierFlags)MSBDCSMods([gCSRules[i][@"modifiers"] unsignedLongLongValue]) action:sel];   // (the match's modifiers: no Caps Lock or keypad bit)
        if (!c) continue;
        if ([c respondsToSelector:prio]) ((void (*)(id, SEL, BOOL))objc_msgSend)(c, prio, YES);
        [cmds addObject:c];
    }
    gCSKeyCmds = cmds;
}
// backboardd takes SpringBoard's key commands only when UIKit registers them (WindowKeys.h DMWindowKeysRegister): again at each change.
// What changed is the key commands themselves (each one's input and modifiers): -[NSArray hash] is only the count, so new keys for a shortcut,
// with as many shortcuts as before, were never registered (review 1.8.5-k M1).
static NSString *DMCSKeySignature(void) {
    NSMutableString *s = [NSMutableString stringWithFormat:@"%d|", DMCSWanted() ? 1 : 0];
    for (UIKeyCommand *c in gCSKeyCmds) [s appendFormat:@"%@/%llx/%@;", c.input, (unsigned long long)c.modifierFlags, NSStringFromSelector(c.action)];
    return s;
}
// The apps' way (1.8.6, CustomShortcutsRule.h "In the app with the keyboard"): the rules as Darwin states, rule n in kMSBDCSRuleStateFmt n (gCSRules'
// order, so the index an app posts is SpringBoard's rule), then the count with the next generation in kMSBDCSRulesState, posted once all are set
// (the apps read them again then), and the wanted state (switch, KeyPilot, recording) whenever it changes. With the switch off or KeyPilot in, the
// count is 0, so an app reads no rule at all. The wanted state is the apps' (DMCSAppsTaken: taken, and a hardware keyboard for SpringBoard to run
// what they post), again whenever one comes or goes (DMCSKeyboardTick). The run names are registered as rules come (DMCSRunFromApp).
static void DMCSRunFromApp(unsigned i);
static uint64_t DMCSStateGet(int *token, const char *name) {
    if (!*token && notify_register_check(name, token) != NOTIFY_STATUS_OK) { *token = 0; return 0; }
    uint64_t st = 0;
    notify_get_state(*token, &st);
    return st;
}
static void DMCSStateSet(int *token, const char *name, uint64_t st) {
    if (!*token && notify_register_check(name, token) != NOTIFY_STATUS_OK) { *token = 0; return; }
    notify_set_state(*token, st);
}
// Any app can set these states (Darwin notify can't tell who wrote one; review 1.8.6, L: forged rules took copy and paste from every app and told
// the forger when they were pressed). SpringBoard compares what is published now, the live states, with what it means them to be, and writes
// again and posts on any difference: at each change, on each post of the rules' or the wanted state (its own posts match, so no loop), and when
// an app comes to the front (an app reads them at its start; DMCSFrontChanged). A forger can write again, but never keeps the states.
// The difference counts the count too (MSBDCSPublishedSame: 1.8.6 i05, the last rule turned off or deleted stayed published with its old count,
// its keys kept from every app and nothing run, until a respring), and the slots past a smaller count are cleared (MSBDCSSlotsToWrite).
static int gCSRuleTokens[kMSBDCSMaxRules], gCSRulesToken, gCSWantedToken;
static uint64_t DMCSLiveSlot(unsigned i, void *ctx) {   // (the slot the apps read for rule i)
    char name[96]; snprintf(name, sizeof name, kMSBDCSRuleStateFmt, i);
    return DMCSStateGet(&gCSRuleTokens[i], name);
}
static void DMCSPublishStates(void) {
    static uint64_t lastRS = 0;   // (the rules' state SpringBoard wrote last: the count and its generation)
    static unsigned lastCount = 0;
    static BOOL published = NO;
    unsigned n = gCSSwitch && !gCSKeyPilot ? (unsigned)MIN(gCSRules.count, (NSUInteger)kMSBDCSMaxRules) : 0;
    uint64_t packed[kMSBDCSMaxRules] = {0};
    for (unsigned i = 0; i < n; i++) packed[i] = MSBDCSPackRule(gCSRules[i]);
    uint64_t live = DMCSStateGet(&gCSRulesToken, kMSBDCSRulesState);
    if (!MSBDCSPublishedSame(published, live, lastRS, n, packed, DMCSLiveSlot, NULL)) {
        unsigned w = MSBDCSSlotsToWrite(n, lastCount, live);
        for (unsigned i = 0; i < w; i++) {   // (the slots now, and the ones an app read before cleared)
            char name[96]; snprintf(name, sizeof name, kMSBDCSRuleStateFmt, i);
            DMCSStateSet(&gCSRuleTokens[i], name, packed[i]);
        }
        uint64_t rs = MSBDCSRulesNext(live, n);   // (the generation goes on from the one published, a respring too)
        DMCSStateSet(&gCSRulesToken, kMSBDCSRulesState, rs);
        static int forgedLogs = 0;   // (the first few only: a forger writing again and again would fill the log)
        if (published && live != lastRS && forgedLogs < 3) { forgedLogs++; DMLog(@"[shortcuts] the rules' state was not ours: written again"); }
        lastRS = rs; lastCount = n; published = YES;
        for (; gCSRunNames < n; gCSRunNames++) {
            unsigned i = gCSRunNames;
            char name[96]; snprintf(name, sizeof name, kMSBDCSRunFmt, i);
            int token = 0;
            notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) { DMCSRunFromApp(i); });
        }
        notify_post(kMSBDCSRulesState);
        DMLog([NSString stringWithFormat:@"[shortcuts] published for the apps: %u rules, generation %llu", n, (unsigned long long)MSBDCSRulesGen(rs)]);
    }
    uint64_t wanted = DMCSAppsTaken() && !DMBeingSwitchedOff() ? 1 : 0;   // (the apps': SpringBoard's run gate in it, DMCSRunFromApp; switched off, their keys are their own: after the respring nobody could say so, 682)
    if (DMCSStateGet(&gCSWantedToken, kMSBDCSWantedState) != wanted) {   // (the live state: a change, or one some other process wrote)
        DMCSStateSet(&gCSWantedToken, kMSBDCSWantedState, wanted);
        notify_post(kMSBDCSWantedState);
    }
}
// An app with the keyboard matched rule i (kMSBDCSRunFmt i). Run as a press of ours: only while taken, once per key (DMCSRunOnce: the same key
// come by a key command too runs once). Any process may post the names, so only with a hardware keyboard attached (a real key-down needs one)
// and at a press's pace (common/CustomShortcutsRule.h MSBDCSFromAppTake: 4 at once, then one each 0.15 s): a loop posting run.0 and run.1 in turn
// ran the user's shortcuts hundreds of times a second on SpringBoard's main thread (review 1.8.6, L), and a limit of one post each 0.25 s, every
// post moving it on, dropped Option-1 then Option-2 0.2 s apart, the app keeping both (review 1.8.6, L). Taken and the keyboard are one answer,
// DMCSAppsTaken, the one the apps read as the wanted state; the bucket and the once-per-key check drop only what no hand presses: an app keeps a
// key only when this runs it.
static void DMCSRunFromApp(unsigned i) {
    if (!DMCSAppsTaken() || i >= gCSRules.count) return;
    static MSBDCSFromAppBucket bucket;
    if (!MSBDCSFromAppTake(&bucket, CACurrentMediaTime() * 1000.0)) return;   // (no log: a flood would fill it)
    DMLog([NSString stringWithFormat:@"[shortcuts] %u: from the app with the keyboard", i]);
    DMCSRunOnce(i, kMSBDCSWayApp);
}
static void DMCSPublish(void) {
    static NSString *last = nil;
    static int tries = 0;
    DMCSPublishStates();
    NSString *sig = DMCSKeySignature();
    if ([sig isEqualToString:last]) return;
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) {   // (SpringBoard's application not up yet: tried again in a second, up to a minute; 1.8.5 waited for the next change)
        static BOOL pending = NO;
        if (pending) return;
        if (tries >= 60) { DMLog(@"[shortcuts] SpringBoard's application never came: the key commands not registered"); return; }
        pending = YES; tries++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ pending = NO; DMCSPublish(); });
        return;
    }
    tries = 0;
    last = sig;
    int now = DMCSWanted() ? 1 : 0;
    if (DMMSWHasMethod(object_getClass(app), @"_updateSerializableKeyCommandsForResponder:", @"v@:@")) {
        @try { ((void (*)(id, SEL, id))objc_msgSend)(app, NSSelectorFromString(@"_updateSerializableKeyCommandsForResponder:"), nil); }
        @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[shortcuts] the key commands' registration refused: %@", e.reason]); }
    } else DMLog(@"[shortcuts] -_updateSerializableKeyCommandsForResponder: differs here: the key commands not registered (the apps' own check still takes the shortcuts)");
    DMLog([NSString stringWithFormat:@"[shortcuts] %@ (%lu shortcuts, %lu key commands)", now ? @"taken" : @"not taken", (unsigned long)gCSRules.count, (unsigned long)gCSKeyCmds.count]);
}
// ---- Yours over a built-in (common/KeyboardChords.h) ----
// KeyPilot's rules, while it is installed: its preferences, read as Settings' import reads them (com.whj.keypilot "Rules"); KeyPilot posts
// com.whj.keypilot/reload when they change.
#define kMSBDKCKeyPilotReload "com.whj.keypilot/reload"
static NSArray *DMKCKeyPilotRules(void) {
    if (!gCSKeyPilot) return @[];
    CFPreferencesAppSynchronize(CFSTR(kMSBDCSKeyPilotDomain));
    NSArray *a = CFBridgingRelease(CFPreferencesCopyValue(CFSTR(kMSBDCSKeyPilotRules), CFSTR(kMSBDCSKeyPilotDomain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [a isKindOfClass:[NSArray class]] ? a : @[];
}
// The state for the key tweaks (kMSBDKCYoursState), written when it is not what SpringBoard means: at each read, and on any post of it (any
// process can write a Darwin state: a forged one is put back, as the apps' rules are, DMCSPublishStates) and when the app in front changes.
static void DMKCYoursPublish(void) {
    static int token = 0;
    uint64_t want = DMBeingSwitchedOff() ? 0 : MSBDKCYoursState(&gKCYours);
    if (DMCSStateGet(&token, kMSBDKCYoursState) == want) return;
    DMCSStateSet(&token, kMSBDKCYoursState, want);
    notify_post(kMSBDKCYoursState);
    DMLog([NSString stringWithFormat:@"[shortcuts] yours for the key tweaks: 0x%llx", (unsigned long long)want]);
}
static void DMWindowKeysYoursChanged(void);   // (WindowKeys.h)
static void DMKCYoursLoad(void) {
    MSBDKCYoursFromRules(&gKCYours, gCSRules, gCSSwitch && !gCSKeyPilot, DMKCKeyPilotRules(), gCSKeyPilot);
    DMKCYoursPublish();
    DMQuitPublishCmdQYours();   // (Command-Q has a word of its own: a shortcut on it changes nothing in the state above, so nobody was told, and with that shortcut deleted Command-Q did nothing in any app)
    // (what the window keys and the Control-arrows leave to yours: Window Tiling's rows, bits 0-14, and Control-Left / -Right / -Up, 16-18)
    static uint64_t lastSig = 0;   // (0: nothing yours, as their key commands were made: with no shortcut of yours nothing is registered again)
    uint64_t sig = 0;
    for (int r = 0; r < (int)kMSBDWinKeyRowCount; r++) if (MSBDKCYoursTakesWinRow(&gKCYours, r)) sig |= 1ULL << r;
    static const long arrows[3] = { kMSBDCSHIDLeft, kMSBDCSHIDRight, kMSBDCSHIDUp };
    for (int i = 0; i < 3; i++) if (MSBDKCYoursTakes(&gKCYours, arrows[i], kMSBDModControl)) sig |= 1ULL << (16 + i);
    if (sig != lastSig) {
        lastSig = sig;
        DMWindowKeysYoursChanged();   // (Window Tiling's key commands without the rows yours take)
        DMMSWKeysRefresh();           // (the Mac Switcher's Control-arrows the same)
        if (gKCYours.n) DMLog([NSString stringWithFormat:@"[shortcuts] %u of your own shortcuts (Custom Shortcuts %d, KeyPilot %d) win over the built-in keys on the same chords", gKCYours.n, gCSSwitch && !gCSKeyPilot, gCSKeyPilot]);
    }
    // KeyPilot runs its rules itself: a tap held for one of them is no volume or backlight tap (common/ModifierTap.h), told from its own run
    // names, which the app with the keyboard posts as one matches (com.whj.keypilot/execute/<n>, KeyPilot's own; only listened to).
    static BOOL kpRuns = NO;
    if (gCSKeyPilot && !kpRuns) {
        kpRuns = YES;
        for (unsigned i = 0; i < kMSBDCSMaxRules; i++) {
            char name[96]; snprintf(name, sizeof name, "com.whj.keypilot/execute/%u", i);
            int t = 0;
            notify_register_dispatch(name, &t, dispatch_get_main_queue(), ^(int tk) { notify_post(kMSBDModTapUsedNote); });
        }
    }
}
// The switch and the rules read (at start, at each change; Settings posts kMSBDCSChanged).
static void DMCSLoad(void) {
    CFPreferencesAppSynchronize(CFSTR(kMSBDCSDomain));
    CFPropertyListRef sw = CFPreferencesCopyValue(CFSTR(kMSBDCSEnabled), CFSTR(kMSBDCSDomain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gCSSwitch = sw ? (CFGetTypeID(sw) == CFBooleanGetTypeID() && CFBooleanGetValue(sw)) : YES;   // (never set: on -- 1.8.7, new installs; an update had off written)
    if (sw) CFRelease(sw);
    NSArray *rules = CFBridgingRelease(CFPreferencesCopyValue(CFSTR(kMSBDCSRules), CFSTR(kMSBDCSDomain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    NSMutableArray *usable = [NSMutableArray array];
    for (NSDictionary *r in [rules isKindOfClass:[NSArray class]] ? rules : @[]) {
        if (usable.count >= kMSBDCSMaxRules) break;
        if (MSBDCSRuleUsable(r)) [usable addObject:[r copy]];
    }
    gCSRules = usable;
    gCSKeyPilot = DMCSKeyPilotInstalled();
    if (gCSSwitch && gCSKeyPilot) DMLog(@"[shortcuts] KeyPilot is installed: its own shortcuts run, not ours");
    if (gCSSwitch && usable.count && DMCSInstall()) DMCSMakeKeyCommands();
    else gCSKeyCmds = nil;
    DMCSPublish();
    DMKCYoursLoad();
}
// A recording belongs to Settings in front. Settings closed or left while recording (Home, a swipe up, killed in the background) left the state
// at 1 and every shortcut waiting, in SpringBoard and in the apps, until Settings recorded again (review 1.8.6, L; Settings' page also stops it
// when it leaves the front). SpringBoard owns the state too: Settings not in front, still not half a second later, ends the recording.
static BOOL gCSStarted;
static BOOL DMCSSettingsInFront(void) {
    return [[DMActiveApp() bundleIdentifier] isEqualToString:@"com.apple.Preferences"] || [[DMFrontApp() bundleIdentifier] isEqualToString:@"com.apple.Preferences"];
}
static void DMCSRecordingCheck(void) {
    if (!DMCSRecording() || DMCSSettingsInFront()) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!DMCSRecording() || DMCSSettingsInFront()) return;
        static int token = 0;
        DMCSStateSet(&token, kMSBDCSRecordingNote, 0);
        DMLog(@"[shortcuts] recording with Settings not in front: ended");
        notify_post(kMSBDCSRecordingNote);   // (DMCSPublish: the key commands and the wanted state back)
    });
}
static void DMCSFrontChanged(void) {   // (the 0.2 s tick: the app in front changed)
    if (!gCSStarted) return;
    DMCSPublishStates();   // (an app that just started read the states: forged ones are put back and posted, so it reads them again)
    DMKCYoursPublish();
    DMCSRecordingCheck();
}
// A hardware keyboard came or went: the apps' wanted state follows (DMCSAppsTaken), so with none they pass every key on. GraphicsServices posts
// MSBD_KEYBOARD_CHANGED then, but that post was never seen on these iPads (Settings' rows follow it unproven), so the 0.2 s tick compares too:
// one in-process read, a publish only when it changed.
static void DMCSKeyboardTick(void) {
    static int last = -1;
    if (!gCSStarted) return;
    int now = DMCSKeyboard() ? 1 : 0;
    if (now == last) return;
    last = now;
    DMCSPublishStates();
}
// Custom Shortcuts not started (the crash guard's skip list, StatusBar.x): nothing is yours, so the key tweaks are told so -- a state an earlier
// SpringBoard left would keep the key left of 1 or Tab from them for shortcuts that do not run now.
static void DMKCYoursNone(void) {
    MSBDKCYoursClear(&gKCYours);
    DMKCYoursPublish();
}
static void DMCustomShortcutsStart(void) {
    static int token = 0, rec = 0, rules = 0, wanted = 0, keyboard = 0;
    if (token) return;
    notify_register_dispatch(kMSBDCSChanged, &token, dispatch_get_main_queue(), ^(int t) { DMCSLoad(); });
    // (recording: our key commands out, then back -- Window Tiling's and the Mac Switcher's too, so the recorder gets their keys: review 1.8.7)
    notify_register_dispatch(kMSBDCSRecordingNote, &rec, dispatch_get_main_queue(), ^(int t) { DMCSPublish(); DMWindowKeysYoursChanged(); DMMSWKeysRefresh(); DMCSRecordingCheck(); });
    notify_register_dispatch(kMSBDCSRulesState, &rules, dispatch_get_main_queue(), ^(int t) { DMCSPublishStates(); });     // (a post of the apps' states: still ours?)
    notify_register_dispatch(kMSBDCSWantedState, &wanted, dispatch_get_main_queue(), ^(int t) { DMCSPublishStates(); });
    notify_register_dispatch(MSBD_KEYBOARD_CHANGED, &keyboard, dispatch_get_main_queue(), ^(int t) { DMCSKeyboardTick(); });   // (a keyboard came or went)
    static int kpReload = 0, yours = 0;
    notify_register_dispatch(kMSBDKCKeyPilotReload, &kpReload, dispatch_get_main_queue(), ^(int t) { DMCSLoad(); });   // (KeyPilot's rules changed)
    notify_register_dispatch(kMSBDKCYoursState, &yours, dispatch_get_main_queue(), ^(int t) { DMKCYoursPublish(); });   // (still ours?)
    gCSStarted = YES;
    DMCSLoad();
}

#if DEBUG
// cshort: the switch, KeyPilot, recording, the rules as read, our key commands and the states published for the apps (read only). cshort_<n>: rule n run as if its key was pressed.
static void DMCustomShortcutsDebug(NSString *cmd) {
    if ([cmd isEqualToString:@"cshort"]) {
        NSMutableString *o = [NSMutableString stringWithFormat:@"[shortcuts] switch %d, KeyPilot %d, recording %d, taken %d, keyboard %d (apps' runs %d), hooked %d, %lu rules, %lu key commands:",
                              gCSSwitch, gCSKeyPilot, DMCSRecording(), DMCSWanted(), DMCSKeyboard(), DMCSAppsTaken(), o_CSPressesBegan != NULL, (unsigned long)gCSRules.count, (unsigned long)gCSKeyCmds.count];
        for (NSUInteger i = 0; i < gCSRules.count; i++) {
            NSDictionary *r = gCSRules[i];
            [o appendFormat:@"\n  %lu: key 0x%lx mods 0x%llx (%@) -> %@", (unsigned long)i, [r[@"keyCode"] longValue], [r[@"modifiers"] unsignedLongLongValue],
                            MSBDCSShortcutText([r[@"keyCode"] longValue], r[@"key"], [r[@"modifiers"] unsignedLongLongValue]), r[@"action"]];
        }
        for (UIKeyCommand *c in gCSKeyCmds) [o appendFormat:@"\n  key command %@ mod 0x%llx -> %@", c.input, (unsigned long long)c.modifierFlags, NSStringFromSelector(c.action)];
        uint64_t rs = DMCSStateGet(&gCSRulesToken, kMSBDCSRulesState), w = DMCSStateGet(&gCSWantedToken, kMSBDCSWantedState);   // (as the apps read them)
        [o appendFormat:@"\n  published: wanted %llu, %u rules, generation %llu, %u run names", (unsigned long long)w, MSBDCSRulesCount(rs), (unsigned long long)MSBDCSRulesGen(rs), gCSRunNames];
        for (unsigned i = 0; i < MSBDCSRulesCount(rs); i++) {
            char name[96]; snprintf(name, sizeof name, kMSBDCSRuleStateFmt, i);
            uint64_t p = DMCSStateGet(&gCSRuleTokens[i], name);
            [o appendFormat:@"\n  state %u: 0x%llx (key 0x%lx mods 0x%llx on %d)", i, (unsigned long long)p, MSBDCSPackedUsage(p), MSBDCSPackedMods(p), MSBDCSPackedOn(p)];
        }
        DMLog(o);
    } else if ([cmd hasPrefix:@"cshort_"]) {
        NSInteger i = [[cmd substringFromIndex:7] integerValue];
        if (i >= 0 && i < (NSInteger)gCSRules.count) DMCSRunOnce((NSUInteger)i, kMSBDCSWaySpringBoard);
    }
}
#endif
// ==== END SECTION: CustomShortcuts.h ====

// ---- Stage Manager engine helpers (Cmd-Q) ----
static BOOL DMQuitCommandTabVisible(void) {
    id ct = DMSBManager("SBCommandTabController");
    if (!ct) return NO;
    if (MSBDAppLibraryIvarObj(ct, "_commandTabViewController") != nil) return YES;
    if (DMMSWHasMethod(object_getClass(ct), @"isVisible", @"B@:")) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"isVisible"));
    }
    return NO;
}
static BOOL DMQuitAppIsExcluded(SBApplication *app) {
    if (!app) return NO;
    NSString *bid = app.bundleIdentifier;
    return bid.length > 0 && MSBDQuitAppKeepsCmdQ(bid.UTF8String);
}
// The app in front on the iPad keeps Command-Q for itself (a virtual machine, a remote desktop) -- not while the keyboard is with a window or the desktop
// of another display: that one is meant, and nothing happened there (653).
static BOOL DMQuitIPadKeepsCmdQ(void) {
#if MSBD_EXT15
    if ((DM_EXT15 && MSBExt15KeyApp().length) || (DM_DISPDESK && (MSBDDisplayWinActiveNow() || MSBDSceneDeskBarOurs(nil)))) return NO;
#endif
    return !DMNativeActiveApp() && DMQuitAppIsExcluded(MSBDQuitAppInUse(DMActiveApp()));
}
static BOOL DMRunCommandQNow(void) {
    if (gStockBar || DMStockBarPending() || DMBeingSwitchedOff()) return NO;
    if (DMCSRecording() || MSBDKCYoursTakes(&gKCYours, kMSBDQuitHIDQ, kMSBDModCommand)) return NO;
    if (DMQuitCommandTabVisible()) return NO;
    id lm = DMSBManager("SBLockScreenManager");
    if (DMLockUp(lm) || DMCoverSheetShown() || DMSwitcherVisible()) return NO;
    if (DMGARefuses(@"Command-Q")) return NO;
    static CFTimeInterval lastAt = -100.0;
    CFTimeInterval now = CACurrentMediaTime();
#if MSBD_EXT15
    if (DM_EXT15) {   // (the iPadOS 15 TV desktop: the keyboard is with a window there -- that app quits, as its red light does; never the app in front on the iPad)
        NSString *tv = MSBExt15KeyApp();
        if (tv.length) {
            if (MSBDQuitAppKeepsCmdQ(tv.UTF8String)) return NO;
            if (now - lastAt < 0.25) return YES;
            lastAt = now;
            MSBExt15CloseOnTV(tv);
            return YES;
        }
    }
    // (our desktop or a window of ours is the active one on an external display: Finder does not quit, our other apps' window closes -- never the app
    //  that was in front before)
    DMNativeWindow *there = DM_DISPDESK ? MSBDDisplayWinActiveNow() : nil;
    if (there || (DM_DISPDESK && MSBDSceneDeskBarOurs(nil))) {
        if (!there || [there isKindOfClass:[DMFinderWindow class]]) return YES;
        if (now - lastAt >= 0.25) { lastAt = now; [there close]; }
        return YES;
    }
#endif
    DMNativeWindow *nw = DMNativeActiveApp();
    if (nw) {
        if ([nw isKindOfClass:[DMFinderWindow class]]) return NO;   // Mac Finder does not quit on Command-Q
        if (now - lastAt < 0.25) return YES;
        lastAt = now;
        [nw close];
        return YES;
    }
    SBApplication *app = MSBDQuitAppInUse(DMActiveApp());
    if (!app || DMQuitAppIsExcluded(app)) return NO;
    if (now - lastAt < 0.25) return YES;
    lastAt = now;
    DMForceQuit(app);
    return YES;
}
static BOOL DMSpringBoardTakesCmdQPresses(NSSet<UIPress *> *presses) {
    if (DMQuitCommandTabVisible()) return NO;
    for (UIPress *p in presses) {
        if (!p.key) continue;
        if (DMQuitIPadKeepsCmdQ()) continue;
        bool yours = MSBDKCYoursTakes(&gKCYours, kMSBDQuitHIDQ, kMSBDModCommand);
        if (MSBDQuitCmdQMatches((long)p.key.keyCode, p.key.charactersIgnoringModifiers.UTF8String, (unsigned long long)p.key.modifierFlags, yours, DMCSRecording())) {
            if (gOverlay) DMOverlayEscape(nil);
            return DMRunCommandQNow();
        }
    }
    return NO;
}
static void DMQuitPublishCmdQYours(void) {
    static int tok = NOTIFY_TOKEN_INVALID;
    if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(kMSBDQuitYoursState, &tok) != NOTIFY_STATUS_OK) { tok = NOTIFY_TOKEN_INVALID; return; }
    bool barListening = gQuitListens && !gStockBar && !DMStockBarPending() && !DMBeingSwitchedOff() && !MSBDGuidedAccessActive();   // (in a session nothing quits: its app gets the key, 701)
    uint64_t want = MSBDQuitStateWord(barListening, MSBDKCYoursTakes(&gKCYours, kMSBDQuitHIDQ, kMSBDModCommand));
    uint64_t cur = UINT64_MAX;
    if (notify_get_state(tok, &cur) == NOTIFY_STATUS_OK && cur == want) return;
    notify_set_state(tok, want);
    notify_post(kMSBDQuitYoursState);
}
// Started with the stock status bar, or switched off: the words that keep Command-Q, the custom shortcuts and the key tweaks' keys from the apps go. A word lives as
// long as any program looks at it, a respring too, and nobody took these back: in an app that ran on Command-Q did nothing, and a shortcut's keys were kept
// for a command that nobody runs (694).
static void DMKeysLetGo(void) { MSBDKeysLetGo(); }   // (common/KeysLetGo.h)
static void DMQuitInstallCmdQShortcut(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    static int fromAppTok = NOTIFY_TOKEN_INVALID, recTok = NOTIFY_TOKEN_INVALID, yoursTok = NOTIFY_TOKEN_INVALID, offTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(kMSBDQuitFromAppNote, &fromAppTok, dispatch_get_main_queue(), ^(int t) {
        MSBDIdleWakeAll();
        if (!DMHardwareKeyboardAttached() && !DMTestFlag("/tmp/macstatusbar-debug")) return;
        if (DMQuitCommandTabVisible()) return;
        if (DMQuitIPadKeepsCmdQ()) return;
        if (gOverlay) DMOverlayEscape(nil);
        (void)DMRunCommandQNow();
    });
    notify_register_dispatch(kMSBDCSRecordingNote, &recTok, dispatch_get_main_queue(), ^(int t) { DMQuitPublishCmdQYours(); });
    notify_register_dispatch(kMSBDKCYoursState, &yoursTok, dispatch_get_main_queue(), ^(int t) { DMQuitPublishCmdQYours(); });
    notify_register_dispatch(MSBD_GATE_STATE, &offTok, dispatch_get_main_queue(), ^(int t) { DMQuitPublishCmdQYours(); if (gCSStarted) { DMCSPublishStates(); DMKCYoursPublish(); } });   // (switched off, "Later": the root helper says so. Command-Q is the apps' own again from then on, not lost until the respring, 694)
    gQuitListens = YES;
    DMQuitPublishCmdQYours();
}
// ===== end Stage Manager engine helpers (Cmd-Q) =====

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDInputRouter.h) =======================================================
MSBD_INTERNAL void MSBDInput_MacPointerIconsInit(void) { %init(MacPointerIcons); }
MSBD_INTERNAL void MSBDInput_DMCSFrontChanged(void) { DMCSFrontChanged(); }
MSBD_INTERNAL void MSBDInput_DMCSKeyboardTick(void) { DMCSKeyboardTick(); }
MSBD_INTERNAL BOOL MSBDInput_DMCSRecording(void) { return DMCSRecording(); }
MSBD_INTERNAL NSString *MSBDInput_DMClipboardSummary(void) { return DMClipboardSummary(); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMCustomShortcutsDebug(NSString *cmd) { DMCustomShortcutsDebug(cmd); }
#endif
MSBD_INTERNAL void MSBDInput_DMCustomShortcutsStart(void) { DMCustomShortcutsStart(); }
MSBD_INTERNAL BOOL MSBDInput_DMDownloadsPanelTakesEsc(NSSet<UIPress *> *presses) { return DMDownloadsPanelTakesEsc(presses); }
MSBD_INTERNAL void MSBDInput_DMFolderBarInstall(void) { DMFolderBarInstall(); }
MSBD_INTERNAL void MSBDInput_DMHomeFolderTapInstall(void) { DMHomeFolderTapInstall(); }
MSBD_INTERNAL void MSBDInput_DMHookIconTap17Common(void) { DMHookIconTap17Common(); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMKCYoursNone(void) { DMKCYoursNone(); }
#endif
MSBD_INTERNAL void MSBDInput_DMKeyPilotOpenWatch(void) { DMKeyPilotOpenWatch(); }
#if DEBUG
MSBD_INTERNAL uint64_t MSBDInput_DMKeyboardSenderID(void) { return DMKeyboardSenderID(); }
#endif
MSBD_INTERNAL void MSBDInput_DMNativeHooksInit(void) { DMNativeHooksInit(); }
MSBD_INTERNAL void MSBDInput_DMNativeLayout(DMNativeWindow *w, NSString *name) { DMNativeLayout(w, name); }
MSBD_INTERNAL void MSBDInput_DMNativeSysGesturesInit(void) { DMNativeSysGesturesInit(); }
MSBD_INTERNAL void MSBDInput_DMPointerAnimSync(BOOL macPointer, NSString *why) { DMPointerAnimSync(macPointer, why); }
MSBD_INTERNAL void MSBDInput_DMPointerBridgeStart(void) { DMPointerBridgeStart(); }
MSBD_INTERNAL void MSBDInput_DMPointerBridgeWake(void) { DMPointerBridgeWake(); }
MSBD_INTERNAL void MSBDInput_DMPointerPullInit(void) { DMPointerPullInit(); }
MSBD_INTERNAL void MSBDInput_DMPtrHoverSeen(UIHoverGestureRecognizer *g, BOOL learn) { DMPtrHoverSeen(g, learn); }
MSBD_INTERNAL int MSBDInput_DMPtrIPadNative(CGPoint g, CGPoint *n) { return DMPtrIPadNative(g, n); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMPtrInfo(void) { DMPtrInfo(); }
#endif
MSBD_INTERNAL CFTimeInterval MSBDInput_DMPtrOtherDisplayAt(void) { return DMPtrOtherDisplayAt(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDInput_DMPtrShakeTrigger(NSString *cmd) { return DMPtrShakeTrigger(cmd); }
#endif
MSBD_INTERNAL void MSBDInput_DMPtrStart(void) { DMPtrStart(); }
MSBD_INTERNAL void MSBDInput_DMQuitInstallCmdQShortcut(void) { DMQuitInstallCmdQShortcut(); }
MSBD_INTERNAL void MSBDInput_DMQuitPublishCmdQYours(void) { DMQuitPublishCmdQYours(); }
MSBD_INTERNAL void MSBDInput_DMKeysLetGo(void) { DMKeysLetGo(); }
MSBD_INTERNAL void MSBDInput_DMRZGripDrag(CGPoint p, UIScreen *s, UIGestureRecognizerState st) { DMRZGripDrag(p, s, st); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMRZInfo(void) { DMRZInfo(); }
#endif
MSBD_INTERNAL void MSBDInput_DMScrollTurnInit(void) { DMScrollTurnInit(); }
#if DEBUG
MSBD_INTERNAL long MSBDInput_DMScrollTurnOverridden(id self, SEL _cmd) { return DMScrollTurnOverridden(self, _cmd); }
#endif
MSBD_INTERNAL void MSBDInput_DMScrollTurnWindowClass(Class sub) { DMScrollTurnWindowClass(sub); }
MSBD_INTERNAL void MSBDInput_DMSendShortcut(uint32_t usage, BOOL shift) { DMSendShortcut(usage, shift); }
MSBD_INTERNAL BOOL MSBDInput_DMSpringBoardTakesCmdQPresses(NSSet<UIPress *> *presses) { return DMSpringBoardTakesCmdQPresses(presses); }
MSBD_INTERNAL void MSBDInput_DMSysTouch(CGPoint screenPoint, DMTouchPhase phase) { DMSysTouch(screenPoint, phase); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase) { DMSysTouchN(points, count, phase); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMSysTouchSecondUp(CGPoint p) { DMSysTouchSecondUp(p); }
#endif
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordBehindSM(NSString *key) { return DMTitleRecordBehindSM(key); }
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordBehindView(UIView *v) { return DMTitleRecordBehindView(v); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordEngineTo(UIView *v, CGRect to) { DMTitleRecordEngineTo(v, to); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopSM(NSString *smKey, CGRect wasFrame, CGRect newFrame) { DMTitleRecordFollowDesktopSM(smKey, wasFrame, newFrame); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopSMLayouts(NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSValue *> *wasFrames, id stage) { DMTitleRecordFollowDesktopSMLayouts(layouts, wasFrames, stage); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame) { DMTitleRecordFollowDesktopView(v, wasFrame, newFrame); }
MSBD_INTERNAL NSValue *MSBDInput_DMTitleRecordHeldSM(NSString *key, CGRect now) { return DMTitleRecordHeldSM(key, now); }
MSBD_INTERNAL NSValue *MSBDInput_DMTitleRecordHeldView(UIView *v, CGRect now, NSString *who) { return DMTitleRecordHeldView(v, now, who); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordMovedSM(NSString *key) { DMTitleRecordMovedSM(key); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordMovedView(UIView *v) { DMTitleRecordMovedView(v); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to) { DMTitleRecordNativeTo(w, to); }
MSBD_INTERNAL BOOL MSBDInput_DMTitleRecordSMAny(void) { return DMTitleRecordSMAny(); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMAt(NSString *key, id stage, CGRect to, CGRect fill) { DMTitleRecordSMAt(key, stage, to, fill); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMPlan(NSDictionary *plan, id stage) { DMTitleRecordSMPlan(plan, stage); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordSMTo(NSString *key, id stage, CGRect to) { DMTitleRecordSMTo(key, stage, to); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordSnapSettledSM(NSString *smKey, CGRect finalWindowFrame) { DMTitleRecordSnapSettledSM(smKey, finalWindowFrame); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordSnapSettledView(UIView *v, CGRect finalFrame) { DMTitleRecordSnapSettledView(v, finalFrame); }
MSBD_INTERNAL void MSBDInput_DMTitleRecordView(UIView *v, CGRect now, CGRect to, CGRect fill, BOOL behindDock) { DMTitleRecordView(v, now, to, fill, behindDock); }
MSBD_INTERNAL uint64_t MSBDInput_DMTouchscreenSenderID(void *client) { return DMTouchscreenSenderID(client); }
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteActive(NSString *bundleID, NSString *smKey) { DMWinPrevNoteActive(bundleID, smKey); }
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteSM(NSString *key, id stage) { DMWinPrevNoteSM(key, stage); }
MSBD_INTERNAL void MSBDInput_DMWinPrevNoteView(UIView *v, BOOL tiledNow, CGRect now) { DMWinPrevNoteView(v, tiledNow, now); }
MSBD_INTERNAL BOOL MSBDInput_DMWinTiledEngine(CGRect f) { return DMWinTiledEngine(f); }
MSBD_INTERNAL void MSBDInput_DMTileNote(UIView *v, CGRect before, CGRect to) { DMTileNote(v, before, to); }
MSBD_INTERNAL void MSBDInput_DMTileNoteSM(NSString *key, id stage, CGRect before, CGRect to) { DMTileNoteSM(key, stage, before, to); }
MSBD_INTERNAL CGRect MSBDInput_DMTileWasBefore(UIView *v, CGRect before) { return DMTileWasBefore(v, before); }
MSBD_INTERNAL CGRect MSBDInput_DMTileWasBeforeSM(NSString *key, id stage, CGRect before) { return DMTileWasBeforeSM(key, stage, before); }
MSBD_INTERNAL NSString *MSBDInput_DMWindowAPIBusyWhyPassing(BOOL *passing) { return DMWindowAPIBusyWhyPassing(passing); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMWindowAPITestCall(NSString *what) { DMWindowAPITestCall(what); }
#endif
MSBD_INTERNAL void MSBDInput_DMWindowKeysApply(void) { DMWindowKeysApply(); }
#if DEBUG
MSBD_INTERNAL void MSBDInput_DMWindowKeysDebug(NSString *cmd) { DMWindowKeysDebug(cmd); }
#endif
MSBD_INTERNAL void MSBDInput_DMWindowKeysPublish(void) { DMWindowKeysPublish(); }
MSBD_INTERNAL __typeof__(gDMPointerAttached) *MSBDInput_gDMPointerAttached_ref(void) { return &gDMPointerAttached; }
MSBD_INTERNAL __typeof__(gDMPtrAnimRemoving) *MSBDInput_gDMPtrAnimRemoving_ref(void) { return &gDMPtrAnimRemoving; }
MSBD_INTERNAL __typeof__(gDMPtrAnyAt) *MSBDInput_gDMPtrAnyAt_ref(void) { return &gDMPtrAnyAt; }
MSBD_INTERNAL __typeof__(gDMPtrRegion) *MSBDInput_gDMPtrRegion_ref(void) { return &gDMPtrRegion; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMScrollTurnOwnOverridden) *MSBDInput_gDMScrollTurnOwnOverridden_ref(void) { return &gDMScrollTurnOwnOverridden; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMScrollTurnOwnWindowOrient) *MSBDInput_gDMScrollTurnOwnWindowOrient_ref(void) { return &gDMScrollTurnOwnWindowOrient; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMScrollTurnTestOff) *MSBDInput_gDMScrollTurnTestOff_ref(void) { return &gDMScrollTurnTestOff; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMSysTouchExtraMask) *MSBDInput_gDMSysTouchExtraMask_ref(void) { return &gDMSysTouchExtraMask; }
#endif
MSBD_INTERNAL __typeof__(gDMSysTouchIdentity) *MSBDInput_gDMSysTouchIdentity_ref(void) { return &gDMSysTouchIdentity; }
MSBD_INTERNAL __typeof__(gDMSysTouchIndex) *MSBDInput_gDMSysTouchIndex_ref(void) { return &gDMSysTouchIndex; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMSysTouchNativeZero) *MSBDInput_gDMSysTouchNativeZero_ref(void) { return &gDMSysTouchNativeZero; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gSysTouchSenderOverride) *MSBDInput_gSysTouchSenderOverride_ref(void) { return &gSysTouchSenderOverride; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(o_DMScrollDeltaToFixed) *MSBDInput_o_DMScrollDeltaToFixed_ref(void) { return &o_DMScrollDeltaToFixed; }
#endif
