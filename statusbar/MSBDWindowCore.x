// MSBDWindowCore.x -- the window core of MacStatusBarCore (Wave 2 M07): traffic lights and their keys, the prewarm quit set, which
// window engine is active, Enable Windowing, the active app, Auto-Lock with a window in front, windowed apps' scenes (FBScene),
// the per-tick snapshot, Dock position / auto-hide room, Window Size, resize grips, remembered positions, turns, the keyboard pill,
// click to front, windows across a respring, launches into a window, Force Quit, switcher clean-up, Fit's third window, the
// traffic lights' dots, WindowingOff, FrontBoard's scene monitor guard, the Dock's window queries, and the folded LightMagnify.h,
// TitleBarTap.h, WindowPin.h, ShowResizeHandles.h, KeepCovered.h. Mechanical move from StatusBar.x; no %ctor, 0 ungrouped hooks.
// (behaviour-preserving mechanical move, Wave 2 M07)
#define MSBD_WINDOW_CORE_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <mach-o/loader.h>
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <stdio.h>
#import <spawn.h>
#import <unistd.h>
#import <sys/time.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include <ptrauth.h>
#import <mach/mach.h>
#import <pthread.h>
#import <objc/message.h>
#import <sys/resource.h>
#import <NetworkExtension/NetworkExtension.h>
#import <sys/stat.h>
#import <notify.h>
#import <CoreText/CoreText.h>
#import <stdatomic.h>
#include <signal.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#endif
extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
#define MSB_NOTIFY CFSTR("com.besiktasliseba.macstatusbar/prefsChanged")
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDNativeWindowFinder.h"
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDMacSwitcher.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDebugTriggers.h"
#import "MSBDCrashReporter.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDInputRouter.h"
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/RestoreReveal.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#import "../common/MacPointerStatus.h"
#import "../common/MacResizeCursor.h"
#import "../common/PointerAnim.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/Hypervisor.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/UpdateCheck.h"
#import "../common/VPNRespring.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/BarBackground.h"
#import "../common/DesktopCheck.h"
#import "../common/Relaunch.h"
#import "../common/SSHSwitch.h"
#import "../common/BatteryInside.h"
#import "../common/BatteryMenu.h"
#import "../common/SleepGuard.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/BatteryHealthLink.h"
#import "../common/ScrollTurn.h"
#import "../common/NativeTurn.h"
#import "../common/WindowSceneRule.h"
#import "../common/SmoothDrag.h"
#import "../common/DisplayPrefs.h"
#import "../common/MenuBarHeight.h"
#import "../common/MenuBarSize.h"
#import "../common/BarEnds.h"
#import "../common/MacCardLook.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"   // (their helpers StatusBar.x alone calls)
#include "SMWindowKey.h"   // (StatusBar.x includes it before the moved code too)
#include "TitleBarRule.h"   // (StatusBar.x includes it before the moved code too)
#include "../common/LightFeel.h"   // (1.8.9.7: the traffic lights' symbols fade; the finger's pill follows the finger directly)
#include "../common/WindowOrder.h"   // (StatusBar.x includes it before the moved code too)
#include "FitPlan.h"   // (StatusBar.x includes it before the moved code too)
#pragma clang diagnostic pop
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$ _logos_orig$MSBDWindowCoreMain$FBScene$updateSettings$withTransitionContext$   // (Wave 2 M07: its hook is in %group MSBDWindowCoreMain now)
#define _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$ _logos_orig$MSBDWindowCoreMain$FBScene$updateSettings$withTransitionContext$completion$   // (Wave 2 M07: its hook is in %group MSBDWindowCoreMain now)
#include "MSBDPublishedExports.h"   // (the 17 published symbols defined here stay exported, as in 1.8.9.5.1)
#import "MSBDWindowCoreCore.h"
#import "MSBDWindowCore.h"

// (forward declarations StatusBar.x had for the code below)
static int DMDockPositionRead(void);
static int DMDockSideNow(CGSize screen);   // (the side the Dock stands on, 0 at the bottom)
static CGRect DMDockSideDesktopOf(CGSize shape, int side);
static CGRect DMDockSideKept(CGRect window, unsigned how);
static BOOL DMDockAutoHides(void);   // (Settings > Dock > Automatically Hide and Show the Dock, 1.8.4: the Dock takes no room while it hides itself -- near DMUsableArea)
static void DMDockAutoHideSMTick(BOOL smOn);   // (... and Stage Manager's own Dock tick kept matching it, with the Stage Manager engine)
static void DMDockAutoHideSyncSM(NSString *why);
static int gDMDockAutoHideTaken;   // (the answer the room for windows stands on; defined with the rest, near DMDockSideNow)
static int DMDockRoomNow(void);     // (the answer taken now: 1 / 0, -1 not known yet -- the Dock part not loaded)
static int DMDockRoomSaved(void);   // (the answer saved with the windows: DockAutoHide.h MSBDRoomToSave)
static BOOL DMDockRoomChangedSinceSave(void);   // (the windows placed for another answer than the one taken now: MSBDRoomAtStart, known only)
static BOOL DMDockAutoHideLive(BOOL *loaded);
static int DMDockAutoHideStoredOn(void);
static BOOL DMDockAutoHidesOn(UIScreen *s);   // (1.8.7: one display's Dock hiding itself -- its own setting; the iPad's screen DMDockAutoHides())
static BOOL DMDockAutoHidesForIdentity(id identity);   // (... by a stage's display)
static BOOL DMDockAutoHideAnyTakenOn(void);   // (another display's room stands on a Dock hiding itself)
// ===== end of the code above this slice in StatusBar.x =====
static BOOL gStyleMilkyWay = YES;       // Settings > Mac Status Bar > Window Buttons > Style MilkyWay Buttons

// The look of the traffic lights, shared by the status bar dots and MilkyWay's window buttons.
static UIColor *DMLightColor(NSInteger i) {
    switch (i) {
        case 0:  return [UIColor colorWithRed:1.0 green:0.373 blue:0.341 alpha:1];      // red    #FF5F57
        case 1:  return [UIColor colorWithRed:0.996 green:0.737 blue:0.180 alpha:1];    // orange #FEBC2E
        default: return [UIColor colorWithRed:0.157 green:0.784 blue:0.251 alpha:1];    // green  #28C840
    }
}
// The green button is like macOS's: outward arrows on something that can go full screen (a MilkyWay window), inward arrows on
// something that is full screen and will shrink out of it (the status bar lights, shown for a full-screen app).
static NSString *DMLightSymbolName(NSInteger i, BOOL inward) {
    if (i == 0) return @"xmark";
    if (i == 1) return @"minus";
    return inward ? @"arrow.down.right.and.arrow.up.left" : @"arrow.up.left.and.arrow.down.right";
}
// One dot with its symbol inside, as a plain view (no touches of its own).
static UIView *DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) {
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kLightDot, kLightDot)];
    dot.backgroundColor = DMLightColor(i);
    dot.layer.cornerRadius = kLightDot / 2.0;
    dot.userInteractionEnabled = NO;
    dot.tag = 300 + i;   // (which light: DMLightGroup reads it)
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:7.0 weight:UIImageSymbolWeightHeavy];
    UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:DMLightSymbolName(i, inward) withConfiguration:cfg]];
    glyph.tintColor = [UIColor colorWithWhite:0.0 alpha:0.62];
    glyph.contentMode = UIViewContentModeCenter;
    glyph.frame = dot.bounds;
    glyph.userInteractionEnabled = NO;
    [dot addSubview:glyph];
    if (glyphOut) *glyphOut = glyph;
    return dot;
}
// ---- one behaviour for every set of traffic lights (28 Sep, from Stage Manager / macOS) -------------------------------------------------
// Colored on the active app's window, grey on the others; the symbols (x, -, arrows) only while a finger is down on a light or a pointer is over the
// three. A group is refreshed when the active app changes (DMLightGroupsRefresh, from the tick's front-app check) and when it is lit or unlit --
// never per frame. The status bar's lights (no app of their own) are always the active app's.
static NSString *DMActiveBundleForLights(void);
static const void *kLightGroupKey = &kLightGroupKey;
static const void *kLightDisabledKey = &kLightDisabledKey;   // (a dot shown greyed for another reason -- a full-screen-only app's green: left alone)
#ifndef MSBD_DMLIGHTGROUP_DECLARED   // (Wave 2 M07: MSBDCoreInternal.h declares DMLightGroup for every module TU, the same declaration)
@interface DMLightGroup : NSObject
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, copy) NSString *(^bundle)(void);   // nil: always active
@property (nonatomic) BOOL lit;
- (void)apply;
- (void)down;
- (void)up;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
#endif   // (MSBD_DMLIGHTGROUP_DECLARED)
static NSHashTable<DMLightGroup *> *gLightGroups;
// Guided Access (1.3.7, audit M-7): while a session runs every set of lights takes no touches -- red would close or force quit the one app the iPad
// is kept in, yellow would send it home. The container (the lights' view, or the title bar they sit in) is switched off and what it was is kept,
// so the end of the session gives exactly that back (DMGuidedAccessChanged); a set made during the session starts off. It is also hidden from
// assistive features for the session: VoiceOver and Switch Control use a button without a touch, which a switched-off view does not stop (the
// iPad 2's device test, 5 Oct: a played session, red on the session app's Stage Manager title bar used that way closed its window).
static BOOL gGALightsInert = NO;
static const void *kGALightsWasKey = &kGALightsWasKey, *kGALightsAXWasKey = &kGALightsAXWasKey;
static void DMGALightsContainerInert(UIView *c, BOOL inert) {
    if (!c) return;
    NSNumber *was = objc_getAssociatedObject(c, kGALightsWasKey);
    if (inert && !was) {
        objc_setAssociatedObject(c, kGALightsWasKey, @(c.userInteractionEnabled), OBJC_ASSOCIATION_RETAIN_NONATOMIC); c.userInteractionEnabled = NO;
        objc_setAssociatedObject(c, kGALightsAXWasKey, @(c.accessibilityElementsHidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC); c.accessibilityElementsHidden = YES;
    } else if (!inert && was) {
        c.userInteractionEnabled = was.boolValue; objc_setAssociatedObject(c, kGALightsWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        c.accessibilityElementsHidden = [objc_getAssociatedObject(c, kGALightsAXWasKey) boolValue]; objc_setAssociatedObject(c, kGALightsAXWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// (the active app, as the lights last saw it: refreshed with every group when it changes -- MilkyWay's per-frame window layout asked for it every
//  frame, logic test P3)
static NSString *gLightsActiveBundle = nil;
static BOOL gLightsActiveKnown = NO;
static UIColor *DMLightOffColor(void) {
    static UIColor *c;
    if (!c) c = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { return t.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:0.33 alpha:1] : [UIColor colorWithWhite:0.80 alpha:1]; }];
    return c;
}
// (Magnify Traffic Lights' pointer, 1.8.8: the light group tells the magnifier its hover, its lights' touches and each -apply -- LightMagnify.h)
static BOOL DMLightMagnifyHover(UIView *container, UIHoverGestureRecognizer *g, BOOL over, CGPoint p);
static void DMLightMagnifyClick(UIView *container, BOOL down);
static void DMLightMagnifyCheck(UIView *container);
// The symbols of one light to their state (1.8.9.7, LightFeel.h): shown by their alpha, faded over `fade` s (0: at once). A symbol a disabled
// green hid (DMLights) is shown again here once that light is no longer disabled, as the hidden flag did it before.
#if MSBD_FEEL_FB11_SHIPPED
static void DMLightGlyphTo(UIView *g, BOOL lit, double fade) {
    CGFloat to = lit ? 1.0 : 0.0;
    if (g.hidden) { g.alpha = 0.0; g.hidden = NO; }
    if (!(fade > 0.0)) { if (g.alpha != to) g.alpha = to; return; }
    [UIView animateWithDuration:fade delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ g.alpha = to; } completion:nil];
}
#endif
@implementation DMLightGroup {
    BOOL _glyphSeen, _glyphLit;   // (1.8.9.7: the symbols' state the last -apply left: a change of it fades, anything else is at once)
}
- (void)apply {
    NSString *mine = self.bundle ? self.bundle() : nil;
    if (self.bundle && !gLightsActiveKnown) { gLightsActiveBundle = DMActiveBundleForLights(); gLightsActiveKnown = YES; }
    BOOL active = !self.bundle || (mine.length && [mine isEqualToString:gLightsActiveBundle]);
    double fade = MSBDLightGlyphFade(_glyphSeen, _glyphLit, self.lit);
    _glyphSeen = YES; _glyphLit = self.lit;
    for (UIView *dot in self.dots) {
        if ([objc_getAssociatedObject(dot, kLightDisabledKey) boolValue]) continue;
        dot.backgroundColor = active || self.lit ? DMLightColor(dot.tag - 300) : DMLightOffColor();
#if MSBD_FEEL_FB11_SHIPPED
        for (UIView *g in dot.subviews) if ([g isKindOfClass:[UIImageView class]]) DMLightGlyphTo(g, self.lit, fade);
#else
        (void)fade;
        for (UIView *g in dot.subviews) if ([g isKindOfClass:[UIImageView class]]) g.hidden = !self.lit;
#endif
    }
    DMLightMagnifyCheck(self.container);   // (Magnify Traffic Lights, 1.8.8: a set grown under the pointer goes back at once when its window moved, hid or went -- LightMagnify.h)
}
- (void)setLit:(BOOL)lit { if (_lit == lit) return; _lit = lit; [self apply]; }
- (void)down { DMLightMagnifyClick(self.container, YES); self.lit = YES; }
- (void)up { DMLightMagnifyClick(self.container, NO); self.lit = NO; }
- (void)hover:(UIHoverGestureRecognizer *)g {   // (over any of the three lights all three show, as on macOS)
    BOOL over = NO;
    CGPoint p = [g locationInView:self.container];
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) {
        for (UIView *dot in self.dots) {
            UIView *cell = dot.superview ?: dot;
            CGRect r = [cell convertRect:cell.bounds toView:self.container];
            if (CGRectContainsPoint(CGRectInset(r, -2.0, -4.0), p)) { over = YES; break; }
        }
    }
    BOOL held = DMLightMagnifyHover(self.container, g, over, p);   // (Magnify Traffic Lights, 1.8.8: the light under the pointer grows a little; YES: a click or a resting pointer keeps them)
    self.lit = over || held;
}
@end
static void DMLightMagnifyAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots);   // (Magnify Traffic Lights: LightMagnify.h)
// Makes a set of lights behave that way (once per container; later calls only refresh). buttons: the lights' touch targets (touch down lights them).
static DMLightGroup *DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) {
    if (!container) return nil;
    DMLightGroup *g = objc_getAssociatedObject(container, kLightGroupKey);
    if (!g) {
        g = [DMLightGroup new];
        g.container = container;
        objc_setAssociatedObject(container, kLightGroupKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [container addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:g action:@selector(hover:)]];
        if (!gLightGroups) gLightGroups = [NSHashTable weakObjectsHashTable];
        [gLightGroups addObject:g];
        if (gGALightsInert) DMGALightsContainerInert(container, YES);
    }
    for (UIControl *b in buttons) {
        // (VoiceOver, Switch Control, Voice Control, Full Keyboard Access: each light says what it does -- 1.3.7, audit M-3. Which light it is comes
        //  from its dot's tag; a label already there -- one of ours set by the caller, or an engine's own -- is kept)
        if (!b.accessibilityLabel.length) {
            NSInteger which = -1;
            for (UIView *sub in b.subviews) if (sub.tag >= 300 && sub.tag <= 302) { which = sub.tag - 300; break; }
            if (which < 0) { NSUInteger i = [buttons indexOfObjectIdenticalTo:b]; if (i < dots.count && dots[i].tag >= 300 && dots[i].tag <= 302) which = dots[i].tag - 300; }
            if (which >= 0) b.accessibilityLabel = which == 0 ? @"Close" : (which == 1 ? @"Minimize" : @"Full Screen");
        }
        if ([[b actionsForTarget:g forControlEvent:UIControlEventTouchDown] count]) continue;
        [b addTarget:g action:@selector(down) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
        [b addTarget:g action:@selector(up) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    }
    g.dots = dots;
    g.bundle = bundle;
    [g apply];
    DMLightMagnifyAttach(container, buttons, dots);   // (a finger on the lights grows them into a pill to pick from: LightMagnify.h, 1.8.6)
    return g;
}
static BOOL DMShowResizeHandlesTickNeeded(void);
static void DMShowResizeHandlesFollow(void);
static void DMShowResizeHandlesLoadPref(void);
static BOOL DMShowResizeHandlesForStage(UIView *w);
static BOOL DMShowResizeHandlesForSMCard(UIView *card);
static void DMShowResizeHandlesSyncSMCards(void);
#if DEBUG
static void DMShowResizeHandlesInfo(void);
#endif
static void DMLightGroupsRefresh(void) {
    gLightsActiveBundle = DMActiveBundleForLights(); gLightsActiveKnown = YES;
    for (DMLightGroup *g in gLightGroups.allObjects) [g apply];
    if (DMShowResizeHandlesTickNeeded()) DMShowResizeHandlesFollow();
}
// (forward declarations StatusBar.x had for the code below)
static NSArray<UIWindow *> *DMAllWindows(void);
static NSString *DMOtherHalfQuarter(NSString *halfSlot, BOOL first);
static void DMSnapInvalidate(void);
static void DMSnapBegin(void);
static void DMSnapEnd(void);
static UIView *DMKeepCoveredActive(UIView *top);   // (KeepCovered.h, at the end: the active window while windows it covers are kept above it)
static void DMKeepCoveredTouched(UIView *s);   // (... a window touched where it is)
static void DMKeepCoveredTick(void);   // (... every tick while the switch is on)
static void DMKeepCoveredByHand(UIView *v);   // (... a window handled by hand: its title bar touched, a move or a resize by hand ended)
static void DMKeepCoveredReset(void);   // (... the switch turned on or off: nothing kept from before)
static void DMTitleTapAttach(UIView *bar, int kind);   // (TitleBarTap.h, at the end: our double tap on a title bar, once)
static void DMTitleTapSettingChanged(void);   // (TitleBarTap.h: the setting changed -- the engines' own bar double taps off or back on with it)
static BOOL DMSnapOff(void);
static CGRect DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
static void DMSnapMoveEnded(UIView *st);
static void DMBehindDockMoveEnded(UIView *st);   // (a window the user left behind the Dock, Aerial / Zetsu / MilkyWay4: 1.8.7.5, with snapping)
// ---- Use Stock Status Bar (Settings > Status Bar; off by default): the whole run is one mode, decided in %ctor (a change needs a respring). ----
// ==== SECTION: LightMagnify.h ====
// LightMagnify.h -- Magnify Traffic Lights (1.8.6, KT 10 Nov): a finger down on a set of red / yellow / green grows them into a small frosted pill
// with their symbols, the light under the finger the biggest; sliding along picks another; lifting on a light does what that light does (its own
// button's actions, run as a tap on it would run them); lifting away from the pill does nothing. The pill grows from the lights' own corner to the
// right and down and stays inside the window or bar they sit in (the layout and the pick: common/LightMagnify.h, tools/test-lightmagnify.sh).
// Every set of lights goes through DMLightGroupAttach (the stage windows', Zetsu's, MilkyWay's, Stage Manager's title bars, our own windows', the
// menu bar's for a full-screen app), so every one of them gets it there. The pill is a finger's only. A trackpad's or mouse's pointer (1.8.8, KT 19 Nov:
// "apply to cursor too but less") grows the lights where they are, a little: the light under the pointer 1.4 times its size, its neighbours less,
// no pill; the symbols show as before, and a pointer's click is the light's own click as before (the block "the pointer" below). Off (Settings >
// Windows & Multitasking > Magnify Traffic Lights, one switch for both): the recognizer takes no touch, nothing grows, and every light behaves
// exactly as before.
#include "../common/LightMagnify.h"
static BOOL DMScreenOnAndUnlocked(void);   // (StatusBar.x: a hold ends with the screen off or locked)
static void DMLightMagnifyWatchTouches(void);   // (below: SpringBoard's touches noted from the first hover over a set of lights, 1.8.8)
static double gLightPtrTouchAt = 0;   // (... the last one: a hover's cancel right after a touch is the touch's, never held)
static BOOL gLightPtrTouchesNoted = NO;   // (... and they are: the hook is in -- without it a hold could not end at a touch, and none is made)
static unsigned long long DMLightPtrFadeState(void);   // (below: pointeruid's word on the pointer's fade, common/PointerFade.h -- a hold ends at it, D48)
static void DMLightMagnifyWatchFade(void);   // (below: ... watched from the first hold)

static BOOL gLightMagnify = YES;   // (Magnify Traffic Lights, key magnifyTrafficLights: on unless switched off -- DMLoadPrefs)
static const void *kLightMagnifierKey = &kLightMagnifierKey;

@interface DMLightMagnifier : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIControl *> *buttons;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, strong) UILongPressGestureRecognizer *press;
// while the pill is out
@property (nonatomic, weak) UIView *host;
@property (nonatomic, strong) UIView *space;          // in the host, laid exactly over the lights' container (its turn and scale too): the pill's coordinates
@property (nonatomic, strong) UIView *outer;           // the pill's shadow and place (in the host)
@property (nonatomic, strong) UIVisualEffectView *pill;
@property (nonatomic, strong) NSArray<NSNumber *> *shown;   // which of self.dots are in the pill (the visible ones, in order)
@property (nonatomic, strong) NSMutableArray<UIView *> *bigDots;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *dotAlphas;
@property (nonatomic) CGPoint anchor;
@property (nonatomic) CGFloat base;
@property (nonatomic) CGRect box;
@property (nonatomic) NSInteger pick;
@property (nonatomic) CGFloat offset;         // the finger -> the point the pill follows (relative: the light first touched stands for the finger)
@property (nonatomic) MSBDLightMag drawn;   // the layout last drawn: the lift picks against what the finger sees
@end
// the pointer (1.8.8): its state (common/LightMagnify.h, MSBDLightPtr) and what it last drew -- the block "the pointer" below
@interface DMLightMagnifier () {
    MSBDLightPtr _lp;
    double _shadowW, _shadowH;   // (1.8.9.7: the size the open pill's shadow path was last made for; 0: none yet -- LightFeel.h MSBDLightShadowStale)
}
@property (nonatomic, strong) NSArray<NSNumber *> *ptrTarget;       // each light's size last set (one per self.dots; nil at rest)
@property (nonatomic, strong) NSArray<NSNumber *> *ptrLastTarget;   // ... and at the last rest by a hover's end (a click right after puts them back)
@property (nonatomic, weak) UIHoverGestureRecognizer *ptrHover;     // the lights' hover (DMLightGroup's), read live: is it hovering now
@property (nonatomic) BOOL ptrOver;               // its last report was over the lights (the symbols show)
@property (nonatomic) CGRect ptrBox;              // the window box in the container's space, taken once per visit to the lights (ptrBoxValid)
@property (nonatomic) BOOL ptrBoxValid;
@property (nonatomic) CGPoint ptrAt;              // the pointer's last place, in its screen's fixed space (a window moved, hid or went under it)
@property (nonatomic, weak) UIScreen *ptrScreen;
@property (nonatomic) NSInteger ptrBig;           // the light drawn biggest (the log), -1 none
@property (nonatomic) unsigned ptrHoldGen;        // each hold's own chain of looks (a look of an earlier hold's stops)
@property (nonatomic) int ptrHoldLooks;
@property (nonatomic) long ptrLogState;           // the hover's state last logged
@end
static __weak DMLightMagnifier *gLightPtrHolder;   // the set whose hover is held (one pointer: one at a time)
static BOOL gLightPtrLive = NO;   // a set has something of the pointer's on it (MSBDLightPtrWantsTouches): the sendEvent: pass-through's gate, a plain load
static __weak DMLightMagnifier *gLightPtrLiveSet;   // ... the set that turned it on last (one pointer: one at a time)

@implementation DMLightMagnifier
// Visible lights: a hidden green (windowing off, an app that has no full-screen) is left out of the pill.
- (NSArray<NSNumber *> *)visibleLights {
    NSMutableArray *v = [NSMutableArray array];
    for (NSUInteger i = 0; i < self.dots.count && i < self.buttons.count; i++) {
        UIView *b = self.buttons[i], *d = self.dots[i];
        if (b.hidden || b.alpha < 0.01 || d.hidden || !d.window) continue;
        [v addObject:@(i)];
        if (v.count == kMSBDLightMagMaxDots) break;
    }
    return v;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    NSString *why = nil;
    UIView *c = self.container;
    NSArray *vis = nil;
    if (!gLightMagnify) why = @"switched off";
    else if (gGALightsInert) why = @"Guided Access";
    else if (touch.type != UITouchTypeDirect) why = @"not a finger";
    else if (DMDesktopPointerTouch(touch, nil)) why = @"not a finger (pointer)";   // (a click on a light is the light's own click, as before)
    else if (!c || !c.window || !c.userInteractionEnabled) why = @"no window";
    else if ((vis = [self visibleLights]).count < 2) why = @"fewer than two lights shown";
    else {
        CGRect u = CGRectNull;
        for (NSNumber *i in vis) { UIView *b = self.buttons[i.unsignedIntegerValue]; u = CGRectUnion(u, [b convertRect:b.bounds toView:c]); }
        if (!CGRectContainsPoint(CGRectInset(u, -4.0, -4.0), [touch locationInView:c])) why = @"off the lights";
    }
    if (why && gLightMagnify) DMLog([NSString stringWithFormat:@"[lights] magnify: not for this touch (%@, in %@)", why, NSStringFromClass([c.window class])]);
    MSBDLightPtrMark(&_lp, touch.type == UITouchTypeIndirectPointer || [why isEqualToString:@"not a finger (pointer)"], CACurrentMediaTime());   // (1.8.8: the pointer's own click, marked)
    return why == nil;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    DMLog([NSString stringWithFormat:@"[lights] magnify: the press may begin (in %@)", NSStringFromClass([self.container.window class])]);
    return YES;
}
// The box the pill stays in: the window round the lights -- the nearest view round them that clips, is rounded or masked (an engine's window, e.g.
// an Aerial stage) and holds them whole -- so it never goes past the window's edge (1.5 pt in from it). The pill
// itself is drawn in the lights' UIWindow: an engine's window lays its own subviews out (an Aerial stage moved it under its title bar, m02).
- (UIView *)findBoxView {
    UIView *c = self.container, *v = c.superview;
    while (v) {
        BOOL edge = v.clipsToBounds || v.layer.cornerRadius > 1.0 || v.layer.mask || [v isKindOfClass:[UIWindow class]];
        if (edge && CGRectContainsRect(CGRectInset(v.bounds, -1.0, -1.0), [c convertRect:c.bounds toView:v])) return v;
        v = v.superview;
    }
    return c.window;
}
- (MSBDLightMag)layoutAt:(CGFloat)fingerX finger:(BOOL)has {
    return MSBDLightMagLayout((int)self.shown.count, self.anchor.x, self.anchor.y, self.base, fingerX, has ? 1 : 0,
                              CGRectGetMinX(self.box), CGRectGetMinY(self.box), CGRectGetMaxX(self.box), CGRectGetMaxY(self.box));
}
- (void)applyLayout:(MSBDLightMag)L {
    self.outer.frame = CGRectMake(L.pillX, L.pillY, L.pillW, L.pillH);
    self.pill.frame = self.outer.bounds;
    self.pill.layer.cornerRadius = L.pillH / 2.0;
    if (MSBDLightShadowStale(_shadowW, _shadowH, L.pillW, L.pillH)) {   // (1.8.9.7: not for every finger move -- half a point of size or more)
        self.outer.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.outer.bounds cornerRadius:L.pillH / 2.0].CGPath;
        _shadowW = L.pillW; _shadowH = L.pillH;
    }
    for (NSUInteger k = 0; k < self.bigDots.count && k < (NSUInteger)L.n; k++) {
        UIView *d = self.bigDots[k];
        CGFloat s = L.size[k];
        d.bounds = CGRectMake(0, 0, s, s);
        d.center = CGPointMake(L.cx[k] - L.pillX, L.cy - L.pillY);
        d.layer.cornerRadius = s / 2.0;
        UIView *glyph = d.subviews.firstObject;
        glyph.frame = CGRectInset(d.bounds, s * 0.2, s * 0.2);
        glyph.alpha = self.pick < 0 ? 0.55 : ((NSInteger)k == self.pick ? 1.0 : 0.7);
    }
}
// The pill as it starts and ends: each light where it is now, the pill round them (outer, its pill and big lights given: a closing pill keeps its own
// while a new one may open).
- (void)collapse:(UIView *)outer pill:(UIView *)pill big:(NSArray<UIView *> *)big {
    UIView *h = outer.superview ?: self.space;
    CGRect u = CGRectNull;
    NSMutableArray *rects = [NSMutableArray array];
    for (NSNumber *i in self.shown) { UIView *d = self.dots[i.unsignedIntegerValue]; CGRect r = [d convertRect:d.bounds toView:h]; [rects addObject:[NSValue valueWithCGRect:r]]; u = CGRectUnion(u, r); }
    if (CGRectIsNull(u)) return;
    u = CGRectInset(u, -2.0, -2.0);
    outer.frame = u; pill.frame = outer.bounds; pill.layer.cornerRadius = u.size.height / 2.0;
    outer.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:outer.bounds cornerRadius:u.size.height / 2.0].CGPath;
    _shadowW = 0; _shadowH = 0;   // (a pill opening or closing: its next layout makes the shadow path for its own size)
    for (NSUInteger k = 0; k < big.count && k < rects.count; k++) {
        CGRect r = [rects[k] CGRectValue];
        UIView *d = big[k];
        d.bounds = CGRectMake(0, 0, r.size.width, r.size.height);
        d.center = CGPointMake(CGRectGetMidX(r) - u.origin.x, CGRectGetMidY(r) - u.origin.y);
        d.layer.cornerRadius = r.size.width / 2.0;
        UIView *glyph = d.subviews.firstObject;
        glyph.frame = CGRectInset(d.bounds, r.size.width * 0.2, r.size.width * 0.2);
        glyph.alpha = 0.0;
    }
}
- (void)openAt:(CGPoint)p {
    if (_lp.grown || _lp.held) { _lp.held = 0; [self pointerRest:NO why:@"a finger"]; }   // (1.8.8: a finger after the pointer: the lights at their own size first, its animation gone, so the pill opens from their size)
    UIView *c = self.container, *h = c.window, *bv = [self findBoxView];
    NSArray *vis = [self visibleLights];
    if (!h || !bv || vis.count < 2) return;
    self.host = h; self.shown = vis; self.pick = -1;
    // (the pill is laid out in the container's own coordinates and drawn in the UIWindow through a view laid exactly over the container: the window may
    //  not be turned as the interface is -- the menu bar's lights for a full-screen app sit in SpringBoard's switcher window, in the screen's portrait
    //  space -- and an engine's window lays its own subviews out)
    CGPoint o = [c convertPoint:CGPointZero toView:h], ux = [c convertPoint:CGPointMake(1, 0) toView:h], uy = [c convertPoint:CGPointMake(0, 1) toView:h];
    CGAffineTransform U = CGAffineTransformMake(ux.x - o.x, ux.y - o.y, uy.x - o.x, uy.y - o.y, 0, 0);
    UIView *space = [[UIView alloc] initWithFrame:CGRectZero];
    space.userInteractionEnabled = NO;
    space.bounds = c.bounds;
    space.transform = U;
    CGPoint mid = CGPointMake(CGRectGetMidX(c.bounds), CGRectGetMidY(c.bounds));   // (o is the container's point (0, 0): the centre is its bounds' mid from there)
    CGPoint um = CGPointApplyAffineTransform(mid, U);
    space.center = CGPointMake(o.x + um.x, o.y + um.y);
    [h addSubview:space];
    self.space = space;
    UIView *first = self.dots[[vis.firstObject unsignedIntegerValue]];
    CGRect fr = [first convertRect:first.bounds toView:c];
    self.anchor = fr.origin; self.base = fr.size.width > 0 ? fr.size.width : kLightDot;
    CGFloat corner = 1.5;   // (a flat margin: the pill's own round ends sit inside a window's round corner -- 30 % of the radius pushed it 8 pt down, m03)
    CGRect box = CGRectIntersection(CGRectInset([bv convertRect:bv.bounds toView:c], corner, corner), [h convertRect:h.bounds toView:c]);
    self.box = CGRectIsNull(box) ? [h convertRect:h.bounds toView:c] : box;
    self.outer = [[UIView alloc] initWithFrame:CGRectZero];
    self.outer.userInteractionEnabled = NO;
    self.outer.layer.shadowColor = UIColor.blackColor.CGColor; self.outer.layer.shadowOpacity = 0.22; self.outer.layer.shadowRadius = 6.0; self.outer.layer.shadowOffset = CGSizeMake(0, 2);
    self.pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    self.pill.clipsToBounds = YES;
    self.pill.layer.borderWidth = 0.5; self.pill.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.28].CGColor;
    [self.outer addSubview:self.pill];
    self.bigDots = [NSMutableArray array]; self.dotAlphas = [NSMutableArray array];
    for (NSNumber *i in vis) {
        UIView *real = self.dots[i.unsignedIntegerValue];
        NSInteger which = real.tag - 300;
        BOOL disabled = [objc_getAssociatedObject(real, kLightDisabledKey) boolValue];
        UIView *d = [[UIView alloc] initWithFrame:CGRectZero];
        d.backgroundColor = disabled ? real.backgroundColor : DMLightColor(which >= 0 && which <= 2 ? which : (NSInteger)i.unsignedIntegerValue);
        UIImageView *rg = nil;
        for (UIView *s in real.subviews) if ([s isKindOfClass:[UIImageView class]]) { rg = (UIImageView *)s; break; }
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:roundf(self.base * 1.2) weight:UIImageSymbolWeightHeavy];
        UIImage *img = rg.image ? [rg.image imageByApplyingSymbolConfiguration:cfg] : [UIImage systemImageNamed:DMLightSymbolName(which, NO) withConfiguration:cfg];
        UIImageView *g = [[UIImageView alloc] initWithImage:img];
        g.contentMode = UIViewContentModeScaleAspectFit;
        g.tintColor = [UIColor colorWithWhite:0.0 alpha:disabled ? 0.3 : 0.62];
        [d addSubview:g];
        [self.outer addSubview:d];
        [self.bigDots addObject:d];
        [self.dotAlphas addObject:@(real.alpha < 0.01 ? 1.0 : real.alpha)];   // (0: an earlier pill still going: the light's own is 1)
    }
    [space addSubview:self.outer];
    [self collapse:self.outer pill:self.pill big:self.bigDots];
    for (NSNumber *i in vis) self.dots[i.unsignedIntegerValue].alpha = 0.0;   // (the real lights wait under the pill: they come back as it goes)
    CGPoint fp = [self.press locationInView:c];
    // (the light under the finger by the lights' own places stands for the finger: drawn the biggest, and a lift without a slide picks it)
    int touched = 0; CGFloat best = CGFLOAT_MAX;
    for (NSUInteger k = 0; k < vis.count; k++) {
        UIView *d = self.dots[[vis[k] unsignedIntegerValue]];
        CGFloat dx = fabs(CGRectGetMidX([d convertRect:d.bounds toView:c]) - fp.x);
        if (dx < best) { best = dx; touched = (int)k; }
    }
    CGFloat vx = MSBDLightMagVirtualX((int)vis.count, touched, self.anchor.x, self.anchor.y, self.base, fp.x,
                                      CGRectGetMinX(self.box), CGRectGetMinY(self.box), CGRectGetMaxX(self.box), CGRectGetMaxY(self.box));
    self.offset = vx - fp.x;
    MSBDLightMag L = [self layoutAt:vx finger:YES];
    self.pick = MSBDLightMagPick(L, vx, fp.y);
    self.drawn = L;
    [UIView animateWithDuration:0.36 delay:0 usingSpringWithDamping:0.74 initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ [self applyLayout:L]; } completion:nil];
    DMLog([NSString stringWithFormat:@"[lights] magnify: %lu lights out under a finger (base %.1f pt, pill %@, in %@)", (unsigned long)vis.count, self.base,
           NSStringFromCGRect(CGRectMake(L.pillX, L.pillY, L.pillW, L.pillH)), NSStringFromClass([h class])]);
    DMLog([NSString stringWithFormat:@"[lights] magnify: kept inside %@ %@ (the lights' own space; turned %.0f deg in the window)", NSStringFromClass([bv class]), NSStringFromCGRect(self.box), atan2(U.b, U.a) * 180.0 / M_PI]);
}
- (void)moveTo:(CGPoint)p {
    if (!self.outer || !self.space) return;
    CGFloat vx = p.x + self.offset;
    MSBDLightMag L = [self layoutAt:vx finger:YES];
    self.pick = MSBDLightMagPick(L, vx, p.y);
    self.drawn = L;
#if MSBD_FEEL_FB11_SHIPPED
    [UIView performWithoutAnimation:^{ [self applyLayout:L]; }];   // (1.8.9.7: with the finger, no ease behind it; the opening spring, if still running, adds to it)
#else
    [UIView animateWithDuration:0.14 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut
                     animations:^{ [self applyLayout:L]; } completion:nil];
#endif
}
- (void)closeRunning:(NSInteger)pick {
    UIView *outer = self.outer, *pill = self.pill, *space = self.space;
    NSArray *big = [self.bigDots copy];
    NSArray *shown = self.shown, *alphas = [self.dotAlphas copy];
    NSArray *dots = self.dots, *buttons = self.buttons;
    self.outer = nil; self.pill = nil; self.bigDots = nil; self.space = nil;
    if (outer) {
        [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseIn animations:^{
            [self collapse:outer pill:pill big:big];
            outer.alpha = 0.0;
        } completion:^(BOOL done) {
            [outer removeFromSuperview]; [space removeFromSuperview];
            for (NSUInteger k = 0; k < shown.count && k < alphas.count; k++) if ([shown[k] unsignedIntegerValue] < dots.count) ((UIView *)dots[[shown[k] unsignedIntegerValue]]).alpha = [alphas[k] doubleValue];
        }];
    }
    if (pick < 0 || pick >= (NSInteger)shown.count) { DMLog(@"[lights] magnify: let go away from the lights: nothing"); return; }
    NSUInteger i = [shown[pick] unsignedIntegerValue];
    if (i >= buttons.count) return;
    UIControl *b = buttons[i];
    UIView *dot = dots[i];
    if ([objc_getAssociatedObject(dot, kLightDisabledKey) boolValue] || !b.enabled || b.hidden) { DMLog(@"[lights] magnify: let go on a light that does nothing here"); return; }
    DMLog([NSString stringWithFormat:@"[lights] magnify: let go on light %ld: its own action", (long)(dot.tag - 300)]);
    dispatch_async(dispatch_get_main_queue(), ^{ [b sendActionsForControlEvents:UIControlEventTouchUpInside]; });   // (as a tap on that light runs it)
}
- (void)pressed:(UILongPressGestureRecognizer *)g {
    switch (g.state) {
        case UIGestureRecognizerStateBegan: [self openAt:[g locationInView:self.container]]; break;
        case UIGestureRecognizerStateChanged: if (self.outer) [self moveTo:[g locationInView:self.container]]; break;
        case UIGestureRecognizerStateEnded: {
            NSInteger pick = -1;
            if (self.outer) { CGPoint p = [g locationInView:self.container]; pick = MSBDLightMagPick(self.drawn, p.x + self.offset, p.y); }
            [self closeRunning:pick];
            break;
        }
        case UIGestureRecognizerStateCancelled: case UIGestureRecognizerStateFailed: [self closeRunning:-1]; break;
        default: break;
    }
}
// ---- the pointer (1.8.8): grown where they are, a little, under a trackpad's or mouse's pointer ----
// The lights' hover (DMLightGroup -hover:) hands every report to the magnifier (DMLightMagnifyHover, below the class). Inside a usable light's own
// button every shown light gets its size from common/LightMagnify.h (MSBDLightPtrScales: 1.4x under the pointer, its neighbours a little, each kept
// inside its own button and its window, never below 1), as its dot's transform. Nothing else is written here: no frame, bounds, centre or alpha, no
// recognizer; a click is the light's own as before, and the light drawn biggest is the one it hits. 0.16 s to grow, 0.12 s to follow, 0.22 s back,
// ease-out / in-out, no spring (an overshoot would pass a capped light's edge); a new animation only when a size moves by more than kMSBDLightPtrMove.
// The state and its decisions are plain C (MSBDLightPtr, Mac-tested): a click in either order with UIKit's cancel; a finger after the pointer
// (openAt's first statement); a stale grow (-apply's look: the pointer's last place in its screen's fixed space, every view up to the window shown);
// UIKit's cancel under a resting pointer held as the Dock holds it (backboardd's place, on the iPad's own screen) until the pointer fades (D48).
// Logs "[lights] pointer:".
- (BOOL)pointerVisible {   // on screen: the container and every view up to its window shown, the window too
    UIView *c = self.container;
    if (!c.window || c.window.hidden) return NO;
    for (UIView *v = c; v; v = v.superview) if (v.hidden || v.alpha < 0.01) return NO;
    return YES;
}
- (CGRect)pointerDotRect:(UIView *)d inView:(UIView *)v {   // a light's own rect as if not grown (its centre and bounds: a transform moves neither)
    CGSize s = d.bounds.size;
    CGRect r = CGRectMake(d.center.x - s.width / 2.0, d.center.y - s.height / 2.0, s.width, s.height);
    return d.superview ? [d.superview convertRect:r toView:v] : CGRectNull;
}
// The box a grown light stays in: findBoxView's walk (the nearest view round them that clips, is rounded or masked, else the UIWindow), holding the
// lights themselves, not their container -- with Aerial 5.x's own theme off the lights' view sticks out of the stage, and the box was the screen.
- (UIView *)pointerBoxView:(CGRect)lights {
    UIView *c = self.container, *v = c.superview;
    while (v) {
        BOOL edge = v.clipsToBounds || v.layer.cornerRadius > 1.0 || v.layer.mask || [v isKindOfClass:[UIWindow class]];
        if (edge && CGRectContainsRect(CGRectInset(v.bounds, -1.0, -1.0), [c convertRect:lights toView:v])) return v;
        v = v.superview;
    }
    return c.window;
}
// The shown lights as common/LightMagnify.h reads them, in the container's space (map: each one's index in self.dots); with the window box when asked
// (taken once per visit to the lights: a window moves with its lights; the hover leaving them, or a rest, has it taken again the next time).
- (void)pointerRow:(MSBDLightRow *)r map:(NSUInteger *)map box:(BOOL)withBox {
    UIView *c = self.container;
    memset(r, 0, sizeof *r);
    CGRect u = CGRectNull;
    for (NSNumber *n in [self visibleLights]) {
        NSUInteger i = n.unsignedIntegerValue;
        int k = r->n;
        if (k >= kMSBDLightMagMaxDots) break;
        UIControl *b = self.buttons[i];
        UIView *d = self.dots[i];
        CGRect dr = [self pointerDotRect:d inView:c], br = [b convertRect:b.bounds toView:c];
        if (CGRectIsNull(dr)) continue;
        r->cx[k] = CGRectGetMidX(dr); r->cy[k] = CGRectGetMidY(dr); r->size[k] = dr.size.width;
        r->cellMinX[k] = CGRectGetMinX(br); r->cellMinY[k] = CGRectGetMinY(br); r->cellMaxX[k] = CGRectGetMaxX(br); r->cellMaxY[k] = CGRectGetMaxY(br);
        r->usable[k] = b.enabled && ![objc_getAssociatedObject(d, kLightDisabledKey) boolValue];   // (the bar's green greyed for a full-screen-only app: never)
        map[k] = i;
        r->n++;
        u = CGRectUnion(u, dr);
    }
    if (!withBox || CGRectIsNull(u) || !c.window) return;
    if (!self.ptrBoxValid) {
        UIView *bv = [self pointerBoxView:u], *h = c.window;
        CGRect win = [h convertRect:h.bounds toView:c];
        CGRect box = CGRectIntersection(CGRectInset([bv convertRect:bv.bounds toView:c], kMSBDLightPtrMargin, kMSBDLightPtrMargin), win);
        self.ptrBox = CGRectIsNull(box) ? win : box;
        self.ptrBoxValid = YES;
    }
    r->boxMinX = CGRectGetMinX(self.ptrBox); r->boxMinY = CGRectGetMinY(self.ptrBox); r->boxMaxX = CGRectGetMaxX(self.ptrBox); r->boxMaxY = CGRectGetMaxY(self.ptrBox);
}
- (void)pointerDraw:(NSArray<NSNumber *> *)t over:(NSTimeInterval)duration curve:(UIViewAnimationOptions)curve {   // each light's size as its dot's transform
    NSArray<UIView *> *dots = self.dots;
    [UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState | curve animations:^{
        for (NSUInteger i = 0; i < dots.count && i < t.count; i++) {
            CGFloat k = t[i].doubleValue;
            dots[i].transform = k > 1.0 ? CGAffineTransformMakeScale(k, k) : CGAffineTransformIdentity;
        }
    } completion:nil];
}
- (NSString *)pointerSizes {   // each light's size read back from its dot's transform (a capture may miss a grown view: the log tells)
    NSMutableArray *a = [NSMutableArray array];
    for (UIView *d in self.dots) [a addObject:[NSString stringWithFormat:@"%.2f", d.transform.a]];
    return [a componentsJoinedByString:@" / "];
}
// The pointer at p (the container's space) over the lights, or held there: the sizes under it, or back to rest off the buttons.
- (void)pointerAt:(CGPoint)p {
    UIView *c = self.container;
    UIScreen *sc = c.window.screen;
    self.ptrScreen = sc;
    self.ptrAt = sc ? [c convertPoint:p toCoordinateSpace:sc.fixedCoordinateSpace] : p;   // (-apply's look: the window may move under a still pointer)
    if (!gLightMagnify || gGALightsInert || self.outer || !c.window) {
        if (_lp.grown) [self pointerRest:YES why:self.outer ? @"the finger's pill is out" : @"switched off"];
        return;
    }
    MSBDLightRow r;
    NSUInteger map[kMSBDLightMagMaxDots] = {0};
    [self pointerRow:&r map:map box:YES];
    double s[kMSBDLightMagMaxDots];
    int under = MSBDLightPtrScales(&r, p.x, p.y, s);
    double top = 1.0;
    for (int k = 0; k < r.n; k++) top = fmax(top, s[k]);
    if (under < 0 || !(top > 1.0 + 1e-6)) {
        if (_lp.grown) [self pointerRest:YES why:under < 0 ? @"the pointer is off the buttons" : @"no room to grow here"];
        return;
    }
    NSMutableArray<NSNumber *> *t = [NSMutableArray array];
    for (NSUInteger i = 0; i < self.dots.count; i++) [t addObject:@1.0];
    for (int k = 0; k < r.n; k++) if (map[k] < t.count) t[map[k]] = @(s[k]);
    BOOL first = !_lp.grown, moved = first || self.ptrTarget.count != t.count;
    for (NSUInteger i = 0; !moved && i < t.count; i++) if (fabs(t[i].doubleValue - self.ptrTarget[i].doubleValue) > kMSBDLightPtrMove) moved = YES;
    if (!moved) return;   // (a pointer moving straight up and down starts nothing)
    _lp.grown = 1;
    self.ptrTarget = t;
    [self pointerDraw:t over:first ? 0.16 : 0.12 curve:UIViewAnimationOptionCurveEaseOut];
    NSInteger big = (NSInteger)map[under];
    if (first) DM_FEATURE_MARK("lights-pointer-grow");
    if (first || big != self.ptrBig) {
        self.ptrBig = big;
        DMLog([NSString stringWithFormat:@"[lights] pointer: %@ light %ld under the pointer: sizes %@ (read back), box %@, in %@", first ? @"grown," : @"now",
               (long)(self.dots[big].tag - 300), [self pointerSizes], NSStringFromCGRect(self.ptrBox), NSStringFromClass([c.window class])]);
    }
}
// Back to their own size: over 0.22 s, or at once -- then a grow still running is taken off too (setting the transform does not take it off, and it
// kept drawing the grow on a visible window). Its last sizes are kept for a click right after (ptrLastTarget).
- (void)pointerRest:(BOOL)animated why:(NSString *)why {
    if (self.ptrTarget) self.ptrLastTarget = self.ptrTarget;
    _lp.grown = 0;
    self.ptrBoxValid = NO; self.ptrBig = -1; self.ptrTarget = nil;
    [self pointerLiveOff];
    NSArray<UIView *> *dots = self.dots;
    void (^back)(void) = ^{ for (UIView *d in dots) if (!CGAffineTransformIsIdentity(d.transform)) d.transform = CGAffineTransformIdentity; };
    if (animated) [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseInOut animations:back completion:nil];
    else {
        [UIView performWithoutAnimation:back];
        for (UIView *d in dots) for (NSString *k in d.layer.animationKeys) {
            CAAnimation *a = [d.layer animationForKey:k];
            if ([a isKindOfClass:[CAPropertyAnimation class]] && [((CAPropertyAnimation *)a).keyPath hasPrefix:@"transform"]) [d.layer removeAnimationForKey:k];
        }
    }
    DMLog([NSString stringWithFormat:@"[lights] pointer: back to rest%@ (%@)", animated ? @"" : @" at once", why]);
}
- (void)pointerRegrow {   // a pointer click right after the hover's end (UIKit's cancel came first): the sizes back for the click, over 0.08 s
    NSArray<NSNumber *> *t = self.ptrLastTarget;
    if (t.count != self.dots.count) { _lp.grown = 0; return; }
    [self pointerLiveOn];
    self.ptrTarget = t;
    [self pointerDraw:t over:0.08 curve:UIViewAnimationOptionCurveEaseOut];
    DMLog([NSString stringWithFormat:@"[lights] pointer: held for a click (its touch down came after UIKit's cancel): the sizes back, %@", [self pointerSizes]]);
}
- (BOOL)pointerClicking {   // a pointer click in progress on the set, read live: a light's button tracking, the press's last touch the pointer's
    if (!_lp.markPointer) return NO;
    for (NSNumber *i in [self visibleLights]) if (self.buttons[i.unsignedIntegerValue].isTracking) return YES;
    return NO;
}
- (BOOL)pointerHovering {   // the lights' hover now (UIKit's Began or Changed), read live
    UIHoverGestureRecognizer *g = self.ptrHover;
    return g && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);
}
- (BOOL)pointerInBand:(CGPoint)q {   // over the lights as DMLightGroup -hover: counts it: a light's cell, 2 pt wider each side, 4 pt taller
    if (!isfinite(q.x) || !isfinite(q.y)) return NO;
    for (UIView *dot in self.dots) {
        UIView *cell = dot.superview ?: dot;
        if (CGRectContainsPoint(CGRectInset([cell convertRect:cell.bounds toView:self.container], -2.0, -4.0), q)) return YES;
    }
    return NO;
}
- (void)pointerUnlight {   // the symbols off with a hold's end (the light group's lit), unless UIKit's hover is over them again
    if ([self pointerHovering]) return;
    DMLightGroup *g = objc_getAssociatedObject(self.container, kLightGroupKey);
    g.lit = NO;
}
// SpringBoard's touches matter to this set only while it has something of the pointer's on it (MSBDLightPtrWantsTouches: the symbols shown, a grow,
// a hold), so the pass-through of -[SpringBoard sendEvent:] notes them only then (gLightPtrLive, read before any message). On at each report over the
// lights, a grow put back for a click, a hold's start and each look that keeps it; off once the set that turned it on has nothing left (a rest, the
// hover off the lights), and the note checks it too.
- (BOOL)pointerWantsTouches { return MSBDLightPtrWantsTouches(&_lp, self.ptrOver) != 0; }
- (void)pointerLiveOn {
    if (gLightPtrLive && gLightPtrLiveSet == self) return;
    gLightPtrLive = YES; gLightPtrLiveSet = self;
    DMLog([NSString stringWithFormat:@"[lights] pointer: SpringBoard's touches noted for this set (in %@)", NSStringFromClass([self.container.window class])]);
}
- (void)pointerLiveOff {
    if (!gLightPtrLive || gLightPtrLiveSet != self || [self pointerWantsTouches]) return;
    gLightPtrLive = NO; gLightPtrLiveSet = nil;
    DMLog(@"[lights] pointer: SpringBoard's touches no longer noted (nothing of the pointer's on the lights)");
}
- (void)pointerLogState:(UIGestureRecognizerState)st over:(BOOL)over now:(double)now {   // the hover's state changes (not each move)
    if ((long)st == self.ptrLogState) return;
    self.ptrLogState = (long)st;
    NSString *name = st == UIGestureRecognizerStateBegan ? @"began" : st == UIGestureRecognizerStateChanged ? @"changed" : st == UIGestureRecognizerStateEnded ? @"ended"
                   : st == UIGestureRecognizerStateCancelled ? @"cancelled" : [NSString stringWithFormat:@"state %ld", (long)st];
    DMLog([NSString stringWithFormat:@"[lights] pointer: hover %@ (%@; %.3f s after SpringBoard's last touch; a light tracking a pointer's click: %@; in %@)", name,
           over ? @"over the lights" : @"not over them", gLightPtrTouchAt > 0 ? now - gLightPtrTouchAt : -1.0, [self pointerClicking] ? @"yes" : @"no",
           NSStringFromClass([self.container.window class])]);
}
// Every report of the lights' hover: over (the sizes under the pointer, a hold ends: UIKit has it again) or not (MSBDLightPtrHoverOff's answer).
// YES: the lights stay as they are, lit -- kept for a click, or held under a resting pointer.
- (BOOL)pointerHover:(UIHoverGestureRecognizer *)g over:(BOOL)over at:(CGPoint)p {
    double now = CACurrentMediaTime();
    [self pointerLogState:g.state over:over now:now];
    if (MSBDLightPtrIdle(&_lp, over, self.ptrOver)) return NO;   // (off the lights with nothing of the pointer's on them -- a move over the title bar round them: no work)
    self.ptrHover = g;
    if (over) {
        if (MSBDLightPtrHoverOver(&_lp)) { if (gLightPtrHolder == self) gLightPtrHolder = nil; DMLog(@"[lights] pointer: UIKit has the pointer again (the hold ends)"); }
        self.ptrOver = YES;
        if (gLightMagnify && !gGALightsInert) { [self pointerLiveOn]; DMLightMagnifyWatchTouches(); }
        [self pointerAt:p];
        return NO;
    }
    BOOL shown = self.ptrOver || _lp.grown;
    self.ptrOver = NO;
    self.ptrBoxValid = NO;   // (the window box is taken once per visit to the lights: they may move against it before the next)
    if (!gLightMagnify || gGALightsInert) {
        _lp.held = 0;
        if (_lp.grown) [self pointerRest:YES why:@"switched off"];
        [self pointerLiveOff];
        return NO;
    }
    UIScreen *sc = self.container.window.screen;
    BOOL own = (!sc || sc == [UIScreen mainScreen]) && gLightPtrTouchesNoted;   // (backboardd's place is the iPad's; a touch must be seen to end a hold)
    switch (MSBDLightPtrHoverOff(&_lp, (long)g.state, [self pointerClicking], shown, own, self.outer != nil, now, gLightPtrTouchAt)) {
        case MSBDLightPtrKeep:
            DMLog(@"[lights] pointer: held for a click (UIKit's cancel came after the click's touch)");
            return YES;
        case MSBDLightPtrHold:
            [self pointerHoldStart];
            return _lp.held != 0;   // (its first look may end it at once -- the lights hidden or gone, the screen off or locked: then unlit, as before)
        case MSBDLightPtrRest:
            [self pointerRest:YES why:g.state == UIGestureRecognizerStateCancelled ? @"UIKit cancelled the hover" : g.state == UIGestureRecognizerStateEnded ? @"the hover ended" : @"the pointer left the lights"];
            return NO;
        default:
            [self pointerLiveOff];   // (nothing of the pointer's left on the set: SpringBoard's touches no longer noted for it)
            return NO;
    }
}
// A light's touch down (TouchDown, TouchDragEnter) or up (TouchUpInside / Outside, TouchCancel, TouchDragExit).
- (void)pointerClick:(BOOL)down {
    double now = CACurrentMediaTime();
    if (down) {
        if (MSBDLightPtrClickDown(&_lp, gLightMagnify && !gGALightsInert, self.outer != nil, self.press.state == UIGestureRecognizerStatePossible, now) == MSBDLightPtrRegrow) [self pointerRegrow];
        else if (_lp.grown && [self pointerClicking]) DMLog(@"[lights] pointer: a click's touch down on the grown lights (before UIKit's cancel): their sizes stay for the click");
        return;
    }
    if (MSBDLightPtrClickUp(&_lp, [self pointerHovering]) == MSBDLightPtrRest) [self pointerRest:YES why:@"a click ended"];
}
// -apply's look: a grown or held set goes back at once when the pointer's last place is no longer on one of its buttons (its window moved, by the
// Window menu, a shortcut, KeyPilot or Fit, under a still pointer whose hover still says Changed), it is hidden (an ancestor too: a stage hidden, not
// removed) or gone, switched off, or nothing hovers or holds it. Never during a click or a live hover on a light.
- (void)pointerCheck {
    if (!_lp.grown && !_lp.held) return;
    UIView *c = self.container;
    UIScreen *sc = c.window.screen;
    BOOL visible = [self pointerVisible], onButton = NO, held = _lp.held;
    if (visible && sc == self.ptrScreen) {
        CGPoint q = sc ? [c convertPoint:self.ptrAt fromCoordinateSpace:sc.fixedCoordinateSpace] : self.ptrAt;
        MSBDLightRow r;
        NSUInteger map[kMSBDLightMagMaxDots] = {0};
        [self pointerRow:&r map:map box:NO];
        onButton = MSBDLightPtrButtonAt(&r, q.x, q.y, 0.5) >= 0;   // (half a point of slop: the place went to the screen's space and back)
    }
    if (MSBDLightPtrCheck(&_lp, [self pointerClicking], [self pointerHovering], visible, gLightMagnify && !gGALightsInert, onButton) != MSBDLightPtrRestNow) return;
    [self pointerRest:NO why:!visible ? @"no hover: the lights hid or went" : (!onButton ? @"no hover: the window moved under the pointer" : @"no hover or hold, or switched off")];
    if (held) { if (gLightPtrHolder == self) gLightPtrHolder = nil; [self pointerUnlight]; }
}
// A resting pointer (H, 1.8.8: the Dock's hold, common/DockHover.h): UIKit's cancel with no touch before it is held while backboardd has the pointer
// over the lights -- read off the main thread, in its shape only, as the Dock's hold and the side Dock's reveal read it, in the iPad's own region
// (PointerRegion.h) --, often at first, less while it rests; UIKit's hover beginning again takes over; a touch, the pointer elsewhere, not known, no
// pointing device, the screen off or locked, the lights hidden or gone end it. So does the pointer's fade (D48, 1.8.8): iPadOS hides a resting pointer
// (on the test iPads UIKit's cancel here IS that fade, about 8 s after the last move), and pointeruid says so (common/PointerFade.h) -- at each look
// and the moment it changes (pointerFadeNote), so the lights are back at rest with the fade, not grown and lit under no pointer.
- (void)pointerHoldStart {
    self.ptrHoldGen++;
    self.ptrHoldLooks = 0;
    gLightPtrHolder = self;
    [self pointerLiveOn];
    DMLog([NSString stringWithFormat:@"[lights] pointer: UIKit cancelled the hover with no touch before it (%.3f s after the last): held while the pointer is over the lights",
           gLightPtrTouchAt > 0 ? CACurrentMediaTime() - gLightPtrTouchAt : -1.0]);
    DMLightMagnifyWatchFade();   // (once: from the first hold on, pointeruid's word on the fade is heard -- before the first look reads it)
    [self pointerHoldLook:self.ptrHoldGen];
}
- (void)pointerHoldDone:(NSString *)why {   // the hold is over (the state already says so): back to rest, the symbols off
    if (gLightPtrHolder == self) gLightPtrHolder = nil;
    [self pointerRest:YES why:[@"the hold ends: " stringByAppendingString:why]];
    [self pointerUnlight];
}
- (void)pointerTouched {   // SpringBoard saw a touch (a finger hides the pointer, a click is the user's): a hold ends
    if (MSBDLightPtrTouchBegan(&_lp, CACurrentMediaTime()) == MSBDLightPtrUnhold) [self pointerHoldDone:@"a touch or a click"];
}
- (void)pointerFadeNote {   // pointeruid said the pointer faded or shows again (D48): a hold ends at the fade, unless UIKit's hover began again
    if (MSBDLightPtrFade(&_lp, [self pointerHovering], DMLightPtrFadeState(), CACurrentMediaTime()) == MSBDLightPtrUnhold) [self pointerHoldDone:@"the pointer faded"];
}
- (void)pointerHoldLook:(unsigned)gen {
    if (!_lp.held || gen != self.ptrHoldGen) return;   // (ended, or a later hold has its own looks: one backboardd read at a time)
    NSString *gone = !gLightMagnify || gGALightsInert ? @"switched off" : (self.outer ? @"the finger's pill is out" : (![self pointerVisible] ? @"the lights hid or went"
                   : (!DMScreenOnAndUnlocked() ? @"the screen is off or locked" : nil)));
    if (gone) { MSBDLightPtrHoldLook(&_lp, MSBDHoverHoldEnd, CACurrentMediaTime()); [self pointerHoldDone:gone]; return; }
    if ([self pointerHovering]) { MSBDLightPtrHoldLook(&_lp, MSBDHoverHoldUIKit, CACurrentMediaTime()); if (gLightPtrHolder == self) gLightPtrHolder = nil; DMLog(@"[lights] pointer: UIKit has the pointer again"); return; }
    if (MSBDLightPtrFade(&_lp, NO, DMLightPtrFadeState(), CACurrentMediaTime()) == MSBDLightPtrUnhold) { [self pointerHoldDone:@"the pointer faded"]; return; }   // (UIKit's hover not begun: just above)
    id app = [UIApplication sharedApplication];
    SEL pms = NSSelectorFromString(@"mousePointerManager"), att = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    id pm = [app respondsToSelector:pms] ? ((id (*)(id, SEL))objc_msgSend)(app, pms) : nil;
    BOOL attached = ![pm respondsToSelector:att] || ((BOOL (*)(id, SEL))objc_msgSend)(pm, att);
    static dispatch_queue_t q;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macstatusbar.lights.hoverhold", DISPATCH_QUEUE_SERIAL);
    __weak DMLightMagnifier *ws = self;
    dispatch_async(q, ^{
        Class k = objc_getClass("BKSMousePointerService");
        id svc = k && [(id)k respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)k, @selector(sharedInstance)) : nil;
        SEL gp = sel_registerName("globalPointerPosition");
        Method mt = svc ? class_getInstanceMethod(object_getClass(svc), gp) : NULL;
        BOOL known = mt && !strcmp(method_getTypeEncoding(mt) ?: "", "{CGPoint=dd}16@0:8");
        CGPoint g = known ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, gp) : CGPointMake(NAN, NAN);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMLightMagnifier *m = ws;
            if (!m || !m->_lp.held || gen != m.ptrHoldGen || !m.container.window) return;
            CGPoint n = CGPointMake(NAN, NAN), p = CGPointMake(NAN, NAN);
            if (known && DMPtrIPadNative(g, &n) > 0) p = [m.container convertPoint:n fromCoordinateSpace:[UIScreen mainScreen].fixedCoordinateSpace];
            double now = CACurrentMediaTime();
            switch (MSBDLightPtrHoldLook(&m->_lp, MSBDHoverHoldStep([m pointerHovering], known, attached, [m pointerInBand:p]), now)) {
                case MSBDLightPtrKeep: {
                    DM_FEATURE_MARK("lights-pointer-held");
                    [m pointerLiveOn];
                    [m pointerAt:p];
                    double next = MSBDHoverHoldInterval(m.ptrHoldLooks++);
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(next * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws pointerHoldLook:gen]; });
                    break;
                }
                case MSBDLightPtrUnhold:
                    [m pointerHoldDone:known ? @"the pointer is no longer over the lights" : @"the pointer's place can't be read here"];
                    break;
                default:
                    if (gLightPtrHolder == m) gLightPtrHolder = nil;
                    DMLog(@"[lights] pointer: UIKit has the pointer again");
                    break;
            }
        });
    });
}
// ---- end of the pointer
@end

// Called by DMLightGroupAttach for every set of lights (once per container; later calls refresh the buttons and dots).
static void DMLightMagnifyAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots) {
    if (!container || buttons.count < 2 || buttons.count != dots.count) return;
    DMLightMagnifier *m = objc_getAssociatedObject(container, kLightMagnifierKey);
    if (!m) {
        m = [DMLightMagnifier new];
        m.container = container;
        UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc] initWithTarget:m action:@selector(pressed:)];
        press.minimumPressDuration = 0.0;
        press.allowableMovement = CGFLOAT_MAX;
        press.cancelsTouchesInView = YES;   // (the light's own tap is cancelled: the pill decides what the lift does)
        press.allowedTouchTypes = @[@(UITouchTypeDirect)];   // (a pointer's click comes as type 0 too: -gestureRecognizer:shouldReceiveTouch: refuses it)
        press.delegate = m;
        m.press = press;
        [container addGestureRecognizer:press];
        objc_setAssociatedObject(container, kLightMagnifierKey, m, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    m.buttons = buttons;
    m.dots = dots;
}

// The pointer's entry points (1.8.8): from the light group (StatusBar.x DMLightGroup) and from SpringBoard's touches. Out of line, so a crash in them
// falls in this file, which the crash map gives to Magnify Traffic Lights (tools/crashmap-rules.txt), not to the status bar or the traffic lights.
// The lights' hover (DMLightGroup -hover:, every report): YES while the lights are kept as they are -- for a click, or held under a resting pointer
// (the group keeps them lit, the symbols on).
__attribute__((noinline)) static BOOL DMLightMagnifyHover(UIView *container, UIHoverGestureRecognizer *g, BOOL over, CGPoint p) {
    DMLightMagnifier *m = container ? objc_getAssociatedObject(container, kLightMagnifierKey) : nil;
    return m ? [m pointerHover:g over:over at:p] : NO;
}
// A light's touch down (TouchDown, TouchDragEnter: down YES) or up (TouchUpInside, TouchUpOutside, TouchCancel, TouchDragExit).
__attribute__((noinline)) static void DMLightMagnifyClick(UIView *container, BOOL down) {
    DMLightMagnifier *m = container ? objc_getAssociatedObject(container, kLightMagnifierKey) : nil;
    [m pointerClick:down];
}
// DMLightGroup -apply's look (every front change, every MilkyWay4 layout pass, the bar's lights' layout, each lighting): a stale grow goes back at once.
__attribute__((noinline)) static void DMLightMagnifyCheck(UIView *container) {
    DMLightMagnifier *m = container ? objc_getAssociatedObject(container, kLightMagnifierKey) : nil;
    [m pointerCheck];
}
// A touch SpringBoard sees (any type but a finger on the trackpad, as the Dock's hold notes them, dock/Dock.x): a hover's cancel right after it is the
// touch's, never held, and a hold running ends. Only while a set has something of the pointer's on it (gLightPtrLive): the set that turned it on gone
// or with nothing left turns it off here.
__attribute__((noinline)) static void DMLightMagnifyTouchNote(UIEvent *event) {
    if (![gLightPtrLiveSet pointerWantsTouches]) {
        gLightPtrLive = NO; gLightPtrLiveSet = nil;
        DMLog(@"[lights] pointer: SpringBoard's touches no longer noted (the set went or has nothing of the pointer's left)");
        return;
    }
    for (UITouch *t in event.allTouches) if (t.phase == UITouchPhaseBegan && t.type != UITouchTypeIndirect) {
        gLightPtrTouchAt = CACurrentMediaTime();
        [gLightPtrHolder pointerTouched];
        break;
    }
}
// -[SpringBoard sendEvent:] sees every touch (an app's too, through the system gestures' window): hooked once, at the first hover over a set of lights
// with the switch on, and only passed on (the crash map passes over it, as over the other sendEvent: hooks: tools/crashmap-rules.txt). It stays in for
// the rest of SpringBoard's life (another hook may sit on top of it), so it looks at an event only through plain loads first: switched off, in Guided
// Access, or with nothing of the pointer's on any set of lights, an event costs those loads and no message.
static void (*o_DMLightMagnifySendEvent)(id, SEL, UIEvent *);
__attribute__((noinline)) static void DMLightMagnifySendEvent(id self, SEL _cmd, UIEvent *event) {
    if (gLightMagnify && !gGALightsInert && gLightPtrLive && event.type == UIEventTypeTouches) DMLightMagnifyTouchNote(event);
    o_DMLightMagnifySendEvent(self, _cmd, event);
}
static void DMLightMagnifyWatchTouches(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard");
    SEL s = @selector(sendEvent:);
    if (sb && class_getInstanceMethod(sb, s)) {
        MSHookMessageEx(sb, s, (IMP)DMLightMagnifySendEvent, (IMP *)&o_DMLightMagnifySendEvent);
        gLightPtrTouchesNoted = o_DMLightMagnifySendEvent != NULL;
        DMLog(@"[lights] pointer: SpringBoard's touches noted from now on (a resting pointer's hold ends at a touch)");
    } else DMLog(@"[lights] pointer: no -[SpringBoard sendEvent:]: UIKit's cancel under a resting pointer is not held");
}
// The pointer's fade (D48, 1.8.8): MacPointer in pointeruid says when iPadOS hides the pointer and when it shows again (common/PointerFade.h), a Darwin
// notification and its state. Heard from the first hold on (never at a constructor): each change goes to the set held then (pointerFadeNote), and each
// look of a hold reads the state (one notifyd read, at most every 0.12 s while a hold runs). Not heard (the watch not in): nothing said, the hold as before.
static int gLightPtrFadeToken = 0;
static BOOL gLightPtrFadeHeard = NO;
static unsigned long long DMLightPtrFadeState(void) {
    uint64_t v = MSBDPointerFadeUnsaid;
    if (gLightPtrFadeHeard && notify_get_state(gLightPtrFadeToken, &v) != NOTIFY_STATUS_OK) v = MSBDPointerFadeUnsaid;
    return v;
}
static void DMLightMagnifyWatchFade(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    gLightPtrFadeHeard = notify_register_dispatch(kMSBDPointerFadeNote, &gLightPtrFadeToken, dispatch_get_main_queue(), ^(int t) {
        DMLog([NSString stringWithFormat:@"[lights] pointer: pointeruid says the pointer %@%@", DMLightPtrFadeState() == MSBDPointerFadeHidden ? @"faded" : @"shows",
               gLightPtrHolder ? @" (a set is held)" : @""]);
        [gLightPtrHolder pointerFadeNote];
    }) == NOTIFY_STATUS_OK;
    DMLog([NSString stringWithFormat:@"[lights] pointer: the pointer's fade heard from now on (pointeruid's word: %llu, 0 nothing said, 1 faded, 2 shows)", DMLightPtrFadeState()]);
}
// ==== END SECTION: LightMagnify.h ====
// ---- Use Stock Status Bar (Settings > Status Bar; off by default): the whole run is one mode, decided in %ctor (a change needs a respring). ----
// (forward declarations StatusBar.x had for the code below)
static void DMSaveWindowState(void);
#if DEBUG
static void DMPostAppBridgeAction(NSString *bundleID, NSString *action);   // defined below
#endif
static DMEngine DMActiveEngine(void);
static UIView *DMStageForBundle(NSString *bundleID);
static void DMAerialClose(NSString *bundleID);
static double DMAerialCloseForQuit(NSString *bundleID);   // (Aerial 5.1+: the window's own close animation first; the delay before the app is ended)
static NSSet<NSString *> *DMSwitcherBundleIDs(id sw);
static NSSet<NSString *> *DMLiveRunningBundleIDs(void);
static BOOL DMMSWBundleAway(NSString *b);   // (its window is on another Mac Switcher desktop: defined with the scene sync)
static NSArray<UIView *> *DMAerialStagesAll(void);
static NSString *DMStageBundle(UIView *stage);
// ==== the prewarm quit set ========================================================================================================================
// The apps the user has quit (our red light, our Force Quit, or the App Switcher's swipe-up): iOS must not prewarm them again until the user opens
// one themselves. SpringBoard keeps the set; the PrewarmBlockTweak part, loaded only into dasd (the prewarm scheduler), reads it and refuses the
// prewarm launch of an app on it. The set is kept in our own preferences (so it survives a respring), written to a file of its own for dasd, and a
// Darwin notification tells dasd when it changes. Capped so it can never grow without bound; the oldest drops first.
// (The file, 1.7.0: dasd read our preferences through cfprefsd, which answers a sandboxed process only for the domains its sandbox allows -- on
//  palera1n dasd got an empty set and refused nothing -- and cfprefsd writes the file it keeps them in 4 to 10 s after a change: common/PrewarmQuitSet.h.
//  Ours is written at once, before dasd is told, and again at every start, so it is the set SpringBoard has, also after the preferences changed
//  while SpringBoard was not running. Since 1.7.1 the file is also the block's switch -- there means on -- so dasd decides from its first prewarm
//  on; the notify state SpringBoard published at its start for that is gone: a dasd started before it saw "off".)
#include "../common/PrewarmQuitSet.h"
#define MSB_PREWARM_DOMAIN  CFSTR("com.besiktasliseba.macstatusbar.prewarm")
#define MSB_PREWARM_SETKEY  CFSTR("quitSet")
#define MSB_PREWARM_CHANGED "com.besiktasliseba.macstatusbar.prewarm.changed"
#define MSB_PREWARM_REPUBLISH "com.besiktasliseba.macstatusbar.prewarm.republish"
#define MSB_PREWARM_CAP 128
static NSMutableArray<NSString *> *gPrewarmQuitSet;   // ordered, oldest first
// Settings > Windows & Multitasking > Prewarm Apps (1.7.5 item 6; key prewarmApps; never set: off on a 2 GB iPad, on with more -- 1.7.7,
// common/PrewarmDefault.h): off, the same file tells dasd to refuse every prewarm, not only the set's (common/PrewarmQuitSet.h). Read with the other
// settings (DMLoadPrefs, before the set's file is first written); the set is kept either way, so the apps the user quit stay refused when it is
// switched on again.
#include "../common/PrewarmDefault.h"
static BOOL gPrewarmAppsOn = YES;
static void DMPrewarmQuitWriteFile(void) {   // the set as dasd reads it (atomically: dasd never sees half a file)
    NSData *d = MSBDPrewarmQuitSetPlist([gPrewarmQuitSet copy], !gPrewarmAppsOn);
    if (![d writeToFile:@kMSBDPrewarmQuitSetFile atomically:YES]) DMLog(@"[prewarm] the quit set's file for dasd could not be written");
}
static void DMPrewarmQuitPublish(void) {   // persist across resprings, write dasd's file, then tell dasd
    CFPreferencesSetValue(MSB_PREWARM_SETKEY, (__bridge CFArrayRef)[gPrewarmQuitSet copy], MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMPrewarmQuitWriteFile();
    notify_post(MSB_PREWARM_CHANGED);
}
static void DMPrewarmQuitLoad(void) {   // at SpringBoard start: the set from last time, its file written -- the block is on (the quit must stick)
    gPrewarmQuitSet = [NSMutableArray array];
    CFPreferencesAppSynchronize(MSB_PREWARM_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(MSB_PREWARM_SETKEY, MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFArrayGetTypeID()) for (id b in (__bridge NSArray *)v) if ([b isKindOfClass:[NSString class]] && [b length]) [gPrewarmQuitSet addObject:b]; CFRelease(v); }
    DMPrewarmQuitWriteFile();
    notify_post(MSB_PREWARM_CHANGED);
    DMLog([NSString stringWithFormat:@"[prewarm] quit set loaded: %lu app(s)%@", (unsigned long)gPrewarmQuitSet.count, gPrewarmAppsOn ? @"" : @"; Prewarm Apps is off: no app is prewarmed"]);
}
// Prewarm Apps switched (DMLoadPrefs, from Settings' change notification): the file says it at once and dasd is told, so the next prewarm follows
// it -- no respring. Before the set is loaded at the start (DMLoadPrefs runs first there) only the value is taken: DMPrewarmQuitLoad writes the file.
static void DMPrewarmAppsSet(BOOL on) {
    if (on == gPrewarmAppsOn) return;
    gPrewarmAppsOn = on;
    if (!gPrewarmQuitSet) return;
    DMPrewarmQuitWriteFile();
    notify_post(MSB_PREWARM_CHANGED);
    DMLog(on ? @"[prewarm] Prewarm Apps on: iPadOS prewarms apps again (not the quit set's)" : @"[prewarm] Prewarm Apps off: dasd refuses every prewarm from now on");
}
// "Use Stock Status Bar", or Mac Status Bar switched off with its old on/off entry (tweakEnabled): the parts that keep the quit set (the kill and
// open hooks, the set itself) do not run there, so the block is off: the file goes (dasd then refuses nothing) and a stored set goes, or dasd would
// go on refusing apps the user opens meanwhile (logic test W1, 25 Oct). (Since the file is the switch, 1.7.1, the old switch's way needs it too:
// without it the file of the last start stayed, and dasd refused that set from then on, reboots included -- external review, 30 Oct.)
static void DMPrewarmBlockOff(NSString *why) {
    CFPreferencesAppSynchronize(MSB_PREWARM_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(MSB_PREWARM_SETKEY, MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL had = v != NULL;
    if (v) CFRelease(v);
    if (had) {
        CFPreferencesSetValue(MSB_PREWARM_SETKEY, NULL, MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    if (unlink(kMSBDPrewarmQuitSetFile) == 0) had = YES;   // (dasd's file goes with it)
    if (had) notify_post(MSB_PREWARM_CHANGED);
    DMLog([NSString stringWithFormat:@"[prewarm] %@: the prewarm block is off%@", why, had ? @", the quit set cleared" : @""]);
}
static void DMQuitOpenedAgain(NSString *bundleID);   // (below, with DMForceQuitBundle: an app opened again ends its quit)
static void DMPrewarmQuitAdd(NSString *bundleID) {   // the user quit this app
    if (!bundleID.length || !gPrewarmQuitSet) return;
    if ([bundleID isEqualToString:@"com.apple.springboard"]) return;
    if ([gPrewarmQuitSet containsObject:bundleID]) { [gPrewarmQuitSet removeObject:bundleID]; [gPrewarmQuitSet addObject:bundleID]; return; }   // (already there: no need to republish)
    [gPrewarmQuitSet addObject:bundleID];
    while (gPrewarmQuitSet.count > MSB_PREWARM_CAP) [gPrewarmQuitSet removeObjectAtIndex:0];
    DMLog([NSString stringWithFormat:@"[prewarm] %@ added to the quit set (not prewarmed until the user opens it)", bundleID]);
    DMPrewarmQuitPublish();
}
static void DMPrewarmQuitClear(NSString *bundleID) {   // the user opened this app again
    DMQuitOpenedAgain(bundleID);
    if (!bundleID.length || !gPrewarmQuitSet || ![gPrewarmQuitSet containsObject:bundleID]) return;
    [gPrewarmQuitSet removeObject:bundleID];
    DMLog([NSString stringWithFormat:@"[prewarm] %@ opened by the user: off the quit set", bundleID]);
    DMPrewarmQuitPublish();
}

// When each app was last quit by us (the red light, Force Quit, Activity Monitor's Quit: DMForceQuitBundle), for DMNativeTick: the app that comes to
// the front because the one in front was quit came there by itself. (SpringBoard's exit callback, DMAppJustExited, comes only after that change.)
static NSMutableDictionary<NSString *, NSNumber *> *gAppQuitAt;
static BOOL DMAppQuitRecently(NSString *b) { NSNumber *t = b.length ? gAppQuitAt[b] : nil; return t && CACurrentMediaTime() - t.doubleValue < 3.0; }
static void DMWindowPinOnBundleClosed(NSString *bundle);
static void DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen);
static BOOL DMWindowPinHasVisibleStageOnEngine(void);
static void DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop);
static UIView *DMWindowPinActiveStage(UIView *top);
static NSString *DMPinStageKeyForBundle(NSString *bundle);
static BOOL DMPinKeepsAtHome(id win);
static void DMMinimizeAllForHome(void);
static void DMMinimizeNativeWindowsForHome(void);
static int DMQuitOrphanProcessesForBundle(NSString *bundleID);
static void DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide);
static void DMWindowPinTick(void);
#include "../common/QuitPurge.h"
#include "SMWindowKey.h"   // (DMSMKeyBundle: a Stage Manager window's key names its app, just below)
static BOOL DMQuitPurgeSwitcherItems(id sw, NSString *bundleID);
static BOOL DMQuitPurgePrepare(NSString *bundleID, BOOL windowed, void (^afterHome)(void));
static int DMAppPid(NSString *bundleID);   // (below, with DMAppForBundle)
// A quit by us (DMForceQuitBundle) stays "open" for its app until the app is opened again: what it does to the app -- the kill, the switcher
// removals that run later, the purge at a transition's end -- is for the instance that was quit and never for a later one (QuitPurge.h
// MSBDQuitActsOnApp). app -> the process the quit ends (DMAppPid: 0 none, -1 starting); no entry: not quit by us since it was last opened.
static NSMutableDictionary<NSString *, NSNumber *> *gQuitInstancePid;
static void DMQuitOpenedAgain(NSString *bundleID) {   // the app is being opened, or is in front again (the user, Relaunch): is its quit over?
    NSNumber *quitPid = bundleID.length ? gQuitInstancePid[bundleID] : nil;
    if (!quitPid) return;
    // (not while the instance that was quit still runs -- its kill comes a moment after its window's close: the quit goes on, as it always did)
    if (!MSBDQuitEndsAtOpen(quitPid.intValue, DMAppPid(bundleID))) return;
    [gQuitInstancePid removeObjectForKey:bundleID];
    DMLog([NSString stringWithFormat:@"[action] %@ opened again after its quit: the quit is over for it", bundleID]);
}
static void DMQuitNoteInstance(NSString *bundleID) {   // a quit by us begins: the instance it ends, until the app is opened again (DMQuitOpenedAgain)
    if (!bundleID.length) return;
    if (!gQuitInstancePid) gQuitInstancePid = [NSMutableDictionary dictionary];
    gQuitInstancePid[bundleID] = @(DMAppPid(bundleID));
}
static BOOL DMQuitActsOn(NSString *bundleID) {   // may this quit still act on the app -- its kill, its switcher removals?
    NSNumber *quitPid = bundleID.length ? gQuitInstancePid[bundleID] : nil;
    return MSBDQuitActsOnApp(quitPid != nil, quitPid.intValue, DMAppPid(bundleID));
}
static void DMForceQuitBundle(NSString *bundleID) {
    // (a force quit ends an app, every window of it: handed a Stage Manager window's key, "<bundle>|<scene>", it is that window's app. The key
    //  itself named no app -- the terminate request and the switcher's clean-up found none, the app ran on -- and the quit records went under it:
    //  audit M8 of 1.8.7.2, Swipe Up to Quit. A bundle identifier has no "|": every other caller's comes as it was)
    bundleID = DMSMKeyBundle(bundleID);
    if (!bundleID.length) return;
    if (DMGARefuses([@"force quit " stringByAppendingString:bundleID])) return;   // (the app Guided Access keeps the iPad in, or any other)
    if (DMWaitForContextMenu([@"force quit " stringByAppendingString:bundleID], ^{ DMForceQuitBundle(bundleID); })) return;
    // (Stage Manager as the engine: a strip a swipe brought out goes first, and the force quit runs once Stage Manager no longer presents it. Its
    //  windows leave their stages, hidden ones too (DMSMTakeOutOfHiddenStages: the very stages the strip shows as cards), and the app's stage is
    //  deleted: review 1.8.4.4 L2. A key's Force Quit (Spotlight's row, Return) has no touch that put the strip away)
    if (DMSMStripHoldsBack([@"force quit " stringByAppendingString:bundleID], ^{ DMForceQuitBundle(bundleID); })) return;
    DMWindowPinOnBundleClosed(bundleID);
    DMQuitNoteInstance(bundleID);   // (the instance this quit ends: the kill and the removals below are never for a later one)
    if (!gAppQuitAt) gAppQuitAt = [NSMutableDictionary dictionary];
    gAppQuitAt[bundleID] = @(CACurrentMediaTime());
    MSBDCrashReporterRecordUserQuit(bundleID, 0);
    DMPrewarmQuitAdd(bundleID);   // (our red light / Force Quit, going ahead now -- not one Guided Access refused, logic test W3: not prewarmed again
                                  //  until the user opens it)
    DMMSWForgetApp(bundleID);   // (quit on purpose: its window does not come back on its desktop, as one iPadOS closed would)
    BOOL windowed = DMStageForBundle(bundleID) != nil || (DMActiveEngine() == DMEngineMilkyWay && DMMSWBundleAway(bundleID));   // (MilkyWay4: also on another desktop, below)
    // Zetsu parity: without this, a Zetsu-windowed app's process would be killed with nothing telling Zetsu's own window to go away first --
    // its window (which has no idea its app just died) would be left orphaned on screen. Only the window is closed here, not the app (matching
    // the MilkyWay/Aerial branches below, which are also "close/hide the window" calls, not kills -- the actual kill happens once for
    // everyone a few lines down): -CloseAppWindow: is a real, existing ZetsuAppController method (confirmed via methsearch on a live
    // instance), called on the controller Zetsu itself already created, not something invented here.
    UIWindow *zetsuWindow = nil;
    for (UIWindow *w in DMZetsuAllWindows()) if ([DMZetsuWindowBundle(w) isEqualToString:bundleID]) zetsuWindow = w;   // minimized (hidden) ones too
    if (zetsuWindow) {
        windowed = YES;
        DMLog([NSString stringWithFormat:@"[action] force quit %@: closing its Zetsu window first", bundleID]);
        DMZetsuClose(zetsuWindow);
    }
    double closeAnim = 0;   // (Aerial 5.1+: its window's own close animation runs before the app is ended)
    BOOL sm = DMSMEngine();
    if (!sm) DMLog([NSString stringWithFormat:@"[action] force quit %@ (%@)", bundleID, windowed ? @"windowed" : @"full screen"]);   // (Stage Manager: below, once its windows are known)
    if (zetsuWindow) {   // already handled above
    } else if (DMActiveEngine() == DMEngineMilkyWay && (windowed || DMMSWBundleAway(bundleID))) {   // MilkyWay: its own close (the red button is redirected to this function, so this is the plain close)
        // (a window on another Mac Switcher desktop too -- found among every desktop's windows: MilkyWay4 keeps the window of a killed app, so the away
        //  window was left without its record, joined the desktop on screen and showed there empty, M1 7 Oct; Aerial and Zetsu take theirs away)
        UIView *w = nil;
        for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:bundleID]) { w = st; break; }
        windowed = w != nil;
        if ([w respondsToSelector:NSSelectorFromString(@"closeButtonAction:")]) [(AXWindowView *)w closeButtonAction:nil];
    } else if (windowed) closeAnim = DMAerialCloseForQuit(bundleID);
    // Stage Manager as the engine: the app's window closed with its own action first -- only that item leaves its stage (deleting the app's
    // layouts took every other window of the stage with it, logic test SM-4) -- and the switcher clean-up below leaves multi-window stages alone.
    double smWait = 0;   // (Stage Manager: the app's windows close one after the other -- the kill waits for the last)
    if (sm) {
        smWait = DMSMForceQuitWindows(bundleID, &windowed);   // (every window of the app, Stage Manager engine: below)
        DMLog([NSString stringWithFormat:@"[action] force quit %@ (%@)", bundleID, windowed ? @"windowed" : @"full screen"]);   // (logic test L-4: read after the windows closed)
    }
    void (^kill)(void) = ^{
    // (the kill is for the instance that was quit: an app that ended with its window's close and was opened again before this moment --
    //  Relaunch, the user's tap -- keeps its card and is not ended a second time, QuitPurge.h MSBDQuitActsOnApp)
    if (!DMQuitActsOn(bundleID)) { DMLog([NSString stringWithFormat:@"[action] force quit %@: it has ended and was opened again since, the new one is left alone", bundleID]); return; }
    // The app is ended exactly as the App Switcher's swipe-up ends it, so iOS takes it as quit by the user: SpringBoard's own deletion of its switcher
    // entry first (-_deleteAppLayoutsMatchingBundleIdentifier: -> SBWorkspaceTerminateApplication -> -[FBApplicationProcess killForReason:1 ...]
    // "killed from app switcher", a graceful "User Initiated Quit (0xDEADFA11)"), then the same request through BackBoardServices for an app with no
    // switcher entry (or a Stage Manager stage that keeps other windows). Our kill used reason 5 -- "Force Quit (0xFBFBFBFB)" -- which iOS does not
    // count as the user's quit, and arrived first: the app stayed eligible for background launches (Background App Refresh, pushes) and came back
    // in the background, alive for days out of the App Switcher (KT, M1; traced on the iPad 2, 16.7.7, 25 Oct 2026: the switcher's swipe-up and our
    // Stage Manager red already sent 0xDEADFA11, our Force Quit and the other engines' red light 0xFBFBFBFB).
    // (The card goes too -- deleted again 0.6 s later, to catch SpringBoard re-adding it.)
    void (^remove)(void) = ^{
        id sw = DMSwitcherController();
        if (DMQuitPurgeSwitcherItems(sw, bundleID)) return;
        // (fallback when -deleteAppLayoutForDisplayItem: is absent, e.g. stand-in test switchers: never delete a shared stage whole)
        for (id al in DMCall(DMCall(objc_getClass("SBMainSwitcherControllerCoordinator"), @"sharedInstance"), @"recentAppLayouts")) {
            id m = sm ? DMCall(al, @"itemsToLayoutAttributesMap") : DMCall(al, @"allItems");   // (the stage's windows: the map 16-18, the items 15-18)
            if (![m isKindOfClass:[NSDictionary class]] && ![m isKindOfClass:[NSArray class]]) continue;
            BOOL has = NO; for (id it in m) if ([DMCall(it, @"bundleIdentifier") isEqual:bundleID]) has = YES;
            if (has && [m count] > 1) { DMLog([NSString stringWithFormat:@"[action] force quit %@: its stage holds other windows -- left alone", bundleID]); return; }
        }
        if ([sw respondsToSelector:@selector(_deleteAppLayoutsMatchingBundleIdentifier:)])
            ((void (*)(id, SEL, id))objc_msgSend)(sw, @selector(_deleteAppLayoutsMatchingBundleIdentifier:), bundleID);
    };
    DM_FEATURE_MARK("force-quit-as-user-quit");
    // (the TV desktop's last window of the app: its stages leave the switcher once the TV's empty desktop came -- a stage taken out before that
    //  transition began made SpringBoard raise inside it and hold every later launch, 1.8.8.2 B86; SMAfterHome.h DMSMAfterTVEmptyHolds)
    // (a removal that runs later -- held for the TV's empty desktop, or the second one 0.6 s on -- is for the instance that was quit: the app
    //  opened again meanwhile -- the user's tap, Relaunch -- has a card and a scene of its own, and removing those ended it again, or took the
    //  scene from under its new window: QuitPurge.h MSBDQuitActsOnApp)
    void (^removeLate)(void) = ^{
        if (!DMQuitActsOn(bundleID)) { DMLog([NSString stringWithFormat:@"[action] force quit %@: opened again since, its late switcher removal is not run", bundleID]); return; }
        remove();
    };
    if (!DMSMAfterTVEmptyHolds(bundleID, removeLate)) remove();   // (SpringBoard's own swipe-up kill, where the app has a card of its own)
    BKSTerminateApplicationForReasonAndReportWithDescription(bundleID, 1, false, @"killed from app switcher");   // (the same request: 0xDEADFA11, graceful)
    if (DMAppPid(bundleID) <= 0) DMQuitOrphanProcessesForBundle(bundleID);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (!DMSMAfterTVEmptyHolds(bundleID, removeLate)) removeLate(); });
    };
    if (windowed) {
        (void)DMQuitPurgePrepare(bundleID, YES, nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((sm ? 0.45 + smWait : MAX(0.15, closeAnim)) * NSEC_PER_SEC)), dispatch_get_main_queue(), kill);
    } else if (!DMQuitPurgePrepare(bundleID, NO, kill)) {
        kill();
    }
}
static void DMForceQuit(SBApplication *app) { DMForceQuitBundle([app bundleIdentifier]); }

static SBApplication *DMAppForBundle(NSString *bundleID);
static NSString *DMQuitAppExecPath(SBApplication *app) {
    id info = app ? DMCall(app, @"info") : nil;
    NSURL *u = [DMCall(info, @"executableURL") isKindOfClass:[NSURL class]] ? DMCall(info, @"executableURL") : nil;
    return u.path.length ? u.path : nil;
}
static int DMQuitOrphanProcessesForBundle(NSString *bundleID) {
    if (!bundleID.length) return 0;
    SBApplication *app = DMAppForBundle(bundleID);
    NSString *appExec = DMQuitAppExecPath(app);
    if (!appExec.length) return 0;
    const char *want = appExec.UTF8String;
    if (!want || !want[0]) return 0;
    int mib[3] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || len < sizeof(struct kinfo_proc)) return 0;
    len += 8 * sizeof(struct kinfo_proc);
    struct kinfo_proc *procs = malloc(len);
    if (!procs) return 0;
    if (sysctl(mib, 3, procs, &len, NULL, 0) != 0) { free(procs); return 0; }
    uid_t me = getuid();
    pid_t selfPid = getpid();
    int ended = 0;
    size_t count = len / sizeof(struct kinfo_proc);
    for (size_t i = 0; i < count; i++) {
        int pid = procs[i].kp_proc.p_pid;
        uid_t uid = procs[i].kp_eproc.e_ucred.cr_uid;
        if (pid <= 1 || pid == (int)selfPid || uid != me || procs[i].kp_proc.p_stat == SZOMB) continue;
        char pbuf[4096];
        if (proc_pidpath(pid, pbuf, sizeof(pbuf)) <= 0) continue;
        if (!MSBDQuitOrphanExecMatches(pbuf, want)) continue;
        long sSec = (long)procs[i].kp_proc.p_starttime.tv_sec;
        long sUsec = (long)procs[i].kp_proc.p_starttime.tv_usec;
        MSBDCrashReporterRecordUserQuit(bundleID, pid);
        Class idCls = objc_getClass("RBSProcessIdentifier");
        Class predCls = objc_getClass("RBSProcessPredicate");
        Class ctxCls = objc_getClass("RBSTerminateContext");
        Class reqCls = objc_getClass("RBSTerminateRequest");
        SEL sId = NSSelectorFromString(@"identifierWithPid:");
        SEL sPred = NSSelectorFromString(@"predicateMatchingIdentifier:");
        SEL sInit = NSSelectorFromString(@"initWithExplanation:");
        SEL sRep = NSSelectorFromString(@"setReportType:");
        SEL sReq = NSSelectorFromString(@"initWithPredicate:context:");
        SEL sExec = NSSelectorFromString(@"execute:");
        if (idCls && predCls && ctxCls && reqCls && [idCls respondsToSelector:sId] && [predCls respondsToSelector:sPred] &&
            [ctxCls instancesRespondToSelector:sInit] && [reqCls instancesRespondToSelector:sReq] && [reqCls instancesRespondToSelector:sExec]) {
            @try {
                id rbsId = ((id (*)(id, SEL, int))objc_msgSend)(idCls, sId, pid);
                id pred = rbsId ? ((id (*)(id, SEL, id))objc_msgSend)(predCls, sPred, rbsId) : nil;
                id tctx = pred ? ((id (*)(id, SEL, id))objc_msgSend)([ctxCls alloc], sInit, @"killed from app switcher") : nil;
                if (tctx && [tctx respondsToSelector:sRep]) ((void (*)(id, SEL, unsigned long long))objc_msgSend)(tctx, sRep, 0ULL);
                id treq = (pred && tctx) ? ((id (*)(id, SEL, id, id))objc_msgSend)([reqCls alloc], sReq, pred, tctx) : nil;
                NSError *err = nil;
                if (treq) (void)((BOOL (*)(id, SEL, NSError **))objc_msgSend)(treq, sExec, &err);
            } @catch (id e) {}
        }
        kill(pid, SIGTERM);
        ended++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            struct kinfo_proc kp;
            size_t klen = sizeof(kp);
            int pmib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
            if (sysctl(pmib, 4, &kp, &klen, NULL, 0) == 0 && klen >= sizeof(kp) && kp.kp_proc.p_stat != SZOMB &&
                MSBDQuitSameProcessInstance(kp.kp_proc.p_pid, (int)selfPid, (unsigned)kp.kp_eproc.e_ucred.cr_uid, (unsigned)me,
                                            (long)kp.kp_proc.p_starttime.tv_sec, (long)kp.kp_proc.p_starttime.tv_usec, sSec, sUsec)) {
                kill(pid, SIGKILL);
            }
        });
        DMLog([NSString stringWithFormat:@"[action] force quit %@: ended background process pid %d without FrontBoard record", bundleID, pid]);
    }
    free(procs);
    if (ended > 0) DM_FEATURE_MARK("force-quit-orphan-process");
    return ended;
}


static SBApplication *DMFrontApp(void) {
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    return [sb respondsToSelector:@selector(_accessibilityFrontMostApplication)]
               ? [sb _accessibilityFrontMostApplication] : nil;
}
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return DMFrontApp(); }

// Settings > Windows & Multitasking > Home Minimizes Windows (homeMinimizesWindows, on unless switched off, for every user, updaters too: KT,
// 1.7.9): going Home -- a swipe up from the bottom, four fingers or the trackpad, the Home button -- minimizes every window of the desktop, so the
// Home Screen shows, as Stage Manager and an iPad without windows do; opening an app brings its window back. Off, the windows stay over the Home
// Screen at Home (the desktop, as with Aerial). Stage Manager engine: its Home rule (SMHomeRule.h DMSMHomeHide); the other engines and our own
// windows: HomeAway.h. Our own simulated Home press (DMMinimize: a full-screen app minimized, sent away by the Mac Switcher, ...) is never the
// user's Home: it minimizes nothing else. Nor is a Home from the keyboard (DMHomeFromKeys below): the switch is not about the keyboard (KT).
static BOOL gHomeMinimizes = NO;   // (DMLoadPrefs: on unless switched off)
static CFTimeInterval gDMOwnHomeAt = -100;   // (DMMinimize's last press, and while it runs: SpringBoard handles it inside, or right after)
static int gDMOwnHomeDepth = 0;
static BOOL DMHomeIsOurs(void) { return gDMOwnHomeDepth > 0 || CACurrentMediaTime() - gDMOwnHomeAt < 1.0; }
// A Home from the keyboard: Cmd-H is SpringBoard's Home shortcut, -[SpringBoard _handleGotoHomeScreenShortcut:], which runs the Home button's
// single press inside ([[SBUIController buttonActions] performSinglePressUpActions], 16.7.7; there on 15-18) -- so the press alone cannot tell it
// from the button. It keeps its Home as before Home Minimizes Windows (KT 2 Nov: "it doesn't actually affect the keyboard use"): marked as our own
// press is, while the shortcut runs and for a second after (the Stage Manager engine's Home transition is finalized after it: SMHome.h).
static CFTimeInterval gDMKeysHomeAt = -100;
static int gDMKeysHomeDepth = 0;
static BOOL DMHomeFromKeys(void) { return gDMKeysHomeDepth > 0 || CACurrentMediaTime() - gDMKeysHomeAt < 1.0; }
// Our own Home -- Minimize below, a full-screen app sent home on its way into an Aerial window (the Window menu's layouts, the green light, the window
// keys' arrangements; a cold start that goes full screen first) -- is never the user's: Home Minimizes Windows leaves the other windows alone. Marked
// while it runs, and for a second from its start (SpringBoard handles the press inside, or right after; a user's Home a second after ours is the
// user's again); the mark ends whatever happens in it. Aerial's way into a window went home unmarked, and the window keys' arrangement from a
// full-screen app minimized the window it had just put beside it (regression 1.8.4 F3, A12Z: Zetsu and MilkyWay4 go through Minimize; the review of
// the fixes, L1).
static void DMOwnHome(void (^home)(void)) {
    gDMOwnHomeAt = CACurrentMediaTime();
    gDMOwnHomeDepth++;
    @try { home(); }
    @finally { gDMOwnHomeDepth--; }
}
// "Minimize": send the app to the background (the same as pressing Home) without killing it.
static void DMMinimizeBody(void);
static void DMMinimize(void) { DMOwnHome(^{ DMMinimizeBody(); }); }
static void DMMinimizeBody(void) {
    if (DMGARefuses(@"minimize")) return;   // (Home is Guided Access's to refuse; SBUIController's own handler below would not ask it)
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    SEL home = NSSelectorFromString(@"_simulateHomeButtonPress");
    if ([sb respondsToSelector:home]) {
        DMLog(@"[action] minimize via -[SpringBoard _simulateHomeButtonPress]");
        ((void (*)(id, SEL))objc_msgSend)(sb, home);
        return;
    }
    // This build's SpringBoard renamed it to take a completion block (confirmed live via methsearch_SpringBoard on this iPad: the plain
    // -_simulateHomeButtonPress is gone, only -_simulateHomeButtonPressWithCompletion: is registered now) -- unrelated to Zetsu/Aerial, just this
    // OS build's API, so the old selector above silently found nothing and fell all the way through. A nil completion is the normal, safe way
    // to call an Apple completion-block API when the result is not needed (every such API checks the block before calling it).
    SEL homeC = NSSelectorFromString(@"_simulateHomeButtonPressWithCompletion:");
    if ([sb respondsToSelector:homeC]) {
        DMLog(@"[action] minimize via -[SpringBoard _simulateHomeButtonPressWithCompletion:]");
        ((void (*)(id, SEL, id))objc_msgSend)(sb, homeC, nil);
        return;
    }
    id ui = nil;
    Class uiClass = objc_getClass("SBUIController");
    SEL shared = NSSelectorFromString(@"sharedInstance");
    if ([uiClass respondsToSelector:shared]) ui = ((id (*)(id, SEL))objc_msgSend)(uiClass, shared);
    for (NSString *name in @[@"clickedMenuButton", @"handleHomeButtonSinglePressUp"]) {
        SEL sel = NSSelectorFromString(name);
        if ([ui respondsToSelector:sel]) {
            DMLog([NSString stringWithFormat:@"[action] minimize via -[SBUIController %@]", name]);
            ((void (*)(id, SEL))objc_msgSend)(ui, sel);
            return;
        }
    }
    // Same rename pattern, this build's SBUIController also wants the front window scene (confirmed via methsearch_SBUIController: only
    // -handleHomeButtonSinglePressUpForWindowScene: and the ...ForWindowScene:withSourceType: variant exist now, not the plain one above).
    SEL sceneSel = NSSelectorFromString(@"handleHomeButtonSinglePressUpForWindowScene:");
    if (ui && [ui respondsToSelector:sceneSel]) {
        id scene = MSBDMainWindowScene();   // (the iPad's scene: with an external display the first scene could be the TV's)
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            DMLog(@"[action] minimize via -[SBUIController handleHomeButtonSinglePressUpForWindowScene:]");
            ((void (*)(id, SEL, id))objc_msgSend)(ui, sceneSel, scene);
            return;
        }
    }
    DMLog(@"[action] minimize: no known selector available");
}

// ---- traffic lights: the actions ------------------------------------------------------------------------------
// Only engine builds we have tested get any integration (2026-09-24; same idea as DMAerialBuildTested): the engine's library FILE is identified by
// the Mach-O UUIDs of its slices (fat or thin), read straight from /var/jb/usr/lib/TweakInject, so it can also be checked in %ctor, before the engine has
// loaded. Any other build (an update we have not tried) runs plain, with none of our window features. To support a new build: test it, then add the UUIDs
// (`dwarfdump --uuid` on the dylib from its deb).
//   Zetsu 1.6.2 and 1.6.6 (Chariz; 1.6.4 rewrote its internals and added "Stage"), MilkyWay4 0.1.1 (akusio; 0.1.0 is older and untested).
static NSSet<NSString *> *DMDylibFileUUIDs(NSString *path) { return MSBDDylibUUIDs(path); }   // (EngineBuilds.h)
static BOOL DMEngineBuildTested(NSString *lib) {
    static NSMutableDictionary<NSString *, NSNumber *> *cache = nil;
    if (!cache) cache = [NSMutableDictionary dictionary];
    if (cache[lib]) return cache[lib].boolValue;
    NSSet *uuids = DMDylibFileUUIDs([NSString stringWithFormat:@"/var/jb/usr/lib/TweakInject/%@.dylib", lib]);
    BOOL ok = uuids.count > 0;
    NSMutableArray *which = [NSMutableArray array];
    for (NSString *u in uuids) { NSString *w = MSBDEngineBuildLabel(lib, u); if (w) [which addObject:w]; else ok = NO; }
    cache[lib] = @(ok);
    DMLog([NSString stringWithFormat:@"[engine] %@ build %@: %@", lib, [[uuids allObjects] componentsJoinedByString:@"/"] ?: @"(no file)", ok ? [NSString stringWithFormat:@"tested (%@), integration allowed", [which componentsJoinedByString:@", "]] : @"NOT a tested build -- it runs on its own, with none of our window features"]);
    return ok;
}
static BOOL DMMilkyWayInstalled(void) { return objc_getClass("AXWindowView") != Nil && DMEngineBuildTested(@"MilkyWay4"); }

// ---- which window engine: MilkyWay or Aerial (never both) ----
// Settings > Mac Status Bar > Window Engine. Both tweaks can be present, but only the chosen one is used; the choice falls back to the other
// one when the chosen tweak is not installed. Automatic (nothing chosen yet) prefers Aerial.
static UIColor *gStatusTextColor = nil;   // the colour the status bar draws its text in (for the keyboard pill)
static CGFloat gCCScale = 0.82;   // Settings > Control Center Size: BigSurCenter's drop-down panel is scaled to this (1 = as it is)
static BOOL gSSHActive = NO;   // the SSH icon is shown in the status bar
static const void *kSSHIconKey = &kSSHIconKey, *kSSHButtonKey = &kSSHButtonKey;
static BOOL gVPNActive = NO;   // the VPN icon is shown in the status bar (bundled with Control Center otherwise, like the WiFi icon)
static NSString *gVPNAppBundleID = nil, *gVPNAppName = nil;   // the app whose tunnel is connected, if it says so (nil: open Settings > VPN instead)
static NSString *gVPNConfigName = nil;   // the connected VPN's own name, as Settings > VPN lists it (the menu's second line)
static NEVPNManager *gVPNManager = nil;   // its configuration (the menu's Disconnect: on demand off, then the connection stopped)
static const void *kVPNIconKey = &kVPNIconKey, *kVPNButtonKey = &kVPNButtonKey;
#if DEBUG
static NSString *gVPNFakeProvider = nil;   // (tests: vpnfake_<provider id> -- a VPN counts as connected through that provider; vpnfake_off ends it)
#endif
static BOOL gWiFiMenuOn = NO;   // Settings > Status Bar > Wi-Fi Menu (pref wifiMenu; on unless switched off where supported, iPadOS 15-17): our own Wi-Fi icon and its menu (WiFiMenu.h)
static const void *kWiFiIconKey = &kWiFiIconKey, *kWiFiButtonKey = &kWiFiButtonKey;
static BOOL gBattMenuOn = NO;   // Settings > Status Bar > Battery Menu (pref batteryMenu, on unless switched off): the battery opens our battery menu, and a Control Center icon is left of the clock (BatteryMenu.h)
static const void *kBattButtonKey = &kBattButtonKey, *kCCIconKey = &kCCIconKey, *kCCButtonKey = &kCCButtonKey;
static const void *kCCPillKey = &kCCPillKey;         // (the Control Center icon's highlight while Control Center is open: BatteryMenu.h DMBattCCLight)
static BOOL gAirPodsMenuOn = NO;   // Settings > Status Bar > AirPods Menu (pref airpodsMenu, on unless switched off, 1.8.8.1): iPadOS's AirPods item opens our AirPods menu (AirPodsMenu.h)
static const void *kAirPodsButtonKey = &kAirPodsButtonKey;
static const void *kAirPodsIconKey = &kAirPodsIconKey;   // (our own headphones icon where iPadOS shows no item for them, 1.8.8.2: AirPodsMenu.h DMAirPodsLayoutOwnIcon)
#if DEBUG
static unsigned gDMIconsUpdatedCalls = 0, gDMIconsUpdatedLayouts = 0;   // (AirPodsMenu.h podmenu_probe: iPadOS's data updates of our bars, and the layouts they asked)
#endif
// Our own Control Center (CCPanel.h, 1.8.0) for the parts of SpringBoard that work with Control Center's views:
// (MacSwitcherSM.h: Mac Switcher desktops with the Stage Manager engine -- a desktop is a stage; included after the engine's code)
      // (the fingers take its running slide)
#if DEBUG
#endif
static BOOL gShowMuteIcon = YES;   // Settings > Status Bar > Audio > Show Mute Icon (on by default)
static BOOL gRingerMuted = NO;     // the ringer is muted (Silent Mode): the mute icon shows (see DMMuteIconWanted)
static BOOL gMuteIconShown = NO;   // the visible status bar shows it (the keyboard pill then sits left of it, as of the SSH icon)
static const void *kMuteIconKey = &kMuteIconKey;
static const void *kIconsStartKey = &kIconsStartKey, *kIconsRecheckKey = &kIconsRecheckKey;   // (a status bar copy's last status icon start, follow-ups in a row)
static const void *kIconsBornKey = &kIconsBornKey, *kIconsSlowLookKey = &kIconsSlowLookKey;    // (when the copy was first laid out; a slow look is pending)
static CGFloat gStatusIconsLeft = 0.0;   // screen x where the Control Center icons start (0 = not known yet)
static BOOL gTidyKeyboardPill = NO;    // Settings > Keyboard: the keyboard / microphone pill moves to the status bar (experimental: off for new installs)
static NSString *gEnginePref = nil;   // "aerial", "milkyway", "zetsu", "off" (no windows at all) or nil
// Aerial 5.0 (and, per static analysis of its actual binary, likely every build after the 3.0 this integration was built against) renames
// almost its entire custom method surface to a randomized string on every build -- confirmed directly: only the class names themselves and
// two selectors WE CALL (never hook) survive unobfuscated (triggerAerialForBundle:withFrame:, closeAerialForBundle:); everything we HOOK
// (initWithBundleID: -- where our own window-attach setup runs -- minimizeStage, handleResizeBR:, handlePan:, _adjustStageToFitScreenIfNeeded,
// and others) is gone under that name. Our %hook blocks would then install onto the CLASS successfully (Logos only needs objc_getClass to
// find something) but intercept nothing beyond a few standard inherited UIKit selectors (setFrame:, layoutSubviews, ...) that happen to keep
// their real names because overriding them at all requires matching Apple's own spelling -- so Aerial would go on creating windows with
// none of our setup ever running, and something downstream that assumes it did is the likely cause of the Safe Mode crash the owner reported
// picking Aerial with a newer public build installed. This checks a small set of the known-3.0-only selectors (chosen because our own
// %hook/NSSelectorFromString call sites already depend on these exact names, so this is the same lookup they would do, not a new guess)
// and treats Aerial as unusable at all -- not "installed" -- unless every one of them is still there under its real name. Purely read-only:
// respondsToSelector checks, no alloc/init, no calls into anything. DMActiveEngine() (and everything that branches on it, which is every
// Aerial-specific call site in this file) falls back to MilkyWay/None automatically once this returns NO, the same as if Aerial were not
// installed at all -- the owner's own "aerial" preference choice is left exactly as he set it, just not acted on while it would be unsafe to.
// Aerial 5.0 support. Its build obfuscates most custom selectors to random names that change with every build (e.g. minimizeStage got a random
// "Aerial_..." name and a CGAffineTransform argument), but three things survive and are used here to find each method again:
// the ivar names (unchanged, so KVC on _bundleID / _isMinimized keeps working), the type encodings, and the source order of the methods,
// which the compiler preserves as the order of their code in the binary (so sorting the methods by IMP address recovers it). The few methods
// that keep their real names (touchesBegan:withEvent:, initWithFrame:, layoutSubviews, traitCollectionDidChange:, removeFromSuperview, the
// ...:adjustLeft:adjustRight:adjustTop:adjustBottom: tail, ...) are the anchors. Every rule below was checked against both 3.0 (real names)
// and 5.0 (by the ivars and selectors each method's code references, see the report), and the resolver demands that every role is found
// with the exact expected shape; one miss and Aerial stays switched off, exactly as before -- nothing is ever hooked or called on a guess.
// Purely read-only (method lists, encodings, IMP addresses): no alloc/init, nothing is called.
static int gAerialFlavor = -1;   // -1 not checked yet, 0 unusable, 3 = real (3.0) names, 5 = resolved obfuscated names
static int gA5PrefsState = 0;   // 0 not decided yet, 1 held (Aerial 5.0 is our engine), 2 given back
@interface DMBlockLink : NSObject   // a CADisplayLink that calls a block on every display frame until it returns NO (debug triggers)
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
@implementation DMBlockLink
- (void)start { self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)]; [self.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes]; }
- (void)tick:(CADisplayLink *)l { if (!self.block || !self.block()) { [l invalidate]; self.link = nil; self.block = nil; } }
@end
static NSMutableDictionary<NSString *, NSString *> *gAerialSelMap;   // 3.0 name -> this build's name
static BOOL gAerialMinimizeTakesTransform = NO;   // 5.0: the minimize method is -(void)x:(CGAffineTransform)t
typedef struct { NSString *name; NSString *types; uintptr_t imp; } DMAerialMeth;
#include "AerialResolve.h"   // (the role rules themselves -- plain Foundation, run by the Mac test tools/test-a5resolve.sh on 5.0's and 5.1's method lists)
static NSArray<NSArray *> *DMAerialSortedMethods(Class cls, const char *imagePath) {
    unsigned n = 0; Method *ms = class_copyMethodList(cls, &n);
    NSMutableArray *out = [NSMutableArray array];
    for (unsigned i = 0; i < n; i++) {
        // arm64e (the M1): IMPs come back PAC-signed, so their raw values carry a signature in the high bits and do not sort by address.
        // Stripping the signature gives the plain code address (a no-op on arm64) -- the source order the resolver relies on.
        IMP imp = (IMP)ptrauth_strip((void *)method_getImplementation(ms[i]), ptrauth_key_function_pointer);
        Dl_info info; if (!dladdr((const void *)imp, &info) || !info.dli_fname || strcmp(info.dli_fname, imagePath) != 0) continue;   // only Aerial's own code
        [out addObject:@[NSStringFromSelector(method_getName(ms[i])), DMA5Types(method_getTypeEncoding(ms[i])), @((uintptr_t)imp)]];
    }
    free(ms);
    [out sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [a[2] compare:b[2]]; }];
    return out;
}
static BOOL DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing) {
    Class stage = objc_getClass("AerialStage"), core = objc_getClass("AerialCore");
    Method anchor = stage ? class_getInstanceMethod(stage, @selector(initWithFrame:)) : NULL;
    Dl_info info;
    if (!core || !anchor || !dladdr(ptrauth_strip((const void *)method_getImplementation(anchor), ptrauth_key_function_pointer), &info) || !info.dli_fname || !strstr(info.dli_fname, "Aerial")) { [missing addObject:@"Aerial's image"]; return NO; }
    const char *image = info.dli_fname;
    for (NSString *iv in @[@"_bundleID", @"_isMinimized", @"_hostView", @"_contentView", @"_preMinimizeFrame"]) if (!class_getInstanceVariable(stage, iv.UTF8String)) [missing addObject:iv];
    BOOL takesTransform = NO;
    NSDictionary *m = DMA5ResolveRoles(DMAerialSortedMethods(stage, image), DMAerialSortedMethods(object_getClass(core), image), missing, &takesTransform);
    if (!m || missing.count) return NO;
    gAerialMinimizeTakesTransform = takesTransform;
    gAerialSelMap = [m mutableCopy];
    return YES;
}
// The selector this Aerial build uses for what 3.0 called `name` (the name itself on 3.0, or anything not in the map).
static SEL DMAerialSel(NSString *name) {
    NSString *mapped = gAerialSelMap[name];
    return NSSelectorFromString(mapped ?: name);
}
// Debug-only (needs /tmp/macstatusbar-debug): how SpringBoard ends, written straight into our log, since a quiet exit() leaves no crash report.
#include <execinfo.h>
static void DMDeathWrite(const char *what) {
    int fd = open("/tmp/macstatusbar.log", O_WRONLY | O_APPEND | O_CREAT, 0644);
    if (fd < 0) return;
    write(fd, what, strlen(what));
    void *frames[48]; int n = backtrace(frames, 48);
    backtrace_symbols_fd(frames, n, fd);
    close(fd);
}
static void DMDeathSignal(int sig) {
    char msg[96]; snprintf(msg, sizeof msg, "--:--:--.--- [death] SpringBoard got fatal signal %d, backtrace:\n", sig);
    DMDeathWrite(msg);
    signal(sig, SIG_DFL); raise(sig);
}
static void DMDeathExit(void) { DMDeathWrite("--:--:--.--- [death] SpringBoard is calling exit(), backtrace:\n"); }
static void DMInstallDeathLog(void) {
    static BOOL done = NO; if (done || !DMTestFlag("/tmp/macstatusbar-debug")) return; done = YES;
    atexit(DMDeathExit);
    int sigs[] = {SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGTRAP, SIGFPE, SIGTERM};
    for (unsigned i = 0; i < sizeof sigs / sizeof sigs[0]; i++) signal(sigs[i], DMDeathSignal);
    DMLog(@"[death] exit/signal logging on (debug)");
}
// Only Aerial builds we have actually tested get any integration (2026-09-23): 3.0 (real method names, hooked) and 5.0 (scrambled names,
// driven hook-free). Every 4.x build scrambles its names like 5.0, and 5.0 kills SpringBoard when anything hooks it; our 5.0 path never hooks, but it
// identifies Aerial's scrambled methods by their shape, and on an untested build that could pick a wrong method to call -- on Dopamine a single
// SpringBoard crash already means Safe Mode. So the loaded Aerial.dylib is identified by its Mach-O UUID (both slices of each tested build), and any
// other build, including future ones, runs as plain Aerial with none of our window features until it has been tested and added here.
static NSString *DMAerialImageUUID(void) {
    Dl_info info;
    if (!dladdr((__bridge const void *)objc_getClass("AerialCore"), &info) || !info.dli_fbase) return nil;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)info.dli_fbase;
    if (mh->magic != MH_MAGIC_64) return nil;
    const uint8_t *p = (const uint8_t *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmd == LC_UUID) return [[[NSUUID alloc] initWithUUIDBytes:((const struct uuid_command *)lc)->uuid] UUIDString];
        p += lc->cmdsize;
    }
    return nil;
}
static BOOL DMAerialBuildTested(void) {
    NSString *uuid = DMAerialImageUUID();
    NSString *which = uuid ? MSBDEngineBuildLabel(@"Aerial", uuid) : nil;
#if DEBUG
    // (debug twin only: /tmp/msb-aerial-trybuild names Aerial builds under test, one UUID per line, so the integration can be tested on a new build
    //  before its UUIDs go into EngineBuilds.h -- the last step, once every iPadOS version has passed. Release builds never read it.)
    if (!which && uuid) {
        NSString *list = [NSString stringWithContentsOfFile:@"/tmp/msb-aerial-trybuild" encoding:NSUTF8StringEncoding error:nil];
        if (list && [list rangeOfString:uuid options:NSCaseInsensitiveSearch].location != NSNotFound) which = @"under test (debug, /tmp/msb-aerial-trybuild)";
    }
#endif
    DMLog([NSString stringWithFormat:@"[aerial] loaded Aerial build %@: %@", uuid ?: @"(unknown)", which ? [NSString stringWithFormat:@"tested (%@), integration allowed", which] : @"NOT a tested build -- Aerial runs on its own, with none of our window features"]);
    return which != nil;
}
// Aerial 5.0 crash-loop guard helpers (see DMAerialCompatible). A SpringBoard crash leaves a SpringBoard-*.ips report in CrashReporter (the folder
// belongs to mobile, so SpringBoard can list it) and our Safe Mode tweak's /var/mobile/.eksafemode after a crash.
static BOOL gAerialGuardWaiting = NO;   // the crash-loop guard is still waiting for a possible crash report (first 6 s): no engine acts yet
static BOOL DMSpringBoardCrashedSince(time_t since) {   // (only real crash reports, SpringBoard-<date>.ips, never cpu_resource/wakeups: CrashGuard.h)
    if (access("/var/mobile/.eksafemode", F_OK) == 0) return YES;
    if (MSBDGuardFakeReport() > 0) return YES;   // (test builds: /tmp/msb-fakecrash-report, when it points at us)
    return MSBDGuardCrashes((long)since) > 0;   // (only crashes that point at us, or cannot be judged: another tweak's crash is not counted)
}
static double DMProcessAge(void) {   // seconds since this SpringBoard process started
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()};
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0) return 1e9;
    struct timeval now; gettimeofday(&now, NULL);
    return (now.tv_sec - kp.kp_proc.p_starttime.tv_sec) + (now.tv_usec - kp.kp_proc.p_starttime.tv_usec) / 1e6;
}
// iPadOS 17+ (untested versions) and "SpringBoard is still starting" (first 8 s), both asked on every scene update and layout there: cached -- the
// version never changes, and once the start is over it stays over (the age needs a sysctl each time).
static BOOL DMNewOS(void) { static int v = -1; if (v < 0) v = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17; return v; }
// (forward declarations StatusBar.x had for the code below)
static void DMSendWindowSize(NSString *bundleID, CGSize size);
static void DMOpenFullScreen(NSString *bundleID);
static NSArray<UIView *> *DMAerialStages(void);
static void DMInvalidateEngineCache(void);
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// Settings > Mac Status Bar > Enable Windowing (its own switch, above Window Engine, not one of that picker's choices any more): on by default. An
// existing install that had "Off" picked in the old Window Engine picker (before this switch existed) is honoured the same way, once, so nobody who
// had windowing off gets it back on for free.
// Cached like DMActiveEngine (kept a second, dropped on a preferences change): it read the preferences on every call, and the Stage Manager engine
// asks through DMSMEngine() on every touch event and every window card / grabber layout (logic test 29 Sep, P1).
static int gDMWindowingCache = -1;
static CFTimeInterval gDMWindowingCacheAt = 0;
static BOOL DMWindowingEnabled(void) {
    if (gStockBar) return NO;   // (stock status bar: the engine runs on its own)
    CFTimeInterval now = CACurrentMediaTime();
    if (gDMWindowingCache >= 0 && now - gDMWindowingCacheAt < 1.0) return gDMWindowingCache;
    BOOL on;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("windowingEnabled"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { on = CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : YES; CFRelease(v); }
    else on = ![gEnginePref isEqualToString:@"off"];   // no switch value yet: fall back to the old picker's "Off", if that is what was chosen before
    gDMWindowingCache = on; gDMWindowingCacheAt = now;
    return on;
}
static DMEngine DMActiveEngineUncached(void);
// Cached: it read the preferences on every one of its ~95 call sites (several per 0.2 s tick). The answer is kept for a second, dropped at once on
// a preferences change (DMPrefsChanged) and whenever one of the things it depends on changes (the crash-loop guard, Aerial's flavour, the engine pick).
static int gDMEngineCache = -1;
static CFTimeInterval gDMEngineCacheAt = 0;
static BOOL gDMEngineCacheGuard = NO; static int gDMEngineCacheFlavor = -1; static __unsafe_unretained NSString *gDMEngineCachePref = nil;
static void DMInvalidateEngineCache(void) { gDMEngineCache = -1; gDMWindowingCache = -1; }
static DMEngine DMActiveEngine(void) {
    CFTimeInterval now = CACurrentMediaTime();
    if (gDMEngineCache >= 0 && now - gDMEngineCacheAt < 1.0 && gDMEngineCacheGuard == gAerialGuardWaiting && gDMEngineCacheFlavor == gAerialFlavor && gDMEngineCachePref == gEnginePref)
        return (DMEngine)gDMEngineCache;
    DMEngine e = DMActiveEngineUncached();
    gDMEngineCache = (int)e; gDMEngineCacheAt = now; gDMEngineCacheGuard = gAerialGuardWaiting; gDMEngineCacheFlavor = gAerialFlavor; gDMEngineCachePref = gEnginePref;
    // The answer can change seconds after the bar's first layout (a quick respring: Aerial's crash-loop guard decides once SpringBoard is 6 s old;
    // or Aerial loads a little later). The bar's "Window" title depends on it, so lay the bars out again when it changes -- it was seen missing
    // for over a minute after a quick respring on the M1 (and the SSH icon sat on top of the airplane icon until the next layout).
    static int lastSeen = -1;
    if (lastSeen >= 0 && lastSeen != (int)e) {
        DMLog([NSString stringWithFormat:@"[engine] active engine changed %d -> %d: status bars laid out again", lastSeen, (int)e]);
        dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; DMDotsApply(); });   // (and the dots: DMDotsApply)
    }
    lastSeen = (int)e;
    return e;
}
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
#include "FitPlan.h"       // (where Fit to Window's windows go when its set changes, every engine: a window keeps its place -- 1.8.0; Mac test tools/test-fitorder.sh)
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
#include "../common/TapRule.h"   // (which finger touch brings a window forward: a tap, as with MacAppBridge's, never one on the menu bar; plain C, Mac test tools/test-taprule.sh)
// ---- Stage Manager as the engine (iPadOS 16+, 2026-09-28, branch stage-manager) ----
static DMEngine DMActiveEngineUncached(void) {
    if (!DMWindowingEnabled()) return DMEngineNone;   // windowing switched off (or the stock status bar): every app is full screen
    if (DMSMEngine()) return DMEngineNone;   // (Stage Manager is the engine: no third-party engine, see DMSMEngine)
    BOOL mw = DMMilkyWayInstalled(), ae = DMAerialInstalled();
    // Aerial is installed but this build is not one our integration supports (not on the tested list, or its methods could not be identified):
    // unless another engine was picked explicitly, nothing of ours takes part in windowing, so plain Aerial works exactly as if this tweak were
    // not installed. (Falling back to MilkyWay here sent every launch into a MilkyWay window that never appeared -- seen on the M1 with 5.0.)
    if (!ae && gAerialGuardWaiting) return DMEngineNone;   // Aerial 5.0 crash-loop guard still deciding (a few seconds after a quick respring)
    if (!ae && objc_getClass("AerialCore") && (gAerialFlavor == 0 || gAerialNotWorking) && ![gEnginePref isEqualToString:@"milkyway"] && ![gEnginePref isEqualToString:@"zetsu"]) return DMEngineNone;
    // Zetsu (third engine): used when it is the one picked, or as the very last fallback when neither of the other two is there -- so a
    // setup that picked Aerial or MilkyWay behaves exactly as before, whether Zetsu is installed or not.
    if ([gEnginePref isEqualToString:@"zetsu"]) return DMZetsuInstalled() ? DMEngineZetsu : (ae ? DMEngineAerial : (mw ? DMEngineMilkyWay : DMEngineNone));
    if ([gEnginePref isEqualToString:@"milkyway"]) return mw ? DMEngineMilkyWay : (ae ? DMEngineAerial : (DMZetsuInstalled() ? DMEngineZetsu : DMEngineNone));
    return ae ? DMEngineAerial : (mw ? DMEngineMilkyWay : (DMZetsuInstalled() ? DMEngineZetsu : DMEngineNone));
}
// "Fit to Window" (tile the open windows) is our own switch, for both engines. It is separate from Aerial's Control Center toggle, which only decides whether
// apps opened from the Home Screen / Dock / our menus open as windows at all. The first time it is read and nothing is stored yet, it starts out off
// (every existing setup already has it stored, so nothing changes there).
// Cached (watcher plan step 2): only our own code writes fitToWindow (the Window menu, and nothing in MacSettings or the prefs bundles -- checked);
// the cache is written through here, dropped on a preferences change (DMPrefsChanged), and re-read at least every 10 s as a safety net.
static int gFitCache = -1; static CFTimeInterval gFitCacheAt = 0;
static void DMInvalidateFitCache(void) { gFitCache = -1; }
static void DMSetFitEnabled(BOOL on) {
    gFitCache = on; gFitCacheAt = CACurrentMediaTime();
    CFPreferencesSetValue(CFSTR("fitToWindow"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static BOOL DMFitEnabled(void) {
    if (gFitCache >= 0 && CACurrentMediaTime() - gFitCacheAt < 10.0) return gFitCache == 1;
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("fitToWindow"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!v) {   // nothing stored yet: off (the decision for new users; the old seed from Aerial's toggle only served builds that were never public)
        DMSetFitEnabled(NO);
        return NO;
    }
    BOOL on = CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    CFRelease(v);
    gFitCache = on; gFitCacheAt = CACurrentMediaTime();
    return on;
}
// "Open Apps as Windows": every launch (Home Screen, Dock, App Library, Spotlight, links, notifications, our menus) opens the app as a window instead of
// full screen. With Aerial it is Aerial's own Control Center toggle (`AerialEnabled`, which by itself only covers taps on icons); MilkyWay has no such
// switch, so it is our own setting there (`openAsWindows`).
static BOOL DMWindowedLaunchOn(void) {
    if (DMSMEngine()) {   // (Stage Manager as the engine: our own switch, ON unless turned off -- Stage Manager opens apps as windows)
        CFPreferencesAppSynchronize(MSB_DOMAIN);
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("openAsWindowsStageManager"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL on = !v || CFGetTypeID(v) != CFBooleanGetTypeID() || CFBooleanGetValue(v);
        if (v) CFRelease(v);
        return on;
    }
    DMEngine e = DMActiveEngine();
    if (e == DMEngineAerial) return DMAerialToggleOn();
    if (e != DMEngineMilkyWay && e != DMEngineZetsu) return NO;   // MilkyWay and Zetsu have no such switch of their own: ours
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("openAsWindows"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return on;
}
static void DMSetWindowedLaunch(BOOL on) {
    if (DMSMEngine()) {
        CFPreferencesSetValue(CFSTR("openAsWindowsStageManager"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        return;
    }
    if (DMActiveEngine() == DMEngineAerial) {
        CFPreferencesSetAppValue(CFSTR("AerialEnabled"), on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.uzra.aerial"));
        CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial"));
    } else {
        CFPreferencesSetValue(CFSTR("openAsWindows"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
}
static NSArray<UIView *> *DMAerialStages(void);
static NSString *DMStageBundle(UIView *stage);
static BOOL DMStageMinimized(UIView *stage);
static UIView *DMStageForBundle(NSString *bundleID);
static void DMRememberStageFrame(UIView *stage);
static void DMEnforceStageFrame(UIView *stage, NSString *why);
#if DEBUG
#endif

// Bug (reported): opening an app from the App Library as a window left the App Library up over everything; a windowed launch never goes through
// SpringBoard's own path. So whenever a launch ends in a window (a new one, or an existing one shown again), the App Library is dismissed here,
// with SpringBoard's own call (the same one the `library_0` debug trigger uses). A full-screen launch from an icon does not close it either on
// 16.7.7 (it stays under the app and is back at Home): the icon launch hook closes it after a full-screen launch too (1.5.2), and the Stage
// Manager engine's taps after theirs (DMSMLibraryLaunched).
// The App Library up or away with SpringBoard's own call; returns the selector that ran (nil: none here). The iPadOS 16+ call -- the one the Dock's
// App Library button uses, -[SBIconController present/dismissLibraryForIconManager:windowScene:animated:] -- is taken wherever it exists; iOS 15's
// -present/dismissLibraryAnimated:completion: only where it is the one there. 18.5 has BOTH, and the iOS 15 call left the App Library up there
// (A12Z, 1.5.2); 16.7.7 has only the 16 call, 15.6.1 only the 15 one (read on the iPad 2 and the M1). Each is checked for the shape it was called
// with.
static BOOL gLibraryTransitionHooked;      // (iPadOS 16+: its own transition says when it starts to close, DMLibTrans)
// iPadOS 15 has no transition setters to say the App Library has started to close: through its whole close (about 0.7 s) it still counted as showing
// (DMLibraryVisible), so Activity Monitor opened from it was taken for a window the App Library had just covered, made inactive by the native
// windows' fade at once -- grey lights, Finder's menus (M1 15.6.1, 1.7.7). A close we start is that start: counted from now, as 16+ counts it.
static void DMLibraryClosingNow(void) {
    if (gLibraryTransitionHooked) return;
    gLibraryDismissing = YES; gLibraryDismissingAt = CACurrentMediaTime();
}
static NSString *DMLibraryShowCall(BOOL up) {
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    if (!ic) return nil;
    NSString *(^shape)(SEL) = ^NSString *(SEL sel) {   // (the types without the frame offsets: "v@:@@B")
        Method m = class_getInstanceMethod(object_getClass(ic), sel);
        NSMutableString *o = [NSMutableString string]; const char *t = m ? method_getTypeEncoding(m) : "";
        for (; t && *t; t++) if (!isdigit((unsigned char)*t)) [o appendFormat:@"%c", *t];
        return o;
    };
    SEL sel16 = NSSelectorFromString(up ? @"presentLibraryForIconManager:windowScene:animated:" : @"dismissLibraryForIconManager:windowScene:animated:");
    if ([shape(sel16) isEqualToString:@"v@:@@B"]) {
        id mgr = DMCall(ic, @"iconManager"); id scene = DMStatusBarWindow().windowScene;
        if (mgr && scene) { ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(ic, sel16, mgr, scene, YES); return NSStringFromSelector(sel16); }
    }
    SEL sel15 = NSSelectorFromString(up ? @"presentLibraryAnimated:completion:" : @"dismissLibraryAnimated:completion:");
    // (15.6.1 returns a BOOL: "B28@0:8B16@?20", read on the M1 26 Oct; the Dock's own call and 1.5.1 call it as void. Both shapes are taken, each
    //  through its own cast, so a 15.x where it is void is not left without one -- code review CR5)
    NSString *sh15 = shape(sel15);
    if ([sh15 isEqualToString:@"B@:B@?"]) {
        BOOL ok = ((BOOL (*)(id, SEL, BOOL, id))objc_msgSend)(ic, sel15, YES, nil);
        if (!up && ok) DMLibraryClosingNow();
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[library] %@ answered %d", NSStringFromSelector(sel15), ok]);
        return NSStringFromSelector(sel15);
    }
    if ([sh15 isEqualToString:@"v@:B@?"]) { ((void (*)(id, SEL, BOOL, id))objc_msgSend)(ic, sel15, YES, nil); if (!up) DMLibraryClosingNow(); return NSStringFromSelector(sel15); }
    return nil;
}
static void DMDismissLibraryForWindow(NSString *bundleID) {
    // (one launch can pass two of the paths that close it -- Aerial's tap and the window surfacing -- while iOS 15 still says "visible" during the
    //  close: asked once PER LAUNCH, and only a dismiss that ran counts. One shared 1 s stamp, also set when no call was found, skipped the NEXT
    //  launch's dismiss -- the App Library opened again within 1 s and another app tapped, or Aerial's early path before SpringBoard's launch --
    //  and the App Library stayed over the window: code review CR4)
    static NSString *lastBundle = nil; static CFTimeInterval lastAt = 0;
    if (!DMLibraryVisible()) return;
    if (bundleID.length && [lastBundle isEqualToString:bundleID] && CACurrentMediaTime() - lastAt < 1.0) return;
    NSString *how = DMLibraryShowCall(NO);
    if (how) { lastBundle = [bundleID copy]; lastAt = CACurrentMediaTime(); }
    DMLog(how ? [NSString stringWithFormat:@"[lights] %@ opened from the App Library: closing the App Library (%@)", bundleID, how] : @"[lights] App Library: no dismiss call found");
}
// Opens the app as a MilkyWay window. MilkyWay hooks +[SBIconView activateShortcut:withBundleIdentifier:forIconView:] and
// reacts to a shortcut item of type "jp.yuri.milkyway3.launchinwindow" (its Home Screen long-press "Launch As Window"), so
// we hand it the same kind of item. Without MilkyWay the stock method would reject it and abort, so it is only called
// when MilkyWay's window class exists. The app must not be in front any more.
static void DMLaunchAsWindow(NSString *bundleID) {
    if (DMAppNeedsFullScreen(bundleID)) {
        DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: opened full screen instead of a MilkyWay window", bundleID]);
        dispatch_async(dispatch_get_main_queue(), ^{ DMOpenFullScreen(bundleID); });
        return;
    }
    // Never a second window for an app that has one (one on its way out does not count): MilkyWay makes a new window at every launch into a window,
    // also when the app already has one, and the two then show the app's one scene -- the Window menu moved one of them while the app was laid out
    // for the other (1.4.2: green on Stocks while its window was there, then Left and Fill). Aerial keeps one stage per app and our Zetsu launch asks
    // for no second window either: its window is shown instead (un-minimized, brought to the front), and its size is sent to the app again at the
    // next layout (the app may have been full screen meanwhile).
    UIView *existing = DMFindMilkyWayWindow(bundleID);
    if (existing) {
        DMLog([NSString stringWithFormat:@"[lights] launch %@ as window: it has a window already (%@, minimized %d): that window is shown, no second one", bundleID, NSStringFromCGRect(existing.frame), DMWindowMinimized(existing)]);
        DMSurfaceWindowForApp(bundleID);
        objc_setAssociatedObject(existing, kFitSizeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [existing setNeedsLayout];
        return;
    }
    Class itemClass = objc_getClass("SBSApplicationShortcutItem");
    Class iconClass = objc_getClass("SBIconView");
    SEL activate = NSSelectorFromString(@"activateShortcut:withBundleIdentifier:forIconView:");
    if (!DMMilkyWayInstalled() || !itemClass || ![(id)iconClass respondsToSelector:activate]) { DMLog(@"[lights] launch as window: MilkyWay not available"); return; }
    SBSApplicationShortcutItem *item = [[itemClass alloc] init];
    [item setType:@"jp.yuri.milkyway3.launchinwindow"];
    DMLog([NSString stringWithFormat:@"[lights] launch %@ as window", bundleID]);
    [iconClass activateShortcut:item withBundleIdentifier:bundleID forIconView:nil];
    DMDismissLibraryForWindow(bundleID);
}

@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
static void DMOpenFullScreen(NSString *bundleID);

static void DMCollectClassNames(UIView *v, int depth, NSMutableArray *out) {
    [out addObject:NSStringFromClass([v class])];
    if (depth < 9) for (UIView *s in v.subviews) DMCollectClassNames(s, depth + 1, out);
}
// (forward declarations StatusBar.x had for the code below)
static NSArray<UIView *> *DMAerialStagesAll(void);
static BOOL DMStageMinimized(UIView *stage);
static void DMWatchOrientation(void);
static void DMCloseMenuIfOrientationStale(void);
static void DMWatchFitClosures(void);
static void DMPlaceKeyboardPill(void);
static void DMKeepKeyboardFocusOnWindowAfterTurn(void);
static void DMKeyboardFocusFollowsFrontWindow(void);
static void DMKeyboardFocusBehindWindows(void);
static BOOL DMSpotlightShown(void);
static BOOL DMSpotlightShownOn(UIWindowScene *scene);
// ---- MilkyWay windows behind full-screen apps ------------------------------------------------------------------
static BOOL gDMWatcherStarted = NO;   // (the 0.2 s watcher has run once: the desktop's start-up look hands over to it, Desktop.h)
static void DMSyncWindowsForLibrary(void) {
    if (!gDMWatcherStarted) DMInitSwitcherLog();   // (1.8.8.3: with every engine and none -- iPadOS's App Switcher on its way closes our menus at once,
                                                  //  DMSwitcherEnvCloseMenus; before, only the window engines and the windows' cards installed it)
    gDMWatcherStarted = YES;
#if DEBUG
    if (CACurrentMediaTime() < MSBDDebugIdleQuietUntil()) return;
#endif
    CFTimeInterval began = CACurrentMediaTime();
    DMSnapBegin();
    DM_PERF("watcher", DMSyncWindowsForLibraryBody());
    DMSnapEnd();
    double ms = (CACurrentMediaTime() - began) * 1000.0;
    if (ms > 3.0 && DMTestFlag("/tmp/macstatusbar-debug")) {   // (rate-limited: on the iPad 2 nearly every tick takes 5-11 ms, and one line per tick grew the log to 90 MB)
        static CFTimeInterval lastPerf = 0; static int slow = 0; static double worst = 0;
        slow++; worst = MAX(worst, ms);
        CFTimeInterval now = CACurrentMediaTime();
        if (ms > 30.0 || now - lastPerf >= 60.0) {
            DMLog([NSString stringWithFormat:@"[perf] 0.2 s watcher took %.1f ms (%d ticks over 3 ms since the last line, worst %.1f ms)", ms, slow, worst]);
            lastPerf = now; slow = 0; worst = 0;
        }
    }
    DMPerfReport();
}
// The App Switcher and the windows. Aerial hides its whole window layer while the switcher is up and shows it again when the switcher goes away, driven by
// SpringBoard's transition events; a gesture that ends some other way can leave the layer hidden for good (the windows are gone, the apps still run, and
// only a respring brought them back). So: when no switcher is showing and the layer is still hidden after a moment, it is shown again. While the debug
// flag exists, every change of the state around it is logged, to have a timeline of a gesture.
static BOOL DMSwitcherVisible(void) {
    id sw = DMSwitcherController();
    for (NSString *name in @[@"isAnySwitcherVisible", @"isMainSwitcherVisible"]) {
        SEL sel = NSSelectorFromString(name);
        if ([sw respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(sw, sel)) return YES;
    }
    return NO;
}
static BOOL DMWindowWorkNeeded(void);
static BOOL gWindowsUnderCover = NO;   // (green: the windows are pictured in the cover's still and hidden under it, DMAerialToFullScreen)
static void DMWatchSwitcher(void) {
    static CFTimeInterval hiddenSince = 0; static NSString *lastState = nil;
    if (DMActiveEngine() != DMEngineAerial) return;
    if (!DMWindowWorkNeeded()) { hiddenSince = 0; return; }   // (no stage: nothing to show again)
    UIWindow *layer = DMWindowLayer();
    if (!layer) return;
    BOOL switcher = DMSwitcherVisible();
    BOOL hiddenNow = layer.hidden || layer.alpha < 0.05;
    BOOL library = gWindowsHiddenForLibrary;
    CFTimeInterval now = CACurrentMediaTime();
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (the full line only when the cheap inputs changed)
        static uint64_t lastKey = UINT64_MAX;
        uint64_t key = (uint64_t)switcher | ((uint64_t)layer.hidden << 1) | ((uint64_t)library << 2) | ((uint64_t)llround(layer.alpha * 100) << 3) | ((uint64_t)llround(layer.windowLevel) << 12);
        if (key != lastKey) {
            lastKey = key;
            NSString *state = [NSString stringWithFormat:@"switcher %d, layer hidden %d alpha %.2f level %.1f transform %@, front %@, stages %lu, library %d", switcher, layer.hidden, layer.alpha, layer.windowLevel, NSStringFromCGAffineTransform(layer.transform), [DMFrontApp() bundleIdentifier], (unsigned long)DMAerialStages().count, library];
            if (![state isEqualToString:lastState]) { lastState = state; DMLog([NSString stringWithFormat:@"[switcher] %@", state]); }
        }
    }
    if (!hiddenNow || switcher || library || gWindowsUnderCover || DMAerialStages().count == 0) { hiddenSince = 0; return; }
    if (hiddenSince == 0) { hiddenSince = now; return; }
    if (now - hiddenSince < 0.3) return;
    hiddenSince = 0;
    DMLog(@"[switcher] the windows were still hidden with no App Switcher showing: showing them again");
    layer.hidden = NO; layer.alpha = 1.0; layer.transform = CGAffineTransformIdentity;
    DMApplyWindowLevel();
}
// (forward declarations StatusBar.x had for the code below)
static BOOL DMScreenOnAndUnlocked(void);   // (below, with the lock watcher)
static void DMEngineRaise(UIView *stage, NSString *why);   // (WindowFront.h: a window to the front, reliably -- 1.8.4.1 item 6)
static void DMResignWindowedKeyboards(NSString *exceptBundle);
static CGRect DMFitInto(CGRect f, CGRect usable);
static CGRect DMLayoutFrame(NSString *name);
static CGRect DMNewWindowFrame(void);   // (where a new window opens, at Window Size's size: defined with the layouts)
static CGRect DMOpeningWindowFrameFor(NSString *bundle);   // (... or at Fill with New Windows Open at Fill, or at the app's own size, App Window Sizes: defined with it)
static void DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why);   // (a window the user left behind the Dock, 1.8.7.5: defined with it, gBehindDock)
static void DMSendToWindow(NSString *bundleID);
// ---- the active app: whichever is frontmost, windowed or full screen ---------------------------------------------------
// SpringBoard's own "front app" only knows full-screen apps. When MilkyWay windows are in front of everything (over a full-screen
// app, or alone on the Home Screen) the topmost window's app is the one you are using, so the status bar shows that one.
static UIView *DMTopWindow(void) {   // the frontmost MilkyWay window that is on screen
    Class viewClass = objc_getClass("AXWindowView");
    UIView *top = nil;
    for (UIView *v in DMMilkyWayLayer().subviews)
        if (viewClass && [v isKindOfClass:viewClass] && !DMWindowMinimized(v) && !v.hidden) top = v;
    return top;
}
static SBApplication *DMAppForBundle(NSString *bundleID) {
    Class c = objc_getClass("SBApplicationController");
    SEL shared = NSSelectorFromString(@"sharedInstance");
    id controller = [c respondsToSelector:shared] ? ((id (*)(id, SEL))objc_msgSend)((id)c, shared) : nil;
    SEL lookup = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    return bundleID.length && [controller respondsToSelector:lookup] ? ((id (*)(id, SEL, id))objc_msgSend)(controller, lookup, bundleID) : nil;
}
// The app's process now, as SpringBoard has it: its pid; 0: none; -1: one that is starting (SpringBoard keeps a process record for the app from
// -[SBApplication _processWillLaunch:] on, before the process has its pid).
static int DMAppPid(NSString *bundleID) {
    SBApplication *app = DMAppForBundle(bundleID);
    SEL stateSel = NSSelectorFromString(@"processState"), pidSel = NSSelectorFromString(@"pid");
    id ps = [app respondsToSelector:stateSel] ? ((id (*)(id, SEL))objc_msgSend)(app, stateSel) : nil;
    if (!ps) return 0;
    int pid = [ps respondsToSelector:pidSel] ? ((int (*)(id, SEL))objc_msgSend)(ps, pidSel) : 0;
    return pid > 0 ? pid : -1;
}
static UIView *DMTopStage(void);
static NSString *DMStageBundle(UIView *stage);
static BOOL DMWindowsInFront(void) {
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) return DMTopStage() != nil && DMDesiredWindowLevel() > 10.0;   // above the apps unless they are behind a full-screen app
    return DMTopWindow() != nil && DMDesiredWindowLevel() > 10.0;
}
static NSString *gPendingFrontBundle = nil;   // a window that was turned into a full-screen app: it is the active app from the moment its window is gone, before SpringBoard reports it
static CFTimeInterval gPendingFrontUntil = 0;
// Windows are considered "in front" for status bar purposes (whose name and traffic lights show) unless the full-screen app behind them was the one
// last tapped — see gFullScreenActivatedBundle above.
static BOOL DMWindowsOwnStatusBar(void) {
    // (Stage Manager as the engine: its front window is a window -- with its own traffic lights, so the menu bar shows none -- unless it is in native
    //  full screen, where the menu bar's lights are its lights, as with every engine)
    if (DMSMEngine()) return DMSMFrontWindowBundle().length > 0 && !DMSMFrontIsFullScreen();   // (a TV window in front: the iPad has no front app of its own)
    if (!DMWindowsInFront()) return NO;
    if (gFullScreenActivatedBundle.length && [gFullScreenActivatedBundle isEqualToString:[DMFrontApp() bundleIdentifier]]) return NO;
    return YES;
}
// (forward declarations StatusBar.x had for the code below)
static CGRect DMLayoutFrame(NSString *name);
static CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
static const void *kStageIntentSizeKey;   // (defined below) the screen size that place is for
static void DMFitGroupForget(NSString *bundleID);
static id DMSceneForBundle(NSString *bundleID);
static BOOL DMSetSceneFrame(id scene, CGRect frame);
static const void *kStageGestureKey;
static UIView *DMMakeResizeGrip(void);
static UIColor *DMResizeGripColor(BOOL dark);
static UIColor *DMResizeGripColorFor(NSString *bundleID, BOOL dark);
static void DMRememberStageFrame(UIView *stage);
static void DMSaveWindowState(void);
static void DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current);
static BOOL DMSwitcherVisible(void);
static CGRect DMUsableArea(void);
static BOOL DMDockOnScreen(void);
static CGFloat DMDockCenterX(void);
static CGPoint DMScreenToNative(CGPoint s, long orientation, CGSize native);
static id DMKeyboardHostOwningScene(UIView *host);
static CGFloat DMKeyboardQuarterTurn(long appSide, long screenSide);   // (with DMFixKeyboardHostIOS15)
static long DMSceneSide(id scene);
static NSString *DMSMNewestKeyIn(id stage);   // (below: a stage's newest window by its last interaction)
// ---- Auto-Lock with an engine's window in front (1.7.3 item 8) ----
// SpringBoard halves the Auto-Lock time while it is the active app itself -- the Home Screen -- on an iPad with Face ID or Touch ID:
// -[SBIdleTimerDescriptorFactory updateIdleTimerSettingsForUnlockedWithMesa:] sets the total to half (at least 30 s) when -[SBMainWorkspace
// isSpringBoardActive] and the biometric capability are both on (15.6.1's own log: "sbIsActive and mesaEnabled are YES; calculating totalInterval as
// half"; the same step on 16-18), and only for the Auto-Lock behaviour (the Lock Screen's own times never pass it). With Stage Manager the app in a
// stage is the workspace's front app, so a window in front keeps the whole time and the Home Screen gets the half. Aerial, Zetsu and MilkyWay4
// windows float over the Home Screen: SpringBoard counted as active, so with a window in front the time was halved too (M1 15.6.1, 1.7.2 item 18:
// 2 hours -> 1 hour). While one of their windows is the app in front, the step now answers as it does for an app in front: NO, nothing changed.
// The Home Screen with no window in front keeps Apple's half, as with Stage Manager. SpringBoard makes the timer's descriptor when a behaviour is
// proposed, not at each reset: when the reading changes, its coordinator is asked to make it again (-_updateIdleTimerForReason:).
static BOOL gDMIdleWindowFront = NO;    // (an engine's window is the app in front: the tick's reading, DMIdleWindowFrontTick)
static BOOL gDMIdleWindowHooked = NO;
%group IdleWindowFront
%hook SBIdleTimerDescriptorFactory
- (BOOL)updateIdleTimerSettingsForUnlockedWithMesa:(id)desc {
    if (gDMIdleWindowFront && !DMTestFlag("/tmp/msb-idlehalf")) return NO;   // (debug: /tmp/msb-idlehalf = Apple's half, for comparison)
    return %orig;
}
%end
%end
static void DMIdleWindowFrontInit(void) {
    Class f = objc_getClass("SBIdleTimerDescriptorFactory"), c = objc_getClass("SBIdleTimerGlobalCoordinator");
    Method m = f ? class_getInstanceMethod(f, NSSelectorFromString(@"updateIdleTimerSettingsForUnlockedWithMesa:")) : NULL;
    Method u = c ? class_getInstanceMethod(c, NSSelectorFromString(@"_updateIdleTimerForReason:")) : NULL;
    const char *me = m ? method_getTypeEncoding(m) : NULL, *ue = u ? method_getTypeEncoding(u) : NULL;
    if (me && !strcmp(me, "B24@0:8@16") && ue && (!strcmp(ue, "B24@0:8@16") || !strcmp(ue, "v24@0:8@16"))) { %init(IdleWindowFront); gDMIdleWindowHooked = YES; }
    else DMLog([NSString stringWithFormat:@"[idle] Auto-Lock with a window in front: SpringBoard's step %s, its update %s: Apple's rule stays", me ?: "not there", ue ?: "not there"]);
}
// From the tick (5 Hz): an engine's window is the app in front -- Aerial, Zetsu or MilkyWay4 (Stage Manager's own windows already count as apps),
// the windows own the menu bar and it names an app. A change makes SpringBoard work out its idle timer again.
static void DMIdleWindowFrontTick(BOOL windowsOwnBar, NSString *activeBundle) {
    if (!gDMIdleWindowHooked) return;
    BOOL now = (DMActiveEngine() != DMEngineNone && windowsOwnBar && activeBundle.length > 0) || DMTestFlag("/tmp/msb-idlefront");   // (debug: as if one were)
    if (now == gDMIdleWindowFront) return;
    gDMIdleWindowFront = now;
    id coord = DMSBManager("SBIdleTimerGlobalCoordinator");
    SEL s = NSSelectorFromString(@"_updateIdleTimerForReason:");
    if ([coord respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(coord, s, now ? @"MacStatusBar: a window is in front" : @"MacStatusBar: no window in front");
    DMLog([NSString stringWithFormat:@"[idle] %@: Auto-Lock %@", now ? [NSString stringWithFormat:@"%@'s window is in front", activeBundle] : @"no window in front",
           now ? @"keeps its whole time, as with an app in front" : @"as on the Home Screen (Apple's half with Face ID / Touch ID)"]);
}

// Test helper: a pan recogniser with a scripted state and translation, to drive MilkyWay's own resize handler.
@interface DMFakePan : UIPanGestureRecognizer
@property (nonatomic) UIGestureRecognizerState fakeState;
@property (nonatomic) CGPoint fakeTranslation;
@end
@implementation DMFakePan
- (UIGestureRecognizerState)state { return self.fakeState; }
- (CGPoint)translationInView:(UIView *)view { return self.fakeTranslation; }
- (CGPoint)velocityInView:(UIView *)view { return CGPointZero; }
- (CGPoint)locationInView:(UIView *)view {
    CGRect corner = [view isKindOfClass:[UIView class]] ? view.bounds : CGRectZero;
    return CGPointMake(CGRectGetMaxX(corner) + self.fakeTranslation.x, CGRectGetMaxY(corner) + self.fakeTranslation.y);
}
@end
static void DMFakeResize(CGFloat dx, CGFloat dy) {
    UIView *w = DMTopWindow();
    UIView *handle = w ? [w valueForKey:@"sizeChanger"] : nil;
    if (!handle) { DMLog(@"[mw] fake resize: no window/handle"); return; }
    SEL pan = NSSelectorFromString(@"sizeChangePan:");
    DMFakePan *g = [[DMFakePan alloc] init];
    [handle addGestureRecognizer:g];
    DMLog([NSString stringWithFormat:@"[mw] fake resize dx %.0f dy %.0f on window %@", dx, dy, NSStringFromCGRect(w.frame)]);
    g.fakeState = UIGestureRecognizerStateBegan; g.fakeTranslation = CGPointZero;
    ((void (*)(id, SEL, id))objc_msgSend)(w, pan, g);
    for (int i = 1; i <= 4; i++) {
        g.fakeState = UIGestureRecognizerStateChanged; g.fakeTranslation = CGPointMake(dx * i / 4.0, dy * i / 4.0);
        ((void (*)(id, SEL, id))objc_msgSend)(w, pan, g);
    }
    g.fakeState = UIGestureRecognizerStateEnded;
    ((void (*)(id, SEL, id))objc_msgSend)(w, pan, g);
    [handle removeGestureRecognizer:g];
    DMLog([NSString stringWithFormat:@"[mw] fake resize done, window now %@", NSStringFromCGRect(w.frame)]);
}

// Makes the app inside a window really have the window's size, instead of MilkyWay scaling a full-screen picture of it into the
// window (which squeezes or crops it when the window is not screen-shaped). The scene is told the content area's size, in its own
// rotated (portrait) coordinates, and its picture is shown 1:1. The app then lays itself out for that size (a narrow window gets
// the compact layout) and stays sharp.
// Aerial's way of resizing: change the app's FBScene settings frame (the app then lays itself out for that size) and show its picture
// 1:1. MilkyWay hooks -[FBScene updateSettings:withTransitionContext:] and swallows resize requests for windowed apps (found by watching
// the same call with Aerial active, where it is accepted), so our own hook, which is installed BEFORE MilkyWay's (this library loads
// first) and therefore sits inside it, keeps the original implementation: calling that directly skips MilkyWay's hook.
@interface FBScene : NSObject
@end
// A scene held WEAKLY: an app that is force quit and launched again gets a new scene, and the old one is freed. A plain (non-retained)
// pointer to it would dangle and crash SpringBoard the next time it was used.
@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
@end
@implementation DMWeakScene
@end
static NSMutableDictionary<NSString *, DMWeakScene *> *gSceneByID = nil;   // identifier -> the FBScene (weak), collected as updates pass by
static NSMutableDictionary<NSString *, NSNumber *> *gSceneUpdateTime = nil;   // identifier -> when its last settings update went by
// identifier -> the frame DMSetSceneFrame most recently sent for it. Read by the accessibilitySceneFrame override below (Aerial-parity
// fix, see there for the full reasoning); written at the single chokepoint every windowing/un-windowing frame change already goes
// through, so this never needs its own separate set/clear call sites.
static NSMutableDictionary<NSString *, NSValue *> *gAccessibilitySceneFrame = nil;
// ---- which of a windowed app's scenes its window shows (2026-09-25) ----
// Apps that support several scenes (WhatsApp, Notes, Safari) can bring up SEVERAL scenes at once when they start straight into a window (WhatsApp:
// seven, old saved sessions reconnected). The keep-in-the-foreground veto below used to keep every scene whose identifier holds the bundle id, so
// WhatsApp drew into a hidden full-screen scene and its window stayed black; and a scene SpringBoard was tearing down (the app crashing or quitting)
// was pulled back into the foreground, a fight that ended in FrontBoard's assert in -[FBSceneMonitor dealloc] (iPad 2 Safe Mode, 01:30). Now only
// the scene the window actually shows is kept, and never one that is no longer valid or whose process is not running.
static BOOL DMSceneAlive(id scene) {   // still valid, and its app's process is running
    if (!scene) return NO;
    @try {
        SEL valid = NSSelectorFromString(@"isValid");
        if ([scene respondsToSelector:valid] && !((BOOL (*)(id, SEL))objc_msgSend)(scene, valid)) return NO;
        id proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
        SEL running = NSSelectorFromString(@"isRunning");
        if (proc && [proc respondsToSelector:running] && !((BOOL (*)(id, SEL))objc_msgSend)(proc, running)) return NO;
    } @catch (id e) {}
    return YES;
}
static const void *kStageSceneKey = &kStageSceneKey;
static BOOL DMObjBoolIvar(id obj, const char *name) {
    if (!obj || !name) return NO;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    const char *ty = iv ? ivar_getTypeEncoding(iv) : NULL;
    return ty && (ty[0] == 'B' || ty[0] == 'c') && *((uint8_t *)(__bridge void *)obj + ivar_getOffset(iv)) != 0;
}
static BOOL DMStageIsLiveWindow(UIView *stage) {
    if (!stage) return NO;
    BOOL closingMark = [objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
    return MSBDStageIsLiveWindow(1, closingMark, DMObjBoolIvar(stage, "_isClosing"), DMObjBoolIvar(stage, "_isRemovingStage")) != 0;
}
static int DMSceneManagerCurrentState(id scene, NSString *sid) {
    if (!scene || ![sid isKindOfClass:[NSString class]] || !sid.length) return -1;
    Class mgrCls = objc_getClass("FBSceneManager");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance"), byID = NSSelectorFromString(@"sceneWithIdentifier:");
    if (!mgrCls || ![mgrCls respondsToSelector:sharedSel]) return -1;
    id mgr = ((id (*)(id, SEL))objc_msgSend)((id)mgrCls, sharedSel);
    if (!mgr || ![mgr respondsToSelector:byID]) return -1;
    id fb = nil;
    @try { fb = ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, sid); } @catch (id e) { fb = nil; }
    if (!fb) return -1;
    return fb == scene ? 1 : 0;
}
static BOOL DMIsSceneOfBundle(id s, NSString *bundle) {
    if (!s || !bundle.length || ![s respondsToSelector:NSSelectorFromString(@"identifier")] || ![s respondsToSelector:NSSelectorFromString(@"settings")]) return NO;
    NSString *sid = nil; @try { sid = [s valueForKey:@"identifier"]; } @catch (id e) {}
    return [sid isKindOfClass:[NSString class]] && [sid containsString:bundle];
}
static BOOL DMHostedViewSceneUsable(UIView *view, id sc, NSString *bundle) {
    if (!DMIsSceneOfBundle(sc, bundle)) return NO;
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    BOOL alive = DMSceneAlive(sc);
    BOOL viewInv = view ? DMObjBoolIvar(view, "_invalidated") : NO;
    BOOL presInv = NO;
    SEL presSel = NSSelectorFromString(@"presenter"), invSel = NSSelectorFromString(@"isInvalidated");
    if (view && [view respondsToSelector:presSel]) {
        id pres = nil; @try { pres = ((id (*)(id, SEL))objc_msgSend)(view, presSel); } @catch (id e) { pres = nil; }
        if (pres && [pres respondsToSelector:invSel]) presInv = ((BOOL (*)(id, SEL))objc_msgSend)(pres, invSel);
    }
    return MSBDHostedViewSceneUsable(1, alive, viewInv, presInv) != 0;
#else
    (void)view;
    return MSBDHostedViewSceneUsable(1, 1, 0, 0) != 0;
#endif
}
// The scene a window (stage) shows: the engine's own property where it has one (Aerial, MilkyWay4), otherwise the scene presentation view inside the
// window (any engine). Remembered on the stage (weakly) while it stays the same live scene. nil = not known.
static id DMStageScene(UIView *stage, NSString *bundle) {
    if (!stage || !bundle.length) return nil;
    DMWeakScene *box = objc_getAssociatedObject(stage, kStageSceneKey);
#if !MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (box.scene && DMIsSceneOfBundle(box.scene, bundle)) return box.scene;
#endif
    id found = nil;
    for (NSString *k in @[@"scene", @"_scene"]) { id sc = nil; @try { sc = [stage valueForKey:k]; } @catch (id e) {} if (DMHostedViewSceneUsable(nil, sc, bundle)) { found = sc; break; } }
    if (!found) {
        NSMutableArray *queue = [NSMutableArray arrayWithObject:stage]; int seen = 0;
        while (queue.count && seen < 400 && !found) {
            UIView *v = queue.firstObject; [queue removeObjectAtIndex:0]; seen++;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn containsString:@"ScenePresentationView"] || [cn containsString:@"SceneHostView"] || [cn containsString:@"SceneLayerHost"]) {   // (Aerial 5.0: _UISceneLayerHostContainerView)
                for (NSString *k in @[@"scene", @"_scene"]) { id sc = nil; @try { sc = [v valueForKey:k]; } @catch (id e) {} if (DMHostedViewSceneUsable(v, sc, bundle)) { found = sc; break; } }
            }
            [queue addObjectsFromArray:v.subviews];
        }
    }
    if (found) {
        if (box.scene != found) { DMWeakScene *b = [DMWeakScene new]; b.scene = found; objc_setAssociatedObject(stage, kStageSceneKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return found;
    }
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    if (box.scene && DMHostedViewSceneUsable(nil, box.scene, bundle)) {
        NSString *bid = nil; @try { bid = [box.scene valueForKey:@"identifier"]; } @catch (id e) {}
        if (DMSceneManagerCurrentState(box.scene, bid) != 0) return box.scene;
    }
    if (box) objc_setAssociatedObject(stage, kStageSceneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
#endif
    return nil;
}
static UIView *DMStageForBundle(NSString *bundleID);
// YES: this scene is the one the app's window shows -- or which one it is cannot be told (the window has not shown a scene yet, or the engine's
// window gives no way to find it): then every non-superseded scene of the app counts, as before. Only a scene that is KNOWN not to be the window's
// (another scene identifier, or a superseded FBScene object replaced by FrontBoard's current scene) is let go.
// (A guess by the scene's size is not safe: Zetsu's and MilkyWay4's window scenes are full-screen sized -- iPad 2, 02:12: such a guess kept a
// Zetsu window's only scene in the background, the window was closed as empty and the fight that followed tripped FrontBoard's assert.)
static BOOL DMSceneIsStageScene(id scene, NSString *bundle) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    DM_FEATURE_MARK("window-scene-veto-live");
#endif
    UIView *stage = DMStageForBundle(bundle);
    if (!stage) return YES;
    id stageScene = DMStageScene(stage, bundle);
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    NSString *sid = nil, *wid = nil;
    @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (stageScene) { @try { wid = [stageScene valueForKey:@"identifier"]; } @catch (id e) {} }
    int scCur = DMSceneManagerCurrentState(scene, sid);
    int winCur = stageScene ? (stageScene == scene ? scCur : DMSceneManagerCurrentState(stageScene, wid)) : -1;
    return MSBDIsWindowsScene(stageScene != nil, stageScene == scene, scCur, winCur,
                              [sid isKindOfClass:[NSString class]] ? sid.UTF8String : NULL,
                              [wid isKindOfClass:[NSString class]] ? wid.UTF8String : NULL) != 0;
#else
    return MSBDIsWindowsScene(stageScene != nil, stageScene == scene, -1, -1, NULL, NULL) != 0;
#endif
}
static NSString *DMShortSceneID(id scene) {
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid isKindOfClass:[NSString class]]) return @"?";
    NSRange dash = [sid rangeOfString:@"-" options:NSBackwardsSearch];
    return dash.location != NSNotFound ? [sid substringFromIndex:dash.location + 1] : sid;
}
// The live scene of an app: the one its window shows when that is known; otherwise, of the scenes seen for the bundle, the one that received an
// update most recently and is still alive.
static id DMSceneForBundle(NSString *bundleID) {
    if (!bundleID.length) return nil;
    { UIView *stage = DMStageForBundle(bundleID); id sc = stage ? DMStageScene(stage, bundleID) : nil; if (sc) return sc; }
    id best = nil; double bestTime = -1.0;
    for (NSString *sid in [gSceneByID allKeys]) {
        if (![sid containsString:bundleID]) continue;
        id scene = gSceneByID[sid].scene;
        if (!scene) { [gSceneByID removeObjectForKey:sid]; continue; }   // gone with its app
        double when = gSceneUpdateTime[sid].doubleValue;
        if (when > bestTime) { best = scene; bestTime = when; }
    }
    return best;
}
// FrontBoard's own list, for an app whose scene our settings hook has not seen yet (iPad 2 / iOS 16: a full-screen app that is starting gets no
// settings update, so the watch below found no scene and waited its whole timeout -- 15 s behind the still picture). The foreground one first.
static id DMFrontBoardSceneForBundle(NSString *bundleID) {
    id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    SEL q = NSSelectorFromString(@"scenesPassingTest:");
    if (!bundleID.length || ![mgr respondsToSelector:q]) return nil;
    NSString *key = [bundleID stringByAppendingString:@"-"];   // ("sceneID:<bundle>-<UUID>" / "-default")
    id list = nil;
    @try { list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { NSString *i = nil; @try { i = [sc valueForKey:@"identifier"]; } @catch (id e) {} return [i isKindOfClass:[NSString class]] && [i containsString:key]; }); } @catch (id e) {}
    if (![list respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)]) return nil;   // (an NSSet on iOS 16)
    id any = nil;
    for (id sc in (id<NSFastEnumeration>)list) { BOOL fg = NO; @try { fg = [[[sc valueForKey:@"settings"] valueForKey:@"foreground"] boolValue]; } @catch (id e) {} if (fg) return sc; any = sc; }
    return any;
}
// "The app has drawn its first frame": FrontBoard's own content state of the app's scene (-[FBScene contentState]; 2 = ready, i.e. the app
// has committed its first frame to the scene's layers). Checked on every display frame (CADisplayLink) from the moment it is asked, so the
// answer comes within one frame of FrontBoard knowing it -- no fixed delay. done(YES) when ready (and the app in front, if asked), done(NO) at
// the timeout. Used by the full-screen-first window launches (WhatsApp) on every engine.
@interface DMDrawnWatch : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) void (^done)(BOOL ready);
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval began, deadline;
@property (nonatomic) long long lastState;
@property (nonatomic) BOOL needFront;
@end
static NSMutableSet<DMDrawnWatch *> *gDrawnWatches;
@implementation DMDrawnWatch
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    // The window's own scene when the app has a window; else FrontBoard's live (foreground first) scene of the app -- not our list's newest, which
    // after a force quit is still the dead process's old scene for up to a second (iPad 2); our list only as the last resort.
    UIView *stage = DMStageForBundle(self.bundleID);
    id scene = stage ? DMStageScene(stage, self.bundleID) : nil;
    BOOL fromFB = NO;
    if (!scene) { scene = DMFrontBoardSceneForBundle(self.bundleID); fromFB = scene != nil; }
    if (!scene) scene = DMSceneForBundle(self.bundleID);
    long long st = -1;
    if (scene && [scene respondsToSelector:@selector(contentState)]) st = ((long long (*)(id, SEL))objc_msgSend)(scene, @selector(contentState));
    if (st != self.lastState) { self.lastState = st; DMLog([NSString stringWithFormat:@"[drawn] %@: scene content state %lld at +%.2f s (%@ %@%@)", self.bundleID, st, now - self.began, scene ? NSStringFromClass([scene class]) : @"no scene", scene ? DMShortSceneID(scene) : @"", fromFB ? @", FrontBoard's list" : @""]); }
    BOOL front = !self.needFront || [[DMFrontApp() bundleIdentifier] isEqualToString:self.bundleID];
    BOOL ready = st >= 2 && front;
    if (!ready && now < self.deadline) return;
    [l invalidate]; self.link = nil;
    void (^done)(BOOL) = self.done; self.done = nil;
    [gDrawnWatches removeObject:self];
    if (done) done(ready);
}
@end
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready)) {
    if (!gDrawnWatches) gDrawnWatches = [NSMutableSet set];
    DMDrawnWatch *w = [DMDrawnWatch new];
    w.bundleID = bundleID; w.done = done; w.needFront = needFront; w.lastState = -2;
    w.began = CACurrentMediaTime(); w.deadline = w.began + timeout;
    [gDrawnWatches addObject:w];
    w.link = [CADisplayLink displayLinkWithTarget:w selector:@selector(tick:)];
    [w.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
// Turning a full-screen app into a window: Aerial sends the app to the Home Screen first and shows the window about half a second later.
// A picture of the app ("cover") is held over the screen from the moment of the tap, hiding the Home Screen hop; when the window appears,
// the picture shrinks into the window's spot while the window (which holds the same picture until its app has settled) fades in.
static UIColor *gVeilColor = nil;            // fallback colour under the picture
static CFTimeInterval gVeilColorTime = 0;    // when the cover was made
static UIView *gStageCover = nil, *gCoverSnap = nil, *gVeilSnap = nil;
static void DMStageCoverRemove(void) {
    [gStageCover.layer removeAllAnimations];
    [gStageCover removeFromSuperview];
    gStageCover = nil; gCoverSnap = nil;
}
// forEntrance NO: an app is being launched as a window from the Home Screen (or a menu). The cover only hides SpringBoard's own launch
// animation (a white splash zooming up); the new window fades in over it, then it goes.
// A still picture of the whole screen as it is now (every app's content too), turned to the interface orientation: the cover's picture. A
// -[UIScreen snapshotViewAfterScreenUpdates:] replica is drawn by the render server in the display's own orientation and turns with it: while
// SpringBoard brought an app full screen out of an Aerial window (green), the cover was drawn sideways and squeezed for 0.3 s (iPad 2 in landscape,
// frame by frame, 24 Oct 2026). nil when no capture can be made for this window (then the replica, as before).
static UIView *DMScreenStillView(CGRect bounds) {
    // (the render server's own picture of the display, as the debug burst_ takes it: about 30 ms here, where UIKit's _UICreateScreenUIImage took
    //  180 ms on the main thread and held the transition up)
    id disp = DMCall(objc_getClass("CADisplay"), @"mainDisplay");
    NSString *name = DMCall(disp, @"name");
    id mode = DMCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, void *, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    void *(*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    int (*lock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceLock");
    int (*unlock)(void *, uint32_t, uint32_t *) = dlsym(RTLD_DEFAULT, "IOSurfaceUnlock");
    void *(*baseOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBaseAddress");
    size_t (*rowOf)(void *) = dlsym(RTLD_DEFAULT, "IOSurfaceGetBytesPerRow");
    if (![name isKindOfClass:[NSString class]] || w <= 0 || h <= 0 || w > 8000 || h > 8000 || !render || !create || !lock || !unlock || !baseOf || !rowOf) return nil;
    CGFloat scale = [UIScreen mainScreen].scale;
    CGSize native = CGSizeMake(w / scale, h / scale);   // (points, the display's own orientation)
    long o = DMRealInterfaceOrientation();
    // The turn the picture needs: the interface's own turn from portrait, less the display's. The render server draws the display as its panel lies:
    // portrait up on the iPad 2 (16.7.7), but landscape -- interface orientation 3 up -- on the M1 (15.6.1), where the still was refused for its
    // shape and every cover was a replica (1.7.7; DisplayTurn.h, Mac-tested against iOS's fixed coordinate space)
    CGFloat angle = (CGFloat)MSBDStillAngle(o, native.width, native.height);
    BOOL quarter = MSBDStillQuarter(angle);   // (a quarter turn: the picture's sides swap)
    CGSize shown = quarter ? CGSizeMake(native.height, native.width) : native;
    if (fabs(shown.width - bounds.size.width) > 2.0 || fabs(shown.height - bounds.size.height) > 2.0) return nil;   // (not this window's screen shape)
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                             @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA'), @"IOSurfaceIsGlobal": @YES };
    void *surf = create((__bridge CFDictionaryRef)props);
    if (!surf) return nil;
    render(0, (__bridge CFStringRef)name, surf, 0, 0);
    lock(surf, 1, NULL);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef src = CGBitmapContextCreate(baseOf(surf), (size_t)w, (size_t)h, 8, rowOf(surf), cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
    unlock(surf, 1, NULL);
    if (src) CGContextRelease(src);
    CGColorSpaceRelease(cs);
    CFRelease(surf);
    if (!full) return nil;
    UIImage *img = [UIImage imageWithCGImage:full scale:scale orientation:UIImageOrientationUp];
    CGImageRelease(full);
    UIImageView *iv = [[UIImageView alloc] initWithImage:img];
    iv.bounds = CGRectMake(0, 0, native.width, native.height);
    iv.center = CGPointMake(bounds.size.width / 2.0, bounds.size.height / 2.0);
    iv.transform = CGAffineTransformMakeRotation(angle);
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, bounds.size.width, bounds.size.height)];
    box.clipsToBounds = YES; box.userInteractionEnabled = NO;
    [box addSubview:iv];
    DM_FEATURE_MARK("cover-still-picture");
    return box;
}
// A second view of a cover's picture: the same still, turned the same way (green's zoom, DMAerialToFullScreen), or another replica of the screen
// when the cover is one (taken at the same moment, before anything on the screen has changed).
static UIView *DMScreenStillCopy(UIView *still, CGRect bounds) {
    UIImageView *iv = [still.subviews.firstObject isKindOfClass:[UIImageView class]] ? still.subviews.firstObject : nil;
    if (!iv.image) return [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO];
    UIImageView *c = [[UIImageView alloc] initWithImage:iv.image];
    c.bounds = iv.bounds; c.center = iv.center; c.transform = iv.transform;
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, bounds.size.width, bounds.size.height)];
    box.clipsToBounds = YES; box.userInteractionEnabled = NO;
    [box addSubview:c];
    return box;
}
static void DMStageCoverPrepare(BOOL forEntrance) {
    DMStageCoverRemove();
    UIWindow *host = DMStatusBarWindow();
    CFTimeInterval stillT0 = CACurrentMediaTime();
    UIView *still = host ? DMScreenStillView(host.bounds) : nil;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[aerial] cover picture: %@ in %.1f ms", still ? @"still capture" : @"replica (no still)", (CACurrentMediaTime() - stillT0) * 1000.0]);
    UIView *a = host ? (still ?: [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO]) : nil;
    UIView *b = forEntrance && host ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    gVeilColor = nil; gVeilSnap = nil;
    if (!a || (forEntrance && !b)) return;
    UIView *cover = [[UIView alloc] initWithFrame:host.bounds];
    cover.clipsToBounds = YES;
    cover.userInteractionEnabled = NO;
    a.layer.anchorPoint = CGPointZero;
    a.frame = CGRectMake(0, 0, host.bounds.size.width, host.bounds.size.height);
    [cover addSubview:a];
    [host insertSubview:cover atIndex:0];   // above the app and the Home Screen, under the status bar itself
    gStageCover = cover; gCoverSnap = a;
    if (forEntrance) {
        gVeilSnap = b;
        gVeilColor = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark ? [UIColor blackColor] : [UIColor whiteColor];
        gVeilColorTime = CACurrentMediaTime();
    }
    UIView *mine = cover;   // whatever goes wrong, never leave a frozen screen behind
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gStageCover == mine) DMStageCoverRemove(); });
    DMLog(forEntrance ? @"[aerial] cover placed over the screen for the window transition" : @"[aerial] cover placed over the screen for a window launch");
}
// After a window is closed, Aerial keeps pushing the window's old size at the app's scene for a moment (the app then comes up full screen
// but laid out for the window). For a short while every update for that app is turned into a full-screen one.
static NSString *gFullFrameGuardBundle = nil;
static CFTimeInterval gFullFrameGuardUntil = 0;
static NSString *gGoingFullBundle = nil;   // (green: the app whose window was just closed to open it full screen -- DMKeepGoingFullForeground)
static CFTimeInterval gGoingFullUntil = 0;
// Closes an Aerial window. On 3.0 our +closeAerialForBundle: hook arms the full-screen guard; 5.0 cannot be hooked, so it is armed here.
static void DMAerialClose(NSString *bundleID) {
    if (DMWaitForContextMenu([@"close " stringByAppendingString:bundleID ?: @""], ^{ DMAerialClose(bundleID); })) return;
    if (gAerialFlavor == 5 && bundleID.length) { gFullFrameGuardBundle = [bundleID copy]; gFullFrameGuardUntil = CACurrentMediaTime() + 3.0; }
    ((void (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("AerialCore"), NSSelectorFromString(@"closeAerialForBundle:"), bundleID);
}
// Red and Force Quit on a window: Aerial 5.1 and later close a window themselves the Mac way -- it shrinks to the middle and fades in about 0.15 s
// (-[AerialStage closeStageWithAnimation], one of 5.1's methods that keep their real names; seen frame by frame on the iPad 2) -- where the plain
// close only faded it. The app is ended once that animation is over (the caller waits the returned time). A build without it, a minimized (hidden)
// window or one already closing: the plain close, as before. The paths that cover the window first (green, an engine switch) keep the plain close.
static double DMAerialCloseForQuit(NSString *bundleID) {
    UIView *stage = gAerialFlavor == 5 ? DMStageForBundle(bundleID) : nil;
    SEL sel = NSSelectorFromString(@"closeStageWithAnimation");
    Method m = stage ? class_getInstanceMethod([stage class], sel) : NULL;
    if (!m || stage.hidden || DMStageMinimized(stage) || ![DMA5Types(method_getTypeEncoding(m)) isEqualToString:@"v@:"]) { DMAerialClose(bundleID); return 0; }
    DM_FEATURE_MARK("aerial-close-animation");
    gFullFrameGuardBundle = [bundleID copy]; gFullFrameGuardUntil = CACurrentMediaTime() + 3.0;   // (as DMAerialClose: Aerial's late window-size pushes)
    DMLog([NSString stringWithFormat:@"[aerial] %@: closed with Aerial's own close animation", bundleID]);
    ((void (*)(id, SEL))objc_msgSend)(stage, sel);
    return 0.3;
}
static CFTimeInterval gLockingUntil;
static NSString *DMStageBundle(UIView *stage);
static NSArray<UIView *> *DMAerialStages(void);
static BOOL DMScreenOnAndUnlocked(void) {
    if (CACurrentMediaTime() < gLockingUntil) return NO;
    // (iPadOS 17+: not while SpringBoard is starting or off the main thread -- the lock screen manager may not be asked then; issue #1, 18.2.1)
    if (DMNewOS() && (![NSThread isMainThread] || DMStarting())) return NO;
    id lock = DMSBManager("SBLockScreenManager");
    if (DMLockUp(lock)) return NO;   // (respondsToSelector-guarded)
    id backlight = DMSBManager("SBBacklightController");
    SEL on = NSSelectorFromString(@"screenIsOn");
    if ([backlight respondsToSelector:on] && !((BOOL (*)(id, SEL))objc_msgSend)(backlight, on)) return NO;
    return YES;
}
static BOOL DMSettingsForeground(id settings) {
    SEL sel = NSSelectorFromString(@"isForeground");
    return [settings respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, sel);
}
static UIView *DMStageForBundle(NSString *bundleID);
static BOOL DMKeepWindowedApp(id app, NSString *what) {   // is this app a window that must stay in the foreground? (app: a bundle id or an application)
    NSString *bundle = [app isKindOfClass:[NSString class]] ? app : ([app respondsToSelector:@selector(bundleIdentifier)] ? [app bundleIdentifier] : nil);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || !DMScreenOnAndUnlocked()) return NO;
    if (DMStageMinimized(stage)) return NO;   // (minimized: its app may go to the background, see DMSyncMinimizedScenes)
    if ([bundle isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil) return NO;
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSMutableString *trace = [NSMutableString string]; NSArray *st = [NSThread callStackSymbols];
        for (NSUInteger i = 1; i < st.count && i < 9; i++) [trace appendFormat:@"\n      %@", st[i]];
        DMLog([NSString stringWithFormat:@"[keepfg] %@ of %@ refused (window):%@", what, bundle, trace]);
    }
    return YES;
}
// A window's scene is kept in the foreground when SpringBoard sends it to the background (see below). During some turns of a full-screen
// app (M1, iOS 15: landscape -> upside down with Safari full screen and windows open) SpringBoard does not accept that answer and asks again
// ~125 times a second for 6-9 s; the turn waits for it and the screen stayed landscape. So when one scene is asked more than 10 times within a
// second, the request is let through (the app goes to the background for a moment, the turn completes) and once SpringBoard has been quiet
// for a second the window's app is brought back to the foreground by us. Kill switch for the veto itself: /tmp/msb-nokeepfg.
static NSMutableDictionary<NSString *, NSMutableArray *> *gKeepFgFlood;   // scene id -> [count, window start, last request, yielding]
static BOOL DMSetSceneForeground(id scene);
static BOOL DMKeepFgShouldYield(id scene, NSString *sid, NSString *bundle) {
    if (DMTestFlag("/tmp/msb-nokeepfg")) return YES;
    if (!sid.length) return NO;
    if (!gKeepFgFlood) gKeepFgFlood = [NSMutableDictionary dictionary];
    CFTimeInterval now = CACurrentMediaTime();
    NSMutableArray *e = gKeepFgFlood[sid];
    if (!e) { e = [NSMutableArray arrayWithObjects:@0, @(now), @(now), @NO, nil]; gKeepFgFlood[sid] = e; }
    BOOL yielding = [e[3] boolValue];
    if (yielding && now - [e[2] doubleValue] > 1.0) yielding = NO;   // (a new episode after a quiet second)
    if (now - [e[1] doubleValue] > 1.0) { e[0] = @0; e[1] = @(now); }
    e[0] = @([e[0] intValue] + 1); e[2] = @(now);
    if (!yielding && [e[0] intValue] > 10) {
        yielding = YES;
        DMLog([NSString stringWithFormat:@"[scene] %@: SpringBoard insists on the background (%d requests within a second): let through, the window comes back once it is quiet", bundle, [e[0] intValue]]);
    }
    e[3] = @(yielding);
    if (yielding) {
        __weak id weakScene = scene; NSString *sidCopy = [sid copy], *bundleCopy = [bundle copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSMutableArray *e2 = gKeepFgFlood[sidCopy];
            if (!e2 || ![e2[3] boolValue] || CACurrentMediaTime() - [e2[2] doubleValue] < 1.0) return;   // (still busy: a later block does it)
            e2[3] = @NO; e2[0] = @0;
            id sc = weakScene;
            if (!sc || !DMStageForBundle(bundleCopy) || !DMScreenOnAndUnlocked()) return;
            BOOL ok = DMSetSceneForeground(sc);
            DMLog([NSString stringWithFormat:@"[scene] %@: quiet again, window brought back to the foreground (%d)", bundleCopy, ok]);
        });
    }
    return yielding;
}
// A settings update that would send a window's app to the background becomes one that keeps it in the foreground (see the notes at the other hook).
static id DMKeepWindowedSettings(id scene, id settings, id context, NSString *path) {
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || DMSettingsForeground(settings) || !DMScreenOnAndUnlocked()) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed) return settings;
    BOOL guard = [windowed isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil;
    if (guard) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    BOOL currentFg = current ? DMSettingsForeground(current) : YES;
    if (!context && !currentFg && !MSBDShouldVetoWindowBackground(0, 0, 0, 1, 0, 1, 0, 1, 1)) return settings;
    UIView *stage = DMStageForBundle(windowed);
    BOOL stageLive = !stage || DMStageIsLiveWindow(stage);
    BOOL stageMin = stage && DMStageMinimized(stage);   // (a minimized window's app goes to the background like any app: its notifications show as banners)
    if (!stageLive || stageMin) return settings;
    BOOL alive = DMSceneAlive(scene);
    if (!alive) { DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ is ending (invalid or its app is not running): not kept", windowed, DMShortSceneID(scene)]); return settings; }
    BOOL isWin = DMSceneIsStageScene(scene, windowed);
    if (!isWin) { DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ is not the window's scene, may go to the background", windowed, DMShortSceneID(scene)]); return settings; }
    if (!MSBDShouldVetoWindowBackground(context != nil, currentFg, 0, 1, 0, stageLive, stageMin, alive, isWin)) return settings;
    if (DMKeepFgShouldYield(scene, sid, windowed)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
    NSMutableString *trace = [NSMutableString string];
    if (DMTestFlag("/tmp/macstatusbar-debug")) { NSArray *st = [NSThread callStackSymbols]; for (NSUInteger i = 1; i < st.count && i < 10; i++) [trace appendFormat:@"\n      %@", st[i]]; }
    DMLog([NSString stringWithFormat:@"[scene] %@ is a window: kept in the foreground (%@, scene %@)%@", windowed, path, DMShortSceneID(scene), trace]);
    return copy;
}
// The on-screen keyboard is drawn by the app for ITS interface orientation, so a window's app scene must agree with what the keyboard host is set up for.
//  - iPadOS 16: a window's scene is "portrait" (orientation 1, the frame in landscape dimensions) when Aerial opens it fresh; the keyboard picture is then upright
//    and laid out for a portrait screen, which the keyboard fix knows how to place. An app that was full screen in landscape before it became a window keeps
//    the landscape orientation (3 or 4, frame dimensions swapped): its keyboard picture is laid out for the landscape screen and turned inside its canvas, and
//    it came up sideways or not at all. So on iPadOS 16 a window's scene is always kept at orientation 1.
//  - iPadOS 15: Aerial turns the keyboard host by the scene's orientation (portrait canvas, turned for landscape). That is right while the scene and the
//    screen agree, but a window's scene keeps the orientation it was opened in when the iPad is turned, so its keyboard picture no longer fits (it zoomed
//    out of bounds or disappeared). So on iPadOS 15 a window's scene is put back in line with the screen (portrait or landscape) whenever they differ.
//  - iPadOS 15, a half turn (landscape 3 <-> 4): the screen keeps its shape, so the scene used to keep its old side -- the app then drew for the
//    other landscape and Aerial turned its keyboard host the wrong way round, and the render server's pictures of such a window took seconds
//    (F5, M1 7 Oct: 1-3.5 s per window after 4 -> 3). Its scene follows the screen to the exact side now (DMLandscapeSide: SpringBoard's active
//    interface orientation first -- statusBarOrientation follows the front scene, which may be this very window). Portrait half turns unchanged.
static long DMWantedSceneOrientation(long current) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) return 1;
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL screenLandscape = screen.width > screen.height, sceneLandscape = current == 3 || current == 4;
    if (current != 1 && !sceneLandscape) return current;   // (an unknown value is left alone)
    if (screenLandscape && sceneLandscape && !DMTestFlag("/tmp/msw-nohalfturn")) { long side = DMLandscapeSide(); return side == 3 || side == 4 ? side : current; }   // (the half turn; the flag: the old way, a debug comparison)
    if (screenLandscape == sceneLandscape) return current;
    if (!screenLandscape) return 1;
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    if (o != 3 && o != 4) { long l = DMLandscapeSide(); o = l ? l : gLastConfidentLandscapeOrientation; }   // (see DMLandscapeSide)
    return o;
}
// The half turn and what the app supports (1.4 logic test I-7): the side above was given without asking the app. Windowed iPad apps support all
// four orientations (iPad multitasking requires it), but an app that sets UIRequiresFullScreen can be a window too (DMAppNeedsFullScreen keeps only
// fixed-axis games full screen) and may support one landscape side only. Its scene's client settings say what it supports right now (the mask
// its root view controller reports, as SpringBoard reads it for a full-screen app): a side it does not support is not forced on it -- it keeps
// its own, as iPadOS keeps a full-screen app in an orientation it supports. 90-degree turns are unchanged (the scene's shape follows the screen).
static NSString *DMBundleOfSceneID(id scene);   // (defined with the scene identifiers further down)
// The orientations an app declares in its Info.plist (UISupportedInterfaceOrientations~ipad, else the plain key), as a UIInterfaceOrientationMask
// (bit 1 << orientation); 0 = none declared or not readable (not cached then). Cached per app.
static unsigned long DMAppDeclaredOrientations(NSString *bundleID) {
    if (!bundleID.length) return 0;
    static NSMutableDictionary<NSString *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSNumber *known = cache[bundleID];
    if (known) return known.unsignedLongValue;
    NSURL *url = nil; @try { url = [DMProxyForBundle(bundleID) valueForKey:@"bundleURL"]; } @catch (id e) {}
    NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    id o = info[@"UISupportedInterfaceOrientations~ipad"] ?: info[@"UISupportedInterfaceOrientations"];
    unsigned long mask = 0;
    if ([o isKindOfClass:[NSArray class]]) for (id x in o) {
        if (![x isKindOfClass:[NSString class]]) continue;
        if ([x isEqualToString:@"UIInterfaceOrientationPortrait"]) mask |= 1UL << 1;
        else if ([x isEqualToString:@"UIInterfaceOrientationPortraitUpsideDown"]) mask |= 1UL << 2;
        else if ([x isEqualToString:@"UIInterfaceOrientationLandscapeRight"]) mask |= 1UL << 3;
        else if ([x isEqualToString:@"UIInterfaceOrientationLandscapeLeft"]) mask |= 1UL << 4;
    }
    if (mask) cache[bundleID] = @(mask);
    return mask;
}
static unsigned long DMSceneSupportedOrientations(id scene) {   // (UIInterfaceOrientationMask: bit 1 << orientation; 0 = not known)
    if (!scene) return 0;
    id cl = nil;
    @try { if ([scene respondsToSelector:NSSelectorFromString(@"clientSettings")]) cl = ((id (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"clientSettings")); } @catch (id e) { cl = nil; }
    SEL sup = NSSelectorFromString(@"supportedInterfaceOrientations");
    unsigned long mask = [cl respondsToSelector:sup] ? ((unsigned long (*)(id, SEL))objc_msgSend)(cl, sup) : 0;
    // (iPadOS 15.6.1 leaves that mask at 0 in every window's scene -- read on the M1, 9 Oct (sceneorient: Clock, Settings, Stocks, Tips) -- so the
    //  app's own declaration is asked then: the orientations it lists in its Info.plist, which iPadOS keeps a full-screen app within)
    if (!(mask & 0x1E)) mask = DMAppDeclaredOrientations(DMBundleOfSceneID(scene));
#if DEBUG
    {   // (test: /tmp/msb-fakemask holding "<bundle id> <mask>" -- that app's scene reports that mask; e.g. 10 = portrait + landscape 3 only)
        NSArray *f = [[[NSString stringWithContentsOfFile:@"/tmp/msb-fakemask" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@" "];
        NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
        if (f.count == 2 && [sid isKindOfClass:[NSString class]] && [sid containsString:f[0]]) mask = (unsigned long)[f[1] longLongValue];
    }
#endif
    return mask & 0x1E;   // (the four orientations only)
}
static long DMWantedSceneOrientationOf(id scene, long current) {
    long want = DMWantedSceneOrientation(current);
    if (want == current || !(current == 3 || current == 4) || !(want == 3 || want == 4)) return want;   // (only the half turn is asked about)
    unsigned long mask = DMSceneSupportedOrientations(scene);
    if (mask && !(mask & (1UL << want))) {
        static NSMutableDictionary<NSString *, NSNumber *> *told; if (!told) told = [NSMutableDictionary dictionary];
        NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
        NSString *key = [NSString stringWithFormat:@"%@|%ld", sid, want];
        if (CACurrentMediaTime() - told[key].doubleValue > 30.0) { told[key] = @(CACurrentMediaTime()); DMLog([NSString stringWithFormat:@"[scene] %@: the screen is at %ld, which its app does not support (orientations mask %lu): the scene keeps %ld", DMBundleOfSceneID(scene) ?: DMShortSceneID(scene), want, mask, current]); }
        return current;
    }
    return want;
}
long DMWantedSceneOrientationForBundle(NSString *bundleID, long current) { return DMWantedSceneOrientationOf(bundleID.length ? DMSceneForBundle(bundleID) : nil, current); }   // (Zetsu's record of the app's orientation, DMZetsuSyncAppOrientation above: as its scene gets it)
static id DMPortraitWindowSettings(id scene, id settings) {
    SEL orientationSel = NSSelectorFromString(@"interfaceOrientation"), setOrientation = NSSelectorFromString(@"setInterfaceOrientation:"), frameSel = NSSelectorFromString(@"frame"), setFrame = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:orientationSel] || ![settings respondsToSelector:frameSel]) return settings;
    long so = ((long (*)(id, SEL))objc_msgSend)(settings, orientationSel);
    long want = DMWantedSceneOrientationOf(scene, so);   // (I-7: a half turn only to a side the app supports)
    if (want == so) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    UIView *stage = nil;   // (every window, also one away on another Mac Switcher desktop: it comes back at the screen's side, F5)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; stage = st; break; } }
    if (!windowed || ([windowed isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil)) return settings;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:setOrientation] || ![copy respondsToSelector:setFrame]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    {   // (a frame that is the whole canvas belongs to a full-screen app or to a reset, not to the window: not touched)
        CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
        BOOL canvas = fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
        if (canvas) return settings;
    }
    BOOL wasLandscape = so == 3 || so == 4, willLandscape = want == 3 || want == 4;
    ((void (*)(id, SEL, long))objc_msgSend)(copy, setOrientation, want);
    if (wasLandscape != willLandscape) ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrame, CGRectMake(f.origin.x, f.origin.y, f.size.height, f.size.width));   // (landscape scenes hold their frame with width and height swapped)
    DMLog([NSString stringWithFormat:@"[scene] %@ is a window: orientation %ld -> %ld, frame %@ -> %@", windowed, so, want, NSStringFromCGRect(f), NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(copy, frameSel))]);
    return copy;
}
// Safety net (iPad 2, iOS 16, 2026-09-24): when an Aerial 5.0 window collapsed to nothing (its transform became all zeros), Aerial sized the app's scene
// to the collapsed window; SpringBoard's next restart then reconnected to the still-running app, tried to snapshot a scene of size ~0 and hit an
// assertion (-[XBApplicationSnapshot setReferenceSize:]) -- a crash loop into Safe Mode until the apps were killed. So an app scene never gets a
// frame smaller than 50 pt either way: the last sane frame it had is kept instead.
static int gSceneStackLogs = 0;
static int gSceneCreateLogs = 0;   // debug: log who creates the next n FrontBoard scenes (scenecreate_<n>)   // debug: log the caller of the next n scene updates
#if DEBUG
static int gSwitcherStackLogs = 0;   // debug: log the caller of the next n switcher transition events (swstack_<n>)
#endif
static NSMutableDictionary<NSString *, NSValue *> *gSaneSceneFrames;
static id DMSaneSceneSettings(id scene, id settings) {
    SEL frameSel = NSSelectorFromString(@"frame"), setFrameSel = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:frameSel]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    if (!gSaneSceneFrames) gSaneSceneFrames = [NSMutableDictionary dictionary];
    if (f.size.width >= 50.0 && f.size.height >= 50.0 && isfinite(f.size.width) && isfinite(f.size.height)) { gSaneSceneFrames[sid] = [NSValue valueWithCGRect:f]; return settings; }
    NSValue *good = gSaneSceneFrames[sid];
    if (!good) return settings;
    // iPadOS 17+ (untested versions; a tester on 18.7.2 crashed with Split View & Slide Over or Stage Manager on): there iPadOS itself sends tiny or
    // empty frames on purpose, so only the scenes of apps in one of OUR windows are corrected (15/16: as before).
    if (DMNewOS()) {
        BOOL ours = NO;   // (matched like the other helpers: a second window's scene ends in a UUID, not "-default")
        for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { ours = YES; break; } }
        if (!ours) return settings;
    }
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setFrameSel]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrameSel, good.CGRectValue);
    DMLog([NSString stringWithFormat:@"[scene] %@: a frame of %@ (window collapsed?) replaced by its last sane frame %@", [sid substringFromIndex:8], NSStringFromCGRect(f), NSStringFromCGRect(good.CGRectValue)]);
    return copy;
}
// Zetsu shows every app as its full-screen picture scaled into the window (per axis: a tiled, narrow window squashed the app to half its width).
// "Flex": the app is laid out at the window's own content size instead, like Aerial does, and shown 1:1. Zetsu keeps sending the app a full-screen
// frame; while a window is flexed those updates carry the window's content frame instead (gZetsuFlexFrames, bundle -> on-screen content rect).
static void DMZetsuFixBeforeCommit(NSString *bundle);
static id DMZetsuFlexSettings(id scene, id settings) {
    if (!gZetsuFlexFrames.count || ![settings respondsToSelector:NSSelectorFromString(@"frame")]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSValue *want = nil;
    for (NSString *b in gZetsuFlexFrames) if ([sid containsString:b]) { want = gZetsuFlexFrames[b]; break; }
    if (!want) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")), w = want.CGRectValue;
    // iPadOS 15 (M1, Phase 2b): a scene in a landscape orientation (3/4) holds its frame with width and height swapped (see DMPortraitWindowSettings);
    // the window's content rect handed over unswapped made the app lay itself out 643 x 932 in a 932 x 643 landscape window -- a narrow portrait
    // layout with Zetsu's khaki background filling the rest. (iPadOS 16 keeps windowed scenes at orientation 1, so nothing changes there.)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 && [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")]) {
        long so = ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation"));
        if (so == 3 || so == 4) w.size = CGSizeMake(w.size.height, w.size.width);
    }
    if (CGRectEqualToRect(f, w)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setFrame:")]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, NSSelectorFromString(@"setFrame:"), w);
    {   // a full-screen frame (either way round) is Zetsu re-laying the window out: its content view is re-scaled right after (see DMZetsuFixBeforeCommit)
        CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
        BOOL canvas = fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
        if (canvas) for (NSString *b in gZetsuFlexFrames) if ([sid containsString:b]) { DMZetsuFixBeforeCommit(b); break; }
    }
    if ([copy respondsToSelector:NSSelectorFromString(@"setInterfaceOrientationMode:")]) ((void (*)(id, SEL, long long))objc_msgSend)(copy, NSSelectorFromString(@"setInterfaceOrientationMode:"), 2);
    static int told = 0; if (told++ < 40) DMLog([NSString stringWithFormat:@"[zflex] %@: frame %@ -> the window's content %@", [sid substringFromIndex:8], NSStringFromCGRect(f), NSStringFromCGRect(w)]);
    return copy;
}
// iPad 2 (2026-09-26): in a Zetsu window, Settings kept shrinking with black bars at the sides while scrolling up near the top of a page
// (portrait-size and wide windows alike, "Resize Apps to Fit Windows" on or off). Every touch-down in the window makes Zetsu call
// -[SpringBoard launchApplicationWithIdentifier:suspended:] and then, from a main-queue block, send the app its full-screen frame and put its
// content view back to its own "full-screen picture scaled into the window" layout (bounds 768 x 1024, transform host/screen per axis). The frame
// is corrected in the update itself (above), but the content view's scale landed on the screen until the watcher's next pass put it back (up to a
// few tenths of a second): the app, laid out at the window's size, drawn at half its width (measured: ~20 display frames per scroll). The main
// fix is DMZetsuContentView below (the picture's view does not take Zetsu's scale at all); this is the backstop for everything else in the window
// (its layer hosts, a picture view of another class): when such a full-screen frame is corrected, the window is put right again at the commit
// of that transaction and just before Core Animation commits (a run-loop observer ordered in front of the commit) for the next 0.25 s.
// Kill switch: /tmp/msb-zetsu-noprecommit. Verbose log: /tmp/msb-zflexlog.
static NSMutableSet<NSString *> *gZetsuPreCommitBundles;
static CFTimeInterval gZetsuPreCommitUntil;
static void DMZetsuPreCommitPass(NSString *via) {
    if (!gZetsuPreCommitBundles.count) return;
    BOOL diag = DMTestFlag("/tmp/msb-zflexlog");
    for (NSString *b in [gZetsuPreCommitBundles allObjects]) {
        UIWindow *w = DMZetsuWindowFor(b);
        if (!w || w.hidden || DMStageMinimized(w) || [objc_getAssociatedObject(w, kStageClosingKey) boolValue] || !gZetsuFlexFrames[b]) { [gZetsuPreCommitBundles removeObject:b]; continue; }
        UIView *host = nil; @try { host = [DMZetsuController(w) valueForKey:@"hosts"]; } @catch (id e) {}
        UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
        if (!content) continue;
        CGSize hs = host.bounds.size, cs = content.bounds.size;
        BOOL scaled = !CGAffineTransformIsIdentity(content.transform) || fabs(cs.width - hs.width) > 0.5 || fabs(cs.height - hs.height) > 0.5;
        if (!scaled) continue;
        NSArray *anims = content.layer.animationKeys;
        [UIView performWithoutAnimation:^{ DMZetsuFixScale(w); }];
        if (anims.count) { [content.layer removeAllAnimations]; }
        static CFTimeInterval lastLog = 0; static int burst = 0;
        if (CACurrentMediaTime() - lastLog > 5.0) burst = 0;
        if (burst++ < 2 || diag) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[zflex] %@: Zetsu scaled the window's content again (size %@, animations %lu): put back before it was drawn (%@)", b, NSStringFromCGSize(cs), (unsigned long)anims.count, via]); }
    }
}
static void DMZetsuFixBeforeCommit(NSString *bundle) {
    if (!bundle.length || DMTestFlag("/tmp/msb-zetsu-noprecommit")) return;
    if (!gZetsuPreCommitBundles) gZetsuPreCommitBundles = [NSMutableSet set];
    [gZetsuPreCommitBundles addObject:bundle];
    gZetsuPreCommitUntil = CACurrentMediaTime() + 0.25;
    {   // the transaction this update is part of: Zetsu re-scales the content view right after sending the update, in the same transaction
        static CFTimeInterval handlerAdded = 0;
        if (CACurrentMediaTime() - handlerAdded > 0.002 && [CATransaction respondsToSelector:NSSelectorFromString(@"addCommitHandler:forPhase:")]) {
            handlerAdded = CACurrentMediaTime();
            void (^handler)(void) = ^{ @try { DMZetsuPreCommitPass(@"at the commit"); } @catch (NSException *e) {} };
            @try { ((void (*)(id, SEL, id, int))objc_msgSend)([CATransaction class], NSSelectorFromString(@"addCommitHandler:forPhase:"), handler, 1); }   // 1 = kCATransactionPhasePreCommit
            @catch (NSException *e) {}
        }
    }
    static CFRunLoopObserverRef obs = NULL;
    if (obs) return;
    obs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999000, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) {
        @try { DMZetsuPreCommitPass(@"before the run loop waits"); } @catch (NSException *e) { static int told = 0; if (told++ < 3) DMLog([NSString stringWithFormat:@"[zflex] pre-commit pass: exception %@", e.reason]); }
        if (CACurrentMediaTime() > gZetsuPreCommitUntil || !gZetsuPreCommitBundles.count) {
            [gZetsuPreCommitBundles removeAllObjects];
            CFRunLoopObserverInvalidate(o); CFRelease(obs); obs = NULL;
        }
    });
    if (obs) CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
}
// iPad 2 crash (2026-09-24 21:12, Safe Mode; the same signature as the earlier Zetsu + Reminders one): EXC_BREAKPOINT in -[FBSceneMonitor dealloc]
// from an autorelease-pool pop, right at an unlock. While locked, SpringBoard sent a Zetsu window's app (Clock) to the background (with a transition
// context) and something brought it straight back to the foreground (no context: Zetsu keeping its windows alive -- none of our own paths, which all
// wait for an unlock or pass a context), about 5 times a second for as long as the Lock Screen was up; a scene monitor torn down in the middle of
// that fight at the unlock tripped FrontBoard's assert. While the screen is locked or off, such a context-less "back to the foreground" for a Zetsu
// window is turned into "stay in the background" -- SpringBoard's own decision stands, nothing fights -- and after the unlock our wake-up (with a
// context) brings every window back as before.
static id DMZetsuHoldBackWhileLocked(id scene, id settings, id context) {
    if (context || DMActiveEngine() != DMEngineZetsu || DMScreenOnAndUnlocked()) return settings;
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || !DMSettingsForeground(settings)) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    if (!current || DMSettingsForeground(current)) return settings;   // (only a scene SpringBoard has already put in the background)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    BOOL windowed = NO;   // (every desktop's windows: one on another desktop is held back too -- Mac Switcher, kMSWAwayKey)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = YES; break; } }
    if (!windowed) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), NO);
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 5.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[zetsu] %@: kept in the background while locked (something asked for the foreground)", [sid substringFromIndex:8]]); }
    return copy;
}
// Once SpringBoard has sent a windowed app's scene to the background, a context-less "back to the foreground" (something other than SpringBoard's own
// layout, e.g. an engine keeping its windows alive) must not undo it for a scene that is ending or is not the one the window shows -- that fight is
// what tripped FrontBoard's assert in -[FBSceneMonitor dealloc] (iPad 2, WhatsApp in a Zetsu window, 2026-09-25 01:30). The window's own live scene
// may come back as before. (The locked-screen case above holds every Zetsu window back; this is the unlocked, general rule.)
static id DMHoldBackUnwantedForeground(id scene, id settings, id context) {
    if (context || ![settings respondsToSelector:NSSelectorFromString(@"isForeground")] || !DMSettingsForeground(settings)) return settings;
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    if (!current || DMSettingsForeground(current)) return settings;   // (only a scene SpringBoard has already put in the background)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;   // (every desktop's windows: an ending scene of a window on another desktop must not come back either)
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed) return settings;
    BOOL alive = DMSceneAlive(scene);
    BOOL isWin = alive ? DMSceneIsStageScene(scene, windowed) : NO;
    if (!MSBDShouldHoldBackWindowForeground(0, 0, 1, 1, alive, isWin)) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), NO);
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 2.0) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ stays in the background (%@; something asked for the foreground)", windowed, DMShortSceneID(scene), alive ? @"not the window's scene" : @"ending"]); }
    return copy;
}
// When the veto below keeps a window's scene in the foreground, SpringBoard's update (and the few that follow it) carry the FULL-SCREEN frame of an
// app that is not in its layout. Only "foreground" was changed, so that frame reached the app: a cold-launching app laid itself out for the whole
// screen and a moment later for its window. For a narrow (tiled) window that is a jump from the regular to the compact width, and Music's split view
// threw in the middle of it (M1, Aerial 5.0, 2026-09-26: SIGABRT in -[UINavigationController _setViewControllers:...] 5/5 as a second window).
// So when the veto keeps a window foreground, the window's own frame and orientation are kept too, for that update and for full-screen frames arriving
// for the same scene within the next second. Aerial windows only (Zetsu's and MilkyWay4's scenes are full-screen sized by design); never while the
// window is closing, minimized or going full screen (the full-frame guard); no updates are sent from here, only the one passing through is edited.
// Kill switch: /tmp/msb-novetoframe.
static NSMutableDictionary<NSString *, NSDictionary *> *gVetoFrameHolds;   // scene id -> {frame, orientation, until, bundle}
static BOOL DMSceneFrameIsCanvas(CGRect f) {   // the whole screen, either way round (a full-screen app's frame, not a window's)
    CGSize sc = [UIScreen mainScreen].bounds.size; CGFloat lo = MIN(sc.width, sc.height), hi = MAX(sc.width, sc.height);
    return fabs(f.origin.x) < 0.5 && fabs(f.origin.y) < 0.5 && ((fabs(f.size.width - lo) < 0.5 && fabs(f.size.height - hi) < 0.5) || (fabs(f.size.width - hi) < 0.5 && fabs(f.size.height - lo) < 0.5));
}
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
// iOS gives an app its scene's frame in the display's own (portrait) space, its size turned to the scene's orientation, and the app works out where
// its window is on the screen from it: a full-screen landscape app {{0, 0}, {834, 1194}}; 18.5's own right half in landscape (3) has the window's
// x as the frame's y (MenuBarSize.h). Aerial 5 on iPadOS 15 -- and our code, in its terms -- give a window's scene the window's place on the SCREEN
// with the turned size ({{0, 422}, {339.8, 1194}} for a Bottom Half window on the M1), and the app read that place the iOS way: Settings at Bottom
// Half had its window at x 422, reaching 422 pt past the screen's right edge, and kept its scroll indicators inside what it took for the screen --
// in the middle of the window; 54 pt in from its right edge after Fill Screen (KT, 1 Nov). So a window's frame goes to its app turned into the
// display's space, as the last step before it is sent, exactly once: in the updateSettings hook with a completion -- FrontBoard's other one goes
// through it, and turning it in both turned it twice -- and in DMSetSceneFrame only for its sends past our hooks (its two-argument send reaches that
// hook too: turned there as well, the pass-on's frame reached the app turned twice, the 1.7.7 code review's S1). One already sent is not turned
// again: an update carrying the frame the scene has (SpringBoard's own) goes through as it is. Our code keeps the screen's terms: a frame read back
// from the scene is turned back first (DMWindowFrameOnScreen), or compared turned (DMSceneHasWindowFrame).
static BOOL DMWindowFrameTurns(id scene, CGRect f, long o) {
    if ((o != 3 && o != 4) || DMActiveEngine() != DMEngineAerial || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion != 15) return NO;
    if (!(f.size.width >= 50.0) || !(f.size.height >= 50.0) || DMSceneFrameIsCanvas(f)) return NO;   // (a window's frame only)
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    return stage && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue];
}
static CGRect DMWindowFrameForApp(CGRect f, long o) {   // the screen's terms -> the display's (landscape 3 and 4: DisplayTurn.h)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    return MSBDFrameForApp(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
}
static CGRect DMWindowFrameOnScreen(CGRect f, long o) {   // the display's terms -> the screen's (DMWindowFrameForApp turned back)
    CGSize sc = [UIScreen mainScreen].bounds.size;
    return MSBDFrameOnScreen(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
}
static id DMWindowSettingsForApp(id scene, id settings) {
    SEL fs = NSSelectorFromString(@"frame"), os = NSSelectorFromString(@"interfaceOrientation"), setF = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:fs] || ![settings respondsToSelector:os]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    if (!DMWindowFrameTurns(scene, f, o)) return settings;
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], fs); } @catch (id e) {}
    if (CGRectEqualToRect(cur, f)) return settings;   // (the frame the scene has: sent already, in the display's terms)
    CGRect d = DMWindowFrameForApp(f, o);
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (CGRectEqualToRect(d, f) || ![copy respondsToSelector:setF]) return settings;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setF, d);
    DM_FEATURE_MARK("window-scene-frame-display-space");
#if DEBUG
    static CFTimeInterval lastLog = 0;
    if (DMTestFlag("/tmp/macstatusbar-debug") && CACurrentMediaTime() - lastLog > 0.3) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[sceneframe] %@: window frame %@ on the screen sent as %@ in the display's space (orientation %ld)", DMBundleOfSceneID(scene), NSStringFromCGRect(f), NSStringFromCGRect(d), o]); }
#endif
    return copy;
}
// The window engine's own terms (1.8.9.4; DisplayTurn.h has the rule and where it comes from). Aerial works a window's frame out against
// SpringBoard's key window. With a full-screen app in front that is the App Switcher's window, in the display's space, and the frame comes with
// its place in the display's terms and its size not turned: a 643 x 931 interface for a 931 x 643 window until Aerial's next layout pass, in
// which Photos and Music aborted (iPadOS 15.6.1, Aerial 5.1, a window opened over a full-screen app, every time). Such a frame is put in the
// screen's terms where the engine's updates come in, the two-argument hook, before anything reads it: so it is kept as the last sane frame,
// passed on to the scene its window shows and turned for its app like every other frame of the window, once, at the end. Not a frame the scene
// already has (SpringBoard's own resend), and never our own sends: they go past that hook, in the screen's terms by construction.
// Kill switch (debug builds): /tmp/msb-noengineterms.
static id DMWindowSettingsInScreenTerms(id scene, id settings) {
    SEL fs = NSSelectorFromString(@"frame"), os = NSSelectorFromString(@"interfaceOrientation"), setF = NSSelectorFromString(@"setFrame:");
    if (![settings respondsToSelector:fs] || ![settings respondsToSelector:os]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    if (!DMWindowFrameTurns(scene, f, o) || DMTestFlag("/tmp/msb-noengineterms")) return settings;   // (iPadOS 15, Aerial, a landscape scene, a live window's frame)
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || !MSBDWindowFrameInDisplayTerms(f, o, stage.bounds.size)) return settings;
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([scene valueForKey:@"settings"], fs); } @catch (id e) {}
    if (CGRectEqualToRect(cur, f)) return settings;   // (the frame the scene has: nothing new for its app)
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setF]) return settings;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGRect s = MSBDWindowFrameFromDisplayTerms(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setF, s);
    DM_FEATURE_MARK("window-scene-frame-engine-terms");
    DMLog([NSString stringWithFormat:@"[sceneframe] %@: the engine's frame %@ is in the display's terms (window %@ on the screen, orientation %ld): %@ in the screen's", bundle, NSStringFromCGRect(f), NSStringFromCGSize(stage.bounds.size), o, NSStringFromCGRect(s)]);
    return copy;
}
// A scene has the window frame f (the screen's terms) as it was sent: as it is, or turned into the display's space where a window's frame turns
// (DMWindowSettingsForApp) -- the frame read back from the scene is the one its app got.
static BOOL DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o) {
    return CGRectEqualToRect(has, f) || (DMWindowFrameTurns(scene, f, o) && CGRectEqualToRect(has, DMWindowFrameForApp(f, o)));
}
static BOOL DMVetoFrameHoldAllowed(NSString *bundle) {
    if (!bundle.length || DMActiveEngine() != DMEngineAerial || DMTestFlag("/tmp/msb-novetoframe")) return NO;
    if ([bundle isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil) return NO;
    UIView *stage = DMStageForBundle(bundle);
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || DMStageMinimized(stage)) return NO;
    return YES;
}
// Called by the veto: works out the window's frame for the scene and starts the one-second hold.
static void DMVetoFrameHoldStart(id scene, NSString *sid, NSString *bundle, id current, id incoming) {
    SEL frameSel = NSSelectorFromString(@"frame"), oriSel = NSSelectorFromString(@"interfaceOrientation");
    if (!sid.length || !DMVetoFrameHoldAllowed(bundle) || ![incoming respondsToSelector:frameSel] || ![incoming respondsToSelector:oriSel]) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[vetoframe] %@: no hold (engine %d, stage %d, allowed %d)", bundle, (int)DMActiveEngine(), DMStageForBundle(bundle) != nil, DMVetoFrameHoldAllowed(bundle)]);
        return;
    }
    CGRect f = CGRectNull; long o = 0; NSString *source = nil;
    if ([current respondsToSelector:frameSel] && [current respondsToSelector:oriSel]) {   // what the app has now, if that is the window's frame
        CGRect cf = ((CGRect (*)(id, SEL))objc_msgSend)(current, frameSel);
        if (!DMSceneFrameIsCanvas(cf) && cf.size.width >= 50.0 && cf.size.height >= 50.0 && isfinite(cf.size.width) && isfinite(cf.size.height)) {
            f = cf; o = ((long (*)(id, SEL))objc_msgSend)(current, oriSel); source = @"the scene's current frame";
            if (DMWindowFrameTurns(scene, f, o)) f = DMWindowFrameOnScreen(f, o);   // (as it was sent: in the display's space -- back in the screen's terms)
        }
    }
    if (!source) {   // else the window's content area on the screen, in the scene's terms (iPadOS 15 landscape scenes hold width and height swapped)
        UIView *st = DMStageForBundle(bundle), *in = DMStageInnerView(st);
        CGRect r = CGRectNull;
        // Where we placed the window, when we have: a window still zooming open from its Dock icon is on the screen at the icon's corner
        // (2026-09-26, M1: Twitter's scene was held at {1110, 806}, the window opened in the bottom-right corner and distorted)
        NSValue *intent = st ? objc_getAssociatedObject(st, kStageIntentKey) : nil;
        if (intent && st.window && st.superview) {
            CGRect sf = [st.superview convertRect:intent.CGRectValue toView:nil];
            r = gAerialFlavor == 5 ? CGRectMake(sf.origin.x + 6.0, sf.origin.y + 24.0, MAX(0, sf.size.width - 12.0), MAX(0, sf.size.height - 25.0))
                                   : CGRectMake(sf.origin.x, sf.origin.y + 24.0, sf.size.width, MAX(0, sf.size.height - 24.0));
        }
        else if (in.window) r = [in convertRect:in.bounds toView:nil];
        else if (st.window) {   // (a cold launch has no layer host yet: the app area worked out from the window; 5.0 puts it 6 pt in from the sides and 24 pt below the top, 1 pt above the bottom, as its own scene frames show)
            CGRect sf = [st convertRect:st.bounds toView:nil];
            r = gAerialFlavor == 5 ? CGRectMake(sf.origin.x + 6.0, sf.origin.y + 24.0, MAX(0, sf.size.width - 12.0), MAX(0, sf.size.height - 25.0))
                                   : CGRectMake(sf.origin.x, sf.origin.y + 24.0, sf.size.width, MAX(0, sf.size.height - 24.0));   // (24 = kStageBarHeight, defined further down)
        }
        if (CGRectIsNull(r) || r.size.width < 50.0 || r.size.height < 50.0 || !isfinite(r.size.width) || !isfinite(r.size.height)) {
            DMLog([NSString stringWithFormat:@"[vetoframe] %@: no window frame to keep (content view %d, on screen %@)", bundle, in != nil, NSStringFromCGRect(r)]);
            return;
        }
        o = ((long (*)(id, SEL))objc_msgSend)(incoming, oriSel);
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) o = 1;   // (iPadOS 16 keeps window scenes at 1, frame as on the screen: see DMPortraitWindowSettings)
        else if (o == 3 || o == 4) r.size = CGSizeMake(r.size.height, r.size.width);
        f = r; source = intent ? @"where the window was placed" : @"the window on the screen";
    }
    if (!gVetoFrameHolds) gVetoFrameHolds = [NSMutableDictionary dictionary];
    gVetoFrameHolds[sid] = @{ @"frame": [NSValue valueWithCGRect:f], @"orientation": @(o), @"until": @(CACurrentMediaTime() + 1.0), @"bundle": [bundle copy] };
    DMLog([NSString stringWithFormat:@"[vetoframe] %@: kept in the foreground, so its window frame %@ (orientation %ld, from %@) is kept for 1 s", bundle, NSStringFromCGRect(f), o, source]);
}
// For every update: a full-screen frame for a scene under a hold becomes the window's frame.
static id DMVetoFrameHoldApply(id scene, id settings, NSString *sid) {
    if (!gVetoFrameHolds.count || !sid.length) return settings;
    NSDictionary *hold = gVetoFrameHolds[sid];
    if (!hold) return settings;
    if (CACurrentMediaTime() > [hold[@"until"] doubleValue] || !DMVetoFrameHoldAllowed(hold[@"bundle"])) { [gVetoFrameHolds removeObjectForKey:sid]; return settings; }
    SEL frameSel = NSSelectorFromString(@"frame"), setFrame = NSSelectorFromString(@"setFrame:"), setOri = NSSelectorFromString(@"setInterfaceOrientation:");
    if (![settings respondsToSelector:frameSel]) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, frameSel);
    if (!DMSceneFrameIsCanvas(f)) return settings;   // (a window-sized frame -- Aerial's own -- goes through as it is)
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    if (![copy respondsToSelector:setFrame] || ![copy respondsToSelector:setOri]) return settings;
    CGRect want = [hold[@"frame"] CGRectValue];
    ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, setFrame, want);
    ((void (*)(id, SEL, long))objc_msgSend)(copy, setOri, [hold[@"orientation"] longValue]);
    copy = DMPortraitWindowSettings(scene, copy);   // (iPadOS 15: in line with the screen again if a turn changed it meanwhile)
    static CFTimeInterval lastLog = 0; static int burst = 0;
    if (CACurrentMediaTime() - lastLog > 1.0) burst = 0;
    if (burst++ < 3) DMLog([NSString stringWithFormat:@"[vetoframe] %@: full-screen frame %@ replaced by the window's %@", hold[@"bundle"], NSStringFromCGRect(f), NSStringFromCGRect(want)]);
    lastLog = CACurrentMediaTime();
    return copy;
}
#if DEBUG
// Debug: names the Objective-C method a code address is in (nearest method start in its image; read-only). Used by symbolize_<hex> and the scene
// update storm catcher.
static void DMSymbolize(unsigned long long a) {
    NSString *hex = [NSString stringWithFormat:@"%llx", a];
    Dl_info info; if (!a || !dladdr((void *)a, &info) || !info.dli_fname) { DMLog([NSString stringWithFormat:@"[symbolize] %@: no image", hex]); return; }
    unsigned int n = 0; const char **names = objc_copyClassNamesForImage(info.dli_fname, &n);
    uintptr_t best = 0; NSString *bestName = nil;
    for (unsigned int i = 0; i < n; i++) {
        Class c = objc_getClass(names[i]); if (!c) continue;
        for (int meta = 0; meta < 2; meta++) {
            Class k = meta ? object_getClass((id)c) : c;
            unsigned int mc = 0; Method *ms = class_copyMethodList(k, &mc);
            for (unsigned int j = 0; j < mc; j++) {
                uintptr_t imp = (uintptr_t)method_getImplementation(ms[j]);
                imp &= 0x0000000FFFFFFFFFULL;   // (strip pointer authentication bits)
                if (imp <= (a & 0x0000000FFFFFFFFFULL) && imp > best) { best = imp; bestName = [NSString stringWithFormat:@"%c[%s %s]", meta ? '+' : '-', names[i], sel_getName(method_getName(ms[j]))]; }
            }
            free(ms);
        }
    }
    free(names);
    DMLog([NSString stringWithFormat:@"[symbolize] %@ (%s) = %@ + %lu", hex, strrchr(info.dli_fname, '/') ? strrchr(info.dli_fname, '/') + 1 : info.dli_fname, bestName ?: @"?", (unsigned long)((a & 0x0000000FFFFFFFFFULL) - best)]);
}
#endif
// Scene update storm brake (iPad 2, iOS 16, Aerial 5.0, 27 Sep): a windowed YouTube got ~130 scene updates a second -- every one the same settings,
// with no transition, from SpringBoard's suspend transaction (-[SBSuspendedWorkspaceTransaction _childTransactionDidComplete:]) retrying against
// the window's kept foreground -- until the next respring. The app relaid itself out for each one: video and touches stuttered and the iPad drew
// about twice its normal power (1.7-2.5 A; 70% -> 52% in 12 min). An update without a transition that carries exactly the settings the scene
// already got changes nothing for the app, so past 10 of those within a second the rest are dropped; any real change, or any update with a
// transition, always goes through. iOS 15/16 only (17+ untested). Kill switch: /tmp/msb-nostormbrake.
static NSMutableDictionary<NSString *, id> *gStormLastSettings;
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gStormSameTimes;
static NSMutableDictionary<NSString *, NSNumber *> *gStormDropped;
static BOOL DMStormBrakeDrops(id scene, id settings, id context) {
    if (DMNewOS() || !settings || DMTestFlag("/tmp/msb-nostormbrake")) return NO;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid hasPrefix:@"sceneID:"]) return NO;
    if (!gStormLastSettings) { gStormLastSettings = [NSMutableDictionary dictionary]; gStormSameTimes = [NSMutableDictionary dictionary]; gStormDropped = [NSMutableDictionary dictionary]; }
    id last = gStormLastSettings[sid];
    // (the scene's own current settings too: an update may reach it by another way than this hook -- the completion variant, or an engine's own
    // updater -- so "the same as the last one seen here" alone could drop a real change back to an earlier state)
    id current = nil; @try { current = [scene valueForKey:@"settings"]; } @catch (id e) {}
    BOOL same = !context && last && current && current != settings && [last isEqual:settings] && [current isEqual:settings];
    CFTimeInterval now = CACurrentMediaTime();
    if (!same) {
        id copy = nil; @try { copy = [settings copy]; } @catch (id e) {}
        if (copy) gStormLastSettings[sid] = copy; else [gStormLastSettings removeObjectForKey:sid];
        [gStormSameTimes removeObjectForKey:sid];
        NSInteger dropped = gStormDropped[sid].integerValue;
        if (dropped) { DMLog([NSString stringWithFormat:@"[storm] %@: brake released after %ld identical updates dropped", [sid substringFromIndex:8], (long)dropped]); [gStormDropped removeObjectForKey:sid]; }
        return NO;
    }
    NSMutableArray<NSNumber *> *times = gStormSameTimes[sid]; if (!times) { times = [NSMutableArray array]; gStormSameTimes[sid] = times; }
    [times addObject:@(now)];
    while (times.count && now - times[0].doubleValue > 1.0) [times removeObjectAtIndex:0];
    if (times.count <= 10) return NO;
    NSInteger dropped = gStormDropped[sid].integerValue + 1;
    gStormDropped[sid] = @(dropped);
    if (dropped == 1 || dropped % 1000 == 0) DMLog([NSString stringWithFormat:@"[storm] %@: over 10 identical updates within a second: dropping them (%ld so far)", [sid substringFromIndex:8], (long)dropped]);
    return YES;
}
#if DEBUG
// Debug (iPad 2, 27 Sep: a windowed YouTube got ~130 identical scene updates a second until the next respring, and lagged): when one scene gets more
// than 40 updates within a second, the caller of one of them is named, and the next 3 are traced with what they change (at most once every 10 s).
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gSceneUpdateBursts;
static CFTimeInterval gSceneStormLogged = -100;
static void DMWatchSceneStorm(NSString *sid) {
    if (!sid.length) return;
    if (!gSceneUpdateBursts) gSceneUpdateBursts = [NSMutableDictionary dictionary];
    NSMutableArray<NSNumber *> *times = gSceneUpdateBursts[sid]; if (!times) { times = [NSMutableArray array]; gSceneUpdateBursts[sid] = times; }
    CFTimeInterval now = CACurrentMediaTime();
    [times addObject:@(now)];
    while (times.count && now - times[0].doubleValue > 1.0) [times removeObjectAtIndex:0];
    if (times.count <= 40 || now - gSceneStormLogged < 10.0) return;
    gSceneStormLogged = now;
    DMLog([NSString stringWithFormat:@"[storm] %@: %lu scene updates in the last second; callers:", sid, (unsigned long)times.count]);
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
    dispatch_async(dispatch_get_main_queue(), ^{ for (NSUInteger i = 1; i < ret.count && i < 9; i++) DMSymbolize(ret[i].unsignedLongLongValue); });
    if (gSceneStackLogs < 3) gSceneStackLogs = 3;
}
#endif
// iPadOS 17+ (untested versions): an iPad 7 on 18.2.1 crashed three times at every respring with the Mac status bar (issue #1): our scene hook below
// asked +[SBLockScreenManager sharedInstance] (DMScreenOnAndUnlocked) while SpringBoard was still starting up, or off the main thread where iOS 18
// may deliver scene updates. There, the hook stands aside in both cases and iOS updates the scene on its own (15/16: as before).
static BOOL DMSceneHookStandsAside(void) {
    return DMNewOS() && (![NSThread isMainThread] || DMStarting());
}
// Green: Aerial's own close of the window sends the app's scene to the background (an update without a transition context, about half a second after
// the close) while SpringBoard is already showing that app full screen. The app then drew nothing until our "window went away" step brought it back:
// the full-screen app showed its old window layout beside black for 0.6 s (frame by frame, iPad 2, Aerial 5.0 / 5.1, 24 Oct 2026). After green such
// a request for that app keeps it in the foreground until 1 s after its window has gone (at most 6 s) -- a fixed 2 s was over before Aerial's request
// came on a loaded iPad (2.1 s after the close): the full-screen Settings went to the background and showed black. SpringBoard's own requests (with
// a transition context, a Home press) pass as they are.
static id DMKeepGoingFullForeground(id scene, id settings, id context) {
    if (!gGoingFullBundle.length || CACurrentMediaTime() > gGoingFullUntil || context || !settings || DMSettingsForeground(settings)) return settings;
    if (![settings respondsToSelector:NSSelectorFromString(@"isForeground")]) return settings;
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid containsString:gGoingFullBundle] || !DMScreenOnAndUnlocked()) return settings;
    id copy = [settings mutableCopy];
    if (![copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) return settings;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
    DM_FEATURE_MARK("aerial-green-app-stays-foreground");
    DMLog([NSString stringWithFormat:@"[aerial] %@ is going full screen: a background request without a transition context (its window's close) kept it in the foreground", gGoingFullBundle]);
    return copy;
}
// Aerial 5.x gives a window's frame to a scene of its app that it looks up by the app's bundle ID. An app with several scenes -- Maps has three
// after a respring, the extra ones started by Maps itself -- can get its window's new frame on a scene the window does not show: the window's own
// scene kept its old size and the window showed black below and beside the app (Maps' "black third" after a turn, iPad 2, Aerial 5.0 and 5.1,
// 24 Oct 2026: the portrait tile's 353 x 443 went to scene 253ED59B while the window showed B86633D9EBA7). The frame goes on to the scene the
// window shows (the app's other scenes keep what they were sent).
static void DMPassWindowFrameToShownScene(id scene, id settings) {
    if (DMActiveEngine() != DMEngineAerial || ![settings respondsToSelector:NSSelectorFromString(@"frame")]) return;
    NSString *bundle = DMBundleOfSceneID(scene);
    UIView *stage = bundle.length ? DMStageForBundle(bundle) : nil;
    if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    id shown = DMStageScene(stage, bundle);
    if (!shown || shown == scene || !DMSceneAlive(shown)) return;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
    if (f.size.width < 100.0 || f.size.height < 100.0 || DMSceneFrameIsCanvas(f)) return;   // (a window's frame only)
    CGRect cur = CGRectNull; @try { cur = ((CGRect (*)(id, SEL))objc_msgSend)([shown valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
    long fo = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : 0;
    if (DMSceneHasWindowFrame(shown, cur, f, fo)) return;   // (it has it, as sent)
    if (DMTestFlag("/tmp/msb-nopasson")) return;   // (kill switch)
    {   // (never a loop: at most once a half second per app, and after 8 within 10 s the app's frames are left alone for 30 s)
        static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *times; static NSMutableDictionary<NSString *, NSNumber *> *pausedUntil;
        if (!times) { times = [NSMutableDictionary dictionary]; pausedUntil = [NSMutableDictionary dictionary]; }
        CFTimeInterval now = CACurrentMediaTime();
        if (now < pausedUntil[bundle].doubleValue) return;
        NSMutableArray<NSNumber *> *t = times[bundle]; if (!t) { t = [NSMutableArray array]; times[bundle] = t; }
        while (t.count && now - t[0].doubleValue > 10.0) [t removeObjectAtIndex:0];
        if (t.count && now - t.lastObject.doubleValue < 0.5) return;
        if (t.count >= 8) { pausedUntil[bundle] = @(now + 30.0); [t removeAllObjects]; DMLog([NSString stringWithFormat:@"[scene] %@: frames passed on 8 times within 10 s -- left alone for 30 s", bundle]); return; }
        [t addObject:@(now)];
    }
    DM_FEATURE_MARK("aerial-frame-to-shown-scene");
    static CFTimeInterval lastLog = 0;
    if (CACurrentMediaTime() - lastLog > 1.0) {
        lastLog = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[scene] %@: window frame %@ sent to scene %@, which its window does not show: passed on to scene %@ (was %@)", bundle, NSStringFromCGRect(f), DMShortSceneID(scene), DMShortSceneID(shown), NSStringFromCGRect(cur)]);
    }
    __weak id ws = shown;
    dispatch_async(dispatch_get_main_queue(), ^{   // (not from inside the other scene's update)
        id sc = ws; if (!sc || !DMSceneAlive(sc)) return;
        CGRect now = CGRectNull; @try { now = ((CGRect (*)(id, SEL))objc_msgSend)([sc valueForKey:@"settings"], NSSelectorFromString(@"frame")); } @catch (id e) {}
        if (!DMSceneHasWindowFrame(sc, now, f, fo)) DMSetSceneFrame(sc, f);   // (read back in the display's space where the frame turns: as the check above)
    });
}
%group MSBDWindowCoreMain   // (Wave 2 M07: the FBScene hook, ungrouped until now, in the module's mainhooks group)
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
%hook FBScene
- (void)updateSettings:(id)settings withTransitionContext:(id)context completion:(id)completion {
    if (DMSceneHookStandsAside()) {
        %orig;
        return;
    }
    settings = DMKeepGoingFullForeground(self, settings, context);
    settings = DMHoldBackUnwantedForeground(self, settings, context);
    settings = DMZetsuFlexSettings(self, settings);
    settings = DMSaneSceneSettings(self, settings);
    {   // (the same frame hold as the veto in the method below, when this path keeps a window's scene in the foreground)
        id before = settings;
        settings = DMKeepWindowedSettings(self, settings, context, @"update with completion");
        if (settings != before && DMSettingsForeground(settings) && !DMSettingsForeground(before)) {
            NSString *sid = nil; @try { sid = [self valueForKey:@"identifier"]; } @catch (id e) {}
            id current = nil; @try { current = [self valueForKey:@"settings"]; } @catch (id e) {}
            NSString *windowed = nil;
            for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
            if (windowed) DMVetoFrameHoldStart(self, sid, windowed, current, settings);
        }
    }
    settings = DMPortraitWindowSettings(self, settings);
    { NSString *holdID = nil; if (gVetoFrameHolds.count) { @try { holdID = [self valueForKey:@"identifier"]; } @catch (id e) {} } settings = DMVetoFrameHoldApply(self, settings, holdID); }
    settings = DMBarSizeAerialWindowSettings(self, settings);
    if (gA5PicStages.count) completion = DMA5PicCompletion(self, settings, completion);   // (Aerial 5: a window's corner just let go -- the app's picture is held until it has laid itself out)
    settings = DMWindowSettingsForApp(self, settings);   // (last: a window's frame in the display's space, as its app reads it)
    %orig(settings, context, completion);
}
- (void)updateSettings:(id)settings withTransitionContext:(id)context {
    if (DMSceneHookStandsAside()) {
        %orig;
        return;
    }
    settings = DMKeepGoingFullForeground(self, settings, context);
    if (!gSceneByID) gSceneByID = [NSMutableDictionary dictionary];
    id incomingSettings = settings;   // (debug, scenestack_<n>: what SpringBoard sent, before our changes)
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) { NSString *sid = nil; @try { sid = [self valueForKey:@"identifier"]; } @catch (id e) {} DMWatchSceneStorm(sid); }
#endif
    settings = DMZetsuHoldBackWhileLocked(self, settings, context);
    settings = DMHoldBackUnwantedForeground(self, settings, context);
    settings = DMZetsuFlexSettings(self, settings);
    settings = DMWindowSettingsInScreenTerms(self, settings);   // (the engine's frame made over a full-screen app: in the screen's terms before anything reads it)
    settings = DMSaneSceneSettings(self, settings);
    settings = DMPortraitWindowSettings(self, settings);
    // SpringBoard sends the scenes of apps that are not in its layout to the background when the App Switcher closes or a full-screen app opens. A windowed
    // app is on the screen, so it stays in the foreground (a video keeps playing instead of pausing for a moment). Not while the screen is locked or off,
    // and not for a window that is being closed.
    if (context && [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && !DMSettingsForeground(settings)) {
        NSString *sid = nil; @try { sid = [self valueForKey:@"identifier"]; } @catch (id e) {}
        id current = nil; @try { current = [self valueForKey:@"settings"]; } @catch (id e) {}
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[veto] %@: current foreground %d, screen on and unlocked %d, locking %d", sid, current ? DMSettingsForeground(current) : -1, DMScreenOnAndUnlocked(), CACurrentMediaTime() < gLockingUntil]);
        if (DMTestFlag("/tmp/macstatusbar-debug") && current && !DMSettingsForeground(current)) {
            NSMutableString *trace = [NSMutableString string]; NSArray *st = [NSThread callStackSymbols];
            for (NSUInteger i = 1; i < st.count && i < 16; i++) [trace appendFormat:@"\n      %@", st[i]];
            DMLog([NSString stringWithFormat:@"[veto] the scene was already in the background before this update; called from:%@", trace]);
        }
        // (the scene's own current settings are no help: on SpringBoard's path they already hold the new value when this runs)
        if ([sid hasPrefix:@"sceneID:"] && DMScreenOnAndUnlocked()) {
            NSString *windowed = nil;
            for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
            UIView *stage = windowed ? DMStageForBundle(windowed) : nil;
            BOOL guard = windowed && gFullFrameGuardBundle.length && [windowed isEqualToString:gFullFrameGuardBundle] && CACurrentMediaTime() < gFullFrameGuardUntil;
            BOOL stageLive = !stage || DMStageIsLiveWindow(stage);
            BOOL stageMin = stage && DMStageMinimized(stage);
            BOOL closing = guard || !stageLive || stageMin;   // (minimized or closing: its app may go to the background, see DMSyncMinimizedScenes)
            BOOL alive = windowed && !closing ? DMSceneAlive(self) : NO;
            BOOL isWin = alive ? DMSceneIsStageScene(self, windowed) : NO;
            if (windowed && !closing && (!alive || !isWin)) {   // (an extra or superseded scene of the app, or one that is ending)
                DMLog([NSString stringWithFormat:@"[scene] %@: scene %@ %@: may go to the background", windowed, DMShortSceneID(self), alive ? @"is not the window's scene" : @"is ending"]);
                closing = YES;
            }
            BOOL veto = windowed && MSBDShouldVetoWindowBackground(1, 1, 0, 1, guard, stageLive, stageMin, alive, isWin);
            id copy = veto && !DMKeepFgShouldYield(self, sid, windowed) ? [settings mutableCopy] : nil;
            if ([copy respondsToSelector:NSSelectorFromString(@"setForeground:")]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(copy, NSSelectorFromString(@"setForeground:"), YES);
                settings = copy;
                DMLog([NSString stringWithFormat:@"[scene] %@ is a window: kept in the foreground (SpringBoard tried to send it to the background, scene %@)", windowed, DMShortSceneID(self)]);
                DMVetoFrameHoldStart(self, sid, windowed, current, copy);
            }
        }
    }
    { NSString *holdID = nil; if (gVetoFrameHolds.count) { @try { holdID = [self valueForKey:@"identifier"]; } @catch (id e) {} } settings = DMVetoFrameHoldApply(self, settings, holdID); }
    if (gFullFrameGuardBundle.length && CACurrentMediaTime() < gFullFrameGuardUntil && [settings respondsToSelector:NSSelectorFromString(@"frame")]) {
        NSString *guardID = nil; @try { guardID = [self valueForKey:@"identifier"]; } @catch (id e) {}
        if ([guardID containsString:gFullFrameGuardBundle]) {
            CGSize screen = [UIScreen mainScreen].bounds.size;
            CGRect full = CGRectMake(0, 0, MIN(screen.width, screen.height), MAX(screen.width, screen.height));
            CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
            // (and in the screen's orientation: Aerial's own pushes carry its portrait (1), and the app turned sideways for a moment, see DMSetSceneFrame)
            long o = DMRealInterfaceOrientation();
            SEL getO = NSSelectorFromString(@"interfaceOrientation"), setO = NSSelectorFromString(@"setInterfaceOrientation:");
            BOOL turn = o >= 1 && o <= 4 && [settings respondsToSelector:getO] && ((long long (*)(id, SEL))objc_msgSend)(settings, getO) != o;
            id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
            if ((!CGRectEqualToRect(f, full) || turn) && [copy respondsToSelector:NSSelectorFromString(@"setFrame:")]) {
                ((void (*)(id, SEL, CGRect))objc_msgSend)(copy, NSSelectorFromString(@"setFrame:"), full);
                if (turn && [copy respondsToSelector:setO]) ((void (*)(id, SEL, long long))objc_msgSend)(copy, setO, o);
                settings = copy;
                DMLog([NSString stringWithFormat:@"[scene] guard: %@ update with frame %@%@ turned into the full screen", gFullFrameGuardBundle, NSStringFromCGRect(f), turn ? [NSString stringWithFormat:@" (orientation -> %ld)", o] : @""]);
            }
        }
    }
    settings = DMBarSizeAerialWindowSettings(self, settings);
    DMPassWindowFrameToShownScene(self, settings);   // (Aerial: a window's frame sent to another scene of its app goes to the scene the window shows)
    if (!gSceneUpdateTime) gSceneUpdateTime = [NSMutableDictionary dictionary];
    @try { NSString *sid = [self valueForKey:@"identifier"]; if (sid.length) { { DMWeakScene *box = [DMWeakScene new]; box.scene = self; gSceneByID[sid] = box; } gSceneUpdateTime[sid] = @(CACurrentMediaTime()); } } @catch (id e) {}
    if (DMTestFlag("/tmp/macstatusbar-debug") && [settings respondsToSelector:NSSelectorFromString(@"frame")]) {
        NSString *sid = nil; @try { sid = [self valueForKey:@"identifier"]; } @catch (id e) {}
        if ([sid hasPrefix:@"sceneID:"]) {
            CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
            BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] ? ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground")) : NO;
            long so = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : -1;
            DMLog([NSString stringWithFormat:@"[scene-upd] %@ frame %@ foreground %d orientation %ld %@", [sid substringFromIndex:8], NSStringFromCGRect(f), fg, so, context ? @"(with context)" : @""]);
            if (gSceneStackLogs > 0) {   // debug (trigger scenestack_<n>): who sends these updates
                gSceneStackLogs--;
                NSArray *st = [NSThread callStackSymbols]; NSMutableString *tr = [NSMutableString string];
                for (NSUInteger i = 1; i < st.count && i < 12; i++) [tr appendFormat:@"\n      %@", st[i]];
                DMLog([NSString stringWithFormat:@"[scene-upd] called from:%@", tr]);
                Class diffC = NSClassFromString(@"FBSSceneSettingsDiff"); SEL diffS = NSSelectorFromString(@"diffFromSettings:toSettings:");
                id current = nil; @try { current = [self valueForKey:@"settings"]; } @catch (id e) {}
                if ([diffC respondsToSelector:diffS]) {
                    id d1 = current ? ((id (*)(id, SEL, id, id))objc_msgSend)(diffC, diffS, current, incomingSettings) : nil;
                    id d2 = ((id (*)(id, SEL, id, id))objc_msgSend)(diffC, diffS, incomingSettings, settings);
                    DMLog([NSString stringWithFormat:@"[scene-upd] same object as current %d; current -> sent: %@\n  sent -> after our changes (%@): %@", current == incomingSettings, d1 ? [d1 description] : @"-", settings == incomingSettings ? @"untouched" : @"changed", [d2 description]]);
                }
            }
        }
    }
    static int logged = 0;
    SEL modeSel = NSSelectorFromString(@"interfaceOrientationMode");
    if (logged < 12 && DMTestFlag("/tmp/macstatusbar-debug") && [settings respondsToSelector:modeSel]) {
        long long mode = ((long long (*)(id, SEL))objc_msgSend)(settings, modeSel);
        NSString *scene = @"?"; @try { scene = [self valueForKey:@"identifier"]; } @catch (id e) {}
        NSMutableString *line = [NSMutableString stringWithFormat:@"[mode] %@ arrives with interfaceOrientationMode %lld (%@)", scene, mode, NSStringFromClass([settings class])];
        if (mode == 100 && logged < 3) {
            NSArray *stack = [NSThread callStackSymbols];
            for (NSUInteger i = 1; i < stack.count && i < 14; i++) [line appendFormat:@"\n      %@", stack[i]];
        }
        logged++;
        DMLog(line);
    }
    // MilkyWay leaves a windowed app's scene in "legacy" orientation mode (100), where the app ignores frame changes and keeps its
    // full-screen layout. Stock scenes (and Aerial's) are "alwaysAll" (2), which lets the app lay itself out for any frame. Keep it 2.
    SEL setMode = NSSelectorFromString(@"setInterfaceOrientationMode:");
    if (gFlexResize   // part of the flex-resize recipe (Settings > Mac Status Bar > Window Buttons)
        && [settings respondsToSelector:setMode] && [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientationMode")]
        && ((long long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientationMode")) == 100) {
        ((void (*)(id, SEL, long long))objc_msgSend)(settings, setMode, 2);
        static int fixes = 0; if (fixes++ < 6) DMLog(@"[mode] legacy (100) changed to alwaysAll (2) on a scene update");
    }
    if (DMStormBrakeDrops(self, settings, context)) return;
    if (gA5PicStages.count) {   // (Aerial 5: the size a window gets when its corner is let go goes out with a completion, which tells when the app has laid itself out;
                                //  through the three-argument method, so our hook there checks it like every other update, DMKeepWindowedSettings & co.)
        id done = DMA5PicCompletion(self, settings, nil);
        if (done) { ((void (*)(id, SEL, id, id, id))objc_msgSend)(self, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), settings, context, done); return; }
    }
    %orig;   // (FrontBoard sends it on through the method with a completion: our hook there turns a window's frame, DMWindowSettingsForApp)
}
// Aerial-parity fix: the only FBScene method Aerial itself hooks (confirmed by disassembly — every other Aerial/scene interaction is a
// plain message send, not a hook). A pure getter override, %orig always available as the fallback — same safe shape as every other
// %hook in this file (an existing method the OS already calls, on an object the OS already created, no alloc/init of anything).
// gAccessibilitySceneFrame is written at the single DMSetSceneFrame chokepoint above (windowing AND un-windowing both go through it,
// so a reset-to-full-screen naturally overwrites the entry with the full-screen frame rather than leaving a stale narrow one behind).
- (CGRect)accessibilitySceneFrame {
    CGRect real = %orig;
    @try {
        if (!gAccessibilitySceneFrame) return real;
        NSString *sid = [self valueForKey:@"identifier"];
        NSValue *tracked = sid.length ? gAccessibilitySceneFrame[sid] : nil;
        if (!tracked) return real;
        CGRect want = tracked.CGRectValue;
        if (CGRectEqualToRect(want, real)) return real;
        DMLog([NSString stringWithFormat:@"[scene] accessibilitySceneFrame override for %@: %@ -> %@", sid, NSStringFromCGRect(real), NSStringFromCGRect(want)]);
        return want;
    } @catch (id e) { return real; }
}
%end
%end
static BOOL DMSetSceneFrame(id scene, CGRect frame) {
    @try {
        id settings = [scene valueForKey:@"settings"];
        id mutable = [settings mutableCopy];
        if (![mutable respondsToSelector:NSSelectorFromString(@"setFrame:")]) return NO;
        ((void (*)(id, SEL, CGRect))objc_msgSend)(mutable, NSSelectorFromString(@"setFrame:"), frame);
        // (the full screen given back -- DMResetSceneFrameForBundle: in the screen's own interface orientation. Aerial 5 hosts its windows' scenes in
        //  portrait (1) and turns them itself; handed back with that, the app laid itself out in portrait for half a second and SpringBoard's status bar
        //  window turned with it, our cover in it: a sideways picture during green, iPad 2 in landscape, Aerial 5.0 / 5.1, 24 Oct 2026)
        if (gSceneFullOrientation >= 1 && gSceneFullOrientation <= 4 && [mutable respondsToSelector:NSSelectorFromString(@"setInterfaceOrientation:")])
            ((void (*)(id, SEL, long long))objc_msgSend)(mutable, NSSelectorFromString(@"setInterfaceOrientation:"), gSceneFullOrientation);
        // Aerial's scenes are in interfaceOrientationMode alwaysAll (2); MilkyWay's are "legacy" (100), where the app keeps its full-screen
        // layout and ignores frame changes.
        if ([mutable respondsToSelector:NSSelectorFromString(@"setInterfaceOrientationMode:")])
            ((void (*)(id, SEL, long long))objc_msgSend)(mutable, NSSelectorFromString(@"setInterfaceOrientationMode:"), 2);
        // (a window's frame goes to its app in the display's space, DMWindowSettingsForApp: turned here only for the sends below that go past our
        //  hooks -- FrontBoard's three-argument method. Its two-argument one goes on into the three-argument one, where our hook turns it: turned here
        //  too, a window's frame passed on to the scene its window shows reached the app turned twice, and the pass-on, finding it not as sent, sent
        //  it again and again -- the 1.7.7 code review's S1, M1 15.6.1: {{191, 110}, {643, 931}} came to Maps' scene as {{0, 81}})
        // Aerial's log shows each frame change followed by an update carrying a UIApplicationSceneTransitionContext; give ours one too.
        Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
        id context = ctxClass ? [[ctxClass alloc] init] : nil;
        if (gNextSceneFrameDone) {   // (the caller wants to know when the app has laid itself out for the new frame: FrontBoard calls the update's completion then)
            void (^then)(void) = gNextSceneFrameDone; gNextSceneFrameDone = nil;
            void (^done)(long) = ^(long arg) { dispatch_async(dispatch_get_main_queue(), then); };
            _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), DMWindowSettingsForApp(scene, mutable), context, (id)done);
        } else
#if DEBUG
        if (DMTestFlag("/tmp/msb-scenecompl")) {   // (debug: when FrontBoard calls the update's completion, and when the app's own interface orientation follows)
            CFTimeInterval t0 = CACurrentMediaTime();
            NSString *sidLog = nil; @try { sidLog = [scene valueForKey:@"identifier"]; } @catch (id e) {}
            void (^done)(long) = ^(long arg) { DMLog([NSString stringWithFormat:@"[scenecompl] %@: completion after %.0f ms (arg %ld)", sidLog, (CACurrentMediaTime() - t0) * 1000.0, arg & 0xff]); };
            id withPic = gA5PicStages.count ? DMA5PicCompletion(scene, mutable, done) : (id)done;   // (Aerial 5: a corner just let go -- see DMA5PicCompletion)
            _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), DMWindowSettingsForApp(scene, mutable), context, withPic);
            __weak id ws = scene; __block long lastCO = -99;
            DMBlockLink *rec = [DMBlockLink new];
            rec.block = ^BOOL{
                id sc = ws; if (!sc) return NO;
                id cl = nil; @try { cl = [sc valueForKey:@"clientSettings"]; } @catch (id e) {}
                long co = [cl respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(cl, NSSelectorFromString(@"interfaceOrientation")) : -1;
                if (co != lastCO) { DMLog([NSString stringWithFormat:@"[scenecompl] %@: client orientation %ld at %.0f ms", sidLog, co, (CACurrentMediaTime() - t0) * 1000.0]); lastCO = co; }
                return CACurrentMediaTime() - t0 < 4.0;
            };
            [rec start];
        } else
#endif
        {
            id picDone = gA5PicStages.count ? DMA5PicCompletion(scene, mutable, nil) : nil;   // (Aerial 5: a corner just let go -- see DMA5PicCompletion)
            if (picDone) _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), DMWindowSettingsForApp(scene, mutable), context, picDone);
            else _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), mutable, context);   // (turned in our three-argument hook)
        }
        // Aerial-parity fix (found by disassembling Aerial 3.0 offline): every place it sends a frame through the settings path above,
        // it ALSO, in the same breath, updates a private registry that its own -accessibilitySceneFrame hook (the only FBScene method
        // it hooks at all) reads from and returns instead of the real value when the two differ. This project's settings-path fix
        // alone (interfaceOrientationMode legacy->alwaysAll, above) was confirmed live to resize an app's CONTENT correctly but NOT to
        // update the app's own UIWindow.frame/.traitCollection (confirmed via MacAppBridge's own trait dump: windowScene.coordinateSpace.
        // bounds tracks the window correctly, but window.frame/.traitCollection stayed stuck at the full screen size regardless) — which
        // is exactly what would drive automatic UIKit split-view collapse for an app like Settings. Mirrors Aerial's two-part recipe
        // exactly: same chokepoint (every DMSetSceneFrame call, windowing and un-windowing alike, not just narrow ones), keyed by the
        // scene's own "identifier" property (an exact-match dictionary here, not Aerial's fuzzy containsString: on .description, since
        // this codebase already has a clean, known "sceneID:<bundle>[-suffix]" identifier format to key off directly).
        @try {
            NSString *sid = [scene valueForKey:@"identifier"];
            if (sid.length) {
                if (!gAccessibilitySceneFrame) gAccessibilitySceneFrame = [NSMutableDictionary dictionary];
                gAccessibilitySceneFrame[sid] = [NSValue valueWithCGRect:frame];
            }
        } @catch (id e) {}
        DMLog([NSString stringWithFormat:@"[scene] frame update sent with %@", context ? @"a transition context" : @"no context"]);
        return YES;
    } @catch (id e) { return NO; }
}
// ---- after an unlock: wake every window's app ----
// Locking sends every app to the background; a window's picture then goes black and its app does not come back by itself (Aerial's own
// answer is to minimize all windows on lock and restore them one by one afterwards). Windows stay as they are through a lock instead,
// so once the screen is unlocked each window's scene is brought back to the foreground and re-hosted.
static BOOL DMSetSceneForeground(id scene) {
    if (!DMSceneAlive(scene)) return NO;   // (never pull an ending scene back: see DMSceneAlive)
    @try {
        id settings = [scene valueForKey:@"settings"];
        id mutable = [settings mutableCopy];
        if (![mutable respondsToSelector:NSSelectorFromString(@"setForeground:")]) return NO;
        ((void (*)(id, SEL, BOOL))objc_msgSend)(mutable, NSSelectorFromString(@"setForeground:"), YES);
        Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
        id context = ctxClass ? [[ctxClass alloc] init] : nil;
        _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), mutable, context);
        return YES;
    } @catch (id e) { return NO; }
}
// A window minimized to the Dock: its app is sent to the background like an app you leave (iOS delivers an app's notifications silently to the app
// while it is in the foreground, so a minimized window's app showed no banners), and brought back to the foreground the moment its window comes back.
// Engine-independent (every engine's minimized state, DMStageMinimized); only while the screen is on and unlocked (the lock has its own handling).
static BOOL DMSetSceneBackground(id scene) {
    @try {
        id settings = [scene valueForKey:@"settings"];
        if (!DMSettingsForeground(settings)) return NO;
        id mutable = [settings mutableCopy];
        if (![mutable respondsToSelector:NSSelectorFromString(@"setForeground:")]) return NO;
        ((void (*)(id, SEL, BOOL))objc_msgSend)(mutable, NSSelectorFromString(@"setForeground:"), NO);
        Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
        id context = ctxClass ? [[ctxClass alloc] init] : nil;
        _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), mutable, context);
        return YES;
    } @catch (id e) { return NO; }
}
// (With Aerial 5.0 this does not stick -- Aerial puts its windows' apps back in the foreground at once, even through its own API: seen -- so for the
// banners the notification routing is also told directly, see the UNSApplicationLauncher hook.)
static BOOL DMSetAppForeground(NSString *bundleID, id scene, BOOL fg) { return fg ? DMSetSceneForeground(scene) : DMSetSceneBackground(scene); }
static NSSet<NSString *> *gMinimizedOnlyApps = nil;   // apps whose windows are all minimized and that are not full screen (read off the main thread)
static NSObject *gMinimizedOnlyLock = nil;
static BOOL DMWindowWorkNeeded(void);
static BOOL DMMSWBundleAway(NSString *b) {   // (its window is on another desktop, Mac Switcher: for the log's wording)
    if (!gMSWAwayCount) return NO;
    for (UIView *st in DMAerialStagesAll()) if ([objc_getAssociatedObject(st, kMSWAwayKey) boolValue] && [DMStageBundle(st) isEqualToString:b]) return YES;
    return NO;
}
static void DMSyncMinimizedScenes(void) {
    if (!DMWindowWorkNeeded()) return;
    if (gMSWSwitching) return;   // (Mac Switcher: the slide shows the left desktop's picture; its apps keep their contents until it is over)   // (no window: the snapshot below is already empty and nothing is backgrounded)
    {   // the snapshot for the notification routing (UNSApplicationLauncher hook)
        if (!gMinimizedOnlyLock) gMinimizedOnlyLock = [NSObject new];
        NSMutableDictionary<NSString *, NSNumber *> *allMin = [NSMutableDictionary dictionary];
        for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too: hidden, so their apps go to the background) */ {
            NSString *b = DMStageBundle(st); if (!b.length) continue;
            BOOL m = DMStageMinimized(st) || st.hidden;
            allMin[b] = @((allMin[b] ? allMin[b].boolValue : YES) && m);
        }
        NSString *front = [DMFrontApp() bundleIdentifier];
        NSMutableSet *set = [NSMutableSet set];
        for (NSString *b in allMin) if (allMin[b].boolValue && ![b isEqualToString:front ?: @""]) [set addObject:b];
        @synchronized (gMinimizedOnlyLock) { gMinimizedOnlyApps = [set copy]; }
    }
    static NSMutableSet<NSString *> *backgrounded;
    if (!backgrounded) backgrounded = [NSMutableSet set];
    if (!DMScreenOnAndUnlocked()) return;
    // per app, not per window: an app counts as minimized only when EVERY one of its windows is (an app with one window minimized and another
    // open stays in the foreground -- decided per window, the two flipped it back and forth every tick: seen with MilkyWay4)
    NSMutableDictionary<NSString *, NSNumber *> *allMin = [NSMutableDictionary dictionary];
    for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too: hidden, so their apps go to the background) */ {
        NSString *b = DMStageBundle(st);
        if (!b.length || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        // (a new Zetsu window is kept hidden by Zetsu while its app starts: that is not a minimize -- it sent every starting app to the background
        // and back ~0.5 s later, iPad 2, 2026-09-25. Only in its first 6 s, not collapsed and not hidden by us; the 6 s rescue in DMWatchZetsu
        // takes over after that.)
        NSNumber *adoptedAt = DMIsZetsuWindow(st) ? objc_getAssociatedObject(st, kZetsuAdoptTimeKey) : nil;
        BOOL starting = st.hidden && !DMStageMinimized(st) && ![objc_getAssociatedObject(st, kStageHiddenKey) boolValue]
                        && ![objc_getAssociatedObject(st, kMSWAwayKey) boolValue]   /* (one of another Mac Switcher desktop: hidden by us) */
                        && (!adoptedAt || CACurrentMediaTime() - adoptedAt.doubleValue < 6.0) && DMIsZetsuWindow(st) && !gWindowsHiddenForLibrary;
        allMin[b] = @((allMin[b] ? allMin[b].boolValue : YES) && !starting && (DMStageMinimized(st) || st.hidden));   // (a hidden window is not on screen either)
    }
    NSString *front = [DMFrontApp() bundleIdentifier];
    for (NSString *b in allMin) {
        BOOL minimized = allMin[b].boolValue && ![b isEqualToString:front ?: @""];   // (the same app full screen too: it stays)
        if (minimized && ![backgrounded containsObject:b]) {
            [backgrounded addObject:b];
            id scene = DMSceneForBundle(b);
            if (scene && DMSetAppForeground(b, scene, NO)) DMLog([NSString stringWithFormat:@"[scene] %@: window %@, its app goes to the background (banners show)", b, DMMSWBundleAway(b) ? @"on another desktop" : @"minimized"]);
        } else if (!minimized && [backgrounded containsObject:b]) {
            [backgrounded removeObject:b];
            id scene = DMSceneForBundle(b);
            if (scene && DMSetAppForeground(b, scene, YES)) DMLog([NSString stringWithFormat:@"[scene] %@: window back, its app in the foreground again", b]);
        }
    }
    [backgrounded intersectSet:[NSSet setWithArray:allMin.allKeys]];   // (closed windows are forgotten)
}
static void DMWakeAllStages(NSString *why) {
    for (UIView *s in DMAerialStages()) {
        NSString *bundleID = DMStageBundle(s);
        if (!bundleID.length || s.hidden || DMStageMinimized(s)) continue;
        id scene = DMSceneForBundle(bundleID);
        BOOL fg = scene ? DMSetSceneForeground(scene) : NO;
        if (objc_getClass("AerialCore") && DMActiveEngine() == DMEngineAerial) ((void (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("AerialCore"), DMAerialSel(@"rehost:"), bundleID);
        SEL ensure = DMAerialSel(@"ensureSceneVisible");
        if ([s respondsToSelector:ensure]) ((void (*)(id, SEL))objc_msgSend)(s, ensure);
        DMLog([NSString stringWithFormat:@"[wake] %@ (%@): scene %@, foreground sent %d, re-hosted", bundleID, why, scene ? @"found" : @"MISSING", fg]);
    }
}
// (forward declarations StatusBar.x had for the code below)
static void DMWakeAllStages(NSString *why);
static void DMRunHeldForBack(void);   // (a launch Fit's question held as the screen went off: with the other follow-ups, DMHoldUntilBack)
// ---- one snapshot of the windows and stages per tick (watcher plan step 5) ----
// Inside a tick scope (DMSnapBegin/End around the 0.2 s watcher and DMTick) SpringBoard's window list and our stage list are built once and shared.
// Only WHICH windows/stages exist and their order are cached; every property is still read live. Outside a scope everything behaves as before.
// The stage list checks itself on every use: the subview arrays of the stages' parents must be exactly as when it was built (a stage raised,
// added or removed -- by us or an engine -- rebuilds it); the window list is dropped by DMSnapInvalidate where our own code makes a window.
static int gDMSnapDepth = 0;
static NSArray<UIWindow *> *gDMSnapWindows = nil;
static NSArray<UIView *> *gDMSnapStages = nil;
static NSArray<NSArray *> *gDMSnapStageParents = nil;   // [parent, its subviews then]
static BOOL gDMSnapSMShownKnown = NO; static id gDMSnapSMShown = nil;   // (the stage on the iPad's screen, once per tick scope: DMSMShownMainStage)
static void DMSnapInvalidate(void) { gDMSnapWindows = nil; gDMSnapStages = nil; gDMSnapStageParents = nil; DMSnapForgetSMFront(); }
static void DMSnapBegin(void) { gDMSnapDepth++; }
static void DMSnapEnd(void) { if (--gDMSnapDepth <= 0) { gDMSnapDepth = 0; DMSnapInvalidate(); } }
static NSArray<UIWindow *> *DMAllWindows(void) {
    if (gDMSnapDepth && gDMSnapWindows) { gDMSnapWinHits++; return gDMSnapWindows; }
    gDMSnapWinMisses++;
    NSArray *w = [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO];
    if (gDMSnapDepth) gDMSnapWindows = w;
    return w;
}
static NSArray<UIView *> *DMSnapStagesIfValid(void) {
    if (!gDMSnapDepth || !gDMSnapStages) return nil;
    for (NSArray *pair in gDMSnapStageParents) {
        UIView *parent = pair[0];
        if (![parent.subviews isEqualToArray:pair[1]]) { gDMSnapStages = nil; gDMSnapStageParents = nil; return nil; }
    }
    return gDMSnapStages;
}
static void DMSnapStoreStages(NSArray<UIView *> *stages) {
    if (!gDMSnapDepth) return;
    NSMutableArray *parents = [NSMutableArray array]; NSMutableSet *seen = [NSMutableSet set];
    for (UIView *st in stages) {
        UIView *p = st.superview; if (!p) continue;
        NSValue *k = [NSValue valueWithNonretainedObject:p];
        if ([seen containsObject:k]) continue;
        [seen addObject:k]; [parents addObject:@[p, [p.subviews copy]]];
    }
    gDMSnapStages = [stages copy]; gDMSnapStageParents = parents;
}
static NSArray<UIView *> *DMAerialStages(void) {   // the current desktop's windows (see kMSWAwayKey)
    NSArray<UIView *> *all = DMAerialStagesAll();
    if (!gMSWAwayCount) return all;
    NSMutableArray *here = [NSMutableArray arrayWithCapacity:all.count];
    for (UIView *s in all) if (![objc_getAssociatedObject(s, kMSWAwayKey) boolValue]) [here addObject:s];
    return here;
}
static NSArray<UIView *> *DMAerialStagesAll(void) {
    NSMutableArray *stages = [NSMutableArray array];
    if (DMActiveEngine() == DMEngineZetsu) return DMZetsuOrdered();   // Zetsu: every ZetsuWindow (each is a UIWindow of its own), back to front
    if (DMActiveEngine() == DMEngineNone) return stages;   // no engine of ours (e.g. an unsupported Aerial build): its windows are left entirely alone
    NSArray *cached = DMSnapStagesIfValid();
    if (cached) { gDMSnapHits++; return cached; }
    gDMSnapMisses++;
    if (DMActiveEngine() == DMEngineMilkyWay) {   // MilkyWay: its windows (back to front)
        Class windowClass = objc_getClass("AXWindowView");
        UIView *layer = DMMilkyWayLayer();
        for (UIView *v in layer.subviews) if (windowClass && [v isKindOfClass:windowClass]) [stages addObject:v];
        if (gDMSnapDepth && layer) { gDMSnapStages = [stages copy]; gDMSnapStageParents = @[@[layer, [layer.subviews copy]]]; }   // (validated by the layer's own list, also when empty)
        return stages;
    }
    UIWindow *w = DMAerialWindow();
    if (w) DMCollectStages(w, 0, stages);
    if (stages.count) { DMSnapStoreStages(stages); if (!gAerialSeenWindow) DMAerialMarkWorking(); }   // (an empty list is not cached; any window at all proves Aerial works)
    return stages;
}
// ---- no windows, no window work (2026-09-25) ----
// While no window exists -- windowing off, no engine of ours, or simply none open -- the watchers' window-only steps are skipped, so full-screen apps
// do not pay for them. YES while a window (any engine, minimized ones too) exists, and for 3 s after the last one went, so every step still sees the
// last window go (saved state, published sizes, focus listeners, background scenes). A new window is seen by the very next watcher tick, the same
// tick that would have handled it before. Asked once per 50 ms (both watchers share the answer).
static BOOL DMWindowWorkNeeded(void) {
    static CFTimeInterval checkedAt = -1, lastWindowAt = -100; static BOOL answer = YES;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - checkedAt < 0.05) return answer;
    checkedAt = now;
    if (DMActiveEngine() != DMEngineNone && DMAerialStages().count) lastWindowAt = now;
    answer = now - lastWindowAt < 3.0 || DMTestFlag("/tmp/msb-nowindowgate");   // (debug: the flag runs every step as before)
    return answer;
}
// The window state's save (DMSaveWindowState) counts the windows of EVERY desktop: DMWindowWorkNeeded() counts the desktop on screen only
// (DMAerialStages(): with Mac Switcher desktops an empty desktop on screen is "no window"), so after 3 s on an empty desktop no save ran at all, and a
// window force-quit or closed on another desktop meanwhile stayed in windows.plist and came back after the next respring (1.4 logic test, High:
// Zetsu and Aerial). The same 3 s tail, so the last window going anywhere is saved too; the other window steps keep the desktop-on-screen gate.
static BOOL DMWindowSaveNeeded(void) {
    static CFTimeInterval checkedAt = -1, lastWindowAt = -100; static BOOL answer = YES;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - checkedAt < 0.05) return answer;
    checkedAt = now;
    if (DMActiveEngine() != DMEngineNone && DMAerialStagesAll().count) lastWindowAt = now;
    answer = now - lastWindowAt < 3.0 || DMTestFlag("/tmp/msb-nowindowgate");
    return answer;
}
static id DMStageValue(UIView *stage, NSArray<NSString *> *keys) {
    for (NSString *k in keys) { @try { id v = [stage valueForKey:k]; if (v) return v; } @catch (id e) {} }
    return nil;
}
static NSString *DMStageBundle(UIView *stage) {
    Class windowClass = objc_getClass("AXWindowView");
    if (windowClass && [stage isKindOfClass:windowClass]) return [(AXWindowView *)stage bundleIdentifier];
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) return DMZetsuWindowBundle((UIWindow *)stage);
    // (perf step 6: a stage's app never changes, so the answer is kept on the stage; an empty answer is not kept, so a stage that is not
    // ready yet is asked again)
    static const void *kStageBundleCacheKey = &kStageBundleCacheKey;
    NSString *c = objc_getAssociatedObject(stage, kStageBundleCacheKey);
    if (c) return c;
    id v = DMStageValue(stage, @[@"bundleID", @"_bundleID", @"bundleIdentifier"]);
    NSString *b = [v isKindOfClass:[NSString class]] ? v : nil;
    if (b.length) objc_setAssociatedObject(stage, kStageBundleCacheKey, b, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return b;
}
// A BOOL instance variable read directly (perf step 6: no KVC, no exception path), with the Ivar looked up once per class; NO if the class
// has no such BOOL ivar (then *found is NO and the caller falls back to KVC).
static BOOL DMBoolIvar(id obj, const char *name, BOOL *found) {
    static struct { Class cls; const char *name; Ivar iv; } memo[8]; static int used = 0;   // (name = a string literal: compared by pointer)
    if (found) *found = NO;
    if (!obj) return NO;
    Class cls = object_getClass(obj);
    Ivar iv = NULL; int i = 0;
    for (; i < used; i++) if (memo[i].cls == cls && memo[i].name == name) { iv = memo[i].iv; break; }
    if (i == used) {
        iv = class_getInstanceVariable(cls, name);
        const char *type = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!(type && (type[0] == 'c' || type[0] == 'B'))) iv = NULL;
        if (used < 8) { memo[used].cls = cls; memo[used].name = name; memo[used].iv = iv; used++; }
    }
    if (!iv) return NO;
    if (found) *found = YES;
    return *(BOOL *)((uint8_t *)(__bridge void *)obj + ivar_getOffset(iv)) != 0;
}

static BOOL DMStageMinimized(UIView *stage) {
    Class windowClass = objc_getClass("AXWindowView");
    if (windowClass && [stage isKindOfClass:windowClass]) return DMWindowMinimized(stage);
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) {   // ours (hidden like an Aerial stage), or Zetsu's own title-bar pill (_isReduction)
        BOOL found = NO, reduced = DMBoolIvar(stage, "_isReduction", &found);
        if (!found) @try { reduced = [[stage valueForKey:@"_isReduction"] boolValue]; } @catch (id e) {}
        return [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue] || reduced;
    }
    if ([objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return YES;
    BOOL found = NO, minimized = DMBoolIvar(stage, "_isMinimized", &found);
    return found ? minimized : [DMStageValue(stage, @[@"_isMinimized"]) boolValue];
}   // Aerial shows a minimized stage as an app-icon chip
static UIScreen *DMSnapScreenOf(UIView *v);   // (below, with snapping)
static UIView *DMTopStageOn(UIScreen *screen) {   // the frontmost Aerial stage that is showing (not one that is on its way out to full screen), on that screen (nil: any)
    UIView *top = nil;
    for (UIView *s in DMAerialStages()) if (!s.hidden && s.alpha > 0.05 && !DMStageMinimized(s) && DMStageBundle(s).length && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue] && (!screen || DMSnapScreenOf(s) == screen)) top = s;
    return top;
}
static UIView *DMTopStage(void) { return DMTopStageOn(nil); }
static UIView *DMStageForBundle(NSString *bundleID) {
#if MSBD_WINDOW_SCENE_VETO_SHIPPED
    UIView *fallback = nil, *live = nil;
    for (UIView *s in DMAerialStages()) {
        if (![DMStageBundle(s) isEqualToString:bundleID]) continue;
        if (!fallback) fallback = s;
        if (DMStageIsLiveWindow(s)) live = s;
    }
    return live ?: fallback;
#else
    for (UIView *s in DMAerialStages()) if ([DMStageBundle(s) isEqualToString:bundleID]) return s;
    return nil;
#endif
}
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
// Whether a window counts for Fit to Window: it is there and showing -- not minimized, hidden or on its way out.
// "No Fit" in the side question (the owner, 27 Sep): that window opens untiled in the middle and stays free -- Fit to Window leaves it out (later apps
// tile around the tiled ones and ask again), until it closes or Fit to Window is switched off and on.
static NSMutableSet<NSString *> *gFreeWindows;
static BOOL DMStageTakesPartInFit(UIView *s) {
    if (gFreeWindows.count) { NSString *b = s ? DMStageBundle(s) : nil; if (b.length && [gFreeWindows containsObject:b]) return NO; }
    return s && !s.hidden && !DMStageMinimized(s) && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue];
}
// Whether a window of Fit's arrangement keeps its tile (1.8.8 H2, KT's decision A, 19 Nov: minimized tiled windows keep their tiles on every
// engine, as our Stage Manager engine keeps them): it takes part, or it is minimized -- its yellow light, Home with Home Minimizes Windows, Aerial's
// chip, Zetsu's pill -- on this desktop, not on its way out and not No Fit. FitPlan.h's rule of a turn (MSBDFitTileStaysAtTurn), now also where a
// window opens (DMCascadeStage), comes back from full screen (DMFitRejoinAfterFullScreen) or closes with no window on screen (DMWatchFitClosures,
// DMFitFullScreenTileGoes). A window that has gone, is closing or on its way to full screen, is on another desktop (no stage here) or is hidden for
// any other reason does not keep it.
static BOOL DMFitKeepsTile(UIView *s) {
    NSString *b = s ? DMStageBundle(s) : nil;
    return MSBDFitTileStaysAtTurn(s != nil, s && [objc_getAssociatedObject(s, kStageClosingKey) boolValue], b.length && [gFreeWindows containsObject:b], s && !s.hidden && !DMStageMinimized(s), s && DMStageMinimized(s));
}
// The windows of the arrangement that close the tiles up when one of it goes for good (it closed, quit while full screen, came back free, went to
// another desktop), of candidates (the ones that stay, in the arrangement's order): the windows on screen, and the minimized ones with their tiles
// unless exactly one window is left on screen (FitPlan.h MSBDFitMinimizedStayAtCloseUp: O1, it fills the space alone). The closure watcher, G2's
// close-up (DMFitFullScreenTileGoes) and the Mac Switcher's move (MacSwitcher.h DMMSWFitMove). H2 kept the minimized ones only with no window on
// screen; with two or more on screen their tiles went (four tiles, Clock minimized, Notes quits: Clock came back over Safari's half), where our Stage
// Manager engine keeps them (DMSMFitLeftAfterClose) -- the H2-H5 review, finding 2.
static NSMutableArray<NSString *> *DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) {
    NSUInteger shown = 0;
    for (NSString *b in candidates) if (DMStageTakesPartInFit(DMStageForBundle(b))) shown++;
    BOOL keep = MSBDFitMinimizedStayAtCloseUp(shown);
    NSMutableArray<NSString *> *left = [NSMutableArray array];
    for (NSString *b in candidates) { UIView *s = DMStageForBundle(b); if (keep ? DMFitKeepsTile(s) : DMStageTakesPartInFit(s)) [left addObject:b]; }
    return left;
}
// A window that opened on its own while every window of the arrangement was minimized (1.8.8 H2: DMCascadeStage): it joins the tiles when one of
// them is shown again (DMFitShownAgain), as a window that opened alone joins at a minimized window's return on our Stage Manager engine's desktop.
// Placed by the user meanwhile it is a regular window, which stays where it is (DMFitGroupForget takes the mark).
static const void *kStageFitAloneKey = &kStageFitAloneKey;
// Moves an Aerial stage smoothly. Aerial itself re-lays the app out for the stage's new inner size as the layout changes.
BOOL gMoveKeepsOrderFlag(void);
static BOOL gMoveKeepsOrder = NO;   // moving windows around (a turn of the screen) must not reshuffle which one is in front
static BOOL gMoveInstant = NO;   // (1.8.9.8: the restore places its windows while they are invisible -- moved at once, no animation: DMRestoreStep, DMRestoreReveal)
// Aerial 5.0 remembers one frame per screen shape for every window (its ivars _landscapeFrame/_hasLandscapeState and _portraitFrame/_hasPortraitState)
// and, after a turn, keeps snapping the window back to it from a block it queues whenever the frame changes (live on iPad 2, iOS 16: after a turn to
// landscape the windows came back stacked in the middle, 335 x 620 at x 344 = Aerial's remembered frame, and every move of ours was undone ~25 ms later;
// with the remembered frame written first the same move stayed). So wherever we place a window, Aerial's memory for the current shape is set to the
// same frame. Plain ivar writes found by name with their type checked -- nothing of Aerial's is hooked or called.
static void DMAerial5SyncState(UIView *stage, CGRect frame) {
    if (gAerialFlavor != 5 || !stage || frame.size.width < 150.0 || frame.size.height < 150.0) return;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    BOOL land = sc.width > sc.height;
    Class c = [stage class];
    Ivar fr = class_getInstanceVariable(c, land ? "_landscapeFrame" : "_portraitFrame");
    Ivar tr = class_getInstanceVariable(c, land ? "_landscapeTransform" : "_portraitTransform");
    Ivar has = class_getInstanceVariable(c, land ? "_hasLandscapeState" : "_hasPortraitState");
    if (!fr || !tr || !has) return;
    const char *tf = ivar_getTypeEncoding(fr), *tt = ivar_getTypeEncoding(tr), *th = ivar_getTypeEncoding(has);
    if (!tf || strncmp(tf, "{CGRect=", 8) || !tt || strncmp(tt, "{CGAffineTransform=", 19) || !th || (th[0] != 'B' && th[0] != 'c')) return;
    uint8_t *base = (uint8_t *)(__bridge void *)stage;
    CGRect *slot = (CGRect *)(base + ivar_getOffset(fr));
    CGAffineTransform *tslot = (CGAffineTransform *)(base + ivar_getOffset(tr));
    // The remembered state is a frame AND a transform, applied together (transform = identity, frame, then the transform). Setting only the
    // frame + "has state" left the never-saved transform at all zeros, and Aerial then shrank the window to nothing on the next turn (iPad 2 log:
    // transform a=b=c=d=0 set from Aerial right after the turn). So the transform is written too: identity, how our windows always stand.
    if (CGRectEqualToRect(*slot, frame) && CGAffineTransformIsIdentity(*tslot) && base[ivar_getOffset(has)]) return;
    *slot = frame;
    *tslot = CGAffineTransformIdentity;
    base[ivar_getOffset(has)] = 1;
}
// A stage whose transform has collapsed (a, b, c, d all ~0: drawn as nothing, and Aerial then sizes the app's scene to nothing) gets an identity
// transform back. Never seen after the fix above, kept as a guard; logged when it acts.
static void DMRepairCollapsedStage(UIView *stage) {
    CGAffineTransform t = stage.transform;
    if (fabs(t.a) > 0.001 || fabs(t.b) > 0.001 || fabs(t.c) > 0.001 || fabs(t.d) > 0.001) return;
    if (stage.hidden || [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]) return;
    for (NSString *busy in @[@"_isMinimized", @"_isClosing", @"_isRemovingStage"]) {   // Aerial's own minimize / close animations: not ours to touch
        Ivar iv = class_getInstanceVariable([stage class], busy.UTF8String);
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (t && (t[0] == 'B' || t[0] == 'c') && *((uint8_t *)(__bridge void *)stage + ivar_getOffset(iv))) return;
    }
    stage.transform = CGAffineTransformIdentity;
    DMLog([NSString stringWithFormat:@"[aerial5] %@: its transform had collapsed to zero -- set back to identity (frame now %@)", DMStageBundle(stage), NSStringFromCGRect(stage.frame)]);
}
// Puts a window at a frame whatever transform it has right now. Setting .frame on a view with a transform makes its size frame / scale: Aerial 5.0
// opens a window from a Dock icon at ~0.3x and zooms it up, and a frame set then gave it a ~3.3x size (2026-09-26, M1: Twitter came up tiny
// and distorted, told a 3139 x 2207 size). Size and centre do not depend on the transform.
// Only while that opening zoom runs, though (a window first seen under 2 s ago and still zooming): a window that keeps a scale once settled gets the
// frame's size on screen, its bounds divided by the scale (iPad 2, 27 Sep: YouTube's window was left at 0.85 and every Fill / Fit / tile then came
// out at 85% of its place, and was remembered that way).
static void DMSetStageFrameSafe(UIView *stage, CGRect f) {
    CGAffineTransform t = stage.transform;
    if (CGAffineTransformIsIdentity(t)) { stage.frame = f; return; }
    CGFloat sx = hypot(t.a, t.b), sy = hypot(t.c, t.d);
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    BOOL opening = born && CACurrentMediaTime() - born.doubleValue < 2.0 && DMStageStillZooming(stage);
    CGSize size = f.size;
    if (!opening && sx > 0.01 && sy > 0.01) size = CGSizeMake(f.size.width / sx, f.size.height / sy);
    stage.bounds = CGRectMake(stage.bounds.origin.x, stage.bounds.origin.y, size.width, size.height);
    stage.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
}
// Aerial 5.0 kept no window bigger than the screen inset by 20 pt: it put back its remembered frame for the orientation fitted into that (shrunk to
// scale, centred) after a change of a window's frame and in its pass ~0.15 s after a window appears (M1 15.6.1 and iPad 2 16.7.7, 1.4.1 L-3), so our
// frames were kept inside it -- every layout 26 pt from the sides with Aerial 5.x, and since L-3 option A on every engine. Aerial 5.1 keeps a window
// that reaches the screen's edges once placed (31 Oct, A12Z 18.5: Fill, Fit to Window's tiles, a window flown in from full screen, the Mac Switcher
// opened and closed, other windows brought forward, a turn and back, a lock -- the stage stays at {-6, ...}, its invisible 6 pt side margins off the
// screen; iPad 2 16.7.7: its fit pass still shrinks a window flown in from full screen and one restored after a lock, once, and our holds put it back
// before it is drawn -- DMA5HoldEntranceFrame, the restore put-back -- and then it stays). Every layout now reaches the edges on every engine (KT,
// 31 Oct): nothing is capped to Aerial 5.0's limit any more. Aerial's fit-to-screen pass is answered where it runs: on 3.0 from its hook
// (DMEnforceStageFrame), on 5.x -- not hookable -- before the commit that would draw it (DMA5AnswerFitPass): on the M1 (15.6.1, Aerial 5.1) the pass
// still runs when another window opens and when the Mac Switcher opens, and shrank Fill, Top and Bottom (final regression of 1.7.2, 31 Oct).
// `v`: the speed (points per second, in the window's superview) of the drag that ended with this move -- a window let go goes on into its
// snapped place at that speed (1.8.9.7, MotionFeel.h); zero for every other move of ours.
static void DMAerialMoveStageV(UIView *stage, CGRect target, CGPoint v, void (^done)(void)) {
    // A window opened in the last 2 s that we place (the cascade's default place, its Fit to Window tile, the tile it rejoins): Aerial 5.0 applies
    // its own remembered frame for the app ~0.1 s after the window appears (seen: Notes put back to {0, 23, 391, 926.6}, its size from an earlier
    // session, right after it was tiled), which the cascade's check only undid ~2 s later with a visible second move. Held like the entrance: put
    // back before it is drawn. Any other move of ours ends a hold.
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    CFTimeInterval now = CACurrentMediaTime();
    if (gAerialFlavor == 5 && born && now - born.doubleValue < 2.0 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, target, MAX(born.doubleValue + 2.0, now + 0.6));
    else if (objc_getAssociatedObject(stage, kA5EntranceTargetKey)) {
        DMLog([NSString stringWithFormat:@"[aerial5] %@: placement hold ends (a move of ours to %@)", DMStageBundle(stage), NSStringFromCGRect(target)]);
        objc_setAssociatedObject(stage, kA5EntranceTargetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DMAerial5SyncState(stage, target);   // before moving: Aerial would otherwise pull it back to its own remembered frame
    Class zetsuClass = objc_getClass("ZetsuWindow");
    if (zetsuClass && [stage isKindOfClass:zetsuClass]) { DMZetsuMove((UIWindow *)stage, target, !gMoveInstant, done); return; }
    if (gMoveInstant) {   // (the restore's placement of a window still invisible: there, at once -- the same move without its animation)
        SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded"), scale = DMAerialSel(@"adjustContentScaleToHost");
        BOOL mw = DMActiveEngine() == DMEngineMilkyWay;
        if (!gMoveKeepsOrder) { if (mw) [stage.superview bringSubviewToFront:stage]; else if ([stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front); }
        if (mw) DMShowMilkyWayVeil(stage);
        [UIView performWithoutAnimation:^{
            DMSetStageFrameSafe(stage, target);
            [stage layoutIfNeeded];
            if (!mw && [stage respondsToSelector:scale]) ((void (*)(id, SEL))objc_msgSend)(stage, scale);
        }];
        DMRememberStageFrame(stage);
        if (done) done();
        return;
    }
    CGRect was = stage.frame;   // (where the let-go left it: the speed along the way from there; `now` is the time above)
    CGFloat v0 = (CGFloat)MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(was), CGRectGetMidY(target) - CGRectGetMidY(was));
    if (DMActiveEngine() == DMEngineMilkyWay) {   // a MilkyWay window: its frame is animated, MilkyWay lays the app out for the new size
        if (!gMoveKeepsOrder) [stage.superview bringSubviewToFront:stage];
        DMShowMilkyWayVeil(stage);   // the content re-layout that follows lags the frame change — hide the gap instead of showing it as a grey bar
        MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            DMSetStageFrameSafe(stage, target);
            [stage layoutIfNeeded];
        }, ^(BOOL finished) { DMRememberStageFrame(stage); if (done) done(); });
        return;
    }
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded"), scale = DMAerialSel(@"adjustContentScaleToHost");
    if (!gMoveKeepsOrder && [stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front);
    MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
        DMSetStageFrameSafe(stage, target);
        [stage layoutIfNeeded];
        if ([stage respondsToSelector:scale]) ((void (*)(id, SEL))objc_msgSend)(stage, scale);
    }, ^(BOOL finished) { DMRememberStageFrame(stage); if (done) done(); });
}
static void DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStageV(stage, target, CGPointZero, done); }
BOOL gMoveKeepsOrderFlag(void) { return gMoveKeepsOrder; }
void DMSetMoveKeepsOrder(BOOL keep) { gMoveKeepsOrder = keep; }
// ===== Window snapping (1.7.3 item 3, KT 31 Oct) ====================================================================================================
// Where a move or a resize by hand ends, on every engine, a side near the desktop's edge (the screen's sides, the menu bar's line, the Dock line) or
// near another window's side lines up with it exactly, as Stage Manager does on 17 and 18 (its numbers, measured: WindowSnap.h). The geometry is
// WindowSnap.h's (Mac-tested); here: the engine windows' frames as drawn (title bar and app) in the screen's points, the windows around on this
// desktop, and the move to the snapped place. The ends: Aerial's drag (DMAerialGestureAfter) and its corner step (DMA5CornerMinimum), Zetsu's title
// bar and grips (DMZetsuBarPan, DMZetsuGripBox), MilkyWay4's title bar and handle (DMMWResizeCatchUp), our Stage Manager title bar (DMSMTitleBar) and
// 16's resize step (SMResizeAnchor.h). Debug: /tmp/msb-nosnap (none), the snapinfo trigger.
// Settings > Windows & Multitasking > Snap Windows to Edges (snapWindowsToEdges, 1.8.6, KT 10 Nov: on unless switched off): off, a window moved or
// resized by hand stays where it is let go -- no side lines up with the screen, the menu bar, the Dock line or another window (every engine, every
// screen: each end above asks this). The side Dock still keeps windows out of its place (DMDockSideKeepsOut).
static BOOL gSnapWindows = YES;   // (DMLoadPrefs)
static BOOL DMSnapOff(void) { return !gSnapWindows || DMTestFlag("/tmp/msb-nosnap"); }
static UIScreen *DMSnapScreenOf(UIView *v) { return v.window.screen ?: ([v isKindOfClass:[UIWindow class]] ? ((UIWindow *)v).screen : nil) ?: [UIScreen mainScreen]; }
// An engine window's frame as drawn -- title bar and app -- in the screen's points (Aerial 5.x: its stage is the window grown by margins).
static CGRect DMSnapWindowOfFrame(UIView *st, CGRect f) {   // (... for a frame of its engine's: where a window not shown comes back, DMDockPositionMoved)
    if (!st) return CGRectNull;
    if (![st isKindOfClass:[UIWindow class]]) {   // (Zetsu's windows are UIWindows: their frame is in the screen's space already)
        if (!st.superview) return CGRectNull;
        f = [st.superview convertRect:f toCoordinateSpace:DMSnapScreenOf(st).coordinateSpace];
    }
    return DMActiveEngine() == DMEngineAerial ? DMA5WindowFromStage(f) : f;
}
static CGRect DMSnapWindowOf(UIView *st) { return st ? DMSnapWindowOfFrame(st, st.frame) : CGRectNull; }
// The engine's own frame (in its superview) for a window frame on the screen: the reverse of DMSnapWindowOf.
static CGRect DMSnapEngineFrameFor(UIView *st, CGRect window) {
    CGRect f = DMActiveEngine() == DMEngineAerial ? DMA5StageFromWindow(window) : window;
    if (![st isKindOfClass:[UIWindow class]] && st.superview) f = [st.superview convertRect:f fromCoordinateSpace:DMSnapScreenOf(st).coordinateSpace];
    return f;
}
// The other windows on screen on this desktop (not minimized, not closing, not hidden): their frames as drawn, at most max.
static int DMSnapOthers(UIView *except, CGRect *out, int max) {
    int n = 0;
    for (UIView *st in DMAerialStages()) {   // (this desktop's windows of the engine in use: Aerial's stages, Zetsu's windows, MilkyWay4's)
        if (st == except || n >= max) continue;
        if (st.hidden || st.alpha < 0.05 || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        CGRect f = DMSnapWindowOf(st);
        if (!CGRectIsNull(f) && !CGRectIsEmpty(f)) out[n++] = f;
    }
    return n;
}
// The window frame a move or a resize by hand that ends at window (as drawn, on the screen) snaps to; logged when it changes.
static CGRect DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) {
    if (DMSnapOff() || CGRectIsNull(window)) return window;
    BOOL move = (how & MSBDSnapMove) == MSBDSnapMove;
    MSBDSnapWhy why;
    CGRect s = MSBDSnapFrame(window, how, others, n, area, kMSBDSnapGap, move ? kMSBDSnapMoveDistance : kMSBDSnapResizeDistance, MSBDWindowMinSize(), &why);
    if (!CGRectEqualToRect(s, window)) {
        DM_FEATURE_MARK("window-snap");
        DMLog([NSString stringWithFormat:@"[snap] %@ %@ let go at %@ -> %@ (x: %s, y: %s; %d window(s) around)", who ?: @"a window", move ? @"moved" : @"resized",
               NSStringFromCGRect(window), NSStringFromCGRect(s), MSBDSnapWhyText(why.x), MSBDSnapWhyText(why.y), n]);
    }
    return s;
}
// Settings > Dock > Position, on Aerial, Zetsu and MilkyWay4: a window let go under the Dock at a screen side comes out of it, as Stage Manager's own area does
// (DMSMAttrsFitScreen): a move keeps its size, a resize its other sides (common/DockSide.h). On the bottom nothing changes: a window may lie behind the Dock.
static BOOL DMDockSideKeepsOut(void) { return DMDockSideNow([UIScreen mainScreen].bounds.size) != MSBDDockBottom; }
static CGRect DMDockSideKept(CGRect window, unsigned how) {
    if (!DMDockSideKeepsOut() || CGRectIsNull(window)) return window;
    unsigned sides = (how & MSBDSnapMove) == MSBDSnapMove ? MSBDDockKeepMove : (how & MSBDSnapLeft ? MSBDDockKeepLeft : 0) | (how & MSBDSnapRight ? MSBDDockKeepRight : 0) | (how & MSBDSnapBottom ? MSBDDockKeepBottom : 0);
    CGRect s = MSBDDockSideKeepOut(window, DMUsableArea(), sides);
    if (!CGRectEqualToRect(s, window)) { DM_FEATURE_MARK("dock-side-keep-out"); DMLog([NSString stringWithFormat:@"[dockside] a window let go at %@ under the Dock: %@", NSStringFromCGRect(window), NSStringFromCGRect(s)]); }
    return s;
}
static CGRect DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) {
    CGRect others[32];
    int n = DMSnapOthers(st, others, 32);
    return DMDockSideKept(DMSnapFrameFor(DMStageBundle(st), window, how, others, n, DMUsableArea()), how);
}
// A window the user left behind the Dock, on Aerial (3.0 and 5.x), Zetsu and MilkyWay4 (1.8.7.5, engine parity with Stage Manager's gSMBehindDock).
// With the Dock at the bottom a window may be moved partly behind it (DMDockSideKept keeps one out of a side Dock only). A turn fitted every window into
// the desktop above the Dock, so such a window came back lifted above it after a turn and back, where the Stage Manager engine keeps it (DMSMWatchTurn).
// Recorded at the end of each move by hand (DMBehindDockMoveEnded: let go -- DMSnapMoveEnded -- or cut short), from where the window ends -- after its
// snap: a window let go up to 45 pt under the Dock's line snaps up onto it and is not behind the Dock (1.8.7.5 round 1) --, as Stage Manager's title
// bar records it at its drop: its bottom more than 4 pt under the desktop's (DMUsableArea: 2 pt above the Dock's top, the line Stage Manager's drop
// measures) is behind the Dock; any other drop, or a Dock at a side, takes the mark. Taken by a placement of ours, as on Stage
// Manager (DMBehindDockPlacedByUs: every one passes DMTitleRecordEngineTo -- a layout, Fill, Zoom, Centre, Fit's tiles and spread, a swap, Return to
// Previous Size --, a window the Dock's move or room takes out from under it, a turn putting it into a layout); kept by the places that are the user's:
// the turn's own, the green light's way back to where the window was, and the title bar's Back, which gives back the mark its record kept
// (WindowKeys.h). A turn keeps a marked window inside the screen down to its bottom edge (DMBehindDockTurnArea). By app, as these engines keep their
// windows (gLastWindowFrames): it stays while the app is full screen and goes when the app exits.
// (App Window Sizes, 1.8.8, review R1 of its port: its forget takes the app's place while the app runs (DMAppSizeForgetPlace) and leaves the mark, which
//  a window still open keeps; a window of the app that then opens with no place of its own kept takes it -- MilkyWay4's DMEnlargeNewWindow, Zetsu's
//  DMZetsuAdopt, Aerial's DMCascadeStage --, and so does the green light's way back of an open window with no place kept (WindowKeys.h))
static NSMutableSet<NSString *> *gBehindDock;
static BOOL DMBehindDockHas(NSString *bundle) { return bundle.length && [gBehindDock containsObject:bundle]; }
static void DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why) {
    if (!bundle.length || behind == DMBehindDockHas(bundle)) return;
    if (behind) { if (!gBehindDock) gBehindDock = [NSMutableSet set]; [gBehindDock addObject:bundle]; }
    else [gBehindDock removeObject:bundle];
    DMLog([NSString stringWithFormat:@"[behind] %@ %@ (%@)", bundle, behind ? @"is behind the Dock as the user left it: a turn keeps it there" : @"is no longer behind the Dock", why]);
}
// A move by hand of an engine's window has ended at w (the window as drawn, where it ends: snapped, or where a move cut short left it): behind the
// Dock there, or not.
static void DMBehindDockMoveEndedAt(UIView *st, CGRect w) {
    NSString *b = st ? DMStageBundle(st) : nil;
    if (!b.length || CGRectIsNull(w) || CGRectIsEmpty(w)) return;
    CGFloat line = CGRectGetMaxY(DMUsableArea());
    BOOL behind = !DMDockSideKeepsOut() && CGRectGetMaxY(w) > line + 4.0;
    if (behind != DMBehindDockHas(b)) DMBehindDockSet(b, behind, [NSString stringWithFormat:@"left at %@, the desktop ends at %.1f", NSStringFromCGRect(w), line]);
}
static void DMBehindDockMoveEnded(UIView *st) { DMBehindDockMoveEndedAt(st, DMSnapWindowOf(st)); }   // (a move cut short: where it is)
static void DMBehindDockPlacedByUs(UIView *v, NSString *why) { if (gBehindDock.count && v) DMBehindDockSet(DMStageBundle(v), NO, why); }
// The area a turn keeps a window inside, in the engine's frames (usable: DMLayoutFrame(@"fill"), the desktop above the Dock -- Aerial 5.x: its stage):
// for a window the user left behind the Dock, the same desktop down to the screen's bottom edge, as Stage Manager's turn keeps one (DMSMWatchTurn).
static CGRect DMBehindDockTurnArea(NSString *bundle, CGRect usable) {
    if (!DMBehindDockHas(bundle) || CGRectIsNull(usable) || CGRectIsEmpty(usable)) return usable;
    CGRect u = DMA5WindowFromStage(usable);
    CGFloat bottom = [UIScreen mainScreen].bounds.size.height;
    if (bottom <= CGRectGetMaxY(u) + 0.5) return usable;   // (no Dock at the bottom to lie behind: it hides itself, or stands at a side)
    u.size.height = bottom - CGRectGetMinY(u);
    return DMA5StageFromWindow(u);
}
// A move by hand of an Aerial, Zetsu or MilkyWay4 window has ended: it goes to its snapped place, as our own moves go (DMAerialMoveStage: animated,
// the app's place updated, then remembered), and the windows' state is saved again.
static void DMSnapMoveEngineTo(UIView *st, CGRect s);
// The speed of the drag DMSnapMoveEndedV ends (points per second, in the window's superview), for that call only: its snap goes on from it
// (1.8.9.7, MotionFeel.h). Zero for every other snap and move (from rest).
static CGPoint gDMSnapLetGoV;
static void DMSnapMoveEnded(UIView *st) {
    DMTitleRecordMovedView(st);   // (a move by hand: the title bar's frame from before is older, P4-1)
    DMKeepCoveredByHand(st);   // (a window Keep Covered Windows in Front kept above another: an ordinary one again, review 1.8.4.1 M1)
    CGRect w = st ? DMSnapWindowOf(st) : CGRectNull;
    BOOL snaps = st && !(DMSnapOff() && !DMDockSideKeepsOut()) && !CGRectIsNull(w) && !CGRectIsEmpty(w);
    CGRect s = snaps ? DMSnapEngineWindow(st, w, MSBDSnapMove) : w;
    DMBehindDockMoveEndedAt(st, s);   // (behind the Dock where it ends, after its snap, or not -- 1.8.7.5; a snap up onto the Dock's line is not behind it)
    if (!snaps || CGRectEqualToRect(s, w)) { DMTitleRecordSnapSettledView(st, st ? st.frame : CGRectNull); return; }
    DMTitleRecordSnapSettledView(st, DMSnapEngineFrameFor(st, s));
    DMSnapMoveEngineTo(st, s);
}
static void DMSnapMoveEndedV(UIView *st, CGPoint v) { gDMSnapLetGoV = v; DMSnapMoveEnded(st); gDMSnapLetGoV = CGPointZero; }
static void DMSnapMoveEngineTo(UIView *st, CGRect s) {   // (a window, as drawn on the screen, to that place on its engine)
    CGRect target = DMSnapEngineFrameFor(st, s);
    CGPoint v = gDMSnapLetGoV;
    if (DMActiveEngine() == DMEngineMilkyWay) {   // (only its place changes: no veil over the app, which DMAerialMoveStage puts up for a size change)
        CGRect now = st.frame;
        CGFloat v0 = (CGFloat)MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(now), CGRectGetMidY(target) - CGRectGetMidY(now));
        MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMSetStageFrameSafe(st, target); [st layoutIfNeeded]; },
                   ^(BOOL finished) { DMRememberStageFrame(st); DMSaveWindowState(); });
        return;
    }
    DMSetMoveKeepsOrder(YES);   // (it is in front already: the drag brought it)
    DMAerialMoveStageV(st, target, v, ^{ DMSaveWindowState(); });
    DMSetMoveKeepsOrder(NO);
}
// A tap or click anywhere on a window brings it to the front (so it becomes the active app); MilkyWay does not always reorder.
@interface DMWindowFocus : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)touched:(UILongPressGestureRecognizer *)g;
@end
@implementation DMWindowFocus
+ (instancetype)shared { static DMWindowFocus *f; static dispatch_once_t once; dispatch_once(&once, ^{ f = [DMWindowFocus new]; }); return f; }
- (void)touched:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *window = g.view;
    if (window.superview.subviews.lastObject != window) {
        [window.superview bringSubviewToFront:window];
        DMLog([NSString stringWithFormat:@"[window] %@ brought to the front", [(AXWindowView *)window bundleIdentifier]]);
    }
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
static const void *kFocusGestureKey = &kFocusGestureKey;
static void DMAttachWindowFocus(UIView *window) {
    if (objc_getAssociatedObject(window, kFocusGestureKey)) return;
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:[DMWindowFocus shared] action:@selector(touched:)];
    g.minimumPressDuration = 0.0;
    g.allowableMovement = CGFLOAT_MAX;
    g.cancelsTouchesInView = NO;
    g.delaysTouchesBegan = NO;
    g.delaysTouchesEnded = NO;
    g.delegate = [DMWindowFocus shared];
    [window addGestureRecognizer:g];
    objc_setAssociatedObject(window, kFocusGestureKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// ---- Window menu: sizes and places of the active app's window --------------------------------------------------------
// The area windows may use: below the status bar, above the Dock, with a small margin.
// (forward declarations StatusBar.x had for the code below)
static BOOL DMLayoutNotesHeld(void);   // (below, with the turn)
static void DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts);   // (below)
static void DMLayoutNoteHold(CFTimeInterval seconds);   // (below, with the turn)
static void DMDockAutoHideSMPass(void);   // (below)
static void DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why);   // (below)
static void DMDockAutoHideForgetDisplays(void);   // (below)
// ---- Settings > Dock > Position (1.8.2; common/DockSide.h, the Dock's own part: dock/Dock.x) ----
// With the Dock at a screen side there is no Dock at the bottom: the desktop reaches the screen's bottom edge and keeps out the strip the Dock takes at its side.
// One function decides, the usable area below (every layout, tile, snap, new window and menu on every engine), and Stage Manager's own stage area asks it
// (DMSMOurStageArea). On the bottom none of this runs. The position is read when the Dock's settings change (DMDockChangedRelayout) and held here, so what the
// windows were laid out against can be told from what they go to.
static int DMDockPositionRead(void) {
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPreferencesAppSynchronize(dom);
    int pos = MSBDDockBottom;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDDockPositionKey), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) {
        char b[16];
        if (CFGetTypeID(v) == CFStringGetTypeID() && CFStringGetCString((CFStringRef)v, b, sizeof b, kCFStringEncodingUTF8)) pos = MSBDDockPositionFromString(b);
        CFRelease(v);
    }
    CFPropertyListRef on = CFPreferencesCopyValue(CFSTR("tweakEnabled"), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (on) { if (CFGetTypeID(on) == CFBooleanGetTypeID() && !CFBooleanGetValue(on)) pos = MSBDDockBottom; CFRelease(on); }   // (the Dock part off: the Dock as iPadOS draws it)
    return dlsym(RTLD_DEFAULT, "MSBDDockSideIconPreview") ? pos : MSBDDockBottom;   // (MacDock not loaded: the same)
}
static int DMDockSideNow(CGSize screen) {
    if (gDMDockPosition < 0) {
        static CFTimeInterval tried = 0; CFTimeInterval now = CACurrentMediaTime();
        if (now - tried < 1.0) return MSBDDockBottom;
        tried = now;
        if (!dlsym(RTLD_DEFAULT, "MSBDDockSideIconPreview")) return MSBDDockBottom;   // (the Dock part may load later, or not at all)
        gDMDockPosition = DMDockPositionRead();
        DMSMHookBottomInsets17();
    }
    return MSBDDockSideFor(gDMDockPosition, screen.width, screen.height);
}
// ---- Settings > Dock > Automatically Hide and Show the Dock (1.8.4 item 4; common/DockAutoHide.h, the Dock's own part: dock/DockAutoHide.m) ----
// While the Dock hides itself it takes no room: the desktop -- every layout, Fill, new window and menu on every engine (DMUsableArea, the side's desktop) and
// the Stage Manager engine's stage area -- goes down to the screen's edge, as a zoomed window on a Mac with the Dock hidden; with the Stage Manager engine the
// switcher's in-app Dock answer hides it in a stage too (-shouldConfigureInAppDockHiddenAssertion). The Dock part's own answer is asked (its switch with the
// part on, its hooks in place): one truth for both parts. Not loaded, or not yet: no.
static BOOL DMDockAutoHideLive(BOOL *loaded) {
    static BOOL (*hides)(void) = NULL; static CFTimeInterval tried = 0;
    if (!hides) {
        CFTimeInterval now = CACurrentMediaTime();
        if (now - tried >= 1.0) { tried = now; hides = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockAutoHides"); }   // (the Dock part may load later, or not at all)
    }
    if (loaded) *loaded = hides != NULL;
    return hides ? hides() : NO;
}
// The Dock part's hooks (DockAutoHide.m MSBDDockAutoHideHooks): -1 when they could not be made here, 0 not tried yet, 1 in place; 0 while the part is not loaded.
static int DMDockAutoHideHooks(void) {
    static int (*hooks)(void) = NULL; static CFTimeInterval tried = 0;
    if (!hooks) {
        CFTimeInterval now = CACurrentMediaTime();
        if (now - tried >= 1.0) { tried = now; hooks = (int (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockAutoHideHooks"); }
    }
    return hooks ? hooks() : 0;
}
// The answer the room stands on: taken at the start, and at a change of the Dock's settings once the windows' layouts were read against the room as it was
// (DMDockChangedRelayout: the Dock part takes the same notification, maybe before us -- a Fill window was read against the new room, found in no layout, and
// kept its height: A12Z 18.5, Stage Manager). -1: not taken yet.
static int gDMDockAutoHideTaken = -1;
static BOOL DMDockAutoHides(void) {
    if (gDMDockAutoHideTaken < 0) { BOOL loaded = NO, v = DMDockAutoHideLive(&loaded); if (!loaded) return NO; gDMDockAutoHideTaken = v; if (v) DMSMHookBottomInsets17(); }
    return gDMDockAutoHideTaken > 0;
}
// 1.8.7 (per display, plans/design-1.8.7-displays.md section 5): each other display's Dock hides itself by that display's own Automatically Hide and Show the
// Dock (the iPad's until changed for it). The Dock part answers per screen (DockAutoHide.m MSBDDockAutoHidesOn); on a TV it acts through Stage Manager's
// in-app answer for that display's stage (below), and the TV's desktop, its stage area and Apple's bottom limit follow it. Each display's answer its room
// stands on is taken as the iPad's: at the first ask, then at a change once its windows' layouts were read against the room as it was
// (DMDockAutoHideDisplaysFollow). Forgotten when a display comes or goes (asked again).
static NSMutableDictionary<NSString *, NSNumber *> *gDMDockAutoHideTakenOn;   // display key -> the answer that display's room stands on
static BOOL DMDockAutoHideLiveOn(UIScreen *s, BOOL *loaded) {
    static BOOL (*on)(UIScreen *) = NULL; static CFTimeInterval tried = 0;
    if (!on) {
        CFTimeInterval now = CACurrentMediaTime();
        if (now - tried >= 1.0) { tried = now; on = (BOOL (*)(UIScreen *))dlsym(RTLD_DEFAULT, "MSBDDockAutoHidesOn"); }   // (the Dock part may load later, or not at all)
    }
    if (loaded) *loaded = on != NULL;
    return on ? on(s) : NO;
}
static BOOL DMDockAutoHidesOn(UIScreen *s) {
    NSString *k = s && s != [UIScreen mainScreen] ? DMDispKeyOfScreen(s) : nil;
    if (!k) return DMDockAutoHides();
    NSNumber *t = gDMDockAutoHideTakenOn[k];
    if (t) return t.boolValue;
    BOOL loaded = NO, v = DMDockAutoHideLiveOn(s, &loaded);
    if (!loaded) return DMDockAutoHides();
    if (!gDMDockAutoHideTakenOn) gDMDockAutoHideTakenOn = [NSMutableDictionary dictionary];
    gDMDockAutoHideTakenOn[k] = @(v);
    if (v) DMSMHookBottomInsets17();
    return v;
}
static BOOL DMDockAutoHidesForIdentity(id identity) {
    if (DMSMIsMainIdentity(identity)) return DMDockAutoHides();
    for (UIScreen *sc in DMDispScreens()) if ([DMSMIdentityOfScreen(sc) isEqual:identity]) return DMDockAutoHidesOn(sc);
    return DMDockAutoHides();
}
// The display a Stage Manager layout pass is for, from its container's size (as DMSMTopBarOf tells the iPad's from a TV's): the iPad's in either turn, else the
// screen of SpringBoard's window scene of that size (a TV's desktop screen); nil when none matches.
static UIScreen *DMSMScreenOfSize(CGSize size) {
    CGSize main = [UIScreen mainScreen].bounds.size;
    if (CGSizeEqualToSize(size, main) || CGSizeEqualToSize(size, CGSizeMake(main.height, main.width))) return [UIScreen mainScreen];
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]]) continue;
            UIScreen *s = ((UIWindowScene *)sc).screen;
            if (s && s != [UIScreen mainScreen] && CGSizeEqualToSize(s.bounds.size, size)) return s;
        }
    } @catch (NSException *e) {}
    return nil;
}
static BOOL DMDockAutoHidesOnSize(CGSize size) { UIScreen *s = DMSMScreenOfSize(size); return s ? DMDockAutoHidesOn(s) : DMDockAutoHides(); }
static void DMDockAutoHideForgetDisplays(void) { [gDMDockAutoHideTakenOn removeAllObjects]; }
static BOOL DMDockAutoHideAnyTakenOn(void) {
    for (NSString *k in gDMDockAutoHideTakenOn) if ([gDMDockAutoHideTakenOn[k] boolValue]) return YES;
    return NO;
}
static BOOL DMDockPartSwitchedOn(void) {   // (the Dock part's own switch in Settings, com.besiktasliseba.dockmagnification tweakEnabled; never set: on)
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPropertyListRef on = CFPreferencesCopyValue(CFSTR("tweakEnabled"), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL partOn = !(on && CFGetTypeID(on) == CFBooleanGetTypeID() && !CFBooleanGetValue((CFBooleanRef)on));
    if (on) CFRelease(on);
    return partOn;
}
// What one display's Dock will answer once the Dock part has read the settings: its own switch, else the iPad's answer (ipadWant: DMDockAutoHideStoredOn),
// with the Dock part on and loaded.
static BOOL DMDockAutoHideWantOn(UIScreen *s, int ipadWant) {
    BOOL loaded = NO; (void)DMDockAutoHideLiveOn(s, &loaded);
    return loaded && DMDockPartSwitchedOn() && DMDispBool(s, "dock", kMSBDAutoHideKey, ipadWant != 0);
}
static int DMDockRoomNow(void) {   // (DockAutoHide.h MSBDRoomNowFrom: switched off or not there, the shown Dock's room -- the re-review's Low 1)
    BOOL loaded = NO; (void)DMDockAutoHideLive(&loaded);
    return MSBDRoomNowFrom(loaded, loaded && DMDockAutoHides(), DMDockPartSwitchedOn(), DMProcessAge());
}
static int DMDockRoomSaved(void) { return MSBDRoomToSave(gDMWindowsRoomPending, DMDockRoomNow()); }
static BOOL DMDockRoomChangedSinceSave(void) { return MSBDRoomAtStart(gDMWindowsRoomPending, DMDockRoomNow()) == MSBDRoomChanged; }
// The switch as stored, with the Dock part on and loaded and its hooks able to act here (DockAutoHide.h MSBDAutoHideCanAct: hooks that could not be made made every
// change of the Dock's settings look like a change of the switch, and re-placed the windows each time -- review 1.8.4 Pass 4 L3): what the Dock part takes
// from the notification (DockAutoHide.h MSBDAutoHideOn), read at once to tell a change.
static int DMDockAutoHideStoredOn(void) {
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPreferencesAppSynchronize(dom);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDAutoHideKey), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL isBool = v && CFGetTypeID(v) == CFBooleanGetTypeID();
    int ours = MSBDAutoHideStored(isBool, isBool && CFBooleanGetValue((CFBooleanRef)v));
    if (v) CFRelease(v);
    CFPropertyListRef on = CFPreferencesCopyValue(CFSTR("tweakEnabled"), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL partOn = !(on && CFGetTypeID(on) == CFBooleanGetTypeID() && !CFBooleanGetValue((CFBooleanRef)on));
    if (on) CFRelease(on);
    BOOL loaded = NO; (void)DMDockAutoHideLive(&loaded);
    return MSBDAutoHideOn(ours) && partOn && loaded && MSBDAutoHideCanAct(DMDockAutoHideHooks());
}
// Stage Manager's own "Dock" tick (SBAppSwitcherDefaults chamoisHideDock: Control Center's Stage Manager options and Settings change it) is kept matching our
// switch both ways while Stage Manager is the engine (DockAutoHide.h MSBDAutoHideSync): the step runs once Stage Manager is up as the engine, at each change of
// the Dock's settings and at each change of Apple's tick (SpringBoard's own observer of it). Only SpringBoard's own getter and setter are used, in their shapes, so
// whatever stands between them and the stored key (TrollPad keeps the tick "shown") is honoured; a write the tick does not take is not repeated for the same
// switch in this SpringBoard (MSBDAutoHideWritesApple), and our switch is never changed for it.
static int gDMAutoHideAppleRefused = -1;   // (our switch's value Apple's tick did not take in this SpringBoard; -1 none)
static BOOL gDMAutoHideSyncing = NO;
static int DMDockAutoHideStoredInt(CFStringRef key) {
    CFPropertyListRef v = CFPreferencesCopyValue(key, CFSTR("com.besiktasliseba.dockmagnification"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL isBool = v && CFGetTypeID(v) == CFBooleanGetTypeID();
    int r = MSBDAutoHideStored(isBool, isBool && CFBooleanGetValue((CFBooleanRef)v));
    if (v) CFRelease(v);
    return r;
}
// The switch changed and no window of the stage is in a layout to place anew (DMDockChangedRelayout): Stage Manager lays its stage out again now, as its own
// observer of its Dock tick makes it do, by asking for the stage's front window again as it is -- its in-app Dock answer and stage area read the switch anew
// (else the Dock stayed as it was until the next window change: A12Z 18.5, TrollPad keeps the tick). Not over Spotlight, nor in Guided Access.
static NSString *DMSMNewestKeyIn(id stage) {   // (the newest window of a stage by its last interaction; nil for none)
    NSString *front = nil; long long newest = LLONG_MIN;
    NSDictionary *map = DMSMStageItemsMap(stage);
    for (id it in map) { long long t = DMSMAttrTimeOr(map[it], 0); if (t > newest) { newest = t; front = DMSMItemKey(it); } }
    return front;
}
static void DMDockAutoHideSMPass(void) {
    if (!DMSMEngine() || DMSMSpotlightHolds() || DMGARefuses(@"the stage laid out again for the Dock")) return;
    NSString *front = gSMIPadDesktopScope > 0 ? DMSMNewestKeyIn(DMSMShownMainStage()) : DMSMFrontWindowKey();   // (1.8.7: the stage the iPad shows, for the iPad's Dock; none at its desktop, as 1.8.6 asked none there)
    if (front.length && DMSMRequestWindow(front, nil, -1)) { DM_FEATURE_MARK("dock-auto-hide-sm-pass"); DMLog(@"[autohide] the stage laid out again for the Dock's new setting"); }
}
// 1.8.7 (per display): the windows a display shows (DMSMWindowKeysOn) in a layout of its desktop -- Fill, a half, a quarter -- read against its room as it is now
// (DMSMUsableAreaForStage, the area its layouts are placed in), by window key; *stageOut the stage they are in. None: the display shows no stage (an empty desktop).
static NSDictionary<NSString *, NSString *> *DMSMLayoutsOnScreen(UIScreen *s, id *stageOut) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    *stageOut = nil;
    NSArray<NSString *> *keys = DMSMWindowKeysOn(s);
    id stage = keys.count ? DMSMStageOf(keys.firstObject) : nil;
    if (!stage) return out;
    *stageOut = stage;
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
    if (CGRectIsEmpty(u) || scr.width < 1.0 || scr.height < 1.0) return out;
    CGRect targets[kMSBDTurnLayoutCount];
    for (int i = 0; i < kMSBDTurnLayoutCount; i++) targets[i] = DMSMLayoutFrameIn(@(kMSBDTurnLayouts[i]), u, scr);
    for (NSString *k in keys) {
        UIView *card = DMSMCardFor(k);
        if (!card.window || !DMSMItemFor(stage, k, nil)) continue;
        CGRect c = [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: s).coordinateSpace];
        int i = MSBDTurnLayoutIndex(CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH), targets, kMSBDTurnLayoutCount, kMSBDTurnLayoutTolerance);
        if (i >= 0) out[k] = @(kMSBDTurnLayouts[i]);
    }
    return out;
}
// Each other display whose Dock's answer changes (its own setting, or the iPad's it follows: ipadWant): its windows in a layout read now against its room as it
// was, the new answer taken once the Dock part has it (0.8 s, after the Dock's own slide), then those windows into the same layouts of the new room, as the
// iPad's are (DMDockChangedRelayout); with none its stage is asked for again as it is, so Stage Manager asks its in-app Dock answer anew. A display showing no
// stage (an empty desktop) only takes the new answer. Not over Spotlight, nor in Guided Access. Each later step looks the display and its stage up again
// (review of 1.8.7): unplugged in between, or its screen made anew, it is skipped (no answer kept for a display that went, no layout asked on a display
// identity that no longer exists, in the middle of Stage Manager's own move); its windows are placed in the stage it shows then, on that display only.
static UIScreen *DMDockAutoHideScreenStill(NSArray *c) {   // (the display's desktop screen now, if it is still the one read: else nil)
    UIScreen *now = DMDispDesktopScreen(c[0], DMDispScreens());
    return now && now == c[1] ? now : nil;
}
static void DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why) {
    if (!gDMDockAutoHideTakenOn.count) return;
    NSMutableArray<NSArray *> *changed = [NSMutableArray array];   // [display key, screen, stage or NSNull, layouts]
    NSArray<UIScreen *> *screens = DMDispScreens();
    for (NSString *k in [gDMDockAutoHideTakenOn.allKeys copy]) {
        UIScreen *s = DMDispDesktopScreen(k, screens);
        if (!s) { [gDMDockAutoHideTakenOn removeObjectForKey:k]; continue; }   // (not connected now: asked again when it is)
        BOOL want = DMDockAutoHideWantOn(s, ipadWant);
        if (want == [gDMDockAutoHideTakenOn[k] boolValue]) continue;
        id stage = nil;
        NSDictionary *layouts = DMSMEngine() ? DMSMLayoutsOnScreen(s, &stage) : @{};
        [changed addObject:@[k, s, stage ?: [NSNull null], layouts]];
        DM_FEATURE_MARK("dock-auto-hide-display");
        DMLog([NSString stringWithFormat:@"[autohide] %@: the Dock of %@ %@; its windows in a layout %@", why, k, want ? @"hides itself now" : @"stays now", layouts]);
    }
    if (!changed.count) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        for (NSArray *c in changed) {
            UIScreen *s = DMDockAutoHideScreenStill(c);
            if (!s) { DMLog([NSString stringWithFormat:@"[autohide] %@: went before its Dock's answer was taken: skipped", c[0]]); continue; }
            BOOL loaded = NO, v = DMDockAutoHideLiveOn(s, &loaded);
            if (!loaded) continue;
            gDMDockAutoHideTakenOn[c[0]] = @(v);
            if (v) DMSMHookBottomInsets17();
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (!DMSMEngine() || DMSMSpotlightHolds() || DMGARefuses(@"a display's windows laid out again for its Dock")) return;
            for (NSArray *c in changed) {
                NSDictionary *layouts = c[3];
                if (c[2] == [NSNull null]) continue;   // (it showed no stage: only the answer)
                UIScreen *s = DMDockAutoHideScreenStill(c);
                NSArray<NSString *> *keys = s ? DMSMWindowKeysOn(s) : nil;
                id stage = keys.count ? DMSMStageOf(keys.firstObject) : nil;   // (the stage it shows now, read as at the start)
                id identity = s ? DMSMIdentityOfScreen(s) : nil;
                if (!stage || !identity || ![DMSMStageDisplayIdentity(stage) isEqual:identity]) {
                    DMLog([NSString stringWithFormat:@"[autohide] %@: %@: its windows left as they are", c[0], s ? @"it shows no stage of its own now" : @"it went"]);
                    continue;
                }
                if (layouts.count) DMSMApplyLayoutsIn(layouts, stage);
                else { NSString *front = DMSMNewestKeyIn(stage); if (front.length) DMSMRequestWindow(front, nil, -1); }
                DMLog([NSString stringWithFormat:@"[autohide] %@: its windows follow its Dock (%@)", c[0], layouts.count ? @"into the same layouts" : @"the stage laid out again"]);
            }
        });
    });
}
static void DMDockAutoHideSyncSM(NSString *why) {
    if (gDMAutoHideSyncing || !DMSMEngine()) return;
    if (!MSBDAutoHideCanAct(DMDockAutoHideHooks())) {   // (the Dock part's hooks could not be made here: our switch can't act, Apple's tick is left as it is -- L3)
        static BOOL told = NO;
        if (!told) { told = YES; DMLog(@"[autohide] the Dock's hooks are not in place here: Stage Manager's Dock tick is left as it is"); }
        return;
    }
    id sd = DMSwitcherDefaults();
    SEL get = NSSelectorFromString(@"chamoisHideDock"), set = NSSelectorFromString(@"setChamoisHideDock:");
    if (![sd respondsToSelector:get] || ![sd respondsToSelector:set]) return;   // (no Stage Manager Dock tick on this iPadOS: our switch alone)
    gDMAutoHideSyncing = YES;
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPreferencesAppSynchronize(dom);
    int ours = DMDockAutoHideStoredInt(CFSTR(kMSBDAutoHideKey)), synced = DMDockAutoHideStoredInt(CFSTR(kMSBDAutoHideSyncedKey));
    int apple = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get) ? 1 : 0;
    int step = MSBDAutoHideSync(ours, apple, synced), after = apple;
    if (MSBDAutoHideWritesApple(step, ours, gDMAutoHideAppleRefused)) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(sd, set, (BOOL)MSBDAutoHideTickFor(ours));
        after = ((BOOL (*)(id, SEL))objc_msgSend)(sd, get) ? 1 : 0;
        gDMAutoHideAppleRefused = MSBDAutoHideRefused(ours, after);
        DM_FEATURE_MARK("dock-auto-hide-sm-tick-written");
        DMLog([NSString stringWithFormat:@"[autohide] %@: Stage Manager's Dock tick set to %@ for our switch%@%@", why, MSBDAutoHideTickFor(ours) ? @"hide" : @"show",
               ours < 0 ? @" (never set: off; the first run only)" : @"",
               gDMAutoHideAppleRefused >= 0 ? @"; it reads back as before (kept so here, as TrollPad does): our switch stays, the Dock hides by our own answer" : @""]);
    }
    int value = MSBDAutoHideSyncedValue(ours, apple, step, after);
    BOOL wrote = NO;
    if (step == MSBDAutoHideSetOurs) {
        CFPreferencesSetValue(CFSTR(kMSBDAutoHideKey), apple ? kCFBooleanTrue : kCFBooleanFalse, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        wrote = YES;
        DM_FEATURE_MARK("dock-auto-hide-follows-sm-tick");
        DMLog([NSString stringWithFormat:@"[autohide] %@: our switch follows Stage Manager's Dock tick: %@", why, apple ? @"on" : @"off"]);
    }
    if (synced != value) {
        CFPreferencesSetValue(CFSTR(kMSBDAutoHideSyncedKey), value ? kCFBooleanTrue : kCFBooleanFalse, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        wrote = YES;
    }
    if (wrote) CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDMAutoHideSyncing = NO;
    if (step == MSBDAutoHideSetOurs) notify_post("com.besiktasliseba.dockmagnification/prefsChanged");   // (the Dock part reads it; Settings shows it the next time)
}
// While Stage Manager is the engine and on (DMStageManagerWatch, every 0.4 s): the first step once, and Apple's change observer from then on (kept for this
// SpringBoard; it asks only while Stage Manager is the engine).
static void DMDockAutoHideSMTick(BOOL smOn) {
    static BOOL started = NO;
    if (started || !smOn) return;
    started = YES;
    DMDockAutoHideSyncSM(@"Stage Manager is the engine");
    id sd = DMSwitcherDefaults();
    SEL obs = NSSelectorFromString(@"observeDefaults:onQueue:withBlock:");
    if (![sd respondsToSelector:obs]) return;
    static id observer;   // (kept: the observer lives as long as it is held)
    observer = ((id (*)(id, SEL, id, id, id))objc_msgSend)(sd, obs, @[@"chamoisHideDock"], dispatch_get_main_queue(), ^{ DMDockAutoHideSyncSM(@"Stage Manager's Dock tick changed"); });
    DMLog([NSString stringWithFormat:@"[autohide] Stage Manager's Dock tick watched (%@)", observer ? NSStringFromClass([observer class]) : @"no observer"]);
}
// (the Dock's thickness as drawn, taken once measured again unchanged 0.3 s later, the thicker of the two meanwhile; while it is away, where it last was. Its own
//  changes -- its recents, Apple's App Library icon, a Handoff tile -- are followed, and the windows with them (DMDockSideThicknessChanged); before, the thickest
//  seen stood until our own next change, 17.5 F3 / A12Z F5, 1.8.2.2 (DockSide.h MSBDDockSideStripStep). A Dock standing at the other side is away for this one:
//  at a Position change the Dock part may have moved it before the windows' layouts are read against the old side, regression 1.8.2.1 F1)
static double gDMDockSideStrip = 0;
static double gDMDockSideStripHeld = -1.0;   // (> 0: the strip the windows' layouts are read against before a change of thickness is followed)
static MSBDDockStripState gDMDockStrip = { 0, -1.0, 0, 0 };   // (DockSide.h MSBDDockSideStripStep; placed: set by DMDockPositionMoved, below)
static double gDMDockSideStripUsed = 0;   // (the strip the last look gave the desktop: what a placement just made stands against)
static void DMDockSideThicknessChanged(double was, double now, int side);
static double DMDockSideStripNow(CGSize screen, int side) {
    if (gDMDockSideStripHeld > 0) return gDMDockSideStripHeld;
    double measured = -1.0; BOOL other = NO;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || fabs(w.bounds.size.width - screen.width) >= 0.5 || fabs(w.bounds.size.height - screen.height) >= 0.5) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"]) {
                if (!v.hidden && CGAffineTransformIsIdentity(v.transform)) {
                    CGRect r = [v convertRect:v.bounds toView:w];
                    double m = MSBDDockSideStripOf(r, screen, side);
                    if (m > 0) measured = m; else if (MSBDDockSideStripOf(r, screen, side == MSBDDockLeft ? MSBDDockRight : MSBDDockLeft) > 0) other = YES;
                }
                continue;
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    // (measured afresh at another Position or side only. A change of ours that leaves the Dock where it is -- Icon Size, the gap, the apps it shows -- is a change
    //  of thickness as its own are, taken and followed below: before, every Dock setting started the strip over, so the windows had to be placed for each one,
    //  thicker or not, code review 1.8.2.2, 3)
    static unsigned seenPlace = 0; static int seenSide = 0;
    MSBDDockStripState *st = &gDMDockStrip;
    if (seenPlace != gDMDockPlaceGen || seenSide != side) { seenPlace = gDMDockPlaceGen; seenSide = side; gDMDockSideStrip = 0; st->settled = 0; st->cand = -1.0; st->placed = 0; }
    if (measured > 0) {
        int event = MSBDStripSame; double was = 0;
        double use = MSBDDockSideStripStep(st, measured, CACurrentMediaTime(), MAX(DMSpringBoardDockHeight(), 60.0), &event, &was);
        gDMDockSideStrip = st->settled;
        if (event == MSBDStripCandidate) DMLayoutNoteHold(1.0);   // (the windows' layouts stay the old desktop's while the new thickness is confirmed)
        else if (event == MSBDStripChanged) {
            // (held here, in the look that took it: that look may be a note pass's own -- DMNoteWindowLayouts measures the desktop it notes against --, and the
            //  follow's hold a turn of the run loop later came after that pass had noted the windows against the new desktop: a Fill window 15.6 pt short of the
            //  new Fill was in no layout and stayed short, a right half a thicker Dock pushed was only kept out over the left one. Code review 1.8.2.2, 1)
            DMLayoutNoteHold(2.4);
            double now = st->settled; int s = side; dispatch_async(dispatch_get_main_queue(), ^{ DMDockSideThicknessChanged(was, now, s); });
        }
        gDMDockSideStripUsed = use;
        return use;
    }
    if (other && DMTestFlag("/tmp/macstatusbar-debug")) {   // (debug: the Dock part and ours apart for a moment, once per change and side)
        static unsigned loggedGen = 0; static int loggedSide = -1;
        if (loggedGen != gDMDockGen || loggedSide != side) {
            loggedGen = gDMDockGen; loggedSide = side;
            DMLog([NSString stringWithFormat:@"[dockside] the %@ side's strip asked while the Dock stands at the other side: %.1f pt, %@", side == MSBDDockLeft ? @"left" : @"right",
                   gDMDockSideStrip > 0 ? gDMDockSideStrip : MAX(DMSpringBoardDockHeight(), 60.0), gDMDockSideStrip > 0 ? @"as last seen there" : @"SpringBoard's figure"]);
        }
    }
    gDMDockSideStripUsed = gDMDockSideStrip > 0 ? gDMDockSideStrip : MAX(DMSpringBoardDockHeight(), 60.0);   // (not seen yet: SpringBoard's figure)
    return gDMDockSideStripUsed;
}
static CGRect DMDockSideDesktopOf(CGSize shape, int side) {   // (shape: the screen now, or the other turn of it: where the Dock last was)
    if (DMDockAutoHides()) {   // (the Dock hiding itself at its side: no strip kept, the desktop as wide as the screen -- DockAutoHide.h, the room it leaves)
        CGFloat top = DMTopLimit();
        return CGRectMake(0.0, top, shape.width, MAX(200.0, shape.height - top));
    }
    CGSize screen = [UIScreen mainScreen].bounds.size;
    double strip = CGSizeEqualToSize(shape, screen) ? DMDockSideStripNow(shape, side) : (gDMDockSideStrip > 0 ? gDMDockSideStrip : MAX(DMSpringBoardDockHeight(), 60.0));
    return MSBDDockSideDesktop(shape, side, strip, DMTopLimit());
}
static CGRect DMUsableArea(void) {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    { int dockSide = DMDockSideNow(screen); if (dockSide) return DMDockSideDesktopOf(screen, dockSide); }   // (the Dock at a screen side: above)
    if (DMDockAutoHides()) {   // (the Dock hiding itself: the desktop down to the screen's bottom edge, DockAutoHide.h, the room it leaves -- nothing measured meanwhile)
        CGFloat top = DMTopLimit();
        return CGRectMake(0.0, top, screen.width, MAX(200.0, screen.height - top));
    }
    // Landscape assumes the Dock's top is at most 84 pt above the bottom edge (and moves up if it is higher). In portrait the Dock is
    // shorter than that, which left a strip of unused screen above it: there the Dock's real top is used.
    BOOL portrait = screen.width < screen.height;
    CGFloat dockTop = portrait ? screen.height : screen.height - 84.0;
    BOOL foundDock = NO;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            [stack addObjectsFromArray:v.subviews];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"] && !v.hidden) {
                CGRect r = [v.superview convertRect:v.frame toView:w];
                // the Dock's real top (not a guess): tiles end right above it. While a full-screen app is in front the Dock waits BELOW the screen
                // (y ~1035 in portrait): that is not where it will be, so then the last top it had on the screen in this shape is used (before, a
                // re-tile behind a full-screen app made the tiles reach the bottom edge of the screen, under the Dock).
                // (a Dock drawn scaled -- magnified, or mid-animation -- is not its real size: not measured)
                // (and laid out for this screen shape: right after a turn the platter can still have the other shape's frame -- 939 pt wide, its top at 699
                //  in a 768 x 1024 portrait screen, iPad 2 4 Oct 11:48 -- and that top was learnt as portrait's tallest Dock: the Fit tiles stopped 270 pt
                //  above the real Dock until a respring; 1.3.5 logic test M2)
                BOOL thisShape = r.size.width <= screen.width + 0.5 && CGRectGetMinX(r) >= -0.5 && CGRectGetMaxX(r) <= screen.width + 0.5 && fabs(w.bounds.size.width - screen.width) < 0.5 && fabs(w.bounds.size.height - screen.height) < 0.5;
                if (thisShape && r.size.width > 100.0 && r.origin.y > screen.height * 0.6 && r.origin.y < screen.height - 10.0 && CGAffineTransformIsIdentity(v.transform) && r.size.height < screen.height * 0.14) {
                    dockTop = r.origin.y; foundDock = YES;
                    static CGFloat loggedTop = -1;
                    if (fabs(loggedTop - dockTop) > 0.25 && DMTestFlag("/tmp/macstatusbar-debug")) {   // (debug: what the Dock measured as)
                        loggedTop = dockTop;
                        CALayer *pl = v.layer.presentationLayer;
                        DMLog([NSString stringWithFormat:@"[usable] Dock top %.2f: platter frame %@ in window, own frame %@ transform %@ (presentation %@), window %@ transform %@ alpha %.2f hidden %d",
                               dockTop, NSStringFromCGRect(r), NSStringFromCGRect(v.frame), NSStringFromCGAffineTransform(v.transform), pl ? NSStringFromCGRect(pl.frame) : @"-",
                               NSStringFromCGRect(w.frame), NSStringFromCGAffineTransform(w.transform), w.alpha, w.hidden]);
                    }
                }
            }
        }
    }
    static CGFloat lastDockTopP = 0, lastDockTopL = 0;
    // The Dock's height changes with the number of icons it shows (its recents: each app opened as a window can add one; iPad 2 portrait 73.8 or
    // 66.4 pt), so the usable area measured a moment apart gave two heights (tiles 919.2 / 926.6 tall): a window was placed with one and its
    // place checked with the other ("put back" moves, a tile 7 pt shorter than its neighbour). The tallest Dock seen in this screen shape is used, so
    // every layout agrees and no window ever reaches under the Dock.
    // (A top is only taken as the standard once it is measured again 0.3 s or more later with the screen unchanged: a Dock measured right at a turn
    //  -- iPad 2, 23:57:42: 96.9 pt tall, top 650.6 instead of 661.5 -- was kept until the next respring and every landscape layout ended 11 pt above
    //  the Dock, logic test 1.0.8. Until then the Dock as measured now is used, so no window reaches under it.)
    static CGFloat tallestTopP = 0, tallestTopL = 0, candTop = -1; static CFTimeInterval candAt = 0; static CGSize candScreen = {0, 0};
    // (the tallest Dock is only kept while the Dock is the same Dock: adding or removing its own apps, or changing its size or gap, makes it a new
    //  height for good -- iPad 2, 29 Sep: apps added to the Dock made it smaller, and the windows kept ending above the old, taller Dock until a respring)
    static unsigned seenGen = 0;
    if (seenGen != gDMDockGen) { seenGen = gDMDockGen; tallestTopP = tallestTopL = 0; candTop = -1; lastDockTopP = lastDockTopL = 0; }
    if (foundDock) {
        CGFloat *tallest = portrait ? &tallestTopP : &tallestTopL;
        CFTimeInterval tnow = CACurrentMediaTime();
        if (*tallest <= 0 || dockTop < *tallest - 0.25) {
            if (fabs(candTop - dockTop) <= 0.25 && CGSizeEqualToSize(candScreen, screen) && tnow - candAt >= 0.3) {
                if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[usable] %@: Dock top %.2f (was %.2f) seen again: the layouts end above it from now on", portrait ? @"portrait" : @"landscape", dockTop, *tallest]);
                *tallest = dockTop; candTop = -1;
            } else if (fabs(candTop - dockTop) > 0.25 || !CGSizeEqualToSize(candScreen, screen)) { candTop = dockTop; candAt = tnow; candScreen = screen; }
        }
        if (*tallest > 0) dockTop = MIN(dockTop, *tallest);
    }
    if (foundDock) { if (portrait) lastDockTopP = dockTop; else lastDockTopL = dockTop; }
    else if (portrait ? lastDockTopP > 0 : lastDockTopL > 0) dockTop = portrait ? lastDockTopP : lastDockTopL;   // (the Dock is away: where it last was)
    else if (DMSpringBoardDockHeight() > 20.0) dockTop = screen.height - DMSpringBoardDockHeight();   // not measured yet: SpringBoard's own figure (valid while the Dock is away)
    else if (portrait) dockTop = screen.height - 84.0;   // no figure at all: the old guess
    CGFloat top = DMTopLimit(), side = 0.0, gapToDock = 2.0;   // the desktop reaches the screen's side edges (so do the layouts, DMLayoutFrameInArea), starts flush under the status bar (24 pt; 0 while it hides itself) and ends just above the Dock
    return CGRectMake(side, top, screen.width - 2.0 * side, MAX(200.0, dockTop - gapToDock - top));
}
// Is the floating Dock on the screen now? (Behind a full-screen app it waits below the bottom edge.)
static BOOL DMDockOnScreen(void) {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            [stack addObjectsFromArray:v.subviews];
            if (![NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"] || v.hidden || v.alpha < 0.01) continue;
            CGRect r = [v.superview convertRect:v.frame toView:w];
            if (r.size.width > screen.width + 0.5 || CGRectGetMaxX(r) > screen.width + 0.5) continue;   // (the other screen shape's frame, mid-turn: DMUsableArea)
            if (r.size.width > 100.0 && r.origin.y > screen.height * 0.6 && r.origin.y < screen.height - 10.0) return YES;
        }
    }
    return NO;
}
static CGFloat DMDockCenterX(void) {   // where the middle of the Dock is (the screen's middle when it cannot be measured)
    CGFloat centre = [UIScreen mainScreen].bounds.size.width / 2.0;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            [stack addObjectsFromArray:v.subviews];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"] && !v.hidden) {
                CGRect r = [v.superview convertRect:v.frame toView:w];
                if (r.size.width > 100.0) centre = CGRectGetMidX(r);
            }
        }
    }
    return centre;
}
static CGRect DMLayoutFrameWindow(NSString *name);
static CGRect DMLayoutFrame(NSString *name) { return DMA5StageFromWindow(DMLayoutFrameWindow(name)); }   // (Aerial 5.x: the stage that draws that window)
static CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
static CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
static CGRect DMLayoutFrameWindow(NSString *name) { return DMWindowSlotInArea(name, DMUsableArea(), [UIScreen mainScreen].bounds.size); }
// Every layout reaches the edges of the desktop it is cut from (KT, 31 Oct, replacing the 26 pt side margin of 1.4.1 L-3 option A): Fill, the halves,
// the quarters and Fit to Window's tiles touch the screen's side edges, start right under the menu bar and end where the usable area ends above the
// Dock (DMUsableArea) -- on every engine, in Stage Manager's stage areas and on the TV; only the gap between tiles stays (g below). The engines'
// own limits are dealt with where they are (Stage Manager iPadOS 17+: DMSMHookEdgeReach17).
// The gap between tiles: 6 pt on every engine (KT, 31 Oct: smaller than the 10 pt before; even, so the halves of an even screen width are equal),
// exactly that much -- the right and bottom tiles start g after the left and top ones and take the rest (a fractional usable height made the
// bottom gap up to 1.5 pt wider when both halves were cut alike).
static const CGFloat kLayoutTileGap = 6.0;
static CGFloat DMCenterTopFor(CGSize screen) {   // the middle place's top on that screen: 12 pt under the menu bar (36 on a 24 pt bar), the TV's too
    CGSize main = [UIScreen mainScreen].bounds.size;
    return CGSizeEqualToSize(screen, main) || CGSizeEqualToSize(screen, CGSizeMake(main.height, main.width)) ? MSBDMenuBarCenterTop(DMMenuBarHeight()) : MSBDMenuBarCenterTop(DMTVBarHeight());
}
static CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) {   // (u: the usable desktop of that screen -- the iPad's, or the TV's)
    CGFloat g = kLayoutTileGap;
    CGFloat halfW = floor((u.size.width - g) / 2.0), halfH = floor((u.size.height - g) / 2.0);
    CGFloat rightX = u.origin.x + halfW + g, bottomY = u.origin.y + halfH + g;
    CGFloat rightW = CGRectGetMaxX(u) - rightX, bottomH = CGRectGetMaxY(u) - bottomY;   // (the far tiles take the rest: their outer edges are the area's)
    if ([name isEqualToString:@"fill"]) return u;
    if ([name isEqualToString:@"center"]) return MSBDWindowCenterIn(u, screen, DMCenterTopFor(screen));   // (common/WindowSize.h: Window Size's Default too)
    if ([name isEqualToString:@"left"]) return CGRectMake(u.origin.x, u.origin.y, halfW, u.size.height);
    if ([name isEqualToString:@"right"]) return CGRectMake(rightX, u.origin.y, rightW, u.size.height);
    if ([name isEqualToString:@"top"]) return CGRectMake(u.origin.x, u.origin.y, u.size.width, halfH);
    if ([name isEqualToString:@"bottom"]) return CGRectMake(u.origin.x, bottomY, u.size.width, bottomH);
    if ([name isEqualToString:@"topleft"]) return CGRectMake(u.origin.x, u.origin.y, halfW, halfH);
    if ([name isEqualToString:@"topright"]) return CGRectMake(rightX, u.origin.y, rightW, halfH);
    if ([name isEqualToString:@"bottomleft"]) return CGRectMake(u.origin.x, bottomY, halfW, bottomH);
    if ([name isEqualToString:@"bottomright"]) return CGRectMake(rightX, bottomY, rightW, bottomH);
    // sizes: centred in the usable area. Small and Large are Window Size's own windows (common/WindowSize.h, one definition: the Window menu's Large
    // was 86% x 92% of the area, Window Size's 92% x 96%); Medium a share of the area.
    if ([name isEqualToString:@"small"]) return MSBDWindowSizeShapeIn(MSBDWindowSizeSmall, u, screen, DMCenterTopFor(screen));
    if ([name isEqualToString:@"large"]) return MSBDWindowSizeShapeIn(MSBDWindowSizeLarge, u, screen, DMCenterTopFor(screen));
    if ([name isEqualToString:@"medium"]) return MSBDWindowShareIn(u, 0.66, 0.74);
    return CGRectNull;
}
// A layout's place for a window of the engines (Aerial, Zetsu, MilkyWay4: DMLayoutFrame -- the Window menu's layouts, Fit to Window's tiles, the
// default place): the slot as every layout cuts it, but never smaller than a window may be (WindowMinSize.h, as Stage Manager's, 1.7.0) -- a tile
// too small keeps its own sides and grows over its neighbour, as DMSMLayoutFrameIn keeps Stage Manager's minimum width. On our iPads no tile is
// that small (WindowMinSize.h); a smaller screen's quarters are. Our native windows and Stage Manager keep DMLayoutFrameInArea itself (their own
// minimums: NativeWindow.h's minSize, DMSMLayoutFrameIn).
static CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen) {
    CGRect r = DMLayoutFrameInArea(name, u, screen);
    if (CGRectIsNull(r) || CGRectIsNull(u)) return r;
    CGRect m = MSBDWindowMinSlot(r, MSBDWindowKeepForLayout(name.UTF8String), u);
    if (CGRectEqualToRect(m, r)) return r;
    DM_FEATURE_MARK("window-min-size-layouts");
    static NSMutableSet *told; if (!told) told = [NSMutableSet set];
    NSString *k = [NSString stringWithFormat:@"%@ %@", name, NSStringFromCGRect(u)];
    if (![told containsObject:k]) {
        [told addObject:k];
        DMLog([NSString stringWithFormat:@"[minsize] layout %@ would be %@, smaller than a window may be: %@ (its own sides kept, over its neighbour)", name, NSStringFromCGRect(r), NSStringFromCGRect(m)]);
    }
    return m;
}
// ---- Window Size (Settings > Windows & Multitasking, 1.8.0 item 4, KT 2 Nov): the size a new window opens at, on every engine ----
// Where a window opens that has no place of its own -- an app's first window, its next one once the app has quit (AppExitForget forgets the
// place), a full-screen app sent to a window it never had --: Aerial (DMWindowedLaunch, and DMCascadeStage for the windows Aerial opens itself),
// Zetsu (DMZetsuAdopt), MilkyWay4 (DMEnlargeNewWindow), the green light's way back from full screen (DMWindowLayout), Fit to Window's No Fit
// (DMNoFitFrame); our Stage Manager engine the same through DMSMNewWindowFrameIn (DMSMJoinAttributes). Default (never written): the middle place as
// before; Small and Large: common/WindowSize.h. A window back where it last was keeps that place (1.7.5 item 13): it is never asked for here.
static int gWindowSizeChoice = MSBDWindowSizeDefault;   // (the stored windowSize: DMLoadPrefs)
// New Windows Open at Fill (Settings > Windows & Multitasking, 1.8.3 item 2; KeyPilot's author's design, off unless switched on): a window that
// opens without a place of its own opens at the Fill layout instead of Window Size's size, applied where it joins or is adopted (the windowed launch,
// Aerial's cascade, Zetsu's and MilkyWay4's new window, the Stage Manager join), never on a layout pass; Fit to Window leaves it out (no side
// question). common/WindowSize.h MSBDNewWindowAtFill.
static BOOL gNewWindowsFill = NO;   // (the stored newWindowsFill: DMLoadPrefs)
// App Window Sizes (Settings > Windows & Multitasking > Window Size > App Window Sizes, 1.8.8, KT 12 Nov): a launch size of its own per app --
// Small, Medium (the middle place, as Window Size's Default), Large, Fill or iPhone -- which wins over Window Size and New Windows Open at Fill for
// exactly the windows they size (a window that opens with no place of its own), applied where it opens, never on a layout pass; the window stays
// freely resizable. common/AppWindowSize.h (the rule, Mac-tested), design-1.8.8-app-sizes.md. Stored in this domain as one dictionary,
// appWindowSizes (bundle id -> "small" / "medium" / "large" / "fill" / "iphone"), read live with the other preferences (DMAppSizesLoad).
// A piece of the crash guard (tools/crashmap-rules.txt, appWindowSizes): skipped, no app has a size of its own and every window opens as in 1.8.7.
#define MSBD_APP_SIZES_PIECE "appWindowSizes"
static NSDictionary *gAppSizes = nil;   // (the table, bundle id -> its choice: MSBDAppSizesRead's, through the read rule; from the first read on never nil, an absent key an empty table)
static BOOL gAppSizesRead = NO;   // (the first read since the start has set gAppSizes: only a later read compares, so a respring forgets no place)
static NSMutableSet<NSString *> *gAppSizeForgotten;   // (the apps whose places a change forgot since the start: DMRestoreLastFrames does not bring theirs back)
static BOOL DMAppSizesSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped(MSBD_APP_SIZES_PIECE); return s != 0; }
// The app's own size (MSBDAppSize...), or none (MSBDAppSizeNone): no entry, no bundle, or the crash guard's piece off. Asked only where a window opens.
static int DMAppSizeOf(NSString *bundle) {
    if (![bundle isKindOfClass:[NSString class]] || !bundle.length || !gAppSizes.count || DMAppSizesSkipped()) return MSBDAppSizeNone;
    return MSBDAppSizeIn((__bridge CFDictionaryRef)gAppSizes, (__bridge CFStringRef)bundle);
}
static BOOL gKeepCoveredInFront = NO;   // (the stored keepCoveredInFront, Keep Covered Windows in Front, 1.8.4.1 item 7: DMLoadPrefs; KeepCovered.h)
// Window Tiling Keys (Settings > Keyboard, 1.8.3 item 3, off unless switched on): WindowKeys.h, at the end.
static BOOL gWindowKeysOn = NO;   // (the stored windowTilingKeys, never set on: DMLoadPrefs)
// Double-Tap a Title Bar to (Settings > Windows & Multitasking, 1.8.3 item 8): TitleBarRule.h / TitleBarTap.h. Never set: Zoom, as macOS.
static int gTitleDoubleTap = kMSBDTitleNeverSet;   // (the stored titleBarDoubleTap: DMLoadPrefs; never set: nothing on app windows, Zoom on ours, TitleBarRule.h)
// The whole window, our title bar on top, on the iPad's screen, for what opens (choice: Window Size's Default, Small or Large -- an app at Medium
// opens Default --, or App Window Sizes' iPhone; MSBDOpeningSize's answer but Fill, which is the Fill layout). Default is the middle place, the
// center layout; Small and Large Window Size's own windows (1.8.7's exactly); iPhone the phone held upright under our 24 pt bar, never under the
// engines' minimum (common/AppWindowSize.h MSBDWindowPhoneIn), in the same desktop under the menu bar.
static CGRect DMNewWindowFrameWindowAt(int choice) {
    if (choice == MSBDWindowSizeDefault) return DMLayoutFrameWindow(@"center");
    DM_FEATURE_MARK("window-size-open");
    CGSize scr = [UIScreen mainScreen].bounds.size;
    // (in the desktop under the menu bar also while the auto-hiding bar is hidden -- DMUsableArea's top is 0 then --, as Stage Manager's new window
    //  is (DMSMNewWindowDesk): the same window on every engine)
    CGRect u = DMUsableArea(); CGFloat bar = DMMenuBarHeight();
    if (CGRectGetMinY(u) < bar) u = CGRectMake(u.origin.x, bar, u.size.width, MAX(100.0, CGRectGetMaxY(u) - bar));
    if (choice == kMSBDOpenIPhone) { DM_FEATURE_MARK("app-window-size-iphone"); return MSBDWindowPhoneIn(u, kMSBDWindowBarHeight, MSBDWindowMinSize()); }
    return MSBDWindowSizeFrameIn(choice, u, scr, DMCenterTopFor(scr), MSBDWindowMinSize());
}
static CGRect DMNewWindowFrame(void) { return DMA5StageFromWindow(DMNewWindowFrameWindowAt(gWindowSizeChoice)); }   // (Window Size's window, the engine's frame: Aerial 5.x's stage, else the window)
// Where a window that opens with no place of its own goes (the engine's frame), for the app it is of: the app's own size (App Window Sizes, 1.8.8),
// else the Fill layout with New Windows Open at Fill, else Window Size's window -- common/AppWindowSize.h MSBDOpeningSize; with no entry (or no
// bundle) 1.8.7's frame on every input. The windowed launch, the green light's way back for a window that never had a place (or whose place a size
// change forgot), Aerial's cascade, Aerial 5.x's warm start, Zetsu's and MilkyWay4's new window; Stage Manager's join: DMSMJoinAttributes. Window
// Size's other uses (No Fit's window, a window put back at the standard place, the side question's launches) stay Window Size's (DMNewWindowFrame).
static CGRect DMOpeningWindowFrameFor(NSString *bundle) {
    int app = DMAppSizeOf(bundle), s = MSBDOpeningSize(app, gWindowSizeChoice, gNewWindowsFill);
    if (MSBDAppSizeValid(app)) DM_FEATURE_MARK("app-window-size-open");
    if (s == kMSBDOpenFill) {
        DM_FEATURE_MARK("new-windows-fill");
        return DMLayoutFrame(@"fill");
    }
    return DMA5StageFromWindow(DMNewWindowFrameWindowAt(s));
}
// Puts the active app's window at a layout, smoothly. A window slides and resizes there; a full-screen app is first turned into
// a window (the usual green-button transition) that opens straight at that place and size.
static NSMutableArray<NSString *> *gFitGroup = nil;   // apps whose windows Fit to Window tiles, newest first (at most four)
static NSMutableDictionary<NSString *, NSString *> *gFitSlots = nil;   // bundle id -> the slot (layout name) of its tile
static void DMFitGroupForget(NSString *bundleID) {
    if (!bundleID.length) return;
    [gFitGroup removeObject:bundleID]; [gFitSlots removeObjectForKey:bundleID];
    UIView *s = DMStageForBundle(bundleID);   // (placed by the user: a regular window, no longer one that opened on its own -- 1.8.8 H2)
    if (s) objc_setAssociatedObject(s, kStageFitAloneKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// The same with the Stage Manager engine, for a window placed by the user (a Window menu layout, the window keys, the window API, a title bar's
// double tap): its tile goes and it is a regular window over the tiles, as the other engines leave it (gSMFitLoose: Fit keeps it where it was put
// at a turn or a minimize, and it joins the tiles again with the next window that opens with room -- SMFitPlan.h DMSMFitTakingPart, the other
// engines' DMCascadeStage rule: every open window takes part, also one given a layout by hand). The other tiles keep theirs. Before, Fit put it
// back into its old tile at its next look: Clock tiled left with Globe-Control-Left was in its Fit half on the right again after a turn (iPad 2,
// 16.7.7, 7 Nov); and then (review 1.8.3 P2-1) it was made a No Fit window for good, which the next window left out. A No Fit window stays one.
// A key of the app's (its front window not known): the app's newest window, the one the layout moved -- not every window of the app.
static NSString *DMSMWindowKeyOf(NSString *key) {
    if (!DMSMKeyIsApp(key)) return key;
    id it = DMSMItemFor(DMSMStageOf(key), key, nil);
    NSString *k = it ? DMSMItemKey(it) : nil;
    return k.length ? k : key;
}
static void DMSMFitLetGo(NSString *key) {
    if (!key.length || !DMFitEnabled()) return;
    key = DMSMWindowKeyOf(key);
    if (DMSMKeySetHas(gSMFreeWindows, key)) return;   // (No Fit's: it stays out)
    BOOL tiled = NO;
    for (NSString *k in [gSMFitSlots allKeys]) if ([k isEqualToString:key] || DMSMKeyCovers(k, key)) { [gSMFitSlots removeObjectForKey:k]; tiled = YES; }
    if (DMSMKeySetHas(gSMFitLoose, key)) return;
    if (!gSMFitLoose) gSMFitLoose = [NSMutableSet set];
    [gSMFitLoose addObject:key];
    DMLog([NSString stringWithFormat:@"[sm] Fit to Window: %@ placed by the user -- %@a regular window over the tiles, it joins them again with the next window that opens", DMSMKeyText(key), tiled ? @"out of its tile, " : @""]);
}
// The default slots for n windows, newest first: two are the halves, three are a left half with the right half split, four are the quarters.
static NSArray<NSString *> *DMDefaultSlotNames(NSUInteger n) { return MSBDFitDefaultTiles(n); }   // (FitPlan.h: one list with the rule)
// The group tiled afresh in the default tiles, newest first, no tile kept: Fit to Window switched on with windows open (DMTileOpenWindows), a
// desktop that comes back with Fit switched on while it was away (MacSwitcher.h).
static void DMAssignDefaultSlots(void) { gFitSlots = [MSBDFitPlanKeepingPlaces(gFitGroup, nil) mutableCopy]; }
// The group's tiles once it changed -- a window closed or left, or one joined (fresh: that window, which takes the first tile) --: every window
// that stays keeps its place, as on every engine (FitPlan.h MSBDFitPlanKeepingPlaces: one window fills, the others grow into the space that
// opened). Before 1.8.0 the group took the default tiles in the order its windows had joined it, which moved windows across: the "Right" side's top
// window closed and the other two swapped sides; a fourth window joined and the left half's window went to the bottom-right corner (M1, 3 Nov).
static void DMAssignTilesKeepingPlaces(NSString *fresh) {
    NSMutableDictionary<NSString *, NSString *> *was = [gFitSlots mutableCopy] ?: [NSMutableDictionary dictionary];
    if (fresh.length) [was removeObjectForKey:fresh];
    gFitSlots = [MSBDFitPlanKeepingPlaces(gFitGroup, was) mutableCopy];
}
static NSString *DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots) {   // (the log's "com.apple.Maps left, ...")
    NSMutableArray<NSString *> *a = [NSMutableArray array];
    for (NSString *b in order) if (slots[b]) [a addObject:[NSString stringWithFormat:@"%@ %@", b, slots[b]]];
    return a.count ? [a componentsJoinedByString:@", "] : @"none";
}
static CGRect DMSlotFrame(NSString *bundleID) {
    NSString *slot = gFitSlots[bundleID];
    return slot ? DMLayoutFrame(slot) : CGRectNull;
}
// Which slot a window is in (by its frame), or nil when it is not in one.
static NSString *DMSlotNameForFrame(CGRect f) {
    for (NSString *name in @[@"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright"]) {
        CGRect t = DMLayoutFrame(name);
        if (CGRectIsNull(t)) continue;
        if (fabs(t.origin.x - f.origin.x) < 16.0 && fabs(t.origin.y - f.origin.y) < 16.0 && fabs(t.size.width - f.size.width) < 16.0 && fabs(t.size.height - f.size.height) < 16.0) return name;
    }
    return nil;
}
static NSString *DMMirrorSlot(NSString *slot, BOOL horizontal) {
    static NSDictionary *h, *v;
    if (!h) {
        h = @{@"left": @"right", @"right": @"left", @"topleft": @"topright", @"topright": @"topleft", @"bottomleft": @"bottomright", @"bottomright": @"bottomleft"};
        v = @{@"top": @"bottom", @"bottom": @"top", @"topleft": @"bottomleft", @"bottomleft": @"topleft", @"topright": @"bottomright", @"bottomright": @"topright"};
    }
    return (horizontal ? h : v)[slot] ?: slot;
}
static BOOL gPreferRememberedFrame = NO;                                       // the status bar's green light: back to where the window was
// Aerial 5.0, a full-screen app turned into a window from the Window menu (or the green light): the frame asked for. The fly-in entrance lands
// there and holds it while Aerial's own fit-to-screen pass (a dispatched block ~0.15 s after the window appears) shrinks any window reaching past
// the screen's edges -- Fill Screen does on purpose, by its invisible 6 pt side margins (DMAerial5BeginEntrance, DMA5HoldEntranceFrame).
static NSString *gA5EntranceBundle = nil;
static CGRect gA5EntranceFrame = {{0, 0}, {0, 0}};
static CFTimeInterval gA5EntranceAt = 0;
// The window Aerial was asked to open at a place (DMWindowLayout: the green light's way back to where it was, a Window menu layout), while that ask
// holds (4 s, as the entrance reads it): YES with its frame, taken once. The cover's entrance takes it otherwise (DMAerial5BeginEntrance); without
// a cover the cascade does (DMCascadeStage: it is placed there, as Zetsu's and MilkyWay4's adoption places theirs -- the H2-H5 review, finding 5).
static BOOL DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame) {
    if (!bundle.length || ![gA5EntranceBundle isEqualToString:bundle] || CACurrentMediaTime() - gA5EntranceAt >= 4.0 || CGRectIsEmpty(gA5EntranceFrame)) return NO;
    if (frame) *frame = gA5EntranceFrame;
    gA5EntranceBundle = nil;
    return YES;
}
// Aerial, the green light's way back for a window with no place of its own (no last place, gLastWindowFrames): its window opens as any new window
// does -- Fit to Window tiles it, or it is kept off the other windows (DMCascadeStage) -- and then flies in out of the full-screen app to that
// place, as Zetsu's and MilkyWay4's windows open then (DMWindowLayout asks them for no frame). Before 1.8.0 Aerial's flew to the default place and
// stayed there, over another window and out of Fit's tiles (M1 15.6.1, Aerial 5.1, 1.8.0 Window Size pass). Taken once by the window's entrance:
// Aerial 5.x DMAerial5AdoptNewStage, 3.0 DMStyleStage.
static NSString *gAerialGreenNewBundle = nil;
static CFTimeInterval gAerialGreenNewAt = 0;
static BOOL DMAerialGreenOpensNew(NSString *bundle) {
    BOOL mine = bundle.length && [gAerialGreenNewBundle isEqualToString:bundle] && CACurrentMediaTime() - gAerialGreenNewAt < 4.0;
    if (mine) gAerialGreenNewBundle = nil;
    return mine;
}
static NSString *DMCurrentLayoutName(void);   // defined with the Window menu
static char kStageTurnPlacedKey;   // (on a window of Aerial / Zetsu / MilkyWay4: the frame a turn put it back at in no layout -- TurnPlace.h MSBDTurnNoteIndex, 1.7.5 item 14)
// SpringBoard's own transition (an app's launch, a switch between apps) is over: its workspace has no transaction running.
static BOOL DMWorkspaceIdle(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    SEL s = NSSelectorFromString(@"currentTransaction");
    return !ws || ![ws respondsToSelector:s] || !((id (*)(id, SEL))objc_msgSend)(ws, s);
}
static void DMWindowLayout(NSString *name) {
    CGRect target = DMLayoutFrame(name);
    SBApplication *app = DMActiveApp();
    NSString *bundleID = [app bundleIdentifier];
    if (CGRectIsNull(target) || !bundleID.length) return;
    {   // (a layout picked from the Window menu is a layout, also where a turn had put the window back: 1.7.5 item 14)
        UIView *st = DMSMEngine() ? nil : DMStageForBundle(bundleID);
        if (st) objc_setAssociatedObject(st, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (DMSMEngine()) for (NSString *k in [gSMTurnPlaced allKeys]) if ([DMSMKeyBundle(k) isEqualToString:bundleID]) [gSMTurnPlaced removeObjectForKey:k];
    }
    if (DMAppNeedsFullScreen(bundleID) && [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {   // (it stays full screen: no hop home and back)
        DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: layout %@ ignored, it stays full screen", bundleID, name]);
        return;
    }
    // (Return to Previous Size, the window keys' Globe-Control-R: a window tiled from no tile keeps its frame from before -- WindowAPI.h; not the
    //  green light's way back)
    if (!gPreferRememberedFrame && MSBDWinIsTileName(name.UTF8String)) {
        NSString *k = DMSMEngine() ? DMSMFrontWindowKey() : nil;
        DMWinPrevNoteActive(bundleID, k && [DMSMKeyBundle(k) isEqualToString:bundleID] ? k : bundleID);
    }
    if (DMSMEngine()) {   // Stage Manager: the window's place in the stage (the frame is the whole window; the card is below our title bar)
        NSString *smKey = DMSMFrontWindowKey();   // (the active app's front window: that window, M-2)
        if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
        CGSize scr = CGSizeZero;
        CGRect w = DMSMLayoutFrameIn(name, DMSMUsableAreaForStage(DMSMStageOf(smKey), &scr), scr);   // (on the screen its stage is on: the iPad or the TV)
        if (CGRectIsNull(w) || scr.width < 1.0 || scr.height < 1.0) return;
        CGRect c = CGRectMake(w.origin.x, w.origin.y + kSMBarH, w.size.width, w.size.height - kSMBarH);
        DMTitleRecordSMTo(smKey, DMSMStageOf(smKey), w);   // (a placement of ours: the title bar's frame from before follows it, P4-1)
        BOOL ok = DMSMSetWindowGeometry(smKey, CGPointMake(CGRectGetMidX(c) / scr.width, CGRectGetMidY(c) / scr.height), CGSizeMake(c.size.width / scr.width, c.size.height / scr.height));
        // (placed: the window is no longer behind the Dock, as every other place of ours takes it, DMSMApplyPlacesMarkedIn: kept, the turn put a window
        //  centred from the Window menu back behind the Dock in the other shape, and its stage area reached the screen's bottom meanwhile -- 1.8.7.5. A
        //  layout not placed, "not in the stage", leaves the window where it is and keeps the mark: round 1)
        if (ok) DMSMKeySetRemove(gSMBehindDock, DMSMWindowKeyOf(smKey));
        if (ok) DMSMFitLetGo(smKey);   // (placed by a layout of its own: no longer part of the tiling, as below)
        DMLog([NSString stringWithFormat:@"[sm] layout %@ for %@ -> window %@ (%@)", name, bundleID, NSStringFromCGRect(w), ok ? @"done" : @"not in the stage"]);
        return;
    }
    DMFitGroupForget(bundleID);   // placed by a layout of its own: no longer part of the tiling
    // A layout picked from the Window menu is where the user wants it: an app in full screen does not take back the tile it had before (Fill Screen
    // on a full-screen Reddit came out as a big window and was put back into its half 0.1 s later, M1 27 Sep). Only the green light's "back to the
    // window" (gPreferRememberedFrame) returns it to its tile.
    if (!gPreferRememberedFrame) DMFitForgetFullScreenTile(bundleID, @"placed from the Window menu");
    // (the green light's way back with no place of its own kept -- App Window Sizes' forget took the place and the way into the tile, 1.8.8 -- opens
    //  a new window: the record of the tiles it left for full screen ends here, on every engine. MilkyWay4 calls DMFitRejoinAfterFullScreen only for
    //  a frame asked for, so its record stayed, and a later quit of that window closed the tiles up; Aerial's and Zetsu's way back ended it)
    // (... and when that new window opens free -- the app's own size, or Fill: Fit to Window leaves it out (DMCascadeStage, a window with no place of
    //  its own kept, this line's condition, and not asked for) -- it does not take its tile back: the windows left close the tile up now, as at its
    //  quit while full screen, and that quit changes nothing more later (KT's decision c, 19 Nov; our Stage Manager engine the same, DMSMFitBackFree).
    //  The record just ended, and the other window kept its half next to the empty one for good)
    if (gPreferRememberedFrame && !gLastWindowFrames[bundleID] && DMFitEnabled() && MSBDOpensFree(DMAppSizeOf(bundleID), gNewWindowsFill, NO, NO)) DMFitFullScreenBackFree(bundleID);
    if (gPreferRememberedFrame && !gLastWindowFrames[bundleID]) DMFitForgetFullScreenTile(bundleID, @"comes back from full screen with no place of its own kept");
    // (a layout is a place of ours: the window is no longer behind the Dock -- taken by DMTitleRecordEngineTo below, after the title bar's record has
    //  kept the mark for Back, and when it opens from full screen into the layout; a layout that moves nothing keeps it. The green light's way back
    //  to where it was is the user's place, the mark stays. 1.8.7.5, as Stage Manager's branch above; round 1: taken before the record, Back lost it)
    // (the green light: where the window last was, else where a new window opens -- the app's own size (App Window Sizes, 1.8.8: on MilkyWay4 it is
    //  also the window's size, gPendingWindowFrame below), else Window Size (the middle place at Default) or Fill: DMOpeningWindowFrameFor)
    if (gPreferRememberedFrame) target = gLastWindowFrames[bundleID] ? gLastWindowFrames[bundleID].CGRectValue : DMOpeningWindowFrameFor(bundleID);
    if (DMActiveEngine() == DMEngineZetsu) {   // a Zetsu window slides there; a full-screen app is turned into a window that opens there
        UIWindow *zw = DMZetsuWindowFor(bundleID);
        DMLog([NSString stringWithFormat:@"[window] Zetsu layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), zw ? @"moving its window" : @"opening a window"]);
        if (zw && !DMStageMinimized(zw)) {
            if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); }
            DMTitleRecordEngineTo(zw, target);   // (as above)
            DMZetsuMove(zw, target, YES, ^{ DMLog([NSString stringWithFormat:@"[window] Zetsu layout done, window %@", NSStringFromCGRect(zw.frame)]); });
        } else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
            // (asked for -- kept there, left out of the cascade and of Fit to Window's tiles -- only at a place that is the user's: a layout picked
            //  from the Window menu, or the green light's way back to where the window was. An app that never had a window has no such place: the
            //  green light's middle frame is only a default, so its window opens as any new one does, cascaded or, with Fit to Window on, tiled.
            //  Asked at the middle, it was kept there and left out of the tiles -- 17.5, 1.6.0 parity re-check: Stocks opened full screen, green)
            if (!gPreferRememberedFrame || gLastWindowFrames[bundleID]) DMZetsuAskFrame(bundleID, target);
            if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
            DMSendToWindow(bundleID);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFitRejoinAfterFullScreen(bundleID); });
        }
        return;
    }
    if (DMActiveEngine() == DMEngineAerial) {
        UIView *stage = DMStageForBundle(bundleID);
        DMLog([NSString stringWithFormat:@"[window] Aerial layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), stage ? @"moving its stage" : @"opening a stage"]);
        if (stage) {
            DMTitleRecordEngineTo(stage, target);   // (as above)
            DMAerialMoveStage(stage, target, ^{ DMLog([NSString stringWithFormat:@"[window] Aerial layout done, stage %@", NSStringFromCGRect(stage.frame)]); });
            // (held like the fly-in: Aerial's own late re-placement of a window reaching past the screen's edges is undone before it is drawn)
            if (gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, target, CACurrentMediaTime() + 1.5);
        }
        else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
            DMStageCoverPrepare(YES);
            if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
            // (asked for -- the window flies there and stays, out of the cascade and of Fit to Window's tiles -- only at a place that is the user's: a
            //  layout picked from the Window menu, or the green light's way back to where the window was. A window that has no such place opens as any
            //  new window does, tiled or kept off the others, and flies there: DMAerialGreenOpensNew, as on Zetsu and MilkyWay4 below)
            BOOL asked = !gPreferRememberedFrame || gLastWindowFrames[bundleID] != nil;
            // Aerial sends the app home itself and then waits a fixed half second. The Home Screen hop is hidden behind the cover, so do
            // it here and hand over the moment the app is gone (Aerial then opens the window at once).
            void (^open)(void) = ^{
                if (asked) { gA5EntranceBundle = [bundleID copy]; gA5EntranceFrame = target; gA5EntranceAt = CACurrentMediaTime(); gAerialGreenNewBundle = nil; }
                else { gA5EntranceBundle = nil; gAerialGreenNewBundle = [bundleID copy]; gAerialGreenNewAt = CACurrentMediaTime(); }
                DMAerialTrigger(bundleID, target);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    UIView *settled = DMStageForBundle(bundleID);
                    DMLog([NSString stringWithFormat:@"[window] full-screen->window: settled stage frame %@ (requested %@), current layout name %@",
                           settled ? NSStringFromCGRect(settled.frame) : @"(no stage)", NSStringFromCGRect(target), DMCurrentLayoutName()]);
                    DMFitRejoinAfterFullScreen(bundleID);
                });
            };
            SEL goHome = NSSelectorFromString(@"_returnToHomeScreenWithCompletion:");
            UIApplication *ui = [UIApplication sharedApplication];
            // (Home without SpringBoard's animation where that can be asked for -- iPadOS 15, Mac Switcher's way: its 0.5 s zoom into the Dock's icon
            //  held the frozen screen before the window could come, and showed at its end, the Dock's icon growing beside the window: M1, 1.7.6)
            CFTimeInterval began = CACurrentMediaTime();
            BOOL canHome = [ui respondsToSelector:goHome];
            __block BOOL quiet = NO;
            DMOwnHome(^{   // (our own Home on the way into the window, not the user's: regression 1.8.4 F3)
                quiet = DMMSWQuietTransition(nil, @"green: the full-screen app back into its window");
                if (!quiet && canHome) ((void (*)(id, SEL, id))objc_msgSend)(ui, goHome, ^{});
            });
            if (quiet || canHome) {
                __block void (^poll)(void) = nil;
                poll = ^{
                    CFTimeInterval waited = CACurrentMediaTime() - began;
                    BOOL gone = ![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID];
                    // (Home without animation: as soon as SpringBoard's transition is over; the animated one: once it has run for a while)
                    BOOL ready = gone && (quiet ? DMWorkspaceIdle() : waited >= 0.28);
                    if (ready || waited > 1.2) { DMLog([NSString stringWithFormat:@"[window] app left after %.2f s, opening the window", waited]); open(); poll = nil; return; }
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.02 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
                };
                poll();
            } else open();
        }
        return;
    }
    UIView *window = DMFindMilkyWayWindow(bundleID);
    DMLog([NSString stringWithFormat:@"[window] layout %@ for %@ -> %@ (%@)", name, bundleID, NSStringFromCGRect(target), window ? @"already a window" : @"full screen"]);
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (1.4.2 MW4 Fill: which windows of the app are in MilkyWay's layer)
        Class layerClass = objc_getClass("AXPassthroughWindow"), viewClass = objc_getClass("AXWindowView");
        UIWindow *layer = [layerClass respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)((id)layerClass, @selector(sharedInstance)) : nil;
        NSMutableString *s = [NSMutableString string];
        for (UIView *v in layer.subviews) if (viewClass && [v isKindOfClass:viewClass] && [[(AXWindowView *)v bundleIdentifier] isEqualToString:bundleID])
            [s appendFormat:@" %p%@ %@ h%d a%.2f t%d;", v, v == window ? @"(picked)" : @"", NSStringFromCGRect(v.frame), v.hidden, v.alpha, !CGAffineTransformIsIdentity(v.transform)];
        DMLog([NSString stringWithFormat:@"[window]   %@'s MilkyWay windows (back to front):%@", bundleID, s]);
    }
#endif
    if (window && !DMWindowMinimized(window)) {
        DMTitleRecordEngineTo(window, target);   // (as above)
        [window.superview bringSubviewToFront:window];
        if (DMFrontApp()) { gWindowsPinnedForward = YES; DMApplyWindowLevel(); }
        DMShowMilkyWayVeil(window);   // Window menu layouts (Fill/Center/halves/...) are exactly the "grey bars" case: cover the content while it catches up
        MSBAnimate(0.36, 0, 1.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{
            window.frame = target;
            [window layoutIfNeeded];
        }, ^(BOOL finished) {
            DMLog([NSString stringWithFormat:@"[window] layout done, frame %@", NSStringFromCGRect(window.frame)]);
            DMRememberStageFrame(window);   // (where it was put is where it comes back, as Aerial's and Zetsu's moves keep it: green, full screen and back)
        });
    } else if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) {
        gPendingWindowFrame = target;
        // (asked for -- kept there, out of the cascade, its tile from before full screen given back (DMFitRejoinAfterFullScreen) -- only at a place
        //  that is the user's, as on Zetsu: a layout picked from the Window menu, or the green light's way back to where the window was. An app that
        //  never had a window has no such place: it opens as any new window does, cascaded or, with Fit to Window on, tiled)
        if (!gPreferRememberedFrame || gLastWindowFrames[bundleID]) DMMilkyWayAskFrame(bundleID, target);
        if (!gPreferRememberedFrame) DMBehindDockSet(bundleID, NO, @"placed by a layout of the Window menu");   // (its window opens there)
        DMSendToWindow(bundleID);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gPendingWindowFrame = CGRectNull; });
    }
}

static void DMSendToWindow(NSString *bundleID) {
    if (!bundleID.length) return;
    if (DMAppNeedsFullScreen(bundleID)) { DMLog([NSString stringWithFormat:@"[fullscreenonly] %@ cannot live in a window: it stays full screen", bundleID]); return; }
    DMMSWKeptMadeFullScreen(bundleID, NO);   // (back in a window: off the Mac Switcher's record of full-screen moves while it is off, 1.6.0 R3)
    if (DMActiveEngine() == DMEngineZetsu) {   // same transition as MilkyWay's: cover, the app goes home, the Zetsu window opens, the cover shrinks into it
        DMCoverShow();
        DMMinimize();   // (the window opens where DMZetsuAdopt puts it: a frame asked for with DMZetsuAskFrame, else where it last was, else the middle)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            // Zetsu may have opened the window itself in the meantime (a launch it was still repeating, taken up as the app went home): asking again
            // made Zetsu put it back at its own default spot, which then counted as a move by hand (iPad 2, Safari, first-frame start after 0.13 s).
            UIWindow *already = DMZetsuWindowFor(bundleID);
            if (already) { DMLog([NSString stringWithFormat:@"[zetsu] %@: Zetsu already opened its window, not asked again", bundleID]); if (DMStageMinimized(already)) DMZetsuSurface(already); }
            else DMZetsuLaunch(bundleID);
            CFTimeInterval launched = CACurrentMediaTime();
            DMWaitFor(^BOOL{ UIWindow *w = DMZetsuWindowFor(bundleID); return w && [objc_getAssociatedObject(w, kZetsuAdoptedKey) boolValue]; }, 40, ^(BOOL ok) {
                UIWindow *found = ok ? DMZetsuWindowFor(bundleID) : nil;
                DMLog([NSString stringWithFormat:@"[zetsu] window for %@ %@ after %.2f s, frame %@", bundleID, ok ? @"found" : @"NOT found", CACurrentMediaTime() - launched, found ? NSStringFromCGRect(found.frame) : @"-"]);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMShrinkCoverInto(found); });
            });
        });
        return;
    }
    DMCoverShow();
    DMMinimize();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMLaunchAsWindow(bundleID);
        CFTimeInterval launched = CACurrentMediaTime();
        DMWaitFor(^BOOL{ return DMFindMilkyWayWindow(bundleID) != nil; }, 40, ^(BOOL ok) {
            UIView *found = ok ? DMFindMilkyWayWindow(bundleID) : nil;
            id orientation = nil; @try { orientation = [found valueForKey:@"contentViewOrientation"]; } @catch (id e) {}
            DMLog([NSString stringWithFormat:@"[lights] window for %@ %@ after %.2f s, frame %@, contentViewOrientation %@", bundleID, ok ? @"found" : @"NOT found", CACurrentMediaTime() - launched, found ? NSStringFromCGRect(found.frame) : @"-", orientation]);
            BOOL resized = DMEnlargeNewWindow(found);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((resized ? 0.30 : 0.10) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMShrinkCoverInto(found); });
        });
    });
}


static void DMOpenFullScreen(NSString *bundleID) {
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    gForceFullScreenLaunch = YES;
    BOOL ok = [sb respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)] && [sb launchApplicationWithIdentifier:bundleID suspended:NO];
    gForceFullScreenLaunch = NO;
    DMLog([NSString stringWithFormat:@"[lights] open %@ full screen -> %d", bundleID, ok]);
}

// (a native window that is active is the active window: every app window's lights go grey -- two windows showed colored lights, iPad 2 30 Sep)
// (Stage Manager engine: the front WINDOW -- its title bar's lights are keyed by window, so another window of the active app shows grey ones, as on
//  a Mac: two windows of one app both had colored lights, M-2)
static NSString *DMActiveBundleForLights(void) { return DMNativeLightsToken() ?: (DMSMEngine() ? DMSMFrontWindowKey() : nil) ?: [DMActiveApp() bundleIdentifier]; }
static void DMLightAction(NSInteger which) {
    if (DMGARefuses(@"traffic light")) return;
    SBApplication *app = DMActiveApp() ?: DMFrontApp();
    NSString *bundleID = [app bundleIdentifier];
    DMLog([NSString stringWithFormat:@"[lights] tap %ld, front app %@", (long)which, bundleID]);
    if (!bundleID.length) return;
    // Stage Manager as the engine: red quits the app as on every engine, or closes only that window while another of the app is on screen
    // (DMSMRedLight); yellow and green are the window's own actions (its "..." menu): Minimize, Enter Full Screen
    NSString *smKey = DMSMEngine() ? DMSMFrontWindowKey() : nil;   // (the front window when it is the active app's: that window, M-2)
    if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
    if (DMSMEngine() && (which == 2 ? DMSMToggleZoom(smKey) : (which == 0 ? DMSMRedLight(smKey) : DMSMWindowAction(smKey, @"removeFromSet")))) return;
    if (which == 0) DMForceQuit(app);
    else if (which == 1) DMMinimize();
    else if (DMAppNeedsFullScreen(bundleID)) DMLog([NSString stringWithFormat:@"[fullscreenonly] green on %@: it cannot live in a window (the button is greyed out)", bundleID]);
    // (every engine the same way, MilkyWay4 too since 1.4.2: the app's window where it last was, else in the middle -- a window that is there moves
    //  there, a full-screen app opens its window there. MilkyWay took the full-screen path whatever was in front, and with the app's window there
    //  it made a second window of the app: DMLaunchAsWindow)
    else if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu || DMActiveEngine() == DMEngineMilkyWay) { gPreferRememberedFrame = YES; DMWindowLayout(@"center"); gPreferRememberedFrame = NO; }
    else DMSendToWindow(bundleID);
}

// On a MilkyWay window's own title bar the green button should mean "full screen": close the window (the app keeps
// running) and open the app natively. MilkyWay's stock green only maximizes the window inside MilkyWay. The hook is
// installed at runtime, once MilkyWay's class exists (it loads after this tweak).
// Restyles MilkyWay's red / yellow / green window buttons to look like the status bar lights: the button itself becomes
// transparent, a 12 pt dot with its symbol is drawn inside it. The buttons are only moved when they still sit where
// MilkyWay's default theme puts them (x 4 / 28 / 52, 16 pt wide), so states where MilkyWay moves them are left alone.
static const void *kMWDotKey = &kMWDotKey, *kMWRedKey = &kMWRedKey;

// ---- resize-corner grip: a small, non-interactive hint that a window's corner can be dragged to resize it ----
// Apple's closest touch-screen precedent is iPadOS Stage Manager's own hairline-subtle affordances, but the clearest single
// shape already in Apple's own vocabulary for "grab here" is the small rounded pill iOS uses for a sheet's drag grabber. This
// borrows that idea at a fraction of the size, tilted along the corner's diagonal so it reads as a resize cue rather than a
// drag-down one. It is a plain UIView (never a private class), added once and then only repositioned/recolored, and it is
// always userInteractionEnabled = NO so it can never steal the touch meant for the real (invisible) handle underneath it.
static const CGFloat kResizeGripLength = 13.0, kResizeGripThickness = 2.5;
static UIView *DMMakeResizeGrip(void) {
    UIView *grip = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kResizeGripLength, kResizeGripThickness)];
    grip.layer.cornerRadius = kResizeGripThickness / 2.0;
    grip.userInteractionEnabled = NO;
    return grip;
}
static UIColor *DMResizeGripColor(BOOL dark) {
    return [UIColor colorWithWhite:(dark ? 1.0 : 0.0) alpha:(dark ? 0.30 : 0.24)];
}
// The main colour of an app's icon (Tint Resize Handles, for apps whose buttons are white, black or grey): the average of its clearly coloured pixels,
// nil when too few of them are coloured (a black-and-white icon like X's). Worked out once per app, from a 24 x 24 copy of the icon.
UIColor *DMIconAccent(NSString *bundleID) {
    static NSMutableDictionary<NSString *, id> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    id hit = cache[bundleID]; if (hit) return hit == [NSNull null] ? nil : hit;
    // The icon as it is shown (a themed icon from SnowBoard and the like counts): the app's icon view in the Dock or on the Home Screen, drawn small;
    // the app's own icon image when it is not on screen anywhere.
    UIView *shown = nil;
    for (UIWindow *w in DMAllWindows()) {
        NSString *wc = NSStringFromClass([w class]);
        if (![wc isEqualToString:@"SBFloatingDockWindow"] && ![wc isEqualToString:@"SBHomeScreenWindow"]) continue;
        NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count && !shown) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBIconView"]) {
                NSString *b = nil; @try { b = [[v valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
                if ([b isEqualToString:bundleID]) { UIView *iv = nil; @try { iv = [v valueForKey:@"_iconImageView"]; } @catch (id e) {} shown = [iv isKindOfClass:[UIView class]] && iv.bounds.size.width > 4.0 ? iv : nil; }
                continue;
            }
            [stack addObjectsFromArray:v.subviews];
        }
        if (shown) break;
    }
    UIImage *icon = nil;
    if (!shown) {
        SEL s = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        if ([UIImage respondsToSelector:s]) icon = ((id (*)(id, SEL, id, int, CGFloat))objc_msgSend)([UIImage class], s, bundleID, 2, 1.0);
    }
    UIColor *result = nil;
    if (shown || icon.CGImage) {
        const int n = 24; uint8_t px[n * n * 4]; memset(px, 0, sizeof px);
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(px, n, n, 8, n * 4, cs, kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(cs);
        if (ctx) {
            if (shown) {   // (drawn into the small bitmap, flipped to UIKit's top-left origin)
                CGContextTranslateCTM(ctx, 0, n); CGContextScaleCTM(ctx, n / shown.bounds.size.width, -n / shown.bounds.size.height);
                [shown.layer renderInContext:ctx];
            } else CGContextDrawImage(ctx, CGRectMake(0, 0, n, n), icon.CGImage);
            CGContextRelease(ctx);
            double sr = 0, sg = 0, sb = 0; int count = 0;
            for (int i = 0; i < n * n; i++) {
                double a = px[i * 4 + 3] / 255.0; if (a < 0.5) continue;
                double r = px[i * 4] / 255.0 / a, g = px[i * 4 + 1] / 255.0 / a, b = px[i * 4 + 2] / 255.0 / a;
                double mx = MAX(r, MAX(g, b)), mn = MIN(r, MIN(g, b));
                if (mx < 0.25 || (mx - mn) / mx < 0.35) continue;   // (dark or washed out: not the icon's colour)
                sr += r; sg += g; sb += b; count++;
            }
            if (count >= n * n * 0.08) result = [UIColor colorWithRed:sr / count green:sg / count blue:sb / count alpha:1.0];
        }
    }
    cache[bundleID] = result ?: (id)[NSNull null];
    DMLog([NSString stringWithFormat:@"[tint] %@: icon colour %@ (from the %@)", bundleID, result ?: @"none (black and white)", shown ? @"icon as shown" : @"app's own icon"]);
    return result;
}
// Tint Resize Handles (Settings > Status Bar > Windows, on by default; the owner, 27 Sep): a window's resize grips take its app's accent colour (the tint
// of its back buttons and links: Notes yellow, Settings blue, Spotify green), held back so it stays a hint. MacAppBridge publishes the app's tint as
// notify state "com.besiktasliseba.appbridge.tint.<hash>" (bit 32 set = valid, then 8-bit R, G, B, A). An app with no tint yet, or a white, black or
// grey one (X), keeps the neutral grip.
static BOOL gTintGrips = YES;
static BOOL gSMAppleHandles = NO; static BOOL (*gDMShowHandlesSMCardFn)(UIView *) = NULL;   // (Stage Manager engine: Settings > Resize Handles = Stage Manager; ShowResizeHandles.h)
static BOOL gSMStripSwipe = NO;     // (Stage Manager engine: Settings > Recent Apps with Left-Edge Swipe, off unless switched on)
static UIColor *DMResizeGripColorFor(NSString *bundleID, BOOL dark) {
    if (!gTintGrips || !bundleID.length) return DMResizeGripColor(dark);
    static NSMutableDictionary<NSString *, NSNumber *> *tokens;
    if (!tokens) tokens = [NSMutableDictionary dictionary];
    NSNumber *tok = tokens[bundleID];
    if (!tok) {
        uint32_t hash = 2166136261u;
        for (const char *c = bundleID.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[80]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.tint.%08x", hash);
        int t = 0; if (notify_register_check(name, &t) != NOTIFY_STATUS_OK) t = -1;
        tok = @(t); tokens[bundleID] = tok;
    }
    uint64_t st = 0;
    if (tok.intValue < 0 || notify_get_state(tok.intValue, &st) != NOTIFY_STATUS_OK || !(st & (1ULL << 32))) {   // (no tint reported -- Spotify never does: its icon's colour)
        extern UIColor *DMIconAccent(NSString *bundleID);
        UIColor *ic = DMIconAccent(bundleID);
        return ic ? [ic colorWithAlphaComponent:(dark ? 0.62 : 0.55)] : DMResizeGripColor(dark);
    }
    CGFloat r = ((st >> 24) & 0xff) / 255.0, g = ((st >> 16) & 0xff) / 255.0, b = ((st >> 8) & 0xff) / 255.0;
    CGFloat mx = MAX(r, MAX(g, b)), mn = MIN(r, MIN(g, b));
    if (mx - mn < 0.15) {   // (white, black or grey buttons -- WhatsApp, Spotify: the main colour of the app's icon instead, if it has one)
        extern UIColor *DMIconAccent(NSString *bundleID);
        UIColor *ic = DMIconAccent(bundleID);
        return ic ? [ic colorWithAlphaComponent:(dark ? 0.62 : 0.55)] : DMResizeGripColor(dark);
    }
    return [UIColor colorWithRed:r green:g blue:b alpha:(dark ? 0.62 : 0.55)];   // (held back: a hint of the app's colour)
}
static const void *kMWGripKey = &kMWGripKey;

// MilkyWay4's resize handle lags the finger by its recogniser's start threshold (~11 pt), like Aerial 5.0's (see DMA5GripBox -resizeCatchUp:).
// A MilkyWay window moved or resized by hand is kept where it ends up (gLastWindowFrames, as Aerial's stages after a drag: DMAerialGestureAfter), once
// MilkyWay's own end of the gesture has run: green on the full-screen app brings it back there, as on the other engines (1.4.2).
static void DMMWRememberSoon(UIView *win) {
    __weak UIView *w = win;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *s = w;
        if (s && s.superview && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue]) DMRememberStageFrame(s);
    });
}
// MilkyWay4's own resize step (its sizeChangePan:, hooked) keeps no minimum like Stage Manager's: right after each of its steps -- and after our
// catch-up below -- the window is kept at least the size a window may be (WindowMinSize.h, 1.7.0). MilkyWay4's one resize corner is the bottom
// right, so the top-left corner the drag began with stays (kMWDragTopLeftKey, noted as the drag begins: past that corner MilkyWay's own step
// turns the window round and moves its origin, WindowMinSize.h MSBDWindowMinCornerFrom), and the window grows for it only as far as the screen's
// edges. MilkyWay sizes every step from where its recogniser started, so nothing adds up, and it lays the app out for the window's frame as for our
// moves (DMAerialMoveStage), behind its veil.
static const void *kMWMinToldKey = &kMWMinToldKey;   // (this drag has reached the minimum: logged once)
static const void *kMWDragTopLeftKey = &kMWDragTopLeftKey;   // (the window's top-left corner as its resize drag began: NSValue CGPoint)
static const void *kMWDragStartSizeKey = &kMWDragStartSizeKey;   // (and its size then: NSValue CGSize -- MilkyWay's step is that plus the travel, its sizeChangePan:)
static void DMMWKeepMinSize(UIView *win) {
    if (!win.superview) return;
    NSValue *tl = objc_getAssociatedObject(win, kMWDragTopLeftKey);
    CGRect f = win.frame;
    CGRect m = tl ? MSBDWindowMinCornerFrom(f, tl.CGPointValue, MSBDWindowMinSize(), win.superview.bounds.size) : MSBDWindowMinCorner(f, NO, MSBDWindowMinSize(), win.superview.bounds.size);
    if (CGRectEqualToRect(f, m)) return;
    DM_FEATURE_MARK("milkyway-corner-min-size");
    win.frame = m;
    if (objc_getAssociatedObject(win, kMWMinToldKey)) return;
    objc_setAssociatedObject(win, kMWMinToldKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *b = nil; @try { b = [(AXWindowView *)win bundleIdentifier]; } @catch (id e) {}
    DMLog([NSString stringWithFormat:@"[minsize] %@: the corner stops at the smallest a window may be (%@ -> %@)", b, NSStringFromCGSize(f.size), NSStringFromCGSize(m.size)]);
}
// MilkyWay keeps its own record of each corner step, oldFrame (the frame its drag began with plus the finger's travel), and its -updateLayers
// sizes the app's layer hosts from it. Held at the minimum, the window is bigger than that record: it followed the finger on below the minimum
// (93 x 137 left after a lift there) and a refresh of the hosts (DMMilkyWayRefreshLayers) cut the app to it -- 128.5 pt hosts, the step's 152.5
// less the 24 pt bar, in a 300 pt app, grey below, a moment at a time while the finger moved (M1 15.6.1, 29 Oct). So after each step of ours
// (minimum, catch-up) the record is never left smaller than the window: it is set to the window's frame then. A record that is not smaller
// is MilkyWay's own and stays.
static void DMMWKeepStepRecord(UIView *win) {
    SEL get = NSSelectorFromString(@"oldFrame"), set = NSSelectorFromString(@"setOldFrame:");
    if (!MSBDFocusHas(win, get, @"{CGRect={CGPoint=dd}{CGSize=dd}}@:") || !MSBDFocusHas(win, set, @"v@:{CGRect={CGPoint=dd}{CGSize=dd}}")) return;   // (MilkyWay 0.1.1's)
    CGRect rec = ((CGRect (*)(id, SEL))objc_msgSend)(win, get), f = win.frame;
    if (rec.size.width >= f.size.width - 0.5 && rec.size.height >= f.size.height - 0.5) return;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(win, set, f);
#if DEBUG
    static CFTimeInterval told = 0;
    if (CACurrentMediaTime() - told > 1.0 && DMTestFlag("/tmp/macstatusbar-debug")) { told = CACurrentMediaTime(); NSString *b = nil; @try { b = [(AXWindowView *)win bundleIdentifier]; } @catch (id e) {} DMLog([NSString stringWithFormat:@"[minsize] %@: MilkyWay's record of its step %@ kept at the window's %@", b, NSStringFromCGSize(rec.size), NSStringFromCGSize(f.size)]); }
#endif
}
// A recogniser of ours notes where the finger went down on the handle; our target on MilkyWay's recogniser then adds the missed distance.
@interface DMMWResizeCatchUp : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
static char kMWDownKey, kMWWatchedKey, kMWOffsetKey;
@implementation DMMWResizeCatchUp
+ (instancetype)shared { static DMMWResizeCatchUp *c; static dispatch_once_t once; dispatch_once(&once, ^{ c = [DMMWResizeCatchUp new]; }); return c; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    UIView *win = g.view.superview;
    if (win.superview) objc_setAssociatedObject(g.view, &kMWDownKey, @[[NSValue valueWithCGPoint:[touch locationInView:win.superview]], [DMWeakTouchBox boxWithTouch:touch], @(touch.timestamp), @(CACurrentMediaTime())], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMTestFlag("/tmp/msb-a5-dragtrace")) DMLog([NSString stringWithFormat:@"[mwresize] touch down on %@ at %@", NSStringFromClass([g.view class]), NSStringFromCGPoint([touch locationInView:g.view])]);
    return NO;
}
- (void)resized:(UIPanGestureRecognizer *)g {
    UIView *handle = g.view, *win = handle.superview;
    if (!win.superview) return;
    CGPoint now = [g locationInView:win.superview];
    if (g.state == UIGestureRecognizerStateBegan) {
        NSArray *down = objc_getAssociatedObject(handle, &kMWDownKey);
        objc_setAssociatedObject(handle, &kMWDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        BOOL fresh = down.count >= 4 && (CACurrentMediaTime() - [down[3] doubleValue]) <= MSBD_SMOOTH_MAX_AGE;
        UITouch *dt = (fresh && [down[1] isKindOfClass:[DMWeakTouchBox class]]) ? ((DMWeakTouchBox *)down[1]).touch : nil;
        double downTs = fresh ? [down[2] doubleValue] : 0.0;
        BOOL same = dt && g.numberOfTouches == 1 && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
        double lim = fresh ? MSBDSmoothMaxBefore(same, same ? (dt.timestamp - downTs) : 0.0) : 0.0;
        CGPoint d = fresh ? CGPointMake(now.x - [down[0] CGPointValue].x, now.y - [down[0] CGPointValue].y) : CGPointZero;
        objc_setAssociatedObject(g, &kMWOffsetKey, (hypot(d.x, d.y) >= 0.5 && hypot(d.x, d.y) < lim) ? @[[NSValue valueWithCGPoint:d], [NSValue valueWithCGPoint:now], @0.0] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSArray *dv = objc_getAssociatedObject(g, &kMWOffsetKey);
    if (DMTestFlag("/tmp/msb-a5-dragtrace")) DMLog([NSString stringWithFormat:@"[mwresize] state %ld location %@ window %@ catch-up %@", (long)g.state, NSStringFromCGPoint(now), NSStringFromCGRect(win.frame), dv.count >= 1 ? NSStringFromCGPoint([dv[0] CGPointValue]) : @"-"]);
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) DMMWRememberSoon(win);   // (resized by hand: kept as its place)
    if (g.state == UIGestureRecognizerStateBegan) return;
    if (dv.count == 3 && (g.state == UIGestureRecognizerStateChanged || g.state == UIGestureRecognizerStateEnded)) {   // (MilkyWay sizes from where its recogniser started)
        CGPoint d = [dv[0] CGPointValue], began = [dv[1] CGPointValue];
        BOOL end = g.state != UIGestureRecognizerStateChanged;
        double caught = MSBDSmoothAdvance([dv[2] doubleValue], now.x - began.x, now.y - began.y, d.x, d.y, end);
        if (!end) objc_setAssociatedObject(g, &kMWOffsetKey, @[dv[0], dv[1], @(caught)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGRect f = win.frame; f.size.width += d.x * caught; f.size.height += d.y * caught;
        win.frame = f;
        DMMWKeepMinSize(win);   // (never smaller than a window may be, the catch-up included; before 1.7.0: not applied below 200 x 150)
        DMMWKeepStepRecord(win);   // (and MilkyWay's record of the step not smaller than the window: above)
    }
    DMTitleRecordHandEnded(win, g.state);   // (a resize by hand: the title bar's frame from before is older, P4-1; also one cut short, L2)
    if (g.state == UIGestureRecognizerStateEnded && !DMSnapOff()) {   // (1.7.3 item 3: let go, the handle's two sides -- right, bottom -- line up with what is near)
        UIScreen *scr = DMSnapScreenOf(win);
        CGRect w = [win.superview convertRect:win.frame toCoordinateSpace:scr.coordinateSpace];
        CGRect s = DMSnapEngineWindow(win, w, MSBDSnapRight | MSBDSnapBottom);
        if (!CGRectEqualToRect(s, w)) { win.frame = [win.superview convertRect:s fromCoordinateSpace:scr.coordinateSpace]; DMMWKeepStepRecord(win); }
    }
    if (dv && g.state != UIGestureRecognizerStateChanged) objc_setAssociatedObject(g, &kMWOffsetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// Title-bar drags: the same catch-up (MilkyWay moves the window from where its recogniser started), and the window's top is kept below our
// status bar like a macOS window below the menu bar (MilkyWay4 let a window go up under the status bar, out of reach: measured y = -2).
- (void)dragged:(UIPanGestureRecognizer *)g {
    UIView *bar = g.view, *win = bar; while (win && ![NSStringFromClass([win class]) isEqualToString:@"AXWindowView"]) win = win.superview;
    if (!win.superview) return;
    CGPoint now = [g locationInView:win.superview];
    if (g.state == UIGestureRecognizerStateBegan) {
        NSArray *down = objc_getAssociatedObject(bar, &kMWDownKey);
        objc_setAssociatedObject(bar, &kMWDownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        BOOL fresh = down.count >= 4 && (CACurrentMediaTime() - [down[3] doubleValue]) <= MSBD_SMOOTH_MAX_AGE;
        UITouch *dt = (fresh && [down[1] isKindOfClass:[DMWeakTouchBox class]]) ? ((DMWeakTouchBox *)down[1]).touch : nil;
        double downTs = fresh ? [down[2] doubleValue] : 0.0;
        BOOL same = dt && g.numberOfTouches == 1 && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
        double lim = fresh ? MSBDSmoothMaxBefore(same, same ? (dt.timestamp - downTs) : 0.0) : 0.0;
        CGPoint d = fresh ? CGPointMake(now.x - [down[0] CGPointValue].x, now.y - [down[0] CGPointValue].y) : CGPointZero;
        objc_setAssociatedObject(g, &kMWOffsetKey, (hypot(d.x, d.y) >= 0.5 && hypot(d.x, d.y) < lim) ? @[[NSValue valueWithCGPoint:d], [NSValue valueWithCGPoint:now], @0.0] : @[[NSValue valueWithCGPoint:CGPointZero], [NSValue valueWithCGPoint:now], @0.0], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSArray *dv = objc_getAssociatedObject(g, &kMWOffsetKey);
    if (DMTestFlag("/tmp/msb-a5-dragtrace")) DMLog([NSString stringWithFormat:@"[mwdrag] state %ld location %@ window %@ catch-up %@", (long)g.state, NSStringFromCGPoint(now), NSStringFromCGRect(win.frame), dv.count >= 1 ? NSStringFromCGPoint([dv[0] CGPointValue]) : @"-"]);
    if (g.state == UIGestureRecognizerStateChanged || g.state == UIGestureRecognizerStateEnded) {
        CGRect f = win.frame; CGPoint d = dv.count >= 1 ? [dv[0] CGPointValue] : CGPointZero;
        CGPoint began = dv.count >= 2 ? [dv[1] CGPointValue] : now;
        BOOL end = g.state != UIGestureRecognizerStateChanged;
        double caught = dv.count == 3 ? MSBDSmoothAdvance([dv[2] doubleValue], now.x - began.x, now.y - began.y, d.x, d.y, end) : 1.0;
        if (!end && dv.count == 3) objc_setAssociatedObject(g, &kMWOffsetKey, @[dv[0], dv[1], @(caught)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        d = CGPointMake(d.x * caught, d.y * caught);
        f.origin.x += d.x; f.origin.y += d.y;
        if (f.origin.y < DMTopLimit()) f.origin.y = DMTopLimit();
        if (!CGRectEqualToRect(f, win.frame)) win.frame = f;
    }
    if (g.state != UIGestureRecognizerStateChanged && g.state != UIGestureRecognizerStateBegan) objc_setAssociatedObject(g, &kMWOffsetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // (the Recent Windows Strip, 1.8.8.4: over its cards it steps aside at once, at its edge it opens a slot; let go there, the window goes in -- its
    //  snap, Behind the Dock, the title bar's record and MilkyWay's kept place left alone: it comes back where it was before the drag)
    if (DMRStripWindowDrag(win, g, g.state)) return;
    if (g.state == UIGestureRecognizerStateEnded) DMSnapMoveEndedV(win, [g velocityInView:win.superview]);   // (1.7.3 item 3: let go, it lines up with what is near -- at the drag's speed, 1.8.9.7)
    else DMTitleRecordHandEnded(win, g.state);   // (a move by hand cut short: moved all the same, review 1.8.3 L2)
    if (g.state == UIGestureRecognizerStateCancelled) DMBehindDockMoveEnded(win);   // (... and left behind the Dock or not, as one let go: 1.8.7.5)
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) DMMWRememberSoon(win);   // (moved by hand: kept as its place)
}
+ (void)watchTitleBar:(UIView *)bar {
    if (!bar || objc_getAssociatedObject(bar, &kMWWatchedKey)) return;
    objc_setAssociatedObject(bar, &kMWWatchedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSUInteger n = 0;
    for (UIGestureRecognizer *g in bar.gestureRecognizers) if ([g isKindOfClass:[UIPanGestureRecognizer class]]) { [g addTarget:[self shared] action:@selector(dragged:)]; n++; }
    UIGestureRecognizer *note = [[UIGestureRecognizer alloc] initWithTarget:nil action:NULL];
    note.cancelsTouchesInView = NO; note.delaysTouchesBegan = NO; note.delaysTouchesEnded = NO; note.delegate = [self shared];
    [bar addGestureRecognizer:note];
    DMLog([NSString stringWithFormat:@"[mwdrag] title bar watched (%lu drag recognisers of MilkyWay's on it)", (unsigned long)n]);
}
+ (void)watch:(UIView *)handle {
    if (!handle || objc_getAssociatedObject(handle, &kMWWatchedKey)) return;
    objc_setAssociatedObject(handle, &kMWWatchedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIGestureRecognizer *g in handle.gestureRecognizers) if ([g isKindOfClass:[UIPanGestureRecognizer class]]) [g addTarget:[self shared] action:@selector(resized:)];
    UIGestureRecognizer *note = [[UIGestureRecognizer alloc] initWithTarget:nil action:NULL];
    note.cancelsTouchesInView = NO; note.delaysTouchesBegan = NO; note.delaysTouchesEnded = NO; note.delegate = [self shared];
    [handle addGestureRecognizer:note];
}
@end
static void DMRestyleWindowButtons(AXWindowView *w) {
    // Like a macOS window: no app name in the title bar, and a darker title bar (light or dark with the system appearance).
    // macOS-style rounded corners on all four sides (the bottom used to be square), and a hairline edge for definition.
    BOOL darkStyle = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
    w.clipsToBounds = YES;
    w.layer.cornerRadius = kMilkyWayCorner;
    w.layer.cornerCurve = kCACornerCurveContinuous;
    w.layer.borderWidth = 0.5;
    w.layer.borderColor = (darkStyle ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.14]).CGColor;
    @try {
        UIView *bar = [w valueForKey:@"titleBar"];
        UIView *label = [w valueForKey:@"titleLabel"];
        BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
        if ([bar isKindOfClass:[UIView class]]) bar.backgroundColor = dark ? [UIColor colorWithWhite:0.19 alpha:1.0] : [UIColor colorWithWhite:0.91 alpha:1.0];
        if ([bar isKindOfClass:[UIView class]]) [DMMWResizeCatchUp watchTitleBar:bar];
        DMTitleTapAttach(bar, kDMTitleMilkyWay);   // (its double tap ours, MilkyWay4's own switched off: TitleBarTap.h)
        if ([bar isKindOfClass:[UIView class]]) DMPinSyncBarButton(bar, DMPinStageKeyForBundle([w bundleIdentifier]), NO, [DMActiveBundleForLights() isEqualToString:[w bundleIdentifier]]);
        if ([label isKindOfClass:[UIView class]]) { label.hidden = YES; label.alpha = 0.0; }
    } @catch (id e) {}
    NSArray *names = @[@"closeButton", @"minButton", @"maxButton"];
    NSMutableArray *mwButtons = [NSMutableArray array], *mwDots = [NSMutableArray array];
    for (int i = 0; i < 3; i++) {
        UIButton *b = nil;
        @try { b = [w valueForKey:names[i]]; } @catch (id e) {}
        if (![b isKindOfClass:[UIButton class]]) continue;
        UIView *dot = objc_getAssociatedObject(b, kMWDotKey);
        if (!dot) {
            dot = DMMakeLightDot(i, NO, NULL);
            [b addSubview:dot];
            objc_setAssociatedObject(b, kMWDotKey, dot, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (i == 0 && !objc_getAssociatedObject(b, kMWRedKey)) {   // red is a force quit, like on the status bar
            objc_setAssociatedObject(b, kMWRedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [b removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
            __weak AXWindowView *weakWindow = w;
            [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { NSString *bid = [weakWindow bundleIdentifier]; if (bid.length) DMForceQuitBundle(bid); }] forControlEvents:UIControlEventTouchUpInside];
        }
        b.backgroundColor = [UIColor clearColor];
        b.layer.cornerRadius = 0.0;
        CGFloat barHeight = b.superview.bounds.size.height;
        BOOL atDefault = fabs(b.frame.size.width - 16.0) < 0.5 && (fabs(b.frame.origin.x - (4.0 + 24.0 * i)) < 0.5);
        if (atDefault && barHeight > 8.0) b.frame = CGRectMake(4.0 + kLightCell * i, 0, kLightCell, barHeight);
        dot.center = CGPointMake(b.bounds.size.width / 2.0, b.bounds.size.height / 2.0);
        [b bringSubviewToFront:dot];
        [mwButtons addObject:b]; [mwDots addObject:dot];
    }
    if (mwButtons.count) {   // (grey on an inactive window, symbols on hover or press)
        __weak AXWindowView *weakW = w;
        DMLightGroupAttach(((UIView *)mwButtons.firstObject).superview, mwButtons, mwDots, ^NSString *{ return [weakW bundleIdentifier]; });
    }
    // MilkyWay resizes a window from a single named handle, "sizeChanger" (confirmed by reading it live via valueForKey: —
    // this project already drives it in DMFakeResize/DMKeepFit, so its existence and name are established fact, not a guess).
    // The grip is added as ITS subview, in the corner of the handle's OWN bounds nearest the window's bottom-right, so it
    // lands correctly whether "sizeChanger" turns out to be a small corner box or a full-height edge strip — either way its
    // own bottom-right corner sits at the window's bottom-right resize corner.
    @try {
        UIView *sizeChanger = [w valueForKey:@"sizeChanger"];
        if ([sizeChanger isKindOfClass:[UIView class]] && sizeChanger.bounds.size.width > 1.0 && sizeChanger.bounds.size.height > 1.0) {
            UIView *grip = objc_getAssociatedObject(sizeChanger, kMWGripKey);
            if (!grip) {
                grip = DMMakeResizeGrip();
                [sizeChanger addSubview:grip];
                objc_setAssociatedObject(sizeChanger, kMWGripKey, grip, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            // MilkyWay4 puts its resize handle as a grey button at the RIGHT END OF THE TITLE BAR, though it resizes like a bottom-right corner
            // (width follows the finger's x, height its y; measured live, M1 pipeline task 5). For the same look as our Aerial 3.0 theme it is
            // moved to the window's bottom-right corner as a 32 pt clear box with our grip 12 pt in from the corner -- where a macOS window is
            // resized -- and kept there after MilkyWay's own layout passes (this runs after each of them).
            if (sizeChanger.superview != w) { [sizeChanger removeFromSuperview]; [w addSubview:sizeChanger]; }
            CGRect cf = CGRectMake(w.bounds.size.width - 32.0, w.bounds.size.height - 32.0, 32.0, 32.0);
            if (!CGRectEqualToRect(sizeChanger.frame, cf)) sizeChanger.frame = cf;
            sizeChanger.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
            if (sizeChanger.backgroundColor && ![sizeChanger.backgroundColor isEqual:[UIColor clearColor]]) sizeChanger.backgroundColor = [UIColor clearColor];
            for (UIView *sub in sizeChanger.subviews) if (sub != grip && !sub.hidden) sub.hidden = YES;   // (MilkyWay's own diagonal bar)
            [w bringSubviewToFront:sizeChanger];
            // The box is clear, and the render server sends a touch on a clear layer to whatever is drawn under it: the app's own
            // content. Only the drawn grip and the window's rounded corner reached SpringBoard, so a drag started 18-22 pt in (between
            // them, right where the grip is drawn) went to the app and did nothing (M1, injected drags). Opaque for hit-testing, the
            // whole box takes the touch; nothing is drawn.
            SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
            if ([sizeChanger.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(sizeChanger.layer, opaque, YES);
            [DMMWResizeCatchUp watch:sizeChanger];
            grip.hidden = sizeChanger.hidden || !DMShowResizeHandlesForStage(w);
            grip.backgroundColor = DMResizeGripColorFor([w bundleIdentifier], darkStyle);
            grip.transform = CGAffineTransformMakeRotation(M_PI_4);   // "\" — points into the bottom-right corner
            grip.center = CGPointMake(32.0 - kMilkyWayCorner, 32.0 - kMilkyWayCorner);   // 12 pt in from the corner, like Aerial 3.0
            [sizeChanger bringSubviewToFront:grip];
        }
    } @catch (id e) {}
}
// (forward declarations StatusBar.x had for the code below)
static void DMAerialKeyboardOut(NSString *why);
static void DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle);
static void DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame));
static void DMSetStageIntent(UIView *stage, CGRect frame);
static void DMStageSetLayoutNote(UIView *st, id saved);   // (below, with the turn's notes)
static CGRect DMFitInto(CGRect f, CGRect usable);
static void DMSetStageIntent(UIView *stage, CGRect frame);
// ---- remembered window positions ------------------------------------------------------------------------------------------
// Every window remembers where its owner (a layout from the Window menu, or a drag / resize by hand) last put it. Aerial's own "fit to
// screen" logic can move windows around when the screen briefly changes (the Cover Sheet coming down, rotation); whenever that happens the
// window goes straight back, and a window that comes back from being minimized always returns to its remembered place.
static CFTimeInterval gLockingUntil = 0;   // the screen is being locked until then: Aerial's minimize-all is ignored
static const void *kStageGestureKey = &kStageGestureKey;   // a drag / resize by hand is in progress
static const void *kStageIntentSizeKey = &kStageIntentSizeKey;    // the screen size the remembered frame belongs to
static const void *kStageByOrientKey = &kStageByOrientKey;        // {"L": frame, "P": frame}: where the window is in each orientation
static const void *kStageLayoutNameKey = &kStageLayoutNameKey;    // the layout it is in (TurnPlace.h), noted while the screen is still (DMNoteWindowLayouts)
// The layout noted for a window comes back with it after a respring (1.8.2.1, plans/v1821-f1.md). A window that is not shown keeps the layout it had when it
// was last on screen (only the shown ones are noted) and only its view held it: after a respring a Fill window of another desktop was in no layout, so a
// Position change only kept it out of the Dock, and back at the bottom it stayed 1142 wide (M1, regression 1.8.2 F1). Saved with its place
// (DMSaveWindowState), put back where the restore places it (DMRestoreStep); a name that is no layout here is neither saved nor put back.
static NSString *DMStageLayoutNote(UIView *st) {
    NSString *n = objc_getAssociatedObject(st, kStageLayoutNameKey);
    return [n isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed(n.UTF8String) >= 0 ? n : nil;
}
static void DMStageSetLayoutNote(UIView *st, id saved) {
    NSString *n = [saved isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed([(NSString *)saved UTF8String]) >= 0 ? [(NSString *)saved copy] : nil;
    objc_setAssociatedObject(st, kStageLayoutNameKey, n, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSString *DMOrientKey(void) { CGSize s = [UIScreen mainScreen].bounds.size; return s.width > s.height ? @"L" : @"P"; }
static void DMKeepStagePlace(UIView *stage, CGRect frame);
static void DMSetStageIntent(UIView *stage, CGRect frame) {
    // (a window opened in the last 2 s: the place we give it is held against Aerial's own late re-placements, see DMAerialMoveStage)
    NSNumber *born = objc_getAssociatedObject(stage, kA5BornKey);
    CFTimeInterval now = CACurrentMediaTime();
    if (gAerialFlavor == 5 && born && now - born.doubleValue < 2.0 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(stage, frame, MAX(born.doubleValue + 2.0, now + 0.6));
    DMKeepStagePlace(stage, frame);
}
// The place kept for a window: where it comes back when shown again (DMEnforceStageFrame, Aerial's fit-to-screen pass answered), and Aerial's own
// remembered frame with it. DMSetStageIntent's, with no hold: also for a window brought back minimized by the restore (DMRestoreStep).
static void DMKeepStagePlace(UIView *stage, CGRect frame) {
    DMAerial5SyncState(stage, frame);
    objc_setAssociatedObject(stage, kStageIntentKey, [NSValue valueWithCGRect:frame], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(stage, kStageIntentSizeKey, [NSValue valueWithCGSize:[UIScreen mainScreen].bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableDictionary *by = objc_getAssociatedObject(stage, kStageByOrientKey);
    if (!by) { by = [NSMutableDictionary dictionary]; objc_setAssociatedObject(stage, kStageByOrientKey, by, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    by[DMOrientKey()] = [NSValue valueWithCGRect:frame];
}
// The Dock moved in Settings: a window in a layout has followed (above, and Fit's tiles) or follows here; any other that lies under the Dock now comes out of it.
// Every desktop's windows, on every engine (code review 1.8.2, 6: Stage Manager fitted its stages not on screen, while Aerial's, Zetsu's and MilkyWay4's
// windows of another Mac Switcher desktop and minimized ones came back under the Dock): a window that is not shown is placed now, without a move, as a turn
// places one (DMRelayoutForOrientation) -- into its layout of the new desktop, else kept inside it; Stage Manager's stages the same, in the model, each window
// into the layout it was in when last on screen (a Fill window of another desktop is Fill beside the Dock there, as on the other engines).
static void DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) {
    DM_FEATURE_MARK("dock-position-moved");
    // (no thickness taken since the Position changed -- the Dock away over a full-screen app --: the windows are placed against SpringBoard's figure, so the strip
    //  keeps it, and the Dock's first measured thickness is a change from it, followed as any other. Before, the desktop moved to the real strip and no window
    //  followed: a Fill window ended short of the Dock or under it, code review 1.8.2.2, second pass 4)
    if (DMDockSideNow([UIScreen mainScreen].bounds.size) && gDMDockStrip.settled <= 0) gDMDockStrip.placed = gDMDockSideStripUsed;
    DMLog([NSString stringWithFormat:@"[dockside] the Dock moved or changed its thickness: the desktop is now %@", NSStringFromCGRect(DMUsableArea())]);
    DMNativeLayoutForDesktop(NO);   // (Finder's windows, on every engine)
    DMDesktopAreaChanged();         // (and any desktop file under the Dock comes out of it: Desktop.h -dm_placesArea:)
    if (DMSMEngine()) {
        gSMIPadDesktopScope++;   // (the iPad's desktop: its own stage's windows, never the TV's -- 1.8.7, see gSMIPadDesktopScope)
        NSDictionary<NSString *, NSValue *> *frames = DMSMOpenWindowFrames();
        CGRect area = DMSMUsableAreaForIdentity(nil, NULL); CGSize scr = [UIScreen mainScreen].bounds.size;
        // (the windows under the Dock now come out of it in one request for the whole stage, as layouts are placed. Asked for one by one, each became the stage's
        //  frontmost -- DMSMRequestWindow marks the window it names -- and a window behind came in front of the one in use: A12Z 18.5, 9 Nov, Left picked in Settings.
        //  A window in a layout is named with its layout again: the request for the layouts just made may not be in the model yet, and this one would undo it)
        NSMutableDictionary<NSString *, id> *places = [NSMutableDictionary dictionary];
        for (NSString *b in frames) {
            CGRect f = frames[b].CGRectValue;
            if (layouts[b] || CGRectEqualToRect(CGRectIntegral(f), CGRectIntegral(CGRectMake(0, -kSMBarH, scr.width, scr.height + kSMBarH))) || CGRectContainsRect(CGRectInset(area, -1.0, -1.0), f)) continue;
            CGRect kept = MSBDDockSideKeepOut(f, area, MSBDDockKeepMove);
            DMTitleRecordFollowDesktopSM(b, f, kept);
            places[b] = [NSValue valueWithCGRect:kept];
        }
        if (places.count) {
            for (NSString *b in layouts) if (frames[b]) places[b] = layouts[b];
            DMSMApplyPlacesIn(places, DMSMWorkingStage());
        }
        // (the stages not on screen: the layouts their windows had when last on screen, DMSMTurnNote; the ones read before the change for the stage on screen)
        NSMutableDictionary<NSString *, NSString *> *noted = [DMSMTurnLayouts() mutableCopy];   // (also from before a respring, 1.8.2.1)
        if (layouts) [noted addEntriesFromDictionary:layouts];
        DMSMFitHiddenStages(frames.count ? DMSMWorkingStage() : nil, noted, nil);   // (the other desktops too, as a turn does)
        gSMIPadDesktopScope--;
        DMMSWDockMovedRecords();
        return;
    }
    CGSize scr = [UIScreen mainScreen].bounds.size;
    unsigned placed = 0;
    for (UIView *st in DMAerialStagesAll()) {
        BOOL away = [objc_getAssociatedObject(st, kMSWAwayKey) boolValue];
        if ([objc_getAssociatedObject(st, kStageClosingKey) boolValue] || (!away && DMFitEnabled() && [gFitGroup containsObject:DMStageBundle(st) ?: @""])) continue;   // (leaving; this desktop's tiles: Fit's own)
        NSString *name = objc_getAssociatedObject(st, kStageLayoutNameKey);
        if (!away && !st.hidden && !DMStageMinimized(st)) {   // (on screen: moved there)
            CGRect w = DMSnapWindowOf(st);
            if (CGRectIsNull(w) || CGRectIsEmpty(w)) continue;
            CGRect t = name ? DMLayoutFrameWindow(name) : MSBDDockSideKeepOut(w, DMUsableArea(), MSBDDockKeepMove);   // (kept inside the new desktop, as a turn keeps windows inside: back at the bottom, above the Dock)
            if (!CGRectIsNull(t) && !CGRectEqualToRect(t, w)) DMTitleRecordFollowDesktopView(st, st.frame, DMSnapEngineFrameFor(st, t));
            if (!CGRectIsNull(t) && !CGRectEqualToRect(t, w)) { DMBehindDockPlacedByUs(st, @"the Dock moved or its room changed: out from under it"); DMSnapMoveEngineTo(st, t); }   // (as Stage Manager's, which takes the mark there: 1.8.7.5)
            continue;
        }
        if (!st.hidden) continue;   // (the engine's own minimized form, Aerial's round icon or Zetsu's pill, or on its way into the Dock: the engine brings it back)
        // (another desktop's, or minimized into the Dock: from where it comes back -- its kept place, for this shape -- to where it now goes)
        NSValue *was = objc_getAssociatedObject(st, kStageIntentKey), *forSize = objc_getAssociatedObject(st, kStageIntentSizeKey);
        CGRect from = was && (!forSize || CGSizeEqualToSize(forSize.CGSizeValue, scr)) ? was.CGRectValue : st.frame;
        CGRect w = DMSnapWindowOfFrame(st, from);
        if (CGRectIsNull(w) || CGRectIsEmpty(w)) continue;
        CGRect t = name ? DMLayoutFrameWindow(name) : MSBDDockSideKeepOut(w, DMUsableArea(), MSBDDockKeepMove);
        if (CGRectIsNull(t) || CGRectIsEmpty(t) || CGRectEqualToRect(t, w)) continue;
        CGRect f = DMSnapEngineFrameFor(st, t);
        DMTitleRecordFollowDesktopView(st, from, f);
        gStageFrameBypass = YES; DMSetStageFrameSafe(st, f); gStageFrameBypass = NO;
        DMSetStageIntent(st, f);
        placed++;
    }
    if (placed) { DM_FEATURE_MARK("dock-position-moved-hidden"); DMLog([NSString stringWithFormat:@"[dockside] %u window(s) not on screen (another desktop's, minimized) placed for the new desktop", placed]); }
    DMMSWDockMovedRecords();
}
// The Dock at its side changed its thickness (DMDockSideStripNow: its recents, Apple's App Library icon, a Handoff tile, a Dock setting of ours -- Icon Size,
// the apps it shows; taken once settled): the desktop follows it, and every window with it on every engine, as a Position change places them -- a window in a
// layout goes into the same layout of the new desktop (a Fill window wider or narrower), any other one is kept out of the Dock; the other desktops' and minimized
// ones too. The layouts are read against the Dock as it was. Both ways: thinner (17.5 F3: the desktop had kept 17.6 pt of the old Dock), thicker (A12Z F5: a
// Fill window 1.2 pt under it). 1.8.2.2.
static void DMDockSideThicknessChanged(double was, double now, int side) {
    if (DMDockSideNow([UIScreen mainScreen].bounds.size) != side) return;   // (turned or moved meanwhile: that change's own)
    gDMDockSideStripHeld = was;   // (the layouts as they were: read against the Dock before the change)
    gSMIPadDesktopScope++;   // (the iPad's Dock: its own stage's windows, 1.8.7)
    NSDictionary *layouts = DMSMEngine() ? DMSMLayoutsNow() : nil;
    gDMDockSideStripHeld = -1.0;
    NSDictionary<NSString *, NSValue *> *wasSMFrames = (DMSMEngine() && layouts.count && DMTitleRecordSMAny()) ? DMSMOpenWindowFrames() : nil;
    DMLayoutNoteHold(2.4);   // (the other engines' noted layouts stay the old desktop's until the windows are placed)
    DM_FEATURE_MARK("dock-side-thickness-follow");
    DMLog([NSString stringWithFormat:@"[dockside] the Dock's thickness changed: %.1f -> %.1f pt; the desktop follows it (%@), windows in a layout follow it %@", was, now, NSStringFromCGRect(DMUsableArea()), layouts]);
    if (DMSMEngine() && layouts.count) DMTitleRecordFollowDesktopSMLayouts(layouts, wasSMFrames, DMSMWorkingStage());
    if (DMSMEngine()) { if (layouts.count) DMSMApplyLayouts(layouts); }
    else if (DMFitEnabled()) DMApplyGroupSlots(nil);
    DMDockPositionMoved(layouts);
    gSMIPadDesktopScope--;
}
static void DMRememberStageFrame(UIView *stage) {
    if (!stage || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] || DMStageMinimized(stage)) return;
    // (a window being closed has no place to keep: a move or layout finishing after the close began -- its app's exit forgets the place,
    //  AppExitForget -- would bring the frame back, as would a window growing to full screen; 1.4.2)
    if ([objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    if (stage.frame.size.width < 150.0 || stage.frame.size.height < 150.0) return;
    CGRect own = stage.frame; own.origin.y -= DMAutoHideShiftOf(stage);   // (a window the auto-hiding status bar has moved down for a moment: its own place)
    NSValue *hold = objc_getAssociatedObject(stage, kA5EntranceTargetKey);
    if (hold) own = hold.CGRectValue;   // (just flown in from full screen: where it landed, not a fit-to-screen frame Aerial set in between)
    DMSetStageIntent(stage, own);
    NSString *bundleID = DMStageBundle(stage);
    if (bundleID.length) { if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary]; gLastWindowFrames[bundleID] = [NSValue valueWithCGRect:own]; }
}
// A window put back at its frame before the commit that would draw Aerial's change of it: no animation, laid out, and on Aerial 5 our corner mask
// set from the app holder in the same transaction (1.8.7.9). The mask was set only by the frame watcher, and its pass before a commit runs before
// the put-backs: with the watcher idle, the mask kept the size Aerial's fit-to-screen pass gave the holder while the window was put back, and the
// commit drew the app cut 52 x 32 pt along the right and bottom edges for one frame (KT's M1 recording, 18 Nov: a Finder open or close over a
// Fill window; KT's report of a window behind that briefly shrinks). Used by every put-back of Aerial's moves: DMEnforceStageFrame and the entrance
// hold (DMA5HoldEntranceFrame). Aerial 3.0, Zetsu, MilkyWay4 and Stage Manager have no such mask (DMA5MacGeometry NO).
static BOOL DMA5MaskOld(void) {   // (debug: /tmp/msb-a5-maskold, 1.8.7.8's order -- the mask only from the frame watcher -- for before/after rows)
#if DEBUG
    return DMTestFlag("/tmp/msb-a5-maskold");
#else
    return NO;
#endif
}
static void DMStagePutBack(UIView *stage, CGRect frame) {
    [UIView performWithoutAnimation:^{ stage.frame = frame; [stage layoutIfNeeded]; }];
    if (DMA5MacGeometry() && !DMA5MaskOld()) DMA5SyncHostMaskBy(stage, "the put-back");
}
static void DMEnforceStageFrame(UIView *stage, NSString *why) {
    NSValue *intent = objc_getAssociatedObject(stage, kStageIntentKey);
    if (!intent || [objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] || [objc_getAssociatedObject(stage, kStageGestureKey) boolValue]) return;
    NSValue *forSize = objc_getAssociatedObject(stage, kStageIntentSizeKey);
    if (forSize && !CGSizeEqualToSize(forSize.CGSizeValue, [UIScreen mainScreen].bounds.size)) return;   // the screen has turned: this frame is for the other shape
    if ([objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || DMStageMinimized(stage)) return;   // leaving (full screen) or hidden: nothing to keep
    CGRect want = intent.CGRectValue;
    CGFloat shift = DMAutoHideShiftOf(stage);   // (moved down by the auto-hiding status bar: compared and put back at its own place, the move kept)
    CGRect cur = stage.frame; cur.origin.y -= shift;
    if (fabs(cur.origin.x - want.origin.x) < 0.01 && fabs(cur.origin.y - want.origin.y) < 0.01 && fabs(cur.size.width - want.size.width) < 0.01 && fabs(cur.size.height - want.size.height) < 0.01) return;   // (float rounding only)
    DMLog([NSString stringWithFormat:@"[aerial] %@ moved %@ -> %@ by %@: put back", DMStageBundle(stage), NSStringFromCGRect(want), NSStringFromCGRect(cur), why]);
    CGRect vis = want; vis.origin.y += shift;
    gStageFrameBypass = YES;
    DMStagePutBack(stage, vis);
    gStageFrameBypass = NO;
    if (shift) DMAutoHideNoteFrame(stage);
}
// ---- the screen turns (portrait <-> landscape) ----
// Windows are laid out for one screen shape. When it changes: Fit to Window windows are tiled again for the new shape; every other window
// goes to where it was the last time the screen had that shape, or else to the same relative place and size; frames that no longer fit
// are pulled back inside the screen. Nothing changes which window is in front.
static CGSize gLaidOutScreen = {0, 0};
// A window's frame fitted into the usable area (an engine's frame and DMLayoutFrame(@"fill")): no bigger than it and inside it -- and since 1.7.0
// no smaller than a window may be (WindowMinSize.h, as Stage Manager's; it grows from its top-left corner, as NativeWindow.h's DMNativeClamp keeps
// our native windows' minSize): the frames this decides are a window brought back after a respring, a turn's scaled or remembered frame, the
// place a new window had last (Aerial 5.x, MilkyWay4), a window left shrunk. A frame saved smaller by an older build, or scaled below it by a turn
// (a 320 pt landscape window is 240 pt in portrait), comes back at the minimum.
static CGRect DMFitInto(CGRect f, CGRect usable) {
    CGSize m = DMEngineWindowMin();
    CGRect g = MSBDWindowMinFit(f, usable, m);
    if ((f.size.width < m.width - 0.5 || f.size.height < m.height - 0.5) && (g.size.width > f.size.width + 0.5 || g.size.height > f.size.height + 0.5)) {
        DM_FEATURE_MARK("window-min-size-fit");
        DMLog([NSString stringWithFormat:@"[minsize] a window's frame %@, smaller than a window may be, fitted into the desktop as %@", NSStringFromCGRect(f), NSStringFromCGRect(g)]);
    }
    return g;
}
static CGRect DMScaleFrame(CGRect f, CGSize from, CGSize to) {
    CGFloat sx = to.width / from.width, sy = to.height / from.height;
    CGRect w = DMA5WindowFromStage(f);   // (Aerial 5.0: the drawn window is what keeps its proportions, not the bigger stage)
    return DMA5StageFromWindow(CGRectMake(w.origin.x * sx, w.origin.y * sy, w.size.width * sx, w.size.height * sy));
}
// 1.7.4 item 5 (TurnPlace.h, the rule Stage Manager's windows have, DMSMWatchTurn): which layout each window of the desktop on screen is in -- Fill, a
// half, a quarter --, noted about once a second while the screen keeps its shape, so a turn puts it into the same layout of the new shape. Before,
// a turn scaled it (DMScaleFrame) or took its frame from the last time in that shape: a left half came back off its half by the menu bar's and the
// Dock's points, a window given another half meanwhile went back to the old one. The window as placed: its own place (the auto-hiding bar's shift
// left out), not while a hand moves it, while it flies in or out, or while it is not shown (minimized, on another desktop: it keeps what it had).
// Held for a moment after every shape change (gLayoutNoteHold): the records are the old shape's until the turn has placed the windows.
static CFTimeInterval gLayoutNoteHold = 0;
static void DMLayoutNoteHold(CFTimeInterval seconds) { gLayoutNoteHold = MAX(gLayoutNoteHold, CACurrentMediaTime() + seconds); }
static BOOL DMLayoutNotesHeld(void) { return CACurrentMediaTime() < gLayoutNoteHold; }
static CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
static void DMNoteWindowLayouts(void) {
    if (DMLayoutNotesHeld() || gMSWSwitching || DMSwitcherVisible()) return;
    NSArray<UIView *> *stages = DMAerialStages();
    if (!stages.count) return;
    CGRect u = DMUsableArea(); CGSize scr = [UIScreen mainScreen].bounds.size;   // (one measurement for the nine: DMLayoutFrame measures again each time)
    // (asked again after that measurement: it may itself have seen a side Dock change its thickness, and then the notes are held -- DMDockSideStripNow. Noted
    //  against u, the new desktop, before the windows were placed, a Fill window was in no layout and did not follow, 17.5 F3 again; code review 1.8.2.2, 1)
    if (DMLayoutNotesHeld()) return;
    CGRect t[kMSBDTurnLayoutCount];
    for (int i = 0; i < kMSBDTurnLayoutCount; i++) t[i] = DMA5StageFromWindow(DMWindowSlotInArea(@(kMSBDTurnLayouts[i]), u, scr));   // (= DMLayoutFrame)
    for (UIView *st in stages) {
        if (st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageGestureKey) boolValue] || [objc_getAssociatedObject(st, kStageEnteringKey) boolValue]
            || [objc_getAssociatedObject(st, kStageClosingKey) boolValue] || !DMStageBundle(st).length) continue;
        CGRect f = st.frame; f.origin.y -= DMAutoHideShiftOf(st);
        int i = MSBDTurnLayoutIndex(f, t, kMSBDTurnLayoutCount, kMSBDTurnLayoutTolerance);
        NSValue *tp = objc_getAssociatedObject(st, &kStageTurnPlacedKey);   // (put back by a turn where it was in this shape: in no layout while it stays there, 1.7.5 item 14)
        if (tp) { bool keep = false; i = MSBDTurnNoteIndex(f, i, tp.CGRectValue, kMSBDTurnPlacedTolerance, &keep); if (!keep) objc_setAssociatedObject(st, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        objc_setAssociatedObject(st, kStageLayoutNameKey, i >= 0 ? @(kMSBDTurnLayouts[i]) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// Requirement: when a window of a Fit to Window tiling is closed, the others should grow into the space, like the layout was made for them alone. Watched
// from the 0.2 s tick against the group as it was on the previous tick (the app's exit no longer takes it out of the group, see _didExitWithContext:),
// and a window taken out by being dragged or given a layout by hand still has its
// stage, so it is not mistaken for a close. Minimizing is not a close: a minimized window keeps its place and the others don't move.
// Two or more left: they are tiled again for their number (halves, a half and two quarters), each keeping its place -- it grows into the space
// that opened, the window next to it as on a Mac (FitPlan.h, the one rule of every engine). One left: it fills the usable area.
// Keyboard Phase (iPad 2, Aerial 5.0): the tiling can end up with slots that overlap -- seen: 4 windows with Settings = "left" (a half) and Safari =
// "topleft" (a quarter) after Settings came back from full screen with the green light while Safari opened, and the state was saved and restored
// like that after a respring (Safari hidden under Settings; fitcheck said ok because each window was exactly in its own slot). When two slots of the
// group overlap for 2 ticks, the group gets the standard slots for its size again, in the windows' order on the screen (left first, then top).
static void DMFitRepairOverlappingSlots(void) {
    static int badTicks = 0;
    if (gFitGroup.count < 2 || gFitSlots.count != gFitGroup.count || !DMFitEnabled()) { badTicks = 0; return; }   // (the cheap checks first)
    BOOL bad = NO;
    NSArray *g = [gFitGroup copy];
    // (perf: the answer depends only on the slot names and the usable area, so it is worked out again only when the slots or the screen change,
    // and at least once a second; the "2 bad ticks in a row" rule below is unchanged)
    static NSDictionary *lastSlots = nil; static CGSize lastScreen; static CFTimeInterval lastAt = 0; static BOOL lastBad = NO, lastNull = NO;
    CFTimeInterval now = CACurrentMediaTime(); CGSize screen = [UIScreen mainScreen].bounds.size;
    if ([lastSlots isEqualToDictionary:gFitSlots] && CGSizeEqualToSize(screen, lastScreen) && now - lastAt < 1.0) {
        if (lastNull) { badTicks = 0; return; }
        bad = lastBad;
    } else {
        BOOL null = NO;
        NSMutableArray<NSValue *> *frames = [NSMutableArray arrayWithCapacity:g.count];   // (each slot frame once, not once per pair)
        // (the slots as cut, not as the tiles are given: a tile too small for a window grows over its neighbour on purpose -- DMWindowSlotInArea,
        //  a shorter desktop than our iPads', a big Dock -- and taken for a wrong slot here, the same slots were laid out again every 0.4 s)
        CGRect u = DMUsableArea();
        for (NSString *b in g) { CGRect f = gFitSlots[b] ? DMLayoutFrameInArea(gFitSlots[b], u, screen) : CGRectNull; if (CGRectIsNull(f)) { null = YES; break; } [frames addObject:[NSValue valueWithCGRect:f]]; }
        for (NSUInteger i = 0; !null && i < g.count && !bad; i++) for (NSUInteger j = i + 1; j < g.count && !bad; j++) {
            CGRect a = frames[i].CGRectValue, b = frames[j].CGRectValue;
            CGRect x = CGRectIntersection(a, b);
            if (!CGRectIsNull(x) && x.size.width * x.size.height > 0.1 * MIN(a.size.width * a.size.height, b.size.width * b.size.height)) bad = YES;
        }
        lastSlots = [gFitSlots copy]; lastScreen = screen; lastAt = now; lastBad = bad; lastNull = null;
        if (null) { badTicks = 0; return; }
    }
    if (!bad) { badTicks = 0; return; }
    if (++badTicks < 2) return;
    badTicks = 0;
    BOOL (^before)(CGRect, CGRect) = ^BOOL(CGRect a, CGRect b) { return fabs(a.origin.x - b.origin.x) > 16.0 ? a.origin.x < b.origin.x : a.origin.y < b.origin.y; };
    NSArray *members = [g sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        CGRect fa = DMStageForBundle(a).frame, fb = DMStageForBundle(b).frame;
        return before(fa, fb) ? NSOrderedAscending : (before(fb, fa) ? NSOrderedDescending : NSOrderedSame);
    }];
    NSArray *names = DMDefaultSlotNames(g.count);
    NSArray *slots = [[names subarrayWithRange:NSMakeRange(0, MIN(names.count, g.count))] sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        CGRect fa = DMLayoutFrame(a), fb = DMLayoutFrame(b);
        return before(fa, fb) ? NSOrderedAscending : (before(fb, fa) ? NSOrderedDescending : NSOrderedSame);
    }];
    NSDictionary *old = [gFitSlots copy];
    gFitSlots = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < members.count && i < slots.count; i++) gFitSlots[members[i]] = slots[i];
    DMLog([NSString stringWithFormat:@"[fit] overlapping tiles %@ repaired: %@", old, gFitSlots]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
}
BOOL gFitClosureCheckDue = NO;   // set where a window is marked as closing (and when an app exits): the next tick checks for closed tiles
static NSArray<NSString *> *gFitWatchPrevious = nil;   // (the group as the closure check last saw it)
// The group has just been changed on purpose, not by a window closing (Mac Switcher: a window dragged onto another desktop -- its tiles closed up
// already): the closure check takes the group as it is now, so it does not count the window that left as closed and tile the rest again.
static void DMFitWatchSync(void) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; }
void DMFitWatchSyncExtern(void) { DMFitWatchSync(); }
static void DMWatchFitClosures(void) {
    DM_PERF("fitrepair", DMFitRepairOverlappingSlots());
    for (NSString *b in [gFreeWindows allObjects]) if (!DMStageForBundle(b)) { [gFreeWindows removeObject:b]; DMLog([NSString stringWithFormat:@"[fit] %@ (No Fit) closed: tiled again next time", b]); }
    NSArray<NSString *> *now = gFitGroup ? [gFitGroup copy] : @[];
    NSArray<NSString *> *before = gFitWatchPrevious;
    gFitWatchPrevious = now;
    if (!before.count || !DMFitEnabled()) return;
    // (perf: the per-tile check runs when something happened -- the stage list changed (a window came or went, by us or the engine), the group
    // changed, a window was marked as closing or an app exited, or a tile was held for SofaScore's relaunch last time -- and at least once a
    // second as a safety net; otherwise nothing can have closed. Before, it ran on every 0.2 s tick.)
    static NSArray *lastStages = nil; static CFTimeInterval lastFull = 0; static BOOL heldForSofa = NO;
    NSArray *stagesNow = DMAerialStages();
    CFTimeInterval t = CACurrentMediaTime();
    BOOL due = gFitClosureCheckDue || heldForSofa || t - lastFull >= 1.0 || ![before isEqualToArray:now] || !lastStages || ![lastStages isEqualToArray:stagesNow];
    lastStages = [stagesNow copy];
    if (!due) return;
    gFitClosureCheckDue = NO; lastFull = t; heldForSofa = NO;
    {   // A window going full screen (green) has not closed: it leaves the group and the others keep their tiles, as with the Stage Manager engine; it
        // takes its tile back when it returns (DMRememberFitForFullScreen / DMFitRejoinAfterFullScreen). Taken for a close, the window left was
        // tiled again to fill the screen -- behind the app going full screen, and over it until the window layer went behind the apps, a flash of
        // the wrong app (frame by frame, iPad 2, Aerial 5.0 / 5.1, 24 Oct 2026).
        // (1.8.7.5, audit L28 of 1.8.7.2: Zetsu's and MilkyWay4's green close the window itself, so no stage is left to carry that mark: the tile was
        //  taken for a closed one, and the window left slid to Fill -- mostly under the green's cover -- and back when the app returned. One rule for
        //  every engine: the app the green named (DMRememberFitForFullScreen, every engine's green on a tiled window) whose window is gone or closing has
        //  gone full screen too -- once per green, so a later real close of its window still closes its tile up. The record goes when the app is
        //  back as a window, is placed from the Window menu, or quits while full screen (which closes its tile up then: DMFitFullScreenAppGone).)
        BOOL leftForFull = NO;
        for (NSString *b in before) {
            UIView *st = DMStageForBundle(b);
            BOOL named = !gFSFitLeft && [b isEqualToString:gFSFitBundle];
            BOOL going = st && [objc_getAssociatedObject(st, kStageGoingFullKey) boolValue];
            if (!going && named && (!st || [objc_getAssociatedObject(st, kStageClosingKey) boolValue])) going = YES;
            if (going && [gFitGroup containsObject:b]) {
                if (named) gFSFitLeft = YES;
                DMFitGroupForget(b); leftForFull = YES;
                DM_FEATURE_MARK("fit-full-screen-keeps-tiles");
                DMLog([NSString stringWithFormat:@"[fit] %@ goes full screen: the other %lu window(s) keep their tiles", b, (unsigned long)gFitGroup.count]);
            }
        }
        if (leftForFull) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; return; }
    }
    NSMutableArray<NSString *> *closed = [NSMutableArray array];
    extern BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);
    for (NSString *b in before) {
        UIView *st = DMStageForBundle(b);
        if (DMSofaRelaunchKeepsFrame(b)) { heldForSofa = YES; continue; }   // SofaScore's quick relaunch is not a close: it keeps its tile and the others stay put
        extern BOOL DMA5ReopenKeepsFrame(NSString *bundleID);
        if (DMA5ReopenKeepsFrame(b)) { heldForSofa = YES; continue; }   // (an empty window opened again in place: not a close either, DMA5WatchSceneHost)
        if (!st || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) [closed addObject:b];
    }
    if (!closed.count) return;
    for (NSString *b in closed) DMFitGroupForget(b);
    NSMutableArray<NSString *> *stay = [NSMutableArray array];
    for (NSString *b in before) if (![closed containsObject:b] && [gFitGroup containsObject:b]) [stay addObject:b];
    // (the windows on screen close the tile up, and the minimized ones keep theirs in the plan for their return, as our Stage Manager engine's close-up
    //  keeps them, DMSMFitForgetClosed -- with no window on screen among themselves (1.8.8 H2, KT's decision A, 19 Nov; before, they kept the old
    //  tiles, the closed one's empty), with two or more on screen too (the H2-H5 review, finding 2: four tiles, Clock minimized, Notes quits, and
    //  Clock's tile went). With one on screen it fills alone (O1): DMFitLeftAtCloseUp)
    NSMutableArray<NSString *> *left = DMFitLeftAtCloseUp(stay);
    if (!left.count) { gFitWatchPrevious = gFitGroup ? [gFitGroup copy] : @[]; return; }
    gFitGroup = left;
    DMAssignTilesKeepingPlaces(nil);
    DMLog([NSString stringWithFormat:@"[fit] %@ closed: %lu window(s) left, re-tiled to fill the space, each keeping its place: %@", [closed componentsJoinedByString:@", "], (unsigned long)left.count, DMTilesText(gFitGroup, gFitSlots)]);
    gMoveKeepsOrder = YES;
    DMApplyGroupSlots(nil);
    gMoveKeepsOrder = NO;
    gFitWatchPrevious = [gFitGroup copy];
}
// A window still flying in from full screen (kStageEnteringKey) when the screen turns is left to land, then placed for the new shape (layering audit
// F6: the turn's move interrupted the fly-in, which showed as a jump). Its landing frame belongs to the old shape, so it is scaled from there (or
// its Fit tile is used); the frame it remembered on landing is corrected by the move itself (DMAerialMoveStage remembers the new one).
static void DMRelayoutStageWhenLanded(UIView *stage, CGSize oldSize, CGSize newSize, int attempt) {
    if (!stage || !stage.window || !CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;   // (gone, or turned again: that turn handles it)
    if ([objc_getAssociatedObject(stage, kStageEnteringKey) boolValue] && attempt < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutStageWhenLanded(stage, oldSize, newSize, attempt + 1); });
        return;
    }
    if (stage.hidden || DMStageMinimized(stage) || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) return;
    NSString *b = DMStageBundle(stage);
    CGRect usable = DMLayoutFrame(@"fill");
    if (!b.length || CGRectIsNull(usable)) return;
    CGRect f;
    if ([gFitGroup containsObject:b]) f = DMSlotFrame(b);
    else {   // (layering audit #8: the frame it had in this orientation before, as the normal turn uses; else the landing frame scaled with ONE factor
             //  around its centre -- scaling each axis on its own stretched a landscape frame to 455 x 1093 in portrait on the M1)
        usable = DMBehindDockTurnArea(b, usable);   // (a window the user left behind the Dock: down to the screen's bottom, as the turn keeps it -- 1.8.7.5)
        NSValue *saved = [objc_getAssociatedObject(stage, kStageByOrientKey) objectForKey:DMOrientKey()];
        if (saved) f = DMFitInto(saved.CGRectValue, usable);
        else {
            CGRect from = DMA5WindowFromStage(stage.frame);   // (Aerial 5.0: the drawn window keeps its proportions, as in DMScaleFrame)
            CGFloat sx = oldSize.width > 0 ? newSize.width / oldSize.width : 1.0, sy = oldSize.height > 0 ? newSize.height / oldSize.height : 1.0, k = MIN(sx, sy);
            CGSize size = CGSizeMake(from.size.width * k, from.size.height * k);
            CGPoint centre = CGPointMake(CGRectGetMidX(from) * sx, CGRectGetMidY(from) * sy);
            f = DMFitInto(DMA5StageFromWindow(CGRectMake(centre.x - size.width / 2.0, centre.y - size.height / 2.0, size.width, size.height)), usable);
        }
    }
    if (CGRectIsNull(f)) return;
    DMLog([NSString stringWithFormat:@"[orient] %@ landed after the turn: placed for the new shape at %@", b, NSStringFromCGRect(f)]);
    gMoveKeepsOrder = YES; DMAerialMoveStage(stage, f, nil); gMoveKeepsOrder = NO;
}
static void DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) {
    if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;   // it turned again meanwhile: the next change handles it
    DMLayoutNoteHold(2.0);   // (the layouts noted are the old shape's until the windows below have landed and the Dock has settled)
    NSString *newKey = DMOrientKey();
    CGRect usable = DMLayoutFrame(@"fill");
    if (CGRectIsNull(usable)) return;
    DMLog([NSString stringWithFormat:@"[orient] screen %@ -> %@ (%@): arranging %lu windows", NSStringFromCGSize(oldSize), NSStringFromCGSize(newSize), newKey, (unsigned long)DMAerialStages().count]);
    gDMTouchWatchArm = 2; gDMTouchWatchWhy = @"a turn";   // (debug touchwatch: two corner "touches" were seen right after turns)
    NSMutableSet<NSString *> *done = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSValue *> *targets = [NSMutableDictionary dictionary];   // where each shown window was put (checked again below)
    gMoveKeepsOrder = YES;
    // Fit to Window: tiled again for the new shape. A minimized window keeps its tile (FitPlan.h MSBDFitTileStaysAtTurn, the rule of every engine:
    // minimizing is not closing) -- it is placed in it for the new shape while hidden, below, and comes back there. Before 1.8.0 the turn took it out
    // of the tiles, the others closed up and it came back as a regular window over them; our Stage Manager engine kept its tile.
    BOOL asBuilt = DMTestFlag("/tmp/msb-turnmin-asbuilt");   // (debug: as before 1.8.0, a minimized window leaves the tiles at a turn)
    for (NSString *b in [gFitGroup copy]) {
        UIView *s = DMStageForBundle(b);
        if (asBuilt ? !DMStageTakesPartInFit(s) : !MSBDFitTileStaysAtTurn(s != nil, s && [objc_getAssociatedObject(s, kStageClosingKey) boolValue], [gFreeWindows containsObject:b], s && !s.hidden && !DMStageMinimized(s), s && DMStageMinimized(s)))
            [gFitGroup removeObject:b];
    }
    BOOL tiled = gFitGroup.count >= 2;
    if (tiled && gFitSlots.count != gFitGroup.count) {
        // A window left the group (minimized or closed) since the last tiling: the others are tiled again, each keeping its place (left stays left,
        // top stays top: FitPlan.h, the rule of every engine's close-up). Before, the default "newest first" order was used, which swapped Notes and
        // Settings after Clock was minimized and the iPad turned (iPad 2, raw captures); then their order on the screen, with the default tiles only.
        DMAssignTilesKeepingPlaces(nil);
        DMLog([NSString stringWithFormat:@"[orient] Fit to Window: %lu windows tiled again, each keeping its place: %@", (unsigned long)gFitGroup.count, DMTilesText(gFitGroup, gFitSlots)]);
    }
    if (tiled) for (NSUInteger i = 0; i < gFitGroup.count; i++) {
        UIView *s = DMStageForBundle(gFitGroup[i]);
        if (!s) continue;
        [done addObject:gFitGroup[i]];
        if ([objc_getAssociatedObject(s, kStageEnteringKey) boolValue]) { DMRelayoutStageWhenLanded(s, oldSize, newSize, 0); continue; }   // (flying in: placed once landed)
        CGRect f = DMSlotFrame(gFitGroup[i]);
        if (CGRectIsNull(f)) continue;
        if (s.hidden || DMStageMinimized(s)) { gStageFrameBypass = YES; s.frame = f; gStageFrameBypass = NO; DMSetStageIntent(s, f); }
        else { DMAerialMoveStage(s, f, nil); targets[gFitGroup[i]] = [NSValue valueWithCGRect:f]; }
    }
    // The Dock is still settling into the new shape while this runs, so the tiles' bottom edge (measured from the Dock's top) can be off by a few
    // points (iPad 2, Zetsu: 903.9 instead of 898.9 tall after turning back to portrait). Once it has settled the tiles are checked again.
    if (tiled) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;
        gMoveKeepsOrder = YES;
        for (NSString *b in [gFitGroup copy]) {
            UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b), cur = st.frame;
            if (!st || CGRectIsNull(f) || st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageGestureKey) boolValue]) continue;
            if (fabs(f.origin.x - cur.origin.x) <= 1.0 && fabs(f.origin.y - cur.origin.y) <= 1.0 && fabs(f.size.width - cur.size.width) <= 1.0 && fabs(f.size.height - cur.size.height) <= 1.0) continue;
            DMLog([NSString stringWithFormat:@"[orient] %@: its tile after the Dock settled is %@ (was %@): moved", b, NSStringFromCGRect(f), NSStringFromCGRect(cur)]);
            DMAerialMoveStage(st, f, nil);
        }
        gMoveKeepsOrder = NO;
    });
    // every other window
    NSMutableArray<NSString *> *laidOut = [NSMutableArray array], *behind = [NSMutableArray array];
    for (UIView *s in DMAerialStages()) {
        NSString *b = DMStageBundle(s);
        if (!b.length || [done containsObject:b]) continue;
        if ([objc_getAssociatedObject(s, kStageClosingKey) boolValue]) continue;   // (going full screen or closing: it is leaving, a move now only jumps it)
        if ([objc_getAssociatedObject(s, kStageEnteringKey) boolValue]) { DMRelayoutStageWhenLanded(s, oldSize, newSize, 0); continue; }   // (flying in: placed once landed)
        NSValue *saved = [objc_getAssociatedObject(s, kStageByOrientKey) objectForKey:newKey];
        NSValue *was = objc_getAssociatedObject(s, kStageIntentKey);
        CGRect from = was ? was.CGRectValue : s.frame;
        NSValue *fromSize = objc_getAssociatedObject(s, kStageIntentSizeKey);
        CGSize fromScreen = fromSize ? fromSize.CGSizeValue : oldSize;
        // (1.7.4 item 5, TurnPlace.h: its layout of the new shape first -- Fill, a half, a quarter, as noted before the turn --, then where it was in
        //  this shape, then in proportion; a layout's frame is the desktop's already, the others are fitted into it)
        NSString *lay = objc_getAssociatedObject(s, kStageLayoutNameKey);
        int why = MSBDTurnNone;
        CGRect f = MSBDTurnPlaceFor(lay.length ? DMLayoutFrame(lay) : CGRectNull, saved ? saved.CGRectValue : CGRectNull, DMScaleFrame(from, fromScreen, newSize), &why);
        // (a window the user left behind the Dock -- gBehindDock, recorded at the drag's end -- is kept inside the screen down to its bottom edge, any other
        //  above the Dock, as Stage Manager's turn keeps them: kept above it, a window put back where it was in this shape came back lifted out from under
        //  the Dock, 1.8.7.5 engine parity. Put back into a layout, it is no longer behind the Dock: a layout is above it)
        if (why != MSBDTurnLayout) { BOOL marked = DMBehindDockHas(b); f = DMFitInto(f, DMBehindDockTurnArea(b, usable)); if (marked) [behind addObject:[NSString stringWithFormat:@"%@ %@", b, NSStringFromCGRect(f)]]; }
        else { [laidOut addObject:[NSString stringWithFormat:@"%@ %@", b, lay]]; DM_FEATURE_MARK("turn-layout-again"); DMBehindDockSet(b, NO, @"a turn put it back into its layout"); }
        if (s.hidden || DMStageMinimized(s)) { gStageFrameBypass = YES; s.frame = f; gStageFrameBypass = NO; DMSetStageIntent(s, f); }
        else { DMAerialMoveStage(s, f, nil); targets[b] = [NSValue valueWithCGRect:f]; }
        objc_setAssociatedObject(s, &kStageTurnPlacedKey, why == MSBDTurnRemembered ? [NSValue valueWithCGRect:f] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (1.7.5 item 14)
    }
    gMoveKeepsOrder = NO;
    if (laidOut.count) DMLog([NSString stringWithFormat:@"[orient] back in their layouts for the new shape: %@", [laidOut componentsJoinedByString:@", "]]);
    if (behind.count) { DM_FEATURE_MARK("turn-behind-dock-kept"); DMLog([NSString stringWithFormat:@"[orient] behind the Dock as the user left them (down to the screen's bottom): %@", [behind componentsJoinedByString:@", "]]); }
    // Aerial 3.0 (M1, iOS 15, full-screen app in front) keeps a frame per orientation of its own: right after our arrangement its layout pass put every
    // window back to that remembered frame -- once squeezed (its _adjustStageToFitScreenIfNeeded shrinks a portrait-tall window to fit a landscape
    // screen, keeping the shape: 293 x 794, centred, all windows on top of each other), squeezed again in that orientation until it learns our frame
    // (it does after one correction). Checked 0.2 s and 0.7 s later: a window that is not where we put it is put there again (no back-and-forth).
    if (targets.count && DMActiveEngine() == DMEngineAerial) for (NSNumber *delay in @[@0.2, @0.7]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CGSizeEqualToSize([UIScreen mainScreen].bounds.size, newSize)) return;
        for (NSString *b in targets) {
            UIView *s = DMStageForBundle(b);
            CGRect want = targets[b].CGRectValue, now = s.frame;
            if (!s || s.hidden || DMStageMinimized(s)) continue;
            if (fabs(now.origin.x - want.origin.x) < 4 && fabs(now.origin.y - want.origin.y) < 4 && fabs(now.size.width - want.size.width) < 4 && fabs(now.size.height - want.size.height) < 4) continue;
            DMLog([NSString stringWithFormat:@"[orient] %@ was moved to %@ after our arrangement (Aerial's remembered frame for this orientation): put back to %@", b, NSStringFromCGRect(now), NSStringFromCGRect(want)]);
            gMoveKeepsOrder = YES; DMAerialMoveStage(s, want, nil); gMoveKeepsOrder = NO;
        }
    });
    for (NSString *b in [gLastWindowFrames allKeys]) {   // the places remembered for the green button (one left behind the Dock: down to the screen's bottom, 1.8.7.5)
        CGRect f = gLastWindowFrames[b].CGRectValue;
        gLastWindowFrames[b] = [NSValue valueWithCGRect:DMFitInto(DMScaleFrame(f, oldSize, newSize), DMBehindDockTurnArea(b, usable))];
    }
    // the saved window state follows the turn (it kept the old shape's frames: after a respring in the other shape the tiles came back scaled)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSaveWindowState(); });
}
// Is a hardware keyboard (Magic Keyboard, Smart Keyboard, Bluetooth or wired) attached right now? This is the same flag UIKit itself uses to decide
// between the on-screen keyboard and the shortcut bar / pill. Without one, nothing in this tweak may touch the keyboard or its pill.
static BOOL gPretendNoHardwareKeyboard = NO;   // debug (trigger hwkb_0 / hwkb_1): SpringBoard behaves as if the hardware keyboard were gone
static BOOL DMHardwareKeyboardAttached(void) {
    if (gPretendNoHardwareKeyboard) return NO;
    static BOOL (*attached)(void) = NULL; static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *gs = dlopen("/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices", RTLD_LAZY);
        if (gs) attached = (BOOL (*)(void))dlsym(gs, "GSEventIsHardwareKeyboardAttached");
    });
    return attached ? attached() : YES;   // if the flag cannot be read, behave as before
}
// ---- the keyboard / microphone pill ----
// With a hardware keyboard attached, iPadOS shows a small pill (keyboard + microphone) in the bottom right corner while you type; it sat on
// top of the Dock's last icon. It is drawn in SpringBoard's hosted-keyboard window (SBMedusaHostedKeyboardWindow, a portrait-sized window
// whatever the orientation), so its own buttons cannot be replaced, but the whole window can be scaled and moved. While the pill is alone
// (no on-screen keyboard up) that window is scaled down to about status bar height and moved just left of the Control Center icons; it
// only shows while it is active anyway. The mapping between the window's own (portrait) space and the screen depends on the orientation.
static CGPoint DMScreenToNative(CGPoint s, long orientation, CGSize native) {
    switch (orientation) {
        case 3:  return CGPointMake(native.width - s.y, s.x);                       // landscape, home button right
        case 4:  return CGPointMake(s.y, native.height - s.x);                      // landscape, home button left
        case 2:  return CGPointMake(native.width - s.x, native.height - s.y);       // upside down
        default: return s;                                                          // portrait
    }
}
// The pill's picture is run through a colour filter so it looks like the other status bar items: the dark capsule becomes transparent and
// the glyphs are drawn in the status bar's text colour.
typedef struct { float m11, m12, m13, m14, m15, m21, m22, m23, m24, m25, m31, m32, m33, m34, m35, m41, m42, m43, m44, m45; } DMColorMatrix;
static id DMPillFilter(UIColor *color) {
    Class filterClass = objc_getClass("CAFilter");
    if (!filterClass) return nil;
    CGFloat r = 1, g = 1, b = 1, a = 1;
    [color getRed:&r green:&g blue:&b alpha:&a];
    const float w = 14.0f, thr = 0.37f;   // alpha follows the brightness: glyphs (grey) opaque, the dark capsule gone
    DMColorMatrix m = { 0,0,0,0,(float)r,  0,0,0,0,(float)g,  0,0,0,0,(float)b,  w/3.0f,w/3.0f,w/3.0f,0,-w*thr };
    id f = ((id (*)(id, SEL, id))objc_msgSend)((id)filterClass, NSSelectorFromString(@"filterWithType:"), @"colorMatrix");
    [f setValue:[NSValue valueWithBytes:&m objCType:"{CAColorMatrix=ffffffffffffffffffff}"] forKey:@"inputColorMatrix"];   // Core Animation wants this exact type name
    return f;
}
// The pill is drawn in one of two windows: the system's hosted-keyboard window (full-screen apps; portrait-sized in every orientation) or, while an
// app is in an Aerial window, Aerial's own keyboard window (screen-sized, its hosted keyboard scene turned inside it). Both are handled the same way;
// only where the window's own space lies differs (the Aerial one is in screen space).
static const void *kPillMovedKey = &kPillMovedKey;
static CFTimeInterval gPillMovedAt = -100.0;   // when DMPlaceKeyboardPillIn last kept a pill moved (DMPlaceKeyboardPill)
static void DMPlaceKeyboardPillIn(UIView *pillWindow, BOOL screenSpace, BOOL hardwareKeyboard, CGFloat keyboardH) {
    BOOL wasMoved = [objc_getAssociatedObject(pillWindow, kPillMovedKey) boolValue];
    if (!hardwareKeyboard && !wasMoved) return;   // no hardware keyboard: this window is not ours to touch (it can hold the on-screen keyboard itself)
    long orientation = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGSize native = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));   // the hosted scene's own space is always portrait
    CGSize space = screenSpace ? screen : native;   // the space the window itself is laid out in
    BOOL move = hardwareKeyboard && gTidyKeyboardPill && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 && keyboardH < 1.0 && gStatusIconsLeft > 100.0 && !pillWindow.hidden;   // (iPadOS 16 draws it differently: see the notes)
    CGAffineTransform want = CGAffineTransformIdentity;
    if (move) {
        // (Menu Bar Size, 1.7.3: in the middle of the bar -- 12 on the 24 pt bar at Small, as before -- and x our items' scale at Medium and Large)
        const CGFloat k = MSBDMenuBarSizeScale(gDMBarSize), scale = 0.52 * k, pillW = 125.0;
        CGPoint pill = CGPointMake(screen.width - 67.0, screen.height - 38.0);                 // the pill's centre on the screen, stock place
        CGPoint target = CGPointMake(gStatusIconsLeft + 11.0 * k - pillW * scale / 2.0 - ((gSSHActive || gMuteIconShown) ? 5.0 * k : 0.0), MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight()) / 2.0);   // just left of the status icons (the capsule around the glyphs is invisible now, so its padding is subtracted)
        CGPoint C = CGPointMake(space.width / 2.0, space.height / 2.0);
        CGPoint n0 = screenSpace ? pill : DMScreenToNative(pill, orientation, native), nt = screenSpace ? target : DMScreenToNative(target, orientation, native);
        want = CGAffineTransformMake(scale, 0, 0, scale, nt.x - C.x - scale * (n0.x - C.x), nt.y - C.y - scale * (n0.y - C.y));
    } else if (!wasMoved) return;
    if (screenSpace) {
        // (Aerial's keyboard window: UIKit puts that window back at the screen's origin whenever its position is set, so with the window itself
        //  scaled and moved the pill landed mid-screen -- only the scale stuck (M1, 15.6.1, 1.7.3 pass: at 0.52 / 0.65 of its place). The picture
        //  inside the window is moved instead: the window's layer's sublayer transform, about the same centre; the window is never moved. 1.7.4 item 9)
        if (!CGAffineTransformIsIdentity(pillWindow.transform)) pillWindow.transform = CGAffineTransformIdentity;   // (a move of the window itself, before 1.7.4)
        CATransform3D want3 = CATransform3DMakeAffineTransform(want), now3 = pillWindow.layer.sublayerTransform;
        if (!CATransform3DEqualToTransform(now3, want3)) {
            CALayer *shown = pillWindow.layer.presentationLayer ?: pillWindow.layer;
            CABasicAnimation *slide = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
            slide.fromValue = [NSValue valueWithCATransform3D:shown.sublayerTransform]; slide.toValue = [NSValue valueWithCATransform3D:want3];
            slide.duration = 0.18; slide.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            pillWindow.layer.sublayerTransform = want3;
            [pillWindow.layer addAnimation:slide forKey:@"msbd-pill-move"];
        }
    } else if (!CGAffineTransformEqualToTransform(pillWindow.transform, want))
        [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ pillWindow.transform = want; } completion:nil];
    // The picture's colour filter and glyph mask. Not only when the pill switches on: the hosted scene of the Aerial keyboard window is built later (the first
    // time an app asks for the keyboard), so whichever views are there and not styled yet (or styled and no longer wanted) are brought in line on every pass.
    NSMutableArray<UIView *> *targets = [NSMutableArray array];
    {
        NSMutableArray *stack = [NSMutableArray arrayWithObject:pillWindow];
        while (stack.count) {   // the views that hold the hosted keyboard picture
            UIView *v = stack.lastObject; [stack removeLastObject];
            NSString *cn = NSStringFromClass([v class]);
            if ([cn isEqualToString:@"_UIScenePresentationView"] || [cn isEqualToString:@"_UISceneLayerHostContainerView"]) { [targets addObject:v]; continue; }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    BOOL restyle = NO;
    for (UIView *v in targets) if (move != (v.layer.mask != nil)) restyle = YES;
    if (restyle) {
        id filter = move ? DMPillFilter(gStatusTextColor ?: [UIColor whiteColor]) : nil;
        // Only the two glyphs may show: a mask leaves small areas around the keyboard and the microphone (the picture is in the scene's own
        // portrait space, so their places are converted from the pill's stock place on the screen). The capsule, its edge and its blur never appear.
        CGPathRef maskPath = NULL;
        if (move) {
            const CGSize glyphs[2] = { {50.0, 32.0}, {32.0, 32.0} };       // the areas around the keyboard glyph and the microphone glyph
            const CGFloat centreDX[2] = { -30.0, 19.0 };                     // their centres, left / right of the pill's centre on the screen
            CGPoint pill = CGPointMake(screen.width - 67.0, screen.height - 38.0);
            CGMutablePathRef path = CGPathCreateMutable();
            for (int i = 0; i < 2; i++) {
                CGPoint c = DMScreenToNative(CGPointMake(pill.x + centreDX[i], pill.y), orientation, native);
                BOOL turned = (orientation == 3 || orientation == 4);
                CGSize sz = turned ? CGSizeMake(glyphs[i].height, glyphs[i].width) : glyphs[i];
                CGPathAddRoundedRect(path, NULL, CGRectMake(c.x - sz.width / 2.0, c.y - sz.height / 2.0, sz.width, sz.height), 8.0, 8.0);
            }
            maskPath = path;   // released below
        }
        for (UIView *v in targets) {
            v.layer.filters = filter ? @[filter] : nil;
            if (maskPath) { CAShapeLayer *mask = [CAShapeLayer layer]; mask.frame = CGRectMake(0, 0, native.width, native.height); mask.path = maskPath; v.layer.mask = mask; }
            else v.layer.mask = nil;
        }
        if (maskPath) CGPathRelease(maskPath);
        DMLog([NSString stringWithFormat:@"[pill] %@ colour filter %@ on %lu views (text colour %@)", NSStringFromClass([pillWindow class]), filter ? @"on" : @"off", (unsigned long)targets.count, gStatusTextColor]);
    }
    objc_setAssociatedObject(pillWindow, kPillMovedKey, @(move), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (move || wasMoved) gPillMovedAt = CACurrentMediaTime();
}
// Debug timeline (only while the debug flag exists): every window that holds a keyboard host view or a hosted scene, with the geometry, logged whenever
// something changes (a Bluetooth keyboard coming or going, Spotlight opening, the screen turning).
static BOOL gKbLogAgain = NO;   // debug: log the keyboard state once more even if nothing changed (trigger kbstate)
static void DMKeyboardTimeline(void) {
    if (!DMTestFlag("/tmp/msb-kbtimeline")) return;   // (its own flag: it walks every view of every window, ~each tick -- no longer on with the debug flag)
    static NSString *last = nil;
    if (gKbLogAgain) last = nil;
    NSMutableString *st = [NSMutableString string];
    for (UIWindow *w in DMAllWindows()) {
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        NSMutableString *inner = [NSMutableString string];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
            NSString *cn = NSStringFromClass([v class]);
            if ([cn isEqualToString:@"_UIKeyboardLayerHostView"] || [cn isEqualToString:@"_UIScenePresentationView"]) {
                NSString *ident = nil; long o = -1; CGRect f = CGRectZero;
                if ([cn isEqualToString:@"_UIScenePresentationView"]) {
                    id scene = nil; @try { scene = [v valueForKey:@"scene"]; } @catch (id e) {}
                    ident = [scene respondsToSelector:NSSelectorFromString(@"identifier")] ? [scene valueForKey:@"identifier"] : nil;
                    if (![ident containsString:@"keyboard"]) continue;
                    id settings = [scene valueForKey:@"settings"];
                    o = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : -1;
                    f = [settings respondsToSelector:NSSelectorFromString(@"frame")] ? ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")) : CGRectZero;
                }
                [inner appendFormat:@"\n    %@ frame %@ bounds %@ tf %@ hidden %d alpha %.2f", cn, NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), NSStringFromCGAffineTransform(v.transform), v.hidden, v.alpha];
                if (ident) [inner appendFormat:@" scene %@ orientation %ld frame %@", ident, o, NSStringFromCGRect(f)];
            }
        }
        if (inner.length) [st appendFormat:@"\n  %@ level %.1f hidden %d alpha %.2f frame %@ tf %@%@", NSStringFromClass([w class]), w.windowLevel, w.hidden, w.alpha, NSStringFromCGRect(w.frame), NSStringFromCGAffineTransform(w.transform), inner];
    }
    for (UIView *stage in DMAerialStages()) {   // the app scenes of the windows: the keyboard picture is laid out by the focused app
        NSString *b = DMStageBundle(stage); id scene = DMSceneForBundle(b); id settings = nil;
        @try { settings = [scene valueForKey:@"settings"]; } @catch (id e) {}
        long so = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : -1;
        long sm = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientationMode")] ? (long)((long long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientationMode")) : -1;
        CGRect sf = [settings respondsToSelector:NSSelectorFromString(@"frame")] ? ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame")) : CGRectZero;
        [st appendFormat:@"\n  app scene %@: orientation %ld mode %ld frame %@ foreground %d, window %@", b, so, sm, NSStringFromCGRect(sf), DMSettingsForeground(settings), NSStringFromCGRect(stage.frame)];
    }
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    NSString *state = [NSString stringWithFormat:@"orientation %ld screen %@ hardware keyboard %d%@", o, NSStringFromCGSize([UIScreen mainScreen].bounds.size), DMHardwareKeyboardAttached(), st];
    if (![state isEqualToString:last]) { last = state; DMLog([NSString stringWithFormat:@"[kbtimeline] %@", state]); }
}
// iPadOS 16 keyboard in a window, turned screen: the keyboard scene is drawn as if for a portrait screen (768 wide, its keys at the bottom of a picture
// that is 1024 tall), so in a landscape screen the keys end up below the bottom edge and only the bar above them shows. Aerial's keyboard window is not
// turned like SpringBoard's own keyboard windows are. The picture is upright in that window already, so it only has to be lifted by the difference in
// height (its bottom edge onto the screen's) and stretched sideways to the screen's width. The keyboard scene itself is NOT touched: it is one scene that
// SpringBoard's own keyboard windows (Spotlight, the pill) share, and changing its orientation or size there turned their keyboard sideways.
// Portrait is left alone, except for the bar: with a hardware keyboard the keyboard scene shows only the app's own input bar (language button,
// suggestions, dictation, the app's buttons) at the very bottom, over the Dock. It is lifted so its bottom edge sits just above the Dock.
// iPadOS 15: Aerial sets the keyboard host up (portrait canvas turned by a quarter for a landscape scene, plain for a portrait one) only when the keyboard
// scene is laid out, not when the iPad is turned, so after a rotation the host kept the geometry of the other orientation (sideways, zoomed, or nowhere). The
// host is set from the front window's scene orientation (which is kept in line with the screen, see DMPortraitWindowSettings) whenever it differs.
// The quarter turn of a keyboard host in an engine's landscape keyboard window (Aerial's and Zetsu's on iPadOS 15): the keyboard's picture is the
// remote keyboard scene's portrait canvas, drawn for its APP's orientation. The app on the screen's landscape side: -90 degrees (ad7c309). The app on
// the other landscape side -- it does not list the side the screen turned to and keeps its own (I-7) --: +90, or the keyboard was drawn upside down
// at the top (1.4.1 logic test M-2). The screen's side, not the keyboard window's: Aerial's window turns with the interface, Zetsu's stays with the app
// (measured: Zetsu's keyboard window 3 on a screen at 4), and the picture must be upright on the screen either way. Debug /tmp/msb-kbturn-same =
// before (-90 always).
static CGFloat DMKeyboardQuarterTurn(long appSide, long screenSide) {
    if ((appSide == 3 || appSide == 4) && (screenSide == 3 || screenSide == 4) && appSide != screenSide && !DMTestFlag("/tmp/msb-kbturn-same")) return M_PI_2;
    return -M_PI_2;
}
static long DMWindowSide(UIWindow *w) {   // (a window's own interface orientation, else the interface's)
    SEL s = NSSelectorFromString(@"_windowInterfaceOrientation");
    if ([w respondsToSelector:s]) return ((long (*)(id, SEL))objc_msgSend)(w, s);
    return ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
}
static long DMSceneSide(id scene) {   // (a scene's interface orientation, -1 when unknown)
    id settings = nil; @try { settings = [scene valueForKey:@"settings"]; } @catch (id e) {}
    SEL s = NSSelectorFromString(@"interfaceOrientation");
    return [settings respondsToSelector:s] ? ((long (*)(id, SEL))objc_msgSend)(settings, s) : -1;
}
static id DMKeyboardHostOwningScene(UIView *host);
// The keyboard host in Aerial's keyboard window, wherever it is in the window's views: Aerial 5.0 had it right in the window, 5.1 puts it inside its
// view controller's view (window > UIView > _UIKeyboardLayerHostView). Looked for only right in the window, 5.1's keyboard was never lifted or
// stretched: in landscape only its top strip (the shortcut bar) showed at the bottom of the screen, the keys below the screen (iPad 2, 16.7.7,
// Aerial 5.1, 24 Oct 2026). Any iPadOS: the window and its first levels are searched, breadth first.
static UIView *DMAerialKeyboardHostIn(UIWindow *w) {
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithArray:w.subviews];
    for (int depth = 0; depth < 3 && level.count; depth++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *v in level) { if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) return v; [next addObjectsFromArray:v.subviews]; }
        level = next;
    }
    return nil;
}
static void DMFixKeyboardHostIOS15(void) {
    UIView *top = DMTopStage(); NSString *bundle = top ? DMStageBundle(top) : nil; id scene = bundle.length ? DMSceneForBundle(bundle) : nil; id settings = nil;
    @try { settings = [scene valueForKey:@"settings"]; } @catch (id e) {}
    if (![settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")]) return;
    long so = ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation"));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL landscapeScreen = screen.width > screen.height;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
        UIView *host = DMAerialKeyboardHostIn(w);
        if (!host) continue;
        CGPoint centre = CGPointMake(w.bounds.size.width / 2.0, w.bounds.size.height / 2.0);
        CGSize bounds; CGAffineTransform t;
        // (the same quarter turn for both landscape sides: Aerial's keyboard window turns with the interface, and the keyboard's picture is drawn for
        //  the app's orientation, so a half turn turns both and they cancel out. A quarter turn the other way for side 4 drew the keyboard upside down
        //  at the top of the screen after a half turn, and the hardware keyboard's bar at the top left (M1, 9 Oct; the 1.4 integration's O5))
        // (and the turn by the keyboard's own app's side against the window's: DMKeyboardQuarterTurn, M-2)
        long appSide = DMSceneSide(DMKeyboardHostOwningScene(host)); if (appSide != 3 && appSide != 4) appSide = so;
        long screenSide = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
        if (landscapeScreen && (so == 3 || so == 4)) { bounds = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height)); t = CGAffineTransformMakeRotation(so == 4 && DMTestFlag("/tmp/msb-kbfix-old") ? M_PI_2 : DMKeyboardQuarterTurn(appSide, screenSide)); }
        else if (!landscapeScreen && so == 1) { bounds = w.bounds.size; t = CGAffineTransformIdentity; }
        else continue;   // scene and screen do not agree yet (a moment after a turn): nothing to set
        if (CGSizeEqualToSize(host.bounds.size, bounds) && CGAffineTransformEqualToTransform(host.transform, t) && fabs(host.center.x - centre.x) < 0.5 && fabs(host.center.y - centre.y) < 0.5) continue;
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (1.7.4 item 3d: what differed, each time it is set again)
            static int nWhy = 0; CGAffineTransform h = host.transform;
            if (nWhy++ < 40) DMLog([NSString stringWithFormat:@"[kbfix] differs: bounds %@ (want %@), transform [%.17g %.17g %.17g %.17g %g %g] (want [%.17g %.17g %.17g %.17g]), centre %@ (want %@), in %@ %@ (window %@)",
                NSStringFromCGSize(host.bounds.size), NSStringFromCGSize(bounds), h.a, h.b, h.c, h.d, h.tx, h.ty, t.a, t.b, t.c, t.d, NSStringFromCGPoint(host.center), NSStringFromCGPoint(centre),
                NSStringFromClass([host.superview class]), NSStringFromCGRect(host.superview.bounds), NSStringFromCGRect(w.bounds)]);
        }
#endif
        host.transform = CGAffineTransformIdentity;
        host.bounds = CGRectMake(0, 0, bounds.width, bounds.height);
        host.center = centre;
        host.transform = t;
        DMLog([NSString stringWithFormat:@"[kbfix] iPadOS 15: keyboard host set for scene orientation %ld on a %@ screen (bounds %@; the keyboard's app at %ld, the screen at %ld, its window at %ld)", so, landscapeScreen ? @"landscape" : @"portrait", NSStringFromCGSize(bounds), appSide, screenSide, DMWindowSide(w)]);
    }
}
// Aerial 5.x: the keyboard of an app in an Aerial window is drawn by a keyboard layer host that the system puts INSIDE that app's stage in
// AerialWindow, and Aerial only sometimes moves it into its own AerialKeyboardWindow (full screen, level 1052): always so on iPadOS 17, and on 16
// with Aerial 5.1 after a turn or when the keyboard came back after being put away (iPad 2, 16.7.7: the keyboard not seen at all, its host
// "< _UITouchPassthroughView < _UISceneLayerHostContainerView < UIView < AerialStage"). Placed for the stage and not for the screen, the on-screen
// keyboard showed cut off in the upper half of the window with its left part missing (17.5.1, Aerial 5.1, 24 Oct: host at {-517, -682} in a window
// at x 517). It is moved into AerialKeyboardWindow at that window's full size,
// as Zetsu's is moved into Zetsu's keyboard window (DMZetsuKeyboardOut): the keyboard spans the screen's bottom edge over the windows, as on 16,
// and DMFixKeyboardOrientation looks after it there (turns, the hardware keyboard's bar). Only the newest host of each app is kept. Nothing of
// Aerial's is called or hooked; only the system's view is moved. Kill switch /tmp/msb-akb17-off.
static void DMAerialKeyboardOut(NSString *why) {
    if (DMActiveEngine() != DMEngineAerial || gAerialFlavor != 5 || DMTestFlag("/tmp/msb-akb17-off")) return;
    UIWindow *target = nil, *aerial = nil;
    for (UIWindow *w in DMAllWindows()) {
        NSString *c = NSStringFromClass([w class]);
        if ([c isEqualToString:@"AerialKeyboardWindow"]) target = w; else if ([c isEqualToString:@"AerialWindow"]) aerial = w;
    }
    if (!target || target.hidden || !aerial) return;
    NSMutableArray<UIView *> *hosts = [NSMutableArray array];
    NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:aerial];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) { [hosts addObject:v]; continue; }
        [stack addObjectsFromArray:v.subviews];
    }
    for (UIView *h in hosts) {   // (a borrowed system view: if UIKit refuses the move, it goes back where it was)
        UIView *oldSuper = h.superview; NSUInteger oldIndex = oldSuper ? [oldSuper.subviews indexOfObject:h] : 0;
        CGRect oldFrame = h.frame; UIViewAutoresizing oldMask = h.autoresizingMask;
        @try {
            [target addSubview:h];
            h.transform = CGAffineTransformIdentity;
            h.frame = target.bounds;
            h.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            static int told = 0;
            if (![why isEqualToString:@"at once"] || told++ < 20) DMLog([NSString stringWithFormat:@"[aerial] keyboard host moved out of the window into Aerial's keyboard window (%@; it was at %@)", why, NSStringFromCGRect(oldFrame)]);
            DM_FEATURE_MARK("aerial-keyboard-out-17");
        } @catch (NSException *e) {
            DMLog([NSString stringWithFormat:@"[aerial] UIKit refused to move the keyboard host (%@: %@): put back", e.name, e.reason]);
            @try {
                if (oldSuper && h.superview != oldSuper) { if (oldIndex < oldSuper.subviews.count) [oldSuper insertSubview:h atIndex:oldIndex]; else [oldSuper addSubview:h]; }
                h.frame = oldFrame; h.autoresizingMask = oldMask;
            } @catch (NSException *e2) { DMLog(@"[aerial] could not put the keyboard host back either"); }
        }
    }
    // (only the newest host of each app: the older ones are no longer used)
    NSMutableDictionary<NSString *, UIView *> *newest = [NSMutableDictionary dictionary];
    NSMutableArray<UIView *> *stale = [NSMutableArray array];
    for (UIView *h in target.subviews) {
        if (![NSStringFromClass([h class]) isEqualToString:@"_UIKeyboardLayerHostView"]) continue;
        id owner = DMKeyboardHostOwningScene(h);
        NSString *key = owner ? [NSString stringWithFormat:@"%p", owner] : @"?";
        if (newest[key]) [stale addObject:newest[key]];
        newest[key] = h;
    }
    for (UIView *h in stale) { @try { [h removeFromSuperview]; } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[aerial] an old keyboard host could not be taken away (%@)", e.reason]); } }
    if (stale.count) { static int nStale = 0; if (nStale++ < 20) DMLog([NSString stringWithFormat:@"[aerial] %lu old keyboard host(s) of the same app taken away (%@)", (unsigned long)stale.count, why]); }
    // (the system places the host at minus its app scene's origin -- right inside the app's stage, wrong in this full-screen window: the keyboard
    //  stood 517 pt to the left of the screen, its left part cut off. Kept at the window's full size and middle, as Zetsu's in its keyboard window.
    //  iPadOS 15: only in the middle -- its size and quarter turn are DMFixKeyboardHostIOS15's, a portrait canvas turned for a landscape scene: set
    //  here to the window's size as well, the two undid each other on every 0.2 s tick while a keyboard was up, each time logged as set again
    //  (M1, 15.6.1, Aerial 5.1: 1.7.1 leftover, 1.7.4 item 3d))
    static long osMajor = -1; if (osMajor < 0) osMajor = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    BOOL sizeIsOurs15 = osMajor < 16;
    CGRect b = target.bounds; CGPoint mid = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    for (UIView *h in newest.allValues) {
        if ((sizeIsOurs15 || CGRectEqualToRect(h.bounds, b)) && fabs(h.center.x - mid.x) < 0.5 && fabs(h.center.y - mid.y) < 0.5) continue;
        static int nPlaced = 0;
        if (nPlaced++ < 20) DMLog([NSString stringWithFormat:@"[aerial] keyboard host put back on the screen (%@; the system had it at %@)", why, NSStringFromCGRect(h.frame)]);
        if (!sizeIsOurs15) h.bounds = CGRectMake(0, 0, b.size.width, b.size.height);
        h.center = mid;
    }
}
static void DMFixKeyboardOrientation(BOOL barOnly) {
    DMKeyboardTimeline();
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) { DMFixKeyboardHostIOS15(); return; }
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    // SpringBoard's own idea of the interface orientation follows whichever app is in front and can say "portrait" on a landscape screen (a window whose app
    // scene is portrait), so the screen's shape decides, and the device's orientation says which way it is turned.
    if (screen.width > screen.height && o != 3 && o != 4) {
        long l = DMLandscapeSide();   // (see DMLandscapeSide: the old device mapping here was the wrong way round)
        o = l ? l : gLastConfidentLandscapeOrientation;
    }
    BOOL landscape = (o == 3 || o == 4) && screen.width > screen.height;
    CGSize portrait = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));
    CGFloat stretch = screen.width / portrait.width;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) continue;
        UIView *host = DMAerialKeyboardHostIn(w);
        if (!host) continue;
        // Aerial 5.0 puts its keyboard host back to an identity transform (and its own frame) right after any change (read back 2 s later on iPad 2):
        // our transform on the host was undone every time, the two fought every 0.2 s and no keyboard showed at all in a window. The view inside it
        // (_UIScenePresentationView, the keyboard picture itself) is not touched by Aerial, so on 5.0 the same lift / stretch goes there (verified with
        // a raw capture: full-width upright keyboard at the bottom). Its own centre is the pivot instead of the window's.
        if (gAerialFlavor == 5) {
            UIView *picture = nil;
            for (UIView *c in host.subviews) if ([NSStringFromClass([c class]) isEqualToString:@"_UIScenePresentationView"]) picture = c;
            // (never the host itself on 5.x: Aerial lays it out, and with no picture in it yet -- the keyboard's scene comes a moment later -- the host
            //  got the lift and then the picture got it too, so the keyboard was lifted twice: in the middle of the screen, cut off at the right, iPad 2
            //  with Aerial 5.1. 5.0 put its host back at once, which hid this.)
            if (!picture) continue;
            host = picture;
        }
        CGPoint pivot = CGPointMake(host.bounds.size.width / 2.0, host.bounds.size.height / 2.0);   // a view's transform turns about its own centre
        CGFloat aboveDock = 0.0;   // how far the bar has to go up to clear the Dock
        if (barOnly && DMDockOnScreen()) {   // (Keyboard Phase: only while the Dock is really on the screen -- behind a full-screen app it waits below the
            // screen, and the bar then floated ~90 pt up over the windows with nothing under it; now it sits at the bottom edge like the stock bar)
            CGRect usable = DMUsableArea();
            if (!CGRectIsEmpty(usable)) aboveDock = MAX(0.0, screen.height - (CGRectGetMaxY(usable) + 2.0) + 4.0);
        }
        CGAffineTransform want = CGAffineTransformMake(1, 0, 0, 1, 0, -aboveDock);
        if (landscape && barOnly) {
            // the bar as a small pill: scaled down (like the pill of iPadOS 15), in the middle of the Dock and its bottom edge just above the Dock.
            // Where the bar's middle and bottom edge are in the picture (768 x 1024) was measured (middle 314, bottom 1019).
            const CGFloat scale = 0.62, barMiddle = 314.25, barBottom = 1019.0;
            CGPoint centre = gAerialFlavor == 5 ? pivot : CGPointMake(w.bounds.size.width / 2.0, w.bounds.size.height / 2.0);
            want = CGAffineTransformMake(scale, 0, 0, scale, DMDockCenterX() - centre.x - scale * (barMiddle - centre.x), screen.height - MAX(aboveDock, 6.0) - centre.y - scale * (barBottom - centre.y));   // (6 pt off the bottom edge when there is no Dock under it)
        } else if (landscape) want = CGAffineTransformMake(stretch, 0, 0, 1, (gAerialFlavor == 5 ? pivot.x : w.bounds.size.width / 2.0) * (stretch - 1.0), -(portrait.height - screen.height) - aboveDock);   // stretched from the left edge, lifted
        if (DMTestFlag("/tmp/msb-kbfix-off")) want = CGAffineTransformIdentity;   // debug: see Aerial's own keyboard placement
        if (!CGAffineTransformEqualToTransform(host.transform, want)) {
            static BOOL wasBar = NO;
            if (barOnly != wasBar) [UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ host.transform = want; } completion:nil];   // the bar comes and goes smoothly
            else host.transform = want;
            wasBar = barOnly;
            DMLog([NSString stringWithFormat:@"[kbfix] keyboard host %@ (orientation %ld, bar only %d, above the Dock by %.0f, host bounds %@)", landscape ? @"lifted and stretched" : @"back to normal", o, barOnly, aboveDock, NSStringFromCGSize(host.bounds.size)]);
        }
    }
}
// Idle trim (2026-09-25): the keyboard walk below (every view of the keyboard windows, 5x a second) is only needed by the Keyboard Button (the
// pill in the status bar) and by keyboards of apps in windows (gSoftKeyboardH / gKbBarOnly, the window keyboard's lift and turn, Aerial's keyboard
// window). With the Keyboard Button off and no window (DMWindowWorkNeeded: none for 3 s), nothing reads its results, so it rests; the next watcher
// pass after a window appears (or the button is switched on) runs it again before anything else asks. It also runs for 5 s after the pill was last
// moved, so switching the button off still puts the pill back. /tmp/msb-kbcheck-always: the old behaviour (A/B).
// MilkyWay4 (iPadOS 15): its keyboard window is turned -90 degrees in both landscape sides, and the keyboard's picture is drawn for the APP's
// orientation, so an app on the other landscape side -- it does not list the side the screen turned to and keeps its own (I-7) -- had its keyboard
// upside down at the top (M1, 9 Oct). The picture gets the half turn then -- the picture, not the host: the Keyboard Button's pill moves the host --
// as DMKeyboardQuarterTurn turns Aerial's and Zetsu's (1.4.1 logic test M-2). Debug /tmp/msb-kbturn-same = before.
static void DMMilkyWayKeyboardTurn(UIView *host) {
    UIView *picture = nil;
    for (UIView *c in host.subviews) if ([NSStringFromClass([c class]) isEqualToString:@"_UIScenePresentationView"]) picture = c;
    if (!picture) return;
    long app = DMSceneSide(DMKeyboardHostOwningScene(host)), ui = DMRealInterfaceOrientation();
    BOOL flip = (app == 3 || app == 4) && (ui == 3 || ui == 4) && app != ui && !DMTestFlag("/tmp/msb-kbturn-same");
    CGAffineTransform want = flip ? CGAffineTransformMakeRotation(M_PI) : CGAffineTransformIdentity;
    if (CGAffineTransformEqualToTransform(picture.transform, want)) return;
    picture.transform = want;
    DMLog([NSString stringWithFormat:@"[kbfix] MilkyWay4: keyboard picture %@ (its app at %ld, the interface at %ld)", flip ? @"turned half way" : @"upright as drawn", app, ui]);
}
// A keyboard host view (UIInputSetHostView) as big as the whole screen, in either orientation -- its own size, no conversion (a window kept portrait
// turns the rect). iPadOS 18 keeps such hosts in the keyboard windows next to the keyboard's own: no keyboard covers the whole screen, so they are
// containers, never the keyboard (here and NativeWindow.h DMPointOnOwnKeyboard, 1.6.0).
static BOOL DMKeyboardHostIsWholeScreen(UIView *v) {
    CGSize b = v.bounds.size, s = [UIScreen mainScreen].bounds.size;
    return (fabs(b.width - s.width) <= 1.0 && fabs(b.height - s.height) <= 1.0) || (fabs(b.width - s.height) <= 1.0 && fabs(b.height - s.width) <= 1.0);
}
// A keyboard window's own container: UIInputSetContainerView, a UIInputSetHostView subclass, the root of each keyboard window, as big as its window
// or its scene -- it holds the hosts and is never the keyboard (15-18), and neither is a host as big as the screen (18, above). On 16.7.7 the text
// effects window of another of SpringBoard's scenes has one of {1024, 512} that lies over the left half of the screen once converted: a tap on an
// app window there counted as one on our keyboard, so a typing Finder or TextEdit window stayed active (iPad 2, 1.6.0 parity check). Looked into.
static BOOL DMKeyboardHostIsContainer(UIView *v) {
    static Class container; static dispatch_once_t once;
    dispatch_once(&once, ^{ container = objc_getClass("UIInputSetContainerView"); });
    return (container && [v isKindOfClass:container]) || DMKeyboardHostIsWholeScreen(v);
}
// The keyboard another process shows -- Spotlight's search field, a hosted scene's field -- is drawn in SpringBoard's hosted keyboard window
// (SBMedusaHostedKeyboardWindow, level 1058 over Spotlight's 1057), which holds no keyboard host of its size: the walk below read 0 while
// Spotlight's full keyboard was up (Show Keyboard, a hardware keyboard attached), so the Keyboard Button's pill tidy took that window for "the
// pill alone" and shrank it, the keyboard in it, into the status bar a moment after it came (M1 15.6.1, 28 Oct, 1.7.0). UIKit keeps the
// keyboard that is on the screen, whichever process shows it, in every process: _UIRemoteKeyboards' current state (the keyboard arbiter's last
// change: on screen, its frame in the screen's fixed space). Only the pill's decision reads it (KeyboardDock.h MSBDKeyboardPillMeasure). Kill
// switch /tmp/msb-kbremote-off (debug builds).
static CGFloat DMRemoteKeyboardHeight(void) {
    static Class rk; static int ok = -1;
    if (ok < 0) {
        rk = objc_getClass("_UIRemoteKeyboards"); Class ci = objc_getClass("_UIKeyboardChangedInformation");
        Method sm = rk ? class_getClassMethod(rk, NSSelectorFromString(@"sharedRemoteKeyboards")) : NULL;
        Method cs = rk ? class_getInstanceMethod(rk, NSSelectorFromString(@"currentState")) : NULL;
        Method on = ci ? class_getInstanceMethod(ci, NSSelectorFromString(@"keyboardOnScreen")) : NULL, pos = ci ? class_getInstanceMethod(ci, NSSelectorFromString(@"keyboardPosition")) : NULL;
        ok = sm && cs && on && pos && [DMSMSigOfMethod(sm) isEqualToString:DMSMExpect(@encode(id), NULL)] && [DMSMSigOfMethod(cs) isEqualToString:DMSMExpect(@encode(id), NULL)]
            && [DMSMSigOfMethod(on) isEqualToString:DMSMExpect(@encode(BOOL), NULL)] && [DMSMSigOfMethod(pos) isEqualToString:DMSMExpect(@encode(CGRect), NULL)];
        if (!ok) DMLog(@"[kbfix] UIKit's record of other processes' keyboards is not as read on 15.6.1: only SpringBoard's own keyboard hosts are measured");
    }
    if (!ok || DMTestFlag("/tmp/msb-kbremote-off")) return 0.0;
    id shared = ((id (*)(id, SEL))objc_msgSend)((id)rk, NSSelectorFromString(@"sharedRemoteKeyboards"));
    id st = shared ? ((id (*)(id, SEL))objc_msgSend)(shared, NSSelectorFromString(@"currentState")) : nil;
    if (!st || ![st isKindOfClass:objc_getClass("_UIKeyboardChangedInformation")] || !((BOOL (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"keyboardOnScreen"))) return 0.0;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"keyboardPosition"));
    UIScreen *screen = [UIScreen mainScreen];
    CGRect g = [screen.fixedCoordinateSpace convertRect:f toCoordinateSpace:screen.coordinateSpace];
    return MSBDKeyboardNoteOnScreen(f, g, screen.bounds.size).size.height;   // (KeyboardDock.h: whichever of the two lies on the screen; 0 when neither)
}
static void DMPlaceKeyboardPill(void) {
    if (!gTidyKeyboardPill && CACurrentMediaTime() - gPillMovedAt > 5.0 && !DMWindowWorkNeeded() && !DMTestFlag("/tmp/msb-kbcheck-always")) { gOwnBarUnderFloor = NO; return; }   // (no window: no floor to step aside)
    BOOL hardwareKeyboard = DMHardwareKeyboardAttached();
    CGFloat keyboardH = 0.0, barLevel = -1000.0;   // (barLevel: the highest keyboard window drawing SpringBoard's own keyboard or bar)
    NSString *hostDebug = @"-";
    UIWindow *medusa = nil, *aerialKeyboard = nil;
    UIView *milkyWayKeyboard = nil;   // MilkyWay's keyboard window is turned as a whole, so its hosted keyboard view (in the scene's own portrait space) is what moves
    for (UIWindow *w in DMAllWindows()) {
        NSString *wc = NSStringFromClass([w class]);
        if ([wc isEqualToString:@"AXPassthroughWindow"]) { for (UIView *v in w.subviews) if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) milkyWayKeyboard = v; continue; }
        if ([wc isEqualToString:@"SBMedusaHostedKeyboardWindow"]) { medusa = w; continue; }
        if ([wc isEqualToString:@"AerialKeyboardWindow"]) { aerialKeyboard = w; continue; }
        if (![wc isEqualToString:@"UITextEffectsWindow"]) continue;
        if (w.hidden) continue;   // (a hidden one always counts 0 below: its views are not walked)
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            BOOL isHost = [NSStringFromClass([v class]) isEqualToString:@"UIInputSetHostView"], wholeHost = isHost && DMKeyboardHostIsWholeScreen(v);
            if (isHost) {
                // (iPadOS 18 also keeps host views as big as the whole screen in the keyboard windows: no keyboard covers the whole screen -- such a view
                //  is a container, walked into below, never measured: it read as a 1024 pt keyboard. NativeWindow.h DMPointOnOwnKeyboard, 1.6.0. Its
                //  placeholder below still counts.)
                // How much of the screen the keyboard's host really covers: a keyboard that has been put away (a hardware keyboard came) can keep its height while
                // it sits below the screen, and that must not count as "a software keyboard is up".
                CGRect onScreen = CGRectIntersection([v.superview convertRect:v.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace], [UIScreen mainScreen].bounds);
                CGFloat shown = (wholeHost || v.hidden || v.alpha < 0.01 || w.hidden || CGRectIsNull(onScreen)) ? 0.0 : MIN(onScreen.size.height, v.frame.size.height);
                keyboardH = MAX(keyboardH, shown);
                if (shown >= 1.0) barLevel = MAX(barLevel, w.windowLevel);
                // (a hardware keyboard attached and the full keyboard brought up with its Eject key after the field showed only the input bar: SpringBoard
                //  keeps this host below the screen -- for it the keyboard is put away -- while the app's keyboard is drawn by the window engine's keyboard
                //  window. Its _UIRemoteKeyboardPlaceholderView is there exactly while the app's software keyboard is up, as tall as that keyboard; none
                //  with the input bar alone. Counted 0, the Dock stayed over the keyboard's bottom row on Zetsu and MilkyWay4 -- M1, 9 Oct, 1.4.1 logic
                //  test H-3. Debug /tmp/msb-kbph-off = before.)
                //  (also under a host as big as the screen, 18: the placeholder is as tall as the keyboard -- one as big as the screen is no keyboard either)
                if (!v.hidden && v.alpha >= 0.01 && !w.hidden && !DMTestFlag("/tmp/msb-kbph-off"))
                    for (UIView *ph in v.subviews)
                        if ([NSStringFromClass([ph class]) isEqualToString:@"_UIRemoteKeyboardPlaceholderView"] && !ph.hidden && ph.alpha >= 0.01 && ph.bounds.size.height >= 100.0 && !DMKeyboardHostIsWholeScreen(ph))
                            keyboardH = MAX(keyboardH, ph.bounds.size.height);
                if (DMTestFlag("/tmp/macstatusbar-debug") && !wholeHost) hostDebug = [NSString stringWithFormat:@"host frame %@ on screen %@ hidden %d alpha %.2f", NSStringFromCGRect(v.frame), NSStringFromCGRect(onScreen), v.hidden, v.alpha];
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    // (the pill windows can hold another process's full keyboard -- Spotlight's -- that the walk above cannot see: the pill is "alone" only when
    //  that keyboard is not on the screen either. Only the pill's decision reads it: SpringBoard's own measure, gSoftKeyboardH, is unchanged.)
    CGFloat remoteH = DMRemoteKeyboardHeight();
    CGFloat pillH = MSBDKeyboardPillMeasure(keyboardH, remoteH);   // (KeyboardDock.h: only a full keyboard of another process counts, not its bar or pill)
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static NSString *lastIn = nil;
        if (gKbLogAgain) lastIn = nil;
        NSString *in = [NSString stringWithFormat:@"[pillstate] remote %.0f hardware %d keyboardH %.0f icons start %.1f tidy %d medusa %@ (hidden %d) aerial %@ (hidden %d, tf %@, inside %@) milkyway %d, %@", remoteH, hardwareKeyboard, keyboardH, gStatusIconsLeft, gTidyKeyboardPill, medusa ? @"yes" : @"no", medusa.hidden, aerialKeyboard ? @"yes" : @"no", aerialKeyboard.hidden, aerialKeyboard ? NSStringFromCGAffineTransform(aerialKeyboard.transform) : @"-", aerialKeyboard ? NSStringFromCGAffineTransform(CATransform3DGetAffineTransform(aerialKeyboard.layer.sublayerTransform)) : @"-", milkyWayKeyboard != nil, hostDebug];
        if (![in isEqualToString:lastIn]) { lastIn = in; DMLog(in); }
    }
    // (with a hardware keyboard only the input bar, ~55 pt, counts as no on-screen keyboard: the full keyboard shown with the keyboard's Eject key
    //  is one -- it counted 0, so the Dock stayed raised over it, covering the space bar row on Zetsu and MilkyWay4, whose keyboard windows are
    //  below the Dock's 1034, M1 9 Oct; the Dock goes to its own level while one is up, as without a hardware keyboard)
    gSoftKeyboardH = (hardwareKeyboard && (keyboardH < 100.0 || DMTestFlag("/tmp/msb-kbh-old"))) ? 0.0 : keyboardH;   // (debug flag: before 1.4.1)
    gKbBarOnly = hardwareKeyboard && keyboardH < 100.0;
    {   // (the Dock's floor steps aside for our own field's input bar where SpringBoard's keyboard windows lie under it: KeyboardDock.h. Debug
        //  /tmp/msb-barfloor-old = before 1.6.0)
        BOOL under = MSBDOwnBarUnderDockFloor(hardwareKeyboard, keyboardH, barLevel, kMSBDDockFloorLevel) && !DMTestFlag("/tmp/msb-barfloor-old");
        static CFTimeInterval lastUnder = 0; CFTimeInterval tNow = CACurrentMediaTime();
        if (under) lastUnder = tNow;
        else if (gOwnBarUnderFloor && tNow - lastUnder < 0.6) under = YES;   // (held 0.6 s: Show Keyboard takes the bar away for a tick before the
                                                                              //  full keyboard comes, and the floor raised the Dock over the windows meanwhile)
        if (under != gOwnBarUnderFloor) DMLog([NSString stringWithFormat:@"[docklevel] our field's input bar %@ (%.0f pt, keyboard windows at %.0f, the Dock's floor %.0f)", under ? @"is up under the Dock's floor: the Dock keeps its own level while it is" : @"is gone or above the floor", keyboardH, barLevel, kMSBDDockFloorLevel]);
        gOwnBarUnderFloor = under;
    }
    DMAerialKeyboardOut(@"tick");   // (a host left in an Aerial window goes to Aerial's keyboard window -- the backstop of the hook)
    DMFixKeyboardOrientation(hardwareKeyboard && keyboardH < 100.0);
    gKbLogAgain = NO;   // (with a hardware keyboard the keyboard scene is only the input bar: about 55 pt tall)
    if (medusa) DMPlaceKeyboardPillIn(medusa, NO, hardwareKeyboard, pillH);
    if (aerialKeyboard) DMPlaceKeyboardPillIn(aerialKeyboard, YES, hardwareKeyboard, pillH);
    if (milkyWayKeyboard) DMPlaceKeyboardPillIn(milkyWayKeyboard, NO, hardwareKeyboard, pillH);
    if (milkyWayKeyboard && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) DMMilkyWayKeyboardTurn(milkyWayKeyboard);   // (M-2)
    // Keyboard Phase (iPad 2, iOS 16): Aerial's keyboard window (level 1052) is above the Cover Sheet (1050), so with a hardware keyboard the window
    // app's input bar (EN / dictation pill) stayed on top of Notification Center and the Lock Screen (globe+N, a pull-down, locking). While the
    // Cover Sheet is showing, that window is faded out; it comes back as soon as the Cover Sheet is gone. (Only its alpha is touched, and only by us.)
    if (aerialKeyboard) {
        static BOOL faded = NO;
        id csm = DMSBManager("SBCoverSheetPresentationManager");
        SEL vis = NSSelectorFromString(@"isVisible"), pres = NSSelectorFromString(@"isPresented");
        BOOL cover = [csm respondsToSelector:vis] ? ((BOOL (*)(id, SEL))objc_msgSend)(csm, vis) : ([csm respondsToSelector:pres] ? ((BOOL (*)(id, SEL))objc_msgSend)(csm, pres) : NO);
        if (cover && !faded) { faded = YES; aerialKeyboard.alpha = 0.0; DMLog(@"[kbfix] Cover Sheet showing: Aerial's keyboard window faded out"); }
        else if (!cover && faded) { faded = NO; aerialKeyboard.alpha = 1.0; DMLog(@"[kbfix] Cover Sheet gone: Aerial's keyboard window back"); }
    }
}
// Fit to Window switched off: the tiled windows go back to a normal size and are spread as far apart as the screen allows (along the diagonal from
// the top left to the bottom right, oldest first), so every one shows its own title bar. Windows that were never tiled are left where they are.
static void DMSpreadFitGroup(void) {
    NSArray<NSString *> *group = [gFitGroup copy];
    gFitGroup = nil; gFitSlots = nil;
    NSMutableArray<UIView *> *stages = [NSMutableArray array];
    for (NSString *b in [group reverseObjectEnumerator]) {   // the group is newest first
        UIView *s = DMStageForBundle(b);
        if (s && !s.hidden && !DMStageMinimized(s)) [stages addObject:s];
    }
    if (stages.count < 2) return;
    CGRect u = DMLayoutFrame(@"fill"), size = DMLayoutFrame(@"medium");   // (both as stage frames)
    if (CGRectIsNull(size) || CGRectIsEmpty(u)) return;
    for (NSUInteger i = 0; i < stages.count; i++) {   // (TurnPlace.h: the same spread as the Stage Manager engine's, DMSMSpreadFit)
        CGRect f = MSBDSpreadFrame((int)i, (int)stages.count, u, size.size);
        if (!CGRectIsNull(f)) { DMTitleRecordEngineTo(stages[i], f); DMAerialMoveStage(stages[i], f, nil); }   // (as Fit's other placements, P4-1)
    }
    // stacked like a Mac cascade: the oldest at the back, the newest in front, so each older window shows its own title bar above the next one
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
    for (NSUInteger i = 0; i < stages.count; i++) {
        UIView *st = stages[i];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.06 + 0.04 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if ([st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front); });
    }
    DMLog([NSString stringWithFormat:@"[aerial] Fit to Window off: %lu windows back to a normal size, spread apart", (unsigned long)stages.count]);
}
// ---- click a window to bring it to the front (like on a Mac) ----------------------------------------------------------------------------------
// Aerial only raises a window when its title bar is touched. A touch inside an app goes straight to the app (SpringBoard never sees it), so every
// window that is NOT in front gets a see-through sheet over its content (a nearly invisible colour, which is still hit by touches, like Aerial's own
// resize handles); the first touch on it raises the window, and the sheet goes away because that window is now in front. The corners and edges are
// left free for the resize handles.
// A tap outside the windows makes the windowed apps give up their typing (like clicking the desktop on a Mac takes the cursor out of a text field), with or without
// a hardware keyboard: the on-screen keyboard goes away, and with a hardware keyboard the text field stops taking the keys. The
// keyboard belongs to the app, so the app is told to give up its typing over a scene action on its window's scene.
static void DMResignWindowedKeyboards(NSString *exceptBundle) {
    for (UIView *st in DMAerialStages()) {
        NSString *b = DMStageBundle(st);
        if (!b.length || [b isEqualToString:exceptBundle]) continue;
        DMBridgeSendTo(DMSceneForBundle(b), b, MSBDABChanResign, 0, nil, nil, nil);
    }
}
@interface DMOutsideTap : NSObject <UIGestureRecognizerDelegate>
@end
#if DEBUG
#endif
void DMOutsideTouch(void) {   // a touch on the Home Screen or the Dock (outside every window); also run by the debug trigger outsidetap
    if (DMSMEngine()) { DMSMDeskOutsideTouch(); return; }   // (Stage Manager: its windows over the Home Screen, the same rule)
    // (Zetsu too: its windows kept their keyboard up after a tap on the desktop, iPadOS 17.5.1, 24 Oct -- Zetsu does not put it away itself)
    if (DMActiveEngine() != DMEngineAerial && DMActiveEngine() != DMEngineZetsu) return;
    // (also with a hardware keyboard, where no on-screen keyboard is up: the text field's cursor stops and it stops taking the keys, like a Mac, the owner, 27 Sep)
    DMLog([NSString stringWithFormat:@"[focus] a touch outside the windows: the windowed apps are told to put their keyboard away (hardware keyboard %d)", DMHardwareKeyboardAttached()]);
    DMResignWindowedKeyboards(nil);
}
// (A keyboard avoidance that moved/shrank the front window above the on-screen keyboard used to be here. The owner didn't like it and asked for the
// Aerial 3.0 behaviour: the keyboard simply covers a window when it has to. Aerial 5.0's own per-app keyboard avoidance stays neutralised too, so
// nothing moves windows for the keyboard.)
@implementation DMOutsideTap
- (void)tapped:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan && DMTestFlag("/tmp/macstatusbar-debug"))
        DMLog([NSString stringWithFormat:@"[focus] outside touch at %@ in %@ (touches %lu, screen %@)", NSStringFromCGPoint([g locationInView:g.view]), NSStringFromClass([g.view class]), (unsigned long)g.numberOfTouches, NSStringFromCGPoint([g.view convertPoint:[g locationInView:g.view] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])]);
    if (g.state != UIGestureRecognizerStateBegan) return;
    DMOutsideTouch();
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch { return YES; }
@end
static const void *kOutsideTapKey = &kOutsideTapKey;
static void DMAttachOutsideTaps(void) {   // the Home Screen and the Dock: everything that is not a window (they are all under the windows, so a touch here is outside them)
    static DMOutsideTap *handler; if (!handler) handler = [DMOutsideTap new];
    for (UIWindow *w in DMAllWindows()) {
        NSString *cn = NSStringFromClass([w class]);
        if (!([cn isEqualToString:@"SBHomeScreenWindow"] || [cn isEqualToString:@"SBFloatingDockWindow"]) || objc_getAssociatedObject(w, kOutsideTapKey)) continue;
        UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc] initWithTarget:handler action:@selector(tapped:)];
        g.minimumPressDuration = 0.0; g.allowableMovement = CGFLOAT_MAX; g.cancelsTouchesInView = NO; g.delaysTouchesBegan = NO; g.delaysTouchesEnded = NO; g.delegate = handler;
        // (ours, in the desktop's "dm." names: the desktop lets every other gesture on a press go once the press is its own -- a pointer's press
        //  on page 1 at its touch-down, 1.8.8.4 B89 -- and this one, there before it ever saw the touch, then never told the windowed apps to put
        //  their keyboard away: it takes nothing from anyone, so it keeps every touch)
        g.name = @"dm.focus.outside";
        [w addGestureRecognizer:g];
        objc_setAssociatedObject(w, kOutsideTapKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[focus] watching touches outside the windows in %@", cn]);
    }
}
static const void *kFocusCatcherKey = &kFocusCatcherKey;
@interface DMFocusCatcher : UIView
@property (nonatomic, weak) UIView *stage;
@end
@implementation DMFocusCatcher
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UIView *stage = self.stage;
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
    if (stage && [stage respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(stage, front);
    DMLog([NSString stringWithFormat:@"[focus] a touch on the window of %@ brought it to the front", stage ? DMStageBundle(stage) : @"?"]);
    if (stage) DMResignWindowedKeyboards(DMStageBundle(stage));   // the window that had the keyboard gives it up (a hardware keyboard's cursor too)
    DMKeyboardFocusBehindWindows();   // (the raised window may take the keyboard at once, the one before it no longer)
    self.hidden = YES;   // (the next pass puts the sheets on the windows that are behind now)
}
@end
// A window is raised when its app was tapped or clicked (a trackpad click, a finger tap that did not move). The app itself reports that (MacAppBridge, running in
// every app, posts "com.besiktasliseba.appbridge.touched.<hash>"), so touches, clicks and scrolling all reach the app as they are: a window in the back can be scrolled by
// trackpad or finger without being raised first, and only a click or a tap brings it forward. Scrolling never raises a window.
static void DMRaiseStageForBundle(NSString *bundle) {
    UIView *stage = DMStageForBundle(bundle);
    if (stage && !stage.hidden && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) {
        gFullScreenActivatedBundle = nil;   // a window was tapped: the status bar goes back to following windows, whatever last reclaimed it
        if (DMTopStage() == stage) { DMKeepCoveredTouched(stage); return; }   // already in front (Keep Covered Windows in Front: a kept window touched is the active one now)
        // (Zetsu itself raises a window only for a tap on its title bar: a tap inside the app left it behind and the menu bar on the window in front,
        //  iPadOS 17.5.1, 24 Oct. So it is raised here, as Aerial's are; Aerial's own raise checked -- WindowFront.h, 1.8.4.1 item 6)
        DMEngineRaise(stage, [NSString stringWithFormat:@"a tap or click in %@'s window", bundle]);
        if (DMIsZetsuWindow(stage)) DMApplyWindowLevel();
        DMLog([NSString stringWithFormat:@"[focus] a tap or click in the window of %@ brought it to the front", bundle]);
        DMResignWindowedKeyboards(bundle);   // the window that had the keyboard gives it up (with a hardware keyboard too: only the front window keeps a cursor)
        DMKeyboardFocusBehindWindows();   // (the window now in front may take the keyboard, the one before it no longer: at once, not at the next tick)
        return;
    }
    // No stage: this is the current full-screen app, tapped through the part of it that shows around the windows in front of it. It has no window to
    // raise, so nothing moves — only the status bar's name and traffic lights come back to it, the same as clicking a visible sliver of a covered
    // window on a Mac.
    if (![bundle isEqualToString:[DMFrontApp() bundleIdentifier]]) return;
    if ([gFullScreenActivatedBundle isEqualToString:bundle]) return;   // already reclaimed
    gFullScreenActivatedBundle = [bundle copy];
    DMLog([NSString stringWithFormat:@"[focus] a tap on the full-screen app %@ (showing around the windows in front of it) reclaimed the status bar", bundle]);
    for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout];
}
static void DMRegisterTouchListeners(void) {
    static NSMutableDictionary<NSString *, NSNumber *> *tokens; if (!tokens) tokens = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *wanted = [NSMutableSet set];
    for (UIView *st in DMAerialStages()) { NSString *b = DMStageBundle(st); if (b.length) [wanted addObject:b]; }
    NSString *front = [DMFrontApp() bundleIdentifier];
    if (front.length) [wanted addObject:front];   // the full-screen app too, so tapping through to it can reclaim the status bar (see DMRaiseStageForBundle)
    for (NSString *b in [tokens allKeys]) {   // (an app that is neither a window nor in front any more: its listener goes)
        if ([wanted containsObject:b]) continue;
        notify_cancel(tokens[b].intValue);
        [tokens removeObjectForKey:b];
    }
    for (NSString *b in wanted) {
        if (tokens[b]) continue;
        uint32_t hash = 2166136261u;
        for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.touched.%08x", hash);
        int token = 0; NSString *bundle = [b copy];
        notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) { DMRaiseStageForBundle(bundle); });
        tokens[b] = @(token);
    }
}

#if DEBUG
// Debug builds only: test helpers triggered from debug commands (appnote_, bridge_).
static void DMPostAppBridgeAction(NSString *bundleID, NSString *action) {
    if (!bundleID.length) return;
    uint32_t hash = 2166136261u; for (const char *c = bundleID.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.%s.%08x", action.UTF8String, hash);
    notify_post(name);
    DMLog([NSString stringWithFormat:@"[appbridge] debug %@ posted for %@", action, bundleID]);
}
#endif
static NSMutableDictionary<NSString *, NSValue *> *gPublishedWindowSizes;   // bundle -> the size last sent to it (a size of {0,0} means "full screen": not sent)
static void DMSendWindowSize(NSString *bundleID, CGSize size) {
    uint32_t hash = 2166136261u; for (const char *c = bundleID.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.wsize.%08x", hash);
    // The token is kept (one per app, never cancelled): notifyd forgets a name's state once nobody is registered for it, and MacAppBridge
    // reads this state synchronously when the app starts (SofaScore picks its phone or iPad layout from it), before it could register itself.
    static NSMutableDictionary<NSString *, NSNumber *> *tokens; if (!tokens) tokens = [NSMutableDictionary dictionary];
    int token = tokens[bundleID].intValue;
    if (!token) { notify_register_check(name, &token); if (token) tokens[bundleID] = @(token); }
    if (token) { notify_set_state(token, ((uint64_t)(uint32_t)round(size.width) << 32) | (uint32_t)round(MAX(0, size.height))); notify_post(name); }
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[wsize] %@ -> %@ (token %d)", bundleID, NSStringFromCGSize(size), token]);
}
static void DMPublishWindowSizes(void) {
    if (!gPublishedWindowSizes) gPublishedWindowSizes = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSValue *> *current = [NSMutableDictionary dictionary];
    if (DMActiveEngine() == DMEngineAerial) {
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st);
            if (!b.length || st.hidden || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
            if (DMStageStillZooming(st)) {   // (still opening: keep whatever was sent before; the settled size goes out on a later pass)
                if (gPublishedWindowSizes[b]) current[b] = gPublishedWindowSizes[b];
                continue;
            }
            CGSize content = CGSizeMake(st.bounds.size.width, MAX(0, st.bounds.size.height - kStageBarHeight));   // the app's own scene sits below the title bar
            if (gAerialFlavor == 5) {   // 5.0 keeps its own frame around the app (6 pt sides, 13 top, 20 bottom): the app's real area
                UIView *in = DMStageInnerView(st);
                content = in ? in.bounds.size : CGSizeMake(MAX(0, st.bounds.size.width - 12.0), MAX(0, st.bounds.size.height - 33.0));
            }
            current[b] = [NSValue valueWithCGSize:content];
        }
    }
    for (NSString *b in current) {
        CGSize want = current[b].CGSizeValue;
        if (CGSizeEqualToSize(want, gPublishedWindowSizes[b].CGSizeValue)) continue;
        DMSendWindowSize(b, want);
    }
    for (NSString *b in gPublishedWindowSizes.allKeys) {
        if (current[b]) continue;
        DMSendWindowSize(b, CGSizeZero);   // no longer a window: back to full screen
    }
    gPublishedWindowSizes = current;
}
// (forward declarations StatusBar.x had for the code below)
static BOOL DMHasWindowFor(NSString *bundleID);
// ---- windows survive a respring -------------------------------------------------------------------------------------------------------------
// The state of the windows (which apps, where, in which order, minimized or not, and the Fit to Window tiles) is written to a file whenever it changes.
// After a respring the apps are opened as windows again, back to front, each at the place it was at. Nothing is saved until that has finished (an
// empty screen at start would overwrite the state that is about to be restored).
static BOOL gRestoringWindows = NO, gWindowSaveOn = NO;
BOOL gRestoringWindowsFlag(void) { return gRestoringWindows; }
BOOL gWindowSaveOnFlag(void) { return gWindowSaveOn; }
static NSDictionary *gLastWindowState = nil;
static NSString *DMWindowStatePath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/com.besiktasliseba.macstatusbar.windows.plist"]; }
// (perf step 7: the file is written off the main thread, in order; each dictionary written is immutable. One writer for DMSaveWindowState and App
//  Window Sizes' forget, DMForgetSavedLastFrame, so their writes stay in order)
static dispatch_queue_t DMWindowStateWriter(void) {
    static dispatch_queue_t writer; static dispatch_once_t once;
    dispatch_once(&once, ^{ writer = dispatch_queue_create("MSBWindowStateWriter", DISPATCH_QUEUE_SERIAL); });
    return writer;
}
static void DMSaveWindowState(void) {
    if (!gWindowSaveOn || gRestoringWindows || DMActiveEngine() == DMEngineNone || !DMWindowSaveNeeded()) return;   // (every desktop's windows: DMWindowSaveNeeded)
    // Nothing is saved while the iPad is locked or its screen is off: Aerial 5.0 turns every window into its round 56 pt icon for the lock (we
    // count that as minimized), so a respring during a lock brought all windows back minimized (iPad 2 cross-test). The state from before the
    // lock stays in the file.
    if (!DMScreenOnAndUnlocked()) return;
    // (perf step 7: a cheap signature of what is saved -- stages, frames, minimized flags, the layouts noted, the Fit group and slots, the screen -- and
    // the full pass only when it changed, or at least every 2 s)
    {
        static NSUInteger lastSig = 0; static CFTimeInterval lastFull = 0;
        CFTimeInterval now = CACurrentMediaTime();
        CGSize sc = [UIScreen mainScreen].bounds.size;
        NSUInteger h = gFitGroup.count * 31 + gFitSlots.count * 7 + (NSUInteger)(sc.width * 3 + sc.height);
        for (NSString *b in gFitGroup) h = h * 131 + b.hash + [gFitSlots[b] hash];
        for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too) */ {
            CGRect f = st.frame;
            h = h * 131 + (NSUInteger)(f.origin.x * 7 + f.origin.y * 13 + f.size.width * 17 + f.size.height * 19) + (DMStageMinimized(st) ? 1 : 0) + (NSUInteger)(__bridge void *)st
                + (NSUInteger)(DMAutoHideShiftOf(st) * 5) + [objc_getAssociatedObject(st, kStageIntentKey) hash] + [objc_getAssociatedObject(st, kStageLayoutNameKey) hash];
        }
        if (h == lastSig && now - lastFull < 2.0) return;
        lastSig = h; lastFull = now;
    }
    NSMutableArray *wins = [NSMutableArray array];
    for (UIView *st in DMAerialStagesAll())   /* (windows on other desktops too) */ {   // back to front
        NSString *b = DMStageBundle(st);
        if (!b.length) continue;
        BOOL minimized = DMStageMinimized(st);
        NSValue *intent = objc_getAssociatedObject(st, kStageIntentKey);
        CGRect f = (minimized && intent) ? intent.CGRectValue : st.frame;
        if (!(minimized && intent)) f.origin.y -= DMAutoHideShiftOf(st);   // (a window the status bar has moved down for a moment is saved at its own place)
        if (intent && (f.size.width < 150.0 || f.size.height < 150.0)) f = intent.CGRectValue;   // never save a chip-sized frame (Aerial 5.0's round icon)
        if (f.size.width < 150.0 || f.size.height < 150.0) {   // still chip-sized (no remembered frame): keep the frame saved last time, if any
            CGRect old = CGRectNull;
            for (NSDictionary *w in gLastWindowState[@"windows"]) if ([w[@"bundle"] isEqual:b]) old = CGRectFromString(w[@"frame"]);
            if (CGRectIsNull(old) || old.size.width < 150.0 || old.size.height < 150.0) return;   // nothing good to save: leave the file as it is
            f = old;
        }
        NSString *lay = DMStageLayoutNote(st);   // (the layout it is in, 1.8.2.1: back with it after a respring, one on another desktop or minimized too)
        NSDictionary *one = lay ? @{@"bundle": b, @"frame": NSStringFromCGRect(f), @"minimized": @(minimized), @"layout": lay} : @{@"bundle": b, @"frame": NSStringFromCGRect(f), @"minimized": @(minimized)};
        NSDictionary *strip = minimized ? DMRStripSavedEntry(st) : nil;   // (the Recent Windows Strip's order, kept across a respring: stripAt, stripWhy)
        if (strip.count) { NSMutableDictionary *m = [one mutableCopy]; [m addEntriesFromDictionary:strip]; one = [m copy]; }
        [wins addObject:one];
    }
    NSMutableDictionary *saving = [@{@"windows": wins, @"screen": NSStringFromCGSize([UIScreen mainScreen].bounds.size),
                                     @"fitGroup": gFitGroup ? [gFitGroup copy] : @[], @"fitSlots": gFitSlots ? [gFitSlots copy] : @{}} mutableCopy];
    if (DMMenuBarKnownHeight() > 0) saving[@"bar"] = @(DMMenuBarKnownHeight());   // (the bar they were placed under: a restore under a bar of another size re-fits them, Menu Bar Size 1.7.3)
    { int room = DMDockRoomSaved(); if (room >= 0) saving[@"dockAutoHide"] = @(room); }   // (the Dock's room they are placed for: a start with another answer places them for it, F2)
    // (which kind of frame they are, 1.7.4 item 14 -- TurnPlace.h: Aerial 5.x's stages with its margins, or the windows themselves; another engine's
    //  restore turns them into its own, DMSavedFrameForThisEngine)
    if (DMA5MacGeometry()) { saving[@"frameKind"] = @"a5stage"; saving[@"a5margins"] = NSStringFromUIEdgeInsets(gA5Insets); }
    else saving[@"frameKind"] = @"window";
    {   // (1.7.4 item 11: where the window was of each app that is not in a window now -- full screen: its green brings the window back there,
        //  gLastWindowFrames -- kept across a respring with the windows, DMRestoreLastFrames; it came back in the middle after one)
        NSMutableSet<NSString *> *inWindow = [NSMutableSet set];
        for (NSDictionary *w in wins) [inWindow addObject:w[@"bundle"]];
        NSMutableDictionary *places = [NSMutableDictionary dictionary];
        for (NSString *b in gLastWindowFrames) if (![inWindow containsObject:b]) places[b] = NSStringFromCGRect(gLastWindowFrames[b].CGRectValue);
        if (places.count) saving[@"lastFrames"] = places;
    }
    NSDictionary *state = [saving copy];
    if ([state isEqualToDictionary:gLastWindowState]) return;
    gLastWindowState = state;
    NSString *path = DMWindowStatePath();
    dispatch_async(DMWindowStateWriter(), ^{ [state writeToFile:path atomically:YES]; });
}
// App Window Sizes' code that runs from DMLoadPrefs (the read and the forget on change, both engines' stores), each with a range of its own in the
// release crash map, under the piece's sym rule (noinline). Inlined into DMLoadPrefs, a crash in it was taken for the section DMLoadPrefs sits in
// (the Today View's, clockOpensToday, in this tree's release map), and the crash guard would have turned Clock Opens Today View off instead.
__attribute__((noinline)) static void DMForgetSavedLastFrame(NSString *bundle);
__attribute__((noinline)) static void DMAppSizeForgetPlace(NSString *bundle);
__attribute__((noinline)) static void DMAppSizesLoad(void);
// App Window Sizes (1.8.8, design 1.6): an app whose size was added, changed or removed loses the place its green kept in the saved state too
// (lastFrames: where the window was of an app full screen at the save), so a respring does not bring it back. DMSaveWindowState writes lastFrames
// only from gLastWindowFrames, which the change emptied for the app, but skips its pass when nothing it signs changed, with no window open, or with
// the screen off: the very case of an app full screen at the change. So the forget writes the state itself: the last one saved (gLastWindowState)
// without that app's entry, kept as the last saved state and written on DMSaveWindowState's own writer, so the writes stay in order; before the
// first save since the start, the file as DMRestoreWindows reads it, read and written on that writer. Nothing but lastFrames is touched, nothing
// written when the app has no entry there.
static NSDictionary *DMForgetSavedLastFrameIn(NSDictionary *state, NSString *bundle) {   // (the state without the app's lastFrames entry; nil: it had none)
    NSDictionary *places = [state isKindOfClass:[NSDictionary class]] && [state[@"lastFrames"] isKindOfClass:[NSDictionary class]] ? state[@"lastFrames"] : nil;
    if (!places[bundle]) return nil;
    NSMutableDictionary *left = [places mutableCopy], *out = [state mutableCopy];
    [left removeObjectForKey:bundle];
    if (left.count) out[@"lastFrames"] = [left copy]; else [out removeObjectForKey:@"lastFrames"];   // (as DMSaveWindowState writes it: no empty lastFrames)
    return [out copy];
}
static void DMForgetSavedLastFrame(NSString *bundle) {
    if (!bundle.length) return;
    NSString *path = DMWindowStatePath(), *b = [bundle copy];
    if (gLastWindowState) {
        NSDictionary *state = DMForgetSavedLastFrameIn(gLastWindowState, b);
        if (!state) return;
        gLastWindowState = state;
        dispatch_async(DMWindowStateWriter(), ^{ [state writeToFile:path atomically:YES]; });
        DMLog([NSString stringWithFormat:@"[appsize] %@: its place in the saved window state forgotten", b]);
        return;
    }
    dispatch_async(DMWindowStateWriter(), ^{
        NSDictionary *state = DMForgetSavedLastFrameIn([NSDictionary dictionaryWithContentsOfFile:path], b);
        if (!state) return;
        [state writeToFile:path atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[appsize] %@: its place in the saved window state forgotten (the file, before the first save)", b]); });
    });
}
static void DMRestoreStep(NSArray *wins, NSUInteger i, NSDictionary *state, int waited);
static NSMutableDictionary<NSString *, NSArray<NSValue *> *> *gA5ProvisionalLast;   // (1.7.5 item 11: the green's places turned into stages the same way)
static BOOL gRestoreRefitTop = NO;   // (1.7.2 item 9: this restore re-fits windows saved with the 24 pt bar's top, once -- DMRefitTopWanted)
static BOOL gRestoreRefitSize = NO;  // (Menu Bar Size, 1.7.3: this restore re-fits windows saved under a bar of another height -- the state's "bar")
static NSMutableSet<NSString *> *gRestoreHidden;   // apps whose window the restore brings back minimized: invisible from its first frame
BOOL DMRestoreWantsHidden(NSString *bundleID) { return bundleID.length && [gRestoreHidden containsObject:bundleID]; }
// Apps the user opened since SpringBoard started, before the saved windows were brought back: the restore leaves them as the user opened them
// (iPad 2, 27 Sep: Settings opened ~3 s after a respring came up, then the restore minimized it again, as it had been saved, and a second tap was needed).
static NSMutableSet<NSString *> *gOpenedBeforeRestore;
// ---- 1.8.9.8 (163): the windows come back at once, where they were -------------------------------------------------------------------------
// Measured frame by frame on 1.8.9.7 after a respring (9 Dec): the saved windows came one after another, 1.2-1.9 s apart -- each app asked for once
// the one before had its scene (DMRestoreStep's stagger, below), each placed 0.9 s after its window appeared, with the 0.36 s move: Zetsu's (iPadOS
// 18.5) first at Zetsu's own small default size in the middle, then grown to its place; MilkyWay4's (15.6.1) a small card first; Aerial 5.1's (15.6.1) at
// their places but faded in one by one, the last 2.5 s after the first. Now the place is known before the launch (gRestorePlan): the engine puts the
// new window there in the transaction that adds it (DMZetsuAdopt, the MilkyWay4 window's init and DMEnlargeNewWindow, Aerial asked at it as before
// -- DMRestorePlannedFrame), invisible (DMRestoreVeil); the next app is asked for as soon as the window is there, and when every one's app has drawn
// (DMRestoreWindowReady) they are all shown together, in their order, in one frame and with no animation (DMRestoreReveal). One whose app has not
// drawn 4 s after the last window appeared is shown on its own once it has, in place (at most 20 s: never kept black nor invisible for long, the
// 24 Oct rule). Windows the user opens meanwhile are never veiled (and one tapped while it is being brought back is shown at once); a window that
// comes back minimized stays invisible its own way, as before (gRestoreHidden). Kill switch: /tmp/msb-restore-noveil (each shown as it comes).
static NSMutableDictionary<NSString *, NSValue *> *gRestorePlan;   // (bundle -> the frame its window is brought back at, in this engine's kind)
static NSHashTable<UIView *> *gRestoreVeiled;   // (the restored windows kept invisible until the reveal)
static NSMapTable<UIView *, NSValue *> *gRestorePlaced;   // (each window brought back shown -> the drawn window it is to have, CGRectNull: its frame as placed)
static int gRestorePending = 0;   // (windows that come back minimized still being put away: the reveal waits for them)
static CFTimeInterval gRestoreAskedFirst = 0, gRestoreLastAppeared = 0;
static const void *kRestoreVeilAtKey = &kRestoreVeilAtKey;   // (when the window was veiled)
static CFRunLoopObserverRef gRestoreVeilObserver;
MSBD_INTERNAL BOOL DMRestoreWindowReady(UIView *stage);   // (MSBDLegacyEngines.x: its app has drawn, and the engine shows its picture)
static void DMRestoreVeilObserve(BOOL on);
// Before every Core Animation commit: a veiled window stays at 0 whatever set it meanwhile (an engine's own fade-in, Zetsu surfacing its window,
// Aerial 5's wait for its picture), its fades taken away -- the first frame it is drawn in is the reveal's.
static void DMRestoreVeilHold(void) {
    NSArray<UIView *> *veiled = gRestoreVeiled.allObjects;
    if (!veiled.count) { DMRestoreVeilObserve(NO); return; }
    for (UIView *v in veiled) {
        if (v.alpha != 0.0) [UIView performWithoutAnimation:^{ v.alpha = 0.0; }];
        if ([v.layer animationForKey:@"opacity"]) [v.layer removeAnimationForKey:@"opacity"];
    }
}
static void DMRestoreVeilObserve(BOOL on) {
    if (on && !gRestoreVeilObserver) {   // (after the other pre-commit passes, 1990000-1999000, right before Core Animation's commit at 2000000)
        gRestoreVeilObserver = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1999900, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { DMRestoreVeilHold(); });
        if (gRestoreVeilObserver) CFRunLoopAddObserver(CFRunLoopGetMain(), gRestoreVeilObserver, kCFRunLoopCommonModes);
    } else if (!on && gRestoreVeilObserver) {
        CFRunLoopObserverInvalidate(gRestoreVeilObserver); CFRelease(gRestoreVeilObserver); gRestoreVeilObserver = NULL;
    }
}
MSBD_INTERNAL BOOL DMRestorePlannedFrame(NSString *bundleID, CGRect *frame) {
    NSValue *v = gRestoringWindows && bundleID.length ? gRestorePlan[bundleID] : nil;
    if (!v) return NO;
    if (frame) *frame = v.CGRectValue;
    return YES;
}
MSBD_INTERNAL void DMRestoreVeil(UIView *stage, NSString *bundleID) {
    if (!stage || !gRestoringWindows || !bundleID.length || !gRestorePlan[bundleID] || DMTestFlag("/tmp/msb-restore-noveil")) return;
    if ([gOpenedBeforeRestore containsObject:bundleID] || DMRestoreWantsHidden(bundleID)) return;   // (the user's own window; a minimized one: invisible its own way)
    if (!gRestoreVeiled) gRestoreVeiled = [NSHashTable weakObjectsHashTable];
    if ([gRestoreVeiled containsObject:stage]) return;
    [gRestoreVeiled addObject:stage];
    objc_setAssociatedObject(stage, kRestoreVeilAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [UIView performWithoutAnimation:^{ stage.alpha = 0.0; }];
    [stage.layer removeAnimationForKey:@"opacity"];
    DMRestoreVeilObserve(YES);
}
// Shown, in place, at once (several together inside the caller's transaction). A minimized one is hidden as minimized: its alpha back to 1 as well,
// as the restore's minimized windows get it after 1.8 s.
static void DMRestoreUnveil(UIView *v) {
    if (!v || ![gRestoreVeiled containsObject:v]) return;
    [gRestoreVeiled removeObject:v];
    objc_setAssociatedObject(v, kRestoreVeilAtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [UIView performWithoutAnimation:^{ v.alpha = 1.0; }];
    for (NSString *k in @[@"opacity", @"transform", @"position", @"bounds"]) [v.layer removeAnimationForKey:k];   // (an engine's own entrance: at its end)
}
static void DMRestoreUnveilAll(NSString *why) {
    NSArray<UIView *> *veiled = gRestoreVeiled.allObjects;
    if (!veiled.count) return;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    for (UIView *v in veiled) DMRestoreUnveil(v);
    [CATransaction commit];
    DMLog([NSString stringWithFormat:@"[restore] %lu window(s) shown: %@", (unsigned long)veiled.count, why]);
}
void DMNoteOpenedBeforeRestore(NSString *bundleID) {
    extern BOOL gWindowSaveOnFlag(void);
    if (!bundleID.length || gWindowSaveOnFlag()) return;   // (the restore is over)
    if (!gOpenedBeforeRestore) gOpenedBeforeRestore = [NSMutableSet set];
    [gOpenedBeforeRestore addObject:bundleID];
    [gRestoreHidden removeObject:bundleID];   // (tapped while it was being brought back: its window is not kept invisible)
    for (UIView *v in gRestoreVeiled.allObjects) if ([DMStageBundle(v) isEqualToString:bundleID]) {   // (nor waits for the others)
        DMRestoreUnveil(v);
        DMLog([NSString stringWithFormat:@"[restore] %@ opened by the user while it was brought back: shown now", bundleID]);
    }
}
static void DMFinishRestore(NSDictionary *state) {
    NSMutableArray *group = [NSMutableArray array];
    for (NSString *b in state[@"fitGroup"]) if (DMStageForBundle(b)) [group addObject:b];
    if (group.count >= 2 && DMFitEnabled()) {
        gFitGroup = group;
        gFitSlots = [NSMutableDictionary dictionary];
        for (NSString *b in group) { NSString *slot = state[@"fitSlots"][b]; if (slot) gFitSlots[b] = slot; }
        if (gFitSlots.count != group.count) DMAssignTilesKeepingPlaces(nil);   // (a window with no saved tile: it takes the first, the others keep theirs)
    }
    // Repair a saved layout where windows overlap the tiles (the Aerial 3.0 report: a fifth window had taken the top-left tile, and the overlap
    // came back after every respring). A window outside the group that sits exactly in a free tile joins the group there; any other window
    // outside the group that covers a tile is moved to the standard place, a regular window over the four (what a fifth window should be).
    NSMutableArray<UIView *> *raiseAfter = [NSMutableArray array];   // (moved over the tiles: raised after the stacking order below)
    if (DMFitEnabled() && gFitGroup.count >= 2) {
        NSMutableSet *usedSlots = [NSMutableSet setWithArray:gFitSlots.allValues ?: @[]];
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st), *slot = DMSlotNameForFrame(st.frame);
            if (!b.length || [gFitGroup containsObject:b] || !DMStageTakesPartInFit(st) || gFitGroup.count >= 4) continue;
            if (slot && ![usedSlots containsObject:slot] && ([slot hasPrefix:@"top"] || [slot hasPrefix:@"bottom"]) && slot.length > 6) {   // a free quarter
                [gFitGroup addObject:b]; gFitSlots[b] = slot; [usedSlots addObject:slot];
                DMLog([NSString stringWithFormat:@"[restore] %@ sits in the free %@ tile: joins the tiles", b, slot]);
            }
        }
        for (UIView *st in DMAerialStages()) {
            NSString *b = DMStageBundle(st);
            if (!b.length || [gFitGroup containsObject:b] || !DMStageTakesPartInFit(st)) continue;
            if (!DMSlotNameForFrame(st.frame)) continue;   // (a regular window floating over the tiles is what it should be: only one that sits in a tile or half is moved)
            BOOL covers = NO;
            for (NSString *g in gFitGroup) { UIView *gs = DMStageForBundle(g); if (gs && MSBDWindowOverlap(st.frame, gs.frame) > kMSBDCascadeCovers) covers = YES; }
            if (!covers) continue;
            CGRect c = DMNewWindowFrame();   // (the standard place: where a new window opens, Window Size)
            if (CGRectIsNull(c)) continue;
            for (int k = 0; k < 8; k++) {   // (cascaded, like new windows: never exactly on top of another window already there)
                BOOL taken = NO;
                for (UIView *o in DMAerialStages()) if (o != st && DMStageTakesPartInFit(o) && fabs(o.frame.origin.x - c.origin.x) < 34.0 && fabs(o.frame.origin.y - c.origin.y) < 34.0) taken = YES;
                if (!taken) break;
                c = CGRectOffset(c, 50.0, 44.0);
            }
            DMLog([NSString stringWithFormat:@"[restore] %@ covered a tile (%@): moved to the standard place, a regular window over the tiles", b, NSStringFromCGRect(st.frame)]);
            DMAerialMoveStage(st, c, nil);
            [raiseAfter addObject:st];
        }
    }
    // stacking order: back to front, as it was (opening the apps one after the other raised each one in turn)
    SEL front = DMAerialSel(@"_bringStageToFrontIfNeeded");
    for (NSDictionary *w in state[@"windows"]) {
        UIView *st = DMStageForBundle(w[@"bundle"]);
        if (st && ![w[@"minimized"] boolValue] && DMIsZetsuWindow(st)) DMZetsuRaise((UIWindow *)st);
        else if (st && ![w[@"minimized"] boolValue] && [st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front);
    }
    for (UIView *st in raiseAfter) { if (DMIsZetsuWindow(st)) DMZetsuRaise((UIWindow *)st); else if ([st respondsToSelector:front]) ((void (*)(id, SEL))objc_msgSend)(st, front); }
    gRestoringWindows = NO; gWindowSaveOn = YES;
    gRestoreHidden = nil;   // (nothing is kept invisible after the restore)
    if (DMDockRoomChangedSinceSave()) {   // (F2: the rest follows the Dock's room as a change in Settings has it -- our own windows, the desktop's files, any window
                                         //  in no layout kept out of the Dock; the ones in a layout are in it already, DMRestoreStep)
        DM_FEATURE_MARK("dock-room-changed-at-start");
        DMDockPositionMoved(nil);
    }
    if (MSBDRoomAtStart(gDMWindowsRoomPending, DMDockRoomNow()) != MSBDRoomUnknown) gDMWindowsRoomPending = -1;   // (placed for the answer taken now: saved
                                                                                                                  //  with them from here on; not known yet: kept, M1)
    if (gRestoreRefitTop) { gRestoreRefitTop = NO; DMRefitTopDone(1); }   // (every saved window has been through the re-fit: 1.7.2 item 9, once)
    gRestoreRefitSize = NO;   // (Menu Bar Size: the windows are saved again with this bar's height from now on, the state's "bar")
    unlink("/tmp/macstatusbar-restore-guard");
    DMLog([NSString stringWithFormat:@"[restore] done: %lu windows, fit group %lu", (unsigned long)DMAerialStages().count, (unsigned long)group.count]);
    if (gFitGroup.count >= 2 && DMFitEnabled()) {   // the tiles exactly in their slots for the screen as it is now (saved frames can be from another shape)
        gMoveKeepsOrder = YES;
        for (NSString *b in [gFitGroup copy]) {
            UIView *st = DMStageForBundle(b); CGRect f = DMSlotFrame(b), cur = st.frame;
            if (!st || CGRectIsNull(f) || st.hidden || DMStageMinimized(st)) continue;
            if (fabs(f.origin.x - cur.origin.x) <= 1.0 && fabs(f.origin.y - cur.origin.y) <= 1.0 && fabs(f.size.width - cur.size.width) <= 1.0 && fabs(f.size.height - cur.size.height) <= 1.0) continue;
            DMLog([NSString stringWithFormat:@"[restore] %@ put in its tile %@ (was brought back at %@)", b, NSStringFromCGRect(f), NSStringFromCGRect(cur)]);
            DMAerialMoveStage(st, f, nil);
        }
        gMoveKeepsOrder = NO;
    }
    // Every window brought back counts as placed: an app that attaches only after the restore has finished (Aerial 3.0 on the iPad 2: Reminders,
    // 1.2 s later) used to be taken for a NEW window by DMCascadeStage's later call and was tiled into the group, re-arranging all the tiles.
    for (UIView *st in DMAerialStages()) {
        NSString *b = DMStageBundle(st);
        if (!b.length || DMStageMinimized(st)) continue;
        CGRect f = [gFitGroup containsObject:b] && DMFitEnabled() ? DMSlotFrame(b) : st.frame;
        objc_setAssociatedObject(st, kStageCascadedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!CGRectIsNull(f)) DMSetStageIntent(st, f);
    }
}
// (Before 1.8.9.8 the next app was asked for once this one's scene existed, at most 3 s: one app starting at a time. Measured on iPadOS 16 (A9X),
// 24 Oct 2026 -- the scene's delay after its window: no restore, opened by hand 1.1 s; one window 2.8 s; three 0.5, 1.0, 2.8 s; six the first four
// 0.3-3 s, the fifth and sixth 5-17 s, the CPU rather than the pace: Maps alone used 60-130 % of a core for ~35 s. As the windows are now shown
// together once all have drawn, what counts is when the last one is ready: the next app is asked for as soon as the window before is there, one
// launch at a time as before for the engines' own bookkeeping, without waiting for its scene. A scene later than Aerial waits for, ~15 s, is still
// handled by DMA5WatchSceneHost.)
// The reveal (common/RestoreReveal.h): when every window brought back is ready (its app has drawn, no minimized one still being put away) -- looked at
// every 50 ms, then 0.1 s more for the drawn picture to be in the render server's frames -- or 4 s after the last window appeared.
static void DMRestoreReveal(NSDictionary *state, BOOL waitedOut);
static void DMRestoreShowTogether(BOOL waitedOut);
static void DMRestoreRevealWhenReady(NSDictionary *state, CFTimeInterval readySince) {
    if (!gRestoringWindows) return;   // (given up meanwhile: shown by that)
    CFTimeInterval now = CACurrentMediaTime();
    BOOL ready = YES;
    for (UIView *v in gRestoreVeiled.allObjects) if (!DMRestoreWindowReady(v)) { ready = NO; break; }
    if (!ready || gRestorePending > 0) readySince = 0;
    else if (!readySince) readySince = now;
    int act = MSBDRestoreRevealNow(readySince ? now - readySince : -1.0, gRestoreLastAppeared ? now - gRestoreLastAppeared : 1e9, gRestorePending);
    if (act != MSBDRevealWait) { DMRestoreReveal(state, act == MSBDRevealReady); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreRevealWhenReady(state, readySince); });
}
// A window whose app had not drawn at the reveal: shown on its own, in place, once it has -- or after 20 s whatever it shows.
static void DMRestoreUnveilWhenDrawn(UIView *v) {
    __weak UIView *wv = v;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *s = wv;
        if (!s || ![gRestoreVeiled containsObject:s]) return;
        NSNumber *at = objc_getAssociatedObject(s, kRestoreVeilAtKey);
        BOOL ready = DMRestoreWindowReady(s), late = !ready && (!at || MSBDRestoreShowAlone(NO, CACurrentMediaTime() - at.doubleValue));
        if (!ready && !late) { DMRestoreUnveilWhenDrawn(s); return; }
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        DMRestoreUnveil(s);
        [CATransaction commit];
        DMLog([NSString stringWithFormat:@"[restore] %@: shown on its own, %@", DMStageBundle(s), late ? @"20 s without its app's picture" : @"its app has drawn now"]);
    });
}
static void DMRestoreReveal(NSDictionary *state, BOOL waitedOut) {
    // (each one once more at its place, with Aerial 5's margins known now -- learnt from these very windows since they opened, 1.7.5 item 11 -- at once:
    //  they are still invisible)
    gMoveKeepsOrder = YES; gMoveInstant = YES;
    for (UIView *st in [[gRestorePlaced keyEnumerator] allObjects]) {
        NSValue *dw = [gRestorePlaced objectForKey:st];
        if (!dw || CGRectIsNull(dw.CGRectValue) || DMStageMinimized(st) || !st.superview) continue;
        CGRect place = DMA5StageFromWindow(dw.CGRectValue);
        if (CGRectEqualToRect(CGRectIntegral(place), CGRectIntegral(st.frame))) continue;
        DMLog([NSString stringWithFormat:@"[restore] %@: Aerial's margins are known now: its stage %@ (was %@)", DMStageBundle(st), NSStringFromCGRect(place), NSStringFromCGRect(st.frame)]);
        DMAerialMoveStage(st, place, nil);
        DMA5NoteProvisionalPlace(st, place);
    }
    gMoveKeepsOrder = NO;
    DMFinishRestore(state);   // (the order, Fit to Window's tiles, every window's place kept: moved at once, still invisible)
    gMoveInstant = NO;
    gRestorePlaced = nil; [gRestorePlan removeAllObjects];
    // (shown 0.1 s later, still invisible meanwhile: the order just set reaches the screen a frame after the windows' own transaction -- Zetsu's
    //  windows are UIWindows of their own, their levels -- and the first frame shown had the windows in the order they were made, the next one
    //  in the saved order: iPadOS 18.5, 4 of 5 resprings, 9 Dec)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreShowTogether(waitedOut); });
}
static void DMRestoreShowTogether(BOOL waitedOut) {
    NSMutableArray<NSString *> *shown = [NSMutableArray array];
    NSMutableArray<UIView *> *later = [NSMutableArray array];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    for (UIView *v in gRestoreVeiled.allObjects) {
        if (DMRestoreWindowReady(v)) { DMRestoreUnveil(v); [shown addObject:DMStageBundle(v) ?: @"?"]; }
        else [later addObject:v];
    }
    [CATransaction commit];
    if (shown.count) DM_FEATURE_MARK("restore-shown-together");
    DMLog([NSString stringWithFormat:@"[restore] %lu window(s) shown together, %.1f s after the first app was asked for%@ (%@)", (unsigned long)shown.count,
           gRestoreAskedFirst ? CACurrentMediaTime() - gRestoreAskedFirst : 0.0,
           later.count ? [NSString stringWithFormat:@"; %lu wait%@ for %@ app's first picture", (unsigned long)later.count, later.count == 1 ? @"s" : @"", later.count == 1 ? @"its" : @"their"] : (waitedOut ? @" (waited out)" : @""),
           [shown componentsJoinedByString:@", "]]);
    for (UIView *v in later) DMRestoreUnveilWhenDrawn(v);
}
// A saved window's frame for the engine running now (1.7.4 item 14, TurnPlace.h): saved as Aerial 5.x's stage (frameKind "a5stage", its margins then)
// and brought back by an engine whose frame is the window itself (Zetsu, MilkyWay4, Aerial 3.0), or the other way: turned into this engine's kind.
// After Aerial -> Zetsu the Zetsu windows came back with Aerial's stage frames, 12 pt wider and 9 pt taller, overlapping by 6. The same kind, or a
// state saved before 1.7.4 (no kind): as it was saved, as before.
static CGRect DMSavedFrameForThisEngine(CGRect f, NSDictionary *state, NSString *bundle, BOOL logIt) {
    NSString *kind = [state[@"frameKind"] isKindOfClass:[NSString class]] ? state[@"frameKind"] : nil;
    if (!kind || CGRectIsNull(f)) return f;
    BOOL savedStage = [kind isEqualToString:@"a5stage"], nowStage = DMA5MacGeometry();
    UIEdgeInsets si = [state[@"a5margins"] isKindOfClass:[NSString class]] ? UIEdgeInsetsFromString(state[@"a5margins"]) : gA5Insets;
    if (savedStage && (si.left < 0 || si.right < 0 || si.top < 0 || si.bottom < 0 || si.left > 60 || si.right > 60 || si.top > 60 || si.bottom > 60)) si = gA5Insets;   // (not a margin: the standard)
    MSBDStageMargins sm = { si.top, si.left, si.bottom, si.right }, nm = { gA5Insets.top, gA5Insets.left, gA5Insets.bottom, gA5Insets.right };
    bool converted = false;
    CGRect g = MSBDSavedFrameForEngine(f, savedStage, sm, nowStage, nm, &converted);
    if (converted) {
        DM_FEATURE_MARK("restore-frame-other-engine");
        if (logIt) DMLog([NSString stringWithFormat:@"[restore] %@: saved as %@ (%@), this engine's frame is %@: %@", bundle, savedStage ? @"Aerial 5's stage" : @"the window",
                          NSStringFromCGRect(f), nowStage ? @"Aerial 5's stage" : @"the window", NSStringFromCGRect(g)]);
    }
    return g;
}
static void DMRestoreStep(NSArray *wins, NSUInteger i, NSDictionary *state, int waited) {
    if (i >= wins.count) { DMRestoreRevealWhenReady(state, 0); return; }   // (every app asked for: shown together once ready, 1.8.9.8)
    NSDictionary *w = wins[i];
    NSString *bundle = w[@"bundle"];
    if (bundle.length && [gOpenedBeforeRestore containsObject:bundle]) {   // (opened by the user meanwhile: left as it is)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: opened by the user before the restore", bundle]);
        [gRestoreHidden removeObject:bundle];   // (the user's window: never kept invisible)
        UIView *mine = DMStageForBundle(bundle);
        if (mine && mine.alpha < 0.01 && !DMStageMinimized(mine)) mine.alpha = 1.0;
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    CGSize saved = CGSizeFromString(state[@"screen"]), now = [UIScreen mainScreen].bounds.size;
    CGRect f = DMSavedFrameForThisEngine(CGRectFromString(w[@"frame"]), state, bundle, waited == 0);
    BOOL fromWindowFrame = DMA5MacGeometry() && [state[@"frameKind"] isEqual:@"window"];   // (turned into a stage with the margins known now: 1.7.5 item 11)
    CGRect usable = DMLayoutFrame(@"fill");
    if (gRestoreRefitTop) {   // (1.7.2 item 9: saved with the 24 pt bar's top -- 23 -- on this Home-button iPad: under its bar now; the bottom kept when it
                              //  reached the desktop's, in the same screen shape. 23 as such: MSBDMenuBarTopLimit is the bar's height itself since 1.7.2)
        double y = f.origin.y, h = f.size.height;
        BOOL sameShape = CGSizeEqualToSize(saved, now) || !(saved.width > 100.0);
        if (MSBDMenuBarRefitTop(&y, &h, kMSBDMenuBarDefault - 1.0, MSBDMenuBarTopLimit(DMMenuBarHeight()), sameShape && !CGRectIsNull(usable) ? CGRectGetMaxY(usable) : NAN)) {
            if (waited == 0) DMLog([NSString stringWithFormat:@"[menubar] %@: saved with the 24 pt bar's top -- brought back under the %.0f pt bar at %.1f (%.0f pt tall)", bundle, DMMenuBarHeight(), y, h]);
            f.origin.y = y; f.size.height = h;
        }
    }
    if (gRestoreRefitSize) {   // (Menu Bar Size, 1.7.3: saved under a bar of another height -- the state's "bar"; not known: saved before 1.7.3, under the
                               //  Small bar -- a window the taller bar would cover goes under it keeping its bottom, one at a shorter bar's old top goes up)
        double y = f.origin.y, h = f.size.height;
        BOOL sameShape = CGSizeEqualToSize(saved, now) || !(saved.width > 100.0);
        NSNumber *placed = [state[@"bar"] isKindOfClass:[NSNumber class]] ? state[@"bar"] : nil;
        if (MSBDMenuBarRefitSize(&y, &h, placed ? MSBDMenuBarTopLimit(placed.doubleValue) : NAN, MSBDMenuBarTopLimit(DMMenuBarHeight()),
                                 sameShape && !CGRectIsNull(usable) ? CGRectGetMaxY(usable) : NAN, DMEngineWindowMin().height)) {
            if (waited == 0) DMLog([NSString stringWithFormat:@"[barsize] %@: saved under the %@ bar at %.1f (%.0f pt tall) -- now under the %.0f pt bar at %.1f (%.0f pt tall)", bundle,
                                    placed ? [NSString stringWithFormat:@"%.0f pt", placed.doubleValue] : @"Small", f.origin.y, f.size.height, DMMenuBarHeight(), y, h]);
            f.origin.y = y; f.size.height = h;
        }
    }
    if (!CGSizeEqualToSize(saved, now) && saved.width > 100.0) f = DMScaleFrame(f, saved, now);
    BOOL wasChip = f.size.width < 150.0 || f.size.height < 150.0;   // (then its "minimized" was the lock icon too: it is not minimized again)
    if (wasChip) {   // a chip-sized frame saved by an older build (Aerial 5.0's lock icon): the standard place instead (where a new window opens)
        CGRect c = DMNewWindowFrame();
        if (!CGRectIsNull(c)) { if (waited == 0) DMLog([NSString stringWithFormat:@"[restore] %@ was saved chip-sized (%@): brought back at the standard place", bundle, NSStringFromCGRect(f)]); f = c; }
    }
    if (!CGRectIsNull(usable)) f = DMFitInto(f, usable);
    if (DMDockRoomChangedSinceSave()) {   // (placed for the other room of the Dock, F2: a window in a layout comes back in that layout of the desktop as it is)
        NSString *lay = [w[@"layout"] isKindOfClass:[NSString class]] && MSBDTurnLayoutNamed([(NSString *)w[@"layout"] UTF8String]) >= 0 ? w[@"layout"] : nil;
        CGRect lf = lay ? DMLayoutFrame(lay) : CGRectNull;
        if (!CGRectIsNull(lf)) { if (waited == 0) DMLog([NSString stringWithFormat:@"[restore] %@: its %@ for the Dock's room as it is, %@ (saved %@)", bundle, lay, NSStringFromCGRect(lf), NSStringFromCGRect(f)]); f = lf; }
    }
    if (DMAppNeedsFullScreen(bundle)) {   // (see DMAppNeedsFullScreen: never brought back as a window)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: it cannot live in a window", bundle]);
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    if (DMActiveEngine() == DMEngineZetsu && DMZetsuCannotHost(bundle)) {   // (see DMZetsuCannotHost: not brought back as a window at all)
        DMLog([NSString stringWithFormat:@"[restore] %@ skipped: Zetsu cannot host it", bundle]);
        DMRestoreStep(wins, i + 1, state, 0); return;
    }
    // (every window, also one on another Mac Switcher desktop: the Mac Switcher hides it from its first frame (DMMSWNewStage), and looked up among
    //  the current desktop's windows only it was never found -- 12 s of waiting for each, never placed, and a minimized one came back unminimized
    //  on its desktop, M1 7 Oct)
    UIView *stage = nil;
    for (UIView *s in DMAerialStagesAll()) if ([DMStageBundle(s) isEqualToString:bundle]) { stage = s; break; }
    if (!stage && waited == 0 && [w[@"minimized"] boolValue] && !wasChip) {   // (kept invisible from its very first frame: it flashed for ~0.25 s before)
        if (!gRestoreHidden) gRestoreHidden = [NSMutableSet set];
        [gRestoreHidden addObject:bundle];
    }
    if (waited == 0) {   // (its engine puts the new window here from its first frame, invisible until the reveal: DMRestorePlannedFrame, DMRestoreVeil)
        if (!gRestorePlan) gRestorePlan = [NSMutableDictionary dictionary];
        gRestorePlan[bundle] = [NSValue valueWithCGRect:f];
    }
    if (!stage && waited == 0) {
        if (!gRestoreAskedFirst) gRestoreAskedFirst = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[restore] opening %@ at %@", bundle, NSStringFromCGRect(f)]);
        if (DMActiveEngine() == DMEngineMilkyWay) DMLaunchAsWindow(bundle);
        else if (DMActiveEngine() == DMEngineZetsu) DMZetsuLaunch(bundle);
        else DMAerialTrigger(bundle, f);
    }
    if (!stage && waited < 120) {   // wait for its window to appear (up to 12 s; looked for every 0.1 s -- 0.3 s before 1.8.9.8)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreStep(wins, i, state, waited + 1); });
        return;
    }
#if DEBUG
    if (stage && waited > 0 && DMTestFlag("/tmp/msb-restorewatch")) {   // (debug: when the window's app picture is really in it -- a scene host view in the window)
        __weak UIView *ws = stage; CFTimeInterval t0 = CACurrentMediaTime(); NSString *b = [bundle copy];
        DMBlockLink *rec = [DMBlockLink new];
        rec.block = ^BOOL{
            UIView *st = ws; if (!st) return NO;
            NSMutableArray *q = [NSMutableArray arrayWithObject:st]; BOOL found = NO; int n = 0;
            while (q.count && n < 300 && !found) { UIView *v = q.firstObject; [q removeObjectAtIndex:0]; n++; if ([NSStringFromClass([v class]) containsString:@"SceneLayerHost"]) found = YES; [q addObjectsFromArray:v.subviews]; }
            CFTimeInterval dt = CACurrentMediaTime() - t0;
            if (found) { DMLog([NSString stringWithFormat:@"[restorewatch] %@: scene host in its window %.2f s after the window appeared", b, dt]); return NO; }
            if (dt > 20.0) { DMLog([NSString stringWithFormat:@"[restorewatch] %@: NO scene host in its window 20 s after it appeared", b]); return NO; }
            return YES;
        };
        [rec start];
    }
#endif
    // (1.7.5 item 11: the window to draw -- saved as a window, by Zetsu or MilkyWay4 --; its stage is worked out when it is placed, with the margins
    //  known then: the margins Aerial learns from this very window 1.2 s after it opened came between this step and the placement 0.9 s later, and
    //  the placement put back the stage made with the old ones, over the layouts' own re-placement for the new ones -- the M1's Clock 8 pt too tall)
    CGRect drawnWanted = fromWindowFrame ? DMA5WindowFromStage(f) : CGRectNull;
    if (!stage) { [gRestoreHidden removeObject:bundle]; [gRestorePlan removeObjectForKey:bundle]; DMRestoreStep(wins, i + 1, state, 0); return; }   // it never appeared: on to the next
    gRestoreLastAppeared = CACurrentMediaTime();
    if ([w[@"minimized"] boolValue] && !wasChip) {
        // A window that was minimized is kept invisible while it is brought back and minimized again (it flashed up for a second after a respring,
        // iPadOS 16, 27 Sep); it is made visible again in any case after 1.8 s -- by then it is hidden as minimized. Put away 0.9 s after it appeared, as
        // before; meanwhile the next app is asked for, and the reveal waits for it (gRestorePending).
        stage.alpha = 0.0;
        __weak UIView *weakStage = stage;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ UIView *st = weakStage; if (st && st.alpha < 0.01) st.alpha = 1.0; });
        gRestorePending++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // let it settle, then put it exactly at its place
            gRestorePending--;
            if ([gOpenedBeforeRestore containsObject:bundle]) {   // (its icon was tapped while it was being brought back: the user's window stays)
                stage.alpha = 1.0;
                DMLog([NSString stringWithFormat:@"[restore] %@ opened by the user while it was brought back: not minimized again", bundle]);
                [gRestoreHidden removeObject:bundle];
                return;
            }
            CGRect place = CGRectIsNull(drawnWanted) ? f : DMA5StageFromWindow(drawnWanted);   // (the margins known now, 1.7.5 item 11)
            gMoveKeepsOrder = YES;
            [UIView performWithoutAnimation:^{ DMSetStageFrameSafe(stage, place); [stage layoutIfNeeded]; }];
            // (a window minimized again keeps this place as where it comes back -- and Aerial's remembered frame with it --, as a shown one does from
            //  DMFinishRestore: Aerial's fit-to-screen pass had shrunk the new window, and opened later it came back at that frame, out of its layout,
            //  so the Dock's next change did not fill it -- regression 1.8.4 N1, iPad 2 Aerial 5.1. No hold: it is being minimized)
            DMKeepStagePlace(stage, place);
            gMoveKeepsOrder = NO;
            // (MilkyWay4's own minimized state is DMMinimizeWindow's: DMMinimizeStage's mark left the window hidden yet "not minimized" for
            //  DMStageMinimized, so the next save wrote it as an open window and the respring after that brought it back shown, M1 7 Oct)
            DMRStripRestoreEntry(stage, w);   // (the Recent Windows Strip: its time and why as saved, taken by the minimize below)
            { Class mwc = objc_getClass("AXWindowView"); if (mwc && [stage isKindOfClass:mwc]) DMMinimizeWindow(stage); else DMMinimizeStage(stage); }
            DMStageSetLayoutNote(stage, w[@"layout"]);   // (the layout it was in, 1.8.2.1: one away or minimized is not noted again until it is shown)
            [gRestoreHidden removeObject:bundle];
        });
        DMRestoreStep(wins, i + 1, state, 0);
        return;
    }
    // Shown: at its place now, invisible until the reveal (its engine veiled and placed it already when it made it; a window adopted another way here).
    // (1.7.5 item 11: the stage of a window saved as a window -- by Zetsu or MilkyWay4 -- is worked out again at the reveal, with the margins Aerial
    //  learns from this very window ~1.2 s after it opened: DMRestoreReveal)
    DMRestoreVeil(stage, bundle);
    CGRect place = CGRectIsNull(drawnWanted) ? f : DMA5StageFromWindow(drawnWanted);
    gMoveKeepsOrder = YES; gMoveInstant = YES;
    DMAerialMoveStage(stage, place, nil);
    gMoveInstant = NO; gMoveKeepsOrder = NO;
    if (fromWindowFrame) DMA5NoteProvisionalPlace(stage, place);
    DMStageSetLayoutNote(stage, w[@"layout"]);   // (the layout it was in, 1.8.2.1)
    [gRestoreHidden removeObject:bundle];
    if (!gRestorePlaced) gRestorePlaced = [NSMapTable weakToStrongObjectsMapTable];
    [gRestorePlaced setObject:[NSValue valueWithCGRect:drawnWanted] forKey:stage];
    DMLog([NSString stringWithFormat:@"[restore] %@: its window is here, %.1f s after the first app was asked for -- at %@, %@", bundle, CACurrentMediaTime() - gRestoreAskedFirst,
           NSStringFromCGRect(place), [gRestoreVeiled containsObject:stage] ? @"invisible until the others are ready" : @"shown as it comes"]);
    DMRestoreStep(wins, i + 1, state, 0);   // (the next app at once)
}
// 1.7.4 item 11: the places kept for the green button of the apps that were not in a window at the save (full screen), back in gLastWindowFrames --
// in this engine's kind of frame (DMSavedFrameForThisEngine), in proportion when the screen has another shape now, inside the desktop. One the app
// has already (it opened a window since the start) is left.
static void DMRestoreLastFrames(NSDictionary *state) {
    NSDictionary *places = [state isKindOfClass:[NSDictionary class]] && [state[@"lastFrames"] isKindOfClass:[NSDictionary class]] ? state[@"lastFrames"] : nil;
    if (!places.count) return;
    CGSize saved = [state[@"screen"] isKindOfClass:[NSString class]] ? CGSizeFromString(state[@"screen"]) : CGSizeZero, now = [UIScreen mainScreen].bounds.size;
    CGRect usable = DMLayoutFrame(@"fill");
    if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary];
    NSMutableArray *got = [NSMutableArray array];
    for (NSString *b in places) {
        if (![b isKindOfClass:[NSString class]] || ![places[b] isKindOfClass:[NSString class]] || gLastWindowFrames[b]) continue;
        if ([gAppSizeForgotten containsObject:b]) continue;   // (App Window Sizes, 1.8.8: its size changed since the start, so its place was forgotten -- a change in the seconds before this restore ran)
        CGRect f = DMSavedFrameForThisEngine(CGRectFromString(places[b]), state, b, NO);
        if (CGRectIsNull(f) || f.size.width < 150.0 || f.size.height < 150.0) continue;
        if (!CGSizeEqualToSize(saved, now) && saved.width > 100.0) f = DMScaleFrame(f, saved, now);
        if (!CGRectIsNull(usable)) f = DMFitInto(f, usable);
        gLastWindowFrames[b] = [NSValue valueWithCGRect:f];
        if (DMA5MacGeometry() && [state[@"frameKind"] isEqual:@"window"]) {   // (turned with the margins known now: again once Aerial's are learned, 1.7.5 item 11)
            if (!gA5ProvisionalLast) gA5ProvisionalLast = [NSMutableDictionary dictionary];
            gA5ProvisionalLast[b] = @[[NSValue valueWithCGRect:f], [NSValue valueWithCGRect:DMA5WindowFromStage(f)]];
        }
        [got addObject:[NSString stringWithFormat:@"%@ %@", b, NSStringFromCGRect(f)]];
    }
    if (got.count) { DM_FEATURE_MARK("restore-green-places"); DMLog([NSString stringWithFormat:@"[restore] where the windows of apps not in a window were (their green brings them back there): %@", [got componentsJoinedByString:@", "]]); }
}
// App Window Sizes, the forget on change (1.8.8, design 1.6; no section header of its own: the window state's, above, stays the restore's):
// when an app's entry is added, changed or removed after SpringBoard's first read of the settings, every place of that app we remember is forgotten,
// so its next new window opens at the new size (removed: at Window Size's) on every engine: an open window is not moved. Aerial, Zetsu, MilkyWay4:
// where its window last was (gLastWindowFrames), the way back into the Fit tile it left for our full screen (DMFitForgetFullScreenWayBack: a quit
// while full screen still closes the tiles up, as on Stage Manager), and the same place in the saved window state
// (DMForgetSavedLastFrame); the start's restore then skips it too (gAppSizeForgotten). Our Stage Manager engine: its windows' places before full
// screen, in memory and in its state file, and the tile one left for full screen (DMSMAppSizeForgetPlace). Both, whichever engine runs, so a switch
// of engine keeps nothing stale (closing amendment 6). Not forgotten (each is a window still there): a window's own stage, minimized marks, the Mac
// Switcher's records of windows on other desktops, turn notes, Fit's arrangement of open windows and the No Fit marks.
// (1.8.7.5's behind-the-Dock mark, review R1: Aerial's, Zetsu's and MilkyWay4's stays here -- a window still open behind the Dock keeps it -- and goes
//  when a window of the app opens with no place of its own kept, gBehindDock; Stage Manager's goes with each place before full screen forgotten,
//  DMSMAppSizeForgetPlace)
static void DMAppSizeForgetPlace(NSString *bundle) {
    if (!bundle.length) return;
    NSValue *was = gLastWindowFrames[bundle];
    [gLastWindowFrames removeObjectForKey:bundle];
    DMFitForgetFullScreenWayBack(bundle, @"has a new size (App Window Sizes)");
    DMForgetSavedLastFrame(bundle);
    DMSMAppSizeForgetPlace(bundle);
    if (!gAppSizeForgotten) gAppSizeForgotten = [NSMutableSet set];
    [gAppSizeForgotten addObject:bundle];
    DMLog([NSString stringWithFormat:@"[appsize] %@: its size changed (now %s): its remembered places forgotten (where its window last was: %@); an open window stays as it is",
           bundle, MSBDAppSizeName(DMAppSizeOf(bundle)) ?: "Window Size", was ? NSStringFromCGRect(was.CGRectValue) : @"none"]);
}
// The settings' appWindowSizes, read with the other preferences (DMLoadPrefs: at the start and at every prefsChanged, so a change in Settings
// applies to the next window that opens, no respring) through the read rule (common/AppWindowSize.h MSBDAppSizesRead: a bad entry counts as none,
// a stored value that is not a dictionary as no app, at most 200; each logged once). The first read since the start only sets the table
// (MSBDAppSizesToForget with the baseline not set answers no app: a respring forgets no place); every later one forgets the places of the apps
// whose entry changed, and only those. The crash guard's piece off: nothing read, nothing forgotten, no app has a size of its own.
static void DMAppSizesLoad(void) {
    if (DMAppSizesSkipped()) return;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDAppWindowSizesKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int bad = 0, over = 0;
    CFTypeID wrong = 0;
    NSDictionary *now = CFBridgingRelease(MSBDAppSizesRead(v, &bad, &over, &wrong));
    if (v) CFRelease(v);
    NSArray<NSString *> *forget = CFBridgingRelease(MSBDAppSizesToForget(gAppSizesRead, (__bridge CFDictionaryRef)gAppSizes, (__bridge CFDictionaryRef)now));
    BOOL first = !gAppSizesRead, changed = first ? now.count > 0 : ![now isEqualToDictionary:gAppSizes];
    gAppSizes = now ?: @{}; gAppSizesRead = YES;
    static int loggedBad = 0, loggedOver = 0;
    static CFTypeID loggedWrong = 0;   // (1.8.8 F3: a stored value of another type, logged once as the bad entries are -- it was read as none unlogged)
    if (wrong && wrong != loggedWrong)
        DMLog([NSString stringWithFormat:@"[appsize] the stored list is a %@, not a dictionary of apps: read as none, no app has a size of its own", CFBridgingRelease(CFCopyTypeIDDescription(wrong))]);
    loggedWrong = wrong;
    if ((bad || over) && (bad != loggedBad || over != loggedOver))
        DMLog([NSString stringWithFormat:@"[appsize] the stored list: %d entr%@ read as none (not a bundle id of 1-255 characters, or not one of the five sizes), %d past the %d read", bad, bad == 1 ? @"y" : @"ies", over, kMSBDAppWindowSizesMax]);
    loggedBad = bad; loggedOver = over;
    if (changed) DMLog([NSString stringWithFormat:@"[appsize] %lu app%@ with a size of their own%@", (unsigned long)gAppSizes.count, gAppSizes.count == 1 ? @"" : @"s", first ? @" (the first read: the baseline, nothing forgotten)" : @""]);
    for (NSString *b in forget) DMAppSizeForgetPlace(b);
}
MSBD_INTERNAL BOOL DMEngineHooksIn(void);   // (MSBDLegacyEngines.x: the running engine's hooks are installed)
static BOOL DMRestoreStartReady(void) {
    if (DMActiveEngine() == DMEngineNone || !DMEngineHooksIn()) return NO;
    for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) return YES;
    return NO;
}
static void DMRestoreWindows(int attempt) {
    if (gWindowSaveOn || gRestoringWindows) return;
    // (a start whose engine only stands in for a picked Stage Manager -- DMSMStandInRun: the saved state is that engine's last real session's, maybe
    //  days old; it was opened as windows that the respring asked for then dropped again, and this start's windows were saved over it -- 1.4 logic
    //  test L-6. Neither restored nor saved in such a start: gWindowSaveOn stays off)
    if (DMSMStandInRun()) { DMLog(@"[restore] not restored or saved in this start: a third-party engine only stands in for Stage Manager until the respring"); return; }
    // (1.8.9.8: asked for from 3.5 s after the start -- 9 s before -- as soon as the engine's hooks are in, so its new windows are placed and kept
    //  invisible from their first frame, and SpringBoard's Dock is there, as the desktop's room is measured from it; at 9 s whatever they say, as before)
    if (DMProcessAge() < 9.0 && !DMRestoreStartReady()) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(attempt); });
        return;
    }
    if (DMActiveEngine() == DMEngineNone || (DMActiveEngine() == DMEngineAerial && !objc_getClass("AerialCore")) || (DMActiveEngine() == DMEngineMilkyWay && !DMMilkyWayLayer()) || (DMActiveEngine() == DMEngineZetsu && !DMZetsuInstalled())) {
        if (attempt < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRestoreWindows(attempt + 1); });
        else gWindowSaveOn = YES;
        return;
    }
    if (access(DMWindowStatePath().fileSystemRepresentation, F_OK) != 0) { DMMSWRecordsBeforeRestore(nil); gWindowSaveOn = YES; return; }   // (nothing saved: nothing to wait for)
    id lockMgr = DMSBManager("SBLockScreenManager");
    BOOL locked = [lockMgr respondsToSelector:NSSelectorFromString(@"isUILocked")] && ((BOOL (*)(id, SEL))objc_msgSend)(lockMgr, NSSelectorFromString(@"isUILocked"));
    if (locked || gOverlay) {   // wait for the unlock (the state file is read only after it)
        // (performance audit P7: no file read while waiting, no polling with the screen off -- the lock-state and screen notifications wake it,
        // plus a 2 s look while the screen is on -- and at most 20 min in all, as before)
        static CFTimeInterval waitStart = 0; static int generation = 0, tokLock = 0, tokBlank = 0;
        CFTimeInterval now = CACurrentMediaTime();
        if (!waitStart) waitStart = now;
        if (now - waitStart > 1200.0) { gWindowSaveOn = YES; DMLog(@"[restore] still locked after 20 min: not restored"); return; }
        int mine = ++generation;
        void (^again)(void) = ^{ if (generation == mine && !gWindowSaveOn && !gRestoringWindows) { generation++; DMRestoreWindows(attempt + 1); } };
        if (!tokLock) {
            notify_register_dispatch("com.apple.springboard.lockstate", &tokLock, dispatch_get_main_queue(), ^(int t) { if (waitStart && !gWindowSaveOn && !gRestoringWindows) { generation++; DMRestoreWindows(0); } });
            notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &tokBlank, dispatch_get_main_queue(), ^(int t) { if (waitStart && !gWindowSaveOn && !gRestoringWindows) { generation++; DMRestoreWindows(0); } });
        }
        if (!gDMScreenOff) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
        return;
    }
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:DMWindowStatePath()];
    DMRestoreLastFrames(state);   // (1.7.4 item 11: the green's places of the apps that were full screen)
    NSArray *wins = [state[@"windows"] isKindOfClass:[NSArray class]] ? state[@"windows"] : nil;
    {
        NSMutableArray<NSString *> *savedApps = [NSMutableArray array];
        for (NSDictionary *w in wins) if ([w isKindOfClass:[NSDictionary class]] && [w[@"bundle"] isKindOfClass:[NSString class]]) [savedApps addObject:w[@"bundle"]];
        DMMSWRecordsBeforeRestore(savedApps);   // (before their windows are made: one of another desktop is away from its first frame, DMMSWNewStage)
    }
    if (!wins.count) { gWindowSaveOn = YES; return; }
    // a start that ended during the last restore skips it once (a crash loop must not repeat itself)
    struct stat st;
    if (stat("/tmp/macstatusbar-restore-guard", &st) == 0 && difftime(time(NULL), st.st_mtime) < 60.0) {
        DMLog(@"[restore] skipped: the previous start ended during a restore");
        unlink("/tmp/macstatusbar-restore-guard"); gWindowSaveOn = YES; return;
    }
    FILE *g = fopen("/tmp/macstatusbar-restore-guard", "w"); if (g) fclose(g);
    gRestoringWindows = YES;
    gRestorePlan = [NSMutableDictionary dictionary]; gRestorePlaced = nil; gRestorePending = 0; gRestoreAskedFirst = 0; gRestoreLastAppeared = 0;
    gRestoreRefitTop = DMRefitTopWanted(1);   // (1.7.2 item 9)
    {   // (Menu Bar Size, 1.7.3: saved under a bar of another height -- not while the bar hides itself: the windows are at the top edge then, and auto-hide
        //  moves them with the bar)
        NSNumber *placed = [state[@"bar"] isKindOfClass:[NSNumber class]] ? state[@"bar"] : nil;
        gRestoreRefitSize = !DMAutoHideLayout() && MSBDMenuBarRefitWanted(placed ? placed.doubleValue : NAN, DMMenuBarHeight(), gDMBarSize);
        if (gRestoreRefitSize) DMLog([NSString stringWithFormat:@"[barsize] the saved windows were placed under the %@ bar, the bar is %.0f pt now: re-fitted under it",
                                      placed ? [NSString stringWithFormat:@"%.0f pt", placed.doubleValue] : @"Small", DMMenuBarHeight()]);
    }
    DMLog([NSString stringWithFormat:@"[restore] %lu windows to bring back", (unsigned long)wins.count]);
    {   // (the Dock's room they were placed for, F2: another answer of Automatically Hide and Show the Dock now -- switched while SpringBoard was not running,
        //  the crash guard's step at a start -- and each window saved in a layout comes back in that layout of the desktop as it is, DMRestoreStep)
        id room = state[@"dockAutoHide"];
        gDMWindowsRoomPending = [room isKindOfClass:[NSNumber class]] ? ([room boolValue] ? 1 : 0) : -1;
        if (DMDockRoomChangedSinceSave()) DMLog([NSString stringWithFormat:@"[restore] the windows were placed with the Dock %@, it %@ now: each one in a layout comes back in that layout of the desktop as it is",
                                                 gDMWindowsRoomPending ? @"hiding itself" : @"shown", gDMWindowsRoomPending ? @"shows" : @"hides itself"]);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gRestoringWindows) { gRestoringWindows = NO; gWindowSaveOn = YES; gDMWindowsRoomPending = -1; unlink("/tmp/macstatusbar-restore-guard"); DMLog(@"[restore] gave up after 120 s"); DMRestoreUnveilAll(@"the restore gave up"); } });
    DMRestoreStep(wins, 0, state, 0);
}
// LIVE-REPORTED BUG (2026-09-23): a menu left open across a real device rotation can keep showing the PREVIOUS orientation's turn until it is
// dismissed and reopened, rather than following the rotation as it happens. Root cause: DMMenuHost() (the function that computes gMenuRotator's
// pivot/transform for the current orientation, a few hundred lines below) is only ever called at the moment a menu is OPENED -- from DMHostFor(),
// itself only called from DMOpenMenu/DMPresentMenu et al. Nothing calls it again while a menu is already showing, so gMenuRotator's transform is a
// one-time snapshot of whatever orientation was current at open time, never revisited. This is a different bug from the two fixed earlier tonight
// (the pivot math and the ambiguous-accelerometer fallback in DMRealInterfaceOrientation): those govern what DMMenuHost() computes WHEN IT RUNS;
// this one is about it never running again while a menu is already up. DMRealInterfaceOrientation() itself was checked and is not at fault here --
// it always re-reads live state and only falls back to its own remembered value when the live reading is genuinely ambiguous, so it is not silently
// masking a fresh confident reading; the gap is architectural, not a caching bug in that function.
// The fix here does not try to reposition an already-open menu's panel for the new orientation live (the panel's on-screen position was computed
// from where its button was at open time, in the OLD orientation's coordinate space; recomputing that correctly for every menu/dialog type this
// file can show -- Edit/Go/Window/Audio/App menus, About, Force Quit, confirm dialogs -- would be a much larger, riskier change for comparatively
// little benefit). Instead, exactly like a real rotation-driven layout change dismisses an open menu in other systems, this closes the menu the
// moment the orientation it was built for stops matching the live one, rather than ever showing it turned wrong. Cheap and safe to run on every
// 0.2 s tick (DMSyncWindowsForLibraryBody, below): DMRealInterfaceOrientation() and the "turned" check are pure reads, and DMCloseOverlay() is the
// same normal, animated close already used for every other way a menu closes.
// Bug (0.27.7-32: "the issue persists"): this check used to bail out unless the menu window was in the "turned" state AND the open menu had
// been built in gMenuRotator. Live log on iPad 2 showed a menu opened, the device turned twice, and no close: whenever the menu was opened while the
// window was NOT turned, DMMenuHost() set gMenuRotatorBuiltForOrientation to 0, and once the device turned the window's state flipped under the open
// menu anyway -- so the common case never reached the comparison. DMMenuHost() now records the orientation AND the screen size for every menu it
// hosts, turned or not, and any change in either while the menu is open closes it. The orientation reading must disagree on two ticks in a row
// (0.4 s) before closing, so a single momentary reading can't close a menu the user is still using; a change in the screen's own shape is
// unambiguous and closes at once.
static void DMCloseMenuIfOrientationStale(void) {
    static int mismatchTicks = 0;
    if (!gOverlay || !gMenuWindow || gMenuRotatorBuiltForOrientation == 0) { mismatchTicks = 0; return; }
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL screenChanged = gMenuBuiltForScreen.width > 1.0 && (fabs(screen.width - gMenuBuiltForScreen.width) > 1.0 || fabs(screen.height - gMenuBuiltForScreen.height) > 1.0);
    // iPadOS 15: the menu window turns with the screen itself, so a landscape left <-> right turn keeps every menu upright and in place; a turn to
    // the other shape moved the titles on the right away from their open menu (layering audit F3), so only the change of shape closes it here.
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 && !screenChanged) { mismatchTicks = 0; return; }
    long orientation = DMRealInterfaceOrientation();
    if (orientation == gMenuRotatorBuiltForOrientation && !screenChanged) { mismatchTicks = 0; return; }
    if (!screenChanged && ++mismatchTicks < 2) return;
    DMLog([NSString stringWithFormat:@"[menuhost] orientation changed from %ld to %ld (screen %@ -> %@) while a menu was open -- closing it instead of leaving it showing the old turn",
           gMenuRotatorBuiltForOrientation, orientation, NSStringFromCGSize(gMenuBuiltForScreen), NSStringFromCGSize(screen)]);
    mismatchTicks = 0;
    gMenuRotatorBuiltForOrientation = 0;
    DMCloseOverlay();
}
// Aerial 5.0 on iOS 15 (M1): its window layer (AerialWindow) answers -autorotates NO and, with "Use New Rotation Method" off (the only value
// that draws correctly on iOS 15), Aerial's own rotation code never turns it on this iOS. After a turn the layer kept the old orientation, so
// every window was drawn sideways in portrait (requested: "the windows stay in landscape"), and upside down after a landscape-left <-> right turn.
// Measured live (rawshot): UIKit's own window rotation call _setRotatableViewOrientation:updateStatusBar:duration:force: (a UIWindow method,
// nothing of Aerial's is hooked or called) turns the layer to SpringBoard's interface orientation and the windows are drawn upright again.
// Checked every 0.2 s tick, before the relayout, so it also covers turns that keep the screen size (landscape left <-> right).
static BOOL DMAerial5SyncLayerOrientation(void) {
    // (also Aerial 3.0 on iOS 15, 2026-09-24 Phase 2: the same thing was measured there -- after a turn to landscape its window layer kept portrait bounds,
    // Aerial's own _adjustStageToFitScreenIfNeeded then squeezed every window into the same 293 x 794 frame, drawn sideways; debug off switch for 3.0:
    // /tmp/msb-a3-norotate)
    if ((gAerialFlavor != 5 && gAerialFlavor != 3) || DMActiveEngine() != DMEngineAerial) return NO;
    if (gAerialFlavor == 3 && DMTestFlag("/tmp/msb-a3-norotate")) return NO;
    static int ios16 = -1;
    if (ios16 < 0) ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}] ? 1 : 0;
    if (ios16 || DMTestFlag("/tmp/msb-a5-norotate")) return NO;
    id app = [UIApplication sharedApplication];
    SEL activeSel = NSSelectorFromString(@"activeInterfaceOrientation"), haveSel = NSSelectorFromString(@"_windowInterfaceOrientation");
    SEL rotSel = NSSelectorFromString(@"_setRotatableViewOrientation:updateStatusBar:duration:force:"), busySel = NSSelectorFromString(@"isRotating");
    if (![app respondsToSelector:activeSel]) return NO;
    long want = ((long (*)(id, SEL))objc_msgSend)(app, activeSel);
    if (want < 1 || want > 4) return NO;
    BOOL turned = NO;
    // the window layer, and Aerial's keyboard window (same story: it kept the orientation SpringBoard started in, so the on-screen keyboard in a window
    // was drawn sideways after a turn -- our keyboard-host fix, DMFixKeyboardHostIOS15, expects that window to be turned with the screen)
    for (UIWindow *w in DMAllWindows()) {
        NSString *cls = NSStringFromClass([w class]);
        if (![cls isEqualToString:@"AerialWindow"] && ![cls isEqualToString:@"AerialKeyboardWindow"]) continue;
        // hardware keyboard attached: its keyboard window (the input bar / pill) is left exactly as before -- only the on-screen keyboard was tested here
        if ([cls isEqualToString:@"AerialKeyboardWindow"] && DMHardwareKeyboardAttached()) continue;
        if (![w respondsToSelector:haveSel] || ![w respondsToSelector:rotSel]) continue;
        long have = ((long (*)(id, SEL))objc_msgSend)(w, haveSel);
        if (want == have) continue;
        if ([w respondsToSelector:busySel] && ((BOOL (*)(id, SEL))objc_msgSend)(w, busySel)) continue;
        ((void (*)(id, SEL, long, BOOL, double, BOOL))objc_msgSend)(w, rotSel, want, NO, 0.3, YES);
        DMLog([NSString stringWithFormat:@"[aerial5] %@ turned from orientation %ld to %ld (frame now %@)", [cls isEqualToString:@"AerialWindow"] ? @"window layer" : @"keyboard window", have, want, NSStringFromCGRect(w.frame)]);
        turned = YES;
    }
    return turned;
}
// The on-screen keyboard is ONE shared scene (com.apple.UIKit.remote-keyboard); its picture (a _UIScenePresentationView) sits inside whichever
// _UIKeyboardLayerHostView is "paired" with it: SpringBoard's own host for the full-screen app (in SBMainSwitcherWindow, level 5) or the one Aerial
// makes in AerialKeyboardWindow (level 1052) for an app in a window. Returns the host holding the picture now (nil: no keyboard picture anywhere).
static UIView *DMKeyboardPresentingHost(void) {
    for (UIWindow *w in DMAllWindows()) {
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass([v class]) isEqualToString:@"_UIScenePresentationView"]) {
                id scene = nil; @try { scene = [v valueForKey:@"scene"]; } @catch (id e) {}
                NSString *ident = [scene respondsToSelector:NSSelectorFromString(@"identifier")] ? [scene valueForKey:@"identifier"] : nil;
                if ([ident containsString:@"keyboard"])
                    for (UIView *up = v.superview; up && up != w; up = up.superview)
                        if ([NSStringFromClass([up class]) isEqualToString:@"_UIKeyboardLayerHostView"]) return up;
                continue;   // (nothing of interest inside another scene's picture)
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
static id DMKeyboardHostOwningScene(UIView *host) {   // the app scene a keyboard host view was made for (read-only ivar)
    Ivar iv = host ? class_getInstanceVariable([host class], "_owningScene") : NULL;
    return iv ? object_getIvar(host, iv) : nil;
}
static id DMKeyboardFocusController(void) {
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    return [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? DMCall(ws, @"keyboardFocusController") : nil;
}
// Reported bug (2026-09-24, M1, iOS 15, Aerial 5.0): Notes typing in a window over full-screen Safari, the iPad is turned -> the keyboard ends up BEHIND
// the Notes window until the text field is tapped again. Measured (kbfocus trigger): on every turn SpringBoard's keyboard focus controller re-picks the
// full-screen app (Safari) as the keyboard focus target -- it knows nothing about Aerial's windows. The on-screen keyboard still belongs to Notes, but the
// next time the keyboard scene re-evaluates its host (a relayout, sometimes a second or two later, sometimes never), it pairs with the focused scene's
// host: SpringBoard's own one in SBMainSwitcherWindow (level 5), under the windows (seen in the log of the owner's session: the picture moved there after
// each turn; twice Aerial took it back 1.4-2.4 s later, the third time never). A tap in the field fixed it because a tap requests focus for Notes.
// So after a turn, when the focus moved from a window's app to the full-screen app behind the windows and nobody has tapped that app, focus is requested
// back for the window's scene, exactly as a tap would (-[SBWorkspaceKeyboardFocusController userFocusRequestForScene:reason:]). Nothing of Aerial's is
// touched. It does not depend on the keyboard being up: SpringBoard's own keyboard measurement (gSoftKeyboardH) reads 3 pt for seconds after such a
// turn although Notes' keyboard is still showing, and the window that had the focus before a turn should keep it anyway (a hardware keyboard too).
static NSString *DMBundleOfSceneID(id scene) {   // "sceneID:com.apple.reminders-<UUID>" / "...-default" -> the bundle id
    NSString *ident = nil; @try { ident = scene ? [scene valueForKey:@"identifier"] : nil; } @catch (id e) {}   // (KVC on a private class: guarded)
    if (![ident isKindOfClass:[NSString class]] || ![ident hasPrefix:@"sceneID:"]) return nil;
    NSString *rest = [ident substringFromIndex:8];
    if ([rest hasSuffix:@"-default"]) return [rest substringToIndex:rest.length - 8];
    if (rest.length > 37 && [rest characterAtIndex:rest.length - 37] == '-') return [rest substringToIndex:rest.length - 37];
    return nil;
}
// Keyboard Phase (iPad 2, iOS 16, hardware keyboard): a window brought to the front WITHOUT a tap in it (Cmd-Tab, a Spotlight result, a Dock icon,
// our menus) did not get SpringBoard's keyboard focus: the keys went on to the window that had it before (seen: Return after Cmd-Tab to Safari
// reached Clock behind it and opened its "Edit Alarm" sheet). A tap gives focus by itself; for the other ways, when the front window's app changes
// and within 1.5 s the keyboard focus still sits on another app, focus is asked for the front window's scene once -- what a tap in it would do.
// Only while a hardware keyboard is attached (the on-screen keyboard's behaviour without one is left exactly as it was).
static void DMKeyboardFocusFollowsFrontWindow(void) {
    static NSString *lastFront = nil; static CFTimeInterval changedAt = 0; static BOOL asked = NO;
    if (DMTestFlag("/tmp/msb-nokbfollow")) return;
    NSString *front = [DMActiveApp() bundleIdentifier] ?: @"";
    CFTimeInterval now = CACurrentMediaTime();
    if (![front isEqualToString:lastFront ?: @""]) { lastFront = front; changedAt = now; asked = NO; }
    if (asked || now - changedAt > 1.5 || now - changedAt < 0.25 || !front.length || !DMHasWindowFor(front)) return;
    if (!DMHardwareKeyboardAttached() || DMSpotlightShown()) return;
    UIView *st = DMStageForBundle(front);
    if (DMActiveEngine() != DMEngineZetsu && (!st || st.hidden || DMStageMinimized(st))) return;
    id kfc = DMKeyboardFocusController();
    id focused = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc, @"externalSceneWithFocus") : nil;
    NSString *fb = DMBundleOfSceneID(focused);
    if (!fb.length || [fb isEqualToString:front]) { if (fb.length) asked = YES; return; }   // (focus on Spotlight, a banner, nothing: left alone)
    id scene = DMSceneForBundle(front);
    if (!scene) return;
    SEL req3 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:"), req2 = NSSelectorFromString(@"userFocusRequestForScene:reason:");
    asked = YES;
    if ([kfc respondsToSelector:req3]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc, req3, scene, @"MacStatusBar: the front window takes the keyboard", nil);
    else if ([kfc respondsToSelector:req2]) ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req2, scene, @"MacStatusBar: the front window takes the keyboard");
    else return;
    DMLog([NSString stringWithFormat:@"[kbfocus] %@ came to the front without a tap (keyboard focus was on %@): focus given to its window", front, fb]);
}
// The windows behind the active one cannot take the hardware keyboard (1.7.1 item 9; the rule: KeyboardBehind.h, Mac-tested). KT (M1, 15.6.1, Aerial,
// Magic Keyboard): Amazon's window typing, Settings opened as a window from the Dock, a click in Settings' search field -- the typing stayed with
// Amazon. Measured (kbtrace / kbfocus, 30 Oct): Settings' field asked the keyboard arbiter for the keys, Amazon asked again 60-200 ms later and
// SpringBoard gave them back to it, each time (its search screen puts its field back whenever it goes -- Esc put it away, it was back at once); our
// focus request for the window that came to the front (above) was taken back the same way. Settings and Maps let go when another window takes the keys;
// Amazon does not. SpringBoard's own focus policy is told instead: the scene of every window whose app is not the active one gets a "prevent focus"
// assertion (-[SBWorkspaceKeyboardFocusController preventFocusForSceneWithIdentityToken:reason:], one each, kept in the controller's own compound
// assertion), given back when the window comes to the front or goes, when the hardware keyboard goes, or when the engine stops. A window behind is
// clicked to the front first (its first touch only raises it: DMFocusCatcher), then it types -- like an app that is not active on a Mac. iPadOS
// 15-18 (every call type-checked; 1.7.4 item 2: 16-18 too, see DMKeyboardFocusBehindWindows); not the Stage Manager engine (SpringBoard's own windows).
// Debug /tmp/msb-nokbbehind = before (no assertions).
#include "KeyboardBehind.h"
static NSMutableDictionary<NSString *, id> *gKBBehind;   // scene identifier -> its prevent-focus assertion
static NSString *gKBBehindLastActive;          // (the active app at the last pass: a change is when the app at the front is looked at)
// The keyboard arbiter works on its own serial queue, not the main thread (com.apple.UIKit.keyboard-arbiter: SpringBoard's crash reports, M1 7 Oct
// and iPad 2 4 Oct): the gate's hooks below run there, while the list they read is made on the main thread. So what both sides share is kept
// under one lock, and the arbiter's clients are read on its own queue only (DMKBClientWantsKeys) -- never from the main thread, where the arbiter
// can change its client list under the reader.
#include <os/lock.h>
static os_unfair_lock gKBGateLock = OS_UNFAIR_LOCK_INIT;
static NSSet<NSString *> *gKBBehindBundles;   // (lock) the apps of those windows (the keyboard arbiter's gate below)
static NSString *gKBActiveBundle;              // (lock) the active app when the list was made (the gate's other half: its requests take the keys)
static NSMutableSet<NSString *> *gKBHeldBack;  // (lock) apps whose keyboard request or on-screen keyboard the gate held back: given the keys when they come to the front
static __weak id gKBArbiter;                   // (SpringBoard's keyboard arbiter, as the gate saw it: its clients' state, DMKeyboardFocusBehindWindows)
static void DMKBSetGateList(NSSet<NSString *> *behind, NSString *active) {   // (main thread)
    os_unfair_lock_lock(&gKBGateLock);
    gKBBehindBundles = behind; gKBActiveBundle = active;
    os_unfair_lock_unlock(&gKBGateLock);
}
static void DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active) {   // (either side: the list as it is now)
    os_unfair_lock_lock(&gKBGateLock);
    *behind = gKBBehindBundles; *active = gKBActiveBundle;
    os_unfair_lock_unlock(&gKBGateLock);
}
static void DMKBHoldBack(NSString *b) {   // (the arbiter's queue: the gate held this app's keyboard back)
    os_unfair_lock_lock(&gKBGateLock);
    if (!gKBHeldBack) gKBHeldBack = [[NSMutableSet alloc] init];
    [gKBHeldBack addObject:b];
    os_unfair_lock_unlock(&gKBGateLock);
}
static BOOL DMKBTakeHeldBack(NSString *b) {   // (main thread: whether the gate held this app back; it is off the set after)
    os_unfair_lock_lock(&gKBGateLock);
    BOOL had = b && [gKBHeldBack containsObject:b];
    if (had) [gKBHeldBack removeObject:b];
    os_unfair_lock_unlock(&gKBGateLock);
    return had;
}
static void DMKBClearHeldBack(void) {   // (main thread)
    os_unfair_lock_lock(&gKBGateLock);
    [gKBHeldBack removeAllObjects];
    os_unfair_lock_unlock(&gKBGateLock);
}
static BOOL DMKBGateHolds(void) {   // (main thread: the gate still has a list of apps behind, or apps it held back)
    os_unfair_lock_lock(&gKBGateLock);
    BOOL holds = gKBBehindBundles.count || gKBHeldBack.count;
    os_unfair_lock_unlock(&gKBGateLock);
    return holds;
}
static dispatch_queue_t DMKBArbiterQueue(id arb) {   // the arbiter's own queue (its _queue, an object set once when it starts), or nil
    Ivar iv = arb ? class_getInstanceVariable(object_getClass(arb), "_queue") : NULL;
    const char *enc = iv ? ivar_getTypeEncoding(iv) : NULL;
    id q = enc && enc[0] == '@' ? object_getIvar(arb, iv) : nil;
    Class qc = objc_getClass("OS_dispatch_queue");
    return q && qc && [q isKindOfClass:qc] ? (dispatch_queue_t)q : nil;
}
static BOOL DMKBClientWantsKeys(id arb, NSString *bundle) {   // (on the arbiter's queue only) that app's keyboard client wants the keys and is not the active one
    SEL hb = NSSelectorFromString(@"handlerForBundleID:"), ws = NSSelectorFromString(@"wantedState");
    id h = MSBDFocusHas(arb, hb, @"@@:@") ? ((id (*)(id, SEL, id))objc_msgSend)(arb, hb, bundle) : nil;
    if (!h || !MSBDFocusHas(h, @selector(active), @"B@:") || !MSBDFocusHas(h, ws, @"Q@:")) return NO;
    return !((BOOL (*)(id, SEL))objc_msgSend)(h, @selector(active)) && ((unsigned long long (*)(id, SEL))objc_msgSend)(h, ws) != 0;
}
// The keyboard arbiter's gate (device finding, M1 30 Oct, with the assertions alone): Amazon asks for the keyboard again at every touch in another
// window (60-200 ms after it, or just before the touched app asks), and while SpringBoard's policy now kept the focus off Amazon, its request,
// passed on, still took the touched app's field out of typing -- Settings' search field showed no cursor and got no keys (focus on Settings,
// keys nowhere). So a request from an app whose windows are all behind the active one is not passed on to the arbiter at all
// (-[_UIKeyboardArbiter handlerRequestedFocus:shouldStealKeyboard:], SpringBoard's half of the apps' keyboard requests; type-checked). Clicked to
// the front, the app asks again (or the front window's focus request above gives it the keys).
static void (*o_KBArbiterRequest)(id, SEL, id, BOOL);
// And the other half (device finding, M1 30 Oct, with the request gate): the active window's field asked politely (steal 0) while the app behind
// still had its keyboard up -- Amazon's search field never lets go --, so the arbiter left the keyboard with Amazon and told Settings so, and Settings'
// field gave up its typing at once (-[_UIRemoteKeyboards didHandleKeyboardChange:...] -> -resignFirstResponder, 0.1 s after it began; traced). A
// request of the active app while the keyboard is shown for an app behind it takes the keyboard (steal 1: what SpringBoard's own focus request for
// a tapped app asks), as a click in the active window does on a Mac. Only then: the arbiter's own presenter is asked (type-checked).
static NSString *DMKBPresentingBundle(id arbiter) {   // (on the arbiter's queue: from its request hook)
    SEL pp = NSSelectorFromString(@"presentingKeyboardProcessIdentifier"), hp = NSSelectorFromString(@"handlerForPID:");
    if (!MSBDFocusHas(arbiter, pp, @"i@:") || !MSBDFocusHas(arbiter, hp, @"@@:i")) return nil;
    int pid = ((int (*)(id, SEL))objc_msgSend)(arbiter, pp);
    id h = pid > 0 ? ((id (*)(id, SEL, int))objc_msgSend)(arbiter, hp, pid) : nil;
    NSString *b = [h respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(h, @"bundleIdentifier") : nil;
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
static void DMKBArbiterRequest(id self, SEL _cmd, id handler, BOOL steal) {   // (on the arbiter's queue)
    gKBArbiter = self;
#if DEBUG
    static dispatch_once_t where; dispatch_once(&where, ^{ DMLog([NSString stringWithFormat:@"[kbbehind] the arbiter's requests come on %s (main thread %d)", dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL), pthread_main_np()]); });
#endif
    NSSet<NSString *> *behind = nil; NSString *active = nil;
    DMKBGateList(&behind, &active);
    if (behind.count) {
        NSString *b = [handler respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(handler, @"bundleIdentifier") : nil;
        if ([b isKindOfClass:[NSString class]] && [behind containsObject:b]) {
            static CFTimeInterval windowAt = 0; static int told = 0;
            if (CACurrentMediaTime() - windowAt > 60.0) { windowAt = CACurrentMediaTime(); told = 0; }
            if (told++ < 12) DMLog([NSString stringWithFormat:@"[kbbehind] %@ asked for the keyboard from behind (steal %d): not passed on", b, steal]);
            DMKBHoldBack(b);
            return;
        }
        if (!steal && [b isKindOfClass:[NSString class]] && [b isEqualToString:active]) {
            NSString *presenting = DMKBPresentingBundle(self);
            if (presenting && [behind containsObject:presenting]) {
                steal = YES;
                DMLog([NSString stringWithFormat:@"[kbbehind] %@ (the active app) asked for the keyboard while %@ behind it had it: it takes it", b, presenting]);
            }
        }
    }
    o_KBArbiterRequest(self, _cmd, handler, steal);
}
// And the keyboard an app behind puts on screen itself (device finding, M1 30 Oct, traced in Amazon: its search field refuses
// -resignFirstResponder -- NO to UIKit's own resign when another app took the keyboard, and to ours --, so its keyboard never goes; its
// keyboard reported itself on screen again within 0.2 s of Settings taking the keys, the arbiter made Amazon the presenting app again and told
// Settings, whose field then gave up its typing). A status from an app whose windows are all behind that says its keyboard is on screen is not
// passed on (-[_UIKeyboardArbiter updateKeyboardStatus:fromHandler:], one-way, type-checked); a keyboard that goes off screen is. The app keeps
// its typing (as an inactive app does on a Mac); brought to the front, its next status passes and the front window's focus request gives it
// the keys back.
static void (*o_KBArbiterStatus)(id, SEL, id, id);
static void DMKBArbiterStatus(id self, SEL _cmd, id status, id handler) {   // (on the arbiter's queue)
#if DEBUG
    static dispatch_once_t where; dispatch_once(&where, ^{ DMLog([NSString stringWithFormat:@"[kbbehind] the arbiter's keyboard statuses come on %s (main thread %d)", dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL), pthread_main_np()]); });
#endif
    NSSet<NSString *> *behind = nil; NSString *active = nil;
    DMKBGateList(&behind, &active);
    if (behind.count) {
        NSString *b = [handler respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(handler, @"bundleIdentifier") : nil;
        SEL on = NSSelectorFromString(@"keyboardOnScreen");
        if ([b isKindOfClass:[NSString class]] && [behind containsObject:b] && MSBDFocusHas(status, on, @"B@:") && ((BOOL (*)(id, SEL))objc_msgSend)(status, on)) {
            static CFTimeInterval windowAt = 0; static int told = 0;
            if (CACurrentMediaTime() - windowAt > 60.0) { windowAt = CACurrentMediaTime(); told = 0; }
            if (told++ < 12) DMLog([NSString stringWithFormat:@"[kbbehind] %@ put its keyboard on screen from behind: not passed on", b]);
            DMKBHoldBack(b);
            return;
        }
    }
    o_KBArbiterStatus(self, _cmd, status, handler);
}
static void DMKBArbiterGateInit(void) {
    static BOOL done; if (done) return; done = YES;
    Class arb = objc_getClass("_UIKeyboardArbiter");
    SEL s = NSSelectorFromString(@"handlerRequestedFocus:shouldStealKeyboard:");
    Method m = arb ? class_getInstanceMethod(arb, s) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m), "v28@0:8@16B24") != 0 || !MSBDFocusHas(DMKeyboardFocusController(), NSSelectorFromString(@"preventFocusForSceneWithIdentityToken:reason:"), @"@@:@@")) {
        DMLog([NSString stringWithFormat:@"[kbbehind] the keyboard arbiter's requests: %s (no gate)", m ? method_getTypeEncoding(m) : "not there"]); return;
    }
    o_KBArbiterRequest = (void (*)(id, SEL, id, BOOL))method_getImplementation(m);   // (set before the hook goes in: the arbiter's queue may call it meanwhile)
    MSHookMessageEx(arb, s, (IMP)DMKBArbiterRequest, (IMP *)&o_KBArbiterRequest);
    SEL st = NSSelectorFromString(@"updateKeyboardStatus:fromHandler:");
    Method sm = class_getInstanceMethod(arb, st);
    if (sm && !strcmp(method_getTypeEncoding(sm), "v32@0:8@16@24")) {
        o_KBArbiterStatus = (void (*)(id, SEL, id, id))method_getImplementation(sm);
        MSHookMessageEx(arb, st, (IMP)DMKBArbiterStatus, (IMP *)&o_KBArbiterStatus);
    }
    DMLog([NSString stringWithFormat:@"[kbbehind] the keyboard arbiter's requests are gated: a window behind the active one cannot ask for the keys (its keyboard's on-screen status: %@)", sm ? @"gated too" : @"not there"]);
}
// SpringBoard's own focus request for a scene, what a tap in it makes: -userFocusRequestForScene:reason: on iPadOS 15, the variant with a completion
// on 16-18 (the 2-argument call is gone there: the give-back below did nothing on 16). Type-checked; NO when neither fits. (18.5 takes the string
// reason only for its log -- disassembled, release-1.6.0-18.md.)
static BOOL DMKBUserFocusRequest(id kfc, id scene, NSString *why) {
    SEL req2 = NSSelectorFromString(@"userFocusRequestForScene:reason:"), req3 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:");
    if (!scene) return NO;
    if (MSBDFocusHas(kfc, req2, @"v@:@@")) { ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req2, scene, why); return YES; }
    if (MSBDFocusHas(kfc, req3, @"v@:@@@?")) { ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc, req3, scene, why, nil); return YES; }
    return NO;
}
// The scene of an app's window in front: the window's scene as we know it, else FrontBoard's for the app (an app whose scene our settings hook has
// not seen yet: Clock opened after a respring had none, iPad 2, 1.7.4).
static id DMKBSceneForApp(NSString *app) {
    return app.length ? (DMSceneForBundle(app) ?: DMFrontBoardSceneForBundle(app)) : nil;
}
static void DMKBGiveBack(NSString *app) {   // (main thread) the app in front gets back the keys its field kept: SpringBoard's own focus request for its scene, as a tap
    // (only with a hardware keyboard, the one the gate is for. Without one, the request put the app's on-screen keyboard up when it came to the
    //  front without a tap in its field, which an iPad does not do: after a keyboard had been attached and removed, an app whose field keeps the
    //  keyboard (Amazon's search), or one the gate held back while the keyboard was there -- 1.8.7.4, audit L52 of 1.8.7.2. Asked when the
    //  request is made: the arbiter's answer comes a moment after the pass)
    if (!DMHardwareKeyboardAttached()) return;
    if (!DMKBUserFocusRequest(DMKeyboardFocusController(), DMKBSceneForApp(app), @"MacStatusBar: the window in front gets back the keyboard it had")) return;
    DMLog([NSString stringWithFormat:@"[kbbehind] %@ is in front again: the keyboard it had is given back", app]);
}
static void DMKeyboardFocusBehindWindows(void) {
    id kfc = DMKeyboardFocusController();
    SEL prevent = NSSelectorFromString(@"preventFocusForSceneWithIdentityToken:reason:");
    // (iPadOS 15-18, 1.7.4 item 2: every call below is there with the same types on 16.7.7 and 18.5 -- SpringBoard's controller / 18's coordinator
    //  and KeyboardArbiter's arbiter, read on the iPads; 16's give-back is the request with a completion, DMKBUserFocusRequest. Before 1.7.4 only 15:
    //  16's give-back did nothing and 17/18 were thought to have no prevent call. Not the Stage Manager engine: its windows are SpringBoard's own,
    //  and there the window clicked takes the keys from a field behind that refuses to let go (18.5, test fixture) -- nothing to gate.)
    static long osMajor = -1; if (osMajor < 0) osMajor = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    BOOL can = osMajor >= 15 && osMajor <= 18 && kfc && MSBDFocusHas(kfc, prevent, @"@@:@@") && !DMSMEngine() && DMActiveEngine() != DMEngineNone && !gStockBar;
#if DEBUG
    if (DMTestFlag("/tmp/msb-nokbbehind")) can = NO;
#endif
    // (nothing to undo -- no assertion, no gate list, no app held back -- and nothing to do. The gate's list can be there with no assertion: one is
    //  taken only for a scene with an identifier and an identity token whose prevent call gave one; the pass below empties it, or the arbiter went
    //  on dropping those apps' keyboard requests after the engine changed, until a respring -- code review, 30 Oct)
    if (!can && !gKBBehind.count && !DMKBGateHolds()) return;
    // (no hardware keyboard: no window is kept from the keys (MSBDKeyboardBehind), so with nothing to undo there is nothing to do either. The
    //  windows are not walked -- the tick did it 5 times a second for nothing, ~0.34 ms each on the M1; 1.8.7.4, audit O3 of 1.8.7.2 --; only the
    //  active app is noted, as the pass below does (a keyboard attached later compares with it: an app in front all along did not come to the
    //  front), and the gate keeps its empty list)
    BOOL keyboard = DMHardwareKeyboardAttached();
    if (!keyboard && !gKBBehind.count && !DMKBGateHolds()) {
        NSString *active = (DMNativeActiveApp() || DMDesktopTypingNow()) ? nil : [DMActiveApp() bundleIdentifier];
        DMKBSetGateList(nil, [active copy]);
        gKBBehindLastActive = [active copy];
        return;
    }
    NSMutableArray<NSString *> *bundles = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray *> *scenesOf = [NSMutableDictionary dictionary];
    if (can) for (UIView *st in DMAerialStagesAll()) {   // (every desktop's windows: one on another desktop types no more than one behind)
        NSString *b = DMStageBundle(st);
        id scene = b.length ? DMStageScene(st, b) : nil;
        if (!scene) continue;
        [bundles addObject:b];
        if (!scenesOf[b]) scenesOf[b] = [NSMutableArray array];
        [scenesOf[b] addObject:scene];
    }
    // (a window of ours in front -- Finder: none of the apps types; nor while the desktop types, a name or a sticky note in its own window over them,
    //  1.8.8.1: an app that keeps asking for the keys could pull them out of the note -- sticky-notes.md typing section 3)
    NSString *active = (DMNativeActiveApp() || DMDesktopTypingNow()) ? nil : [DMActiveApp() bundleIdentifier];
    NSSet<NSString *> *behind = MSBDKeyboardBehind(bundles, active, keyboard, can);
    {   // (the gate's list first: our own focus request below for an app coming to the front must not meet the list of before -- device check,
        //  M1 30 Oct: Settings made full screen over Maps had its keyboard request of ours dropped as "from behind" once)
        NSMutableSet *gate = [NSMutableSet set];
        if (can) for (NSString *b in behind) if (scenesOf[b].count) [gate addObject:b];
        if (gate.count) DMKBArbiterGateInit();
        DMKBSetGateList(gate.count ? [gate copy] : nil, [active copy]);
    }
    NSMutableDictionary<NSString *, id> *want = [NSMutableDictionary dictionary];   // scene identifier -> scene
    for (NSString *b in behind) for (id scene in scenesOf[b]) { NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {} if ([sid isKindOfClass:[NSString class]]) want[sid] = scene; }
    if (!gKBBehind) gKBBehind = [NSMutableDictionary dictionary];
    for (NSString *sid in [gKBBehind.allKeys copy]) if (!want[sid]) {
        id a = gKBBehind[sid]; [gKBBehind removeObjectForKey:sid];
        if ([a respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(a, @selector(invalidate));
        DMLog([NSString stringWithFormat:@"[kbbehind] %@ may take the keyboard again (active %@)", sid, active ?: @"none"]);
    }
    // (an app at the front again whose field is still typing behind -- the gate held its keyboard back, or its keyboard client still wants the keys
    //  without being the arbiter's active one --: it gets the keys back the way a tap in it would give them, SpringBoard's own focus request for
    //  its scene; its keyboard comes back on screen. Device check, M1 30 Oct: Amazon brought back stayed "wants YES, active NO" without it.
    //  Only with a hardware keyboard (DMKBGiveBack), and with none the apps held back while one was attached are let go: 1.8.7.4, audit L52)
    BOOL inFront = active.length && ![behind containsObject:active], cameToFront = inFront && ![gKBBehindLastActive isEqualToString:active];
    gKBBehindLastActive = [active copy];
    if (inFront && DMKBTakeHeldBack(active)) DMKBGiveBack(active);
    else if (cameToFront) {   // (its keyboard client still wants the keys and is not the arbiter's active one: a field that kept typing behind, held
                              //  back or quiet -- asked on the arbiter's own queue, acted on here)
        id arb = gKBArbiter; dispatch_queue_t q = DMKBArbiterQueue(arb); NSString *app = [active copy];
        if (q) dispatch_async(q, ^{
            if (!DMKBClientWantsKeys(arb, app)) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                NSSet<NSString *> *nowBehind = nil; NSString *nowActive = nil;
                DMKBGateList(&nowBehind, &nowActive);
                if ([gKBBehindLastActive isEqualToString:app] && ![nowBehind containsObject:app]) DMKBGiveBack(app);   // (still the app in front)
            });
        });
    }
    if (!can || !keyboard) DMKBClearHeldBack();
    for (NSString *sid in want) if (!gKBBehind[sid]) {
        id scene = want[sid], token = [scene respondsToSelector:NSSelectorFromString(@"identityToken")] ? DMCall(scene, @"identityToken") : nil, a = nil;
        if (!token) continue;
        @try { a = ((id (*)(id, SEL, id, id))objc_msgSend)(kfc, prevent, token, @"MacStatusBar: a window behind the active one"); } @catch (NSException *e) { a = nil; }
        if (!a) continue;
        gKBBehind[sid] = a;
        DMLog([NSString stringWithFormat:@"[kbbehind] %@ kept from the keyboard: a window behind the active app (%@)", sid, active ?: @"none"]);
    }
}
static void DMKeepKeyboardFocusOnWindowAfterTurn(void) {
    static int ios16 = -1;
    if (ios16 < 0) ios16 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}] ? 1 : 0;
    if (DMActiveEngine() != DMEngineAerial || DMTestFlag("/tmp/msb-nokbfocusfix")) return;
    if (ios16) {
        // iPadOS 16 (iPad 2 cross-test): the same turn gives SpringBoard's keyboard focus to the full-screen app behind the windows, but here the
        // keyboard does not slip under the windows -- it goes away (the window's text field stays active, the keyboard is gone until tapped). So:
        // when a window's app had the keyboard up right before the turn, and within 4 s after it the focus sits on the full-screen front app and no
        // keyboard is showing, the focus is asked back for the window's scene, the way a tap in its field would (once per turn).
        static long last16 = 0; static CFTimeInterval turned16 = 0; static CGFloat kbSeen = 0, kbAtTurn = 0; static __weak id typer16 = nil; static BOOL asked16 = NO;
        long o16 = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
        CFTimeInterval t = CACurrentMediaTime();
        id kfc16 = DMKeyboardFocusController();
        id focused16 = [kfc16 respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? DMCall(kfc16, @"externalSceneWithFocus") : nil;
        if (o16 != last16) { if (last16) { turned16 = t; kbAtTurn = kbSeen; asked16 = NO; } last16 = o16; }
        if (t - turned16 > 4.5) {   // (outside a turn: remember who types and whether the keyboard is up)
            kbSeen = gSoftKeyboardH;
            NSString *fb = DMBundleOfSceneID(focused16);   // (by bundle: Reminders has two scenes, the focused one is not always the one we track)
            UIView *fst = fb.length ? DMStageForBundle(fb) : nil;
            typer16 = (fst && !fst.hidden && !DMStageMinimized(fst)) ? focused16 : nil;
        }
        if (t - turned16 < 4.0 && DMTestFlag("/tmp/macstatusbar-debug")) {
            static NSString *lastWhy16 = nil;
            NSString *why = [NSString stringWithFormat:@"[kbfocus] iOS 16 after turn: asked %d typer %@ kbAtTurn %.0f kb %.0f focused %@ fsActivated %@", asked16, [typer16 valueForKey:@"identifier"], kbAtTurn, gSoftKeyboardH, [focused16 valueForKey:@"identifier"], gFullScreenActivatedBundle];
            if (![why isEqualToString:lastWhy16]) { lastWhy16 = why; DMLog(why); }
        }
        if (asked16 || !typer16 || kbAtTurn < 100.0 || t - turned16 > 4.0 || t - turned16 < 0.3 || gSoftKeyboardH > 50.0) return;
        if (gFullScreenActivatedBundle.length) return;   // (a tap on the full-screen app: it is meant to type; DMFullScreenAppTyping is not asked -- it reads the very focus that moved)
        // (the focus went to an app with no window -- the full-screen one behind the windows; our own "front app" is the front window by then)
        NSString *fsBundle = DMBundleOfSceneID(focused16);
        if (!fsBundle.length || DMHasWindowFor(fsBundle)) { static int n16 = 0; if (n16++ < 5) DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: focus on %@ (window %d): left alone", fsBundle, fsBundle.length ? DMHasWindowFor(fsBundle) : -1]); return; }
        NSString *tb = DMBundleOfSceneID(typer16); UIView *tst = tb.length ? DMStageForBundle(tb) : nil;
        BOOL shown16 = tst && !tst.hidden && !DMStageMinimized(tst);
        SEL req16 = NSSelectorFromString(@"userFocusRequestForScene:reason:completion:"), req15 = NSSelectorFromString(@"userFocusRequestForScene:reason:");   // (iOS 16 has only the one with a completion)
        BOOL has3 = [kfc16 respondsToSelector:req16], has2 = [kfc16 respondsToSelector:req15];
        if (!shown16 || (!has3 && !has2)) { DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: typer %@ shown %d, no focus request method", tb, shown16]); asked16 = YES; return; }
        asked16 = YES;
        if (has3) ((void (*)(id, SEL, id, id, id))objc_msgSend)(kfc16, req16, typer16, @"MacStatusBar: the window typing before the turn keeps the keyboard", nil);
        else ((void (*)(id, SEL, id, id))objc_msgSend)(kfc16, req15, typer16, @"MacStatusBar: the window typing before the turn keeps the keyboard");
        DMLog([NSString stringWithFormat:@"[kbfocus] iOS 16: the turn gave keyboard focus to %@ and the keyboard went away; focus given back to the window %@", [focused16 valueForKey:@"identifier"], [typer16 valueForKey:@"identifier"]]);
        return;
    }
    static __weak id typerScene = nil;   // the window's app scene that had keyboard focus before the turn
    static long lastOrientation = 0;
    static CFTimeInterval turnedAt = 0;
    static int requests = 0;
    id app = [UIApplication sharedApplication];
    SEL activeSel = NSSelectorFromString(@"activeInterfaceOrientation");
    long o = [app respondsToSelector:activeSel] ? ((long (*)(id, SEL))objc_msgSend)(app, activeSel) : 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (o != lastOrientation) { if (lastOrientation) { turnedAt = now; requests = 0; } lastOrientation = o; }
    id kfc = DMKeyboardFocusController();
    if (![kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")]) return;
    id focused = DMCall(kfc, @"externalSceneWithFocus");
    id stageScene = nil;
    for (UIView *stage in DMAerialStages()) {
        if (stage.hidden || DMStageMinimized(stage)) continue;
        id sc = DMSceneForBundle(DMStageBundle(stage));
        if (sc && sc == focused) { stageScene = sc; break; }
    }
    static CFTimeInterval focusAwaySince = 0;
    if (stageScene) { typerScene = stageScene; focusAwaySince = 0; return; }   // a window's app has the keyboard focus: remember it
    if (!focusAwaySince) focusAwaySince = now;
    // (the typer is not forgotten when the focus merely moved away: on the M1 it moved to the full-screen app on one turn and the picture followed only on a
    // later one. A deliberate move -- a tap on the full-screen app -- is caught by gFullScreenActivatedBundle below, a window that went away by stillShown.)
    if (now - turnedAt < 3.0 && DMTestFlag("/tmp/macstatusbar-debug")) {   // debug: why a turn is (not) acted on, once per state
        static NSString *lastWhy = nil;
        NSString *why = [NSString stringWithFormat:@"[kbfocus] after turn: focused %@ typer %@ requests %d fsActivated %@ fsTyping %d front %@", [focused valueForKey:@"identifier"], [typerScene valueForKey:@"identifier"], requests, gFullScreenActivatedBundle, DMFullScreenAppTyping(), [DMFrontApp() bundleIdentifier]];
        if (![why isEqualToString:lastWhy]) { lastWhy = why; DMLog(why); }
    }
    if (!typerScene || now - turnedAt > 6.0 || requests >= 2) return;
    if (gFullScreenActivatedBundle.length || DMFullScreenAppTyping()) return;   // the full-screen app was tapped: it is meant to type
    NSString *frontBundle = [DMFrontApp() bundleIdentifier];   // only a focus that went to the full-screen app behind the windows is taken back (never Spotlight, a banner...)
    if (!frontBundle.length || !focused || DMSceneForBundle(frontBundle) != focused) return;
    BOOL stillShown = NO;
    for (UIView *stage in DMAerialStages()) if (!stage.hidden && !DMStageMinimized(stage) && DMSceneForBundle(DMStageBundle(stage)) == typerScene) stillShown = YES;
    if (!stillShown) { typerScene = nil; return; }
    // Only when the keyboard picture really went under the windows (the symptom): the picture is shown by a host outside Aerial's keyboard window. The
    // focus alone moves on many turns without any visible harm, and a focus request made then took the keyboard away altogether on some turns (seen on
    // the M1, 2026-09-24 04:05: host unpaired, no keyboard until the field was tapped again) -- so nothing is done unless the picture itself moved.
    UIView *shownBy = DMKeyboardPresentingHost();
    if (!shownBy || [NSStringFromClass([shownBy.window class]) isEqualToString:@"AerialKeyboardWindow"]) return;
    SEL req = NSSelectorFromString(@"userFocusRequestForScene:reason:");
    if (![kfc respondsToSelector:req]) return;
    requests++;
    ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, req, typerScene, @"MacStatusBar: the window typing before the turn keeps the keyboard");
    DMLog([NSString stringWithFormat:@"[kbfocus] the turn gave keyboard focus to %@ and the keyboard went to %@ (under the windows); focus given back to the window %@ (request %d)", [focused valueForKey:@"identifier"], NSStringFromClass([shownBy.window class]), [typerScene valueForKey:@"identifier"], requests]);
}
static void DMWatchOrientation(void) {
    DMAerial5SyncLayerOrientation();
    CGSize now = [UIScreen mainScreen].bounds.size;
    if (now.width < 200.0 || now.height < 200.0) return;
    // A turn to the OTHER landscape (3 <-> 4) or portrait <-> upside down keeps the screen size, but Aerial 5.0 still resets every stage to its own centred
    // default frame (seen on iPad 2, iOS 16: both windows stacked at x 344, 335 x 728 after 3 -> 4), so a flip is re-arranged too. The new orientation must
    // hold for two ticks (0.4 s) so one odd reading (statusBarOrientation can lie while a window is up) never moves anything.
    static long laidOutOrientation = 0; static int flipTicks = 0;
    long orientation = DMRealInterfaceOrientation();
    if (gLaidOutScreen.width < 1.0) { gLaidOutScreen = now; laidOutOrientation = orientation; return; }
    if (CGSizeEqualToSize(now, gLaidOutScreen)) {
        if (orientation == laidOutOrientation || laidOutOrientation == 0) {
            flipTicks = 0; laidOutOrientation = orientation;
            static CFTimeInterval lastNote = 0; CFTimeInterval t = CACurrentMediaTime();
            if (t - lastNote >= 1.0 && DMActiveEngine() != DMEngineNone) { lastNote = t; DMNoteWindowLayouts(); }   // (1.7.4 item 5: the layouts a turn puts back)
            return;
        }
        DMLayoutNoteHold(2.0);   // (turning to the other side: the layouts noted stay the ones before)
        if (++flipTicks < 2) return;
        flipTicks = 0;
        DMLog([NSString stringWithFormat:@"[orient] flipped %ld -> %ld at the same screen size %@: arranging the windows again", laidOutOrientation, orientation, NSStringFromCGSize(now)]);
        laidOutOrientation = orientation;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutForOrientation(now, now); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
        return;
    }
    flipTicks = 0; laidOutOrientation = orientation;
    CGSize old = gLaidOutScreen;
    gLaidOutScreen = now;
    DMLayoutNoteHold(2.4);   // (the layouts noted are the old shape's until DMRelayoutForOrientation has placed the windows for the new one)
    // let Aerial finish its own adjustment for the new shape first, then arrange the windows
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMRelayoutForOrientation(old, now); });
    // Bug (reported): the SSH icon (and the row of Control Center status icons it hugs) can end up mid-bar right after a turn. dm_layoutLogo reads their
    // CURRENT frames every time it runs (via layoutSubviews), so a stale position is a one-off snapshot taken while the stock icons were still mid-way
    // through their own post-rotation layout, not a wrong formula -- the next real layoutSubviews call already gets it right, which is why it "fixes
    // itself after a while". Forcing one more layout pass on every visible copy once the turn has had a moment to settle (same 0.4 s the window
    // relayout above already waits) catches that stale snapshot without waiting for something else to happen to ask for a layout pass first.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
}
static void DMStageTrace(NSString *what, UIView *stage) {
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    NSArray *stack = [NSThread callStackSymbols];
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 2; i < stack.count && i < 6; i++) [s appendFormat:@" | %@", [stack[i] substringFromIndex:MIN((NSUInteger)4, [stack[i] length])]];
    DMLog([NSString stringWithFormat:@"[trace] %@ %@ frame %@ window %@%@", what, DMStageBundle(stage), NSStringFromCGRect(stage.frame), NSStringFromCGRect(stage.window.bounds), s]);
}

// The Aerial hooks whose selectors are renamed by obfuscated builds (5.0): their bodies live here as plain functions, used both by the %hook
// versions (3.0, real names) and by the runtime hooks that DMHookAerialObfuscated installs on the resolved names.
static void DMAerialMinimizeBody(UIView *stage) {   // replaces Aerial's minimize completely (the original is never called)
    if (CACurrentMediaTime() < gLockingUntil) { DMLog(@"[aerial] locking the screen: window left as it is"); return; }   // Aerial minimizes every window on lock; they stay as they are
    DMMinimizeStage(stage);
}
// A drag by hand. NO: the drag was cancelled here and the original must not run.
// (audit M5 of 1.8.7.2) The mark on Aerial's recogniser, written at each start: this drag or resize was taken, so its end is a move or a resize by
// hand. A drag refused at its start (one inside the window: a page scrolled) is cancelled, and that Cancelled call comes to the hook as well; with no
// mark it moved nothing, and the window keeps its tile, its place and the title bar's way back.
static const void *kAerialHandStartKey = &kAerialHandStartKey;
static void DMAerialHandStart(UIView *stage, UIGestureRecognizer *g) {
    objc_setAssociatedObject(stage, kStageGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(g, kAerialHandStartKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DMAerialLockedNote(UIView *stage) {   // (a title-bar drag on a window in Aerial's Lock: the line the device rows read, and the marker)
    DM_FEATURE_MARK("aerial-lock-stays");
    static int logged = 0;
    if (logged++ < 20) DMLog([NSString stringWithFormat:@"[aerial] %@ is in Aerial's Lock: the drag moves nothing, no snap, its place kept", DMStageBundle(stage)]);
}
static BOOL DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g) {
    UIGestureRecognizerState s = g.state;
    // A window is moved by its title bar only. Aerial's window drag recogniser also starts from a finger dragging inside the app (scrolling a page moved the
    // whole window first): a drag that did not start in the title bar is cancelled before it reaches the drag code.
    if (s == UIGestureRecognizerStateBegan) {
        objc_setAssociatedObject(g, kAerialHandStartKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a new drag: not an earlier one's mark; cleared before the cancel below)
        if ([g respondsToSelector:@selector(setAllowedScrollTypesMask:)]) g.allowedScrollTypesMask = 0;   // (two-finger scrolling on a trackpad must not drag a window)
        CGPoint here = [g locationInView:stage], moved = [g translationInView:stage];
        BOOL byScroll = g.numberOfTouches == 0;   // a trackpad scroll: no touch, the pointer stays where it is
        CGPoint start = byScroll ? here : CGPointMake(here.x - moved.x, here.y - moved.y);   // where the finger / pointer went down (the recogniser only begins after some movement)
        // (the title bar reaches lower while the auto-hiding status bar has slid it down; a few points of slack for the recogniser's own start
        // point, which lags the finger by its threshold -- injected and quick drags from y 20 read as 30)
        if (byScroll || start.y > kStageBarHeight + 12.0 + DMAutoHideTitleShiftOf(stage)) {
            g.enabled = NO; g.enabled = YES;   // cancels this drag
            static int logged = 0; if (logged++ < 6) DMLog([NSString stringWithFormat:@"[aerial] a drag that started inside the window (y %.0f, scroll %d) does not move it", start.y, byScroll]);
            return NO;
        }
        // (a window in Aerial's own Lock: Aerial's step moves nothing, so this drag is no move by hand: no follow, no snap at its end, its tile,
        //  its place and the title bar's way back kept, as for a drag refused above -- DMAerialGestureAfter finds no mark. 1.8.8.4)
        if (DMAerialStageLocked(stage)) { DMAerialLockedNote(stage); return YES; }
        DMAerialHandStart(stage, g);
    }
    return YES;
}
// After a drag (pan) or a resize by hand: remember the place it ends up in. Only the end of one taken at its start (DMAerialHandStart).
static void DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) {
    UIGestureRecognizerState s = g.state;
    // (the Recent Windows Strip, 1.8.8.4: a drag taken at its start, over its cards it steps aside at once, at its edge it opens a slot; let go there,
    //  the window goes in -- its snap, Behind the Dock, the title bar's record and its place left alone: it comes back where it was before the drag)
    BOOL toStrip = wasPan && [objc_getAssociatedObject(g, kAerialHandStartKey) boolValue] && DMRStripWindowDrag(stage, g, s);
    if (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled || s == UIGestureRecognizerStateFailed) {
        if (![objc_getAssociatedObject(g, kAerialHandStartKey) boolValue]) return;   // (a drag refused at its start: not moved by hand, M5)
        objc_setAssociatedObject(stage, kStageGestureKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (toStrip) return;
        DMTitleRecordHandEnded(stage, s);   // (a move or a resize by hand: the title bar's frame from before is older, P4-1; also one cut short, L2)
        if (wasPan && s == UIGestureRecognizerStateCancelled) DMBehindDockMoveEnded(stage);   // (a move cut short: left behind the Dock or not, as one let go -- 1.8.7.5)
        if (wasPan && s == UIGestureRecognizerStateEnded) {   // (1.7.3 item 3: let go, it lines up with what is near -- the desktop's edges, the windows around)
            if (DMA5MacGeometry() && stage.frame.origin.y < DMTopLimit()) { CGRect f = stage.frame; f.origin.y = DMTopLimit(); stage.frame = f; }   // (under the bar first, as -dragTrace: keeps it)
            DMSnapMoveEndedV(stage, [g isKindOfClass:[UIPanGestureRecognizer class]] ? [(UIPanGestureRecognizer *)g velocityInView:stage.superview] : CGPointZero);   // (at the drag's speed, 1.8.9.7)
        }
        DMRememberStageFrame(stage);
        DMFitGroupForget(DMStageBundle(stage));   // placed by hand: no longer tiled
        if (wasPan) DMSaveWindowState();
    }
}
// (1.8.8.3, GitHub #19: a title-bar drag goes past the screen's edges as on every engine; with DMA5DragFollow, defined with Aerial 5's drag)
// ---- launching an app that already has a window shows that window (either engine) ----
static BOOL DMHasWindowFor(NSString *bundleID) { return DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu ? DMStageForBundle(bundleID) != nil : DMFindMilkyWayWindow(bundleID) != nil; }
// Named only for the log line (which app or process asked for this): actually deciding whether to window it is done by target bundle id, not by who asked
// (see DMActivationNeedsIcon below — an origin-based guess turned out to have too much collateral: AirDrop, Shortcuts, a Safari link, the share sheet's
// "Open In" and a plain `uiopen` all arrive the same way an incoming call or Handoff does, with no Home Screen icon of their own behind them).
static NSString *DMOriginName(id origin) {
    for (NSString *key in @[@"bundleIdentifier", @"name", @"processName"]) {
        SEL sel = NSSelectorFromString(key);
        if (![origin respondsToSelector:sel]) continue;
        id value = ((id (*)(id, SEL))objc_msgSend)(origin, sel);
        if ([value isKindOfClass:[NSString class]] && [(NSString *)value length]) return value;
    }
    return nil;
}
// activateApplication:fromIcon:... is not only called for an icon tap: AirDrop's "open the file you just accepted" (in Sileo, for a .deb) goes through it
// too, with no icon, since it is not a Home Screen activation. Blocking every icon-less call caught that along with the two continuity bugs it was written
// for (an iMessage arriving on the iPhone opening Messages, an incoming call opening WhatsApp): both of those are apps a person would recognize by name, so
// they are named here instead, and everything else needs no icon to open as a window.
static BOOL DMActivationNeedsIcon(NSString *bundleID) {
    static NSSet *continuityProne;
    if (!continuityProne) continuityProne = [NSSet setWithArray:@[@"com.apple.MobileSMS", @"com.apple.facetime", @"com.apple.mobilephone", @"net.whatsapp.WhatsApp"]];
    return [continuityProne containsObject:bundleID];
}
// LINKS INTO WINDOWS (iPad 2 cross-test, likely the owner's "Links in window not working"): an open request that carries a URL (a link tapped in one
// app that opens another, openURL:, the engine list's GET button) was turned into "open that app as a window" and the URL was thrown away, so
// Safari came up on its last page. Now the window is opened / brought forward as before and, as soon as the app's scene is in front and its
// content is ready, the URL is handed to that scene the way SpringBoard itself does it (a UIOpenURLAction), for every engine.
static NSURL *DMPayloadURL(id options) {
    id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    id u = [(NSDictionary *)dict objectForKey:@"__PayloadURL"];
    if ([u isKindOfClass:[NSString class]]) u = [NSURL URLWithString:u];
    return [u isKindOfClass:[NSURL class]] ? u : nil;
}
static void DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) {
    // (and FrontBoard's own list for an app whose scene our settings hook has not seen yet: a Stage Manager window just opened on 16, Finder's
    //  Open With -- 1.8.8.1 B67 --, as DMSceneForBundle's other callers that wait for a starting app)
    id scene = DMSceneForBundle(bundleID) ?: DMFrontBoardSceneForBundle(bundleID);
    id settings = scene ? DMCall(scene, @"settings") : nil;
    BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground"));
    long long content = [scene respondsToSelector:NSSelectorFromString(@"contentState")] ? ((long long (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"contentState")) : 2;
    if (!scene || !fg || content < 2) {   // (a fresh launch: its scene and content come up within a second or two)
        if (attempt < 100) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDeliverURLToWindow(bundleID, url, attempt + 1); });
        else DMLog([NSString stringWithFormat:@"[openurl] %@: gave up handing over %@ (scene %d, foreground %d, content %lld)", bundleID, url.scheme, scene != nil, fg, content]);
        return;
    }
    Class actionClass = objc_getClass("UIOpenURLAction");
    SEL init = NSSelectorFromString(@"initWithURL:"), send = NSSelectorFromString(@"sendActions:");
    if (!actionClass || ![actionClass instancesRespondToSelector:init] || ![scene respondsToSelector:send]) { DMLog(@"[openurl] no way to hand a URL to a scene on this iOS"); return; }
    id action = ((id (*)(id, SEL, id))objc_msgSend)([actionClass alloc], init, url);
    ((void (*)(id, SEL, id))objc_msgSend)(scene, send, [NSSet setWithObject:action]);
    DMLog([NSString stringWithFormat:@"[openurl] %@: URL (%@) handed to its window's scene after %.1f s", bundleID, url.scheme, attempt * 0.1]);
}
// The open request's own actions (FrontBoard's "__Actions": a Spotlight result's user activity, a shortcut item and the like), handed to the
// window's scene the way the system gives them to the app it opens. The redirect to the window used to keep only the URL: a Spotlight result for
// an app that already has a window brought the window forward without the result (Settings stayed on its last page; M1 Aerial, 9 Oct, 1.4.3).
static NSArray *DMPayloadActions(id options) {
    id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[openactions] request keys %@", [[(NSDictionary *)dict allKeys] componentsJoinedByString:@","]]);
    id a = [(NSDictionary *)dict objectForKey:@"__Actions"];
    if ([a isKindOfClass:[NSSet class]]) a = [(NSSet *)a allObjects];
    if (![a isKindOfClass:[NSArray class]]) return nil;
    Class action = objc_getClass("BSAction");
    NSMutableArray *out = [NSMutableArray array];
    for (id x in (NSArray *)a) if (!action || [x isKindOfClass:action]) [out addObject:x];
    return out.count ? out : nil;
}
static void DMDeliverActionsToWindow(NSString *bundleID, NSArray *actions, int attempt) {
    id scene = DMSceneForBundle(bundleID);
    id settings = scene ? DMCall(scene, @"settings") : nil;
    BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground"));
    long long content = [scene respondsToSelector:NSSelectorFromString(@"contentState")] ? ((long long (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"contentState")) : 2;
    if (!scene || !fg || content < 2) {   // (a window coming up: its scene and content within a second or two)
        if (attempt < 100) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDeliverActionsToWindow(bundleID, actions, attempt + 1); });
        else DMLog([NSString stringWithFormat:@"[openactions] %@: gave up handing over %lu action(s)", bundleID, (unsigned long)actions.count]);
        return;
    }
    SEL send = NSSelectorFromString(@"sendActions:");
    if (![scene respondsToSelector:send]) { DMLog(@"[openactions] no way to hand actions to a scene on this iOS"); return; }
    ((void (*)(id, SEL, id))objc_msgSend)(scene, send, [NSSet setWithArray:actions]);
    NSMutableArray *names = [NSMutableArray array]; for (id x in actions) [names addObject:NSStringFromClass([x class])];
    DMLog([NSString stringWithFormat:@"[openactions] %@: %@ handed to its window's scene after %.1f s", bundleID, [names componentsJoinedByString:@","], attempt * 0.1]);
}
// Spotlight is shown by SpringBoard in an SBTransientOverlayWindow whose root is SBSpotlightTransientOverlayViewController (level 1057, above the windows).
// On: only Spotlight on that screen's scene (it shows on the one screen it was brought up on: the iPad's, or an external display's); nil: any screen.
static BOOL DMSpotlightShownOn(UIWindowScene *scene) {
    for (UIWindow *w in DMAllWindows())
        if (!w.hidden && w.alpha > 0.01 && (!scene || w.windowScene == scene) && [NSStringFromClass([w class]) isEqualToString:@"SBTransientOverlayWindow"] && [NSStringFromClass([w.rootViewController class]) isEqualToString:@"SBSpotlightTransientOverlayViewController"]) return YES;
    return NO;
}
static BOOL DMSpotlightShown(void) { return DMSpotlightShownOn(nil); }
static void DMDismissSpotlightSoon(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!DMSpotlightShown()) return;
        id sb = [UIApplication sharedApplication];
        SEL s = NSSelectorFromString(@"_toggleSearch");
        if (![sb respondsToSelector:s]) return;
        ((void (*)(id, SEL))objc_msgSend)(sb, s);
        DMLog(@"[workspace] Spotlight opened an app that has a window: Spotlight put away");
    });
}
// Cmd-Tab's list is SpringBoard's own recent-apps order, which knows nothing about windows: raising a window does not make its app the "current"
// one there, so a quick Cmd-Tab from a window kept picking that same app again (no change on the screen). When the picked app is the app of the front
// window, the next app in the list is taken instead -- a quick Cmd-Tab then goes to the app used before, as on a Mac.
static id DMCmdTabPick(id controller, id item) {   // returns the display item to switch to
    NSString *b = [item respondsToSelector:@selector(bundleIdentifier)] ? [item bundleIdentifier] : nil;
    // (a native window is the active one -- Activity Monitor or Finder in front: the app behind it is not the "current" one, picking it brings it
    //  forward, 1.7.8)
    if (DMNativeAnyActive()) return item;
    NSString *front = [DMActiveApp() bundleIdentifier];   // (the front window's app while windows are in front)
    if (!b.length || !front.length || ![b isEqualToString:front] || !DMHasWindowFor(b)) return item;
    Ivar vi = class_getInstanceVariable(object_getClass(controller), "_commandTabViewController");
    id vc = vi ? object_getIvar(controller, vi) : nil;
    Ivar li = vc ? class_getInstanceVariable(object_getClass(vc), "_recentDisplayItems") : NULL;
    NSOrderedSet *items = li ? object_getIvar(vc, li) : nil;
    if (![items isKindOfClass:[NSOrderedSet class]] || items.count < 2) return item;
    NSUInteger i = [items indexOfObject:item];
    if (i == NSNotFound) return item;
    id next = items[(i + 1) % items.count];
    NSString *nb = [next respondsToSelector:@selector(bundleIdentifier)] ? [next bundleIdentifier] : nil;
    if (!nb.length || [nb isEqualToString:b]) return item;
    DMLog([NSString stringWithFormat:@"[cmdtab] %@ is the front window already: the next app in the list, %@, is taken", b, nb]);
    if (!DMHasWindowFor(nb)) {   // (an app without a window: SpringBoard opens it itself from its own selection, which must be that app)
        Ivar si = class_getInstanceVariable(object_getClass(vc), "_selectedIndex");
        if (si) *(NSUInteger *)((uint8_t *)(__bridge void *)vc + ivar_getOffset(si)) = (i + 1) % items.count;
    }
    return next;
}
#include "SBLaunchRule.h"   // (which launches and open requests become the window launch: plain C, Mac test tools/test-sblaunch.sh)
#if DEBUG
// (debug: what SpringBoard says of the lock and the Cover Sheet at a moment, the trigger lockread and at each open request)
static NSString *DMLockRead(void) {
    id lm = DMSBManager("SBLockScreenManager"), cs = DMSBManager("SBCoverSheetPresentationManager");
    return [NSString stringWithFormat:@"isUILocked %@, lockScreenActive %@ | Cover Sheet presented %@ visible %@ visibleNotLeaving %@ transitioning %@ dismissedSinceKeybag %@ | screen off %d, off since back %d, no passcode %d",
        DMBoolStr(lm, @"isUILocked"), DMBoolStr(lm, @"isLockScreenActive"), DMBoolStr(cs, @"isPresented"), DMBoolStr(cs, @"isVisible"), DMBoolStr(cs, @"isVisibleAndNotDisappearing"), DMBoolStr(cs, @"isTransitioning"),
        DMBoolStr(cs, @"hasBeenDismissedSinceKeybagLock"), gDMScreenOff, gDMOffSinceBack, DMNoPasscodeSet()];
}
#endif
// What Fit's question held for its launch when the screen went off (DMShowSidePrompt: SBLaunchRule.h MSBDFitLaunchWaitsForBack): it runs as the user is back, with the unlock's window follow-ups, a moment
// after the Cover Sheet starts to leave (0.4 s, as Zetsu's windows); the screen off again by then (a lock right after the unlock): it waits for the next time back (not the lock's reading: the
// Cover Sheet still reads as shown for its dismissal then, up to 2 s, and no other cue would come).
static NSMutableArray<dispatch_block_t> *gDMHeldForBack;
static BOOL DMLaunchWaitsForBack(BOOL heldLaunch) { return MSBDFitLaunchWaitsForBack(heldLaunch, gDMScreenOff, gDMOffSinceBack, DMLockUp(DMSBManager("SBLockScreenManager"))); }
static void DMHoldUntilBack(dispatch_block_t go) {
    if (!gDMHeldForBack) gDMHeldForBack = [NSMutableArray array];
    [gDMHeldForBack addObject:[go copy]];
}
static void DMRunHeldForBack(void) {
    if (!gDMHeldForBack.count) return;
    NSArray<dispatch_block_t> *held = gDMHeldForBack;
    gDMHeldForBack = nil;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMLog([NSString stringWithFormat:@"[aerial] back after the screen was off: %lu launch(es) Fit's question held", (unsigned long)held.count]);
        for (dispatch_block_t go in held) { if (gDMScreenOff || gDMOffSinceBack) DMHoldUntilBack(go); else go(); }
    });
}
// The Cover Sheet still fully down at a window launch from an open request (-isUILocked NO with it: a wake with no passcode has read so, M1 7 Oct; SpringBoard's own open is not asked then, so nothing
// else would put it away). Already leaving (the second step of a tap in Notification Center or on the Lock Screen, SBLaunchRule.h): nothing to do.
static void DMCoverSheetPutAway(NSString *bundleID) {
    id cs = DMSBManager("SBCoverSheetPresentationManager");
    SEL sel = NSSelectorFromString(@"setCoverSheetPresented:animated:withCompletion:");
    if (![DMBoolStr(cs, @"isPresented") isEqualToString:@"Y"] || ![cs respondsToSelector:sel]) return;
    DMLog([NSString stringWithFormat:@"[workspace] %@ goes to its window: the Cover Sheet put away", bundleID]);
    ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(cs, sel, NO, YES, nil);
}
%group WindowLaunch
// Launching an app that has a window: show the window instead. Icons (Home Screen, Dock) and code that opens apps go through these.
%hook SBUIController
- (void)activateApplication:(id)app fromIcon:(id)icon location:(id)location activationSettings:(id)settings actions:(id)actions {
    NSString *bundleID = [app bundleIdentifier];
    if (icon || !DMActivationNeedsIcon(bundleID)) {
        BOOL was = gIconTapLaunch; gIconTapLaunch = icon != nil;   // (only an icon tap brings the covered full-screen app forward, DMBringFullScreenAppForward)
        BOOL done = DMWindowedLaunch(bundleID);
        gIconTapLaunch = was;
        if (done) return;
    }
    // A second icon tap while the app's Zetsu window is still coming up (a cold start takes 1-2 s with nothing on screen yet, so a second tap is
    // natural): it used to fall through to the normal full-screen launch (the 4 s "our own launch" pass above), and the app then ran full screen AND
    // in its new window at once -- YouTube on the iPad 2 came up as a full-screen app sized like its window, black below, the screen turned. Zetsu's
    // own launch calls never come through here (it uses -launchApplicationWithIdentifier:suspended:), so with an icon this is always the person.
    if (icon && bundleID.length && !gForceFullScreenLaunch && DMActiveEngine() == DMEngineZetsu && !DMZetsuWindowFor(bundleID)
        && gWindowLaunchUntil[bundleID] && CACurrentMediaTime() < gWindowLaunchUntil[bundleID].doubleValue && !DMTestFlag("/tmp/msb-zetsu-nodoubletap")) {
        DMLog([NSString stringWithFormat:@"[windowed] %@: another icon tap while its Zetsu window is still opening: ignored (not opened full screen too)", bundleID]);
        return;
    }
    %orig;
    // (an app opened FULL SCREEN from an icon while the App Library shows -- one of its own icons, or the Dock over it: the App Library closes too,
    //  as Launchpad on a Mac closes whatever the app opens as. The windowed launches close it in DMWindowedLaunch; left up under a full-screen app,
    //  it was still there at Home, the windows faded away behind it -- seen with Zetsu on 16.7.7)
    if (icon && DMLibraryVisible()) DMDismissLibraryForWindow(bundleID);
}
%end
// Opens that come from outside SpringBoard (LaunchServices, links, Spotlight, notifications) arrive as workspace requests.
%hook SBMainWorkspace
- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {
    NSString *bundleID = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);   // on 15.6.1 the request is the bundle id itself
    // The origin alone is not a reliable sign of "a person did this": AirDrop, Shortcuts, a link tapped in Safari, the share sheet's "Open In" and a plain
    // `uiopen` from a shell all go through LaunchServices (origin "lsd") or another system process the same way an incoming call or Handoff does, and
    // blocking every one of those left AirDrop unable to open Sileo windowed. So only the few apps a person would actually recognize by name — the ones
    // that opened unasked for on their own (an iMessage arriving on the iPhone, an incoming call) — are excluded here, whatever opened them.
    // An app that IS a window already comes forward as that window regardless: opening it full screen would give the full-screen app its window's scene
    // size (the rest of the screen stays black).
    // A request from sharingd -- AirDrop's "open with", the share sheet's Open in <App> -- is an open like any other (1.8.8.1 B67, SBLaunchRule.h): the
    // file it hands the app is the request's URL, a copy in the app's own Inbox, and the window launch below hands that URL to the window's scene with
    // the request's actions. Let through untouched since 0.26.20, when this path knew only the bundle id and an AirDropped file was lost, it opened
    // every app the share sheet opened full screen (TrollStore with an .ipa from Reynard's share sheet, M1 Aerial, 21 Nov).
    NSString *originName = DMOriginName(origin);
    // A BACKGROUND launch (Background App Refresh from dasd, or any request asking to start suspended) is not an open: nothing may appear or come
    // forward. Seen on the iPad 2: dasd launched Reddit in the background during a respring's window restore; it became a window, and 10 s
    // later a second background request brought that window to the front.
    BOOL background = MSBDOpenRequesterIsBackground(originName.UTF8String);
    {
        id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
        if ([dict isKindOfClass:[NSDictionary class]] && [[(NSDictionary *)dict objectForKey:@"__ActivateSuspended"] respondsToSelector:@selector(boolValue)] && [[(NSDictionary *)dict objectForKey:@"__ActivateSuspended"] boolValue]) background = YES;
        if (background) DMLog([NSString stringWithFormat:@"[workspace] background launch options: %@", [[[dict description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] substringToIndex:MIN([[dict description] length], (NSUInteger)300)]]);
    }
    BOOL hasWindow = !background && bundleID.length && (DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID));   // (a window on another desktop: its desktop comes, MacSwitcher.h)
    BOOL windowable = !background && bundleID.length && !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID);
    BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager"));   // (SpringBoard's own open asks for the unlock first, and makes this call again with the UI unlocked: SBLaunchRule.h)
#if DEBUG
    if (DMTestFlag("/tmp/msb-open-locked-asbuilt")) locked = DMLockUp(DMSBManager("SBLockScreenManager")) || DMCoverSheetShown();   // (debug: as before the code review's finding, to compare)
    DMLog([NSString stringWithFormat:@"[workspace] at the request: %@ -> locked %d", DMLockRead(), locked]);
#endif
    DMLog([NSString stringWithFormat:@"[workspace] open request for %@ (%@) from %@ (%@)", bundleID, NSStringFromClass([request class]), originName ?: NSStringFromClass([origin class]), background ? @"a background launch: left alone"
        : ((hasWindow || windowable) && locked ? @"locked: SpringBoard's own open, for the unlock" : (hasWindow ? @"its window comes forward" : (windowable ? @"opens as a window" : @"left alone")))]);
    if (bundleID.length && MSBDSBOpenToWindow(background, gForceFullScreenLaunch, locked, hasWindow, windowable) && DMCallCompletion(result)) {
        DMWindowedLaunch(bundleID);   // an existing window is shown, otherwise the app opens as a window (Open Apps as Windows)
        DMCoverSheetPutAway(bundleID);
        // Keyboard Phase (iPad 2, iOS 16): a Spotlight result (Return with a hardware keyboard, or a tap) that opens an app with a window left Spotlight
        // open on top of that window -- SpringBoard only puts Spotlight away as part of a real app launch, which this path replaces. So it is put away here.
        if ([originName isEqualToString:@"com.apple.Spotlight"] || [originName isEqualToString:@"Spotlight"]) DMDismissSpotlightSoon();
        NSURL *url = DMPayloadURL(options);
        NSArray *actions = DMPayloadActions(options);
        if (url || actions) {   // (with Fit's question up the app starts after the answer: they start then, FitPlan.h)
            void (^deliver)(void) = ^{ if (url) DMDeliverURLToWindow(bundleID, url, 0); if (actions) DMDeliverActionsToWindow(bundleID, actions, 0); };
            if (DMTestFlag("/tmp/msb-open-hands-over-at-once") || !MSBDFitHoldAfterLaunch(gSidePromptCtx, bundleID, deliver)) deliver();   // (debug: as before the code review's finding, to compare)
        }
        return;
    }
    %orig;
}
%end
// Keyboard Phase (iPad 2, iOS 16, hardware keyboard): Cmd-Tab to an app that has a window opened that app FULL SCREEN (Aerial dropped its window and
// the other windows went behind it). Like on a Mac, Cmd-Tab now brings that app's window to the front instead; apps without a window switch as before.
%hook SBCommandTabController
- (void)viewController:(id)vc selectedApplicationWithDisplayItem:(id)item {
    id pick = DMCmdTabPick((id)self, item);
    // (the next app in the list taken can be Activity Monitor's item, used just before the front window's app: its window comes forward -- never
    //  SpringBoard's launch of a bundle that is no app, whichever of the two hooks of this call runs first, 1.7.8)
    if (MSBDActMonCmdTabPicked((id)self, pick)) return;
    DMNativeStepBack(@"an app picked in Command-Tab");   // (an app comes forward over the native windows, as from the Dock)
    NSString *b = [pick respondsToSelector:@selector(bundleIdentifier)] ? [pick bundleIdentifier] : nil;
    // (a window on another Mac Switcher desktop too: its desktop comes, as from the Dock and the open requests -- Aerial's DMHasWindowFor sees the
    //  current desktop only, so Cmd-Tab opened the app full screen here while its window waited there; Zetsu and MilkyWay4 found it, 1.4.5)
    if (b.length && (DMHasWindowFor(b) || DMMSWWindowElsewhere(b))) {
        DMLog([NSString stringWithFormat:@"[cmdtab] %@ has a window: its window comes forward (not full screen)", b]);
        if ([(id)self respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)((id)self, @selector(dismiss));
        dispatch_async(dispatch_get_main_queue(), ^{ DMWindowedLaunch(b); });
        return;
    }
    %orig(vc, pick);
}
- (void)launchCurrentSelectedApplication {
    id vc = nil; Ivar iv = class_getInstanceVariable(object_getClass((id)self), "_commandTabViewController"); if (iv) vc = object_getIvar((id)self, iv);
    id item = DMCmdTabSelectedItem(vc);
    id pick = DMCmdTabPick((id)self, item);
    if (MSBDActMonCmdTabPicked((id)self, pick)) return;   // (Activity Monitor's item, as above)
    if (item) DMNativeStepBack(@"an app picked in Command-Tab");   // (an app comes forward over the native windows, as from the Dock)
    NSString *b = [pick respondsToSelector:@selector(bundleIdentifier)] ? [pick bundleIdentifier] : nil;
    if (b.length && (DMHasWindowFor(b) || DMMSWWindowElsewhere(b))) {   // (on another desktop too, as above)
        DMLog([NSString stringWithFormat:@"[cmdtab] %@ has a window: its window comes forward (not full screen; launchCurrentSelectedApplication)", b]);
        if ([(id)self respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)((id)self, @selector(dismiss));
        dispatch_async(dispatch_get_main_queue(), ^{ DMWindowedLaunch(b); });
        return;
    }
    %orig;
}
%end
%hook SpringBoard
- (BOOL)launchApplicationWithIdentifier:(id)identifier suspended:(BOOL)suspended {
    extern BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine);
    extern BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine);
    extern const char *DMSBLaunchEngineFrom(void *caller);
    void *ra = __builtin_return_address(0);
    const char *engine = DMSBLaunchEngineFrom(ra);   // (the engine making the call, also through another tweak's hook of it: SBLaunchRule.h)
    if ([identifier isKindOfClass:[NSString class]] && DMSwallowZetsuRelaunch(identifier, engine)) return YES;
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static int told = 0;
        Dl_info di;
        if (told < 80 && ra && dladdr(ra, &di) && di.dli_fname) { told++; DMLog([NSString stringWithFormat:@"[sblaunch] launch call for %@ (suspended %d) from %s +0x%lx, engine %s", identifier, suspended, strrchr(di.dli_fname, '/') ? strrchr(di.dli_fname, '/') + 1 : di.dli_fname, (unsigned long)((uintptr_t)ra - (uintptr_t)di.dli_fbase), engine ? (strrchr(engine, '/') ? strrchr(engine, '/') + 1 : engine) : "none"]); }
    }
    // (another tweak's launcher, our Today View's notification rows: as every other launch with a window engine -- DMSBLaunchOpensWindow)
    if ([identifier isKindOfClass:[NSString class]] && DMSBLaunchOpensWindow(identifier, suspended, engine)) return YES;
    return %orig;
}
%end
%end
// WhatsApp straight into a Zetsu window (iPad 2): Zetsu opens a window by calling -[SpringBoard launchApplicationWithIdentifier:suspended:] and then
// calls it AGAIN about every 0.38 s until the app's scene is ready. For a multi-window app every such call makes a brand-new scene (and a saved scene
// session): 92 WhatsApp scenes after 40 s (probe scenes_/scenecreate_), which the app then has to bring up one by one -- a slower start, so more
// retries (13 s before anything showed; our 6 s empty-window rescue then opened it full screen), and ~4,000 saved sessions piled up over time.
// So while Zetsu is our engine, a repeat of Zetsu's own call for the same multi-window app within 1.5 s of the previous one, with no window for it
// yet, is answered "launched" without asking SpringBoard again: the app keeps the one scene the first call made. The first call of every burst goes
// through, so opening the app again later is unaffected. Kill switch /tmp/msb-zetsu-norelaunchdedupe (debug builds).
static BOOL DMAppSupportsMultipleScenes(NSString *bundleID) {
    static NSMutableDictionary<NSString *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSNumber *known = cache[bundleID];
    if (known) return known.boolValue;
    NSURL *url = nil; @try { url = [DMProxyForBundle(bundleID) valueForKey:@"bundleURL"]; } @catch (id e) {}
    NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    if (!info) return NO;
    id manifest = info[@"UIApplicationSceneManifest"];
    id multi = [manifest isKindOfClass:[NSDictionary class]] ? manifest[@"UIApplicationSupportsMultipleScenes"] : nil;
    BOOL yes = [multi respondsToSelector:@selector(boolValue)] && [multi boolValue];
    cache[bundleID] = @(yes);
    return yes;
}
BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine) {
    if (!bundleID.length || DMActiveEngine() != DMEngineZetsu || DMTestFlag("/tmp/msb-zetsu-norelaunchdedupe")) return NO;
    if (!engine || !strstr(engine, "/Zetsu.dylib")) return NO;   // only Zetsu's own calls (engine: DMSBLaunchEngineFrom's, the engine making the call)
    static NSMutableDictionary<NSString *, NSNumber *> *lastCall, *swallowed, *burstStart;
    if (!lastCall) { lastCall = [NSMutableDictionary dictionary]; swallowed = [NSMutableDictionary dictionary]; burstStart = [NSMutableDictionary dictionary]; }
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *prev = lastCall[bundleID];
    lastCall[bundleID] = @(now);
    BOOL repeat = prev && now - prev.doubleValue < 1.5;
    if (!repeat) {
        if ([swallowed[bundleID] intValue] > 0) DMLog([NSString stringWithFormat:@"[zetsu] %@: %d repeated launch calls were not passed on (one scene kept)", bundleID, [swallowed[bundleID] intValue]]);
        swallowed[bundleID] = @0;
        burstStart[bundleID] = @(now);
        swallowed[[bundleID stringByAppendingString:@"#warm"]] = @NO;   // (a new burst may use the fallback again)
        return NO;
    }
    if (DMZetsuWindowFor(bundleID) || !DMAppSupportsMultipleScenes(bundleID)) return NO;
    int n = [swallowed[bundleID] intValue] + 1; swallowed[bundleID] = @(n);
    if (n == 1) DMLog([NSString stringWithFormat:@"[zetsu] %@: Zetsu asks to launch it again (%.2f s later): not passed on, so the app keeps one scene", bundleID, now - prev.doubleValue]);
    // Loop guard: still asking 2 s after its first call, with no window -- the app does not come up in a window this way (WhatsApp); the known-good
    // path takes over once per burst: full screen first, then into a window (DMZetsuWarmStart).
    if (now - [burstStart[bundleID] doubleValue] >= 2.0 && ![swallowed[[bundleID stringByAppendingString:@"#warm"]] boolValue]) {
        swallowed[[bundleID stringByAppendingString:@"#warm"]] = @YES;
        extern void DMZetsuWarmStart(NSString *bundleID, NSString *why);
        dispatch_async(dispatch_get_main_queue(), ^{ DMZetsuWarmStart(bundleID, @"Zetsu's launch keeps repeating with no window after 2 s"); });
    }
    return YES;
}
// -[SpringBoard launchApplicationWithIdentifier:suspended:] with Aerial, Zetsu or MilkyWay4: the call another tweak's launcher makes (GitHub #10:
// InstaLauncher 2) and our Today View's notification rows. It opened the app full screen -- over its window, when it had one -- where every other
// launch brings the app's window forward or opens the app as a window: now one of those launches, the same decision as an open request from
// outside (SBMainWorkspace's hook). Which calls: SBLaunchRule.h (not in the background, not our own full-screen launch, never an engine's own).
static const char *DMSBLaunchImageOf(const void *a) { Dl_info di; return a && dladdr(a, &di) ? di.dli_fname : NULL; }
// The engine making the call (SBLaunchRule.h MSBDSBLaunchEngineCaller), up the callers of the hook from its return address: found in the call
// stack wherever this was inlined (arm64e: without its signature, as backtrace gives the frames), else that caller alone (as before 1.8.0's
// review). NULL: no engine's call.
const char *DMSBLaunchEngineFrom(void *caller) {
    static const char *ours;
    if (!ours) ours = DMSBLaunchImageOf((const void *)DMSBLaunchEngineFrom);
    caller = ptrauth_strip(caller, ptrauth_key_return_address);
    void *stack[kMSBDSBLaunchCallerDepth + 4];
    int n = backtrace(stack, kMSBDSBLaunchCallerDepth + 4), i = 0;
    while (i < n && stack[i] != caller) i++;
    if (i == n) { stack[0] = caller; i = 0; n = 1; }
    return MSBDSBLaunchEngineCaller(stack + i, n - i, DMSBLaunchImageOf, ours);
}
BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine) {
    if (!bundleID.length || !pthread_main_np() || DMTestFlag("/tmp/msb-sblaunch-asbuilt")) return NO;   // (debug: SpringBoard's launch as built)
    BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager")) || DMCoverSheetShown();   // (SpringBoard's own launch asks for the unlock first)
    if (!MSBDSBLaunchToWindow(suspended, gForceFullScreenLaunch, locked, DMSMEngine(), DMActiveEngine() != DMEngineNone, engine)) return NO;
    BOOL hasWindow = DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID);   // (a window on another desktop: its desktop comes, MacSwitcher.h)
    BOOL windowable = !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID);
    if (!hasWindow && !windowable) return NO;
    BOOL done = DMWindowedLaunch(bundleID);
    if (done) DM_FEATURE_MARK("sb-launch-window");
    DMLog([NSString stringWithFormat:@"[sblaunch] %@: SpringBoard's launch call %@", bundleID, !done ? @"-- opened as SpringBoard opens it" : hasWindow ? @"brings its window forward" : @"opens it as a window"]);
    return done;
}
// The known-good way into a window for an app that does not come up in one when started in the background (WhatsApp with Zetsu): it is opened full
// screen behind a still picture of the screen, and once it is in front and has had a moment to draw, the usual full screen -> window transition runs
// (DMSendToWindow: the app goes home, Zetsu's window opens, the picture shrinks into it). Apps that needed this go this way straight away for the rest
// of the session (DMZetsuLaunch). If the app never comes to the front (15 s), the picture goes and the app stays wherever it is.
NSMutableSet<NSString *> *gZetsuWarmStartApps = nil;
void DMZetsuWarmStart(NSString *bundleID, NSString *why) {
    static NSMutableSet<NSString *> *busy;
    if (!busy) busy = [NSMutableSet set];
    if (!bundleID.length || [busy containsObject:bundleID] || DMZetsuWindowFor(bundleID)) return;
    [busy addObject:bundleID];
    if (!gZetsuWarmStartApps) gZetsuWarmStartApps = [NSMutableSet set];
    [gZetsuWarmStartApps addObject:bundleID];
    DMLog([NSString stringWithFormat:@"[zetsu] %@: %@ -- opening it full screen first (behind a picture of the screen), then into a window", bundleID, why]);
    DMCoverShowFor(16.0);
    DMOpenFullScreen(bundleID);
    CFTimeInterval began = CACurrentMediaTime();
    // as soon as it is in front and has drawn its first frame (FrontBoard's content state, checked every display frame; was a fixed 0.8 s)
    extern void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
    DMWhenAppDrawn(bundleID, YES, 15.0, ^(BOOL drawn) {
        [busy removeObject:bundleID];
        if (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) { DMLog([NSString stringWithFormat:@"[zetsu] %@: never came to the front (15 s): left as it is", bundleID]); DMCoverFadeOut(0.0); return; }
        UIWindow *zw = DMZetsuWindowFor(bundleID);
        DMLog([NSString stringWithFormat:@"[zetsu] %@: in front and %@ after %.2f s, now into a window (%@)", bundleID, drawn ? @"drawn" : @"(no first-frame signal)", CACurrentMediaTime() - began, zw ? @"Zetsu already made one" : @"the usual transition"]);
        if (zw) {
            DMMinimize(); DMZetsuSurface(zw); DMShrinkCoverInto(zw);
            // (iPad 2: Safari's window was surfaced before the Home press had finished, and the press then left it minimized -- the app opened
            // nowhere. Checked again once the press is over.)
            __weak UIWindow *weakZW = zw;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIWindow *w2 = weakZW;
                if (w2 && DMStageMinimized(w2) && ![objc_getAssociatedObject(w2, kStageClosingKey) boolValue]) {
                    DMLog([NSString stringWithFormat:@"[zetsu] %@: the Home press left its new window minimized: shown again", bundleID]);
                    DMZetsuSurface(w2);
                }
            });
            return;
        }
        DMSendToWindow(bundleID);
    });
}
// iPadOS's own App Switcher (the Mac Switcher off, or its "Show App Switcher" once): the card of an app that has one of our windows brings that
// window forward, as Cmd-Tab (above) and the Dock do -- nothing goes full screen (KT, 26 Oct; 1.5.2 item 11). SpringBoard opened the app full screen
// from its card, under or over its own window, and our window rules took that full-screen scene for the window's: Zetsu's turned the screen to
// portrait on iPadOS 16 until Home, Aerial's for about a second until Aerial closed its window (iPad 2, 16.7.7). The tap is taken at its source,
// before SpringBoard builds any transition (-[SBFluidSwitcherViewController didSelectContainer:modifierFlags:] on 16, -didSelectContainer: on 15:
// the card's container, as its own tap hands it over): the App Switcher closes by its own toggle (back to what was on screen under it) and the
// app's window comes forward (DMWindowedLaunch, Cmd-Tab's path). On iPadOS 15 an app opened straight into a window has no card; one that was
// full screen first keeps its card when it becomes a window (M1, 15.6.1), and that card comes here.
// No window is closed on the way (closing Zetsu's window while SpringBoard opens its app crashed SpringBoard in a 1.5.2 test build: Zetsu's freed
// controller still observed the app's scene). Cards of apps without a window open full screen as before; the Stage Manager engine is not a window
// engine here (DMActiveEngine): its card joins the desktop (SMDesktop.h).
static void (*o_DMCardSelect)(id, SEL, id, long long);
static void (*o_DMCardSelect15)(id, SEL, id);
// (a card of ONE app only: a Split View card -- Safari | Notes -- opens both apps, which our window path cannot do; it goes iPadOS's way, whichever of
//  its apps has a window. Judged by its first app, Notes never opened and the original was never called -- code review CR9)
static NSString *DMCardWindowApp(id container) {   // (the app of a one-app card when it has one of our windows; else nil)
    SEL al = NSSelectorFromString(@"appLayout");
    id layout = [container respondsToSelector:al] && DMSMSigOK(container, al, DMSMSigObj(), "appLayout") ? ((id (*)(id, SEL))objc_msgSend)(container, al) : nil;
    if (!DMSMIsStage(layout)) return nil;
    SEL items = NSSelectorFromString(@"allItems");
    id list = [layout respondsToSelector:items] && DMSMSigOK(layout, items, DMSMSigObj(), "allItems") ? ((id (*)(id, SEL))objc_msgSend)(layout, items) : nil;
    if (![list isKindOfClass:[NSArray class]] || [(NSArray *)list count] != 1) {
        if ([list isKindOfClass:[NSArray class]] && [(NSArray *)list count] > 1) DMLog([NSString stringWithFormat:@"[appswitcher] a card of %lu apps (Split View): iPadOS's own way", (unsigned long)[(NSArray *)list count]]);
        return nil;
    }
    NSString *b = DMSMItemBundle([(NSArray *)list firstObject]);
    if (!b.length || DMActiveEngine() == DMEngineNone) return nil;
    return DMHasWindowFor(b) || DMMSWWindowElsewhere(b) ? b : nil;
}
// iPadOS's MAIN App Switcher -- its content view controller, the one a card tap in it reaches -- and whether it shows. SBFluidSwitcherViewController
// also serves the floating switcher (Slide Over's): a card there is never ours to take, and closing "the App Switcher" there toggled the main one
// open and swallowed the tap (1.5.2 logic test L4). 15: SBMainSwitcherViewController itself; 16+: the coordinator's SBSwitcherController for the
// iPad's scene (16.7.7: -isMainSwitcherVisible and -isFloatingSwitcherVisible live there, the coordinator has only -isAnySwitcherVisible).
static id DMMainSwitcherController(void) {
    id c = DMSwitcherController();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if (![c respondsToSelector:forScene]) return c;
    UIWindowScene *scene = MSBDMainWindowScene();
    return scene && DMSMSigOK(c, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:") ? ((id (*)(id, SEL, id))objc_msgSend)(c, forScene, scene) : nil;
}
static id DMMainSwitcherContent(void) {
    id sc = DMMainSwitcherController();
    SEL content = NSSelectorFromString(@"contentViewController");
    return [sc respondsToSelector:content] && DMSMSigOK(sc, content, DMSMSigObj(), "contentViewController") ? ((id (*)(id, SEL))objc_msgSend)(sc, content) : nil;
}
static BOOL DMMainSwitcherVisible(void) {   // (NO when it cannot be read: the card then goes iPadOS's way)
    id sc = DMMainSwitcherController();
    SEL main = NSSelectorFromString(@"isMainSwitcherVisible");
    return [sc respondsToSelector:main] && DMSMSigOK(sc, main, DMSMExpect(@encode(BOOL), NULL), "isMainSwitcherVisible") && ((BOOL (*)(id, SEL))objc_msgSend)(sc, main);
}
// iPadOS 18's toggle of its main App Switcher: the 15 (view controller) and 16/17 (coordinator, per scene) noninteractive toggles are gone; the
// main scene's SBSwitcherController has -toggleMainSwitcherWithSource:animated: (B28@0:8q16B24 on 18.5). YES only when it is there with that
// shape (nothing is called by the check); *ok then has its answer when asked to toggle (doIt).
static BOOL DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok) {
    if (ok) *ok = NO;
    if (objc_getClass("SBMainSwitcherViewController")) return NO;   // (15: its own call)
    id sc = DMMainSwitcherController();
    SEL t18 = NSSelectorFromString(@"toggleMainSwitcherWithSource:animated:");
    if (!sc || [sc isKindOfClass:objc_getClass("SBMainSwitcherControllerCoordinator")] || ![sc respondsToSelector:t18]
        || !DMSMSigOK(sc, t18, DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), NULL), "toggleMainSwitcherWithSource:animated:")) return NO;
    if (!doIt) return YES;
    @try { BOOL r = ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(sc, t18, source, YES); if (ok) *ok = r; }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[appswitcher] iPadOS 18's switcher toggle failed: %@", e.reason]); }
    return YES;
}
static BOOL DMCloseStockSwitcher(void) {   // (iPadOS's App Switcher closes by its own toggle: 15 the view controller's, 16/17 the coordinator's for the scene, 18 the scene's switcher controller's)
    if (!DMMainSwitcherVisible()) return NO;   // (the MAIN one: its toggle would open it when only the floating one shows -- L4)
    BOOL ok = NO;
    @try {
        Class vc = objc_getClass("SBMainSwitcherViewController"), co = objc_getClass("SBMainSwitcherControllerCoordinator");
        id c = DMSwitcherController();
        SEL t15 = NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:"), t16 = NSSelectorFromString(@"toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:");
        if (vc && [c isKindOfClass:vc] && [c respondsToSelector:t15] && DMSMSigOK(c, t15, DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), NULL), "toggleMainSwitcherNoninteractivelyWithSource:animated:"))
            ok = ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(c, t15, 1, YES);
        else if (co && [c isKindOfClass:co] && [c respondsToSelector:t16] && DMSMSigOK(c, t16, DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), @encode(id), NULL), "toggleMainSwitcherNoninteractivelyWithSource:animated:windowScene:")) {
            id scene = DMStatusBarWindow().windowScene;
            if ([scene isKindOfClass:[UIWindowScene class]]) ok = ((BOOL (*)(id, SEL, long long, BOOL, id))objc_msgSend)(c, t16, 1, YES, scene);
        }
        else DMToggleMainSwitcher18(YES, 1, &ok);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[appswitcher] closing iPadOS's App Switcher failed: %@", e.reason]); ok = NO; }
    return ok;
}
static BOOL DMCardTakes(id switcher, id container) {   // (YES: the card's app has a window -- the App Switcher closed, the window comes forward)
    NSString *b = nil;
    @try {
        // (a card of another switcher -- Slide Over's floating one, which may be the same view controller in another mode --, or the main App
        //  Switcher not showing or not readable: iPadOS's own way)
        id main = DMMainSwitcherContent();
        BOOL shown = main && switcher == main && DMMainSwitcherVisible();
        if (!shown) {
            if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[appswitcher] a card in %@, not iPadOS's main App Switcher (main %@, shown %d): iPadOS's own way", NSStringFromClass([switcher class]), main ? (switcher == main ? @"this one" : NSStringFromClass([main class])) : @"not readable", DMMainSwitcherVisible()]);
            return NO;
        }
        b = DMCardWindowApp(container);
    } @catch (NSException *e) { b = nil; }
    if (!b.length || DMTestFlag("/tmp/msb-card-fullscreen")) return NO;   // (debug flag: the card as iPadOS has it, to compare)
    if (!DMCloseStockSwitcher()) {
        DMLog([NSString stringWithFormat:@"[appswitcher] the card of %@ has a window, but the App Switcher could not be closed here: iPadOS's own way", b]);
        return NO;
    }
    DM_FEATURE_MARK("app-switcher-card-window-forward");
    DMLog([NSString stringWithFormat:@"[appswitcher] the card of %@, which has a window: the App Switcher closes and its window comes forward (as Cmd-Tab), not full screen", b]);
    dispatch_async(dispatch_get_main_queue(), ^{ DMWindowedLaunch(b); });
    return YES;
}
static void DMCardSelect(id self, SEL _cmd, id container, long long flags) { if (!DMCardTakes(self, container)) o_DMCardSelect(self, _cmd, container, flags); }
static void DMCardSelect15(id self, SEL _cmd, id container) { if (!DMCardTakes(self, container)) o_DMCardSelect15(self, _cmd, container); }
static void DMHookSwitcherCards(void) {
    Class c = objc_getClass("SBFluidSwitcherViewController");
    SEL s16 = NSSelectorFromString(@"didSelectContainer:modifierFlags:"), s15 = NSSelectorFromString(@"didSelectContainer:");
    Method m16 = c ? class_getInstanceMethod(c, s16) : NULL, m15 = c ? class_getInstanceMethod(c, s15) : NULL;
    if (m16 && [DMSMSigOfMethod(m16) isEqualToString:DMSMExpect(@encode(void), @encode(id), @encode(long long), NULL)]) MSHookMessageEx(c, s16, (IMP)DMCardSelect, (IMP *)&o_DMCardSelect);
    else if (m15 && [DMSMSigOfMethod(m15) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) MSHookMessageEx(c, s15, (IMP)DMCardSelect15, (IMP *)&o_DMCardSelect15);
    if (!o_DMCardSelect && !o_DMCardSelect15) { DMLog(@"[appswitcher] iPadOS's App Switcher cards are not as expected here: a card opens its app iPadOS's way"); return; }
    DMLog([NSString stringWithFormat:@"[appswitcher] a card of an app that has a window brings its window forward (as Cmd-Tab; %@)", o_DMCardSelect ? @"16+" : @"15"]);
}
static BOOL gLaunchHooked = NO;
// Asked again every 2 s for 30 s, like the engines' own hooks (DMTryHookAerial): the engine can be "none" for the first seconds after a quick
// respring (Aerial 5.0's crash-loop guard decides once SpringBoard is 6 s old), and the one try at 3 s then left this SpringBoard without its launch
// hooks -- no window for an app opened from the Dock, Cmd-Tab or an App Switcher card -- until the next respring (M1, 26 Oct, a second respring
// 14 s after the first: "[engine] active engine changed 0 -> 2" at 6 s, no "launch hooks installed").
static void DMTryHookWindowLaunch(int attempt) {
    if (gLaunchHooked) return;
    if (DMActiveEngine() == DMEngineNone) {
        if (attempt < 15) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTryHookWindowLaunch(attempt + 1); });
        return;
    }
    gLaunchHooked = YES;
    %init(WindowLaunch);
    DMLog(@"[engine] launch hooks installed (an app that has a window opens that window)");
    DMSMSwipeHookInstall();
    DMHookSwitcherCards();
}

// MilkyWay4, Settings (the A2 report: "content STILL not caught up after 4s", the window kept its old, wider layout, clipped): an app that
// declares UIRequiresFullScreen (Settings does) is not treated as resizable by SpringBoard, so a smaller scene frame never reached its layout.
// MilkyWay's own answer is its per-app "Force resize and rotate" list (isMedusa), which we empty while it is our engine; Aerial answers it for
// every app by replacing -[SBApplication isMedusaCapable] (hookedby_Aerial). Same here, but only for an app that is in a MilkyWay window, so a
// full-screen app is exactly as before. Kill switch: /tmp/msb-mw-nomedusa (read when SpringBoard starts).
// Measured (M1, Phase 2b): the answer only matters when the app process STARTS (UIKit then decides whether its windows follow the scene's size);
// asking "is it in a window" at that moment said no (the window is made a moment later), so, like Aerial, every app counts as resizable while
// MilkyWay4 or Zetsu is our engine. Full-screen apps are unchanged (a full-screen scene is the screen's size anyway). Result: Settings, a
// UIRequiresFullScreen app, got a 834 x 1194 window inside a 412 x 528 scene (clipped two-column layout) before, and collapses like under Aerial after.
%group EngineMedusa
%hook SBApplication
- (BOOL)isMedusaCapable {
    BOOL orig = %orig;
    DMEngine e = DMActiveEngine();
    return (e == DMEngineMilkyWay || e == DMEngineZetsu) ? YES : orig;
}
%end
%end
// ---- launching an app that already has a window shows that window (either engine) ----

// SBApplication has no -pid on 15.6.1, so ask FrontBoard's process manager instead.
static int DMPidForApp(SBApplication *app) {
    SEL pidSel = NSSelectorFromString(@"pid");
    if ([app respondsToSelector:pidSel]) return ((int (*)(id, SEL))objc_msgSend)(app, pidSel);
    NSString *bid = [app bundleIdentifier];
    id manager = DMCall(objc_getClass("FBProcessManager"), @"sharedInstance");
    for (id process in (NSArray *)DMCall(manager, @"allApplicationProcesses")) {
        if (![[DMCall(process, @"bundleIdentifier") description] isEqualToString:bid]) continue;
        if ([process respondsToSelector:pidSel]) return ((int (*)(id, SEL))objc_msgSend)(process, pidSel);
    }
    return 0;
}

// Physical footprint of a process in bytes (what Activity Monitor-style tools call "memory"); 0 if unreadable.
static uint64_t DMFootprintBytes(int pid) {
    if (pid <= 0) return 0;
    struct rusage_info_v2 ri;
    memset(&ri, 0, sizeof(ri));
    if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ri) != 0) return 0;
    return ri.ri_phys_footprint;
}

#if DEBUG
// Debug (/tmp/msb-cpusample at the start, or trigger cpusample_<seconds>): every 0.5 s the CPU load, the free RAM and the five processes that used
// the most CPU since the last sample -- what keeps an iPad busy while windows are brought back after a respring (read-only).
static void DMCPUSample(double seconds) {
    __block NSMutableDictionary<NSNumber *, NSNumber *> *last = nil;
    CFTimeInterval t0 = CACurrentMediaTime();
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    __block void (^tick)(void) = nil;
    void (^body)(void) = ^{
        CFTimeInterval t = CACurrentMediaTime() - t0;
        int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
        NSMutableDictionary<NSNumber *, NSNumber *> *now = [NSMutableDictionary dictionary];
        NSMutableDictionary<NSNumber *, NSString *> *names = [NSMutableDictionary dictionary];
        if (sysctl(mib, 4, NULL, &len, NULL, 0) == 0 && len) {
            struct kinfo_proc *procs = malloc(len);
            if (procs && sysctl(mib, 4, procs, &len, NULL, 0) == 0) {
                for (size_t i = 0; i < len / sizeof(struct kinfo_proc); i++) {
                    int pid = procs[i].kp_proc.p_pid; if (pid <= 0) continue;
                    struct rusage_info_v2 ri; memset(&ri, 0, sizeof(ri));
                    if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ri) != 0) continue;
                    now[@(pid)] = @((double)(ri.ri_user_time + ri.ri_system_time) * tb.numer / tb.denom / 1e6);   // (ms)
                    names[@(pid)] = [NSString stringWithUTF8String:procs[i].kp_proc.p_comm];
                }
            }
            free(procs);
        }
        double load = DMCPULoad();
        if (last) {
            NSMutableArray *rows = [NSMutableArray array];
            for (NSNumber *pid in now) { double d = now[pid].doubleValue - (last[pid] ? last[pid].doubleValue : 0.0); if (d > 5.0) [rows addObject:@[@(d), names[pid] ?: @"?"]]; }
            [rows sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [b[0] compare:a[0]]; }];
            NSMutableString *top = [NSMutableString string];
            for (NSUInteger i = 0; i < MIN((NSUInteger)6, rows.count); i++) [top appendFormat:@" %@ %.0f%%", rows[i][1], [rows[i][0] doubleValue] / 5.0];   // (ms per 0.5 s -> % of one core)
            DMLog([NSString stringWithFormat:@"[cpu] t=%.1f load %.0f%% free RAM %.0f MB |%@", t, load * 100.0, DMAvailableRAM(), top]);
        }
        last = now;
        if (t < seconds) { void (^again)(void) = tick; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (again) again(); }); }
        else tick = nil;
    };
    tick = body;
    body();
}
#endif
// ===== Force Quit Applications panel =======================================
#import <objc/message.h>


// Apps you can actually launch have an icon on the Home Screen; background services that
// SpringBoard also lists as "running applications" (Safari view service, Spotlight, iTunes UI
// service, Screenshots, InCallService) do not.
static BOOL DMHasHomeScreenIcon(NSString *bundleID) {
    id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
    if (!model) return NO;
    for (NSString *name in @[@"applicationIconForBundleIdentifier:", @"expectedIconForDisplayIdentifier:"]) {
        SEL sel = NSSelectorFromString(name);
        if ([model respondsToSelector:sel]) return ((id (*)(id, SEL, id))objc_msgSend)(model, sel, bundleID) != nil;
    }
    return NO;
}

static BOOL DMLooksLikeService(NSString *bundleID) {
    return [bundleID hasSuffix:@"Service"] || [bundleID hasSuffix:@"ViewService"] ||
           [bundleID hasSuffix:@"UIService"] || [bundleID hasSuffix:@"ServicesService"] ||
           [bundleID isEqualToString:@"com.apple.Spotlight"];
}

static SBApplication *DMQuitOrphanAppForPid(int pid) {
    if (pid <= 1 || pid == (int)getpid()) return nil;
    char pbuf[4096];
    if (proc_pidpath(pid, pbuf, sizeof(pbuf)) <= 0) return nil;
    if (strstr(pbuf, ".app/") == NULL || strstr(pbuf, ".appex/") != NULL) return nil;
    id controller = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
    NSArray *allApps = [DMCall(controller, @"allApplications") isKindOfClass:[NSArray class]] ? DMCall(controller, @"allApplications") : @[];
    NSSet *hidden = DMFinderHiddenApps();
    BOOL iconLookupWorks = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager") != nil;
    for (SBApplication *app in allApps) {
        NSString *bid = [app bundleIdentifier];
        if (!bid.length) continue;
        NSString *exec = DMQuitAppExecPath(app);
        if (!exec.length || !MSBDQuitOrphanExecMatches(pbuf, exec.UTF8String)) continue;
        BOOL visible = (iconLookupWorks ? DMHasHomeScreenIcon(bid) : !DMLooksLikeService(bid)) && ![hidden containsObject:bid];
        return visible ? app : nil;
    }
    return nil;
}

static NSArray *DMUserRunningApps(void) {
    id controller = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
    NSSet *hidden = DMFinderHiddenApps();   // (1.3.3, audit L-24: an app hidden with AppHider is not named in Force Quit Apps, as Finder already does)
    NSArray *running = DMCall(controller, @"runningApplications") ?: @[];
    BOOL iconLookupWorks = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager") != nil;

    NSMutableArray *keep = [NSMutableArray array];
    NSMutableSet<NSString *> *seenBids = [NSMutableSet set];
    NSMutableArray *dropped = [NSMutableArray array];
    for (SBApplication *app in running) {
        NSString *bid = [app bundleIdentifier];
        if (!bid) continue;
        [seenBids addObject:bid];
        BOOL visible = (iconLookupWorks ? DMHasHomeScreenIcon(bid) : !DMLooksLikeService(bid)) && ![hidden containsObject:bid];
        [(visible ? keep : dropped) addObject:app];
    }
    int mib[3] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL };
    size_t plen = 0;
    if (sysctl(mib, 3, NULL, &plen, NULL, 0) == 0 && plen >= sizeof(struct kinfo_proc)) {
        plen += 8 * sizeof(struct kinfo_proc);
        struct kinfo_proc *procs = malloc(plen);
        if (procs && sysctl(mib, 3, procs, &plen, NULL, 0) == 0) {
            uid_t me = getuid();
            pid_t selfPid = getpid();
            size_t cnt = plen / sizeof(struct kinfo_proc);
            for (size_t i = 0; i < cnt; i++) {
                int pid = procs[i].kp_proc.p_pid;
                if (pid <= 1 || pid == (int)selfPid || procs[i].kp_eproc.e_ucred.cr_uid != me || procs[i].kp_proc.p_stat == SZOMB) continue;
                SBApplication *oa = DMQuitOrphanAppForPid(pid);
                NSString *ob = [oa bundleIdentifier];
                if (oa && ob.length && ![seenBids containsObject:ob]) {
                    [seenBids addObject:ob];
                    [keep addObject:oa];
                }
            }
        }
        free(procs);
    }
    [keep sortUsingComparator:^NSComparisonResult(SBApplication *a, SBApplication *b) {
        return [[a displayName] localizedCaseInsensitiveCompare:[b displayName]];
    }];
    NSMutableArray *k = [NSMutableArray array], *d = [NSMutableArray array];
    NSUInteger hiddenN = 0;
    for (SBApplication *a in keep) [k addObject:[a bundleIdentifier]];
    for (SBApplication *a in dropped) { if ([hidden containsObject:[a bundleIdentifier]]) hiddenN++; else [d addObject:[a bundleIdentifier]]; }   // (hidden apps are not named, even in the debug log)
    DMLog([NSString stringWithFormat:@"[fqlist] %@ | filtered out (no Home Screen icon): %@ | hidden with AppHider: %lu | icon lookup %@",
           [k componentsJoinedByString:@", "], [d componentsJoinedByString:@", "], (unsigned long)hiddenN,
           iconLookupWorks ? @"used" : @"UNAVAILABLE, used name fallback"]);
    return keep;
}

static UIImage *DMAppIcon(NSString *bundleID) {
    SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if (![UIImage respondsToSelector:sel]) return nil;
    return ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)(
        [UIImage class], sel, bundleID, 2, [UIScreen mainScreen].scale);
}

// Force quits every open app (the same list the Force Quit Apps panel shows), one after the other.
static void DMCleanStaleSwitcherCardsSoon(void);   // defined below
static void DMForceQuitAll(void) {
    NSArray *apps = DMUserRunningApps();
    DMLog([NSString stringWithFormat:@"[action] force quit all: %lu apps", (unsigned long)apps.count]);
    for (SBApplication *app in apps) DMForceQuit(app);
    DMCleanStaleSwitcherCardsSoon();
}

static const CGFloat kListW = 340.0, kListRowH = 48.0, kListHeaderH = 50.0, kListFooterH = 46.0;
static const NSUInteger kListMaxRows = 7;

@interface DMAppRow : UIView
@property (nonatomic, strong) SBApplication *app;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UIButton *quitButton;
@property (nonatomic, strong) UIView *line;
@end

@implementation DMAppRow
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    self.iconView.frame = CGRectMake(16.0, (h - 30.0) / 2.0, 30.0, 30.0);
    CGFloat btnW = 92.0;
    self.quitButton.frame = CGRectMake(w - 16.0 - btnW, (h - 28.0) / 2.0, btnW, 28.0);
    self.nameLabel.frame = CGRectMake(58.0, 0, w - 58.0 - btnW - 24.0, h);
    self.line.frame = CGRectMake(16.0, h - 0.5, w - 16.0, 0.5);
}
@end

@interface DMForceQuitPanel : UIVisualEffectView
@property (nonatomic, strong) NSMutableArray<DMAppRow *> *rows;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIView *headerLine;
@property (nonatomic, strong) UIView *footerLine;
@property (nonatomic, strong) UIButton *doneButton;
- (instancetype)initWithApps:(NSArray *)apps onDone:(dispatch_block_t)onDone;
- (void)relayout;
@end

@implementation DMForceQuitPanel
- (instancetype)initWithApps:(NSArray *)apps onDone:(dispatch_block_t)onDone {
    self = [super initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    if (!self) return nil;
    self.layer.cornerRadius = 14.0;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = YES;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = [[UIColor colorWithWhite:1.0 alpha:0.18] CGColor];
    _rows = [NSMutableArray array];
    UIView *content = self.contentView;

    _titleLabel = [UILabel new];
    _titleLabel.text = @"Force Quit Applications";
    _titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    _titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor labelColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [content addSubview:_titleLabel];

    _headerLine = [UIView new];
    _headerLine.backgroundColor = [UIColor separatorColor];
    [content addSubview:_headerLine];

    _scroll = [UIScrollView new];
    _scroll.showsVerticalScrollIndicator = YES;
    [content addSubview:_scroll];

    _emptyLabel = [UILabel new];
    _emptyLabel.text = @"No running apps";
    _emptyLabel.font = [UIFont systemFontOfSize:14.0];
    _emptyLabel.textColor = [UIColor secondaryLabelColor];
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    [content addSubview:_emptyLabel];

    _footerLine = [UIView new];
    _footerLine.backgroundColor = [UIColor separatorColor];
    [content addSubview:_footerLine];

    _doneButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_doneButton setTitle:@"Done" forState:UIControlStateNormal];
    _doneButton.titleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    [_doneButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { onDone(); }]
          forControlEvents:UIControlEventTouchUpInside];
    [content addSubview:_doneButton];

    for (SBApplication *app in apps) [self addRowForApp:app];
    [self relayout];
    return self;
}

- (void)addRowForApp:(SBApplication *)app {
    DMAppRow *row = [DMAppRow new];
    row.app = app;
    NSString *bid = [app bundleIdentifier];

    row.iconView = [UIImageView new];
    row.iconView.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    row.iconView.image = DMAppIcon(bid);
    row.iconView.backgroundColor = row.iconView.image ? nil : [UIColor tertiarySystemFillColor];
    row.iconView.layer.cornerRadius = 30.0 * 0.225;
    row.iconView.layer.cornerCurve = kCACornerCurveContinuous;
    row.iconView.clipsToBounds = YES;
    if (!row.iconView.image) DMLog([NSString stringWithFormat:@"[fqlist] no icon image for %@", bid]);
    [row addSubview:row.iconView];

    row.nameLabel = [UILabel new];
    row.nameLabel.text = [app displayName] ?: bid;
    row.nameLabel.font = [UIFont systemFontOfSize:15.0];
    row.nameLabel.textColor = [UIColor labelColor];
    row.nameLabel.isAccessibilityElement = NO;   // (the row's button says it: "Force Quit Safari, button" -- 1.3.7, audit M-3)
    [row addSubview:row.nameLabel];

    row.quitButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [row.quitButton setTitle:@"Force Quit" forState:UIControlStateNormal];
    row.quitButton.accessibilityLabel = [NSString stringWithFormat:@"Force Quit %@", row.nameLabel.text ?: @""];
    row.quitButton.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    [row.quitButton setTitleColor:[UIColor systemRedColor] forState:UIControlStateNormal];
    row.quitButton.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.16];
    row.quitButton.layer.cornerRadius = 7.0;
    __weak DMForceQuitPanel *weakSelf = self;
    __weak DMAppRow *weakRow = row;
    [row.quitButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        [weakSelf quitRow:weakRow];
    }] forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:row.quitButton];

    row.line = [UIView new];
    row.line.backgroundColor = [UIColor separatorColor];
    [row addSubview:row.line];

    [self.scroll addSubview:row];
    [self.rows addObject:row];
}

- (void)quitRow:(DMAppRow *)row {
    if (!row || !row.quitButton.enabled) return;
    DMLog([NSString stringWithFormat:@"[fqlist] force quit tapped for %@", [row.app bundleIdentifier]]);
    row.quitButton.enabled = NO;
    [row.quitButton setTitle:@"Quitting…" forState:UIControlStateNormal];
    row.quitButton.accessibilityLabel = [NSString stringWithFormat:@"Quitting %@", row.nameLabel.text ?: @""];
    DMForceQuit(row.app);
    __weak DMForceQuitPanel *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf removeRow:row];
    });
}

- (void)removeRow:(DMAppRow *)row {
    [UIView animateWithDuration:0.18 animations:^{ row.alpha = 0.0; } completion:^(BOOL f) {
        [row removeFromSuperview];
        [self.rows removeObject:row];
        [UIView animateWithDuration:0.2 animations:^{ [self relayout]; }];
    }];
}

// Sizes the panel to its rows (up to kListMaxRows, then it scrolls) around its current centre.
- (void)relayout {
    NSUInteger n = self.rows.count;
    CGFloat listH = n == 0 ? 60.0 : MIN(n, kListMaxRows) * kListRowH;
    CGFloat totalH = kListHeaderH + listH + kListFooterH;
    CGPoint c = self.center;
    self.bounds = CGRectMake(0, 0, kListW, totalH);
    self.center = c;

    self.titleLabel.frame = CGRectMake(0, 0, kListW, kListHeaderH);
    self.headerLine.frame = CGRectMake(0, kListHeaderH, kListW, 0.5);
    self.scroll.frame = CGRectMake(0, kListHeaderH, kListW, listH);
    self.scroll.contentSize = CGSizeMake(kListW, n * kListRowH);
    for (NSUInteger i = 0; i < n; i++) self.rows[i].frame = CGRectMake(0, i * kListRowH, kListW, kListRowH);
    self.emptyLabel.frame = CGRectMake(0, kListHeaderH, kListW, listH);
    self.emptyLabel.hidden = n != 0;
    self.footerLine.frame = CGRectMake(0, kListHeaderH + listH, kListW, 0.5);
    self.doneButton.frame = CGRectMake(0, kListHeaderH + listH, kListW, kListFooterH);
}
@end

static void DMShowForceQuitList(UIView *host) {
    NSArray *apps = DMUserRunningApps();
    UIControl *o = DMMakeOverlay(host, 0.30);
    // Tapping outside the panel just closes it (nothing destructive happens until "Force Quit").
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];

    DMForceQuitPanel *panel = [[DMForceQuitPanel alloc] initWithApps:apps onDone:^{ DMCloseOverlay(); }];
    panel.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    panel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                             UIViewAutoresizingFlexibleTopMargin  | UIViewAutoresizingFlexibleBottomMargin;
    [o addSubview:panel];
    panel.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ panel.alpha = 1.0; }];
}


// ===== App Switcher stale-card cleanup ======================================
// The switcher keeps its own list of "app layouts" (SBMainSwitcherViewController.recentAppLayouts,
// backed on disk by SBRecentAppLayoutsPersister) -- a separate, persisted record of switcher cards,
// not a live view of which apps are actually running. Confirmed read-only via methsearch_/classearch_:
// our own DMForceQuitBundle already has to manually call -_deleteAppLayoutsMatchingBundleIdentifier:
// after killing a process, precisely because nothing does that automatically for every quit path (Apple's
// own "swipe the card away" and a normal app-initiated exit route through -_applicationDidExit: /
// -_removeAppLayout:forReason:, which our BKSTerminateApplicationForReasonAndReportWithDescription call
// does not trigger the same way) -- and the owner's report ("Force Quit All" leaving stragglers, dead cards
// after apps are already gone) matches a switcher card whose process died without that path running.
// This periodically reconciles the switcher's own card list against SBApplicationController's live
// -runningApplications (the same ground truth DMUserRunningApps() already trusts) and deletes the card of
// an app that went away while this SpringBoard ran (in front since the start, not running now:
// SwitcherStale.h -- never a card iPadOS brought back from before the respring, which is the user's) because
// the user quit it or it crashed (never one iPadOS ended for memory: audit M3 of 1.8.7.2), via
// the exact same already-shipped, already-safe call our
// own force-quit path uses. No alloc/init of anything: SBMainSwitcherViewController's sharedInstance is
// a singleton the OS already owns, and every other object read here (app layouts, display items) comes
// from walking its own live, already-created object graph -- read-only until the one delete call.
static NSSet<NSString *> *DMLiveRunningBundleIDs(void) {
    id controller = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
    NSArray *running = DMCall(controller, @"runningApplications") ?: @[];
    NSMutableSet *set = [NSMutableSet setWithCapacity:running.count];
    for (SBApplication *app in running) {
        NSString *bid = [app bundleIdentifier];
        if (bid) [set addObject:bid];
    }
    return set;
}

// Every bundle identifier the switcher currently shows a card for, read straight off its own
// recentAppLayouts -> allItems (SBDisplayItem, which carries -bundleIdentifier directly).
// Takes the controller instance as a parameter rather than fetching `sharedInstance` itself --
// see the crash note on DMCleanStaleSwitcherCards below for why that distinction is load-bearing.
static NSSet<NSString *> *DMSwitcherBundleIDs(id sw) {
    NSArray *layouts = DMCall(sw, @"recentAppLayouts") ?: @[];
    NSMutableSet *set = [NSMutableSet set];
    for (id layout in layouts) {
        NSArray *items = DMCall(layout, @"allItems") ?: @[];
        for (id item in items) {
            NSString *bid = DMCall(item, @"bundleIdentifier");
            if (bid) [set addObject:bid];
        }
    }
    return set;
}

// CRASH FIX (2026-09-23, found the hard way -- SpringBoard crashed into Safe Mode on the very first
// respring after this shipped): this used to call `sharedInstance` itself instead of taking `sw` as a
// parameter. `+[SBMainSwitcherViewController sharedInstance]` is a `dispatch_once`-guarded singleton;
// its FIRST-EVER call (which happened right here, at respring, when something asks for the switcher for
// the first time this boot) runs `-_init`, which constructs the switcher's own `SBWindow` and root view
// controller -- and THAT synchronously drives `-viewWillAppear:` on the very instance being constructed,
// before the outer `dispatch_once` block has returned. Our `%hook -viewWillAppear:` then called
// `DMCleanStaleSwitcherCards`, which called `sharedInstance` AGAIN from inside that same call stack --
// blocking on the SAME `dispatch_once` that the current thread itself needed to finish first: a
// self-deadlock (crash log: `EXC_BREAKPOINT` in `_dispatch_once_wait`, directly under
// `+[SBMainSwitcherViewController sharedInstance]` under `DMCall`/`DMCleanStaleSwitcherCards` under our
// hook under `-[SBMainSwitcherViewController _init]`). Fix: the hook already has the right, fully-valid
// instance as `self` -- pass it straight through instead of re-deriving it via `sharedInstance`, so the
// hook path never calls that selector at all. The timer/force-quit-all paths below still fetch
// `sharedInstance` themselves, safely, since they always run later, well outside the `_init` call stack.
// CRASH/REGRESSION FIX (2026-09-23, found from the owner's report: "Safari app launch in full screen is crashing"):
// the very first version of this deleted a card the INSTANT it was shown-but-not-yet-running, with no grace period.
// But there IS a real, ordinary gap between a fresh launch's switcher card appearing and
// SBApplicationController.runningApplications actually listing the new process -- app launch is multi-step and async
// (process spawn, scene creation, then finally showing up as "running" in this specific bookkeeping sense). This hook
// runs on -viewWillAppear:, which (confirmed live in the log) fires far more often than just "the user opened the
// switcher" -- several times within a few seconds during ordinary app-switching/launch bookkeeping -- so a launch could
// get caught by this sweep mid-flight, look "stale" for one instant, and have its brand new layout deleted before the
// running-list ever had a chance to catch up: exactly a plausible cause of a full-screen launch appearing to fail/
// "crash" (its scene got its layout entry ripped away moments after being created). Fix: track how long a bundle ID
// has been CONTINUOUSLY stale across sweeps, in-memory, and only actually delete once it has stayed stale for several
// seconds straight -- comfortably longer than any real launch takes, but still well within "clean those often
// automatically" (kMSBDStaleCardGrace).
// (1.7.0: only an app that went away while this SpringBoard ran -- in front since the start, not running now. "Not running" alone took every
//  card iPadOS brought back after a respring, so a window engine switch emptied the user's App Switcher: SwitcherStale.h, Mac test
//  tools/test-switcherstale.sh)
#include "SwitcherStale.h"
static NSMutableDictionary<NSString *, NSNumber *> *DMStaleCandidates(void) {
    static NSMutableDictionary *d; static dispatch_once_t once;
    dispatch_once(&once, ^{ d = [NSMutableDictionary dictionary]; });
    return d;
}
static NSMutableSet<NSString *> *gAppsInFrontSinceStart;   // (every app in front since SpringBoard started: DMTickBody notes each new one)
static void DMNoteAppInFront(NSString *bid) {
    if (!bid.length) return;
    if (!gAppsInFrontSinceStart) gAppsInFrontSinceStart = [NSMutableSet set];
    [gAppsInFrontSinceStart addObject:bid];
}
// (1.8.7.4, audit M3 of 1.8.7.2: "in front once, not running now" was taken for the user's quit, but iPadOS also ends apps in the background -- for
//  memory, at a background time-out, for an update, at the watchdog -- and keeps their cards, so with Aerial, Zetsu, MilkyWay4 and no engine the
//  clean-up took the card of Safari ended behind a game 15 to 30 s later. A card now goes only for an app whose last end was the user's quit
//  (below) or a crash, as before (KT decides about crashes). How each app last ended is noted here, at
//  SpringBoard's exit callback, which every end passes: with every engine and none (SwitcherExitKind is installed with the switcher's hooks, not
//  with an engine's), and each end replaces the last, so a crash, then a relaunch and an end for memory, is no crash any more.)
// (Review of the M3 fix: the user's quits were the prewarm quit set, which an app leaves only when the user opens it in ways we see (an icon tap,
//  our launches, DMOpenApp, in front as the active app). An app quit, then running again without that -- dragged from the Dock into Slide Over or
//  as Split View's second app -- was still on it when iPadOS ended it for memory, and lost its card. So the quit is an end too: a kill for the
//  user's quit (DMPrewarmQuitAddFromKill: the App Switcher's swipe-up, our Force Quit and red light, each a kill of the app's running process) is
//  noted for the app (DMNoteAppQuitting), and the app's next end is that quit; any other end is not, as with a crash.)
static NSMutableSet<NSString *> *gAppsEndedInCrash;   // (the apps whose last end since SpringBoard started was a crash; main thread only)
static NSMutableSet<NSString *> *gAppsEndedByQuit;    // (the apps whose last end since SpringBoard started was the user's quit; main thread only)
static NSMutableSet<NSString *> *gAppsQuitting;       // (killed for the user's quit, not ended yet: its next end is the quit; main thread only)
static void DMNoteAppExit(NSString *bid, id context) {
    if (!bid.length) return;
    BOOL crash = MSBDExitContextIsCrash(context);
    NSString *b = [bid copy];
    id status = DMCall(DMCall(context, @"underlyingContext"), @"status");
    dispatch_block_t note = ^{
        if (!gAppsEndedInCrash) gAppsEndedInCrash = [NSMutableSet set];
        if (!gAppsEndedByQuit) gAppsEndedByQuit = [NSMutableSet set];
        BOOL quit = [gAppsQuitting containsObject:b];
        [gAppsQuitting removeObject:b];
        if (crash) [gAppsEndedInCrash addObject:b]; else [gAppsEndedInCrash removeObject:b];
        if (quit) [gAppsEndedByQuit addObject:b]; else [gAppsEndedByQuit removeObject:b];
        DMLog([NSString stringWithFormat:@"[switchergc] %@ ended%@%@ (%@)", b, crash ? @" in a crash" : @", not in a crash", quit ? @", the user's quit" : @"", status ?: @"no exit status"]);
    };
    if ([NSThread isMainThread]) note(); else dispatch_async(dispatch_get_main_queue(), note);
}
static void DMNoteAppQuitting(NSString *bid) {   // (the kill for the user's quit, DMPrewarmQuitAddFromKill: before the end it brings)
    if (!bid.length) return;
    NSString *b = [bid copy];
    dispatch_block_t note = ^{ if (!gAppsQuitting) gAppsQuitting = [NSMutableSet set]; [gAppsQuitting addObject:b]; };
    if ([NSThread isMainThread]) note();
    else dispatch_async(dispatch_get_main_queue(), note);   // (in order with the exit's own note, which comes after the kill)
}
static void DMSharedAppDidExit(SBApplication *app, id context) {
    NSString *bid = [app bundleIdentifier];
    if (!bid.length) return;
    SEL under = NSSelectorFromString(@"underlyingContext"), stSel = NSSelectorFromString(@"status");
    SEL domSel = NSSelectorFromString(@"domain"), codeSel = NSSelectorFromString(@"code");
    id rbs = [context respondsToSelector:under] ? ((id (*)(id, SEL))objc_msgSend)(context, under) : nil;
    id st = [rbs respondsToSelector:stSel] ? ((id (*)(id, SEL))objc_msgSend)(rbs, stSel) : nil;
    unsigned domain = [st respondsToSelector:domSel] ? ((unsigned (*)(id, SEL))objc_msgSend)(st, domSel) : 0;
    unsigned long long code = [st respondsToSelector:codeSel] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(st, codeSel) : 0ULL;
    NSString *b = [bid copy];
    dispatch_block_t run = ^{
        BOOL wasQuitting = [gAppsEndedByQuit containsObject:b];
        MSBDMemoryMonitorNoteAppExit(app, b, domain, code, wasQuitting);
        MSBDCrashReporterNoteAppExit(app, b, context, domain, code, wasQuitting);
    };
    if ([NSThread isMainThread]) run();
    else dispatch_async(dispatch_get_main_queue(), run);
}
%group SwitcherExitKind
%hook SBApplication
- (void)_didExitWithContext:(id)context {
    DMNoteAppExit([(SBApplication *)self bundleIdentifier], context);
    DMSharedAppDidExit((SBApplication *)self, context);
    %orig;
}
%end
%end
static void DMCleanStaleSwitcherCards(id sw, NSString *reason) {
    SEL deleteSel = @selector(_deleteAppLayoutsMatchingBundleIdentifier:);
    if (!sw || ![sw respondsToSelector:deleteSel] || DMTestFlag("/tmp/msb-noswitchergc")) return;
    if (DMSMEngine()) return;   // (Stage Manager as the engine: a minimized window's app can be suspended while its window -- its card -- is valid; Stage Manager keeps its own cards)
    NSString *frontBid = [DMFrontApp() bundleIdentifier];   // (the app in front is never "stale", even while its process is still starting)
    NSMutableSet<NSString *> *quit = [NSMutableSet set];   // (the only cards that may go: the app's last end was the user's quit, or a crash)
    if (gAppsEndedByQuit) [quit unionSet:gAppsEndedByQuit];
    if (gAppsEndedInCrash) [quit unionSet:gAppsEndedInCrash];
    NSArray<NSString *> *stale = MSBDStaleCards(DMSwitcherBundleIDs(sw), DMLiveRunningBundleIDs(), gAppsInFrontSinceStart, quit, frontBid, DMStaleCandidates(), CACurrentMediaTime());
    if (!stale.count) return;
    DMLog([NSString stringWithFormat:@"[switchergc] (%@) removing %lu stale switcher card(s) after %.0fs grace: %@",
           reason, (unsigned long)stale.count, kMSBDStaleCardGrace, [stale componentsJoinedByString:@", "]]);
    for (NSString *bid in stale) ((void (*)(id, SEL, id))objc_msgSend)(sw, deleteSel, bid);
}

// Runs the sweep every 15 s in the background -- cheap (a couple of small in-memory arrays, no I/O,
// typically well under a millisecond for the handful of apps this iPad ever has open at once) and
// frequent enough that a straggler left by any quit path is gone on its own within moments, matching
// The owner's "clean those often automatically". This is on top of, not instead of, the immediate per-bundle-ID
// delete DMForceQuitBundle already does for our own Force Quit / Force Quit All paths.
static void DMStartSwitcherGCTimer(void) {
    NSTimer *t = [NSTimer timerWithTimeInterval:15.0 repeats:YES block:^(NSTimer *timer) {
        DMCleanStaleSwitcherCards(DMSwitcherController(), @"periodic");
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    DMGateTimer(t);
}

// Belt-and-suspenders for the exact scenario the owner reported: run the sweep once more shortly after a
// "Force Quit All" finishes, after every individual delete DMForceQuitBundle already scheduled has had
// time to land, in case the OS re-added a card in between (the "dockcontroller"-style pattern used
// elsewhere in this file, of re-checking a moment after an action rather than trusting a single call).
static void DMCleanStaleSwitcherCardsSoon(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMCleanStaleSwitcherCards(DMSwitcherController(), @"after force quit all");
    });
}

// Whenever the switcher is actually about to be shown to the user -- by any gesture (swipe-up-and-hold,
// four-finger pinch, our own "switcher_" trigger) -- give it one last clean pass first, so a card left
// over since the last periodic sweep never gets a chance to be seen. -viewWillAppear: is a plain
// UIViewController lifecycle method the OS already calls; this only wraps it, nothing is created.
// `self` is passed directly rather than fetched via `sharedInstance` -- see the crash note on
// DMCleanStaleSwitcherCards above; this exact call site is the one that deadlocked SpringBoard.
%group MSBDWindowCoreMain   // (Wave 2 M07: the SBMainSwitcherViewController hook, ungrouped until now, in the module's mainhooks group)
// ===== App Switcher stale-card cleanup ======================================
%hook SBMainSwitcherViewController
- (void)viewWillAppear:(BOOL)animated {
    DMCleanStaleSwitcherCards(self, @"switcher opening");
    { extern void DMZetsuSwitcherCheck(BOOL appearing); DMZetsuSwitcherCheck(YES); }   // Zetsu's windows get out of the way at once
    %orig;
}
%end
%end
// iOS 16: the same moment on the coordinator (the view controller class above does not exist there). `self` is passed straight through, as above.
%group SwitcherCoordinator16
%hook SBMainSwitcherControllerCoordinator
// Unlike iOS 15's -viewWillAppear:, this also runs when an app simply opens full screen (the switcher hosts full-screen apps on 16), so the
// windows are faded only once the App Switcher itself is really showing (right after the call, or at the latest by the 0.2 s check).
- (void)viewWillAppearForSwitcherViewController:(id)switcherVC {
    DMCleanStaleSwitcherCards(self, @"switcher opening");
    %orig;
    BOOL now = DMSwitcherVisible();
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[switcher16] will appear (%@): switcher visible %d", switcherVC ? NSStringFromClass([switcherVC class]) : @"-", now]);
    extern void DMZetsuSwitcherCheck(BOOL appearing);
    if (now) DMZetsuSwitcherCheck(YES);
    else dispatch_async(dispatch_get_main_queue(), ^{ if (DMSwitcherVisible()) DMZetsuSwitcherCheck(YES); });
}
%end
%end
// iPadOS 18 name of the same moment (18.2 SpringBoard): -switcherControllerViewWillAppear:animated:. Installed only where it exists.
%group SwitcherCoordinator18
%hook SBMainSwitcherControllerCoordinator
- (void)switcherControllerViewWillAppear:(id)switcherVC animated:(BOOL)animated {
    DMCleanStaleSwitcherCards(self, @"switcher opening");
    %orig;
    extern void DMZetsuSwitcherCheck(BOOL appearing);
    if (DMSwitcherVisible()) DMZetsuSwitcherCheck(YES);
    else dispatch_async(dispatch_get_main_queue(), ^{ if (DMSwitcherVisible()) DMZetsuSwitcherCheck(YES); });
}
%end
%end
static NSMutableDictionary<NSString *, NSNumber *> *gQuitPurgeUntil;

static BOOL DMQuitLayoutContainsBundle(id al, NSString *bundleID, int *itemCountOut) {
    if (!al || !bundleID.length) return NO;
    NSArray *all = [al respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(al, @"allItems") : nil;
    if ([all isKindOfClass:[NSArray class]]) {
        if (itemCountOut) *itemCountOut = (int)all.count;
        for (id it in all) if ([DMCall(it, @"bundleIdentifier") isEqual:bundleID]) return YES;
        return NO;
    }
    NSDictionary *map = [al respondsToSelector:NSSelectorFromString(@"itemsToLayoutAttributesMap")] ? DMCall(al, @"itemsToLayoutAttributesMap") : nil;
    if ([map isKindOfClass:[NSDictionary class]]) {
        if (itemCountOut) *itemCountOut = (int)map.count;
        for (id it in map) if ([DMCall(it, @"bundleIdentifier") isEqual:bundleID]) return YES;
    }
    return NO;
}

static BOOL DMQuitPurgeSwitcherItems(id sw, NSString *bundleID) {
    if (!sw || !bundleID.length) return NO;
    SEL recSel = NSSelectorFromString(@"recentAppLayouts"), delItemSel = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
    if (![sw respondsToSelector:recSel] || ![sw respondsToSelector:delItemSel]) return NO;
    Method dm = class_getInstanceMethod(object_getClass(sw), delItemSel);
    if (dm && strcmp(method_getTypeEncoding(dm), "B24@0:8@16") != 0 && strcmp(method_getTypeEncoding(dm), "c24@0:8@16") != 0) return NO;
    NSArray *layouts = [DMCall(sw, @"recentAppLayouts") copy];
    if (![layouts isKindOfClass:[NSArray class]]) return YES;
    NSMutableArray *items = [NSMutableArray array];
    int soloCount = 0, sharedCount = 0;
    for (id al in layouts) {
        NSArray *all = [al respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(al, @"allItems") : nil;
        if (![all isKindOfClass:[NSArray class]]) {
            NSDictionary *map = [al respondsToSelector:NSSelectorFromString(@"itemsToLayoutAttributesMap")] ? DMCall(al, @"itemsToLayoutAttributesMap") : nil;
            if ([map isKindOfClass:[NSDictionary class]]) all = map.allKeys;
        }
        if (![all isKindOfClass:[NSArray class]]) continue;
        for (id it in all) {
            if ([DMCall(it, @"bundleIdentifier") isEqual:bundleID] && ![items containsObject:it]) {
                [items addObject:it];
                if (all.count > 1) sharedCount++; else soloCount++;
            }
        }
    }
    MSBDQuitPurgeDecision plan = MSBDQuitPurgePlan(true, true, false, soloCount, sharedCount);
    if (plan.usePerDisplayItemDelete) {
        for (id it in items) {
            @try { (void)((BOOL (*)(id, SEL, id))objc_msgSend)(sw, delItemSel, it); }
            @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[quitpurge] deleteAppLayoutForDisplayItem for %@ failed: %@", bundleID, e.reason]); }
        }
    }
    return YES;
}

static void DMQuitPurgeOurLists(NSString *bundleID) {
    if (!bundleID.length) return;
    if (!gAppsEndedByQuit) gAppsEndedByQuit = [NSMutableSet set];
    [gAppsEndedByQuit addObject:bundleID];
    [gAppsEndedInCrash removeObject:bundleID];
    if (!gQuitPurgeUntil) gQuitPurgeUntil = [NSMutableDictionary dictionary];
    gQuitPurgeUntil[bundleID] = @(CACurrentMediaTime() + 5.0);
    DMRStripForgetQuitApp(bundleID);
    DMMSWPurgeOpenTiles(bundleID);
}

static BOOL DMQuitPurgePrepare(NSString *bundleID, BOOL windowed, void (^afterHome)(void)) {
    DMQuitPurgeOurLists(bundleID);
    BOOL fgNonWin = !windowed && bundleID.length && [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID];
    MSBDQuitPurgeDecision plan = MSBDQuitPurgePlan(true, true, fgNonWin, 1, 0);
    if (!plan.goHomeFirst || !afterHome) return NO;
    DMLog([NSString stringWithFormat:@"[quitpurge] %@ is foreground non-windowed: going Home before switcher removal", bundleID]);
    DMMinimize();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), afterHome);
    return YES;
}

static void DMQuitPurgeFromCmdTab(NSString *bundleID) {
    NSString *b = DMSMKeyBundle(bundleID);
    if (!b.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        DMForceQuitBundle(b);
    });
}

static void (*o_DMSwitcherTransitionDidEndPurge)(id, SEL, id, id);
static void DMSwitcherTransitionDidEndPurge(id self, SEL _cmd, id coordinator, id ctx) {
    o_DMSwitcherTransitionDidEndPurge(self, _cmd, coordinator, ctx);
    if (!gQuitPurgeUntil.count) return;
    CFTimeInterval now = CACurrentMediaTime();
    id toState = [ctx respondsToSelector:NSSelectorFromString(@"toLayoutState")] ? DMCall(ctx, @"toLayoutState") : nil;
    id toLayout = [toState respondsToSelector:NSSelectorFromString(@"appLayout")] ? DMCall(toState, @"appLayout") : nil;
    id sw = DMSwitcherController() ?: self;
    NSArray *recents = [sw respondsToSelector:NSSelectorFromString(@"recentAppLayouts")] ? DMCall(sw, @"recentAppLayouts") : nil;
    for (NSString *b in [gQuitPurgeUntil.allKeys copy]) {
        double until = [gQuitPurgeUntil[b] doubleValue];
        if (now >= until) { [gQuitPurgeUntil removeObjectForKey:b]; continue; }
        // (opened again since its quit: the card in the list is the new instance's, and this purge window is over -- MSBDQuitActsOnApp)
        if (!DMQuitActsOn(b)) { [gQuitPurgeUntil removeObjectForKey:b]; DMLog([NSString stringWithFormat:@"[quitpurge] %@ opened again since its quit: no purge at this transition's end", b]); continue; }
        BOOL inTo = DMQuitLayoutContainsBundle(toLayout, b, NULL);
        BOOL inRecents = NO;
        for (id al in ([recents isKindOfClass:[NSArray class]] ? recents : @[])) {
            if (DMQuitLayoutContainsBundle(al, b, NULL)) { inRecents = YES; break; }
        }
        if (MSBDQuitShouldPurgeAfterTransition(now, until, inTo, inRecents)) {
            NSString *bid = [b copy];
            dispatch_async(dispatch_get_main_queue(), ^{
                id swNow = DMSwitcherController();
                if (!DMSMAfterTVEmptyHolds(bid, ^{ if (DMQuitActsOn(bid)) DMQuitPurgeSwitcherItems(DMSwitcherController(), bid); })) {
                    if (DMQuitActsOn(bid)) DMQuitPurgeSwitcherItems(swNow, bid);
                }
            });
        }
    }
}

static void DMQuitInstallTransitionHook(void) {
    static BOOL hooked = NO;
    if (hooked) return;
    hooked = YES;
    Class c = objc_getClass("SBMainSwitcherControllerCoordinator") ?: objc_getClass("SBMainSwitcherViewController");
    SEL s = sel_registerName("layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:");
    if (!DMMSWHasMethod(c, @"layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:", @"v@:@@")) return;
    MSHookMessageEx(c, s, (IMP)DMSwitcherTransitionDidEndPurge, (IMP *)&o_DMSwitcherTransitionDidEndPurge);
}


static void DMSwitcherHooksInit(void) {
    %init(SwitcherExitKind);   // (how each app last ended, for the clean-up: every engine and none, DMNoteAppExit)
    if (!objc_getClass("SBMainSwitcherViewController") && objc_getClass("SBMainSwitcherControllerCoordinator")) %init(SwitcherCoordinator16);
    if ([objc_getClass("SBMainSwitcherControllerCoordinator") instancesRespondToSelector:NSSelectorFromString(@"switcherControllerViewWillAppear:animated:")]) %init(SwitcherCoordinator18);
    DMQuitInstallTransitionHook();
    dispatch_async(dispatch_get_main_queue(), ^{ DMQuitInstallCmdQShortcut(); });
}
// (forward declarations StatusBar.x had for the code below)
static void DMHomeAwayLift(void);
static BOOL DMHomeAwayPressCovered(void);
static void DMHomeAwayPress(BOOL handled, BOOL coveredBefore);
static void DMMinimizeAllWindows(void);
static void DMWindowPinSyncNative(void);
static DMRow *DMWindowPinMenuRow(NSString *barKey, BOOL otherBar);
// ---- "which side?" for a third window ----------------------------------------------------------------------------------------------------
// Two windows each cover a side of the screen and a third one opens: the two halves light up as targets, over the dimmed screen, and one tap picks the
// side the new window goes on (that side is split in two, the new window on top). Tapping elsewhere, or waiting, uses the default arrangement.
// (a panel is where the window goes: the window's own frame for that layout, as every engine draws it -- FitQuestionPlace.h; Aerial 5.x's larger
//  stage made its panels 6 pt wider at each side and 9 pt taller than Stage Manager's, 1.8.3 item 6)
static UIControl *DMSidePanel(NSString *side, NSString *title, NSString *subtitle) {
    CGRect f = MSBDFitQuestionPanel(DMLayoutFrameWindow(side));
    UIControl *panel = [[UIControl alloc] initWithFrame:f];
    panel.layer.cornerRadius = 24.0; panel.layer.cornerCurve = kCACornerCurveContinuous;
    panel.layer.borderWidth = 2.0; panel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    panel.clipsToBounds = YES;
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    blur.frame = panel.bounds; blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; blur.userInteractionEnabled = NO;
    [panel addSubview:blur];
    NSDictionary *symbols = @{@"left": @"rectangle.lefthalf.inset.filled", @"right": @"rectangle.righthalf.inset.filled", @"top": @"rectangle.tophalf.inset.filled", @"bottom": @"rectangle.bottomhalf.inset.filled",
                              @"topleft": @"rectangle.inset.topleading.filled", @"topright": @"rectangle.inset.topright.filled", @"bottomleft": @"rectangle.inset.bottomleading.filled", @"bottomright": @"rectangle.inset.bottomright.filled"};
    NSString *symbol = symbols[side] ?: @"rectangle.righthalf.inset.filled";
    UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:64.0 weight:UIImageSymbolWeightRegular]]];
    glyph.tintColor = [UIColor labelColor]; glyph.contentMode = UIViewContentModeCenter; glyph.userInteractionEnabled = NO;
    glyph.frame = CGRectMake(0, f.size.height / 2.0 - 96.0, f.size.width, 80.0);
    UILabel *t = [UILabel new]; t.text = title; t.font = [UIFont systemFontOfSize:30.0 weight:UIFontWeightSemibold]; t.textColor = [UIColor labelColor]; t.textAlignment = NSTextAlignmentCenter;
    t.frame = CGRectMake(0, f.size.height / 2.0 - 4.0, f.size.width, 38.0);
    UILabel *st = [UILabel new]; st.text = subtitle; st.font = [UIFont systemFontOfSize:15.0]; st.textColor = [UIColor secondaryLabelColor]; st.textAlignment = NSTextAlignmentCenter;
    st.frame = CGRectMake(16.0, f.size.height / 2.0 + 38.0, f.size.width - 32.0, 22.0);
    for (UIView *v in @[glyph, t, st]) { v.userInteractionEnabled = NO; [panel addSubview:v]; }
    panel.isAccessibilityElement = YES;   // ("Left, Shares this side with Notes, button": one element per side -- 1.3.7, audit M-3)
    panel.accessibilityLabel = title; panel.accessibilityValue = subtitle; panel.accessibilityTraits = UIAccessibilityTraitButton;
    __weak UIControl *wp = panel;
    [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wp.transform = CGAffineTransformMakeScale(0.97, 0.97); wp.layer.borderColor = [UIColor systemBlueColor].CGColor; }]; }] forControlEvents:UIControlEventTouchDown];
    UIAction *reset = [UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wp.transform = CGAffineTransformIdentity; wp.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor; }]; }];
    [panel addAction:reset forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    return panel;
}
// The prompt survives a turn (2026-09-24): while it is up, a turn (or any change of the screen's shape) rebuilds it for the new orientation -- the
// panels re-measured from DMLayoutFrame, the same entrance, the 12 s deadline kept -- and a choice is ALWAYS applied in the end: a tap on a side, a tap
// elsewhere or the deadline (the default arrangement), and closing it for any other reason (another menu, a lock...) applies the default too, so the
// third window is never left un-tiled. One 0.2 s timer per prompt watches all of that.
static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt);
static void DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side));
static void DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSideApply(stage, newBundle, leftBundle, rightBundle, nil); }
// apply: the engine's own way of placing the choice (the Stage Manager engine's layouts); nil: the Aerial/MilkyWay/Zetsu path below.
static void DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side)) {
    DM_FEATURE_MARK("fit-side-question");
    NSMutableDictionary *ctx = [NSMutableDictionary dictionary];
    ctx[@"new"] = newBundle; ctx[@"left"] = leftBundle; ctx[@"right"] = rightBundle;
    if (apply) ctx[@"apply"] = [apply copy];
    if (stage) ctx[@"stageRef"] = stage;   // (strong: the stage stays valid until the choice is applied; none when asked before the launch)
    gSidePromptCtx = ctx;
    ctx[@"deadline"] = @(CACurrentMediaTime() + (DMTestFlag("/tmp/msb-side-wait") ? 120.0 : 12.0));   // (debug: time for a test to look before it taps)
    DMShowSidePrompt(ctx, NO);
    NSTimer *t = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) {
        if ([ctx[@"decided"] boolValue]) { [timer invalidate]; return; }
        void (^decide)(NSString *, NSString *) = ctx[@"choose"];
        UIView *o = ctx[@"overlay"];
        CGSize screen = [UIScreen mainScreen].bounds.size;
        long orientation = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation"));
        BOOL turned = orientation != [ctx[@"orientation"] longValue] || fabs(screen.width - [ctx[@"screenW"] doubleValue]) > 1.0;
        if (CACurrentMediaTime() >= [ctx[@"deadline"] doubleValue]) { decide(nil, @"no choice within 12 s: the default arrangement"); [timer invalidate]; return; }
        if (turned) {
            if (o && gOverlay == o) { ctx[@"rebuilding"] = @YES; DMRemoveOverlayNow(); ctx[@"rebuilding"] = @NO; }
            DMLog([NSString stringWithFormat:@"[aerial] the iPad turned (orientation %ld -> %ld) while asking which side %@ goes on: asked again for the new shape", [ctx[@"orientation"] longValue], orientation, ctx[@"new"]]);
            DMShowSidePrompt(ctx, YES);
            ctx[@"deadline"] = @(MAX([ctx[@"deadline"] doubleValue], CACurrentMediaTime() + 8.0));   // a rebuilt question gets time to be read again (iPad 2 cross-test: 7 s were left)
            return;
        }
        if (!o || gOverlay != o || !o.window) { decide(nil, @"the question was closed: the default arrangement"); [timer invalidate]; }
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
}
// The third window asked about BEFORE its app is launched (the owner, 27 Sep): opened behind the question at the default window size and squeezed into its
// tile after the pick, apps laid themselves out twice (Reddit's content shifted, a scroll bar sat in the middle for a second). Now the question comes
// first, and on the pick the app is started straight into its tile (its size is published before the launch).
static void DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) {
    DMPromptForSide(nil, newBundle, leftBundle, rightBundle);
    NSMutableDictionary *ctx = gSidePromptCtx;
    if (ctx && ![ctx[@"decided"] boolValue]) ctx[@"prelaunch"] = [launch copy];
    else launch(DMNewWindowFrame());   // (the question could not be shown: an ordinary launch, tiled when it appears)
    DMLog([NSString stringWithFormat:@"[aerial] %@: asked which side before launching it", newBundle]);
}
// The choice applied: the engine's way (apply), the launch it held, or the window that is up.
static void DMSideChoiceFinish(NSMutableDictionary *c, NSString *side) {
    void (^apply)(NSString *) = c[@"apply"];
    if (apply) { [c removeObjectForKey:@"apply"]; [c removeObjectForKey:@"choose"]; apply(side); return; }
    void (^launch)(CGRect) = c[@"prelaunch"];
    if (launch) {   // (asked before the launch: the app now opens straight into its tile; DMCascadeStage applies the choice when its window appears)
        gPreSideBundle = [c[@"new"] copy]; gPreSide = side ?: @""; gPreSideUntil = CACurrentMediaTime() + 8.0;
        CGRect f = DMSideChoiceFrame(c[@"new"], c[@"left"], c[@"right"], side);
        gPreSideFrame = f;
        [c removeObjectForKey:@"prelaunch"]; [c removeObjectForKey:@"choose"];
        launch(f);
        MSBDFitRunAfterLaunch(c);   // (an open's URL and actions, held with it: FitPlan.h)
        return;
    }
    DMApplySideChoice(c[@"stageRef"], c[@"new"], c[@"left"], c[@"right"], side);
    [c removeObjectForKey:@"stageRef"]; [c removeObjectForKey:@"choose"];
}
static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt) {
    NSString *newBundle = ctx[@"new"], *leftBundle = ctx[@"left"], *rightBundle = ctx[@"right"];
    ctx[@"orientation"] = @(((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"activeInterfaceOrientation")));
    ctx[@"screenW"] = @([UIScreen mainScreen].bounds.size.width);
    if (!ctx[@"choose"]) {
        __weak NSMutableDictionary *wctx = ctx;
        ctx[@"choose"] = [^(NSString *side, NSString *why) {
            NSMutableDictionary *c = wctx; if (!c || [c[@"decided"] boolValue]) return;
            c[@"decided"] = @YES;
            UIView *o = c[@"overlay"];
            if (o && gOverlay == o) DMCloseOverlay();
            DMLog([NSString stringWithFormat:@"[aerial] %@ goes on the %@ (%@)", c[@"new"], [side isEqualToString:@"none"] ? @"middle, untiled" : (side ?: @"default side"), why]);
            // (the launch it holds: the lock state read again, the screen may have gone off during the question -- SBLaunchRule.h)
            if (DMLaunchWaitsForBack(c[@"prelaunch"] != nil || [c[@"heldOpen"] boolValue])) {
                DMLog([NSString stringWithFormat:@"[aerial] %@: the screen is off or the iPad locked: its launch waits for the user to be back", c[@"new"]]);
                DMHoldUntilBack(^{ DMSideChoiceFinish(c, side); });
                return;
            }
            DMSideChoiceFinish(c, side);
        } copy];
    }
    void (^choose)(NSString *, NSString *) = ctx[@"choose"];
    UIView *host = DMMenuHost();
    if (!host) { choose(nil, @"no place to ask"); return; }
    // (the Stage Manager engine asks about windows: a window key names its app, SMWindowKey.h)
    NSString *newName = DMCall(DMProxyForBundle(DMSMKeyBundle(newBundle) ?: newBundle), @"localizedName") ?: DMSMKeyBundle(newBundle) ?: newBundle;
    NSString *leftName = DMCall(DMProxyForBundle(DMSMKeyBundle(leftBundle) ?: leftBundle), @"localizedName") ?: DMSMKeyBundle(leftBundle) ?: leftBundle;
    NSString *rightName = DMCall(DMProxyForBundle(DMSMKeyBundle(rightBundle) ?: rightBundle), @"localizedName") ?: DMSMKeyBundle(rightBundle) ?: rightBundle;
    UIControl *o = DMMakeOverlay(host, 0.32);
    gOverlayOpenedOverSpotlight = DMSpotlightShown();   // (an app picked in Spotlight is asked about while that Spotlight goes away: OverlayClose.h)
    gOverlayOpenedOverCover = DMCoverSheetShown();      // (... and one tapped in Notification Center while that Cover Sheet goes away)
    ctx[@"overlay"] = o;
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(@"none", @"a tap outside the sides: No Fit"); }] forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(o, kOverlayEscapeKey, ^{ choose(@"none", @"escape (assistive feature): No Fit"); }, OBJC_ASSOCIATION_COPY_NONATOMIC);   // (as Esc does)
    NSMutableArray<UIView *> *panels = [NSMutableArray array];
    for (NSString *side in @[@"left", @"right"]) {
        BOOL left = [side isEqualToString:@"left"];
        UIControl *panel = DMSidePanel(side, left ? @"Left" : @"Right", [NSString stringWithFormat:@"Shares this side with %@", left ? leftName : rightName]);
        [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(side, @"tapped"); }] forControlEvents:UIControlEventTouchUpInside];
        [o addSubview:panel]; [panels addObject:panel];
    }
    // "No Fit" (the owner's sketch, 27 Sep): a round button on the seam between the two sides -- the app opens untiled in the middle.
    UIControl *noFit = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, 88.0, 88.0)];
    noFit.center = CGPointMake((CGRectGetMaxX(panels[0].frame) + CGRectGetMinX(panels[1].frame)) / 2.0, CGRectGetMidY(panels[0].frame) + 96.0);
    noFit.layer.cornerRadius = 44.0; noFit.clipsToBounds = YES;
    noFit.layer.borderWidth = 2.0; noFit.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    UIVisualEffectView *nfBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    nfBlur.frame = noFit.bounds; nfBlur.userInteractionEnabled = NO; [noFit addSubview:nfBlur];
    UIImageView *nfGlyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"macwindow" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24.0 weight:UIImageSymbolWeightMedium]]];
    nfGlyph.tintColor = [UIColor labelColor]; nfGlyph.contentMode = UIViewContentModeCenter; nfGlyph.frame = CGRectMake(0, 16.0, 88.0, 32.0); nfGlyph.userInteractionEnabled = NO;
    UILabel *nfLabel = [UILabel new]; nfLabel.text = @"No Fit"; nfLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold]; nfLabel.textColor = [UIColor labelColor];
    nfLabel.textAlignment = NSTextAlignmentCenter; nfLabel.frame = CGRectMake(0, 50.0, 88.0, 20.0); nfLabel.userInteractionEnabled = NO;
    [noFit addSubview:nfGlyph]; [noFit addSubview:nfLabel];
    noFit.isAccessibilityElement = YES; noFit.accessibilityLabel = @"No Fit"; noFit.accessibilityTraits = UIAccessibilityTraitButton;
    noFit.accessibilityHint = @"Opens the window in the middle, untiled.";
    __weak UIControl *wnf = noFit;
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wnf.transform = CGAffineTransformMakeScale(0.94, 0.94); }]; }] forControlEvents:UIControlEventTouchDown];
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [UIView animateWithDuration:0.12 animations:^{ wnf.transform = CGAffineTransformIdentity; }]; }] forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [noFit addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(@"none", @"No Fit tapped"); }] forControlEvents:UIControlEventTouchUpInside];
    [o addSubview:noFit]; [panels addObject:noFit];   // (it comes in with the panels, after them)
    UIVisualEffectView *pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    UILabel *q = [UILabel new]; q.text = [NSString stringWithFormat:@"Where should %@ go?", newName]; q.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; q.textColor = [UIColor labelColor];
    q.accessibilityTraits = UIAccessibilityTraitHeader;
    [q sizeToFit];
    CGRect usable = DMLayoutFrameWindow(@"fill");   // (the windows' desktop, as the panels: FitQuestionPlace.h)
    CGFloat pillW = q.bounds.size.width + 44.0, pillX = (host.bounds.size.width - pillW) / 2.0;
    // (Settings > Dock > Position: the panels stand in the desktop beside a side Dock, and the title over their seam, No Fit's middle -- centred on the screen it was
    //  26 to 34 pt off it, over one panel, M1 F2 / A12Z F7, 1.8.2.2. At the bottom the seam is the screen's middle: as before.)
    if (!DMIsExtMenuHost(host) && DMDockSideNow([UIScreen mainScreen].bounds.size)) pillX = MSBDDockSideTitleX(noFit.center.x, pillW, host.bounds.size.width, 12.0);
    pill.frame = CGRectMake(pillX, MSBDFitQuestionTitleY(usable), pillW, 40.0);
    pill.layer.cornerRadius = 20.0; pill.clipsToBounds = YES; pill.userInteractionEnabled = NO;
    q.frame = CGRectMake(22.0, 0, q.bounds.size.width, 40.0);
    [pill.contentView addSubview:q]; [o addSubview:pill];
    // in: the dim fades up, the two halves rise into place one after the other, the question drops in from above
    o.alpha = 0.0;
    // (Reduce Motion: everything fades in together in one short ease-in-out, the panels with only a tiny scale, the question without the drop)
    BOOL rmIn = MSBReduceMotion();
    for (UIView *pn in panels) { pn.alpha = 0.0; pn.transform = rmIn ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9); }
    pill.alpha = 0.0; pill.transform = rmIn ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, -16.0);
    if (rmIn) {
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            o.alpha = 1.0; pill.alpha = 1.0;
            for (UIView *pn in panels) { pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; }
        } completion:nil];
    } else {
    [UIView animateWithDuration:0.2 animations:^{ o.alpha = 1.0; }];
    for (NSUInteger i = 0; i < panels.count; i++) {
        UIView *pn = panels[i];
        [UIView animateWithDuration:0.5 delay:0.05 + 0.07 * i usingSpringWithDamping:0.78 initialSpringVelocity:0.3 options:0 animations:^{ pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; } completion:nil];
    }
    [UIView animateWithDuration:0.45 delay:0.12 usingSpringWithDamping:0.8 initialSpringVelocity:0.2 options:0 animations:^{ pill.alpha = 1.0; pill.transform = CGAffineTransformIdentity; } completion:nil];
    }
    DMLog([NSString stringWithFormat:@"[aerial] asking which side %@ goes on (left %@, right %@)%@, panels %@ / %@", newBundle, leftBundle, rightBundle, rebuilt ? @" -- rebuilt after a turn" : @"",
           NSStringFromCGRect(panels[0].frame), NSStringFromCGRect(panels[1].frame)]);
}

// ---- swap the windows of a tiled layout ---------------------------------------------------------------------------------------------------
// Left/right (horizontally opposed) or top/bottom (vertically opposed) windows exchange places: the layout is mirrored. A swap is only offered
// when at least two windows are open, all of them sit in one of the tile slots, and mirroring moves at least one of them.
static BOOL DMSwapPlan(BOOL horizontal, NSMutableArray<UIView *> *stagesOut, NSMutableArray<NSString *> *slotsOut) {
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) if (!st.hidden && !DMStageMinimized(st) && DMStageBundle(st).length) [open addObject:st];
    if (open.count < 2) return NO;
    NSMutableSet *used = [NSMutableSet set];
    BOOL changes = NO;
    for (UIView *st in open) {
        NSString *slot = DMSlotNameForFrame(st.frame);
        if (!slot) return NO;
        NSString *target = DMMirrorSlot(slot, horizontal);
        if ([used containsObject:target]) return NO;
        [used addObject:target];
        if (![target isEqualToString:slot]) changes = YES;
        [stagesOut addObject:st]; [slotsOut addObject:target];
    }
    return changes;
}
// (Stage Manager as the engine: the same plans from each window's frame on the screen, applied to the stage in one go)
static BOOL DMSMSwapPlan(BOOL horizontal, NSMutableDictionary<NSString *, NSString *> *out) {
    id work = DMSMWorkingStage();
    NSDictionary<NSString *, NSValue *> *open = DMSMOpenWindowFrames();
    if (open.count < 2) return NO;
    NSMutableSet *used = [NSMutableSet set];
    BOOL changes = NO;
    for (NSString *b in open) {
        NSString *slot = DMSMSlotNameForFrameIn(open[b].CGRectValue, work);
        if (!slot) return NO;
        NSString *target = DMMirrorSlot(slot, horizontal);
        if ([used containsObject:target]) return NO;
        [used addObject:target];
        if (![target isEqualToString:slot]) changes = YES;
        out[b] = target;
    }
    return changes;
}
static BOOL DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots) {
    id work = DMSMWorkingStage();
    NSDictionary<NSString *, NSValue *> *open = DMSMOpenWindowFrames();
    if (open.count != 3) return NO;
    NSString *half = nil, *halfName = nil; NSMutableDictionary<NSString *, NSString *> *bySlot = [NSMutableDictionary dictionary];
    for (NSString *b in open) {
        NSString *slot = DMSMSlotNameForFrameIn(open[b].CGRectValue, work);
        if (!slot) return NO;
        bySlot[slot] = b;
        if ([@[@"left", @"right", @"top", @"bottom"] containsObject:slot]) { if (half) return NO; half = b; halfName = slot; }
    }
    if (!half) return NO;
    NSString *a = bySlot[DMOtherHalfQuarter(halfName, YES)], *c = bySlot[DMOtherHalfQuarter(halfName, NO)];
    if (!a || !c) return NO;
    if (halfB) *halfB = half;
    if (halfSlot) *halfSlot = halfName;
    if (quarterBs) *quarterBs = @[a, c];
    if (quarterSlots) *quarterSlots = @[DMOtherHalfQuarter(halfName, YES), DMOtherHalfQuarter(halfName, NO)];
    return YES;
}
static BOOL DMSwapAvailable(BOOL horizontal) {
    if (DMSMEngine()) return DMSMSwapPlan(horizontal, [NSMutableDictionary dictionary]);
    return DMActiveEngine() != DMEngineNone && DMSwapPlan(horizontal, [NSMutableArray array], [NSMutableArray array]);
}
static void DMSwapWindows(BOOL horizontal) {
    if (DMSMEngine()) {
        NSMutableDictionary *plan = [NSMutableDictionary dictionary];
        if (DMSMSwapPlan(horizontal, plan)) { DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan); }   // (each a placement of ours, P4-1)
        return;
    }
    NSMutableArray<UIView *> *stages = [NSMutableArray array]; NSMutableArray<NSString *> *slots = [NSMutableArray array];
    if (!DMSwapPlan(horizontal, stages, slots)) return;
    gMoveKeepsOrder = YES;
    for (NSUInteger i = 0; i < stages.count; i++) {
        NSString *b = DMStageBundle(stages[i]);
        DMTitleRecordEngineTo(stages[i], DMLayoutFrame(slots[i]));   // (a placement of ours, P4-1)
        DMAerialMoveStage(stages[i], DMLayoutFrame(slots[i]), nil);
        if (gFitGroup && [gFitGroup containsObject:b]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[b] = slots[i]; }
    }
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[window] swapped %@ opposed windows (%lu)", horizontal ? @"horizontally" : @"vertically", (unsigned long)stages.count]);
}

// Which layout the active app's window is in right now (a tick in the Window menu): its frame is compared with every layout's frame, so moving or resizing
// the window takes the tick away (or moves it to the layout the window ends up matching).
static NSString *DMCurrentLayoutName(void) {
    NSString *bundleID = [DMActiveApp() bundleIdentifier];
    if (!bundleID.length) return nil;
    CGRect f = CGRectNull;
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) {
        UIView *stage = DMStageForBundle(bundleID);
        if (stage && !stage.hidden && !DMStageMinimized(stage) && ![objc_getAssociatedObject(stage, kStageClosingKey) boolValue]) f = stage.frame;
    } else if (DMActiveEngine() == DMEngineMilkyWay) {
        UIView *window = DMFindMilkyWayWindow(bundleID);
        if (window && !DMWindowMinimized(window)) f = window.frame;
    } else if (DMSMEngine()) {   // (the whole window: the card and our title bar above it -- the active app's front window, M-2)
        NSString *smKey = DMSMFrontWindowKey();
        if (![DMSMKeyBundle(smKey) isEqualToString:bundleID]) smKey = bundleID;
        UIView *card = DMSMCardFor(smKey);
        if (card) { CGRect c = [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; f = CGRectMake(c.origin.x, c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH); }   // (the switcher window is in the native portrait space of the screen)
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[sm] layout name for %@: card %@, window frame %@, left would be %@", bundleID, card, NSStringFromCGRect(f), NSStringFromCGRect(DMLayoutFrame(@"left"))]);
    }
    if (CGRectIsNull(f)) return nil;
    for (NSString *name in @[@"fill", @"center", @"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright", @"small", @"medium", @"large"]) {
        CGRect t = DMLayoutFrame(name);
        if (CGRectIsNull(t)) continue;
        if (fabs(t.origin.x - f.origin.x) < 6.0 && fabs(t.origin.y - f.origin.y) < 6.0 && fabs(t.size.width - f.size.width) < 6.0 && fabs(t.size.height - f.size.height) < 6.0) return name;
    }
    return nil;
}
// ---- swap a half with a quarter ---------------------------------------------------------------------------------------------------------------
// Three windows: one has a half of the screen, the other two the quarters of the other half. The half's window and one of the quarter windows change places;
// with two quarter windows to choose from, the two quarters light up over the dimmed screen and a tap picks the one that trades with the half.
static NSString *DMOtherHalfQuarter(NSString *halfSlot, BOOL first) {
    static NSDictionary *q;
    if (!q) q = @{@"left": @[@"topright", @"bottomright"], @"right": @[@"topleft", @"bottomleft"], @"top": @[@"bottomleft", @"bottomright"], @"bottom": @[@"topleft", @"topright"]};
    return q[halfSlot][first ? 0 : 1];
}
static BOOL DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots) {
    NSMutableArray<UIView *> *open = [NSMutableArray array];
    for (UIView *st in DMAerialStages()) if (!st.hidden && !DMStageMinimized(st) && DMStageBundle(st).length) [open addObject:st];
    if (open.count != 3) return NO;
    UIView *half = nil; NSString *halfName = nil; NSMutableDictionary<NSString *, UIView *> *bySlot = [NSMutableDictionary dictionary];
    for (UIView *st in open) {
        NSString *slot = DMSlotNameForFrame(st.frame);
        if (!slot) return NO;
        bySlot[slot] = st;
        if ([@[@"left", @"right", @"top", @"bottom"] containsObject:slot]) { if (half) return NO; half = st; halfName = slot; }
    }
    if (!half) return NO;
    UIView *a = bySlot[DMOtherHalfQuarter(halfName, YES)], *b = bySlot[DMOtherHalfQuarter(halfName, NO)];
    if (!a || !b) return NO;
    if (halfStage) *halfStage = half;
    if (halfSlot) *halfSlot = halfName;
    if (quarterStages) *quarterStages = @[a, b];
    if (quarterSlots) *quarterSlots = @[DMOtherHalfQuarter(halfName, YES), DMOtherHalfQuarter(halfName, NO)];
    return YES;
}
static BOOL DMHalfQuarterAvailable(void) {
    if (DMSMEngine()) return DMSMHalfQuarterPlan(NULL, NULL, NULL, NULL);
    // (every engine of ours, as the Swap rows above: the plan and the move take MilkyWay4's windows as they take Aerial's and Zetsu's, and the row
    //  was left greyed on MilkyWay4 by naming the other two here -- audit L30 of 1.8.7.2; Mac test tools/test-swaphalfquarter.sh)
    return DMActiveEngine() != DMEngineNone && DMHalfQuarterPlan(NULL, NULL, NULL, NULL);
}
static void DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) {
    if (!half || !quarter) return;
    gMoveKeepsOrder = YES;
    NSString *hb = DMStageBundle(half), *qb = DMStageBundle(quarter);
    DMTitleRecordEngineTo(half, DMLayoutFrame(quarterSlot)); DMTitleRecordEngineTo(quarter, DMLayoutFrame(halfSlot));   // (placements of ours, P4-1)
    DMAerialMoveStage(half, DMLayoutFrame(quarterSlot), nil);
    DMAerialMoveStage(quarter, DMLayoutFrame(halfSlot), nil);
    if (gFitGroup) {
        if ([gFitGroup containsObject:hb]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[hb] = quarterSlot; }
        if ([gFitGroup containsObject:qb]) { if (!gFitSlots) gFitSlots = [NSMutableDictionary dictionary]; gFitSlots[qb] = halfSlot; }
    }
    gMoveKeepsOrder = NO;
    DMLog([NSString stringWithFormat:@"[window] swapped the half (%@, %@) with the quarter (%@, %@)", hb, halfSlot, qb, quarterSlot]);
}
static void DMSwapHalfWithQuarter(void) {
    // (the plan as apps and slots, whichever engine; apply(i): the half trades places with quarter i)
    NSString *halfB = nil, *halfSlot = nil; NSArray<NSString *> *quarterBs = nil, *slots = nil;
    void (^apply)(NSInteger) = nil;
    if (DMSMEngine()) {
        if (!DMSMHalfQuarterPlan(&halfB, &halfSlot, &quarterBs, &slots)) return;
        NSString *hb = halfB, *hs = halfSlot; NSArray *qb = quarterBs, *qs = slots;
        apply = ^(NSInteger i) { NSDictionary *plan = @{hb: qs[i], qb[i]: hs}; DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan); };   // (placements of ours, P4-1)
    } else {
        UIView *half = nil; NSArray<UIView *> *quarters = nil;
        if (!DMHalfQuarterPlan(&half, &halfSlot, &quarters, &slots)) return;
        halfB = DMStageBundle(half); quarterBs = @[DMStageBundle(quarters[0]) ?: @"", DMStageBundle(quarters[1]) ?: @""];
        NSString *hs = halfSlot; NSArray *qs = slots;
        apply = ^(NSInteger i) { DMApplyHalfQuarterSwap(half, hs, quarters[i], qs[i]); };
    }
    UIView *host = DMMenuHost();
    if (!host) { apply(0); return; }
    NSString *halfName = DMCall(DMProxyForBundle(DMSMKeyBundle(halfB) ?: halfB), @"localizedName") ?: DMSMKeyBundle(halfB) ?: halfB;   // (a window key: its app's name)
    UIControl *o = DMMakeOverlay(host, 0.32);
    __block BOOL decided = NO;
    void (^choose)(NSInteger) = ^(NSInteger index) {
        if (decided) return; decided = YES;
        DMCloseOverlay();
        if (index >= 0) apply(index);
    };
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(-1); }] forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(o, kOverlayEscapeKey, ^{ choose(-1); }, OBJC_ASSOCIATION_COPY_NONATOMIC);   // (the escape gesture: as a tap outside, nothing traded)
    NSMutableArray<UIView *> *panels = [NSMutableArray array];
    for (NSInteger i = 0; i < 2; i++) {
        NSString *qName = DMCall(DMProxyForBundle(DMSMKeyBundle(quarterBs[i]) ?: quarterBs[i]), @"localizedName") ?: DMSMKeyBundle(quarterBs[i]) ?: quarterBs[i];
        UIControl *panel = DMSidePanel(slots[i], qName, [NSString stringWithFormat:@"Trades places with %@", halfName]);
        [panel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { choose(i); }] forControlEvents:UIControlEventTouchUpInside];
        [o addSubview:panel]; [panels addObject:panel];
    }
    UIVisualEffectView *pill = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    UILabel *q = [UILabel new]; q.text = [NSString stringWithFormat:@"Which app should trade places with %@?", halfName]; q.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; q.textColor = [UIColor labelColor];
    q.accessibilityTraits = UIAccessibilityTraitHeader;
    [q sizeToFit];
    CGRect usable = DMLayoutFrameWindow(@"fill");   // (the windows' desktop, as the panels: FitQuestionPlace.h)
    CGFloat pillW = q.bounds.size.width + 44.0, pillX = (host.bounds.size.width - pillW) / 2.0;
    // (beside a side Dock over the desktop's middle, as the side question's title: DMShowSidePrompt)
    if (!DMIsExtMenuHost(host) && DMDockSideNow([UIScreen mainScreen].bounds.size)) pillX = MSBDDockSideTitleX(CGRectGetMidX(usable), pillW, host.bounds.size.width, 12.0);
    pill.frame = CGRectMake(pillX, MSBDFitQuestionTitleY(usable), pillW, 40.0);
    pill.layer.cornerRadius = 20.0; pill.clipsToBounds = YES; pill.userInteractionEnabled = NO;
    q.frame = CGRectMake(22.0, 0, q.bounds.size.width, 40.0);
    [pill.contentView addSubview:q]; [o addSubview:pill];
    // in: the dim fades up, the two quarters rise into place one after the other, the question drops in from above
    o.alpha = 0.0;
    // (Reduce Motion: everything fades in together in one short ease-in-out, the panels with only a tiny scale, the question without the drop)
    BOOL rmIn = MSBReduceMotion();
    for (UIView *pn in panels) { pn.alpha = 0.0; pn.transform = rmIn ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9); }
    pill.alpha = 0.0; pill.transform = rmIn ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, -16.0);
    if (rmIn) {
        [UIView animateWithDuration:kMSBRMDuration delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            o.alpha = 1.0; pill.alpha = 1.0;
            for (UIView *pn in panels) { pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; }
        } completion:nil];
    } else {
    [UIView animateWithDuration:0.2 animations:^{ o.alpha = 1.0; }];
    for (NSUInteger i = 0; i < panels.count; i++) {
        UIView *pn = panels[i];
        [UIView animateWithDuration:0.5 delay:0.05 + 0.07 * i usingSpringWithDamping:0.78 initialSpringVelocity:0.3 options:0 animations:^{ pn.alpha = 1.0; pn.transform = CGAffineTransformIdentity; } completion:nil];
    }
    [UIView animateWithDuration:0.45 delay:0.12 usingSpringWithDamping:0.8 initialSpringVelocity:0.2 options:0 animations:^{ pill.alpha = 1.0; pill.transform = CGAffineTransformIdentity; } completion:nil];
    }
    __weak UIControl *wo = o;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gOverlay && gOverlay == wo) choose(-1); });
    DMLog([NSString stringWithFormat:@"[window] asking which quarter trades places with the half %@", halfName]);
}

// Minimizes every open window (or Aerial stage) at once, the same way each one minimizes individually — not a distinct "all windows"
// concept of its own, just DMMinimizeStage/DMMinimizeWindow called once per window currently on screen. Already-minimized or hidden
// windows are skipped (nothing to do, and re-minimizing would just restart their own animation pointlessly). Our own windows (Finder,
// TextEdit) go too, into the Dock's Finder icon as with their yellow light, whichever engine runs (they were left on screen: M1 report 27 Oct).
static NSUInteger DMUnpinnedVisibleWindowCount(void) {
    if (DMSMEngine()) return 0;
    if (DMActiveEngine() == DMEngineZetsu) {
        NSUInteger z = 0;
        for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s) && !DMPinKeepsAtHome(s)) z++;
        return z;
    }
    NSUInteger n = 0;
    for (UIWindow *zw in DMZetsuWindows()) if (!DMPinKeepsAtHome(zw)) n++;
    if (DMActiveEngine() == DMEngineAerial) {
        for (UIView *s in DMAerialStages()) if (!s.hidden && !DMStageMinimized(s) && !DMPinKeepsAtHome(s)) n++;
        return n;
    }
    UIWindow *layer = DMMilkyWayLayer();
    if (layer && !layer.hidden && layer.alpha > 0.05) {
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in layer.subviews) {
            if (!viewClass || ![v isKindOfClass:viewClass] || v.hidden || DMWindowMinimized(v)) continue;
            if ([objc_getAssociatedObject(v, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(v, kStageClosingKey) boolValue]) continue;
            if (!DMPinKeepsAtHome(v)) n++;
        }
    }
    return n;
}
static NSUInteger DMNativeUnpinnedVisibleWindowCount(void) {
    NSUInteger n = 0;
    for (DMNativeWindow *w in gNativeWindows) if (!w.hidden && w.superview && !DMPinKeepsAtHome(w)) n++;
    return n;
}
static void DMMinimizeAllWindows(void) {
    for (DMNativeWindow *nw in [gNativeWindows copy]) if (!nw.hidden && nw.superview) [nw minimize];
    if (DMSMEngine()) {   // Stage Manager: each window's own Minimize, a moment apart (one stage transition at a time) -- every window, two of one app too
        NSArray<NSString *> *bundles = DMSMWindowKeys();
        for (NSUInteger i = 0; i < bundles.count; i++) {
            NSString *b = bundles[i];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMWindowAction(b, @"removeFromSet"); });
        }
        return;
    }
    // (the Recent Windows Strip, 1.8.8.4: every window these loops take gets its slot first, so each flies into its place in the final list, 30 ms
    //  apart -- RecentStrip.h; nil with the strip off)
    NSArray<UIView *> *burst = DMRStripBurstBegin();
    if (DMActiveEngine() == DMEngineZetsu) {   // Zetsu as the engine: each window fades away like an Aerial stage (not Zetsu's own title-bar pill)
        for (UIView *w in [DMAerialStages() copy]) if (!w.hidden && !DMStageMinimized(w)) DMMinimizeStage(w);
        DMRStripBurstEnd(burst);
        return;
    }
    if (DMActiveEngine() == DMEngineAerial) {
        for (UIView *stage in [DMAerialStages() copy]) {
            if (stage.hidden || DMStageMinimized(stage) || !DMStageBundle(stage).length) continue;
            DMMinimizeStage(stage);
        }
    } else if (DMActiveEngine() == DMEngineMilkyWay) {
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in [DMMilkyWayLayer().subviews copy]) {
            if (viewClass && [v isKindOfClass:viewClass] && !v.hidden && !DMWindowMinimized(v)) DMMinimizeWindow(v);
        }
    }
    DMRStripBurstEnd(burst);
    // Zetsu parity: independent of which of the two engines above is active (Zetsu can have windows open alongside/instead of either),
    // so this runs regardless, not as another `else if`. -MinibtnEvent is a real, existing ZetsuAppController method (confirmed via
    // methsearch on a live instance) -- the same one its own minimize button already calls; this fires it directly the way DMForceQuitBundle
    // above already does for -CloseAppWindow:, not a reimplementation of what it does.
    for (UIWindow *zw in DMZetsuWindows()) {
        id appCtl = nil; @try { appCtl = [zw valueForKey:@"ZetsuApp"]; } @catch (id e) {}
        SEL miniSel = NSSelectorFromString(@"MinibtnEvent");
        if ([appCtl respondsToSelector:miniSel]) ((void (*)(id, SEL))objc_msgSend)(appCtl, miniSel);
    }
}
__attribute__((noinline)) static void DMMinimizeNativeWindowsForHome(void) {
    for (DMNativeWindow *nw in [gNativeWindows copy]) {
        if (!nw.hidden && nw.superview && !DMPinKeepsAtHome(nw)) [nw minimize];
    }
}
__attribute__((noinline)) static void DMMinimizeAllForHome(void) {
    DMMinimizeNativeWindowsForHome();
    if (DMSMEngine()) {
        DMSMMinimizeUnpinnedForHome(@"Home");
        return;
    }
    NSMutableArray<UIView *> *taking = [NSMutableArray array];
    DMEngine e = DMActiveEngine();
    if (e == DMEngineZetsu) {
        for (UIView *w in [DMAerialStages() copy]) if (!w.hidden && !DMStageMinimized(w) && !DMPinKeepsAtHome(w)) [taking addObject:w];
        NSArray<UIView *> *burst = DMRStripBurstBeginForViews(taking);
        for (UIView *w in taking) DMMinimizeStage(w);
        DMRStripBurstEnd(burst);
        return;
    }
    if (e == DMEngineAerial) {
        for (UIView *stage in [DMAerialStages() copy]) {
            if (stage.hidden || DMStageMinimized(stage) || !DMStageBundle(stage).length || DMPinKeepsAtHome(stage)) continue;
            [taking addObject:stage];
        }
    } else if (e == DMEngineMilkyWay) {
        Class viewClass = objc_getClass("AXWindowView");
        for (UIView *v in [DMMilkyWayLayer().subviews copy]) {
            if (viewClass && [v isKindOfClass:viewClass] && !v.hidden && !DMWindowMinimized(v) && !DMPinKeepsAtHome(v)) [taking addObject:v];
        }
    }
    NSArray<UIView *> *burst = DMRStripBurstBeginForViews(taking);
    if (e == DMEngineAerial) {
        for (UIView *stage in taking) DMMinimizeStage(stage);
    } else if (e == DMEngineMilkyWay) {
        for (UIView *v in taking) DMMinimizeWindow(v);
    }
    DMRStripBurstEnd(burst);
    for (UIWindow *zw in DMZetsuWindows()) {
        if (DMPinKeepsAtHome(zw)) continue;
        id appCtl = nil; @try { appCtl = [zw valueForKey:@"ZetsuApp"]; } @catch (id e) {}
        SEL miniSel = NSSelectorFromString(@"MinibtnEvent");
        if ([appCtl respondsToSelector:miniSel]) ((void (*)(id, SEL))objc_msgSend)(appCtl, miniSel);
    }
}
// ---- Home Minimizes Windows (1.7.9; the switch: gHomeMinimizes, above DMMinimize) ----
// A Home the user makes -- the Home gesture's lift that SpringBoard activates as Home (MacSwitcher.h DMMSWActOrig: the bottom edge, four fingers,
// the trackpad), a Home button press (not Cmd-H's, which runs the same press: DMHomeFromKeys) -- minimizes the windows on screen, as Minimize All
// Windows does: into their Dock icons (with Reduce Motion: a fade), each back when its app is opened (DMSurfaceWindowForApp) or from the Dock,
// the windows of other desktops untouched (they are not on screen). SpringBoard's own Home goes on as always (a full-screen app goes to the
// background). With Aerial, Zetsu and MilkyWay4 the windows float over the Home Screen, where SpringBoard often is already: such a Home makes no
// transition, and these two are what there is to see. The Stage Manager engine's windows go with SpringBoard's Home transition itself (SMHome.h);
// only our own windows are left for this there. The rule: HomeAway.h (Mac-tested, tools/test-homeaway.sh).
// Crash map: every DMHomeAway... function and block is Home Minimizes Windows' (tools/crashmap-rules.txt homeMinimizes): a crash in them turns that
// switch off, which stops all of them. The ones another part's code calls stay out of line (noinline), so -Os does not put them inside that
// part's function and the crash with them (the Home button's hooks, the gesture's lift, the tick, the preferences' read: 1.8.8.1, B13).
#include "HomeAway.h"
static double gHomeAwayLiftAt = -100, gHomeAwayPressAt = -100;
// Adapt to Trackpad & Mouse (1.8.8.1; HomeAway.h DMHomeAwayOn): Settings > Windows & Multitasking > Adapt to Trackpad & Mouse, under Home Minimizes
// Windows (homeMinimizesAdapt, on unless switched off, for every user, updaters too: nothing stored changes meaning). With a trackpad or mouse
// connected Home leaves the windows where they are, as on a Mac; used by hand Home minimizes them. Asked fresh at each Home that would minimize,
// after every other answer (ours, the keyboard's, the Cover Sheet or Control Center, Guided Access, no window on screen), so the pointer is read only
// for a Home it can change; with Adapt off (the crash guard's off for it) none of this runs and Home is 1.8.8's. The engines' Homes and our own
// windows: DMHomeAwayRun below; the Stage Manager engine's: SMHome.h (its Home transition, and the Home gesture's look, once per gesture). The Home
// hooks go in and the early outs keep reading the switch itself: this is always a subset of it, and the hooks must be in for the Homes by hand.
static BOOL gHomeAdapt = NO;   // (DMLoadPrefs: on unless switched off)
// A trackpad or mouse connected now: the Haptic Touch menus' answer (DMCtxPointerNow), SpringBoard's pointer manager asked fresh (Smart Connector and
// Bluetooth, keyboards with a built-in trackpad; a keyboard alone is not one), the 2 s poll only where the manager cannot be asked. Our test vmouse
// (ptrtool) counts, as the device rows need. (When "Use iPad as Trackpad" lands, its own virtual mouse must not count here: the hands are on the
// iPad then -- plans/virtual-pointer-design.md, the isHardwarePointingDeviceAttached audit.) Main thread. Debug builds only: /tmp/msb-noptr = none,
// /tmp/msb-fakeptr = one (DMTestFlag: release builds read no flag). Out of line: the crash map's rule for it (tools/crashmap-rules.txt homeAdapt).
__attribute__((noinline)) static int DMHomeAdaptPointer(void) {
    if (DMTestFlag("/tmp/msb-noptr")) return 0;
    if (DMTestFlag("/tmp/msb-fakeptr")) return 1;
    static int sig = -1;   // (-[SBMousePointerManager isHardwarePointingDeviceAttached] as we call it, B@:, checked once)
    id mgr = DMCall([UIApplication sharedApplication], @"mousePointerManager");
    SEL s = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    if (mgr && sig < 0) {
        Method m = class_getInstanceMethod(object_getClass(mgr), s);
        sig = m && [DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), NULL)] ? 1 : 0;
        if (!sig) DMLog(@"[homeaway] SpringBoard's pointer manager is not as expected here: Adapt to Trackpad & Mouse goes by the 2 s pointer check");
    }
    if (sig == 1 && [mgr respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s) ? 1 : 0;
    return gDMPointerAttached ? 1 : 0;
}
// Home Minimizes Windows as it applies to this Home (HomeAway.h DMHomeAwayOn): the switch, unless Adapt to Trackpad & Mouse is on and a trackpad or
// mouse is connected. The pointer is read only with both on. *pointer (or NULL): what was read, -1 when nothing was (the debug lines). Out of line, as
// DMHomeAdaptPointer.
__attribute__((noinline)) static BOOL DMHomeAdaptMinimizes(int *pointer) {
    int p = gHomeMinimizes && gHomeAdapt ? DMHomeAdaptPointer() : -1;
    if (pointer) *pointer = p;
    if (p == 1) DM_FEATURE_MARK("home-adapt-keeps-windows");
    if (p >= 0 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[homeaway] Adapt to Trackpad & Mouse: %@", p ? @"a trackpad or mouse is connected (pointer 1): this Home leaves the windows"
                                                                                                                 : @"no trackpad or mouse (pointer 0): this Home minimizes the windows"]);
    return DMHomeAwayOn(gHomeMinimizes, gHomeAdapt, p == 1);
}
// (the Cover Sheet or Control Center over the screen: a Home press closes that, not the desktop -- read before SpringBoard handles the press, whose
//  own handling starts their dismissal; for a lift, SpringBoard's switcher gesture ran, so neither was up)
static BOOL DMHomeAwayCovered(void) { return DMCoverSheetShown() || DMControlCenterActive(); }
__attribute__((noinline)) static BOOL DMHomeAwayPressCovered(void) { return gHomeMinimizes && DMHomeAwayCovered(); }   // (MacSwitcherButton.h: nothing read with the switch off)
static void DMHomeAwayRun(NSString *how, BOOL ours, BOOL keys, BOOL coveredBefore) {   // (after SpringBoard's own handling of the lift or the press, on the next turn)
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL sm = DMSMEngine();
        unsigned engineWins = sm ? 0 : (unsigned)DMUnpinnedVisibleWindowCount(), ourWins = (unsigned)DMNativeUnpinnedVisibleWindowCount();
        int what = DMHomeAwayWhat(gHomeMinimizes, ours, keys, coveredBefore || DMHomeAwayCovered(), MSBDGuidedAccessActive(), sm, engineWins, ourWins), pointer = -1;
        // (Adapt to Trackpad & Mouse: asked last, only for a Home that would minimize -- never ours, the keyboard's, a covered one, Guided Access's
        //  or one with no window on screen)
        if (what != DMHomeAwayNone && !DMHomeAdaptMinimizes(&pointer)) what = DMHomeAwayNone;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[homeaway] %@: %@ (ours %d, keyboard %d, adapt %d, pointer %d, %u engine windows, %u of ours%@)", how,
            what == DMHomeAwayAll ? @"every unpinned window minimized" : what == DMHomeAwayOurs ? @"our own unpinned windows minimized (the engine's go with its Home)"
            : pointer == 1 ? @"nothing (a trackpad or mouse is connected: Adapt to Trackpad & Mouse)" : @"nothing",
            ours, keys, gHomeAdapt, pointer, engineWins, ourWins, sm ? @", Stage Manager engine" : @""]);
        if (what == DMHomeAwayNone) return;
        DM_FEATURE_MARK("home-minimizes-windows");
        if (what == DMHomeAwayOurs) { DMMinimizeNativeWindowsForHome(); return; }
        DMMinimizeAllForHome();
    });
}
__attribute__((noinline)) static void DMHomeAwayLift(void) {   // (MacSwitcher.h: SpringBoard is given Home for the gesture's lift -- once per gesture, HomeAway.h)
    if (!gHomeMinimizes || !DMHomeAwayOnce(CACurrentMediaTime(), &gHomeAwayLiftAt)) return;
    DMHomeAwayRun(@"a Home gesture", DMHomeIsOurs(), NO, NO);
}
__attribute__((noinline)) static void DMHomeAwayPress(BOOL handled, BOOL coveredBefore) {   // (MacSwitcherButton.h: SpringBoard has handled a single press -- once, whichever variant ran)
    if (!gHomeMinimizes || !DMHomeAwayOnce(CACurrentMediaTime(), &gHomeAwayPressAt)) return;
    DMHomeAwayRun([NSString stringWithFormat:@"a Home press (SpringBoard's answer %d%@)", handled, coveredBefore ? @", over the Cover Sheet or Control Center" : @""], DMHomeIsOurs(), DMHomeFromKeys(), coveredBefore);
}
// iPadOS's App Switcher closes to the Home Screen by a tap beside its cards too (-[SBFluidSwitcherViewController _handleDismissTapGesture:], the
// event SBTapOutsideToDismissSwitcherModifierEvent: Home, read on 15.6.1): with the windows' own cards there (WindowCards.h), that is a Home from
// the windows as Stage Manager's is (its Home rule sees that one as a Home from the App Switcher). Only for iPadOS's main App Switcher (Slide
// Over's floating one closes the same way and is no Home); a card's tap is didSelectContainer:'s (DMCardTakes).
static void (*o_HomeAwayDismissTap)(id, SEL, id);
static void DMHomeAwayDismissTap(id self, SEL _cmd, id recognizer) {
    BOOL main = gHomeMinimizes && !DMSMEngine() && self == DMMainSwitcherContent() && DMMainSwitcherVisible();
    o_HomeAwayDismissTap(self, _cmd, recognizer);
    if (main) DMHomeAwayRun(@"a tap beside the App Switcher's cards", DMHomeIsOurs(), NO, NO);
}
__attribute__((noinline)) static void DMHomeAwayHookDismissTap(void) {   // (once, when Home Minimizes Windows is first on; the exact type only)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBFluidSwitcherViewController");
    SEL s = NSSelectorFromString(@"_handleDismissTapGesture:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) { DMLog(@"[homeaway] the App Switcher's tap beside its cards is not as expected here: it minimizes nothing"); return; }
    MSHookMessageEx(c, s, (IMP)DMHomeAwayDismissTap, (IMP *)&o_HomeAwayDismissTap);
}
// Cmd-H: SpringBoard's Home shortcut marked while it runs and when it is done (DMHomeFromKeys: its Home stays SpringBoard's own, as before).
static void (*o_HomeAwayKeysHome)(id, SEL, id);
static void DMHomeAwayKeysHome(id self, SEL _cmd, id sender) {
    gDMKeysHomeAt = CACurrentMediaTime();
    gDMKeysHomeDepth++;
    o_HomeAwayKeysHome(self, _cmd, sender);
    gDMKeysHomeDepth--;
    gDMKeysHomeAt = CACurrentMediaTime();
}
__attribute__((noinline)) static void DMHomeAwayHookKeys(void) {   // (once, when Home Minimizes Windows is first on; the exact type only)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SpringBoard");
    SEL s = NSSelectorFromString(@"_handleGotoHomeScreenShortcut:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) { DMLog(@"[homeaway] SpringBoard's Home shortcut (Cmd-H) is not as expected here: its Home is read as the Home button's"); return; }
    MSHookMessageEx(c, s, (IMP)DMHomeAwayKeysHome, (IMP *)&o_HomeAwayKeysHome);
}
// Any other Home shortcut of SpringBoard's -- Globe-H, if it has an action of its own (not found yet: 15.6.1's Globe-Up has its own,
// _handleOpenAppSwitcherShortcut:, plans/v1.4-integration.md) --: once SpringBoard is up, its key commands for H (-[SpringBoard keyCommands])
// are read, and each action other than Cmd-H's is marked the same way, on its exact type only (the debug log lists what was found).
enum { kDMHomeKeysMax = 4 };
static SEL gDMHomeKeysSel[kDMHomeKeysMax];
static void (*gDMHomeKeysOrig[kDMHomeKeysMax])(id, SEL, id);
static int gDMHomeKeysCount = 0;
static void DMHomeAwayKeysOther(id self, SEL _cmd, id sender) {
    void (*orig)(id, SEL, id) = NULL;
    for (int i = 0; i < gDMHomeKeysCount; i++) if (sel_isEqual(gDMHomeKeysSel[i], _cmd)) orig = gDMHomeKeysOrig[i];
    gDMKeysHomeAt = CACurrentMediaTime();
    gDMKeysHomeDepth++;
    if (orig) orig(self, _cmd, sender);
    gDMKeysHomeDepth--;
    gDMKeysHomeAt = CACurrentMediaTime();
}
__attribute__((noinline)) static void DMHomeAwayScanKeys(void) {   // (once, with SpringBoard up and Home Minimizes Windows on: DMTickBody)
    static BOOL done = NO;
    if (done || !gHomeMinimizes) return;
    done = YES;
    UIApplication *sb = [UIApplication sharedApplication];
    Class k = sb ? object_getClass(sb) : Nil;
    NSArray *cmds = [sb respondsToSelector:@selector(keyCommands)] ? [sb keyCommands] : nil;
    NSMutableString *seen = [NSMutableString string];
    for (UIKeyCommand *c in cmds) {
        if (![c isKindOfClass:[UIKeyCommand class]] || ![[c.input lowercaseString] isEqualToString:@"h"] || !c.action) continue;
        [seen appendFormat:@" %@ (mod 0x%lx)", NSStringFromSelector(c.action), (long)c.modifierFlags];
        if (sel_isEqual(c.action, NSSelectorFromString(@"_handleGotoHomeScreenShortcut:")) || gDMHomeKeysCount >= kDMHomeKeysMax) continue;
        BOOL known = NO;
        for (int i = 0; i < gDMHomeKeysCount; i++) if (sel_isEqual(gDMHomeKeysSel[i], c.action)) known = YES;
        Method m = known || !k ? NULL : class_getInstanceMethod(k, c.action);
        if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) continue;
        gDMHomeKeysSel[gDMHomeKeysCount] = c.action;
        MSHookMessageEx(k, c.action, (IMP)DMHomeAwayKeysOther, (IMP *)&gDMHomeKeysOrig[gDMHomeKeysCount]);
        gDMHomeKeysCount++;
    }
    DMLog([NSString stringWithFormat:@"[homeaway] SpringBoard's key commands for H:%@ -- %d other action(s) marked as the keyboard's", seen.length ? seen : @" none", gDMHomeKeysCount]);
}
static void DMBringAllToFrontNow(void);   // (WindowFront.h: Window > Bring All to Front, as on a Mac -- 1.8.4.1 item 6)
static NSArray *DMWindowListRows(void);   // (... the Window menu's list of the front app's windows)
static BOOL gDMWinMenuAfterActive = NO;   // (B69 D: the Window menu opened again once another display's window is the active one)
// The Window menu (1.8.9.3): with no app or window in front on the bar's display, the Window menu offers only
// the rows that act -- the layouts, the swaps, Minimize All Windows with nothing to minimize are left out, not greyed; their separators go with
// them. With an app or a window in front, every row as before. The rule: common/WindowMenuRule.h (tools/test-windowmenu.sh).
#include "../common/WindowMenuRule.h"
static void DMWindowMenuOnlyActing(NSMutableArray *items, BOOL onlyActing) {
    NSUInteger n = items.count;
    if (!onlyActing || n == 0 || n > 4096) return;
    int *kinds = calloc(n, sizeof(int)), *keep = calloc(n, sizeof(int));
    if (!kinds || !keep) { free(kinds); free(keep); return; }
    for (NSUInteger i = 0; i < n; i++) {
        id it = items[i];
        kinds[i] = it == [NSNull null] ? kMSBDWinMenuSeparator : ([it isKindOfClass:[DMRow class]] && ((DMRow *)it).enabled ? kMSBDWinMenuRowActs : kMSBDWinMenuRowGreyed);
    }
    int shown = MSBDWinMenuKeep(kinds, (int)n, 1, keep);
    NSMutableIndexSet *out = [NSMutableIndexSet indexSet];
    for (NSUInteger i = 0; i < n; i++) if (!keep[i]) [out addIndex:i];
    free(kinds); free(keep);
    [items removeObjectsAtIndexes:out];
    DMLog([NSString stringWithFormat:@"[window] no app or window in front: %d row(s) that act of %lu entries", shown, (unsigned long)n]);
}
static void DMOpenWindowMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    BOOL onTV = DMExternalScreenOf(btn) != nil;
    if (!onTV && DMNativeActiveApp()) { DMOpenNativeWindowMenu(btn); return; }   // (our Finder window in front: the Window menu is about it; the iPad's bar's only, B69)
    // (B69 D: every row here is about the active window -- its layouts, its stage's windows, its swaps. Opened from another display's bar, that bar's
    //  window is made the active one first (the Stage Manager engine) and the menu opens once it is, about it; the other engines can't make a TV's app
    //  active: its window layouts greyed, as with no app)
    NSString *barKey = nil; BOOL otherBar = NO;
    BOOL perBar = (onTV || DMBarFrontTV()) && !gDMWinMenuAfterActive;
    SBApplication *barApp = perBar ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;
    // (the app this bar names -- with another display, that display's own front; the iPad alone, or this bar's window made the active
    //  one just now, the active app -- none: the desktop is in front there, Finder with no window)
    BOOL namesApp = perBar ? barApp != nil : DMActiveApp() != nil;
    if (otherBar && barKey.length) {
        __weak UIButton *weakBtn = btn;
        DMBarFrontWhenActive(barKey, NO, ^{
            UIButton *b = weakBtn;
            if (!b || b.hidden || !b.window || gOverlay) return;   // (gone meanwhile, or another menu opened)
            gDMWinMenuAfterActive = YES; DMOpenWindowMenu(b); gDMWinMenuAfterActive = NO;
        });
        return;
    }
    BOOL enabled = (DMActiveEngine() != DMEngineNone || DMSMEngine()) && DMActiveApp() != nil && !otherBar;
    // (B69 review: such a bar names another app than the active one -- Finder on a display with no window, the other engines' TV app --, so the rows
    //  about the active app's own windows are not offered there either, as with no app: Move to Other Display, Bring All to Front, the list of its
    //  windows. Send All to Back, the swaps and the switches are the desktop's, as before)
    BOOL aboutActive = !otherBar;
    if (enabled && DMAppNeedsFullScreen([DMActiveApp() bundleIdentifier])) enabled = NO;   // a full-screen-only app: its window layouts are greyed out
    NSArray *sections = @[
        @[ @[@"Fill Screen", @"fill"], @[@"Center", @"center"] ],
        @[ @[@"Left Half", @"left"], @[@"Right Half", @"right"], @[@"Top Half", @"top"], @[@"Bottom Half", @"bottom"] ],
        @[ @[@"Top Left", @"topleft"], @[@"Top Right", @"topright"], @[@"Bottom Left", @"bottomleft"], @[@"Bottom Right", @"bottomright"] ],
        @[ @[@"Small", @"small"], @[@"Large", @"large"] ] ];
    NSMutableArray *items = [NSMutableArray array];
    if (DMActiveEngine() != DMEngineNone) {   // "Open Apps as Windows" (Aerial's Control Center toggle / our own switch with MilkyWay) and "Fit to Window", in a section of their own at the top
        DMRow *openRow = [[DMRow alloc] initWithTitle:@"Open Apps as Windows" enabled:YES handler:DMCloseThen(^{
            BOOL now = !DMWindowedLaunchOn();
            DMSetWindowedLaunch(now);
            DMLog([NSString stringWithFormat:@"[window] Open Apps as Windows switched %@", now ? @"on" : @"off"]);
        })];
        openRow.checked = DMWindowedLaunchOn();
        [items addObject:openRow];
        BOOL fit = DMFitEnabled();
        DMRow *fitRow = [[DMRow alloc] initWithTitle:@"Fit to Window" enabled:YES handler:DMCloseThen(^{
            BOOL now = !DMFitEnabled();
            DMSetFitEnabled(now);
            DMLog([NSString stringWithFormat:@"[window] Fit to Window switched %@", now ? @"on" : @"off"]);
        })];
        fitRow.checked = fit;
        [items addObject:fitRow];
        [items addObject:[[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:DMVisibleWindowCount() + DMNativeVisibleWindowCount() > 0 handler:DMCloseThen(^{ DMMinimizeAllWindows(); })]];
        // Bring All to Front, as on a Mac: the front app's windows above the other apps' windows -- and the windows tucked behind a full-screen app over it,
        // as this row did alone before 1.8.4.1 (WindowFront.h DMBringAllToFrontNow; item 6). Send All to Back, ours: the windows behind the full-screen app
        // again, offered while they are pinned in front of it (also after a Dock tap brought the full-screen app over the windows with Windows Behind
        // Full-Screen Apps off: DMBringFullScreenAppForward).
        if (aboutActive && DMVisibleWindowCount() > 0) [items addObject:[[DMRow alloc] initWithTitle:@"Bring All to Front" enabled:YES handler:DMCloseThen(^{ DMBringAllToFrontNow(); })]];
        if ((gWindowsBehindApps || gFullScreenRaised) && gWindowsPinnedForward && DMVisibleWindowCount() > 0)
            [items addObject:[[DMRow alloc] initWithTitle:@"Send All to Back" enabled:YES handler:DMCloseThen(^{ DMToggleWindowsForward(); })]];
        // (the Recent Windows Strip, 1.8.8.4: Move to Strip, the window in front into it, as Command-M with the switch on; stepped aside under a window,
        //  Show Recent Windows brings it out over the windows, as the pointer at the edge does, 1.8.8.2 F29)
        if (aboutActive && DMRStripMoveOffered()) [items addObject:[[DMRow alloc] initWithTitle:@"Move to Strip" enabled:YES handler:DMCloseThen(^{ DMMinimizeActiveApp(); })]];
        if (DMRStripMenuOffered()) [items addObject:[[DMRow alloc] initWithTitle:@"Show Recent Windows" enabled:YES handler:DMCloseThen(^{ DMRStripMenuReveal(); })]];
    } else if (DMSMEngine()) {   // (the same rows as with our other engines)
        DMRow *openRow = [[DMRow alloc] initWithTitle:@"Open Apps as Windows" enabled:YES handler:DMCloseThen(^{
            BOOL now = !DMWindowedLaunchOn();
            DMSetWindowedLaunch(now);
            DMLog([NSString stringWithFormat:@"[window] Open Apps as Windows switched %@ (Stage Manager)", now ? @"on" : @"off"]);
        })];
        openRow.checked = DMWindowedLaunchOn();
        [items addObject:openRow];
        DMRow *fitRow = [[DMRow alloc] initWithTitle:@"Fit to Window" enabled:YES handler:DMCloseThen(^{
            BOOL now = !DMFitEnabled();
            DMSetFitEnabled(now);
            DMLog([NSString stringWithFormat:@"[window] Fit to Window switched %@ (Stage Manager)", now ? @"on" : @"off"]);
            if (now) DMSMFitTick(YES);
        })];
        fitRow.checked = DMFitEnabled();
        [items addObject:fitRow];
        [items addObject:[[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:DMVisibleWindowCount() + DMNativeVisibleWindowCount() > 0 handler:DMCloseThen(^{ DMMinimizeAllWindows(); })]];
        NSString *active = [DMActiveApp() bundleIdentifier];
        if (aboutActive && [UIScreen screens].count > 1 && active.length)   // (a TV or monitor connected: the active app's window to the other screen -- Stage Manager's own move)
            [items addObject:[[DMRow alloc] initWithTitle:@"Move to Other Display" enabled:YES handler:DMCloseThen(^{
                NSString *k = DMSMFrontWindowKey();   // (the active app's front window, M-2)
                DMSMWindowAction([DMSMKeyBundle(k) isEqualToString:active] ? k : active, @"moveToDisplay");
            })]];
        // (Bring All to Front as with the other engines -- the front app's windows above the others, or the windows over a full-screen app first; Send
        //  All to Back while the windows are in front of one: WindowFront.h, 1.8.4.1 item 6)
        if (aboutActive && DMVisibleWindowCount() > 0) [items addObject:[[DMRow alloc] initWithTitle:@"Bring All to Front" enabled:YES handler:DMCloseThen(^{ DMBringAllToFrontNow(); })]];
        if (DMSMFullScreenBundle().length && DMVisibleWindowCount() > 0 && !DMSMWindowsBehindFullScreen())
            [items addObject:[[DMRow alloc] initWithTitle:@"Send All to Back" enabled:YES handler:DMCloseThen(^{ DMSMWindowsForward(NO); })]];
    }
    NSString *currentLayout = DMCurrentLayoutName();
    for (NSArray *section in sections) {
        if (items.count) [items addObject:[NSNull null]];
        for (NSArray *entry in section) {
            NSString *layout = entry[1];
            DMRow *row = [[DMRow alloc] initWithTitle:entry[0] enabled:enabled handler:DMCloseThen(^{ DMWindowLayout(layout); })];
            row.checked = [layout isEqualToString:currentLayout];
            [items addObject:row];
        }
    }
    if (DMActiveEngine() != DMEngineNone || DMSMEngine()) {   // swap the places of opposed windows (only active when there is something to swap)
        [items addObject:[NSNull null]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Swap Top and Bottom" enabled:DMSwapAvailable(NO) handler:DMCloseThen(^{ DMSwapWindows(NO); })]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Swap Left and Right" enabled:DMSwapAvailable(YES) handler:DMCloseThen(^{ DMSwapWindows(YES); })]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Swap Half and Quarter" enabled:DMHalfQuarterAvailable() handler:DMCloseThen(^{ DMSwapHalfWithQuarter(); })]];
    }
    NSArray *listed = DMWindowListRows();   // (the front app's windows, as a Mac's Window menu lists them: a pick brings one to the front -- WindowFront.h)
    if (listed.count && aboutActive) { [items addObject:[NSNull null]]; [items addObjectsFromArray:listed]; }
    DMWindowMenuOnlyActing(items, MSBDWinMenuOnlyActing(namesApp, !onTV && DMNativeActiveApp() != nil));   // (only the rows that act)
    DMPresentMenu(btn, kWinLabelKey, kWinPillKey, items);
    DMLog([NSString stringWithFormat:@"[window] menu opened (active app %@)", [DMActiveApp() bundleIdentifier]]);
}
// ===== the traffic lights: three dots after the Apple logo while an app is full screen =====
@interface DMLightCell : UIButton
@property (nonatomic, strong) UIView *dot;
@property (nonatomic, strong) UIImageView *glyph;
@end
@implementation DMLightCell
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.dot.alpha = highlighted ? 0.7 : 1.0;
}
- (BOOL)accessibilityActivate { return DMAXActivateControl(self); }   // (in the status bar's window, as the bar's buttons: DMAXButton)
- (BOOL)accessibilityPerformEscape { return DMOverlayEscape(nil); }
@end

@interface DMLights : UIView
@property (nonatomic, strong) NSArray<DMLightCell *> *cells;
@property (nonatomic, assign) CGFloat dotCenterY;
@property (nonatomic, assign) CGFloat scale;   // (Menu Bar Size, 1.7.3: the bar's own lights x our items' scale -- 15 pt dots in 25 pt cells at Large; 1 at Small and
                                               //  until set. The windows' title-bar lights keep kLightDot / kLightCell.)
@property (nonatomic, assign) BOOL greenHidden;   // windowing is off: there is nothing for the green button to do
@property (nonatomic, assign) BOOL greenDisabled;   // the app can only run full screen (DMAppNeedsFullScreen): green shown greyed, like macOS
@property (nonatomic, copy) NSString *barKey;   // (B69 C: the full-screen window of another display's front these lights act on, by its key; nil: the active window's)
@end

static char kLightsInwardKey;
@implementation DMLights
- (instancetype)init {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    NSMutableArray *cells = [NSMutableArray array];
    for (int i = 0; i < 3; i++) {
        DMLightCell *c = [DMLightCell buttonWithType:UIButtonTypeCustom];
        c.tag = i;
        UIImageView *glyph = nil;
        c.dot = DMMakeLightDot(i, YES, &glyph);
        c.glyph = glyph;
        [c addSubview:c.dot];
        [c addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:c];
        [cells addObject:c];
    }
    self.cells = cells;
    _scale = 1.0;
    DMLightGroupAttach(self, cells, [cells valueForKey:@"dot"], nil);   // (the active app's own: always colored; symbols on hover or press)
    return self;
}
- (void)setScale:(CGFloat)scale {
    if (!(scale > 0.0) || fabs(scale - _scale) < 0.001) return;
    _scale = scale;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    // (green's arrows say what it does: inward for a full-screen app -- every engine but Stage Manager shows these lights only then --, outward for
    //  a Stage Manager window, which green takes into full screen)
    BOOL inward = !DMSMEngine() || self.barKey.length || DMSMFrontIsFullScreen();   // (another display's front: its full-screen window, B69)
    CGFloat k = self.scale > 0.0 ? self.scale : 1.0, cell = kLightCell * k, dot = kLightDot * k;
    DMLightCell *green = self.cells.count > 2 ? self.cells[2] : nil;
    BOOL resized = fabs(self.cells.firstObject.dot.bounds.size.width - dot) > 0.01;   // (the dots and their symbols at this scale: once per change)
    if (green && green.tag == 2 && ([objc_getAssociatedObject(self, &kLightsInwardKey) boolValue] != inward || resized)) {
        objc_setAssociatedObject(self, &kLightsInwardKey, @(inward), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        green.glyph.image = [UIImage systemImageNamed:DMLightSymbolName(2, inward) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:7.0 * k weight:UIImageSymbolWeightHeavy]];
        green.accessibilityLabel = inward ? @"Exit Full Screen" : @"Full Screen";   // (what VoiceOver says follows the arrows: 1.3.7, audit M-3)
    }
    if (resized) for (DMLightCell *c in self.cells) {
        c.dot.bounds = CGRectMake(0, 0, dot, dot);
        c.dot.layer.cornerRadius = dot / 2.0;
        c.glyph.frame = c.dot.bounds;
        if (c.tag != 2) c.glyph.image = [UIImage systemImageNamed:DMLightSymbolName(c.tag, YES) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:7.0 * k weight:UIImageSymbolWeightHeavy]];
    }
    BOOL rtl = DMBarRTL(self);   // (a right-to-left language: mirrored, red nearest the logo at the right, like a Mac's window buttons then)
    NSInteger shown = self.greenHidden ? 2 : 3;
    for (DMLightCell *c in self.cells) {
        c.frame = CGRectMake((rtl ? MAX(0, shown - 1 - c.tag) : c.tag) * cell, 0, cell, self.bounds.size.height);
        c.dot.center = CGPointMake(cell / 2.0, self.dotCenterY);
        c.hidden = (c.tag == 2 && self.greenHidden);
        if (c.tag == 2) {   // greyed out and inert for a full-screen-only app (macOS shows a disabled green button the same way)
            BOOL off = self.greenDisabled;
            c.enabled = !off;
            c.dot.backgroundColor = off ? [UIColor colorWithWhite:0.62 alpha:0.55] : DMLightColor(2);
            objc_setAssociatedObject(c.dot, kLightDisabledKey, off ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (off) c.glyph.hidden = YES;
        }
    }
    [objc_getAssociatedObject(self, kLightGroupKey) apply];
}

- (void)tapped:(DMLightCell *)cell { DMBarFrontLightTap(cell.tag, self.barKey); }   // (no key: DMLightAction, the active window's, as before)
@end

@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
- (void)dm_layoutLogoBody;
@end
// (forward declarations StatusBar.x had for the code below)
BOOL gRestoringWindowsFlag(void);
// ---- Stage Manager switched off with windows in front: SpringBoard's own reaction waits (1.3.4, the 11:58 abort) ----
%group WindowingOff
%hook SBIconView
- (void)_handleTap {
    if ([gEnginePref isEqualToString:@"off"] && DMAerialInstalled() && DMAerialToggleOn()) {
        CFPreferencesSetAppValue(CFSTR("AerialEnabled"), kCFBooleanFalse, CFSTR("com.uzra.aerial"));
        CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial"));
        %orig;
        CFPreferencesSetAppValue(CFSTR("AerialEnabled"), kCFBooleanTrue, CFSTR("com.uzra.aerial"));
        CFPreferencesAppSynchronize(CFSTR("com.uzra.aerial"));
        return;
    }
    %orig;
}
%end
%end
// ===== FrontBoard's scene monitor released without being invalidated =============================================================================
// The recurring iPad 2 Safe Mode (EXC_BREAKPOINT in -[FBSceneMonitor dealloc]: the Reminders, Clock-on-unlock and WhatsApp crashes, and 2026-09-25 05:58
// when Settings, just restored into a Zetsu window after a respring, was killed during Zetsu's launch burst): FrontBoard asserts that a scene monitor was
// invalidated before it goes away. Zetsu keeps one per window (ZetsuAppController -sceneMonitor) and can drop it without invalidating it when the app
// dies at the wrong moment. A monitor that reaches -dealloc still valid is invalidated first (FrontBoard's own call), then released as usual.
// 1.7.3 item 11 (M1 15.6.1, 31 Oct 07:07, Safe Mode on an Aerial -> Zetsu switch): invalidating the monitor alone only moved the end. The monitor is
// dropped by a controller that is being freed without its own close, and Zetsu's controllers pair the monitor with a KVO observation of the scene's
// layer manager ("layers") that only their close removes: the freed ZetsuAppController stayed registered, and the next change of Settings' layers
// sent the notification to it (EXC_BAD_ACCESS in KVO, x0 = that controller), 160 ms after this guard's line. So the owner is looked at first
// (MonitorGuard.h): when it is being deallocated right now, its registrations on its own layer manager and on the monitored scene's are removed, as
// its close would have done, and then the monitor is invalidated. (Why the controller was freed without its close: its launch retry outlived the
// close -- DMZetsuStopClosedRetry, with the Zetsu hooks.)
// Off switch: /tmp/msb-nomonitorguard.
#include "../common/MonitorGuard.h"
%group SceneMonitorGuard
%hook FBSceneMonitor
- (void)dealloc {
    static ptrdiff_t off = -2;
    if (off == -2) { Ivar iv = class_getInstanceVariable(objc_getClass("FBSceneMonitor"), "_invalidated"); off = iv ? ivar_getOffset(iv) : -1; }
    if (off >= 0 && !*((BOOL *)((uint8_t *)(__bridge void *)self + off)) && !DMTestFlag("/tmp/msb-nomonitorguard")
        && [(id)self respondsToSelector:@selector(invalidate)]) {
        NSString *sid = nil; @try { sid = [(id)self valueForKey:@"_sceneID"]; } @catch (id e) {}
        // (the monitored scene's layer manager: the scene is still the monitor's own ivar here, before FrontBoard's -dealloc runs)
        id scene = (__bridge id)MSBDIvarRaw((id)self, "_scene"), sceneLayers = nil;
        if (scene && [scene respondsToSelector:NSSelectorFromString(@"layerManager")]) sceneLayers = DMCall(scene, @"layerManager");
        NSString *owner = nil; int removed = 0;
        @try { removed = MSBDMonitorOwnerCleanup((id)self, "_manager", sceneLayers, kMSBDMonitorOwnerKeyPath, &owner); } @catch (id e) {}
        if (removed > 0) DM_FEATURE_MARK("monitor-guard-owner-unobserved");
        DMLog([NSString stringWithFormat:@"[monitorguard] a scene monitor for %@ was released without being invalidated: invalidated first (FrontBoard would abort)%@", sid ?: @"?",
               owner ? [NSString stringWithFormat:@"; its owner %@ is being freed without its own close: %d observation(s) of the layer manager's layers removed", owner, removed] : @""]);
        @try { [(id)self performSelector:@selector(invalidate)]; } @catch (id e) {}
    }
    %orig;
}
%end
%end
// ---- Stage Manager engine: our Mac window chrome on every window (title bar, traffic lights, drag to move) ----
// For the Dock's running dots (RunningIndicator.m, via dlsym): the apps with a window or a full-screen card showing in the Stage Manager engine.
// After a respring Stage Manager puts the windows back before iPadOS has started their apps again (iPad 2, 2 Oct: Messages and Sileo on screen,
// no process), so "running" alone left those Dock icons without a dot. Other engines: nil (their windows are the running apps').
// The one force quit, for ForceQuitMenu's row in the app icons' menus too (it finds this with dlsym): the app's window closed the way its window engine
// does it first -- with the Stage Manager engine only that window leaves its stage, also from a stage not on screen -- then the app killed and its
// switcher card removed where it is alone. ForceQuitMenu killed the app and deleted every layout holding it: every other window of the Stage
// Manager desktop went with it (1.3.5 logic test H1, iPad 2: Maps and Clock lost with a Settings force quit from its icon).
__attribute__((visibility("default"))) void MSBDForceQuitApp(NSString *bundleID) { DM_FEATURE_MARK("force-quit-one-path"); DMForceQuitBundle(bundleID); }
__attribute__((visibility("default"))) NSSet<NSString *> *MSBDAppsWithWindows(void) {
    if (!DMSMEngine()) return nil;
    NSMutableSet<NSString *> *out = [NSMutableSet set];
    for (DMSMTitleBar *bar in gSMBars.allObjects) {
        UIView *card = bar.card;
        NSString *b = card ? DMSMCardBundle(card) : nil;
        if (b && card.window && !card.window.hidden && card.alpha > 0.01) [out addObject:b];
    }
    return out;
}
// For the Dock's running dots too (RunningIndicator.m, via dlsym; 1.7.8.1): the apps with a window that is not on screen now -- on another Mac
// Switcher desktop (every engine's records, and the app left full screen on one), or minimized: the Stage Manager engine's saved set; Aerial's,
// Zetsu's and MilkyWay4's minimized (and away) windows, hidden views of their engine -- the restore after a respring brings a minimized one back
// invisible from its first frame (DMRestoreWantsHidden), its app never on screen. A running app among them keeps its dot whatever started its
// process (dock/RunningDotRule.h: otherwise the process must have been on screen).
__attribute__((visibility("default"))) NSSet<NSString *> *MSBDAppsWithWindowsAway(void) {
    NSMutableSet<NSString *> *out = [NSMutableSet set];
    if (DMMSWMulti()) {
        NSInteger cur = DMMSWCurId();
        BOOL appsOnly = DMMSWAppKeysOnly();   // (a Stage Manager window's record on Zetsu, Aerial or MilkyWay4 is no window there: no dot for an app iPadOS starts, code review 1.8.1.1, finding 3)
        for (NSString *k in gMSWWinDesk) { NSString *b = DMSMKeyBundle(k); if (b.length && gMSWWinDesk[k].integerValue != cur && MSWRecordIsWindowHere(k, appsOnly)) [out addObject:b]; }
        for (NSString *d in gMSWFullScreen) { NSString *b = gMSWFullScreen[d]; if ([b isKindOfClass:[NSString class]] && b.length && d.integerValue != cur) [out addObject:b]; }
    }
    if (DMSMEngine()) for (NSString *k in DMSMMinimizedSet()) { NSString *b = DMSMKeyBundle(k); if (b.length) [out addObject:b]; }
    else for (UIView *st in DMAerialStagesAll()) { if (!(DMStageMinimized(st) || st.hidden)) continue; NSString *b = DMStageBundle(st); if (b.length) [out addObject:b]; }
    return out;
}
// For the Dock's swipe down (dock/Dock.x, via dlsym; KT, 1.8.2): a window of ours on screen -- the window engine's on the desktop shown (Stage
// Manager's windows, not a full-screen one; Aerial's, Zetsu's or MilkyWay4's top shown stage, not minimized or closing) or a native one (Finder,
// Activity Monitor, TextEdit) while their layer is shown. A trackpad's two-finger scroll down over the Home Screen beside it is then not the swipe
// down that opens the App Library (dock/SwipeDownRule.h).
// On the iPad's own screen only: with windows on an external display alone (Stage Manager's cards in the TV's switcher), a scroll down on the iPad's empty Home
// Screen opened nothing (code review 1.8.2, 13).
__attribute__((visibility("default"))) BOOL MSBDWindowOnScreen(void) {
    UIScreen *main = [UIScreen mainScreen];
    if (DMSMEngine() ? DMSMWindowKeysOn(main).count > 0 : DMTopStageOn(main) != nil) return YES;
    if (!gNativeLayer || gNativeLayer.hidden || gNativeAway || DMSnapScreenOf(gNativeLayer) != main) return NO;
    for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) return YES;
    return NO;
}
// (forward declarations StatusBar.x had for the code below)
static id DMKeyboardFocusController(void);
static BOOL DMKBUserFocusRequest(id kfc, id scene, NSString *why);
static id DMKBSceneForApp(NSString *app);
// ---- Stage Manager engine helpers (study, 28 Sep) ----
// ==== SECTION: TitleBarTap.h ====
// TitleBarTap.h -- a double tap on a window's title bar (Settings > Windows & Multitasking > Double-Tap a Title Bar to, 1.8.3 item 8): Fill (and
// back), Zoom (and back), Minimize or nothing, as macOS's own setting (the choices, the default and why: TitleBarRule.h). The same on every engine
// and on our own windows. Included at the end of StatusBar.x, after WindowKeys.h, whose ways it shares (Fill and Zoom go back with their own frame
// from before, kept in step with every placement of ours: TitleBarRule.h, WindowKeys.h DMTitleRecord...).
// Where each title bar is, and what was there before (read on the iPads, plans/v183.md item 8):
//  - our own windows (Finder, TextEdit: NativeWindow.h): their title bar zoomed on a double tap -- it still does while the setting is never set,
//    and follows it once a choice is made (app windows do nothing then: review 1.8.3 P2-3);
//  - Stage Manager: the title bar is ours (DMSMTitleBar): nothing before;
//  - Aerial 5.x and 3.0: the title strip of the window's stage (where a drag moves the window, DMA5DragAllowedAt / Aerial 3.0's top bar): Aerial 5.0
//    did nothing on a double tap there (M1, 15.6.1);
//  - MilkyWay4: its title bar (AXWindowView -titleBar) had none: its own double tap (-sizeChangeDoubleTap:) is on the resize grip in the
//    window's corner, which keeps it; it turns MilkyWay4's aspect-ratio lock on or off and is no maximize (MilkyWay4's maximize is its green
//    light, -maxButtonAction:, which ours turns into full screen) (M1, 15.6.1, 7 Nov);
//  - Zetsu: its top bar (the controller's -menu, where our lights are) had none either (M1, 7 Nov).
//  A double tap of the engine's own on the bar itself, should a version add one, is switched off while ours is there: one double tap, one action.
// Each gets one double-tap recogniser of ours, which waits for nothing and lets every other recogniser go on (the window's drag, a tap that
// brings it forward) and never takes a touch on a traffic light.
#include "TitleBarRule.h"

static char kTitleTapKindKey, kTitleTapMineKey;   // (the frame from before: kWinZoomKey, WindowKeys.h)

// ---- one double tap on one window ----
// Fill takes the window to the Fill layout; Zoom grows it as far as it fits with its own shape, centred (TitleBarRule.h MSBDTitleZoomFrame, 1.8.4.1
// item 1: in the window's own frames -- Aerial 5.x's window inside its stage --, at least the smallest window there: the app's and the engine's,
// Stage Manager's own width, our windows' minSize). Both in the desktop every layout is cut from: under the menu bar, above the Dock or beside it
// at a side, down to the edge while the Dock hides itself, Stage Manager's stage area. Both go back with the record kept with the frame they put
// the window at.
static void DMTitleTapNative(DMNativeWindow *w, NSString *why) {
    int action = MSBDTitleActionFor(gTitleDoubleTap, true);   // (our own window: Zoom while never set, as before 1.8.3)
    if (action == kMSBDTitleZoom && gTitleDoubleTap == kMSBDTitleNeverSet) { [w zoom]; return; }   // (never set: its own zoom, the desktop and back, as before -- its green light's)
    if (action == kMSBDTitleMinimize) { [w minimize]; return; }
    if (action != kMSBDTitleFill && action != kMSBDTitleZoom) return;
    CGRect fill = DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size);
    BOOL zoom = action == kMSBDTitleZoom;
    CGRect target = zoom ? MSBDTitleZoomFrame(w.frame, fill, w.minSize) : fill;   // (Zoom: its shape kept, as far as it fits)
    if (CGRectIsNull(target)) return;
    BOOL atTarget = MSBDWinNear(w.frame, target);
    NSValue *rec = DMTitleRecordHeldView(w, w.frame, w.title ?: @"our window");   // (the frame it had just before Fill or Zoom -- a tile too, regression F2 -- while it holds, P4-1)
    if (zoom) atTarget = MSBDTitleZoomAtTarget(atTarget, rec != nil);
    int step = MSBDTitleStep(action, atTarget, rec != nil);
    if (step == kMSBDTitleBack) {
        w.restoreFrame = CGRectNull; w.layoutName = nil;
        CGRect f = MSBDWinPrevBackFrame(rec.CGRectValue, fill, w.minSize);
        DMTitleRecordNativeTo(w, f);   // (back: dropped)
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ w.frame = f; }, nil);
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ back to %@", why, w.title ?: @"our window", NSStringFromCGRect(f)]);
        return;
    }
    if (zoom) {
        w.restoreFrame = CGRectNull; w.layoutName = nil;   // (in no layout: a turn keeps it whole on the new desktop, as a window placed by hand)
        DMTitleRecordView(w, w.frame, target, target, NO);   // (its record kept with the zoomed frame: taken from elsewhere, kept there)
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ w.frame = target; }, nil);
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ zoomed to %@ (its shape kept)", why, w.title ?: @"our window", NSStringFromCGRect(target)]);
        return;
    }
    DMNativeLayout(w, @"fill");   // (the frame from before taken there, as for every Fill of ours; Return to Previous Size's too, while the window keys want it)
    DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ at Fill", why, w.title ?: @"our window"]);
}
static void DMTitleTapSMWindow(NSString *key, NSString *why) {
    int action = MSBDTitleActionFor(gTitleDoubleTap, false);   // (an app's window: nothing while never set, review 1.8.3 P2-3)
    if (!key.length || action == kMSBDTitleNothing) return;
    key = DMSMWindowKeyOf(key);   // (a bar that knows only its app: the app's newest window -- a record by the app's key outlived its window, P2-5)
    if (action == kMSBDTitleMinimize) { BOOL ok = DMSMWindowAction(key, @"removeFromSet"); DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ minimized (%@)", why, DMSMKeyText(key), ok ? @"done" : @"refused"]); return; }
    id stage = DMSMStageOf(key), attrs = nil;
    NSValue *now = DMSMOpenWindowFrames()[key];
    if (!now || !DMSMItemFor(stage, key, &attrs) || !attrs || DMSMAttrsFullScreen(attrs)) { DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ has no window to fill (full screen or away)", why, DMSMKeyText(key)]); return; }
    CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForStage(stage, &scr);
    BOOL zoom = action == kMSBDTitleZoom;
    CGSize least = CGSizeMake(MAX(DMSMMinWindowWidth(scr), kMSBDWindowMinWidth), kMSBDWindowMinAppHeight + kSMBarH);   // (Stage Manager's smallest window, as its tiles': DMSMLayoutFrameIn)
    CGRect target = zoom ? MSBDTitleZoomFrame(now.CGRectValue, DMSMLayoutFrameIn(@"fill", u, scr), least) : DMSMLayoutFrameIn(@"fill", u, scr);   // (Zoom: its shape kept, as far as it fits in the stage area)
    if (CGRectIsNull(target)) return;
    BOOL atTarget = MSBDWinNear(now.CGRectValue, target);
    NSValue *rec = DMTitleRecordHeldSM(key, now.CGRectValue);   // (Fill's and Zoom's: the frame it had just before -- a Fit tile too, regression F2 -- while it holds, P4-1)
    if (zoom) atTarget = MSBDTitleZoomAtTarget(atTarget, rec != nil);
    int step = MSBDTitleStep(action, atTarget, rec != nil);
    DMSMStripPresentationEnd([NSString stringWithFormat:@"%@ on %@", why, DMSMKeyText(key)]);   // (a strip a swipe brought out goes before the window's frame changes, as for a light: review 1.8.4.4 L3)
    for (NSString *k in [gSMTurnPlaced allKeys]) if (DMSMKeyCovers(key, k)) [gSMTurnPlaced removeObjectForKey:k];   // (placed now, as a layout)
    if (step == kMSBDTitleBack) {
        // (a window that was behind the Dock, as the user left it, when Fill or Zoom took its record goes back there with its mark: Fill and Zoom took the
        //  mark, and without it the request's own fit (DMSMPlanFitted) and the stage area put it back lifted above the Dock, where the other engines put
        //  it back exactly -- 1.8.7.5. It is the user's place: named as such, the place applier keeps the mark)
        BOOL behind = DMTitleRecordBehindSM(key);
        DMTitleRecordSMTo(key, stage, rec.CGRectValue);   // (back: dropped)
        if (!behind) rec = [NSValue valueWithCGRect:MSBDWinPrevBackFrame(rec.CGRectValue, DMSMLayoutFrameIn(@"fill", u, scr), CGSizeZero)];
        if (behind) { if (!gSMBehindDock) gSMBehindDock = [NSMutableSet set]; [gSMBehindDock addObject:key]; }
        BOOL ok = DMSMApplyPlacesMarkedIn(@{key: rec}, stage, behind ? [NSSet setWithObject:key] : nil);
        if (!ok && behind) DMSMKeySetRemove(gSMBehindDock, key);   // (not placed: it stays where Fill or Zoom put it, above the Dock)
        if (ok) DMSMFitLetGo(key);   // (placed by the user: no longer one of Fit to Window's tiles, as with the other engines)
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ back to %@ (%@)%@", why, DMSMKeyText(key), NSStringFromCGRect(rec.CGRectValue), ok ? @"done" : @"not in the stage", behind && ok ? @", behind the Dock again as the user left it" : @""]);
        return;
    }
    if (zoom) {
        DMTitleRecordSMAt(key, stage, target, target);   // (its record kept with the zoomed frame: taken from elsewhere, kept there)
        BOOL ok = DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:target]}, stage);
        if (ok) DMSMFitLetGo(key);   // (as above)
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ zoomed to %@ (its shape kept%@)", why, DMSMKeyText(key), NSStringFromCGRect(target), ok ? @"" : @", not in the stage"]);
        return;
    }
    DMTitleRecordSMTo(key, stage, DMSMLayoutFrameIn(@"fill", u, scr));   // (to Fill: the frame now kept, MSBDTitleBackTakes -- as for every Fill of ours)
    DMWinPrevNoteSM(key, stage);   // (Fill: Return to Previous Size's record as the Window menu's Fill takes it, while the keys want it)
    BOOL ok = DMSMApplyLayoutsIn(@{key: @"fill"}, stage);
    if (ok) DMSMFitLetGo(key);   // (as above)
    DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ at Fill%@", why, DMSMKeyText(key), ok ? @"" : @" (not in the stage)"]);
}
// Aerial's, Zetsu's and MilkyWay4's windows: the engine's window view of that app.
static void DMTitleTapEngineWindow(NSString *bundleID, NSString *why) {
    int action = MSBDTitleActionFor(gTitleDoubleTap, false);   // (an app's window: nothing while never set, review 1.8.3 P2-3)
    if (!bundleID.length || action == kMSBDTitleNothing) return;
    UIView *v = DMActiveEngine() == DMEngineZetsu ? DMZetsuWindowFor(bundleID) : DMActiveEngine() == DMEngineAerial ? DMStageForBundle(bundleID) : DMFindMilkyWayWindow(bundleID);
    if (!v || v.hidden || DMStageMinimized(v) || DMWindowMinimized(v)) return;
    if (action == kMSBDTitleMinimize) {
        if (DMActiveEngine() == DMEngineMilkyWay) DMMinimizeWindow(v); else DMMinimizeStage(v);
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ minimized", why, bundleID]);
        return;
    }
    CGRect fill = DMLayoutFrame(@"fill");   // (the engine's frames: Aerial 5.x's stage)
    if (CGRectIsNull(fill)) return;
    BOOL zoom = action == kMSBDTitleZoom;
    // (Zoom: the window's own shape -- Aerial 5.x's window inside its stage, the stage around the zoomed window --, at least the engines' smallest window)
    CGRect target = zoom ? DMA5StageFromWindow(MSBDTitleZoomFrame(DMA5WindowFromStage(v.frame), DMLayoutFrameWindow(@"fill"), MSBDWindowMinSize())) : fill;
    if (CGRectIsNull(target)) return;
    BOOL atTarget = MSBDWinNear(v.frame, target);
    NSValue *rec = DMTitleRecordHeldView(v, v.frame, bundleID);   // (Fill's and Zoom's: the frame it had just before -- a Fit tile too, regression F2 -- while it holds, P4-1)
    if (zoom) atTarget = MSBDTitleZoomAtTarget(atTarget, rec != nil);
    int step = MSBDTitleStep(action, atTarget, rec != nil);
    CGRect to = step == kMSBDTitleBack ? rec.CGRectValue : target;
    BOOL behind = step == kMSBDTitleBack && DMTitleRecordBehindView(v);   // (behind the Dock, as the user left it, when Fill or Zoom took the record: read before Back drops it)
    if (step == kMSBDTitleBack && !behind) to = MSBDWinPrevBackFrame(to, fill, DMEngineWindowMin());
    if (step == kMSBDTitleToZoom) { DMTitleRecordView(v, v.frame, to, to, DMBehindDockHas(bundleID)); DMBehindDockPlacedByUs(v, @"zoomed by its title bar"); }   // (Zoom's record kept with the zoomed frame: taken from elsewhere, kept there; the mark with it)
    else DMTitleRecordEngineTo(v, to);   // (to Fill: the frame now kept, MSBDTitleBackTakes; back: dropped -- as for every placement of ours)
    if (behind) DMBehindDockSet(bundleID, YES, @"back from Fill or Zoom to where the user left it");   // (Back: the mark Fill or Zoom took, given back -- 1.8.7.5, as on Stage Manager)
    if (step != kMSBDTitleBack && !zoom) DMWinPrevNoteView(v, DMWinTiledEngine(v.frame), v.frame);   // (Fill: Return to Previous Size's record, as the Window menu's Fill)
    objc_setAssociatedObject(v, &kStageTurnPlacedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (placed now, as a layout)
    DMFitGroupForget(bundleID);   // (placed by the user: no longer one of Fit to Window's tiles, as a layout of its own)
    DMAerialMoveStage(v, to, nil);
    if (DMActiveEngine() == DMEngineAerial && gAerialFlavor == 5 && !DMTestFlag("/tmp/msb-a5-nohold")) DMA5HoldStageAt(v, to, CACurrentMediaTime() + 1.5);   // (as a Window menu layout)
    DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ %@ %@ (%@)", why, bundleID, step == kMSBDTitleBack ? @"back to" : zoom ? @"zoomed to" : @"at Fill", NSStringFromCGRect(to), zoom ? @"Zoom, its shape kept" : @"Fill"]);
}

// ---- the recogniser ----
// The double tap's action now, or -- while SpringBoard is in a state that passes by itself, as the transition its own first tap can start --
// once that is over (TitleBarRule.h MSBDTitleTapWhen); refused in the other states.
static void DMTitleTapWhenFree(void (^act)(NSString *), int tries) {
    BOOL passing = NO;
    NSString *busy = DMWindowAPIBusyWhyPassing(&passing);
    switch (MSBDTitleTapWhen(busy != nil, passing, tries)) {
        case kMSBDTitleTapNow: {
            DM_FEATURE_MARK("title-bar-double-tap");
            if (tries) DM_FEATURE_MARK("title-bar-double-tap-waited");
            act([NSString stringWithFormat:@"double tap on the title bar (%s%@)", MSBDTitleActionName(gTitleDoubleTap), tries ? [NSString stringWithFormat:@", after %.1f s of a transition", tries * kMSBDTitleTapWaitSeconds] : @""]);
            return;
        }
        case kMSBDTitleTapWait: {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDTitleTapWaitSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTitleTapWhenFree(act, tries + 1); });
            return;
        }
        default: {
            DMLog([NSString stringWithFormat:@"[titlebar] double tap: not now (%@)%@", busy, tries ? @", still after two seconds" : @""]);
            return;
        }
    }
}
// A touch on the bar the recogniser is on: every touch there, but Aerial's stage only in its title strip.
static BOOL DMTitleTapOnBar(UIGestureRecognizer *g, UITouch *touch) {
    if ([objc_getAssociatedObject(g, &kTitleTapKindKey) intValue] != kDMTitleAerial) return YES;
    UIView *stage = g.view;
    CGPoint p = [touch locationInView:stage];
    return gAerialFlavor == 5 ? DMA5DragAllowedAt(stage, p) : (p.y >= -12.0 && p.y < kStageBarHeight);
}
@interface DMTitleTapTarget : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@implementation DMTitleTapTarget
+ (instancetype)shared { static DMTitleTapTarget *t; static dispatch_once_t once; dispatch_once(&once, ^{ t = [DMTitleTapTarget new]; }); return t; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    // (Aerial 3.0: every touch on its window noted, where a drag it begins went down -- StatusBar.x DMAerial30NoteDown; 1.8.8.3 review)
    if ([objc_getAssociatedObject(g, &kTitleTapKindKey) intValue] == kDMTitleAerial) DMAerial30NoteDown(g.view, touch);
    if (!DMTitleTapOnBar(g, touch)) return NO;   // (Aerial's stage: its title strip only)
    // (any touch on a window's title bar, its lights too -- Aerial 5.x's and 3.0's strip, Zetsu's top bar, MilkyWay4's bar, which no app hears of: a
    //  window Keep Covered Windows in Front kept above another is the active one now, as a tap in it makes it -- KeepCovered.h, review 1.8.4.1 M1)
    DMKeepCoveredByHand(g.view);
    for (UIView *v = touch.view; v && v != g.view; v = v.superview) if ([v isKindOfClass:[UIControl class]]) return NO;   // (a traffic light, a button of the bar)
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other { return YES; }
- (void)doubleTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    int kind = [objc_getAssociatedObject(g, &kTitleTapKindKey) intValue];
    if (MSBDTitleActionFor(gTitleDoubleTap, kind == kDMTitleNative) == kMSBDTitleNothing) return;   // (Do Nothing: nothing at all -- never set, an app's window)
    // (never set, on one of our own windows: its own Zoom at once, as in 1.8.2.2 -- not held back by a Guided Access session or by SpringBoard's
    //  busy state, which only the placements of an app's window wait on; audit 1.8.3 L9)
    if (kind == kDMTitleNative && gTitleDoubleTap == kMSBDTitleNeverSet) {
        UIView *v = g.view; while (v && ![v isKindOfClass:[DMNativeWindow class]]) v = v.superview;
        if (v) DMTitleTapNative((DMNativeWindow *)v, @"double tap on the title bar (never set: Zoom)");
        return;
    }
    if (DMGARefuses(@"window title bar")) return;
    // (the window is the one tapped: read now, acted on now or once SpringBoard is free -- DMTitleTapWhenFree)
    void (^act)(NSString *) = nil;
    switch (kind) {
        case kDMTitleNative: {
            UIView *v = g.view; while (v && ![v isKindOfClass:[DMNativeWindow class]]) v = v.superview;
            __weak DMNativeWindow *w = (DMNativeWindow *)v;
            if (v) act = ^(NSString *why) { if (w) DMTitleTapNative(w, why); };
            break;
        }
        case kDMTitleSM: {
            NSString *key = nil; @try { key = [g.view valueForKey:@"key"] ?: [g.view valueForKey:@"bundle"]; } @catch (id e) {}
            if ([key isKindOfClass:[NSString class]]) act = ^(NSString *why) { DMTitleTapSMWindow(key, why); };
            break;
        }
        case kDMTitleAerial: { NSString *b = DMStageBundle(g.view); if (b.length) act = ^(NSString *why) { DMTitleTapEngineWindow(b, why); }; break; }
        case kDMTitleMilkyWay: {
            UIView *w = g.view; Class ax = objc_getClass("AXWindowView"); while (w && !(ax && [w isKindOfClass:ax])) w = w.superview;
            NSString *b = nil; @try { b = [w valueForKey:@"bundleIdentifier"]; } @catch (id e) {}
            if ([b isKindOfClass:[NSString class]] && b.length) act = ^(NSString *why) { DMTitleTapEngineWindow(b, why); };
            break;
        }
        case kDMTitleZetsu: { NSString *b = g.view.window ? DMZetsuWindowBundle(g.view.window) : nil; if (b.length) act = ^(NSString *why) { DMTitleTapEngineWindow(b, why); }; break; }
        default: break;
    }
    if (act) DMTitleTapWhenFree(act, 0);
}
@end
// One recogniser of ours on a title bar (once); the engine's own double taps on that bar switched off (MilkyWay4's, Zetsu's) only while ours acts
// on that bar -- a choice made, not Do Nothing --: one double tap, one action. At Do Nothing and never set, the engine's own stays exactly as in
// 1.8.2.2, and one we switched off goes back on (review 1.8.3 P3-2; today neither engine has one on the bar: read on the M1). Aerial's stage is
// left as it is but for ours (its title strip had no double tap of its own: read on the M1).
static char kTitleTapOffKey;   // (on an engine's own double tap we switched off)
static NSHashTable<UIView *> *gTitleTapBars;   // (every bar with ours, weakly: the setting's change looks at each again)
static void DMTitleTapAttach(UIView *bar, int kind) {
    if (![bar isKindOfClass:[UIView class]]) return;
    BOOL ours = MSBDTitleActionFor(gTitleDoubleTap, kind == kDMTitleNative) != kMSBDTitleNothing;   // (ours acts on this bar now)
    BOOL have = NO;
    for (UIGestureRecognizer *g in bar.gestureRecognizers) {
        if (objc_getAssociatedObject(g, &kTitleTapMineKey)) { have = YES; continue; }
        if ((kind == kDMTitleMilkyWay || kind == kDMTitleZetsu) && [g isKindOfClass:[UITapGestureRecognizer class]] && ((UITapGestureRecognizer *)g).numberOfTapsRequired >= 2) {
            BOOL offByUs = [objc_getAssociatedObject(g, &kTitleTapOffKey) boolValue];
            if (ours && g.enabled) {
                g.enabled = NO; objc_setAssociatedObject(g, &kTitleTapOffKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMLog([NSString stringWithFormat:@"[titlebar] %@'s own double tap on its title bar switched off (%@): ours follows the setting", kind == kDMTitleMilkyWay ? @"MilkyWay4" : @"Zetsu", g]);
            } else if (!ours && offByUs) {
                g.enabled = YES; objc_setAssociatedObject(g, &kTitleTapOffKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                DMLog([NSString stringWithFormat:@"[titlebar] %@'s own double tap on its title bar back on (%@): the setting is Do Nothing", kind == kDMTitleMilkyWay ? @"MilkyWay4" : @"Zetsu", g]);
            }
        }
    }
    if (have) return;
    if (!gTitleTapBars) gTitleTapBars = [NSHashTable weakObjectsHashTable];
    [gTitleTapBars addObject:bar];
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:[DMTitleTapTarget shared] action:@selector(doubleTap:)];
    t.numberOfTapsRequired = 2;
    t.cancelsTouchesInView = NO; t.delaysTouchesBegan = NO; t.delaysTouchesEnded = NO;
    t.delegate = [DMTitleTapTarget shared];
    objc_setAssociatedObject(t, &kTitleTapKindKey, @(kind), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(t, &kTitleTapMineKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [bar addGestureRecognizer:t];
}
// The setting changed (DMLoadPrefs): every bar with ours is looked at again -- an engine's own double tap off or back on with it.
static void DMTitleTapSettingChanged(void) {
    for (UIView *bar in [gTitleTapBars allObjects])
        for (UIGestureRecognizer *g in bar.gestureRecognizers)
            if (objc_getAssociatedObject(g, &kTitleTapMineKey)) { DMTitleTapAttach(bar, [objc_getAssociatedObject(g, &kTitleTapKindKey) intValue]); break; }
}
// ==== END SECTION: TitleBarTap.h ====
// ---- Stage Manager engine helpers (study, 28 Sep) ----
#include "WindowFront.h"   // (windows brought to the front as on a Mac, on every engine: 1.8.4.1 item 6)
// ==== SECTION: WindowPin.h ====
// statusbar/WindowPin.h -- Pin Window (Keep It on Top) across Stage Manager (ours & stock),
// Aerial, Zetsu, MilkyWay4, and DMNativeWindow (1.8.9.2).
// Included near the end of statusbar/StatusBar.x after KeepCovered.h.
// Pure-C state & ordering model: common/WindowPin.h (tested by tools/test-windowpin.sh).
#include "../common/WindowPin.h"
#include "../common/HookTypes.h"

#define MSBD_PIN_PIECE "pinWindow"
// 1.8.9.4: Pin Window shipped (its Stage Manager tap-to-front card lookup fixed in DMPinSMTapCard). 0 = switched off and hidden: no menu row, no title-bar pin
// button or pill, no saved pins read, no Stage Manager hooks, no tick or native-layer work; every entry point below returns at its first line
// (and the Zetsu levels are the plain unpinned order, as before Pin Window). 1 = the feature as built. This constant is the only switch.
#define MSBD_PIN_WINDOW_SHIPPED 1
#define MSBD_PIN_HOME_PIECE "pinHome"
#ifndef MSBD_PIN_HOME_SHIPPED
#define MSBD_PIN_HOME_SHIPPED 1
#endif

static MSBDPinState gWindowPinState;
static BOOL gWindowPinLoaded = NO;
static BOOL gWindowPinHooksIn = NO;
static BOOL gWindowPinSyncing = NO;
static __weak UIView *gPinActiveStageUnderneath = nil;
static dispatch_queue_t gWindowPinSaveQueue = nil;
static const void *kPinBtnKey = &kPinBtnKey;
static const void *kPinTargetKey = &kPinTargetKey;
static const void *kPinHiddenFSKey = &kPinHiddenFSKey;
static const void *kPinStockBadgeKey = &kPinStockBadgeKey;

static void DMPinEnsureSMHooks(void);
static void DMWindowPinRefreshAll(void);
static UIView *DMKeepCoveredActive(UIView *top);

__attribute__((noinline)) static BOOL DMWindowPinSkipped(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return YES;
    if (!MSBDCrashSkipped(MSBD_PIN_PIECE)) return NO;
    if (gWindowPinState.count > 0) {
        MSBDPinInit(&gWindowPinState);
        unlink(MSBD_PIN_PLIST);
    }
    return YES;
}

__attribute__((noinline)) static BOOL DMPinHomeSkipped(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !MSBD_PIN_HOME_SHIPPED) return YES;
    return DMWindowPinSkipped() || MSBDCrashSkipped(MSBD_PIN_HOME_PIECE);
}

static int DMPinCurrentDesktopIndex(UIScreen *scr) {
    if (scr && scr != [UIScreen mainScreen]) return -1;
    return DMMSWMulti() ? (int)DMMSWCurId() : -1;
}

static unsigned DMPinDisplayIndexForScreen(UIScreen *scr) {
    if (!scr || scr == [UIScreen mainScreen]) return 0u;
    NSString *dk = DMDispKeyOfScreen(scr);
    if (!dk.length) return 1u;
    uint32_t h = 2166136261u;
    for (const char *c = dk.UTF8String; c && *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; }
    return (h % 100000u) + 1u;
}

__attribute__((noinline)) static void DMWindowPinSave(void) {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:(NSUInteger)gWindowPinState.count];
    for (int i = 0; i < gWindowPinState.count; i++) {
        const MSBDPinEntry *e = &gWindowPinState.items[i];
        if (!e->key[0] || strncmp(e->key, "native:", 7) == 0) continue; // native pointer keys are session-scoped
        [arr addObject:@{
            @"key": @(e->key),
            @"display": @(e->display),
            @"desktop": @(e->desktopIndex),
            @"order": @(e->order)
        }];
    }
    NSArray *snapArr = [arr copy];
    uint64_t snapNext = gWindowPinState.nextOrder;
    if (!gWindowPinSaveQueue) {
        gWindowPinSaveQueue = dispatch_queue_create("com.besiktasliseba.msbd.windowpinsave",
            dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    dispatch_async(gWindowPinSaveQueue, ^{
        if (!snapArr.count) {
            unlink(MSBD_PIN_PLIST);
            return;
        }
        NSDictionary *root = @{ @"items": snapArr, @"nextOrder": @(snapNext) };
        [root writeToFile:@MSBD_PIN_PLIST atomically:YES];
    });
}

__attribute__((noinline)) static void DMWindowPinEnsureLoaded(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinLoaded) return;   // (held: never loaded, so every check of gWindowPinLoaded below says no)
    gWindowPinLoaded = YES;
    MSBDPinInit(&gWindowPinState);
    if (DMWindowPinSkipped()) return;
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_PIN_PLIST];
    if (![d isKindOfClass:[NSDictionary class]]) return;
    NSArray *items = d[@"items"];
    if (![items isKindOfClass:[NSArray class]]) return;
    for (NSDictionary *it in items) {
        if (![it isKindOfClass:[NSDictionary class]]) continue;
        NSString *k = it[@"key"];
        if (![k isKindOfClass:[NSString class]] || !k.length || [k hasPrefix:@"native:"]) continue;
        unsigned disp = [it[@"display"] respondsToSelector:@selector(unsignedIntValue)] ? [it[@"display"] unsignedIntValue] : 0u;
        int desk = [it[@"desktop"] respondsToSelector:@selector(intValue)] ? [it[@"desktop"] intValue] : -1;
        MSBDPinAdd(&gWindowPinState, k.UTF8String, disp, desk);
    }
    if (gWindowPinState.count > 0) DMPinEnsureSMHooks();
}

static NSString *DMPinNativeKey(DMNativeWindow *w) {
    return w ? [NSString stringWithFormat:@"native:%p", w] : nil;
}

static NSString *DMPinStageKeyForBundle(NSString *bundle) {
    return bundle.length ? [@"stage:" stringByAppendingString:bundle] : nil;
}

static BOOL DMPinKeyVisibleNow(NSString *key, UIScreen *scr) {
    if (!key.length || !gWindowPinLoaded || gWindowPinState.count == 0) return NO;
    int idx = MSBDPinFindIndex(&gWindowPinState, key.UTF8String);
    if (idx < 0) return NO;
    return MSBDPinVisibleOnDesktop(&gWindowPinState.items[idx], DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr)) != 0;
}

// ---- Pin Button Action Target & Bar Button Sync ----
@interface DMPinBarButtonTarget : NSObject
@property (nonatomic, copy) NSString *pinKey;
- (void)dm_pinTapped:(UIButton *)sender;
@end
@implementation DMPinBarButtonTarget
- (void)dm_pinTapped:(UIButton *)sender {
    if (DMGARefuses(@"unpin window")) return;
    if (!self.pinKey.length) return;
    DMWindowPinEnsureLoaded();
    if (MSBDPinRemove(&gWindowPinState, self.pinKey.UTF8String)) {
        DMWindowPinSave();
        DMLog([NSString stringWithFormat:@"[pin] unpinned %@ via title-bar button", self.pinKey]);
        DMWindowPinRefreshAll();
    }
}
@end

static BOOL DMPinRectIsFinite(CGRect r) {
    return !CGRectIsNull(r) && !CGRectIsInfinite(r) &&
           isfinite(r.origin.x) && isfinite(r.origin.y) &&
           isfinite(r.size.width) && isfinite(r.size.height) &&
           r.size.width > 0.0 && r.size.height > 0.0;
}

static BOOL DMPinViewCoveredInParent(UIView *parent, UIView *view) {
    if (!parent || !view) return NO;
    NSArray<UIView *> *subs = parent.subviews;
    NSUInteger idx = [subs indexOfObjectIdenticalTo:view];
    if (idx == NSNotFound || idx + 1 >= subs.count) return NO;
    CGRect vf = view.frame;
    for (NSUInteger i = idx + 1; i < subs.count; i++) {
        UIView *sib = subs[i];
        if (!sib.hidden && sib.alpha > 0.01 && !CGRectIsEmpty(CGRectIntersection(sib.frame, vf))) return YES;
    }
    return NO;
}

__attribute__((noinline)) static void DMPinSyncBarButtonFrame(UIView *bar, NSString *pinKey, CGRect targetFrame, BOOL activeLook, BOOL bringOnlyWhenCovered) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bar) return;
    BOOL pinned = gWindowPinLoaded && !DMWindowPinSkipped() && pinKey.length && MSBDPinIsPinned(&gWindowPinState, pinKey.UTF8String);
    UIButton *btn = objc_getAssociatedObject(bar, kPinBtnKey);
    if (!pinned) {
        if (btn && !btn.hidden) btn.hidden = YES;
        return;
    }
    DMPinBarButtonTarget *tgt = objc_getAssociatedObject(bar, kPinTargetKey);
    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.accessibilityLabel = @"Unpin Window";
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIFontWeightSemibold];
        UIImage *img = [UIImage systemImageNamed:@"pin.fill" withConfiguration:cfg];
        [btn setImage:img forState:UIControlStateNormal];
        btn.pointerInteractionEnabled = DMButtonPointerEffects();
        tgt = [DMPinBarButtonTarget new];
        [btn addTarget:tgt action:@selector(dm_pinTapped:) forControlEvents:UIControlEventTouchUpInside];
        btn.frame = targetFrame;
        [bar addSubview:btn];
        objc_setAssociatedObject(bar, kPinBtnKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, kPinTargetKey, tgt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    tgt.pinKey = pinKey;
    if (btn.superview != bar) [bar addSubview:btn];
    if (btn.hidden) btn.hidden = NO;
    UIColor *wantTint = activeLook ? [UIColor labelColor] : [UIColor secondaryLabelColor];
    if (![btn.tintColor isEqual:wantTint]) btn.tintColor = wantTint;
    if (fabs(btn.frame.origin.x - targetFrame.origin.x) > 0.25 || fabs(btn.frame.origin.y - targetFrame.origin.y) > 0.25 ||
        fabs(btn.frame.size.width - targetFrame.size.width) > 0.25 || fabs(btn.frame.size.height - targetFrame.size.height) > 0.25) {
        btn.frame = targetFrame;
    }
    if (bringOnlyWhenCovered) {
        if (DMPinViewCoveredInParent(bar, btn)) [bar bringSubviewToFront:btn];
    } else {
        if (bar.subviews.lastObject != btn) [bar bringSubviewToFront:btn];
    }
}

__attribute__((noinline)) static void DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bar) return;
    CGSize bs = bar.bounds.size;
    CGFloat bw = 28.0, bh = MAX(22.0, MIN(bs.height, 28.0));
    CGFloat bx = lightsOnRight ? 8.0 : MAX(8.0, bs.width - bw - 6.0);
    CGFloat by = round((bs.height - bh) / 2.0);
    DMPinSyncBarButtonFrame(bar, pinKey, CGRectMake(bx, by, bw, bh), activeLook, NO);
}

__attribute__((noinline)) static void DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !stage) return;
    NSString *pk = DMPinStageKeyForBundle(DMStageBundle(stage));
    BOOL pinned = !hide && gWindowPinLoaded && !DMWindowPinSkipped() && pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(stage));
    UIButton *btn = objc_getAssociatedObject(stage, kPinBtnKey);
    if (!pinned) {
        if (btn && !btn.hidden) btn.hidden = YES;
        return;
    }
    CGRect f = CGRectMake(MAX(8.0, stage.bounds.size.width - 34.0), lightsFrame.origin.y, 28.0, lightsFrame.size.height);
    DMPinSyncBarButtonFrame(stage, pk, f, [DMActiveBundleForLights() isEqualToString:DMStageBundle(stage)], YES);
}

// ---- Stock Stage Manager Top-Affordance Pin Pill (when Enable Windowing is OFF) ----
static UIView *DMPinFindDotsView(UIView *v, int depth) {
    if (!v || depth < 0) return nil;
    if ([NSStringFromClass([v class]) containsString:@"TopAffordanceDots"]) return v;
    for (UIView *sub in v.subviews) {
        UIView *found = DMPinFindDotsView(sub, depth - 1);
        if (found) return found;
    }
    return nil;
}

__attribute__((noinline)) static void DMPinSyncStockSMBadge(UIView *card, NSString *pinKey, int env) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !card) return;
    BOOL show = !DMSMEngine() && env == 3 && gWindowPinLoaded && !DMWindowPinSkipped() && pinKey.length && DMPinKeyVisibleNow(pinKey, DMSnapScreenOf(card));
    UIButton *pill = objc_getAssociatedObject(card, kPinStockBadgeKey);
    if (!show) {
        if (pill && !pill.hidden) pill.hidden = YES;
        return;
    }
    DMPinBarButtonTarget *tgt = objc_getAssociatedObject(card, kPinTargetKey);
    if (!pill) {
        pill = [UIButton buttonWithType:UIButtonTypeCustom];
        pill.accessibilityLabel = @"Unpin Window";
        pill.layer.cornerRadius = 11.0;
        pill.layer.cornerCurve = kCACornerCurveContinuous;
        pill.clipsToBounds = YES;
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
        blur.frame = CGRectMake(0, 0, 22.0, 22.0);
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        blur.userInteractionEnabled = NO;
        [pill addSubview:blur];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:10.5 weight:UIFontWeightSemibold];
        [pill setImage:[UIImage systemImageNamed:@"pin.fill" withConfiguration:cfg] forState:UIControlStateNormal];
        pill.tintColor = [UIColor labelColor];
        tgt = [DMPinBarButtonTarget new];
        [pill addTarget:tgt action:@selector(dm_pinTapped:) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:pill];
        objc_setAssociatedObject(card, kPinStockBadgeKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(card, kPinTargetKey, tgt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    tgt.pinKey = pinKey;
    if (pill.superview != card) [card addSubview:pill];
    pill.hidden = NO;
    UIView *dots = DMPinFindDotsView(card, 3);
    CGFloat x = round(card.bounds.size.width / 2.0 + 24.0), y = 6.0;
    if (dots && dots.window) {
        CGRect df = [card convertRect:dots.bounds fromView:dots];
        x = CGRectGetMaxX(df) + 6.0;
        y = round(CGRectGetMidY(df) - 11.0);
    }
    CGRect want = CGRectMake(x, MAX(4.0, y), 22.0, 22.0);
    if (!CGRectEqualToRect(pill.frame, want)) pill.frame = want;
    [card bringSubviewToFront:pill];
}

// ---- Stage Manager Card Z-Order + Hit-Test + Gesture Separation (Ours & Stock SM) ----
static int DMPinSMEnvForCard(UIView *card) {
    if (!card || !card.window) return 0;
    if (DMSMCardInSwitcher(card)) return 2;
    if (DMSMCardGoesHome(card)) return 1;
    long long env = 3;
    if (DMSwitcherEnvOfView(card, &env) && env > 0) return (int)env;
    return 3;
}

// The Stage Manager content views ordered while a window is pinned (by the layout hook, and by the pin itself before any layout: the first tap after
// a pin needs its stage too, 1.8.9.4 device check): DMPinSMCardAtTouch looks for the tapped card there.
static NSHashTable *gPinSMContentViews;
static void DMPinSMNoteContentView(UIView *contentView) {
    if (!contentView) return;
    if (!gPinSMContentViews) gPinSMContentViews = [NSHashTable weakObjectsHashTable];
    [gPinSMContentViews addObject:contentView];
}
static void DMPinSMPruneContentViews(void) {
    if (!gPinSMContentViews) return;
    if (!gWindowPinLoaded || gWindowPinState.count == 0) { gPinSMContentViews = nil; return; }
    NSArray<UIView *> *live = gPinSMContentViews.allObjects;
    if (!live.count) { gPinSMContentViews = nil; return; }
    if (gPinSMContentViews.count > live.count + 8) {
        NSHashTable *fresh = [NSHashTable weakObjectsHashTable];
        for (UIView *v in live) if (v.window) [fresh addObject:v];
        gPinSMContentViews = fresh.count ? fresh : nil;
    }
}

__attribute__((noinline)) static void DMPinApplySMContentLayout(UIView *contentView) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !contentView) return;
    BOOL hasPins = gWindowPinLoaded && !DMWindowPinSkipped() && gWindowPinState.count > 0;
    if (hasPins) DMPinSMNoteContentView(contentView);
    else if (gPinSMContentViews) gPinSMContentViews = nil;
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    NSArray<UIView *> *subs = [contentView.subviews copy];
    NSMutableArray<UIView *> *pinnedCards = hasPins ? [NSMutableArray array] : nil;
    double maxUnpinnedStageZ = 0.0;
    BOOL haveUnpinnedStageZ = NO;

    for (UIView *sub in subs) {
        if (cardCls && ![sub isKindOfClass:cardCls]) continue;
        if (sub.layer.zPosition >= 4999.0) sub.layer.zPosition = 0.0;
        if (!hasPins) {
            UIButton *pill = objc_getAssociatedObject(sub, kPinStockBadgeKey);
            if (pill && !pill.hidden) pill.hidden = YES;
            continue;
        }
        NSString *ck = DMSMCardKey(sub);
        int env = DMPinSMEnvForCard(sub);
        UIScreen *scr = DMSnapScreenOf(sub);
        int rank = ck.length ? MSBDPinStageManagerPinRank(&gWindowPinState, ck.UTF8String, DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr), env) : 0;
        if (DMSMCardIsFullSize(sub) && rank > 0) {
            // Entered full-screen -> auto-unpin cleanly per MSBDPinOnLifecycle!
            MSBDPinOnLifecycle(&gWindowPinState, ck.UTF8String, 0, 1, 0);
            DMWindowPinSave();
            rank = 0;
        }
        if (rank > 0 && !sub.hidden && sub.alpha > 0.01) {
            [pinnedCards addObject:sub];
        } else if (env == 3 && !sub.hidden && sub.alpha > 0.01 && fabs(sub.layer.zPosition) <= 100.0) {
            if (!haveUnpinnedStageZ || sub.layer.zPosition > maxUnpinnedStageZ) {
                maxUnpinnedStageZ = sub.layer.zPosition;
                haveUnpinnedStageZ = YES;
            }
        }
        DMPinSyncStockSMBadge(sub, ck, env);
        for (DMSMTitleBar *bar in gSMBars.allObjects) {
            if (bar.card == sub) {
                BOOL active = [ck isEqualToString:DMSMFrontWindowKey()];
                DMPinSyncBarButton(bar, ck, NO, active);
            }
        }
    }

    if (pinnedCards.count > 0 && !gMSWOpen && !gMSWSwitching) {
        double safeZ = MSBDPinSafeStagePlaneZ(haveUnpinnedStageZ ? maxUnpinnedStageZ : 0.0, contentView.layer.sublayerTransform.m34);
        [pinnedCards sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            int ra = MSBDPinRank(&gWindowPinState, DMSMCardKey(a).UTF8String);
            int rb = MSBDPinRank(&gWindowPinState, DMSMCardKey(b).UTF8String);
            return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
        }];
        for (UIView *pv in pinnedCards) {
            if (fabs(pv.layer.zPosition - safeZ) > 0.01) pv.layer.zPosition = safeZ;
        }
        // Only reorder subviews if pinnedCards are not already the topmost card siblings in ascending rank order
        NSMutableArray<UIView *> *allCards = [NSMutableArray array];
        for (UIView *sub in contentView.subviews) {
            if ((!cardCls || [sub isKindOfClass:cardCls]) && !sub.hidden && sub.alpha > 0.01) [allCards addObject:sub];
        }
        BOOL alreadyTop = (allCards.count >= pinnedCards.count);
        if (alreadyTop) {
            NSUInteger base = allCards.count - pinnedCards.count;
            for (NSUInteger i = 0; i < pinnedCards.count; i++) {
                if (allCards[base + i] != pinnedCards[i]) { alreadyTop = NO; break; }
            }
        }
        if (!alreadyTop) {
            for (UIView *pv in pinnedCards) [contentView bringSubviewToFront:pv];
        }
    }
}

__attribute__((noinline)) static BOOL DMPinTouchInsideHigherPinnedCard(UIView *candidateCard, UITouch *touch) {
    if (!gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || !touch || !touch.window) return NO;
    UIScreen *scr = touch.window.screen ?: [UIScreen mainScreen];
    CGPoint sp = [touch.window convertPoint:[touch locationInView:nil] toCoordinateSpace:scr.coordinateSpace];
    NSString *candKey = candidateCard ? DMSMCardKey(candidateCard) : nil;
    int candRank = candKey.length ? MSBDPinRank(&gWindowPinState, candKey.UTF8String) : 0;
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    for (UIView *card in gSMCards.allObjects) {
        if (!card.window || card.hidden || card.alpha < 0.01 || (cardCls && ![card isKindOfClass:cardCls])) continue;
        if (DMSnapScreenOf(card) != scr || DMPinSMEnvForCard(card) != 3) continue;
        NSString *pk = DMSMCardKey(card);
        if (!pk.length || !DMPinKeyVisibleNow(pk, scr)) continue;
        int pRank = MSBDPinRank(&gWindowPinState, pk.UTF8String);
        if (pRank <= candRank) continue;
        CGRect r = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
        if (!DMPinRectIsFinite(r)) continue;
        if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
        if (CGRectContainsPoint(r, sp)) return YES;
    }
    return NO;
}

static void (*o_DMPinSMContentLayout)(UIView *, SEL);
__attribute__((noinline)) static void DMPinSMContentLayout(UIView *self, SEL _cmd) {
    o_DMPinSMContentLayout(self, _cmd);
    if (!gWindowPinLoaded || gWindowPinState.count == 0) return;
    DMPinApplySMContentLayout(self);
}

// The window card at a touch's point (1.8.9.4, read on the 17.5.1 iPad: the tap-to-front recognizer and the touch are both on SpringBoard's
// UISystemGestureView, in the system gesture window, so neither view is in a card): among the cards of the content views ordered with a pin, on
// the touch's screen and on the stage (not the App Switcher), the one on top there -- the highest zPosition, then the later subview --, our title
// bar above a card counted with it (Stage Manager engine). nil when none.
__attribute__((noinline)) static UIView *DMPinSMCardAtTouch(UITouch *t) {
    if (!t.window) return nil;
    UIScreen *scr = t.window.screen ?: [UIScreen mainScreen];
    CGPoint sp = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:scr.coordinateSpace];
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    UIView *best = nil;
    double bestZ = 0.0;
    for (UIView *content in gPinSMContentViews.allObjects) {
        if (!content.window || content.window.hidden || content.hidden || DMSnapScreenOf(content) != scr) continue;   // (a stage shown on the touch's screen)
        for (UIView *card in content.subviews) {
            if ((cardCls && ![card isKindOfClass:cardCls]) || card.hidden || card.alpha < 0.01 || DMPinSMEnvForCard(card) != 3) continue;
            CGRect r = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
            if (!DMPinRectIsFinite(r)) continue;
            if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
            if (!CGRectContainsPoint(r, sp)) continue;
            double z = card.layer.zPosition;
            if (!best || z >= bestZ) { best = card; bestZ = z; }
        }
    }
    return best;
}

// The window card a tap-to-front question is about (1.8.9.4; on iPadOS 17.5.1, 16.7.7 and 18.5: with a window pinned, a tap on a window
// behind it aborted SpringBoard into Safe Mode, "-[_UIPassthroughTapGestureRecognizer superview]: unrecognized selector"). iPadOS asks
// -[SBFluidSwitcherGestureManager _shouldTapToBringItemContainerForward:receiveTouch:] from gestureRecognizer:shouldReceiveTouch: with the tap's
// recognizer and the touch (the Stage Manager engine's and the Dock's own hooks of it take it so); its bare types, "B@:@@", cannot tell a recognizer
// from a view, so each argument's class is asked here. The card is the one the touch is in (what the tap brings forward), else the one the recognizer
// sits in, else the one under the touch's point; a view passed is read as its own card. nil when none: no card is ranked, noted or ordered then.
__attribute__((noinline)) static UIView *DMPinSMTapCard(id arg, UITouch *t) {   // (out of line: a fault here is Pin Window's)
    if ([arg isKindOfClass:[UIView class]]) return DMSMCardOfView((UIView *)arg);
    UIView *card = t ? DMSMCardOfView(t.view) : nil;
    if (!card && [arg isKindOfClass:[UIGestureRecognizer class]]) card = DMSMCardOfView(((UIGestureRecognizer *)arg).view);
    if (!card && t) card = DMPinSMCardAtTouch(t);   // (the touch's point: the 17.5.1 iPad gives both views as UISystemGestureView)
    return card;
}

static BOOL (*o_DMPinSMTapForward)(id, SEL, id, id);
__attribute__((noinline)) static BOOL DMPinSMTapForward(id self, SEL _cmd, id gesture, id touch) {
    UIView *card = nil;
    if (gWindowPinLoaded && gWindowPinState.count > 0) {
        UITouch *t = [touch isKindOfClass:[UITouch class]] ? (UITouch *)touch : nil;
        card = DMPinSMTapCard(gesture, t);
        if (DMPinTouchInsideHigherPinnedCard(card, t)) return NO;   // (a pinned window above the card covers the touch: it stays the touch's)
        NSString *ck = card ? DMSMCardKey(card) : nil;
        if (ck.length && MSBDPinTouch(&gWindowPinState, ck.UTF8String)) DMWindowPinSave();
    }
    BOOL res = o_DMPinSMTapForward(self, _cmd, gesture, touch);   // (Apple's question with its own arguments)
#if DEBUG
    if (gWindowPinLoaded && gWindowPinState.count > 0 && DMTestFlag("/tmp/macstatusbar-debug"))
        DMLog([NSString stringWithFormat:@"[pin] tap to front: %@ on %@, touch in %@, card %@ -> %d", NSStringFromClass([gesture class]),
               [gesture isKindOfClass:[UIGestureRecognizer class]] ? NSStringFromClass([((UIGestureRecognizer *)gesture).view class]) : @"-",
               [touch isKindOfClass:[UITouch class]] ? NSStringFromClass([((UITouch *)touch).view class]) : @"-", card ? (DMSMCardKey(card) ?: @"?") : @"none", res]);
#endif
    UIView *content = res && gWindowPinLoaded && gWindowPinState.count > 0 ? card.superview : nil;
    if (content) {   // (the card Apple brings forward goes over the pinned ones: they are put back on top)
        __weak UIView *wsv = content;
        dispatch_async(dispatch_get_main_queue(), ^{ if (wsv) DMPinApplySMContentLayout(wsv); });
    }
    return res;
}

__attribute__((noinline)) static void DMPinAfterSMClickForward(id gesture) {
    UIView *v = [gesture isKindOfClass:[UIGestureRecognizer class]] ? ((UIGestureRecognizer *)gesture).view : ([gesture isKindOfClass:[UIView class]] ? (UIView *)gesture : nil);
    UIView *card = v ? DMSMCardOfView(v) : nil;
    if (card) {
        NSString *ck = DMSMCardKey(card);
        if (ck.length && MSBDPinTouch(&gWindowPinState, ck.UTF8String)) DMWindowPinSave();
        if (card.superview) {
            __weak UIView *wsv = card.superview;
            dispatch_async(dispatch_get_main_queue(), ^{ if (wsv) DMPinApplySMContentLayout(wsv); });
        }
    }
}

static BOOL (*o_DMPinSMClickForward)(id, SEL, id);
__attribute__((noinline)) static BOOL DMPinSMClickForward(id self, SEL _cmd, id gesture) {
    BOOL orig = o_DMPinSMClickForward(self, _cmd, gesture);
    if (orig && gWindowPinLoaded && gWindowPinState.count > 0) DMPinAfterSMClickForward(gesture);
    return orig;
}

static BOOL DMPinMethodTypesOK(Class cls, SEL sel, const char *wantBare) {
    Method m = cls && sel ? class_getInstanceMethod(cls, sel) : NULL;
    if (!m || !wantBare) return NO;
    char bare[160];
    return MSBDHookBareTypes(method_getTypeEncoding(m), bare, sizeof(bare)) && strcmp(bare, wantBare) == 0;
}

__attribute__((noinline)) static void DMPinEnsureSMHooks(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinHooksIn || DMWindowPinSkipped()) return;
    Class contentCls = objc_getClass("SBFluidSwitcherContentView");
    Class gmCls = objc_getClass("SBFluidSwitcherGestureManager");
    if (!contentCls) return;
    gWindowPinHooksIn = YES;
    SEL sLayout = @selector(layoutSubviews);
    if (DMPinMethodTypesOK(contentCls, sLayout, "v@:")) {
        MSHookMessageEx(contentCls, sLayout, (IMP)DMPinSMContentLayout, (IMP *)&o_DMPinSMContentLayout);
    }
    // (no hit-test hook: the pinned cards are the content view's last subviews, in rank order (DMPinApplySMContentLayout), so UIKit's own
    //  hit test reaches them first. The one written for 1.8.9.2 checked "@@:{{dd}}@", which no iPadOS has ("@@:{dd}@"), and never went in.)
    if (gmCls) {
        SEL sTap = NSSelectorFromString(@"_shouldTapToBringItemContainerForward:receiveTouch:");
        if ([gmCls instancesRespondToSelector:sTap] && DMPinMethodTypesOK(gmCls, sTap, "B@:@@")) {
            MSHookMessageEx(gmCls, sTap, (IMP)DMPinSMTapForward, (IMP *)&o_DMPinSMTapForward);
        }
        SEL sClick = NSSelectorFromString(@"_shouldBeginClickDownToBringItemContainerForwardGesture:");
        if ([gmCls instancesRespondToSelector:sClick] && DMPinMethodTypesOK(gmCls, sClick, "B@:@")) {
            MSHookMessageEx(gmCls, sClick, (IMP)DMPinSMClickForward, (IMP *)&o_DMPinSMClickForward);
        }
    }
    DM_FEATURE_MARK("pin-window-sm-hooks");
    DMLog(@"[pin] Stage Manager pin hooks installed");
}

// ---- Aerial, MilkyWay4 & Zetsu Pin Ordering + Active App Focus Separation ----
static NSString *DMPinKeyForEngineStage(UIView *stage) {
    if (!stage) return nil;
    if (DMIsZetsuWindow(stage)) return DMPinStageKeyForBundle(DMZetsuWindowBundle((UIWindow *)stage));
    if (DMActiveEngine() == DMEngineMilkyWay && [stage respondsToSelector:@selector(bundleIdentifier)]) {
        return DMPinStageKeyForBundle([(AXWindowView *)stage bundleIdentifier]);
    }
    return DMPinStageKeyForBundle(DMStageBundle(stage));
}

__attribute__((noinline)) static NSString *DMPinKeyFor(id win) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !win) return nil;
    if ([win isKindOfClass:[DMNativeWindow class]]) return DMPinNativeKey((DMNativeWindow *)win);
    if ([win isKindOfClass:[UIView class]]) return DMPinKeyForEngineStage((UIView *)win);
    return nil;
}

__attribute__((noinline)) static BOOL DMPinKeyKeepsAtHomeOnMain(NSString *pk) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !MSBD_PIN_HOME_SHIPPED || !pk.length || DMPinHomeSkipped()) return NO;
    if (!gWindowPinLoaded) {
        if (access(MSBD_PIN_PLIST, F_OK) == 0) DMWindowPinEnsureLoaded();
        else return NO;
    }
    if (gWindowPinState.count == 0) return NO;
    UIScreen *mainScr = [UIScreen mainScreen];
    unsigned disp = DMPinDisplayIndexForScreen(mainScr);
    int desk = DMPinCurrentDesktopIndex(mainScr);
    BOOL kept = MSBDPinKeepsAtHome(&gWindowPinState, pk.UTF8String, disp, desk, 0) != 0;
    if (!kept && !DMSMKeyIsApp(pk)) {
        NSString *b = DMSMKeyBundle(pk);
        if (b.length) kept = MSBDPinKeepsAtHome(&gWindowPinState, b.UTF8String, disp, desk, 0) != 0;
    }
    if (kept) DM_FEATURE_MARK("pin-home-keeps-windows");
    return kept;
}

__attribute__((noinline)) static BOOL DMPinKeepsAtHome(id win) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !MSBD_PIN_HOME_SHIPPED || !win) return NO;
    if ([win isKindOfClass:[UIView class]] && ![win isKindOfClass:[DMNativeWindow class]]) {
        UIScreen *s = DMSnapScreenOf((UIView *)win);
        if (s && s != [UIScreen mainScreen]) return NO;
    }
    return DMPinKeyKeepsAtHomeOnMain(DMPinKeyFor(win));
}

__attribute__((noinline)) static BOOL DMWindowPinHasVisibleStageOnEngine(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || DMSMEngine()) return NO;
    if (DMActiveEngine() == DMEngineZetsu) {
        for (UIWindow *w in DMZetsuWindows()) {
            NSString *pk = DMPinKeyForEngineStage(w);
            if (pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(w)) && !DMStageMinimized(w)) return YES;
        }
        return NO;
    }
    NSArray<UIView *> *stages = DMAerialStages();
    for (UIView *st in stages) {
        if (!st || st.hidden || DMStageMinimized(st)) continue;
        NSString *pk = DMPinKeyForEngineStage(st);
        if (pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(st))) return YES;
    }
    return NO;
}

__attribute__((noinline)) static void DMWindowPinKeepStagesOnTop(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinSyncing || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || DMSMEngine()) return;
    if (DMActiveEngine() == DMEngineZetsu) { DMZetsuApplyLevels(); return; }
    gWindowPinSyncing = YES;
    NSArray<UIView *> *stages = DMAerialStages();
    BOOL fsHideUnpinned = DMFullScreenAppInFront() && ((gWindowsBehindApps || gFullScreenRaised) && !gWindowsPinnedForward);
    NSMutableArray<UIView *> *pinnedViews = [NSMutableArray array];
    for (UIView *st in stages) {
        if (!st || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        NSString *pk = DMPinKeyForEngineStage(st);
        BOOL isPinned = pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(st));
        if (isPinned) {
            if ([objc_getAssociatedObject(st, kPinHiddenFSKey) boolValue]) {
                st.hidden = NO;
                objc_setAssociatedObject(st, kPinHiddenFSKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            [pinnedViews addObject:st];
        } else if (fsHideUnpinned && gWindowPinState.count > 0 && DMWindowPinHasVisibleStageOnEngine()) {
            if (!st.hidden) {
                st.hidden = YES;
                objc_setAssociatedObject(st, kPinHiddenFSKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        } else if ([objc_getAssociatedObject(st, kPinHiddenFSKey) boolValue]) {
            st.hidden = NO;
            objc_setAssociatedObject(st, kPinHiddenFSKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    [pinnedViews sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        int ra = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(a).UTF8String);
        int rb = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(b).UTF8String);
        return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
    }];
    // (per parent, moved only when its pinned stages do not already end its subviews in rank order: then each brought up once, lowest first.
    //  Each one asked alone before, two pinned stages in one parent were swapped on every tick: MSBDPinTailInOrder)
    NSMutableArray<UIView *> *parents = [NSMutableArray array];
    for (UIView *pv in pinnedViews) {
        if (pv.superview && [parents indexOfObjectIdenticalTo:pv.superview] == NSNotFound) [parents addObject:pv.superview];
    }
    for (UIView *parent in parents) {
        NSArray<UIView *> *subs = parent.subviews;
        long idx[MSBD_PIN_MAX];
        int n = 0;
        BOOL over = NO;
        for (UIView *pv in pinnedViews) {
            if (pv.superview != parent) continue;
            if (n >= MSBD_PIN_MAX) { over = YES; break; }
            NSUInteger i = [subs indexOfObjectIdenticalTo:pv];
            idx[n++] = i == NSNotFound ? -1 : (long)i;
        }
        if (!over && MSBDPinTailInOrder(idx, n, (long)subs.count)) continue;
        for (UIView *pv in pinnedViews) {
            if (pv.superview == parent) [parent bringSubviewToFront:pv];
        }
    }
    gWindowPinSyncing = NO;
}

__attribute__((noinline)) static void DMWindowPinNoteStageRaised(UIView *stage) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinSyncing || !stage || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return;
    NSString *pk = DMPinKeyForEngineStage(stage);
    if (pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String)) {
        gPinActiveStageUnderneath = nil;
        MSBDPinTouch(&gWindowPinState, pk.UTF8String);
        DMWindowPinSave();
    } else {
        gPinActiveStageUnderneath = stage;
    }
    DMWindowPinKeepStagesOnTop();
}

__attribute__((noinline)) static UIView *DMWindowPinActiveStage(UIView *top) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !top || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return top;
    NSString *topKey = DMPinKeyForEngineStage(top);
    if (!topKey.length || !MSBDPinIsPinned(&gWindowPinState, topKey.UTF8String)) return top;
    UIView *under = gPinActiveStageUnderneath;
    if (under && !under.hidden && under.alpha > 0.05 && !DMStageMinimized(under) && ![objc_getAssociatedObject(under, kStageClosingKey) boolValue]) {
        return under;
    }
    return top;
}

__attribute__((noinline)) static void DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop) {
    if (!ordered.count) return;
    NSMutableArray<UIWindow *> *unpinned = [NSMutableArray array];
    NSMutableArray<UIWindow *> *pinned = [NSMutableArray array];
    BOOL pinsOn = MSBD_PIN_WINDOW_SHIPPED && gWindowPinLoaded && !DMWindowPinSkipped() && gWindowPinState.count > 0;   // (held or none pinned: the plain order)
    for (UIWindow *w in ordered) {
        NSString *pk = pinsOn ? DMPinKeyForEngineStage(w) : nil;
        if (pinsOn && pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(w)) && !DMStageMinimized(w)) {
            [pinned addObject:w];
        } else {
            [unpinned addObject:w];
        }
    }
    [pinned sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) {
        int ra = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(a).UTF8String);
        int rb = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(b).UTF8String);
        return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
    }];
    CGFloat pTop = MIN(kZetsuFrontLevel, kMenuWindowLevel - 2.5);
    if (pinned.count) {
        UIWindow *menuHost = gOverlay.window;
        if (menuHost) pTop = MIN(pTop, menuHost.windowLevel - 0.5);
        if (gDockMenuOpen) pTop = MIN(pTop, kBelowDockLevel);
    }
    CGFloat uTop = pinned.count ? MIN(unpinnedTop, pTop - 0.01 * (CGFloat)pinned.count) : unpinnedTop;
    for (NSUInteger i = 0; i < unpinned.count; i++) {
        UIWindow *w = unpinned[i];
        CGFloat want = uTop - 0.01 * (CGFloat)(unpinned.count - 1 - i);
        if (fabs(w.windowLevel - want) > 0.0001) w.windowLevel = want;
        objc_setAssociatedObject(w, kZetsuLevelKey, @(want), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (pinned.count) {
        for (NSUInteger i = 0; i < pinned.count; i++) {
            UIWindow *w = pinned[i];
            CGFloat want = pTop - 0.01 * (CGFloat)(pinned.count - 1 - i);
            if (fabs(w.windowLevel - want) > 0.0001) w.windowLevel = want;
            objc_setAssociatedObject(w, kZetsuLevelKey, @(want), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

// ---- NativeWindow Floating Layer (`gNativePinnedLayer`) & Cutout Mask on `gNativeLayer` ----
static UIWindow *DMPinEnsureNativePinnedLayer(void) {
    if (gNativePinnedLayer) return gNativePinnedLayer;
    (void)DMNativeLayer(); // ensures MSBNativeLayer class is registered once!
    Class sub = objc_getClass("MSBNativeLayer");
    SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
    if (!sub || ![sub instancesRespondToSelector:initRole]) return nil;
    @try {
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPinnedNativeWindows");
        w.backgroundColor = [UIColor clearColor];
        w.windowLevel = kNWBackLevel;
        w.hidden = YES;
        if (!w.rootViewController) w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativePinnedRotator = [UIView new];
        gNativePinnedRotator.backgroundColor = [UIColor clearColor];
        [w.rootViewController.view addSubview:gNativePinnedRotator];
        gNativePinnedLayer = w;
    } @catch (NSException *e) {}
    return gNativePinnedLayer;
}

static void DMPinCollectPinnedAppScreenRects(MSBDPinRect *outRects, int maxCount, int *outN) {
    int n = 0;
    if (!gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) { *outN = 0; return; }
    UIScreen *mainScr = [UIScreen mainScreen];
    if (DMSMEngine() || (DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow())) {
        for (UIView *card in gSMCards.allObjects) {
            if (n >= maxCount || !card.window || card.hidden || card.alpha < 0.01 || DMSnapScreenOf(card) != mainScr) continue;
            if (DMPinSMEnvForCard(card) != 3) continue;
            NSString *ck = DMSMCardKey(card);
            if (!ck.length || !DMPinKeyVisibleNow(ck, mainScr)) continue;
            CGRect r = [card convertRect:card.bounds toCoordinateSpace:mainScr.coordinateSpace];
            if (!DMPinRectIsFinite(r)) continue;
            if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
            outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    } else if (DMActiveEngine() == DMEngineZetsu) {
        for (UIWindow *zw in DMZetsuWindows()) {
            if (n >= maxCount || zw.hidden || DMStageMinimized(zw)) continue;
            NSString *pk = DMPinKeyForEngineStage(zw);
            if (!pk.length || !DMPinKeyVisibleNow(pk, mainScr)) continue;
            CGRect r = zw.frame;
            outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    } else {
        NSArray<UIView *> *stages = DMAerialStages();
        for (UIView *st in stages) {
            if (n >= maxCount || !st || st.hidden || DMStageMinimized(st)) continue;
            NSString *pk = DMPinKeyForEngineStage(st);
            if (!pk.length || !DMPinKeyVisibleNow(pk, mainScr)) continue;
            CGRect r = DMKeepCoveredFrame(st);
            if (!CGRectIsNull(r) && !CGRectIsEmpty(r)) outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    }
    *outN = n;
}

__attribute__((noinline)) static BOOL DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !layer || layer != gNativeLayer || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return NO;
    MSBDPinRect pRects[MSBD_PIN_MAX]; int nP = 0;
    DMPinCollectPinnedAppScreenRects(pRects, MSBD_PIN_MAX, &nP);
    if (nP <= 0) return NO;
    CGPoint sp = [layer convertPoint:layerPoint toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    for (int i = 0; i < nP; i++) {
        if (sp.x >= pRects[i].x && sp.x <= pRects[i].x + pRects[i].w &&
            sp.y >= pRects[i].y && sp.y <= pRects[i].y + pRects[i].h) {
            return YES;
        }
    }
    return NO;
}

static void DMPinReparentNativeWindow(DMNativeWindow *w, UIView *destRotator) {
    if (!w || !destRotator || w.superview == destRotator) return;
    UIResponder *savedTyping = nil;
    if (w == gNativeActive && w.window) {
        UIResponder *fr = nil; @try { fr = [w.window valueForKey:@"firstResponder"]; } @catch (id e) {}
        if ([UIResponder dm_currentFirstResponderIsIn:w.window] && [fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w]) {
            savedTyping = fr;
        }
    }
    [destRotator addSubview:w];
    if (savedTyping && w.window) {
        if (!w.window.isKeyWindow) [w.window makeKeyWindow];
        [savedTyping becomeFirstResponder];
    }
}

__attribute__((noinline)) static void DMWindowPinSyncNative(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;   // (held: no pinned layer was ever made and the native layer's mask is never ours)
    if (!gWindowPinLoaded || DMWindowPinSkipped()) {
        if (gNativeLayer.layer.mask) gNativeLayer.layer.mask = nil;
        if (gNativePinnedLayer && !gNativePinnedLayer.hidden) gNativePinnedLayer.hidden = YES;
        return;
    }
    // Prune closed native windows from pin state
    NSMutableSet<NSString *> *liveNativeKeys = [NSMutableSet set];
    for (DMNativeWindow *w in gNativeWindows) [liveNativeKeys addObject:DMPinNativeKey(w)];
    BOOL pruned = NO;
    for (int i = gWindowPinState.count - 1; i >= 0; i--) {
        if (strncmp(gWindowPinState.items[i].key, "native:", 7) == 0) {
            NSString *nk = @(gWindowPinState.items[i].key);
            if (![liveNativeKeys containsObject:nk]) {
                MSBDPinRemove(&gWindowPinState, nk.UTF8String);
                pruned = YES;
            }
        }
    }
    if (pruned) DMWindowPinSave();

    // Reparent pinned vs unpinned DMNativeWindows and sync title-bar pin buttons
    NSMutableArray<DMNativeWindow *> *pinnedNative = [NSMutableArray array];
    MSBDPinRect unpinnedRects[16]; int nUnpinned = 0;
    for (DMNativeWindow *w in gNativeWindows) {
        NSString *nk = DMPinNativeKey(w);
        BOOL isPinned = nk.length && MSBDPinIsPinned(&gWindowPinState, nk.UTF8String);
        DMPinSyncBarButton(w.titleBar, nk, NO, w == gNativeActive);
        if (isPinned && !w.hidden) {
            [pinnedNative addObject:w];
        } else {
            if (gNativeRotator && w.superview == gNativePinnedRotator) DMPinReparentNativeWindow(w, gNativeRotator);
            if (!w.hidden && nUnpinned < 16 && gNativeRotator) {
                CGRect sr = [gNativeRotator convertRect:w.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
                unpinnedRects[nUnpinned++] = (MSBDPinRect){ sr.origin.x, sr.origin.y, sr.size.width, sr.size.height };
            }
        }
    }

    if (pinnedNative.count > 0 && !gNativeAway) {
        UIWindow *pl = DMPinEnsureNativePinnedLayer();
        if (pl && gNativePinnedRotator) {
            if (pl.hidden) pl.hidden = NO;
            gNativePinnedRotator.userInteractionEnabled = YES;
            gNativePinnedRotator.alpha = gNativeRotator ? gNativeRotator.alpha : 1.0;
            // (its container undoes THIS layer's own lie, measured now that it is on screen: on iPadOS 16 it can lie unlike the native layer
            //  -- made hidden, it kept 768 x 1024 in landscape while the native layer was 1024 x 768 -- and the native layer's turn and size
            //  copied here drew pinned Finder / Trash windows sideways, GitHub #22. common/NativeTurn.h, NativeWindow.h DMNativeTurnRotator)
            DMNativeUpdateRotation();
            [pinnedNative sortUsingComparator:^NSComparisonResult(DMNativeWindow *a, DMNativeWindow *b) {
                int ra = MSBDPinRank(&gWindowPinState, DMPinNativeKey(a).UTF8String);
                int rb = MSBDPinRank(&gWindowPinState, DMPinNativeKey(b).UTF8String);
                return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
            }];
            for (DMNativeWindow *pw in pinnedNative) {
                if (pw.superview != gNativePinnedRotator) DMPinReparentNativeWindow(pw, gNativePinnedRotator);
                [gNativePinnedRotator bringSubviewToFront:pw];
            }
            CGFloat want = MIN(DMNativeFrontLevel() + 0.3, kMenuWindowLevel - 1.5);
            UIWindow *menuHost = gOverlay.window;
            if (menuHost && menuHost != pl) want = MIN(want, menuHost.windowLevel - 0.5);
            if (gDockMenuOpen && gDockMenuWindow) want = MIN(want, gDockMenuWindow.windowLevel - 0.5);
            if (fabs(pl.windowLevel - want) > 0.001) pl.windowLevel = want;
        }
    } else if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        if (gNativePinnedRotator) gNativePinnedRotator.userInteractionEnabled = NO;
        gNativePinnedLayer.hidden = YES;
    }

    // Even-odd cutout mask on gNativeLayer when an unpinned active DMNativeWindow overlaps a pinned app window
    MSBDPinRect pinnedAppRects[MSBD_PIN_MAX]; int nPinnedApps = 0;
    if (gNativeLayer && !gNativeLayer.hidden && gNativeActive && !MSBDPinIsPinned(&gWindowPinState, DMPinNativeKey(gNativeActive).UTF8String)) {
        DMPinCollectPinnedAppScreenRects(pinnedAppRects, MSBD_PIN_MAX, &nPinnedApps);
    }
    if (gNativeLayer && MSBDPinNativeLayerNeedsCutout(unpinnedRects, nUnpinned, pinnedAppRects, nPinnedApps)) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRect:gNativeLayer.bounds];
        for (int i = 0; i < nPinnedApps; i++) {
            CGRect sr = CGRectMake(pinnedAppRects[i].x, pinnedAppRects[i].y, pinnedAppRects[i].w, pinnedAppRects[i].h);
            CGRect lr = [gNativeLayer convertRect:sr fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:lr cornerRadius:12.0]];
        }
        CAShapeLayer *mask = [gNativeLayer.layer.mask isKindOfClass:[CAShapeLayer class]] ? (CAShapeLayer *)gNativeLayer.layer.mask : [CAShapeLayer layer];
        mask.fillRule = kCAFillRuleEvenOdd;
        mask.path = path.CGPath;
        if (gNativeLayer.layer.mask != mask) gNativeLayer.layer.mask = mask;
    } else if (gNativeLayer.layer.mask) {
        gNativeLayer.layer.mask = nil;
    }
}

// ---- Lifecycle Hooks (Close / Quit / Full-Screen Zoom) ----
__attribute__((noinline)) static void DMWindowPinOnBundleClosed(NSString *bundle) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bundle.length || !gWindowPinLoaded || gWindowPinState.count == 0) return;
    if (MSBDPinRemoveForBundle(&gWindowPinState, bundle.UTF8String) > 0) {
        DMWindowPinSave();
        DMWindowPinRefreshAll();
    }
}

__attribute__((noinline)) static void DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !key.length || !gWindowPinLoaded || gWindowPinState.count == 0) return;
    if (MSBDPinOnLifecycle(&gWindowPinState, key.UTF8String, closedOrQuit ? 1 : 0, enteredFullScreen ? 1 : 0, 0)) {
        DMWindowPinSave();
        DMWindowPinRefreshAll();
    }
}

// ---- Refresh All Visuals Across Active Engine ----
__attribute__((noinline)) static void DMWindowPinRefreshAll(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;
    DMWindowPinEnsureLoaded();
    DMPinSMPruneContentViews();
    if (DMSMEngine() || (DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow())) {
        NSMutableSet<NSValue *> *seenSuperviews = [NSMutableSet set];
        for (UIView *card in gSMCards.allObjects) {
            UIView *sv = card.superview;
            if (!sv) continue;
            NSValue *key = [NSValue valueWithPointer:(__bridge const void *)sv];
            if ([seenSuperviews containsObject:key]) continue;
            [seenSuperviews addObject:key];
            DMPinApplySMContentLayout(sv);
        }
        for (DMSMTitleBar *bar in gSMBars.allObjects) {
            NSString *ck = bar.key ?: bar.bundle;
            DMPinSyncBarButton(bar, ck, NO, [ck isEqualToString:DMSMFrontWindowKey()]);
        }
    }
    if (DMActiveEngine() == DMEngineZetsu) {
        DMZetsuApplyLevels();
        for (UIWindow *zw in DMZetsuWindows()) {
            id ctl = DMZetsuController(zw);
            UIView *menu = nil; @try { menu = [ctl valueForKey:@"menu"]; } @catch (id e) {}
            if ([menu isKindOfClass:[UIView class]]) {
                NSString *pk = DMPinKeyForEngineStage(zw);
                DMPinSyncBarButton(menu, pk, NO, zw == DMZetsuOrdered().lastObject);
            }
        }
    } else if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) {
        DMWindowPinKeepStagesOnTop();
        DMApplyWindowLevel();
    }
    DMWindowPinSyncNative();
}

// ---- Menu Bar Target Resolution & Row Builder (`DMOpenAppMenu` & `DMOpenFinderMenu`) ----
__attribute__((noinline)) static NSString *DMWindowPinMenuTarget(BOOL *outPinned, BOOL *outCanPin, UIScreen **outScreen, NSString *barKey, BOOL otherBar) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return nil;
    if (outPinned) *outPinned = NO;
    if (outCanPin) *outCanPin = NO;
    if (outScreen) *outScreen = [UIScreen mainScreen];
    DMWindowPinEnsureLoaded();
    if (DMWindowPinSkipped() || MSBDGuidedAccessActive()) return nil;

    // 1. Frontmost NativeWindow on built-in screen
    if (!otherBar && gNativeActive && !gNativeActive.hidden) {
        NSString *nk = DMPinNativeKey(gNativeActive);
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, nk.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = YES;
        return nk;
    }

    // 2. Our Stage Manager engine (built-in or external TV barKey)
    if (DMSMEngine()) {
        NSString *k = (otherBar && barKey.length) ? barKey : DMSMFrontWindowKey();
        if (!k.length) return nil;
        UIView *card = DMSMCardFor(k);
        if (card && outScreen) *outScreen = DMSnapScreenOf(card);
        BOOL isFS = (!otherBar && DMSMFrontIsFullScreen()) || (card && DMSMCardIsFullSize(card));
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, k.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pinned || (MSBDPinCanPin(1, isFS ? 1 : 0, 0, 0) != 0);
        return k;
    }

    // 3. Stock iPadOS Stage Manager with Enable Windowing OFF
    if (!otherBar && DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow()) {
        id stage = DMSMShownMainStage();
        NSString *k = DMSMNewestKeyIn(stage);
        if (!k.length) return nil;
        id attrs = nil; (void)DMSMItemFor(stage, k, &attrs);
        BOOL isFS = attrs ? DMSMAttrsFullScreen(attrs) : NO;
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, k.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pinned || (MSBDPinCanPin(1, isFS ? 1 : 0, 0, 0) != 0);
        return k;
    }

    if (otherBar) return nil;

    // 4. Zetsu / Aerial / MilkyWay4
    if (DMActiveEngine() == DMEngineZetsu) {
        UIWindow *zw = DMZetsuOrdered().lastObject;
        if (!zw || DMFullScreenAppInFront()) return nil;
        NSString *pk = DMPinKeyForEngineStage(zw);
        BOOL pinned = pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String);
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pk.length > 0;
        return pk;
    }
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) {
        if (!DMWindowsOwnStatusBar()) return nil;
        UIView *rawTop = DMActiveEngine() == DMEngineMilkyWay ? DMTopWindow() : DMTopStage();
        UIView *active = DMWindowPinActiveStage(DMKeepCoveredActive(rawTop));
        if (!active || active.hidden || DMStageMinimized(active)) return nil;
        NSString *pk = DMPinKeyForEngineStage(active);
        BOOL pinned = pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String);
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pk.length > 0;
        return pk;
    }
    return nil;
}

__attribute__((noinline)) static DMRow *DMWindowPinMenuRow(NSString *barKey, BOOL otherBar) {
    if (!MSBD_PIN_WINDOW_SHIPPED || DMWindowPinSkipped()) return nil;   // (held: no Pin Window row in the App or Finder menu)
    BOOL pinned = NO, canPin = NO;
    UIScreen *scr = [UIScreen mainScreen];
    NSString *targetKey = DMWindowPinMenuTarget(&pinned, &canPin, &scr, barKey, otherBar);
    NSString *title = pinned ? @"Unpin Window" : @"Pin Window";
    BOOL enabled = targetKey.length > 0 && canPin;
    return [[DMRow alloc] initWithTitle:title enabled:enabled handler:DMCloseThen(^{
        if (DMGARefuses(@"pin window") || !targetKey.length) return;
        DMWindowPinEnsureLoaded();
        DMPinEnsureSMHooks();
        int res = MSBDPinToggle(&gWindowPinState, targetKey.UTF8String, DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr), 1, 0, 0, MSBDGuidedAccessActive() ? 1 : 0);
        if (res >= 0) {
            DM_FEATURE_MARK("pin-window");
            DMWindowPinSave();
            DMLog([NSString stringWithFormat:@"[pin] %@ -> %@", targetKey, res == 1 ? @"pinned" : @"unpinned"]);
            DMWindowPinRefreshAll();
        }
    })];
}

__attribute__((noinline)) static void DMWindowPinTick(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;   // (held: not even the saved-pins file is looked for)
    if (!gWindowPinLoaded) {
        if (access(MSBD_PIN_PLIST, F_OK) == 0) DMWindowPinEnsureLoaded();
        else return;
    }
    if (gWindowPinState.count == 0 || gMSWOpen || gMSWSwitching) return;
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) DMWindowPinKeepStagesOnTop();
    if (gNativeLayer && !gNativeLayer.hidden) DMWindowPinSyncNative();
}
// ==== END SECTION: WindowPin.h ====
// ---- Stage Manager engine helpers (study, 28 Sep) ----
// ==== SECTION: ShowResizeHandles.h ====
// ShowResizeHandles.h -- SpringBoard runtime glue for Settings > Windows & Multitasking > Show Resize Handles (1.8.9.5).
// Included near the end of statusbar/StatusBar.x (after WindowPin.h, before KeepCovered.h).
// Every entry point is __attribute__((noinline)) and named DMShowResizeHandles... so tools/make-crashmap.py maps it to showResizeHandles.
#include "../common/ShowResizeHandlesRule.h"

static MSBDShowHandlesMode gDMShowResizeHandlesStored = kMSBDShowHandlesAlways;
static BOOL gDMShowResizeHandlesLoaded = NO;
static BOOL gDMShowResizeHandlesDirty = YES;

__attribute__((noinline)) static MSBDShowHandlesMode DMShowResizeHandlesEffectiveMode(void) {
    if (gStockBar) return kMSBDShowHandlesAlways;
    BOOL engineWorks = DMSMEngine() || DMActiveEngine() != DMEngineNone;
    return MSBDShowHandlesEffectiveMode(gDMShowResizeHandlesStored, engineWorks);
}

__attribute__((noinline)) static BOOL DMShowResizeHandlesTickNeeded(void) {
    if (gStockBar) return NO;
    return MSBDShowHandlesTickNeeded(DMShowResizeHandlesEffectiveMode(), gDMShowResizeHandlesDirty) ? YES : NO;
}

// The front/key window on the desktop for Aerial (3.0 & 5.x), Zetsu, and MilkyWay4: nil when a built-in window (Finder, TextEdit, About) is
// active in front of the engine's windows, when a full-screen app owns the bar, or at the Home Screen with all windows minimized/away.
__attribute__((noinline)) static UIView *DMShowResizeHandlesFrontStage(void) {
    if (gStockBar || DMSMEngine() || DMActiveEngine() == DMEngineNone) return nil;
    if (DMNativeActiveApp() != nil || !DMWindowsOwnStatusBar()) return nil;
    UIView *rawTop = DMActiveEngine() == DMEngineMilkyWay ? DMTopWindow() : DMTopStage();
    UIView *active = DMWindowPinActiveStage(DMKeepCoveredActive(rawTop));
    if (!active || active.hidden || active.alpha <= 0.05 || DMStageMinimized(active)) return nil;
    if ([objc_getAssociatedObject(active, kStageClosingKey) boolValue] || [objc_getAssociatedObject(active, kMSWAwayKey) boolValue]) return nil;
    return active;
}

__attribute__((noinline)) static BOOL DMShowResizeHandlesStageShown(UIView *w) {
    if (!w || w.hidden || w.alpha <= 0.05 || DMStageMinimized(w)) return NO;
    if ([objc_getAssociatedObject(w, kStageClosingKey) boolValue] || [objc_getAssociatedObject(w, kStageEnteringKey) boolValue]) return NO;
    if ([objc_getAssociatedObject(w, kMSWAwayKey) boolValue]) return NO;
    return YES;
}

// Called from each engine's own chrome pass (DMStyleStage, DMAerial5Theme, DMZetsuMacShape, DMRestyleWindowButtons).
__attribute__((noinline)) static BOOL DMShowResizeHandlesForStage(UIView *w) {
    if (!w || gStockBar) return YES;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    if (eff == kMSBDShowHandlesAlways) return YES;
    if (eff == kMSBDShowHandlesNever) return NO;
    BOOL shown = DMShowResizeHandlesStageShown(w);
    UIView *front = shown ? DMShowResizeHandlesFrontStage() : nil;
    return MSBDShowHandlesMarkVisible(eff, true, shown, front != nil && w == front) ? YES : NO;
}

// The front window key on a Stage Manager card's display (per display when an external TV is connected via DMBarFrontOn; DMSMFrontWindowKey
// on the iPad alone). Nil when a built-in native window is active on that display or the stage is in native full screen / at Home.
__attribute__((noinline)) static NSString *DMShowResizeHandlesSMFrontKeyForCard(UIView *card) {
    if (!card || gStockBar || !DMSMEngine()) return nil;
    UIScreen *tv = DMExternalScreenOf(card);
    if ((!tv && !DMBarFrontTV()) || DMBarFrontSkipped()) {
        if (DMNativeActiveApp() != nil || DMSMFrontIsFullScreen()) return nil;
        return DMSMFrontWindowKey();
    }
    SBApplication *app = nil; NSString *deskKey = nil; BOOL noLights = NO, native = NO;
    int way = DMBarFrontOn(tv, &app, &deskKey, &noLights, &native);
    if (native || way == kMSBDBarFrontNone) return nil;
    if (!tv && !deskKey.length && way == kMSBDBarFrontActive) {
        if (DMSMFrontIsFullScreen()) return nil;
        return DMSMFrontWindowKey();
    }
    return deskKey;
}

// Hooked into gDMShowHandlesSMCardFn for DMSMPlaceGrips and SBAppResizeGrabberView.
__attribute__((noinline)) static BOOL DMShowResizeHandlesForSMCard(UIView *card) {
    if (!card || gStockBar) return YES;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    if (eff == kMSBDShowHandlesAlways) return YES;
    if (eff == kMSBDShowHandlesNever) return NO;
    NSString *ck = DMSMCardKey(card) ?: DMSMCardBundle(card);
    BOOL shown = ck.length > 0 && card.window != nil && !card.hidden && card.alpha > 0.05 && !DMSMCardIsFullSize(card);
    NSString *frontKey = shown ? DMShowResizeHandlesSMFrontKeyForCard(card) : nil;
    return MSBDShowHandlesMarkVisible(eff, true, shown, shown && frontKey.length > 0 && [ck isEqualToString:frontKey]) ? YES : NO;
}

// Syncs built-in Mac windows (Finder, TextEdit, Classic About) while an engine is active without editing NativeWindow.h: hides/shows only the
// decorative grip subview inside _gripL/_gripR, leaving _gripL/_gripR hotboxes untouched so corner resizing always works.
__attribute__((noinline)) static NSUInteger DMShowResizeHandlesSyncNativeWindows(MSBDShowHandlesMode eff) {
    if (gStockBar || !gNativeWindows.count) return 0;
    Class nwc = [DMNativeWindow class];
    Ivar il = nwc ? class_getInstanceVariable(nwc, "_gripL") : NULL;
    Ivar ir = nwc ? class_getInstanceVariable(nwc, "_gripR") : NULL;
    if (!il || !ir) return 0;
    DMNativeWindow *activeNative = DMNativeActiveApp();
    BOOL layerShown = gNativeLayer && !gNativeLayer.hidden && !gNativeAway;
    NSUInteger n = 0;
    for (DMNativeWindow *nw in gNativeWindows) {
        BOOL shown = layerShown && !nw.hidden && nw.alpha > 0.05 && nw.window != nil && !nw.window.hidden;
        BOOL isFront = shown && activeNative != nil && nw == activeNative;
        BOOL wChanged = NO;
        BOOL dark = nw.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        for (int side = 0; side < 2; side++) {
            UIView *hot = object_getIvar(nw, side == 0 ? il : ir);
            UIView *pill = [hot isKindOfClass:[UIView class]] ? hot.subviews.firstObject : nil;
            if (!pill) continue;
            BOOL vis = MSBDShowHandlesMarkVisible(eff, !hot.hidden, shown, isFront);
            if (pill.hidden == vis) { pill.hidden = !vis; wChanged = YES; }
            if (vis) {
                UIColor *gc = DMResizeGripColor(dark);
                if (![pill.backgroundColor isEqual:gc]) pill.backgroundColor = gc;
            }
        }
        if (wChanged) n++;
    }
    return n;
}

// Updates every live Stage Manager card immediately on front-window or setting changes (both Mac corner grips and Stage Manager's own corner
// grabber arcs SBAppResizeGrabberView, preserving Apple's requested alpha via DMSMGrabberAlphaOurs / kSMGrabberAppleAlphaKey).
__attribute__((noinline)) static void DMShowResizeHandlesSyncSMCards(void) {
    if (gStockBar || !DMSMEngine()) return;
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    for (UIView *card in gSMCards.allObjects) {
        if (!card.window) continue;
        DMSMTitleBar *bar = objc_getAssociatedObject(card, kSMBarKey);
        BOOL inMain = [NSStringFromClass([card.window class]) isEqualToString:@"SBMainSwitcherWindow"] && !DMSMCardIsFullSize(card);
        BOOL allow = inMain && DMShowResizeHandlesForSMCard(card);
        UIView *gl = objc_getAssociatedObject(card, &kSMGripLKey);
        UIView *gr = objc_getAssociatedObject(card, &kSMGripRKey);
        if (!gSMAppleHandles) {
            BOOL showMac = allow && bar && !bar.hidden && bar.userInteractionEnabled;
            BOOL bothShown = gl && !gl.hidden && gr && !gr.hidden;
            BOOL anyShown = (gl && !gl.hidden) || (gr && !gr.hidden);
            if (showMac && !bothShown) {
                DMSMPlaceGrips(card, DMSMCardBundle(card), YES);
                if (bar) DMSMChromeOnTop(card, bar);
            } else if (!showMac && anyShown) {
                if (gl) gl.hidden = YES;
                if (gr) gr.hidden = YES;
            }
        } else {
            if (gl && !gl.hidden) gl.hidden = YES;
            if (gr && !gr.hidden) gr.hidden = YES;
            UIView *page = DMSMPageViewOf(card);
            for (UIView *g in page.subviews) {
                if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
                NSNumber *appleA = objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey);
                double target = 0.0;
                MSBDGrabberSyncAction act = MSBDGrabberSyncDecide(true, allow, g.alpha, appleA != nil, appleA ? appleA.doubleValue : 0.0, &target);
                if (act != kMSBDGrabberActNone) {
                    DMSMGrabberAlphaOurs(g, (CGFloat)target);
                    [g setNeedsLayout];
                }
            }
        }
    }
}

// Reconciles all open windows across the active engine (and built-in Mac windows) immediately on front changes, preference changes, and watcher ticks.
__attribute__((noinline)) static void DMShowResizeHandlesFollow(void) {
    if (gStockBar) return;
    DM_FEATURE_MARK("show-resize-handles");
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    NSUInteger changed = 0;
    if (DMSMEngine()) {
        DMShowResizeHandlesSyncSMCards();
    } else if (DMActiveEngine() != DMEngineNone) {
        UIView *front = eff == kMSBDShowHandlesFrontOnly ? DMShowResizeHandlesFrontStage() : nil;
        BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
        Class mwClass = objc_getClass("AXWindowView");
        for (UIView *w in DMAerialStagesAll()) {
            BOOL shown = DMShowResizeHandlesStageShown(w);
            BOOL isFront = shown && front != nil && w == front;
            BOOL wChanged = NO;
            for (int side = 0; side < 2; side++) {
                UIView *g3 = objc_getAssociatedObject(w, side == 0 ? kStageGripBLKey : kStageGripBRKey);
                if (g3) {
                    UIView *h3 = DMStageValue(w, @[side == 0 ? @"_handleBL" : @"_handleBR"]);
                    BOOL hLive = [h3 isKindOfClass:[UIView class]] && !h3.hidden;
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, hLive, shown, isFront);
                    if (g3.hidden == vis) { g3.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        UIColor *gc = DMResizeGripColorFor(DMStageBundle(w), dark);
                        if (![g3.backgroundColor isEqual:gc]) g3.backgroundColor = gc;
                        g3.center = CGPointMake(side == 0 ? kMilkyWayCorner : (w.bounds.size.width - kMilkyWayCorner), w.bounds.size.height - kMilkyWayCorner);
                    }
                }
                for (int e = 0; e < 2; e++) {
                    UIView *box = objc_getAssociatedObject(w, e == 0 ? (side == 0 ? kA5GripBLKey : kA5GripBRKey) : (side == 0 ? kZetsuGripLKey : kZetsuGripRKey));
                    UIView *in = box ? box.subviews.firstObject : nil;
                    if (!in) continue;
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, !box.hidden, shown, isFront);
                    if (in.hidden == vis) { in.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        NSString *bid = e == 0 ? DMStageBundle(w) : DMZetsuWindowBundle((UIWindow *)w);
                        UIColor *gc = DMResizeGripColorFor(bid, dark);
                        if (![in.backgroundColor isEqual:gc]) in.backgroundColor = gc;
                    }
                }
            }
            if (mwClass && [w isKindOfClass:mwClass]) {
                UIView *sc = nil; @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id x) {}
                UIView *gm = [sc isKindOfClass:[UIView class]] ? objc_getAssociatedObject(sc, kMWGripKey) : nil;
                if (gm) {
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, !sc.hidden, shown, isFront);
                    if (gm.hidden == vis) { gm.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        UIColor *gc = DMResizeGripColorFor([(AXWindowView *)w bundleIdentifier], dark);
                        if (![gm.backgroundColor isEqual:gc]) gm.backgroundColor = gc;
                    }
                }
            }
            if (wChanged) changed++;
        }
    }
    changed += DMShowResizeHandlesSyncNativeWindows(eff);
    gDMShowResizeHandlesDirty = NO;
    if (changed && DMTestFlag("/tmp/macstatusbar-debug")) {
        DMLog([NSString stringWithFormat:@"[grips] Show Resize Handles (%s): updated %lu window(s)", MSBDShowHandlesModeText(eff), (unsigned long)changed]);
    }
}

__attribute__((noinline)) static void DMShowResizeHandlesLoadPref(void) {
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    MSBDShowHandlesMode mode = kMSBDShowHandlesAlways;
    CFPropertyListRef ref = CFPreferencesCopyValue(CFSTR(MSBD_SHOW_RESIZE_HANDLES_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (ref) {
        if (CFGetTypeID(ref) == CFStringGetTypeID()) mode = MSBDShowHandlesModeFromText((__bridge NSString *)ref ? [(__bridge NSString *)ref UTF8String] : NULL);
        CFRelease(ref);
    }
    BOOL changed = !gDMShowResizeHandlesLoaded || mode != gDMShowResizeHandlesStored;
    gDMShowResizeHandlesLoaded = YES;
    gDMShowResizeHandlesStored = mode;
    if (changed) {
        gDMShowResizeHandlesDirty = YES;
        DMLog([NSString stringWithFormat:@"[grips] Show Resize Handles: %s", MSBDShowHandlesModeText(mode)]);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        gDMShowResizeHandlesDirty = YES;
        if (DMSMEngine()) DMSMRefreshBars();
        else DMShowResizeHandlesFollow();
    });
}

#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
__attribute__((noinline)) static void DMShowResizeHandlesInfo(void) {
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    NSMutableString *out = [NSMutableString stringWithFormat:@"[handlesinfo] stored=%s effective=%s smEngine=%d activeEngine=%d smAppleHandles=%d tintGrips=%d",
                            MSBDShowHandlesModeText(gDMShowResizeHandlesStored), MSBDShowHandlesModeText(eff), DMSMEngine(), (int)DMActiveEngine(), gSMAppleHandles, gTintGrips];
    if (DMSMEngine()) {
        [out appendFormat:@" smFront=%@", DMSMFrontWindowKey() ?: @"(none)"];
        for (UIView *card in gSMCards.allObjects) {
            if (!card.window) continue;
            NSString *ck = DMSMCardKey(card) ?: DMSMCardBundle(card) ?: @"?";
            UIView *gl = objc_getAssociatedObject(card, &kSMGripLKey), *gr = objc_getAssociatedObject(card, &kSMGripRKey);
            NSMutableArray<NSString *> *grabs = [NSMutableArray array];
            for (UIView *g in DMSMPageViewOf(card).subviews) {
                if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
                NSNumber *aa = objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey);
                [grabs addObject:[NSString stringWithFormat:@"%.2f(apple=%@)", g.alpha, aa ? [NSString stringWithFormat:@"%.2f", aa.doubleValue] : @"unset"]];
            }
            unsigned long long corners = [card respondsToSelector:@selector(allowedTouchResizeCorners)]
                ? [card allowedTouchResizeCorners] : 0;
            [out appendFormat:@"\n  smCard %@ frame=%@ allow=%d macGrips=[L:%@ R:%@] grabbers=[%@] touchCorners=0x%llx",
             ck, NSStringFromCGRect([card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace]),
             DMShowResizeHandlesForSMCard(card),
             gl ? (gl.hidden ? @"hidden" : @"shown") : @"nil",
             gr ? (gr.hidden ? @"hidden" : @"shown") : @"nil",
             [grabs componentsJoinedByString:@","], corners];
        }
    } else if (DMActiveEngine() != DMEngineNone) {
        UIView *front = DMShowResizeHandlesFrontStage();
        [out appendFormat:@" frontStage=%@", front ? (DMStageBundle(front) ?: @"?") : @"(none)"];
        Class mwClass = objc_getClass("AXWindowView");
        for (UIView *w in DMAerialStagesAll()) {
            NSString *bid = DMStageBundle(w) ?: @"?";
            BOOL shown = DMShowResizeHandlesStageShown(w);
            UIView *g3L = objc_getAssociatedObject(w, kStageGripBLKey), *g3R = objc_getAssociatedObject(w, kStageGripBRKey);
            UIView *a5L = objc_getAssociatedObject(w, kA5GripBLKey), *a5R = objc_getAssociatedObject(w, kA5GripBRKey);
            UIView *zL = objc_getAssociatedObject(w, kZetsuGripLKey), *zR = objc_getAssociatedObject(w, kZetsuGripRKey);
            UIView *hBL = DMStageValue(w, @[@"_handleBL"]), *hBR = DMStageValue(w, @[@"_handleBR"]);
            UIView *sc = nil; if (mwClass && [w isKindOfClass:mwClass]) { @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id x) {} }
            UIView *gm = [sc isKindOfClass:[UIView class]] ? objc_getAssociatedObject(sc, kMWGripKey) : nil;
            [out appendFormat:@"\n  stage %@ shown=%d isFront=%d allow=%d", bid, shown, w == front, DMShowResizeHandlesForStage(w)];
            if (g3L || g3R) [out appendFormat:@" a3=[L:%@ R:%@ hBL:%.3f/%d hBR:%.3f/%d]", g3L ? (g3L.hidden ? @"hidden" : @"shown") : @"nil", g3R ? (g3R.hidden ? @"hidden" : @"shown") : @"nil", hBL.alpha, hBL.hidden, hBR.alpha, hBR.hidden];
            if (a5L || a5R) [out appendFormat:@" a5=[boxL:%d/gripL:%@ boxR:%d/gripR:%@ hBL:%.3f/%d hBR:%.3f/%d]", a5L.hidden, a5L.subviews.firstObject.hidden ? @"hidden" : @"shown", a5R.hidden, a5R.subviews.firstObject.hidden ? @"hidden" : @"shown", hBL.alpha, hBL.hidden, hBR.alpha, hBR.hidden];
            if (zL || zR) [out appendFormat:@" zetsu=[boxL:%d/gripL:%@ boxR:%d/gripR:%@]", zL.hidden, zL.subviews.firstObject.hidden ? @"hidden" : @"shown", zR.hidden, zR.subviews.firstObject.hidden ? @"hidden" : @"shown"];
            if (sc || gm) [out appendFormat:@" mw=[scHidden:%d grip:%@]", sc.hidden, gm ? (gm.hidden ? @"hidden" : @"shown") : @"nil"];
        }
    }
    DMLog(out);
}
#endif
// ==== END SECTION: ShowResizeHandles.h ====
// ---- Stage Manager engine helpers (study, 28 Sep) ----
// ==== SECTION: KeepCovered.h ====
// KeepCovered.h -- Keep Covered Windows in Front (Settings > Windows & Multitasking, 1.8.4.1 item 7, KT 8 Nov ~00:40; off unless switched on; the rule
// and why: common/WindowOrder.h MSBDOrderKeepCovered). Included at the end of StatusBar.x after WindowFront.h, whose raise it follows.
// When a window comes forward, the windows it covers completely go above it, each in its own order:
//  - Aerial, Zetsu, MilkyWay4: right after every raise of ours (DMEngineRaise: a tap or click in a window, its Dock icon, Command-Tab, the Mac
//    Switcher, our menus), and from the tick for the engine's own (a tap on its title bar, Aerial's own touch to front): the window seen in front is
//    not the last one seen and is none of the windows kept above another. The window that came forward stays the active one -- the menu bar's app, the
//    window keys' window -- while only windows it kept are above it, still inside it (MSBDActiveWithKept; DMActiveApp asks DMKeepCoveredActive): the
//    keyboard is that app's, which a touch gave it. A kept window touched, on its title bar too, moved or resized by hand is an ordinary one again.
//  - Stage Manager: from the tick, once its own transition is over (a request asked during one can be undone by it), in one request as Stage Manager
//    asks it (DMSMRequestStageOrderAs): the kept windows newer than the window that came forward. Stage Manager's front window is its newest, and the
//    keyboard goes with it, so there the window kept in front is the active one (the menu bar follows the keyboard).
// Nothing while the Mac Switcher shows its desktops, for minimized or hidden windows, or windows of another desktop or screen.
#include "../common/WindowOrder.h"

static BOOL gDMKeepCoveredBusy = NO;               // (our own raises of the kept windows: no rule asked again from inside)
static __weak UIView *gDMKeptUnder = nil;          // (the window that came forward and kept windows above it: the active one, MSBDActiveWithKept)
static NSHashTable<UIView *> *gDMKeptAbove = nil;  // (the windows it kept above it, weakly)
static __weak UIView *gDMKeepLastTop = nil;        // (the window the tick saw in front last)
// A window as it shows on its screen, for "inside": Aerial 5.x's window inside its stage; every engine's windows are in one window of SpringBoard's
// (Zetsu's are windows of their own: their frames are the screen's).
static CGRect DMKeepCoveredFrame(UIView *s) {
    if (DMIsZetsuWindow(s)) return s.frame;
    return s.superview ? [s.superview convertRect:DMA5WindowFromStage(s.frame) toView:nil] : CGRectNull;
}
static BOOL DMKeepCoveredShows(UIView *s, UIScreen *scr) {
    return s && !s.hidden && s.alpha > 0.05 && !DMStageMinimized(s) && ![objc_getAssociatedObject(s, kStageClosingKey) boolValue] && DMSnapScreenOf(s) == scr;
}
static void DMKeepCoveredForget(void) { gDMKeptUnder = nil; [gDMKeptAbove removeAllObjects]; }
// w came forward (Aerial, Zetsu, MilkyWay4): the windows it covers completely raised above it, in their order; it is the active one while they are.
// (kept out of line, as DMKeepCoveredSMTick: the crash guard's map names them -- tools/crashmap-rules.txt keepCoveredInFront)
__attribute__((noinline)) static void DMKeepCoveredAfterRaise(UIView *w, NSString *why) {
    if (!gKeepCoveredInFront || gDMKeepCoveredBusy || !w || DMSMEngine() || DMActiveEngine() == DMEngineNone || gMSWOpen) return;
    DMKeepCoveredForget();   // (another window came forward: the one before is no longer the active one for its kept windows)
    NSArray<UIView *> *stages = DMAerialStages();   // (back to front, this desktop)
    int n = (int)MIN(stages.count, (NSUInteger)64), at = -1, kept = 0, order[64];
    CGRect frames[64]; bool shown[64];
    UIScreen *scr = DMSnapScreenOf(w);
    for (int i = 0; i < n; i++) {
        frames[i] = DMKeepCoveredFrame(stages[i]);
        shown[i] = DMKeepCoveredShows(stages[i], scr);
        if (stages[i] == w) at = i;
    }
    if (at < 0) return;
    int m = MSBDOrderKeepCovered(frames, shown, n, at, order, &kept);
    if (!kept) return;
    if (!gDMKeptAbove) gDMKeptAbove = [NSHashTable weakObjectsHashTable];
    gDMKeptUnder = w;
    gDMKeepCoveredBusy = YES;
    NSMutableArray *names = [NSMutableArray array];
    BOOL past = NO;
    for (int i = 0; i < m; i++) {
        if (order[i] == at) { past = YES; continue; }
        if (!past) continue;
        UIView *s = stages[order[i]];
        [gDMKeptAbove addObject:s];
        DMEngineRaise(s, @"kept in front of the window that covers it");
        [names addObject:DMStageBundle(s) ?: @"?"];
    }
    gDMKeepCoveredBusy = NO;
    gDMKeepLastTop = DMTopStage();
    DMApplyWindowLevel();
    DM_FEATURE_MARK("keep-covered-windows-in-front");
    DMLog([NSString stringWithFormat:@"[keepcovered] %@: %@ came forward; kept in front of it: %@", why, DMStageBundle(w), [names componentsJoinedByString:@", "]]);
}
// The active window (DMActiveApp, Aerial / Zetsu / MilkyWay4): top, unless only windows kept above the window that came forward are above it -- each
// counted while it is still inside that window, as it shows now (review 1.8.4.1 M1: one dragged out of it is an ordinary window again).
static UIView *DMKeepCoveredActive(UIView *top) {
    UIView *under = gDMKeptUnder;
    if (!gKeepCoveredInFront || !under || !top || top == under || ![gDMKeptAbove containsObject:top]) return top;
    NSArray<UIView *> *stages = DMAerialStages();
    int n = (int)MIN(stages.count, (NSUInteger)64), at = -1;
    bool shown[64], keptAbove[64]; CGRect frames[64];
    UIScreen *scr = DMSnapScreenOf(under);
    for (int i = 0; i < n; i++) {
        shown[i] = DMKeepCoveredShows(stages[i], scr); keptAbove[i] = [gDMKeptAbove containsObject:stages[i]];
        frames[i] = (keptAbove[i] || stages[i] == under) ? DMKeepCoveredFrame(stages[i]) : CGRectNull;   // (only these are looked at)
        if (stages[i] == under) at = i;
    }
    int a = MSBDActiveWithKept(shown, keptAbove, frames, n, at);
    return a >= 0 && a < n ? stages[a] : top;
}
// A window handled by hand (review 1.8.4.1 M1): a touch on its title bar or its lights (TitleBarTap.h: every engine's bar), a move or a resize by hand
// ended (DMTitleRecordHandEnded, DMSnapMoveEnded; Zetsu's own, seen by its watcher). A window kept above another -- v, or the window v is part of -- is
// an ordinary one again, the active one where it is in front, as a tap in it makes it (DMKeepCoveredTouched); a raise its engine then makes comes
// through the tick as the engine's own. The window under it, or any other, handled by hand: nothing here (DMKeepCoveredActive asks the frames).
static void DMKeepCoveredByHand(UIView *v) {
    if (!gKeepCoveredInFront || !gDMKeptAbove.count) return;
    for (; v; v = v.superview) if ([gDMKeptAbove containsObject:v]) { DMKeepCoveredForget(); return; }
}
// A window touched where it is (DMRaiseStageForBundle: in front already): one of the kept windows is the active one now; any other came forward only if
// it was not in front at the last raise or tick (the engine's own raise of it, not yet seen by the tick). One in front since then is the active one as
// the top window, and nothing goes above it: a big window moved or resized over a smaller one on purpose stays over it at the next tap in it (review
// 1.8.4.1 L6: nothing came forward).
static void DMKeepCoveredTouched(UIView *s) {
    if (!gKeepCoveredInFront || !s) return;
    if ([gDMKeptAbove containsObject:s]) { DMKeepCoveredForget(); gDMKeepLastTop = s; return; }
    if (s == gDMKeepLastTop) return;
    DMKeepCoveredAfterRaise(s, @"a tap or click in it");
}
// Off for now, with its row (KT 9 Nov, review 1.8.4.1 M3): Stage Manager gives the keyboard to the newest window, so a click on a big window to type in it
// would send the typing to the small window kept above it, every time. The other engines keep the two apart (DMKeepCoveredActive). Back on once they can be
// kept apart here too.
static const BOOL kDMKeepCoveredOnStageManager = NO;
// ---- Stage Manager: from the tick, the front window's covered windows newer than it, in one request ----
static NSString *gDMSMKeepLastFront = nil;
static NSMutableSet<NSString *> *gDMSMKeptKeys = nil;   // (the windows kept above the front one: the front change they make is ours)
// The switch turned on or off (DMLoadPrefs): nothing is kept from before -- the window that came forward and its kept windows, the window last seen in
// front, Stage Manager's. Turned on again later, the active window was one from back then, and the tick passed over the window in front (review 1.8.4.1
// L5); now the first tick takes the window in front as the one that came forward, as at the first time on.
static void DMKeepCoveredReset(void) {
    DMKeepCoveredForget();
    gDMKeepLastTop = nil;
    gDMSMKeepLastFront = nil;
    [gDMSMKeptKeys removeAllObjects];
}
__attribute__((noinline)) static void DMKeepCoveredSMTick(void) {
    NSString *front = DMSMFrontWindowKey();
    if (!front.length || [front isEqualToString:gDMSMKeepLastFront]) return;
    if (DMSMWorkspaceBusy()) return;   // (its own transition first: asked at the next tick)
    gDMSMKeepLastFront = [front copy];
    if ([gDMSMKeptKeys containsObject:front]) return;   // (our own request made it the front one)
    [gDMSMKeptKeys removeAllObjects];
    id stage = DMSMWorkingStage();
    NSDictionary *map = DMSMStageItemsMap(stage);
    NSDictionary<NSString *, NSValue *> *open = DMSMOpenWindowFrames();
    if (map.count < 2 || open.count < 2) return;
    NSArray *items = [[map allKeys] sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {   // (back to front)
        long long ta = DMSMAttrTimeOr(map[a], 0), tb = DMSMAttrTimeOr(map[b], 0);
        return ta < tb ? NSOrderedAscending : (ta > tb ? NSOrderedDescending : NSOrderedSame);
    }];
    int n = (int)MIN(items.count, (NSUInteger)64), at = -1, kept = 0, order[64];
    CGRect frames[64]; bool shown[64]; long long newest = 0;
    for (int i = 0; i < n; i++) {
        NSString *k = DMSMItemKey(items[i]);
        NSValue *f = k ? open[k] : nil;
        frames[i] = f ? f.CGRectValue : CGRectNull;
        shown[i] = f != nil && !DMSMAttrsFullScreen(map[items[i]]);
        newest = MAX(newest, DMSMAttrTimeOr(map[items[i]], 0));
        if (k && [k isEqualToString:front]) at = i;
    }
    if (at < 0) return;
    int m = MSBDOrderKeepCovered(frames, shown, n, at, order, &kept);
    if (!kept) return;
    NSMutableDictionary *times = [NSMutableDictionary dictionary];
    BOOL past = NO; id last = nil; long long t = newest;
    if (!gDMSMKeptKeys) gDMSMKeptKeys = [NSMutableSet set];
    for (int i = 0; i < m; i++) {
        if (order[i] == at) { past = YES; continue; }
        if (!past) continue;
        times[items[order[i]]] = @(++t); last = items[order[i]];
        NSString *k = DMSMItemKey(items[order[i]]); if (k) [gDMSMKeptKeys addObject:k];
    }
    BOOL ok = last && DMSMRequestStageOrderAs(stage, times, last, NO);
    DMLog([NSString stringWithFormat:@"[keepcovered] %@ came forward: %lu window(s) it covers kept in front of it (%@)", DMSMKeyText(front), (unsigned long)times.count, ok ? @"asked" : @"refused"]);
}
// Every tick (0.2 s) while the switch is on: a window the engine brought forward itself, or Stage Manager's front window changed.
static void DMKeepCoveredTick(void) {
    if (!gKeepCoveredInFront || gMSWOpen) return;
    if (DMSMEngine()) { if (kDMKeepCoveredOnStageManager) DMKeepCoveredSMTick(); return; }
    if (DMActiveEngine() == DMEngineNone) return;
    UIView *top = DMTopStage();
    if (top == gDMKeepLastTop) return;
    gDMKeepLastTop = top;
    if (top && ![gDMKeptAbove containsObject:top]) DMKeepCoveredAfterRaise(top, @"came forward (the engine's own)");
}
// ==== END SECTION: KeepCovered.h ====
// ---- Stage Manager engine helpers (study, 28 Sep) ----

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
MSBD_INTERNAL void MSBDWindowCoreMainHooksInit(void) { %init(MSBDWindowCoreMain); }
MSBD_INTERNAL void MSBDWin_EngineMedusaInit(void) { %init(EngineMedusa); }
MSBD_INTERNAL void MSBDWin_WindowingOffInit(void) { %init(WindowingOff); }
MSBD_INTERNAL void MSBDWin_SceneMonitorGuardInit(void) { %init(SceneMonitorGuard); }
MSBD_INTERNAL void (**MSBDWin_logos_orig_FBScene_updateSettings_withTransitionContext_ref(void))(__unsafe_unretained FBScene *const, SEL, id, id) { return &_logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$; }
MSBD_INTERNAL BOOL MSBDWin_DMA5MaskOld(void) { return DMA5MaskOld(); }
MSBD_INTERNAL NSString *MSBDWin_DMActiveBundleForLights(void) { return DMActiveBundleForLights(); }
MSBD_INTERNAL DMEngine MSBDWin_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL void MSBDWin_DMAerial5SyncState(UIView *stage, CGRect frame) { DMAerial5SyncState(stage, frame); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialAskedPlaceTake(NSString *bundle, CGRect *frame) { return DMAerialAskedPlaceTake(bundle, frame); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialBuildTested(void) { return DMAerialBuildTested(); }
MSBD_INTERNAL void MSBDWin_DMAerialClose(NSString *bundleID) { DMAerialClose(bundleID); }
MSBD_INTERNAL void MSBDWin_DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) { DMAerialGestureAfter(stage, g, wasPan); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialGreenOpensNew(NSString *bundle) { return DMAerialGreenOpensNew(bundle); }
MSBD_INTERNAL void MSBDWin_DMAerialHandStart(UIView *stage, UIGestureRecognizer *g) { DMAerialHandStart(stage, g); }
MSBD_INTERNAL NSString *MSBDWin_DMAerialImageUUID(void) { return DMAerialImageUUID(); }
#if DEBUG
MSBD_INTERNAL UIView *MSBDWin_DMAerialKeyboardHostIn(UIWindow *w) { return DMAerialKeyboardHostIn(w); }
#endif
MSBD_INTERNAL void MSBDWin_DMAerialKeyboardOut(NSString *why) { DMAerialKeyboardOut(why); }
MSBD_INTERNAL void MSBDWin_DMAerialLockedNote(UIView *stage) { DMAerialLockedNote(stage); }
MSBD_INTERNAL void MSBDWin_DMAerialMinimizeBody(UIView *stage) { DMAerialMinimizeBody(stage); }
MSBD_INTERNAL void MSBDWin_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialPanBefore(UIView *stage, UIPanGestureRecognizer *g) { return DMAerialPanBefore(stage, g); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing) { return DMAerialResolveObfuscated(missing); }
MSBD_INTERNAL SEL MSBDWin_DMAerialSel(NSString *name) { return DMAerialSel(name); }
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDWin_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWin_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL SBApplication *MSBDWin_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL UIImage *MSBDWin_DMAppIcon(NSString *bundleID) { return DMAppIcon(bundleID); }
MSBD_INTERNAL int MSBDWin_DMAppPid(NSString *bundleID) { return DMAppPid(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMAppQuitRecently(NSString *b) { return DMAppQuitRecently(b); }
MSBD_INTERNAL int MSBDWin_DMAppSizeOf(NSString *bundle) { return DMAppSizeOf(bundle); }
MSBD_INTERNAL void MSBDWin_DMAppSizesLoad(void) { DMAppSizesLoad(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMAppSizesSkipped(void) { return DMAppSizesSkipped(); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMAppSupportsMultipleScenes(NSString *bundleID) { return DMAppSupportsMultipleScenes(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) { DMApplyHalfQuarterSwap(half, halfSlot, quarter, quarterSlot); }
#endif
MSBD_INTERNAL void MSBDWin_DMAssignDefaultSlots(void) { DMAssignDefaultSlots(); }
MSBD_INTERNAL void MSBDWin_DMAssignTilesKeepingPlaces(NSString *fresh) { DMAssignTilesKeepingPlaces(fresh); }
MSBD_INTERNAL void MSBDWin_DMAttachOutsideTaps(void) { DMAttachOutsideTaps(); }
MSBD_INTERNAL void MSBDWin_DMAttachWindowFocus(UIView *window) { DMAttachWindowFocus(window); }
MSBD_INTERNAL BOOL MSBDWin_DMBehindDockHas(NSString *bundle) { return DMBehindDockHas(bundle); }
MSBD_INTERNAL void MSBDWin_DMBehindDockMoveEnded(UIView *st) { DMBehindDockMoveEnded(st); }
MSBD_INTERNAL void MSBDWin_DMBehindDockPlacedByUs(UIView *v, NSString *why) { DMBehindDockPlacedByUs(v, why); }
MSBD_INTERNAL void MSBDWin_DMBehindDockSet(NSString *bundle, BOOL behind, NSString *why) { DMBehindDockSet(bundle, behind, why); }
MSBD_INTERNAL CGRect MSBDWin_DMBehindDockTurnArea(NSString *bundle, CGRect usable) { return DMBehindDockTurnArea(bundle, usable); }
MSBD_INTERNAL BOOL MSBDWin_DMBoolIvar(id obj, const char *name, BOOL *found) { return DMBoolIvar(obj, name, found); }
MSBD_INTERNAL NSString *MSBDWin_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMCPUSample(double seconds) { DMCPUSample(seconds); }
#endif
MSBD_INTERNAL NSString *MSBDWin_DMCardWindowApp(id container) { return DMCardWindowApp(container); }
MSBD_INTERNAL CGFloat MSBDWin_DMCenterTopFor(CGSize screen) { return DMCenterTopFor(screen); }
MSBD_INTERNAL void MSBDWin_DMCloseMenuIfOrientationStale(void) { DMCloseMenuIfOrientationStale(); }
MSBD_INTERNAL BOOL MSBDWin_DMCloseStockSwitcher(void) { return DMCloseStockSwitcher(); }
MSBD_INTERNAL void MSBDWin_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out) { DMCollectClassNames(v, depth, out); }
MSBD_INTERNAL void MSBDWin_DMCoverSheetPutAway(NSString *bundleID) { DMCoverSheetPutAway(bundleID); }
MSBD_INTERNAL NSArray<NSString *> *MSBDWin_DMDefaultSlotNames(NSUInteger n) { return DMDefaultSlotNames(n); }
MSBD_INTERNAL void MSBDWin_DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) { DMDeliverURLToWindow(bundleID, url, attempt); }
MSBD_INTERNAL void MSBDWin_DMDismissLibraryForWindow(NSString *bundleID) { DMDismissLibraryForWindow(bundleID); }
MSBD_INTERNAL void MSBDWin_DMDismissSpotlightSoon(void) { DMDismissSpotlightSoon(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHideAnyTakenOn(void) { return DMDockAutoHideAnyTakenOn(); }
MSBD_INTERNAL void MSBDWin_DMDockAutoHideDisplaysFollow(int ipadWant, NSString *why) { DMDockAutoHideDisplaysFollow(ipadWant, why); }
MSBD_INTERNAL void MSBDWin_DMDockAutoHideForgetDisplays(void) { DMDockAutoHideForgetDisplays(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHideLive(BOOL *loaded) { return DMDockAutoHideLive(loaded); }
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSMPass(void) { DMDockAutoHideSMPass(); }
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSMTick(BOOL smOn) { DMDockAutoHideSMTick(smOn); }
MSBD_INTERNAL int MSBDWin_DMDockAutoHideStoredOn(void) { return DMDockAutoHideStoredOn(); }
MSBD_INTERNAL void MSBDWin_DMDockAutoHideSyncSM(NSString *why) { DMDockAutoHideSyncSM(why); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHides(void) { return DMDockAutoHides(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesForIdentity(id identity) { return DMDockAutoHidesForIdentity(identity); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesOn(UIScreen *s) { return DMDockAutoHidesOn(s); }
MSBD_INTERNAL BOOL MSBDWin_DMDockAutoHidesOnSize(CGSize size) { return DMDockAutoHidesOnSize(size); }
MSBD_INTERNAL CGFloat MSBDWin_DMDockCenterX(void) { return DMDockCenterX(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockOnScreen(void) { return DMDockOnScreen(); }
MSBD_INTERNAL void MSBDWin_DMDockPositionMoved(NSDictionary<NSString *, NSString *> *layouts) { DMDockPositionMoved(layouts); }
MSBD_INTERNAL int MSBDWin_DMDockPositionRead(void) { return DMDockPositionRead(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockRoomChangedSinceSave(void) { return DMDockRoomChangedSinceSave(); }
MSBD_INTERNAL int MSBDWin_DMDockRoomNow(void) { return DMDockRoomNow(); }
MSBD_INTERNAL int MSBDWin_DMDockRoomSaved(void) { return DMDockRoomSaved(); }
MSBD_INTERNAL CGRect MSBDWin_DMDockSideDesktopOf(CGSize shape, int side) { return DMDockSideDesktopOf(shape, side); }
MSBD_INTERNAL CGRect MSBDWin_DMDockSideKept(CGRect window, unsigned how) { return DMDockSideKept(window, how); }
MSBD_INTERNAL int MSBDWin_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
#if DEBUG
MSBD_INTERNAL double MSBDWin_DMDockSideStripNow(CGSize screen, int side) { return DMDockSideStripNow(screen, side); }
#endif
MSBD_INTERNAL void MSBDWin_DMEnforceStageFrame(UIView *stage, NSString *why) { DMEnforceStageFrame(stage, why); }
MSBD_INTERNAL BOOL MSBDWin_DMEngineBuildTested(NSString *lib) { return DMEngineBuildTested(lib); }
MSBD_INTERNAL void MSBDWin_DMEngineRaise(UIView *stage, NSString *why) { DMEngineRaise(stage, why); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMFakeResize(CGFloat dx, CGFloat dy) { DMFakeResize(dx, dy); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL void MSBDWin_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL CGRect MSBDWin_DMFitInto(CGRect f, CGRect usable) { return DMFitInto(f, usable); }
MSBD_INTERNAL BOOL MSBDWin_DMFitKeepsTile(UIView *s) { return DMFitKeepsTile(s); }
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDWin_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates) { return DMFitLeftAtCloseUp(candidates); }
MSBD_INTERNAL void MSBDWin_DMFitWatchSync(void) { DMFitWatchSync(); }
MSBD_INTERNAL uint64_t MSBDWin_DMFootprintBytes(int pid) { return DMFootprintBytes(pid); }
MSBD_INTERNAL void MSBDWin_DMForceQuit(SBApplication *app) { DMForceQuit(app); }
MSBD_INTERNAL void MSBDWin_DMForceQuitAll(void) { DMForceQuitAll(); }
MSBD_INTERNAL void MSBDWin_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication *MSBDWin_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL id MSBDWin_DMFrontBoardSceneForBundle(NSString *bundleID) { return DMFrontBoardSceneForBundle(bundleID); }
MSBD_INTERNAL void MSBDWin_DMGALightsContainerInert(UIView *c, BOOL inert) { DMGALightsContainerInert(c, inert); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots) { return DMHalfQuarterPlan(halfStage, halfSlot, quarterStages, quarterSlots); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL BOOL MSBDWin_DMHasWindowFor(NSString *bundleID) { return DMHasWindowFor(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeAdaptMinimizes(int *pointer) { return DMHomeAdaptMinimizes(pointer); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookDismissTap(void) { DMHomeAwayHookDismissTap(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayHookKeys(void) { DMHomeAwayHookKeys(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayLift(void) { DMHomeAwayLift(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayPress(BOOL handled, BOOL coveredBefore) { DMHomeAwayPress(handled, coveredBefore); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeAwayPressCovered(void) { return DMHomeAwayPressCovered(); }
MSBD_INTERNAL void MSBDWin_DMHomeAwayScanKeys(void) { DMHomeAwayScanKeys(); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeFromKeys(void) { return DMHomeFromKeys(); }
MSBD_INTERNAL BOOL MSBDWin_DMHomeIsOurs(void) { return DMHomeIsOurs(); }
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontInit(void) { DMIdleWindowFrontInit(); }
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontTick(BOOL windowsOwnBar, NSString *activeBundle) { DMIdleWindowFrontTick(windowsOwnBar, activeBundle); }
MSBD_INTERNAL void MSBDWin_DMInstallDeathLog(void) { DMInstallDeathLog(); }
MSBD_INTERNAL void MSBDWin_DMInvalidateEngineCache(void) { DMInvalidateEngineCache(); }
MSBD_INTERNAL void MSBDWin_DMInvalidateFitCache(void) { DMInvalidateFitCache(); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMIsSceneOfBundle(id s, NSString *bundle) { return DMIsSceneOfBundle(s, bundle); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active) { DMKBGateList(behind, active); }
#endif
MSBD_INTERNAL id MSBDWin_DMKBSceneForApp(NSString *app) { return DMKBSceneForApp(app); }
MSBD_INTERNAL BOOL MSBDWin_DMKBUserFocusRequest(id kfc, id scene, NSString *why) { return DMKBUserFocusRequest(kfc, scene, why); }
MSBD_INTERNAL UIView *MSBDWin_DMKeepCoveredActive(UIView *top) { return DMKeepCoveredActive(top); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredByHand(UIView *v) { DMKeepCoveredByHand(v); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredReset(void) { DMKeepCoveredReset(); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredTick(void) { DMKeepCoveredTick(); }
MSBD_INTERNAL void MSBDWin_DMKeepKeyboardFocusOnWindowAfterTurn(void) { DMKeepKeyboardFocusOnWindowAfterTurn(); }
MSBD_INTERNAL BOOL MSBDWin_DMKeepWindowedApp(id app, NSString *what) { return DMKeepWindowedApp(app, what); }
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusBehindWindows(void) { DMKeyboardFocusBehindWindows(); }
MSBD_INTERNAL id MSBDWin_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL void MSBDWin_DMKeyboardFocusFollowsFrontWindow(void) { DMKeyboardFocusFollowsFrontWindow(); }
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsContainer(UIView *v) { return DMKeyboardHostIsContainer(v); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsWholeScreen(UIView *v) { return DMKeyboardHostIsWholeScreen(v); }
#endif
MSBD_INTERNAL id MSBDWin_DMKeyboardHostOwningScene(UIView *host) { return DMKeyboardHostOwningScene(host); }
MSBD_INTERNAL UIView *MSBDWin_DMKeyboardPresentingHost(void) { return DMKeyboardPresentingHost(); }
MSBD_INTERNAL CGFloat MSBDWin_DMKeyboardQuarterTurn(long appSide, long screenSide) { return DMKeyboardQuarterTurn(appSide, screenSide); }
MSBD_INTERNAL void MSBDWin_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameWindow(NSString *name) { return DMLayoutFrameWindow(name); }
#endif
MSBD_INTERNAL void MSBDWin_DMLayoutNoteHold(CFTimeInterval seconds) { DMLayoutNoteHold(seconds); }
MSBD_INTERNAL BOOL MSBDWin_DMLayoutNotesHeld(void) { return DMLayoutNotesHeld(); }
MSBD_INTERNAL NSString *MSBDWin_DMLibraryShowCall(BOOL up) { return DMLibraryShowCall(up); }
MSBD_INTERNAL void MSBDWin_DMLightAction(NSInteger which) { DMLightAction(which); }
MSBD_INTERNAL UIColor *MSBDWin_DMLightColor(NSInteger i) { return DMLightColor(i); }
MSBD_INTERNAL DMLightGroup *MSBDWin_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
MSBD_INTERNAL void MSBDWin_DMLightGroupsRefresh(void) { DMLightGroupsRefresh(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMLockRead(void) { return DMLockRead(); }
#endif
MSBD_INTERNAL void MSBDWin_DMMWKeepMinSize(UIView *win) { DMMWKeepMinSize(win); }
MSBD_INTERNAL void MSBDWin_DMMWKeepStepRecord(UIView *win) { DMMWKeepStepRecord(win); }
MSBD_INTERNAL id MSBDWin_DMMainSwitcherContent(void) { return DMMainSwitcherContent(); }
MSBD_INTERNAL id MSBDWin_DMMainSwitcherController(void) { return DMMainSwitcherController(); }
MSBD_INTERNAL BOOL MSBDWin_DMMainSwitcherVisible(void) { return DMMainSwitcherVisible(); }
MSBD_INTERNAL UIView *MSBDWin_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL UIView *MSBDWin_DMMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL BOOL MSBDWin_DMMilkyWayInstalled(void) { return DMMilkyWayInstalled(); }
MSBD_INTERNAL void MSBDWin_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL void MSBDWin_DMMinimizeAllForHome(void) { DMMinimizeAllForHome(); }
MSBD_INTERNAL void MSBDWin_DMMinimizeAllWindows(void) { DMMinimizeAllWindows(); }
MSBD_INTERNAL void MSBDWin_DMMinimizeNativeWindowsForHome(void) { DMMinimizeNativeWindowsForHome(); }
#if DEBUG
MSBD_INTERNAL NSUInteger MSBDWin_DMNativeUnpinnedVisibleWindowCount(void) { return DMNativeUnpinnedVisibleWindowCount(); }
MSBD_INTERNAL NSUInteger MSBDWin_DMUnpinnedVisibleWindowCount(void) { return DMUnpinnedVisibleWindowCount(); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMNewOS(void) { return DMNewOS(); }
MSBD_INTERNAL CGRect MSBDWin_DMNewWindowFrame(void) { return DMNewWindowFrame(); }
MSBD_INTERNAL void MSBDWin_DMNoteAppInFront(NSString *bid) { DMNoteAppInFront(bid); }
MSBD_INTERNAL void MSBDWin_DMNoteAppQuitting(NSString *bid) { DMNoteAppQuitting(bid); }
MSBD_INTERNAL void MSBDWin_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL void MSBDWin_DMOpenWindowMenu(UIButton *btn) { DMOpenWindowMenu(btn); }
MSBD_INTERNAL CGRect MSBDWin_DMOpeningWindowFrameFor(NSString *bundle) { return DMOpeningWindowFrameFor(bundle); }
MSBD_INTERNAL NSString *MSBDWin_DMOrientKey(void) { return DMOrientKey(); }
MSBD_INTERNAL NSString *MSBDWin_DMOriginName(id origin) { return DMOriginName(origin); }
MSBD_INTERNAL void MSBDWin_DMOwnHome(void (^home)(void)) { DMOwnHome(home); }
MSBD_INTERNAL int MSBDWin_DMPidForApp(SBApplication *app) { return DMPidForApp(app); }
MSBD_INTERNAL BOOL MSBDWin_DMPinHomeSkipped(void) { return DMPinHomeSkipped(); }
MSBD_INTERNAL BOOL MSBDWin_DMPinKeyKeepsAtHomeOnMain(NSString *pk) { return DMPinKeyKeepsAtHomeOnMain(pk); }
MSBD_INTERNAL NSString *MSBDWin_DMPinStageKeyForBundle(NSString *bundle) { return DMPinStageKeyForBundle(bundle); }
MSBD_INTERNAL void MSBDWin_DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide) { DMPinSyncAerial5Stage(stage, lightsFrame, hide); }
MSBD_INTERNAL void MSBDWin_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { DMPinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
MSBD_INTERNAL void MSBDWin_DMPlaceKeyboardPill(void) { DMPlaceKeyboardPill(); }
MSBD_INTERNAL id MSBDWin_DMPortraitWindowSettings(id scene, id settings) { return DMPortraitWindowSettings(scene, settings); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMPostAppBridgeAction(NSString *bundleID, NSString *action) { DMPostAppBridgeAction(bundleID, action); }
#endif
MSBD_INTERNAL void MSBDWin_DMPrewarmAppsSet(BOOL on) { DMPrewarmAppsSet(on); }
MSBD_INTERNAL void MSBDWin_DMPrewarmBlockOff(NSString *why) { DMPrewarmBlockOff(why); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitAdd(NSString *bundleID) { DMPrewarmQuitAdd(bundleID); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID) { DMPrewarmQuitClear(bundleID); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitLoad(void) { DMPrewarmQuitLoad(); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitPublish(void) { DMPrewarmQuitPublish(); }
MSBD_INTERNAL double MSBDWin_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL void MSBDWin_DMPromptBeforeLaunch(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^launch)(CGRect frame)) { DMPromptBeforeLaunch(newBundle, leftBundle, rightBundle, launch); }
MSBD_INTERNAL void MSBDWin_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle) { DMPromptForSide(stage, newBundle, leftBundle, rightBundle); }
MSBD_INTERNAL void MSBDWin_DMPromptForSideApply(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, void (^apply)(NSString *side)) { DMPromptForSideApply(stage, newBundle, leftBundle, rightBundle, apply); }
MSBD_INTERNAL void MSBDWin_DMPublishWindowSizes(void) { DMPublishWindowSizes(); }
MSBD_INTERNAL void MSBDWin_DMQuitOpenedAgain(NSString *bundleID) { DMQuitOpenedAgain(bundleID); }
MSBD_INTERNAL SBApplication *MSBDWin_DMQuitOrphanAppForPid(int pid) { return DMQuitOrphanAppForPid(pid); }
MSBD_INTERNAL void MSBDWin_DMQuitPurgeFromCmdTab(NSString *bundleID) { DMQuitPurgeFromCmdTab(bundleID); }
MSBD_INTERNAL void MSBDWin_DMRaiseStageForBundle(NSString *bundle) { DMRaiseStageForBundle(bundle); }
MSBD_INTERNAL void MSBDWin_DMRegisterTouchListeners(void) { DMRegisterTouchListeners(); }
MSBD_INTERNAL void MSBDWin_DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) { DMRelayoutForOrientation(oldSize, newSize); }
MSBD_INTERNAL void MSBDWin_DMRememberStageFrame(UIView *stage) { DMRememberStageFrame(stage); }
#if DEBUG
MSBD_INTERNAL CGFloat MSBDWin_DMRemoteKeyboardHeight(void) { return DMRemoteKeyboardHeight(); }
#endif
MSBD_INTERNAL void MSBDWin_DMRepairCollapsedStage(UIView *stage) { DMRepairCollapsedStage(stage); }
MSBD_INTERNAL void MSBDWin_DMResignWindowedKeyboards(NSString *exceptBundle) { DMResignWindowedKeyboards(exceptBundle); }
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColor(BOOL dark) { return DMResizeGripColor(dark); }
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColorFor(NSString *bundleID, BOOL dark) { return DMResizeGripColorFor(bundleID, dark); }
MSBD_INTERNAL void MSBDWin_DMRestoreWindows(int attempt) { DMRestoreWindows(attempt); }
MSBD_INTERNAL void MSBDWin_DMRestyleWindowButtons(AXWindowView *w) { DMRestyleWindowButtons(w); }
MSBD_INTERNAL void MSBDWin_DMRunHeldForBack(void) { DMRunHeldForBack(); }
MSBD_INTERNAL void MSBDWin_DMSMFitLetGo(NSString *key) { DMSMFitLetGo(key); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots) { return DMSMHalfQuarterPlan(halfB, halfSlot, quarterBs, quarterSlots); }
#endif
MSBD_INTERNAL NSString *MSBDWin_DMSMNewestKeyIn(id stage) { return DMSMNewestKeyIn(stage); }
MSBD_INTERNAL UIScreen *MSBDWin_DMSMScreenOfSize(CGSize size) { return DMSMScreenOfSize(size); }
MSBD_INTERNAL NSString *MSBDWin_DMSMWindowKeyOf(NSString *key) { return DMSMWindowKeyOf(key); }
MSBD_INTERNAL void MSBDWin_DMSaveWindowState(void) { DMSaveWindowState(); }
MSBD_INTERNAL CGRect MSBDWin_DMScaleFrame(CGRect f, CGSize from, CGSize to) { return DMScaleFrame(f, from, to); }
MSBD_INTERNAL BOOL MSBDWin_DMSceneAlive(id scene) { return DMSceneAlive(scene); }
MSBD_INTERNAL id MSBDWin_DMSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMSceneFrameIsCanvas(CGRect f) { return DMSceneFrameIsCanvas(f); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o) { return DMSceneHasWindowFrame(scene, has, f, o); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSceneIsStageScene(id scene, NSString *bundle) { return DMSceneIsStageScene(scene, bundle); }
MSBD_INTERNAL long MSBDWin_DMSceneSide(id scene) { return DMSceneSide(scene); }
#if DEBUG
MSBD_INTERNAL unsigned long MSBDWin_DMSceneSupportedOrientations(id scene) { return DMSceneSupportedOrientations(scene); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL UIView *MSBDWin_DMScreenStillCopy(UIView *still, CGRect bounds) { return DMScreenStillCopy(still, bounds); }
MSBD_INTERNAL CGPoint MSBDWin_DMScreenToNative(CGPoint s, long orientation, CGSize native) { return DMScreenToNative(s, orientation, native); }
MSBD_INTERNAL void MSBDWin_DMSendWindowSize(NSString *bundleID, CGSize size) { DMSendWindowSize(bundleID, size); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetFitEnabled(BOOL on) { DMSetFitEnabled(on); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSetSceneFrame(id scene, CGRect frame) { return DMSetSceneFrame(scene, frame); }
MSBD_INTERNAL void MSBDWin_DMSetStageFrameSafe(UIView *stage, CGRect f) { DMSetStageFrameSafe(stage, f); }
MSBD_INTERNAL void MSBDWin_DMSetStageIntent(UIView *stage, CGRect frame) { DMSetStageIntent(stage, frame); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetWindowedLaunch(BOOL on) { DMSetWindowedLaunch(on); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMSettingsForeground(id settings) { return DMSettingsForeground(settings); }
#endif
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMShortSceneID(id scene) { return DMShortSceneID(scene); }
#endif
MSBD_INTERNAL void MSBDWin_DMShowForceQuitList(UIView *host) { DMShowForceQuitList(host); }
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesFollow(void) { DMShowResizeHandlesFollow(); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForSMCard(UIView *card) { return DMShowResizeHandlesForSMCard(card); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForStage(UIView *w) { return DMShowResizeHandlesForStage(w); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesInfo(void) { DMShowResizeHandlesInfo(); }
#endif
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesLoadPref(void) { DMShowResizeHandlesLoadPref(); }
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesSyncSMCards(void) { DMShowResizeHandlesSyncSMCards(); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesTickNeeded(void) { return DMShowResizeHandlesTickNeeded(); }
MSBD_INTERNAL CGRect MSBDWin_DMSlotFrame(NSString *bundleID) { return DMSlotFrame(bundleID); }
MSBD_INTERNAL NSString *MSBDWin_DMSlotNameForFrame(CGRect f) { return DMSlotNameForFrame(f); }
MSBD_INTERNAL void MSBDWin_DMSnapBegin(void) { DMSnapBegin(); }
MSBD_INTERNAL void MSBDWin_DMSnapEnd(void) { DMSnapEnd(); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineFrameFor(UIView *st, CGRect window) { return DMSnapEngineFrameFor(st, window); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how) { return DMSnapEngineWindow(st, window, how); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapFrameFor(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area) { return DMSnapFrameFor(who, window, how, others, n, area); }
MSBD_INTERNAL void MSBDWin_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL void MSBDWin_DMSnapMoveEnded(UIView *st) { DMSnapMoveEnded(st); }
MSBD_INTERNAL BOOL MSBDWin_DMSnapOff(void) { return DMSnapOff(); }
MSBD_INTERNAL UIScreen *MSBDWin_DMSnapScreenOf(UIView *v) { return DMSnapScreenOf(v); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOf(UIView *st) { return DMSnapWindowOf(st); }
MSBD_INTERNAL CGRect MSBDWin_DMSnapWindowOfFrame(UIView *st, CGRect f) { return DMSnapWindowOfFrame(st, f); }
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShownOn(UIWindowScene *scene) { return DMSpotlightShownOn(scene); }
MSBD_INTERNAL void MSBDWin_DMSpreadFitGroup(void) { DMSpreadFitGroup(); }
MSBD_INTERNAL BOOL MSBDWin_DMSpringBoardCrashedSince(time_t since) { return DMSpringBoardCrashedSince(since); }
MSBD_INTERNAL NSString *MSBDWin_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL void MSBDWin_DMStageCoverPrepare(BOOL forEntrance) { DMStageCoverPrepare(forEntrance); }
MSBD_INTERNAL void MSBDWin_DMStageCoverRemove(void) { DMStageCoverRemove(); }
MSBD_INTERNAL UIView *MSBDWin_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL void MSBDWin_DMStagePutBack(UIView *stage, CGRect frame) { DMStagePutBack(stage, frame); }
MSBD_INTERNAL id MSBDWin_DMStageScene(UIView *stage, NSString *bundle) { return DMStageScene(stage, bundle); }
MSBD_INTERNAL void MSBDWin_DMStageSetLayoutNote(UIView *st, id saved) { DMStageSetLayoutNote(st, saved); }
MSBD_INTERNAL BOOL MSBDWin_DMStageTakesPartInFit(UIView *s) { return DMStageTakesPartInFit(s); }
MSBD_INTERNAL void MSBDWin_DMStageTrace(NSString *what, UIView *stage) { DMStageTrace(what, stage); }
MSBD_INTERNAL id MSBDWin_DMStageValue(UIView *stage, NSArray<NSString *> *keys) { return DMStageValue(stage, keys); }
MSBD_INTERNAL void MSBDWin_DMStartSwitcherGCTimer(void) { DMStartSwitcherGCTimer(); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapHalfWithQuarter(void) { DMSwapHalfWithQuarter(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSwapWindows(BOOL horizontal) { DMSwapWindows(horizontal); }
#endif
#if DEBUG
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMSwitcherBundleIDs(id sw) { return DMSwitcherBundleIDs(sw); }
#endif
MSBD_INTERNAL void MSBDWin_DMSwitcherHooksInit(void) { DMSwitcherHooksInit(); }
MSBD_INTERNAL BOOL MSBDWin_DMSwitcherVisible(void) { return DMSwitcherVisible(); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL void MSBDWin_DMSyncMinimizedScenes(void) { DMSyncMinimizedScenes(); }
MSBD_INTERNAL void MSBDWin_DMSyncWindowsForLibrary(void) { DMSyncWindowsForLibrary(); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMTilesText(NSArray<NSString *> *order, NSDictionary<NSString *, NSString *> *slots) { return DMTilesText(order, slots); }
#endif
MSBD_INTERNAL void MSBDWin_DMTitleTapAttach(UIView *bar, int kind) { DMTitleTapAttach(bar, kind); }
MSBD_INTERNAL void MSBDWin_DMTitleTapSettingChanged(void) { DMTitleTapSettingChanged(); }
MSBD_INTERNAL BOOL MSBDWin_DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok) { return DMToggleMainSwitcher18(doIt, source, ok); }
MSBD_INTERNAL UIView *MSBDWin_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView *MSBDWin_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL void MSBDWin_DMTryHookWindowLaunch(int attempt) { DMTryHookWindowLaunch(attempt); }
MSBD_INTERNAL CGRect MSBDWin_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL NSArray *MSBDWin_DMUserRunningApps(void) { return DMUserRunningApps(); }
MSBD_INTERNAL void MSBDWin_DMWakeAllStages(NSString *why) { DMWakeAllStages(why); }
MSBD_INTERNAL long MSBDWin_DMWantedSceneOrientationOf(id scene, long current) { return DMWantedSceneOrientationOf(scene, current); }
MSBD_INTERNAL void MSBDWin_DMWatchFitClosures(void) { DMWatchFitClosures(); }
MSBD_INTERNAL void MSBDWin_DMWatchOrientation(void) { DMWatchOrientation(); }
MSBD_INTERNAL void MSBDWin_DMWatchSwitcher(void) { DMWatchSwitcher(); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameForApp(CGRect f, long o) { return DMWindowFrameForApp(f, o); }
#endif
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMWindowFrameOnScreen(CGRect f, long o) { return DMWindowFrameOnScreen(f, o); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMWindowFrameTurns(id scene, CGRect f, long o) { return DMWindowFrameTurns(scene, f, o); }
#endif
MSBD_INTERNAL void MSBDWin_DMWindowLayout(NSString *name) { DMWindowLayout(name); }
MSBD_INTERNAL UIView *MSBDWin_DMWindowPinActiveStage(UIView *top) { return DMWindowPinActiveStage(top); }
MSBD_INTERNAL void MSBDWin_DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop) { DMWindowPinApplyZetsuLevels(ordered, unpinnedTop); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) { return DMWindowPinBlocksUnpinnedNativePoint(layer, layerPoint); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinHasVisibleStageOnEngine(void) { return DMWindowPinHasVisibleStageOnEngine(); }
MSBD_INTERNAL DMRow *MSBDWin_DMWindowPinMenuRow(NSString *barKey, BOOL otherBar) { return DMWindowPinMenuRow(barKey, otherBar); }
MSBD_INTERNAL void MSBDWin_DMWindowPinOnBundleClosed(NSString *bundle) { DMWindowPinOnBundleClosed(bundle); }
MSBD_INTERNAL void MSBDWin_DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen) { DMWindowPinOnKeyLifecycle(key, closedOrQuit, enteredFullScreen); }
MSBD_INTERNAL void MSBDWin_DMWindowPinSyncNative(void) { DMWindowPinSyncNative(); }
MSBD_INTERNAL void MSBDWin_DMWindowPinTick(void) { DMWindowPinTick(); }
MSBD_INTERNAL CGRect MSBDWin_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen) { return DMWindowSlotInArea(name, u, screen); }
MSBD_INTERNAL NSString *MSBDWin_DMWindowStatePath(void) { return DMWindowStatePath(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowWorkNeeded(void) { return DMWindowWorkNeeded(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowsInFront(void) { return DMWindowsInFront(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }
MSBD_INTERNAL BOOL MSBDWin_DMWorkspaceIdle(void) { return DMWorkspaceIdle(); }
MSBD_INTERNAL __typeof__(gA5EntranceAt) *MSBDWin_gA5EntranceAt_ref(void) { return &gA5EntranceAt; }
MSBD_INTERNAL __typeof__(gA5EntranceBundle) *MSBDWin_gA5EntranceBundle_ref(void) { return &gA5EntranceBundle; }
MSBD_INTERNAL __typeof__(gA5EntranceFrame) *MSBDWin_gA5EntranceFrame_ref(void) { return &gA5EntranceFrame; }
MSBD_INTERNAL __typeof__(gA5PrefsState) *MSBDWin_gA5PrefsState_ref(void) { return &gA5PrefsState; }
MSBD_INTERNAL __typeof__(gA5ProvisionalLast) *MSBDWin_gA5ProvisionalLast_ref(void) { return &gA5ProvisionalLast; }
MSBD_INTERNAL __typeof__(gAccessibilitySceneFrame) *MSBDWin_gAccessibilitySceneFrame_ref(void) { return &gAccessibilitySceneFrame; }
MSBD_INTERNAL __typeof__(gAerialFlavor) *MSBDWin_gAerialFlavor_ref(void) { return &gAerialFlavor; }
MSBD_INTERNAL __typeof__(gAerialGuardWaiting) *MSBDWin_gAerialGuardWaiting_ref(void) { return &gAerialGuardWaiting; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAerialMinimizeTakesTransform) *MSBDWin_gAerialMinimizeTakesTransform_ref(void) { return &gAerialMinimizeTakesTransform; }
#endif
MSBD_INTERNAL __typeof__(gAerialSelMap) *MSBDWin_gAerialSelMap_ref(void) { return &gAerialSelMap; }
MSBD_INTERNAL __typeof__(gAirPodsMenuOn) *MSBDWin_gAirPodsMenuOn_ref(void) { return &gAirPodsMenuOn; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizeForgotten) *MSBDWin_gAppSizeForgotten_ref(void) { return &gAppSizeForgotten; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizes) *MSBDWin_gAppSizes_ref(void) { return &gAppSizes; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gAppSizesRead) *MSBDWin_gAppSizesRead_ref(void) { return &gAppSizesRead; }
#endif
MSBD_INTERNAL __typeof__(gAppsEndedByQuit) *MSBDWin_gAppsEndedByQuit_ref(void) { return &gAppsEndedByQuit; }
MSBD_INTERNAL __typeof__(gAppsEndedInCrash) *MSBDWin_gAppsEndedInCrash_ref(void) { return &gAppsEndedInCrash; }
MSBD_INTERNAL __typeof__(gAppsInFrontSinceStart) *MSBDWin_gAppsInFrontSinceStart_ref(void) { return &gAppsInFrontSinceStart; }
MSBD_INTERNAL __typeof__(gAppsQuitting) *MSBDWin_gAppsQuitting_ref(void) { return &gAppsQuitting; }
MSBD_INTERNAL __typeof__(gBattMenuOn) *MSBDWin_gBattMenuOn_ref(void) { return &gBattMenuOn; }
MSBD_INTERNAL __typeof__(gCCScale) *MSBDWin_gCCScale_ref(void) { return &gCCScale; }
MSBD_INTERNAL __typeof__(gCoverSnap) *MSBDWin_gCoverSnap_ref(void) { return &gCoverSnap; }
MSBD_INTERNAL __typeof__(gDMDockAutoHideTaken) *MSBDWin_gDMDockAutoHideTaken_ref(void) { return &gDMDockAutoHideTaken; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIconsUpdatedCalls) *MSBDWin_gDMIconsUpdatedCalls_ref(void) { return &gDMIconsUpdatedCalls; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIconsUpdatedLayouts) *MSBDWin_gDMIconsUpdatedLayouts_ref(void) { return &gDMIconsUpdatedLayouts; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIdleWindowFront) *MSBDWin_gDMIdleWindowFront_ref(void) { return &gDMIdleWindowFront; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gDMIdleWindowHooked) *MSBDWin_gDMIdleWindowHooked_ref(void) { return &gDMIdleWindowHooked; }
#endif
MSBD_INTERNAL __typeof__(gDMShowHandlesSMCardFn) *MSBDWin_gDMShowHandlesSMCardFn_ref(void) { return &gDMShowHandlesSMCardFn; }
MSBD_INTERNAL __typeof__(gDMSnapDepth) *MSBDWin_gDMSnapDepth_ref(void) { return &gDMSnapDepth; }
MSBD_INTERNAL __typeof__(gDMSnapSMShown) *MSBDWin_gDMSnapSMShown_ref(void) { return &gDMSnapSMShown; }
MSBD_INTERNAL __typeof__(gDMSnapSMShownKnown) *MSBDWin_gDMSnapSMShownKnown_ref(void) { return &gDMSnapSMShownKnown; }
MSBD_INTERNAL __typeof__(gDMWatcherStarted) *MSBDWin_gDMWatcherStarted_ref(void) { return &gDMWatcherStarted; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDrawnWatches) *MSBDWin_gDrawnWatches_ref(void) { return &gDrawnWatches; }
#endif
MSBD_INTERNAL __typeof__(gEnginePref) *MSBDWin_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL __typeof__(gFitGroup) *MSBDWin_gFitGroup_ref(void) { return &gFitGroup; }
MSBD_INTERNAL __typeof__(gFitSlots) *MSBDWin_gFitSlots_ref(void) { return &gFitSlots; }
MSBD_INTERNAL __typeof__(gFreeWindows) *MSBDWin_gFreeWindows_ref(void) { return &gFreeWindows; }
MSBD_INTERNAL __typeof__(gFullFrameGuardBundle) *MSBDWin_gFullFrameGuardBundle_ref(void) { return &gFullFrameGuardBundle; }
MSBD_INTERNAL __typeof__(gFullFrameGuardUntil) *MSBDWin_gFullFrameGuardUntil_ref(void) { return &gFullFrameGuardUntil; }
MSBD_INTERNAL __typeof__(gGALightsInert) *MSBDWin_gGALightsInert_ref(void) { return &gGALightsInert; }
MSBD_INTERNAL __typeof__(gGoingFullBundle) *MSBDWin_gGoingFullBundle_ref(void) { return &gGoingFullBundle; }
MSBD_INTERNAL __typeof__(gGoingFullUntil) *MSBDWin_gGoingFullUntil_ref(void) { return &gGoingFullUntil; }
MSBD_INTERNAL __typeof__(gHomeAdapt) *MSBDWin_gHomeAdapt_ref(void) { return &gHomeAdapt; }
MSBD_INTERNAL __typeof__(gHomeMinimizes) *MSBDWin_gHomeMinimizes_ref(void) { return &gHomeMinimizes; }
#if DEBUG
MSBD_INTERNAL __typeof__(gKBArbiter) *MSBDWin_gKBArbiter_ref(void) { return &gKBArbiter; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBBehind) *MSBDWin_gKBBehind_ref(void) { return &gKBBehind; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBGateLock) *MSBDWin_gKBGateLock_ref(void) { return &gKBGateLock; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKBHeldBack) *MSBDWin_gKBHeldBack_ref(void) { return &gKBHeldBack; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gKbLogAgain) *MSBDWin_gKbLogAgain_ref(void) { return &gKbLogAgain; }
#endif
MSBD_INTERNAL __typeof__(gKeepCoveredInFront) *MSBDWin_gKeepCoveredInFront_ref(void) { return &gKeepCoveredInFront; }
MSBD_INTERNAL __typeof__(gKeepFgFlood) *MSBDWin_gKeepFgFlood_ref(void) { return &gKeepFgFlood; }
#if DEBUG
MSBD_INTERNAL __typeof__(gLastWindowState) *MSBDWin_gLastWindowState_ref(void) { return &gLastWindowState; }
#endif
MSBD_INTERNAL __typeof__(gLibraryTransitionHooked) *MSBDWin_gLibraryTransitionHooked_ref(void) { return &gLibraryTransitionHooked; }
MSBD_INTERNAL __typeof__(gLightGroups) *MSBDWin_gLightGroups_ref(void) { return &gLightGroups; }
MSBD_INTERNAL __typeof__(gLightMagnify) *MSBDWin_gLightMagnify_ref(void) { return &gLightMagnify; }
MSBD_INTERNAL __typeof__(gLockingUntil) *MSBDWin_gLockingUntil_ref(void) { return &gLockingUntil; }
MSBD_INTERNAL __typeof__(gMinimizedOnlyApps) *MSBDWin_gMinimizedOnlyApps_ref(void) { return &gMinimizedOnlyApps; }
MSBD_INTERNAL __typeof__(gMinimizedOnlyLock) *MSBDWin_gMinimizedOnlyLock_ref(void) { return &gMinimizedOnlyLock; }
MSBD_INTERNAL __typeof__(gMoveKeepsOrder) *MSBDWin_gMoveKeepsOrder_ref(void) { return &gMoveKeepsOrder; }
MSBD_INTERNAL __typeof__(gMuteIconShown) *MSBDWin_gMuteIconShown_ref(void) { return &gMuteIconShown; }
MSBD_INTERNAL __typeof__(gNewWindowsFill) *MSBDWin_gNewWindowsFill_ref(void) { return &gNewWindowsFill; }
MSBD_INTERNAL __typeof__(gPendingFrontBundle) *MSBDWin_gPendingFrontBundle_ref(void) { return &gPendingFrontBundle; }
MSBD_INTERNAL __typeof__(gPendingFrontUntil) *MSBDWin_gPendingFrontUntil_ref(void) { return &gPendingFrontUntil; }
MSBD_INTERNAL __typeof__(gPreferRememberedFrame) *MSBDWin_gPreferRememberedFrame_ref(void) { return &gPreferRememberedFrame; }
#if DEBUG
MSBD_INTERNAL __typeof__(gPretendNoHardwareKeyboard) *MSBDWin_gPretendNoHardwareKeyboard_ref(void) { return &gPretendNoHardwareKeyboard; }
#endif
MSBD_INTERNAL __typeof__(gPrewarmQuitSet) *MSBDWin_gPrewarmQuitSet_ref(void) { return &gPrewarmQuitSet; }
MSBD_INTERNAL __typeof__(gRestoringWindows) *MSBDWin_gRestoringWindows_ref(void) { return &gRestoringWindows; }
MSBD_INTERNAL __typeof__(gRingerMuted) *MSBDWin_gRingerMuted_ref(void) { return &gRingerMuted; }
MSBD_INTERNAL __typeof__(gSMAppleHandles) *MSBDWin_gSMAppleHandles_ref(void) { return &gSMAppleHandles; }
MSBD_INTERNAL __typeof__(gSMStripSwipe) *MSBDWin_gSMStripSwipe_ref(void) { return &gSMStripSwipe; }
MSBD_INTERNAL __typeof__(gSSHActive) *MSBDWin_gSSHActive_ref(void) { return &gSSHActive; }
MSBD_INTERNAL __typeof__(gSaneSceneFrames) *MSBDWin_gSaneSceneFrames_ref(void) { return &gSaneSceneFrames; }
MSBD_INTERNAL __typeof__(gSceneByID) *MSBDWin_gSceneByID_ref(void) { return &gSceneByID; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSceneCreateLogs) *MSBDWin_gSceneCreateLogs_ref(void) { return &gSceneCreateLogs; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gSceneStackLogs) *MSBDWin_gSceneStackLogs_ref(void) { return &gSceneStackLogs; }
#endif
MSBD_INTERNAL __typeof__(gSceneUpdateTime) *MSBDWin_gSceneUpdateTime_ref(void) { return &gSceneUpdateTime; }
MSBD_INTERNAL __typeof__(gShowMuteIcon) *MSBDWin_gShowMuteIcon_ref(void) { return &gShowMuteIcon; }
MSBD_INTERNAL __typeof__(gSnapWindows) *MSBDWin_gSnapWindows_ref(void) { return &gSnapWindows; }
MSBD_INTERNAL __typeof__(gStageCover) *MSBDWin_gStageCover_ref(void) { return &gStageCover; }
MSBD_INTERNAL __typeof__(gStatusIconsLeft) *MSBDWin_gStatusIconsLeft_ref(void) { return &gStatusIconsLeft; }
MSBD_INTERNAL __typeof__(gStatusTextColor) *MSBDWin_gStatusTextColor_ref(void) { return &gStatusTextColor; }
MSBD_INTERNAL __typeof__(gStyleMilkyWay) *MSBDWin_gStyleMilkyWay_ref(void) { return &gStyleMilkyWay; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSwitcherStackLogs) *MSBDWin_gSwitcherStackLogs_ref(void) { return &gSwitcherStackLogs; }
#endif
MSBD_INTERNAL __typeof__(gTidyKeyboardPill) *MSBDWin_gTidyKeyboardPill_ref(void) { return &gTidyKeyboardPill; }
MSBD_INTERNAL __typeof__(gTintGrips) *MSBDWin_gTintGrips_ref(void) { return &gTintGrips; }
MSBD_INTERNAL __typeof__(gTitleDoubleTap) *MSBDWin_gTitleDoubleTap_ref(void) { return &gTitleDoubleTap; }
MSBD_INTERNAL __typeof__(gVPNActive) *MSBDWin_gVPNActive_ref(void) { return &gVPNActive; }
MSBD_INTERNAL __typeof__(gVPNAppBundleID) *MSBDWin_gVPNAppBundleID_ref(void) { return &gVPNAppBundleID; }
MSBD_INTERNAL __typeof__(gVPNAppName) *MSBDWin_gVPNAppName_ref(void) { return &gVPNAppName; }
MSBD_INTERNAL __typeof__(gVPNConfigName) *MSBDWin_gVPNConfigName_ref(void) { return &gVPNConfigName; }
#if DEBUG
MSBD_INTERNAL __typeof__(gVPNFakeProvider) *MSBDWin_gVPNFakeProvider_ref(void) { return &gVPNFakeProvider; }
#endif
MSBD_INTERNAL __typeof__(gVPNManager) *MSBDWin_gVPNManager_ref(void) { return &gVPNManager; }
MSBD_INTERNAL __typeof__(gVeilColor) *MSBDWin_gVeilColor_ref(void) { return &gVeilColor; }
MSBD_INTERNAL __typeof__(gVeilColorTime) *MSBDWin_gVeilColorTime_ref(void) { return &gVeilColorTime; }
MSBD_INTERNAL __typeof__(gVeilSnap) *MSBDWin_gVeilSnap_ref(void) { return &gVeilSnap; }
MSBD_INTERNAL __typeof__(gWiFiMenuOn) *MSBDWin_gWiFiMenuOn_ref(void) { return &gWiFiMenuOn; }
MSBD_INTERNAL __typeof__(gWindowKeysOn) *MSBDWin_gWindowKeysOn_ref(void) { return &gWindowKeysOn; }
MSBD_INTERNAL __typeof__(gWindowSaveOn) *MSBDWin_gWindowSaveOn_ref(void) { return &gWindowSaveOn; }
MSBD_INTERNAL __typeof__(gWindowSizeChoice) *MSBDWin_gWindowSizeChoice_ref(void) { return &gWindowSizeChoice; }
MSBD_INTERNAL __typeof__(gWindowsUnderCover) *MSBDWin_gWindowsUnderCover_ref(void) { return &gWindowsUnderCover; }
MSBD_INTERNAL __typeof__(kAerialHandStartKey) *MSBDWin_kAerialHandStartKey_ref(void) { return &kAerialHandStartKey; }
MSBD_INTERNAL __typeof__(kAirPodsButtonKey) *MSBDWin_kAirPodsButtonKey_ref(void) { return &kAirPodsButtonKey; }
MSBD_INTERNAL __typeof__(kAirPodsIconKey) *MSBDWin_kAirPodsIconKey_ref(void) { return &kAirPodsIconKey; }
MSBD_INTERNAL __typeof__(kBattButtonKey) *MSBDWin_kBattButtonKey_ref(void) { return &kBattButtonKey; }
MSBD_INTERNAL __typeof__(kCCButtonKey) *MSBDWin_kCCButtonKey_ref(void) { return &kCCButtonKey; }
MSBD_INTERNAL __typeof__(kCCIconKey) *MSBDWin_kCCIconKey_ref(void) { return &kCCIconKey; }
MSBD_INTERNAL __typeof__(kCCPillKey) *MSBDWin_kCCPillKey_ref(void) { return &kCCPillKey; }
MSBD_INTERNAL __typeof__(kIconsBornKey) *MSBDWin_kIconsBornKey_ref(void) { return &kIconsBornKey; }
MSBD_INTERNAL __typeof__(kIconsRecheckKey) *MSBDWin_kIconsRecheckKey_ref(void) { return &kIconsRecheckKey; }
MSBD_INTERNAL __typeof__(kIconsSlowLookKey) *MSBDWin_kIconsSlowLookKey_ref(void) { return &kIconsSlowLookKey; }
MSBD_INTERNAL __typeof__(kIconsStartKey) *MSBDWin_kIconsStartKey_ref(void) { return &kIconsStartKey; }
MSBD_INTERNAL __typeof__(kLightGroupKey) *MSBDWin_kLightGroupKey_ref(void) { return &kLightGroupKey; }
MSBD_INTERNAL __typeof__(kMWDragStartSizeKey) *MSBDWin_kMWDragStartSizeKey_ref(void) { return &kMWDragStartSizeKey; }
MSBD_INTERNAL __typeof__(kMWDragTopLeftKey) *MSBDWin_kMWDragTopLeftKey_ref(void) { return &kMWDragTopLeftKey; }
MSBD_INTERNAL __typeof__(kMWGripKey) *MSBDWin_kMWGripKey_ref(void) { return &kMWGripKey; }
MSBD_INTERNAL __typeof__(kMWMinToldKey) *MSBDWin_kMWMinToldKey_ref(void) { return &kMWMinToldKey; }
MSBD_INTERNAL __typeof__(kMuteIconKey) *MSBDWin_kMuteIconKey_ref(void) { return &kMuteIconKey; }
MSBD_INTERNAL __typeof__(kSSHButtonKey) *MSBDWin_kSSHButtonKey_ref(void) { return &kSSHButtonKey; }
MSBD_INTERNAL __typeof__(kSSHIconKey) *MSBDWin_kSSHIconKey_ref(void) { return &kSSHIconKey; }
MSBD_INTERNAL __typeof__(kStageByOrientKey) *MSBDWin_kStageByOrientKey_ref(void) { return &kStageByOrientKey; }
MSBD_INTERNAL __typeof__(kStageFitAloneKey) *MSBDWin_kStageFitAloneKey_ref(void) { return &kStageFitAloneKey; }
MSBD_INTERNAL __typeof__(kStageGestureKey) *MSBDWin_kStageGestureKey_ref(void) { return &kStageGestureKey; }
MSBD_INTERNAL __typeof__(kStageIntentSizeKey) *MSBDWin_kStageIntentSizeKey_ref(void) { return &kStageIntentSizeKey; }
#if DEBUG
MSBD_INTERNAL __typeof__(kStageLayoutNameKey) *MSBDWin_kStageLayoutNameKey_ref(void) { return &kStageLayoutNameKey; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(kStageSceneKey) *MSBDWin_kStageSceneKey_ref(void) { return &kStageSceneKey; }
#endif
MSBD_INTERNAL __typeof__(kStageTurnPlacedKey) *MSBDWin_kStageTurnPlacedKey_ref(void) { return &kStageTurnPlacedKey; }
MSBD_INTERNAL __typeof__(kVPNButtonKey) *MSBDWin_kVPNButtonKey_ref(void) { return &kVPNButtonKey; }
MSBD_INTERNAL __typeof__(kVPNIconKey) *MSBDWin_kVPNIconKey_ref(void) { return &kVPNIconKey; }
MSBD_INTERNAL __typeof__(kWiFiButtonKey) *MSBDWin_kWiFiButtonKey_ref(void) { return &kWiFiButtonKey; }
MSBD_INTERNAL __typeof__(kWiFiIconKey) *MSBDWin_kWiFiIconKey_ref(void) { return &kWiFiIconKey; }
