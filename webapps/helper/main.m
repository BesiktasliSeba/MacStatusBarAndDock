// msbdwebapp -- Web Apps' root tool (1.9.0, F9; webapps-build-plan.md WA3, review 270 R1 + R10). Run by the root helper (sshtoggled section 8) for
// a request Settings makes, and by the package's scripts. One run at a time (a lock file). Nothing of it runs at rest: no daemon, no timer.
//
//   msbdwebapp [--rid <request id>] add <address> <name>   the engine (reused or downloaded, R1), then a new web app: copied from the package's
//                                                          template, named, its icon drawn, linked to the engine, signed, written into the
//                                                          record, then registered (uicache -p on its one path)
//   msbdwebapp [--rid <id>] remove <app id>                R10: its processes ended, unregistered, its data and plugin containers, preferences,
//                                                          icon-cache key, crash reports, snapshots and bundle deleted, its id retired; the
//                                                          engine deleted when no web app is left
//   msbdwebapp [--rid <id>] rename <app id> <name>         307: its name (the record's, its bundle's and its helper's; signed again), then
//                                                          registered again -- once it has ended when it runs ("ok later")
//   msbdwebapp [--rid <id>] engine get|remove|status       the engine alone (Settings' Download Again after a Reynard change)
//   msbdwebapp [--rid <id>] reconcile                      the record against the iPad (an app gone, a half-made one, the engine's place)
//   msbdwebapp reconcile-start                             the same without registering anything (the root helper's start: at boot, and
//                                                          right after an install's refresh); with web apps and the pinned engine not ready
//                                                          it gets the engine as `engine get` does (334: after a pin change)
//   msbdwebapp refresh                                     postinst on an upgrade: each web app rebuilt from the new template (id and data kept)
//   msbdwebapp uninstall-all                               prerm on removal: every web app as remove does, the engine, the record, our folders
//   msbdwebapp [--rid <id>] links on|off|look|uninstall    1.9.3: Open Links in Reynard (ReynardLinksTool.h): the http / https claims of the
//                                                          installed Reynard put back into its Info.plist, or TrollStore's file back
//   msbdwebapp list | probe                                what is there (text)
//   msbdwebapp sizes                                       1.9.0.1: what each web app and the engine take on the disk (binary plist), for iPad Storage
// With --rid the one-line answer goes to that request's own answer file (root's, MSBDWebAppAnswerPath; 314) and kMSBDWebAppAnswerName is
// posted; it is also printed.
// Mac test build (-DMSBDWA_MACTEST=1, tools/test-webapptool.sh): every path under $MSBDWA_TEST_ROOT, stand-in uicache / ldid there, only the
// test's own processes started from inside a scratch bundle are ended (316), LaunchServices is not asked.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <ImageIO/ImageIO.h>
#include <sys/file.h>
#include <sys/sysctl.h>
#include <removefile.h>
#include <copyfile.h>
#include <glob.h>
#include <notify.h>
#include <pwd.h>
#include <dlfcn.h>
#include <os/lock.h>
#include "../../common/WebAppsRule.h"
#include "../../common/WebAppRecord.h"
#include "../../common/WebEngine.h"
#include "../../common/DriveEject.h"   // (MSBDRunHelperTimed)
#include "../../common/WebAppSizes.h"  // (1.9.0.1, brief 306: `sizes`, what each web app takes, for iPad Storage)
#include "../../common/StorageItems.h" // (375: MSBDSIRecordStampOfPath + MSBD_SI_MEASURE after web-app / engine changes)
#include "../../common/ReynardLinks.h"    // (1.9.3, brief 452: `links`, Open Links in Reynard)
#include "../../common/PrewarmQuitSet.h"  // (375: a deleted web app's id off dasd's prewarm quit-set file)

extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);

// ---- paths (logical: as the record and the iPad spell them; physical: where they are, the same except in the Mac test) -----------------------
static NSString *gRoot = @"";
static NSString *R(NSString *logical) { return gRoot.length ? [gRoot stringByAppendingString:logical] : logical; }
static const char *RC(const char *logical) { return R(@(logical)).fileSystemRepresentation; }
#define kWAUICache   "/var/jb/usr/bin/uicache"
#define kWALdid      "/var/jb/usr/bin/ldid"
#define kWALock      "/var/jb/var/lib/macstatusbaranddock/.webapps.lock"
#define kWALog       "/var/jb/var/log/msbdwebapp.log"
#define kWATestFile  "/var/jb/var/lib/macstatusbaranddock/engine-test.plist"   // (debug and Mac test builds only, root's file)

static FILE *gLog;
static void WLog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void WLog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    if (!gLog) {
        // (root's only, 0600: it names each web app and its address, so it says which sites have web apps; Settings never reads it. A log an
        // earlier build made 0644 is narrowed here, the kept .old with it. Review 282 W14.)
        struct stat st;
        if (stat(RC(kWALog), &st) == 0 && st.st_size > 256 * 1024) rename(RC(kWALog), [R(@kWALog) stringByAppendingString:@".old"].fileSystemRepresentation);
        chmod([R(@kWALog) stringByAppendingString:@".old"].fileSystemRepresentation, 0600);
        int fd = open(RC(kWALog), O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd >= 0) fchmod(fd, 0600);
        gLog = fd >= 0 ? fdopen(fd, "a") : NULL;
    }
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    if (gLog) { fprintf(gLog, "%s [%d] %s\n", [f stringFromDate:[NSDate date]].UTF8String, (int)getpid(), s.UTF8String); fflush(gLog); }
}

// ---- the pin, and (debug / Mac test builds) the test file's changes to it ------------------------------------------------------------------------
// The test file (root's, mode 0644, debug builds only): url (another place for the tipa), size / sha256 / unpacked / files (a stand-in engine's),
// manifest / codeid (their files), stopAfterBytes (the download stops there: an interrupted download), stopBeforeVerify, freeBytes (the room
// the iPad has, as told), freeMore (the bytes it has more once no other pin's folder is left in the engine folder) and freeMoreLate (that many
// looks later: room given back late, 514b), reynardBundle (Reynard's bundle as found: a test copy, never the user's own) or noReynard, flipByteAt (one byte of the
// finished download changed before the check: a damaged download), slowLeftovers (seconds a delete's files take more: a slow delete, 316).
typedef struct {
    NSString *url, *sha256, *manifest, *codeid;
    long long size, unpacked, stopAfterBytes, freeBytes, freeMore, freeMoreLate, flipByteAt;
    double slowLeftovers;
    NSUInteger files;
    BOOL stopBeforeVerify, noReynard;
    NSString *reynardBundle;
} WAPin;
static WAPin gPin;
static NSDictionary *TestFile(void) {
#if DEBUG || MSBDWA_MACTEST
    struct stat st;
    if (lstat(RC(kWATestFile), &st) != 0 || !S_ISREG(st.st_mode) || st.st_size > 65536) return nil;
#if !MSBDWA_MACTEST
    if (st.st_uid != 0 || (st.st_mode & (S_IWGRP | S_IWOTH))) return nil;
#endif
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:R(@kWATestFile)];
    return [d isKindOfClass:[NSDictionary class]] ? d : nil;
#else
    return nil;
#endif
}
static void PinLoad(void) {
    gPin.url = @kMSBDWebEngineURL; gPin.sha256 = @kMSBDWebEngineSHA256; gPin.size = kMSBDWebEngineSize; gPin.unpacked = kMSBDWebEngineUnpackedBytes;
    gPin.files = kMSBDWebEngineFileCount;
    gPin.manifest = R(@kMSBDWebAppsShare "/engine-" kMSBDWebEngineTag ".sha256"); gPin.codeid = R(@kMSBDWebAppsShare "/engine-" kMSBDWebEngineTag ".codeid");
    gPin.stopAfterBytes = -1; gPin.freeBytes = -1; gPin.flipByteAt = -1; gPin.slowLeftovers = 0;
#if MSBDWA_MACTEST
    gPin.url = @"http://127.0.0.1:9/no-test-file";   // (the Mac test never reaches the real release: only its test file's server)
#endif
    NSDictionary *t = TestFile();
    if (!t) return;
    WLog(@"TEST FILE in force: %@", [[t.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","]);
    if ([t[@"url"] isKindOfClass:[NSString class]]) gPin.url = t[@"url"];
    if ([t[@"sha256"] isKindOfClass:[NSString class]]) gPin.sha256 = t[@"sha256"];
    if ([t[@"size"] isKindOfClass:[NSNumber class]]) gPin.size = [t[@"size"] longLongValue];
    if ([t[@"unpacked"] isKindOfClass:[NSNumber class]]) gPin.unpacked = [t[@"unpacked"] longLongValue];
    if ([t[@"files"] isKindOfClass:[NSNumber class]]) gPin.files = [t[@"files"] unsignedIntegerValue];
    if ([t[@"manifest"] isKindOfClass:[NSString class]]) gPin.manifest = R(t[@"manifest"]);
    if ([t[@"codeid"] isKindOfClass:[NSString class]]) gPin.codeid = R(t[@"codeid"]);
    if ([t[@"stopAfterBytes"] isKindOfClass:[NSNumber class]]) gPin.stopAfterBytes = [t[@"stopAfterBytes"] longLongValue];
    if ([t[@"freeBytes"] isKindOfClass:[NSNumber class]]) gPin.freeBytes = [t[@"freeBytes"] longLongValue];
    if ([t[@"freeMore"] isKindOfClass:[NSNumber class]]) gPin.freeMore = [t[@"freeMore"] longLongValue];
    if ([t[@"freeMoreLate"] isKindOfClass:[NSNumber class]]) gPin.freeMoreLate = [t[@"freeMoreLate"] longLongValue];
    if ([t[@"flipByteAt"] isKindOfClass:[NSNumber class]]) gPin.flipByteAt = [t[@"flipByteAt"] longLongValue];
    if ([t[@"slowLeftovers"] isKindOfClass:[NSNumber class]]) gPin.slowLeftovers = MIN(MAX([t[@"slowLeftovers"] doubleValue], 0.0), 120.0);
    gPin.stopBeforeVerify = [t[@"stopBeforeVerify"] boolValue];
    gPin.noReynard = [t[@"noReynard"] boolValue];
    if ([t[@"reynardBundle"] isKindOfClass:[NSString class]]) gPin.reynardBundle = t[@"reynardBundle"];
}
// The room the iPad's data volume has (the test file may say less).
static BOOL OtherTags(BOOL remove);
static long long FreeBytes(void) {
    long long f = MSBDFreeBytesAt(RC("/var/jb/var/lib")), told = gPin.freeBytes;
    if (told >= 0 && gPin.freeMore > 0 && !OtherTags(NO) && gPin.freeMoreLate-- <= 0) told += gPin.freeMore;   // (the test file's iPad)
    if (told >= 0 && (f < 0 || told < f)) f = told;
    return f;
}

// ---- small file helpers ------------------------------------------------------------------------------------------------------------------------
static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL IsRealDir(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode); }
// A folder or file deleted with everything in it, never through a link (removefile does not follow links; the path itself must not be one).
static BOOL RemoveTree(NSString *p) {
    struct stat st;
    if (lstat(p.fileSystemRepresentation, &st) != 0) return errno == ENOENT;
    if (S_ISLNK(st.st_mode) || !S_ISDIR(st.st_mode)) return unlink(p.fileSystemRepresentation) == 0;
    removefile_state_t s = removefile_state_alloc();
    int rc = removefile(p.fileSystemRepresentation, s, REMOVEFILE_RECURSIVE);
    removefile_state_free(s);
    return rc == 0;
}
// (314 S4: the temporary file is a new one of a name nobody can guess, O_EXCL: never an existing file, link or FIFO someone put there)
static BOOL WriteFileAtomic(NSString *path, NSData *data, mode_t mode) {
    NSString *tmp = nil;
    int fd = -1;
    for (int i = 0; i < 8 && fd < 0; i++) {
        tmp = [path stringByAppendingFormat:@".%d.%08x.tmp", (int)getpid(), arc4random()];
        fd = open(tmp.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode);
        if (fd < 0 && errno != EEXIST) return NO;
    }
    if (fd < 0) return NO;
    BOOL ok = write(fd, data.bytes, data.length) == (ssize_t)data.length && fchmod(fd, mode) == 0 && fsync(fd) == 0;
    if (close(fd) != 0) ok = NO;
    if (!ok || rename(tmp.fileSystemRepresentation, path.fileSystemRepresentation) != 0) { unlink(tmp.fileSystemRepresentation); return NO; }
    return YES;
}
static void MkdirP(NSString *p, mode_t mode) { [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @(mode)} error:nil]; }
static long long FileSize(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode) ? (long long)st.st_size : -1; }

// ---- 314 (review 311 S4): mobile's folders, never through a link -----------------------------------------------------------------------------
// Root reads, writes and deletes in folders mobile owns (a web app's container, the icon inbox, mobile's Caches, Preferences, Logs): a mobile
// process could put a link there to make root act on another place. Each step below `base` is opened without following a link (base itself,
// /var/mobile or /var/jb/var/mobile, is the system's: its own links are followed). A folder's descriptor, or -1.
static int OpenDirBeneath(NSString *base, NSString *rel) {
    int fd = open(base.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    for (NSString *c in [rel componentsSeparatedByString:@"/"]) {
        if (fd < 0) break;
        if (!c.length || [c isEqualToString:@"."]) continue;
        if ([c isEqualToString:@".."]) { close(fd); return -1; }
        int n = openat(fd, c.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        close(fd);
        fd = n;
    }
    return fd;
}
// The folder's real path as opened that way (F_GETPATH), or nil: for the steps that take a path (removefile, a listing).
static NSString *RealDirBeneath(NSString *base, NSString *rel) {
    int fd = OpenDirBeneath(base, rel);
    if (fd < 0) return nil;
    char buf[PATH_MAX] = {0};
    NSString *p = fcntl(fd, F_GETPATH, buf) == 0 ? @(buf) : nil;
    close(fd);
    return p;
}
// A small regular file in the folder `dfd`: never through a link, never waiting on a FIFO or a device, at most `max` bytes (else nil). *stOut:
// what fstat said of it.
static NSData *ReadSmallAt(int dfd, NSString *name, size_t max, struct stat *stOut) {
    if (dfd < 0 || !name.length || [name containsString:@"/"]) return nil;
    int fd = openat(dfd, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return nil;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 || (unsigned long long)st.st_size > max) { close(fd); return nil; }
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)st.st_size + 1];
    size_t got = 0;
    ssize_t k;
    while (got < d.length && (k = read(fd, (char *)d.mutableBytes + got, d.length - got)) > 0) got += (size_t)k;
    close(fd);
    if (got > max) return nil;
    d.length = got;
    if (stOut) *stOut = st;
    return d;
}
static NSData *ReadSmallBeneath(NSString *base, NSString *rel, NSString *name, size_t max) {
    int dfd = OpenDirBeneath(base, rel);
    NSData *d = ReadSmallAt(dfd, name, max, NULL);
    if (dfd >= 0) close(dfd);
    return d;
}
// A file of mobile's written whole in the folder `dfd`: a new file of a name nobody can guess (O_EXCL), given its owner and mode BEFORE it is
// renamed into place within that same folder -- nothing is done to the path afterwards (review 311 S4: an lchown after the rename could be
// made to change another file's owner).
static BOOL WriteAtOwned(int dfd, NSString *name, NSData *data, mode_t mode, uid_t uid, gid_t gid) {
    if (dfd < 0 || !name.length || [name containsString:@"/"]) return NO;
    char tmp[64];
    int fd = -1;
    for (int i = 0; i < 8 && fd < 0; i++) {
        snprintf(tmp, sizeof tmp, ".msbdwebapp.%d.%08x.tmp", (int)getpid(), arc4random());
        fd = openat(dfd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd < 0 && errno != EEXIST) return NO;
    }
    if (fd < 0) return NO;
    BOOL ok = write(fd, data.bytes, data.length) == (ssize_t)data.length && fchown(fd, uid, gid) == 0 && fchmod(fd, mode) == 0 && fsync(fd) == 0;
    if (close(fd) != 0) ok = NO;
    if (!ok || renameat(dfd, tmp, dfd, name.fileSystemRepresentation) != 0) { unlinkat(dfd, tmp, 0); return NO; }
    return YES;
}
static id PlistFrom(NSData *d) { return d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil] : nil; }
#define kWAMobile @"/var/mobile"

