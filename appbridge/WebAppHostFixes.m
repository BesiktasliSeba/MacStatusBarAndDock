// WebAppHostFixes.m -- 1.9.1 (375): runtime fixes inside web apps' host process (local.webapp.<hex>) without rebuilding the pinned engine:
//  1. Leaving fullscreen video with AVKit's top-left X button exits fullscreen without pausing playback (Pause in fullscreen still pauses).
//  2. Two-finger trackpad / wheel scrolling never triggers the outer pull-to-refresh reload spinner (finger pull-to-refresh from top stays).
//  3. With a hardware keyboard or pointer active, pointer/hover media queries report desktop Fine|Hover (reverting to Coarse when touch-only,
//     0 timers at rest), and hardware Return runs insertText:@"\n" synchronously inside ChildView's key turn so keydown.preventDefault()
//     submits chat inputs without inserting a newline while Shift-Return makes a new line.
//  4. 1.9.1.1 (405): UIKit's keyboard housekeeping writing-direction calls never edit the page while another app is focused or when the
//     direction does not change (keys typed beside / over a web app reached its field as beforeinput + input events).
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <time.h>
#if !defined(MSBD_WA_HOST_MACTEST)
#import <substrate.h>
#endif
#include "../common/WebAppHostFixes.h"

static void MABWAHostHookMethod(Class cls, SEL sel, IMP rep, IMP *origOut) {
    if (!cls || !sel || !rep) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
#if defined(MSBD_WA_HOST_MACTEST)
    IMP prev = method_setImplementation(m, rep);
    if (origOut) *origOut = prev;
#else
    MSHookMessageEx(cls, sel, rep, origOut);
#endif
}

static double MABWAHostNowSeconds(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) == 0) return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
    return (double)CFAbsoluteTimeGetCurrent();
}

static Class MABWAHostFindClass(const char *const *names) {
    for (int i = 0; names[i]; i++) {
        Class c = objc_getClass(names[i]);
        if (c) return c;
    }
    return Nil;
}

// ---- Item 1: fullscreen video X exit keeps playback running --------------------------------------------------------------------------------
static BOOL gWAFSHooked = NO;
static int gWAFSSuppressPause = 0;
static double gWAFSSuppressDeadline = 0.0;
static BOOL (*oWAFSShouldExit)(id, SEL, id, NSInteger);
static void (*oWAFSPause)(id, SEL);
static void (*oWAFSTearDown)(id, SEL);
static void (*oWAFSEnterWithState)(id, SEL, id);

static BOOL hWAFSShouldExit(id self, SEL _cmd, id pvc, NSInteger reason) {
    int suppress = 0;
    long mapped = MSBDWAHostRemapFullscreenExitReason((long)reason, &suppress);
    if (suppress) {
        gWAFSSuppressPause = 1;
        gWAFSSuppressDeadline = MABWAHostNowSeconds() + MSBD_WA_FS_DISMISS_PAUSE_GUARD_SEC;
    }
    return oWAFSShouldExit ? oWAFSShouldExit(self, _cmd, pvc, (NSInteger)mapped) : NO;
}
static void hWAFSPause(id self, SEL _cmd) {
    if (MSBDWAHostShouldSuppressPause(gWAFSSuppressPause, MABWAHostNowSeconds(), gWAFSSuppressDeadline)) return;
    gWAFSSuppressPause = 0;
    if (oWAFSPause) oWAFSPause(self, _cmd);
}
static void hWAFSTearDown(id self, SEL _cmd) {
    gWAFSSuppressPause = 0;
    gWAFSSuppressDeadline = 0.0;
    if (oWAFSTearDown) oWAFSTearDown(self, _cmd);
}
static void hWAFSEnterWithState(id self, SEL _cmd, id state) {
    gWAFSSuppressPause = 0;
    gWAFSSuppressDeadline = 0.0;
    if (oWAFSEnterWithState) oWAFSEnterWithState(self, _cmd, state);
}

