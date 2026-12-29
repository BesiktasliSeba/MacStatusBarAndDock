// MSBDBarLayout.x -- the menu bar module (M04), one of its unit files: the bar's layout: every %group MSBDMenuBarMain block (one Logos group, kept in
// one file and in its order), the strip, the bar's own actions kept away, Control Center's region over our icons. Moved out of MSBDMenuBar.x
// unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files share is in MSBDMenuBarInternal.h.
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
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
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
#include "../common/BarStatusIcon.h"   // (which views in the bar are status icons: ours stand left of the first)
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
#include "../common/KeyboardPillRule.h"
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
MSBD_INTERNAL BOOL (*MSBDWin_gTidyKeyboardPill_ref(void));
#ifndef gTidyKeyboardPill
#define gTidyKeyboardPill (*MSBDWin_gTidyKeyboardPill_ref())
#endif
// (382f: where the status icons start in the bar's leading coordinates, left-to-right and right-to-left: the 16-18 keyboard button's place.
//  gStatusIconsLeft stays the iPadOS 15 pill's, 0 right-to-left.)
static CGFloat gPill16IconsLead = 0.0;

// ---- Keyboard Button in Status Bar (iPadOS 16-18): status-bar buttons & state ----
MSBD_MENU_BAR_SHARED const void *kPill16KBIconKey = &kPill16KBIconKey;
MSBD_MENU_BAR_SHARED const void *kPill16KBButtonKey = &kPill16KBButtonKey;
MSBD_MENU_BAR_SHARED const void *kPill16MicIconKey = &kPill16MicIconKey;
MSBD_MENU_BAR_SHARED const void *kPill16MicButtonKey = &kPill16MicButtonKey;
static int gPill16SwitchTok = -1;
static int gPill16StateTok = -1;
static uint64_t gPill16LastPublishedSwitch = UINT64_MAX;
static BOOL gPill16SwitchOn = NO;
MSBD_MENU_BAR_SHARED BOOL gPill16Active = NO;
MSBD_MENU_BAR_SHARED BOOL gPill16HasMic = NO;
MSBD_MENU_BAR_SHARED BOOL gPill16Dictating = NO;
MSBD_MENU_BAR_SHARED int gPill16Pid = 0;
MSBD_MENU_BAR_SHARED uint32_t gPill16SceneHash = 0;
static int gPill16NotchCount = 0;
static double gPill16NotchLo[4];
static double gPill16NotchHi[4];

static void DMPill16SetNotches(int n, const double *lo, const double *hi) {
    if (n < 0 || !lo || !hi) n = 0;
    if (n > 4) n = 4;
    gPill16NotchCount = n;
    for (int i = 0; i < n; i++) { gPill16NotchLo[i] = lo[i]; gPill16NotchHi[i] = hi[i]; }
}

@interface DMPill16BarTarget : NSObject
- (void)openMenu:(UIButton *)btn;
- (void)tapMic:(UIButton *)btn;
@end
@implementation DMPill16BarTarget
- (void)openMenu:(UIButton *)btn { DMPill16OpenMenuFromButton(btn); }
- (void)tapMic:(UIButton *)btn { DMPill16TapMicFromButton(btn); }
@end
static DMPill16BarTarget *gPill16BarTarget = nil;

static void DMPill16ShowIn(UIView *fg, BOOL shown) {
    ((UIView *)objc_getAssociatedObject(fg, kPill16KBIconKey)).hidden = !shown;
    ((UIView *)objc_getAssociatedObject(fg, kPill16KBButtonKey)).hidden = !shown;
    ((UIView *)objc_getAssociatedObject(fg, kPill16MicIconKey)).hidden = !shown || !gPill16HasMic;
    ((UIView *)objc_getAssociatedObject(fg, kPill16MicButtonKey)).hidden = !shown || !gPill16HasMic;
}

// The bar's word to the apps: the switch, and for which app's window our button is on screen right now. One look over every bar of ours, after each
// layout and in the watcher's tick (a bar may fade without a layout): Split View can have a bar over each half, and a bar nobody sees lays itself
// out too. The widest one on screen with the button placed (its icon's tag: for whom) shows it. None of them -- no room, another app's name, no
// clock (the half without it, after the halves change places), locked, hidden, gone -- names nobody, and the app keeps iPadOS's own button.
// (Each bar used to say "there is room" to every app, and said nothing when its layout ended early: an app hid its button for a bar that drew none.)
MSBD_MENU_BAR_SHARED void DMPill16Publish(void) {
    uint64_t typing = gPill16SwitchOn && gPill16Active ? MSBDKeyboardPill16Who(gPill16Pid, gPill16SceneHash) : 0ULL;
    UIView *best = nil;
    if (typing) for (UIView *fg in gCopies.allObjects) {
        UIView *kb = objc_getAssociatedObject(fg, kPill16KBIconKey);
        if (!kb || (uint64_t)kb.tag != typing) continue;
        BOOL seen = fg.window && !fg.window.hidden && DMEffectiveAlpha(fg) >= 0.05;
        BOOL better = seen && (!best || fg.bounds.size.width > best.bounds.size.width + 0.5);
        if (better && best) DMPill16ShowIn(best, NO);
        if (better) best = fg;
        DMPill16ShowIn(fg, better || !seen);
    }
#if DEBUG
    if (gPill16SwitchOn) {   // (every bar of ours, whenever anything about it changes)
        static NSString *toldBars = nil;
        NSMutableString *o = [NSMutableString stringWithFormat:@"typing pid %d scene %u", gPill16Active ? gPill16Pid : 0, gPill16SceneHash];
        for (UIView *fg in gCopies.allObjects) {
            UIView *kb = objc_getAssociatedObject(fg, kPill16KBIconKey);
            [o appendFormat:@"; %@ %p %.0f pt at %.0f, window hidden %d, alpha %.2f, %@, placed %d, shown %d%@", NSStringFromClass([fg.window class]), fg, fg.bounds.size.width,
             [fg convertPoint:CGPointZero toView:nil].x, !fg.window || fg.window.hidden, DMEffectiveAlpha(fg), objc_getAssociatedObject(fg, @selector(DMPill16Publish)) ?: @"no layout",
             typing && (uint64_t)kb.tag == typing, kb && !kb.hidden, fg == best ? @" NAMED" : @""];
        }
        if (![toldBars isEqualToString:o]) { toldBars = [o copy]; DMLog([@"[kbpill16] bars: " stringByAppendingString:o]); }
    }
#endif
    uint64_t want = MSBDKeyboardPillSwitchPack(gPill16SwitchOn ? true : false, best ? typing : 0ULL);
    if (gPill16SwitchTok == -1) {
        int tok = -1;
        if (notify_register_check(kMSBDKeyboardPillSwitchNotify, &tok) == NOTIFY_STATUS_OK && tok != -1) gPill16SwitchTok = tok;
    }
    if (gPill16SwitchTok == -1) return;
    if (want == gPill16LastPublishedSwitch) return;
    gPill16LastPublishedSwitch = want;
    notify_set_state(gPill16SwitchTok, want);
    notify_post(kMSBDKeyboardPillSwitchNotify);
}

static void DMPill16SyncState(void) {
    if (!MSBDKeyboardPillAppBridgeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion) || !gTidyKeyboardPill || gStockBar) {
        gPill16Active = NO; gPill16HasMic = NO; gPill16Dictating = NO; gPill16Pid = 0; gPill16SceneHash = 0;
        return;
    }
    if (gPill16StateTok == -1) {
        int tok = -1;
        if (notify_register_dispatch(kMSBDKeyboardPill16StateNotify, &tok, dispatch_get_main_queue(), ^(int t) {
            (void)t;
            DMPill16SyncState();
            for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        }) == NOTIFY_STATUS_OK && tok != -1) gPill16StateTok = tok;
    }
    if (gPill16StateTok == -1) {
        gPill16Active = NO; gPill16HasMic = NO; gPill16Dictating = NO; gPill16Pid = 0; gPill16SceneHash = 0;
        return;
    }
    uint64_t word = 0;
    int pid = 0;
    uint32_t sh = 0;
    bool hasMic = false, dictating = false;
    if (notify_get_state(gPill16StateTok, &word) == NOTIFY_STATUS_OK && MSBDKeyboardPill16Unpack(word, &pid, &sh, &hasMic, &dictating)) {
        if (pid == (int)getpid() || kill(pid, 0) == 0 || errno != ESRCH) {
            gPill16Active = YES;
            gPill16Pid = pid;
            gPill16SceneHash = sh;
            gPill16HasMic = hasMic ? YES : NO;
            gPill16Dictating = dictating ? YES : NO;
            return;
        }
        notify_set_state(gPill16StateTok, 0ULL);
    }
    gPill16Active = NO; gPill16HasMic = NO; gPill16Dictating = NO; gPill16Pid = 0; gPill16SceneHash = 0;
}

// What else is drawn in the bar before the status icons' start (iconsLeft), as spans in the bar's leading coordinates, for
// MSBDKeyboardPill16BarLayoutClear (common/KeyboardPillRule.h): every live view in the bar's right part but the buttons' own, our hit areas and
// plain containers. 382f: a view that draws nothing never counts. iPadOS 17 and 18 keep three _UILumaTrackingBackdropView in the status bar,
// 16 pt squares at its two ends and its middle that only measure the screen's brightness behind the bar; the one in the middle was taken for the
// buttons' right neighbour, so they sat mid-bar (in a window) or left of the multitasking dots (full screen) instead of beside the icons.
static int DMPill16DrawnViews(UIView *fg, BOOL rtl, CGFloat iconsLeft, CGFloat leftEnd, double *lo, double *hi, int max) {
    int n = 0;
    if (!fg || !lo || !hi || max <= 0 || !(iconsLeft > 0.0)) return 0;
    UIView *kbIcon = objc_getAssociatedObject(fg, kPill16KBIconKey);
    UIView *micIcon = objc_getAssociatedObject(fg, kPill16MicIconKey);
    CGFloat barW = fg.bounds.size.width;
    CGFloat minRightX = barW * 0.35;
    Class btnCls = objc_getClass("DMAXButton");
    Class lumaCls = objc_getClass("_UILumaTrackingBackdropView");
    NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithArray:fg.subviews];
    while (stack.count && n < max) {
        UIView *v = stack.lastObject;
        [stack removeLastObject];
        if (!v || v.hidden || v.alpha < 0.01) continue;
        if (v == kbIcon || v == micIcon) continue;
        if (btnCls && [v isKindOfClass:btnCls]) continue;
        if (lumaCls && [v isKindOfClass:lumaCls]) continue;
        if (MSBDBarIsPointerHelper(v)) continue;   // (nor the pointer's light on an icon, which is a little wider than it)
        BOOL plainContainer = [v isMemberOfClass:[UIView class]] || [v isKindOfClass:[UIScrollView class]];
        if (plainContainer) {
            if (v.clipsToBounds && (v.bounds.size.width < 1.0 || v.bounds.size.height < 1.0)) continue;
            if (v.subviews.count > 0) { [stack addObjectsFromArray:v.subviews]; continue; }
            CGFloat bga = 0.0;
            if (v.backgroundColor) [v.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&bga];
            if (!v.layer.contents && bga <= 0.01) continue;
        }
        CGRect r = DMBarRect(fg, rtl, [v convertRect:v.bounds toView:fg]);
        if (!(r.size.width >= 2.0) || !(r.size.height >= 2.0) || r.size.width > barW * 0.25) continue;
        CGFloat x = CGRectGetMinX(r);
        if (CGRectGetMaxX(r) > leftEnd + 1.5 && x >= minRightX && x < iconsLeft) {
            lo[n] = x; hi[n] = CGRectGetMaxX(r); n++;
#if DEBUG
            static NSString *told = nil;
            NSString *now = [NSString stringWithFormat:@"%@ %.1f..%.1f", NSStringFromClass([v class]), x, CGRectGetMaxX(r)];
            if (![told isEqualToString:now]) { told = now; DMLog([NSString stringWithFormat:@"[kbpill16] a drawn view before the icons' start %.1f: %@", iconsLeft, now]); }
#endif
        }
    }
    return n;
}

