#import <mach-o/loader.h>
#define MSBD_CORE_SHARED_STATE_OWNER 1   // (87: this unit holds the one copy of the state common/ headers share across MacStatusBarCore's units)
// MacStatusBar -- STAGE 2: a static Apple logo at the far left of the
// status bar, with the time and date pushed right to make room.
//
// Findings from the probe (see probe-findings/): SpringBoard hosts the status bar
// in UIStatusBarWindow > UIStatusBar_Modern > _UIStatusBar > _UIStatusBarForegroundView.
// The foreground view holds plain UIView containers for the leading region (time
// and date _UIStatusBarStringViews) and the trailing region. Layout is Auto Layout
// (constraints, not frames), which writes centre/bounds but never `transform`, so
// shifting the leading container with a transform survives layout passes.

// The development aid that dismisses the lock screen after a respring (the iPad is left unlocked for automated testing) is NOT part of a normal build:
// it is only compiled in with -DDM_LOCK_BYPASS=1.
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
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
#import "../common/VersionGate.h"   // (MSBDVersionTested: the welcome alert is for supported iPadOS versions only)
#import "../common/WelcomeRule.h"   // (MSBDWelcomeAtStart: show the welcome, or not, or done without it -- Mac-tested)
#import "../common/CrashGuard.h"    // (MSBDGuardCrashes: real SpringBoard crash reports, for the Aerial 5.0 probation)
#import "../common/EngineBuilds.h"  // (the tested engine builds: one list with Settings and the root helper)
#import "../common/MacPointerActive.h"   // (MSBDIPadPointerEffects: iPadOS's pointer effects on our buttons and icons, only without the Mac arrow)
#import "../common/MacPointerStatus.h"   // (1.8.8.2: which pointeruid runs, for Settings > Pointer's word on the Mac pointer: DMMacPointerProcessCheck)
#include "../common/MacResizeCursor.h"   // (1.8.9: Settings > Pointer > Mac Resize Pointers -- its key, its default per iPadOS, its bit for pointeruid)
#import "../common/PointerAnim.h"   // (DMPtrAnimDecide: Pointer Animations with the Mac pointer, Mac-tested)
#import "../common/StageManagerAvailable.h"   // (MSBDStageManagerAvailable: the 1.1.0 Stage Manager engine notice; one test with Settings and the root helper)
#import "../common/SettingsRoot.h"   // (MSBDSettingsLink: links into our Settings pages where Settings' root list has them -- iPadOS 18: in General)
#import "../common/AlertQueue.h"   // (MSBDMakeAlertWindow / MSBDAlertBusy / MSBDAlertCloseOnLock: our alerts one at a time, never over the Lock Screen)
#import "../common/CCController.h"   // (MSBDControlCenterController: Control Center's controller -- iPadOS 18 has no shared instance)
#import "../common/Hypervisor.h"   // (MSBDHypervisorCapable: can this iPad run virtual machines -- About This iPad, with Settings' Hide in Virtual Mac)
#import "../common/ReduceMotion.h"  // (MSBReduceMotion / MSBAnimate: Reduce Motion turns our zooms and springs into short cross-fades)
#import "../common/ShotMode.h"   // (debug builds only: the screenshot mode -- nothing personal in our UI; release builds show the real values)
#import "../common/OtherTweaks.h"   // (MSBDOtherTweakDoing: Single Mute already shows the mute icon -> ours steps aside)
#import "../common/UpdateCheck.h"   // (the Apple menu's update row: a newer version in the package managers' own downloaded lists)
#import "../common/VPNRespring.h"  // (no respring into Aerial 5.0's start-up hang while a VPN reconnects: the warning, and the VPN state for Settings)
#import "../common/GuidedAccess.h"   // (MSBDGuidedAccessActive: while a Guided Access session runs, our own UI steps aside -- DMGuidedAccessChanged)
#import "../common/AXText.h"         // (the words VoiceOver and the other assistive features get for our UI: menu shortcuts, Wi-Fi, items)
#import "../common/FocusLock.h"      // (MSBDFocusLock: SpringBoard holds the keyboard focus for our windows, 15-18 -- the 18 call takes a typed reason)
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#import "../common/MenuKeys.h"       // (an open menu's keys: left with the app when its MacAppBridge reads them, the lease and the key rule -- Mac-tested, 1.7.9)
#import "../common/BarBackground.h"  // (Status Bar Background: a light colour's bar takes dark text, a dark one follows iPadOS's text -- Mac-tested, 1.8.7.5)
#import "../common/DesktopCheck.h"   // (MSBD_FOCUSLOCK_CHECK_KEY: the 18 focus lock verdict for Settings, DMFocusLock18OK)
#import "../common/Relaunch.h"       // (MSBDRelaunchLikeSbreload: our Respring where SpringBoard may not start sbreload -- iPadOS 18)
#import "../common/SSHSwitch.h"      // (SSH: its state, asking, the helper's notification -- one logic with Settings and the Control Center control, 1.7.6)
#import "../common/BatteryInside.h"  // (the battery percentage inside the icon, 1.8.4.2)
#import "../common/BatteryMenu.h"    // (the battery menu and the Control Center icon: their places in the bar, the Charge Limit job's words -- Mac-tested, 1.7.9)
#import "../common/SleepGuard.h"     // (the battery menu's Sleep Guard row: the guard's switch and the helper's state file, as Settings shows them)
#import "../common/FinderFolders.h"  // (the Home Screen folders attached to the Finder menu: the record, the rows' order and titles -- Mac-tested, 1.7.9)
#import "../common/HomeFolderRule.h" // (a Home Screen folder the user is looking at: the windows step aside for it -- from its opening until it closes or an app comes to the front, Mac-tested, 1.7.9)
#import "../common/BatteryHealthLink.h"   // (the battery menu's settings rows: the link to Settings' Battery Health page at their group -- Mac-tested, 1.7.9)
#import "../common/ScrollTurn.h"     // (a trackpad's scroll in our turned containers: the orientation UIKit turns its delta by -- Mac-tested, 1.7.9)
#import "../common/NativeTurn.h"     // (each native windows' layer's container turned to undo that layer's own lie -- Mac-tested, 1.8.9.5, GitHub #22)
#include "../common/SmoothDrag.h"    // (1.8.9.2: smooth drag and resize start, fast-flick catch-up and multi-touch handoff across every engine)
#import <stdatomic.h>

extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);

// Preferences domain and change notification (Settings > Mac Status Bar)
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
// iPadOS's pointer effects on our own buttons (a highlight the pointer morphs into, and its pull toward the button) only with iPadOS's own pointer
// (Settings > Pointer > Pointer Style). With the Mac pointer an arrow goes over a button as on a Mac: no round highlight over the traffic lights
// ("the circle at the window edges", KT on 18.5, 25 Oct) and no pull. Also while the Mac pointer stands down for another pointer tweak: the pointer is
// iPadOS's then (common/MacPointerActive.h, logic test W5). Read when a button is made (cached for 2 s).
static BOOL DMButtonPointerEffects(void) {
    static CFTimeInterval at = -10; static BOOL ipad = NO;
    if (CACurrentMediaTime() - at < 2.0) return ipad;
    at = CACurrentMediaTime();
    ipad = MSBDIPadPointerEffects();
    return ipad;
}
// Home Screen and Dock icons: no lift with the Mac pointer. iPadOS lifts an icon under its round pointer and draws the pointer UNDER the lifted icon,
// with a light spot on it: the arrow went under every Dock icon it touched (17.5.1, 25 Oct). On a Mac the arrow stays on top of Dock icons, which
// only magnify (ours do, Dock.x). The icon's pointer style is iPadOS's default instead -- no effect -- while the Mac pointer is on.
#define MSB_NOTIFY CFSTR("com.besiktasliseba.macstatusbar/prefsChanged")
#define MSBD_CORE_MONOLITH_TU 1
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDCrashReporter.h"
#import "MSBDSystemUtilities.h"
#import "MSBDDesktopNotes.h"
#import "MSBDNativeWindowFinder.h"
#import "MSBDSystemMenus.h"
#import "MSBDMacSwitcher.h"   // (Wave 1 M13: the Mac Switcher module, MSBDMacSwitcher.m)
#import "MSBDGenie.h"   // (MSBDGenieCut)
#import "MSBDDisplayRegistry.h"   // (Wave 2 M03: the Display Registry & per-display layer module, MSBDDisplayRegistry.m)
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"   // (Wave 2 M10: the Input Router, Pointer, Shortcuts & Window API module, MSBDInputRouter.x)
#import "MSBDControlCenterToday.h"
#import "MSBDStageManager.h"   // (Wave 2 M08: the Stage Manager windowing engine module, MSBDStageManager.x)
#import "MSBDLegacyEngines.h"   // (Wave 2 M09: the Legacy Window Engines module, MSBDLegacyEngines.x)
#import "MSBDWindowCore.h"   // (Wave 2 M07: the window core module, MSBDWindowCore.x)
#import "MSBDMenuBar.h"   // (Wave 2 M04: the Menu Bar module, MSBDMenuBar.x)
#import "MSBDCoreInit.h"   // (Wave 2 M02: the start-up module, MSBDCoreInit.x: the %ctor, the preferences, the tick, Use Stock Status Bar)
static int gDMDockPosition = -1;   // (Settings > Dock > Position, near DMUsableArea; -1: not read yet)
// The answer the windows are placed for, while it may not be the one taken now: read at the start from what was saved with them (the window state,
// Stage Manager's state file), until they are placed for the room as it is (DMRestoreStep / DMFinishRestore; DMDockRoomAfterStartSM). The switch can
// change while SpringBoard is not running -- the crash guard's step at a start turns it off --, and the windows kept the old room: a Fill window kept
// the freed room's height under the Dock the guard had brought back (regression 1.8.4 F2, A12Z, Stage Manager). -1: nothing pending.
static int gDMWindowsRoomPending = -1;
// 1.8.7: while the iPad's own desktop changes -- its Dock (a setting, its apps, its side's thickness, the room at the start) -- the windows read and placed for it
// are the iPad's own stage's (DMSMWorkingStage), never the working stage on another display: with the front window on the TV, a change of the iPad's Dock kept that
// TV window inside the iPad's desktop, 1366 x 963 pt on the 2560 x 1440 TV (A12Z 18.5, 11 Nov; since 1.8.2's DMDockPositionMoved). Each display's own Dock change
// is DMDockAutoHideDisplaysFollow's.
static int gSMIPadDesktopScope = 0;
// SpringBoard's start: YES while this part's constructor runs (%ctor, at the end of this file). It runs inside dyld's loading of this part, dyld's
// loader lock held, before SpringBoard's main: nothing reached from it asks UIKit for its screens or makes or lists its windows. UIKit's first
// screen set-up there waited on FrontBoard's listener thread, which waited on that lock, and SpringBoard hung at every start until the watchdog
// (GitHub #16, 1.8.6 to 1.8.7.5: Finder's Trash asked for the displays). DMDispScreens answers none meanwhile; what needs the screens at the
// start asks once the main queue runs, after every initializer (DockTrash.h, MacSwitcher.h). Mac test: tools/test-ctornouikit.sh.
static BOOL gDMInCtor = NO;
MSBD_INTERNAL BOOL MSBDIsInCtor(void) { return gDMInCtor; }
#include "../common/DisplayPrefs.h"   // (1.8.7: the per-display rule and names, plain C; the layer itself, DisplayPrefs.h, is included further down)
#include "../common/MenuBarHeight.h"   // (the bar's height and the geometry from it, Mac-tested)
#include "../common/MenuBarSize.h"     // (Settings > Status Bar > Menu Bar Size, 1.7.3: Small / Medium / Large, Mac-tested)
#include "../common/BarEnds.h"         // (the menu titles end before the right end; the date gives way first: 1.8.8.1, Mac-tested)
#include "../common/MacCardLook.h"     // (the Mac card look of a notification platter: our banners and Mac Lock Screen's cards, 1.8.9)
static const CGFloat kLightDot = 12.0;
static const CGFloat kMilkyWayCorner = 12.0;   // corner radius of MilkyWay windows (and the transition covers)
static const void *kLightsKey = &kLightsKey;
// ---- one behaviour for every set of traffic lights (28 Sep, from Stage Manager / macOS) -------------------------------------------------
static const void *kLogoKey = &kLogoKey;
static const void *kButtonKey = &kButtonKey;
static const void *kPillKey = &kPillKey;
static const void *kShiftedKey = &kShiftedKey;
static const void *kTrailShiftKey = &kTrailShiftKey;
static const void *kClockShiftKey = &kClockShiftKey;
static const void *kTabularFontKey = &kTabularFontKey;
static const void *kIntendedAlphaKey = &kIntendedAlphaKey;
static const void *kDateProxyKey = &kDateProxyKey;
static const void *kBarDateOffKey = &kBarDateOffKey;   // (a copy whose date gave way to the menu titles: common/BarEnds.h, -dm_layoutLogoBody)
static BOOL gDMBarDateTurn = NO;   // (while a copy is laid out again for its date going or coming back: its icons move at once)
// Scroll Menus That Don't Fit (1.8.8.2, statusbar/MenuStrip.h): the switch, a copy's strip record and gestures, its two chevrons' pictures and buttons
// 1.8.9.5: the scrolling menus (the arrows at the menus' end) are not offered: MSBD_SCROLL_MENUS_SHIPPED 0 takes the switch out of Settings > Status
// Bar (Root.plist) and reads it as off whatever is stored, the state anyone could choose since 1.8.8.2: the menus that do not fit are not shown, as
// on a Mac. 1 = the switch back (and its row in Root.plist). MenuStrip.h's code stays until the menu bar's layout is replaced.
#define MSBD_SCROLL_MENUS_SHIPPED 0
static BOOL gScrollMenus = NO;   // (Settings > Status Bar > Scroll Menus That Don't Fit: on unless switched off where it is offered, DMLoadPrefs)
static const void *kStripStateKey = &kStripStateKey, *kStripHandlerKey = &kStripHandlerKey;
static const void *kStripPrevIconKey = &kStripPrevIconKey, *kStripPrevButtonKey = &kStripPrevButtonKey;
static const void *kStripNextIconKey = &kStripNextIconKey, *kStripNextButtonKey = &kStripNextButtonKey;
static const void *kClockButtonKey = &kClockButtonKey;   // the clock's own button (opens the Today View)
static const void *kSpotIconKey = &kSpotIconKey;
static const void *kSpotLockHidKey = &kSpotLockHidKey;   // (hidden by the Lock Screen layout: DMLayoutWithoutClock)
static const void *kHoldKey = &kHoldKey;   // a status bar copy kept invisible until our layout has been applied to it
static const void *kHoldWantAlphaKey = &kHoldWantAlphaKey;   // the opacity iOS asked for while a copy was held (put back at its release; DMSMMainBarShown reads it)
static const void *kNoClockLayoutKey = &kNoClockLayoutKey;  // (our Lock Screen layout -- no clock, the icons closed up -- is on this copy; BatteryMenu.h reads it too)
static const void *kClockSuppressedKey = &kClockSuppressedKey;   // set on a status bar copy that must not draw the clock right now
static const void *kSpotButtonKey = &kSpotButtonKey;
static const void *kEditLabelKey = &kEditLabelKey;
static const void *kEditButtonKey = &kEditButtonKey;
static const void *kEditPillKey = &kEditPillKey;
static const void *kGoLabelKey = &kGoLabelKey;
static const void *kGoButtonKey = &kGoButtonKey;
static const void *kGoPillKey = &kGoPillKey;
static const void *kWinLabelKey = &kWinLabelKey;
static const void *kWinButtonKey = &kWinButtonKey;
static const void *kWinPillKey = &kWinPillKey;
static const void *kDispLabelKey = &kDispLabelKey;   // "Display": while a display is connected (1.8.7 commit 11, DisplaySettings.h DMDispMenuOpen)
static const void *kDispButtonKey = &kDispButtonKey;
static const void *kDispPillKey = &kDispPillKey;
static const void *kAudioLabelKey = &kAudioLabelKey;
static const void *kAudioButtonKey = &kAudioButtonKey;
static const void *kFileLabelKey = &kFileLabelKey;   // (File and View: only while our Finder window is the active app, like a Mac's Finder)
static const void *kFileButtonKey = &kFileButtonKey;
static const void *kFilePillKey = &kFilePillKey;
static const void *kViewLabelKey = &kViewLabelKey;
static const void *kViewButtonKey = &kViewButtonKey;
static const void *kViewPillKey = &kViewPillKey;
#include "../common/AppMenuRules.h"   // (the app's own menus in the bar, 1.8.5 item 3: their titles take these slots -- statusbar/AppMenus.h)
static char gAMLabelKeys[kMSBDAppMenuSlots], gAMButtonKeys[kMSBDAppMenuSlots], gAMPillKeys[kMSBDAppMenuSlots];
_Static_assert(kMSBDAppMenuSlots == 7, "the slot lists below name seven");
#define DM_AM_LABELS  (const void *)&gAMLabelKeys[0], (const void *)&gAMLabelKeys[1], (const void *)&gAMLabelKeys[2], (const void *)&gAMLabelKeys[3], (const void *)&gAMLabelKeys[4], (const void *)&gAMLabelKeys[5], (const void *)&gAMLabelKeys[6]
#define DM_AM_BUTTONS (const void *)&gAMButtonKeys[0], (const void *)&gAMButtonKeys[1], (const void *)&gAMButtonKeys[2], (const void *)&gAMButtonKeys[3], (const void *)&gAMButtonKeys[4], (const void *)&gAMButtonKeys[5], (const void *)&gAMButtonKeys[6]
#define DM_AM_PILLS   (const void *)&gAMPillKeys[0], (const void *)&gAMPillKeys[1], (const void *)&gAMPillKeys[2], (const void *)&gAMPillKeys[3], (const void *)&gAMPillKeys[4], (const void *)&gAMPillKeys[5], (const void *)&gAMPillKeys[6]
static const void *kAudioPillKey = &kAudioPillKey;
static const void *kHoverHandlerKey = &kHoverHandlerKey;
static const void *kBackgroundKey = &kBackgroundKey;
static const void *kAppLabelKey = &kAppLabelKey;
static const void *kAppButtonKey = &kAppButtonKey;
static const void *kAppPillKey = &kAppPillKey;
static const void *kShotKey = &kShotKey;
// ---- right-to-left system languages (1.3.3, audit H-1) ----
#include "../common/PixelGrid.h"
static inline BOOL DMBarRTL(UIView *v) { return v.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft; }
static inline CGRect DMBarRect(UIView *fg, BOOL rtl, CGRect r) {   // leading coordinates <-> the view's own (the same turn both ways)
    if (rtl) r.origin.x = fg.bounds.size.width - r.origin.x - r.size.width;
    return r;
}
static inline CGRect DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) {
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(fg)) {   // (the iPadOS 15 TV desktop's bar is shown at the desktop's scale)
        CGFloat top = MSBExt15BarTop(r.origin.y);
        r = MSBDPixelSnapRect(r, MSBExt15GridScale()); r.origin.y = top;
        return DMBarRect(fg, rtl, r);
    }
