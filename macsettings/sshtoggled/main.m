// sshtoggled: the root helper of MacSettings (started by launchd as root, com.besiktasliseba.sshtoggled). Two jobs:
//
//  1. SSH: Settings (which runs as "mobile") cannot start or stop OpenSSH, so it posts a Darwin notification and this daemon loads or unloads OpenSSH's
//     launch daemon (com.openssh.sshd, which also covers the sftp subsystem) with launchctl -w (-w remembers the choice across reboots). The current state
//     is written to a file Settings can read.
//
//  2. Window-engine exclusivity for setups WITHOUT Choicy that have iCleaner Pro (2026-09-24). Only one window engine may be loaded in SpringBoard
//     (two break Full Screen mirroring over AirPlay / HDMI and fight over the windows). With Choicy, Mac Status Bar edits Choicy's deny list and this does
//     nothing. Without Choicy, the only way is iCleaner's own mechanism: <Engine>.dylib renamed to <Engine>.disabled in TweakInject (iCleaner's Tweaks page
//     then shows the true state), which needs root. Mac Status Bar asks with the Darwin notification com.besiktasliseba.msb.engines.apply (when an engine is picked
//     and at every SpringBoard start); "sshtoggled --restore-engines" (run by the prerm of Mac Status Bar and of MacSettings) renames back exactly what it
//     renamed. (1.8.0: Control Center Style's BigSurCenter and Banner Style's Destra the same way -- each loaded only while it is the style; one
//     table of the choices and their libraries with Settings, common/ExclusiveChoice.h; a downgrade to an older version gives those two back first,
//     --giveback-styles from the prerm.) Safety rules (requested: "as safe as possible, no issues
//     with updated packages, the engine switched off as rarely as possible"):
//      - acts only when Mac Status Bar is installed, Choicy is NOT and iCleaner Pro IS (with Choicy installed, anything we renamed earlier is given back);
//      - a hard-coded list of library names (the table: Aerial, MilkyWay4 + MilkyWay3SubModule, Zetsu, BigSurCenter, MacOSNotifications); no paths
//        from outside, no shell, no symlinks followed: every file is checked with lstat to be a regular file, and <name>.dylib must be in its
//        package's dpkg file list (BigSurCenter's and Destra's package: whichever owns the library, LibraryOwner);
//      - the notification carries nothing: every time, the CHOSEN engine is re-read from Mac Status Bar's own preferences and only the OTHER installed
//        engines are disabled. The chosen engine is never disabled (if WE had disabled it earlier, it is enabled again). A spoofed or repeated notification
//        can at most re-apply the correct state. No engine chosen or installed: everything we disabled is enabled again. Windowing switched off:
//        every installed engine is disabled (no engine loads; every app opens full screen), given back when it is on again;
//      - package updates: an engine update that brings back <Engine>.dylib while our old <Engine>.disabled is still there -> the new .dylib is renamed over
//        the stale .disabled in one atomic rename (the new build wins);
//      - a record of what WE renamed (/var/jb/var/lib/sshtoggled-engines/renamed); files the user renamed in iCleaner are never touched;
//      - anything unexpected (a file of another type, a file not owned by its package, an unexpected tweak folder...) -> left alone, reason logged.
//     Log: /var/jb/var/log/sshtoggled-engines.log (kept under 64 KB). Debug: a ROOT-owned file /var/jb/etc/sshtoggled-pretend-nochoicy makes it act as if
//     Choicy were not installed (for testing without uninstalling Choicy; mobile cannot create it).
#import <Foundation/Foundation.h>
#include <notify.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <limits.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <sys/wait.h>
#include <unistd.h>
#include <dispatch/dispatch.h>
#include <sys/sysctl.h>
#include <CoreFoundation/CoreFoundation.h>
#include <sys/kauth.h>
#include <pthread.h>
#include "../../common/DeviceGate.h"
#include "../../common/EngineBuilds.h"
#include "../../common/VersionGate.h"
#include "../../common/ChargeLimit.h"
#include "../../common/WelcomeRule.h"     // (MSBDWelcomeAtInstall: the welcome's install-time decision, Mac-tested)
#include "../../common/DefaultsRule.h"    // (which defaults entries an install writes: a reinstall after a removal is an update, Mac-tested)
#include "../../common/DpkgState.h"
static NSDictionary *MobilePlist(NSString *path);   // (the user's files read as the user, below)
#define MSBD_CHOICY_READ(path) MobilePlist(path)
#include "../../common/StageManagerAvailable.h"
#include "../../common/PointerAnim.h"       // (DMPtrAnimDecide: Pointer Animations given back as SpringBoard does it, Mac-tested)
#include "../../common/OptPerfGuard.h"      // (MSBDOptPerfTakeRestores: Reduce Transparency & Reduce Motion given back on removal)
#include "../../common/KeysLetGo.h"          // (switched off, and SpringBoard came up without us: the apps have their keys again)
#include "../../common/PrewarmQuitSet.h"    // (MSBDPrewarmQuitSetKept: whether SpringBoard keeps a prewarm quit set, Mac-tested)
#include "../../common/PrewarmDefault.h"    // (MSBDPrewarmAppsOn: Prewarm Apps' stored value or RAM default, Mac-tested)
#include "../../common/PrewarmPartID.h"     // (MSBDPrewarmPartCurrent: whether the running dasd has the prewarm block just installed, Mac-tested)
#include "../../common/PrefsForget.h"       // (MSBDForgetPrefsDomain: a domain emptied through cfprefsd, at a removal -- Mac-tested)
#include "../../common/AdvDiag.h"         // (1.8.9.7 Advanced Diagnostics: the hold switch MSBD_ADVDIAG_SHIPPED, the address-space request)
#if MSBD_ADVDIAG_SHIPPED
#include "AsidReading.h"                   // (System Address-Space Health: one reading per request from Settings, AsidRequest)
#endif
#include "../../statusbar/SMSwitchOn.h"     // (DMSMConsentFrom: the Stage Manager consent values)
#include "../../common/InstallAnyway.h"    // (Install Anyway in Finder, 1.9.4: the request, the part's files, the permit; Mac-tested)
#include <pwd.h>
#include "../../common/DriveEject.h"       // (a drive ejected for Finder: the request, its checks, msbdeject's run and the answer, Mac-tested)
#include "../../common/ArchiveFrames.h"    // (an archive for Finder: the request's check, section 5a)
#include "../../common/MacPointerStatus.h"   // (1.8.8.2: Settings > Pointer's Restart Pointer: which process, how often; Mac-tested)
#include "../../common/ICleaner.h"         // (iCleaner in Finder, 1.8.5: the request, iCleaner's run and the answer, Mac-tested)
#include "../../common/WebAppRecord.h"     // (1.9.0 Web Apps, section 8: the request Settings makes and the record; hold switch MSBD_WEBAPPS_SHIPPED; Mac-tested)
#include "../../common/ReynardLinks.h"          // (1.9.3 Open Links in Reynard, section 8: when the tool looks at Reynard again; Mac-tested)
#include "../../common/ReynardLinksWatch.h"     // (the same: hears of a changed Reynard; Mac-tested)
#include "../AutoLockLongest.h"            // (MS_AUTOLOCK_CHECK: removal and switch-off tell SpringBoard to look at the stored Auto-Lock)
#include "../../common/SSHSwitch.h"        // (the SSH state every switch reads, and its notification, 1.7.6; Mac-tested)
#include "../../common/CCModuleList.h"     // (our Control Center controls' identifiers: taken out of the user's lists on removal)
#include "../../common/CCAutoAdd.h"        // (RAM & CPU's once-only marker: forgotten on removal where the removal takes the control out, Mac-tested)
#include "../../common/EnginesApply.h"    // (... and its word to Settings that they load as picked)
#include "../../common/CCStyleNow.h"       // (Control Center Style, 1.8.0: the style and whether BigSurCenter may load; the choices' table, ExclusiveChoice.h)
#include "../../common/BannerStyleNow.h"   // (Banner Style, 1.8.0: the style and whether Destra may load)
#include <dlfcn.h>
#include <grp.h>

extern char **environ;

// ---- 1. SSH ----------------------------------------------------------------------------------------------------------------------------------------
static void ELog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
#define LAUNCHCTL "/var/jb/usr/bin/launchctl"
#define SSHD_PLIST "/var/jb/Library/LaunchDaemons/com.openssh.sshd.plist"
#define STATE_FILE "/var/jb/var/mobile/.sshtoggle-state"

static int run(char *const argv[]) {
    pid_t pid;
    if (posix_spawn(&pid, argv[0], NULL, NULL, argv, environ) != 0) return -1;
    int status = 0;
    waitpid(pid, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}
static int sshdLoaded(void) {
    char *argv[] = { LAUNCHCTL, "list", "com.openssh.sshd", NULL };
    FILE *dn = freopen("/dev/null", "w", stdout); (void)dn;
    int rc = run(argv);
    return rc == 0;
}
// Hardening (release plan 3d-2): the state file now lives in a ROOT-owned folder (nothing to chown, mobile cannot swap in a link). The old file in
// mobile's home is still written for one release (Mac Status Bar's menu bar reads it), but only through a descriptor opened with O_NOFOLLOW and checked
// to be a plain file with one link before anything is changed: a symlink or hard link planted there by mobile is refused, never followed.
#define STATE_DIR "/var/jb/var/lib/sshtoggled-engines"
#define STATE_FILE_NEW STATE_DIR "/ssh-state"
// (1.7.6: the line common/SSHSwitch.h reads -- 1 or 0 first, as before, then the wish acted on, the result and a count of answers -- and then
// kMSBDSSHStateNote, so Settings' row, the menu bar's icon and the Control Center control show the new state at once)
static unsigned long gSSHAnswers = 0;   // (the count goes on from the file's at the daemon's start: a switch tells a new answer from an old one)
// A write that fails (the root-owned folder cannot be written, e.g. a full disk) takes the older line away: every reader takes this file before the
// legacy one (common/SSHSwitch.h, MSBDSSHReadState), so a stale line here would show the state from before the switch; without it they read the
// legacy file, which has the new state (1.7.6 review n1).
static BOOL writeStateNew(int on, int wish, int result) {
    mkdir(STATE_DIR, 0755);
    char tmp[] = STATE_DIR "/.ssh-state.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) { unlink(STATE_FILE_NEW); return NO; }
    if (!gSSHAnswers) gSSHAnswers = MSBDSSHReadStateFrom(STATE_FILE_NEW, NULL).count;
    MSBDSSHState s = { on ? 1 : 0, wish, result, ++gSSHAnswers };
    char line[96]; int n = MSBDSSHFormatState(line, sizeof(line), s);
    BOOL ok = n > 0 && (size_t)n < sizeof(line) && write(fd, line, (size_t)n) == n;
    fchmod(fd, 0644);
    close(fd);
    if (!ok || rename(tmp, STATE_FILE_NEW) != 0) { unlink(tmp); unlink(STATE_FILE_NEW); return NO; }
    return YES;
}
static BOOL writeStateLegacy(int on) {
    int fd = open(STATE_FILE, O_WRONLY | O_CREAT | O_NOFOLLOW | O_NONBLOCK, 0644);   // (no O_TRUNC before the checks: a hard link must not be truncated)
    if (fd < 0) return NO;
    struct stat st; BOOL ok = NO;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_nlink == 1 && (st.st_uid == 0 || st.st_uid == 501)) {
        if (ftruncate(fd, 0) == 0 && write(fd, on ? "1" : "0", 1) == 1) { fchmod(fd, 0644); fchown(fd, 501, 501); ok = YES; }   // (on the descriptor, never the path)
    }
    close(fd);
    return ok;
}
static void writeStateAnswer(int on, int wish, int result) {
    BOOL written = writeStateNew(on, wish, result);
    if (writeStateLegacy(on) || written) notify_post(kMSBDSSHStateNote);   // (the new line, or only the legacy one: the readers fall back to it)
}
static void writeState(int on) { writeStateAnswer(on, -1, kMSBDSSHResultNone); }   // (only looked: no wish acted on)
static void SSHBackOnLater(const char *why);
static void apply(int on) {
    BOOL plist = access(SSHD_PLIST, F_OK) == 0;
    if (on) { char *argv[] = { LAUNCHCTL, "load", "-w", SSHD_PLIST, NULL }; run(argv); }
    else    { char *argv[] = { LAUNCHCTL, "unload", "-w", SSHD_PLIST, NULL }; run(argv); }
    int now = sshdLoaded();
    int result = now == on ? kMSBDSSHResultDone : (!plist ? kMSBDSSHResultNotInstalled : (on ? kMSBDSSHResultNoStart : kMSBDSSHResultNoStop));
    writeStateAnswer(now, on ? 1 : 0, result);
    if (result != kMSBDSSHResultDone) ELog(@"ssh: asked to turn it %s, OpenSSH is %s (%s)", on ? "on" : "off", now ? "on" : "off", MSBDSSHReason(result, on));
    if (!now) SSHBackOnLater("switched off");
}
#if DEBUG
// TEST ONLY (debug builds; never in a release build: tools/verify-release.sh refuses "/tmp/" in it): switching SSH off cuts a tester's own way in.
// While /tmp/msb-ssh-backon exists, SSH comes back on by itself 60 s after it went off -- also when the helper started with it off (a respring or a
// restart of the helper meanwhile) -- through the same path as a switch: the wish written as Settings writes it, then applied, so every switch
// shows it. The flag is removed by the tester at the end.
#define SSH_BACKON_FLAG "/tmp/msb-ssh-backon"
static void SSHBackOnLater(const char *why) {
    if (access(SSH_BACKON_FLAG, F_OK) != 0) return;
    static unsigned generation = 0;
    unsigned mine = ++generation;
    ELog(@"ssh (debug): %s with %s there -- back on in 60 s", why, SSH_BACKON_FLAG);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(60 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != generation || access(SSH_BACKON_FLAG, F_OK) != 0 || sshdLoaded()) return;
        CFPreferencesSetValue(CFSTR("sshWanted"), kCFBooleanTrue, CFSTR("com.besiktasliseba.macsettings"), CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macsettings"), CFSTR("mobile"), kCFPreferencesAnyHost);
        ELog(@"ssh (debug): back on (%s)", SSH_BACKON_FLAG);
        apply(1);
    });
}
#else
static void SSHBackOnLater(const char *why) {}
#endif
// Hardening (release plan 3d-1; 1.9.5.1): a notification only says "look"; WHAT to do comes from the question the asking side put into its folder
// (common/Asked.h), which no app in iPadOS's sandbox can write. Taken away before it is acted on: a spoofed post finds nothing. One of the version before (Settings or
// SpringBoard not started again since the update asked through our settings, `key`) is taken away there and answered, never acted on: *old.
static void ELog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static BOOL AsMobile(BOOL (^work)(void));
static NSDictionary *Asked(const char *kind, CFStringRef key, BOOL *old) {
    __block NSDictionary *d = nil;
    AsMobile(^BOOL{ d = CFBridgingRelease(MSBDAskedTake(kind, getuid() ? getuid() : 501)); return YES; });
    *old = NO;
    if (d || !key) return d;
    CFStringRef dom = CFSTR(kMSBDEjectDomain);
    CFPreferencesSynchronize(dom, CFSTR("mobile"), kCFPreferencesAnyHost);
    id v = CFBridgingRelease(CFPreferencesCopyValue(key, dom, CFSTR("mobile"), kCFPreferencesAnyHost));
    if (!v) return nil;   // (nothing asked: a repeated or spoofed post)
    CFPreferencesSetValue(key, NULL, dom, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(dom, CFSTR("mobile"), kCFPreferencesAnyHost);
    *old = YES;
    return [v isKindOfClass:[NSDictionary class]] ? v : nil;
}
static int SSHWanted(void) {   // 1/0 as asked, -1: nothing asked
    BOOL old; NSDictionary *d = Asked(kMSBDAskSSH, NULL, &old);
    return MSBDAskedSSHWish((__bridge CFDictionaryRef)d, [[NSDate date] timeIntervalSince1970]);
}
// ---- a fresh copy of mobile's settings after cfprefsd restarts (1.3.3, logic test) ----
// This helper reads mobile's settings as root (CFPreferencesCopyValue with user "mobile"), and its process keeps its own copy of them. After cfprefsd
// restarted (killall cfprefsd: a step of the test restore, and what many package scripts run) that copy was never refreshed: the engine picked before
// the restart went on being applied to Choicy at every SpringBoard start -- also after the choice was changed again through cfprefsd -- until the
// helper itself restarted (iPad 2, 16.7.7: "Choicy set to load only aerial" while SpringBoard ran Stage Manager). Reading the files instead is no
// answer: cfprefsd writes a change to its file only seconds later. So the helper notes the cfprefsd processes it started with, and when they are
// not the same any more it starts over as a fresh process (exec: same pid, launchd keeps it) and does again what it was asked, with settings read
// fresh. (This works around CoreFoundation, which does not refresh another user's settings in a long-running process after such a restart.)
static void ELog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static NSString *PrefsDaemonSignature(void) {   // every running cfprefsd as "pid@start/uid", sorted; nil when the process list cannot be read
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || len == 0) return nil;
    len += 32 * sizeof(struct kinfo_proc);   // (room for processes started in between)
    struct kinfo_proc *procs = malloc(len);
    if (!procs) return nil;
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    BOOL ok = sysctl(mib, 3, procs, &len, NULL, 0) == 0;
    if (ok) for (size_t i = 0; i < len / sizeof(struct kinfo_proc); i++) {
        if (strcmp(procs[i].kp_proc.p_comm, "cfprefsd") != 0) continue;
        [found addObject:[NSString stringWithFormat:@"%d@%ld/%u", procs[i].kp_proc.p_pid, (long)procs[i].kp_proc.p_starttime.tv_sec, procs[i].kp_eproc.e_pcred.p_ruid]];
    }
    free(procs);
    if (!ok) return nil;
    [found sortUsingSelector:@selector(compare:)];
    return [found componentsJoinedByString:@","];
}
static NSString *gPrefsDaemons = nil;   // (the cfprefsd processes this helper's settings copy belongs to; set when the daemon starts)
static char gSelfPath[PATH_MAX] = "/var/jb/usr/libexec/sshtoggled";
// The work that can be asked for, and is still to be done (a request waiting out its 2 s burst limit, or a package transaction): it is done again
// after starting over too, whoever notices the restart first (the 10 s check included).
enum { kWorkEngines = 1, kWorkLines = 2, kWorkSSH = 4, kWorkEject = 8, kWorkIClean = 16, kWorkWebApp = 32, kWorkInstall = 64 };
static unsigned gPendingWork = 0;
static volatile int gArchiveBusy = 0; // (requests of Finder's whose msbdarchive is being started, section 5a: a moment, the same)
static volatile int gInstallBusy = 0; // (Install Anyway is made ready on its own queue, section 5b: the same)
static volatile int gEjectBusy = 0;   // (an eject is under way on its own queue, section 5: never started over meanwhile -- the eject and its answer would be lost)
// (an iCleaner clean is under way, section 6: it runs in a process of its own, which answers by itself, so it never holds a start-over back -- it has
//  no time limit, and requests read meanwhile from this process's old settings were lost or applied stale until it ended, for good if it hung. The
//  fresh process is told which process runs it (--iclean-running) and waits for it as this one would: one clean at a time. Before, this process
//  waited for the clean and wrote its answer: started over meanwhile, the answer was lost -- Finder ended with "still cleaning" -- and a second tap ran
//  a second clean beside the first, which went on orphaned; audit L80 and its review)
static volatile int gICleanBusy = 0;
static volatile pid_t gICleanPid = 0;   // (the clean's process while it runs: a child of this process, which an exec keeps)
// (web app requests waiting for the tool, section 8: they live in this process only, so a start-over answers each one first -- 314, review 311
//  S5: before, the exec dropped them and Settings waited out its "no answer" time; the tool that runs then goes on and answers by itself)
static NSMutableArray<NSArray<NSString *> *> *gWebAppWaiting;
static void WebAppWriteAnswer(NSString *rid, NSString *line);
// (what was asked while a start-over waited for an eject: read from the settings this process has, so done again after the start-over -- a request
//  read meanwhile is not lost, and a switch made meanwhile is applied from mobile's settings as they are)
static unsigned gWorkWhileBusy = 0;
static void StartOverIfPrefsDaemonRestarted(unsigned work) {
    if (!gPrefsDaemons.length) return;   // (not the daemon, or its start could not read the process list)
    NSString *now = PrefsDaemonSignature();
    if (!now.length || [now isEqualToString:gPrefsDaemons]) return;
    // (an eject is under way: started over once it is done -- its end asks again, and so do the next request and the 10 s check)
    if (gEjectBusy || gInstallBusy) { gWorkWhileBusy |= work; return; }
    if (gArchiveBusy) { gWorkWhileBusy |= work; return; }
    work |= gPendingWork | gWorkWhileBusy;
    gWorkWhileBusy = 0;
    NSMutableArray *kinds = [NSMutableArray array];
    if (work & kWorkEngines) [kinds addObject:@"engines"];
    if (work & kWorkLines) [kinds addObject:@"lines"];
    if (work & kWorkSSH) [kinds addObject:@"ssh"];
    if (work & kWorkEject) [kinds addObject:@"eject"];
    if (work & kWorkIClean) [kinds addObject:@"iclean"];
    if (work & kWorkWebApp) [kinds addObject:@"webapp"];
    if (work & kWorkInstall) [kinds addObject:@"install"];
    NSString *resume = kinds.count ? [kinds componentsJoinedByString:@","] : @"none";
    pid_t clean = gICleanBusy ? gICleanPid : 0;   // (a clean under way goes on in its own process: the fresh process waits for it)
    char cleanPid[16]; snprintf(cleanPid, sizeof cleanPid, "%d", (int)clean);
    ELog(@"settings: cfprefsd restarted since this helper started (%@ -> %@) -- starting over as a fresh process so mobile's settings are read anew, then: %@%@", gPrefsDaemons, now, resume,
         clean > 0 ? [NSString stringWithFormat:@" (the clean under way goes on in its own process, %d, and answers by itself)", (int)clean] : @"");
    for (NSArray<NSString *> *wq in gWebAppWaiting ?: @[]) if (wq.count > 1) WebAppWriteAnswer(wq[1], @"error: MacStatusBar&Dock's helper restarted. Try again.");
    if (gWebAppWaiting.count) ELog(@"settings: %lu web app request(s) waiting for the tool answered 'try again' before starting over", (unsigned long)gWebAppWaiting.count);
    [gWebAppWaiting removeAllObjects];
    char *args[] = { gSelfPath, "--resume", (char *)resume.UTF8String, clean > 0 ? "--iclean-running" : NULL, cleanPid, NULL };
    execv(gSelfPath, args);
    ELog(@"settings: starting over failed (%s) -- carrying on with the settings as this process has them", strerror(errno));
    gPrefsDaemons = now;   // (not tried again for this restart)
}
// The cfprefsd processes this helper's settings copy belongs to are watched, not polled (1.8.9.3: a process list every 10 s, screen on, read
// the whole kernel process table four times over, with SpringBoard's look below): the kernel tells the moment one ends (a dispatch source on its
// pid: no wakeups until then). Then, a few seconds later (launchd has started the next one by then, as the 10 s check found it), the same check as
// before: a fresh process if they changed. One that only appears is seen by that check at the next request, screen-on or SpringBoard start, as
// before (it never makes the copy old: the job's own cfprefsd ending does). Not started over (an eject under way, or the exec failed): the ones
// listed now are watched in turn.
static void PrefsDaemonsLook(NSString *why);
static void WatchPrefsDaemons(NSString *signature) {
    static NSMutableDictionary<NSNumber *, dispatch_source_t> *watched;
    if (!watched) watched = [NSMutableDictionary dictionary];
    for (NSString *one in [signature componentsSeparatedByString:@","]) {   // ("pid@start/uid", PrefsDaemonSignature)
        pid_t pid = (pid_t)[one intValue];
        if (pid <= 0 || watched[@(pid)]) continue;
        dispatch_source_t w = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
        if (!w) continue;
        dispatch_source_set_event_handler(w, ^{
            dispatch_source_cancel(watched[@(pid)]); [watched removeObjectForKey:@(pid)];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ PrefsDaemonsLook([NSString stringWithFormat:@"cfprefsd %d ended", (int)pid]); });
        });
        watched[@(pid)] = w;
        dispatch_resume(w);
    }
}
static void PrefsDaemonsLook(NSString *why) { @autoreleasepool {
    StartOverIfPrefsDaemonRestarted(0);   // (a fresh process before the next request; pending work is resumed)
    WatchPrefsDaemons(gPrefsDaemons);     // (still this process: what it notes now is watched)
} }
// Hardening (release plan 3d-5): a burst of posts runs the work at most once per 2 s (the last request wins; later ones are coalesced into one run).
// (1.9.5.2) By a clock that only goes forward: with the date set back by an hour, every such request waited an hour.
static double SteadyNow(void) { return (double)clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / NSEC_PER_SEC; }   // (goes on while the iPad sleeps)
static void Debounced(double *last, BOOL *pending, void (^work)(void)) {
    if (*pending) return;
    double wait = *last + 2.0 - SteadyNow();
    if (wait <= 0) { *last = SteadyNow(); work(); return; }
    *pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ *pending = NO; *last = SteadyNow(); work(); });
}
static void SSHRequest(void) {
    static double last = 0; static BOOL pending = NO;
    gPendingWork |= kWorkSSH;
    Debounced(&last, &pending, ^{ StartOverIfPrefsDaemonRestarted(kWorkSSH); gPendingWork &= ~kWorkSSH; int w = SSHWanted(); if (w >= 0) apply(w); else writeState(sshdLoaded()); });
}

// ---- 2. window-engine exclusivity (iCleaner Pro without Choicy) -----------------------------------------------------------------------------------
#define TWEAKDIR "/var/jb/usr/lib/TweakInject"
#define ESTATEDIR "/var/jb/var/lib/sshtoggled-engines"
#define ESTATEFILE ESTATEDIR "/renamed"
#define ELOGFILE "/var/jb/var/log/sshtoggled-engines.log"

