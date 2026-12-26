// test-sshwatch.m -- the root helper (macsettings/sshtoggled/main.m) watches SpringBoard and cfprefsd instead of listing every process every 10 s
// (1.8.9.3). Run on the real code cut out of main.m (sshwatch.inc, made by tools/test-sshwatch.sh: SpringBoard's look and its watch, the
// cfprefsd watch; SSHW_OLD: the code before, its 10 s check), with real processes standing in for SpringBoard and cfprefsd (sleep, ended by pid)
// and what the cut code calls played here: the process list (SpringBoardPid), the switch-off check, the start-over check, dpkg's lock.
// Checks: the first look 5 s after the start; a SpringBoard 25 s old checked once; nothing looked at while nothing happens (the 10 s check looked
// once in 12 s); a SpringBoard that ends: the new one looked at and checked; a cfprefsd that ends: the start-over check 5 s later; the screen
// off: the look waits for it to come on.
#import <Foundation/Foundation.h>
#include <spawn.h>
#include <signal.h>
#include <sys/wait.h>
extern char **environ;

// ---- what the cut code calls
static int gSBPid; static time_t gSBStarted;     // the SpringBoard the process list shows (0: none)
static int gLists, gChecks, gStartOverLooks;     // process lists taken for SpringBoard, switch-off checks, start-over checks
static BOOL gBusy;
static NSMutableArray *gCheckedPids;
static NSString *gPrefsDaemons;
static int SpringBoardPid(time_t *started) { gLists++; if (started) *started = gSBStarted; return gSBPid; }
static void CheckMacStatusBarOff(NSString *reason) { gChecks++; [gCheckedPids addObject:@(gSBPid)]; }
static BOOL DpkgBusy(void) { return gBusy; }
// (SpringBoard runs with us here: what happens when it does not is test-guardstop's)
#define MSBD_GATE_STATE ""
static uint64_t MSBDGateReadState(const char *n) { (void)n; return 2; }
static BOOL TweakMeantToRun(void) { return YES; }
static void ApplyEngines(NSString *r) { (void)r; }
static void StartOverIfPrefsDaemonRestarted(unsigned work) { gStartOverLooks++; }
static void ELog(NSString *fmt, ...) {}
static int gConfigLooks;   // (1.9.5.2: SpringBoard's look also decides the configuration, the end of Safe Mode comes with a new SpringBoard)
static void EvaluateMacStatusBarConfig(NSString *source) { gConfigLooks++; }
#include "sshwatch.inc"