// ---- the engine's state (Settings reads it) ------------------------------------------------------------------------------------------------------
// (one writer at a time in this process: the beat's read and write again never put back an older state over a download's newer one, 316)
static os_unfair_lock gStateLock = OS_UNFAIR_LOCK_INIT;
static double gWorkAt;   // (the work's last own sign: the verb's start, each state it wrote, each tool it ran; under gStateLock)
static void StateWriteLocked(MSBDWebEnginePhase p, NSString *source, long long bytes, long long total, NSString *error) {
    MkdirP(R(@kMSBDWebEngineRoot), 0755);
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:MSBDWebEngineStateMake(p, source, bytes, total, error) format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (d) WriteFileAtomic(R(@kMSBDWebEngineState), d, 0644);
}
static void StateWrite(MSBDWebEnginePhase p, NSString *source, long long bytes, long long total, NSString *error) {
    os_unfair_lock_lock(&gStateLock);
    StateWriteLocked(p, source, bytes, total, error);
    gWorkAt = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_unlock(&gStateLock);
}
static NSDictionary *StateRead(void) { return MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:R(@kMSBDWebEngineState)]); }
static void WorkGoesOn(void) { os_unfair_lock_lock(&gStateLock); gWorkAt = CFAbsoluteTimeGetCurrent(); os_unfair_lock_unlock(&gStateLock); }
// A sign of life for Settings while a verb works on after the engine's last state (the template copied, icons drawn, three executables signed,
// uicache, a deleted app's files): the state written again as it is, with the time of now. Settings (and SpringBoard's Delete App) count their
// 20 s "no answer" rule from the last one (review 282 W6: a slow add read as "the helper did not answer", and a second tap made a second app).
// No state file: nothing written. Bounded: no sign once the work itself gave none for 10 minutes (each step it runs has its own time limit,
// 300 s at most), so a tool that hangs is still reported.
#define kWABeatSeconds 3
#define kWABeatLimit   600.0
static void Alive(void) {
    os_unfair_lock_lock(&gStateLock);
    NSDictionary *s = CFAbsoluteTimeGetCurrent() - gWorkAt < kWABeatLimit ? StateRead() : nil;
    if (s) StateWriteLocked(MSBDWebEnginePhaseFrom(s[@"phase"]), s[@"source"], [s[@"bytes"] longLongValue], [s[@"total"] longLongValue], s[@"error"]);
    os_unfair_lock_unlock(&gStateLock);
}
// (375) At the run's start the state's `at` is written now, not at the first 3 s beat: the readers of `at` (SpringBoard's engine rule and
// Settings' waits) see the run from its first moment. No state file yet: write ready when our own engine copy is already complete, else an
// absent state when the engine's folder is there (no folder and no state: nothing written, read-only and invalid runs make no file).
static BOOL OwnReady(void);
static NSString *OwnSource(void);
static void BeatStartWrite(void) {
    os_unfair_lock_lock(&gStateLock);
    NSDictionary *s = StateRead();
    if (s) StateWriteLocked(MSBDWebEnginePhaseFrom(s[@"phase"]), s[@"source"], [s[@"bytes"] longLongValue], [s[@"total"] longLongValue], s[@"error"]);
    else if (OwnReady()) StateWriteLocked(MSBDWebEngineReady, OwnSource(), 0, 0, nil);
    else {
        struct stat st;
        if (lstat(RC(kMSBDWebEngineRoot), &st) == 0 && S_ISDIR(st.st_mode)) StateWriteLocked(MSBDWebEngineAbsent, @"", 0, 0, nil);
    }
    gWorkAt = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_unlock(&gStateLock);
}
// 316 (314d W6-F1: a running app that had played video took 25 s to delete on 16.7.7, ~17 s of it deleting its files with no sign, and Settings
// said "did not answer" although the delete completed): the sign is given every 3 s for the whole verb, from its start to its answer, not only
// while another tool runs. A beat on a queue of its own: the verb's thread may wait in a file system call meanwhile.
static dispatch_source_t BeatStart(BOOL writeNow) {
    if (writeNow) BeatStartWrite(); else WorkGoesOn();
    dispatch_source_t beat = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_timer(beat, dispatch_time(DISPATCH_TIME_NOW, kWABeatSeconds * NSEC_PER_SEC), kWABeatSeconds * NSEC_PER_SEC, NSEC_PER_SEC / 2);
    dispatch_source_set_event_handler(beat, ^{ @autoreleasepool { Alive(); } });
    dispatch_resume(beat);
    return beat;
}

// ---- running other tools ---------------------------------------------------------------------------------------------------------------------
static int Run(NSString *tool, NSArray<NSString *> *args, double timeout, NSString **output) {
    NSMutableArray *keep = [NSMutableArray array];
    char **argv = calloc(args.count + 2, sizeof(char *));
    argv[0] = (char *)tool.lastPathComponent.UTF8String;
    for (NSUInteger i = 0; i < args.count; i++) { NSString *a = [args[i] copy]; [keep addObject:a]; argv[i + 1] = (char *)a.UTF8String; }
    NSData *out = nil; int st = -1; BOOL late = NO;
    // (the verb's beat gives Settings its sign meanwhile: uicache may take up to its 120 s, ldid on a big file a while; each run is new work)
    WorkGoesOn();
    int rc = MSBDRunHelperTimed(tool.fileSystemRepresentation, argv, timeout, &out, &st, &late);
    WorkGoesOn();
    free(argv);
    if (output) *output = out ? [[NSString alloc] initWithData:out encoding:NSUTF8StringEncoding] : @"";
    if (rc != 0) return -1;
    if (late) return -2;
    return WIFEXITED(st) ? WEXITSTATUS(st) : -3;
}
static int UICache(NSString *flag, NSString *physicalPath) {
    // (the stand-in in the Mac test records its arguments; on the iPad uicache -p / -u on the one literal path: never -a or -r)
    return Run(R(@kWAUICache), @[flag, physicalPath], 120.0, nil);
}
// 291e (NF-1): an app registered with its new icon -- SpringBoard told (kMSBDWebAppIconShownName: its state the app's id), so it shows the new
// picture at once on every iPadOS. iPadOS 15.6.1 kept the Dock's old picture after the registration until a respring (the candidate rows, 6 of 6), while
// 16.7.7 and 18.5 showed the new one by themselves; SpringBoard's reload is the same on all of them (statusbar/MSBDWebAppDock.m).
static void IconShownNote(NSString *appID) {
    uint64_t v = MSBDWebAppIDToState(appID);
    int t = NOTIFY_TOKEN_INVALID;
    if (!v || notify_register_check(kMSBDWebAppIconShownName, &t) != NOTIFY_STATUS_OK) return;
    notify_set_state(t, v);
    notify_cancel(t);
    notify_post(kMSBDWebAppIconShownName);
}

// ---- the processes of a bundle ---------------------------------------------------------------------------------------------------------------
// Every process whose executable is inside `bundle` (its real path): pid -> executable. Both are the kernel's real paths (/private/preboot/...
// for /var/jb). The Mac test build reads them too (291d: its own stand-in process), but never ends one.
static NSDictionary<NSNumber *, NSString *> *ProcessesIn(NSString *bundle) {
    char real[PATH_MAX];
    if (!realpath(bundle.fileSystemRepresentation, real)) return @{};
    NSString *prefix = [@(real) stringByAppendingString:@"/"];
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0 || !len) return @{};
    len += 64 * sizeof(struct kinfo_proc);
    struct kinfo_proc *procs = malloc(len);
    if (!procs || sysctl(mib, 3, procs, &len, NULL, 0) != 0) { free(procs); return @{}; }
    NSMutableDictionary<NSNumber *, NSString *> *mine = [NSMutableDictionary dictionary];
    int n = (int)(len / sizeof(struct kinfo_proc));
    for (int i = 0; i < n; i++) {
        pid_t pid = procs[i].kp_proc.p_pid;
        char path[PATH_MAX * 4];
        if (pid <= 1 || proc_pidpath(pid, path, sizeof path) <= 0) continue;
        if ([@(path) hasPrefix:prefix]) mine[@(pid)] = @(path);
    }
    free(procs);
    return mine;
}
// Waits up to `limit` seconds, 50 ms at a time, for every process of `bundle` to be gone; YES: none is left.
static BOOL ProcessesGone(NSString *bundle, double limit) {
    for (int t = 0; ProcessesIn(bundle).count; t++) {
        if (t >= (int)(limit * 20)) return NO;
        usleep(50000);
    }
    return YES;
}
// Every process of `bundle` ended, as iPadOS ends an app it deletes: SIGTERM, a short grace (1 s) for the ones that end by themselves, then
// SIGKILL for what is left; back as soon as none is left (316: the 1.9.0 tool always waited 3 s once any process ran). By pid only, each pid
// read again before the SIGKILL. The Mac test build ends its own stand-in processes the same way (only executables inside the scratch bundle).
#define kWAEndGrace 1.0
static int EndProcessesIn(NSString *bundle) {
    NSDictionary<NSNumber *, NSString *> *mine = ProcessesIn(bundle);
    int ended = 0;
    for (NSNumber *pid in mine)
        if (kill(pid.intValue, SIGTERM) == 0) { WLog(@"ended %d (%@) with SIGTERM", pid.intValue, mine[pid]); ended++; }
    if (!mine.count || ProcessesGone(bundle, kWAEndGrace)) return ended;
    NSDictionary<NSNumber *, NSString *> *left = ProcessesIn(bundle);
    for (NSNumber *pid in left)
        if (kill(pid.intValue, SIGKILL) == 0) WLog(@"ended %d (%@) with SIGKILL (still running %.0f s after SIGTERM)", pid.intValue, left[pid], kWAEndGrace);
    if (!ProcessesGone(bundle, 3.0)) WLog(@"%@: a process still runs 3 s after SIGKILL", bundle.lastPathComponent);
    return ended;
}
// 291d (F-A): is the app running? Its processes are given up to `wait` seconds to end (SpringBoard asks right after the app's exit).
static BOOL AppRunsFrom(NSString *bundle, double wait) {
    for (int t = 0; ProcessesIn(bundle).count; t++) {
        if (t >= (int)(wait * 10)) return YES;
        usleep(100000);
    }
    return NO;
}

// ---- Reynard on this iPad ---------------------------------------------------------------------------------------------------------------------
static BOOL gAtStart;   // (the root helper's start: reconcile-start)
// Its bundle (as LaunchServices has it; else the one Reynard.app under TrollStore's / the system's app folders that names the id) and its version.
static NSString *ReynardBundle(NSString **version) {
    if (version) *version = nil;
    NSString *b = nil;
    if (gPin.noReynard) return nil;
    if (gPin.reynardBundle) b = R(gPin.reynardBundle);
#if !MSBDWA_MACTEST
    if (!b && !gAtStart) {   // (334: not at the root helper's start -- LaunchServices may not be up at boot: the app folders below only)
        Class LSAP = objc_getClass("LSApplicationProxy");
        id proxy = LSAP ? ((id (*)(id, SEL, id))objc_msgSend)(LSAP, sel_registerName("applicationProxyForIdentifier:"), @kMSBDReynardBundleID) : nil;
        BOOL installed = proxy && [proxy respondsToSelector:sel_registerName("isInstalled")] && ((BOOL (*)(id, SEL))objc_msgSend)(proxy, sel_registerName("isInstalled"));
        NSURL *u = installed && [proxy respondsToSelector:sel_registerName("bundleURL")] ? ((id (*)(id, SEL))objc_msgSend)(proxy, sel_registerName("bundleURL")) : nil;
        if ([u isKindOfClass:[NSURL class]] && u.path.length) b = u.path;
    }
#endif
    if (!b) {
        glob_t g; memset(&g, 0, sizeof g);
        if (glob(RC("/var/containers/Bundle/Application/*/Reynard.app"), 0, NULL, &g) == 0) {
            for (size_t i = 0; i < g.gl_pathc; i++) {
                NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[@(g.gl_pathv[i]) stringByAppendingPathComponent:@"Info.plist"]];
                if ([info[@"CFBundleIdentifier"] isEqual:@kMSBDReynardBundleID]) { b = @(g.gl_pathv[i]); break; }
            }
        }
        globfree(&g);
    }
    if (!b || !IsRealDir(b)) return nil;
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[b stringByAppendingPathComponent:@"Info.plist"]];
    if (![info[@"CFBundleIdentifier"] isEqual:@kMSBDReynardBundleID]) return nil;
    if (version) *version = [info[@"CFBundleShortVersionString"] isKindOfClass:[NSString class]] ? info[@"CFBundleShortVersionString"] : nil;
    return b;
}

// LaunchServices knows the app (a run that stopped between the rename and uicache left one unregistered). The Mac test's stand-in uicache keeps
// the ids it registered in <root>/.lsregistered.
static BOOL Registered(NSString *appID) {
#if MSBDWA_MACTEST
    NSString *t = [NSString stringWithContentsOfFile:R(@"/.lsregistered") encoding:NSUTF8StringEncoding error:nil] ?: @"";
    return [[t componentsSeparatedByString:@"\n"] containsObject:appID];
#else
    Class LSAP = objc_getClass("LSApplicationProxy");
    if (!LSAP) return YES;
    id proxy = ((id (*)(id, SEL, id))objc_msgSend)(LSAP, sel_registerName("applicationProxyForIdentifier:"), appID);
    return proxy && [proxy respondsToSelector:sel_registerName("isInstalled")] && ((BOOL (*)(id, SEL))objc_msgSend)(proxy, sel_registerName("isInstalled"));
#endif
}

// ---- the engine --------------------------------------------------------------------------------------------------------------------------------
static NSString *OwnDir(void) { return R(@kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName); }
static NSString *ReuseDir(void) { return R(@kMSBDWebEngineRoot "/" kMSBDWebEngineReuseName); }
static NSString *PartialPath(void) { return R(@kMSBDWebEngineRoot "/" kMSBDWebEnginePartialName); }
static NSString *StagingDir(void) { return R(@kMSBDWebEngineRoot "/" kMSBDWebEngineStagingName); }
// The logical spelling of an engine folder (what the web apps' Frameworks links name).
static NSString *Logical(NSString *physical) { return gRoot.length && [physical hasPrefix:gRoot] ? [physical substringFromIndex:gRoot.length] : physical; }
static BOOL OwnReady(void) { return IsRealDir(OwnDir()) && Exists([OwnDir() stringByAppendingPathComponent:@".complete"]); }
static NSDictionary *Manifest(NSString **why) {
    NSString *t = [NSString stringWithContentsOfFile:gPin.manifest encoding:NSUTF8StringEncoding error:nil];
    NSDictionary *m = MSBDWebEngineManifestFrom(t, why);
    if (m && m.count != gPin.files) { if (why) *why = @"the engine's file list is not the pinned engine's"; return nil; }
    return m;
}
static NSDictionary *CodeIDs(NSString **why) {
    NSString *t = [NSString stringWithContentsOfFile:gPin.codeid encoding:NSUTF8StringEncoding error:nil];
    return MSBDWebEngineManifestFrom(t, why);
}
// The official engine's `.purgecaches` out of an engine folder (kMSBDWebEnginePurgeMarker: with it every web app start threw Gecko's
// startup caches away). YES when it is not there afterwards.
static BOOL DropPurgeMarker(NSString *engineDir) {
    NSString *m = [engineDir stringByAppendingPathComponent:@kMSBDWebEnginePurgeMarker];
    if (unlink(m.fileSystemRepresentation) == 0) WLog(@"engine: %s left out (Gecko would purge its startup caches at every start)", kMSBDWebEnginePurgeMarker);
    struct stat st;
    return lstat(m.fileSystemRepresentation, &st) != 0 && errno == ENOENT;
}
// Our own files put into an engine folder: our GeckoView (the app layer's), the pref files and the start-up script (291b: reject-only
// cookie rules, webapps/cookies). Pairs: the share's name, the place in the engine folder (WebEngine.h MSBDWebEngineOurFiles).
// Each is a new file (unlink, then copy): a running web app keeps the one it has open. The purge marker out (260h).
static BOOL Flushed(NSString *p);   // (below)
static BOOL PutOurFiles(NSString *engineDir) {
    NSString *share = R(@kMSBDWebAppsShare);
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSArray *pair in MSBDWebEngineOurFiles()) {
        // (314, review 311 S7b: copied beside it and renamed into place -- a web app starting meanwhile never finds the file missing or half
        // copied; one already running keeps the file it has open)
        if (!MSBDMkdirs(engineDir, [pair[1] stringByDeletingLastPathComponent])) return NO;
        NSString *to = [engineDir stringByAppendingPathComponent:pair[1]], *tmp = [to stringByAppendingFormat:@".%d.new", (int)getpid()];
        RemoveTree(tmp);
        if (![fm copyItemAtPath:[share stringByAppendingPathComponent:pair[0]] toPath:tmp error:nil]) { RemoveTree(tmp); return NO; }
        chmod(tmp.fileSystemRepresentation, [pair[0] isEqual:@"GeckoView"] ? 0755 : 0644);
        if (!Flushed(tmp) || rename(tmp.fileSystemRepresentation, to.fileSystemRepresentation) != 0) { RemoveTree(tmp); return NO; }   // (on the disk before it takes the name: a restart right after left it empty, 656)
    }
    return DropPurgeMarker(engineDir);
}
// Our files in a ready engine are the package's now (291b): a package upgrade (or a re-pin of the app layer) brings new ones -- before, the
// engine kept the files of the build that made it for good (the first engine's GeckoView, pref file; no start-up script at all).
static BOOL OurFilesCurrent(NSString *engineDir) {
    NSString *share = R(@kMSBDWebAppsShare);
    for (NSArray *pair in MSBDWebEngineOurFiles()) {
        NSData *want = [NSData dataWithContentsOfFile:[share stringByAppendingPathComponent:pair[0]]];
        NSData *have = [NSData dataWithContentsOfFile:[engineDir stringByAppendingPathComponent:pair[1]]];
        if (!want || ![want isEqualToData:have]) return NO;
    }
    return YES;
}

