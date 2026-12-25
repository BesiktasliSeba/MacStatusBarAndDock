// RestoreGuard.h -- the windows of before a respring are not given up for a harmless reason (1.9.5). The rules in plain C; statusbar/MSBDWindowState.x
// (DMRestoreWindows: Aerial, Zetsu, MilkyWay4) and statusbar/MSBDStageDesktops.x (DMSMRestoreDesktopTick: Stage Manager) run them,
// tools/test-restoreguard.sh tests them.
//  1. The iPad stays locked after the respring. The restore waits for the unlock: the lock's and the screen's notes wake it, and a look every 2 s while
//     the screen is on. Those looks end after 20 min, so that nothing is asked for ever (performance audit P7). Up to 1.9.4 the restore itself ended with
//     them: the saving of the windows went on, the next unlock showed an empty desktop, and the first window opened was saved over the ones of
//     before. Now only the looks rest; the next note wakes them again.
//  2. A mark stands while the restore runs. Still there at a start, the last start ended in the middle of it, and windows that crash SpringBoard must
//     not come back at every start. Up to 1.9.4 any such end counted within a minute of it, a quick second respring too, and none after that
//     minute. Now a crash counts, whoever is blamed for it (a crash inside the window engine is one), whenever the iPad is unlocked. Its report
//     can come a moment late: with the mark there and no report the restore waits until SpringBoard is 8 s old, as the crash guard's second look does.
//     An end without any report is tried again once; the second one in a row counts as well (reports can be missing).
//     Stage Manager's desktop has a mark of its own, taken away 20 s after the request, and the same rule (after 1.9.5; before, any end counted, a
//     quick second respring too, and the Home Screen stayed empty once). Another display's desktop has one too: a mark that this
//     SpringBoard wrote itself (for a second display, or one plugged in again within the 20 s) says nothing.
//  3. Stage Manager's desktop is not brought back once the iPad was in use for 20 min without its Home Screen. That time counts from the first
//     unlock: up to 1.9.4 it counted from the start, and an iPad unlocked later than that showed an empty Home Screen.
#ifndef MSBD_RESTORE_GUARD_H
#define MSBD_RESTORE_GUARD_H
#include <stdio.h>
#include <sys/stat.h>

#define MSBD_RESTORE_MARK "/tmp/macstatusbar-restore-guard"
#define kMSBDRestoreLooksFor 1200.0   // (s) a look every 2 s at a locked iPad, from the last note on; then only the notes
#define kMSBDRestoreReportBy 8.0      // (s) SpringBoard this old: the report of the last one's crash would be there (CrashGuard.h, the look at 8 s)
#define kMSBDRestoreEndsIn 150.0      // (s) a restore ends itself after 120 s: a later crash was not in it
#define MSBD_SM_RESTORE_MARK "/tmp/macstatusbar-smrestore-guard"
#define MSBD_TV_RESTORE_MARK "/tmp/macstatusbar-mswtv-guard"   // (another display's desktop, statusbar/MSBDMacSwitcher.m)
#define kMSBDSMRestoreEndsIn 30.0     // (s) these two marks stand for 20 s: a later crash was not in it
#define kMSBDRestoreEndsMax 2         // ends in the middle of a restore, in a row and without a report, that stop it

// Whether a restore that waits looks again in 2 s. Not locked: a menu of ours is open, it goes on once that is closed.
static inline int MSBDRestoreLooksAgain(int locked, int screenOff, double sinceNote) {
    return !screenOff && (!locked || sinceNote <= kMSBDRestoreLooksFor);
}
// The mark: -1 none; else the ends without a report before the restore it stands for (0: none), and when that restore began.
static inline int MSBDRestoreMarkRead(const char *path, double *at) {
    struct stat st;
    if (stat(path, &st) != 0) return -1;
    if (at) *at = (double)st.st_mtime;
    int n = 0;
    FILE *f = fopen(path, "r");
    if (f) { if (fscanf(f, "%d", &n) != 1 || n < 0) n = 0; fclose(f); }
    return n;
}
static inline void MSBDRestoreMarkWrite(const char *path, int ends) {
    FILE *f = fopen(path, "w");
    if (f) { fprintf(f, "%d\n", ends > 0 ? ends : 0); fclose(f); }
}
// What a start does with the mark it finds (`ends` as read; crashed: a SpringBoard crash report from the restore the mark stands for).
enum { MSBDRestoreGo = 0, MSBDRestoreWait = 1, MSBDRestoreSkip = 2 };
static inline int MSBDRestoreMarkSays(int ends, int crashed, double processAge) {
    if (ends < 0) return MSBDRestoreGo;
    if (crashed) return MSBDRestoreSkip;
    if (processAge < kMSBDRestoreReportBy) return MSBDRestoreWait;
    return ends + 1 >= kMSBDRestoreEndsMax ? MSBDRestoreSkip : MSBDRestoreGo;
}
// Stage Manager: whether the time for its desktop is over at `now`; `usedFrom` (0: not yet): the first look with the iPad unlocked and its screen on.
static inline int MSBDRestoreTimeOver(double *usedFrom, double now) {
    if (*usedFrom <= 0) *usedFrom = now;
    return now - *usedFrom > kMSBDRestoreLooksFor;
}

#endif
