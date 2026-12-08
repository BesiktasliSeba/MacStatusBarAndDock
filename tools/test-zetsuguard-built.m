// As-built check for tools/test-zetsuguard.sh: the hook DMZetsuGuardAddBlock exactly as statusbar/MSBDLegacyEngines.x has it (cut out of that file
// by the script into ZG_EXTRACT), with common/ZetsuGuard.h and stand-ins for what it calls (the engine, the debug flag, the log, the feature mark).
// o_ZGAddBlock is NSNotificationCenter's own -addObserverForName:object:queue:usingBlock:. Zetsu as the engine: its card observer is wrapped and,
// once the card is freed, skipped and removed. The control (another engine, or the debug switch /tmp/msb-zetsu-noguard): left as it is -- and the
// would-be use-after-free of Zetsu 1.6.6 happens (counted, not made), which is what the guard prevents.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#ifndef DMENGINE_STANDIN
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
#endif
static DMEngine gEngine = DMEngineZetsu;
static DMEngine DMActiveEngine(void) { return gEngine; }
static BOOL gNoGuardFlag = NO;
static BOOL DMTestFlag(const char *p) { return gNoGuardFlag && strcmp(p, "/tmp/msb-zetsu-noguard") == 0; }
static NSMutableArray<NSString *> *gLogs;
static void DMLog(NSString *s) { if (!gLogs) gLogs = [NSMutableArray array]; if (s) [gLogs addObject:s]; }
static NSMutableSet<NSString *> *gMarks;
#define DM_FEATURE_MARK(name) do { if (!gMarks) gMarks = [NSMutableSet set]; [gMarks addObject:@(name)]; } while (0)
#define MSBD_ZG_LOG(...) DMLog(__VA_ARGS__)
#include "../common/ZetsuGuard.h"
#include ZG_EXTRACT

static int gFail = 0, gPass = 0;
#define CHECK(cond, what) do { if (cond) gPass++; else { gFail++; printf("FAIL: %s\n", what); } } while (0)
static const void *gLive[64]; static int gLiveN = 0;
static BOOL LiveCard(const void *p) { for (int i = 0; i < gLiveN; i++) if (gLive[i] == p) return YES; return NO; }
@interface SBReusableSnapshotItemContainer : NSObject @property (nonatomic) int calls; @end
@implementation SBReusableSnapshotItemContainer
- (instancetype)init { if ((self = [super init]) && gLiveN < 64) gLive[gLiveN++] = (__bridge const void *)self; return self; }
- (void)dealloc { for (int i = 0; i < gLiveN; i++) if (gLive[i] == (__bridge const void *)self) { gLive[i] = gLive[--gLiveN]; break; } }
- (id)alertController { self.calls++; return nil; }
@end
static int gRan = 0, gUAF = 0;
static void (^ZetsuBlock(SBReusableSnapshotItemContainer *card))(NSNotification *) {
    __unsafe_unretained SBReusableSnapshotItemContainer *raw = card;
    return ^(NSNotification *n) { gRan++; if (!LiveCard((__bridge const void *)raw)) { gUAF++; return; } [raw alertController]; };
}
static void Drain(void) { for (int i = 0; i < 5; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false); }
static BOOL Logged(NSString *part) { for (NSString *l in gLogs) if ([l containsString:part]) return YES; return NO; }
// One round: a card, Zetsu's observer registered through the hook, posts while it lives and after it is freed. Returns would-be UAFs.
static int Round(NSNotificationCenter *nc, int *ranWhileLive) {
    SEL s = @selector(addObserverForName:object:queue:usingBlock:);
    int ran0 = gRan, uaf0 = gUAF;
    id token = nil;
    @autoreleasepool {
        SBReusableSnapshotItemContainer *card = [SBReusableSnapshotItemContainer new];
        token = DMZetsuGuardAddBlock(nc, s, kMSBDZetsuRemoveAlertNote, nil, nil, ZetsuBlock(card));
        [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
        *ranWhileLive = gRan - ran0;
        card = nil;
    }
    [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
    Drain();
    [nc removeObserver:token];   // (the control's observer: taken out so the next round starts clean; a removed one is a no-op)
    return gUAF - uaf0;
}

int main(void) {
    @autoreleasepool {
        SEL s = @selector(addObserverForName:object:queue:usingBlock:);
        o_ZGAddBlock = (id (*)(id, SEL, NSString *, id, NSOperationQueue *, id))method_getImplementation(class_getInstanceMethod([NSNotificationCenter class], s));
        gZGCardClass = [SBReusableSnapshotItemContainer class];
        NSNotificationCenter *nc = [NSNotificationCenter new];
        int live = 0;
        // Zetsu as the engine: wrapped, runs while the card lives, never after; removed.
        long w0, s0, d0, w1, s1, d1; MSBDZetsuGuardCounts(&w0, &s0, &d0);
        CHECK(Round(nc, &live) == 0 && live == 1, "[as-built] Zetsu engine: the card observer runs while the card lives, never after it was freed");
        MSBDZetsuGuardCounts(&w1, &s1, &d1);
        CHECK(w1 - w0 == 1 && s1 - s0 == 1 && d1 - d0 == 1, "[as-built] wrapped 1, skipped 1, removed 1");
        CHECK(Logged(@"observer registered: wrapped (runs only while its card lives)"), "[as-built] logs the wrap");
        CHECK(Logged(@"for a card that is gone") && Logged(@"removed: the card is gone"), "[as-built] logs the skip and the removal");
        CHECK([gMarks containsObject:@"zetsu-observer-guard"] && [gMarks containsObject:@"zetsu-observer-card-detach"], "[as-built] both feature marks on the wrapped path");
        // Controls: the same round unguarded reproduces Zetsu's would-be use-after-free.
        gEngine = DMEngineAerial;
        CHECK(Round(nc, &live) == 1 && live == 1, "[as-built control] another engine: left as it is (the would-be use-after-free happens)");
        gEngine = DMEngineZetsu; gNoGuardFlag = YES;
        CHECK(Round(nc, &live) == 1, "[as-built control] debug switch /tmp/msb-zetsu-noguard: left as it is");
        gNoGuardFlag = NO;
        // Other names and other blocks pass untouched (the center's own result returned).
        __block int other = 0;
        id t = DMZetsuGuardAddBlock(nc, s, @"SomethingElse", nil, nil, ^(NSNotification *n) { other++; });
        [nc postNotificationName:@"SomethingElse" object:nil];
        CHECK(t != nil && other == 1, "[as-built] another notification name passes untouched");
        [nc removeObserver:t];
        int c0 = (int)gLogs.count;
        t = DMZetsuGuardAddBlock(nc, s, kMSBDZetsuRemoveAlertNote, nil, nil, ^(NSNotification *n) { other++; });
        CHECK(t != nil && Logged(@"left as it is (not the block shape of Zetsu 1.6.6)") && (int)gLogs.count == c0 + 1, "[as-built] a block of another shape is left as it is (one log line)");
        [nc removeObserver:t];
    }
    printf("test-zetsuguard (as-built): %d passed, %d failed\n", gPass, gFail);
    return gFail ? 1 : 0;
}
