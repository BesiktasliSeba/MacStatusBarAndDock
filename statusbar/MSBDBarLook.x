// MSBDBarLook.x -- the menu bar module (M04), one of its unit files: the bar's look: diagnostics, item colour, white / full-screen bar text, the
// Today and Lock Screen clocks, no flash, stock items, BarForeground, cover sheet leaving, SB attach 17, clock back, startup watcher, top edge, touch
// fix, clock balance. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files share is in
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
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
// ---- Intra-module forward declarations ----
static BOOL DMStockVPNRecheck(UIView *fg);
static void DMRefreshVPNState(void);
static BOOL DMBarDarkTextOn(UIView *fg);
static UIColor *DMTrailingIconColor(UIView *trailing);
static BOOL DMBarItemsAskBeforeOurs(UIView *fg);
static BOOL DMBarLayingOut(UIView *fg);
static void DMClosedUpClockBack(UIView *fg);
static void DMHoldSafetyCheck(UIView *fg, int checks);
static void DMClockBackLayout(UIView *fg);
// ---- Status bar diagnostics (untested iPadOS only, common/Diag.h; 1 Oct, issue #5: on iPadOS 17.0 only Apple's own status bar showed, so a step
// of dressing it quietly gave up there). Counts which step of -dm_layoutLogo each layout pass reached, and a sketch of the status bar window's views:
// class names, frames and hidden/alpha flags only -- no text, nothing personal. Written about 35 s and 105 s after SpringBoard starts (20 s and
// 90 s after the hook check, DMDiagHooks, which itself runs 15 s in), and on request.
static NSMutableDictionary<NSString *, NSNumber *> *gSBDiagSteps;
MSBD_MENU_BAR_SHARED void DMSBDiagStep(NSString *step) {
    if (!MSBDDiagEnabled()) return;
    if (!gSBDiagSteps) gSBDiagSteps = [NSMutableDictionary dictionary];
    gSBDiagSteps[step] = @(gSBDiagSteps[step].integerValue + 1);
}
static void DMSBDiagTree(UIView *v, int depth, NSMutableString *out, int *lines) {
    if (!v || depth > 7 || *lines >= 40) return;
    CGRect f = v.frame;   // (compact: the depth as a number, no braces -- spaces and braces triple in the report's link, logic test 1.2.2)
    [out appendFormat:@"%d %@ %.0f,%.0f,%.0f,%.0f%@%@ %lu\n", depth, NSStringFromClass([v class]), f.origin.x, f.origin.y, f.size.width, f.size.height,
        v.hidden ? @" hidden" : @"", v.alpha < 0.01 ? @" a0" : @"", (unsigned long)v.subviews.count];
    (*lines)++;
    for (UIView *sub in v.subviews) DMSBDiagTree(sub, depth + 1, out, lines);
}
// (the first view of class `c` under `v`, depth-first)
static UIView *DMSBDiagFind(UIView *v, Class c) {
    if (!v || !c) return nil;
    if ([v isKindOfClass:c]) return v;
    for (UIView *s in v.subviews) { UIView *r = DMSBDiagFind(s, c); if (r) return r; }
    return nil;
}
// Compact on purpose (the report's link: every space costs 3 characters): the most telling lines first, the sketch last (it is what gets cut).
static void DMSBDiagFlush(void) {
    if (!MSBDDiagEnabled()) return;
    NSMutableString *t = [NSMutableString string];
    CFPropertyListRef st = CFPreferencesCopyAppValue(CFSTR("stockStatusBar"), CFSTR("com.besiktasliseba.macstatusbar"));
    BOOL stock = st && CFGetTypeID(st) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)st);
    if (st) CFRelease(st);
    // which family is in use, and which classes of both families exist (1/0 per class: fg,str,modern,bar,window,vpn,act,pill)
    NSMutableString *uk = [NSMutableString string], *nu = [NSMutableString string];
    for (size_t i = 0; i < sizeof(kDMSBNames) / sizeof(kDMSBNames[0]); i++) {
        [uk appendString:objc_getClass(kDMSBNames[i][0]) ? @"1" : @"0"];
        [nu appendString:objc_getClass(kDMSBNames[i][1]) ? @"1" : @"0"];
    }
    [t appendFormat:@"style %@;bar %@;UIKit %@;STUI %@ (fg,str,mod,bar,win,vpn,act,pill,wifi)\n", stock ? @"Stock" : @"Mac", DMSBUseSTUI() ? @"STUI" : @"UIKit", uk, nu];
    // hooks: the classes the core hooks went on, and the item groups
    if (!stock) [t appendFormat:@"hooks on %@,%@,%@,%@,%@;items %u\n", DMSBName("_UIStatusBarForegroundView"), DMSBName("_UIStatusBarStringView"),
        DMSBName("UIStatusBar_Modern"), DMSBName("_UIStatusBar"), DMSBName("UIStatusBarWindow"), gSBItemHooks];
    if (!stock && DMWiFiOSOK()) [t appendFormat:@"%@\n", DMWiFiDiagLine()];   // (the Wi-Fi menu: how far it got, WiFiMenu.h)
    // (the menus' own window -- SpringBoard's orientation window, DMCreateMenuWindow; 0 = menus fall back to the status bar's window -- and its turn)
    if (!stock) [t appendFormat:@"menuwin%d,%.0fx%.0f\n", gMenuWindow != nil, gMenuWindow.bounds.size.width, gMenuWindow.bounds.size.height];
    // SystemStatusUI's classes (17+): how many, and the ones that look like a window, wrapper or the bar's main views. Read once per SpringBoard
    // run (an image's classes don't change): listing them took ~10 ms of the main thread on the A12Z (18.5), each flush.
    static NSString *stuiLine = nil;
    Class stui = objc_getClass("STUIStatusBar");
    Dl_info di;
    if (!stuiLine && stui && dladdr((__bridge void *)stui, &di) && di.dli_fname) {
        unsigned n = 0;
        const char **names = objc_copyClassNamesForImage(di.dli_fname, &n);
        NSMutableArray *keep = [NSMutableArray array];
        for (unsigned i = 0; i < n; i++) {
            NSString *c = @(names[i]);
            if ([c containsString:@"Window"] || [c containsString:@"Wrapper"] || [c hasSuffix:@"ForegroundView"] || [c hasSuffix:@"_Modern"] || [c isEqualToString:@"STUIStatusBar"]) [keep addObject:c];
        }
        free(names);
        [keep sortUsingSelector:@selector(compare:)];
        stuiLine = [NSString stringWithFormat:@"STUI classes %u:%@\n", n, [keep componentsJoinedByString:@","]];
    }
    if (stuiLine) [t appendString:stuiLine];
    if (!stock && DMMSWOSOK()) [t appendFormat:@"%@\n", DMMSWDiagLine()];   // (the Mac Switcher: its check and gesture hooks, MacSwitcher.h)
    NSMutableArray *steps = [NSMutableArray array];
    for (NSString *k in [gSBDiagSteps.allKeys sortedArrayUsingSelector:@selector(compare:)]) [steps addObject:[NSString stringWithFormat:@"%@ %@", k, gSBDiagSteps[k]]];
    [t appendFormat:@"layout steps: %@\n", steps.count ? [steps componentsJoinedByString:@","] : @"none (the foreground view never laid out)"];
    if (!stock && DMMSWOSOK() && gMSWOn) [t appendFormat:@"msw home:%@\n", gMSWDiagButton];   // (the Mac Switcher's Home button handlers, MacSwitcherButton.h)
    // where the foreground views are (either family), and every window (class without "Window", level, h = hidden)
    Class fgUIKit = objc_getClass("_UIStatusBarForegroundView"), fgNew = objc_getClass("STUIStatusBarForegroundView");
    NSMutableArray *wins = [NSMutableArray array], *fgs = [NSMutableArray array];
    UIWindow *host = nil;
    for (UIWindow *w in DMAllWindows()) {
        NSString *c = [NSStringFromClass([w class]) stringByReplacingOccurrencesOfString:@"Window" withString:@""];
        [wins addObject:[NSString stringWithFormat:@"%@:%.0f%@", c.length ? c : @"UI", w.windowLevel, w.hidden ? @"h" : @""]];
        UIView *a = DMSBDiagFind(w, fgNew), *b = DMSBDiagFind(w, fgUIKit);
        if (a) [fgs addObject:[@"STUI:" stringByAppendingString:c.length ? c : @"UI"]];
        if (b) [fgs addObject:[@"UIKit:" stringByAppendingString:c.length ? c : @"UI"]];
        if (!host && (a || b) && !w.hidden && DMSBIsBarWindowName(NSStringFromClass([w class]))) host = w;
    }
    if (!host) for (UIWindow *w in DMAllWindows()) if (!w.hidden && (DMSBDiagFind(w, fgNew) || DMSBDiagFind(w, fgUIKit))) { host = w; break; }
    [t appendFormat:@"fg in %@\nwindows %@\n", fgs.count ? [fgs componentsJoinedByString:@","] : @"none", [wins componentsJoinedByString:@","]];
    if (host) {
        [t appendFormat:@"sketch %@ %.0f%@\n", NSStringFromClass([host class]), host.windowLevel, host.alpha < 0.01 ? @" a0" : @""];
        int lines = 0;
        for (UIView *sub in host.subviews) DMSBDiagTree(sub, 1, t, &lines);
    }
    MSBDDiagWrite(@"StatusBar", t);
}

// The leading region container: a plain UIView in the leading half of the foreground view (the left half; the right one in a right-to-left
// language, DMBarRTL) that holds _UIStatusBarStringViews (the time and date).
MSBD_MENU_BAR_SHARED UIView *DMLeadingContainer(UIView *fg) {
    Class stringView = DMSBClass("_UIStatusBarStringView");
    BOOL rtl = DMBarRTL(fg);
    CGFloat W = fg.bounds.size.width, bestLead = CGFLOAT_MAX;
    UIView *best = nil;
    for (UIView *v in fg.subviews) {
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"]) continue;
        CGFloat lead = rtl ? W - v.center.x : v.center.x;   // (its centre from the leading end; centre ignores transforms)
        if (lead >= W / 2.0) continue;
        BOOL hasString = NO;
        for (UIView *s in v.subviews) if ([s isKindOfClass:stringView]) { hasString = YES; break; }
        if (!hasString) continue;
        if (!best || lead < bestLead) { best = v; bestLead = lead; }
    }
    return best;
}

// (the string view nearest the leading end: the time; in a right-to-left language the rightmost)
MSBD_MENU_BAR_SHARED UIView *DMFirstStringView(UIView *container) {
    Class stringView = DMSBClass("_UIStatusBarStringView");
    BOOL rtl = DMBarRTL(container);
    UIView *first = nil;
    for (UIView *s in container.subviews) {
        if (![s isKindOfClass:stringView]) continue;
        if (!first || (rtl ? s.center.x > first.center.x : s.center.x < first.center.x)) first = s;
    }
    return first;
}

// The status bar keeps a second, short-format time label beside the date, and on some copies (an app's
// bar as it opens) it sits where the date is expected. Choosing the date by position then put the time
// in the date slot and dropped the real date, so choose by content: not the clock label, and not a time.
MSBD_MENU_BAR_SHARED BOOL DMLooksLikeTime(NSString *t) {
    if (t.length == 0) return NO;
    if ([t containsString:@":"]) return YES;
    // (time separators other than ":" -- Finnish "12.30", French Canadian "12 h 30": compared with the short time of this minute and the one before,
    //  worked out again at every minute and region change; 1.3.3, audit L-7: a string kept for 30 s across a minute change missed the new time)
    static NSString *shortTime = nil, *previous = nil; static long minute = -1; static unsigned gen = 0;
    long nowMinute = (long)floor([[NSDate date] timeIntervalSince1970] / 60.0);
    if (!shortTime || nowMinute != minute || gen != gDMLocaleGen) {
        if (gen == gDMLocaleGen && nowMinute == minute + 1) previous = shortTime; else previous = nil;
        shortTime = [NSDateFormatter localizedStringFromDate:[NSDate date] dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle];
        minute = nowMinute; gen = gDMLocaleGen;
    }
    return [t isEqualToString:shortTime] || (previous && [t isEqualToString:previous]);
}

MSBD_MENU_BAR_SHARED UIView *DMDateStringView(UIView *container) {
    Class stringView = DMSBClass("_UIStatusBarStringView");
    UIView *time = DMFirstStringView(container);
    CGFloat dir = DMBarRTL(container) ? -1.0 : 1.0;   // (the one furthest toward the trailing end: the rightmost; the leftmost right-to-left)
    UIView *best = nil, *blank = nil;
    for (UIView *s in container.subviews) {
        if (![s isKindOfClass:stringView] || s == time) continue;
        NSString *text = ((UILabel *)s).text;
        if (text.length == 0) { if (!blank || dir * s.center.x > dir * blank.center.x) blank = s; continue; }
        if (DMLooksLikeTime(text)) continue;
        if (!best || dir * s.center.x > dir * best.center.x) best = s;
    }
    return best ?: blank;
}


// Creates (once) and lays out one menu title in the status bar: a label, a transparent tap button over it,
// and a highlight pill for while its menu is open. Returns the title's right edge, or -1 if there is no room.
// (x and maxRight in leading coordinates, DMBarRTL: in a right-to-left language the titles go left from the logo)
MSBD_MENU_BAR_SHARED MSBDNotch gDMNotchNow;   // (iPadOS's multitasking dots in the bar being laid out, while its titles are: DMDotsNotchFor; none: n 0, as before)
MSBD_MENU_BAR_SHARED CGFloat DMLayoutTitle(UIView *fg, BOOL rtl, const void *labelKey, const void *buttonKey, const void *pillKey,
                             NSString *text, UIFontWeight weight, UIFont *baseFont,
                             CGFloat centreY, CGFloat x, CGFloat maxRight, void (^onTap)(UIButton *)) {
    UILabel *label = objc_getAssociatedObject(fg, labelKey);
    UIButton *btn = objc_getAssociatedObject(fg, buttonKey);
    UIView *pill = objc_getAssociatedObject(fg, pillKey);
    if (!label) {
        pill = [UIView new];
        pill.layer.cornerRadius = 5.0;
        pill.hidden = YES;
        pill.userInteractionEnabled = NO;
        [fg addSubview:pill];
        objc_setAssociatedObject(fg, pillKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        label = [UILabel new];
        label.userInteractionEnabled = NO;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.isAccessibilityElement = NO;   // (its button reads it: one element per title, 1.3.7 audit M-3)
        [fg addSubview:label];
        objc_setAssociatedObject(fg, labelKey, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        btn = [DMAXButton buttonWithType:UIButtonTypeCustom];   // (an assistive feature uses its action itself: DMAXActivateControl)
        btn.pointerInteractionEnabled = DMButtonPointerEffects();   // (iPadOS's highlight and pull only with its own pointer)
        __weak UIButton *weakBtn = btn;
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakBtn) onTap(weakBtn); }]
      forControlEvents:UIControlEventTouchUpInside];
        // (while it is under a finger the app's titles stay where they are, and the bar is laid out again as the touch ends: F-7b, AppMenus.h)
        NSHashTable *titles = objc_getAssociatedObject(fg, kAMTitleButtonsKey);
        if (!titles) { titles = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(fg, kAMTitleButtonsKey, titles, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        [titles addObject:btn];
        [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMAMTitleTouchEnded(); }]
      forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, buttonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat maxW = maxRight - x;
    BOOL show = text.length && maxW >= kTitleMinShown;
    label.hidden = btn.hidden = !show;
    if (!show) { pill.hidden = YES; return -1.0; }
    // (S-5, 1.3.3: the bar is laid out again many times while an app opens or closes -- the title's font, text and measured size are only made
    //  again when they change; before, each pass made a font and measured every title)
    static NSMutableDictionary<NSString *, UIFont *> *fonts; if (!fonts) fonts = [NSMutableDictionary dictionary];
    NSString *fontKey = [NSString stringWithFormat:@"%.2f/%.2f/%d", baseFont.pointSize, weight, UIAccessibilityIsBoldTextEnabled()];   // (Bold Text turned on or off: iPadOS's clock changed at once, the titles only at the next respring, 702)
    UIFont *font = fonts[fontKey];
    if (!font) { font = [UIFont systemFontOfSize:baseFont.pointSize weight:weight]; if (font) fonts[fontKey] = font; }
    static const void *kTitleSizeKey = &kTitleSizeKey;   // (the label's natural size for its current text and font)
    NSValue *natural = objc_getAssociatedObject(label, kTitleSizeKey);
    if (!natural || label.font != font || ![label.text isEqualToString:text]) {
        if (![label.text isEqualToString:text]) label.text = text;
        if (label.font != font) label.font = font;
        btn.accessibilityLabel = text;   // ("Edit, button, opens the Edit menu" -- the full name even when the title is cut short: 1.3.7, audit M-3)
        btn.accessibilityHint = [NSString stringWithFormat:@"Opens the %@ menu.", text];
        [label sizeToFit];
        natural = [NSValue valueWithCGSize:label.bounds.size];
        objc_setAssociatedObject(label, kTitleSizeKey, natural, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (gDMNotchNow.n > 0) {   // (the dots in this bar: a title that would reach into their zone starts right after it, common/DotsNotch.h)
        CGFloat past = MSBDNotchSkip(&gDMNotchNow, x, MIN(natural.CGSizeValue.width, maxW));
        if (past != x) {
            x = past; maxW = maxRight - x;
            if (maxW < kTitleMinShown) { label.hidden = btn.hidden = pill.hidden = YES; return -1.0; }   // (no room left past them: as any title with none)
        }
    }
    CGFloat w = MIN(natural.CGSizeValue.width, maxW), h = natural.CGSizeValue.height;   // (its colour: DMApplyBarItemColor, with every other item)
    CGFloat k = DMBarItemScale(fg);   // (Menu Bar Size, 1.7.3: its touch area and the open menu's highlight x the size's scale; 1 at Small)
    label.frame = DMBarSnapRect(fg, rtl, CGRectMake(x, centreY + kTitleDrop * k - h / 2.0, w, h));
    btn.frame = DMBarRect(fg, rtl, CGRectMake(x - 8.0 * k, 0, w + 16.0 * k, DMBarCopyHeight(fg)));
    pill.frame = MSBDPixelSnapRect(CGRectInset(btn.frame, 3.0 * k, 3.0 * k), MSBDScreenScaleForView(fg));
    pill.layer.cornerRadius = 5.0 * k;
    [fg bringSubviewToFront:label];
    [fg bringSubviewToFront:btn];
    return x + w;
}

// The dots in the bar (gDMNotchNow): do these titles (w: their widths), from x, and ours after them -- the titles the room kept for ours counts in
// -dm_layoutLogoBody (amReserve): Go, Window, Display, Audio as wanted, each at least kTitleMinShown -- end by the titles' end, each past the dots?
// (No dots: the layout asks x + w <= the end less that room, as before.)
MSBD_MENU_BAR_SHARED BOOL DMAMNotchRoom(CGFloat x, const double *lead, int nLead, UIFont *timeFont, CGFloat gap, CGFloat titleMaxRight) {
    double w[8]; int n = 0;
    for (int i = 0; i < nLead && n < 4; i++) w[n++] = lead[i];
    w[n++] = MAX(DMAMTitleWidth(@"Go", timeFont), kTitleMinShown);
    if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) w[n++] = MAX(DMAMTitleWidth(@"Window", timeFont), kTitleMinShown);
    if (DMDispMenuWanted()) w[n++] = MAX(DMAMTitleWidth(@"Display", timeFont), kTitleMinShown);
    if (gAudioTabShown) w[n++] = MAX(DMAMTitleWidth(@"Audio", timeFont), kTitleMinShown);
    return MSBDNotchRunEnd(&gDMNotchNow, x, w, n, gap) <= titleMaxRight;
}

// iPadOS's multitasking dots in this bar, as zones the titles go on past (common/DotsNotch.h). With no window engine (stock multitasking) iPadOS
// shows them at the top middle of each app, over our bar. Only real dots count: SpringBoard's dots view in an affordance view seen by our hook,
// in a window on this bar's screen, where the bar is, with neither it, its affordance view, any view above them nor its window
// hidden (our Hide Multitasking Dots hides the affordance view: an engine user's bar never has one), and not kept invisible by our Stage Manager
// engine's title bars (its -[SBTopAffordanceDotsView setAlpha:]). The dots' own fading is not read: iPadOS 17 and 18 fade them out a few seconds
// after a touch and in again, and the titles stay where they are meanwhile. Split View and Slide Over: each app's dots, a zone each.
MSBD_MENU_BAR_SHARED MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {
    MSBDNotch z;
    memset(&z, 0, sizeof z);
    UIScreen *screen = fg.window.screen;
    if (!screen || DMSMEngine() || (!gDotsViews.count && !gDotsAffordance)) return z;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:gDotsViews.allObjects ?: @[]];
    if (gDotsAffordance && ![views containsObject:gDotsAffordance]) [views addObject:gDotsAffordance];
    Class dotsClass = objc_getClass("SBTopAffordanceDotsView");
    CGFloat width = fg.bounds.size.width, barH = MAX(fg.bounds.size.height, 1.0);
    for (UIView *aff in views) {
        UIView *dots = nil;
        for (UIView *sv in aff.subviews) if (dotsClass && [sv isKindOfClass:dotsClass]) { dots = sv; break; }
        UIWindow *w = dots.window;
        if (!dots || dots.hidden || aff.hidden || !w || w.hidden || w.alpha < 0.01 || w.screen != screen) continue;
        BOOL off = NO;
        for (UIView *sup = aff.superview; sup && !off; sup = sup.superview) off = sup.hidden || sup.alpha < 0.01;
        if (off) continue;
        CGRect f = [dots convertRect:dots.bounds toCoordinateSpace:screen.coordinateSpace];
        f = [fg convertRect:f fromCoordinateSpace:screen.coordinateSpace];   // (in this bar: a Slide Over window's own is not at the screen's top)
        if (CGRectIsEmpty(f) || CGRectGetMinY(f) >= barH || CGRectGetMaxY(f) <= 0.0) continue;   // (not up in the bar: a window's own dots, lower down)
        CGFloat mid = CGRectGetMidX(f);
        if (mid < 0.0 || mid > width) continue;
        MSBDNotchAdd(&z, rtl ? width - mid : mid, f.size.width / 2.0, kTitleGap * k);
    }
    return z;
}

// The Apple logo is glyph U+F8FF. Measure its real ink (not the text box) once, at 100pt, so it can be
// sized to fill the status bar as tall as possible and centred on what you actually see.
MSBD_MENU_BAR_SHARED BOOL DMLogoInkAt100(CGRect *ink) {
    static BOOL ok = NO, done = NO;
    static CGRect rect;
    if (!done) {
        done = YES;
        UIFont *font = [UIFont systemFontOfSize:100.0 weight:UIFontWeightSemibold];
        unichar ch = 0xF8FF;
        NSString *str = [NSString stringWithCharacters:&ch length:1];
        CTFontRef drawn = CTFontCreateForString((__bridge CTFontRef)font, (__bridge CFStringRef)str, CFRangeMake(0, 1));
        CGGlyph glyph = 0;
        if (drawn && CTFontGetGlyphsForCharacters(drawn, &ch, &glyph, 1)) {
            CTFontGetBoundingRectsForGlyphs(drawn, kCTFontOrientationHorizontal, &glyph, &rect, 1);
            ok = rect.size.height > 1.0;
        }
        if (drawn) CFRelease(drawn);
        DMLog([NSString stringWithFormat:@"[logo] ink at 100pt: %@ (ok=%d)", NSStringFromCGRect(rect), ok]);
    }
    if (ok && ink) *ink = rect;
    return ok;
}