static void ELog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void ELog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt); NSString *line = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
    struct stat st;
    if (stat(ELOGFILE, &st) == 0 && st.st_size > 64 * 1024) rename(ELOGFILE, ELOGFILE ".old");
    FILE *f = fopen(ELOGFILE, "a"); if (!f) return;
    char when[32]; time_t now = time(NULL); struct tm tm; localtime_r(&now, &tm); strftime(when, sizeof when, "%Y-%m-%d %H:%M:%S", &tm);   // (no date formatter made per line)
    fprintf(f, "%s %s\n", when, line.UTF8String); fclose(f);
}
// engine key (Mac Status Bar's windowEngine preference) -> its libraries, and its package (the table, common/ExclusiveChoice.h)
static NSDictionary<NSString *, NSArray<NSString *> *> *EngineLibs(void) { return MSBDExValues(@"windowEngine"); }
static NSDictionary<NSString *, NSString *> *EnginePackage(void) { return MSBDExPackages(@"windowEngine"); }
// dpkg's status file (often 1-3 MB): read again only when it changed (dpkg replaces it with a rename, so a new inode, mtime or size means new contents).
static NSString *DpkgStatus(void) {
    static NSString *cache; static struct timespec mtime; static ino_t ino; static off_t size;
    struct stat st;
    if (stat("/var/jb/var/lib/dpkg/status", &st) != 0) return @"";
    if (cache && st.st_ino == ino && st.st_size == size && st.st_mtimespec.tv_sec == mtime.tv_sec && st.st_mtimespec.tv_nsec == mtime.tv_nsec) return cache;
    NSString *s = [NSString stringWithContentsOfFile:@"/var/jb/var/lib/dpkg/status" encoding:NSUTF8StringEncoding error:nil];
    if (!s) return cache ?: @"";
    cache = s; ino = st.st_ino; size = st.st_size; mtime = st.st_mtimespec;
    return cache;
}
// dpkg (or apt in front of it) is in the middle of a transaction: it holds a write lock on one of these files. During an install, an upgrade from the
// old separate packages or a removal, libraries appear and disappear and our own package is only "half-configured", so nothing may be decided from what
// is seen then (it would look like "not installed" or "switched off"). Callers wait and look again once the lock is free.
static BOOL DpkgBusy(void) {
    for (const char *p = "/var/jb/var/lib/dpkg/lock-frontend"; p; p = strcmp(p, "/var/jb/var/lib/dpkg/lock") ? "/var/jb/var/lib/dpkg/lock" : NULL) {
        int fd = open(p, O_RDONLY | O_NOFOLLOW);
        if (fd < 0) continue;
        struct flock fl = { .l_type = F_WRLCK, .l_whence = SEEK_SET, .l_start = 0, .l_len = 0 };
        BOOL held = fcntl(fd, F_GETLK, &fl) == 0 && fl.l_type != F_UNLCK;
        close(fd);
        if (held) return YES;
    }
    return NO;
}
// Our own package is asked with MSBDPackageInstalled (DpkgState.h: installed, held or not), only once DpkgBusy says no dpkg run is in progress;
// other packages with MSBDPackageOnDisk. (A rule of our own here, "install ok installed", took a held MacStatusBar&Dock for not installed: M11.)
#if DEBUG   // (--dry-run-engines --old: the rule before 1.4.1, "install ok installed" only -- the device comparison of M-1)
static BOOL gDryOldRule = NO;
static BOOL PackageInstalledBefore141(NSString *status, NSString *pkg) {
    NSRange r = [status rangeOfString:[NSString stringWithFormat:@"Package: %@\n", pkg]];
    if (r.location == NSNotFound) return NO;
    NSRange end = [status rangeOfString:@"\n\n" options:0 range:NSMakeRange(r.location, status.length - r.location)];
    NSString *block = [status substringWithRange:NSMakeRange(r.location, (end.location == NSNotFound ? status.length : end.location) - r.location)];
    return [block containsString:@"Status: install ok installed"];
}
#define MSBDPackageOnDisk(s, p) (gDryOldRule ? PackageInstalledBefore141((s), (p)) : MSBDPackageOnDisk((s), (p)))
#endif
static BOOL ChoicyInstalled(NSString *status) {
#if DEBUG   // (test switch: never in a release build)
    struct stat st;
    if (lstat("/var/jb/etc/sshtoggled-pretend-nochoicy", &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0) return NO;
#endif
    return MSBDPackageOnDisk(status, @"com.opa334.choicy");   // (on disk: installed, or being set up in the dpkg run of the postinst, M-1)
}
static BOOL ICleanerInstalled(NSString *status) {
    return MSBDPackageOnDisk(status, @"com.exile90.icleanerpro") || MSBDPackageOnDisk(status, @"xyz.cypwn.icleanerpro");
}
static BOOL IsRegular(NSString *path) { struct stat st; return lstat(path.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode); }
static BOOL Exists(NSString *path) { struct stat st; return lstat(path.fileSystemRepresentation, &st) == 0; }
static BOOL OwnedByPackage(NSString *pkg, NSString *name) {
    NSString *list = [NSString stringWithContentsOfFile:[NSString stringWithFormat:@"/var/jb/var/lib/dpkg/info/%@.list", pkg] encoding:NSUTF8StringEncoding error:nil];
    if (!list) return NO;
    NSString *a = [NSString stringWithFormat:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/%@.dylib", name], *b = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", name];
    for (NSString *line in [list componentsSeparatedByString:@"\n"]) if ([line isEqualToString:a] || [line isEqualToString:b]) return YES;
    return NO;
}
static NSMutableOrderedSet<NSString *> *LoadRecord(void) {   // (only the table's libraries count: ExclusiveChoice.h)
    NSString *s = [NSString stringWithContentsOfFile:@ESTATEFILE encoding:NSUTF8StringEncoding error:nil];
    return [NSMutableOrderedSet orderedSetWithArray:MSBDExRenamesIn(s ?: @"")];
}
// The package that owns a library the table names no package for (BigSurCenter: more than one repository has it, under more than one name): the
// one whose dpkg file list has its .dylib, in either tweak folder's spelling; nil for none. The lists are read again only when dpkg's status file
// changed (about 400 small files on the iPad 2, a few tens of milliseconds), and only when the library is there at all.
static NSString *LibraryOwner(NSString *name) {
    static NSMutableDictionary<NSString *, NSString *> *owners; static struct timespec mtime; static ino_t ino; static off_t size;
    struct stat st; memset(&st, 0, sizeof(st));
    stat("/var/jb/var/lib/dpkg/status", &st);   // (dpkg replaces the file with a rename: a new inode, mtime or size means new lists)
    if (!owners || st.st_ino != ino || st.st_size != size || st.st_mtimespec.tv_sec != mtime.tv_sec || st.st_mtimespec.tv_nsec != mtime.tv_nsec) {
        owners = [NSMutableDictionary dictionary]; ino = st.st_ino; size = st.st_size; mtime = st.st_mtimespec;
    }
    if (owners[name]) return owners[name].length ? owners[name] : nil;
    NSString *a = [NSString stringWithFormat:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/%@.dylib", name], *b = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", name];
    NSString *dir = @"/var/jb/var/lib/dpkg/info", *owner = @"", *file = [NSString stringWithFormat:@"/%@.dylib", name];
    for (NSString *f in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil] sortedArrayUsingSelector:@selector(compare:)]) {
        if (![f hasSuffix:@".list"]) continue;
        NSString *list = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:f] encoding:NSUTF8StringEncoding error:nil];
        if (![list containsString:file]) continue;
        for (NSString *line in [list componentsSeparatedByString:@"\n"]) if ([line isEqualToString:a] || [line isEqualToString:b]) { owner = [f stringByDeletingPathExtension]; break; }
        if (owner.length) break;
    }
    owners[name] = owner;
    return owner.length ? owner : nil;
}
static void SaveRecord(NSOrderedSet<NSString *> *set) {
    if (set.count == 0) { unlink(ESTATEFILE); return; }
    mkdir(ESTATEDIR, 0755);
    NSString *tmp = @ESTATEFILE ".tmp";
    [[[set array] componentsJoinedByString:@"\n"] writeToFile:tmp atomically:NO encoding:NSUTF8StringEncoding error:nil];
    rename(tmp.fileSystemRepresentation, ESTATEFILE);
}
static BOOL gStageManagerChosen = NO;   // (set by ChosenEngine: Stage Manager is the engine -- no third-party engine loads, as with windowing off)
static BOOL gEngineUnknown = NO;        // (set by ChosenEngine: an engine is picked that this version does not know)
static NSString *OffWhy(void) { return gEngineUnknown ? @"the picked engine is not one of this version's" : gStageManagerChosen ? @"Stage Manager is the engine" : @"windowing off"; }   // (the log's words for "no engine loads")
// The iPadOS versions Stage Manager was tried on as the window engine (DefaultsV's first install, and a check that is still to come).
static BOOL StageManagerTested(void) { NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion; return (v.majorVersion == 16 && v.minorVersion >= 1) || v.majorVersion == 17 || v.majorVersion == 18; }
static NSString *ChosenEngine(BOOL *windowing) {   // read from Mac Status Bar's own preferences, never from the request
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), CFSTR("com.besiktasliseba.macstatusbar"), CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef w = CFPreferencesCopyValue(CFSTR("windowingEnabled"), CFSTR("com.besiktasliseba.macstatusbar"), CFSTR("mobile"), kCFPreferencesAnyHost);
    NSString *engine = (e && CFGetTypeID(e) == CFStringGetTypeID()) ? [(__bridge NSString *)e copy] : nil;
    *windowing = !(w && CFGetTypeID(w) == CFBooleanGetTypeID() && !CFBooleanGetValue(w));
    if (!w && [engine isEqualToString:@"off"]) *windowing = NO;   // (the old picker's "Off", before the switch existed: SpringBoard honours it too)
    // (a name this version does not know -- a newer version's engine, this one put back over it --: none of the others loads in its place, which nobody
    //  picked; as with windowing off, until one is picked in Settings. It counted as no pick, and Aerial loaded; 1.9.5.3)
    gEngineUnknown = !MSBDExEngineKnown(engine);
    if (gEngineUnknown) { ELog(@"engines: the picked engine is not one this version knows -- no engine loads until one is picked"); engine = nil; *windowing = NO; }
    // Stage Manager as the engine (iPadOS 16+): Apple's own windowing, so none of the third-party engines may load -- the same as windowing off here
    // (SpringBoard keeps Stage Manager on itself: StatusBar.x DMSMEngine). On iPadOS 15 it is not offered; a stored pick there counts as none.
    // (logic test F6: Stage Manager picked where it can't run -- TrollPad removed -- counts as not picked: the default engine, not "no windows")
    if ([engine isEqualToString:@"stagemanager"] && !MSBDStageManagerAvailable()) { ELog(@"engines: Stage Manager is picked but can't run on this iPad -- the default engine instead"); engine = nil; }
    // (and where SpringBoard's self-check of the engine's private API failed on this iPadOS build -- the same verdict SpringBoard and Settings go
    //  by, common/StageManagerAvailable.h: SpringBoard keeps the engine off, so the default engine must load, as if Stage Manager were not there)
    NSString *why = nil;
    int smVerdict = [engine isEqualToString:@"stagemanager"] ? MSBDStageManagerVerdict(&why, NULL) : 1;
    // (not checked yet: SpringBoard checks at its next start. On a version it was tried on it is counted on -- after a first install another engine loaded beside
    //  it for that one start, and a second respring was asked for, 708. Should the check fail, SpringBoard says so and the default engine is switched on then)
    if (smVerdict == -1 && StageManagerTested()) smVerdict = 1;
    if (smVerdict == -1) why = @"not checked on this iPadOS build yet";   // (until then the default engine)
    if ([engine isEqualToString:@"stagemanager"] && smVerdict != 1) { ELog(@"engines: Stage Manager is picked but not supported on this iPadOS version (%@) -- the default engine instead", why ?: @"self-check failed"); engine = nil; }
    BOOL stageManager = [engine isEqualToString:@"stagemanager"] && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16;
    gStageManagerChosen = stageManager;
    if (stageManager) *windowing = NO;
    // Stock status bar: the chosen engine always runs on its own (Settings > Status Bar Style says so, and the Enable Windowing switch is hidden
    // there), so a windowing switch left off from Mac mode does not stop it. Back in Mac mode the switch counts again.
    CFPropertyListRef st = CFPreferencesCopyValue(CFSTR("stockStatusBar"), CFSTR("com.besiktasliseba.macstatusbar"), CFSTR("mobile"), kCFPreferencesAnyHost);
    // (not with Stage Manager as the engine, logic test F3: in stock mode this undid the rule above and Aerial loaded next to Stage Manager)
    if (!stageManager && !gEngineUnknown && st && CFGetTypeID(st) == CFBooleanGetTypeID() && CFBooleanGetValue(st)) *windowing = YES;
    if (st) CFRelease(st);
    if (e) CFRelease(e);
    if (w) CFRelease(w);
    return engine;
}
// The engine to keep loading: the one picked in Settings while its package is installed (not MilkyWay4 on iPadOS 16: SpringBoard ignores that pick
// there); otherwise the one SpringBoard uses when nothing is picked (EngineBuilds.h), so a fresh install with two engines gets exclusivity from its
// first start. An engine the user switched off themselves (not by us) -- in Choicy's global list or SpringBoard's own, or with iCleaner Pro -- is
// never made the default (ExclusiveChoice.h MSBDExEngineCanBeDefault: the same reader as Control Center Style's). *picked says which.
static NSData *MobileFileData(NSString *path);        // (the user's files read as the user, below)
static NSData *MobileFileDataTo(NSString *path, off_t most);
static NSDictionary *MobilePlist(NSString *path);
static NSString *EngineToKeep(NSString *status, BOOL *windowing, BOOL *picked) {
    NSString *stored = ChosenEngine(windowing);
    NSDictionary *libs = EngineLibs(), *pkgs = EnginePackage();
    BOOL ios16 = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16;
    *picked = stored && pkgs[stored] && MSBDPackageOnDisk(status, pkgs[stored]) && !(ios16 && [stored isEqualToString:@"milkyway"]);
    if (*picked) return stored;
    NSDictionary *choicy = MobilePlist(kMSBDExChoicyPrefs), *record = MobilePlist(kMSBDExChoicyRecord);
    NSArray<NSString *> *renamed = [LoadRecord() array];
    NSString *(^path)(NSString *) = ^NSString *(NSString *lib) {
        NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", lib];
        return Exists(dylib) ? dylib : [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", lib];
    };
    return MSBDDefaultEngine(^BOOL(NSString *e) {
        if (!MSBDPackageOnDisk(status, pkgs[e])) return NO;
        NSString *lib = libs[e][0];
        return MSBDExEngineCanBeDefault(lib, choicy, record, renamed, Exists([NSString stringWithFormat:@TWEAKDIR "/%@.dylib", lib]), Exists([NSString stringWithFormat:@TWEAKDIR "/%@.disabled", lib]));
    }, path);
}
// Control Center Style (1.8.0, common/CCStyle.h): the style for mobile by the one rule, from the real state -- BigSurCenter installed (its library,
// .dylib or our .disabled, owned by a package on disk) and not switched off by the user themselves (in Choicy, or iCleaner Pro's rename, not ours:
// ExclusiveChoice.h). *bscPackage: BigSurCenter's package, nil when it is not installed. BigSurCenter loads only with its own style.
static int ChosenCCStyle(NSString *status, NSString **bscPackage) {
    BOOL dylib = Exists(@TWEAKDIR "/BigSurCenter.dylib"), disabled = Exists(@TWEAKDIR "/BigSurCenter.disabled"), there = dylib || disabled;
    NSString *owner = there ? LibraryOwner(@"BigSurCenter") : nil;
    BOOL installed = owner && MSBDPackageOnDisk(status, owner);
    if (bscPackage) *bscPackage = installed ? owner : nil;
    int verdict = MSBDCCMacVerdictNow(NULL);
    BOOL userOff = installed && MSBDExUserOff(@"BigSurCenter", MobilePlist(kMSBDExChoicyPrefs), MobilePlist(kMSBDExChoicyRecord), [LoadRecord() array], dylib, disabled);
    return MSBDCCStyleChosen(MSBDCCStyleStoredFor(CFSTR("mobile")), installed, userOff,
                             MSBDCCMacRuns((int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion, verdict, MSBDCCStockBarStoredFor(CFSTR("mobile"))));
}
// Banner Style (1.8.0, common/BannerStyle.h): the style for mobile by the one rule, from the real state -- Destra installed (its library, .dylib
// or our .disabled, owned by a package on disk). A never-set style is ours (Mac, or iPadOS where the old switch was turned off), Destra installed
// or not (KT 3 Nov), so Destra is kept out then. *destraPackage: Destra's package, nil when it is not installed. Destra loads only with its own
// style.
static int ChosenBannerStyle(NSString *status, NSString **destraPackage) {
    BOOL there = Exists(@TWEAKDIR "/MacOSNotifications.dylib") || Exists(@TWEAKDIR "/MacOSNotifications.disabled");
    NSString *owner = there ? LibraryOwner(@"MacOSNotifications") : nil;
    BOOL installed = owner && MSBDPackageOnDisk(status, owner);
    if (destraPackage) *destraPackage = installed ? owner : nil;
    return MSBDBannerStyleChosen(MSBDBannerStyleStoredFor(CFSTR("mobile")), MSBDBannerLegacyFor(CFSTR("mobile")), installed);
}
// SpringBoard asks at every start; when this really changed which engines load, it is told (the state names that SpringBoard), and only then does it
// ask for the respring that finishes the switch (StatusBar.x, DMCheckEngineWarnings). 1.8.0: the state says what changed too, above SpringBoard's
// pid -- kChangedEngines, kChangedCCStyle (BigSurCenter kept out or let in: its own words in the question, statusbar/CCStyleSB.h), kChangedBanners
// (Destra the same, statusbar/BannerStyleSB.h).
enum { kChangedEngines = 1, kChangedCCStyle = 2, kChangedBanners = 4 };
static int SpringBoardPid(time_t *started);   // (section 3)
static BOOL gTellSpringBoard = YES;   // (NO in the postinst's run, ApplyEnginesAtInstall: the SpringBoard running then is the one being replaced)
static void TellSpringBoardChanged(unsigned what) {
    if (!gTellSpringBoard || !what) return;
    static int token = 0;
    if (!token && notify_register_check("com.besiktasliseba.msb.engines.changed", &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    notify_set_state(token, ((uint64_t)what << 32) | (uint32_t)SpringBoardPid(NULL));
    notify_post("com.besiktasliseba.msb.engines.changed");
}
static void EnableOurs(NSString *name, NSMutableOrderedSet *record, NSString *why) {   // only a library WE disabled is renamed back
    if (![record containsObject:name]) return;
    NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", name], *disabled = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", name];
    if (IsRegular(disabled) && !Exists(dylib)) {
        if (rename(disabled.fileSystemRepresentation, dylib.fileSystemRepresentation) != 0) { ELog(@"%@: could not enable (%s) -- left as it is", name, strerror(errno)); return; }
        ELog(@"%@: enabled again (%@)", name, why);
    } else if (IsRegular(disabled) && IsRegular(dylib)) {
        unlink(disabled.fileSystemRepresentation);   // (an update brought the library back meanwhile: the old disabled copy is stale)
        ELog(@"%@: already back (an update); the stale .disabled copy removed (%@)", name, why);
    } else ELog(@"%@: nothing to enable (%@)", name, why);
    [record removeObject:name];
}
static void GiveBackAll(NSString *why) {
    NSMutableOrderedSet *record = LoadRecord();
    for (NSString *n in [[record array] copy]) EnableOurs(n, record, why);   // (a copy: it takes each out of the record)
    SaveRecord(record);
}
// A library of `pkg` renamed to .disabled, as iCleaner Pro does, and recorded as ours (the checks below; anything unexpected is left alone, said
// in the log). why: whose choice keeps it out. YES when it was renamed now.
static BOOL DisableOurs(NSString *name, NSString *pkg, NSMutableOrderedSet *record, NSString *why) {
    NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", name], *disabled = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", name];
    if (!Exists(dylib)) return NO;   // (already disabled, by us or by the user)
    if (!IsRegular(dylib)) { ELog(@"%@: not a plain file -- left alone", name); return NO; }
    if (!OwnedByPackage(pkg, name)) { ELog(@"%@: not in %@'s file list -- left alone", name, pkg); return NO; }
    if (Exists(disabled) && !IsRegular(disabled)) { ELog(@"%@: its .disabled name is taken by something else -- left alone", name); return NO; }
    BOOL stale = Exists(disabled);
    if (rename(dylib.fileSystemRepresentation, disabled.fileSystemRepresentation) != 0) { ELog(@"%@: rename failed (%s) -- left alone", name, strerror(errno)); return NO; }
    [record addObject:name];
    ELog(@"%@: disabled (%@)%@", name, why, stale ? @" -- an update had brought it back: the new build replaced the stale .disabled copy" : @"");
    return YES;
}
static BOOL MacStatusBarSwitchedOff(NSString *status, NSString **how);   // (section 3)
static void ChoicyApplyChoices(NSString *why);                      // (section 3)
static void GiveBackChoicyEntriesOf(NSArray<NSString *> *libs, NSString *why);   // (section 3)
// Is the tweak meant to run (VersionGate.h)? Not on an untested iPadOS without "Enable Anyway", not in the crash guard's safe mode: then only the
// Settings rows load, and no other engine may be kept from loading. SpringBoard's decision at its start wins (what really runs); before it has
// decided (the daemon's start at boot), the switches are read -- as mobile, since this helper runs as root (VersionGate's own reader reads the
// current user's preferences).
static void ApplyEngineRenames(NSString *reason, NSString *status);
static BOOL TweakSwitchedOn(void);   // (what the switches say: the next SpringBoard's answer)
static BOOL TweakMeantToRun(void) {
    uint64_t sb = MSBDGateReadState(MSBD_GATE_STATE);
    return sb ? sb == 2 : TweakSwitchedOn();
}
static BOOL TweakSwitchedOn(void) {
    CFStringRef domain = CFSTR(MSBD_GATE_DOMAIN);
    CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFStringRef key = MSBDVersionTested() ? CFSTR(MSBD_SAFE_KEY) : CFSTR(MSBD_GATE_KEY);
    CFPropertyListRef v = CFPreferencesCopyValue(key, domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    return MSBDVersionTested() ? !on : on;   // (tested: on unless in safe mode; untested: only with Enable Anyway)
}
// Up to 1.9.4 the crash guard could switch the whole tweak off 8 s after a start, for the NEXT start: SpringBoard went on with it, perhaps for days, and
// the respring of an update carried it out: the new version was off with nothing wrong. Such an old switch-off goes at an install, with its note, as
// Turn Back On has it. Only that one: a start that switches the tweak off itself says "off" as its word (1), and in Safe Mode there is no word.
static void ClearOldLooksSwitchOff(void) {
    if (!MSBDVersionTested() || MSBDGateReadState(MSBD_GATE_STATE) != 2) return;
    CFStringRef domain = CFSTR(MSBD_GATE_DOMAIN);
    CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_SAFE_KEY), domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL off = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
    if (v) CFRelease(v);
    if (!off) return;
    CFPreferencesSetValue(CFSTR(MSBD_SAFE_KEY), NULL, domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("crashGuardAction"), NULL, domain, CFSTR("mobile"), kCFPreferencesAnyHost);   // (MSBD_GUARD_ACTION_KEY, CrashGuard.h)
    CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    ELog(@"install: a switch-off the crash guard had stored while SpringBoard went on is cleared: this version starts clean");
}
// Whether SpringBoard keeps a prewarm quit set (common/PrewarmQuitSet.h MSBDPrewarmQuitSetKept): Mac Status Bar's old on/off and Use Stock Status Bar
// as SpringBoard reads them -- as mobile --, and whether its status bar part runs (TweakMeantToRun). The postinst asks it before it makes dasd's
// file from cfprefsd's copy of the set (--quit-set-kept: 0 kept, 1 not).
static BOOL QuitSetKept(void) {
    CFStringRef d = CFSTR("com.besiktasliseba.macstatusbar");
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("tweakEnabled"), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef s = CFPreferencesCopyValue(CFSTR("stockStatusBar"), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL kept = MSBDPrewarmQuitSetKept((__bridge id)e, (__bridge id)s, TweakMeantToRun());
    if (e) CFRelease(e);
    if (s) CFRelease(s);
    return kept;
}
// Whether the running dasd has the prewarm block just installed (common/PrewarmPartID.h): its start stamp is that dasd's -- the process at the stamp's
// pid is dasd and started at the stamp's time -- and names the build ID in the part's file installed now. The postinst asks it before it restarts
// dasd (--dasd-part-current: 0 it has, the restart is left out; 1 dasd starts again to load the part, as at every install before 1.7.2).
static BOOL DasdPartCurrent(void) {
    char stamp[160] = {0};
    NSData *said = MobileFileDataTo(@kMSBDPrewarmLoadedFile, 4096);   // (one short line)
    if (!said) return NO;
    [said getBytes:stamp length:MIN(said.length, sizeof stamp - 1)];
    MSBDPrewarmStampProc p; char sid[kMSBDPrewarmPartIDLen + 1];
    if (!MSBDPrewarmStampParse(stamp, &p, sid, sizeof sid) || p.pid > INT_MAX) return NO;
    MSBDPrewarmRunning run = { 0, NULL, 0, 0 };
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, (int)p.pid };
    char comm[MAXCOMLEN + 1] = {0};
    memset(&kp, 0, sizeof kp);
    if (sysctl(mib, 4, &kp, &len, NULL, 0) == 0 && len >= sizeof kp && kp.kp_proc.p_pid == (pid_t)p.pid) {   // (no such process: the call answers 0 bytes)
        memcpy(comm, kp.kp_proc.p_comm, MAXCOMLEN);
        run.found = 1; run.name = comm; run.startSec = (long long)kp.kp_proc.p_starttime.tv_sec; run.startUsec = (long)kp.kp_proc.p_starttime.tv_usec;
    }
    NSData *part = [NSData dataWithContentsOfFile:@kMSBDPrewarmPartFile options:NSDataReadingMappedIfSafe error:nil];
    char iid[kMSBDPrewarmPartIDLen + 1] = {0};
    if (!part || !MSBDPrewarmPartIDIn(part.bytes, part.length, iid, sizeof iid)) return NO;
    return MSBDPrewarmPartCurrent(stamp, run, iid) != 0;
}
// Turned on again in Settings while this SpringBoard runs without us: the others stay out from then on, as long as this SpringBoard runs (its pid and start) and the
// switch stays on. The helper's own looks gave them all back (25 s after SpringBoard's start; a start of its own, cfprefsd having restarted), and the next start ran
// with all of them after all (761). The switch alone does not say it: at a start that could not tell, on a full disk, it is on too. In a file of root's, as this
// process starts over; and in memory, should that file not get written.
#define READYFOR ESTATEDIR "/ready-for"
static NSString *gReadyFor;
static BOOL ReadyForNextStart(BOOL asked) {
    time_t started = 0; int pid = SpringBoardPid(&started);
    if (!TweakSwitchedOn()) { gReadyFor = nil; unlink(READYFOR); return NO; }
    if (!pid) return asked;
    NSString *now = [NSString stringWithFormat:@"%d %ld", pid, (long)started];
    if (asked) { gReadyFor = now; mkdir(ESTATEDIR, 0755); [now writeToFile:@READYFOR atomically:YES encoding:NSUTF8StringEncoding error:nil]; return YES; }
    return [gReadyFor isEqualToString:now] || [[NSString stringWithContentsOfFile:@READYFOR encoding:NSUTF8StringEncoding error:nil] isEqualToString:now];
}
static void ApplyEngines(NSString *reason) {
    static BOOL retryPending = NO, logged = NO;
    BOOL asked = [reason isEqualToString:@"request"] || [reason isEqualToString:@"manual"];
    StartOverIfPrefsDaemonRestarted(asked ? kWorkEngines : 0);   // (also for a retry after a package transaction, which can restart cfprefsd itself)
    if (DpkgBusy()) {   // (mid-transaction our own package looks "not installed": decided once it is over)
        if (asked) gPendingWork |= kWorkEngines;
        if (!logged) ELog(@"%@: a package transaction is running -- looked at again once it is over", reason);
        logged = YES;
        if (!retryPending) {
            retryPending = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ retryPending = NO; uint64_t began = MSBDEnginesNow(); ApplyEngines(reason); if (asked && !(gPendingWork & kWorkEngines)) MSBDEnginesSayDone(began); });
        }
        return;
    }
    logged = NO;
    if (asked) gPendingWork &= ~kWorkEngines;
    NSString *status = DpkgStatus();
    if (!MSBDPackageInstalled(status, @"com.besiktasliseba.macstatusbaranddock")) { GiveBackAll(@"Mac Status Bar is not installed"); ELog(@"%@: Mac Status Bar not installed -- nothing to do", reason); return; }
    // (asked from Settings with the switch on again, Turn Back On or Enable Anyway: for the next SpringBoard, though this one runs without us. Let go at its start,
    //  every installed engine loaded beside the picked one after the respring, and with Stage Manager as the pick that one went off, SG-2)
    if (!TweakMeantToRun() && !ReadyForNextStart(asked)) {   // (nothing of the table kept from loading while ours does not run: the renames, and our Choicy entries -- every library's,
                                //  the engines' too, the record kept for the next start's apply; 1.8.0 review 7: Choicy's stayed, BigSurCenter and Destra denied)
        NSString *off = @"MacStatusBar&Dock is off (untested iPadOS or safe mode)";
        GiveBackAll(off);
        if (ChoicyInstalled(status)) GiveBackChoicyEntriesOf(MSBDExAllLibs(), off);
        ELog(@"%@: MacStatusBar&Dock is off (untested iPadOS without Enable Anyway, or the crash guard's safe mode) -- no engine, BigSurCenter or Destra kept from loading", reason);
        return;
    }
    if (ChoicyInstalled(status)) {   // (Mac Status Bar asks at every SpringBoard start: its engine choice is made sure of in Choicy too -- safety net for a
                                     //  switch-on the watcher could not prepare before the respring; only our recorded engine entries change)
        GiveBackAll(@"Choicy is installed");
        NSString *how = nil;
        if (([reason isEqualToString:@"request"] || [reason isEqualToString:@"manual"]) && !MacStatusBarSwitchedOff(status, &how)) ChoicyApplyChoices([reason isEqualToString:@"manual"] ? @"manual" : @"Mac Status Bar started");
        return;
    }
    if (!ICleanerInstalled(status)) { ELog(@"%@: neither Choicy nor iCleaner Pro installed -- nothing to do", reason); return; }
    ApplyEngineRenames(reason, status);
}
// iCleaner Pro setups (no Choicy): every installed engine but the chosen one renamed to .disabled, as iCleaner does (ApplyEngines, and the postinst's
// run: ApplyEnginesAtInstall); and BigSurCenter while another Control Center Style is chosen, Destra while another Banner Style is (1.8.0). Each
// choice on its own: no engine installed leaves the engines' renames given back and still decides BigSurCenter and Destra.
static void ApplyEngineRenames(NSString *reason, NSString *status) {
    // (not while Mac Status Bar itself is switched off in iCleaner Pro: then the engines are the user's own -- RestoreForOff gave them back -- and the
    //  helper's start at the next boot renamed them again, so the user's other engines stayed off while Mac Status Bar was off)
    NSString *how = nil;
    if (MacStatusBarSwitchedOff(status, &how)) { GiveBackAll(@"Mac Status Bar is switched off"); ELog(@"%@: Mac Status Bar is switched off in %@ -- no engine kept from loading", reason, how); return; }
    char real[PATH_MAX], tweakdir[PATH_MAX];   // (DynamicLibraries must be the same folder as TweakInject; /var/jb itself is a symlink into /private/preboot)
    if (!realpath("/var/jb/Library/MobileSubstrate/DynamicLibraries", real) || !realpath(TWEAKDIR, tweakdir) || strcmp(real, tweakdir) != 0) {
        ELog(@"%@: unexpected tweak folder -- nothing done", reason); return;
    }
    BOOL windowing = YES, picked = NO;
    NSString *chosen = EngineToKeep(status, &windowing, &picked);
    NSDictionary *libs = EngineLibs(), *pkgs = EnginePackage();
    NSOrderedSet *before = LoadRecord();
    NSMutableOrderedSet *record = LoadRecord();
    // (what loads before the renames, from the libraries' files themselves: what SpringBoard is told changed -- not the record: a library of ours the
    //  user renamed back in iCleaner Pro and the helper renamed again is the same record and a different SpringBoard)
    BOOL (^loads)(NSString *) = ^BOOL(NSString *n) { return Exists([NSString stringWithFormat:@TWEAKDIR "/%@.dylib", n]); };
    NSMutableSet *loadedBefore = [NSMutableSet set];
    for (NSString *n in MSBDExAllLibs()) if (loads(n)) [loadedBefore addObject:n];
    BOOL (^moved)(NSArray *) = ^BOOL(NSArray *l) { for (NSString *n in l) if (loads(n) != [loadedBefore containsObject:n]) return YES; return NO; };
    if (!windowing) chosen = nil;   // (Enable Windowing off: no engine loads at all, every app opens full screen)
    if (windowing && (!chosen || !libs[chosen])) {   // (the engines' renames given back: nothing of them kept from loading)
        for (NSString *n in MSBDExLibs(@"windowEngine", nil)) EnableOurs(n, record, @"no engine installed");
        ELog(@"%@: no engine installed -- nothing kept from loading", reason);
    } else {
        if (!windowing) ELog(@"%@: %@ -- every installed engine is kept from loading", reason, OffWhy());
        else if (!picked) ELog(@"%@: no engine picked -- %@ is the default, as in SpringBoard", reason, chosen);
        if (chosen) for (NSString *n in libs[chosen]) EnableOurs(n, record, [NSString stringWithFormat:@"%@ is the chosen engine", chosen]);
        for (NSString *engine in libs) {
            if ([engine isEqualToString:chosen] || !MSBDPackageOnDisk(status, pkgs[engine])) continue;
            for (NSString *name in libs[engine])
                DisableOurs(name, pkgs[engine], record, [NSString stringWithFormat:@"%@; %@", chosen ? [chosen stringByAppendingString:@" is the chosen engine"] : OffWhy(), reason]);
        }
    }
    unsigned what = moved(MSBDExLibs(@"windowEngine", nil)) ? kChangedEngines : 0;
    // Control Center Style: BigSurCenter kept from loading unless it is the style (its package not installed: left as it is)
    NSString *bsc = nil;
    int style = ChosenCCStyle(status, &bsc);
    if (bsc && MSBDCCStyleLoadsBigSurCenter(style)) EnableOurs(@"BigSurCenter", record, @"BigSurCenter is the Control Center Style");
    else if (bsc) DisableOurs(@"BigSurCenter", bsc, record, [NSString stringWithFormat:@"the Control Center Style is %s; %@", MSBDCCStyleName(style), reason]);
    if (moved(@[@"BigSurCenter"])) what |= kChangedCCStyle;
    // Banner Style: Destra kept from loading unless it is the style (its package not installed: left as it is)
    NSString *destra = nil;
    int banners = ChosenBannerStyle(status, &destra);
    if (destra && MSBDBannerLoadsDestra(banners)) EnableOurs(@"MacOSNotifications", record, @"Destra is the Banner Style");
    else if (destra) DisableOurs(@"MacOSNotifications", destra, record, [NSString stringWithFormat:@"the Banner Style is %s; %@", MSBDBannerStyleName(banners), reason]);
    if (moved(@[@"MacOSNotifications"])) what |= kChangedBanners;
    SaveRecord(record);
    if (what || ![record isEqual:before]) TellSpringBoardChanged(what ?: kChangedEngines);
}