#endif
    return DMBarRect(fg, rtl, MSBDPixelSnapRect(r, MSBDScreenScaleForView(fg)));
}
static inline CGFloat DMBarLead(UIView *fg, BOOL rtl, CGRect r) { return DMBarRect(fg, rtl, r).origin.x; }          // a rect's edge nearest the leading end
static inline CGFloat DMBarTrail(UIView *fg, BOOL rtl, CGRect r) { return CGRectGetMaxX(DMBarRect(fg, rtl, r)); }   // its edge nearest the trailing end
static inline CGAffineTransform DMBarShift(BOOL rtl, CGFloat dx) { return CGAffineTransformMakeTranslation(rtl ? -dx : dx, 0); }   // dx toward the trailing end
static inline CGFloat DMBarShiftOf(BOOL rtl, CGAffineTransform t) { return rtl ? -t.tx : t.tx; }
static inline CGRect DMBarUntransformed(UIView *v) {   // where a view was laid out (centre and bounds ignore its transform)
    return CGRectMake(v.center.x - v.bounds.size.width / 2.0, v.center.y - v.bounds.size.height / 2.0, v.bounds.size.width, v.bounds.size.height);
}
#if !DEBUG
// Release (FINALPACKAGE=1): the test machinery is compiled out (#if DEBUG blocks, DMLog, DMTestFlag). Helpers only it used are then unused; the
// compiler does not emit an unused static function (nor the strings only it refers to), so they are simply left out of the binary.
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
// DMLog: the debug log (/tmp/macstatusbar.log), in DEBUG builds only. In a release (FINALPACKAGE=1) build the call and its argument are compiled
// away; the argument is still type-checked and counts as used, so -Werror sees no unused variables.
#if DEBUG
#define DMLog(...) DMLogWrite(__VA_ARGS__)
// A /tmp test switch (debug builds only; a release build behaves as if none existed). On the main thread each one is looked at once per main
// run-loop turn (and at least every 100 ms): SpringBoard asks several of them many times in one layout pass -- Stage Manager's strip and status
// bar height hooks, DMSMFree -- and access() for each was ~15 % of a window drag's main-thread stall in a debug build (A12Z 18.5, smoothness
// audit). A flag a test makes or removes is seen from the next turn; other threads still look every time. (Keyed by the path's text: some
// callers build the path.)
#include <mach/mach_time.h>
static unsigned long gDMFlagTurn = 1;   // (+1 at every wake and sleep of the main run loop: DMTestFlagTurnsInit)
static BOOL DMTestFlagNow(const char *path) {
    if (!path) return NO;
    if (!pthread_main_np()) return access(path, F_OK) == 0;
    static uint64_t maxAge = 0;
    if (!maxAge) { mach_timebase_info_data_t tb; mach_timebase_info(&tb); maxAge = (uint64_t)(100e6 * tb.denom / tb.numer); }
    uint32_t h = 2166136261u, len = 0;
    for (const char *c = path; *c; c++, len++) { h ^= (uint8_t)*c; h *= 16777619u; }
    enum { kSlots = 128 };
    static struct { uint32_t hash, len; unsigned long turn; uint64_t at; BOOL on; } slot[kSlots];
    uint64_t now = mach_absolute_time();
    unsigned i = h % kSlots;
    if (slot[i].hash == h && slot[i].len == len && slot[i].turn == gDMFlagTurn && now - slot[i].at < maxAge) return slot[i].on;
    BOOL on = access(path, F_OK) == 0;
    slot[i].hash = h; slot[i].len = len; slot[i].turn = gDMFlagTurn; slot[i].at = now; slot[i].on = on;
    return on;
}
static void DMTestFlagTurnsInit(void) {
    CFRunLoopObserverRef o = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopAfterWaiting | kCFRunLoopBeforeWaiting, true, 0,
                                                                ^(CFRunLoopObserverRef ob, CFRunLoopActivity a) { gDMFlagTurn++; });
    CFRunLoopAddObserver(CFRunLoopGetMain(), o, kCFRunLoopCommonModes);
}
#define DMTestFlag(path) DMTestFlagNow(path)
MSBD_INTERNAL BOOL MSBDDMTestFlagNow(const char *path) { return DMTestFlagNow(path); }
#else
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#define DMTestFlag(path) 0
#endif
// DM_FEATURE_MARK: a release-build feature marker (2026-09-29). The string "msbd-feature:<name>" is in the binary only if the code around it is --
// tools/verify-release-features.sh looks for every marker in the source in the RELEASE build, so a feature compiled only into debug builds (the
// activate-on-touch hook in 1.1.0/1.1.1) can never ship silently again. Put it inside the feature's own code path, never under #if DEBUG.
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
void MSBDChargeQuietInit(void);   // (ChargeQuiet.x; called by %ctor in every build)
#if DEBUG
// (debug, idle-cost bisect) /tmp/msb-ctorskip: words naming start-up steps that %ctor skips (see there), one per line
static BOOL DMCtorSkip(const char *step) {
    static NSArray<NSString *> *words; static BOOL read;
    if (!read) { read = YES; words = [[NSString stringWithContentsOfFile:@"/tmp/msb-ctorskip" encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; }
    return [words containsObject:@(step)];
}
#else
#define DMCtorSkip(step) 0
#endif
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step) { (void)step; return DMCtorSkip(step); }
#if DEBUG
// The log is kept to about 20 MB (it once grew to 200 MB): every 256th line (and the first) its size is looked at (one fstat); past the limit the
// file becomes /tmp/macstatusbar.log.old (replacing the previous one) and a new log starts. A log far past the limit (left from before) only keeps
// its last 10 MB in .old.
#define DM_LOG_PATH "/tmp/macstatusbar.log"
#define DM_LOG_OLD_PATH "/tmp/macstatusbar.log.old"
#define DM_LOG_LIMIT (20L * 1024 * 1024)
static void DMLogRotate(long size) {
    if (size <= 2 * DM_LOG_LIMIT) { rename(DM_LOG_PATH, DM_LOG_OLD_PATH); return; }
    const long keep = 10L * 1024 * 1024;
    FILE *in = fopen(DM_LOG_PATH, "r"), *out = in ? fopen(DM_LOG_OLD_PATH ".tmp", "w") : NULL;
    if (in && out && fseek(in, size - keep, SEEK_SET) == 0) {
        static char buf[65536]; size_t n;
        while ((n = fread(buf, 1, sizeof buf, in)) > 0) fwrite(buf, 1, n, out);
    }
    if (out) { fclose(out); rename(DM_LOG_OLD_PATH ".tmp", DM_LOG_OLD_PATH); }
    if (in) fclose(in);
    unlink(DM_LOG_PATH);
}
static void DMLogWrite(NSString *line) {
    static unsigned lines = 0;
    FILE *f = fopen(DM_LOG_PATH, "a");
    if (!f) return;
    struct timeval tv;
    gettimeofday(&tv, NULL);
    struct tm tmv;
    localtime_r(&tv.tv_sec, &tmv);
    fprintf(f, "%02d:%02d:%02d.%03d %s\n", tmv.tm_hour, tmv.tm_min, tmv.tm_sec,
            (int)(tv.tv_usec / 1000), [line UTF8String]);
    long size = 0;
    if (lines++ % 256 == 0) { struct stat st; fflush(f); if (fstat(fileno(f), &st) == 0) size = (long)st.st_size; }
    fclose(f);
    if (size > DM_LOG_LIMIT) DMLogRotate(size);
}
MSBD_INTERNAL void MSBDDMLogWrite(NSString *line) { DMLogWrite(line); }
#endif
static BOOL DMLockUp(id mgr);
@class DMNativeWindow;
static BOOL DMDesktopTypingNow(void) { return MSBDDesktopIsTyping(); }   // (MSBDDesktopNotes.m: a name edited on the desktop or a sticky note typed in, 1.8.8.1)
static void DMStickyFlush(void) { MSBDStickyFlush(); }                   // (MSBDDesktopNotes.m: ... and the notes written, before our respring)
// A text input has the typing: the first responder of a key window is one -- a sticky note's, a name edited on the desktop, Finder's fields,
// SpringBoard's own (Spotlight, the App Library's search, the Wi-Fi sheet). skip: a window whose first responder does not count, except: a responder
// that does not (nil: none). Desktop.h's DMSBTextFieldTyping asks it for the desktop's keys (1.7.4 item 19); the debug key loggers ask it so that
// what is typed is never in the log (1.8.8.1, DMKeyLogHides). Kept a symbol of its own that the crash guard passes over, so its caller decides (the
// desktop's keys, a sticky note's tick): under no rule of its own it fell to the image's, Use Stock Status Bar (tools/crashmap-rules.txt, F2 review).
__attribute__((noinline)) static BOOL DMSBTextInputTypingBut(UIWindow *skip, UIResponder *except);
static BOOL DMSBTextInputTypingBut(UIWindow *skip, UIResponder *except) {
    SEL frSel = NSSelectorFromString(@"firstResponder");
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == skip || !w.isKeyWindow || ![w respondsToSelector:frSel]) continue;
        id fr = ((id (*)(id, SEL))objc_msgSend)(w, frSel);
        if (fr != except && [fr isKindOfClass:[UIResponder class]] && [fr isFirstResponder] && [fr conformsToProtocol:@protocol(UITextInput)]) return YES;
    }
    return NO;
}
#if DEBUG
// The debug key loggers ([keys], [keyrecv], [mswkey]) log a key typed into a text input -- held with neither Command nor Control, Esc aside -- only as
// "a typed key": the text of a note, a name or a password must never be read back from /tmp/macstatusbar.log (sticky-notes.md Design v2 6).
static BOOL DMKeyLogHides(UIPress *p) {
    UIKeyModifierFlags m = p.key.modifierFlags;
    if ((m & (UIKeyModifierCommand | UIKeyModifierControl)) || p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) return NO;
    return DMSBTextInputTypingBut(nil, nil);
}
#endif
static void DMNativeTick(void);
#if DEBUG
static BOOL gDMRefitTopAgain = NO;   // (refittop_again: that tick once more, its mark in the settings not asked -- tests)
#endif
static NSMutableDictionary *gSidePromptCtx;   // the side question being asked (DMPromptForSide)
static NSMutableDictionary<NSString *, NSString *> *gSMFitSlots;   // (Fit to Window's arrangement for the Stage Manager engine, see DMSMFitTick; window keys)
static NSMutableSet<NSString *> *gSMFreeWindows;
// (the regular windows over Fit's tiles: windows that opened while four others took part -- the other engines' open windows outside gFitGroup;
//  they stay where they are when a tile closes and join when a window opens with room for them, SMFitPlan.h DMSMFitTakingPart; window keys)
static NSMutableSet<NSString *> *gSMFitLoose;
// (an app asked about before its window exists -- Fit's question before a launch -- is in the arrangement by its app key until the window is there and
//  takes it over, SMWindowKey.h DMSMKeysAdopt; noted here so DMSMFitTick's "closed: forgotten" does not take it for a window that closed)
static NSMutableDictionary<NSString *, NSNumber *> *gSMFitPending;
#if DEBUG
static long long gDMSMDisplayHomeMode = 0;   // (tvhome_<entity>_<mode>: the environment mode asked for too, an experiment)
static int gDMDockHideTVTest = 0;   // (1.8.7 spike S5, dockhide_tv_<n>: the in-app Dock answer forced for the TV's stage only (1) or the iPad's only (2); DisplaySpike.h)
#endif   // (SMHome.h: the same for the TV's desktop, 1.8.6)
static NSMutableDictionary<NSString *, UIView *> *gSMMinPictures;   // (minimized windows' pictures, for the grow back out of the Dock: DMSMKeepMinPicture)
static NSMutableDictionary<NSString *, NSNumber *> *gSMDockHeightBySize;
static NSMutableDictionary<NSString *, NSNumber *> *gSMMinWidthBySize;   // (Stage Manager's smallest window width per screen size: DMSMMinWindowWidth)
@class SBAppSwitcherPageView;
static BOOL gSMKeyboardShown = NO;   // (a DOCKED on-screen keyboard is up: set by -[SBFluidSwitcherViewController _keyboardWillShow:])
static CGRect gSMKeyboardFrame;      // (its frame on the screen, while up)
static NSMutableSet<NSString *> *gSMBehindDock;   // (windows the user dragged down behind the Dock -- recorded at the drag's end, logic review R2; window keys; a closed window's goes with its turn records, DMSMTurnForget: 1.8.8 H5)
#ifndef MSBD_KSMBARH_DECLARED
static const CGFloat kSMBarH = 24.0;   // (our title bar on Stage Manager windows)
static const CGFloat kSMCornerR = 10.0;   // (window corners: our Mac look, as with every engine; Stage Manager's own are 20)
#endif
#ifndef MSBD_DMSMATTRIBUTEDSIZE_DECLARED
typedef struct { CGSize normalizedSize; CGRect referenceBounds; long long type; } DMSMAttributedSize;   // (SBDisplayItemAttributedSize, from its type encoding)
#endif
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
static const void *kSMBarKey = &kSMBarKey;
static int gDMSnapHits = 0, gDMSnapMisses = 0, gDMSnapWinHits = 0, gDMSnapWinMisses = 0;   // (watcher snapshot counts, for the perf summary)
// ---- Use Stock Status Bar (Settings > Status Bar; off by default): the whole run is one mode, decided in %ctor (a change needs a respring). ----
static BOOL DMAutoHideTopEdgeTouch(UITouch *touch) {   // a finger at the very top edge while windows may reach it (auto-hiding status bar)
    if (!touch.window || touch.type != UITouchTypeDirect || !DMAutoHideLayout()) return NO;
    CGPoint p = [touch.window convertPoint:[touch locationInView:touch.window] toCoordinateSpace:touch.window.screen.coordinateSpace];
    return p.y < 12.0;
}
static BOOL gKbBarOnly = NO;   // a hardware keyboard is attached and only the app's input bar is in the keyboard picture (set by DMPlaceKeyboardPill)
#include "KeyboardDock.h"   // (MSBDOwnBarUnderDockFloor: the Dock's floor steps aside for our own fields' input bar -- plain C, tools/test-kbdock.sh)
#include "WindowMinSize.h"   // (the smallest window of the engines, as Stage Manager's: 1.7.0 -- plain C, tools/test-winminsize.sh)
#include "../common/WindowSize.h"   // (the size a new window opens at, Window Size, on every engine: 1.8.0 item 4 -- plain C, tools/test-windowsize.sh)
#include "../common/AppWindowSize.h"   // (App Window Sizes, 1.8.8: a launch size per app over Window Size -- plain C, tools/test-appwindowsize.sh)
#include "FitQuestionPlace.h"   // (where Fit to Window's questions draw: the windows' frames on every engine, 1.8.3 item 6 -- plain C, tools/test-fitpanels.sh)
#include "WindowKeysRule.h"   // (Window Tiling Keys: macOS 15's tiling shortcuts and Return to Previous Size, 1.8.3 item 3 -- plain C, tools/test-windowkeys.sh)
#include "../common/KeyboardChords.h"   // (1.8.7: every keyboard feature's chords in one table, yours winning over a built-in -- plain C, tools/test-keyboardchords.sh)
// Your own shortcuts now (Custom Shortcuts' taken rules, KeyPilot's while it is installed), as CustomShortcuts.h DMCSLoad reads them: Window
// Tiling's rows and the Mac Switcher's Control-arrows they land on are left to them (WindowKeys.h, MacSwitcher.h). Empty until read.
static MSBDKCYoursSet gKCYours;
// (WindowKeys.h: the title bar's frame from before -- Fill's and Zoom's way back -- follows every placement of ours, TitleBarRule.h
//  MSBDTitleRecordOnPlace, and is dropped by a move or a resize by hand: review 1.8.3 P4-1)
// A move or a resize by hand has ended -- also cut short (cancelled): the window moved all the same (review 1.8.3 L2: only an end dropped it). A window
// Keep Covered Windows in Front kept above another is an ordinary one again (KeepCovered.h, review 1.8.4.1 M1).
static void DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s) {
    if (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled) { DMTitleRecordMovedView(v); DMKeepCoveredByHand(v); }
}
#include "WindowSnap.h"      // (window snapping on every engine, 1.7.3 item 3 -- plain C, tools/test-windowsnap.sh; the glue: DMSnapMoveEnded)
#include "../common/DockSide.h"   // (Settings > Dock > Position, 1.8.2: the Dock at a screen side -- plain C, tools/test-dockside.sh)
#include "../common/DockAutoHide.h"   // (Settings > Dock > Automatically Hide and Show the Dock, 1.8.4 item 4 -- plain C, tools/test-dockautohide.sh)
#include "TurnPlace.h"       // (one turn rule, Fit's spread and the saved frames across engines, 1.7.4 items 4, 5, 7, 11, 14 -- plain C, tools/test-turnplace.sh)
#include "DisplayTurn.h"     // (the screen against the display's own space: a window's frame for its app, a still's turn, 1.7.7 -- plain C, tools/test-displayturn.sh)
// (the forward declarations LightMagnify.h gave StatusBar.x's code; Wave 2 M07 folded the rest of it into MSBDWindowCore.x)
static BOOL DMDesktopPointerTouch(UITouch *t, UIEvent *e);   // (Desktop.h: a pointer's click, whatever type its touch has -- SpringBoard does not opt into
                                                            //  indirect input, so a mouse or trackpad click comes as a DIRECT touch, type 0)
