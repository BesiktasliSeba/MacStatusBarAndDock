// MSBDMenuBar.x -- Menu Bar, Drop-Down Menus, Auto-Hide, Menu Bar Size & Context Menu Theme module (Wave 2 M04).
// Wave 2 M04 mechanical move from StatusBar.x and AppMenus.h / MenuStrip.h / EditMenuRoom.h / BarReveal.h.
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
MSBD_MENU_BAR_SHARED void DMStartClockBalanceIfNeeded(void);
MSBD_MENU_BAR_SHARED void DMHoldStatusBarCopy(UIView *fg);
MSBD_MENU_BAR_SHARED void DMReleaseStatusBarCopy(UIView *fg);
MSBD_MENU_BAR_SHARED BOOL DMBarCopyIsCCDuplicate(UIView *fg);
MSBD_MENU_BAR_SHARED NSString *DMNativeActiveAppName(void);
MSBD_MENU_BAR_SHARED void DMOpenFinderFileMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMOpenFinderViewMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED BOOL DMAutoHideLayout(void);
MSBD_MENU_BAR_SHARED id DMProxyForBundle(NSString *bundleID);
MSBD_MENU_BAR_SHARED void DMAMOverlayGone(void);
MSBD_MENU_BAR_SHARED BOOL DMStripReveal(UIView *fg, NSString *title);
MSBD_MENU_BAR_SHARED CGFloat DMEffectiveAlpha(UIView *v);
MSBD_MENU_BAR_SHARED void DMBarOverHidingApply(void);
MSBD_MENU_BAR_SHARED void DMBarRevealTick(NSString *front);
MSBD_MENU_BAR_SHARED BOOL DMBarRevealWants(NSString *front);
MSBD_MENU_BAR_SHARED void DMBarNoteOrigHidden(id provider, BOOL hidden);
MSBD_MENU_BAR_SHARED long DMRealInterfaceOrientation(void);
MSBD_MENU_BAR_SHARED void DMAutoHideBeforeRetile(void);
MSBD_MENU_BAR_SHARED void DMCloseOverlay(void);
MSBD_MENU_BAR_SHARED dispatch_block_t DMCloseThen(dispatch_block_t action);
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarHeight(void);
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarKnownHeight(void);
MSBD_MENU_BAR_SHARED int DMTVBarSizeNow(void);
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideShiftOf(UIView *stage);
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideTitleShiftOf(UIView *stage);
MSBD_MENU_BAR_SHARED void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);
MSBD_MENU_BAR_SHARED BOOL DMSSHSessionActive(void);
MSBD_MENU_BAR_SHARED NSString *DMTimeString(void);
MSBD_MENU_BAR_SHARED CGRect DMImageInkRect(UIImage *img) __attribute__((noinline));
MSBD_MENU_BAR_SHARED UIView *DMLeadingContainer(UIView *fg);
MSBD_MENU_BAR_SHARED UIView *DMFirstStringView(UIView *container);
MSBD_MENU_BAR_SHARED BOOL DMEdgeStripAtScreenPoint(CGPoint p);
MSBD_MENU_BAR_SHARED void DMSyncDockMenuBarState(void);
MSBD_MENU_BAR_SHARED void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar);
MSBD_MENU_BAR_SHARED void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated);
MSBD_MENU_BAR_SHARED BOOL DMBarAppHidesBar(NSString *bundle);

