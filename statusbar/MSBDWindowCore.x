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
// (1.8.9.9 split) kept out of line, as in the one-file build where more than one function called them: alone in this file the
// compiler would build them into their caller, and a crash in their code would then turn off the caller's switch (tools/crashmap-rules.txt)
static BOOL DMSMKeyIsApp(NSString *key) __attribute__((noinline));   // (statusbar/SMWindowKey.h; alone here in MSBDAppsWithWindowsAway, through MSWRecordIsWindowHere)
static inline UIWindowScene *MSBDMainWindowScene(void) __attribute__((noinline));   // (common/AlertQueue.h; alone here in DMMainSwitcherController)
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
#include "../common/AerialTap.h"   // (Aerial's switch off for the length of a tap)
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
#import "../common/KeyboardPillRule.h"   // (the Keyboard Button's iPadOS gate and stored default, shared with the Settings row and the pref read)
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
#import "MSBDWindowCoreInternal.h"
// (forward declarations StatusBar.x had for the code below)
MSBD_WINDOW_CORE_SHARED DMEngine DMActiveEngine(void);
static void DMAerialClose(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED double DMAerialCloseForQuit(NSString *bundleID);   // (Aerial 5.1+: the window's own close animation first; the delay before the app is ended)
MSBD_WINDOW_CORE_SHARED int DMAppPid(NSString *bundleID);   // (below, with DMAppForBundle)
MSBD_WINDOW_CORE_SHARED SBApplication *DMAppForBundle(NSString *bundleID);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrame(NSString *name);
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneForeground(id scene);
static void DMRunHeldForBack(void);   // (a launch Fit's question held as the screen went off: with the other follow-ups, DMHoldUntilBack)
static void DMAerialKeyboardOut(NSString *why);
MSBD_WINDOW_CORE_SHARED CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED BOOL DMHasWindowFor(NSString *bundleID);

// (forward declarations StatusBar.x had for the code below)
static int DMDockPositionRead(void);
MSBD_WINDOW_CORE_SHARED int DMDockSideNow(CGSize screen);   // (the side the Dock stands on, 0 at the bottom)
static CGRect DMDockSideDesktopOf(CGSize shape, int side);
static BOOL DMDockAutoHides(void);   // (Settings > Dock > Automatically Hide and Show the Dock, 1.8.4: the Dock takes no room while it hides itself -- near DMUsableArea)
static void DMDockAutoHideSMTick(BOOL smOn);   // (... and Stage Manager's own Dock tick kept matching it, with the Stage Manager engine)
static void DMDockAutoHideSyncSM(NSString *why);
static int gDMDockAutoHideTaken;   // (the answer the room for windows stands on; defined with the rest, near DMDockSideNow)
MSBD_WINDOW_CORE_SHARED int DMDockRoomNow(void);     // (the answer taken now: 1 / 0, -1 not known yet -- the Dock part not loaded)
MSBD_WINDOW_CORE_SHARED int DMDockRoomSaved(void);   // (the answer saved with the windows: DockAutoHide.h MSBDRoomToSave)
MSBD_WINDOW_CORE_SHARED BOOL DMDockRoomChangedSinceSave(void);   // (the windows placed for another answer than the one taken now: MSBDRoomAtStart, known only)
static BOOL DMDockAutoHideLive(BOOL *loaded);
static int DMDockAutoHideStoredOn(void);
static BOOL DMDockAutoHidesOn(UIScreen *s);   // (1.8.7: one display's Dock hiding itself -- its own setting; the iPad's screen DMDockAutoHides())
static BOOL DMDockAutoHidesForIdentity(id identity);   // (... by a stage's display)
static BOOL DMDockAutoHideAnyTakenOn(void);   // (another display's room stands on a Dock hiding itself)
// ==== the prewarm quit set ========================================================================================================================
MSBD_WINDOW_CORE_SHARED SBApplication *DMFrontApp(void) {
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    return [sb respondsToSelector:@selector(_accessibilityFrontMostApplication)]
               ? [sb _accessibilityFrontMostApplication] : nil;
}
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return DMFrontApp(); }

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
static BOOL gTidyKeyboardPill = NO;    // Settings > Keyboard: the keyboard / microphone pill moves to the status bar (iPadOS 15, on by default: common/KeyboardPillRule.h)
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
MSBD_WINDOW_CORE_SHARED int gAerialFlavor = -1;   // -1 not checked yet, 0 unusable, 3 = real (3.0) names, 5 = resolved obfuscated names
static int gA5PrefsState = 0;   // 0 not decided yet, 1 held (Aerial 5.0 is our engine), 2 given back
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
MSBD_WINDOW_CORE_SHARED SEL DMAerialSel(NSString *name) {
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
MSBD_WINDOW_CORE_SHARED double DMProcessAge(void) {   // seconds since this SpringBoard process started
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()};
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0) return 1e9;
    struct timeval now; gettimeofday(&now, NULL);
    return (now.tv_sec - kp.kp_proc.p_starttime.tv_sec) + (now.tv_usec - kp.kp_proc.p_starttime.tv_usec) / 1e6;
}
// iPadOS 17+ (untested versions) and "SpringBoard is still starting" (first 8 s), both asked on every scene update and layout there: cached -- the
// version never changes, and once the start is over it stays over (the age needs a sysctl each time).
MSBD_WINDOW_CORE_SHARED BOOL DMNewOS(void) { static int v = -1; if (v < 0) v = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17; return v; }
// (forward declarations StatusBar.x had for the code below)
static void DMInvalidateEngineCache(void);
// ---- The status bar's classes (1.2.4, issue #5). iPadOS 15/16: SpringBoard's status bar is UIKit's (UIStatusBarWindow > UIStatusBar_Modern >
// Settings > Mac Status Bar > Enable Windowing (its own switch, above Window Engine, not one of that picker's choices any more): on by default. An
// existing install that had "Off" picked in the old Window Engine picker (before this switch existed) is honoured the same way, once, so nobody who
// had windowing off gets it back on for free.
// Cached like DMActiveEngine (kept a second, dropped on a preferences change): it read the preferences on every call, and the Stage Manager engine
// asks through DMSMEngine() on every touch event and every window card / grabber layout (logic test 29 Sep, P1).
// Turned off, it is off from the next respring on, as its question says ("Later"): an engine whose library is loaded goes on until then. Taken as gone at once,
// Apple's Stage Manager came on beside it ten seconds later, its own settings were given back while it ran, and the Window menu and a display's desktop went
// with its windows still up (694). Stage Manager as the engine has no library: it goes off in its own time, as before.
static BOOL gWindowingRan;   // (on as this SpringBoard started)
MSBD_INTERNAL BOOL MSBDStage_DMSMThirdPartyLoaded(void);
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
    if (!on && gWindowingRan && MSBDStage_DMSMThirdPartyLoaded()) on = YES;
    gDMWindowingCache = on; gDMWindowingCacheAt = now;
    return on;
}
MSBD_INTERNAL void MSBDWin_DMWindowingNoteStart(void);
MSBD_INTERNAL void MSBDWin_DMWindowingNoteStart(void) { gWindowingRan = NO; gDMWindowingCache = -1; gWindowingRan = DMWindowingEnabled(); }   // (once, when the settings are first read)
// The user has windows off -- by the switch of today, or by the old picker's "Off" where the switch was never touched. (652: an icon's tap asked the picker
// alone. With an old "Off" in it and the switch on again, every app opened full screen; with the switch off, Aerial still took the tap.) Not with the stock
// status bar: the engine runs on its own there.
static BOOL DMWindowingIsOff(void) { return !gStockBar && !DMWindowingEnabled(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowingIsOff(void);
MSBD_INTERNAL BOOL MSBDWin_DMWindowingIsOff(void) { return DMWindowingIsOff(); }
static DMEngine DMActiveEngineUncached(void);
// Cached: it read the preferences on every one of its ~95 call sites (several per 0.2 s tick). The answer is kept for a second, dropped at once on
// a preferences change (DMPrefsChanged) and whenever one of the things it depends on changes (the crash-loop guard, Aerial's flavour, the engine pick).
static int gDMEngineCache = -1;
static CFTimeInterval gDMEngineCacheAt = 0;
static BOOL gDMEngineCacheGuard = NO; static int gDMEngineCacheFlavor = -1; static __unsafe_unretained NSString *gDMEngineCachePref = nil;
MSBD_INTERNAL void MSBDSceneDeskSoon(NSString *why);   // (DisplayDesk.h)
static void DMInvalidateEngineCache(void) { gDMEngineCache = -1; gDMWindowingCache = -1; }
MSBD_WINDOW_CORE_SHARED DMEngine DMActiveEngine(void) {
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
        dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; DMDotsApply(); DMCornerGrabSync(); MSBDSceneDeskSoon(@"the engine changed"); });   // (and the dots + corner drag: DMDotsApply, DMCornerGrabSync; the desktop on another display belongs to an engine)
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
MSBD_WINDOW_CORE_SHARED void DMSetFitEnabled(BOOL on) {
    gFitCache = on; gFitCacheAt = CACurrentMediaTime();
    CFPreferencesSetValue(CFSTR("fitToWindow"), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
MSBD_WINDOW_CORE_SHARED BOOL DMFitEnabled(void) {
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
MSBD_WINDOW_CORE_SHARED BOOL DMWindowedLaunchOn(void) {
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
MSBD_WINDOW_CORE_SHARED void DMSetWindowedLaunch(BOOL on) {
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
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID);         // (372: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID);   // (372: MSBDWebAppDock.m)
// Opens the app as a MilkyWay window. MilkyWay hooks +[SBIconView activateShortcut:withBundleIdentifier:forIconView:] and
// reacts to a shortcut item of type "jp.yuri.milkyway3.launchinwindow" (its Home Screen long-press "Launch As Window"), so
// we hand it the same kind of item. Without MilkyWay the stock method would reject it and abort, so it is only called
// when MilkyWay's window class exists. The app must not be in front any more.
MSBD_WINDOW_CORE_SHARED void DMLaunchAsWindow(NSString *bundleID) {
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;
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


static void DMCollectClassNames(UIView *v, int depth, NSMutableArray *out) {
    [out addObject:NSStringFromClass([v class])];
    if (depth < 9) for (UIView *s in v.subviews) DMCollectClassNames(s, depth + 1, out);
}
// (forward declarations StatusBar.x had for the code below)
static void DMPlaceKeyboardPill(void);
MSBD_WINDOW_CORE_SHARED BOOL DMSpotlightShown(void);
static BOOL DMSpotlightShownOn(UIWindowScene *scene);
// ---- the active app: whichever is frontmost, windowed or full screen ---------------------------------------------------
// SpringBoard's own "front app" only knows full-screen apps. When MilkyWay windows are in front of everything (over a full-screen
// app, or alone on the Home Screen) the topmost window's app is the one you are using, so the status bar shows that one.
MSBD_WINDOW_CORE_SHARED UIView *DMTopWindow(void) {   // the frontmost MilkyWay window that is on screen
    Class viewClass = objc_getClass("AXWindowView");
    UIView *top = nil;
    for (UIView *v in DMMilkyWayLayer().subviews)
        if (viewClass && [v isKindOfClass:viewClass] && !DMWindowMinimized(v) && !v.hidden) top = v;
    return top;
}
MSBD_WINDOW_CORE_SHARED SBApplication *DMAppForBundle(NSString *bundleID) {
    Class c = objc_getClass("SBApplicationController");
    SEL shared = NSSelectorFromString(@"sharedInstance");
    id controller = [c respondsToSelector:shared] ? ((id (*)(id, SEL))objc_msgSend)((id)c, shared) : nil;
    SEL lookup = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    return bundleID.length && [controller respondsToSelector:lookup] ? ((id (*)(id, SEL, id))objc_msgSend)(controller, lookup, bundleID) : nil;
}
// The app's process now, as SpringBoard has it: its pid; 0: none; -1: one that is starting (SpringBoard keeps a process record for the app from
// -[SBApplication _processWillLaunch:] on, before the process has its pid).
MSBD_WINDOW_CORE_SHARED int DMAppPid(NSString *bundleID) {
    SBApplication *app = DMAppForBundle(bundleID);
    SEL stateSel = NSSelectorFromString(@"processState"), pidSel = NSSelectorFromString(@"pid");
    id ps = [app respondsToSelector:stateSel] ? ((id (*)(id, SEL))objc_msgSend)(app, stateSel) : nil;
    if (!ps) return 0;
    int pid = [ps respondsToSelector:pidSel] ? ((int (*)(id, SEL))objc_msgSend)(ps, pidSel) : 0;
    return pid > 0 ? pid : -1;
}
static BOOL DMWindowsInFront(void) {
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) return DMTopStage() != nil && DMDesiredWindowLevel() > 10.0;   // above the apps unless they are behind a full-screen app
    return DMTopWindow() != nil && DMDesiredWindowLevel() > 10.0;
}
static NSString *gPendingFrontBundle = nil;   // a window that was turned into a full-screen app: it is the active app from the moment its window is gone, before SpringBoard reports it
static CFTimeInterval gPendingFrontUntil = 0;
// Windows are considered "in front" for status bar purposes (whose name and traffic lights show) unless the full-screen app behind them was the one
// last tapped — see gFullScreenActivatedBundle above.
MSBD_WINDOW_CORE_SHARED BOOL DMWindowsOwnStatusBar(void) {
    // (Stage Manager as the engine: its front window is a window -- with its own traffic lights, so the menu bar shows none -- unless it is in native
    //  full screen, where the menu bar's lights are its lights, as with every engine)
    if (DMSMEngine()) return DMSMFrontWindowBundle().length > 0 && !DMSMFrontIsFullScreen();   // (a TV window in front: the iPad has no front app of its own)
    if (!DMWindowsInFront()) return NO;
    if (gFullScreenActivatedBundle.length && [gFullScreenActivatedBundle isEqualToString:[DMFrontApp() bundleIdentifier]]) return NO;
    return YES;
}
// (forward declarations StatusBar.x had for the code below)
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrame(NSString *name);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneFrame(id scene, CGRect frame);
MSBD_WINDOW_CORE_SHARED CGRect DMUsableArea(void);
static BOOL DMDockOnScreen(void);
static CGFloat DMDockCenterX(void);
static CGPoint DMScreenToNative(CGPoint s, long orientation, CGSize native);
static CGFloat DMKeyboardQuarterTurn(long appSide, long screenSide);   // (with DMFixKeyboardHostIOS15)
static long DMSceneSide(id scene);
MSBD_WINDOW_CORE_SHARED NSString *DMSMNewestKeyIn(id stage);   // (below: a stage's newest window by its last interaction)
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
#if MSBD_EXT15
    // (the iPadOS 15 desktop on an external display: the app in front there counts too. The iPad beside it shows its Home Screen, so the time was
    //  halved, and the lock hides that desktop: with Auto-Lock at 2 minutes the display went dark after one)
    if (DM_EXT15 && !now) { NSString *there = MSBExt15TVActiveBundle(); if (there.length) { now = YES; activeBundle = there; } }
#endif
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
@implementation DMWeakScene
@end
MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, DMWeakScene *> *gSceneByID = nil;   // identifier -> the FBScene (weak), collected as updates pass by
MSBD_WINDOW_CORE_SHARED NSMutableDictionary<NSString *, NSNumber *> *gSceneUpdateTime = nil;   // identifier -> when its last settings update went by
// identifier -> the frame DMSetSceneFrame most recently sent for it. Read by the accessibilitySceneFrame override below (Aerial-parity
// fix, see there for the full reasoning); written at the single chokepoint every windowing/un-windowing frame change already goes
// through, so this never needs its own separate set/clear call sites.
static NSMutableDictionary<NSString *, NSValue *> *gAccessibilitySceneFrame = nil;
// ---- which of a windowed app's scenes its window shows (2026-09-25) ----
MSBD_WINDOW_CORE_SHARED NSString *gFullFrameGuardBundle = nil;
MSBD_WINDOW_CORE_SHARED CFTimeInterval gFullFrameGuardUntil = 0;
MSBD_WINDOW_CORE_SHARED NSString *gGoingFullBundle = nil;   // (green: the app whose window was just closed to open it full screen -- DMKeepGoingFullForeground)
MSBD_WINDOW_CORE_SHARED CFTimeInterval gGoingFullUntil = 0;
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
MSBD_WINDOW_CORE_SHARED double DMAerialCloseForQuit(NSString *bundleID) {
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
MSBD_INTERNAL id MSBDCornerGrabSceneCompletion(id scene, id settings, id completion);
static BOOL gCGForwardingCompletion = NO;
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
%group MSBDWindowCoreMain   // (Wave 2 M07: the FBScene hook, ungrouped until now, in the module's mainhooks group)
// ---- a window's scene frame as its app reads it: in the display's own space (iPadOS 15, Aerial) ----
%hook FBScene
- (void)updateSettings:(id)settings withTransitionContext:(id)context completion:(id)completion {
    if (DMSceneHookStandsAside()) {
        %orig;
        return;
    }
    settings = DMKeepGoingFullForeground(self, settings, context);
    settings = DMKeepGoingWindowForeground(self, settings, context);   // (259c: the way into a window, the Home transaction's end)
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
#if MSBD_EXT15
    if (DM_EXT15) settings = MSBExt15TVSceneSettings(self, settings);   // (the iPadOS 15 TV desktop: a scene on the TV keeps the TV geometry)
#endif
    if (gA5PicStages.count) completion = DMA5PicCompletion(self, settings, completion);   // (Aerial 5: a window's corner just let go -- the app's picture is held until it has laid itself out)
    if (!gCGForwardingCompletion) completion = MSBDCornerGrabSceneCompletion(self, settings, completion);
    settings = DMWindowSettingsForApp(self, settings);   // (last: a window's frame in the display's space, as its app reads it)
    %orig(settings, context, completion);
}
- (void)updateSettings:(id)settings withTransitionContext:(id)context {
    if (DMSceneHookStandsAside()) {
        %orig;
        return;
    }
    settings = DMKeepGoingFullForeground(self, settings, context);
    settings = DMKeepGoingWindowForeground(self, settings, context);   // (259c: the way into a window, the Home transaction's end)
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
                DMKeptForegroundStyle(copy, self, windowed);   // (1.8.9.9, 190-F8: and today's Light / Dark)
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
#if MSBD_EXT15
    if (DM_EXT15) settings = MSBExt15TVSceneSettings(self, settings);   // (the iPadOS 15 TV desktop: a scene on the TV keeps the TV geometry)
#endif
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
    {   // (Aerial 5 resize + 259 corner-drag scene-committed hand-off: upgrade to the 3-arg method when watching for layout completion)
        id done = gA5PicStages.count ? DMA5PicCompletion(self, settings, nil) : nil;
        done = MSBDCornerGrabSceneCompletion(self, settings, done);
        if (done) {
            gCGForwardingCompletion = YES;
            ((void (*)(id, SEL, id, id, id))objc_msgSend)(self, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), settings, context, done);
            gCGForwardingCompletion = NO;
            return;
        }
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
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneFrame(id scene, CGRect frame) {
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
            id cgDone = MSBDCornerGrabSceneCompletion(scene, mutable, (id)done);
            _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$completion$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:completion:"), DMWindowSettingsForApp(scene, mutable), context, cgDone);
        } else
#if DEBUG
        if (DMTestFlag("/tmp/msb-scenecompl")) {   // (debug: when FrontBoard calls the update's completion, and when the app's own interface orientation follows)
            CFTimeInterval t0 = CACurrentMediaTime();
            NSString *sidLog = nil; @try { sidLog = [scene valueForKey:@"identifier"]; } @catch (id e) {}
            void (^done)(long) = ^(long arg) { DMLog([NSString stringWithFormat:@"[scenecompl] %@: completion after %.0f ms (arg %ld)", sidLog, (CACurrentMediaTime() - t0) * 1000.0, arg & 0xff]); };
            id withPic = gA5PicStages.count ? DMA5PicCompletion(scene, mutable, done) : (id)done;   // (Aerial 5: a corner just let go -- see DMA5PicCompletion)
            withPic = MSBDCornerGrabSceneCompletion(scene, mutable, withPic);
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
            // (no corner-drag completion here (259-R1): the plain send goes on into our three-argument hook, which runs the whole settings chain --
            //  Menu Bar Size, portrait, veto hold, Zetsu flex -- and adds the corner drag's hand-off completion itself; wrapped here, the send went
            //  straight to FrontBoard's three-argument method past that chain while a corner drag waited for the app's first window-sized frame)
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
MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneForeground(id scene) {
    if (!DMSceneAlive(scene)) return NO;   // (never pull an ending scene back: see DMSceneAlive)
    @try {
        id settings = [scene valueForKey:@"settings"];
        id mutable = [settings mutableCopy];
        if (![mutable respondsToSelector:NSSelectorFromString(@"setForeground:")]) return NO;
        ((void (*)(id, SEL, BOOL))objc_msgSend)(mutable, NSSelectorFromString(@"setForeground:"), YES);
        DMKeptForegroundStyle(mutable, scene, nil);   // (1.8.9.9, 190-F8: back after the unlock with today's Light / Dark)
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
#if MSBD_EXT15
        if (DM_EXT15 && MSBExt15SettingsOnOtherDisplay(settings)) return NO;   // (an app on the iPadOS 15 TV desktop keeps running while its iPad window is hidden)
#endif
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
MSBD_WINDOW_CORE_SHARED BOOL DMSetAppForeground(NSString *bundleID, id scene, BOOL fg) { return fg ? DMSetSceneForeground(scene) : DMSetSceneBackground(scene); }
// ---- Window menu: sizes and places of the active app's window --------------------------------------------------------
// The area windows may use: below the status bar, above the Dock, with a small margin.
// (forward declarations StatusBar.x had for the code below)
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
MSBD_WINDOW_CORE_SHARED int DMDockSideNow(CGSize screen) {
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
MSBD_WINDOW_CORE_SHARED int DMDockRoomNow(void) {   // (DockAutoHide.h MSBDRoomNowFrom: switched off or not there, the shown Dock's room -- the re-review's Low 1)
    BOOL loaded = NO; (void)DMDockAutoHideLive(&loaded);
    return MSBDRoomNowFrom(loaded, loaded && DMDockAutoHides(), DMDockPartSwitchedOn(), DMProcessAge());
}
MSBD_WINDOW_CORE_SHARED int DMDockRoomSaved(void) { return MSBDRoomToSave(gDMWindowsRoomPending, DMDockRoomNow()); }
MSBD_WINDOW_CORE_SHARED BOOL DMDockRoomChangedSinceSave(void) { return MSBDRoomAtStart(gDMWindowsRoomPending, DMDockRoomNow()) == MSBDRoomChanged; }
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
static int gDMAutoHideTrollPad = -1;       // (asked once: one put on or taken off while SpringBoard runs counts from its next start, as its answers do)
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
MSBD_WINDOW_CORE_SHARED NSString *DMSMNewestKeyIn(id stage) {   // (the newest window of a stage by its last interaction; nil for none)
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
    if (gDMAutoHideTrollPad < 0) gDMAutoHideTrollPad = MSBDStageManagerTrollPad() ? 1 : 0;
    int trollPad = gDMAutoHideTrollPad;
    int ours = DMDockAutoHideStoredInt(CFSTR(kMSBDAutoHideKey)), stored = DMDockAutoHideStoredInt(CFSTR(kMSBDAutoHideSyncedKey));
    int reader = DMDockAutoHideStoredInt(CFSTR(kMSBDAutoHideReaderKey)), synced = MSBDAutoHideSyncedNow(stored, reader, trollPad);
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
    if (stored != value) {
        CFPreferencesSetValue(CFSTR(kMSBDAutoHideSyncedKey), value ? kCFBooleanTrue : kCFBooleanFalse, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        wrote = YES;
    }
    if ((reader > 0) != (trollPad > 0)) {
        CFPreferencesSetValue(CFSTR(kMSBDAutoHideReaderKey), trollPad ? kCFBooleanTrue : kCFBooleanFalse, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        wrote = YES;
        DMLog([NSString stringWithFormat:@"[autohide] TrollPad %@ since the last sync: our switch (%d) says so, not Stage Manager's Dock tick (%d)", trollPad ? @"came" : @"went", ours, apple]);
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
MSBD_WINDOW_CORE_SHARED double gDMDockSideStripHeld = -1.0;   // (> 0: the strip the windows' layouts are read against before a change of thickness is followed)
MSBD_WINDOW_CORE_SHARED MSBDDockStripState gDMDockStrip = { 0, -1.0, 0, 0 };   // (DockSide.h MSBDDockSideStripStep; placed: set by DMDockPositionMoved, below)
MSBD_WINDOW_CORE_SHARED double gDMDockSideStripUsed = 0;   // (the strip the last look gave the desktop: what a placement just made stands against)
static double DMDockSideStripNow(CGSize screen, int side) {
    if (gDMDockSideStripHeld > 0) return gDMDockSideStripHeld;
    double measured = -1.0; BOOL other = NO;
    for (UIWindow *w in DMAllWindows()) {
        if (DMExternalScreenOf(w)) continue;   // (the iPad's Dock: a display of the iPad's size has one as well)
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
MSBD_WINDOW_CORE_SHARED CGRect DMUsableArea(void) {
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
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || DMExternalScreenOf(w)) continue;   // (the iPad's, also beside a display of its size)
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
        if (w.hidden || w.alpha < 0.01 || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || DMExternalScreenOf(w)) continue;   // (the iPad's)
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
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || DMExternalScreenOf(w)) continue;   // (another display has a Dock of its own, 1.9.5.3)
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
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameWindow(NSString *name);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrame(NSString *name) { return DMA5StageFromWindow(DMLayoutFrameWindow(name)); }   // (Aerial 5.x: the stage that draws that window)
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameWindow(NSString *name) { return DMWindowSlotInArea(name, DMUsableArea(), [UIScreen mainScreen].bounds.size); }
// Every layout reaches the edges of the desktop it is cut from (KT, 31 Oct, replacing the 26 pt side margin of 1.4.1 L-3 option A): Fill, the halves,
// the quarters and Fit to Window's tiles touch the screen's side edges, start right under the menu bar and end where the usable area ends above the
// Dock (DMUsableArea) -- on every engine, in Stage Manager's stage areas and on the TV; only the gap between tiles stays (g below). The engines'
// own limits are dealt with where they are (Stage Manager iPadOS 17+: DMSMHookEdgeReach17).
// The gap between tiles: 6 pt on every engine (KT, 31 Oct: smaller than the 10 pt before; even, so the halves of an even screen width are equal),
// exactly that much -- the right and bottom tiles start g after the left and top ones and take the rest (a fractional usable height made the
// bottom gap up to 1.5 pt wider when both halves were cut alike).
static const CGFloat kLayoutTileGap = 6.0;
MSBD_WINDOW_CORE_SHARED CGFloat DMCenterTopFor(CGSize screen) {   // the middle place's top on that screen: 12 pt under the menu bar (36 on a 24 pt bar), the TV's too
    CGSize main = [UIScreen mainScreen].bounds.size;
    return CGSizeEqualToSize(screen, main) || CGSizeEqualToSize(screen, CGSizeMake(main.height, main.width)) ? MSBDMenuBarCenterTop(DMMenuBarHeight()) : MSBDMenuBarCenterTop(DMTVBarHeight());
}
MSBD_WINDOW_CORE_SHARED CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) {   // (u: the usable desktop of that screen -- the iPad's, or the TV's)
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
MSBD_WINDOW_CORE_SHARED CGRect DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen) {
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
static const void *kPillMovedKey = &kPillMovedKey, *kPillStyleKey = &kPillStyleKey, *kPillSavedLevelKey = &kPillSavedLevelKey, *kPillOurLevelKey = &kPillOurLevelKey, *kPillMenuWasOpenKey = &kPillMenuWasOpenKey, *kPillStandInKey = &kPillStandInKey;
static CFTimeInterval gPillMovedAt = -100.0;   // when DMPlaceKeyboardPillIn last kept a pill moved (DMPlaceKeyboardPill)
static BOOL gPillMovedAny = NO;                // any pill window stayed moved on the last pass (guarantees restore even after >5 s screen-off)
static BOOL gPillMenuOpen = NO;                // an app's context menu for the moved keyboard button is currently open
static int gPillMenuPid = 0;                   // PID of the app owning the open pill context menu
static CGFloat gPillTransientFloor = 0.0;      // main-screen visible SBTransientOverlayWindow level + 1.0 from DMMeasureKeyboardHosts
static int gPillPosNotifyTok = -1, gPillMenuNotifyTok = -1;
static uint64_t gPillLastPublishedPos = 0ULL;
static BOOL gPillPassPosActive = NO, gPillPassStandIn = NO;
static long gPillPassOrientation = 1;
static CGPoint gPillPassKeyBottom = {0.0, 0.0}, gPillPassStandInKB = {0.0, 0.0}, gPillPassStandInMic = {0.0, 0.0};
static CGFloat gPillPassStandInScale = 0.52;
static UIColor *gPillPassStandInTint = nil;
static MSBDKeyboardPillPlace gPillPlace;       // (KeyboardPillRule.h: when the button leaves the menu bar and when it comes back, 1089)
static CGFloat gPillPlaceWidth = 0.0;          // the screen's width gPillPlace.x is for

static UIView *DMPillActiveScreenBar(void) {
    UIWindow *sbw = DMStatusBarWindow();
    UIScreen *mainScreen = [UIScreen mainScreen];
    UIView *fallback = nil;
    for (UIView *c in gCopies) {
        if (!c || c.hidden || c.alpha < 0.01 || !c.window || c.window.hidden || c.bounds.size.width < 300.0) continue;
        if (c.window.screen && c.window.screen != mainScreen) continue;
        if (!CGAffineTransformIsIdentity(c.transform)) continue;
        if (sbw && c.window == sbw) return c;
        if (!fallback) fallback = c;
    }
    return fallback;
}

// Reads the left menu titles' end and the leftmost visible right-side status bar item directly from the main status bar copy so companion
// items placed after dm_layoutLogoBody are respected with normal 8*k bar spacing and menu titles are never overlapped.
static void DMPillBarNeighbours(CGFloat *outTitlesEnd, CGFloat *outRightLeft) {
    CGFloat titlesEnd = 0.0, rightLeft = gStatusIconsLeft;
    UIView *fg = rightLeft > 100.0 ? DMPillActiveScreenBar() : nil;
    if (fg) {
        NSNumber *te = objc_getAssociatedObject(fg, @selector(dm_layoutLogoBody));
        if ([te isKindOfClass:[NSNumber class]]) titlesEnd = [te doubleValue];
        CGFloat barW = fg.bounds.size.width;
        CGFloat minRightX = MAX(titlesEnd + 4.0, barW * 0.35);
        Class btnCls = objc_getClass("DMAXButton");
        NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithArray:fg.subviews];
        while (stack.count) {
            UIView *v = stack.lastObject;
            [stack removeLastObject];
            if (!v || v.hidden || v.alpha < 0.01) continue;
            if (btnCls && [v isKindOfClass:btnCls]) continue;   // transparent padded touch wrapper around a label or icon
            BOOL plainContainer = [v isMemberOfClass:[UIView class]] || [v isKindOfClass:[UIScrollView class]];
            if (plainContainer) {
                if (v.clipsToBounds && (v.bounds.size.width < 1.0 || v.bounds.size.height < 1.0)) continue;
                if (v.subviews.count > 0) { [stack addObjectsFromArray:v.subviews]; continue; }
                CGFloat bga = 0.0;
                if (v.backgroundColor) [v.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&bga];
                if (!v.layer.contents && bga <= 0.01) continue;   // empty layout region container
            }
            CGRect r = [v convertRect:v.bounds toView:fg];
            if (!(r.size.width >= 2.0) || !(r.size.height >= 2.0) || r.size.width > barW * 0.25) continue;
            CGFloat x = CGRectGetMinX(r);
            if (x >= minRightX && x < rightLeft) rightLeft = x;
        }
    }
    if (outTitlesEnd) *outTitlesEnd = titlesEnd;
    if (outRightLeft) *outRightLeft = rightLeft;
}

static void DMPillPublishPos(BOOL active, long orientation, CGPoint keyBottomScreen) {
    uint64_t want = MSBDKeyboardPillPosPack(active, orientation, keyBottomScreen.x, keyBottomScreen.y);
    if (gPillPosNotifyTok == -1) {
        if (!want) return;
        int tok = -1;
        if (notify_register_check(kMSBDKeyboardPillPosNotify, &tok) == NOTIFY_STATUS_OK && tok != -1) gPillPosNotifyTok = tok;
    }
    if (gPillPosNotifyTok == -1) return;
    if (want == gPillLastPublishedPos) return;
    gPillLastPublishedPos = want;
    notify_set_state(gPillPosNotifyTok, want);
}

static void DMPlaceKeyboardPill(void);
static void DMPillSyncMenuState(void) {
    if (gPillMenuNotifyTok == -1) {
        int tok = -1;
        if (notify_register_dispatch(kMSBDKeyboardPillMenuNotify, &tok, dispatch_get_main_queue(), ^(int t) {
            (void)t;
            DMPlaceKeyboardPill();
        }) == NOTIFY_STATUS_OK && tok != -1) gPillMenuNotifyTok = tok;
    }
    if (gPillMenuNotifyTok == -1) { gPillMenuOpen = NO; gPillMenuPid = 0; return; }
    uint64_t word = 0;
    int pid = 0;
    if (notify_get_state(gPillMenuNotifyTok, &word) == NOTIFY_STATUS_OK && MSBDKeyboardPillMenuUnpack(word, &pid)) {
        if (pid == (int)getpid() || kill(pid, 0) == 0) {
            gPillMenuOpen = YES;
            gPillMenuPid = pid;
            return;
        }
        notify_set_state(gPillMenuNotifyTok, 0ULL);
    }
    gPillMenuOpen = NO;
    gPillMenuPid = 0;
}

static void DMPillSyncWindowLevel(UIView *pillWindow, BOOL move, BOOL menuOpen) {
    if (![pillWindow isKindOfClass:[UIWindow class]] || ![NSStringFromClass([pillWindow class]) isEqualToString:@"SBMedusaHostedKeyboardWindow"]) return;
    UIWindow *w = (UIWindow *)pillWindow;
    NSNumber *saved = objc_getAssociatedObject(w, kPillSavedLevelKey);
    NSNumber *ours = objc_getAssociatedObject(w, kPillOurLevelKey);
    if (saved && ours && fabs(w.windowLevel - [ours doubleValue]) > 0.05) {
        // SpringBoard itself changed windowLevel (e.g. 20.0 -> 1058.2 when Spotlight's transient overlay presented): adopt it and never pull it down.
        saved = @(w.windowLevel);
        objc_setAssociatedObject(w, kPillSavedLevelKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(w, kPillOurLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ours = nil;
    }
    if (move) {
        UIWindow *sbw = DMStatusBarWindow();
        CGFloat barLevel = sbw ? sbw.windowLevel : 999.0;
        CGFloat floorLevel = menuOpen ? MAX(barLevel + 2.0, 1045.0) : (barLevel + 2.0);
        if (gPillTransientFloor > floorLevel) floorLevel = gPillTransientFloor;
        CGFloat baseLevel = saved ? [saved doubleValue] : w.windowLevel;
        CGFloat wantLevel = MAX(baseLevel, floorLevel);
        if (wantLevel > baseLevel + 0.05) {
            if (!saved) objc_setAssociatedObject(w, kPillSavedLevelKey, @(baseLevel), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (fabs(w.windowLevel - wantLevel) > 0.05) w.windowLevel = wantLevel;
            objc_setAssociatedObject(w, kPillOurLevelKey, @(wantLevel), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (ours) {
            if (fabs(w.windowLevel - baseLevel) > 0.05) w.windowLevel = baseLevel;
            objc_setAssociatedObject(w, kPillSavedLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(w, kPillOurLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else if (saved) {
        if (ours && fabs(w.windowLevel - [ours doubleValue]) <= 0.05) w.windowLevel = [saved doubleValue];
        objc_setAssociatedObject(w, kPillSavedLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(w, kPillOurLevelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

// Non-interactive stand-in icons on UIStatusBarWindow (never inside _UIStatusBarForegroundView) while the hosted keyboard window is
// temporarily at 1.0x presenting the moved button's dropdown menu.
static void DMPillUpdateStandIn(BOOL show, CGPoint kbCenter, CGPoint micCenter, CGFloat scale, UIColor *tint) {
    UIWindow *sbw = DMStatusBarWindow();
    UIView *holder = sbw ? objc_getAssociatedObject(sbw, kPillStandInKey) : nil;
    if (!show || !sbw) {
        if (holder) holder.hidden = YES;
        return;
    }
    if (!holder) {
        holder = [[UIView alloc] initWithFrame:sbw.bounds];
        holder.userInteractionEnabled = NO;
        UIImageView *kbv = [[UIImageView alloc] initWithFrame:CGRectZero];
        kbv.userInteractionEnabled = NO;
        kbv.contentMode = UIViewContentModeScaleAspectFit;
        UIImageView *micv = [[UIImageView alloc] initWithFrame:CGRectZero];
        micv.userInteractionEnabled = NO;
        micv.contentMode = UIViewContentModeScaleAspectFit;
        [holder addSubview:kbv];
        [holder addSubview:micv];
        [sbw addSubview:holder];
        objc_setAssociatedObject(sbw, kPillStandInKey, holder, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    holder.frame = sbw.bounds;
    holder.hidden = NO;
    NSArray<UIView *> *subs = holder.subviews;
    if (subs.count >= 2) {
        UIImageView *kbv = (UIImageView *)subs[0], *micv = (UIImageView *)subs[1];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:25.0 * scale weight:UIImageSymbolWeightMedium];
        UIImage *kbImg = [UIImage systemImageNamed:@"keyboard.badge.ellipsis" withConfiguration:cfg] ?: [UIImage systemImageNamed:@"keyboard" withConfiguration:cfg];
        UIImage *micImg = [UIImage systemImageNamed:@"mic.fill" withConfiguration:cfg] ?: [UIImage systemImageNamed:@"mic" withConfiguration:cfg];
        kbv.image = [kbImg imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        micv.image = [micImg imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        kbv.tintColor = tint;
        kbv.alpha = 0.45;
        micv.tintColor = tint;
        micv.alpha = 1.0;
        kbv.frame = CGRectMake(kbCenter.x - 16.0 * scale, kbCenter.y - 12.0 * scale, 32.0 * scale, 24.0 * scale);
        micv.frame = CGRectMake(micCenter.x - 11.0 * scale, micCenter.y - 12.0 * scale, 22.0 * scale, 24.0 * scale);
    }
}

static void DMPlaceKeyboardPillIn(UIView *pillWindow, BOOL screenSpace, BOOL hardwareKeyboard, CGFloat keyboardH) {
    BOOL wasMoved = [objc_getAssociatedObject(pillWindow, kPillMovedKey) boolValue];
    BOOL wasMenuOpen = [objc_getAssociatedObject(pillWindow, kPillMenuWasOpenKey) boolValue];
    if (!hardwareKeyboard && !wasMoved) return;   // no hardware keyboard: this window is not ours to touch (it can hold the on-screen keyboard itself)
    long orientation = DMRealInterfaceOrientation();   // (the screen's real side: statusBarOrientation follows a windowed app's scene and reads 1 in landscape)
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGSize native = CGSizeMake(MIN(screen.width, screen.height), MAX(screen.width, screen.height));   // the hosted scene's own space is always portrait
    CGSize space = screenSpace ? screen : native;   // the space the window itself is laid out in
    const CGFloat k = MSBDMenuBarSizeScale(gDMBarSize), scale = kMSBDKeyboardPillScale * k;
    const CGFloat barH = MSBDMenuBarFixedSite(gDMBarSize, DMMenuBarHeight());
    CGFloat titlesEnd = 0.0, rightLeft = 0.0;
    DMPillBarNeighbours(&titlesEnd, &rightLeft);
    CGFloat targetX = MSBDKeyboardPillTargetX(rightLeft, titlesEnd, k);
    if (gPillPlaceWidth != screen.width) { gPillPlaceWidth = screen.width; gPillPlace.x = 0.0; gPillPlace.goneAt = 0.0; }   // (turned: another bar)
    if (!DMTestFlag("/tmp/msb-pillroom-old")) targetX = MSBDKeyboardPillHeldX(&gPillPlace, targetX, CACurrentMediaTime());   // (the titles change: no room for one look, 1089)
    BOOL move = hardwareKeyboard && gTidyKeyboardPill && MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion) && keyboardH < 1.0 && targetX > 0.0 && !pillWindow.hidden;   // (iPadOS 15 hosted-window move only; 16-18 uses app-side assistant bar + status-bar buttons, common/KeyboardPillRule.h)
    BOOL menuOpen = move && gPillMenuOpen;
    DMPillSyncWindowLevel(pillWindow, move, menuOpen);
    UIColor *tint = gStatusTextColor ?: [UIColor whiteColor];
    CGAffineTransform want = CGAffineTransformIdentity;
    if (move) {
        CGPoint pill = CGPointMake(screen.width - 67.0, screen.height - 38.0);                 // the pill's centre on the screen, stock place
        CGPoint target = CGPointMake(targetX, barH / 2.0);
        gPillPassPosActive = YES;
        gPillPassOrientation = orientation;
        gPillPassKeyBottom = CGPointMake(target.x + kMSBDKeyboardPillKeyCenterDX * scale, barH);
        if (menuOpen) {
            gPillPassStandIn = YES;
            gPillPassStandInKB = CGPointMake(target.x + kMSBDKeyboardPillKeyCenterDX * scale, target.y);
            gPillPassStandInMic = CGPointMake(target.x + kMSBDKeyboardPillMicCenterDX * scale, target.y);
            gPillPassStandInScale = scale;
            gPillPassStandInTint = tint;
        } else {
            CGPoint C = CGPointMake(space.width / 2.0, space.height / 2.0);
            CGPoint n0 = screenSpace ? pill : DMScreenToNative(pill, orientation, native), nt = screenSpace ? target : DMScreenToNative(target, orientation, native);
            want = CGAffineTransformMake(scale, 0, 0, scale, nt.x - C.x - scale * (n0.x - C.x), nt.y - C.y - scale * (n0.y - C.y));
        }
    } else if (!wasMoved) return;
    BOOL snapMenu = (menuOpen != wasMenuOpen) || (!move && keyboardH >= 1.0 && !DMTestFlag("/tmp/msb-pillplace-old"));   // (a bar or keyboard came: it stands in its place at once, it does not fly down from the menu bar, 1089)
    if (screenSpace) {
        // (Aerial's keyboard window: UIKit puts that window back at the screen's origin whenever its position is set, so with the window itself
        //  scaled and moved the pill landed mid-screen -- only the scale stuck. The picture inside the window is moved instead: the window's
        //  layer's sublayer transform, about the same centre; the window is never moved. 1.7.4 item 9)
        if (!CGAffineTransformIsIdentity(pillWindow.transform)) pillWindow.transform = CGAffineTransformIdentity;
        CATransform3D want3 = CATransform3DMakeAffineTransform(want), now3 = pillWindow.layer.sublayerTransform;
        if (!CATransform3DEqualToTransform(now3, want3)) {
            if (snapMenu) {
                [pillWindow.layer removeAnimationForKey:@"msbd-pill-move"];
                pillWindow.layer.sublayerTransform = want3;
            } else {
                CALayer *shown = pillWindow.layer.presentationLayer ?: pillWindow.layer;
                CABasicAnimation *slide = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
                slide.fromValue = [NSValue valueWithCATransform3D:shown.sublayerTransform]; slide.toValue = [NSValue valueWithCATransform3D:want3];
                slide.duration = 0.18; slide.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
                pillWindow.layer.sublayerTransform = want3;
                [pillWindow.layer addAnimation:slide forKey:@"msbd-pill-move"];
            }
        }
    } else if (!CGAffineTransformEqualToTransform(pillWindow.transform, want)) {
        if (snapMenu) {
            [pillWindow.layer removeAllAnimations];
            pillWindow.transform = want;
        } else {
            [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ pillWindow.transform = want; } completion:nil];
        }
    }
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
    NSString *wantStyle = nil;
    if (move) {
        CGFloat tr = 1, tg = 1, tb = 1, ta = 1;
        [tint getRed:&tr green:&tg blue:&tb alpha:&ta];
        wantStyle = [NSString stringWithFormat:@"%ld|%.1f|%.1f|%.3f,%.3f,%.3f,%.3f|m%d", orientation, screen.width, screen.height, tr, tg, tb, ta, menuOpen ? 1 : 0];
    }
    NSString *prevStyle = objc_getAssociatedObject(pillWindow, kPillStyleKey);
    BOOL restyle = move && ![wantStyle isEqualToString:prevStyle];
    for (UIView *v in targets) if (move != (v.layer.mask != nil)) restyle = YES;
    if (restyle) {
        id filter = (move && !menuOpen) ? DMPillFilter(tint) : nil;
        CGPathRef maskPath = NULL;
        if (move) {
            CGPoint pill = CGPointMake(screen.width - 67.0, screen.height - 38.0);
            BOOL turned = (orientation == 3 || orientation == 4);
            CGMutablePathRef path = CGPathCreateMutable();
            if (menuOpen) {
                // Even-odd hole mask: leaves the whole screen unmasked at 1.0x for the relocated dropdown menu below the status bar, while
                // cutting out the bottom-right stock pill capsule and its lifted preview ghost.
                CGPoint c = DMScreenToNative(pill, orientation, native);
                CGSize hole = turned ? CGSizeMake(68.0, 144.0) : CGSizeMake(144.0, 68.0);
                CGPathAddRect(path, NULL, CGRectMake(0.0, 0.0, native.width, native.height));
                CGPathAddRoundedRect(path, NULL, CGRectMake(c.x - hole.width / 2.0, c.y - hole.height / 2.0, hole.width, hole.height), 12.0, 12.0);
            } else {
                // Only the two glyphs may show: small areas around the keyboard and the microphone (converted from the pill's stock place).
                const CGSize glyphs[2] = { {50.0, 32.0}, {32.0, 32.0} };
                const CGFloat centreDX[2] = { -30.0, 19.0 };
                for (int i = 0; i < 2; i++) {
                    CGPoint c = DMScreenToNative(CGPointMake(pill.x + centreDX[i], pill.y), orientation, native);
                    CGSize sz = turned ? CGSizeMake(glyphs[i].height, glyphs[i].width) : glyphs[i];
                    CGPathAddRoundedRect(path, NULL, CGRectMake(c.x - sz.width / 2.0, c.y - sz.height / 2.0, sz.width, sz.height), 8.0, 8.0);
                }
            }
            maskPath = path;   // released below
        }
        for (UIView *v in targets) {
            v.layer.filters = filter ? @[filter] : nil;
            if (maskPath) {
                CAShapeLayer *mask = [CAShapeLayer layer];
                mask.frame = CGRectMake(0, 0, native.width, native.height);
                mask.fillRule = menuOpen ? kCAFillRuleEvenOdd : kCAFillRuleNonZero;
                mask.path = maskPath;
                v.layer.mask = mask;
            } else {
                v.layer.mask = nil;
            }
        }
        if (maskPath) CGPathRelease(maskPath);
        DMLog([NSString stringWithFormat:@"[pill] %@ colour filter %@ (menu %d) on %lu views (text colour %@)", NSStringFromClass([pillWindow class]), filter ? @"on" : @"off", menuOpen, (unsigned long)targets.count, tint]);
    }
    objc_setAssociatedObject(pillWindow, kPillStyleKey, wantStyle, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(pillWindow, kPillMovedKey, @(move), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(pillWindow, kPillMenuWasOpenKey, @(menuOpen), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (move) gPillMovedAny = YES;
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
        else if (!landscapeScreen && (so == 1 || so == 2)) { bounds = w.bounds.size; t = CGAffineTransformIdentity; }   // (2: upside down, the window turns with it as for the two landscape sides; passed over, the keyboard kept the quarter turn of before, 678)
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
    if (sizeIsOurs15 && [why isEqualToString:@"placed"]) DMFixKeyboardHostIOS15();   // (iPadOS has just set its frame and turn as well: both back at once, not at the next look)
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
// window). With the keyboard button off, or on with no hardware keyboard attached (the pill's only trigger), and no window (DMWindowWorkNeeded:
// none for 3 s), nothing reads its results, so it rests; the next watcher pass after a window appears (or the button is switched on) runs it again
// before anything else asks. It also runs while any pill stays moved (gPillMovedAny, even across screen-off) and for 5 s after the pill was last
// moved, so switching the button off or detaching the keyboard always puts the pill back. /tmp/msb-kbcheck-always: the old behaviour (A/B).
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
// change: on screen, its frame in the screen's fixed space). The pill's decision reads it (KeyboardDock.h MSBDKeyboardPillMeasure), and Stage
// Manager's when only a keyboard's place changed (MSBDKeyboardSMLook). Kill switch /tmp/msb-kbremote-off (debug builds).
// NO: no keyboard on the screen, or not readable. f: the frame as it holds it, g: turned into the interface's space.
static BOOL DMRemoteKeyboardRects(CGRect *fOut, CGRect *gOut) {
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
    if (!ok || DMTestFlag("/tmp/msb-kbremote-off")) return NO;
    id shared = ((id (*)(id, SEL))objc_msgSend)((id)rk, NSSelectorFromString(@"sharedRemoteKeyboards"));
    id st = shared ? ((id (*)(id, SEL))objc_msgSend)(shared, NSSelectorFromString(@"currentState")) : nil;
    if (!st || ![st isKindOfClass:objc_getClass("_UIKeyboardChangedInformation")] || !((BOOL (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"keyboardOnScreen"))) return NO;
    UIScreen *screen = [UIScreen mainScreen];
    *fOut = ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"keyboardPosition"));
    *gOut = [screen.fixedCoordinateSpace convertRect:*fOut toCoordinateSpace:screen.coordinateSpace];
    return YES;
}
static CGFloat DMRemoteKeyboardHeight(void) {
    UIScreen *screen = [UIScreen mainScreen];
    CGRect f = CGRectZero, g = CGRectZero;
    if (!DMRemoteKeyboardRects(&f, &g)) return 0.0;
    return MSBDKeyboardNoteOnScreen(f, g, screen.bounds.size).size.height;   // (KeyboardDock.h: whichever of the two lies on the screen; 0 when neither)
}
static CGFloat DMMeasureKeyboardHosts(CGFloat *barLevelOut, NSString **hostDebugOut, UIWindow **medusaOut, UIWindow **aerialOut, UIView **mwOut) {
    CGFloat keyboardH = 0.0, barLevel = -1000.0;
    NSString *hostDebug = @"-";
    UIWindow *medusa = nil, *aerialKeyboard = nil;
    UIView *milkyWayKeyboard = nil;   // MilkyWay's keyboard window is turned as a whole, so its hosted keyboard view (in the scene's own portrait space) is what moves
    gPillTransientFloor = 0.0;
    UIScreen *mainScreen = [UIScreen mainScreen];
    for (UIWindow *w in DMAllWindows()) {
        NSString *wc = NSStringFromClass([w class]);
        BOOL onMain = !w.screen || w.screen == mainScreen;
        // (Spotlight's alone: over a call, an alarm or a Shortcuts question the keyboard's pill has no business, and took the taps in that corner, 701)
        if ([wc isEqualToString:@"SBTransientOverlayWindow"]) { if (onMain && !w.hidden && w.alpha >= 0.01 && w.windowLevel + 1.0 > gPillTransientFloor && [NSStringFromClass([w.rootViewController class]) isEqualToString:@"SBSpotlightTransientOverlayViewController"]) gPillTransientFloor = w.windowLevel + 1.0; continue; }
        if ([wc isEqualToString:@"AXPassthroughWindow"]) { if (onMain) for (UIView *v in w.subviews) if ([NSStringFromClass([v class]) isEqualToString:@"_UIKeyboardLayerHostView"]) milkyWayKeyboard = v; continue; }
        if ([wc isEqualToString:@"SBMedusaHostedKeyboardWindow"]) { if (onMain) medusa = w; continue; }
        if ([wc isEqualToString:@"AerialKeyboardWindow"]) { if (onMain) aerialKeyboard = w; continue; }
        if (![wc isEqualToString:@"UITextEffectsWindow"]) continue;
        if (w.hidden || !onMain) continue;   // (a hidden one always counts 0 below: its views are not walked; another display's keyboard covers nothing of the iPad's, 1.9.5.3)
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
                CGFloat shown = MSBDKeyboardHostShownHeight(onScreen, v.frame.size.height, wholeHost, v.hidden, v.alpha, w.hidden);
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
                if (hostDebugOut && DMTestFlag("/tmp/macstatusbar-debug") && !wholeHost) hostDebug = [NSString stringWithFormat:@"host frame %@ on screen %@ hidden %d alpha %.2f", NSStringFromCGRect(v.frame), NSStringFromCGRect(onScreen), v.hidden, v.alpha];
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    if (barLevelOut) *barLevelOut = barLevel;
    if (hostDebugOut) *hostDebugOut = hostDebug;
    if (medusaOut) *medusaOut = medusa;
    if (aerialOut) *aerialOut = aerialKeyboard;
    if (mwOut) *mwOut = milkyWayKeyboard;
    return keyboardH;
}
// Read-only on-demand software keyboard height for full-screen touches (225-R7: DMPlaceKeyboardPill rests when tidyKeyboardPill is off and 0 floating
// windows are open, which is the primary full-screen state where corner drag runs; zero CPU at rest, called only when a touch lands in a corner zone).
MSBD_WINDOW_CORE_SHARED CGFloat DMOnScreenKeyboardHeight(void) {
    CGFloat ownH = DMMeasureKeyboardHosts(NULL, NULL, NULL, NULL, NULL);
    CGFloat remoteH = DMRemoteKeyboardHeight();
    CGFloat h = MSBDKeyboardPillMeasure(ownH, remoteH);
    return (DMHardwareKeyboardAttached() && (h < 100.0 || DMTestFlag("/tmp/msb-kbh-old"))) ? 0.0 : h;
}
static void DMPlaceKeyboardPill(void) {
    // (rests with the switch off -- zero hardware-keyboard checks -- or with the switch on and no hardware keyboard attached when no window is open
    //  and no pill is still moved: zero at rest with the Keyboard Button on by default, while a pill moved before screen-off still restores on wake)
    BOOL rest = !gPillMovedAny && CACurrentMediaTime() - gPillMovedAt > 5.0 && !DMWindowWorkNeeded() && !DMTestFlag("/tmp/msb-kbcheck-always");
    BOOL pill15 = gTidyKeyboardPill && MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
    if (rest && !pill15) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }   // (no window and no 15 hosted-window move: 0 Hz idle on 16-18 too)
    BOOL hardwareKeyboard = DMHardwareKeyboardAttached();
    if (rest && !hardwareKeyboard) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }
    DMPillSyncMenuState();
    CGFloat barLevel = -1000.0;   // (barLevel: the highest keyboard window drawing SpringBoard's own keyboard or bar)
    NSString *hostDebug = @"-";
    UIWindow *medusa = nil, *aerialKeyboard = nil;
    UIView *milkyWayKeyboard = nil;
    CGFloat keyboardH = DMMeasureKeyboardHosts(&barLevel, &hostDebug, &medusa, &aerialKeyboard, &milkyWayKeyboard);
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
    gPillMovedAny = NO;
    gPillPassPosActive = NO;
    gPillPassStandIn = NO;
    gPillPassStandInTint = nil;
    // (iPadOS 15: out of the menu bar at once for a bar or a keyboard, back only after a while without one: KeyboardPillRule.h, 1089. Spotlight counts as
    //  an app of its own, and so do SpringBoard's own fields (Finder, a name on the desktop): they lie over the app in front, whose wide bar says nothing
    //  about them. Debug /tmp/msb-pillplace-old: one look decides, as before)
    if (!hardwareKeyboard) gPillPlace.x = 0.0;   // (attached again in an app whose titles leave no room, the button went up to its old place over them for half a second)
    if (!pill15 || !hardwareKeyboard || DMTestFlag("/tmp/msb-pillplace-old")) gPillPlace.out = 0;
    else {
        uint32_t front = gPillTransientFloor > 0.0 ? 1u : keyboardH >= 1.0 ? 2u : MSBDKeyboardPill16SceneHash([DMActiveApp() bundleIdentifier].UTF8String);
        if (!MSBDKeyboardPillInBar(&gPillPlace, pillH, gPillMenuOpen, front, CACurrentMediaTime())) pillH = MAX(pillH, 1.0);
    }
    if (medusa) DMPlaceKeyboardPillIn(medusa, NO, hardwareKeyboard, pillH);
    if (aerialKeyboard) DMPlaceKeyboardPillIn(aerialKeyboard, YES, hardwareKeyboard, pillH);
    if (milkyWayKeyboard) DMPlaceKeyboardPillIn(milkyWayKeyboard, NO, hardwareKeyboard, pillH);
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (1089: each change of place, numbered -- how often the button flies)
        static BOOL was = NO; static int n = 0;
        if (gPillMovedAny != was) {
            was = gPillMovedAny;
            DMLog([NSString stringWithFormat:@"[pillplace] %d: %@ (remote %.0f keyboardH %.0f, room %d, wide bar's app in front %d)", ++n, was ? @"into the menu bar" : @"to the bottom", remoteH, keyboardH, gPillPlace.x > 0.0, gPillPlace.wideApp != 0]);
        }
    }
    DMPillPublishPos(gPillPassPosActive, gPillPassOrientation, gPillPassKeyBottom);
    DMPillUpdateStandIn(gPillPassStandIn, gPillPassStandInKB, gPillPassStandInMic, gPillPassStandInScale, gPillPassStandInTint ?: [UIColor whiteColor]);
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
// ---- launching an app that already has a window shows that window (either engine) ----
MSBD_WINDOW_CORE_SHARED BOOL DMHasWindowFor(NSString *bundleID) {
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15HasTVWindow(bundleID)) return YES;   // (its window is on the iPadOS 15 TV desktop, also when it never had one on the iPad: Command-Tab, a link, a notification bring that one forward, DMSurfaceWindowForApp)
#endif
    return DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu ? DMStageForBundle(bundleID) != nil : DMFindMilkyWayWindow(bundleID) != nil; }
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
    id scene = nil;
#if MSBD_EXT15
    if (DM_EXT15) scene = MSBExt15TVSceneOf(bundleID);   // (on the iPadOS 15 TV desktop: the scene shown there)
#endif
    if (!scene) scene = DMSceneForBundle(bundleID) ?: DMFrontBoardSceneForBundle(bundleID);
    id settings = scene ? DMCall(scene, @"settings") : nil;
    BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground"));
    long long content = [scene respondsToSelector:NSSelectorFromString(@"contentState")] ? ((long long (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"contentState")) : 2;
    if (!scene || !fg || content < 2 || MSBDMemoryOpenIsHeld(bundleID)) {   // (a fresh launch: its scene and content come up within a second or two; its open waits for the end of its quit: the scene there is the old process's)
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
    id scene = nil;
#if MSBD_EXT15
    if (DM_EXT15) scene = MSBExt15TVSceneOf(bundleID);
#endif
    if (!scene) scene = DMSceneForBundle(bundleID);
    id settings = scene ? DMCall(scene, @"settings") : nil;
    BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground"));
    long long content = [scene respondsToSelector:NSSelectorFromString(@"contentState")] ? ((long long (*)(id, SEL))objc_msgSend)(scene, NSSelectorFromString(@"contentState")) : 2;
    if (!scene || !fg || content < 2 || MSBDMemoryOpenIsHeld(bundleID)) {   // (a window coming up: its scene and content within a second or two; as for a link, above)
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
MSBD_WINDOW_CORE_SHARED BOOL DMSpotlightShown(void) { return DMSpotlightShownOn(nil); }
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
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15PointerOnTV() && MSBExt15TVActiveBundle().length) front = MSBExt15TVActiveBundle();   // (on the iPadOS 15 TV desktop: the window in front there)
#endif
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
MSBD_WINDOW_CORE_SHARED BOOL DMLaunchWaitsForBack(BOOL heldLaunch) { return MSBDFitLaunchWaitsForBack(heldLaunch, gDMScreenOff, gDMOffSinceBack, DMLockUp(DMSBManager("SBLockScreenManager"))); }
MSBD_WINDOW_CORE_SHARED void DMHoldUntilBack(dispatch_block_t go) {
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
// The screen of a window scene when it is not the iPad's own (one display, or mirrored: nil).
static UIScreen *DMOtherDisplayOf(id scene) {
    UIScreen *s = [scene isKindOfClass:[UIWindowScene class]] ? [(UIWindowScene *)scene screen] : nil;
    return s != [UIScreen mainScreen] ? s : nil;
}
// The display an icon was tapped on, when it is not the iPad's (iPadOS 16 to 18: an extended display has a Dock and an App Library of its own). The
// tap's activation settings carry the icon's window scene, under another number on every iPadOS (63 on 16.6, 65 on 17.5.1, 69 on 18.5): found by what
// it is, the number kept for the next tap. nil: the iPad's, or not told (a launch without an icon view).
static UIScreen *DMIconTapOtherDisplay(id settings) {
    static unsigned int at = 0;
    SEL get = NSSelectorFromString(@"objectForActivationSetting:");
    if ([UIScreen screens].count < 2 || ![settings respondsToSelector:get] || !DMSMSigOK(settings, get, DMSMExpect(@encode(id), @encode(unsigned int), NULL), "objectForActivationSetting:")) return nil;
    id (*ask)(id, SEL, unsigned int) = (id (*)(id, SEL, unsigned int))objc_msgSend;
    id scene = at ? ask(settings, get, at) : nil;
    for (unsigned int i = 1; i <= 160 && ![scene isKindOfClass:[UIWindowScene class]]; i++) {
        scene = ask(settings, get, i);
        if ([scene isKindOfClass:[UIWindowScene class]]) at = i;
    }
    return DMOtherDisplayOf(scene);
}
// The display in use, when it is not the iPad's: SpringBoard's own answer (iPadOS 16 to 18), by which it places an app that was opened with no display
// named -- a Spotlight result, a link.
static UIScreen *DMActiveOtherDisplay(void) {
    UIApplication *app = [UIApplication sharedApplication];
    SEL get = NSSelectorFromString(@"activeDisplayWindowScene");
    if ([UIScreen screens].count < 2 || ![app respondsToSelector:get] || !DMSMSigOK(app, get, DMSMSigObj(), "activeDisplayWindowScene")) return nil;
    return DMOtherDisplayOf(((id (*)(id, SEL))objc_msgSend)(app, get));
}
%group WindowLaunch
// Launching an app that has a window: show the window instead. Icons (Home Screen, Dock) and code that opens apps go through these.
%hook SBUIController
- (void)activateApplication:(id)app fromIcon:(id)icon location:(id)location activationSettings:(id)settings actions:(id)actions {
    NSString *bundleID = [app bundleIdentifier];
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;
    MSBDIdleWakeAll();
    BOOL elsewhere = icon && bundleID.length && DMActiveEngine() != DMEngineNone && DMIconTapOtherDisplay(settings) != nil;
    if (MSBDLaunchStaysOnItsDisplay(DMActiveEngine() != DMEngineNone, elsewhere, elsewhere && (DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID)))) {
        DM_FEATURE_MARK("launch-on-its-display");
        DMLog([NSString stringWithFormat:@"[windowed] %@ tapped on another display: it opens there, SpringBoard's own launch", bundleID]);
        if (!gRestoringWindowsFlag()) { DMNoteOpenedBeforeRestore(bundleID); MSBDWin_DMPrewarmQuitClear(bundleID); }   // (opened by the user, as DMWindowedLaunch notes it)
        %orig;
        return;   // (the iPad's App Library, windows and layout stay as they are)
    }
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
static BOOL DMOpenRequestKept(id request, NSString *bundleID, id options, id origin, id result, void (^open)(id answer));   // (with QuitOpenHold, below)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppLinkTakes(id request, id options, id origin);   // (1.9.0 Web Apps, 273d: MSBDWebAppLinks.m)
__attribute__((visibility("hidden"))) void MSBDWebAppOpenResultRefuse(id block);   // (372d: MSBDWebAppDock.m)
#if MSBD_EXT15
// An open request while the iPadOS 15 TV desktop is up: YES, it was carried out there (the app comes forward or opens on the TV and gets the
// request's link and actions); NO, it goes on as without a TV.
static BOOL DMOpenOnTVDesktop(NSString *bundleID, NSString *originName, id options, id result, BOOL hasWindow, BOOL windowable) {
    int route = MSBExt15OpenRoute(bundleID, originName, hasWindow, windowable);
    if (route && DMAnswerOpenOnceRunning(result, bundleID)) {
        DMLog([NSString stringWithFormat:@"[workspace] open request for %@ from %@: on the TV desktop (%d)", bundleID, originName, route]);
        MSBExt15OpenOnTV(bundleID, originName, route);
        NSURL *url = DMPayloadURL(options);
        NSArray *actions = DMPayloadActions(options);
        if (url) DMDeliverURLToWindow(bundleID, url, 0);
        if (actions) DMDeliverActionsToWindow(bundleID, actions, 0);
        return YES;
    }
    MSBExt15OpenOnTV(bundleID, originName, 0);   // (the iPad's way: an app on the TV that goes back to the one that opened it leaves the TV)
    return NO;
}
// An app's own request with a link (-[UIApplication openURL:...]) is a "user action": SpringBoard switches to the app from there, never through
// -_handleOpenApplicationRequest: below (iPadOS 15.6.1), so a game's way back to its launcher on the TV opened the launcher on the iPad, in the
// TV's geometry, and the TV went black. Ext15Desktop.m's hook asks here first. Only for an app in sight, on the TV or on the iPad: any other one
// gets SpringBoard's own check, and its refusal.
BOOL MSBExt15UserAction(id request, id options, id origin, id result) {
    NSString *bundleID = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);
    NSString *originName = DMOriginName(origin);
    if (!bundleID.length || !originName.length || DMLockUp(DMSBManager("SBLockScreenManager")) || MSBDWebAppEngineBlocksOpenSilent(bundleID)) return NO;
    if (!MSBExt15InSightOnTV(originName) && ![[DMFrontApp() bundleIdentifier] isEqualToString:originName] && !DMHasWindowFor(originName)) return NO;
    BOOL hasWindow = DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID);
    return DMOpenOnTVDesktop(bundleID, originName, options, result, hasWindow, !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID));
}
#endif
%hook SBMainWorkspace
- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {
    // (a link a web app hands to the browser is Web Apps' own (MSBDWebAppLinks.m: Reynard when it starts, else the default browser), whichever
    //  of the two hooks came first: through untouched, never this browser's window launch -- SpringBoard's own open of it comes back here as a window)
    if (MSBDWebAppLinkTakes(request, options, origin)) {
        %orig;
        return;
    }
    NSString *bundleID = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);   // on 15.6.1 the request is the bundle id itself
    // (its app's quit still ends: kept before anything here is answered, put away or brought forward for the app that goes. QuitOpenHold's hook, below, is
    //  put in first and so has the request last: with a window engine it came too late, 1.9.5.2)
    if (DMOpenRequestKept(request, bundleID, options, origin, result, ^(id answer) {
            ((void (*)(id, SEL, id, id, id, id, id))objc_msgSend)(self, _cmd, request, options, settings, origin, answer);
        })) return;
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
    if (bundleID.length && (background ? MSBDWebAppEngineBlocksOpenSilent(bundleID) : MSBDWebAppEngineBlocksOpen(bundleID))) {   // (372: background refused silently; foreground shows alert)
        DMLog([NSString stringWithFormat:@"[workspace] %@open request for %@ refused: its profile was last used with a newer web engine", background ? @"background " : @"", bundleID]);
        MSBDWebAppOpenResultRefuse(result);
        return;
    }
    if (!background) MSBDIdleWakeAll();   // (a background launch is not an open: the idle timers stay backed off)
    BOOL hasWindow = !background && bundleID.length && (DMHasWindowFor(bundleID) || DMMSWWindowElsewhere(bundleID));   // (a window on another desktop: its desktop comes, MacSwitcher.h)
    BOOL windowable = !background && bundleID.length && !DMActivationNeedsIcon(bundleID) && DMWindowedLaunchEligible(bundleID);
    BOOL locked = DMLockUp(DMSBManager("SBLockScreenManager"));   // (SpringBoard's own open asks for the unlock first, and makes this call again with the UI unlocked: SBLaunchRule.h)
    if (windowable && MSBDLaunchStaysOnItsDisplay(1, DMActiveOtherDisplay() != nil, hasWindow)) {   // (a Spotlight result or a link on an extended display: it opens there)
        DM_FEATURE_MARK("open-on-its-display");
        DMLog([NSString stringWithFormat:@"[workspace] open request for %@ while another display is in use: it opens there, SpringBoard's own open", bundleID]);
        windowable = NO;
    }
#if MSBD_EXT15
    // (an app that lives on the iPadOS 15 TV desktop, or is opened from there)
    if (DM_EXT15 && !background && !locked && bundleID.length && [NSThread isMainThread] && DMOpenOnTVDesktop(bundleID, originName, options, result, hasWindow, windowable)) return;
    if (DM_EXT15 && !background && bundleID.length && [NSThread isMainThread]) MSBExt15AfterTVMenuOpen(bundleID);   // (opened by a click on our UI on the iPadOS 15 TV desktop, a notification say: it opens on the TV)
#endif
#if DEBUG
    if (DMTestFlag("/tmp/msb-open-locked-asbuilt")) locked = DMLockUp(DMSBManager("SBLockScreenManager")) || DMCoverSheetShown();   // (debug: as before the code review's finding, to compare)
    DMLog([NSString stringWithFormat:@"[workspace] at the request: %@ -> locked %d", DMLockRead(), locked]);
#endif
    DMLog([NSString stringWithFormat:@"[workspace] open request for %@ (%@) from %@ (%@)", bundleID, NSStringFromClass([request class]), originName ?: NSStringFromClass([origin class]), background ? @"a background launch: left alone"
        : ((hasWindow || windowable) && locked ? @"locked: SpringBoard's own open, for the unlock" : (hasWindow ? @"its window comes forward" : (windowable ? @"opens as a window" : @"left alone")))]);
    if (bundleID.length && MSBDSBOpenToWindow(background, gForceFullScreenLaunch, locked, hasWindow, windowable) && DMAnswerOpenOnceRunning(result, bundleID)) {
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
    NSString *b = [pick respondsToSelector:@selector(bundleIdentifier)] ? [pick bundleIdentifier] : nil;
    if (b.length && MSBDWebAppEngineBlocksOpen(b)) {   // (372: refuse before stepping back native windows or letting SpringBoard switch to it)
        if ([(id)self respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)((id)self, @selector(dismiss));
        return;
    }
    MSBDIdleWakeAll();
    DMNativeStepBack(@"an app picked in Command-Tab");   // (an app comes forward over the native windows, as from the Dock)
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
    NSString *b = [pick respondsToSelector:@selector(bundleIdentifier)] ? [pick bundleIdentifier] : nil;
    if (b.length && MSBDWebAppEngineBlocksOpen(b)) {   // (372: refuse before stepping back native windows or letting SpringBoard launch it)
        if ([(id)self respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)((id)self, @selector(dismiss));
        return;
    }
    MSBDIdleWakeAll();
    if (item) DMNativeStepBack(@"an app picked in Command-Tab");   // (an app comes forward over the native windows, as from the Dock)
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
    if ([identifier isKindOfClass:[NSString class]]
        && (suspended ? MSBDWebAppEngineBlocksOpenSilent(identifier) : MSBDWebAppEngineBlocksOpen(identifier))) return NO;
    extern BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine);
    extern BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine);
    extern const char *DMSBLaunchEngineFrom(void *caller);
    void *ra = __builtin_return_address(0);
    const char *engine = DMSBLaunchEngineFrom(ra);   // (the engine making the call, also through another tweak's hook of it: SBLaunchRule.h)
    if ([identifier isKindOfClass:[NSString class]] && DMSwallowZetsuRelaunch(identifier, engine)) return YES;
    if (!suspended) MSBDIdleWakeAll();   // (a background / suspended launch is not an open: the idle timers stay backed off)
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
static NSString *DMCardSingleApp(id container) {   // (the bundle id of a one-app card; nil for Split View / non-stage)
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
    return b.length ? b : nil;
}
static NSString *DMCardWindowApp(id container) {   // (the app of a one-app card when it has one of our windows; else nil)
    NSString *b = DMCardSingleApp(container);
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
MSBD_WINDOW_CORE_SHARED id DMMainSwitcherContent(void) {
    id sc = DMMainSwitcherController();
    SEL content = NSSelectorFromString(@"contentViewController");
    return [sc respondsToSelector:content] && DMSMSigOK(sc, content, DMSMSigObj(), "contentViewController") ? ((id (*)(id, SEL))objc_msgSend)(sc, content) : nil;
}
MSBD_WINDOW_CORE_SHARED BOOL DMMainSwitcherVisible(void) {   // (NO when it cannot be read: the card then goes iPadOS's way)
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
        NSString *single = DMCardSingleApp(container);
        if (single.length && MSBDWebAppEngineBlocksOpen(single)) return YES;   // (372: stop unloaded web app card before transition builds)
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
// Every other way an app is opened (Spotlight, a link, a notification, our menus, Finder, iPadOS itself): the transition that brings the app forward
// ends its quit as SpringBoard closes that transition, before the app's process starts. Not one that only wakes an app in the background.
MSBD_INTERNAL BOOL MSBDStage_DMSMIsEntity(id e);   // (MSBDStageModel.x)
static void DMQuitEndsAtTransition(id ctx) {
    SEL as = NSSelectorFromString(@"activatingEntity"), bg = NSSelectorFromString(@"isBackground");
    if (![ctx respondsToSelector:as] || !DMSMSigOK(ctx, as, DMSMSigObj(), "activatingEntity")) return;
    if (![ctx respondsToSelector:bg] || !DMSMSigOK(ctx, bg, DMSMExpect(@encode(BOOL), NULL), "isBackground") || ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) return;
    id act = ((id (*)(id, SEL))objc_msgSend)(ctx, as);
    NSString *bundleID = MSBDStage_DMSMIsEntity(act) ? DMCall(DMCall(act, @"application"), @"bundleIdentifier") : nil;
    if ([bundleID isKindOfClass:[NSString class]]) MSBDWin_DMQuitOpenedAgain(bundleID);
}
// An icon tapped while its app's quit still ends (MSBDMemoryLaunchWaits): SpringBoard would bring the process forward that is ending, and nothing opens
// once it is gone. A hook of its own, there without a window engine too: WindowLaunch's, below, are only installed with one. Installed first, so with
// an engine it is asked last, before SpringBoard has the tap.
// What runs then: a tap on another display is made again as it was (its settings name that display, and SpringBoard's own launch opens the app there);
// the iPad's, or one whose display has gone meanwhile, is our own open.
static dispatch_block_t DMIconTapAgain(id ctl, id app, id icon, id location, id settings, id actions) {
    NSString *bundleID = [app bundleIdentifier];
    UIScreen *tapped = icon ? DMIconTapOtherDisplay(settings) : nil;
    if (!tapped) return ^{ MSBDOpenApp(bundleID); };
    __weak UIScreen *there = tapped;
    return ^{
        UIScreen *s = there;
        if (!s || ![[UIScreen screens] containsObject:s]) { MSBDOpenApp(bundleID); return; }
        ((void (*)(id, SEL, id, id, id, id, id))objc_msgSend)(ctl, @selector(activateApplication:fromIcon:location:activationSettings:actions:), app, icon, location, settings, actions);
    };
}
%group QuitTapHold
%hook SBUIController
- (void)activateApplication:(id)app fromIcon:(id)icon location:(id)location activationSettings:(id)settings actions:(id)actions {
    NSString *bundleID = [app bundleIdentifier];
    if (icon && MSBDMemoryHoldLaunch(bundleID, DMIconTapAgain(self, app, icon, location, settings, actions))) return;
    if (icon) MSBDWin_DMQuitOpenedAgain(bundleID);   // (the tap ends a quit whose process has ended: what it still has to come is not for the new one)
    %orig;
}
%end
%hook SBWorkspaceApplicationSceneTransitionContext
- (void)finalize {
    DMQuitEndsAtTransition(self);
    %orig;
}
%end
%end
// The same for an open that does not come from an icon: a link, Spotlight, the share sheet, AirDrop, a notification (SBMainWorkspace's open request). It
// went to the process that was ending too (17.5.1, Stage Manager: 0 of 5 in the first 0.4 s after a quit). Kept whole, with its link or file and the
// answer its sender waits for, it goes on from here once the quit is over. Not a launch in the background: that is nobody's wish to see the app.
// Nor on the Lock Screen, where SpringBoard asks for the passcode first, nor a link that goes to another app (MSBDWebAppLinks.m).
__attribute__((noinline)) static BOOL DMOpenRequestWaits(id request, NSString *bundleID, id options, id origin) {
    if (![NSThread isMainThread] || !MSBDMemoryLaunchWaits(bundleID) || DMTestFlag("/tmp/msb-nolinkhold")) return NO;   // (debug switch: as before)
    if (MSBDOpenRequesterIsBackground(DMOriginName(origin).UTF8String)) return NO;
    if (DMLockUp(DMSBManager("SBLockScreenManager")) || MSBDWebAppLinkTakes(request, options, origin)) return NO;
    SEL asDict = NSSelectorFromString(@"dictionary");
    id dict = [options respondsToSelector:asDict] ? ((id (*)(id, SEL))objc_msgSend)(options, asDict) : options;
    id suspended = [dict isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)dict objectForKey:@"__ActivateSuspended"] : nil;
    return !([suspended respondsToSelector:@selector(boolValue)] && [suspended boolValue]);
}
// The answer the sender of such an open waits for. The open takes it along when it goes on. One that never does (quit again, another open after it, an end
// that did not come) is let go, and its sender is told so: one answer either way.
@interface MSBDHeldAnswer : NSObject
- (instancetype)initWithAnswer:(id)answer;
- (id)take;
@end
@implementation MSBDHeldAnswer {
    id _answer;
}
- (instancetype)initWithAnswer:(id)answer {
    if ((self = [super init])) _answer = [answer copy];
    return self;
}
- (id)take {
    id answer = _answer;
    _answer = nil;
    return answer;
}
- (void)dealloc {
    id answer = _answer;
    if (answer) dispatch_async(dispatch_get_main_queue(), ^{ MSBDWebAppOpenResultRefuse(answer); });
}
@end
// YES: such an open is kept, and `open` makes it again once the quit is over, with the answer it takes along.
__attribute__((noinline)) static BOOL DMOpenRequestKept(id request, NSString *bundleID, id options, id origin, id result, void (^open)(id answer)) {
    if (!DMOpenRequestWaits(request, bundleID, options, origin)) return NO;
    MSBDHeldAnswer *held = [[MSBDHeldAnswer alloc] initWithAnswer:result];
    if (MSBDMemoryHoldLaunch(bundleID, MSBDOpenLater(^{ open([held take]); }))) return YES;
    (void)[held take];   // (not kept after all: SpringBoard answers)
    return NO;
}
%group QuitOpenHold
%hook SBMainWorkspace
- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {
    NSString *bundleID = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);
    void (^open)(id) = ^(id answer) {
        %orig(request, options, settings, origin, answer);
    };
    if (DMOpenRequestKept(request, bundleID, options, origin, result, open)) return;
    %orig;
}
%end
%end
static BOOL gQuitHooksIn;
static void DMHookQuitTapHold(void) {
    gQuitHooksIn = YES;
    static BOOL done = NO; if (done) return;
    done = YES;
    Method request = class_getInstanceMethod(objc_getClass("SBMainWorkspace"), @selector(_handleOpenApplicationRequest:options:activationSettings:origin:withResult:));
    const char *requestTypes = request ? method_getTypeEncoding(request) : NULL;
    if (requestTypes && !strcmp(requestTypes, "v56@0:8@16@24@32@40@?48")) {
        %init(QuitOpenHold);
    } else DMLog([NSString stringWithFormat:@"[action] an open request is not as read on 15.6.1 to 18.5 (%s): a link while the app's quit ends does not wait", requestTypes ?: "missing"]);
    Method m = class_getInstanceMethod(objc_getClass("SBUIController"), @selector(activateApplication:fromIcon:location:activationSettings:actions:));
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || strcmp(enc, "v56@0:8@16@24@32@40@48")) { DMLog([NSString stringWithFormat:@"[action] an icon's launch is not as read on 15.6.1 to 18.5 (%s): a tap while the app's quit ends does not wait", enc ?: "missing"]); return; }
    %init(QuitTapHold);
}
static BOOL gLaunchHooked = NO;
// Asked again every 2 s for 30 s, like the engines' own hooks (DMTryHookAerial): the engine can be "none" for the first seconds after a quick
// respring (Aerial 5.0's crash-loop guard decides once SpringBoard is 6 s old), and the one try at 3 s then left this SpringBoard without its launch
// hooks -- no window for an app opened from the Dock, Cmd-Tab or an App Switcher card -- until the next respring (M1, 26 Oct, a second respring
// 14 s after the first: "[engine] active engine changed 0 -> 2" at 6 s, no "launch hooks installed").
static void DMTryHookWindowLaunch(int attempt) {
    if (gLaunchHooked) return;
    DMHookQuitTapHold();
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
// The Stage Manager engine (264, KT 14 Dec, M2 iPadOS 16.6): Apple's own Stage Manager gives such an app a compatibility window (scaled scene,
// fixed size under our Dock, snaps back to the middle, Fill = full screen, keyboard inside its scene). Same answer here for an app whose only
// reason for SpringBoard's NO is UIRequiresFullScreen (264c); the whole rule, and why the other iPads (TrollPad) never showed it: MedusaRule.h (Mac test tools/test-medusa.sh). Asked again at
// each launch: a running app keeps the scene it started with until it is opened again. Kill switch: /tmp/msb-sm-nomedusa (debug builds, read on
// every call; /tmp/msb-nomedusa at SpringBoard's start drops the whole group).
#include "MedusaRule.h"
// 264c (review 268 F1, F4, F5): only a NO whose one reason is UIRequiresFullScreen is turned (DMAppMedusaFlagOnly: the Info.plist's other conditions --
// all four orientations, an iPad app, a launch screen -- met; a landscape-only, portrait-only, iPhone-only or launch-image app keeps SpringBoard's or
// TrollPad's NO); an Info.plist that cannot be read keeps the NO (read again after 5 s); a question off the main thread gets SpringBoard's answer.
%group EngineMedusa
%hook SBApplication
- (BOOL)isMedusaCapable {
    BOOL orig = %orig;
    DMEngine e = DMActiveEngine();
    int sm = DMSMEngine() && !DMTestFlag("/tmp/msb-sm-nomedusa");
    int canBeWindow = 0;   // (read only when the answer depends on it: the app's Info.plist, cached per app)
    NSString *why = nil;
    if (MSBDMedusaNeedsAppCheck(orig, (int)e, sm) && pthread_main_np()) {
        NSString *bundle = [self bundleIdentifier];
        canBeWindow = bundle.length && DMAppMedusaFlagOnly(bundle, &why) == 1 && !DMAppNeedsFullScreen(bundle);
    }
    BOOL r = MSBDMedusaAnswer(orig, (int)e, sm, canBeWindow) ? YES : NO;
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {   // (one line per app and answer: SpringBoard asks often)
        static NSMutableDictionary<NSString *, NSString *> *last;
        if (!last) last = [NSMutableDictionary dictionary];
        NSString *b = [self bundleIdentifier] ?: @"?";
        NSString *line = [NSString stringWithFormat:@"[medusa] %@: SpringBoard %d, ours %d (engine %d, Stage Manager engine %d, main thread %d%@%@)", b, orig, r, (int)e, sm, pthread_main_np(), why ? @"; " : @"", why ?: @""];
        if (pthread_main_np() && ![last[b] isEqualToString:line]) { last[b] = line; DMLog(line); }
        else if (!pthread_main_np()) DMLog(line);
    }
#endif
    return r;
}
%end
%end
// ---- an app opening or closing leaves the Dock where it is, unless the screen turns (264b, KT 14 Dec: "the dock briefly disappears when apps
// are either closing or opening") ----
// SpringBoard's transaction for every app opening and closing sends the Dock away for the whole transition when it guesses the screen will turn;
// the guess compares SpringBoard's active orientation with the device's, which disagree with nothing turning (after a respring, portrait while
// the device reports landscape). The rule and the measurements: DockTurnRule.h (Mac test tools/test-dockturn.sh). With the Stage Manager engine
// (264c, review 268 B3: the measured case), no full-screen window in the new layout (B2) and the transition's layouts in the screen's own orientation, the transaction's own Dock assertion -- when it hands no completion (B1) -- is made without the Dock (no Dock controller:
// it is added to none, and its invalidation and dealloc reach none), so the Dock does not move; any other Dock assertion, a real turn and the
// in-app Dock rule (a full-screen app hides it) are SpringBoard's as before. Kill switches: /tmp/msb-nodockturn at SpringBoard's start drops the
// group, /tmp/msb-dockturn-off (debug builds, read at each transition) gives SpringBoard's own guess back to compare.
#include "DockTurnRule.h"
static NSString *gDockTurnReason;   // (while a transition that turns nothing begins: the reason the transaction gives its own Dock assertion)
static long DMDockTurnOrientationOf(id o) {   // (an object's -interfaceOrientation, 0 when not readable)
    SEL s = NSSelectorFromString(@"interfaceOrientation");
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(long long), NULL)]) return 0;
    return (long)((long long (*)(id, SEL))objc_msgSend)(o, s);
}
static id DMDockTurnGet(id o, NSString *getter) {   // (an object's zero-argument object getter, nil when not as expected)
    SEL s = NSSelectorFromString(getter);
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(id), NULL)]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
#if DEBUG
static unsigned gDockTurnMadeWithout;   // (debug, 264c B1: assertions made without the Dock so far)
// How long the transaction runs from the start of its layout transition to its end (-[BSTransaction isComplete], read every 8 ms, 10 s at most), to
// compare with the fix off: an app opening or closing must never wait on the Dock assertion made without the Dock (review 268 B1).
static void DMDockTurnTimeTransaction(id tx, NSString *how) {
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    SEL s = NSSelectorFromString(@"isComplete");
    Method m = tx ? class_getInstanceMethod(object_getClass(tx), s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), NULL)]) { DMLog(@"[dockturn] the transaction's end cannot be read (no isComplete as expected)"); return; }
    CFTimeInterval t0 = CACurrentMediaTime();
    __weak id weakTx = tx;
    NSString *name = NSStringFromClass(object_getClass(tx));
    __block dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 0), 8 * NSEC_PER_MSEC, 1 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(timer, ^{
        id t = weakTx;
        double el = CACurrentMediaTime() - t0;
        BOOL done = !t || ((BOOL (*)(id, SEL))objc_msgSend)(t, s);
        if (!done && el < 10.0) return;
        DMLog([NSString stringWithFormat:@"[dockturn] %@ %@ after %.3f s (%@)", name, done ? (t ? @"complete" : @"gone") : @"NOT complete", el, how]);
        dispatch_source_cancel(timer);
        timer = nil;
    });
    dispatch_resume(timer);
}
#endif
%group EngineDockTurn
%hook SBToAppsWorkspaceTransaction
- (void)transactionWillBeginLayoutTransition:(id)transition {
    MSBDIdleWakeAll();
    if (!DMSMEngine() || DMTestFlag("/tmp/msb-dockturn-off")) {   // (264c B3: the Stage Manager engine only, the measured case; any other engine or none: SpringBoard's own)
#if DEBUG
        if (DMSMEngine()) DMDockTurnTimeTransaction(self, @"fix off");
#endif
        %orig;
        return;
    }
    long from = 0, to = 0, active = 0;
    int toFull = 0;
    @try {
        id context = DMDockTurnGet(transition, @"transitionContext");   // (the layouts SpringBoard compares: its context's new and previous ones)
        id toState = DMDockTurnGet(context, @"layoutState");
        to = DMDockTurnOrientationOf(toState);
        from = DMDockTurnOrientationOf(DMDockTurnGet(context, @"previousLayoutState"));
        id stage = DMDockTurnGet(toState, @"appLayout");   // (264c B2: the new layout's stage; a full-screen window in it keeps SpringBoard's Dock-away)
        if (stage && DMSMIsStage(stage)) { NSDictionary *map = DMSMStageItemsMap(stage); for (id it in map) if (DMSMAttrsFullScreen(map[it])) toFull = 1; }
        SEL as = NSSelectorFromString(@"activeInterfaceOrientation");   // (SpringBoard's: the screen's orientation now)
        id app = [UIApplication sharedApplication];
        Method am = app ? class_getInstanceMethod(object_getClass(app), as) : NULL;
        if (am && [DMSMSigOfMethod(am) isEqualToString:DMSMExpect(@encode(long long), NULL)]) active = (long)((long long (*)(id, SEL))objc_msgSend)(app, as);
    } @catch (NSException *e) { from = to = active = 0; }
    if (!MSBDDockTurnLeavesDock(DMSMEngine() ? 1 : 0, from, to, active, toFull)) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[dockturn] %@: layouts %ld -> %ld, screen %ld, full screen after %d: SpringBoard decides the Dock", NSStringFromClass(object_getClass(self)), from, to, active, toFull]);
#if DEBUG
        DMDockTurnTimeTransaction(self, @"SpringBoard decides");
#endif
        %orig;
        return;
    }
    NSString *outer = gDockTurnReason;
    gDockTurnReason = NSStringFromClass(object_getClass(self));
#if DEBUG
    unsigned before = gDockTurnMadeWithout;
#endif
    %orig;
    gDockTurnReason = outer;
#if DEBUG
    DMDockTurnTimeTransaction(self, gDockTurnMadeWithout != before ? @"fix on, its Dock assertion made without the Dock" : @"fix on, no Dock assertion of its own");
#endif
}
%end
%hook SBFloatingDockBehaviorAssertion
- (id)initWithFloatingDockController:(id)controller visibleProgress:(double)progress animated:(BOOL)animated gesturePossible:(BOOL)gesture atLevel:(unsigned long long)level reason:(NSString *)reason withCompletion:(id)completion {
    NSString *within = pthread_main_np() ? gDockTurnReason : nil;
    int ours = [reason isKindOfClass:[NSString class]] && within && [reason isEqualToString:within];
    if (!within || !MSBDDockTurnIsTransitionAway(1, progress, ours, completion != nil)) {
        if (ours && completion && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[dockturn] %@: its Dock assertion has a completion: SpringBoard's own (nothing may wait on a Dock that is not there)", reason]);
        return %orig;
    }
#if DEBUG
    gDockTurnMadeWithout++;
#endif
    DM_FEATURE_MARK("dock-stays-through-unturned-transition");
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[dockturn] %@: the screen does not turn: its own Dock assertion (level %llu, progress %.2f) is made without the Dock, which stays", reason, level, progress]);
    return %orig(nil, progress, animated, gesture, level, reason, completion);
}
%end
%end
// ---- an app opened on another display takes its scene along (iPadOS 16, any window engine or none: SceneFollow.h) ----
#include "SceneFollow.h"
%group SceneFollow
%hook SBToAppsWorkspaceTransaction
- (void)transaction:(id)transaction performTransitionWithCompletion:(id)completion {
    if (!DMTestFlag("/tmp/msb-noscenefollow")) {   // (debug builds: SpringBoard's step as it is, to compare)
        NSArray<NSString *> *moved = MSBDSceneFollowBefore(self, transaction);
        if (moved) {
            DM_FEATURE_MARK("app-scene-follows-to-display");
            DMLog([NSString stringWithFormat:@"[scenefollow] %@: its handle on the display it goes to was empty, its scene is moved there first", [moved componentsJoinedByString:@", "]]);
        }
    }
    %orig;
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
// ===== App Switcher stale-card cleanup ======================================
%group MSBDWindowCoreMain   // (Wave 2 M07: the SBMainSwitcherViewController hook, ungrouped until now, in the module's mainhooks group)
// ===== App Switcher stale-card cleanup ======================================
%hook SBMainSwitcherViewController
- (void)viewWillAppear:(BOOL)animated {
    MSBDIdleWakeAll();
    DMCleanStaleSwitcherCards(self, @"switcher opening");
    { extern void DMZetsuSwitcherCheck(BOOL appearing); DMZetsuSwitcherCheck(YES); }   // Zetsu's windows get out of the way at once
    %orig;
}
%end
%end
// iOS 16: the same moment on the coordinator (the view controller class above does not exist there). `self` is passed straight through, as above.
// ---- Stage Manager switched off with windows in front: SpringBoard's own reaction waits (1.3.4, the 11:58 abort) ----
%group WindowingOff
%hook SBIconView
- (void)_handleTap {
    if (DMWindowingIsOff() && DMAerialInstalled() && DMAerialToggleOn()) {
        MSBDAerialTapBegins();
        %orig;
        MSBDAerialTapEnds();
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
static BOOL gQuitHooksIn = NO;   // (DMHookQuitTapHold ran: the status bar part runs, and an app opened again during its quit is held)
__attribute__((visibility("default"))) BOOL MSBDForceQuitReady(void) { return gQuitHooksIn; }   // (forcequitmenu/ForceQuitMenu.x, found with dlsym)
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
// ---- Stage Manager engine helpers (study, 28 Sep) ----

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
MSBD_INTERNAL void MSBDWindowCoreMainHooksInit(void) { %init(MSBDWindowCoreMain); }
MSBD_INTERNAL void MSBDWin_EngineMedusaInit(void) { %init(EngineMedusa); }
// (both methods as SpringBoard 16.6 has them, else nothing: SpringBoard's own Dock in every transition)
MSBD_INTERNAL void MSBDWin_EngineDockTurnInit(void) {
    Class t = objc_getClass("SBToAppsWorkspaceTransaction"), d = objc_getClass("SBFloatingDockBehaviorAssertion");
    Method tm = t ? class_getInstanceMethod(t, NSSelectorFromString(@"transactionWillBeginLayoutTransition:")) : NULL;
    Method dm = d ? class_getInstanceMethod(d, NSSelectorFromString(@"initWithFloatingDockController:visibleProgress:animated:gesturePossible:atLevel:reason:withCompletion:")) : NULL;
    BOOL ok = tm && dm && [DMSMSigOfMethod(tm) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]
        && [DMSMSigOfMethod(dm) isEqualToString:DMSMExpect(@encode(id), @encode(id), @encode(double), @encode(BOOL), @encode(BOOL), @encode(unsigned long long), @encode(id), @encode(id), NULL)];
    if (!ok) { DMLog(@"[dockturn] SpringBoard's app transitions are not as expected here: the Dock in them is SpringBoard's own"); return; }
    %init(EngineDockTurn);
}
MSBD_INTERNAL void MSBDWin_SceneFollowInit(void) { if (MSBDSceneFollowFits()) %init(SceneFollow); }   // (16.x; elsewhere SpringBoard moves by identity, or cannot)
MSBD_INTERNAL void MSBDWin_WindowingOffInit(void) { %init(WindowingOff); }
MSBD_INTERNAL void MSBDWin_SceneMonitorGuardInit(void) { %init(SceneMonitorGuard); }
MSBD_INTERNAL void (**MSBDWin_logos_orig_FBScene_updateSettings_withTransitionContext_ref(void))(__unsafe_unretained FBScene *const, SEL, id, id) { return &_logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$; }
MSBD_INTERNAL DMEngine MSBDWin_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialBuildTested(void) { return DMAerialBuildTested(); }
MSBD_INTERNAL void MSBDWin_DMAerialClose(NSString *bundleID) { DMAerialClose(bundleID); }
MSBD_INTERNAL NSString *MSBDWin_DMAerialImageUUID(void) { return DMAerialImageUUID(); }
#if DEBUG
MSBD_INTERNAL UIView *MSBDWin_DMAerialKeyboardHostIn(UIWindow *w) { return DMAerialKeyboardHostIn(w); }
#endif
MSBD_INTERNAL void MSBDWin_DMAerialKeyboardOut(NSString *why) { DMAerialKeyboardOut(why); }
MSBD_INTERNAL BOOL MSBDWin_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing) { return DMAerialResolveObfuscated(missing); }
MSBD_INTERNAL SEL MSBDWin_DMAerialSel(NSString *name) { return DMAerialSel(name); }
MSBD_INTERNAL SBApplication *MSBDWin_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL int MSBDWin_DMAppPid(NSString *bundleID) { return DMAppPid(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMAppSupportsMultipleScenes(NSString *bundleID) { return DMAppSupportsMultipleScenes(bundleID); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMCPUSample(double seconds) { DMCPUSample(seconds); }
#endif
MSBD_INTERNAL NSString *MSBDWin_DMCardWindowApp(id container) { return DMCardWindowApp(container); }
MSBD_INTERNAL CGFloat MSBDWin_DMCenterTopFor(CGSize screen) { return DMCenterTopFor(screen); }
MSBD_INTERNAL BOOL MSBDWin_DMCloseStockSwitcher(void) { return DMCloseStockSwitcher(); }
MSBD_INTERNAL void MSBDWin_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out) { DMCollectClassNames(v, depth, out); }
MSBD_INTERNAL void MSBDWin_DMCoverSheetPutAway(NSString *bundleID) { DMCoverSheetPutAway(bundleID); }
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
MSBD_INTERNAL int MSBDWin_DMDockPositionRead(void) { return DMDockPositionRead(); }
MSBD_INTERNAL BOOL MSBDWin_DMDockRoomChangedSinceSave(void) { return DMDockRoomChangedSinceSave(); }
MSBD_INTERNAL int MSBDWin_DMDockRoomNow(void) { return DMDockRoomNow(); }
MSBD_INTERNAL int MSBDWin_DMDockRoomSaved(void) { return DMDockRoomSaved(); }
MSBD_INTERNAL CGRect MSBDWin_DMDockSideDesktopOf(CGSize shape, int side) { return DMDockSideDesktopOf(shape, side); }
MSBD_INTERNAL int MSBDWin_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
#if DEBUG
MSBD_INTERNAL double MSBDWin_DMDockSideStripNow(CGSize screen, int side) { return DMDockSideStripNow(screen, side); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMEngineBuildTested(NSString *lib) { return DMEngineBuildTested(lib); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMFakeResize(CGFloat dx, CGFloat dy) { DMFakeResize(dx, dy); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL uint64_t MSBDWin_DMFootprintBytes(int pid) { return DMFootprintBytes(pid); }
MSBD_INTERNAL SBApplication *MSBDWin_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBDWin_DMHasWindowFor(NSString *bundleID) { return DMHasWindowFor(bundleID); }
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontInit(void) { DMIdleWindowFrontInit(); }
MSBD_INTERNAL void MSBDWin_DMIdleWindowFrontTick(BOOL windowsOwnBar, NSString *activeBundle) { DMIdleWindowFrontTick(windowsOwnBar, activeBundle); }
MSBD_INTERNAL void MSBDWin_DMInstallDeathLog(void) { DMInstallDeathLog(); }
MSBD_INTERNAL void MSBDWin_DMInvalidateEngineCache(void) { DMInvalidateEngineCache(); }
MSBD_INTERNAL void MSBDWin_DMInvalidateFitCache(void) { DMInvalidateFitCache(); }
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsContainer(UIView *v) { return DMKeyboardHostIsContainer(v); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDWin_DMKeyboardHostIsWholeScreen(UIView *v) { return DMKeyboardHostIsWholeScreen(v); }
#endif
MSBD_INTERNAL CGFloat MSBDWin_DMKeyboardQuarterTurn(long appSide, long screenSide) { return DMKeyboardQuarterTurn(appSide, screenSide); }
MSBD_INTERNAL void MSBDWin_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return DMLayoutFrameInArea(name, u, screen); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDWin_DMLayoutFrameWindow(NSString *name) { return DMLayoutFrameWindow(name); }
#endif
MSBD_INTERNAL NSString *MSBDWin_DMLibraryShowCall(BOOL up) { return DMLibraryShowCall(up); }
#if DEBUG
MSBD_INTERNAL NSString *MSBDWin_DMLockRead(void) { return DMLockRead(); }
#endif
MSBD_INTERNAL id MSBDWin_DMMainSwitcherContent(void) { return DMMainSwitcherContent(); }
MSBD_INTERNAL id MSBDWin_DMMainSwitcherController(void) { return DMMainSwitcherController(); }
MSBD_INTERNAL BOOL MSBDWin_DMMainSwitcherVisible(void) { return DMMainSwitcherVisible(); }
MSBD_INTERNAL BOOL MSBDWin_DMMilkyWayInstalled(void) { return DMMilkyWayInstalled(); }
MSBD_INTERNAL BOOL MSBDWin_DMNewOS(void) { return DMNewOS(); }
MSBD_INTERNAL NSString *MSBDWin_DMOriginName(id origin) { return DMOriginName(origin); }
MSBD_INTERNAL int MSBDWin_DMPidForApp(SBApplication *app) { return DMPidForApp(app); }
MSBD_INTERNAL void MSBDWin_DMPlaceKeyboardPill(void) { DMPlaceKeyboardPill(); }
MSBD_INTERNAL double MSBDWin_DMProcessAge(void) { return DMProcessAge(); }
#if DEBUG
MSBD_INTERNAL CGFloat MSBDWin_DMRemoteKeyboardHeight(void) { return DMRemoteKeyboardHeight(); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMRemoteKeyboardRects(CGRect *f, CGRect *g) { return DMRemoteKeyboardRects(f, g); }
MSBD_INTERNAL void MSBDWin_DMRunHeldForBack(void) { DMRunHeldForBack(); }
MSBD_INTERNAL NSString *MSBDWin_DMSMNewestKeyIn(id stage) { return DMSMNewestKeyIn(stage); }
MSBD_INTERNAL UIScreen *MSBDWin_DMSMScreenOfSize(CGSize size) { return DMSMScreenOfSize(size); }
MSBD_INTERNAL long MSBDWin_DMSceneSide(id scene) { return DMSceneSide(scene); }
MSBD_INTERNAL CGPoint MSBDWin_DMScreenToNative(CGPoint s, long orientation, CGSize native) { return DMScreenToNative(s, orientation, native); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetFitEnabled(BOOL on) { DMSetFitEnabled(on); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSetSceneFrame(id scene, CGRect frame) { return DMSetSceneFrame(scene, frame); }
#if DEBUG
MSBD_INTERNAL void MSBDWin_DMSetWindowedLaunch(BOOL on) { DMSetWindowedLaunch(on); }
#endif
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShownOn(UIWindowScene *scene) { return DMSpotlightShownOn(scene); }
MSBD_INTERNAL void MSBDWin_DMSpreadFitGroup(void) { DMSpreadFitGroup(); }
MSBD_INTERNAL BOOL MSBDWin_DMSpringBoardCrashedSince(time_t since) { return DMSpringBoardCrashedSince(since); }
MSBD_INTERNAL BOOL MSBDWin_DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok) { return DMToggleMainSwitcher18(doIt, source, ok); }
MSBD_INTERNAL UIView *MSBDWin_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL void MSBDWin_DMTryHookWindowLaunch(int attempt) { DMTryHookWindowLaunch(attempt); }
MSBD_INTERNAL CGRect MSBDWin_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL CGRect MSBDWin_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen) { return DMWindowSlotInArea(name, u, screen); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowingEnabled(void) { return DMWindowingEnabled(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowsInFront(void) { return DMWindowsInFront(); }
MSBD_INTERNAL BOOL MSBDWin_DMWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }
MSBD_INTERNAL __typeof__(gA5PrefsState) *MSBDWin_gA5PrefsState_ref(void) { return &gA5PrefsState; }
MSBD_INTERNAL __typeof__(gAccessibilitySceneFrame) *MSBDWin_gAccessibilitySceneFrame_ref(void) { return &gAccessibilitySceneFrame; }
MSBD_INTERNAL __typeof__(gAerialFlavor) *MSBDWin_gAerialFlavor_ref(void) { return &gAerialFlavor; }
MSBD_INTERNAL __typeof__(gAerialGuardWaiting) *MSBDWin_gAerialGuardWaiting_ref(void) { return &gAerialGuardWaiting; }
#if DEBUG
MSBD_INTERNAL __typeof__(gAerialMinimizeTakesTransform) *MSBDWin_gAerialMinimizeTakesTransform_ref(void) { return &gAerialMinimizeTakesTransform; }
#endif
MSBD_INTERNAL __typeof__(gAerialSelMap) *MSBDWin_gAerialSelMap_ref(void) { return &gAerialSelMap; }
MSBD_INTERNAL __typeof__(gAirPodsMenuOn) *MSBDWin_gAirPodsMenuOn_ref(void) { return &gAirPodsMenuOn; }
MSBD_INTERNAL __typeof__(gBattMenuOn) *MSBDWin_gBattMenuOn_ref(void) { return &gBattMenuOn; }
MSBD_INTERNAL __typeof__(gCCScale) *MSBDWin_gCCScale_ref(void) { return &gCCScale; }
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
MSBD_INTERNAL __typeof__(gEnginePref) *MSBDWin_gEnginePref_ref(void) { return &gEnginePref; }
MSBD_INTERNAL __typeof__(gFullFrameGuardBundle) *MSBDWin_gFullFrameGuardBundle_ref(void) { return &gFullFrameGuardBundle; }
MSBD_INTERNAL __typeof__(gFullFrameGuardUntil) *MSBDWin_gFullFrameGuardUntil_ref(void) { return &gFullFrameGuardUntil; }
MSBD_INTERNAL __typeof__(gGoingFullBundle) *MSBDWin_gGoingFullBundle_ref(void) { return &gGoingFullBundle; }
MSBD_INTERNAL __typeof__(gGoingFullUntil) *MSBDWin_gGoingFullUntil_ref(void) { return &gGoingFullUntil; }
#if DEBUG
MSBD_INTERNAL __typeof__(gKbLogAgain) *MSBDWin_gKbLogAgain_ref(void) { return &gKbLogAgain; }
#endif
MSBD_INTERNAL __typeof__(gLibraryTransitionHooked) *MSBDWin_gLibraryTransitionHooked_ref(void) { return &gLibraryTransitionHooked; }
MSBD_INTERNAL __typeof__(gMuteIconShown) *MSBDWin_gMuteIconShown_ref(void) { return &gMuteIconShown; }
MSBD_INTERNAL __typeof__(gPendingFrontBundle) *MSBDWin_gPendingFrontBundle_ref(void) { return &gPendingFrontBundle; }
MSBD_INTERNAL __typeof__(gPendingFrontUntil) *MSBDWin_gPendingFrontUntil_ref(void) { return &gPendingFrontUntil; }
MSBD_INTERNAL __typeof__(gRingerMuted) *MSBDWin_gRingerMuted_ref(void) { return &gRingerMuted; }
MSBD_INTERNAL __typeof__(gSSHActive) *MSBDWin_gSSHActive_ref(void) { return &gSSHActive; }
MSBD_INTERNAL __typeof__(gSceneByID) *MSBDWin_gSceneByID_ref(void) { return &gSceneByID; }
MSBD_INTERNAL __typeof__(gSceneUpdateTime) *MSBDWin_gSceneUpdateTime_ref(void) { return &gSceneUpdateTime; }
MSBD_INTERNAL __typeof__(gShowMuteIcon) *MSBDWin_gShowMuteIcon_ref(void) { return &gShowMuteIcon; }
MSBD_INTERNAL __typeof__(gStatusIconsLeft) *MSBDWin_gStatusIconsLeft_ref(void) { return &gStatusIconsLeft; }
MSBD_INTERNAL __typeof__(gStatusTextColor) *MSBDWin_gStatusTextColor_ref(void) { return &gStatusTextColor; }
MSBD_INTERNAL __typeof__(gTidyKeyboardPill) *MSBDWin_gTidyKeyboardPill_ref(void) { return &gTidyKeyboardPill; }
MSBD_INTERNAL __typeof__(gVPNActive) *MSBDWin_gVPNActive_ref(void) { return &gVPNActive; }
MSBD_INTERNAL __typeof__(gVPNAppBundleID) *MSBDWin_gVPNAppBundleID_ref(void) { return &gVPNAppBundleID; }
MSBD_INTERNAL __typeof__(gVPNAppName) *MSBDWin_gVPNAppName_ref(void) { return &gVPNAppName; }
MSBD_INTERNAL __typeof__(gVPNConfigName) *MSBDWin_gVPNConfigName_ref(void) { return &gVPNConfigName; }
#if DEBUG
MSBD_INTERNAL __typeof__(gVPNFakeProvider) *MSBDWin_gVPNFakeProvider_ref(void) { return &gVPNFakeProvider; }
#endif
MSBD_INTERNAL __typeof__(gVPNManager) *MSBDWin_gVPNManager_ref(void) { return &gVPNManager; }
MSBD_INTERNAL __typeof__(gWiFiMenuOn) *MSBDWin_gWiFiMenuOn_ref(void) { return &gWiFiMenuOn; }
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
MSBD_INTERNAL __typeof__(kMuteIconKey) *MSBDWin_kMuteIconKey_ref(void) { return &kMuteIconKey; }
MSBD_INTERNAL __typeof__(kSSHButtonKey) *MSBDWin_kSSHButtonKey_ref(void) { return &kSSHButtonKey; }
MSBD_INTERNAL __typeof__(kSSHIconKey) *MSBDWin_kSSHIconKey_ref(void) { return &kSSHIconKey; }
MSBD_INTERNAL __typeof__(kVPNButtonKey) *MSBDWin_kVPNButtonKey_ref(void) { return &kVPNButtonKey; }
MSBD_INTERNAL __typeof__(kVPNIconKey) *MSBDWin_kVPNIconKey_ref(void) { return &kVPNIconKey; }
MSBD_INTERNAL __typeof__(kWiFiButtonKey) *MSBDWin_kWiFiButtonKey_ref(void) { return &kWiFiButtonKey; }
MSBD_INTERNAL __typeof__(kWiFiIconKey) *MSBDWin_kWiFiIconKey_ref(void) { return &kWiFiIconKey; }
#if MSBD_EXT15
// (Ext15Desktop.m XAutoDesktop: the TV desktop runs with the Aerial engine and, since 1.9.5.2, with Zetsu: MSBExt15StageMinimize hides and brings back an
//  app's iPad window as our own minimize does, one code for both. MilkyWay4 was never run with it. 1 = Aerial or Zetsu is the active
//  engine; 0 = another engine or windowing off; 2 = Aerial's crash-loop guard has not decided yet, the first seconds of a SpringBoard.)
int MSBExt15EngineState(void) {
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineZetsu) return 1;
    return gAerialGuardWaiting ? 2 : 0;
}
#endif
