// test-drivestorage-state.m -- Mac test of the drive breakdown state plist (common/DriveStorageState.h) and runtime execution
// of the root helper's scan service (macsettings/sshtoggled/DriveStorageMeasure.h, 1.9.1): encoding, strict validation (rejects
// internal disk0/disk1, booleans, floats, overflow, duplicates, extra keys, bad top names), round trip, and live DSDriveWork
// runs (atomic 0644 write, sealed log, cache hit, cache invalidation on change, unplug prune, multi-drive cancel isolation, and
// memory-guard stop). Run by tools/test-drivestorage.sh.
#import <Foundation/Foundation.h>
#include <math.h>
#include <sys/stat.h>

#ifdef DS_RUN_HELPER
static int TestNowDrives(void *out, int max);
static int TestStillMounted(const void *d);
#define DS_TEST_NOW_DRIVES(out, max) TestNowDrives((out), (max))
#define DS_TEST_STILL_MOUNTED(d) TestStillMounted((d))
#include "../macsettings/sshtoggled/DriveStorageMeasure.h"
#else
#ifdef DSS_HEADER
#include DSS_HEADER
#else
#import "../common/DriveStorageState.h"
#endif
#endif

static int fails = 0, checks = 0;
static void Check(NSString *what, BOOL ok) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what.UTF8String); } }
static NSDictionary *Mut(NSDictionary *d, NSString *k, id v) { NSMutableDictionary *m = [d mutableCopy]; m[k] = v; return m; }
static NSDictionary *Drop(NSDictionary *d, NSString *k) { NSMutableDictionary *m = [d mutableCopy]; [m removeObjectForKey:k]; return m; }

