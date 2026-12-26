// test-lockedagain.m -- the iPad locked again right after an unlock (677), for test-lockedagain.sh: what the unlock had put off (statusbar/MSBDCoreInit.x
// DMBackAfterScreenOff, statusbar/MSBDLegacyEngines.x DMAerial5RestoreAfterLock, the real code) waits for the next unlock.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
static BOOL gDMScreenOff, gLocked, gStockBar, gDMOffSinceBack; static id DMSBManager(const char *c) { return nil; } static BOOL DMLockUp(id m) { return gLocked; } static BOOL MSBDCoreIsScreenOff(void) { return gDMScreenOff; }
static void DMLog(NSString *s) {} static void DMRunHeldForBack(void) {} static int gZetsu, gWoken; void DMZetsuAfterUnlock(void); void DMZetsuAfterUnlock(void) { gZetsu++; } static void DMWakeAllStages(NSString *w) { gWoken++; }
@interface UIView : NSObject @property (nonatomic) BOOL hidden; - (void)restoreFromMinimize; @end static int gRestored; @implementation UIView - (void)restoreFromMinimize { gRestored++; } @end
static NSArray *gStages; static NSArray<UIView *> *DMAerialStages(void) { return gStages; } static NSString *DMStageBundle(id s) { return @"app"; } static id DMStageValue(id s, NSArray *k) { return @NO; } static SEL DMAerialSel(NSString *n) { return NSSelectorFromString(n); }
static const void *kA5LockHiddenKey = &kA5LockHiddenKey, *kA5FollowKey = &kA5FollowKey, *kA5MinSinceKey = &kA5MinSinceKey; static CFTimeInterval gA5UnlockedAt;
@interface DMA5Follow : NSObject { @public BOOL back; } @end @implementation DMA5Follow @end
static int gBack; static void DMRestoreStage(UIView *s) { gBack++; }
#include "la-real.inc"
int main(void) { @autoreleasepool {
    UIView *w = [UIView new]; gStages = @[w]; void (^mark)(void) = ^{ objc_setAssociatedObject(w, kA5LockHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }; BOOL (^marked)(void) = ^BOOL { return [objc_getAssociatedObject(w, kA5LockHiddenKey) boolValue]; };
    mark(); DMBackAfterScreenOff(@"the unlock", 0.4); DMAerial5RestoreAfterLock(0); Pump(1.8);
    Check(gZetsu == 1 && gWoken == 2 && gBack == 1 && !marked(), [NSString stringWithFormat:@"an unlock: the pills open, the apps are woken, Aerial's window comes back, as before (%d, %d, %d)", gZetsu, gWoken, gBack]);
    gZetsu = gWoken = gBack = 0; mark(); DMBackAfterScreenOff(@"the unlock", 0.4); DMAerial5RestoreAfterLock(0); Pump(0.1); gLocked = gDMScreenOff = YES; Pump(1.8);
    Check(gZetsu == 0 && gWoken == 0 && gBack == 0 && marked(), [NSString stringWithFormat:@"locked again a moment later: nothing of it runs in the dark, and Aerial's window keeps the lock's mark (%d, %d, %d)", gZetsu, gWoken, gBack]);
    gLocked = gDMScreenOff = NO; DMBackAfterScreenOff(@"the unlock", 0.4); DMAerial5RestoreAfterLock(0); Pump(1.8);
    Check(gZetsu == 1 && gWoken == 2 && gBack == 1 && !marked(), [NSString stringWithFormat:@"  ... the next unlock does it (%d, %d, %d)", gZetsu, gWoken, gBack]);
    gZetsu = gWoken = gBack = 0; mark(); DMBackAfterScreenOff(@"the unlock", 0.1); DMAerial5RestoreAfterLock(0); gLocked = YES; Pump(0.4); gLocked = NO; DMBackAfterScreenOff(@"the unlock", 0.1); DMAerial5RestoreAfterLock(0); Pump(1.8);
    Check(gZetsu >= 1 && gBack == 1 && !marked(), [NSString stringWithFormat:@"unlocked, locked and unlocked within a second: the windows come back (%d, %d)", gZetsu, gBack]);
    printf(fails ? "test-lockedagain: %d FAILED\n" : "test-lockedagain: all rows pass\n", fails); return fails ? 1 : 0;
} }