// 514b (544 E1): the room for the new engine. Too little: what an earlier pin left goes first (RemoveOtherTags) -- every web app is made for this pin
// since the update (one it could not rebuild: at the next look), and its ~290 MB are often all that is missing on a nearly full iPad: before, it
// waited for the new engine while the new engine waited for its room, and no web app opened. Then the room is read again, for up to 5 s: the system may give
// deleted files' room back a moment late. With enough room the earlier engine stays until the new one is ready, as before. The room, or -1.
static BOOL RemoveOtherTags(void);
static long long RoomFor(long long need) {
    long long room = FreeBytes();
    if (room < 0 || room >= need || !RemoveOtherTags()) return room;
    long long before = room;
    for (int i = 0; i < 10 && (room = FreeBytes()) >= 0 && room < need; i++) usleep(500000);
    WLog(@"room: need %lld, had %lld: an earlier pin's files removed first, now %lld", need, before, room);
    return room;
}
static NSString *RoomSentence(long long need, long long room, BOOL setUp) {
    return [NSString stringWithFormat:@"The web engine needs %lld MB of free storage%@; this iPad has %lld MB. Free some storage and try again.",
            (need + 999999) / 1000000, setUp ? @" to be set up" : @"", room / 1000000];
}
static void ChownTree(NSString *p);
// 563: a file (or folder) is on the disk now. ldid and copyfile leave theirs in memory: a forced restart soon after the rename could leave an empty
// one behind a mark that says "ready", and nothing would make it again (a web app that never opens; the way out was to delete it, with its sign-ins).
static BOOL Flushed(NSString *p) {
    int fd = open(p.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    BOOL ok = fd >= 0 && fsync(fd) == 0;
    int e = errno;
    if (fd >= 0) close(fd);
    errno = e;
    return ok;
}
// Our own copy made from Reynard's bundle `rb` (its version the pinned one, its files already checked the same): every official file copied
// (Reynard's files only read), each Mach-O then signed ad hoc again as the pinned tipa ships it, the copy checked as a download is (every file by
// sha256, code by its code identity, nothing extra), our files in, renamed into place. Not links into Reynard's bundle: a web app is a platform
// binary and dyld refuses to map a file TrollStore signed into it ("mapping process is a platform binary, but mapped file is not": device
// row 273, iPadOS 15.6.1, 15 Dec). It saves the download, not the room: the copy is as big as a downloaded one. YES, or NO + *why.
static BOOL CopyFromReynard(NSString *rb, NSDictionary *manifest, NSDictionary *codeIDs, NSString **why) {
    long long need = MSBDWebEngineRoomFor(gPin.size, gPin.size, gPin.unpacked), room = RoomFor(need);
    if (room >= 0 && room < need) {
        if (why) *why = RoomSentence(need, room, YES);
        WLog(@"room: need %lld, have %lld: refused before the copy from Reynard", need, room);
        return NO;
    }
    StateWrite(MSBDWebEngineUnpacking, @"reynard", 0, gPin.unpacked, nil);
    RemoveTree(StagingDir());
    if (mkdir(StagingDir().fileSystemRepresentation, 0755) != 0) { if (why) *why = @"The web engine's folder can't be made."; return NO; }
    NSString *src = [rb stringByAppendingPathComponent:@"Frameworks"], *w = nil;
    long long copied = 0, lastNote = 0;
    for (NSString *rel in manifest) {
        NSString *from = [src stringByAppendingPathComponent:rel], *to = [StagingDir() stringByAppendingPathComponent:rel];
        struct stat st;
        // (the data only: a new file of root's, no owner, mode, flags, extended attributes or ACL of Reynard's -- a clone or COPYFILE_ALL would
        // carry them over; review 282 W10. The mode is set just below, the owner by ChownTree before the rename.)
        if (!MSBDMkdirs(StagingDir(), [rel stringByDeletingLastPathComponent]) || lstat(from.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)
            || copyfile(from.fileSystemRepresentation, to.fileSystemRepresentation, NULL, COPYFILE_DATA | COPYFILE_NOFOLLOW | COPYFILE_EXCL) != 0) {
            w = [NSString stringWithFormat:@"%@ can't be copied", rel]; break;
        }
        chmod(to.fileSystemRepresentation, codeIDs[rel] ? 0755 : 0644);
        if (codeIDs[rel]) {
            NSString *out = nil;
            int rc = Run(R(@kWALdid), @[@"-S", to], 300.0, &out);
            if (rc != 0) { WLog(@"ldid %@: rc %d %@", rel, rc, out); w = [NSString stringWithFormat:@"%@ can't be signed (ldid %d)", rel, rc]; break; }
        }
        if (!Flushed(to)) { w = [NSString stringWithFormat:@"%@ can't be written", rel]; break; }
        copied += st.st_size;
        if (copied - lastNote >= (16 << 20)) { lastNote = copied; StateWrite(MSBDWebEngineUnpacking, @"reynard", copied, gPin.unpacked, nil); }
    }
    NSSet *skip = [NSSet setWithObject:@"GeckoView.framework/_CodeSignature/CodeResources"];   // (TrollStore's re-made seal; ours replaces it below)
    if (!w && !MSBDWebEngineDirMatches(StagingDir().fileSystemRepresentation, manifest, codeIDs, YES, skip, nil, NO, YES, &w)) w = [@"the copy: " stringByAppendingString:w ?: @"?"];
    if (!w && !PutOurFiles(StagingDir())) w = @"the web app files of the package are missing";
    if (!w && !WriteFileAtomic([StagingDir() stringByAppendingPathComponent:@".complete"], [@"reynard" dataUsingEncoding:NSUTF8StringEncoding], 0644)) w = @"the engine's folder can't be made";
    if (!w) ChownTree(StagingDir());   // (root's, as a downloaded copy is)
    if (!w) { RemoveTree(OwnDir()); if (rename(StagingDir().fileSystemRepresentation, OwnDir().fileSystemRepresentation) != 0) w = @"the engine's folder can't be made"; }
    if (w) { RemoveTree(StagingDir()); WLog(@"engine: the copy from Reynard failed (%@)", w); if (why) *why = w; return NO; }
    WLog(@"engine: our own copy made from Reynard at %@ (%lu files, %lld bytes; nothing downloaded)", rb, (unsigned long)manifest.count, copied);
    return YES;
}
// Where our own copy came from: "reynard" (copied from the installed Reynard) or "own" (downloaded).
static NSString *OwnSource(void) {
    NSString *s = [NSString stringWithContentsOfFile:[OwnDir() stringByAppendingPathComponent:@".complete"] encoding:NSUTF8StringEncoding error:nil];
    return [s isEqualToString:@"reynard"] ? @"reynard" : @"own";
}

// ---- the download (NSURLSession, resumed with Range; the part is kept for a later resume when the network or the room runs out) ------------------
@interface WADownload : NSObject <NSURLSessionDataDelegate>
@property (nonatomic) int fd;
@property (nonatomic) long long have, total, lastNote;
@property (nonatomic, copy) NSString *error;
@property (nonatomic) BOOL restarted;
@property (nonatomic) int redirects;
@property (nonatomic) BOOL dropPart;   // (314 S3: the answer was not the pinned file: its part is deleted, never resumed)
@property (nonatomic, strong) dispatch_semaphore_t done;
@end
@implementation WADownload
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)req completionHandler:(void (^)(NSURLRequest *))ch {
    // (314 S3: https stays https -- this tool has no App Transport Security --, at most 5 redirects; else no redirect: the download stops)
    if (!MSBDWebEngineRedirectOK(gPin.url, req.URL, self.redirects)) {
        WLog(@"download: a redirect to %@://%@ refused (%d before it)", req.URL.scheme ?: @"?", req.URL.host ?: @"?", self.redirects);
        self.error = self.redirects >= kMSBDWebEngineMaxRedirects ? @"The web engine's download went through too many addresses. Try again later."
                                                                  : @"The web engine's download was sent to an address that isn't secure. Try again later.";
        ch(nil); return;
    }
    self.redirects++;
    NSMutableURLRequest *m = [req mutableCopy];   // (the Range goes on to the release's file host)
    if (self.have > 0) [m setValue:[NSString stringWithFormat:@"bytes=%lld-", self.have] forHTTPHeaderField:@"Range"];
    ch(m);
}
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveResponse:(NSURLResponse *)resp completionHandler:(void (^)(NSURLSessionResponseDisposition))ch {
    if (self.error) { ch(NSURLSessionResponseCancel); return; }   // (a refused redirect's own answer)
    NSHTTPURLResponse *h = [resp isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)resp : nil;
    long code = h ? (long)h.statusCode : 200;
    // (a stated length is the encoded size when the answer is compressed: then only the decoded bytes count, below; 314)
    NSString *enc = [[h valueForHTTPHeaderField:@"Content-Encoding"] lowercaseString];
    long long stated = enc.length && ![enc isEqualToString:@"identity"] ? -1 : resp.expectedContentLength;
    if (code == 206 && self.have > 0) {
        // (only the part asked for is appended: its Content-Range starts where the part ends, runs to the pin's last byte and names the pinned
        // size, and its length is that rest; anything else -- a proxy that answers another range, a "/*" -- starts over from the first byte,
        // never appended; review 282 W11, 314 S3)
        NSString *cr = [h valueForHTTPHeaderField:@"Content-Range"];
        if (!MSBDWebEngineRangeOK(cr, self.have, self.total) || !MSBDWebEngineLengthOK(stated, self.have, self.total)) {
            WLog(@"download: asked from %lld, the answer is the range \"%@\": started over", self.have, cr ?: @"");
            self.error = @"range"; ch(NSURLSessionResponseCancel); return;
        }
        WLog(@"download: resumed at %lld bytes", self.have); ch(NSURLSessionResponseAllow); return;
    }
    if (code == 200 || (code == 206 && self.have == 0)) {
        if (!MSBDWebEngineLengthOK(stated, 0, self.total)) {   // (314 S3: another file than the pinned one: not a byte of it kept)
            WLog(@"download: the answer says %lld bytes, the pinned engine has %lld: refused", stated, self.total);
            self.error = @"The web engine's download isn't the expected file. Try again later."; self.dropPart = YES;
            ch(NSURLSessionResponseCancel); return;
        }
        if (self.have > 0) { WLog(@"download: the server sent the whole file (%ld): started over", code); self.restarted = YES; }
        if (ftruncate(self.fd, 0) != 0 || lseek(self.fd, 0, SEEK_SET) != 0) { self.error = @"The download can't be saved."; ch(NSURLSessionResponseCancel); return; }
        self.have = 0; ch(NSURLSessionResponseAllow); return;
    }
    if (code == 416) { self.error = @"range"; ch(NSURLSessionResponseCancel); return; }
    self.error = [NSString stringWithFormat:@"The web engine's download page answered %ld. Try again later.", code];
    ch(NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveData:(NSData *)data {
    if (self.error) return;
    if (gPin.stopAfterBytes >= 0 && self.have + (long long)data.length > gPin.stopAfterBytes)   // (test: the part ends exactly there)
        data = [data subdataWithRange:NSMakeRange(0, (NSUInteger)MAX(gPin.stopAfterBytes - self.have, 0LL))];
    if (!MSBDWebEngineChunkFits(self.have, (long long)data.length, self.total)) {   // (314 S3: never more than the pin, whatever the answer said)
        WLog(@"download: more than the pinned %lld bytes came: stopped, the part deleted", self.total);
        self.error = @"The web engine's download is larger than the expected file. Try again later."; self.dropPart = YES;
        [t cancel]; return;
    }
    __block BOOL ok = YES;
    [data enumerateByteRangesUsingBlock:^(const void *bytes, NSRange r, BOOL *stop) {
        const char *b = bytes; size_t left = r.length;
        while (left) { ssize_t n = write(self.fd, b, left); if (n <= 0) { ok = NO; *stop = YES; return; } b += n; left -= (size_t)n; }
    }];
    if (!ok) {
        self.error = errno == ENOSPC ? @"There isn't enough storage left on this iPad for the web engine." : @"The download can't be saved.";
        [t cancel]; return;
    }
    self.have += (long long)data.length;
    if (gPin.stopAfterBytes >= 0 && self.have >= gPin.stopAfterBytes) { self.error = @"test: stopped"; [t cancel]; return; }
    if (self.have - self.lastNote >= (1 << 20) || self.have >= self.total) { self.lastNote = self.have; StateWrite(MSBDWebEngineDownloading, @"own", self.have, self.total, nil); }
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)e {
    if (e && !self.error) {
        NSInteger c = e.code;
        if ([e.domain isEqual:NSURLErrorDomain] && (c == NSURLErrorNotConnectedToInternet || c == NSURLErrorNetworkConnectionLost || c == NSURLErrorDataNotAllowed
            || c == NSURLErrorCannotFindHost || c == NSURLErrorCannotConnectToHost || c == NSURLErrorDNSLookupFailed || c == NSURLErrorInternationalRoamingOff))
            self.error = @"The web engine can't be downloaded: this iPad isn't connected to the internet.";
        else if ([e.domain isEqual:NSURLErrorDomain] && c == NSURLErrorTimedOut) self.error = @"The web engine's download stopped (no answer). Try again.";
        else self.error = [NSString stringWithFormat:@"The web engine's download stopped (%@ %ld). Try again.", e.domain, (long)c];
        WLog(@"download: %@ (%@)", self.error, e);
    }
    dispatch_semaphore_signal(self.done);
}
@end

// Downloads (or resumes) the tipa into the part file. YES: the part is the whole size. NO + *why (the part is kept).
static BOOL Download(NSString **why) {
    MkdirP([PartialPath() stringByDeletingLastPathComponent], 0755);
    for (int attempt = 0; attempt < 2; attempt++) {
        int fd = open(PartialPath().fileSystemRepresentation, O_WRONLY | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0644);
        if (fd < 0) { if (why) *why = @"The download can't be saved."; return NO; }
        struct stat st; fstat(fd, &st);
        long long have = (long long)st.st_size;
        if (have > gPin.size) { ftruncate(fd, 0); have = 0; }
        lseek(fd, 0, SEEK_END);
        if (have == gPin.size) { close(fd); return YES; }
        WADownload *dl = [WADownload new];
        dl.fd = fd; dl.have = have; dl.total = gPin.size; dl.lastNote = have; dl.done = dispatch_semaphore_create(0);
        StateWrite(MSBDWebEngineDownloading, @"own", have, gPin.size, nil);
        WLog(@"download: %@ from %lld of %lld bytes", gPin.url, have, gPin.size);
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 30; cfg.timeoutIntervalForResource = 3600; cfg.waitsForConnectivity = NO;
        cfg.HTTPAdditionalHeaders = @{ @"User-Agent": @"MacStatusBarAndDock-WebApps/1" };
        NSOperationQueue *q = [NSOperationQueue new]; q.maxConcurrentOperationCount = 1;
        NSURLSession *s = [NSURLSession sessionWithConfiguration:cfg delegate:dl delegateQueue:q];
        NSURL *url = [NSURL URLWithString:gPin.url];
        if (!url) { close(fd); if (why) *why = @"The web engine's address is wrong."; return NO; }
        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
        if (have > 0) [req setValue:[NSString stringWithFormat:@"bytes=%lld-", have] forHTTPHeaderField:@"Range"];
        [[s dataTaskWithRequest:req] resume];
        dispatch_semaphore_wait(dl.done, DISPATCH_TIME_FOREVER);
        [s finishTasksAndInvalidate];
        fsync(fd); close(fd);
        if ([dl.error isEqual:@"range"] && attempt == 0) { WLog(@"download: the part did not fit the file (416): started over"); truncate(PartialPath().fileSystemRepresentation, 0); continue; }
        if (dl.dropPart) unlink(PartialPath().fileSystemRepresentation);
        if (dl.error) { if (why) *why = [dl.error isEqual:@"test: stopped"] ? @"The download stopped (test)." : dl.error; return NO; }
        if (FileSize(PartialPath()) != gPin.size) { if (why) *why = @"The web engine's download ended early. Try again."; return NO; }
        return YES;
    }
    if (why) *why = @"The web engine's download can't be resumed. Try again.";
    return NO;
}

// The tipa's size and sha256 are the pin's. NO: the part is deleted (a damaged download is never resumed).
static BOOL VerifyTipa(NSString **why) {
    StateWrite(MSBDWebEngineVerifying, @"own", gPin.size, gPin.size, nil);
#if DEBUG || MSBDWA_MACTEST
    if (gPin.flipByteAt >= 0) {   // (test: one byte of the finished download changed)
        int fd = open(PartialPath().fileSystemRepresentation, O_RDWR | O_NOFOLLOW);
        unsigned char c = 0;
        if (fd >= 0 && pread(fd, &c, 1, gPin.flipByteAt) == 1) { c ^= 0x01; pwrite(fd, &c, 1, gPin.flipByteAt); WLog(@"TEST: byte %lld of the download changed", gPin.flipByteAt); }
        if (fd >= 0) close(fd);
    }
#endif
    char got[65] = {0};
    long long size = FileSize(PartialPath());
    if (size != gPin.size || !MSBDSHA256File(PartialPath().fileSystemRepresentation, got) || strcmp(got, gPin.sha256.UTF8String) != 0) {
        WLog(@"verify: size %lld sha256 %s -- not the pinned engine: the download is deleted", size, got);
        unlink(PartialPath().fileSystemRepresentation);
        if (why) *why = @"The web engine's download was damaged and has been deleted. Try again.";
        return NO;
    }
    WLog(@"verify: the download is the pinned engine (%lld bytes, sha256 %s)", size, got);
    return YES;
}

// Our own copy: download (or resume), check, unpack into the staging folder with the manifest, our files in, renamed into place. YES or *why.
static BOOL GetOwnEngine(NSString **why) {
    if (OwnReady()) return YES;
    NSString *w = nil;
    NSDictionary *manifest = Manifest(&w);
    if (!manifest) { if (why) *why = [NSString stringWithFormat:@"The web app files of MacStatusBar&Dock are damaged (%@). Reinstall it.", w]; return NO; }
    long long part = FileSize(PartialPath());
    if (part > gPin.size) {   // (314 S3: never the pinned file: deleted before the room check, which it could otherwise fail for good)
        WLog(@"download: a part of %lld bytes, more than the pinned %lld: deleted", part, gPin.size);
        unlink(PartialPath().fileSystemRepresentation);
        part = -1;
    }
    long long need = MSBDWebEngineRoomFor(part, gPin.size, gPin.unpacked), room = RoomFor(need);
    if (room >= 0 && room < need) {
        if (why) *why = RoomSentence(need, room, NO);
        WLog(@"room: need %lld, have %lld: refused before the download", need, room);
        return NO;
    }
    if (!Download(why)) return NO;
    if (gPin.stopBeforeVerify) { if (why) *why = @"The download stopped before its check (test)."; return NO; }
    if (!VerifyTipa(why)) return NO;
    need = MSBDWebEngineRoomFor(gPin.size, gPin.size, gPin.unpacked); room = RoomFor(need);
    if (room >= 0 && room < need) {
        if (why) *why = RoomSentence(need, room, YES);
        WLog(@"room: need %lld, have %lld: refused before the unpack (the download is kept)", need, room);
        return NO;
    }
    StateWrite(MSBDWebEngineUnpacking, @"own", 0, gPin.unpacked, nil);
    RemoveTree(StagingDir());
    if (mkdir(StagingDir().fileSystemRepresentation, 0755) != 0) { if (why) *why = @"The web engine's folder can't be made."; return NO; }
    __block long long lastNote = 0;
    long n = MSBDZipExtract(PartialPath().fileSystemRepresentation, kMSBDWebEngineZipPrefix, StagingDir().fileSystemRepresentation, manifest, ^(long long written) {
        if (written - lastNote >= (8 << 20)) { lastNote = written; StateWrite(MSBDWebEngineUnpacking, @"own", written, gPin.unpacked, nil); }
    }, &w);
    if (n < 0 || (NSUInteger)n != manifest.count) {
        WLog(@"unpack: %@ (%ld files)", w, n);
        RemoveTree(StagingDir());
        if (why) *why = [NSString stringWithFormat:@"The web engine can't be set up: %@.", w ?: @"files are missing"];
        return NO;
    }
    if (!PutOurFiles(StagingDir())) { RemoveTree(StagingDir()); if (why) *why = @"The web app files of MacStatusBar&Dock are missing. Reinstall it."; return NO; }
    // (the mark that all of it is there; without it the engine did not count, and 111 MB were fetched again, 656)
    if (!WriteFileAtomic([StagingDir() stringByAppendingPathComponent:@".complete"], [@"own" dataUsingEncoding:NSUTF8StringEncoding], 0644)) { RemoveTree(StagingDir()); if (why) *why = @"The web engine can't be set up: there is no room for it."; return NO; }
    RemoveTree(OwnDir());
    if (rename(StagingDir().fileSystemRepresentation, OwnDir().fileSystemRepresentation) != 0) { RemoveTree(StagingDir()); if (why) *why = @"The web engine's folder can't be made."; return NO; }
    unlink(PartialPath().fileSystemRepresentation);
    rmdir([PartialPath() stringByDeletingLastPathComponent].fileSystemRepresentation);
    WLog(@"engine: our own copy is ready (%ld files)", n);
    return YES;
}

// The engine the web apps use: our own copy when it is there; else (`mayGet`: an add, Download Again) one made now -- copied from Reynard
// when Reynard is exactly the pinned engine (checked, copied, the copy checked again), else downloaded. Once made it no longer depends on
// Reynard: an update, a move or a removal of Reynard changes nothing for the web apps. *source: where the copy came from (own | reynard).
// The folder (physical), or nil + *why.
// Once this package's engine is ready, what an earlier pin left in the engine folder goes: another tag's folder (~305 MB each), its staging or
// links-only overlay, its part of a download. Kept: this tag's folder, the state, this tag's part, a signing file of a run now. The folder is
// root's and holds only our files (review 282 W4: before, the first pin bump left the old engine for good, package removal included).
// (514b: `remove` NO only looks. YES: there is, or was, something.)
static BOOL OtherTags(BOOL remove) {
    NSString *root = R(@kMSBDWebEngineRoot), *part = [PartialPath() lastPathComponent];
    BOOL any = NO;
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil] ?: @[]) {
        if ([n isEqualToString:@kMSBDWebEngineOwnName] || [n isEqualToString:[@kMSBDWebEngineState lastPathComponent]] || [n hasPrefix:@".ents-"]) continue;
        if ([n hasPrefix:[@kMSBDWebEngineState lastPathComponent]]) { if (remove) RemoveTree([root stringByAppendingPathComponent:n]); continue; }   // (the state's file being written, or left by a run that was stopped: no pin's)
        if ([n isEqualToString:[[PartialPath() stringByDeletingLastPathComponent] lastPathComponent]]) {
            for (NSString *p in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[root stringByAppendingPathComponent:n] error:nil] ?: @[]) {
                if ([p isEqualToString:part]) continue;
                if (!remove) any = YES;
                else if (RemoveTree([[root stringByAppendingPathComponent:n] stringByAppendingPathComponent:p])) { any = YES; WLog(@"engine: an earlier pin's download part %@ removed", p); }
            }
            continue;
        }
        if (!remove) any = YES;
        else if (RemoveTree([root stringByAppendingPathComponent:n])) { any = YES; WLog(@"engine: %@ of an earlier pin removed", n); }
    }
    return any;
}
static BOOL RemoveOtherTags(void) { return OtherTags(YES); }
static NSString *EnsureEngine(BOOL mayGet, NSString **source, NSString **why) {
    if (source) *source = nil;
    RemoveTree(ReuseDir());   // (a links-only overlay an earlier test build made: never loadable, see CopyFromReynard)
    RemoveTree([ReuseDir() stringByAppendingString:@".staging"]);
    if (OwnReady()) {
        RemoveOtherTags();
        if (!OurFilesCurrent(OwnDir())) WLog(@"engine: our files %@", PutOurFiles(OwnDir()) ? @"brought up to this package's" : @"could not be brought up to this package's (left as they were)");
        DropPurgeMarker(OwnDir());   // (a copy an earlier build made still has it)
        NSString *s = OwnSource(); if (source) *source = s; StateWrite(MSBDWebEngineReady, s, 0, 0, nil); return OwnDir();
    }
    if (!mayGet) { if (why) *why = @"The web engine isn't on this iPad."; StateWrite(MSBDWebEngineAbsent, @"", 0, 0, nil); return nil; }
    NSString *ver = nil, *rb = ReynardBundle(&ver);
    if (rb && [ver isEqualToString:@kMSBDWebEngineTag]) {
        NSString *w = nil;
        NSDictionary *manifest = Manifest(&w), *codeIDs = manifest ? CodeIDs(&w) : nil;
        StateWrite(MSBDWebEngineVerifying, @"reynard", 0, 0, nil);
        NSSet *skip = [NSSet setWithObject:@"GeckoView.framework/_CodeSignature/CodeResources"];   // (re-sealed when TrollStore re-signs; never used)
        if (manifest && codeIDs && MSBDWebEngineDirMatches([rb stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation, manifest, codeIDs, YES, skip, nil, NO, NO, &w)) {
            if (CopyFromReynard(rb, manifest, codeIDs, &w)) {
                WLog(@"engine: Reynard %@ at %@ is the pinned engine: copied (Reynard only read)", ver, rb);
                if (source) *source = @"reynard";
                RemoveOtherTags();
                StateWrite(MSBDWebEngineReady, @"reynard", 0, 0, nil);
                return OwnDir();
            }
        } else WLog(@"engine: Reynard %@ at %@ is not the pinned engine (%@): not used", ver, rb, w);
    } else if (rb) WLog(@"engine: Reynard %@ is installed, the pinned engine is %s: not used", ver ?: @"?", kMSBDWebEngineTag);
    NSString *w = nil;
    if (!GetOwnEngine(&w)) {
        StateWrite(MSBDWebEngineFailed, @"own", FileSize(PartialPath()), gPin.size, w);
        if (why) *why = w;
        return nil;
    }
    if (source) *source = @"own";
    RemoveOtherTags();
    StateWrite(MSBDWebEngineReady, @"own", 0, 0, nil);
    return OwnDir();
}
// Everything of the engine gone: the whole engine folder (root's, only our files: this tag's copy and any earlier pin's, an overlay, a part, a
// staging folder, the state). Not only this tag's names: an earlier pin's folder would keep the folder and ~305 MB for good (review 282 W4).
static void RemoveSafeBrowsingCache(void) {
    NSString *sbParent = RealDirBeneath(R(kWAMobile), [[@kMSBDWebAppSafeBrowsingCache stringByDeletingLastPathComponent] substringFromIndex:strlen("/var/mobile/")]);
    if (sbParent) RemoveTree([sbParent stringByAppendingPathComponent:[@kMSBDWebAppSafeBrowsingCache lastPathComponent]]);
}
static void RemoveEngine(void) {
    // (316: the state goes first, under the state's lock, so the verb's beat, which writes only over a state it read, never makes the folder again)
    os_unfair_lock_lock(&gStateLock);
    unlink(RC(kMSBDWebEngineState));
    os_unfair_lock_unlock(&gStateLock);
    RemoveTree(R(@kMSBDWebEngineRoot));
    RemoveSafeBrowsingCache();
    WLog(@"engine: removed");
}

// ---- the record -------------------------------------------------------------------------------------------------------------------------------
static NSDictionary *RecordRead(NSString **why) {
#if MSBDWA_MACTEST
    uid_t owner = getuid();
#else
    uid_t owner = 0;
#endif
    return MSBDWebAppRecordRead(RC(kMSBDWebAppRecordFile), owner, why);
}
static BOOL RecordWrite(NSDictionary *r, NSString **why) {
    MkdirP([R(@kMSBDWebAppRecordFile) stringByDeletingLastPathComponent], 0755);
    return MSBDWebAppRecordWrite(r, RC(kMSBDWebAppRecordFile), why);
}
// (375) A deleted web app's id does not stay in the prewarm quit set: web app ids are never given again, so a web app id the record no longer
// lists is gone (the one just deleted, or one deleted before this version). The file is mobile's, in mobile's Preferences folder, never through
// a link; its order and refuseAll stay. SpringBoard is asked to republish its set (it prunes the same ids from memory, statusbar/MSBDForceQuit.x).
static void QuitSetDropWebApps(NSDictionary *rec) {
    NSString *name = @(kMSBDPrewarmQuitSetFile).lastPathComponent;
    int dfd = OpenDirBeneath(R(@"/var/jb/var/mobile"), @"Library/Preferences");
    if (dfd >= 0) {
        struct stat st;
        NSData *d = ReadSmallAt(dfd, name, 256 * 1024, &st);
        if (d) {
            NSMutableSet<NSString *> *drop = [NSMutableSet set];
            for (NSString *b in MSBDPrewarmQuitSetArrayFromPlist(d)) if (MSBDWebAppIsID(b) && !MSBDWebAppEntryForID(rec, b)) [drop addObject:b];
            NSData *nd = drop.count ? MSBDPrewarmQuitSetPlistDropping(d, drop) : nil;
            if (nd && WriteAtOwned(dfd, name, nd, st.st_mode & 0777, st.st_uid, st.st_gid)) WLog(@"quit set: %lu deleted web app id(s) dropped", (unsigned long)drop.count);
        }
        close(dfd);
    }
    notify_post("com.besiktasliseba.macstatusbar.prewarm.republish");
}

// ---- the icon: the name's first letter on a colour of the site's (WA6 brings the site's own icon) ------------------------------------------------
static BOOL DrawLetterIcon(NSString *path, int px, NSString *letter, uint32_t rgb) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(NULL, px, px, 8, 0, cs, kCGImageAlphaPremultipliedLast);
    BOOL ok = NO;
    if (c) {
        CGContextSetRGBFillColor(c, ((rgb >> 16) & 255) / 255.0, ((rgb >> 8) & 255) / 255.0, (rgb & 255) / 255.0, 1);
        CGContextFillRect(c, CGRectMake(0, 0, px, px));
        CTFontRef font = CTFontCreateUIFontForLanguage(kCTFontUIFontEmphasizedSystem, px * 0.56, NULL);
        CGColorRef white = CGColorCreate(cs, (CGFloat[]){1, 1, 1, 1});
        NSDictionary *attrs = @{ (__bridge id)kCTFontAttributeName: (__bridge id)font, (__bridge id)kCTForegroundColorAttributeName: (__bridge id)white };
        CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)[[NSAttributedString alloc] initWithString:letter attributes:attrs]);
        CGRect b = CTLineGetImageBounds(line, c);
        CGContextSetTextPosition(c, (px - b.size.width) / 2 - b.origin.x, (px - b.size.height) / 2 - b.origin.y);
        CTLineDraw(line, c);
        CFRelease(line); CGColorRelease(white); if (font) CFRelease(font);
        CGImageRef img = CGBitmapContextCreateImage(c);
        CGImageDestinationRef d = img ? CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], CFSTR("public.png"), 1, NULL) : NULL;
        if (d) { CGImageDestinationAddImage(d, img, NULL); ok = CGImageDestinationFinalize(d); CFRelease(d); }
        if (img) CGImageRelease(img);
        CGContextRelease(c);
    }
    CGColorSpaceRelease(cs);
    return ok;
}
static uint32_t SiteColour(NSString *startURL) {
    static const uint32_t palette[] = { 0x0A84FF, 0x30B0C7, 0x34C759, 0xFF9F0A, 0xFF375F, 0xBF5AF2, 0x5E5CE6, 0xAC8E68, 0x64748B, 0xE5484D };
    NSString *host = [NSURLComponents componentsWithString:startURL].host ?: @"";
    NSString *reg = MSBDWebAppRegistrableDomain(MSBDWebAppHostASCII(host) ?: host) ?: host;
    uint32_t h = 2166136261u;
    for (const char *p = reg.UTF8String; p && *p; p++) { h ^= (uint8_t)*p; h *= 16777619u; }
    return palette[h % (sizeof palette / sizeof palette[0])];
}
static NSString *FirstLetter(NSString *name) {
    NSString *t = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!t.length) return @"?";
    NSRange r = [t rangeOfComposedCharacterSequenceAtIndex:0];
    return [[t substringWithRange:r] uppercaseString];
}