// ---- 3. Mac Status Bar switched off without uninstalling it (2026-09-24) ------------------------------------------------------------------------
// When Mac Status Bar is removed, its prerm gives the window engines back their user's own settings. Switched OFF in Choicy or iCleaner Pro instead,
// nothing of it would run any more, so Aerial/MilkyWay4/Zetsu would keep the values we hold them at and the other engines would stay denied.
// So this daemon WATCHES Choicy's settings file and TweakInject (kernel file events, plus a slow check as a backup): the moment Mac Status Bar is
// switched off, the engines get their user's own settings back (from Mac Status Bar's copies) and our recorded Choicy engine entries are undone
// (only ours, only where still as we left them), and a marker tells the still-running Mac Status Bar to stop holding anything -- so the user's one
// respring finishes everything. Switched on again, our engine choice is put back into Choicy (recorded) right away, and Mac Status Bar takes the
// engines over again when it starts. Slow fallback (a switch-off noticed only after a respring): 20-25 s after SpringBoard starts, Mac Status Bar
// not running (no heartbeat) AND the configuration saying it is off -> the same give-back, and the Dock's SpringBoard part offers a respring.
// Never on a guess: Safe Mode, a crash or anything else without an explicit switch-off in Choicy/iCleaner does nothing.
#define PREFSDIR "/var/jb/var/mobile/Library/Preferences"
#define OFFMARKER ESTATEDIR "/msb-off-restored"
static int SpringBoardPid(time_t *started) {
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || len == 0) return 0;
    struct kinfo_proc *procs = malloc(len);
    if (!procs) return 0;
    int pid = 0;
    if (sysctl(mib, 3, procs, &len, NULL, 0) == 0) {
        for (size_t i = 0; i < len / sizeof(struct kinfo_proc); i++) {
            if (strcmp(procs[i].kp_proc.p_comm, "SpringBoard") == 0) { pid = procs[i].kp_proc.p_pid; if (started) *started = procs[i].kp_proc.p_starttime.tv_sec; break; }
        }
    }
    free(procs);
    return pid;
}
static NSInteger ChoicyMode(NSDictionary *sb) {   // Choicy's allow/deny mode: 1 (allow list) or 2 (deny list); missing = 1; anything else = 0 (unknown)
    id m = sb[@"allowDenyMode"];
    if (!m) return 1;
    if (![m isKindOfClass:[NSNumber class]]) return 0;
    NSInteger v = [m integerValue];
    return (v == 1 || v == 2) ? v : 0;
}
static BOOL MacStatusBarSwitchedOff(NSString *status, NSString **how) {
    NSString *dylib = @TWEAKDIR "/MacStatusBar.dylib", *disabled = @TWEAKDIR "/MacStatusBar.disabled";
    if (!Exists(dylib) && IsRegular(disabled)) { *how = @"iCleaner Pro"; return YES; }
    if (!MSBDPackageOnDisk(status, @"com.opa334.choicy")) return NO;
    NSDictionary *c = MobilePlist(@PREFSDIR "/com.opa334.choicyprefs.plist");
    if ([c[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]] && [c[@"globalDeniedTweaks"] containsObject:@"MacStatusBar"] && MSBDChoicyGlobalCounts(c, kMSBDChoicySpringBoard)) { *how = @"Choicy (all processes)"; return YES; }
    NSDictionary *sb = [c[@"appSettings"] isKindOfClass:[NSDictionary class]] ? c[@"appSettings"][@"com.apple.springboard"] : nil;
    if ([sb isKindOfClass:[NSDictionary class]] && MSBDExChoicyBool(sb[@"customTweakConfigurationEnabled"])) {   // (ExclusiveChoice.h: a value that is no switch is off, never an exception)
        if (MSBDExChoicyBool(sb[@"tweakInjectionDisabled"])) return NO;   // (all tweaks off in SpringBoard: not a Mac Status Bar switch-off)
        NSInteger mode = ChoicyMode(sb);
        if (!mode) return NO;   // (an unknown mode: not a switch-off we can read, so nothing is done)
        NSArray *list = mode == 2 ? sb[@"deniedTweaks"] : sb[@"allowedTweaks"];
        BOOL listed = [list isKindOfClass:[NSArray class]] && [list containsObject:@"MacStatusBar"];
        if (mode == 2 ? listed : !listed) { *how = @"Choicy (SpringBoard)"; return YES; }
    }
    return NO;
}
// Hardening (release plan 3d-2): files in mobile-owned folders are written AS mobile (this thread's user and group switched to 501 for the write),
// never as root followed by a chown. The kernel then applies mobile's own permissions, so a link planted by mobile can gain it nothing.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"   // (per-thread credentials are exactly what is wanted here, for one write)
static BOOL AsMobile(BOOL (^work)(void)) {
    if (getuid() != 0) return work();   // (run by hand as a normal user: nothing to switch)
    if (pthread_setugid_np(501, 501) != 0) return NO;   // (no root write into mobile's folders, ever)
    BOOL ok = work();
    pthread_setugid_np(KAUTH_UID_NONE, KAUTH_GID_NONE);
    return ok;
}
#pragma clang diagnostic pop
// The reads of mobile's files whose contents are written back where mobile can read them (Choicy's settings and our records of our changes in
// them, the engines' saved settings, the old packages' preference files, Control Center's lists, the prewarm quit set): as mobile too, and only a
// plain file (audit L22). As root they followed a link planted by a hostile process running as mobile to a file only root may read, and the write
// that followed published it. Opened with O_NOFOLLOW (a link is refused, never followed) and O_NONBLOCK (a fifo can't hold the helper), then
// fstat: a regular file only, read from that descriptor; inside AsMobile, so the kernel applies mobile's permissions (a hard link to a root-only
// file can't be read either). nil for no file, a link or another kind of file, or one it can't read -- what each site does for "unreadable"
// already. The reads that only decide something go through it too (1.9.5.1: EngineToKeep's, MacStatusBarSwitchedOff's, DasdPartCurrent's,
// ChosenCCStyle's, ForgetCCAutoAddWhereShown's).
#define kMobileFileLimit (32 * 1024 * 1024)
static NSData *MobileFileDataTo(NSString *path, off_t most) {
    __block NSData *data = nil; __block int err = 0; __block BOOL odd = NO;
    AsMobile(^BOOL{
        int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) { err = errno; return NO; }
        struct stat st;
        if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size > most) { odd = YES; close(fd); return NO; }
        NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
        size_t have = 0;
        while (have < d.length) {
            ssize_t n = read(fd, (char *)d.mutableBytes + have, d.length - have);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0) break;
            have += (size_t)n;
        }
        close(fd);
        d.length = have;   // (the file got shorter while it was read: what was there)
        data = d;
        return YES;
    });
    if (odd || err == ELOOP) ELog(@"%@: not a plain file (%@) -- not read", path.lastPathComponent, err == ELOOP ? @"a link" : @"another kind of file, or too large");
    return data;
}
static NSData *MobileFileData(NSString *path) { return MobileFileDataTo(path, kMobileFileLimit); }
// (1.9.5.1: the address-space reading lies in root's folder now, AsidReading.h; the last one 1.8.9.7 to 1.9.5 left in the user's cache folder goes
//  at an install, as the user)
static void AsidOldAnswerGone(void) { AsMobile(^BOOL{ return unlink(MSBD_ASID_OLD_PATH) == 0; }); }
static NSDictionary *MobilePlist(NSString *path) {   // (as NSDictionary's dictionaryWithContentsOfFile: reads it: a property list whose top is a dictionary)
    NSData *d = MobileFileData(path);
    id p = d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:NULL] : nil;
    return [p isKindOfClass:[NSDictionary class]] ? p : nil;
}
// dasd's quit-set file (common/PrewarmQuitSet.h), started on the first update to a version that has it as cfprefsd's file of the set, where
// SpringBoard keeps one (the postinst: --quit-set-kept, then --quit-set-copy): a byte copy, read and written as mobile, a plain file only. The
// postinst's own cp ran as root, so a link planted at the set's file was followed and the file it named copied where mobile reads it (audit L22).
// 0 copied; 1 nothing to do (dasd's file is there already -- SpringBoard's own, or anything at its name, a link too, is left alone --, or there is
// no plain file of the set); 2 not written.
#define QUITSETPREFS PREFSDIR "/com.besiktasliseba.macstatusbar.prewarm.plist"
static BOOL PrewarmAppsOffForMobile(void) {
    CFStringRef dom = CFSTR("com.besiktasliseba.macstatusbar");
    CFPreferencesSynchronize(dom, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("prewarmApps"), dom, CFSTR("mobile"), kCFPreferencesAnyHost);
    int stored = MSBDPrewarmAppsStored(v);
    if (v) CFRelease(v);
    if (stored < 0) {
        NSDictionary *msb = MobilePlist(@PREFSDIR "/com.besiktasliseba.macstatusbar.plist");
        id pv = msb[@"prewarmApps"];
        if (pv) stored = MSBDPrewarmAppsStored((__bridge CFTypeRef)pv);
    }
    return !MSBDPrewarmAppsOn(stored, MSBDPrewarmRAM());
}
static NSData *EnrichQuitSetDataForDasd(NSData *raw) {
    notify_post("com.besiktasliseba.macstatusbar.prewarm.republish");
    if (!PrewarmAppsOffForMobile()) return raw;
    NSMutableArray<NSString *> *apps = [NSMutableArray array];
    if (raw.length) {
        id plist = [NSPropertyListSerialization propertyListWithData:raw options:NSPropertyListImmutable format:NULL error:NULL];
        id list = [plist isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)plist)[@"quitSet"] : nil;
        if ([list isKindOfClass:[NSArray class]]) {
            for (id b in (NSArray *)list) if ([b isKindOfClass:[NSString class]] && [(NSString *)b length]) [apps addObject:b];
        }
    }
    return MSBDPrewarmQuitSetPlist(apps, YES);
}
static int CopyQuitSetForDasd(void) {
    if (Exists(@kMSBDPrewarmQuitSetFile)) return 1;
    NSData *d = MobileFileData(@QUITSETPREFS);
#ifdef MSBD_PREWARM_DEFAULT_H
    d = EnrichQuitSetDataForDasd(d);
#endif
    if (!d) return 1;
    return AsMobile(^BOOL{ return [d writeToFile:@kMSBDPrewarmQuitSetFile atomically:YES] && chmod(kMSBDPrewarmQuitSetFile, 0644) == 0; }) ? 0 : 2;
}
static BOOL SetMobilePrefs(NSString *domain, NSDictionary *user) {   // the domain exactly as `user`, through cfprefsd (as mobile) and on disk; NO: not written (a full disk)
    CFStringRef d = (__bridge CFStringRef)domain;
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFArrayRef keys = CFPreferencesCopyKeyList(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    for (NSString *k in (__bridge NSArray *)keys) if (!user[k]) CFPreferencesSetValue((__bridge CFStringRef)k, NULL, d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (keys) CFRelease(keys);
    for (NSString *k in user) CFPreferencesSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)user[k], d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    NSString *path = [NSString stringWithFormat:@PREFSDIR "/%@.plist", domain];
    return AsMobile(^BOOL{ return [user writeToFile:path atomically:YES]; });
}
// 1: given back; 0: there is no copy to give; -1: there is one and it could not be written back. The copies are the only place that has the user's own settings: they go
// only when all of them stand where they belong (681; as in SpringBoard, 647). On a full disk they went all the same; now they wait for the next time.
static int GiveBackDomain(NSString *dir, NSString *domain, NSString *notifyName) {
    NSString *backup = [dir stringByAppendingPathComponent:[domain stringByAppendingPathExtension:@"plist"]];
    if (!IsRegular(backup)) return 0;
    NSDictionary *user = MobilePlist(backup);
    if (!user) { ELog(@"MSB off: the copy of %@ is unreadable -- left as it is", domain); return 0; }
    if (!SetMobilePrefs(domain, user)) { ELog(@"MSB off: %@ could not be written (a full disk?): the copy stays", domain); return -1; }
    if (notifyName) notify_post(notifyName.UTF8String);
    if (![domain isEqualToString:@"jp.uzra.aerial"]) AsMobile(^BOOL{ return unlink(backup.fileSystemRepresentation) == 0; });   // (each copy goes once it stands: kept beside one that could not be written, it came back over what was chosen since, 705. Aerial's goes with its lists)
    ELog(@"MSB off: %@ is the user's own again (%lu keys)", domain, (unsigned long)user.count);
    return 1;
}
static BOOL CopyAsMobile(NSString *from, NSString *to) {
    NSData *d = MobileFileData(from);
    return !d || AsMobile(^BOOL{ return [d writeToFile:to atomically:YES]; });   // (an unreadable one is not waited for)
}
static void GiveBackEngineSettings(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *a = @PREFSDIR "/MacStatusBar-AerialUserSettings";   // Aerial 5.0: its settings and its two per-app lists
    if (GiveBackDomain(a, @"jp.uzra.aerial", @"jp.uzra.aerial/ReloadPrefs") > 0) {
        BOOL all = YES;
        for (NSString *f in @[@"FlexResizeBlacklist.plist", @"KeyboardAvoidanceWhitelist.plist"]) {
            NSString *saved = [a stringByAppendingPathComponent:f], *live = [@"/var/jb/var/mobile/Library/Aerial" stringByAppendingPathComponent:f];
            if (IsRegular(saved)) all &= CopyAsMobile(saved, live); else if (IsRegular(live)) AsMobile(^BOOL{ return unlink(live.fileSystemRepresentation) == 0; });
        }
        if (all) AsMobile(^BOOL{ return [fm removeItemAtPath:a error:nil]; });
    }
    NSString *m = @PREFSDIR "/MacStatusBar-MilkyWayUserSettings";
    if (GiveBackDomain(m, @"jp.akusio.milkyway4.scalemode", nil) > 0) AsMobile(^BOOL{ return [fm removeItemAtPath:m error:nil]; });
    NSString *z = @PREFSDIR "/MacStatusBar-ZetsuUserSettings";
    int z1 = GiveBackDomain(z, @"jp.dcsyhi.zetsu", @"jp.dcsyhi.zetsuprefs/prefsupdated"), z2 = GiveBackDomain(z, @"jp.dcsyhi.zetsuothers", @"jp.dcsyhi.zetsuprefs/prefsupdated");
    if (z1 + z2 > 0 && z1 >= 0 && z2 >= 0) AsMobile(^BOOL{ return [fm removeItemAtPath:z error:nil]; });
}
// Choicy: our own changes only. Mac Status Bar's Settings records every change it makes to Choicy's lists (MacStatusBar-ChoicyChanges.plist:
// list -> entry -> "added"/"removed", the net effect). Each is undone only if the entry is still as we left it; nothing else in Choicy is touched
// (entries the user added, removed or changed later stay as they are). No record = Choicy is left alone.
#define CHOICYPREFS PREFSDIR "/com.opa334.choicyprefs.plist"
#define CHOICYRECORD PREFSDIR "/MacStatusBar-ChoicyChanges.plist"
// (the lists a record names and the give-back itself: common/ExclusiveChoice.h, the table's libraries only -- the window engines, BigSurCenter,
//  Destra's: 1.8.0, so a switch-off or the removal never leaves BigSurCenter kept out of SpringBoard by us)
static NSArray *UndoOurChoicyChanges(NSMutableDictionary *prefs, NSDictionary *record) { return MSBDExChoicyUndo(prefs, record); }   // (what was undone, and what was left as the user has it)
static void GiveBackChoicyEngines(void) {
    NSDictionary *record = MobilePlist(@CHOICYRECORD);
    if (!record) { ELog(@"MSB off: no record of our Choicy changes -- Choicy left as it is"); return; }
    NSMutableDictionary *cur = [MobilePlist(@CHOICYPREFS) mutableCopy];
    if (!cur) { ELog(@"MSB off: Choicy's settings unreadable -- left as they are"); return; }
    NSDictionary *before = [cur copy];
    NSArray *log = UndoOurChoicyChanges(cur, record);
    ELog(@"MSB off: Choicy: %@", log.count ? [log componentsJoinedByString:@"; "] : @"nothing recorded");
    if (![cur isEqualToDictionary:before]) {
        if (!AsMobile(^BOOL{ return [cur writeToFile:@CHOICYPREFS atomically:YES]; })) { ELog(@"MSB off: Choicy's settings could not be written (a full disk?): the record stays"); return; }
        notify_post("com.opa334.choicyprefs/ReloadPrefs");
    }
    AsMobile(^BOOL{ return unlink(CHOICYRECORD) == 0; });   // (Mac Status Bar makes a new record when it is on again and an engine is applied)
}
// Our Choicy entries for some libraries only given back, the rest of the record kept for what goes on managing it (ExclusiveChoice.h
// MSBDExChoicyUndoOnly): a downgrade to a version before 1.8.0 (BigSurCenter's and Destra's, GiveBackStylesForDowngrade), safe mode and an untested
// iPadOS (every library of the table, ApplyEngines). The record is written back, never deleted: without one, Settings makes a new one from its copy
// of Choicy's settings from before our first change (MSBRootListController.m MSBLoadChoicyRecord).
static void GiveBackChoicyEntriesOf(NSArray<NSString *> *libs, NSString *why) {
    NSMutableDictionary *record = [MobilePlist(@CHOICYRECORD) mutableCopy];
    if (!record) return;   // (no record: nothing of ours in Choicy)
    NSMutableDictionary *cur = [MobilePlist(@CHOICYPREFS) mutableCopy];
    if (!cur) { ELog(@"%@: Choicy's settings unreadable -- left as they are", why); return; }
    NSDictionary *before = [cur copy], *recordBefore = [record copy];
    NSArray *log = MSBDExChoicyUndoOnly(cur, record, libs);
    if ([record isEqualToDictionary:recordBefore]) return;   // (no entry of ours for them)
    ELog(@"%@: Choicy: %@", why, [log componentsJoinedByString:@"; "]);
    if (![cur isEqualToDictionary:before]) {   // (as GiveBackChoicyEngines: the record goes only when Choicy's list stands. Emptied on a full disk, nobody knew any more that the entries were ours, 705)
        if (!AsMobile(^BOOL{ return [cur writeToFile:@CHOICYPREFS atomically:YES]; })) { ELog(@"%@: Choicy's settings could not be written (a full disk?): the record stays", why); return; }
        notify_post("com.opa334.choicyprefs/ReloadPrefs");
    }
    AsMobile(^BOOL{ return [record writeToFile:@CHOICYRECORD atomically:YES]; });
}
// A downgrade to a version before 1.8.0 (the prerm, --giveback-styles <version>): what this version keeps out of SpringBoard for Control Center
// Style and Banner Style -- BigSurCenter and Destra -- given back from our records, our Choicy entries for them and their iCleaner Pro renames; the
// window engines' stay in the records for the older version, which manages them the same way. That version knows only the engines: it never took
// those two entries out, deleted the Choicy record at its removal and dropped the two from its rename record at its next save, so BigSurCenter and
// Destra stayed off for good, and a later 1.8.0 took their .disabled for the user's own switch-off (code review 1.8.0, 1). A downgrade that fails
// after this gets them kept out again: the postinst's abort-upgrade applies the choices again.
static void GiveBackStylesForDowngrade(const char *to) {
    NSString *why = [NSString stringWithFormat:@"downgrade to %s", to && *to ? to : "an older version"];
    NSMutableArray *libs = [NSMutableArray arrayWithArray:MSBDExLibs(@"controlCenterStyle", nil)];
    [libs addObjectsFromArray:MSBDExLibs(@"bannerStyle", nil)];
    if (MSBDPackageOnDisk(DpkgStatus(), @"com.opa334.choicy")) GiveBackChoicyEntriesOf(libs, why);
    NSMutableOrderedSet *record = LoadRecord();
    for (NSString *n in libs) EnableOurs(n, record, why);
    SaveRecord(record);
    ELog(@"%@: BigSurCenter and Destra given back where we kept them out; the engines' entries left for that version", why);
}
#if DEBUG   // (a test tool: never in a release build)
static void DryRunChoicy(const char *recordPath, const char *inPath, const char *outPath) {   // --dry-run-choicy <record> <choicy in> <out>: no real writes
    NSDictionary *record = [NSDictionary dictionaryWithContentsOfFile:@(recordPath)];
    NSMutableDictionary *cur = [[NSDictionary dictionaryWithContentsOfFile:@(inPath)] mutableCopy];
    if (!record || !cur) { printf("dry run: record %s, choicy %s\n", record ? "ok" : "MISSING", cur ? "ok" : "MISSING"); return; }
    NSArray *log = UndoOurChoicyChanges(cur, record);
    for (NSString *l in log) printf("dry run: %s\n", l.UTF8String);
    [cur writeToFile:@(outPath) atomically:YES];
}
// Switched on again: our engine choice is put back into Choicy right away (the same change Mac Status Bar's Settings makes when an engine is picked,
// recorded the same way), so the user's one respring comes up with only the chosen engine loaded.
#endif
// The choices put into Choicy (at every SpringBoard start, after an install, at a switch-on; Settings makes the same change at a pick, as mobile):
// the window engine (only the chosen one loads; none with windowing off or Stage Manager as the engine), Control Center Style (BigSurCenter only
// with its own style) and Banner Style (Destra only with its own, 1.8.0) -- one change through the table (common/ExclusiveChoice.h), recorded.
// Each choice on its own: no engine installed leaves the engines' entries as they are and still decides BigSurCenter and Destra.
static void ChoicyApplyChoices(NSString *why) {
    BOOL windowing = YES, picked = NO;
    NSString *status = DpkgStatus();
    NSString *chosen = EngineToKeep(status, &windowing, &picked);
    NSDictionary *libs = EngineLibs();
    if (!windowing) chosen = nil;   // (Enable Windowing off: every installed engine is denied, so every app opens full screen)
    BOOL engines = !(windowing && (!chosen || !libs[chosen]));
    if (!engines) ELog(@"MSB on (%@): no engine installed -- Choicy's engine entries left as they are", why);
    else if (!windowing) ELog(@"MSB on (%@): %@ -- every installed engine kept from loading", why, OffWhy());
    else if (!picked) ELog(@"MSB on (%@): no engine picked -- %@ is the default, as in SpringBoard", why, chosen);
    NSString *bsc = nil, *destra = nil;
    int style = ChosenCCStyle(status, &bsc), banners = ChosenBannerStyle(status, &destra);
    NSMutableDictionary *prefs = [MobilePlist(@CHOICYPREFS) mutableCopy];
    // (no settings file yet -- Choicy installed but never configured: it starts with our list, as Settings' engine pick and the line switches
    //  already did. Only a file that is there but can't be read is left alone. With none, nothing was kept from loading: KT installed Zetsu and
    //  Aerial with Stage Manager as the engine and both loaded next to it, 24 Oct, "Choicy's settings unreadable -- left as they are")
    if (!prefs) {
        if (access(CHOICYPREFS, F_OK) == 0) { ELog(@"MSB on (%@): Choicy's settings unreadable -- left as they are", why); return; }
        prefs = [NSMutableDictionary dictionaryWithObject:@1 forKey:@"preferenceVersion"];
        ELog(@"MSB on (%@): Choicy has no settings file yet -- it starts with our list", why);
    }
    NSMutableDictionary *record = [MobilePlist(@CHOICYRECORD) mutableCopy] ?: [NSMutableDictionary dictionary];
    NSArray *engineLibs = MSBDExLibs(@"windowEngine", nil);
    // (what loads before the change, from Choicy's lists themselves -- ExclusiveChoice.h MSBDExChoicyEntriesOf: what SpringBoard is told changed)
    NSDictionary *prefsBefore = (__bridge_transfer NSDictionary *)CFPropertyListCreateDeepCopy(NULL, (__bridge CFDictionaryRef)prefs, kCFPropertyListImmutable);
    // only engines that are really installed are kept from loading (iPad 2: MilkyWay4 is not installed there, but its entries were added); an entry we
    // added earlier for an engine that is not installed is taken out again (our own record says so). The same for BigSurCenter and Destra.
    NSDictionary *pkgs = EnginePackage();
    NSMutableArray *keep = [NSMutableArray array], *deny = [NSMutableArray array], *notInstalled = [NSMutableArray array];
    if (engines) {
        if (chosen) [keep addObjectsFromArray:libs[chosen]];
        for (NSString *e in libs) if (![e isEqualToString:chosen]) [MSBDPackageOnDisk(status, pkgs[e]) ? deny : notInstalled addObjectsFromArray:libs[e]];
    }
    if (!bsc) [notInstalled addObject:@"BigSurCenter"];
    else [MSBDCCStyleLoadsBigSurCenter(style) ? keep : deny addObject:@"BigSurCenter"];
    if (!destra) [notInstalled addObject:@"MacOSNotifications"];
    else [MSBDBannerLoadsDestra(banners) ? keep : deny addObject:@"MacOSNotifications"];
    NSMutableArray *log = [NSMutableArray array];
    BOOL changed = MSBDExChoicyApply(prefs, record, keep, deny, notInstalled, log);
    for (NSString *l in log) ELog(@"MSB on (%@): %@", why, l);
    AsMobile(^BOOL{ return [record writeToFile:@CHOICYRECORD atomically:YES]; });
    NSString *what = [NSString stringWithFormat:@"%@%@%@", engines ? (chosen ? [@"only " stringByAppendingString:chosen] : @"no engine") : @"the engines as they are",
                      bsc ? (MSBDCCStyleLoadsBigSurCenter(style) ? @", BigSurCenter" : [NSString stringWithFormat:@", not BigSurCenter (Control Center Style %s)", MSBDCCStyleName(style)]) : @"",
                      destra ? (MSBDBannerLoadsDestra(banners) ? @", Destra" : [NSString stringWithFormat:@", not Destra (Banner Style %s)", MSBDBannerStyleName(banners)]) : @""];
    if (!changed) { ELog(@"MSB on (%@): Choicy already loads %@", why, what); return; }
    AsMobile(^BOOL{ return [prefs writeToFile:@CHOICYPREFS atomically:YES]; });
    notify_post("com.opa334.choicyprefs/ReloadPrefs");
    BOOL (^moved)(NSArray *) = ^BOOL(NSArray *l) { return ![MSBDExChoicyEntriesOf(prefs, l) isEqualToString:MSBDExChoicyEntriesOf(prefsBefore, l)]; };
    unsigned told = moved(engineLibs) ? kChangedEngines : 0;
    if (bsc && moved(@[@"BigSurCenter"])) told |= kChangedCCStyle;
    if (destra && moved(@[@"MacOSNotifications"])) told |= kChangedBanners;
    TellSpringBoardChanged(told ?: kChangedEngines);
    ELog(@"MSB on (%@): Choicy set to load %@ (recorded)", why, what);
}
// The fallback's alert (a system alert from this daemon is not shown on iOS 15): the Dock's SpringBoard part (common/OffAlert.h, MacDock line) shows it,
// with the reason in the file below.
static void OfferRespring(NSString *how) {
    NSString *msg = [NSString stringWithFormat:kMSBDOffAlertFormat, how];
    if ([msg writeToFile:@ESTATEDIR "/msb-off-alert" atomically:YES encoding:NSUTF8StringEncoding error:nil]) chmod(ESTATEDIR "/msb-off-alert", 0644);
    notify_post("com.besiktasliseba.msb.offrestored");
    ELog(@"MSB off: asked SpringBoard to offer a respring");
}
// Stage Manager (StatusBar.x, DMStageManagerWatch) is held off while our engine runs, the user's wish kept in stageManagerUserOn. Removed or switched
// off: that wish comes back now, as mobile, in Apple's key (with TrollPad installed, in the TP-prefixed key it moves Apple's key to), and our note goes.
// A running SpringBoard does the same itself when it sees the off marker; the respring that follows reads it.
static void GiveBackStageManager(NSString *why) {
    CFStringRef ours = CFSTR("com.besiktasliseba.macstatusbar"), sb = CFSTR("com.apple.springboard");
    CFPreferencesSynchronize(ours, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL trollPad = MSBDStageManagerTrollPad();   // (there, and let into SpringBoard)
    // (on only because Stage Manager was OUR engine: given back OFF -- logic test F5; this could only ever write "on")
    CFPropertyListRef mine = CFPreferencesCopyValue(CFSTR("stageManagerOnForEngine"), ours, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (mine) {
        CFRelease(mine);
        CFPreferencesSetValue(trollPad ? CFSTR("TPSBChamoisWindowingEnabled") : CFSTR("SBChamoisWindowingEnabled"), kCFBooleanFalse, sb, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPreferencesSynchronize(sb, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("stageManagerOnForEngine"), NULL, ours, CFSTR("mobile"), kCFPreferencesAnyHost);
        // (switched off by US, not by the user: a done consent goes back to yes, so switched on again, or a reinstall, with Stage Manager still the
        //  engine switches it on again with no question -- as StatusBar.x does when it switches it off itself; logic test B2)
        CFPropertyListRef c = CFPreferencesCopyValue(CFSTR("smConsentOn"), ours, CFSTR("mobile"), kCFPreferencesAnyHost);
        BOOL done = DMSMConsentFrom((__bridge id)c) == DMSMConsentDone;
        if (c) CFRelease(c);
        if (done) CFPreferencesSetValue(CFSTR("smConsentOn"), (__bridge CFNumberRef)@(DMSMConsentYes), ours, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPreferencesSynchronize(ours, CFSTR("mobile"), kCFPreferencesAnyHost);
        ELog(@"%@: Stage Manager was on only as the window engine -- switched back off%@%@", why, trollPad ? @" (TrollPad's key)" : @"", done ? @"; its consent back to yes" : @"");
    }
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("stageManagerUserOn"), ours, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (!v) return;
    CFRelease(v);
    CFPreferencesSetValue(trollPad ? CFSTR("TPSBChamoisWindowingEnabled") : CFSTR("SBChamoisWindowingEnabled"), kCFBooleanTrue, sb, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(sb, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("stageManagerUserOn"), NULL, ours, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(ours, CFSTR("mobile"), kCFPreferencesAnyHost);
    ELog(@"%@: Stage Manager is back on, as the user had it%@", why, trollPad ? @" (TrollPad's key)" : @"");
}
// Pointer Animations (Accessibility > Pointer Control), turned off by the Mac pointer (StatusBar.x DMPointerAnimSync): given back when we are switched
// off or removed -- here too, not only by the running SpringBoard, which may not run our code then (switched off before a respring that already
// happened; logic test B1). The same rule (common/PointerAnim.h): only while it is still off as we left it. Done AS mobile in a child of this
// helper (--ptranim-giveback): Apple's own setter, as Settings' switch and SpringBoard call it, writes mobile's value and tells every process.
static void GiveBackPointerAnimations(NSString *why) {
    char *const argv[] = { gSelfPath, "--ptranim-giveback", NULL };
    pid_t pid;
    if (posix_spawn(&pid, gSelfPath, NULL, NULL, argv, environ) != 0) { ELog(@"%@: Pointer Animations -- the give-back could not start", why); return; }
    int status = 0; pid_t done = 0;
    for (int i = 0; i < 100 && (done = waitpid(pid, &status, WNOHANG)) == 0; i++) usleep(50000);   // (at most 5 s: a package removal never hangs on it)
    if (done == 0) { kill(pid, SIGKILL); waitpid(pid, &status, 0); ELog(@"%@: Pointer Animations -- the give-back did not finish, stopped", why); return; }
    int r = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    if (r == 0) return;   // (nothing of ours to give back: the usual case)
    ELog(@"%@: Pointer Animations %@", why, r == 10 ? @"given back on (the user's value)" : r == 11 ? @"left as the user has them now (our record cleared)"
         : r == 12 ? @"-- Apple's setter did not take from here: still off, our record kept for the next give-back"
         : r == 2 ? @"-- the setting is not there on this iPadOS" : [NSString stringWithFormat:@"-- the give-back failed (%d)", r]);
}
// (the child: exit 0 nothing to do, 10 given back on, 11 record cleared only, 12 the setter did not take -- record kept, 2 not there, 3 not as mobile)
static int PointerAnimationsGiveBackAsMobile(void) {
    for (int fd = getdtablesize() - 1; fd > 2; fd--) close(fd);   // (nothing the daemon or dpkg had open stays open in here -- re-check N5)
    if (getuid() == 0) {   // (to mobile for good: its group list, its group, then its user -- this process only ever runs as mobile from here)
        gid_t g = 501;
        if (setgroups(1, &g) != 0 || setgid(501) != 0 || setuid(501) != 0) return 3;
    }
    if (getuid() != 501 || geteuid() != 501 || getgid() != 501 || getegid() != 501) return 3;
    setenv("HOME", "/var/mobile", 1); setenv("CFFIXED_USER_HOME", "/var/mobile", 1);
    CFStringRef ours = CFSTR("com.besiktasliseba.macstatusbar");
    CFPreferencesAppSynchronize(ours);
    CFPropertyListRef a = CFPreferencesCopyAppValue(CFSTR("axPointerAnimApplied"), ours), sv = CFPreferencesCopyAppValue(CFSTR("axPointerAnimSaved"), ours);
    bool applied = a && CFGetTypeID(a) == CFBooleanGetTypeID() && CFBooleanGetValue(a), savedPresent = sv != NULL;
    bool saved = sv && CFGetTypeID(sv) == CFBooleanGetTypeID() && CFBooleanGetValue(sv);
    if (a) CFRelease(a);
    if (sv) CFRelease(sv);
    if (!applied) return 0;
    void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
    Boolean (*get)(void) = ax ? (Boolean (*)(void))dlsym(ax, "_AXSPointerAllowAppCustomizationEnabled") : NULL;
    void (*set)(Boolean) = ax ? (void (*)(Boolean))dlsym(ax, "_AXSPointerAllowAppCustomizationSetEnabled") : NULL;
    if (!get || !set) return 2;
    DMPtrAnimStep st = DMPtrAnimDecide(false, applied, savedPresent, saved, get());
    if (st.set == 2) {
        set(true);
        if (!get()) return 12;   // (read back: still off -- the setter did nothing from here: the record stays, so the user's value is not lost; N4)
    }
    CFPreferencesSetAppValue(CFSTR("axPointerAnimApplied"), NULL, ours);
    CFPreferencesSetAppValue(CFSTR("axPointerAnimSaved"), NULL, ours);
    CFPreferencesSetAppValue(CFSTR("axPointerAnimUserOn"), NULL, ours);   // (1.7.0: the user's own "on" of that period, DMPtrAnimAfterLook)
    CFPreferencesAppSynchronize(ours);
    return st.set == 2 ? 10 : 11;
}
static int OptPerfGiveBackAsMobile(void) {
    for (int fd = getdtablesize() - 1; fd > 2; fd--) close(fd);
    if (getuid() == 0) {
        gid_t g = 501;
        if (setgroups(1, &g) != 0 || setgid(501) != 0 || setuid(501) != 0) return 3;
    }
    if (getuid() != 501 || geteuid() != 501 || getgid() != 501 || getegid() != 501) return 3;
    setenv("HOME", "/var/mobile", 1); setenv("CFFIXED_USER_HOME", "/var/mobile", 1);
    NSDictionary *raw = [NSDictionary dictionaryWithContentsOfFile:@MSBD_OPTPERF_STATE_PATH];
    if (!MSBDOptPerfHasOwnedChanges(raw)) { unlink(MSBD_OPTPERF_STATE_PATH); return 0; }
    void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
    unsigned char (*getRT)(void) = ax ? (unsigned char (*)(void))dlsym(ax, "_AXSEnhanceBackgroundContrastEnabled") : NULL;
    if (!getRT && ax) getRT = (unsigned char (*)(void))dlsym(ax, "_AXSReduceTransparencyEnabled");
    void (*setRT)(unsigned char) = ax ? (void (*)(unsigned char))dlsym(ax, "_AXSSetEnhanceBackgroundContrastEnabled") : NULL;
    if (!setRT && ax) setRT = (void (*)(unsigned char))dlsym(ax, "_AXSSetReduceTransparencyEnabled");
    unsigned char (*getRM)(void) = ax ? (unsigned char (*)(void))dlsym(ax, "_AXSReduceMotionEnabled") : NULL;
    void (*setRM)(unsigned char) = ax ? (void (*)(unsigned char))dlsym(ax, "_AXSSetReduceMotionEnabled") : NULL;
    NSMutableDictionary *state = [raw mutableCopy];
    NSMutableDictionary<NSString *, NSNumber *> *live = [NSMutableDictionary dictionary];
    if (getRT) live[@"reduceTransparency"] = @(getRT() != 0);
    if (getRM) live[@"reduceMotion"] = @(getRM() != 0);
    NSDictionary<NSString *, NSNumber *> *restores = MSBDOptPerfTakeRestores(state, live);
    if (restores[@"reduceTransparency"] != nil && setRT) setRT(restores[@"reduceTransparency"].boolValue ? 1 : 0);
    if (restores[@"reduceMotion"] != nil && setRM) setRM(restores[@"reduceMotion"].boolValue ? 1 : 0);
    unlink(MSBD_OPTPERF_STATE_PATH);
    return restores.count ? 10 : 11;
}
static void GiveBackOptPerf(NSString *why) {
    char *const argv[] = { gSelfPath, "--optperf-giveback", NULL };
    pid_t pid;
    if (posix_spawn(&pid, gSelfPath, NULL, NULL, argv, environ) != 0) return;
    int status = 0; pid_t done = 0;
    for (int i = 0; i < 100 && (done = waitpid(pid, &status, WNOHANG)) == 0; i++) usleep(50000);
    if (done == 0) { kill(pid, SIGKILL); waitpid(pid, &status, 0); return; }
    int r = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    if (r == 10) ELog(@"%@: Optimize Performance system settings restored", why);
}
// The prewarm quit set's domain (SpringBoard's own record of it, StatusBar.x MSB_PREWARM_DOMAIN) and the debug builds' prewarm diagnostics (dasd,
// prewarmblock/PrewarmBlock.x) live in cfprefsd: a removal empties them THROUGH it, as mobile, as SpringBoard and dasd use them (1.7.8). The postrm's
// rm of their files alone left cfprefsd's cached copy, which a reinstall read back as if the files had never gone (1.7.7 fix round); emptied first,
// a domain leaves at most an empty file (iPadOS's cfprefsd writes one: M1 15.6.1), which the postrm's rm then takes away with nothing cached behind
// it. Done in a child of this helper (--forget-prewarm-prefs), mobile from its first line, like the Pointer Animations give-back: the very user and
// path the domains are used through, never root's view of mobile's.
static const char *const kPrewarmPrefDomains[] = { "com.besiktasliseba.macstatusbar.prewarm", "com.besiktasliseba.macstatusbar.prewarm.diag" };
static void ForgetPrewarmPrefs(NSString *why) {
    char *const argv[] = { gSelfPath, "--forget-prewarm-prefs", NULL };
    pid_t pid;
    if (posix_spawn(&pid, gSelfPath, NULL, NULL, argv, environ) != 0) { ELog(@"%@: the prewarm settings -- the child could not start (the postrm removes their files)", why); return; }
    int status = 0; pid_t done = 0;
    for (int i = 0; i < 100 && (done = waitpid(pid, &status, WNOHANG)) == 0; i++) usleep(50000);   // (at most 5 s: a package removal never hangs on it)
    if (done == 0) { kill(pid, SIGKILL); waitpid(pid, &status, 0); ELog(@"%@: the prewarm settings -- the child did not finish, stopped", why); return; }
    int r = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    ELog(@"%@: the prewarm settings %@", why, r == 0 ? @"were empty already" : r == 10 ? @"emptied through cfprefsd (as mobile)"
         : r == 11 ? @"-- cfprefsd still lists keys after the removal" : r == 3 ? @"-- the child could not become mobile" : [NSString stringWithFormat:@"-- failed (%d)", r]);
}
// (the child: exit 0 nothing there, 10 emptied, 11 keys left after it, 3 not as mobile. Debug builds: a scratch domain named after the option
//  is emptied instead -- a device test that leaves the real quit set alone)
static int ForgetPrewarmPrefsAsMobile(const char *testDomain) {
    for (int fd = getdtablesize() - 1; fd > 2; fd--) close(fd);   // (nothing the daemon or dpkg had open stays open in here)
    if (getuid() == 0) {   // (to mobile for good: its group list, its group, then its user -- before any preference is touched)
        gid_t g = 501;
        if (setgroups(1, &g) != 0 || setgid(501) != 0 || setuid(501) != 0) return 3;
    }
    if (getuid() != 501 || geteuid() != 501 || getgid() != 501 || getegid() != 501) return 3;
    setenv("HOME", "/var/mobile", 1); setenv("CFFIXED_USER_HOME", "/var/mobile", 1);
    int removed = 0, left = 0;
    size_t n = sizeof(kPrewarmPrefDomains) / sizeof(kPrewarmPrefDomains[0]);
#if DEBUG
    if (testDomain && strncmp(testDomain, "com.besiktasliseba.msbdtest.", 28) == 0) n = 1; else testDomain = NULL;
#else
    testDomain = NULL;
#endif
    for (size_t i = 0; i < n; i++) {
        CFStringRef d = CFStringCreateWithCString(NULL, testDomain ?: kPrewarmPrefDomains[i], kCFStringEncodingUTF8);
        int l = 0;
        removed += MSBDForgetPrefsDomain(d, &l);   // (common/PrefsForget.h)
        left += l;
        CFRelease(d);
    }
    return left ? 11 : removed ? 10 : 0;
}
static void ChargeJobKick(NSString *why);
static void RestoreForOff(NSString *how, NSString *why) {
    uint64_t began = MSBDEnginesNow();
    NSString *status = DpkgStatus();
    ELog(@"MSB off (%@): switched off in %@ -- giving the engines back now, so the next respring comes up without Mac Status Bar's changes", why, how);
    // the marker FIRST, before every give-back below (as Uninstall): Mac Status Bar, still running until the respring, sees it and stops holding the
    // engines' settings, Stage Manager and Pointer Animations -- never switches one back on while the give-backs run (1.5.1 re-check N1)
    mkdir(ESTATEDIR, 0755);
    { FILE *m = fopen(OFFMARKER, "w"); if (m) { fputs(how.UTF8String, m); fclose(m); } chmod(OFFMARKER, 0644); }
    notify_post(MS_AUTOLOCK_CHECK);   // (a stored 2 hours: lowered to 1 hour by the SpringBoard still running our code, given back when switched on -- 1.7.3)
    notify_post(MSBD_GATE_STATE);
    GiveBackEngineSettings();
    if (MSBDPackageOnDisk(status, @"com.opa334.choicy")) GiveBackChoicyEngines();
    GiveBackAll(@"Mac Status Bar is switched off");
    GiveBackStageManager(@"MSB off");
    GiveBackPointerAnimations(@"MSB off");
    MSBDEnginesSayDone(began);   // (Settings' Respring Now waits for it: EnginesApply.h)
}
static void PrepareForOn(NSString *why) {
    uint64_t began = MSBDEnginesNow();
    NSString *status = DpkgStatus();
    unlink(OFFMARKER);
    unlink(ESTATEDIR "/msb-off-alert");   // (plan 3d-7: switched on again, so no "Mac Status Bar Is Off" alert may be shown any more)
    notify_post(MS_AUTOLOCK_CHECK);   // (2 hours lowered at the switch-off: given back by the SpringBoard that keeps it)
    notify_post(MSBD_GATE_STATE);
    if (!TweakMeantToRun()) { ELog(@"%@: MacStatusBar&Dock is off (untested iPadOS or safe mode) -- no engine choice applied", why); return; }
    if (MSBDPackageOnDisk(status, @"com.opa334.choicy")) ChoicyApplyChoices(why);
    else ApplyEngines(why);   // (iCleaner Pro setups: the other engines renamed again)
    MSBDEnginesSayDone(began);
    ChargeJobKick(@"switched on again");
}
// The slow fallback (a switch-off the watcher missed, e.g. a respring before Choicy's change reached the disk): 95 s after SpringBoard starts, if Mac
// Status Bar is not running and the configuration says it is off, the engines are given back and SpringBoard offers a respring.
static void CheckMacStatusBarOff(NSString *reason) {
    if (DpkgBusy()) return;
    NSString *status = DpkgStatus();
    if (!MSBDPackageInstalled(status, @"com.besiktasliseba.macstatusbaranddock")) return;
    time_t started = 0; int sbpid = SpringBoardPid(&started);
    if (!sbpid || time(NULL) - started < 20) return;   // SpringBoard (re)starting: too early to tell (the configuration check below is what decides)
    if (Exists(@"/var/mobile/.eksafemode")) return;   // Safe Mode: no tweak runs, that says nothing about Mac Status Bar
    int token = 0; uint64_t alive = 0;
    if (notify_register_check("com.besiktasliseba.macstatusbar.alive", &token) == NOTIFY_STATUS_OK) { notify_get_state(token, &alive); notify_cancel(token); }
    NSString *how = nil;
    BOOL off = MacStatusBarSwitchedOff(status, &how);
    if (alive == (uint64_t)sbpid || !off) return;   // running, or not switched off: nothing to do
    MSBDKeysLetGo();
    if (Exists(@OFFMARKER)) { GiveBackEngineSettings(); return; }   // already given back for this switch-off (by the watcher); what a full disk refused then, now
    RestoreForOff(how, [NSString stringWithFormat:@"%@, fallback: not loaded in SpringBoard %d, heartbeat %llu", reason, sbpid, alive]);
    OfferRespring(how);
}
// What the watcher's decision depends on: Choicy's file, TweakInject (iCleaner's renames), dpkg's status, the off marker, Safe Mode. Unchanged since
// the last look -> nothing to decide (the slow check and every event from the preferences folder then cost a few stat calls, no plist read).
static BOOL ConfigMayHaveChanged(void) {
    static struct { struct timespec m[3]; ino_t i[3]; off_t z[3]; int e[3]; } last;
    static BOOL have = NO;
    const char *paths[3] = { CHOICYPREFS, TWEAKDIR, "/var/jb/var/lib/dpkg/status" };
    __typeof__(last) now; memset(&now, 0, sizeof(now));
    for (int i = 0; i < 3; i++) {
        struct stat st;
        if (stat(paths[i], &st) == 0) { now.m[i] = st.st_mtimespec; now.i[i] = st.st_ino; now.z[i] = st.st_size; }
    }
    now.e[0] = Exists(@OFFMARKER); now.e[1] = Exists(@"/var/mobile/.eksafemode"); now.e[2] = Exists(@ESTATEDIR "/msb-config");
    BOOL changed = !have || memcmp(&now, &last, sizeof(now)) != 0;
    last = now; have = YES;
    return changed;
}
// The watcher: Choicy's settings file and TweakInject (iCleaner's renames) are watched with kernel file events, so a switch-off or switch-on is
// prepared within milliseconds of the change reaching the disk (many users tap Respring right after the switch); a slow check stays as a backup.
// The state last seen is kept in a file, so a daemon restart does not replay anything.
// (1.9.5.2: that check ran every 2 s all day while the screen was on. Each thing it caught brings its own look now: the end of a package transaction
//  LookAgainAfterDpkg, a watched folder that was replaced WatchConfigFolders, the end of Safe Mode SpringBoardLook at the new SpringBoard.)
static BOOL gChecksResting, gSpringBoardLookDue;   // (screen off: SpringBoard's look waits for the screen to come on, as the 10 s check did)
static void EvaluateMacStatusBarConfig(NSString *source);
static void LookAgainAfterDpkg(void) {   // (every 2 s while dpkg is at work, one look planned at a time; screen off: the look at screen on)
    static BOOL planned = NO;
    if (planned) return;
    planned = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        planned = NO;
        if (!gChecksResting) EvaluateMacStatusBarConfig(@"the look after a package transaction");
    });
}
static void EvaluateMacStatusBarConfig(NSString *source) {
    @autoreleasepool {
        if (DpkgBusy()) { LookAgainAfterDpkg(); return; }   // (a package transaction: looked at again once it is over)
        if (!ConfigMayHaveChanged()) return;   // (nothing it reads changed since the last look: a few stat calls)
        static BOOL installed = NO; static __unsafe_unretained NSString *seen;
        NSString *statusCache = DpkgStatus();
        if (statusCache != seen) { seen = statusCache; installed = MSBDPackageInstalled(statusCache, @"com.besiktasliseba.macstatusbaranddock"); }
        if (!installed || Exists(@"/var/mobile/.eksafemode")) return;
        NSString *how = nil;
        BOOL off = MacStatusBarSwitchedOff(statusCache, &how);
        NSString *last = [NSString stringWithContentsOfFile:@ESTATEDIR "/msb-config" encoding:NSUTF8StringEncoding error:nil];
        NSString *now = off ? @"off" : @"on";
        if (!off && Exists(@OFFMARKER)) { unlink(OFFMARKER); unlink(ESTATEDIR "/msb-off-alert"); notify_post(MS_AUTOLOCK_CHECK); notify_post(MSBD_GATE_STATE); }   // (a stale marker must never keep a running Mac Status Bar from holding its engine)
        if ([last isEqualToString:now]) return;
        mkdir(ESTATEDIR, 0755);
        [now writeToFile:@ESTATEDIR "/msb-config" atomically:YES encoding:NSUTF8StringEncoding error:nil];
        if (!last) { ELog(@"MSB watcher: Mac Status Bar is %@ (first look)", now); return; }
        ELog(@"MSB watcher: Mac Status Bar switched %@ (noticed by %@)", now, source);
        if (off) { if (!Exists(@OFFMARKER)) RestoreForOff(how, source); }
        else PrepareForOn(@"switched on again");
    }
}
static dispatch_source_t WatchPath(const char *path, unsigned long mask, NSString *name, void (^rearm)(void), void (^onEvent)(void)) {
    int fd = open(path, O_EVTONLY | O_CLOEXEC);   // (CLOEXEC: starting over after a cfprefsd restart runs no cancel handler -- not carried into the fresh process)
    if (fd < 0) return nil;
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, mask, dispatch_get_main_queue());
    dispatch_source_set_event_handler(src, ^{
        unsigned long got = dispatch_source_get_data(src);
        if (onEvent) onEvent();
        EvaluateMacStatusBarConfig(name);
        if (got & (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE)) { dispatch_source_cancel(src); if (rearm) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 20), dispatch_get_main_queue(), rearm); }
    });
    dispatch_source_set_cancel_handler(src, ^{ close(fd); });
    dispatch_resume(src);
    return src;
}
// Choicy's settings file itself (written in place) -- re-armed after an atomic replace (a new file under the same name). No such file (no Choicy,
// or Choicy never saved): the preferences folder's own watch arms it when the file comes (WatchMacStatusBarConfig); two slow retries are left as
// a safety net, 5 s then 60 s (MSBDChoicyRetryDelay). It used to retry every 5 s for ever: 720 wake-ups an hour all night for everyone without
// Choicy (battery drain F7).
#include "ChoicyRetry.h"
static dispatch_source_t gChoicyFileSrc;
static int gChoicyRetries;
static void WatchChoicyFile(void) {
    if (gChoicyFileSrc && !dispatch_source_testcancel(gChoicyFileSrc)) return;   // (watching already: a folder event only re-checks)
    gChoicyFileSrc = WatchPath(CHOICYPREFS, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_EXTEND | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE, @"Choicy's settings file", ^{ WatchChoicyFile(); }, nil);
    if (gChoicyFileSrc) { gChoicyRetries = 0; return; }
    double wait = MSBDChoicyRetryDelay(++gChoicyRetries);
    if (wait > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WatchChoicyFile(); });
}
static dispatch_source_t gConfigTimer;   // (the slow check: paused while the screen is off, see WatchScreen)
// The two folders. One that was moved away or deleted (its watch then sits on the old one) is watched anew under its name: at the event, and at the
// slow check, which also sees a folder that another one was put in front of (a link that points elsewhere now: another inode under the name).
#define CONFIGFOLDERMASK (DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE)
typedef struct { dispatch_source_t __strong src; dev_t dev; ino_t ino; } FolderWatch;
static BOOL WatchFolder(FolderWatch *w, const char *path, NSString *name, void (^rearm)(void), void (^onEvent)(void)) {
    struct stat st;
    if (stat(path, &st) != 0) return NO;   // (not there now: looked for again)
    if (w->src && !dispatch_source_testcancel(w->src)) {
        if (st.st_ino == w->ino && st.st_dev == w->dev) return YES;   // (watching this very folder already)
        dispatch_source_cancel(w->src);
    }
    w->src = WatchPath(path, CONFIGFOLDERMASK, name, rearm, onEvent); w->dev = st.st_dev; w->ino = st.st_ino;
    return w->src != nil;   // (replaced between the look and the open: looked for again in 2 s, not at the slow check)
}
static void WatchConfigFolders(void) {
    static FolderWatch prefsDir, tweakDir; static int tries = 0;
    void (^again)(void) = ^{ WatchConfigFolders(); EvaluateMacStatusBarConfig(@"a watched folder was replaced"); };
    // (an atomic replace of Choicy's file changes the folder; so does its first save: the file's own watch is armed then if it is not)
    BOOL both = WatchFolder(&prefsDir, PREFSDIR, @"the preferences folder", again, ^{ WatchChoicyFile(); });
    both = WatchFolder(&tweakDir, TWEAKDIR, @"TweakInject (iCleaner)", again, nil) && both;    // (iCleaner renames MacStatusBar.dylib here)
    if (both) tries = 0;
    else if (tries < 5) { tries++; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), again); }   // (taken away, the new one not there yet: 5 looks 2 s apart, then the slow check)
}
static void WatchMacStatusBarConfig(void) {
    WatchConfigFolders();
    WatchChoicyFile();
    dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(t, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), 60 * NSEC_PER_SEC, 30 * NSEC_PER_SEC);
    dispatch_source_set_event_handler(t, ^{ WatchConfigFolders(); EvaluateMacStatusBarConfig(@"the slow check"); });
    dispatch_resume(t);
    gConfigTimer = t;
}
// Each new SpringBoard gets the switch-off check once it is 25 s old. Its pid was looked for every 10 s (a whole process list each time, screen on);
// now SpringBoard's end is watched (a dispatch source on its pid: the kernel tells, no wakeups meanwhile) and a look is made 5 s after it ends (a
// new one is up by then), when the new one is 25 s old, and again 10 s later while none runs or a package transaction is under way -- the same
// decision as before at about the same moments. A watch that cannot be made: looked at every 10 s, as before.
static void SpringBoardLookIn(double seconds);
static void SpringBoardLook(void) { @autoreleasepool {
    static int checkedPid = 0, watchedPid = 0;
    static dispatch_source_t exitWatch;
    if (gChecksResting) { gSpringBoardLookDue = YES; return; }   // (screen off: when it comes on)
    gSpringBoardLookDue = NO;
    PrefsDaemonsLook(@"SpringBoard's look");   // (as the 10 s check did first: a fresh process if cfprefsd changed meanwhile)
    EvaluateMacStatusBarConfig(@"SpringBoard's look");   // (the end of Safe Mode comes with a new SpringBoard: what changed meanwhile is decided now)
    time_t started = 0; int pid = SpringBoardPid(&started);
    if (!pid) { SpringBoardLookIn(10); return; }   // (none running: looked for again)
    if (pid != watchedPid) {
        if (exitWatch) { dispatch_source_cancel(exitWatch); exitWatch = nil; }
        exitWatch = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
        if (exitWatch) { dispatch_source_set_event_handler(exitWatch, ^{ SpringBoardLookIn(5); }); dispatch_resume(exitWatch); }
        watchedPid = pid;
    }
    long age = (long)(time(NULL) - started);
    if (pid != checkedPid) {
        if (age >= 25 && !DpkgBusy()) {
            checkedPid = pid; CheckMacStatusBarOff(@"SpringBoard started");
            // (not switched off, but this SpringBoard runs without us: the crash guard's stop, or an untested iPadOS. The other engines, BigSurCenter and
            //  Destra stayed kept from loading until the iPad was restarted, 692)
            if (MSBDGateReadState(MSBD_GATE_STATE) == 1 && !TweakMeantToRun()) ApplyEngines(@"SpringBoard started without MacStatusBar&Dock");
        }
        else SpringBoardLookIn(age < 25 ? 26 - age : 10);   // (too young yet, or a package transaction: looked at again)
    } else if (!exitWatch) SpringBoardLookIn(10);   // (no watch could be made: as before)
} }
static void SpringBoardLookIn(double seconds) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ SpringBoardLook(); });
}
static void WatchForMacStatusBarOff(void) { SpringBoardLookIn(5); }   // (the first look 5 s after the helper's start, as the 10 s check's first)
// Screen off (SpringBoard's own com.apple.springboard.hasBlankedScreen, state 1 = blank): the slow check and SpringBoard's look rest, so the helper
// does not wake all night. The kernel file and process events stay armed (they cost nothing until something changes). Screen on: one
// look at once (the configuration, cfprefsd, and SpringBoard's look if one waited), then the check goes on.
#include "SleepGuardDaemon.h"   // (battery drain F1: the screen-off look at powerd's assertions)
#include "TailspinDaemon.h"      // (Keep Tailspin Off, 1.7.9: HangTracer's PDSEPrefAllowEnableTailspin kept false)
#include "StorageMeasure.h"      // (1.8.9.8 Show What's in System Data: one measurement per ask from Settings' Storage page, SIMeasureRequest)
#include "DriveStorageMeasure.h" // (1.9.1: a connected drive's breakdown for iPad Storage, scanned only when its page is opened)
static void WatchScreen(void) {
    static int token = 0; static BOOL paused = NO;
    void (^apply)(int) = ^(int t) {
        uint64_t blank = 0; notify_get_state(t, &blank);
        if ((blank != 0) != gSGScreenOff) SGScreenChanged(blank != 0);   // (the Sleep Guard: a look once the screen is off; its first state at the start too)
        if (blank && !paused) { paused = YES; gChecksResting = YES; if (gConfigTimer) dispatch_suspend(gConfigTimer); }
        else if (!blank && paused) {
            paused = NO; gChecksResting = NO; if (gConfigTimer) dispatch_resume(gConfigTimer); EvaluateMacStatusBarConfig(@"the screen came on");
            if (gSpringBoardLookDue) SpringBoardLook(); else PrefsDaemonsLook(@"the screen came on");
        }
    };
    if (notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &token, dispatch_get_main_queue(), ^(int t) { apply(t); }) == NOTIFY_STATUS_OK) apply(token);
}

