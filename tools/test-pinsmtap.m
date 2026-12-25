// test-pinsmtap.m -- Mac test of Pin Window's Stage Manager tap-to-front hook, the code as built (1.8.9.4). test-pinsmtap.sh cuts DMSMCardOfView out of
// statusbar/StatusBar.x and DMPinRectIsFinite, DMPinTouchInsideHigherPinnedCard, DMPinSMTapCard, DMPinSMTapForward and DMPinSMClickForward out of
// statusbar/WindowPin.h into pinsmtap-gen.h (and DMWindowPinKeepStagesOnTop, the engines' pinned stage order); this file gives them stand-ins for
// UIKit, SpringBoard and the rest of the tweak.
// On iPadOS 17.5.1, 16.7.7 and 18.5: with a window pinned, a tap on a window behind it
// aborted SpringBoard into Safe Mode, "-[_UIPassthroughTapGestureRecognizer superview]: unrecognized selector" in DMPinSMTapForward.
// -[SBFluidSwitcherGestureManager _shouldTapToBringItemContainerForward:receiveTouch:] is asked from gestureRecognizer:shouldReceiveTouch: with the
// tap's recognizer and the touch (the Stage Manager engine's and the Dock's own hooks of it take it so); the hook read the recognizer as the window
// card, and "B@:@@", the bare types it checked before hooking, cannot tell the two apart.
// Every object answers accessibilityIdentifier here (nil), as on the iPads: there the abort came at the superview read, after the card's name
// had been read from the recognizer.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <string.h>
#include "../common/WindowPin.h"
static int fails = 0, checks = 0;
static void Expect(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- UIKit's parts these functions read (a view's frame is in its superview; the window and the content view sit at the screen's origin) ---------------
@interface UIScreen : NSObject + (UIScreen *)mainScreen; - (id)coordinateSpace; @end
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; } - (id)coordinateSpace { return self; } @end
@interface NSObject (StandInAX) - (NSString *)accessibilityIdentifier; @end
@implementation NSObject (StandInAX) - (NSString *)accessibilityIdentifier { return nil; } @end
@interface StandInLayer : NSObject @property (nonatomic) double zPosition; @end
@implementation StandInLayer @end
@class UIWindow;
@interface UIView : NSObject
@property (nonatomic, strong) StandInLayer *layer;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *subs;
@property (nonatomic) BOOL hidden;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) CGRect frame;
@property (nonatomic, copy) NSString *cardName;
@property (nonatomic) int fronts;   // (bringSubviewToFront: asked of it)
- (UIWindow *)window;
- (CGRect)bounds;
- (NSArray<UIView *> *)subviews;
- (void)addSubview:(UIView *)v;
- (void)bringSubviewToFront:(UIView *)v;
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)s;
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s;
@end
@interface UIWindow : UIView @property (nonatomic, strong) UIScreen *screen; @property (nonatomic) CGFloat windowLevel; @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _alpha = 1.0; _subs = [NSMutableArray array]; _layer = [StandInLayer new]; } return self; }
- (NSString *)accessibilityIdentifier { return self.cardName; }
- (UIWindow *)window { return [self isKindOfClass:[UIWindow class]] ? (UIWindow *)self : self.superview.window; }
- (CGRect)bounds { return CGRectMake(0, 0, self.frame.size.width, self.frame.size.height); }
- (NSArray<UIView *> *)subviews { return [self.subs copy]; }
- (void)addSubview:(UIView *)v { [v.superview.subs removeObjectIdenticalTo:v]; [self.subs addObject:v]; v.superview = self; }
- (void)bringSubviewToFront:(UIView *)v { self.fronts++; if ([self.subs indexOfObjectIdenticalTo:v] == NSNotFound) return; [self.subs removeObjectIdenticalTo:v]; [self.subs addObject:v]; }
- (CGPoint)screenOrigin { CGPoint o = self.frame.origin; for (UIView *v = self.superview; v; v = v.superview) { o.x += v.frame.origin.x; o.y += v.frame.origin.y; } return o; }
- (CGRect)convertRect:(CGRect)r toCoordinateSpace:(id)s { CGPoint o = [self screenOrigin]; return CGRectOffset(r, o.x, o.y); }
- (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { CGPoint o = [self screenOrigin]; return CGPointMake(p.x + o.x, p.y + o.y); }
@end
@implementation UIWindow @end
@interface UITouch : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UIView *view;
@property (nonatomic) CGPoint at;   // (in the window, which sits at the screen's origin)
- (CGPoint)locationInView:(id)v;
@end
@implementation UITouch - (CGPoint)locationInView:(id)v { return self.at; } @end
@interface UIGestureRecognizer : NSObject @property (nonatomic, strong) UIView *view; @end
@implementation UIGestureRecognizer @end
// ---- SpringBoard's -------------------------------------------------------------------------------------------------------------------------------------
@interface _UIPassthroughTapGestureRecognizer : UIGestureRecognizer @end @implementation _UIPassthroughTapGestureRecognizer @end
@interface SBFluidSwitcherItemContainer : UIView @end @implementation SBFluidSwitcherItemContainer @end
@interface SBFluidSwitcherContentView : UIView @end @implementation SBFluidSwitcherContentView @end
@interface _UISceneLayerHostContainerView : UIView @end @implementation _UISceneLayerHostContainerView @end
@interface SBMainSwitcherWindow : UIWindow @end @implementation SBMainSwitcherWindow @end
@interface _UISystemGestureWindow : UIWindow @end @implementation _UISystemGestureWindow @end   // (17.5.1: the tap's recognizer and the touch are here)
@interface UISystemGestureView : UIView @end @implementation UISystemGestureView @end
@interface SBFluidSwitcherGestureManager : NSObject @end @implementation SBFluidSwitcherGestureManager @end
// ---- the rest of the tweak at that moment (Pin Window as built: shipped, loaded, our Stage Manager engine on) ------------------------------------------
static MSBDPinState gWindowPinState;
static BOOL gWindowPinLoaded = YES;
static BOOL gEngineOn = YES;
static NSHashTable *gSMCards;
static const CGFloat kSMBarH = 24.0;
static int gSaves = 0;
static NSMutableArray *gLaidOut, *gLogLines;
static BOOL DMWindowPinSkipped(void) { return NO; }
static void DMWindowPinSave(void) { gSaves++; }
static void DMPinSMNoteContentView(UIView *contentView);   // (cut from WindowPin.h below)
static void DMPinApplySMContentLayout(UIView *contentView) {   // (recorded; its first lines as built: a stage ordered with a pin is noted -- test-pinsmtap.sh's wiring check)
    if (gWindowPinLoaded && gWindowPinState.count > 0) DMPinSMNoteContentView(contentView);
    [gLaidOut addObject:contentView];
}
static BOOL DMSMEngine(void) { return gEngineOn; }
static UIScreen *DMSnapScreenOf(UIView *v) { return v.window.screen ?: [UIScreen mainScreen]; }
static int DMPinSMEnvForCard(UIView *card) { return card.window ? 3 : 0; }
static NSString *DMSMCardKey(UIView *card) { NSString *n = card.accessibilityIdentifier; return [n hasPrefix:@"card:"] ? [n substringFromIndex:5] : nil; }
static BOOL DMPinKeyVisibleNow(NSString *key, UIScreen *scr) { return key.length && MSBDPinIsPinned(&gWindowPinState, key.UTF8String); }
static BOOL DMTestFlag(const char *path) { return YES; }
static void DMLog(NSString *s) { [gLogLines addObject:s]; }
// (the engines' stages, for DMWindowPinKeepStagesOnTop: Aerial, no full-screen app, none minimized or closing; a stage's key is its card name)
#define MSBD_PIN_WINDOW_SHIPPED 1   // (the feature as built: the hold is test-windowpin.sh's)
typedef enum { DMEngineNone = 0, DMEngineAerial, DMEngineMilkyWay, DMEngineZetsu } DMEngine;
static BOOL gWindowPinSyncing = NO, gWindowsBehindApps = NO, gFullScreenRaised = NO, gWindowsPinnedForward = NO;
static NSArray<UIView *> *gStages;
static const void *kStageClosingKey = &kStageClosingKey, *kPinHiddenFSKey = &kPinHiddenFSKey, *kMSWAwayKey = &kMSWAwayKey;
static DMEngine DMActiveEngine(void) { return DMEngineAerial; }
static void DMZetsuApplyLevels(void) {}
static BOOL gFullScreenApp = NO;
static NSMutableSet<UIView *> *gMinimizedStages;
static NSArray<UIView *> *DMAerialStagesAll(void) { return gStages; }
static NSArray<UIView *> *DMAerialStages(void) {   // (as built: not those of another desktop)
    NSMutableArray *a = [NSMutableArray array];
    for (UIView *st in gStages) if (![objc_getAssociatedObject(st, kMSWAwayKey) boolValue]) [a addObject:st];
    return a;
}
static BOOL DMFullScreenAppInFront(void) { return gFullScreenApp; }
static BOOL DMStageMinimized(UIView *st) { return [gMinimizedStages containsObject:st]; }
static NSString *DMPinKeyForEngineStage(UIView *stage) { return DMSMCardKey(stage); }
static BOOL DMWindowPinHasVisibleStageOnEngine(void) {   // (a pinned window that shows)
    for (UIView *st in gStages) { NSString *k = DMPinKeyForEngineStage(st); if (k && !st.hidden && ![gMinimizedStages containsObject:st] && MSBDPinIsPinned(&gWindowPinState, k.UTF8String)) return YES; }
    return NO;
}
static const CGFloat kZetsuFrontLevel = 1002.0, kMenuWindowLevel = 1040.0, kBelowDockLevel = 24.0;
static const void *kZetsuLevelKey = &kZetsuLevelKey;
static UIView *gOverlay = nil;
static BOOL gDockMenuOpen = NO;

#include "pinsmtap-gen.h"

// ---- Apple's answers ------------------------------------------------------------------------------------------------------------------------------------
static BOOL gAppleAnswer = YES;
static int gAppleAsked = 0;
static id gAppleArg = nil, gAppleTouch = nil;
static BOOL AppleTapForward(id self, SEL _cmd, id a, id t) { gAppleAsked++; gAppleArg = a; gAppleTouch = t; return gAppleAnswer; }
static void AppleLayout(UIView *self, SEL _cmd) {}
static BOOL AppleClickForward(id self, SEL _cmd, id g) { gAppleAsked++; gAppleArg = g; return gAppleAnswer; }   // (each with its pointer's types: UBSan checks)

// ---- a stage ----------------------------------------------------------------------------------------------------------------------------------------------
static SBMainSwitcherWindow *gWin;
static SBFluidSwitcherContentView *gContent;
static SBFluidSwitcherGestureManager *gManager;
static void NewStage(CGFloat w, CGFloat h) {   // (the last stage's window hidden: an object of it may live on in the autorelease pool)
    gWin.hidden = YES;
    MSBDPinInit(&gWindowPinState);
    gSMCards = [NSHashTable weakObjectsHashTable];
    gWin = [SBMainSwitcherWindow new]; gWin.frame = CGRectMake(0, 0, w, h); gWin.screen = [UIScreen mainScreen];
    gContent = [SBFluidSwitcherContentView new]; gContent.frame = gWin.frame;
    [gWin addSubview:gContent];
}
static UIView *Card(NSString *key, CGRect f) {   // (added on top of the stage's windows; its app's content fills it)
    SBFluidSwitcherItemContainer *c = [SBFluidSwitcherItemContainer new];
    c.frame = f; c.cardName = [@"card:" stringByAppendingString:key];
    _UISceneLayerHostContainerView *host = [_UISceneLayerHostContainerView new];
    host.frame = c.bounds;
    [c addSubview:host];
    [gContent addSubview:c];
    [gSMCards addObject:c];
    return c;
}
static UIView *Host(UIView *card) { return card.subviews.firstObject; }
static void Pin(NSString *key) { MSBDPinAdd(&gWindowPinState, key.UTF8String, 0, -1); }
static UITouch *TouchAt(CGFloat x, CGFloat y, UIView *view) { UITouch *t = [UITouch new]; t.window = gWin; t.at = CGPointMake(x, y); t.view = view; return t; }
static UIGestureRecognizer *TapRecognizerOn(UIView *v) { _UIPassthroughTapGestureRecognizer *g = [_UIPassthroughTapGestureRecognizer new]; g.view = v; return g; }
static void Drain(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]]; }