// ---- building one web app ---------------------------------------------------------------------------------------------------------------------
static NSString *ExecName(NSString *appID) { return [@"WebApp-" stringByAppendingString:[appID substringFromIndex:strlen(kMSBDWebAppIDPrefix)]]; }
static NSString *TemplateStamp(void) {
    NSString *s = [NSString stringWithContentsOfFile:R(@kMSBDWebAppsShare "/Template.stamp") encoding:NSUTF8StringEncoding error:nil];
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}
static NSDictionary *EntitlementsFor(NSString *file, NSString *appID) {
    NSMutableDictionary *e = [[NSDictionary dictionaryWithContentsOfFile:[R(@kMSBDWebAppsShare) stringByAppendingPathComponent:file]] mutableCopy];
    if (!e) return nil;
    if (appID) e[@"application-identifier"] = appID;
    return e;
}
// Signs one executable of the new bundle with the iPad's ldid, its entitlements in a temporary file of root's.
static BOOL Sign(NSString *binary, NSDictionary *ents, NSString *ident, NSString **why) {
    NSString *tmp = [R(@kMSBDWebEngineRoot) stringByAppendingFormat:@"/.ents-%d.plist", (int)getpid()];
    MkdirP(R(@kMSBDWebEngineRoot), 0755);
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:ents format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!d || !WriteFileAtomic(tmp, d, 0600)) { if (why) *why = @"the app can't be signed"; return NO; }
    NSString *out = nil;
    int rc = Run(R(@kWALdid), @[[@"-S" stringByAppendingString:tmp], [@"-I" stringByAppendingString:ident], binary], 120.0, &out);
    unlink(tmp.fileSystemRepresentation);
    if (rc != 0) { WLog(@"ldid %@: rc %d %@", binary.lastPathComponent, rc, out); if (why) *why = [NSString stringWithFormat:@"the app can't be signed (ldid %d)", rc]; return NO; }
    if (!Flushed(binary)) { WLog(@"%@: can't be flushed (%s)", binary.lastPathComponent, strerror(errno)); if (why) *why = @"the app can't be signed"; return NO; }
    (void)Flushed([binary stringByDeletingLastPathComponent]);   // (its folder's entry too, where the system can; only the file decides)
    return YES;
}
static void ChownTree(NSString *p) {
#if !MSBDWA_MACTEST
    NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtPath:p];
    lchown(p.fileSystemRepresentation, 0, 0);
    for (NSString *rel in en) lchown([p stringByAppendingPathComponent:rel].fileSystemRepresentation, 0, 0);
#else
    (void)p;
#endif
}
// The bundle of a web app at `dest` (a new folder): the template copied, its executables named after the id, Info.plists written, the icons
// drawn (or `iconsFrom`: an older copy's; its Notifications and Badges switch goes with them, 570), Frameworks linked to `engineLogical`, the
// three executables signed. YES or *why (dest removed).
static BOOL BuildBundle(NSString *dest, NSString *appID, NSString *name, NSString *startURL, NSArray *scope, NSDictionary *settings, NSString *engineLogical, NSString *iconsFrom, NSString **why) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *tpl = R(@kMSBDWebAppsShare "/Template.app");
    RemoveTree(dest);
