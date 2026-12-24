// test-webapphostfixes.m -- 1.9.1 (375): Mac unit + mock runtime test for common/WebAppHostFixes.h and appbridge/WebAppHostFixes.m
// (Items 1, 8, 9: fullscreen video X exit, indirect trackpad scroll pull-to-refresh block, live pointer/hover capabilities and synchronous
// hardware Return newline delivery; 1.9.1.1 item 405: keyboard writing-direction housekeeping never edits the page needlessly). Compiled under -Wall -Wextra -Werror and -fsanitize=address,undefined.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MSBD_WA_HOST_MACTEST 1
#include "../appbridge/WebAppHostFixes.m"

static int gFails = 0;
static void Check(int ok, const char *what) {
    if (!ok) gFails++;
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
}

// ---- Mock runtime classes matching the exact selectors and type encodings inside a web app -------------------------------------------------
@interface GeckoVideoFullscreenSupport : NSObject
@property (nonatomic) NSInteger lastReason;
@property (nonatomic) int pauseCalls;
@property (nonatomic) int exitDispatches;
- (BOOL)playerViewController:(id)pvc shouldExitFullScreenWithReason:(NSInteger)reason;
- (void)pause;
- (void)tearDown;
- (void)enterWithState:(id)state;
@end
@implementation GeckoVideoFullscreenSupport
- (BOOL)playerViewController:(id)pvc shouldExitFullScreenWithReason:(NSInteger)reason {
    (void)pvc;
    self.lastReason = reason;
    if (reason == 2) return NO;
    if (reason == 0) [self pause];
    self.exitDispatches++;
    return NO;
}
- (void)pause { self.pauseCalls++; }
- (void)tearDown {}
- (void)enterWithState:(id)state { (void)state; }
@end

@interface GeckoScrollGestureRecognizer : NSObject
@property (nonatomic) BOOL rawContinuous;
- (BOOL)isContinuousScroll;
@end
@implementation GeckoScrollGestureRecognizer
- (BOOL)isContinuousScroll { return self.rawContinuous; }
@end

@interface MockWebContentView : NSObject
@property (nonatomic) int trackpadCalls;
- (void)trackpadScrollDidBegin:(CGPoint)delta deviceCategory:(NSUInteger)category;   // (Reynard 0.26.0; without the category up to 0.25.1)
- (void)trackpadScrollDidUpdate:(CGPoint)delta;
- (void)trackpadScrollDidEnd;
- (void)trackpadScrollDidCancel;
@end
@implementation MockWebContentView
- (void)trackpadScrollDidBegin:(CGPoint)d deviceCategory:(NSUInteger)c { (void)d; (void)c; self.trackpadCalls++; }
- (void)trackpadScrollDidUpdate:(CGPoint)d { (void)d; self.trackpadCalls++; }
- (void)trackpadScrollDidEnd { self.trackpadCalls++; }
- (void)trackpadScrollDidCancel { self.trackpadCalls++; }
@end

@interface MockGeckoDispatcher : NSObject
@property (nonatomic) BOOL runtimeListener;
@property (nonatomic) int dispatchCalls;
@property (nonatomic, copy) NSString *lastType;
@property (nonatomic, copy) NSDictionary *lastMessage;
- (BOOL)hasListener:(NSString *)type;
- (void)dispatchToGecko:(NSString *)type message:(id)msg callback:(id)cb;
@end
@implementation MockGeckoDispatcher
- (BOOL)hasListener:(NSString *)type {
    return self.runtimeListener && [type isEqualToString:@"GeckoView:SetDefaultPrefs"];
}
- (void)dispatchToGecko:(NSString *)type message:(id)msg callback:(id)cb {
    (void)cb;
    self.dispatchCalls++;
    self.lastType = type;
    self.lastMessage = [msg isKindOfClass:[NSDictionary class]] ? msg : nil;
}
@end

@interface MockDispatcherWrapper : NSObject
- (void)attach:(id)gecko;
- (void)activate;
@end
@implementation MockDispatcherWrapper
- (void)attach:(id)gecko { (void)gecko; }
- (void)activate {}
@end

@interface MockRuntimeImpl : NSObject
@property (nonatomic, strong) id wrapper;
- (id)runtimeDispatcher;
@end
@implementation MockRuntimeImpl
- (id)runtimeDispatcher { return self.wrapper; }
@end

