// MSBDBarAutoHide.x -- the menu bar module (M04), one of its unit files: the auto-hiding status bar (pointer, step 2: only the title bar slides, the
// orientation turn) and BarReveal. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files share is in
// MSBDMenuBarInternal.h.
#define MSBD_MENU_BAR_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <NetworkExtension/NetworkExtension.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <ptrauth.h>
#include <pthread.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach-o/dyld.h>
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
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDCrashReporter.h"
#define MSBD_CORE_MONOLITH_TU 1
#import "MSBDNativeWindowFinder.h"
#undef MSBD_CORE_MONOLITH_TU
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#define MSBD_DMROWSHOST_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#import "MSBDPublishedExports.h"
#include "BarUnlock.h"
#include "OverlayClose.h"
#include "TouchReplay.h"
#include "StartupAssertion.h"
#include "TitleBarRule.h"
#include "WindowMinSize.h"
#include "SMWindowKey.h"
#include "../common/CrossPartAPI.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#include "../common/VersionGate.h"
#include "../common/WelcomeRule.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#include "../common/EngineBuilds.h"
#include "../common/MacPointerActive.h"
#include "../common/MacPointerStatus.h"
#include "../common/MacResizeCursor.h"
#include "../common/PointerAnim.h"
#include "../common/StageManagerAvailable.h"
#include "../common/SettingsRoot.h"
#include "../common/AlertQueue.h"
#include "../common/CCController.h"
#include "../common/Hypervisor.h"
#include "../common/ReduceMotion.h"
#include "../common/MenuFeel.h"   // (a menu opens at once, a picked row blinks -- plain C, tools/test-menufeel.sh)
#include "../common/ShotMode.h"
#include "../common/OtherTweaks.h"
#include "../common/UpdateCheck.h"
#include "../common/VPNRespring.h"
#include "../common/GuidedAccess.h"
#include "../common/AXText.h"
#include "../common/FocusLock.h"
#include "../common/MenuKeys.h"
#include "../common/BarBackground.h"
#include "../common/DesktopCheck.h"
#include "../common/Relaunch.h"
#include "../common/SSHSwitch.h"
#include "../common/BatteryInside.h"
#include "../common/BatteryMenu.h"
#include "../common/SleepGuard.h"
#include "../common/FinderFolders.h"
#include "../common/HomeFolderRule.h"
#include "../common/BatteryHealthLink.h"
#include "../common/ScrollTurn.h"
#include "../common/NativeTurn.h"
#include "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/DotsNotch.h"
#include "../common/MacCardLook.h"
#include "../common/AppMenuRules.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/TapRule.h"
#include "../common/EditMenuRule.h"
#include "../common/EditMenuRoom.h"
#include "../common/MenuStrip.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/BarReveal.h"
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
// ---- Intra-module forward declarations ----
static CGPoint gSBFakePointer;
static BOOL DMAutoHideActive(void);
static BOOL DMAutoHideHandlePointerPull(void);
static void DMAutoHideRefreshTimerIfStarted(void);
static void DMAutoHideDebugInfo(void);
static BOOL DMBarRevealPointerPull(void);
static void DMBarRevealInit(void);
static void DMAutoHideAfterRetile(void);
static CGFloat DMMenuBarStockHeight(void);
static void DMAutoHideNoteFrame(UIView *stage);
static void DMAutoHideTVApply(NSString *why);
static CGFloat DMMenuBarStockHeight(void);   // (iOS's own height of that bar, the size left out: 24 / 20 -- 0 before it is read)
static void DMAutoHideNoteFrame(UIView *stage);   // (after we set a moved-down window's frame ourselves: not the engine's doing)   // (how far the auto-hiding status bar has moved a window down right now: 0 normally)
// ===== Auto-hiding status bar (M1 pipeline 2026-09-24; requirement: macOS "Automatically hide and show the menu bar", POINTER ONLY) =========================
// Settings > Status Bar > "Automatically Hide and Show the Status Bar" (off by default: then nothing here does anything). Only while a trackpad or mouse
// is attached (without one the bar always shows) and never on the Lock Screen or Cover Sheet. Hidden, the bar is moved up off the screen (a
// translation of each status bar copy -- SpringBoard animates their alpha and turns them, never moves them). Pushing the pointer against the top edge
// shows it (the pointer's Cover Sheet pull-down recogniser is where that push is seen; with auto-hide on it shows our bar instead, like macOS);
// when the pointer has left the bar and no menu is open, it hides again after a moment. Tiles gain the 24 pt (DMTopLimit 0), windows touching the
// top edge move down with the bar and back (a translation of the window view only -- no scene resize; reversible mid-way). The hide/show code
// (DMStatusBarSetHidden) is shared with a future "long press hides the bar" option.
static CFTimeInterval gAutoHideReadAt = -10;
static BOOL DMAutoHidePref(void) {
    static BOOL on = NO;
    if (CACurrentMediaTime() - gAutoHideReadAt > 1.0) {
        gAutoHideReadAt = CACurrentMediaTime(); on = NO;
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("autoHideStatusBar"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue(v); CFRelease(v); }
    }
    return on && !gStockBar;   // (the stock status bar never hides)
}
MSBD_MENU_BAR_SHARED BOOL DMAutoHideLayout(void) { return DMAutoHidePref() && (gDMPointerAttached || (gSBFakePointer.y >= 0 && DMTestFlag("/tmp/macstatusbar-debug"))); }   // (debug: a ptrfake_ stand-in pointer counts as attached, for tests without a real one)   // tiles use the top 24 pt (not tied to the Lock Screen: no re-tile at each lock/unlock)
static BOOL DMAutoHideActive(void) {   // the bar may hide right now
    if (!DMAutoHideLayout()) return NO;
    id lm = DMSBManager("SBLockScreenManager");
    return !DMLockUp(lm);
}
// Our menu bar's height on the iPad's own screen (common/MenuBarHeight.h, Mac-tested): iOS's status bar height there -- 24 pt on Face ID iPads, 20 pt
// on Home-button iPads. 1.7.1 item 14: the window geometry took 24 everywhere, so on Home-button iPads windows and tiles started 3-4 pt below the
// bar. Read from a status bar copy on the main screen -- its visual provider's +height (type-checked), else the copy's own height -- and kept once
// known (an iPad's bar does not change); 24 until then, the geometry as it was. Face ID iPads: 24, every number below as before.
// (Menu Bar Size, 1.7.3: at Medium and Large the provider's +height is the size's -- DMBarSizeInit below --, so this reads 30 / 37 pt; until a bar is
//  known, the size's height instead of 24)
MSBD_MENU_BAR_SHARED CGFloat gDMMenuBarH = 0;
MSBD_MENU_BAR_SHARED void DMSyncDockMenuBarState(void);
MSBD_MENU_BAR_SHARED CGFloat gDMMenuBarStockH = 0;        // (iOS's own height of that bar, the size left out: 24 / 20 -- what the size added is gDMMenuBarH less this)
MSBD_MENU_BAR_SHARED __thread int gDMBarStockDepth = 0;   // (Menu Bar Size: while > 0 the providers give iOS's own +height, on this thread only -- DMBarSizeHeightFor)
MSBD_MENU_BAR_SHARED __thread int gDMBarAskExternal = 0;   // (Menu Bar Size per display: while > 0 a bar's height is asked for a scene on another display, on this thread only -- the MenuBarSizeManager hooks, R6)
static CGFloat DMMenuBarUnknownHeight(void) { return MSBDMenuBarSizeHeight(gDMBarSize, kMSBDMenuBarDefault); }
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarHeight(void) {
    if (gDMMenuBarH > 0 || ![NSThread isMainThread]) return gDMMenuBarH > 0 ? gDMMenuBarH : DMMenuBarUnknownHeight();
    SEL vs = NSSelectorFromString(@"visualProvider"), hs = NSSelectorFromString(@"height");
    for (NSHashTable *copies in @[gCopies ?: [NSHashTable weakObjectsHashTable], gAllBarCopies ?: [NSHashTable weakObjectsHashTable]]) for (UIView *fg in copies.allObjects) {
        if (!fg.window || fg.window.screen != [UIScreen mainScreen]) continue;
        id bar = fg.superview, vp = nil; double provided = 0;
        Method vm = bar ? class_getInstanceMethod(object_getClass(bar), vs) : NULL;
        if (vm && !strcmp(method_getTypeEncoding(vm) ?: "", "@16@0:8")) vp = ((id (*)(id, SEL))objc_msgSend)(bar, vs);
        Class vc = vp ? object_getClass(vp) : Nil;
        Method hm = vc ? class_getClassMethod(vc, hs) : NULL;
        if (hm && !strcmp(method_getTypeEncoding(hm) ?: "", "d16@0:8")) {
            provided = ((double (*)(id, SEL))objc_msgSend)((id)vc, hs);
            gDMBarStockDepth++;
            gDMMenuBarStockH = ((double (*)(id, SEL))objc_msgSend)((id)vc, hs);   // (the same provider, the size left out)
            gDMBarStockDepth--;
        }
        double h = MSBDMenuBarHeightOf(provided, fg.bounds.size.height);
        if (h <= 0) continue;
        gDMMenuBarH = h;
        if (!(gDMMenuBarStockH > 0)) gDMMenuBarStockH = h;   // (no provider read: the bar's own height, nothing added)
        DMLog([NSString stringWithFormat:@"[menubar] the menu bar is %.1f pt tall on this iPad (%@; Menu Bar Size %@; iOS's own %.1f)", h, provided > 0 ? [NSString stringWithFormat:@"iOS's %@", NSStringFromClass(vc)] : @"its laid-out height",
               gDMBarSize == MSBDMenuBarLarge ? @"Large" : gDMBarSize == MSBDMenuBarMedium ? @"Medium" : @"Small", gDMMenuBarStockH]);
        DMSyncDockMenuBarState();
        return h;
    }
    return DMMenuBarUnknownHeight();
}
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarKnownHeight(void) { return gDMMenuBarH; }
__attribute__((visibility("default"))) double MSBDMenuBarHeightNow(void) { return gStockBar ? -1.0 : DMMenuBarHeight(); }   // (the Dock part: a side Dock keeps off the bar, Settings > Dock > Position)
static CGFloat DMMenuBarStockHeight(void) { return gDMMenuBarStockH; }