// ---- Item 8: indirect trackpad / wheel scrolling never triggers pull-to-refresh ------------------------------------------------------------
static BOOL gWAScrollRecogHooked = NO;
static BOOL gWAContentViewHooked = NO;
static BOOL (*oWAScrollIsContinuous)(id, SEL);
static void (*oWATrackpadBegin)(id, SEL, CGPoint, NSUInteger);   // (Reynard 0.26.0 names the device category too)
static void (*oWATrackpadUpdate)(id, SEL, CGPoint);
static void (*oWATrackpadEnd)(id, SEL);
static void (*oWATrackpadCancel)(id, SEL);

static void MABWAHostSyncInputCapabilities(BOOL forcePush);

static BOOL hWAScrollIsContinuous(id self, SEL _cmd) {
    MABWAHostSyncInputCapabilities(NO);
    if (!MSBDWAHostAllowIndirectPullToRefresh(1)) return NO;
    return oWAScrollIsContinuous ? oWAScrollIsContinuous(self, _cmd) : NO;
}
static void hWATrackpadBegin(id self, SEL _cmd, CGPoint delta, NSUInteger category) {
    if (!MSBDWAHostAllowIndirectPullToRefresh(1)) return;
    if (oWATrackpadBegin) oWATrackpadBegin(self, _cmd, delta, category);
}
static void hWATrackpadUpdate(id self, SEL _cmd, CGPoint delta) {
    if (!MSBDWAHostAllowIndirectPullToRefresh(1)) return;
    if (oWATrackpadUpdate) oWATrackpadUpdate(self, _cmd, delta);
}
static void hWATrackpadEnd(id self, SEL _cmd) {
    if (!MSBDWAHostAllowIndirectPullToRefresh(1)) return;
    if (oWATrackpadEnd) oWATrackpadEnd(self, _cmd);
}
static void hWATrackpadCancel(id self, SEL _cmd) {
    if (!MSBDWAHostAllowIndirectPullToRefresh(1)) return;
    if (oWATrackpadCancel) oWATrackpadCancel(self, _cmd);
}

// ---- Item 9A: live pointer/hover capabilities for hardware keyboard and pointer (0 timers at rest) -----------------------------------------
static BOOL gWARuntimeHooked = NO;
static BOOL gWADispatcherHooked = NO;
static BOOL gWARuntimeActivated = NO;
static const char kWAAttachedGeckoKey = 0;
static __unsafe_unretained id gWARuntimeWrapper = nil;
static id gWARuntimeGecko = nil;
static int gWALastPrimary = -1;
static int gWALastAll = -1;
static BOOL gWAMainReady = NO;

#if defined(MSBD_WA_HOST_MACTEST)
static int gWATestOverrideActive = 0;
static int gWATestHasHwKbd = 0;
static int gWATestHasPointer = 0;
#endif

static void MABWAHostReadInputDevices(int *outHwKbd, int *outPtr) {
#if defined(MSBD_WA_HOST_MACTEST)
    if (gWATestOverrideActive) {
        if (outHwKbd) *outHwKbd = gWATestHasHwKbd;
        if (outPtr) *outPtr = gWATestHasPointer;
        return;
    }
#endif
    int hwKbd = 0, ptr = 0;
    Class clsKbd = objc_getClass("GCKeyboard");
    SEL selCoal = sel_registerName("coalescedKeyboard");
    if (clsKbd && [clsKbd respondsToSelector:selCoal]) {
        id ck = ((id (*)(id, SEL))objc_msgSend)(clsKbd, selCoal);
        if (ck) hwKbd = 1;
    }
    Class clsMouse = objc_getClass("GCMouse");
    SEL selMice = sel_registerName("mice");
    if (clsMouse && [clsMouse respondsToSelector:selMice]) {
        id mice = ((id (*)(id, SEL))objc_msgSend)(clsMouse, selMice);
        if ([mice isKindOfClass:[NSArray class]] && [(NSArray *)mice count] > 0) ptr = 1;
    }
    if (!hwKbd && gWAMainReady) {
        Class clsApp = objc_getClass("UIApplication");
        SEL selSharedApp = sel_registerName("sharedApplication");
        id app = (clsApp && [clsApp respondsToSelector:selSharedApp]) ? ((id (*)(id, SEL))objc_msgSend)(clsApp, selSharedApp) : nil;
        if (app) {
            Class clsUIKbd = objc_getClass("UIKeyboardImpl");
            SEL selShared = sel_registerName("sharedInstance");
            SEL selHwMode = sel_registerName("isInHardwareKeyboardMode");
            id impl = (clsUIKbd && [clsUIKbd respondsToSelector:selShared]) ? ((id (*)(id, SEL))objc_msgSend)(clsUIKbd, selShared) : nil;
            if (impl && [impl respondsToSelector:selHwMode] && ((BOOL (*)(id, SEL))objc_msgSend)(impl, selHwMode)) hwKbd = 1;
        }
    }
    if (outHwKbd) *outHwKbd = hwKbd;
    if (outPtr) *outPtr = ptr;
}