// Restart Pointer (1.8.8.2, B70; Settings > Pointer, with the notes that the Mac pointer is not running in iPadOS's pointer process or could not
// start there): pointeruid stopped as our package's install stops it (SIGKILL: a plain kill is ignored); launchd starts it again at once, and the
// Mac pointer loads into the new one, with no respring. The request carries nothing (MSBD_MP_RESTART); at most one is taken every 5 s, and only a
// process whose short name is pointeruid and whose executable is the system's is stopped (common/MacPointerStatus.h MSBDMPRestartTarget/Now).
// (1.8.8.2 review: and only while MacPointer's and SpringBoard's words say what the row is offered for, MSBDMPRestartWanted: anyone can post the
// request, so one posted at any other time is left; a burst of requests writes one log line per 5 s.)
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);
static void PointerRestartRequest(void) {
    static double last = 0; static int toldAgain = 0;
    if (!MSBDMPRestartNow(CFAbsoluteTimeGetCurrent(), &last)) { if (!toldAgain++) ELog(@"pointer: Restart Pointer asked again within 5 s: left"); return; }
    toldAgain = 0;
    uint64_t status = MSBDMPReadState(MSBD_MP_STATUS), process = MSBDMPReadState(MSBD_MP_PROCESS);
    if (!MSBDVersionAllowed(0) || !MSBDMPRestartWanted(status, process)) {   // (safe mode, an untested iPadOS: no Pointer page, so nobody of ours asks)
        ELog(@"pointer: Restart Pointer: left, the Mac pointer's words do not ask for it (status 0x%llx, process %llu)", (unsigned long long)status, (unsigned long long)process);
        return;
    }
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
    if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) { ELog(@"pointer: Restart Pointer: the process list could not be read"); return; }
    len += len / 8;
    struct kinfo_proc *procs = malloc(len);
    if (!procs || sysctl(mib, 4, procs, &len, NULL, 0) != 0) { free(procs); ELog(@"pointer: Restart Pointer: the process list could not be read"); return; }
    int stopped = 0;
    for (size_t i = 0; i < len / sizeof *procs; i++) {
        int pid = procs[i].kp_proc.p_pid; char comm[sizeof procs[i].kp_proc.p_comm + 1]; char path[1024];
        if (pid <= 1) continue;
        memcpy(comm, procs[i].kp_proc.p_comm, sizeof procs[i].kp_proc.p_comm); comm[sizeof procs[i].kp_proc.p_comm] = 0;
        if (strcmp(comm, "pointeruid") != 0) continue;
        if (proc_pidpath(pid, path, sizeof path) <= 0) path[0] = 0;
        if (!MSBDMPRestartTarget(comm, path)) { ELog(@"pointer: Restart Pointer: pid %d (%s) left: not the system's pointer process", pid, path[0] ? path : "no path"); continue; }
        if (kill(pid, SIGKILL) == 0) { stopped++; ELog(@"pointer: Restart Pointer: stopped pid %d (%s); launchd starts it again", pid, path); }
        else ELog(@"pointer: Restart Pointer: pid %d could not be stopped (errno %d)", pid, errno);
    }
    free(procs);
    if (!stopped) ELog(@"pointer: Restart Pointer: no pointer process running");
}

