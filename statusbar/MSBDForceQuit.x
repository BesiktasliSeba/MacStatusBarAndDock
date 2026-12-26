// MSBDForceQuit.x -- the window core module (M07), one of its unit files: force quit: the prewarm quit set, the quit itself, the Force Quit panel,
// the App Switcher's stale cards and quit purge. Moved out of MSBDWindowCore.x unchanged after 1.8.9.8 (behaviour as in 1.8.9.8); what the module's
// files share is in MSBDWindowCoreInternal.h.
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
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteEnded(NSString *bundleID);   // (1.9.0 Web Apps, 291d: MSBDWebAppDock.m)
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
#import "../common/AppIconClip.h"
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
#import "MSBDWindowCoreInternal.h"
// ---- Use Stock Status Bar (Settings > Status Bar; off by default): the whole run is one mode, decided in %ctor (a change needs a respring). ----
// (forward declarations StatusBar.x had for the code below)
static NSSet<NSString *> *DMSwitcherBundleIDs(id sw);
static NSSet<NSString *> *DMLiveRunningBundleIDs(void);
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
#include "../common/WebAppRecord.h"   // (375: a deleted web app's id off the quit set)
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
// (375) A deleted web app's id does not stay in the quit set: web app ids are never given again, so an id the record no longer lists among its
// apps is gone (one just deleted, or one deleted before this version). Called at the load and before every publish (the tool asks for one
// after a removal: msbdwebapp posts com.besiktasliseba.macstatusbar.prewarm.republish), so older leftovers are cleaned once at the next start.
static BOOL DMPrewarmQuitPruneWebApps(void) {
    if (!gPrewarmQuitSet) return NO;
    BOOL any = NO;
    for (NSString *b in gPrewarmQuitSet) if (MSBDWebAppIsID(b)) { any = YES; break; }
    if (!any) return NO;
    NSString *why = nil;
    NSDictionary *rec = MSBDWebAppRecordRead(kMSBDWebAppRecordFile, 0, &why);
    if (!rec) return NO;   // (unreadable: cannot tell installed from gone; left as it is)
    NSArray<NSString *> *kept = MSBDWebAppPrewarmPrune(gPrewarmQuitSet, rec);
    if (kept.count != gPrewarmQuitSet.count) {
        DMLog([NSString stringWithFormat:@"[prewarm] %lu deleted web app id(s) off the quit set", (unsigned long)(gPrewarmQuitSet.count - kept.count)]);
        gPrewarmQuitSet = [kept mutableCopy];
        return YES;
    }
    return NO;
}
static void DMPrewarmQuitWriteFile(void) {   // the set as dasd reads it (atomically: dasd never sees half a file)
    NSData *d = MSBDPrewarmQuitSetPlist([gPrewarmQuitSet copy], !gPrewarmAppsOn);
    if (![d writeToFile:@kMSBDPrewarmQuitSetFile atomically:YES]) DMLog(@"[prewarm] the quit set's file for dasd could not be written");
}
static void DMPrewarmQuitPublish(void) {   // persist across resprings, write dasd's file, then tell dasd
    DMPrewarmQuitPruneWebApps();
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
    if (DMPrewarmQuitPruneWebApps()) {   // (375: persist once when older leftovers were cleaned at start)
        CFPreferencesSetValue(MSB_PREWARM_SETKEY, (__bridge CFArrayRef)[gPrewarmQuitSet copy], MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(MSB_PREWARM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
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
static int DMQuitOrphanProcessesForBundle(NSString *bundleID);
#include "../common/QuitPurge.h"
#include "SMWindowKey.h"   // (DMSMKeyBundle: a Stage Manager window's key names its app, just below)
static BOOL DMQuitPurgeSwitcherItems(id sw, NSString *bundleID);
static BOOL DMQuitPurgePrepare(NSString *bundleID, BOOL windowed, void (^afterHome)(void));
// A quit by us (DMForceQuitBundle) stays "open" for its app until the app is opened again: what it does to the app -- the kill, the switcher
// removals that run later, the purge at a transition's end -- is for the instance that was quit and never for a later one (QuitPurge.h
// MSBDQuitActsOnApp). app -> the process the quit ends (DMAppPid: 0 none, -1 starting); no entry: not quit by us since it was last opened.
static NSMutableDictionary<NSString *, NSNumber *> *gQuitInstancePid;
// When a quit was last over because its app was opened again: a removal asked for by the quit and still to come (the last window of the iPad or the TV
// goes once their empty desktop is there) is not for the app's new window (DMQuitReopenedSince). app -> when.
static NSMutableDictionary<NSString *, NSNumber *> *gQuitReopenedAt;
static BOOL DMQuitReopenedSince(NSString *bundleID, CFTimeInterval asked) {
    NSNumber *at = bundleID.length ? gQuitReopenedAt[bundleID] : nil;
    if (!at || at.doubleValue < asked) return NO;
    DMLog([NSString stringWithFormat:@"[action] %@ opened again since its quit: its last window's removal is not run", bundleID]);
    return YES;
}
static void DMQuitOpenedAgain(NSString *bundleID) {   // the app is being opened, or is in front again (the user, Relaunch): is its quit over?
    NSNumber *quitPid = bundleID.length ? gQuitInstancePid[bundleID] : nil;
    if (!quitPid) return;
    // (not while the instance that was quit still runs -- its kill comes a moment after its window's close: the quit goes on, as it always did)
    if (!MSBDQuitEndsAtOpen(quitPid.intValue, DMAppPid(bundleID))) return;
    [gQuitInstancePid removeObjectForKey:bundleID];
    if (!gQuitReopenedAt) gQuitReopenedAt = [NSMutableDictionary dictionary];
    gQuitReopenedAt[bundleID] = @(CACurrentMediaTime());
    DMLog([NSString stringWithFormat:@"[action] %@ opened again after its quit: the quit is over for it", bundleID]);
}
// The process a quit is ending: noted at our quit (below) and at the App Switcher's swipe-up (DMNoteAppQuitting), until its end is over
// (MSBDSystemUtilities.m DMMemEndHeard). An open with Aerial waits for that (QuitPurge.h MSBDOpenWaitsForEnd). app -> its pid, and when. Main thread only.
static NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *gAppEnding;
static int DMAppEndingPid(NSString *bundleID) {   // the process a quit is ending, 0: none
    NSArray<NSNumber *> *e = bundleID.length ? gAppEnding[bundleID] : nil;
    return e && CACurrentMediaTime() - e[1].doubleValue < kMSBDEndGiveUpS ? e[0].intValue : 0;
}
static void DMNoteAppEnding(NSString *bundleID, int pid) {
    if (!bundleID.length || pid <= 0) return;   // (not running, or only starting: nothing ends)
    if (DMAppEndingPid(bundleID) != pid) MSBDMemoryForgetHeldOpen(bundleID);   // (another quit: an open that waited for an end that never came is not for this one)
    if (!gAppEnding) gAppEnding = [NSMutableDictionary dictionary];
    gAppEnding[bundleID] = @[@(pid), @(CACurrentMediaTime())];
    [gWindowLaunchUntil removeObjectForKey:bundleID];   // (the open before this quit is over: the next one within its 4 s is a new one, in a window again)
}
static BOOL DMAppIsEnding(NSString *bundleID) {
    NSArray<NSNumber *> *e = bundleID.length ? gAppEnding[bundleID] : nil;
    return e && MSBDOpenWaitsForEnd(e[0].intValue, CACurrentMediaTime() - e[1].doubleValue, DMAppPid(bundleID));
}
static void DMAppEndOver(NSString *bundleID, int pid) {   // that process's end is over (not a later one's, quit again meanwhile)
    if (bundleID.length && gAppEnding[bundleID][0].intValue == pid) [gAppEnding removeObjectForKey:bundleID];
}
static NSString *gQuitGoesOn;   // (an app whose quit goes on now: it left an extended display, DMQuitOffTV, or what the quit was put off for has gone, DMQuitGoesOn)
static void DMQuitNoteInstance(NSString *bundleID) {   // a quit by us begins: the instance it ends, until the app is opened again (DMQuitOpenedAgain)
    if (!bundleID.length) return;
    if (!gQuitInstancePid) gQuitInstancePid = [NSMutableDictionary dictionary];
    gQuitInstancePid[bundleID] = @(DMAppPid(bundleID));
    DMNoteAppEnding(bundleID, DMAppPid(bundleID));
    if ([gQuitGoesOn isEqualToString:bundleID]) return;   // (the same quit: an open asked for meanwhile stays kept, and runs once the quit is over)
    MSBDMemoryForgetHeldOpen(bundleID);   // (quit again while an open of it waited: it stays quit)
}
// A quit that begins with the app's way off an extended display (DMBarFrontTVLeaveFirst), or with something else going away first (DMQuitPutOff). Asked
// for again on that way, it is one quit; an open asked for between the two is dropped, as DMQuitNoteInstance drops it: the last thing asked for was the quit.
static void DMQuitNoteLeaving(NSString *bundleID) { DMNoteAppEnding(bundleID, DMAppPid(bundleID)); if (![gQuitGoesOn isEqualToString:bundleID]) MSBDMemoryForgetHeldOpen(bundleID); }
// A quit put off until the menu it was chosen in has gone (DMWaitForContextMenu), or Stage Manager's strip (DMSMStripHoldsBack): under way from now on.
// Debug switch /tmp/msb-noputoffhold: not before it really begins, as up to 1.9.5.
#define kDMForceQuitName @"force quit "   // (an action's name while it waits: this and the app)
static void DMQuitPutOff(NSString *bundleID) { if (!DMTestFlag("/tmp/msb-noputoffhold")) DMQuitNoteLeaving(bundleID); }
// ... and begins: the same quit, so an open asked for meanwhile stays kept. asked: the app's process when the quit was asked for. Another one now: that
// one ended by itself meanwhile and the app was opened again, which came after the quit.
static void DMQuitGoesOn(NSString *bundleID, int asked) {
    int now = DMAppPid(bundleID);
    if (asked >= 0 && now > 0 && now != asked) {
        DMLog([NSString stringWithFormat:@"[action] force quit %@: opened again since it was asked for (process %d, now %d): not quit", bundleID, asked, now]);
        return;
    }
    gQuitGoesOn = bundleID;
    DMForceQuitBundle(bundleID);
    gQuitGoesOn = nil;
}
// ... or never does: the app is not ending. open: the open kept for its end is done now, the app runs and nothing is in its way.
static void DMQuitCalledOff(NSString *bundleID, BOOL open) {
    [gAppEnding removeObjectForKey:bundleID];
    dispatch_block_t held = MSBDMemoryQuitCalledOff(bundleID);
    DMLog([NSString stringWithFormat:@"[action] force quit %@: put off and then left: the app goes on%@", bundleID, !held ? @"" : open ? @", and is opened as asked meanwhile" : @", an open asked for meanwhile is dropped"]);
    if (held && open) held();
}
static void DMWindowActionLeft(NSString *name) { if ([name hasPrefix:kDMForceQuitName]) DMQuitCalledOff([name substringFromIndex:kDMForceQuitName.length], YES); }
static BOOL DMQuitActsOn(NSString *bundleID) {   // may this quit still act on the app -- its kill, its switcher removals?
    NSNumber *quitPid = bundleID.length ? gQuitInstancePid[bundleID] : nil;
    return MSBDQuitActsOnApp(quitPid != nil, quitPid.intValue, DMAppPid(bundleID));
}
// The Dock's running dots (dock/RunningIndicator.m, via dlsym; 264): the apps our quit is ending now lose their dot at the click, and every dot
// follows an app's exit at once instead of the Dock's next 0.75 s look (dock/RunningDotRule.h MSBDQuitHidesDot).
#include "../dock/RunningDotRule.h"
__attribute__((visibility("default"))) NSSet<NSString *> *MSBDAppsBeingQuit(void) {   // (common/CrossPartAPI.h)
    NSMutableSet<NSString *> *out = [NSMutableSet set];
    CFTimeInterval now = CACurrentMediaTime();
    for (NSString *b in gQuitInstancePid) {
        NSNumber *at = gAppQuitAt[b];
        if (!at || now - at.doubleValue >= kMSBDQuitDotHoldS) continue;   // (the time first: the pid is read only for a quit of the last 3 s)
        if (MSBDQuitHidesDot(1, now - at.doubleValue, gQuitInstancePid[b].intValue, DMAppPid(b))) [out addObject:b];
    }
    return out;
}
static void DMDockDotsRefresh(void) {   // (the Dock looks at the running apps again now; nothing without the Dock's dots)
    static void (*refresh)(void) = NULL; static int tries = 0;
    if (!refresh && tries < 40) { tries++; refresh = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockDotsRefresh"); }
    if (refresh) refresh();
}
// DMForceQuitBundle goes on once the app is off the extended display it filled (DMBarFrontTVLeaveFirst).
static void DMQuitOffTV(NSString *bundleID, int how) {
    if (how == kMSBDTVBack) {   // (opened there again: that open came last)
        [gAppEnding removeObjectForKey:bundleID];
        MSBDMemoryForgetHeldOpen(bundleID);
    } else if (how == kMSBDTVStays) {   // (its stage is still on screen there: the process ends, nothing is taken out of SpringBoard's switcher)
        MSBDCrashReporterRecordUserQuit(bundleID, 0);
        DMPrewarmQuitAdd(bundleID);
        BKSTerminateApplicationForReasonAndReportWithDescription(bundleID, 1, false, @"killed from app switcher");
    } else {
        gQuitGoesOn = bundleID;
        DMForceQuitBundle(bundleID);
        gQuitGoesOn = nil;
    }
}
MSBD_WINDOW_CORE_SHARED void DMForceQuitBundle(NSString *bundleID) {
    // (a force quit ends an app, every window of it: handed a Stage Manager window's key, "<bundle>|<scene>", it is that window's app. The key
    //  itself named no app -- the terminate request and the switcher's clean-up found none, the app ran on -- and the quit records went under it:
    //  audit M8 of 1.8.7.2, Swipe Up to Quit. A bundle identifier has no "|": every other caller's comes as it was)
    bundleID = DMSMKeyBundle(bundleID);
    if (!bundleID.length) return;
    NSString *name = [kDMForceQuitName stringByAppendingString:bundleID];
    if (DMGARefuses(name)) {   // (the app Guided Access keeps the iPad in, or any other)
        if ([gQuitGoesOn isEqualToString:bundleID]) DMQuitCalledOff(bundleID, NO);   // (it began while this quit was put off)
        return;
    }
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop: an app whose window is on the TV is closed the way its red light closes it -- its scene goes back to the iPad's
    //  display first, then this function runs again for it, 0.25 s later, when it is no longer on the TV. Quit here directly, the app was ended
    //  with its scene still on the TV's display: Force Quit seemed to do nothing, and the app could open empty until a respring)
    if (DM_EXT15 && MSBExt15BundleOnTV(bundleID)) { DMLog([NSString stringWithFormat:@"[action] force quit %@: on the TV desktop, closed there first", bundleID]); MSBExt15CloseOnTV(bundleID); return; }
#endif
    // (chosen in an icon's menu: the quit begins once that menu has gone, 0.2 to 0.7 s, at most 3.2 s. It is under way from the choice on: the icon tapped
    //  meanwhile is kept as in the rest of the quit. SpringBoard only brought the app forward then, and the quit that began after it ended the app:
    //  17.5.1, 0 of 8 taps 0.3 and 0.45 s after the choice came back, 1.9.4 and 1.9.5)
    int asked = DMAppPid(bundleID);
    if (DMWaitForContextMenu(name, ^{ DMQuitGoesOn(bundleID, asked); })) { DMQuitPutOff(bundleID); return; }
    if (DMBarFrontTVLeaveFirst(bundleID, ^(int how) { DMQuitOffTV(bundleID, how); })) { DMQuitNoteLeaving(bundleID); return; }   // (any engine but Stage Manager, an app that fills an extended display: off it first, 1.9.5.2; an open meanwhile waits for the quit's end)
    // (Stage Manager as the engine: a strip a swipe brought out goes first, and the force quit runs once Stage Manager no longer presents it. Its
    //  windows leave their stages, hidden ones too (DMSMTakeOutOfHiddenStages: the very stages the strip shows as cards), and the app's stage is
    //  deleted: review 1.8.4.4 L2. A key's Force Quit (Spotlight's row, Return) has no touch that put the strip away)
    //  (an open meanwhile is kept as above; the strip still there after its second: the quit is left, DMWindowActionLeft)
    if (DMSMStripHoldsBack(name, ^{ DMQuitGoesOn(bundleID, asked); })) { DMQuitPutOff(bundleID); return; }
    DMWindowPinOnBundleClosed(bundleID);
    DMQuitNoteInstance(bundleID);   // (the instance this quit ends: the kill and the removals below are never for a later one)
    if (!gAppQuitAt) gAppQuitAt = [NSMutableDictionary dictionary];
    gAppQuitAt[bundleID] = @(CACurrentMediaTime());
    DMDockDotsRefresh();   // (its Dock dot goes at the click, not after the kill and the Dock's next look: MSBDAppsBeingQuit)
    MSBDIdleWakeAll();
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
MSBD_WINDOW_CORE_SHARED void DMForceQuit(SBApplication *app) { DMForceQuitBundle([app bundleIdentifier]); }
#if MSBD_EXT15
void MSBExt15ForceQuitBundle(NSString *bundle) { DMForceQuitBundle(bundle); }   // (Ext15Desktop.m: Quit in its Dock's menu)
MSBD_INTERNAL int MSBExt15QuitLeaving(NSString *bundle) { DMQuitNoteLeaving(bundle); return DMAppPid(bundle); }   // (... red on a TV window, XTVClose)
MSBD_INTERNAL void MSBExt15QuitGoesOn(NSString *bundle, int asked) { DMQuitGoesOn(bundle, asked); }
#endif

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
    MSBDAppIconClipLayer(row.iconView.layer, 30.0, 30.0 * 0.225);   // (the stock corner, or the icon theme engine's shape: common/AppIconClip.h)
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
        if ([b hasPrefix:@"local.webapp."]) MSBDWebAppSiteIconNoteEnded(b);   // (291d: a web app's new icon is registered once it has ended; WebAppsRule.h kMSBDWebAppIDPrefix)
    };
    if ([NSThread isMainThread]) note(); else dispatch_async(dispatch_get_main_queue(), note);
}
static void DMNoteAppQuitting(NSString *bid) {   // (the kill for the user's quit, DMPrewarmQuitAddFromKill: before the end it brings)
    if (!bid.length) return;
    NSString *b = [bid copy];
    dispatch_block_t note = ^{ if (!gAppsQuitting) gAppsQuitting = [NSMutableSet set]; [gAppsQuitting addObject:b]; DMNoteAppEnding(b, DMAppPid(b)); };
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
        MSBDSpotlightNoteAppExit(b, context, domain, code);
    };
    if ([NSThread isMainThread]) run();
    else dispatch_async(dispatch_get_main_queue(), run);
}
// An app that ended by itself (a crash, memory) within the 4 s after it was opened in a window: the next open is a new one, in a window again. Until the
// 4 s were over it was taken for that launch asked for twice, and opened full screen (679). A mark made in the last moment stays: this is the end of
// the process before that launch, and its new one is still to come; so does the 8 s one of a cold start behind the cover, which ends by itself.
static void DMWindowLaunchEnded(NSString *bundleID) {
    NSNumber *until = bundleID.length ? gWindowLaunchUntil[bundleID] : nil;
    if (!until || DMAppPid(bundleID) != 0 || until.doubleValue - CACurrentMediaTime() > 3.7) return;
    [gWindowLaunchUntil removeObjectForKey:bundleID];
}
%group SwitcherExitKind
%hook SBApplication
- (void)_didExitWithContext:(id)context {
    DMNoteAppExit([(SBApplication *)self bundleIdentifier], context);
    DMSharedAppDidExit((SBApplication *)self, context);
    %orig;
    MSBDIdleWakeAll();
    NSString *ended = [[(SBApplication *)self bundleIdentifier] copy];
    dispatch_async(dispatch_get_main_queue(), ^{ DMWindowLaunchEnded(ended); });
    dispatch_async(dispatch_get_main_queue(), ^{ DMDockDotsRefresh(); });   // (264: the Dock's dot follows the exit at once -- the App Switcher's swipe-up,
                                                                             //  a crash, memory -- not the Dock's next 0.75 s look)
}
%end
%end
MSBD_WINDOW_CORE_SHARED void DMCleanStaleSwitcherCards(id sw, NSString *reason) {
    if (!sw || DMTestFlag("/tmp/msb-noswitchergc")) return;
    if (DMSMEngine()) return;   // (Stage Manager as the engine: a minimized window's app can be suspended while its window -- its card -- is valid; Stage Manager keeps its own cards)
    NSString *frontBid = [DMFrontApp() bundleIdentifier];   // (the app in front is never "stale", even while its process is still starting)
    NSMutableSet<NSString *> *quit = [NSMutableSet set];   // (the only cards that may go: the app's last end was the user's quit, or a crash)
    if (gAppsEndedByQuit) [quit unionSet:gAppsEndedByQuit];
    if (gAppsEndedInCrash) [quit unionSet:gAppsEndedInCrash];
    NSArray<NSString *> *stale = MSBDStaleCards(DMSwitcherBundleIDs(sw), DMLiveRunningBundleIDs(), gAppsInFrontSinceStart, quit, frontBid, DMStaleCandidates(), CACurrentMediaTime());
    if (!stale.count) return;
    DMLog([NSString stringWithFormat:@"[switchergc] (%@) removing %lu stale switcher card(s) after %.0fs grace: %@",
           reason, (unsigned long)stale.count, kMSBDStaleCardGrace, [stale componentsJoinedByString:@", "]]);
    // (card by card, as a quit takes them: a card with another app in it that is still the user's stays -- deleted by the app's name it went whole, and
    //  Split View's other app was ended 15 to 30 s after the quit or the crash of the first)
    for (NSString *bid in stale) DMQuitPurgeSwitcherItems(sw, bid);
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
%group SwitcherCoordinator16
%hook SBMainSwitcherControllerCoordinator
// Unlike iOS 15's -viewWillAppear:, this also runs when an app simply opens full screen (the switcher hosts full-screen apps on 16), so the
// windows are faded only once the App Switcher itself is really showing (right after the call, or at the latest by the 0.2 s check).
- (void)viewWillAppearForSwitcherViewController:(id)switcherVC {
    MSBDIdleWakeAll();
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
    MSBDIdleWakeAll();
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

// Does that app count beside another one on an extended display's screen? As in a card of the App Switcher, below.
MSBD_INTERNAL BOOL MSBDWin_DMQuitOtherLives(NSString *b) {
    return MSBDQuitOtherCounts(DMQuitActsOn(b), DMAppPid(b) != 0, [gAppsEndedByQuit containsObject:b] || [gAppsEndedInCrash containsObject:b]);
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
        int others = 0;
        for (id it in all) {
            NSString *b = DMCall(it, @"bundleIdentifier");
            if (![b isEqual:bundleID] && MSBDQuitOtherCounts(DMQuitActsOn(b), DMAppPid(b) != 0, [gAppsEndedByQuit containsObject:b] || [gAppsEndedInCrash containsObject:b])) others++;
        }
        if (!MSBDQuitTakesFromCard(others)) continue;   // (it would end the other apps too)
        for (id it in all) {
            if ([DMCall(it, @"bundleIdentifier") isEqual:bundleID] && ![items containsObject:it]) {
                [items addObject:it];
                if (all.count > 1) sharedCount++; else soloCount++;
            }
        }
    }
    MSBDQuitPurgeDecision plan = MSBDQuitPurgePlan(true, true, false, false, soloCount, sharedCount);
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

// The apps on the iPad's screen that are no windows: the full-screen one, or both halves of Split View, and the one in Slide Over; with Aerial, Zetsu or
// MilkyWay4 the ones under their windows. Empty with Stage Manager (its windows are the stage's), at the Home Screen, or when the layout cannot be read.
MSBD_INTERNAL id MSBDStage_DMSMHomeCurrentState(void);   // (MSBDStageDesktops.x)
static NSSet<NSString *> *DMQuitAppsOnScreen(void) {
    NSMutableSet<NSString *> *out = [NSMutableSet set];
    if (DMSMEngine() || DMSMStageManagerOnNow()) return out;
    id state = MSBDStage_DMSMHomeCurrentState();   // (16 to 18: the iPad's own switcher; 15: the one there is)
    if (!state) state = DMCall(DMCall(DMCall(DMSwitcherController(), @"contentViewController"), @"layoutContext"), @"layoutState");
    SEL fc = NSSelectorFromString(@"floatingConfiguration");
    Method fm = state ? class_getInstanceMethod(object_getClass(state), fc) : NULL;
    BOOL parked = fm && strcmp(method_getTypeEncoding(fm), "q16@0:8") == 0 && MSBDQuitSlideOverParked(((long long (*)(id, SEL))objc_msgSend)(state, fc));
    for (NSString *name in parked ? @[@"appLayout"] : @[@"appLayout", @"floatingAppLayout"]) {   // (put away at the side: not on the screen)
        id layout = [state respondsToSelector:NSSelectorFromString(name)] ? DMCall(state, name) : nil;
        NSArray *items = [layout respondsToSelector:NSSelectorFromString(@"allItems")] ? DMCall(layout, @"allItems") : nil;
        for (id it in [items isKindOfClass:[NSArray class]] ? items : @[]) { NSString *b = DMCall(it, @"bundleIdentifier"); if ([b isKindOfClass:[NSString class]] && b.length) [out addObject:b]; }
    }
    return out;
}
// The app Command-Q quits: front, or the one of the apps on screen that has the keyboard (MSBDQuitKeysAppFirst).
MSBD_INTERNAL SBApplication *MSBDQuitAppInUse(SBApplication *front) {
    NSSet<NSString *> *on = front ? DMQuitAppsOnScreen() : nil;
    if (on.count < 2) return front;
    if (DMWindowsOwnStatusBar() || ![on containsObject:[front bundleIdentifier]]) return front;   // (a window of the engine is the app in use, also when that app stands under it in a half, or an app of another display: 698)
    id kfc = MSBDWin_DMKeyboardFocusController(); SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    NSString *keys = MSBDFocusHas(kfc, s, @"@@:") ? MSBDCoreBundleOfSceneID(DMCall(kfc, @"externalSceneWithFocus")) : nil;
    BOOL first = MSBDQuitKeysAppFirst(false, (int)on.count, keys.length && [on containsObject:keys]);
    SBApplication *app = first ? DMAppForBundle(keys) : nil;
    DMLog([NSString stringWithFormat:@"[quitpurge] %lu apps on screen, SpringBoard's front one %@, the keyboard with %@", (unsigned long)on.count, [front bundleIdentifier], keys.length ? keys : @"none of them"]);
    return app ?: front;
}

// The kill once the app's half is gone, 0.35 s for the change's own animation (as after Home, below).
static void DMQuitAfterHalf(NSString *bundleID, int looks, void (^kill)(void)) {
    BOOL wait = MSBDQuitHalfWaits([DMQuitAppsOnScreen() containsObject:bundleID] || DMBarFrontTVBeside(bundleID), looks);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((wait ? 0.1 : 0.35) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (wait) DMQuitAfterHalf(bundleID, looks - 1, kill); else kill();
    });
}
MSBD_INTERNAL BOOL MSBDStage_DMCloseHalf(NSString *bundleID);   // (MSBDStageManager.x)
static BOOL DMQuitPurgePrepare(NSString *bundleID, BOOL windowed, void (^afterHome)(void)) {
    DMQuitPurgeOurLists(bundleID);
    NSSet<NSString *> *on = windowed || !bundleID.length ? nil : DMQuitAppsOnScreen();
    // (beside another app on an extended display: its own place there closes first too, and the other one has the whole display. Left standing, ended, the
    //  other one's quit found two there and took the last one's stage out from under the screen: no menu bar and no Dock on that display, 595)
    BOOL half = MSBDQuitClosesHalfFirst(windowed, (int)on.count, bundleID.length && [on containsObject:bundleID]) || (!windowed && DMBarFrontTVBeside(bundleID));
    if (half && afterHome && MSBDStage_DMCloseHalf(bundleID)) { DMQuitAfterHalf([bundleID copy], kMSBDQuitHalfLooks, afterHome); return YES; }
    BOOL fgNonWin = !windowed && bundleID.length && [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID] && !DMBarFrontTVBeside(bundleID);
    MSBDQuitPurgeDecision plan = MSBDQuitPurgePlan(true, true, fgNonWin, half, 1, 0);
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
// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ============================================================
MSBD_INTERNAL UIImage *MSBDWin_DMAppIcon(NSString *bundleID) { return DMAppIcon(bundleID); }
MSBD_INTERNAL void MSBDWin_DMAppEndOver(NSString *bundleID, int pid) { DMAppEndOver(bundleID, pid); }
MSBD_INTERNAL int MSBDWin_DMAppEndingPid(NSString *bundleID) { return DMAppEndingPid(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMAppIsEnding(NSString *bundleID) { return DMAppIsEnding(bundleID); }
MSBD_INTERNAL BOOL MSBDWin_DMAppQuitRecently(NSString *b) { return DMAppQuitRecently(b); }
MSBD_INTERNAL void MSBDWin_DMForceQuit(SBApplication *app) { DMForceQuit(app); }
MSBD_INTERNAL void MSBDWin_DMForceQuitAll(void) { DMForceQuitAll(); }
MSBD_INTERNAL void MSBDWin_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL void MSBDWin_DMNoteAppInFront(NSString *bid) { DMNoteAppInFront(bid); }
MSBD_INTERNAL void MSBDWin_DMNoteAppQuitting(NSString *bid) { DMNoteAppQuitting(bid); }
MSBD_INTERNAL void MSBDWin_DMPrewarmAppsSet(BOOL on) { DMPrewarmAppsSet(on); }
MSBD_INTERNAL void MSBDWin_DMPrewarmBlockOff(NSString *why) { DMPrewarmBlockOff(why); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitAdd(NSString *bundleID) { DMPrewarmQuitAdd(bundleID); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID) { DMPrewarmQuitClear(bundleID); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitLoad(void) { DMPrewarmQuitLoad(); }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitPublish(void) { DMPrewarmQuitPublish(); }
MSBD_INTERNAL void MSBDWin_DMQuitOpenedAgain(NSString *bundleID) { DMQuitOpenedAgain(bundleID); }
MSBD_INTERNAL void MSBDWin_DMWindowActionLeft(NSString *name) { DMWindowActionLeft(name); }   // (an action that waited for Stage Manager's strip and was left: MSBDStageManager.x)
MSBD_INTERNAL BOOL MSBDWin_DMQuitReopenedSince(NSString *bundleID, CFTimeInterval asked) { return DMQuitReopenedSince(bundleID, asked); }
MSBD_INTERNAL SBApplication *MSBDWin_DMQuitOrphanAppForPid(int pid) { return DMQuitOrphanAppForPid(pid); }
MSBD_INTERNAL void MSBDWin_DMQuitPurgeFromCmdTab(NSString *bundleID) { DMQuitPurgeFromCmdTab(bundleID); }
MSBD_INTERNAL void MSBDWin_DMShowForceQuitList(UIView *host) { DMShowForceQuitList(host); }
MSBD_INTERNAL void MSBDWin_DMStartSwitcherGCTimer(void) { DMStartSwitcherGCTimer(); }
#if DEBUG
MSBD_INTERNAL NSSet<NSString *> *MSBDWin_DMSwitcherBundleIDs(id sw) { return DMSwitcherBundleIDs(sw); }
#endif
MSBD_INTERNAL void MSBDWin_DMSwitcherHooksInit(void) { DMSwitcherHooksInit(); }
MSBD_INTERNAL NSArray *MSBDWin_DMUserRunningApps(void) { return DMUserRunningApps(); }
MSBD_INTERNAL __typeof__(gAppsEndedByQuit) *MSBDWin_gAppsEndedByQuit_ref(void) { return &gAppsEndedByQuit; }
MSBD_INTERNAL __typeof__(gAppsEndedInCrash) *MSBDWin_gAppsEndedInCrash_ref(void) { return &gAppsEndedInCrash; }
MSBD_INTERNAL __typeof__(gAppsInFrontSinceStart) *MSBDWin_gAppsInFrontSinceStart_ref(void) { return &gAppsInFrontSinceStart; }
MSBD_INTERNAL __typeof__(gAppsQuitting) *MSBDWin_gAppsQuitting_ref(void) { return &gAppsQuitting; }
MSBD_INTERNAL __typeof__(gPrewarmQuitSet) *MSBDWin_gPrewarmQuitSet_ref(void) { return &gPrewarmQuitSet; }
