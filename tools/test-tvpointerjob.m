// test-tvpointerjob.m: the root helper's part of Rotation (macsettings/sshtoggled/TVPointer.h, the real file) with a stand-in of msbdtvpointer: when it
// runs, what a crash of it does, and that nothing of it stays. The program itself needs iPadOS's event system; its rules are in test-tvturnpointer.
#import <Foundation/Foundation.h>
#include <spawn.h>
#include <notify.h>
#include <signal.h>
#include <errno.h>
#include <fcntl.h>
#include <time.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
extern char **environ;
static NSMutableArray *gLog; static void ELog(NSString *fmt, ...) { va_list a; va_start(a, fmt); [gLog addObject:[[NSString alloc] initWithFormat:fmt arguments:a]]; va_end(a); }
static char gTool[1024];
#define kTVPointerTool gTool
#define kTVPointerOwner getuid()
// (a word of -1 must never reach this Mac's processes from a broken copy: the file under test signals and waits through these, which refuse it and count)
static int gWild; static int TKill(pid_t p, int s) { if (p < 2) { gWild++; return p == -1 && s == 0 ? 0 : -1; } return kill(p, s); }
static pid_t TWait(pid_t p, int *st, int how) { if (p < 2) { gWild++; if (how & WNOHANG) return 0; errno = ECHILD; return -1; } return waitpid(p, st, how); }
#define kill TKill
#define waitpid TWait
#include "TVPointer.h"
#undef kill
#undef waitpid
static int bad; static int gRun, gLive, gPosts;
#define ROW(ok, ...) do { int ok_ = (ok); printf("%s  ", ok_ ? "PASS" : "FAIL"); printf(__VA_ARGS__); printf("\n"); bad += !ok_; } while (0)
static void spin(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]]; }
static BOOL until(double s, BOOL (^is)(void)) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (!is() && end.timeIntervalSinceNow > 0) spin(0.02); return is(); }
static void ask(pid_t pid) { notify_set_state(gRun, (uint64_t)pid); notify_post(MSBD_TURN_RUN); }
static pid_t live(void) { uint64_t v = 0; notify_get_state(gLive, &v); return (pid_t)v; }
static BOOL up(pid_t p) { return p > 1 && kill(p, 0) == 0; }
static BOOL another(pid_t a) { pid_t l = live(); return l != a && up(l); }   // (the word read once: read twice, the old program could take it back in between, and that looked like a new one)
static pid_t sleeper(void) { pid_t p; char *a[] = { "sleep", "100", NULL }; posix_spawn(&p, "/bin/sleep", NULL, NULL, a, environ); return p; }
static int second(char **argv);
int main(int argc, char **argv) { @autoreleasepool {
    if (argc > 2) return second(argv);
    gLog = [NSMutableArray array]; snprintf(gTool, sizeof gTool, "%s", argv[1]); (void)argc;
    notify_register_check(MSBD_TURN_RUN, &gRun); notify_register_check(MSBD_TURN_LIVE, &gLive); notify_set_state(gRun, 0); notify_set_state(gLive, 0); int t;
    notify_register_dispatch(MSBD_TURN_LIVE, &t, dispatch_get_main_queue(), ^(int x) { gPosts++; });
    TVPointerStart(); spin(0.3);
    ROW(!gTVPid && !live() && !gLog.count, "no display turned: nothing runs, nothing is written");
    gLog.array = @[]; for (int i = 0; i < 3; i++) { notify_set_state(gRun, (uint64_t[]){ 0xffffffffull, 0x80000000ull, 0x1000000ffull }[i]); notify_post(MSBD_TURN_RUN); spin(0.2); }
    ROW(!gWild && !gTVPid && !gLog.count, "a word that is no process (every one, a group, more than one can be): nobody asked, nothing started (%d)", gWild); ask(0); spin(0.1);
    pid_t sb = sleeper(); ask(sb); until(3, ^{ return (BOOL)up(live()); }); pid_t a = live();
    ROW(up(a) && a == gTVPid && gTVFor == sb, "a display turned: the program runs for this SpringBoard");
    ask(sb); spin(0.3); ROW(live() == a && gTVPid == a, "the same wish again: the same program");
    gPosts = 0; if (a > 1) kill(a, SIGKILL); double from = CFAbsoluteTimeGetCurrent(); until(2, ^{ return (BOOL)(gPosts > 0); }); double took = CFAbsoluteTimeGetCurrent() - from; until(3, ^{ return another(a); });
    ROW(took < 0.5 && up(live()) && live() != a, "killed: pointeruid hears of it (%.0f ms), and it is started again", took * 1000);
    a = live(); gPosts = 0; ask(0); until(3, ^{ return (BOOL)(!gTVPid); }); ROW(!up(a) && !live() && !gTVPid && gPosts >= 1, "Standard, the cable out or the iPad locked: it ends, and its word with it");
    ask(sb); until(3, ^{ return (BOOL)up(live()); }); a = live(); kill(sb, SIGKILL); waitpid(sb, NULL, 0); ask(sb); until(3, ^{ return (BOOL)(!gTVPid); });
    ROW(!up(a) && !gTVPid && !live(), "SpringBoard gone, its wish still standing: the program ends and is not started for it");
    sb = sleeper(); pid_t sb2 = sleeper(); ask(sb); until(3, ^{ return (BOOL)up(live()); }); a = live(); ask(sb2); until(3, ^{ return another(a); });
    ROW(!up(a) && gTVFor == sb2 && up(live()), "another SpringBoard: a program of its own, the old one ended");
    ask(0); until(3, ^{ return (BOOL)(!gTVPid); }); setenv("STANDIN_CRASHES", "1", 1); [gLog removeAllObjects]; ask(sb2); spin(3);
    NSUInteger starts = [[gLog filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF CONTAINS 'started'"]] count], given = [[gLog filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF CONTAINS 'does not stay'"]] count];
    ROW(starts == 4 && given == 1 && !gTVPid && !live(), "it ends at once every time: tried %lu times, then left alone", (unsigned long)starts);
    unsetenv("STANDIN_CRASHES"); ask(0); spin(0.2); setenv("STANDIN_OTHER", "1", 1); [gLog removeAllObjects]; ask(sb2); spin(1.5);
    starts = [[gLog filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF CONTAINS 'started'"]] count];
    ROW(starts == 1 && !gTVPid && !live(), "a mouse is connected that it cannot have: it says so and is left alone at once"); unsetenv("STANDIN_OTHER"); ask(0); spin(0.2); ask(sb2); until(3, ^{ return (BOOL)up(live()); }); ROW(up(live()), "the display turned again later: tried anew");
    ask(0); until(3, ^{ return (BOOL)(!gTVPid); }); setenv("STANDIN_DEAF", "1", 1); ask(sb2); until(3, ^{ return (BOOL)up(live()); }); a = live(); ask(0); until(5, ^{ return (BOOL)(!gTVPid); });
    ROW(!up(a) && !live(), "a program that does not hear the wish to end is ended"); unsetenv("STANDIN_DEAF");
    ask(sb2); until(3, ^{ return (BOOL)up(live()); });   // (the helper starts over in the same process, as main.m's StartOverIfPrefsDaemonRestarted: its program is still its child; the words are held by a child meanwhile)
    char n[4][16]; snprintf(n[0], 16, "%d", bad); snprintf(n[1], 16, "%d", live()); snprintf(n[2], 16, "%d", sb); snprintf(n[3], 16, "%d", sb2);
    fflush(stdout); char *again[] = { argv[0], argv[1], n[0], n[1], n[2], n[3], NULL }; execv(argv[0], again); return 98;
} }
static int second(char **argv) {
    bad = atoi(argv[2]); pid_t a = (pid_t)atoi(argv[3]), sb = (pid_t)atoi(argv[4]), sb2 = (pid_t)atoi(argv[5]); snprintf(gTool, sizeof gTool, "%s", argv[1]); gLog = [NSMutableArray array];
    notify_register_check(MSBD_TURN_RUN, &gRun); notify_register_check(MSBD_TURN_LIVE, &gLive); notify_set_state(gLive, (uint64_t)a); notify_set_state(gRun, (uint64_t)sb2);
    // (an update has put a new file in the program's place meanwhile, as dpkg does: it is still ours)
    NSString *file = @(gTool), *next = [file stringByAppendingString:@".new"]; NSFileManager *fm = [NSFileManager defaultManager]; struct stat was, is; stat(gTool, &was);
    [fm copyItemAtPath:file toPath:next error:nil]; BOOL put = rename(next.fileSystemRepresentation, gTool) == 0 && stat(gTool, &is) == 0 && is.st_ino != was.st_ino;
    TVPointerStart(); until(4, ^{ return another(a); });
    ROW(put, "(the program's file is a new one)");
    ROW(!up(a) && up(live()) && gTVPid == live(), "the helper started over: one program, not two");
    chmod(gTool, 0777); ask(0); until(3, ^{ return (BOOL)(!gTVPid); }); [gLog removeAllObjects]; ask(sb2); spin(0.4); ROW(!gTVPid && !live(), "a program file that others may write is not started"); chmod(gTool, 0755);
    ask(0); until(3, ^{ return (BOOL)(!gTVPid); }); gWild = 0; notify_set_state(gLive, 0xffffffffull); TVPointerStart(); spin(0.3); ROW(!gWild && !gTVPid, "the helper starts and the program's word names every process: nobody is waited for, nobody gets a signal (%d)", gWild); gTVPid = 0;
    // (it ended while the helper started over: nobody has waited for it yet)
    notify_set_state(gRun, 0); pid_t dead; char *da[] = { gTool, NULL }; setenv("STANDIN_OTHER", "1", 1); posix_spawn(&dead, gTool, NULL, NULL, da, environ); unsetenv("STANDIN_OTHER"); usleep(300000);
    notify_set_state(gLive, (uint64_t)dead); TVPointerStart(); spin(0.3); int left = 0; pid_t still = waitpid(dead, &left, WNOHANG);
    ROW(still == -1 && errno == ECHILD && !gTVPid && !live(), "the helper starts over and its program has ended meanwhile: it is waited for, its word taken back"); gTVPid = 0;
    // (a program by that name that is not this helper's child)
    char *sh[] = { "sh", "-c", "\"$0\" >/dev/null 2>&1 & ", gTool, NULL }; pid_t s; notify_set_state(gLive, 0); posix_spawn(&s, "/bin/sh", NULL, NULL, sh, environ); waitpid(s, NULL, 0); until(3, ^{ return (BOOL)up(live()); }); pid_t orphan = live(); spin(0.1);
    TVPointerStart(); spin(0.3); ROW(up(orphan) && !gTVPid && !live(), "the helper starts and the word names a program by that name that is not its own: let alone, the word taken back"); if (orphan > 1) kill(orphan, SIGKILL); gTVPid = 0;
    // (the number left there is another program's by now, here another child of this helper's: it is left alone)
    pid_t other = sleeper(); [gLog removeAllObjects]; notify_set_state(gLive, (uint64_t)other); TVPointerStart(); spin(0.3);
    ROW(up(other) && !gTVPid && !live(), "the helper starts and the program's word names another program, nobody asks: that one is let alone, the word is taken back");
    notify_set_state(gRun, (uint64_t)sb2); notify_set_state(gLive, (uint64_t)other); TVPointerStart(); until(4, ^{ return (BOOL)(up(live()) && live() != other); }); spin(0.3);
    ROW(up(other) && up(live()) && live() != other && gTVPid == live(), "the same with a display turned: the pointer program is started beside it, the other one runs on"); kill(other, SIGKILL);
    ask(0); spin(0.3); kill(sb, SIGKILL); kill(sb2, SIGKILL); if (gTVPid) kill(gTVPid, SIGKILL); notify_set_state(gRun, 0); notify_set_state(gLive, 0);
    printf("%d row(s) failed\n", bad); return bad;
}