// ColorBar15 (which the owner uses) already colours the bar, so "Automatic" stays out of its way -- only while it really runs here: its library
// loaded into SpringBoard (not switched off in Choicy / iCleaner Pro) and its own switch on. The library check is done once SpringBoard has
// started (every tweak is loaded by then); the switch is read at most every 2 s (this is asked on every status bar layout).
static BOOL DMColorBarActive(void) {
    static int loaded = -1; static CFTimeInterval readAt = -10; static BOOL on = NO;
    if (loaded < 0 || (loaded == 0 && DMProcessAge() < 15.0)) {
        loaded = 0;
        for (uint32_t i = 0; i < _dyld_image_count(); i++) { const char *p = _dyld_get_image_name(i); if (p && strstr(p, "/ColorBar15.dylib")) { loaded = 1; break; } }
    }
    if (!loaded) return NO;
    if (CACurrentMediaTime() - readAt > 2.0) {
        readAt = CACurrentMediaTime();
        CFPreferencesAppSynchronize(CFSTR("com.dcproducts.colorbar15prefs"));
        CFPropertyListRef enabled = CFPreferencesCopyValue(CFSTR("isEnabled"), CFSTR("com.dcproducts.colorbar15prefs"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        on = enabled && CFGetTypeID(enabled) == CFBooleanGetTypeID() && CFBooleanGetValue(enabled);
        if (enabled) CFRelease(enabled);
    }
    return on;
}

static BOOL DMBackgroundWanted(void) {
    if (gBgMode == DMBackgroundOn) return YES;
    if (gBgMode == DMBackgroundOff) return NO;
    return !DMColorBarActive();
}
#if MSBD_EXT15
BOOL MSBExt15BarHasBackground(void) { return DMBackgroundWanted(); }   // (the iPadOS 15 TV desktop: its bar's own tint only where ours draws no background)
#endif

// A solid background behind the status bar's contents, and the text on it (1.8.7.5 WHITEBAR, KT 14 Nov: "if I make the status bar white, the
// text doesnt go black so it becomes a white bar"; the rule: common/BarBackground.h). A light chosen colour is always the background, and when
// the bar it makes is light over what is behind it its text and icons are black: the bar's own foreground colour (DMBarDarkText), iPadOS's
// items and ours alike. A dark colour follows iPadOS's text as before: the chosen colour when the text is light, a light colour when it is dark,
// which keeps it readable whatever the system picks; a switch between the two cross-fades (0.3 s, like the text). Otherwise the colour is only
// written when it changes. (Before, a light colour followed iPadOS's text too: under light text, white on white.) Returns whether the background
// shows.
// The background is a view of the copy itself (the bar's contents view, fg), under everything in it: it shows, hides, fades and goes with that
// copy. (Before, 1.8.7.6 FULLBAR, the 17.5's trace of 16 Nov: it was the copy's but put in the bar, beside the copy. iPadOS gives a bar a new
// contents view after its bar was faded out -- back from a full screen whose window's own bar showed, and every open and close of our Control
// Center --, and each one got a background of its own while the old one stayed in the bar: shown, never coloured again, never hidden, one more
// white layer at 0.36 each time, 204 -> 216 -> 231 -> 242 -> 246 -> 249 over the sky, opaque white in the end; Background Off hid only the
// newest, so a near-white bar with iPadOS's white text, and the grey under a full screen with Off. And a copy we hold hidden by its opacity -- a
// window card's strip that is not the top bar, a copy being set up -- kept its background showing: one more layer under the screen's bar over
// Clock's full screen, 195 where Clock's own strip showed 107.)
static const void *kBackgroundLightKey = &kBackgroundLightKey;
static BOOL DMBarDarkTextOn(UIView *fg);   // (below: our black text is in force on this bar)
static BOOL DMApplyBackground(UIView *fg, UIColor *textColor) {
    UIView *bar = fg.superview;   // _UIStatusBar
    UIView *bg = objc_getAssociatedObject(fg, kBackgroundKey);
    // (a copy collapsed under 300 pt -- an app card being dismissed -- has none, as our layout's narrow branch hides it: a restyle of its time
    //  label put it back, with the dark text on it -- 1.8.7.5 round 1)
    if (!bar || !DMBackgroundWanted() || fg.bounds.size.width < 300.0) { bg.hidden = YES; return NO; }
    if (!bg) {
        bg = [UIView new];
        bg.userInteractionEnabled = NO;
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [fg insertSubview:bg atIndex:0];
        objc_setAssociatedObject(fg, kBackgroundKey, bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat r = 1, g = 1, b = 1;
    BOOL lightText = ![textColor getRed:&r green:&g blue:&b alpha:NULL] || (0.299 * r + 0.587 * g + 0.114 * b) > 0.5;
    // (while our black text is in force the text colour is ours, not iPadOS's -- on a light colour, whose background does not follow the text: not
    //  kept as iPadOS's, or the end of ours looked like a flip of iPadOS's text and faded -- 1.8.7.5 round 1)
    BOOL ours = DMBarDarkTextOn(fg);
    CGRect whole = [fg convertRect:bar.bounds fromView:bar];   // (the whole bar, as before, in the copy's own place)
    if (!CGRectEqualToRect(bg.frame, whole)) bg.frame = whole;
    UIColor *want = MSBDBarBackgroundChosen(gBgColorLight, lightText) ? [(gBgColor ?: [UIColor blackColor]) colorWithAlphaComponent:gBgOpacity]
                                                                      : [UIColor colorWithWhite:0.96 alpha:gBgOpacity];
    if (![bg.backgroundColor isEqual:want]) {
        NSNumber *was = objc_getAssociatedObject(bg, kBackgroundLightKey);
        BOOL flip = !ours && was && was.boolValue != lightText && !bg.hidden && bg.window;
        if (flip) [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                                   animations:^{ bg.backgroundColor = want; } completion:nil];
        else bg.backgroundColor = want;
    }
    if (!ours) objc_setAssociatedObject(bg, kBackgroundLightKey, @(lightText), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    bg.hidden = NO;
    // Under everything of the copy, inside it -- not in the bar itself: PeepReborn's _UIStatusBar layout hook takes out whatever view is at the
    // bar's bottom (its own slot), so a background there was removed on every layout and never showed (M1, iPadOS 15). If anything still moves
    // it, it goes back.
    if (bg.superview != fg || fg.subviews.firstObject != bg) [fg insertSubview:bg atIndex:0];
    return YES;
}

// The trailing region container: a plain UIView in the trailing half (the right half; the left one in a right-to-left language) holding the status icons.
MSBD_MENU_BAR_SHARED UIView *DMTrailingContainer(UIView *fg) {
    BOOL rtl = DMBarRTL(fg);
    CGFloat W = fg.bounds.size.width;
    UIView *best = nil; NSUInteger bestIcons = 0;
    for (UIView *v in fg.subviews) {
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"]) continue;
        if ((rtl ? W - v.center.x : v.center.x) <= W / 2.0) continue;
        if (v.subviews.count == 0) continue;
        // (by its icons: the pointer's helpers in another region do not make that one the icons' -- BarStatusIcon.h; by all its views where they are level)
        NSUInteger icons = DMTestFlag("/tmp/msb-baricons-old") ? 0 : MSBDBarIconCount(v, MSBDBarItemProtocolIn(v));
        if (!best || icons > bestIcons || (icons == bestIcons && v.subviews.count > best.subviews.count)) { best = v; bestIcons = icons; }
    }
    return best;
}
// The protocol that tells the icons in this region (BarStatusIcon.h), and whether a view there is an icon that shows. Kill switch
// /tmp/msb-baricons-old: every view at least 1 pt wide, as before 1.9.5.2.
MSBD_MENU_BAR_SHARED BOOL DMStatusIconShown(UIView *v, Protocol *item) {
    if (DMTestFlag("/tmp/msb-baricons-old")) return !v.hidden && v.alpha >= 0.05 && v.bounds.size.width >= 1.0;
    return MSBDBarIconShown(v, item);
}

// ---- the colour of our status bar items: decided in one place (DMBarItemColor), put on every item in one place (DMApplyBarItemColor) ----
// iOS colours the bar's own text and icons for the style the app in front asks for (light or dark content), and a tweak that recolours the bar
// (ColorBar15) changes that colour after iOS. Every item of ours takes the colour the bar's own text has at that moment: the time label's final
// colour; a copy with no time label (the Lock Screen's) the status icons' colour; else the colour last seen on screen. Applied at every layout of
// a copy, at every restyle of its time label (an app asking for the other style, without a layout of ours) and by the Lock Screen's layout.
// (Before, 1.7.1 item 8 -- KT, M1, Amazon as an Aerial window: some items white, some black: each item was coloured where it was laid out, and a
// restyle reached only the logo, the menu titles but Audio, the date and the Spotlight icon. The Wi-Fi, VPN, mute and SSH icons and the Audio
// title kept the old colour until the next layout of ours -- up to the next minute --, and the Lock Screen's layout coloured only the Wi-Fi and
// mute icons, from another place.)
static UIColor *DMTrailingIconColor(UIView *trailing);
// The colour a label of the bar is drawn in: its text colour -- or its tint colour when its text follows the tint (UIKit's
// -_textColorFollowsTintColor, type-checked). ColorBar15 colours the bar that way: the string views' text follows the tint it sets, while their text
// colour stays the one the app's style asked for. Read as the text colour, the M1's bar with ColorBar15 (all white) under an app asking for dark
// content gave our items black next to Apple's white (1.7.1 item 8, measured 30 Oct: the time label's text colour black, its tint white, white on
// the screen).
static UIColor *DMLabelDrawnColor(UILabel *l) {
    static SEL follows; static dispatch_once_t once; dispatch_once(&once, ^{ follows = NSSelectorFromString(@"_textColorFollowsTintColor"); });
    Method m = l ? class_getInstanceMethod(object_getClass(l), follows) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (enc && (!strcmp(enc, "B16@0:8") || !strcmp(enc, "c16@0:8")) && ((BOOL (*)(id, SEL))objc_msgSend)(l, follows) && l.tintColor) return l.tintColor;
    return l.textColor;
}
MSBD_MENU_BAR_SHARED UIColor *DMBarItemColor(UIView *fg, UIView *timeLabel) {
    UIColor *c = [timeLabel isKindOfClass:[UILabel class]] ? DMLabelDrawnColor((UILabel *)timeLabel) : nil;
    if (!c) { UIView *trailing = DMTrailingContainer(fg); if (trailing) c = DMTrailingIconColor(trailing); }
    return c ?: (gStatusTextColor ?: [UIColor whiteColor]);
}
// ---- a light background's dark text: the bar's own foreground colour (1.8.7.5 WHITEBAR) ----
// The status bar has one colour that overrides its style for every item it draws, text and icons, the battery among them: its -foregroundColor
// (UIKit's _UIStatusBar on 15/16, SystemStatusUI's STUIStatusBar on 17/18 -- DMSBClass). iPadOS's status bar style requests carry it, and the
// bar's style attributes take it as their text and image tint colour (+[_UIStatusBarStyleAttributes styleAttributesForStatusBar:style:] reads
// -foregroundColor: UIKit's own code, run on the Mac, tools/test-barbackground.sh). While our light background is drawn on a bar and its bar is
// light over what is behind it (DMBarTextDarkFor), the bar's foreground colour is black: every write of it goes through -setForegroundColor:, which keeps what iPadOS (or
// anyone) asked for and passes ours on instead; when ours ends, theirs goes back. Our own items follow the bar's time label as before
// (DMBarItemColor), and Battery Percentage in Icon's inks follow the battery's own colour (BatteryMenu.h DMBattInsideOne) at the bar's next
// layout. Nothing else of the bar is changed. Only a bar of ours with our background (DMApplyBackground); not the Lock Screen's own copy,
// which draws none; never with Status Bar Style Stock (not hooked there). Methods not as read: not hooked, iPadOS's text as before, logged.
static BOOL gBarFgHooked = NO;
static UIColor *gBarDarkInk = nil;   // (our black, one object: told apart from a colour someone else writes)
static const void *kBarDarkTextKey = &kBarDarkTextKey;   // (on the bar: @YES while its foreground colour is ours)
static const void *kBarTheirFgKey = &kBarTheirFgKey;     // (on the bar: the foreground colour it was asked for, NSNull for none, kept while ours is in force)
static NSString *DMBarColorText(UIColor *c) {   // (for the log: r g b a, or the colour's own description)
    CGFloat r = 0, g = 0, b = 0, a = 0;
    return [c getRed:&r green:&g blue:&b alpha:&a] ? [NSString stringWithFormat:@"%.2f %.2f %.2f a %.2f", r, g, b, a] : (c.description ?: @"-");
}
// No colour of ours is written while a bar is in its own constraint pass (1.8.7.6, the 17.5's crash at a Notification Center pull). The bar's
// -updateConstraints (SystemStatusUI's STUIStatusBar on 17/18, UIKit's _UIStatusBar on 15/16) places its region items (_updateRegionItems): the
// time label goes into its region again and takes its colour there, and our hooks of that label (-setTextColor:, -tintColorDidChange) decide the
// bar's colour again (DMApplyBarItemColor). A write of the bar's foreground colour restyles the bar, which asks for its constraints again; inside
// that bar's own -updateConstraints UIKit raised "The layout constraints still need update after sending -updateConstraints" and SpringBoard
// crashed (KT's white at 0.36 on the 17.5: our black ending as the Cover Sheet came down; the same can happen at Control Center, the App
// Switcher or a full screen, since 1.8.7.5). gDMBarConstraintDepth: a bar of that class is inside its -updateConstraints (the hook beside
// -setForegroundColor:'s, BarForeground). Meanwhile our writers (DMBarDarkText, DMBarWindowText) write nothing and keep their state: the copy
// is laid out again at the next turn of the main queue, once per copy, and that layout decides again, outside the pass (the old colour stays
// for that frame). Mac test: tools/test-barbackground.sh (ncpull, ncpullfull, ncpullclosedup, ncpullinlayout).
static int gDMBarConstraintDepth = 0;
static BOOL DMBarItemsAskBeforeOurs(UIView *fg);   // (below: iOS's items of a held copy asked before the layout that makes it ours)
static const void *kBarDecideNextTurnKey = &kBarDecideNextTurnKey;   // (on a copy: its layout asked for at the next turn, DMBarDecideNextTurn)
static BOOL DMBarLayingOut(UIView *fg);   // (below: this copy's own layout pass is running)
static void DMBarDecideNextTurn(UIView *fg, NSString *what) {
    // (its layout asked for now as well, for a layout after this pass in the same frame -- but not from the copy's own layout: run inside the
    //  bar's pass, that layout would be run again at once, defer again and ask again, without end (Mac test ncpullinlayout))
    if (!DMBarLayingOut(fg)) [fg setNeedsLayout];
    if (objc_getAssociatedObject(fg, kBarDecideNextTurnKey)) return;   // (one per copy)
    objc_setAssociatedObject(fg, kBarDecideNextTurnKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMLog([NSString stringWithFormat:@"[barcolor] %p: %@ deferred: its bar %p is in its own constraint pass (laid out again at the next turn)", fg, what, fg.superview]);
    __weak UIView *weakFg = fg;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *f = weakFg; if (!f) return;
        objc_setAssociatedObject(f, kBarDecideNextTurnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!f.window) return;   // (out of its window: its next layout there decides)
        DMBarItemsAskBeforeOurs(f);
        [f setNeedsLayout];
        [f layoutIfNeeded];
    });
}
static const void *kBarWindowInkKey = &kBarWindowInkKey;   // (on the screen's own bar over a full-screen window: that window's own text, DMBarWindowText)
static UIColor *DMBarForegroundFor(UIView *bar, UIColor *asked) {   // (-setForegroundColor:'s hook: what the bar takes)
    if (asked != gBarDarkInk) objc_setAssociatedObject(bar, kBarTheirFgKey, asked ?: (id)[NSNull null], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([objc_getAssociatedObject(bar, kBarDarkTextKey) boolValue]) return gBarDarkInk;
    return objc_getAssociatedObject(bar, kBarWindowInkKey) ?: asked;   // (iPadOS's own, or the full-screen window's text in its place)
}
// ---- the screen's own bar over a full-screen window: that window's text (1.8.7.6 FULLBAR, the 17.5's trace of 16 Nov) ----
// The Stage Manager engine on iPadOS 17 and 18: our full screen in a stage that has other windows leaves SpringBoard's own bar on top (iPadOS
// fades it out only for a window alone in its stage), and the window's own status bar strip, in its card, is held hidden (one top bar per
// screen: DMSMStripIsMenuBar). To iPadOS that stage is windows over its wallpaper, so it styles its bar for the wallpaper (the 17.5: light
// content with white, for KT's dark wallpaper, every time), while what is behind the bar is the window. Settings in full screen with Clock's
// window beside it: iPadOS's white on Settings' white under KT's white at 0.36, unreadable, 3 of 3 times; alone, iPadOS's model -- the strip
// on top, styled for Settings -- black. The window's own text is the one iPadOS gives its strip: the strip's time as drawn (else its status
// icons'). The screen's bar takes it in place of iPadOS's (DMBarForegroundFor), whatever the background: with Background Off too, iPadOS's white
// was for the wallpaper there. nil: no full-screen window behind that screen's bar (or something over it on that screen: see below), or its
// text not known (our black left on the strip: iPadOS's colour asked for the strip if it asked for one; no item of the strip shows yet). Not
// on iPadOS 15 and 16, where the top bar rule never counts the screen's own bar over a full-screen card (DMSMMainBarOn: nil there), nor with
// the other engines, whose full screen is iPadOS's own.
// The window is a card that shows (not hidden, not faded out, on its screen) and stays: not while its display's switcher goes Home, where the
// windows zoom into their icons and the Home Screen comes behind the bar (DMSMCardGoesHome, as the title bars leave). What is over it is
// asked for that screen only (1.8.7.6 FULLBAR round 1, the review: the iPad's states were asked for the TV's bar too, so the TV's bar over a
// full-screen window lost its text while the iPad showed its App Switcher, Control Center or the Cover Sheet, and the TV's App Switcher took
// it off the iPad's bar): that display's own App Switcher (DMSMScreenInSwitcher, not the last event of any switcher), our Mac Switcher where
// it shows (DMMSWScreen), and on the iPad's screen iPadOS's Control Center and the Cover Sheet, which are the iPad's alone -- their material,
// not the window, is behind the bar there, as DMWPBarBackdrop has it.
static UIColor *DMBarWindowTextOn(UIScreen *scr, UIView **stripOut) {
    if (!scr || !DMSBUseSTUI() || !DMSMEngine()) return nil;
    BOOL iPad = scr == [UIScreen mainScreen];
    for (UIView *s in gAllBarCopies.allObjects) {
        UIWindow *w = s.window;
        if (!w || w.hidden || w.screen != scr || s.bounds.size.width <= 300.0 || ![NSStringFromClass([w class]) isEqualToString:@"SBMainSwitcherWindow"] || !DMSMInFullScreenCard(s)) continue;
        UIView *card = DMSMCardOfView(s);
        BOOL shows = card && CGRectIntersectsRect([card convertRect:card.bounds toView:nil], w.bounds);
        for (UIView *x = card; x && x != w && shows; x = x.superview) if (x.hidden || x.alpha < 0.01) shows = NO;
        if (!shows) continue;   // (a card left in the tree that does not show: not the window behind the bar)
        if (!DMSMMainBarOn(scr, s)) return nil;   // (the screen's own bar faded out: this strip is the top bar, styled for its window: iPadOS's model)
        if (DMSMScreenInSwitcher(scr) || DMSMCardGoesHome(card) || (gMSWOpen && DMMSWScreen() == scr)
            || (iPad && ((DMControlCenterActive() && !DMCCPanelLeavesDesktop()) || DMCoverSheetShown()))) return nil;
        if (stripOut) *stripOut = s;
        if (DMBarDarkTextOn(s)) { id theirs = objc_getAssociatedObject(s.superview, kBarTheirFgKey); return [theirs isKindOfClass:[UIColor class]] ? theirs : nil; }
        UIView *lead = DMLeadingContainer(s), *time = lead ? DMFirstStringView(lead) : nil;
        UIColor *c = [time isKindOfClass:[UILabel class]] ? DMLabelDrawnColor((UILabel *)time) : nil;
        if (!c) { UIView *trailing = DMTrailingContainer(s); if (trailing) c = DMTrailingIconColor(trailing); }
        return [c resolvedColorWithTraitCollection:(time ?: s).traitCollection];   // (as drawn there, not a colour that follows the screen's bar's traits)
    }
    return nil;
}
static UIColor *DMBarWindowTextUnder(UIView *fg, UIView **stripOut) {   // (fg is the screen's own bar: the full-screen window's text behind it)
    UIWindow *w = fg.window;
    if (!w || w.hidden || fg.bounds.size.width <= 300.0 || ![NSStringFromClass([w class]) isEqualToString:@"SBStatusBarWindow"]) return nil;
    return DMBarWindowTextOn(w.screen, stripOut);
}
// The window's text on the screen's bar, or nil for iPadOS's own again (written as iPadOS's colour through the hook, which takes the window's in
// its place, or our black while that is in force). Returns whether it changed. The state first: the bar's restyle comes back here.
static BOOL DMBarWindowText(UIView *fg, UIColor *ink, UIView *strip) {
    UIView *bar = fg.superview;
    if (!gBarFgHooked || ![bar isKindOfClass:DMSBClass("_UIStatusBar")]) return NO;
    UIColor *was = objc_getAssociatedObject(bar, kBarWindowInkKey);
    if (was == ink || [was isEqual:ink]) return NO;
    if (gDMBarConstraintDepth > 0) { DMBarDecideNextTurn(fg, ink ? @"the full-screen window's text" : @"iPadOS's text for the bar again"); return NO; }   // (nothing written inside a bar's own constraint pass)
    id theirs = objc_getAssociatedObject(bar, kBarTheirFgKey);
    if (!theirs) theirs = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(foregroundColor)) ?: [NSNull null];   // (the bar's own until now: never ours yet)
    objc_setAssociatedObject(bar, kBarWindowInkKey, ink, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(setForegroundColor:), theirs == [NSNull null] ? nil : theirs);
    DMLog(ink ? [NSString stringWithFormat:@"[barcolor] %p: the text of the full-screen window behind it, %@ (its own bar %p; iPadOS asked %@)", bar, DMBarColorText(ink), strip.superview,
                 theirs == [NSNull null] ? @"its style's" : DMBarColorText(theirs)]
              : [NSString stringWithFormat:@"[barcolor] %p: no full-screen window behind it now: iPadOS's text for it again", bar]);
    [fg setNeedsLayout];   // (the battery's number and our items in the bar's new colour, at its next layout)
    return YES;
}
// Black text on this bar (with our light background on it): over our Desktop Picture, its top strip decides (iPadOS's text is for its own wallpaper,
// which ours hides there: DesktopWallpaper.h DMWPBarBackdrop); over a full-screen window, the screen's own bar takes that window's text (under:
// DMBarWindowTextUnder), as does a window's own bar; anywhere else iPadOS's text is for what is behind (an app's own style, iPadOS's wallpaper)
// and stays, unless the bar is light even over black (gBgTextDark). (1.8.7.5 round 1: one guess for every place, black to a mid grey, gave KT's
// white at 0.36 black text on the dark grey it makes over a dark app, 3.1:1 where iPadOS's white read 6.7:1.) common/BarBackground.h.
static BOOL DMBarTextDarkFor(UIView *fg, UIColor *under) {
    if (!gBgColorLight) return NO;
    if (under) return gBgTextDark;   // (the window hides our picture, if one is set)
    MSBDWPTop top;
    if (DMWPBarBackdrop(fg, &top)) return MSBDBarTextDarkOver(gBgRGB[0], gBgRGB[1], gBgRGB[2], gBgOpacity, top.darkest, top.lightest);
    return gBgTextDark;
}
static BOOL DMBarDarkTextOn(UIView *fg) { return [objc_getAssociatedObject(fg.superview, kBarDarkTextKey) boolValue]; }
MSBD_MENU_BAR_SHARED void DMBarDarkText(UIView *fg, BOOL dark) {
    UIView *bar = fg.superview;
    if (!gBarFgHooked || ![bar isKindOfClass:DMSBClass("_UIStatusBar")]) return;
    if ([objc_getAssociatedObject(bar, kBarDarkTextKey) boolValue] == dark) return;
    if (gDMBarConstraintDepth > 0) { DMBarDecideNextTurn(fg, dark ? @"our black text" : @"iPadOS's own text back (our black ends)"); return; }   // (nothing written inside a bar's own constraint pass)
    id theirs = objc_getAssociatedObject(bar, kBarTheirFgKey);
    if (!theirs) theirs = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(foregroundColor)) ?: [NSNull null];   // (the bar's own until now: never ours yet)
    objc_setAssociatedObject(bar, kBarDarkTextKey, dark ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (first: the bar's restyle comes back here)
    ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(setForegroundColor:), theirs == [NSNull null] ? nil : theirs);   // (through the hook: ours, or theirs again)
    DMLog([NSString stringWithFormat:@"[barcolor] %p: %@ (background %@ at %.2f)", bar, dark ? @"text and icons black on our light background"
           : objc_getAssociatedObject(bar, kBarWindowInkKey) ? @"the full-screen window's text again" : @"the bar's own text colour again", DMBarColorText(gBgColor), gBgOpacity]);
    [fg setNeedsLayout];   // (our items and the battery's number take the bar's new colour at its next layout)
    __weak UIView *weakFg = fg;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *f = weakFg; if (!f) return;
        [f setNeedsLayout];   // (the bar may restyle its items after this run loop: once more)
        UIView *container = DMLeadingContainer(f), *time = container ? DMFirstStringView(container) : nil;
        UIColor *drawn = [time isKindOfClass:[UILabel class]] ? DMLabelDrawnColor((UILabel *)time) : nil;
        DMLog([NSString stringWithFormat:@"[barcolor] %p: the time is drawn in %@", f.superview, drawn ? DMBarColorText(drawn) : @"(no time label)"]);
    });
}
// background: our bar's background follows too (not on the Lock Screen's layout, which never drew one), and the bar's text on it. The bar's black
// text is ours only while our light background shows on it (the Lock Screen's layout too: a copy that keeps our background keeps it, one without
// none; a window card's strip held hidden shows none, DMSMStripHidden: a restyle of it brought our black back). Our black text no longer wanted
// is ended first: c is our black while it is in force, and the background is decided from iPadOS's own colour (a light colour changed to a
// dark one put the light grey under white text, then faded to the dark colour: 1.8.7.5 round 1). Ending it restyles the bar, whose time label
// brings iPadOS's colour back here; this call goes on with the bar's colour as it is then. The screen's own bar over a full-screen window takes
// that window's text first, the same way (DMBarWindowText: in place of iPadOS's, so before our items and the background are given the bar's
// colour).
MSBD_MENU_BAR_SHARED void DMApplyBarItemColor(UIView *fg, UIColor *c, BOOL background) {
    if (!fg || !c) return;
    UIView *bgView = objc_getAssociatedObject(fg, kBackgroundKey), *strip = nil;
    UIColor *under = DMBarWindowTextUnder(fg, &strip);
    BOOL dark = DMBackgroundWanted() && (background ? fg.superview && fg.bounds.size.width >= 300.0 : bgView && !bgView.hidden) && !DMSMStripHidden(fg) && DMBarTextDarkFor(fg, under);
    BOOL again = DMBarWindowText(fg, under, strip);
    if (!dark && DMBarDarkTextOn(fg)) { DMBarDarkText(fg, NO); again = YES; }
    if (again) {
        UIView *container = DMLeadingContainer(fg), *time = container ? DMFirstStringView(container) : nil;
        c = DMBarItemColor(fg, time) ?: c;
    }
    const void *labels[] = { kLogoKey, kAppLabelKey, kFileLabelKey, kEditLabelKey, kViewLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey, kDateProxyKey, DM_AM_LABELS };
    const void *icons[] = { kSpotIconKey, kWiFiIconKey, kVPNIconKey, kMuteIconKey, kSSHIconKey, kCCIconKey, kStripPrevIconKey, kStripNextIconKey, kPill16KBIconKey, kPill16MicIconKey };
    for (size_t i = 0; i < sizeof labels / sizeof labels[0]; i++) {
        UILabel *l = objc_getAssociatedObject(fg, labels[i]);
        if ([l isKindOfClass:[UILabel class]] && ![l.textColor isEqual:c]) l.textColor = c;
    }
    for (size_t i = 0; i < sizeof icons / sizeof icons[0]; i++) {
        UIView *v = objc_getAssociatedObject(fg, icons[i]);
        if ([v isKindOfClass:[UIView class]] && ![v.tintColor isEqual:c]) v.tintColor = c;
    }
    {   // (our own headphones icon, as our other icons: AirPodsMenu.h, 1.8.8.2)
        UIView *v = objc_getAssociatedObject(fg, kAirPodsIconKey);
        if ([v isKindOfClass:[UIView class]] && ![v.tintColor isEqual:c]) v.tintColor = c;
        UILabel *ml = objc_getAssociatedObject(fg, kMemMenuTextKey);
        if ([ml isKindOfClass:[UILabel class]] && ![ml.textColor isEqual:c]) ml.textColor = c;
    }
    BOOL shown = background ? DMApplyBackground(fg, c) : bgView && !bgView.hidden;
    if (fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0) gStatusTextColor = c;   // (the bar on screen: the keyboard pill's colour, DMPlaceKeyboardPillIn)
    DMBarDarkText(fg, shown && dark);   // (last: a change restyles the bar, whose time label brings it back here in its new colour)
}

// ---- Today View clock string helper ----
MSBD_MENU_BAR_SHARED NSString *DMTimeString(void) {
    static NSDateFormatter *formatter = nil;
    static NSString *format = nil;
    // (perf: working the format out from the template is the slow part; it is done again only when the seconds setting changes or the region /
    // 12-24 hour setting does -- 1.3.3, audit L-8: that took up to a minute before -- and once a minute as a backstop)
    static NSString *want = nil; static BOOL wantSeconds = NO; static CFTimeInterval wantAt = -100; static unsigned wantGen = 0;
    if (!want || wantSeconds != gShowSeconds || wantGen != gDMLocaleGen || CACurrentMediaTime() - wantAt > 60.0) {
        if (wantGen != gDMLocaleGen) formatter = nil;   // (another time zone too)
        wantGen = gDMLocaleGen;
        want = [NSDateFormatter dateFormatFromTemplate:(gShowSeconds ? @"jmmss" : @"jmm") options:0 locale:[NSLocale autoupdatingCurrentLocale]];
        wantSeconds = gShowSeconds; wantAt = CACurrentMediaTime();
    }
    if (!formatter || ![want isEqualToString:format]) {
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale autoupdatingCurrentLocale];
        formatter.dateFormat = want;
        format = want;
    }
    return [formatter stringFromDate:[NSDate date]];
}


// Same font, but with fixed-width (tabular) digits so the seconds ticking over never changes the
// clock's width (the status bar's font has proportional digits, which made the date jitter).
MSBD_MENU_BAR_SHARED UIFont *DMTabularFont(UIFont *base) {
    UIFontDescriptor *d = [base.fontDescriptor fontDescriptorByAddingAttributes:@{
        UIFontDescriptorFeatureSettingsAttribute: @[ @{
            UIFontFeatureTypeIdentifierKey: @6,        // kNumberSpacingType
            UIFontFeatureSelectorIdentifierKey: @0,    // kMonospacedNumbersSelector
        } ],
    }];
    return [UIFont fontWithDescriptor:d size:base.pointSize];
}

MSBD_MENU_BAR_SHARED BOOL gApplyingClockTransform = NO;   // true while our own code writes a clock label's transform

// Moves a label sideways so its left edge lands on targetLeft (fg coordinates). Centre and
// bounds ignore transforms, so they give the label's laid-out position however it is shifted.
MSBD_MENU_BAR_SHARED void DMShiftLabel(UIView *fg, UIView *label, CGFloat targetLeft) {
    if (!label) return;
    CGPoint c = [label.superview convertPoint:label.center toView:fg];
    CGFloat tx = targetLeft - (c.x - label.bounds.size.width / 2.0);
    objc_setAssociatedObject(label, kClockShiftKey, @(tx), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gApplyingClockTransform = YES;
    label.transform = CGAffineTransformMakeTranslation(tx, 0);
    gApplyingClockTransform = NO;
}

MSBD_MENU_BAR_SHARED BOOL DMLabelShown(UIView *v) { return v && !v.hidden && v.alpha > 0.01 && v.bounds.size.width > 0; }

// Is this string view the clock's date label (the second string in the leading region)?
MSBD_MENU_BAR_SHARED BOOL DMIsDateLabel(UIView *v) {
    UIView *container = v.superview;
    UIView *fg = container.superview;
    if (!fg || !objc_getAssociatedObject(fg, kLogoKey)) return NO;
    return v == DMDateStringView(container);
}

// Is this string view the clock's time label in one of our status bar copies?
// ---- the time on the Lock Screen / Cover Sheet ----
// There the stock status bar drops its whole time-and-date group (the big clock shows the time), which left the date we draw with an empty space
// beside it. The time is then drawn by us in the same place, font and colour as it was, updated every second (2026-09-24).
MSBD_MENU_BAR_SHARED const void *kTimeProxyKey = &kTimeProxyKey, *kTimeSlotKey = &kTimeSlotKey, *kTimeSlotFontKey = &kTimeSlotFontKey;
static NSHashTable<UILabel *> *gTimeProxies;
MSBD_MENU_BAR_SHARED NSString *DMTimeString(void);
MSBD_MENU_BAR_SHARED void DMShowTimeProxy(UIView *fg, BOOL show) {
    UILabel *tp = objc_getAssociatedObject(fg, kTimeProxyKey);
    NSValue *slot = objc_getAssociatedObject(fg, kTimeSlotKey);
    UILabel *dateProxy = objc_getAssociatedObject(fg, kDateProxyKey);
    if (!show || !slot || !dateProxy || dateProxy.hidden) { tp.hidden = YES; return; }
    if (!tp) {
        tp = [UILabel new];
        tp.userInteractionEnabled = NO;
        tp.textAlignment = NSTextAlignmentRight;
        [fg addSubview:tp];
        objc_setAssociatedObject(fg, kTimeProxyKey, tp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gTimeProxies) {
            gTimeProxies = [NSHashTable weakObjectsHashTable];
            NSTimer *t = [NSTimer timerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
                NSString *now = DMTimeString();
                for (UILabel *l in gTimeProxies.allObjects) {
                    if (l.hidden) continue;
                    if (![l.text isEqualToString:now]) l.text = now;
                    UILabel *dp = l.superview ? objc_getAssociatedObject(l.superview, kDateProxyKey) : nil;   // (two bars: only the one drawing the clock)
                    if (dp && l.alpha != dp.alpha) l.alpha = dp.alpha;
                }
            }];
            [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
        }
        [gTimeProxies addObject:tp];
    }
    CGRect r = slot.CGRectValue;
    tp.font = objc_getAssociatedObject(fg, kTimeSlotFontKey) ?: dateProxy.font;
    tp.textColor = dateProxy.textColor;
    tp.alpha = dateProxy.alpha;
    tp.text = DMTimeString();
    { UIView *cb = objc_getAssociatedObject(fg, kClockButtonKey); tp.isAccessibilityElement = !cb || cb.hidden; }   // (the clock button reads the time while it is there)
    CGFloat w = MAX(r.size.width, ceil([tp sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].width));
    tp.frame = CGRectMake(CGRectGetMaxX(r) - w, r.origin.y, w, r.size.height);
    tp.hidden = NO;
    [fg bringSubviewToFront:tp];
}
MSBD_MENU_BAR_SHARED CGRect DMImageInkRect(UIImage *img) __attribute__((noinline));   // (M05: kept out of line, as before the move: a crash in it stays the mute icon's)
MSBD_MENU_BAR_SHARED CGRect DMImageInkRect(UIImage *img) {   // (in points: the part of the picture that is drawn, alpha above 40 of 255 as in the fan's own edges)
    CGFloat sc = img.scale > 0 ? img.scale : 2.0;
    size_t w = (size_t)ceil(img.size.width * sc), h = (size_t)ceil(img.size.height * sc);
    if (!w || !h || w > 4096 || h > 4096) return CGRectNull;
    uint8_t *buf = calloc(w * h, 4);
    if (!buf) return CGRectNull;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(buf, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!c) { free(buf); return CGRectNull; }
    UIGraphicsPushContext(c);
    CGContextTranslateCTM(c, 0, h); CGContextScaleCTM(c, sc, -sc);   // (UIKit's coordinates, at the picture's scale)
    [img drawAtPoint:CGPointZero];
    UIGraphicsPopContext();
    size_t minx = w, miny = h, maxx = 0, maxy = 0;
    for (size_t y = 0; y < h; y++) for (size_t x = 0; x < w; x++)
        if (buf[(y * w + x) * 4 + 3] > 40) { if (x < minx) minx = x; if (x > maxx) maxx = x; if (y < miny) miny = y; if (y > maxy) maxy = y; }
    CGContextRelease(c); free(buf);
    if (maxx < minx) return CGRectNull;
    return CGRectMake(minx / sc, miny / sc, (maxx - minx + 1) / sc, (maxy - miny + 1) / sc);
}
// The colour the status icons are drawn in, for a status bar copy that has no time label to take it from (the Lock Screen's). nil while none of
// them shows (DMBarItemColor then takes the colour last seen on screen). (Before, 1.8.7.6 FULLBAR round 1: that colour came from here, so the
// screen's own bar asking a full-screen window's strip still being built for its text took its own last colour back as the window's.)
static UIColor *DMTrailingIconColor(UIView *trailing) {
    NSMutableArray *pending = [NSMutableArray arrayWithObject:trailing];
    while (pending.count) {
        UIView *v = pending.firstObject; [pending removeObjectAtIndex:0];
        if (v != trailing && !v.hidden && v.alpha > 0.05) {
            if ([v isKindOfClass:[UILabel class]]) return DMLabelDrawnColor((UILabel *)v);   // (as drawn: DMLabelDrawnColor)
            if ([v isKindOfClass:[UIImageView class]] && ((UIImageView *)v).image.renderingMode != UIImageRenderingModeAlwaysOriginal) return v.tintColor;
        }
        [pending addObjectsFromArray:v.subviews];
    }
    return nil;
}

// iPadOS 18 name (18.2 SpringBoard): -setRingerMuted:withFeedback:reason:clientType:. Installed only where it exists (DMRinger18Init).
%group Ringer18
%hook SBRingerControl
- (void)setRingerMuted:(BOOL)muted withFeedback:(BOOL)feedback reason:(id)reason clientType:(unsigned int)clientType {   // (I on 17.5.1 and 18.5: v36@0:8B16B20@24I32)
    %orig;
    if (!gRingerControl) gRingerControl = self;
    if (gShowMuteIcon) DMRingerChanged(muted, @"set");
}
%end
%end
static void DMRinger18Init(void) {
    static BOOL done = NO; if (done) return; done = YES;
    if ([objc_getClass("SBRingerControl") instancesRespondToSelector:NSSelectorFromString(@"setRingerMuted:withFeedback:reason:clientType:")]) %init(Ringer18);
}

// ---- the time on the Lock Screen / Cover Sheet (continued) ----
// On the Lock Screen and the Cover Sheet the stock status bar drops its whole time-and-date group (the big clock over the wallpaper shows them).
// Requirement: that is fine, but no empty slot may be left where they were -- our date is hidden too, and the status icons (with the Spotlight icon at
// their right) close up to the right edge, with the same spacing as elsewhere. Going back (unlocking) the icons slide back left as the clock returns.
// (The earlier time stand-in, DMShowTimeProxy, is no longer shown: it needed the time's place seen before in the same status bar copy, and the
// Lock Screen's copy had never had one, so on the M1 it never appeared.)
// Not locked, a bar can be without the time for as long as it stands (no window engine: Split View's second half, a Slide Over window). The layout
// that places the titles (-dm_layoutLogoBody) needs the time, so there they stayed where the app's bar had them when it last had it, at another
// width, and lay over iPadOS's dots and status icons. The first title that reaches into the dots' zone (DMDotsNotchFor), or closer than a title gap
// to the icons (iconsLead: where they start, ours with them; none: CGFLOAT_MAX), goes with every title after it, as titles without room go from
// the end. They are looked at again at each such layout and are back where there is room; the layout with the clock places every title anew.
MSBD_MENU_BAR_SHARED const void *kTitlesOffKey = &kTitlesOffKey;   // (the titles and their buttons taken away here)
static void DMTitlesKeepClear(UIView *fg, BOOL rtl, CGFloat iconsLead, CGFloat k) {
    NSArray<UIView *> *off = objc_getAssociatedObject(fg, kTitlesOffKey);
    objc_setAssociatedObject(fg, kTitlesOffKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMBarLockedNow()) return;   // (every title is hidden there, DMHideAppBarItemsOf)
    for (UIView *v in off) v.hidden = NO;
    const void *labels[] = { kAppLabelKey, kFileLabelKey, kEditLabelKey, kViewLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey, kStripPrevIconKey, kStripNextIconKey, DM_AM_LABELS };
    const void *buttons[] = { kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kStripPrevButtonKey, kStripNextButtonKey, DM_AM_BUTTONS };
    const void *pills[] = { kAppPillKey, kFilePillKey, kEditPillKey, kViewPillKey, kGoPillKey, kWinPillKey, kDispPillKey, kAudioPillKey, NULL, NULL, DM_AM_PILLS };
    const size_t n = sizeof labels / sizeof labels[0];
    MSBDNotch z = DMDotsNotchFor(fg, rtl, k);
    double end = iconsLead < CGFLOAT_MAX ? iconsLead - kTitleGap * k : fg.bounds.size.width, from = DBL_MAX;
    for (size_t i = 0; i < n; i++) {
        UIView *l = objc_getAssociatedObject(fg, labels[i]);
        if (!l || l.hidden) continue;
        CGRect r = DMBarRect(fg, rtl, l.frame);
        double lead = r.origin.x + 0.5, w = r.size.width - 1.0;   // (half a point each side: the titles stand on whole pixels)
        if (lead + w > end || MSBDNotchSkip(&z, lead, w) != lead) from = MIN(from, r.origin.x);
    }
    if (from == DBL_MAX) return;   // (all clear)
    NSMutableArray<UIView *> *gone = [NSMutableArray array];
    for (size_t i = 0; i < n; i++) {
        UIView *l = objc_getAssociatedObject(fg, labels[i]), *b = objc_getAssociatedObject(fg, buttons[i]);
        if (!l || l.hidden || DMBarRect(fg, rtl, l.frame).origin.x < from - 0.5) continue;
        l.hidden = YES; [gone addObject:l];
        if (b) { b.hidden = YES; [gone addObject:b]; }
        if (pills[i]) ((UIView *)objc_getAssociatedObject(fg, pills[i])).hidden = YES;
    }
    objc_setAssociatedObject(fg, kTitlesOffKey, gone, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[titles] %p has no time: %lu of its titles have no room from %.0f on (icons from %.0f, %d dots, width %.0f)", fg, (unsigned long)gone.count / 2, from, iconsLead < CGFLOAT_MAX ? iconsLead : -1.0, z.n, fg.bounds.size.width]);
}
// Returns whether it laid the copy out (a copy with no status icons region is left alone). (x in leading coordinates, DMBarRTL: in a right-to-left
// language the icons close up to the left edge, ours on their right.)
MSBD_MENU_BAR_SHARED BOOL DMLayoutWithoutClock(UIView *fg) {
    DMShowTimeProxy(fg, NO);
    ((UIView *)objc_getAssociatedObject(fg, kDateProxyKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kClockButtonKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kMemMenuIconKey)).hidden = YES;   // (the Memory Monitor's item: it stood at its old place over the icons that close up, 652)
    ((UIView *)objc_getAssociatedObject(fg, kMemMenuButtonKey)).hidden = YES;
    UIView *trailing = DMTrailingContainer(fg);
    BOOL rtl = DMBarRTL(fg);
    // (a bar of ours that is not locked: Split View's second half, a Slide Over window)
    BOOL anew = objc_getAssociatedObject(fg, kLogoKey) != nil && !DMBarLockedNow() && ![objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue];
    if (!trailing) {   // (a Slide Over window has no status icons: ours, from when its app was a half of Split View, stood there on their own)
        const void *own[] = { kWiFiIconKey, kWiFiButtonKey, kVPNIconKey, kVPNButtonKey, kMuteIconKey, kSSHIconKey, kSSHButtonKey };
        for (size_t i = 0; anew && i < sizeof own / sizeof own[0]; i++) ((UIView *)objc_getAssociatedObject(fg, own[i])).hidden = YES;
        DMTitlesKeepClear(fg, rtl, CGFLOAT_MAX, DMBarItemScale(fg)); return NO;
    }
    UIImageView *spotIcon = objc_getAssociatedObject(fg, kSpotIconKey);
    UIButton *spotBtn = objc_getAssociatedObject(fg, kSpotButtonKey);
    CGFloat shift = 0.0;
    // Requirement (2026-09-25): a locked iPad shows only passive icons -- the Spotlight icon goes too (a tap on it opened Spotlight over the Lock Screen),
    // and the status icons close up to the right edge in its place. It comes back (fading in) with the clock after unlocking.
    if (spotIcon && !spotIcon.hidden) { spotIcon.hidden = YES; spotBtn.hidden = YES; objc_setAssociatedObject(fg, kSpotLockHidKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    DMBattLockLayout(fg);   // (the Control Center icon goes the same way, and the battery is iOS's own there: BatteryMenu.h)
    DMAirPodsLockLayout(fg);   // (and the AirPods item is iPadOS's own there too: AirPodsMenu.h)
    DMLAHidePills(fg);      // (and the Live Activities' pills: the Lock Screen shows the activities itself -- LiveActivities.h)
    ((UIView *)objc_getAssociatedObject(fg, kPill16KBIconKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kPill16KBButtonKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kPill16MicIconKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kPill16MicButtonKey)).hidden = YES;
    UIView *prevTrail = objc_getAssociatedObject(fg, kTrailShiftKey);
    if (prevTrail && prevTrail != trailing) prevTrail.transform = CGAffineTransformIdentity;
    objc_setAssociatedObject(fg, kTrailShiftKey, trailing, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // the VPN, mute and SSH icons (ours) go just left of the status icons, as elsewhere
    __block CGFloat left = CGFLOAT_MAX;
    Protocol *item = MSBDBarItemProtocolIn(trailing);
    for (UIView *sub in trailing.subviews) {
        if (!DMStatusIconShown(sub, item)) continue;
        left = MIN(left, DMBarLead(fg, rtl, CGRectOffset([trailing convertRect:sub.frame toView:fg], -trailing.transform.tx, 0)) + shift);   // (where it is with the shift below)
    }
    // our own icons (VPN, then later SSH) keep their size and height and only move along to close up; the VPN icon sits nearest the status icons
    // (Menu Bar Size, 1.7.3: the gaps x our items' scale on this bar, as in the full layout)
    CGFloat k = DMBarItemScale(fg);
    void (^closeUp)(const void *, const void *) = ^(const void *iconKey, const void *btnKey) {
        UIView *icon = objc_getAssociatedObject(fg, iconKey), *btn = objc_getAssociatedObject(fg, btnKey);
        if (left == CGFLOAT_MAX || !icon || icon.hidden) return;
        CGRect f = DMBarRect(fg, rtl, icon.frame); left -= 8.0 * k + f.size.width; f.origin.x = left; icon.frame = DMBarRect(fg, rtl, f);
        CGRect b = DMBarRect(fg, rtl, btn.frame); b.origin.x = left - 6.0 * k; btn.frame = DMBarRect(fg, rtl, b);
    };
    // (anew: the bar was laid out with the clock before, as Split View's first half, which has no status icons: Wi-Fi, VPN and SSH had no place there and were hidden, and closing up only moves what shows. After the halves changed
    //  places they stayed away, iPadOS's own Wi-Fi item too -- it is left out of our bars. They are placed anew here, or hidden without a place.
    //  In a narrow half they reach iPadOS's dots: one that would lie there is left out, MSBDNotchTakesIcon)
    MSBDNotch dots = { 0 };
    if (anew) dots = DMDotsNotchFor(fg, rtl, k);
    CGFloat iconMidY = [trailing convertPoint:CGPointMake(0, CGRectGetMidY(trailing.bounds)) toView:fg].y;
    void (^place)(const void *, const void *, BOOL) = ^(const void *iconKey, const void *btnKey, BOOL wanted) {
        UIImageView *icon = objc_getAssociatedObject(fg, iconKey); UIView *btn = objc_getAssociatedObject(fg, btnKey);
        CGFloat ik = iconKey == kVPNIconKey ? k : 1.0;   // (iPadOS's own badge picture is drawn x k; the SSH symbol is made in the bar's size)
        CGFloat w = ceil(icon.image.size.width * ik), h = ceil(icon.image.size.height * ik);
        BOOL show = wanted && left < CGFLOAT_MAX && icon.image && !MSBDNotchTakesIcon(&dots, left - 8.0 * k - w, w, kTitleGap * k, 1);
        icon.hidden = btn.hidden = !show;
        if (!show) return;
        left -= 8.0 * k + w;
        icon.frame = DMBarSnapRect(fg, rtl, CGRectMake(left, iconMidY - h / 2.0, w, h));
        btn.frame = DMBarRect(fg, rtl, CGRectMake(left - 6.0 * k, 0, w + 12.0 * k, DMBarCopyHeight(fg)));
        [fg bringSubviewToFront:icon]; [fg bringSubviewToFront:btn];
    };
    if (anew) {
        CGFloat was = left;
        left = DMWiFiLayoutIcon(fg, left, iconMidY, k);
        UIView *wifi = objc_getAssociatedObject(fg, kWiFiIconKey);   // (made in there the first time: read before, it was none, and lay over the dots)
        if (left < was && MSBDNotchTakesIcon(&dots, left, wifi.frame.size.width, kTitleGap * k, 1)) { wifi.hidden = YES; ((UIView *)objc_getAssociatedObject(fg, kWiFiButtonKey)).hidden = YES; left = was; }
    } else { DMWiFiRefreshIcon(fg); closeUp(kWiFiIconKey, kWiFiButtonKey); }   // (the Wi-Fi icon nearest the status icons, as elsewhere)
    if (anew) place(kVPNIconKey, kVPNButtonKey, gVPNActive); else closeUp(kVPNIconKey, kVPNButtonKey);
    {   // the mute icon (ours) after the VPN icon, as elsewhere (DMMuteIconWanted)
        DMReadRingerState();
        UIImageView *muteIcon = DMMuteIcon(fg, k);
        CGFloat w = ceil(muteIcon.image.size.width), h = ceil(muteIcon.image.size.height);
        BOOL show = DMMuteIconWanted() && left < CGFLOAT_MAX && muteIcon.image && !MSBDNotchTakesIcon(&dots, left - 8.0 * k - w, w, kTitleGap * k, 0);
        muteIcon.hidden = !show;
        if (show) {
            left -= 8.0 * k + w;
            CGFloat midY = [trailing convertPoint:CGPointMake(0, CGRectGetMidY(trailing.bounds)) toView:fg].y;
            muteIcon.frame = DMBarRect(fg, rtl, CGRectMake(left, MSBD_BAR_TOP(fg, midY - h / 2.0), w, h));
            [fg bringSubviewToFront:muteIcon];
        }
    }
    if (anew) place(kSSHIconKey, kSSHButtonKey, gSSHActive); else closeUp(kSSHIconKey, kSSHButtonKey);
    DMTitlesKeepClear(fg, rtl, left, k);
    DMApplyBarItemColor(fg, DMBarItemColor(fg, nil), NO);   // (the icons that show here, in the status icons' colour: no time label on this copy)
    if (fabs(DMBarShiftOf(rtl, trailing.transform) - shift) < 0.5) return YES;
    BOOL onScreen = fg.window && !fg.window.hidden;
    void (^apply)(void) = ^{ trailing.transform = DMBarShift(rtl, shift); };
    if (onScreen) [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:apply completion:nil]; else apply();
    return YES;
}
// iPadOS 17+ (SystemStatusUI): a copy that is not ours yet is laid out in this run loop's layout pass (before the frame is drawn) when its labels arrive or
// change -- iOS fills a copy's leading region without a layout pass of the foreground view there (DMRelayoutUnattachedBars). 15/16: DMClockBackNow.
MSBD_MENU_BAR_SHARED UIView *DMLeadingContainer(UIView *fg);
MSBD_MENU_BAR_SHARED UIView *DMFirstStringView(UIView *container);
MSBD_MENU_BAR_SHARED int gDMBarLayoutDepth = 0;   // (a status bar copy's layout pass is running, iOS's part or ours: DMAttachIfFilledNow)
static const void *kAttachNextTurnKey = &kAttachNextTurnKey;   // (a copy's layout asked for at the next turn of the run loop: DMAttachIfFilledNow)
static const void *kHoldGaveUpKey = &kHoldGaveUpKey;      // (the safety release let this copy go: never held again, see DMHoldSafetyCheck)
MSBD_MENU_BAR_SHARED __unsafe_unretained UIView *gDMBarLayingOut = nil;   // (the copy that pass is for: identity only, never messaged)
static int gDMBarUpdateDepth = 0;   // (STUIStatusBar is placing its region items -- inside iOS's own constraint / layout pass: SBAttach17Regions)
static BOOL DMBarLayingOut(UIView *fg) { return gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut; }   // (that copy's own layout pass is running)
MSBD_MENU_BAR_SHARED void DMHoldStatusBarCopy(UIView *fg);
MSBD_MENU_BAR_SHARED const void *kBarClosedUpKey = &kBarClosedUpKey;   // @YES: the copy's last layout had no clock, the icons closed up (DMLayoutWithoutClock); the full layout ends it
static void DMClosedUpClockBack(UIView *fg);
static void DMAttachIfFilledNow(UIView *fg, const char *why, BOOL now) {
    DM_FEATURE_MARK("statusbar-attach-17");
    if (!DMSBUseSTUI() || !fg || !fg.window || ![fg isKindOfClass:DMSBClass("_UIStatusBarForegroundView")]) return;
    if (objc_getAssociatedObject(fg, kLogoKey)) { DMClosedUpClockBack(fg); return; }   // (ours: laid out without its clock, and the clock is back)
    // (the copy whose own layout pass is running is left to that pass -- our own views added by it arrive here too: answering them with another
    //  layout recursed until the stack ran out, two SpringBoard crashes with debug twin 1.4.5-9, 24 Oct 03:23)
    if (gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut) return;
    // (Control Center's hidden duplicate on 18 is never ours, DMBarCopyIsCCDuplicate: asked to lay out again and held here, it was released by that
    //  layout, its items were asked again (DMStockVPNRecheck) and came back here -- a loop of ~150 rounds a second for as long as Control Center
    //  was up: SpringBoard 47 % and backboardd 38 % of a core with Control Center open and untouched, A12Z 18.5, 1.7.8~t02)
    if (DMBarCopyIsCCDuplicate(fg)) return;
    // (only once the leading region has its time: what our layout attaches to. The Lock Screen's copy has no clock and its labels change many times a
    //  second there -- each change asked for a whole layout pass before this test)
    UIView *c = DMLeadingContainer(fg);
    if (!c || !DMFirstStringView(c)) return;
    [fg setNeedsLayout];
    // (the main bar's copy -- the one on screen -- is laid out right now when its labels arrive outside any layout pass: they can arrive in a pass whose
    //  layout has already run, and the next frame showed iOS's own time for one or two frames at an unlock (17.5.1 stock-frame watch). Inside a pass,
    //  or while the bar is still placing its items (a half-filled region), setNeedsLayout only: that pass lays it out before the frame is drawn.)
    BOOL sync = now && gDMBarLayoutDepth == 0 && gDMBarUpdateDepth == 0 && DMSBIsBarWindowName(NSStringFromClass([fg.window class]));
    if (sync) [fg layoutIfNeeded];
    // (otherwise the copy is held -- invisible -- until that layout makes it ours: the Lock Screen's copy, laid out the locked way and so shown, gets its
    //  time at the unlock inside iOS's own pass, and showed it stock for one frame before our layout came; 17.5.1 stock-frame watch)
    else {
        if (!objc_getAssociatedObject(fg, kLogoKey)) DMHoldStatusBarCopy(fg);
        // The pass may not lay it out after all: at an unlock on 18.5 the labels come inside SystemStatusUI's own constraints pass
        // (-[STUIStatusBar updateConstraints] places the region items, after the layout of the copy has run), where UIKit drops the setNeedsLayout and
        // a -layoutIfNeeded does nothing -- the copy stayed held, an empty bar, until an unrelated layout 0.25-0.3 s later (1.7.2 item 7, frame
        // bursts on the A12Z). The main bar's copy is laid out at the next turn of the run loop, once that pass is over (a few ms later). One per copy.
        if (DMSBIsBarWindowName(NSStringFromClass([fg.window class])) && !objc_getAssociatedObject(fg, kAttachNextTurnKey) && !objc_getAssociatedObject(fg, kHoldGaveUpKey)) {
            objc_setAssociatedObject(fg, kAttachNextTurnKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIView *weakFg = fg;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIView *f = weakFg; if (!f) return;
                objc_setAssociatedObject(f, kAttachNextTurnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (!f.window || objc_getAssociatedObject(f, kLogoKey)) return;
                DMBarItemsAskBeforeOurs(f);
                [f setNeedsLayout]; [f layoutIfNeeded];
                if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[attach] copy %p laid out at the next turn: %@", f, objc_getAssociatedObject(f, kLogoKey) ? @"ours now" : @"still not ours"]);
            });
        }
    }
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[attach] copy %p not ours: laid out again (%s)%@", fg, why, objc_getAssociatedObject(fg, kLogoKey) ? @", ours now" : @""]);
}
MSBD_MENU_BAR_SHARED void DMAttachIfFilled(UIView *fg, const char *why) { DMAttachIfFilledNow(fg, why, NO); }
MSBD_MENU_BAR_SHARED BOOL DMIsTimeLabel(UIView *v) {
    UIView *container = v.superview;
    UIView *fg = container.superview;
    if (!fg || !objc_getAssociatedObject(fg, kLogoKey)) return NO;
    return v == DMFirstStringView(container) && container == DMLeadingContainer(fg);
}

// ---- no flash of the stock status bar ----
// A status bar copy is kept invisible from the moment it enters a window until our layout has been applied to it, so the stock bar never
// shows (after a respring the copy could otherwise sit there for seconds until a retry found it). A safety release makes sure a copy
// our layout cannot handle is never left invisible.
static void DMHoldSafetyCheck(UIView *fg, int checks);
// The items the locked look takes away and the unlocked look brings back. When a copy on screen goes from the locked look to the unlocked one (an
// unlock, Notification Center pushed up), those that come back fade in together, once (0.25 s, with the status icons' slide); before 1.7.1 they
// came in one frame, the Spotlight icon alone faded (item 11).
MSBD_MENU_BAR_SHARED const void *kBarLookLockedKey = &kBarLookLockedKey;   // @YES: the copy's last layout gave it the locked look (kept: the watcher's K-5 record is cleared to ask)
static NSArray<NSValue *> *DMBarFadeBackKeys(void) {
    static NSArray *keys; static dispatch_once_t once;
    dispatch_once(&once, ^{ keys = @[[NSValue valueWithPointer:kLightsKey], [NSValue valueWithPointer:kAppLabelKey], [NSValue valueWithPointer:kFileLabelKey], [NSValue valueWithPointer:kEditLabelKey],
        [NSValue valueWithPointer:kViewLabelKey], [NSValue valueWithPointer:kGoLabelKey], [NSValue valueWithPointer:kWinLabelKey], [NSValue valueWithPointer:kDispLabelKey], [NSValue valueWithPointer:kAudioLabelKey],
        [NSValue valueWithPointer:kDateProxyKey], [NSValue valueWithPointer:kSpotIconKey], [NSValue valueWithPointer:kCCIconKey],
        [NSValue valueWithPointer:&gAMLabelKeys[0]], [NSValue valueWithPointer:&gAMLabelKeys[1]], [NSValue valueWithPointer:&gAMLabelKeys[2]],
        [NSValue valueWithPointer:&gAMLabelKeys[3]], [NSValue valueWithPointer:&gAMLabelKeys[4]], [NSValue valueWithPointer:&gAMLabelKeys[5]],
        [NSValue valueWithPointer:&gAMLabelKeys[6]], [NSValue valueWithPointer:kStripPrevIconKey], [NSValue valueWithPointer:kStripNextIconKey]]; });
    return keys;
}
MSBD_MENU_BAR_SHARED NSSet<NSValue *> *DMBarShownItems(UIView *fg) {   // (which of those show now)
    NSMutableSet *s = [NSMutableSet set];
    for (NSValue *k in DMBarFadeBackKeys()) { UIView *v = objc_getAssociatedObject(fg, k.pointerValue); if (v && !v.hidden) [s addObject:k]; }
    return s;
}
MSBD_MENU_BAR_SHARED void DMBarFadeBack(UIView *fg, NSSet<NSValue *> *shownBefore, UIView *timeLabel, BOOL clockBack) {
    if (!fg.window || fg.window.hidden || DMEffectiveAlpha(fg) < 0.05) return;
#if DEBUG
    if (DMTestFlag("/tmp/msb-nofadeback")) return;   // (debug: as before, for the before/after test)
#endif
    NSMutableArray<UIView *> *back = [NSMutableArray array];
    if (clockBack && timeLabel && !timeLabel.hidden && timeLabel.alpha > 0.01) { [timeLabel.layer removeAnimationForKey:@"opacity"]; timeLabel.alpha = 0.0; [back addObject:timeLabel]; }   // (iOS's time, back with our date)
    for (NSValue *k in DMBarFadeBackKeys()) {
        UIView *v = objc_getAssociatedObject(fg, k.pointerValue);
        if (v && !v.hidden && ![shownBefore containsObject:k]) { [v.layer removeAnimationForKey:@"opacity"]; v.alpha = 0.0; [back addObject:v]; }
    }
    if (!back.count) return;
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{ for (UIView *v in back) v.alpha = 1.0; } completion:nil];
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[lock] %p: the unlocked look's %lu items fade in together", fg, (unsigned long)back.count]);
}
// While a copy is held, the opacity iOS asks for is remembered and given back on release, so the hold only delays iOS's choice and never overrides
// it (1.3.3: with plain Stage Manager and Windowing off, iPadOS hides SpringBoard's bar while a window fills the screen and the app's own bar in the
// window becomes the top bar; a release that always set 1.0 could show a bar iOS had hidden, or keep one invisible).
MSBD_MENU_BAR_SHARED BOOL gDMHoldOwnAlpha = NO;   // (our own setAlpha: of the hold itself -- not iOS's wish)
// iPadOS 17+: SpringBoard keeps spare bar copies in a hidden reuse pool window (SBStatusBarReusePool) and hands one to SBStatusBarWindow at an unlock.
// A pooled copy is never filled, so it was held, given up as "still empty after 30 s" and then, reused at the next unlock, shown stock until our
// layout came (one frame in the stock-frame watch, 17.5.1). A copy in a hidden window is not held (nothing of it shows); it is held when it comes
// into a visible window. 15/16: as before.
static BOOL DMBarCopyPooled(UIView *fg) {
    if (!DMSBUseSTUI()) return NO;
    UIWindow *w = fg.window;
    return w && (w.hidden || [NSStringFromClass([w class]) rangeOfString:@"ReusePool"].location != NSNotFound);
}
MSBD_MENU_BAR_SHARED void DMHoldStatusBarCopy(UIView *fg) {
    if (objc_getAssociatedObject(fg, kLogoKey) || objc_getAssociatedObject(fg, kHoldKey) || objc_getAssociatedObject(fg, kHoldGaveUpKey)) return;   // already ours, already held, or given up on
    if (DMBarCopyPooled(fg)) return;   // (17+: a spare copy in the hidden reuse pool -- held once it comes into a visible window)
    if (DMBarCopyIsCCDuplicate(fg)) return;   // (Control Center's hidden duplicate, 18: never ours, nothing to hold -- DMAttachIfFilledNow)
    // (iOS's choice when the hold starts -- unless the copy is a Stage Manager window card's, whose opacity is ours: setAlpha: below; then iOS's
    //  last word is not known and 1.0 is kept, as before)
    BOOL oursNow = DMSMEngine() && [NSStringFromClass([fg.window class]) isEqualToString:@"SBMainSwitcherWindow"] && !DMSMInFullScreenCard(fg);
    objc_setAssociatedObject(fg, kHoldWantAlphaKey, @(oursNow ? 1.0 : fg.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(fg, kHoldKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gDMHoldOwnAlpha = YES; fg.alpha = 0.0; gDMHoldOwnAlpha = NO;
    DMHoldSafetyCheck(fg, 0);
}
// iOS has filled this copy with its text items (the time, the date, the battery percentage), whichever region they are in and whatever our layout
// makes of them. (Not our own clock lookup: before 1.3.3 the check used the same lookup that had failed -- with a right-to-left language it found
// no clock and kept each new copy invisible for 30 s.) With Battery Percentage in Icon on, the battery percentage is our number inside the icon:
// iPadOS's is left out of a copy being set up, and for a copy without its time it was the one text item (BatteryMenu.h DMBattInsideNumberIn).
static BOOL DMCopyHasStockText(UIView *fg) {
    Class stringView = DMSBClass("_UIStatusBarStringView");
    for (UIView *region in fg.subviews) {
        if (![NSStringFromClass([region class]) isEqualToString:@"UIView"]) continue;
        for (UIView *s in region.subviews) if ([s isKindOfClass:stringView] && s.bounds.size.width > 0.5) return YES;
    }
    return DMBattInsideNumberIn(fg);
}
// An empty copy (SpringBoard fills the real bar seconds after launch) has nothing to flash, so it is simply kept hidden. Only when the
// stock items exist but our layout still cannot attach (or after a long time) is the copy released, so it can never stay invisible; such a copy
// is then left to iOS for good (each app opening or closing moves a copy to another window: holding it again there hid the bar each time).
static void DMHoldSafetyCheck(UIView *fg, int checks) {
    __weak UIView *weakFg = fg;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *v = weakFg;
        if (!v || ![objc_getAssociatedObject(v, kHoldKey) boolValue]) return;
        if (DMBarCopyPooled(v)) { DMReleaseStatusBarCopy(v); return; }   // (17+: gone back to the hidden pool -- released, not given up: held again when it comes back)
        BOOL hasItems = DMCopyHasStockText(v);
        if ((hasItems && checks >= 1) || checks >= 30) {
            // (one more layout pass first: its last one may have come before the lock state could be read -- iPadOS 17 starts on the Lock Screen,
            //  where a copy has no clock by design; laid out now the Lock Screen's way, it is released as ours, not given up as stock. Or none came since it was held: on 15.6.1
            //  SpringBoard's own open from the Cover Sheet moves a copy with its items into the App Switcher's window and UIKit lays it out no more, so the first full-screen app after a
            //  respring, opened from the Lock Screen, had the stock bar over it until something else laid it out; code review 1.8.1, finding 1's Lock Screen row)
            [v setNeedsLayout]; [v layoutIfNeeded];
            if (![objc_getAssociatedObject(v, kHoldKey) boolValue]) { DMLog(@"[hold] a status bar copy laid out at its safety check: ours, released"); return; }
            DMLog([NSString stringWithFormat:@"[hold] safety release: a status bar copy was not attached (%@); left to iOS from now on (in %@ under %@, %@)", hasItems ? @"its items exist but the layout would not attach" : @"still empty after 30 s", NSStringFromClass([v.window class]), NSStringFromClass([v.superview.superview class]), NSStringFromCGRect([v convertRect:v.bounds toView:nil])]);
            DMSBDiagStep(@"z-hold-gave-up");
            objc_setAssociatedObject(v, kHoldGaveUpKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMReleaseStatusBarCopy(v);
            DMBattInsideLeftToIOS(v);   // (Battery Percentage in Icon: not ours now -- the number in the icon follows iPadOS's, BatteryMenu.h)
        } else DMHoldSafetyCheck(v, checks + 1);
    });
}
// iOS's items in a copy (its Wi-Fi item while the Wi-Fi Menu is on, the VPN badge, the activity spinner and pill) say whether they show only when
// they are asked: at iOS's own data updates (only the items whose data changed) and when we ask again (DMStockVPNRecheck). Their answer follows
// whether the copy is ours (kLogoKey) or being set up (kHoldKey), so they are asked again whenever that changes, whoever laid the copy out: at the
// end of a hold (DMReleaseStatusBarCopy), and when a copy with no hold becomes ours (-dm_layoutLogoBody, newlyOurs). Before 1.8.7.7 only a hold's
// end asked (and, since 1.8.1.1, a copy the safety release gave up on): a copy made ours with no hold kept iOS's Wi-Fi icon beside ours until
// iOS's next Wi-Fi update -- after a respring onto the Lock Screen, the unlock's clock layout came from DMEnsureLogo's look, with no hold, on 15/16
// (GitHub issue #14, 16.3.1; since 1.8.7.4's start-up watcher stops at the Lock Screen's layout, every quick unlock). One ask per copy at a time,
// after this layout pass; one that found no bar above the copy or no data yet is owed, and made at the copy's next layout (-dm_layoutLogo).
MSBD_MENU_BAR_SHARED const void *kItemsAskKey = &kItemsAskKey;   // @1: an ask is on its way; @2: owed (the last one found no bar or no data)
MSBD_MENU_BAR_SHARED void DMBarItemsAskAgain(UIView *fg) {
    if ([objc_getAssociatedObject(fg, kItemsAskKey) intValue] == 1) return;
    objc_setAssociatedObject(fg, kItemsAskKey, @1, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakFg = fg;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *f = weakFg; if (!f) return;
        BOOL wasOurs = objc_getAssociatedObject(f, kLogoKey) != nil;
        BOOL asked = DMStockVPNRecheck(f);
        objc_setAssociatedObject(f, kItemsAskKey, asked ? nil : @2, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // (this very update made the copy ours, after its items had answered: it placed the time label, whose layout is synchronous (DMClockBackNow,
        //  DMAttachIfFilledNow), and that layout's own ask was dropped while this one was on its way: iOS's Wi-Fi icon stayed beside ours. Asked once
        //  more; once per copy, kLogoKey is never taken off. Regressions review of WIFI2, F1)
        if (asked && !wasOurs && objc_getAssociatedObject(f, kLogoKey)) DMBarItemsAskAgain(f);
        if (!asked && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[items] copy %p: no bar or no data to ask its items with yet: asked at its next layout (in %@)", f, NSStringFromClass([f.window class])]);
    });
}
MSBD_MENU_BAR_SHARED void DMReleaseStatusBarCopy(UIView *fg) {
    if (![objc_getAssociatedObject(fg, kHoldKey) boolValue]) return;
    NSNumber *want = objc_getAssociatedObject(fg, kHoldWantAlphaKey);
    objc_setAssociatedObject(fg, kHoldKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(fg, kHoldWantAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    fg.alpha = want ? want.doubleValue : 1.0;   // (the opacity iOS last asked for while it was held)
    DMSMMainBarChanged(fg);   // (the screen's own bar released: a full-screen card's strip decides again, F1)
    if (want && want.doubleValue < 0.99) DMLog([NSString stringWithFormat:@"[hold] released at the opacity iOS asked for: %.2f (%@)", want.doubleValue, NSStringFromClass([fg.window class])]);
    // (now ours, or not ours: iOS's items are asked again, after this layout pass -- the VPN badge, the activity spinner and the background-activity
    //  pill that were already showing; a copy made during a FaceTime call kept the full capsule, logic test 1.2.3)
    DMBarItemsAskAgain(fg);
}
// iOS's items answer for a held copy as for one of ours (DMHideStockWiFi, DMHideStockVPN, DMHideStockActivity: kHoldKey), but only when asked: a
// copy held on its way to becoming ours keeps the answers it gave as not ours until then. They are asked here, before the layout that makes it
// ours places them, outside the bar's own constraint pass and the copy's layout pass (an ask inside them updates the bar there: the 1.8.7.6
// NC-pull crash's way). Until 1.8.7.8 the first ask came at the release, after that layout pass (DMBarItemsAskAgain): at the unlock after a
// respring on 15/16 the Lock Screen's copy was laid out ours and released in Core Animation's pre-commit phase (DMBarLayoutAgainBeforeDraw) with
// iOS's Wi-Fi item still in its status icons, drawn beside ours in that frame (iPad 2 16.7.7, 1.8.7.6~f04 r1 / r2a / r2c: the copy's own layout
// dumps 16-24 ms apart). Only a copy that layout makes ours (its time label there: the clock layout); one laid out without a clock stays not
// ours and keeps its items' answer. The release still asks (the same answer then). Returns whether it asked.
static BOOL gDMItemsAskingHeld = NO;   // (this ask is running: an update that places the time label lays the copy out inside it -- not asked again there)
static int gDMBarDataUpdateDepth = 0;   // (a bar's -_updateWithAggregatedData: is running, iOS's or ours: StockVPNItem. The ask is such an update: none is made
                                        //  inside one -- an update that places the time label lays the copy out inside it; its release asks. Review of 1.8.7.8's W, F1)
static BOOL DMBarItemsAskBeforeOurs(UIView *fg) {
    if (gDMBarDataUpdateDepth > 0 || gDMItemsAskingHeld || !fg.window || fg.window.hidden || objc_getAssociatedObject(fg, kLogoKey) || ![objc_getAssociatedObject(fg, kHoldKey) boolValue]) return NO;
    if (gDMBarLayoutDepth > 0 || gDMBarConstraintDepth > 0 || gDMBarUpdateDepth > 0 || fg.bounds.size.width < 300.0) return NO;
    UIView *c = DMLeadingContainer(fg);
    if (!c || !DMFirstStringView(c)) return NO;
#if DEBUG
    if (DMTestFlag("/tmp/msb-noheldask")) return NO;   // (debug: asked only at the release, as before -- for the before/after rows)
#endif
    __block BOOL asked = NO;
    gDMItemsAskingHeld = YES;
    // (with no animation: the copy is invisible now, and an item fading out would still be fading when the release shows it in this frame)
    // (then the bar itself is marked and laid out, also with no animation: iPadOS takes its Wi-Fi item out at the ask, but places the rest of the
    //  trailing region only at the bar's next layout. Our layout right after the ask still found the airplane icon at its old place and put our
    //  icons 18 pt left, until the bar's layout 3-27 ms later: one frame on screen in 1 of 6 iPad 2 respring unlocks (1.8.7.8~h01 D1). An update
    //  with no animation only asks for the bar's constraint pass (17 decompile), and -layoutIfNeeded on a bar not marked runs nothing; a layout of
    //  the copy runs that pass first, but the region's items take their places in the region's own layout, after the copy's (Mac Catalyst probe,
    //  the review of W2). Marked, the bar's layout runs the pass and places the region. The copy is marked again: one marked already was laid out
    //  inside the bar's layout, before its region; each call site lays it out right after, in this turn. Never inside the bar's own constraint
    //  pass: the guards above, as for the ask)
    @try {
        [UIView performWithoutAnimation:^{
            asked = DMStockVPNRecheck(fg);
            if (asked) { UIView *bar = fg.superview; [bar setNeedsLayout]; [bar layoutIfNeeded]; [fg setNeedsLayout]; }
        }];
    } @finally { gDMItemsAskingHeld = NO; }
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[items] copy %p: iOS's items asked while held, before the layout that makes it ours%@ (in %@)", fg, asked ? @"" : @": no bar or no data yet (its release asks)", NSStringFromClass([fg.window class])]);
    return asked;
}

// iOS's own VPN badge sits inside the status icons group, which opens Control Center. In our bars (every copy the Mac look lays out) it is left
// out, and our VPN icon is its own item next to the group instead. The stock item is asked whether its badge may show; for our copies
// the answer is no, so the group closes up with no gap. A copy becomes ours at its first layout (kHoldKey at once, kLogoKey after): the items are
// asked again then (DMBarItemsAskAgain). Control Center's own status bar and the stock-bar mode keep iOS's badge. Kill switch /tmp/msb-stockvpn.
static BOOL DMHideStockVPN(id item) {
    UIView *fg = DMCall(DMCall(item, @"statusBar"), @"foregroundView");
    if (![fg isKindOfClass:[UIView class]] || DMTestFlag("/tmp/msb-stockvpn")) return NO;
    // (only while our own VPN icon is there to replace it: a VPN we do not see -- an IKEv2 / L2TP one from Settings or a profile, another app's
    // personal VPN -- keeps iOS's badge, the only sign of it; DMRefreshVPNState asks again when our icon comes)
    if (!gVPNActive) return NO;
    return objc_getAssociatedObject(fg, kLogoKey) || [objc_getAssociatedObject(fg, kHoldKey) boolValue];
}
// iOS's activity spinner (network / sync activity) in OUR menu bar (the background-activity pill below is made compact instead): a Mac menu bar has none, and
// coming and going between Control Center and the
// mute icon it pushed the icons beside it back and forth (iPad 2, 1 Oct). Kept off only on a bar that is ours (dressed, or being set up), like the
// VPN badge above; Apple's own bar (Stock style, Lock Screen) keeps it.
static BOOL DMHideStockActivity(id item) {
    UIView *fg = DMCall(DMCall(item, @"statusBar"), @"foregroundView");
    if (![fg isKindOfClass:[UIView class]] || DMTestFlag("/tmp/msb-stockactivity")) return NO;
    return objc_getAssociatedObject(fg, kLogoKey) || [objc_getAssociatedObject(fg, kHoldKey) boolValue];
}
static CGFloat DMStockPillScale(id item) {   // (Menu Bar Size, 1.7.3: the pill's room x our items' scale on its bar -- its icon is iOS's, x the icon scale)
    UIView *fg = DMCall(DMCall(item, @"statusBar"), @"foregroundView");
    return [fg isKindOfClass:[UIView class]] ? DMBarItemScale(fg) : 1.0;
}
// iOS's own Wi-Fi item, while the Wi-Fi Menu switch is on: left out of our bars the same way (our Wi-Fi icon replaces it; Control Center's own
// bar and the stock-bar mode keep it). _UIStatusBarWifiItem does not answer -canEnableDisplayItem:fromData: itself (its superclass does), so the
// method is added to it, calling the superclass's own. Kill switch /tmp/msb-stockwifi.
static BOOL DMHideStockWiFi(id item) {
    if (!gWiFiMenuOn) return NO;
    UIView *fg = DMCall(DMCall(item, @"statusBar"), @"foregroundView");
    if (![fg isKindOfClass:[UIView class]] || DMTestFlag("/tmp/msb-stockwifi")) return NO;
    return objc_getAssociatedObject(fg, kLogoKey) || [objc_getAssociatedObject(fg, kHoldKey) boolValue];
}
static BOOL DMWiFiItemCanEnable(id self, SEL _cmd, id displayItem, id data) {
    if (DMHideStockWiFi(self)) return NO;
    Class sup = class_getSuperclass(DMSBClass("_UIStatusBarWifiItem"));
    BOOL (*orig)(id, SEL, id, id) = (BOOL (*)(id, SEL, id, id))class_getMethodImplementation(sup, _cmd);
    return orig ? orig(self, _cmd, displayItem, data) : YES;
}
static void DMStockWiFiInit(void) {
    if (!DMWiFiOSOK()) return;   // (the Wi-Fi menu is for iPadOS 15/16 and 17, WiFiMenu.h; on 17 the item is STUIStatusBarWifiItem, DMSBClass)
    Class c = DMSBClass("_UIStatusBarWifiItem");
    SEL sel = @selector(canEnableDisplayItem:fromData:);
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) { DMLog(@"[wifi] iOS's Wi-Fi item not found: the Wi-Fi Menu stays off"); return; }
    Method own = NULL; unsigned n = 0; Method *ms = class_copyMethodList(c, &n);
    for (unsigned i = 0; i < n; i++) if (method_getName(ms[i]) == sel) own = ms[i];
    free(ms);
    if (own) { DMLog(@"[wifi] iOS's Wi-Fi item answers canEnableDisplayItem itself here: left alone, the Wi-Fi Menu stays off"); return; }   // (not this iPadOS's shape)
    class_addMethod(c, sel, (IMP)DMWiFiItemCanEnable, method_getTypeEncoding(m));
    gSBItemHooks |= 16;
}
static void DMStockPillIconFollowsBar(id item, id displayItem);
static void DMStockPillsFollowBar(id bar) {   // (an activity icon made before the copy was ours: its colour, as DMStockPillIconFollowsBar has it)
    Class pill = DMSBClass("_UIStatusBarPillBackgroundActivityItem");
    NSDictionary *regions = pill ? DMCall(bar, @"regions") : nil;
    if ([regions isKindOfClass:[NSDictionary class]]) for (id r in regions.allValues) {
        id list = DMCall(r, @"displayItems");
        if ([list conformsToProtocol:@protocol(NSFastEnumeration)]) for (id di in list) {
            id item = DMCall(di, @"item");
            if ([item isKindOfClass:pill]) DMStockPillIconFollowsBar(item, di);
        }
    }
}
static BOOL DMStockVPNRecheck(UIView *fg) {   // (a copy that has just become ours: its items are asked again -- VPN badge, spinner, activity pill, Wi-Fi.
    id bar = fg.superview;                     //  NO: nothing was asked, no bar above the copy or no data yet -- DMBarItemsAskAgain asks again later)
    while (bar && ![bar isKindOfClass:DMSBClass("_UIStatusBar")]) bar = [bar superview];
    SEL upd = NSSelectorFromString(@"_updateWithAggregatedData:");
    id data = DMCall(bar, @"currentAggregatedData");
    if (!data || ![bar respondsToSelector:upd]) return NO;
    DMStockPillsFollowBar(bar);
    ((void (*)(id, SEL, id))objc_msgSend)(bar, upd, data);
    return YES;
}
// Our icons beside the status icons (VPN, mute, SSH) are placed from where the status icons start, in our layout pass. iOS updates its icons without
// one (the Wi-Fi icon coming back seconds after a VPN connects moved the Airplane icon under our VPN badge for about a second, 28 Sep), so right
// after each of its data updates our copy is laid out again (and once more after its icon animations).
// Split View's second half: iPadOS's own bar, without a clock, where only our bell stands beside its status icons (DMLayoutWithoutClock). iPadOS places its
// icons there without a layout pass of that bar, so the bell kept its place while they moved: over the Airplane icon, or on the capsule of an activity
// that had just come, until something else laid the bar out (16.7.7, 24 Dec; the same before). Such a bar is never held or asked again by our
// layout, so its layout brings no data update of its own. Not on the Lock Screen. Kill switch /tmp/msb-halfbell-old.
static BOOL DMBarHalfWithoutClock(UIView *fg) {
    return objc_getAssociatedObject(fg, kBarClosedUpKey) && objc_getAssociatedObject(fg, kHoldGaveUpKey) && !DMBarLockedNow() && !DMTestFlag("/tmp/msb-halfbell-old");
}
static void DMStatusIconsUpdated(id bar) {
#if DEBUG
    gDMIconsUpdatedCalls++;   // (podmenu_probe: iPadOS's data updates of a bar)
    DMAPFakeBarRecheck((UIView *)bar);   // (the made-up Bluetooth item put back where iPadOS replaced the bar's overlay, while sbfakebt_ is on: AirPodsMenu.h)
#endif
    // (nothing of ours beside them; the Wi-Fi icon also follows the bars from here, and the AirPods button iPadOS's item: it comes, goes and moves
    //  with the battery's percentage, 1.8.8.1)
    if (!(gVPNActive || gSSHActive || gMuteIconShown || gWiFiMenuOn || gAirPodsMenuOn)) return;
    UIView *fg = DMCall(bar, @"foregroundView");
    if (![fg isKindOfClass:[UIView class]] || !(objc_getAssociatedObject(fg, kLogoKey) || DMBarHalfWithoutClock(fg))) return;
#if DEBUG
    gDMIconsUpdatedLayouts++;   // (... and the layouts of ours they asked)
#endif
    [fg setNeedsLayout];
    __weak UIView *weakFg = fg;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakFg setNeedsLayout]; });
}
// Anyone else's respring (Control Center respring buttons such as CCToggles', Settings, other tweaks, our Settings pages) reaches SpringBoard as a
// restart request to SBRestartManager (SBSRelaunchAction from another process ends there too). While a respring could hang (VPNRespring.h) the
// request is held and the same warning shown; Respring Anyway lets it through. sbreload (Sileo, our own Apple menu) sends an SBSRelaunchAction too
// and comes here ("requester: anon<sbreload>", iPad 2, logic test 1.0.10); our own respring has asked already (gOwnRespringAt) and passes.
// Resprings that kill SpringBoard directly (killall) never come here. Kill switch /tmp/msb-norestartgate.
static BOOL gRestartGateOpen = NO;
MSBD_INTERNAL void MSBDCoreBeforeOthersRestart(void);   // (StatusBar.x)
%group VPNRestartGate
%hook SBRestartManager
- (void)restartWithTransitionRequest:(id)request {
    BOOL ours = gOwnRespringAt > 0 && CACurrentMediaTime() - gOwnRespringAt < 10.0;
    if (gRestartGateOpen || ours || DMTestFlag("/tmp/msb-norestartgate") || !DMRespringNeedsVPNWarning()) {
        DMLog([NSString stringWithFormat:@"[restart] request goes ahead%@: %@", ours ? @" (our own respring)" : @"", [[request description] substringToIndex:MIN((NSUInteger)240, [request description].length)]]);
        gRestartGateOpen = NO; gOwnRespringAt = 0;
        if (!ours && [NSThread isMainThread]) MSBDCoreBeforeOthersRestart();   // (what is typed and what is copied, before SpringBoard goes)
        %orig;
        return;
    }
    DMLog([NSString stringWithFormat:@"[vpnwarn] a restart request held (%@)", [[request description] substringToIndex:MIN((NSUInteger)160, [request description].length)]]);
    id held = request;
    dispatch_async(dispatch_get_main_queue(), ^{
        // (straight on, not asked for anew: another tweak's hook in front of ours saw one restart twice, and one that takes only the first did nothing, 703)
        DMRespringWarnThen(^{
            DMLog(@"[vpnwarn] the restart goes ahead, as answered");
            gRestartGateOpen = NO; gOwnRespringAt = 0;
            MSBDCoreBeforeOthersRestart();
            %orig(held);
        });
    });
}
%end
%end
%group StockVPNItem
%hook _UIStatusBar
- (void)_updateWithAggregatedData:(id)data {
    gDMBarDataUpdateDepth++;   // (counted: no held copy's ask inside it, DMBarItemsAskBeforeOurs. Never left raised)
    @try {
        %orig;
    } @finally {
        gDMBarDataUpdateDepth--;
    }
    DMStatusIconsUpdated(self);
}
%end
%hook _UIStatusBarIndicatorVPNItem
- (BOOL)canEnableDisplayItem:(id)displayItem fromData:(id)data {
    if (DMHideStockVPN(self)) return NO;
    return %orig;
}
%end
%end
%group StockActivityItem
%hook _UIStatusBarActivityItem
- (BOOL)canEnableDisplayItem:(id)displayItem fromData:(id)data {
    if (DMHideStockActivity(self)) return NO;
    return %orig;
}
%end
%end
// The background-activity pill (an app's capsule -- a FaceTime call, screen sharing, Handoff) between Control Center and the mute icon: in our
// menu bar its 44 pt coloured capsule left a lot of room around a small icon (iPad 2, 1 Oct). The owner likes the icon itself, so iOS's own icon
// stays and only the capsule goes: the pill is made just as wide as its icon, with no colour behind it -- like a Mac's menu bar icon for a call.
// (1.9.5.2, 569: a faint capsule still came and went behind the icon, every 2.2 s, pointer or not. iPadOS lets the pill's background pulse for some
//  activities, or puts a visual effect there, each asked apart from the colour: neither for ours. And the icon is white whatever the bar's colour,
//  made for its coloured capsule; without one it was hardly seen on a light bar: it takes the bar's colour, as the icons beside it.)
static void DMStockPillIconFollowsBar(id item, id displayItem) {   // (the item's own white goes: the bar's icon colour then holds for it too)
    id own = DMHideStockActivity(item) ? DMCall(displayItem, @"overriddenStyleAttributes") : nil;
    if ([own respondsToSelector:@selector(setImageTintColor:)]) ((void (*)(id, SEL, id))objc_msgSend)(own, @selector(setImageTintColor:), nil);
}
%group StockPillItem
%hook _UIStatusBarPillBackgroundActivityItem
- (id)createDisplayItemForIdentifier:(id)identifier {
    id made = %orig;
    DMStockPillIconFollowsBar(self, made);
    return made;
}
- (BOOL)_shouldPulseForActivityType:(long long)type traitCollection:(id)traits {
    if (DMHideStockActivity(self)) return NO;
    return %orig;
}
- (id)_visualEffectForActivityType:(long long)type traitCollection:(id)traits {
    if (DMHideStockActivity(self)) return nil;
    return %orig;
}
- (CGSize)pillSize {
    CGSize s = %orig;
    if (DMHideStockActivity(self)) { CGFloat k = DMStockPillScale(self); return CGSizeMake(MIN(s.width, 20.0 * k), MIN(s.height > 0 ? s.height : 16.0 * k, 16.0 * k)); }
    return s;
}
- (id)_backgroundColorForActivityType:(long long)type {
    if (DMHideStockActivity(self)) return [UIColor clearColor];
    return %orig;
}
%end
%end
%group StockPillItem17
%hook _UIStatusBarPillBackgroundActivityItem
- (id)createDisplayItemForIdentifier:(id)identifier {
    id made = %orig;
    DMStockPillIconFollowsBar(self, made);
    return made;
}
- (BOOL)_shouldPulseBackgroundForActivityWithIdentifier:(id)identifier traitCollection:(id)traits {
    if (DMHideStockActivity(self)) return NO;
    return %orig;
}
- (id)_visualEffectForActivityWithIdentifier:(id)identifier traitCollection:(id)traits {
    if (DMHideStockActivity(self)) return nil;
    return %orig;
}
- (CGSize)pillSize {
    CGSize s = %orig;
    if (DMHideStockActivity(self)) { CGFloat k = DMStockPillScale(self); return CGSizeMake(MIN(s.width, 20.0 * k), MIN(s.height > 0 ? s.height : 16.0 * k, 16.0 * k)); }
    return s;
}
- (id)_backgroundColorForActivityWithIdentifier:(id)identifier {
    if (DMHideStockActivity(self)) return [UIColor clearColor];
    return %orig;
}
%end
%end
// The pointer's light on iPadOS's own items of our bar (its activity icon, the group of its status icons). With the Mac pointer nothing in our bar
// lights under the arrow, our own icons neither (DMButtonPointerEffects); iPadOS's activity icon still did: a faint capsule behind it while the
// arrow was on it (KT, 18.5, 24 Dec). iPadOS's bar answers as our buttons do then: no style of its own, the pointer stays as it is. With
// iPadOS's round pointer its light stays, as on our buttons. What a press does is not asked here. Kill switch /tmp/msb-barlight.
%group BarPointerLight
%hook _UIStatusBar
- (id)pointerInteraction:(id)interaction styleForRegion:(id)region {
    if (!DMButtonPointerEffects() && !DMTestFlag("/tmp/msb-barlight")) {
        UIView *fg = DMCall(self, @"foregroundView");
        if ([fg isKindOfClass:[UIView class]] && (objc_getAssociatedObject(fg, kLogoKey) || [objc_getAssociatedObject(fg, kHoldKey) boolValue])) return nil;
    }
    return %orig;
}
%end
%end
static void DMStockVPNInit(void) {
    Class lit = DMSBClass("_UIStatusBar");
    if ([lit instancesRespondToSelector:@selector(pointerInteraction:styleForRegion:)]) { %init(BarPointerLight, _UIStatusBar = lit); }
    if ([objc_getClass("SBRestartManager") instancesRespondToSelector:@selector(restartWithTransitionRequest:)]) { %init(VPNRestartGate); DMLog(@"[vpnwarn] restart requests are checked (VPN + Aerial 5.0)"); }
    Class c = DMSBClass("_UIStatusBarIndicatorVPNItem");
    if (c && [c instancesRespondToSelector:@selector(canEnableDisplayItem:fromData:)] && [DMSBClass("_UIStatusBar") instancesRespondToSelector:NSSelectorFromString(@"_updateWithAggregatedData:")]) { %init(StockVPNItem, _UIStatusBar = DMSBClass("_UIStatusBar"), _UIStatusBarIndicatorVPNItem = c); gSBItemHooks |= 1; DMLog(@"[vpn] iOS's own VPN badge left out of our status bars"); }
    else DMLog(@"[vpn] iOS's VPN item not found: its badge stays in the status icons");
    Class act = DMSBClass("_UIStatusBarActivityItem");
    if (act && [act instancesRespondToSelector:@selector(canEnableDisplayItem:fromData:)]) { %init(StockActivityItem, _UIStatusBarActivityItem = act); gSBItemHooks |= 2; }
    else DMLog(@"[activity] iOS's activity item not found: its spinner stays in the status icons");
    Class pill = DMSBClass("_UIStatusBarPillBackgroundActivityItem");
    if (pill && [pill instancesRespondToSelector:@selector(pillSize)] && [pill instancesRespondToSelector:NSSelectorFromString(@"_backgroundColorForActivityType:")]) { %init(StockPillItem, _UIStatusBarPillBackgroundActivityItem = pill); gSBItemHooks |= 4; }
    else if (DMSBUseSTUI() && pill && [pill instancesRespondToSelector:@selector(pillSize)] && [pill instancesRespondToSelector:NSSelectorFromString(@"_backgroundColorForActivityWithIdentifier:")]) { %init(StockPillItem17, _UIStatusBarPillBackgroundActivityItem = pill); gSBItemHooks |= 8; }   // (17+: the colour is asked per activity identifier)
    else DMLog(@"[activity] iOS's background activity pill item not found: it stays in the status icons");
}
// A light Status Bar Background's dark text (DMBarDarkText): every write of the bar's foreground colour, iPadOS's and ours, goes through here.
// And the bar's own constraint pass is counted (gDMBarConstraintDepth): no colour of ours is written inside it (1.8.7.6). Never left raised.
%group BarForeground
%hook _UIStatusBar
- (void)setForegroundColor:(UIColor *)color {
    %orig(DMBarForegroundFor((UIView *)self, color));
}
- (void)updateConstraints {
    gDMBarConstraintDepth++;
    @try {
        %orig;
    } @finally {
        gDMBarConstraintDepth--;
    }
}
%end
%end
static void DMBarForegroundInit(void) {
    Class bar = DMSBClass("_UIStatusBar");
    Method set = bar ? class_getInstanceMethod(bar, @selector(setForegroundColor:)) : NULL, get = bar ? class_getInstanceMethod(bar, @selector(foregroundColor)) : NULL;
    Method uc = bar ? class_getInstanceMethod(bar, @selector(updateConstraints)) : NULL;   // (the pass our writes wait out: without it, no dark text)
    const char *se = set ? method_getTypeEncoding(set) : NULL, *ge = get ? method_getTypeEncoding(get) : NULL, *ue = uc ? method_getTypeEncoding(uc) : NULL;
    if (se && ge && ue && !strcmp(se, "v24@0:8@16") && !strcmp(ge, "@16@0:8") && !strcmp(ue, "v16@0:8")) {
        gBarDarkInk = [UIColor colorWithRed:0 green:0 blue:0 alpha:1];
        %init(BarForeground, _UIStatusBar = bar);
        gBarFgHooked = YES;
    } else DMLog([NSString stringWithFormat:@"[barcolor] %@ has no foreground colour as read (%s / %s, its constraint pass %s): a light Status Bar Background keeps iPadOS's text colour",
                  bar ? NSStringFromClass(bar) : @"(no status bar class)", se ?: "-", ge ?: "-", ue ?: "-"]);
}
// ==== END SECTION: MenuStrip.h ====
%group CoverSheetLeaving
%hook SBCoverSheetPresentationManager
- (void)coverSheetSlidingViewController:(id)vc prepareForDismissalTransitionForReversingTransition:(BOOL)reversing forUserGesture:(BOOL)gesture {
    %orig;
    MSBDIdleWakeAll();
    DMBarCoverLeaving();
}
%end
%end
// (the pull's two moments, DMCoverSheetCoversBarOf: hooked where both of SpringBoard's calls are there with the expected types, on 15-18)
static void (*o_CSPullBegan)(id, SEL, id);
static void DMCSPullBegan(id self, SEL _cmd, id vc) {
    o_CSPullBegan(self, _cmd, vc);
    MSBDIdleWakeAll();
    if (DMLockUp(DMSBManager("SBLockScreenManager"))) return;   // (locked: the bar has its locked look anyway)
    gDMCSPullPending = YES; gDMCSPullAt = CACurrentMediaTime();
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[lock] a Notification Center pull began: the bar keeps its look until it commits");
}
static void (*o_CSPullCommit)(id, SEL, id, BOOL);
static void DMCSPullCommit(id self, SEL _cmd, id vc, BOOL presented) {
    o_CSPullCommit(self, _cmd, vc, presented);
    MSBDIdleWakeAll();
    if (!gDMCSPullPending) return;
    gDMCSPullPending = NO;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[lock] the pull commits to %@", presented ? @"Notification Center: the bar's locked look now" : @"going back: the bar was never changed"]);
    if (presented) { DMHideAppBarItemsNow(); DMRelayoutUnattachedBars(@"Notification Center pulled down"); }
}
static void DMCoverSheetPullInit(void) {
    Class c = objc_getClass("SBCoverSheetPresentationManager");
    SEL began = NSSelectorFromString(@"coverSheetSlidingViewControllerUserPresentGestureBegan:"), commit = NSSelectorFromString(@"coverSheetSlidingViewController:committingToEndPresented:");
    Method mb = c ? class_getInstanceMethod(c, began) : NULL, mc = c ? class_getInstanceMethod(c, commit) : NULL;
    if (!mb || !mc || strcmp(method_getTypeEncoding(mb), "v24@0:8@16") || strcmp(method_getTypeEncoding(mc), "v28@0:8@16B24")) {
        DMLog([NSString stringWithFormat:@"[lock] Notification Center's pull: %s / %s (the bar's look follows the Cover Sheet as before)", mb ? method_getTypeEncoding(mb) : "not there", mc ? method_getTypeEncoding(mc) : "not there"]);
        return;
    }
    MSHookMessageEx(c, began, (IMP)DMCSPullBegan, (IMP *)&o_CSPullBegan);
    MSHookMessageEx(c, commit, (IMP)DMCSPullCommit, (IMP *)&o_CSPullCommit);
    DMLog(@"[lock] Notification Center's pull is watched: the bar keeps its look until the pull commits");
}
static void DMCoverSheetLeavingInit(void) {
    static BOOL done; if (done) return; done = YES;
    Class c = objc_getClass("SBCoverSheetPresentationManager");
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@"coverSheetSlidingViewController:prepareForDismissalTransitionForReversingTransition:forUserGesture:")) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (enc && !strcmp(enc, "v32@0:8@16B24B28") && !DMTestFlag("/tmp/msb-nocoverleave")) { %init(CoverSheetLeaving); DMLog(@"[lock] the Cover Sheet's dismissal start is watched: the bar's unlocked look at once"); }
    else DMLog([NSString stringWithFormat:@"[lock] the Cover Sheet's dismissal start: %s (the watcher alone)", enc ?: "not there"]);
}

// iPadOS 17+ (SystemStatusUI): the leading region gets its time and date at an unlock without a layout pass of the foreground view (15/16 the same:
// DMClockBackNow), so a copy that was not ours yet stayed stock until something else laid it out (17.5.1). When a string view arrives in a copy that is not ours,
// or the bar has placed its region items, that copy is laid out in this run loop's layout pass (setNeedsLayout: before the frame is drawn).
%group SBAttach17
%hook _UIStatusBarStringView
- (void)didMoveToSuperview {
    %orig;
    DMAttachIfFilledNow(((UIView *)self).superview.superview, "a label arrived", YES);
}
- (void)didMoveToWindow {   // (the region's container comes back as a whole at an unlock: its labels arrive in the window, their superview unchanged)
    %orig;
    if (((UIView *)self).window) DMAttachIfFilledNow(((UIView *)self).superview.superview, "a label came into the window", YES);
}
%end
%hook _UIStatusBarForegroundView
- (void)didAddSubview:(UIView *)v {
    %orig;
    DMAttachIfFilledNow((UIView *)self, "a region was added", YES);
}
%end
%end
%group SBAttach17Regions
%hook _UIStatusBar
- (void)_updateRegionItems {
    gDMBarUpdateDepth++;
    @try {
        %orig;
    } @finally {
        gDMBarUpdateDepth--;
    }
    UIView *fg = DMCall(self, @"foregroundView");
    if ([fg isKindOfClass:[UIView class]]) DMAttachIfFilled(fg, "the bar placed its region items");
}
%end
%end
// 15/16 (UIKit's bar): at an unlock the leading region gets its time label back without a layout pass of the foreground view too, after the
// Cover Sheet's slide. A copy of ours still in the locked look (no clock, the status icons closed up to the trailing end -- only the full layout ends
// it, kBarLookLockedKey) showed iOS's time drawn over those icons until a later relayout: 0.1-0.25 s, iPad 2 16.7.7 (1.7.0 the same, frame bursts
// 30 Oct). Such a copy is laid out when its time label arrives while the bar is not locked: the full layout ends the locked look in that frame.
// The same for the screen's own copy that is not ours yet but was laid out by us without a clock (kBarClosedUpKey): the Lock Screen's after a
// respring, which only the clock layout makes ours. Nothing laid it out at the unlock on 15/16 but DMEnsureLogo's look, once a second and with no
// hold (iOS's Wi-Fi item stayed beside ours), and after its last look, ~42 s, nothing: iPadOS's stock bar over the Home Screen (GitHub issue #14,
// 16.3.1, 1.8.7.4-1.8.7.6). Held first, as the 17+ attach holds it (DMAttachIfFilledNow): invisible until that layout, which makes it ours, ends.
// ...and laid out once more when this frame's layout pass is over, still before the frame is drawn (Core Animation's pre-commit phase): the label
// that just arrived is placed by its region only in that pass, and our items take their line from it (timeCentre). Laid out at its arrival alone,
// the titles, the date and our icons stood 3 pt low -- the label's place from before the lock -- until the next layout of the copy, 150-220 ms
// (iPad 2 16.7.7 frame bursts; the label itself was in place in the first frame: 1.7.3 item 10).
static void DMBarLayoutAgainBeforeDraw(UIView *fg) {
    static const void *kAgainKey = &kAgainKey;
    static int returnsBool = -1;   // (+[CATransaction addCommitHandler:forPhase:]: -1 not looked at, 0 not there, 1 returns a BOOL, 2 returns nothing)
    SEL add = NSSelectorFromString(@"addCommitHandler:forPhase:");
    if (returnsBool < 0) {
        Method m = class_getClassMethod([CATransaction class], add);
        const char *e = m ? method_getTypeEncoding(m) : NULL;
        char block[8] = "", phase[8] = "";
        if (m && method_getNumberOfArguments(m) == 4) { method_getArgumentType(m, 2, block, sizeof block); method_getArgumentType(m, 3, phase, sizeof phase); }
        returnsBool = strcmp(block, "@?") || !strchr("IiQqLl", phase[0]) || !phase[0] || phase[1] ? 0 : (e[0] == 'B' ? 1 : (e[0] == 'v' ? 2 : 0));
        if (!returnsBool) DMLog([NSString stringWithFormat:@"[lock] Core Animation's commit handlers: %s, not as expected: the bar is laid out once at an unlock", e ?: "not there"]);
    }
    if (!returnsBool || objc_getAssociatedObject(fg, kAgainKey)) return;   // (once per frame)
    objc_setAssociatedObject(fg, kAgainKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakFG = fg;
    void (^again)(void) = [^{
        UIView *f = weakFG; if (!f) return;
        DMBarItemsAskBeforeOurs(f);   // (before its mark goes: an update that places the time label asks for this layout once more, kAgainKey)
        objc_setAssociatedObject(f, kAgainKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!f.window || f.window.hidden) return;
        [f setNeedsLayout];
        [f layoutIfNeeded];
    } copy];
    if (returnsBool == 2) ((void (*)(id, SEL, id, unsigned long))objc_msgSend)([CATransaction class], add, again, 1ul);   // (kCATransactionPhasePreCommit:
    else if (!((BOOL (*)(id, SEL, id, unsigned long))objc_msgSend)([CATransaction class], add, again, 1ul))                //  after the layout pass, before the commit)
        objc_setAssociatedObject(fg, kAgainKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (that phase is over for this frame: not taken)
}
// A copy of ours laid out without a clock while unlocked (closed up, not the locked look) gets its layout again here too, as on 17+ (DMClosedUpClockBack):
// a Notification Center pull let go. The Cover Sheet takes the time label as the pull begins, the pull's going back lays the copy out without it
// (DMBarCoverLeaving), and the label comes back after the slide. Until 1.8.7.6 only the locked look counted here, so that copy stayed closed up -- the
// status icons over iPadOS's time, no date, no Search or Control Center icon -- until the clock's next minute, unless a layout pass of the copy came
// with the label: the M1 (15.6.1) had one, the iPad 2 (16.7.7) none, 3 of 3 pulls let go (1.8.7.6~f03 pass; there since 1.7.4's pull rule).
static void DMClockBackLayout(UIView *fg);
static void DMClockBackNow(UIView *fg) {
    if (!fg || !fg.window) return;
    BOOL ours = objc_getAssociatedObject(fg, kLogoKey) != nil;
    if (ours && ![objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue]) {   // (ours, not in the locked look: closed up while unlocked, 17+'s rule)
        if ([fg isKindOfClass:DMSBClass("_UIStatusBarForegroundView")]) DMClosedUpClockBack(fg);
        return;
    }
    // (ours from here: one in the locked look; not ours yet: the screen's own copy, last laid out by us without a clock, or one the hold gave up on in any
    //  window: Split View's half without the time, which gets it when the halves are swapped and stayed iPadOS's plain bar for good, 16.6)
    if (!ours && (!objc_getAssociatedObject(fg, kBarClosedUpKey) || !(DMSBIsBarWindowName(NSStringFromClass([fg.window class])) || objc_getAssociatedObject(fg, kHoldGaveUpKey)))) return;
    if (gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut) return;   // (inside that copy's own layout pass: the pass lays it out)
    if (![fg isKindOfClass:DMSBClass("_UIStatusBarForegroundView")]) return;
    UIView *c = DMLeadingContainer(fg);
    if (!c || !DMFirstStringView(c) || DMBarLockedNow()) return;   // (the Lock Screen's copy has no time there; locked, the locked look stays)
    if (!ours) DMHoldStatusBarCopy(fg);   // (released by the layout that makes it ours: iOS's items asked then, DMBarItemsAskAgain; a given-up copy is not held, that layout asks)
    DMClockBackLayout(fg);
}
// The time label's arrivals (17+: DMAttachIfFilledNow; 15/16: DMClockBackNow, since 1.8.7.6; BarUnlock.h MSBDClosedUpBarLaidOutAgain): a copy of ours laid out
// without a clock, its time back. Debug /tmp/msb-noclosedupback: as before, for comparison.
static void DMClosedUpClockBack(UIView *fg) {
    if (!objc_getAssociatedObject(fg, kBarClosedUpKey) || (gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut)) return;
    UIView *c = DMLeadingContainer(fg);
    if (!MSBDClosedUpBarLaidOutAgain(YES, c && DMFirstStringView(c), DMBarLockedNow()) || DMTestFlag("/tmp/msb-noclosedupback")) return;
    DMClockBackLayout(fg);
}
static void DMClockBackLayout(UIView *fg) {
    [fg setNeedsLayout];
    BOOL now = gDMBarLayoutDepth == 0 && gDMBarUpdateDepth == 0 && !fg.window.hidden;   // (the bar still placing its items, 17+: a half-filled region, DMAttachIfFilledNow)
    // (still inside the bar's own -updateConstraints -- the time label placed by it, then this from the _updateRegionItems hook's DMAttachIfFilled
    //  after that call: not now either, our layout would decide the bar's colour inside the pass; at the next turn, as the colour's writers wait)
    BOOL later = now && gDMBarConstraintDepth > 0;
    if (later) DMBarDecideNextTurn(fg, @"the layout for its time label");
    else if (now) { DMBarItemsAskBeforeOurs(fg); [fg layoutIfNeeded]; }   // (outside any layout pass: now, before the frame is drawn; inside one, that pass lays it out)
    if (!DMTestFlag("/tmp/msb-noclockagain")) DMBarLayoutAgainBeforeDraw(fg);   // (debug: /tmp/msb-noclockagain = without the second layout, for comparison)
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[lock] %p: its time label is back: laid out %@ (its look without a clock ends)", fg,
                                                      later ? @"at the next turn (its bar is in its constraint pass)" : now ? @"now" : @"in this layout pass"]);
}
%group SBClockBack
%hook _UIStatusBarStringView
- (void)didMoveToSuperview {
    %orig;
    DMClockBackNow(((UIView *)self).superview.superview);
}
%end
%end
// ===== make sure the logo appears promptly after a respring ================
@interface UIWindow (DMPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end

static UIView *DMFindForegroundView(UIView *v) {
    if (DMSBIs(NSStringFromClass([v class]), "_UIStatusBarForegroundView")) return v;
    for (UIView *s in v.subviews) {
        UIView *r = DMFindForegroundView(s);
        if (r) return r;
    }
    return nil;
}

// The foreground view only lays out when something changes, which can be long
// after a respring, so go and look for it instead of waiting.
// Right after launch look for the status bar every frame (instead of every second) and lay it out the moment its stock items exist.
// Laid out = the clock layout (the logo), or the Lock Screen's layout with its status icons there (1.8.7.4, audit O2 of 1.8.7.2). The Lock Screen's
// bar has no clock (the big clock shows the time), so its copy never gets the logo there: the watcher took it for a copy still being built and laid
// it out again every frame for all of its 12 s (720 lock-path layouts at 60 Hz, 1440 at 120 Hz) after each boot or respring onto the Lock Screen,
// at SpringBoard's busiest moment. A copy laid out the Lock Screen's way (ours, kNoClockLayoutKey, and locked as it was laid out,
// kBarLaidOutLockedKey) is released as its own layout pass releases it, and the watcher stops; an empty one (iOS fills the bar after launch) is
// watched on as before. The clock layout at the unlock is not the watcher's: the unlock lays the bars out (the time label's arrival, DMClockBackNow
// on 15/16 and DMAttachIfFilledNow on 17+; DMBarCoverLeaving and DMWatchLock's DMRelayoutUnattachedBars), held, as for any unlock after the
// watcher's 12 s, and DMEnsureLogo still looks once a second until 42 s after the start. (Until 1.8.7.7 this read "iOS's own pass on 15/16": there is
// none, and DMEnsureLogo's look, with no hold, was the only layout at a 15/16 unlock -- GitHub issue #14.)
static BOOL DMStartupLockScreenDressed(UIView *fg) {
    if (!objc_getAssociatedObject(fg, kNoClockLayoutKey) || ![objc_getAssociatedObject(fg, kBarLaidOutLockedKey) boolValue]) return NO;
    UIView *trailing = DMTrailingContainer(fg);
    Protocol *item = MSBDBarItemProtocolIn(trailing);
    for (UIView *sub in trailing.subviews)   // (a status icon shown, as DMLayoutWithoutClock reads them)
        if (DMStatusIconShown(sub, item)) return YES;
    return NO;
}
@interface DMStartupWatcher : NSObject
- (void)frame:(CADisplayLink *)link;
@end
static CADisplayLink *gStartupLink = nil;
static CFTimeInterval gStartupBegan = 0.0;
@implementation DMStartupWatcher
- (void)frame:(CADisplayLink *)link {
    if (!gStartupBegan) gStartupBegan = link.timestamp;
    BOOL attached = NO, lockScreen = NO;
    for (UIWindow *w in DMAllWindows()) {
        if (!DMSBIs(NSStringFromClass([w class]), "UIStatusBarWindow")) continue;
        UIView *fg = DMFindForegroundView(w);
        if (!fg) continue;
        DMHoldStatusBarCopy(fg);
        [(_UIStatusBarForegroundView *)fg dm_layoutLogo];
        if (objc_getAssociatedObject(fg, kLogoKey)) { DMReleaseStatusBarCopy(fg); attached = YES; }
        else if (DMStartupLockScreenDressed(fg)) { DMReleaseStatusBarCopy(fg); lockScreen = YES; }
    }
    if (attached || lockScreen || link.timestamp - gStartupBegan > 12.0) {
        DMLog([NSString stringWithFormat:@"[startup] status bar %@ %.2f s after the watcher started", attached ? @"attached" : lockScreen ? @"laid out the Lock Screen's way (its clock comes at the unlock); watcher stopped" : @"NOT found; watcher stopped", link.timestamp - gStartupBegan]);
        [gStartupLink invalidate];
        gStartupLink = nil;
    }
}
@end
static void DMStartStartupWatcher(void) {
    if (gStartupLink) return;
    gStartupLink = [CADisplayLink displayLinkWithTarget:[DMStartupWatcher new] selector:@selector(frame:)];
    [gStartupLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

static void DMEnsureLogo(int attempt) {
    for (UIWindow *w in DMAllWindows()) {
        if (!DMSBIs(NSStringFromClass([w class]), "UIStatusBarWindow")) continue;
        UIView *fg = DMFindForegroundView(w);
        if (!fg) continue;
        [(_UIStatusBarForegroundView *)fg dm_layoutLogo];
        if (objc_getAssociatedObject(fg, kLogoKey)) {
            DMReleaseStatusBarCopy(fg);
            DMLog([NSString stringWithFormat:@"[ensure] logo present after %d attempt(s)", attempt + 1]);
            return;
        }
    }
    if (attempt < 40) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ DMEnsureLogo(attempt + 1); });
    }
}




// iPadOS 16 (iPad 2, 27 Sep): now and then the touch screen sends a report in the middle of a touch with the finger at exactly (0, 0) -- the
// display's native top-left corner, whatever the orientation (mask 0x803, still touching; the finger itself never went there) -- and the next
// report is the lift at the real point. UIKit takes it as a jump to the corner: the tap on a Dock icon moves off the icon and launches nothing,
// and a jump to the top edge can start the Notification Center pull. Such a report is dropped here, before anything in SpringBoard
// uses it (SpringBoard sendEvent:): only a finger that is already down, last seen away from both corner edges, reported at exactly (0, 0). A real finger that starts at an
// edge or slides to one reports its path on the way, so edge gestures are left alone.
// The first touch after each SpringBoard start (iPad 2 only; not seen on 17.5.1): its DOWN -- and at times the next report -- comes at (0, 0)
// with the "from the edge" bit (mask 0x823), the real points after it (1.7.2 final regression; 1.7.4 k01-k03 with injected touches, 4 of 4
// starts). It arrives in SpringBoard's event that way (the HID event itself). That touch is kept from SpringBoard and sent again after its lift.
#define DMTF_SLOTS 32
// (per path index; main thread only) down: a real touch in progress, at x/y. badStart: a touch whose DOWN came at (0, 0) -- its events are kept
// from SpringBoard; realX/realY: the first real point seen since; t0: when it began. lastCorner: the last report was at the corner.
static struct { BOOL down, badStart, hasReal, lastCorner; double x, y, realX, realY; CFTimeInterval t0; } gDMTFFinger[DMTF_SLOTS];
// The real points of the held-back touch (one at a time), in screen points and touch time (UITouch.timestamp: one clock, one unit -- each report
// reaches SpringBoard twice, once in pixels and once in points, the same point both times): sent again after its lift (below).
#define DMTF_PATH_MAX 96
static struct { int slot, n; NSTimeInterval down; CGPoint p[DMTF_PATH_MAX]; NSTimeInterval t[DMTF_PATH_MAX]; } gDMTFPath = { -1, 0, 0 };
static double (*gDMTFGetF)(void *, uint32_t);
static long (*gDMTFGetI)(void *, uint32_t);
static CFArrayRef (*gDMTFKids)(void *);
static uint32_t (*gDMTFType)(void *);
static CFTimeInterval gDMTFReinjectUntil = 0;   // (our own re-sent tap is never treated again)
typedef enum { DMTFPass = 0, DMTFDropMove, DMTFBadStart, DMTFBadMove, DMTFBadLift } DMTFVerdict;
static void DMTFLog(NSString *line) { if (DMTestFlag("/tmp/macstatusbar-debug")) dispatch_async(dispatch_get_main_queue(), ^{ DMLog(line); }); }
// The touch sent again for a touch whose DOWN came at (0, 0) has a path index and finger identity of its own, so it is never taken for that touch.
static const uint32_t kDMTFReplayIndex = 17;
#include "TouchReplay.h"
static void DMTFReplayAt(CGPoint p, DMTouchPhase phase) {   // (main thread) one report of the touch sent again, at p (screen points)
    uint32_t idx = gDMSysTouchIndex, ident = gDMSysTouchIdentity;
    gDMSysTouchIndex = gDMSysTouchIdentity = kDMTFReplayIndex;
    DMSysTouch(p, phase);
    gDMSysTouchIndex = idx; gDMSysTouchIdentity = ident;
}
// A held-back touch that moved (a pull from an edge, a swipe, a drag) is sent again whole once its finger has lifted: down where the finger landed
// (worked out from its first two real points: TouchReplay.h), along its real points, up where it lifted, at its own pace -- at most 0.35 s in
// all. Not while the finger is still on the glass: sent alongside it, the touch sent again was cancelled by the system at the real finger's lift
// (both are the touch screen's), and Notification Center, pulled that way, stayed down with its own dismissal no longer answering (iPad 2, 1.7.4 k02).
static void DMTFReplayPath(CGPoint lift, NSTimeInterval liftTS) {
    int n = gDMTFPath.n;
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGPoint a = n > 0 ? gDMTFPath.p[0] : lift, b = n > 1 ? gDMTFPath.p[1] : lift;
    NSTimeInterval ta = n > 0 ? gDMTFPath.t[0] : liftTS, tb = n > 1 ? gDMTFPath.t[1] : liftTS;
    MSBDTRPoint s0 = MSBDTouchReplayStart((MSBDTRPoint){ a.x, a.y }, ta, (MSBDTRPoint){ b.x, b.y }, tb, gDMTFPath.down, sc.width, sc.height);
    CGPoint p0 = CGPointMake(s0.x, s0.y);
    double span = MAX(0.001, liftTS - gDMTFPath.down), f = MIN(1.0, 0.35 / span);
    DMTFReplayAt(p0, DMTouchDown);
    for (int i = 0; i < n; i++) {
        CGPoint q = gDMTFPath.p[i];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0.008, (gDMTFPath.t[i] - gDMTFPath.down) * f) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTFReplayAt(q, DMTouchMove); });
    }
    double end = MAX(0.016, span * f);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(end * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTFReplayAt(lift, DMTouchMove); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((end + 0.016) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTFReplayAt(lift, DMTouchUp); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((end + 0.136) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMTFReplayAt(lift, DMTouchUp); });   // (a first touch can lose its lift: DMSysTouchSecondUp)
    gDMTFReinjectUntil = CACurrentMediaTime() + end + 0.3;
    DMTFLog([NSString stringWithFormat:@"[touchfix] the held-back touch is sent again: down at %@ (its first real points %@ and %@), %d points, up at %@, in %.0f ms (it took %.0f)",
        NSStringFromCGPoint(p0), NSStringFromCGPoint(a), NSStringFromCGPoint(b), n, NSStringFromCGPoint(lift), (end + 0.016) * 1000.0, span * 1000.0]);
}
static DMTFVerdict DMTouchFixClassify(void *e, int *slotOut) {
    if (!e || gDMTFType(e) != 11) return DMTFPass;
    CFArrayRef kids = gDMTFKids(e);
    DMTFVerdict verdict = DMTFPass;
    for (CFIndex i = 0; kids && i < CFArrayGetCount(kids); i++) {
        void *f = (void *)CFArrayGetValueAtIndex(kids, i);
        if (gDMTFType(f) != 11) continue;
        // Keyed by the finger's path index (what UIKit matches a UITouch by), not its identity: the bogus report can come with a NEW identity
        // for the same finger (iPad 2, 27 Sep 20:21, the first touch after a respring: finger 2 -> finger 3 at (0, 0), same index 1, and UIKit
        // moved the same touch to the corner).
        long ident = gDMTFGetI(f, 0xb0006);   // (kIOHIDEventFieldDigitizerIdentity: only logged)
        long index = gDMTFGetI(f, 0xb0005);   // (kIOHIDEventFieldDigitizerIndex)
#if DEBUG
        if (index == kDMTFReplayIndex && DMTestFlag("/tmp/macstatusbar-touchfixlog")) DMTFLog([NSString stringWithFormat:@"[touchfix] seen the replay: touch %ld x %.1f y %.1f mask 0x%lx", gDMTFGetI(f, 0xb0009), gDMTFGetF(f, 0xb0000), gDMTFGetF(f, 0xb0001), gDMTFGetI(f, 0xb0007)]);
#endif
        if (index < 0 || index == kDMTFReplayIndex) continue;   // (our own replay of a held-back touch: passed on as it is)
        int slot = (int)(index % DMTF_SLOTS);
        BOOL touching = gDMTFGetI(f, 0xb0009) != 0;   // (kIOHIDEventFieldDigitizerTouch)
        double x = gDMTFGetF(f, 0xb0000), y = gDMTFGetF(f, 0xb0001);
        BOOL corner = x == 0.0 && y == 0.0;
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-touchfixlog")) DMTFLog([NSString stringWithFormat:@"[touchfix] seen finger %ld index %ld touch %d x %.4f y %.4f mask 0x%lx children %ld", ident, index, touching, x, y, gDMTFGetI(f, 0xb0007), (long)CFArrayGetCount(kids)]);
        if (DMTestFlag("/tmp/macstatusbar-notouchfix")) { if (!touching) gDMTFFinger[slot].down = NO; else if (!corner) { gDMTFFinger[slot].down = YES; gDMTFFinger[slot].x = x; gDMTFFinger[slot].y = y; } continue; }
#endif
        if (slotOut) *slotOut = slot;
        gDMTFFinger[slot].lastCorner = corner;
        if (gDMTFFinger[slot].badStart && CACurrentMediaTime() - gDMTFFinger[slot].t0 > 1.5) {   // (its lift never came: forgotten, so it can't hide the next touch)
            gDMTFFinger[slot].badStart = NO; gDMTFFinger[slot].down = NO;
            DMTFLog([NSString stringWithFormat:@"[touchfix] a held-back touch (index %ld) got no lift within 1.5 s: forgotten", index]);
        }
        if (gDMTFFinger[slot].badStart) {   // a touch whose down came at the corner: all of it stays away from SpringBoard; the lift decides
            if (!touching) {
                gDMTFFinger[slot].badStart = NO; gDMTFFinger[slot].down = NO;
                if (!corner && !gDMTFFinger[slot].hasReal) { gDMTFFinger[slot].hasReal = YES; gDMTFFinger[slot].realX = x; gDMTFFinger[slot].realY = y; }
                if (!corner) { gDMTFFinger[slot].x = x; gDMTFFinger[slot].y = y; }
                verdict = DMTFBadLift;
            } else {
                if (!corner && !gDMTFFinger[slot].hasReal) { gDMTFFinger[slot].hasReal = YES; gDMTFFinger[slot].realX = x; gDMTFFinger[slot].realY = y; }
                if (!corner) { gDMTFFinger[slot].x = x; gDMTFFinger[slot].y = y; }
                if (verdict == DMTFPass) verdict = DMTFBadMove;
            }
            continue;
        }
        if (!touching) { gDMTFFinger[slot].down = NO; continue; }
        if (corner) {
            if (!gDMTFFinger[slot].down) {   // a DOWN at exactly the corner (no real finger lands on the display's exact (0, 0))
                gDMTFFinger[slot].badStart = YES; gDMTFFinger[slot].hasReal = NO; gDMTFFinger[slot].x = gDMTFFinger[slot].y = 0; gDMTFFinger[slot].t0 = CACurrentMediaTime();
                DMTFLog([NSString stringWithFormat:@"[touchfix] a touch-screen DOWN of finger %ld (index %ld) at (0, 0) (mask 0x%lx): kept from SpringBoard until the real point is known", ident, index, gDMTFGetI(f, 0xb0007)]);
                verdict = DMTFBadStart;
            } else if (gDMTFFinger[slot].down && gDMTFFinger[slot].x > 20.0 && gDMTFFinger[slot].y > 20.0) {
                verdict = DMTFDropMove;
                DMTFLog([NSString stringWithFormat:@"[touchfix] dropped a touch-screen report of finger %ld (index %ld) at (0, 0) (mask 0x%lx) -- it was at (%.1f, %.1f)", ident, index, gDMTFGetI(f, 0xb0007), gDMTFFinger[slot].x, gDMTFFinger[slot].y]);
            }
            continue;   // (never remembered as a position)
        }
        gDMTFFinger[slot].down = YES; gDMTFFinger[slot].x = x; gDMTFFinger[slot].y = y;
    }
    return verdict;
}
// 1.7.4 item 17: a window dragged by its title bar at the screen's very top edge -- with the auto-hiding bar hidden, Aerial / Zetsu / MilkyWay4
// windows ride up to the edge -- was taken ~300 ms in by iOS's own pulls from that edge (the Cover Sheet's, Control Center's on the right): the drag
// stopped there and did not snap. A touch that starts in the top band ON one of our windows' title bars is the window's: the top edge's pulls
// (SBGrabberTongue -- the Cover Sheet's and Control Center's --, Control Center's status bar pull) do not begin for it, and Aerial's drag takes it
// (DMA5DragGuard). Along the rest of the edge -- no window of ours there -- and on auto-hide's 6 pt top-edge strip (the very top, kept for the pulls
// as on the bar), the pulls are iOS's as always.
// The finger must be ON the title bar: the view UIKit hit-tested for the touch lies in that window (1.7.4 review). By the place alone, a title bar
// under the Lock Screen, the Cover Sheet, Control Center or an app in front of our windows (windows stay at the top under those: the bar shows on
// the Lock Screen without moving them, and an app's touches go to the app) counted too: Control Center's pull from the Lock Screen's top right,
// over a MilkyWay4 window left at the top, would have been refused. SpringBoard's system gesture window gets a copy of every touch, with a view of
// its own: that copy is never the window's.
static __weak UITouch *gDMTopEdgeBarTouch;
MSBD_MENU_BAR_SHARED BOOL DMEdgeStripAtScreenPoint(CGPoint p);   // (auto-hide's top-edge touch strip, below)
static BOOL DMTitleBarAtScreenPoint(CGPoint p, UIView *hit) {   // hit: the view the touch is on
    if (!hit) return NO;
    if (DMSMEngine()) return DMSMTitleBarAtScreenPoint(p, [UIScreen mainScreen], hit);
    if (DMActiveEngine() != DMEngineNone) for (UIView *st in DMAerialStages()) {
        if (st.hidden || st.alpha < 0.05 || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        CGRect w = DMSnapWindowOf(st);   // (the window as drawn: its title bar is its top 24 pt)
        if (!CGRectIsNull(w) && CGRectContainsPoint(CGRectMake(w.origin.x, w.origin.y, w.size.width, 24.0), p) && [hit isDescendantOfView:st]) return YES;
    }
    DMNativeWindow *nw = DMNativeWindowAtScreenPoint(p);
    return nw && gNativeLastHitChrome && [hit isDescendantOfView:nw];   // (Finder's windows: a title bar or a resize corner)
}
static BOOL gDMTopEdgePullsHooked = NO;   // (the edge pulls refuse such a touch here: DMTopEdgeTitleBarInit)
static BOOL DMTopEdgeTitleBarTouch(UITouch *t) {   // a finger on the main screen's top band, on a window's title bar (not on the strip)
    if (!gDMTopEdgePullsHooked || t.type != UITouchTypeDirect) return NO;   // (pulls not refused: the edge stays theirs, as before)
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    if (screen != [UIScreen mainScreen]) return NO;
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    return p.y <= 30.0 && !DMEdgeStripAtScreenPoint(p) && DMTitleBarAtScreenPoint(p, t.view);   // (the pulls start at the very top only)
}
static void DMNoteTopEdgeBarTouch(UIEvent *event) {
    for (UITouch *t in event.allTouches) {
        if (t.phase != UITouchPhaseBegan) continue;
        if (t == gDMTopEdgeBarTouch) gDMTopEdgeBarTouch = nil;   // (a touch object UIKit gives out again: decided afresh)
        if (!DMTopEdgeTitleBarTouch(t)) continue;
        gDMTopEdgeBarTouch = t;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[topedge] a touch at %@ (screen) on a window's title bar: the top edge's pulls leave it to the window", NSStringFromCGPoint([t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace])]);
    }
}
static BOOL DMTopEdgeBarTouchDown(void) {
    UITouch *t = gDMTopEdgeBarTouch;
    return t && t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled;
}
static BOOL DMTopEdgePullRefused(UIGestureRecognizer *gr, NSString *whose) {
    if (!gr || !DMTopEdgeBarTouchDown()) return NO;
    DM_FEATURE_MARK("top-edge-title-bar-drag");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[topedge] %@'s pull refused: the touch is a window's title-bar drag", whose]);
    return YES;
}
@interface SBGrabberTongue : NSObject
- (UIGestureRecognizer *)edgePullGestureRecognizer;
- (NSUInteger)screenEdge;
- (NSString *)name;
@end
static ptrdiff_t gDMTongueEdgeAt = -1;   // (iPadOS 15: SBGrabberTongue has no -screenEdge, only its _screenEdge ivar: read at this offset)
static BOOL gDMTongueNamed = NO;   // (no -name on 15 either: the log names the pull by its recogniser)
static NSUInteger DMTongueScreenEdge(SBGrabberTongue *tongue) {
    return gDMTongueEdgeAt < 0 ? [tongue screenEdge] : *(NSUInteger *)((uint8_t *)(__bridge void *)tongue + gDMTongueEdgeAt);
}
%group TopEdgeNote
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches) DMNoteTopEdgeBarTouch(event);   // (before the system gestures and our windows see the touch)
    %orig;
}
%end
%end
%group TopEdgeTongue
%hook SBGrabberTongue
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {   // the Cover Sheet's and Control Center's pulls from the top edge
    if (DMTopEdgeBarTouchDown() && DMTongueScreenEdge(self) == UIRectEdgeTop && gr == [self edgePullGestureRecognizer] && DMTopEdgePullRefused(gr, gDMTongueNamed ? [self name] : gr.name)) return NO;
    return %orig;
}
%end
%end
%group TopEdgeCCPull
%hook SBControlCenterController
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {   // Control Center's pull from the status bar's trailing part
    if (DMTopEdgeBarTouchDown() && gr == [self statusBarPullGestureRecognizer] && DMTopEdgePullRefused(gr, @"ControlCenter status bar")) return NO;
    return %orig;
}
%end
%end
static void DMTopEdgeTitleBarInit(void) {
    Class sb = objc_getClass("SpringBoard"), tongue = objc_getClass("SBGrabberTongue"), cc = objc_getClass("SBControlCenterController");
    BOOL (^has)(Class, NSString *, const char *) = ^BOOL(Class c, NSString *sel, const char *enc) {
        Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(sel)) : NULL;
        return m && method_getTypeEncoding(m) && !strcmp(method_getTypeEncoding(m), enc);
    };
    if (!sb || ![sb instancesRespondToSelector:@selector(sendEvent:)]) { DMLog(@"[topedge] SpringBoard's sendEvent: not there: the top edge's pulls stay as they are"); return; }
    BOOL t = has(tongue, @"gestureRecognizerShouldBegin:", "B24@0:8@16") && has(tongue, @"edgePullGestureRecognizer", "@16@0:8");
    if (t && !has(tongue, @"screenEdge", "Q16@0:8")) {   // (iPadOS 15: no -screenEdge; the side is its _screenEdge ivar, an NSUInteger)
        Ivar iv = class_getInstanceVariable(tongue, "_screenEdge");
        const char *enc = iv ? ivar_getTypeEncoding(iv) : NULL;
        t = enc && !strcmp(enc, "Q");
        if (t) gDMTongueEdgeAt = ivar_getOffset(iv);
    }
    gDMTongueNamed = has(tongue, @"name", "@16@0:8");
    BOOL c = has(cc, @"gestureRecognizerShouldBegin:", "B24@0:8@16") && has(cc, @"statusBarPullGestureRecognizer", "@16@0:8");
    if (!t) { DMLog(@"[topedge] the top edge's pulls are not as expected here: left as they are"); return; }
    %init(TopEdgeNote);
    %init(TopEdgeTongue);
    gDMTopEdgePullsHooked = YES;
    if (c) %init(TopEdgeCCPull);
    DMLog([NSString stringWithFormat:@"[topedge] a title-bar touch at the top edge is the window's (Control Center's status bar pull too: %@%@)", c ? @"yes" : @"no", gDMTongueEdgeAt >= 0 ? @"; the pulls' side from their _screenEdge ivar" : @""]);
}
%group DMTouchFix
%hook SpringBoard
- (void)sendEvent:(UIEvent *)event {
    BOOL fingers = event.type == UIEventTypeTouches;   // (only a finger on the touch screen: a Pencil, trackpad or mouse click at the corner is left alone)
    if (fingers) for (UITouch *t in event.allTouches) if (t.type != UITouchTypeDirect) { fingers = NO; break; }
    if (fingers && [event respondsToSelector:@selector(_hidEvent)]) {
        void *e = ((void *(*)(id, SEL))objc_msgSend)(event, @selector(_hidEvent));
        int slot = -1;
        DMTFVerdict v = DMTouchFixClassify(e, &slot);
        NSSet<UITouch *> *all = event.allTouches;
        if (v == DMTFDropMove) {
            // (UIKit has already moved the touch to (0, 0) by now: the touch goes back where it was and the event is not handled -- a lone move
            // report, so nothing else is lost; the next report, usually the lift, carries the real point)
            BOOL onlyMoves = YES;
            for (UITouch *t in all) if (t.phase != UITouchPhaseMoved && t.phase != UITouchPhaseStationary) onlyMoves = NO;
            if (onlyMoves) {
                SEL set = NSSelectorFromString(@"_setLocationInWindow:resetPrevious:");
                for (UITouch *t in all)   // (the corner is (0, 0) only in the display's own orientation: every moved touch goes back)
                    if (t.phase == UITouchPhaseMoved && [t respondsToSelector:set]) ((void (*)(id, SEL, CGPoint, BOOL))objc_msgSend)(t, set, [t previousLocationInView:nil], YES);
                return;
            }
        } else if ((v == DMTFBadStart || v == DMTFBadMove) && all.count == 1) {
            // A touch whose DOWN came at the corner (iPad 2 after a respring with no window open: the Notification Center pull, a Dock tap that
            // did nothing). backboardd already sent it to whatever is at the corner, and the edge swipe recognisers would start at once: SpringBoard
            // never sees its down or moves (so no recogniser or view takes it). Its real points are kept: after its lift it is sent again, a
            // still tap at the lift as before, a touch that moved along its path (DMTFReplayPath) -- before 1.7.4 only the tap, and the first
            // pull from the top edge after each SpringBoard start did nothing (item 8).
            UITouch *t = all.anyObject;
            if (v == DMTFBadStart && slot >= 0) { gDMTFPath.slot = slot; gDMTFPath.n = 0; gDMTFPath.down = t.timestamp; }
            if (v == DMTFBadMove && slot >= 0 && slot == gDMTFPath.slot && !gDMTFFinger[slot].lastCorner) {
                CGPoint p = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
                int n = gDMTFPath.n;
                if (n < DMTF_PATH_MAX && !(n && CGPointEqualToPoint(p, gDMTFPath.p[n - 1]) && t.timestamp - gDMTFPath.t[n - 1] < 0.004)) {   // (not the same report's second copy)
                    gDMTFPath.p[n] = p; gDMTFPath.t[n] = t.timestamp; gDMTFPath.n = n + 1;
                }
            }
            return;
        } else if (v == DMTFBadLift && all.count == 1 && slot >= 0) {
            UITouch *t = all.anyObject;
            CGPoint lift = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
            CGSize sc = [UIScreen mainScreen].bounds.size;
            CFTimeInterval held = CACurrentMediaTime() - gDMTFFinger[slot].t0;
            // (how far it went: from its first real point, through its path, to the lift -- in screen points)
            BOOL ours = slot == gDMTFPath.slot && gDMTFPath.n > 0;
            double moved = 0;
            if (ours) { CGPoint a = gDMTFPath.p[0]; moved = hypot(lift.x - a.x, lift.y - a.y); for (int i = 1; i < gDMTFPath.n; i++) moved = MAX(moved, hypot(gDMTFPath.p[i].x - a.x, gDMTFPath.p[i].y - a.y)); }
            BOOL away = lift.x > 20.0 && lift.y > 20.0 && lift.x < sc.width - 20.0 && lift.y < sc.height - 20.0;
            BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager")) || DMCoverSheetShown();   // (never on the Lock Screen / Cover Sheet: a re-sent tap on a notification would unlock into its app)
            BOOL path = ours && moved >= 10.0 && CACurrentMediaTime() > gDMTFReinjectUntil;   // (a swipe: also locked -- the unlock, Notification Center's dismissal)
            // (the 20 pt edges are left to the edges' own gestures, but the menu bar lies in the top one: a still tap that lifted on one of its items
            //  -- the battery, the Control Center icon, a menu title -- is that item's, sent again there; before 1.8.0 the first tap on them after a
            //  respring did nothing, release-1.8.0.md item 5. A still tap down and up at one point starts no edge pull.)
            UIView *barItem = !away && !path && !locked ? DMBarControlAtScreenPoint(lift) : nil;
            BOOL again = !path && (away || barItem) && !locked && held < 0.6 && moved < 30.0 && CACurrentMediaTime() > gDMTFReinjectUntil;
            if (path) {
                %orig;   // (the lift: UIKit forgets the touch; nothing had it)
                NSTimeInterval liftTS = t.timestamp;
                gDMTFPath.slot = -1;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMTFReplayPath(lift, liftTS); });
                DMTFLog([NSString stringWithFormat:@"[touchfix] its lift at %@ after %.0f ms (moved %.0f): sent again along its path", NSStringFromCGPoint(lift), held * 1000.0, moved]);
                return;
            }
            gDMTFPath.slot = -1;
            %orig;   // (the lift: UIKit forgets the touch; nothing had it)
            DMTFLog([NSString stringWithFormat:@"[touchfix] its lift at %@ after %.0f ms (moved %.0f): %@", NSStringFromCGPoint(lift), held * 1000.0, moved,
                again ? (barItem && !away ? [NSString stringWithFormat:@"the tap is sent again there (on the menu bar's %@)", barItem.accessibilityLabel ?: NSStringFromClass([barItem class])] : @"the tap is sent again there")
                      : (locked ? @"Lock Screen or Cover Sheet up, nothing sent" : @"not a tap, nothing sent")]);
            if (again) {
                gDMTFReinjectUntil = CACurrentMediaTime() + 0.5;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTouch(lift, DMTouchDown); });
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(90 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ DMSysTouch(lift, DMTouchUp); });
            }
            return;
        }
    }
    %orig;
}
%end
%end
static void DMTouchFixInit(void) {
    if (![[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16, 0, 0}]) return;   // (iPadOS 15 never showed it)
    if (![UIEvent instancesRespondToSelector:@selector(_hidEvent)]) { DMLog(@"[touchfix] UIEvent _hidEvent missing: off"); return; }
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    gDMTFGetF = dlsym(iokit, "IOHIDEventGetFloatValue"); gDMTFGetI = dlsym(iokit, "IOHIDEventGetIntegerValue");
    gDMTFKids = dlsym(iokit, "IOHIDEventGetChildren"); gDMTFType = dlsym(iokit, "IOHIDEventGetType");
    if (!gDMTFGetF || !gDMTFGetI || !gDMTFKids || !gDMTFType) { DMLog(@"[touchfix] IOKit functions missing: off"); return; }
    %init(DMTouchFix);
    DMSysTouch(CGPointZero, DMTouchWarm);   // (the touch screen's sender ID looked up now, not during the first re-sent tap)
    DMLog(@"[touchfix] on: touch-screen reports at (0, 0) -- a jump in the middle of a touch, or a touch that begins there -- are kept from SpringBoard");
}