typedef struct { BOOL ret; __unsafe_unretained NSString *exc; } Res;
static NSString *gExc;
static Res Tap(id arg, id touch) {
    Res r = { NO, nil };
    gAppleAsked = 0; gAppleArg = nil; gAppleTouch = nil; gExc = nil;
    [gLaidOut removeAllObjects]; [gLogLines removeAllObjects];
    @try {
        r.ret = DMPinSMTapForward(gManager, NSSelectorFromString(@"_shouldTapToBringItemContainerForward:receiveTouch:"), arg, touch);
        Drain();
    } @catch (NSException *e) {
        gExc = [NSString stringWithFormat:@"%@: %@", e.name, e.reason];
    }
    r.exc = gExc;
    return r;
}
static BOOL LaidOutOnly(UIView *content) { return gLaidOut.count == 1 && gLaidOut.firstObject == content; }
static int RankOf(NSString *key) { return MSBDPinRank(&gWindowPinState, key.UTF8String); }

int main(void) {
    @autoreleasepool {
        gLaidOut = [NSMutableArray array]; gLogLines = [NSMutableArray array];
        gManager = [SBFluidSwitcherGestureManager new];
        o_DMPinSMTapForward = (__typeof__(o_DMPinSMTapForward))AppleTapForward;
        o_DMPinSMClickForward = (__typeof__(o_DMPinSMClickForward))AppleClickForward;
        o_DMPinSMContentLayout = (__typeof__(o_DMPinSMContentLayout))AppleLayout;

        // iPadOS 17.5.1 (portrait 1024 x 1366): Settings large behind a smaller pinned Tips; a tap on Settings at (86, 151), outside Tips.
        for (int on = 0; on < 2; on++) {   // (the tap's recognizer on the content view, then on the switcher window: where Apple keeps it is not ours)
            NewStage(1024, 1366);
            UIView *prefs = Card(@"stage:com.apple.Preferences", CGRectMake(41, 86, 942, 1179));
            UIView *tips = Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            (void)tips;
            Pin(@"stage:com.apple.tips");
            UIGestureRecognizer *g = TapRecognizerOn(on ? (UIView *)gWin : gContent);
            UITouch *t = TouchAt(86, 151, Host(prefs));
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(g, t);
            NSString *where = on ? @"on the window" : @"on the content view";
            Expect(r.exc == nil, [NSString stringWithFormat:@"iPadOS 17.5.1: a tap on Settings behind pinned Tips (recognizer %@) does not abort SpringBoard%@", where, r.exc ? [@" -- " stringByAppendingString:r.exc] : @""]);
            Expect(r.ret == YES && gAppleAsked == 1, @"  ... Settings comes forward: Apple's answer (yes), asked once");
            Expect(gAppleArg == g && gAppleTouch == t, @"  ... Apple is asked with its own recognizer and touch");
            Expect(LaidOutOnly(gContent), @"  ... the stage's content view is ordered again afterwards (pinned Tips back on top)");
            Expect(gSaves == 0 && RankOf(@"stage:com.apple.tips") == 1, @"  ... no pin touched (Settings is not pinned)");
        }

        // iPadOS 16.7.7 (landscape 1024 x 768): two windows on a stage, Notes pinned; a tap on the unfocused Clock outside Notes.
        {
            NewStage(1024, 768);
            UIView *clock = Card(@"stage:com.apple.mobiletimer", CGRectMake(20, 40, 520, 400));
            UIView *notes = Card(@"stage:com.apple.mobilenotes", CGRectMake(225, 144, 799, 590));
            (void)notes;
            Pin(@"stage:com.apple.mobilenotes");
            UIGestureRecognizer *g = TapRecognizerOn(gContent);
            UITouch *t = TouchAt(60, 80, Host(clock));
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(g, t);
            Expect(r.exc == nil, [NSString stringWithFormat:@"iPadOS 16.7.7: a tap on the unfocused Clock beside pinned Notes does not abort SpringBoard%@", r.exc ? [@" -- " stringByAppendingString:r.exc] : @""]);
            Expect(r.ret == YES && gAppleAsked == 1 && gAppleArg == g && gAppleTouch == t, @"  ... Clock comes forward (Apple asked once, with its own arguments)");
            Expect(LaidOutOnly(gContent) && gSaves == 0, @"  ... the content view ordered again, no pin touched");
            // Apple says no (the window is in front already): nothing to order
            gAppleAnswer = NO;
            r = Tap(g, t);
            Expect(r.exc == nil && r.ret == NO && gAppleAsked == 1 && gLaidOut.count == 0, @"  ... Apple's no is the answer, nothing ordered");
        }

        // The pinned window itself: a tap on it gives it the focus back (the hook refused every tap on a pinned window: it had no card to rank).
        {
            NewStage(1024, 1366);
            (void)Card(@"stage:com.apple.Preferences", CGRectMake(41, 86, 942, 1179));
            UIView *tips = Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            Pin(@"stage:com.apple.tips");
            UIGestureRecognizer *g = TapRecognizerOn(gContent);
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(g, TouchAt(400, 500, Host(tips)));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1, @"a tap on pinned Tips while Settings has the focus: Apple asked, Tips comes forward");
            Expect(gSaves == 1 && LaidOutOnly(gContent), @"  ... Tips' pin noted as the last used (saved once), the content view ordered again");
        }

        // Two pinned windows (A older, B newer, B over A), an unpinned one under both.
        {
            NewStage(1024, 1366);
            UIView *u = Card(@"stage:com.apple.Maps", CGRectMake(0, 0, 300, 300));
            UIView *a = Card(@"stage:com.apple.tips", CGRectMake(100, 100, 500, 500));
            UIView *b = Card(@"stage:com.apple.calculator", CGRectMake(400, 400, 500, 500));
            Pin(@"stage:com.apple.tips"); Pin(@"stage:com.apple.calculator");
            UIGestureRecognizer *g = TapRecognizerOn(gContent);
            gAppleAnswer = YES;
            Res r = Tap(g, TouchAt(150, 150, Host(a)));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1, @"two pinned windows: a tap on the older one where the newer is not comes through to Apple");
            Expect(RankOf(@"stage:com.apple.tips") == 2 && RankOf(@"stage:com.apple.calculator") == 1, @"  ... and makes it the higher of the two");
            r = Tap(g, TouchAt(450, 450, Host(a)));   // (A is now the higher one: a touch in both is A's)
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1, @"  ... a tap where both are, on the higher one: Apple asked");
            r = Tap(g, TouchAt(450, 450, Host(b)));   // (the touch is in B, but A is pinned higher and covers that point)
            Expect(r.exc == nil && r.ret == NO && gAppleAsked == 0, @"  ... a touch on the lower pinned window where the higher one covers it: refused, Apple not asked");
            r = Tap(g, TouchAt(150, 150, Host(u)));   // (Maps under both pins, the point inside pinned A)
            Expect(r.exc == nil && r.ret == NO && gAppleAsked == 0 && gLaidOut.count == 0, @"  ... a touch on the unpinned window where a pinned one covers it: refused");
            r = Tap(g, TouchAt(50, 50, Host(u)));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && LaidOutOnly(gContent), @"  ... a tap on the unpinned window outside both: it comes forward, the pins ordered again");
        }

        // What else the first argument may be.
        {
            NewStage(1024, 1366);
            UIView *prefs = Card(@"stage:com.apple.Preferences", CGRectMake(41, 86, 942, 1179));
            (void)Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            Pin(@"stage:com.apple.tips");
            gAppleAnswer = YES;
            Res r = Tap(prefs, TouchAt(86, 151, nil));
            Expect(r.exc == nil && r.ret == YES && gAppleArg == prefs && LaidOutOnly(gContent), @"a window card as the first argument (as the selector's name reads) is its own card");
            NSObject *other = [NSObject new];
            r = Tap(other, TouchAt(10, 1300, nil));   // (outside every card: at a card's point the card is found, the 17.5.1 case below)
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gAppleArg == other && gLaidOut.count == 0, @"neither a recognizer nor a view, the touch in no card: no abort, Apple's answer, nothing ordered");
            r = Tap(TapRecognizerOn(gContent), [NSObject new]);
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1, @"a second argument that is not a touch: no abort, Apple's answer");
        }

        // No pins: Apple's question as it is.
        {
            NewStage(1024, 1366);
            UIView *prefs = Card(@"stage:com.apple.Preferences", CGRectMake(41, 86, 942, 1179));
            UIGestureRecognizer *g = TapRecognizerOn(gContent);
            UITouch *t = TouchAt(86, 151, Host(prefs));
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(g, t);
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gAppleArg == g && gAppleTouch == t && gLaidOut.count == 0 && gSaves == 0, @"no window pinned: Apple's answer, nothing read or ordered");
        }

        // The pointer's click-down to front (17.5.1, 18.5): the recognizer's view is in the clicked card, AND any non-recognizer object or direct card view passed under "B@:@" never aborts.
        {
            NewStage(1024, 1366);
            (void)Card(@"stage:com.apple.Preferences", CGRectMake(41, 86, 942, 1179));
            UIView *tips = Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            Pin(@"stage:com.apple.tips");
            SEL clickSel = NSSelectorFromString(@"_shouldBeginClickDownToBringItemContainerForwardGesture:");
            gAppleAnswer = YES; gSaves = 0; gAppleAsked = 0; [gLaidOut removeAllObjects];
            BOOL ret = NO; NSString *exc = nil;
            @try { ret = ((BOOL (*)(id, SEL, id))DMPinSMClickForward)(gManager, clickSel, TapRecognizerOn(Host(tips))); Drain(); }
            @catch (NSException *e) { exc = e.reason; }
            Expect(exc == nil && ret == YES && gAppleAsked == 1 && gSaves == 1 && LaidOutOnly(gContent), @"the pointer's click on pinned Tips: Apple's answer, Tips noted as the last used, the content view ordered again");

            NSObject *nonRecog = [NSObject new];
            gAppleAnswer = YES; gSaves = 0; gAppleAsked = 0; [gLaidOut removeAllObjects]; exc = nil; ret = NO;
            @try { ret = ((BOOL (*)(id, SEL, id))DMPinSMClickForward)(gManager, clickSel, nonRecog); Drain(); }
            @catch (NSException *e) { exc = [NSString stringWithFormat:@"%@: %@", e.name, e.reason]; }
            Expect(exc == nil && ret == YES && gAppleAsked == 1 && gAppleArg == nonRecog && gSaves == 0 && gLaidOut.count == 0,
                   [NSString stringWithFormat:@"click-to-front passed a non-recognizer object: no abort, Apple's answer returned%@", exc ? [@" -- " stringByAppendingString:exc] : @""]);

            MSBDPinInit(&gWindowPinState);
            Pin(@"stage:com.apple.Preferences"); Pin(@"stage:com.apple.tips");
            MSBDPinTouch(&gWindowPinState, "stage:com.apple.Preferences");   // Preferences higher so touching Tips updates Tips' rank
            gAppleAnswer = YES; gSaves = 0; gAppleAsked = 0; [gLaidOut removeAllObjects]; exc = nil; ret = NO;
            @try { ret = ((BOOL (*)(id, SEL, id))DMPinSMClickForward)(gManager, clickSel, tips); Drain(); }
            @catch (NSException *e) { exc = [NSString stringWithFormat:@"%@: %@", e.name, e.reason]; }
            Expect(exc == nil && ret == YES && gAppleAsked == 1 && gAppleArg == tips && gSaves == 1 && LaidOutOnly(gContent),
                   [NSString stringWithFormat:@"click-to-front passed a UIView window card directly: card resolved without -view abort%@", exc ? [@" -- " stringByAppendingString:exc] : @""]);
        }

        // As read on the 17.5.1 iPad (1.8.9.4 device check): the recognizer is on SpringBoard's UISystemGestureView and the touch's view is that same
        // view, in the system gesture window, so neither is in a card: the card is the one on top at the touch's point.
        {
            NewStage(1024, 1366);
            UIView *contacts = Card(@"stage:com.apple.MobileAddressBook", CGRectMake(41, 86, 942, 1179));
            UIView *tips = Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            Pin(@"stage:com.apple.tips");
            DMPinSMContentLayout(gContent, NSSelectorFromString(@"layoutSubviews"));   // (the stage laid out with a pin, as on the iPad)
            SBMainSwitcherWindow *hiddenWin = [SBMainSwitcherWindow new]; hiddenWin.frame = gWin.frame; hiddenWin.screen = [UIScreen mainScreen]; hiddenWin.hidden = YES;
            SBFluidSwitcherContentView *hiddenContent = [SBFluidSwitcherContentView new]; hiddenContent.frame = hiddenWin.frame; [hiddenWin addSubview:hiddenContent];
            SBFluidSwitcherItemContainer *ghost = [SBFluidSwitcherItemContainer new]; ghost.frame = hiddenWin.frame; ghost.cardName = @"card:stage:com.apple.Maps";
            ghost.layer.zPosition = 50; [hiddenContent addSubview:ghost];
            DMPinSMNoteContentView(hiddenContent);   // (a stage once ordered with a pin, its window hidden now: never the tapped card)
            _UISystemGestureWindow *sysWin = [_UISystemGestureWindow new]; sysWin.frame = gWin.frame; sysWin.screen = [UIScreen mainScreen];
            UISystemGestureView *gv = [UISystemGestureView new]; gv.frame = sysWin.frame; [sysWin addSubview:gv];
            UIGestureRecognizer *g = TapRecognizerOn(gv);
            UITouch *(^sysTouch)(CGFloat, CGFloat) = ^UITouch *(CGFloat x, CGFloat y) { UITouch *t = [UITouch new]; t.window = sysWin; t.view = gv; t.at = CGPointMake(x, y); return t; };
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(g, sysTouch(86, 151));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1, @"system gesture view (17.5.1): a tap on Contacts outside pinned Tips, no abort, Contacts comes forward");
            Expect(LaidOutOnly(gContent) && gSaves == 0, @"  ... the card found at the touch's point: the content view ordered again (pinned Tips back on top), no pin touched");
            r = Tap(g, sysTouch(400, 500));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gSaves == 1, @"  ... a tap on pinned Tips: Tips found at the point (on top of Contacts there), Apple asked, Tips noted as the last used");
            gSaves = 0;
            r = Tap(g, sysTouch(300, 314));   // (10 pt above Tips' card: its title bar, our Stage Manager engine)
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gSaves == 1, @"  ... a tap on pinned Tips' title bar above its card: Tips found (the bar counts with the card)");
            tips.layer.zPosition = 0; contacts.layer.zPosition = 5;   // (Contacts drawn above Tips by its zPosition, though an earlier subview)
            r = Tap(g, sysTouch(400, 500));
            Expect(r.exc == nil && r.ret == NO && gAppleAsked == 0, @"  ... Contacts above Tips by zPosition: the touch there is Contacts', and pinned Tips covering the point refuses it");
            contacts.layer.zPosition = 0;
            Pin(@"stage:com.apple.MobileAddressBook");   // (both pinned: Tips older, Contacts newer)
            r = Tap(g, sysTouch(400, 500));
            Expect(r.exc == nil && r.ret == NO && gAppleAsked == 0, @"  ... both pinned, Contacts higher: a touch on Tips where Contacts covers it is refused");
            r = Tap(g, sysTouch(86, 151));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && RankOf(@"stage:com.apple.MobileAddressBook") == 2, @"  ... and a tap on Contacts comes through, Contacts stays the higher pin");
            sysWin.screen = [UIScreen new];   // (a touch on another display: no card of this stage there)
            gSaves = 0;
            r = Tap(g, sysTouch(400, 500));
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gLaidOut.count == 0 && gSaves == 0, @"  ... a touch on another display: no card of this stage found, Apple's answer, nothing ordered");
        }

        // The first tap right after a pin, before any layout of the stage (read on the 17.5.1 iPad: 'card none' then): the pin's own ordering of
        // the stage (DMWindowPinRefreshAll -> DMPinApplySMContentLayout) notes its content view, so the card is found.
        {
            NewStage(1024, 1366);
            (void)Card(@"stage:com.apple.MobileAddressBook", CGRectMake(41, 86, 942, 1179));
            (void)Card(@"stage:com.apple.tips", CGRectMake(256, 324, 512, 703));
            Pin(@"stage:com.apple.tips");
            DMPinApplySMContentLayout(gContent);   // (the pin: no layoutSubviews yet)
            _UISystemGestureWindow *sysWin = [_UISystemGestureWindow new]; sysWin.frame = gWin.frame; sysWin.screen = [UIScreen mainScreen];
            UISystemGestureView *gv = [UISystemGestureView new]; gv.frame = sysWin.frame; [sysWin addSubview:gv];
            UITouch *t = [UITouch new]; t.window = sysWin; t.view = gv; t.at = CGPointMake(400, 500);
            gAppleAnswer = YES; gSaves = 0;
            Res r = Tap(TapRecognizerOn(gv), t);
            Expect(r.exc == nil && r.ret == YES && gAppleAsked == 1 && gSaves == 1, @"the first tap on pinned Tips right after the pin, no layout yet: Tips found (its stage noted by the pin's own ordering)");
        }

        // The engines' pinned stages (Aerial / MilkyWay, every tick; review SHOULD-FIX-1): put on top of their parent once, then left alone.
        {
            gEngineOn = NO;
            NewStage(1024, 1366);
            UIView *parent = [UIView new]; parent.frame = gWin.frame; [gWin addSubview:parent];
            UIView *(^stage)(NSString *) = ^UIView *(NSString *key) { UIView *s = [UIView new]; s.cardName = [@"card:" stringByAppendingString:key]; [parent addSubview:s]; return s; };
            UIView *u1 = stage(@"stage:com.apple.Maps"), *a = stage(@"stage:com.apple.tips"), *u2 = stage(@"stage:com.apple.Preferences"), *b = stage(@"stage:com.apple.calculator");
            Pin(@"stage:com.apple.tips"); Pin(@"stage:com.apple.calculator");   // (Tips lower, Calculator higher)
            gStages = @[u1, a, u2, b];
            int perTick[4];
            for (int i = 0; i < 4; i++) { parent.fronts = 0; DMWindowPinKeepStagesOnTop(); perTick[i] = parent.fronts; }
            NSArray *subs = parent.subviews;
            Expect(subs.count == 4 && subs[2] == a && subs[3] == b, @"two pinned Aerial stages in one parent: on top, the higher pin over the lower");
            Expect(perTick[0] <= 2 && perTick[1] == 0 && perTick[2] == 0 && perTick[3] == 0,
                   [NSString stringWithFormat:@"  ... then left alone: bringSubviewToFront: per tick %d, %d, %d, %d (they were swapped on every tick)", perTick[0], perTick[1], perTick[2], perTick[3]]);
            [parent bringSubviewToFront:u2];   // (Settings raised by a tap)
            parent.fronts = 0; DMWindowPinKeepStagesOnTop(); int raised = parent.fronts;
            parent.fronts = 0; DMWindowPinKeepStagesOnTop(); int after = parent.fronts;
            subs = parent.subviews;
            Expect(subs[2] == a && subs[3] == b && raised == 2 && after == 0, @"  ... an unpinned stage raised over them: both put back once, in order, then left alone");
            MSBDPinRemove(&gWindowPinState, "stage:com.apple.calculator");
            parent.fronts = 0; DMWindowPinKeepStagesOnTop(); DMWindowPinKeepStagesOnTop();
            Expect(parent.subviews.lastObject == a && parent.fronts == 1, @"  ... Calculator unpinned: Tips, now under it, brought up once (one pin: as before)");
            UIView *parent2 = [UIView new]; [gWin addSubview:parent2];
            UIView *c = [UIView new]; c.cardName = @"card:stage:com.apple.mobilenotes"; [parent2 addSubview:c];
            UIView *u3 = [UIView new]; u3.cardName = @"card:stage:com.apple.Music"; [parent2 addSubview:u3];
            Pin(@"stage:com.apple.mobilenotes");
            gStages = @[u1, a, u2, b, c, u3];
            parent.fronts = 0; parent2.fronts = 0; DMWindowPinKeepStagesOnTop(); DMWindowPinKeepStagesOnTop();
            Expect(parent2.subviews.lastObject == c && parent2.fronts == 1 && parent.fronts == 0 && parent.subviews.lastObject == a,
                   @"  ... pinned stages in two parents (two displays): each parent ordered on its own, once");
            gEngineOn = YES;
        }

        // The last pin gone while a full-screen app is in front (660): the windows hidden behind it for the pinned one are back.
        {
            gEngineOn = NO; gMinimizedStages = [NSMutableSet set];
            NewStage(1024, 1366);
            UIView *parent = [UIView new]; parent.frame = gWin.frame; [gWin addSubview:parent];
            UIView *(^stage)(NSString *) = ^UIView *(NSString *key) { UIView *s = [UIView new]; s.cardName = [@"card:" stringByAppendingString:key]; [parent addSubview:s]; return s; };
            UIView *maps = stage(@"stage:com.apple.Maps"), *tips = stage(@"stage:com.apple.tips"), *away = stage(@"stage:com.apple.Preferences"), *put = stage(@"stage:com.apple.calculator"), *closing = stage(@"stage:com.apple.Music"), *other = stage(@"stage:com.apple.news");
            gStages = @[maps, tips, away, put, closing, other];
            gFullScreenApp = YES; gWindowsBehindApps = YES; gWindowsPinnedForward = NO;
            other.hidden = YES;   // (hidden by somebody else, before)
            Pin(@"stage:com.apple.tips");
            DMWindowPinKeepStagesOnTop();
            Expect(!tips.hidden && maps.hidden && away.hidden && put.hidden && closing.hidden, @"a full-screen app in front, Tips pinned over it: the other windows are hidden behind it");
            objc_setAssociatedObject(away, kMSWAwayKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (its desktop left)
            objc_setAssociatedObject(closing, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [gMinimizedStages addObject:put];
            MSBDPinRemove(&gWindowPinState, "stage:com.apple.tips");
            DMWindowPinKeepStagesOnTop();
            Expect(!maps.hidden && !tips.hidden, @"  ... Tips unpinned, the last pin: Maps is back (it stayed invisible, at the Home Screen too, until another window was pinned)");
            Expect(away.hidden && put.hidden && closing.hidden, @"  ... a window of another desktop, one minimized meanwhile and one closing stay as they are");
            Expect(other.hidden, @"  ... a window somebody else had hidden is left alone");
            Expect(!objc_getAssociatedObject(maps, kPinHiddenFSKey) && !objc_getAssociatedObject(away, kPinHiddenFSKey) && !objc_getAssociatedObject(put, kPinHiddenFSKey), @"  ... and none is noted as hidden by a pin any more");
            NSUInteger said = gLogLines.count; maps.hidden = YES;   // (hidden later by somebody else)
            DMWindowPinKeepStagesOnTop(); DMWindowPinKeepStagesOnTop();
            Expect(maps.hidden && gLogLines.count == said, @"  ... said once; nothing pinned, nothing hidden by a pin: nothing is touched");
            maps.hidden = NO; objc_setAssociatedObject(away, kMSWAwayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); away.hidden = NO;
            Pin(@"stage:com.apple.tips"); Pin(@"stage:com.apple.Maps");
            DMWindowPinKeepStagesOnTop();
            Expect(!maps.hidden && away.hidden, @"  ... two pinned again: Settings hidden behind the full-screen app");
            MSBDPinRemove(&gWindowPinState, "stage:com.apple.Maps");
            DMWindowPinKeepStagesOnTop();
            Expect(maps.hidden && away.hidden && !tips.hidden, @"  ... one of two pins off: Tips still pinned, the unpinned windows stay behind the app (as before)");
            MSBDPinRemove(&gWindowPinState, "stage:com.apple.tips");
            DMWindowPinKeepStagesOnTop();
            Expect(!maps.hidden && !away.hidden, @"  ... the second one off: both are back");
            gFullScreenApp = NO; gWindowsBehindApps = NO; gMinimizedStages = nil; gEngineOn = YES;
        }

        // Zetsu window level bands (DMWindowPinApplyZetsuLevels): pinned windows must stay strictly above all unpinned Zetsu windows while never exceeding kZetsuFrontLevel (1002.0).
        {
            MSBDPinInit(&gWindowPinState);
            gOverlay = nil; gDockMenuOpen = NO;
            UIWindow *(^zwin)(NSString *) = ^UIWindow *(NSString *key) {
                UIWindow *w = [UIWindow new];
                w.screen = [UIScreen mainScreen];
                w.cardName = [@"card:" stringByAppendingString:key];
                w.windowLevel = 0.0;
                return w;
            };
            UIWindow *w0 = zwin(@"zetsu:com.apple.Maps"), *w1 = zwin(@"zetsu:com.apple.tips"), *w2 = zwin(@"zetsu:com.apple.calculator"), *w3 = zwin(@"zetsu:com.apple.Preferences");
            NSArray<UIWindow *> *ord = @[w0, w1, w2, w3];

            // 0 pins: plain Zetsu levels unchanged up to unpinnedTop (1002.00)
            DMWindowPinApplyZetsuLevels(ord, kZetsuFrontLevel);
            Expect(fabs(w0.windowLevel - 1001.97) < 1e-4 && fabs(w1.windowLevel - 1001.98) < 1e-4 && fabs(w2.windowLevel - 1001.99) < 1e-4 && fabs(w3.windowLevel - 1002.00) < 1e-4,
                   @"Zetsu 0 pins: plain levels unchanged (1001.97 .. 1002.00)");

            // 1 pin (w1 pinned, w3 newest unpinned): pinned w1 at 1002.00 strictly above top unpinned w3 (1001.99)
            Pin(@"zetsu:com.apple.tips");
            DMWindowPinApplyZetsuLevels(ord, kZetsuFrontLevel);
            Expect(w1.windowLevel <= kZetsuFrontLevel + 1e-6 && w1.windowLevel > w3.windowLevel + 0.005 && w3.windowLevel > w2.windowLevel + 0.005 && w2.windowLevel > w0.windowLevel + 0.005,
                   [NSString stringWithFormat:@"Zetsu 1 pin: pinned %.2f strictly above top unpinned %.2f (<= 1002.00)", w1.windowLevel, w3.windowLevel]);

            // 2 pins (w0 rank 1, w2 rank 2; w1 & w3 unpinned): w2 (1002.00) > w0 (1001.99) > w3 (1001.98) > w1 (1001.97)
            MSBDPinInit(&gWindowPinState);
            Pin(@"zetsu:com.apple.Maps"); Pin(@"zetsu:com.apple.calculator");
            DMWindowPinApplyZetsuLevels(ord, kZetsuFrontLevel);
            Expect(w2.windowLevel <= kZetsuFrontLevel + 1e-6 && w2.windowLevel > w0.windowLevel + 0.005 && w0.windowLevel > w3.windowLevel + 0.005 && w3.windowLevel > w1.windowLevel + 0.005,
                   [NSString stringWithFormat:@"Zetsu 2 pins: rank2 %.2f > rank1 %.2f > unpinned %.2f > %.2f", w2.windowLevel, w0.windowLevel, w3.windowLevel, w1.windowLevel]);

            // 3 pins (w0 rank 1, w1 rank 2, w2 rank 3; w3 unpinned): w2 > w1 > w0 > w3
            Pin(@"zetsu:com.apple.tips");
            MSBDPinTouch(&gWindowPinState, "zetsu:com.apple.Maps");
            MSBDPinTouch(&gWindowPinState, "zetsu:com.apple.tips");
            MSBDPinTouch(&gWindowPinState, "zetsu:com.apple.calculator");
            DMWindowPinApplyZetsuLevels(ord, kZetsuFrontLevel);
            Expect(w2.windowLevel <= kZetsuFrontLevel + 1e-6 && w2.windowLevel > w1.windowLevel + 0.005 && w1.windowLevel > w0.windowLevel + 0.005 && w0.windowLevel > w3.windowLevel + 0.005,
                   @"Zetsu 3 pins: all 3 pinned windows strictly above unpinned w3 and <= 1002.00");

            // Status-bar menu open (menuHost at 999.0, unpinnedTop = 998.5) with 2 pins
            MSBDPinInit(&gWindowPinState);
            Pin(@"zetsu:com.apple.Maps"); Pin(@"zetsu:com.apple.calculator");
            UIWindow *menuHost = [UIWindow new]; menuHost.windowLevel = 999.0;
            UIView *ov = [UIView new]; [menuHost addSubview:ov]; gOverlay = ov;
            DMWindowPinApplyZetsuLevels(ord, 998.5);
            Expect(w2.windowLevel < menuHost.windowLevel && w2.windowLevel > w0.windowLevel + 0.005 && w0.windowLevel > w3.windowLevel + 0.005,
                   @"Zetsu status-bar menu open: pinned stay under menuHost and strictly above unpinned");
            gOverlay = nil;

            // Dock context menu open (gDockMenuOpen = YES, unpinnedTop = kBelowDockLevel = 24.0) with 2 pins
            gDockMenuOpen = YES;
            DMWindowPinApplyZetsuLevels(ord, kBelowDockLevel);
            Expect(w2.windowLevel <= kBelowDockLevel + 1e-6 && w2.windowLevel > w0.windowLevel + 0.005 && w0.windowLevel > w3.windowLevel + 0.005,
                   @"Zetsu Dock menu open: pinned stay <= kBelowDockLevel (24.0) and strictly above unpinned");
            gDockMenuOpen = NO;

            // Full-screen typing (unpinnedTop = -0.5): unpinned stay behind full-screen app (<= -0.5), pinned stays floating at 1002.00
            MSBDPinInit(&gWindowPinState);
            Pin(@"zetsu:com.apple.tips");
            DMWindowPinApplyZetsuLevels(ord, -0.5);
            Expect(fabs(w1.windowLevel - 1002.00) < 1e-4 && w3.windowLevel <= -0.5 + 1e-6 && w2.windowLevel < w3.windowLevel && w0.windowLevel < w2.windowLevel,
                   @"Zetsu full-screen typing: unpinned stay <= -0.5 while pinned stays floating at 1002.00");
        }

        printf("%s: %d checks, %d failed\n", fails ? "FAILED" : "ALL PASS", checks, fails);
    }
    return fails ? 1 : 0;
}