static void MABWAHostSyncInputCapabilities(BOOL forcePush) {
    int hwKbd = 0, ptr = 0, primary = 0, all = 0;
    MABWAHostReadInputDevices(&hwKbd, &ptr);
    MSBDWAHostPointerCapabilities(hwKbd, ptr, &primary, &all);
    setenv(MSBD_WA_HOST_DESKTOP_INPUT_ENV, (hwKbd || ptr) ? "1" : "0", 1);
    if (!gWARuntimeActivated || !gWARuntimeGecko) return;
    if (!forcePush && primary == gWALastPrimary && all == gWALastAll) return;
    SEL selDispatch = sel_registerName("dispatchToGecko:message:callback:");
    if (![gWARuntimeGecko respondsToSelector:selDispatch]) return;
    gWALastPrimary = primary;
    gWALastAll = all;
    NSDictionary *prefs = @{
        @"ui.primaryPointerCapabilities": @(primary),
        @"ui.allPointerCapabilities": @(all),
    };
    ((void (*)(id, SEL, id, id, id))objc_msgSend)(gWARuntimeGecko, selDispatch, @"GeckoView:SetDefaultPrefs", prefs, nil);
}

// (570: WebAppNotify.m sends one message over the same line; nil before the engine listens)
id MABWAHostRuntimeGecko(void);
id MABWAHostRuntimeGecko(void) { return gWARuntimeActivated ? gWARuntimeGecko : nil; }

static id (*oWARuntimeDispatcher)(id, SEL);
static void (*oWAWrapperAttach)(id, SEL, id);
static void (*oWAWrapperActivate)(id, SEL);

