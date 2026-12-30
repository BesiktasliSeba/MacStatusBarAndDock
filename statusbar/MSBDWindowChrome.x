// MSBDWindowChrome.x -- the window core module (M07), one of its unit files: the title bar and the traffic lights, and a window to the front: the
// lights and their magnifier, the full-screen dots, the resize grip and handles, title bar taps, Window Pin, a click or tap to the front, Keep
// Covered Windows in Front, the Window menu. Moved out of MSBDWindowCore.x unchanged after 1.8.9.8 (behaviour as in 1.8.9.8); what the module's files
// share is in MSBDWindowCoreInternal.h.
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
// (1.8.9.9 split) kept out of line, as in the one-file build where more than one function called them: alone in this file the
// compiler would build them into their caller, and a crash in their code would then turn off the caller's switch (tools/crashmap-rules.txt)
static BOOL DMSMKeyCovers(NSString *key, NSString *window) __attribute__((noinline));   // (statusbar/SMWindowKey.h; alone here in DMTitleTapSMWindow)
static BOOL DMSMKeyIsApp(NSString *key) __attribute__((noinline));   // (statusbar/SMWindowKey.h; alone here in DMPinKeyKeepsAtHomeOnMain)
static BOOL DMSMKeySetRemove(NSMutableSet<NSString *> *set, NSString *key) __attribute__((noinline));   // (statusbar/SMWindowKey.h; alone here in DMTitleTapSMWindow)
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
#import "MSBDTilePlace.h"
#import "MSBDGenie.h"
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
#import "../common/IconThemeIDs.h"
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
#import "MSBDWindowCoreInternal.h"
// (forward declarations StatusBar.x had for the code below)
#if DEBUG
static void DMPostAppBridgeAction(NSString *bundleID, NSString *action);   // defined below
#endif
MSBD_WINDOW_CORE_SHARED void DMWindowPinOnBundleClosed(NSString *bundle);
static void DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen);
static BOOL DMWindowPinHasVisibleStageOnEngine(void);
static void DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop);
static UIView *DMWindowPinActiveStage(UIView *top);
static void DMWindowPinNoteStageRaised(UIView *stage);
static NSString *DMPinStageKeyForBundle(NSString *bundle);
MSBD_WINDOW_CORE_SHARED BOOL DMPinKeepsAtHome(id win);
static void DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide);
static void DMWindowPinTick(void);
static void DMSendWindowSize(NSString *bundleID, CGSize size);
static void DMEngineRaise(UIView *stage, NSString *why);   // (WindowFront.h: a window to the front, reliably -- 1.8.4.1 item 6)
static void DMResignWindowedKeyboards(NSString *exceptBundle);
static UIView *DMMakeResizeGrip(void);
static UIColor *DMResizeGripColor(BOOL dark);
static UIColor *DMResizeGripColorFor(NSString *bundleID, BOOL dark);
static void DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook);
static void DMWindowPinSyncNative(void);
static DMRow *DMWindowPinMenuRow(NSString *barKey, BOOL otherBar);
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
    dot.layer.allowsEdgeAntialiasing = YES;   // (grown by the pointer or on a small card its edges fall between pixels: without this the circle is cut flat there)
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
// ---- a light's symbol, sharp at the size it is shown at (KT 22 Dec) ----
// A symbol is a finished picture: a light grown by its transform only stretched the 7 pt one. So a grown light gets the same symbol drawn with the
// pixels it needs (kMSBDLightPtrSwell more), shown at the same size in the light; at rest its own picture comes back. The big lights of the pill
// (openAt:, latchStart:) get theirs drawn into exactly their box.
#include "../common/LightMagnify.h"   // (kMSBDLightPtrSwell: how much a light grows under the pointer)
static UIImage *DMLightSymbolInto(UIImage *sym, CGSize box, CGFloat pt, CGFloat scale) {   // sym drawn from pt points, as large as fits the box, in its middle
    UIImage *big = sym ? [sym imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightHeavy]] : nil;
    if (!big || !(big.size.width > 0) || !(big.size.height > 0) || !(box.width > 0) || !(box.height > 0) || !(scale > 0)) return nil;
    CGFloat k = MIN(box.width / big.size.width, box.height / big.size.height);
    CGRect r = CGRectMake((box.width - big.size.width * k) / 2.0, (box.height - big.size.height * k) / 2.0, big.size.width * k, big.size.height * k);
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
    f.scale = scale; f.opaque = NO;
    UIImage *out = [[[UIGraphicsImageRenderer alloc] initWithSize:box format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [big drawInRect:r]; }];
    return [out imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
static const void *kLightSharpKey = &kLightSharpKey;   // (on a symbol's view: its own picture and the one for the grown light, made once)
static UIImage *DMLightOwnSymbol(UIImageView *g) {
    NSArray<UIImage *> *pair = objc_getAssociatedObject(g, kLightSharpKey);
    return pair.count == 2 && g.image == pair[1] ? pair[0] : g.image;
}
static void DMLightSymbolSharp(UIView *dot, BOOL grown) {
    for (UIImageView *g in dot.subviews) {
        if (![g isKindOfClass:[UIImageView class]]) continue;
        UIImage *own = DMLightOwnSymbol(g);
        if (!grown || !own) { if (g.image != own) g.image = own; continue; }
        if (g.image != own) continue;   // (the sharp one is there)
        NSArray<UIImage *> *pair = objc_getAssociatedObject(g, kLightSharpKey);
        if (pair.count != 2 || pair[0] != own) {
            CGFloat more = 1.0 + kMSBDLightPtrSwell, s = dot.window.screen.scale ?: [UIScreen mainScreen].scale;
            UIImage *sharp = DMLightSymbolInto(own, own.size, 7.0 * dot.bounds.size.width / kLightDot * more, s * more);
            if (!sharp) continue;
            pair = @[own, sharp];
            objc_setAssociatedObject(g, kLightSharpKey, pair, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        g.image = pair[1];
    }
}
// ---- one behaviour for every set of traffic lights (28 Sep, from Stage Manager / macOS) -------------------------------------------------
// Colored on the active app's window, grey on the others; the symbols (x, -, arrows) only while a finger is down on a light or a pointer is over the
// three. A group is refreshed when the active app changes (DMLightGroupsRefresh, from the tick's front-app check) and when it is lit or unlit --
// never per frame. The status bar's lights (no app of their own) are always the active app's.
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
#if MSBD_EXT15
static char kExt15LightActiveKey;   // (on a DMLightGroup of the iPadOS 15 TV desktop: a block, is its window the TV's active one -- MSBExt15LightsFollow)
#endif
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
#if MSBD_EXT15
    { BOOL (^tv)(void) = objc_getAssociatedObject(self, &kExt15LightActiveKey); if (tv) active = tv(); }   // (a window on the TV: the TV's own active window)
#endif
    double fade = MSBDLightGlyphFade(_glyphSeen, _glyphLit, self.lit);
    _glyphSeen = YES; _glyphLit = self.lit;
    for (UIView *dot in self.dots) {
        if ([objc_getAssociatedObject(dot, kLightDisabledKey) boolValue]) continue;
        dot.backgroundColor = active || self.lit ? DMLightColor(dot.tag - 300) : DMLightOffColor();
#if MSBD_FEEL_FB11_SHIPPED
        for (UIView *g in dot.subviews) { if ([g isKindOfClass:[UIImageView class]]) DMLightGlyphTo(g, self.lit, fade); else if (g.tag == kMSBDLightEditedTag) DMLightGlyphTo(g, !self.lit, fade); }   // (the dot of unsaved changes makes room for the x)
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
static UIView *DMKeepCoveredActive(UIView *top);   // (KeepCovered.h, at the end: the active window while windows it covers are kept above it)
static void DMKeepCoveredTouched(UIView *s);   // (... a window touched where it is)
static void DMKeepCoveredTick(void);   // (... every tick while the switch is on)
MSBD_WINDOW_CORE_SHARED void DMKeepCoveredByHand(UIView *v);   // (... a window handled by hand: its title bar touched, a move or a resize by hand ended)
static void DMKeepCoveredReset(void);   // (... the switch turned on or off: nothing kept from before)
static void DMTitleTapAttach(UIView *bar, int kind);   // (TitleBarTap.h, at the end: our double tap on a title bar, once)
static void DMTitleTapSettingChanged(void);   // (TitleBarTap.h: the setting changed -- the engines' own bar double taps off or back on with it)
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
#include "../common/LightLatch.h"   // (348: a tap or a hold leaves the lights big -- the section "LightLatch.h" below this one)
static void DMLightMagnifyWatchTouches(void);   // (below: SpringBoard's touches noted from the first hover over a set of lights, 1.8.8)
static double gLightPtrTouchAt = 0;   // (... the last one: a hover's cancel right after a touch is the touch's, never held)
static BOOL gLightPtrTouchesNoted = NO;   // (... and they are: the hook is in -- without it a hold could not end at a touch, and none is made)
static unsigned long long DMLightPtrFadeState(void);   // (below: pointeruid's word on the pointer's fade, common/PointerFade.h -- a hold ends at it, D48)
static void DMLightMagnifyWatchFade(void);   // (below: ... watched from the first hold)

static BOOL gLightMagnify = YES;   // (Magnify Traffic Lights, key magnifyTrafficLights: on unless switched off -- DMLoadPrefs)
static BOOL gLightTapStays = YES;   // (Tap to Enlarge, key tapEnlargesTrafficLights: on unless switched off; only with Magnify Traffic Lights -- DMLoadPrefs)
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
#if MSBD_EXT15
@property (nonatomic) BOOL tvOver;                // the iPadOS 15 TV desktop's cursor is over the lights: -tvCursorOver:at:
#endif
@end
// the hold (348, common/LightLatch.h): its state and what a latched set keeps -- the section "LightLatch.h" below this one
@interface DMLightMagnifier () {
    MSBDLightLatch _ll;
}
@property (nonatomic, strong) UILongPressGestureRecognizer *latchPress;   // the hold's press: a pointer's click, or a finger with Magnify off
@property (nonatomic) NSInteger pressFirst;          // the light the pill's press stood on first (openAt: its place in the pill)
@property (nonatomic) unsigned latchGen;            // each latch's own chain of looks
@property (nonatomic) CGRect latchPlace;            // the lights' place in the screen's fixed space at the latch ...
@property (nonatomic) long latchOri;                // ... the interface orientation then
@property (nonatomic, copy) NSString *latchFront;   // ... the app in front then (a set with no app of its own: the menu bar's)
@property (nonatomic) BOOL latchActive;             // the set's own app in front at the last look
@property (nonatomic) BOOL latchHovering;           // the pointer over the latched pill now
@property (nonatomic) BOOL latchPressPointer;       // the hold's press is the pointer's (else a finger's)
@property (nonatomic, strong) UILongPressGestureRecognizer *latchTap;     // the latched pill's own press and hover: on the lights' window while latched
@property (nonatomic, strong) UIHoverGestureRecognizer *latchHover;
@end
#define kDMLightPickQuiet (-2)   // (closeRunning: the pill closes, nothing acts and nothing is logged there: a latch's end logs its own why)
@interface DMLightMagnifier (Latch)
- (BOOL)latchEnabled;
- (BOOL)latchShouldReceive:(UIGestureRecognizer *)g touch:(UITouch *)touch;
- (BOOL)latchOnPill:(UITouch *)touch;
- (BOOL)latchTakesHover:(UIHoverGestureRecognizer *)g over:(BOOL)over at:(CGPoint)p;
- (void)latchHeld:(UILongPressGestureRecognizer *)g;
- (void)latchDropFor:(NSString *)why;
- (void)latchStart:(NSString *)how;
- (void)latchEnd:(NSString *)why now:(BOOL)now pick:(NSInteger)pick;
- (void)latchFadeNote;
- (void)latchTouch:(UITouch *)t;
- (void)latchTakeDown;
@end
// The latched pill's space: laid over the lights' container in their window, it takes the touches on the pill while latched (only there).
@interface DMLightPillSpace : UIView
@property (nonatomic, weak) DMLightMagnifier *owner;
@end
static BOOL gLightLatchLive = NO;   // a set is latched: the sendEvent: pass-through's gate, a plain load
static __weak DMLightMagnifier *gLightLatchSet;   // ... that set (one at a time)
static void DMLightLatchTouchNote(UIEvent *event);   // (the section "LightLatch.h": a touch elsewhere puts it back)
static __weak DMLightMagnifier *gLightPtrHolder;   // the set whose hover is held (one pointer: one at a time)
static BOOL gLightPtrLive = NO;   // a set has something of the pointer's on it (MSBDLightPtrWantsTouches): the sendEvent: pass-through's gate, a plain load
static __weak DMLightMagnifier *gLightPtrLiveSet;   // ... the set that turned it on last (one pointer: one at a time)

// The lights of a window on the iPadOS 15 desktop's display: a click of the cursor there is a touch of ours, of the plain finger's type (Ext15Desktop.m
// XSBTouch), so by its type it would be a finger's tap: the lights would get big and only a second click would act.
static BOOL DMLightsOnTV(UIView *c) {
#if MSBD_EXT15
    if (DM_EXT15 && c && MSBExt15IsTVView(c)) return YES;
#endif
    return NO;
}
@implementation DMLightMagnifier
// The set goes with the lights' view. What it laid into the view's WINDOW does not: the window can stay (a window of ours closed, an app that quit,
// while the lights are big), and the big lights' press without its set would take every touch in it.
- (void)dealloc {
    [self latchTakeDown];   // (dealloc: the big lights' press and hover)
    [_outer removeFromSuperview]; [_space removeFromSuperview];
    if (!gLightLatchSet) gLightLatchLive = NO;   // (weak: already nil for this one; another set that is big keeps the look at every touch)
}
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
#if MSBD_LIGHT_LATCH_SHIPPED
    if (g != self.press) return [self latchShouldReceive:g touch:touch];   // (348: the hold's press and the latched pill's: the section "LightLatch.h")
#endif
    NSString *why = nil;
    UIView *c = self.container;
    NSArray *vis = nil;
    if (!gLightMagnify) why = @"switched off";
    else if (gGALightsInert) why = @"Guided Access";
    else if (touch.type != UITouchTypeDirect && touch.type != UITouchTypePencil) why = @"not a finger";
    else if (DMDesktopPointerTouch(touch, nil)) why = @"not a finger (pointer)";   // (a click on a light is the light's own click, as before)
    else if (DMLightsOnTV(c)) why = @"the display's cursor: the light's own click";
    else if (!c || !c.window || !c.userInteractionEnabled) why = @"no window";
#if MSBD_LIGHT_LATCH_SHIPPED
    else if ([self latchOnPill:touch]) why = @"the big lights take it";   // (348: latched, and the touch is on the pill: its own press, on the window)
    else if (self.outer && !MSBDLightLatchIsOut(&_ll)) why = @"a pill is out";   // (held out by the pointer: a second one left the first on the screen for good, 693)
#endif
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
#if MSBD_LIGHT_LATCH_SHIPPED
    if (g == self.latchPress && self.outer) return NO;   // (a finger's pill came out while the pointer was held: one at a time)
#endif
    if (g != self.press) return YES;   // (348: the hold's press and the latched pill's log their own begin)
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
        glyph.alpha = self.pick < 0 ? (MSBDLightLatchIsOut(&_ll) ? 1.0 : 0.55) : ((NSInteger)k == self.pick ? 1.0 : 0.7);   // (staying big: as dark as under the pointer)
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
#if MSBD_LIGHT_LATCH_SHIPPED
    [self latchDropFor:@"a new press on the lights"];   // (348: a pill still latched here goes at once: one pill per set)
#endif
    UIView *c = self.container, *h = c.window, *bv = [self findBoxView];
    NSArray *vis = [self visibleLights];
    if (!h || !bv || vis.count < 2) return;
    self.host = h; self.shown = vis; self.pick = -1;
    // (the pill is laid out in the container's own coordinates and drawn in the UIWindow through a view laid exactly over the container: the window may
    //  not be turned as the interface is -- the menu bar's lights for a full-screen app sit in SpringBoard's switcher window, in the screen's portrait
    //  space -- and an engine's window lays its own subviews out)
    CGPoint o = [c convertPoint:CGPointZero toView:h], ux = [c convertPoint:CGPointMake(1, 0) toView:h], uy = [c convertPoint:CGPointMake(0, 1) toView:h];
    CGAffineTransform U = CGAffineTransformMake(ux.x - o.x, ux.y - o.y, uy.x - o.x, uy.y - o.y, 0, 0);
#if MSBD_LIGHT_LATCH_SHIPPED
    UIView *space = [[DMLightPillSpace alloc] initWithFrame:CGRectZero];   // (348: a plain view until its pill is latched -- then it takes the touches on the pill)
#else
    UIView *space = [[UIView alloc] initWithFrame:CGRectZero];
#endif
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
        d.layer.allowsEdgeAntialiasing = YES;   // (as DMMakeLightDot: round at every step of its way)
        UIImageView *rg = nil;
        for (UIView *s in real.subviews) if ([s isKindOfClass:[UIImageView class]]) { rg = (UIImageView *)s; break; }
        UIImage *sym = DMLightOwnSymbol(rg) ?: [UIImage systemImageNamed:DMLightSymbolName(which, NO)];
        CGFloat most = self.base * (kMSBDLightMagGrow + kMSBDLightMagSwell) * 0.6;   // (its box in the light under the finger, the largest: applyLayout:)
        UIImageView *g = [[UIImageView alloc] initWithImage:DMLightSymbolInto(sym, CGSizeMake(most, most), most, c.window.screen.scale ?: 2.0) ?: sym];
        objc_setAssociatedObject(g, kLightSharpKey, sym, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the symbol itself: latchStart: draws it again for its size)
        g.contentMode = UIViewContentModeScaleAspectFit;
        g.tintColor = [UIColor colorWithWhite:0.0 alpha:disabled ? 0.3 : 0.62];
        [d addSubview:g];
        [self.outer addSubview:d];
        [self.bigDots addObject:d];
        [self.dotAlphas addObject:@1.0];   // (the light's own; what it shows now is the press's 0.7, a cell of the bar, or 0, an earlier pill still going: the bar's light stayed pale after a long press)
    }
    [space addSubview:self.outer];
    [self collapse:self.outer pill:self.pill big:self.bigDots];
    // (the shadow comes in when the glass has nearly its size: its path takes the full size at once and would stand out beside the small glass)
    CABasicAnimation *shade = [CABasicAnimation animationWithKeyPath:@"shadowOpacity"];
    shade.fromValue = @0; shade.toValue = @(self.outer.layer.shadowOpacity); shade.duration = 0.16;
    shade.beginTime = [self.outer.layer convertTime:CACurrentMediaTime() fromLayer:nil] + 0.14; shade.fillMode = kCAFillModeBackwards;
    [self.outer.layer addAnimation:shade forKey:@"msbdShade"];
    for (NSNumber *i in vis) self.dots[i.unsignedIntegerValue].alpha = 0.0;   // (the real lights wait under the pill: they come back as it goes)
    CGPoint fp = p;   // (the press's place in the container: the magnifier's press, or the hold's -- 348)
    // (the light under the finger by the lights' own places stands for the finger: drawn the biggest, and a lift without a slide picks it)
    int touched = 0; CGFloat best = CGFLOAT_MAX;
    for (NSUInteger k = 0; k < vis.count; k++) {
        UIView *d = self.dots[[vis[k] unsignedIntegerValue]];
        CGFloat dx = fabs(CGRectGetMidX([d convertRect:d.bounds toView:c]) - fp.x);
        if (dx < best) { best = dx; touched = (int)k; }
    }
    self.pressFirst = touched;   // (348: the hold latches only on the light it stood on first)
    CGFloat vx = MSBDLightMagVirtualX((int)vis.count, touched, self.anchor.x, self.anchor.y, self.base, fp.x,
                                      CGRectGetMinX(self.box), CGRectGetMinY(self.box), CGRectGetMaxX(self.box), CGRectGetMaxY(self.box));
    self.offset = vx - fp.x;
    MSBDLightMag L = [self layoutAt:vx finger:YES];
    self.pick = MSBDLightMagPick(L, vx, fp.y);
    self.drawn = L;
    MSBAnimateSpring(kMSBDSpringArrive, 0, UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState, ^{ [self applyLayout:L]; }, nil);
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
    BOOL acts = pick >= 0 && pick < (NSInteger)shown.count;
    if (outer && !acts) {
        // (453: nothing acts: they go back with a spring, in full colour. Only the glass and its shadow fade, at once; the big lights stay whole until
        //  they stand on the window's own, which come back under them then, and fade over those: never dim, never doubled on the way. Glass fading
        //  over the own lights shaded them)
        UIViewAnimationOptions keep = UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState;
        MSBAnimateSpring(kMSBDSpringLetGo, 0, keep, ^{ [self collapse:outer pill:pill big:big]; }, nil);
        [UIView animateWithDuration:0.16 delay:0 options:keep animations:^{ pill.alpha = 0.0; } completion:nil];
        CABasicAnimation *shade = [CABasicAnimation animationWithKeyPath:@"shadowOpacity"];
        shade.fromValue = @(outer.layer.shadowOpacity); shade.toValue = @0; shade.duration = 0.16;
        outer.layer.shadowOpacity = 0;
        [outer.layer addAnimation:shade forKey:@"msbdShade"];
        [UIView animateWithDuration:0.02 delay:0.22 options:keep animations:^{
            for (NSUInteger k = 0; k < shown.count && k < alphas.count; k++) if ([shown[k] unsignedIntegerValue] < dots.count) ((UIView *)dots[[shown[k] unsignedIntegerValue]]).alpha = [alphas[k] doubleValue];
        } completion:nil];
        [UIView animateWithDuration:kMSBDFadeTime delay:0.26 options:keep animations:^{ outer.alpha = 0.0; } completion:^(BOOL done) { [outer removeFromSuperview]; [space removeFromSuperview]; }];
    } else if (outer) {   // (a light acts: the window may go at once, and what closes is quick)
        [UIView animateWithDuration:kMSBDLeaveTime delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseIn animations:^{
            [self collapse:outer pill:pill big:big];
            outer.alpha = 0.0;
        } completion:^(BOOL done) {
            [outer removeFromSuperview]; [space removeFromSuperview];
            for (NSUInteger k = 0; k < shown.count && k < alphas.count; k++) if ([shown[k] unsignedIntegerValue] < dots.count) ((UIView *)dots[[shown[k] unsignedIntegerValue]]).alpha = [alphas[k] doubleValue];
        }];
    }
    if (pick < 0 || pick >= (NSInteger)shown.count) { if (pick != kDMLightPickQuiet) DMLog(@"[lights] magnify: let go away from the lights: nothing"); return; }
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
        case UIGestureRecognizerStateBegan:
            [self openAt:[g locationInView:self.container]];
#if MSBD_LIGHT_LATCH_SHIPPED
            if (self.outer) MSBDLightLatchBegin(&_ll, MSBDLatchByFinger, (int)self.pressFirst, CACurrentMediaTime(), 0);   // (348: a hold of it latches at its lift)
            // (453, Tap to Enlarge: a short tap too -- not with VoiceOver or Switch Control, whose "activate" is a tap that is to act)
            MSBDLightLatchTapStays(&_ll, gLightTapStays && !UIAccessibilityIsVoiceOverRunning() && !UIAccessibilityIsSwitchControlRunning());
#endif
            break;
        case UIGestureRecognizerStateChanged:
            if (self.outer) [self moveTo:[g locationInView:self.container]];
#if MSBD_LIGHT_LATCH_SHIPPED
            if (self.outer) MSBDLightLatchMove(&_ll, (int)self.pick);
#endif
            break;
        case UIGestureRecognizerStateEnded: {
            NSInteger pick = -1;
            if (self.outer) { CGPoint p = [g locationInView:self.container]; pick = MSBDLightMagPick(self.drawn, p.x + self.offset, p.y); }
#if MSBD_LIGHT_LATCH_SHIPPED
            // (348: held on the light it stood on first, never slid to another: the pill stays, nothing acts -- a short tap or a slide acts as before)
            if (self.outer && MSBDLightLatchLift(&_ll, [self latchEnabled], (int)pick, CACurrentMediaTime()) == MSBDLatchLatch) {
                CGPoint at = [g locationInView:self.container];
                MSBDLightLatchLiftedAt(&_ll, at.x, at.y);
                [self latchStart:CACurrentMediaTime() - _ll.downAt < kMSBDLightLatchHold ? @"a finger's tap" : @"a finger's hold"];
                break;
            }
#endif
            [self closeRunning:pick];
            break;
        }
        case UIGestureRecognizerStateCancelled: case UIGestureRecognizerStateFailed:
#if MSBD_LIGHT_LATCH_SHIPPED
            MSBDLightLatchCancelled(&_ll);
#endif
            [self closeRunning:-1];
            break;
        default: break;
    }
}
// ---- the pointer (1.8.8): grown where they are, a little, under a trackpad's or mouse's pointer ----
// The lights' hover (DMLightGroup -hover:) hands every report to the magnifier (DMLightMagnifyHover, below the class). Inside a usable light's own
// button every shown light gets its size from common/LightMagnify.h (MSBDLightPtrScales: 1.4x under the pointer, its neighbours a little, each kept
// inside its own button and its window, never below 1), as its dot's transform. Nothing else is written here: no frame, bounds, centre or alpha, no
// recognizer; a click is the light's own as before, and the light drawn biggest is the one it hits. They grow and go back with the shared springs (453;
// kMSBDSpringArrive, kMSBDSpringLetGo: a swing past of 2 % of a light at most, a tenth of a point) and follow the pointer in 0.12 s; a new animation only when a size moves by more than kMSBDLightPtrMove.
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
- (void)pointerDraw:(NSArray<NSNumber *> *)t over:(NSTimeInterval)duration curve:(UIViewAnimationOptions)curve {   // each light's size as its dot's transform (duration 0: the shared spring)
    NSArray<UIView *> *dots = self.dots;
    for (NSUInteger i = 0; i < dots.count && i < t.count; i++) DMLightSymbolSharp(dots[i], t[i].doubleValue > 1.0);   // (its symbol drawn for the grown size)
    void (^sizes)(void) = ^{
        for (NSUInteger i = 0; i < dots.count && i < t.count; i++) {
            CGFloat k = t[i].doubleValue;
            dots[i].transform = k > 1.0 ? CGAffineTransformMakeScale(k, k) : CGAffineTransformIdentity;
        }
    };
    UIViewAnimationOptions keep = UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState;
    if (duration > 0.0) [UIView animateWithDuration:duration delay:0 options:keep | curve animations:sizes completion:nil];
    else MSBAnimateSpring(kMSBDSpringArrive, 0, keep, sizes, nil);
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
    [self pointerDraw:t over:first ? 0.0 : 0.12 curve:UIViewAnimationOptionCurveEaseOut];
    NSInteger big = (NSInteger)map[under];
    if (first) DM_FEATURE_MARK("lights-pointer-grow");
    if (first || big != self.ptrBig) {
        self.ptrBig = big;
        DMLog([NSString stringWithFormat:@"[lights] pointer: %@ light %ld under the pointer: sizes %@ (read back), box %@, in %@", first ? @"grown," : @"now",
               (long)(self.dots[big].tag - 300), [self pointerSizes], NSStringFromCGRect(self.ptrBox), NSStringFromClass([c.window class])]);
    }
}
// Back to their own size: with a spring, or at once -- then a grow still running is taken off too (setting the transform does not take it off, and it
// kept drawing the grow on a visible window). Its last sizes are kept for a click right after (ptrLastTarget).
- (void)pointerRest:(BOOL)animated why:(NSString *)why {
    if (self.ptrTarget) self.ptrLastTarget = self.ptrTarget;
    _lp.grown = 0;
    self.ptrBoxValid = NO; self.ptrBig = -1; self.ptrTarget = nil;
    [self pointerLiveOff];
    NSArray<UIView *> *dots = self.dots;
    void (^back)(void) = ^{ for (UIView *d in dots) if (!CGAffineTransformIsIdentity(d.transform)) d.transform = CGAffineTransformIdentity; };
    if (animated) MSBAnimateSpring(kMSBDSpringLetGo, 0, UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState, back, nil);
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
#if MSBD_EXT15
    if (self.tvOver) return YES;   // (the TV desktop's cursor is over them: its report stands for the hover the TV's window never gets)
#endif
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
#if MSBD_EXT15
// The iPadOS 15 TV desktop's cursor. The TV's window has no pointer of UIKit's: the cursor there is a picture of ours, and no hover report ever comes for a
// view under it, so the lights on the TV never showed their symbols and never grew. The desktop's cursor reports instead (MSBExt15LightsCursor ->
// DMLightGroup -tvCursor:at:), and this is -pointerHover:over:at: for it: the sizes under the cursor by the same rule and timings (-pointerAt:), the same way
// back (-pointerRest:why:). Nothing is held here: the cursor's place is known at every one of its frames, it does not fade, and a click on the TV is the
// desktop's own (no touch of SpringBoard's to tell from a hover's cancel).
- (BOOL)tvCursorOver:(BOOL)over at:(CGPoint)p {
    if (!over && !self.tvOver) return NO;   // (off the lights with nothing of the cursor's on them: no work)
    self.tvOver = over;
    if (over) { [self pointerAt:p]; return NO; }
    self.ptrBoxValid = NO;   // (the window box is taken once per visit to the lights, as with the hover)
    if (_lp.grown) [self pointerRest:YES why:@"the TV's cursor left the lights"];
    return NO;
}
#endif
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
        press.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil)];   // (a pointer's click comes as type 0 too: -gestureRecognizer:shouldReceiveTouch: refuses it)
        press.delegate = m;
        m.press = press;
        [container addGestureRecognizer:press];