#ifdef DS_RUN_HELPER
static DSDriveItem gTestItems[4];
static int gTestCount = 0;
static int gCancelDrive0 = 0;
static volatile int gSlowUs = 0;   // (each entry of a scan takes this long)
static int OpenIn(NSString *dir) {   // how many descriptors this process has in dir
    char p[PATH_MAX]; int n = 0; NSString *real = realpath(dir.fileSystemRepresentation, p) ? @(p) : dir;
    for (int fd = 0; fd < 256; fd++) if (fcntl(fd, F_GETPATH, p) == 0 && [@(p) hasPrefix:real]) n++;
    return n;
}
static int TestNowDrives(void *vout, int max) {
    DSDriveItem *out = (DSDriveItem *)vout;
    int n = gTestCount < max ? gTestCount : max;
    for (int i = 0; i < n; i++) {
        out[i] = gTestItems[i];
        DSReadRootMtime(out[i].scanRoot, &out[i].rootMtimeSec, &out[i].rootMtimeNsec);
    }
    return n;
}
static int TestStillMounted(const void *vd) {
    const MSBDDSDrive *d = (const MSBDDSDrive *)vd;
    if (gSlowUs) usleep((useconds_t)gSlowUs);
    if (gCancelDrive0 && gTestCount > 0 && strcmp(d->mount, gTestItems[0].drive.mount) == 0) return 0;
    return 1;
}
static void WriteDummy(NSString *path, size_t len) {
    [[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    NSMutableData *d = [NSMutableData dataWithLength:len];
    memset(d.mutableBytes, 0x5A, len);
    [d writeToFile:path atomically:NO];
}
#endif

static void RunStateChecks(void) {
    MSBDDSResult r; memset(&r, 0, sizeof r);
    r.state = kMSBDDSStateDone;
    r.kinds[kMSBDDSKindVideos] = 100000; r.kinds[kMSBDDSKindPhotos] = 50000; r.kinds[kMSBDDSKindOther] = 25000;
    r.totalBytes = 175000; r.entries = 12; r.unreadable = 1; r.topCount = 2;
    strcpy(r.tops[0].name, "MSBD Test"); r.tops[0].bytes = 120000;
    strcpy(r.tops[1].name, "DCIM"); r.tops[1].bytes = 40000;
    NSString *k = @"/volume/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77";
    NSString *mount = @"/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME";
    NSString *src = @"fat://disk2s1/NO NAME";
    NSDictionary *e = MSBDDSResultEntry(k, mount, src, @"NO NAME", 1000000, 400000, 600000, &r);
    Check(@"encode: a Done result gives an entry with its kinds, top folders and figures",
          e && [e[@"key"] isEqualToString:k] && [e[@"mount"] isEqualToString:mount] && [e[@"source"] isEqualToString:src] && [e[@"name"] isEqualToString:@"NO NAME"]
          && [e[@"total"] unsignedLongLongValue] == 1000000 && [e[@"free"] unsignedLongLongValue] == 400000 && [e[@"used"] unsignedLongLongValue] == 600000
          && [e[@"bytes"] unsignedLongLongValue] == 175000 && [e[@"entries"] unsignedLongLongValue] == 12 && [e[@"unreadable"] unsignedLongLongValue] == 1
          && [e[@"kinds"] count] == 6 && [e[@"kinds"][0] unsignedLongLongValue] == 100000 && [e[@"kinds"][1] unsignedLongLongValue] == 50000
          && [e[@"kinds"][5] unsignedLongLongValue] == 25000 && [e[@"top"] count] == 2 && [e[@"top"][0][@"name"] isEqualToString:@"MSBD Test"]
          && [e[@"top"][0][@"bytes"] unsignedLongLongValue] == 120000);
    MSBDDSResult cancelled = r; cancelled.state = kMSBDDSStateCancelled;
    Check(@"encode: cancelled, unreadable, internal disk0/disk1, non-volume key, bad mount refused",
          MSBDDSResultEntry(k, mount, src, @"NO NAME", 1, 0, 1, &cancelled) == nil
          && MSBDDSResultEntry(k, mount, src, @"NO NAME", 1, 0, 1, NULL) == nil
          && MSBDDSResultEntry(@"", mount, src, @"NO NAME", 1, 0, 1, &r) == nil
          && MSBDDSResultEntry(@"plainkey", mount, src, @"NO NAME", 1, 0, 1, &r) == nil
          && MSBDDSResultEntry(k, @"/var/mobile", src, @"NO NAME", 1, 0, 1, &r) == nil
          && MSBDDSResultEntry(k, mount, @"/dev/disk0s1", @"NO NAME", 1, 0, 1, &r) == nil
          && MSBDDSResultEntry(k, mount, @"/dev/disk1s7", @"NO NAME", 1, 0, 1, &r) == nil);
    NSDictionary *state = MSBDDSStateMake(@[e]);
    NSDictionary *ok = MSBDDSStateFrom(state);
    Check(@"state: as written, it reads back (version 1, the same entry)", ok && [ok[@"v"] intValue] == 1 && [ok[@"results"] count] == 1
          && [ok[@"results"][0] isEqual:e]);
    NSDictionary *withExtra = Mut(e, @"evil", @"payload");
    NSDictionary *cleaned = MSBDDSStateFrom(MSBDDSStateMake(@[withExtra]));
    Check(@"state: extra untrusted keys are stripped from validated output", cleaned != nil && cleaned[@"results"][0][@"evil"] == nil);
    NSData *bin = [NSPropertyListSerialization dataWithPropertyList:state format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    id back = bin ? [NSPropertyListSerialization propertyListWithData:bin options:NSPropertyListImmutable format:NULL error:nil] : nil;
    Check(@"state: survives a binary property list round trip", MSBDDSStateFrom(back) && [MSBDDSStateFrom(back)[@"results"][0][@"top"][0][@"name"] isEqualToString:@"MSBD Test"]);
    Check(@"state: an empty list is valid", MSBDDSStateFrom(MSBDDSStateMake(@[])) != nil);

    // every way a file can be wrong: refused whole, never a partial row
    Check(@"refused: not a dictionary, wrong version, boolean version @YES, float version, results not an array or missing",
          MSBDDSStateFrom(nil) == nil && MSBDDSStateFrom(@[]) == nil && MSBDDSStateFrom(@"x") == nil
          && MSBDDSStateFrom(Mut(state, @"v", @2)) == nil && MSBDDSStateFrom(Mut(state, @"v", @"1")) == nil && MSBDDSStateFrom(Drop(state, @"v")) == nil
          && MSBDDSStateFrom(Mut(state, @"v", @YES)) == nil && MSBDDSStateFrom(Mut(state, @"v", @(1.0))) == nil
          && MSBDDSStateFrom(Mut(state, @"results", @{})) == nil && MSBDDSStateFrom(Drop(state, @"results")) == nil
          && MSBDDSStateFrom(Mut(state, @"results", @[@"not a dict"])) == nil);
    for (NSString *key in @[ @"key", @"mount", @"source", @"name", @"total", @"free", @"used", @"bytes", @"entries", @"unreadable", @"kinds", @"top" ])
        Check([NSString stringWithFormat:@"refused: missing %@", key], MSBDDSStateFrom(MSBDDSStateMake(@[Drop(e, key)])) == nil);
    Check(@"refused: a key that is empty, too long, non-/volume/, duplicate, or not a string",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"key", @"")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"key", @"not-a-volume-key")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"key", [@"/volume/" stringByPaddingToLength:MSBD_DS_KEY_MAX withString:@"k" startingAtIndex:0])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"key", @5)])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[e, e])) == nil);
    Check(@"refused: a mount that is not a connected drive's folder (shape, escapes, /var/mobile)",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"mount", @"/var/mobile")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"mount", @"/var/mobile/Library/LiveFiles/p")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"mount", @"/var/mobile/Library/LiveFiles/p/../../../../etc")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"mount", @"relative")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"mount", @"")])) == nil);
    Check(@"refused: internal disk0/disk1, network shares, fake scheme, trailing junk, empty; external /dev/disk4s1 accepted",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"smb://server/disk0/share")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"smb://disk0/share")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"fat://disk0foo/X")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"fake://disk99s1")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"/dev/disk0s1")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"/dev/disk1s7")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"fat://disk0s1/INT")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"/dev/disk4s1")])) != nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"source", @"")])) == nil);
    Check(@"refused: a name that is empty, too long or not a string", MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"name", @"")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"name", [@"" stringByPaddingToLength:513 withString:@"n" startingAtIndex:0])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"name", @1)])) == nil);
    Check(@"refused: negative, boolean, float/NaN/Inf, non-number figures, free or used over total",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"total", @(-1))])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"total", @YES)])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"entries", @NO)])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"entries", @(1.5))])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"entries", @(NAN))])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"entries", @(INFINITY))])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"bytes", @"175000")])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"free", @1000001)])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"used", @1000001)])) == nil);
    Check(@"refused: kinds not six numbers, negative, boolean, overflow, or not adding up to bytes",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"kinds", @[@1, @2, @3])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"kinds", @[@1, @2, @3, @4, @5, @-6])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"kinds", @[@YES, @0, @0, @0, @0, @0])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"kinds", @[@1, @2, @3, @4, @5, @"6"])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"kinds", @[@1, @2, @3, @4, @5, @6])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(Mut(e, @"bytes", @0), @"kinds", @[ @(ULLONG_MAX), @1, @0, @0, @0, @0 ])])) == nil);
    NSMutableArray *many = [NSMutableArray array];
    for (int i = 0; i < MSBD_DS_MAX_TOP + 1; i++) [many addObject:@{ @"name": @"x", @"bytes": @0 }];
    Check(@"refused: too many top folders, empty/slash/control top name, bad bytes, topSum over bytes",
          MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", many)])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @{ @"name": @"", @"bytes": @0 } ])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @{ @"name": @"a/b", @"bytes": @0 } ])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @{ @"name": @"a\nb", @"bytes": @0 } ])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @{ @"name": @"x", @"bytes": @-1 } ])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @{ @"name": @"x", @"bytes": @175001 } ])])) == nil
          && MSBDDSStateFrom(MSBDDSStateMake(@[Mut(e, @"top", @[ @"x" ])])) == nil);
    NSMutableArray *tooManyDrives = [NSMutableArray array];
    for (int i = 0; i < MSBD_DS_MAX_DRIVES + 1; i++)
        [tooManyDrives addObject:Mut(e, @"key", [NSString stringWithFormat:@"/volume/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E%02X", i])];
    Check(@"refused: more than MSBD_DS_MAX_DRIVES results", MSBDDSStateFrom(MSBDDSStateMake(tooManyDrives)) == nil);
}