MSBD_INTERNAL id MSBDCall(id obj, NSString *name) { return DMCall(obj, name); }
#include "../common/CmdTabSelection.h"
// The Command-Tab switcher's selected item, nil when it has none: SpringBoard's getter is objectAtIndex: on the list and raises when the list is empty (M1 15.6.1, 9 Nov, NSRangeException).
static id DMCmdTabSelectedItem(id vc) {
    if (!vc) return nil;
    Class c = object_getClass(vc);
    Ivar li = class_getInstanceVariable(c, "_recentDisplayItems");
    id list = li ? object_getIvar(vc, li) : nil;
    bool listKnown = li && (!list || [list isKindOfClass:[NSOrderedSet class]] || [list isKindOfClass:[NSArray class]]);
    Ivar si = class_getInstanceVariable(c, "_selectedIndex");
    const char *type = si ? ivar_getTypeEncoding(si) : NULL;
    bool indexKnown = type && (!strcmp(type, "Q") || !strcmp(type, "q"));
    size_t index = indexKnown ? *(size_t *)((uint8_t *)(__bridge void *)vc + ivar_getOffset(si)) : 0;
    if (!MSBDCmdTabSelectionReadable(listKnown, listKnown ? [(NSOrderedSet *)list count] : 0, indexKnown, index)) return nil;
    return DMCall(vc, @"selectedApplicationDisplayItem");
}
MSBD_INTERNAL id MSBDSBManager(const char *cls) { return DMSBManager(cls); }
// The date as the status bar writes it ("Sat Sep 19"), in the user's locale.
static NSString *DMDateString(void) {
    static NSDateFormatter *formatter = nil;
    static NSString *format = nil;
    static NSString *want = nil; static unsigned wantGen = 0;   // (the format from the template: worked out again only when the region / language changes)
    if (!want || wantGen != gDMLocaleGen) {
        wantGen = gDMLocaleGen; formatter = nil;
        want = [[NSDateFormatter dateFormatFromTemplate:@"EEEMMMd" options:0 locale:[NSLocale autoupdatingCurrentLocale]] stringByReplacingOccurrencesOfString:@"," withString:@""];
    }
    if (!formatter || ![want isEqualToString:format]) {
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale autoupdatingCurrentLocale];
        formatter.dateFormat = want;
        format = want;
    }
    return [formatter stringFromDate:[NSDate date]];
}
// ===== private SpringBoard declarations (compile-time only; every call is guarded) =====
@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBSApplicationShortcutItem : NSObject
- (void)setType:(NSString *)type;
@end
@interface SBIconView : UIView
+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView;
@end
@interface AXPassthroughWindow : UIWindow
@end
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@end
@interface SBUserAgent : NSObject
+ (instancetype)sharedUserAgent;
- (void)lockAndDimDevice;
@end
@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)shutdown;
@end
@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)bundleID;
@end
// ===== actions ==========================================================
// Guided Access (1.3.7, audit M-7): while a session keeps the iPad in one app, nothing of ours opens, closes, quits or switches anything -- the menus,
// the Today View, Spotlight, the traffic lights, Finder, and the actions they lead to (force quit, minimize). Guided Access stops SpringBoard's own
// ways out, not ours (common/GuidedAccess.h); what is already open steps aside when the session starts (DMGuidedAccessChanged).
static BOOL DMGARefuses(NSString *what) {
    if (!MSBDGuidedAccessActive()) return NO;
    DMLog([NSString stringWithFormat:@"[guided] %@: not while Guided Access runs", what]);
    return YES;
}
MSBD_INTERNAL void MSBDNativeBeforeRestart(void);   // (MSBDNativeWindowFinder.m: text windows saved, a running copy stopped cleanly)
// A respring somebody else asked for (an update, our Settings pages, Control Center's buttons; MSBDBarLook.x): the same steps as before ours, which come
// from DMRespring. Up to 1.9.5.2 only ours had them, and it left out Finder's own windows (692).
MSBD_INTERNAL void MSBDWindowStateFlush(void);   // (MSBDWindowState.x: written, and waited for: it went to a queue nobody waited for, 692)
MSBD_INTERNAL void MSBDCoreBeforeOthersRestart(void) {
    MSBDWindowStateFlush();
    DMStickyFlush();
    MSBDNativeBeforeRestart();
    DMGiveBackStartupAssertionNow(@"before a respring asked for from outside");
}
static void DMRespring(void) {
    DMLog(@"[action] respring");
    MSBDWindowStateFlush();   // the windows come back after the respring
    DMStickyFlush();   // (1.8.8.1: a sticky note being typed in and the notes written first, waited for)
    MSBDNativeBeforeRestart();
    DMGiveBackStartupAssertionNow(@"before our respring");   // (this SpringBoard's start-up assertion would outlive it: battery drain F1b)
    if (!DMTestFlag("/tmp/msb-sbreload")) {   // (debug: /tmp/msb-sbreload takes the old sbreload path, for comparing)
        DM_FEATURE_MARK("respring-relaunch-action");
        if (MSBDRelaunchLikeSbreload()) { DMLog(@"[action] respring: SpringBoard's relaunch asked for directly (as sbreload asks)"); return; }
    }
    const char *sbreload = "/var/jb/usr/bin/sbreload";
    int err = access(sbreload, X_OK) == 0 ? 0 : errno;
    if (!err) {
        pid_t pid;
        char *argv[] = { (char *)"sbreload", NULL };
        err = posix_spawn(&pid, sbreload, NULL, NULL, argv, environ);
        if (!err) { DMLog([NSString stringWithFormat:@"[action] respring: sbreload started (pid %d)", pid]); return; }
    }
    DMLog([NSString stringWithFormat:@"[action] respring: no relaunch action on this iPadOS and sbreload not started (%s) -- nothing done", strerror(err)]);
}
// ElleKit (Dopamine's injector) checks for this marker file when SpringBoard is
// spawned; while it exists, SpringBoard tweaks are not injected. ElleKit's own
// alert (tap the status bar) offers the way back out.
static CFTimeInterval gOwnRespringAt;   // (below)
static void DMEnterSafeMode(void) {
    BOOL ok = [[NSData data] writeToFile:@"/var/mobile/.eksafemode" atomically:NO];
    DMLog([NSString stringWithFormat:@"[action] enter safe mode, marker written=%d", ok]);
    if (ok) { gOwnRespringAt = CACurrentMediaTime(); DMRespring(); }   // (ours: the hook does not take the same steps, up to 1.2 s, once more, 705)
}
// Our Respring buttons (the Apple menu's, the engine switch's): the VPN warning first when a respring could hang (VPNRespring.h). Safe Mode's
// respring needs none (no tweak loads there, Aerial included).
static UIWindow *gVPNWarnWindow = nil;
// (Safe Mode's marker written: no tweak loads after this respring, Aerial included -- DMEnterSafeMode's respring, which goes through sbreload and
// so through the restart gate, is never held; a held one left the marker behind for whatever respring came next.)
static BOOL DMRespringNeedsVPNWarning(void) { return access("/var/mobile/.eksafemode", F_OK) != 0 && MSBDVPNRisk() && MSBDAerial5WillLoad(); }
static CFTimeInterval gOwnRespringAt = 0;   // (our own respring, already asked about: the restart request sbreload makes for it passes the gate)
// go: the respring itself (ours, or another's held one). otherwise (may be nil; 1.8.8.1, Clean and Respring's result): run when the respring is
// not done after all: the warning's Cancel or VPN Settings, the warning put away by a lock, or another warning already up.
static void DMRespringWarnThenOr(dispatch_block_t go, dispatch_block_t otherwise) {
    void (^close)(void) = ^{ gVPNWarnWindow.hidden = YES; gVPNWarnWindow = nil; };
    UIAlertController *a = gVPNWarnWindow ? nil : MSBDVPNRespringAlert(^{ close(); DMLog(@"[vpnwarn] respring anyway"); go(); },
                                                                       ^{ close(); DMOpenURL(MSBD_VPN_SETTINGS_URL, @"vpn settings (respring warning)"); if (otherwise) otherwise(); },
                                                                       ^{ close(); DMLog(@"[vpnwarn] cancelled"); if (otherwise) otherwise(); });
    if (!a) { if (!gVPNWarnWindow) go(); else if (otherwise) otherwise(); return; }
    DMLog([NSString stringWithFormat:@"[vpnwarn] respring held: a VPN %@ and Aerial 5.0 loads", MSBDVPNRisk() == 1 ? @"is on" : @"just went off"]);
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0);
    gVPNWarnWindow = w;
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ if (gVPNWarnWindow == w) gVPNWarnWindow = nil; if (otherwise) otherwise(); });
}
static void DMRespringWarnThen(dispatch_block_t go) { DMRespringWarnThenOr(go, nil); }
// Our Respring (the Apple menu's, the engine switch's, Finder's iCleaner panel's): first (may be nil) runs just before it is asked, otherwise (may be
// nil) when the VPN warning's answer leaves it undone (DMRespringWarnThenOr).
static void DMRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise) {
    DMRespringWarnThenOr(^{ if (first) first(); gOwnRespringAt = CACurrentMediaTime(); DMRespring(); }, otherwise);
}
static void DMRespringChecked(void) { DMRespringCheckedOr(nil, nil); }
// Every private call below is checked with respondsToSelector on the CLASS as well as the instance: calling a
// method that does not exist on this iPadOS makes SpringBoard abort (an unguarded +sharedUserAgent did exactly that).
static id DMShared(const char *className, SEL sharedSelector) {
    Class c = objc_getClass(className);
    return (c && [(id)c respondsToSelector:sharedSelector]) ? ((id (*)(id, SEL))objc_msgSend)((id)c, sharedSelector) : nil;
}
static void DMLock(void) {
    SBLockScreenManager *m = DMShared("SBLockScreenManager", @selector(sharedInstance));
    if ([m respondsToSelector:@selector(lockUIFromSource:withOptions:)]) {
        DMLog(@"[action] lock via SBLockScreenManager");
        [m lockUIFromSource:1 withOptions:nil];
        return;
    }
    SBUserAgent *ua = DMShared("SBUserAgent", @selector(sharedUserAgent));
    if ([ua respondsToSelector:@selector(lockAndDimDevice)]) {
        DMLog(@"[action] lock via SBUserAgent");
        [ua lockAndDimDevice];
        return;
    }
    DMLog(@"[action] lock: no known selector available");
}
// "Sleep": lock AND turn the screen off, like pressing the power button. (DMLock leaves the screen on, showing the
// Lock Screen.) Tries the power-button simulation first, then the user agent's lock-and-dim, and only if neither
// exists falls back to a plain lock.
static void DMSleep(void) {
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    SEL press = NSSelectorFromString(@"_simulateLockButtonPress");
    if ([sb respondsToSelector:press]) {
        DMLog(@"[action] sleep via -[SpringBoard _simulateLockButtonPress]");
        ((void (*)(id, SEL))objc_msgSend)(sb, press);
        return;
    }
    SBUserAgent *ua = DMShared("SBUserAgent", @selector(sharedUserAgent));
    if ([ua respondsToSelector:@selector(lockAndDimDevice)]) {
        DMLog(@"[action] sleep via SBUserAgent lockAndDimDevice");
        [ua lockAndDimDevice];
        return;
    }
    DMLog(@"[action] sleep: no known selector, falling back to lock");
    DMLock();
}
static void DMShutDown(void) {
    FBSSystemService *s = [objc_getClass("FBSSystemService") sharedService];
    if ([s respondsToSelector:@selector(shutdown)]) {
        DMLog(@"[action] shut down");
        [s shutdown];
    } else {
        DMLog(@"[action] shut down: -[FBSSystemService shutdown] missing");
    }
}
static void DMAbout(void) { DMOpenURL(@"prefs:root=General&path=About", @"about"); }
// itms-apps://apps.apple.com/updates (and itms-apps://itunes.apple.com/updates, macappstore://showUpdatesPage) have had no working deep link to the
// App Store's Updates tab since its iOS 13 redesign: they always land on Today instead. The account/profile avatar in its nav bar opens the real
// Updates screen (found by class name, since ax=0 and no label). The App Store is opened first (bringing it forward if already running, launching it
// otherwise), then asked several times over a few seconds: an ask before a cold launch has an active scene is not sent (DMBridgeSend), and one
// before the client scene hook is ready is ignored by UIKit.
static void DMAppStoreUpdates(void) {
    DMOpenApp(@"com.apple.AppStore");
    NSArray<NSNumber *> *delays = @[@0, @0.4, @0.8, @1.5, @2.5, @4, @6];
    for (NSNumber *d in delays) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMBridgeSend(@"com.apple.AppStore", MSBDABChanUpdates, 0, nil, nil, nil);
        });
    }
}
// Apps that cannot live in a window: games made for one screen only (Jetpack Joyride on the iPad 2 filled the whole screen inside a Zetsu window, hid
// the status bar, and a long press there led to the 00:50 Safe Mode). They always open full screen, on every engine, like Reminders under Zetsu.
// Read from the app's Info.plist (the ~ipad variant first): a fixed screen axis (landscape only, or portrait only) AND a full-screen game's flags --
// landscape-only with UIRequiresFullScreen or UIStatusBarHidden, or both of those flags. UIRequiresFullScreen alone is NOT enough: SofaScore, the App
// Store, Peacock, Duolingo and Prime Video set it and live in windows fine (surveyed on the iPad 2: this rule picks exactly its 13 full-screen games and
// Measure; WhatsApp sets none of these). Cached per app.
static BOOL DMInfoBool(NSDictionary *info, NSString *key) {
    id v = info[[key stringByAppendingString:@"~ipad"]] ?: info[key];
    return [v respondsToSelector:@selector(boolValue)] && [v boolValue];
}
static BOOL DMAppNeedsFullScreen(NSString *bundleID) {
    if (!bundleID.length) return NO;
#if DEBUG
    {   // test switch: /tmp/msb-fullscreenonly-test holding a bundle id makes that app count as full-screen-only (to see the greyed controls on an app
        // whose status bar shows; the games all hide theirs). Read at most once every 2 s.
        static NSString *testID = nil; static CFTimeInterval readAt = -10;
        if (CACurrentMediaTime() - readAt > 2.0) { readAt = CACurrentMediaTime(); testID = [[NSString stringWithContentsOfFile:@"/tmp/msb-fullscreenonly-test" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; }
        if (testID.length && [testID isEqualToString:bundleID]) return YES;
    }
#endif
    static NSMutableDictionary<NSString *, NSNumber *> *cache; static unsigned gen;
    if (!cache || gen != MSBDAppsGen()) { gen = MSBDAppsGen(); cache = [NSMutableDictionary dictionary]; }
    // The Camera app: iPadOS pauses the camera for any app that is not alone on the screen (as in Split View), so in a window it only shows black.
    // Always full screen (2026-09-26). Other apps that use the camera cannot be told apart here (a known limitation in the docs).
    // iPadOS 18 with the Stage Manager engine (1.6.0): Apple's own Stage Manager keeps the Camera running in a window (KT, A12Z 18.5, 25 Oct: the
    // picture stays live) -- the windows are Apple's there, so Camera is an ordinary window app: its green light, the Window menu's layouts and the
    // Dock menu's window rows are not greyed. Not cached: the engine can change. Aerial / Zetsu / MilkyWay4, and 15-17: full screen, as before.
    if ([bundleID isEqualToString:@"com.apple.camera"]) return !(DMSMEngine() && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18);
    NSNumber *known = cache[bundleID];
    if (known) return known.boolValue;
    NSURL *url = nil; @try { url = [DMProxyForBundle(bundleID) valueForKey:@"bundleURL"]; } @catch (id e) {}
    NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    if (!info) return NO;   // (not cached: asked again next time)
    id o = info[@"UISupportedInterfaceOrientations~ipad"] ?: info[@"UISupportedInterfaceOrientations"];
    NSArray *orients = [o isKindOfClass:[NSArray class]] ? o : @[];
    BOOL landscapeOnly = orients.count > 0, portraitOnly = orients.count > 0;
    for (id x in orients) {
        NSString *str = [x isKindOfClass:[NSString class]] ? x : @"";
        if (![str containsString:@"Landscape"]) landscapeOnly = NO;
        if (![str containsString:@"Portrait"]) portraitOnly = NO;
    }
    BOOL requiresFull = DMInfoBool(info, @"UIRequiresFullScreen"), barHidden = DMInfoBool(info, @"UIStatusBarHidden");
    // (An app made for iPad multitasking -- Slide Over / Split View: UIRequiresFullScreen off and all four orientations, like YouTube -- is always a
    // window, whether or not it hides the status bar; the rule below can only pick apps with a fixed screen axis.)
    BOOL needs = (landscapeOnly || portraitOnly) && (requiresFull || barHidden) && (landscapeOnly || (requiresFull && barHidden));
    if (DMTestFlag("/tmp/msb-nofullscreenonly")) needs = NO;   // (test switch: the old behaviour)
    cache[bundleID] = @(needs);
    DMLog([NSString stringWithFormat:@"[fullscreenonly] %@: %@ (orientations %lu, landscape only %d, portrait only %d, UIRequiresFullScreen %d, UIStatusBarHidden %d)", bundleID, needs ? @"opens full screen only" : @"can be a window", (unsigned long)orients.count, landscapeOnly, portraitOnly, requiresFull, barHidden]);
    return needs;
}
#if MSBD_EXT15
BOOL MSBExt15NeedsFullScreen(NSString *bundle) { return DMAppNeedsFullScreen(bundle); }   // (Ext15Desktop.m: the iPadOS 15 TV desktop opens these full screen on the TV)
#endif
// Whether UIRequiresFullScreen is the only one of iPadOS's conditions for a resizable app that the app's Info.plist misses (264c, review 268 F1: the
// Stage Manager engine turns SpringBoard's -isMedusaCapable NO into YES only then; MedusaRule.h MSBDMedusaFlagIsOnlyReason): 1 yes, 0 no (another
// condition fails too, or the flag is not set), -1 the Info.plist cannot be read now (F4: SpringBoard's answer kept; read again after 5 s, not at every
// question). Main thread only (the cache; the hook asks only there, F5). why: the values read (debug lines), may be NULL.
#include "MedusaRule.h"
static int DMAppMedusaFlagOnly(NSString *bundleID, NSString **why) {
    if (!bundleID.length) return -1;
    static NSMutableDictionary<NSString *, NSArray *> *cache; static unsigned gen;   // bundle -> @[answer, when read, what was read]
    if (!cache || gen != MSBDAppsGen()) { gen = MSBDAppsGen(); cache = [NSMutableDictionary dictionary]; }
    NSArray *known = cache[bundleID];
    if (known && ([known[0] intValue] >= 0 || CACurrentMediaTime() - [known[1] doubleValue] < 5.0)) { if (why) *why = known[2]; return [known[0] intValue]; }
    NSURL *url = nil; @try { url = [DMProxyForBundle(bundleID) valueForKey:@"bundleURL"]; } @catch (id e) {}
    NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    int ans = -1; NSString *read = @"Info.plist not readable";
    if ([info isKindOfClass:[NSDictionary class]]) {
        id o = info[@"UISupportedInterfaceOrientations~ipad"] ?: info[@"UISupportedInterfaceOrientations"];
        int mask = 0;
        NSDictionary *bits = @{ @"UIInterfaceOrientationPortrait": @(1 << 1), @"UIInterfaceOrientationPortraitUpsideDown": @(1 << 2),
                                @"UIInterfaceOrientationLandscapeRight": @(1 << 3), @"UIInterfaceOrientationLandscapeLeft": @(1 << 4) };
        if ([o isKindOfClass:[NSArray class]]) for (id x in (NSArray *)o) if ([x isKindOfClass:[NSString class]]) mask |= [bits[x] intValue];
        int ipad = 0;
        id fam = info[@"UIDeviceFamily"];
        if ([fam isKindOfClass:[NSArray class]]) { for (id f in (NSArray *)fam) if ([f respondsToSelector:@selector(intValue)] && [f intValue] == 2) ipad = 1; }
        else if ([fam respondsToSelector:@selector(intValue)] && [fam intValue] == 2) ipad = 1;
        int launch = 0;
        for (NSString *k in @[@"UILaunchStoryboardName~ipad", @"UILaunchStoryboardName", @"UILaunchStoryboards~ipad", @"UILaunchStoryboards", @"UILaunchScreen~ipad", @"UILaunchScreen"]) {
            id v = info[k];
            if (([v isKindOfClass:[NSString class]] && [v length]) || [v isKindOfClass:[NSDictionary class]]) launch = 1;
        }
        int requiresFull = DMInfoBool(info, @"UIRequiresFullScreen");
        id tags = info[@"SBAppTags"];
        int hidden = [tags isKindOfClass:[NSArray class]] && [(NSArray *)tags containsObject:@"hidden"];
        ans = MSBDMedusaFlagIsOnlyReason(requiresFull, mask, ipad, launch, hidden);
        read = [NSString stringWithFormat:@"UIRequiresFullScreen %d, orientations 0x%x, iPad %d, launch screen %d, hidden %d", requiresFull, mask, ipad, launch, hidden];
    }
    cache[bundleID] = @[@(ans), @(CACurrentMediaTime()), read];
    if (why) *why = read;
    return ans;
}
// Where "Settings…" goes for an app. Third-party apps (App Store, TestFlight, sideloaded, or installed
// from a .deb such as UTM) open with prefs:root=<bundle id>; if the app has no settings page Settings
// simply opens on its main screen. System apps use the identifiers Settings gives them, read from the
// System Apps list on this iPad (a tweak groups them there): the App Store is "STORE", TV is "TVAPP",
// Voice Memos is "VOICE_MEMOS", and so on.
static NSString *DMAppSettingsURL(NSString *bundleID) {
    static NSDictionary *systemSections = nil;
    if (!systemSections) systemSections = @{
        @"com.apple.AppStore": @"STORE",          @"com.apple.iBooks": @"IBOOKS",
        @"com.apple.mobilecal": @"CALENDAR",      @"com.apple.MobileAddressBook": @"CONTACTS",
        @"com.apple.facetime": @"FACETIME",       @"com.apple.gamecenter": @"GAMECENTER",
        @"com.apple.mobilemail": @"MAIL",         @"com.apple.Maps": @"MAPS",
        @"com.apple.measure": @"MEASURE",         @"com.apple.MobileSMS": @"MESSAGES",
        @"com.apple.news": @"NEWS",               @"com.apple.mobilenotes": @"NOTES",
        @"com.apple.reminders": @"REMINDERS",     @"com.apple.mobilesafari": @"SAFARI",
        @"com.apple.shortcuts": @"SHORTCUTS",     @"com.apple.stocks": @"STOCKS",
        @"com.apple.Translate": @"TRANSLATE",     @"com.apple.VoiceMemos": @"VOICE_MEMOS",
        @"com.apple.Music": @"MUSIC",             @"com.apple.tv": @"TVAPP",
    };
    NSString *section = systemSections[bundleID];
    if (section) return [NSString stringWithFormat:@"prefs:root=%@", section];
    // Any other system app (Photos, Camera, Files, Clock, Home, Podcasts ...) has no page of its own in
    // this Settings: open the System Apps list (verified) rather than dropping to General.
    id proxy = DMProxyForBundle(bundleID);
    if ([DMCall(proxy, @"applicationType") isEqualToString:@"System"]) return @"prefs:root=System%20Apps";
    return [NSString stringWithFormat:@"prefs:root=%@", bundleID];
}
static void DMOpenAppSettings(SBApplication *app) {
    NSString *bid = [app bundleIdentifier];
    if (bid) DMOpenURL(DMAppSettingsURL(bid), [NSString stringWithFormat:@"settings for %@", bid]);
}
// Force quit: the process is killed (not just its window closed). A windowed app's window goes first, then the app is terminated a moment later.
// The App Switcher's controller. iOS 15: SBMainSwitcherViewController. iOS 16 has no such class any more (so every call below silently did nothing
// there: Force Quit left the cards, the stale-card sweep never ran, DMSwitcherVisible was always NO); its SBMainSwitcherControllerCoordinator has the
// same calls (-recentAppLayouts, -_deleteAppLayoutsMatchingBundleIdentifier:, -isAnySwitcherVisible; checked live with methsearch_ on the iPad 2).
// On 16 the coordinator is taken only if SpringBoard already made it (+sharedInstanceIfExists), so no call of ours ever creates it.
static id DMSwitcherController(void) {
    Class vc = objc_getClass("SBMainSwitcherViewController");
    if (vc) return DMCall(vc, @"sharedInstance");   // iOS 15: unchanged
    Class co = objc_getClass("SBMainSwitcherControllerCoordinator");
    if (!co) return nil;
    SEL ifExists = NSSelectorFromString(@"sharedInstanceIfExists");
    if ([(id)co respondsToSelector:ifExists]) return ((id (*)(id, SEL))objc_msgSend)(co, ifExists);
    return DMCall(co, @"sharedInstance");
}
// ===== end Haptic Touch menus wait =====
// ===== Haptic Touch menus and window changes (context-menu crash prevention) ============================================================

// ---- which window engine: MilkyWay or Aerial (never both) ----
static const void *kA5ChromeKey, *kA5SeenKey;   // (tentative: defined with the Aerial 5.0 theme; used by the a5burst trigger)
// ===== end status bar classes =====
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// ---- Stage Manager as the engine (active engine below) ----
static UIWindow *DMStatusBarWindow(void);
// ---- smooth transitions ------------------------------------------------------------------------------------------
// Swapping an app between full screen and a MilkyWay window used to show the Home Screen and a pop-in. A snapshot of the
// screen ("cover") is held over the swap instead, so the change looks continuous:
//   full screen -> window: cover the screen, minimize the app behind it, open the window, then shrink the cover into
//                          the window's spot while the window fades in;
//   window -> full screen: let MilkyWay maximize the window, cover it, swap in the real full-screen app, fade the cover.
// The cover lives in the status bar window: above the app and the Home Screen, below MilkyWay's windows.
static UIView *gCover = nil;
// The cover must live in the real, upright UIStatusBarWindow (screen-sized, level 999). The in-app status bar copy lives in
// SBMainSwitcherWindow, whose bounds are portrait with the content rotated under it: a landscape snapshot put there
// comes out turned a quarter turn.
static UIWindow *DMStatusBarWindow(void) {
    for (UIWindow *w in DMAllWindows())
        if (DMSBIs(NSStringFromClass([w class]), "UIStatusBarWindow") && !w.hidden && !DMExternalScreenOf(w)) return w;   // (the iPad's: covers, the App Library and the App Switcher are its, 1.9.5.3)
    return nil;
}
static void DMCoverRemove(void) {
    [gCover.layer removeAllAnimations];
    [gCover removeFromSuperview];
    gCover = nil;
}
static void DMCoverShowFor(double hold);
static void DMCoverShow(void) { DMCoverShowFor(3.0); }
static void DMCoverShowFor(double hold) {
    DMCoverRemove();
    UIWindow *w = DMStatusBarWindow();
    UIView *snap = w ? [[UIScreen mainScreen] snapshotViewAfterScreenUpdates:NO] : nil;
    if (!snap) return;
    DMLog([NSString stringWithFormat:@"[cover] screen bounds %@, host window %@ bounds %@ transform %@, statusBarOrientation %ld, snapshot %@ %@",
           NSStringFromCGRect([UIScreen mainScreen].bounds), NSStringFromClass([w class]), NSStringFromCGRect(w.bounds), NSStringFromCGAffineTransform(w.transform),
           ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation")), NSStringFromClass([snap class]), NSStringFromCGRect(snap.frame)]);
    snap.frame = w.bounds;
    snap.userInteractionEnabled = NO;
    [w addSubview:snap];
    gCover = snap;
    UIView *mine = snap;   // whatever goes wrong, never leave a frozen screen behind
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(hold * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gCover == mine) DMCoverRemove(); });
}
static void DMCoverFadeOut(NSTimeInterval delay) {
    UIView *cover = gCover;
    if (!cover) return;
    [UIView animateWithDuration:0.28 delay:delay options:UIViewAnimationOptionCurveEaseOut animations:^{ cover.alpha = 0.0; }
                     completion:^(BOOL done) { if (gCover == cover) DMCoverRemove(); }];
}
static void DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok)) {
    if (condition()) { done(YES); return; }
    if (tries <= 0) { done(NO); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMWaitFor(condition, tries - 1, done); });
}
// ---- MilkyWay windows behind full-screen apps (watcher tail) ----
static id DMSwitcherController(void);
static NSMutableDictionary<NSString *, NSValue *> *gLastWindowFrames;   // (defined with the Window menu)
// ---- the active app: whichever is frontmost, windowed or full screen ---------------------------------------------------
static NSMutableDictionary<NSString *, NSValue *> *gLastWindowFrames;   // (defined with the Window menu)
static NSMutableDictionary<NSString *, NSValue *> *gZetsuFlexFrames;
// ---- which of a windowed app's scenes its window shows (2026-09-25) ----
static NSMutableDictionary<NSString *, NSValue *> *gZetsuFlexFrames;
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
// ---- after an unlock: wake every window's app ----
// After a respring the iPad starts on the Lock Screen even though nothing is protected. When no passcode is set there is nothing to unlock, so it opens straight to
// the Home Screen. With a passcode (or when that cannot be told) the Lock Screen stays exactly as it is.
// Setting "Skip Lock Screen After Respring" (off for new installs, kept on for updaters); read once, it only matters in SpringBoard's first seconds.
static BOOL DMSkipLockWanted(void) {
    static int cached = -1;
    if (cached >= 0) return cached;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("skipLockAfterRespring"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    cached = v && (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : CFGetTypeID(v) == CFNumberGetTypeID() && [(__bridge NSNumber *)v boolValue]);
    if (v) CFRelease(v);
    DMLog([NSString stringWithFormat:@"[lock] skip the Lock Screen after a respring: %@", cached ? @"on" : @"off"]);
    return cached;
}
static BOOL DMNoPasscodeSet(void) {
    static int cached = -1;
    static CFAbsoluteTime unsureAt = 0;   // (an unsure answer is not cached, but not asked again within 1 s: the question is synchronous, on
                                          //  SpringBoard's start path, and a slow coreauthd must not be asked over and over)
    if (cached >= 0) return cached;
    if (unsureAt > 0 && CFAbsoluteTimeGetCurrent() - unsureAt < 1.0) return NO;
    dlopen("/System/Library/Frameworks/LocalAuthentication.framework/LocalAuthentication", RTLD_LAZY);
    Class c = NSClassFromString(@"LAContext");
    if (!c) return NO;
    id ctx = [[c alloc] init]; NSError *err = nil;
    if (![ctx respondsToSelector:NSSelectorFromString(@"canEvaluatePolicy:error:")]) return NO;
    BOOL can = ((BOOL (*)(id, SEL, long, NSError **))objc_msgSend)(ctx, NSSelectorFromString(@"canEvaluatePolicy:error:"), 2 /* device owner authentication: a passcode or biometrics */, &err);
    if (!can && !(err && err.code == -5)) { unsureAt = CFAbsoluteTimeGetCurrent(); return NO; }   // (not certain: the Lock Screen stays, and the question is asked again later)
    cached = (!can && err && err.code == -5 /* LAErrorPasscodeNotSet */) ? 1 : 0;
    DMLog([NSString stringWithFormat:@"[lock] passcode set: %@ (can evaluate %d, error %ld)", cached ? @"no" : @"yes or unknown", can, (long)err.code]);
    return cached;
}
static BOOL DMLockUp(id mgr) { SEL sel = NSSelectorFromString(@"isUILocked"); return [mgr respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(mgr, sel); }
// mode 1: unlockUIFromSource:, 2: an unlock request through the manager, 3: startUIUnlockFromSource:, 4: request with force-alert off and no biometrics
// Every private selector is checked first; one missing (another iPadOS build) and nothing is called: the Lock Screen simply stays.
static BOOL DMTryUnlock(id mgr, int mode, int n) {
    if (mode == 1 || mode == 3) {
        SEL sel = NSSelectorFromString(mode == 1 ? @"unlockUIFromSource:withOptions:" : @"startUIUnlockFromSource:withOptions:");
        if (![mgr respondsToSelector:sel]) return NO;
        ((void (*)(id, SEL, int, id))objc_msgSend)(mgr, sel, n, nil);
        return YES;
    }
    Class rc = NSClassFromString(@"SBLockScreenUnlockRequest");
    SEL unlock = NSSelectorFromString(@"_unlockWithRequest:cancelPendingRequests:completion:");
    if (!rc || ![mgr respondsToSelector:unlock]) return NO;
    for (NSString *setter in @[@"setSource:", @"setIntent:", @"setName:", @"setWantsBiometricPresentation:", @"setForceAlertAuthenticationUI:"])
        if (![rc instancesRespondToSelector:NSSelectorFromString(setter)]) { DMLog([NSString stringWithFormat:@"[lock] SBLockScreenUnlockRequest has no -%@ here: the Lock Screen stays", setter]); return NO; }
    id req = [[rc alloc] init];
    if (!req) return NO;
    ((void (*)(id, SEL, long))objc_msgSend)(req, NSSelectorFromString(@"setSource:"), n);
    ((void (*)(id, SEL, long))objc_msgSend)(req, NSSelectorFromString(@"setIntent:"), mode == 4 ? 0 : 1);
    ((void (*)(id, SEL, id))objc_msgSend)(req, NSSelectorFromString(@"setName:"), @"MacStatusBar");
    ((void (*)(id, SEL, BOOL))objc_msgSend)(req, NSSelectorFromString(@"setWantsBiometricPresentation:"), NO);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(req, NSSelectorFromString(@"setForceAlertAuthenticationUI:"), NO);
    ((void (*)(id, SEL, id, BOOL, id))objc_msgSend)(mgr, unlock, req, YES, nil);
    return YES;
}
// The way that does not even show the Lock Screen: SpringBoard has its own "do not lock after a crash / respring" switch (the NoPassAfterRespring tweak flips it
// too). Only when there is no passcode; with a passcode SpringBoard's own answer stands. If that early answer cannot be told, DMSkipLockAfterRespring below
// opens the Lock Screen a moment later. (Its own group: the stock status bar keeps it, see StockBar.h.)
#if DEBUG
static BOOL gDMBarForceLockedOnce = NO;   // (debug, "k5lockonce": the next layouts take the locked look although unlocked -- a Lock Screen moment's layout)
#endif
#include "BarUnlock.h"
static void DMBarCoverLeaving(void) {
    dispatch_async(dispatch_get_main_queue(), ^{   // (after SpringBoard's own preparation of the transition)
        // (the user back after the screen was off: the windows' follow-ups start now, as the Cover Sheet starts to leave -- BarUnlock.h
        //  MSBDBackCueAtCoverLeave; debug /tmp/msb-nocoverback: as before 1.7.4, the watcher alone. The screen's state is SpringBoard's own
        //  backlight: the "screen blanked" notification that sets gDMScreenOff came 11 ms AFTER this on the M1's wake, so the cue never ran.)
        id backlight = DMSBManager("SBBacklightController"); SEL isOn = NSSelectorFromString(@"screenIsOn");
        BOOL screenOff = [backlight respondsToSelector:isOn] ? !((BOOL (*)(id, SEL))objc_msgSend)(backlight, isOn) : gDMScreenOff;
        if (MSBDBackCueAtCoverLeave(gDMOffSinceBack, screenOff, DMLockUp(DMSBManager("SBLockScreenManager"))) && !DMTestFlag("/tmp/msb-nocoverback")) {
            DMLog(@"[lock] back after the screen was off: the Cover Sheet starts to leave -- the unlock's window follow-ups run");
            DMBackAfterScreenOff(@"the Cover Sheet leaving", 0.4);
        } else if (gDMOffSinceBack) DMLog([NSString stringWithFormat:@"[lock] the Cover Sheet starts to leave after the screen was off, follow-ups not now (screen off %d, locked %d)", screenOff, DMLockUp(DMSBManager("SBLockScreenManager"))]);
        if (DMBarLockedNow()) return;
        for (UIView *fg in gCopies.allObjects) { [fg setNeedsLayout]; if (fg.window && !fg.window.hidden) [fg layoutIfNeeded]; }
        DMRelayoutUnattachedBars(@"the Cover Sheet starts to leave");
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog(@"[lock] the Cover Sheet starts to leave: the status bars laid out unlocked now");
    });
}
// Locked or the Cover Sheet down: the traffic lights and menu titles of every status bar copy go at once, not only at its next layout -- a copy
// behind the locked screen may not lay out again before it shows (iPad 2, 2026-09-26: Settings' lights on the Lock Screen after the Apple menu's
// Lock Screen / Sleep). Unlocking brings them back with the normal layout.
static void DMHideAppBarItemsOf(UIView *fg) {   // (one copy: its traffic lights and menu titles hidden)
    static const void *keys[] = { &kLightsKey, &kAppLabelKey, &kAppButtonKey, &kAppPillKey, &kEditLabelKey, &kEditButtonKey, &kEditPillKey,
        &kGoLabelKey, &kGoButtonKey, &kGoPillKey, &kWinLabelKey, &kWinButtonKey, &kWinPillKey, &kDispLabelKey, &kDispButtonKey, &kDispPillKey, &kAudioLabelKey, &kAudioButtonKey, &kAudioPillKey,
        &kFileLabelKey, &kFileButtonKey, &kFilePillKey, &kViewLabelKey, &kViewButtonKey, &kViewPillKey,
        &kStripPrevIconKey, &kStripPrevButtonKey, &kStripNextIconKey, &kStripNextButtonKey };   // (the strip's chevrons: MenuStrip.h)
    for (size_t i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) ((UIView *)objc_getAssociatedObject(fg, *(const void **)keys[i])).hidden = YES;
    const void *am[] = { DM_AM_LABELS, DM_AM_BUTTONS, DM_AM_PILLS };   // (the app's own menus' titles: AppMenus.h)
    for (size_t i = 0; i < sizeof(am) / sizeof(am[0]); i++) ((UIView *)objc_getAssociatedObject(fg, am[i])).hidden = YES;
}
// ---- Window Size (Settings > Windows & Multitasking, 1.8.0 item 4, KT 2 Nov): the size a new window opens at, on every engine ----
static NSMutableDictionary<NSString *, NSValue *> *gLastWindowFrames;   // app -> where its window last was (until the app quits)
// ---- resize-corner grip: a small, non-interactive hint that a window's corner can be dragged to resize it ----
// ---- remembered window positions ------------------------------------------------------------------------------------------
static void DMDesktopAreaChanged(void);
// ---- the keyboard / microphone pill ----
// ---- click a window to bring it to the front (like on a Mac) ----------------------------------------------------------------------------------
// ---- windows survive a respring -------------------------------------------------------------------------------------------------------------
static void DMDesktopTypingSwitcherEvent(long long mode);   // (Desktop.h: ... and ends the desktop's typing, as the Mac Switcher's open does, 1.8.8.3)
// ---- launching an app that already has a window shows that window (either engine) ----
// ---- the menu window ----
// Our own Control Center's Mac tiles (CCTiles.h, after CCPanel.h, 1.8.0 P3): what the menus' code, the panel and the screen going off tell them,
// and the Audio menu's rows they show on their Sound page (below).
// ===== App Switcher stale-card cleanup ======================================
// ===== Finder + Edit menus ====================================================

static void DMAMCmdTabAppsForward(void) { MSBDActMonCmdTabAppsForward(); }
#import "MSBDSystemMenusClasses.h"   // (the Wi-Fi menu's rows and the Live Activity pill, M05: after DMRow and DMAXButton, before CCTiles.h)
static void DMNoteOwnPasteboardCopy(void) { MSBDNativeNoteOwnPasteboardCopy(); }
@interface DMActivityMonitorWindow : DMNativeWindow <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
- (void)dm_focusSearch;
#if DEBUG
- (void)dm_raceTest:(NSInteger)k;
#endif
@end
#define kMemMenuTextKey (MSBDMemoryMenuTextKey())
#define kMemMenuIconKey (MSBDMemoryMenuIconKey())
#define kMemMenuButtonKey (MSBDMemoryMenuButtonKey())
static inline CGFloat DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *barFont, CGFloat k) { return MSBDMemoryMonitorLayoutIcon(fg, left, midY, barFont, k); }
// M12 MSBDDesktopNotes.m interfaces & sibling shims (keeps NativeWindow.h, Finder.h, DriveEject.h, DockTrash.h, MacSwitcher*.h, RecentStrip.h, LightMagnify.h untouched)
@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@end
@interface DMDesktop : UIView
- (void)dm_placeAgain;
- (void)dm_touchBegan:(UITouch *)t;
- (void)dm_event:(UIEvent *)e;
- (BOOL)dm_hasKeys;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)dm_cleanUp;
#if DEBUG
- (void)dm_debug:(NSString *)spec;
#endif
@end
#define gDesktop (MSBDDesktopForDisplay(nil))
static void DMDesktopTypingSwitcherEvent(long long mode) { MSBDDesktopTypingSwitcherEvent(mode); }
static BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen) { return MSBDDesktopTypingTakes(sp, screen); }
static BOOL DMDesktopShownAtScreen(CGPoint sp) { return MSBDDesktopShownAtScreen(sp); }
static CGFloat DMDesktopWindowLevel(void) { return MSBDDesktopWindowLevel(); }
static BOOL DMDesktopHasKeysNow(void) { return MSBDDesktopHasKeysNow(); }
static void DMDesktopYieldKeys(void) { MSBDDesktopYieldKeys(); }
static BOOL DMDesktopPointerTouch(UITouch *t, UIEvent *e) { return MSBDDesktopPointerTouch(t, e); }
static NSString *DMDesktopFolderAt(CGPoint sp, UIView **icon) { return MSBDDesktopFolderAt(sp, icon); }
static void DMDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) { MSBDDesktopTakeDrop(d, sp, dest, ontoFolderIcon); }
static void DMKeyboardDockWatch(void) { MSBDKeyboardDockWatch(); }
static UIView *DMDesktopFindPageOne(void) { return MSBDDesktopFindPageOne(); }
static void DMDesktopApplyPref(void) { MSBDDesktopApplyPref(); }
static void DMDesktopTick(void) { MSBDDesktopTick(); }
static void DMDesktopTypingEnd(NSString *why) { MSBDDesktopEndTyping(why); }
static void DMDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) { MSBDDeskVolDrivesChanged(drives, first); }
static BOOL DMDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) { return MSBDDeskVolShowGetInfo(it, win); }
static void DMDeskVolNoteExpectedEject(NSString *root) { MSBDDeskVolNoteExpectedEject(root); }
static BOOL DMDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) { return MSBDDeskVolConfirmMultiPartitionEject(root, name, proceed); }
static void DMDeskVolEjectStateChanged(void) { MSBDDeskVolEjectStateChanged(); }
static void DMStickyPutBack(NSString *path, void (^done)(NSError *e)) { MSBDStickyPutBack(path, done); }
static void DMStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) { MSBDStickyUndoTrash(pairs, window); }
static void DMWPBarBackdropTick(void) { MSBDWallpaperBarBackdropTick(); }
static BOOL DMWPBarBackdrop(UIView *fg, MSBDWPTop *top) { return MSBDWallpaperBarBackdrop(fg, top); }
static UIImageView *DMWPDesktopPictureView(void) { return MSBDWallpaperDesktopPictureView(); }
static void DMLockFirstPageApplyPref(void) { MSBDLockFirstPageApplyPref(); }
#if DEBUG
static BOOL DMLockFirstPageTrigger(NSString *cmd) { return MSBDLockFirstPageTrigger(cmd); }
static NSString *DMStickyAXDumpValue(UIView *v) { return MSBDStickyAXDumpValue(v); }
#endif
static void DMDesktopAreaChanged(void) { MSBDDesktopAreaChanged(nil); }
#if DEBUG
static inline void DMActivityMonitorOpen(void) { MSBDActivityMonitorOpen(); }
static inline void DMAMDebugTrigger(NSString *cmd) { MSBDActMonDebugTrigger(cmd); }
static inline void DMActMonProbe(void) { MSBDActMonProbe(); }
static inline void DMALGalleryDump(void) { MSBDAppLibraryGalleryDump(); }
#endif
// (every tick: the native windows' level follows the engine's window layer, which moves; after a turn they are kept inside the new desktop)
static void DMNativeTick(void) {
    if (MSBDDockLevelHasReason(@"smKeyboard") && !DMSMFree()) DMSMSyncKeyboardDockLevel();
    DMDesktopTick();   // (the desktop: on page 1 while wanted, out of the way in jiggle mode)
    DMWPTick();        // (the desktop picture: behind page 1 while one is chosen -- DesktopWallpaper.h)
    DMWPBarBackdropTick();   // (what the menu bar is over: the bars laid out again when it changes -- DesktopWallpaper.h, 1.8.7.5)
    MSBDKeysLockSync();   // (the Lock Screen or the Cover Sheet shows: no key is ours, 1.9.5.2)
    if (gNativeFocusLock && !DMNativeActiveApp()) DMNativeFocus(NO);   // (safety net: the keyboard lock is only ever held while a native window is active)
#if MSBD_EXT15
    if (DM_DISPDESK) MSBDSceneDeskTick();   // (our desktop on an external display with Stage Manager)
#endif
    if (!gNativeLayer || gNativeLayer.hidden) return;
    {   // (the App Library, a Home Screen icon menu or the App Switcher takes over the screen: the native windows fade out of its way, like the
        //  engines' windows (DMSyncWindowFade) -- Finder stayed over the App Library, 30 Sep -- and come back when it is gone)
        BOOL away = DMLibraryVisible() || gHomeMenuOpen || DMHomeFolderShowing() || DMSwitcherVisible() || MSBDGuidedAccessActive();   // (and a Guided Access session: 1.3.7, audit M-7;
                                                                                                                                          //  a Home Screen folder: 1.7.9)
        if (away != gNativeAway) {
            gNativeAway = away;
            if (away && gNativeActive) DMNativeSetActive(nil);
            gNativeRotator.userInteractionEnabled = !away;
            if (gNativePinnedRotator) gNativePinnedRotator.userInteractionEnabled = !away;
            if (!away) DMWindowPinSyncNative();
            DMNativeSyncTextEffectsLevel();
            [UIView animateWithDuration:away ? 0.16 : 0.22 delay:0 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState
                             animations:^{
                                 gNativeRotator.alpha = away ? 0.0 : 1.0;
                                 if (gNativePinnedRotator) gNativePinnedRotator.alpha = away ? 0.0 : 1.0;
                             } completion:^(BOOL fin) {
                                 if (gNativeAway) DMWindowPinSyncNative();
                             }];
            DMLog([NSString stringWithFormat:@"[native] %@", away ? (MSBDGuidedAccessActive() ? @"Guided Access: native windows faded out" : @"App Library / App Switcher / a Home Screen menu or folder up: native windows faded out") : @"back: native windows shown"]);
        }
    }
    // (an app came to the front some other way than a touch -- opened from the Dock, a menu, a link --: the native windows step back, as on a Mac.
    //  Only an app OTHER than the one in front when the native window became active counts: the watcher's first look took the app that was
    //  already in front for a new one and sent Finder back 55 ms after it opened -- M1 30 Sep 13:33; a front app flickering through nil and back
    //  (the Dock, the App Switcher) is no change either)
    SBApplication *fa = DMActiveApp();
    NSString *front = [fa bundleIdentifier];
    if (gNativeActive && front.length && gNativeFrontAtActivation && ![front isEqualToString:gNativeFrontAtActivation] && CACurrentMediaTime() - gNativeActivatedAt > 0.4) {
        // (the app that was in front went away -- quit by us (the red light, Force Quit, Activity Monitor's Quit), or ended --: the one in front now
        //  came there by itself, not by the user's choice, and the native window stays active over it, as a Mac's active app does when the app
        //  behind it quits. Activity Monitor went behind the windows after its own Quit of the app in front: M1 15.6.1, Aerial, 29 Oct)
        NSString *was = gNativeFrontAtActivation;
        if (was.length && (DMAppQuitRecently(was) || DMAppJustExited(was) || ![DMLiveRunningBundleIDs() containsObject:was])) {
            DMLog([NSString stringWithFormat:@"[native] %@ is in front now because %@ went away: the native window stays active", front, was]);
            gNativeFrontAtActivation = front;
        } else {
            DMLog([NSString stringWithFormat:@"[native] %@ came to the front (was %@): native windows inactive", front, gNativeFrontAtActivation]);
            DMNativeSetActive(nil);
        }
    }
    static CGSize last; static long lastOrientation;
    CGSize now = [UIScreen mainScreen].bounds.size;
    long orientationNow = DMRealInterfaceOrientation();
    // (backup: the layer's own layout pass does the turn. A turn to the other landscape (3 <-> 4) or upside down keeps the screen's size, and on
    //  iPadOS 16 a layer that keeps its own shape gets no layout pass then: its container kept the old half turn and the windows in it showed
    //  upside down -- iPadOS 16.7.7, Finder after 3 -> 4, 4 Dec, GitHub #22's round. The orientation counts too.)
    if (!CGSizeEqualToSize(now, last) || orientationNow != lastOrientation) {
        last = now; lastOrientation = orientationNow;
        [gNativeLayer setNeedsLayout]; if (gNativePinnedLayer && !gNativePinnedLayer.hidden) [gNativePinnedLayer setNeedsLayout];
    }
    DMNativeApplyLevel();
}
// Guided Access (1.3.7, audit M-7). A session keeps the iPad in one app. SpringBoard's own ways out are Guided Access's to stop (GAXSpringboardServer: app and URL opens, Spotlight, the
// Dock, the switcher, icon launches...), ours are not, so while a session runs: an open menu, dialog or panel closes and no other opens (DMGARefuses),
// every set of traffic lights takes no touches, the native windows (Finder) and the desktop step aside as for the App Library (DMNativeTick,
// -[DMDesktop dm_tick]), the Downloads panel goes (dock/Downloads.m), alerts wait (common/AlertQueue.h), and the windows of the window engines that
// are not the session's app are put away -- Guided Access limits SpringBoard's own layout to that app in the same way, but knows nothing of Aerial,
// MilkyWay or Zetsu windows, whose apps a touch would reach. Everything is given back as it was when the session ends. The state is SpringBoard's own
// (common/GuidedAccess.h), seen by its notification at once and by the watcher (5 Hz) as a safety net.
static BOOL gGAApplied = NO;
static NSString *gGASessionBundle = nil;   // the app the session keeps the iPad in (the active app when it started)
static const void *kGAWindowAlphaKey = &kGAWindowAlphaKey, *kGAWindowTouchKey = &kGAWindowTouchKey;   // (a window put away: what it was before)
static void DMGAWindowsApply(BOOL active) {
    for (UIView *st in DMAerialStages()) {   // (every engine's windows: Aerial's stages, MilkyWay's and Zetsu's windows)
        NSString *b = DMStageBundle(st);
        BOOL away = active && gGASessionBundle.length && b.length && ![b isEqualToString:gGASessionBundle];
        NSNumber *alphaWas = objc_getAssociatedObject(st, kGAWindowAlphaKey);
        if (away && !alphaWas) {
            MSBDGenieCut(st);   // (on its way into the Dock or out of it: its animation went on drawing it over the session, 701)
            objc_setAssociatedObject(st, kGAWindowAlphaKey, @(st.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(st, kGAWindowTouchKey, @(st.userInteractionEnabled), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            st.alpha = 0.0; st.userInteractionEnabled = NO;   // (fully transparent: the render server sends it no touches either)
            DMLog([NSString stringWithFormat:@"[guided] the window of %@ is put away for the session", b]);
        } else if (away && (st.alpha > 0.0 || st.userInteractionEnabled)) {
            st.alpha = 0.0; st.userInteractionEnabled = NO;   // (its engine showed it again meanwhile: away while the session runs)
        } else if (!away && alphaWas) {
            st.alpha = alphaWas.doubleValue; st.userInteractionEnabled = [objc_getAssociatedObject(st, kGAWindowTouchKey) boolValue];
            objc_setAssociatedObject(st, kGAWindowAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(st, kGAWindowTouchKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            DMLog([NSString stringWithFormat:@"[guided] the window of %@ is back", b]);
        }
    }
}
// The app the session keeps the iPad in: Guided Access's own answer (GAXSpringboard, SpringBoard's part of it, told by backboardd), else SpringBoard's
// frontmost app (the one accessibility asks for), else the active app as our menu bar sees it.
static NSString *DMGASessionApp(void) {
    Class g = objc_getClass("GAXSpringboard");
    SEL shared = NSSelectorFromString(@"sharedInstanceIfExists"), front = NSSelectorFromString(@"frontmostAppIdentifier");
    id gax = (g && [g respondsToSelector:shared]) ? ((id (*)(id, SEL))objc_msgSend)((id)g, shared) : nil;
    id b = (gax && [gax respondsToSelector:front]) ? ((id (*)(id, SEL))objc_msgSend)(gax, front) : nil;
    if ([b isKindOfClass:[NSString class]] && [(NSString *)b length]) return b;
    return [DMFrontApp() bundleIdentifier] ?: [DMActiveApp() bundleIdentifier];
}
static void DMGuidedAccessChanged(BOOL active) {
    if (active == gGAApplied) {   // (the session goes on: its app as Guided Access knows it by now, and windows the engine showed again put back away)
        if (!active) return;
        NSString *app = DMGASessionApp();
        if (app.length && ![app isEqualToString:gGASessionBundle]) { DMLog([NSString stringWithFormat:@"[guided] the session's app is %@", app]); gGASessionBundle = [app copy]; }
        if (DMActiveEngine() != DMEngineNone) DMGAWindowsApply(YES);
        return;
    }
    DM_FEATURE_MARK("guided-access-stand-aside");
    gGAApplied = active;
    if (active) {
        gGASessionBundle = [DMGASessionApp() copy];
        DMLog([NSString stringWithFormat:@"[guided] Guided Access started (%@): our menus, windows, desktop and traffic lights step aside", gGASessionBundle ?: @"no app known"]);
        if (gOverlay) DMOverlayEscape(nil);   // (a menu, dialog, panel or the Today View: closed, a question answered as its Cancel / Esc answers)
        if (DMMSWIsOpen()) DMMSWClose(nil, YES);   // (the Mac Switcher's view too: no other desktop or window while the session runs -- MacSwitcher.h)
        DMDispPanelClose(@"Guided Access began");   // (a display's Display Settings panel: it holds the keyboard)
    } else DMLog(@"[guided] Guided Access ended: everything is given back");
    DMCSFrontChanged();   // (Custom Shortcuts: the apps leave the session's app its keys, and take them again after it)
    DMQuitPublishCmdQYours();   // (... and Command-Q)
    gGALightsInert = active;
    for (DMLightGroup *g in gLightGroups.allObjects) DMGALightsContainerInert(g.container, active);
    if (DMActiveEngine() != DMEngineNone || !active) DMGAWindowsApply(active);
    if (!active) gGASessionBundle = nil;
    DMNativeTick();   // (the native windows and the desktop follow at once: they read the state themselves)
}
static void DMWatchGuidedAccess(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ MSBDGuidedAccessObserve(^{ DMGuidedAccessChanged(MSBDGuidedAccessActive()); }); });
    BOOL active = MSBDGuidedAccessActive();
    if (active || gGAApplied) DMGuidedAccessChanged(active);
}
// "Window": sizes and places for the active app (a MilkyWay window, or a full-screen app that is turned into one).
// ---- Home Minimizes Windows (1.7.9; the switch: gHomeMinimizes, above DMMinimize) ----
// ===== preferences (Settings > Mac Status Bar) ===============================
static const void *kDotsTouchOffKey = &kDotsTouchOffKey, *kDotsHolderKey = &kDotsHolderKey;   // (touches taken off by us; 17+: holds the dots view)
// ---- Today View section tail (preferences below) ----
// The time in the user's own 12/24 hour style, with seconds unless turned off ("6:09:35 PM" or "6:09 PM").
// ===== end status bar crossfade =====
// ---- one clock while two status bars crossfade ----
// Aerial 5.0: the rest of what the 3.0 hooks did, done from outside on the same tick (no Aerial class is hooked or subclassed):
//  - a new window: the full-screen guard is lifted, the windows come forward over a full-screen app, and once the app is attached the window is
//    cascaded / tiled (Fit to Window) exactly like on 3.0 (-initWithBundleID: / -layoutSubviews hooks there);
//  - an empty leftover content view Aerial leaves over a re-hosted app is hidden (-didAddSubview: hook there);
//  - a drag or resize by hand is seen through Aerial's own gesture recognizers' state (read only) and, when it ends, the new place is remembered,
//    the window leaves the tiling group and the window state is saved (-handlePan: / -handleResizeBR: hooks there);
//  - Aerial's window layer is kept at our level (it resets it to 1033; -setWindowLevel: hook there);
//  - a window that goes away (closed from Aerial's own menu, too) gives its app the full screen back (+closeAerialForBundle: hook there).
static const void *kA5SeenKey = &kA5SeenKey, *kA5AttachedKey = &kA5AttachedKey, *kA5GestureKey = &kA5GestureKey;
static NSMutableSet<NSString *> *gA5Bundles;
// Aerial 5.0: our Mac window look, applied from outside on every tick (and a few quick extra passes right after a window appears). Nothing of
// Aerial's is replaced: its frosted frame is hidden and a plain view of ours (the "chrome": title-strip colour, rounded outline) sits behind
// everything at index 0; the app's holder gets the system base colour instead of white; Aerial's "..." menu and its white handles are hidden
// (the handles stay touchable at alpha 0.011, with our small grips drawn where the resizing corners are); a Mac-like shadow goes on the window.
// Every property is only written when it differs, so a pass that finds everything in place changes nothing (no flicker from re-asserting).
static const void *kA5RimKey = &kA5RimKey;
static const void *kA5ChromeKey = &kA5ChromeKey, *kA5GripBLKey = &kA5GripBLKey, *kA5GripBRKey = &kA5GripBRKey, *kA5VeilKey = &kA5VeilKey;
static int gA5Rewrites = 0;   // how often a styled window had to be styled again (Aerial re-applying its own look): logged once a minute
static void DMA5Set(UIView *v, BOOL hidden, CGFloat alpha) { if (v.hidden != hidden || fabs(v.alpha - alpha) > 0.001) gA5Rewrites++; if (v.hidden != hidden) v.hidden = hidden; if (fabs(v.alpha - alpha) > 0.001) v.alpha = alpha; }
// Is our view (the lights) covered by something the user could actually see? Aerial's layout pass puts its own hidden "..." button and its near-transparent
// grips back above our views each time; raising ours over them on every tick re-ran Aerial's layout, which re-sent the app its scene settings: a fight at
// tick rate that woke every windowed app ~4 times a second (iPad 2: [scene-upd] every 0.26 s per window, traced to these raises). Only a visible view
// (alpha > 0.05) above ours that overlaps it counts.
static BOOL DMA5ViewCovered(UIView *stage, UIView *v) {
    NSArray<UIView *> *subs = stage.subviews;
    NSUInteger at = [subs indexOfObjectIdenticalTo:v];
    for (NSUInteger i = (at == NSNotFound ? 0 : at + 1); i < subs.count; i++)
        if (!subs[i].hidden && subs[i].alpha > 0.05 && CGRectIntersectsRect(subs[i].frame, v.frame)) return YES;
    return NO;
}
// ---- Welcome (2026-09-25): a one-time alert after a FIRST install ------------------------------------------------------------------------------
static UIWindow *gWelcomeWindow;
// For the crash guard's notice (loader/CrashNotice.m, which has no hooks): YES while the welcome alert's checks say "not now" (a menu or alert of
// ours, an app or window in front, Control Center, ...), or the welcome alert itself is up.
__attribute__((visibility("default"))) BOOL MSBDHomeScreenBusy(void) {
    return gWelcomeWindow != nil || DMWelcomeBlocker() != nil;
}
// ---- Stage Manager engine notice (tick below) ----
// ===== end pointer pull =====

// ===== end auto-hiding status bar ================================================================================================================
// ===== FrontBoard's scene monitor released without being invalidated =============================================================================
// ===== end of the start-up code moved to MSBDCoreInit.x =====
#include "../common/Diag.h"
// ---- MSBDCore* hidden cross-TU bridge getters consumed by MSBDSystemUtilities.m (M14) ----
MSBD_INTERNAL void MSBDCoreLog(NSString *line) { DMLog(line); }
MSBD_INTERNAL BOOL MSBDCoreTestFlag(const char *path) { return DMTestFlag(path); }
MSBD_INTERNAL BOOL MSBDCoreIsScreenOff(void) { return gDMScreenOff; }
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t) { DMGateTimer(t); }
MSBD_INTERNAL BOOL MSBDCoreStockBarSwitch(void) { return DMStockBarSwitch(); }
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL void MSBDCoreLockScreen(void) { DMLock(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreBarCopies(void) { return gCopies.allObjects; }
MSBD_INTERNAL UIColor *MSBDCoreStatusTextColor(void) { return gStatusTextColor; }
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg) { return DMBarCopyHeight(fg); }
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v) { return DMBarRTL(v); }
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r) { return DMBarRect(fg, rtl, r); }
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void) { return DMButtonPointerEffects(); }
MSBD_INTERNAL int MSBDCoreMenuSize(void) { return DMMenuSize(); }
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void) { return DMMenuTextPt(); }
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void) { return DMRowsHostLocked(); }
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn) { return DMTitleTapWithMenuOpen(btn); }
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL void MSBDCoreCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void) { return gOverlay; }
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { DMPresentMenu(btn, labelKey, pillKey, items); }
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void) { return gMenuWindow; }
MSBD_INTERNAL void MSBDCoreCreateMenuWindow(void) { DMCreateMenuWindow(); }
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) { DMShowConfirm(host, title, message, confirmTitle, destructive, confirm); }
MSBD_INTERNAL void MSBDCoreShowForceQuitList(UIView *host) { DMShowForceQuitList(host); }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL SBApplication *MSBDCoreForceQuitTargetApp(void) { return DMForceQuitTargetApp(); }
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void) { return DMUserRunningApps(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL BOOL MSBDCoreWasAppOpenedByUser(NSString *bundleID) { return bundleID && [gAppsInFrontSinceStart containsObject:bundleID]; }
MSBD_INTERNAL int MSBDCoreAppPid(NSString *bundleID) { return DMAppPid(bundleID); }
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app) { return DMPidForApp(app); }
MSBD_INTERNAL SBApplication *MSBDCoreAppForOrphanPid(int pid) { return DMQuitOrphanAppForPid(pid); }
MSBD_INTERNAL void MSBDCoreForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL void MSBDCoreQuitPurgeFromCmdTab(NSString *bundleID) { DMQuitPurgeFromCmdTab(bundleID); }
MSBD_INTERNAL id MSBDCoreCmdTabSelectedItem(id vc) { return DMCmdTabSelectedItem(vc); }
MSBD_INTERNAL BOOL MSBDCoreFullScreenAppInFront(void) { return DMFullScreenAppInFront(); }
MSBD_INTERNAL void MSBDCoreMinimize(void) { DMMinimize(); }
MSBD_INTERNAL NSUInteger MSBDCoreMinimizeAllWindowsOn(UIScreen *screen) { return DMMinimizeAllWindowsOn(screen); }
MSBD_INTERNAL BOOL MSBDCoreSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL BOOL MSBDCoreSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL BOOL MSBDCoreSwitcherVisible(void) { return DMSwitcherVisible(); }
MSBD_INTERNAL CFTimeInterval MSBDCoreSwitcherEventAt(void) { return gSwitcherEventAt; }
MSBD_INTERNAL BOOL MSBDCoreLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL NSString *MSBDCoreLibraryShowCall(BOOL up) { return DMLibraryShowCall(up); }
MSBD_INTERNAL int MSBDCoreActiveEngine(void) { return (int)DMActiveEngine(); }
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL NSString *MSBDCoreStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL BOOL MSBDCoreStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL BOOL MSBDCoreStageIsClosing(UIView *stage) { return stage && [objc_getAssociatedObject(stage, kStageClosingKey) boolValue]; }
MSBD_INTERNAL BOOL MSBDCoreStageIsHidden(UIView *stage) { return stage && [objc_getAssociatedObject(stage, kStageHiddenKey) boolValue]; }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreZetsuAllWindows(void) { return DMZetsuAllWindows(); }
MSBD_INTERNAL NSString *MSBDCoreZetsuWindowBundle(UIWindow *w) { return DMZetsuWindowBundle(w); }
MSBD_INTERNAL BOOL MSBDCoreSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL BOOL MSBDCoreSMWorkspaceBusy(void) { return DMSMWorkspaceBusy(); }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreSMMinimizedSet(void) { return DMSMMinimizedSet(); }
MSBD_INTERNAL void MSBDCoreSMBringToFront(NSString *key) { DMSMBringToFront(key); }
MSBD_INTERNAL NSString *MSBDCoreSMKeyBundle(NSString *key) { return DMSMKeyBundle(key); }
MSBD_INTERNAL BOOL MSBDCoreSMKeyIsApp(NSString *key) { return DMSMKeyIsApp(key); }
MSBD_INTERNAL BOOL MSBDCoreIsFinderOn(void) { return gFinderOn; }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void) { return gNativeWindows; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveWindow(void) { return gNativeActive; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveApp(void) { return DMNativeActiveApp(); }
MSBD_INTERNAL void MSBDCoreNativeStepBack(NSString *why) { DMNativeStepBack(why); }
MSBD_INTERNAL BOOL MSBDCoreNativeWindowKeys(DMNativeWindow *w, UIKey *key) { return DMNativeWindowKeys(w, key); }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreFinderHiddenApps(void) { return DMFinderHiddenApps(); }
MSBD_INTERNAL NSString *MSBDCoreFinderOnMyIPad(void) { return DMFinderOnMyIPad(); }
MSBD_INTERNAL void MSBDCoreFinderOpen(NSString *path, BOOL newWindow) { DMFinderOpen(path, newWindow); }
MSBD_INTERNAL NSString *MSBDCoreFinderNorm(NSString *p) { return DMFinderNorm(p); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreFinderAppFoldersScan(void) { return DMFinderAppFoldersScan(); }
MSBD_INTERNAL NSString *MSBDCoreMSWBareTypes(const char *enc) { return DMMSWBareTypes(enc); }
MSBD_INTERNAL BOOL MSBDCoreMSWHasMethod(Class c, NSString *sel, NSString *types) { return DMMSWHasMethod(c, sel, types); }
MSBD_INTERNAL NSString *MSBDCoreMSWAppName(NSString *bundle) { return DMMSWAppName(bundle); }
MSBD_INTERNAL BOOL MSBDCoreMSWForMain(void) { return DMMSWForMain(); }
MSBD_INTERNAL BOOL MSBDCoreMSWMulti(void) { return DMMSWMulti(); }
MSBD_INTERNAL NSArray<NSNumber *> *MSBDCoreMSWDesks(void) { return gMSWDesks; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWCur(void) { return gMSWCur; }
MSBD_INTERNAL NSInteger MSBDCoreMSWCurId(void) { return DMMSWCurId(); }
MSBD_INTERNAL NSString *MSBDCoreMSWDeskName(NSUInteger i) { return DMMSWDeskName(i); }
MSBD_INTERNAL void MSBDCoreMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void)) { DMMSWSwitchTo(to, why, done); }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void) { return gMSWAwayNatives; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w) { return w ? objc_getAssociatedObject(w, kMSWNativeDeskKey) : nil; }
MSBD_INTERNAL NSDictionary<NSString *, NSNumber *> *MSBDCoreMSWWinDesk(void) { return gMSWWinDesk; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWElsewhereIndex(NSString *b) { return DMMSWElsewhereIndex(b); }
MSBD_INTERNAL NSArray<NSArray *> *MSBDCoreMSWSMDeskWindows(NSInteger did) { return DMMSWSMDeskWindows(did); }
MSBD_INTERNAL NSNumber *MSBDCoreMSWSMRecordOf(NSString *k) { return DMMSWSMRecordOf(k); }
// ---- MSBDCoreDesk* hidden cross-TU bridge functions consumed by MSBDDesktopNotes.m (M12) ----
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreDeskAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL UIViewController *MSBDCoreDeskAnyContextMenuVC(UIWindow **inWindow) { return DMAnyContextMenuVC(inWindow); }
MSBD_INTERNAL UIColor *MSBDCoreDeskBarWindowTextOn(UIScreen *scr, UIView **stripOut) { return DMBarWindowTextOn(scr, stripOut); }
MSBD_INTERNAL BOOL MSBDCoreDeskCCPanelLeavesDesktop(void) { return DMCCPanelLeavesDesktop(); }
MSBD_INTERNAL void MSBDCoreDeskCollectClassNames(UIView *v, int depth, NSMutableArray *out) { DMCollectClassNames(v, depth, out); }
MSBD_INTERNAL BOOL MSBDCoreDeskControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL BOOL MSBDCoreDeskCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL int MSBDCoreDeskDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL UIScreen *MSBDCoreDeskExternalScreenOf(UIView *v) { return DMExternalScreenOf(v); }
MSBD_INTERNAL BOOL MSBDCoreDeskFocusLock18OK(void) { return DMFocusLock18OK(); }
MSBD_INTERNAL BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why) { return DMFrontWindowTakesKeysNow(why); }
MSBD_INTERNAL BOOL MSBDCoreDeskHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL BOOL MSBDCoreDeskIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL id MSBDCoreDeskKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL BOOL MSBDCoreDeskKeyboardHostIsContainer(UIView *v) { return DMKeyboardHostIsContainer(v); }
MSBD_INTERNAL UIView *MSBDCoreDeskMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL UIColor *MSBDCoreDeskResizeGripColor(BOOL dark) { return DMResizeGripColor(dark); }
MSBD_INTERNAL BOOL MSBDCoreDeskNewOS(void) { return DMNewOS(); }
MSBD_INTERNAL id MSBDCoreDeskProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDCoreDeskSBTextInputTypingBut(UIWindow *skip, UIResponder *except) { return DMSBTextInputTypingBut(skip, except); }
MSBD_INTERNAL BOOL MSBDCoreDeskSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL BOOL MSBDCoreDeskSMFrontIsFullScreen(void) { return DMSMFrontIsFullScreen(); }
MSBD_INTERNAL id MSBDCoreDeskSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDCoreDeskSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
// (DMSMExpect reads its parts up to the first NULL: the parts passed on as they came, the rest NULL -- the same answer, one copy of its code)
MSBD_INTERNAL NSString *MSBDCoreDeskSMExpect(const char *ret, ...) {
    const char *a[8] = {0};
    va_list ap;
    va_start(ap, ret);
    for (int i = 0; i < 7; i++) { a[i] = va_arg(ap, const char *); if (!a[i]) break; }
    va_end(ap);
    return DMSMExpect(ret, a[0], a[1], a[2], a[3], a[4], a[5], a[6], NULL);
}
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigObj(void) { return DMSMSigObj(); }
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigTime(void) { return DMSMSigTime(); }
MSBD_INTERNAL NSDictionary *MSBDCoreDeskSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL void MSBDCoreDeskSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL void MSBDCoreDeskSyncWindowFade(void) { DMSyncWindowFade(); }
MSBD_INTERNAL CGFloat MSBDCoreDeskTopLimit(void) { return DMTopLimit(); }
MSBD_INTERNAL BOOL MSBDCoreDeskWaitForOwnMenus(NSString *key, dispatch_block_t again) { return DMWaitForOwnMenus(key, again); }
MSBD_INTERNAL NSHashTable *MSBDCoreDeskBarCopiesTable(void) { return gCopies; }
MSBD_INTERNAL NSHashTable *MSBDCoreDeskAllBarCopiesTable(void) { return gAllBarCopies; }
MSBD_INTERNAL BOOL MSBDCoreDeskWatcherStarted(void) { return gDMWatcherStarted; }
MSBD_INTERNAL BOOL *MSBDCoreDeskHomeMenuOpenPtr(void) { return &gHomeMenuOpen; }
MSBD_INTERNAL UIView *MSBDCoreDeskMenuRotator(void) { return gMenuRotator; }
MSBD_INTERNAL long long MSBDCoreDeskEnvMode(void) { return gEnvMode; }
MSBD_INTERNAL const void *MSBDCoreDeskViewButtonKey(void) { return kViewButtonKey; }
MSBD_INTERNAL const void *MSBDCoreDeskViewLabelKey(void) { return kViewLabelKey; }
MSBD_INTERNAL const void *MSBDCoreDeskViewPillKey(void) { return kViewPillKey; }
MSBD_INTERNAL CGFloat MSBDCoreDeskMenuWindowLevel(void) { return kMenuWindowLevel; }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWIsOpen(void) { return DMMSWIsOpen(); }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWOn(void) { return gMSWOn; }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWStockOnce(void) { return DMMSWStockOnce(); }
MSBD_INTERNAL void MSBDCoreDeskMSWOurWallChanged(void) { DMMSWOurWallChanged(); }
MSBD_INTERNAL CGRect MSBDCoreDeskRStripHomeAreaBeside(CGRect area) { return DMRStripHomeAreaBeside(area); }
MSBD_INTERNAL BOOL MSBDCoreDeskRStripHomeBandOn(void) { return DMRStripHomeBandOn(); }
MSBD_INTERNAL CGRect MSBDCoreDeskNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) { return DMNativeResized(start, d, tag, minSize, desk, inside); }
MSBD_INTERNAL BOOL MSBDCoreDeskPointOnOwnKeyboard(CGPoint p) { return DMPointOnOwnKeyboard(p); }
MSBD_INTERNAL BOOL MSBDCoreDeskViewNearlyScreen(UIView *v) { return DMViewNearlyScreen(v); }
MSBD_INTERNAL BOOL MSBDCoreDeskTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) { return DMTextViewEditKey(text, key, editable); }
// (87: MSBDCoreDeskDrawFolder sits in MSBDNativeWindowFinder.m, next to MacFolder.h's painter)
MSBD_INTERNAL id MSBDCoreDeskNativeFocusLock(void) { return gNativeFocusLock; }
MSBD_INTERNAL CGRect *MSBDCoreDeskOwnKeyboardFramePtr(void) { return &gOwnKeyboardFrame; }
MSBD_INTERNAL BOOL MSBDCoreDeskDriveCanEject(void) { return DMDriveCanEject(); }
MSBD_INTERNAL void MSBDCoreDeskDriveEject(NSString *root, NSString *name) { DMDriveEject(root, name); }
MSBD_INTERNAL BOOL MSBDCoreDeskDriveEjecting(NSString *root) { return DMDriveEjecting(root); }
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleStored(void) { return DMDriveIconStyleStored(); }
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleGet(void) { return gDriveIconStyle; }
MSBD_INTERNAL void MSBDCoreDeskDriveIconStyleSet(int style) { gDriveIconStyle = style; }
MSBD_INTERNAL void MSBDCoreDeskDrivePicturesForget(void) { DMDrivePicturesForget(); }
MSBD_INTERNAL UIImage *MSBDCoreDeskDrivePicture(int kind, CGFloat side) { return DMDrivePicture(kind, side); }
MSBD_INTERNAL BOOL MSBDCoreDeskFDCopies(DMFDrag *d, NSString *dest) { return DMFDCopies(d, dest); }
MSBD_INTERNAL void MSBDCoreDeskFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) { DMFDDropInto(d, dest, host, where); }
MSBD_INTERNAL void MSBDCoreDeskFDFinish(DMFDrag *d, BOOL ok) { DMFDFinish(d, ok); }
MSBD_INTERNAL BOOL MSBDCoreDeskFDFromFinderWindow(DMFDrag *d) { return DMFDFromFinderWindow(d); }
MSBD_INTERNAL void MSBDCoreDeskFDPlaceTile(DMFDrag *d, CGPoint sp) { DMFDPlaceTile(d, sp); }
MSBD_INTERNAL int MSBDCoreDeskCrashSkipped(const char *name) { return MSBDCrashSkipped(name); }
MSBD_INTERNAL BOOL MSBDCoreDeskDiagEnabled(void) { return MSBDDiagEnabled(); }
MSBD_INTERNAL void MSBDCoreDeskDiagWrite(NSString *name, NSString *text) { MSBDDiagWrite(name, text); }
#if DEBUG
MSBD_INTERNAL void MSBDCoreDeskFDRecMove(CFTimeInterval took) { DMFDRecMove(took); }
#endif
MSBD_INTERNAL DMFDrag *MSBDCoreDeskFDCurrent(void) { return gFD; }
MSBD_INTERNAL void MSBDCoreDeskFDSetCustomTile(UIView *pic, CGPoint grab) { gFDCustomTile = pic; gFDCustomGrab = grab; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderAliasArrow(UIImage *base) { return DMFinderAliasArrow(base); }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanChange(NSString *path) { return DMFinderCanChange(path); }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanWriteInto(NSString *dir) { return DMFinderCanWriteInto(dir); }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderDesktopFolder(BOOL make) { return DMFinderDesktopFolder(make); }
MSBD_INTERNAL void MSBDCoreDeskFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp) { DMFinderDragBegin(from, items, sp); }
MSBD_INTERNAL void MSBDCoreDeskFinderDragMove(CGPoint sp, BOOL option) { DMFinderDragMove(sp, option); }
MSBD_INTERNAL void MSBDCoreDeskFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) { DMFinderDragEnd(sp, drop, option); }
MSBD_INTERNAL NSDictionary *MSBDCoreDeskFinderDriveInfo(NSString *root) { return DMFinderDriveInfo(root); }
MSBD_INTERNAL int MSBDCoreDeskFinderDriveKind(NSString *mountPoint) { return DMFinderDriveKind(mountPoint); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreDeskFinderDrives(void) { return DMFinderDrives(); }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderError(NSString *text) { return DMFinderError(text); }
MSBD_INTERNAL dispatch_queue_t MSBDCoreDeskFinderFileQueue(void) { return DMFinderFileQueue(); }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderFreeName(NSString *dir, NSString *name, NSString *suffix) { return DMFinderFreeName(dir, name, suffix); }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIcon(DMFinderItem *it, CGFloat side) { return DMFinderIcon(it, side); }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIconWithAlias(DMFinderItem *it, CGFloat side) { return DMFinderIconWithAlias(it, side); }
MSBD_INTERNAL NSArray<DMFinderItem *> *MSBDCoreDeskFinderList(NSString *path, BOOL hidden, NSError **err) { return DMFinderList(path, hidden, err); }
MSBD_INTERNAL void MSBDCoreDeskFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) { DMFinderLooseSheet(title, message, action, destructive, then, cancel); }
MSBD_INTERNAL void MSBDCoreDeskFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) { DMFinderMenuPanel(o, rows, anchor, beside, tag); }
MSBD_INTERNAL UIAction *MSBDCoreDeskFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return DMFinderInstallAction(it, w, before); }
MSBD_INTERNAL NSArray<UIMenuElement *> *MSBDCoreDeskFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w) { return DMFinderCompressRows(items, w); }
MSBD_INTERNAL UIMenu *MSBDCoreDeskFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return DMFinderOpenWithMenu(it, w, before); }
MSBD_INTERNAL DMFinderWindow *MSBDCoreDeskFinderOps(void) { return DMFinderOps(); }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderOrigin(NSString *p) { return DMFinderOrigin(p); }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderPrepareTrash(NSString *t) { return DMFinderPrepareTrash(t); }
MSBD_INTERNAL void MSBDCoreDeskFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) { DMFinderPushUndo(kind, what, pairs); }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderReal(NSString *p) { return DMFinderReal(p); }
MSBD_INTERNAL void MSBDCoreDeskFinderRefreshFolders(NSSet<NSString *> *dirs) { DMFinderRefreshFolders(dirs); }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderRemove(NSString *p) { return DMFinderRemove(p); }
MSBD_INTERNAL void MSBDCoreDeskFinderSetDesktopPlace(NSString *p, NSString *place) { DMFinderSetDesktopPlace(p, place); }
MSBD_INTERNAL void MSBDCoreDeskFinderSetOrigin(NSString *p, NSString *origin) { DMFinderSetOrigin(p, origin); }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreDeskFinderShareApps(void) { return DMFinderShareApps(); }
MSBD_INTERNAL void MSBDCoreDeskFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from) { DMFinderShareTo(items, bundle, from); }
MSBD_INTERNAL void MSBDCoreDeskFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint) { DMFinderShowMenuIn(host, menu, screenPoint); }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderTaken(NSString *p) { return DMFinderTaken(p); }
MSBD_INTERNAL const char *MSBDCoreDeskFinderDesktopPlaceAttr(void) { return kFinderDesktopPlaceAttr; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void)) { return DMFinderThumb(it, side, done); }
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpen(NSString *path) { DMQuickLookOpen(path); }
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) { DMQuickLookOpenFrom(path, browser); }
MSBD_INTERNAL NSUInteger *MSBDCoreDeskFinderAppIconGenPtr(void) { return &gFinderAppIconGen; }
MSBD_INTERNAL void MSBDCoreDeskSetFinderClipboard(NSMutableArray<NSString *> *paths) { gFinderClipboard = paths; }
MSBD_INTERNAL MSBDFinderPlaceForFn *MSBDCoreDeskFinderPlaceForPtr(void) { return &gFinderDesktopPlaceFor; }
MSBD_INTERNAL MSBDFinderFoldersChangedFn *MSBDCoreDeskFinderFoldersChangedPtr(void) { return &gFinderDesktopFoldersChanged; }
// ---- Stage Manager engine helpers (tail) ----
#if DEBUG
// App Window Sizes' debug triggers (1.8.8, design 4.5; debug builds only, read only: nothing is written, moved or forgotten):
//  appsizes           the table as SpringBoard holds it, whether the first read has set the baseline, the apps forgotten since the start, the piece
//  appsize_<bundle>   the stored text, what the read rule makes of it, what opens on the iPad and on each connected display (and the frame:
//                     with our Stage Manager engine on each display, before the cascade; with Aerial, Zetsu or MilkyWay4 on the iPad's desktop),
//                     whether Fit to Window leaves it out, and every place of the app the forget on change clears (design 1.6's table): in
//                     memory, in the saved window state, in Stage Manager's saved state
static NSString *DMAppSizeDebugName(int s) { const char *n = MSBDAppSizeName(s); return n ? @(n) : @"none"; }
static NSString *DMAppSizeDebugOpens(int s) { return s == kMSBDOpenFill ? @"Fill" : s == kMSBDOpenIPhone ? @"iPhone" : @(MSBDWindowSizeName(s)); }
static void DMAppSizeDebugTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"appsizes"]) {
        NSMutableArray *rows = [NSMutableArray array];
        for (NSString *b in [gAppSizes.allKeys sortedArrayUsingSelector:@selector(compare:)]) [rows addObject:[NSString stringWithFormat:@"%@ %@", b, DMAppSizeDebugName(DMAppSizeOf(b))]];
        DMLog([NSString stringWithFormat:@"[appsize] table (%lu): %@; first read done (baseline set) %d; forgotten since the start: %@; crash guard piece %@",
               (unsigned long)rows.count, rows.count ? [rows componentsJoinedByString:@", "] : @"none", gAppSizesRead,
               gAppSizeForgotten.count ? [[gAppSizeForgotten.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "] : @"none",
               DMAppSizesSkipped() ? @"OFF (skipped: every app at Window Size)" : @"on"]);
        return;
    }
    NSString *b = [cmd substringFromIndex:8];
    if (!b.length) return;
    CFPropertyListRef dict = CFPreferencesCopyValue(CFSTR(kMSBDAppWindowSizesKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id stored = dict && CFGetTypeID(dict) == CFDictionaryGetTypeID() ? ((__bridge NSDictionary *)dict)[b] : nil;
    NSString *storedText = stored ? [NSString stringWithFormat:@"%@ (%@)", stored, NSStringFromClass([stored class])] : @"none";
    int ruled = MSBDAppSizeFromStored((__bridge CFTypeRef)stored), app = DMAppSizeOf(b);
    if (dict) CFRelease(dict);
    NSMutableArray *opens = [NSMutableArray array];
    for (UIScreen *sc in [UIScreen screens]) {
        BOOL main = sc == [UIScreen mainScreen];
        id identity = main ? nil : DMSMIdentityOfScreen(sc);
        int ws = DMWindowSizeChoiceFor(identity); BOOL fill = DMNewWindowsFillFor(identity);
        int s = MSBDOpeningSize(app, ws, fill);
        NSString *frame = @"";
        if (DMSMEngine()) { CGSize scr = CGSizeZero; CGRect u = DMSMUsableAreaForIdentity(identity, &scr); frame = [NSString stringWithFormat:@" at %@", NSStringFromCGRect(DMSMOpeningFrameIn(b, u, scr, identity, NULL))]; }
        else if (main && DMActiveEngine() != DMEngineNone) frame = [NSString stringWithFormat:@" at %@", NSStringFromCGRect(DMOpeningWindowFrameFor(b))];
        [opens addObject:[NSString stringWithFormat:@"%@: %@%@ (Window Size %s, Open at Fill %d)", main ? @"iPad" : [NSString stringWithFormat:@"display %@", identity ?: @"?"],
                          DMAppSizeDebugOpens(s), frame, MSBDWindowSizeName(ws), fill]];
    }
    BOOL free = DMFitEnabled() && (DMSMEngine() ? MSBDOpensFree(app, gNewWindowsFill, DMSMOpensAtOwnSize(b), NO) : MSBDOpensFree(app, gNewWindowsFill, DMOpensAtOwnPlace(b), NO));
    NSMutableArray *sm = [NSMutableArray array];
    for (NSString *k in gSMPreZoom) if ([DMSMKeyBundle(k) isEqualToString:b]) [sm addObject:[NSString stringWithFormat:@"preZoom %@", k]];
    for (NSString *k in DMSMPreZoomPlaces()) if ([DMSMKeyBundle(k) isEqualToString:b]) [sm addObject:[NSString stringWithFormat:@"saved preZoom %@ %@", k, gSMPreZoomPlaces[k][@"f"]]];
    for (NSString *k in gSMFitWentFull) if ([DMSMKeyBundle(k) isEqualToString:b]) [sm addObject:[NSString stringWithFormat:@"Fit went full %@", k]];
    for (NSString *k in gSMFitSlotsBeforeFull) if ([DMSMKeyBundle(k) isEqualToString:b]) [sm addObject:[NSString stringWithFormat:@"Fit slot before full %@ %@", k, gSMFitSlotsBeforeFull[k]]];
    NSDictionary *saved = gLastWindowState ?: [NSDictionary dictionaryWithContentsOfFile:DMWindowStatePath()];
    id savedPlace = [saved isKindOfClass:[NSDictionary class]] && [saved[@"lastFrames"] isKindOfClass:[NSDictionary class]] ? saved[@"lastFrames"][b] : nil;
    DMLog([NSString stringWithFormat:@"[appsize] %@: stored %@, read as %@, held as %@; opens %@; Fit to Window leaves it out %d; remembered: last place %@, Fit tile for full screen %d (its tile closed up if it quits while full screen %d), "
           "saved window state lastFrames %@ (%@), Stage Manager %@; forgotten since the start %d",
           b, storedText, DMAppSizeDebugName(ruled), DMAppSizeDebugName(app), [opens componentsJoinedByString:@"; "], free,
           gLastWindowFrames[b] ? NSStringFromCGRect(gLastWindowFrames[b].CGRectValue) : @"none", [gFSFitBundle isEqualToString:b] && gFSFitGroup != nil, [gFSFitBundle isEqualToString:b],
           savedPlace ?: @"none", gLastWindowState ? @"the last saved" : @"the file", sm.count ? [sm componentsJoinedByString:@", "] : @"none", [gAppSizeForgotten containsObject:b]]);
}
#endif

// ==== MSBDCoreInternal.h Cross-TU Bridges (Wave 1) ====
#if DEBUG
MSBD_INTERNAL void MSBDCoreLogWrite(NSString *line) { DMLogWrite(line); }
MSBD_INTERNAL BOOL MSBDCoreTestFlagNow(const char *path) { return DMTestFlagNow(path); }
#endif
MSBD_INTERNAL const void *MSBDCoreLightGroupKey(void) { return kLightGroupKey; }
MSBD_INTERNAL const void *MSBDCoreOverlayEscapeKey(void) { return kOverlayEscapeKey; }
MSBD_INTERNAL UIView *MSBDCoreMenuRotator(void) { return gMenuRotator; }
MSBD_INTERNAL BOOL MSBDCoreIsDockMenuOpen(void) { return gDockMenuOpen; }
MSBD_INTERNAL UIWindow *MSBDCoreDockMenuWindow(void) { return gDockMenuWindow; }
MSBD_INTERNAL MSBDHomeFolderState *MSBDCoreHomeFolderStatePtr(void) { return &gHomeFolder; }
MSBD_INTERNAL BOOL MSBDCoreWindowsHiddenForLibrary(void) { return gWindowsHiddenForLibrary; }
MSBD_INTERNAL UIView *MSBDCoreDesktopView(void) { return gDesktop; }

MSBD_INTERNAL void MSBDCoreAXScreenChanged(id element) { DMAXScreenChanged(element); }
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL BOOL MSBDCoreAppInstalled(NSString *bundleID) { return DMAppInstalled(bundleID); }
MSBD_INTERNAL NSString *MSBDCoreBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL NSString *MSBDCoreBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
MSBD_INTERNAL void MSBDCoreDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) { DMDeliverURLToWindow(bundleID, url, attempt); }
MSBD_INTERNAL UIButton *MSBDCoreDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) { return DMDialogButton(title, bold, color, frame, action); }
MSBD_INTERNAL CGRect MSBDCoreDockSideKept(CGRect window, unsigned how) { return DMDockSideKept(window, how); }
MSBD_INTERNAL UIWindow *MSBDCoreExtMenuWindowFor(UIView *fg) { return DMExtMenuWindowFor(fg); }
MSBD_INTERNAL id MSBDCoreFindJailbreakFolderIcon(NSString **nameOut) { return DMFindJailbreakFolderIcon(nameOut); }
MSBD_INTERNAL NSString *MSBDCoreFinderICleanAfterBlocker(void) { return DMFinderICleanAfterBlocker(); }
MSBD_INTERNAL id MSBDCoreFrontBoardSceneForBundle(NSString *bundleID) { return DMFrontBoardSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBDCoreGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL BOOL MSBDCoreHasHomeIcon(NSString *bundleID) { return DMHasHomeIcon(bundleID); }
MSBD_INTERNAL void MSBDCoreHomeFolderMovedOn(NSString *what) { DMHomeFolderMovedOn(what); }
MSBD_INTERNAL BOOL MSBDCoreHomeFolderOpenNow(void) { return DMHomeFolderOpenNow(); }
MSBD_INTERNAL BOOL MSBDCoreIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL BOOL MSBDCoreKeyboardHostIsContainer(UIView *v) { return DMKeyboardHostIsContainer(v); }
MSBD_INTERNAL CGRect MSBDCoreLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
MSBD_INTERNAL DMLightGroup *MSBDCoreLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return DMLightGroupAttach(container, buttons, dots, bundle); }
MSBD_INTERNAL void MSBDCoreLightGroupsRefresh(void) { DMLightGroupsRefresh(); }
MSBD_INTERNAL UIVisualEffectView *MSBDCoreMakeBlur(CGFloat radius) { return DMMakeBlur(radius); }
MSBD_INTERNAL UIView *MSBDCoreMakeFitPanel(NSArray *items, CGFloat room) { return DMMakeFitPanel(items, room); }
MSBD_INTERNAL UIView *MSBDCoreMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return DMMakeLightDot(i, inward, glyphOut); }
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL UIView *MSBDCoreMakeResizeGrip(void) { return DMMakeResizeGrip(); }
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL void MSBDCoreNativeHooksInit(void) { DMNativeHooksInit(); }
MSBD_INTERNAL void MSBDCoreNativeMenuBarChanged(void) { DMNativeMenuBarChanged(); }
MSBD_INTERNAL void MSBDCoreOpenHomeFolder(id icon, NSString *what) { DMOpenHomeFolder(icon, what); }
MSBD_INTERNAL void MSBDCoreOpenSettingsLink(NSString *link) { DMOpenSettingsLink(link); }
MSBD_INTERNAL double MSBDCoreProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL id MSBDCoreProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL void MSBDCoreResignWindowedKeyboards(NSString *exceptBundle) { DMResignWindowedKeyboards(exceptBundle); }
MSBD_INTERNAL UIColor *MSBDCoreResizeGripColor(BOOL dark) { return DMResizeGripColor(dark); }
MSBD_INTERNAL void MSBDCoreRespringChecked(void) { DMRespringChecked(); }
MSBD_INTERNAL void MSBDCoreRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise) { DMRespringCheckedOr(first, otherwise); }
MSBD_INTERNAL int MSBDCoreRingerMutedState(void) { return DMRingerMutedState(); }
MSBD_INTERNAL BOOL MSBDCoreSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowBundles(void) { return DMSMWindowBundles(); }
MSBD_INTERNAL id MSBDCoreSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL void MSBDCoreScrollTurnWindowClass(Class sub) { DMScrollTurnWindowClass(sub); }
MSBD_INTERNAL void MSBDCoreSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL CGRect MSBDCoreUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL id MSBDCoreZetsuController(UIWindow *w) { return DMZetsuController(w); }

