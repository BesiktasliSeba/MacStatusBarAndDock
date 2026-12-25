// test-webappstartcheck.m -- Mac test of the root helper's start check for web apps (1.9.5.2; 563 A5). At its start the helper hands a request that lay
// there to the web app tool and then lets the tool look at everything (reconcile-start: it also fetches a web engine that an update of the tweak
// brought). With a request there the tool was busy and the check was skipped for good; an open Settings > Web Apps page is enough for that.
// Run on the real code cut out of main.m by tools/test-webappstartcheck.sh (section.inc: the tool's start with its waiting list, the request, the
// start check; start.inc: the lines of the daemon's start) with the real common/WebAppRecord.h, a stand-in tool that writes down what it is asked and
// takes a moment, and stand-ins for mobile's preferences, the record, the answers and the look at Reynard. Each scenario is a process of its own.
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <spawn.h>
#include <fcntl.h>
#include <signal.h>
#include "../common/Asked.h"
#include "../common/WebAppsRule.h"
#include "../common/WebAppRecord.h"
extern char **environ;
#ifndef kMSBDEjectDomain
#define kMSBDEjectDomain "com.besiktasliseba.macstatusbaranddock"
#endif

// ---- stand-ins ----
static BOOL gVerbose = NO;
static void ELog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void ELog(NSString *fmt, ...) {
    if (!gVerbose) return;
    va_list ap; va_start(ap, fmt); NSString *l = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
    printf("      log: %s\n", l.UTF8String);
}
static NSString *gDir;
static const char *ToolPath(void) { return [gDir stringByAppendingPathComponent:@"tool"].fileSystemRepresentation; }
#define kWebAppTool ToolPath()
static int RootsLstat(const char *p, struct stat *st) { int r = lstat(p, st); if (r == 0) st->st_uid = 0; return r; }   // (root's file on the iPad)
#define lstat(p, st) RootsLstat(p, st)
#define kWebAppToolProcType 0x00000100
#define posix_spawnattr_setprocesstype_np gNoProcType
static int (*volatile gNoProcType)(posix_spawnattr_t *, const int) = NULL;
#define kWebAppWaitingMax 8
#define kWorkWebApp 32u
static unsigned gPendingWork = 0;
static void StartOverIfPrefsDaemonRestarted(unsigned work) { (void)work; }
static NSDictionary *gRequest = nil;   // (mobile's preferences: the one key)
static CFPropertyListRef PrefsCopy(void) { return gRequest ? CFBridgingRetain(gRequest) : NULL; }
#define CFPreferencesSynchronize(d, u, h) ((void)(d))
#define CFPreferencesCopyValue(k, d, u, h) ((void)(k), PrefsCopy())
#define CFPreferencesSetValue(k, v, d, u, h) do { (void)(k); gRequest = nil; } while (0)
static BOOL gOld = NO;   // (the request is one of the version before: it lay in mobile's preferences)
static NSDictionary *Asked(const char *kind, CFStringRef key, BOOL *old) { NSDictionary *d = gRequest; gRequest = nil; *old = d && gOld; return d; }   // (the question's folder: tools/test-asked.sh)
static NSDictionary *gRecord = nil;
#define MSBDWebAppRecordRead(path, owner, why) ((void)(why), gRecord)
static NSMutableArray<NSString *> *gAnswers;
static void WebAppWriteAnswer(NSString *rid, NSString *line) { [gAnswers addObject:[NSString stringWithFormat:@"%@ %@", rid, line]]; }
static NSMutableArray<NSArray<NSString *> *> *gWebAppWaiting;
static dispatch_queue_t gWebAppQueue;
static volatile int gWebAppBusy = 0;
static BOOL gLinksLook = NO;
static NSMutableArray<NSString *> *gLooks;   // (the look at Reynard: when it was asked for, and what had run by then)
static NSArray<NSString *> *Runs(void);
static void LinksWatch(void) {}
static void LinksLookIn(double seconds) { gLinksLook = NO; [gLooks addObject:[NSString stringWithFormat:@"%.0f after %lu", seconds, (unsigned long)Runs().count]]; }

#include "section.inc"
static void DaemonStart(void) {
#include "start.inc"
}

