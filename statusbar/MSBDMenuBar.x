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

// ---- Intra-module forward declarations ----
static CGPoint gSBFakePointer;
static BOOL DMAutoHideActive(void);
static BOOL DMAutoHideHandlePointerPull(void);
static CGFloat DMTopLimit(void);
static void DMStartClockBalanceIfNeeded(void);
static void DMHoldStatusBarCopy(UIView *fg);
static void DMReleaseStatusBarCopy(UIView *fg);
static BOOL DMStockVPNRecheck(UIView *fg);
static BOOL DMBarCopyIsCCDuplicate(UIView *fg);
static long DMLandscapeSide(void);
static NSString *DMNativeActiveAppName(void);
static void DMOpenFinderFileMenu(UIButton *btn);
static void DMOpenFinderViewMenu(UIButton *btn);
static void DMOpenNativeWindowMenu(UIButton *btn);
static void DMAutoHideRefreshTimerIfStarted(void);
static void DMCloseOverlaysForScreenOff(void);
static void DMAutoHideDebugInfo(void);
static BOOL DMAutoHideLayout(void);
static void DMOpenApp(NSString *bundleID);
static id DMProxyForBundle(NSString *bundleID);
static void DMRefreshVPNState(void);
static void DMVPNDisconnect(NEVPNManager *m);
static void DMAMOverlayGone(void);
static BOOL DMStripReveal(UIView *fg, NSString *title);
static UIUserInterfaceStyle DMSystemInterfaceStyle(void);
static CGFloat DMEffectiveAlpha(UIView *v);
static void DMWatchBarOverHidingApp(void);
static void DMBarOverHidingApply(void);
static void DMBarRevealTick(NSString *front);
static BOOL DMBarRevealWants(NSString *front);
static BOOL DMBarRevealPointerPull(void);
static void DMBarNoteOrigHidden(id provider, BOOL hidden);
static void DMBarRevealInit(void);
static BOOL DMWindowedLaunch(NSString *bundleID);
static BOOL DMHasHomeIcon(NSString *bundleID);
static BOOL DMWindowedLaunchEligible(NSString *bundleID);
static long DMRealInterfaceOrientation(void);
static id DMBarSizeAerialWindowSettings(id scene, id settings);
static void DMAutoHideBeforeRetile(void);
static void DMAutoHideAfterRetile(void);
static void DMCloseOverlay(void);
static void DMLaunchIntoTile(NSString *bundleID, CGRect frame);
static void DMSwitcherEnvCloseMenus(long long mode);
static dispatch_block_t DMCloseThen(dispatch_block_t action);
static BOOL DMFocusLock18OK(void);
static void DMMinimizeActiveApp(void);
static CGFloat DMMenuBarHeight(void);
static CGFloat DMMenuBarKnownHeight(void);
static CGFloat DMMenuBarStockHeight(void);
static BOOL DMRefitTopWanted(int part);
static void DMRefitTopDone(int part);
static int DMTVBarSizeNow(void);
static CGFloat DMAutoHideShiftOf(UIView *stage);
static CGFloat DMAutoHideTitleShiftOf(UIView *stage);
static void DMAutoHideNoteFrame(UIView *stage);
static BOOL DMOverlayEscape(UIWindow *inWindow);
static void DMCreateMenuWindow(void);
static void DMRemoveOverlayNow(void);
static void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);
static BOOL DMSSHSessionActive(void);
static BOOL DMBarDarkTextOn(UIView *fg);
static UIColor *DMTrailingIconColor(UIView *trailing);
static BOOL DMBarItemsAskBeforeOurs(UIView *fg);
static BOOL DMBarLayingOut(UIView *fg);
static NSString *DMTimeString(void);
static CGRect DMImageInkRect(UIImage *img) __attribute__((noinline));
static UIView *DMLeadingContainer(UIView *fg);
static UIView *DMFirstStringView(UIView *container);
static void DMClosedUpClockBack(UIView *fg);
static void DMHoldSafetyCheck(UIView *fg, int checks);
static void DMClockBackLayout(UIView *fg);
static BOOL DMEdgeStripAtScreenPoint(CGPoint p);
static void DMSyncDockMenuBarState(void);
static BOOL DMBridgeSceneOK(id scene, NSString *bundleID);   // defined below
static id DMBridgeScene(NSString *bundleID);   // defined below
static BOOL DMBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));   // defined below
static BOOL DMBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));   // defined below
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeSceneFramesInit(BOOL atRequest);
static void DMBarSizeInstall(int want, BOOL late);
static void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar);
static void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated);
static void DMAutoHideTVApply(NSString *why);
static BOOL DMBarAppHidesBar(NSString *bundle);

static CGFloat DMMenuBarHeight(void);   // (our menu bar's height on the iPad's screen: 24 pt on Face ID iPads, 20 pt on Home-button iPads -- near DMTopLimit)
static CGFloat DMMenuBarKnownHeight(void);   // (the same once read from a bar, 0 before)
static CGFloat DMMenuBarStockHeight(void);   // (iOS's own height of that bar, the size left out: 24 / 20 -- 0 before it is read)
static BOOL DMRefitTopWanted(int part);   // (1.7.2 item 9: windows placed with the old 24 pt top, re-fitted once -- near DMTopLimit)
static void DMRefitTopDone(int part);
// Menu Bar Size (1.7.3): the size in force -- the stored one when iOS's bar could be made that size at the start (DMBarSizeInit, near DMTopLimit),
// else Small. Read once per SpringBoard: a change applies after a respring.
static int gDMBarSize = MSBDMenuBarSmall;
// 1.8.7 (Menu Bar Size per display, plans/design-1.8.7-displays.md section 5): gDMBarSize stays the iPad's; iOS's providers are hooked when the iPad's
// size or any display's own is not Small (gDMBarHooksIn, DMBarSizeInit); a TV's size is taken when it connects and held until it goes (DMTVBarSizeNow,
// near DMBarSizeInit: its own, else the iPad's in force).
static BOOL gDMBarHooksIn = NO;
static int DMTVBarSizeNow(void);
// The size of a status bar copy: the iPad's on the iPad's own screen, a TV's own on a TV's bar (1.8.4.3 item 10a, KT: at Large the TV's bar grew only its
// Apple logo, everything else stayed Small, so it was misaligned: our items follow the size its bar was made with; 1.8.7: the TV's own). Our items on
// it (gaps, touch areas, the traffic lights, our icons) are today's x its scale -- exactly 1 at Small: every item as before.
static int DMBarCopySize(UIView *fg) {
    return DMExternalScreenOf(fg) ? DMTVBarSizeNow() : gDMBarSize;
}
static CGFloat DMBarItemScale(UIView *fg) { return MSBDMenuBarSizeScale(DMBarCopySize(fg)); }
// The height of the bar a status bar copy shows, which our items in it are sized and placed in (common/MenuBarHeight.h MSBDMenuBarCopyHeight, Mac-tested):
// its visual provider's +height (type-checked, as DMMenuBarHeight reads it; the size's at Medium and Large), else the known bar height, only where
// SpringBoard made the copy taller than any bar -- the corner-swipe screenshot's placeholder status bar is the whole screen --; every bar-sized copy
// its own height, as before (a TV's 24 pt bar over its provider's 20 too).
static CGFloat DMBarCopyHeight(UIView *fg) {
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
static int DMMenuSize(void) { return gDMMenuSize >= 0 ? gDMMenuSize : gDMBarSize; }
static CGFloat DMMenuRowH(void) { return MSBDMenuRowHeight(DMMenuSize()); }   // (a menu row: 30 pt at Small, 33 Medium, 36 Large)
// A TV's menu bar height: iOS's 24 pt at Small, the size's at Medium and Large (the TV's bar follows Menu Bar Size since 1.8.4.3 item 10a; its own since
// 1.8.7), so the TV's windows, layouts and Center start under it (review 1.8.4.3 M2).
static CGFloat DMTVBarHeight(void) { return MSBDMenuBarSizeHeight(DMTVBarSizeNow(), 24.0); }
static CGFloat DMMenuTextPt(void) { return MSBDMenuTextSize(DMMenuSize()); }  // (a menu row's title: 14 pt at Small, 15 Medium, 16 Large)
// The screen a menu is on and the height of the bar it hangs from (the Wi-Fi menu's room under the bar).
static CGFloat DMMenuScreenHeight(void) { UIScreen *s = gDMMenuScreen; return (s ?: [UIScreen mainScreen]).bounds.size.height; }
static CGFloat DMMenuBarHeightHere(void) { return gDMMenuScreen ? DMTVBarHeight() : DMMenuBarHeight(); }
static CGFloat DMAutoHideShiftOf(UIView *stage);
static CGFloat DMAutoHideTitleShiftOf(UIView *stage);   // (step 2: how far only its title bar has slid down: 0 normally)
static void DMAutoHideNoteFrame(UIView *stage);   // (after we set a moved-down window's frame ourselves: not the engine's doing)   // (how far the auto-hiding status bar has moved a window down right now: 0 normally)

// MixAudio's own domains (a separate tweak; shared cross-process prefs, the same trust model as the existing
// com.besiktasliseba.mixaudio.disabled notify state already used below). Read live, never cached -- see DMLoadPrefs's own comment on why.
// SpringBoard's OWN bookkeeping only (a slider's starting position across a respring) -- no longer the cross-process channel to MixAudio;
// see the Audio menu section's header comment for why a shared CFPreferences domain can't be that on iOS.
#ifndef MA_VOL_DOMAIN
#define MA_VOL_DOMAIN CFSTR("com.besiktasliseba.mixaudio.volumes")          // key = bundle ID, value = CFNumber double 0.0-1.0 (the multiplier)
#endif

// Status bar background (Settings > Mac Status Bar > Status Bar Background)
typedef NS_ENUM(int, DMBackgroundMode) { DMBackgroundAuto = 0, DMBackgroundOn = 1, DMBackgroundOff = 2 };
static int gBgMode = DMBackgroundAuto;
static UIColor *gBgColor = nil;          // the chosen colour: always the background when light, else while the status bar text is light (BarBackground.h)
static CGFloat gBgOpacity = 0.70;
static BOOL gBgColorLight = NO;          // (the chosen colour is light: MSBDBarColorIsLight, read with the colour)
static BOOL gBgTextDark = NO;            // (its bar at this opacity is light even over black: black text and icons wherever iPadOS's text is for what is
                                         //  behind -- MSBDBarTextDarkAnywhere; over our Desktop Picture its strip decides, DMBarTextDarkFor)
static double gBgRGB[3];                 // (the chosen colour's sRGB, read with it)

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

static const CGFloat kAppGap = 12.0;         // logo -> app name
static const CGFloat kLeftGroupGap = 14.0;   // last menu title -> any other leading items
static const CGFloat kTitleGap = 16.0;       // between menu titles (app name / Edit)
static const CGFloat kTitleDrop = 1.0;       // menu titles sit this much lower than the clock's centre line
static const CGFloat kClockGap = 10.0;       // date <-> time
static const CGFloat kClockIconsGap = 14.0;  // spotlight icon <-> the icons to its left
static const CGFloat kSpotClockGap = 12.0;   // clock <-> spotlight icon
static const CGFloat kSpotHitSlop = 10.0;    // extra clickable width each side of the spotlight icon
// (the gap between the Apple logo and the top and bottom of the bar, 4.5 pt: common/MenuBarSize.h kMSBDLogoBarMargin, MSBDMenuBarLogoInk)
static const CGFloat kLogoHitSlop = 12.0;  // extra clickable width on each side of the logo

#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kLightCell = 20.0;     // width of one traffic-light touch target (the dot itself is 12 pt)
#endif

static const CGFloat kLightsDrop = 0.85;    // dots sit this much below the clock text centre, so they line up with the logo and the titles

static NSHashTable *gCopies = nil;   // every status bar copy that has our views (weak)
static NSHashTable *gAllBarCopies = nil;   // every status bar copy (foreground view) that has been in a window, ours or not yet (weak; DMRelayoutUnattachedBars)

// ===== Haptic Touch menus and window changes (context-menu crash prevention) ============================================================
// iPad 2 Safe Mode (2026-09-25 00:50): a Haptic Touch menu's dismissal needs the view it came from to still be in its window (UIKit raises in
// -[UIPreviewTarget initWithContainer:...] otherwise; PreviewTargetGuard below turns that into a harmless fade). A window closed, sent full screen or
// force quit -- or a Dock rebuilt by that -- under an open or fading menu took that view out of its window. So those window changes WAIT while any menu
// is up or still fading out: checked every 0.1 s, at most 2 s; then the menu is closed without animation first. (Moves and resizes are not held back:
// they never take a view out of its window.)
// A UIKit context menu is a view controller presented from a view controller of the window it comes from, and it stays in that presentation chain
// until its dismissal has finished.
static UIViewController *DMContextMenuVCInWindow(UIWindow *w) {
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
static const char *const kDMSBNames[][2] = {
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
static BOOL DMSBUseSTUI(void) {   // iPadOS 17+ with SystemStatusUI's bar classes present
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
static Class DMSBClass(const char *uikitName) { return objc_getClass(DMSBNameC(uikitName)); }
static NSString *DMSBName(const char *uikitName) {   // (cached per table entry, no allocation: asked for every view in some layout passes)
    static NSString *cache[sizeof(kDMSBNames) / sizeof(kDMSBNames[0])];
    for (size_t i = 0; i < sizeof(kDMSBNames) / sizeof(kDMSBNames[0]); i++)
        if (strcmp(kDMSBNames[i][0], uikitName) == 0) { if (!cache[i]) cache[i] = @(DMSBNameC(uikitName)); return cache[i]; }
    return @(uikitName);
}
// A class name check: `name` is the class SpringBoard's bar uses for `uikitName` (15/16: exactly the old isEqualToString: test).
static BOOL DMSBIs(NSString *name, const char *uikitName) { return [name isEqualToString:DMSBName(uikitName)]; }
static unsigned gSBItemHooks;   // (diagnostics: which item hook groups went on -- 1 VPN badge, 2 activity spinner, 4 pill, 8 pill 17+, 16 Wi-Fi item)
// For windows only (nothing of ours is called on them): either family's status bar window.
static BOOL DMSBIsBarWindowName(NSString *name) { return [name isEqualToString:@"UIStatusBarWindow"] || (DMSBUseSTUI() && [name isEqualToString:DMSBName("UIStatusBarWindow")]); }

// ===== drop-down UI (drawn by us, inside the status bar window) =============
// The native UIMenu is presented in a UIKit-owned window that doesn't follow
// SpringBoard's orientation handling: nothing appeared on the Home Screen and it
// was rotated inside apps. UIStatusBarWindow is always correctly oriented, so the
// menu and confirmation dialogs live in it instead.

static const CGFloat kSepH    = 11.0;
static const CGFloat kPanelW  = 230.0;
#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kPanelPad = 6.0;
#endif
// (Menu Bar Size, 1.7.3: at Medium and Large the menus are for fingers too -- rows 30 / 33 / 36 pt and text 14 / 15 / 16 pt, MenuBarSize.h:
//  DMMenuRowH and DMMenuTextPt, near the top; a separator with the rows, the panel's width with the text. The values above are Small's, as before.)
static CGFloat DMMenuSepH(void) { return MSBDMenuRowScaled(DMMenuSize(), kSepH); }
static CGFloat DMMenuPanelW(void) { return MSBDMenuTextScaled(DMMenuSize(), kPanelW); }
static const CGFloat kSliderRowH = 46.0;   // taller than a plain DMRow: an app name label above a mute button + slider (see DMSliderRow)

static UIView *gOverlay = nil;   // non-nil while the menu or a dialog is showing
#include "OverlayClose.h"   // (when system UI coming up closes it: plain C, Mac test tools/test-overlayclose.sh)
static BOOL gOverlayOpenedOverSpotlight = NO;   // (Fit's side question: Spotlight was showing when it opened -- a pick there opened it -- until that Spotlight goes)
static BOOL gOverlayOpenedOverCover = NO;       // (... the Cover Sheet: a tap in Notification Center opened it, until that Cover Sheet goes)
static UIView *gPill = nil;      // highlight behind the logo while the menu is open
static __weak UIButton *gOverlayTitle = nil;   // the title (or status item) whose menu is open (DMAttachMenuHover, DMTitleTapWithMenuOpen)

// Assistive features (1.3.7, audit M-3). VoiceOver, Switch Control, Voice Control and Full Keyboard Access move through our UI by its accessibility elements, so each button of ours says
// what it is (label), what it shows now (value) and what it does (hint) -- the standard UIAccessibility properties only; nothing changes on the
// screen. A button whose words change while it stays on screen (the clock, Wi-Fi, VPN, SSH) is asked for them when they are read.
#ifndef MSBD_DMAXBUTTON_DECLARED
@interface DMAXButton : UIButton
@property (nonatomic, copy) NSString *(^axLabel)(void);
@property (nonatomic, copy) NSString *(^axValue)(void);
@end
#endif
static BOOL DMOverlayEscape(UIWindow *inWindow);   // (with the menu window, below: the escape gesture closes the open menu or dialog)
// A button of ours used by an assistive feature (VoiceOver's double tap, Switch Control's select, Full Keyboard Access's Space, Voice Control's
// tap): its own action, as a tap runs it. Without this UIKit makes up a touch at the button's middle instead: on iPadOS 16.7.7 that touch reached
// the status bar's window at {0, 0} and ended at {nan, nan}, so no menu opened (iPad 2, logic test 6 Oct); Full Keyboard Access makes none at all.
static BOOL DMAXActivateControl(UIControl *c) {
    if (!c.enabled || c.hidden || !c.window) return NO;
    DMLog([NSString stringWithFormat:@"[button] %@ used by an assistive feature", c.accessibilityLabel ?: NSStringFromClass([c class])]);
    [c sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}
@implementation DMAXButton
- (NSString *)accessibilityLabel { NSString *l = self.axLabel ? self.axLabel() : nil; return l.length ? l : [super accessibilityLabel]; }
- (NSString *)accessibilityValue { NSString *v = self.axValue ? self.axValue() : nil; return v.length ? v : [super accessibilityValue]; }
- (BOOL)accessibilityActivate { return DMAXActivateControl(self); }
- (BOOL)accessibilityPerformEscape { return DMOverlayEscape(nil); }   // (the focus on the bar while a menu is open: the escape gesture closes it)
@end
// An assistive feature that moves through the elements is running (VoiceOver, Switch Control, Full Keyboard Access): only then is focus moved.
static BOOL DMAXRunning(void) {
    if (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning()) return YES;
    static Boolean (*fka)(void) = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *h = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY); if (h) fka = (Boolean (*)(void))dlsym(h, "_AXSFullKeyboardAccessEnabled"); });
    return fka && fka();
}
// A new screen of ours came or went (a menu or dialog opened, or closed): the focus goes to `element`, or to the new screen's first element (nil).
static void DMAXScreenChanged(id element) { if (DMAXRunning()) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, element); }
// An open menu is one group named after its title ("Edit menu"): VoiceOver says the name as it moves into it.
static void DMAXMenuPanel(UIView *panel, NSString *title) {
    if (!panel || !title.length) return;
    panel.accessibilityLabel = [title stringByAppendingString:@" menu"];
    panel.accessibilityContainerType = UIAccessibilityContainerTypeSemanticGroup;
}

#ifndef MSBD_DMROW_DECLARED
@interface DMRow : UIControl
@property (nonatomic, copy) NSString *hint;                 // shortcut shown on the right, like macOS
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, copy) dispatch_block_t handler;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIView *highlightView;
@property (nonatomic, assign) BOOL hovering;
@property (nonatomic, assign) BOOL checked;                 // a tick in the left margin, like a macOS menu item that is switched on
@property (nonatomic, strong) UIImageView *tickView;
@property (nonatomic, assign) BOOL getBadge;                 // the hint drawn as an App Store-style GET capsule (an app that is not installed)
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler;
@end
#endif

// A picked row blinks before its menu closes (common/MenuFeel.h): its look forced off, then on, by DMCloseThen; 0 = its own look.
@interface DMRow () { uint8_t _msbdBlink; }
- (void)msbd_setBlink:(uint8_t)look;
@end
static DMRow *gDMRowFiring;   // (the row a finger or a click fires, while its handler runs: DMCloseThen reads it)

@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _handler = [handler copy];

    _highlightView = [UIView new];
    _highlightView.backgroundColor = [UIColor systemBlueColor];
    _highlightView.layer.cornerRadius = 5.0;
    _highlightView.hidden = YES;
    _highlightView.userInteractionEnabled = NO;
    [self addSubview:_highlightView];

    _label = [UILabel new];
    _label.text = title;
    _label.font = [UIFont systemFontOfSize:DMMenuTextPt()];   // (14 pt; Menu Bar Size: 15 / 16)
    _label.userInteractionEnabled = NO;
    [self addSubview:_label];

    if (handler) {
        [self addTarget:self action:@selector(fire:forEvent:) forControlEvents:UIControlEventTouchUpInside];
        [self addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:self action:@selector(hover:)]];
    }
    self.enabled = enabled;
    [self refresh];
    return self;
}
- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    if (!enabled) self.hovering = NO;
    [self refresh];
}
- (void)setChecked:(BOOL)checked {
    _checked = checked;
    if (checked && !self.tickView) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:MSBDMenuTextScaled(DMMenuSize(), 10.0) weight:UIImageSymbolWeightSemibold];
        self.tickView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:cfg]];
        self.tickView.userInteractionEnabled = NO;
        [self addSubview:self.tickView];
    }
    self.tickView.hidden = !checked;
    [self setNeedsLayout];
    [self refresh];
}
- (void)setHint:(NSString *)hint {
    _hint = [hint copy];
    if (!self.hintLabel) {
        self.hintLabel = [UILabel new];
        self.hintLabel.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 13.0)];
        self.hintLabel.textAlignment = NSTextAlignmentRight;
        self.hintLabel.userInteractionEnabled = NO;
        [self addSubview:self.hintLabel];
    }
    self.hintLabel.text = hint;
    [self setNeedsLayout];
    [self refresh];
}
- (void)fire:(id)sender forEvent:(UIEvent *)event {
    if (!self.enabled) return;
    UITouch *t = [event.allTouches anyObject];
    // touch type: 0 = finger, 3 = trackpad/mouse click, 2 = Pencil
    DMLog([NSString stringWithFormat:@"[row] tapped \"%@\" (touch type %ld)", self.label.text, (long)t.type]);
    if (!self.handler) return;
    gDMRowFiring = event ? self : nil;   // (a touch or a click; an assistive feature's or the keyboard's use has no event: no blink)
    self.handler();
    gDMRowFiring = nil;
}
- (void)hover:(UIHoverGestureRecognizer *)g {
    if (!self.enabled) { if (self.hovering) { self.hovering = NO; [self refresh]; } return; }
    self.hovering = (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);
    [self refresh];
}
- (void)setHighlighted:(BOOL)highlighted { [super setHighlighted:highlighted]; [self refresh]; }
- (void)refresh {
    BOOL lit = MSBDRowLit(self.enabled, self.hovering, self.highlighted, _msbdBlink);
    self.highlightView.hidden = !lit;
    self.label.textColor = !self.enabled ? [UIColor tertiaryLabelColor]
                         : (lit ? [UIColor whiteColor] : [UIColor labelColor]);
    self.hintLabel.textColor = !self.enabled ? [UIColor tertiaryLabelColor]
                             : (lit ? [UIColor colorWithWhite:1.0 alpha:0.8] : [UIColor secondaryLabelColor]);
    if (self.getBadge) {
        self.hintLabel.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 11.0) weight:UIFontWeightBold];
        self.hintLabel.textAlignment = NSTextAlignmentCenter;
        self.hintLabel.textColor = lit ? [UIColor whiteColor] : [UIColor systemBlueColor];
        self.hintLabel.backgroundColor = lit ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor tertiarySystemFillColor];
        self.hintLabel.layer.cornerRadius = MSBDMenuTextScaled(DMMenuSize(), 18.0) / 2.0; self.hintLabel.clipsToBounds = YES;
    }
    self.tickView.tintColor = lit ? [UIColor whiteColor] : [UIColor labelColor];
}
- (void)msbd_setBlink:(uint8_t)look { _msbdBlink = look; [self refresh]; }
// Assistive features (1.3.7, audit M-3): a row is one element -- its title, its shortcut in words as the value ("Command O", like a Mac's menu read
// aloud), a button that can be used (dimmed when greyed out), plain text when it only shows something (no action), selected when it has the tick.
// Using it runs the row's own action, as a tap does.
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return self.label.text; }
- (NSString *)accessibilityValue { return MSBDAXShortcutSpoken(self.hint); }
- (UIAccessibilityTraits)accessibilityTraits {
    DM_FEATURE_MARK("ax-menu-rows");
    UIAccessibilityTraits t = self.handler ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    if (self.handler && !self.enabled) t |= UIAccessibilityTraitNotEnabled;
    if (self.checked) t |= UIAccessibilityTraitSelected;
    return t;
}
- (BOOL)accessibilityPerformEscape { return DMOverlayEscape(nil); }
- (BOOL)accessibilityActivate {
    if (!self.enabled || !self.handler) return NO;
    DMLog(@"[row] used by an assistive feature");
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];   // (the row's own action, as a tap -- subclasses' -fire:forEvent: included)
    return YES;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.highlightView.frame = CGRectInset(self.bounds, 5.0, 0.0);
    CGFloat hintW = self.hint.length ? ceil([self.hintLabel sizeThatFits:CGSizeMake(200, 30)].width) + (self.getBadge ? 18.0 : 0.0) : 0.0;
    self.hintLabel.frame = CGRectMake(self.bounds.size.width - 16.0 - hintW, 0.0, hintW, self.bounds.size.height);
    if (self.getBadge) { CGFloat bh = MSBDMenuTextScaled(DMMenuSize(), 18.0); self.hintLabel.frame = CGRectMake(self.bounds.size.width - 12.0 - hintW, (self.bounds.size.height - bh) / 2.0, hintW, bh); }
    self.label.frame = CGRectMake(16.0, 0.0, self.bounds.size.width - 32.0 - (hintW > 0 ? hintW + 8.0 : 0.0), self.bounds.size.height);
    if (self.tickView) { CGFloat tw = MSBDMenuTextScaled(DMMenuSize(), 10.0), th = MSBDMenuTextScaled(DMMenuSize(), 11.0); self.tickView.frame = CGRectMake(3.0, (self.bounds.size.height - th) / 2.0, tw, th); }
}
@end

// A menu row the toolkit did not have yet: an app's display name above a mute button and a volume slider, for the Audio menu's per-app
// rows. Not a DMRow (a DMRow is a single tap target for its whole width; this row's two live controls handle their own touches), but drawn
// with the same left/right margins so it reads as part of the same menu. -bundleID is set by the caller and never touched here; the slider's
// own live drag/commit goes back out through -onChange, which is where Mac Status Bar writes the multiplier and posts MixAudio's notification.
#ifndef MSBD_DMAXBUTTON_DECLARED
@interface DMSliderRow : UIView
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UIButton *muteButton;
@property (nonatomic, assign) CGFloat preMuteValue;   // the slider position to restore when un-muting, like macOS remembering where a volume slider was
@property (nonatomic, copy) void (^onChange)(float value, BOOL commit);   // commit = NO while dragging (throttled by the caller), YES once settled
// Audio Mixing off: this app is silenced so another one can be heard (its own slider value is kept). The row shows it muted and dimmed; its
// speaker button makes it the one that is heard instead (onMakeSource).
@property (nonatomic, assign) BOOL sourceMuted;
@property (nonatomic, copy) void (^onMakeSource)(void);
// Audio audit F13: an app whose level we can't change (MixAudio isn't running in it, its audio is web audio, it's in a call) keeps its row, but the
// slider and the speaker button are disabled (the stock disabled look) and a short hint follows the name. nil = controllable. Refreshed while the
// menu is open, so a row comes alive by itself when the app becomes controllable.
@property (nonatomic, copy) NSString *blockedHint;
@property (nonatomic, copy) NSString *baseTitle;
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume;
@end
#endif

@implementation DMSliderRow
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _bundleID = [bundleID copy];
    _baseTitle = [title copy];
    _preMuteValue = volume > 0.001 ? volume : 1.0;

    _nameLabel = [UILabel new];
    _nameLabel.text = title;
    _nameLabel.font = [UIFont systemFontOfSize:12.0];
    _nameLabel.textColor = [UIColor secondaryLabelColor];
    _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_nameLabel];

    _muteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _muteButton.tintColor = [UIColor labelColor];
    [_muteButton addTarget:self action:@selector(muteTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_muteButton];

    _slider = [UISlider new];
    _slider.minimumValue = 0.0;
    _slider.maximumValue = 1.0;
    _slider.value = volume;
    // BUG FOUND LIVE (2026-09-23, real report: "Enter Value" text-entry alert appearing over the whole screen while using this slider,
    // never seen elsewhere in stock iOS): a native UISlider always carries the UIAccessibilityTraitAdjustable trait built into its own
    // class (not something we set, and not overridable via the public accessibilityTraits property), which iPadOS's pointer/trackpad
    // support surfaces as a system "Enter Value" action on secondary click/long-press -- confirmed this device has NO VoiceOver/Full
    // Keyboard Access/Switch Control features actually enabled (checked com.apple.Accessibility.plist directly), so this is coming purely
    // from the pointer-interaction side, not an assistive-technology setting. Turning the slider itself off as an accessibility element
    // removes it from that pointer-menu path entirely (this is a personal single-user utility, not something needing VoiceOver support).
    // 1.3.7 (audit M-3): with VoiceOver, Switch Control or Full Keyboard Access running the slider IS an element (adjustable, "<app> Volume"):
    // those users set the level with it, and the pointer's "Enter Value" is a fair extra then. Without them it stays out, as above. (The row is
    // made each time the Audio menu opens, so the answer is fresh.)
    _slider.isAccessibilityElement = DMAXRunning();
    _slider.accessibilityLabel = [NSString stringWithFormat:@"%@ Volume", title ?: @"App"];
    [_slider addTarget:self action:@selector(sliderChanged) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sliderCommitted) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];

    [self refreshMuteIcon];
    return self;
}
- (void)setSourceMuted:(BOOL)sourceMuted {
    _sourceMuted = sourceMuted;
    self.slider.enabled = !sourceMuted && !self.blockedHint;
    self.slider.alpha = sourceMuted ? 0.4 : 1.0;
    [self refreshMuteIcon];
}
- (void)setBlockedHint:(NSString *)hint {
    if (hint == _blockedHint || [hint isEqualToString:_blockedHint]) return;
    _blockedHint = [hint copy];
    self.slider.enabled = !hint && !self.sourceMuted;
    self.muteButton.enabled = !hint;
    self.nameLabel.text = hint ? [NSString stringWithFormat:@"%@ \u00B7 %@", self.baseTitle ?: @"", hint] : self.baseTitle;
}
- (void)refreshMuteIcon {
    BOOL muted = self.slider.value <= 0.001 || self.sourceMuted;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightRegular];
    [self.muteButton setImage:[UIImage systemImageNamed:muted ? @"speaker.slash.fill" : @"speaker.wave.2.fill" withConfiguration:cfg] forState:UIControlStateNormal];
    NSString *verb = muted ? @"Unmute" : @"Mute";   // (with the app's name: every row of the Audio menu has such a button)
    self.muteButton.accessibilityLabel = self.baseTitle.length ? [NSString stringWithFormat:@"%@ %@", verb, self.baseTitle] : verb;
}
- (void)muteTapped {
    if (self.sourceMuted) { if (self.onMakeSource) self.onMakeSource(); self.sourceMuted = NO; return; }
    BOOL muted = self.slider.value <= 0.001;
    float newValue;
    if (muted) { newValue = self.preMuteValue > 0.001 ? self.preMuteValue : 1.0; }
    else { self.preMuteValue = self.slider.value; newValue = 0.0; }
    [self.slider setValue:newValue animated:YES];
    [self refreshMuteIcon];
    if (self.onChange) self.onChange(newValue, YES);
}
- (void)sliderChanged {
    if (self.slider.value > 0.001) self.preMuteValue = self.slider.value;
    [self refreshMuteIcon];
    if (self.onChange) self.onChange(self.slider.value, NO);
}
- (void)sliderCommitted {
    if (self.onChange) self.onChange(self.slider.value, YES);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    self.nameLabel.frame = CGRectMake(16.0, 3.0, w - 32.0, 15.0);
    self.muteButton.frame = CGRectMake(12.0, 22.0, 24.0, 22.0);
    self.slider.frame = CGRectMake(42.0, 21.0, w - 42.0 - 16.0, 24.0);
}
@end

// The status bar you see inside an app is a separate copy that lives inside the app
// switcher's rotated content, so adding things at the window root puts them 90 degrees
// off. The view above UIStatusBar_Modern is a full-screen container already oriented
// the way the screen is (for the main status bar window it is the window itself).

// ---- the menu window ----
// Menus used to open inside the window that hosts the status bar: on the Home Screen that is the level-999 status bar window, in an app it
// is an app-level window under MilkyWay's windows, and taps elsewhere on screen never reached the menu's catch-all view there (only the
// Home Screen closed the menu on any tap). Menus now get their own full-screen SpringBoard window, above the app and above MilkyWay's
// windows (level 1040; MilkyWay's are 1033, the Cover Sheet is 1050), hidden except while a menu or dialog is open. It is created a few
// seconds after launch, behind a crash-loop guard, from the same kind of window SpringBoard uses for its own overlays.
#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kMenuWindowLevel = 1040.0;
#endif
static UIWindow *gMenuWindow = nil;
static UIView *gMenuRotator = nil;   // iPadOS 16: the container menus are built in when the menu window is not turned with the screen (see DMMenuHost)
static long gMenuRotatorBuiltForOrientation = 0;   // the orientation DMMenuHost() last hosted a menu for, turned window or not; 0 when none (see DMCloseMenuIfOrientationStale)
static CGSize gMenuBuiltForScreen = {0, 0};         // the screen size at that same moment
// A trackpad's or mouse's scroll into the menu window, and into the native windows' layer, while their container is turned with the screen (16 and
// later): the orientation UIKit turns its delta by, set where each container is turned, 0 while it is not (common/ScrollTurn.h, DMScrollDeltaToFixed).
// Read from any thread.
static _Atomic int gDMMenuScrollTurn = 0;   // (the pinned windows' layer lies by itself: GitHub #22)
// The escape gesture of assistive features (VoiceOver's two-finger scrub, Full Keyboard Access's Escape, Switch Control's): the open menu or dialog
// closes as a tap outside or Esc closes it -- a dialog's own answer to Esc when it has one (kOverlayEscapeKey). Asked of the focused element and then
// of everything above it, so the menu windows (here) and the rows (DMRow) both answer. NO when nothing of ours is open there. (1.3.7, audit M-3)
static const void *kOverlayEscapeKey = &kOverlayEscapeKey;
static BOOL DMOverlayEscape(UIWindow *inWindow) {
    UIView *o = gOverlay;
    if (!o || (inWindow && o.window != inWindow)) return NO;
    dispatch_block_t esc = objc_getAssociatedObject(o, kOverlayEscapeKey);
    DMLog([NSString stringWithFormat:@"[overlay] escape from an assistive feature (%@)", esc ? @"the dialog's own answer" : @"closed"]);
    if (esc) esc(); else DMCloseOverlay();
    return YES;
}
static BOOL DMMenuWindowAXEscape(id self, SEL _cmd) { return DMOverlayEscape((UIWindow *)self); }
static UIView *DMMenuWindowHitTest(id self, SEL _cmd, CGPoint point, UIEvent *event) {
    UIWindow *w = (UIWindow *)self;
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    for (UIView *v in w.subviews) { if (v == gMenuRotator) [candidates addObjectsFromArray:v.subviews]; else [candidates addObject:v]; }
    for (UIView *v in [candidates reverseObjectEnumerator]) {   // only our own overlay takes touches; anything else passes through
        if (v.hidden || v.alpha < 0.01 || !v.userInteractionEnabled) continue;
        if (![NSStringFromClass([v class]) isEqualToString:@"UIControl"]) continue;
        UIView *hit = [v hitTest:[w convertPoint:point toView:v] withEvent:event];
        if (hit) return hit;
    }
    return nil;
}
// `-[UIApplication statusBarOrientation]` is SpringBoard's own idea of the interface orientation, and it follows whichever scene is frontmost. On
// iPadOS 16 a windowed app's scene is always pinned to orientation 1 (see DMWantedSceneOrientation), so with a window in front it keeps reading
// "portrait" even while the real screen is landscape -- DMFixKeyboardOrientation hit exactly this for the keyboard pill and already works around it
// the same way done here: the screen's own shape (from UIScreen, which does track the real rotation) decides landscape vs portrait, and only which
// landscape (left or right) needs the device's raw orientation to tell apart. Without this, DMMenuHost below could pick the wrong turn (or none) for
// its rotated container depending on whether a window happened to be frontmost when a menu was opened -- menus fine in one orientation, hidden or
// sideways in the other, "fixing itself" whenever the frontmost scene's own orientation happened to catch up. Read-only: two public getters.
//
// LIVE-CONFIRMED ROOT CAUSE (2026-09-23) of the menu sometimes opening at a wrong/"random" spot, or not visibly at all, on repeated opens even with
// no menu-code change in between: the UIDevice fallback below used to read `[UIDevice currentDevice].orientation == UIDeviceOrientationLandscapeRight
// ? 3 : 4` -- i.e. it treated EVERY non-LandscapeRight reading as LandscapeLeft. But UIDeviceOrientation also reports FaceUp/FaceDown/Unknown whenever
// the accelerometer can't tell left from right, which is exactly what happens whenever the iPad is close to flat -- the normal way to use this tweak's
// own windowed multitasking with an attached hardware keyboard, sitting low on a desk or in a low-angle stand. Every one of those ambiguous readings
// silently forced orientation 4, independent of which landscape direction the screen was actually, visibly showing, so a menu opened while the device
// was lying flat could rotate the wrong way (appearing off in an unrelated spot, or effectively off-screen) even though nothing about the physical
// screen orientation had changed -- and it would look "fixed" again as soon as a later attempt happened to catch the accelerometer at a confident
// tilt. The real fix is not a guess but memory: keep the last direction that WAS read with confidence (a real LandscapeLeft/LandscapeRight reading, or
// a real landscape `statusBarOrientation`) and keep using it while the live reading is ambiguous, instead of defaulting blind.
static long gLastConfidentLandscapeOrientation = 3;   // 3 or 4; see the comment above
// Which landscape the SCREEN is in (3 / 4), or 0 when nothing says so with confidence. Keyboard Phase fix (iPad 2, iOS 16, 2026-09-24): the old
// fallback read the device's orientation the wrong way round -- UIDeviceOrientationLandscapeLeft (3) IS UIInterfaceOrientationLandscapeRight (3), the
// numbers are equal (UIApplication.h) -- and with the rotation lock on, the device can lie in the other landscape than the screen anyway. After a
// respring in landscape (statusBarOrientation still reads 1 then) this turned the window layer upside down (DMAerial5CheckWindowTurn "fixed" Aerial's
// right turn into the wrong one). SpringBoard's activeInterfaceOrientation is the screen's real one (verified: 3 while the fallback said 4), so it
// comes first; the device's reading, now mapped 1:1, only when that gives no landscape.
static long DMLandscapeSide(void) {
    id app = [UIApplication sharedApplication];
    SEL aio = NSSelectorFromString(@"activeInterfaceOrientation");
    long a = [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : 0;
    if (a == 3 || a == 4) return a;
    UIDeviceOrientation d = [UIDevice currentDevice].orientation;
    if (d == UIDeviceOrientationLandscapeLeft) return 3;    // (= UIInterfaceOrientationLandscapeRight)
    if (d == UIDeviceOrientationLandscapeRight) return 4;   // (= UIInterfaceOrientationLandscapeLeft)
    return 0;
}
static long DMRealInterfaceOrientation(void) {
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL landscapeScreen = screen.width > screen.height;
    if (landscapeScreen && o != 3 && o != 4) {
        long l = DMLandscapeSide();
        if (l == 3 || l == 4) o = gLastConfidentLandscapeOrientation = l;
        else o = gLastConfidentLandscapeOrientation;   // FaceUp/FaceDown/Unknown/etc: no left/right info -- keep the last confirmed direction, don't guess
    } else if (!landscapeScreen && o != 1 && o != 2) {
        o = 1;
    } else if (o == 3 || o == 4) {
        gLastConfidentLandscapeOrientation = o;   // statusBarOrientation itself gave a confident landscape reading -- remember it too
    }
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static long lastLogged = -999;
        if (o != lastLogged) {
            lastLogged = o;
            DMLog([NSString stringWithFormat:@"[orientation] resolved %ld (statusBarOrientation raw, device raw %ld, screen %@)", o, (long)[UIDevice currentDevice].orientation, NSStringFromCGSize(screen)]);
        }
    }
    return o;
}
// The width a menu in our menu window must stay inside (layering audit F3: the right-edge clamp was iPadOS 16 only, and on the M1 the SSH/VPN
// menus ran off the screen). iPadOS 16: the host's own width (the rotator has the screen's shape). iPadOS 15: the screen's, because the window
// may still have its old portrait bounds while hidden (it turns itself once shown), see DMMenuHost.
static CGFloat DMMenuHostWidth(UIView *host) {
    if (DMIsExtMenuHost(host)) return host.bounds.size.width;   // (an external display's menu window: that display's width)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return [UIScreen mainScreen].bounds.size.width;
    return host.bounds.size.width;
}
static BOOL DMIsMenuWindowHost(UIView *host) { return host == gMenuRotator || host == gMenuWindow || DMIsExtMenuHost(host); }   // (our menu windows: a menu is kept on the screen)
// Where a menu of width w hangs under its title (`anchor`, in the host's coordinates): its left edge 4 pt in from the title's, kept 6 pt inside the
// screen. In a right-to-left language (the bar mirrored, DMBarRTL) a Mac's menus hang from their title's right edge instead: the right edges line up.
static CGFloat DMMenuOriginX(UIView *fg, UIView *host, CGRect anchor, CGFloat w) {
    BOOL clamp = DMIsMenuWindowHost(host);
    if (DMBarRTL(fg)) {
        CGFloat hostW = clamp ? DMMenuHostWidth(host) : host.bounds.size.width;
        return MAX(6.0, MIN(CGRectGetMaxX(anchor) - 4.0 - w, hostW - w - 6.0));
    }
    CGFloat x = MAX(6.0, anchor.origin.x + 4.0);
    if (clamp) x = MAX(6.0, MIN(x, DMMenuHostWidth(host) - w - 6.0));   // (a title near the right end: the menu stays on the screen, like macOS)
    return x;
}
// The view menus are built in. On iPadOS 15 the menu window turns with the screen (its bounds become 1194 x 834 in landscape) and is used as it is.
// On iPadOS 16 it stays portrait-sized while the scene is turned: its content is shown turned, and positions converted from the screen come out in
// its portrait space, but a menu built in it would be sideways and mostly off the screen. So there menus are built inside a container that has the
// screen's shape and is turned back, which makes its own coordinates the screen's again.
static void DMCreateMenuWindow(void);
static UIView *DMMenuHost(void) {
    // (layering audit F10: menus opened in the first 6 s after a respring, before the scheduled creation, took the old host and could open far
    // from their title on the iPad 2; the window is now made on the first menu instead. The crash-loop guard in DMCreateMenuWindow still applies.)
    if (!gMenuWindow && !DMCtorSkip("menuwin")) DMCreateMenuWindow();
    if (!gMenuWindow) return nil;
    // iPadOS 15: the window turns itself, and while it is hidden its bounds are still the old (portrait) ones, which must not be mistaken for a mismatch.
    // The screen size is still recorded (layering audit F3): a turn to the other shape closes the open menu (DMCloseMenuIfOrientationStale), like on 16.
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) {
        gMenuBuiltForScreen = [UIScreen mainScreen].bounds.size;
        gMenuRotatorBuiltForOrientation = DMRealInterfaceOrientation();
        return gMenuWindow;
    }
    CGSize screen = [UIScreen mainScreen].bounds.size, win = gMenuWindow.bounds.size;
    BOOL turned = fabs(win.width - screen.width) > 1.0 && fabs(win.width - screen.height) < 1.0 && fabs(win.height - screen.width) < 1.0;
    long orientation = DMRealInterfaceOrientation();
    CGFloat angle = (orientation == 3 || orientation == 4) ? M_PI_2 : M_PI;   // fallback: the old guess (see below)
    {   // How this window's own space really lies on the screen (UIKit knows it). Upside down the window has the screen's shape but is turned 180 deg,
        // which the size test above cannot see: the menu was drawn upside down out of view (verified 2026-09-24, iPad 2, orientation 2).
        id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
        CGPoint o = [gMenuWindow convertPoint:CGPointZero toCoordinateSpace:scr], x = [gMenuWindow convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
        CGFloat dx = x.x - o.x, dy = x.y - o.y;
        if (hypot(dx, dy) > 50.0) { angle = -round(atan2(dy, dx) / M_PI_2) * M_PI_2; turned = fabs(angle) > 0.01; }
    }
    gMenuRotatorBuiltForOrientation = orientation;
    gMenuBuiltForScreen = screen;
    if (!turned) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[menuhost] screen %@ win %@ orientation %ld: window not turned, used as it is", NSStringFromCGSize(screen), NSStringFromCGSize(win), orientation]);
        if (gMenuRotator && !gMenuRotator.subviews.count) [gMenuRotator removeFromSuperview];
        atomic_store(&gDMMenuScrollTurn, 0);   // (the window's own orientation is the menus': a scroll is UIKit's as it is)
        return gMenuWindow;
    }
    if (!gMenuRotator) { gMenuRotator = [UIView new]; gMenuRotator.backgroundColor = [UIColor clearColor]; }
    if (gMenuRotator.superview != gMenuWindow) [gMenuWindow addSubview:gMenuRotator];
    gMenuRotator.transform = CGAffineTransformIdentity;
    gMenuRotator.bounds = CGRectMake(0, 0, screen.width, screen.height);
    // The pivot for the rotation is the window's own true centre, (win.width/2, win.height/2) -- NOT (win.height/2, win.height/2) as an earlier pass
    // here used. That version came from an empirical screenshot check that only confirmed the rotated content was upright and roughly on screen, not
    // that it was pixel-exact: using win.height for BOTH x and y put the pivot's x off by (win.height - win.width) / 2 = (1024 - 768) / 2 = 128pt on
    // this device, verified live via the [menuhost] log below (rotator frame came out {128, 0, 768, 1024} against a 768x1024 window -- 128pt of the
    // rotator, and everything drawn near its edge, was pushed outside the window's own bounds on one side and clipped, which is exactly the top few
    // menu rows the owner reported clipping). The window's bounds ARE reliable for this (unlike its `frame`, per the note above this function): once
    // "turned" is true, win.width/win.height are the two screen dimensions swapped (win.height == screen.width, win.width == screen.height -- that
    // is what "turned" means), so the window's own true centre is exactly where the rotated screen-shaped content needs to sit to end up flush with
    // the window's edges again after the 90-degree turn. Confirmed by the math: with a true centre pivot the rotator's frame comes out {0, 0,
    // win.width, win.height} -- exactly filling the window, on both landscape directions (the frame-size math is the same ±90 degrees either way).
    gMenuRotator.center = CGPointMake(win.width / 2.0, win.height / 2.0);
    // LIVE-CONFIRMED FIX (2026-09-23): this used to be `orientation == 3 ? -M_PI_2 : (orientation == 4 ? M_PI_2 : M_PI)` -- opposite signs for the two
    // landscape directions, on the (reasonable-looking, but wrong for this particular window role) assumption that the OS's own automatic turn of
    // gMenuWindow's content mirrors between them the way it would for an ordinary window. Directly tested both directions with a clean, ground-truth
    // method (force each orientation via SBOrientationLockManager, screenshot, and check whether the SYSTEM's own content -- icons/dock/status bar,
    // nothing this file draws -- needed any correction to look upright, then compare that to how our own menu came out in that same, unprocessed
    // frame): orientation 4 (+M_PI_2) was already correct. Orientation 3 was NOT -- system content was upright with zero correction needed, but our
    // Edit menu came out upside down and in the opposite corner in that same frame, a 180-degree discrepancy from swapping -M_PI_2 for +M_PI_2. This
    // is very likely what the owner actually saw and reported as "the iPad is stuck displaying upside down": not a system-level stuck rotation (confirmed
    // separately via SBOrientationLockManager's own state -- effectivelyLocked was NO, nothing was actually stuck), but our OWN menu rendering upside
    // down for this specific orientation, on a real device that had just rotated into it. Both directions now use the same +M_PI_2; re-verified live
    // after the change (see the coordinator report) with the same forced-orientation, screenshot-based method for both directions before trusting it.
    // The turn is measured, not assumed: UIKit knows how this portrait-sized window's space lies on the screen (verified 2026-09-24 on iPad 2 with
    // the screen really turned from code: window x-axis runs UP the screen in orientation 3, DOWN in 4, right-to-left in 2), and the rotator must
    // undo exactly that. The fixed +90 deg used before was right in 3 but drew menus upside down in the opposite corner in 4 (raw capture).
    gMenuRotator.transform = CGAffineTransformMakeRotation(angle);
    atomic_store(&gDMMenuScrollTurn, MSBDScrollTurnOrientation(angle));   // (a trackpad's scroll in the menus is turned as they are shown: DMScrollDeltaToFixed)
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[menuhost] screen %@ win %@ orientation %ld rotator frame %@", NSStringFromCGSize(screen), NSStringFromCGSize(win), orientation, NSStringFromCGRect(gMenuRotator.frame)]);
    return gMenuRotator;
}
// `[view convertRect:rect toView:host]` is unreliable when host is gMenuRotator: gMenuWindow, its superview, is a SBMainScreenActiveInterfaceOrientationWindow
// that stays at its own native (portrait) frame/bounds on iPadOS 16 no matter how the screen is actually turned (see DMMenuHost above), so it does not tell
// UIKit's normal cross-window geometry math -- which trusts every window's frame to be its true place in one shared screen space -- where it really is; a
// button's position converted straight into it comes out wrong (off in the screen by roughly a half turn, verified live: a button near the screen's top
// left converted to something near the opposite corner). The rotator's own local space is deliberately built to equal the screen's (see DMMenuHost's
// comment on it), so going through the button's OWN window instead -- which does track the real rotation, confirmed via its frame matching the live screen
// size -- and using that rect as is amounts to the same thing without that unreliable hop.
//
// iPad 2 bug fix (2026-09-24, "menus float at a random place"): the shortcut above (the button's own window = the screen) only holds for a status bar
// copy whose window turns with the screen (UIStatusBarWindow: Home Screen, windows in front). With a FULL-SCREEN app in front, the copy that takes the
// tap lives in SBMainSwitcherWindow, which stays portrait-sized (768 x 1024) in landscape and turns its content inside: the Go title at screen
// {180, 0, 32, 20} came out as the native rect {748, 180, 20, 32}, so every menu opened ~570 pt right and ~190 pt down, next to the Home button
// (live capture, orientation 3). The title's place on the screen now comes from UIKit's screen coordinate space (which knows how each window lies on
// the screen -- DMMenuHost measures the menu window's turn the same way); the rotator's space IS the screen's, and the unturned menu window's too.
// iPadOS 15 keeps the old path (there the menu window turns itself and convertRect:toView: is right).
static CGRect DMTitleRectOnScreen(UIView *view, CGRect rect) {
    return [view convertRect:rect toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
}
static CGRect DMConvertToHost(UIView *view, CGRect rect, UIView *host) {
    if (DMIsExtMenuHost(host)) return [view convertRect:rect toView:host];   // (the TV's own menu window and status bar copy: one screen, never turned)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16 && gMenuWindow && (host == gMenuRotator || host == gMenuWindow)) {
        CGRect s = DMTitleRectOnScreen(view, rect);
        if (host == gMenuRotator) return s;   // (built to be the screen's own space)
        return [host convertRect:s fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    }
    if (host == gMenuRotator) return [view convertRect:rect toView:view.window];
    return [view convertRect:rect toView:host];
}
// One line per opened menu (debug flag only): where the title and the menu really are on the screen, which status bar copy and host were used, and
// every orientation reading -- the evidence line for menu placement. The menu must hang directly under its title: menu.x == title.x + 4 (or 6 at the
// left edge; in a right-to-left language menu.maxX == title.maxX - 4), menu.y == title.maxY + 2, fully on the screen.
static int gMenuCheckPass = 0, gMenuCheckFail = 0;   // counted by the menucheck trigger
static void DMLogMenuGeometry(NSString *what, UIView *fg, UIButton *btn, UIView *host, UIView *panel) {
    if (!DMTestFlag("/tmp/macstatusbar-debug") || !panel) return;
    if (DMIsExtMenuHost(host)) {   // (a menu on an external display: its own screen, not the iPad's)
        CGRect t = DMConvertToHost(fg, btn.frame, host), m = panel.frame;
        BOOL ok = CGRectContainsRect(CGRectInset(host.bounds, -0.5, -0.5), m) && fabs(m.origin.y - (CGRectGetMaxY(t) + 2.0)) < 1.5;
        DMLog([NSString stringWithFormat:@"[menugeo] %@ %@ on the external display: title %@ menu %@ window %@ scene screen %@", ok ? @"PASS" : @"FAIL", what,
               NSStringFromCGRect(t), NSStringFromCGRect(m), NSStringFromCGRect(host.bounds), NSStringFromCGRect(DMExternalScreenOf(host).bounds)]);
        if (ok) gMenuCheckPass++; else gMenuCheckFail++;
        return;
    }
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGRect title = DMTitleRectOnScreen(fg, btn.frame), menu = [panel convertRect:panel.bounds toCoordinateSpace:scr], scrB = [UIScreen mainScreen].bounds;
    CGRect oldAnchor = [fg convertRect:btn.frame toView:fg.window];
    id app = [UIApplication sharedApplication];
    SEL aio = NSSelectorFromString(@"activeInterfaceOrientation");
    long active = [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : -1;
    long sbo = ((long (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"statusBarOrientation"));
    CGFloat ex = MAX(6.0, MIN(MAX(6.0, title.origin.x + 4.0), scrB.size.width - menu.size.width - 6.0)), ey = CGRectGetMaxY(title) + 2.0;
    if (DMBarRTL(fg)) ex = MAX(6.0, MIN(CGRectGetMaxX(title) - 4.0 - menu.size.width, scrB.size.width - menu.size.width - 6.0));   // (right-to-left: the right edges line up, DMMenuOriginX)
    BOOL ok = fabs(menu.origin.x - ex) < 1.5 && fabs(menu.origin.y - ey) < 1.5 && CGRectContainsRect(CGRectInset(scrB, -0.5, -0.5), menu) && title.origin.y < 40.0;
    DMLog([NSString stringWithFormat:@"[menugeo] %@ %@: title %@ menu %@ expected origin {%.1f, %.1f} screen %@ | copy in %@ (frame %@ bounds %@) host %@ | orientation resolved %ld built %ld active %ld statusBar %ld device %ld | old anchor %@ | fg ty %.1f",
           ok ? @"PASS" : @"FAIL", what, NSStringFromCGRect(title), NSStringFromCGRect(menu), ex, ey, NSStringFromCGSize(scrB.size),
           NSStringFromClass([fg.window class]), NSStringFromCGRect(fg.window.frame), NSStringFromCGSize(fg.window.bounds.size),
           host == gMenuRotator ? @"rotator" : (host == gMenuWindow ? @"menu window" : NSStringFromClass([host class])),
           DMRealInterfaceOrientation(), gMenuRotatorBuiltForOrientation, active, sbo, (long)[UIDevice currentDevice].orientation,
           NSStringFromCGRect(oldAnchor), [fg convertRect:fg.bounds toCoordinateSpace:scr].origin.y]);
    if (ok) gMenuCheckPass++; else gMenuCheckFail++;
}
static void DMCreateMenuWindow(void) {
    if (gMenuWindow) return;
    static BOOL waiting = NO;   // (a creation already waits for the guard to age: the first menu opening meanwhile uses the old host)
    if (waiting) return;
    const char *guardPath = "/tmp/macstatusbar-menuwindow-guard";
    // The guard protects against a crash loop: it exists from the moment the window is made until 10 s later. If SpringBoard restarted in
    // between (a crash, or several quick resprings while testing) it is still there. It used to stay forever, which left menus without
    // their orientation-aware window (menus stuck in portrait, only an edge visible in landscape). Now it only counts while it is recent:
    // an old guard is stale and ignored, and a recent one delays the window until it has aged instead of giving up.
    struct stat st;
    if (stat(guardPath, &st) == 0) {
        double age = difftime(time(NULL), st.st_mtime);
        if (age < 45.0) {
            DMLog([NSString stringWithFormat:@"[menuwindow] the previous start ended %.0f s ago before it finished: waiting a little before making the menu window", age]);
            waiting = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((46.0 - age) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ waiting = NO; DMCreateMenuWindow(); });
            return;
        }
        unlink(guardPath);   // stale
    }
    FILE *g = fopen(guardPath, "w"); if (g) fclose(g);
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
        if (!base || ![base instancesRespondToSelector:initRole]) { DMLog(@"[menuwindow] the window class or initializer is missing"); return; }
        Class sub = objc_getClass("MSBMenuWindow");
        if (!sub) {
            sub = objc_allocateClassPair(base, "MSBMenuWindow", 0);
            class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMMenuWindowHitTest, "@@:{CGPoint=dd}@");
            class_addMethod(sub, @selector(accessibilityPerformEscape), (IMP)DMMenuWindowAXEscape, "B@:");
            DMScrollTurnWindowClass(sub);   // (a trackpad's scroll in a turned menu: UIKit is told the orientation it is shown in)
            objc_registerClassPair(sub);
        }
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarMenus"); DMSnapInvalidate();
        w.windowLevel = kMenuWindowLevel;
        w.backgroundColor = [UIColor clearColor];
        w.hidden = YES;   // shown only while a menu is open
        gMenuWindow = w;
        // Shown once right away, then hidden again: SpringBoard gives this window the screen's orientation only once it has been shown. Until then
        // a landscape iPad's first menu after a respring was measured in an unturned window and laid out as in portrait, and only the menus after
        // it were right (GitHub #6, iPad Pro 11" on iPadOS 16.0). Empty, it takes no touches (DMMenuWindowHitTest) and draws nothing.
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16 && !DMTestFlag("/tmp/msb-menuwin-noprime")) {
            w.hidden = NO;
            // (0.3 s, not one turn of the main queue: long enough for SpringBoard to turn it; kept shown only while a menu is in it)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gMenuWindow == w && !(gOverlay && gOverlay.window == w)) w.hidden = YES; });
        }
        DMLog([NSString stringWithFormat:@"[menuwindow] created %@ frame %@ level %.0f", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), w.windowLevel]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[menuwindow] exception %@", e]); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(guardPath); DMLog(@"[menuwindow] stable, guard cleared"); });
}

// Our own Control Center's Mac tiles (CCTiles.h, after CCPanel.h, 1.8.0 P3): what the menus' code, the panel and the screen going off tell them,
// and the Audio menu's rows they show on their Sound page (below).
// Rows a menu's builder makes for our own Control Center's pages (CCTiles.h: Wi-Fi, Bluetooth, AirDrop, Sound) close Control Center instead of a
// menu (DMCloseThen), and on the Lock Screen the rows that need Settings or our menu window are greyed (DMRowsHostLocked: a menu never opens there).
enum { kDMRowsHostMenu = 0, kDMRowsHostCC = 1, kDMRowsHostCCLocked = 2 };
static int gDMRowsHost = kDMRowsHostMenu;
static BOOL DMRowsHostLocked(void) { return gDMRowsHost == kDMRowsHostCCLocked; }

// The external display went away (unplugged, or its scene closed): a menu open there closes, and its menu window is let go -- the per-scene layer
// helper's (SceneLayer.h, 1.8.7: the external display's menu window is its first role, its behaviour kept: class, level, hit test, log lines).
static void DMRemoveOverlayNow(void);
// The menu window for the external display a status bar copy is on; nil for the iPad's own screen (and always on iPadOS 15).
static UIWindow *DMExtMenuWindowFor(UIView *fg) {
    if (!DMExternalScreenOf(fg)) return nil;
    UIWindowScene *scene = fg.window.windowScene;
    if (![scene isKindOfClass:[UIWindowScene class]]) return nil;
    gExtMenuWindows = DMSceneLayersOf(@"menu");   // (the role's own list: DMIsExtMenuHost and the others read it)
    return DMSceneLayerInScene(scene, @"menu", kMenuWindowLevel, (DMSceneLayerKind){ "MSBExtMenuWindow", (IMP)DMMenuWindowHitTest, (IMP)DMMenuWindowAXEscape, "extmenu" },
                               ^(NSArray<UIWindow *> *gone) {   // (before its windows go: a menu open there closes)
        UIView *o = gOverlay;
        for (UIWindow *w in gone) if (o && o.window == w) { DMLog(@"[extmenu] the menu's display went away: menu closed"); DMRemoveOverlayNow(); break; }
    });
}
static UIView *DMHostFor(UIView *fg) {
    {   // a status bar copy on an external display: the menu opens on that display (see DMExternalScreenOf)
        UIWindow *ext = DMExtMenuWindowFor(fg);
        if (ext) { gMenuRotatorBuiltForOrientation = 0; return ext; }   // (the iPad turning does not move a menu on the TV: no orientation close)
    }
    if (!gMenuWindow && !DMCtorSkip("menuwin")) DMCreateMenuWindow();   // (made on the first menu if it is not there yet, see DMMenuHost)
    if (gMenuWindow) return DMMenuHost();
    UIView *host = fg.superview.superview.superview;   // fg > _UIStatusBar > UIStatusBar_Modern > host
    // Inside an app the bar copy lives in an app-level window, under MilkyWay's windows. When there are windows, the menu goes into the
    // real status bar window instead (level 999, upright): above the app AND the windows, so the windows can stay where they are.
    UIWindow *bar = DMStatusBarWindow();
    if (bar && fg.window != bar && DMMilkyWayWindowCount() > 0) return bar;
    return host ?: fg.window;
}

// A windowed app's keyboard (Aerial's AerialKeyboardWindow, level 1052) is above our menu window (1040), so the lower rows of a long menu went under
// it (layering audit F11). While a menu is open that keyboard window steps down to just under the menu window (still above the windows, 1033) and
// goes back to its own level when the menu goes. Our menu window is never raised: it must stay under the Cover Sheet (1050). Checked when a menu
// opens or closes and on every tick (Aerial may set its level again). Zetsu's keyboard (1003) is under the menus already.
static __weak UIWindow *gKbLowered = nil;
static CGFloat gKbLoweredFrom = 0;
static void DMMenuKeyboardOrder(void) {
    UIWindow *kb = nil;
    if ((gOverlay && gMenuWindow && !gMenuWindow.hidden) || gMSWOpen) {   // (the Mac Switcher too: its window is just under the menu window)
        for (UIWindow *w in DMAllWindows())
            if (!w.hidden && w.alpha > 0.01 && (w == gKbLowered || w.windowLevel > kMenuWindowLevel) && [NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) { kb = w; break; }
    }
    UIWindow *was = gKbLowered;
    if (was && was != kb) {
        if (was.windowLevel < kMenuWindowLevel) was.windowLevel = gKbLoweredFrom;
        gKbLowered = nil;
        DMLog([NSString stringWithFormat:@"[overlay] windowed app's keyboard back to level %.0f", gKbLoweredFrom]);
    }
    if (!kb) return;
    if (kb != was) { gKbLoweredFrom = kb.windowLevel; gKbLowered = kb; DMLog([NSString stringWithFormat:@"[overlay] a menu is open: windowed app's keyboard from level %.0f to under the menu", gKbLoweredFrom]); }
    if (kb.windowLevel != kMenuWindowLevel - 1.0) kb.windowLevel = kMenuWindowLevel - 1.0;
}
// ---- Esc closes our menus and dialogs (a hardware keyboard), as on a Mac ----
// Keys go to whatever has the keyboard focus -- with an app in front, the app: Esc went there and the Apple menu stayed open (17.5.1, 24 Oct). While a
// menu or dialog is open in our menu window SpringBoard holds the keyboard focus (the Mac Switcher's way, DMMSWFocus: the iPadOS 16+ call or the
// iPadOS 15 one, whichever exists), and gives it back when it goes; SpringBoard's own key handler then closes it -- a dialog with an Esc answer of its
// own (Fit's question: No Fit) answers that (DMOverlayEscape). Only with a hardware keyboard attached.
static id gOverlayFocusLock;
// SpringBoard takes the keyboard focus for one of its windows (the returned lock gives it back: -invalidate), whichever way this iPadOS has
// (common/FocusLock.h: 15 / 16-17 with a string reason, 18 with a typed SBKeyboardFocusLockReason). Anything missing or of another shape: nil.
static id DMSpringBoardFocusLock(UIWindow *w, NSString *why) {
    return w ? MSBDFocusLock(w.windowScene, why, NULL) : nil;
}
// iPadOS 18+: the typed focus lock is there (common/FocusLock.h MSBDFocusLock18Ready, class lookups only). The Mac Switcher (DMMSWOSOK), the Wi-Fi
// menu (DMWiFiOSOK) and the desktop (DMDesktopPrefOn) go on on 18+ only with it; 15-17 never ask. Checked once per start; the verdict is kept for
// Settings per iPadOS build (common/DesktopCheck.h MSBDFocusLockVerdict), which offers their switches on 18 unless it failed.
static BOOL DMFocusLock18OK(void) {
    static int ok = -1;
    if (ok >= 0) return ok == 1;
    ok = MSBDFocusLock18Ready() ? 1 : 0;
    DMLog([NSString stringWithFormat:@"[focus] iPadOS %ld: SpringBoard's typed keyboard focus lock %@", (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion,
        ok ? @"is there: the Mac Switcher, the Wi-Fi menu and the desktop can take the keys" : @"is NOT as expected here: the Mac Switcher, the Wi-Fi menu and the desktop stay off"]);
    NSDictionary *v = @{ @"build": MSBDOSBuild() ?: @"", @"ok": @(ok == 1) };
    CFPreferencesSetValue(MSBD_FOCUSLOCK_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return ok == 1;
}
static void DMOverlayFocus(BOOL take, UIWindow *w) {
    if (!take) {
        id l = gOverlayFocusLock; gOverlayFocusLock = nil;
        MSBDFocusUnlock(l);
        return;
    }
    if (gOverlayFocusLock || !w || !DMHardwareKeyboardAttached()) return;
    gOverlayFocusLock = DMSpringBoardFocusLock(w, @"MacStatusBar menu");
    static int told = 0; if (told++ < 3 || DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] keyboard focus to SpringBoard while open: %@", gOverlayFocusLock ? NSStringFromClass([gOverlayFocusLock class]) : @"no lock"]);
}
// ---- the menu bar's menus leave the keys with the app, as on a Mac (1.7.9) ----
// The lock above takes the keyboard focus from the app in front, and iPadOS then turns the app's keyboard focus off (its scene is no longer the target
// of the keyboard's deferring environment): its focused item -- the selected row of Settings' sidebar -- took the unfocused look while a menu was
// open, and each switch from one menu to the next (DMRemoveOverlayNow, then the next menu's lock) gave the focus back for a moment: the row flickered
// (KT, A12Z 18.5, Settings in a Stage Manager window). A Mac's menu bar leaves its app active. So a menu of the bar leaves the focus with the app
// when the app reads the menu's keys itself -- its MacAppBridge says so per process (common/MenuKeys.h) --: SpringBoard publishes a lease while
// the menu is open, and the bridge gives the menu the keys that would reach the app (Esc closes it, MSBD_MENU_ESC; the rest do nothing, as with
// the lock). SpringBoard holding the keys itself (the Home Screen, Finder, Spotlight), an app without the bridge (the recovery apps: the loader
// keeps our parts out of them), an assistive feature that moves through the menu (DMAXRunning) and the dialogs keep the lock. Debug
// /tmp/msb-menulock: the lock for menus too (before).
static BOOL gMenuKeysInApp = NO;           // (the open menu's keys are read by the app's MacAppBridge)
static NSString *gMenuKeysApp = nil;       // (which app: for the log)
static NSTimer *gMenuKeysRenew = nil;      // (renews the lease while the menu is open)
static void DMMenuKeysPublish(uint64_t stamp) {
    static int token = 0;
    if (!token && notify_register_check(MSBD_MENU_KEYS_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    if (token) notify_set_state(token, stamp);
}
static double DMMenuKeysNowMs(void) { return CFAbsoluteTimeGetCurrent() * 1000.0; }
// The app holding the keyboard (SpringBoard's focus controller, the 15-18 call -externalSceneWithFocus), when its MacAppBridge reads the keys: the
// bridge's published pid is that app's process. nil when SpringBoard has the keys, the scene cannot be named, or the app has no bridge.
static NSString *DMMenuKeysReader(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-menulock")) return nil;
#endif
    id kfc = DMKeyboardFocusController();
    id scene = MSBDFocusHas(kfc, NSSelectorFromString(@"externalSceneWithFocus"), @"@@:") ? DMCall(kfc, @"externalSceneWithFocus") : nil;
    NSString *bundle = DMBundleOfSceneID(scene);
    if (!bundle.length) return nil;
    id ps = DMCall(DMAppForBundle(bundle), @"processState");
    SEL pidSel = NSSelectorFromString(@"pid");
    int pid = MSBDFocusHas(ps, pidSel, @"i@:") ? ((int (*)(id, SEL))objc_msgSend)(ps, pidSel) : 0;
    if (pid <= 0) return nil;
    uint32_t hash = 2166136261u; for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[96]; snprintf(name, sizeof name, MSBD_BRIDGE_KEYS_FMT, hash);
    int token = 0; uint64_t bridgePid = 0;
    if (notify_register_check(name, &token) != NOTIFY_STATUS_OK) return nil;
    notify_get_state(token, &bridgePid);
    notify_cancel(token);
    return bridgePid == (uint64_t)pid ? bundle : nil;
}
static void DMMenuKeysEnd(void) {
    if (!gMenuKeysInApp) return;
    gMenuKeysInApp = NO;
    [gMenuKeysRenew invalidate]; gMenuKeysRenew = nil;
    DMMenuKeysPublish(0);
    if (DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] menu keys back to %@", gMenuKeysApp]);
}
// A menu of the bar opens (DMMakeOverlayFor): YES when its keys are left with the app (the lease is out); NO = take the lock as for any overlay.
static BOOL DMMenuKeysBegin(void) {
    DMMenuKeysEnd();
    if (!DMHardwareKeyboardAttached()) return NO;   // (no keys to route: no lock either, as before)
    if (DMAXRunning()) return NO;   // (VoiceOver, Switch Control, Full Keyboard Access: they move through the menu with the keys, so SpringBoard holds them)
    NSString *app = DMMenuKeysReader();
    if (!app) return NO;
    gMenuKeysInApp = YES; gMenuKeysApp = app;
    DMMenuKeysPublish(MSBDMenuKeysStamp(DMMenuKeysNowMs()));
    gMenuKeysRenew = [NSTimer timerWithTimeInterval:kMSBDMenuKeysRenewMs / 1000.0 repeats:YES block:^(NSTimer *t) {
        if (gMenuKeysInApp && gOverlay) DMMenuKeysPublish(MSBDMenuKeysStamp(DMMenuKeysNowMs())); else DMMenuKeysEnd();
    }];
    [[NSRunLoop mainRunLoop] addTimer:gMenuKeysRenew forMode:NSRunLoopCommonModes];
    DM_FEATURE_MARK("menu-keys-in-app");
    static int told = 0; if (told++ < 3 || DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] menu open: the keyboard stays with %@ (its MacAppBridge gives the menu the keys)", app]);
    return YES;
}
static void (*o_OverlayPressesBegan)(id, SEL, NSSet *, UIPressesEvent *);
static void DMOverlayPressesBegan(id self, SEL _cmd, NSSet<UIPress *> *presses, UIPressesEvent *event) {
    // (the Dock's Downloads panel holds the keys while it is open, dock/Downloads.m -holdKeys:: its Esc is here too, not only in the native
    //  windows' hook, which is there only while Finder is on)
    if (DMDownloadsPanelTakesEsc(presses)) return;
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccint-keys")) for (UIPress *p in presses) DMLog(DMKeyLogHides(p) ? @"[keys] SpringBoard -pressesBegan: a typed key (a text input has the typing)" : [NSString stringWithFormat:@"[keys] SpringBoard -pressesBegan: key 0x%lx mods 0x%lx (menu %d, Control Center up %d)", (long)p.key.keyCode, (long)p.key.modifierFlags, gOverlay != nil, DMControlCenterActive()]);
#endif
    if (gOverlay) for (UIPress *p in presses) if (p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) { DM_FEATURE_MARK("esc-closes-menus"); DMLog(@"[overlay] Esc: closed"); DMOverlayEscape(nil); return; }
    if (!gOverlay && DMDispPanelEscape(presses)) return;
    if (!gOverlay && DMCCPanelEscape(presses)) return;
    if (!gOverlay && DMCC18PanelEscape(presses)) return;
    if (!gOverlay && DMRStripKeys(presses)) return;
    if (DMSpringBoardTakesCmdQPresses(presses)) return;
    o_OverlayPressesBegan(self, _cmd, presses, event);
}
static void DMInstallOverlayEsc(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard"); SEL s = @selector(pressesBegan:withEvent:);
    if (sb && class_getInstanceMethod(sb, s)) MSHookMessageEx(sb, s, (IMP)DMOverlayPressesBegan, (IMP *)&o_OverlayPressesBegan);
    static int appEsc = 0;   // (Esc in the app while a menu of the bar has its keys: DMMenuKeysBegin)
    notify_register_dispatch(MSBD_MENU_ESC, &appEsc, dispatch_get_main_queue(), ^(int t) {
        if (!gMenuKeysInApp || !gOverlay) return;
        DM_FEATURE_MARK("menu-esc-in-app");
        DMLog([NSString stringWithFormat:@"[overlay] Esc in %@: closed", gMenuKeysApp]);
        DMOverlayEscape(nil);
    });
}
// The menu window also carries the picture of a Finder drag that starts outside a Finder window -- the desktop's icons, the Dock's Downloads
// stack (Finder.h DMFDTileHost) --, so a menu going hides it only when no such picture rides in it: a desktop icon dragged on from a hold whose
// menu then closed lost its picture to that close, 0.12 s in, and showed nothing until the drop (KT, 1.7.7 item 6).
static void DMRemoveOverlayNow(void) {
    DMTodayGiveBack(@"another menu or dialog");
    DMWiFiMenuGone(@"removed");   // (the Wi-Fi menu's scan stops with it)
    DMBattMenuGone(@"removed");   // (the battery menu's refresh too)
    DMAirPodsMenuGone(@"removed");   // (and the AirPods menu's state)
    DMLAMenuGone(@"removed");     // (a Live Activity's card too)
    UIView *o = gOverlay;
    if (o) DMLog(@"[overlay] removed immediately");
#if DEBUG
    if (o && DMTestFlag("/tmp/msb-grwatch")) { NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 8; i++) DMSymbolize(ret[i].unsignedLongLongValue); }
#endif
    gOverlay = nil;
    DMMenuSizeTakeScreen(nil);   // (1.8.7: the next menu takes its own bar's size)
    DMOverlayFocus(NO, nil);
    DMMenuKeysEnd();
    gPill.hidden = YES;
    DMAMOverlayGone();   // (the app's titles that waited under it are laid out at the end of this turn: kept still if the next menu opens in it -- F-7)
    [o removeFromSuperview];
    if (gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;
    DMHideExtMenuWindows();
    DMApplyWindowLevel();
    DMMenuKeyboardOrder();
}

static void DMCloseOverlay(void) {
    DMTodayGiveBack(@"closed");
    DMWiFiMenuGone(@"closed");   // (the Wi-Fi menu's scan stops with it; also the screen going off, DMCloseOverlaysForScreenOff)
    DMBattMenuGone(@"closed");
    DMAirPodsMenuGone(@"closed");
    DMLAMenuGone(@"closed");
    UIView *o = gOverlay;
    DMLog([NSString stringWithFormat:@"[overlay] close requested (overlay %@)", o ? @"present" : @"already gone"]);
    gOverlay = nil;
    DMMenuSizeTakeScreen(nil);   // (1.8.7: the next menu takes its own bar's size)
    DMOverlayFocus(NO, nil);
    DMMenuKeysEnd();
    gPill.hidden = YES;
    DMAMOverlayGone();   // (the app's titles that waited under it are laid out now -- F-7)
    if (!o) return;
    o.userInteractionEnabled = NO;   // stop intercepting touches immediately
    // (assistive features: out of the fading menu at once; VoiceOver then picks the screen's element itself -- the app's, or the Home Screen's. A
    //  focus request for the menu title in the status bar is not taken there, as the menu closes or after its window is gone: iPadOS 15, VoiceOver
    //  on, device test 5 Oct; the bar is reached by touch. 1.3.7, audit M-3)
    o.accessibilityViewIsModal = NO; o.accessibilityElementsHidden = YES;
    [UIView animateWithDuration:0.12 animations:^{ o.alpha = 0.0; }
                     completion:^(BOOL finished) { [o removeFromSuperview]; if (!gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES; if (!gOverlay) DMHideExtMenuWindows(); DMApplyWindowLevel(); }];
    DMMenuKeyboardOrder();   // (a windowed app's keyboard lowered under the menu goes back up at once)
}
// A switcher opens: ours (the Mac Switcher, MacSwitcher.h DMMSWOpenNow: every way it opens ends there) or iPadOS's App Switcher (the tick's close,
// below). Every menu of ours goes, as opening Mission Control closes an open menu on a Mac: the open menu, panel or question with the one close
// Control Center and the Cover Sheet use (DMCloseOverlay: the bar's menus, Finder's item menus, a note's, the Downloads stack's item menu...), and
// the Dock's Downloads stack panel with it (dock/Downloads.m MSBDDownloadsPanelSwitcherClose, its own close; found with dlsym, as its Esc is:
// without the Dock part, nothing more). Before (1.8.8.2 B71) only iPadOS's system UI closed a menu: the Mac Switcher, opened by keys or the Home
// button without a touch, left it drawn over its view and still open after Esc or Home had closed the view, and the stack's panel under it.
// YES: something was open (a picture of the screen taken now still shows it fading). Out of line: its own range in the release crash map.
__attribute__((noinline)) static BOOL DMCloseMenusForSwitcher(NSString *which) {
    if (DMTestFlag("/tmp/msb-overlay-keep")) return NO;   // (debug: tests keep menus over system UI, the switchers too)
    BOOL menu = gOverlay != nil;
    if (menu) {
        DM_FEATURE_MARK("switcher-closes-menus");
        DMLog([NSString stringWithFormat:@"[overlay] %@ came up while a menu or question was open: closed", which]);
        DMCloseOverlay();
    }
    static BOOL (*stack)(const char *) = NULL;
    if (!stack) stack = (BOOL (*)(const char *))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelSwitcherClose");   // (the Dock part may load later, or not at all)
    BOOL panel = stack && stack(which.UTF8String);
    return menu || panel;
}
// Something of ours a picture of the screen taken now would keep: a menu, panel or question (gOverlay), or the Dock's Downloads stack panel
// (dock/Downloads.m MSBDDownloadsPanelShown, found with dlsym as its close is: without the Dock part, the menus alone). Read as a gesture that may
// open the Mac Switcher begins (MacSwitcher.h: its picture of the screen is not kept for the view then, 1.8.8.2 B71 review). Nothing changes.
// Debug /tmp/msb-overlay-keep: NO, as the switchers' close above keeps them (before). Out of line: its own range in the release crash map.
__attribute__((noinline)) static BOOL DMMenusOfOursShown(void) {
    if (DMTestFlag("/tmp/msb-overlay-keep")) return NO;
    if (gOverlay) return YES;
    static BOOL (*shown)(void) = NULL;
    if (!shown) shown = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelShown");   // (the Dock part may load later, or not at all)
    return shown && shown();
}
// iPadOS's App Switcher on its way -- a switcher transition to it, environment mode 2 (SpringBoard's transition event, the hook above: a gesture, the
// Home button's double press, Show App Switcher, any display's): every menu of ours closes now, before it shows, with the switchers' one close
// (1.8.8.3). The tick's close sees the App Switcher only while it is up at a tick: one iPadOS dismissed 0.2 s after it came (a sticky note's menu
// open, Show App Switcher, iPadOS 18.5) left the menu on screen after it, and after Home. On the main queue's next turn, never inside SpringBoard's
// transition. Not while our Mac Switcher shows, nor while it is on and iPadOS's switcher was not asked for from the Apple menu (DMMSWStockOnce):
// iPadOS's never comes by itself then, and the Mac Switcher's own open closes them (DMMSWOpenNow). Out of line: its own range in the crash map.
__attribute__((noinline)) static void DMSwitcherEnvCloseMenus(long long mode) {
    if (mode != 2) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!DMMenusOfOursShown() || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;
        DM_FEATURE_MARK("app-switcher-closes-menus");
        (void)DMCloseMenusForSwitcher(@"the App Switcher");
    });
}
// The screen went off: every menu, panel or question goes, as it would a moment later on the Lock Screen (the tick's rule; the Fit question applies
// the default arrangement, as for any other close). Before, they stayed until the next wake and a quick Face ID unlock could show them for ~0.5 s.
static void DMCloseOverlaysForScreenOff(void) {
    DMMSWScreenOff();   // (the Mac Switcher too)
    DMDispPanelClose(@"the screen went off");   // (and the TV's Display Settings panel with its hold on the keys: the passcode is typed into the Lock Screen)
    DMCCTScreenOff();   // (our own Control Center's tiles: a Wi-Fi page's scan, CCTiles.h)
    if (!gOverlay || DMTestFlag("/tmp/msb-overlay-keep")) return;
    DMLog(@"[overlay] the screen went off while a menu or question was open: closed");
    DMCloseOverlay();
}

// The appearance the user chose in Settings > Display & Brightness. SpringBoard's own windows (the status bar
// window included) can be held dark, so menus that simply inherit from them would ignore a switch to Light Mode.
// The main screen's trait is the system-wide setting. (gDebugStyle lets a test force light or dark.)
static int gDebugStyle = 0;   // 0 = follow the system, 1 = force light, 2 = force dark
static UIUserInterfaceStyle DMSystemInterfaceStyle(void) {
    if (gDebugStyle == 1) return UIUserInterfaceStyleLight;
    if (gDebugStyle == 2) return UIUserInterfaceStyleDark;
    UIUserInterfaceStyle s = [UIScreen mainScreen].traitCollection.userInterfaceStyle;
    return s == UIUserInterfaceStyleUnspecified ? UIUserInterfaceStyleLight : s;
}

// Full-window control that catches every touch while something is showing. menu: a menu of the bar (DMPresentMenu, the Apple menu), whose keys
// can stay with the app (DMMenuKeysBegin); dialogs and panels take the keyboard focus.
static UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {
    DMRemoveOverlayNow();
    DMMenuSizeTakeHost(host);   // (1.8.7: a menu or dialog on a TV at the TV's bar size, any other the iPad's)
    UIControl *o = [[UIControl alloc] initWithFrame:host.bounds];
    o.overrideUserInterfaceStyle = DMSystemInterfaceStyle();   // every menu and dialog follows the system appearance
    o.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:dimAlpha];
    if (host == gMenuWindow || host == gMenuRotator) {
        gMenuWindow.hidden = NO;
        // Inside an app, which process a tap goes to is decided by the render server from what is VISIBLE under the finger, and a fully
        // transparent layer counts as nothing (the tap went straight to the app). Give the catch-all a barely visible tint and flag its layers
        // as opaque for hit testing.
        if (dimAlpha < 0.02) o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.02];
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        static BOOL loggedOpaque = NO;
        if (!loggedOpaque) { loggedOpaque = YES; DMLog([NSString stringWithFormat:@"[menuwindow] CALayer setHitTestsAsOpaque: available %d, overlay tint alpha %.2f", [o.layer respondsToSelector:opaque], CGColorGetAlpha(o.backgroundColor.CGColor)]); }
        for (CALayer *layer in @[o.layer, gMenuWindow.layer]) if ([layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, opaque, YES);
    } else if (DMIsExtMenuHost(host)) {   // an external display's menu window: shown, and its catch-all made to take touches the same way
        host.hidden = NO;
        if (dimAlpha < 0.02) o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.02];
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        for (CALayer *layer in @[o.layer, host.layer]) if ([layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, opaque, YES);
    }
    [host addSubview:o];
    if ((host == gMenuWindow || host == gMenuRotator) && !(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, gMenuWindow);   // (Esc reaches us while it is open: DMOverlayPressesBegan)
    // iPadOS 15: the menu window turns itself, but while hidden it keeps its old shape, and the catch-all made from it then covered only the old
    // (portrait) area: touches right of x 834 in landscape went through to the windows below (seen with the Today View panel under the clock).
    if (host == gMenuWindow && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) o.frame = [UIScreen mainScreen].bounds;
    gOverlay = o;
    gOverlayOpenedOverSpotlight = NO;   // (OverlayClose.h: only the side question notes a Spotlight going away, DMShowSidePrompt)
    gOverlayOpenedOverCover = NO;       // (... and a Cover Sheet)
    // Assistive features (1.3.7, audit M-3): the open menu or dialog is modal for VoiceOver and Switch Control (what lies beside it is not read), and
    // their focus is asked to move to its first element once the caller has filled it (the next turn of the main queue; VoiceOver went there on
    // the M1, 5 Oct); the escape gesture closes it (DMOverlayEscape). Nothing changes on the screen.
    o.accessibilityViewIsModal = YES;
    DM_FEATURE_MARK("ax-menus-modal");
    { __weak UIControl *wo = o; dispatch_async(dispatch_get_main_queue(), ^{ UIControl *x = wo; if (x && gOverlay == x) DMAXScreenChanged(nil); }); }
    DMApplyWindowLevel();   // MilkyWay's windows drop below the menu's window (not needed for the menu window itself: it is above them)
    DMMenuKeyboardOrder();   // (a windowed app's keyboard steps under the menu while it is open)
    return o;
}
static UIControl *DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlayFor(host, dimAlpha, NO); }

static UIVisualEffectView *DMMakeBlur(CGFloat radius) {
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:
        [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.clipsToBounds = YES;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor colorWithWhite:1.0 alpha:0.18] CGColor];
    return v;
}

// Divider lines between menu groups: 1 pt and clearly visible (the system separator colour is too faint on the
// blurred panel). A dynamic colour, so it follows the light/dark style the panel is shown in.
static const CGFloat kDividerH = 1.0;
static UIColor *DMMenuDividerColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.28]
                                                                 : [UIColor colorWithWhite:0.0 alpha:0.22];
    }];
}

// items: DMRow or DMSliderRow objects, or [NSNull null] for a separator line.
static CGFloat gPanelRowH = 0.0;   // (a bar menu's plain rows while its panel is made, when they had to get shorter to fit: DMMakeBarMenuPanel; 0: the size's)
static BOOL DMPanelPlainRow(id it) { return it != [NSNull null] && ![it isKindOfClass:[DMSliderRow class]] && ![it respondsToSelector:NSSelectorFromString(@"dmRowHeight")]; }
static CGFloat DMPanelItemHeight(id it) {
    if (it == [NSNull null]) return DMMenuSepH();
    if ([it isKindOfClass:[DMSliderRow class]]) return kSliderRowH;
    { SEL h = NSSelectorFromString(@"dmRowHeight"); if ([it respondsToSelector:h]) return ((CGFloat (*)(id, SEL))objc_msgSend)(it, h); }   // (a row with a height of its own: the Wi-Fi menu's heading and switch rows)
    return gPanelRowH > 0.0 ? gPanelRowH : DMMenuRowH();
}
// Our menus are English and keep their left-to-right layout in a right-to-left language too (only where they hang is mirrored, DMMenuOriginX): every
// view of a menu is set to left-to-right, so a row's title stays left-aligned and an Audio row's slider runs from the left (a right-to-left app
// aligns natural text right and turns sliders round). semanticContentAttribute is not inherited, so it is set on each view.
static void DMForceLeftToRight(UIView *v, int depth) {
    if (!v || depth > 8) return;
    v.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    for (UIView *s in v.subviews) DMForceLeftToRight(s, depth + 1);
}
// A menu's rows in a scroller (MSBDMenuFitHeight: a menu still taller than its display's room with its rows at the floor). A drag that starts on a row
// scrolls too (a UIControl keeps its touch in a plain scroll view), and a row lights at once under a finger (no delay); a trackpad or a mouse wheel
// scrolls it as any list.
@interface DMMenuScroller : UIScrollView
@end
@implementation DMMenuScroller
- (BOOL)touchesShouldCancelInContentView:(UIView *)view { return YES; }
@end
static const void *kPanelRoomKey = &kPanelRoomKey;   // (the room a menu was fitted to: a menu rebuilt in place fits the same way, DMMakePanelLike)
// maxH: the room the menu has (0: none known -- as tall as its rows). Taller than that, it is that tall and its rows scroll.
static UIView *DMMakePanelIn(NSArray *items, CGFloat maxH) {
    CGFloat h = kPanelPad * 2.0;
    for (id it in items) h += DMPanelItemHeight(it);
    CGFloat panelH = MSBDMenuFitHeight(h, maxH);

    CGFloat panelW = DMMenuPanelW();
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, panelW, panelH)];
    host.layer.shadowColor = [[UIColor blackColor] CGColor];
    host.layer.shadowOpacity = 0.35;
    host.layer.shadowRadius = 16.0;
    host.layer.shadowOffset = CGSizeMake(0, 8);

    UIVisualEffectView *blur = DMMakeBlur(10.0);
    blur.frame = host.bounds;
    [host addSubview:blur];
    UIView *content = blur.contentView;
    if (panelH < h) {
        DMMenuScroller *sc = [[DMMenuScroller alloc] initWithFrame:blur.contentView.bounds];
        sc.contentSize = CGSizeMake(panelW, h);
        sc.delaysContentTouches = NO;
        sc.alwaysBounceVertical = NO;
        sc.showsHorizontalScrollIndicator = NO;
        sc.backgroundColor = [UIColor clearColor];
        [blur.contentView addSubview:sc];
        content = sc;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [sc flashScrollIndicators]; });   // (it scrolls: shown as it opens)
        DMLog([NSString stringWithFormat:@"[menu] %.0f pt of rows in %.0f pt of room: the menu is %.0f pt tall and scrolls", h, maxH, panelH]);
    }

    CGFloat y = kPanelPad;
    for (id it in items) {
        CGFloat rh = DMPanelItemHeight(it);
        if (it == [NSNull null]) {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(12.0, y + (rh - kDividerH) / 2.0, panelW - 24.0, kDividerH)];
            line.backgroundColor = DMMenuDividerColor();
            [content addSubview:line];
        } else {
            UIView *row = it;
            row.frame = CGRectMake(0, y, panelW, rh);
            [content addSubview:row];
        }
        y += rh;
    }
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) DMForceLeftToRight(host, 0);
    return host;
}
// A menu in `room` points of height (its display's, below where it hangs): its rows get shorter when it is taller than that -- MenuBarSize.h
// MSBDMenuRowFit, down to a Mac menu's 22 pt rows --, and a menu still taller scrolls (MSBDMenuFitHeight), so every row can be reached on every display:
// the Window menu at Large on the iPad 2's landscape screen (19 rows of 36 pt) ran 32 pt past the bottom (1.7.3 device pass), and on the iPad 2's
// 540 pt AirPlay TV desktop 708 pt from y 22, its lower rows off the TV (1.8.7). A menu that fits is as before. room 0: not known, as tall as its rows.
static UIView *DMMakeFitPanel(NSArray *items, CGFloat room) {
    int rows = 0; CGFloat other = kPanelPad * 2.0;
    for (id it in items) { if (DMPanelPlainRow(it)) rows++; else other += DMPanelItemHeight(it); }
    CGFloat rowH = MSBDMenuRowFit(DMMenuRowH(), rows, other, room);
    if (rowH < DMMenuRowH()) {
        gPanelRowH = rowH;
        DMLog([NSString stringWithFormat:@"[menu] %d rows of %.0f pt would end %.0f pt past the room: rows of %.0f pt", rows, DMMenuRowH(), rows * DMMenuRowH() + other - room, rowH]);
    }
    UIView *panel = DMMakePanelIn(items, room);
    gPanelRowH = 0.0;
    if (room > 0) objc_setAssociatedObject(panel, kPanelRoomKey, @(room), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return panel;
}
// A menu rebuilt in place (the battery and Wi-Fi menus, as what they show changes): the room the open one was fitted to.
static UIView *DMMakePanelLike(NSArray *items, UIView *old) { return DMMakeFitPanel(items, [objc_getAssociatedObject(old, kPanelRoomKey) doubleValue]); }
// A menu that hangs from the bar (`anchor`: its title or icon in the host's space): its room is from its top (2 pt under the title) to the host's
// bottom less a pad.
static UIView *DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor) {
    CGFloat room = host.bounds.size.height - (CGRectGetMaxY(anchor) + 2.0) - kPanelPad;
    return DMMakeFitPanel(items, room);
}

static UIButton *DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = frame;
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:17.0 weight:bold ? UIFontWeightSemibold : UIFontWeightRegular];
    [b setTitleColor:color forState:UIControlStateNormal];
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }]
        forControlEvents:UIControlEventTouchUpInside];
    return b;
}

static void DMShowConfirm(UIView *host, NSString *title, NSString *message,
                          NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) {
    UIControl *o = DMMakeOverlay(host, 0.30);   // dim; tapping outside does nothing on purpose

    const CGFloat W = 280.0, pad = 20.0, buttonH = 46.0;
    UILabel *t = [UILabel new];
    t.text = title;
    t.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter;
    t.numberOfLines = 0;
    t.accessibilityTraits = UIAccessibilityTraitHeader;   // (read first when the dialog opens; escape = Cancel -- 1.3.7, audit M-3)
    UILabel *m = [UILabel new];
    m.text = message;
    m.font = [UIFont systemFontOfSize:13.0];
    m.textColor = [UIColor secondaryLabelColor];
    m.textAlignment = NSTextAlignmentCenter;
    m.numberOfLines = 0;

    CGSize ts = [t sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    CGSize ms = [m sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    CGFloat y = 20.0;
    t.frame = CGRectMake(pad, y, W - 2 * pad, ts.height);   y += ts.height + 6.0;
    m.frame = CGRectMake(pad, y, W - 2 * pad, ms.height);   y += ms.height + 20.0;
    CGFloat H = y + buttonH;

    UIVisualEffectView *box = DMMakeBlur(14.0);
    box.frame = CGRectMake(0, 0, W, H);
    box.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                           UIViewAutoresizingFlexibleTopMargin  | UIViewAutoresizingFlexibleBottomMargin;
    [box.contentView addSubview:t];
    [box.contentView addSubview:m];

    UIView *hLine = [[UIView alloc] initWithFrame:CGRectMake(0, y, W, 0.5)];
    hLine.backgroundColor = [UIColor separatorColor];
    UIView *vLine = [[UIView alloc] initWithFrame:CGRectMake(W / 2.0, y, 0.5, buttonH)];
    vLine.backgroundColor = [UIColor separatorColor];
    [box.contentView addSubview:hLine];
    [box.contentView addSubview:vLine];

    UIColor *confirmColor = destructive ? [UIColor systemRedColor] : [UIColor systemBlueColor];
    [box.contentView addSubview:DMDialogButton(@"Cancel", NO, [UIColor systemBlueColor],
        CGRectMake(0, y, W / 2.0, buttonH), ^{ DMCloseOverlay(); })];
    [box.contentView addSubview:DMDialogButton(confirmTitle, YES, confirmColor,
        CGRectMake(W / 2.0, y, W / 2.0, buttonH), ^{
            DMCloseOverlay();
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), confirm);
        })];

    [o addSubview:box];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ box.alpha = 1.0; }];
    DMLog([NSString stringWithFormat:@"[dialog] shown \"%@\"", title]);
}

// ---- About <App> ----
static id DMProxyForBundle(NSString *bundleID) {
    Class proxyClass = objc_getClass("LSApplicationProxy");
    SEL sel = NSSelectorFromString(@"applicationProxyForIdentifier:");
    return [proxyClass respondsToSelector:sel] ? ((id (*)(id, SEL, id))objc_msgSend)(proxyClass, sel, bundleID) : nil;
}


// Open (or close) Spotlight search. Lynx sends the Home Screen swipe-down to the App Library, so
// Spotlight needs its own way in. -[SpringBoard _toggleSearch] exists on 15.6.1 and presents the
// Spotlight overlay from the Home Screen or over an app.
static void DMOpenSpotlight(void) {
    if (DMGARefuses(@"Spotlight")) return;
    {   // never over the Lock Screen or the Cover Sheet (the icon is hidden there; this also covers a tap that lands during the change)
        id lm = DMSBManager("SBLockScreenManager");
        id csm = DMSBManager("SBCoverSheetPresentationManager");
        BOOL cover = [csm respondsToSelector:NSSelectorFromString(@"isVisible")] && ((BOOL (*)(id, SEL))objc_msgSend)(csm, NSSelectorFromString(@"isVisible"));
        if (DMLockUp(lm) || cover) { DMLog(@"[spotlight] the Lock Screen or Cover Sheet is up: not opened"); return; }
    }
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    SEL toggle = NSSelectorFromString(@"_toggleSearch");
    if ([sb respondsToSelector:toggle]) {
        DMLog(@"[spotlight] toggling via -[SpringBoard _toggleSearch]");
        ((void (*)(id, SEL))objc_msgSend)(sb, toggle);
    } else {
        DMLog(@"[spotlight] -[SpringBoard _toggleSearch] is missing");
    }
}

// Close the menu, then run the action a moment later so the menu is gone first. A row made for our own Control Center's page closes Control
// Center instead, and its action runs once Apple's dismissal is done (gDMRowsHost while its builder runs: CCTiles.h DMCCTRows).
// (a row of the bar's menus picked by a finger or a click: it blinks first -- off, on -- with the menu no longer taking touches, then the menu
// closes as below; the menu fades out with the row lit)
static void DMRowBlinkThenClose(DMRow *row, dispatch_block_t action) {
    UIView *o = gOverlay;
    o.userInteractionEnabled = NO;
    [row msbd_setBlink:kMSBDRowLookOff];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOff * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [row msbd_setBlink:kMSBDRowLookOn];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOn * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gOverlay == o) DMCloseOverlay();   // (closed meanwhile -- the screen off, a switcher: the pick still runs, as it did)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), action);
        });
    });
}
static dispatch_block_t DMCloseThen(dispatch_block_t action) {
    if (gDMRowsHost != kDMRowsHostMenu) return DMCCTCloseThen(action);
    return ^{
        DMRow *row = gDMRowFiring;
        if (MSBDMenuBlinks(row != nil, YES, gOverlay != nil && [row isDescendantOfView:gOverlay], MSBReduceMotion())) { DMRowBlinkThenClose(row, action); return; }
        DMCloseOverlay();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), action);
    };
}

static void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);   // defined below
// A title tapped while a menu is open: its own menu closes (like before); another title's menu takes over at once (like macOS). Returns YES when
// nothing more is to be done. (In portrait on the iPad 2 a tap on a title reached the status bar's own button instead of our catch-all, and the
// button only closed the open menu: switching took two taps.)
// (gOverlayTitle: the title or status item whose menu is open, with gOverlay above)
// (1.8.7: every menu's opener asks this first, before it makes its rows: the menu takes the size of the bar the title is on -- DMMenuSizeTake)
static BOOL DMTitleTapWithMenuOpen(UIButton *btn) {
    if (gOverlay) {
        UIButton *cur = gOverlayTitle;
        if (!cur || cur == btn || !btn) { DMCloseOverlay(); return YES; }
        DMLog(@"[menu] another title tapped while a menu is open: switching menus");
        DMRemoveOverlayNow();
    }
    DMMenuSizeTake(btn);
    return NO;
}

static void DMOpenMenu(UIButton *btn) {
    // (the Lock Screen and the Cover Sheet: shut, like every other menu -- DMPresentMenu. Opened there, it was under the Cover Sheet, unseen, and the
    //  tick closed it within half a second: only the logo's highlight flashed. 1.3.7, audit L-16. The Cover Sheet pulled down while unlocked counts
    //  too -- iPadOS 16 does not report it as locked --, as for the logo's "dimmed" and the hidden titles: logic test 6 Oct)
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[menu] the Lock Screen or Cover Sheet is up: Apple menu not opened"); return; } }
    if (DMGARefuses(@"Apple menu")) return;
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    if (DMTitleTapWithMenuOpen(btn)) return;
    __weak UIScreen *menuScreen = DMIsExtMenuHost(host) ? DMExternalScreenOf(host) : nil;   // (1.8.7: the TV's bar -- its Mac Switcher and App Switcher are the TV's)

    // Built each time so "Force Quit" reflects the app in front right now: the one the menu bar names (DMForceQuitTargetApp; B69: the one THIS bar
    // names -- its own display's front, DMBarFrontOfTitle, which is DMForceQuitTargetApp's answer with the iPad alone).
    NSString *frontKey = nil; BOOL frontOther = NO;
    SBApplication *front = DMBarFrontOfTitle(btn, &frontKey, &frontOther);
    NSString *fqTitle = front ? [NSString stringWithFormat:@"Force Quit %@", [front displayName] ?: @"App"]
                              : @"Force Quit";
    NSArray *runningApps = DMUserRunningApps();   // the apps "Force Quit All Apps…" would quit

    // A newer MacStatusBar&Dock waiting in Sileo's or Zebra's downloaded package list: its own row, right under About This iPad, like a Mac's
    // "1 update" (nothing is fetched by us: common/UpdateCheck.h). Only while there is one.
    NSString *installedVersion = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);   // (never reads dpkg's status file here: cached, refreshed off the main thread)
#if DEBUG
    {   // (debug /tmp/msb-fake-installed: the version written there counts as installed, to see the row without an older package)
        NSString *fake = [[NSString stringWithContentsOfFile:@"/tmp/msb-fake-installed" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (fake.length) installedVersion = fake;
    }
#endif
    NSString *update = MSBDUpdateAvailable(installedVersion);
    DMLog([NSString stringWithFormat:@"[update] installed %@ (%lu list files) -> %@", installedVersion, (unsigned long)MSBDRepoListFiles().count, update ?: @"no update"]);   // (the lists are read only when they change: MSBDUpdateAvailable)
    NSString *managerID = nil;
    NSURL *updateURL = update ? MSBDPackageManagerURL(^BOOL(NSString *bid) {
        return ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bid) != nil;
    }, &managerID) : nil;
    NSMutableArray *updateRows = [NSMutableArray array];
    if (update && updateURL) {
        DM_FEATURE_MARK("apple-menu-update");
        [updateRows addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Update Available (%@)…", update] enabled:YES handler:DMCloseThen(^{
            // (a package manager started by the link drops it while it starts up -- Sileo opened on Featured: once it runs, the link again)
            id mgrApp = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), managerID);
            BOOL running = [mgrApp respondsToSelector:NSSelectorFromString(@"isRunning")] && ((BOOL (*)(id, SEL))objc_msgSend)(mgrApp, NSSelectorFromString(@"isRunning"));
            [[UIApplication sharedApplication] openURL:updateURL options:@{} completionHandler:nil];
            if (!running) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [[UIApplication sharedApplication] openURL:updateURL options:@{} completionHandler:nil];
            });
        })]];
    }
    NSArray *items = [@[
        [[DMRow alloc] initWithTitle:@"About This iPad" enabled:YES handler:^{ DMShowAbout(host); }]] arrayByAddingObjectsFromArray:[updateRows arrayByAddingObjectsFromArray:@[
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"App Store…" enabled:YES handler:DMCloseThen(^{ DMAppStoreUpdates(); })],
        [NSNull null],
        [[DMRow alloc] initWithTitle:fqTitle enabled:(front != nil)
                             handler:DMCloseThen(^{ if (front && frontOther && frontKey.length) DMBarFrontInUseBarAction(frontKey); if (front) DMForceQuit(front); })],   // (B81: another display's bar -- the display in use stays)
        [[DMRow alloc] initWithTitle:@"Force Quit Apps…" enabled:YES handler:^{ DMShowForceQuitList(host); }],
        [[DMRow alloc] initWithTitle:@"Force Quit All Apps…" enabled:(runningApps.count > 0) handler:^{
            DMShowConfirm(host, runningApps.count == 1 ? @"Force quit the open app?" : [NSString stringWithFormat:@"Force quit all %lu apps?", (unsigned long)runningApps.count],
                          @"Every open app will be quit at once, and anything you have not saved in them will be lost.",
                          @"Force Quit All", YES, ^{ DMForceQuitAll(); });
        }],
        [NSNull null]]]];
    if (gMSWOn) {   // Mac Switcher (MacSwitcher.h): our Mission Control, and iPadOS's own App Switcher, which it will replace, kept reachable
        items = [items arrayByAddingObjectsFromArray:@[
            [[DMRow alloc] initWithTitle:@"Mac Switcher" enabled:YES handler:DMCloseThen(^{ DMMSWOpenOn(menuScreen, menuScreen ? @"the TV's Apple menu" : @"Apple menu"); })],   // (1.8.7: on the display the menu is on)
            [[DMRow alloc] initWithTitle:@"Show App Switcher" enabled:DMMSWAppSwitcherAvailableOn(menuScreen) handler:DMCloseThen(^{ DMMSWShowAppSwitcherOn(menuScreen); })],   // (1.8.7: the TV's on its bar)
            [NSNull null]]];
    }
    items = [items arrayByAddingObjectsFromArray:@[
        [[DMRow alloc] initWithTitle:@"Respring…" enabled:YES handler:^{
            if (DMRespringNeedsVPNWarning()) { DMCloseThen(^{ DMRespringChecked(); })(); return; }   // (the menu closes; the VPN warning instead of the usual question)
            DMShowConfirm(host, @"Respring?", @"SpringBoard will restart and your tweaks will reload.",
                          @"Respring", NO, ^{ DMRespringChecked(); });
        }],
        [[DMRow alloc] initWithTitle:@"Safe Mode…" enabled:YES handler:^{
            DMShowConfirm(host, @"Enter Safe Mode?",
                          @"SpringBoard will restart with all tweaks turned off until you exit Safe Mode.",
                          @"Enter Safe Mode", YES, ^{ DMEnterSafeMode(); });
        }],
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"Lock Screen" enabled:YES handler:DMCloseThen(^{ DMLock(); })],
        [[DMRow alloc] initWithTitle:@"Sleep" enabled:YES handler:DMCloseThen(^{ DMSleep(); })],
        [[DMRow alloc] initWithTitle:@"Shut Down…" enabled:YES handler:^{
            DMShowConfirm(host, @"Shut down this iPad?", DMJailbreakAfterRestart(),   // (names the jailbreak in use: DMJailbreakInfo, 1.4.3 S-4)
                          @"Shut Down", YES, ^{ DMShutDown(); });
        }],
    ]];

    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);   // (a menu: the app keeps the keyboard, DMMenuKeysBegin)
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];
    DMAttachMenuHover(o, fg, host, btn);

    CGRect anchor = DMConvertToHost(fg, btn.frame, host);
    UIView *panel = DMMakeBarMenuPanel(items, host, anchor);
    CGRect pf = panel.frame;
    pf.origin = CGPointMake(DMMenuOriginX(fg, host, anchor, pf.size.width), CGRectGetMaxY(anchor) + 2.0);
    panel.frame = pf;
    [o addSubview:panel];
    DMAXMenuPanel(panel, @"Apple");

    gPill = objc_getAssociatedObject(fg, kPillKey);
    gPill.backgroundColor = [[(UILabel *)objc_getAssociatedObject(fg, kLogoKey) textColor] colorWithAlphaComponent:0.25];
    gPill.hidden = NO;

    DMLogMenuGeometry(@"Apple", fg, btn, host, panel);
    if (MSBDMenuOpenFade() > 0.0) {   // (a menu is there at once, as a Mac's; the move held: the old fade in)
        panel.alpha = 0.0;
        [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];
    }
    NSMutableString *chain = [NSMutableString string];
    for (UIView *v = fg; v; v = v.superview) {
        [chain appendFormat:@"%@ f=%@ t=%@ | ", NSStringFromClass([v class]), NSStringFromCGRect(v.frame),
            NSStringFromCGAffineTransform(v.transform)];
    }
    DMLog([NSString stringWithFormat:@"[menu] opened panel=%@ anchor=%@ btn=%@", NSStringFromCGRect(pf),
           NSStringFromCGRect(anchor), NSStringFromCGRect(btn.frame)]);
    DMLog([NSString stringWithFormat:@"[menu] window bounds=%@ frame=%@ t=%@ screen=%@ style=%ld",
           NSStringFromCGRect(host.bounds), NSStringFromCGRect(host.frame), NSStringFromCGAffineTransform(host.transform),
           NSStringFromCGRect([UIScreen mainScreen].bounds), (long)host.traitCollection.userInterfaceStyle]);
    DMLog([NSString stringWithFormat:@"[menu] chain: %@", chain]);
}





// ===== Finder + Edit menus ====================================================
#import <mach/mach_time.h>

static BOOL DMAppInstalled(NSString *bundleID) {
    id proxy = DMProxyForBundle(bundleID);
    return proxy && [DMBoolStr(proxy, @"isInstalled") isEqualToString:@"Y"] && [DMCall(proxy, @"localizedName") length] > 0;
}

// With "Open Apps as Windows" on, an app opened from anywhere opens as a window: an existing window is shown, otherwise a new one opens in the standard
// place. Returns NO when the normal full-screen launch should happen. `gWindowLaunchUntil` keeps the launch we start from being caught again by the
// launch hooks (Aerial's and MilkyWay's own launch code go through them too).
static NSMutableDictionary<NSString *, NSNumber *> *gWindowLaunchUntil = nil;
static BOOL DMHasHomeIcon(NSString *bundleID) {
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    id model = DMCall(DMCall(ic, @"iconManager"), @"iconModel");
    SEL sel = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
    return [model respondsToSelector:sel] && ((id (*)(id, SEL, id))objc_msgSend)(model, sel, bundleID) != nil;
}
static void DMLaunchIntoTile(NSString *bundleID, CGRect frame) {   // (the side question was answered before the launch)
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 4.0);
    if (CGRectIsNull(frame)) frame = DMNewWindowFrame();
    // (each engine's own launch into a window, at the tile's frame: the cascade then applies the choice when the window appears -- gPreSide --
    //  and the window opens where it goes: MilkyWay4's new window takes gPendingWindowFrame (DMEnlargeNewWindow), Zetsu's adopt the tile, DMPreSideTileFor)
    if (DMActiveEngine() == DMEngineMilkyWay) {
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a MilkyWay window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
        gPendingWindowFrame = frame;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (CGRectEqualToRect(gPendingWindowFrame, frame)) gPendingWindowFrame = CGRectNull; });
        DMLaunchAsWindow(bundleID);
        return;
    }
    if (DMActiveEngine() == DMEngineZetsu) {
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a Zetsu window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
        DMZetsuLaunch(bundleID);
        DMDismissLibraryForWindow(bundleID);
        return;
    }
    DMLog([NSString stringWithFormat:@"[windowed] open %@ as an Aerial window, straight into its place %@", bundleID, NSStringFromCGRect(frame)]);
    DMAerialTrigger(bundleID, frame);
    DMDismissLibraryForWindow(bundleID);
}
static BOOL DMWindowedLaunchEligible(NSString *bundleID) {   // would this launch open as a new window? (no side effects)
    if (!bundleID.length || gForceFullScreenLaunch || DMActiveEngine() == DMEngineNone || !DMWindowedLaunchOn()) return NO;
    if (DMAppNeedsFullScreen(bundleID)) return NO;   // a full-screen-only game: the normal full-screen launch
    if ([[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) return NO;   // already open full screen
    // Opened from inside an app that can only be full screen (the Camera's photo thumbnail opening Photos, a game's link): full screen too, as on
    // a stock iPad (2026-09-26, M1: Photos opened this way went straight into its photo view, then the window's size change made its split view
    // abort, three times, and Aerial's clean-up of that window took SpringBoard down with it).
    NSString *fromFS = [DMFrontApp() bundleIdentifier];
    if (fromFS.length && DMAppNeedsFullScreen(fromFS)) { DMLog([NSString stringWithFormat:@"[windowed] %@ opened from %@ (full screen only): full screen too", bundleID, fromFS]); return NO; }
    if ([bundleID isEqualToString:@"com.apple.springboard"] || !DMHasHomeIcon(bundleID)) return NO;   // only apps with an icon
    id lock = DMSBManager("SBLockScreenManager");
    if (DMLockUp(lock)) return NO;   // Camera from the lock screen etc.
    NSNumber *until = gWindowLaunchUntil[bundleID];
    if (until && CACurrentMediaTime() < until.doubleValue) return NO;   // the launch we started ourselves
    return YES;
}
static BOOL DMWindowedLaunch(NSString *bundleID) {
    if (!bundleID.length || gForceFullScreenLaunch || DMActiveEngine() == DMEngineNone) return NO;
    if (!gRestoringWindows) { DMNoteOpenedBeforeRestore(bundleID); DMPrewarmQuitClear(bundleID); }   // (not the restore's own launches)
    if (DMSurfaceWindowForApp(bundleID)) return YES;
    if (gIconTapLaunch && DMBringFullScreenAppForward(bundleID)) return YES;   // (a Dock tap on the full-screen app in front, under the windows: over them)
    if (!DMWindowedLaunchEligible(bundleID)) return NO;
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 4.0);
    extern BOOL DMAerialWarmStartIfNeeded(NSString *bundleID);
    extern BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID);
    {   // the third window: which side first, then the launch -- on every engine (DMThirdWindowSides)
        NSString *leftB = nil, *rightB = nil;
        if (!(DMActiveEngine() == DMEngineAerial && DMAerialNeedsWarmStartFlag(bundleID)) && DMThirdWindowSides(bundleID, &leftB, &rightB)) {
            NSString *b = [bundleID copy];
            DMPromptBeforeLaunch(b, leftB, rightB, ^(CGRect f) { DMLaunchIntoTile(b, f); });
            DMDismissLibraryForWindow(bundleID);
            return YES;
        }
    }
    if (DMActiveEngine() == DMEngineMilkyWay) { DMLog([NSString stringWithFormat:@"[windowed] open %@ as a MilkyWay window", bundleID]); DMLaunchAsWindow(bundleID); return YES; }
    if (DMActiveEngine() == DMEngineZetsu) {   // size, place and tiling are set when the window appears (DMZetsuAdopt)
        DMLog([NSString stringWithFormat:@"[windowed] open %@ as a Zetsu window", bundleID]);
        DMZetsuLaunch(bundleID);
        DMDismissLibraryForWindow(bundleID);
        return YES;
    }
    CGRect target = DMOpeningWindowFrameFor(bundleID);   // (where a new window opens: the app's own size, Window Size, or Fill -- Aerial 5.x's own remembered frame is corrected by DMCascadeStage)
    if (CGRectIsNull(target)) { [gWindowLaunchUntil removeObjectForKey:bundleID]; return NO; }
    if (DMAerialWarmStartIfNeeded(bundleID)) { DMDismissLibraryForWindow(bundleID); return YES; }
    DMLog([NSString stringWithFormat:@"[windowed] open %@ as an Aerial window", bundleID]);
    DMAerialTrigger(bundleID, target);
    DMDismissLibraryForWindow(bundleID);
    return YES;
}
// Aerial 5.0, WhatsApp started straight into a window (M1, iOS 15): the window stays black. A cold windowed start brings up 7 of its scenes at
// once (its saved scene sessions are reconnected); WhatsApp draws into one the window does not show, and even full screen that window stays
// black. Started full screen it gets exactly one scene, and turning that into a window works. So for such an app, when it is not running, the
// known-good way is taken automatically: a still picture of the screen goes up (it hides the full-screen moment), the app opens full screen,
// once it is in front and has drawn it goes home and Aerial opens its window (the same steps as the status bar's green light), and the
// picture fades once the window's veil is gone. A running app (in the background) opens straight into its window as before. Aerial 5.0 only
// (the engine it was found and verified on). Kill switch /tmp/msb-a5-nowarmstart (debug builds).
// 1.8.7.1 (KT 13 Nov, M1 15.6.1 with Aerial 5.1): with Aerial 5.1 the detour only cost: WhatsApp opened from the Dock about 1.6 s late, the Home
// Screen moved as if the home bar were pulled (the way from full screen into the window, our own Home since 1.8.4 F3, showed around the picture),
// and the picture hid the Dock icon's bounce. Aerial 5.1 starts it straight into a window that draws: five cold starts with the detour off, each
// with 1 or 2 scenes and the content drawn in about 0.5 s, although SpringBoard keeps 137 saved WhatsApp scenes there. 5.0 is where the 7 scenes and
// the black window were seen (25 Sep, the scene veto already in), and no 5.0 is here to retest, so the detour stays for Aerial 5.0 and for a build
// we have not tested (its label unknown); every tested later build (5.1) opens it straight into its window, as every other app.
static BOOL DMAerialBuildNeedsWarmStart(void) {
    static int known = -1;
    if (known < 0) {
        NSString *uuid = DMAerialImageUUID();
        NSString *label = uuid ? MSBDEngineBuildLabel(@"Aerial", uuid) : nil;
        known = (!label || [label hasPrefix:@"5.0"]) ? 1 : 0;
        DMLog([NSString stringWithFormat:@"[windowed] Aerial build %@: WhatsApp's cold start %@", label ?: @"(not a tested build)", known ? @"full screen first, then the window" : @"straight into its window"]);
    }
    return known == 1;
}
static BOOL DMAerialNeedsWarmStart(NSString *bundleID) {
    if (!bundleID.length || DMActiveEngine() != DMEngineAerial || gAerialFlavor != 5 || DMTestFlag("/tmp/msb-a5-nowarmstart")) return NO;
    if (!DMAerialBuildNeedsWarmStart()) return NO;
    static NSSet<NSString *> *known;
    if (!known) known = [NSSet setWithObjects:@"net.whatsapp.WhatsApp", @"net.whatsapp.WhatsAppSMB", nil];
    if (![known containsObject:bundleID] || !DMAppSupportsMultipleScenes(bundleID) || DMAppNeedsFullScreen(bundleID)) return NO;
    if (DMStageForBundle(bundleID) || [DMLiveRunningBundleIDs() containsObject:bundleID]) return NO;   // a window already, or running: the direct way works
    return YES;
}
BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID) { return DMAerialNeedsWarmStart(bundleID); }
BOOL DMAerialWarmStartIfNeeded(NSString *bundleID) {
    if (!DMAerialNeedsWarmStart(bundleID)) return NO;
    static NSMutableSet<NSString *> *busy;
    if (!busy) busy = [NSMutableSet set];
    if ([busy containsObject:bundleID]) return YES;   // (a second tap while it runs)
    [busy addObject:bundleID];
    if (!gWindowLaunchUntil) gWindowLaunchUntil = [NSMutableDictionary dictionary];
    gWindowLaunchUntil[bundleID] = @(CACurrentMediaTime() + 8.0);   // (our own full-screen launch is not turned into a window launch again)
    CFTimeInterval began = CACurrentMediaTime();
    NSString *before = [DMFrontApp() bundleIdentifier];   // a full-screen app it was opened over comes back behind the window (else the Home Screen)
    DMLog([NSString stringWithFormat:@"[windowed] %@: cold start of an app that stays black when started in a window -- full screen first (behind a picture of the screen), then into a window", bundleID]);
    DMCoverShowFor(9.0);
    DMOpenFullScreen(bundleID);
    void (^finish)(NSString *) = ^(NSString *why) {
        [busy removeObject:bundleID];
        [gWindowLaunchUntil removeObjectForKey:bundleID];
        DMLog([NSString stringWithFormat:@"[windowed] %@: %@ (%.2f s after the tap)", bundleID, why, CACurrentMediaTime() - began]);
        DMCoverFadeOut(0.0);
    };
    // as soon as it is in front and has drawn its first frame (FrontBoard's content state, checked every display frame): into the window
    extern void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
    DMWhenAppDrawn(bundleID, YES, 5.0, ^(BOOL drawn) {
        if (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]) { finish(@"not in front after 5 s: left as it is"); return; }
        CGRect target = gLastWindowFrames[bundleID] ? gLastWindowFrames[bundleID].CGRectValue : DMOpeningWindowFrameFor(bundleID);   // (the app's own size, Window Size, or Fill)
        DMLog([NSString stringWithFormat:@"[windowed] %@: in front and %@ after %.2f s; now into a window at %@", bundleID, drawn ? @"drawn" : @"(timed out waiting for its first frame)", CACurrentMediaTime() - began, NSStringFromCGRect(target)]);
        void (^open)(void) = ^{
            DMAerialTrigger(bundleID, target);
            // the window sits above the picture (Aerial's layer is over the status bar window) with its own veil until the app has drawn in
            // it, so the picture can fade as soon as the window exists
            DMWaitFor(^BOOL{ return DMStageForBundle(bundleID) != nil; }, 60, ^(BOOL shown) { finish(shown ? @"window open, picture fades" : @"no window after 3 s, picture fades anyway"); });
        };
        SEL goHome = NSSelectorFromString(@"_returnToHomeScreenWithCompletion:");
        UIApplication *ui = [UIApplication sharedApplication];
        if (before.length && ![before isEqualToString:bundleID]) DMOpenFullScreen(before);
        else if (![ui respondsToSelector:goHome]) { open(); return; }
        else DMOwnHome(^{ ((void (*)(id, SEL, id))objc_msgSend)(ui, goHome, ^{}); });   // (our own Home on the way into the window, as DMWindowLayout's)
        CFTimeInterval homeAt = CACurrentMediaTime();
        DMWaitFor(^BOOL{ return (![[DMFrontApp() bundleIdentifier] isEqualToString:bundleID] && CACurrentMediaTime() - homeAt >= 0.1) || CACurrentMediaTime() - homeAt > 1.2; }, 30, ^(BOOL ok) { open(); });
    });
    return YES;
}
// Debug: per display frame, the on-screen (presentation) frame of the big views inside the Control Center window
@interface DMCCRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
@implementation DMCCRecorder
- (void)walk:(UIView *)v depth:(int)d path:(NSString *)path now:(CFTimeInterval)now {
    CALayer *pl = v.layer.presentationLayer ?: v.layer;
    NSString *me = [path stringByAppendingFormat:@"/%@", NSStringFromClass([v class])];
    if (pl.bounds.size.width > 150.0 && pl.bounds.size.height > 40.0 && d > 0 && d < 8) {
        NSString *state = [NSString stringWithFormat:@"%@ frame %@ alpha %.2f", me, NSStringFromCGRect(pl.frame), pl.opacity];
        NSString *key = [NSString stringWithFormat:@"%p", v];
        if (![self.last[key] isEqualToString:state]) { self.last[key] = state; DMLog([NSString stringWithFormat:@"[ccrec %4.0f ms] d%d %@", (now - self.start) * 1000.0, d, state]); }
    }
    if (d < 8) for (UIView *c in v.subviews) [self walk:c depth:d + 1 path:me now:now];
}
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (now > self.until) { [l invalidate]; DMLog(@"[ccrec] done"); return; }
    for (UIWindow *w in DMAllWindows())
        if ([NSStringFromClass([w class]) isEqualToString:@"SBControlCenterWindow"] && !w.hidden) [self walk:w depth:0 path:@"" now:now];
}
@end
static DMCCRecorder *gCCRecorder;
@interface DMGapWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval last, until, start;
@property (nonatomic) int frames, slow;
@end
@implementation DMGapWatcher
- (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = l.timestamp;
    if (self.last > 0) {
        double dt = (now - self.last) * 1000.0;
        self.frames++;
        if (dt > 18.0) { self.slow++; DMLog([NSString stringWithFormat:@"[gap] %6.0f ms into the run: frame took %.1f ms", (now - self.start) * 1000.0, dt]); }
    }
    self.last = now;
    if (CACurrentMediaTime() > self.until) { [l invalidate]; DMLog([NSString stringWithFormat:@"[gap] done: %d frames, %d slow (over 18 ms)", self.frames, self.slow]); }
}
@end
static DMGapWatcher *gGapWatcher;
static void DMWatchFrameGaps(double seconds) {
    gGapWatcher = [DMGapWatcher new];
    gGapWatcher.start = CACurrentMediaTime(); gGapWatcher.until = gGapWatcher.start + seconds;
    gGapWatcher.link = [CADisplayLink displayLinkWithTarget:gGapWatcher selector:@selector(tick:)];
    [gGapWatcher.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    DMLog(@"[gap] start");
}
static void DMDumpViewTree(UIView *v, int depth) {   // debug aid
    DMLog([NSString stringWithFormat:@"[atree] %*s%@ frame %@ bounds %@ transform %@ alpha %.2f hidden %d bg %@ opaque %d clips %d id %@ %p", depth * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), NSStringFromCGRect(v.bounds), NSStringFromCGAffineTransform(v.transform), v.alpha, v.hidden, v.backgroundColor, v.opaque, v.clipsToBounds, v.accessibilityIdentifier, v]);
    if (depth < 11) for (UIView *c in v.subviews) DMDumpViewTree(c, depth + 1);
}
// Debug: every big, light-coloured view in every window right now (who draws the white during a launch?).
static void DMWhiteHunt(UIView *v, UIWindow *w, int depth) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    UIColor *bg = v.backgroundColor;
    BOOL light = bg && [bg getRed:&r green:&g blue:&b alpha:&a] && a > 0.3 && (r + g + b) / 3.0 > 0.8;
    if (!light && v.layer.backgroundColor) { UIColor *lc = [UIColor colorWithCGColor:v.layer.backgroundColor]; light = [lc getRed:&r green:&g blue:&b alpha:&a] && a > 0.3 && (r + g + b) / 3.0 > 0.8; }
    CGSize s = v.bounds.size;
    if (light && s.width * s.height > 40000.0 && !v.hidden && v.alpha > 0.05)
        DMLog([NSString stringWithFormat:@"[white] window %@ (level %.0f alpha %.2f) > %@ frame %@ alpha %.2f depth %d", NSStringFromClass([w class]), w.windowLevel, w.alpha, NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.alpha, depth]);
    if (depth < 9) for (UIView *c in v.subviews) DMWhiteHunt(c, w, depth + 1);
}
static void DMWhiteHuntAll(NSString *tag) {
    DMLog([NSString stringWithFormat:@"[white] ---- %@", tag]);
    for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.alpha > 0.02) DMWhiteHunt(w, w, 0);
}
static void DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w) {
    NSString *cn = NSStringFromClass([v class]);
    if ([cn rangeOfString:keyword options:NSCaseInsensitiveSearch].location != NSNotFound)
        DMLog([NSString stringWithFormat:@"[class] window %@ (level %.0f) > %@ frame %@ hidden %d alpha %.2f", NSStringFromClass([w class]), w.windowLevel, cn, NSStringFromCGRect(v.frame), v.hidden, v.alpha]);
    if (depth < 10) for (UIView *c in v.subviews) DMFindByClass(c, keyword, depth + 1, w);
}
static void DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain) {
    NSString *cn = NSStringFromClass([v class]);
    NSString *here = [chain stringByAppendingFormat:@"/%@", cn];
    CGRect fr = [v convertRect:v.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    if (!v.hidden && v.alpha > 0.02 && fr.size.width < 140.0 && fr.size.height < 60.0 && fr.size.width > 3.0 && CGRectContainsPoint(CGRectInset(fr, -25, -25), pt))
        DMLog([NSString stringWithFormat:@"[point] %@ lvl %.0f %@ screen-frame %@ alpha %.2f", NSStringFromClass([w class]), w.windowLevel, here.length > 220 ? [here substringFromIndex:here.length - 220] : here, NSStringFromCGRect(fr), v.alpha]);
    for (UIView *c in v.subviews) DMPointHunt(c, w, pt, here);
}
static UIView *DMFindIconView(UIView *v, NSString *bundleID) {   // the Home Screen / Dock icon view of an app (debug aid)
    if ([v isKindOfClass:objc_getClass("SBIconView")]) {
        NSString *vb = nil; @try { vb = [[v valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
        if ([vb isEqualToString:bundleID]) return v;
    }
    for (UIView *s in v.subviews) { UIView *f = DMFindIconView(s, bundleID); if (f) return f; }
    return nil;
}
static void DMOpenApp(NSString *bundleID) {
    DMNativeStepBackForOpen(bundleID);   // (the app comes forward, as on a Mac: also when it is the one already in front behind Finder)
    DMPrewarmQuitClear(bundleID);   // (the user is opening it: off the quit set)
    if ([NSThread isMainThread] ? DMWindowedLaunch(bundleID) : NO) return;
    // Its Zetsu window is still being built (asked < 4 s ago, or waiting for its closed window to go; not on screen yet): opening it the normal way
    // now ran it full screen AND in the new window at once (iPad 2, Settings opened twice right after a respring). The window on its way is the answer.
    if ([NSThread isMainThread] && DMActiveEngine() == DMEngineZetsu && DMZetsuWindowOnItsWay(bundleID) && !DMTestFlag("/tmp/msb-zetsu-nolaunchdedupe")) {
        DMLog([NSString stringWithFormat:@"[windowed] %@: opened again while its Zetsu window is still coming up: not opened full screen too", bundleID]);
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ if (!DMWindowedLaunch(bundleID)) DMOpenApp(bundleID); });
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        LSApplicationWorkspace *ws = [objc_getClass("LSApplicationWorkspace") defaultWorkspace];
        BOOL ok = [ws respondsToSelector:@selector(openApplicationWithBundleID:)] && [ws openApplicationWithBundleID:bundleID];
        DMLog([NSString stringWithFormat:@"[action] open app %@, ok=%d", bundleID, ok]);
    });
}
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }

// The Home Screen folder that holds the jailbreak apps, found by what is inside it (so renaming it
// does not matter): the folder with the most of Dopamine, TrollStore, Sileo, Zebra, Cydia.
static id DMFindJailbreakFolderIcon(NSString **nameOut) {
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    id root = DMCall(DMCall(mgr, @"iconModel"), @"rootFolder");
    NSSet *jb = [NSSet setWithObjects:@"com.opa334.Dopamine", @"com.opa334.TrollStore", @"org.coolstar.SileoStore",
                 @"xyz.willy.Zebra", @"com.cydiaclassic.manager", nil];
    id best = nil;
    NSInteger bestCount = 0;
    for (id list in (NSArray *)DMCall(root, @"lists")) {
        for (id icon in (NSArray *)DMCall(list, @"icons")) {
            if (![DMBoolStr(icon, @"isFolderIcon") isEqualToString:@"Y"]) continue;
            NSInteger count = 0;
            for (id inner in (NSArray *)DMCall(DMCall(icon, @"folder"), @"lists"))
                for (id leaf in (NSArray *)DMCall(inner, @"icons"))
                    if ([jb containsObject:DMCall(leaf, @"leafIdentifier")]) count++;
            if (count > bestCount) { best = icon; bestCount = count; }
        }
    }
    if (best && nameOut) *nameOut = DMCall(best, @"displayName") ?: DMCall(DMCall(best, @"folder"), @"displayName");
    return best;
}

// Scroll the Home Screen to the folder's page, then open it (the jailbreak folder, and the folders attached to the Finder menu: FinderFolders.h). A
// folder in the Dock opens from the Dock, as a tap on it does (DMFFOpenDockFolder).
static void DMOpenHomeFolder(id icon, NSString *what) {
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    if (!icon || !mgr) { DMLog([NSString stringWithFormat:@"[folder] %@: not found", what]); return; }
    id dock = DMCall(DMCall(DMCall(mgr, @"iconModel"), @"rootFolder"), @"dock");
    SEL has = NSSelectorFromString(@"directlyContainsIcon:");
    if ([dock respondsToSelector:has] && ((BOOL (*)(id, SEL, id))objc_msgSend)(dock, has, icon)) { DMFFOpenDockFolder(icon, what); return; }
    SEL reveal = NSSelectorFromString(@"revealIcon:animated:completionHandler:");
    SEL open = NSSelectorFromString(@"openFolderIcon:location:animated:withCompletion:");
    if (![mgr respondsToSelector:open]) { DMLog(@"[folder] openFolderIcon:... is missing"); return; }
    __block BOOL opened = NO;
    void (^openIt)(void) = ^{
        if (opened) return;
        opened = YES;
        DMLog([NSString stringWithFormat:@"[folder] opening %@", what]);
        ((void (*)(id, SEL, id, id, BOOL, id))objc_msgSend)(mgr, open, icon, @"SBIconLocationRoot", YES, nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMLog([NSString stringWithFormat:@"[folder] hasOpenFolder=%@", DMBoolStr(mgr, @"hasOpenFolder")]);
        });
    };
    if ([mgr respondsToSelector:reveal]) {
        ((void (*)(id, SEL, id, BOOL, id))objc_msgSend)(mgr, reveal, icon, YES, ^{ dispatch_async(dispatch_get_main_queue(), openIt); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), openIt);  // if it never calls back
    } else {
        openIt();
    }
}
static void DMOpenJailbreakFolder(void) { DMOpenHomeFolder(DMFindJailbreakFolderIcon(NULL), @"the jailbreak folder"); }

// Opens a drop-down under a menu title: an overlay to catch outside taps, the panel, and the highlight pill.
static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) {
    // On the Lock Screen and the Cover Sheet (iOS reports both as UI-locked) the menus stay shut (M1 pipeline 2026-09-24): the menu window sits under the Cover Sheet, so a tap on a menu title there
    // opened a menu nobody could see (it showed up after unlocking), and nothing in the menus is meant to be used before unlocking anyway.
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[menu] the Lock Screen or Cover Sheet is up: menu not opened"); return; } }   // (pulled down while unlocked too: DMOpenMenu)
    if (DMGARefuses(@"menu")) return;
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);   // (a menu: the app keeps the keyboard, DMMenuKeysBegin)
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];
    DMAttachMenuHover(o, fg, host, btn);

    CGRect anchor = DMConvertToHost(fg, btn.frame, host);
    UIView *panel = DMMakeBarMenuPanel(items, host, anchor);
    CGRect pf = panel.frame;
    pf.origin = CGPointMake(DMMenuOriginX(fg, host, anchor, pf.size.width), CGRectGetMaxY(anchor) + 2.0);
    panel.frame = pf;
    [o addSubview:panel];
    DMAXMenuPanel(panel, btn.accessibilityLabel);

    gPill = objc_getAssociatedObject(fg, pillKey);
    gPill.backgroundColor = [[(UILabel *)objc_getAssociatedObject(fg, labelKey) textColor] colorWithAlphaComponent:0.25];
    gPill.hidden = NO;

    { id lab = objc_getAssociatedObject(fg, labelKey); DMLogMenuGeometry([lab isKindOfClass:[UILabel class]] ? ([(UILabel *)lab text] ?: @"?") : @"icon", fg, btn, host, panel); }
    if (MSBDMenuOpenFade() > 0.0) {   // (a menu is there at once, as a Mac's; the move held: the old fade in)
        panel.alpha = 0.0;
        [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];
    }
    static int styleLogs = 0;
    if (styleLogs++ < 6) DMLog([NSString stringWithFormat:@"[style] menu opened: window style=%ld, system (screen) style=%ld, menu uses %ld",
                                (long)host.window.traitCollection.userInterfaceStyle, (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle,
                                (long)o.traitCollection.userInterfaceStyle]);
}

// ==== SECTION: AppMenus.h ====
// statusbar/AppMenus.h -- the app's own menus in the menu bar (1.8.5 item 3), SpringBoard's side. Included by StatusBar.x after Finder.h.
//
// With an app in front, the bar shows that app's own menus as on a Mac: File before our Edit, then Format, View, History, Bookmarks, Tabs and
// Actions -- each only when the app really has commands for it -- before our Go and Window. The app says what it has (appbridge/AppMenus.h: its
// main menu and its responders' key commands, only those that can act now, sorted by common/AppMenuRules.h); its Edit commands that our Edit menu
// doesn't have already are added under ours. A row picked is sent back to the app, which performs that command as its own shortcut would, so the
// menus work without a hardware keyboard. Every engine (the app in front is the bar's app, windowed or full screen); our Finder window keeps its
// own File, Edit and View.
//
// When the app is asked: when it comes to the front (DMAMFrontSeen, from the bar's layout), when MacAppBridge has just started in the app in front
// (its "menushere": the ask sent at a cold launch comes before it can hear it, B12), after a row of it is picked, a second after a tap in it or
// its "menuschanged" (a shortcut, another window made key, what it offers moving with no tap: B12's thin first answer; never while one of our
// menus, dialogs, questions or panels is open: gOverlay), and again when one of its titles is opened (the menu then shows the fresh answer, or the
// last one if the app is slow to answer, after 0.3 s). The titles fit in the room our own titles leave: ours (Go, Window, Audio) are laid out
// first, and an app title that doesn't fit whole is left out, last ones first (DMAMFitTitles) -- the bar never gets more crowded than the room it
// has. While one of our menus or panels is open, the bar keeps the app's titles it shows and lays out what came meanwhile once it is closed
// (DMAMTitlesToLay: no title moves under it, F-7); so it does while a finger is on one of its titles, until it lifts (F-7b).
//
// Settings > Status Bar > Show Apps' Own Menus, on unless switched off (1.8.6; gAMOn, DMAMApplyPref): off, no app is asked, no title shows, nothing is
// added under our Edit menu's Find, and MacAppBridge makes no snapshot in any app -- the bar is as it was before the feature.
#include <notify.h>
#include <sys/stat.h>

static BOOL gAMOn = YES;                                              // Show Apps' Own Menus (DMAMApplyPref, from DMLoadPrefs; on unless switched off)
#define kDMAMSwitchName "com.besiktasliseba.appbridge.appmenus"        // (published for MacAppBridge in every app: 1 on, 2 off; never published is on)
static NSMutableDictionary<NSString *, NSDictionary *> *gAMSnap;      // bundle -> the app's last answer (from its scene action: DMAMAsk)
static NSMutableDictionary<NSString *, NSNumber *> *gAMAskedAt;       // bundle -> when it was last asked (CACurrentMediaTime)
static NSMutableDictionary<NSString *, NSNumber *> *gAMReadyTokens;   // bundle -> its words' registrations made (once per app: touched, menuschanged, menushere)
static NSMutableDictionary<NSString *, NSNumber *> *gAMFailedAt;      // bundle -> when its answer last couldn't be read (asked again after 30 s)
static NSString *gAMPendingBundle;                                     // a title was opened: its menu waits for this app's fresh answer
static dispatch_block_t gAMPendingOpen;
// (1.8.8.2, B69: each display's bar names its own display's front, so the app a bar shows the menus of may not be the active one. The app each display's
//  bar last laid out -- 0 the iPad's bars, 1 another display's: DMAMFrontSeenOn --; an app on a bar is "in front" for the asks below, as the active app
//  is, so a bar's app that isn't the active one still gets its menus asked again after its "menushere", its thin first answer or its "menuschanged"
//  (B69 review: B12's late titles again on the other display's bar). The iPad alone: the active app only, as before)
static NSString *gAMBarLast[2];
static BOOL DMAMInFront(NSString *b) {
    if ([[DMActiveApp() bundleIdentifier] isEqualToString:b]) return YES;
    return b.length && DMBarFrontTV() && ([gAMBarLast[0] isEqualToString:b] || [gAMBarLast[1] isEqualToString:b]);
}

static uint32_t DMAMHash(NSString *b) { uint32_t h = 2166136261u; for (const char *c = b.UTF8String; *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; } return h; }
static NSArray<NSString *> *DMAMTitlesIn(NSDictionary *snap) {
    NSMutableArray *t = [NSMutableArray array];
    for (NSDictionary *m in snap[@"m"]) if ([m isKindOfClass:[NSDictionary class]] && [m[@"t"] isKindOfClass:[NSString class]]) [t addObject:m[@"t"]];
    return t;
}
// Validates and normalizes a snapshot dictionary: every field of the expected type, only known menu titles (MSBDAppMenuOrder, each once),
// at most kMSBDAppMenuMaxItems rows each. nil: not a valid answer for this bundle.
static NSDictionary *DMAMAskClean(NSDictionary *d, NSString *bundle) {
    if (![d isKindOfClass:[NSDictionary class]] || ![d[@"b"] isEqual:bundle] || ![d[@"m"] isKindOfClass:[NSArray class]]
        || ![d[@"n"] isKindOfClass:[NSNumber class]] || ![d[@"p"] isKindOfClass:[NSNumber class]]) return nil;   // (n: the process's nonce, p: its pid)
    NSArray<NSString *> *known = MSBDAppMenuOrder();
    NSMutableArray *menus = [NSMutableArray array];
    NSMutableSet<NSString *> *titles = [NSMutableSet set];
    for (NSDictionary *m in d[@"m"]) {
        if (![m isKindOfClass:[NSDictionary class]] || ![m[@"t"] isKindOfClass:[NSString class]] || ![m[@"r"] isKindOfClass:[NSArray class]]) continue;
        if (![known containsObject:m[@"t"]] || [titles containsObject:m[@"t"]]) continue;
        [titles addObject:m[@"t"]];
        NSMutableArray *rows = [NSMutableArray array];
        NSUInteger n = 0;
        for (NSDictionary *r in m[@"r"]) {
            if (![r isKindOfClass:[NSDictionary class]]) continue;
            if (r[@"s"]) { [rows addObject:@{@"s": @YES}]; continue; }
            if (![r[@"t"] isKindOfClass:[NSString class]] || ![(NSString *)r[@"t"] length] || ![r[@"x"] isKindOfClass:[NSNumber class]]) continue;
            if (n++ >= kMSBDAppMenuMaxItems) break;
            NSMutableDictionary *row = [@{@"t": r[@"t"], @"x": r[@"x"], @"e": @([r[@"e"] isKindOfClass:[NSNumber class]] && [r[@"e"] boolValue])} mutableCopy];
            if ([r[@"h"] isKindOfClass:[NSString class]]) row[@"h"] = r[@"h"];
            if ([r[@"k"] isKindOfClass:[NSNumber class]] && [r[@"k"] boolValue]) row[@"k"] = @YES;
            [rows addObject:row];
        }
        if (n) [menus addObject:@{@"t": m[@"t"], @"r": rows}];
    }
    return @{@"b": bundle, @"m": menus, @"n": d[@"n"], @"p": d[@"p"], @"partial": @([d[@"partial"] isKindOfClass:[NSNumber class]] && [d[@"partial"] boolValue])};
}
static void DMAMAskSoon(NSString *bundle, double delay);   // (below)
// Consumes the response bytes of MSBDABChanMenusAsk. Empty bytes mean no answer (switch off, uninjected process, or timeout) and leave current state
// unchanged; malformed bytes back off retries for 30 s.
static void DMAMAskTake(NSString *bundle, NSData *data) {
    if (!gAMOn || !data.length) return;   // (an answer that comes in after the switch went off; or none)
    id plist = data.length <= MSBD_AB_MAX_DATA ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:nil] : nil;
    NSDictionary *d = DMAMAskClean(plist, bundle);
    if (!d) {
        DMLog([NSString stringWithFormat:@"[appmenus] %@: no answer to read (not its own, or not a property list)", bundle]);
        if (!gAMFailedAt) gAMFailedAt = [NSMutableDictionary dictionary];
        gAMFailedAt[bundle] = @(CACurrentMediaTime());   // (DMAMFrontSeen asks again only after 30 s, not at every layout)
    } else {
        [gAMFailedAt removeObjectForKey:bundle];
        if (!gAMSnap) gAMSnap = [NSMutableDictionary dictionary];
        BOOL changed = ![DMAMTitlesIn(gAMSnap[bundle]) isEqualToArray:DMAMTitlesIn(d)];
        gAMSnap[bundle] = d;
        if (changed) {
            DMLog([NSString stringWithFormat:@"[appmenus] %@: menus %@", bundle, [DMAMTitlesIn(d) componentsJoinedByString:@", "] ?: @"none"]);
            for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        }
        // (a thin answer, taken while the app was still coming forward: asked again in 1 s, at most 3 times in a row -- review M5)
        static NSMutableDictionary<NSString *, NSNumber *> *partialTries;
        if (!partialTries) partialTries = [NSMutableDictionary dictionary];
        if ([d[@"partial"] boolValue]) {
            NSUInteger n = partialTries[bundle].unsignedIntegerValue + 1;
            partialTries[bundle] = @(n);
            if (n <= 3) DMAMAskSoon(bundle, 1.0);
        } else [partialTries removeObjectForKey:bundle];
    }
    if (gAMPendingOpen && [gAMPendingBundle isEqualToString:bundle]) { dispatch_block_t b = gAMPendingOpen; gAMPendingOpen = nil; gAMPendingBundle = nil; b(); }
}
// Asks the app what it offers now (force: whatever the time since the last ask).
static void DMAMAsk(NSString *bundle, BOOL force) {
    if (!gAMOn || !bundle.length) return;
    if (!gAMAskedAt) { gAMAskedAt = [NSMutableDictionary dictionary]; gAMReadyTokens = [NSMutableDictionary dictionary]; }
    CFTimeInterval now = CACurrentMediaTime();
    if (!force && gAMAskedAt[bundle] && now - gAMAskedAt[bundle].doubleValue < 2.0) return;
    uint32_t h = DMAMHash(bundle);
    if (!gAMReadyTokens[bundle]) {
        gAMReadyTokens[bundle] = @YES;
        NSString *b = [bundle copy];
        // (a tap in the app -- MacAppBridge posts "touched" for every one --: what it offers may have changed with it, a page loaded, a field focused,
        //  another of its windows forward; asked again once its taps have stopped for 1 s, while it is the app in front -- review M5)
        char touched[96]; snprintf(touched, sizeof touched, "com.besiktasliseba.appbridge.touched.%08x", h);
        int tapToken = 0;
        notify_register_dispatch(touched, &tapToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAskSoon(b, 1.0); });
        // (... and a shortcut from a keyboard, Return, another of its windows made key: MacAppBridge's "menuschanged", the same way)
        char changed[96]; snprintf(changed, sizeof changed, "com.besiktasliseba.appbridge.menuschanged.%08x", h);
        int changedToken = 0;
        notify_register_dispatch(changed, &changedToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAskSoon(b, 1.0); });
        // (... and MacAppBridge has just registered in it (its "menushere", once per process): an ask sent before that was lost -- at a cold launch
        //  the one sent when it came to the front always is (B12: Reynard, Maps, Clock on the M1, 20 Nov; the titles waited up to a minute) --, so it
        //  is asked again at once, while it is the app in front)
        char here[96]; snprintf(here, sizeof here, "com.besiktasliseba.appbridge.menushere.%08x", h);
        int hereToken = 0;
        notify_register_dispatch(here, &hereToken, dispatch_get_main_queue(), ^(int t) { if (gAMOn && DMAMInFront(b)) DMAMAsk(b, YES); });
    }
    NSString *ab = [bundle copy];
    static NSMutableDictionary<NSString *, NSNumber *> *noSceneTries;
    if (!noSceneTries) noSceneTries = [NSMutableDictionary dictionary];
    BOOL sent = DMBridgeSend(bundle, MSBDABChanMenusAsk, 0, nil, nil, ^(NSArray<NSNumber *> *reports, NSData *data) { (void)reports; DMAMAskTake(ab, data); });
    if (sent) {
        gAMAskedAt[bundle] = @(now);
        [noSceneTries removeObjectForKey:bundle];
    } else {
        NSUInteger tries = noSceneTries[bundle].unsignedIntegerValue;
        if (tries < 3) {
            noSceneTries[bundle] = @(tries + 1);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gAMOn && !gOverlay && !gAMSnap[ab] && DMAMInFront(ab)) DMAMAsk(ab, NO);
            });
        } else {
            gAMAskedAt[bundle] = @(now);
            [noSceneTries removeObjectForKey:bundle];
        }
    }
}
// Asked again a moment from now (a tap in the app, a row picked, a thin answer), once nothing else has asked for that in the meantime, and only
// while it is still the app in front (review M5: before, the titles stayed as the first answer had them while the app stayed in front). Not while
// one of our menus, dialogs, questions or panels is open (gOverlay; B12: the app says what it offers moved with no tap now, Maps' home card filling
// in): the bar keeps its titles under it anyway (DMAMTitlesToLay, F-7), so what moved meanwhile is asked once, at most a second after it is closed.
static void DMAMAskSoon(NSString *bundle, double delay) {
    static NSUInteger seq = 0;
    NSUInteger mine = ++seq;
    NSString *b = [bundle copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != seq || !gAMOn || !DMAMInFront(b)) return;
        if (gOverlay) { DMAMAskSoon(b, 1.0); return; }
        DMAMAsk(b, YES);
    });
}
static int DMAMPid(SBApplication *app) {   // (the app's process now; 0: none, or not known)
    id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
    SEL pid = NSSelectorFromString(@"pid");
    return [ps respondsToSelector:pid] ? ((int (*)(id, SEL))objc_msgSend)(ps, pid) : 0;
}
// The bar's layout saw this app in front (nil: none -- the Home Screen, our Finder window --, so the same app coming back is asked again): asked
// when it is a new one in front, else only while no answer from its process is in (at most every 2 s). An answer from a process that has gone
// (the app was relaunched: its titles may differ) is dropped. The layout runs often; the app is not asked again for each one.
// (1.8.8.2, B69 E: each display's bar names its own display's front, so each has its own "last" -- display 0 the iPad's bars, 1 another display's;
//  with one "last", two bars with two apps asked both apps again at every layout)
static void DMAMFrontSeenOn(SBApplication *app, int display) {
    NSString * __strong *last = &gAMBarLast[display ? 1 : 0];
    NSString *bundle = [app bundleIdentifier];
    if (!bundle.length) { *last = nil; return; }
    if (![bundle isEqualToString:*last]) { *last = [bundle copy]; DMAMAsk(bundle, YES); return; }
    int pid = DMAMPid(app);
    if (gAMSnap[bundle] && pid > 0 && [gAMSnap[bundle][@"p"] intValue] != pid) {
        DMLog([NSString stringWithFormat:@"[appmenus] %@: its answer was from a process that has gone", bundle]);
        [gAMSnap removeObjectForKey:bundle];
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    }
    if (gAMSnap[bundle]) return;
    NSNumber *failed = gAMFailedAt[bundle];   // (an answer it couldn't read: not every 2 s, review L4)
    if (failed && CACurrentMediaTime() - failed.doubleValue < 30.0) return;
    DMAMAsk(bundle, NO);
}
// The titles of the app's own menus the bar can show (Edit is ours: its rows go in our Edit menu).
static NSArray<NSString *> *DMAMTitles(NSString *bundle) {
    NSMutableArray *t = [NSMutableArray array];
    for (NSString *s in DMAMTitlesIn(gAMSnap[bundle])) if (![s isEqualToString:kMSBDAppMenuEdit] && t.count < kMSBDAppMenuSlots) [t addObject:s];
    return t;
}
// The titles a copy of the bar lays out for the app in front (bundle; nil: none, or Show Apps' Own Menus off). While one of our menus or panels
// is open on its screen they stay as that copy laid them out last with nothing of ours open, none for an app it hadn't laid out then (F-7, p08's
// rows on the 17.5, 20 Nov: Go opened in the first second of Maps' cold launch; the first answer, asked by Maps' word, laid File and View in under
// it, so Go and its highlight moved ~97 pt right while its menu hung where it was, and the closing tap opened Edit). Every answer still comes in
// (gAMSnap: the next menu's rows, our Edit's extras); only what the bar shows waits, whatever brought it (the app's word, a title's late answer,
// the minute's layout, a move asked for, a process gone, another app in front), until the last of ours is gone (DMAMOverlayGone). A menu on the
// TV holds only the TV's bars, and one on the iPad only the iPad's: the other screen stays in use beside it (DMSMOurMenuOpenOn's rule).
static const void *kAMLaidKey = &kAMLaidKey;   // (per copy: @[bundle, titles] as laid out with nothing of ours open)
static BOOL gAMHeld;                           // (a copy kept its titles under one of ours or a finger: laid out again once it is gone or lifts)
// A copy also keeps them while one of its titles is under a finger (UIKit tracks the touch on its button: the app's name, the app's own titles,
// ours). A layout then moved the button from under the finger, UIKit ended the touch outside it, and the tap opened nothing (F-7b, p08's device
// rows, 20 Nov: a tap on Go 23 ms before Maps' first answer re-laid the bar). The end of every title's touch, lifted inside or outside it or
// taken by a system gesture, lays the bar out again (DMAMTitleTouchEnded, from each title's button: DMLayoutTitle).
static const void *kAMTitleButtonsKey = &kAMTitleButtonsKey;   // (per copy: its titles' buttons, weak, added by DMLayoutTitle as it makes them)
static BOOL DMAMTitleTouched(UIView *fg) {
    for (UIControl *b in (NSHashTable *)objc_getAssociatedObject(fg, kAMTitleButtonsKey)) if (b.tracking) return YES;
    return NO;
}
// (noinline: a function of its own in a release build too, so the crash map has it under the AppMenus.h rule, Show Apps' Own Menus; -Os put it
//  inside the bar's layout, whose crash is Stock status bar mode's)
__attribute__((noinline)) static NSArray<NSString *> *DMAMTitlesToLay(UIView *fg, NSString *bundle) {
    NSArray<NSString *> *want = bundle.length ? DMAMTitles(bundle) : @[];
    NSArray *laid = objc_getAssociatedObject(fg, kAMLaidKey);
    UIScreen *ms = [UIScreen mainScreen];
    BOOL menu = gOverlay && (fg.window.screen ?: ms) == (gOverlay.window.screen ?: ms);   // (one of ours open on its screen)
    if (!menu && !(bundle.length && DMAMTitleTouched(fg))) {
        if (!bundle.length) { if (laid) objc_setAssociatedObject(fg, kAMLaidKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        else if (![laid[0] isEqual:bundle] || ![laid[1] isEqual:want]) objc_setAssociatedObject(fg, kAMLaidKey, @[[bundle copy], want], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return want;
    }
    NSArray<NSString *> *held = bundle.length && [laid[0] isEqual:bundle] ? laid[1] : @[];
    if (!gAMHeld && ![held isEqualToArray:want]) {
        gAMHeld = YES;
        DMLog([NSString stringWithFormat:menu ? @"[appmenus] %@: menus %@ wait for our menu or panel to close (the bar keeps %@)"
                                              : @"[appmenus] %@: menus %@ wait for the finger on a title to lift (the bar keeps %@)", bundle,
               want.count ? [want componentsJoinedByString:@", "] : @"none", held.count ? [held componentsJoinedByString:@", "] : @"none"]);
    }
    return held;
}
// The touch on one of the bar's titles ended (any copy's): a copy that kept its titles for it is laid out again, a turn later, once UIKit no longer
// tracks it (its actions run inside that touch's end). What the tap opened is open by then, and keeps them still until it closes.
// (noinline: called from the titles' buttons in StatusBar.x; its own crash-map place, Show Apps' Own Menus, as DMAMTitlesToLay's)
__attribute__((noinline)) static void DMAMTitleTouchEnded(void) {
    if (!gAMHeld) return;   // (nothing waited)
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gAMHeld) return;
        gAMHeld = NO;
        DMLog(@"[appmenus] the finger on a title lifted: the bar is laid out again with the menus that waited");
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
    });
}
// One of our menus or panels went (closed, or removed at once for the next one: DMCloseOverlay, DMRemoveOverlayNow): a copy that kept its titles
// under it is laid out again. Removed for the next menu (a switch from one title to another), that layout comes after the next one is open and
// keeps them still; once the last is gone it shows what came meanwhile.
static void DMAMOverlayGone(void) {
    if (!gAMHeld) return;
    gAMHeld = NO;
    DMLog(@"[appmenus] our menu or panel is gone: the bar is laid out again with the menus that waited");
    for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
}
static void DMAMRowsPerform(NSString *bundle, uint32_t nonce, uint32_t key) {
    DMBridgeSend(bundle, MSBDABChanMenuAct, MSBDAppMenuActState(key, nonce), nil, nil, nil);
}
// The rows of one of the app's menus, from its last answer; a row picked is performed by the app.
static NSArray *DMAMRows(NSString *bundle, NSString *menu) {
    NSDictionary *snap = gAMSnap[bundle];
    uint32_t nonce = [snap[@"n"] unsignedIntValue];
    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *m in snap[@"m"]) {
        if (![m isKindOfClass:[NSDictionary class]] || ![m[@"t"] isEqual:menu]) continue;
        for (NSDictionary *r in m[@"r"]) {
            if (![r isKindOfClass:[NSDictionary class]]) continue;
            if (r[@"s"]) { if (items.count && items.lastObject != [NSNull null]) [items addObject:[NSNull null]]; continue; }
            NSString *title = [r[@"t"] isKindOfClass:[NSString class]] ? r[@"t"] : nil;
            if (!title.length) continue;
            uint32_t key = [r[@"x"] unsignedIntValue];   // (what the command is: the app finds it in what it offers when the row is picked)
            NSString *b = [bundle copy];
            DMRow *row = [[DMRow alloc] initWithTitle:title enabled:[r[@"e"] boolValue] handler:DMCloseThen(^{
                DMLog([NSString stringWithFormat:@"[appmenus] %@ > row %08x picked: sent to %@", menu, key, b]);   // (its key, not its title: user content, review L9)
                DMAMRowsPerform(b, nonce, key);
                DMAMAsk(b, YES);   // (what it offers may change with it: Show/Hide, Back)
                DMAMAskSoon(b, 0.8);   // (... and once what it started has settled: a new tab, its address field focused -- review M5)
            })];
            if ([r[@"h"] isKindOfClass:[NSString class]]) row.hint = r[@"h"];
            row.checked = [r[@"k"] boolValue];
            [items addObject:row];
        }
    }
    while (items.lastObject == [NSNull null]) [items removeLastObject];
    return items;
}

// The slots' titles as laid out for this copy (slot i -> the menu's title).
static const void *kAMShownKey = &kAMShownKey;
static void DMAMHideSlots(UIView *fg, NSUInteger from) {
    for (NSUInteger i = from; i < kMSBDAppMenuSlots; i++) {
        ((UIView *)objc_getAssociatedObject(fg, &gAMLabelKeys[i])).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, &gAMButtonKeys[i])).hidden = YES;
        ((UIView *)objc_getAssociatedObject(fg, &gAMPillKeys[i])).hidden = YES;
    }
}
static NSInteger DMAMSlotOf(UIButton *b) {
    UIView *fg = b.superview;
    if (!fg) return -1;
    for (NSInteger i = 0; i < kMSBDAppMenuSlots; i++) if (b == objc_getAssociatedObject(fg, &gAMButtonKeys[i])) return i;
    return -1;
}
static void DMOpenAppOwnMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    UIView *fg = btn.superview;
    NSInteger slot = DMAMSlotOf(btn);
    NSArray<NSString *> *shown = objc_getAssociatedObject(fg, kAMShownKey);
    if (slot < 0 || slot >= (NSInteger)shown.count) return;
    NSString *menu = shown[slot];
    NSString *barKey = nil; BOOL otherBar = NO;   // (B69: the app of this bar's own display -- its own menus; the iPad alone: the active app, as before)
    SBApplication *barApp = DMExternalScreenOf(btn) || DMBarFrontTV() ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;
    NSString *bundle = [(otherBar ? barApp : DMActiveApp()) bundleIdentifier];
    if (!bundle.length || !gAMOn) return;
    __weak UIView *weakFg = fg;
    dispatch_block_t open = ^{
        UIView *f = weakFg;
        if (!f || gOverlay) return;   // (gone meanwhile, or another menu opened)
        // (the fresh answer may have changed the titles -- History before Tabs now --: laid out first, the menu hangs under the slot that shows its
        //  title now; gone, it doesn't open. Before, it opened under the slot tapped, which the next layout renamed -- review L6)
        [f layoutIfNeeded];
        NSUInteger i = [(NSArray *)objc_getAssociatedObject(f, kAMShownKey) indexOfObject:menu];
        UIButton *b = i < kMSBDAppMenuSlots ? objc_getAssociatedObject(f, &gAMButtonKeys[i]) : nil;   // (NSNotFound: not shown)
        if ((!b || b.hidden) && DMStripReveal(f, menu)) {   // (put past the titles the scrolling strip shows: it moves to show it, 1.8.8.2 MenuStrip.h)
            i = [(NSArray *)objc_getAssociatedObject(f, kAMShownKey) indexOfObject:menu];
            b = i < kMSBDAppMenuSlots ? objc_getAssociatedObject(f, &gAMButtonKeys[i]) : nil;
        }
        if (!b || b.hidden) { DMLog([NSString stringWithFormat:@"[appmenus] %@ menu of %@ not shown any more: not opened", menu, bundle]); return; }
        NSArray *items = DMAMRows(bundle, menu);
        if (!items.count) items = @[[[DMRow alloc] initWithTitle:@"Nothing here right now" enabled:NO handler:nil]];
        DMPresentMenu(b, &gAMLabelKeys[i], &gAMPillKeys[i], items);
        DMLog([NSString stringWithFormat:@"[appmenus] %@ menu of %@ opened (%lu rows)", menu, bundle, (unsigned long)items.count]);
    };
    gAMPendingBundle = [bundle copy]; gAMPendingOpen = [open copy];
    DMAMAsk(bundle, YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!gAMPendingOpen || ![gAMPendingBundle isEqualToString:bundle]) return;
        dispatch_block_t b = gAMPendingOpen; gAMPendingOpen = nil; gAMPendingBundle = nil;
        DMLog([NSString stringWithFormat:@"[appmenus] %@ didn't answer in 0.3 s: its last answer is shown", bundle]);
        b();
    });
}
// The app's Edit commands our Edit menu doesn't have, for under ours (none: an empty list).
static NSArray *DMAMEditExtras(NSString *bundle) { return gAMOn && bundle.length ? DMAMRows(bundle, kMSBDAppMenuEdit) : @[]; }

// Show Apps' Own Menus set (DMLoadPrefs: at the start, and after each change in Settings, which lays the bar out again): published for MacAppBridge,
// whose ask and pick handlers do nothing with it off; off, what the apps answered is forgotten. Posted too, at every change (and at SpringBoard's
// start): the apps read the state again only after a post (appbridge/AppMenus.h MABMenusOn).
// (noinline: a function of its own in a release build, so the crash map has it under the AppMenus.h rule, Show Apps' Own Menus; -Os put it inside
//  StatusBar.x's DMLoadPrefs, whose section is Clock Opens Today's)
__attribute__((noinline)) static void DMAMApplyPref(BOOL on) {
    static int token = 0; static uint64_t published = 0;   // (the token is kept: notifyd forgets a name's state once nobody holds it)
    if (!token && notify_register_check(kDMAMSwitchName, &token) != NOTIFY_STATUS_OK) token = 0;
    uint64_t want = on ? 1 : 2;
    if (token && want != published) { notify_set_state(token, want); notify_post(kDMAMSwitchName); published = want; }
    if (on == gAMOn) return;
    gAMOn = on;
    DMLog([NSString stringWithFormat:@"[appmenus] Show Apps' Own Menus %@", on ? @"on" : @"off"]);
    if (!on) { [gAMSnap removeAllObjects]; [gAMAskedAt removeAllObjects]; gAMPendingOpen = nil; gAMPendingBundle = nil; }
}

// The width a title takes in the bar (as DMLayoutTitle lays it out: the regular weight, the bar's font size). Measured once per size and text
// (review L3: the layout runs many times while an app opens or closes -- DMLayoutTitle keeps its sizes for the same reason, S-5).
static CGFloat DMAMTitleWidth(NSString *text, UIFont *baseFont) {
    static NSMutableDictionary<NSString *, NSNumber *> *widths;
    if (!widths) widths = [NSMutableDictionary dictionary];
    NSString *k = [NSString stringWithFormat:@"%.2f|%@", baseFont.pointSize, text ?: @""];
    NSNumber *w = widths[k];
    if (!w) {
        UIFont *f = [UIFont systemFontOfSize:baseFont.pointSize weight:UIFontWeightRegular];
        w = @(ceil([text ?: @"" sizeWithAttributes:@{NSFontAttributeName: f ?: baseFont}].width));
        if (widths.count >= 64) [widths removeAllObjects];   // (our titles and the app menus' few, at three sizes: never near this)
        widths[k] = w;
    }
    return w.doubleValue;
}
// ==== END SECTION: AppMenus.h ====

// ==== SECTION: EditMenuRoom.h ====
// statusbar/EditMenuRoom.h: UIKit's edit menu over the keyboard in a turned SpringBoard (1.8.8.2): the keyboard's room under an edit menu worked
// out in one space. Included by StatusBar.x (SpringBoard only), put in by its %ctor (DMEditMenuRoomInit). The rule: common/EditMenuRoom.h. Mac test
// tools/test-editmenuroom.sh.
//
// The fault is UIKit's, in SpringBoard: an edit menu (Cut, Copy, Paste: a name renamed on the desktop, a sticky note, Finder's and TextEdit's
// fields, a Home Screen folder's name) gets its container's bounds less -[_UIEditMenuPresentation _preferredContentInsetsForContainerView]
// (iPadOS 16) or -[_UIEditMenuContentPresentation _preferredContentInsetsForContainerViewWithConfiguration:] (iPadOS 18, the same formula and
// one more guard). For a container in a text effects window that takes the keyboard from -[UIKeyboardSceneDelegate
// visibleInputViewFrameInView:], which converts it from the keyboard window's screen space into view.window.windowScene.coordinateSpace and
// stops there. In an app the scene's space is the window's. SpringBoard's window scene stays in the screen's fixed portrait space while its
// interface is turned: in landscape the docked keyboard {0, 360, 1024, 408} arrived as {0, 0, 408, 1024}, its top 0, the bottom inset 774 in a
// 768 point container, and UIKit pinned the menu above the top edge, under the menu bar (read on iPadOS 16.7.7 in landscape: 774 exactly).
// UIKit's other branch (any other window: -verticalOverlapForView:usingKeyboardInfo:) converts on from the scene's space into the view and is
// right in every space.
//
// So, in SpringBoard only, a pass-through of that method keeps UIKit's answer except where the two spaces differ (landscape either way, upside
// down) on the iPad's own screen, UIKit's own conditions for the keyboard branch hold and UIKit's bottom inset is its formula on the frame it read
// (MSBDEditMenuIsUIKits: an answer made another way, a guard or formula of an iPadOS not read here, or another tweak's change, is kept): there the
// bottom inset is UIKit's formula again with the keyboard taken the last step into the container, the call UIKit's other branch makes
// ([scene.coordinateSpace convertRect:toCoordinateSpace:]). Top, left and right stay UIKit's. A container on another display (the TV, which never
// turns; SpringBoard's keyboard is on the iPad's own screen) keeps UIKit's answer whatever its spaces. Both shapes are checked at the start by
// class, selector and type encoding, and so is every UIKit call the fix makes; anything missing or of another shape: no hook, UIKit's own. A piece
// of the status bar for the crash guard (tools/crashmap-rules.txt, editMenuRoom): its decision and start-up check are the piece's, the two
// pass-throughs transparent (on every SpringBoard edit menu's layout once in). It patches Apple's code inside SpringBoard: every SpringBoard edit
// menu in a turned SpringBoard benefits.
#include "../common/EditMenuRoom.h"
#define MSBD_EDIT_MENU_PIECE "editMenuRoom"   // (no Settings row: the crash guard turns it off as a piece, its target in tools/crashmap-rules.txt, until Turn Back On)

@protocol DMEditMenuKeyboard   // (UIKit's keyboard scene delegate as the fix calls it; checked at the start, DMEditMenuRoomInit)
- (BOOL)isOnScreen;
- (CGRect)visibleInputViewFrameInView:(UIView *)view;
@end
static Class gDMEditMenuKeyboardClass;   // (UIKeyboardSceneDelegate, once its calls are checked)
static NSString *gDMEditMenuSigObj, *gDMEditMenuSigBool;   // (the shapes of an object getter and a BOOL getter as the fix calls them, made at the start)

// The presentation's container: its -containerView (an object getter: 16's class, 18's in-process subclass), else its _containerView ivar.
static UIView *DMEditMenuContainer(id p) {
    SEL s = sel_registerName("containerView");
    Method m = p ? class_getInstanceMethod(object_getClass(p), s) : NULL;
    id c = nil;
    if (m && [DMSMSigOfMethod(m) isEqualToString:gDMEditMenuSigObj]) c = ((id (*)(id, SEL))objc_msgSend)(p, s);
    else if (p) {
        Ivar iv = class_getInstanceVariable(object_getClass(p), "_containerView");
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (t && t[0] == '@') c = object_getIvar(p, iv);
    }
    return [c isKindOfClass:[UIView class]] ? c : nil;
}
// A BOOL getter of UIKit's, asked only where it answers one (the window's two were checked at the start; the configuration's here).
static BOOL DMEditMenuAsk(id o, const char *name) {
    SEL s = sel_registerName(name);
    if (!o || ![o respondsToSelector:s]) return NO;
    Method m = class_getInstanceMethod(object_getClass(o), s);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:gDMEditMenuSigBool]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(o, s);
}
#if DEBUG
// How the container lies on the iPad's screen (1.8.8.2, B75 on iPadOS 17): on 17.5.1 in landscape the container lies in SpringBoard's fixed
// portrait space like its scene ({1024, 1366}: "the scene's space is the container's") and UIKit's bottom inset, 1372, puts the menu off the
// screen. 17's insets method is 16's formula (read in the 17.6.1 decompile, -[_UIEditMenuContentPresentation _preferredContentInsetsForContainerView],
// hooked there): the keyboard's frame is already in the container's space, so the room is not this fault's. Whether that container is drawn
// turned on the screen (its window turned by a layer above its view, unseen by view conversions) or upright for portrait decides the 17 fix,
// read on the device from this line: its frame in the screen's turned space and in the fixed one, the turn of its x axis there, its window's
// bounds, interface orientation and the two layers above the window's own, SpringBoard's orientation (the keyboard's frame on the screen: the
// [kbdock] lines).
static NSString *DMEditMenuLie(UIView *c) {
    UIWindow *w = c.window; UIScreen *s = [UIScreen mainScreen];
    if (!w || w.screen != s) return @"";
    id<UICoordinateSpace> scr = s.coordinateSpace;
    CGPoint o = [c convertPoint:CGPointZero toCoordinateSpace:scr], x = [c convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    long (^orient)(id) = ^long (id obj) {
        SEL io = sel_registerName([obj isKindOfClass:[UIWindow class]] ? "interfaceOrientation" : "activeInterfaceOrientation");
        Method m = obj ? class_getInstanceMethod(object_getClass(obj), io) : NULL;
        const char *t = m ? method_getTypeEncoding(m) : NULL;
        return t && (t[0] == 'q' || t[0] == 'l') ? ((long (*)(id, SEL))objc_msgSend)(obj, io) : -1;
    };
    NSString *(^tf)(CALayer *) = ^NSString *(CALayer *l) {
        if (!l) return @"-";
        CATransform3D t = l.transform;
        return [NSString stringWithFormat:@"[%.2f %.2f %.2f %.2f | %.1f %.1f]", t.m11, t.m12, t.m21, t.m22, t.m41, t.m42];
    };
    CALayer *above = w.layer.superlayer;
    return [NSString stringWithFormat:@"; on the screen %@ (its x axis at %.0f deg), in the fixed space %@; window %@ orientation %ld, layers above it %@ %@; SpringBoard's orientation %ld, screen %@",
        NSStringFromCGRect([c convertRect:c.bounds toCoordinateSpace:scr]), atan2(x.y - o.y, x.x - o.x) * 180.0 / M_PI, NSStringFromCGRect([c convertRect:c.bounds toCoordinateSpace:s.fixedCoordinateSpace]),
        NSStringFromCGSize(w.bounds.size), orient(w), tf(above), tf(above.superlayer), orient([UIApplication sharedApplication]), NSStringFromCGSize(s.bounds.size)];
}
// One line per container and case (and bottom inset): the method runs on every layout pass of a menu.
static void DMEditMenuNote(UIView *c, MSBDEditMenuCase why, UIEdgeInsets uikit, UIEdgeInsets mine, CGRect kb, CGRect kbIn) {
    static __weak UIView *lastC; static int lastWhy = -1; static double lastBottom = NAN;
    if (c == lastC && (int)why == lastWhy && (mine.bottom == lastBottom || (isnan(mine.bottom) && isnan(lastBottom)))) return;
    lastC = c; lastWhy = (int)why; lastBottom = mine.bottom;
    UIWindow *w = c.window;
    NSString *more = why == MSBDEditMenuRedo ? [NSString stringWithFormat:@": keyboard %@ in the scene's space, %@ in the container; bottom inset %.1f (UIKit's %.1f)",
                                                NSStringFromCGRect(kb), NSStringFromCGRect(kbIn), mine.bottom, uikit.bottom]
                   : why == MSBDEditMenuNotUIKits ? [NSString stringWithFormat:@": keyboard %@ in the scene's space; UIKit's formula on it %.1f, its answer %.1f", NSStringFromCGRect(kb),
                                                     MSBDEditMenuBottom(c.safeAreaInsets.bottom, CGRectGetMaxY(c.bounds), CGRectGetMinY(kb)), uikit.bottom] : @"";
    if (why == MSBDEditMenuSpacesSame || why == MSBDEditMenuRedo || why == MSBDEditMenuKept) more = [more stringByAppendingString:DMEditMenuLie(c)];
    DMLog([NSString stringWithFormat:@"[editmenu] %s; container %@ in %@ at level %.1f, scene space %@, insets %@%@", MSBDEditMenuCaseText(why), c ? NSStringFromCGRect(c.bounds) : @"-",
           w ? NSStringFromClass([w class]) : @"no window", w.windowLevel, w.windowScene ? NSStringFromCGRect(w.windowScene.coordinateSpace.bounds) : @"-", NSStringFromUIEdgeInsets(uikit), more]);
}
#endif
// The decision, out of line (the piece's): UIKit's answer, or its bottom inset worked out again with the keyboard in the container's space.
__attribute__((noinline)) static UIEdgeInsets DMEditMenuRoom(id presentation, UIEdgeInsets uikit, id configuration) {
    if (!pthread_main_np()) return uikit;   // (UIKit lays its menus out on the main thread)
    MSBDEditMenuCase why = MSBDEditMenuRedo;
    UIEdgeInsets mine = uikit;
    UIView *c = nil; CGRect kb = CGRectNull, kbIn = CGRectNull;
    double safe = 0.0, maxY = 0.0;   // (the container's safe area bottom and bounds' bottom, as UIKit's formula took them)
    @try {
        c = DMEditMenuContainer(presentation);
        UIWindow *w = c.window;
        id<UICoordinateSpace> space = w.windowScene.coordinateSpace;
        CGRect probe = MSBDEditMenuProbe();
        id<DMEditMenuKeyboard> ksd = nil;
#if DEBUG
        if (DMTestFlag("/tmp/msb-editmenu-uikit")) why = MSBDEditMenuKept;   // (debug: UIKit's answer, as 1.8.8.1, for a before and after on the device)
        else
#endif
        if (!c || !w || !space) why = MSBDEditMenuNoContainer;
        else if (MSBDEditMenuSpacesAgree(probe, [space convertRect:probe toCoordinateSpace:c])) why = MSBDEditMenuSpacesSame;
        else if (w.screen != [UIScreen mainScreen]) why = MSBDEditMenuOtherDisplay;   // (the TV: SpringBoard's keyboard is on the iPad's own screen)
        else if (DMEditMenuAsk(w, "_isRemoteKeyboardWindow")) why = MSBDEditMenuRemoteKeyboard;
        else if (configuration && DMEditMenuAsk(configuration, "_ignoresKeyboardAvoidance")) why = MSBDEditMenuIgnoresKeyboard;
        else if (!(ksd = ((id (*)(id, SEL))objc_msgSend)(gDMEditMenuKeyboardClass, sel_registerName("activeKeyboardSceneDelegate"))) || ![ksd isOnScreen]) why = MSBDEditMenuKeyboardOff;
        else if (!DMEditMenuAsk(w, "_isTextEffectsWindow")) why = MSBDEditMenuOtherBranch;
        else if (!MSBDEditMenuKeyboardUsable(kb = [ksd visibleInputViewFrameInView:c])) why = MSBDEditMenuKeyboardUnusable;
        else if (!MSBDEditMenuIsUIKits(uikit.bottom, safe = c.safeAreaInsets.bottom, maxY = CGRectGetMaxY(c.bounds), CGRectGetMinY(kb))) why = MSBDEditMenuNotUIKits;
        else if (!MSBDEditMenuKeyboardUsable(kbIn = [space convertRect:kb toCoordinateSpace:c])) why = MSBDEditMenuKeyboardUnusable;
        else {
            mine.bottom = MSBDEditMenuBottom(safe, maxY, CGRectGetMinY(kbIn));
            DM_FEATURE_MARK("edit-menu-room");
        }
    } @catch (NSException *e) { return uikit; }
#if DEBUG
    DMEditMenuNote(c, why, uikit, mine, kb, kbIn);
#else
    (void)why;   // (the case is only named in a DEBUG line)
#endif
    return mine;
}
// The pass-throughs, one per shape: UIKit's method first (or whoever hooked it before us), then the decision. Transparent for the crash guard.
static UIEdgeInsets (*o_DMEditMenuInsets16)(id, SEL);
static UIEdgeInsets DMEditMenuInsets16(id self, SEL _cmd) {
    UIEdgeInsets uikit = o_DMEditMenuInsets16(self, _cmd);
    return DMEditMenuRoom(self, uikit, nil);
}
static UIEdgeInsets (*o_DMEditMenuInsets18)(id, SEL, id);
static UIEdgeInsets DMEditMenuInsets18(id self, SEL _cmd, id configuration) {
    UIEdgeInsets uikit = o_DMEditMenuInsets18(self, _cmd, configuration);
    return DMEditMenuRoom(self, uikit, configuration);
}
// The method where the class has it itself, not from its superclass: the one place to hook it (iOS 18's _UIEditMenuContentPresentation is a
// _UIEditMenuPresentation).
static Method DMEditMenuOwnMethod(Class c, SEL s) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    Class up = c ? class_getSuperclass(c) : Nil;
    return m && (!up || class_getInstanceMethod(up, s) != m) ? m : NULL;
}
// At SpringBoard's start (StatusBar.x %ctor, with the Mac status bar): UIKit's calls the fix makes, each with the shape it calls them with, then
// each shape of the method, where one of the two classes has it itself, with its own type encoding: iPadOS 16's (_UIEditMenuPresentation, no
// argument), the iOS 18 code base's (_UIEditMenuContentPresentation, the configuration), and 17's (read on no Mac here: one of the two, on
// either class), each shape hooked once. Not after a crash in it (the piece on the guard's skip list).
__attribute__((noinline)) static void DMEditMenuRoomInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    if (MSBDCrashSkipped(MSBD_EDIT_MENU_PIECE)) { DMLog(@"[editmenu] off after a crash in it (the crash guard's piece editMenuRoom): UIKit's own edit menu room"); return; }
    NSString *obj = DMSMExpect(@encode(id), NULL), *yes = DMSMExpect(@encode(BOOL), NULL), *rect = DMSMExpect(@encode(CGRect), @encode(id), NULL);
    Class ksd = objc_getClass("UIKeyboardSceneDelegate"), win = objc_getClass("UIWindow");
    struct { Class c; const char *sel; BOOL meta; NSString *want; } calls[] = {
        { ksd, "activeKeyboardSceneDelegate", YES, obj }, { ksd, "isOnScreen", NO, yes }, { ksd, "visibleInputViewFrameInView:", NO, rect },
        { win, "_isRemoteKeyboardWindow", NO, yes }, { win, "_isTextEffectsWindow", NO, yes }, { win, "windowScene", NO, obj },
    };
    for (size_t i = 0; i < sizeof(calls) / sizeof(calls[0]); i++) {
        Method m = !calls[i].c ? NULL : calls[i].meta ? class_getClassMethod(calls[i].c, sel_registerName(calls[i].sel)) : class_getInstanceMethod(calls[i].c, sel_registerName(calls[i].sel));
        if (!m || ![DMSMSigOfMethod(m) isEqualToString:calls[i].want]) {
            DMLog([NSString stringWithFormat:@"[editmenu] %s is %s here: UIKit's own edit menu room", calls[i].sel, m ? method_getTypeEncoding(m) : "missing"]);
            return;
        }
    }
    gDMEditMenuKeyboardClass = ksd; gDMEditMenuSigObj = obj; gDMEditMenuSigBool = yes;
    Class classes[2] = { objc_getClass("_UIEditMenuPresentation"), objc_getClass("_UIEditMenuContentPresentation") };
    SEL s16 = sel_registerName("_preferredContentInsetsForContainerView"), s18 = sel_registerName("_preferredContentInsetsForContainerViewWithConfiguration:");
    NSString *want16 = DMSMExpect(@encode(UIEdgeInsets), NULL), *want18 = DMSMExpect(@encode(UIEdgeInsets), @encode(id), NULL);
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    for (int i = 0; i < 2; i++) for (int k = 0; k < 2; k++) {
        SEL s = k ? s18 : s16;
        Method m = DMEditMenuOwnMethod(classes[i], s);
        if (!m) continue;
        BOOL shape = [DMSMSigOfMethod(m) isEqualToString:k ? want18 : want16], first = k ? !o_DMEditMenuInsets18 : !o_DMEditMenuInsets16;
        if (shape && first && !k) MSHookMessageEx(classes[i], s, (IMP)DMEditMenuInsets16, (IMP *)&o_DMEditMenuInsets16);
        if (shape && first && k) MSHookMessageEx(classes[i], s, (IMP)DMEditMenuInsets18, (IMP *)&o_DMEditMenuInsets18);
        [found addObject:[NSString stringWithFormat:@"-[%s %s] %@", class_getName(classes[i]), sel_getName(s), !shape ? [NSString stringWithFormat:@"of another shape (%s): not hooked", method_getTypeEncoding(m)]
                          : !first ? @"its shape hooked already" : (k ? (void *)o_DMEditMenuInsets18 : (void *)o_DMEditMenuInsets16) ? @"hooked" : @"NOT hooked"]];
    }
    if (o_DMEditMenuInsets16 || o_DMEditMenuInsets18) DM_FEATURE_MARK("edit-menu-room-hook");
    DMLog([NSString stringWithFormat:@"[editmenu] the edit menu's keyboard room in one space: %@", found.count ? [found componentsJoinedByString:@"; "] : @"none of UIKit's shapes here: UIKit's own"]);
}
// ==== END SECTION: EditMenuRoom.h ====

static void DMNativeMenuBarChanged(void) { for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; }
// A row of the bar's Finder menus: it acts on f, the Finder window the menu was opened for (Finder.h DMFinderMenuWindow), while that is still open
// and not minimized -- never on a Finder window looked up when it fires, which could be one minimized behind TextEdit (audit M7 of 1.8.7.2). No
// window: greyed.
static DMRow *DMFinderRow(NSString *title, NSString *keys, DMFinderWindow *f, BOOL enabled, void (^h)(DMFinderWindow *f)) {
    __weak DMFinderWindow *wf = f;
    DMRow *r = [[DMRow alloc] initWithTitle:title enabled:enabled && f != nil handler:DMCloseThen(^{
        DMFinderWindow *w = wf;
        if (DMFinderMenuCanAct(w)) h(w);
        else DMLog([NSString stringWithFormat:@"[finder] %@: its Finder window was closed or minimized meanwhile, nothing done", title]);
    })];
    r.hint = keys;
    return r;
}
static void DMOpenFinderFileMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DMFinderWindow *f = DMFinderMenuWindow(); BOOL sel = [f dm_selectedItem] != nil;
    BOOL change = sel && [f dm_canChangeSelection], here = f && [f dm_canWriteHere], inTrash = f && DMFinderInOwnTrash(f.path);   // (read-only places: greyed, as on a Mac)
    NSArray *items = @[
        [[DMRow alloc] initWithTitle:@"New Finder Window" enabled:YES handler:DMCloseThen(^{ DMFinderOpen(nil, YES); })],
        DMFinderRow(@"New Folder", @"⇧⌘N", f, here, ^(DMFinderWindow *w) { [w dm_newFolder]; }),
        DMFinderRow(@"New Text File", nil, f, here, ^(DMFinderWindow *w) { [w dm_newTextFile]; }),
        [NSNull null],
        DMFinderRow(@"Open", @"⌘O", f, sel, ^(DMFinderWindow *w) { [w dm_openSelected]; }),
        DMFinderRow(@"Quick Look", @"Space", f, sel, ^(DMFinderWindow *w) { [w dm_quickLookSelected]; }),
        DMFinderRow(@"Get Info", @"⌘I", f, sel, ^(DMFinderWindow *w) { [w dm_infoSelected]; }),
        DMFinderRow(@"Rename", @"\u21A9\uFE0E", f, change && [f dm_selectedItems].count == 1, ^(DMFinderWindow *w) { [w dm_renameSelected]; }),
        DMFinderRow(@"Duplicate", @"⌘D", f, sel && here, ^(DMFinderWindow *w) { [w dm_duplicateSelected]; }),
        [NSNull null],
        inTrash ? DMFinderRow(@"Put Back", @"⌘⌫", f, sel, ^(DMFinderWindow *w) { [w dm_trashSelected]; })
                : DMFinderRow(@"Move to Trash", @"⌘⌫", f, change, ^(DMFinderWindow *w) { [w dm_trashSelected]; }),
        [NSNull null],
        DMFinderRow(@"Close Window", @"⌘W", f, f != nil, ^(DMFinderWindow *w) { [w close]; }),
    ];
    items = DMDriveEjectMenuWith(items, f);   // (1.7.3: Eject after Move to Trash, where this iPadOS can eject -- DriveEject.h)
    DMPresentMenu(btn, kFileLabelKey, kFilePillKey, items);
}
// Our own windows on screen (Finder, TextEdit; not minimized, not away on another desktop): "Minimize All Windows" takes them too.
static NSUInteger DMNativeVisibleWindowCount(void) {
    NSUInteger n = 0;
    for (DMNativeWindow *w in gNativeWindows) if (!w.hidden && w.superview) n++;
    return n;
}
// The Window menu while a native window is active: Minimize / Zoom / Minimize All Windows, the same layouts as for app windows (placed in the
// desktop above the Dock), and the native windows by name -- a minimized one comes back from here.
static void DMOpenNativeWindowMenu(UIButton *btn) {
    DMNativeWindow *w = DMNativeActiveApp();
    NSMutableArray *items = [NSMutableArray array];
    DMRow *(^R)(NSString *, NSString *, dispatch_block_t) = ^DMRow *(NSString *t, NSString *k, dispatch_block_t h) { DMRow *r = [[DMRow alloc] initWithTitle:t enabled:w != nil handler:DMCloseThen(h)]; r.hint = k; return r; };
    [items addObject:R(@"Minimize", @"⌘M", ^{ [w minimize]; })];
    [items addObject:R(@"Zoom", nil, ^{ [w zoom]; })];
    [items addObject:[[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:DMVisibleWindowCount() + DMNativeVisibleWindowCount() > 0 handler:DMCloseThen(^{ DMMinimizeAllWindows(); })]];
    [items addObject:[NSNull null]];
    NSArray *sections = @[ @[ @[@"Fill Screen", @"fill"], @[@"Center", @"center"] ],
                           @[ @[@"Left Half", @"left"], @[@"Right Half", @"right"], @[@"Top Half", @"top"], @[@"Bottom Half", @"bottom"] ],
                           @[ @[@"Top Left", @"topleft"], @[@"Top Right", @"topright"], @[@"Bottom Left", @"bottomleft"], @[@"Bottom Right", @"bottomright"] ] ];
    for (NSArray *sec in sections) {
        for (NSArray *e in sec) {
            NSString *name = e[1];
            [items addObject:R(e[0], nil, ^{ DMNativeLayout(w, name); })];   // (WindowAPI.h: also the window API's and the window keys')
        }
        [items addObject:[NSNull null]];
    }
    [items addObject:R(@"Bring All to Front", nil, ^{ DMNativeBringAllToFront(w); })];
    // (the Recent Windows Strip, 1.8.8.4: the same rows as the engines' Window menu -- Move to Strip, this window into it, as its Minimize with the
    //  switch on; Show Recent Windows, the strip stepped aside brought out over the windows)
    if (w && DMRStripOn()) [items addObject:R(@"Move to Strip", nil, ^{ [w minimize]; })];
    if (DMRStripMenuOffered()) [items addObject:[[DMRow alloc] initWithTitle:@"Show Recent Windows" enabled:YES handler:DMCloseThen(^{ DMRStripMenuReveal(); })]];
    [items addObject:[NSNull null]];
    for (DMNativeWindow *x in [gNativeWindows copy]) {
        DMRow *r = [[DMRow alloc] initWithTitle:x.title ?: @"Finder" enabled:YES handler:DMCloseThen(^{ [x show]; })];
        r.checked = x == w;
        [items addObject:r];
    }
    DMPresentMenu(btn, kWinLabelKey, kWinPillKey, items);
}
static void DMOpenFinderViewMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DMFinderWindow *f = DMFinderMenuWindow();
    NSMutableArray *items = [NSMutableArray arrayWithArray:@[
        DMFinderRow(@"as Icons", @"⌘1", f, f != nil, ^(DMFinderWindow *w) { [w dm_setIcons:YES]; }),
        DMFinderRow(@"as List", @"⌘2", f, f != nil, ^(DMFinderWindow *w) { [w dm_setIcons:NO]; }),
        [NSNull null],
    ]];
#ifdef MSBD_LOCK_FIRST_PAGE_MENU_ROW
    MSBD_LOCK_FIRST_PAGE_MENU_ROW(items, btn);
#endif
    // Sort By (1.8.4.2 item 4): the front window's folder, its choice ticked; the list's and the icons' alike. Our bar menus have no submenus, so
    // its keys are a group under a "Sort By" heading (the window's own menu on empty space has the Mac's Sort By submenu, Finder.h).
    [items addObject:[[DMRow alloc] initWithTitle:@"Sort By" enabled:NO handler:nil]];
    MSBDSortChoice now = f ? [f dm_sort] : kMSBDSortDefault;
    for (int k = 0; k < MSBD_SORT_MENU_COUNT; k++) {
        int key = kMSBDSortMenuKeys[k];
        DMRow *r = DMFinderRow(@(MSBDSortTitle(key)), nil, f, f != nil, ^(DMFinderWindow *w) { [w dm_sortBy:key]; });
        r.checked = f != nil && now.key == key;
        [items addObject:r];
    }
    [items addObject:[NSNull null]];
    [items addObject:DMFinderRow([f dm_showsHidden] ? @"Hide Hidden Files" : @"Show Hidden Files", @"⇧⌘.", f, f != nil, ^(DMFinderWindow *w) { [w dm_toggleHidden]; })];
    DMPresentMenu(btn, kViewLabelKey, kViewPillKey, items);
}
static NSString *DMNativeActiveAppName(void) { return DMNativeActiveApp().appName; }

static void DMOpenFinderMenu(UIButton *btn) {
    NSMutableArray *finder = [NSMutableArray array];
    if (gFinderOn) [finder addObject:[[DMRow alloc] initWithTitle:@"New Finder Window" enabled:YES handler:DMCloseThen(^{ DMFinderOpen(nil, YES); })]];
    if (DMFinderFront()) [finder addObject:[[DMRow alloc] initWithTitle:@"Empty Trash…" enabled:YES handler:DMCloseThen(^{ DMFinderWindow *f = DMFinderFront(); [f go:kFinderTrash]; [f emptyTrash]; })]];
    {
        DMRow *pinRow = DMWindowPinMenuRow(nil, NO);
        if (pinRow) [finder addObject:pinRow];
    }
    NSMutableArray *apps = [NSMutableArray array];
    for (NSString *bid in @[@"com.tigisoftware.Filza", @"com.apple.DocumentsApp"]) {
        if (!DMAppInstalled(bid)) continue;   // only what is really on this iPad
        [apps addObject:[[DMRow alloc] initWithTitle:DMCall(DMProxyForBundle(bid), @"localizedName") enabled:YES
                                             handler:DMCloseThen(^{ DMOpenApp(bid); })]];
    }
    NSMutableArray *jailbreak = [NSMutableArray array];
    NSString *folderName = nil;
    id jbFolder = DMFindJailbreakFolderIcon(&folderName);
    if (jbFolder) {
        [jailbreak addObject:[[DMRow alloc] initWithTitle:folderName.length ? folderName : @"Jailbreak" enabled:YES
                                                  handler:DMCloseThen(^{ DMOpenJailbreakFolder(); })]];
    } else if (DMAppInstalled(@"com.opa334.TrollStore")) {
        [jailbreak addObject:[[DMRow alloc] initWithTitle:DMCall(DMProxyForBundle(@"com.opa334.TrollStore"), @"localizedName") enabled:YES
                                                  handler:DMCloseThen(^{ DMOpenApp(@"com.opa334.TrollStore"); })]];
    }
    // the Home Screen folders attached to this menu (their Haptic Touch menu's "Show in Finder Menu"): with the jailbreak folder, after it -- folders
    // together, TrollStore's row (an app) in its own section before them
    NSArray<DMRow *> *folders = DMFFRows(jbFolder);
    NSMutableArray *items = [NSMutableArray arrayWithArray:finder];
    for (NSArray *section in @[apps, jailbreak, folders]) {
        if (!section.count) continue;
        if (items.count && !(section == folders && jbFolder)) [items addObject:[NSNull null]];
        [items addObjectsFromArray:section];
    }
    if (!items.count) [items addObject:[[DMRow alloc] initWithTitle:@"Nothing to open" enabled:NO handler:nil]];
    DMPresentMenu(btn, kAppLabelKey, kAppPillKey, items);
    DMLog([NSString stringWithFormat:@"[finder] menu opened with %lu items (%lu attached folders)", (unsigned long)items.count, (unsigned long)folders.count]);
}

// (B69 D: the Edit menu of another display's bar -- its keys go to the active app, so that bar's window is made the active one first, gDMRowsBarKey; the
//  other engines can't make a TV's app active: greyed, gDMRowsBarStuck. Set only while that menu makes its rows)
static NSString *gDMRowsBarKey = nil;
static BOOL gDMRowsBarStuck = NO;
static DMRow *DMShortcutRow(NSString *title, NSString *hint, BOOL enabled, uint32_t usage, BOOL shift) {
    enabled = enabled && DMHardwareKeyboardAttached() && !gDMRowsBarStuck;   // these rows press keys for the app; without a hardware keyboard that would disturb its on-screen keyboard
    NSString *barKey = gDMRowsBarKey;
    DMRow *row = [[DMRow alloc] initWithTitle:title enabled:enabled handler:DMCloseThen(^{ if (barKey) DMBarFrontWhenActive(barKey, YES, ^{ DMSendShortcut(usage, shift); }); else DMSendShortcut(usage, shift); })];
    row.hint = hint;
    return row;
}

// The Edit menu while a Finder window is active: Finder's own Undo, Copy and Paste of files (a Mac Finder's Edit menu), not the app behind it.
static void DMOpenFinderEditMenu(UIButton *btn, DMFinderWindow *f) {
    NSArray *items = @[
        DMFinderRow([f dm_undoTitle], @"⌘Z", f, [f dm_canUndo], ^(DMFinderWindow *w) { [w dm_undo]; }),
        [[DMRow alloc] initWithTitle:@"Redo" enabled:NO handler:nil],
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"Cut" enabled:NO handler:nil],
        DMFinderRow(@"Copy", @"⌘C", f, [f dm_selectedItem] != nil, ^(DMFinderWindow *w) { [w dm_keyCopy:nil]; }),
        DMFinderRow(gFinderClipboard.count > 1 ? [NSString stringWithFormat:@"Paste %lu Items", (unsigned long)gFinderClipboard.count] : @"Paste Item", @"⌘V", f, gFinderClipboard.count && [f dm_canWriteHere], ^(DMFinderWindow *w) { [w dm_keyPaste:nil]; }),
        [NSNull null],
        DMFinderRow(@"Find…", @"⌘F", f, YES, ^(DMFinderWindow *w) { [w dm_keyFind:nil]; }),
    ];
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    DMLog(@"[edit] Finder's Edit menu opened");
}
static UIResponder *DMFirstResponderInWindow(UIWindow *win) {
    if (!win) return nil;
    UIResponder *fr = nil;
    @try { fr = [win valueForKey:@"firstResponder"]; } @catch (id e) { fr = nil; }
    if ([fr isKindOfClass:[UIResponder class]]) return fr;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:win];
    int seen = 0;
    while (q.count && seen < 1024) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0]; seen++;
        if (v.isFirstResponder) return v;
        if (!v.hidden) [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void DMOpenNativeEditMenu(UIButton *btn, DMNativeWindow *nw, BOOL hasClip) {
    UIResponder *fr = DMFirstResponderInWindow(nw.window ?: gNativeLayer);
    if ([fr isKindOfClass:[UIView class]] && ![(UIView *)fr isDescendantOfView:nw]) fr = nil;
    MSBDEditProbes p = {0};
    if (fr && [fr conformsToProtocol:@protocol(UITextInput)]) {
        p.isTextInput = YES;
        if ([fr isKindOfClass:[UITextField class]]) {
            UITextField *tf = (UITextField *)fr;
            p.isStandardText = YES; p.isEditable = tf.isEnabled && !tf.hidden; p.isSecure = tf.isSecureTextEntry; p.hasText = tf.text.length > 0;
        } else if ([fr isKindOfClass:[UITextView class]]) {
            UITextView *tv = (UITextView *)fr;
            p.isStandardText = YES; p.isEditable = tv.isEditable && !tv.hidden; p.isSecure = tv.isSecureTextEntry; p.hasText = tv.text.length > 0;
        }
        @try {
            UITextRange *sel = ((id<UITextInput>)fr).selectedTextRange;
            p.hasSelection = sel && !sel.isEmpty;
        } @catch (id e) {}
    }
    NSUndoManager *um = nil;
    @try { um = fr.undoManager; } @catch (id e) { um = nil; }
    if (um) { p.hasUndoManager = YES; @try { p.umCanUndo = um.canUndo; p.umCanRedo = um.canRedo; } @catch (id e) {} }
    BOOL isAM = [nw isKindOfClass:[DMActivityMonitorWindow class]];
    p.hasFind = isAM;
    uint32_t mask = MSBDEditEffectiveMask(true, MSBDEditMaskFromProbes(p), hasClip, false, true);
    __weak UIResponder *wfr = fr;
    __weak DMNativeWindow *wnw = nw;
    DMRow *(^mk)(NSString *, NSString *, uint32_t, dispatch_block_t) = ^DMRow *(NSString *t, NSString *h, uint32_t bit, dispatch_block_t act) {
        DMRow *r = [[DMRow alloc] initWithTitle:t enabled:(mask & bit) != 0 handler:DMCloseThen(act)];
        r.hint = h;
        return r;
    };
    NSArray *items = @[
        mk(@"Undo", @"⌘Z", kMSBDEditUndo, ^{ @try { [wfr.undoManager undo]; } @catch (id e) {} }),
        mk(@"Redo", @"⇧⌘Z", kMSBDEditRedo, ^{ @try { [wfr.undoManager redo]; } @catch (id e) {} }),
        [NSNull null],
        mk(@"Cut", @"⌘X", kMSBDEditCut, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(cut:)]) { [(id)r cut:nil]; DMNoteOwnPasteboardCopy(); } } @catch (id e) {} }),
        mk(@"Copy", @"⌘C", kMSBDEditCopy, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(copy:)]) { [(id)r copy:nil]; DMNoteOwnPasteboardCopy(); } } @catch (id e) {} }),
        mk(@"Paste", @"⌘V", kMSBDEditPaste, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(paste:)]) [(id)r paste:nil]; } @catch (id e) {} }),
        mk(@"Select All", @"⌘A", kMSBDEditSelectAll, ^{ @try { UIResponder *r = wfr; if ([r respondsToSelector:@selector(selectAll:)]) [(id)r selectAll:nil]; } @catch (id e) {} }),
        [NSNull null],
        mk(@"Find…", @"⌘F", kMSBDEditFind, ^{ DMNativeWindow *w = wnw; if ([w isKindOfClass:[DMActivityMonitorWindow class]]) [(DMActivityMonitorWindow *)w dm_focusSearch]; }),
        [NSNull null],
        [[DMRow alloc] initWithTitle:DMClipboardSummary() enabled:NO handler:nil],
        [[DMRow alloc] initWithTitle:@"Clear Clipboard" enabled:hasClip handler:DMCloseThen(^{
            [UIPasteboard generalPasteboard].items = @[];
            DMLog(@"[edit] clipboard cleared");
        })],
    ];
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    DMLog([NSString stringWithFormat:@"[edit] native Edit menu opened for %@ (mask 0x%02x)", nw.appName ?: nw.title, mask]);
}

static dispatch_queue_t DMEditPasteQueue(void);
static void DMEditLiveAnswer(NSString *b, uint32_t seq, uint64_t w);
static uint32_t gDMEditLiveSeq;

// Scene-action sender to active client scenes (common/AppBridgeRoute.h): selects the window's scene (else FrontBoard's active foreground scene for
// that bundle), verifies clientProcess.bundleIdentifier, -isValid and -isActive on every send.
static NSString *DMSceneClientBundle(id scene) {
    id proc = nil, b = nil;
    @try { proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
           b = [proc respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? [proc valueForKey:@"bundleIdentifier"] : nil; } @catch (id e) { b = nil; }
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
static int DMSceneClientPid(id scene, NSString *bundleID) {
    SEL pidSel = NSSelectorFromString(@"pid");
    @try {
        id proc = [scene respondsToSelector:NSSelectorFromString(@"clientProcess")] ? [scene valueForKey:@"clientProcess"] : nil;
        if (proc && [proc respondsToSelector:pidSel]) {
            int p = ((int (*)(id, SEL))objc_msgSend)(proc, pidSel);
            if (p > 0) return p;
        }
        if (bundleID.length) {
            SBApplication *app = DMAppForBundle(bundleID);
            id ps = [app respondsToSelector:NSSelectorFromString(@"processState")] ? DMCall(app, @"processState") : nil;
            if (ps && [ps respondsToSelector:pidSel]) {
                int p = ((int (*)(id, SEL))objc_msgSend)(ps, pidSel);
                if (p > 0) return p;
            }
        }
    } @catch (id e) {}
    return 0;
}
__attribute__((noinline)) static BOOL DMBridgeSceneOK(id scene, NSString *bundleID) {
    if (!scene || ![DMSceneClientBundle(scene) isEqualToString:bundleID]) return NO;
    BOOL valid = NO, active = NO;
    @try { valid = [scene respondsToSelector:@selector(isValid)] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, @selector(isValid));
           active = [scene respondsToSelector:NSSelectorFromString(@"isActive")] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"isActive")); } @catch (id e) { return NO; }
    return MSBDABMaySend(valid, active, [scene respondsToSelector:NSSelectorFromString(@"sendActions:")]);
}
__attribute__((noinline)) static id DMBridgeScene(NSString *bundleID) {
    if (!bundleID.length) return nil;
    id sc = DMSceneForBundle(bundleID);
    if (DMBridgeSceneOK(sc, bundleID)) return sc;
    sc = DMFrontBoardSceneForBundle(bundleID);
    return DMBridgeSceneOK(sc, bundleID) ? sc : nil;
}
static long DMBridgeInstallSec(void) {
    static long sec = 0; static dispatch_once_t once;
    dispatch_once(&once, ^{
        Dl_info info; memset(&info, 0, sizeof info);
        NSString *p = nil;
        if (dladdr((const void *)&DMBridgeInstallSec, &info) && info.dli_fname) {
            NSString *dir = [NSString stringWithUTF8String:info.dli_fname].stringByDeletingLastPathComponent;
            if (dir.length) p = [dir stringByAppendingPathComponent:@"MacAppBridge.dylib"];
        }
        struct stat st;
        if ((!p.length || stat(p.fileSystemRepresentation, &st) != 0) && stat("/var/jb/usr/lib/MacStatusBarAndDock/MacAppBridge.dylib", &st) != 0) return;
        sec = (long)st.st_ctimespec.tv_sec;
        if (sec <= 0) sec = (long)st.st_mtimespec.tv_sec;
    });
    return sec;
}
static long DMBridgeProcStartSec(int pid) {
    if (pid <= 0) return 0;
    static NSMutableDictionary<NSNumber *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSNumber *hit = cache[@(pid)];
    if (hit) return hit.longValue;
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len == 0) return 0;
    long sec = (long)kp.kp_proc.p_starttime.tv_sec;
    if (sec > 0) {
        if (cache.count > 256) [cache removeAllObjects];
        cache[@(pid)] = @(sec);
    }
    return sec;
}

// ---- BEGIN PRE-UPDATE PROCESS COMPAT ----
// Apps already running when an update installs still have the pre-update dylib in memory until they exit. Only a process whose kernel start time
// predates the installed dylib's ctime AND whose BSAction probe returned without MSBD_AB_MAGIC is served here; post-install processes and any
// process that answers MSBD_AB_MAGIC never enter this block.
static NSMutableSet<NSNumber *> *gDMBridgeModernPids;
static NSMutableSet<NSNumber *> *gDMBridgePreUpdatePids;
static NSMutableDictionary<NSString *, NSArray *> *gDMBridgePreMenusTokens;
static NSMutableDictionary<NSString *, void (^)(NSArray<NSNumber *> *, NSData *)> *gDMBridgePreMenusAnswers;

static void DMBridgePreUpdateRetireBundle(NSString *bundleID) {
    if (!bundleID.length) return;
    NSArray *entry = gDMBridgePreMenusTokens[bundleID];
    if (entry.count >= 2) notify_cancel([entry[1] intValue]);
    [gDMBridgePreMenusTokens removeObjectForKey:bundleID];
    [gDMBridgePreMenusAnswers removeObjectForKey:bundleID];
    NSString *dir = DMFDContainer(bundleID).path;
    if (dir.length) unlink([[[dir stringByAppendingPathComponent:@"tmp"] stringByAppendingPathComponent:@"msb-menus.plist"] fileSystemRepresentation]);
}
static void DMBridgePreUpdateSend(NSString *bundleID, int pid, long procSec, long installSec, bool routeAnswered,
                                  unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue,
                                  void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    if (!bundleID.length || !MSBDABProcPredatesInstall(pid, procSec, installSec, routeAnswered)) return;
    uint32_t h = DMAMHash(bundleID);
    if (channel == MSBDABChanEditAsk) {
        static os_unfair_lock editLock = OS_UNFAIR_LOCK_INIT;
        static NSMutableDictionary<NSString *, NSNumber *> *askTokens, *stateTokens;
        int askTok = NOTIFY_TOKEN_INVALID, stateTok = NOTIFY_TOKEN_INVALID;
        os_unfair_lock_lock(&editLock);
        if (!askTokens) { askTokens = [NSMutableDictionary dictionary]; stateTokens = [NSMutableDictionary dictionary]; }
        if (askTokens[bundleID]) askTok = askTokens[bundleID].intValue;
        else {
            char n[96]; snprintf(n, sizeof n, "com.besiktasliseba.appbridge.editask.%08x", h);
            if (notify_register_check(n, &askTok) == NOTIFY_STATUS_OK) askTokens[bundleID] = @(askTok); else askTok = NOTIFY_TOKEN_INVALID;
        }
        if (stateTokens[bundleID]) stateTok = stateTokens[bundleID].intValue;
        else {
            char n[96]; snprintf(n, sizeof n, "com.besiktasliseba.appbridge.editstate.%08x", h);
            if (notify_register_check(n, &stateTok) == NOTIFY_STATUS_OK) stateTokens[bundleID] = @(stateTok); else stateTok = NOTIFY_TOKEN_INVALID;
        }
        os_unfair_lock_unlock(&editLock);
        NSString *b = [bundleID copy];
        void (^ensureReady)(void) = ^{
            static NSMutableDictionary<NSString *, NSArray *> *readyTokens;
            if (!readyTokens) readyTokens = [NSMutableDictionary dictionary];
            NSArray *cur = readyTokens[b];
            if (cur && [cur[0] intValue] == pid) return;
            if (cur.count >= 2) notify_cancel([cur[1] intValue]);
            char rn[96]; snprintf(rn, sizeof rn, "com.besiktasliseba.appbridge.editready.%08x", h);
            int rt = NOTIFY_TOKEN_INVALID;
            if (notify_register_dispatch(rn, &rt, dispatch_get_main_queue(), ^(int t) {
                (void)t;
                int livePid = DMSceneClientPid(DMBridgeScene(b), b);
                if (livePid > 0 && livePid != pid) return;
                uint64_t w = 0;
                if (stateTok != NOTIFY_TOKEN_INVALID && notify_get_state(stateTok, &w) == NOTIFY_STATUS_OK && w)
                    DMEditLiveAnswer(b, gDMEditLiveSeq, w);
            }) == NOTIFY_STATUS_OK) readyTokens[b] = @[@(pid), @(rt)];
        };
        if ([NSThread isMainThread]) ensureReady(); else dispatch_async(dispatch_get_main_queue(), ensureReady);
        uint64_t matchedWord = 0;
        if (askTok != NOTIFY_TOKEN_INVALID && stateTok != NOTIFY_TOKEN_INVALID) {
            notify_set_state(askTok, word);
            char askName[96]; snprintf(askName, sizeof askName, "com.besiktasliseba.appbridge.editask.%08x", h);
            notify_post(askName);
            uint32_t seq = MSBDEditAskSeq(word), dummy = 0;
            for (int i = 0; i < 6; i++) {
                usleep(400);
                uint64_t w = 0;
                if (notify_get_state(stateTok, &w) == NOTIFY_STATUS_OK && MSBDEditStateMatches(w, seq, pid, &dummy)) { matchedWord = w; break; }
            }
        }
        if (answer) {
            NSArray<NSNumber *> *rep = matchedWord ? @[@(matchedWord)] : @[];
            if (queue) dispatch_async(queue, ^{ answer(rep, nil); });
            else answer(rep, nil);
        }
        return;
    }
    if (![NSThread isMainThread]) return;
    if (channel == MSBDABChanMenusAsk) {
        if (!gDMBridgePreMenusTokens) { gDMBridgePreMenusTokens = [NSMutableDictionary dictionary]; gDMBridgePreMenusAnswers = [NSMutableDictionary dictionary]; }
        if (answer) gDMBridgePreMenusAnswers[bundleID] = [answer copy];
        NSArray *cur = gDMBridgePreMenusTokens[bundleID];
        if (!cur || [cur[0] intValue] != pid) {
            if (cur.count >= 2) notify_cancel([cur[1] intValue]);
            char ready[96]; snprintf(ready, sizeof ready, "com.besiktasliseba.appbridge.menusready.%08x", h);
            int tok = 0; NSString *b = [bundleID copy];
            if (notify_register_dispatch(ready, &tok, dispatch_get_main_queue(), ^(int t) {
                (void)t;
                int livePid = DMSceneClientPid(DMBridgeScene(b), b);
                if (livePid > 0 && livePid != pid) { DMBridgePreUpdateRetireBundle(b); return; }
                NSString *dir = DMFDContainer(b).path;
                NSString *path = dir.length ? [[dir stringByAppendingPathComponent:@"tmp"] stringByAppendingPathComponent:@"msb-menus.plist"] : nil;
                struct stat st;
                if (!path.length || stat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > MSBD_AB_MAX_DATA) return;
                NSDictionary *raw = [NSDictionary dictionaryWithContentsOfFile:path];
                if (![raw isKindOfClass:[NSDictionary class]] || ![raw[@"p"] isKindOfClass:[NSNumber class]] || [raw[@"p"] intValue] != pid) return;
                NSData *snap = [NSPropertyListSerialization dataWithPropertyList:raw format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
                void (^cb)(NSArray<NSNumber *> *, NSData *) = gDMBridgePreMenusAnswers[b];
                if (cb && snap.length) cb(@[], snap);
            }) == NOTIFY_STATUS_OK) gDMBridgePreMenusTokens[bundleID] = @[@(pid), @(tok)];
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.menus.%08x", h);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanMenuAct) {
        static NSMutableDictionary<NSString *, NSNumber *> *tokens;
        if (!tokens) tokens = [NSMutableDictionary dictionary];
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.menuact.%08x", h);
        int tok = tokens[bundleID] ? tokens[bundleID].intValue : 0;
        if (!tokens[bundleID]) { if (notify_register_check(name, &tok) != NOTIFY_STATUS_OK) return; tokens[bundleID] = @(tok); }
        notify_set_state(tok, word);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanPaste) {
        if (data.length > 0 && data.length <= MSBD_AB_MAX_DATA) {
            NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            NSString *dir = DMFDContainer(bundleID).path;
            if (s.length > 0 && dir.length) {
                NSString *tmpDir = [dir stringByAppendingPathComponent:@"tmp"];
                mkdir(tmpDir.fileSystemRepresentation, 0700);
                NSString *p = [tmpDir stringByAppendingPathComponent:@"msb-paste.plist"];
                NSData *plist = [NSPropertyListSerialization dataWithPropertyList:@{@"s": s, @"t": @([[NSDate date] timeIntervalSince1970])} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
                if ([plist writeToFile:p options:NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUnlessOpen error:nil]) {
                    chmod(p.fileSystemRepresentation, 0600);
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), DMEditPasteQueue(), ^{ unlink(p.fileSystemRepresentation); });
                }
            }
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.paste.%08x", h);
        notify_post(name);
        return;
    }
    if (channel == MSBDABChanFinderDrop) {
        static int repTok = 0; static uint32_t repHash = 0;
        static void (^repAnswer)(NSArray<NSNumber *> *, NSData *);
        int kind = MSBDABDropKind(word);
        NSString *dir = DMFDContainer(bundleID).path;
        NSString *tmpDir = dir.length ? [dir stringByAppendingPathComponent:@"tmp"] : nil;
        NSString *plistPath = tmpDir.length ? [tmpDir stringByAppendingPathComponent:@"msb-drop.plist"] : nil;
        if (kind == MSBDABDropLeft) {
            if (repTok) { notify_cancel(repTok); repTok = 0; }
            repAnswer = nil; repHash = 0;
            if (plistPath.length) unlink(plistPath.fileSystemRepresentation);
        } else if (kind == MSBDABDropOver || kind == MSBDABDrop) {
            if (data.length > 0 && data.length <= MSBD_AB_MAX_DATA && plistPath.length) {
                mkdir(tmpDir.fileSystemRepresentation, 0700);
                if ([data writeToFile:plistPath options:NSDataWritingAtomic error:nil]) chmod(plistPath.fileSystemRepresentation, 0600);
            }
            repHash = h; repAnswer = [answer copy];
            if (!repTok) {
                NSString *pp = [plistPath copy];
                notify_register_dispatch("com.besiktasliseba.appbridge.report", &repTok, dispatch_get_main_queue(), ^(int t) {
                    uint64_t st = 0; notify_get_state(t, &st);
                    uint32_t rh = (uint32_t)(st >> 32), rk = (uint32_t)((st >> 24) & 0xFF), rv = (uint32_t)(st & 0xFFFFFF);
                    if (rh != repHash || !repAnswer) return;
                    void (^cb)(NSArray<NSNumber *> *, NSData *) = repAnswer;
                    cb(@[@(MSBDABReportWord(rk, rv))], nil);
                    if (rk == MSBDABRepDropped && repTok) {
                        notify_cancel(repTok); repTok = 0; repAnswer = nil; repHash = 0;
                        if (pp.length) unlink(pp.fileSystemRepresentation);
                    }
                });
            }
            if (kind == MSBDABDrop) {
                NSString *pp = [plistPath copy];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (repHash == h) {
                        if (repTok) { notify_cancel(repTok); repTok = 0; }
                        repAnswer = nil; repHash = 0;
                        if (pp.length) unlink(pp.fileSystemRepresentation);
                    }
                });
            }
        }
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.tvtap.%08x", h);
        int t = 0; if (notify_register_check(name, &t) != NOTIFY_STATUS_OK) return;
        static uint8_t seq; seq = (uint8_t)(seq % 255 + 1);
        notify_set_state(t, (word & 0xFFFFFFFFFFFFFFULL) | ((uint64_t)seq << 56));
        notify_post(name); notify_cancel(t);
        return;
    }
    const char *verb = MSBDABPreUpdateVerb(channel);
    if (verb) {
        char name[96]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.%s.%08x", verb, h);
        notify_post(name);
    }
}
// ---- END PRE-UPDATE PROCESS COMPAT ----

__attribute__((noinline)) static BOOL DMBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    if (!scene || !DMBridgeSceneOK(scene, bundleID)) {
        static CFTimeInterval saidAt; CFTimeInterval now = CACurrentMediaTime();
        if (now - saidAt > 2.0) { saidAt = now; DMLog([NSString stringWithFormat:@"[appbridge] channel %lu to %@: not sent (no valid, active scene of it)", channel, bundleID]); }
        return NO;
    }
    int pid = DMSceneClientPid(scene, bundleID);
    if (!gDMBridgeModernPids) { gDMBridgeModernPids = [NSMutableSet set]; gDMBridgePreUpdatePids = [NSMutableSet set]; }
    BOOL modern = pid > 0 && [gDMBridgeModernPids containsObject:@(pid)];
    BOOL knownPre = !modern && pid > 0 && [gDMBridgePreUpdatePids containsObject:@(pid)];
    long procSec = (!modern && !knownPre) ? DMBridgeProcStartSec(pid) : 0;
    long instSec = (!modern && !knownPre && procSec > 0) ? DMBridgeInstallSec() : 0;
    BOOL mayPredate = !modern && !knownPre && MSBDABProcPredatesInstall(pid, procSec, instSec, false);
    if (!knownPre && !mayPredate) {
        if (gDMBridgePreMenusTokens[bundleID]) DMBridgePreUpdateRetireBundle(bundleID);
        BOOL sent = MSBDABSend(scene, channel, word, data, nil, nil, queue, answer);
        if (sent && channel != MSBDABChanFinderDrop && channel != MSBDABChanEditAsk && channel != MSBDABChanMenusAsk)
            DMLog([NSString stringWithFormat:@"[appbridge] channel %lu asked of %@", channel, bundleID]);
        return sent;
    }
    if (knownPre) {
        DMBridgePreUpdateSend(bundleID, pid, DMBridgeProcStartSec(pid), DMBridgeInstallSec(), modern, channel, word, data, queue, answer);
        return YES;
    }
    NSString *b = [bundleID copy];
    NSData *dcopy = [data copy];
    BOOL bgQueue = queue != nil && queue != dispatch_get_main_queue();
    double probeWait = channel == MSBDABChanEditAsk ? 0.08 : 0.25;
    dispatch_queue_t probeQueue = bgQueue ? queue : dispatch_get_main_queue();
    return MSBDABSendEx(scene, channel, word, data, nil, nil, YES, probeWait, probeQueue, ^(BOOL ours, NSArray<NSNumber *> *r, NSData *ad) {
        if (ours) {
            void (^mark)(void) = ^{ [gDMBridgeModernPids addObject:@(pid)]; [gDMBridgePreUpdatePids removeObject:@(pid)]; if (gDMBridgePreMenusTokens[b]) DMBridgePreUpdateRetireBundle(b); };
            if ([NSThread isMainThread]) mark(); else dispatch_async(dispatch_get_main_queue(), mark);
            if (answer) {
                if (queue && !bgQueue) dispatch_async(queue, ^{ answer(r, ad); });
                else answer(r, ad);
            }
            return;
        }
        if (bgQueue) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (![gDMBridgeModernPids containsObject:@(pid)]) {
                    [gDMBridgePreUpdatePids addObject:@(pid)];
                    DMLog([NSString stringWithFormat:@"[appbridge] pre-update process %@ (pid %d): legacy channel active", b, pid]);
                }
            });
            DMBridgePreUpdateSend(b, pid, procSec, instSec, false, channel, word, dcopy, queue, answer);
        } else {
            int curPid = DMSceneClientPid(DMBridgeScene(b), b);
            if (curPid > 0 && curPid != pid) return;
            [gDMBridgePreUpdatePids addObject:@(pid)];
            DMLog([NSString stringWithFormat:@"[appbridge] pre-update process %@ (pid %d): legacy channel active", b, pid]);
            DMBridgePreUpdateSend(b, pid, procSec, instSec, false, channel, word, dcopy, queue, answer);
        }
    });
}
__attribute__((noinline)) static BOOL DMBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSendTo(DMBridgeScene(bundleID), bundleID, channel, word, data, queue, answer);
}

// Off-main-thread paste staging for Edit > Paste without a hardware keyboard (or from SpringBoard's own windows): never reads pb.string on
// SpringBoard's main thread (a hung item provider in another app blocked SpringBoard's main thread for 60 s), caps staging wait at 120 ms,
// and skips rich-text pasteboards from other apps so formatting stays intact. The UTF-8 bytes travel inside the paste scene action.
static dispatch_queue_t DMEditPasteQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.edit.paste", DISPATCH_QUEUE_SERIAL); });
    return q;
}
static void DMEditDispatchAppAction(NSString *bundle, NSString *barKey, unsigned long channel, NSData *text) {
    if (!bundle.length) return;
    void (^send)(void) = ^{ DMBridgeSend(bundle, channel, 0, text, nil, nil); };
    if (barKey.length) DMBarFrontWhenActive(barKey, YES, send); else send();
}
static void DMEditDispatchAppPaste(NSString *bundle, NSString *barKey) {
    if (!bundle.length) return;
    BOOL hwkb = DMHardwareKeyboardAttached();
    NSInteger cc = -2;
    BOOL hasStrings = NO, hasRich = NO;
    @try {
        UIPasteboard *pb = [UIPasteboard generalPasteboard];
        cc = pb.changeCount;
        hasStrings = pb.hasStrings;
        hasRich = [pb containsPasteboardTypes:@[@"public.rtf", @"com.apple.flat-rtfd", @"com.apple.notes.richtext", @"public.html"]];
    } @catch (id e) {}
    BOOL ours = (cc >= 0 && cc == gDMOurPasteChangeCount);
    if (hwkb && !ours) {
        if (barKey.length) DMBarFrontWhenActive(barKey, YES, ^{ DMSendShortcut(HID_KEY_V, NO); });
        else DMSendShortcut(HID_KEY_V, NO);
        return;
    }
    if (!MSBDEditShouldStagePaste(hwkb, ours, hasStrings, hasRich)) {
        DMEditDispatchAppAction(bundle, barKey, MSBDABChanPaste, nil);
        return;
    }
    NSString *b = [bundle copy], *bk = [barKey copy];
    dispatch_async(DMEditPasteQueue(), ^{
        __block NSString *text = nil;
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @try { text = [[UIPasteboard generalPasteboard].string copy]; } @catch (id e) { text = nil; }
            dispatch_semaphore_signal(sem);
        });
        long timedOut = dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120 * NSEC_PER_MSEC)));
        NSData *staged = nil;
        if (timedOut == 0 && text.length > 0 && [text lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 256 * 1024) staged = [text dataUsingEncoding:NSUTF8StringEncoding];
        dispatch_async(dispatch_get_main_queue(), ^{
            DMEditDispatchAppAction(b, bk, MSBDABChanPaste, staged);
        });
    });
}

// On-demand Edit menu query state (main thread only): asks ONLY when DMOpenEditMenu runs (scene action MSBDABChanEditAsk), waits up to 3.2 ms for
// its response for Frame-1 accuracy, and live-updates the open menu's rows if a busy app answers after 3.2 ms.
static uint32_t gDMEditAskSeq = 0;
static NSString *gDMEditLiveBundle = nil;
static uint32_t gDMEditLiveSeq = 0;
static int gDMEditLivePid = 0;
static BOOL gDMEditLiveHasClip = NO, gDMEditLiveStuck = NO;
static __weak UIView *gDMEditLiveOverlay = nil;
static NSPointerArray *gDMEditLiveRows = nil;

static void DMEditApplyMaskToRows(NSArray<DMRow *> *rows, uint32_t eff) {
    static const uint32_t kBits[7] = {
        kMSBDEditUndo, kMSBDEditRedo, kMSBDEditCut, kMSBDEditCopy, kMSBDEditPaste, kMSBDEditSelectAll, kMSBDEditFind
    };
    for (NSUInteger i = 0; i < 7 && i < rows.count; i++) {
        DMRow *r = rows[i];
        if ([r isKindOfClass:[DMRow class]]) r.enabled = (eff & kBits[i]) != 0;
    }
}

static void DMEditLiveAnswer(NSString *b, uint32_t seq, uint64_t w) {
    if (!gOverlay || gOverlay != gDMEditLiveOverlay || ![gDMEditLiveBundle isEqualToString:b] || seq != gDMEditLiveSeq) return;
    uint32_t liveMask = 0;
    if (!MSBDEditStateMatches(w, gDMEditLiveSeq, gDMEditLivePid, &liveMask)) return;
    NSMutableArray<DMRow *> *liveRows = [NSMutableArray arrayWithCapacity:7];
    for (NSUInteger i = 0; i < gDMEditLiveRows.count; i++) {
        id obj = (__bridge id)[gDMEditLiveRows pointerAtIndex:i];
        if ([obj isKindOfClass:[DMRow class]]) [liveRows addObject:obj];
    }
    if (liveRows.count == 7) {
        uint32_t eff = MSBDEditEffectiveMask(true, liveMask, gDMEditLiveHasClip, gDMEditLiveStuck, true);
        DMEditApplyMaskToRows(liveRows, eff);
    }
}
static BOOL DMEditQueryAppOnDemand(NSString *bundle, int pid, uint32_t *seqOut, uint32_t *maskOut) {
    if (seqOut) *seqOut = 0;
    if (maskOut) *maskOut = 0;
    if (!bundle.length || pid <= 0) return NO;
    static dispatch_queue_t answers; static dispatch_once_t once;
    dispatch_once(&once, ^{ answers = dispatch_queue_create("com.besiktasliseba.edit.answer", DISPATCH_QUEUE_SERIAL); });
    uint32_t seq = ++gDMEditAskSeq;
    if (!(seq & 0xffffffu)) seq = ++gDMEditAskSeq;
    if (seqOut) *seqOut = seq;
    dispatch_semaphore_t got = dispatch_semaphore_create(0);
    __block uint64_t answerWord = 0;
    NSString *b = [bundle copy];
    BOOL sent = DMBridgeSend(bundle, MSBDABChanEditAsk, MSBDEditAskWord(seq), nil, answers, ^(NSArray<NSNumber *> *reports, NSData *d) {
        (void)d;
        uint64_t w = reports.count ? reports[0].unsignedLongLongValue : 0;
        answerWord = w;
        dispatch_semaphore_signal(got);
        if (w) dispatch_async(dispatch_get_main_queue(), ^{ DMEditLiveAnswer(b, seq, w); });
    });
    if (!sent) return NO;
    if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3200 * NSEC_PER_USEC))) != 0) return NO;
    return MSBDEditStateMatches(answerWord, seq, pid, maskOut);
}

static void DMOpenEditMenu(UIButton *btn) {
    (void)DMShortcutRow;
    if (DMTitleTapWithMenuOpen(btn)) return;
    BOOL onTV = DMExternalScreenOf(btn) != nil;   // (B69: our own windows are the iPad's; another display's bar is about its own app)
    UIPasteboard *pb = [UIPasteboard generalPasteboard];
    BOOL hasClip = pb.numberOfItems > 0;
    {
        DMNativeWindow *nw = onTV ? nil : DMNativeActiveApp();
        if ([nw isKindOfClass:[DMFinderWindow class]]) { DMOpenFinderEditMenu(btn, (DMFinderWindow *)nw); return; }
        if (nw) { DMOpenNativeEditMenu(btn, nw, hasClip); return; }
    }
    NSString *barKey = nil; BOOL otherBar = NO;
    SBApplication *barApp = onTV || DMBarFrontTV() ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;
    SBApplication *targetApp = otherBar ? barApp : DMActiveApp();
    NSString *activeBundle = otherBar ? [barApp bundleIdentifier] : [DMActiveApp() bundleIdentifier];
    gDMRowsBarKey = otherBar && barKey.length ? barKey : nil; gDMRowsBarStuck = otherBar && !barKey.length;
    NSString *actBarKey = [gDMRowsBarKey copy];
    BOOL barStuck = gDMRowsBarStuck;
    int pid = DMAMPid(targetApp);
    uint32_t seq = 0, appMask = 0;
    BOOL answered = !barStuck && activeBundle.length && pid > 0 && DMEditQueryAppOnDemand(activeBundle, pid, &seq, &appMask);
    uint32_t eff = MSBDEditEffectiveMask(answered, appMask, hasClip, barStuck, activeBundle.length > 0);

    NSString *b = [activeBundle copy];
    DMRow *undoRow = [[DMRow alloc] initWithTitle:@"Undo" enabled:(eff & kMSBDEditUndo) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanUndo, nil); })];
    undoRow.hint = @"⌘Z";
    DMRow *redoRow = [[DMRow alloc] initWithTitle:@"Redo" enabled:(eff & kMSBDEditRedo) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanRedo, nil); })];
    redoRow.hint = @"⇧⌘Z";
    DMRow *cutRow = [[DMRow alloc] initWithTitle:@"Cut" enabled:(eff & kMSBDEditCut) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanCut, nil); })];
    cutRow.hint = @"⌘X";
    DMRow *copyRow = [[DMRow alloc] initWithTitle:@"Copy" enabled:(eff & kMSBDEditCopy) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanCopy, nil); })];
    copyRow.hint = @"⌘C";
    DMRow *pasteRow = [[DMRow alloc] initWithTitle:@"Paste" enabled:(eff & kMSBDEditPaste) != 0 handler:DMCloseThen(^{ DMEditDispatchAppPaste(b, actBarKey); })];
    pasteRow.hint = @"⌘V";
    DMRow *selAllRow = [[DMRow alloc] initWithTitle:@"Select All" enabled:(eff & kMSBDEditSelectAll) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanSelectAll, nil); })];
    selAllRow.hint = @"⌘A";
    DMRow *findRow = [[DMRow alloc] initWithTitle:@"Find…" enabled:(eff & kMSBDEditFind) != 0 handler:DMCloseThen(^{ DMEditDispatchAppAction(b, actBarKey, MSBDABChanFind, nil); })];
    findRow.hint = @"⌘F";

    NSArray *items = @[
        undoRow, redoRow,
        [NSNull null],
        cutRow, copyRow, pasteRow, selAllRow,
        [NSNull null],
        findRow,
        [NSNull null],
        [[DMRow alloc] initWithTitle:DMClipboardSummary() enabled:NO handler:nil],
        [[DMRow alloc] initWithTitle:@"Clear Clipboard" enabled:hasClip handler:DMCloseThen(^{
            [UIPasteboard generalPasteboard].items = @[];
            DMLog(@"[edit] clipboard cleared");
        })],
    ];
    {   // (the app's own Edit commands that ours doesn't have -- Find Next, Paste and Match Style... --: under Find, as a Mac app's Edit menu has them; AppMenus.h)
        NSArray *extras = DMAMEditExtras(activeBundle);
        NSUInteger at = [items indexOfObjectPassingTest:^BOOL(id o, NSUInteger i, BOOL *stop) { return o == findRow; }];
        if (extras.count && at != NSNotFound) {
            NSMutableArray *m = [items mutableCopy];
            [m insertObject:[NSNull null] atIndex:at + 1];
            [m insertObjects:extras atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at + 2, extras.count)]];
            items = m;
        }
        if (activeBundle.length) DMAMAsk(activeBundle, NO);
    }
    gDMRowsBarKey = nil; gDMRowsBarStuck = NO;
    DMPresentMenu(btn, kEditLabelKey, kEditPillKey, items);
    gDMEditLiveOverlay = gOverlay;
    gDMEditLiveBundle = [activeBundle copy];
    gDMEditLiveSeq = seq;
    gDMEditLivePid = pid;
    gDMEditLiveHasClip = hasClip;
    gDMEditLiveStuck = barStuck;
    gDMEditLiveRows = [NSPointerArray weakObjectsPointerArray];
    for (DMRow *r in @[undoRow, redoRow, cutRow, copyRow, pasteRow, selAllRow, findRow]) [gDMEditLiveRows addPointer:(__bridge void *)r];
    DMLog([NSString stringWithFormat:@"[edit] menu opened for %@ (answered=%d mask=0x%02x eff=0x%02x)", activeBundle ?: @"none", answered, appMask, eff]);
}


// The apps the Go menu should list, in order: Settings > Status Bar > Go Menu > Apps stores them as an array in the menu's order (MSBGoAppsController,
// which can reorder them). Missing apps are dropped later, when the menu is built (Reynard is offered with GET instead). Before the list could be
// reordered the menu showed its built-in choices first, then the rest by name: the first time (no goAppsOrdered yet) that order is written into the
// array, so an update keeps its menu order (Settings does the same when its list is opened first). New installs start with Calendar, Terminal, Maps
// and Reynard (kDMGoAppsSeed, already in order); an update keeps its list (sshtoggled --freeze-defaults).
// "@terminal" stands for the first installed terminal app (kDMTerminalApps; none: not shown), so it follows installs and removals.
#define kDMTerminalToken @"@terminal"
#define kDMTerminalApps (@[@"dev.diffterm.app", @"ws.hbang.Terminal", @"com.officialscheduler.mterminal", @"com.googlecode.mobileterminal.Terminal"])   // (same list in MSBGoAppsController.m)
#define kDMGoAppsSeed (@[@"com.apple.mobilecal", kDMTerminalToken, @"com.apple.Maps", @"com.minh-ton.Reynard"])
#define kDMReynardBundle @"com.minh-ton.Reynard"
#define kDMReynardPage @"https://github.com/minh-ton/reynard-browser"   // (Reynard's own repository, by its developer)
static NSArray<NSString *> *DMGoAppBundleIDs(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyValue(CFSTR("goApps"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id stored = raw ? CFBridgingRelease(raw) : nil;
    NSMutableArray *list = [NSMutableArray array];
    if ([stored isKindOfClass:[NSArray class]]) { for (id bid in stored) if ([bid isKindOfClass:[NSString class]] && ![list containsObject:bid]) [list addObject:bid]; }
    else if ([stored isKindOfClass:[NSDictionary class]]) { for (NSString *bid in stored) if ([stored[bid] boolValue]) [list addObject:bid]; }
    else if (!stored) return kDMGoAppsSeed;   // (already in the menu's order)
    CFPropertyListRef orderedRef = CFPreferencesCopyValue(CFSTR("goAppsOrdered"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (orderedRef) { CFRelease(orderedRef); return list; }

    NSArray *original = @[@"com.apple.mobilecal", @"com.minh-ton.Reynard"];   // (legacy lists only: Calendar and Reynard first, then by name)
    NSMutableArray *ordered = [NSMutableArray array];
    for (NSString *bid in original) if ([list containsObject:bid]) [ordered addObject:bid];
    NSMutableArray *others = [NSMutableArray array];
    for (NSString *bid in list) if (![original containsObject:bid]) [others addObject:bid];
    [others sortUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
        return [(DMCall(DMProxyForBundle(x), @"localizedName") ?: x) localizedCaseInsensitiveCompare:(DMCall(DMProxyForBundle(y), @"localizedName") ?: y)];
    }];
    [ordered addObjectsFromArray:others];
    if (stored) {   // (written down once: from now on the array is the order)
        CFPreferencesSetValue(CFSTR("goApps"), (__bridge CFPropertyListRef)ordered, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), kCFBooleanTrue, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        DMLog([NSString stringWithFormat:@"[go] the menu's order written into goApps: %@", [ordered componentsJoinedByString:@", "]]);
    }
    return ordered;
}

// Settings on our Status Bar page (target 0), its Go Menu > Apps picker (1), the Window Engine picker (2, on the Windows & Multitasking page) or the
// Windows & Multitasking page itself (3: Enable Windowing, for the notices that send there); the welcome alert's "Take Me There" is target 0. Settings
// opens the way Open Apps as Windows says, like every other launch, on every iPadOS version and engine (common/SettingsRoot.h, MSBDPageOpenFor): a
// window when it is on, full screen when it is off. 15-17: the time of the request and the target go to Settings in a notify state
// (StatusBarSettingsRow.x), which Settings reads when it becomes active.
static void DMOpenStatusBarSettings(uint32_t target) {
    MSBDPageOpen way = MSBDPageOpenFor(MSBDSettingsRootSwiftUI(), DMWindowedLaunchOn(), DMSMEngine());
    DMLog([NSString stringWithFormat:@"[settingsopen] place %u: %@", target, @[@"Settings' link, as a window", @"Settings' link, full screen", @"the page request, as a window",
                                                                              @"the page request, full screen", @"full screen in its stage, then the page request"][way]]);
    // (Settings' root list SwiftUI -- iPadOS 18, common/SettingsRoot.h -- has no row of ours for Settings to pick: Settings' own link to the page, in
    //  General, with the place on it (MSBRootListController -handleURL:withCompletion:). A link is followed again once Settings is in front, and
    //  lands in the same place.)
    if (way == MSBDPageOpenLinkAsWindow || way == MSBDPageOpenLinkFullScreen) { DMOpenSettingsLinkAs(MSBDPageLink(target), MSBDPageOpenIsWindow(way), 0); return; }
    static int token = 0;
    if (!token) notify_register_check("com.besiktasliseba.macstatusbaranddock.openstatusbarpage", &token);
    void (^ask)(void) = ^{
        notify_set_state(token, ((uint64_t)target << 32) | (uint64_t)(uint32_t)time(NULL));
        notify_post("com.besiktasliseba.macstatusbaranddock.openstatusbarpage");
    };
    if (way == MSBDPageOpenAskAsWindow) {
        // (Open Apps as Windows on: Settings opened as every app is -- a new window, its window brought forward, or left as it is when it is in
        //  front already; DMOpenApp also sends an active Finder window back. Settings reads the request as it becomes active, or at once when it
        //  is active already.)
        DM_FEATURE_MARK("settings-page-as-window");
        ask();
        DMOpenApp(@"com.apple.Preferences");
    } else if (way == MSBDPageOpenFullScreenThenAsk) {
        // (Stage Manager: the request once Settings is full screen, so it opens the page in its full-screen layout -- sidebar row picked, the page's
        //  back button named -- as with the other engines, where Settings is full screen before it is active; asked at once, it laid the page out
        //  at its window tile first)
        DMOpenAppFullScreenThen(@"com.apple.Preferences", ask);
    } else {
        ask();
        DMOpenAppFullScreen(@"com.apple.Preferences");
    }
}
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
// "Go": Settings pages, then the apps chosen in Settings (installed ones; Reynard not installed: GET), then "Edit Go Menu…".
static void DMOpenGoMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSMutableArray *places = [NSMutableArray array];   // (Finder's places, as on a Mac's Go menu: each opens in the front Finder window)
    for (NSDictionary *sec in gFinderOn ? DMFinderSidebar() : @[]) for (NSDictionary *r in sec[@"rows"]) {   // (Finder switched off: none)
        if ([r[@"t"] isEqualToString:@"Trash"] || [r[@"t"] isEqualToString:@"Jailbreak"]) continue;
        NSString *p = r[@"p"];
        DMRow *row = [[DMRow alloc] initWithTitle:r[@"t"] enabled:YES handler:DMCloseThen(^{ DMFinderOpen(p, NO); })];
        if ([r[@"desktop"] boolValue]) row.hint = @"⇧⌘D";   // (Go > Desktop, as on a Mac)
        [places addObject:row];
    }
    NSMutableArray *items = [NSMutableArray array];
    if (DMFinderNamedInBar() && !DMExternalScreenOf(btn)) {   // (Finder's own rows: not for TextEdit, Activity Monitor or Display Settings -- audit M7 of 1.8.7.2; the iPad's bar's only, B69)
        DMFinderWindow *f = DMFinderMenuWindow();
        [items addObject:DMFinderRow(@"Back", @"⌘[", f, YES, ^(DMFinderWindow *w) { [w goBack]; })];
        [items addObject:DMFinderRow(@"Forward", @"⌘]", f, YES, ^(DMFinderWindow *w) { [w goForward]; })];
        [items addObject:DMFinderRow(@"Enclosing Folder", @"⌘↑", f, YES, ^(DMFinderWindow *w) { [w goUp]; })];
        [items addObject:[NSNull null]];
        [items addObject:DMFinderRow(@"Go to Folder…", @"⇧⌘G", f, YES, ^(DMFinderWindow *w) { [w dm_goToFolder]; })];
        [items addObject:[NSNull null]];
    }
    [items addObjectsFromArray:places];
    if (places.count) [items addObject:[NSNull null]];
    [items addObjectsFromArray:@[
        [[DMRow alloc] initWithTitle:@"Battery" enabled:YES
                             handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=BATTERY_USAGE", @"go: battery"); })],
        [[DMRow alloc] initWithTitle:@"iPad Storage" enabled:YES
                             handler:DMCloseThen(^{ DMOpenURL(@"prefs:root=General&path=STORAGE_MGMT", @"go: storage"); })],
        [[DMRow alloc] initWithTitle:@"Activity Monitor" enabled:YES handler:DMCloseThen(^{ MSBDActivityMonitorOpen(); })]]];
    NSMutableArray *apps = [NSMutableArray array];
    NSArray<NSString *> *list = DMGoAppBundleIDs();
    for (NSString *entry in list) {
        NSString *bid = entry;
        if ([entry isEqualToString:kDMTerminalToken]) {   // the first installed terminal; none, or listed on its own too: skipped here
            bid = nil;
            for (NSString *t in kDMTerminalApps) if (DMAppInstalled(t)) { bid = t; break; }
            if (!bid || [list containsObject:bid]) continue;
            [apps addObject:[[DMRow alloc] initWithTitle:@"Terminal" enabled:YES handler:DMCloseThen(^{ DMOpenApp(bid); })]];
            continue;
        }
        if (!DMAppInstalled(bid)) {
            if (![bid isEqualToString:kDMReynardBundle]) continue;
            DMRow *get = [[DMRow alloc] initWithTitle:@"Reynard" enabled:YES handler:DMCloseThen(^{ DMOpenURL(kDMReynardPage, @"go: get Reynard"); })];
            get.getBadge = YES; get.hint = @"GET";
            [apps addObject:get];
            continue;
        }
        NSString *title = [kDMTerminalApps containsObject:bid] ? @"Terminal" : DMCall(DMProxyForBundle(bid), @"localizedName");
        [apps addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{ DMOpenApp(bid); })]];
    }
    if (apps.count) { [items addObject:[NSNull null]]; [items addObjectsFromArray:apps]; }
    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Edit Go Menu…" enabled:YES handler:DMCloseThen(^{ DMOpenStatusBarSettings(1); })]];
    DMPresentMenu(btn, kGoLabelKey, kGoPillKey, items);
    DMLog([NSString stringWithFormat:@"[go] menu opened with %lu app entries", (unsigned long)apps.count]);
}

// The SSH icon in the status bar opens a small menu, like the Wi-Fi menu on a Mac: it shows whether OpenSSH is on and turns it on or off (the root helper
// of Mac Settings does the work; this only posts the request).
static const void *kSSHMenuLabelKey = &kSSHMenuLabelKey, *kSSHMenuPillKey = &kSSHMenuPillKey;
static BOOL DMSSHSessionActive(void);
static void DMOpenSSHMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    BOOL connected = DMSSHSessionActive();
    DMRow *state = [[DMRow alloc] initWithTitle:@"SSH: On" enabled:NO handler:nil];
    DMRow *detail = [[DMRow alloc] initWithTitle:connected ? @"Someone is connected" : @"Nobody is connected" enabled:NO handler:nil];
    DMRow *off = [[DMRow alloc] initWithTitle:@"Turn SSH Off" enabled:YES handler:DMCloseThen(^{
        // (hardening: the root helper takes what to do from MacSettings' own preference -- written here as Settings does -- and the notification only
        // says "look again"; the old .disable notification is no longer acted on once the preference exists. common/SSHSwitch.h, as every switch)
        MSBDSSHAsk(0);
        gSSHActive = NO;   // the icon goes at once; the helper's own answer (the state file) follows a moment later. It comes back when SSH is switched on in Settings.
        for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
        DMLog(@"[ssh] switched off from the status bar");
    })];
    DMPresentMenu(btn, kSSHMenuLabelKey, kSSHMenuPillKey, @[state, detail, [NSNull null], off]);
}

// The VPN icon: like the Wi-Fi menu on a Mac, but for a VPN — it only shows while a tunnel is actually connected (Control Center still has its own icon
// for turning one on or off; this is only about knowing one is on, and reaching the app behind it).
static const void *kVPNMenuLabelKey = &kVPNMenuLabelKey, *kVPNMenuPillKey = &kVPNMenuPillKey;
// The icon is iOS's own VPN badge (28 Sep: the native VPN sign), from UIKit's status bar artwork ("Black_VPN", the template the stock
// VPN item draws, tinted like the other icons). If a later iPadOS renames it: the same badge drawn -- a rounded box with "VPN" in it.
static UIImage *DMVPNGlyph(CGFloat textSize) {
    static UIImage *glyph = nil;
    static BOOL tried = NO;
    if (tried) return glyph;
    tried = YES;
    NSBundle *artwork = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/UIKitCore.framework/Artwork.bundle"];
    SEL kit = NSSelectorFromString(@"kitImageNamed:");
    for (NSString *name in @[@"Black_VPN", @"VPN"]) {
        if ([UIImage respondsToSelector:kit]) glyph = ((UIImage *(*)(id, SEL, NSString *))objc_msgSend)([UIImage class], kit, name);
        if (!glyph && artwork) glyph = [UIImage imageNamed:name inBundle:artwork compatibleWithTraitCollection:nil];
        if (glyph) { DMLog([NSString stringWithFormat:@"[vpn] icon: iOS's %@ (%.1f x %.1f)", name, glyph.size.width, glyph.size.height]); break; }
    }
    if (!glyph) {
        UIFont *font = [UIFont systemFontOfSize:MAX(8.0, textSize - 4.0) weight:UIFontWeightBold];
        NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: UIColor.blackColor};
        CGSize ts = [@"VPN" sizeWithAttributes:attrs];
        CGSize size = CGSizeMake(ceil(ts.width) + 6.0, ceil(font.capHeight) + 6.0);
        glyph = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectInset((CGRect){CGPointZero, size}, 0.75, 0.75) cornerRadius:2.5];
            box.lineWidth = 1.5;
            [UIColor.blackColor setStroke]; [box stroke];
            [@"VPN" drawAtPoint:CGPointMake((size.width - ts.width) / 2.0, (size.height - ts.height) / 2.0) withAttributes:attrs];
        }];
        DMLog(@"[vpn] icon: iOS's VPN artwork not found, drawn badge");
    }
    glyph = [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    return glyph;
}
static void DMOpenVPNMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSString *name = gVPNAppName.length ? gVPNAppName : @"a VPN";
    DMRow *state = [[DMRow alloc] initWithTitle:@"VPN: Connected" enabled:NO handler:nil];
    // (the second line: just the connected VPN's name, as Settings > VPN lists it)
    DMRow *detail = [[DMRow alloc] initWithTitle:gVPNConfigName.length ? gVPNConfigName : name enabled:NO handler:nil];
    NSMutableArray *items = [NSMutableArray arrayWithObjects:state, detail, [NSNull null], nil];
    id manager = gVPNManager;
#if DEBUG
    if (gVPNFakeProvider) manager = [NSNull null];   // (tests: the row is shown; tapping it only logs)
#endif
    if (manager) {   // Disconnect, the same as the switch in Settings > VPN (no Connect here: the icon shows only while connected)
        [items addObject:[[DMRow alloc] initWithTitle:@"Disconnect" enabled:YES handler:DMCloseThen(^{
            if (![manager isKindOfClass:[NEVPNManager class]]) { DMLog(@"[vpn] disconnect asked from the status bar -- test, nothing stopped"); return; }
            DMVPNDisconnect(manager);
        })]];
        [items addObject:[NSNull null]];
    }
    if (gVPNAppBundleID.length) {   // (the app itself, not its tunnel extension: DMVPNAppForProvider)
        NSString *app = gVPNAppBundleID;
        [items addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Open %@", name] enabled:YES handler:DMCloseThen(^{
            DMOpenApp(app);
            DMLog([NSString stringWithFormat:@"[vpn] opened %@ from the status bar", app]);
        })]];
    }
    [items addObject:[[DMRow alloc] initWithTitle:@"VPN & Device Management…" enabled:YES handler:DMCloseThen(^{   // (always, like macOS's "Open VPN Settings…")
        DMOpenURL(@"prefs:root=General&path=ManagedConfigurationList", @"vpn settings");   // (path=VPN only reaches General on 15: checked on the M1)
    })]];
    DMPresentMenu(btn, kVPNMenuLabelKey, kVPNMenuPillKey, items);
}
// Disconnect from the VPN menu. A VPN with Connect On Demand (a VPN app's auto-connect) comes straight back when only its connection is stopped
// (0.4 s on the M1), and the public NEVPNManager cannot save another app's configuration ("configuration type is wrong"). Settings' own
// configuration store (NEConfigurationManager, private; SpringBoard can load it -- checked on the iPad 2) is used to turn On Demand off first, as
// the switch in the VPN's own app does; if that is refused, the VPN's app is opened to switch it off there (the only way that keeps it off).
static void DMVPNDisconnect(NEVPNManager *m) {
    NSString *name = gVPNConfigName ?: @"the VPN";
    if (!m.isOnDemandEnabled) { [m.connection stopVPNTunnel]; DMLog([NSString stringWithFormat:@"[vpn] disconnected from the status bar (%@)", name]); return; }
    void (^fallback)(NSString *) = ^(NSString *why) {
        DMLog([NSString stringWithFormat:@"[vpn] %@: auto-connect could not be turned off (%@) -- opening its app", name, why]);
        [m.connection stopVPNTunnel];
        if (gVPNAppBundleID.length) DMOpenApp(gVPNAppBundleID); else DMOpenURL(MSBD_VPN_SETTINGS_URL, @"vpn settings (disconnect)");
    };
    id cfg = nil;
    @try { cfg = [m valueForKey:@"configuration"]; } @catch (id e) { cfg = nil; }   // (the manager's own NEConfiguration)
    Class cm = objc_getClass("NEConfigurationManager");
    id store = [cm respondsToSelector:@selector(sharedManager)] ? ((id (*)(id, SEL))objc_msgSend)(cm, @selector(sharedManager)) : nil;
    SEL load = NSSelectorFromString(@"loadConfigurationsWithCompletionQueue:handler:"), save = NSSelectorFromString(@"saveConfiguration:withCompletionQueue:handler:");
    NSUUID *want = [DMCall(cfg, @"identifier") isKindOfClass:[NSUUID class]] ? DMCall(cfg, @"identifier") : nil;
    if (!want || ![store respondsToSelector:load] || ![store respondsToSelector:save]) { fallback(@"no configuration store"); return; }
    ((void (*)(id, SEL, id, id))objc_msgSend)(store, load, dispatch_get_main_queue(), ^(NSArray *configs, NSError *error) {
        id mine = nil;
        for (id c in configs) if ([DMCall(c, @"identifier") isEqual:want]) { mine = c; break; }
        id vpn = DMCall(mine, @"VPN") ?: DMCall(mine, @"appVPN");
        SEL setOD = NSSelectorFromString(@"setOnDemandEnabled:");
        if (![vpn respondsToSelector:setOD]) { fallback(error ? error.localizedDescription : @"not found"); return; }
        ((void (*)(id, SEL, BOOL))objc_msgSend)(vpn, setOD, NO);
        ((void (*)(id, SEL, id, id, id))objc_msgSend)(store, save, mine, dispatch_get_main_queue(), ^(NSError *e) {
            if (e) { fallback(e.localizedDescription); return; }
            [m.connection stopVPNTunnel];
            DMLog([NSString stringWithFormat:@"[vpn] disconnected from the status bar (%@): auto-connect turned off first", name]);
        });
    });
}
// Minimize the app you are working in: a window in front minimizes its window; anything else (a full-screen app, even when other windows
// exist behind it) goes home, exactly like the orange status bar button.
static void DMMinimizeActiveApp(void) {
    // Stage Manager as the engine: its windows are never "in front" for the checks below (they are no MilkyWay / Aerial views), so this went Home --
    // with Home = Show Desktop (1.3.5) every window went aside, and with the windows staying at Home (sm-free) nothing would happen. The front
    // window minimizes, a full-screen one too (as its yellow light does); with no window in front, Home as before.
    if (DMSMEngine()) {
        NSString *front = DMSMFrontWindowKey();   // (that very window: the app's other windows stay, M-2)
        DMLog([NSString stringWithFormat:@"[action] minimize active app (Stage Manager): front window %@", front.length ? DMSMKeyText(front) : @"none"]);
        if (front.length && DMSMWindowAction(front, @"removeFromSet")) { DM_FEATURE_MARK("sm-minimize-front-window"); return; }
        DMMinimize();
        return;
    }
    BOOL windowsInFront = DMWindowsInFront();
    // The window that minimizes is the active one, the window of the app the menu bar names, by DMActiveApp's own rule: with Keep Covered Windows in
    // Front, the window that came forward while only the windows it kept are above it, not the top one (1.8.7.3, audit M10 of 1.8.7.2: the App menu
    // named Notes and minimized the small Calculator window kept above Notes' big one).
    UIView *topStage = DMTopStage(), *activeStage = DMKeepCoveredActive(topStage);
    DMLog([NSString stringWithFormat:@"[action] minimize active app: windows in front %d, front app %@, top stage %@, active window %@", windowsInFront, [DMFrontApp() bundleIdentifier], topStage ? DMStageBundle(topStage) : @"none", activeStage ? DMStageBundle(activeStage) : @"none"]);
    if (!windowsInFront) { DMMinimize(); return; }
    if ((DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) && activeStage) { DMMinimizeStage(activeStage); return; }
    UIView *top = DMKeepCoveredActive(DMTopWindow());   // (MilkyWay4, as above)
    if (top) DMMinimizeWindow(top); else DMMinimize();
}
static void DMOpenAppMenu(UIButton *btn) {
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    if (DMTitleTapWithMenuOpen(btn)) return;
    NSString *barKey = nil; BOOL otherBar = NO;
    SBApplication *app = DMBarFrontOfTitle(btn, &barKey, &otherBar);   // (B69: the app of this bar's own display; the iPad alone: DMNativeActiveApp() ? nil : DMActiveApp(), as before)
    if (!app) { DMOpenFinderMenu(btn); return; }   // no app open (or our Finder window in front): this title is "Finder"
    NSString *name = [app displayName] ?: [app bundleIdentifier];

    NSMutableArray *items = [NSMutableArray arrayWithObjects:
        [[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"About %@", name] enabled:YES
                             handler:^{ DMShowAppAbout(host, app); }],
        nil];
    // "Check for Updates…": whether this can do anything depends on where the app came from. A stock app updates with iPadOS itself, a sideloaded or
    // TestFlight app has no update mechanism Apple exposes here, and neither does a tweak (Sileo's own list is what the Apple menu's "App Store…" row is
    // for). Only an app that was actually downloaded from the App Store (it has an item ID) can really be checked for an update, so only that one is enabled.
    {
        unsigned long long itemID = [DMCall(DMProxyForBundle([app bundleIdentifier]), @"itemID") unsignedLongLongValue];
        [items addObject:[[DMRow alloc] initWithTitle:@"Check for Updates…" enabled:(itemID != 0) handler:DMCloseThen(^{ DMAppStoreUpdates(); })]];
    }
    [items addObject:[NSNull null]];
    // "Settings…" like macOS, except in Settings itself, where it would only open the app you are in.
    if (![[app bundleIdentifier] isEqualToString:@"com.apple.Preferences"]) {
        [items addObject:[[DMRow alloc] initWithTitle:@"Settings…" enabled:YES handler:DMCloseThen(^{ DMOpenAppSettings(app); })]];
        // (An "App Permissions…" row used to follow here. iOS has no URL for one app's privacy permissions -- Privacy is organised by
        // category (Camera, Photos, ...), not by app -- so it could only open the same page as "Settings…"; the owner asked for it to go.)
        [items addObject:[NSNull null]];
    }
    {   // (another display's bar: its own window, by its key -- the Stage Manager engine; the other engines can't reach a TV's app: greyed)
        NSString *own = otherBar ? barKey : nil;
        [items addObject:[[DMRow alloc] initWithTitle:@"Minimize" enabled:(!otherBar || own.length) handler:DMCloseThen(^{ if (own.length) DMBarFrontMinimize(own); else DMMinimizeActiveApp(); })]];
        DMRow *pinRow = DMWindowPinMenuRow(barKey, otherBar);
        if (pinRow) [items addObject:pinRow];
    }
    [items addObject:[NSNull null]];
    // "Print…" and "Share…", like macOS's own App menu: found in the app's own UI (a Share button is close to universal; a dedicated Print button is
    // rarer, so that one falls back to Share, where Print is usually one of the choices) and activated the same way VoiceOver would, so no hardware
    // keyboard is needed the way the Edit menu's shortcuts do. Whether the app actually has one is only known once the app itself looks (a cross-process
    // question, not something worth a round trip just to grey out a row), so both stay enabled; nothing happens if the app has neither.
    [items addObject:[[DMRow alloc] initWithTitle:@"Print…" enabled:YES handler:DMCloseThen(^{ DMBridgeSend([app bundleIdentifier], MSBDABChanPrint, 0, nil, nil, nil); })]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Share…" enabled:YES handler:DMCloseThen(^{ DMBridgeSend([app bundleIdentifier], MSBDABChanShare, 0, nil, nil, nil); })]];
    [items addObject:[NSNull null]];
    {   // (another display's bar: its app quits there, the display in use stays as it is -- B81, as Minimize)
        NSString *own = otherBar ? barKey : nil;
        DMRow *quitRow = [[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Quit %@", name] enabled:YES
                                              handler:DMCloseThen(^{ if (own.length) DMBarFrontInUseBarAction(own); DMForceQuit(app); })];
        quitRow.hint = @"⌘Q";
        [items addObject:quitRow];
        [items addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Force Quit %@", name] enabled:YES
                                              handler:DMCloseThen(^{ if (own.length) DMBarFrontInUseBarAction(own); DMForceQuit(app); })]];
    }

    DMPresentMenu(btn, kAppLabelKey, kAppPillKey, items);
    DMLog([NSString stringWithFormat:@"[appmenu] opened for %@", [app bundleIdentifier]]);
}


// ---- menu-bar hover switching, like macOS ----
// While one of the left-hand menus is open, moving the pointer onto another left-hand title opens that
// title's menu straight away, without a click. (The right-hand side of the bar is left as it was.)
@interface DMHoverHandler : NSObject
@property (nonatomic, copy) void (^block)(UIHoverGestureRecognizer *);
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMHoverHandler
- (void)hover:(UIHoverGestureRecognizer *)g { if (self.block) self.block(g); }
@end

static void DMOpenMenuForButton(UIButton *b) {
    UIView *fg = b.superview;
    if (b == objc_getAssociatedObject(fg, kButtonKey)) DMOpenMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAppButtonKey)) DMOpenAppMenu(b);
    else if (b == objc_getAssociatedObject(fg, kEditButtonKey)) DMOpenEditMenu(b);
    else if (b == objc_getAssociatedObject(fg, kGoButtonKey)) DMOpenGoMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWinButtonKey)) DMOpenWindowMenu(b);
    else if (b == objc_getAssociatedObject(fg, kDispButtonKey)) DMDispMenuOpen(b);
    else if (b == objc_getAssociatedObject(fg, kAudioButtonKey)) DMOpenAudioMenu(b);
    else if (b == objc_getAssociatedObject(fg, kFileButtonKey)) DMOpenFinderFileMenu(b);
    else if (b == objc_getAssociatedObject(fg, kViewButtonKey)) { if (DMFinderNamedInBar()) DMOpenFinderViewMenu(b); else DMFinderDesktopViewMenuOpen(b); }
    else if (DMAMSlotOf(b) >= 0) DMOpenAppOwnMenu(b);   // (one of the app's own menus: AppMenus.h)
}

// A finger (or a click) on another title while a menu is open opens that title's menu at once, like macOS; before, the catch-all took the tap and
// only closed the open menu, so switching took two taps (menu stress test, iPad 2). Only touches that land on another title are taken; every
// other touch reaches the catch-all as before (a tap outside closes, the same title closes).
@interface DMTitleTapSwitch : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *fg, *host;
@property (nonatomic, weak) UIButton *current;
- (UIButton *)titleAt:(CGPoint)p;
- (void)tapped:(UITapGestureRecognizer *)g;
@end
@implementation DMTitleTapSwitch
- (UIButton *)titleAt:(CGPoint)p {
    UIView *fg = self.fg, *host = self.host;
    if (!fg || !host) return nil;
    const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey, kWiFiButtonKey,
                           kAirPodsButtonKey, kBattButtonKey, kCCButtonKey, DM_AM_BUTTONS };   // (the Control Center icon too: like a Mac's, a click on it with a menu open opens Control Center)
    for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
        UIButton *b = objc_getAssociatedObject(fg, keys[i]);
        if (!b || b.hidden || b == self.current || b.frame.size.width < 1.0) continue;
        if (CGRectContainsPoint(DMConvertToHost(fg, b.frame, host), p)) return b;
    }
    for (DMLAPill *pill in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey))   // (a Live Activity's pill: its card, 1.8.4)
        if (!pill.hidden && pill != self.current && CGRectContainsPoint(DMConvertToHost(fg, pill.frame, host), p)) return pill;
    return nil;
}
// Acted on at touch-down, like a mouse-down on a macOS menu title: at the top edge a touch's end is not reliably delivered to our window (iPad 2,
// portrait: the touch began on the catch-all, its end arrived with no view, so neither the catch-all nor a tap recognizer ever fired). The touch
// itself is then left alone.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    CGPoint p = [touch locationInView:self.host];
    UIButton *b = [self titleAt:p];
    UIButton *cur = self.current;
    UIView *fg = self.fg, *host = self.host;
    BOOL onCurrent = !b && cur && fg && host && CGRectContainsPoint(DMConvertToHost(fg, cur.frame, host), p);
    if (b) dispatch_async(dispatch_get_main_queue(), ^{
        UIView *bfg = b.superview;
        if (!bfg) return;
        DMLog(@"[menu] touch on another title: switching menus");
        DMRemoveOverlayNow();
        if (b == objc_getAssociatedObject(bfg, kSSHButtonKey)) DMOpenSSHMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kVPNButtonKey)) DMOpenVPNMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kBattButtonKey)) DMOpenBatteryMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kCCButtonKey)) DMBattOpenControlCenter(b);
        else if ([b isKindOfClass:[DMLAPill class]]) DMLAOpenCard((DMLAPill *)b);
        else DMOpenMenuForButton(b);
    });
    else if (onCurrent) dispatch_async(dispatch_get_main_queue(), ^{ DMLog(@"[menu] touch on its own title: closed"); DMCloseOverlay(); });
    return NO;
}
- (void)tapped:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    UIButton *b = [self titleAt:[g locationInView:self.host]];
    if (!b) return;
    UIView *fg = b.superview;
    DMLog(@"[menu] tap on another title: switching menus");
    DMRemoveOverlayNow();
    if (b == objc_getAssociatedObject(fg, kSSHButtonKey)) DMOpenSSHMenu(b);
    else if (b == objc_getAssociatedObject(fg, kVPNButtonKey)) DMOpenVPNMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else if (b == objc_getAssociatedObject(fg, kCCButtonKey)) DMBattOpenControlCenter(b);
    else if ([b isKindOfClass:[DMLAPill class]]) DMLAOpenCard((DMLAPill *)b);
    else DMOpenMenuForButton(b);
}
@end
static const void *kTitleTapKey = &kTitleTapKey;
// A title's menu or a status item's (the pointer moving onto it with a menu open: DMAttachMenuHover); Control Center's icon and the clock open
// panels, not menus, and are not reached this way.
static void DMOpenBarTitle(UIButton *b) {
    UIView *fg = b.superview;
    if (b == objc_getAssociatedObject(fg, kSSHButtonKey)) DMOpenSSHMenu(b);
    else if (b == objc_getAssociatedObject(fg, kVPNButtonKey)) DMOpenVPNMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else DMOpenMenuForButton(b);
}
static void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) {
    gOverlayTitle = currentButton;
    {
        DMTitleTapSwitch *sw = [DMTitleTapSwitch new];
        sw.fg = fg; sw.host = host; sw.current = currentButton;
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:sw action:@selector(tapped:)];
        tap.delegate = sw;
        [overlay addGestureRecognizer:tap];
        objc_setAssociatedObject(overlay, kTitleTapKey, sw, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DMHoverHandler *handler = [DMHoverHandler new];
    __weak UIView *weakFg = fg, *weakHost = host;
    __weak UIButton *weakCurrent = currentButton;
    handler.block = ^(UIHoverGestureRecognizer *g) {
        if (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged) return;
        UIView *fg = weakFg, *host = weakHost;
        if (!fg || !host) return;
        CGPoint p = [g locationInView:host];
#if MSBD_FEEL_FB01_SHIPPED   // (the status items' menus too, as a Mac's menu bar extras: the pointer moves across all of them)
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey,
                               kWiFiButtonKey, kAirPodsButtonKey, kBattButtonKey, DM_AM_BUTTONS };
#else
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, DM_AM_BUTTONS };
#endif
        for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
            UIButton *b = objc_getAssociatedObject(fg, keys[i]);
            if (!b || b.hidden || b == weakCurrent) continue;
            if (!CGRectContainsPoint(DMConvertToHost(fg, b.frame, host), p)) continue;
            DMLog(@"[hover] pointer moved onto another title: switching menus");
            DMRemoveOverlayNow();   // instant, no fade, like macOS
            DMOpenBarTitle(b);
            return;
        }
    };
    [overlay addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:handler action:@selector(hover:)]];
    objc_setAssociatedObject(overlay, kHoverHandlerKey, handler, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// ---- Status bar diagnostics (untested iPadOS only, common/Diag.h; 1 Oct, issue #5: on iPadOS 17.0 only Apple's own status bar showed, so a step
// of dressing it quietly gave up there). Counts which step of -dm_layoutLogo each layout pass reached, and a sketch of the status bar window's views:
// class names, frames and hidden/alpha flags only -- no text, nothing personal. Written about 35 s and 105 s after SpringBoard starts (20 s and
// 90 s after the hook check, DMDiagHooks, which itself runs 15 s in), and on request.
static NSMutableDictionary<NSString *, NSNumber *> *gSBDiagSteps;
static void DMSBDiagStep(NSString *step) {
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
static UIView *DMLeadingContainer(UIView *fg) {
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
static UIView *DMFirstStringView(UIView *container) {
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
static BOOL DMLooksLikeTime(NSString *t) {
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

static UIView *DMDateStringView(UIView *container) {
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
#define kTitleMinShown 30.0   // (the least room a title is shown in; the app's own menus leave at least this to Go, Window and Audio: AppMenus.h)
static MSBDNotch gDMNotchNow;   // (iPadOS's multitasking dots in the bar being laid out, while its titles are: DMDotsNotchFor; none: n 0, as before)
static CGFloat DMLayoutTitle(UIView *fg, BOOL rtl, const void *labelKey, const void *buttonKey, const void *pillKey,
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
    NSString *fontKey = [NSString stringWithFormat:@"%.2f/%.2f", baseFont.pointSize, weight];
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
static BOOL DMAMNotchRoom(CGFloat x, const double *lead, int nLead, UIFont *timeFont, CGFloat gap, CGFloat titleMaxRight) {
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
// in a window on this bar's screen, at the screen's top where the bar is, with neither it, its affordance view, any view above them nor its window
// hidden (our Hide Multitasking Dots hides the affordance view: an engine user's bar never has one), and not kept invisible by our Stage Manager
// engine's title bars (its -[SBTopAffordanceDotsView setAlpha:]). The dots' own fading is not read: iPadOS 17 and 18 fade them out a few seconds
// after a touch and in again, and the titles stay where they are meanwhile. Split View and Slide Over: each app's dots, a zone each.
static MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {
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
        if (CGRectIsEmpty(f) || CGRectGetMinY(f) >= barH || CGRectGetMaxY(f) <= 0.0) continue;   // (not up in the bar: a window's own dots, lower down)
        CGFloat mid = [fg convertPoint:CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f)) fromCoordinateSpace:screen.coordinateSpace].x;
        if (mid < 0.0 || mid > width) continue;
        MSBDNotchAdd(&z, rtl ? width - mid : mid, f.size.width / 2.0, kTitleGap * k);
    }
    return z;
}

// The Apple logo is glyph U+F8FF. Measure its real ink (not the text box) once, at 100pt, so it can be
// sized to fill the status bar as tall as possible and centred on what you actually see.
static BOOL DMLogoInkAt100(CGRect *ink) {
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
static UIView *DMTrailingContainer(UIView *fg) {
    BOOL rtl = DMBarRTL(fg);
    CGFloat W = fg.bounds.size.width;
    UIView *best = nil;
    for (UIView *v in fg.subviews) {
        if (![NSStringFromClass([v class]) isEqualToString:@"UIView"]) continue;
        if ((rtl ? W - v.center.x : v.center.x) <= W / 2.0) continue;
        if (v.subviews.count == 0) continue;
        if (!best || v.subviews.count > best.subviews.count) best = v;
    }
    return best;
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
static UIColor *DMBarItemColor(UIView *fg, UIView *timeLabel) {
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
static void DMBarDarkText(UIView *fg, BOOL dark) {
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
static void DMApplyBarItemColor(UIView *fg, UIColor *c, BOOL background) {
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
    const void *icons[] = { kSpotIconKey, kWiFiIconKey, kVPNIconKey, kMuteIconKey, kSSHIconKey, kCCIconKey, kStripPrevIconKey, kStripNextIconKey };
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
static NSString *DMTimeString(void) {
    static NSDateFormatter *formatter = nil;
    static NSString *format = nil;
    // (perf: working the format out from the template is the slow part; it is done again only when the seconds setting changes or the region /
    // 12-24 hour setting does -- 1.3.3, audit L-8: that took up to a minute before -- and once a minute as a backstop)
    static NSString *want = nil; static BOOL wantSeconds = NO; static CFTimeInterval wantAt = -100; static unsigned wantGen = 0;
    if (!want || wantSeconds != gShowSeconds || wantGen != gDMLocaleGen || CACurrentMediaTime() - wantAt > 60.0) {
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
static UIFont *DMTabularFont(UIFont *base) {
    UIFontDescriptor *d = [base.fontDescriptor fontDescriptorByAddingAttributes:@{
        UIFontDescriptorFeatureSettingsAttribute: @[ @{
            UIFontFeatureTypeIdentifierKey: @6,        // kNumberSpacingType
            UIFontFeatureSelectorIdentifierKey: @0,    // kMonospacedNumbersSelector
        } ],
    }];
    return [UIFont fontWithDescriptor:d size:base.pointSize];
}

static BOOL gApplyingClockTransform = NO;   // true while our own code writes a clock label's transform

// Moves a label sideways so its left edge lands on targetLeft (fg coordinates). Centre and
// bounds ignore transforms, so they give the label's laid-out position however it is shifted.
static void DMShiftLabel(UIView *fg, UIView *label, CGFloat targetLeft) {
    if (!label) return;
    CGPoint c = [label.superview convertPoint:label.center toView:fg];
    CGFloat tx = targetLeft - (c.x - label.bounds.size.width / 2.0);
    objc_setAssociatedObject(label, kClockShiftKey, @(tx), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gApplyingClockTransform = YES;
    label.transform = CGAffineTransformMakeTranslation(tx, 0);
    gApplyingClockTransform = NO;
}

static BOOL DMLabelShown(UIView *v) { return v && !v.hidden && v.alpha > 0.01 && v.bounds.size.width > 0; }

// Is this string view the clock's date label (the second string in the leading region)?
static BOOL DMIsDateLabel(UIView *v) {
    UIView *container = v.superview;
    UIView *fg = container.superview;
    if (!fg || !objc_getAssociatedObject(fg, kLogoKey)) return NO;
    return v == DMDateStringView(container);
}

// Is this string view the clock's time label in one of our status bar copies?
// ---- the time on the Lock Screen / Cover Sheet ----
// There the stock status bar drops its whole time-and-date group (the big clock shows the time), which left the date we draw with an empty space
// beside it. The time is then drawn by us in the same place, font and colour as it was, updated every second (2026-09-24).
static const void *kTimeProxyKey = &kTimeProxyKey, *kTimeSlotKey = &kTimeSlotKey, *kTimeSlotFontKey = &kTimeSlotFontKey;
static NSHashTable<UILabel *> *gTimeProxies;
static NSString *DMTimeString(void);
static void DMShowTimeProxy(UIView *fg, BOOL show) {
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
static CGRect DMImageInkRect(UIImage *img) __attribute__((noinline));   // (M05: kept out of line, as before the move: a crash in it stays the mute icon's)
static CGRect DMImageInkRect(UIImage *img) {   // (in points: the part of the picture that is drawn, alpha above 40 of 255 as in the fan's own edges)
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
// Returns whether it laid the copy out (a copy with no status icons region is left alone). (x in leading coordinates, DMBarRTL: in a right-to-left
// language the icons close up to the left edge, ours on their right.)
static BOOL DMLayoutWithoutClock(UIView *fg) {
    DMShowTimeProxy(fg, NO);
    ((UIView *)objc_getAssociatedObject(fg, kDateProxyKey)).hidden = YES;
    ((UIView *)objc_getAssociatedObject(fg, kClockButtonKey)).hidden = YES;
    UIView *trailing = DMTrailingContainer(fg);
    if (!trailing) return NO;
    BOOL rtl = DMBarRTL(fg);
    UIImageView *spotIcon = objc_getAssociatedObject(fg, kSpotIconKey);
    UIButton *spotBtn = objc_getAssociatedObject(fg, kSpotButtonKey);
    CGFloat shift = 0.0;
    // Requirement (2026-09-25): a locked iPad shows only passive icons -- the Spotlight icon goes too (a tap on it opened Spotlight over the Lock Screen),
    // and the status icons close up to the right edge in its place. It comes back (fading in) with the clock after unlocking.
    if (spotIcon && !spotIcon.hidden) { spotIcon.hidden = YES; spotBtn.hidden = YES; objc_setAssociatedObject(fg, kSpotLockHidKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    DMBattLockLayout(fg);   // (the Control Center icon goes the same way, and the battery is iOS's own there: BatteryMenu.h)
    DMAirPodsLockLayout(fg);   // (and the AirPods item is iPadOS's own there too: AirPodsMenu.h)
    DMLAHidePills(fg);      // (and the Live Activities' pills: the Lock Screen shows the activities itself -- LiveActivities.h)
    UIView *prevTrail = objc_getAssociatedObject(fg, kTrailShiftKey);
    if (prevTrail && prevTrail != trailing) prevTrail.transform = CGAffineTransformIdentity;
    objc_setAssociatedObject(fg, kTrailShiftKey, trailing, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // the VPN, mute and SSH icons (ours) go just left of the status icons, as elsewhere
    __block CGFloat left = CGFLOAT_MAX;
    for (UIView *sub in trailing.subviews) {
        if (sub.hidden || sub.alpha < 0.05 || sub.bounds.size.width < 1.0) continue;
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
    DMWiFiRefreshIcon(fg);
    closeUp(kWiFiIconKey, kWiFiButtonKey);   // (the Wi-Fi icon nearest the status icons, as elsewhere)
    closeUp(kVPNIconKey, kVPNButtonKey);
    {   // the mute icon (ours) after the VPN icon, as elsewhere (DMMuteIconWanted)
        DMReadRingerState();
        UIImageView *muteIcon = DMMuteIcon(fg, k);
        BOOL show = DMMuteIconWanted() && left < CGFLOAT_MAX && muteIcon.image;
        muteIcon.hidden = !show;
        if (show) {
            CGFloat w = ceil(muteIcon.image.size.width), h = ceil(muteIcon.image.size.height);
            left -= 8.0 * k + w;
            CGFloat midY = [trailing convertPoint:CGPointMake(0, CGRectGetMidY(trailing.bounds)) toView:fg].y;
            muteIcon.frame = DMBarRect(fg, rtl, CGRectMake(left, round(midY - h / 2.0), w, h));
            [fg bringSubviewToFront:muteIcon];
        }
    }
    closeUp(kSSHIconKey, kSSHButtonKey);
    DMApplyBarItemColor(fg, DMBarItemColor(fg, nil), NO);   // (the icons that show here, in the status icons' colour: no time label on this copy)
    if (fabs(DMBarShiftOf(rtl, trailing.transform) - shift) < 0.5) return YES;
    BOOL onScreen = fg.window && !fg.window.hidden;
    void (^apply)(void) = ^{ trailing.transform = DMBarShift(rtl, shift); };
    if (onScreen) [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:apply completion:nil]; else apply();
    return YES;
}
// iPadOS 17+ (SystemStatusUI): a copy that is not ours yet is laid out in this run loop's layout pass (before the frame is drawn) when its labels arrive or
// change -- iOS fills a copy's leading region without a layout pass of the foreground view there (DMRelayoutUnattachedBars). 15/16: DMClockBackNow.
static UIView *DMLeadingContainer(UIView *fg);
static UIView *DMFirstStringView(UIView *container);
static int gDMBarLayoutDepth = 0;   // (a status bar copy's layout pass is running, iOS's part or ours: DMAttachIfFilledNow)
static const void *kAttachNextTurnKey = &kAttachNextTurnKey;   // (a copy's layout asked for at the next turn of the run loop: DMAttachIfFilledNow)
static const void *kHoldGaveUpKey = &kHoldGaveUpKey;      // (the safety release let this copy go: never held again, see DMHoldSafetyCheck)
static __unsafe_unretained UIView *gDMBarLayingOut = nil;   // (the copy that pass is for: identity only, never messaged)
static int gDMBarUpdateDepth = 0;   // (STUIStatusBar is placing its region items -- inside iOS's own constraint / layout pass: SBAttach17Regions)
static BOOL DMBarLayingOut(UIView *fg) { return gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut; }   // (that copy's own layout pass is running)
static void DMHoldStatusBarCopy(UIView *fg);
static const void *kBarClosedUpKey = &kBarClosedUpKey;   // @YES: the copy's last layout had no clock, the icons closed up (DMLayoutWithoutClock); the full layout ends it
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
static void DMAttachIfFilled(UIView *fg, const char *why) { DMAttachIfFilledNow(fg, why, NO); }
static BOOL DMIsTimeLabel(UIView *v) {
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
static const void *kBarLookLockedKey = &kBarLookLockedKey;   // @YES: the copy's last layout gave it the locked look (kept: the watcher's K-5 record is cleared to ask)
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
static NSSet<NSValue *> *DMBarShownItems(UIView *fg) {   // (which of those show now)
    NSMutableSet *s = [NSMutableSet set];
    for (NSValue *k in DMBarFadeBackKeys()) { UIView *v = objc_getAssociatedObject(fg, k.pointerValue); if (v && !v.hidden) [s addObject:k]; }
    return s;
}
static void DMBarFadeBack(UIView *fg, NSSet<NSValue *> *shownBefore, UIView *timeLabel, BOOL clockBack) {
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
static BOOL gDMHoldOwnAlpha = NO;   // (our own setAlpha: of the hold itself -- not iOS's wish)
// iPadOS 17+: SpringBoard keeps spare bar copies in a hidden reuse pool window (SBStatusBarReusePool) and hands one to SBStatusBarWindow at an unlock.
// A pooled copy is never filled, so it was held, given up as "still empty after 30 s" and then, reused at the next unlock, shown stock until our
// layout came (one frame in the stock-frame watch, 17.5.1). A copy in a hidden window is not held (nothing of it shows); it is held when it comes
// into a visible window. 15/16: as before.
static BOOL DMBarCopyPooled(UIView *fg) {
    if (!DMSBUseSTUI()) return NO;
    UIWindow *w = fg.window;
    return w && (w.hidden || [NSStringFromClass([w class]) rangeOfString:@"ReusePool"].location != NSNotFound);
}
static void DMHoldStatusBarCopy(UIView *fg) {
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
static const void *kItemsAskKey = &kItemsAskKey;   // @1: an ask is on its way; @2: owed (the last one found no bar or no data)
static void DMBarItemsAskAgain(UIView *fg) {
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
static void DMReleaseStatusBarCopy(UIView *fg) {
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
static BOOL DMStockVPNRecheck(UIView *fg) {   // (a copy that has just become ours: its items are asked again -- VPN badge, spinner, activity pill, Wi-Fi.
    id bar = fg.superview;                     //  NO: nothing was asked, no bar above the copy or no data yet -- DMBarItemsAskAgain asks again later)
    while (bar && ![bar isKindOfClass:DMSBClass("_UIStatusBar")]) bar = [bar superview];
    SEL upd = NSSelectorFromString(@"_updateWithAggregatedData:");
    id data = DMCall(bar, @"currentAggregatedData");
    if (!data || ![bar respondsToSelector:upd]) return NO;
    ((void (*)(id, SEL, id))objc_msgSend)(bar, upd, data);
    return YES;
}
// Our icons beside the status icons (VPN, mute, SSH) are placed from where the status icons start, in our layout pass. iOS updates its icons without
// one (the Wi-Fi icon coming back seconds after a VPN connects moved the Airplane icon under our VPN badge for about a second, 28 Sep), so right
// after each of its data updates our copy is laid out again (and once more after its icon animations).
static void DMStatusIconsUpdated(id bar) {
#if DEBUG
    gDMIconsUpdatedCalls++;   // (podmenu_probe: iPadOS's data updates of a bar)
    DMAPFakeBarRecheck((UIView *)bar);   // (the made-up Bluetooth item put back where iPadOS replaced the bar's overlay, while sbfakebt_ is on: AirPodsMenu.h)
#endif
    // (nothing of ours beside them; the Wi-Fi icon also follows the bars from here, and the AirPods button iPadOS's item: it comes, goes and moves
    //  with the battery's percentage, 1.8.8.1)
    if (!(gVPNActive || gSSHActive || gMuteIconShown || gWiFiMenuOn || gAirPodsMenuOn)) return;
    UIView *fg = DMCall(bar, @"foregroundView");
    if (![fg isKindOfClass:[UIView class]] || !objc_getAssociatedObject(fg, kLogoKey)) return;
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
%group VPNRestartGate
%hook SBRestartManager
- (void)restartWithTransitionRequest:(id)request {
    BOOL ours = gOwnRespringAt > 0 && CACurrentMediaTime() - gOwnRespringAt < 10.0;
    if (gRestartGateOpen || ours || DMTestFlag("/tmp/msb-norestartgate") || !DMRespringNeedsVPNWarning()) {
        DMLog([NSString stringWithFormat:@"[restart] request goes ahead%@: %@", ours ? @" (our own respring)" : @"", [[request description] substringToIndex:MIN((NSUInteger)240, [request description].length)]]);
        gRestartGateOpen = NO; gOwnRespringAt = 0;
        %orig;
        return;
    }
    DMLog([NSString stringWithFormat:@"[vpnwarn] a restart request held (%@)", [[request description] substringToIndex:MIN((NSUInteger)160, [request description].length)]]);
    id manager = self, held = request;
    dispatch_async(dispatch_get_main_queue(), ^{
        DMRespringWarnThen(^{ gRestartGateOpen = YES; ((void (*)(id, SEL, id))objc_msgSend)(manager, @selector(restartWithTransitionRequest:), held); });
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
%group StockPillItem
%hook _UIStatusBarPillBackgroundActivityItem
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
static void DMStockVPNInit(void) {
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

// What moves with the strip, shown now: its titles' labels (ours and the app's own slots) by their text, and the chevrons' pictures (the one
// after the titles moves with the page, ours after it: 1.8.9.5), for the slide.
static NSDictionary<NSString *, UIView *> *DMStripMovers(UIView *fg) {
    NSMutableDictionary<NSString *, UIView *> *m = [NSMutableDictionary dictionary];
    const void *keys[] = { kEditLabelKey, kGoLabelKey, kWinLabelKey, kDispLabelKey, kAudioLabelKey };
    for (unsigned i = 0; i < sizeof keys / sizeof keys[0]; i++) { UILabel *l = objc_getAssociatedObject(fg, keys[i]); if (l && !l.hidden && l.text.length) m[l.text] = l; }
    for (unsigned i = 0; i < kMSBDAppMenuSlots; i++) { UILabel *l = objc_getAssociatedObject(fg, &gAMLabelKeys[i]); if (l && !l.hidden && l.text.length) m[l.text] = l; }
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
__attribute__((noinline)) static BOOL DMStripReveal(UIView *fg, NSString *title) {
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
// Control Center's own full-width status bar copy (SBControlCenterWindow, outside its header's CCUIStatusBar): UIStatusBar_Modern's setAlpha:
// hook keeps it hidden while Control Center is up (Control Center's duplicates, "keepbar"), and iPadOS 18 makes a new one for every presentation;
// dressing it as our menu bar (our buttons, titles, icons) cost ~11 ms of every open and every close and was never seen. Not dressed (18).
// 15-17 with our own Control Center (CCPanel.h): every copy in Control Center's window, its header's too -- ours shows our real bar through, and
// dressing the header's copy at each open cost ~40 ms there (the 17.5 spike's samples). Dressed again once iPadOS's Control Center is back. 18 with
// ours (CC18Shape.h): the same -- Apple's header, with its copy, is hidden while the panel shows.
static BOOL DMBarCopyIsCCDuplicate(UIView *fg) {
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
    UIView *prev = gDMBarLayingOut;
    gDMBarLayoutDepth++; gDMBarLayingOut = (UIView *)self;
    @try {
        [self dm_layoutLogoBody];
    } @finally {
        gDMBarLayingOut = prev; gDMBarLayoutDepth--;
    }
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
        const void *keys[] = { kSSHIconKey, kSSHButtonKey, kVPNIconKey, kVPNButtonKey, kWiFiIconKey, kWiFiButtonKey, kBattButtonKey, kAirPodsButtonKey, kCCIconKey, kCCButtonKey, kCCPillKey, kMuteIconKey, kLogoKey, kButtonKey, kPillKey, kAppLabelKey, kAppButtonKey, kAppPillKey, kDateProxyKey, kClockButtonKey, kSpotIconKey, kSpotButtonKey, kEditLabelKey, kEditButtonKey, kEditPillKey, kGoLabelKey, kGoButtonKey, kGoPillKey, kWinLabelKey, kWinButtonKey, kWinPillKey, kDispLabelKey, kDispButtonKey, kDispPillKey, kAudioLabelKey, kAudioButtonKey, kAudioPillKey, kBackgroundKey, kLightsKey , kFileLabelKey, kFileButtonKey, kFilePillKey, kViewLabelKey, kViewButtonKey, kViewPillKey, DM_AM_LABELS, DM_AM_BUTTONS, DM_AM_PILLS };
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
        logo = [UILabel new];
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
    NSString *appName = frontApp ? ([frontApp displayName] ?: [frontApp bundleIdentifier]) : ((barTV ? nil : DMNativeActiveAppName()) ?: @"Finder");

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
        lights.greenDisabled = DMAppNeedsFullScreen([frontApp bundleIdentifier]);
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
        if (extra == timeLabel || extra == dateLabel || extra.hidden || extra.alpha < 0.05 || extra.bounds.size.width < 1.0) continue;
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
    {   // where the Control Center icons start (for the keyboard pill, which sits just left of them)
        CGFloat left = CGFLOAT_MAX;
        for (UIView *sub in trailing.subviews) {
            if (sub.hidden || sub.alpha < 0.05 || sub.bounds.size.width < 1.0) continue;
            CGFloat x = DMBarLead(fg, rtl, [trailing convertRect:sub.frame toView:fg]);
            if (x < left) left = x;
        }
        CGFloat trailLead = left, regionLead = CGFLOAT_MAX;   // (the status icons' own start, which moves with the clock; the other regions' items, which stay)
        // Temporary items the status bar may put in its other region containers (the right half): they count as status icons too.
        for (UIView *region in fg.subviews) {
            if (region == trailing || region == container || ![NSStringFromClass([region class]) isEqualToString:@"UIView"]) continue;
            NSMutableArray *pending = [NSMutableArray arrayWithArray:region.subviews];
            while (pending.count) {
                UIView *v = pending.lastObject; [pending removeLastObject]; [pending addObjectsFromArray:v.subviews];
                if (v.hidden || v.alpha < 0.05 || v.bounds.size.width < 1.0) continue;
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
        vpnIcon.hidden = vpnButton.hidden = !gVPNActive;
        if (gVPNActive && left < CGFLOAT_MAX && vpnIcon.image) {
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
        sshIcon.hidden = sshButton.hidden = !gSSHActive;
        if (gSSHActive && left < CGFLOAT_MAX && sshIcon.image) {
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
        if (left < CGFLOAT_MAX && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0) gStatusIconsLeft = rtl ? 0.0 : left;   // (the keyboard button's place: left-to-right only, see DMPlaceKeyboardPill)
        if (left < pillsFrom) { rightLead = MSBDBarEndWithPills(rightLead, left); rightLeadOther = MSBDBarEndWithPills(rightLeadOther, left); }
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
    CGFloat appRight = DMLayoutTitle(fg, rtl, kAppLabelKey, kAppButtonKey, kAppPillKey, appName, UIFontWeightBold, timeFont,
                                     timeCentre.y, titlesStart, titleMaxRight,
                                     ^(UIButton *b) { DMLog(@"[appbutton] tapped"); DMOpenAppMenu(b); });
    BOOL finderTitles = !barTV && DMFinderNamedInBar() && appRight > 0;   // (our Finder in front, a Finder window or its Quick Look: File and View too, like a Mac's Finder;
                                                                  //  not for TextEdit, Activity Monitor or Display Settings, our other windows -- audit M7 of 1.8.7.2)
    BOOL desktopView = !barTV && gFinderOn && !finderTitles && !frontApp && !DMNativeActiveApp() && appRight > 0;   // (1.8.9.4: the desktop's own View menu on the iPad's bar)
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
    NSMutableArray<NSString *> *amShown = [NSMutableArray array];
    CGFloat amGap = kTitleGap * k, amReserve = 0;
    if (amWant.count) {
        // (each of ours: its width, but never less than DMLayoutTitle needs to show it -- Go's 19 pt alone left it hidden, review M3)
        amReserve = MAX(DMAMTitleWidth(@"Go", timeFont), kTitleMinShown) + amGap;
        if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) amReserve += MAX(DMAMTitleWidth(@"Window", timeFont), kTitleMinShown) + amGap;
        if (DMDispMenuWanted()) amReserve += MAX(DMAMTitleWidth(@"Display", timeFont), kTitleMinShown) + amGap;
        if (gAudioTabShown) amReserve += MAX(DMAMTitleWidth(@"Audio", timeFont), kTitleMinShown) + amGap;
    }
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
    // (Scroll Menus That Don't Fit, 1.8.8.2: where the rule above left the app's last menus out, the titles between its name and our Go are a strip
    //  that scrolls instead, ours right after it (1.8.9.5) -- statusbar/MenuStrip.h; anywhere else it changes nothing)
    DMStripLayout(fg, rtl, timeFont, timeCentre.y, k, amBundle, barTV ? 1 : 0, amWant, amShown, appRight, titleMaxRight - amReserve, titleMaxRight, &leftEnd);
    gDMNotchNow.n = 0;   // (the dots' zones are this layout's titles' only)
    objc_setAssociatedObject(fg, kAMShownKey, [amShown copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DMAMHideSlots(fg, amShown.count);   // (the slots not used now: an app with fewer menus, another app, no room)
    if (clockW <= 0) container.transform = DMBarShift(rtl, leftEnd + kLeftGroupGap * k - baseLeft);   // (no clock: the region parked after the titles, as before)
    // ---- the bar's two ends never meet: the date gives way to the titles first (common/BarEnds.h) ----
    // The date shows when the titles, laid out as without it, leave it room too; else it goes, and comes back when they do (half a point
    // either way). A change lays the copy out again at once, the date and the icons as they now go, with no slide; once per layout.
    if (MSBDBarDateShows(tw > 0, !dateOff, leftEnd, dateOff ? rightLeadOther : rightLead, endsGap) == dateOff) {
        objc_setAssociatedObject(fg, kBarDateOffKey, dateOff ? nil : @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gDMBarDateTurn) {
            gDMBarDateTurn = YES;
            @try { [self dm_layoutLogoBody]; } @finally { gDMBarDateTurn = NO; }
        }
    }

    DMApplyBarItemColor(fg, barColor, YES);   // (every item of ours, in one place: DMBarItemColor)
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

%group CoverSheetLeaving
%hook SBCoverSheetPresentationManager
- (void)coverSheetSlidingViewController:(id)vc prepareForDismissalTransitionForReversingTransition:(BOOL)reversing forUserGesture:(BOOL)gesture {
    %orig;
    DMBarCoverLeaving();
}
%end
%end
// (the pull's two moments, DMCoverSheetCoversBarOf: hooked where both of SpringBoard's calls are there with the expected types, on 15-18)
static void (*o_CSPullBegan)(id, SEL, id);
static void DMCSPullBegan(id self, SEL _cmd, id vc) {
    o_CSPullBegan(self, _cmd, vc);
    if (DMLockUp(DMSBManager("SBLockScreenManager"))) return;   // (locked: the bar has its locked look anyway)
    gDMCSPullPending = YES; gDMCSPullAt = CACurrentMediaTime();
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[lock] a Notification Center pull began: the bar keeps its look until it commits");
}
static void (*o_CSPullCommit)(id, SEL, id, BOOL);
static void DMCSPullCommit(id self, SEL _cmd, id vc, BOOL presented) {
    o_CSPullCommit(self, _cmd, vc, presented);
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
    // (ours from here: one in the locked look; not ours yet: the screen's own copy, last laid out by us without a clock)
    if (!ours && (!objc_getAssociatedObject(fg, kBarClosedUpKey) || !DMSBIsBarWindowName(NSStringFromClass([fg.window class])))) return;
    if (gDMBarLayoutDepth > 0 && fg == gDMBarLayingOut) return;   // (inside that copy's own layout pass: the pass lays it out)
    if (![fg isKindOfClass:DMSBClass("_UIStatusBarForegroundView")]) return;
    UIView *c = DMLeadingContainer(fg);
    if (!c || !DMFirstStringView(c) || DMBarLockedNow()) return;   // (the Lock Screen's copy has no time there; locked, the locked look stays)
    if (!ours) DMHoldStatusBarCopy(fg);   // (released by the layout that makes it ours: iOS's items asked then, DMBarItemsAskAgain)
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

// A Dock icon's menu is a _UIContextMenuContainerView added to SBFloatingDockWindow; it is removed when the menu closes.
@interface _UIContextMenuContainerView : UIView
@end
%group MSBDMenuBarMain
%hook _UIContextMenuContainerView
- (void)didMoveToWindow {
    %orig;
    UIWindow *w = ((UIView *)self).window;
    if (w && gCtxAskedAt > 0) { DMLog([NSString stringWithFormat:@"[ctxperf] menu on screen %.0f ms after it was asked (%@)", (CACurrentMediaTime() - gCtxAskedAt) * 1000.0, NSStringFromClass([w class])]); gCtxAskedAt = 0; }
    if (w && [NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) {
        gDockMenuWindow = w;   // (before the levels: our native windows go just under this window, DMNativeFrontLevel)
        if (!gDockMenuOpen) { gDockMenuOpen = YES; DMLog(@"[lights] dock menu opened: windows go under the Dock"); }
        DMApplyWindowLevel();
    } else if (!w && gDockMenuOpen) {
        gDockMenuOpen = NO; gDockMenuWindow = nil;
        DMLog(@"[lights] dock menu closed: windows back to normal");
        DMApplyWindowLevel();
    }
    // A Home Screen icon's menu (in SBHomeScreenWindow, under the windows): the windows fade while it is open (DMSyncWindowFade)
    if (w && [NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) {
        if (!gHomeMenuOpen) { gHomeMenuOpen = YES; DMLog(@"[lights] Home Screen icon menu opened: windows fade away"); }
        dispatch_async(dispatch_get_main_queue(), ^{ DMSyncWindowFade(); });
    } else if (!w && gHomeMenuOpen) {
        gHomeMenuOpen = NO;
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
    const void *keys[] = { kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey,
                           kVPNButtonKey, kWiFiButtonKey, kAirPodsButtonKey, kSpotButtonKey, kClockButtonKey, kBattButtonKey, kCCButtonKey, DM_AM_BUTTONS };   // (the battery: our menu, not Control Center, while Battery Menu is on)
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
static UIView *DMBarControlAtScreenPoint(CGPoint p) {
    UIScreen *main = [UIScreen mainScreen];
    for (UIView *fg in gCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || w.hidden || w.screen != main || fg.bounds.size.width < 300.0 || DMEffectiveAlpha(fg) < 0.5) continue;
        CGPoint q = [fg convertPoint:p fromCoordinateSpace:main.coordinateSpace];
        if (!CGRectContainsPoint(fg.bounds, q)) continue;
        UIView *lightsView = objc_getAssociatedObject(fg, kLightsKey);
        if (lightsView && !lightsView.hidden && CGRectContainsPoint(lightsView.frame, q)) return lightsView;
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kAirPodsButtonKey,
                               kVPNButtonKey, kWiFiButtonKey, kSpotButtonKey, kClockButtonKey, kBattButtonKey, kCCButtonKey, DM_AM_BUTTONS };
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
        const void *keys[][2] = { {kSSHIconKey, kSSHButtonKey}, {kVPNIconKey, kVPNButtonKey}, {kMuteIconKey, NULL}, {kWiFiIconKey, kWiFiButtonKey}, {kAirPodsButtonKey, NULL} };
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
    CGRect f = [dots convertRect:dots.bounds toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    CGRect area = CGRectMake(CGRectGetMidX(f) - 36.0, 0.0, 72.0, MAX(34.0, CGRectGetMaxY(f)));
    return CGRectContainsPoint(area, p) ? nil : @"elsewhere";
}
// Every app on screen has its own dots (Split View: two; Slide Over: the app over the other one's), so each one seen is asked -- not only the last
// one laid out: a tap on a Slide Over app's dots opened our Go menu under them (A12Z 18.5, 1.6.0).
static BOOL DMPointOnMultitaskingDots(UIView *fromView, CGPoint point) {
    if (gHideMultitaskingDots) return NO;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:gDotsViews.allObjects ?: @[]];
    if (gDotsAffordance && ![views containsObject:gDotsAffordance]) [views addObject:gDotsAffordance];
    if (!views.count) return DMDotsNo(@"no dots view seen yet");
    CGPoint p = [fromView convertPoint:point toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    NSString *why = nil;
    for (UIView *aff in views) {
        NSString *no = DMPointOnOneDots(aff, p);
        if (!no) return YES;
        if (!why || ![no isEqualToString:@"elsewhere"]) why = no;
    }
    return DMDotsNo(why);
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
    for (UIView *sub in DMTrailingContainer(fg).subviews)   // (a status icon shown, as DMLayoutWithoutClock reads them)
        if (!sub.hidden && sub.alpha >= 0.05 && sub.bounds.size.width >= 1.0) return YES;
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
static BOOL DMEdgeStripAtScreenPoint(CGPoint p);   // (auto-hide's top-edge touch strip, below)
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
@interface SBControlCenterController : NSObject
- (UIGestureRecognizer *)statusBarPullGestureRecognizer;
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

static CGFloat DMEffectiveAlpha(UIView *v) {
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
}
// Battery (layering audit F2): the link is for the crossfade (~0.3 s). A steady state with two copies visible (a window over a full-screen app,
// the status bar over a game) kept it running every frame for as long as it lasted. Once the copies and their opacities have not changed for
// 0.5 s the link pauses with the clock left where it is; the 0.25 s tick (DMStartClockBalanceIfNeeded) restarts it when anything changes and
// gives the clock back when only one copy is left.
static NSString *gBalanceSig = nil;          // the copies and their opacities as last seen
static CFTimeInterval gBalanceSteadySince = 0;
static BOOL gBalancePaused = NO;             // paused while steady (the clocks stay as they were balanced)
static NSString *DMBalanceSignature(NSArray<UIView *> *visible) {
    NSMutableString *sig = [NSMutableString string];
    for (UIView *fg in visible) [sig appendFormat:@"%p:%.2f;", fg, DMEffectiveAlpha(fg)];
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
        UIView *best = group[0];
        for (UIView *fg in group) if (DMEffectiveAlpha(fg) > DMEffectiveAlpha(best)) best = fg;
        UIView *owner = [gClockOwners objectForKey:sc];
        // keep the current owner unless another copy is clearly more opaque (no flicker when they are level)
        if (!owner || ![group containsObject:owner] || DMEffectiveAlpha(best) > DMEffectiveAlpha(owner) + 0.03) owner = best;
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
static void DMStartClockBalanceIfNeeded(void) {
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
static BOOL DMSSHSessionActive(void) {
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
@interface _SBTopAffordanceView : UIView
@end
static BOOL DMDotsOurs(UIView *v) {   // (15/16: every affordance view, as before; 17+: one that holds the dots view)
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
static void DMDotsNotchWatch(void) {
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
static BOOL DMAutoHideLayout(void) { return DMAutoHidePref() && (gDMPointerAttached || (gSBFakePointer.y >= 0 && DMTestFlag("/tmp/macstatusbar-debug"))); }   // (debug: a ptrfake_ stand-in pointer counts as attached, for tests without a real one)   // tiles use the top 24 pt (not tied to the Lock Screen: no re-tile at each lock/unlock)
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
static CGFloat gDMMenuBarH = 0;
static void DMSyncDockMenuBarState(void);
static CGFloat gDMMenuBarStockH = 0;        // (iOS's own height of that bar, the size left out: 24 / 20 -- what the size added is gDMMenuBarH less this)
static __thread int gDMBarStockDepth = 0;   // (Menu Bar Size: while > 0 the providers give iOS's own +height, on this thread only -- DMBarSizeHeightFor)
static __thread int gDMBarAskExternal = 0;   // (Menu Bar Size per display: while > 0 a bar's height is asked for a scene on another display, on this thread only -- the MenuBarSizeManager hooks, R6)
static CGFloat DMMenuBarUnknownHeight(void) { return MSBDMenuBarSizeHeight(gDMBarSize, kMSBDMenuBarDefault); }
static CGFloat DMMenuBarHeight(void) {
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
static CGFloat DMMenuBarKnownHeight(void) { return gDMMenuBarH; }
__attribute__((visibility("default"))) double MSBDMenuBarHeightNow(void) { return gStockBar ? -1.0 : DMMenuBarHeight(); }   // (the Dock part: a side Dock keeps off the bar, Settings > Dock > Position)
static CGFloat DMMenuBarStockHeight(void) { return gDMMenuBarStockH; }

// ===== Menu Bar Size (1.7.3; Settings > Status Bar > Menu Bar Size, common/MenuBarSize.h) =========================================================
// The root of a taller menu bar: iOS's own bar, made taller in SpringBoard. A bar's look comes from its visual provider, picked per screen
// (+[_UIStatusBarVisualProvider_Pad visualProviderSubclassForScreen:visualProviderInfo:]): _Pad on Home-button iPads, _RoundedPad on Face ID iPads
// (or their _ForcedCellular / _ForcedNoCell subclasses), _ExternalPad -- a _Pad subclass -- on a TV. iPadOS 17 moved SpringBoard's bars to
// SystemStatusUI, whose STUIStatusBarVisualProvider_* classes have the same shape (17's headers; UIKit's stay, for apps). The provider gives:
//  - +height: every bar's height (+[_UIStatusBar intrinsicContentSizeForTargetScreen:...], read on 15.6.1) and, through SpringBoard's own bar, the
//    height SpringBoard writes into every app's scene (-[SBDeviceApplicationSceneHandle _defaultStatusBarHeights]) -- where an app takes its status
//    bar's height and its top safe area from, so a full-screen app's content starts under the taller bar with no code in the app;
//  - +baselineOffset (where the text sits), -normalFont / -clockFont (12 pt Medium), -styleAttributesForStyle: (the icons' scale).
// At Medium and Large these are the size's (MenuBarSize.h), a TV's provider (_ExternalPad) included since 1.8.4.3 (item 10a: the TV's bar follows
// Menu Bar Size, its text, icons and height with our items, so it lines up). Nothing is hooked at Small. A family is hooked only when every method is there, its own, with the types read (15.6.1's UIKit, 17's
// headers); the size is in force only when the family of SpringBoard's own bars went on (DMSBUseSTUI), else everything stays Small, ours included.
static __thread int gDMBarFontDepth = 0;   // (a font asked for inside another font hook -- -clockFont made from -normalFont -- is left to the outer one)
// 1.8.7 (per display): the size a provider's bar takes (MenuBarSize.h MSBDMenuBarSizeOfProvider): a TV's provider -- _ExternalPad of either family, a
// _Pad subclass (S6, 18.5: STUIStatusBarVisualProvider_ExternalPad; 15 / 16: UIKit's _UIStatusBarVisualProvider_ExternalPad) -- the TV's own size,
// held from its connect (DMTVBarSizeNow); every other provider the iPad's; nothing hooked, Small. So the iPad at Small with the hooks in (for a TV of its
// own size) gets iOS's own numbers.
static Class gDMBarExternalPad[2];   // (each hooked family's TV provider, DMBarSizeInstall)
static int DMBarSizeOfClass(Class c) {
    if (!c || !gDMBarHooksIn) return MSBDMenuBarSmall;
    BOOL ext = MSBDMenuBarAskIsExternal((gDMBarExternalPad[0] && [c isSubclassOfClass:gDMBarExternalPad[0]]) || (gDMBarExternalPad[1] && [c isSubclassOfClass:gDMBarExternalPad[1]]), gDMBarAskExternal > 0);
    return MSBDMenuBarSizeOfProvider(1, ext, gDMBarSize, ext ? DMTVBarSizeNow() : gDMBarSize);
}
static BOOL DMBarSizeClass(Class c) {   // a provider whose bar takes a size above Small: the iPad's by the iPad's size, a TV's by the TV's (1.8.4.3 item 10a; 1.8.7)
    return DMBarSizeOfClass(c) != MSBDMenuBarSmall;
}
static BOOL DMBarSizeFontWanted(id provider) { return !gDMBarFontDepth && DMBarSizeClass(object_getClass(provider)); }
// A provider's +height: its bar's size's, except while SpringBoard works out the settings of a scene that is not under the bar (a window:
// DMBarSizeSceneIsWindow below), which keeps iOS's own.
static double DMBarSizeHeightFor(Class c, double stock) { return DMBarSizeClass(c) && !gDMBarStockDepth ? MSBDMenuBarSizeHeight(DMBarSizeOfClass(c), stock) : stock; }
// iOS's bar text at its bar's size's scale (the font itself kept: its weight, its digits). Never twice: a font at the size's text already (13.5 / 15 pt;
// iOS's own is 12) is one made from the hooked -normalFont and kept by iOS -- a -clockFont built from it once, say -- and goes back as it is.
static id DMBarSizeFont(id provider, id f) {
    if (![f isKindOfClass:[UIFont class]]) return f;
    CGFloat pt = ((UIFont *)f).pointSize, k = MSBDMenuBarSizeScale(DMBarSizeOfClass(object_getClass(provider)));
    if (pt >= kMSBDMenuBarStockText * k - 0.01) return f;
    return [(UIFont *)f fontWithSize:pt * k];
}
static const void *kBarSizeScaledKey = &kBarSizeScaledKey;
static id DMBarSizeAttributes(id provider, id attrs) {   // iOS's icons at the size's scale: the style attributes' -iconScale (type-checked), each object once
    if (!attrs || !DMBarSizeClass(object_getClass(provider)) || objc_getAssociatedObject(attrs, kBarSizeScaledKey)) return attrs;
    SEL gs = NSSelectorFromString(@"iconScale"), ss = NSSelectorFromString(@"setIconScale:");
    Method g = class_getInstanceMethod(object_getClass(attrs), gs), s = class_getInstanceMethod(object_getClass(attrs), ss);
    if (!g || !s || strcmp(method_getTypeEncoding(g) ?: "", "d16@0:8") || strcmp(method_getTypeEncoding(s) ?: "", "v24@0:8d16")) {
        static BOOL told = NO;
        if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[barsize] %@ has no icon scale as read (%s / %s): iOS's icons keep their size", NSStringFromClass(object_getClass(attrs)), g ? method_getTypeEncoding(g) : "-", s ? method_getTypeEncoding(s) : "-"]); }
        return attrs;
    }
    double v = ((double (*)(id, SEL))objc_msgSend)(attrs, gs);
    if (!(v > 0.0) || !isfinite(v)) return attrs;
    ((void (*)(id, SEL, double))objc_msgSend)(attrs, ss, v * MSBDMenuBarSizeScale(DMBarSizeOfClass(object_getClass(provider))));
    objc_setAssociatedObject(attrs, kBarSizeScaledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return attrs;
}
%group MenuBarSizeUIKit
%hook _UIStatusBarVisualProvider_Pad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
- (id)normalFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
- (id)styleAttributesForStyle:(long long)style {
    id a = %orig;
    return DMBarSizeAttributes(self, a);
}
%end
%hook _UIStatusBarVisualProvider_RoundedPad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
%end
%end
%group MenuBarSizeUIKitClock
%hook _UIStatusBarVisualProvider_Pad
- (id)clockFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
%end
%end
%group MenuBarSizeSTUI
%hook STUIStatusBarVisualProvider_Pad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
- (id)normalFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
- (id)styleAttributesForStyle:(long long)style {
    id a = %orig;
    return DMBarSizeAttributes(self, a);
}
%end
%hook STUIStatusBarVisualProvider_RoundedPad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
%end
%end
%group MenuBarSizeSTUIClock
%hook STUIStatusBarVisualProvider_Pad
- (id)clockFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
%end
%end
// iOS's battery at the size (1.7.3 item 14). iOS's other icons in the bar are images it draws at the style attributes' icon scale (DMBarSizeAttributes),
// but the battery is measured from a fixed size category: the iPad's provider asks for icon size 14 (-styleAttributesForStyle:, the same on 15.6.1,
// 16.7.7, 17.5.1 and 18.5; 15 with its own 1.16 icon scale for Apple's expanded bar), the battery's -applyStyleAttributes: takes that (and isRounded,
// 16+), never the icon scale, and a bar's battery (internal size category 0) works every measure out from it: _UIBatteryView's
// -_batterySizeForTraitCollection:, -_pinSizeForTraitCollection:, -_lineWidthAndInterspaceForTraitCollection:, -_outsideCornerRadiusForTraitCollection:
// and -_insideCornerRadiusForTraitCollection: ask its class's +_batterySizeForIconSize: & co., and its charging bolt is a fixed path scaled by
// -_batteryBoltScaleFactorMultiplier (the category's height over category 1's). So at Medium and Large the battery stayed 24 x 12 pt (26.5 with its pin)
// while the bar, its text, the percentage and the other icons grew (R1 on 18.5, R2 on 16.7.7 and 17.5.1; 15.6.1 takes the same path, its methods of the
// same types). The bar's battery item makes two: the battery (_UIBatteryView, 17+ STUIStatusBarBatteryView: shape layers) and a static one
// (_UIStaticBatteryView, 17+ STUIStatusBarStaticBatteryView: the same measures drawn into images) -- 18.5's iPad bar shows the static one (A12Z,
// battinfo). Everything else of either comes from those six (read on 16.7.7, 17.5.1 and 18.5): its intrinsic size (by which the bar places and centres
// it, as now), its body rect and outline, the pin, the fill, the bolt's size and place (the body's centre). Both batteries of a battery item whose bar
// takes the size (DMBarSizeSizedProvider) are marked with the size's scale, and those six are x that scale for them: 30 x 15 pt (33.125 with its pin), a
// 1.25 pt outline at Large; 27 x 13.5, 1.125 at Medium (MenuBarSize.h MSBDMenuBarBatteryScale). The percentage beside it is another view, a label in
// the bar's font, already at the size: left alone. Any other battery (a TV's bar, BigSurCenter's) is not marked and stays as it is. Small: nothing
// hooked.
@class _UIBatteryView, _UIStatusBarBatteryItem;
static Class gDMBarSizedPad[2];   // (the providers' Pad class of each family that took the size, UIKit's and SystemStatusUI's: DMBarSizeInit)
static BOOL DMBarSizeSizedProvider(Class c) {   // a provider whose bar took a size: one of those families (RoundedPad, the forced ones and a TV's _ExternalPad are subclasses; each at its own bar's size, 1.8.7)
    if (!DMBarSizeClass(c)) return NO;
    return (gDMBarSizedPad[0] && [c isSubclassOfClass:gDMBarSizedPad[0]]) || (gDMBarSizedPad[1] && [c isSubclassOfClass:gDMBarSizedPad[1]]);
}
static const void *kBarSizeBatteryKey = &kBarSizeBatteryKey;
static double DMBarSizeBatteryScale(id battery) {
    NSNumber *k = objc_getAssociatedObject(battery, kBarSizeBatteryKey);
    return k ? k.doubleValue : 1.0;
}
static id DMBarSizeObjectOf(id o, const char *name) {   // a getter's object, its types read (@16@0:8), else nil
    SEL s = sel_registerName(name);
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
static void DMBarSizeBatteryMade(id item) {   // (after a battery item made a battery: both of its batteries marked when its bar's provider took the size)
    id vp = DMBarSizeObjectOf(DMBarSizeObjectOf(item, "statusBar"), "visualProvider");
    double k = MSBDMenuBarBatteryScale(vp ? DMBarSizeOfClass(object_getClass(vp)) : MSBDMenuBarSmall, vp && DMBarSizeSizedProvider(object_getClass(vp)));
    const char *const names[2] = { "_batteryView", "_staticBatteryView" };   // (the ivars, not the getters: they make one when it is nil)
    for (int i = 0; i < 2; i++) {
        Ivar iv = class_getInstanceVariable(object_getClass(item), names[i]);
        id battery = iv && (ivar_getTypeEncoding(iv) ?: "")[0] == '@' ? object_getIvar(item, iv) : nil;
        if (battery && k != 1.0) objc_setAssociatedObject(battery, kBarSizeBatteryKey, @(k), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    static NSMutableSet *told;   // (each kind of bar once)
    NSString *kind = vp ? NSStringFromClass(object_getClass(vp)) : @"no provider";
    if (!told) told = [NSMutableSet set];
    if ([told containsObject:kind]) return;
    [told addObject:kind];
    DMLog([NSString stringWithFormat:@"[barsize] iOS's battery made for a bar of %@: %@", kind, k != 1.0 ? [NSString stringWithFormat:@"x %.3f", k] : @"as it is"]);
}
%group MenuBarSizeBattery
%hook _UIBatteryView
- (CGSize)_batterySizeForTraitCollection:(id)traits {
    CGSize s = %orig;
    double k = DMBarSizeBatteryScale(self);
    return CGSizeMake(s.width * k, s.height * k);
}
- (CGSize)_pinSizeForTraitCollection:(id)traits {
    CGSize s = %orig;
    double k = DMBarSizeBatteryScale(self);
    return CGSizeMake(s.width * k, s.height * k);
}
- (double)_lineWidthAndInterspaceForTraitCollection:(id)traits {
    double w = %orig;
    return w * DMBarSizeBatteryScale(self);
}
- (double)_outsideCornerRadiusForTraitCollection:(id)traits {
    double r = %orig;
    return r * DMBarSizeBatteryScale(self);
}
- (double)_insideCornerRadiusForTraitCollection:(id)traits {
    double r = %orig;
    return r * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryBolt   // (the bar battery's own class: 15 / 16 _UIBatteryView, 17+ STUIStatusBarBatteryView, which has its own)
%hook _UIBatteryView
- (double)_batteryBoltScaleFactorMultiplier {
    double m = %orig;
    return m * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryStaticBolt   // (17+: STUIStatusBarStaticBatteryView has its own too; 15 / 16's static battery takes _UIBatteryView's)
%hook _UIBatteryView
- (double)_batteryBoltScaleFactorMultiplier {
    double m = %orig;
    return m * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryItem   // (the bar's battery item: 15 / 16 UIKit's _UIStatusBarBatteryItem, 17+ SystemStatusUI's STUIStatusBarBatteryItem)
%hook _UIStatusBarBatteryItem
- (void)_create_batteryView {
    %orig;
    DMBarSizeBatteryMade(self);
}
- (void)_create_staticBatteryView {
    %orig;
    DMBarSizeBatteryMade(self);
}
%end
%end
#if MSBD_BATT_CHARGE
// The battery's -setChargingState: (BatteryMenu.h, the plug during a hold): a battery we keep at state 0 takes iOS's state as its own and stays at 0.
// Hooked on _UIBatteryView and on each of its subclasses that has its own (17+ STUIStatusBarBatteryView and its static one may), the first time a
// hold is seen; each one's original kept apart.
#define DM_BATT_HOLD_CLASSES 4
static void (*o_BattHoldSet[DM_BATT_HOLD_CLASSES])(id, SEL, long long);
#define DM_BATT_HOLD_IMP(i) static void DMBattHoldSet##i(id self, SEL _cmd, long long state) { DMBattHoldTakes(self, &state); o_BattHoldSet[i](self, _cmd, state); }
DM_BATT_HOLD_IMP(0) DM_BATT_HOLD_IMP(1) DM_BATT_HOLD_IMP(2) DM_BATT_HOLD_IMP(3)
static void DMBattHoldHookInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    static const char *const names[DM_BATT_HOLD_CLASSES] = { "_UIBatteryView", "_UIStaticBatteryView", "STUIStatusBarBatteryView", "STUIStatusBarStaticBatteryView" };
    IMP imps[DM_BATT_HOLD_CLASSES] = { (IMP)DMBattHoldSet0, (IMP)DMBattHoldSet1, (IMP)DMBattHoldSet2, (IMP)DMBattHoldSet3 };
    SEL sel = NSSelectorFromString(@"setChargingState:");
    NSMutableArray *hooked = [NSMutableArray array];
    for (int i = 0; i < DM_BATT_HOLD_CLASSES; i++) {
        Class c = objc_getClass(names[i]);
        Method m = c ? class_getInstanceMethod(c, sel) : NULL;
        if (!m) continue;
        Class sup = class_getSuperclass(c);
        Method sm = sup ? class_getInstanceMethod(sup, sel) : NULL;
        if (sm && method_getImplementation(sm) == method_getImplementation(m)) continue;   // (inherited: the superclass's hook covers it)
        if (strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8q16")) { DMLog([NSString stringWithFormat:@"[battplug] %s -setChargingState: is %s, not as read: not hooked", names[i], method_getTypeEncoding(m) ?: "?"]); continue; }
        MSHookMessageEx(c, sel, imps[i], (IMP *)&o_BattHoldSet[i]);
        [hooked addObject:@(names[i])];
    }
    DMLog([NSString stringWithFormat:@"[battplug] the battery's charging state kept during a hold: %@", hooked.count ? [hooked componentsJoinedByString:@", "] : @"nothing hooked"]);
}
#endif
// The battery's hooks, all or none (a battery with some of its measures scaled would be drawn wrong), on the family of SpringBoard's own bars.
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeBatteryInit(BOOL stui) {
    Class view = objc_getClass("_UIBatteryView"), bolt = stui ? objc_getClass("STUIStatusBarBatteryView") : view, item = objc_getClass(stui ? "STUIStatusBarBatteryItem" : "_UIStatusBarBatteryItem");
    Class still = objc_getClass(stui ? "STUIStatusBarStaticBatteryView" : "_UIStaticBatteryView");   // (the static battery)
    const char *size = "{CGSize=dd}24@0:8@16", *measure = "d24@0:8@16";
    Ivar bv = item ? class_getInstanceVariable(item, "_batteryView") : NULL, sv = item ? class_getInstanceVariable(item, "_staticBatteryView") : NULL;
    BOOL stillBolt = DMBarSizeOwns(still, NO, "_batteryBoltScaleFactorMultiplier", "d16@0:8");   // (its own on 17+; on 15 / 16 _UIBatteryView's, hooked as the bolt's)
    BOOL all = view && bolt && item && still && [bolt isSubclassOfClass:view] && [still isSubclassOfClass:view] && (stillBolt || [still isSubclassOfClass:bolt])
        && DMBarSizeOwns(view, NO, "_batterySizeForTraitCollection:", size) && DMBarSizeOwns(view, NO, "_pinSizeForTraitCollection:", size)
        && DMBarSizeOwns(view, NO, "_lineWidthAndInterspaceForTraitCollection:", measure) && DMBarSizeOwns(view, NO, "_outsideCornerRadiusForTraitCollection:", measure)
        && DMBarSizeOwns(view, NO, "_insideCornerRadiusForTraitCollection:", measure) && DMBarSizeOwns(bolt, NO, "_batteryBoltScaleFactorMultiplier", "d16@0:8")
        && DMBarSizeOwns(item, NO, "_create_batteryView", "v16@0:8") && DMBarSizeOwns(item, NO, "_create_staticBatteryView", "v16@0:8")
        && bv && (ivar_getTypeEncoding(bv) ?: "")[0] == '@' && sv && (ivar_getTypeEncoding(sv) ?: "")[0] == '@';
    if (!all) {
        DMLog([NSString stringWithFormat:@"[barsize] iOS's battery: %s / %s / %s not as read -- it keeps its size", item ? class_getName(item) : "-", bolt ? class_getName(bolt) : "-", still ? class_getName(still) : "-"]);
        return;
    }
    %init(MenuBarSizeBattery, _UIBatteryView = view);
    %init(MenuBarSizeBatteryBolt, _UIBatteryView = bolt);
    if (stillBolt) %init(MenuBarSizeBatteryStaticBolt, _UIBatteryView = still);
    %init(MenuBarSizeBatteryItem, _UIStatusBarBatteryItem = item);
    DMLog([NSString stringWithFormat:@"[barsize] iOS's battery follows the size: x %.3f (%s's battery and static battery, their bolts' scale from %s and %s)", MSBDMenuBarSizeScale(gDMBarSize),
           class_getName(item), class_getName(bolt), class_getName(stillBolt ? still : bolt)]);
}
// A scene that does not reach the top edge of its screen -- a window (Stage Manager's, another engine's), Slide Over -- is not under the bar: it keeps
// iOS's own status bar height, as at Small. SpringBoard hands every app scene the bar's height at each scene request (-[SBDeviceApplicationSceneHandle
// _modifyApplicationSceneSettings:fromRequestContext:entity:] -> _populateSettingsWithDefaultStatusBarHeight:, read on 15.6.1; the same on 18.5) and
// an app takes its top safe area from it, in a window too: Clock's content sat 13 pt lower inside its Stage Manager window at Large (its settings'
// defaultStatusBarHeight 37; A12Z). So such a scene's settings are worked out with the providers' own +height (gDMBarStockDepth); a scene under the
// bar -- full screen, Split View: the screen's whole height -- takes the size's. Told in the scene's own coordinate space (MenuBarSize.h
// MSBDSceneShortfall): its settings' -bounds, the frame's size turned to its orientation (18.5, landscape: a right-half window, frame {{82.5, 686},
// {880.5, 680}}, is 680 x 880.5 there, on a display 1366 x 1024 in that space: 143.5 pt short of its height). Not the frame's origin: an Aerial window's
// scene on 15 has it on the screen, not in the display's portrait space (M1: App Store's {{406, 249.8}, {512, 788}} was read as on the top edge).
@class SBDeviceApplicationSceneHandle, CSTeachableMomentsContainerView;
// (1: a window, not under the bar; 0: under the bar; -1: not known -- no frame or display yet, not as read. *mainOut: the scene is on the iPad's own
//  display -- 1.8.7: a TV's scene goes by the TV's bar)
static int DMBarSizeSceneWindowStateOn(id settings, int *mainOut) {
    if (mainOut) *mainOut = 1;
    if (!gDMBarHooksIn || !settings) return -1;
    SEL bs = @selector(bounds), os = @selector(interfaceOrientation), ds = NSSelectorFromString(@"displayConfiguration");
    Class sc = object_getClass(settings);
    Method sbm = class_getInstanceMethod(sc, bs), om = class_getInstanceMethod(sc, os), dm = class_getInstanceMethod(sc, ds);
    if (!sbm || !om || !dm || strncmp(method_getTypeEncoding(sbm) ?: "", "{CGRect=", 8) || strcmp(method_getTypeEncoding(om) ?: "", "q16@0:8") || (method_getTypeEncoding(dm) ?: "")[0] != '@') return -1;
    id disp = ((id (*)(id, SEL))objc_msgSend)(settings, ds);
    SEL ms = NSSelectorFromString(@"isMainDisplay");
    Method mm = disp ? class_getInstanceMethod(object_getClass(disp), ms) : NULL, bm = disp ? class_getInstanceMethod(object_getClass(disp), bs) : NULL;
    if (!mm || !bm || strcmp(method_getTypeEncoding(mm) ?: "", "B16@0:8") || strncmp(method_getTypeEncoding(bm) ?: "", "{CGRect=", 8)) return -1;
    // (a TV's scene is told the same way since its bar takes a size too, 1.8.4.3 item 10a: a window there keeps iOS's own height)
    if (mainOut) *mainOut = ((BOOL (*)(id, SEL))objc_msgSend)(disp, ms) ? 1 : 0;
    CGRect own = ((CGRect (*)(id, SEL))objc_msgSend)(settings, bs), b = ((CGRect (*)(id, SEL))objc_msgSend)(disp, bs);
    if (CGRectIsEmpty(own) || CGRectIsEmpty(b)) return -1;   // (no frame yet: as under the bar; the next request decides again)
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    return MSBDSceneIsWindow(MSBDSceneShortfall(own.size.height, b.size.width, b.size.height, o)) ? 1 : 0;
}
static int DMBarSizeSceneWindowState(id settings) { return DMBarSizeSceneWindowStateOn(settings, NULL); }
static BOOL DMBarSizeSceneIsWindow(id settings) { return DMBarSizeSceneWindowState(settings) == 1; }
// A scene that becomes a window after its request, or comes back up under the bar, without a new one: Zetsu brings an app in under the bar and makes
// it a window afterwards, so its windows kept the size's height -- Clock's and Tips's content 17 pt lower inside their windows at Large (iPad 2, 16.7.7,
// R2 device pass; Stage Manager and Aerial ask with the window's frame). When a scene's frame is set its default status bar height follows the same
// rule (DMBarSizeSceneWindowState); only a height SpringBoard gave -- iOS's own or the size's -- is changed (an iPhone app's fixed one is left).
// 1.8.7: by the scene's display -- the iPad's bar (iOS's own height and the iPad's size's), or a TV's (iOS's 24 and the TV's own size's).
static void DMBarSizeSceneFrameSet(id settings) {
    if (!gDMBarHooksIn) return;
    SEL gs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), ss = NSSelectorFromString(@"setDefaultStatusBarHeight:forOrientation:");
    Class sc = object_getClass(settings);
    Method gm = class_getInstanceMethod(sc, gs), sm = class_getInstanceMethod(sc, ss);
    if (!gm || !sm || strcmp(method_getTypeEncoding(gm) ?: "", "d24@0:8q16") || strcmp(method_getTypeEncoding(sm) ?: "", "v32@0:8d16q24")) return;   // (no app scene's)
    int onMain = 1, state = DMBarSizeSceneWindowStateOn(settings, &onMain);
    if (state < 0) return;
    double stock = onMain ? gDMMenuBarStockH : kMSBDMenuBarDefault, sized = onMain ? gDMMenuBarH : DMTVBarHeight();
    if (!(stock > 0) || !(sized > stock + 0.25)) return;   // (that bar at iOS's own height: nothing to change)
    double want = state == 1 ? stock : sized, from = state == 1 ? sized : stock;
    int changed = 0;
    for (long o = 1; o <= 4; o++) {
        double h = ((double (*)(id, SEL, long))objc_msgSend)(settings, gs, o);
        if (fabs(h - from) < 0.25) { ((void (*)(id, SEL, double, long))objc_msgSend)(settings, ss, want, o); changed++; }
    }
#if DEBUG
    if (changed && DMTestFlag("/tmp/macstatusbar-debug")) {
        CGRect f = [settings respondsToSelector:@selector(frame)] ? ((CGRect (*)(id, SEL))objc_msgSend)(settings, @selector(frame)) : CGRectNull;
        CGRect own = ((CGRect (*)(id, SEL))objc_msgSend)(settings, @selector(bounds));   // (DMBarSizeSceneWindowState read it, types checked)
        DMLog([NSString stringWithFormat:@"[barsize] a scene's frame set %@: its status bar height %.1f -> %.1f (%d orientations; frame %@, its own %@, orientation %ld)",
               state == 1 ? @"to a window, not under the bar" : @"under the bar", from, want, changed, NSStringFromCGRect(f), NSStringFromCGSize(own.size),
               ((long (*)(id, SEL))objc_msgSend)(settings, @selector(interfaceOrientation))]);
    }
#else
    (void)changed;   // (only the debug log reads it: release builds treat a variable set but not used as an error)
#endif
}
static void DMBarSizeSceneNote(id handle, id settings, BOOL window) {   // (debug log: a scene's height when it changes, and a frame that changed inside the request)
#if DEBUG
    static const void *kBarSizeSceneKey = &kBarSizeSceneKey;
    double given = -1;
    SEL hs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), os = @selector(interfaceOrientation);
    Method hm = settings ? class_getInstanceMethod(object_getClass(settings), hs) : NULL;
    if (hm && !strcmp(method_getTypeEncoding(hm) ?: "", "d24@0:8q16") && [settings respondsToSelector:os])
        given = ((double (*)(id, SEL, long))objc_msgSend)(settings, hs, ((long (*)(id, SEL))objc_msgSend)(settings, os));
    NSNumber *was = objc_getAssociatedObject(handle, kBarSizeSceneKey);
    BOOL after = DMBarSizeSceneIsWindow(settings);
    if (was && fabs(was.doubleValue - given) < 0.25 && after == window) return;
    objc_setAssociatedObject(handle, kBarSizeSceneKey, @(given), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    id who = [handle respondsToSelector:NSSelectorFromString(@"sceneIdentifier")] ? DMCall(handle, @"sceneIdentifier") : nil;
    DMLog([NSString stringWithFormat:@"[barsize] %@: %@ -- status bar height %.1f%@", who ?: @"a scene", window ? @"a window, not under the bar: iOS's own" : @"under the bar: the size's", given,
           after == window ? @"" : [NSString stringWithFormat:@" (its frame changed inside the request: a window at its start %d, after it %d)", window, after]]);
#endif
}
// 1.8.7 (Menu Bar Size per display, R6): what sizes a TV's bar. With the TV's own size other than the iPad's, its text, items and menus took the TV's but
// its bar stayed the iPad's height (37 pt at the TV's Small: Small text in a Large bar, a 28 pt Apple logo, 1.8.4.3's misalignment; A12Z 18.5, d10-d12).
// Read on d14 (DisplaySpike.h dispbarh_trace): SpringBoard makes each window scene's bar in -[SBWindowSceneStatusBarManager initWithScene:] at the height
// its manager answers, UIKit's -[UIStatusBarManager defaultStatusBarHeight] (its -statusBarHeight and SpringBoard's -statusBarFrame, which the reuse
// pool and layouts ask, come to the same, as does -defaultStatusBarHeightInOrientation:). UIKit works that out with no screen:
// +[STUIStatusBar_Wrapper _heightForStyle:orientation:forStatusBarFrame:inWindow:isAzulBLinked:] -> +[STUIStatusBar intrinsicContentSizeForTargetScreen:
// orientation:onLockScreen:isAzulBLinked:] -> the main screen's provider, +[STUIStatusBarVisualProvider_RoundedPad height] -- the iPad's, at the iPad's
// size -- while the bar's own provider (STUIStatusBarVisualProvider_ExternalPad) gives its text and items. (Which is also why iOS's own TV bar is 24 pt
// at Small though the TV's provider says 20.) None of the frame methods d11 / d12 hooked is where the height comes from. So the manager of a scene on
// another display asks with that display's size (gDMBarAskExternal, DMBarSizeOfClass): iOS's own height at Small, 30 / 37 at Medium / Large, the same
// rule as the iPad's bar. iOS asks when the scene connects, so a TV's size applies at its next connect or a respring (design section 5). With the TV at
// the iPad's size every answer is the one before.
// The same question without a screen is asked by the bar SpringBoard lays over a full-screen app (Stage Manager's full screen, the green button):
// -[SBDeviceApplicationSceneViewController _layoutStatusBar] sizes it with +[UIStatusBar heightForStyle:orientation:] (8.2 on d15: a TV window at full
// screen showed a 24 pt bar under the TV's 37 pt one, the iPad at Small), so a scene view controller on another display lays its bar out the same way.
static BOOL DMBarSizeManagerOnOtherDisplay(id mgr) {   // (a status bar manager of a window scene on another display than the iPad's: main thread, types read)
    if (!gDMBarHooksIn || ![NSThread isMainThread]) return NO;
    id ws = DMBarSizeObjectOf(mgr, "windowScene");
    if (![ws isKindOfClass:[UIWindowScene class]]) return NO;
    UIScreen *s = ((UIWindowScene *)ws).screen, *main = [UIScreen mainScreen];
    return s && main && s != main;
}
static void DMBarSizeManagerTold(double h) {
    static double told = -1;
    if (fabs(told - h) < 0.25) return;
    told = h;
    DMLog([NSString stringWithFormat:@"[barsize] a TV's status bar: %.1f pt tall, asked by its scene's status bar manager at the TV's Menu Bar Size (%@)", h,
           DMTVBarSizeNow() == MSBDMenuBarLarge ? @"Large" : DMTVBarSizeNow() == MSBDMenuBarMedium ? @"Medium" : @"Small"]);
}
%group MenuBarSizeSceneBar
%hook SBDeviceApplicationSceneViewController
- (void)_layoutStatusBar {
    UIView *v = [NSThread isMainThread] ? [(UIViewController *)self viewIfLoaded] : nil;
    BOOL tv = gDMBarHooksIn && DMExternalScreenOf(v) != nil;
    if (tv) gDMBarAskExternal++;
    @try {
        %orig;
    } @finally {
        if (tv) gDMBarAskExternal--;
    }
}
%end
%end
%group MenuBarSizeManager
%hook UIStatusBarManager
- (double)defaultStatusBarHeight {
    if (!DMBarSizeManagerOnOtherDisplay(self)) return %orig;
    double h = 0;
    gDMBarAskExternal++;
    @try {
        h = %orig;
    } @finally {
        gDMBarAskExternal--;
    }
    DMBarSizeManagerTold(h);
    return h;
}
- (double)defaultStatusBarHeightInOrientation:(long long)o {
    if (!DMBarSizeManagerOnOtherDisplay(self)) return %orig;
    double h = 0;
    gDMBarAskExternal++;
    @try {
        h = %orig;
    } @finally {
        gDMBarAskExternal--;
    }
    DMBarSizeManagerTold(h);
    return h;
}
%end
%end
%group MenuBarSizeSceneFrames
%hook FBSMutableSceneSettings
- (void)setFrame:(CGRect)frame {
    %orig;
    DMBarSizeSceneFrameSet(self);
}
%end
%end
// Aerial's windows (15 / 16): Aerial gives a window its frame in its own scene updates, after SpringBoard's request made the scene's settings for the
// full screen with the size's height -- the request's frame is the full screen, so DMBarSizeSceneIsWindow sees no window there, and Settings' content
// sat 13 pt lower inside its Aerial window at Large (M1). So where the window's frame reaches the app (FBScene's -updateSettings:..., after our frame
// veto and the full-frame guard): the window-sized frame of an Aerial window's own scene gets iOS's own status bar height, every orientation. Full
// screen keeps the size's; Zetsu's and MilkyWay4's window scenes are full-screen sized by design and go through as they are.
static id DMBarSizeAerialWindowSettings(id scene, id settings) {
    if (gDMBarSize == MSBDMenuBarSmall || !(gDMMenuBarStockH > 0) || DMActiveEngine() != DMEngineAerial || !settings) return settings;
    SEL fs = @selector(frame), hs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), ss = NSSelectorFromString(@"setDefaultStatusBarHeight:forOrientation:");
    Method fm = class_getInstanceMethod(object_getClass(settings), fs), hm = class_getInstanceMethod(object_getClass(settings), hs);
    if (!fm || !hm || strncmp(method_getTypeEncoding(fm) ?: "", "{CGRect=", 8) || strcmp(method_getTypeEncoding(hm) ?: "", "d24@0:8q16")) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    if (DMSceneFrameIsCanvas(f) || !(f.size.width >= 50.0) || !(f.size.height >= 50.0)) return settings;   // (full screen, or no frame yet)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid isKindOfClass:[NSString class]] || ![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed || !DMSceneIsStageScene(scene, windowed)) return settings;
    BOOL differs = NO;
    for (long o = 1; o <= 4 && !differs; o++) differs = fabs(((double (*)(id, SEL, long))objc_msgSend)(settings, hs, o) - gDMMenuBarStockH) > 0.25;
    if (!differs) return settings;
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    Method sm = copy ? class_getInstanceMethod(object_getClass(copy), ss) : NULL;
    if (!sm || strcmp(method_getTypeEncoding(sm) ?: "", "v32@0:8d16q24")) return settings;
    for (long o = 1; o <= 4; o++) ((void (*)(id, SEL, double, long))objc_msgSend)(copy, ss, gDMMenuBarStockH, o);
    static int told = 0;
    if (told < 8) { told++; DMLog([NSString stringWithFormat:@"[barsize] %@: an Aerial window (frame %@): iOS's own status bar height %.1f", windowed, NSStringFromCGRect(f), gDMMenuBarStockH]); }
    return copy;
}
static int gDMBarSizeFramesHooked = 0;   // (the later frame rule's hook: 0 not yet, 1 on, -1 not as read -- DMBarSizeSceneFramesInit below)
static void DMBarSizeSceneFramesInit(BOOL atRequest);
%group MenuBarSizeScenes
%hook SBDeviceApplicationSceneHandle
- (void)_modifyApplicationSceneSettings:(id)settings fromRequestContext:(id)context entity:(id)entity {
    if (!gDMBarSizeFramesHooked) DMBarSizeSceneFramesInit(YES);   // (a request carries a scene settings object: from now on its -setFrame: is there)
    BOOL window = DMBarSizeSceneIsWindow(settings);
    if (window) gDMBarStockDepth++;
    @try {
        %orig;
    } @finally {
        if (window) gDMBarStockDepth--;
    }
    DMBarSizeSceneNote(self, settings, window);
}
%end
%end
// The Lock Screen's Control Center grabber (18: CSTeachableMomentsContainerView) takes its top from a fixed value per device (UIScreen's reference
// bounds and SBDisplayMetrics in -_layoutControlCenterGrabberAndGlyph -- like Control Center's own top), not from the bar it sits under: at Large it
// stayed at 26, inside the 37 pt bar (A12Z; under the 24 pt bar it is 2 pt below it). Its top goes down by what the size added to the bar (13 pt at
// Large, 6 at Medium) on the iPad's own screen; a top given relative to something else is left as it is.
static double DMBarSizeGrabberShift(UIView *v) {
    if (v.window && v.window.screen != [UIScreen mainScreen]) return 0.0;
    return MSBDMenuBarGrabberShift(gDMBarSize, gDMMenuBarH, gDMMenuBarStockH);
}
%group MenuBarSizeGrabber
%hook CSTeachableMomentsContainerView
- (CGPoint)_grabberCenterForContainerBounds:(CGRect)bounds grabberTop:(double)top grabberTopIsRelative:(BOOL)relative grabberSize:(CGSize)size isSpaceConstrained:(BOOL *)constrained {
    double shift = relative ? 0.0 : DMBarSizeGrabberShift((UIView *)self);
    CGPoint c = %orig(bounds, top + shift, relative, size, constrained);
    static double lastTop = -1, lastShift = -1;
    if (fabs(top - lastTop) > 0.25 || fabs(shift - lastShift) > 0.25) {
        lastTop = top; lastShift = shift;
        DMLog([NSString stringWithFormat:@"[barsize] the Lock Screen's grabber: iOS's top %.1f%@, %.1f pt lower for the bar -> centre %@", top, relative ? @" (relative: left)" : @"", shift, NSStringFromCGPoint(c)]);
    }
    return c;
}
%end
%end
// The Lock Screen's padlock (Face ID iPads: SBUIProudLockIconView, the coversheet's top) has its place from the same fixed per-device top as the
// grabber, made for iOS's own bar: at Large the 37 pt bar covered its shackle (KT 14 Nov, A12Z 18.5, 1.8.7.2). Its picture goes down by what the size
// added to the bar (MSBDMenuBarGrabberShift: 13 pt at Large, 6 at Medium, nothing at Small) on the iPad's own screen -- drawn lower through its
// layer's sublayer transform, so iPadOS's own layout, its Face ID animations (the pearl glyph, the camera-covered glyph, the coaching view, all inside
// it) and its frames stay as iOS made them; set again at each of its layouts, idempotent.
static void DMBarSizeProudLockApply(UIView *v) {
    double shift = (v.window && v.window.screen != [UIScreen mainScreen]) ? 0.0 : MSBDMenuBarGrabberShift(gDMBarSize, gDMMenuBarH, gDMMenuBarStockH);
    CATransform3D want = shift > 0.25 ? CATransform3DMakeTranslation(0, shift, 0) : CATransform3DIdentity;
    if (CATransform3DEqualToTransform(v.layer.sublayerTransform, want)) return;
    v.layer.sublayerTransform = want;
    DMLog([NSString stringWithFormat:@"[barsize] the Lock Screen's padlock: %.1f pt lower for the bar", shift]);
}
%group MenuBarSizeProudLock
%hook SBUIProudLockIconView
- (void)layoutSubviews {
    %orig;
    DMBarSizeProudLockApply((UIView *)self);
}
%end
%end
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeProudLockInit(void) {   // (the padlock's class, SpringBoardUI's: looked for once a second, up to 30 s, as the grabber's; iPadOS 15-18)
    static int tries = 0;
    Class pl = objc_getClass("SBUIProudLockIconView");
    if (pl) {
        if (DMBarSizeOwns(pl, NO, "layoutSubviews", "v16@0:8")) { %init(MenuBarSizeProudLock, SBUIProudLockIconView = pl); DMLog(@"[barsize] the Lock Screen's padlock follows the bar's height"); }
        else DMLog(@"[barsize] the Lock Screen's padlock: no -layoutSubviews of its own here -- left where iOS puts it");
        return;
    }
    if (++tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DMBarSizeProudLockInit(); });
    else DMLog(@"[barsize] the Lock Screen's padlock: no SBUIProudLockIconView here (no Face ID) -- nothing to move");
}
static void DMBarSizeGrabberInit(void) {   // (CoverSheet's class may load after us: looked for once a second, up to 30 s, as LockStatusBar.x does)
    static int tries = 0;
    Class c = objc_getClass("CSTeachableMomentsContainerView");
    if (c) {
        if (DMBarSizeOwns(c, NO, "_grabberCenterForContainerBounds:grabberTop:grabberTopIsRelative:grabberSize:isSpaceConstrained:", "{CGPoint=dd}84@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16d48B56{CGSize=dd}60o^B76")) {
            %init(MenuBarSizeGrabber, CSTeachableMomentsContainerView = c);
            DMLog(@"[barsize] the Lock Screen's Control Center grabber follows the bar's height");
        } else DMLog(@"[barsize] the Lock Screen's Control Center grabber: its layout is not as read -- left where iOS puts it");
        return;
    }
    if (++tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DMBarSizeGrabberInit(); });
    else DMLog(@"[barsize] the Lock Screen's Control Center grabber: no CSTeachableMomentsContainerView here -- left where iOS puts it");
}
// (a scene made a window, or full screen, after its request: DMBarSizeSceneFrameSet. 16: FBSMutableSceneSettings's own -setFrame:, there from the start;
//  17+: FBSSceneSettings's, which FrontBoardServices adds to the class when the first scene settings object is made -- its 24 own methods become 46
//  then, -setFrame: among them (17.5.1 and 18.5, read in a process of our own) --, after SpringBoard's start (~2.5 s in on 17.5.1): not there at %ctor.
//  Every scene request carries such an object, so the request hook (MenuBarSizeScenes) looks again before it runs one, until the setter is hooked: a
//  frame set after a scene's request is caught however long the start took. Looked for at the start and at requests only, never on a timer.)
static BOOL gDMBarSizeScenesOn = NO;   // (MenuBarSizeScenes went on: requests will look for the setter)
static void DMBarSizeSceneFramesInit(BOOL atRequest) {
    if (gDMBarSizeFramesHooked) return;
    const char *t = "v48@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16";
    Class frames = objc_getClass("FBSMutableSceneSettings");
    if (!DMBarSizeOwns(frames, NO, "setFrame:", t)) frames = objc_getClass("FBSSceneSettings");   // (17+: the base class's own setter)
    if (DMBarSizeOwns(frames, NO, "setFrame:", t)) {
        %init(MenuBarSizeSceneFrames, FBSMutableSceneSettings = frames);
        gDMBarSizeFramesHooked = 1;
        DMLog([NSString stringWithFormat:@"[barsize] a scene's frame set later moves it to iOS's own status bar height or the size's too (-[%@ setFrame:], %@)", NSStringFromClass(frames),
               atRequest ? @"at the first scene request" : @"at the start"]);
        return;
    }
    if (!atRequest) {
        DMLog(gDMBarSizeScenesOn ? @"[barsize] a scene's frame set later: -setFrame: not set up yet -- hooked at the first scene request"
                                 : @"[barsize] a scene's frame set later: -setFrame: not set up yet and no scene request hook -- left to the requests");
        return;
    }
    gDMBarSizeFramesHooked = -1;
    DMLog(@"[barsize] a scene's frame set later: no -setFrame: of FBSMutableSceneSettings / FBSSceneSettings as read at the first scene request -- left to the requests");
}
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types) {   // c itself (not a superclass) has the method, with these types
    if (!c) return NO;
    unsigned n = 0; BOOL ok = NO;
    Method *ms = class_copyMethodList(classMethod ? object_getClass((id)c) : c, &n);
    SEL s = sel_registerName(name);
    for (unsigned i = 0; i < n && !ok; i++) if (method_getName(ms[i]) == s) ok = !strcmp(method_getTypeEncoding(ms[i]) ?: "", types);
    free(ms);
    return ok;
}
static int DMBarSizeStored(void) {   // Settings > Status Bar > Menu Bar Size, as stored (MenuBarSize.h: a number; the crash guard's false and anything else, Small)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDMenuBarSizeKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double d = 0.0; int isNumber = 0;
    if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) isNumber = CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d); CFRelease(v); }
    return MSBDMenuBarSizeFrom(isNumber, d);
}
// 1.8.7: is any remembered display's own Menu Bar Size above Small (the displays domain read once; its master switch off: none)?
static BOOL DMBarSizeDisplaysAboveSmall(void) {
    CFStringRef dom = CFSTR(MSBD_DISP_DOMAIN);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (Settings writes it from its own process: the domain as it is now)
    NSDictionary *all = CFBridgingRelease(CFPreferencesCopyMultiple(NULL, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if (![all isKindOfClass:[NSDictionary class]]) return NO;
    id master = all[@MSBD_DISP_MASTER_KEY];
    if ([master isKindOfClass:[NSNumber class]] && ![master boolValue]) return NO;
    for (NSString *flat in all) {
        if (![flat isKindOfClass:[NSString class]] || !MSBDDispFlatIs(flat.UTF8String, "msb", kMSBDMenuBarSizeKey)) continue;
        id v = all[flat];
        BOOL number = [v isKindOfClass:[NSNumber class]] && CFGetTypeID((__bridge CFTypeRef)v) != CFBooleanGetTypeID();   // (a switch's value is no size: the rule refuses it)
        if (MSBDMenuBarSizeFrom(number, number ? [v doubleValue] : 0.0) != MSBDMenuBarSmall) return YES;
    }
    return NO;
}
// 1.8.7: a TV's Menu Bar Size, taken when it connects -- at the first ask after it (its bar is made then) -- and held until it goes
// (MenuBarSize.h MSBDMenuBarTVSizeAtConnect): its own (msb menuBarSize in the displays domain, read as the iPad's stored value is), else the iPad's in
// force. Forgotten on every connect and disconnect (DMBarSizeInstall). No display connected: the iPad's, not taken.
static int gDMTVBarSize = -1;
static NSString *DMTVBarDisplayKey(void) {   // (the connected external display: iPadOS drives one at a time)
    for (UIScreen *s in DMDispScreens()) { NSString *k = DMDispKeyOfScreen(s); if (k) return k; }
    return nil;
}
static int DMTVBarSizeNow(void) {
    if (gDMTVBarSize >= 0) return gDMTVBarSize;
    if (!gDMBarHooksIn) return MSBDMenuBarSmall;   // (nothing hooked: iOS's own bar; a hook-in later takes a connected TV as Small, DMBarSizeInstall)
    if (![NSThread isMainThread]) return gDMBarSize;
    NSString *key = DMTVBarDisplayKey();
    if (!key) return gDMBarSize;
    DMDispReload();   // (the displays domain as it is now: its cache may not be there yet this early after the start)
    // (its own only as the rule takes it: a number 0-2; a switch, a text or a number out of range reads as not set -- the iPad's, logged once by the layer)
    double n = DMDispNumForKey(key, "msb", kMSBDMenuBarSizeKey, -1.0, 0.0, 2.0);
    BOOL hasOwn = n >= 0.0;
    int own = MSBDMenuBarSizeFrom(hasOwn, n);
    gDMTVBarSize = MSBDMenuBarTVSizeAtConnect(1, hasOwn, own, gDMBarSize);
    DM_FEATURE_MARK("menubar-size-tv");
    DMLog([NSString stringWithFormat:@"[barsize] %@: Menu Bar Size %@ (%@), held until it disconnects", key, gDMTVBarSize == MSBDMenuBarLarge ? @"Large" : gDMTVBarSize == MSBDMenuBarMedium ? @"Medium" : @"Small",
           hasOwn ? @"its own" : @"the iPad's"]);
    return gDMTVBarSize;
}
// Before SpringBoard makes its first bar (%ctor): the stored size, and iOS's providers hooked when it or any display's own size is not Small (1.8.7).
// Read once: a change of the iPad's applies after a respring. With nothing hooked, a display's size first set above Small hooks them at that moment
// (its post of the displays domain), for that display's next connect.
static void DMBarSizeInstall(int want, BOOL late);
static void DMBarSizeInit(void) {
    int want = DMBarSizeStored();
    BOOL displays = DMBarSizeDisplaysAboveSmall();
    if (!MSBDMenuBarHooksWanted(want, displays)) {
        DMLog(@"[barsize] Menu Bar Size: Small, no display's own above it (iOS's bar as it is, nothing hooked)");
        static int token;
        notify_register_dispatch(MSBD_DISP_NOTIFY, &token, dispatch_get_main_queue(), ^(int t) {
            if (gDMBarHooksIn || !DMBarSizeDisplaysAboveSmall()) return;
            DMBarSizeInstall(MSBDMenuBarSmall, YES);   // (the iPad's in force stays Small until a respring)
            notify_cancel(t);
        });
        return;
    }
    DMBarSizeInstall(want, NO);
}
static void DMBarSizeInstall(int want, BOOL late) {
    if (gDMBarHooksIn) return;
    NSString *name = want == MSBDMenuBarLarge ? @"Large" : want == MSBDMenuBarMedium ? @"Medium" : @"Small (a display's own above it)";
    if (late && DMTVBarDisplayKey()) gDMTVBarSize = MSBDMenuBarSmall;   // (a TV connected now has a bar made with nothing hooked: Small until it goes)
    gDMBarSize = want;   // (before the hooks go on: they act from their first call)
    gDMBarHooksIn = YES;
    BOOL stui = DMSBUseSTUI(), went[2] = { NO, NO }, clock[2] = { NO, NO };
    const char *const names[2][2] = { { "_UIStatusBarVisualProvider_Pad", "_UIStatusBarVisualProvider_RoundedPad" }, { "STUIStatusBarVisualProvider_Pad", "STUIStatusBarVisualProvider_RoundedPad" } };
    for (int f = 0; f < 2; f++) {
        if (f == 1 && !stui) continue;   // (SystemStatusUI's bars: iPadOS 17+, DMSBUseSTUI)
        Class pad = objc_getClass(names[f][0]), rounded = objc_getClass(names[f][1]);
        BOOL all = pad && rounded && [rounded isSubclassOfClass:pad]
            && DMBarSizeOwns(pad, YES, "height", "d16@0:8") && DMBarSizeOwns(pad, YES, "baselineOffset", "d16@0:8")
            && DMBarSizeOwns(rounded, YES, "height", "d16@0:8") && DMBarSizeOwns(rounded, YES, "baselineOffset", "d16@0:8")
            && DMBarSizeOwns(pad, NO, "normalFont", "@16@0:8") && DMBarSizeOwns(pad, NO, "styleAttributesForStyle:", "@24@0:8q16");
        if (!all) { DMLog([NSString stringWithFormat:@"[barsize] %s / %s are not as read: not hooked", names[f][0], names[f][1]]); continue; }
        if (f == 0) %init(MenuBarSizeUIKit, _UIStatusBarVisualProvider_Pad = pad, _UIStatusBarVisualProvider_RoundedPad = rounded);
        else %init(MenuBarSizeSTUI, STUIStatusBarVisualProvider_Pad = pad, STUIStatusBarVisualProvider_RoundedPad = rounded);
        went[f] = YES;
        gDMBarSizedPad[f] = pad;
        Class ext = objc_getClass(f == 0 ? "_UIStatusBarVisualProvider_ExternalPad" : "STUIStatusBarVisualProvider_ExternalPad");   // (a TV's: S6)
        gDMBarExternalPad[f] = ext && [ext isSubclassOfClass:pad] ? ext : Nil;
        if (DMBarSizeOwns(pad, NO, "clockFont", "@16@0:8")) {   // (the time's own font, where the provider has one: 17's headers; 15.6.1 read only -normalFont)
            if (f == 0) %init(MenuBarSizeUIKitClock, _UIStatusBarVisualProvider_Pad = pad);
            else %init(MenuBarSizeSTUIClock, STUIStatusBarVisualProvider_Pad = pad);
            clock[f] = YES;
        }
    }
    if (!(stui ? went[1] : went[0])) {
        gDMBarSize = MSBDMenuBarSmall;   // (SpringBoard's own bars could not take it: Small, ours included -- anything hooked above stays inert)
        gDMBarHooksIn = NO;
        gDMBarSizedPad[0] = gDMBarSizedPad[1] = Nil;
        gDMBarExternalPad[0] = gDMBarExternalPad[1] = Nil;
        DMLog([NSString stringWithFormat:@"[barsize] Menu Bar Size %@ NOT in force: iOS's %@ providers are not as read -- the bar stays Small", name, stui ? @"SystemStatusUI" : @"UIKit"]);
        return;
    }
    DM_FEATURE_MARK("menubar-size");
    DMLog([NSString stringWithFormat:@"[barsize] Menu Bar Size %@%@: iOS's bar %.0f pt, its text and icons x %.3f, baseline %.0f (UIKit's providers %@%@%@; a TV's provider %@)", name,
           late ? @" (hooked now: a display's own size was set above Small)" : @"", MSBDMenuBarSizeHeight(want, 24.0), MSBDMenuBarSizeScale(want), MSBDMenuBarSizeBaseline(want, 16.0),
           went[0] ? @"hooked" : @"NOT hooked", clock[0] ? @" with the clock font" : @"",
           stui ? [NSString stringWithFormat:@"; SystemStatusUI's %@%@", went[1] ? @"hooked" : @"NOT hooked", clock[1] ? @" with the clock font" : @""] : @"",
           gDMBarExternalPad[stui ? 1 : 0] ? NSStringFromClass(gDMBarExternalPad[stui ? 1 : 0]) : @"NOT found (a TV's bar then takes the iPad's size)"]);
    // (a TV's size is taken anew when a display connects or goes: iOS makes its bar then)
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            if (gDMTVBarSize >= 0) DMLog([NSString stringWithFormat:@"[barsize] %@: a TV's Menu Bar Size taken again at its next bar", note.name]);
            gDMTVBarSize = -1;
        }];
    DMBarSizeBatteryInit(stui);   // (iOS's battery at the size: its measures come from a size category, not the icon scale)
    Class handle = objc_getClass("SBDeviceApplicationSceneHandle");   // (windows keep iOS's own status bar height: DMBarSizeSceneIsWindow)
    if (DMBarSizeOwns(handle, NO, "_modifyApplicationSceneSettings:fromRequestContext:entity:", "v40@0:8@16@24@32")) {
        %init(MenuBarSizeScenes, SBDeviceApplicationSceneHandle = handle);
        gDMBarSizeScenesOn = YES;
        DMLog(@"[barsize] windows' scenes keep iOS's own status bar height; scenes under the bar take the size's");
    } else DMLog(@"[barsize] windows' scenes NOT kept at iOS's own status bar height: -_modifyApplicationSceneSettings:fromRequestContext:entity: is not as read");
    DMBarSizeSceneFramesInit(NO);
    DMBarSizeGrabberInit();
    DMBarSizeProudLockInit();
    Class sbmc = objc_getClass("UIStatusBarManager");   // (a TV's bar at the TV's own size: the height its scene's manager answers, R6)
    if (DMBarSizeOwns(sbmc, NO, "defaultStatusBarHeight", "d16@0:8") && DMBarSizeOwns(sbmc, NO, "defaultStatusBarHeightInOrientation:", "d24@0:8q16")) {
        %init(MenuBarSizeManager, UIStatusBarManager = sbmc);
        DMLog(@"[barsize] a TV's status bar takes the TV's own size (its scene's status bar manager hooked)");
    } else DMLog(@"[barsize] a TV's status bar: UIStatusBarManager's height methods are not as read -- it keeps the iPad's provider's height");
    Class svc = objc_getClass("SBDeviceApplicationSceneViewController");   // (... and the bar over a full-screen app on a TV, R6 8.2)
    if (DMBarSizeOwns(svc, NO, "_layoutStatusBar", "v16@0:8")) {
        %init(MenuBarSizeSceneBar, SBDeviceApplicationSceneViewController = svc);
        DMLog(@"[barsize] the bar over a full-screen app on a TV takes the TV's own size");
    } else DMLog(@"[barsize] the bar over a full-screen app on a TV: -[SBDeviceApplicationSceneViewController _layoutStatusBar] is not as read -- it keeps the iPad's provider's height");
}
// 1.7.2 item 9: windows placed before 1.7.1 on a Home-button iPad kept the 24 pt bar's top and showed a 4 pt band of wallpaper under the 20 pt bar
// until they were moved (17.5, KT's Clock window). They are re-fitted ONCE (common/MenuBarHeight.h MSBDMenuBarRefitTop), each set of windows by the
// engine that brings it back, and the pref windowTopRefit remembers it: bit 1 the saved windows of Aerial / Zetsu / MilkyWay4 (DMRestoreStep), bit 2
// Stage Manager's stages (DMSMRefitOldTopTick). A window moved there by the user afterwards is the user's place. Only once the bar is known and is
// shorter than 24 pt: Face ID iPads never had the band.
static int gDMRefitTopDone = -1;   // (the pref's bits, read once)
static BOOL DMRefitTopWanted(int part) {
    if (!(gDMMenuBarH > 0) || gDMMenuBarH >= kMSBDMenuBarDefault - 0.25) return NO;
    if (gDMRefitTopDone < 0) {
        int done = 0;
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("windowTopRefit"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &done); CFRelease(v); }
        gDMRefitTopDone = done;
    }
    return !(gDMRefitTopDone & part);
}
static void DMRefitTopDone(int part) {
    if (!DMRefitTopWanted(part)) return;
    gDMRefitTopDone |= part;
    int done = gDMRefitTopDone;
    CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &done);
    CFPreferencesSetValue(CFSTR("windowTopRefit"), n, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(n);
    DMLog([NSString stringWithFormat:@"[menubar] windows placed with the 24 pt bar's top: %@ re-fitted (once)", part == 2 ? @"Stage Manager's" : @"the saved windows'"]);
}
#include "../common/BarAutoHide.h"   // (1.8.7 row 14: Automatically Hide and Show the Menu Bar per display, plain C, Mac-tested)
// (tiles and the window clamps of every engine -- our Stage Manager engine's desktop and stage top too, 1.8.8.4: right under the menu bar -- 24 on a
//  24 pt bar --, or the top edge while it hides itself: BarAutoHide.h MSBDBarAHWindowTop)
static CGFloat DMTopLimit(void) { return MSBDBarAHWindowTop(MSBDMenuBarTopLimit(DMMenuBarHeight()), DMAutoHideLayout()); }
static BOOL gSBHidden = NO;                    // the bar is hidden right now (the iPad's: 1.8.7, another display's is gDMTVBarAH)
// 1.8.7 row 14: the connected TV's own auto-hide state (iPadOS drives one external display at a time) -- on while its own setting (the iPad's until changed
// for it) is on and a pointer is attached; its bar copies only; no window moves (Stage Manager's top keeps the bar's room). DMAutoHideTVTick, below.
static MSBDBarAHState gDMTVBarAH;
static NSString *gDMTVBarAHKey;   // (the display that state is for: another display, or none, starts it afresh)
static BOOL gDMTVStripIn = NO;    // (the pointer is on the TV's top-edge strip)
static BOOL DMAutoHidePointerOnTV(void) { return gDMTVStripIn || gDMTVBarAH.pointerIn; }   // (on a TV's bar or strip: the iPad's zone is not read, MSBDBarAHIPadZone)
static void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar);
static BOOL gSBPointerInBar = NO;              // the pointer is over the bar (hover)
static CFTimeInterval gSBLastExit = 0, gSBRevealedAt = 0, gSBTurnAt = -10;
static const void *kSBShiftKey = &kSBShiftKey, *kSBHoverKey = &kSBHoverKey, *kSBShiftTyKey = &kSBShiftTyKey, *kSBShiftFrameKey = &kSBShiftFrameKey;   // (shift: how far we moved it; ty: the transform we left)
// Each status bar copy's UIStatusBar_Modern. Hidden, its CONTENT is moved up with the layer's sublayerTransform: SpringBoard and our own layout keep
// setting the bar views' frames (a view transform was undone at once: seen), but nothing touches a sublayer transform. UIKit's hit-testing ignores it,
// so a hidden bar also stops taking touches (userInteractionEnabled off) -- a tap at the top edge then reaches what is below.
// (1.8.7 row 14: by display -- 0 the iPad's own copies, 1 another display's, 2 all. The iPad's machine moves only the iPad's.)
static NSArray<UIView *> *DMStatusBarsToMoveOn(int which) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIView *fg in gCopies.allObjects) {
        UIView *modern = fg.superview.superview;
        if (!modern || !([NSStringFromClass([modern class]) hasPrefix:@"UIStatusBar"] || (DMSBUseSTUI() && DMSBIs(NSStringFromClass([modern class]), "UIStatusBar_Modern")))) modern = fg.superview;
        if (!modern || !modern.window || [out containsObject:modern]) continue;
        BOOL other = DMExternalScreenOf(modern) != nil;
        if ((which == 0 && other) || (which == 1 && !other)) continue;
        [out addObject:modern];
    }
    return out;
}
static NSArray<UIView *> *DMStatusBarsToMove(void) { return DMStatusBarsToMoveOn(0); }
static void DMStatusBarApplyOffset(UIView *b, CGFloat dy, BOOL animated) {
    CATransform3D want = CATransform3DMakeTranslation(0, dy, 0);
    if (CATransform3DEqualToTransform(b.layer.sublayerTransform, want)) return;
    if (animated) {
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
        a.fromValue = [NSValue valueWithCATransform3D:(b.layer.presentationLayer ?: b.layer).sublayerTransform];
        a.toValue = [NSValue valueWithCATransform3D:want];
        a.duration = 0.25; a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [b.layer addAnimation:a forKey:@"msbAutoHide"];
    }
    [CATransaction begin]; [CATransaction setDisableActions:YES]; b.layer.sublayerTransform = want; [CATransaction commit];
    b.userInteractionEnabled = dy == 0;
}
@interface DMStatusBarHover : NSObject
+ (instancetype)shared;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMStatusBarHover
+ (instancetype)shared { static DMStatusBarHover *h; static dispatch_once_t once; dispatch_once(&once, ^{ h = [DMStatusBarHover new]; }); return h; }
- (void)hover:(UIHoverGestureRecognizer *)g {
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    if (DMExternalScreenOf(g.view)) { DMAutoHideTVPointer(inside, [g locationInView:g.view], g.view.bounds.size); return; }   // (1.8.7 row 14: a TV's copy -- that display's state)
    if (inside != gSBPointerInBar) { gSBPointerInBar = inside; if (!inside) gSBLastExit = CACurrentMediaTime(); }
    DMPtrHoverSeen(g, NO);   // (1.8.7: the iPad's own place, PointerRegion.h -- its region in backboardd's space while another display shares the pointer)
}
@end
// The iPad's top-edge strip (DMAutoHideTouchStrip) while the bar is hidden: a hover on it is the pointer at the iPad's own top edge (1.8.7, PointerRegion.h:
// with another display above, its region is learned from it, and until then it brings the bar itself, as the TV's strip does).
@interface DMPtrStripHover : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMPtrStripHover
- (void)hover:(UIHoverGestureRecognizer *)g { DMPtrHoverSeen(g, NO); }
@end
// A window moved down with the bar keeps our translation only while nobody else moves it. When a drag or resize of it starts (the pointer or a finger
// moves on its title bar or handle -- SpringBoard only ever sees those touches, the app's own content goes to the app), the translation is turned
// into a real position first (same place on screen), so the engine's drag works on a plain frame; that window then stays where it was put.
static const void *kSBBakeKey = &kSBBakeKey;
static void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated);
static void DMAutoHideDropBakeRecognizer(UIView *st) {
    UIGestureRecognizer *r = objc_getAssociatedObject(st, kSBBakeKey);
    if (!r) return;
    objc_setAssociatedObject(st, kSBBakeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_async(dispatch_get_main_queue(), ^{ [r.view removeGestureRecognizer:r]; });   // (not from inside its own touch handling)
}
static void DMAutoHideBake(UIView *st, NSString *why) {
    DMAutoHideDropBakeRecognizer(st);
    CGFloat tshift = DMAutoHideTitleShiftOf(st);
    if (tshift > 0) {   // step 2: the window moves down to its slid title bar (under the finger), which goes back into it
        DMAutoHideSetTitleShift(st, 0, NO);
        [UIView performWithoutAnimation:^{ st.center = CGPointMake(st.center.x, st.center.y + tshift); }];
        NSArray *zs = objc_getAssociatedObject(st, kZetsuBarStartKey);   // (our Zetsu title-bar drag already started: it goes on from the moved window)
        if (zs.count == 2) objc_setAssociatedObject(st, kZetsuBarStartKey, @[[NSValue valueWithCGRect:CGRectOffset([zs[0] CGRectValue], 0, tshift)], zs[1]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[autohide] %@: moved down to its title bar (%@)", DMStageBundle(st), why]);
        return;
    }
    CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
    if (shift == 0) return;
    objc_setAssociatedObject(st, kSBShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftTyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftFrameKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (fabs(st.transform.ty) < 0.5) return;   // (already gone: its engine reset the transform)
    [st.layer removeAnimationForKey:@"transform"];
    [UIView performWithoutAnimation:^{
        st.transform = CGAffineTransformTranslate(st.transform, 0, -shift);
        st.center = CGPointMake(st.center.x, st.center.y + shift);
    }];
    DMLog([NSString stringWithFormat:@"[autohide] %@: the status bar's move made its own (%@)", DMStageBundle(st), why]);
}
static void DMAutoHideUnshift(UIView *st) {   // (before something places the window afresh: the translation just goes)
    DMAutoHideDropBakeRecognizer(st);
    CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
    if (shift == 0) return;
    objc_setAssociatedObject(st, kSBShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftTyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftFrameKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (fabs(st.transform.ty - shift) > 0.5 && fabs(st.transform.ty) < 0.5) return;   // (already gone: the engine reset it)
    [UIView performWithoutAnimation:^{ st.transform = CGAffineTransformTranslate(st.transform, 0, -shift); }];
}
@interface DMShiftBakeRecognizer : UIGestureRecognizer <UIGestureRecognizerDelegate>
@property (nonatomic) CGPoint start;
@end
@implementation DMShiftBakeRecognizer
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.start = [touches.anyObject locationInView:nil]; }
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint p = [touches.anyObject locationInView:nil];
    if (hypot(p.x - self.start.x, p.y - self.start.y) < 2.0) return;
    if (self.view) DMAutoHideBake(self.view, @"a drag or resize started");
    self.state = UIGestureRecognizerStateFailed;
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.state = UIGestureRecognizerStateFailed; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.state = UIGestureRecognizerStateFailed; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
// ---- step 2: only the title bar slides (Aerial 5.0 and 3.0, MilkyWay4 and Zetsu) ----
// With these engines a window at the top stays completely still when the bar shows: only its title bar (traffic lights, drag strip) slides down the
// bar's height with the bar, in lockstep, covering the app's top strip for a moment, and back up when the bar hides. The status bar's window is kept
// above the windows while auto-hide gives them the top edge (DMAutoHideKeepBarAbove), so the bar covers the title bar's old place.
// Aerial 5.0: the title bar is drawn by the window's background view (ours); a copy of its top strip slides with our lights over the app.
// MilkyWay4: its own title bar view slides (its buttons and drag area move with it: touches follow a view's transform).
static const void *kSBTitleShiftKey = &kSBTitleShiftKey, *kSBTitleCoverKey = &kSBTitleCoverKey, *kSBPartFrameKey = &kSBPartFrameKey;
static BOOL DMAutoHideTitleOnly(void) { return DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay || DMActiveEngine() == DMEngineZetsu; }
static CGFloat DMAutoHideTitleShiftOf(UIView *stage) { return stage ? [objc_getAssociatedObject(stage, kSBTitleShiftKey) doubleValue] : 0.0; }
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
static void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated) {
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
static BOOL DMEdgeStripAtScreenPoint(CGPoint p) {   // (a point in the strip now: its touches are the top edge's pulls, 1.7.4 item 17)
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
static void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar) {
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
static void DMAutoHideBeforeRetile(void) { for (UIView *st in DMAerialStages()) DMAutoHideUnshift(st); }
static void DMAutoHideAfterRetile(void) {
    if (!gSBHidden && DMAutoHideLayout()) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!gSBHidden && DMAutoHideLayout()) DMStatusBarMoveWindows(YES, DMStatusBarHeightForMove(), YES);
    });
}
static CGFloat DMAutoHideShiftOf(UIView *stage) { return stage ? [objc_getAssociatedObject(stage, kSBShiftKey) doubleValue] : 0.0; }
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
static void DMAutoHidePollPointer(void) {
    if (gSBFakePointer.y >= 0) { CGFloat y = gSBFakePointer.y; DMAutoHideSetZone(y <= 6.0 ? 1 : (y <= 26.0 ? 2 : 3)); return; }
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
            DMAutoHideSetZone(y <= 6.0 ? 1 : (y <= 26.0 ? 2 : 3));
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
    DMAutoHideSetZone(y <= 6.0 ? 1 : (y <= 26.0 ? 2 : 3));
}
// Windows at the top that Fit is not tiling: up to the edge when auto-hide gives the 24 pt, back under the bar when it takes them back; a full-height
// one also grows / shrinks by that much (its bottom stays). Checked every second while auto-hide is on (a window restored after a respring, or put back
// by its engine a moment later, is caught too); at most 4 moves per window and mode, so nothing fights the engine forever.
static const void *kSBRetopKey = &kSBRetopKey, *kSBWasTopKey = &kSBWasTopKey;   // (was at the top edge before a turn)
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
static NSMutableDictionary<NSString *, NSNumber *> *gSMRetopTries;   // (window key -> its moves in this mode: at most 4, as kSBRetopKey)
static int gSMRetopPending = -1;   // (a switch not done yet: 1 the bar's room given, 0 taken back -- the tick runs on while one waits)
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
    if (!gSBHidden && !pointerAtBar && (!gOverlay || DMMenuOpenOnTV()) && now - leftAt > 0.7 && now - gSBRevealedAt > 1.0) DMStatusBarSetHidden(YES, @"the pointer left the bar");   // (1.8.7: a menu on a TV holds only the TV's)
}
// The 0.1 s tick only runs while the setting is on (off by default: then nothing of this runs at all). Switched off, it runs on for 1.5 s so the
// bar, the windows and the tiles settle back (DMAutoHideTick's "off" transition), then stops. Checked at start and on every preferences change.
static NSTimer *gAutoHideTimer = nil;
// (1.8.8.4: and on while our Stage Manager engine's windows still wait to go back under the bar -- DMAutoHideSMRetop --, at most 10 s more. Turned on
//  again meanwhile, DMAutoHideRefreshTimer has started a new tick, which takes any waiting switch on: this one stops at once, as before 1.8.8.4 -- left
//  waiting, it ran beside the new one, every tick twice, for up to 10 s and then dropped the new tick's waiting switch, review of 1.8.8.4)
static void DMAutoHideStopTimerLater(NSTimer *t, int waited) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((waited ? 0.5 : 1.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gAutoHideTimer == t) return;   // (it is the running tick: nothing to stop)
        BOOL again = gAutoHideTimer != nil;   // (on again meanwhile: a new tick runs)
        if (!again && gSMRetopPending >= 0 && waited < 20) { DMAutoHideStopTimerLater(t, waited + 1); return; }
        if (!again && gSMRetopPending >= 0) { gSMRetopPending = -1; DMLog(@"[autohide] setting off: Stage Manager's windows still could not be put under the bar after 10 s"); }
        [t invalidate]; DMLog(again ? @"[autohide] setting off: its tick stopped (on again: the new tick goes on)" : @"[autohide] setting off: its tick stopped");
    });
}
static void DMAutoHideRefreshTimer(void) {
    gAutoHideReadAt = -10;   // (read the preference again now)
    BOOL on = DMAutoHidePref() || DMAutoHideTVSetting(DMAutoHideTVScreen());   // (1.8.7 row 14: a TV's own setting runs it too)
    if (on && !gAutoHideTimer) {
        gAutoHideTimer = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *timer) { DMAutoHideTick(); }];
        [[NSRunLoop mainRunLoop] addTimer:gAutoHideTimer forMode:NSRunLoopCommonModes];
        DMGateTimer(gAutoHideTimer);
        if (gDMScreenOff) gAutoHideTimer.fireDate = [NSDate distantFuture];
        DMLog(@"[autohide] setting on: its tick started");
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

// ===== end auto-hiding status bar ================================================================================================================

// ===== macOS-style Haptic Touch menus (M1 pipeline task 4, 2026-09-24; theme only) ===============================================================
// SpringBoard's long-press menus (Home Screen and Dock icons, folders, widgets) use UIKit's own context menu views. Made to look like our status bar
// menus / a macOS menu, ADAPTIVE (2026-09-25): compact Mac rows (30 pt, 14 pt text) while a trackpad or mouse is attached; roomier rows for a
// finger otherwise (40 pt, 15 pt text; a keyboard alone counts as finger use). Everything at native resolution: native font sizes and a smaller
// symbol configuration (never a scale transform: that blurred icons and text). The size is decided once per menu, when it first lays out (kept on
// its _UIContextMenuListView), so an open menu never jumps; the next menu after a connect/disconnect uses the new size. Nothing about what the rows
// do changes; only SpringBoard's own menus are touched (Mac Status Bar runs there only).
// Debug: /tmp/msb-fakeptr = act as if a pointer were attached (debug builds only).
typedef struct { CGFloat rowH, title, subtitle, symbol, top, bottom, leading, iconX; } DMCtxMetrics;
static const DMCtxMetrics kCtxCompact = { 30.0, 14.0, 11.0, 13.0, 20.0, -9.5, 12.0, -22.0 };
static const DMCtxMetrics kCtxFinger  = { 40.0, 15.0, 12.0, 15.0, 25.5, -14.5, 14.0, -25.0 };
static const CGFloat kCtxMaxRowH = 40.0;   // (the taller of the two: rows at or under it may be ours)
static const void *kCtxCompactKey = &kCtxCompactKey;
static const void *kCtxLeadKey = &kCtxLeadKey;   // (on a row's title-stack leading constraint: @[UIKit's own constant, the one set here])
static const CGFloat kCtxSignedLead = 20.0;      // (UIKit's title inset past this leaves room for a sign before the title; a plain row's is under it)
// Settings > Status Bar > App Menus > Haptic Touch Menus: Mac (the default) or Stock (iPadOS's own menus, 28 Sep). Read at most every 2 s, so a
// change applies to the next menu. (debug: /tmp/msb-ctx-stock = the stock look, to compare)
static BOOL DMContextMenuTheme(void) {
    static BOOL on = YES; static CFTimeInterval readAt = -10;
    if (CACurrentMediaTime() - readAt > 2.0) {
        readAt = CACurrentMediaTime(); on = YES;
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("contextMenuStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFStringGetTypeID()) on = CFStringCompare((CFStringRef)v, CFSTR("stock"), 0) != kCFCompareEqualTo; CFRelease(v); }
    }
    return on && !DMTestFlag("/tmp/msb-ctx-stock");
}
static BOOL DMCtxPointerNow(void) {
    if (DMTestFlag("/tmp/msb-fakeptr")) return YES;
    id mgr = DMCall([UIApplication sharedApplication], @"mousePointerManager");   // (the same answer as the Pointer row / DMPointerDeviceCheck)
    SEL s = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    if ([mgr respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s);
    return gDMPointerAttached;
}
static DMCtxMetrics DMCtxMetricsFor(UIView *v) {   // the menu's size, decided the first time one of its views asks
    UIView *list = v;
    Class lc = objc_getClass("_UIContextMenuListView");
    while (list && !(lc && [list isKindOfClass:lc])) list = list.superview;
    static __weak UIView *lastList = nil;   // (a row being made for a menu that is up but not yet in it -- a long menu scrolling -- uses that menu's size)
    if (!list && lastList.window) list = lastList;
    NSNumber *n = list ? objc_getAssociatedObject(list, kCtxCompactKey) : nil;
    if (!n) {
        n = @(DMCtxPointerNow());
        if (list) {
            objc_setAssociatedObject(list, kCtxCompactKey, n, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            lastList = list;
            DMLog([NSString stringWithFormat:@"[ctxmenu] a menu opens: %@ rows", n.boolValue ? @"compact (pointer)" : @"finger"]);
        }
    }
    return n.boolValue ? kCtxCompact : kCtxFinger;
}
static const void *kCtxSizedKey = &kCtxSizedKey;
static UIImage *DMCtxSizedPicture(UIImage *img, CGFloat factor) {
    NSArray *cached = objc_getAssociatedObject(img, kCtxSizedKey);
    if (cached.count == 2 && fabs([cached[0] doubleValue] - factor) < 0.001) return cached[1];
    CGFloat sc = img.scale > 0 ? img.scale : 1.0;
    CGSize s = CGSizeMake(round(img.size.width * factor * sc) / sc, round(img.size.height * factor * sc) / sc);
    if (s.width < 1.0 || s.height < 1.0) return img;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = sc; f.opaque = NO;
    UIImage *r = [[[UIGraphicsImageRenderer alloc] initWithSize:s format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextSetInterpolationQuality(ctx.CGContext, kCGInterpolationHigh);
        [img drawInRect:CGRectMake(0, 0, s.width, s.height)];
    }];
    r = r ? [r imageWithRenderingMode:img.renderingMode] : img;
    objc_setAssociatedObject(img, kCtxSizedKey, @[@(factor), r], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return r;
}
static BOOL DMCtxHasSubtitle(UIView *cell) {   // a row showing a subtitle under its title (two labels with text in its stack)
    NSMutableArray *todo = [NSMutableArray arrayWithObject:cell];
    for (NSUInteger i = 0; i < todo.count && i < 12; i++) {
        UIView *v = todo[i];
        if ([v isKindOfClass:[UIStackView class]]) {
            int n = 0;
            for (UIView *l in ((UIStackView *)v).arrangedSubviews) if ([l isKindOfClass:[UILabel class]] && !l.hidden && ((UILabel *)l).text.length) n++;
            return n > 1;
        }
        [todo addObjectsFromArray:v.subviews];
    }
    return NO;
}
%group MacContextMenus
%hook _UIContextMenuCell
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)a {
    UICollectionViewLayoutAttributes *r = %orig;
    if (!DMContextMenuTheme()) return r;
    if (DMCtxHasSubtitle((UIView *)self)) return r;   // (a row with a second line keeps UIKit's height: both lines need it)
    CGFloat h = DMCtxMetricsFor((UIView *)self).rowH;
    CGRect f = r.frame;
    if (f.size.height > h && f.size.height < 90.0) { f.size.height = h; r.frame = f; }
    return r;
}
%end
%hook _UIContextMenuCellContentView
- (void)layoutSubviews {
    UIView *me = (UIView *)self;
    BOOL mine = DMContextMenuTheme() && me.bounds.size.height <= kCtxMaxRowH + 0.5;   // (a row we shortened; others left alone)
    DMCtxMetrics m = mine ? DMCtxMetricsFor(me) : kCtxFinger;
    if (mine && me.bounds.size.height > m.rowH + 0.5) mine = NO;
    if (mine) {
        // the row's own constraints (read on the device): the text's first baseline below the top, its last baseline above the bottom, the
        // leading inset, the symbol centred in from the right -- set for the row height and font above (baseline = middle + half the cap height)
        for (NSLayoutConstraint *k in me.constraints) {
            BOOL stack = [k.firstItem isKindOfClass:[UIStackView class]], image = [k.firstItem isKindOfClass:[UIImageView class]];
            CGFloat want = k.constant;
            if (stack && k.firstAttribute == NSLayoutAttributeFirstBaseline && k.secondAttribute == NSLayoutAttributeTop) want = m.top;
            else if (stack && k.firstAttribute == NSLayoutAttributeLastBaseline && k.secondAttribute == NSLayoutAttributeBottom) want = m.bottom;
            else if (stack && k.firstAttribute == NSLayoutAttributeLeading && k.secondAttribute == NSLayoutAttributeLeading) {
                // (a row with a sign before its title -- iPadOS 15 puts a submenu's chevron there: Share… on a desktop icon -- has a wider inset of
                //  UIKit's, kept: the title went over the sign, 1.3.1 logic test. UIKit's own value is the one it set, unless it is still ours)
                NSArray *rec = objc_getAssociatedObject(k, kCtxLeadKey);
                CGFloat stock = (rec.count == 2 && fabs(k.constant - [rec[1] doubleValue]) < 0.01) ? [rec[0] doubleValue] : k.constant;
                want = stock > kCtxSignedLead ? stock : m.leading;
                if (want == stock && rec.count != 2) DMLog([NSString stringWithFormat:@"[ctxmenu] a row with a sign before its title keeps UIKit's inset (%.1f)", stock]);
                objc_setAssociatedObject(k, kCtxLeadKey, @[@(stock), @(want)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            else if (image && k.firstAttribute == NSLayoutAttributeCenterX && k.secondAttribute == NSLayoutAttributeTrailing) want = m.iconX;
            if (fabs(k.constant - want) > 0.01) k.constant = want;
        }
        for (UIView *v in me.subviews) {
            if ([v isKindOfClass:[UIStackView class]]) {
                BOOL first = YES;
                for (UIView *l in ((UIStackView *)v).arrangedSubviews) if ([l isKindOfClass:[UILabel class]]) {
                    UILabel *lab = (UILabel *)l; CGFloat want = first ? m.title : m.subtitle; first = NO;
                    if (fabs(lab.font.pointSize - want) > 0.1) lab.font = [lab.font fontWithSize:want];
                }
            }
        }
    }
    %orig;
}
// The row's symbol size: UIKit asks this for the configuration it gives the row's symbol image view (a font-sized one); the point size is replaced by
// the menu's own, so the symbol is drawn at that size natively (vector art: sharp at any size). Pictures: -setImage: below.
- (UIImageSymbolConfiguration *)_iconSymbolConfigurationForCurrentTraitsUsingBoldFont:(BOOL)bold {
    UIImageSymbolConfiguration *c = %orig;
    if (!DMContextMenuTheme() || ![c isKindOfClass:[UIImageSymbolConfiguration class]]) return c;
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:DMCtxMetricsFor((UIView *)self).symbol];
    return [c configurationByApplyingConfiguration:size] ?: c;
}
// The row's image as it is handed over. A symbol that brings its own size (it ignores the configuration above) is re-made at the menu's size. A
// picture (a tweak's or an app's PNG icon: Force Quit, Launch Without Tweaks) is redrawn once at the menu's size with high-quality filtering, so
// it is shown pixel for pixel like the symbols (a scaled view would resample it at every frame and look soft).
- (void)setImage:(UIImage *)image {
    if (DMContextMenuTheme() && image) {
        CGFloat pt = DMCtxMetricsFor((UIView *)self).symbol;
        UIImage *sized = nil;
        if (image.isSymbolImage) sized = [image imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt]];
        else if (image.size.width <= 40.0 && image.size.height <= 40.0) sized = DMCtxSizedPicture(image, pt / 17.0);   // (17 pt: the stock symbol size)
        if (sized) image = sized;
    }
    %orig(image);
}
%end
%hook _UIContextMenuListView
- (void)layoutSubviews {
    %orig;
    if (!DMContextMenuTheme()) return;
    for (UIView *v in ((UIView *)self).subviews) {
        if (fabs(v.layer.cornerRadius - 13.0) < 0.6) v.layer.cornerRadius = 10.0;
        for (UIView *c in v.subviews) if (fabs(c.layer.cornerRadius - 13.0) < 0.6) c.layer.cornerRadius = 10.0;
    }
}
%end
%end
// iPadOS 15 names for the two hooks above (checked on the M1, 15.6.1): the symbol configuration is -_symbolConfigurationForCurrentTraitsUsingBoldFont:
// and the row's picture arrives through -setTrailingImage: (the icon sits at the trailing end; there is no -setImage:). Same work, installed only
// where these selectors exist.
static UIImage *DMCtxSizedRowImage(UIView *row, UIImage *image) {
    if (!DMContextMenuTheme() || !image) return image;
    CGFloat pt = DMCtxMetricsFor(row).symbol;
    UIImage *sized = nil;
    if (image.isSymbolImage) sized = [image imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt]];
    else if (image.size.width <= 40.0 && image.size.height <= 40.0) sized = DMCtxSizedPicture(image, pt / 17.0);
    return sized ?: image;
}
%group MacContextMenus15
%hook _UIContextMenuCellContentView
- (UIImageSymbolConfiguration *)_symbolConfigurationForCurrentTraitsUsingBoldFont:(BOOL)bold {
    UIImageSymbolConfiguration *c = %orig;
    if (!DMContextMenuTheme() || ![c isKindOfClass:[UIImageSymbolConfiguration class]]) return c;
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:DMCtxMetricsFor((UIView *)self).symbol];
    return [c configurationByApplyingConfiguration:size] ?: c;
}
- (void)setTrailingImage:(UIImage *)image {
    %orig(DMCtxSizedRowImage((UIView *)self, image));
}
%end
%end
// ---- 1.7.5 item 5: the Mac's arrow on the Dock's menus (common/MenuArrow.h) ------------------------------------------------------------------------
// The menus of ours that open from a point (release-1.7.5.md, "v175 menu arrow + window fixes"): the Dock's apps, folders and App Library icon
// (SpringBoard's own icon menus), Finder and the Trash (Dock.x's icons), and the Downloads stack's panel (dock/Downloads.m). On a Mac each of these
// opens centred over its Dock item with an arrow pointing at it; the menu bar's menus, the desktop's and the Home Screen's icon menus and menus in
// windows have none, and keep UIKit's place here. A Dock menu is UIKit's context menu whose source is in the Dock's window. UIKit's layout arbiter
// (-[_UIContextMenuLayoutArbiter computedLayoutWithInput:], the same on 15.6.1 and 18.5) puts it at the icon's side -- left-aligned with the icon in
// the screen's left half, right-aligned in the right half -- 8 to 20 pt above it. After it, the menu is centred over the icon (pushed in by UIKit's
// own content bounds at the screen's sides), its bottom an arrow above the icon, and UIKit's own pop-up anchor is worked out for that place. The
// arrow is drawn on the menu view in the menu's own material (a copy of its blur), so it moves, pops up and fades with the menu. With Haptic Touch
// Menus: Stock (iPadOS's look) nothing changes. Debug: /tmp/msb-noctxarrow = UIKit's place, no arrow.
#include "../common/MenuArrow.h"
static const void *kCtxArrowRecKey = &kCtxArrowRecKey;     // (on the arbiter's container view: @[dir, offset, width, height] of the menu laid out there)
static const void *kCtxArrowViewKey = &kCtxArrowViewKey;   // (on the menu view: its arrow; on the arrow: YES)
static const CGFloat kCtxMenuCorner = 10.0;                // (the menus' corner with the Mac look: _UIContextMenuListView above)
static BOOL DMCtxEncIs(id obj, SEL sel, const char *enc) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}
static BOOL DMCtxInDockWindow(UIView *v) {
    UIWindow *w = [v isKindOfClass:[UIView class]] ? v.window : nil;
    return w && [NSStringFromClass([w class]) hasPrefix:@"SBFloatingDock"];
}
#define DM_CTX_RECT_GET "{CGRect={CGPoint=dd}{CGSize=dd}}16@0:8"
#define DM_CTX_RECT_SET "v48@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16"
// The arbiter's answer comes in two shapes: frames (15.6.1: -menuFrame / -setMenuFrame:, -previewFrame) or places (18.5: -menu / -setMenu: and
// -preview, each bounds, centre, anchor point, transform and alpha). DMCtxOutputKind tells which, by the methods' exact types; anything else: none.
typedef struct { CGRect bounds; struct { double x, y, z; } center; CGPoint anchorPoint; CGAffineTransform transform; double alpha; } DMCtxPlace;
#define DM_CTX_PLACE_GET "{?={CGRect={CGPoint=dd}{CGSize=dd}}{CAPoint3D=ddd}{CGPoint=dd}{CGAffineTransform=dddddd}d}16@0:8"
#define DM_CTX_PLACE_SET "v144@0:8{?={CGRect={CGPoint=dd}{CGSize=dd}}{CAPoint3D=ddd}{CGPoint=dd}{CGAffineTransform=dddddd}d}16"
enum { DMCtxOutNone = 0, DMCtxOutFrames = 1, DMCtxOutPlaces = 2 };
static int DMCtxOutputKind(id out) {
    if (DMCtxEncIs(out, NSSelectorFromString(@"menuFrame"), DM_CTX_RECT_GET) && DMCtxEncIs(out, NSSelectorFromString(@"setMenuFrame:"), DM_CTX_RECT_SET)) return DMCtxOutFrames;
    if (DMCtxEncIs(out, NSSelectorFromString(@"menu"), DM_CTX_PLACE_GET) && DMCtxEncIs(out, NSSelectorFromString(@"setMenu:"), DM_CTX_PLACE_SET)) return DMCtxOutPlaces;
    return DMCtxOutNone;
}
static DMCtxPlace DMCtxGetPlace(id out, NSString *name) { return ((DMCtxPlace (*)(id, SEL))objc_msgSend)(out, NSSelectorFromString(name)); }
static CGRect DMCtxPlaceFrame(DMCtxPlace p) {   // (where it is drawn: its centre less its anchor's share of its size; a place still being scaled is no frame)
    if (!CGAffineTransformIsIdentity(p.transform)) return CGRectNull;
    CGFloat w = p.bounds.size.width, h = p.bounds.size.height;
    return CGRectMake(p.center.x - p.anchorPoint.x * w, p.center.y - p.anchorPoint.y * h, w, h);
}
// The menu's source in the container's space, when it is in the Dock's window: where its preview is drawn (the lifted icon), else where the view
// it opens from is (a menu without a preview). CGRectNull: not a Dock menu.
static CGRect DMCtxDockSource(UIView *container, id input, CGRect pf) {
    id preview = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![preview isKindOfClass:[UITargetedPreview class]]) return CGRectNull;
    UITargetedPreview *tp = preview;
    if (!DMCtxInDockWindow(tp.view) && !DMCtxInDockWindow(tp.target.container)) return CGRectNull;
    if (!CGRectIsNull(pf) && pf.size.width >= 8.0 && pf.size.height >= 8.0 && CGRectIntersectsRect(pf, container.bounds)) return pf;
    UIView *in = tp.target.container;
    if (!in.window || in.window != container.window) return CGRectNull;
    CGPoint c = [container convertPoint:tp.target.center fromView:in];
    CGSize s = tp.size;
    if (!(s.width >= 8.0) || !(s.height >= 8.0)) return CGRectNull;
    return CGRectMake(c.x - s.width / 2.0, c.y - s.height / 2.0, s.width, s.height);
}
// Where the icon a Dock menu lifts is, in the container's space (CGPointZero with nothing to go by: a side Dock's menu then stays with UIKit's numbers).
static CGPoint DMCtxDockHome(UIView *container, id input) {
    id preview = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![preview isKindOfClass:[UITargetedPreview class]]) return CGPointZero;
    UIView *in = ((UITargetedPreview *)preview).target.container;
    UIScreen *screen = container.window.screen ?: [UIScreen mainScreen];
    if (!in.window) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[ctxarrow] the lifted icon's target %@ is in no window", NSStringFromClass([in class])]);
        return CGPointZero;
    }
    return [container convertPoint:[in convertPoint:((UITargetedPreview *)preview).target.center toCoordinateSpace:screen.coordinateSpace] fromCoordinateSpace:screen.coordinateSpace];   // (through the screen: it may be another window, or the turned Dock)
}
// The menu's own material: the biggest blur view in it (UIKit's list background, 15.6.1 and 18.5), not inside our arrow.
static UIVisualEffectView *DMCtxMenuBackdrop(UIView *menu) {
    UIVisualEffectView *best = nil; CGFloat bestArea = 0;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:menu];
    for (NSUInteger i = 0; i < q.count && i < 80; i++) {
        UIView *v = q[i];
        if (v != menu && objc_getAssociatedObject(v, kCtxArrowViewKey) == (id)kCFBooleanTrue) continue;   // (our arrow)
        if (v != menu && [v isKindOfClass:[UIVisualEffectView class]]) {
            CGFloat a = v.bounds.size.width * v.bounds.size.height;
            if (a > bestArea) { best = (UIVisualEffectView *)v; bestArea = a; }
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return bestArea >= 0.5 * menu.bounds.size.width * menu.bounds.size.height ? best : nil;
}
static void DMCtxPlaceArrow(UIView *menu) {
    NSArray *rec = nil;
    for (UIView *v = menu.superview; v && !rec; v = v.superview) rec = objc_getAssociatedObject(v, kCtxArrowRecKey);
    UIView *arrow = objc_getAssociatedObject(menu, kCtxArrowViewKey);
    CGSize sz = menu.bounds.size;
    BOOL ok = rec.count == 4 && DMContextMenuTheme() && fabs([rec[2] doubleValue] - sz.width) < 0.6 && fabs([rec[3] doubleValue] - sz.height) < 0.6;
    if (!ok) { if (arrow && !arrow.hidden) arrow.hidden = YES; return; }
    int dir = [rec[0] intValue];
    CGFloat off = [rec[1] doubleValue], W = kMSBDArrowWidth, H = kMSBDArrowHeight, o = 0.5;
    UIVisualEffectView *fx = nil;
    if (!arrow) {
        arrow = [[UIView alloc] initWithFrame:CGRectZero];
        arrow.userInteractionEnabled = NO;
        arrow.accessibilityElementsHidden = YES;
        objc_setAssociatedObject(arrow, kCtxArrowViewKey, (id)kCFBooleanTrue, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (marks it: DMCtxMenuBackdrop leaves it out)
        fx = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];   // (until the menu's own is there, below)
        fx.userInteractionEnabled = NO;
        [arrow addSubview:fx];
        objc_setAssociatedObject(menu, kCtxArrowViewKey, arrow, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [menu insertSubview:arrow atIndex:0];   // (under the list: the 0.5 pt that overlaps the menu's edge lies under its own material)
    } else for (UIView *v in arrow.subviews) if ([v isKindOfClass:[UIVisualEffectView class]]) fx = (UIVisualEffectView *)v;
    static char kLookKey;
    BOOL redraw = NO;
    if (!objc_getAssociatedObject(arrow, &kLookKey)) {   // (the menu's own material and shadow: its list -- and its blur -- come after the menu's first layout pass)
        UIVisualEffectView *look = DMCtxMenuBackdrop(menu);
        if (look) {
            objc_setAssociatedObject(arrow, &kLookKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            fx.effect = look.effect;
            id effects = nil; @try { effects = [look valueForKey:@"backgroundEffects"]; } @catch (id e) {}   // (UIKit's own menus set their blur this way)
            if ([effects isKindOfClass:[NSArray class]] && [effects count]) { @try { [fx setValue:effects forKey:@"backgroundEffects"]; } @catch (id e) {} }
            CALayer *shadowFrom = nil;   // (the list's shadow, if UIKit gave it one)
            for (CALayer *l = look.layer; l && l != menu.layer.superlayer; l = l.superlayer) if (l.shadowOpacity > 0.01) { shadowFrom = l; break; }
            if (shadowFrom) {
                arrow.layer.shadowColor = shadowFrom.shadowColor; arrow.layer.shadowOpacity = shadowFrom.shadowOpacity;
                arrow.layer.shadowRadius = shadowFrom.shadowRadius; arrow.layer.shadowOffset = shadowFrom.shadowOffset;
                redraw = YES;   // (drawn again below, with the shadow's path)
            }
            if (DMTestFlag("/tmp/macstatusbar-debug")) {
                NSMutableArray *chain = [NSMutableArray array];
                for (UIView *v = look; v && v != menu; v = v.superview) [chain addObject:[NSString stringWithFormat:@"%@ bg %@ a%.2f r%.1f shadow %.2f", NSStringFromClass([v class]), v.backgroundColor, v.alpha, v.layer.cornerRadius, v.layer.shadowOpacity]];
                DMLog([NSString stringWithFormat:@"[ctxarrow] the arrow takes the menu's material: effect %@, background effects %@, shadow %.2f; %@", look.effect, effects, shadowFrom.shadowOpacity, [chain componentsJoinedByString:@" < "]]);
            }
        }
    }
    BOOL sideways = dir == MSBDArrowRight || dir == MSBDArrowLeft;
    CGFloat asc = MSBDScreenScaleForView(menu);
    CGRect f = sideways ? CGRectMake(dir == MSBDArrowRight ? sz.width - o : -H, MSBDPixelRound(off - W / 2.0, asc), H + o, W) : CGRectMake(MSBDPixelRound(off - W / 2.0, asc), dir == MSBDArrowDown ? sz.height - o : -H, W, H + o);
    NSNumber *was = objc_getAssociatedObject(arrow, &kCtxArrowRecKey);
    if (redraw || arrow.hidden || !CGRectEqualToRect(arrow.frame, f) || was.intValue != dir) {
        arrow.hidden = NO;
        arrow.frame = f;
        fx.frame = arrow.bounds;
        CGPathRef path = MSBDArrowPathCreate(W, H, o, dir, false);
        UIView *mask = fx.maskView ?: [[UIView alloc] init];
        mask.frame = fx.bounds;
        CAShapeLayer *shape = (CAShapeLayer *)mask.layer.sublayers.firstObject;
        if (![shape isKindOfClass:[CAShapeLayer class]]) { shape = [CAShapeLayer layer]; shape.fillColor = [UIColor blackColor].CGColor; [mask.layer addSublayer:shape]; }
        shape.frame = mask.bounds; shape.path = path;
        fx.maskView = mask;   // (a blur view is masked through its mask view, never its layer's mask)
        if (arrow.layer.shadowOpacity > 0.01) arrow.layer.shadowPath = path;
        CGPathRelease(path);
        objc_setAssociatedObject(arrow, &kCtxArrowRecKey, @(dir), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (arrow.superview == menu && menu.subviews.firstObject != arrow) [menu sendSubviewToBack:arrow];
}
// (Settings > Dock > Position: an app icon's lifted picture with the Dock at a side. UIKit measures its size through the turned Dock and comes to a line, 18.5's Right
//  1.5 x 44, 16.7.7 1 x 1: on 16.7.7 nothing lifted. What the input says goes in right: the preview's size at its target's scale, a turn's no matter.)
static void DMCtxSidePreviewSize(id input) {
    SEL pps = NSSelectorFromString(@"preferredPreviewSize"), spps = NSSelectorFromString(@"setPreferredPreviewSize:");
    if (!DMCtxEncIs(input, pps, "{CGSize=dd}16@0:8") || !DMCtxEncIs(input, spps, "v32@0:8{CGSize=dd}16")) return;
    UITargetedPreview *tp = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![tp isKindOfClass:[UITargetedPreview class]] || !DMCtxInDockWindow(tp.target.container) || !DMDockSideNow(tp.target.container.window.bounds.size)) return;
    CGSize pref = ((CGSize (*)(id, SEL))objc_msgSend)(input, pps);
    if (pref.width >= 8.0 && pref.height >= 8.0) return;
    CGFloat scale = hypot(tp.target.transform.a, tp.target.transform.b);
    CGSize want = CGSizeMake(tp.size.width * scale, tp.size.height * scale);
    if (isfinite(want.width) && isfinite(want.height) && want.width >= 8.0 && want.height >= 8.0) ((void (*)(id, SEL, CGSize))objc_msgSend)(input, spps, want);
}
// (Settings > Dock > Position: the item order of a menu beside a side Dock, 1.8.2.2 iPad 2 F1. UIKit orders a menu from the edge of its source it attached the menu to
//  -- -[_UIContextMenuPresentationController _updateActionsViewReversesOrderForAttachment:] with the layout's anchor, 15.6.1 -- and attached it below the Dock's
//  upper icons and above the lower ones, by the room it saw: moved beside the icon, the upper icons' menus read top-down and the lower ones' bottom-up, Force Quit
//  first, the order flipping at the Dock's middle. A Mac's side Dock menus all read top-down: the layout's anchor takes the attachment UIKit gives a menu below its
//  source (MenuArrow.h MSBDCtxAttachmentBelow), the rest of the anchor as UIKit made it. Shape-checked; another shape keeps UIKit's order, said once in a debug build.)
typedef struct { unsigned long long attachment, alignment; double attachmentOffset, alignmentOffset; long long gravity; } DMCtxAnchor;
#define DM_CTX_ANCHOR_GET "{?=QQddq}16@0:8"
#define DM_CTX_ANCHOR_SET "v56@0:8{?=QQddq}16"
static void DMCtxSideOrderTopDown(id out, BOOL uikitAbove, BOOL say) {
    SEL g = NSSelectorFromString(@"anchor"), s = NSSelectorFromString(@"setAnchor:");
    if (!DMCtxEncIs(out, g, DM_CTX_ANCHOR_GET) || !DMCtxEncIs(out, s, DM_CTX_ANCHOR_SET)) {
        static BOOL told = NO;
        if (!told && DMTestFlag("/tmp/macstatusbar-debug")) { told = YES; DMLog([NSString stringWithFormat:@"[ctxarrow] the layout's anchor is not as on 15.6.1 (%@): a side menu keeps UIKit's item order", NSStringFromClass([out class])]); }
        return;
    }
    DMCtxAnchor a = ((DMCtxAnchor (*)(id, SEL))objc_msgSend)(out, g);
    unsigned long long below = MSBDCtxAttachmentBelow(a.attachment, uikitAbove);
    if (say) DMLog([NSString stringWithFormat:@"[ctxarrow] a side menu's anchor: attachment %llu alignment %llu offsets %.1f %.1f gravity %lld, UIKit put it %@ -> attachment %llu (top-down)",
                    a.attachment, a.alignment, a.attachmentOffset, a.alignmentOffset, a.gravity, uikitAbove ? @"above its source" : @"below it", below ?: a.attachment]);
    if (!below || below == a.attachment) return;
    a.attachment = below;
    ((void (*)(id, SEL, DMCtxAnchor))objc_msgSend)(out, s, a);
    DM_FEATURE_MARK("dock-side-menu-top-down");
}
%group DockMenuArrow
%hook _UIContextMenuLayoutArbiter
- (id)computedLayoutWithInput:(id)input {
    DMCtxSidePreviewSize(input);
    id out = %orig;
    UIView *container = DMCall(self, @"containerView");
    if (![container isKindOfClass:[UIView class]]) return out;
    objc_setAssociatedObject(container, kCtxArrowRecKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!DMContextMenuTheme() || DMTestFlag("/tmp/msb-noctxarrow")) return out;
    SEL mf = NSSelectorFromString(@"menuFrame"), smf = NSSelectorFromString(@"setMenuFrame:"), cb = NSSelectorFromString(@"contentBounds");
    int kind = DMCtxOutputKind(out);
    if (kind == DMCtxOutNone) return out;
    CGRect menu = CGRectNull, previewAt = CGRectNull;
    DMCtxPlace place = {0};
    if (kind == DMCtxOutFrames) {
        menu = ((CGRect (*)(id, SEL))objc_msgSend)(out, mf);
        if (DMCtxEncIs(out, NSSelectorFromString(@"previewFrame"), DM_CTX_RECT_GET)) previewAt = ((CGRect (*)(id, SEL))objc_msgSend)(out, NSSelectorFromString(@"previewFrame"));
    } else {
        place = DMCtxGetPlace(out, @"menu");
        menu = DMCtxPlaceFrame(place);
        if (DMCtxEncIs(out, NSSelectorFromString(@"preview"), DM_CTX_PLACE_GET)) previewAt = DMCtxPlaceFrame(DMCtxGetPlace(out, @"preview"));
        if (CGRectIsNull(menu)) return out;
    }
    CGRect src = DMCtxDockSource(container, input, previewAt);
    if (CGRectIsNull(src)) return out;
    BOOL uikitAbove = CGRectGetMidY(menu) <= CGRectGetMidY(src);   // (where UIKit itself put the menu: above its source, or below)
    CGRect bounds = DMCtxEncIs(out, cb, DM_CTX_RECT_GET) ? ((CGRect (*)(id, SEL))objc_msgSend)(out, cb) : CGRectNull;
    if (CGRectIsNull(bounds) || bounds.size.width < 100.0 || bounds.size.height < 100.0) bounds = CGRectInset(container.bounds, 8.0, 8.0);
    CGRect reach = CGRectNull;   // (beside a side Dock: how far the menu may move for its arrow to reach the icon's middle, MSBDArrowSideMenuFrameReaching)
    int dir = MSBDArrowNone;
    BOOL movePreview = NO; CGFloat pdx = 0, pdy = 0;   // (beside a side Dock: the lifted picture's move, written once the menu is known to fit)
    static __weak UIView *loggedFor = nil;
    BOOL say = loggedFor != container && DMTestFlag("/tmp/macstatusbar-debug");
#if DEBUG
    if (say) {
        UITargetedPreview *tp = DMCall(input, @"sourcePreview");
        CGSize pref = CGSizeZero; SEL pps = NSSelectorFromString(@"preferredPreviewSize");
        if ([input respondsToSelector:pps]) pref = ((CGSize (*)(id, SEL))objc_msgSend)(input, pps);
        DMLog([NSString stringWithFormat:@"[ctxarrow] UIKit's lifted picture at %@; preview view %@ bounds %@ size %@, its target's transform %@, preferred size %@, in %@ %@", NSStringFromCGRect(previewAt), NSStringFromClass([tp.view class]), NSStringFromCGRect(tp.view.bounds), NSStringFromCGSize(tp.size), NSStringFromCGAffineTransform(tp.target.transform), NSStringFromCGSize(pref), NSStringFromClass([tp.target.container class]), NSStringFromCGRect(tp.target.container.bounds)]);
    }
#endif
    int dockSide = container.window.screen == [UIScreen mainScreen] ? DMDockSideNow(container.window.bounds.size) : MSBDDockBottom;   // (Settings > Dock > Position: beside the Dock, as a Mac's side Dock)
    if (dockSide) {
        // (from the Dock's inner edge, level with the icon, whatever UIKit measured the lifted icon as; and the lifted picture stays over its icon: UIKit keeps it
        //  20 pt inside the screen, and our own icons' lifted copies then showed the icon itself beside them)
        CGRect desk = [container convertRect:DMUsableArea() fromCoordinateSpace:container.window.screen.coordinateSpace];
        src.origin.x = dockSide == MSBDDockRight ? CGRectGetMaxX(desk) + kMSBDDockSideGap : CGRectGetMinX(desk) - kMSBDDockSideGap - src.size.width;
        // (the room along the side, the same for every Dock menu: from under the menu bar to 8 pt over the screen's bottom, where nothing is below the Dock's last
        //  icon. UIKit's own content bounds are 20 pt narrower for Finder's and the Trash's menus (our icons' view): Finder's menu was held 20 pt under the bar,
        //  its arrow 9 pt below Finder's middle, M1 F4 and iPad 2 F2, 1.8.2.2)
        CGFloat barEnd = CGRectGetMinY(desk) + kMSBDArrowTipGap, bottomEnd = CGRectGetMaxY(container.bounds) - 8.0;
        bounds.origin.y = barEnd; bounds.size.height = bottomEnd - barEnd;
        reach = CGRectMake(bounds.origin.x, barEnd, bounds.size.width, CGRectGetMaxY(container.bounds) - kMSBDDockSideEndMargin - barEnd);
        CGPoint home = DMCtxDockHome(container, input);
        if (home.x > 0.0 && home.y > 0.0 && !CGRectIsNull(previewAt)) {
            // (an icon-sized lifted picture stays on its icon; a wider one -- an app's widget or document preview -- stands beside the Dock as at the bottom, and
            //  the menu beside it: MSBDArrowSidePreviewFrame, M1 F1 / A12Z F1)
            int onIcon = 1;
            CGFloat inner = dockSide == MSBDDockRight ? CGRectGetMinX(src) : CGRectGetMaxX(src);
            CGRect lifted = MSBDArrowSidePreviewFrame(previewAt, home, inner, bounds, CGRectGetWidth(container.bounds), kMSBDArrowHeight, kMSBDArrowTipGap, dockSide == MSBDDockRight, &onIcon);
            if (onIcon) src.origin.y = home.y - src.size.height / 2.0;
            else src = lifted;
            if (!onIcon && say) DMLog([NSString stringWithFormat:@"[ctxarrow] a lifted picture %@ too big for the side Dock's icon: beside the Dock at %@, the menu beside it", NSStringFromCGRect(previewAt), NSStringFromCGRect(lifted)]);
            pdx = CGRectGetMidX(lifted) - CGRectGetMidX(previewAt); pdy = CGRectGetMidY(lifted) - CGRectGetMidY(previewAt);
            movePreview = YES;
        }
    }
    CGRect f = dockSide ? MSBDArrowSideMenuFrameReaching(menu, src, bounds, reach, kMSBDArrowHeight, kMSBDArrowTipGap, kCtxMenuCorner, kMSBDArrowWidth, dockSide == MSBDDockRight, &dir) : MSBDArrowMenuFrame(menu, src, bounds, kMSBDArrowHeight, kMSBDArrowTipGap, &dir);
    if (dir == MSBDArrowNone) {
        // (the picture is not moved either: UIKit's own place for the menu and its picture, laid out together. Moved beside the Dock before the menu was known
        //  to fit next to it, a wide picture kept its new place over UIKit's menu; code review 1.8.2.2, 6)
        if (say) { loggedFor = container; DMLog([NSString stringWithFormat:@"[ctxarrow] a Dock menu %@ over %@ has no room for its arrow (bounds %@): UIKit's place, its picture too", NSStringFromCGRect(menu), NSStringFromCGRect(src), NSStringFromCGRect(bounds)]); }
        return out;
    }
    if (movePreview) {   // (the menu fits beside it: the picture goes where it was worked out for, on its icon or beside the Dock)
        previewAt = CGRectOffset(previewAt, pdx, pdy);
        if (kind == DMCtxOutFrames) { if (DMCtxEncIs(out, NSSelectorFromString(@"setPreviewFrame:"), DM_CTX_RECT_SET)) ((void (*)(id, SEL, CGRect))objc_msgSend)(out, NSSelectorFromString(@"setPreviewFrame:"), previewAt); }
        else if (DMCtxEncIs(out, NSSelectorFromString(@"setPreview:"), DM_CTX_PLACE_SET)) {
            DMCtxPlace pv = DMCtxGetPlace(out, @"preview");
            pv.center.x += pdx; pv.center.y += pdy;
            ((void (*)(id, SEL, DMCtxPlace))objc_msgSend)(out, NSSelectorFromString(@"setPreview:"), pv);
        }
    }
    BOOL sideways = dir == MSBDArrowRight || dir == MSBDArrowLeft;
    if (sideways) DMCtxSideOrderTopDown(out, uikitAbove, say);   // (beside a side Dock every menu reads top-down, as a Mac's: iPad 2 F1, 1.8.2.2)
    CGFloat off = sideways ? MSBDArrowOffsetY(f, CGRectGetMidY(src), kCtxMenuCorner, kMSBDArrowWidth) : MSBDArrowOffset(f, CGRectGetMidX(src), kCtxMenuCorner, kMSBDArrowWidth);
    if (kind == DMCtxOutFrames) {
        ((void (*)(id, SEL, CGRect))objc_msgSend)(out, smf, f);
        SEL anchorFor = NSSelectorFromString(@"_computedMenuAnchorPointForMenuFrame:previewFrame:"), setAnchor = NSSelectorFromString(@"setMenuAnchorPoint:");
        if (DMCtxEncIs(self, anchorFor, "{CGPoint=dd}80@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16{CGRect={CGPoint=dd}{CGSize=dd}}48") && DMCtxEncIs(out, setAnchor, "v32@0:8{CGPoint=dd}16")) {   // (where the menu pops up from, as UIKit works it out for this place)
            CGPoint a = ((CGPoint (*)(id, SEL, CGRect, CGRect))objc_msgSend)(self, anchorFor, f, previewAt);
            if (isfinite(a.x) && isfinite(a.y)) ((void (*)(id, SEL, CGPoint))objc_msgSend)(out, setAnchor, a);
        }
    } else {   // (18.5: the place's centre for this frame, its anchor -- where it pops up from and goes back to -- at the arrow's tip)
        place.bounds.size = f.size;
        place.anchorPoint = sideways ? CGPointMake(dir == MSBDArrowRight ? 1.0 : 0.0, f.size.height > 0 ? off / f.size.height : 0.5) : CGPointMake(f.size.width > 0 ? off / f.size.width : 0.5, dir == MSBDArrowDown ? 1.0 : 0.0);
        place.center.x = f.origin.x + place.anchorPoint.x * f.size.width;
        place.center.y = f.origin.y + place.anchorPoint.y * f.size.height;
        ((void (*)(id, SEL, DMCtxPlace))objc_msgSend)(out, NSSelectorFromString(@"setMenu:"), place);
    }
    objc_setAssociatedObject(container, kCtxArrowRecKey, @[@(dir), @(off), @(f.size.width), @(f.size.height)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DM_FEATURE_MARK("dock-menu-arrow");
    if (say) {
        loggedFor = container;
        DMLog([NSString stringWithFormat:@"[ctxarrow] a Dock menu: UIKit's %@ over its source %@ -> %@ (bounds %@), the arrow %@ %.1f pt from its left edge (the source's middle %.1f)",
               NSStringFromCGRect(menu), NSStringFromCGRect(src), NSStringFromCGRect(f), NSStringFromCGRect(bounds), dir == MSBDArrowDown ? @"down" : dir == MSBDArrowUp ? @"up" : dir == MSBDArrowRight ? @"right (from its top edge)" : @"left (from its top edge)", off, sideways ? CGRectGetMidY(src) : CGRectGetMidX(src)]);
    }
    return out;
}
%end
%hook _UIContextMenuView
- (void)layoutSubviews {
    %orig;
    DMCtxPlaceArrow((UIView *)self);
}
%end
%end
// iPad 2 crash (2026-09-25 00:50, Safe Mode): SIGABRT from an NSException in -[UIPreviewTarget initWithContainer:center:transform:], thrown while a
// Haptic Touch menu was dismissing (-[_UIContextMenuPresentationAnimation _targetedPreviewForDismissalAnimation], Reduce Motion path): the view the
// menu came from had just left its window (a window minimized or resized at that moment -- Zetsu's own long-press menu on a full-screen game's window).
// UIKit requires the preview's container to be in a window and raises otherwise. In SpringBoard such a container is replaced by the window the menu
// is shown in (or the key window), so the menu just fades out at the same spot instead of taking SpringBoard down. A container that is in a window is
// untouched.
static UIView *DMPreviewFallbackContainer(void) {
    UIWindow *best = nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01) continue;
        NSString *cn = NSStringFromClass([w class]);
        if ([cn containsString:@"ContextMenu"]) return w;   // (the menu's own window, if it has one)
        if (!best && ![cn containsString:@"Keyboard"] && w.bounds.size.width > 300.0) best = w;   // (otherwise the backmost full-size one)
    }
    return best ?: DMAllWindows().firstObject;
}
%group PreviewTargetGuard
// Prevention, for a window that is torn down while a menu from it is still up (Zetsu closes its window by replacing the window's root view
// controller at the end of its close animation -- the 00:50 crash stack): the menu is closed first, without animation, while the view it came
// from is still in the window, so UIKit's own teardown finds nothing left to dismiss.
%hook UIWindow
- (void)setRootViewController:(UIViewController *)root {
    UIViewController *old = self.rootViewController;
    if (old && old != root) {
        UIViewController *menu = DMContextMenuVCInWindow(self);
        if (menu && !menu.isBeingDismissed && menu.presentingViewController) {
            DMLog([NSString stringWithFormat:@"[ctxmenu] %@ is replacing its root view controller with a menu up: the menu (%@) is closed first", NSStringFromClass([self class]), NSStringFromClass([menu class])]);
            [menu.presentingViewController dismissViewControllerAnimated:NO completion:nil];
        }
    }
    %orig;
}
%end
%hook UIPreviewTarget
- (instancetype)initWithContainer:(UIView *)container center:(CGPoint)center transform:(CGAffineTransform)transform {
    if (!container || !container.window) {
        UIView *fallback = DMPreviewFallbackContainer();
        static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[ctxmenu] a menu preview's container %@ is not in a window: %@ used instead (UIKit would raise)", container ? NSStringFromClass([container class]) : @"(nil)", fallback ? NSStringFromClass([fallback class]) : @"(none)"]);
        if (fallback) return %orig(fallback, center, transform);
    }
    return %orig;
}
- (instancetype)initWithContainer:(UIView *)container center:(CGPoint)center {
    if (!container || !container.window) {
        UIView *fallback = DMPreviewFallbackContainer();
        static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[ctxmenu] a menu preview's container %@ is not in a window: %@ used instead (UIKit would raise)", container ? NSStringFromClass([container class]) : @"(nil)", fallback ? NSStringFromClass([fallback class]) : @"(none)"]);
        if (fallback) return %orig(fallback, center);
    }
    return %orig;
}
%end
%end

// ===== our status bar over an app that hides the status bar (a game) while a window is in front of it ===========================================
// Requested (2026-09-25): a full-screen game hides the status bar; with a window brought over it there was no menu bar and no traffic lights for
// that window. While a window is in front of such an app, SpringBoard is told the app's status bar is NOT hidden, so it draws its status bar (ours) over
// the app again; when the app takes the focus back (a tap on it), no window is in front any more, or the app leaves, it is hidden again. Only
// SpringBoard's answer changes (-[SBDeviceApplicationSceneStatusBarStateProvider_Base statusBarHidden]); nothing is sent to the app, so its own layout
// (its scene settings) does not change. Off switch: /tmp/msb-nogamebar.
static NSHashTable *gHiddenBarProviders = nil;    // SpringBoard's status bar state providers that answered "hidden" (weak)
static BOOL DMBarProviderIsFor(id p, NSString *bundle) {
    if (!bundle.length || ![p respondsToSelector:NSSelectorFromString(@"statusBarSceneIdentifier")]) return NO;
    id sid = DMCall(p, @"statusBarSceneIdentifier");
    if (![sid isKindOfClass:[NSString class]]) return NO;
    return [sid containsString:[NSString stringWithFormat:@":%@-", bundle]] || [sid hasSuffix:bundle];   // ("sceneID:<bundle>-default")
}
static BOOL DMBarHiddenAnswer(id provider, BOOL hidden) {
    if (hidden || [gHiddenBarProviders containsObject:provider]) DMBarNoteOrigHidden(provider, hidden);   // (the app's own answer, for BarReveal.h)
    if (!hidden) return NO;
    if (!gHiddenBarProviders) gHiddenBarProviders = [NSHashTable weakObjectsHashTable];
    [gHiddenBarProviders addObject:provider];
    if (gBarOverHidingApp && DMBarProviderIsFor(provider, gBarOverHidingApp)) return NO;
    return YES;
}
static void DMBarHiddenChanged(NSString *bundle) {   // tells SpringBoard's observers (the app's scene view) to read the answer again
    SEL s = NSSelectorFromString(@"sceneWithIdentifier:didChangeStatusBarHiddenTo:withAnimation:");
    SEL en = NSSelectorFromString(@"enumerateObserversWithBlock:");
    NSUInteger told = 0;
    for (id p in gHiddenBarProviders.allObjects) {
        if (!DMBarProviderIsFor(p, bundle) || ![p respondsToSelector:en]) continue;
        id sid = DMCall(p, @"statusBarSceneIdentifier");
        BOOL hidden = ((BOOL (*)(id, SEL))objc_msgSend)(p, @selector(statusBarHidden));
        NSMutableArray *observers = [NSMutableArray array];
        void (^collect)(id) = ^(id o) { if (o && ![observers containsObject:o]) [observers addObject:o]; };
        ((void (*)(id, SEL, id))objc_msgSend)(p, en, collect);
        id all = [p respondsToSelector:NSSelectorFromString(@"_allObservers")] ? DMCall(p, @"_allObservers") : nil;   // (iOS 15: the block above found none)
        if ([all respondsToSelector:@selector(allObjects)]) for (id o in [all allObjects]) collect(o);
        else if ([all isKindOfClass:[NSArray class]]) for (id o in all) collect(o);
        if (DMTestFlag("/tmp/macstatusbar-debug")) {
            NSMutableArray *cls = [NSMutableArray array]; for (id o in observers) [cls addObject:NSStringFromClass([o class])];
            DMLog([NSString stringWithFormat:@"[gamebar] provider %@ (%@): observers %@, all %@", NSStringFromClass([p class]), sid, cls, NSStringFromClass([all class])]);
        }
        for (id o in observers) {
            id target = o;
            if (![target respondsToSelector:s]) { @try { target = [o valueForKey:@"observer"]; } @catch (id e) { target = nil; } }   // (an observer record)
            if (![target respondsToSelector:s]) continue;
            ((void (*)(id, SEL, id, BOOL, long long))objc_msgSend)(target, s, sid, hidden, 1);
            told++;
        }
    }
    DMLog([NSString stringWithFormat:@"[gamebar] %@: status bar %@ (%lu observers told)", bundle, [gBarOverHidingApp isEqualToString:bundle] ? @"shown over the app (a window is in front of it)" : @"back to the app's own choice", (unsigned long)told]);
}
// The app whose bar this is about: SpringBoard's front app, or, with the Stage Manager engine, the stage's full-screen window's app when that window is
// the front one. SpringBoard names the stage's other app there (iPad 2, 16.7.7, 10 Nov: Flappy Bird full screen with its green light in a stage
// shared with Clock, front app com.apple.mobiletimer), so the bar over it never came.
static NSString *DMBarFrontBundle(void) {
    if (DMSMEngine() && DMSMFrontIsFullScreen()) { NSString *b = DMSMFullScreenBundle(); if (b.length) return b; }
    return [DMFrontApp() bundleIdentifier];
}
// 1.8.9.4: the iPad's live menu bar state for a side Dock (`MSBDMenuBarStateForDock`): `layoutBar` is the persistent bar height (`0` while the bar
// auto-hides or a full-screen app hides its status bar with no persistent window bar over it), `revealBar` is the height visible on screen right now (`0` while
// hidden, `barH` while shown). Returns 0 in stock status bar mode (`gStockBar`), so the Dock part reads UIKit's status bar manager itself and Crash Guard's
// `stock` target stops all of this on step 1b.
static BOOL DMBarAppHidesBar(NSString *bundle);
__attribute__((visibility("default"))) int MSBDMenuBarStateForDock(double *layoutBarOut, double *revealBarOut) {
    if (gStockBar) return 0;
    double barH = DMMenuBarHeight();
    BOOL sysUI = [NSThread isMainThread] && (DMSwitcherVisible() || gWindowsHiddenForLibrary);
    NSString *fb = ([NSThread isMainThread] && !sysUI) ? DMBarFrontBundle() : nil;
    BOOL full = fb.length && (DMSMEngine() ? DMSMFrontIsFullScreen() : DMFullScreenAppInFront());
    BOOL appHides = full && gHiddenBarProviders.count && DMBarAppHidesBar(fb);
    BOOL forcedOverApp = appHides && [gBarOverHidingApp isEqualToString:fb];
    BOOL transientOverApp = forcedOverApp && DMBarRevealWants(fb);
    double lb = MSBDDockSideEffectiveBar(barH, DMAutoHideLayout() || (appHides && (!forcedOverApp || transientOverApp)));
    double rb = MSBDDockSideEffectiveBar(barH, gSBHidden || (appHides && !forcedOverApp));
    if (layoutBarOut) *layoutBarOut = lb;
    if (revealBarOut) *revealBarOut = rb;
    return 1;
}
static int gDMSyncDockPosReset = 0;
static void DMSyncDockMenuBarState(void);
static void DMDockNotePositionResetForBarSync(void) { gDMSyncDockPosReset++; DMSyncDockMenuBarState(); }
static void DMSyncDockMenuBarState(void) {
    if (gDMInCtor) return;
    if (gStockBar) return;
    if (gDMDockPosition == MSBDDockBottom) return;
    double lb = 0.0, rb = 0.0;
    if (!MSBDMenuBarStateForDock(&lb, &rb)) return;
    static void (*fn)(void) = NULL; static int tries = 0;
    if (!fn && tries < 40) { tries++; fn = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockMenuBarChanged"); }
    if (!fn) return;
    static double lastLB = -2.0, lastRB = -2.0;
    static int lastReset = -1;
    if (lastReset != gDMSyncDockPosReset) { lastReset = gDMSyncDockPosReset; lastLB = -2.0; lastRB = -2.0; }
    if (fabs(lb - lastLB) <= 0.25 && fabs(rb - lastRB) <= 0.25) return;
    lastLB = lb; lastRB = rb;
    fn();
}
static void DMWatchBarOverHidingApp(void) {   // every tick
    DMBarRevealTick(DMBarFrontBundle());   // (a bar shown by a gesture over such an app: whether it goes, and the pointer watched)
    DMBarOverHidingApply();
    DMSyncDockMenuBarState();
}
static void DMBarOverHidingApply(void) {
    NSString *want = nil;
    NSString *fb = DMBarFrontBundle();
    if (DMBarRevealWants(fb)) want = fb;   // (shown by the pointer at the top edge or a swipe down from it: BarReveal.h)
    else if (fb.length && gHiddenBarProviders.count && !DMTestFlag("/tmp/msb-nogamebar") && DMActiveEngine() != DMEngineNone
        && ![gFullScreenActivatedBundle isEqualToString:fb]   // (the app was tapped: it has the focus)
        && DMFullScreenAppInFront() && DMVisibleWindowCount() > 0
        && DMDesiredWindowLevel() > kMilkyWayBackLevel + 0.01   // (the windows are in front of it, not behind)
        && !DMSwitcherVisible() && !gWindowsHiddenForLibrary) want = fb;
    if ([want ?: @"" isEqualToString:gBarOverHidingApp ?: @""]) return;
    NSString *old = gBarOverHidingApp;
    gBarOverHidingApp = [want copy];
    if (old.length) DMBarHiddenChanged(old);
    if (want.length) DMBarHiddenChanged(want);
}
%group GameStatusBar
%hook SBDeviceApplicationSceneStatusBarStateProvider_Base
- (BOOL)statusBarHidden {
    BOOL hidden = %orig;
    return DMBarHiddenAnswer(self, hidden);
}
%end
%end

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
static void DMBarNoteOrigHidden(id provider, BOOL hidden) {
    NSNumber *was = objc_getAssociatedObject(provider, kDMBarOrigHiddenKey);
    if (was && was.boolValue == hidden) return;
    objc_setAssociatedObject(provider, kDMBarOrigHiddenKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static BOOL DMBarAppHidesBar(NSString *bundle) {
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
    DMBarOverHidingApply();   // (at once, not at the next tick)
}
static void DMBarRevealEnd(NSString *why) {
    if (!gBarRevealApp) return;
    DMLog([NSString stringWithFormat:@"[barreveal] %@: the menu bar goes again (%@)", gBarRevealApp, why]);
    gBarRevealApp = nil; gBarRevealBy = 0;
    DMBarOverHidingApply();
}
static BOOL DMBarRevealWants(NSString *front) { return front.length && [gBarRevealApp isEqualToString:front]; }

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
static void DMBarRevealTick(NSString *front) {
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
        if (t.type != UITouchTypeDirect && t.type != UITouchTypeIndirectPointer) continue;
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
    if (event.type == UIEventTypeTouches) DMBarRevealSeeTouches(event);   // (looked at only; the event goes on unchanged)
    o_DMBarRevealSendEvent(self_, cmd, event);
}
static void DMBarRevealInit(void) {
    Class sb = objc_getClass("SpringBoard");
    Method m = sb ? class_getInstanceMethod(sb, @selector(sendEvent:)) : NULL;
    if (gStockBar || !m || strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8@16")) return;
    MSHookMessageEx(sb, @selector(sendEvent:), (IMP)DMBarRevealSendEvent, (IMP *)&o_DMBarRevealSendEvent);
}
// ==== END SECTION: BarReveal.h ====

// ===== end menu bar module sections =====

MSBD_INTERNAL void MSBDMenuBarMainHooksInit(void) {
    %init(MSBDMenuBarMain, _UIStatusBarForegroundView = DMSBClass("_UIStatusBarForegroundView"), _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"),
          UIStatusBar_Modern = DMSBClass("UIStatusBar_Modern"), _UIStatusBar = DMSBClass("_UIStatusBar"), UIStatusBarWindow = DMSBClass("UIStatusBarWindow"));
}
MSBD_INTERNAL void MSBDMenuBar_SBClockBackInit(void) {
    %init(SBClockBack, _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"));
}
MSBD_INTERNAL void MSBDMenuBar_SBAttach17Init(void) {
    %init(SBAttach17, _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"), _UIStatusBarForegroundView = DMSBClass("_UIStatusBarForegroundView"));
    Class sbBar = DMSBClass("_UIStatusBar");
    if ([sbBar instancesRespondToSelector:NSSelectorFromString(@"_updateRegionItems")] && [sbBar instancesRespondToSelector:NSSelectorFromString(@"foregroundView")]) %init(SBAttach17Regions, _UIStatusBar = sbBar);
}
MSBD_INTERNAL void MSBDMenuBarContextMenusInit(BOOL stockBar) {
    if (objc_getClass("_UIContextMenuCell")) %init(MacContextMenus);
    {   // (iPadOS 15: the same symbol / picture sizing under that version's method names)
        Class cv = objc_getClass("_UIContextMenuCellContentView");
        if (cv && ![cv instancesRespondToSelector:NSSelectorFromString(@"_iconSymbolConfigurationForCurrentTraitsUsingBoldFont:")]
            && [cv instancesRespondToSelector:NSSelectorFromString(@"_symbolConfigurationForCurrentTraitsUsingBoldFont:")]
            && [cv instancesRespondToSelector:NSSelectorFromString(@"setTrailingImage:")]) %init(MacContextMenus15);
    }
    {   // (1.7.5 item 5: the Dock's menus centred over their icon with the Mac's arrow -- where UIKit's layout arbiter is as on 15.6.1 and 18.5)
        Class arb = objc_getClass("_UIContextMenuLayoutArbiter"), mv = objc_getClass("_UIContextMenuView");
        Method m = arb ? class_getInstanceMethod(arb, NSSelectorFromString(@"computedLayoutWithInput:")) : NULL;
        const char *enc = m ? method_getTypeEncoding(m) : NULL;
        if (mv && enc && !strcmp(enc, "@24@0:8@16")) %init(DockMenuArrow);
        else DMLog(@"[ctxarrow] UIKit's context menu layout is not as expected here: the Dock's menus keep UIKit's place, without an arrow");
    }
    if (objc_getClass("UIPreviewTarget") && !DMTestFlag("/tmp/msb-nopreviewguard")) %init(PreviewTargetGuard);
    if (objc_getClass("SBDeviceApplicationSceneStatusBarStateProvider_Base") && !stockBar) %init(GameStatusBar);   // (our bar over games: not with the stock one)
}

// (the scene-action sender lives here with the Edit menu; every other module reaches it through MSBDCoreInternal.h)
MSBD_INTERNAL BOOL MSBDCoreBridgeSceneOK(id scene, NSString *bundleID) { return DMBridgeSceneOK(scene, bundleID); }
MSBD_INTERNAL id MSBDCoreBridgeScene(NSString *bundleID) { return DMBridgeScene(bundleID); }
MSBD_INTERNAL BOOL MSBDCoreBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSendTo(scene, bundleID, channel, word, data, queue, answer);
}
MSBD_INTERNAL BOOL MSBDCoreBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return DMBridgeSend(bundleID, channel, word, data, queue, answer);
}
MSBD_INTERNAL void MSBDMenu_DMAMApplyPref(BOOL on) { DMAMApplyPref(on); }
MSBD_INTERNAL void MSBDMenu_DMDockNotePositionResetForBarSync(void) { DMDockNotePositionResetForBarSync(); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMAMAsk(NSString *bundle, BOOL force) { DMAMAsk(bundle, force); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray *MSBDMenu_DMAMRows(NSString *bundle, NSString *menu) { return DMAMRows(bundle, menu); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMAXActivateControl(UIControl *c) { return DMAXActivateControl(c); }
MSBD_INTERNAL void MSBDMenu_DMAXMenuPanel(UIView *panel, NSString *title) { DMAXMenuPanel(panel, title); }
MSBD_INTERNAL BOOL MSBDMenu_DMAXRunning(void) { return DMAXRunning(); }
MSBD_INTERNAL void MSBDMenu_DMAXScreenChanged(id element) { DMAXScreenChanged(element); }
MSBD_INTERNAL UIViewController *MSBDMenu_DMAnyContextMenuVC(UIWindow **inWindow) { return DMAnyContextMenuVC(inWindow); }
MSBD_INTERNAL BOOL MSBDMenu_DMAppInstalled(NSString *bundleID) { return DMAppInstalled(bundleID); }
MSBD_INTERNAL void MSBDMenu_DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) { DMAttachMenuHover(overlay, fg, host, currentButton); }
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
MSBD_INTERNAL CGFloat MSBDMenu_DMBarCopyHeight(UIView *fg) { return DMBarCopyHeight(fg); }
MSBD_INTERNAL void MSBDMenu_DMBarForegroundInit(void) { DMBarForegroundInit(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMBarItemScale(UIView *fg) { return DMBarItemScale(fg); }
MSBD_INTERNAL void MSBDMenu_DMBarRevealInit(void) { DMBarRevealInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMBarRevealPointerPull(void) { return DMBarRevealPointerPull(); }
MSBD_INTERNAL id MSBDMenu_DMBarSizeAerialWindowSettings(id scene, id settings) { return DMBarSizeAerialWindowSettings(scene, settings); }
#if DEBUG
MSBD_INTERNAL double MSBDMenu_DMBarSizeBatteryScale(id battery) { return DMBarSizeBatteryScale(battery); }
#endif
MSBD_INTERNAL void MSBDMenu_DMBarSizeInit(void) { DMBarSizeInit(); }
#if DEBUG
MSBD_INTERNAL id MSBDMenu_DMBarSizeObjectOf(id o, const char *name) { return DMBarSizeObjectOf(o, name); }
#endif
MSBD_INTERNAL UIColor *MSBDMenu_DMBarWindowTextOn(UIScreen *scr, UIView **stripOut) { return DMBarWindowTextOn(scr, stripOut); }
#if MSBD_BATT_CHARGE
MSBD_INTERNAL void MSBDMenu_DMBattHoldHookInit(void) { DMBattHoldHookInit(); }
#endif
MSBD_INTERNAL void MSBDMenu_DMCCRegionInit(void) { DMCCRegionInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMCloseMenusForSwitcher(NSString *which) { return DMCloseMenusForSwitcher(which); }
MSBD_INTERNAL void MSBDMenu_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL void MSBDMenu_DMCloseOverlaysForScreenOff(void) { DMCloseOverlaysForScreenOff(); }
MSBD_INTERNAL dispatch_block_t MSBDMenu_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL CGRect MSBDMenu_DMConvertToHost(UIView *view, CGRect rect, UIView *host) { return DMConvertToHost(view, rect, host); }
MSBD_INTERNAL void MSBDMenu_DMCoverSheetLeavingInit(void) { DMCoverSheetLeavingInit(); }
MSBD_INTERNAL void MSBDMenu_DMCoverSheetPullInit(void) { DMCoverSheetPullInit(); }
MSBD_INTERNAL void MSBDMenu_DMCreateMenuWindow(void) { DMCreateMenuWindow(); }
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMDateStringView(UIView *container) { return DMDateStringView(container); }
#endif
MSBD_INTERNAL UIButton *MSBDMenu_DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) { return DMDialogButton(title, bold, color, frame, action); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMDumpViewTree(UIView *v, int depth) { DMDumpViewTree(v, depth); }
#endif
MSBD_INTERNAL void MSBDMenu_DMEditMenuRoomInit(void) { DMEditMenuRoomInit(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMEffectiveAlpha(UIView *v) { return DMEffectiveAlpha(v); }
MSBD_INTERNAL void MSBDMenu_DMEnsureLogo(int attempt) { DMEnsureLogo(attempt); }
MSBD_INTERNAL UIWindow *MSBDMenu_DMExtMenuWindowFor(UIView *fg) { return DMExtMenuWindowFor(fg); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w) { DMFindByClass(v, keyword, depth, w); }
#endif
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindForegroundView(UIView *v) { return DMFindForegroundView(v); }
#endif
#if DEBUG
MSBD_INTERNAL UIView *MSBDMenu_DMFindIconView(UIView *v, NSString *bundleID) { return DMFindIconView(v, bundleID); }
#endif
MSBD_INTERNAL id MSBDMenu_DMFindJailbreakFolderIcon(NSString **nameOut) { return DMFindJailbreakFolderIcon(nameOut); }
MSBD_INTERNAL UIView *MSBDMenu_DMFirstStringView(UIView *container) { return DMFirstStringView(container); }
MSBD_INTERNAL BOOL MSBDMenu_DMFocusLock18OK(void) { return DMFocusLock18OK(); }
MSBD_INTERNAL void MSBDMenu_DMForceLeftToRight(UIView *v, int depth) { DMForceLeftToRight(v, depth); }
MSBD_INTERNAL BOOL MSBDMenu_DMHasHomeIcon(NSString *bundleID) { return DMHasHomeIcon(bundleID); }
MSBD_INTERNAL UIView *MSBDMenu_DMHostFor(UIView *fg) { return DMHostFor(fg); }
MSBD_INTERNAL CGRect MSBDMenu_DMImageInkRect(UIImage *img) { return DMImageInkRect(img); }
MSBD_INTERNAL void MSBDMenu_DMInstallOverlayEsc(void) { DMInstallOverlayEsc(); }
MSBD_INTERNAL BOOL MSBDMenu_DMIsMenuWindowHost(UIView *host) { return DMIsMenuWindowHost(host); }
MSBD_INTERNAL long MSBDMenu_DMLandscapeSide(void) { return DMLandscapeSide(); }
MSBD_INTERNAL void MSBDMenu_DMLaunchIntoTile(NSString *bundleID, CGRect frame) { DMLaunchIntoTile(bundleID, frame); }
MSBD_INTERNAL UIView *MSBDMenu_DMLeadingContainer(UIView *fg) { return DMLeadingContainer(fg); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor) { return DMMakeBarMenuPanel(items, host, anchor); }
MSBD_INTERNAL UIVisualEffectView *MSBDMenu_DMMakeBlur(CGFloat radius) { return DMMakeBlur(radius); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakeFitPanel(NSArray *items, CGFloat room) { return DMMakeFitPanel(items, room); }
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { return DMMakeOverlayFor(host, dimAlpha, menu); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakePanelLike(NSArray *items, UIView *old) { return DMMakePanelLike(items, old); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarHeightHere(void) { return DMMenuBarHeightHere(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarKnownHeight(void) { return DMMenuBarKnownHeight(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuBarStockHeight(void) { return DMMenuBarStockHeight(); }
MSBD_INTERNAL UIColor *MSBDMenu_DMMenuDividerColor(void) { return DMMenuDividerColor(); }
MSBD_INTERNAL UIView *MSBDMenu_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuHostWidth(UIView *host) { return DMMenuHostWidth(host); }
MSBD_INTERNAL void MSBDMenu_DMMenuKeyboardOrder(void) { DMMenuKeyboardOrder(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuRowH(void) { return DMMenuRowH(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuScreenHeight(void) { return DMMenuScreenHeight(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuSepH(void) { return DMMenuSepH(); }
MSBD_INTERNAL int MSBDMenu_DMMenuSize(void) { return DMMenuSize(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuTextPt(void) { return DMMenuTextPt(); }
MSBD_INTERNAL BOOL MSBDMenu_DMMenusOfOursShown(void) { return DMMenusOfOursShown(); }
MSBD_INTERNAL void MSBDMenu_DMMinimizeActiveApp(void) { DMMinimizeActiveApp(); }
MSBD_INTERNAL void MSBDMenu_DMNativeMenuBarChanged(void) { DMNativeMenuBarChanged(); }
MSBD_INTERNAL NSUInteger MSBDMenu_DMNativeVisibleWindowCount(void) { return DMNativeVisibleWindowCount(); }
MSBD_INTERNAL void MSBDMenu_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppMenu(UIButton *btn) { DMOpenAppMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenAppOwnMenu(UIButton *btn) { DMOpenAppOwnMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenEditMenu(UIButton *btn) { DMOpenEditMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenGoMenu(UIButton *btn) { DMOpenGoMenu(btn); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenHomeFolder(id icon, NSString *what) { DMOpenHomeFolder(icon, what); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenJailbreakFolder(void) { DMOpenJailbreakFolder(); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenu(UIButton *btn) { DMOpenMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenuForButton(UIButton *b) { DMOpenMenuForButton(b); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenNativeWindowMenu(UIButton *btn) { DMOpenNativeWindowMenu(btn); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenSSHMenu(UIButton *btn) { DMOpenSSHMenu(btn); }
#endif
MSBD_INTERNAL void MSBDMenu_DMOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenVPNMenu(UIButton *btn) { DMOpenVPNMenu(btn); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMOverlayEscape(UIWindow *inWindow) { return DMOverlayEscape(inWindow); }
MSBD_INTERNAL CGFloat MSBDMenu_DMPanelItemHeight(id it) { return DMPanelItemHeight(it); }
MSBD_INTERNAL UIColor *MSBDMenu_DMParseHexColor(NSString *text) { return DMParseHexColor(text); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain) { DMPointHunt(v, w, pt, chain); }
#endif
MSBD_INTERNAL void MSBDMenu_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { DMPresentMenu(btn, labelKey, pillKey, items); }
MSBD_INTERNAL id MSBDMenu_DMProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL long MSBDMenu_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBDMenu_DMRefitTopDone(int part) { DMRefitTopDone(part); }
MSBD_INTERNAL BOOL MSBDMenu_DMRefitTopWanted(int part) { return DMRefitTopWanted(part); }
MSBD_INTERNAL void MSBDMenu_DMRefreshVPNState(void) { DMRefreshVPNState(); }
MSBD_INTERNAL void MSBDMenu_DMReleaseStatusBarCopy(UIView *fg) { DMReleaseStatusBarCopy(fg); }
MSBD_INTERNAL void MSBDMenu_DMRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL void MSBDMenu_DMRinger18Init(void) { DMRinger18Init(); }
MSBD_INTERNAL BOOL MSBDMenu_DMRowsHostLocked(void) { return DMRowsHostLocked(); }
MSBD_INTERNAL Class MSBDMenu_DMSBClass(const char *uikitName) { return DMSBClass(uikitName); }
MSBD_INTERNAL void MSBDMenu_DMSBDiagFlush(void) { DMSBDiagFlush(); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBIs(NSString *name, const char *uikitName) { return DMSBIs(name, uikitName); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL NSString *MSBDMenu_DMSBName(const char *uikitName) { return DMSBName(uikitName); }
MSBD_INTERNAL const char *MSBDMenu_DMSBNameC(const char *uikitName) { return DMSBNameC(uikitName); }
MSBD_INTERNAL BOOL MSBDMenu_DMSBUseSTUI(void) { return DMSBUseSTUI(); }
MSBD_INTERNAL BOOL MSBDMenu_DMSSHOn(void) { return DMSSHOn(); }
MSBD_INTERNAL void MSBDMenu_DMShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) { DMShowConfirm(host, title, message, confirmTitle, destructive, confirm); }
MSBD_INTERNAL id MSBDMenu_DMSpringBoardFocusLock(UIWindow *w, NSString *why) { return DMSpringBoardFocusLock(w, why); }
MSBD_INTERNAL void MSBDMenu_DMStartClockBalanceIfNeeded(void) { DMStartClockBalanceIfNeeded(); }
MSBD_INTERNAL void MSBDMenu_DMStartStartupWatcher(void) { DMStartStartupWatcher(); }
MSBD_INTERNAL void MSBDMenu_DMStockVPNInit(void) { DMStockVPNInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMStockVPNRecheck(UIView *fg) { return DMStockVPNRecheck(fg); }
MSBD_INTERNAL void MSBDMenu_DMStockWiFiInit(void) { DMStockWiFiInit(); }
MSBD_INTERNAL void MSBDMenu_DMSwitcherEnvCloseMenus(long long mode) { DMSwitcherEnvCloseMenus(mode); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDMenu_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMTVBarHeight(void) { return DMTVBarHeight(); }
MSBD_INTERNAL int MSBDMenu_DMTVBarSizeNow(void) { return DMTVBarSizeNow(); }
MSBD_INTERNAL NSString *MSBDMenu_DMTimeString(void) { return DMTimeString(); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDMenu_DMTitleRectOnScreen(UIView *view, CGRect rect) { return DMTitleRectOnScreen(view, rect); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMTitleTapWithMenuOpen(UIButton *btn) { return DMTitleTapWithMenuOpen(btn); }
MSBD_INTERNAL void MSBDMenu_DMTopEdgeTitleBarInit(void) { DMTopEdgeTitleBarInit(); }
MSBD_INTERNAL BOOL MSBDMenu_DMTopEdgeTitleBarTouch(UITouch *t) { return DMTopEdgeTitleBarTouch(t); }
MSBD_INTERNAL CGFloat MSBDMenu_DMTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL void MSBDMenu_DMTouchFixInit(void) { DMTouchFixInit(); }
MSBD_INTERNAL UIView *MSBDMenu_DMTrailingContainer(UIView *fg) { return DMTrailingContainer(fg); }
#if DEBUG
MSBD_INTERNAL NSArray<UIView *> *MSBDMenu_DMVisibleCopies(void) { return DMVisibleCopies(); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForContextMenu(NSString *key, dispatch_block_t again) { return DMWaitForContextMenu(key, again); }
MSBD_INTERNAL BOOL MSBDMenu_DMWaitForOwnMenus(NSString *key, dispatch_block_t again) { return DMWaitForOwnMenus(key, again); }
MSBD_INTERNAL void MSBDMenu_DMWatchBarOverHidingApp(void) { DMWatchBarOverHidingApp(); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWatchFrameGaps(double seconds) { DMWatchFrameGaps(seconds); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMWhiteHuntAll(NSString *tag) { DMWhiteHuntAll(tag); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunch(NSString *bundleID) { return DMWindowedLaunch(bundleID); }
MSBD_INTERNAL BOOL MSBDMenu_DMWindowedLaunchEligible(NSString *bundleID) { return DMWindowedLaunchEligible(bundleID); }
#if DEBUG
MSBD_INTERNAL __typeof__(gAMSnap) *MSBDMenu_gAMSnap_ref(void) { return &gAMSnap; }
#endif
MSBD_INTERNAL __typeof__(gAllBarCopies) *MSBDMenu_gAllBarCopies_ref(void) { return &gAllBarCopies; }
#if DEBUG
MSBD_INTERNAL __typeof__(gBalanceLink) *MSBDMenu_gBalanceLink_ref(void) { return &gBalanceLink; }
#endif
MSBD_INTERNAL __typeof__(gBgColor) *MSBDMenu_gBgColor_ref(void) { return &gBgColor; }
MSBD_INTERNAL __typeof__(gBgColorLight) *MSBDMenu_gBgColorLight_ref(void) { return &gBgColorLight; }
MSBD_INTERNAL __typeof__(gBgMode) *MSBDMenu_gBgMode_ref(void) { return &gBgMode; }
MSBD_INTERNAL __typeof__(gBgOpacity) *MSBDMenu_gBgOpacity_ref(void) { return &gBgOpacity; }
MSBD_INTERNAL __typeof__(gBgRGB) *MSBDMenu_gBgRGB_ref(void) { return &gBgRGB; }
MSBD_INTERNAL __typeof__(gBgTextDark) *MSBDMenu_gBgTextDark_ref(void) { return &gBgTextDark; }
#if DEBUG
MSBD_INTERNAL __typeof__(gCCRecorder) *MSBDMenu_gCCRecorder_ref(void) { return &gCCRecorder; }
#endif
MSBD_INTERNAL __typeof__(gCopies) *MSBDMenu_gCopies_ref(void) { return &gCopies; }
#if DEBUG
MSBD_INTERNAL __typeof__(gCtxWaiting) *MSBDMenu_gCtxWaiting_ref(void) { return &gCtxWaiting; }
#endif
MSBD_INTERNAL __typeof__(gDMBarSize) *MSBDMenu_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL __typeof__(gDMHoldOwnAlpha) *MSBDMenu_gDMHoldOwnAlpha_ref(void) { return &gDMHoldOwnAlpha; }
MSBD_INTERNAL __typeof__(gDMMenuBarH) *MSBDMenu_gDMMenuBarH_ref(void) { return &gDMMenuBarH; }
MSBD_INTERNAL __typeof__(gDMMenuScreen) *MSBDMenu_gDMMenuScreen_ref(void) { return &gDMMenuScreen; }
MSBD_INTERNAL __typeof__(gDMMenuScrollTurn) *MSBDMenu_gDMMenuScrollTurn_ref(void) { return &gDMMenuScrollTurn; }
MSBD_INTERNAL __typeof__(gDMMenuSize) *MSBDMenu_gDMMenuSize_ref(void) { return &gDMMenuSize; }
MSBD_INTERNAL __typeof__(gDMRowsHost) *MSBDMenu_gDMRowsHost_ref(void) { return &gDMRowsHost; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDebugStyle) *MSBDMenu_gDebugStyle_ref(void) { return &gDebugStyle; }
#endif
MSBD_INTERNAL __typeof__(gKbLowered) *MSBDMenu_gKbLowered_ref(void) { return &gKbLowered; }
MSBD_INTERNAL __typeof__(gLastConfidentLandscapeOrientation) *MSBDMenu_gLastConfidentLandscapeOrientation_ref(void) { return &gLastConfidentLandscapeOrientation; }
MSBD_INTERNAL __typeof__(gLastFront) *MSBDMenu_gLastFront_ref(void) { return &gLastFront; }
MSBD_INTERNAL __typeof__(gLastSecond) *MSBDMenu_gLastSecond_ref(void) { return &gLastSecond; }
MSBD_INTERNAL __typeof__(gMenuBuiltForScreen) *MSBDMenu_gMenuBuiltForScreen_ref(void) { return &gMenuBuiltForScreen; }
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuCheckFail) *MSBDMenu_gMenuCheckFail_ref(void) { return &gMenuCheckFail; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuCheckPass) *MSBDMenu_gMenuCheckPass_ref(void) { return &gMenuCheckPass; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysApp) *MSBDMenu_gMenuKeysApp_ref(void) { return &gMenuKeysApp; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysInApp) *MSBDMenu_gMenuKeysInApp_ref(void) { return &gMenuKeysInApp; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysRenew) *MSBDMenu_gMenuKeysRenew_ref(void) { return &gMenuKeysRenew; }
#endif
MSBD_INTERNAL __typeof__(gMenuRotator) *MSBDMenu_gMenuRotator_ref(void) { return &gMenuRotator; }
MSBD_INTERNAL __typeof__(gMenuRotatorBuiltForOrientation) *MSBDMenu_gMenuRotatorBuiltForOrientation_ref(void) { return &gMenuRotatorBuiltForOrientation; }
MSBD_INTERNAL __typeof__(gMenuWindow) *MSBDMenu_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL __typeof__(gOverlay) *MSBDMenu_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverCover) *MSBDMenu_gOverlayOpenedOverCover_ref(void) { return &gOverlayOpenedOverCover; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverSpotlight) *MSBDMenu_gOverlayOpenedOverSpotlight_ref(void) { return &gOverlayOpenedOverSpotlight; }
MSBD_INTERNAL __typeof__(gOverlayTitle) *MSBDMenu_gOverlayTitle_ref(void) { return &gOverlayTitle; }
#if DEBUG
MSBD_INTERNAL __typeof__(gSBFakePointer) *MSBDMenu_gSBFakePointer_ref(void) { return &gSBFakePointer; }
#endif
MSBD_INTERNAL __typeof__(gSBItemHooks) *MSBDMenu_gSBItemHooks_ref(void) { return &gSBItemHooks; }
MSBD_INTERNAL __typeof__(gSMRetopPending) *MSBDMenu_gSMRetopPending_ref(void) { return &gSMRetopPending; }
MSBD_INTERNAL __typeof__(gSMRetopTries) *MSBDMenu_gSMRetopTries_ref(void) { return &gSMRetopTries; }
#if DEBUG
MSBD_INTERNAL __typeof__(gStartupBegan) *MSBDMenu_gStartupBegan_ref(void) { return &gStartupBegan; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gStartupLink) *MSBDMenu_gStartupLink_ref(void) { return &gStartupLink; }
#endif
MSBD_INTERNAL __typeof__(gWindowLaunchUntil) *MSBDMenu_gWindowLaunchUntil_ref(void) { return &gWindowLaunchUntil; }
#if DEBUG
MSBD_INTERNAL __typeof__(kAMShownKey) *MSBDMenu_kAMShownKey_ref(void) { return &kAMShownKey; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(kHoldGaveUpKey) *MSBDMenu_kHoldGaveUpKey_ref(void) { return &kHoldGaveUpKey; }
#endif
MSBD_INTERNAL __typeof__(kOverlayEscapeKey) *MSBDMenu_kOverlayEscapeKey_ref(void) { return &kOverlayEscapeKey; }