static id hWARuntimeDispatcher(id self, SEL _cmd) {
    id w = oWARuntimeDispatcher ? oWARuntimeDispatcher(self, _cmd) : nil;
    if (w) gWARuntimeWrapper = w;
    return w;
}
static void hWAWrapperAttach(id self, SEL _cmd, id gecko) {
    if (oWAWrapperAttach) oWAWrapperAttach(self, _cmd, gecko);
    objc_setAssociatedObject(self, &kWAAttachedGeckoKey, gecko, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (self == gWARuntimeWrapper) {
        gWARuntimeGecko = gecko;
        if (!gecko) gWARuntimeActivated = NO;
    }
}
static void hWAWrapperActivate(id self, SEL _cmd) {
    if (oWAWrapperActivate) oWAWrapperActivate(self, _cmd);
    id gecko = objc_getAssociatedObject(self, &kWAAttachedGeckoKey);
    if (!gecko) return;
    BOOL isRuntime = (self == gWARuntimeWrapper);
    if (!isRuntime) {
        SEL selHas = sel_registerName("hasListener:");
        if ([gecko respondsToSelector:selHas])
            isRuntime = ((BOOL (*)(id, SEL, id))objc_msgSend)(gecko, selHas, @"GeckoView:SetDefaultPrefs");
    }
    if (isRuntime) {
        gWARuntimeWrapper = self;
        gWARuntimeGecko = gecko;
        gWARuntimeActivated = YES;
        MABWAHostSyncInputCapabilities(YES);
    }
}

// ---- Item 9B: post-keydown synchronous insertText:@"\n" during ChildView physical key turns -----------------------------------------------
static BOOL gWAChildKeyHooked = NO;
static BOOL gWAUIKbdHooked = NO;
static int gWAKeyTurnDepth = 0;
static int gWAInterpretingIMDepth = 0;
static BOOL gWASuppressedIMReturn = NO;
static __unsafe_unretained id gWAActiveChildView = nil;

static void (*oWAChildHandleKeyUI)(id, SEL, id);
static void (*oWAChildHandleWeb)(id, SEL, id);
static void (*oWAChildHandleWebAsync)(id, SEL, id, id);
static BOOL (*oWAKbdHandleIMCmd)(id, SEL);
static void (*oWAKbdAddInputString)(id, SEL, NSString *, NSUInteger, id);

static void hWAChildHandleKeyUI(id self, SEL _cmd, id event) {
    SEL selHid = sel_registerName("_hidEvent");
    if (event && [event respondsToSelector:selHid] && ((void *(*)(id, SEL))objc_msgSend)(event, selHid) != NULL)
        MABWAHostSyncInputCapabilities(NO);
    if (oWAChildHandleKeyUI) oWAChildHandleKeyUI(self, _cmd, event);
}
static void hWAChildHandleWeb(id self, SEL _cmd, id webEvent) {
    MABWAHostSyncInputCapabilities(NO);
    id prevView = gWAActiveChildView;
    gWAActiveChildView = self;
    gWAKeyTurnDepth++;
    @try {
        if (oWAChildHandleWeb) oWAChildHandleWeb(self, _cmd, webEvent);
    } @finally {
        gWAKeyTurnDepth--;
        gWAActiveChildView = prevView;
    }
}
static void hWAChildHandleWebAsync(id self, SEL _cmd, id webEvent, id completion) {
    MABWAHostSyncInputCapabilities(NO);
    id prevView = gWAActiveChildView;
    gWAActiveChildView = self;
    gWAKeyTurnDepth++;
    @try {
        if (oWAChildHandleWebAsync) oWAChildHandleWebAsync(self, _cmd, webEvent, completion);
    } @finally {
        gWAKeyTurnDepth--;
        gWAActiveChildView = prevView;
    }
}
static BOOL hWAKbdHandleIMCmd(id self, SEL _cmd) {
    if (gWAKeyTurnDepth <= 0 || !gWAActiveChildView)
        return oWAKbdHandleIMCmd ? oWAKbdHandleIMCmd(self, _cmd) : NO;
    BOOL prevSup = gWASuppressedIMReturn;
    gWASuppressedIMReturn = NO;
    gWAInterpretingIMDepth++;
    BOOL handled = NO;
    @try {
        handled = oWAKbdHandleIMCmd ? oWAKbdHandleIMCmd(self, _cmd) : NO;
        if (gWASuppressedIMReturn) handled = NO;
    } @finally {
        gWAInterpretingIMDepth--;
        gWASuppressedIMReturn = prevSup;
    }
    return handled;
}
static void hWAKbdAddInputString(id self, SEL _cmd, NSString *str, NSUInteger flags, id hint) {
    id child = gWAActiveChildView;
    if (gWAKeyTurnDepth > 0 && child && [str isKindOfClass:[NSString class]]) {
        SEL selMarked = sel_registerName("hasMarkedText");
        SEL selInsert = sel_registerName("insertText:");
        int marked = ([child respondsToSelector:selMarked] && ((BOOL (*)(id, SEL))objc_msgSend)(child, selMarked)) ? 1 : 0;
        const char *utf8 = str.UTF8String;
        int hasHint = (hint != nil) ? 1 : 0;
        if (gWAInterpretingIMDepth > 0
            && MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, marked, utf8, (unsigned long)flags, hasHint)) {
            gWASuppressedIMReturn = YES;
            return;
        }
        if (gWAInterpretingIMDepth == 0 && [child respondsToSelector:selInsert]
            && MSBDWAHostShouldSyncHardwareReturnInsert(1, marked, utf8, (unsigned long)flags, hasHint)) {
            ((void (*)(id, SEL, id))objc_msgSend)(child, selInsert, @"\n");
            return;
        }
    }
    if (oWAKbdAddInputString) oWAKbdAddInputString(self, _cmd, str, flags, hint);
}