// ---- step 2: only the title bar slides (Aerial 5.0 and 3.0, MilkyWay4 and Zetsu) ----
// With these engines a window at the top stays completely still when the bar shows: only its title bar (traffic lights, drag strip) slides down the
// bar's height with the bar, in lockstep, covering the app's top strip for a moment, and back up when the bar hides. The status bar's window is kept
// above the windows while auto-hide gives them the top edge (DMAutoHideKeepBarAbove), so the bar covers the title bar's old place.
// Aerial 5.0: the title bar is drawn by the window's background view (ours); a copy of its top strip slides with our lights over the app.
// MilkyWay4: its own title bar view slides (its buttons and drag area move with it: touches follow a view's transform).
static const void *kSBTitleShiftKey = &kSBTitleShiftKey, *kSBTitleCoverKey = &kSBTitleCoverKey, *kSBPartFrameKey = &kSBPartFrameKey;
static BOOL DMAutoHideTitleOnly(void) { return DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay || DMActiveEngine() == DMEngineZetsu; }
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideTitleShiftOf(UIView *stage) { return stage ? [objc_getAssociatedObject(stage, kSBTitleShiftKey) doubleValue] : 0.0; }
static CGRect DMAutoHideCoverFrame(UIView *st, UIView **bgOut) {   // Aerial 5.0: the title strip of the window's background view
    UIView *bg = nil; for (UIView *v in st.subviews) if ([v.accessibilityIdentifier isEqualToString:@"MSB"]) { bg = v; break; }
    UIView *inner = DMStageInnerView(st);
    if (bgOut) *bgOut = bg;
    if (!bg || !inner) return CGRectNull;
    return CGRectMake(bg.frame.origin.x, inner.frame.origin.y - kStageBarHeight, bg.frame.size.width, kStageBarHeight);
}
static NSArray<UIView *> *DMAutoHideTitleParts(UIView *st, BOOL create) {
    NSMutableArray *parts = [NSMutableArray array];
    if (DMActiveEngine() == DMEngineMilkyWay) {
        UIView *bar = nil; @try { bar = [st valueForKey:@"titleBar"]; } @catch (id e) {}
        if ([bar isKindOfClass:[UIView class]]) [parts addObject:bar];
        return parts;
    }
    if (DMActiveEngine() == DMEngineZetsu) {   // Zetsu: its title bar (ZetsuMenu), which holds our lights
        UIView *menu = nil; @try { menu = [DMZetsuController((UIWindow *)st) valueForKey:@"menu"]; } @catch (id e) {}
        if ([menu isKindOfClass:[UIView class]]) [parts addObject:menu];
        return parts;
    }
    if (!DMA5MacGeometry()) {   // Aerial 3.0: its own title strip (the drag area and the bar drawn under it, both across the top 24 pt) and our lights
        for (UIView *v in st.subviews) {
            // (its own place: without the slide we may have given it)
            if (v.hidden || fabs(v.frame.origin.y - v.transform.ty) > 0.5 || fabs(v.frame.size.height - kStageBarHeight) > 1.0 || v.frame.size.width < st.bounds.size.width - 1.0) continue;
            [parts addObject:v];
        }
        // Aerial 3.0's strip views take no touches themselves (the stage under them does), so over the app's top strip a touch fell through to
        // the app: a clear catcher of ours slides with them and keeps those touches in the window (its drag works from there).
        UIView *catcher = objc_getAssociatedObject(st, kSBTitleCoverKey);
        if (!catcher && create) {
            catcher = [[UIView alloc] initWithFrame:CGRectMake(0, 0, st.bounds.size.width, kStageBarHeight)];
            catcher.backgroundColor = [UIColor colorWithWhite:0 alpha:0.011]; catcher.userInteractionEnabled = YES; catcher.hidden = YES;
            SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
            if ([catcher.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(catcher.layer, opaque, YES);
            UIView *inner3 = DMStageInnerView(st);
            if (inner3) [st insertSubview:catcher aboveSubview:inner3]; else [st addSubview:catcher];
            objc_setAssociatedObject(st, kSBTitleCoverKey, catcher, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (catcher) {
            if (fabs(catcher.bounds.size.width - st.bounds.size.width) > 0.5) { CGAffineTransform t = catcher.transform; catcher.transform = CGAffineTransformIdentity; catcher.frame = CGRectMake(0, 0, st.bounds.size.width, kStageBarHeight); catcher.transform = t; }
            [parts addObject:catcher];
        }
        UIView *lights3 = objc_getAssociatedObject(st, kStageLightsKey);
        if (lights3) { [parts addObject:lights3]; if (catcher && lights3.superview == st) [st bringSubviewToFront:lights3]; }
        return parts;
    }
    UIView *cover = objc_getAssociatedObject(st, kSBTitleCoverKey), *bg = nil;
    CGRect cf = DMAutoHideCoverFrame(st, &bg);
    if (!cover && create && !CGRectIsNull(cf)) {
        cover = [[UIView alloc] initWithFrame:cf];
        cover.userInteractionEnabled = YES;   // (touches on the slid title bar are the window's: they must not reach the app below it)
        cover.hidden = YES;
        [st insertSubview:cover aboveSubview:DMStageInnerView(st)];
        objc_setAssociatedObject(st, kSBTitleCoverKey, cover, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (cover && bg) {
        cover.backgroundColor = bg.backgroundColor;
        cover.layer.cornerRadius = bg.layer.cornerRadius; cover.layer.cornerCurve = kCACornerCurveContinuous;
        cover.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        [parts addObject:cover];
    }
    UIView *lights = objc_getAssociatedObject(st, kStageLightsKey);
    if (lights) [parts addObject:lights];
    return parts;
}
MSBD_MENU_BAR_SHARED void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated) {
    CGFloat cur = DMAutoHideTitleShiftOf(st);
    if (fabs(want - cur) < 0.25) return;
    NSArray<UIView *> *parts = DMAutoHideTitleParts(st, want > 0);
    UIView *cover = objc_getAssociatedObject(st, kSBTitleCoverKey);
    if (want > 0 && DMActiveEngine() != DMEngineAerial) for (UIView *p in parts) if (p.superview) [p.superview bringSubviewToFront:p];   // (over the app's content)
    if (want > 0 && cover && !DMA5MacGeometry()) cover.hidden = NO;   // (Aerial 3.0's clear catcher)
    else if (want > 0 && cover) {   // (its place and look first, then shown under the title bar's old place)
        CGRect cf = DMAutoHideCoverFrame(st, NULL);
        if (!CGRectIsNull(cf) && cover.hidden) { [UIView performWithoutAnimation:^{ cover.transform = CGAffineTransformIdentity; cover.frame = cf; cover.transform = CGAffineTransformMakeTranslation(0, cur); }]; }
        cover.hidden = NO;
    }
    objc_setAssociatedObject(st, kSBTitleShiftKey, want > 0 ? @(want) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMTestFlag("/tmp/macstatusbar-debug")) { NSMutableString *pl = [NSMutableString string]; for (UIView *p in parts) [pl appendFormat:@" %@%@", NSStringFromClass([p class]), NSStringFromCGRect(p.frame)]; DMLog([NSString stringWithFormat:@"[autohide] %@ title parts ->%.0f:%@", DMStageBundle(st), want, pl]); }
    void (^apply)(void) = ^{
        for (UIView *p in parts) {
            p.transform = CGAffineTransformMakeTranslation(0, want);
            objc_setAssociatedObject(p, kSBPartFrameKey, want > 0 ? [NSValue valueWithCGRect:p.frame] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    };
    void (^done)(BOOL) = ^(BOOL finished) { if (DMAutoHideTitleShiftOf(st) == 0) cover.hidden = YES; };
    if (animated) [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:apply completion:done];
    else { [UIView performWithoutAnimation:apply]; done(YES); }
    if (want > 0 && !objc_getAssociatedObject(st, kSBBakeKey)) {   // (a drag of the slid title bar: see DMAutoHideBake)
        DMShiftBakeRecognizer *r = [[DMShiftBakeRecognizer alloc] initWithTarget:nil action:nil];
        r.cancelsTouchesInView = NO; r.delaysTouchesBegan = NO; r.delaysTouchesEnded = NO; r.delegate = r;
        [st addGestureRecognizer:r];
        objc_setAssociatedObject(st, kSBBakeKey, r, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// An engine laying its title bar out again (MilkyWay does, on its own layout passes) puts it back at its old place on screen: slid down again.
static void DMAutoHideKeepTitlesDown(void) {
    for (UIView *st in DMAerialStages()) {
        CGFloat shift = DMAutoHideTitleShiftOf(st);
        if (shift == 0) continue;
        for (UIView *p in DMAutoHideTitleParts(st, NO)) {
            if ([p.layer animationForKey:@"transform"] || [p.layer animationForKey:@"position"]) continue;
            if (fabs(p.transform.ty - shift) > 0.25) p.transform = CGAffineTransformMakeTranslation(0, shift);
            NSValue *was = objc_getAssociatedObject(p, kSBPartFrameKey);
            if (was && fabs(p.frame.origin.y - was.CGRectValue.origin.y) > 0.5 && fabs(p.frame.origin.y + shift - was.CGRectValue.origin.y) < 0.5) {
                CGRect f = p.frame; f.origin.y += shift; p.frame = f;   // (re-laid at its old place: down again)
            }
            // an engine putting the app's content above the slid title bar again (Zetsu does after its options menu): the title bar back on top
            if (p != objc_getAssociatedObject(st, kSBTitleCoverKey) && p.superview && p.superview.subviews.lastObject != p && DMActiveEngine() != DMEngineAerial) [p.superview bringSubviewToFront:p];
            if (p == objc_getAssociatedObject(st, kSBTitleCoverKey) && DMA5MacGeometry()) {   // the window was resized: the copy follows its width
                CGRect cf = DMAutoHideCoverFrame(st, NULL);
                if (!CGRectIsNull(cf)) { cf.origin.y += shift; if (!CGRectEqualToRect(p.frame, cf)) p.frame = cf; }
            }
            objc_setAssociatedObject(p, kSBPartFrameKey, [NSValue valueWithCGRect:p.frame], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}
// The status bar's window above the windows while auto-hide gives them the top edge (SpringBoard keeps it below them: a window at the top edge
// would cover the bar). Hidden, the bar has nothing there to touch or see, so touches still reach the windows.
static const void *kSBRaisedFromKey = &kSBRaisedFromKey;
static void DMAutoHideKeepBarAbove(BOOL on) {
    UIWindow *layer = DMActiveEngine() == DMEngineZetsu ? nil : DMWindowLayer();
    CGFloat above = MAX(layer ? layer.windowLevel : 0.0, DMActiveEngine() == DMEngineZetsu ? kZetsuFrontLevel : 0.0) + 0.5;
    for (UIView *b in DMStatusBarsToMove()) {
        UIWindow *w = b.window;
        if (!w || !DMSBIs(NSStringFromClass([w class]), "UIStatusBarWindow")) continue;
        NSNumber *from = objc_getAssociatedObject(w, kSBRaisedFromKey);
        if (on && w.windowLevel < above) {
            if (!from) objc_setAssociatedObject(w, kSBRaisedFromKey, @(w.windowLevel), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            w.windowLevel = above;
            DMLog([NSString stringWithFormat:@"[autohide] status bar window raised to %.1f (above the windows)", above]);
        } else if (!on && from) {
            if (fabs(w.windowLevel - above) < 0.01 || w.windowLevel > from.doubleValue) w.windowLevel = from.doubleValue;
            objc_setAssociatedObject(w, kSBRaisedFromKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMLog([NSString stringWithFormat:@"[autohide] status bar window back to %.1f", from.doubleValue]);
        }
    }
}
// Moves the windows touching the top edge down by the bar's height (show) or back (hide). Also used after Fit places windows afresh while the bar shows.
static void DMStatusBarMoveWindows(BOOL show, CGFloat h, BOOL animated) {
    DMAutoHideSMSlideBars(show, h, animated);   // (1.8.8.4, engine parity: our Stage Manager engine's windows, whose title bars slide as below)
    // (a window "touches the top" above 23 -- one point under a 24 pt bar --, at Medium and Large above the bar's own height less 1: 1.7.3)
    const CGFloat touching = MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight()) - 1.0;
    NSMutableArray *stages = [NSMutableArray array];
    BOOL titleOnly = DMAutoHideTitleOnly();
    NSUInteger titles = 0;
    for (UIView *st in DMAerialStages()) {
        if (titleOnly) {   // step 2: the window stays, its title bar slides (a window left moved down from before is put back first)
            if (DMAutoHideShiftOf(st) > 0) DMAutoHideUnshift(st);
            CGFloat top = st.frame.origin.y, cur = DMAutoHideTitleShiftOf(st);
            CGFloat want = !st.hidden && !DMStageMinimized(st) ? MSBDBarAHTitleSlide(top, h, touching, show) : 0.0;   // (BarAutoHide.h: every engine's slide)
            if (fabs(want - cur) < 0.25) continue;
            if (want > 0 && [objc_getAssociatedObject(st, kStageGestureKey) boolValue]) continue;   // (not mid-drag)
            DMAutoHideSetTitleShift(st, want, animated);
            titles++;
            continue;
        }
        if (st.hidden || DMStageMinimized(st)) continue;
        CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
        CGFloat top = st.frame.origin.y - shift;   // (its own place, without our shift)
        CGFloat want = show && top < touching ? MAX(0.0, h - top) : 0.0;
        if (fabs(want - shift) < 0.25) continue;
        if (show && [st.layer animationKeys].count && ![st.layer animationForKey:@"transform"]) continue;   // (being placed or turned right now: next time)
        BOOL busy = NO;   // (not while the user drags or resizes it: its title bar or handle is in use)
        NSMutableArray *views = [NSMutableArray arrayWithObject:st];
        for (NSUInteger k = 0; k < views.count && k < 60 && !busy; k++) {
            UIView *v = views[k];
            for (UIGestureRecognizer *g in v.gestureRecognizers) if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) { busy = YES; break; }
            if (k < 12) [views addObjectsFromArray:v.subviews];
        }
        if (!busy) [stages addObject:st];
    }
    if (titles) DMLog([NSString stringWithFormat:@"[autohide] %lu title bars %@", (unsigned long)titles, show ? @"slid down with the bar" : @"slid back up"]);
    if (!stages.count) return;
    void (^move)(void) = ^{
        for (UIView *st in stages) {
            CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue], top = st.frame.origin.y - shift;
            CGFloat want = show && top < touching ? MAX(0.0, h - top) : 0.0;
            st.transform = CGAffineTransformTranslate(st.transform, 0, want - shift);
            objc_setAssociatedObject(st, kSBShiftKey, want > 0 ? @(want) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(st, kSBShiftTyKey, want > 0 ? @(st.transform.ty) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(st, kSBShiftFrameKey, want > 0 ? [NSValue valueWithCGRect:st.frame] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (want == 0) DMAutoHideDropBakeRecognizer(st);
            if (want > 0 && !objc_getAssociatedObject(st, kSBBakeKey)) {
                DMShiftBakeRecognizer *r = [[DMShiftBakeRecognizer alloc] initWithTarget:nil action:nil];
                r.cancelsTouchesInView = NO; r.delaysTouchesBegan = NO; r.delaysTouchesEnded = NO; r.delegate = r;
                [st addGestureRecognizer:r];
                objc_setAssociatedObject(st, kSBBakeKey, r, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    };
    if (animated) [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:move completion:nil];
    else [UIView performWithoutAnimation:move];
    DMLog([NSString stringWithFormat:@"[autohide] %lu windows %@", (unsigned long)stages.count, show ? @"moved down with the bar" : @"moved back up"]);
}
static CGFloat DMStatusBarHeightForMove(void) {
    CGFloat h = DMMenuBarHeight();   // (at least the bar's height: 24 pt, 20 on Home-button iPads)
    for (UIView *b in DMStatusBarsToMove()) h = MAX(h, MIN(40.0, b.bounds.size.height));
    return h;
}
// While the bar is hidden, a 6 pt strip stays along the top edge, in a window of its own just above the windows' layer (the status bar's own window
// is below the windows): a finger swipe down from the top edge lands on it -- as it would on the bar -- instead of on a window's title bar there, so
// Notification Center / Control Center come down as usual (starting on a window's title bar, the pull began and then sprang back: seen). The strip
// does nothing itself; the pointer never needs it (at the edge the bar comes back).
static UIWindow *gSBEdgeWindow = nil;
static UIView *gSBEdgeStrip = nil;
static UIView *DMEdgeWindowHitTest(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    if (!gSBEdgeStrip || gSBEdgeStrip.hidden || !gSBHidden) return nil;
    CGPoint q = [(UIView *)self convertPoint:p toView:gSBEdgeStrip];
    return [gSBEdgeStrip pointInside:q withEvent:e] ? gSBEdgeStrip : nil;
}
MSBD_MENU_BAR_SHARED BOOL DMEdgeStripAtScreenPoint(CGPoint p) {   // (a point in the strip now: its touches are the top edge's pulls, 1.7.4 item 17)
    if (!gSBEdgeWindow || gSBEdgeWindow.hidden || !gSBEdgeStrip || gSBEdgeStrip.hidden || !gSBHidden) return NO;
    return CGRectContainsPoint([gSBEdgeStrip convertRect:gSBEdgeStrip.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace], p);
}
// The strip's place: the screen's top 6 pt as the screen is turned now, in the strip window's own space. On iPadOS 16 this window class keeps its
// native portrait frame and bounds and lies turned on the screen (DMMenuHost), so the window's own top (y 0..6 across its bounds) was a SIDE edge in
// landscape: on the iPad 2 in orientation 3 the strip took every touch on the screen's left 6 pt while the bar was hidden, and the top edge had none
// (hitwin, 1.7.3 device pass). UIKit knows how the window lies on the screen (the menus convert through the screen's space the same way). Placed
// when the strip comes on and again on every auto-hide tick while the bar is hidden: SpringBoard turns the window only once it is shown, and a turn
// of the screen moves the edge.
static void DMEdgeStripPlace(void) {
    if (!gSBEdgeWindow || !gSBEdgeStrip) return;
    UIScreen *s = [UIScreen mainScreen];
    CGRect r = [gSBEdgeWindow convertRect:CGRectMake(0, 0, s.bounds.size.width, 6.0) fromCoordinateSpace:s.coordinateSpace];
    if (CGRectIsNull(r) || r.size.width < 1.0 || r.size.height < 1.0) return;
    CGRect f = gSBEdgeStrip.frame;
    if (fabs(r.origin.x - f.origin.x) <= 0.25 && fabs(r.origin.y - f.origin.y) <= 0.25 && fabs(r.size.width - f.size.width) <= 0.25 && fabs(r.size.height - f.size.height) <= 0.25) return;
    gSBEdgeStrip.frame = r;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] top-edge touch strip placed: %@ in its window, %@ on the screen", NSStringFromCGRect(r), NSStringFromCGRect([gSBEdgeStrip convertRect:gSBEdgeStrip.bounds toCoordinateSpace:s.coordinateSpace])]);
}
static void DMAutoHideTouchStrip(BOOL on) {
    if (DMTestFlag("/tmp/msb-nostrip")) on = NO;   // (debug: without the strip)
    if (on && !gSBEdgeWindow) {
        @try {
            Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
            SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
            if (!base || ![base instancesRespondToSelector:initRole]) return;
            Class sub = objc_getClass("MSBEdgeWindow");
            if (!sub) {
                sub = objc_allocateClassPair(base, "MSBEdgeWindow", 0);
                class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMEdgeWindowHitTest, "@@:{CGPoint=dd}@");
                objc_registerClassPair(sub);
            }
            UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarTopEdge"); DMSnapInvalidate();
            w.backgroundColor = [UIColor clearColor];
            w.hidden = YES;
            UIView *strip = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w.bounds.size.width, 6.0)];   // (its place: DMEdgeStripPlace)
            strip.backgroundColor = [UIColor colorWithWhite:0 alpha:0.011];   // (not quite clear: the render server then counts it as there)
            SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
            if ([strip.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(strip.layer, opaque, YES);
            [w addSubview:strip];
            { static DMPtrStripHover *sink; if (!sink) sink = [DMPtrStripHover new]; [strip addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:sink action:@selector(hover:)]]; }   // (1.8.7, PointerRegion.h)
            gSBEdgeWindow = w; gSBEdgeStrip = strip;
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[autohide] top-edge window: exception %@", e]); return; }
    }
    if (!gSBEdgeWindow) return;
    if (on) {
        UIWindow *layer = DMActiveEngine() == DMEngineZetsu ? nil : DMWindowLayer();
        gSBEdgeWindow.windowLevel = MAX(layer ? layer.windowLevel + 1.0 : 0.0, kMenuWindowLevel - 5.0);
    }
    gSBEdgeWindow.hidden = !on;
    if (on) DMEdgeStripPlace();
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] top-edge touch strip %@ (window level %.0f, %@ in its window, %@ on the screen)", on ? @"on" : @"off", gSBEdgeWindow.windowLevel, NSStringFromCGRect(gSBEdgeStrip.frame), NSStringFromCGRect([gSBEdgeStrip convertRect:gSBEdgeStrip.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])]);
}
static void DMStatusBarSetHidden(BOOL hide, NSString *why) {
    if (hide == gSBHidden) return;
    DMAutoHideTouchStrip(hide);
    gSBHidden = hide;
    if (!hide) gSBRevealedAt = CACurrentMediaTime();
    NSArray *bars = DMStatusBarsToMove();
    CGFloat h = DMStatusBarHeightForMove();
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:^{
        for (UIView *b in bars) DMStatusBarApplyOffset(b, hide ? -h : 0.0, YES);
    } completion:nil];
    // windows: moved down only while auto-hide gives them the top 24 pt (otherwise they are below the bar anyway: nothing to move)
    // windows: moved down only while the bar may hide (on the Lock Screen / Cover Sheet the windows are left exactly as they are: moving them there
    // made SpringBoard close a Notification Center being pulled down; seen)
    if (DMAutoHideActive() || hide) DMStatusBarMoveWindows(!hide && DMAutoHideLayout(), h, YES);
    DMSyncDockMenuBarState();
    DMLog([NSString stringWithFormat:@"[autohide] status bar %@ (%@; %lu bar copies)", hide ? @"hidden" : @"shown", why, (unsigned long)bars.count]);
}
// 1.8.7 row 14: the menu bar of another display hides by its own setting and pointer (common/BarAutoHide.h).
// The TV's screen: the one SpringBoard's window scene on it uses (DMDispDesktopScreen, S1). Its setting: autoHideStatusBar in the msb part for that display,
// the iPad's until changed for it (the stock status bar never hides).
static UIScreen *DMAutoHideTVScreen(void) { NSString *k = DMTVBarDisplayKey(); return k ? DMDispDesktopScreen(k, DMDispScreens()) : nil; }
static BOOL DMAutoHideTVSetting(UIScreen *tv) { return tv && !gStockBar && DMDispBool(tv, "msb", "autoHideStatusBar", DMAutoHidePref()); }
static BOOL DMAutoHidePointerAttached(void) { return gDMPointerAttached || (gSBFakePointer.y >= 0 && DMTestFlag("/tmp/macstatusbar-debug")); }
static BOOL DMMenuOpenOnTV(void) { UIView *o = gOverlay; return o && DMIsExtMenuHost(o.window); }   // (a menu hanging from a TV's bar holds that bar shown)
// The TV's top-edge strip: a 6 pt view at the top of the TV's scene in the per-scene layer helper (SceneLayer.h, role "autohide-strip"), there only while
// the TV's bar is hidden (a hidden copy takes no hover). The pointer on it brings the bar.
static const NSInteger kDMTVStripTag = 0x6d7362;
static UIView *DMSceneStripHitTest(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    UIView *strip = [(UIView *)self viewWithTag:kDMTVStripTag];
    if (!strip || strip.hidden) return nil;
    return [strip pointInside:[(UIView *)self convertPoint:p toView:strip] withEvent:e] ? strip : nil;
}
static void DMAutoHideTVApply(NSString *why);
@interface DMTVStripHover : NSObject
+ (instancetype)shared;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMTVStripHover
+ (instancetype)shared { static DMTVStripHover *h; static dispatch_once_t once; dispatch_once(&once, ^{ h = [DMTVStripHover new]; }); return h; }
- (void)hover:(UIHoverGestureRecognizer *)g {
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    gDMTVStripIn = inside;
    if (inside && MSBDBarAHReveal(&gDMTVBarAH, CACurrentMediaTime())) DMAutoHideTVApply(@"the pointer reached the TV's top edge");
}
@end
static void DMAutoHideTVStrip(BOOL on) {
    UIScreen *tv = on ? DMAutoHideTVScreen() : nil;
    UIWindow *w = tv ? DMSceneLayer(tv, @"autohide-strip", kMenuWindowLevel - 5.0, (DMSceneLayerKind){ "MSBSceneStripWindow", (IMP)DMSceneStripHitTest, NULL, "autohide" }, nil) : nil;
    for (UIWindow *x in DMSceneLayersOf(@"autohide-strip")) if (x != w && !x.hidden) x.hidden = YES;
    if (!on) gDMTVStripIn = NO;
    if (!w) return;
    UIView *strip = [w viewWithTag:kDMTVStripTag];
    if (!strip) {
        strip = [[UIView alloc] initWithFrame:CGRectZero];
        strip.tag = kDMTVStripTag;
        strip.autoresizingMask = UIViewAutoresizingFlexibleWidth;   // (the display made wider while the bar is away: the right part of its top edge brought nothing, 691)
        strip.backgroundColor = [UIColor colorWithWhite:0 alpha:0.011];   // (not quite clear: the render server then counts it as there)
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        if ([strip.layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(strip.layer, opaque, YES);
        [strip addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:[DMTVStripHover shared] action:@selector(hover:)]];
        [w addSubview:strip];
    }
    strip.frame = CGRectMake(0, 0, w.bounds.size.width, kMSBDBarAHStripH);   // (a TV is never turned: its window's top is its top edge)
    if (w.hidden) {
        w.hidden = NO;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] the TV's top-edge strip on (%@ in a window of %@, level %.0f)", NSStringFromCGRect(strip.frame), NSStringFromCGRect(w.bounds), w.windowLevel]);
    }
}
// The TV's state onto its bar copies (each by its own display's state: MSBDBarAHCopyOffset) and its strip. No window moves.
static void DMAutoHideTVApply(NSString *why) {
    NSArray *bars = DMStatusBarsToMoveOn(1);
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:^{
        for (UIView *b in bars) DMStatusBarApplyOffset(b, MSBDBarAHCopyOffset(&gDMTVBarAH, MIN(40.0, b.bounds.size.height)), YES);
    } completion:nil];
    DMAutoHideTVStrip(gDMTVBarAH.hidden);
    DM_FEATURE_MARK("autohide-tv");
    DMLog([NSString stringWithFormat:@"[autohide] the TV's menu bar %@ (%@; %lu bar copies; no window moves)", gDMTVBarAH.hidden ? @"hidden" : @"shown", why, (unsigned long)bars.count]);
}
// backboardd's global pointer position (one small XPC query on a background queue; the same service as DMAutoHidePollPointer), for whether the pointer moved
// after it faded on the TV's bar (MSBDBarAHMovedAfterFade; any frame will do, only a change counts).
static CGPoint gDMTVFadePos = {NAN, NAN}, gDMTVPtrNow = {NAN, NAN};
static BOOL gDMTVFaded = NO;
static int gDMTVMovedPolls = 0;
static void DMAutoHideTVPollGlobal(void) {
    static dispatch_queue_t q; static BOOL busy;
    if (busy) return;
    Class c = objc_getClass("BKSMousePointerService");
    if (!c || ![c respondsToSelector:@selector(sharedInstance)]) return;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macstatusbar.pointerpos.tv", DISPATCH_QUEUE_SERIAL);
    busy = YES;
    dispatch_async(q, ^{
        id svc = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
        SEL sel = sel_registerName("globalPointerPosition");
        CGPoint p = [svc respondsToSelector:sel] ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel) : CGPointMake(NAN, NAN);
        dispatch_async(dispatch_get_main_queue(), ^{
            busy = NO;
            gDMTVPtrNow = p;
            if (gDMTVFaded && isnan(gDMTVFadePos.x)) gDMTVFadePos = p;   // (the place it faded at: the first read after the fade)
        });
    });
}
// A TV copy's hover: on the bar, or off it -- unless the pointer was last seen well inside the bar (MSBDBarAHEndIsFade: iPadOS may have hidden the idle
// pointer; UIKit gives the end itself no place), which keeps it on the bar until the pointer moves.
static CGPoint gDMTVLastIn = {-1, -1};
MSBD_MENU_BAR_SHARED void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar) {
    CFTimeInterval now = CACurrentMediaTime();
    if (inside) { gDMTVLastIn = at; gDMTVFaded = NO; gDMTVMovedPolls = 0; MSBDBarAHPointer(&gDMTVBarAH, 1, now); return; }
    at = gDMTVLastIn;   // (the last place seen on the bar)
    if (gDMTVBarAH.pointerIn && MSBDBarAHEndIsFade(at.x, at.y, bar.width, bar.height)) {
        gDMTVFaded = YES; gDMTVMovedPolls = 0; gDMTVFadePos = CGPointMake(NAN, NAN);
        DMAutoHideTVPollGlobal();
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] the TV's bar: the hover ended, the pointer last seen at %@ of %@ -- on the bar until it moves (iPadOS hides an idle pointer)", NSStringFromCGPoint(at), NSStringFromCGSize(bar)]);
        return;
    }
    if (gDMTVBarAH.pointerIn && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] the TV's bar: the pointer left it (last seen at %@ of %@)", NSStringFromCGPoint(at), NSStringFromCGSize(bar)]);
    gDMTVFaded = NO;
    MSBDBarAHPointer(&gDMTVBarAH, 0, now);
}
// 1.8.8.2 (B86): the pointer on the TV from the TV's system gestures window (PointerRegion.h: its hover sees every move on that display, over a
// full-screen app too), in the TV's points: from the top edge to the bar's bottom it is on the bar, below it off the bar. The bar's own copies take
// no hover over a full-screen TV app (its window's strip is in its card, where the app's own pointer region and iPadOS's top control are), so the
// TV's bar hid 1.1 s after the pointer at the top edge brought it, with the pointer still there (iPadOS 18.5, B69). A hover's end says nothing (the
// pointer left the TV, or iPadOS hid it where it rests): the copies' hovers and the fade rule above decide then, as before. (noinline, as the next: a
// function of its own, the auto-hiding bar's in the crash map, not inlined into PointerRegion.h's hover)
__attribute__((noinline)) static void DMAutoHideTVSystemHover(UIHoverGestureRecognizer *g, BOOL inside) {
    if (!inside || !gDMTVBarAH.on) return;
    UIView *v = g.view;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    UIScreen *s = w.screen;
    if (!s || s == [UIScreen mainScreen] || s != DMAutoHideTVScreen()) return;
    CGPoint p = [v convertPoint:[g locationInView:v] toCoordinateSpace:s.coordinateSpace];
    BOOL onBar = p.y >= -1.0 && p.y <= DMTVBarHeight();
    if (onBar == (gDMTVBarAH.pointerIn != 0) && !(onBar && gDMTVFaded)) return;
    if (onBar) { gDMTVLastIn = p; gDMTVMovedPolls = 0; }
    gDMTVFaded = NO;
    MSBDBarAHPointer(&gDMTVBarAH, onBar, CACurrentMediaTime());
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[autohide] the TV's bar: the pointer %@ it (the TV's system gestures window, at %@)", onBar ? @"is on" : @"left", NSStringFromCGPoint(p)]);
}
__attribute__((noinline)) static void DMAutoHideTVPointerOnIPad(void) {   // (the pointer moved on the iPad: not on the TV's bar, however its last TV hover ended)
    if (!gDMTVBarAH.on || !gDMTVBarAH.pointerIn) return;
    gDMTVFaded = NO;
    MSBDBarAHPointer(&gDMTVBarAH, 0, CACurrentMediaTime());
}
// Every auto-hide tick (it runs while the iPad's setting or the TV's is on): the TV's switch, its copies watched for hover (also for the iPad's zone), a
// new copy hidden like its display's others, and the hide once the pointer has left it.
static void DMAutoHideTVTick(void) {
    UIScreen *tv = DMAutoHideTVScreen();
    NSString *key = tv ? DMDispKeyOfScreen(tv) : nil;
    if (!(key == gDMTVBarAHKey || [key isEqualToString:gDMTVBarAHKey])) {   // (another display, or none: its state afresh, shown)
        BOOL was = gDMTVBarAH.hidden;
        memset(&gDMTVBarAH, 0, sizeof gDMTVBarAH);
        gDMTVFaded = NO; gDMTVMovedPolls = 0;
        gDMTVBarAHKey = key;
        if (was) DMAutoHideTVApply(@"the display changed");
        else DMAutoHideTVStrip(NO);
    }
    if (!tv) return;
    NSArray *bars = DMStatusBarsToMoveOn(1);
    for (UIView *b in bars) {
        if (objc_getAssociatedObject(b, kSBHoverKey)) continue;
        UIHoverGestureRecognizer *hv = [[UIHoverGestureRecognizer alloc] initWithTarget:[DMStatusBarHover shared] action:@selector(hover:)];
        [b addGestureRecognizer:hv];
        objc_setAssociatedObject(b, kSBHoverKey, hv, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CFTimeInterval now = CACurrentMediaTime();
    // (resolved whether the TV's own is on or not: the pointer on the TV's bar keeps the iPad's zone unread, DMAutoHidePointerOnTV -- with the TV's off and
    //  this left for later, a fade on the TV's bar kept the iPad's zone unread for good, A12Z d09)
    if (gDMTVFaded && gDMTVBarAH.pointerIn) {   // (faded on the bar: still there until it moves, with no hover on the bar since -- two reads in a row)
        DMAutoHideTVPollGlobal();
        BOOL moved = !isnan(gDMTVFadePos.x) && !isnan(gDMTVPtrNow.x) && MSBDBarAHMovedAfterFade(gDMTVPtrNow.x - gDMTVFadePos.x, gDMTVPtrNow.y - gDMTVFadePos.y);
        gDMTVMovedPolls = moved ? gDMTVMovedPolls + 1 : 0;
        if (gDMTVMovedPolls >= 2) {
            gDMTVFaded = NO; gDMTVMovedPolls = 0;
            MSBDBarAHPointer(&gDMTVBarAH, 0, now);
            if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[autohide] the TV's bar: the pointer moved after it faded, with no hover on the bar: it left");
        }
    }
    id lm = DMSBManager("SBLockScreenManager");
    BOOL on = MSBDBarAHActive(DMAutoHideTVSetting(tv), DMAutoHidePointerAttached(), DMLockUp(lm));
    BOOL wasOn = gDMTVBarAH.on != 0;
    if (MSBDBarAHSetOn(&gDMTVBarAH, on, now)) DMAutoHideTVApply(@"auto-hide off for the TV, no pointer, or the Lock Screen");
    if (wasOn != (gDMTVBarAH.on != 0)) DMLog([NSString stringWithFormat:@"[autohide] the TV's (%@): %@ (its setting %d, pointer %@)", key, on ? @"on" : @"off", DMAutoHideTVSetting(tv), DMAutoHidePointerAttached() ? @"attached" : @"not attached"]);
    if (!gDMTVBarAH.on) return;
    if (gDMTVBarAH.hidden) for (UIView *b in bars) DMStatusBarApplyOffset(b, MSBDBarAHCopyOffset(&gDMTVBarAH, MIN(40.0, b.bounds.size.height)), NO);   // (a new copy: hidden like its display's others)
    if (MSBDBarAHShouldHide(&gDMTVBarAH, DMMenuOpenOnTV(), now)) { gDMTVBarAH.hidden = 1; DMAutoHideTVApply(@"the pointer left the TV's bar"); }
}
// Fit placing windows afresh (a re-tile, a new window, a turn): our translations go first, and come back for the new places while the bar shows.
MSBD_MENU_BAR_SHARED void DMAutoHideBeforeRetile(void) { for (UIView *st in DMAerialStages()) DMAutoHideUnshift(st); }
static void DMAutoHideAfterRetile(void) {
    if (!gSBHidden && DMAutoHideLayout()) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!gSBHidden && DMAutoHideLayout()) DMStatusBarMoveWindows(YES, DMStatusBarHeightForMove(), YES);
    });
}
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideShiftOf(UIView *stage) { return stage ? [objc_getAssociatedObject(stage, kSBShiftKey) doubleValue] : 0.0; }
static void DMAutoHideNoteFrame(UIView *stage) { if (objc_getAssociatedObject(stage, kSBShiftFrameKey)) objc_setAssociatedObject(stage, kSBShiftFrameKey, [NSValue valueWithCGRect:stage.frame], OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
static BOOL DMAutoHideHandlePointerPull(void) {   // the pointer pushed against the top edge
    if (DMTestFlag("/tmp/macstatusbar-debug")) { static CFTimeInterval lastLog; if (CACurrentMediaTime() - lastLog > 0.5) { lastLog = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[autohide] pointer pull at the top edge (active %d, hidden %d)", DMAutoHideActive(), gSBHidden]); } }
    if (!DMAutoHideActive()) return NO;
    if (gSBHidden) DMStatusBarSetHidden(NO, @"pointer pushed against the top edge");
    gSBRevealedAt = CACurrentMediaTime();
    return YES;   // (no Cover Sheet pull-down while auto-hide is on, like macOS)
}
// Where the pointer is: backboardd's global pointer position (BKSMousePointerService, one small XPC query on a background queue per 0.1 s tick, only
// while auto-hide is active). It is in the screen's native portrait space; turned into the current orientation's points and sorted into zones:
// 1 = at the top edge (the pointer stops ~5 pt short of the very edge; 6 pt also keeps clear of the traffic lights of a window at the top, centred ~10 pt down), 2 = over the bar, 3 = below it, 0 = unknown.
// (MacPointer in pointeruid cannot tell: its pointer view never moves -- the render server places it.)
static uint64_t gSBZone = 0;
static CFTimeInterval gSBZoneAt = 0;
static CGPoint gSBFakePointer = {-1, -1};   // debug: ptrfake_<x>_<y> stands in for the real position (screen points; ptrfake_off ends it)
static void DMAutoHideSetZone(uint64_t z) {
    z = MSBDBarAHIPadZone(z, DMAutoHidePointerOnTV());   // (1.8.7: the pointer on a TV's bar or strip is not on the iPad's)
    if (z == gSBZone) return;
    gSBZone = z; gSBZoneAt = CACurrentMediaTime();
    if (z == 1 && gSBHidden && DMAutoHideActive()) DMStatusBarSetHidden(NO, @"the pointer reached the top edge");
    if (z == 1 || z == 2) gSBRevealedAt = MAX(gSBRevealedAt, CACurrentMediaTime() - 0.5);
}
static CGFloat DMAutoHidePointerY(CGPoint n) {   // native portrait point -> y in the current orientation
    CGRect fixed = [UIScreen mainScreen].fixedCoordinateSpace.bounds;
    switch (DMRealInterfaceOrientation()) {
        case 3: return fixed.size.width - n.x;    // (landscape, Home on the right / docked in the Magic Keyboard)
        case 4: return n.x;
        case 2: return fixed.size.height - n.y;
        default: return n.y;
    }
}
static uint64_t DMAutoHideZoneAt(CGFloat y) { return y <= 6.0 ? 1 : (y <= DMMenuBarHeight() + 2.0 ? 2 : 3); }   // (the edge, the bar in its size, below it)
static void DMAutoHidePollPointer(void) {
    if (gSBFakePointer.y >= 0) { DMAutoHideSetZone(DMAutoHideZoneAt(gSBFakePointer.y)); return; }
    static dispatch_queue_t q; static BOOL busy;
    if (busy) return;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macstatusbar.pointerpos", DISPATCH_QUEUE_SERIAL);
    Class c = objc_getClass("BKSMousePointerService");
    if (!c || ![c respondsToSelector:@selector(sharedInstance)]) return;
    busy = YES;
    dispatch_async(q, ^{
        id svc = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
        SEL sel = sel_registerName("globalPointerPosition");
        CGPoint p = [svc respondsToSelector:sel] ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel) : CGPointMake(-1, -1);
        dispatch_async(dispatch_get_main_queue(), ^{
            busy = NO;
            // (1.8.7: the position in the iPad's own region, PointerRegion.h -- with another display it is not at the space's origin, and was dropped as
            //  negative; until that region is learned, the iPad's own hover sets the zone, DMAutoHideIPadHover)
            CGPoint n;
            int on = p.x == -1 && p.y == -1 ? 0 : DMPtrIPadNative(p, &n);
            if (on < 0) return;
            if (!on) { DMAutoHideSetZone(0); return; }
            CGFloat y = DMAutoHidePointerY(n);
            DMAutoHideSetZone(DMAutoHideZoneAt(y));
        });
    });
}
static void DMAutoHideWatchZones(void) {}
// The iPad's own hover (PointerRegion.h, while another display shares the pointer): the zone from it while the iPad's region in backboardd's space is
// not learned yet, so the bar comes back at the iPad's top edge from the first move; leaving the iPad (or the pointer fading) then counts as unknown.
// Once the region is known the poll above reads the zone, as with the iPad alone (it also holds a pointer that faded on the bar).
static void DMAutoHideIPadHover(CGPoint n, BOOL inside) {
    if (gDMPtrRegion.known || !DMAutoHideActive()) return;
    if (!inside) { DMAutoHideSetZone(0); return; }
    CGFloat y = DMAutoHidePointerY(n);
    DMAutoHideSetZone(DMAutoHideZoneAt(y));
}
// Windows at the top that Fit is not tiling: up to the edge when auto-hide gives the 24 pt, back under the bar when it takes them back; a full-height
// one also grows / shrinks by that much (its bottom stays). Checked every second while auto-hide is on (a window restored after a respring, or put back
// by its engine a moment later, is caught too); at most 4 moves per window and mode, so nothing fights the engine forever.
MSBD_MENU_BAR_SHARED const void *kSBRetopKey = &kSBRetopKey, *kSBWasTopKey = &kSBWasTopKey;   // (was at the top edge before a turn)
static void DMAutoHideRetopAll(BOOL layout, BOOL tiled, BOOL modeChanged) {
    CGFloat bottom = -1;
    for (UIView *st in DMAerialStages()) {
        if (modeChanged) objc_setAssociatedObject(st, kSBRetopKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        int tries = [objc_getAssociatedObject(st, kSBRetopKey) intValue];
        if (tries >= 4) continue;   // (the engine keeps putting it back: left alone)
        if (st.hidden || DMStageMinimized(st) || (tiled && [gFitGroup containsObject:DMStageBundle(st) ?: @""])) continue;
        // (a Zetsu window IS a UIWindow, whose -window is nil: it counts as on screen itself -- it was skipped here, so a Zetsu window moved into
        // the top 24 pt stayed there, over the bar, after auto-hide went off: seen on the iPad 2)
        UIWindow *host = [st isKindOfClass:[UIWindow class]] ? (UIWindow *)st : st.window;
        if (!host || [st.layer animationKeys].count) continue;   // (not while it is animating in: next time)
        // (the bottom our layouts give a full-height window -- Fill's: an Aerial stage's frame runs 1 pt below the usable area's bottom, so with the
        //  usable bottom each hide / show cycle left full-height Aerial windows 1 pt short, and a Menu Bar Size re-fit then took them for windows
        //  that do not reach the bottom (M1, 1.7.3: Settings and Clock halves kept their size under a shorter bar, a 7 pt gap above the Dock))
        if (bottom < 0) { CGRect fill = DMLayoutFrame(@"fill"); bottom = CGRectIsNull(fill) || CGRectIsEmpty(fill) ? CGRectGetMaxY(DMUsableArea()) : CGRectGetMaxY(fill); }
        CGRect f = st.frame, was = f;
        f.origin.y -= DMAutoHideShiftOf(st);   // (a full-height one: reaching the usable bottom, or below it behind the Dock -- MSBDBarAHRetop)
        BOOL wasTop = [objc_getAssociatedObject(st, kSBWasTopKey) boolValue] && CACurrentMediaTime() - gSBTurnAt > 1.2;
        if (wasTop) objc_setAssociatedObject(st, kSBWasTopKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // (a turn scales a window's place: one that was at the top goes back to it. A full-height window keeps its bottom where the usable area
        // ends, not lower: an engine may already have taken our move into its frame. Every engine's rule, ours too: BarAutoHide.h MSBDBarAHRetop)
        double ry = f.origin.y, rh = f.size.height;
        if (!MSBDBarAHRetop(&ry, &rh, bottom, DMMenuBarHeight(), layout, wasTop)) continue;
        f.origin.y = ry; f.size.height = rh;
        if (CGRectEqualToRect(f, was)) continue;
        objc_setAssociatedObject(st, kSBRetopKey, @(tries + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMTitleRecordFollowDesktopView(st, was, f);
        DMAutoHideUnshift(st);
        DMAerialMoveStage(st, f, nil);
        DMLog([NSString stringWithFormat:@"[autohide] %@ %@ to %@", DMStageBundle(st), layout ? @"up to the top edge" : @"back under the bar", NSStringFromCGRect(f)]);
    }
}
// 1.8.8.4 (engine parity, item 5): our Stage Manager engine's windows at the top, as DMAutoHideRetopAll's (after DMSMRefitOldTopTick: DMAutoHideSMRetop)
MSBD_MENU_BAR_SHARED NSMutableDictionary<NSString *, NSNumber *> *gSMRetopTries;   // (window key -> its moves in this mode: at most 4, as kSBRetopKey)
static int gSMRetopPending = -1;   // (a switch not done yet: 1 the bar's room given, 0 taken back -- the tick runs on while one waits)
static NSString *gBarRevealApp;   // (below: the bar shows over a full-screen app that hides it)
static void DMAutoHideTick(void) {   // every 0.1 s
    static BOOL wasActive = NO, wasLayout = NO;
    BOOL modeChanged = NO;
    if (gSBHidden) DMEdgeStripPlace();   // (the top-edge strip where the screen's top is now: the window's turn comes once it shows, a turn moves it)
    BOOL active = DMAutoHideActive(), layout = DMAutoHideLayout();
    if (active != wasActive) {
        wasActive = active;
        DMLog([NSString stringWithFormat:@"[autohide] %@ (pointer %@)", active ? @"on" : @"off", gDMPointerAttached ? @"attached" : @"not attached"]);
        if (!active) DMStatusBarSetHidden(NO, @"auto-hide off, no pointer, or the Lock Screen");
        gSBLastExit = CACurrentMediaTime();
    }
    // An engine that sets a window's transform itself (a turn of the screen, its own animations) wipes our move: then our note of it goes too, and
    // the window is moved again for the bar that shows (otherwise hiding the bar later would move it up by a shift it no longer has).
    BOOL lost = NO;
    for (UIView *st in active ? DMAerialStages() : @[]) {
        NSNumber *ty = objc_getAssociatedObject(st, kSBShiftTyKey);
        if (!ty) continue;
        NSValue *fr = objc_getAssociatedObject(st, kSBShiftFrameKey);
        BOOL tyLost = fabs(st.transform.ty - ty.doubleValue) >= 0.5 && ![st.layer animationForKey:@"transform"];
        // (its engine placed it anew while our move was in its transform: the frame it set is where it wants the window on screen)
        BOOL placed = !tyLost && fr && (fabs(st.frame.origin.x - fr.CGRectValue.origin.x) > 0.5 || fabs(st.frame.origin.y - fr.CGRectValue.origin.y) > 0.5 || fabs(st.frame.size.height - fr.CGRectValue.size.height) > 0.5);
        if (!tyLost && !placed) continue;
        CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
        objc_setAssociatedObject(st, kSBShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(st, kSBShiftTyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(st, kSBShiftFrameKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAutoHideDropBakeRecognizer(st);
        if (placed) { CGRect f = st.frame; [UIView performWithoutAnimation:^{ st.transform = CGAffineTransformTranslate(st.transform, 0, -shift); st.frame = f; }]; }
        DMLog([NSString stringWithFormat:@"[autohide] %@: its engine %@: our move forgotten", DMStageBundle(st), placed ? @"placed the window anew" : @"reset the window's transform"]);
        lost = YES;
    }
    if (lost && !gSBHidden && layout) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!gSBHidden && DMAutoHideLayout()) DMStatusBarMoveWindows(YES, DMStatusBarHeightForMove(), YES);
    });
    if (layout != wasLayout) {
        wasLayout = layout; modeChanged = YES;
        if (!layout) DMStatusBarMoveWindows(NO, 0, NO);   // (nothing stays moved down)
        BOOL tiled = DMFitEnabled() && gFitGroup.count >= 2;
        if (tiled) DMApplyGroupSlots(nil);   // tiles take (or give back) the 24 pt, once
        DMAutoHideRetopAll(layout, tiled, YES);
        if (DMSMFree() && DMFitEnabled() && gSMFitSlots.count >= 2) DMSMFitTick(YES);   // (1.8.8.4: our Stage Manager engine's tiles too)
    }
    static CFTimeInterval lastRetop = 0;   // windows that turn up later (restored after a respring, opened by the engine at its remembered place)
    if (layout && active && CACurrentMediaTime() - lastRetop > 1.0) {
        lastRetop = CACurrentMediaTime();
        DMAutoHideRetopAll(YES, DMFitEnabled() && gFitGroup.count >= 2, NO);
        if (!gSBHidden && CACurrentMediaTime() - gSBTurnAt > 1.5) DMStatusBarMoveWindows(YES, DMStatusBarHeightForMove(), YES);   // (the bar shows: windows at the top below it, also ones that just came; not mid-turn)
    }
    DMAutoHideSMRetop(layout, active, modeChanged);   // (1.8.8.4: our Stage Manager engine's: at a mode change, then once a second while active)
    DMAutoHideKeepBarAbove(layout);
    DMAutoHideKeepTitlesDown();
    DMAutoHideTVTick();   // (1.8.7 row 14: the TV's own bar, by its own setting)
    if (!active) { gSBZone = 0; return; }
    if (DMScreenOnAndUnlocked()) DMAutoHidePollPointer();   // (polled only while auto-hide is on, a pointer is attached and the screen is on and unlocked)
    for (UIView *b in DMStatusBarsToMove()) {   // hover watching on every bar copy; a new copy hidden like the others
        if (!objc_getAssociatedObject(b, kSBHoverKey)) {
            UIHoverGestureRecognizer *hv = [[UIHoverGestureRecognizer alloc] initWithTarget:[DMStatusBarHover shared] action:@selector(hover:)];
            [b addGestureRecognizer:hv];
            objc_setAssociatedObject(b, kSBHoverKey, hv, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (gSBHidden) DMStatusBarApplyOffset(b, -MAX(24.0, b.bounds.size.height), NO);   // (a new copy: hidden like the others)
    }
    CFTimeInterval now = CACurrentMediaTime();
    BOOL pointerAtBar = gSBZone == 1 || gSBZone == 2 || gSBPointerInBar;
    CFTimeInterval leftAt = MAX(gSBLastExit, gSBZone == 3 || gSBZone == 0 ? gSBZoneAt : 0);
    if (!gSBHidden && !gBarRevealApp && !pointerAtBar && (!gOverlay || DMMenuOpenOnTV()) && now - leftAt > 0.7 && now - gSBRevealedAt > 1.0 && !DMAutoHidePressHolds()) DMStatusBarSetHidden(YES, @"the pointer left the bar");   // (1.8.7: a menu on a TV holds only the TV's)
}
// The 0.1 s tick only runs while the setting is on (off by default: then nothing of this runs at all) and, since 1.9.3, a trackpad or mouse is
// attached (common/BarAutoHide.h MSBDBarAHTickWanted). Switched off or the pointer taken away, it runs on for 1.5 s so the bar, the windows and the
// tiles settle back (DMAutoHideTick's "off" transition), then stops. Checked at start, on every preferences change, when a pointer comes or goes
// (DMPointerDeviceApply) and every 5 s.
static NSTimer *gAutoHideTimer = nil;
// (1.8.8.4: and on while our Stage Manager engine's windows still wait to go back under the bar -- DMAutoHideSMRetop --, at most 10 s more. Turned on
//  again meanwhile, DMAutoHideRefreshTimer has started a new tick, which takes any waiting switch on: this one stops at once, as before 1.8.8.4 -- left
//  waiting, it ran beside the new one, every tick twice, for up to 10 s and then dropped the new tick's waiting switch, review of 1.8.8.4)
static void DMAutoHideStopTimerLater(NSTimer *t, int waited) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((waited ? 0.5 : 1.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gAutoHideTimer == t) return;   // (it is the running tick: nothing to stop)
        BOOL again = gAutoHideTimer != nil;   // (on again meanwhile: a new tick runs)
        if (!again) DMAutoHideTick();   // (1.9.3: one look of its own before it stops. The tick sleeps with the screen: a pointer taken away just as the screen went off left the bar hidden, and no tick to show it)
        if (!again && gSMRetopPending >= 0 && waited < 20) { DMAutoHideStopTimerLater(t, waited + 1); return; }
        if (!again && gSMRetopPending >= 0) { gSMRetopPending = -1; DMLog(@"[autohide] setting off: Stage Manager's windows still could not be put under the bar after 10 s"); }
        [t invalidate]; DMLog(again ? @"[autohide] setting off: its tick stopped (on again: the new tick goes on)" : @"[autohide] setting off: its tick stopped");
    });
}
static void DMAutoHideRefreshTimer(void) {
    gAutoHideReadAt = -10;   // (read the preference again now)
    // (1.8.7 row 14: a TV's own setting runs it too; 1.9.3: either only with a pointer attached)
    BOOL on = MSBDBarAHTickWanted(DMAutoHidePref(), DMAutoHideTVSetting(DMAutoHideTVScreen()), DMAutoHidePointerAttached());
    if (on && !gAutoHideTimer) {
        gAutoHideTimer = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *timer) { DMAutoHideTick(); }];
        [[NSRunLoop mainRunLoop] addTimer:gAutoHideTimer forMode:NSRunLoopCommonModes];
        DMGateTimer(gAutoHideTimer);
        if (gDMScreenOff) gAutoHideTimer.fireDate = [NSDate distantFuture];
        DMLog(@"[autohide] setting on, a pointer attached: its tick started");
    } else if (!on && gAutoHideTimer) {
        NSTimer *t = gAutoHideTimer; gAutoHideTimer = nil;
        DMAutoHideStopTimerLater(t, 0);
    }
}
static BOOL gAutoHideStarted = NO;
static void DMAutoHideStart(void) {
    if (gAutoHideStarted) return; gAutoHideStarted = YES;
    DMAutoHideWatchZones();
    DMAutoHideRefreshTimer();
    // (1.8.7 row 14: a display's own setting, and a display coming or going, asked again -- the layer's cache read first, as the order of two observers is not known)
    static int dtoken;
    notify_register_dispatch(MSBD_DISP_NOTIFY, &dtoken, dispatch_get_main_queue(), ^(int t) { DMDispReload(); DMAutoHideRefreshTimer(); });
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAutoHideRefreshTimer(); });
        }];
}
static void DMAutoHideRefreshTimerIfStarted(void) { if (gAutoHideStarted) DMAutoHideRefreshTimer(); }
static void DMAutoHideDebugInfo(void) {
    NSMutableString *o = [NSMutableString stringWithFormat:@"[ahinfo] pref %d layout %d active %d hidden %d zone %llu inBar %d copies %lu; TV %@ setting %d on %d hidden %d inBar %d strip %d", DMAutoHidePref(), DMAutoHideLayout(), DMAutoHideActive(), gSBHidden, gSBZone, gSBPointerInBar, (unsigned long)gCopies.count,
        gDMTVBarAHKey ?: @"none", DMAutoHideTVSetting(DMAutoHideTVScreen()), gDMTVBarAH.on, gDMTVBarAH.hidden, gDMTVBarAH.pointerIn, gDMTVStripIn];
    for (UIView *b in DMStatusBarsToMoveOn(2)) {
        CALayer *l = b.layer, *p = l.presentationLayer;
        [o appendFormat:@"\n  %@ in %@ (hidden %d, level %.0f) alpha %.2f hidden %d sub ty %.1f pres ty %.1f anims %@ superview %@ frame %@", NSStringFromClass([b class]), NSStringFromClass([b.window class]), b.window.hidden, b.window.windowLevel, b.alpha, b.hidden, l.sublayerTransform.m42, p ? p.sublayerTransform.m42 : -999, [[l animationKeys] componentsJoinedByString:@","], NSStringFromClass([b.superview class]), NSStringFromCGRect(b.frame)];
    }
    for (UIView *st in DMAerialStages()) [o appendFormat:@"\n  stage %@ frame %@ shift %.1f ty %.1f title %.1f", DMStageBundle(st), NSStringFromCGRect(st.frame), DMAutoHideShiftOf(st), st.transform.ty, DMAutoHideTitleShiftOf(st)];
    DMLog(o);
}
// ===== end auto-hiding status bar ================================================================================================================

// ==== SECTION: BarReveal.h ====
// BarReveal.h (included at the end of StatusBar.x) -- the menu bar over a full-screen app that hides it, on a deliberate gesture (1.8.4.3 item 12).
// The rules are common/BarReveal.h. How it shows: the same way as our bar over a game with a window in front of it (DMWatchBarOverHidingApp):
// SpringBoard is told the app's status bar is not hidden, so it draws ours, with the app's traffic lights, over the app; nothing is sent to the app.
// The pointer: its push against the top edge is seen by the Cover Sheet's pointer recogniser where the app lets it begin (refused then, as the
// auto-hiding bar does, so the push shows the bar instead of the Notification Center), and by backboardd's pointer place, read once per tick only
// while such an app is in front and a pointer is attached (an app that defers the system gestures may keep that recogniser from beginning).
// Touch: SpringBoard sees every touch (its system gesture window); a swipe down from the very top edge is watched there and never held back.
// Off for testing: /tmp/msb-nobarreveal.
#include "../common/BarReveal.h"

static NSString *gBarRevealApp = nil;        // the app whose bar shows now by this gesture
static NSString *gBarRevealCandidate = nil;  // the app in front that hides its bar (from the last tick): only then is anything watched
static int gBarRevealBy = 0;
static CFTimeInterval gBarRevealAt = 0, gBarRevealLeftAt = 0, gBarRevealLastUse = 0;
static BOOL gBarRevealTouchedBelow = NO;
static int gBarRevealZone = 0;
static CGPoint gBarRevealLastPt = {-1, -1};   // (the pointer's last place since this app came to the front: only a move to the edge counts)
static const void *kDMBarOrigHiddenKey = &kDMBarOrigHiddenKey;

// The app's own answer (before ours): DMBarHiddenAnswer notes it on the provider.
MSBD_MENU_BAR_SHARED void DMBarNoteOrigHidden(id provider, BOOL hidden) {
    NSNumber *was = objc_getAssociatedObject(provider, kDMBarOrigHiddenKey);
    if (was && was.boolValue == hidden) return;
    objc_setAssociatedObject(provider, kDMBarOrigHiddenKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
MSBD_MENU_BAR_SHARED BOOL DMBarAppHidesBar(NSString *bundle) {
    if (!bundle.length) return NO;
    for (id p in gHiddenBarProviders.allObjects)
        if (DMBarProviderIsFor(p, bundle) && [objc_getAssociatedObject(p, kDMBarOrigHiddenKey) boolValue]) return YES;
    return NO;
}
static BOOL DMBarRevealAllowed(void) { return !gStockBar && !DMTestFlag("/tmp/msb-nobarreveal") && DMScreenOnAndUnlocked() && !DMSwitcherVisible(); }
static void DMBarRevealShow(NSString *bundle, int by, NSString *why) {
    if (!bundle.length || [gBarRevealApp isEqualToString:bundle]) { if (gBarRevealApp) gBarRevealLastUse = CACurrentMediaTime(); return; }
    gBarRevealApp = [bundle copy]; gBarRevealBy = by;
    gBarRevealAt = CACurrentMediaTime(); gBarRevealLastUse = 0; gBarRevealLeftAt = 0; gBarRevealTouchedBelow = NO;
    DM_FEATURE_MARK("bar-reveal-over-full-screen");
    DMLog([NSString stringWithFormat:@"[barreveal] %@: the menu bar shows over it (%@)", bundle, why]);
    if (gSBHidden) DMStatusBarSetHidden(NO, @"asked for over a full-screen app");   // (Automatically Hide had it above the edge and without touches: with a mouse connected a finger's swipe showed nothing, 652)
    DMBarOverHidingApply();   // (at once, not at the next tick)
}
static void DMBarRevealEnd(NSString *why) {
    if (!gBarRevealApp) return;
    DMLog([NSString stringWithFormat:@"[barreveal] %@: the menu bar goes again (%@)", gBarRevealApp, why]);
    gBarRevealApp = nil; gBarRevealBy = 0;
    DMBarOverHidingApply();
}
MSBD_MENU_BAR_SHARED BOOL DMBarRevealWants(NSString *front) { return front.length && [gBarRevealApp isEqualToString:front]; }
// A bar shown by a gesture, or a pointer that may push for one: the watcher that reads the pointer's place keeps its 0.2 s.
MSBD_INTERNAL BOOL DMBarRevealWatching(void) { return gBarRevealApp || (gBarRevealCandidate && gDMPointerAttached); }

// The pointer's place, read off the main thread (one small query per tick while it matters).
static void DMBarRevealPollPointer(void) {
    static dispatch_queue_t q; static BOOL busy;
    if (busy) return;
    Class c = objc_getClass("BKSMousePointerService");
    if (!c || ![c respondsToSelector:@selector(sharedInstance)]) return;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.macstatusbar.barreveal", DISPATCH_QUEUE_SERIAL);
    busy = YES;
    dispatch_async(q, ^{
        id svc = ((id (*)(id, SEL))objc_msgSend)(c, @selector(sharedInstance));
        SEL sel = sel_registerName("globalPointerPosition");
        Method m = svc ? class_getInstanceMethod(object_getClass(svc), sel) : NULL;
        BOOL known = m && !strcmp(method_getTypeEncoding(m) ?: "", "{CGPoint=dd}16@0:8");
        CGPoint p = known ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel) : CGPointMake(-1, -1);
        dispatch_async(dispatch_get_main_queue(), ^{
            busy = NO;
            CGPoint n;   // (1.8.7: in the iPad's own region of backboardd's space, PointerRegion.h -- not at its origin while another display shares it)
            int z = known && DMPtrIPadNative(p, &n) > 0 ? MSBDRevealZone(DMAutoHidePointerY(n), DMMenuBarHeight()) : 0;
            if (z != gBarRevealZone && (z == 3 || z == 0)) gBarRevealLeftAt = CACurrentMediaTime();
            // (a pointer that was already resting at the edge when the app came to the front is no push: M1, 10 Nov, the bar showed as a game
            //  opened. Only a pointer seen somewhere else first and then at the edge counts)
            BOOL moved = gBarRevealLastPt.x >= 0 && (fabs(p.x - gBarRevealLastPt.x) > 0.5 || fabs(p.y - gBarRevealLastPt.y) > 0.5);
            gBarRevealLastPt = p;
            gBarRevealZone = z;
            if (z == 1 && moved && gBarRevealCandidate && DMBarRevealAllowed()) DMBarRevealShow(gBarRevealCandidate, kMSBDRevealByPointer, @"the pointer pushed against the top edge");
        });
    });
}

// Every tick, from DMWatchBarOverHidingApp: what is in front, and whether a bar shown by a gesture goes.
MSBD_MENU_BAR_SHARED void DMBarRevealTick(NSString *front) {
    // (in front full screen: with the Stage Manager engine, the stage's full-screen window is the front one -- DMBarFrontBundle; the other engines'
    //  check looks for a window of theirs)
    BOOL full = DMSMEngine() ? DMSMFrontIsFullScreen() : DMFullScreenAppInFront();
    BOOL hides = front.length && gHiddenBarProviders.count && DMBarAppHidesBar(front) && full;
    if (!hides || ![gBarRevealCandidate isEqualToString:front]) gBarRevealLastPt = CGPointMake(-1, -1);   // (a new app in front: the pointer's place from now on)
    gBarRevealCandidate = hides ? [front copy] : nil;
    if (!hides && !gBarRevealApp) return;   // (nothing to watch: the usual case costs one look at the providers)
    if (gBarRevealApp && (![gBarRevealApp isEqualToString:front] || !hides || !DMBarRevealAllowed())) { DMBarRevealEnd(@"the app left the front, or the screen locked"); return; }
    if (hides && gDMPointerAttached && DMBarRevealAllowed()) DMBarRevealPollPointer();
    if (!gBarRevealApp) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (gBarRevealZone == 1 || gBarRevealZone == 2) gBarRevealLastUse = now;
    if (MSBDRevealEnds(gBarRevealBy, now, gBarRevealAt, gBarRevealZone, gBarRevealLeftAt, gOverlay != nil, gBarRevealLastUse, gBarRevealTouchedBelow))
        DMBarRevealEnd(gBarRevealTouchedBelow ? @"the app was touched" : (gBarRevealBy == kMSBDRevealByPointer ? @"the pointer left the bar" : @"not used for a moment"));
}

// The Cover Sheet's pointer recogniser (StatusBar.x's PointerPull hook): a push against the top edge over such an app shows the bar instead.
static BOOL DMBarRevealPointerPull(void) {
    if (!gBarRevealCandidate || !DMBarRevealAllowed()) return NO;
    DMBarRevealShow(gBarRevealCandidate, kMSBDRevealByPointer, @"the pointer pushed against the top edge (Cover Sheet's pointer pull)");
    gBarRevealZone = 1;
    return YES;
}

// A finger: watched in SpringBoard's sendEvent:, never held back.
static struct { __unsafe_unretained UITouch *t; CGPoint start; NSTimeInterval at; BOOL live; } gBarRevealFinger;
static CGPoint DMBarRevealScreenPoint(UITouch *touch) {
    UIWindow *w = touch.window;
    if (!w || !w.screen) return CGPointMake(-1, -1);
    return [w convertPoint:[touch locationInView:w] toCoordinateSpace:w.screen.coordinateSpace];
}
static void DMBarRevealSeeTouches(UIEvent *event) {
    if (!gBarRevealCandidate && !gBarRevealApp) { gBarRevealFinger.live = NO; return; }   // (nothing to watch: no such app in front; a finger being watched is let go, review 1.8.4.3 M1)
    for (UITouch *t in event.allTouches) {
        if (t.type != UITouchTypeDirect && t.type != UITouchTypePencil && t.type != UITouchTypeIndirectPointer) continue;   // (the Pencil's tap below sends the bar away as a finger's; it draws from the top edge, so it does not pull it out)
        if (t.window.screen && t.window.screen != [UIScreen mainScreen]) continue;
        CGPoint p = DMBarRevealScreenPoint(t);
        if (p.y < 0) continue;
        if (t.phase == UITouchPhaseBegan) {
            if (gBarRevealApp) {
                if (p.y <= DMMenuBarHeight() + 2.0) gBarRevealLastUse = CACurrentMediaTime();   // (the bar or its menus in use)
                else if (!gOverlay) gBarRevealTouchedBelow = YES;                               // (the app touched: back to it)
            }
            if (gBarRevealFinger.live && t.timestamp - gBarRevealFinger.at > kMSBDRevealSwipeTime) gBarRevealFinger.live = NO;   // (a finger whose end was never seen: stale)
            if (t.type == UITouchTypeDirect && !gBarRevealFinger.live && p.y <= kMSBDRevealSwipeStart) {
                gBarRevealFinger.t = t; gBarRevealFinger.start = p; gBarRevealFinger.at = t.timestamp; gBarRevealFinger.live = YES;
            }
        } else if (gBarRevealFinger.live && t == gBarRevealFinger.t) {
            if (MSBDRevealSwipe(gBarRevealFinger.start.y, p.x - gBarRevealFinger.start.x, p.y - gBarRevealFinger.start.y, t.timestamp - gBarRevealFinger.at)) {
                gBarRevealFinger.live = NO;
                if (gBarRevealCandidate && DMBarRevealAllowed()) DMBarRevealShow(gBarRevealCandidate, kMSBDRevealByTouch, @"a swipe down from the top edge");
            }
            if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled || t.timestamp - gBarRevealFinger.at > kMSBDRevealSwipeTime) gBarRevealFinger.live = NO;
        }
    }
}
static void (*o_DMBarRevealSendEvent)(id, SEL, UIEvent *) = NULL;
static void DMBarRevealSendEvent(id self_, SEL cmd, UIEvent *event) {
    MSBDIdleActivity();   // (somebody is at the iPad: our timers keep their full pace)
#if DEBUG
    { static long last = -1; static CFTimeInterval at = 0; CFTimeInterval now = CACurrentMediaTime();   // (which events come here: touches 0, presses 3, scroll 10, hover 11 ...)
      if (((long)event.type != last || now - at > 5.0) && DMTestFlag("/tmp/macstatusbar-debug")) { last = (long)event.type; at = now; DMLog([NSString stringWithFormat:@"[idle] event type %ld (%@)", last, NSStringFromClass([event class])]); } }
#endif
    if (event.type == UIEventTypeTouches) DMBarRevealSeeTouches(event);   // (looked at only; the event goes on unchanged)
    o_DMBarRevealSendEvent(self_, cmd, event);
}
static void DMBarRevealInit(void) {
    Class sb = objc_getClass("SpringBoard");
    Method m = sb ? class_getInstanceMethod(sb, @selector(sendEvent:)) : NULL;
    if (gStockBar || !m || strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8@16")) return;
    MSHookMessageEx(sb, @selector(sendEvent:), (IMP)DMBarRevealSendEvent, (IMP *)&o_DMBarRevealSendEvent);
    if (o_DMBarRevealSendEvent) MSBDIdleTouchesSeen();   // (from here on our timers may slow down at rest)
}
// ==== END SECTION: BarReveal.h ====

// ===== end menu bar module sections =====
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideActive(void) { return DMAutoHideActive(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideAfterRetile(void) { DMAutoHideAfterRetile(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideBeforeRetile(void) { DMAutoHideBeforeRetile(); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMAutoHideDebugInfo(void) { DMAutoHideDebugInfo(); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideHandlePointerPull(void) { return DMAutoHideHandlePointerPull(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideIPadHover(CGPoint n, BOOL inside) { DMAutoHideIPadHover(n, inside); }
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHideLayout(void) { return DMAutoHideLayout(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideNoteFrame(UIView *stage) { DMAutoHideNoteFrame(stage); }
MSBD_INTERNAL BOOL MSBDMenu_DMAutoHidePref(void) { return DMAutoHidePref(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideRefreshTimerIfStarted(void) { DMAutoHideRefreshTimerIfStarted(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMAutoHideShiftOf(UIView *stage) { return DMAutoHideShiftOf(stage); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideStart(void) { DMAutoHideStart(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideTVPointerOnIPad(void) { DMAutoHideTVPointerOnIPad(); }
MSBD_INTERNAL void MSBDMenu_DMAutoHideTVSystemHover(UIHoverGestureRecognizer *g, BOOL inside) { DMAutoHideTVSystemHover(g, inside); }
MSBD_INTERNAL CGFloat MSBDMenu_DMAutoHideTitleShiftOf(UIView *stage) { return DMAutoHideTitleShiftOf(stage); }
MSBD_INTERNAL void MSBDMenu_DMBarRevealInit(void) { DMBarRevealInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMBarRevealPointerPull(void) { return DMBarRevealPointerPull(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarKnownHeight(void) { return DMMenuBarKnownHeight(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarStockHeight(void) { return DMMenuBarStockHeight(); }
MSBD_INTERNAL __typeof__(gDMMenuBarH) *MSBDMenu_gDMMenuBarH_ref(void) { return &gDMMenuBarH; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSBFakePointer) *MSBDMenu_gSBFakePointer_ref(void) { return &gSBFakePointer; }
#endif
MSBD_INTERNAL __typeof__(gSMRetopPending) *MSBDMenu_gSMRetopPending_ref(void) { return &gSMRetopPending; }
MSBD_INTERNAL __typeof__(gSMRetopTries) *MSBDMenu_gSMRetopTries_ref(void) { return &gSMRetopTries; }