MSBD_MENU_BAR_SHARED CGFloat DMEffectiveAlpha(UIView *v) {
    CGFloat a = 1.0;
    for (UIView *x = v; x; x = x.superview) {
        CALayer *pl = x.layer.presentationLayer ?: x.layer;
        a *= x.hidden ? 0.0 : pl.opacity;
        if (a < 0.001) return 0.0;
    }
    return a;
}
// ---- one clock while two status bars crossfade ----
// Opening an app over another gives two status bar copies for a moment (the old app's and the new app's) that crossfade. The old one is
// carried along by the app's zoom animation, so its clock sits some 40-50 pt away from the new one's and both show at once. While two
// copies are visible only the more opaque one draws the clock (time, date and the search icon); the other's is hidden.
@interface DMClockBalancer : NSObject
- (void)frame:(CADisplayLink *)link;
@end
static CADisplayLink *gBalanceLink = nil;
static NSMapTable<UIScreen *, UIView *> *gClockOwners = nil;   // per screen: the copy drawing the clock while two are visible there
static NSArray<UIView *> *DMVisibleCopies(void) {
    NSMutableArray *visible = [NSMutableArray array];
    for (UIView *fg in gCopies.allObjects)
        if (fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0 && DMEffectiveAlpha(fg) > 0.02) [visible addObject:fg];
    return visible;
}
// The crossfade is between two copies on the SAME screen. With an external display connected (TrollPad) the TV has its own status bar copy,
// steadily visible next to the iPad's: balancing across screens took the clock away from one of them (the iPad showed no time or date at all
// while connected, 26 Sep). So copies are balanced per screen; a screen with one copy keeps its clock.
static NSArray<NSArray<UIView *> *> *DMCopiesByScreen(NSArray<UIView *> *visible) {
    NSMapTable<UIScreen *, NSMutableArray *> *groups = [NSMapTable strongToStrongObjectsMapTable];
    NSMutableArray *order = [NSMutableArray array];
    for (UIView *fg in visible) {
        UIScreen *sc = fg.window.screen ?: [UIScreen mainScreen];
        NSMutableArray *g = [groups objectForKey:sc];
        if (!g) { g = [NSMutableArray array]; [groups setObject:g forKey:sc]; [order addObject:g]; }
        [g addObject:fg];
    }
    return order;
}
// Two copies can also stay side by side: Split View's halves, an app with a Slide Over window over it. iPadOS gives the time to the first half (the
// app behind) only; the other bar has none and cannot draw the clock. Chosen by opacity alone such a bar kept or got the clock, and the one that
// has the time stayed without: no clock and no Search icon anywhere after the halves changed places, nor over the app behind a Slide Over window.
static BOOL DMCopyHasTime(UIView *fg) { UIView *c = DMLeadingContainer(fg); return c && DMFirstStringView(c); }
static NSArray<UIView *> *DMCopiesWithTime(NSArray<UIView *> *group) {   // (none has it: all of them, as they are)
    NSMutableArray *a = [NSMutableArray array];
    for (UIView *fg in group) if (DMCopyHasTime(fg)) [a addObject:fg];
    return a.count ? a : group;
}
static BOOL DMAnyScreenHasTwoCopies(NSArray<UIView *> *visible) {
    if (visible.count < 2) return NO;
    for (NSArray *g in DMCopiesByScreen(visible)) if (g.count >= 2) return YES;
    return NO;
}
static void DMSetClockSuppressed(UIView *fg, BOOL suppressed) {
    BOOL was = [objc_getAssociatedObject(fg, kClockSuppressedKey) boolValue];
    if (was == suppressed && !suppressed) return;   // nothing to restore
    objc_setAssociatedObject(fg, kClockSuppressedKey, suppressed ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *container = DMLeadingContainer(fg);
    UIView *timeL = container ? DMFirstStringView(container) : nil;
    CGFloat a = suppressed ? 0.0 : 1.0;
    ((UIView *)objc_getAssociatedObject(fg, kDateProxyKey)).alpha = a;
    ((UIView *)objc_getAssociatedObject(fg, kSpotIconKey)).alpha = a;
    ((UIView *)objc_getAssociatedObject(fg, kSpotButtonKey)).alpha = a;
    if (timeL) timeL.alpha = a;
    // (the clock is back: the copy is laid out again. A layout while it was hidden here -- a new minute, a key typed, the front app changing before
    //  the other bar went -- counted no time and moved the icons and the date over its place; they stayed there, the time past the screen's edge
    //  or the battery over the Search icon, until something else laid the copy out: a Slide Over window put away, 17.5.1)
    if (!suppressed) [fg setNeedsLayout];
}
// Battery (layering audit F2): the link is for the crossfade (~0.3 s). A steady state with two copies visible (a window over a full-screen app,
// the status bar over a game) kept it running every frame for as long as it lasted. Once the copies and their opacities have not changed for
// 0.5 s the link pauses with the clock left where it is; the 0.25 s tick (DMStartClockBalanceIfNeeded) restarts it when anything changes and
// gives the clock back when only one copy is left.
static NSString *gBalanceSig = nil;          // the copies, their opacities and which of them have the time, as last seen
static CFTimeInterval gBalanceSteadySince = 0;
static BOOL gBalancePaused = NO;             // paused while steady (the clocks stay as they were balanced)
static NSString *DMBalanceSignature(NSArray<UIView *> *visible) {
    NSMutableString *sig = [NSMutableString string];
    for (UIView *fg in visible) [sig appendFormat:@"%p:%.2f:%d;", fg, DMEffectiveAlpha(fg), DMCopyHasTime(fg)];
    return sig;
}
static void DMClockBalanceRestore(void) {   // back to a single status bar: give the clock back
    for (UIView *fg in gCopies.allObjects) DMSetClockSuppressed(fg, NO);
    [gClockOwners removeAllObjects];
    [gBalanceLink invalidate];
    gBalanceLink = nil;
    gBalancePaused = NO; gBalanceSig = nil;
    DMLog(@"[clock] one status bar again: clock restored");
}
@implementation DMClockBalancer
- (void)frame:(CADisplayLink *)link {
    NSArray<UIView *> *visible = DMVisibleCopies();
    if (!DMAnyScreenHasTwoCopies(visible)) { DMClockBalanceRestore(); return; }
    if (!gClockOwners) gClockOwners = [NSMapTable weakToWeakObjectsMapTable];
    for (NSArray<UIView *> *group in DMCopiesByScreen(visible)) {
        UIScreen *sc = group[0].window.screen ?: [UIScreen mainScreen];
        if (group.count < 2) { DMSetClockSuppressed(group[0], NO); [gClockOwners removeObjectForKey:sc]; continue; }   // (alone on its screen: its own clock)
        NSArray<UIView *> *can = DMCopiesWithTime(group);   // (those that can draw it)
        UIView *best = can[0];
        for (UIView *fg in can) if (DMEffectiveAlpha(fg) > DMEffectiveAlpha(best)) best = fg;
        UIView *owner = [gClockOwners objectForKey:sc];
        // keep the current owner unless another copy is clearly more opaque (no flicker when they are level)
        if (!owner || ![can containsObject:owner] || DMEffectiveAlpha(best) > DMEffectiveAlpha(owner) + 0.03) owner = best;
        if (owner != [gClockOwners objectForKey:sc]) { [gClockOwners setObject:owner forKey:sc]; DMLog([NSString stringWithFormat:@"[clock] two status bars: the clock is drawn by %p", owner]); }
        for (UIView *fg in group) DMSetClockSuppressed(fg, fg != owner);
    }
    NSString *sig = DMBalanceSignature(visible);
    CFTimeInterval now = CACurrentMediaTime();
    if (![sig isEqualToString:gBalanceSig]) { gBalanceSig = sig; gBalanceSteadySince = now; return; }
    if (now - gBalanceSteadySince >= 0.5) {
        [gBalanceLink invalidate];
        gBalanceLink = nil;
        gBalancePaused = YES;
        DMLog(@"[clock] two status bars, steady for 0.5 s: balancing paused (the tick resumes it on a change)");
    }
}
@end
#if DEBUG
void DMClockTree(void) {   // (debug, trigger clocktree: every view of each copy's clock area -- screen frame, alpha, hidden, text -- and the opacity of every ancestor)
    for (UIView *fg in gCopies.allObjects) {
        UIView *container = DMLeadingContainer(fg);
        NSMutableString *m = [NSMutableString stringWithFormat:@"[clocktree] copy %p in %@ effective %.2f; ancestors:", fg, NSStringFromClass([fg.window class]), DMEffectiveAlpha(fg)];
        for (UIView *x = fg; x; x = x.superview) { CALayer *pl = x.layer.presentationLayer ?: x.layer; [m appendFormat:@" %@(%.2f%@)", NSStringFromClass([x class]), pl.opacity, x.hidden ? @" hidden" : @""]; }
        DMLog(m);
        for (UIView *v in container.subviews) {
            NSString *text = [v respondsToSelector:@selector(text)] ? [(id)v text] : nil;
            DMLog([NSString stringWithFormat:@"[clocktree]    %@ screen %@ alpha %.2f hidden %d text %@", NSStringFromClass([v class]), NSStringFromCGRect([v convertRect:v.bounds toView:nil]), v.alpha, v.hidden, text ?: @"-"]);
            for (UIView *w in v.subviews) { NSString *t2 = [w respondsToSelector:@selector(text)] ? [(id)w text] : nil; DMLog([NSString stringWithFormat:@"[clocktree]       %@ screen %@ alpha %.2f hidden %d text %@", NSStringFromClass([w class]), NSStringFromCGRect([w convertRect:w.bounds toView:nil]), w.alpha, w.hidden, t2 ?: @"-"]); }
        }
    }
}
#endif
void DMClockDiag(void) {
    for (UIView *fg in gCopies.allObjects) {
        UIView *container = DMLeadingContainer(fg); UIView *timeL = container ? DMFirstStringView(container) : nil;
        DMLog([NSString stringWithFormat:@"[clockdiag] %p in %@ (level %.0f, hidden %d) width %.0f alpha %.2f effective %.2f suppressed %d time alpha %.2f text %@ (%@ hidden %d frame %@, container %@ subviews %lu)", fg, NSStringFromClass([fg.window class]), fg.window.windowLevel, fg.window.hidden, fg.bounds.size.width, fg.alpha, DMEffectiveAlpha(fg), [objc_getAssociatedObject(fg, kClockSuppressedKey) boolValue], timeL.alpha, [timeL respondsToSelector:@selector(text)] ? [(id)timeL text] : @"-", NSStringFromClass([timeL class]), timeL.hidden, NSStringFromCGRect(timeL.frame), NSStringFromClass([container class]), (unsigned long)container.subviews.count]);
    }
}
MSBD_MENU_BAR_SHARED void DMStartClockBalanceIfNeeded(void) {
    if (gBalanceLink) return;
    NSArray<UIView *> *visible = DMVisibleCopies();
    if (!DMAnyScreenHasTwoCopies(visible)) { if (gBalancePaused || gClockOwners.count) DMClockBalanceRestore(); return; }
    if (gBalancePaused && [DMBalanceSignature(visible) isEqualToString:gBalanceSig]) return;   // (still steady: stays paused)
    gBalancePaused = NO; gBalanceSig = nil;
    gBalanceLink = [CADisplayLink displayLinkWithTarget:[DMClockBalancer new] selector:@selector(frame:)];
    [gBalanceLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[clock] two status bars are visible: balancing the clock");
}

static NSString *gLastFront = nil;
static long gLastSecond = -1;
MSBD_MENU_BAR_SHARED BOOL DMSSHSessionActive(void) {
    int mib[3] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || len == 0) return NO;
    struct kinfo_proc *procs = malloc(len);
    if (!procs) return NO;
    BOOL found = NO;
    if (sysctl(mib, 3, procs, &len, NULL, 0) == 0) {
        size_t n = len / sizeof(struct kinfo_proc);
        for (size_t i = 0; i < n; i++) if (strcmp(procs[i].kp_proc.p_comm, "sshd") == 0) { found = YES; break; }
    }
    free(procs);
    return found;
}
// The SSH icon is shown while OpenSSH is switched on (the Mac Settings helper keeps that in a file, common/SSHSwitch.h), like the VPN icon while a VPN
// is on. Without that helper (no state file) it is shown while somebody is connected instead.
static BOOL DMSSHOn(void) {
    MSBDSSHState st = MSBDSSHReadState();   // (the root helper's own state file since the hardening, else the old one)
    if (st.on >= 0) return st.on == 1;
    // (no state file: the process-list scan is expensive -- it ran 4 times a second; its answer is kept for 10 s)
    static BOOL cached = NO; static CFTimeInterval at = -100;
    if (CACurrentMediaTime() - at > 10.0) { at = CACurrentMediaTime(); cached = DMSSHSessionActive(); }
    return cached;
}
// A VPN app (almost every one) sets itself up as a Network Extension tunnel provider, a separate config from Apple's own "Personal
// VPN" (NEVPNManager on its own only sees that classic kind). Asking every configured tunnel provider for its own connection status is how the real
// status bar's VPN glyph itself knows, and it also gives the provider's app: what "the connected VPN app" tapping the icon opens.
// The app behind a VPN tunnel. The tunnel config names its provider EXTENSION (e.g. com.example.vpn.PacketTunnel), which cannot be
// opened: "Open <app>" did nothing (28 Sep). The extension's containing app; else the longest prefix of the id that is an installed app
// (com.example.vpn); else nil (the menu then offers only VPN & Device Management). Cached per provider.
static NSString *DMVPNAppForProvider(NSString *provider) {
    if (!provider.length) return nil;
    static NSMutableDictionary<NSString *, NSString *> *cache = nil;
    @synchronized ([NSNull null]) {
        if (!cache) cache = [NSMutableDictionary dictionary];
        NSString *hit = cache[provider];
        if (hit) return hit.length ? hit : nil;
    }
    NSString *app = nil;
    Class pk = objc_getClass("LSPlugInKitProxy");
    SEL sel = NSSelectorFromString(@"pluginKitProxyForIdentifier:");
    id plugin = [pk respondsToSelector:sel] ? ((id (*)(id, SEL, id))objc_msgSend)(pk, sel, provider) : nil;
    id container = DMCall(plugin, @"containingBundle");
    if ([DMCall(container, @"bundleIdentifier") isKindOfClass:[NSString class]]) app = DMCall(container, @"bundleIdentifier");
    if (!app) {
        NSArray<NSString *> *parts = [provider componentsSeparatedByString:@"."];
        for (NSUInteger n = parts.count; n >= 2 && !app; n--) {
            NSString *candidate = [[parts subarrayWithRange:NSMakeRange(0, n)] componentsJoinedByString:@"."];
            if (DMCall(DMProxyForBundle(candidate), @"bundleURL")) app = candidate;   // (installed: an app proxy with a bundle)
        }
    }
    DMLog([NSString stringWithFormat:@"[vpn] tunnel provider %@ -> app %@", provider, app ?: @"none found"]);
    @synchronized ([NSNull null]) { cache[provider] = app ?: @""; }
    return app;
}
static void DMVPNRiskUpdate(BOOL busy) {
#if DEBUG
    if (gVPNFakeProvider) busy = YES;   // (tests: the fake VPN counts for the respring warning too)
#endif
    static BOOL last = NO; static long offAt = 0;
    if (last && !busy) offAt = (long)time(NULL);
    if (last != busy) DMLog([NSString stringWithFormat:@"[vpnwarn] VPN %@ (respring warning %@)", busy ? @"on / connecting / on demand" : @"off", busy ? @"armed" : @"for 2 more minutes"]);
    last = busy;
    MSBDVPNRiskPublish(busy, offAt);
}
static void DMRefreshVPNState(void) {
    void (^apply)(BOOL, NSString *, NSString *, NSString *, NEVPNManager *) = ^(BOOL active, NSString *bundleID, NSString *name, NSString *configName, NEVPNManager *manager) {
#if DEBUG
        if (gVPNFakeProvider) { active = YES; bundleID = DMVPNAppForProvider(gVPNFakeProvider); name = bundleID ? (DMCall(DMProxyForBundle(bundleID), @"localizedName") ?: bundleID) : nil; configName = name; manager = nil; }
#endif
        dispatch_async(dispatch_get_main_queue(), ^{
            // (nil-safe: with no VPN app both are nil, and [nil isEqualToString:nil] is NO -- that counted as a change every refresh, logging a line
            // and re-laying out every status bar copy every few seconds)
            BOOL sameApp = (gVPNAppBundleID == nil && bundleID == nil) || [gVPNAppBundleID isEqualToString:bundleID];
            BOOL changed = active != gVPNActive || !sameApp, was = gVPNActive;
            gVPNActive = active; gVPNAppBundleID = bundleID; gVPNAppName = name; gVPNConfigName = configName; gVPNManager = active ? manager : nil;
            if (changed) {
                DMLog([NSString stringWithFormat:@"[vpn] status bar icon %@ (%@)", active ? @"on" : @"off", bundleID ?: @"no app found"]);
                for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout];
                if (active && !was) for (UIView *fg in gCopies.allObjects) if (objc_getAssociatedObject(fg, kLogoKey)) DMStockVPNRecheck(fg);   // (iOS's badge out now that ours shows)
            }
        });
    };
    Class mgrClass = NSClassFromString(@"NETunnelProviderManager");
    if (![mgrClass respondsToSelector:@selector(loadAllFromPreferencesWithCompletionHandler:)]) {
        NEVPNManager *m = [NEVPNManager sharedManager];
        apply(m.connection.status == NEVPNStatusConnected, nil, nil, m.localizedDescription, m);
        return;
    }
    // (performance audit P3) The configured tunnel providers are loaded once (an XPC round trip to nehelper) and kept; their connections' status is
    // then read from the kept objects, which NetworkExtension keeps current. The list is loaded again when the VPN configuration changes (its
    // notification), and, with no VPN configured at all, at most once a minute as a safety net. A status change updates the icon at once.
    static NSArray<NETunnelProviderManager *> *kept = nil;
    static BOOL loading = NO, observing = NO;
    static CFTimeInterval loadedAt = -1000;
    void (^evaluate)(NSArray<NETunnelProviderManager *> *) = ^(NSArray<NETunnelProviderManager *> *managers) {
        // (for the respring warning, VPNRespring.h: any VPN on, on its way up or down, or on demand -- it reconnects at the respring)
        BOOL busy = NO;
        NSMutableArray<NEVPNManager *> *all = [NSMutableArray arrayWithArray:managers ?: @[]];
        [all addObject:[NEVPNManager sharedManager]];
        for (NEVPNManager *m in all) {
            NEVPNStatus st = m.connection.status;
            if (st == NEVPNStatusConnected || st == NEVPNStatusConnecting || st == NEVPNStatusReasserting || st == NEVPNStatusDisconnecting || (m.isEnabled && m.isOnDemandEnabled)) busy = YES;
        }
        dispatch_async(dispatch_get_main_queue(), ^{ DMVPNRiskUpdate(busy); });
        NETunnelProviderManager *connected = nil;
        for (NETunnelProviderManager *m in managers) if (m.connection.status == NEVPNStatusConnected || m.connection.status == NEVPNStatusConnecting) { connected = m; break; }
        if (!connected) { NEVPNManager *m = [NEVPNManager sharedManager]; apply(m.connection.status == NEVPNStatusConnected, nil, nil, m.localizedDescription, m); return; }
        NSString *bundleID = nil;
        if ([connected.protocolConfiguration respondsToSelector:@selector(providerBundleIdentifier)])
            bundleID = DMVPNAppForProvider(((NETunnelProviderProtocol *)connected.protocolConfiguration).providerBundleIdentifier);
        NSString *name = bundleID.length ? (DMCall(DMProxyForBundle(bundleID), @"localizedName") ?: connected.localizedDescription) : connected.localizedDescription;
        apply(connected.connection.status == NEVPNStatusConnected, bundleID, name, connected.localizedDescription, connected);
    };
    if (!observing) {
        observing = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:NEVPNConfigurationChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            kept = nil; DMRefreshVPNState();   // (a VPN added, removed or changed: the list again)
        }];
        [[NSNotificationCenter defaultCenter] addObserverForName:NEVPNStatusDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            DMRefreshVPNState();   // (connected / disconnected: from the kept list, no reload)
        }];
    }
    BOOL stale = !kept || (kept.count == 0 && CACurrentMediaTime() - loadedAt > 60.0);
    if (!stale) { evaluate(kept); return; }
    if (loading) return;
    loading = YES;
    [mgrClass loadAllFromPreferencesWithCompletionHandler:^(NSArray<NETunnelProviderManager *> *managers, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{ loading = NO; kept = managers ?: @[]; loadedAt = CACurrentMediaTime(); });
        evaluate(managers);
    }];
}