__attribute__((noinline)) MSBD_MENU_BAR_SHARED void DMPill16LayoutBar(UIView *fg, BOOL rtl, BOOL locked, BOOL isTV,
                                                                      CGFloat barH, CGFloat midY, CGFloat fontPt, CGFloat k,
                                                                      CGFloat laidLeft, CGFloat leftEnd, BOOL activeAppMatches) {
    UIImageView *kbIcon = objc_getAssociatedObject(fg, kPill16KBIconKey);
    UIButton *kbBtn = objc_getAssociatedObject(fg, kPill16KBButtonKey);
    UIImageView *micIcon = objc_getAssociatedObject(fg, kPill16MicIconKey);
    UIButton *micBtn = objc_getAssociatedObject(fg, kPill16MicButtonKey);
    // (382f: right-to-left too, mirrored -- laidLeft, leftEnd and the dots' zones are in the bar's leading coordinates.)
    BOOL want = !isTV && !locked && activeAppMatches && gTidyKeyboardPill && !gStockBar && gPill16Active
             && MSBDKeyboardPillAppBridgeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
    kbIcon.tag = 0;   // (not placed, until the end of this function)
    if (!want) { DMPill16ShowIn(fg, NO); return; }
    if (!gPill16BarTarget) gPill16BarTarget = [DMPill16BarTarget new];
    if (!kbIcon) {
        kbIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
        kbIcon.contentMode = UIViewContentModeScaleAspectFit;
        kbIcon.userInteractionEnabled = NO;
        [fg addSubview:kbIcon];
        objc_setAssociatedObject(fg, kPill16KBIconKey, kbIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        kbBtn = [DMAXButton buttonWithType:UIButtonTypeCustom];
        kbBtn.pointerInteractionEnabled = DMButtonPointerEffects();
        kbBtn.accessibilityLabel = @"Keyboard";
        kbBtn.accessibilityHint = @"Opens the keyboard options menu.";
        [kbBtn addTarget:gPill16BarTarget action:@selector(openMenu:) forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:kbBtn];
        objc_setAssociatedObject(fg, kPill16KBButtonKey, kbBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!micIcon) {
        micIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
        micIcon.contentMode = UIViewContentModeScaleAspectFit;
        micIcon.userInteractionEnabled = NO;
        [fg addSubview:micIcon];
        objc_setAssociatedObject(fg, kPill16MicIconKey, micIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        micBtn = [DMAXButton buttonWithType:UIButtonTypeCustom];
        micBtn.pointerInteractionEnabled = DMButtonPointerEffects();
        micBtn.accessibilityLabel = @"Dictation";
        micBtn.accessibilityHint = @"Starts or stops dictation.";
        [micBtn addTarget:gPill16BarTarget action:@selector(tapMic:) forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:micBtn];
        objc_setAssociatedObject(fg, kPill16MicButtonKey, micBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:MAX(11.0, fontPt + 0.5) weight:UIImageSymbolWeightMedium];
    UIImage *kbGlyph = [UIImage systemImageNamed:@"keyboard" withConfiguration:symCfg] ?: [UIImage systemImageNamed:@"keyboard"];
    kbIcon.image = [kbGlyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    NSString *micSymName = gPill16Dictating ? @"mic.fill" : @"mic";
    UIImage *micGlyph = [UIImage systemImageNamed:micSymName withConfiguration:symCfg] ?: [UIImage systemImageNamed:@"mic"];
    micIcon.image = [micGlyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];

    CGFloat kbW = kbIcon.image ? ceil(kbIcon.image.size.width) : ceil(18.0 * k);
    CGFloat kbH = kbIcon.image ? ceil(kbIcon.image.size.height) : ceil(13.0 * k);
    CGFloat micW = micIcon.image ? ceil(micIcon.image.size.width) : ceil(12.0 * k);
    CGFloat micH = micIcon.image ? ceil(micIcon.image.size.height) : ceil(14.0 * k);
    // (382f: beside the icons -- one gap left of where the status icons start, moved only by a drawn view or a dots zone in that very place)
    CGFloat iconsLeft = (laidLeft > 0.0 && laidLeft <= fg.bounds.size.width) ? laidLeft : 0.0;   // (0: no icons in this bar, so no place either)
    double viewLo[kMSBDKeyboardPill16MaxViews], viewHi[kMSBDKeyboardPill16MaxViews];
    int viewCount = DMPill16DrawnViews(fg, rtl, iconsLeft, leftEnd, viewLo, viewHi, kMSBDKeyboardPill16MaxViews);
    double kbX = 0.0, micX = 0.0;
    BOOL fits = MSBDKeyboardPill16BarLayoutClear(iconsLeft, leftEnd, k, kbW, micW, gPill16HasMic ? true : false,
                                                 gPill16NotchCount, gPill16NotchLo, gPill16NotchHi, viewCount, viewLo, viewHi, &kbX, &micX);
#if DEBUG
    {
        static NSString *toldPlace = nil;
        NSString *place = [NSString stringWithFormat:@"icons start %.1f, titles end %.1f, k %.3f, keyboard %.1f (w %.1f)%@, drawn views in the way %d, dots zones %d, fits %d, rtl %d",
                           iconsLeft, leftEnd, k, kbX, kbW, gPill16HasMic ? [NSString stringWithFormat:@", mic %.1f (w %.1f)", micX, micW] : @"", viewCount, gPill16NotchCount, fits, rtl];
        if (![toldPlace isEqualToString:place]) { toldPlace = place; DMLog([@"[kbpill16] place: " stringByAppendingString:place]); }
    }
#endif
    if (!fits) { DMPill16ShowIn(fg, NO); return; }
    UIColor *tint = gStatusTextColor ?: [UIColor whiteColor];
    kbIcon.tintColor = tint;
    kbIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(kbX, midY - kbH / 2.0, kbW, kbH));
    kbBtn.frame = DMBarRect(fg, rtl, CGRectMake(kbX - 4.0 * k, 0.0, kbW + 8.0 * k, barH));
    [fg bringSubviewToFront:kbIcon];
    [fg bringSubviewToFront:kbBtn];
    if (gPill16HasMic) {
        micIcon.tintColor = tint;
        micIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(micX, midY - micH / 2.0, micW, micH));
        micBtn.frame = DMBarRect(fg, rtl, CGRectMake(micX - 4.0 * k, 0.0, micW + 8.0 * k, barH));
        [fg bringSubviewToFront:micIcon];
        [fg bringSubviewToFront:micBtn];
    }
    kbIcon.tag = (NSInteger)MSBDKeyboardPill16Who(gPill16Pid, gPill16SceneHash);
    DMPill16ShowIn(fg, YES);
}
// ---- END Keyboard Button in Status Bar 16-18 ----

static BOOL DMPill16PidMatchesActive(int pid, SBApplication *frontApp, BOOL barNative) {
    if (pid <= 0 || barNative) return NO;
    SEL pidSel = NSSelectorFromString(@"pid");
    if (frontApp) {
        id ps = DMCall(frontApp, @"processState");
        int fp = (ps && [ps respondsToSelector:pidSel]) ? ((int (*)(id, SEL))objc_msgSend)(ps, pidSel) : 0;
        if (fp == pid) return YES;
    }
    id spotScene = MSBDCoreBridgeScene(@"com.apple.Spotlight");
    if (spotScene) {
        id proc = [spotScene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [spotScene valueForKey:@"clientProcess"] : nil;
        int sp = (proc && [proc respondsToSelector:pidSel]) ? ((int (*)(id, SEL))objc_msgSend)(proc, pidSel) : 0;
        if (sp == pid) return YES;
    }
    return NO;
}

MSBD_MENU_BAR_SHARED void DMPill16ApplyPref(BOOL on) {
    gPill16SwitchOn = on && MSBDKeyboardPillAppBridgeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
    DMPill16SyncState();
    DMPill16Publish();
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
%group MSBDMenuBarMain
// ---- Mute icon (Settings > Status Bar > Audio > Show Mute Icon) ----
%hook SBRingerControl
- (void)setRingerMuted:(BOOL)muted {
    %orig;
    if (!gRingerControl) gRingerControl = self;
    if (gShowMuteIcon) DMRingerChanged(muted, @"set");   // (switched off: left alone; the next layout reads the state again once it is on)
}
%end
%end
// ==== SECTION: MenuStrip.h ====
// statusbar/MenuStrip.h -- Scroll Menus That Don't Fit (1.8.8.2), SpringBoard's side. Included by StatusBar.x before the bar's layout hook; the
// layout (-dm_layoutLogoBody) calls DMStripLayout once the rule of the bar's two ends (common/BarEnds.h) has laid the titles out. The numbers:
// common/MenuStrip.h (plain C, Mac-tested: tools/test-menustrip.sh; the real layout with this code: tools/test-barends.sh).
//
// When: Settings > Status Bar > Scroll Menus That Don't Fit on (gScrollMenus: on unless switched off), an app in front showing its own menus (Show
// Apps' Own Menus), and the two ends' rule left one or more of them out (a narrow bar in portrait, a larger Menu Bar Size, many status icons).
// Then the titles between the app's name and our Go -- File, Edit and the app's own -- are a strip: whole titles from its first one, a chevron at
// each cut edge, the one after them a title gap after the last title shown, our Go, Window, Display and Audio a title gap after that (1.8.9.5;
// before, ours sat at a fixed place and the room the next whole title could not use stayed empty before Go). Anywhere else (room for every title,
// the switch off, our Finder, the Lock Screen) this does nothing and the bar is exactly as before.
// How it moves: a finger swiped sideways on it (fingers only: the pointer's click and drag stays a click), a trackpad's two-finger scroll and a mouse
// wheel over it, and a click or tap on a chevron (the next or the previous page; an assistive feature uses the chevrons as buttons too, "More
// Menus" and "Previous Menus"). Never while one of our menus is open on that screen: no title moves under an open menu (F-7, AppMenus.h
// DMAMTitlesToLay), and a touch then goes to the menu's catch-all as before. Each display's bar is its own (the iPad's, the TV's: B69): where the
// strip of each starts is kept per display, for the app in front there, until another app comes to the front, one with a strip or not (back
// at its start).
// The bar's region actions (iPadOS's Notification Center and Control Center from the bar) never start in the strip's room: it is ours
// (StatusBar.x DMPointOverOurControl), as the titles are. That room ends where its items shown end (shownEnd: ours follow there, with their own
// buttons; a swipe or a scroll over Go never moves the strip).
#include "../common/MenuStrip.h"

#ifndef MSBD_STRIP_REFUSED
#define MSBD_STRIP_REFUSED(fg, in)   // (the Mac test's look at a strip refused for its room: tools/test-barends.m; nothing here)
#endif

// Per display (0 the iPad's own bars, 1 another display's): the app the strip was last moved for, and the title it starts with (nil: the start).
static NSString *gStripBundle[2], *gStripFirst[2];

// A copy's strip as its last layout made it (kStripStateKey; none while the bar has no strip): what the gestures and the chevrons move.
@interface DMStripState : NSObject {
@public
    MSBDStripIn in;
    int first, count, display;
    BOOL rtl, ours;   // (ours: our Go, Window, Display and Audio are titles of the strip too -- no room beside it for them)
    CGFloat k;
    CGFloat shownEnd;   // (where its room ends now: its items shown, ours after them; with ours in it, its whole room, in.end)
    CGFloat stableEnd;  // (the titles' end the date goes by: ours after the page that reaches furthest; with ours in it, in.end)
}
@property (nonatomic, copy) NSArray<NSString *> *names;
@property (nonatomic, copy) NSString *bundle;
@end
@implementation DMStripState
@end

// The chevron's picture: pointing toward the leading edge before the titles, the trailing edge after them (right to left: mirrored).
static UIImage *DMStripChevronImage(UIFont *font, BOOL pointsLeft) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    CGFloat pt = MAX(6.0, round(font.pointSize * 0.85));
    NSString *key = [NSString stringWithFormat:@"%.1f/%d", pt, pointsLeft];
    UIImage *img = cache[key];
    if (!img) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightSemibold];
        img = [[UIImage systemImageNamed:pointsLeft ? @"chevron.left" : @"chevron.right" withConfiguration:cfg] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        if (img) { if (cache.count > 16) [cache removeAllObjects]; cache[key] = img; }
    }
    return img;
}
static CGFloat DMStripChevronWidth(UIFont *font) { UIImage *i = DMStripChevronImage(font, YES); return i ? ceil(i.size.width) : ceil(font.pointSize * 0.6); }

static void DMStripPage(UIView *fg, int dir);
// One chevron (before the titles, or after them): its picture and its button, whose touch area reaches 8 pt x k either side as a title's does.
__attribute__((noinline)) static void DMStripChevron(UIView *fg, BOOL rtl, BOOL before, BOOL show, CGFloat x, CGFloat midY, CGFloat k, UIFont *font) {
    const void *iconKey = before ? kStripPrevIconKey : kStripNextIconKey, *buttonKey = before ? kStripPrevButtonKey : kStripNextButtonKey;
    UIImageView *icon = objc_getAssociatedObject(fg, iconKey);
    UIButton *btn = objc_getAssociatedObject(fg, buttonKey);
    if (!show) { icon.hidden = YES; btn.hidden = YES; return; }
    UIImage *img = DMStripChevronImage(font, before != rtl);
    if (!img) { icon.hidden = YES; btn.hidden = YES; return; }
    if (!icon) {
        icon = [UIImageView new];
        icon.userInteractionEnabled = NO;
        icon.isAccessibilityElement = NO;   // (its button is the element)
        [fg addSubview:icon];
        objc_setAssociatedObject(fg, iconKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAXButton *b = [DMAXButton buttonWithType:UIButtonTypeCustom];
        b.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight only with its own pointer, as the titles')
        b.accessibilityLabel = before ? @"Previous Menus" : @"More Menus";
        b.accessibilityHint = before ? @"Shows the menus before these." : @"Shows the menus after these.";
        __weak UIView *weakFg = fg;
        int dir = before ? -1 : 1;
        [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { UIView *f = weakFg; if (f) DMStripPage(f, dir); }] forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:b];
        objc_setAssociatedObject(fg, buttonKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        btn = b;
    }
    if (icon.image != img) icon.image = img;
    CGSize s = img.size;
    icon.frame = DMBarSnapRect(fg, rtl, CGRectMake(x, midY + kTitleDrop * k - s.height / 2.0, s.width, s.height));
    btn.frame = DMBarRect(fg, rtl, CGRectMake(x - 8.0 * k, 0, s.width + 16.0 * k, DMBarCopyHeight(fg)));
    icon.hidden = btn.hidden = NO;
    [fg bringSubviewToFront:icon];
    [fg bringSubviewToFront:btn];
}

// No strip on this copy (any more): the chevrons go, the record with them.
__attribute__((noinline)) static void DMStripOff(UIView *fg) {
    if (!objc_getAssociatedObject(fg, kStripStateKey) && !objc_getAssociatedObject(fg, kStripPrevIconKey)) return;
    const void *keys[] = { kStripPrevIconKey, kStripPrevButtonKey, kStripNextIconKey, kStripNextButtonKey };
    for (unsigned i = 0; i < sizeof keys / sizeof keys[0]; i++) ((UIView *)objc_getAssociatedObject(fg, keys[i])).hidden = YES;
    if (objc_getAssociatedObject(fg, kStripStateKey) && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[menustrip] %p: no strip", fg]);
    objc_setAssociatedObject(fg, kStripStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// Whether p (in the copy's own coordinates) lies in its strip's room, the chevrons' touch areas included. Never on a copy laid out locked or
// collapsing (its chevrons hidden there by DMHideAppBarItemsOf; the narrow layout ends the strip, DMStripOff).
__attribute__((noinline)) static BOOL DMStripInRoom(UIView *fg, CGPoint p) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    if (!st || p.y < 0.0 || p.y > fg.bounds.size.height || fg.bounds.size.width < 300.0 || [objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue]) return NO;
    CGFloat lead = st->rtl ? fg.bounds.size.width - p.x : p.x;
    return lead >= st->in.start - 8.0 * st->k && lead <= st->shownEnd + 8.0 * st->k;
}

// Our titles after the app's, as the bar lays them (the same rules as the room kept for them, AppMenus.h's reserve in -dm_layoutLogoBody): Go
// always, Window while windowing, Display while a display is connected, Audio while something plays. Bit 0 Go, 1 Window, 2 Display, 3 Audio.
static int DMStripOursWanted(void) {
    return 1 | ((DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) ? 2 : 0) | (DMDispMenuWanted() ? 4 : 0) | (gAudioTabShown ? 8 : 0);
}
// A title's keys and what its tap opens: our Edit, Go, Window, Display, Audio (NO: one of the app's own, in a slot).
static BOOL DMStripTitleKeys(NSString *t, const void **lk, const void **bk, const void **pk, void (^*tap)(UIButton *)) {
    if ([t isEqualToString:kMSBDAppMenuEdit]) { *lk = kEditLabelKey; *bk = kEditButtonKey; *pk = kEditPillKey; *tap = ^(UIButton *b) { DMLog(@"[editbutton] tapped"); DMOpenEditMenu(b); }; return YES; }
    if ([t isEqualToString:@"Go"]) { *lk = kGoLabelKey; *bk = kGoButtonKey; *pk = kGoPillKey; *tap = ^(UIButton *b) { DMLog(@"[gobutton] tapped"); DMOpenGoMenu(b); }; return YES; }
    if ([t isEqualToString:@"Window"]) { *lk = kWinLabelKey; *bk = kWinButtonKey; *pk = kWinPillKey; *tap = ^(UIButton *b) { DMLog(@"[winbutton] tapped"); DMOpenWindowMenu(b); }; return YES; }
    if ([t isEqualToString:@"Display"]) { *lk = kDispLabelKey; *bk = kDispButtonKey; *pk = kDispPillKey; *tap = ^(UIButton *b) { DMLog(@"[dispbutton] tapped"); DMDispMenuOpen(b); }; return YES; }
    if ([t isEqualToString:@"Audio"]) { *lk = kAudioLabelKey; *bk = kAudioButtonKey; *pk = kAudioPillKey; *tap = ^(UIButton *b) { DMLog(@"[audiobutton] tapped"); DMOpenAudioMenu(b); }; return YES; }
    return NO;
}

static void DMStripAttach(UIView *fg);
// The strip, laid out after the two ends' rule laid the titles out (appRight: the app's name's end; stripEnd: where the room kept for our own titles
// starts, titleMaxRight less it; titleMaxRight: the titles' end). amShown, the app's own titles shown, in their slots' order, is made again here.
// No room for a strip beside ours (a narrow bar at a larger size, a long app name with the traffic lights, many of ours, many icons): ours join it,
// every title after the app's name scrolls, nothing is left out. Not even room for that: the two ends' rule as it is.
// YES: the strip is in use, and leftEnd is the titles' end for the date's turn (the same from every page: ours after the page that reaches
// furthest, or with ours in it the strip's whole room). NO: nothing changed (the chevrons hidden, if any).
__attribute__((noinline)) static BOOL DMStripLayout(UIView *fg, BOOL rtl, UIFont *timeFont, CGFloat centreY, CGFloat k, NSString *bundle, int display,
                                                    NSArray<NSString *> *amWant, NSMutableArray<NSString *> *amShown, CGFloat appRight,
                                                    CGFloat stripEnd, CGFloat titleMaxRight, CGFloat *leftEnd) {
    // (the place is the app in front's: another app at the front of this display, with a strip or without one -- every title fits, or it has no
    //  menus of its own --, and the strip starts again from its first title. 1.8.8.2: reset only where a strip was laid out, so Safari came back
    //  where it was left after Clock, on iPadOS 17.5.1. The Home Screen and our Finder, no app's titles, keep it)
    if (bundle.length && display >= 0 && display <= 1 && ![gStripBundle[display] isEqualToString:bundle]) { gStripBundle[display] = [bundle copy]; gStripFirst[display] = nil; }
    if (!gScrollMenus || !bundle.length || appRight <= 0 || !amWant.count || amShown.count >= amWant.count || display < 0 || display > 1) { DMStripOff(fg); return NO; }
    NSMutableArray<NSString *> *names = [NSMutableArray array];   // (the strip's titles: File before our Edit, the app's others after it)
    if ([amWant containsObject:kMSBDAppMenuFile]) [names addObject:kMSBDAppMenuFile];
    [names addObject:kMSBDAppMenuEdit];
    for (NSString *t in amWant) if (![t isEqualToString:kMSBDAppMenuFile] && ![t isEqualToString:kMSBDAppMenuEdit] && names.count < kMSBDStripMax) [names addObject:t];
    MSBDStripIn in;
    memset(&in, 0, sizeof in);
    in.n = (int)names.count;
    for (int i = 0; i < in.n; i++) in.w[i] = DMAMTitleWidth(names[i], timeFont);
    in.gap = kTitleGap * k; in.chev = DMStripChevronWidth(timeFont); in.minShown = kTitleMinShown;
    { CGFloat sc = MSBDScreenScaleForView(fg); in.start = MSBDPixelRound(appRight, sc) + kTitleGap * k; in.end = floor(stripEnd * sc) / sc; }
    BOOL withOurs = NO;
    if (!MSBDStripRoomOK(&in)) {   // (no room beside ours: ours in the strip, to the titles' end)
        int want = DMStripOursWanted();
        NSArray<NSString *> *ourNames = @[@"Go", @"Window", @"Display", @"Audio"];
        for (int i = 0; i < 4; i++) if (((want >> i) & 1) && names.count < kMSBDStripMax) [names addObject:ourNames[i]];
        in.n = (int)names.count;
        for (int i = 0; i < in.n; i++) in.w[i] = DMAMTitleWidth(names[i], timeFont);
        in.end = titleMaxRight;
        if (!MSBDStripRoomOK(&in)) { MSBD_STRIP_REFUSED(fg, &in); DMStripOff(fg); return NO; }   // (too little room even for that: the two ends' rule as it is)
        withOurs = YES;
    }
    DM_FEATURE_MARK("scroll-menus");
    NSUInteger at = gStripFirst[display] ? [names indexOfObject:gStripFirst[display]] : 0;
    MSBDStripOut o = MSBDStripAt(&in, at == NSNotFound ? 0 : (int)at);
    // the titles shown, whole (the first one cut short only when it alone is wider than the room); the others hidden with their highlights
    NSMutableSet<NSString *> *shown = [NSMutableSet set];
    [amShown removeAllObjects];
    for (int j = 0; j < o.count; j++) {
        NSString *t = names[o.first + j];
        // (a whole title is laid out whole however close to the titles' end it ends: DMLayoutTitle's least room, kTitleMinShown, is for a title
        //  cut short -- Go, 19 pt, the strip's last title with no window engine, else hid there and could not be reached from any page)
        CGFloat x = o.x[j], maxRight = (j == o.count - 1 && o.lastW < in.w[o.first + j]) ? x + o.lastW : MAX(titleMaxRight, x + kTitleMinShown);
        const void *lk = NULL, *bk = NULL, *pk = NULL; void (^tap)(UIButton *) = nil;
        if (DMStripTitleKeys(t, &lk, &bk, &pk, &tap)) {
            if (DMLayoutTitle(fg, rtl, lk, bk, pk, t, UIFontWeightRegular, timeFont, centreY, x, maxRight, tap) > 0) [shown addObject:t];
        } else {
            NSUInteger slot = amShown.count;
            if (slot >= kMSBDAppMenuSlots) break;
            if (DMLayoutTitle(fg, rtl, &gAMLabelKeys[slot], &gAMButtonKeys[slot], &gAMPillKeys[slot], t, UIFontWeightRegular, timeFont, centreY, x, maxRight,
                              ^(UIButton *b) { DMOpenAppOwnMenu(b); }) > 0) [amShown addObject:t];
        }
    }
    for (NSString *t in withOurs ? @[kMSBDAppMenuEdit, @"Go", @"Window", @"Display", @"Audio"] : @[kMSBDAppMenuEdit]) {   // (ours the strip does not show now)
        const void *lk = NULL, *bk = NULL, *pk = NULL; void (^tap)(UIButton *) = nil;
        if ([shown containsObject:t] || !DMStripTitleKeys(t, &lk, &bk, &pk, &tap)) continue;
        ((UIView *)objc_getAssociatedObject(fg, lk)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, bk)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, pk)).hidden = YES;
    }
    DMStripChevron(fg, rtl, YES, o.prev, o.prevX, centreY, k, timeFont);
    DMStripChevron(fg, rtl, NO, o.next, o.nextX, centreY, k, timeFont);
    CGFloat shownEnd = MSBDStripShownEnd(&in, &o), stableEnd = withOurs ? in.end : MSBDStripWidestEnd(&in);
    if (!withOurs) {
        // ours a title gap after the strip's last item (the chevron after the titles, or the last title), each a title gap after the one before:
        // no empty room before Go (1.8.9.5; each as the two ends' rule laid it out: shown, or not wanted). They move with the page shown; the date
        // goes by the page that reaches furthest (stableEnd), so it stays as it is while the strip moves.
        const void *ours[4][3] = { { kGoLabelKey, kGoButtonKey, kGoPillKey }, { kWinLabelKey, kWinButtonKey, kWinPillKey },
                                   { kDispLabelKey, kDispButtonKey, kDispPillKey }, { kAudioLabelKey, kAudioButtonKey, kAudioPillKey } };
        CGFloat x = shownEnd + in.gap, sx = stableEnd + in.gap;
        for (int i = 0; i < 4; i++) {
            UILabel *l = objc_getAssociatedObject(fg, ours[i][0]);
            if (!l || l.hidden || !l.text.length) continue;
            CGFloat r = DMLayoutTitle(fg, rtl, ours[i][0], ours[i][1], ours[i][2], l.text, UIFontWeightRegular, timeFont, centreY, x, titleMaxRight, ^(UIButton *b) {});
            if (r > 0) { stableEnd = sx + (r - x); sx = stableEnd + in.gap; x = r + in.gap; }
        }
    }
    DMStripState *was = objc_getAssociatedObject(fg, kStripStateKey), *st = [DMStripState new];
    st->in = in; st->first = o.first; st->count = o.count; st->display = display; st->rtl = rtl; st->k = k; st->ours = withOurs;
    st->shownEnd = withOurs ? in.end : shownEnd; st->stableEnd = stableEnd;
    st.names = names; st.bundle = bundle;
    if ((!was || was->first != st->first || was->count != st->count || ![was.names isEqualToArray:names]) && DMTestFlag("/tmp/macstatusbar-debug"))
        DMLog([NSString stringWithFormat:@"[menustrip] %p: %@ shows %@ of %@ (room %.1f..%.1f, chevrons %d %d)", fg, bundle,
               [[names subarrayWithRange:NSMakeRange(o.first, o.count)] componentsJoinedByString:@" "], [names componentsJoinedByString:@" "], in.start, in.end, o.prev, o.next]);
    objc_setAssociatedObject(fg, kStripStateKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMStripAttach(fg);
    if (leftEnd) *leftEnd = stableEnd;   // (the same from every page, so the date does not come and go as it moves: ours in the strip, its whole room)
    return YES;
}

// What moves with the strip, shown now: its titles' labels (ours and the app's own slots) by their titles' keys, never by their words (two titles may
// be one word in another language), and the chevrons' pictures (the one
// after the titles moves with the page, ours after it: 1.8.9.5), for the slide.
static NSDictionary<NSString *, UIView *> *DMStripMovers(UIView *fg) {
    NSMutableDictionary<NSString *, UIView *> *m = [NSMutableDictionary dictionary];
    const void *keys[] = { kEditLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    NSString *const ours[] = { kMSBDAppMenuEdit, @"Go", @"Window", @"Display", @"Audio" };
    NSArray<NSString *> *slots = objc_getAssociatedObject(fg, kAMShownKey);
    for (unsigned i = 0; i < sizeof keys / sizeof keys[0]; i++) { UILabel *l = objc_getAssociatedObject(fg, keys[i]); if (l && !l.hidden && l.text.length) m[ours[i]] = l; }
    for (unsigned i = 0; i < kMSBDAppMenuSlots; i++) { UILabel *l = objc_getAssociatedObject(fg, &gAMLabelKeys[i]); if (l && !l.hidden && l.text.length) m[i < slots.count ? slots[i] : l.text] = l; }
    UIView *pi = objc_getAssociatedObject(fg, kStripPrevIconKey), *ni = objc_getAssociatedObject(fg, kStripNextIconKey);
    if (pi && !pi.hidden) m[@"<chevron before>"] = pi;
    if (ni && !ni.hidden) m[@"<chevron after>"] = ni;
    return m;
}
// After a move: an item that stays slides from where it was (ours and the chevron after the titles together, a title gap apart all the way); one
// that comes in fades in once the slide is over (so nothing slides over it); one that goes is gone at once. Reduce Motion: no slide, they fade in.
static void DMStripSlide(UIView *fg, NSDictionary<NSString *, NSValue *> *was) {
    BOOL still = MSBReduceMotion();
    NSDictionary<NSString *, UIView *> *now = DMStripMovers(fg);
    for (NSString *key in now) {
        UIView *l = now[key];
        NSValue *old = was[key];
        if (old && !still) {
            CGFloat dx = CGRectGetMidX(old.CGRectValue) - CGRectGetMidX(l.frame);
            if (fabs(dx) < 0.5) continue;
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"];
            a.fromValue = @(dx); a.toValue = @0.0; a.additive = YES; a.duration = 0.16;
            a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            [l.layer addAnimation:a forKey:nil];
        } else {
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
            a.fromValue = @0.0; a.toValue = @1.0; a.duration = 0.12;
            if (!still) { a.beginTime = [l.layer convertTime:CACurrentMediaTime() fromLayer:nil] + 0.12; a.fillMode = kCAFillModeBackwards; }
            [l.layer addAnimation:a forKey:nil];
        }
    }
}
// The strip of this copy from title f: kept for its display and app, the copy laid out again now (the others of that display at their next pass).
__attribute__((noinline)) static void DMStripGo(UIView *fg, int f, NSString *why) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    if (!st || f < 0 || f >= (int)st.names.count || f == st->first) return;
    UIScreen *ms = [UIScreen mainScreen];
    if (gOverlay && (fg.window.screen ?: ms) == (gOverlay.window.screen ?: ms)) {   // (F-7: no title moves under one of our menus open on its screen, whatever asks)
        DMLog([NSString stringWithFormat:@"[menustrip] %@ (%@): one of our menus is open on its screen: the strip stays", st.bundle, why]);
        return;
    }
    int d = st->display;
    gStripBundle[d] = [st.bundle copy];
    gStripFirst[d] = f > 0 ? st.names[f] : nil;
    NSMutableDictionary<NSString *, NSValue *> *was = [NSMutableDictionary dictionary];
    NSDictionary<NSString *, UIView *> *movers = DMStripMovers(fg);
    for (NSString *key in movers) was[key] = [NSValue valueWithCGRect:movers[key].frame];
    [fg setNeedsLayout];
    [fg layoutIfNeeded];
    DMStripSlide(fg, was);
    for (UIView *c in gCopies.allObjects) if (c != fg && (DMExternalScreenOf(c) != nil) == (d == 1)) [c setNeedsLayout];
    DMStripState *now = objc_getAssociatedObject(fg, kStripStateKey);
    DMLog([NSString stringWithFormat:@"[menustrip] %@ (%@): the menus from %@, %d of %lu shown", st.bundle, why, st.names[f], now ? now->count : 0, (unsigned long)st.names.count]);
}
static void DMStripPage(UIView *fg, int dir) {
    // (a chevron used while one of our menus is open: a touch that reached it instead of the menu's catch-all, as a title's can at the top edge in
    //  portrait, or an assistive feature's: as with a title used then (DMTitleTapWithMenuOpen), the menu closes, and nothing moves under it, F-7)
    if (gOverlay) { DMLog(@"[menustrip] a chevron used while a menu is open: the menu closes, the strip stays"); DMCloseOverlay(); return; }
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    if (!st) return;
    DMStripGo(fg, dir > 0 ? MSBDStripPageNext(&st->in, st->first) : MSBDStripPagePrev(&st->in, st->first), dir > 0 ? @"the next page" : @"the page before");
}
// A title the bar is asked to open that the strip does not show now (the app's fresh answer, which a title's tap asks for, put another menu before
// it: AppMenus.h DMOpenAppOwnMenu): the strip moves to show it. YES when it shows now. (Any keyboard way to the bar's titles goes through here too:
// none so far -- B57, the arrow keys through our menus, is not built; the assistive features reach the hidden titles by the chevrons.)
__attribute__((noinline)) MSBD_MENU_BAR_SHARED BOOL DMStripReveal(UIView *fg, NSString *title) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    NSUInteger i = st && title ? [st.names indexOfObject:title] : NSNotFound;
    if (i == NSNotFound) return NO;
    int f = MSBDStripReveal(&st->in, st->first, (int)i);
    if (f < 0) return NO;
    if (f != st->first) DMStripGo(fg, f, @"a menu asked to open");
    DMStripState *now = objc_getAssociatedObject(fg, kStripStateKey);
    return now && (int)i >= now->first && (int)i < now->first + now->count;
}
// A swipe or a two-finger scroll that began with title began first has moved by moved points along the strip (leading coordinates).
__attribute__((noinline)) static void DMStripMoved(UIView *fg, int began, double moved) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    if (st) DMStripGo(fg, MSBDStripFirstAfterMove(&st->in, began, moved), @"a swipe");
}
// A mouse wheel's notch (moved: minus toward the later titles): one title on.
__attribute__((noinline)) static void DMStripWheel(UIView *fg, double moved) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    if (st && moved != 0.0) DMStripGo(fg, MSBDStripStep(&st->in, st->first, moved < 0.0 ? 1 : -1), @"the wheel");
}
// A movement in the copy's own coordinates along the strip: a finger's sideways only; a scroll's larger one (a wheel turns only up and down),
// sideways in leading coordinates.
static double DMStripAlong(UIView *fg, CGPoint t, BOOL scroll) {
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    double x = st && st->rtl ? -t.x : t.x;
    return (!scroll || fabs(t.x) >= fabs(t.y)) ? x : t.y;
}
// Where a swipe or a scroll began, in the copy's own coordinates (asked as it begins). A finger: where it is. A scroll -- a trackpad's two fingers,
// a mouse wheel -- happens where the pointer is, and the pointer stays there: its place over the copy, as the copy's hover sees it (pointerIn: the
// pointer over the copy now; 1.8.8.3). Without it (no pointer over the copy: a scroll sent with no pointer there), as 1.8.8.2: the continuous
// scroll's pan (moving) from its location less its translation -- UIKit moves that pan's location with the scroll, as a finger dragging would
// (iPadOS 17.5.1: a sideways scroll over Go, at 393, asked at 353, inside the strip's room) -- and the wheel's pan from its location. That location
// less the translation was still not where it began: the translation leaves out the pan's first ~10 pt, so a sideways scroll beginning 3 to 7 pt
// past the room's end (Go's button at 373) was read inside it and moved the strip (17.5.1, x 366 and 370 with the room ending at 363).
__attribute__((noinline)) static CGPoint DMStripBeganAt(UIView *fg, UIPanGestureRecognizer *g, BOOL moving, BOOL pointerIn, CGPoint pointerAt) {
    if (pointerIn) return pointerAt;   // (a scroll with the pointer over the copy: where the pointer is)
    CGPoint p = [g locationInView:fg];
    if (!moving) return p;
    CGPoint t = [g translationInView:fg];
    return CGPointMake(p.x - t.x, p.y - t.y);
}
// Whether a swipe or a scroll at p may move the strip: the copy has one, p lies in its room, none of our menus is open on its screen (F-7), not
// locked, and a finger's swipe goes sideways (up and down are iPadOS's pulls from the top). A scroll either way: up and down move it as sideways
// does (as a Mac scrolls a row with a vertical wheel, DMStripAlong).
__attribute__((noinline)) static BOOL DMStripCanBegin(UIView *fg, CGPoint p, CGPoint velocity, BOOL finger) {
    if (!DMStripInRoom(fg, p) || DMBarLockedNow() || fg.hidden || !fg.window) return NO;
    if (!finger) {   // (a scroll: the strip's room itself, not the chevrons' touch areas past its ends, where Go's button begins, 1.8.8.2)
        DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
        CGFloat lead = st->rtl ? fg.bounds.size.width - p.x : p.x;
        if (lead < st->in.start || lead > st->shownEnd) return NO;
    }
    UIScreen *ms = [UIScreen mainScreen];
    if (gOverlay && (fg.window.screen ?: ms) == (gOverlay.window.screen ?: ms)) return NO;
    return !finger || fabs(velocity.x) > fabs(velocity.y);
}

// The gestures on a copy with a strip (made once, the first time it has one): a finger's swipe, a two-finger scroll (trackpad, Magic Mouse) and a
// mouse wheel. They begin only in the strip's room; a touch anywhere else is never looked at.
@interface DMStripHandler : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *fg;
@property (nonatomic, weak) UIPanGestureRecognizer *touch, *swipe, *wheel;
@property (nonatomic, weak) UIHoverGestureRecognizer *hover;
@property (nonatomic) int began;
@property (nonatomic) CFTimeInterval wheelAt;
@property (nonatomic) BOOL pointerIn;     // (the pointer over the copy now, and where: its hover, 1.8.8.3 -- a scroll is judged where it is)
@property (nonatomic) CGPoint pointerAt;
@end
@implementation DMStripHandler
// (the hover beside every other recognizer on the bar -- the traffic lights', the TV bar's auto-hide: it only reads where the pointer is)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return g == self.hover; }
- (void)hovered:(UIHoverGestureRecognizer *)g {
    UIView *fg = self.fg;
    BOOL in = fg && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);
    self.pointerIn = in;
    if (in) self.pointerAt = [g locationInView:fg];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    // (the hover reads the pointer wherever it comes onto the copy -- past the room too, over Go or the clock, where a scroll must not begin: a
    //  hover is a touch to UIKit, and one refused where it came on is never followed on that visit; review 1.8.8.3)
    if (g == self.hover) return YES;
    UIView *fg = self.fg;
    return fg && DMStripInRoom(fg, [touch locationInView:fg]);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g == self.hover) return YES;   // (the pointer's place, only read)
    UIView *fg = self.fg;
    if (!fg) return NO;
    BOOL finger = g == self.touch;
    CGPoint v = finger ? [(UIPanGestureRecognizer *)g velocityInView:fg] : CGPointZero;
    if (!DMStripCanBegin(fg, DMStripBeganAt(fg, (UIPanGestureRecognizer *)g, g == self.swipe, !finger && self.pointerIn, self.pointerAt), v, finger)) return NO;   // (a scroll: where the pointer is)
    DMStripState *st = objc_getAssociatedObject(fg, kStripStateKey);
    self.began = st ? st->first : 0;
    return YES;
}
- (void)moved:(UIPanGestureRecognizer *)g {
    UIView *fg = self.fg;
    if (!fg || g.state != UIGestureRecognizerStateChanged) return;
    DMStripMoved(fg, self.began, DMStripAlong(fg, [g translationInView:fg], g != self.touch));
}
- (void)notch:(UIPanGestureRecognizer *)g {
    UIView *fg = self.fg;
    if (!fg || (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged)) return;
    double d = DMStripAlong(fg, [g translationInView:fg], YES);
    if (fabs(d) < 0.5) return;
    [g setTranslation:CGPointZero inView:fg];
    CFTimeInterval now = CACurrentMediaTime();
    if (now - self.wheelAt < 0.08) return;   // (one title a notch, however a notch comes)
    self.wheelAt = now;
    DMStripWheel(fg, d);
}
@end
__attribute__((noinline)) static void DMStripAttach(UIView *fg) {
    if (objc_getAssociatedObject(fg, kStripHandlerKey)) return;
    DMStripHandler *h = [DMStripHandler new];
    h.fg = fg;
    UIPanGestureRecognizer *touch = [[UIPanGestureRecognizer alloc] initWithTarget:h action:@selector(moved:)];
    touch.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil)];   // (the pointer's click and drag stays a click)
    touch.maximumNumberOfTouches = 1;
    touch.delaysTouchesEnded = NO;   // (a tap on a title ends at once, as before)
    touch.delegate = h;
    UIPanGestureRecognizer *swipe = [[UIPanGestureRecognizer alloc] initWithTarget:h action:@selector(moved:)];
    swipe.allowedTouchTypes = @[];
    swipe.allowedScrollTypesMask = UIScrollTypeMaskContinuous;
    swipe.delegate = h;
    UIPanGestureRecognizer *wheel = [[UIPanGestureRecognizer alloc] initWithTarget:h action:@selector(notch:)];
    wheel.allowedTouchTypes = @[];
    wheel.allowedScrollTypesMask = UIScrollTypeMaskDiscrete;
    wheel.delegate = h;
    UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:h action:@selector(hovered:)];   // (where the pointer is: a scroll's place)
    hover.cancelsTouchesInView = NO; hover.delaysTouchesBegan = NO; hover.delaysTouchesEnded = NO;   // (it only watches: a click on a title, Go or the clock as before)
    hover.delegate = h;
    [fg addGestureRecognizer:touch]; [fg addGestureRecognizer:swipe]; [fg addGestureRecognizer:wheel]; [fg addGestureRecognizer:hover];
    h.touch = touch; h.swipe = swipe; h.wheel = wheel; h.hover = hover;
    objc_setAssociatedObject(fg, kStripHandlerKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the recognizers hold their target weakly)
}
// ==== END SECTION: MenuStrip.h ====