// ---- Item 405: writing-direction housekeeping from UIKit's keyboard never reaches the page unless it changes something --------------------
static BOOL gWAChildDirHooked = NO;
static void (*oWAChildSetDir)(id, SEL, NSInteger, id);

static long MABWAHostViewSceneState(id view) {
    SEL selWin = sel_registerName("window");
    id win = [view respondsToSelector:selWin] ? ((id (*)(id, SEL))objc_msgSend)(view, selWin) : nil;
    SEL selScene = sel_registerName("windowScene");
    id scene = (win && [win respondsToSelector:selScene]) ? ((id (*)(id, SEL))objc_msgSend)(win, selScene) : nil;
    SEL selAct = sel_registerName("activationState");
    if (!scene || ![scene respondsToSelector:selAct]) return kMSBDWASceneUnknown;
    return (long)((NSInteger (*)(id, SEL))objc_msgSend)(scene, selAct);
}
static void hWAChildSetDir(id self, SEL _cmd, NSInteger dir, id range) {
    long scene = MABWAHostViewSceneState(self);
    int empty = 0;
    long cur = kMSBDWADirNatural;
    if ((dir == kMSBDWADirLTR || dir == kMSBDWADirRTL) && (scene == kMSBDWASceneUnknown || scene == kMSBDWASceneForegroundActive)) {
        SEL selRange = sel_registerName("selectedTextRange");
        id sel = [self respondsToSelector:selRange] ? ((id (*)(id, SEL))objc_msgSend)(self, selRange) : nil;
        SEL selEmpty = sel_registerName("isEmpty");
        empty = (sel && [sel respondsToSelector:selEmpty] && ((BOOL (*)(id, SEL))objc_msgSend)(sel, selEmpty)) ? 1 : 0;
        SEL selStart = sel_registerName("start");
        id start = (empty && [sel respondsToSelector:selStart]) ? ((id (*)(id, SEL))objc_msgSend)(sel, selStart) : nil;
        SEL selDirAt = sel_registerName("baseWritingDirectionForPosition:inDirection:");
        if (start && [self respondsToSelector:selDirAt])
            cur = (long)((NSInteger (*)(id, SEL, id, NSInteger))objc_msgSend)(self, selDirAt, start, (NSInteger)0);
    }
    if (!MSBDWAHostShouldForwardWritingDirection((long)dir, cur, empty, scene)) return;
    if (oWAChildSetDir) oWAChildSetDir(self, _cmd, dir, range);
}