#if MSBD_LIGHT_LATCH_SHIPPED
        // (348: the hold's press -- a pointer's click, or a finger with Magnify off: nothing before UIKit's long press time, so a short tap or click
        //  is the light's own as before; at that time the pill opens and the light's own touch is cancelled, so its lift acts on nothing)
        UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:m action:@selector(latchHeld:)];
        hold.minimumPressDuration = kMSBDLightLatchHold;
        hold.allowableMovement = kMSBDLightLatchSlop;
        hold.cancelsTouchesInView = YES;
        hold.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil), @(UITouchTypeIndirectPointer)];
        hold.delegate = m;
        m.latchPress = hold;
        [container addGestureRecognizer:hold];
#endif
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
#if MSBD_LIGHT_LATCH_SHIPPED
    if ([m latchTakesHover:g over:over at:p]) return NO;   // (348: the big lights have the pointer, latchHovered:; the small ones under them stay as they are)
#endif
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
#if MSBD_EXT15
// The TV desktop's cursor over a set of lights on the TV, or off them (DMLightGroup -tvCursor:at:, every frame of the cursor).
__attribute__((noinline)) static BOOL DMLightMagnifyTVCursor(UIView *container, BOOL over, CGPoint p) {
    DMLightMagnifier *m = container ? objc_getAssociatedObject(container, kLightMagnifierKey) : nil;
    return m ? [m tvCursorOver:over at:p] : NO;
}
#endif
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
    if (gLightLatchLive && event.type == UIEventTypeTouches) DMLightLatchTouchNote(event);   // (348: a set latched -- a touch elsewhere puts it back)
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
        [gLightLatchSet latchFadeNote];   // (348: a pill the pointer latched goes back when iPadOS hides that pointer)
    }) == NOTIFY_STATUS_OK;
    DMLog([NSString stringWithFormat:@"[lights] pointer: the pointer's fade heard from now on (pointeruid's word: %llu, 0 nothing said, 1 faded, 2 shows)", DMLightPtrFadeState()]);
}
// ==== END SECTION: LightMagnify.h ====
// ==== SECTION: LightLatch.h ====
// LightLatch.h -- the traffic lights stay big after a finger's tap or a hold (348, KT 17 Dec: "if held and left, it stays big and zoomed like on
// current ipados"; 453, KT 22 Dec: "with a tap like in latest ipados"; Tap to Enlarge, gLightTapStays: off, a tap acts at once and a hold latches). The
// rule and its state: common/LightLatch.h (tools/test-lightlatch.sh); the reference (iPadOS 26 / 27's window controls) and the state machine:
// answers/348-traffic-lights-hold-latch-report.md. Every set of lights has it (DMLightMagnifyAttach: the windows' on every engine, the menu bar's).
//  - The hold: Magnify Traffic Lights on, a finger's pill opens at touch down as before and -pressed:'s lift latches when MSBDLightLatchLift says so;
//    a pointer's click, or a finger with Magnify off, goes to the hold's own press (latchPress: UIKit's long press, 0.5 s, 10 pt) -- nothing of
//    ours before that time, so a short tap or click is the light's own as before; at that time the pill opens and the light's touch is cancelled.
//  - Latched: the pill stays with every light the same size and its symbol (the magnifier's look, no finger); its own press and hover sit on the
//    lights' WINDOW and take what is on the pill by its place (its hit area: MSBDLightLatchOnPill): Stage Manager's window (SBMainSwitcherWindow)
//    asks only its own content for the view under a touch, so a view of ours laid in it is never hit (iPadOS 18, 453: the second tap went to the
//    small lights below). The pill's space (DMLightPillSpace) covers the hit area too, so a part over the app's content is not the app's. A tap or
//    click there picks on what is drawn (nothing moves under it) and acts at its lift on a light; a lift away puts it back.
//  - It goes back (nothing acts) at a touch elsewhere (-[SpringBoard sendEvent:]'s pass-through, gLightLatchLive), the pointer leaving a pill it
//    made or fading (D48), and at the looks (kMSBDLightLatchLook, only while latched): the lights moved, turned, hid or went (at once), another app
//    in front, the screen off or locked, Guided Access, the crash guard's piece "lightsHoldLatch", 5 s with nothing on it.
// Nothing is stored; logs "[lights] hold:".
static int DMLightLatchSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped("lightsHoldLatch"); return s; }   // (read once: the crash guard's piece)