// ---- 4. MacStatusBar&Dock's two lines, the move from the old separate packages, and removal --------------------------------------------------------
// The package shows two lines in Choicy / iCleaner Pro: MacStatusBar (everything except the Dock) and MacDock (the Dock). Settings has one switch for
// each at the top of its page. With Choicy, Settings edits Choicy's own list itself (as mobile, recorded in LINERECORD). With iCleaner Pro only, the
// switch is iCleaner's rename in TweakInject, which needs root: Settings puts the wanted state into its place (common/Asked.h, kMSBDAskLines)
// and posts com.besiktasliseba.lines.apply; this renames only our two loaders, only if they are our package's own regular files.
#define OURPKG @"com.besiktasliseba.macstatusbaranddock"
#define OURDOMAIN CFSTR("com.besiktasliseba.macstatusbaranddock")
#define MIGDIR "/var/jb/var/lib/macstatusbaranddock"
#define LINERECORD PREFSDIR "/MacStatusBar-LineChanges.plist"
static NSArray<NSString *> *OurLines(void) { return @[@"MacStatusBar", @"MacDock"]; }
static BOOL TweakFolderIsSane(void) {   // (DynamicLibraries must be the same folder as TweakInject; /var/jb itself is a symlink into /private/preboot)
    char real[PATH_MAX], tweakdir[PATH_MAX];
    return realpath("/var/jb/Library/MobileSubstrate/DynamicLibraries", real) && realpath(TWEAKDIR, tweakdir) && strcmp(real, tweakdir) == 0;
}
// Up to 1.9.5.1 the wish stood in our settings, which an app may be able to write on some jailbreaks: what stands there is taken away and never acted on (a
// Settings page of the version before, still open: its switch shows how things are).
static void ForgetOldLines(void) {
    CFPreferencesSynchronize(OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL any = NO;
    for (NSString *key in @[@"lineMacStatusBar", @"lineMacDock", @"linesAskedAt"]) {
        id v = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)key, OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost));
        if (!v) continue;
        any = YES;
        CFPreferencesSetValue((__bridge CFStringRef)key, NULL, OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost);
    }
    if (!any) return;
    CFPreferencesSynchronize(OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost);
    ELog(@"lines: a request in the settings (the way of the version before) is dropped");
}
// Asked while a package transaction runs (Settings beside a package manager): the question stays in its place (common/Asked.h) and is looked at again every
// 2 s until the run is over, as the engines are. A transaction that updates MacStatusBar&Dock itself ends this process, and the next one finds the question
// there (LinesAtStart); it goes on with a fresh one only.
static BOOL gLinesWaiting = NO, gLinesRetry = NO;   // (a request waits for the end of the transaction; the next look is set)
static void ApplyLines(NSString *why);
static void ApplyLinesLater(NSString *why) {
    if (!gLinesWaiting) ELog(@"lines (%@): a package transaction is running -- looked at again once it is over", why);
    gLinesWaiting = YES;
    gPendingWork |= kWorkLines;
    if (gLinesRetry) return;
    gLinesRetry = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ @autoreleasepool { gLinesRetry = NO; ApplyLines(why); } });
}
static BOOL LinesWishFresh(void) {   // (looked at, not taken)
    __block NSDictionary *d = nil;
    AsMobile(^BOOL{ d = CFBridgingRelease(MSBDAskedReadAt(kMSBDAskedDir "/" kMSBDAskLines, getuid() ? getuid() : 501)); return YES; });
    return MSBDAskedFresh((__bridge CFDictionaryRef)d, (double)time(NULL), kMSBDAskLinesMaxAge);
}
static void ApplyLines(NSString *why) {
    BOOL waited = gLinesWaiting, old;
    if (DpkgBusy()) {   // (nothing is acted on now, and nothing fresh is taken: a question that comes this very moment brings its own note)
        if (MSBDAskedWaiting(kMSBDAskLines)) {
            if (gLinesWaiting || LinesWishFresh()) { ApplyLinesLater(why); return; }
            (void)Asked(kMSBDAskLines, NULL, &old);   // (it was old before it had to wait: every update of the package starts this helper in the middle of a run)
            ELog(@"lines (%@): the request is dropped (an old one)", why);
        }
        gPendingWork &= ~kWorkLines; gLinesWaiting = NO;
        return;
    }
    gPendingWork &= ~kWorkLines;
    gLinesWaiting = NO;
    ForgetOldLines();
    NSDictionary *q = Asked(kMSBDAskLines, NULL, &old);
    if (!q) return;   // (nothing asked: a repeated or spoofed post)
    if (!waited && !MSBDAskedFresh((__bridge CFDictionaryRef)q, (double)time(NULL), kMSBDAskLinesMaxAge)) { ELog(@"lines (%@): the request is dropped (an old one)", why); return; }
    NSString *status = DpkgStatus();
    if (!MSBDPackageInstalled(status, OURPKG) || ChoicyInstalled(status) || !ICleanerInstalled(status)) { ELog(@"lines (%@): the request is dropped (not by iCleaner Pro)", why); return; }   // (with Choicy, Settings edits Choicy itself)
    if (!TweakFolderIsSane()) { ELog(@"lines (%@): the request is dropped (unexpected tweak folder)", why); return; }
    for (NSString *line in OurLines()) {
        int want = MSBDAskedLine((__bridge CFDictionaryRef)q, (__bridge CFStringRef)line);
        if (want < 0) continue;
        NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", line], *disabled = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", line];
        if (want == 0 && IsRegular(dylib) && !Exists(disabled) && OwnedByPackage(OURPKG, line)) {
            if (rename(dylib.fileSystemRepresentation, disabled.fileSystemRepresentation) == 0) ELog(@"lines (%@): %@ switched off (renamed to .disabled, as iCleaner Pro does)", why, line);
            else ELog(@"lines (%@): %@ could not be switched off (%s)", why, line, strerror(errno));
        } else if (want == 1 && IsRegular(disabled) && !Exists(dylib)) {
            if (rename(disabled.fileSystemRepresentation, dylib.fileSystemRepresentation) == 0) ELog(@"lines (%@): %@ switched on", why, line);
            else ELog(@"lines (%@): %@ could not be switched on (%s)", why, line, strerror(errno));
        } else ELog(@"lines (%@): %@ already %@", why, line, want ? @"on" : @"off");
    }
}
// This helper starts: a request that waited for a package transaction goes on if it is fresh (resumed: this process started over itself, StartOverIf...,
// and had waited); an older one is dropped, its switch shows how things are.
static void LinesAtStart(BOOL resumed) {
    ForgetOldLines();
    if (!MSBDAskedWaiting(kMSBDAskLines)) return;
    gLinesWaiting = resumed;
    ApplyLines(@"Settings");
}
// Code with no switch in Settings that the crash guard keeps off by its list (common/CrashStep.h: a piece) comes back with the next install: that
// version may have the repair, and nobody finds Turn Back On for something that never had a row. Only the pieces named here; what else the guard
// turned off stays off, with its note. Its line goes from the list and from the guard's record, and the note goes when nothing else is off. As mobile.
#ifndef PIECE_STEP_FILE   // (overridable for the Mac test, tools/test-pieceback.m)
#define PIECE_STEP_FILE   kMSBDCCModuleStepFile
#define PIECE_RECORD_FILE "/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-CrashRecord.txt"   // (CrashGuard.h MSBD_GUARD_RECORD)
#endif
static NSString *const kPiecesBack[] = { @"batteryTimeUntilFull" };
static NSUInteger DropLinesStarting(NSString *path, NSArray<NSString *> *starts, NSArray<NSString *> *others, BOOL *anyOther) {   // (how many went)
    NSData *d = MobileFileData(path);
    NSString *text = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
    if (!text) return 0;
    BOOL (^begins)(NSString *, NSArray<NSString *> *) = ^BOOL(NSString *line, NSArray<NSString *> *with) { for (NSString *w in with) if ([line hasPrefix:w]) return YES; return NO; };
    NSMutableArray<NSString *> *keep = [NSMutableArray array]; NSUInteger gone = 0;
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        if (begins(line, starts)) { gone++; continue; }
        if (begins(line, others)) *anyOther = YES;
        [keep addObject:line];
    }
    return gone && AsMobile(^BOOL{ return [[keep componentsJoinedByString:@"\n"] writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL]; }) ? gone : 0;
}
// The record's lines that name it: "part <piece> ..." and, from a version where it was a switch (1.9.5 and before), "switch", "feature" or "earlier
// <domain> <piece> ...": its row is gone, so no note tells anyone to turn it back on. The note goes only when the record names nothing else -- the
// "earlier" lines count: they are the only place that says which switches an earlier step turned off (CrashGuard.h MSBDGuardKeepEarlier).
static void PiecesBackAtInstall(void) {
    for (size_t i = 0; i < sizeof kPiecesBack / sizeof kPiecesBack[0]; i++) {
        NSString *piece = kPiecesBack[i]; BOOL off = NO, told = NO;
        NSString *asSwitch = [NSString stringWithFormat:@"com.besiktasliseba.macstatusbar %@ ", piece];
        BOOL listed = DropLinesStarting(@PIECE_STEP_FILE, @[[NSString stringWithFormat:@"skip %@ ", piece]], @[@"skip "], &off) > 0;
        BOOL named = DropLinesStarting(@PIECE_RECORD_FILE, @[[NSString stringWithFormat:@"part %@ ", piece], [@"feature " stringByAppendingString:asSwitch], [@"switch " stringByAppendingString:asSwitch], [@"earlier " stringByAppendingString:asSwitch]],
                                       @[@"part ", @"feature ", @"switch ", @"earlier ", @"earlieron "], &told) > 0;
        if (!listed && !named) continue;
        ELog(@"install: %@, off after a crash of the version before, is tried again", piece);
        if (off) continue;   // (something else is still off by that list)
        if (listed) AsMobile(^BOOL{ return unlink(PIECE_STEP_FILE) == 0; });
        if (told) continue;  // (a switch the guard set: its note explains it)
        CFStringRef domain = CFSTR(MSBD_GATE_DOMAIN);
        CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("crashGuardAction"), domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        int action = 0;
        if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberIntType, &action);
        if (v) CFRelease(v);
        if (action != 1 && action != 4) continue;   // (1: switches turned off, CrashStep.h MSBD_GUARD_ACTION_FEATURE 4: the same; another note is about more)
        CFPreferencesSetValue(CFSTR("crashGuardAction"), NULL, domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
        AsMobile(^BOOL{ return unlink(PIECE_RECORD_FILE) == 0; });   // (it names nothing now: left there, Report a Problem still told of a feature turned off, for 7 days)
    }
}
// After every install or upgrade of our package: a line switched off in iCleaner Pro stays off (dpkg has just written a fresh <Line>.dylib next to the
// old <Line>.disabled; the new build replaces the old one under the .disabled name, the same rule as for the engines).
static void KeepLinesDisabledAfterUpdate(void) {
    if (!TweakFolderIsSane()) return;
    for (NSString *line in OurLines()) {
        NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", line], *disabled = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", line];
        if (IsRegular(dylib) && IsRegular(disabled) && OwnedByPackage(OURPKG, line) && rename(dylib.fileSystemRepresentation, disabled.fileSystemRepresentation) == 0)
            ELog(@"install: %@ was switched off in iCleaner Pro -- the new build stays switched off", line);
    }
}
// After every install or upgrade (the postinst, before the install's respring): the engine choice is made sure of in Choicy (or by iCleaner Pro's
// renames) NOW. A removal gives it back (the prerm's --uninstall), so after a remove-then-install -- a reinstall, or a switch between the release and
// the beta package -- nothing kept the other engines from loading until SpringBoard's first start asked for it: that start ran every engine next to
// the pick (Stage Manager held off, its windows lost, an old window state restored) and a second respring was needed (1.4 logic test L-6). The
// same decision as at SpringBoard's start (ApplyEngines "request"); after an upgrade it is in place already and nothing changes. Not while
// MacStatusBar&Dock is not meant to run (untested iPadOS without Enable Anyway, the crash guard's safe mode) or is switched off in Choicy or iCleaner
// Pro (after KeepLinesDisabledAfterUpdate, so a line switched off in iCleaner Pro is seen as off). Our own package is only being configured here,
// so its dpkg state is not asked; an engine, Choicy or iCleaner Pro installed or upgraded in the same dpkg run (a Sileo queue) is counted as
// installed though it is only unpacked now (MSBDPackageOnDisk, DpkgState.h: its files are on the device; 1.4.1 logic test M-1).
static void ApplyEnginesAtInstall(void) {
    if (!TweakMeantToRun()) { ELog(@"install: MacStatusBar&Dock is off (untested iPadOS without Enable Anyway, or the crash guard's safe mode) -- no engine choice applied"); return; }
    NSString *status = DpkgStatus(), *how = nil;
    if (MacStatusBarSwitchedOff(status, &how)) { ELog(@"install: Mac Status Bar is switched off in %@ -- no engine choice applied", how); return; }
    if (ChoicyInstalled(status)) { GiveBackAll(@"Choicy is installed"); ChoicyApplyChoices(@"install"); return; }
    if (!ICleanerInstalled(status)) { ELog(@"install: neither Choicy nor iCleaner Pro installed -- nothing to do"); return; }
    ApplyEngineRenames(@"install", status);
}