@interface MockKeyEvent : NSObject
@property (nonatomic, copy) NSString *chars;
@property (nonatomic) NSUInteger flags;
@property (nonatomic, strong) id hint;
@property (nonatomic) BOOL preventDefaultOnKeyDown;
@end
@implementation MockKeyEvent
@end

@interface UIKeyboardImpl : NSObject
@property (nonatomic, strong) NSMutableArray<NSString *> *asyncQueue;
@property (nonatomic, weak) MockKeyEvent *currentEvent;
- (BOOL)handleKeyInputMethodCommandForCurrentEvent;
- (void)addInputString:(NSString *)str withFlags:(NSUInteger)flags withInputManagerHint:(id)hint;
@end
@implementation UIKeyboardImpl
- (instancetype)init {
    if ((self = [super init])) _asyncQueue = [NSMutableArray array];
    return self;
}
- (BOOL)handleKeyInputMethodCommandForCurrentEvent {
    // Mirrors iPadOS UIKeyboardImpl: for Return, queues addInputString:@"\n" onto UIKeyboardTaskQueue and returns YES before keydown!
    if ([self.currentEvent.chars isEqualToString:@"\n"] && self.currentEvent.flags == 0 && !self.currentEvent.hint) {
        [self addInputString:@"\n" withFlags:0 withInputManagerHint:nil];
        return YES;
    }
    return NO;
}
- (void)addInputString:(NSString *)str withFlags:(NSUInteger)flags withInputManagerHint:(id)hint {
    (void)flags; (void)hint;
    if (str) [self.asyncQueue addObject:str];
}
@end

// 405: UIKit text-input objects the writing-direction guard reads (selection, its start, the view's window scene).
@interface MockTextPosition : NSObject
@end
@implementation MockTextPosition
@end
@interface MockTextRange : NSObject
@property (nonatomic) BOOL empty;
@property (nonatomic, strong) MockTextPosition *start;
- (BOOL)isEmpty;
@end
@implementation MockTextRange
- (BOOL)isEmpty { return self.empty; }
@end
@interface MockScene : NSObject
@property (nonatomic) NSInteger activationState;   // UISceneActivationState: 0 foregroundActive, 1 foregroundInactive, 2 background
@end
@implementation MockScene
@end
@interface MockWindow : NSObject
@property (nonatomic, strong) MockScene *windowScene;
@end
@implementation MockWindow
@end