// ---- the scenarios ----
static NSArray<NSString *> *Runs(void) {
    NSString *s = [NSString stringWithContentsOfFile:[gDir stringByAppendingPathComponent:@"runs"] encoding:NSUTF8StringEncoding error:nil] ?: @"";
    NSMutableArray *a = [[s componentsSeparatedByString:@"\n"] mutableCopy]; [a removeObject:@""];
    return a;
}
static int gN = 0;
static NSDictionary *Request(NSString *verb, NSDictionary *args, double age) {   // (the shape Settings writes)
    NSMutableDictionary *d = [@{ @"id": [NSString stringWithFormat:@"0123456789abcdef0123%012d", ++gN], @"verb": verb, @"at": @([[NSDate date] timeIntervalSince1970] - age) } mutableCopy];
    if (args) d[@"args"] = args;
    return d;
}
static void Ask(NSDictionary *r) { gRequest = r; WebAppRequest(@"Settings"); }
static void Turn(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static void UntilRuns(NSUInteger n) { for (int i = 0; i < 400 && Runs().count < n; i++) Turn(0.02); }
static void UntilQuiet(void) { int still = 0; for (int i = 0; i < 600 && still < 25; i++) { Turn(0.02); still = gWebAppBusy ? 0 : still + 1; } }   // (0.5 s with nothing running)
static int gFails = 0;
static void Row(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) { gFails++; printf("      ran: %s; looks: %s\n", [Runs() componentsJoinedByString:@" | "].UTF8String, [gLooks componentsJoinedByString:@" | "].UTF8String); } }
static BOOL Ran(NSArray<NSString *> *want) { return [Runs() isEqualToArray:want]; }

int main(int argc, char **argv) { @autoreleasepool {
    if (argc < 3) return 2;
    int n = atoi(argv[1]); gDir = @(argv[2]); gVerbose = getenv("MSBD_TEST_VERBOSE") != NULL;
    setenv("MSBD_TEST_RUNS", [gDir stringByAppendingPathComponent:@"runs"].fileSystemRepresentation, 1);
    setvbuf(stdout, NULL, _IOLBF, 0);
    gAnswers = [NSMutableArray array]; gLooks = [NSMutableArray array];
    gWebAppQueue = dispatch_queue_create("msbd.webapp", DISPATCH_QUEUE_SERIAL);
    gRecord = @{ @"apps": @[ @{ @"id": @"one" } ] };
    if (n == 1) {
        gRequest = Request(@"reconcile", nil, 1);
        DaemonStart(); UntilQuiet();
        Row(Ran(@[ @"reconcile", @"reconcile-start" ]), @"a look from an open Web Apps page lies there at the helper's start: the start check follows it");
    } else if (n == 2) {
        gRequest = Request(@"engine", @{ @"do": @"get" }, 1);
        DaemonStart(); UntilRuns(1);
        Ask(Request(@"list", nil, 0)); Ask(Request(@"probe", nil, 0));
        UntilQuiet();
        Row(Ran(@[ @"engine get", @"list", @"probe", @"reconcile-start" ]), @"requests that came meanwhile go first, in order, then the start check, one at a time");
        Ask(Request(@"list", nil, 0)); UntilQuiet();
        Row(Runs().count == 5 && [Runs().lastObject isEqual:@"list"], @"the start check comes once: a later request brings none");
        Row(gAnswers.count == 0, @"no request is refused on the way");
    } else if (n == 3) {
        DaemonStart(); UntilQuiet();
        Row(Ran(@[ @"reconcile-start" ]) && [gLooks isEqual:@[ @"5 after 0" ]], @"nothing lies there: the start check runs at once, and once");
    } else if (n == 4) {
        gRequest = Request(@"list", nil, 3600);
        DaemonStart(); UntilQuiet();
        Row(Ran(@[ @"reconcile-start" ]) && gAnswers.count == 1, @"a request too old is refused and the start check runs at once, and once");
    } else if (n == 5) {
        gRecord = @{ @"apps": @[] }; gRequest = Request(@"list", nil, 1);
        DaemonStart(); UntilQuiet();
        Row(Ran(@[ @"list" ]), @"no web apps: the request is answered and no start check runs");
    } else if (n == 6) {
        gRequest = Request(@"reconcile", nil, 1);
        DaemonStart(); UntilRuns(1); gLinksLook = YES;   // (Reynard changed while the tool ran)
        UntilRuns(2); Ask(Request(@"list", nil, 0));     // (a tap while the start check runs waits for it)
        UntilQuiet();
        Row(Ran(@[ @"reconcile", @"reconcile-start", @"list" ]), @"a request that comes while the start check runs is done after it");
        Row(gLooks.count == 2 && [gLooks[1] isEqual:@"0 after 3"] && !gLinksLook, @"a look at Reynard asked for meanwhile is not lost: it comes when the tool is free");
    } else if (n == 7) {
        gOld = YES; gRequest = Request(@"list", nil, 1);
        DaemonStart(); UntilQuiet();
        Row(Ran(@[ @"reconcile-start" ]) && gAnswers.count == 1 && [gAnswers[0] hasSuffix:@MSBDAskedOldLine], @"a request the version before left: answered, never acted on, and the start check runs at once");
    }
    return gFails ? 1 : 0;
} }