MSBD_INTERNAL void MSBDCoreAMCmdTabAppsForward(void) { DMAMCmdTabAppsForward(); }
MSBD_INTERNAL BOOL MSBDCoreDesktopShownAtScreen(CGPoint sp) { return DMDesktopShownAtScreen(sp); }
MSBD_INTERNAL CGFloat MSBDCoreDesktopWindowLevel(void) { return DMDesktopWindowLevel(); }
MSBD_INTERNAL BOOL MSBDCoreDesktopHasKeysNow(void) { return DMDesktopHasKeysNow(); }
MSBD_INTERNAL void MSBDCoreDesktopYieldKeys(void) { DMDesktopYieldKeys(); }
MSBD_INTERNAL BOOL MSBDCoreDesktopTypingTakes(CGPoint sp, UIScreen *screen) { return DMDesktopTypingTakes(sp, screen); }
MSBD_INTERNAL void MSBDCoreKeyboardDockWatch(void) { DMKeyboardDockWatch(); }
MSBD_INTERNAL NSString *MSBDCoreDesktopFolderAt(CGPoint sp, UIView **icon) { return DMDesktopFolderAt(sp, icon); }
MSBD_INTERNAL void MSBDCoreDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) { DMDesktopTakeDrop(d, sp, dest, ontoFolderIcon); }