MSBD_MENU_BAR_SHARED CGFloat DMMenuBarHeight(void);   // (our menu bar's height on the iPad's screen: 24 pt on Face ID iPads, 20 pt on Home-button iPads -- near DMTopLimit)
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarKnownHeight(void);   // (the same once read from a bar, 0 before)
// Menu Bar Size (1.7.3): the size in force -- the stored one when iOS's bar could be made that size at the start (DMBarSizeInit, near DMTopLimit),
// else Small. Read once per SpringBoard: a change applies after a respring.
MSBD_MENU_BAR_SHARED int gDMBarSize = MSBDMenuBarSmall;
// 1.8.7 (Menu Bar Size per display, plans/design-1.8.7-displays.md section 5): gDMBarSize stays the iPad's; iOS's providers are hooked when the iPad's
// size or any display's own is not Small (gDMBarHooksIn, DMBarSizeInit); a TV's size is taken when it connects and held until it goes (DMTVBarSizeNow,
// near DMBarSizeInit: its own, else the iPad's in force).
MSBD_MENU_BAR_SHARED BOOL gDMBarHooksIn = NO;
MSBD_MENU_BAR_SHARED int DMTVBarSizeNow(void);
// The size of a status bar copy: the iPad's on the iPad's own screen, a TV's own on a TV's bar (1.8.4.3 item 10a, KT: at Large the TV's bar grew only its
// Apple logo, everything else stayed Small, so it was misaligned: our items follow the size its bar was made with; 1.8.7: the TV's own). Our items on
// it (gaps, touch areas, the traffic lights, our icons) are today's x its scale -- exactly 1 at Small: every item as before.
MSBD_MENU_BAR_SHARED int DMBarCopySize(UIView *fg) {
    return DMExternalScreenOf(fg) ? DMTVBarSizeNow() : gDMBarSize;
}
MSBD_MENU_BAR_SHARED CGFloat DMBarItemScale(UIView *fg) { return MSBDMenuBarSizeScale(DMBarCopySize(fg)); }
// The height of the bar a status bar copy shows, which our items in it are sized and placed in (common/MenuBarHeight.h MSBDMenuBarCopyHeight, Mac-tested):
// its visual provider's +height (type-checked, as DMMenuBarHeight reads it; the size's at Medium and Large), else the known bar height, only where
// SpringBoard made the copy taller than any bar -- the corner-swipe screenshot's placeholder status bar is the whole screen --; every bar-sized copy
// its own height, as before (a TV's 24 pt bar over its provider's 20 too).
MSBD_MENU_BAR_SHARED CGFloat DMBarCopyHeight(UIView *fg) {
    double provided = 0;
    static SEL vs, hs; if (!vs) { vs = NSSelectorFromString(@"visualProvider"); hs = NSSelectorFromString(@"height"); }
    id bar = fg.superview, vp = nil;
    Method vm = bar ? class_getInstanceMethod(object_getClass(bar), vs) : NULL;
    if (vm && !strcmp(method_getTypeEncoding(vm) ?: "", "@16@0:8")) vp = ((id (*)(id, SEL))objc_msgSend)(bar, vs);
    Class vc = vp ? object_getClass(vp) : Nil;
    Method hm = vc ? class_getClassMethod(vc, hs) : NULL;
    if (hm && !strcmp(method_getTypeEncoding(hm) ?: "", "d16@0:8")) provided = ((double (*)(id, SEL))objc_msgSend)((id)vc, hs);
    return MSBDMenuBarCopyHeight(provided, fg.bounds.size.height, DMMenuBarKnownHeight());
}
// Our menus at the size of the bar they hang from (1.8.7): taken when a title or item of a bar is tapped, before its rows are made
// (DMTitleTapWithMenuOpen, which every menu's opener asks first), and again from the host when the menu's catch-all is made (DMMakeOverlayFor);
// forgotten when the menu goes. Not taken: the iPad's.
static int gDMMenuSize = -1;
static __weak UIScreen *gDMMenuScreen = nil;   // (the external display the menu is on; nil: the iPad's own screen)
MSBD_MENU_BAR_SHARED int DMMenuSize(void) { return gDMMenuSize >= 0 ? gDMMenuSize : gDMBarSize; }
MSBD_MENU_BAR_SHARED CGFloat DMMenuRowH(void) { return MSBDMenuRowHeight(DMMenuSize()); }   // (a menu row: 30 pt at Small, 33 Medium, 36 Large)
// A TV's menu bar height: iOS's 24 pt at Small, the size's at Medium and Large (the TV's bar follows Menu Bar Size since 1.8.4.3 item 10a; its own since
// 1.8.7), so the TV's windows, layouts and Center start under it (review 1.8.4.3 M2).
MSBD_MENU_BAR_SHARED CGFloat DMTVBarHeight(void) { return MSBDMenuBarSizeHeight(DMTVBarSizeNow(), 24.0); }
#if MSBD_EXT15
CGFloat MSBExt15BarHeight(void) { return MSBDMenuBarSizeHeight(gDMBarSize, 24.0); }   // (the iPadOS 15 TV desktop's bar, in its own points: its items are laid out at the iPad's Menu Bar Size, DMBarCopySize)
#endif
MSBD_MENU_BAR_SHARED CGFloat DMMenuTextPt(void) { return MSBDMenuTextSize(DMMenuSize()); }  // (a menu row's title: 14 pt at Small, 15 Medium, 16 Large)
// The screen a menu is on and the height of the bar it hangs from (the Wi-Fi menu's room under the bar).
static CGFloat DMMenuScreenHeight(void) { UIScreen *s = gDMMenuScreen; return (s ?: [UIScreen mainScreen]).bounds.size.height; }
static CGFloat DMMenuBarHeightHere(void) { return gDMMenuScreen ? DMTVBarHeight() : DMMenuBarHeight(); }
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideShiftOf(UIView *stage);
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideTitleShiftOf(UIView *stage);   // (step 2: how far only its title bar has slid down: 0 normally)