#define WA_FAIL(text) do { if (why) *why = (text); RemoveTree(dest); return NO; } while (0)
    NSError *ce = nil;
    if (!IsRealDir(tpl) || ![fm copyItemAtPath:tpl toPath:dest error:&ce])
        WA_FAIL(ce.code == NSFileWriteOutOfSpaceError ? @"there isn't enough storage left on this iPad" : @"the web app template of MacStatusBar&Dock is missing; reinstall it");
    NSString *exe = ExecName(appID), *hexe = [exe stringByAppendingString:@" Helper"];
    NSString *hx = [dest stringByAppendingPathComponent:@"PlugIns/Reynard Helper.appex"];
    if (rename([dest stringByAppendingPathComponent:@"Reynard"].fileSystemRepresentation, [dest stringByAppendingPathComponent:exe].fileSystemRepresentation) != 0
        || rename([hx stringByAppendingPathComponent:@"Reynard Helper"].fileSystemRepresentation, [hx stringByAppendingPathComponent:hexe].fileSystemRepresentation) != 0)
        WA_FAIL(@"the web app template of MacStatusBar&Dock is damaged; reinstall it");
    NSMutableDictionary *info = [[NSDictionary dictionaryWithContentsOfFile:[dest stringByAppendingPathComponent:@"Info.plist"]] mutableCopy];
    NSMutableDictionary *hinfo = [[NSDictionary dictionaryWithContentsOfFile:[hx stringByAppendingPathComponent:@"Info.plist"]] mutableCopy];
    if (!info || !hinfo) WA_FAIL(@"the web app template of MacStatusBar&Dock is damaged; reinstall it");
    info[@"CFBundleIdentifier"] = appID; info[@"CFBundleName"] = name; info[@"CFBundleDisplayName"] = name; info[@"CFBundleExecutable"] = exe;
    [info removeObjectsForKeys:@[@"CFBundleURLTypes", @"UTImportedTypeDeclarations", @"CFBundleIconName", @"CFBundleDocumentTypes", @"UIFileSharingEnabled", @"LSSupportsOpeningDocumentsInPlace"]];
    info[@"CFBundleIcons"] = @{ @"CFBundlePrimaryIcon": @{ @"CFBundleIconFiles": @[@"WebAppIcon60x60"] } };
    info[@"CFBundleIcons~ipad"] = @{ @"CFBundlePrimaryIcon": @{ @"CFBundleIconFiles": @[@"WebAppIcon60x60", @"WebAppIcon76x76", @"WebAppIcon83.5x83.5"] } };
    // (WA4: the app's Keep Running / Block Trackers from its record entry -- `settings`, nil for a new app -- MSBDWebAppSiteModeFor)
    NSMutableDictionary *entryish = [@{ @"startURL": startURL, @"scope": scope } mutableCopy];
    if (settings[@"keepRunning"]) entryish[@"keepRunning"] = settings[@"keepRunning"];
    if (settings[@"blockTrackers"]) entryish[@"blockTrackers"] = settings[@"blockTrackers"];
    NSDictionary *siteMode = MSBDWebAppSiteModeFor(entryish);
    if (!siteMode) WA_FAIL(@"the web app can't be written");
    info[@kMSBDWebAppSiteModeKey] = siteMode;
    // (570) iPadOS takes an app from here for one of its own, and those can notify only with this key: without it a user's Allow is kept nowhere
    // and is asked for again at every notification. In every web app, whatever its switch says: a running one is never registered again.
    info[@"SBAppUsesLocalNotifications"] = @YES;
    BOOL notifies = iconsFrom && MSBDWebAppInfoNotifies([NSDictionary dictionaryWithContentsOfFile:[iconsFrom stringByAppendingPathComponent:@"Info.plist"]]);
    info[@kMSBDWebAppOwnKey] = MSBDWebAppOwnSetting(@{ @"template": TemplateStamp() }, notifies);
    hinfo[@"CFBundleIdentifier"] = MSBDWebAppHelperID(appID); hinfo[@"CFBundleExecutable"] = hexe;
    hinfo[@"CFBundleName"] = [name stringByAppendingString:@" Helper"]; hinfo[@"CFBundleDisplayName"] = [name stringByAppendingString:@" Helper"];
    NSData *d1 = [NSPropertyListSerialization dataWithPropertyList:info format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    NSData *d2 = [NSPropertyListSerialization dataWithPropertyList:hinfo format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!d1 || !d2 || !WriteFileAtomic([dest stringByAppendingPathComponent:@"Info.plist"], d1, 0644) || !WriteFileAtomic([hx stringByAppendingPathComponent:@"Info.plist"], d2, 0644))
        WA_FAIL(@"the web app can't be written");
    NSArray *icons = @[@[@"WebAppIcon60x60@2x.png", @120], @[@"WebAppIcon76x76@2x~ipad.png", @152], @[@"WebAppIcon83.5x83.5@2x~ipad.png", @167]];
    for (NSArray *ic in icons) {
        NSString *to = [dest stringByAppendingPathComponent:ic[0]];
        NSString *old = iconsFrom ? [iconsFrom stringByAppendingPathComponent:ic[0]] : nil;
        BOOL ok = old && FileSize(old) > 0 ? [fm copyItemAtPath:old toPath:to error:nil] : DrawLetterIcon(to, [ic[1] intValue], FirstLetter(name), SiteColour(startURL));
        if (!ok) WA_FAIL(@"the web app's icon can't be made");
    }
    if (iconsFrom) {   // (WA6: where kept icons came from -- the site's, or a picture the user chose -- goes with them)
        NSString *from = [iconsFrom stringByAppendingPathComponent:@kMSBDWebAppIconFromFile];
        if (FileSize(from) > 0) [fm copyItemAtPath:from toPath:[dest stringByAppendingPathComponent:@kMSBDWebAppIconFromFile] error:nil];
    }
    NSString *fw = [dest stringByAppendingPathComponent:@"Frameworks"];
    RemoveTree(fw);
    if (symlink(engineLogical.fileSystemRepresentation, fw.fileSystemRepresentation) != 0) WA_FAIL(@"the web app can't be linked to the engine");
    NSDictionary *ea = EntitlementsFor(@"ents-app.plist", appID), *eh = EntitlementsFor(@"ents-helper.plist", MSBDWebAppHelperID(appID)), *et = EntitlementsFor(@"ents-tsjit.plist", nil);
    if (!ea || !eh || !et) WA_FAIL(@"the web app files of MacStatusBar&Dock are damaged; reinstall it");
    NSString *w = nil;
    if (!Sign([dest stringByAppendingPathComponent:exe], ea, appID, &w) || !Sign([hx stringByAppendingPathComponent:hexe], eh, MSBDWebAppHelperID(appID), &w)
        || !Sign([dest stringByAppendingPathComponent:@"ts_ptrace_jit"], et, @"ts_ptrace_jit", &w)) WA_FAIL(w);
    ChownTree(dest);
    chmod(dest.fileSystemRepresentation, 0755);
    for (NSString *x in @[[dest stringByAppendingPathComponent:exe], [hx stringByAppendingPathComponent:hexe], [dest stringByAppendingPathComponent:@"ts_ptrace_jit"]]) chmod(x.fileSystemRepresentation, 0755);
    return YES;
#undef WA_FAIL
}

// ---- what a web app leaves outside its bundle (R10) ----------------------------------------------------------------------------------------------
// Containers whose metadata names exactly `ident` (data containers and plugin containers), each a real folder named by a UUID. The tool needs
// com.apple.private.security.storage.AppDataContainers for these folders when sshtoggled starts it (platform-application tightens the sandbox
// there: without it the folder reads as empty and both containers stayed; device row 273, iPadOS 16.7.7, 15 Dec). A folder it can't read is logged.
// 314 (review 311 S4): the folder and each metadata file are read beneath /var/mobile without following a link (a metadata file is mobile's);
// the paths returned are the real ones as opened.
static NSArray<NSString *> *ContainersFor(NSString *ident, NSString *kind) {
    NSMutableArray *out = [NSMutableArray array];
    NSString *rel = [@"Containers/Data/" stringByAppendingString:kind], *base = RealDirBeneath(R(kWAMobile), rel);
    NSError *err = nil;
    NSArray *all = base ? [[NSFileManager defaultManager] contentsOfDirectoryAtPath:base error:&err] : nil;
    if (!all && Exists(R([kWAMobile stringByAppendingPathComponent:rel]))) WLog(@"containers: %@ can't be read (%@)", rel, base ? err.localizedDescription ?: @"?" : @"not a folder of its own");
    int unread = 0;
    for (NSString *u in all ?: @[]) {
        if (u.length != 36 || [u componentsSeparatedByString:@"-"].count != 5) continue;
        NSString *dir = [base stringByAppendingPathComponent:u];
        if (!IsRealDir(dir)) continue;
        NSDictionary *m = PlistFrom(ReadSmallBeneath(base, u, @".com.apple.mobile_container_manager.metadata.plist", 1 << 20));
        if (![m isKindOfClass:[NSDictionary class]]) { unread++; continue; }
        if ([m[@"MCMMetadataIdentifier"] isEqual:ident]) [out addObject:dir];
    }
    if (unread) WLog(@"containers: %d of %lu in %@ can't be read", unread, (unsigned long)all.count, base);
    return out;
}
// The landscape icon cache of ours (macsettings/IconLayout.x, mobile's file): the key of the app taken out (SpringBoard leaves out keys of
// retired web apps when it writes the file again).
// 314 (review 311 S4): mobile's Caches folder opened without following a link; the file read the same way, written back as a new file that is
// given mobile's owner and mode before it is renamed into place (never an lchown on the path afterwards).
static void DropIconCacheKey(NSString *appID) {
    NSString *name = @"com.besiktasliseba.macsettings.landscapeicons.plist";
    int dfd = OpenDirBeneath(R(kWAMobile), @"Library/Caches");
    struct stat st;
    NSDictionary *was = PlistFrom(ReadSmallAt(dfd, name, 16 << 20, &st));
    if (![was isKindOfClass:[NSDictionary class]] || !was[appID]) { if (dfd >= 0) close(dfd); return; }
    NSMutableDictionary *d = [was mutableCopy];
    [d removeObjectForKey:appID];
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:d format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (data && WriteAtOwned(dfd, name, data, st.st_mode & 0777, st.st_uid, st.st_gid)) WLog(@"%@: its landscape icon place forgotten", appID);
    close(dfd);
}
// The desktop's folder of our Finder ("Desktop" in On My iPad: the Files app's own storage, the AppGroup container whose metadata names
// group.com.apple.FileProvider.LocalStorage), or nil when there is none (never made: nothing to remove).
static NSString *DesktopFolder(void) {
    NSString *root = RealDirBeneath(R(kWAMobile), @"Containers/Shared/AppGroup");   // (314 S4: no link followed, metadata read as ContainersFor does)
    for (NSString *u in root ? [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil] ?: @[] : @[]) {
        NSString *dir = [root stringByAppendingPathComponent:u];
        if (!IsRealDir(dir)) continue;
        NSDictionary *meta = PlistFrom(ReadSmallBeneath(root, u, @".com.apple.mobile_container_manager.metadata.plist", 1 << 20));
        if (![meta isKindOfClass:[NSDictionary class]] || ![meta[@"MCMMetadataIdentifier"] isEqual:@"group.com.apple.FileProvider.LocalStorage"]) continue;
        return RealDirBeneath(root, [u stringByAppendingPathComponent:@"File Provider Storage/Desktop"]);
    }
    return nil;
}
// 1.9.0 WA5: the web app's icons on the desktop -- the aliases Finder makes (common/WebAppRecord.h): symbolic links in the desktop's folder whose
// target is exactly the app's one place. Only those are removed (lstat + readlink: nothing is followed, no other file is touched).
static int DeleteDesktopAliases(NSString *appID) {
    NSString *d = DesktopFolder();
    int n = 0;
    for (NSString *f in d ? [[NSFileManager defaultManager] contentsOfDirectoryAtPath:d error:nil] ?: @[] : @[]) {
        if (![f hasSuffix:@".app"]) continue;
        NSString *p = [d stringByAppendingPathComponent:f];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) != 0 || !S_ISLNK(st.st_mode)) continue;
        char buf[PATH_MAX]; ssize_t k = readlink(p.fileSystemRepresentation, buf, sizeof buf - 1);
        if (k <= 0) continue;
        buf[k] = 0;
        if (MSBDWebAppAliasTargets(@(buf), appID) && unlink(p.fileSystemRepresentation) == 0) n++;
    }
    return n;
}
// Everything a web app has outside its bundle, deleted. Returns a short list of what went (for the log).
static NSString *DeleteLeftovers(NSString *appID) {
    NSMutableArray *gone = [NSMutableArray array];
    NSString *hid = MSBDWebAppHelperID(appID), *exe = ExecName(appID);
    for (NSString *c in ContainersFor(appID, @"Application")) if (RemoveTree(c)) [gone addObject:@"data container"];
    for (NSString *c in ContainersFor(hid, @"PluginKitPlugin")) if (RemoveTree(c)) [gone addObject:@"plugin container"];
    for (NSString *c in ContainersFor(appID, @"PluginKitPlugin")) if (RemoveTree(c)) [gone addObject:@"plugin container"];
    // (314 S4: each folder of mobile's reached without following a link -- the real path as opened --, so nothing is deleted through one)
    for (NSArray *pd in @[@[@"/var/jb/var/mobile", @"Library/Preferences"], @[kWAMobile, @"Library/Preferences"]]) for (NSString *i in @[appID, hid]) {
        int dfd = OpenDirBeneath(R(pd[0]), pd[1]);
        if (dfd >= 0 && unlinkat(dfd, [i stringByAppendingString:@".plist"].fileSystemRepresentation, 0) == 0) [gone addObject:@"preferences"];
        if (dfd >= 0) close(dfd);
    }
    for (NSString *snap in @[@"Library/SplashBoard/Snapshots", @"Library/Caches/Snapshots"]) {
        NSString *real = RealDirBeneath(R(kWAMobile), snap), *p = real ? [real stringByAppendingPathComponent:appID] : nil;
        if (p && IsRealDir(p) && RemoveTree(p)) [gone addObject:@"snapshots"];
    }
    for (NSString *dir in @[@"Library/Logs/CrashReporter", @"Library/Logs/CrashReporter/Retired"]) {
        int dfd = OpenDirBeneath(R(kWAMobile), dir);
        NSString *real = RealDirBeneath(R(kWAMobile), dir);
        for (NSString *f in dfd >= 0 && real ? [[NSFileManager defaultManager] contentsOfDirectoryAtPath:real error:nil] ?: @[] : @[]) {
            if (([f hasPrefix:[exe stringByAppendingString:@"-"]] || [f hasPrefix:[exe stringByAppendingString:@" Helper-"]]) && ([f hasSuffix:@".ips"] || [f hasSuffix:@".ips.synced"]))
                if (unlinkat(dfd, f.fileSystemRepresentation, 0) == 0) [gone addObject:@"crash report"];
        }
        if (dfd >= 0) close(dfd);
    }
    if (DeleteDesktopAliases(appID)) [gone addObject:@"desktop icon"];
    DropIconCacheKey(appID);
    return gone.count ? [[NSOrderedSet orderedSetWithArray:gone].array componentsJoinedByString:@", "] : @"nothing";
}
// The bundle deleted: its Frameworks link first (nothing is ever deleted through it), then the folder.
static BOOL DeleteBundle(NSString *physical) {
    NSString *fw = [physical stringByAppendingPathComponent:@"Frameworks"];
    struct stat st;
    if (lstat(fw.fileSystemRepresentation, &st) == 0 && S_ISLNK(st.st_mode)) unlink(fw.fileSystemRepresentation);
    return RemoveTree(physical);
}

// ---- FrontBoard's values of a deleted web app (273-F5) ----------------------------------------------------------------------------------------
// iPadOS keeps, for EVERY uninstalled app, what FrontBoard stored for it (its last window size, its scenes) in FrontBoard's application data
// store, marked "__UninstallDate", and clears it only later, once expired (FrontBoard's clearExpiredUninstalledApplicationsFromStoreIfNecessary):
// a soft delete, so a reinstall gets its state back. Our delete is seen as an uninstall (device rows 273b, 16.7.7: an app deleted while closed
// gets the mark; one deleted while running keeps its last window size and scenes WITHOUT the mark, so nothing would ever clear them). A web
// app's id is never given again, so these values are of no use: at the end of a run that deleted web apps, FrontBoard's own store is asked
// through its client (FBSApplicationDataStoreRepositoryClient; never its database file) to remove every value of each id, whether marked or not
// (measured: done at once). SpringBoard writes a window's last values as its scene ends, so the store is read again 1.5 s later and anything
// that came back is removed once more. FrontBoard keeps only the bare id in its index of names. Bounded (12 s); not at boot (reconcile-start:
// SpringBoard may not be up). The Mac test logs the ids it would forget.
static NSMutableArray<NSString *> *gForget;
static void FrontBoardForget(NSArray<NSString *> *ids) {
    if (!ids.count) return;
#if MSBDWA_MACTEST
    NSString *p = R(@"/.frontboard.log");
    NSString *t = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] ?: @"";
    [[t stringByAppendingFormat:@"forget %@\n", [ids componentsJoinedByString:@" "]] writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
#else
    NSArray *list = [ids copy];
    NSMutableString *result = [NSMutableString string];
    dispatch_semaphore_t finished = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ @autoreleasepool {
        Class C = dlopen("/System/Library/PrivateFrameworks/FrontBoardServices.framework/FrontBoardServices", RTLD_LAZY) ? objc_getClass("FBSApplicationDataStoreRepositoryClient") : Nil;
        SEL sGet = sel_registerName("objectForKey:forApplication:"), sRm = sel_registerName("removeAllObjectsForApplication:withCompletion:");
        SEL sSync = sel_registerName("synchronizeWithCompletion:"), sInv = sel_registerName("invalidate");
        if (!C || ![C instancesRespondToSelector:sGet] || ![C instancesRespondToSelector:sRm] || ![C instancesRespondToSelector:sSync]) {
            [result appendString:@"its store's client is not on this iPadOS: left to iPadOS"]; dispatch_semaphore_signal(finished); return;
        }
        id client = [[C alloc] init];
        id (*get)(id, SEL, id, id) = (id (*)(id, SEL, id, id))objc_msgSend;
        NSArray *keys = @[@"SBApplicationLastWindowSizeKey", @"_SBScenes", @"__UninstallDate"];
        BOOL (^remove)(NSArray *) = ^BOOL(NSArray *which) {   // each id's values removed, then the store written; NO if it did not answer
            BOOL answered = YES;
            for (NSString *x in which) {
                dispatch_semaphore_t one = dispatch_semaphore_create(0);
                ((void (*)(id, SEL, id, id))objc_msgSend)(client, sRm, x, ^(id err) { dispatch_semaphore_signal(one); });
                if (dispatch_semaphore_wait(one, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC)) != 0) answered = NO;
            }
            dispatch_semaphore_t synced = dispatch_semaphore_create(0);
            ((void (*)(id, SEL, id))objc_msgSend)(client, sSync, ^(id err) { dispatch_semaphore_signal(synced); });
            return dispatch_semaphore_wait(synced, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC)) == 0 && answered;
        };
        NSArray *(^withValues)(void) = ^NSArray *{
            NSMutableArray *w = [NSMutableArray array];
            for (NSString *x in list) for (NSString *k in keys) if (get(client, sGet, k, x)) { [w addObject:x]; break; }
            return w;
        };
        usleep(500000);   // the ended app's scene torn down first
        BOOL answered = remove(list);
        usleep(1500000);
        NSArray *back = withValues();
        if (back.count) answered = remove(back) && answered;
        NSUInteger left = withValues().count;
        ((void (*)(id, SEL))objc_msgSend)(client, sInv);
        [result appendFormat:@"%lu deleted web apps' values removed from its store%@%@%@", (unsigned long)list.count,
                             back.count ? [NSString stringWithFormat:@" (%lu again after 1.5 s)", (unsigned long)back.count] : @"",
                             left ? [NSString stringWithFormat:@", %lu still with values", (unsigned long)left] : @"", answered ? @"" : @", it did not always answer"];
        dispatch_semaphore_signal(finished);
    }});
    if (dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, 12 * NSEC_PER_SEC)) == 0) WLog(@"frontboard: %@", result);
    else WLog(@"frontboard: no answer in 12 s (left to iPadOS)");
#endif
}