MSBD_INTERNAL void MSBDCoreDeskVolNoteExpectedEject(NSString *root) { DMDeskVolNoteExpectedEject(root); }
MSBD_INTERNAL BOOL MSBDCoreDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) { return DMDeskVolConfirmMultiPartitionEject(root, name, proceed); }
MSBD_INTERNAL void MSBDCoreDeskVolEjectStateChanged(void) { DMDeskVolEjectStateChanged(); }
MSBD_INTERNAL void MSBDCoreDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) { DMDeskVolDrivesChanged(drives, first); }
MSBD_INTERNAL BOOL MSBDCoreDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) { return DMDeskVolShowGetInfo(it, win); }

MSBD_INTERNAL void MSBDCoreStickyPutBack(NSString *path, void (^done)(NSError *e)) { DMStickyPutBack(path, done); }
MSBD_INTERNAL void MSBDCoreStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) { DMStickyUndoTrash(pairs, window); }

MSBD_INTERNAL NSArray<UIScreen *> *MSBDCoreDispScreens(void) { return DMDispScreens(); }
MSBD_INTERNAL void MSBDCoreDispReload(void) { DMDispReload(); }
MSBD_INTERNAL BOOL MSBDCoreDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad) {
    BOOL (*fn)(UIScreen *, const char *, const char *, BOOL) = DMDispBool;
    return fn(s, part, key, ipad);
}