// MixAudio's own domains (a separate tweak; shared cross-process prefs, the same trust model as the existing
// com.besiktasliseba.mixaudio.disabled notify state already used below). Read live, never cached -- see DMLoadPrefs's own comment on why.
// SpringBoard's OWN bookkeeping only (a slider's starting position across a respring) -- no longer the cross-process channel to MixAudio;
// see the Audio menu section's header comment for why a shared CFPreferences domain can't be that on iOS.
#ifndef MA_VOL_DOMAIN
#define MA_VOL_DOMAIN CFSTR("com.besiktasliseba.mixaudio.volumes")          // key = bundle ID, value = CFNumber double 0.0-1.0 (the multiplier)
#endif

// Status bar background (Settings > Mac Status Bar > Status Bar Background)
MSBD_MENU_BAR_SHARED int gBgMode = DMBackgroundAuto;
MSBD_MENU_BAR_SHARED UIColor *gBgColor = nil;          // the chosen colour: always the background when light, else while the status bar text is light (BarBackground.h)
MSBD_MENU_BAR_SHARED CGFloat gBgOpacity = 0.70;
MSBD_MENU_BAR_SHARED BOOL gBgColorLight = NO;          // (the chosen colour is light: MSBDBarColorIsLight, read with the colour)
MSBD_MENU_BAR_SHARED BOOL gBgTextDark = NO;            // (its bar at this opacity is light even over black: black text and icons wherever iPadOS's text is for what is
                                         //  behind -- MSBDBarTextDarkAnywhere; over our Desktop Picture its strip decides, DMBarTextDarkFor)
MSBD_MENU_BAR_SHARED double gBgRGB[3];                 // (the chosen colour's sRGB, read with it)

