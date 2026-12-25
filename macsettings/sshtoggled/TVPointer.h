// TVPointer.h -- the root helper's part of Rotation for an extended display (iPadOS 16 to 18, 1.9.5): msbdtvpointer (tvpointerhelper/main.c) runs exactly
// while SpringBoard asks for it (common/TVTurnPointer.h, MSBD_TURN_RUN: a display stands turned and the iPad is unlocked) and that SpringBoard lives. It is
// started here because iPadOS 18 refuses SpringBoard's posix_spawn of anything under /var/jb. When it ends by itself it is started again, a few times a
// minute at most; pointeruid goes on without it. Nothing runs and nothing wakes up while no display stands turned. tools/test-tvpointerjob.sh.
#pragma once
#include <sys/sysctl.h>
#include "../../common/TVTurnPointer.h"
#ifndef kTVPointerTool
#define kTVPointerTool "/var/jb/usr/libexec/msbdtvpointer"
#define kTVPointerOwner 0
#endif
#define kTVPointerProcType 0x00000100   // (POSIX_SPAWN_PROC_TYPE_DAEMON_STANDARD: a child of this adaptive job runs in the background band otherwise, main.m section 8)
extern int posix_spawnattr_setprocesstype_np(posix_spawnattr_t *attr, const int type) __attribute__((weak_import));
static pid_t gTVPid, gTVFor; static int gTVRunTok, gTVLiveTok; static MSBDTurnJob gTVJob; static dispatch_queue_t gTVQueue;   // (gTVFor: the SpringBoard it runs for)
static void TVPointerLook(void);
static double TVPointerNow(void) { return (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9; }
static void TVPointerWait(pid_t pid) {   // (its end, on a queue of its own: a thread that sleeps while the program runs)
    dispatch_async(gTVQueue, ^{
        int status = 0; pid_t w; do { w = waitpid(pid, &status, 0); } while (w < 0 && errno == EINTR);
        uint64_t live = 0; notify_get_state(gTVLiveTok, &live); if ((pid_t)live == pid) { notify_set_state(gTVLiveTok, 0); notify_post(MSBD_TURN_LIVE); }   // (killed: it could not say so itself)
        dispatch_async(dispatch_get_main_queue(), ^{
            ELog(@"tvpointer: %d ended (%s %d)", (int)pid, WIFSIGNALED(status) ? "signal" : "exit", WIFSIGNALED(status) ? WTERMSIG(status) : WEXITSTATUS(status));
            if (gTVPid == pid) gTVPid = 0;
            if (WIFEXITED(status) && WEXITSTATUS(status) == MSBD_TURN_RC_OTHER) MSBDTurnJobNoMore(&gTVJob, TVPointerNow());   // (a mouse it cannot have: no use in trying)
            TVPointerLook();
        });
    });
}
static BOOL TVPointerSpawn(pid_t sb) {
    struct stat st;
    if (lstat(kTVPointerTool, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != kTVPointerOwner || (st.st_mode & (S_IWGRP | S_IWOTH))) return NO;
    char pid[16]; snprintf(pid, sizeof pid, "%d", (int)sb); char *argv[] = { "msbdtvpointer", "run", "0", pid, NULL };
    posix_spawnattr_t at; posix_spawnattr_init(&at); posix_spawnattr_setflags(&at, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK);
    sigset_t none; sigemptyset(&none); posix_spawnattr_setsigmask(&at, &none);
    if (posix_spawnattr_setprocesstype_np) posix_spawnattr_setprocesstype_np(&at, kTVPointerProcType);
    posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0); posix_spawn_file_actions_addopen(&fa, 1, "/dev/null", O_WRONLY, 0); posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
    int rc = posix_spawn(&gTVPid, kTVPointerTool, &fa, &at, argv, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    if (rc != 0) { gTVPid = 0; return NO; }
    gTVFor = sb; ELog(@"tvpointer: started, %d, for SpringBoard %d", (int)gTVPid, (int)sb); TVPointerWait(gTVPid);
    return YES;
}
static void TVPointerLook(void) {   // (main queue: SpringBoard's word changed, the program ended, this helper started)
    uint64_t w = 0; notify_get_state(gTVRunTok, &w); pid_t want = w > 1 && w <= INT32_MAX && kill((pid_t)w, 0) == 0 ? (pid_t)w : 0;   // (anybody can say this word: a larger one would be every process or a group of them)
    if (gTVPid) {
        if (gTVFor == want) return;
        pid_t old = gTVPid; kill(old, SIGTERM);   // (its end looks again)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (gTVPid == old) kill(old, SIGKILL); });
        return;
    }
    if (!want) { gTVJob.n = 0; return; }
    if (!MSBDTurnJobMay(&gTVJob, TVPointerNow())) { ELog(@"tvpointer: it does not stay: left to pointeruid until the display is turned again"); return; }
    if (!TVPointerSpawn(want)) ELog(@"tvpointer: it could not be started: left to pointeruid");
}
// (is that process the pointer program? A child of this helper by that name: the helper starts it from its one file and nothing else by that name. Its
// file is not asked: an update may have put a new one there while the old program still runs)
static BOOL TVPointerIsIt(pid_t pid) {
    struct kinfo_proc kp; size_t len = sizeof kp; int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, (int)pid };
    const char *name = strrchr(kTVPointerTool, '/');
    return name && sysctl(mib, 4, &kp, &len, NULL, 0) == 0 && len == sizeof kp && kp.kp_eproc.e_ppid == getpid() && strcmp(kp.kp_proc.p_comm, name + 1) == 0;
}
static void TVPointerStart(void) {
    gTVQueue = dispatch_queue_create("msbd.tvpointer", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
    if (notify_register_check(MSBD_TURN_LIVE, &gTVLiveTok) != NOTIFY_STATUS_OK || notify_register_dispatch(MSBD_TURN_RUN, &gTVRunTok, dispatch_get_main_queue(), ^(int t) { TVPointerLook(); }) != NOTIFY_STATUS_OK) return;
    uint64_t live = 0; int status = 0; notify_get_state(gTVLiveTok, &live);   // (this helper started over in the same process, with its program still running: that one is ended, and a new one started)
    if (live > 1 && live <= INT32_MAX && kill((pid_t)live, 0) == 0 && !TVPointerIsIt((pid_t)live)) { notify_set_state(gTVLiveTok, 0); notify_post(MSBD_TURN_LIVE); live = 0; }   // (the number of another program, a clean of iCleaner's under way for one: left alone, never waited for)
    if (live > 1 && live <= INT32_MAX) { if (waitpid((pid_t)live, &status, WNOHANG) == 0) { gTVPid = (pid_t)live; gTVFor = 0; TVPointerWait(gTVPid); } else if (kill((pid_t)live, 0) != 0) { notify_set_state(gTVLiveTok, 0); notify_post(MSBD_TURN_LIVE); } }
    TVPointerLook();
}