// ---- Hook installation (idempotent; pure ObjC runtime calls, safe before and after UIApplicationMain) --------------------------------------
static BOOL MABWAHostInstallHooks(void) {
    if (!gWAFSHooked) {
        Class c = objc_getClass("GeckoVideoFullscreenSupport");
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("playerViewController:shouldExitFullScreenWithReason:"), (IMP)hWAFSShouldExit, (IMP *)&oWAFSShouldExit);
            MABWAHostHookMethod(c, sel_registerName("pause"), (IMP)hWAFSPause, (IMP *)&oWAFSPause);
            MABWAHostHookMethod(c, sel_registerName("tearDown"), (IMP)hWAFSTearDown, (IMP *)&oWAFSTearDown);
            MABWAHostHookMethod(c, sel_registerName("enterWithState:"), (IMP)hWAFSEnterWithState, (IMP *)&oWAFSEnterWithState);
            gWAFSHooked = (oWAFSShouldExit != NULL && oWAFSPause != NULL);
        }
    }
    if (!gWAScrollRecogHooked) {
        Class c = objc_getClass("GeckoScrollGestureRecognizer");
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("isContinuousScroll"), (IMP)hWAScrollIsContinuous, (IMP *)&oWAScrollIsContinuous);
            gWAScrollRecogHooked = (oWAScrollIsContinuous != NULL);
        }
    }
    if (!gWAContentViewHooked) {
        static const char *const kWCVNames[] = { "Reynard.WebContentView", "_TtC7Reynard14WebContentView", NULL };
        Class c = MABWAHostFindClass(kWCVNames);
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("trackpadScrollDidBegin:deviceCategory:"), (IMP)hWATrackpadBegin, (IMP *)&oWATrackpadBegin);
            MABWAHostHookMethod(c, sel_registerName("trackpadScrollDidUpdate:"), (IMP)hWATrackpadUpdate, (IMP *)&oWATrackpadUpdate);
            MABWAHostHookMethod(c, sel_registerName("trackpadScrollDidEnd"), (IMP)hWATrackpadEnd, (IMP *)&oWATrackpadEnd);
            MABWAHostHookMethod(c, sel_registerName("trackpadScrollDidCancel"), (IMP)hWATrackpadCancel, (IMP *)&oWATrackpadCancel);
            gWAContentViewHooked = (oWATrackpadBegin != NULL);
        }
    }
    if (!gWARuntimeHooked) {
        static const char *const kRTNames[] = { "GeckoView.GeckoRuntimeImpl", "_TtC9GeckoView16GeckoRuntimeImpl", NULL };
        Class c = MABWAHostFindClass(kRTNames);
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("runtimeDispatcher"), (IMP)hWARuntimeDispatcher, (IMP *)&oWARuntimeDispatcher);
            gWARuntimeHooked = (oWARuntimeDispatcher != NULL);
        }
    }
    if (!gWADispatcherHooked) {
        static const char *const kEDNames[] = { "GeckoView.GeckoEventDispatcherWrapper", "_TtC9GeckoView27GeckoEventDispatcherWrapper", NULL };
        Class c = MABWAHostFindClass(kEDNames);
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("attach:"), (IMP)hWAWrapperAttach, (IMP *)&oWAWrapperAttach);
            MABWAHostHookMethod(c, sel_registerName("activate"), (IMP)hWAWrapperActivate, (IMP *)&oWAWrapperActivate);
            gWADispatcherHooked = (oWAWrapperAttach != NULL && oWAWrapperActivate != NULL);
        }
    }
    if (!gWAChildKeyHooked) {
        Class c = objc_getClass("ChildView");
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("_handleKeyUIEvent:"), (IMP)hWAChildHandleKeyUI, (IMP *)&oWAChildHandleKeyUI);
            MABWAHostHookMethod(c, sel_registerName("handleKeyWebEvent:"), (IMP)hWAChildHandleWeb, (IMP *)&oWAChildHandleWeb);
            MABWAHostHookMethod(c, sel_registerName("handleKeyWebEvent:withCompletionHandler:"), (IMP)hWAChildHandleWebAsync, (IMP *)&oWAChildHandleWebAsync);
            gWAChildKeyHooked = (oWAChildHandleWeb != NULL || oWAChildHandleWebAsync != NULL);
        }
    }
    if (!gWAChildDirHooked) {
        Class c = objc_getClass("ChildView");
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("setBaseWritingDirection:forRange:"), (IMP)hWAChildSetDir, (IMP *)&oWAChildSetDir);
            gWAChildDirHooked = (oWAChildSetDir != NULL);
        }
    }
    if (!gWAUIKbdHooked) {
        Class c = objc_getClass("UIKeyboardImpl");
        if (c) {
            MABWAHostHookMethod(c, sel_registerName("handleKeyInputMethodCommandForCurrentEvent"), (IMP)hWAKbdHandleIMCmd, (IMP *)&oWAKbdHandleIMCmd);
            MABWAHostHookMethod(c, sel_registerName("addInputString:withFlags:withInputManagerHint:"), (IMP)hWAKbdAddInputString, (IMP *)&oWAKbdAddInputString);
            gWAUIKbdHooked = (oWAKbdAddInputString != NULL);
        }
    }
    return gWAFSHooked && gWAScrollRecogHooked && gWAContentViewHooked && gWADispatcherHooked && gWAChildKeyHooked && gWAChildDirHooked
        && gWAUIKbdHooked;
}