// The three dots at the top centre of full-screen apps (iPadOS's multitasking button) are SpringBoard's own _SBTopAffordanceView. With the
// setting on they are kept hidden (and cannot be touched); off, they behave as usual.
// iPadOS 17+: the same two views, the affordance view as big as the app's page with the SBTopAffordanceDotsView in it; 18 shows the dots for
// about 3 s after every touch (SBAffordancePresenceController fades the dots view in and out, over our bar). There only an affordance view that
// holds the dots view is ours (looked at in its own layout pass); any other shape is left alone. 1.4 to the first 1.6.0 builds kept this hook
// off on 17+ after an 18.7.2 crash report that did not name it (Split View & Slide Over on); 18.5 was checked with Split View, Slide Over, the
// App Switcher, Aerial and Zetsu; 17.5 (the same views, the same fading dots) with Zetsu, the switch on and off.
MSBD_MENU_BAR_SHARED BOOL DMDotsOurs(UIView *v) {   // (15/16: every affordance view, as before; 17+: one that holds the dots view)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17) return YES;
    if ([objc_getAssociatedObject(v, kDotsHolderKey) boolValue]) return YES;
    Class dotsClass = objc_getClass("SBTopAffordanceDotsView");
    for (UIView *sv in v.subviews) if (dotsClass && [sv isKindOfClass:dotsClass]) {
        objc_setAssociatedObject(v, kDotsHolderKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return YES;
    }
    return NO;
}
// (1.8.9.7) The bars are laid out again when the dots in them change -- dots came or went, moved (Split View, Slide Over, a rotation) -- so the
// titles go past them at once, not at a bar's next layout; nothing while they stay as they are, or while there are none (every engine user: our
// hide keeps the affordance views hidden). Asked by each affordance view's layout and show / hide, once per turn of the main loop.
MSBD_MENU_BAR_SHARED void DMDotsNotchWatch(void) {
    static BOOL queued = NO;
    if (queued) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        queued = NO;
        static NSString *seen = @"";   // (the dots last seen in the bars: none at the start)
        NSMutableString *now = [NSMutableString string];
        for (UIView *fg in gCopies.allObjects) {
            if (!fg.window || fg.window.hidden || fg.bounds.size.width < 300.0) continue;
            MSBDNotch z = DMDotsNotchFor(fg, NO, 1.0);
            for (int i = 0; i < z.n; i++) [now appendFormat:@"%p %.1f..%.1f;", fg, z.lo[i], z.hi[i]];
        }
        if ([now isEqualToString:seen]) return;
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[dots] the titles go past the multitasking dots: %@", now.length ? now : @"none"]);
        seen = [now copy];
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    });
}
// ===== end menu bar module sections =====
MSBD_INTERNAL void MSBDMenuBar_SBClockBackInit(void) {
    %init(SBClockBack, _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"));
}
MSBD_INTERNAL void MSBDMenuBar_SBAttach17Init(void) {
    %init(SBAttach17, _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"), _UIStatusBarForegroundView = DMSBClass("_UIStatusBarForegroundView"));
    Class sbBar = DMSBClass("_UIStatusBar");
    if ([sbBar instancesRespondToSelector:NSSelectorFromString(@"_updateRegionItems")] && [sbBar instancesRespondToSelector:NSSelectorFromString(@"foregroundView")]) %init(SBAttach17Regions, _UIStatusBar = sbBar);
}
MSBD_INTERNAL void MSBDMenu_DMBarForegroundInit(void) { DMBarForegroundInit(); }
MSBD_INTERNAL UIColor *MSBDMenu_DMBarWindowTextOn(UIScreen *scr, UIView **stripOut) { return DMBarWindowTextOn(scr, stripOut); }
MSBD_INTERNAL void MSBDMenu_DMCoverSheetLeavingInit(void) { DMCoverSheetLeavingInit(); }
MSBD_INTERNAL void MSBDMenu_DMCoverSheetPullInit(void) { DMCoverSheetPullInit(); }
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMDateStringView(UIView *container) { return DMDateStringView(container); }
#endif
MSBD_INTERNAL CGFloat MSBDMenu_DMEffectiveAlpha(UIView *v) { return DMEffectiveAlpha(v); }
MSBD_INTERNAL void MSBDMenu_DMEnsureLogo(int attempt) { DMEnsureLogo(attempt); }
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindForegroundView(UIView *v) { return DMFindForegroundView(v); }
#endif
MSBD_INTERNAL UIView *MSBDMenu_DMFirstStringView(UIView *container) { return DMFirstStringView(container); }
MSBD_INTERNAL CGRect MSBDMenu_DMImageInkRect(UIImage *img) { return DMImageInkRect(img); }
MSBD_INTERNAL UIView *MSBDMenu_DMLeadingContainer(UIView *fg) { return DMLeadingContainer(fg); }
MSBD_INTERNAL void MSBDMenu_DMRefreshVPNState(void) { DMRefreshVPNState(); }
MSBD_INTERNAL void MSBDMenu_DMReleaseStatusBarCopy(UIView *fg) { DMReleaseStatusBarCopy(fg); }
MSBD_INTERNAL void MSBDMenu_DMRinger18Init(void) { DMRinger18Init(); }
MSBD_INTERNAL void MSBDMenu_DMSBDiagFlush(void) { DMSBDiagFlush(); }
MSBD_INTERNAL BOOL MSBDMenu_DMSSHOn(void) { return DMSSHOn(); }
MSBD_INTERNAL void MSBDMenu_DMStartClockBalanceIfNeeded(void) { DMStartClockBalanceIfNeeded(); }
MSBD_INTERNAL void MSBDMenu_DMStartStartupWatcher(void) { DMStartStartupWatcher(); }
MSBD_INTERNAL void MSBDMenu_DMStockVPNInit(void) { DMStockVPNInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMStockVPNRecheck(UIView *fg) { return DMStockVPNRecheck(fg); }
MSBD_INTERNAL void MSBDMenu_DMStockWiFiInit(void) { DMStockWiFiInit(); }
MSBD_INTERNAL NSString *MSBDMenu_DMTimeString(void) { return DMTimeString(); }
MSBD_INTERNAL void MSBDMenu_DMTopEdgeTitleBarInit(void) { DMTopEdgeTitleBarInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMTopEdgeTitleBarTouch(UITouch *t) { return DMTopEdgeTitleBarTouch(t); }
MSBD_INTERNAL void MSBDMenu_DMTouchFixInit(void) { DMTouchFixInit(); }
MSBD_INTERNAL UIView *MSBDMenu_DMTrailingContainer(UIView *fg) { return DMTrailingContainer(fg); }
#if DEBUG
MSBD_INTERNAL NSArray<UIView *> *MSBDMenu_DMVisibleCopies(void) { return DMVisibleCopies(); }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gBalanceLink) *MSBDMenu_gBalanceLink_ref(void) { return &gBalanceLink; }
#endif
MSBD_INTERNAL __typeof__(gDMHoldOwnAlpha) *MSBDMenu_gDMHoldOwnAlpha_ref(void) { return &gDMHoldOwnAlpha; }
MSBD_INTERNAL __typeof__(gLastFront) *MSBDMenu_gLastFront_ref(void) { return &gLastFront; }
MSBD_INTERNAL __typeof__(gLastSecond) *MSBDMenu_gLastSecond_ref(void) { return &gLastSecond; }
#if DEBUG
MSBD_INTERNAL __typeof__(gStartupBegan) *MSBDMenu_gStartupBegan_ref(void) { return &gStartupBegan; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gStartupLink) *MSBDMenu_gStartupLink_ref(void) { return &gStartupLink; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(kHoldGaveUpKey) *MSBDMenu_kHoldGaveUpKey_ref(void) { return &kHoldGaveUpKey; }
#endif