// ---- the verbs ---------------------------------------------------------------------------------------------------------------------------------
static NSString *AddOne(NSString *url, NSString *name, BOOL *came) {   // (came: the engine is here, whole)
    NSString *w = nil;
    if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";
    if (!MSBDWebAppNameValid(name)) return @"error: Type a name for the web app.";
    BOOL up = NO;
    NSString *start = MSBDWebAppStartURL(url, &up, &w);
    if (!start) return [@"error: " stringByAppendingString:w];
    NSArray *scope = MSBDWebAppScopeFor(start);
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    if ([rec[@"apps"] count] >= kMSBDWebAppRecordMaxApps) return @"error: There are as many web apps as this version allows.";
    // (asked for before the engine is fetched: 111 MB came first, and then the app could not be signed, 708)
    if (access(R(@kWALdid).fileSystemRepresentation, X_OK) != 0) return @"error: Web apps are signed with the package ldid. Install it in your package manager, then add the web app again.";
    NSString *source = nil;
    NSString *engine = EnsureEngine(YES, &source, &w);
    if (!engine) return [@"error: " stringByAppendingString:w ?: @"The web engine can't be set up."];
    *came = YES;
    NSString *appID = MSBDWebAppRecordNewID(rec);
    if (!appID) return @"error: A new web app id can't be made.";
    NSString *logicalPath = MSBDWebAppPathForID(appID), *physical = R(logicalPath);
    NSString *tmp = R([NSString stringWithFormat:@"%s/.%@.app.new", kMSBDWebAppsFolder, appID]);
    MkdirP(R(@kMSBDWebAppsFolder), 0755);
    Alive();
    if (!BuildBundle(tmp, appID, name, start, scope, nil, Logical(engine), nil, &w)) return [@"error: " stringByAppendingString:w];
    Alive();
    NSDictionary *entry = @{ @"id": appID, @"path": logicalPath, @"name": name, @"engine": @"gecko", @"engineSource": source, @"startURL": start, @"scope": scope,
                             @"created": @(floor([[NSDate date] timeIntervalSince1970])) };
    NSDictionary *rec2 = MSBDWebAppRecordAdding(rec, entry, &w);
    if (!rec2 || !RecordWrite(rec2, &w)) { RemoveTree(tmp); return [NSString stringWithFormat:@"error: The list of web apps can't be written (%@).", w]; }
    if (rename(tmp.fileSystemRepresentation, physical.fileSystemRepresentation) != 0) {
        RemoveTree(tmp);
        if (!RecordWrite(rec, NULL)) WLog(@"%@: not put in place, and the list still names it (the next look takes it out)", appID);   // (the list as it was: Settings showed a web app that is not there, 656)
        return @"error: The web app can't be put in place.";
    }
    int rc = UICache(@"-p", physical);
    if (rc != 0) { WLog(@"%@: uicache -p rc %d", appID, rc); return [NSString stringWithFormat:@"error: The web app was made but not added to the Home Screen (uicache %d). Open Settings > Web Apps again to retry.", rc]; }
    WLog(@"%@: added \"%@\" for %@%@ (engine %@)", appID, name, start, up ? @" (upgraded to https)" : @"", source);
    return [NSString stringWithFormat:@"ok %@", appID];
}
// The first web app failed after its engine had come: the engine goes again. It stayed, 294 MB, with no web app whose removal takes it along, 708.
static NSString *Add(NSString *url, NSString *name) {
    BOOL came = NO;   // (a fetch that broke off keeps its part: the next try goes on from there)
    NSString *said = AddOne(url, name, &came);
    NSDictionary *rec = came && [said hasPrefix:@"error"] ? RecordRead(NULL) : nil;
    if (rec && ![rec[@"apps"] count]) { WLog(@"the first web app was not made: its engine goes again"); RemoveEngine(); }
    return said;
}

static NSString *RemoveOne(NSDictionary *rec, NSString *appID, NSDictionary **recOut, BOOL alsoEngine) {
    NSString *w = nil;
    NSDictionary *e = MSBDWebAppEntryForID(rec, appID);
    if (!e) return @"error: That web app isn't on this iPad any more.";
    NSString *physical = R(e[@"path"]);
    // 291e (NF-4): a new icon waiting for the app's end (kMSBDWebAppIconPendingFile) is dropped before the app is ended here: SpringBoard's exit
    // callback then finds no mark and asks nothing (it asked a registration of an app being deleted, which this tool refused, in the candidate rows
    // F7). Put back if the app stays (the delete fails), so its next end still registers the new icon.
    NSString *pendingMark = [physical stringByAppendingPathComponent:@kMSBDWebAppIconPendingFile];
    BOOL hadPending = IsRealDir(physical) && Exists(pendingMark) && unlink(pendingMark.fileSystemRepresentation) == 0;
    // (316: each step's time in the log line, so a device row shows where a slow delete's time went)
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    int ended = Exists(physical) ? EndProcessesIn(physical) : 0;
    CFAbsoluteTime t1 = CFAbsoluteTimeGetCurrent();
    if (IsRealDir(physical)) { int rc = UICache(@"-u", physical); if (rc != 0) WLog(@"%@: uicache -u rc %d (deleted anyway)", appID, rc); }
    CFAbsoluteTime t2 = CFAbsoluteTimeGetCurrent();
    if (Exists(physical) && !DeleteBundle(physical)) {
        if (hadPending && IsRealDir(physical) && !WriteFileAtomic(pendingMark, [@"1\n" dataUsingEncoding:NSUTF8StringEncoding], 0644)) WLog(@"%@: its pending mark can't be put back", appID);
        return @"error: The web app can't be deleted.";
    }
    CFAbsoluteTime t3 = CFAbsoluteTimeGetCurrent();
    if (gPin.slowLeftovers > 0) usleep((useconds_t)(gPin.slowLeftovers * 1e6));   // (debug / Mac test file only: a slow delete)
    NSString *left = DeleteLeftovers(appID);
    CFAbsoluteTime t4 = CFAbsoluteTimeGetCurrent();
    [gForget addObject:appID];
    NSDictionary *rec2 = MSBDWebAppRecordRemoving(rec, appID, &w);
    if (!rec2 || !RecordWrite(rec2, &w)) return [NSString stringWithFormat:@"error: The list of web apps can't be written (%@).", w];
    QuitSetDropWebApps(rec2);
    WLog(@"%@: deleted (%d processes ended in %.1f s; uicache %.1f s, bundle %.1f s, leftovers %.1f s; also %@)", appID, ended, t1 - t0, t2 - t1, t3 - t2, t4 - t3, left);
    if (recOut) *recOut = rec2;
    if (alsoEngine && ![rec2[@"apps"] count]) RemoveEngine();
    return @"ok";
}
static NSString *Remove(NSString *appID) {
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    return RemoveOne(rec, appID, NULL, YES);
}

// The record against the iPad: an entry whose bundle is gone is retired (its leftovers deleted); a bundle whose Frameworks link does not name the
// engine in use is linked again; leftovers of a run that stopped half way (.new / .old folders, staging folders) go; no web app: no engine.
// 334 (323-F3): `getEngine` (reconcile-start, the root helper's start): with web apps and the pinned engine not ready, the engine is got now
// (EnsureEngine(YES): a Reynard of exactly the pinned version copied first, else the https download checked against the pin's size and sha256)
// -- the install's refresh has just rebuilt every web app for a new pin's engine (1.9.0 -> 1.9.0.1), and without it no web app opened until
// someone tapped Download Again in Settings. The earlier pin's engine stays until the new one is ready, or until its room is needed for it (RoomFor);
// the apps' data is not touched. Settings' own look (reconcile) still never downloads.
// 514b (544 E2): a web app that is still another template's (the update could not rebuild it) is an app layer for the engine it was made with: it is
// never linked to this pin's (it would end at its first page, at every start, without a word). `registerApps` (Settings' look, Download Again, and
// SpringBoard's ask when such an app is tapped): it is rebuilt now; what still can't be is the answer.
static NSString *RebuildOld(NSDictionary *rec, NSString *target, int *done);
static BOOL IsThisTemplate(NSDictionary *e, NSString *stamp);
static NSString *Reconcile(BOOL registerApps, BOOL getEngine) {
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    NSFileManager *fm = [NSFileManager defaultManager];
    // (an app whose place is empty but whose .app.old is there -- a refresh of an older build stopped between its two renames -- is put back
    // first, never retired with its data; review 282 W7)
    for (NSDictionary *e in rec[@"apps"]) {
        NSString *physical = R(e[@"path"]), *old = R([NSString stringWithFormat:@"%s/.%@.app.old", kMSBDWebAppsFolder, e[@"id"]]);
        if (!Exists(physical) && IsRealDir(old) && rename(old.fileSystemRepresentation, physical.fileSystemRepresentation) == 0) WLog(@"reconcile: %@ put back from its .app.old", e[@"id"]);
    }
    for (NSString *f in [fm contentsOfDirectoryAtPath:R(@kMSBDWebAppsFolder) error:nil] ?: @[]) {
        if ([f hasPrefix:@"." kMSBDWebAppIDPrefix] && ([f hasSuffix:@".app.new"] || [f hasSuffix:@".app.old"])) { DeleteBundle([R(@kMSBDWebAppsFolder) stringByAppendingPathComponent:f]); WLog(@"reconcile: removed a half-made %@", f); }
    }
    RemoveTree(StagingDir()); RemoveTree([ReuseDir() stringByAppendingString:@".staging"]);
    int retired = 0, relinked = 0;
    for (NSDictionary *e in [rec[@"apps"] copy]) {
        NSString *physical = R(e[@"path"]);
        if (!MSBDWebAppBundleIsReal(RC(kMSBDWebAppsFolder), e[@"id"], &w)) {
            NSDictionary *r2 = nil;
            if ([RemoveOne(rec, e[@"id"], &r2, NO) isEqualToString:@"ok"]) { rec = r2; retired++; WLog(@"reconcile: %@ was gone (%@): retired", e[@"id"], w); }
            continue;
        }
        if (registerApps && !Registered(e[@"id"])) { int rc = UICache(@"-p", physical); WLog(@"reconcile: %@ was not registered: uicache -p rc %d", e[@"id"], rc); }
    }
    if (![rec[@"apps"] count]) { if (Exists(R(@kMSBDWebEngineRoot))) RemoveEngine(); return [NSString stringWithFormat:@"ok 0 apps (retired %d)", retired]; }
    NSString *source = nil;
    if (getEngine && !OwnReady()) WLog(@"reconcile: %lu web apps and the pinned engine (%s) is not ready: getting it now", (unsigned long)[rec[@"apps"] count], kMSBDWebEngineTag);
    NSString *engine = EnsureEngine(getEngine, &source, &w);
    if (getEngine && !engine) WLog(@"reconcile: the engine could not be got now (%@): Download Again in Settings, or the next start", w);
    NSString *noEngine = w;
    NSString *target = engine ? Logical(engine) : @kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName;   // (no engine: where a Download Again puts it)
    NSString *stamp = TemplateStamp(), *old = registerApps && MSBD_WEBAPPS_SHIPPED ? RebuildOld(rec, target, NULL) : nil;
    NSMutableDictionary *r = [rec mutableCopy];
    NSMutableArray *apps = [NSMutableArray array];
    for (NSDictionary *e in rec[@"apps"]) {
        NSString *fw = [R(e[@"path"]) stringByAppendingPathComponent:@"Frameworks"];
        char buf[PATH_MAX]; ssize_t n = readlink(fw.fileSystemRepresentation, buf, sizeof buf - 1);
        NSString *now = n > 0 ? [[NSString alloc] initWithBytes:buf length:(NSUInteger)n encoding:NSUTF8StringEncoding] : nil;
        if (![now isEqualToString:target] && MSBD_WEBAPPS_SHIPPED && !IsThisTemplate(e, stamp)) WLog(@"reconcile: %@ is not rebuilt yet: not linked to %@ (stays at %@)", e[@"id"], target, now ?: @"nothing");
        else if (![now isEqualToString:target]) {
            NSString *tmpLink = [fw stringByAppendingString:@".new"];
            unlink(tmpLink.fileSystemRepresentation);
            if (symlink(target.fileSystemRepresentation, tmpLink.fileSystemRepresentation) == 0 && rename(tmpLink.fileSystemRepresentation, fw.fileSystemRepresentation) == 0) {
#if !MSBDWA_MACTEST
                lchown(fw.fileSystemRepresentation, 0, 0);
#endif
                relinked++; WLog(@"reconcile: %@ linked to %@ (was %@)", e[@"id"], target, now ?: @"nothing");
            }
        }
        NSMutableDictionary *m = [e mutableCopy];
        if (source) m[@"engineSource"] = source;
        [apps addObject:m];
    }
    r[@"apps"] = apps;
    if (![r isEqual:rec]) RecordWrite(r, &w);
    if (!engine) {
        // (the start keeps the real reason -- too little storage, no network -- and a look says the storage's too while it is short: 544 E1)
        long long need = MSBDWebEngineRoomFor(FileSize(PartialPath()), gPin.size, gPin.unpacked), room = FreeBytes();
        NSString *say = getEngine && noEngine.length ? noEngine : room >= 0 && room < need && !OtherTags(NO) ? RoomSentence(need, room, NO)
                                                                : @"The web engine is missing. Tap Download Again to get the web engine.";
        StateWrite(MSBDWebEngineFailed, @"", 0, 0, say);
        return [NSString stringWithFormat:@"error: The web engine is missing. Download it again in Settings > Web Apps. (%lu apps, relinked %d, retired %d)", (unsigned long)apps.count, relinked, retired];
    }
    if (old) return old;
    return [NSString stringWithFormat:@"ok %lu apps, engine %@, relinked %d, retired %d", (unsigned long)apps.count, source, relinked, retired];
}

static BOOL IsThisTemplate(NSDictionary *e, NSString *stamp) {
    return [[NSDictionary dictionaryWithContentsOfFile:[R(e[@"path"]) stringByAppendingPathComponent:@"Info.plist"]][@kMSBDWebAppOwnKey][@"template"] isEqual:stamp];
}
// Each web app whose template stamp differs from the package's is rebuilt from its template (id, name, address, icon and data kept), put in place
// of the old one, registered again. nil: none is left; else the answer that says which one is, and why (the first one's reason).
static NSString *RebuildOld(NSDictionary *rec, NSString *target, int *doneOut) {
    NSString *stamp = TemplateStamp(), *w = nil, *say = nil;
    int done = 0, failed = 0;
    for (NSDictionary *e in rec[@"apps"]) {
        if (IsThisTemplate(e, stamp)) continue;
        NSString *physical = R(e[@"path"]), *tmp = R([NSString stringWithFormat:@"%s/.%@.app.new", kMSBDWebAppsFolder, e[@"id"]]);
        BOOL ok = BuildBundle(tmp, e[@"id"], e[@"name"], e[@"startURL"], e[@"scope"], e, target, physical, &w);
        if (ok) {
            EndProcessesIn(physical);
            // (one atomic swap: the new bundle takes the app's place and `tmp` then holds the old one -- at no moment is the app's place empty, so a
            // stop here (power, a killed dpkg) never leaves reconcile a "gone" app to retire with its data; review 282 W7)
            if (renamex_np(tmp.fileSystemRepresentation, physical.fileSystemRepresentation, RENAME_SWAP) != 0) {
                WLog(@"refresh %@: the swap failed (%s)", e[@"id"], strerror(errno)); w = @"the web app can't be put in place"; ok = NO;
            }
            DeleteBundle(tmp);
        }
        if (ok) { UICache(@"-p", physical); done++; continue; }
        failed++; WLog(@"refresh %@: %@", e[@"id"], w);
        if (!say) say = [NSString stringWithFormat:@"%s. “%@”: %@. Its sign-ins are kept.", kMSBDWebAppNotUpdated, e[@"name"], w ?: @"?"];
    }
    if (done || failed || doneOut) WLog(@"refresh: %d rebuilt, %d failed (template %@)", done, failed, stamp);
    if (doneOut) *doneOut = done;
    return say;
}
// Package upgrade. (514b, 544 E2: a web app that could not be rebuilt makes the answer an error: the postinst then says so.)
static NSString *Refresh(void) {
    if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";   // (a held build has no template: its postinst runs uninstall-all)
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: the record can't be read (%@)", w];
    if (![rec[@"apps"] count]) return @"ok 0 apps";
    NSString *source = nil, *engine = EnsureEngine(NO, &source, &w);
    int done = 0;
    NSString *say = RebuildOld(rec, engine ? Logical(engine) : @kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName, &done);
    return say ?: [NSString stringWithFormat:@"ok %d rebuilt, 0 failed", done];
}

// WA4: one app's Keep Running (on | off) or Block Trackers (standard | strict | off). The record first, then the app's Info.plist (its SiteMode
// dictionary, which the app reads at its start) and its executable signed again, as BuildBundle signs it, on a copy put in place by a rename: a
// running app keeps its old files (never overwritten in place) and reads the new value at its next start. Any failure puts the record and the
// Info.plist back as they were. 570: Notifications and Badges (on | off) is the bundle's own (MSBDWebAppInfoNotifies): the record is not written.
static NSString *Set(NSString *appID, NSString *key, NSString *value) {
    if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";
    if (!MSBDWebAppSettingValid(key, value)) return @"error: That isn't a web app setting.";
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    NSDictionary *e = MSBDWebAppEntryForID(rec, appID);
    if (!e) return @"error: That web app isn't on this iPad any more.";
    BOOL own = [key isEqualToString:@kMSBDWebAppNotifyKey];
    NSDictionary *rec2 = own ? rec : MSBDWebAppRecordSetting(rec, appID, key, value, &w);
    if (!rec2) return [@"error: " stringByAppendingString:w ?: @"The setting can't be changed."];
    if (!MSBDWebAppBundleIsReal(RC(kMSBDWebAppsFolder), appID, &w)) return @"error: The web app isn't in its place. Open Settings > Web Apps again.";
    NSString *physical = R(e[@"path"]), *infoPath = [physical stringByAppendingPathComponent:@"Info.plist"];
    NSData *oldInfo = [NSData dataWithContentsOfFile:infoPath];
    id parsed = oldInfo ? [NSPropertyListSerialization propertyListWithData:oldInfo options:NSPropertyListMutableContainers format:NULL error:NULL] : nil;
    NSMutableDictionary *info = [parsed isKindOfClass:[NSDictionary class]] ? [parsed mutableCopy] : nil;
    NSString *exeName = ExecName(appID);
    if (!info || ![info[@"CFBundleExecutable"] isEqual:exeName] || ![info[@"CFBundleIdentifier"] isEqual:appID]) return @"error: The web app is damaged. Delete it and add it again.";
    NSDictionary *siteMode = MSBDWebAppSiteModeFor(MSBDWebAppEntryForID(rec2, appID));
    BOOL notifies = own ? [value isEqualToString:@"on"] : MSBDWebAppInfoNotifies(info);
    if ([rec2 isEqual:rec] && [info[@kMSBDWebAppSiteModeKey] isEqual:siteMode] && notifies == MSBDWebAppInfoNotifies(info)) return @"ok";
    if (!own && !RecordWrite(rec2, &w)) return [NSString stringWithFormat:@"error: The list of web apps can't be written (%@).", w];
    info[@kMSBDWebAppSiteModeKey] = siteMode;
    if (own) info[@kMSBDWebAppOwnKey] = MSBDWebAppOwnSetting(info[@kMSBDWebAppOwnKey], notifies);
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:info format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    NSString *exe = [physical stringByAppendingPathComponent:exeName], *tmp = [exe stringByAppendingString:@".new"];
    NSDictionary *ea = EntitlementsFor(@"ents-app.plist", appID);
    unlink(tmp.fileSystemRepresentation);
    BOOL ok = d && ea && WriteFileAtomic(infoPath, d, 0644);
    if (ok) ok = [[NSFileManager defaultManager] copyItemAtPath:exe toPath:tmp error:nil];
    if (ok) ok = Sign(tmp, ea, appID, &w);
    if (ok) {
#if !MSBDWA_MACTEST
        lchown(tmp.fileSystemRepresentation, 0, 0);
#endif
        ok = chmod(tmp.fileSystemRepresentation, 0755) == 0 && rename(tmp.fileSystemRepresentation, exe.fileSystemRepresentation) == 0;
    }
    if (!ok) {
        unlink(tmp.fileSystemRepresentation);
        if (oldInfo) WriteFileAtomic(infoPath, oldInfo, 0644);
        NSString *w2 = nil;
        if (!own) RecordWrite(rec, &w2);
        WLog(@"%@: %@ %@ failed (%@)", appID, key, value, w ?: @"the app's files can't be written");
        return [NSString stringWithFormat:@"error: The setting can't be changed (%@).", w ?: @"the web app's files can't be written"];
    }
    WLog(@"%@: %@ set to %@ (from the app's next start)", appID, key, value);
    return @"ok";
}