MSBD_INTERNAL CGRect MSBDCoreRStripNativeFlight(DMNativeWindow *w, BOOL into) { return DMRStripNativeFlight(w, into); }
MSBD_INTERNAL void MSBDCoreRStripNativeLanded(DMNativeWindow *w) { DMRStripNativeLanded(w); }
MSBD_INTERNAL BOOL MSBDCoreRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state) { return DMRStripWindowDrag(win, g, state); }

MSBD_INTERNAL BOOL MSBDCoreSMDeskIsFaded(void) { return DMSMDeskIsFaded(); }
MSBD_INTERNAL void MSBDCoreTitleTapAttach(UIView *bar, int kind) { DMTitleTapAttach(bar, kind); }
MSBD_INTERNAL void MSBDCoreTitleRecordMovedView(UIView *v) { DMTitleRecordMovedView(v); }
MSBD_INTERNAL void MSBDCoreTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame) { DMTitleRecordFollowDesktopView(v, wasFrame, newFrame); }
MSBD_INTERNAL void MSBDCoreTitleRecordNativeTo(DMNativeWindow *w, CGRect to) { DMTitleRecordNativeTo(w, to); }
MSBD_INTERNAL void MSBDCorePinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { DMPinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
MSBD_INTERNAL BOOL MSBDCoreWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) { return DMWindowPinBlocksUnpinnedNativePoint(layer, layerPoint); }
MSBD_INTERNAL void MSBDCoreWindowPinSyncNative(void) { DMWindowPinSyncNative(); }
MSBD_INTERNAL void MSBDCoreDesktopApplyPref(void) { DMDesktopApplyPref(); }
MSBD_INTERNAL void MSBDCoreLockFirstPageApplyPref(void) { DMLockFirstPageApplyPref(); }