// "#RGB" or "#RRGGBB" (the # is optional); nil if it isn't a colour.
static UIColor *DMParseHexColor(NSString *text) {
    NSString *h = [[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([h hasPrefix:@"#"]) h = [h substringFromIndex:1];
    if (h.length == 3) {
        NSMutableString *e = [NSMutableString string];
        for (NSUInteger i = 0; i < 3; i++) { unichar c = [h characterAtIndex:i]; [e appendFormat:@"%C%C", c, c]; }
        h = e;
    }
    if (h.length != 6) return nil;
    unsigned int v = 0;
    NSScanner *scanner = [NSScanner scannerWithString:h];
    if (![scanner scanHexInt:&v] || !scanner.isAtEnd) return nil;
    return [UIColor colorWithRed:((v >> 16) & 0xFF) / 255.0 green:((v >> 8) & 0xFF) / 255.0 blue:(v & 0xFF) / 255.0 alpha:1.0];
}


extern char **environ;
extern void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);
// Stamps a synthetic IOHIDEvent digitizer event with the target window/scene context before it is handed
// to UIKit -- see the real-touch injection section below for the full explanation (matches Apple's own
// on-device UI test harness, WebKit's HIDEventGenerator.mm, which is the verified-real-device reference).
extern void BKSHIDEventSetDigitizerInfo(void *digitizerEvent, uint32_t contextID, uint8_t systemGestureIsPossible, uint8_t isSystemGestureStateChangeEvent, CFStringRef displayUUID, CFTimeInterval initialTouchTimestamp, float maxForce);
// Returns the (mutable) BKSHIDEventDigitizerAttributes object attached to a digitizer IOHIDEvent -- a
// SEPARATE layer of metadata from the raw IOHIDEvent fields, read-only-confirmed via `methsearch_` tonight
// to carry (among other things) a `pathAttributes` array of per-finger BKSHIDEventDigitizerPathAttributes,
// each with its OWN `hitTestLocation` distinct from the raw finger event's x/y. Declared `id` (not the real
// class, which this project does not import) so ordinary ObjC/KVC calls work on whatever it returns.
extern id BKSHIDEventGetDigitizerAttributes(void *digitizerEvent);

// (the gap between the Apple logo and the top and bottom of the bar, 4.5 pt: common/MenuBarSize.h kMSBDLogoBarMargin, MSBDMenuBarLogoInk)

#ifndef MSBD_DMAXBUTTON_DECLARED
#endif


MSBD_MENU_BAR_SHARED NSHashTable *gCopies = nil;   // every status bar copy that has our views (weak)
MSBD_MENU_BAR_SHARED NSHashTable *gAllBarCopies = nil;   // every status bar copy (foreground view) that has been in a window, ours or not yet (weak; DMRelayoutUnattachedBars)

// ===== Haptic Touch menus and window changes (context-menu crash prevention) ============================================================
// iPad 2 Safe Mode (2026-09-25 00:50): a Haptic Touch menu's dismissal needs the view it came from to still be in its window (UIKit raises in
// -[UIPreviewTarget initWithContainer:...] otherwise; PreviewTargetGuard below turns that into a harmless fade). A window closed, sent full screen or
// force quit -- or a Dock rebuilt by that -- under an open or fading menu took that view out of its window. So those window changes WAIT while any menu
// is up or still fading out: checked every 0.1 s, at most 2 s; then the menu is closed without animation first. (Moves and resizes are not held back:
// they never take a view out of its window.)
// A UIKit context menu is a view controller presented from a view controller of the window it comes from, and it stays in that presentation chain
// until its dismissal has finished.
MSBD_MENU_BAR_SHARED UIViewController *DMContextMenuVCInWindow(UIWindow *w) {
    UIViewController *vc = w.rootViewController;
    for (int n = 0; vc && n < 8; n++) {
        UIViewController *p = vc.presentedViewController;
        if (!p || p == vc) break;
        NSString *cn = NSStringFromClass([p class]);
        if ([cn containsString:@"ContextMenu"] || [cn containsString:@"ClickPresentation"]) return p;
        vc = p;
    }
    return nil;
}
static UIViewController *DMAnyContextMenuVC(UIWindow **inWindow) {
    for (UIWindow *w in DMAllWindows()) {
        UIViewController *m = DMContextMenuVCInWindow(w);
        if (m) { if (inWindow) *inWindow = w; return m; }
    }
    return nil;
}
static NSMutableDictionary<NSString *, dispatch_block_t> *gCtxWaiting = nil;
static NSMutableArray<NSString *> *gCtxWaitOrder = nil;
static BOOL gCtxPolling = NO, gCtxFlushing = NO;
static BOOL gCtxIconMenus = NO;   // (a waiting change also waits for SpringBoard's own icon menus: every window change; not the desktop's folder read)
// A Home Screen or Dock icon's own Haptic Touch menu is SpringBoard's: no presented view controller to find, its container view sits in the Home
// Screen's or the Dock's window until its dismissal has finished (gHomeMenuOpen / gDockMenuOpen, set from that view). The same wait applies -- the
// icon's Force Quit ran while its menu was still closing (1.3.5 round 2 R3-L1).
// After 2 s: SpringBoard's own icon menu closed by SpringBoard (-[SBHIconManager dismissIconContextMenu], as the Escape key does).
static void DMDismissIconMenuNow(void) {
    id im = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    SEL showing = NSSelectorFromString(@"isShowingIconContextMenu"), dismiss = NSSelectorFromString(@"dismissIconContextMenu");
    if (![im respondsToSelector:showing] || ![im respondsToSelector:dismiss]) return;
    if (((BOOL (*)(id, SEL))objc_msgSend)(im, showing)) ((void (*)(id, SEL))objc_msgSend)(im, dismiss);
}
static void DMContextMenuPoll(int n) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *in = nil;
        UIViewController *menu = DMAnyContextMenuVC(&in);
        BOOL iconMenu = gCtxIconMenus && DMIconMenuOpen();
        if ((menu || iconMenu) && n < 20) { DMContextMenuPoll(n + 1); return; }
        if (n == 20) {   // (after 2 s: the menu is closed first)
            if (menu) {
                DMLog([NSString stringWithFormat:@"[ctxmenu] a menu (%@ in %@) is still up after 2 s: closed without animation first", NSStringFromClass([menu class]), NSStringFromClass([in class])]);
                if (!menu.isBeingDismissed) [menu.presentingViewController dismissViewControllerAnimated:NO completion:nil];
            } else if (iconMenu) {
                DMLog(@"[ctxmenu] an icon menu of SpringBoard's is still up after 2 s: closed by SpringBoard first");
                DMDismissIconMenuNow();
            }
            // (SpringBoard's own icon menus -- presented controller or not (the Dock's is one on 15 and 16) -- leave their window only when their
            //  container view goes, 0.2-0.7 s after a dismissal: the waiting changes run then, not during the dismissal the wait is there for --
            //  1.3.6 logic test L-2 / L-8. At most 1.2 s more)
            if (menu || iconMenu) { DMContextMenuPoll(n + 1); return; }
        }
        if (n > 20 && (menu || iconMenu)) {
            if (n < 32) { DMContextMenuPoll(n + 1); return; }
            DMLog(@"[ctxmenu] a menu is still there 1.2 s after it was closed: going on");
        }
        gCtxPolling = NO; gCtxIconMenus = NO;
        NSArray<NSString *> *keys = [gCtxWaitOrder copy]; NSDictionary<NSString *, dispatch_block_t> *blocks = [gCtxWaiting copy];
        [gCtxWaitOrder removeAllObjects]; [gCtxWaiting removeAllObjects];
        DMLog([NSString stringWithFormat:@"[ctxmenu] menu gone after %.1f s: %@ now", (n + 1) * 0.1, [keys componentsJoinedByString:@", "]]);
        gCtxFlushing = YES;
        for (NSString *k in keys) { dispatch_block_t b = blocks[k]; if (b) b(); }
        gCtxFlushing = NO;
    });
}
// YES = held back (`again` runs once the menu is gone; a newer call with the same key replaces a waiting one). iconMenus: SpringBoard's own icon
// menus count too (a window change can rebuild the Dock under a Dock icon's menu); the desktop's folder read only touches its own icons.
__attribute__((noinline)) static BOOL DMWaitForMenuToClose(NSString *key, dispatch_block_t again, BOOL iconMenus) {   // (noinline: its own range in the release crash map)
    if (gCtxFlushing || !again || DMTestFlag("/tmp/msb-noctxwait")) return NO;
    UIWindow *in = nil;
    UIViewController *menu = DMAnyContextMenuVC(&in);
    BOOL iconMenu = !menu && iconMenus && DMIconMenuOpen();
    if (!menu && !iconMenu) return NO;
    if (!gCtxWaiting) { gCtxWaiting = [NSMutableDictionary dictionary]; gCtxWaitOrder = [NSMutableArray array]; }
    if (!gCtxWaiting[key]) [gCtxWaitOrder addObject:key];
    gCtxWaiting[key] = [again copy];
    if (iconMenus) gCtxIconMenus = YES;
    if (iconMenu) DMLog([NSString stringWithFormat:@"[ctxmenu] %@ waits: a %@ icon menu of SpringBoard's is up or closing", key, DMDockIconMenuOpen() ? @"Dock" : @"Home Screen"]);
    else DMLog([NSString stringWithFormat:@"[ctxmenu] %@ waits: a menu is %@ (%@ in %@)", key, menu.isBeingDismissed ? @"fading out" : @"up", NSStringFromClass([menu class]), NSStringFromClass([in class])]);
    if (!gCtxPolling) { gCtxPolling = YES; DMContextMenuPoll(0); }
    return YES;
}
static BOOL DMWaitForContextMenu(NSString *key, dispatch_block_t again) { return DMWaitForMenuToClose(key, again, YES); }   // (window changes)
static BOOL DMWaitForOwnMenus(NSString *key, dispatch_block_t again) { return DMWaitForMenuToClose(key, again, NO); }      // (the desktop's folder read)

// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// _UIStatusBar > _UIStatusBarForegroundView > _UIStatusBarStringView). iPadOS 17 moved it into SystemStatusUI.framework: SBStatusBarWindow >
// STUIStatusBar_Wrapper > STUIStatusBar > STUIStatusBarForegroundView > STUIStatusBarStringView, same shape (UIKit's classes stay, for apps).
// Every status bar class is named here by its UIKit name; DMSBClass gives the class SpringBoard uses. 15/16: always the UIKit class, exactly as
// before -- the SystemStatusUI path only exists on 17+ and only when its classes are there.
MSBD_MENU_BAR_SHARED const char *const kDMSBNames[][2] = {
    {"_UIStatusBarForegroundView", "STUIStatusBarForegroundView"},
    {"_UIStatusBarStringView", "STUIStatusBarStringView"},
    {"UIStatusBar_Modern", "STUIStatusBar_Wrapper"},
    {"_UIStatusBar", "STUIStatusBar"},
    {"UIStatusBarWindow", "SBStatusBarWindow"},
    {"_UIStatusBarIndicatorVPNItem", "STUIStatusBarVPNItem"},
    {"_UIStatusBarActivityItem", "STUIStatusBarActivityItem"},
    {"_UIStatusBarPillBackgroundActivityItem", "STUIStatusBarPillBackgroundActivityItem"},
    {"_UIStatusBarWifiItem", "STUIStatusBarWifiItem"},
};
MSBD_MENU_BAR_SHARED BOOL DMSBUseSTUI(void) {   // iPadOS 17+ with SystemStatusUI's bar classes present
    static int v = -1;
    if (v >= 0) return v;
    v = 0;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17) return v;
    if (!objc_getClass("STUIStatusBarForegroundView")) dlopen("/System/Library/PrivateFrameworks/SystemStatusUI.framework/SystemStatusUI", RTLD_LAZY);
    v = objc_getClass("STUIStatusBarForegroundView") && objc_getClass("STUIStatusBar") && objc_getClass("STUIStatusBarStringView") && objc_getClass("STUIStatusBar_Wrapper");
    return v;
}
// The name SpringBoard's bar uses for `uikitName` (the UIKit name itself on 15/16, or when the new class is missing).
static const char *DMSBNameC(const char *uikitName) {
    if (!DMSBUseSTUI()) return uikitName;
    for (size_t i = 0; i < sizeof(kDMSBNames) / sizeof(kDMSBNames[0]); i++)
        if (strcmp(kDMSBNames[i][0], uikitName) == 0) return objc_getClass(kDMSBNames[i][1]) ? kDMSBNames[i][1] : uikitName;
    return uikitName;
}
MSBD_MENU_BAR_SHARED Class DMSBClass(const char *uikitName) { return objc_getClass(DMSBNameC(uikitName)); }
MSBD_MENU_BAR_SHARED NSString *DMSBName(const char *uikitName) {   // (cached per table entry, no allocation: asked for every view in some layout passes)
    static NSString *cache[sizeof(kDMSBNames) / sizeof(kDMSBNames[0])];
    for (size_t i = 0; i < sizeof(kDMSBNames) / sizeof(kDMSBNames[0]); i++)
        if (strcmp(kDMSBNames[i][0], uikitName) == 0) { if (!cache[i]) cache[i] = @(DMSBNameC(uikitName)); return cache[i]; }
    return @(uikitName);
}
// A class name check: `name` is the class SpringBoard's bar uses for `uikitName` (15/16: exactly the old isEqualToString: test).
MSBD_MENU_BAR_SHARED BOOL DMSBIs(NSString *name, const char *uikitName) { return [name isEqualToString:DMSBName(uikitName)]; }
MSBD_MENU_BAR_SHARED unsigned gSBItemHooks;   // (diagnostics: which item hook groups went on -- 1 VPN badge, 2 activity spinner, 4 pill, 8 pill 17+, 16 Wi-Fi item)
// For windows only (nothing of ours is called on them): either family's status bar window.
MSBD_MENU_BAR_SHARED BOOL DMSBIsBarWindowName(NSString *name) { return [name isEqualToString:@"UIStatusBarWindow"] || (DMSBUseSTUI() && [name isEqualToString:DMSBName("UIStatusBarWindow")]); }

