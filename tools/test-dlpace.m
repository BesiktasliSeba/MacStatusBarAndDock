// test-dlpace.m: how often the download reporters write (the whole of appbridge/DownloadBridge.m, with stand-ins for Safari's downloads and for
// notify), and how often a watched download file starts an evaluation (dock/DownloadProgress.h DMDLAttachFileVnodeIfRoom, cut out by the script).
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <notify.h>
#include <stdio.h>
#include <unistd.h>
static int gWrites = 0, gEvals = 0;
static uint32_t t_post(const char *n) { gWrites++; return 0; }   // (each write posts once)
static uint32_t t_check(const char *n, int *t) { *t = 5; return 0; }
static uint32_t t_get(int t, uint64_t *s) { *s = ~0ULL; return 0; }
static uint32_t t_chk(int t, int *c) { *c = 1; return 0; }
static __unused uint32_t t_disp(const char *n, int *t, dispatch_queue_t q, void (^b)(int)) { *t = 6; return 0; }
#define notify_post t_post
#define notify_register_check t_check
#define notify_get_state t_get
#define notify_check t_chk
#define notify_register_dispatch t_disp
#include "../common/DownloadProgressRule.h"
#define MSBDDLWatchStateIsOn(s) 1
#include BRIDGE

@interface _SFDownload : NSObject
@property (copy) NSString *identifier, *filename;
@property (strong) NSURL *completedFileURL;
@property uint64_t bytesLoaded;
@property int64_t bytesExpected;
@property double progress;
@end
@implementation _SFDownload
@end
static NSMutableArray *gList;
@interface _SFDownloadManager : NSObject
+ (id)sharedManager;
- (NSArray *)downloads;
@end
@implementation _SFDownloadManager
+ (id)sharedManager { static id m; if (!m) m = [self new]; return m; }
- (NSArray *)downloads { return gList; }
@end
static _SFDownload *dl(NSString *n) { _SFDownload *d = [_SFDownload new]; d.identifier = n; d.filename = n; d.bytesExpected = 1000000; return d; }

@interface DMDownloadVnodeFile : NSObject
@property (copy) NSString *rawPath;
@property (strong) dispatch_source_t fileSource;
@end
@implementation DMDownloadVnodeFile
@end
static NSMutableDictionary<NSString *, DMDownloadVnodeFile *> *gDLVnodeActive;
static dispatch_queue_t DMDLEngineQueue(void) { return dispatch_get_main_queue(); }
static void DMDLQueueEvaluate(NSString *why) { gEvals++; }
#include VNODE

static void spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static int bad = 0;
static void row(int ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); fflush(stdout); if (!ok) bad = 1; }

int main(int argc, char **argv) {
    @autoreleasepool {
        // Safari: one download that moves 50 times a second
        _SFDownload *a = dl(@"a"); gList = [NSMutableArray arrayWithObject:a];
        for (double t = MABDLMonotonicNow(); MABDLMonotonicNow() - t < 2.0; spin(0.02)) { a.bytesLoaded += 100; a.progress += 0.0001; MABDLSafariNoteObject(a, NO); }
        row(gWrites >= 5 && gWrites <= 11, [NSString stringWithFormat:@"Safari, a download moving for 2 s: %d writes (at most 11; up to 8 a second before)", gWrites]);
        int n = gWrites; MABDLSafariNoteObject(a, YES); row(gWrites == n + 1, @"  ... its start and end are written at once");
        // one finished, the other still runs: every flush planned its own next round
        _SFDownload *b = dl(@"b"); [gList addObject:b]; b.completedFileURL = [NSURL fileURLWithPath:@"/tmp/b"]; MABDLSafariRecordDone(b, b.completedFileURL); [gList removeObject:b];
        n = gWrites; for (double t = MABDLMonotonicNow(); MABDLMonotonicNow() - t < 2.0; spin(0.02)) { a.bytesLoaded += 100; MABDLSafariNoteObject(a, NO); }
        row(gWrites - n <= 16, [NSString stringWithFormat:@"one finished, one still running, 2 s: %d writes (at most 16)", gWrites - n]);
        spin(1.6); gList = [NSMutableArray array]; spin(0.6); n = gWrites; spin(1.0); row(gWrites == n, @"  ... and no round is left once it is forgotten");
        gSafariObserved = nil; spin(5.1);   // (its last sign of life, 700)
        // Files: a copy that stands still, then moves
        NSProgress *p = [NSProgress progressWithTotalUnitCount:1000]; [p setUserInfoObject:[NSURL fileURLWithPath:@"/x/Downloads/c.bin"] forKey:NSProgressFileURLKey];
        gFilesProgresses = [NSHashTable weakObjectsHashTable]; [gFilesProgresses addObject:p];
        n = gWrites; for (int i = 0; i < 24; i++) MABDLFilesTick();
        row(gWrites - n == 1, [NSString stringWithFormat:@"Files, 24 looks at a copy that stands still: %d write (24 before)", gWrites - n]);
        n = gWrites; for (int i = 0; i < 5; i++) { p.completedUnitCount += 10; MABDLFilesTick(); } row(gWrites - n == 5, @"  ... each step forward is written");
        n = gWrites; spin(5.1); MABDLFilesTick(); row(gWrites - n == 1, @"  ... and after 5 s a sign of life (SpringBoard forgets a report after 15 s)");
        // SpringBoard: a download file that is written to
        NSString *f = [NSString stringWithFormat:@"%s/d.part", argv[1]]; int fd = open(f.fileSystemRepresentation, O_CREAT | O_WRONLY, 0644);
        DMDownloadVnodeFile *vf = [DMDownloadVnodeFile new]; vf.rawPath = f; gDLVnodeActive = [@{ f: vf } mutableCopy];
        DMDLAttachFileVnodeIfRoom(vf);
        for (int i = 0; i < 50; i++) { write(fd, "0123456789", 10); spin(0.01); }
        row(gEvals == 0, [NSString stringWithFormat:@"a download file, 50 pieces written: %d evaluations beside the sampler's four a second (up to 50 before)", gEvals]);
        rename(f.fileSystemRepresentation, [f stringByAppendingString:@".done"].fileSystemRepresentation); spin(0.2);
        row(gEvals >= 1, @"  ... renamed at its end: an evaluation at once"); close(fd);
        return bad;
    }
}
