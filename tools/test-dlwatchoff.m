// test-dlwatchoff.m -- Show Downloads in Dock switched off while a download runs (dock/DownloadProgress.h; found by the review before the device pass), with the REAL
// code: test-dlwatchoff.sh cuts DMDownloadVnodeFile, DMDLEngineQueue, DMDLAttachFileVnodeIfRoom and the "switched off" branch of
// DMDLQueueEvaluate out of DownloadProgress.h. Active files get their own vnode watch (an O_EVTONLY descriptor + a dispatch source, at most 8);
// switched off, the folders' watches go (DMDLRebuildDirWatchesOnQueue) and, since that fix, the files' too: no descriptor of ours stays open, no
// event wakes the engine, and switched on again all 8 file watches are free.
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <sys/param.h>
#include <stdio.h>
#include "../common/DownloadProgressRule.h"

static int gPass = 0, gFail = 0;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gPass++; else gFail++; }

#include "dl-class.inc"    // (DMDownloadVnodeFile, as declared in DownloadProgress.h)
// (the engine's state the cut-out code uses, declared as in DownloadProgress.h)
static dispatch_queue_t gDLQueue = nil;
static BOOL gDLWatchWanted = YES;
static NSMutableDictionary<NSString *, DMDownloadVnodeFile *> *gDLVnodeActive = nil;
static dispatch_source_t gDLSampleTimer = nil;
static MSBDDLWaveState gDLWave = { 0, 0.0, 0 };
static _Atomic int gEvaluations = 0, gDetaches = 0, gApplied = 0;
static void DMDLQueueEvaluate(NSString *reason) { (void)reason; gEvaluations++; }
static void DMDLDetachSubscribersOnQueue(void) { gDetaches++; }
static void DMDLApplyMainState(NSArray *entries, NSSet *paths, MSBDDLIconBarState bar, BOOL bounce, BOOL refresh) { (void)entries; (void)paths; (void)bar; (void)bounce; (void)refresh; gApplied++; }
#include "dl-funcs.inc"    // (the real DMDLEngineQueue, DMDLAttachFileVnodeIfRoom)
static void DLSwitchedOff(void) {
#include "dl-off.inc"      // (the real "switched off" branch of DMDLQueueEvaluate)
}

static char gDir[MAXPATHLEN];
static int OpenUnderDir(void) {   // descriptors of this process that point into the test folder
    int n = 0; char p[MAXPATHLEN];
    for (int fd = 0; fd < 4096; fd++) if (fcntl(fd, F_GETPATH, p) == 0 && strncmp(p, gDir, strlen(gDir)) == 0) n++;
    return n;
}
static void Settle(void) { for (int i = 0; i < 20; i++) { dispatch_sync(DMDLEngineQueue(), ^{}); [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; } }   // (the engine queue, then the main queue: the stack's idle state is posted there)
static DMDownloadVnodeFile *Start(NSString *name) {   // a file that is being written, with its own watch (as DMDLUpdateVnodeFolderOnQueue makes it)
    NSString *p = [[NSString stringWithUTF8String:gDir] stringByAppendingPathComponent:name];
    [@"part" writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil];
    DMDownloadVnodeFile *vf = [DMDownloadVnodeFile new];
    vf.rawPath = p; vf.displayName = name;
    dispatch_sync(DMDLEngineQueue(), ^{ gDLVnodeActive[p] = vf; DMDLAttachFileVnodeIfRoom(vf); });
    return vf;
}
static void Grow(NSString *name) {
    NSString *p = [[NSString stringWithUTF8String:gDir] stringByAppendingPathComponent:name];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:p]; [h seekToEndOfFile]; [h writeData:[@"more" dataUsingEncoding:NSUTF8StringEncoding]]; [h closeFile];
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2 || !realpath(argv[1], gDir)) { fprintf(stderr, "usage: %s <existing empty dir>\n", argv[0]); return 2; }
        gDLVnodeActive = [NSMutableDictionary dictionary];
        for (int round = 1; round <= 2; round++) {
            // a download of 3 files under way: 3 watches open, each wakes the engine when its file grows
            gDLWatchWanted = YES;
            NSArray *names = @[ [NSString stringWithFormat:@"r%d-a.crdownload", round], [NSString stringWithFormat:@"r%d-b.download", round], [NSString stringWithFormat:@"r%d-c.bin", round] ];
            for (NSString *n in names) Start(n);
            dispatch_sync(DMDLEngineQueue(), ^{
                gDLSampleTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, DMDLEngineQueue());
                dispatch_source_set_timer(gDLSampleTimer, dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), 250 * NSEC_PER_MSEC, 10 * NSEC_PER_MSEC);
                dispatch_source_set_event_handler(gDLSampleTimer, ^{ DMDLQueueEvaluate(@"sample tick"); });
                dispatch_resume(gDLSampleTimer);
            });
            Settle();
            Check(OpenUnderDir() == 3, [NSString stringWithFormat:@"round %d: a download of 3 files under way: 3 file watches open (%d)", round, OpenUnderDir()]);
            int before = gEvaluations; Grow(names[0]); for (int i = 0; i < 15 && gEvaluations == before; i++) Settle();   // (the file system says it when it gets to it: 3 s at most)
            Check(gEvaluations > before, [NSString stringWithFormat:@"round %d: a file growing wakes the engine (the watch is live)", round]);

            // Show Downloads in Dock switched off during the download
            int detachesBefore = gDetaches, appliedBefore = gApplied;
            dispatch_sync(DMDLEngineQueue(), ^{ gDLWatchWanted = NO; DLSwitchedOff(); });
            Settle();
            __block BOOL timerGone = NO; __block NSUInteger left = 99;
            dispatch_sync(DMDLEngineQueue(), ^{ timerGone = gDLSampleTimer == nil; left = gDLVnodeActive.count; });
            Check(timerGone && gDetaches > detachesBefore, [NSString stringWithFormat:@"round %d: switched off: the sampler stops and the subscribers go (as before)", round]);
            Check(OpenUnderDir() == 0, [NSString stringWithFormat:@"round %d: switched off: no file watch left open (%d descriptors)", round, OpenUnderDir()]);
            Check(left == 0, [NSString stringWithFormat:@"round %d: switched off: no active file left in the table (%lu)", round, (unsigned long)left]);
            before = gEvaluations; for (NSString *n in names) Grow(n); Settle();
            Check(gEvaluations == before, [NSString stringWithFormat:@"round %d: switched off: the files growing on wake nothing (%d)", round, gEvaluations - before]);
            Check(gApplied > appliedBefore, [NSString stringWithFormat:@"round %d: switched off: the stack is told it is idle", round]);
        }
        // switched on again: all 8 file watches are free (stale entries would have held some of the 8 places)
        gDLWatchWanted = YES;
        int attached = 0;
        for (int i = 0; i < 8; i++) if (Start([NSString stringWithFormat:@"again-%d.part", i]).fileSource) attached++;
        Settle();
        Check(attached == 8 && OpenUnderDir() == 8, [NSString stringWithFormat:@"switched on again: all 8 new files get their watch, the cap of 8 all free (%d attached, %d open)", attached, OpenUnderDir()]);
        dispatch_sync(DMDLEngineQueue(), ^{ gDLWatchWanted = NO; DLSwitchedOff(); });
        Settle();
        Check(OpenUnderDir() == 0, @"switched off again: none left");
        printf("test-dlwatchoff: %d passed, %d failed\n", gPass, gFail);
        return gFail ? 1 : 0;
    }
}