// ===== end menu bar module sections =====


MSBD_INTERNAL UIViewController *MSBDMenu_DMAnyContextMenuVC(UIWindow **inWindow) { return DMAnyContextMenuVC(inWindow); }
MSBD_INTERNAL CGFloat MSBDMenu_DMBarCopyHeight(UIView *fg) { return DMBarCopyHeight(fg); }
MSBD_INTERNAL CGFloat MSBDMenu_DMBarItemScale(UIView *fg) { return DMBarItemScale(fg); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeightHere(void) { return DMMenuBarHeightHere(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuRowH(void) { return DMMenuRowH(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuScreenHeight(void) { return DMMenuScreenHeight(); }
MSBD_INTERNAL int MSBDMenu_DMMenuSize(void) { return DMMenuSize(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuTextPt(void) { return DMMenuTextPt(); }
MSBD_INTERNAL UIColor *MSBDMenu_DMParseHexColor(NSString *text) { return DMParseHexColor(text); }
MSBD_INTERNAL Class MSBDMenu_DMSBClass(const char *uikitName) { return DMSBClass(uikitName); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBIs(NSString *name, const char *uikitName) { return DMSBIs(name, uikitName); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL NSString *MSBDMenu_DMSBName(const char *uikitName) { return DMSBName(uikitName); }
MSBD_INTERNAL const char *MSBDMenu_DMSBNameC(const char *uikitName) { return DMSBNameC(uikitName); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBUseSTUI(void) { return DMSBUseSTUI(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMTVBarHeight(void) { return DMTVBarHeight(); }
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForContextMenu(NSString *key, dispatch_block_t again) { return DMWaitForContextMenu(key, again); }
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForOwnMenus(NSString *key, dispatch_block_t again) { return DMWaitForOwnMenus(key, again); }
MSBD_INTERNAL __typeof__(gAllBarCopies) *MSBDMenu_gAllBarCopies_ref(void) { return &gAllBarCopies; }
MSBD_INTERNAL __typeof__(gBgColor) *MSBDMenu_gBgColor_ref(void) { return &gBgColor; }
MSBD_INTERNAL __typeof__(gBgColorLight) *MSBDMenu_gBgColorLight_ref(void) { return &gBgColorLight; }
MSBD_INTERNAL __typeof__(gBgMode) *MSBDMenu_gBgMode_ref(void) { return &gBgMode; }
MSBD_INTERNAL __typeof__(gBgOpacity) *MSBDMenu_gBgOpacity_ref(void) { return &gBgOpacity; }
MSBD_INTERNAL __typeof__(gBgRGB) *MSBDMenu_gBgRGB_ref(void) { return &gBgRGB; }
MSBD_INTERNAL __typeof__(gBgTextDark) *MSBDMenu_gBgTextDark_ref(void) { return &gBgTextDark; }
MSBD_INTERNAL __typeof__(gCopies) *MSBDMenu_gCopies_ref(void) { return &gCopies; }
#if DEBUG
MSBD_INTERNAL __typeof__(gCtxWaiting) *MSBDMenu_gCtxWaiting_ref(void) { return &gCtxWaiting; }
#endif
MSBD_INTERNAL __typeof__(gDMBarSize) *MSBDMenu_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL __typeof__(gDMMenuScreen) *MSBDMenu_gDMMenuScreen_ref(void) { return &gDMMenuScreen; }
MSBD_INTERNAL __typeof__(gDMMenuSize) *MSBDMenu_gDMMenuSize_ref(void) { return &gDMMenuSize; }
MSBD_INTERNAL __typeof__(gSBItemHooks) *MSBDMenu_gSBItemHooks_ref(void) { return &gSBItemHooks; }
