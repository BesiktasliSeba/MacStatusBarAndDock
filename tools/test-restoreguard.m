// Mac test of when a restore after a respring gives the saved windows up (test-restoreguard.sh): common/RestoreGuard.h, common/CrashReports.h and the
// real code of DMRestoreWindows (statusbar/MSBDWindowState.x, rgd-win.inc), of the first half of DMSMRestoreDesktopTick (statusbar/
// MSBDStageDesktops.x, rgd-sm.inc) and of DMMSWSMBringBackOn (statusbar/MSBDMacSwitcher.m, rgd-tv.inc), cut out by the script. A clock of this test's own runs them: an iPad left locked for a night takes no time, and
// every start of SpringBoard is a process of its own, so nothing but the files is left from one to the next. RGD_OLD: the code up to 1.9.4.
#import <Foundation/Foundation.h>
#include <dirent.h>
#include <math.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int fails = 0;
static void check(const char *what, BOOL ok) { if (!ok) fails++; if (!ok || !getenv("RGD_QUIET")) printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

// ---- the clock, the files, the iPad ------------------------------------------------------------------------------------------------------------
static char gDir[512];
static double gNow, gStart;                                 // (seconds since boot; this SpringBoard's start)
static const double kEpoch = 1800000000.0;                  // (1970's seconds at gNow 0)
static NSMutableArray<NSArray *> *gQueue;                   // (@[at, order, block])
static long gOrder;
static void SimAfter(double s, void (^b)(void)) { [gQueue addObject:@[@(gNow + s), @(gOrder++), [b copy]]]; }
static const char *SimPath(const char *p, char *buf, size_t n) {
    if (strncmp(p, "/tmp/", 5) == 0) snprintf(buf, n, "%s/tmp-%s", gDir, p + 5);
    else if (strncmp(p, "/var/mobile/.", 13) == 0) snprintf(buf, n, "%s/mobile-%s", gDir, p + 13);
    else return p;
    return buf;
}
static int SimStat(const char *p, struct stat *st) { char b[1024]; return stat(SimPath(p, b, sizeof b), st); }
static int SimUnlink(const char *p) { char b[1024]; return unlink(SimPath(p, b, sizeof b)); }
static int SimAccess(const char *p, int m) { char b[1024]; return access(SimPath(p, b, sizeof b), m); }
static char gStamp[1024];
static FILE *SimOpen(const char *p, const char *mode) {
    char b[1024]; const char *q = SimPath(p, b, sizeof b);
    if (*mode == 'w') snprintf(gStamp, sizeof gStamp, "%s", q);
    return fopen(q, mode);
}
static void SimStampNow(void) {   // (a file just written carries this test's time)
    if (!gStamp[0]) return;
    double t = kEpoch + gNow;
    struct timeval tv[2] = {{(time_t)t, 0}, {(time_t)t, 0}};
    utimes(gStamp, tv); gStamp[0] = 0;
}
static time_t SimTime(time_t *t) { time_t v = (time_t)(kEpoch + gNow); if (t) *t = v; return v; }
static NSMutableDictionary<NSString *, id> *gNotes;
typedef void (^SimNote)(int);
static uint32_t SimNotify(const char *name, int *tok, SimNote b) { *tok = 1; gNotes[@(name)] = [b copy]; return 0; }
static void Post(const char *name) { SimNote b = gNotes[@(name)]; if (b) b(1); }
#define CACurrentMediaTime() gNow
#define DMProcessAge() (gNow - gStart)
#undef dispatch_after
#undef dispatch_get_main_queue
#define dispatch_get_main_queue() 0
#define dispatch_time(base, ns) ((double)(ns))
#define dispatch_after(ns, q, b) SimAfter((ns) / (double)NSEC_PER_SEC, b)
#define notify_register_dispatch(name, tok, q, b) SimNotify(name, tok, b)
#define stat(p, s) SimStat(p, s)
#define unlink(p) SimUnlink(p)
#define access(p, m) SimAccess(p, m)
#define fopen(p, m) SimOpen(p, m)
#define time(t) SimTime(t)
static char gReports[600];
#define MSBD_GUARD_REPORTS gReports
#ifndef RGD_OLD
#include "../common/CrashReports.h"
#include "../common/RestoreGuard.h"
#endif

typedef struct { int restored, saveOn, looks, smAsked, smDone, ended, smBack, smSkipped, tvBack[2]; double restoredAt, smBackAt, tvBackAt[2]; int smCap, coverAsked; } Out;
static Out *gOut;   // (shared with the test)
static BOOL DMCoverSheetShown(void);
static BOOL gLocked, gDMScreenOff, gWindowSaveOn, gRestoringWindows, gRestoreRefitTop, gRestoreRefitSize;
static id gOverlay, gRestorePlan, gRestorePlaced;
static int gRestorePending, gDMWindowsRoomPending = -1, gDMBarSize;
static double gRestoreAskedFirst, gRestoreLastAppeared;
static int gFake = -1;
static int gLog;
#define DMLog(...) ((void)(__VA_ARGS__), gLog++)
#define DM_FEATURE_MARK(n) do { } while (0)
enum { DMEngineNone, DMEngineAerial, DMEngineMilkyWay, DMEngineZetsu };
static int DMActiveEngine(void) { return DMEngineZetsu; }
static BOOL DMZetsuInstalled(void) { return YES; }
static id DMMilkyWayLayer(void) { return nil; }
static BOOL DMSMStandInRun(void) { return NO; }
static BOOL DMRestoreStartReady(void) { return YES; }
static NSString *DMWindowStatePath(void) { return [@(gDir) stringByAppendingPathComponent:@"windows.plist"]; }
static void DMMSWRecordsBeforeRestore(NSArray *a) { (void)a; }
static void DMRestoreLastFrames(NSDictionary *s) { (void)s; }
static BOOL DMRefitTopWanted(int a) { (void)a; return NO; }
static BOOL DMAutoHideLayout(void) { return NO; }
static BOOL MSBDMenuBarRefitWanted(double a, double b, int c) { (void)a; (void)b; (void)c; return NO; }
static double DMMenuBarHeight(void) { return 24; }
static BOOL DMDockRoomChangedSinceSave(void) { return NO; }
static void DMRestoreUnveilAll(NSString *w) { (void)w; }
static int MSBDGuardFakeReport(void) { return gFake; }
@interface SimLock : NSObject
@end
@implementation SimLock
- (BOOL)isUILocked { gOut->looks++; return gLocked; }
@end
static id DMSBManager(const char *n) { (void)n; static id l; if (!l) l = [SimLock new]; return l; }

static double gCrashAfter = -1, gEndAfter = -1, gReportLate = 1;   // (this start's restore: SpringBoard crashes / a respring ends it so long into it)
static BOOL gDead;
static void PendingReport(double crashedAt, double writtenAt) {   // (a report that is written at `writtenAt`)
    char p[700]; snprintf(p, sizeof p, "%s/pending", gDir);
    FILE *f = (fopen)(p, "a"); fprintf(f, "%f %f\n", crashedAt, writtenAt); fclose(f);
}
static void WriteReports(void) {   // (those whose time has come)
    char p[700]; snprintf(p, sizeof p, "%s/pending", gDir);
    FILE *f = (fopen)(p, "r"); if (!f) return;
    double c, w;
    while (fscanf(f, "%lf %lf", &c, &w) == 2) if (w <= gNow) {
        char q[800], n[64]; time_t t = (time_t)(kEpoch + c); struct tm tm; localtime_r(&t, &tm);
        strftime(n, sizeof n, "%Y-%m-%d-%H%M%S", &tm);
        snprintf(q, sizeof q, "%s/SpringBoard-%s.ips", gReports, n);
        FILE *g = (fopen)(q, "w"); if (g) fclose(g);
        struct timeval at[2] = { { (time_t)(kEpoch + w), 0 }, { (time_t)(kEpoch + w), 0 } }; utimes(q, at);   // (written in this test's time)
    }
    fclose(f);
}
static void DMRestoreStep(NSArray *wins, NSUInteger i, NSDictionary *state, int waited) {   // (the windows come back: 2 s, then as DMFinishRestore ends)
    (void)wins; (void)i; (void)state; (void)waited;
    gOut->restored++; gOut->restoredAt = gNow;
    if (gCrashAfter >= 0) { double at = gCrashAfter; SimAfter(at, ^{ if (gReportLate >= 0) PendingReport(gNow, gNow + gReportLate); gDead = YES; }); return; }
    if (gEndAfter >= 0) { SimAfter(gEndAfter, ^{ gDead = YES; }); return; }
    SimAfter(2.0, ^{ gRestoringWindows = NO; gWindowSaveOn = YES; unlink("/tmp/macstatusbar-restore-guard"); });
}
#include "rgd-win.inc"

// ---- Stage Manager's side
static BOOL gSMRestoreDone, gSMRestoreTimedOut, gSMHomeOn = YES, gAtHome, gCover, gEngineOff;   // (gEngineOff: iPadOS's Stage Manager is switched off)
static double gSMHomeStart;
static BOOL gSMLimitLater = NO;                             // (iPadOS 18: how many windows a desktop takes is not read yet)
static int gCap = 7;                                        // (... and what is planned with until then: 4)
static void DMSMLimitTick(void) { if (gSMLimitLater) { gSMLimitLater = NO; gCap = 7; } }
static void DMSMRoomTick(void) { }
static BOOL DMSMFree(void) { return !gEngineOff; }
static BOOL DMSMEngine(void) { return !gEngineOff; }
static NSArray *DMSMRecentStages(void) { return @[@1]; }
static id DMSMHomeCurrentState(void) { return @1; }
static BOOL DMSMHomeStateOf(id s, long long *env, id *shown) { (void)s; *env = gAtHome ? 1 : 2; *shown = nil; return YES; }
static BOOL DMSMHomeUILocked(void) { return gLocked; }
static int gCoverAsked; static BOOL DMCoverSheetShown(void) { gCoverAsked++; return gCover; }
static BOOL DMSMSwitchOnSettled(void) { return YES; }
static BOOL DMMSWForMain(void) { return gAtHome; }   // (stands for the lines after it: an app in front is not the Home Screen)
#define MSBD_STAGE_MODULE_SHARED static
#ifndef RGD_SM_OLD
// (stands for the rest of the tick, whose sites the script checks: left out, or the mark, the request and its end 20 s later)
static void SimDesk(int says, int ends) {
    if (says == MSBDRestoreSkip) { gOut->smSkipped++; return; }
    MSBDRestoreMarkWrite(MSBD_SM_RESTORE_MARK, ends + 1);
    gOut->smBack++; gOut->smBackAt = gNow; gOut->smCap = gCap;
    if (gCrashAfter >= 0) { SimAfter(gCrashAfter, ^{ if (gReportLate >= 0) PendingReport(gNow, gNow + gReportLate); gDead = YES; }); return; }
    if (gEndAfter >= 0) { SimAfter(gEndAfter, ^{ gDead = YES; }); return; }
    SimAfter(20.0, ^{ unlink(MSBD_SM_RESTORE_MARK); });
}
#endif
#include "rgd-sm.inc"

// ---- other displays (two of them at most): plugged in and pulled by the script, looked at twice a second as DMMSWSMApplyDisplays does
@interface DMMSWModel : NSObject {
@public
    BOOL broughtBack; double connectedAt; int n; BOOL shows;
}
@property (nonatomic, copy) NSString *key;
@end
@implementation DMMSWModel
@end
static DMMSWModel *gTV[2], *gMSWModel;
static BOOL gPlugged[2];
static int gTVCrashes = -1;                                 // (the display whose windows crash SpringBoard, a second after they were asked for)
static const NSUInteger gMSWCur = 0;
static BOOL DMMSWSMShownHere(void) { return gMSWModel->shows; }
static NSInteger DMMSWCurId(void) { return 1; }
static double gTVStagesAt;                                  // (its stages are read back from then on)
static NSArray *DMMSWSMDeskWindows(NSInteger d) { (void)d; return gNow >= gTVStagesAt ? @[@1] : @[]; }
static NSString *DMMSWDeskName(NSUInteger i) { (void)i; return @"Desktop 1"; }
static void DMMSWAfter(double s, void (^b)(void)) { SimAfter(s, b); }
static NSString *DMMSWSMShowDesk(NSInteger d, NSString *why) {
    (void)d; (void)why;
    int n = gMSWModel->n;
    gMSWModel->shows = YES; gOut->tvBack[n]++; gOut->tvBackAt[n] = gNow;
    if (gTVCrashes == n) SimAfter(1, ^{ if (gReportLate >= 0) PendingReport(gNow, gNow + gReportLate); gDead = YES; });
    return @"a";
}
#ifdef RGD_SM_OLD
#include "../common/RestoreGuard.h"
static int DMSMRestoreMarkLook(const char *mark, int *ends) { *ends = MSBDRestoreMarkRead(mark, NULL); return *ends >= 0 ? MSBDRestoreSkip : MSBDRestoreGo; }
#endif
#include "rgd-tv.inc"
static void TVTicks(double until) {
    for (int i = 0; i < 2; i++) { gTV[i] = [DMMSWModel new]; gTV[i]->n = i; gTV[i].key = i ? @"u-2" : @"u-1"; }
    for (double t = 1; t < until; t += 0.5) SimAfter(t, ^{
        for (int i = 0; i < 2; i++) {
            DMMSWModel *m = gTV[i];
            if (!gPlugged[i]) { m->connectedAt = 0; m->broughtBack = NO; m->shows = NO; continue; }
            if (!m->connectedAt) m->connectedAt = gNow;
            gMSWModel = m; DMMSWSMBringBackOn(m, gNow);
        }
    });
}

// ---- one start of SpringBoard, in a process of its own: `script` sets the iPad and what happens; it runs until `until` seconds after the start
static BOOL gStageManager;
static Out Start(double at, double until, void (^script)(void)) {
    memset(gOut, 0, sizeof *gOut);
    fflush(stdout);
    pid_t p = fork();
    if (p == 0) {
        @autoreleasepool {
            gQueue = [NSMutableArray array]; gNotes = [NSMutableDictionary dictionary];
            gStart = gNow = at; gSMHomeStart = at;
            SimAfter(3.5, ^{ if (!gStageManager) DMRestoreWindows(0); });   // (MSBDCoreInit.x; Stage Manager's desktop has its own restore)
            script();
            while (gQueue.count && !gDead) {
                NSArray *next = nil;
                for (NSArray *e in gQueue) if (!next || [e[0] doubleValue] < [next[0] doubleValue] || ([e[0] doubleValue] == [next[0] doubleValue] && [e[1] longValue] < [next[1] longValue])) next = e;
                if ([next[0] doubleValue] > at + until) break;
                [gQueue removeObjectIdenticalTo:next];
                gNow = [next[0] doubleValue]; WriteReports();
                @autoreleasepool { ((void (^)(void))next[2])(); }
                SimStampNow();
            }
            gOut->coverAsked = gCoverAsked; gOut->saveOn = gWindowSaveOn; gOut->smDone = gSMRestoreDone; gOut->ended = gDead;
        }
        _exit(0);
    }
    int st = 0; waitpid(p, &st, 0);
    if (!WIFEXITED(st) || WEXITSTATUS(st)) { printf("FAIL  a start of the test ended by itself (%d)\n", st); fails++; }
    return *gOut;
}
static void At(double s, void (^b)(void)) { SimAfter(s, b); }   // (`s` seconds after the start, from a script)
static void Wake(void) { gDMScreenOff = NO; Post("com.apple.springboard.hasBlankedScreen"); }
static void Sleep(void) { gDMScreenOff = YES; Post("com.apple.springboard.hasBlankedScreen"); }
static void Unlock(void) { gLocked = NO; Post("com.apple.springboard.lockstate"); }
static void Fresh(void) {   // (an iPad with two windows saved, no mark, no report)
    char c[1200]; snprintf(c, sizeof c, "/bin/rm -rf '%s'/* '%s'", gDir, gReports); system(c);
    mkdir(gReports, 0755);
    [@{@"windows": @[@{@"bundle": @"a"}, @{@"bundle": @"b"}]} writeToFile:DMWindowStatePath() atomically:YES];
}
static BOOL MarkThere(void) { struct stat st; return stat("/tmp/macstatusbar-restore-guard", &st) == 0; }
#define LOST(o) ((o).saveOn && !(o).restored)   // (saving is on and nothing came back: the next window opened is saved over the ones of before)

int main(void) { @autoreleasepool {
    snprintf(gDir, sizeof gDir, "%s/rgd-%d", getenv("RGD_TMP") ?: "/tmp", getpid());
    mkdir(gDir, 0755); snprintf(gReports, sizeof gReports, "%s/reports", gDir);
    gOut = mmap(NULL, sizeof *gOut, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    Out o;

    printf("-- the usual start\n");
    Fresh(); o = Start(1000, 60, ^{ });
    check("unlocked: the windows come back at 3.5 s, saving goes on, no mark is left", o.restored == 1 && o.saveOn && fabs(o.restoredAt - 1003.5) < 0.01 && !MarkThere());
    Fresh(); o = Start(1000, 120, ^{ gLocked = YES; At(40, ^{ Unlock(); }); });
    check("locked for 40 s: they come back at the unlock", o.restored == 1 && fabs(o.restoredAt - 1040) < 0.01);
    // (677: an iPad without a passcode is never "locked" for SpringBoard, only dark or behind its Lock Screen)
    Fresh(); o = Start(1000, 9 * 3600, ^{ gDMScreenOff = YES; At(8 * 3600, ^{ gCover = YES; Wake(); }); At(8 * 3600 + 20, ^{ gCover = NO; Post("com.apple.springboard.lockstate"); }); });
    check("no passcode, SpringBoard started anew in the dark: no app is opened in the night, nor behind the Lock Screen", o.restored == 1 && o.restoredAt >= 1000 + 8 * 3600 + 20 && o.restoredAt < 1000 + 8 * 3600 + 23);

    Fresh(); o = Start(1000, 120, ^{ gLocked = YES; At(40, ^{ gCover = YES; Unlock(); }); At(41.5, ^{ gCover = NO; }); });
    check("unlocked while the Lock Screen still slides away: a moment after it is gone, not 2 s later over what the user opened", o.restored == 1 && o.restoredAt >= 1041.5 && o.restoredAt < 1041.9);
    Fresh(); o = Start(1000, 120, ^{ gLocked = YES; At(40, ^{ gCover = YES; Unlock(); }); At(40.6, ^{ gCover = NO; }); });
    check("... a quick one: within a quarter of a second", o.restored == 1 && o.restoredAt >= 1040.6 && o.restoredAt < 1041);
    Fresh(); o = Start(1000, 700, ^{ gCover = YES; At(600, ^{ gCover = NO; Post("com.apple.springboard.lockstate"); }); });
    check("no passcode, ten minutes at the Lock Screen with the screen on: a look every 2 s, not four a second, and they come back when it goes", o.restored == 1 && o.restoredAt >= 1600 && o.restoredAt < 1601 && o.coverAsked > 200 && o.coverAsked < 700);
    printf("-- locked for long (fault 1)\n");
    Fresh(); o = Start(1000, 22 * 60 + 60, ^{ gLocked = YES; At(30, ^{ Sleep(); }); At(21 * 60, ^{ Wake(); }); At(21 * 60 + 3, ^{ Unlock(); }); });
    check("locked for 21 min with the screen off: the windows come back at the unlock", o.restored == 1 && fabs(o.restoredAt - (1000 + 21 * 60 + 3)) < 0.01);
    check("  ... and nothing was saved over them", !LOST(o));
    Fresh(); o = Start(1000, 9 * 3600, ^{ gLocked = YES; At(30, ^{ Sleep(); });
        for (int h = 1; h < 8; h++) { At(h * 3600, ^{ Wake(); }); At(h * 3600 + 10, ^{ Sleep(); }); }   // (a notification lights the screen)
        At(8 * 3600, ^{ Wake(); }); At(8 * 3600 + 4, ^{ Unlock(); }); });
    check("a night on the charger, the screen lit seven times: they come back in the morning", o.restored == 1 && !LOST(o));
    check("  ... with a handful of looks (12 per 20 s of light at most, none in the dark)", o.looks < 80);
    Fresh(); o = Start(1000, 9 * 3600, ^{ gLocked = YES; At(30, ^{ Sleep(); }); At(8 * 3600, ^{ gLocked = NO; Post("com.apple.springboard.lockstate"); gDMScreenOff = NO; }); });
    check("only the lock's note comes: they come back too", o.restored == 1);
    Fresh(); o = Start(1000, 9 * 3600, ^{ gLocked = YES; At(30, ^{ Sleep(); }); At(8 * 3600, ^{ Wake(); }); At(8 * 3600 + 5, ^{ Post("com.apple.springboard.lockstate"); }); At(8 * 3600 + 5.1, ^{ gLocked = NO; }); });
    check("the lock's note comes a moment before the lock reads open: a look finds it within 2 s", o.restored == 1 && o.restoredAt < 1000 + 8 * 3600 + 7.2);
    Fresh(); o = Start(1000, 6 * 3600, ^{ gLocked = YES; });
    check("the screen on and locked for 6 h (what the limit is for): the looks end after 20 min", o.looks > 500 && o.looks <= 610);
    check("  ... and nothing is given up", !o.saveOn && !o.restored);
    Fresh(); o = Start(1000, 7 * 3600, ^{ gLocked = YES; At(6 * 3600, ^{ Unlock(); }); });
    check("  ... an unlock after that still brings them back", o.restored == 1);
    Fresh(); o = Start(1000, 3 * 3600, ^{ gLocked = YES; At(30, ^{ Sleep(); }); At(7200, ^{ Wake(); gOverlay = @1; gLocked = NO; Post("com.apple.springboard.lockstate"); }); At(7230, ^{ gOverlay = nil; }); });
    check("a menu of ours is open at the unlock: they come back once it is closed", o.restored == 1 && o.restoredAt >= 1000 + 7230 && o.restoredAt < 1000 + 7233);
    Fresh(); o = Start(1000, 3 * 3600, ^{ gLocked = YES; At(30, ^{ Sleep(); }); At(7200, ^{ Wake(); gOverlay = @1; Unlock(); }); At(7200 + 1500, ^{ gOverlay = nil; }); });
    check("  ... also one left open for 25 min", o.restored == 1 && o.restoredAt >= 1000 + 8700 && o.restoredAt < 1000 + 8703);

    printf("-- the last start ended in the middle of a restore (fault 6)\n");
    Fresh(); o = Start(1000, 60, ^{ gEndAfter = 1; });
    check("(a respring one second into the restore leaves its mark)", o.restored == 1 && o.ended && MarkThere());
    o = Start(1010, 60, ^{ });
    check("the start after it, no crash: the windows come back", o.restored == 1 && !LOST(o));
    check("  ... once a report could be there (8 s), and no mark is left", o.restoredAt >= 1018 && o.restoredAt < 1019 && !MarkThere());
    Fresh(); PendingReport(700, 701); PendingReport(995, 996); (void)Start(1000, 60, ^{ gEndAfter = 1; }); o = Start(1010, 60, ^{ });
    check("a crash from before that restore does not count", o.restored == 1);
    Fresh(); (void)Start(1000, 60, ^{ gEndAfter = 1; }); PendingReport(5000, 5001); o = Start(9000, 60, ^{ });
    check("nor one long after it, in a start that never got to its restore", o.restored == 1);
    Fresh(); { char p[900]; snprintf(p, sizeof p, "%s/SpringBoard.cpu_resource-2027-01-15-092000.ips", gReports); (void)Start(1000, 60, ^{ gEndAfter = 1; });
        struct timeval at[2] = { { (time_t)(kEpoch + 1004), 0 }, { (time_t)(kEpoch + 1004), 0 } };   // (written in the middle of that restore: only the name tells)
        FILE *f = (fopen)(p, "w"); if (f) fclose(f); utimes(p, at); snprintf(p, sizeof p, "%s/SpringBoardServices-2027-01-15-092000.ips", gReports); f = (fopen)(p, "w"); if (f) fclose(f); utimes(p, at); }
    o = Start(1010, 60, ^{ });
    check("a report of another kind or of another process does not count", o.restored == 1);

    printf("-- a real crash loop is still stopped\n");
    Fresh(); int n = 0, last = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; }); n += o.restored; if (!o.restored) { last = i + 1; break; } }
    check("windows that crash SpringBoard at every restore: one restore, the second start leaves them out (as up to 1.9.4)", n == 1 && last == 2 && o.saveOn && !MarkThere());
    Fresh(); n = 0; last = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; gReportLate = 10; }); n += o.restored; if (!o.restored) { last = i + 1; break; } }
    check("  ... the reports written 10 s after the crash, 7 s into the next start: the same", n == 1 && last == 2);
    Fresh(); n = 0; last = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 400, 390, ^{ gLocked = YES; gCrashAfter = 1; At(200, ^{ Unlock(); }); }); n += o.restored; if (!o.restored) { last = i + 1; break; } }
    check("  ... unlocked 200 s after each start: the second start too (up to 1.9.4 the mark was too old then, and it never stopped)", n == 1 && last == 2);
    Fresh(); n = 0; last = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; gReportLate = -1; }); n += o.restored; if (!o.restored) { last = i + 1; break; } }
    check("  ... no report is ever written: the third start leaves them out", n == 2 && last == 3);
    check("  ... and the start after that begins anew", Start(1100, 60, ^{ }).restored == 1);
    Fresh(); (void)Start(1000, 60, ^{ gEndAfter = 1; }); { char p[700]; snprintf(p, sizeof p, "%s/mobile-eksafemode", gDir); FILE *f = (fopen)(p, "w"); if (f) fclose(f); }
    o = Start(1010, 60, ^{ });
    check("Safe Mode's own file counts as a crash, at once", o.restored == 0 && o.saveOn);

    printf("-- Stage Manager's desktop\n"); gStageManager = YES;
    void (^ticks)(double) = ^(double until) { for (double s = 0.5; s < until; s += 0.5) At(s, ^{ if (!gDMScreenOff && !gSMRestoreDone) { DMSMRestoreDesktopTick(); if (gSMRestoreDone) gOut->smAsked = gAtHome && gDMWindowsRoomPending != -1 ? (int)(gNow - gStart) : -1; } }); };
    Fresh(); o = Start(1000, 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; ticks(30); });
    check("unlocked at the Home Screen: brought back after a second", o.smAsked == 1);
    Fresh(); o = Start(1000, 25 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gLocked = YES; At(21 * 60, ^{ gLocked = NO; }); ticks(22 * 60); });
    check("locked for 21 min first: brought back at the unlock", o.smAsked == 21 * 60);
    Fresh(); o = Start(1000, 25 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gCover = YES; At(23 * 60, ^{ gCover = NO; }); ticks(24 * 60); });
    check("  ... the Lock Screen still down over it: the same", o.smAsked == 23 * 60);
    Fresh(); o = Start(1000, 40 * 60, ^{ gDMWindowsRoomPending = 1; At(30 * 60, ^{ gAtHome = YES; }); ticks(35 * 60); });
    check("in an app for 30 min from the start on: the desktop is not opened behind the user's back any more", o.smDone && o.smAsked == -1);
    Fresh(); o = Start(1000, 30 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gEngineOff = YES; At(25 * 60, ^{ gEngineOff = NO; }); ticks(26 * 60); });
    check("Stage Manager off since the start, the iPad in use, switched on after 25 min: no window opens by itself", o.smDone && o.smAsked == -1);
    Fresh(); o = Start(1000, 20 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gEngineOff = YES; At(10 * 60, ^{ gEngineOff = NO; }); ticks(11 * 60); });
    check("  ... switched on after 10 min: brought back (as in 1.9.4)", o.smAsked == 10 * 60);
    Fresh(); o = Start(1000, 25 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gEngineOff = YES; gLocked = YES; At(21 * 60, ^{ gLocked = NO; }); At(21 * 60 + 5, ^{ gEngineOff = NO; }); ticks(22 * 60); });
    check("locked for 21 min, Stage Manager comes on 5 s after the unlock: brought back", o.smAsked == 21 * 60 + 5);
    Fresh(); o = Start(1000, 25 * 60, ^{ gAtHome = YES; gDMWindowsRoomPending = 1; gEngineOff = YES; At(5, ^{ gLocked = YES; }); At(21 * 60, ^{ gLocked = NO; }); At(21 * 60 + 5, ^{ gEngineOff = NO; }); ticks(22 * 60); });
    check("  ... the lock read as open in the first seconds of the start: the same", o.smAsked == 21 * 60 + 5);

    printf("-- Stage Manager's desktop, the last start ended while it came back\n");
    void (^home)(void) = ^{ gAtHome = YES; gDMWindowsRoomPending = 1; ticks(40); };
    #define SM_MARK() ({ struct stat st_; stat("/tmp/macstatusbar-smrestore-guard", &st_) == 0; })
    Fresh(); o = Start(1000, 60, home);
    check("the usual start: it comes back after a second, no mark is left 20 s later", o.smBack == 1 && o.smBackAt <= 1001.5 && !SM_MARK());
    check("  ... planned with SpringBoard's own number of windows", o.smCap == 7);
    Fresh(); o = Start(1000, 60, ^{ gSMLimitLater = YES; gCap = 4; At(8, ^{ DMSMLimitTick(); }); home(); });   // (the watcher's first look: 8 s after the start)
    check("iPadOS 18, where that number is read later: read before the desktop is planned (five to seven windows were given up at the fifth)", o.smBack == 1 && o.smBackAt <= 1001.5 && o.smCap == 7);
    Fresh(); o = Start(1000, 60, ^{ gSMLimitLater = YES; gCap = 4; gLocked = YES; At(8, ^{ DMSMLimitTick(); }); At(12, ^{ gLocked = NO; }); home(); });
    check("  ... locked until after the watcher's first look: as before", o.smBack == 1 && o.smBackAt >= 1012 && o.smCap == 7);
    Fresh(); o = Start(1000, 60, ^{ gEndAfter = 5; home(); });
    check("(a respring 5 s after it was asked for leaves its mark)", o.smBack == 1 && o.ended && SM_MARK());
    o = Start(1010, 60, home);
    check("a quick second respring, no crash: it comes back, once a report could be there (8 s)", o.smBack == 1 && !o.smSkipped && o.smBackAt >= 1018 && o.smBackAt < 1019 && !SM_MARK());
    Fresh(); (void)Start(1000, 60, ^{ gEndAfter = 5; home(); }); PendingReport(995, 996); PendingReport(1100, 1101); o = Start(2000, 60, home);
    check("a crash of before it, and one 100 s after it, do not count", o.smBack == 1);
    Fresh(); int sn = 0, sl = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; home(); }); sn += o.smBack; if (o.smSkipped) { sl = i + 1; break; } }
    check("a desktop that crashes SpringBoard at every start: the second start leaves it out (as up to 1.9.5)", sn == 1 && sl == 2 && !SM_MARK());
    Fresh(); sn = 0; sl = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; gReportLate = 10; home(); }); sn += o.smBack; if (o.smSkipped) { sl = i + 1; break; } }
    check("  ... the reports written 10 s after the crash: the same", sn == 1 && sl == 2);
    Fresh(); sn = 0; sl = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 60, ^{ gCrashAfter = 1; gReportLate = -1; home(); }); sn += o.smBack; if (o.smSkipped) { sl = i + 1; break; } }
    check("  ... no report is ever written: the third start leaves it out", sn == 2 && sl == 3);
    check("  ... and the start after that begins anew", Start(1100, 60, home).smBack == 1);

    printf("-- another display's desktop\n");
    void (^tv)(void) = ^{ gSMRestoreDone = YES; gPlugged[0] = YES; TVTicks(200); };
    #define TV_MARK() ({ struct stat st_; stat("/tmp/macstatusbar-mswtv-guard", &st_) == 0; })
    gStageManager = YES;
    Fresh(); o = Start(1000, 120, tv);
    check("the usual start: it comes back 3 s after it was seen, no mark is left 20 s later", o.tvBack[0] == 1 && fabs(o.tvBackAt[0] - 1004) < 0.01 && !TV_MARK());
    Fresh(); o = Start(1000, 120, ^{ tv(); At(10, ^{ gPlugged[0] = NO; }); At(12, ^{ gPlugged[0] = YES; }); });
    check("unplugged and plugged in again 6 s after it came back: it comes back again", o.tvBack[0] == 2 && !TV_MARK());
    void (^locked)(double) = ^(double until) { gPlugged[0] = YES; TVTicks(until + 100); At(until, ^{ gSMRestoreDone = YES; }); };   // (the iPad's own desktop comes back at the unlock)
    Fresh(); o = Start(1000, 300, ^{ locked(90); });
    check("the iPad locked for 90 s after the start: the display's desktop comes back after the unlock too", o.tvBack[0] == 1 && o.tvBackAt[0] >= 1090 && o.tvBackAt[0] < 1091 && !TV_MARK());
    Fresh(); o = Start(1000, 1700, ^{ locked(1500); });
    check("  ... for 25 min: the same", o.tvBack[0] == 1 && o.tvBackAt[0] < 2501);
    Fresh(); o = Start(1000, 300, ^{ locked(90); At(120, ^{ gPlugged[1] = YES; }); });
    check("  ... a second display plugged in half a minute later: that one 3 s after it", o.tvBack[0] == 1 && o.tvBack[1] == 1 && fabs(o.tvBackAt[1] - 1123) < 0.6);
    Fresh(); o = Start(1000, 300, ^{ locked(20); gTVStagesAt = 1000 + 85; });
    check("its stages read back only 65 s after the unlock: nothing opens by itself any more", o.tvBack[0] == 0);
    Fresh(); o = Start(1000, 300, ^{ tv(); gTVStagesAt = 1000 + 70; });
    check("  ... nor 69 s after it was connected, the iPad in use", o.tvBack[0] == 0);
    Fresh(); o = Start(1000, 26 * 60, ^{ gDMWindowsRoomPending = 1; gPlugged[0] = YES; TVTicks(25 * 60); for (double s = 0.5; s < 24 * 60; s += 5) At(s, ^{ if (!gSMRestoreDone) DMSMRestoreDesktopTick(); }); });
    check("the iPad's own desktop given up after 20 min of use: no window opens on the display by itself then", o.smDone && o.tvBack[0] == 0);
    Fresh(); o = Start(1000, 120, ^{ tv(); gPlugged[1] = YES; });
    check("two displays: both come back at once", o.tvBack[0] == 1 && o.tvBack[1] == 1 && fabs(o.tvBackAt[1] - 1004) < 0.01 && !TV_MARK());
    Fresh(); o = Start(1000, 120, ^{ tv(); At(15, ^{ gPlugged[1] = YES; }); At(26, ^{ gDead = YES; }); });
    check("  ... a second one 15 s later has the whole 20 s for its mark (a respring at 26 s leaves it)", o.tvBack[1] == 1 && o.ended && TV_MARK());
    Fresh(); o = Start(1000, 120, ^{ tv(); At(8, ^{ gDead = YES; }); });
    check("(a respring 4 s after it was asked for leaves its mark)", o.tvBack[0] == 1 && o.ended && TV_MARK());
    o = Start(1020, 120, tv);
    check("a respring, no crash: it comes back, once a report could be there (8 s)", o.tvBack[0] == 1 && o.tvBackAt[0] >= 1028 && o.tvBackAt[0] < 1029 && !TV_MARK());
    for (int which = 0; which < 2; which++) {
        Fresh(); sn = 0; sl = 0;
        for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 100, ^{ gTVCrashes = which; tv(); gPlugged[1] = YES; }); sn += o.tvBack[which]; if (!o.tvBack[0] && !o.tvBack[1]) { sl = i + 1; break; } }
        check(which ? "  ... the same when the second display's windows are the ones" : "windows that crash SpringBoard at every start: the second start leaves both displays empty", sn == 1 && sl == 2 && !TV_MARK());
    }
    Fresh(); sn = 0; sl = 0;
    for (int i = 0; i < 6; i++) { o = Start(1000 + i * 12, 100, ^{ gTVCrashes = 0; gReportLate = -1; tv(); }); sn += o.tvBack[0]; if (!o.tvBack[0]) { sl = i + 1; break; } }
    check("  ... no report is ever written: the third start leaves it out", sn == 2 && sl == 3);
    Fresh(); (void)Start(1000, 100, ^{ gTVCrashes = 0; tv(); }); o = Start(1012, 200, ^{ tv(); At(80, ^{ gPlugged[0] = NO; }); At(82, ^{ gPlugged[0] = YES; }); });
    check("left out after a crash, plugged in again more than a minute later: it comes back", o.tvBack[0] == 1 && o.tvBackAt[0] > 1012 + 82);

    char c[700]; snprintf(c, sizeof c, "/bin/rm -rf '%s'", gDir); system(c);
    printf("%s\n", fails ? "RESULT: FAIL" : "RESULT: PASS");
    return fails ? 1 : 0;
} }