// The move from the old separate packages (once, from the postinst). Everything is copied or added, nothing of the user's is overwritten:
//  1. every old preference file (com.kaan.<name>.plist, in both Preferences folders) is copied to com.besiktasliseba.<name>.plist unless that exists;
//  2. Choicy: a list that named the old Dock library (DockMagnification) gets the new one (MacDock) too (recorded in LINERECORD, undone on removal);
//     an old small feature switched off for every process is switched off in our Settings instead; per-app entries of the old parts can't be mapped to
//     one line without guessing, so they are only logged (they name libraries that no longer exist and do nothing);
//  3. iCleaner Pro: an old library left renamed to .disabled means that part was switched off: DockMagnification -> MacDock switched off the same way,
//     MacStatusBar stays off, a small feature is switched off in our Settings; the dead .disabled file of the removed package is taken away;
//  4. the small keyboard features and Force Quit: ON where the old package was installed and running (MIGDIR/old-packages, written by the preinst),
//     otherwise the new defaults (keyboard features off, Force Quit on).
static NSString *MigOldPrefix(void) { return [@"com." stringByAppendingString:@"kaan."]; }   // (the old identifiers, only ever read here)
static BOOL WriteMobilePrefsKey(NSString *domain, NSString *key, id value, BOOL onlyIfAbsent) {
    CFStringRef d = (__bridge CFStringRef)domain;
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef cur = CFPreferencesCopyValue((__bridge CFStringRef)key, d, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL had = cur != NULL; if (cur) CFRelease(cur);
    if (had && onlyIfAbsent) return NO;
    CFPreferencesSetValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    return YES;
}
static void MigratePrefFiles(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *old = MigOldPrefix();
    for (NSString *dir in @[@PREFSDIR, @"/var/mobile/Library/Preferences"]) {
        for (NSString *name in [fm contentsOfDirectoryAtPath:dir error:nil]) {
            if (![name hasPrefix:old] || ![name hasSuffix:@".plist"]) continue;
            NSString *from = [dir stringByAppendingPathComponent:name];
            NSString *to = [dir stringByAppendingPathComponent:[@"com.besiktasliseba." stringByAppendingString:[name substringFromIndex:old.length]]];
            if (!IsRegular(from) || Exists(to)) { if (Exists(to)) ELog(@"migrate: %@ exists already -- kept", to.lastPathComponent); continue; }
            NSData *data = MobileFileData(from);
            if (!data) continue;
            BOOL ok = AsMobile(^BOOL{ return [data writeToFile:to atomically:YES]; });
            ELog(@"migrate: %@ -> %@ %@", name, to.lastPathComponent, ok ? @"copied" : @"NOT copied");
        }
    }
}
// old library -> (its old package, the domain and keys of its switch in our Settings, the value that means "off")
static NSDictionary<NSString *, NSArray *> *MigSmallFeatures(void) {
    NSString *o = MigOldPrefix();
    return @{ @"GraveEscapeTweak": @[[o stringByAppendingString:@"graveescapetweak"], @"com.besiktasliseba.graveescapetweak", @[@"enabled"]],
              @"TabMuteTweak": @[[o stringByAppendingString:@"tabmutetweak"], @"com.besiktasliseba.tabmutetweak", @[@"enabled"]],
              @"VolumeGlobeTweak": @[[o stringByAppendingString:@"volumeglobetweak"], @"com.besiktasliseba.volumeglobetweak", @[@"enabled"]],
              @"BrightnessKeyTweak": @[@"brightnesskeytweak", @"com.besiktasliseba.brightnesskeytweak", @[@"screenKeysEnabled", @"backlightKeysEnabled"]],
              @"ForceQuitMenu": @[[o stringByAppendingString:@"forcequitmenu"], @"com.besiktasliseba.forcequitmenu", @[@"enabled"]],
              @"MixAudio": @[[o stringByAppendingString:@"mixaudio"], @"com.besiktasliseba.macstatusbar", @[@"mixAudio"]] };
}
// every other library of the old packages (for the logs and the dead .disabled files)
static NSArray<NSString *> *MigOtherOldLibraries(void) {
    return @[@"MacAppBridge", @"MacAppSizeMenu", @"MacCCGrabber", @"MacEthernetFix", @"MacFolderMenu", @"MacHomeBar", @"MacIconLabels", @"MacLargeTitles",
             @"MacLockStatusBar", @"MacPageDots", @"MacPointer", @"MacSettings", @"MacSettingsBadge", @"MacStatusBarSettings", @"DockMagnificationSettings"];
}
static void RecordLineChange(NSMutableDictionary *record, NSString *listKey, NSString *entry) {
    NSMutableDictionary *l = [record[listKey] isKindOfClass:[NSDictionary class]] ? [record[listKey] mutableCopy] : [NSMutableDictionary dictionary];
    l[entry] = @"added";
    record[listKey] = l;
}
static NSSet<NSString *> *MigrateChoicy(void) {   // returns the old small-feature libraries denied for every process
    NSMutableSet *globallyOff = [NSMutableSet set];
    if (!ChoicyInstalled(DpkgStatus())) return globallyOff;
    NSMutableDictionary *prefs = [MobilePlist(@CHOICYPREFS) mutableCopy];
    if (!prefs) { ELog(@"migrate: Choicy's settings unreadable -- left as they are"); return globallyOff; }
    NSMutableDictionary *record = [MobilePlist(@LINERECORD) mutableCopy] ?: [NSMutableDictionary dictionary];
    NSArray *small = [MigSmallFeatures() allKeys], *others = MigOtherOldLibraries();
    __block BOOL changed = NO;
    // one list: DockMagnification -> MacDock added; old parts logged
    NSMutableArray *(^fix)(NSArray *, NSString *) = ^NSMutableArray *(NSArray *list, NSString *listKey) {
        NSMutableArray *l = [list mutableCopy];
        if ([l containsObject:@"DockMagnification"] && ![l containsObject:@"MacDock"]) {
            [l addObject:@"MacDock"]; RecordLineChange(record, listKey, @"MacDock"); changed = YES;
            ELog(@"migrate: Choicy %@: DockMagnification is listed -> MacDock added", listKey);
        }
        for (NSString *n in l) if ([small containsObject:n] || [others containsObject:n]) ELog(@"migrate: Choicy %@ names the old part %@ (no library of that name any more)%@", listKey, n,
                                                                                               [listKey isEqualToString:@"globalDeniedTweaks"] && [small containsObject:n] ? @" -> its switch in Settings is set off" : @" -- left as it is");
        return l;
    };
    if ([prefs[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]]) {
        prefs[@"globalDeniedTweaks"] = fix(prefs[@"globalDeniedTweaks"], @"globalDeniedTweaks");
        for (NSString *n in prefs[@"globalDeniedTweaks"]) if ([small containsObject:n]) [globallyOff addObject:n];
    }
    NSMutableDictionary *apps = [prefs[@"appSettings"] isKindOfClass:[NSDictionary class]] ? [prefs[@"appSettings"] mutableCopy] : nil;
    for (NSString *app in [apps allKeys]) {
        NSMutableDictionary *a = [apps[app] isKindOfClass:[NSDictionary class]] ? [apps[app] mutableCopy] : nil;
        if (!a) continue;
        for (NSString *k in @[@"deniedTweaks", @"allowedTweaks"]) if ([a[k] isKindOfClass:[NSArray class]]) a[k] = fix(a[k], [NSString stringWithFormat:@"app.%@.%@", app, k]);
        apps[app] = a;
    }
    if (apps) prefs[@"appSettings"] = apps;
    if (changed) {
        AsMobile(^BOOL{ return [record writeToFile:@LINERECORD atomically:YES]; });
        AsMobile(^BOOL{ return [prefs writeToFile:@CHOICYPREFS atomically:YES]; });
        notify_post("com.opa334.choicyprefs/ReloadPrefs");
    }
    return globallyOff;
}
static NSSet<NSString *> *MigrateICleaner(void) {   // returns the old small-feature libraries that were switched off in iCleaner Pro
    NSMutableSet *off = [NSMutableSet set];
    if (!TweakFolderIsSane()) return off;
    NSString *(^path)(NSString *, NSString *) = ^NSString *(NSString *n, NSString *ext) { return [NSString stringWithFormat:@TWEAKDIR "/%@.%@", n, ext]; };
    if (IsRegular(path(@"DockMagnification", @"disabled")) && !Exists(path(@"DockMagnification", @"dylib"))) {
        if (IsRegular(path(@"MacDock", @"dylib")) && !Exists(path(@"MacDock", @"disabled")) && rename(path(@"MacDock", @"dylib").fileSystemRepresentation, path(@"MacDock", @"disabled").fileSystemRepresentation) == 0)
            ELog(@"migrate: iCleaner Pro had DockMagnification off -> MacDock switched off the same way");
    }
    NSMutableArray *dead = [NSMutableArray arrayWithArray:[MigSmallFeatures() allKeys]];
    [dead addObjectsFromArray:MigOtherOldLibraries()]; [dead addObject:@"DockMagnification"];
    for (NSString *n in dead) {
        NSString *d = path(n, @"disabled");
        if (!IsRegular(d) || Exists(path(n, @"dylib"))) continue;
        if (MigSmallFeatures()[n]) { [off addObject:n]; ELog(@"migrate: iCleaner Pro had %@ off -> its switch in Settings is set off", n); }
        if (unlink(d.fileSystemRepresentation) == 0) ELog(@"migrate: the old package's leftover %@.disabled removed", n);
    }
    return off;
}
static void MigrateOldOnOff(void);
static void Migrate(void) {
    mkdir(MIGDIR, 0755);
    if (Exists(@MIGDIR "/migrated")) { MigrateOldOnOff(); ELog(@"migrate: done before -- nothing else to do"); return; }   // (the old on/off: also after the move, below)
    MigratePrefFiles();
    NSMutableSet *off = [NSMutableSet setWithSet:MigrateChoicy()];
    [off unionSet:MigrateICleaner()];
    NSString *recorded = [NSString stringWithContentsOfFile:@MIGDIR "/old-packages" encoding:NSUTF8StringEncoding error:nil] ?: @"";
    NSArray *was = [recorded componentsSeparatedByString:@"\n"];
    NSDictionary *features = MigSmallFeatures();
    for (NSString *lib in features) {
        NSArray *f = features[lib]; NSString *pkg = f[0], *domain = f[1]; NSArray *keys = f[2];
        BOOL installed = [was containsObject:pkg];
        for (NSString *key in keys) {
            if ([off containsObject:lib]) { WriteMobilePrefsKey(domain, key, @NO, NO); ELog(@"migrate: %@ %@ = off (the old part was switched off)", domain, key); }
            else if (installed && ![lib isEqualToString:@"MixAudio"] && ![lib isEqualToString:@"ForceQuitMenu"]) {
                if (WriteMobilePrefsKey(domain, key, @YES, YES)) ELog(@"migrate: %@ %@ = on (the old package was installed)", domain, key);
                else ELog(@"migrate: %@ %@ kept as the user had it", domain, key);
            }
        }
    }
    MigrateOldOnOff();
    [@"1" writeToFile:@MIGDIR "/migrated" atomically:YES encoding:NSUTF8StringEncoding error:nil];
    ELog(@"migrate: finished");
}
// The old separate on/off entries (MacStatusBarToggle / DockMagnificationToggle) wrote tweakEnabled = NO; the lines replace them: a part switched off so
// is switched off the way Choicy / iCleaner Pro do it, where the switch at the top of its page shows it, and tweakEnabled is cleared. Part of the move
// from the old packages, and looked at again at every later install (Migrate's "done before"): up to 1.8.7.4 the move was left undone where Choicy had
// no settings file yet (audit L106) -- the part stayed off the old way, which only the parts read and no Settings page shows, while Settings showed it
// on, and the "migrated" marker kept it so; the next install moves it. Nothing is done where no tweakEnabled = NO is left (no Settings page writes one).
static void MigrateOldOnOff(void) {
    for (NSArray *p in @[@[@"com.besiktasliseba.macstatusbar", @"MacStatusBar"], @[@"com.besiktasliseba.dockmagnification", @"MacDock"]]) {
        CFStringRef d = (__bridge CFStringRef)p[0];
        CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("tweakEnabled"), d, CFSTR("mobile"), kCFPreferencesAnyHost);
        BOOL wasOff = v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue(v);
        if (v) CFRelease(v);
        if (!wasOff) continue;
        // (it stays off, now the same way Choicy / iCleaner Pro switch a line off, so the switch at the top of its page shows it and turns it back on)
        NSString *line = p[1];
        BOOL done = NO;
        if (ChoicyInstalled(DpkgStatus())) {
            NSMutableDictionary *prefs = [MobilePlist(@CHOICYPREFS) mutableCopy];
            NSMutableDictionary *record = [MobilePlist(@LINERECORD) mutableCopy] ?: [NSMutableDictionary dictionary];
            // (no settings file yet -- Choicy installed but never configured: it starts with this line switched off, as ChoicyApplyChoices starts
            //  it with our list. It stayed switched off the old way, which only the parts read: off for good while Settings showed it on, audit
            //  L106. Only a file that is there but can't be read is left alone)
            if (!prefs && access(CHOICYPREFS, F_OK) != 0) {
                prefs = [NSMutableDictionary dictionaryWithObject:@1 forKey:@"preferenceVersion"];
                ELog(@"migrate: Choicy has no settings file yet -- it starts with %@ switched off", line);
            }
            if (prefs) {
                NSMutableArray *global = [prefs[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]] ? [prefs[@"globalDeniedTweaks"] mutableCopy] : [NSMutableArray array];
                if (![global containsObject:line]) { [global addObject:line]; RecordLineChange(record, @"globalDeniedTweaks", line); }
                prefs[@"globalDeniedTweaks"] = global;
                done = AsMobile(^BOOL{ return [record writeToFile:@LINERECORD atomically:YES] && [prefs writeToFile:@CHOICYPREFS atomically:YES]; });
                notify_post("com.opa334.choicyprefs/ReloadPrefs");
            }
        } else if (TweakFolderIsSane()) {
            NSString *dylib = [NSString stringWithFormat:@TWEAKDIR "/%@.dylib", line], *disabled = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", line];
            done = IsRegular(dylib) && !Exists(disabled) && rename(dylib.fileSystemRepresentation, disabled.fileSystemRepresentation) == 0;
        }
        if (done) WriteMobilePrefsKey(p[0], @"tweakEnabled", nil, NO);
        ELog(@"migrate: %@ was switched off with the old on/off entry -> %@ %@", p[0], line, done ? @"switched off in Choicy / iCleaner Pro instead" : @"left switched off the old way");
    }
}
// The one-time welcome alert (2026-09-25), decided here before anything of ours is written (the postinst runs this first): only a FIRST install gets
// MIGDIR/welcome-pending, which Mac Status Bar's SpringBoard part needs to show it. Anything that shows the package or its settings were here before
// -- an upgrade (dpkg's old version), an earlier install of this package (the migration marker), the old separate packages, or any preference file
// of ours or of the old com.kaan.* tweaks -- marks it as already shown instead (welcomeShown), silently. A marker still pending from the first
// install is kept on an update, unless that install has run on an untested iPadOS version (Enable Anyway): then it is consumed (common/WelcomeRule.h;
// 1.6.0: the update that made iPadOS 18 tested greeted every 18 user as a new one).
#define WELCOMEFILE MIGDIR "/welcome-pending"
static BOOL EnableAnywaySet(void) {   // (our "Enable Anyway" key exists, on or off: VersionGate.h; read as mobile, this helper runs as root)
    CFStringRef domain = CFSTR(MSBD_GATE_DOMAIN);
    CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_GATE_KEY), domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v) CFRelease(v);
    return v != NULL;
}
static NSString *NotFirstInstallReason(const char *oldVersion) {   // nil: a first install (nothing of ours or of the old packages was here)
    if (oldVersion && *oldVersion) return [NSString stringWithFormat:@"upgrade from %s", oldVersion];
    if (Exists(@MIGDIR "/migrated")) return @"installed before";
    if ([[NSString stringWithContentsOfFile:@MIGDIR "/old-packages" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length) return @"the old packages were installed";
    NSString *old = MigOldPrefix();
    for (NSString *dir in @[@PREFSDIR, @"/var/mobile/Library/Preferences"])
        for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil])
            if ([name hasPrefix:@"com.besiktasliseba."] || [name hasPrefix:old] || [name hasPrefix:@"MacStatusBar"]) return [@"settings found: " stringByAppendingString:name];
    return nil;
}
static void WelcomeCheck(const char *oldVersion) {
    mkdir(MIGDIR, 0755);
    BOOL pending = Exists(@WELCOMEFILE);
    NSString *why = pending ? nil : NotFirstInstallReason(oldVersion);
    switch (MSBDWelcomeAtInstall(pending, pending && EnableAnywaySet(), why != nil)) {
        case kMSBDWelcomeKeep:
            ELog(@"welcome: still pending from the first install -- kept");
            return;
        case kMSBDWelcomeMarkShown:
            WriteMobilePrefsKey(@"com.besiktasliseba.macstatusbaranddock", @"welcomeShown", @YES, YES);
            if (pending) ELog(@"welcome: pending since the first install, which has run on an untested iPadOS version (Enable Anyway) -- marked as shown");
            else ELog(@"welcome: not a first install (%@) -- marked as shown", why);
            return;
        case kMSBDWelcomeMarkPending: {
            BOOL ok = [@"1" writeToFile:@WELCOMEFILE atomically:YES encoding:NSUTF8StringEncoding error:nil];
            ELog(@"welcome: first install -- the welcome alert %@", ok ? @"will be shown once" : @"could NOT be marked (not shown)");
            return;
        }
    }
}
// "Enable Anyway" is an at-your-own-risk choice for an untested iPadOS version. Once an update tests that version, the key has no use left, and
// kept it would let a later, untested iPadOS (an iPadOS update without a new tweak) run the tweak without asking: so an install on a tested version
// clears it (after the welcome check, which reads it). An unknown version (MSBDOSMajor 0) counts as tested but clears nothing.
static void EnableAnywayClearIfTested(void) {
    if (!MSBDOSMajor() || !MSBDVersionTested() || !EnableAnywaySet()) return;
    CFStringRef gd = CFSTR(MSBD_GATE_DOMAIN);
    CFPreferencesSetValue(CFSTR(MSBD_GATE_KEY), NULL, gd, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(gd, CFSTR("mobile"), kCFPreferencesAnyHost);
    ELog(@"enable anyway: iPadOS %d is a tested version now -- the Enable Anyway key cleared", MSBDOSMajor());
}
// New defaults for new installs only (2026-09-25). A setting nobody has touched is not stored, so its default decides -- and a changed default would
// change it on every iPad that updates. So, once, on an update, every setting whose default changed gets the OLD default written in where nothing
// is stored yet; what the user set stays. A first install only notes that it started with the new defaults. Two steps in the postinst: the decision
// right after the welcome check (the same test, before anything of ours is written), the writes after the move from the old packages (so a moved
// setting wins). Done at most once: the marker file, and defaultsVersion in our settings (which survives a purge). What was written is logged and
// listed in MIGDIR/defaults-frozen. Each entry names the version that changed its default: an update freezes only what changed after the version
// it had already settled (v2 keys are not written again on a device that ran v2; a v2 first install keeps its new v2 defaults). A device that
// settled a version before is an update whatever dpkg says (a reinstall after a removal: common/DefaultsRule.h). Some versions also bring a value
// for EVERY device (DefaultsForAll), written once over what is stored, first install or update.
#define DEFAULTSVERSION 6   // (4: 1.8.6, Show Trash in Dock on for new installs; Show Apps' Own Menus on for everyone;
                            //  5: 1.8.7, Window Tiling Shortcuts and Custom Shortcuts on for new installs;
                            //  6: 1.8.9.6, Magnify Icons off for new installs: common/MagnifyIconsDefault.h)
#define DEFAULTSDECISION MIGDIR "/defaults-decision"
static NSArray<NSArray *> *OldDefaults(void) {   // domain, key, the value it had before, the version that changed it
    // (the Go menu's old app list is not frozen: the only devices that ever had it have their list stored, so new installs get the neutral seed)
    return @[ @[@"com.besiktasliseba.macstatusbar", @"showSeconds", @YES, @2],
              @[@"com.besiktasliseba.macstatusbar", @"tidyKeyboardPill", @YES, @2],
              @[@"com.besiktasliseba.dockmagnification", @"dockRecentsCount", @4, @2],
              @[@"com.besiktasliseba.macpagedots", @"enabled", @YES, @2],       // (YES = page dots hidden)
              @[@"com.besiktasliseba.maciconlabels", @"enabled", @YES, @2],     // (YES = app names hidden)
              @[@"com.besiktasliseba.macstatusbar", @"skipLockAfterRespring", @YES, @3],   // (every build before v3 skipped it, with no passcode)
              @[@"com.besiktasliseba.dockmagnification", @"showTrash", @NO, @4],   // (1.8.6: Show Trash in Dock on for new installs; an update keeps it off)
              // (1.8.7: Window Tiling Shortcuts and Custom Shortcuts on for new installs; an update keeps what it had, off where never set. The five
              //  key extras -- Top-Left Key as Escape, Tab, Globe volume, the two brightness pairs -- stay off for everyone: their default is unchanged)
              @[@"com.besiktasliseba.macstatusbar", @"windowTilingKeys", @NO, @5],
              @[@"com.besiktasliseba.customshortcuts", @"enabled", @NO, @5],
              // (1.8.9.6: Magnify Icons off for new installs; an update keeps it on where it was never set -- the amount is unchanged)
              @[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6] ];
}
static NSArray<NSArray *> *DefaultsForAll(void) {   // domain, key, the value every device gets once (over what is stored), the version that brought it
    // (1.8.6: Show Apps' Own Menus on for everyone, also where 1.8.5 had it off -- it shipped off; switched off after that, it stays off)
    return @[ @[@"com.besiktasliseba.macstatusbar", @"appOwnMenus", @YES, @4] ];
}
static NSString *DefaultsMarker(int version) { return [NSString stringWithFormat:@MIGDIR "/defaults-v%d", version]; }
static NSInteger DefaultsDone(void) {   // the newest defaults version this device has settled (0: none)
    CFPreferencesSynchronize(OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("defaultsVersion"), OURDOMAIN, CFSTR("mobile"), kCFPreferencesAnyHost);
    NSInteger have = (v && CFGetTypeID(v) == CFNumberGetTypeID()) ? [(__bridge NSNumber *)v integerValue] : 0;
    if (v) CFRelease(v);
    for (int n = DEFAULTSVERSION; n > have && n >= 2; n--) if (Exists(DefaultsMarker(n))) { have = n; break; }
    return have;
}
static BOOL DefaultsSettled(void) { return DefaultsDone() >= DEFAULTSVERSION; }
// Old defaults are frozen only on a REAL upgrade: dpkg names an old version of this package, or the old separate packages were here (their marker
// or their settings), or this device settled a defaults version before (FreezeOldDefaults: MSBDDefaultsFirstInstall -- a reinstall after a removal
// keeps defaultsVersion, and a 1.8.5 user had Show Trash in Dock off). Other leftover files of ours alone (settings a cleaner left behind without
// defaultsVersion) get the new defaults.
static NSString *FreezeReason(const char *oldVersion) {
    if (oldVersion && *oldVersion) return [NSString stringWithFormat:@"upgrade from %s", oldVersion];
    if ([[NSString stringWithContentsOfFile:@MIGDIR "/old-packages" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length) return @"the old packages were installed";
    NSString *old = MigOldPrefix();
    for (NSString *dir in @[@PREFSDIR, @"/var/mobile/Library/Preferences"])
        for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil])
            if ([name hasPrefix:old]) return [@"old packages' settings found: " stringByAppendingString:name];
    return nil;
}
static void DefaultsCheck(const char *oldVersion) {
    mkdir(MIGDIR, 0755);
    unlink(DEFAULTSDECISION);
    if (DefaultsSettled()) return;
    NSString *why = FreezeReason(oldVersion);
    [(why ? [@"freeze: " stringByAppendingString:why] : @"fresh") writeToFile:@DEFAULTSDECISION atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
static void FreezeOldDefaults(void) {
    NSInteger done = DefaultsDone();
    // (a reinstall after a removal lands here too: defaultsVersion survives a purge, so it is an update for the defaults -- the old defaults of
    //  the versions after the one it settled, no Stage Manager default and, on iPadOS 16, the "update" notice instead of the first-install welcome
    //  -- intended: that iPad had the tweak before, logic test F12; review of 1.8.6: a 1.8.5 reinstall kept the Trash off)
    if (done >= DEFAULTSVERSION) { ELog(@"defaults: v%d settled before (an update, or a reinstall after removal) -- nothing to do", DEFAULTSVERSION); return; }
    NSString *decision = [NSString stringWithContentsOfFile:@DEFAULTSDECISION encoding:NSUTF8StringEncoding error:nil];
    unlink(DEFAULTSDECISION);
    if (!decision) decision = @"freeze: no decision recorded";   // (when in doubt, the user keeps what they had)
    BOOL fresh = MSBDDefaultsFirstInstall([decision isEqualToString:@"fresh"], (long)done);
    if (!fresh && [decision isEqualToString:@"fresh"]) decision = [NSString stringWithFormat:@"freeze: a reinstall (v%ld settled before)", (long)done];
    NSMutableArray *frozen = [NSMutableArray array];
    for (NSArray *e in OldDefaults())
        if (MSBDDefaultsFreezes([e[3] integerValue], (long)done, fresh) && WriteMobilePrefsKey(e[0], e[1], e[2], YES)) [frozen addObject:[NSString stringWithFormat:@"%@ %@", e[0], e[1]]];
    for (NSArray *e in DefaultsForAll())
        if (MSBDDefaultsForAll([e[3] integerValue], (long)done) && WriteMobilePrefsKey(e[0], e[1], e[2], NO)) ELog(@"defaults: %@ %@ set to %@ for every device (v%@)", e[0], e[1], e[2], e[3]);
    WriteMobilePrefsKey(@"com.besiktasliseba.macstatusbaranddock", @"defaultsVersion", @DEFAULTSVERSION, NO);
    NSString *list = frozen.count ? [[frozen componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"] : @"";
    [list writeToFile:DefaultsMarker(DEFAULTSVERSION) atomically:YES encoding:NSUTF8StringEncoding error:nil];
    if (frozen.count) {   // (added to the list of earlier versions)
        NSString *before = [NSString stringWithContentsOfFile:@MIGDIR "/defaults-frozen" encoding:NSUTF8StringEncoding error:nil] ?: @"";
        [[before stringByAppendingString:list] writeToFile:@MIGDIR "/defaults-frozen" atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
    if (fresh) {
        // 1.5.0: on a first install, Stage Manager is the window engine where this iPad can run it -- the engine graduated from "Experimental"
        // (1.1.0-1.1.2 did the same; 1.1.3 took it back after a crash on a 16.x build it had never been tried on). Where it runs: an iPad with Stage
        // Manager (or TrollPad) on iPadOS 16.1-18.x, the versions it was tested on (16.0 keeps the normal default; 18 joined in 1.6.0). Still guarded at every start: SpringBoard's self-check of the engine's private API must pass on this very build, or the default
        // engine runs (ChosenEngine above, StatusBar.x DMSMEnginePicked). Updates keep what they had: nothing is written for them, so a setup with
        // no pick keeps the old default (Aerial, then MilkyWay4 on 15, then Zetsu: EngineBuilds.h). The update notice about Stage Manager is never
        // shown after a first install.
        NSOperatingSystemVersion ov = [NSProcessInfo processInfo].operatingSystemVersion;
        if (StageManagerTested() && MSBDStageManagerAvailable() && WriteMobilePrefsKey(@"com.besiktasliseba.macstatusbar", @"windowEngine", @"stagemanager", YES))
            ELog(@"defaults: first install on iPadOS %ld.%ld with Stage Manager -- Stage Manager is the window engine", (long)ov.majorVersion, (long)ov.minorVersion);
        WriteMobilePrefsKey(@"com.besiktasliseba.macstatusbaranddock", @"stageManagerEngineNoticeShown", @YES, YES);
    }
    if (fresh) ELog(@"defaults: first install -- the new defaults apply");
    else ELog(@"defaults: %@ (from v%ld) -- the old defaults kept for %lu untouched setting(s): %@", decision, (long)done, (unsigned long)frozen.count, frozen.count ? [frozen componentsJoinedByString:@", "] : @"none");
}
// The stored Auto-Lock, as ManagedConfiguration's own file says it (read-only, for the log: changed only through SpringBoard, AutoLockGiveBack.h).
static double AutoLockStored(void) {
    for (NSString *p in @[@"/var/mobile/Library/UserConfigurationProfiles/EffectiveUserSettings.plist", @"/var/mobile/Library/ConfigurationProfiles/EffectiveUserSettings.plist"]) {
        NSDictionary *d = MobilePlist(p);   // (in the user's folders: read as the user, a plain file only)
        NSDictionary *rv = [d isKindOfClass:[NSDictionary class]] && [d[@"restrictedValue"] isKindOfClass:[NSDictionary class]] ? d[@"restrictedValue"] : nil;
        NSDictionary *mi = [rv[@"maxInactivity"] isKindOfClass:[NSDictionary class]] ? rv[@"maxInactivity"] : nil;
        if ([mi[@"value"] isKindOfClass:[NSNumber class]]) return [mi[@"value"] doubleValue];
    }
    return NAN;
}
// Removal (1.7.3, item 9): stock SpringBoard takes a stored 2 hours for Never. The SpringBoard still running our code lowers it to 1 hour (it may
// change ManagedConfiguration's setting, this script may not), told by MS_AUTOLOCK_CHECK once the "removal" marker is there; a moment is given
// for it (at most 2 s, only while 2 hours is stored), and the outcome is logged.
static void AutoLockLowerForRemoval(void) {
    double before = AutoLockStored();
    notify_post(MS_AUTOLOCK_CHECK);
    if (!(before > MS_AUTOLOCK_STOCK_LONGEST && before <= MS_AUTOLOCK_LONGEST)) return;
    double now = before;
    for (int i = 0; i < 40 && now == before; i++) { usleep(50000); now = AutoLockStored(); }
    ELog(@"removal: Auto-Lock was %.0f s, %@", before, now == before ? @"still so -- SpringBoard didn't lower it (our code not running there?): the iPad may not lock by itself until Auto-Lock is set again"
         : [NSString stringWithFormat:@"now %.0f s (lowered by SpringBoard: stock SpringBoard takes anything over 1 hour for Never)", now]);
}
// Our Control Center controls (RAM & CPU, SSH) out of the user's lists of controls on 15-17, as Settings > Control Center leaves a list after its
// "-": Apple's file and CCSupport's (which BigSurCenter reads itself), so no host is left with an entry whose module is gone -- in every one of a
// file's lists, nothing else changed, in the file's own format and permissions, written as mobile. (The running SpringBoard was told first,
// kMSBDCCRemovingNote: it takes them out of the list it keeps, which it would otherwise save again.) 18 keeps Control Center's layout another way and
// drops the tile of a module that is gone when SpringBoard starts.
static void TakeOurControlsOut(void) {
    for (NSString *path in @[kMSBDCCAppleListFile, kMSBDCCCCSupportListFile]) {
        struct stat st;
        if (lstat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)) continue;   // (not there, or not a plain file: left alone)
        NSData *data = MobileFileData(path);
        NSPropertyListFormat format = NSPropertyListXMLFormat_v1_0;
        id list = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&format error:NULL] : nil;
        NSDictionary *kept = MSBDCCListWithoutOurs(list);
        if (!kept) continue;
        NSData *out = [NSPropertyListSerialization dataWithPropertyList:kept format:format == NSPropertyListBinaryFormat_v1_0 ? format : NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
        mode_t mode = st.st_mode & 0777;
        BOOL ok = out && AsMobile(^BOOL{ return [out writeToFile:path atomically:YES] && chmod(path.fileSystemRepresentation, mode) == 0; });
        ELog(@"removal: our Control Center controls taken out of %@: %@", path.lastPathComponent, ok ? @"done" : @"NOT written");
    }
}
// RAM & CPU's once-only marker (common/CCAutoAdd.h, in our main preferences, which the removal keeps): where the control is in Control Center now
// and the marker says it was there or put there, the removal is what takes it out (TakeOurControlsOut and SpringBoard on the note; 18 drops the
// tile), so the marker goes and the next install puts it back where there is room (1.7.7: it stayed out after a reinstall). Read before SpringBoard
// is told: the list it saves without ours tells nothing any more. A user's own removal and Memory Magic's tile keep theirs.
static void ForgetCCAutoAddWhereShown(void) {
    NSMutableArray *lists = [NSMutableArray array];
    id layout = nil;
    // (18 decides from its layout only: the 15-17 list files can be left over from before an update to 18, and would clear or keep the marker
    //  for a Control Center that no longer reads them -- 1.7.7 code review, fix round)
    BOOL eighteen = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18;
    for (NSString *path in eighteen ? @[kMSBDCCAutoAdd18LayoutFile] : @[kMSBDCCAppleListFile, kMSBDCCCCSupportListFile, kMSBDCCAutoAdd18LayoutFile]) {
        NSData *data = MobileFileData(path);
        id plist = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL] : nil;
        if (!plist) continue;
        if ([path isEqualToString:kMSBDCCAutoAdd18LayoutFile]) layout = plist; else [lists addObject:plist];
    }
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");   // (StatusBar.x's MSB_DOMAIN)
    CFPreferencesSynchronize(domain, CFSTR("mobile"), kCFPreferencesAnyHost);
    // (1.9.0, 274: the Calculator control's marker the same way -- the removal takes it out of the lists as RAM & CPU)
    NSArray *controls = @[@[kMSBDCCModuleID, kMSBDCCAutoAddDone, @"RAM & CPU"], @[kMSBDCCCalculatorModuleID, kMSBDCCAutoAddCalcDone, @"Calculator"]];
    for (NSArray *c in controls) {
        id marker = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)c[1], domain, CFSTR("mobile"), kCFPreferencesAnyHost));
        if (!marker) continue;
        if (!MSBDCCAutoAddForgetOnRemovalOf(c[0], marker, lists, layout)) { ELog(@"removal: %@'s Control Center marker \"%@\" kept", c[2], marker); continue; }
        WriteMobilePrefsKey((__bridge NSString *)domain, c[1], nil, NO);
        ELog(@"removal: %@'s Control Center marker \"%@\" cleared -- the removal takes the control out, the next install puts it back where there is room", c[2], marker);
    }
}
// Removal (the prerm, not on an upgrade): everything we changed is given back -- the engines' own settings, our Choicy entries for the engines,
// BigSurCenter (1.8.0) and the lines, the libraries we renamed for iCleaner Pro -- and our lines' own .disabled files go (dpkg does not know them).
static void InstallPartOut(NSString *why);   // (section 5b)
static void Uninstall(void) {
    ELog(@"removal: giving everything back");
    // Spotlight: the rows of tweak settings we donated into Settings' index are deleted by the running SpringBoard (statusbar/SpotlightFiles.x,
    // common/TweakSpotlight.h kMTSRemoveAllNote); a moment for it before the files go.
    notify_post("com.besiktasliseba.msbd.spotlight.removeall");
    notify_post("com.besiktasliseba.graveescapetweak/removing");   // the running SpringBoard takes the HID "Top-Left Key as Escape" key mapping off every keyboard before our code is gone
    notify_post("com.besiktasliseba.brightnesskeytweak/removing");   // ... and gives the Magic Keyboard its automatic brightness back, if our keys switched it off (708)
    notify_post("com.besiktasliseba.macpointer.removing");   // ... and gives Pointer Animations (Accessibility) back, if the Mac pointer turned them off (StatusBar.x DMPointerAnimSync)
    ForgetCCAutoAddWhereShown();   // (before the note: from the lists as they are)
    notify_post(kMSBDCCRemovingNote);   // ... and takes our Control Center controls out of the list it keeps (15-17; TakeOurControlsOut below does the files)
    usleep(800000);
    TakeOurControlsOut();
    mkdir(ESTATEDIR, 0755);
    { FILE *m = fopen(OFFMARKER, "w"); if (m) { fputs("removal", m); fclose(m); } chmod(OFFMARKER, 0644); }   // (the running SpringBoard stops holding the engines)
    AutoLockLowerForRemoval();
    GiveBackEngineSettings();
    GiveBackStageManager(@"removal");
    GiveBackPointerAnimations(@"removal");   // (after the running SpringBoard's own give-back, posted above: whichever comes first, the other finds nothing to do)
    GiveBackOptPerf(@"removal");
    ForgetPrewarmPrefs(@"removal");
    InstallPartOut(@"removal");
    AsMobile(^BOOL{ for (NSString *k in @[@kMSBDAskSSH, @kMSBDAskEject, @kMSBDAskInstall, @kMSBDAskIClean, @kMSBDAskWebApp, @kMSBDAskLines, @kMSBDAskArchive]) unlink([@kMSBDAskedDir "/" stringByAppendingString:k].fileSystemRepresentation); unlink(kMSBDAskedTaking); return rmdir(kMSBDAskedDir) == 0; });   // (questions nobody will answer)
    TGGiveBack(@"removal");   // (Keep Tailspin Off: our false in com.apple.da taken away, TailspinDaemon.h)
    NSString *status = DpkgStatus();
    if (MSBDPackageOnDisk(status, @"com.opa334.choicy")) {
        GiveBackChoicyEngines();
        NSDictionary *record = MobilePlist(@LINERECORD);
        NSMutableDictionary *prefs = [MobilePlist(@CHOICYPREFS) mutableCopy];
        BOOL stands = YES;
        if (record && prefs) {
            BOOL changed = NO;
            for (NSString *listKey in record) {
                NSDictionary *entries = [record[listKey] isKindOfClass:[NSDictionary class]] ? record[listKey] : nil;
                NSMutableArray *list = nil; NSMutableDictionary *apps = nil, *a = nil; NSString *key = nil;
                if ([listKey isEqualToString:@"globalDeniedTweaks"]) list = [prefs[listKey] isKindOfClass:[NSArray class]] ? [prefs[listKey] mutableCopy] : nil;
                else if ([listKey hasPrefix:@"app."]) {
                    NSString *rest = [listKey substringFromIndex:4];
                    NSRange dot = [rest rangeOfString:@"." options:NSBackwardsSearch];
                    if (dot.location == NSNotFound) continue;
                    NSString *app = [rest substringToIndex:dot.location]; key = [rest substringFromIndex:dot.location + 1];
                    apps = [prefs[@"appSettings"] isKindOfClass:[NSDictionary class]] ? [prefs[@"appSettings"] mutableCopy] : nil;
                    a = [apps[app] isKindOfClass:[NSDictionary class]] ? [apps[app] mutableCopy] : nil;
                    list = [a[key] isKindOfClass:[NSArray class]] ? [a[key] mutableCopy] : nil;
                    if (list) { for (NSString *e in entries) if ([entries[e] isEqual:@"added"] && [OurLines() containsObject:e]) { [list removeObject:e]; changed = YES; }
                                a[key] = list; apps[app] = a; prefs[@"appSettings"] = apps; }
                    continue;
                }
                if (!list) continue;
                for (NSString *e in entries) if ([entries[e] isEqual:@"added"] && [OurLines() containsObject:e] && [list containsObject:e]) { [list removeObject:e]; changed = YES; }
                prefs[listKey] = list;
            }
            if (changed) { stands = AsMobile(^BOOL{ return [prefs writeToFile:@CHOICYPREFS atomically:YES]; }); notify_post("com.opa334.choicyprefs/ReloadPrefs"); ELog(@"removal: our Choicy entries for the lines taken out"); }
        }
        if (stands) AsMobile(^BOOL{ return unlink(LINERECORD) == 0; });   // (not written, a full disk: the next version still knows them as ours)
    }
    GiveBackAll(@"MacStatusBar&Dock removed");
    {   // (the postrm takes the copy of a Desktop Picture out of Photos along; the setting that names it stayed, and after a new install the desktop was empty and
        //  nothing was ticked in Settings, rest-2. A picture of iPadOS's own or of the user's folder stays chosen)
        NSString *own = @"com.besiktasliseba.macstatusbar";
        CFPreferencesSynchronize((__bridge CFStringRef)own, CFSTR("mobile"), kCFPreferencesAnyHost);
        NSString *path = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("desktopWallpaperPath"), (__bridge CFStringRef)own, CFSTR("mobile"), kCFPreferencesAnyHost));
        if ([path isKindOfClass:[NSString class]] && [path.lastPathComponent hasPrefix:@"MacStatusBarAndDock-DesktopPicture-"])
            for (NSString *k in @[@"desktopWallpaper", @"desktopWallpaperPath", @"desktopWallpaperDarkPath"]) WriteMobilePrefsKey(own, k, nil, NO);
    }
    {   // (2 hours lowered at a switch-off before: not given back after a removal -- nothing of ours keeps it any more)
        CFPreferencesSynchronize(CFSTR(MS_AUTOLOCK_DOMAIN), CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPropertyListRef r = CFPreferencesCopyValue(CFSTR(MS_AUTOLOCK_RECORD), CFSTR(MS_AUTOLOCK_DOMAIN), CFSTR("mobile"), kCFPreferencesAnyHost);
        if (r) { CFRelease(r); WriteMobilePrefsKey(@MS_AUTOLOCK_DOMAIN, @MS_AUTOLOCK_RECORD, nil, NO); ELog(@"removal: the Auto-Lock lowered at a switch-off is not given back (removed)"); }
    }
    // The crash guard's state goes with its record (the postrm deletes the record files): a reinstall must never come back in safe mode, or with a
    // footer about a part "turned off", with nothing left to explain it. The user's own settings stay (as usual on removal).
    CFStringRef gd = CFSTR(MSBD_GATE_DOMAIN);
    CFPreferencesSetValue(CFSTR(MSBD_SAFE_KEY), NULL, gd, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSetValue(CFSTR("crashGuardAction"), NULL, gd, CFSTR("mobile"), kCFPreferencesAnyHost);   // (MSBD_GUARD_ACTION_KEY, CrashGuard.h)
    // "Enable Anyway" (untested iPadOS) goes too: it is an at-your-own-risk choice for this install, and the guard may have turned it off itself
    // (its record, which explained that, is gone): a reinstall asks again instead of coming back half-decided.
    CFPreferencesSetValue(CFSTR(MSBD_GATE_KEY), NULL, gd, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPreferencesSynchronize(gd, CFSTR("mobile"), kCFPreferencesAnyHost);
    ELog(@"removal: the crash guard's safe mode and note, and Enable Anyway, cleared");
    {   // Number of Recent Apps "None" switched Apple's own "Show Suggested and Recent Apps in Dock" off (DMRootListController.m): given back
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.dockmagnification"), CFSTR("mobile"), kCFPreferencesAnyHost);
        CFPropertyListRef n = CFPreferencesCopyValue(CFSTR("dockRecentsCount"), CFSTR("com.besiktasliseba.dockmagnification"), CFSTR("mobile"), kCFPreferencesAnyHost);
        BOOL none = n && CFGetTypeID(n) == CFNumberGetTypeID() && [(__bridge NSNumber *)n integerValue] == 0;
        if (n) CFRelease(n);
        if (none && WriteMobilePrefsKey(@"com.apple.springboard", @"SBRecentsEnabled", nil, NO)) ELog(@"removal: Apple's recent apps in the Dock back to its default (on)");
    }
    if (TweakFolderIsSane()) for (NSString *line in OurLines()) {
        NSString *d = [NSString stringWithFormat:@TWEAKDIR "/%@.disabled", line];
        if (IsRegular(d) && unlink(d.fileSystemRepresentation) == 0) ELog(@"removal: %@.disabled removed", line);
    }
}

// ---- 5. a connected drive ejected for Finder (1.7.3) ---------------------------------------------------------------------------------------------
// Finder (SpringBoard) can't start the eject helper itself on iPadOS 18 -- its posix_spawn of anything under /var/jb is refused (EPERM, 1.7.2 item
// 21) -- so it asks this launchd job, on every version: one path. The channel and its rules are common/DriveEject.h. Here: the request read from our
// own preferences (as mobile's, through cfprefsd, like Settings' requests above) and taken away at once; the volume folder checked against the
// kernel's mount table; msbdeject run with that one argument and a time limit, one eject at a time on a queue of its own (the main queue keeps
// watching meanwhile); its line written with the request's id into the root-owned answer file, and Finder told. Our pid is published
// (kMSBDEjectHelperState): Finder knows the helper is there before it asks, and says so when it is not.
static dispatch_queue_t gEjectQueue;
static BOOL gEjectAgain = NO;   // (a request posted while one ran: read when that one is done -- the request in the preferences is always the latest)
static void EjectWriteAnswer(NSString *rid, NSString *line) {
    mkdir(ESTATEDIR, 0755);
    NSData *d = MSBDEjectAnswerData(rid, line);
    char tmp[] = ESTATEDIR "/.eject-answer.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) { dispatch_async(dispatch_get_main_queue(), ^{ ELog(@"eject: the answer could not be written (%s)", strerror(errno)); }); return; }
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length;
    fchmod(fd, 0644);   // (Finder reads it: root's file, in root's folder -- only an answer of ours is taken, with the request's id)
    close(fd);
    if (!ok || rename(tmp, kMSBDEjectAnswerFile) != 0) { unlink(tmp); dispatch_async(dispatch_get_main_queue(), ^{ ELog(@"eject: the answer could not be written"); }); return; }
    notify_post(kMSBDEjectAnswerName);
}
#if DEBUG
// Tests: with the ROOT-owned flag ESTATEDIR/eject-dryrun (mobile can't make it), msbdeject only checks (--check) and nothing is ejected -- the whole
// way through this job, on a real drive too (KT's drive stays in); for the debug fake drive it checks a fixed folder instead (below).
static BOOL EjectDryRun(void) { struct stat st; return lstat(ESTATEDIR "/eject-dryrun", &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0; }
#else
static BOOL EjectDryRun(void) { return NO; }
#endif
static void EjectRequest(NSString *why) {
    if (gEjectBusy) { gEjectAgain = YES; return; }
    StartOverIfPrefsDaemonRestarted(kWorkEject);
    gPendingWork &= ~kWorkEject;
    BOOL old = NO; NSDictionary *v = Asked(kMSBDAskEject, CFSTR(kMSBDEjectRequestKey), &old);
    if (!v) return;   // (nothing asked: a repeated or spoofed post)
    NSString *rid = nil, *vol = nil, *bad = nil;
    BOOL good = MSBDEjectRequestFrom(v, [[NSDate date] timeIntervalSince1970], &rid, &vol, &bad);
    if (good && old) { good = NO; bad = @MSBDAskedOldLine; }
    if (!rid) { ELog(@"eject (%@): a request that isn't one of Finder's -- ignored", why); return; }
    BOOL dry = EjectDryRun();
    if (!good && !dry) { ELog(@"eject (%@): refused -- %@", why, bad); EjectWriteAnswer(rid, [@"refused: " stringByAppendingString:bad]); return; }
    gEjectBusy = 1;
    SIDSEjectBegins();
    dispatch_async(gEjectQueue, ^{
        @autoreleasepool {
            NSString *from = nil, *no = bad, *line = nil;
            NSString *mp = good ? MSBDEjectVolumeAt(vol.fileSystemRepresentation, &from, &no) : nil;   // (the kernel's spelling of the mount point, checked)
            if (!mp && !dry) line = [@"refused: " stringByAppendingString:no ?: @"it isn't a connected drive"];
            else {   // (a debug test run for a folder that is no drive -- the debug fake drive --: the refusal stands, and msbdeject still runs once, on a
                     //  fixed folder it refuses too: its run from this job is proven without a real drive. Never another argument than these two.)
                const char *arg = mp ? mp.fileSystemRepresentation : "/var/mobile";
                char *args[] = { "msbdeject", dry ? "--check" : (char *)arg, dry ? (char *)arg : NULL, NULL };
                NSData *out = nil; int status = -1; BOOL late = NO;
                SIDSEjectWait();
                int rc = MSBDRunHelperTimed(kMSBDEjectHelperPath, args, kMSBDEjectHelperTimeout, &out, &status, &late);
                line = MSBDEjectHelperAnswer(rc, out, late);
                if (dry) line = [NSString stringWithFormat:@"error: test run, nothing was ejected -- %@%@", mp ? @"" : [NSString stringWithFormat:@"%@; msbdeject ran: ", no ?: @"not a drive"], line];
            }
            EjectWriteAnswer(rid, line);
            dispatch_async(dispatch_get_main_queue(), ^{
                ELog(@"eject (%@): %@ (%@) -> %@", why, mp ?: vol, from ?: @"-", line);
                gEjectBusy = 0;
                SIDSEjectEnded();
                if (gEjectAgain) { gEjectAgain = NO; EjectRequest(@"a request that came meanwhile"); }   // (it starts over first itself where one waited)
                else StartOverIfPrefsDaemonRestarted(0);   // (a start-over that waited for the eject: now, with what was asked meanwhile)
            });
        }
    });
}

// ---- 5a. an archive for Finder (common/ArchiveRule.h, archivehelper/) -------------------------------------------------------------------------
// Unpacking and making archives is done by msbdarchive, a process of its own that SpringBoard can't start (section 5 says why). Finder puts an id into
// the request's place (Asked.h) and posts; here it is taken and, when it is an id and not old, handed to msbdarchive as its one argument. msbdarchive
// starts itself once more and returns at once; the second one gives up root before it does anything, and gets its work from Finder over a socket.
static void ArchiveRequest(NSString *why) {
    BOOL old = NO; NSDictionary *v = Asked(kMSBDAskArchive, NULL, &old);   // (never asked through the settings: there is no version before)
    if (!v) return;
    NSString *rid = MSBDArchRequestFrom(v, [[NSDate date] timeIntervalSince1970]);
    if (!rid) { ELog(@"archive (%@): a request that isn't one of Finder's, or too old -- ignored", why); return; }
    if (gArchiveBusy >= 8) { ELog(@"archive (%@): 8 starts are waiting -- this one is not taken", why); return; }   // (Finder asks one at a time)
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("msbd.archive", DISPATCH_QUEUE_SERIAL); });
    gArchiveBusy++;
    dispatch_async(q, ^{
        @autoreleasepool {
            char *args[] = { "msbdarchive", (char *)rid.UTF8String, NULL };
            NSData *out = nil; int status = -1; BOOL late = NO;
            int rc = MSBDRunHelperTimed(kMSBDArchiveHelperPath, args, 10.0, &out, &status, &late);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (rc || status || late) ELog(@"archive (%@): msbdarchive did not start (%d, %d%@)", why, rc, status, late ? @", too late" : @"");
                if (--gArchiveBusy == 0) StartOverIfPrefsDaemonRestarted(0);   // (one that waited for this)
            });
        }
    });
}