@implementation DMLightPillSpace
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {   // (the space's bounds are the lights' container's: the pill's own coordinates)
    DMLightMagnifier *m = self.owner;
    if (!m || !self.userInteractionEnabled) return NO;
    MSBDLightMag L = m.drawn;
    return MSBDLightLatchOnPill(&L, point.x, point.y) != 0;
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event { return [self pointInside:point withEvent:event] ? self : nil; }
@end

@implementation DMLightMagnifier (Latch)
- (BOOL)latchEnabled { return MSBDLightLatchEnabled(DMLightLatchSkipped()) && !gGALightsInert; }
// The hold's press (latchPress) and the latched pill's own press: -gestureRecognizer:shouldReceiveTouch: hands them here.
- (BOOL)latchShouldReceive:(UIGestureRecognizer *)g touch:(UITouch *)touch {
    if (touch.type == UITouchTypeIndirect) return NO;   // (a finger on the trackpad: the pointer's click comes as its own touch)
    if (g != self.latchPress) return [self latchOnPill:touch];   // (the pill's own press, on the window: only while latched, only on the pill)
    if (DMLightsOnTV(self.container)) return NO;   // (the display's cursor: always the light's own click)
    BOOL pointer = touch.type == UITouchTypeIndirectPointer || DMDesktopPointerTouch(touch, nil);
    if (MSBDLightLatchPressFor([self latchEnabled], gLightMagnify, pointer) != 2) return NO;   // (a finger with Magnify on: the magnifier's press; off: nothing new)
    UIView *c = self.container;
    NSArray *vis = nil;
    NSString *why = nil;
    if (!c || !c.window || !c.userInteractionEnabled) why = @"no window";
    else if (self.outer) why = @"a pill is out";
    else if ((vis = [self visibleLights]).count < 2) why = @"fewer than two lights shown";
    else {
        CGRect u = CGRectNull;
        for (NSNumber *i in vis) { UIView *b = self.buttons[i.unsignedIntegerValue]; u = CGRectUnion(u, [b convertRect:b.bounds toView:c]); }
        if (!CGRectContainsPoint(CGRectInset(u, -4.0, -4.0), [touch locationInView:c])) why = @"off the lights";
    }
    if (why) { DMLog([NSString stringWithFormat:@"[lights] hold: not for this touch (%@, in %@)", why, NSStringFromClass([c.window class])]); return NO; }
    self.latchPressPointer = pointer;
    return YES;
}
- (BOOL)latchOnPill:(UITouch *)touch {   // latched, and the touch is on the pill's hit area, in the lights' own window (a window over it has its own touches)
    UIView *space = self.space;
    if (!space.window || touch.window != space.window || !space.userInteractionEnabled || !MSBDLightLatchIsOut(&_ll)) return NO;
    CGPoint p = [touch locationInView:space];
    MSBDLightMag L = self.drawn;
    return MSBDLightLatchOnPill(&L, p.x, p.y) != 0;
}
// A touch as SpringBoard sees it begin. Each one comes twice: first in the system gestures' window, which lies over everything, then in the window
// it is really for. The first counts by its place on the screen (on the pill: not a touch elsewhere); the second by its window, as latchOnPill:.
- (BOOL)latchSeesOnPill:(UITouch *)touch {
    UIWindow *w = touch.window;
    UIView *space = self.space;
    if (!w) return YES;   // (no window told yet: not a touch elsewhere)
    if (!space.window || w == space.window || ![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) return [self latchOnPill:touch];
    UIScreen *scr = w.screen;
    if (!scr || scr != space.window.screen) return NO;
    CGPoint p = [space convertPoint:[w convertPoint:[touch locationInView:nil] toCoordinateSpace:scr.coordinateSpace] fromCoordinateSpace:scr.coordinateSpace];
    MSBDLightMag L = self.drawn;
    return MSBDLightLatchOnPill(&L, p.x, p.y) != 0;
}
// The pointer over the small lights while they are latched: the pill's own hover has it. But a pointer that leaves in one quick step was never in
// that one: the small lights' hover, ended with the pointer off the pill, puts a set the pointer made back too.
- (BOOL)latchTakesHover:(UIHoverGestureRecognizer *)g over:(BOOL)over at:(CGPoint)p {
    if (!MSBDLightLatchIsOut(&_ll)) return NO;
    self.ptrOver = NO;
    MSBDLightMag L = self.drawn;
    if (!over && !self.latchHovering && g.state == UIGestureRecognizerStateEnded && !MSBDLightLatchOnPill(&L, p.x, p.y)
        && MSBDLightLatchHover(&_ll, (long)g.state, 0, CACurrentMediaTime()) == MSBDLatchEnd) [self latchEnd:@"the pointer left the lights it made big" now:NO pick:kDMLightPickQuiet];
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return g == self.latchHover;   // (the pill's hover beside the hovers of the views under it; no other recognizer of ours shares a touch)
}
// The hold's press: at UIKit's long press time the pill opens under it (the light's own touch cancelled), it follows as the magnifier's does, and
// its lift latches (on the light first under it, never slid away), acts (slid to another light) or does nothing (away from the pill).
- (void)latchHeld:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:self.container];
    double now = CACurrentMediaTime();
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            [self openAt:p];
            if (!self.outer) { DMLog(@"[lights] hold: held, but no pill could open here"); break; }
            MSBDLightLatchBegin(&_ll, self.latchPressPointer ? MSBDLatchByPointer : MSBDLatchByFinger, (int)self.pressFirst, now, 1);
            DMLog([NSString stringWithFormat:@"[lights] hold: %@ held %.1f s on light %ld: the lights grow (Magnify %@)", self.latchPressPointer ? @"the pointer's click" : @"a finger",
                   kMSBDLightLatchHold, (long)self.pressFirst, gLightMagnify ? @"on" : @"off"]);
            break;
        case UIGestureRecognizerStateChanged:
            if (self.outer) { [self moveTo:p]; MSBDLightLatchMove(&_ll, (int)self.pick); }
            break;
        case UIGestureRecognizerStateEnded: {
            if (!self.outer) break;
            NSInteger pick = MSBDLightMagPick(self.drawn, p.x + self.offset, p.y);
            if (MSBDLightLatchLift(&_ll, [self latchEnabled], (int)pick, now) == MSBDLatchLatch) { [self latchStart:self.latchPressPointer ? @"the pointer's hold" : @"a finger's hold"]; break; }
            [self closeRunning:pick];   // (slid to another light: it acts, as the magnifier's lift; away from the pill: nothing)
            break;
        }
        case UIGestureRecognizerStateCancelled: case UIGestureRecognizerStateFailed:
            if (self.outer) { MSBDLightLatchCancelled(&_ll); [self closeRunning:-1]; }
            break;
        default: break;
    }
}
- (long)latchOrientation { UIWindowScene *ws = self.container.window.windowScene; return ws ? (long)ws.interfaceOrientation : 0; }
- (CGRect)latchPlaceNow {   // the lights' container in the screen's fixed space (CGRectNull: not on a screen)
    UIView *c = self.container;
    UIScreen *sc = c.window.screen;
    return sc ? [c convertRect:c.bounds toCoordinateSpace:sc.fixedCoordinateSpace] : CGRectNull;
}
- (BOOL)latchSetActive {   // the set's own app in front (a set with no app of its own -- the menu bar's -- always)
    DMLightGroup *grp = objc_getAssociatedObject(self.container, kLightGroupKey);
    if (!grp.bundle) return YES;
    NSString *mine = grp.bundle();
    return mine.length && [mine isEqualToString:gLightsActiveBundle];
}
// The pill stays: every light the same size, its symbol shown; its space takes the touches and the pointer on it; the looks start.
- (void)latchStart:(NSString *)how {
    DMLightPillSpace *space = (DMLightPillSpace *)self.space;
    if (![space isKindOfClass:[DMLightPillSpace class]] || !self.outer) { MSBDLightLatchDrop(&_ll); [self closeRunning:-1]; return; }
    DMLightMagnifier *other = gLightLatchSet;
    if (other && other != self) [other latchEnd:@"another set of lights latched" now:NO pick:kDMLightPickQuiet];
    MSBDLightMag L = [self latchWholePixels:[self layoutAt:0 finger:NO]];
    self.pick = -1;
    self.drawn = L;
    MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState, ^{ [self applyLayout:L]; }, nil);
    UILongPressGestureRecognizer *tap = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(latchTapped:)];
    tap.minimumPressDuration = 0.0;
    tap.allowableMovement = CGFLOAT_MAX;
    tap.cancelsTouchesInView = YES;
    tap.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil), @(UITouchTypeIndirectPointer)];   // (the space takes every touch on the pill: the Pencil's did nothing at all, 693)
    tap.delegate = self;
    UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:self action:@selector(latchHovered:)];
    hover.delegate = self;
    [self latchTakeDown];
    self.latchTap = tap; self.latchHover = hover;
    [space.window addGestureRecognizer:tap];
    [space.window addGestureRecognizer:hover];
    // (the space over the pill's hit area: its own coordinates stay the container's, only what it covers grows)
    CGRect area = CGRectUnion(self.container.bounds, CGRectInset(CGRectMake(L.pillX, L.pillY, L.pillW, L.pillH), -kMSBDLightLatchHitPad, -kMSBDLightLatchHitPad));
    CGPoint mid = [space convertPoint:CGPointMake(CGRectGetMidX(area), CGRectGetMidY(area)) toView:space.superview];
    [UIView performWithoutAnimation:^{ space.bounds = area; space.center = mid; }];
    space.owner = self;
    space.userInteractionEnabled = YES;
    self.latchPlace = [self latchPlaceNow];
    self.latchOri = [self latchOrientation];
    self.latchFront = gLightsActiveBundle;
    self.latchActive = [self latchSetActive];
    self.latchHovering = NO;
    gLightLatchSet = self;
    gLightLatchLive = YES;
    DMLightMagnifyWatchTouches();   // (SpringBoard's touches: one elsewhere puts the set back)
    DMLightMagnifyWatchFade();      // (pointeruid's word: a pill the pointer made goes back with the pointer)