// ---- Wave 1 M05 MSBDCoreInternal.h bridges ----
MSBD_INTERNAL int *MSBDCoreBarSizePtr(void) { return &gDMBarSize; }
MSBD_INTERNAL NSHashTable *MSBDCoreCopiesTable(void) { return gCopies; }
MSBD_INTERNAL NSHashTable *MSBDCoreAllBarCopiesTable(void) { return gAllBarCopies; }
MSBD_INTERNAL BOOL *MSBDCoreScreenOffPtr(void) { return &gDMScreenOff; }
MSBD_INTERNAL BOOL *MSBDCoreWiFiMenuOnPtr(void) { return &gWiFiMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreBattMenuOnPtr(void) { return &gBattMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreAirPodsMenuOnPtr(void) { return &gAirPodsMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreShowMuteIconPtr(void) { return &gShowMuteIcon; }
MSBD_INTERNAL BOOL *MSBDCoreRingerMutedPtr(void) { return &gRingerMuted; }
MSBD_INTERNAL unsigned *MSBDCoreSBItemHooksPtr(void) { return &gSBItemHooks; }
#if DEBUG
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedCallsPtr(void) { return &gDMIconsUpdatedCalls; }
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedLayoutsPtr(void) { return &gDMIconsUpdatedLayouts; }
MSBD_INTERNAL void MSBDCoreSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL const void *MSBDCoreLogoKey(void) { return kLogoKey; }
MSBD_INTERNAL const void *MSBDCoreClockButtonKey(void) { return kClockButtonKey; }
MSBD_INTERNAL const void *MSBDCoreHoldKey(void) { return kHoldKey; }
MSBD_INTERNAL const void *MSBDCoreNoClockLayoutKey(void) { return kNoClockLayoutKey; }
MSBD_INTERNAL const void *MSBDCoreAudioLabelKey(void) { return kAudioLabelKey; }
MSBD_INTERNAL const void *MSBDCoreAudioPillKey(void) { return kAudioPillKey; }
MSBD_INTERNAL const void *MSBDCoreWiFiIconKey(void) { return kWiFiIconKey; }
MSBD_INTERNAL const void *MSBDCoreWiFiButtonKey(void) { return kWiFiButtonKey; }
MSBD_INTERNAL const void *MSBDCoreBattButtonKey(void) { return kBattButtonKey; }
MSBD_INTERNAL const void *MSBDCoreCCIconKey(void) { return kCCIconKey; }
MSBD_INTERNAL const void *MSBDCoreCCButtonKey(void) { return kCCButtonKey; }
MSBD_INTERNAL const void *MSBDCoreCCPillKey(void) { return kCCPillKey; }
MSBD_INTERNAL const void *MSBDCoreAirPodsButtonKey(void) { return kAirPodsButtonKey; }
MSBD_INTERNAL const void *MSBDCoreAirPodsIconKey(void) { return kAirPodsIconKey; }
MSBD_INTERNAL const void *MSBDCoreMuteIconKey(void) { return kMuteIconKey; }

MSBD_INTERNAL void MSBDCoreAbout(void) { DMAbout(); }
MSBD_INTERNAL UIImage *MSBDCoreAppIcon(NSString *bundleID) { return DMAppIcon(bundleID); }
MSBD_INTERNAL void MSBDCoreAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) { DMAttachMenuHover(overlay, fg, host, currentButton); }
MSBD_INTERNAL CGFloat MSBDCoreBarItemScale(UIView *fg) { return DMBarItemScale(fg); }
MSBD_INTERNAL CGFloat MSBDCoreBarLead(UIView *fg, BOOL rtl, CGRect r) { return DMBarLead(fg, rtl, r); }
MSBD_INTERNAL CGRect MSBDCoreBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { return DMBarSnapRect(fg, rtl, r); }
MSBD_INTERNAL CGFloat MSBDCoreBarTrail(UIView *fg, BOOL rtl, CGRect r) { return DMBarTrail(fg, rtl, r); }
MSBD_INTERNAL void MSBDCoreBattHoldHookInit(void) { DMBattHoldHookInit(); }
MSBD_INTERNAL BOOL MSBDCoreCCPanelWanted(void) { return DMCCPanelWanted(); }
MSBD_INTERNAL NSString *MSBDCoreCCTFrameworkString(const char *framework, const char *symbol) { return DMCCTFrameworkString(framework, symbol); }
MSBD_INTERNAL UIImage *MSBDCoreCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w) { return DMCCTSymbol(name, pt, w); }
MSBD_INTERNAL void MSBDCoreCCTWiFiListChanged(void) { DMCCTWiFiListChanged(); }
MSBD_INTERNAL BOOL MSBDCoreCCTWiFiPageShown(void) { return DMCCTWiFiPageShown(); }
MSBD_INTERNAL BOOL MSBDCoreControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL id MSBDCoreControlCenterController(void) { return DMControlCenterController(); }
MSBD_INTERNAL CGRect MSBDCoreConvertToHost(UIView *view, CGRect rect, UIView *host) { return DMConvertToHost(view, rect, host); }
MSBD_INTERNAL BOOL MSBDCoreCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL void MSBDCoreDispSettingsOpenIPad(NSString *display) { DMDispSettingsOpenIPad(display); }
MSBD_INTERNAL CGFloat MSBDCoreEffectiveAlpha(UIView *v) { return DMEffectiveAlpha(v); }
MSBD_INTERNAL BOOL MSBDCoreFocusLock18OK(void) { return DMFocusLock18OK(); }
MSBD_INTERNAL uint64_t MSBDCoreFootprintBytes(int pid) { return DMFootprintBytes(pid); }
MSBD_INTERNAL void MSBDCoreForceLeftToRight(UIView *v, int depth) { DMForceLeftToRight(v, depth); }
MSBD_INTERNAL BOOL MSBDCoreHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL UIView *MSBDCoreHostFor(UIView *fg) { return DMHostFor(fg); }
MSBD_INTERNAL CGRect MSBDCoreImageInkRect(UIImage *img) { return DMImageInkRect(img); }
MSBD_INTERNAL BOOL MSBDCoreIsMenuWindowHost(UIView *host) { return DMIsMenuWindowHost(host); }
MSBD_INTERNAL UIColor *MSBDCoreLightColor(NSInteger i) { return DMLightColor(i); }
MSBD_INTERNAL void MSBDCoreLoadPrefs(void) { DMLoadPrefs(); }
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { return DMMakeOverlayFor(host, dimAlpha, menu); }
MSBD_INTERNAL UIView *MSBDCoreMakePanelLike(NSArray *items, UIView *old) { return DMMakePanelLike(items, old); }
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeightHere(void) { return DMMenuBarHeightHere(); }
MSBD_INTERNAL UIColor *MSBDCoreMenuDividerColor(void) { return DMMenuDividerColor(); }
MSBD_INTERNAL CGFloat MSBDCoreMenuHostWidth(UIView *host) { return DMMenuHostWidth(host); }
MSBD_INTERNAL CGFloat MSBDCoreMenuHostHeight(UIView *host) { return DMMenuHostHeight(host); }
MSBD_INTERNAL CGFloat MSBDCoreMenuRowH(void) { return DMMenuRowH(); }
MSBD_INTERNAL CGFloat MSBDCoreMenuScreenHeight(void) { return DMMenuScreenHeight(); }
MSBD_INTERNAL CGFloat MSBDCoreMenuSepH(void) { return DMMenuSepH(); }
MSBD_INTERNAL BOOL MSBDCoreNewOS(void) { return DMNewOS(); }
MSBD_INTERNAL void MSBDCoreOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL void MSBDCoreRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL void MSBDCoreSBDiagFlush(void) { DMSBDiagFlush(); }
MSBD_INTERNAL BOOL MSBDCoreSBUseSTUI(void) { return DMSBUseSTUI(); }
MSBD_INTERNAL BOOL MSBDCoreStockVPNRecheck(UIView *fg) { return DMStockVPNRecheck(fg); }
MSBD_INTERNAL UIView *MSBDCoreTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView *MSBDCoreTrailingContainer(UIView *fg) { return DMTrailingContainer(fg); }
MSBD_INTERNAL BOOL MSBDCoreWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }

// ---- Wave 2 M06 MSBDControlCenterToday.x Core bridges ----
#if DEBUG
MSBD_INTERNAL BOOL MSBDCCCore_DMAXRunning(void) { return DMAXRunning(); }
#endif
MSBD_INTERNAL void MSBDCCCore_DMAXScreenChanged(id element) { DMAXScreenChanged(element); }
MSBD_INTERNAL DMEngine MSBDCCCore_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBDCCCore_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL UIImage * MSBDCCCore_DMAppIcon(NSString *bundleID) { return DMAppIcon(bundleID); }
MSBD_INTERNAL BOOL MSBDCCCore_DMBarRTL(UIView *v) { return DMBarRTL(v); }
MSBD_INTERNAL NSString * MSBDCCCore_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDCCCore_DMBundleOfSceneID(id scene) { return DMBundleOfSceneID(scene); }
#endif
MSBD_INTERNAL id MSBDCCCore_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL void MSBDCCCore_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL dispatch_block_t MSBDCCCore_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL BOOL MSBDCCCore_DMControlCenterActive(void) { return DMControlCenterActive(); }
MSBD_INTERNAL id MSBDCCCore_DMControlCenterController(void) { return DMControlCenterController(); }
MSBD_INTERNAL CGRect MSBDCCCore_DMConvertToHost(UIView *view, CGRect rect, UIView *host) { return DMConvertToHost(view, rect, host); }
MSBD_INTERNAL int MSBDCCCore_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL CGFloat MSBDCCCore_DMEffectiveAlpha(UIView *v) { return DMEffectiveAlpha(v); }
MSBD_INTERNAL void MSBDCCCore_DMForceLeftToRight(UIView *v, int depth) { DMForceLeftToRight(v, depth); }
MSBD_INTERNAL SBApplication * MSBDCCCore_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBDCCCore_DMGARefuses(NSString *what) { return DMGARefuses(what); }
MSBD_INTERNAL BOOL MSBDCCCore_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL UIView * MSBDCCCore_DMHostFor(UIView *fg) { return DMHostFor(fg); }
MSBD_INTERNAL BOOL MSBDCCCore_DMIsExtMenuHost(UIView *host) { return DMIsExtMenuHost(host); }
#if DEBUG
MSBD_INTERNAL id MSBDCCCore_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
#endif
MSBD_INTERNAL BOOL MSBDCCCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL UIVisualEffectView * MSBDCCCore_DMMakeBlur(CGFloat radius) { return DMMakeBlur(radius); }
MSBD_INTERNAL UIControl * MSBDCCCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuBarHeight(void) { return DMMenuBarHeight(); }
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuBarStockHeight(void) { return DMMenuBarStockHeight(); }
MSBD_INTERNAL UIColor * MSBDCCCore_DMMenuDividerColor(void) { return DMMenuDividerColor(); }
MSBD_INTERNAL CGFloat MSBDCCCore_DMMenuTextPt(void) { return DMMenuTextPt(); }
MSBD_INTERNAL NSUInteger MSBDCCCore_DMMinimizeAllWindowsOn(UIScreen *screen) { return DMMinimizeAllWindowsOn(screen); }
MSBD_INTERNAL void MSBDCCCore_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL CGFloat MSBDCCCore_DMPanelItemHeight(id it) { return DMPanelItemHeight(it); }
MSBD_INTERNAL BOOL MSBDCCCore_DMPlainEngineLoaded(void) { return DMPlainEngineLoaded(); }
MSBD_INTERNAL id MSBDCCCore_DMProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL void MSBDCCCore_DMRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL void MSBDCCCore_DMRespringChecked(void) { DMRespringChecked(); }
MSBD_INTERNAL BOOL MSBDCCCore_DMRowsHostLocked(void) { return DMRowsHostLocked(); }
MSBD_INTERNAL id MSBDCCCore_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL BOOL MSBDCCCore_DMSMEnginePicked(void) { return DMSMEnginePicked(); }
MSBD_INTERNAL BOOL MSBDCCCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL void MSBDCCCore_DMSnapInvalidate(void) { DMSnapInvalidate(); }
#if DEBUG
MSBD_INTERNAL void MSBDCCCore_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
#endif
MSBD_INTERNAL UIUserInterfaceStyle MSBDCCCore_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
MSBD_INTERNAL CGRect MSBDCCCore_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL BOOL MSBDCCCore_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDCCCore_gAllBarCopies_ref(void) { return &gAllBarCopies; }
#endif
MSBD_INTERNAL CGFloat *MSBDCCCore_gCCScale_ref(void) { return &gCCScale; }
MSBD_INTERNAL BOOL *MSBDCCCore_gCCWindowSeen_ref(void) { return &gCCWindowSeen; }
MSBD_INTERNAL NSHashTable * __strong *MSBDCCCore_gCopies_ref(void) { return &gCopies; }
MSBD_INTERNAL int *MSBDCCCore_gDMBarSize_ref(void) { return &gDMBarSize; }
MSBD_INTERNAL int *MSBDCCCore_gDMRowsHost_ref(void) { return &gDMRowsHost; }
MSBD_INTERNAL NSSet<NSString *> * __strong *MSBDCCCore_gMinimizedOnlyApps_ref(void) { return &gMinimizedOnlyApps; }
MSBD_INTERNAL NSObject * __strong *MSBDCCCore_gMinimizedOnlyLock_ref(void) { return &gMinimizedOnlyLock; }
MSBD_INTERNAL UIView * __strong *MSBDCCCore_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL UIButton * __weak *MSBDCCCore_gOverlayTitle_ref(void) { return &gOverlayTitle; }
#if DEBUG
MSBD_INTERNAL CFTimeInterval *MSBDCCCore_gStartupBegan_ref(void) { return &gStartupBegan; }
#endif
MSBD_INTERNAL BOOL *MSBDCCCore_gStockBar_ref(void) { return &gStockBar; }
MSBD_INTERNAL BOOL *MSBDCCCore_gWiFiMenuOn_ref(void) { return &gWiFiMenuOn; }
MSBD_INTERNAL const void * MSBDCCCore_kClockButtonKey(void) { return kClockButtonKey; }
#if DEBUG
MSBD_INTERNAL const void * MSBDCCCore_kHoldKey(void) { return kHoldKey; }
MSBD_INTERNAL const void * MSBDCCCore_kLogoKey(void) { return kLogoKey; }
#endif
#include "MSBDDebugBridgeImpl.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "FitPlan.h"   // (for MSBDMacSwitcherCoreImpl.h after M08 moved SMFitPlan.h and M07 moved StatusBar.x's FitPlan.h slice)
#pragma clang diagnostic pop
#include "MSBDMacSwitcherCoreImpl.h"   // (Wave 1 M13: the core trampolines MSBDMacSwitcher.m calls)
#include "MSBDDisplayRegistryCoreImpl.h"   // (Wave 2 M03: the core trampolines MSBDDisplayRegistry.m calls)
#include "MSBDInputRouterCoreImpl.h"   // (Wave 2 M10: the core trampolines MSBDInputRouter.x calls)
#include "MSBDStageManagerCoreImpl.h"   // (Wave 2 M08: the core trampolines MSBDStageManager.x calls)
#include "MSBDLegacyEnginesCoreImpl.h"   // (Wave 2 M09: the core trampolines MSBDLegacyEngines.x calls)
#include "MSBDWindowCoreCoreImpl.h"   // (Wave 2 M07: the core trampolines MSBDWindowCore.x calls)
#include "MSBDMenuBarCoreImpl.h"   // (Wave 2 M04: the core trampolines MSBDMenuBar.x calls)

// ==== Wave 2 M02: the %init wrappers the %ctor (MSBDCoreInit.x) calls are M04's / M07's (their modules); the core trampolines MSBDCoreInit.x calls ============
#include "MSBDCoreInitCore.h"
MSBD_INTERNAL int MSBDInitCore_MSBDLASwitchOn(int isBool, int value) { return MSBDLASwitchOn(isBool, value); }
MSBD_INTERNAL int MSBDInitCore_MSBDAirPodsMenuOn(int isBool, int value) { return MSBDAirPodsMenuOn(isBool, value); }
MSBD_INTERNAL int MSBDInitCore_MSBDAboutStyleIsClassic(const char *prefValue) { return MSBDAboutStyleIsClassic(prefValue); }
MSBD_INTERNAL void MSBDInitCore_DMWiFiApplyPref(BOOL want) { DMWiFiApplyPref(want); }
MSBD_INTERNAL BOOL MSBDInitCore_DMWiFiSupported(void) { return DMWiFiSupported(); }
MSBD_INTERNAL void MSBDInitCore_DMBattApplyPref(BOOL on) { DMBattApplyPref(on); }
MSBD_INTERNAL void MSBDInitCore_DMBattCCLight(BOOL lit) { DMBattCCLight(lit); }
MSBD_INTERNAL void MSBDInitCore_DMBattInsideApplyPref(BOOL on) { DMBattInsideApplyPref(on); }
MSBD_INTERNAL void MSBDInitCore_DMAirPodsApplyPref(BOOL on) { DMAirPodsApplyPref(on); }
MSBD_INTERNAL void MSBDInitCore_DMLAScreenOn(void) { DMLAScreenOn(); }
MSBD_INTERNAL void MSBDInitCore_DMAudioRepublishSaved(void) { DMAudioRepublishSaved(); }
MSBD_INTERNAL int MSBDInitCore_MSBDPrewarmAppsStored(CFTypeRef v) { return MSBDPrewarmAppsStored(v); }
MSBD_INTERNAL int MSBDInitCore_MSBDPrewarmAppsOn(int stored, unsigned long long ramBytes) { return MSBDPrewarmAppsOn(stored, ramBytes); }
MSBD_INTERNAL unsigned long long MSBDInitCore_MSBDPrewarmRAM(void) { return MSBDPrewarmRAM(); }
MSBD_INTERNAL int MSBDInitCore_MSBDSpotlightCameUp(int shownNow, int shownWhenOpened) { return MSBDSpotlightCameUp(shownNow, shownWhenOpened); }
MSBD_INTERNAL int MSBDInitCore_MSBDSpotlightStillFromOpen(int shownNow, int shownWhenOpened) { return MSBDSpotlightStillFromOpen(shownNow, shownWhenOpened); }
MSBD_INTERNAL int MSBDInitCore_MSBDCoverSheetCameUp(int shownNow, int shownWhenOpened) { return MSBDCoverSheetCameUp(shownNow, shownWhenOpened); }
MSBD_INTERNAL int MSBDInitCore_MSBDCoverSheetStillFromOpen(int shownNow, int shownWhenOpened) { return MSBDCoverSheetStillFromOpen(shownNow, shownWhenOpened); }
MSBD_INTERNAL int MSBDInitCore_MSBDMenuClosesOnFront(int barMenuOpen, int onIPadScreen, int frontChanged) { return MSBDMenuClosesOnFront(barMenuOpen, onIPadScreen, frontChanged); }
MSBD_INTERNAL __typeof__(gDMInCtor) *MSBDInitCore_gDMInCtor_ref(void) { return &gDMInCtor; }
MSBD_INTERNAL __typeof__(kLogoKey) *MSBDInitCore_kLogoKey_ref(void) { return &kLogoKey; }
MSBD_INTERNAL __typeof__(kTabularFontKey) *MSBDInitCore_kTabularFontKey_ref(void) { return &kTabularFontKey; }
MSBD_INTERNAL __typeof__(kIntendedAlphaKey) *MSBDInitCore_kIntendedAlphaKey_ref(void) { return &kIntendedAlphaKey; }
MSBD_INTERNAL __typeof__(gScrollMenus) *MSBDInitCore_gScrollMenus_ref(void) { return &gScrollMenus; }
#if DEBUG
MSBD_INTERNAL void MSBDInitCore_DMTestFlagTurnsInit(void) { DMTestFlagTurnsInit(); }
#endif
MSBD_INTERNAL BOOL MSBDInitCore_DMSkipLockWanted(void) { return DMSkipLockWanted(); }
MSBD_INTERNAL BOOL MSBDInitCore_DMNoPasscodeSet(void) { return DMNoPasscodeSet(); }
MSBD_INTERNAL BOOL MSBDInitCore_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL BOOL MSBDInitCore_DMTryUnlockMode2(id mgr, int n) { return DMTryUnlock(mgr, 2, n); }   // (mode 2 only: see MSBDCoreInitCore.h)
MSBD_INTERNAL void MSBDInitCore_DMHideAppBarItemsOf(UIView *fg) { DMHideAppBarItemsOf(fg); }
MSBD_INTERNAL __typeof__(gWelcomeWindow) *MSBDInitCore_gWelcomeWindow_ref(void) { return &gWelcomeWindow; }
