// test-dlhidden.m -- a browser hidden with Face ID (iPadOS 18) and the Dock's Downloads (654, D54), for test-dlhidden.sh: the real choice of the folders
// that are watched (dock/DownloadProgress.h) and the real key of the kept list (dock/Downloads.m), on made-up folders.
#import <Foundation/Foundation.h>
#include <os/lock.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
static int fails;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSString *gRoot; static NSSet<NSString *> *gHidden;
static NSSet<NSString *> *MSBDSystemHiddenApps(void) { return gHidden; }
@interface DMDownloadSource : NSObject
@property (nonatomic, copy) NSString *name; @property (nonatomic, strong) NSURL *folder; @property (nonatomic) BOOL viaFiles;
@end
@implementation DMDownloadSource @end
@interface DMDownloadVnodeFile : NSObject
@property (nonatomic, copy) NSString *rawPath, *folderPath; @property (nonatomic, strong) dispatch_source_t fileSource;
@end
@implementation DMDownloadVnodeFile @end
static NSArray<NSArray<NSString *> *> *DMBrowserList(void) { return @[ @[@"t.fire", @"Fire"], @[@"t.chrome", @"Chrome"] ]; }
static NSArray<NSString *> *gChosen;
static NSURL *DMDataContainer(NSString *b) { return [NSURL fileURLWithPath:[gRoot stringByAppendingPathComponent:b] isDirectory:YES]; }
static NSString *DMAppName(NSString *b) { return [@"Name of " stringByAppendingString:b]; }
static NSArray<DMDownloadSource *> *DMSources(void) {   // (as the real one: the chosen browsers less the hidden ones)
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *b in gChosen) if (![gHidden containsObject:b]) { DMDownloadSource *s = [DMDownloadSource new]; s.name = DMAppName(b); s.folder = [DMDataContainer(b) URLByAppendingPathComponent:@"Documents/Downloads"]; [a addObject:s]; }
    return a;
}
static NSString *DMDLNormPath(NSString *p) { return p.stringByStandardizingPath; }
static NSString *DMDLOnMyIPadDownloadsPath(void) { return @""; }
static dispatch_queue_t DMDLEngineQueue(void) { return dispatch_get_main_queue(); }
static void DMDLScanFolderBaselineOnQueue(NSString *f) {}
static void DMDLQueueEvaluate(NSString *r) {}
static void DMDLAttachSubscribersOnQueue(void) {}
static int gStale; static void DMDLSnapshotStale(void) { gStale++; }
static BOOL gDLWatchWanted = YES;
static NSMutableDictionary<NSString *, dispatch_source_t> *gDLDirWatches;
static NSMutableDictionary<NSString *, NSDictionary *> *gDLFolderMeta;
static NSMutableDictionary<NSString *, NSMutableDictionary *> *gDLFolderBaselines;
static NSMutableDictionary<NSString *, DMDownloadVnodeFile *> *gDLVnodeActive;
static NSArray<NSString *> *gDLWatchedFolderPaths;
static os_unfair_lock gDLStateLock = OS_UNFAIR_LOCK_INIT;
#ifndef OLD
static NSSet<NSString *> *gDLHiddenThen;
#endif
#include "dlh-rebuild.inc"
#ifndef OLD
#include "dlh-follow.inc"
#else
static void DMDLHiddenAppsFollowOnQueue(void) {}
#endif
#define DM_DOMAIN CFSTR("com.besiktasliseba.test-dlhidden")
#include "dlh-key.inc"
static NSString *Watched(void) {   // (the names the Dock would show)
    NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *m in gDLFolderMeta.allValues) [a addObject:m[@"name"]];
    return a.count ? [[a sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "] : @"none";
}
static NSString *Folder(NSString *b) { return DMDLNormPath([gRoot stringByAppendingPathComponent:[b stringByAppendingPathComponent:@"Documents/Downloads"]]); }
int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        gRoot = [@(argv[1]) stringByResolvingSymlinksInPath]; gHidden = [NSSet set];
        for (NSString *b in @[@"t.fire", @"t.chrome"]) [[NSFileManager defaultManager] createDirectoryAtPath:Folder(b) withIntermediateDirectories:YES attributes:nil error:nil];
        gChosen = @[@"t.fire"];
        DMDLRebuildDirWatchesOnQueue();
        Check([Watched() isEqual:@"Name of t.chrome, Name of t.fire"], [NSString stringWithFormat:@"nothing hidden: both browsers are watched, as before (%@)", Watched()]);
        NSString *key = DMDLSourcesKeyNow(), *plain = key;
        Check([key isEqual:DMDLSourcesKeyNow()] && ![key containsString:@"hidden"], @"nothing hidden: the kept list's key is as before");
        // hidden now, with a download of its running and nothing changed in Settings
        DMDownloadVnodeFile *run = [DMDownloadVnodeFile new]; run.folderPath = Folder(@"t.fire"); run.rawPath = [run.folderPath stringByAppendingPathComponent:@"a.part"];
        DMDownloadVnodeFile *other = [DMDownloadVnodeFile new]; other.folderPath = Folder(@"t.chrome"); other.rawPath = [other.folderPath stringByAppendingPathComponent:@"b.part"];
        gDLVnodeActive = [@{ run.rawPath: run, other.rawPath: other } mutableCopy];
        gHidden = [NSSet setWithObject:@"t.fire"];
        DMDLHiddenAppsFollowOnQueue();
        Check([Watched() isEqual:@"Name of t.chrome"], [NSString stringWithFormat:@"a chosen browser hidden: its downloads are not watched from the next look on (%@)", Watched()]);
        Check(!gDLVnodeActive[run.rawPath] && gDLVnodeActive[other.rawPath], @"  ... the row of one that is running goes, the other browser's stays");
        Check(!gDLDirWatches[Folder(@"t.fire")] && gDLDirWatches[Folder(@"t.chrome")], @"  ... and its folder's watch is closed");
        Check(gStale == 1, @"  ... the kept list and the pile of icons are read again");
        Check(![DMDLSourcesKeyNow() isEqual:key], @"  ... the list kept from before is not used to open the stack");
        key = DMDLSourcesKeyNow(); Check([key isEqual:DMDLSourcesKeyNow()], @"  ... one read since then is");
        DMDLRebuildDirWatchesOnQueue();
        Check([Watched() isEqual:@"Name of t.chrome"], [NSString stringWithFormat:@"chosen again with it hidden, as at a start: not among the browsers that are not ticked either (%@)", Watched()]);
        gHidden = [NSSet setWithObject:@"t.chrome"]; DMDLRebuildDirWatchesOnQueue();
        Check([Watched() isEqual:@"Name of t.fire"], [NSString stringWithFormat:@"a browser that is not ticked hidden: not watched (%@)", Watched()]);
        gHidden = [NSSet set]; DMDLHiddenAppsFollowOnQueue();
        Check([Watched() isEqual:@"Name of t.chrome, Name of t.fire"] && [DMDLSourcesKeyNow() isEqual:plain], [NSString stringWithFormat:@"shown again: both are back (%@)", Watched()]);
        dispatch_source_t keep = gDLDirWatches[Folder(@"t.fire")]; DMDLHiddenAppsFollowOnQueue();
        Check(gDLDirWatches[Folder(@"t.fire")] == keep && gStale == 2, @"nothing changed: nothing is built again");
        printf(fails ? "test-dlhidden: %d FAILED\n" : "test-dlhidden: all rows pass\n", fails);
        return fails ? 1 : 0;
    }
}