static NSString *MABWAHostNotificationName(const char *sym, NSString *fallback) {
    void *p = dlsym(RTLD_DEFAULT, sym);
    if (p) {
        NSString *val = *(__unsafe_unretained NSString *const *)p;
        if ([val isKindOfClass:[NSString class]] && val.length) return val;
    }
    return fallback;
}

static void MABWAHostObserveInputs(void) {
    static BOOL observing = NO;
    if (observing) return;
    observing = YES;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    struct { const char *sym; NSString *fallback; } const notes[] = {
        { "GCKeyboardDidConnectNotification",    @"GCKeyboardDidConnectNotification" },
        { "GCKeyboardDidDisconnectNotification", @"GCKeyboardDidDisconnectNotification" },
        { "GCMouseDidConnectNotification",       @"GCMouseDidConnectNotification" },
        { "GCMouseDidDisconnectNotification",    @"GCMouseDidDisconnectNotification" },
        { "UIKeyboardDidShowNotification",       @"UIKeyboardDidShowNotification" },
        { "UIKeyboardDidHideNotification",       @"UIKeyboardDidHideNotification" },
        { "UIApplicationDidBecomeActiveNotification", @"UIApplicationDidBecomeActiveNotification" },
        { "UISceneDidActivateNotification",      @"UISceneDidActivateNotification" },
    };
    for (size_t i = 0; i < sizeof(notes) / sizeof(notes[0]); i++) {
        NSString *name = MABWAHostNotificationName(notes[i].sym, notes[i].fallback);
        [nc addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(__unused NSNotification *n) {
            MABWAHostSyncInputCapabilities(NO);
        }];
    }
    if (!MABWAHostInstallHooks()) {
        __block id tok = nil;
        tok = [nc addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(__unused NSNotification *n) {
            if (MABWAHostInstallHooks() && tok) {
                [[NSNotificationCenter defaultCenter] removeObserver:tok];
                tok = nil;
            }
        }];
    }
}

#if !defined(MSBD_WA_HOST_MACTEST)
__attribute__((constructor))
static void MABWAHostInit(void) {
    CFBundleRef mainBundle = CFBundleGetMainBundle();
    CFStringRef bidRef = mainBundle ? CFBundleGetIdentifier(mainBundle) : NULL;
    char bid[128];
    if (!bidRef || !CFStringGetCString(bidRef, bid, sizeof bid, kCFStringEncodingUTF8)) return;
    if (!MSBDWAHostIsWebAppBundleID(bid)) return;
    setenv(MSBD_WA_HOST_DESKTOP_INPUT_ENV, "0", 1);
    MABWAHostInstallHooks();
    dispatch_async(dispatch_get_main_queue(), ^{
        gWAMainReady = YES;
        MABWAHostInstallHooks();
        MABWAHostObserveInputs();
        MABWAHostSyncInputCapabilities(NO);
    });
}
#else
void MABWAHostTestInstall(void);
void MABWAHostTestSetInputs(int hwKbd, int ptr);
void MABWAHostTestResetPauseGuard(void);

void MABWAHostTestInstall(void) {
    gWAMainReady = YES;
    MABWAHostInstallHooks();
    MABWAHostObserveInputs();
}
void MABWAHostTestSetInputs(int hwKbd, int ptr) {
    gWATestOverrideActive = 1;
    gWATestHasHwKbd = hwKbd;
    gWATestHasPointer = ptr;
}
void MABWAHostTestResetPauseGuard(void) {
    gWAFSSuppressPause = 0;
    gWAFSSuppressDeadline = 0.0;
}
#endif
