// test-asidanswer.m: where and how the root helper leaves its address-space reading (macsettings/sshtoggled/AsidReading.h, the real file, its folders
// moved into a stand-in folder by test-asidanswer.sh). Argument: the stand-in folder. Returns the number of rows that failed.
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <sys/kauth.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <unistd.h>
#define ELog(...) NSLog(__VA_ARGS__)
#include "AsidReading.h"
static BOOL gNobody;   // (the step to the user can't be made)
#include "taken.h"   // (AsMobile and AsidOldAnswerGone, cut out of main.m; empty for a version without them)
#ifndef MSBD_ASID_DIR
#define MSBD_ASID_DIR STANDIN "/lib/sshtoggled-engines"
#define MSBD_ASID_OLD_PATH MSBD_ASID_PATH
#define OLD_WAY 1
#endif
#define NEWFILE MSBD_ASID_DIR "/address-space.plist"
static int bad;
#define ROW(ok, ...) do { int ok_ = (ok); printf("%s  ", ok_ ? "PASS" : "FAIL"); printf(__VA_ARGS__); printf("\n"); bad += !ok_; } while (0)
static NSArray *in(const char *dir) { return [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:@(dir) error:nil] sortedArrayUsingSelector:@selector(compare:)] ?: @[]; }
static NSString *text(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil]; }
int main(int argc, char **argv) { @autoreleasepool {
    (void)argc; (void)argv; NSFileManager *fm = [NSFileManager defaultManager]; struct stat st, st2;
    NSString *keep = @MSBD_ADVDIAG_CACHE_DIR "/other.plist"; signal(SIGXFSZ, SIG_IGN); umask(077);
    [fm createDirectoryAtPath:@MSBD_ADVDIAG_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil]; [@"kept" writeToFile:keep atomically:NO encoding:NSUTF8StringEncoding error:nil];
    [fm createDirectoryAtPath:@STANDIN "/lib" withIntermediateDirectories:YES attributes:nil error:nil];
    NSArray *cacheWas = in(MSBD_ADVDIAG_CACHE_DIR); stat(MSBD_ADVDIAG_CACHE_DIR, &st);

    AsidReadOnce();
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@NEWFILE]; NSArray *keys = [d.allKeys sortedArrayUsingSelector:@selector(compare:)];
    ROW(([keys isEqualToArray:@[@"leaked", @"maps", @"procs", @"status", @"time"]]) && fabs([d[@"time"] doubleValue] - time(NULL)) < 30, "the reading stands in the helper's own folder, made when it was missing, with its five values");
    ROW(lstat(MSBD_ASID_DIR, &st) == 0 && S_ISDIR(st.st_mode) && (st.st_mode & 07777) == 0755, "that folder one Settings can look into, whatever the helper's mask is (%o)", st.st_mode & 07777);
    ROW(strcmp(MSBD_ASID_PATH, NEWFILE) == 0, "Settings and the helper name that same file");
    ROW(lstat(NEWFILE, &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & 07777) == 0644 && st.st_nlink == 1 && st.st_uid == getuid(), "a plain file of the helper's, readable for Settings, writable for nobody else (%o)", st.st_mode & 07777);
    ROW([in(MSBD_ADVDIAG_CACHE_DIR) isEqual:cacheWas] && [text(keep) isEqual:@"kept"], "nothing made or changed in the user's cache folder");
    ROW([in(MSBD_ASID_DIR) isEqual:@[@"address-space.plist"]], "and nothing else left in the helper's");

    int fd = open(NEWFILE, O_RDONLY); char was[4096] = "", now[4096] = ""; ssize_t n = fd < 0 ? -1 : pread(fd, was, sizeof was - 1, 0); lstat(NEWFILE, &st);
    BOOL two = AsidWriteAnswerAgain(@{ @"time": @1, @"status": @0, @"leaked": @2, @"maps": @3, @"procs": @4 });
    ROW(two && lstat(NEWFILE, &st2) == 0 && st2.st_ino != st.st_ino && n > 0 && pread(fd, now, sizeof now - 1, 0) == n && !strcmp(was, now) && [[NSDictionary dictionaryWithContentsOfFile:@NEWFILE][@"maps"] intValue] == 3
        && in(MSBD_ASID_DIR).count == 1, "the next reading is a new file in its place: a page that reads the one before reads it to its end");
    if (fd >= 0) close(fd);

    struct rlimit full, small = { 40, RLIM_INFINITY }; getrlimit(RLIMIT_FSIZE, &full); small.rlim_max = full.rlim_max; NSString *before = text(@NEWFILE);
    setrlimit(RLIMIT_FSIZE, &small); BOOL three = AsidWriteAnswerAgain(@{ @"time": @9, @"status": @9, @"leaked": @9, @"maps": @9, @"procs": @9 }); setrlimit(RLIMIT_FSIZE, &full);
    ROW(!three && before && [text(@NEWFILE) isEqual:before] && in(MSBD_ASID_DIR).count == 1, "no room to write: the reading before stays whole, no half file stays");

    // what 1.8.9.7 to 1.9.5 left behind
    [@"old" writeToFile:@MSBD_ADVDIAG_CACHE_DIR "/AddressSpace.plist" atomically:NO encoding:NSUTF8StringEncoding error:nil]; before = text(@NEWFILE);
    OLDGONE();
    ROW([in(MSBD_ADVDIAG_CACHE_DIR) isEqual:cacheWas] && [text(keep) isEqual:@"kept"] && before && [text(@NEWFILE) isEqual:before], "after an install the old file is gone from the user's cache folder, and only that one");
    [@"old" writeToFile:@MSBD_ADVDIAG_CACHE_DIR "/AddressSpace.plist" atomically:NO encoding:NSUTF8StringEncoding error:nil]; gNobody = YES; OLDGONE(); gNobody = NO;
    ROW(access(MSBD_ADVDIAG_CACHE_DIR "/AddressSpace.plist", F_OK) == 0, "it is taken away as the user and in no other way: where that step can't be made it stays"); OLDGONE();
    OLDGONE();
    ROW([in(MSBD_ADVDIAG_CACHE_DIR) isEqual:cacheWas], "the next install finds none and does nothing");
    printf("%d row(s) failed\n", bad); return bad;
} }