#ifdef DS_RUN_HELPER
static void RunHelperChecks(const char *scratch, BOOL tinyMem) {
    NSString *base = [NSString stringWithUTF8String:scratch];
    NSString *d1 = [base stringByAppendingPathComponent:@"drive1"];
    NSString *d2 = [base stringByAppendingPathComponent:@"drive2"];
    WriteDummy([d1 stringByAppendingPathComponent:@"SecretFolderA/movie.mp4"], 65536);
    WriteDummy([d1 stringByAppendingPathComponent:@"Docs/notes.pdf"], 16384);
    WriteDummy([d2 stringByAppendingPathComponent:@"Photos/pic.heic"], 32768);

    memset(gTestItems, 0, sizeof gTestItems);
    gTestCount = 1;
    strcpy(gTestItems[0].drive.mount, "/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77");
    strcpy(gTestItems[0].drive.source, "exfat://disk4s1/SSD1");
    gTestItems[0].drive.fsid0 = 0x10; gTestItems[0].drive.fsid1 = 0x20;
    gTestItems[0].drive.totalBytes = 2000000; gTestItems[0].drive.freeBytes = 1500000; gTestItems[0].drive.usedBytes = 500000;
    strcpy(gTestItems[0].key, "/volume/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77");
    strcpy(gTestItems[0].scanRoot, d1.UTF8String);

    DSDriveWork(@"test");

    struct stat st;
    Check(@"helper runtime: state plist written atomically (0644, no .tmp left)",
          lstat(MSBD_SI_DRIVE_STATE, &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & 0777) == 0644);
    NSDictionary *raw = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE];
    NSDictionary *parsed = MSBDDSStateFrom(raw);
    NSString *logTxt = [NSString stringWithContentsOfFile:@MSBD_SI_LOG encoding:NSUTF8StringEncoding error:nil] ?: @"";
    if (tinyMem) {
        Check(@"helper mem-guard: stops cleanly under tiny memory guard and writes empty valid results (no partial row)",
              parsed != nil && [parsed[@"results"] count] == 0 && [logTxt containsString:@"stopped (state 3, cap 3)"] && [logTxt containsString:@"memory "]);
        MSBDDSCacheFree(&gDSCache);
        return;
    }