// ---- 5b. Install Anyway for Finder (1.9.4; common/InstallAnyway.h, installanyway/) -----------------------------------------------------------------
// An app made for a newer iPadOS, or for other models: the user was told, and chose Install Anyway. Here: the request read and taken away at once;
// at the first one the part is copied into the tweak folder with installd's filter, and installd, once it has nothing to do, started again so it is
// loaded (never again for later ones); then the permit for that one app and version, for ten minutes at most, gone when Finder says the install has
// ended. A start mark found (the part did not get through a start) keeps all of it off until the switch in Settings is turned off and on. The switch
// off, a removal and a downgrade take everything of it out again. Nobody who never chooses Install Anyway has anything of ours in installd.
#define INSTALLD "/usr/libexec/installd"
#define PARTSDIR "/var/jb/usr/lib/MacStatusBarAndDock"
static dispatch_queue_t gInstallQueue;
static BOOL gInstallAgain = NO;
static unsigned gInstallPermits = 0;   // (main queue: the last permit's number, so an older one's end leaves a newer one alone)
static const char *const gInstallMarks[2] = { MSBD_IA_MARK_DIR, MSBD_IA_MARK_DIR2 };
static void InstallWriteAnswer(NSString *rid, NSString *line) {
    mkdir(ESTATEDIR, 0755);
    NSData *d = MSBDEjectAnswerData(rid, line);
    char tmp[] = ESTATEDIR "/.install-anyway-answer.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) return;
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length;
    fchmod(fd, 0644); close(fd);
    if (!ok || rename(tmp, kMSBDInstallAnswerFile) != 0) { unlink(tmp); return; }
    notify_post(kMSBDInstallAnswerName);
}
static pid_t InstalldPid(uid_t *user) {
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0; pid_t found = 0;
    if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) return 0;
    len += len / 8;
    struct kinfo_proc *procs = malloc(len);
    if (!procs || sysctl(mib, 4, procs, &len, NULL, 0) != 0) { free(procs); return 0; }
    for (size_t i = 0; i < len / sizeof *procs && !found; i++) {
        char path[1024];
        if (procs[i].kp_proc.p_pid <= 1 || strncmp(procs[i].kp_proc.p_comm, "installd", sizeof procs[i].kp_proc.p_comm) != 0) continue;
        if (proc_pidpath(procs[i].kp_proc.p_pid, path, sizeof path) <= 0 || strcmp(path, INSTALLD) != 0) continue;
        found = procs[i].kp_proc.p_pid; if (user) *user = procs[i].kp_eproc.e_pcred.p_ruid;
    }
    free(procs);
    return found;
}
// installd's work so far (processor time and bytes read and written), to see whether it is installing something; NO when it can't be told.
static BOOL InstalldWork(pid_t pid, uint64_t *work) {
    struct rusage_info_v2 r; memset(&r, 0, sizeof r);
    if (proc_pid_rusage(pid, RUSAGE_INFO_V2, &r) != 0) return NO;
    *work = r.ri_user_time + r.ri_system_time + r.ri_diskio_bytesread + r.ri_diskio_byteswritten;
    return YES;
}
static BOOL InstalldIdle(pid_t pid) {   // three quiet seconds in a row, looked for during kMSBDInstallIdleWait
    int quiet = 0; uint64_t before = 0, now = 0;
    if (!InstalldWork(pid, &before)) return kill(pid, 0) != 0;
    for (int i = 0; i < (int)kMSBDInstallIdleWait && quiet < 3; i++) {
        sleep(1);
        if (!InstalldWork(pid, &now)) return kill(pid, 0) != 0;   // (it ended by itself: nothing under way)
        quiet = now - before < 100000 ? quiet + 1 : 0;
        before = now;
    }
    return quiet >= 3;
}
static int InstallPartState(pid_t *pid) {   // what the part said last, and from which installd
    int t = 0; uint64_t v = 0;
    if (notify_register_check(MSBD_IA_STATE, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &v); notify_cancel(t); }
    *pid = (pid_t)(v >> 8);
    return (int)(v & 0xff);
}
// The folder installd keeps the start mark in: its own user's. Never through a link; mobile owns the folder above.
static void InstallMarkFolder(uid_t user) {
    mkdir(MSBD_IA_MARK_DIR, 0755);
    int fd = open(MSBD_IA_MARK_DIR, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return;
    fchown(fd, user, user); fchmod(fd, 0755); close(fd);
}
static void InstallPartOut(NSString *why) {
    BOOL there = MSBDInstallPartInPlace(@TWEAKDIR);
    unlink(MSBD_IA_PERMIT);
    MSBDInstallPartRemove(@TWEAKDIR);
    MSBDInstallMarksRemove(gInstallMarks, 2);
    rmdir(MSBD_IA_MARK_DIR);
    if (there) ELog(@"install anyway: taken out of installd (%@); the one running keeps it, without a permit, until it ends by itself", why);
}
// The part in installd and up: "ok", or why not. Off the main queue.
static NSString *InstallPartReady(void) {
    if (MSBDIAMarkFound(gInstallMarks, 2)) { MSBDInstallPartRemove(@TWEAKDIR); return @"off: the part did not get through its last start"; }
    if (!TweakFolderIsSane()) return @"error: the tweak folder is not as expected";
    uid_t user = 33;   // (_installd's, on every iPadOS so far; its own process says it where one runs)
    struct passwd *pw = getpwnam("_installd"); if (pw) user = pw->pw_uid;
    pid_t pid = InstalldPid(&user), said = 0; int state = InstallPartState(&said);
    if (MSBDInstallPartCurrent(@PARTSDIR, @TWEAKDIR) && (!pid || (pid == said && state == MSBD_IA_UP))) return @"ok";   // (not running: the next start loads it)
    if (pid && !InstalldIdle(pid)) return @"busy: an install is under way";
    InstallMarkFolder(user);
    if (!MSBDInstallPartPut(@PARTSDIR, @TWEAKDIR)) { MSBDInstallPartRemove(@TWEAKDIR); return @"error: the part could not be copied"; }
    pid_t old = InstalldPid(NULL);
    if (old) { kill(old, SIGTERM); for (int i = 0; i < 50 && InstalldPid(NULL) == old; i++) usleep(100000); }
    char *start[] = { LAUNCHCTL, "kickstart", "system/com.apple.mobile.installd", NULL };
    int rc = run(start);
    BOOL news = NO;
    for (int i = 0; i < (int)(kMSBDInstallUpWait * 10) && !news; i++) {
        usleep(100000);
        pid_t before = said;
        state = InstallPartState(&said);
        news = said && said != old && (said != before || state != MSBD_IA_UP || kill(said, 0) == 0);
        if (rc != 0 && i > 20 && !InstalldPid(NULL)) break;   // (it could not be started from here: it starts with the install, and loads the part then)
    }
    if (MSBDIAMarkFound(gInstallMarks, 2)) { MSBDInstallPartRemove(@TWEAKDIR); return @"off: the part did not get through its start"; }
    if (news && state == MSBD_IA_UP) return @"ok";
    if (!news && rc != 0 && !InstalldPid(NULL)) return @"ok: loaded with the next start";
    MSBDInstallPartRemove(@TWEAKDIR);   // (nothing of ours stays where it does nothing)
    return [NSString stringWithFormat:@"error: the part is not up in installd (%d)", news ? state : 0];
}
static BOOL InstallPermit(NSString *app, NSString *version) {
    char text[512], tmp[] = ESTATEDIR "/.install-anyway.XXXXXX";
    int n = MSBDIAPermitText(text, sizeof text, app.UTF8String, version.UTF8String, time(NULL) + MSBD_IA_PERMIT_SECONDS);
    mkdir(ESTATEDIR, 0755);
    int fd = n ? mkstemp(tmp) : -1;
    if (fd < 0) return NO;
    BOOL ok = write(fd, text, (size_t)n) == n;
    fchmod(fd, 0644); close(fd);
    if (!ok || rename(tmp, MSBD_IA_PERMIT) != 0) { unlink(tmp); return NO; }
    return YES;
}
static BOOL InstallSwitchOn(void) {   // (off for good in a build that does not offer it: every request refused, a part from another build taken out)
    if (!MSBD_INSTALL_ANYWAY_SHIPPED) return NO;
    CFStringRef d = CFSTR("com.besiktasliseba.macstatusbar");
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDInstallSwitchKey), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL off = v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue((CFBooleanRef)v);
    if (v) CFRelease(v);
    return !off;
}
static void InstallSwitchLook(NSString *why) {   // (Finder's settings changed: the switch off takes the part out)
    if (gInstallBusy) return;   // (looked at again when that request is done)
    StartOverIfPrefsDaemonRestarted(0);
    if (!InstallSwitchOn()) InstallPartOut(why);
}
static void InstallAnywayRequest(NSString *why) {
    if (gInstallBusy) { gInstallAgain = YES; return; }
    StartOverIfPrefsDaemonRestarted(kWorkInstall);
    gPendingWork &= ~kWorkInstall;
    BOOL old = NO; NSDictionary *v = Asked(kMSBDAskInstall, CFSTR(kMSBDInstallRequestKey), &old);
    if (!v) return;   // (nothing asked: a repeated or spoofed post)
    NSString *rid = nil, *op = nil, *app = nil, *version = nil, *bad = nil;
    BOOL good = MSBDInstallRequestFrom(v, [[NSDate date] timeIntervalSince1970], &rid, &op, &app, &version, &bad);
    if (good && old) { good = NO; bad = @"no helper: " MSBDAskedOldLine; }   // (the words Finder of the version before has for it)
    if (!rid) { ELog(@"install anyway (%@): a request that isn't one of Finder's -- ignored", why); return; }
    if (!good) { ELog(@"install anyway (%@): refused -- %@", why, bad); InstallWriteAnswer(rid, [@"error: " stringByAppendingString:bad]); return; }
    if ([op isEqualToString:@"done"]) { gInstallPermits++; unlink(MSBD_IA_PERMIT); InstallWriteAnswer(rid, @"ok"); return; }
    if (!InstallSwitchOn()) { InstallWriteAnswer(rid, @"error: Install Anyway is off"); return; }
    gInstallBusy = 1;
    dispatch_async(gInstallQueue, ^{ @autoreleasepool {
        unlink(MSBD_IA_PERMIT);
        NSString *line = InstallPartReady();
        if ([line hasPrefix:@"ok"] && !InstallPermit(app, version)) line = @"error: the permit could not be written";
        dispatch_async(dispatch_get_main_queue(), ^{
            unsigned mine = ++gInstallPermits;   // (before Finder hears of it: its "done" comes after)
            if ([line hasPrefix:@"ok"]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)MSBD_IA_PERMIT_SECONDS * (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (mine == gInstallPermits) unlink(MSBD_IA_PERMIT); });
            ELog(@"install anyway (%@): %@", why, line);
            InstallWriteAnswer(rid, line);
            gInstallBusy = 0;
            InstallSwitchLook(@"switched off meanwhile");
            if (gInstallAgain) { gInstallAgain = NO; InstallAnywayRequest(@"a request that came meanwhile"); }
            else StartOverIfPrefsDaemonRestarted(0);
        });
    } });
}
// The helper's start (an install of the package too): a permit from before is gone (not where this process only started over: that install goes on),
// a part in place is this package's or none. installd is left be.
static void InstallAnywayAtStart(BOOL again) {
    if (!again) unlink(MSBD_IA_PERMIT);
    if (!MSBDInstallPartInPlace(@TWEAKDIR)) return;
    if (!InstallSwitchOn()) InstallPartOut(@"switched off");
    else if (!MSBDInstallPartCurrent(@PARTSDIR, @TWEAKDIR) && !(TweakFolderIsSane() && MSBDInstallPartPut(@PARTSDIR, @TWEAKDIR))) InstallPartOut(@"this package has none, or it could not be renewed");
}

// ---- 6. iCleaner in Finder (1.8.5) ---------------------------------------------------------------------------------------------------------------
// Finder's iCleaner panel asks for a clean (common/ICleaner.h has the channel and its rules); this job runs the official iCleaner Pro's own command
// line -- exactly `iCleaner -clean -printresults`, with the user's own iCleaner settings -- one clean at a time, and answers with the space freed.
// It is never stopped (kMSBDICleanTimeout 0): a clean may be removing packages through dpkg, and a kill halfway could leave dpkg half-configured;
// Finder stops waiting on its own (kMSBDICleanWait). Only the official package (com.exile90.icleanerpro), only its own binary: a regular file of root's, at
// the path its package lists. Nothing else is ever run from here for it, and nothing of iCleaner's is changed.
// The request is read here (mobile's settings, read anew after a cfprefsd restart: section 1); the clean runs in a process of its own (this helper
// again, --iclean-run, ICleanRun), which checks iCleaner, runs it, writes the answer and logs it. This process only waits for it, on a queue of its
// own: it can start over meanwhile and the clean is still answered (audit L80 and its review, section 1).
static dispatch_queue_t gICleanQueue;
static BOOL gICleanAgain = NO;   // (a request posted while a clean ran: read when that one is done. gICleanBusy and gICleanPid are with the start-over, section 1)
static void ICleanWriteAnswer(NSString *rid, NSString *line) {   // (on a main thread: this process's for a refusal, the clean's process for its answer)
    mkdir(ESTATEDIR, 0755);
    NSData *d = MSBDEjectAnswerData(rid, line);
    char tmp[] = ESTATEDIR "/.iclean-answer.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) { ELog(@"iclean: the answer could not be written (%s)", strerror(errno)); return; }
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length;
    fchmod(fd, 0644);
    close(fd);
    if (!ok || rename(tmp, kMSBDICleanAnswerFile) != 0) { unlink(tmp); ELog(@"iclean: the answer could not be written"); return; }
    notify_post(kMSBDICleanAnswerName);
}
// The official iCleaner Pro is installed and the binary is its own: listed in its package's file list, a regular file (not a link) of root's.
static NSString *ICleanUnusable(void) {
    if (!MSBDPackageOnDisk(DpkgStatus(), kMSBDICleanPackage)) return @"iCleaner Pro isn’t installed";
    NSString *list = [NSString stringWithContentsOfFile:[NSString stringWithFormat:@"/var/jb/var/lib/dpkg/info/%@.list", kMSBDICleanPackage] encoding:NSUTF8StringEncoding error:nil];
    if (![[list componentsSeparatedByString:@"\n"] containsObject:@kMSBDICleanBinary]) return @"iCleaner Pro’s program isn’t where its package puts it";
    struct stat st;
    if (lstat(kMSBDICleanBinary, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0) return @"iCleaner Pro’s program isn’t where its package puts it";
    return nil;
}
#if DEBUG
// Tests: with the ROOT-owned flag ESTATEDIR/iclean-dryrun (mobile can't make it), iCleaner is NOT run: the flag's own text is taken as its printed
// results after 3 s (the panel's waiting, its result and its errors, without cleaning the test iPad). Debug builds only.
static NSData *ICleanDryRunOutput(void) {
    struct stat st;
    if (lstat(ESTATEDIR "/iclean-dryrun", &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 4096) return nil;
    return [NSData dataWithContentsOfFile:@ESTATEDIR "/iclean-dryrun"] ?: [NSData data];
}
#else
static NSData *ICleanDryRunOutput(void) { return nil; }
#endif
// The clean's own process (sshtoggled --iclean-run <id> <why>, started by ICleanRequest with nothing of this helper's open but /dev/null on 0-2):
// the checks, the run, the answer and its log line. It reads no preferences.
static int ICleanRun(const char *rid, const char *why) {
    NSString *r = rid ? [NSString stringWithUTF8String:rid] : nil, *w = (why ? [NSString stringWithUTF8String:why] : nil) ?: @"?";
    if (!MSBDEjectIsRequestID(r)) return 2;
    NSData *dry = ICleanDryRunOutput();
    NSString *no = dry ? nil : ICleanUnusable();
    if (no) { ELog(@"iclean (%@): refused -- %@", w, no); ICleanWriteAnswer(r, [@"error: " stringByAppendingString:no]); return 0; }
    NSString *line = nil;
    if (dry) { sleep(3); line = MSBDICleanAnswerFromOutput(0, dry, NO, 0); line = [line hasPrefix:@"ok "] ? [line stringByAppendingString:@" test=1"] : line; }
    else {
        char *args[] = { "iCleaner", "-clean", "-printresults", NULL };
        NSData *out = nil; int status = -1; BOOL late = NO;
        int rc = MSBDRunHelperTimed(kMSBDICleanBinary, args, kMSBDICleanTimeout, &out, &status, &late);
        line = MSBDICleanAnswerFromOutput(rc, out, late, status);
    }
    ICleanWriteAnswer(r, line);
    ELog(@"iclean (%@)%@: %@", w, dry ? @" (test run: iCleaner not run)" : @"", line);
    return 0;
}
static void ICleanRequest(NSString *why);
static void ICleanWatch(pid_t pid) {   // (the clean's process, waited for on the clean's queue; then a request that came meanwhile)
    gICleanBusy = 1; gICleanPid = pid;
    dispatch_async(gICleanQueue, ^{
        int st = 0; pid_t w;
        do { w = waitpid(pid, &st, 0); } while (w < 0 && errno == EINTR);
        gICleanPid = 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (w == pid && !(WIFEXITED(st) && WEXITSTATUS(st) == 0)) ELog(@"iclean: the clean's process %d ended without finishing (wait status %d)", (int)pid, st);
            gICleanBusy = 0;
            if (gICleanAgain) { gICleanAgain = NO; ICleanRequest(@"a request that came meanwhile"); }
        });
    });
}
// (--resume <what> --iclean-running <pid>: a clean was under way when the process before this one started over. Its process goes on and is still
//  this process's child -- an exec keeps the pid --: waited for here, so a request meanwhile waits for it, one clean at a time. Not a child of this
//  process -- it ended and was waited for before the start-over --: waitpid says so at once, and nothing waits)
static void ICleanCarriedOver(int argc, char **argv) {
    if (argc < 5 || strcmp(argv[1], "--resume") != 0 || strcmp(argv[3], "--iclean-running") != 0) return;
    char *end = NULL; long pid = strtol(argv[4], &end, 10);
    if (!end || *end || pid <= 0 || pid > INT_MAX) return;
    ELog(@"iclean: the clean under way before starting over goes on in its own process (%ld) -- waited for here", pid);
    ICleanWatch((pid_t)pid);
}
static void ICleanRequest(NSString *why) {
    if (gICleanBusy) { gICleanAgain = YES; return; }
    StartOverIfPrefsDaemonRestarted(kWorkIClean);   // (cfprefsd restarted: the request is read by the fresh process, --resume iclean -- this one may not see it)
    gPendingWork &= ~kWorkIClean;
    BOOL old = NO; NSDictionary *v = Asked(kMSBDAskIClean, CFSTR(kMSBDICleanRequestKey), &old);
    if (!v) return;   // (nothing asked: a repeated or spoofed post)
    NSString *rid = nil, *bad = nil;
    BOOL good = MSBDICleanRequestFrom(v, [[NSDate date] timeIntervalSince1970], &rid, &bad);
    if (good && old) { good = NO; bad = @MSBDAskedOldLine; }
    if (!rid) { ELog(@"iclean (%@): a request that isn't one of Finder's -- ignored", why); return; }
    if (!good) { ELog(@"iclean (%@): refused -- %@", why, bad); ICleanWriteAnswer(rid, [@"error: " stringByAppendingString:bad]); return; }
    // (the clean in its own process, ICleanRun: it answers by itself, also when this one starts over meanwhile; it gets none of this process's
    //  descriptors -- an eject's pipe among them would make that eject wait for the clean, as in the 1.7.0 review -- and no signal blocked)
    char *args[] = { gSelfPath, "--iclean-run", (char *)rid.UTF8String, (char *)why.UTF8String, NULL };
    posix_spawnattr_t at; posix_spawnattr_init(&at);
    posix_spawnattr_setflags(&at, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK);
    sigset_t none; sigemptyset(&none); posix_spawnattr_setsigmask(&at, &none);
    posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_addopen(&fa, 1, "/dev/null", O_WRONLY, 0);
    posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
    pid_t pid = 0;
    int rc = posix_spawn(&pid, gSelfPath, &fa, &at, args, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    if (rc != 0) { NSString *line = MSBDICleanAnswerFromOutput(rc, nil, NO, 0); ELog(@"iclean (%@): %@ -- the clean's process could not start (%s)", why, line, strerror(rc)); ICleanWriteAnswer(rid, line); return; }
    ICleanWatch(pid);
}

#if DEBUG
// --dry-run-engines <status file> [--old]: the engine choice the postinst would make with that dpkg status text (the real preferences, Choicy's
// settings and the tweak folder are read; nothing is written) -- an engine "unpacked" in it is the same Sileo run as ours (M-1).
static void DryRunEngines(const char *statusPath, BOOL oldRule) {
    gDryOldRule = oldRule;
    NSString *status = [NSString stringWithContentsOfFile:@(statusPath) encoding:NSUTF8StringEncoding error:nil] ?: @"";
    BOOL windowing = YES, picked = NO;
    NSString *chosen = EngineToKeep(status, &windowing, &picked);
    if (!windowing) chosen = nil;
    NSDictionary *libs = EngineLibs(), *pkgs = EnginePackage();
    NSMutableArray *deny = [NSMutableArray array], *notInstalled = [NSMutableArray array];
    for (NSString *e in libs) if (![e isEqualToString:chosen]) [MSBDPackageOnDisk(status, pkgs[e]) ? deny : notInstalled addObjectsFromArray:libs[e]];
    printf("dry run (%s rule): Choicy %s, windowing %d, engine kept loading: %s (picked %d), kept from loading: %s, counted as not installed: %s\n", oldRule ? "the old" : "the 1.4.1",
        ChoicyInstalled(status) ? "on the device" : "not counted", windowing, (chosen ?: @"none").UTF8String, picked,
        [deny componentsJoinedByString:@" "].UTF8String, [notInstalled componentsJoinedByString:@" "].UTF8String);
    NSString *bsc = nil;   // (Control Center Style, 1.8.0: the same decision for BigSurCenter)
    int style = ChosenCCStyle(status, &bsc);
    printf("dry run: Control Center Style %s (stored %s), BigSurCenter %s%s\n", MSBDCCStyleName(style), MSBDCCStyleValue(MSBDCCStyleStoredFor(CFSTR("mobile"))) ?: "never set",
        bsc ? [NSString stringWithFormat:@"installed (%@), ", bsc].UTF8String : "not installed", bsc ? (MSBDCCStyleLoadsBigSurCenter(style) ? "kept loading" : "kept from loading") : "");
    NSString *destra = nil;   // (Banner Style, 1.8.0: the same decision for Destra)
    int banners = ChosenBannerStyle(status, &destra), legacy = MSBDBannerLegacyFor(CFSTR("mobile"));
    printf("dry run: Banner Style %s (stored %s, old switch %s), Destra %s%s\n", MSBDBannerStyleName(banners), MSBDBannerStyleValue(MSBDBannerStyleStoredFor(CFSTR("mobile"))) ?: "never set",
        legacy == kMSBDBannerNone ? "never set" : legacy == kMSBDBannerMac ? "on" : "off",
        destra ? [NSString stringWithFormat:@"installed (%@, its own switch %s), ", destra, MSBDDestraOwnOn() ? "on" : "off"].UTF8String : "not installed",
        destra ? (MSBDBannerLoadsDestra(banners) ? "kept loading" : "kept from loading") : "");
    gDryOldRule = NO;
}
#endif
// ---- 7. the Charge Limit's job (chargehelper/, 1.8.6) --------------------------------------------------------------------------------------------
// The job runs only while a Charge Limit or Run on Power Adapter is set: it ends by itself when neither is (chargehelper/main.m EndIdle), and
// launchd restarts it only after a crash. Settings, as mobile, can't start a root job; this helper does, when the settings say one of the two
// is set. A start of a running job is nothing to launchd, so no need to know whether it runs.
static BOOL ChargeJobWanted(void) {
    CFStringRef d = CFSTR(MSBD_CHARGE_DOMAIN);
    CFPreferencesSynchronize(d, CFSTR("mobile"), kCFPreferencesAnyHost);
    BOOL want = NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_LIMIT_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); want = MSBDChargeLimitOn(MSBDChargeLimitFromPref(n)); }
    if (v) CFRelease(v);