// 307: one app's name. The record first, then the bundle: the app's Info.plist (CFBundleName and CFBundleDisplayName -- the Home Screen, App
// Library, Dock, menu bar, App menu, Force Quit, Switcher and Spotlight all show LaunchServices' name of the app) and its helper's ("<name>
// Helper", as BuildBundle writes it), both executables signed again on copies (as Set: the Info.plist is part of what an executable is signed
// with), each put in place by a swap, so a running app keeps its old files and any failure can put every file back. Then the app is registered
// again (uicache -p) -- but, as WA6's icon (291d, F-A: registering a running app again ends it on iPadOS 15 and 16), only when none of its
// processes runs; else the bundle gets the pending mark (kMSBDWebAppIconPendingFile), the answer is "ok later", and SpringBoard asks
// "icon <id> pending" once the app has ended: the new name shows then (its old executables kept in the bundle until then: KeepOldExecutable).
// Its id, place, data (sign-ins, site data), icon, settings and Dock place stay. Any failure puts the record, both Info.plists and both
// executables back as they were.
static NSMutableDictionary *MutablePlist(NSData *d) {
    id p = d ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListMutableContainers format:NULL error:NULL] : nil;
    return [p isKindOfClass:[NSDictionary class]] ? [p mutableCopy] : nil;
}
// 307: a running app's old executables, swapped out by a rename. A process whose executable file was deleted has no path any more
// (proc_pidpath ENOENT; a Mac check, 17 Dec), so AppRunsFrom would no longer see it -- and a later icon change or "pending" would register
// the app while it runs (F-A). So they stay in the bundle as <exe>.old-N (never over another kept one) until the app has ended; its
// registration (Rename's, "pending"'s, the icon's) deletes them first.
static void KeepOldExecutable(NSString *from, NSString *exe, NSString *appID) {
    for (int i = 1; i <= 64; i++) {
        NSString *to = [exe stringByAppendingFormat:@".old-%d", i];
        if (renamex_np(from.fileSystemRepresentation, to.fileSystemRepresentation, RENAME_EXCL) == 0) return;
        if (errno != EEXIST) break;
    }
    WLog(@"%@: rename: an old executable can't be kept (%s): its process may go unseen until it ends", appID, strerror(errno));
    unlink(from.fileSystemRepresentation);
}
static int DropKeptExecutables(NSString *physical, NSString *appID) {
    NSString *exeName = ExecName(appID), *hx = [physical stringByAppendingPathComponent:@"PlugIns/Reynard Helper.appex"];
    NSArray<NSArray<NSString *> *> *places = @[ @[ physical, exeName ], @[ hx, [exeName stringByAppendingString:@" Helper"] ] ];
    int n = 0;
    for (NSArray<NSString *> *pl in places) {
        NSString *prefix = [pl[1] stringByAppendingString:@".old-"];
        for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:pl[0] error:nil] ?: @[])
            if ([f hasPrefix:prefix] && unlink([pl[0] stringByAppendingPathComponent:f].fileSystemRepresentation) == 0) n++;
    }
    if (n) WLog(@"%@: %d old executables kept for its run deleted", appID, n);
    return n;
}
static NSString *Rename(NSString *appID, NSString *name) {
    if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";
    NSString *problem = MSBDWebAppNameProblem(name);
    if (problem) return [@"error: " stringByAppendingString:problem];
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    NSDictionary *e = MSBDWebAppEntryForID(rec, appID);
    if (!e) return @"error: That web app isn't on this iPad any more.";
    NSDictionary *rec2 = MSBDWebAppRecordRenaming(rec, appID, name, &w);
    if (!rec2) return [@"error: " stringByAppendingString:w ?: @"The name can't be changed."];
    if (!MSBDWebAppBundleIsReal(RC(kMSBDWebAppsFolder), appID, &w)) return @"error: The web app isn't in its place. Open Settings > Web Apps again.";
    NSString *physical = R(e[@"path"]), *hx = [physical stringByAppendingPathComponent:@"PlugIns/Reynard Helper.appex"];
    NSString *exeName = ExecName(appID), *hexeName = [exeName stringByAppendingString:@" Helper"], *helperID = MSBDWebAppHelperID(appID);
    NSString *infoPath = [physical stringByAppendingPathComponent:@"Info.plist"], *hinfoPath = [hx stringByAppendingPathComponent:@"Info.plist"];
    NSData *oldInfo = [NSData dataWithContentsOfFile:infoPath], *oldHInfo = [NSData dataWithContentsOfFile:hinfoPath];
    NSMutableDictionary *info = MutablePlist(oldInfo), *hinfo = MutablePlist(oldHInfo);
    if (!info || !hinfo || ![info[@"CFBundleExecutable"] isEqual:exeName] || ![info[@"CFBundleIdentifier"] isEqual:appID]
        || ![hinfo[@"CFBundleExecutable"] isEqual:hexeName] || ![hinfo[@"CFBundleIdentifier"] isEqual:helperID]) return @"error: The web app is damaged. Delete it and add it again.";
    NSString *hname = [name stringByAppendingString:@" Helper"];
    if ([rec2 isEqual:rec] && [info[@"CFBundleName"] isEqual:name] && [info[@"CFBundleDisplayName"] isEqual:name]
        && [hinfo[@"CFBundleName"] isEqual:hname] && [hinfo[@"CFBundleDisplayName"] isEqual:hname]) return @"ok unchanged";
    if (!RecordWrite(rec2, &w)) return [NSString stringWithFormat:@"error: The list of web apps can't be written (%@).", w];
    info[@"CFBundleName"] = name; info[@"CFBundleDisplayName"] = name;
    hinfo[@"CFBundleName"] = hname; hinfo[@"CFBundleDisplayName"] = hname;
    NSData *d1 = [NSPropertyListSerialization dataWithPropertyList:info format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    NSData *d2 = [NSPropertyListSerialization dataWithPropertyList:hinfo format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    NSString *exe = [physical stringByAppendingPathComponent:exeName], *hexe = [hx stringByAppendingPathComponent:hexeName];
    NSString *tmp = [exe stringByAppendingString:@".new"], *htmp = [hexe stringByAppendingString:@".new"];
    NSDictionary *ea = EntitlementsFor(@"ents-app.plist", appID), *eh = EntitlementsFor(@"ents-helper.plist", helperID);
    NSFileManager *fm = [NSFileManager defaultManager];
    unlink(tmp.fileSystemRepresentation); unlink(htmp.fileSystemRepresentation);
    BOOL ok = d1 && d2 && ea && eh, swapped = NO;
    if (!ok) w = @"the web app files of MacStatusBar&Dock are damaged; reinstall it";
    if (ok) ok = WriteFileAtomic(infoPath, d1, 0644) && WriteFileAtomic(hinfoPath, d2, 0644);
    if (ok) ok = [fm copyItemAtPath:exe toPath:tmp error:nil] && [fm copyItemAtPath:hexe toPath:htmp error:nil];
    if (ok) ok = Sign(tmp, ea, appID, &w) && Sign(htmp, eh, helperID, &w);
    if (ok) {
#if !MSBDWA_MACTEST
        lchown(tmp.fileSystemRepresentation, 0, 0); lchown(htmp.fileSystemRepresentation, 0, 0);
#endif
        ok = chmod(tmp.fileSystemRepresentation, 0755) == 0 && chmod(htmp.fileSystemRepresentation, 0755) == 0;
    }
    // (each swap leaves the old executable under the .new name: the app's own first, the helper's second; a failed second swaps the first back)
    if (ok) ok = swapped = renamex_np(tmp.fileSystemRepresentation, exe.fileSystemRepresentation, RENAME_SWAP) == 0;
    if (ok && TestFile()[@"renameHelperSwapFails"]) { errno = EIO; ok = NO; }   // (the Mac test's failure of the second swap)
    else if (ok) ok = renamex_np(htmp.fileSystemRepresentation, hexe.fileSystemRepresentation, RENAME_SWAP) == 0;
    if (!ok) {
        if (swapped && renamex_np(tmp.fileSystemRepresentation, exe.fileSystemRepresentation, RENAME_SWAP) != 0) WLog(@"%@: rename: the old executable can't be put back (%s)", appID, strerror(errno));
        unlink(tmp.fileSystemRepresentation); unlink(htmp.fileSystemRepresentation);
        if (oldInfo) WriteFileAtomic(infoPath, oldInfo, 0644);
        if (oldHInfo) WriteFileAtomic(hinfoPath, oldHInfo, 0644);
        NSString *w2 = nil;
        RecordWrite(rec, &w2);   // (the record as it was)
        WLog(@"%@: rename failed (%@): put back as it was", appID, w ?: @"the app's files can't be written");
        return [NSString stringWithFormat:@"error: The name can't be changed (%@).", w ?: @"the web app's files can't be written"];
    }
    NSString *pending = [physical stringByAppendingPathComponent:@kMSBDWebAppIconPendingFile];
    // (looked at while the old executables are still in the bundle, under the .new names: a process of the app keeps its path there)
    if (AppRunsFrom(physical, 0)) {   // (291d: never registered while it runs)
        KeepOldExecutable(tmp, exe, appID); KeepOldExecutable(htmp, hexe, appID);
        if (!WriteFileAtomic(pending, [@"1\n" dataUsingEncoding:NSUTF8StringEncoding], 0644)) WLog(@"%@: rename: its pending mark can't be written", appID);
        WLog(@"%@: renamed; the app is running: registered once it has ended", appID);
        return @"ok later (the web app is running)";
    }
    unlink(tmp.fileSystemRepresentation); unlink(htmp.fileSystemRepresentation);   // (the old executables)
    DropKeptExecutables(physical, appID);
    int rc = UICache(@"-p", physical);
    if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }
    WLog(@"%@: renamed, uicache rc %d", appID, rc);
    return rc == 0 ? @"ok" : @"error: The new name is saved but the Home Screen didn't take it yet. It shows after the next respring.";
}

// Package removal: every web app as Remove does, the engine, the record and the folders of Web Apps.
static NSString *UninstallAll(void) {
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    int n = 0;
    if (rec) {
        for (NSDictionary *e in [rec[@"apps"] copy]) { NSDictionary *r2 = nil; if ([RemoveOne(rec, e[@"id"], &r2, NO) isEqualToString:@"ok"]) { rec = r2; n++; } }
    } else {
        // (an unreadable record: every bundle of a web app id in the folder still goes -- only ids of our exact form, never anything else)
        for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:R(@kMSBDWebAppsFolder) error:nil] ?: @[]) {
            NSString *idPart = [f hasSuffix:@".app"] ? [f substringToIndex:f.length - 4] : nil;
            if (!MSBDWebAppIsID(idPart)) continue;
            NSString *p = [R(@kMSBDWebAppsFolder) stringByAppendingPathComponent:f];
            EndProcessesIn(p); UICache(@"-u", p); DeleteBundle(p); DeleteLeftovers(idPart); [gForget addObject:idPart]; n++;
        }
    }
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:R(@kMSBDWebAppsFolder) error:nil] ?: @[])
        if ([f hasPrefix:@"." kMSBDWebAppIDPrefix]) DeleteBundle([R(@kMSBDWebAppsFolder) stringByAppendingPathComponent:f]);
    RemoveEngine();
    unlink(RC(kMSBDWebAppRecordFile));
    QuitSetDropWebApps(nil);   // (375: every web app id off the quit set, also those of an unreadable record)
    unlink(RC(kMSBDWebAppAnswerFile));
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:R(@kMSBDWebAppAnswerDir) error:nil] ?: @[])   // (314: each request's answer)
        if ([n hasPrefix:@kMSBDWebAppAnswerPrefix] || [n hasPrefix:@"." kMSBDWebAppAnswerPrefix]) unlink([R(@kMSBDWebAppAnswerDir) stringByAppendingPathComponent:n].fileSystemRepresentation);
    { NSString *inboxParent = RealDirBeneath(R(kWAMobile), [[@kMSBDWebAppIconInbox stringByDeletingLastPathComponent] substringFromIndex:strlen("/var/mobile/")]);   // (314 S4: no link followed)
      if (inboxParent) RemoveTree([inboxParent stringByAppendingPathComponent:[@kMSBDWebAppIconInbox lastPathComponent]]); }
    unlink(RC(kWATestFile));
    WLog(@"uninstall: %d web apps deleted, the engine and the record gone", n);
    return [NSString stringWithFormat:@"ok %d web apps deleted", n];
}