static double gT0;
static double Now(void) { return CFAbsoluteTimeGetCurrent() - gT0; }
static void RunFor(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static pid_t Sleeper(void) { pid_t p; char *a[] = { "sleep", "300", NULL }; posix_spawn(&p, "/bin/sleep", NULL, NULL, a, environ); return p; }
static void End(pid_t p) { kill(p, SIGKILL); int st; waitpid(p, &st, 0); }
static int fails, passes;
static void Expect(const char *what, int ok) { if (ok) passes++; else fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

static void Start(pid_t sb, time_t started, pid_t prefsd) {   // the helper's start: SpringBoard looked at 5 s in, cfprefsd watched
    gT0 = CFAbsoluteTimeGetCurrent(); gCheckedPids = [NSMutableArray array];
    gSBPid = sb; gSBStarted = started;
    gPrefsDaemons = [NSString stringWithFormat:@"%d@%ld/0", (int)prefsd, (long)time(NULL) - 600];
#ifndef SSHW_OLD
    WatchPrefsDaemons(gPrefsDaemons);
#endif
    WatchForMacStatusBarOff();
}
// Phases (one name as the argument: that one alone, after the start; none: all, in order).
int main(int argc, char **argv) { @autoreleasepool {
    const char *only = argc > 1 ? argv[1] : NULL;
#define PHASE(n) (!only || !strcmp(only, n))
    pid_t sb1 = Sleeper(), prefsd = Sleeper();
    Start(sb1, time(NULL) - 30, prefsd);   // (a SpringBoard 30 s old)
    RunFor(4.5);
    Expect("nothing looked at before 5 s", gLists == 0 && gChecks == 0);
    RunFor(1.5);
    Expect("the first look 5 s after the start: the SpringBoard 30 s old checked once", gLists >= 1 && gChecks == 1 && [gCheckedPids.lastObject intValue] == sb1);
    if (PHASE("idle")) {
        int lists = gLists, overs = gStartOverLooks;
        RunFor(12);
        printf("12 s with nothing happening: %d process list(s) for SpringBoard, %d start-over check(s)\n", gLists - lists, gStartOverLooks - overs);
        Expect("12 s with nothing happening: no process list taken, no start-over check (the 10 s check: 1 and 1)", gLists == lists && gStartOverLooks == overs);
        Expect("  ... and SpringBoard not checked again", gChecks == 1);
    }
#ifdef SSHW_OLD
    printf("test-sshwatch: %d passed, %d failed (the code before)\n", passes, fails);
    End(sb1); End(prefsd); return fails ? 1 : 0;
#else
    pid_t last = sb1;
    if (PHASE("sbexit")) {   // SpringBoard ends; the next one (20 s old by the look, for a short test) is looked at 5 s later and checked
        pid_t sb2 = Sleeper();
        gSBPid = sb2; gSBStarted = time(NULL) - 20;
        double ended = Now(); End(last); last = sb2;
        int checks = gChecks, configs = gConfigLooks;
        RunFor(4.0);
        Expect("SpringBoard ended: nothing yet within 4 s", gChecks == checks && gConfigLooks == configs);
        RunFor(2.0);
        Expect("  ... 5 s after: the configuration looked at for the new SpringBoard (Safe Mode ended)", gConfigLooks > configs);
        Expect("  ... 5 s after: the new SpringBoard looked at and checked (25 s old)", gChecks == checks + 1 && [gCheckedPids.lastObject intValue] == sb2);
        printf("  (checked %.1f s after the end)\n", Now() - ended);
    }
    if (PHASE("young")) {   // a SpringBoard too young at the look: checked once it is 25 s old
        pid_t sb3 = Sleeper();
        gSBPid = sb3; gSBStarted = time(NULL) - 12;   // (17 s old at the look 5 s from now: checked 26 - 17 = 9 s after that)
        End(last); last = sb3;
        int checks = gChecks;
        RunFor(6.0);
        Expect("a SpringBoard too young at the look: not checked yet", gChecks == checks);
        RunFor(9.5);
        Expect("  ... checked once it is 25 s old", gChecks == checks + 1 && [gCheckedPids.lastObject intValue] == sb3);
    }
    if (PHASE("prefsd")) {   // cfprefsd ends: the start-over check 5 s later (not before)
        int overs = gStartOverLooks;
        End(prefsd); prefsd = 0;
        RunFor(4.0);
        Expect("cfprefsd ended: no start-over check within 4 s (launchd starts the next one meanwhile)", gStartOverLooks == overs);
        RunFor(2.0);
        Expect("  ... the start-over check 5 s after", gStartOverLooks == overs + 1);
    }
    if (PHASE("screen")) {   // the screen off: SpringBoard's end waits for the screen
        pid_t sb4 = Sleeper();
        gSBPid = sb4; gSBStarted = time(NULL) - 40;
        gChecksResting = YES;
        End(last); last = sb4;
        int checks = gChecks;
        RunFor(6.5);
        Expect("screen off: a SpringBoard that ended is not looked at", gChecks == checks && gSpringBoardLookDue);
        gChecksResting = NO;
        if (gSpringBoardLookDue) SpringBoardLook();   // (WatchScreen's screen-on path)
        Expect("  ... at screen on: looked at and checked", gChecks == checks + 1 && [gCheckedPids.lastObject intValue] == sb4 && !gSpringBoardLookDue);
    }
    End(last); if (prefsd) End(prefsd);
    printf("test-sshwatch: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
#endif
} }