#if DEBUG
    v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_TEST_LIMIT_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); if (MSBDChargeTestLimit(n)) want = YES; }
    if (v) CFRelease(v);
#endif
    v = CFPreferencesCopyValue(CFSTR(MSBD_CHARGE_ADAPTER_KEY), d, CFSTR("mobile"), kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)v)) want = YES;
    if (v) CFRelease(v);
    return want;
}
static void ChargeJobKick(NSString *why) {
    StartOverIfPrefsDaemonRestarted(0);
    BOOL want = ChargeJobWanted();
    static int wasWanted = -1;
    BOOL turnedOff = wasWanted == 1 && !want;
    wasWanted = want ? 1 : 0;
    uint64_t state = 0; int stTok = 0;
    if (!want && notify_register_check(MSBD_CHARGE_STATE, &stTok) == NOTIFY_STATUS_OK) { notify_get_state(stTok, &state); notify_cancel(stTok); }
    if (!want && !turnedOff && !state) return;
    char *argv[] = { LAUNCHCTL, "start", "com.besiktasliseba.chargelimit", NULL };
    int rc = run(argv);
    if (rc != 0) ELog(@"%@: the Charge Limit's job could not be started (launchctl %d)", why, rc);
}

#if MSBD_WEBAPPS_SHIPPED
// ---- 8. Web Apps (1.9.0, F9 WA3; common/WebAppRecord.h, webapps/helper) -------------------------------------------------------------------------
// Settings > Web Apps asks (an add, a delete, the engine's Download Again, a look at what is there); the work is msbdwebapp's, root's tool next to
// this helper, in a process of its own that answers by itself (iClean's pattern, section 6): the request is read here, taken away at once, checked
// (MSBDWebAppRequestFrom) and handed over as the tool's arguments; nothing of the request is ever run as anything else. One run at a time here,
// and the tool keeps a lock of its own as well. Nothing at rest: no timer, no watcher; at the daemon's start the record is looked at (one file
// read) and the tool runs only when it lists web apps. Held (MSBD_WEBAPPS_SHIPPED 0): no note is listened to, nothing is run.
#define kWebAppTool "/var/jb/usr/libexec/msbdwebapp"
static dispatch_queue_t gWebAppQueue;
static volatile int gWebAppBusy = 0;
// Requests that came while the tool ran: each was taken from the preferences and checked (its age too) when it came, and waits here, in order,
// for the tool to be free (review 282 W6: one left in the preferences during a minutes-long download was refused afterwards as too old).
// (gWebAppWaiting is declared with the start-over, which answers them before an exec: 314)
#define kWebAppWaitingMax 8
static void WebAppWriteAnswer(NSString *rid, NSString *line) {   // (a refusal of this helper's own; the tool writes its own answers)
    NSString *to = MSBDWebAppAnswerPath(rid);   // (314 S5: the request's own answer file: never replaces another request's answer)
    if (!to) return;
    mkdir(ESTATEDIR, 0755);
    MSBDWebAppAnswersPrune(@ESTATEDIR, [[NSDate date] timeIntervalSince1970]);
    NSData *d = MSBDWebAppAnswerData(rid, line);
    char tmp[] = ESTATEDIR "/.webapp-answer-XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) { ELog(@"webapp: the answer could not be written (%s)", strerror(errno)); return; }
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length;
    fchmod(fd, 0644);
    close(fd);
    if (!ok || rename(tmp, to.fileSystemRepresentation) != 0) { unlink(tmp); ELog(@"webapp: the answer could not be written"); return; }
    notify_post(kMSBDWebAppAnswerName);
}
static void WebAppRequest(NSString *why);
static void LinksWatch(void);
static BOOL gLinksLook = NO;   // (a look at Reynard asked for while the tool ran)
static void LinksLookIn(double seconds);
// (1.9.5.2) The start check is due: a request lay there at the helper's start and the tool runs for it. It comes once, when no request waits any more:
// it was skipped, and a web engine that an update brings was fetched only at the helper's next start or by a tap.
static BOOL gWebAppStartDue = NO;
static void WebAppStartCheck(void);
// (356, RC 2; the RC 1 pass on 16.7.7, 316 D2/D3) This daemon is an adaptive launchd job (its plist names no ProcessType: launchctl print says
// "spawn type = adaptive (6)", base priority 4). A child it starts with no process type runs every thread at QoS background: measured on
// 16.7.7 from a launchd job of that type, QoS 9 on the child's main thread and on its queues; started as a standard daemon,
// QoS 33. The web app tool deletes a running app's files and writes Settings' sign of life every 3 s: in the background band both waited
// seconds under the load of a removal (the state's time 24.6 s late, "the helper did not answer"). So the tool starts as a standard daemon.
// (The process type is SPI, spawn_private.h; weak: missing, the tool starts as before.)
extern int posix_spawnattr_setprocesstype_np(posix_spawnattr_t *attr, const int type) __attribute__((weak_import));
#define kWebAppToolProcType 0x00000100   // (POSIX_SPAWN_PROC_TYPE_DAEMON_STANDARD)
// The tool with these arguments, in its own process (nothing of this one's open but /dev/null on 0-2, no signal blocked); waited for on the queue,
// then a request that came meanwhile. NO: it could not start (*err).
static BOOL WebAppSpawn(NSArray<NSString *> *args, int *err) {
    struct stat st;
    if (lstat(kWebAppTool, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || (st.st_mode & (S_IWGRP | S_IWOTH))) { if (err) *err = ENOENT; return NO; }
    NSUInteger n = args.count;
    char **argv = calloc(n + 2, sizeof(char *));
    argv[0] = "msbdwebapp";
    for (NSUInteger i = 0; i < n; i++) argv[i + 1] = (char *)args[i].UTF8String;
    posix_spawnattr_t at; posix_spawnattr_init(&at);
    posix_spawnattr_setflags(&at, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK);
    sigset_t none; sigemptyset(&none); posix_spawnattr_setsigmask(&at, &none);
    if (posix_spawnattr_setprocesstype_np) posix_spawnattr_setprocesstype_np(&at, kWebAppToolProcType);   // (356: not the background band)
    posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_addopen(&fa, 1, "/dev/null", O_WRONLY, 0);
    posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
    pid_t pid = 0;
    int rc = posix_spawn(&pid, kWebAppTool, &fa, &at, argv, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    free(argv);
    if (rc != 0) { if (err) *err = rc; return NO; }
    gWebAppBusy = 1;
    dispatch_async(gWebAppQueue, ^{
        int status = 0; pid_t w;
        do { w = waitpid(pid, &status, 0); } while (w < 0 && errno == EINTR);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (w == pid && WIFSIGNALED(status)) { ELog(@"webapp: the tool's process %d ended by signal %d", (int)pid, WTERMSIG(status)); gLinksLook = YES; }   // (it may have been turning Open Links in Reynard on or off: finished)
            gWebAppBusy = 0;
            while (gWebAppWaiting.count && !gWebAppBusy) {
                NSArray<NSString *> *next = gWebAppWaiting.firstObject;
                [gWebAppWaiting removeObjectAtIndex:0];
                int err = 0;
                if (!WebAppSpawn(next, &err)) { ELog(@"webapp: the tool could not start (%s)", strerror(err)); WebAppWriteAnswer(next[1], @"error: The web app tool of MacStatusBar&Dock is missing. Reinstall it."); }
                else ELog(@"webapp: %@ (waited) handed to the tool", next[2]);
            }
            if (gWebAppStartDue && !gWebAppBusy) { gWebAppStartDue = NO; WebAppStartCheck(); }
            LinksWatch();   // (the run may have turned Open Links in Reynard on or off)
            if (gLinksLook && !gWebAppBusy) LinksLookIn(0);
        });
    });
    return YES;
}
static void WebAppRequest(NSString *why) {
    if (!MSBD_WEBAPPS_SHIPPED) return;
    StartOverIfPrefsDaemonRestarted(kWorkWebApp);
    gPendingWork &= ~kWorkWebApp;
    BOOL old = NO; NSDictionary *v = Asked(kMSBDAskWebApp, CFSTR(kMSBDWebAppRequestKey), &old);
    if (!v) return;   // (nothing asked: a repeated or spoofed post)
    NSString *rid = nil, *verb = nil, *bad = nil;
    NSDictionary *a = nil;
    BOOL good = MSBDWebAppRequestFrom(v, [[NSDate date] timeIntervalSince1970], &rid, &verb, &a, &bad);
    if (good && old) { good = NO; bad = @MSBDAskedOldLine; }
    if (!rid) { ELog(@"webapp (%@): a request that isn't one of Settings' -- ignored", why); return; }
    if (!good) { ELog(@"webapp (%@): refused -- %@", why, bad); WebAppWriteAnswer(rid, [@"error: " stringByAppendingString:bad]); return; }
    NSArray *args = nil;
    if ([verb isEqualToString:@"add"]) args = @[@"--rid", rid, @"add", a[@"url"], a[@"name"]];
    else if ([verb isEqualToString:@"remove"]) args = @[@"--rid", rid, @"remove", a[@"app"]];
    else if ([verb isEqualToString:@"engine"]) args = @[@"--rid", rid, @"engine", a[@"do"]];
    else if ([verb isEqualToString:@"set"]) args = @[@"--rid", rid, @"set", a[@"app"], a[@"key"], a[@"value"]];   // (WA4: Keep Running, Block Trackers)
    else if ([verb isEqualToString:@"icon"]) args = @[@"--rid", rid, @"icon", a[@"app"], a[@"png"] ?: a[@"from"]];   // (WA6: a chosen picture, or the site's icon)
    else if ([verb isEqualToString:@"rename"]) args = @[@"--rid", rid, @"rename", a[@"app"], a[@"name"]];   // (307: Settings' Name row, the icon menus' Rename)
    else if ([verb isEqualToString:@"links"]) args = @[@"--rid", rid, @"links", a[@"do"]];   // (1.9.3: Open Links in Reynard's switch)
    else if ([verb isEqualToString:@"list"] || [verb isEqualToString:@"reconcile"] || [verb isEqualToString:@"probe"]) args = @[@"--rid", rid, verb];
    if (!args) { WebAppWriteAnswer(rid, @"error: That isn't part of this version."); return; }
    if (gWebAppBusy) {   // (the tool is running: this checked request waits its turn here, not in the preferences)
        if (!gWebAppWaiting) gWebAppWaiting = [NSMutableArray array];
        if (gWebAppWaiting.count >= kWebAppWaitingMax) { WebAppWriteAnswer(rid, @"error: MacStatusBar&Dock's helper is busy. Try again in a moment."); return; }
        [gWebAppWaiting addObject:args];
        ELog(@"webapp (%@): %@ waits for the tool (%lu waiting)", why, verb, (unsigned long)gWebAppWaiting.count);
        return;
    }
    int err = 0;
    if (!WebAppSpawn(args, &err)) { ELog(@"webapp (%@): the tool could not start (%s)", why, strerror(err)); WebAppWriteAnswer(rid, @"error: The web app tool of MacStatusBar&Dock is missing. Reinstall it."); return; }
    ELog(@"webapp (%@): %@ handed to the tool", why, verb);
}
// The daemon's start (boot, an install's restart): a run that stopped half way, an app removed by hand, Reynard changed while nothing looked --
// the tool's reconcile, without registering anything again (LaunchServices may not be up yet at boot). Only when the record lists web apps: with
// none, nothing runs (W10).
static void WebAppStartCheck(void) {
    if (!MSBD_WEBAPPS_SHIPPED) return;
    NSString *w = nil;
    NSDictionary *rec = MSBDWebAppRecordRead(kMSBDWebAppRecordFile, 0, &w);
    if (![rec[@"apps"] count]) return;
    int err = 0;
    if (!WebAppSpawn(@[@"reconcile-start"], &err)) ELog(@"webapp: the start check could not run (%s)", strerror(err));
}
// Open Links in Reynard (1.9.3, brief 452; common/ReynardLinks.h). TrollStore takes Reynard's http and https claims away at every update: while the
// option is on (its record, root's file) this daemon hears from the kernel when Reynard's folders change (common/ReynardLinksWatch.h) and, once they
// are quiet, compares Reynard's Info.plist with the record, two small files; the tool runs only when they differ. Off (the default): nothing is
// watched and nothing of this runs, only the record is looked for at the start and after a run of the tool.
#define kLinksAppsFolder @"/var/containers/Bundle/Application"
static int gLinksRuns = 0;   // (runs of the tool since the last change: a record that cannot be written must not make this go round for ever)
static BOOL gLinksOn = NO;
static NSData *LinksInstalled(void) {   // (the installed Reynard's Info.plist, or nil)
    NSString *base = kLinksAppsFolder;
    for (NSString *u in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:base error:nil] ?: @[]) {
        NSString *p = [NSString stringWithFormat:@"%@/%@/Reynard.app/Info.plist", base, u];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size > (off_t)kMSBDReynardLinksPlistMax) continue;
        NSData *d = [NSData dataWithContentsOfFile:p];
        if (MSBDRLParse(d, NULL)) return d;
    }
    return nil;
}
static void LinksLook(void) { @autoreleasepool {
    NSDictionary *rec = MSBDRLRecordRead(kMSBDReynardLinksFile, 0);
    MSBDRLNeed need = rec[@"original"] ? MSBDRLNeedFor(rec, LinksInstalled(), [[NSDate date] timeIntervalSince1970]) : MSBDRLNothing;
    if (need == MSBDRLNothing) return;
    if (need == MSBDRLLookLater) { LinksLookIn(kMSBDReynardLinksGoneAfter); return; }
    if (gWebAppBusy) { gLinksLook = YES; return; }
    if (++gLinksRuns > 6) return;
    int err = 0;
    if (!WebAppSpawn(@[@"links", @"look"], &err)) { ELog(@"links: the tool could not start (%s)", strerror(err)); return; }
    ELog(@"links: Reynard changed: the tool looks");
    LinksLookIn(kMSBDReynardLinksGoneAfter + 5.0);   // (gone, not taken, or turned off and not finished: looked at once more; nothing to do then in every other case)
} }
// One look at a time.
static void LinksLookIn(double seconds) {
    static unsigned long latest = 0; static CFAbsoluteTime due = 0;
    gLinksLook = NO;
    CFAbsoluteTime at = CFAbsoluteTimeGetCurrent() + seconds;
    if (due && due <= at) return;   // (an earlier one is on its way)
    due = at;
    unsigned long mine = ++latest;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != latest) return;
        due = 0;
        LinksLook();
    });
}
static void LinksChanged(void) {   // (an update writes there for seconds: looked at when nothing changed for a while)
    static unsigned long latest = 0;
    unsigned long mine = ++latest;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDReynardLinksQuiet * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != latest || !gLinksOn) return;
        gLinksRuns = 0;
        LinksWatch();   // (first the folders as they are now, then the look)
        LinksLookIn(0);
    });
}
static void LinksWatch(void) {
    BOOL on = MSBDRLIsOn(MSBDRLRecordRead(kMSBDReynardLinksFile, 0));
    if (!on && !gLinksOn) return;
    NSUInteger n = MSBDRLWatch(on ? MSBDRLWatchFolders(kLinksAppsFolder) : nil, dispatch_get_main_queue(), ^{ LinksChanged(); });
    if (on != gLinksOn) ELog(on ? @"links: on, %lu folders watched" : @"links: off, nothing watched", (unsigned long)n);
    gLinksOn = on;
}
#endif

// ---- 9. The pointer on an extended display that stands turned (1.9.5) ----
#include "TVPointer.h"

int main(int argc, char **argv) {
    @autoreleasepool {
        // (this helper's own child, as mobile: first, so nothing at all -- no preferences read -- runs as root in this process before it drops to mobile)
        if (argc > 1 && strcmp(argv[1], "--ptranim-giveback") == 0) return PointerAnimationsGiveBackAsMobile();
        if (argc > 1 && strcmp(argv[1], "--optperf-giveback") == 0) return OptPerfGiveBackAsMobile();
        if (argc > 1 && strcmp(argv[1], "--forget-prewarm-prefs") == 0) return ForgetPrewarmPrefsAsMobile(argc > 2 ? argv[2] : NULL);   // (the same: mobile before anything else)
        // Not an iPad (common/DeviceGate.h): nothing but giving back. The daemon stays idle (launchd would restart it if it quit).
        if (argc > 1 && strcmp(argv[1], "--os-major") == 0) { printf("%ld\n", (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion); return 0; }   // (postinst: the iPadOS 17+ Settings entries)
        if (argc > 1 && strcmp(argv[1], "--is-ipad") == 0) return MSBDIsIPad() ? 0 : 2;   // (postinst: 2, not 1, so a failed start never reads as "not an iPad")
        // (postinst, 1.9.5: 3 = an untested iPadOS where the tweak is not switched on, so none of its parts loads: nothing is started for them. 3, not 1, so a
        //  failed start never reads as that)
        if (argc > 1 && strcmp(argv[1], "--may-run") == 0) return MSBDVersionTested() || TweakMeantToRun() ? 0 : 3;
        if (argc > 1 && strcmp(argv[1], "--quit-set-kept") == 0) return MSBDIsIPad() && QuitSetKept() ? 0 : 1;   // (postinst: dasd's quit-set file made only for a SpringBoard that keeps one)
        if (argc > 1 && strcmp(argv[1], "--quit-set-copy") == 0) return CopyQuitSetForDasd();   // (postinst, after --quit-set-kept said one is kept: the copy, as mobile)
        if (argc > 1 && strcmp(argv[1], "--dasd-part-current") == 0) return DasdPartCurrent() ? 0 : 1;   // (postinst: dasd restarted only when it lacks the prewarm block just installed)
        if (!MSBDIsIPad()) {
            if (argc < 2) dispatch_main();
            if (strcmp(argv[1], "--uninstall") != 0 && strcmp(argv[1], "--restore-engines") != 0 && strcmp(argv[1], "--restore-msb-off") != 0 && strcmp(argv[1], "--giveback-styles") != 0) return 0;
        }
        if (argc > 3 && strcmp(argv[1], "--iclean-run") == 0) return ICleanRun(argv[2], argv[3]);   // (the daemon's own child: one clean, section 6)
        if (argc > 1 && strcmp(argv[1], "--restore-engines") == 0) { GiveBackAll(@"package removed"); return 0; }
        if (argc > 1 && strcmp(argv[1], "--apply-engines") == 0) { ApplyEngines(@"manual"); return 0; }
        if (argc > 1 && strcmp(argv[1], "--check-msb-off") == 0) { CheckMacStatusBarOff(@"manual"); return 0; }
        if (argc > 1 && strcmp(argv[1], "--restore-msb-off") == 0) { NSString *how = nil; if (MacStatusBarSwitchedOff(DpkgStatus(), &how)) RestoreForOff(how, @"manual"); else printf("Mac Status Bar is not switched off\n"); return 0; }
#if DEBUG
        if (argc > 4 && strcmp(argv[1], "--dry-run-choicy") == 0) { DryRunChoicy(argv[2], argv[3], argv[4]); return 0; }
        if (argc > 2 && strcmp(argv[1], "--dry-run-engines") == 0) { DryRunEngines(argv[2], argc > 3 && strcmp(argv[3], "--old") == 0); return 0; }
        if (argc > 1 && strcmp(argv[1], "--dpkg-busy") == 0) { printf("%s\n", DpkgBusy() ? "busy" : "free"); return 0; }   // (test of the package-transaction check)
#endif
        if (argc > 1 && strcmp(argv[1], "--welcome-check") == 0) { WelcomeCheck(argc > 2 ? argv[2] : NULL); EnableAnywayClearIfTested(); return 0; }   // (postinst, first: first install or not)
        if (argc > 1 && strcmp(argv[1], "--defaults-check") == 0) { DefaultsCheck(argc > 2 ? argv[2] : NULL); return 0; }   // (postinst, after the welcome check)
        if (argc > 1 && strcmp(argv[1], "--freeze-defaults") == 0) { FreezeOldDefaults(); return 0; }   // (postinst, after the migration)
        if (argc > 1 && strcmp(argv[1], "--migrate") == 0) { Migrate(); return 0; }                      // (postinst, once: from the old separate packages)
        if (argc > 1 && strcmp(argv[1], "--after-install") == 0) { gTellSpringBoard = NO; PiecesBackAtInstall(); AsidOldAnswerGone(); ClearOldLooksSwitchOff(); KeepLinesDisabledAfterUpdate(); ApplyEnginesAtInstall(); return 0; }   // (postinst, every install/upgrade)
        if (argc > 1 && strcmp(argv[1], "--uninstall") == 0) { Uninstall(); return 0; }                    // (prerm, on removal only)
        if (argc > 1 && strcmp(argv[1], "--giveback-styles") == 0) { GiveBackStylesForDowngrade(argc > 2 ? argv[2] : NULL); return 0; }   // (prerm, a downgrade to a version before 1.8.0)
        if (argc > 1 && strcmp(argv[1], "--install-anyway-out") == 0) { InstallPartOut(@"a downgrade"); return 0; }   // (prerm, a downgrade to a version before 1.9.4)
        if (argc > 1 && strcmp(argv[1], "--tailspin-giveback") == 0) { TGGiveBack(argc > 2 ? [NSString stringWithFormat:@"prerm %s", argv[2]] : @"prerm"); return 0; }   // (prerm, every way out: TailspinDaemon.h)
        // (--resume <what>: this daemon started over after a cfprefsd restart, StartOverIfPrefsDaemonRestarted -- the same start, then that work again)
        const char *resume = (argc > 2 && strcmp(argv[1], "--resume") == 0) ? argv[2] : NULL;
        if (argc > 0 && argv[0] && argv[0][0] == '/' && strlen(argv[0]) < sizeof(gSelfPath)) strcpy(gSelfPath, argv[0]);
        gPrefsDaemons = PrefsDaemonSignature();
        if (resume) ELog(@"settings: started over as a fresh process (cfprefsd %@); doing again: %s", gPrefsDaemons ?: @"?", resume);
#if DEBUG
        if (resume) { int open_fds = 0; for (int fd = 0; fd < 1024; fd++) if (fcntl(fd, F_GETFD) != -1) open_fds++; ELog(@"settings: (debug) %d file descriptors open at the fresh start", open_fds); }
#endif
        writeState(sshdLoaded());
        if (!sshdLoaded()) SSHBackOnLater("off at the helper's start");   // (debug builds only: the test flag)
        int t3, t4, t5, t6, alive;
        gEjectQueue = dispatch_queue_create("msbd.eject", DISPATCH_QUEUE_SERIAL);
        notify_register_dispatch(kMSBDEjectRequestName, &t6, dispatch_get_main_queue(), ^(int t) { EjectRequest(@"Finder"); });   // (section 5)
        int t16;
        notify_register_dispatch(kMSBDArchiveRequestName, &t16, dispatch_get_main_queue(), ^(int t) { ArchiveRequest(@"Finder"); });   // (section 5a)
        int t14, t15;
        gInstallQueue = dispatch_queue_create("msbd.installanyway", DISPATCH_QUEUE_SERIAL);
        notify_register_dispatch(kMSBDInstallRequestName, &t14, dispatch_get_main_queue(), ^(int t) { InstallAnywayRequest(@"Finder"); });   // (section 5b)
        notify_register_dispatch(kMSBDInstallSwitchNote, &t15, dispatch_get_main_queue(), ^(int t) { InstallSwitchLook(@"switched off"); });
        InstallAnywayAtStart(resume != NULL);
        int t7;
        gICleanQueue = dispatch_queue_create("msbd.iclean", DISPATCH_QUEUE_SERIAL);
        ICleanCarriedOver(argc, argv);   // (a clean under way when the process before this one started over: waited for, before any request is read)
        notify_register_dispatch(kMSBDICleanRequestName, &t7, dispatch_get_main_queue(), ^(int t) { ICleanRequest(@"Finder"); });   // (section 6)
        if (notify_register_check(kMSBDEjectHelperState, &alive) == NOTIFY_STATUS_OK) notify_set_state(alive, (uint64_t)getpid());   // (kept for the daemon's life)
        notify_register_dispatch("com.besiktasliseba.sshtoggle.changed", &t4, dispatch_get_main_queue(), ^(int t) { SSHRequest(); });
        int t9;   // (1.8.8.2: Settings > Pointer's Restart Pointer)
        notify_register_dispatch(MSBD_MP_RESTART, &t9, dispatch_get_main_queue(), ^(int t) { PointerRestartRequest(); });
#if MSBD_ADVDIAG_SHIPPED
        int t10;   // (1.8.9.7: Settings > Optimize Performance > Advanced Diagnostics asks for one address-space reading, AsidReading.h)
        notify_register_dispatch(MSBD_ASID_REQ_NOTE, &t10, dispatch_get_main_queue(), ^(int t) { AsidRequest(); });
#endif
        notify_register_dispatch("com.besiktasliseba.msb.engines.apply", &t3, dispatch_get_main_queue(), ^(int t) {
            static double last = 0; static BOOL pending = NO;
            gPendingWork |= kWorkEngines;
            Debounced(&last, &pending, ^{ @autoreleasepool { uint64_t began = MSBDEnginesNow(); ApplyEngines(@"request"); if (!(gPendingWork & kWorkEngines)) MSBDEnginesSayDone(began); } });   // (Settings' Respring Now waits for it: EnginesApply.h)
        });
        notify_register_dispatch("com.besiktasliseba.lines.apply", &t5, dispatch_get_main_queue(), ^(int t) {
            static double last = 0; static BOOL pending = NO;
            gPendingWork |= kWorkLines;
            Debounced(&last, &pending, ^{ @autoreleasepool { ApplyLines(@"Settings"); } });
        });
        BOOL enginesAsked = resume && strstr(resume, "engines"); uint64_t enginesBegan = MSBDEnginesNow();
        ApplyEngines(enginesAsked ? @"request" : @"daemon start");   // (waits by itself while a package transaction is running)
        if (enginesAsked && !(gPendingWork & kWorkEngines)) MSBDEnginesSayDone(enginesBegan);   // (Settings' Respring Now waited its 4 s out, 761)
        LinesAtStart(resume && strstr(resume, "lines"));
        if (resume && strstr(resume, "ssh")) SSHRequest();
        if (resume && strstr(resume, "eject")) EjectRequest(@"Finder (after starting over)");
        if (resume && strstr(resume, "install")) InstallAnywayRequest(@"Finder (after starting over)");
        if (resume && strstr(resume, "iclean")) ICleanRequest(@"Finder (after starting over)");   // (the "daemon start" one below waits for it, then finds no request)
        int t11;   // (1.8.9.8: Settings > General > iPad Storage asks for one measurement of what is in System Data, StorageMeasure.h)
        notify_register_dispatch(MSBD_SI_MEASURE, &t11, dispatch_get_main_queue(), ^(int t) { SIMeasureRequest(); });
        int t13;   // (1.9.1: Settings' connected drive page asks for the drive's breakdown, DriveStorageMeasure.h)
        notify_register_dispatch(MSBD_SI_DRIVE_SCAN, &t13, dispatch_get_main_queue(), ^(int t) { SIDSDriveRequest(@"Settings"); });
#if MSBD_WEBAPPS_SHIPPED
        int t12;   // (section 8: Settings > Web Apps)
        gWebAppQueue = dispatch_queue_create("msbd.webapp", DISPATCH_QUEUE_SERIAL);
        notify_register_dispatch(kMSBDWebAppRequestName, &t12, dispatch_get_main_queue(), ^(int t) { WebAppRequest(@"Settings"); });
        if (resume && strstr(resume, "webapp")) WebAppRequest(@"Settings (after starting over)");
#endif
        int t8;   // (section 7: every row of the tweak posts this note; the charge rows among them)
        notify_register_dispatch(MSBD_CHARGE_PREFS_CHANGED, &t8, dispatch_get_main_queue(), ^(int t) {
            static double last = 0; static BOOL pending = NO;
            Debounced(&last, &pending, ^{ @autoreleasepool { ChargeJobKick(@"settings"); } });
        });
        ChargeJobKick(@"daemon start");   // (a job that ended while this helper was away, a setting made then: started)
        if (MSBDAskedWaiting(kMSBDAskSSH)) SSHRequest();   // (SSH asked while the helper was not running, as at an update: done now, or too old)
        ICleanRequest(@"daemon start");   // (a request left while the helper was not running: answered, or refused as too old)
        ArchiveRequest(@"daemon start");   // (Finder still waits, or it is too old; also one that came while this helper started over)
        EjectRequest(@"daemon start");   // (a request left while the helper was not running -- an install's restart: answered now, Finder may still wait)
#if MSBD_WEBAPPS_SHIPPED
        WebAppRequest(@"daemon start");   // (the same for a web app request; then the record's check, after it in the tool's lock)
        if (!gWebAppBusy) WebAppStartCheck(); else gWebAppStartDue = YES;   // (the tool runs for that request: the check comes when it is done)
        LinksWatch();
        LinksLookIn(gWebAppBusy ? 5.0 : 2.0);   // (Reynard updated, or a run cut short, while this helper was away)
#endif
        WatchPrefsDaemons(gPrefsDaemons);   // (the cfprefsd processes noted at the start: their end is a restart)
        WatchForMacStatusBarOff();
        WatchMacStatusBarConfig();
        SGStart();
        TGStart();
        TVPointerStart();
        WatchScreen();
        dispatch_main();
    }
    return 0;
}
