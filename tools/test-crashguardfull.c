// test-crashguardfull.c -- the crash guard's files with the disk full (653), for tools/test-crashguardfull.sh. The guard's own code (common/CrashGuard.h,
// CrashStep.h) runs in this process; "full" is a file size limit of so many bytes with its signal ignored, so a write fails as it does on a full disk.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdint.h>
#include <signal.h>
#include <dirent.h>
#include <sys/resource.h>
#include <dispatch/dispatch.h>
#define MSBD_GUARD_IS_NO_ROOM(e) ((e) == EFBIG || (e) == ENOSPC || (e) == EDQUOT)   // (the limit's own word for it)
#define dispatch_after_f(when, queue, ctx, fn) ((void)(when), (void)(fn))   // (the 8 s look and the 60 s clear: not here)
#ifndef MSBD_TEST_GUARD_H   // (another copy of the guard: the code before the fix, or a made-to-fail copy)
#define MSBD_TEST_GUARD_H "../common/CrashGuard.h"
#endif
#include MSBD_TEST_GUARD_H
static int fails = 0;
static void Expect(const char *what, long got, long want) { printf("%s  %-100s got %ld, want %ld\n", got == want ? "PASS" : "FAIL", what, got, want); if (got != want) fails++; }
static void Full(long bytes) {   // (-1: there is room again)
    struct rlimit r; getrlimit(RLIMIT_FSIZE, &r); r.rlim_cur = bytes < 0 ? r.rlim_max : (rlim_t)bytes;
    if (setrlimit(RLIMIT_FSIZE, &r) != 0) { perror("setrlimit"); exit(2); }
}
static void Put(const char *path, const char *text) { FILE *f = fopen(path, "w"); if (!f) { perror(path); exit(2); } fputs(text, f); if (fclose(f)) exit(2); }
static int Same(const char *path, const char *text) { char b[8192] = ""; FILE *f = fopen(path, "r"); if (!f) return 0; size_t n = fread(b, 1, sizeof b - 1, f); fclose(f); b[n] = 0; return strcmp(b, text) == 0; }
static int Has(const char *path, const char *text) { char b[8192] = ""; FILE *f = fopen(path, "r"); if (!f) return 0; size_t n = fread(b, 1, sizeof b - 1, f); fclose(f); b[n] = 0; return strstr(b, text) != NULL; }
static int Files(const char *dir) { DIR *d = opendir(dir); int n = 0; struct dirent *e; while (d && (e = readdir(d))) if (e->d_name[0] != '.') n++; if (d) closedir(d); return n; }

static int Judged(void) { static int last; int *n = (int *)MSBDGuardHelper("MSBDTestJudged"), now = n ? *n : -1, d = now - last; last = now; return d; }   // (reports looked at since the last time)

