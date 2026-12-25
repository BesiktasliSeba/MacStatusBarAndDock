// test-spotfolders.m: Spotlight's "Desktop and Downloads" watches its folders from the moment they are there: the real code (statusbar/MSBDSystemUtilities.m
// SFFolders, SFWatchFolders and what they use), cut out by test-spotfolders.sh, on real folders of the test's own and in real time.
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include "../common/ShownWords.h"
static NSString *gRoot, *gCloud;             // (stand for On My iPad and iCloud Drive)
static NSString *SFOnMyIPad(void) { return gRoot; }
static dispatch_queue_t gSFQueue;
static BOOL gSFFilesOn;
static NSMutableArray<NSString *> *gSeen;    // (the folders looked at, by their place: "Desktop", "iCloud Downloads")
static void SFScanFolder(NSString *folder, NSString *why) {
    (void)why;
    NSString *n = [([folder hasPrefix:gCloud] ? @"iCloud " : @"") stringByAppendingString:folder.lastPathComponent];
    dispatch_async(dispatch_get_main_queue(), ^{ [gSeen addObject:n]; });
}
#include "spotfolders.inc"
static int fails;
static void check(const char *what, BOOL ok) { if (!ok) fails++; if (!ok || !getenv("SPF_QUIET")) printf("%s  %s%s\n", ok ? "PASS" : "FAIL", what, ok ? "" : [NSString stringWithFormat:@" (%@)", [gSeen componentsJoinedByString:@", "]].UTF8String); }
static void waitFor(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSString *at(NSString *root, NSString *name) { return [root stringByAppendingPathComponent:name]; }
static void folder(NSString *p) { mkdir(p.fileSystemRepresentation, 0755); }
static void file(NSString *p) { [@"x" writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static BOOL looked(NSString *name) {   // (that folder, once or more, and no other; the list starts anew)
    BOOL ok = gSeen.count > 0; for (NSString *n in gSeen) ok = ok && [n isEqualToString:name];
    if (ok) [gSeen removeAllObjects];
    return ok;
}
int main(void) { @autoreleasepool {
    NSString *base = @(getenv("SPF_DIR")); gRoot = at(base, @"ipad"); gCloud = @(getenv("SPF_CLOUD"));
    folder(gRoot); folder(at(gRoot, @"Downloads"));
    [[NSFileManager defaultManager] createDirectoryAtPath:gCloud withIntermediateDirectories:YES attributes:nil error:nil];
    gSFQueue = dispatch_queue_create("t", DISPATCH_QUEUE_SERIAL); gSeen = [NSMutableArray array];
    gSFFilesOn = YES; SFWatchFolders(YES); waitFor(0.3); [gSeen removeAllObjects];
    file(at(gRoot, @"Downloads/a")); waitFor(1.0);
    check("a file in a folder that was there from the start: looked at", looked(@"Downloads"));
    folder(at(gRoot, @"Desktop")); file(at(gRoot, @"Desktop/a")); waitFor(1.2);
    check("a Desktop folder made later, with a file in it: looked at", looked(@"Desktop"));
    file(at(gRoot, @"Desktop/b")); waitFor(1.0);
    check("  ... a file saved there after that: looked at", looked(@"Desktop"));
    folder(at(gCloud, @"Downloads")); waitFor(1.2); [gSeen removeAllObjects]; file(at(gCloud, @"Downloads/a")); waitFor(1.0);
    check("iCloud Drive's Downloads folder made later: the same", looked(@"iCloud Downloads"));
    rename(at(gRoot, @"Downloads").fileSystemRepresentation, at(gRoot, @"Old").fileSystemRepresentation); waitFor(0.2); folder(at(gRoot, @"Downloads")); waitFor(1.2); [gSeen removeAllObjects];
    file(at(gRoot, @"Downloads/c")); waitFor(1.0);
    check("Downloads renamed and a new one made: the new one is watched", looked(@"Downloads"));
    file(at(gRoot, @"Old/c")); waitFor(1.0);
    check("  ... and the old one is not any more", gSeen.count == 0);
    unlink(at(gRoot, @"Desktop/a").fileSystemRepresentation); unlink(at(gRoot, @"Desktop/b").fileSystemRepresentation); rmdir(at(gRoot, @"Desktop").fileSystemRepresentation); waitFor(1.2);
    check("Desktop deleted: looked at once more, for the files that went", looked(@"Desktop"));
    folder(at(gRoot, @"Desktop")); waitFor(1.2); [gSeen removeAllObjects]; file(at(gRoot, @"Desktop/d")); waitFor(1.0);
    check("  ... and made again: watched", looked(@"Desktop"));
    folder(at(gRoot, @"Other")); file(at(gRoot, @"Other/a")); waitFor(1.2);
    check("any other folder beside them: not looked at", gSeen.count == 0);
    check("one watch for each folder and for where they stand", gSFWatches.count == 5);
    gSFFilesOn = NO; SFWatchFolders(NO); file(at(gRoot, @"Desktop/e")); folder(at(gCloud, @"x")); waitFor(1.2);
    check("switched off: nothing is looked at, no watch is left", gSeen.count == 0 && gSFWatches.count == 0);
    int open_ = 0; for (int fd = 3; fd < 64; fd++) { char p[1024]; if (fcntl(fd, F_GETPATH, p) == 0 && strstr(p, base.lastPathComponent.UTF8String)) open_++; }
    check("  ... and no folder is held open", open_ == 0);
    printf("%s\n", fails ? "RESULT: FAIL" : "RESULT: PASS");
    return fails ? 1 : 0;
} }