@interface ChildView : NSObject
@property (nonatomic, strong) UIKeyboardImpl *kbd;
@property (nonatomic) BOOL marked;
@property (nonatomic) BOOL inKeyTurn;
@property (nonatomic) BOOL interpretingIM;
@property (nonatomic) BOOL keyDownDispatched;
@property (nonatomic) BOOL keyDownBeforeKeyPress;
@property (nonatomic) BOOL currentPrevented;
@property (nonatomic) int syncKeypressCount;
@property (nonatomic) int asyncUnlinkedNewlines;
@property (nonatomic, strong) NSMutableString *editorText;
@property (nonatomic, strong) MockWindow *window;
@property (nonatomic, strong) MockTextRange *selRange;
@property (nonatomic) NSInteger fieldDirection;    // the focused field's current direction: 0 LTR, 1 RTL
@property (nonatomic) int beforeInputEvents;
@property (nonatomic) int inputEvents;
- (BOOL)hasMarkedText;
- (id)selectedTextRange;
- (NSInteger)baseWritingDirectionForPosition:(id)position inDirection:(NSInteger)storageDirection;
- (void)setBaseWritingDirection:(NSInteger)direction forRange:(id)range;
- (void)insertText:(NSString *)text;
- (void)_handleKeyUIEvent:(id)event;
- (void)handleKeyWebEvent:(MockKeyEvent *)event;
- (void)handleKeyWebEvent:(MockKeyEvent *)event withCompletionHandler:(void (^)(id, BOOL))ch;
@end
@implementation ChildView
- (instancetype)init {
    if ((self = [super init])) _editorText = [NSMutableString string];
    return self;
}
- (BOOL)hasMarkedText { return self.marked; }
- (id)selectedTextRange { return self.selRange; }
- (NSInteger)baseWritingDirectionForPosition:(id)position inDirection:(NSInteger)storageDirection {
    (void)storageDirection;
    return position ? self.fieldDirection : -1;
}
- (void)setBaseWritingDirection:(NSInteger)direction forRange:(id)range {
    // Exact engine 0.25.1 flow (GeckoEditableSupport.mm + ContentEventHandler + EditorBase::SwitchTextDirectionTo): only the selected
    // range, Natural ignored; then beforeinput + input "formatSetBlockTextDirection" fire ALWAYS, the dir attribute changes only if different.
    if (range != self.selRange || direction == -1) return;
    self.beforeInputEvents++;
    if (direction != self.fieldDirection) self.fieldDirection = direction;
    self.inputEvents++;
}
- (void)insertText:(NSString *)text {
    if (self.inKeyTurn && !self.marked && !self.interpretingIM) {
        self.keyDownBeforeKeyPress = self.keyDownDispatched;
        self.syncKeypressCount++;
        if (!self.currentPrevented) [self.editorText appendString:text];
        return;
    }
    // Called while interpretingIM (before keydown!) or deferred past the key turn: unlinked EmulateKeyboardEvent ignores keydown.preventDefault()!
    self.asyncUnlinkedNewlines++;
    [self.editorText appendString:text];
}
- (void)_handleKeyUIEvent:(id)event { (void)event; }
- (void)handleKeyWebEvent:(MockKeyEvent *)event {
    // Exact TextInputHandler::DispatchPhysicalKeyDown flow:
    // 1. handleKeyInputMethodCommandForCurrentEvent (while mInterpretingInputMethod = true, before DispatchCurrentKeyDown)
    // 2. DispatchCurrentKeyDown (content JS runs keydown and may call preventDefault)
    // 3. dispatchInput -> addInputString (only when !imHandled && !keyDownHandled)
    self.inKeyTurn = YES;
    self.keyDownDispatched = NO;
    self.currentPrevented = NO;
    self.kbd.currentEvent = event;
    self.interpretingIM = YES;
    BOOL imHandled = [self.kbd handleKeyInputMethodCommandForCurrentEvent];
    self.interpretingIM = NO;
    self.keyDownDispatched = YES;
    self.currentPrevented = event.preventDefaultOnKeyDown;
    if (!imHandled && !self.currentPrevented) {
        [self.kbd addInputString:event.chars withFlags:event.flags withInputManagerHint:event.hint];
    }
    self.kbd.currentEvent = nil;
    self.inKeyTurn = NO;
    self.currentPrevented = NO;
}
- (void)handleKeyWebEvent:(MockKeyEvent *)event withCompletionHandler:(void (^)(id, BOOL))ch {
    [self handleKeyWebEvent:event];
    if (ch) ch(event, YES);
}
@end

static void RegisterSwiftNamedAlias(Class base, const char *swiftRuntimeName) {
    if (objc_getClass(swiftRuntimeName)) return;
    Class sub = objc_allocateClassPair(base, swiftRuntimeName, 0);
    if (sub) objc_registerClassPair(sub);
}