static void NextSpringBoard(void) { unsetenv("MSBD_GUARD_FULL"); unsetenv("MSBD_GUARD_NO_MARK"); }
int main(int argc, char **argv) {
    if (argc != 2) return 2;   // (the folder the guard's files are in, and nothing else)
    signal(SIGXFSZ, SIG_IGN);
    long now = (long)time(NULL), t0 = now - 20; char mark[128];
    MSBDGuardState m;
    for (int cut = 0; cut <= 7; cut += 7) {   // (nothing fits, or the first bytes do)
        const char *how = cut ? "the disk full after the first bytes" : "the disk full";
        char what[200];
        // SpringBoard crashed 20 s after a start and starts again
        snprintf(mark, sizeof mark, "%d %ld 0 0 0 0 0 0\n", getpid() + 1, t0); Put(MSBD_GUARD_FILE, mark);
        (void)Judged(); Full(cut); MSBDCrashGuardStart(); MSBDCrashGuardStart(); Full(-1);   // (two loaders in one SpringBoard)
        snprintf(what, sizeof what, "%s: no crash is judged, as what is done about it could not be noted", how); Expect(what, Judged(), 0);
        snprintf(what, sizeof what, "%s: the loader is told that nothing may be loaded", how); Expect(what, MSBDGuardNoRoom(), 1);
        memset(&m, 0, sizeof m); int read = MSBDGuardRead(&m);
        snprintf(what, sizeof what, "%s: the start after a crash leaves a mark that can be read", how); Expect(what, read, 1);
        Expect("  ... of the same row of early starts: the next start counts on", m.t0, t0);
        gMSBDGuardMarkOld = gMSBDGuardNoRoom = 0; MSBDCrashGuardStart();   // (the second loader is an image of its own: it finds room by then)
        snprintf(what, sizeof what, "%s for the first loader, room again for the second: that one loads nothing either (681, 705)", how); Expect(what, MSBDGuardNoRoom() == 1 && Judged() == 0, 1);
        MSBDGuardStable(NULL);
        Expect("  ... and once SpringBoard ran 60 s it is gone: a crash days later is a new row", access(MSBD_GUARD_FILE, F_OK) != 0, 1);
        NextSpringBoard(); Full(cut); MSBDCrashGuardStart(); Full(-1);
        snprintf(what, sizeof what, "%s, no start before it: the loader is told as well", how); Expect(what, MSBDGuardNoRoom() == 1 && access(MSBD_GUARD_FILE, F_OK) != 0, 1);
        gMSBDGuardMarkOld = gMSBDGuardNoRoom = 0; MSBDCrashGuardStart(); snprintf(what, sizeof what, "%s, no start before it: the second loader too", how); Expect(what, MSBDGuardNoRoom(), 1); NextSpringBoard();
        Put(MSBD_GUARD_FILE, mark);
        // the kept verdicts
        const char *kept = "SpringBoard-a.ips 1 ours\t\nSpringBoard-b.ips 3 other\t\n"; Put(MSBD_GUARD_VERDICTS, kept);
        Full(cut); MSBDGuardKeepVerdict("SpringBoard-c.ips", 1, "MacStatusBarCore", "a cause"); Full(-1);
        snprintf(what, sizeof what, "%s: the verdicts kept so far are still there", how); Expect(what, Same(MSBD_GUARD_VERDICTS, kept), 1);
        // the record: what the guard did and why
        const char *rec = "time 1800000000\naction 1\ntested 1\nios 16.6\nbuild 1.9.5\nverdict 1\nblamed MacStatusBarCore\nshown\n"; Put(MSBD_GUARD_RECORD, rec);
        Full(cut); MSBDGuardWriteRecord(3, 1, "switch x y 0 A|B\n"); Full(-1);
        snprintf(what, sizeof what, "%s: the record there was is still whole", how); Expect(what, Same(MSBD_GUARD_RECORD, rec), 1);
        // the parts step 1b leaves off
        const char *step = "row 5\nskip MacStatusBarDock its part the Dock|the Dock\n"; Put(MSBD_STEP_FILE, step);
        char line[4096] = "";
        Full(cut); int did = MSBDGuardStepFeature(t0, now - 100, 0, 0, line, sizeof line); Full(-1);
        Expect("  (step 1b named a part)", did, MSBD_GUARD_ACTION_FEATURE);
        snprintf(what, sizeof what, "%s: a part left off by an earlier row stays off", how); Expect(what, Same(MSBD_STEP_FILE, step), 1);
        snprintf(what, sizeof what, "%s: no half-written file is left behind", how); Expect(what, Files(argv[1]), 4);
        unlink(MSBD_GUARD_VERDICTS);   // (the step's report is judged afresh in the next round)
    }
    // with room again everything is written as before
    snprintf(mark, sizeof mark, "%d %ld 0 0 0 0 0 0\n", getpid() + 1, t0); Put(MSBD_GUARD_FILE, mark); NextSpringBoard();
    MSBDCrashGuardStart();
    Expect("room again: the mark is this SpringBoard's", MSBDGuardRead(&m) && m.pid == getpid() && m.t0 == t0, 1);
    Expect("  ... and everything is loaded", MSBDGuardNoRoom(), 0);
    unlink(MSBD_GUARD_VERDICTS); Put(MSBD_GUARD_FILE, mark); chmod(argv[1], 0555); (void)Judged(); MSBDCrashGuardStart(); int first = Judged();
    Expect("a mark that cannot be written for another reason: everything is loaded, as before", MSBDGuardNoRoom(), 0);
    MSBDCrashGuardStart(); chmod(argv[1], 0755);
    Expect("  ... the first loader judged the crash", first > 0, 1);
    Expect("  ... and the second one does not judge it once more", Judged() == 0 && MSBDGuardNoRoom() == 0, 1);
    NextSpringBoard();
    Put(MSBD_GUARD_FILE, mark); MSBDCrashGuardStart();
    Put(MSBD_GUARD_FILE, mark); MSBDGuardStable(NULL);
    Expect("  ... another SpringBoard's mark is left alone at 60 s, as before", access(MSBD_GUARD_FILE, F_OK) == 0, 1);
    MSBDGuardKeepVerdict("SpringBoard-c.ips", 1, "MacStatusBarCore", "a cause");
    Expect("  ... a verdict is kept", Has(MSBD_GUARD_VERDICTS, "SpringBoard-c.ips 1 MacStatusBarCore"), 1);
    MSBDGuardWriteRecord(3, 1, "switch x y 0 A|B\n");
    Expect("  ... the record is the new one", Has(MSBD_GUARD_RECORD, "action 3") && Has(MSBD_GUARD_RECORD, "switch x y 0 A|B"), 1);
    char line[4096] = ""; MSBDGuardStepFeature(t0, now - 100, 0, 0, line, sizeof line);
    Expect("  ... the part that crashed is on the list beside the earlier one", Has(MSBD_STEP_FILE, "skip MacStatusBarDock ") && Has(MSBD_STEP_FILE, "skip MacStatusBarApps "), 1);
    Expect("  ... and no other file is there", Files(argv[1]), 4);
    printf(fails ? "test-crashguardfull: %d FAILED\n" : "test-crashguardfull: all rows pass\n", fails);
    return fails ? 1 : 0;
}