#if DEBUG
// (debug: a full-size window card's status bar strip hidden as not the top bar, and why -- the 1.5.2 top-bar item; read-only)
static void DMSMDebugStripHidden(UIView *fg, NSString *where, CGFloat asked) {
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    Class cc = objc_getClass("SBFluidSwitcherItemContainer");
    UIView *card = DMSMCardOfView(fg);   // (the window card it is in: code review CR10)
    if (!DMSMCardIsFullSize(card)) return;
    NSString *above = nil;
    NSArray *sibs = card.superview.subviews;
    NSUInteger i = [sibs indexOfObjectIdenticalTo:card];
    for (NSUInteger j = i + 1; i != NSNotFound && j < sibs.count; j++) {
        UIView *o = sibs[j];
        if ([o isKindOfClass:cc] && !o.hidden && o.alpha > 0.01 && DMSMCardIsFullSize(o)) { above = DMSMCardBundle(o) ?: @"?"; break; }
    }
    DMLog([NSString stringWithFormat:@"[smstrips] %@'s strip held at 0 (%@ asked %.2f, was %.2f): %@", DMSMCardBundle(card) ?: @"?", where, asked, fg.alpha, above ? [NSString stringWithFormat:@"the full-screen card of %@ is above it", above] : @"the screen's own bar shows"]);
}
#endif
// The logo at the left end. It is in every menu bar, on every engine, so it also tells our timers that light and dark changed (at sunset nobody
// touches the iPad): the windows' lights and grips follow at once, as they did when every look came five times a second.
@interface DMBarLogo : UILabel
@end
@implementation DMBarLogo
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous && previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) MSBDIdleWakeAll();
}
@end
// Control Center's own full-width status bar copy (SBControlCenterWindow, outside its header's CCUIStatusBar): UIStatusBar_Modern's setAlpha:
// hook keeps it hidden while Control Center is up (Control Center's duplicates, "keepbar"), and iPadOS 18 makes a new one for every presentation;
// dressing it as our menu bar (our buttons, titles, icons) cost ~11 ms of every open and every close and was never seen. Not dressed (18).
// 15-17 with our own Control Center (CCPanel.h): every copy in Control Center's window, its header's too -- ours shows our real bar through, and
// dressing the header's copy at each open cost ~40 ms there (the 17.5 spike's samples). Dressed again once iPadOS's Control Center is back. 18 with
// ours (CC18Shape.h): the same -- Apple's header, with its copy, is hidden while the panel shows.
MSBD_MENU_BAR_SHARED BOOL DMBarCopyIsCCDuplicate(UIView *fg) {
    static int os = -1; if (os < 0) os = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    if (os >= 15 && os <= 17) return DMCCPanelOwnsCCBars() && fg.window && [NSStringFromClass([fg.window class]) isEqualToString:@"SBControlCenterWindow"];
    if (os != 18) return NO;
    UIWindow *w = fg.window;
    if (DMCC18OwnsCCBars() && w && [NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) return YES;   // (our panel on 18: Apple's header with its copy is hidden, our bar shows)
    if (!w || fg.bounds.size.width < 300.0 || ![NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"]) return NO;
    static Class ccBar; if (!ccBar) ccBar = objc_getClass("CCUIStatusBar");
    for (UIView *v = fg.superview; v && v != w; v = v.superview) if (ccBar && [v isKindOfClass:ccBar]) return NO;   // (Control Center's header bar: as before)
    return YES;
}
%group MSBDMenuBarMain
%hook _UIStatusBarForegroundView

- (void)setAlpha:(CGFloat)a {
    if (((UIView *)self).alpha != a) DMWatchLog(@"_UIStatusBarForegroundView setAlpha", self, a);
    if ([objc_getAssociatedObject(self, kHoldKey) boolValue]) {   // still being set up: the stock bar must not show -- iOS's wish is kept for the release
        if (!gDMHoldOwnAlpha) objc_setAssociatedObject(self, kHoldWantAlphaKey, @(a), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        a = 0.0;
    }
    if (DMSMStripHidden((UIView *)self)) {   // (Stage Manager engine: no menu bar inside a window card unless it is the screen's top bar, see dm_layoutLogo)
        if (a > 0.0 && DMSMInFullScreenCard((UIView *)self)) {   // (held off only because the screen's own bar still shows: asked again once SpringBoard's change is done)
            __weak UIView *weakFG = (UIView *)self;
            dispatch_async(dispatch_get_main_queue(), ^{ UIView *fg = weakFG; if (fg && DMSMStripIsMenuBar(fg) && fg.alpha < 1.0) { gDMHoldOwnAlpha = YES; fg.alpha = 1.0; gDMHoldOwnAlpha = NO; [fg setNeedsLayout]; } });
        }
#if DEBUG
        if (a > 0.0 && !gDMHoldOwnAlpha) DMSMDebugStripHidden((UIView *)self, @"iOS", a);
#endif
        a = 0.0;
    }
    %orig(a);
}
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) {
        if (!gAllBarCopies) gAllBarCopies = [NSHashTable weakObjectsHashTable];
        [gAllBarCopies addObject:self];
        DMHoldStatusBarCopy((UIView *)self);
    }
}
- (void)setHidden:(BOOL)h {
    if (((UIView *)self).hidden != h) DMWatchLog(@"_UIStatusBarForegroundView setHidden", self, h);
    %orig;
}

- (void)layoutSubviews {
    CFTimeInterval origBegan = CACurrentMediaTime();
    {   // (iOS's own pass: region items it adds arrive in DMAttachIfFilledNow, which leaves this copy to the pass -- ours follows below)
        UIView *prev = gDMBarLayingOut;
        gDMBarLayoutDepth++; gDMBarLayingOut = (UIView *)self;
        @try {
            %orig;
        } @finally {
            gDMBarLayingOut = prev; gDMBarLayoutDepth--;
        }
    }
    if (DMBarCopyIsCCDuplicate((UIView *)self)) { DMReleaseStatusBarCopy((UIView *)self); return; }   // (Control Center's hidden duplicate, 18: DMBarCopyIsCCDuplicate)
    CFTimeInterval began = CACurrentMediaTime();
    DMHoldStatusBarCopy((UIView *)self);
    DMSnapBegin();   // (S-1: one look at the windows, stages and front window for the whole pass, as in the watchers' ticks)
    [self dm_layoutLogo];
    DMSnapEnd();
    if (objc_getAssociatedObject(self, kLogoKey) || objc_getAssociatedObject(self, kNoClockLayoutKey)) DMReleaseStatusBarCopy((UIView *)self);
    double ms = (CACurrentMediaTime() - began) * 1000.0;
    if (DMPerfOn()) {   // (perf summary: the whole status bar layout pass, the system's part included)
        DMPerfSlot *ps = DMPerfSlotFor("barlayout"); double all = (CACurrentMediaTime() - origBegan) * 1000.0;
        if (ps) { ps->sum += all; ps->n++; if (all > ps->max) ps->max = all; }
    }
    if (ms > 8.0 && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[perf] status bar layout took %.1f ms", ms]);
}

// Every layout of a copy by us (from its layoutSubviews, the start-up watcher, DMEnsureLogo, the front-app watch, ...) is counted, so the 17+ attach
// triggers (DMAttachIfFilledNow) never answer our own views being added with another layout of the same copy (review: a direct call bypassed the
// count and could leave a second Apple logo). Exceptions included.
%new
- (void)dm_layoutLogo {
    ((UIView *)objc_getAssociatedObject(self, kPill16KBIconKey)).tag = 0;   // (the keyboard button counts only if this very layout places it: one that ends early has hidden it)
    UIView *prev = gDMBarLayingOut;
    gDMBarLayoutDepth++; gDMBarLayingOut = (UIView *)self;
    @try {
        [self dm_layoutLogoBody];
    } @finally {
        gDMBarLayingOut = prev; gDMBarLayoutDepth--;
    }
    DMPill16Publish();   // (whichever way out that layout took)
    // (an ask of iOS's items that found no bar or no data is made now -- held, its release asks: DMBarItemsAskAgain)
    if ([objc_getAssociatedObject(self, kItemsAskKey) intValue] == 2 && ![objc_getAssociatedObject(self, kHoldKey) boolValue]) DMBarItemsAskAgain((UIView *)self);
}
%new
- (void)dm_layoutLogoBody {
    UIView *fg = (UIView *)self;
    DMSBDiagStep(@"a-layout");
    // Stage Manager as the engine: a status bar copy inside a window card (SBMainSwitcherWindow: a window that was maximized keeps its app's status
    // bar strip) is not ours to dress -- a Mac window has no menu bar of its own; the one menu bar is at the top of the screen. Hidden.
    // (A window in native full screen is the exception: SpringBoard then fades the main bar out and this strip IS the top bar -- it gets our menu
    //  bar with the traffic lights, whose green takes it back to a window, as with every engine.)
    if (DMSMStripHidden(fg)) {   // (and a full-screen card's strip while the screen's own bar shows, iPadOS 17: DMSMMainBarShown)
        if (fg.alpha > 0.0) {
#if DEBUG
            DMSMDebugStripHidden(fg, @"our layout", 0.0);
#endif
            gDMHoldOwnAlpha = YES; fg.alpha = 0.0; gDMHoldOwnAlpha = NO;   // (ours, not iOS's wish: a hold keeps iOS's own)
        }
        DMBarDarkText(fg, NO);   // (and our dark text with it: iPadOS's colour for its app again, which the screen's bar reads -- DMSMStripHidden)
        return;
    }
    // While a status bar copy is being created (e.g. when an app opens) it can briefly be
    // zero-width, and the regions sit at meaningless positions. Wait for a real layout.
    if (fg.bounds.size.width < 300.0) {
        DMSBDiagStep(@"b-narrow");
        // A copy that has collapsed (an app card being dismissed, say) must not leave our
        // views behind at their old positions, or a stale app name lingers that nobody updates.
        const void *keys[] = { kMemMenuIconKey, kMemMenuButtonKey, kSSHIconKey, kSSHButtonKey, kVPNIconKey, kVPNButtonKey, kWiFiIconKey, kWiFiButtonKey, kBattButtonKey, kAirPodsButtonKey, kCCIconKey, kCCButtonKey, kCCPillKey, kMuteIconKey, kPill16KBIconKey, kPill16KBButtonKey, kPill16MicIconKey, kPill16MicButtonKey, kLogoKey, kButtonKey, kPillKey, kAppLabelKey, kAppButtonKey, kAppPillKey, kDateProxyKey, kClockButtonKey, kSpotIconKey, kSpotButtonKey, kEditLabelKey, kEditButtonKey, kEditPillKey, kGoLabelKey, kGoButtonKey, kGoPillKey, kWinLabelKey, kWinButtonKey, kWinPillKey, kDispLabelKey, kDispButtonKey, kDispPillKey, kAudioLabelKey, kAudioButtonKey, kAudioPillKey, kBackgroundKey, kLightsKey , kFileLabelKey, kFileButtonKey, kFilePillKey, kViewLabelKey, kViewButtonKey, kViewPillKey, DM_AM_LABELS, DM_AM_BUTTONS, DM_AM_PILLS };
        for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++)
            ((UIView *)objc_getAssociatedObject(fg, keys[i])).hidden = YES;
        DMLAHidePills(fg);   // (the Live Activities' pills too)
        ((UIView *)objc_getAssociatedObject(fg, kAirPodsIconKey)).hidden = YES;   // (and our own headphones icon: AirPodsMenu.h, 1.8.8.2)
        DMStripOff(fg);   // (and the scrolling titles' chevrons, the strip's record with them: MenuStrip.h)
        DMBarDarkText(fg, NO);   // (and our dark text with our background: iPadOS's again -- 1.8.7.5 round 1)
        return;
    }
    UIView *container = DMLeadingContainer(fg);
    UIView *timeLabel = container ? DMFirstStringView(container) : nil;
    if (!container || !timeLabel) {   // (the Lock Screen / Cover Sheet drop the time and date: the icons close up)
        DMSBDiagStep(container ? @"c-no-time-label" : @"c-no-leading-region");
        // That layout is ours too: on the Lock Screen or the Cover Sheet the copy is released as soon as it is applied, like a copy with the clock
        // (it waited for a clock that never comes there). Anywhere else a copy without a clock is one still being built: held as before -- except
        // the copy that showed our locked look until now: unlocked, it keeps that look, shown, until its clock comes. iPadOS 18.5 gives the Lock Screen's
        // copy (not ours yet: it never had a clock) its clock ~0.2 s after the Cover Sheet starts to leave; held meanwhile, the bar was empty for
        // that time (1.7.2 item 7, A12Z). The items then fade in together with the clock (DMBarFadeBack).
        BOOL lockedNow = DMBarLockedNow();
        BOOL battWasOurs = DMBattInsideBarOurs(fg);   // (Battery Percentage in Icon: whether the bar was ours before this layout)
        BOOL laidOut = DMLayoutWithoutClock(fg);
        BOOL keepsLockedLook = laidOut && !lockedNow && [objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue];
        objc_setAssociatedObject(fg, kNoClockLayoutKey, (laidOut && (lockedNow || keepsLockedLook)) ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // (Battery Percentage in Icon: the number at this layout, after its record -- the Lock Screen's bar is ours, a copy still being built only
        //  while it is held -- BatteryMenu.h DMBattInsideLockLayout)
        if (laidOut) DMBattInsideLockLayout(fg, battWasOurs);
        // (K-5: locked, this layout itself hides the copy's lights and titles -- before, only the reported lock did, so a lock the watcher did not see
        //  left them on the Lock Screen -- and the watcher checks the record)
        if (laidOut && lockedNow) DMHideAppBarItemsOf(fg);
        if (laidOut) objc_setAssociatedObject(fg, kBarLaidOutLockedKey, @(lockedNow), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (laidOut && lockedNow) objc_setAssociatedObject(fg, kBarLookLockedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the unlocked look is only whole with the clock: the full layout ends it)
        if (laidOut) objc_setAssociatedObject(fg, kBarClosedUpKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (laidOut && !lockedNow && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[lock] %p laid out without a clock, unlocked (in %@)", fg, NSStringFromClass([fg.window class])]);
        return;
    }
    objc_setAssociatedObject(fg, kNoClockLayoutKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(fg, kBarClosedUpKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(fg, kTitlesOffKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (every title is placed anew below)
    BOOL lookWasLocked = [objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue];   // (the unlocked look coming back: DMBarFadeBack at the end)
    NSSet<NSValue *> *shownBefore = lookWasLocked ? DMBarShownItems(fg) : nil;
    UIView *trailing = DMTrailingContainer(fg);
    DMSBDiagStep(trailing ? @"d-regions-found" : @"d-no-trailing-region");
    // Every x below is in leading coordinates (DMBarRTL: from the left in English, from the right in a right-to-left language, where the bar is
    // laid out as a Mac's menu bar is then: the Apple menu at the right end, the clock at the left end); frames go through DMBarRect.
    BOOL rtl = DMBarRTL(fg);
    if (rtl) { DMSBDiagStep(@"e-right-to-left"); DM_FEATURE_MARK("statusbar-rtl"); }
    // (right-to-left: the time sits at the time region's right end, so where it is depends on the region's width. When the iPad turns, this pass
    //  runs as the region takes its new width but before the region has moved its labels for it; the time's shift was measured from where it had
    //  been and put it past the region's edge, and iOS then dropped the time and the date for good -- portrait to landscape in Hebrew, iPad 2
    //  16.7.7, 4 Oct. The region lays its labels out first. Left-to-right the time is at the region's left end, whatever its width.)
    if (rtl) [container layoutIfNeeded];
    DMShowTimeProxy(fg, NO);
    UIView *dateLabel = DMDateStringView(container);
    {   // A spare time label (iOS's short-format time item) left visible next to our clock: hidden. It showed after an app was opened from a link out of a
        // full-screen app (iPad 2, 28 Sep: Safari -> Reddit, the App Switcher's status bar copy had two "2:17 AM" labels 23 pt apart, over the date).
        Class stringView = DMSBClass("_UIStatusBarStringView");
        static const void *kSpareTimeKey = &kSpareTimeKey;   // (marks a label hidden here: iOS only re-sets a label's alpha when its own alpha inputs change)
        for (UIView *s2 in container.subviews) {
            if (![s2 isKindOfClass:stringView]) continue;
            if (s2 != timeLabel && s2 != dateLabel && DMLooksLikeTime(((UILabel *)s2).text)) {
                if (s2.alpha > 0.01) { s2.alpha = 0.0; objc_setAssociatedObject(s2, kSpareTimeKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            } else if (objc_getAssociatedObject(s2, kSpareTimeKey)) {   // hidden here earlier and now the clock (the other time item went): shown again
                objc_setAssociatedObject(s2, kSpareTimeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (s2 == timeLabel) s2.alpha = 1.0;   // (the setAlpha: hook still keeps it at 0 where the other status bar copy draws the clock)
            }
        }
    }

    // The status bar only updates the clock once a minute; show seconds ourselves.
    UIFont *currentFont = [timeLabel valueForKey:@"font"];
    UIFont *tabular = objc_getAssociatedObject(timeLabel, kTabularFontKey);
    if (currentFont && (!tabular || ![currentFont isEqual:tabular])) {
        tabular = DMTabularFont(currentFont);
        objc_setAssociatedObject(timeLabel, kTabularFontKey, tabular, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ((UILabel *)timeLabel).font = tabular;
    }
    NSString *clockText = DMTimeString();
    if (![((UILabel *)timeLabel).text isEqualToString:clockText]) ((UILabel *)timeLabel).text = clockText;

    // ---- the logo ----
    UILabel *logo = objc_getAssociatedObject(fg, kLogoKey);
    BOOL created = NO;
    if (!logo) {
        logo = [DMBarLogo new];
        logo.text = [NSString stringWithFormat:@"%C", (unichar)0xF8FF];   // Apple logo in SF fonts
        logo.userInteractionEnabled = NO;
        logo.isAccessibilityElement = NO;   // (the button over it speaks for it: a private-use glyph reads as nothing)
        [fg addSubview:logo];
        objc_setAssociatedObject(fg, kLogoKey, logo, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        created = YES;
    }
    UIFont *timeFont = [timeLabel valueForKey:@"font"];
    UIColor *barColor = DMBarItemColor(fg, timeLabel);   // (the one colour of every item of ours, put on them at the end of this layout)
    // Size the logo so its visible shape is as tall as the bar allows (minus a small margin), and
    // centre that shape vertically in the bar. (Menu Bar Size, 1.7.3: at Medium and Large 1.25 x the text instead -- MenuBarSize.h -- and every gap
    // and touch area of ours below x the size's scale, k: 1 at Small, the iPad's and a TV's bar alike)
    int copySize = DMBarCopySize(fg);
    CGFloat k = MSBDMenuBarSizeScale(copySize);
    CGRect ink100;
    CGFloat logoSize = timeFont.pointSize + 3.5;   // fallback if the glyph cannot be measured
    BOOL measured = DMLogoInkAt100(&ink100);
    CGFloat barH = DMBarCopyHeight(fg);   // (the bar's height, not the copy's: the corner-swipe screenshot's placeholder bar is the whole screen, DMBarCopyHeight)
    CGFloat targetInk = MSBDMenuBarLogoInk(copySize, barH, timeFont.pointSize);
    if (measured) logoSize = targetInk / (ink100.size.height / 100.0);
    logo.font = [UIFont systemFontOfSize:logoSize weight:UIFontWeightSemibold];
    [logo sizeToFit];
#if DEBUG
    if (logoSize > 40.0 && DMTestFlag("/tmp/macstatusbar-debug")) {   // (shotprobe: an Apple logo larger than any bar's -- which copy, where)
        NSMutableString *ch = [NSMutableString string]; for (UIView *u = fg.superview; u && ch.length < 900; u = u.superview) [ch appendFormat:@" < %@ %@", NSStringFromClass([u class]), NSStringFromCGRect(u.frame)];
        DMLog([NSString stringWithFormat:@"[shotprobe] big logo %.1f pt in %p bounds %@ (time %.1f pt, window %@)%@", logoSize, fg, NSStringFromCGRect(fg.bounds), timeFont.pointSize, NSStringFromClass([fg.window class]), ch]);
    }
#endif

    // Untransformed leading edge of the leading container (centre/bounds ignore transforms), from the leading end.
    CGFloat baseLeft = DMBarLead(fg, rtl, DMBarUntransformed(container));
    CGPoint timeCentre = [timeLabel.superview convertPoint:timeLabel.center toView:fg];   // only y is used
    CGRect lf;   // the logo, in leading coordinates
    if (measured) {
        // baseline sits `ascender` below the top of the label; the ink spans minY..maxY around the baseline
        CGFloat scale = logoSize / 100.0;
        CGFloat inkMid = (ink100.origin.y + ink100.size.height / 2.0) * scale;
        CGFloat inkMidFromTop = logo.font.ascender - inkMid;
        lf = CGRectMake(baseLeft, barH / 2.0 - inkMidFromTop, logo.bounds.size.width, logo.bounds.size.height);
    } else {
        lf = CGRectMake(baseLeft, timeCentre.y - logo.bounds.size.height / 2.0, logo.bounds.size.width, logo.bounds.size.height);
    }
    logo.frame = DMBarSnapRect(fg, rtl, lf);
    logo.hidden = NO;
    [fg bringSubviewToFront:logo];

    // Transparent button over the logo; tapping it opens our drop-down.
    UIButton *btn = objc_getAssociatedObject(fg, kButtonKey);
    if (!btn) {
        UIView *pill = [UIView new];
        pill.layer.cornerRadius = 5.0;
        pill.hidden = YES;
        pill.userInteractionEnabled = NO;
        [fg insertSubview:pill belowSubview:logo];
        objc_setAssociatedObject(fg, kPillKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        btn = [DMAXButton buttonWithType:UIButtonTypeCustom];   // (an assistive feature uses its action itself: DMAXActivateControl)
        btn.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
        // (assistive features, 1.3.7 audit M-3: "Apple, button, opens the Apple menu"; Voice Control answers "Apple" and "Apple menu")
        DM_FEATURE_MARK("ax-menu-bar-labels");
        btn.accessibilityLabel = @"Apple";
        btn.accessibilityHint = @"Opens the Apple menu.";
        btn.accessibilityUserInputLabels = @[@"Apple", @"Apple menu"];
        __weak UIButton *weakBtn = btn;
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
            DMLog(@"[button] tapped");
            if (weakBtn) DMOpenMenu(weakBtn);
        }] forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    btn.hidden = NO;
    btn.frame = DMBarRect(fg, rtl, CGRectMake(MAX(0.0, lf.origin.x - kLogoHitSlop * k), 0, lf.size.width + 2.0 * kLogoHitSlop * k, barH));
    UIView *pillView = objc_getAssociatedObject(fg, kPillKey);
    pillView.frame = MSBDPixelSnapRect(CGRectInset(btn.frame, 3.0 * k, 3.0 * k), MSBDScreenScaleForView(fg));
    pillView.layer.cornerRadius = 5.0 * k;
    [fg bringSubviewToFront:btn];

    // ---- menu titles after the logo: the app name (or "Finder" with no app open), then "Edit" ----
    if (!gCopies) gCopies = [NSHashTable weakObjectsHashTable];
    BOOL newlyOurs = ![gCopies containsObject:fg];
    [gCopies addObject:fg];
    if (newlyOurs) DMSMMainBarChanged(fg);   // (the screen's own bar just became ours: a full-screen card's strip decides again, F1)
    // (ours now with no hold to end: iOS's items are asked again here -- a held copy is asked at its release, DMBarItemsAskAgain. Every layout of a
    //  copy that is not held: one the safety release gave up on -- iOS's own Wi-Fi item stayed beside ours after a green tap on a window plain for 30 s
    //  or more, 18.5, v1811 note 1 --, DMEnsureLogo's look, Stage Manager's strips (DMSMRefreshBars, DMSMChrome), a 17+ copy in a hidden window.
    //  Asked once: newlyOurs holds only for this pass)
    if (newlyOurs && ![objc_getAssociatedObject(fg, kHoldKey) boolValue]) DMBarItemsAskAgain(fg);
    DMStartClockBalanceIfNeeded();   // a second status bar copy has just appeared (an app opening over another)
    // (B69: the front of this copy's own display -- every display's bar is its own, DMBarFrontOn; the iPad alone: whichever app is frontmost, windowed
    //  or full screen -- a native window: none -- and a window, also one on its way back after the unlock, has no lights in the bar, as before)
    UIScreen *barTV = DMExternalScreenOf(fg);
    SBApplication *frontApp = nil; NSString *barKey = nil; BOOL activeIsWindow = NO, barNative = NO;
    int barWay = DMBarFrontOn(barTV, &frontApp, &barKey, &activeIsWindow, &barNative);
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(fg)) {   // the iPadOS 15 TV desktop's menu bar follows the TV's active window (macOS: one menu bar per display)
        barTV = fg.window.screen;   // (this is the TV's bar: no iPad native window name, Finder File/View or Desktop View here, and its own AppMenus slot)
        id tv = MSBExt15TVActiveApp();
        frontApp = [tv isKindOfClass:[NSNull class]] ? nil : tv; barKey = nil;
        activeIsWindow = !MSBExt15TVActiveIsFullScreen();   // (a TV window has its own lights; a full-screen TV app gets them in the bar)
    }
#endif
    NSString *appName = frontApp ? ([frontApp displayName] ?: [frontApp bundleIdentifier]) : MSBDShownOwnApp((barTV ? nil : DMNativeActiveAppName()) ?: @"Finder");
#if MSBD_EXT15
    NSString *tvOwn = DM_DISPDESK && barTV && !frontApp && MSBDDeskIsView(fg) ? MSBDDisplayWinActiveName() : nil;   // (an external display's bar: TextEdit or Activity Monitor is the active window there -- its name, as on the iPad's bar)
    if (tvOwn) appName = MSBDShownOwnApp(tvOwn);
#endif

    // ---- traffic lights, right after the logo, while an app is full screen; the titles move right to make room ----
    CGFloat titlesStart = CGRectGetMaxX(lf) + kAppGap * k;
    DMLights *lights = objc_getAssociatedObject(fg, kLightsKey);
    CGRect lightsL = CGRectZero;   // (the traffic lights, in leading coordinates)
    // Locked (the Lock Screen, or the Cover Sheet pulled down): only the Apple menu on the left and the status icons with Control Center on the right --
    // no traffic lights and no menu titles, whatever app was in front, windowed or full screen (2026-09-26: an app's lights stayed on the Lock Screen).
    BOOL locked = DMBarLockedNow();   // (the Cover Sheet pulled down while unlocked counts too: iPad 2. iPadOS 17+ while starting: only managers that exist, DMBarLockedNow)
#if DEBUG
    if (gDMBarForceLockedOnce) locked = YES;
#endif
    objc_setAssociatedObject(fg, kBarLaidOutLockedKey, @(locked), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (K-5: the watcher lays the copy out again if this stops being true)
    objc_setAssociatedObject(fg, kBarLookLockedKey, @(locked), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    btn.accessibilityTraits = UIAccessibilityTraitButton | (locked ? UIAccessibilityTraitNotEnabled : 0);   // (locked, the Apple menu stays shut: VoiceOver says dimmed)
    BOOL wantLights = gShowWindowButtons && frontApp != nil && !activeIsWindow && !locked;   // a window has its own buttons
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static NSMutableDictionary *lastWant = nil; if (!lastWant) lastWant = [NSMutableDictionary dictionary];
        NSString *k = [NSString stringWithFormat:@"%p", fg];
        if (!lastWant[k] || [lastWant[k] boolValue] != wantLights) { lastWant[k] = @(wantLights); if (fg.window && !fg.window.hidden) DMLog([NSString stringWithFormat:@"[lights] status bar traffic lights %@ (active app %@, window in front %d%@)", wantLights ? @"shown" : @"hidden", [frontApp bundleIdentifier], activeIsWindow, barTV ? [NSString stringWithFormat:@", the other display's bar, way %d", barWay] : (barWay ? [NSString stringWithFormat:@", way %d", barWay] : @"")]); }
    }
    if (wantLights) {
        if (!lights) {
            lights = [DMLights new];
            [fg addSubview:lights];
            objc_setAssociatedObject(fg, kLightsKey, lights, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        lights.dotCenterY = timeCentre.y + kLightsDrop * k;
        lights.scale = k;   // (its cells and dots: own sizes, the windows' lights stay)
        BOOL noWindows = DMActiveEngine() == DMEngineNone && !DMSMEngine();
        lights.greenHidden = noWindows;
        lights.greenDisabled = DMAppNeedsFullScreen([frontApp bundleIdentifier]) || DMBarFrontTVFills(DMExternalScreenOf(fg));   // (no engine's window on an extended display, but Stage Manager's; on iPadOS 15 barTV is our own desktop there, with its zoom)
        lights.barKey = (barTV || barWay != kMSBDBarFrontActive) ? barKey : nil;   // (B69 C: another display's front -- its own window, by its key; nil: the active window's, as before)
        lightsL = CGRectMake(CGRectGetMaxX(lf) + (kAppGap - 4.0) * k, 0, kLightCell * k * (noWindows ? 2.0 : 3.0), barH);
        lights.frame = DMBarRect(fg, rtl, lightsL);
        lights.hidden = NO;
        if (!barTV) { gStatusLightsFrame = lights.frame; gStatusLightsDotY = lights.dotCenterY; gStatusLightsTime = CACurrentMediaTime(); }   // (Aerial's lights drop from the iPad's bar)
        [lights setNeedsLayout];
        [fg bringSubviewToFront:lights];
        titlesStart = CGRectGetMaxX(lightsL) + (kAppGap - 4.0) * k;   // 4 pt of each end cell is empty padding
    } else {
        lights.hidden = YES;
    }

    CGFloat leftEnd = wantLights ? CGRectGetMaxX(lightsL) - 4.0 * k : CGRectGetMaxX(lf);   // (where the left end stops: the logo or the lights; the titles, laid out after the right end, extend it)
    CGFloat endsGap = kTitleGap * k;   // (the room kept between the titles and the right end: as between two titles, so no two touch areas meet)
    CGFloat rightLead = CGFLOAT_MAX, rightLeadOther = CGFLOAT_MAX;   // (where the right end starts in this layout, and with the date the other way)

    // ---- the date, when the status bar has dropped its own date label ----
    // After Control Center the in-app status bar removes the date item and only adds it back a
    // while later. Until then, draw the date ourselves in the same font and colour.
    UILabel *dateProxy = objc_getAssociatedObject(fg, kDateProxyKey);
    // Always draw the date ourselves and keep the status bar's own date label invisible. Handing over
    // between the two left gaps: the label is marked opaque up to ~0.4 s before its fade actually starts
    // (opening an app), and it is removed while the rest of the bar is still fading out (closing one).
    BOOL needProxy = YES;
    if (needProxy && !dateProxy) {
        dateProxy = [UILabel new];
        dateProxy.userInteractionEnabled = NO;
        [fg addSubview:dateProxy];
        objc_setAssociatedObject(fg, kDateProxyKey, dateProxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    dateProxy.hidden = !needProxy;
    CGFloat proxyW = 0.0, proxyH = 0.0;
    if (needProxy) {
        dateProxy.text = DMDateString();
        dateProxy.font = tabular ?: timeFont;
        [dateProxy sizeToFit];
        proxyW = dateProxy.bounds.size.width;
        proxyH = dateProxy.bounds.size.height;
    }

    // ---- the clock (date, then time, like macOS) at the far right; icons shift left to make room ----
    // The container that holds the time and date is moved to the right edge itself (labels moved
    // far outside their container's bounds were clipped away, leaving the clock slot blank).
    // (BarUnlock.h MSBDTimeLabelWidth: a time label that has just arrived has iOS's text and width in this pass, the seconds of ours come after its region's next pass)
    CGFloat tw = DMLabelShown(timeLabel) ? MSBDTimeLabelWidth(timeLabel.bounds.size.width, ceil([(UILabel *)timeLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].width)) : 0.0;
    // (the date given up for the menu titles' room -- the bar's two ends, after the right end: common/BarEnds.h --, only while the time shows)
    BOOL dateOff = tw > 0 && [objc_getAssociatedObject(fg, kBarDateOffKey) boolValue];
    if (dateOff) dateProxy.hidden = YES;
    CGFloat dw = dateOff ? 0.0 : needProxy ? proxyW : (DMLabelShown(dateLabel) ? dateLabel.bounds.size.width : 0.0);
    CGFloat clockW = tw + dw + ((tw > 0 && dw > 0) ? kClockGap * k : 0.0);
    CGFloat rightEdge = trailing ? DMBarTrail(fg, rtl, DMBarUntransformed(trailing))   // (the trailing end of the status icons, before any shift)
                                 : (fg.bounds.size.width - baseLeft);
    CGFloat clockLeft = rightEdge - clockW;
    UIView *prevLead = objc_getAssociatedObject(fg, kShiftedKey);
    if (prevLead && prevLead != container) prevLead.transform = CGAffineTransformIdentity;
    objc_setAssociatedObject(fg, kShiftedKey, container, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // container's left edge at the clock's left edge; with no clock, park it after the app name
    container.transform = DMBarShift(rtl, (clockW > 0 ? clockLeft : leftEnd + kLeftGroupGap * k) - baseLeft);
    // ---- Spotlight search icon, between the status icons and the clock ----
    UIImageView *spotIcon = objc_getAssociatedObject(fg, kSpotIconKey);
    UIButton *spotBtn = objc_getAssociatedObject(fg, kSpotButtonKey);
    if (!spotIcon) {
        spotIcon = [UIImageView new];
        spotIcon.contentMode = UIViewContentModeScaleAspectFit;
        spotIcon.userInteractionEnabled = NO;
        [fg addSubview:spotIcon];
        objc_setAssociatedObject(fg, kSpotIconKey, spotIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        spotBtn = [DMAXButton buttonWithType:UIButtonTypeCustom];   // (an assistive feature uses its action itself: DMAXActivateControl)
        spotBtn.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
        spotBtn.accessibilityLabel = @"Spotlight";   // (1.3.7, audit M-3)
        spotBtn.accessibilityHint = @"Searches this iPad.";
        spotBtn.accessibilityUserInputLabels = @[@"Spotlight", @"Search"];
        [spotBtn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMOpenSpotlight(); }]
          forControlEvents:UIControlEventTouchUpInside];
        [fg addSubview:spotBtn];
        objc_setAssociatedObject(fg, kSpotButtonKey, spotBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        UIImage *glyph = [UIImage systemImageNamed:@"magnifyingglass"
            withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:timeFont.pointSize + 0.5 weight:UIImageSymbolWeightSemibold]];
        spotIcon.image = [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    spotIcon.hidden = spotBtn.hidden = !gShowSpotlight;
    objc_setAssociatedObject(fg, kSpotLockHidKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (back after the Lock Screen: it fades in with the other items, DMBarFadeBack)
    CGSize glyphSize = spotIcon.image.size;
    CGFloat spotW = ceil(glyphSize.width), spotH = ceil(glyphSize.height);
    // Anything else that lives in the clock's container (a recording indicator drawn around the time) is part of the clock: the icons keep clear of it.
    CGFloat clockEdge = clockLeft;
    for (UIView *extra in container.subviews) {
        if (extra == timeLabel || extra == dateLabel || extra.hidden || extra.alpha < 0.05 || extra.bounds.size.width < 1.0 || MSBDBarIsPointerHelper(extra)) continue;
        clockEdge = MIN(clockEdge, DMBarLead(fg, rtl, [container convertRect:extra.frame toView:fg]));
    }
    // The Control Center icon (Battery Menu on, or our own Control Center the style: BatteryMenu.h) right before the clock, then the Spotlight icon, as on a Mac; with both off, the
    // status icons end right before the clock instead. Without the Control Center icon the Spotlight icon sits as before (common/BatteryMenu.h).
    MSBDBattRightSide side = DMBattCCLayout(fg, rtl, clockEdge, timeCentre.y, timeFont, k, gShowSpotlight, spotW, kSpotHitSlop * k, kSpotClockGap * k);
    CGFloat spotLeft = side.spotLead;
    if (gShowSpotlight) {
        spotIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(spotLeft, timeCentre.y - spotH / 2.0, spotW, spotH));
        spotBtn.frame = DMBarRect(fg, rtl, CGRectMake(side.spotBtnLead, 0, side.spotBtnTrail - side.spotBtnLead, barH));
        [fg bringSubviewToFront:spotIcon];
        [fg bringSubviewToFront:spotBtn];
    }
    CGFloat iconsEnd = side.iconsEnd;

    if (needProxy && !dateOff) {
        dateProxy.frame = DMBarSnapRect(fg, rtl, CGRectMake(clockLeft, timeCentre.y - proxyH / 2.0, proxyW, proxyH));
#if MSBD_EXT15
        if (DM_EXT15 && tw > 0 && MSBExt15IsTVView(fg)) {   // (the iPadOS 15 TV desktop's bar: the time on whole pixels, the date on its line)
            CGRect line = dateProxy.frame; line.size.height = timeLabel.bounds.size.height; line.origin.y = MSBExt15BarTop(timeCentre.y - line.size.height / 2.0);
            dateProxy.frame = line;
        }
#endif
        [fg bringSubviewToFront:dateProxy];
    }
    {   // the clock (date + time) opens the Today View (DMToggleTodayView)
        UIButton *clockBtn = objc_getAssociatedObject(fg, kClockButtonKey);
        if (!clockBtn) {
            DMAXButton *cb = [DMAXButton buttonWithType:UIButtonTypeCustom];
            cb.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
            // (assistive features, 1.3.7 audit M-3: the date and time as shown, read when asked -- the seconds tick -- and what the clock does)
            __weak UILabel *weakDate = dateProxy;
            cb.axLabel = ^NSString *{ UILabel *d = weakDate; return MSBDAXJoin(@[d.hidden ? @"" : (d.text ?: @""), DMTimeString() ?: @""]); };
            cb.accessibilityHint = @"Shows notifications and widgets.";
            clockBtn = cb;
            __weak UIButton *weakClock = clockBtn;
            [clockBtn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMToggleTodayViewFrom(weakClock); }] forControlEvents:UIControlEventTouchUpInside];
            [fg addSubview:clockBtn];
            objc_setAssociatedObject(fg, kClockButtonKey, clockBtn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        clockBtn.hidden = !gClockOpensToday || clockW <= 0;
        // (read once: as the clock button while that is there -- date and time --, as text otherwise; the status bar's own time label and our time
        //  proxy show the time under the button and were read a second time -- the device test, 5 Oct)
        dateProxy.isAccessibilityElement = clockBtn.hidden;
        if (timeLabel) timeLabel.isAccessibilityElement = clockBtn.hidden;
        if (!clockBtn.hidden) { clockBtn.frame = DMBarRect(fg, rtl, CGRectMake(clockLeft - 4.0 * k, 0, clockW + 8.0 * k, barH)); [fg bringSubviewToFront:clockBtn]; }
    }
    if (dateLabel && dateLabel.alpha != 0.0) dateLabel.alpha = 0.0;   // ours is the one drawn
    if (tw > 0) DMShiftLabel(fg, timeLabel, DMBarRect(fg, rtl, CGRectMake(clockLeft + (dw > 0 ? dw + kClockGap * k : 0.0), 0, tw, 1)).origin.x);   // (its place, as the label's own left edge)
    for (UIView *v in container.subviews) {   // anything else in there stays where the engine put it
        if (v == timeLabel || v == dateLabel) continue;
        if (objc_getAssociatedObject(v, kClockShiftKey)) {
            objc_setAssociatedObject(v, kClockShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            v.transform = CGAffineTransformIdentity;
        }
    }

    UIView *prevTrail = objc_getAssociatedObject(fg, kTrailShiftKey);
    if (prevTrail && prevTrail != trailing) prevTrail.transform = CGAffineTransformIdentity;
    objc_setAssociatedObject(fg, kTrailShiftKey, trailing, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // icons end kClockIconsGap before the spotlight icon, which ends kSpotClockGap before the clock
    {
        CGFloat want = -((rightEdge - iconsEnd) + kClockIconsGap * k);
        // (a big change -- the clock coming back after the Lock Screen -- slides; the everyday small ones, a second digit changing width, do not)
        // (not as the locked look ends -- an unlock, Notification Center pushed up: the bar is coming back then, iOS brings it in, and the icons
        //  sliding over the clock that is already there drew the date and the battery over each other, 1.7.1 item 11; they are in place and the
        //  clock fades in with the other items, DMBarFadeBack)
        // (nor when the date goes or comes back for the titles, below: at once, as a Mac's menu extras; sliding, the icons went over the date)
        if (gDMBarDateTurn) [trailing.layer removeAnimationForKey:@"transform"];
        if (!gDMBarDateTurn && fabs(DMBarShiftOf(rtl, trailing.transform) - want) > 20.0 && fg.window && !fg.window.hidden && !lookWasLocked && ![trailing.layer animationForKey:@"transform"])
            [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ trailing.transform = DMBarShift(rtl, want); } completion:nil];
        else trailing.transform = DMBarShift(rtl, want);
    }
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(fg) && tw > 0) MSBExt15TimeOnPixels(timeLabel);
    if (DM_EXT15 && MSBExt15IsTVView(fg)) MSBExt15SpreadIcons(trailing, 8.0 * k, rtl);   // (the iPadOS 15 TV desktop's bar: iPadOS's own icons as far apart as ours beside them)
#endif
    {   // where the Control Center icons start (for the keyboard pill, which sits just left of them)
        CGFloat left = CGFLOAT_MAX;
        Protocol *item = MSBDBarItemProtocolIn(trailing);   // (only icons: the pointer's light puts helper views of 1 pt at the region's start, BarStatusIcon.h)
        for (UIView *sub in trailing.subviews) {
            if (!DMStatusIconShown(sub, item)) continue;
            CGFloat x = DMBarLead(fg, rtl, [trailing convertRect:sub.frame toView:fg]);
            if (x < left) left = x;
        }
        CGFloat trailLead = left, regionLead = CGFLOAT_MAX;   // (the status icons' own start, which moves with the clock; the other regions' items, which stay)
        // Temporary items the status bar may put in its other region containers (the right half): they count as status icons too.
        for (UIView *region in fg.subviews) {
            if (region == trailing || region == container || ![NSStringFromClass([region class]) isEqualToString:@"UIView"]) continue;
            NSMutableArray *pending = [NSMutableArray arrayWithArray:region.subviews];
            while (pending.count) {
                UIView *v = pending.lastObject; [pending removeLastObject];
                if (MSBDBarIsPointerHelper(v)) continue;   // (nor what the light is made of)
                [pending addObjectsFromArray:v.subviews];
                if (!DMStatusIconShown(v, item)) continue;
                CGFloat x = DMBarLead(fg, rtl, [v.superview convertRect:v.frame toView:fg]);
                if (x > fg.bounds.size.width / 2.0 && x < left) left = x;
                if (x > fg.bounds.size.width / 2.0 && x < regionLead) regionLead = x;
            }
        }
        CGFloat iconsLead = left;   // (where the status icons start, before ours)
        // A copy that is still being built can be laid out once before all its status icons are in place, and the next layout may only come with
        // the next minute (seen on the iPad 2: an app going full screen, the bell and SSH icon over the Airplane icon for ~40 s). So while the icons'
        // start keeps moving, look again shortly after (at most 4 follow-ups in a row; a pass that finds them settled ends it).
        if (left < CGFLOAT_MAX && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0) {
            NSNumber *prevStart = objc_getAssociatedObject(fg, kIconsStartKey);
            int rechecks = [objc_getAssociatedObject(fg, kIconsRecheckKey) intValue];
            if (!prevStart || fabs(prevStart.doubleValue - left) > 0.5) {
                objc_setAssociatedObject(fg, kIconsStartKey, @(left), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (rechecks < 4) {
                    objc_setAssociatedObject(fg, kIconsRecheckKey, @(rechecks + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    __weak UIView *weakFg = fg;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakFg setNeedsLayout]; });
                }
            } else if (rechecks) objc_setAssociatedObject(fg, kIconsRecheckKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            // (M1, after a respring: the copy settled at 918 with the Airplane icon not there yet; that icon came seconds later without a layout
            // of ours, and the SSH icon sat on it until the next minute. So a young copy -- its first 45 s -- also looks again every 2 s while
            // settled; a move found then starts the quick follow-ups above.)
            NSNumber *born = objc_getAssociatedObject(fg, kIconsBornKey);
            if (!born) { born = @(CACurrentMediaTime()); objc_setAssociatedObject(fg, kIconsBornKey, born, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            if (CACurrentMediaTime() - born.doubleValue < 45.0 && !objc_getAssociatedObject(fg, kIconsSlowLookKey)) {
                objc_setAssociatedObject(fg, kIconsSlowLookKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                __weak UIView *weakFg = fg;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    UIView *f = weakFg; if (!f) return;
                    objc_setAssociatedObject(f, kIconsSlowLookKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    [f setNeedsLayout];
                });
            }
        }
        // The AirPods button (Settings > Status Bar > AirPods Menu): over iPadOS's AirPods item while it shows headphones, level or not (AirPodsMenu.h)
        DMAirPodsLayoutButton(fg, left, k);
        // The battery's button (Settings > Status Bar > Battery Menu): over iOS's own battery item, which then opens our battery menu (BatteryMenu.h)
        DMBattLayoutButton(fg, left, k);
        DMBattInsideBar(fg);   // (Battery Percentage in Icon: Settings > Status Bar, off by default)
#if MSBD_BATT_CHARGE
        DMBattHoldBar(fg);     // (a plug in the battery while the Charge Limit's job holds it: BatteryMenu.h, 1.8.6)
#endif
        // Our own headphones icon, nearest the status icons, where iPadOS shows no item for connected headphones (AirPods Menu on: AirPodsMenu.h, 1.8.8.2)
        left = DMAirPodsLayoutOwnIcon(fg, left, timeCentre.y, k);
        // Wi-Fi icon (Settings > Status Bar > Wi-Fi Menu): our own item nearest the status icons, like a Mac's Wi-Fi menu extra beside Control
        // Center; iOS's own Wi-Fi item is left out of our bars then (DMHideStockWiFi). It stays with Wi-Fi off (the empty fan). Tapping it opens its menu.
        left = DMWiFiLayoutIcon(fg, left, timeCentre.y, k);
        left = DMMemMonLayoutIcon(fg, left, timeCentre.y, timeFont, k);
        // VPN icon: its own item right next to the status icons, like a Mac's VPN menu extra next to Control Center, only while a
        // tunnel is connected; iOS's own VPN badge is taken out of the status icons group in our bars (DMHideStockVPN). Tapping it opens its menu.
        UIImageView *vpnIcon = objc_getAssociatedObject(fg, kVPNIconKey);
        if (!vpnIcon) {
            vpnIcon = [UIImageView new];
            vpnIcon.contentMode = UIViewContentModeScaleAspectFit;
            vpnIcon.userInteractionEnabled = NO;
            vpnIcon.image = DMVPNGlyph(timeFont.pointSize);
            [fg addSubview:vpnIcon];
            objc_setAssociatedObject(fg, kVPNIconKey, vpnIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMAXButton *vpnButton = [DMAXButton buttonWithType:UIButtonTypeCustom];
            vpnButton.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
            vpnButton.accessibilityLabel = @"VPN";   // (1.3.7, audit M-3: the connection it shows, read when asked)
            vpnButton.axValue = ^NSString *{ return gVPNConfigName.length ? [@"Connected, " stringByAppendingString:gVPNConfigName] : @"Connected"; };
            vpnButton.accessibilityHint = @"Opens the VPN menu.";
            __weak UIButton *weakVPNButton = vpnButton;
            [vpnButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakVPNButton) DMOpenVPNMenu(weakVPNButton); }] forControlEvents:UIControlEventTouchUpInside];
            [fg addSubview:vpnButton];
            objc_setAssociatedObject(fg, kVPNButtonKey, vpnButton, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        UIButton *vpnButton = objc_getAssociatedObject(fg, kVPNButtonKey);
        // (shown only where this layout places it: a copy with no status icons of its own -- Split View's other app, no engine -- has no place for
        //  it, and the frame it kept would be another moment's, as the Wi-Fi icon's DMWiFiLayoutIcon; 1.8.9.8)
        BOOL vpnPlaced = gVPNActive && left < CGFLOAT_MAX && vpnIcon.image;
        vpnIcon.hidden = vpnButton.hidden = !vpnPlaced;
        if (vpnPlaced) {
            CGFloat w = ceil(vpnIcon.image.size.width * k), h = ceil(vpnIcon.image.size.height * k);   // (iOS's own badge picture: drawn x k, aspect fit)
            left -= 8.0 * k + w;
            vpnIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(left, timeCentre.y - h / 2.0, w, h));
            vpnButton.frame = DMBarRect(fg, rtl, CGRectMake(left - 6.0 * k, 0, w + 12.0 * k, barH));
            [fg bringSubviewToFront:vpnIcon]; [fg bringSubviewToFront:vpnButton];
        }
        {   // Mute icon: next to the status icons (after the VPN icon), only while muted
            DMReadRingerState();
            UIImageView *muteIcon = DMMuteIcon(fg, k);
#if DEBUG
            static BOOL toldOld = NO;   // (S-2's "before": the picture this bar used to make, the symbol at the time's size + 0.5)
            if (!toldOld && timeFont.pointSize > 1.0) {
                toldOld = YES;
                UIImage *old = [UIImage systemImageNamed:@"bell.slash.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:timeFont.pointSize + 0.5 weight:UIImageSymbolWeightSemibold]];
                CGRect oi = DMImageInkRect(old);
                DMLog([NSString stringWithFormat:@"[mute] before 1.4.3: symbol %.1f pt (time %.1f + 0.5), picture %.1fx%.1f pt, ink %.2fx%.2f pt", timeFont.pointSize + 0.5, timeFont.pointSize, old.size.width, old.size.height, oi.size.width, oi.size.height]);
            }
#endif
            BOOL show = DMMuteIconWanted() && left < CGFLOAT_MAX && muteIcon.image;
            muteIcon.hidden = !show;
            if (fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0) gMuteIconShown = show;
            if (show) {
                CGFloat w = ceil(muteIcon.image.size.width), h = ceil(muteIcon.image.size.height);
                left -= 8.0 * k + w;
                muteIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(left, timeCentre.y - h / 2.0, w, h));   // (snapped like the Wi-Fi icon's: the same line)
                [fg bringSubviewToFront:muteIcon];
            }
        }
        // SSH icon, like the VPN one: just left of the status icons, only while someone is connected over SSH
        UIImageView *sshIcon = objc_getAssociatedObject(fg, kSSHIconKey);
        if (!sshIcon) {
            sshIcon = [UIImageView new];
            sshIcon.contentMode = UIViewContentModeScaleAspectFit;
            sshIcon.userInteractionEnabled = NO;
            UIImage *g = [UIImage systemImageNamed:@"terminal" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:timeFont.pointSize + 0.5 weight:UIImageSymbolWeightSemibold]];
            sshIcon.image = [g imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            [fg addSubview:sshIcon];
            objc_setAssociatedObject(fg, kSSHIconKey, sshIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMAXButton *sshButton = [DMAXButton buttonWithType:UIButtonTypeCustom];
            sshButton.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
            sshButton.accessibilityLabel = @"SSH";   // (1.3.7, audit M-3)
            sshButton.axValue = ^NSString *{ return DMSSHSessionActive() ? @"On, someone is connected" : @"On"; };
            sshButton.accessibilityHint = @"Opens the SSH menu.";
            __weak UIButton *weakButton = sshButton;
            [sshButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakButton) DMOpenSSHMenu(weakButton); }] forControlEvents:UIControlEventTouchUpInside];
            [fg addSubview:sshButton];
            objc_setAssociatedObject(fg, kSSHButtonKey, sshButton, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        UIButton *sshButton = objc_getAssociatedObject(fg, kSSHButtonKey);
        BOOL sshPlaced = gSSHActive && left < CGFLOAT_MAX && sshIcon.image;   // (as the VPN icon's: only where placed now)
        sshIcon.hidden = sshButton.hidden = !sshPlaced;
        if (sshPlaced) {
            CGFloat w = ceil(sshIcon.image.size.width), h = ceil(sshIcon.image.size.height);
            left -= 8.0 * k + w;
            sshIcon.frame = DMBarSnapRect(fg, rtl, CGRectMake(left, timeCentre.y - h / 2.0, w, h));
            sshButton.frame = DMBarRect(fg, rtl, CGRectMake(left - 6.0 * k, 0, w + 12.0 * k, barH));
            [fg bringSubviewToFront:sshIcon]; [fg bringSubviewToFront:sshButton];
        }
        {   // (the right end's start: now, and with the date the other way -- its room, the date and the gap before the time; common/BarEnds.h)
            CGFloat ours = iconsLead < CGFLOAT_MAX && left < CGFLOAT_MAX ? iconsLead - left : 0.0;
            CGFloat dateRoom = tw > 0 && proxyW > 0 ? proxyW + kClockGap * k : 0.0;
            rightLead = MSBDBarEndLead(iconsEnd, trailLead, regionLead, ours, 0.0);
            rightLeadOther = MSBDBarEndLead(iconsEnd, trailLead, regionLead, ours, dateOff ? -dateRoom : dateRoom);
        }
        // Live Activities (Settings > Status Bar > Live Activities in Menu Bar, 1.8.4): their pills left of the status icons and ours, as a Mac's
        // (LiveActivities.h); the keyboard button and Control Center's pull region go by where they start. Where they show they are part of the
        // right end for the titles (1.8.9.5, common/BarEnds.h MSBDBarEndWithPills: the left half no longer keeps the titles off them).
        CGFloat pillsFrom = left;
        left = DMLALayoutPills(fg, left, timeCentre.y, k);
        if (left < CGFLOAT_MAX && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0 && (!fg.window.screen || fg.window.screen == [UIScreen mainScreen] || DMTestFlag("/tmp/msb-pillanchor-old"))) gStatusIconsLeft = rtl ? 0.0 : left;   // (the keyboard button's place: left-to-right only, see DMPlaceKeyboardPill; never a display's bar, whose icons start beyond the iPad's edge: the button was thrown there and back, 1089)
        if (left < pillsFrom) { rightLead = MSBDBarEndWithPills(rightLead, left); rightLeadOther = MSBDBarEndWithPills(rightLeadOther, left); }
        // (the 16-18 keyboard button's place, either direction; 0: this bar has no status icons, as beside another app in landscape, where iPadOS
        //  gives them to the other bar -- never the last bar's start, which lay beyond this one's end)
        gPill16IconsLead = left < CGFLOAT_MAX && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0 ? left : 0.0;
    }

    // ---- the menu titles: the app's name (or "Finder" with no app open), File, Edit, the app's own menus, Go, Window, Display, Audio ----
    // Up to the right end: they end a title gap before where it starts without the date (common/BarEnds.h, since 1.8.8.1: the owner, 21 Nov, a
    // narrow bar in portrait with many status icons). Since 1.8.9.5 no longer in the bar's left half (D62; the owner, 4 Dec, Safari on the 11" in
    // landscape: its last menus scrolled away with half the bar empty). What does not fit goes from the end, the app's own first.
    CGFloat titleMaxRight = locked ? 0.0 : fg.bounds.size.width;   // (the bar's end; locked: no room, so every title hides)
    titleMaxRight = MSBDBarTitlesEnd(titleMaxRight, dateOff ? rightLead : rightLeadOther, endsGap);
    // (1.8.9.7: iPadOS's multitasking dots in this bar -- no window engine --: the titles go on past them, like a Mac's past its camera housing;
    //  common/DotsNotch.h, DMDotsNotchFor. No dots, every engine user: none, the titles as before)
    gDMNotchNow = DMDotsNotchFor(fg, rtl, k);
    // (a very long name took the whole bar, 702: then it is cut to its share, MSBDBarNameEnd. But only where that gives one more menu its place: a name was cut
    //  beside empty room, 1.9.5.3's own fault. So the titles are laid out with the whole name first, below. With the dots always its share: it stays before them)
    CGFloat nameEnd = MSBDBarNameEnd(&gDMNotchNow, titlesStart, titleMaxRight, 120.0 * k);
    int namePass = gDMNotchNow.n > 0 ? 2 : 0, nameWhole = 0;
    CGFloat appRight = DMLayoutTitle(fg, rtl, kAppLabelKey, kAppButtonKey, kAppPillKey, appName, UIFontWeightBold, timeFont,
                                     timeCentre.y, titlesStart, namePass ? nameEnd : titleMaxRight,
                                     ^(UIButton *b) { DMLog(@"[appbutton] tapped"); DMOpenAppMenu(b); });
    BOOL finderTitles = !barTV && DMFinderNamedInBar() && appRight > 0;   // (our Finder in front, a Finder window or its Quick Look: File and View too, like a Mac's Finder;
                                                                  //  not for TextEdit, Activity Monitor or Display Settings, our other windows -- audit M7 of 1.8.7.2)
    BOOL desktopView = !barTV && gFinderOn && !finderTitles && !frontApp && !DMNativeActiveApp() && appRight > 0;   // (1.8.9.4: the desktop's own View menu on the iPad's bar)
#if MSBD_EXT15
    if (DM_DISPDESK && barTV && gFinderOn && !frontApp && appRight > 0 && !tvOwn && MSBDDisplayDesktopViewTitle()) desktopView = YES;   // (an external display's own desktop, with its icons and notes: its View menu on that display's bar)
#endif
    BOOL viewShown = NO;
    if (!finderTitles) for (NSValue *k in @[[NSValue valueWithPointer:kFileLabelKey], [NSValue valueWithPointer:kFileButtonKey]])
        ((UIView *)objc_getAssociatedObject(fg, k.pointerValue)).hidden = YES;
    // The app's own menus (1.8.5 item 3, AppMenus.h): File before Edit, the others after it, in the room our own titles after them leave (Go,
    // Window while windowing, Audio while something plays). A title that doesn't fit whole is left out with the ones after it. Not for our Finder
    // window: it has its own File and View. Only with Show Apps' Own Menus on (off: none of it, the bar as before).
    NSString *amBundle = (gAMOn && !finderTitles && appRight > 0 && frontApp) ? [frontApp bundleIdentifier] : nil;
    if (amBundle) DMAMFrontSeenOn(frontApp, barTV != nil);   // (asked when it comes to the front, or while no answer from its process is in; each display's bar its own, B69 E)
    else if (gAMOn && !frontApp) DMAMFrontSeenOn(nil, barTV != nil);   // (none in front -- the Home Screen, our Finder window --: the same app coming back is asked again)
    NSArray<NSString *> *amWant = DMAMTitlesToLay(fg, amBundle);   // (kept as they are while one of our menus or panels is open: F-7)
    // (309, KT 17 Dec: a View menu whatever is in front, as on a Mac, for Fix View to First Page: where the iPad's bar has no View for it -- Settings,
    //  Show Apps' Own Menus off, our TextEdit, the Home Screen with Finder off -- one of ours among the app's titles, where a Mac's View goes;
    //  an app's own View menu takes the row at its end. AppMenuRules.h MSBDAppMenuOursView, the opener DMOpenAppOwnMenu)
    if (MSBDAppMenuOursView(barTV != nil, finderTitles, desktopView, appRight > 0)) amWant = MSBDAppMenuTitlesWithView(amWant);
    NSMutableArray<NSString *> *amShown = [NSMutableArray array];
    CGFloat amGap = kTitleGap * k, amReserve = 0;
    if (amWant.count) {
        // (each of ours: its width, but never less than DMLayoutTitle needs to show it -- Go's 19 pt alone left it hidden, review M3)
        amReserve = MAX(DMAMTitleWidth(@"Go", timeFont), kTitleMinShown) + amGap;
        if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) amReserve += MAX(DMAMTitleWidth(@"Window", timeFont), kTitleMinShown) + amGap;
        if (DMDispMenuWanted()) amReserve += MAX(DMAMTitleWidth(@"Display", timeFont), kTitleMinShown) + amGap;
        if (gAudioTabShown) amReserve += MAX(DMAMTitleWidth(@"Audio", timeFont), kTitleMinShown) + amGap;
    }
titlesAgain:
    if (appRight > 0) {
        leftEnd = appRight;
        CGFloat editStart = appRight + kTitleGap * k;
        if (finderTitles) {
            CGFloat fileRight = DMLayoutTitle(fg, rtl, kFileLabelKey, kFileButtonKey, kFilePillKey, @"File", UIFontWeightRegular, timeFont,
                                              timeCentre.y, appRight + kTitleGap * k, titleMaxRight, ^(UIButton *b) { DMOpenFinderFileMenu(b); });
            if (fileRight > 0) editStart = fileRight + kTitleGap * k;
        } else if ([amWant containsObject:kMSBDAppMenuFile]
                   && (gDMNotchNow.n > 0 ? DMAMNotchRoom(editStart, (const double[]){ DMAMTitleWidth(kMSBDAppMenuFile, timeFont), MAX(DMAMTitleWidth(@"Edit", timeFont), kTitleMinShown) }, 2, timeFont, amGap, titleMaxRight)
                       : editStart + DMAMTitleWidth(kMSBDAppMenuFile, timeFont) <= titleMaxRight - amReserve - MAX(DMAMTitleWidth(@"Edit", timeFont), kTitleMinShown) - amGap)) {
            NSUInteger slot = amShown.count;
            CGFloat r = DMLayoutTitle(fg, rtl, &gAMLabelKeys[slot], &gAMButtonKeys[slot], &gAMPillKeys[slot], kMSBDAppMenuFile, UIFontWeightRegular, timeFont,
                                      timeCentre.y, editStart, titleMaxRight, ^(UIButton *b) { DMOpenAppOwnMenu(b); });
            if (r > 0) { [amShown addObject:kMSBDAppMenuFile]; editStart = r + amGap; }
        }
        CGFloat editRight = DMLayoutTitle(fg, rtl, kEditLabelKey, kEditButtonKey, kEditPillKey, @"Edit", UIFontWeightRegular, timeFont,
                                          timeCentre.y, editStart, titleMaxRight,
                                          ^(UIButton *b) { DMLog(@"[editbutton] tapped"); DMOpenEditMenu(b); });
        if (editRight > 0 && (finderTitles || desktopView)) {
            CGFloat viewRight = DMLayoutTitle(fg, rtl, kViewLabelKey, kViewButtonKey, kViewPillKey, @"View", UIFontWeightRegular, timeFont,
                                              timeCentre.y, editRight + kTitleGap * k, titleMaxRight,
                                              ^(UIButton *b) { if (DMFinderNamedInBar()) DMOpenFinderViewMenu(b); else DMFinderDesktopViewMenuOpen(b); });
            if (viewRight > 0) { editRight = viewRight; viewShown = YES; }
        }
        if (editRight > 0) {
            for (NSString *t in amWant) {
                if ([t isEqualToString:kMSBDAppMenuFile] || amShown.count >= kMSBDAppMenuSlots) continue;
                CGFloat x = editRight + amGap;
                if (gDMNotchNow.n > 0 ? !DMAMNotchRoom(x, (const double[]){ DMAMTitleWidth(t, timeFont) }, 1, timeFont, amGap, titleMaxRight)
                                      : x + DMAMTitleWidth(t, timeFont) > titleMaxRight - amReserve) break;
                NSUInteger slot = amShown.count;
                CGFloat r = DMLayoutTitle(fg, rtl, &gAMLabelKeys[slot], &gAMButtonKeys[slot], &gAMPillKeys[slot], t, UIFontWeightRegular, timeFont,
                                          timeCentre.y, x, titleMaxRight, ^(UIButton *b) { DMOpenAppOwnMenu(b); });
                if (r <= 0) break;
                [amShown addObject:t]; editRight = r;
            }
            leftEnd = editRight;
            CGFloat goRight = DMLayoutTitle(fg, rtl, kGoLabelKey, kGoButtonKey, kGoPillKey, @"Go", UIFontWeightRegular, timeFont,
                                            timeCentre.y, editRight + kTitleGap * k, titleMaxRight,
                                            ^(UIButton *b) { DMLog(@"[gobutton] tapped"); DMOpenGoMenu(b); });
            if (goRight > 0) {
                leftEnd = goRight;
                CGFloat audioStart = goRight + kTitleGap * k;   // Window is only shown while windowing is active; Audio always follows whichever of the two actually laid out
                if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) {   // (Stage Manager as the engine is windowing too, with no engine library; our native windows always are)
                    CGFloat winRight = DMLayoutTitle(fg, rtl, kWinLabelKey, kWinButtonKey, kWinPillKey, @"Window", UIFontWeightRegular, timeFont,
                                                     timeCentre.y, goRight + kTitleGap * k, titleMaxRight,
                                                     ^(UIButton *b) { DMLog(@"[winbutton] tapped"); DMOpenWindowMenu(b); });
                    if (winRight > 0) { leftEnd = winRight; audioStart = winRight + kTitleGap * k; }
                } else {
                    ((UIView *)objc_getAssociatedObject(fg, kWinLabelKey)).hidden = YES;
                    ((UIView *)objc_getAssociatedObject(fg, kWinButtonKey)).hidden = YES;
                }
                if (DMDispMenuWanted()) {   // "Display": while a display is connected (1.8.7 commit 11, DisplaySettings.h)
                    CGFloat dispRight = DMLayoutTitle(fg, rtl, kDispLabelKey, kDispButtonKey, kDispPillKey, @"Display", UIFontWeightRegular, timeFont,
                                                      timeCentre.y, audioStart, titleMaxRight,
                                                      ^(UIButton *b) { DMLog(@"[dispbutton] tapped"); DMDispMenuOpen(b); });
                    if (dispRight > 0) { leftEnd = dispRight; audioStart = dispRight + kTitleGap * k; }
                } else {
                    ((UIView *)objc_getAssociatedObject(fg, kDispLabelKey)).hidden = YES;
                    ((UIView *)objc_getAssociatedObject(fg, kDispButtonKey)).hidden = YES;
                }
                if (gAudioTabShown) {   // only while some app is playing audio (see DMWatchAudioPlaying)
                    CGFloat audioRight = DMLayoutTitle(fg, rtl, kAudioLabelKey, kAudioButtonKey, kAudioPillKey, @"Audio", UIFontWeightRegular, timeFont,
                                                       timeCentre.y, audioStart, titleMaxRight,
                                                       ^(UIButton *b) { DMLog(@"[audiobutton] tapped"); DMOpenAudioMenu(b); });
                    if (audioRight > 0) leftEnd = audioRight;
                } else {
                    ((UIView *)objc_getAssociatedObject(fg, kAudioLabelKey)).hidden = YES;
                    ((UIView *)objc_getAssociatedObject(fg, kAudioButtonKey)).hidden = YES;
                }
            } else {
                ((UIView *)objc_getAssociatedObject(fg, kWinLabelKey)).hidden = YES;
                ((UIView *)objc_getAssociatedObject(fg, kWinButtonKey)).hidden = YES;
                ((UIView *)objc_getAssociatedObject(fg, kDispLabelKey)).hidden = YES;
                ((UIView *)objc_getAssociatedObject(fg, kDispButtonKey)).hidden = YES;
                ((UIView *)objc_getAssociatedObject(fg, kAudioLabelKey)).hidden = YES;
                ((UIView *)objc_getAssociatedObject(fg, kAudioButtonKey)).hidden = YES;
            }
        } else {
            ((UIView *)objc_getAssociatedObject(fg, kGoLabelKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kGoButtonKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kWinLabelKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kWinButtonKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kDispLabelKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kDispButtonKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kAudioLabelKey)).hidden = YES;
            ((UIView *)objc_getAssociatedObject(fg, kAudioButtonKey)).hidden = YES;
        }
    } else {
        // no room for the app name, so none for Edit, Go, Window or Audio either
        ((UIView *)objc_getAssociatedObject(fg, kEditLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kEditButtonKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kGoLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kGoButtonKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kWinLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kWinButtonKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kDispLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kDispButtonKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kAudioLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kAudioButtonKey)).hidden = YES;
    }
    if (!viewShown) {
        ((UIView *)objc_getAssociatedObject(fg, kViewLabelKey)).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, kViewButtonKey)).hidden = YES;
    }
    if (namePass < 2 && appRight > (namePass ? 0.0 : nameEnd)) {   // (a name longer than its share: how many of the menus after it stand there whole?)
        int whole = (int)amShown.count, want = (int)MIN(amWant.count, (NSUInteger)kMSBDAppMenuSlots);
        BOOL window = DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp();
        const void *ours[] = { kEditLabelKey, kGoLabelKey, window ? kWinLabelKey : NULL, DMDispMenuWanted() ? kDispLabelKey : NULL, gAudioTabShown ? kAudioLabelKey : NULL, finderTitles ? kFileLabelKey : NULL, finderTitles || desktopView ? kViewLabelKey : NULL };
        for (unsigned i = 0; i < sizeof ours / sizeof ours[0]; i++) if (ours[i]) {
            UILabel *l = objc_getAssociatedObject(fg, ours[i]); want++;
            if (l && !l.hidden && l.bounds.size.width + 0.5 >= l.intrinsicContentSize.width) whole++;
        }
        BOOL cut = !namePass && whole < want, back = namePass && whole <= nameWhole;
        namePass = cut ? 1 : 2; nameWhole = whole;
        if (cut || back) {
            appRight = DMLayoutTitle(fg, rtl, kAppLabelKey, kAppButtonKey, kAppPillKey, appName, UIFontWeightBold, timeFont, timeCentre.y, titlesStart, cut ? nameEnd : titleMaxRight, ^(UIButton *b) { DMOpenAppMenu(b); });
            [amShown removeAllObjects]; viewShown = NO;
            goto titlesAgain;
        }
    }
    // (Scroll Menus That Don't Fit, 1.8.8.2: where the rule above left the app's last menus out, the titles between its name and our Go are a strip
    //  that scrolls instead, ours right after it (1.8.9.5) -- statusbar/MenuStrip.h; anywhere else it changes nothing)
    //  332 (review 329 309-F1): View of ours with no app's titles -- Show Apps' Own Menus off, our own window or the Home Screen in front -- goes in
    //  the strip too where it does not fit, as Settings' View of ours does with the switch on; the strip's place kept for what is in front)
    NSString *stripKey = amBundle ?: ([amWant containsObject:kMSBDAppMenuView] ? ([frontApp bundleIdentifier] ?: @"(ours)") : nil);
    DMStripLayout(fg, rtl, timeFont, timeCentre.y, k, stripKey, barTV ? 1 : 0, amWant, amShown, appRight, titleMaxRight - amReserve, titleMaxRight, &leftEnd);
    objc_setAssociatedObject(fg, @selector(dm_layoutLogoBody), @(rtl ? 0.0 : leftEnd), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MSBDNotch pillNotch = gDMNotchNow;
    gDMNotchNow.n = 0;   // (the dots' zones are this layout's titles' only)
    objc_setAssociatedObject(fg, kAMShownKey, [amShown copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMAMHideSlots(fg, amShown.count);   // (the slots not used now: an app with fewer menus, another app, no room)
    if (clockW <= 0) container.transform = DMBarShift(rtl, leftEnd + kLeftGroupGap * k - baseLeft);   // (no clock: the region parked after the titles, as before)
    // ---- the bar's two ends never meet: the date gives way to the titles first (common/BarEnds.h) ----
    // The date shows when the titles, laid out as without it, leave it room too; else it goes, and comes back when they do (half a point
    // either way). A change lays the copy out again at once, the date and the icons as they now go, with no slide; once per layout.
    // (and to iPadOS's dots, where the right end with it would lie over them: a narrow half of Split View, common/DotsNotch.h)
    if (MSBDBarDateShows(tw > 0, !dateOff, MAX(leftEnd, MSBDNotchDateEnd(&pillNotch, dateOff ? rightLead : rightLeadOther, endsGap)), dateOff ? rightLeadOther : rightLead, endsGap) == dateOff) {
        objc_setAssociatedObject(fg, kBarDateOffKey, dateOff ? nil : @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gDMBarDateTurn) {
            gDMBarDateTurn = YES;
            @try { [self dm_layoutLogoBody]; } @finally { gDMBarDateTurn = NO; }
        }
    }

    DMApplyBarItemColor(fg, barColor, YES);   // (every item of ours, in one place: DMBarItemColor)
    if (!gDMBarDateTurn) {
        DMPill16SyncState();
        BOOL pillMatch = gPill16Active && DMPill16PidMatchesActive(gPill16Pid, frontApp, barNative);
#if DEBUG
        objc_setAssociatedObject(fg, @selector(DMPill16Publish), [NSString stringWithFormat:@"front %@ native %d locked %d TV %d match %d", [frontApp bundleIdentifier], barNative, locked, barTV != nil, pillMatch], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
#endif
        DMPill16SetNotches(pillNotch.n, pillNotch.lo, pillNotch.hi);
        DMPill16LayoutBar(fg, rtl, locked, barTV != nil, barH, timeCentre.y, timeFont.pointSize, k, gPill16IconsLead, leftEnd, pillMatch);
        DMPill16SetNotches(0, NULL, NULL);
        if (pillMatch) {
            UIView *kbI = objc_getAssociatedObject(fg, kPill16KBIconKey);
            UIView *micI = objc_getAssociatedObject(fg, kPill16MicIconKey);
            if (kbI) kbI.tintColor = barColor;
            if (micI) micI.tintColor = barColor;
        }
    }
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(fg)) MSBExt15Sharpen(fg);   // (the iPadOS 15 TV desktop's bar, on a display with more than one pixel a point)
#endif
    if (lookWasLocked && !locked) DMBarFadeBack(fg, shownBefore, timeLabel, ![shownBefore containsObject:[NSValue valueWithPointer:kDateProxyKey]]);   // (the locked look ends: what comes back fades in, once)

    if (DMLabelShown(timeLabel) && timeLabel.bounds.size.width > 1.0) {   // where the time is drawn, for the Lock Screen (see DMShowTimeProxy)
        objc_setAssociatedObject(fg, kTimeSlotKey, [NSValue valueWithCGRect:[timeLabel.superview convertRect:timeLabel.frame toView:fg]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(fg, kTimeSlotFontKey, ((UILabel *)timeLabel).font, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (created) {
        DMLog([NSString stringWithFormat:@"[attach] logo=%@ container=%@ trailing=%@ fg=%@", NSStringFromCGRect(logo.frame),
               NSStringFromCGRect(container.frame), NSStringFromCGRect(trailing.frame), NSStringFromCGRect(fg.bounds)]);
    }
    if (DMTestFlag("/tmp/macstatusbar-debug") && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0) {   // debug timeline of everything visible in this status bar copy
        NSMutableString *dump = [NSMutableString string];
        NSMutableArray *stack = [NSMutableArray arrayWithObject:@[fg, @0]];
        while (stack.count) {
            NSArray *e = stack.lastObject; [stack removeLastObject];
            UIView *v = e[0]; int d = [e[1] intValue];
            if (d > 0 && !v.hidden && v.alpha > 0.01 && v.bounds.size.width > 0.5) {
                CGRect r = [v.superview convertRect:v.frame toView:fg];
                [dump appendFormat:@"\n%*s%@ x %.1f..%.1f y %.1f h %.1f a %.2f", d * 2, "", NSStringFromClass([v class]), r.origin.x, r.origin.x + r.size.width, r.origin.y, r.size.height, v.alpha];
            }
            if (d < 5) for (UIView *sub in [v.subviews reverseObjectEnumerator]) [stack addObject:@[sub, @(d + 1)]];
        }
        static NSMutableDictionary *lastDump = nil; if (!lastDump) lastDump = [NSMutableDictionary dictionary];
        NSString *key = [NSString stringWithFormat:@"%p", fg];
        NSString *cmp = [dump stringByReplacingOccurrencesOfString:@"a 1.00" withString:@""];
        if (![lastDump[key] isEqualToString:cmp]) { lastDump[key] = cmp; DMLog([NSString stringWithFormat:@"[bar] %p in %@ (icons start %.1f, ssh %d)%@", fg, NSStringFromClass([fg.window class]), gStatusIconsLeft, gSSHActive, dump]); }
    }
    static int clipLog = 0;
    if (clipLog < 2 && clockW > 0) {
        clipLog++;
        DMLog([NSString stringWithFormat:@"[clip] container clips=%d layer.masks=%d, fg clips=%d, trailing clips=%d; date frame in fg=%@ time frame in fg=%@ (alpha %.2f/%.2f hidden %d/%d)",
               container.clipsToBounds, container.layer.masksToBounds, fg.clipsToBounds, trailing.clipsToBounds,
               dateLabel ? NSStringFromCGRect([dateLabel.superview convertRect:dateLabel.frame toView:fg]) : @"-",
               NSStringFromCGRect([timeLabel.superview convertRect:timeLabel.frame toView:fg]),
               dateLabel.alpha, timeLabel.alpha, dateLabel.hidden, timeLabel.hidden]);
    }
    static int geometryLogs = 0;
    if (geometryLogs < 14 && clockW > 0) {
        geometryLogs++;
        CGSize need = [(UILabel *)timeLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)];
        DMLog([NSString stringWithFormat:@"[clock] \"%@\" timeW=%.1f needs=%.1f dateW=%.1f -> clock %.1f..%.1f (right edge %.1f), icons shifted %.1f",
               ((UILabel *)timeLabel).text, tw, need.width, dw, clockLeft, clockLeft + clockW, rightEdge, -(clockW + kClockIconsGap)]);
    }
}

%end
%end

// Keep the logo's colour in step with the time when the status bar restyles
// (light/dark content behind it).
%group MSBDMenuBarMain
%hook _UIStatusBarStringView

- (void)setAlpha:(CGFloat)a {
    UIView *me = (UIView *)self;
    if (DMIsDateLabel(me)) a = 0.0;   // our own date is drawn instead (see dm_layoutLogo)
    else if (DMIsTimeLabel(me) && [objc_getAssociatedObject(me.superview.superview, kClockSuppressedKey) boolValue]) a = 0.0;   // the other status bar copy draws the clock
    %orig(a);
    if (a > 0.01) DMAttachIfFilled(me.superview.superview, "a label was shown");   // (17+ only)
}

// Keep every item of ours in step with the time when the status bar restyles (DMApplyBarItemColor). Read the label's
// FINAL colour after %orig, so tweaks that recolour it (ColorBar15) are followed rather than fought.
- (void)setTextColor:(UIColor *)color {
    %orig;
    UIView *me = (UIView *)self;
    UIView *fg = me.superview.superview;
    UILabel *logo = fg ? objc_getAssociatedObject(fg, kLogoKey) : nil;
    if (!logo) return;
    if (me != DMFirstStringView(me.superview)) return;
    if (me.superview != DMLeadingContainer(fg)) return;
    DMApplyBarItemColor(fg, DMBarItemColor(fg, me), YES);   // (every item of ours, as the layout does: an app asking for the other style restyles the bar without one)
}
// The same when the time's tint changes: a tweak that colours the bar through the string views' tint (ColorBar15: their text follows the tint,
// DMLabelDrawnColor) recolours it without a new text colour.
- (void)tintColorDidChange {
    %orig;
    UIView *me = (UIView *)self;
    UIView *fg = me.superview.superview;
    if (!fg || !objc_getAssociatedObject(fg, kLogoKey) || me != DMFirstStringView(me.superview) || me.superview != DMLeadingContainer(fg)) return;
    DMApplyBarItemColor(fg, DMBarItemColor(fg, me), YES);
}

// The status bar writes the time without seconds once a minute; substitute ours.
- (void)setText:(NSString *)text {
    if (DMIsTimeLabel((UIView *)self)) text = DMTimeString();
    %orig(text);
    if (text.length) DMAttachIfFilled(((UIView *)self).superview.superview, "a label got its text");   // (17+ only)
}

// If the status bar resets a clock label's transform (its own animations), keep our shift.
- (void)setTransform:(CGAffineTransform)t {
    NSNumber *shift = objc_getAssociatedObject((id)self, kClockShiftKey);
    if (shift && !gApplyingClockTransform && CGAffineTransformIsIdentity(t))
        t = CGAffineTransformMakeTranslation(shift.doubleValue, 0);
    %orig(t);
}

%end
%end


// A Dock icon's menu is a _UIContextMenuContainerView added to SBFloatingDockWindow; it is removed when the menu closes.
@interface _UIContextMenuContainerView : UIView
@end
static __weak UIView *gDockMenuFrom, *gHomeMenuFrom;   // whose menu it is: the end of any other one (an app's, a menu of ours, the one before) leaves the mark
%group MSBDMenuBarMain
%hook _UIContextMenuContainerView
- (void)didMoveToWindow {
    %orig;
    MSBDIdleWakeAll();
    UIWindow *w = ((UIView *)self).window;
    if (w && gCtxAskedAt > 0) { DMLog([NSString stringWithFormat:@"[ctxperf] menu on screen %.0f ms after it was asked (%@)", (CACurrentMediaTime() - gCtxAskedAt) * 1000.0, NSStringFromClass([w class])]); gCtxAskedAt = 0; }
    if (w && [NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) {
        gDockMenuWindow = w; gDockMenuFrom = self;   // (before the levels: our native windows go just under this window, DMNativeFrontLevel)
        if (!gDockMenuOpen) { gDockMenuOpen = YES; DMLog(@"[lights] dock menu opened: windows go under the Dock"); }
        DMApplyWindowLevel();
    } else if (!w && gDockMenuOpen && gDockMenuFrom == self) {
        gDockMenuOpen = NO; gDockMenuWindow = nil; gDockMenuFrom = nil;
        DMLog(@"[lights] dock menu closed: windows back to normal");
        DMApplyWindowLevel();
    }
    // A Home Screen icon's menu (in SBHomeScreenWindow, under the windows): the windows fade while it is open (DMSyncWindowFade)
    if (w && [NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) {
        gHomeMenuFrom = self;
        if (!gHomeMenuOpen) { gHomeMenuOpen = YES; DMLog(@"[lights] Home Screen icon menu opened: windows fade away"); }
        dispatch_async(dispatch_get_main_queue(), ^{ DMSyncWindowFade(); });
    } else if (!w && gHomeMenuOpen && gHomeMenuFrom == self) {
        gHomeMenuOpen = NO; gHomeMenuFrom = nil;
        DMLog(@"[lights] Home Screen icon menu closed: windows come back");
        dispatch_async(dispatch_get_main_queue(), ^{ DMSyncWindowFade(); });
    }
}
%end
%end

// ===== keeping the status bar's own actions away from our controls =========
// A touch (or pointer click) on one of our controls in the bar is that control's, never the status bar's region action. iPadOS's bar runs the
// action of the region under the touch: the time-and-date region's brings Notification Center down (with the pointer: -[SpringBoard
// handleStatusBarHoverActionForRegion:] 0), the status icons' region's opens Control Center (1). This rule's first set had only the logo and
// the menus, but the time region lies under our clock: since 17 (SystemStatusUI) a region is measured from its own view
// (-[STUIStatusBar _frameForActionable:actionInsets:] converts the view's bounds; -absoluteHoverFrame unites its items' views), and our bar
// moves the time-and-date view to the right end to draw the clock there (dm_layoutLogoBody, above): the time region lay under our clock, the
// icons' region under our icons. 15/16 (UIKit's bar) measure the time region under our clock as well (landscape: 15.6.1 {{1105, -3}, {74, 22}},
// 16.7.7 {{955, -3}, {64, 20}}), the icons' region reaching under the Spotlight button's edge. A pointer resting on the clock made the time
// region the bar's -hoveredActionable, -gestureRecognizerShouldBegin: then starts the region's action for any touch there, so a click or tap on
// the clock brought Notification Center down (the Lock Screen look) and cancelled the clock's own tap (17.5.1, 30 Oct; with the first set the
// same on 15.6.1 and 16.7.7). So every control of ours counts, the clock too; elsewhere the regions' actions stay.
static BOOL DMPointOverOurControl(UIView *bar, UIGestureRecognizer *g) {
    if (![g respondsToSelector:@selector(locationInView:)]) return NO;
    UIView *fg = nil; @try { fg = [bar valueForKey:@"foregroundView"]; } @catch (id e) {}   // (KVC on a private class, in a hook that runs on every pull: guarded)
    if (![fg isKindOfClass:[UIView class]]) return NO;
    CGPoint p = [g locationInView:fg];
    UIButton *btn = objc_getAssociatedObject(fg, kButtonKey);
    if (btn && CGRectContainsPoint(btn.frame, p)) return YES;   // (the logo: also while it is fading in)
    UIView *lightsView = objc_getAssociatedObject(fg, kLightsKey);
    if (lightsView && !lightsView.hidden && CGRectContainsPoint(lightsView.frame, p)) return YES;
    const void *keys[] = { kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kMemMenuButtonKey,
                           kVPNButtonKey, kWiFiButtonKey, kAirPodsButtonKey, kSpotButtonKey, kClockButtonKey, kBattButtonKey, kCCButtonKey, kPill16KBButtonKey, kPill16MicButtonKey, DM_AM_BUTTONS };   // (the battery: our menu, not Control Center, while Battery Menu is on)
#if DEBUG
    if (DMTestFlag("/tmp/msb-bar-apple-actions")) {   // (tests: the set before 1.7.1 -- the clock and the icons left to iPadOS's region actions)
        const void *old[] = { kAppButtonKey, kEditButtonKey, kGoButtonKey, kSpotButtonKey };
        for (unsigned i = 0; i < sizeof(old) / sizeof(old[0]); i++) { UIButton *b = objc_getAssociatedObject(fg, old[i]); if (b && !b.hidden && CGRectContainsPoint(b.frame, p)) return YES; }
        return NO;
    }
#endif
    for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
        UIButton *b = objc_getAssociatedObject(fg, keys[i]);
        if (b && !b.hidden && CGRectContainsPoint(b.frame, p)) return YES;
    }
    if (DMLAPillAt(fg, p)) return YES;   // (a Live Activity's pill: its card, 1.8.4)
    if (DMStripInRoom(fg, p)) return YES;   // (the scrolling titles' room, its chevrons and the space between: ours, 1.8.8.2 MenuStrip.h)
    return NO;
}

// A click on iPadOS's own status icons in our bar (1.8.7.9, KT 18 Nov: Control Center opens only from our Control Center icon). The AirPods battery,
// rotation lock, location, Focus, the Wi-Fi item with the Wi-Fi Menu off and every other iPadOS item sit in the status icons' region, and that
// region's click action (+[_UIStatusBarHoverRegionAction trailingHoverAction]) runs -[SpringBoard handleStatusBarHoverActionForRegion:] 1, which
// opens Control Center. The bar's action recognizer runs it for a pointer click, or for a finger touch while the pointer rests on the icons
// (-hoveredActionable). YES when all of these hold, then that recognizer does not begin and the click does what a click on empty bar space does:
//  (a) it is the bar's own action recognizer (not the pulls from the top edge, which are other recognizers, not another tweak's gesture or
//      SpringBoard's scroll-to-top tap);
//  (b) the bar is ours and our Control Center icon shows in it (not the Lock Screen look, Control Center's header copy, a Stage Manager strip, or
//      Battery Menu off with iPadOS's own Control Center style: there iPadOS's icons keep their click);
//  (c) the target is a region, not a display item's own action (a call or recording pill), and iPadOS's battery item is in it: the status icons'
//      region, never the time's (Notification Center). +trailingHoverAction makes a new object on every call, so the action cannot tell it;
//  (d) that region has an enabled action, the one -statusBarGesture: would run (hoverAction, else action);
//  (e) the touch is inside it, as UIKit asks before it runs the action.
// The target: the one UIKit picked in its -gestureRecognizerShouldBegin:, else the hovered one (where an iOS version picks it later).
static BOOL DMIconsClickRefused(UIView *bar, UIGestureRecognizer *g) {
    static SEL sAGR, sTarget, sHovered, sRegions, sItems, sItem, sHoverAction, sAction, sEnabled, sInside;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sAGR = NSSelectorFromString(@"actionGestureRecognizer"); sTarget = NSSelectorFromString(@"targetActionable"); sHovered = NSSelectorFromString(@"hoveredActionable");
        sRegions = NSSelectorFromString(@"regions"); sItems = NSSelectorFromString(@"displayItems"); sItem = NSSelectorFromString(@"item");
        sHoverAction = NSSelectorFromString(@"hoverAction"); sAction = NSSelectorFromString(@"action"); sEnabled = NSSelectorFromString(@"isEnabled");
        sInside = NSSelectorFromString(@"_gestureRecognizer:isInsideActionable:");
    });
    if (![bar respondsToSelector:sAGR] || ((id (*)(id, SEL))objc_msgSend)(bar, sAGR) != g) return NO;   // (a)
    UIView *fg = nil; @try { fg = [bar valueForKey:@"foregroundView"]; } @catch (id e) {}
    if (![fg isKindOfClass:[UIView class]] || !objc_getAssociatedObject(fg, kLogoKey)) return NO;   // (b) our bar
    UIView *cc = objc_getAssociatedObject(fg, kCCButtonKey);
    if (!cc || cc.hidden || cc.superview != fg) return NO;   // (b) our Control Center icon in it
    id target = [bar respondsToSelector:sTarget] ? ((id (*)(id, SEL))objc_msgSend)(bar, sTarget) : nil;   // (c)
    if (!target && [bar respondsToSelector:sHovered]) target = ((id (*)(id, SEL))objc_msgSend)(bar, sHovered);
    id regions = target && [bar respondsToSelector:sRegions] ? ((id (*)(id, SEL))objc_msgSend)(bar, sRegions) : nil;
    if (![regions isKindOfClass:[NSDictionary class]]) return NO;
    BOOL region = NO;
    for (id r in [(NSDictionary *)regions allValues]) if (r == target) { region = YES; break; }
    Class ic = DMBattItemClass();
    id list = region && ic && [target respondsToSelector:sItems] ? ((id (*)(id, SEL))objc_msgSend)(target, sItems) : nil;
    BOOL icons = NO;
    if ([list conformsToProtocol:@protocol(NSFastEnumeration)]) for (id di in list) {
        id it = [di respondsToSelector:sItem] ? ((id (*)(id, SEL))objc_msgSend)(di, sItem) : nil;
        if ([it isKindOfClass:ic]) { icons = YES; break; }
    }
    if (!icons) return NO;
    id act = [target respondsToSelector:sHoverAction] ? ((id (*)(id, SEL))objc_msgSend)(target, sHoverAction) : nil;   // (d)
    if (!act && [target respondsToSelector:sAction]) act = ((id (*)(id, SEL))objc_msgSend)(target, sAction);
    if (![act respondsToSelector:sEnabled] || !((BOOL (*)(id, SEL))objc_msgSend)(act, sEnabled)) return NO;
    return [bar respondsToSelector:sInside] && ((BOOL (*)(id, SEL, id, id))objc_msgSend)(bar, sInside, g, target);   // (e)
}
// After the bar's action recognizer was refused: the target UIKit picked for it is dropped (1.8.7.9, its own change). UIKit clears it only at the
// end of a gesture that ran, and with no pointer resting on the bar it does not pick a new one over an old one: a later finger tap in that region
// ran the old target's action (Control Center, after a click on our battery with the pointer resting on the icons), and one elsewhere in the bar
// was taken and swallowed instead of reaching SpringBoard's scroll-to-top tap. Only for that recognizer: it does not run while it is asked to begin.
static void DMBarDropTarget(UIView *bar, UIGestureRecognizer *g) {
    static SEL sAGR, sSet;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ sAGR = NSSelectorFromString(@"actionGestureRecognizer"); sSet = NSSelectorFromString(@"setTargetActionable:"); });
    if (![bar respondsToSelector:sAGR] || ![bar respondsToSelector:sSet] || ((id (*)(id, SEL))objc_msgSend)(bar, sAGR) != g) return;
    ((void (*)(id, SEL, id))objc_msgSend)(bar, sSet, nil);
}
#if DEBUG
// Row D0 (debug): for the bar's action recognizer, its target and hovered actionable right after iPadOS's answer, and which of the selectors the
// rule uses this iOS has (once); the first refusals.
static NSString *DMIconsActionableText(id a) {
    if (!a) return @"none";
    id ident = [a respondsToSelector:@selector(identifier)] ? DMCall(a, @"identifier") : nil;
    return [NSString stringWithFormat:@"%@ %p %@", NSStringFromClass([a class]), a, ident ?: @""];
}
static void DMIconsLog(UIView *bar, UIGestureRecognizer *g, BOOL orig, BOOL over, BOOL icons, BOOL old) {
    if (![bar respondsToSelector:NSSelectorFromString(@"actionGestureRecognizer")] || DMCall(bar, @"actionGestureRecognizer") != g) return;
    static BOOL told = NO;
    if (!told) {
        told = YES;
        NSMutableString *m = [NSMutableString stringWithFormat:@"[iconscc] %@:", NSStringFromClass([bar class])];
        for (NSString *s in @[@"actionGestureRecognizer", @"targetActionable", @"setTargetActionable:", @"hoveredActionable", @"_gestureRecognizer:isInsideActionable:", @"regions"])
            [m appendFormat:@" %@ %@", s, [bar respondsToSelector:NSSelectorFromString(s)] ? @"yes" : @"NO"];
        DMLog(m);
    }
    static int n = 0;
    if (n++ < 40) DMLog([NSString stringWithFormat:@"[iconscc] begin: orig %d, ours %d, icons %d%@; target %@; hovered %@", orig, over, icons, old ? @" (kill switch: 1.8.7.8's rule)" : @"",
                         DMIconsActionableText([bar respondsToSelector:NSSelectorFromString(@"targetActionable")] ? DMCall(bar, @"targetActionable") : nil),
                         DMIconsActionableText([bar respondsToSelector:NSSelectorFromString(@"hoveredActionable")] ? DMCall(bar, @"hoveredActionable") : nil)]);
    static int refused = 0;
    if (icons && refused++ < 5) DMLog(@"[iconscc] a click on iPadOS's status icons: Control Center only from our icon");
}
#endif

// One of our menu bar's items at a point of the main screen (in points): the logo, a menu title, the window lights, an icon, the clock -- in a
// copy of the bar on that screen that shows (its window up, not faded out). For the first touch after SpringBoard starts on iPadOS 16 (touchfix,
// DMTouchFix: a tap held back from SpringBoard is sent again where it lifted, here even at the screen's top edge).
MSBD_MENU_BAR_SHARED UIView *DMBarControlAtScreenPoint(CGPoint p) {
    UIScreen *main = [UIScreen mainScreen];
    for (UIView *fg in gCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || w.screen != main || fg.bounds.size.width < 300.0 || DMEffectiveAlpha(fg) < 0.5) continue;
        CGPoint q = [fg convertPoint:p fromCoordinateSpace:main.coordinateSpace];
        if (!CGRectContainsPoint(fg.bounds, q)) continue;
        UIView *lightsView = objc_getAssociatedObject(fg, kLightsKey);
        if (lightsView && !lightsView.hidden && CGRectContainsPoint(lightsView.frame, q)) return lightsView;
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kAirPodsButtonKey,
                               kVPNButtonKey, kWiFiButtonKey, kSpotButtonKey, kClockButtonKey, kBattButtonKey, kCCButtonKey, kPill16KBButtonKey, kPill16MicButtonKey, DM_AM_BUTTONS };
        { UIButton *mem = objc_getAssociatedObject(fg, kMemMenuButtonKey); if (mem && !mem.hidden && mem.alpha > 0.05 && CGRectContainsPoint(mem.frame, q)) return mem; }   // (the Memory Monitor's, 652)
        for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
            UIButton *b = objc_getAssociatedObject(fg, keys[i]);
            if (b && !b.hidden && b.alpha > 0.05 && CGRectContainsPoint(b.frame, q)) return b;
        }
        UIView *pill = DMLAPillAt(fg, q);   // (a Live Activity's pill, 1.8.4)
        if (pill) return pill;
    }
    return nil;
}

// ===== Control Center's pull region takes in our status icons (1.7.2 item 12) =====
// A finger pulled down from the top edge brings Control Center over the status bar's trailing part (the status icons) and Notification Center
// anywhere else. SpringBoard measures that part as the screen's width minus where the bar's "fitting trailing" part starts
// (-[SBControlCenterController _trailingStatusBarRegionWidth], read on 15.6.1 and 18.5: -frameForPartWithIdentifier:
// _UIStatusBarPartIdentifierFittingTrailing of UIApp's / the window scene's status bar), and only Control Center's own gesture checks ask it (15.6.1:
// -_isLocationXWithinTrailingStatusBarRegion: for the finger's pull and the grabber, the extended one for the pointer at the top edge). Our SSH, VPN,
// mute and Wi-Fi icons are status icons of our menu bar, just before Apple's, but not Apple's items: a pull starting on them brought Notification
// Center down (seen on 15/16; 18.5 the same: SpringBoard's width, 222.5 pt in landscape, began at the battery percentage, our SSH icon's button 55 pt
// further left). The width SpringBoard gets now reaches our leftmost one (its button's edge, where a tap on it is ours) on the bar that shows.
static BOOL DMOurStatusIconsEdge(CGFloat *edge, BOOL *rtl) {
    UIScreen *main = [UIScreen mainScreen];
    CGFloat W = main.bounds.size.width;
    for (UIView *fg in gCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || w.screen != main || DMEffectiveAlpha(fg) < 0.05) continue;
        CGRect bar = [fg convertRect:fg.bounds toCoordinateSpace:main.coordinateSpace];
        if (bar.origin.y > 1.0 || bar.size.width < W - 1.0) continue;   // (the menu bar at the top of the screen: not a window card's strip, not Control Center's copy)
        BOOL r = DMBarRTL(fg); BOOL any = NO; CGFloat best = r ? -CGFLOAT_MAX : CGFLOAT_MAX;
        const void *keys[][2] = { {kSSHIconKey, kSSHButtonKey}, {kMemMenuIconKey, kMemMenuButtonKey}, {kVPNIconKey, kVPNButtonKey}, {kMuteIconKey, NULL}, {kWiFiIconKey, kWiFiButtonKey}, {kAirPodsButtonKey, NULL}, {kPill16KBIconKey, kPill16KBButtonKey}, {kPill16MicIconKey, kPill16MicButtonKey} };
        for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
            UIView *icon = objc_getAssociatedObject(fg, keys[i][0]);
            if (!icon || icon.hidden || icon.alpha < 0.05 || icon.window != w) continue;
            UIView *btn = keys[i][1] ? objc_getAssociatedObject(fg, keys[i][1]) : nil;
            UIView *v = btn && !btn.hidden && btn.window == w ? btn : icon;
            CGRect f = [v convertRect:v.bounds toCoordinateSpace:main.coordinateSpace];
            if (!(f.size.width >= 1.0) || (r ? CGRectGetMaxX(f) > W - 1.0 : CGRectGetMinX(f) < 1.0)) continue;   // (not laid out yet: no width, or still at the leading edge)
            best = r ? MAX(best, CGRectGetMaxX(f)) : MIN(best, CGRectGetMinX(f)); any = YES;
        }
        CGFloat pills = 0;   // (the Live Activities' pills, left of them: status items of our bar too, 1.8.4)
        if (DMLAPillsEdge(fg, w, r, &pills)) { best = any ? (r ? MAX(best, pills) : MIN(best, pills)) : pills; any = YES; }
        if (!any) continue;
        *edge = best; *rtl = r;
        return YES;
    }
    return NO;
}
%group CCRegionOurIcons
%hook SBControlCenterController
- (double)_trailingStatusBarRegionWidth {
    double w = %orig;
    CGFloat edge = 0; BOOL rtl = NO;
    if (!DMOurStatusIconsEdge(&edge, &rtl)) return w;
    double W = [UIScreen mainScreen].bounds.size.width;
    double ours = MIN(rtl ? edge : W - edge, W / 2.0);   // (right to left: the trailing part is at the left, measured from the left edge; never past half the bar: Notification Center keeps its pull)
    if (DMTestFlag("/tmp/macstatusbar-debug")) { static CFTimeInterval last; if (CACurrentMediaTime() - last > 1.0) { last = CACurrentMediaTime(); DMLog([NSString stringWithFormat:@"[ccregion] Control Center's region: SpringBoard's %.1f pt, to our icons %.1f pt -> %.1f pt", w, ours, MAX(w, ours)]); } }
    return MAX(w, ours);
}
%end
%end
static void DMCCRegionInit(void) {
    Class c = objc_getClass("SBControlCenterController");
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@"_trailingStatusBarRegionWidth")) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (enc && !strcmp(enc, "d16@0:8") && !DMTestFlag("/tmp/msb-noccregion")) { %init(CCRegionOurIcons); DMLog(@"[ccregion] Control Center's pull region takes in our status icons"); }
    else DMLog([NSString stringWithFormat:@"[ccregion] Control Center's region width: %s (left as it is)", enc ?: "not there"]);
}

%group MSBDMenuBarMain
%hook UIStatusBar_Modern
- (void)setAlpha:(CGFloat)a {
    UIView *me = (UIView *)self;
    if (me.alpha != a) DMWatchLog(@"UIStatusBar_Modern setAlpha", self, a);
    // While Control Center is on screen SpringBoard fades every status bar to 0 (the visible one, and
    // its own copies inside Control Center that only fade in later), leaving no bar and no ColorBar15
    // background for seconds. Keep the visible bar as it is, and Control Center's duplicates hidden.
    if (DMControlCenterActive()) {
        NSString *windowClass = NSStringFromClass([me.window class]);
        static int logged = 0;
        if ([windowClass isEqualToString:@"SBControlCenterWindow"]) {
            if (a > 0.01) {
                if (logged++ < 20) DMLog(@"[keepbar] keeping Control Center's own status bar copy hidden");
                a = 0.0;
            }
        } else if (a < 0.01 && me.alpha > 0.99 && me.window && !me.window.hidden) {
            objc_setAssociatedObject(me, kIntendedAlphaKey, @(a), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // remember what it wanted
            if (logged++ < 20) DMLog([NSString stringWithFormat:@"[keepbar] refused to hide the status bar in %@ while Control Center is up", windowClass]);
            a = me.alpha;
        } else {
            objc_setAssociatedObject(me, kIntendedAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        objc_setAssociatedObject(me, kIntendedAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat before = me.alpha;
    %orig(a);
    if (MSBDScreenBarWentOff(before, me.alpha) && !DMTestFlag("/tmp/msb-nobaroff")) DMSMMainBarChanged(me);   // (BarUnlock.h; debug /tmp/msb-nobaroff: as before, for comparison)
}
- (void)setHidden:(BOOL)h {
    UIView *me = (UIView *)self;
    if (me.hidden != h) DMWatchLog(@"UIStatusBar_Modern setHidden", self, h);
    BOOL before = me.hidden;
    %orig;
    if (!before && me.hidden && !DMTestFlag("/tmp/msb-nobaroff")) DMSMMainBarChanged(me);
}
%end
%end

// The multitasking dots (when they are shown: the switch off, or windowing off) sit under the app's status bar in the same switcher page, and our
// status bar takes every touch on it: a finger on the dots never reached them. A touch on the dots' own spot -- their touch area (72 x 34 pt
// around the three dots) while the app under them is on screen -- is left to them, as on a stock iPad.
static BOOL DMDotsNo(NSString *why) {
    static NSString *last = nil;
    if (![why isEqualToString:last] && DMTestFlag("/tmp/macstatusbar-debug")) { last = why; DMLog([@"[dots] not on the dots: " stringByAppendingString:why]); }
    return NO;
}
static NSString *DMPointOnOneDots(UIView *aff, CGPoint p) {   // (nil: p is on these dots; else why not)
    UIWindow *w = aff.window;
    if (!w) return @"no window";
    if (w.hidden || w.alpha < 0.01 || aff.hidden || aff.alpha < 0.01 || !aff.userInteractionEnabled) return [NSString stringWithFormat:@"window hidden %d alpha %.2f, view hidden %d alpha %.2f touch %d", w.hidden, w.alpha, aff.hidden, aff.alpha, aff.userInteractionEnabled];
    for (UIView *sup = aff.superview; sup; sup = sup.superview) if (sup.hidden || sup.alpha < 0.01) return [NSString stringWithFormat:@"%@ hidden", NSStringFromClass([sup class])];
    UIView *dots = nil;
    for (UIView *sv in aff.subviews) if ([NSStringFromClass([sv class]) isEqualToString:@"SBTopAffordanceDotsView"]) { dots = sv; break; }
    // (dots kept invisible -- our engines' title bars and traffic lights take their place: SMEngine's -[SBTopAffordanceDotsView setAlpha:] -- take no
    //  touches: a tap on the Window menu's title over them was left to them and no menu opened, 1.3.4 logic test P2; iPadOS 18 also fades them out a
    //  few seconds after each touch)
    if (!dots || dots.hidden || dots.alpha < 0.01) return dots ? @"dots invisible" : @"no dots subview";
    CGRect f = [dots convertRect:dots.bounds toCoordinateSpace:(w.screen ?: [UIScreen mainScreen]).coordinateSpace];   // (that display's own: measured on the iPad's, a display's dots were somewhere else as soon as the iPad stood upright, 680)
    // (dots up in the bar: from the screen's edge on. Dots below it -- Slide Over's, a little lower, those of a
    //  window further down -- have their 34 pt and no more: the title drawn above them is the bar's, and a click on it did nothing)
    CGFloat top = MAX(0.0, CGRectGetMidY(f) - 17.0), bar = w.screen && w.screen != [UIScreen mainScreen] ? DMTVBarHeight() : DMMenuBarHeight();
    if (CGRectGetMinY(f) >= bar) top = MAX(top, bar);   // (wholly below the bar: the titles are drawn across it, DMDotsNotchFor, and all of it is theirs, 698)
    CGRect area = CGRectMake(CGRectGetMidX(f) - 36.0, top, 72.0, MAX(34.0, CGRectGetMaxY(f)) - top);
    return CGRectContainsPoint(area, p) ? nil : @"elsewhere";
}
// Every app on screen has its own dots (Split View: two; Slide Over: the app over the other one's), so each one seen is asked -- not only the last
// one laid out: a tap on a Slide Over app's dots opened our Go menu under them (A12Z 18.5, 1.6.0).
static BOOL DMPointOnMultitaskingDots(UIView *fromView, CGPoint point) {
    if (gHideMultitaskingDots) return NO;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:gDotsViews.allObjects ?: @[]];
    if (gDotsAffordance && ![views containsObject:gDotsAffordance]) [views addObject:gDotsAffordance];
    if (!views.count) return DMDotsNo(@"no dots view seen yet");
    UIScreen *here = DMExternalScreenOf(fromView);
    CGPoint p = [fromView convertPoint:point toCoordinateSpace:(here ?: [UIScreen mainScreen]).coordinateSpace];
    NSString *why = nil;
    for (UIView *aff in views) {
        if (DMExternalScreenOf(aff) != here) continue;   // (each display's bar and its own dots: the places are counted alike on both)
        NSString *no = DMPointOnOneDots(aff, p);
        if (!no) return YES;
        if (!why || ![no isEqualToString:@"elsewhere"]) why = no;
    }
    return DMDotsNo(why ?: @"no dots on this display");
}

%group MSBDMenuBarMain
%hook _UIStatusBar

// Control Center makes a new status bar every time it opens and drops it when it closes. Another tweak's gesture (PeepReborn's BindableGesture)
// on every status bar keeps a closure that holds the bar itself: bar -> its gesture -> closure -> bar, so none of them was ever freed, each with our
// views in it (~0.3 MB per Control Center open on the M1: SpringBoard 98 -> 108 MB in 60 cycles, 5 dead copies every 10). A bar that is still
// out of any view 2 s after it was taken out is dead: the gestures that do not come from UIKit are taken off it, which ends the loop.
- (void)didMoveToSuperview {
    %orig;
    UIView *me = (UIView *)self;
    if (me.superview || DMTestFlag("/tmp/msb-nobarfree")) return;
    __weak UIView *weakBar = me;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *bar = weakBar;
        if (!bar || bar.superview || bar.window) return;
        static const void *uikit = NULL;
        if (!uikit) { Dl_info i; if (dladdr((__bridge void *)[UIView class], &i)) uikit = i.dli_fbase; }
        const void *own = NULL;   // (the bar's own framework: UIKit on 15/16; 17+: SystemStatusUI, whose recognisers stay too)
        if (DMSBUseSTUI()) { Dl_info i; if (dladdr((__bridge void *)[bar class], &i)) own = i.dli_fbase; }
        NSUInteger n = 0;
        for (UIGestureRecognizer *g in [bar.gestureRecognizers copy]) {
            Dl_info i;
            if (!dladdr((__bridge void *)[g class], &i) || i.dli_fbase == uikit || i.dli_fbase == own) continue;   // (UIKit's own recognisers stay)
            [bar removeGestureRecognizer:g]; n++;
        }
        if (n) DMLog([NSString stringWithFormat:@"[barfree] a dropped status bar: %lu gesture(s) from other tweaks taken off so it can be freed", (unsigned long)n]);
    });
}

- (void)setAlpha:(CGFloat)a {
    if (((UIView *)self).alpha != a) DMWatchLog(@"_UIStatusBar setAlpha", self, a);
    %orig;
}
- (void)setHidden:(BOOL)h {
    if (((UIView *)self).hidden != h) DMWatchLog(@"_UIStatusBar setHidden", self, h);
    %orig;
}

// A touch on the multitasking dots (when shown) goes to them: the app's status bar sits above them in the same switcher page.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    // (not while a native window is active: the menu bar is its menu bar then, and the dots belong to an app window behind it -- "Window" and the
    //  Wi-Fi icon over an app's dots did nothing with Finder in front, iPad 2 30 Sep)
    if (point.y >= 0.0 && point.y < 40.0 && !gHideMultitaskingDots && !DMNativeActiveApp() && DMPointOnMultitaskingDots((UIView *)self, point)) {
        static int n = 0;
        if (n++ < 20) DMLog([NSString stringWithFormat:@"[dots] touch at %@ left to the multitasking dots", NSStringFromCGPoint(point)]);
        return nil;
    }
    return %orig;
}

// Stop the status bar's region action from starting when the touch is on one of our controls (DMPointOverOurControl: the logo, the menus,
// the icons, the clock), or when it is a click on iPadOS's status icons while our Control Center icon shows (DMIconsClickRefused); either way
// the target UIKit picked for it is dropped (DMBarDropTarget).
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    BOOL orig = %orig;
    BOOL over = DMPointOverOurControl((UIView *)self, g);
    BOOL old = NO;
#if DEBUG
    old = DMTestFlag("/tmp/msb-iconscc");   // (debug: 1.8.7.8's rule -- our controls only, no drop -- for before/after rows on one build)
#endif
    BOOL icons = orig && !over && !old && DMIconsClickRefused((UIView *)self, g);
#if DEBUG
    DMIconsLog((UIView *)self, g, orig, over, icons, old);   // (before the drop: the target as iPadOS picked it)
#endif
    static int n = 0;
    if (n++ < 30) DMLog([NSString stringWithFormat:@"[shouldBegin] %@ orig=%d overOurs=%d icons=%d",
                         NSStringFromClass([g class]), orig, over, icons]);
    if (!orig || !(over || icons)) return orig;
    if (!old) DMBarDropTarget((UIView *)self, g);
    return NO;
}

// Belt and braces: if the action fires anyway, swallow it over our controls.
- (void)statusBarGesture:(UIGestureRecognizer *)g {
    BOOL over = DMPointOverOurControl((UIView *)self, g);
    static int n = 0;
    if (n++ < 30) DMLog([NSString stringWithFormat:@"[statusBarGesture] %@ overOurs=%d",
                         NSStringFromClass([g class]), over]);
    if (over) return;
    %orig;
}

%end
%end

// While the menu or a dialog is showing, route every touch on the status bar window
// to it (the window normally passes touches outside the status bar through to apps).
%group MSBDMenuBarMain
%hook UIStatusBarWindow

- (void)setAlpha:(CGFloat)a {
    if (((UIView *)self).alpha != a) DMWatchLog(@"UIStatusBarWindow setAlpha", self, a);
    %orig;
}
- (void)setHidden:(BOOL)h {
    if (((UIView *)self).hidden != h) DMWatchLog(@"UIStatusBarWindow setHidden", self, h);
    %orig;
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *o = gOverlay;
    if (o && o.window == (UIWindow *)self) {
        UIView *hit = [o hitTest:[(UIView *)self convertPoint:point toView:o] withEvent:event];
        if (hit) return hit;
    }
    return %orig;
}
%end
%end

// ---- one clock while two status bars crossfade ----
%group MSBDMenuBarMain
%hook _SBTopAffordanceView
- (void)layoutSubviews {
    %orig;
    gDotsAffordance = (UIView *)self;   // (recorded on every version: the status bar's hit test uses it to let taps on the dots through)
    UIView *v = (UIView *)self;
    if (!DMDotsOurs(v)) return;
    if (!gDotsViews) gDotsViews = [NSHashTable weakObjectsHashTable];
    [gDotsViews addObject:v];
    if (gHideMultitaskingDots) { gDotsOwnChange = YES; v.hidden = YES; gDotsOwnChange = NO; v.userInteractionEnabled = NO; objc_setAssociatedObject(v, kDotsTouchOffKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    else if (objc_getAssociatedObject(v, kDotsTouchOffKey)) { v.userInteractionEnabled = YES; objc_setAssociatedObject(v, kDotsTouchOffKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }   // (switched off: tappable again)
    DMDotsNotchWatch();
}
- (void)setHidden:(BOOL)hidden {
    if (!gDotsOwnChange) objc_setAssociatedObject(self, kDotsWantHiddenKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (what SpringBoard asked for: given back when the switch goes off)
    %orig(gHideMultitaskingDots && DMDotsOurs((UIView *)self) ? YES : hidden);
    DMDotsNotchWatch();
}
- (void)setAlpha:(CGFloat)alpha {
    if (!gDotsOwnChange) objc_setAssociatedObject(self, kDotsWantAlphaKey, @(alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(gHideMultitaskingDots && DMDotsOurs((UIView *)self) ? 0.0 : alpha);
}
%end
%end

// ---- step 2: only the title bar slides (Aerial 5.0 and 3.0, MilkyWay4 and Zetsu) ----
// A turn of the screen: the engines read each window's frame to fit it to the new screen. Our moves (in the windows' transforms) would be read as
// part of it, so they go first; the windows are moved again for the bar once the turn has settled (the 1 s pass in DMAutoHideTick).
%group MSBDMenuBarMain
// ---- Auto-hiding status bar (SpringBoard orientation turn) ----
%hook SpringBoard
- (void)noteInterfaceOrientationChanged:(long long)o duration:(double)duration updateMirroredDisplays:(BOOL)mirrored force:(BOOL)force logMessage:(id)message {
    if (o != DMRealInterfaceOrientation() && DMAutoHideLayout()) {
        for (UIView *st in DMAerialStages()) {
            if (DMAutoHideShiftOf(st) > 0) objc_setAssociatedObject(st, kSBWasTopKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(st, kSBRetopKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a new shape: new tries)
        }
        gSMRetopTries = nil;   // (our Stage Manager engine's windows: new tries too -- DMAutoHideSMRetop)
        DMAutoHideBeforeRetile(); gSBTurnAt = CACurrentMediaTime();
        DMLog([NSString stringWithFormat:@"[autohide] the screen turns to %lld: moves taken back first", o]);
    }
    %orig;
}
%end
%end

// ===== end menu bar module sections =====
MSBD_INTERNAL void MSBDMenuBarMainHooksInit(void) {
    %init(MSBDMenuBarMain, _UIStatusBarForegroundView = DMSBClass("_UIStatusBarForegroundView"), _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"),
          UIStatusBar_Modern = DMSBClass("UIStatusBar_Modern"), _UIStatusBar = DMSBClass("_UIStatusBar"), UIStatusBarWindow = DMSBClass("UIStatusBarWindow"));
}
MSBD_INTERNAL void MSBDMenu_DMCCRegionInit(void) { DMCCRegionInit(); }
MSBD_INTERNAL void MSBDMenu_DMPill16ApplyPref(BOOL on) { DMPill16ApplyPref(on); }
MSBD_INTERNAL void MSBDMenu_DMPill16Publish(void) { DMPill16Publish(); }
