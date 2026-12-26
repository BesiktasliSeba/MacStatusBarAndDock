// test-dlresume.m -- a Safari download that failed or was stopped and goes on with Resume (649), for test-dlresume.sh: the whole Safari side of
// appbridge/DownloadBridge.m with a stand-in for Safari's _SFDownload; what is told to the Dock is read from its file.
#import <Foundation/Foundation.h>
#include "../common/DownloadProgressRule.h"
#undef MSBD_DL_WATCH_NOTIFY
#undef MSBD_DL_PROGRESS_NOTIFY
static char gWatch[96], gTold[96];
#define MSBD_DL_WATCH_NOTIFY gWatch
#define MSBD_DL_PROGRESS_NOTIFY gTold
#include DLB
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface _SFDownload : NSObject @property (nonatomic, strong) NSUUID *identifier; @property (nonatomic, copy) NSString *filename; @property (nonatomic, strong) NSURL *completedFileURL; @property (nonatomic) bool hasFailedURL, isIdle; @property (nonatomic) uint64_t bytesLoaded; @property (nonatomic) int64_t bytesExpected; @property (nonatomic) double progress; @end
@implementation _SFDownload
- (void)_downloadDidFinish:(id)d {} - (void)_downloadDidCancel:(id)d {} - (void)cancel {} - (void)_download:(id)d didFailWithError:(id)e {}
@end
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
static void Say(NSString *n, id o) { [[NSNotificationCenter defaultCenter] postNotificationName:n object:o]; Pump(0.35); }
static NSString *Dock(void) { NSData *d = [NSData dataWithContentsOfFile:MABDLPlistPath()]; NSString *s = d ? [[NSPropertyListSerialization propertyListWithData:d options:0 format:NULL error:nil] description] : @""; BOOL there = [s containsString:@"big.zip"]; return !there ? @"nothing" : [s containsString:@"state = done"] ? @"done" : @"running"; }
int main(void) { @autoreleasepool {
    snprintf(gWatch, sizeof gWatch, "com.besiktasliseba.test-dlresume.%d.watch", getpid()); snprintf(gTold, sizeof gTold, "com.besiktasliseba.test-dlresume.%d.told", getpid());
    int t = 0; notify_register_check(gWatch, &t); notify_set_state(t, 1);
    MABDLInstallSafariHooks();
    _SFDownload *d = [_SFDownload new]; d.identifier = [NSUUID UUID]; d.filename = @"big.zip"; d.bytesExpected = 1000; d.bytesLoaded = 300; d.progress = 0.3;
    Say(@"_SFDownloadDidStartNotification", d); Check([Dock() isEqual:@"running"], [NSString stringWithFormat:@"a download starts: the Dock is told, as before (%@)", Dock()]);
    [d _download:nil didFailWithError:nil]; Pump(0.35); Check([Dock() isEqual:@"nothing"], [NSString stringWithFormat:@"it fails: it is gone there, as before (%@)", Dock()]);
    Say(@"_SFDownloadDidChangeNotification", d); Check([Dock() isEqual:@"nothing"], @"  ... and a late word of it does not bring it back, as before");
    d.bytesLoaded = 500; d.progress = 0.5; Say(@"_SFDownloadDidStartNotification", d); Check([Dock() isEqual:@"running"], [NSString stringWithFormat:@"Resume: its progress is back (%@)", Dock()]);
    [d cancel]; Pump(0.35); Check([Dock() isEqual:@"nothing"], @"stopped by hand: gone, as before");
    Say(@"_SFDownloadDidStartNotification", d); d.bytesLoaded = 1000; d.progress = 1; d.completedFileURL = [NSURL fileURLWithPath:@"/tmp/big.zip"]; d.isIdle = YES; [d _downloadDidFinish:nil]; Pump(0.35); Check([Dock() isEqual:@"done"], [NSString stringWithFormat:@"resumed again and finished: its end is told, so the Dock's icon bounces (%@)", Dock()]);
    // (700: a download that stands still -- a slow server, the net away -- says that it is alive: SpringBoard forgets a report after 15 s. Here a life of 0.5 s, not 5)
    _SFDownload *e = [_SFDownload new]; e.identifier = [NSUUID UUID]; e.filename = @"slow.zip"; e.bytesExpected = 1000; e.bytesLoaded = 10; e.progress = 0.01; Pump(4);
    double (^at)(void) = ^{ return [[NSDictionary dictionaryWithContentsOfFile:MABDLPlistPath()][@"t"] doubleValue]; }; int told = 0, n = 0, w = 0; notify_register_check(gTold, &w);
    Say(@"_SFDownloadDidStartNotification", e); double t1 = at(); Pump(1.6); double t2 = at(); Check(t1 > 0 && t2 > t1 + 0.9, [NSString stringWithFormat:@"a download stands still: its report is written again as a sign of life (%.1f s later)", t2 - t1]);
    for (int i = 0; i < 4; i++) Say(@"_SFDownloadDidChangeNotification", e);
    notify_check(w, &told); for (int i = 0; i < 20; i++) { Pump(0.1); notify_check(w, &told); n += told; } Check(n >= 2 && n <= 6, [NSString stringWithFormat:@"  ... one sign at a time (%d in 2 s)", n]);
    [e cancel]; Pump(1.2); notify_check(w, &told); Pump(1.5); notify_check(w, &told); Check(!told && !at(), @"  ... it ends: gone, and quiet");
    notify_cancel(t); printf(fails ? "test-dlresume: %d FAILED\n" : "test-dlresume: all rows pass\n", fails); return fails ? 1 : 0;
} }