int main(void) {
    @autoreleasepool {
        // 1. Bundle ID gating rules
        Check(MSBDWAHostIsWebAppBundleID("local.webapp.0123456789abcdef") == 1
              && MSBDWAHostIsWebAppBundleID("local.webapp.a0") == 1,
              "bundle id: main web app bundle local.webapp.<hex> matches");
        Check(MSBDWAHostIsWebAppBundleID(NULL) == 0
              && MSBDWAHostIsWebAppBundleID("") == 0
              && MSBDWAHostIsWebAppBundleID("local.webapp.") == 0
              && MSBDWAHostIsWebAppBundleID("local.webapp.0123456789abcdef.Helper") == 0
              && MSBDWAHostIsWebAppBundleID("local.webapp.0123456789ABCDEF") == 0
              && MSBDWAHostIsWebAppBundleID("local.webapp.0123456789abcdef0123456789abcdef0") == 0
              && MSBDWAHostIsWebAppBundleID("com.minh-ton.Reynard") == 0
              && MSBDWAHostIsWebAppBundleID("com.apple.springboard") == 0,
              "bundle id: content-process .Helper extension, Reynard, SpringBoard and non-hex ids are excluded");

        // 2. Pure C rules for Items 1, 8, 9
        int sup = -1;
        Check(MSBDWAHostRemapFullscreenExitReason(kMSBDWAFSExitDoneButton, &sup) == kMSBDWAFSExitFullScreenButton && sup == 1,
              "item 1 rule: DoneButtonTapped (0, X button) remaps to FullScreenButtonTapped (1) and arms dismiss pause guard");
        Check(MSBDWAHostRemapFullscreenExitReason(kMSBDWAFSExitFullScreenButton, &sup) == kMSBDWAFSExitFullScreenButton && sup == 0
              && MSBDWAHostRemapFullscreenExitReason(kMSBDWAFSExitPictureInPicture, &sup) == kMSBDWAFSExitPictureInPicture && sup == 0
              && MSBDWAHostRemapFullscreenExitReason(kMSBDWAFSExitRemoteStop, &sup) == kMSBDWAFSExitRemoteStop && sup == 0,
              "item 1 rule: FullScreenButton (1), PictureInPicture (2) and RemoteStop (3) stay unchanged without pause guard");
        Check(MSBDWAHostShouldSuppressPause(1, 10.5, 11.2) == 1
              && MSBDWAHostShouldSuppressPause(1, 11.3, 11.2) == 0
              && MSBDWAHostShouldSuppressPause(0, 10.5, 11.2) == 0,
              "item 1 rule: dismiss pause guard suppresses only while active and before its deadline");
        Check(MSBDWAHostAllowIndirectPullToRefresh(1) == 0 && MSBDWAHostAllowIndirectPullToRefresh(0) == 1,
              "item 8 rule: indirect trackpad/wheel pull-to-refresh is blocked in web apps only");

        int p0 = 0, a0 = 0;
        MSBDWAHostPointerCapabilities(0, 0, &p0, &a0);
        Check(p0 == 1 && a0 == 1, "item 9A rule: touch-only reports Coarse (1) for both primary and all pointer capabilities");
        MSBDWAHostPointerCapabilities(1, 0, &p0, &a0);
        Check(p0 == 6 && a0 == 7, "item 9A rule: hardware keyboard attached (without trackpad) reports Fine|Hover (6) and Coarse|Fine|Hover (7)");
        MSBDWAHostPointerCapabilities(0, 1, &p0, &a0);
        Check(p0 == 6 && a0 == 7, "item 9A rule: pointer attached reports Fine|Hover (6) and Coarse|Fine|Hover (7)");
        MSBDWAHostPointerCapabilities(1, 1, &p0, &a0);
        Check(p0 == 6 && a0 == 7, "item 9A rule: hardware keyboard + pointer reports Fine|Hover (6) and Coarse|Fine|Hover (7)");

        Check(MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, 0, "\n", 0, 0) == 1
              && MSBDWAHostShouldSuppressPreKeyDownIMReturn(0, 0, "\n", 0, 0) == 0
              && MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, 1, "\n", 0, 0) == 0
              && MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, 0, "a", 0, 0) == 0
              && MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, 0, "\n", 1, 0) == 0
              && MSBDWAHostShouldSuppressPreKeyDownIMReturn(1, 0, "\n", 0, 1) == 0,
              "item 9B rule: pre-keydown IM Return is suppressed only when interpretingIM without marked text, flags or hint");
        Check(MSBDWAHostShouldSyncHardwareReturnInsert(1, 0, "\n", 0, 0) == 1
              && MSBDWAHostShouldSyncHardwareReturnInsert(0, 0, "\n", 0, 0) == 0
              && MSBDWAHostShouldSyncHardwareReturnInsert(1, 1, "\n", 0, 0) == 0
              && MSBDWAHostShouldSyncHardwareReturnInsert(1, 0, "a", 0, 0) == 0
              && MSBDWAHostShouldSyncHardwareReturnInsert(1, 0, "\n\n", 0, 0) == 0
              && MSBDWAHostShouldSyncHardwareReturnInsert(1, 0, "\n", 1, 0) == 0
              && MSBDWAHostShouldSyncHardwareReturnInsert(1, 0, "\n", 0, 1) == 0,
              "item 9B rule: synchronous Return insert fires only inside a ChildView key turn without marked text, flags or hint");
        Check(MSBDWAHostShouldForwardWritingDirection(0, 0, 1, 1) == 0
              && MSBDWAHostShouldForwardWritingDirection(1, 0, 1, 1) == 0
              && MSBDWAHostShouldForwardWritingDirection(1, 0, 0, 2) == 0
              && MSBDWAHostShouldForwardWritingDirection(0, -1, 1, -1) == 0,
              "item 405 rule: an inactive, background or unattached web app scene never takes a writing-direction edit");
        Check(MSBDWAHostShouldForwardWritingDirection(0, 0, 1, 0) == 0
              && MSBDWAHostShouldForwardWritingDirection(1, 1, 1, kMSBDWASceneUnknown) == 0,
              "item 405 rule: the same direction at a caret is a no-op (focused or no readable scene)");
        Check(MSBDWAHostShouldForwardWritingDirection(1, 0, 1, 0) == 1
              && MSBDWAHostShouldForwardWritingDirection(0, 1, 1, kMSBDWASceneUnknown) == 1
              && MSBDWAHostShouldForwardWritingDirection(0, 0, 0, 0) == 1
              && MSBDWAHostShouldForwardWritingDirection(0, -1, 1, 0) == 1
              && MSBDWAHostShouldForwardWritingDirection(-1, 0, 1, 1) == 1,
              "item 405 rule: real changes, non-empty selections, unknown current direction and Natural still reach the engine");

        // 3. Live Objective-C runtime hooks against mock engine classes
        RegisterSwiftNamedAlias([MockWebContentView class], "Reynard.WebContentView");
        RegisterSwiftNamedAlias([MockDispatcherWrapper class], "GeckoView.GeckoEventDispatcherWrapper");
        RegisterSwiftNamedAlias([MockRuntimeImpl class], "GeckoView.GeckoRuntimeImpl");

        MABWAHostTestSetInputs(0, 0);
        MABWAHostTestInstall();

        // Item 1 runtime test
        GeckoVideoFullscreenSupport *fs = [GeckoVideoFullscreenSupport new];
        [fs pause];
        Check(fs.pauseCalls == 1, "item 1 hook: user tapping Pause in fullscreen before X exit pauses normally");
        [fs playerViewController:nil shouldExitFullScreenWithReason:kMSBDWAFSExitDoneButton];
        [fs pause];   // simulated AVKit transition pause during X dismissal
        Check(fs.lastReason == kMSBDWAFSExitFullScreenButton && fs.exitDispatches == 1 && fs.pauseCalls == 1,
              "item 1 hook: tapping X exits fullscreen (reason 1) and suppresses both the DoneButton pause and AVKit's dismissal pause");
        [fs tearDown];
        [fs pause];
        Check(fs.pauseCalls == 2, "item 1 hook: tearDown clears the dismissal pause guard so subsequent pause calls work immediately");
        [fs playerViewController:nil shouldExitFullScreenWithReason:kMSBDWAFSExitDoneButton];
        [fs enterWithState:@{}];
        [fs pause];
        Check(fs.pauseCalls == 3, "item 1 hook: enterWithState: also clears the dismissal pause guard");

        // Item 8 runtime test
        GeckoScrollGestureRecognizer *sr = [GeckoScrollGestureRecognizer new];
        sr.rawContinuous = YES;
        Class wcvCls = objc_getClass("Reynard.WebContentView");
        MockWebContentView *wcv = [wcvCls new];
        [wcv trackpadScrollDidBegin:CGPointMake(0, 80) deviceCategory:2];
        [wcv trackpadScrollDidUpdate:CGPointMake(0, 200)];
        [wcv trackpadScrollDidEnd];
        [wcv trackpadScrollDidCancel];
        Check([sr isContinuousScroll] == NO && wcv.trackpadCalls == 0,
              "item 8 hook: GeckoScrollGestureRecognizer -isContinuousScroll is NO and WebContentView trackpad pull-to-refresh methods no-op");
        Check(gWAContentViewHooked && MABWAHostInstallHooks(),
              "514: every hook has found its method (a renamed one would leave the bundle-load observer looking for ever and hook the others onto themselves)");

        // Item 9A runtime test (touch-only -> keyboard -> keyboard+pointer -> disconnect back to touch-only)
        Class rtCls = objc_getClass("GeckoView.GeckoRuntimeImpl");
        Class edCls = objc_getClass("GeckoView.GeckoEventDispatcherWrapper");
        MockRuntimeImpl *rt = [rtCls new];
        MockDispatcherWrapper *runtimeWrap = [edCls new];
        MockDispatcherWrapper *sessionWrap = [edCls new];
        rt.wrapper = runtimeWrap;
        (void)[rt runtimeDispatcher];

        MockGeckoDispatcher *runtimeGecko = [MockGeckoDispatcher new];
        runtimeGecko.runtimeListener = YES;
        MockGeckoDispatcher *sessionGecko = [MockGeckoDispatcher new];
        sessionGecko.runtimeListener = NO;

        [sessionWrap attach:sessionGecko];
        [sessionWrap activate];
        Check(sessionGecko.dispatchCalls == 0, "item 9A hook: per-tab session dispatchers never receive SetDefaultPrefs");

        [runtimeWrap attach:runtimeGecko];
        [runtimeWrap activate];
        Check(runtimeGecko.dispatchCalls == 1
              && [runtimeGecko.lastType isEqualToString:@"GeckoView:SetDefaultPrefs"]
              && [runtimeGecko.lastMessage[@"ui.primaryPointerCapabilities"] intValue] == 1
              && [runtimeGecko.lastMessage[@"ui.allPointerCapabilities"] intValue] == 1
              && strcmp(getenv(MSBD_WA_HOST_DESKTOP_INPUT_ENV) ?: "", "0") == 0,
              "item 9A hook: at touch-only startup, runtime activate pushes Coarse (1, 1) and sets MSBD_WEBAPP_DESKTOP_INPUT=0");

        MABWAHostTestSetInputs(1, 0);
        [[NSNotificationCenter defaultCenter] postNotificationName:@"GCKeyboardDidConnectNotification" object:nil];
        Check(runtimeGecko.dispatchCalls == 2
              && [runtimeGecko.lastMessage[@"ui.primaryPointerCapabilities"] intValue] == 6
              && [runtimeGecko.lastMessage[@"ui.allPointerCapabilities"] intValue] == 7
              && strcmp(getenv(MSBD_WA_HOST_DESKTOP_INPUT_ENV) ?: "", "1") == 0,
              "item 9A hook: hardware keyboard connect pushes Fine|Hover (6) and All (7) live and sets MSBD_WEBAPP_DESKTOP_INPUT=1");

        // Repeated notification without state change must not spam IPC
        [[NSNotificationCenter defaultCenter] postNotificationName:@"UIApplicationDidBecomeActiveNotification" object:nil];
        Check(runtimeGecko.dispatchCalls == 2, "item 9A hook: unchanged input state sends zero duplicate SetDefaultPrefs messages");

        MABWAHostTestSetInputs(0, 0);
        [[NSNotificationCenter defaultCenter] postNotificationName:@"GCKeyboardDidDisconnectNotification" object:nil];
        Check(runtimeGecko.dispatchCalls == 3
              && [runtimeGecko.lastMessage[@"ui.primaryPointerCapabilities"] intValue] == 1
              && [runtimeGecko.lastMessage[@"ui.allPointerCapabilities"] intValue] == 1
              && strcmp(getenv(MSBD_WA_HOST_DESKTOP_INPUT_ENV) ?: "", "0") == 0,
              "item 9A hook: detaching hardware keyboard/pointer reverts live to touch-only Coarse (1, 1)");

        // Item 9B runtime test (hardware Return with preventDefault vs plain Return vs IME marked text vs normal letters)
        UIKeyboardImpl *kbd = [UIKeyboardImpl new];
        ChildView *cv = [ChildView new];
        cv.kbd = kbd;

        MockKeyEvent *evSend = [MockKeyEvent new];
        evSend.chars = @"\n"; evSend.flags = 0; evSend.preventDefaultOnKeyDown = YES;
        [cv handleKeyWebEvent:evSend];
        // Drain any queued async UIKeyboardTaskQueue items (must be empty for plain Return!)
        for (NSString *q in kbd.asyncQueue) [cv insertText:q];
        [kbd.asyncQueue removeAllObjects];
        Check(cv.keyDownDispatched && cv.syncKeypressCount == 0 && cv.asyncUnlinkedNewlines == 0 && [cv.editorText isEqualToString:@""],
              "item 9B hook: hardware Return with keydown.preventDefault() dispatches keydown first and inserts ZERO newline");

        MockKeyEvent *evNewline = [MockKeyEvent new];
        evNewline.chars = @"\n"; evNewline.flags = 0; evNewline.preventDefaultOnKeyDown = NO;
        __block BOOL completed = NO;
        [cv handleKeyWebEvent:evNewline withCompletionHandler:^(__unused id e, BOOL h) { completed = h; }];
        for (NSString *q in kbd.asyncQueue) [cv insertText:q];
        [kbd.asyncQueue removeAllObjects];
        Check(completed && cv.keyDownBeforeKeyPress && cv.syncKeypressCount == 1 && cv.asyncUnlinkedNewlines == 0 && [cv.editorText isEqualToString:@"\n"],
              "item 9B hook: hardware Return without preventDefault() dispatches keydown first, then inserts a newline synchronously");

        cv.marked = YES;
        MockKeyEvent *evIME = [MockKeyEvent new];
        evIME.chars = @"\n"; evIME.flags = 0; evIME.preventDefaultOnKeyDown = YES;
        [cv handleKeyWebEvent:evIME];
        Check(kbd.asyncQueue.count == 1 && cv.syncKeypressCount == 1,
              "item 9B hook: active IME composition (hasMarkedText) leaves UIKeyboardImpl's candidate path untouched");
        [kbd.asyncQueue removeAllObjects];
        cv.marked = NO;

        MockKeyEvent *evChar = [MockKeyEvent new];
        evChar.chars = @"a"; evChar.flags = 0;
        [cv handleKeyWebEvent:evChar];
        Check(kbd.asyncQueue.count == 1 && [kbd.asyncQueue[0] isEqualToString:@"a"],
              "item 9B hook: ordinary character keys continue through UIKeyboardImpl normally");

        // Item 405 runtime test: UIKit's keyboard housekeeping -setBaseWritingDirection:forRange: (setInitialDirection) must not reach the
        // page as beforeinput + input "formatSetBlockTextDirection" while another app is focused or when the direction does not change.
        ChildView *wv = [ChildView new];
        wv.window = [MockWindow new];
        wv.window.windowScene = [MockScene new];
        wv.selRange = [MockTextRange new];
        wv.selRange.empty = YES;
        wv.selRange.start = [MockTextPosition new];
        wv.fieldDirection = 0;

        wv.window.windowScene.activationState = 1;   // the web app beside / behind the app the user types in (Stage Manager)
        [wv setBaseWritingDirection:0 forRange:wv.selRange];
        [wv setBaseWritingDirection:0 forRange:wv.selRange];
        [wv setBaseWritingDirection:0 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 0 && wv.inputEvents == 0,
              "item 405 hook: keys typed in another app (web app scene inactive) send ZERO beforeinput / input events to the web app's field");
        [wv setBaseWritingDirection:1 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 0 && wv.fieldDirection == 0,
              "item 405 hook: an RTL keyboard in another app never flips the inactive web app's field to RTL");
        wv.window.windowScene.activationState = 2;
        [wv setBaseWritingDirection:1 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 0 && wv.fieldDirection == 0,
              "item 405 hook: a backgrounded web app's field is never edited by keyboard housekeeping");

        wv.window.windowScene.activationState = 0;   // the web app focused, caret in an LTR field
        [wv setBaseWritingDirection:0 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 0 && wv.inputEvents == 0,
              "item 405 hook: focused web app, unchanged direction at the caret: no event (WebKit iOS Editor::setBaseWritingDirection rule)");
        [wv setBaseWritingDirection:1 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 1 && wv.inputEvents == 1 && wv.fieldDirection == 1,
              "item 405 hook: focused web app, a real direction change (LTR -> RTL) still reaches the page once with its events");
        [wv setBaseWritingDirection:-1 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 1 && wv.fieldDirection == 1,
              "item 405 hook: Natural stays the engine's own no-op");
        wv.selRange.empty = NO;
        [wv setBaseWritingDirection:1 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 2 && wv.inputEvents == 2,
              "item 405 hook: a non-empty selection (may span paragraphs) is forwarded unchanged in the focused web app");
        wv.selRange.empty = YES;
        wv.window = nil;                              // no window scene readable: only the unchanged-direction rule applies
        [wv setBaseWritingDirection:1 forRange:wv.selRange];
        [wv setBaseWritingDirection:0 forRange:wv.selRange];
        Check(wv.beforeInputEvents == 3 && wv.fieldDirection == 0,
              "item 405 hook: without a readable scene the unchanged-direction rule still applies and real changes pass");
    }
    if (gFails) { printf("FAIL  test-webapphostfixes: %d check(s) failed\n", gFails); return 1; }
    printf("PASS  test-webapphostfixes: all checks pass\n");
    return 0;
}
