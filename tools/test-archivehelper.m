// test-archivehelper.m -- see test-archivehelper.sh: Finder's end (statusbar/ArchiveChannel.h) against the real msbdarchive, on this Mac.
#import <Foundation/Foundation.h>
#include <spawn.h>
#include <sys/wait.h>
#define MSBD_ARCH_TEST 1
#define MSBD_ARCH_WAIT 4
#include <libproc.h>
#include "../common/ArchiveRule.h"
extern char **environ;
static NSString *T, *gHelper; static int fails, gAsk = 1;
static NSString *MSBDArchFolder(void) { return [T stringByAppendingPathComponent:@"chan"]; }
static const char *gWho; static int gNoMore;
static const char *MSBDArchHelper(void) { return gWho ?: gHelper.fileSystemRepresentation; }
static void MSBDArchAskNoMore(NSString *rid) { gNoMore++; }
static BOOL MSBDArchAsk(NSString *rid) {   // (what the root helper does: runs msbdarchive with the id, waits for it)
    if (!gAsk) return NO;
    if (gAsk == 2) return YES;   // (asked, and nothing comes)
    char *av[] = { (char *)gHelper.UTF8String, (char *)rid.UTF8String, NULL }; pid_t p; int st = -1;
    if (posix_spawn(&p, gHelper.UTF8String, NULL, NULL, av, environ)) return NO;
    waitpid(p, &st, 0); if (st) printf("      the first stage: %d\n", st);
    return YES;
}
#include "../statusbar/ArchiveChannel.h"
static void ok(BOOL g, NSString *w) { printf("%s  %s\n", g ? "PASS" : "FAIL", w.UTF8String); if (!g) fails++; }
static NSString *At(NSString *n) { return [T stringByAppendingPathComponent:n]; }
static int gCode, gProgress, gAsked, gAgain; static NSString *gDetail, *gStageAt, *gStageAs; static NSDictionary *gEnd; static NSMutableArray *gGot; static BOOL gBeside, gDirty;
static NSUInteger Count(NSString *d) { return [NSFileManager.defaultManager contentsOfDirectoryAtPath:d error:nil].count; }
// (its folder, as Finder makes it: named with the job's id in our folder, or beside the archive on a drive)
static NSString *Mine(MSBDArchJob *j) { NSString *p = gBeside ? At([@kMSBDArchiveStageName stringByAppendingString:j.rid]) : [MSBDArchFolder() stringByAppendingPathComponent:j.rid]; mkdir(MSBDArchFolder().UTF8String, 0700); mkdir(p.UTF8String, 0700); return p; }
static double Do(NSDictionary *job, NSArray *passes, double cancelAfter) {
    MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:job]; __block BOOL done = NO; gProgress = gAsked = gAgain = 0; gGot = [NSMutableArray array]; NSDate *t0 = NSDate.date;
    if (gStageAt) [NSFileManager.defaultManager removeItemAtPath:gStageAt error:nil];
    gStageAt = nil; if (![job[@"op"] isEqual:@"list"]) { gStageAt = Mine(j); if (gDirty) mkdir([gStageAt stringByAppendingPathComponent:@"old"].UTF8String, 0755); [j set:@"stage" to:gStageAs ?: gStageAt]; }
    j.progress = ^(unsigned long long d, unsigned long long t, NSUInteger n, NSString *name) { gProgress++; };
    j.entries = ^(NSArray *r) { [gGot addObjectsFromArray:r]; };
    j.password = ^(BOOL again, void (^a)(NSString *)) { gAsked++; if (again) gAgain++; a(gAsked <= (int)passes.count ? passes[gAsked - 1] : nil); };
    j.big = ^(unsigned long long u, unsigned long long p, NSUInteger n, void (^a)(BOOL)) { a(NO); };
    j.ended = ^(int c, NSString *d, NSDictionary *e) { gCode = c; gDetail = d; gEnd = e; done = YES; };
    [j start];
    if (cancelAfter >= 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(cancelAfter * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [j cancel]; });
    while (!done && -t0.timeIntervalSinceNow < 60) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    if (!done) { gCode = -9; ok(NO, @"      (no end within 60 s)"); }
    return -t0.timeIntervalSinceNow;
}
static NSString *Out(NSString *n, NSString *to) { return rename([gStageAt stringByAppendingPathComponent:n].UTF8String, to.UTF8String) == 0 ? to : nil; }   // (made: brought to its place)
int main(int c, char **v) { @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    T = @(v[1]); gHelper = @(v[2]); setenv("MSBD_ARCH_FOLDER", MSBDArchFolder().UTF8String, 1); char me[4 * PATH_MAX] = ""; proc_pidpath(getpid(), me, sizeof me - 1); setenv("MSBD_ARCH_PEER", me, 1);
    NSFileManager *fm = NSFileManager.defaultManager; NSString *src = At(@"Things"), *zip = At(@"Things.zip"), *lock = At(@"Locked.zip");
    [fm createDirectoryAtPath:[src stringByAppendingPathComponent:@"in"] withIntermediateDirectories:YES attributes:nil error:nil];
    for (int i = 0; i < 1200; i++) [[NSString stringWithFormat:@"file %d", i] writeToFile:[src stringByAppendingFormat:@"/in/Işık %d.txt", i] atomically:NO encoding:NSUTF8StringEncoding error:nil];
    // (a socket and a folder of a SpringBoard that ended in the middle)
    [fm createDirectoryAtPath:[MSBDArchFolder() stringByAppendingPathComponent:@"0000/half"] withIntermediateDirectories:YES attributes:nil error:nil];
    double took = Do(@{ @"op": @"pack", @"items": @[ src ], @"out": @"a.zip" }, nil, -1); Out(@"a.zip", zip);
    ok(gCode == 0 && [fm fileExistsAtPath:zip] && [gEnd[@"n"] intValue] == 1202, [NSString stringWithFormat:@"an archive made through the helper (code %d, %@ items, %.2f s)", gCode, gEnd[@"n"], took]);
    ok(Count(MSBDArchFolder()) == 1, @"what an earlier SpringBoard left is swept, and no socket stays"); struct stat st; stat(MSBDArchFolder().UTF8String, &st); ok((st.st_mode & 0777) == 0700, @"the folder is ours alone");
    Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == 0 && gGot.count == 1202 && [[gGot.lastObject firstObject] intValue] == 1201, [NSString stringWithFormat:@"its list, in pieces: %lu rows", gGot.count]);
    NSString *s; Do(@{ @"op": @"unpack", @"path": zip }, nil, -1);
    s = gStageAt; ok(gCode == 0 && [[NSString stringWithContentsOfFile:[s stringByAppendingPathComponent:@"Things/in/Işık 7.txt"] encoding:NSUTF8StringEncoding error:nil] isEqualToString:@"file 7"], @"unpacked");
    uint32_t pick[1] = { 0 }; Do(@{ @"op": @"list", @"path": zip }, nil, -1); for (NSArray *r in gGot) if ([[r[1] precomposedStringWithCanonicalMapping] hasSuffix:@"/Işık 44.txt"]) pick[0] = [r[0] unsignedIntValue];
    Do(@{ @"op": @"unpack", @"path": zip, @"pick": [NSData dataWithBytes:pick length:4], @"strip": @"Things/in/" }, nil, -1); s = gStageAt;
    ok(gCode == 0 && Count(s) == 1 && [fm fileExistsAtPath:[s stringByAppendingPathComponent:@"Işık 44.txt"]], [NSString stringWithFormat:@"one file taken out (code %d %@, number %u, there: %@)", gCode, gDetail ?: @"", pick[0], [[fm subpathsAtPath:s] componentsJoinedByString:@", "]]);
    Do(@{ @"op": @"pack", @"items": @[ src ], @"out": @"a.zip", @"pass": @"Şifre 1" }, nil, -1); Out(@"a.zip", lock); ok(gCode == 0, @"one with a password made");
    Do(@{ @"op": @"unpack", @"path": lock }, @[ @"no", @"Şifre 1" ], -1); s = gStageAt; ok(gCode == 0 && gAsked == 2 && gAgain == 1 && Count(s) == 1, [NSString stringWithFormat:@"  ... a wrong one, then the right one (asked %d, \"again\" %d, code %d)", gAsked, gAgain, gCode]);
    Do(@{ @"op": @"unpack", @"path": lock }, @[], -1); s = gStageAt; ok(gCode == MSBD_ARCH_CANCELLED && Count(s) == 0, @"  ... Cancel at the password: nothing left");
    // Cancel in the middle of a long one
    NSFileHandle *f; [fm createFileAtPath:At(@"large") contents:nil attributes:nil]; f = [NSFileHandle fileHandleForWritingAtPath:At(@"large")]; NSMutableData *r = [NSMutableData dataWithLength:8 << 20]; for (int i = 0; i < 12; i++) { arc4random_buf(r.mutableBytes, r.length); [f writeData:r]; } [f closeFile];
    took = Do(@{ @"op": @"pack", @"items": @[ At(@"large") ], @"out": @"a.zip" }, nil, 0.8); ok(gCode == MSBD_ARCH_CANCELLED && took < 3.5 && Count(gStageAt) == 0, [NSString stringWithFormat:@"Cancel in the middle: at an end after %.2f s, no half archive (code %d, %d progress reports)", took, gCode, gProgress]);
    took = Do(@{ @"op": @"pack", @"items": @[ At(@"large") ], @"out": @"a.zip" }, nil, -1); Out(@"a.zip", At(@"large.zip")); ok(gCode == 0 && gProgress > 2 && gProgress < took * 11 + 3, [NSString stringWithFormat:@"progress: %d reports in %.1f s, ten a second at most", gProgress, took]);
    int left = 0;
    // the helper killed in the middle; a helper that stands still
    for (int hang = 0; hang < 2; hang++) {
        NSDate *t0 = NSDate.date; __block BOOL done = NO; __block int code = -1; 
        MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"pack", @"items": @[ At(@"large") ], @"out": @"a.zip" }]; NSString *own = Mine(j); [j set:@"stage" to:own]; __block BOOL did = NO;
        j.progress = ^(unsigned long long d, unsigned long long t, NSUInteger n, NSString *name) { if (did || !d) return; did = YES; pid_t p = [[j valueForKey:@"pid"] intValue]; kill(p, hang ? SIGSTOP : SIGKILL); if (hang) [j cancel]; };
        j.ended = ^(int cc, NSString *d, NSDictionary *e) { code = cc; done = YES; }; [j start];
        while (!done && -t0.timeIntervalSinceNow < 30) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        ok(done && did && code == (hang ? MSBD_ARCH_CANCELLED : MSBD_ARCH_GONE), [NSString stringWithFormat:hang ? @"a helper that stands still: Cancel ends it anyway (code %d, %.1f s)" : @"a helper that dies: said, Finder goes on (code %d, %.1f s)", code, -t0.timeIntervalSinceNow]); [fm removeItemAtPath:own error:nil];
    }
    setenv("MSBD_ARCH_MOST", "1000000", 1); Do(@{ @"op": @"unpack", @"path": At(@"large.zip") }, nil, -1); s = gStageAt; ok(gCode == MSBD_ARCH_MEMORY && (gEnd[@"n"] == nil || Count(s) == 0), [NSString stringWithFormat:@"over its memory: it ends itself and says so (code %d)", gCode]); unsetenv("MSBD_ARCH_MOST");
    // two at once
    __block int both = 0; for (int i = 0; i < 2; i++) { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"unpack", @"path": zip }]; NSString *st2 = Mine(j); [j set:@"stage" to:st2]; j.ended = ^(int cc, NSString *d, NSDictionary *e) { if (!cc && Count(st2) == 1) both++; }; [j start]; }
    for (NSDate *t0 = NSDate.date; both < 2 && -t0.timeIntervalSinceNow < 30; ) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; ok(both == 2, @"two at once: both done");
    // (which folder it writes into: the one Finder made for this very job, and only that)
    gBeside = YES; Do(@{ @"op": @"unpack", @"path": zip }, nil, -1); ok(gCode == 0 && Count(gStageAt) == 1, @"beside the archive, as on a drive: its own folder there"); gBeside = NO;
    { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"unpack", @"path": zip }]; NSString *leaf = [@kMSBDArchiveStageName stringByAppendingString:j.rid], *d1 = At(@"disk"), *l1 = At(@"way"); mkdir(d1.UTF8String, 0755); mkdir([d1 stringByAppendingPathComponent:leaf].UTF8String, 0700); symlink(d1.UTF8String, l1.UTF8String);
      [j set:@"stage" to:[l1 stringByAppendingPathComponent:leaf]]; __block int code = -1; j.ended = ^(int cc, NSString *d, NSDictionary *e) { code = cc; }; [j start];
      for (NSDate *t0 = NSDate.date; code < 0 && -t0.timeIntervalSinceNow < 20; ) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; ok(code == MSBD_ARCH_WRITE && Count([d1 stringByAppendingPathComponent:leaf]) == 0, @"  ... reached through a link on the way: not written into"); unlink(l1.UTF8String); [fm removeItemAtPath:d1 error:nil]; }
    gStageAs = At(@"free"); mkdir(gStageAs.UTF8String, 0700); Do(@{ @"op": @"unpack", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_WRITE && Count(gStageAs) == 0, @"a folder that isn’t this job’s: not written into");
    Do(@{ @"op": @"pack", @"items": @[ src ], @"out": @"a.zip" }, nil, -1); ok(gCode == MSBD_ARCH_WRITE && Count(gStageAs) == 0, @"  ... nor for an archive that is made"); gStageAs = nil;
    gDirty = YES; Do(@{ @"op": @"unpack", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_WRITE && Count(gStageAt) == 1, @"one with something in it: not written into, and nothing in it is cleared away"); gDirty = NO;
    { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"unpack", @"path": zip }]; NSString *l = [MSBDArchFolder() stringByAppendingPathComponent:j.rid]; symlink(gStageAs.UTF8String ?: At(@"free").UTF8String, l.UTF8String); [j set:@"stage" to:l]; __block int code = -1; j.ended = ^(int cc, NSString *d, NSDictionary *e) { code = cc; }; [j start];
      for (NSDate *t0 = NSDate.date; code < 0 && -t0.timeIntervalSinceNow < 20; ) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; ok(code == MSBD_ARCH_WRITE && Count(At(@"free")) == 0, @"one that is a link: not written into"); unlink(l.UTF8String); }
    Do(@{ @"op": @"pack", @"items": @[ src ], @"out": @"../a.zip" }, nil, -1); ok(gCode == MSBD_ARCH_WRITE && Count(gStageAt) == 0, @"an archive’s name that is a path: refused");
    // (who is at the other end of the line)
    gWho = "/bin/ls"; Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_NOHELPER && !gGot.count, @"another program than msbdarchive comes: it hears nothing, whoever its user is"); gWho = NULL;
    setenv("MSBD_ARCH_PEER", "/bin/ls", 1); Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_NOHELPER && !gGot.count, @"another program than Finder listens: msbdarchive leaves at once"); setenv("MSBD_ARCH_PEER", me, 1);
    // (a stand-in where msbdarchive should be, as if a fault in it had been turned against Finder: rows that are none, rows without an end)
    NSString *real = gHelper; gHelper = @(v[3]); setenv("FAKE", "rows", 1); Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == 0 && gGot.count == 1 && [gGot[0][1] isEqualToString:@"good"], [NSString stringWithFormat:@"rows that are none are left out (code %d, %lu of 9 kept)", gCode, (unsigned long)gGot.count]);
    setenv("FAKE", "flood", 1); took = Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_LONG && gGot.count <= MSBD_ARCH_SHOWN, [NSString stringWithFormat:@"rows without an end: hung up on after %lu (code %d, %.1f s)", (unsigned long)gGot.count, gCode, took]);
    setenv("FAKE", "xml", 1); Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_GONE && !gGot.count, [NSString stringWithFormat:@"a message in another form than the two ends write: not read (code %d)", gCode]);
    {   // (one that hands its end of the line to a child and becomes msbdarchive itself: number and token are msbdarchive's now, the voice is not)
        setenv("FAKE", "becomes", 1); setenv("FAKE_REAL", real.UTF8String, 1); NSString *id16 = MSBDArchNewID(); struct sockaddr_un a; MSBDArchSocketAt(MSBDArchFolder().UTF8String, id16.UTF8String, &a);
        int l = socket(AF_UNIX, SOCK_STREAM, 0), num = 0; socklen_t nl = sizeof num; pid_t was = 0, p = 0; unlink(a.sun_path); bind(l, (struct sockaddr *)&a, sizeof a); listen(l, 2);
        char *av[] = { (char *)v[3], (char *)id16.UTF8String, NULL }; posix_spawn(&p, v[3], NULL, NULL, av, environ); int c2 = accept(l, NULL, NULL); char path[4096] = ""; 
        for (int i = 0; i < 100 && strcmp(path, real.UTF8String); i++) { usleep(50000); getsockopt(c2, SOL_LOCAL, LOCAL_PEERPID, &num, &nl); proc_pidpath(num, path, sizeof path - 1); }
        BOOL byNumber = !strcmp(path, real.UTF8String), byFile = MSBDArchPeerIs(c2, real.UTF8String, NO, &was), let = MSBDArchPeerIs(c2, real.UTF8String, YES, &was);
        ok(byNumber && byFile && !let, [NSString stringWithFormat:@"a program that has become msbdarchive behind its open line: its file says msbdarchive (%d, %d), and it is refused all the same, root never started it (let in: %d)", byNumber, byFile, let]);
        if (p > 1) { kill(p, SIGKILL); waitpid(p, NULL, 0); } NSDictionary *say = MSBDArchReceive(c2); if ([say[@"child"] intValue] > 1) kill([say[@"child"] intValue], SIGKILL); close(c2); close(l); unlink(a.sun_path);
    }
    gHelper = real;
    ok(!MSBDArchRows(@{ @"a": @1 }).count && !MSBDArchRows(nil).count, @"a list that is no list: no rows");
    // (a password goes also when the helper never comes)
    { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"pack", @"items": @[ src ], @"pass": @"never sent" }]; __block int code = -1; j.ended = ^(int cc, NSString *d, NSDictionary *e) { code = cc; }; gAsk = 0; [j start];
      for (NSDate *t0 = NSDate.date; code < 0 && -t0.timeIntervalSinceNow < 10; ) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; gAsk = 1; ok(code == MSBD_ARCH_NOHELPER && ![j valueForKey:@"job"], @"no helper: the job and its password are not kept"); }
    // (a helper that reads nothing, and more to say than the line takes: Cancel still ends it)
    { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"pack", @"items": @[ At(@"large") ], @"out": @"a.zip" }]; NSString *own = Mine(j); [j set:@"stage" to:own]; __block BOOL did = NO; __block int code = -1; NSDate *t0 = NSDate.date;
      j.progress = ^(unsigned long long d, unsigned long long t, NSUInteger n, NSString *name) { if (did || !d) return; did = YES; kill([[j valueForKey:@"pid"] intValue], SIGSTOP); dispatch_async(dispatch_get_global_queue(0, 0), ^{ [j performSelector:@selector(say:) withObject:@{ @"pass": [@"" stringByPaddingToLength:4 << 20 withString:@"x" startingAtIndex:0] }]; }); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ [j cancel]; }); };
      j.ended = ^(int cc, NSString *d, NSDictionary *e) { code = cc; }; [j start]; while (code < 0 && -t0.timeIntervalSinceNow < 15) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
      ok(did && code == MSBD_ARCH_CANCELLED, [NSString stringWithFormat:@"a helper that reads nothing while Finder is still writing to it: Cancel ends it (code %d, %.1f s)", code, -t0.timeIntervalSinceNow]); if (code < 0) kill([[j valueForKey:@"pid"] intValue], SIGKILL); [fm removeItemAtPath:own error:nil]; }
    gAsk = 0; took = Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_NOHELPER && took < 1, @"no root helper: said at once");
    gNoMore = 0; gAsk = 2; took = Do(@{ @"op": @"list", @"path": zip }, nil, -1); ok(gCode == MSBD_ARCH_NOHELPER && took > 3.5 && took < 6 && gNoMore == 1, [NSString stringWithFormat:@"it never comes: said after %.0f s, and its question is taken back", took]);
    for (NSString *n in [fm contentsOfDirectoryAtPath:MSBDArchFolder() error:nil]) if ([n hasSuffix:@".s"]) left++; ok(!left, @"no socket left behind");
    [fm removeItemAtPath:MSBDArchFolder() error:nil]; [@"x" writeToFile:MSBDArchFolder() atomically:NO encoding:NSUTF8StringEncoding error:nil]; ok(MSBDArchReady() && Count(MSBDArchFolder()) == 0, @"a file in our folder’s place: it is made again");
    NSTimeInterval now = 1000; NSString *rid = MSBDArchNewID();
    ok([MSBDArchRequestFrom(@{ @"id": rid, @"at": @999 }, now) isEqualToString:rid] && !MSBDArchRequestFrom(@{ @"id": rid, @"at": @900 }, now) && !MSBDArchRequestFrom(@{ @"id": rid, @"at": @1100 }, now) && !MSBDArchRequestFrom(@{ @"id": @"../../x", @"at": @999 }, now) && !MSBDArchRequestFrom(@{ @"id": rid, @"at": @999, @"path": @"/" }, now) && !MSBDArchRequestFrom(@[], now) && !MSBDArchRequestFrom(@{ @"id": rid, @"at": @(NAN) }, now), @"the root helper takes an id and a time, not old, nothing else");
    return fails != 0;
} }