static NSString *List(void) {
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: %@", w];
    NSMutableString *s = [NSMutableString string];
    for (NSDictionary *e in rec[@"apps"]) [s appendFormat:@"%@\t%@\t%@\t%@\n", e[@"id"], e[@"engineSource"] ?: @"-", e[@"startURL"], e[@"name"]];
    [s appendFormat:@"ok %lu apps, %lu retired", (unsigned long)[rec[@"apps"] count], (unsigned long)[rec[@"retired"] count]];
    return s;
}
static NSString *EngineVerb(NSString *what) {
    NSString *w = nil, *source = nil;
    if ([what isEqualToString:@"status"]) {
        NSDictionary *s = StateRead();
        NSString *ver = nil, *rb = ReynardBundle(&ver);
        return [NSString stringWithFormat:@"ok %@ source=%@ own=%d overlay=%d reynard=%@ (%@) part=%lld free=%lld", s[@"phase"] ?: @"absent", s[@"source"] ?: @"", OwnReady(),
                IsRealDir(ReuseDir()), rb ?: @"none", ver ?: @"-", MAX(FileSize(PartialPath()), 0LL), FreeBytes()];
    }
    if ([what isEqualToString:@"remove"]) {
        NSDictionary *rec = RecordRead(&w);
        if (rec && [rec[@"apps"] count]) return @"error: The web engine is in use by web apps.";
        RemoveEngine(); return @"ok";
    }
    if ([what isEqualToString:@"get"]) {
        if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";
        NSString *e = EnsureEngine(YES, &source, &w);
        if (!e) return [@"error: " stringByAppendingString:w ?: @"The web engine can't be set up."];
        NSString *r = Reconcile(YES, NO);
        return [r hasPrefix:@"ok"] ? [NSString stringWithFormat:@"ok %@", source] : r;
    }
    return @"error: that isn't an engine verb";
}
static NSString *Probe(void) {
    NSString *ver = nil, *rb = ReynardBundle(&ver);
    return [NSString stringWithFormat:@"ok shipped=%d os=%ld ldid=%d uicache=%d share=%d template=%@ reynard=%@ (%@) free=%lld engine=%@",
            MSBD_WEBAPPS_SHIPPED, (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion, access(RC(kWALdid), X_OK) == 0, access(RC(kWAUICache), X_OK) == 0,
            IsRealDir(R(@kMSBDWebAppsShare)), TemplateStamp(), rb ?: @"none", ver ?: @"-", FreeBytes(), EngineVerb(@"status")];
}

// WA6 (291b): one app's icon -- `png` a picture the user chose (the icon inbox: <rid>.png, -152.png, -120.png, Settings' Change Icon...), or
// "site" / "site-auto": the site's own icon, which the web app fetched and drew itself (its engine's start-up script, webapps/cookies: the app's
// own network and process) into its data container's Library/Caches. Root never decodes a picture: each file is checked by its PNG header (a
// square of its size, at most 1 MB; WebAppRecord.h MSBDWebAppPNGSquareSide), a regular file, then its bytes are copied into the bundle as new
// files and the app is registered again (uicache -p): SpringBoard shows the new icon, no respring. "site-auto" (SpringBoard's own ask after
// the app was used) never replaces a picture the user chose and does nothing when the bundle already has those pictures.
// 291d (F-A): a RUNNING app is never registered again. uicache -p is one LaunchServices registerApplicationDictionary: (the same call on every
// iPadOS), and on iPadOS 15 and 16 FrontBoard then force-quits the running app (0xFBFBFBFB, 0.3-0.9 s later: the user's page was lost the
// first time the web app left the front; 18.5 kept it running). The same rule on every version: while any process of the app runs, the
// pictures go into the bundle with kMSBDWebAppIconPendingFile, the answer is "ok later", and SpringBoard asks "pending" once the app has
// ended (its exit, MSBDWebAppSiteIconNoteEnded): only then is the app registered and the new icon shown.
static NSString *Icon(NSString *appID, NSString *src) {
    if (!MSBD_WEBAPPS_SHIPPED) return @"error: Web Apps isn't part of this version.";
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    if (!rec) return [NSString stringWithFormat:@"error: The list of web apps can't be read (%@).", w];
    NSDictionary *e = MSBDWebAppEntryForID(rec, appID);
    if (!e) return @"error: That web app isn't on this iPad any more.";
    if (!MSBDWebAppBundleIsReal(RC(kMSBDWebAppsFolder), appID, &w)) return @"error: The web app isn't in its place. Open Settings > Web Apps again.";
    NSString *physical = R(e[@"path"]);
    NSString *pending = [physical stringByAppendingPathComponent:@kMSBDWebAppIconPendingFile];
    if ([src isEqualToString:@"pending"]) {
        if (!Exists(pending)) return @"ok unchanged";
        if (AppRunsFrom(physical, 3.0)) { WLog(@"icon %@: its new icon waits: the app is running again", appID); return @"ok later (the web app is running)"; }
        DropKeptExecutables(physical, appID);   // (307: what a rename kept for its run)
        int rc = UICache(@"-p", physical);
        if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }
        WLog(@"icon %@: the app has ended: registered with its new icon or name (307), uicache rc %d", appID, rc);
        return rc == 0 ? @"ok" : @"error: The new icon or name is in place but the Home Screen didn't take it yet. It shows after the next respring.";
    }
    BOOL site = [src isEqualToString:@"site"] || [src isEqualToString:@"site-auto"], automatic = [src isEqualToString:@"site-auto"];
    if (!site && !MSBDWebAppIconPathValid(src)) return @"error: That isn't a picture for a web app.";
    NSString *fromFile = [physical stringByAppendingPathComponent:@kMSBDWebAppIconFromFile];
    NSString *had = [[NSString stringWithContentsOfFile:fromFile encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (automatic && [had isEqualToString:@"picture"]) return @"ok kept (a picture you chose)";
    // (314 S4: the pictures' folder -- the app's container's Library/Caches, or the icon inbox -- opened beneath /var/mobile without following a
    // link, each picture read from it the same way: never a file elsewhere, never a FIFO waited on; the inbox's files deleted through it too)
    int pdir = -1;
    if (site) {
        NSString *mobile = RealDirBeneath(R(kWAMobile), @"") ?: @"";
        for (NSString *c in ContainersFor(appID, @"Application")) {
            if (![c hasPrefix:[mobile stringByAppendingString:@"/"]]) continue;
            NSString *rel = [[c substringFromIndex:mobile.length + 1] stringByAppendingPathComponent:[@kMSBDWebAppSiteIconCache stringByDeletingLastPathComponent]];
            if ((pdir = OpenDirBeneath(R(kWAMobile), rel)) >= 0) break;
        }
        if (pdir < 0) return @"error: The web app hasn't fetched its website's icon yet. Open it once, then try again.";
    } else {
        NSString *inbox = @kMSBDWebAppIconInbox;
        pdir = [inbox hasPrefix:@"/var/mobile/"] ? OpenDirBeneath(R(kWAMobile), [inbox substringFromIndex:strlen("/var/mobile/")]) : -1;
        if (pdir < 0) return @"error: The picture is missing. Choose it again.";
    }
    NSMutableArray<NSData *> *pics = [NSMutableArray array];
    BOOL same = YES;
    for (int i = 0; i < 3; i++) {
        int side = kMSBDWebAppIconSides[i];
        NSString *f = site ? [NSString stringWithFormat:@"%@-%d.png", [@kMSBDWebAppSiteIconCache lastPathComponent], side] : [MSBDWebAppInboxIconFor(src, side) lastPathComponent];
        NSData *d = ReadSmallAt(pdir, f, (size_t)kMSBDWebAppIconMaxBytes, NULL);
        if (!d) {
            // (the user asks: the app looks for it at its next start. Without this a try that failed counted for a day, and opening the app could not help.)
            if (site && !automatic) unlinkat(pdir, kMSBDWebAppSiteIconTry, 0);
            close(pdir);
            return site ? @"error: The web app hasn't fetched its website's icon yet. Open it once, then try again." : @"error: The picture is missing. Choose it again.";
        }
        if (MSBDWebAppPNGSquareSide(d) != side) { WLog(@"icon %@: %@ is not a %dx%d PNG", appID, f, side, side); close(pdir); return @"error: That picture can't be used as an icon."; }
        [pics addObject:d];
        if (![d isEqualToData:[NSData dataWithContentsOfFile:[physical stringByAppendingPathComponent:MSBDWebAppIconFileFor(side)]]]) same = NO;
    }
    NSString *kind = site ? @"site" : @"picture";
    void (^emptyInbox)(void) = ^{ if (!site) for (int i = 0; i < 3; i++) unlinkat(pdir, [MSBDWebAppInboxIconFor(src, kMSBDWebAppIconSides[i]) lastPathComponent].fileSystemRepresentation, 0); };
    if (same && [had isEqualToString:kind] && !Exists(pending)) { emptyInbox(); close(pdir); return @"ok unchanged"; }
    for (int i = 0; i < 3; i++)
        if (!WriteFileAtomic([physical stringByAppendingPathComponent:MSBDWebAppIconFileFor(kMSBDWebAppIconSides[i])], pics[i], 0644)) { close(pdir); return @"error: The web app's icon can't be written."; }
    if (!WriteFileAtomic(fromFile, [[kind stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding], 0644)) WLog(@"icon %@: its origin can't be written", appID);
    emptyInbox();
    close(pdir);
    if (AppRunsFrom(physical, 0)) {
        if (!WriteFileAtomic(pending, [@"1\n" dataUsingEncoding:NSUTF8StringEncoding], 0644)) WLog(@"icon %@: its pending mark can't be written", appID);
        WLog(@"icon %@: the %@ icon put in (was %@); the app is running: registered once it has ended", appID, kind, had.length ? had : @"the letter");
        return @"ok later (the web app is running)";
    }
    DropKeptExecutables(physical, appID);
    int rc = UICache(@"-p", physical);
    if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }
    WLog(@"icon %@: the %@ icon put in (was %@), uicache rc %d", appID, kind, had.length ? had : @"the letter", rc);
    return rc == 0 ? @"ok" : @"error: The new icon is in place but the Home Screen didn't take it yet. It shows after the next respring.";
}

#include "../../common/ReynardLinksTool.h" // (1.9.3, brief 452: `links on|off|look|uninstall`, Open Links in Reynard)

static void Answer(NSString *rid, NSString *line) {
    printf("%s\n", line.UTF8String);
    if (!MSBDWebAppIsRequestID(rid)) return;
    NSData *d = MSBDWebAppAnswerData(rid, [[line componentsSeparatedByString:@"\n"] lastObject]);
    NSString *p = R(MSBDWebAppAnswerPath(rid));   // (314 S5: this request's own file: no later answer replaces it before Settings read it)
    MkdirP([p stringByDeletingLastPathComponent], 0755);
    MSBDWebAppAnswersPrune([p stringByDeletingLastPathComponent], [[NSDate date] timeIntervalSince1970]);
    if (!WriteFileAtomic(p, d, 0644)) WLog(@"the answer could not be written");
    notify_post(kMSBDWebAppAnswerName);
}

// 1.9.0.1 (brief 306, common/WebAppSizes.h): `sizes` -- what each web app of the record and the shared engine take on the disk, for iPad Storage.
// Read-only; run by the root helper's Storage measurement (macsettings/sshtoggled/StorageMeasure.h), which reads the binary property list this
// prints: { v 1, apps [ { id, bundle, data, containers, complete } ], engine, engineComplete, record (the record could be read) }. Ids and
// numbers only (no name, no address, no path); nothing is logged. It takes the tool's lock shared and without waiting: while an add, a delete
// or a refresh runs it answers "busy" (exit 75) and the page stays as 1.9.0 shows it until the next visit.
static int Sizes(int lk) {
    if (lk < 0 || flock(lk, LOCK_SH | LOCK_NB) != 0) { fprintf(stdout, "busy\n"); return 75; }
    MSBDWAThrottle();
    NSString *w = nil;
    NSDictionary *rec = RecordRead(&w);
    NSMutableArray *apps = [NSMutableArray array];
    NSMutableSet<NSString *> *idents = [NSMutableSet set];
    for (NSDictionary *e in rec[@"apps"] ?: @[]) { [idents addObject:e[@"id"]]; [idents addObject:MSBDWebAppHelperID(e[@"id"])]; }
    NSString *base = RealDirBeneath(R(kWAMobile), @"Containers/Data");   // (no link followed on the way there either, as ContainersFor; nil: none is measured)
    if (!base) [idents removeAllObjects];
    NSDictionary *dataC = idents.count ? MSBDWAContainers(base, @"Application", idents) : @{}, *pluginC = idents.count ? MSBDWAContainers(base, @"PluginKitPlugin", idents) : @{};
    for (NSDictionary *e in rec[@"apps"] ?: @[]) @autoreleasepool { [apps addObject:MSBDWAAppSizes(e[@"id"], R(e[@"path"]), dataC, pluginC)]; }
    MSBDWASize eng = MSBDWATreeBytes(RC(kMSBDWebEngineRoot), kMSBDWATreeBundle, nil);
    NSDictionary *out = @{ @"v": @1, @"apps": apps, @"engine": @(eng.bytes), @"engineComplete": eng.incomplete ? @NO : @YES, @"record": rec ? @YES : @NO };
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:out format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    flock(lk, LOCK_UN);
    if (!d || fwrite(d.bytes, 1, d.length, stdout) != d.length) return 1;
    fflush(stdout);
    return rec ? 0 : 1;
}

// The package's removal (prerm's uninstall-all) does not wait out a first add's download, which may hold the lock up to its 3600 s: after 10 s
// it ends the run that holds it -- only when the engine's state says that run is downloading, names its pid, and that pid is this very tool
// (the same executable) -- and goes on (review 282 W12: Sileo seemed to hang). An update's refresh the same (692: it stood at "Configuring" as long; the
// engine this package wants is fetched again after the start, reconcile-start). Any other holder (a refresh, an unpack) is waited for as before.
static void TakeLockForRemoval(int lk) {
    for (int i = 0; i < 50; i++) { if (flock(lk, LOCK_EX | LOCK_NB) == 0) { flock(lk, LOCK_UN); return; } usleep(200000); }
    NSDictionary *s = StateRead();
    pid_t pid = (pid_t)[s[@"pid"] intValue];
    char mine[PATH_MAX * 4] = {0}, its[PATH_MAX * 4] = {0};
    if (MSBDWebEnginePhaseFrom(s[@"phase"]) != MSBDWebEngineDownloading || pid <= 1 || pid == getpid()
        || proc_pidpath(getpid(), mine, sizeof mine) <= 0 || proc_pidpath(pid, its, sizeof its) <= 0 || strcmp(mine, its) != 0) {
        WLog(@"removal or update: the tool's lock is held (not by a download): waiting");
        return;
    }
    WLog(@"removal or update: the web engine's download (pid %d) holds the lock: ended", (int)pid);
    kill(pid, SIGTERM);
    for (int i = 0; i < 30; i++) { if (flock(lk, LOCK_EX | LOCK_NB) == 0) { flock(lk, LOCK_UN); return; } usleep(100000); }
    if (proc_pidpath(pid, its, sizeof its) > 0 && strcmp(mine, its) == 0) kill(pid, SIGKILL);
}

int main(int argc, char **argv) {
    @autoreleasepool {
#if MSBDWA_MACTEST
        const char *tr = getenv("MSBDWA_TEST_ROOT");
        if (!tr || !*tr) { fprintf(stderr, "MSBDWA_TEST_ROOT is not set\n"); return 2; }
        gRoot = @(tr);
#else
        if (getuid() != 0) { fprintf(stderr, "msbdwebapp runs as root\n"); return 2; }
#endif
        umask(022);
        int a = 1;
        NSString *rid = nil;
        if (argc > a + 1 && strcmp(argv[a], "--rid") == 0) { rid = @(argv[a + 1]); a += 2; }
        if (argc <= a) { fprintf(stderr, "usage: msbdwebapp [--rid id] add <address> <name> | remove <id> | icon <id> <inbox png>|site|site-auto|pending | rename <id> <name> | engine get|remove|status | reconcile | reconcile-start | refresh | uninstall-all | links on|off|look|uninstall | list | probe | sizes\n"); return 2; }
        NSString *verb = @(argv[a]);
        MkdirP(R(@"/var/jb/var/lib/macstatusbaranddock"), 0755);
        MkdirP([R(@kWALog) stringByDeletingLastPathComponent], 0755);
        int lk = open(RC(kWALock), O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
        if ([verb isEqualToString:@"sizes"] && argc == a + 1 && !rid) { int rc = Sizes(lk); if (lk >= 0) close(lk); return rc; }   // (1.9.0.1: read-only, no log, no answer)
        if (lk >= 0 && ([verb isEqualToString:@"uninstall-all"] || ([verb isEqualToString:@"refresh"] && argc == a + 1))) TakeLockForRemoval(lk);
        if (lk < 0 || flock(lk, LOCK_EX) != 0) { Answer(rid, @"error: The web app tool can't run now. Try again."); return 1; }
        PinLoad();
        gForget = [NSMutableArray array];
        NSString *line = nil;
        WLog(@"run: %@%@ (qos %d)", verb, rid ? [@" for request " stringByAppendingString:rid] : @"", (int)qos_class_self());   // (356: 9 = the background band)
        MSBDSIRecordStamp recBefore = MSBDSIRecordStampOfPath(RC(kMSBDWebAppRecordFile));
        BOOL engBefore = OwnReady();
        BOOL writeBeat = ([verb isEqualToString:@"add"] && argc == a + 3)
            || ([verb isEqualToString:@"remove"] && argc == a + 2 && MSBDWebAppIsID(@(argv[a + 1])))
            || ([verb isEqualToString:@"icon"] && argc == a + 3 && MSBDWebAppIsID(@(argv[a + 1])))
            || ([verb isEqualToString:@"set"] && argc == a + 4 && MSBDWebAppIsID(@(argv[a + 1])))
            || ([verb isEqualToString:@"rename"] && argc == a + 3 && MSBDWebAppIsID(@(argv[a + 1])))
            || ([verb isEqualToString:@"engine"] && argc == a + 2 && strcmp(argv[a + 1], "get") == 0)
            || ([verb isEqualToString:@"reconcile"] && argc == a + 1)
            || ([verb isEqualToString:@"reconcile-start"] && argc == a + 1)
            || ([verb isEqualToString:@"refresh"] && argc == a + 1)
            || ([verb isEqualToString:@"uninstall-all"] && argc == a + 1);
        dispatch_source_t beat = BeatStart(writeBeat);   // (316: a sign of life for Settings until the answer; 375: at once at the start for valid mutating runs)
        if ([verb isEqualToString:@"add"] && argc == a + 3) line = Add(@(argv[a + 1]), @(argv[a + 2]));
        else if ([verb isEqualToString:@"remove"] && argc == a + 2) line = MSBDWebAppIsID(@(argv[a + 1])) ? Remove(@(argv[a + 1])) : @"error: That isn't a web app.";
        else if ([verb isEqualToString:@"icon"] && argc == a + 3) line = MSBDWebAppIsID(@(argv[a + 1])) ? Icon(@(argv[a + 1]), @(argv[a + 2])) : @"error: That isn't a web app.";
        else if ([verb isEqualToString:@"set"] && argc == a + 4) line = MSBDWebAppIsID(@(argv[a + 1])) ? Set(@(argv[a + 1]), @(argv[a + 2]), @(argv[a + 3])) : @"error: That isn't a web app.";
        else if ([verb isEqualToString:@"rename"] && argc == a + 3) line = MSBDWebAppIsID(@(argv[a + 1])) ? Rename(@(argv[a + 1]), @(argv[a + 2])) : @"error: That isn't a web app.";
        else if ([verb isEqualToString:@"engine"] && argc == a + 2) line = EngineVerb(@(argv[a + 1]));
        else if ([verb isEqualToString:@"reconcile"] && argc == a + 1) line = Reconcile(YES, NO);
        else if ([verb isEqualToString:@"reconcile-start"] && argc == a + 1) { gAtStart = YES; line = Reconcile(NO, YES); }   // (the root helper's start: LaunchServices may not be up; 334: the engine got)
        else if ([verb isEqualToString:@"refresh"] && argc == a + 1) line = Refresh();
        else if ([verb isEqualToString:@"uninstall-all"] && argc == a + 1) line = UninstallAll();
        else if ([verb isEqualToString:@"links"] && argc == a + 2) line = Links(@(argv[a + 1]));   // (1.9.3)
        else if ([verb isEqualToString:@"list"] && argc == a + 1) line = List();
        else if ([verb isEqualToString:@"probe"] && argc == a + 1) line = Probe();
        else line = @"error: that isn't something the web app tool does";
        if (![verb isEqualToString:@"reconcile-start"] && ![verb isEqualToString:@"links"]) FrontBoardForget(gForget);
        dispatch_source_cancel(beat);
        os_unfair_lock_lock(&gStateLock); os_unfair_lock_unlock(&gStateLock);   // (a beat that holds the lock now writes before the answer; a later one only the same state again)
        WLog(@"done: %@", [[line componentsSeparatedByString:@"\n"] lastObject]);
        Answer(rid, line);
        flock(lk, LOCK_UN); close(lk);
        // (375) Ask sshtoggled to re-measure iPad Storage only when the record or engine actually changed (never on a no-op reconcile or dpkg/boot runs).
        BOOL storageChanged = !MSBDSIRecordStampEqual(recBefore, MSBDSIRecordStampOfPath(RC(kMSBDWebAppRecordFile))) || (OwnReady() != engBefore);
        BOOL skipStorageNote = [verb isEqualToString:@"refresh"] || [verb isEqualToString:@"uninstall-all"] || [verb isEqualToString:@"reconcile-start"];
        if (storageChanged && !skipStorageNote) notify_post(MSBD_SI_MEASURE);
        return [line hasPrefix:@"ok"] || [verb isEqualToString:@"list"] ? 0 : 1;
    }
}