#if MSBD_LIGHT_LATCH_SHIPPED
    DM_FEATURE_MARK("lights-hold-latch");
#endif
    DMLog([NSString stringWithFormat:@"[lights] hold: latched by %@ (nothing acts): %d lights stay big (%.1f pt each, pill %@, hit area %.0f pt round it), in %@", how, L.n, L.size[0],
           NSStringFromCGRect(CGRectMake(L.pillX, L.pillY, L.pillW, L.pillH)), kMSBDLightLatchHitPad, NSStringFromClass([self.container.window class])]);
    unsigned gen = ++self.latchGen;
    [self latchLookLater:gen];
}
- (MSBDLightMag)latchWholePixels:(MSBDLightMag)L {   // the big lights on whole pixels of their screen, their symbols drawn for exactly that size
    UIView *c = self.container;
    UIScreen *sc = c.window.screen;
    if (!sc) return L;
    id<UICoordinateSpace> fixed = sc.fixedCoordinateSpace;
    CGPoint o = [c convertPoint:CGPointZero toCoordinateSpace:fixed], x = [c convertPoint:CGPointMake(1, 0) toCoordinateSpace:fixed], y = [c convertPoint:CGPointMake(0, 1) toCoordinateSpace:fixed];
    CGFloat xx = x.x - o.x, xy = x.y - o.y, yx = y.x - o.x, yy = y.y - o.y;
    if (fabs(hypot(xx, xy) - 1.0) < 0.001 && fabs(hypot(yx, yy) - 1.0) < 0.001) L = MSBDLightLatchSnap(L, sc.scale, o.x * xx + o.y * xy, o.x * yx + o.y * yy);   // (a set drawn smaller or larger has no whole pixels)
    CGFloat side = L.size[0] * 0.6;   // (the symbol's box: applyLayout:)
    for (UIView *d in self.bigDots) {
        UIImageView *g = (UIImageView *)d.subviews.firstObject;
        UIImage *sharp = [g isKindOfClass:[UIImageView class]] ? DMLightSymbolInto(objc_getAssociatedObject(g, kLightSharpKey), CGSizeMake(side, side), side, sc.scale) : nil;
        if (sharp) g.image = sharp;
    }
    return L;
}
- (void)latchTakeDown {   // the pill's press and hover off the window
    UILongPressGestureRecognizer *tap = self.latchTap;
    UIHoverGestureRecognizer *hover = self.latchHover;
    self.latchTap = nil; self.latchHover = nil;
    [tap.view removeGestureRecognizer:tap];
    [hover.view removeGestureRecognizer:hover];
}
- (void)latchLookLater:(unsigned)gen {
    __weak DMLightMagnifier *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDLightLatchLook * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws latchLook:gen]; });
}
- (void)latchLook:(unsigned)gen {
    if (gen != self.latchGen || !MSBDLightLatchIsOut(&_ll)) return;   // (ended, or a later latch has its own looks)
    BOOL visible = self.outer && self.space.window && [self pointerVisible];
    CGRect was = self.latchPlace, now = visible ? [self latchPlaceNow] : CGRectNull;
    BOOL samePlace = visible && !CGRectIsNull(was) && !CGRectIsNull(now) && MSBDLightLatchSamePlace(was.origin.x, was.origin.y, was.size.width, was.size.height, self.latchOri,
                                                                                                     now.origin.x, now.origin.y, now.size.width, now.size.height, [self latchOrientation]);
    DMLightGroup *grp = objc_getAssociatedObject(self.container, kLightGroupKey);
    BOOL active = [self latchSetActive], sameFront;
    if (!grp.bundle) sameFront = self.latchFront == gLightsActiveBundle || [self.latchFront isEqualToString:gLightsActiveBundle];   // (the menu bar's: the app it is for)
    else sameFront = !(self.latchActive && !active);   // (the set's own window lost the front; one latched behind that comes to the front is fine)
    self.latchActive = active;
    BOOL awake = DMScreenOnAndUnlocked(), enabled = [self latchEnabled];
    switch (MSBDLightLatchLook(&_ll, CACurrentMediaTime(), visible, samePlace, sameFront, awake, enabled, self.latchHovering)) {
        case MSBDLatchEndNow: [self latchEnd:!visible ? @"the lights hid or went (their window closed, minimised or hidden)" : @"the lights moved or turned (a move, a resize, a rotation)" now:YES pick:kDMLightPickQuiet]; break;
        case MSBDLatchEnd: [self latchEnd:!enabled ? @"Guided Access, or the crash guard's piece" : (!awake ? @"the screen is off or locked" : (!sameFront ? @"another app in front"
                                         : @"5 s with nothing on them")) now:NO pick:kDMLightPickQuiet]; break;
        case MSBDLatchKeep: [self latchLookLater:gen]; break;
        default: break;
    }
}
// The latch is over (the state already says so, or is put to rest here): its looks stop, its space takes nothing, the pill closes -- animated, at once
// (the lights moved or went: no collapse towards a place that is not theirs any more), or with a light's action (pick).
- (void)latchEnd:(NSString *)why now:(BOOL)now pick:(NSInteger)pick {
    MSBDLightLatchDrop(&_ll);
    self.latchGen++;
    self.latchHovering = NO;
    if (gLightLatchSet == self || !gLightLatchSet) { gLightLatchSet = nil; gLightLatchLive = NO; }
    DMLightPillSpace *space = (DMLightPillSpace *)self.space;
    if ([space isKindOfClass:[DMLightPillSpace class]]) { space.userInteractionEnabled = NO; space.owner = nil; }
    [self latchTakeDown];
    if (!self.outer) return;
    DMLog([NSString stringWithFormat:@"[lights] hold: back to rest%@ (%@)", now ? @" at once" : @"", why]);
    if (!now) { [self closeRunning:pick]; return; }
    UIView *outer = self.outer, *sp = self.space;
    NSArray *shown = self.shown, *alphas = [self.dotAlphas copy], *dots = self.dots;
    self.outer = nil; self.pill = nil; self.bigDots = nil; self.space = nil;
    [outer removeFromSuperview]; [sp removeFromSuperview];
    for (NSUInteger k = 0; k < shown.count && k < alphas.count; k++) if ([shown[k] unsignedIntegerValue] < dots.count) ((UIView *)dots[[shown[k] unsignedIntegerValue]]).alpha = [alphas[k] doubleValue];
}
- (void)latchDropFor:(NSString *)why { if (MSBDLightLatchIsOut(&_ll)) [self latchEnd:why now:YES pick:kDMLightPickQuiet]; }
- (void)latchHighlight:(CGPoint)p {   // the light a tap or the pointer is on shows its symbol brighter; nothing moves (it picks on what is drawn)
    MSBDLightMag L = self.drawn;
    NSInteger pick = MSBDLightLatchTapPick(&_ll, &L, p.x, p.y);
    if (pick == self.pick) return;
    self.pick = pick;
    [self applyLayout:self.drawn];
}
// The latched pill's own press (a touch or a click on it): its lift on a light does what that light does; away from the pill, back to rest.
- (void)latchTapped:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:self.space];   // (the space's bounds are the lights' container's)
    switch (g.state) {
        case UIGestureRecognizerStateBegan: MSBDLightLatchTapBegan(&_ll, CACurrentMediaTime()); MSBDLightLatchTapAt(&_ll, p.x, p.y, CACurrentMediaTime()); [self latchHighlight:p]; break;
        case UIGestureRecognizerStateChanged: [self latchHighlight:p]; break;
        case UIGestureRecognizerStateEnded: {
            MSBDLightMag L = self.drawn;
            NSInteger pick = MSBDLightLatchTapPick(&_ll, &L, p.x, p.y);
            switch (MSBDLightLatchTapEnded(&_ll, (int)pick)) {
                case MSBDLatchAct: [self latchEnd:[NSString stringWithFormat:@"a tap on the big light %ld", (long)pick] now:NO pick:pick]; break;
                case MSBDLatchEnd: [self latchEnd:@"a lift away from the big lights" now:NO pick:kDMLightPickQuiet]; break;
                default: break;
            }
            break;
        }
        case UIGestureRecognizerStateCancelled: case UIGestureRecognizerStateFailed:
            if (MSBDLightLatchTapEnded(&_ll, -1) == MSBDLatchEnd) [self latchEnd:@"the tap on them was cancelled" now:NO pick:kDMLightPickQuiet];
            break;
        default: break;
    }
}
// The pointer over the latched pill: the light under it shows its symbol brighter; leaving a pill it made puts it back.
- (void)latchHovered:(UIHoverGestureRecognizer *)g {
    CGPoint p = [g locationInView:self.space];
    MSBDLightMag L = self.drawn;
    int inside = MSBDLightLatchOnPill(&L, p.x, p.y);
    self.latchHovering = (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) && inside;
    switch (MSBDLightLatchHover(&_ll, (long)g.state, inside, CACurrentMediaTime())) {
        case MSBDLatchKeep: [self latchHighlight:p]; break;
        case MSBDLatchEnd: [self latchEnd:@"the pointer left the lights it made big" now:NO pick:kDMLightPickQuiet]; break;
        default: if (!self.latchHovering && _ll.phase == MSBDLatchLatched && self.pick >= 0) { self.pick = -1; [self applyLayout:self.drawn]; } break;
    }
}
- (void)latchFadeNote {   // pointeruid said the pointer faded (D48): a pill the pointer made goes back
    if (MSBDLightLatchFade(&_ll, DMLightPtrFadeState()) == MSBDLatchEnd) [self latchEnd:@"iPadOS hid the pointer" now:NO pick:kDMLightPickQuiet];
}
- (void)latchTouch:(UITouch *)t {   // SpringBoard saw a touch begin while this set is latched
    if (MSBDLightLatchTouch(&_ll, [self latchSeesOnPill:t], CACurrentMediaTime()) == MSBDLatchEnd)
        [self latchEnd:[NSString stringWithFormat:@"a touch or a click elsewhere, in %@", NSStringFromClass([t.window class])] now:NO pick:kDMLightPickQuiet];
}
@end
// -[SpringBoard sendEvent:]'s pass-through (LightMagnify.h) while a set is latched (gLightLatchLive): every touch that begins (any type but a
// finger on the trackpad; one event can hold a touch's copies for two windows) goes to that set; the set gone, the gate goes off here.
__attribute__((noinline)) static void DMLightLatchTouchNote(UIEvent *event) {
    DMLightMagnifier *m = gLightLatchSet;
    if (!m) { gLightLatchLive = NO; return; }
    for (UITouch *t in event.allTouches) if (t.phase == UITouchPhaseBegan && t.type != UITouchTypeIndirect) [m latchTouch:t];
}
// ==== END SECTION: LightLatch.h ====
// ---- Window Size (Settings > Windows & Multitasking, 1.8.0 item 4, KT 2 Nov): the size a new window opens at, on every engine ----
#define MSBD_APP_SIZES_PIECE "appWindowSizes"
MSBD_WINDOW_CORE_SHARED BOOL DMAppSizesSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped(MSBD_APP_SIZES_PIECE); return s != 0; }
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
    static int token = NOTIFY_TOKEN_INVALID;
    static BOOL watching = NO;
    if (!cache) cache = [NSMutableDictionary dictionary];
    if (!watching) {
        watching = YES;
        notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), ^(int t) {
            [cache removeAllObjects];   // (a theme engine refreshed its pictures: the app's icon colour asked again)
        });
    }
    if (!bundleID.length) return nil;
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
        if (!CGRectEqualToRect(s, w)) {   // (572, FB05 part A: it settles there as a moved window does, DMSnapMoveEngineTo -- it jumped up to 10 pt)
            CGRect to = [win.superview convertRect:s fromCoordinateSpace:scr.coordinateSpace];
            MSBAnimate(0.36, 0, 1.0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ win.frame = to; [win layoutIfNeeded]; }, nil);
            DMMWKeepStepRecord(win);
        }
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
    if (DMRStripWindowDrag(win, g, g.state) || MSBDTileDrag(win, g, g.state, MSBD_TILE_NOWHERE, CGRectNull)) return;   // (572: or let go at the screen's edge)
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
    if (!MSBDGenieFlies(w)) w.clipsToBounds = YES;   // (not cut off on its way into the Dock)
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
        // (a pinned window stays on top while another one is the active one: touched again it is the active one itself, with the menu bar and the keys.
        //  On top already it was not raised below, and nothing took the other one's mark away)
        if (DMTopStage() == stage && DMWindowPinActiveStage(stage) != stage) { DMWindowPinNoteStageRaised(stage); DMResignWindowedKeyboards(bundle); DMKeyboardFocusBehindWindows(); }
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
// ---- Home Minimizes Windows (1.7.9; the switch: gHomeMinimizes, above DMMinimize) ----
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
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskIsView(btn) && MSBDDisplayWinActiveNow()) { DMOpenNativeWindowMenu(btn); return; }   // (a window of ours is the active one on an external display: the menu is about it)
    if (DM_EXT15 && MSBExt15IsTVView(btn)) {   // the iPadOS 15 TV desktop's own Window menu: it acts on the TV's active window (Ext15Desktop.m), not on iPad windows
        id tvApp = MSBExt15TVActiveApp();
        BOOL has = ![tvApp isKindOfClass:[NSNull class]], full = MSBExt15TVActiveIsFullScreen(), overFull = NO;
        NSUInteger shown = MSBExt15TVShownWindows(&overFull);
        NSString *tvBundle = has ? [tvApp bundleIdentifier] : nil, *now = MSBExt15TVLayoutNow();
        BOOL places = has && !full && !MSBExt15NeedsFullScreen(tvBundle);   // (a full-screen-only app: its window layouts greyed out, as on the iPad)
        NSMutableArray *tvItems = [NSMutableArray array];
        void (^add)(NSString *, NSString *, BOOL) = ^(NSString *title, NSString *what, BOOL on) {
            DMRow *row = [[DMRow alloc] initWithTitle:title enabled:on handler:DMCloseThen(^{ MSBExt15TVWindowAction(what); })];
            row.checked = [what isEqualToString:now];
            [tvItems addObject:row];
        };
        add(@"Minimize", @"min", has);
        add(@"Minimize All Windows", @"minall", shown > 0);
        add(full ? @"Exit Full Screen" : @"Enter Full Screen", @"zoom", has && !MSBExt15NeedsFullScreen(tvBundle));
        add(@"Bring All to Front", @"allfront", has);
        if (overFull) add(@"Send All to Back", @"allback", has);   // (a window fills the TV and others are there: the iPad's rule for this row)
        for (NSArray *section in @[ @[ @[@"Fill Screen", @"fill"], @[@"Center", @"center"] ],
                                    @[ @[@"Left Half", @"left"], @[@"Right Half", @"right"], @[@"Top Half", @"top"], @[@"Bottom Half", @"bottom"] ],
                                    @[ @[@"Top Left", @"topleft"], @[@"Top Right", @"topright"], @[@"Bottom Left", @"bottomleft"], @[@"Bottom Right", @"bottomright"] ],
                                    @[ @[@"Small", @"small"], @[@"Large", @"large"] ] ]) {
            [tvItems addObject:[NSNull null]];
            for (NSArray *e in section) add(e[0], e[1], places);
        }
        if (has) {   // (the front app's window, ticked, as the iPad's Window menu lists it)
            [tvItems addObject:[NSNull null]];
            DMRow *own = [[DMRow alloc] initWithTitle:[tvApp displayName] ?: tvBundle enabled:YES handler:DMCloseThen(^{ (void)MSBExt15SurfaceOnTV(tvBundle); })];
            own.checked = YES;
            [tvItems addObject:own];
        }
        [tvItems addObject:[NSNull null]];
        add(@"Move to iPad", @"ipad", has);
        DMWindowMenuOnlyActing(tvItems, !has);   // (no app in front on the TV: only the rows that act, 1.8.9.3)
        DMPresentMenu(btn, kWinLabelKey, kWinPillKey, tvItems);
        return;
    }