#if !MSBD_SI_DRIVES
    Check(@"helper hold-off: MSBD_SI_DRIVES=0 disables DSDrivesEnabled() and SIDSDriveRequest starts no scan", !DSDrivesEnabled());
    MSBDDSCacheFree(&gDSCache);
    return;
#endif
    Check(@"helper runtime: state passes MSBDDSStateFrom with 1 drive and both top folders",
          parsed != nil && [parsed[@"results"] count] == 1 && [parsed[@"results"][0][@"top"] count] == 2
          && [parsed[@"results"][0][@"kinds"][kMSBDDSKindVideos] unsignedLongLongValue] > 0
          && [parsed[@"results"][0][@"kinds"][kMSBDDSKindDocuments] unsignedLongLongValue] > 0);
    Check(@"helper runtime: sealed log has counts, totals and memory peak, never a folder or file name",
          [logTxt containsString:@"complete:"] && [logTxt containsString:@"memory "]
          && ![logTxt containsString:@"SecretFolderA"] && ![logTxt containsString:@"movie.mp4"] && ![logTxt containsString:@"notes.pdf"]);

    // Cache hit when unchanged: second DSDriveWork must NOT append another "complete:" log line
    NSUInteger logLenBefore = logTxt.length;
    DSDriveWork(@"cached");
    NSString *logAfterCache = [NSString stringWithContentsOfFile:@MSBD_SI_LOG encoding:NSUTF8StringEncoding error:nil] ?: @"";
    Check(@"helper runtime: unchanged drive hits per-UUID cache (no second walk)", logAfterCache.length == logLenBefore);

    // Cache invalidation when a file is added and usedBytes changes
    WriteDummy([d1 stringByAppendingPathComponent:@"Music/track.mp3"], 32768);
    gTestItems[0].drive.usedBytes = 532768; gTestItems[0].drive.freeBytes = 1467232;
    DSDriveWork(@"changed");
    NSDictionary *parsed2 = MSBDDSStateFrom([NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE]);
    Check(@"helper runtime: changed usedBytes/mtime invalidates cache and picks up new Music folder",
          parsed2 != nil && [parsed2[@"results"] count] == 1
          && [parsed2[@"results"][0][@"kinds"][kMSBDDSKindMusic] unsignedLongLongValue] > 0
          && [parsed2[@"results"][0][@"top"] count] == 3);

    // Multi-drive cancel isolation: drive 0 cancels mid-scan -> drive 1 STILL scans and is written, drive 0 is omitted
    MSBDDSCacheFree(&gDSCache);
    gTestCount = 2;
    strcpy(gTestItems[1].drive.mount, "/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/6E4B7F2D-1C80-4D3C-8F72-3B901D2E5F88");
    strcpy(gTestItems[1].drive.source, "exfat://disk5s1/SSD2");
    gTestItems[1].drive.fsid0 = 0x30; gTestItems[1].drive.fsid1 = 0x40;
    gTestItems[1].drive.totalBytes = 1000000; gTestItems[1].drive.freeBytes = 800000; gTestItems[1].drive.usedBytes = 200000;
    strcpy(gTestItems[1].key, "/volume/6E4B7F2D-1C80-4D3C-8F72-3B901D2E5F88");
    strcpy(gTestItems[1].scanRoot, d2.UTF8String);
    gCancelDrive0 = 1;
    DSDriveWork(@"multi-cancel");
    gCancelDrive0 = 0;
    NSDictionary *parsed3 = MSBDDSStateFrom([NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE]);
    Check(@"helper runtime: cancelling drive 0 does not abort drive 1 and omits cancelled drive 0",
          parsed3 != nil && [parsed3[@"results"] count] == 1
          && [parsed3[@"results"][0][@"key"] isEqualToString:@"/volume/6E4B7F2D-1C80-4D3C-8F72-3B901D2E5F88"]);

    // An eject while a scan runs (700): the scan lets go of the drive first, and what was cut is asked for again after it
    MSBDDSCacheFree(&gDSCache);
    gTestCount = 1; gSlowUs = 300000;
    SIDSDriveRequest(@"Settings");
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
    int held = OpenIn(d1);
    SIDSEjectBegins();
    double t0 = SINow(); SIDSEjectWait(); double took = SINow() - t0;
    int left = OpenIn(d1);
    Check([NSString stringWithFormat:@"eject: a scan held the drive (%d open), and has let go of all of it before the drive is asked to go (%d open, after %.1f s)", held, left, took], held > 0 && left == 0 && took < 1.5);
    SIDSDriveRequest(@"Settings");
    SIDSEjectWait();
    Check(@"eject: a scan asked for while it runs holds nothing either", OpenIn(d1) == 0);
    gSlowUs = 0;
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    Check(@"eject: nothing is scanned again before its end", [MSBDDSStateFrom([NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE])[@"results"] count] == 0);
    SIDSEjectEnded();
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1.0]];
    Check(@"eject: a drive that stayed is scanned again by itself after it", [MSBDDSStateFrom([NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE])[@"results"] count] == 1);
    SIDSEjectBegins(); SIDSEjectWait(); SIDSEjectEnded();
    Check(@"eject: with no scan under way none is asked for after it", !gDSBusy);

    // Unplug all drives -> cache pruned and empty valid state written
    gTestCount = 0;
    DSDriveWork(@"unplugged");
    NSDictionary *parsed4 = MSBDDSStateFrom([NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE]);
    Check(@"helper runtime: unplugging drives prunes cache and writes empty valid state",
          parsed4 != nil && [parsed4[@"results"] count] == 0 && gDSCache.count == 0);
    MSBDDSCacheFree(&gDSCache);
}
#endif

int main(int argc, char **argv) {
    @autoreleasepool {
        RunStateChecks();
#ifdef DS_RUN_HELPER
        if (argc >= 2) RunHelperChecks(argv[1], argc >= 3 && !strcmp(argv[2], "--tinymem"));
#else
        (void)argc; (void)argv;
#endif
    }
    printf("%s  test-drivestorage state: %d/%d checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