#endif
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
    if (enabled && DMBarFrontTVForeign(DMExternalScreenOf(btn))) enabled = NO;   // (any engine but Stage Manager: its windows are the iPad's -- a layout would take the app off that display)
    // (B69 review: such a bar names another app than the active one -- Finder on a display with no window, the other engines' TV app --, so the rows
    //  about the active app's own windows are not offered there either, as with no app: Move to Other Display, Bring All to Front, the list of its
    //  windows. Send All to Back, the swaps and the switches are the desktop's, as before)
    BOOL aboutActive = !otherBar && !DMBarFrontTVForeign(DMExternalScreenOf(btn));   // (nor on a display an app fills: the windows are the iPad's, 680)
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
        [items addObject:DMMinimizeAllRowFor(btn)];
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
        [items addObject:DMMinimizeAllRowFor(btn)];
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
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15DesktopUp()) {   // the iPadOS 15 TV desktop is up: the active window can go to the TV (the TV's own Window menu has "Move to iPad")
        NSString *activeBundle = [DMActiveApp() bundleIdentifier];
        [items addObject:[NSNull null]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Move to Display" enabled:activeBundle.length > 0 handler:DMCloseThen(^{ MSBExt15MoveToTV(activeBundle); })]];
    }
#endif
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

- (void)tapped:(DMLightCell *)cell { if (!DMBarFrontTVLight(DMExternalScreenOf(self), cell.tag)) DMBarFrontLightTap(cell.tag, self.barKey); }   // (no key: DMLightAction, the active window's, as before)
@end

@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
- (void)dm_layoutLogoBody;
@end
// (forward declarations StatusBar.x had for the code below)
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
#if MSBD_EXT15
    // (a window on another display: that display's desktop is the one it fills or zooms in, 652. The iPad's size was taken there)
    __attribute__((cleanup(MSBDDisplayWinScopeOut), unused)) int onDisplay = DM_DISPDESK ? MSBDDisplayWinScopeIn(w) : 0;
#endif
    CGRect fill = DMLayoutFrameInArea(@"fill", DMNativeDesktop(), [UIScreen mainScreen].bounds.size);
    BOOL zoom = action == kMSBDTitleZoom;
#if MSBD_EXT15
    if (onDisplay && !zoom) {   // (Fill there keeps the frame of before itself: a second double tap goes back to it)
        BOOL there = MSBDWinNear(w.frame, fill);
        MSBDDisplayWinPlace(w, there ? @"previous" : @"fill");
        DMLog([NSString stringWithFormat:@"[titlebar] %@: %@ on the display %@", why, w.title ?: @"our window", there ? @"back from Fill" : @"at Fill"]);
        return;
    }
#endif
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

__attribute__((noinline)) MSBD_WINDOW_CORE_SHARED BOOL DMPinKeepsAtHome(id win) {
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

// The windows hidden below for a pinned one over a full-screen app come back with the last pin (660): with nothing pinned any more nobody looked at them again,
// and they stayed invisible -- also at the Home Screen and after Bring All to Front -- until another window was pinned or their app was opened anew.
static BOOL gPinHidFS;   // (some window has kPinHiddenFSKey)
__attribute__((noinline)) static void DMWindowPinShowHidden(void) {
    if (!gPinHidFS) return;
    gPinHidFS = NO;
    int n = 0;
    for (UIView *st in DMAerialStagesAll()) {
        if (![objc_getAssociatedObject(st, kPinHiddenFSKey) boolValue]) continue;
        objc_setAssociatedObject(st, kPinHiddenFSKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if ([objc_getAssociatedObject(st, kMSWAwayKey) boolValue] || [objc_getAssociatedObject(st, kStageClosingKey) boolValue] || DMStageMinimized(st)) continue;   // (another desktop's comes with its desktop; one put away or closing meanwhile stays so)
        st.hidden = NO; n++;
    }
    DMLog([NSString stringWithFormat:@"[pin] nothing is pinned any more: %d window(s) hidden behind the full-screen app are back", n]);
}
__attribute__((noinline)) static void DMWindowPinKeepStagesOnTop(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinSyncing || !gWindowPinLoaded || DMSMEngine()) return;
    if (DMWindowPinSkipped() || gWindowPinState.count == 0) { DMWindowPinShowHidden(); return; }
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
                st.hidden = YES; gPinHidFS = YES;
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
__attribute__((noinline)) MSBD_WINDOW_CORE_SHARED void DMWindowPinOnBundleClosed(NSString *bundle) {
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
#if MSBD_EXT15
// The TV desktop's traffic lights are the iPad's (Ext15Desktop.m). (No section header here: the crash map gives this code to Extend to External Display by
// name -- the rule for MSBExt15MakeWindowLights and the others in tools/crashmap-rules.txt --, not to the traffic lights' own switch.)
// Everything the lights do on the iPad starts from UIKit's hover (DMLightGroup -hover:), and the TV's window never gets one: the cursor there is a picture of
// ours. So there is ONE set of rules for both screens: a TV window's lights are built here from the iPad's own pieces (DMMakeLightDot in kLightCell cells on
// a DMLightGroup, at the TV's scale the way the bar's own lights take a Menu Bar Size), and the TV's cursor reports to every set of lights on the TV what the
// hover reports on the iPad: over any of the three all three show their symbols, the one under the cursor grows by Magnify Traffic Lights' rule and timings
// (0.16 s / 0.12 s out, 0.22 s back), a press lights them as a finger does (-down / -up; the bar's lights dim while pressed: DMLightCell).
@interface DMLightGroup (MSBExt15TV)
- (void)tvCursor:(BOOL)present at:(CGPoint)p;
@end
@implementation DMLightGroup (MSBExt15TV)
- (void)tvCursor:(BOOL)present at:(CGPoint)p {   // (-hover: for the TV's cursor: the same band round each light's cell, in the container's space)
    BOOL over = NO;
    if (present) {
        for (UIView *dot in self.dots) {
            UIView *cell = dot.superview ?: dot;
            CGRect r = [cell convertRect:cell.bounds toView:self.container];
            if (CGRectContainsPoint(CGRectInset(r, -2.0, -4.0), p)) { over = YES; break; }
        }
    }
    BOOL held = DMLightMagnifyTVCursor(self.container, over, p);
    self.lit = over || held;
}
@end
// A TV window's three lights: the view to put at the left of its title strip (height: the strip's). k: the TV's scale. greenOff: the window
// cannot go full screen (an app with its own TV scene): green greyed and inert, as the bar's is for a full-screen-only app.
UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff);
UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff) {
    if (!(k > 0.0)) k = 1.0;
    CGFloat cell = kLightCell * k, d = kLightDot * k;
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 3 * cell, height)];
    NSMutableArray<UIControl *> *cells = [NSMutableArray array];
    NSMutableArray<UIView *> *dots = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIControl *c = [[UIControl alloc] initWithFrame:CGRectMake(i * cell, 0, cell, height)];
        c.tag = i;
        UIImageView *glyph = nil;
        UIView *dot = DMMakeLightDot(i, NO, &glyph);   // (outward arrows: green takes this window to full screen)
        dot.bounds = CGRectMake(0, 0, d, d);   // (the dot and its symbol at the TV's scale, as DMLights -layoutSubviews sizes the bar's)
        dot.layer.cornerRadius = d / 2.0;
        glyph.frame = dot.bounds;
        glyph.image = [UIImage systemImageNamed:DMLightSymbolName(i, NO) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:7.0 * k weight:UIImageSymbolWeightHeavy]];
        dot.center = CGPointMake(cell / 2.0, height / 2.0);
        if (i == 2 && greenOff) {
            c.enabled = NO;
            dot.backgroundColor = [UIColor colorWithWhite:0.62 alpha:0.55];
            objc_setAssociatedObject(dot, kLightDisabledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            glyph.hidden = YES;
        }
        [c addSubview:dot];
        [v addSubview:c];
        [cells addObject:c]; [dots addObject:dot];
    }
    DMLightGroupAttach(v, cells, dots, nil);   // (always coloured, as the TV's windows were and as the bar's lights are; symbols on hover or press)
    return v;
}
// A TV window's lights are grey while another window is the TV's active one, as an inactive window's on the iPad: active() is asked at every look.
void MSBExt15LightsFollow(UIView *lights, BOOL (^active)(void)) {
    DMLightGroup *g = lights ? objc_getAssociatedObject(lights, kLightGroupKey) : nil;
    if (!g) return;
    objc_setAssociatedObject(g, &kExt15LightActiveKey, active, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [g apply];
}
void MSBExt15LightsRefresh(void) {   // (the TV's active window is another one)
    for (DMLightGroup *g in gLightGroups.allObjects) if (objc_getAssociatedObject(g, &kExt15LightActiveKey)) [g apply];
}
// Is `c`, a set of lights, shown inside `front` (the view of the TV desktop that is in front at the cursor: a window's box, the menu bar)?
static BOOL MSBExt15LightsShownIn(UIView *c, UIView *front) {
    if (!front || !c.window || ![c isDescendantOfView:front]) return NO;
    for (UIView *v = c; v; v = v.superview) { if (v.hidden || v.alpha < 0.01) return NO; if (v == front) break; }
    return YES;
}
// The TV's cursor at p (in `space`, the desktop's root view), with `front` in front there (nil: something else of the desktop, a menu, or the
// cursor is not on the TV): every set of lights on that screen is told, as -hover: is told on the iPad. Called at each frame of the cursor
// that moved; a set with nothing of the cursor's on it costs its screen check and one walk up to `front`.
void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p);
void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p) {
    UIScreen *screen = space.window.screen;
    if (!screen || screen == [UIScreen mainScreen]) return;   // (never the iPad's own lights: they have UIKit's hover)
    for (DMLightGroup *g in gLightGroups.allObjects) {
        UIView *c = g.container;
        if (!c.window || c.window.screen != screen) continue;
        BOOL present = MSBExt15LightsShownIn(c, front);
        [g tvCursor:present at:present ? [space convertPoint:p toView:c] : CGPointZero];
    }
}
// The light of one set whose cell holds p (0 red, 1 yellow, 2 green; -1: none, or that light is switched off): a click's target, by the cell
// as on the iPad (the light's own button, kLightCell wide and as tall as its bar).
NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p);
NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p) {
    DMLightGroup *g = lights ? objc_getAssociatedObject(lights, kLightGroupKey) : nil;
    for (UIView *dot in g.dots) {
        UIControl *cell = (UIControl *)dot.superview;
        if (![cell isKindOfClass:[UIControl class]] || !cell.enabled || cell.hidden) continue;
        if (CGRectContainsPoint(cell.bounds, [space convertPoint:p toView:cell])) return dot.tag - 300;
    }
    return -1;
}
// The cursor's button goes down at p (front as above) or comes up: the light under it is pressed for as long -- its group's own -down and
// -up (what a finger's or the pointer's touch runs on the iPad) and its cell highlighted. YES: a light was pressed / let go.
static __weak UIControl *gExt15LightPressed;
static __weak DMLightGroup *gExt15LightPressedGroup;
BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down);
BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down) {
    UIControl *was = gExt15LightPressed;
    DMLightGroup *wasGroup = gExt15LightPressedGroup;
    gExt15LightPressed = nil; gExt15LightPressedGroup = nil;
    if (was) { was.highlighted = NO; [wasGroup up]; }
    if (!down) return was != nil;
    UIScreen *screen = space.window.screen;
    if (!screen || screen == [UIScreen mainScreen]) return NO;
    for (DMLightGroup *g in gLightGroups.allObjects) {
        UIView *c = g.container;
        if (!c.window || c.window.screen != screen || !MSBExt15LightsShownIn(c, front)) continue;
        for (UIView *dot in g.dots) {
            UIControl *cell = (UIControl *)dot.superview;
            if (![cell isKindOfClass:[UIControl class]] || !cell.enabled || cell.hidden) continue;
            if (!CGRectContainsPoint(cell.bounds, [space convertPoint:p toView:cell])) continue;
            gExt15LightPressed = cell; gExt15LightPressedGroup = g;
            cell.highlighted = YES;
            [g down];
            return YES;
        }
    }
    return NO;
}
#endif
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
MSBD_WINDOW_CORE_SHARED void DMKeepCoveredByHand(UIView *v) {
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
// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMAppSizesSkipped(void) { return DMAppSizesSkipped(); }
#endif
MSBD_INTERNAL void MSBDWin_DMAttachOutsideTaps(void) { DMAttachOutsideTaps(); }
MSBD_INTERNAL void MSBDWin_DMEngineRaise(UIView *stage, NSString *why) { DMEngineRaise(stage, why); }
MSBD_INTERNAL void MSBDWin_DMGALightsContainerInert(UIView *c, BOOL inert) { DMGALightsContainerInert(c, inert); }
MSBD_INTERNAL UIView *MSBDWin_DMKeepCoveredActive(UIView *top) { return DMKeepCoveredActive(top); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredByHand(UIView *v) { DMKeepCoveredByHand(v); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredReset(void) { DMKeepCoveredReset(); }
MSBD_INTERNAL void MSBDWin_DMKeepCoveredTick(void) { DMKeepCoveredTick(); }
MSBD_INTERNAL UIColor *MSBDWin_DMLightColor(NSInteger i) { return DMLightColor(i); }
MSBD_INTERNAL DMLightGroup *MSBDWin_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
MSBD_INTERNAL void MSBDWin_DMLightGroupsRefresh(void) { DMLightGroupsRefresh(); }
MSBD_INTERNAL void MSBDWin_DMMWKeepMinSize(UIView *win) { DMMWKeepMinSize(win); }
MSBD_INTERNAL void MSBDWin_DMMWKeepStepRecord(UIView *win) { DMMWKeepStepRecord(win); }
MSBD_INTERNAL UIView *MSBDWin_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL UIView *MSBDWin_DMMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL void MSBDWin_DMOpenWindowMenu(UIButton *btn) { DMOpenWindowMenu(btn); }
MSBD_INTERNAL BOOL MSBDWin_DMPinHomeSkipped(void) { return DMPinHomeSkipped(); }
MSBD_INTERNAL BOOL MSBDWin_DMPinKeyKeepsAtHomeOnMain(NSString *pk) { return DMPinKeyKeepsAtHomeOnMain(pk); }
MSBD_INTERNAL NSString *MSBDWin_DMPinStageKeyForBundle(NSString *bundle) { return DMPinStageKeyForBundle(bundle); }
MSBD_INTERNAL void MSBDWin_DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide) { DMPinSyncAerial5Stage(stage, lightsFrame, hide); }
MSBD_INTERNAL void MSBDWin_DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { DMPinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMPostAppBridgeAction(NSString *bundleID, NSString *action) { DMPostAppBridgeAction(bundleID, action); }
#endif
MSBD_INTERNAL void MSBDWin_DMPublishWindowSizes(void) { DMPublishWindowSizes(); }
MSBD_INTERNAL void MSBDWin_DMRaiseStageForBundle(NSString *bundle) { DMRaiseStageForBundle(bundle); }
MSBD_INTERNAL void MSBDWin_DMRegisterTouchListeners(void) { DMRegisterTouchListeners(); }
MSBD_INTERNAL void MSBDWin_DMResignWindowedKeyboards(NSString *exceptBundle) { DMResignWindowedKeyboards(exceptBundle); }
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColor(BOOL dark) { return DMResizeGripColor(dark); }
MSBD_INTERNAL UIColor *MSBDWin_DMResizeGripColorFor(NSString *bundleID, BOOL dark) { return DMResizeGripColorFor(bundleID, dark); }
MSBD_INTERNAL void MSBDWin_DMRestyleWindowButtons(AXWindowView *w) { DMRestyleWindowButtons(w); }
MSBD_INTERNAL void MSBDWin_DMSendWindowSize(NSString *bundleID, CGSize size) { DMSendWindowSize(bundleID, size); }
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesFollow(void) { DMShowResizeHandlesFollow(); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForSMCard(UIView *card) { return DMShowResizeHandlesForSMCard(card); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesForStage(UIView *w) { return DMShowResizeHandlesForStage(w); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesInfo(void) { DMShowResizeHandlesInfo(); }
#endif
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesLoadPref(void) { DMShowResizeHandlesLoadPref(); }
MSBD_INTERNAL void MSBDWin_DMShowResizeHandlesSyncSMCards(void) { DMShowResizeHandlesSyncSMCards(); }
MSBD_INTERNAL BOOL MSBDWin_DMShowResizeHandlesTickNeeded(void) { return DMShowResizeHandlesTickNeeded(); }
MSBD_INTERNAL void MSBDWin_DMTitleTapAttach(UIView *bar, int kind) { DMTitleTapAttach(bar, kind); }
MSBD_INTERNAL void MSBDWin_DMTitleTapSettingChanged(void) { DMTitleTapSettingChanged(); }
MSBD_INTERNAL UIView *MSBDWin_DMWindowPinActiveStage(UIView *top) { return DMWindowPinActiveStage(top); }
MSBD_INTERNAL void MSBDWin_DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop) { DMWindowPinApplyZetsuLevels(ordered, unpinnedTop); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) { return DMWindowPinBlocksUnpinnedNativePoint(layer, layerPoint); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowPinHasVisibleStageOnEngine(void) { return DMWindowPinHasVisibleStageOnEngine(); }
MSBD_INTERNAL DMRow *MSBDWin_DMWindowPinMenuRow(NSString *barKey, BOOL otherBar) { return DMWindowPinMenuRow(barKey, otherBar); }
MSBD_INTERNAL void MSBDWin_DMWindowPinOnBundleClosed(NSString *bundle) { DMWindowPinOnBundleClosed(bundle); }
MSBD_INTERNAL void MSBDWin_DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen) { DMWindowPinOnKeyLifecycle(key, closedOrQuit, enteredFullScreen); }
MSBD_INTERNAL void MSBDWin_DMWindowPinSyncNative(void) { DMWindowPinSyncNative(); }
MSBD_INTERNAL void MSBDWin_DMWindowPinTick(void) { DMWindowPinTick(); }
MSBD_INTERNAL __typeof__(gDMShowHandlesSMCardFn) *MSBDWin_gDMShowHandlesSMCardFn_ref(void) { return &gDMShowHandlesSMCardFn; }
MSBD_INTERNAL __typeof__(gGALightsInert) *MSBDWin_gGALightsInert_ref(void) { return &gGALightsInert; }
MSBD_INTERNAL __typeof__(gLightGroups) *MSBDWin_gLightGroups_ref(void) { return &gLightGroups; }
MSBD_INTERNAL __typeof__(gLightMagnify) *MSBDWin_gLightMagnify_ref(void) { return &gLightMagnify; }
MSBD_INTERNAL __typeof__(gLightTapStays) *MSBDWin_gLightTapStays_ref(void) { return &gLightTapStays; }
MSBD_INTERNAL __typeof__(gSMAppleHandles) *MSBDWin_gSMAppleHandles_ref(void) { return &gSMAppleHandles; }
MSBD_INTERNAL __typeof__(gSMStripSwipe) *MSBDWin_gSMStripSwipe_ref(void) { return &gSMStripSwipe; }
MSBD_INTERNAL __typeof__(gStyleMilkyWay) *MSBDWin_gStyleMilkyWay_ref(void) { return &gStyleMilkyWay; }
MSBD_INTERNAL __typeof__(gTintGrips) *MSBDWin_gTintGrips_ref(void) { return &gTintGrips; }
MSBD_INTERNAL __typeof__(kLightGroupKey) *MSBDWin_kLightGroupKey_ref(void) { return &kLightGroupKey; }
MSBD_INTERNAL __typeof__(kMWDragStartSizeKey) *MSBDWin_kMWDragStartSizeKey_ref(void) { return &kMWDragStartSizeKey; }
MSBD_INTERNAL __typeof__(kMWDragTopLeftKey) *MSBDWin_kMWDragTopLeftKey_ref(void) { return &kMWDragTopLeftKey; }
MSBD_INTERNAL __typeof__(kMWGripKey) *MSBDWin_kMWGripKey_ref(void) { return &kMWGripKey; }
MSBD_INTERNAL __typeof__(kMWMinToldKey) *MSBDWin_kMWMinToldKey_ref(void) { return &kMWMinToldKey; }
