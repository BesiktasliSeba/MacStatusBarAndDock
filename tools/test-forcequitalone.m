// test-forcequitalone.m -- Force Quit from an icon's menu without the status bar part running (679), for test-forcequitalone.sh: the real way of
// forcequitmenu/ForceQuitMenu.x on a stand-in of the App Switcher that ends every app of a card it is told to delete, as SpringBoard does.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "../common/QuitPurge.h"
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]]; }
static NSMutableDictionary<NSString *, NSNumber *> *gPid;   // (running apps)
@interface Item : NSObject @property (nonatomic, copy) NSString *bundleIdentifier; @end @implementation Item @end
@interface Card : NSObject @property (nonatomic, strong) NSArray<Item *> *allItems; @end @implementation Card @end
static Card *C(NSArray *b) { NSMutableArray *a = [NSMutableArray array]; for (NSString *x in b) { Item *i = [Item new]; i.bundleIdentifier = x; [a addObject:i]; } Card *c = [Card new]; c.allItems = a; return c; }
static NSMutableArray<Card *> *gCards;
@interface SBMainSwitcherViewController : NSObject + (id)sharedInstance; - (NSArray *)recentAppLayouts; - (BOOL)deleteAppLayoutForDisplayItem:(id)i; - (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)b; @end
@implementation SBMainSwitcherViewController + (id)sharedInstance { static id s; if (!s) s = [self new]; return s; } - (NSArray *)recentAppLayouts { return [gCards copy]; } - (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)b {}
- (BOOL)deleteAppLayoutForDisplayItem:(id)i { for (Card *c in [gCards copy]) if ([c.allItems containsObject:i]) { for (Item *x in c.allItems) [gPid removeObjectForKey:x.bundleIdentifier]; [gCards removeObject:c]; } return YES; } @end
@interface State : NSObject @property (nonatomic) int pid; @end @implementation State @end
@interface App : NSObject @property (nonatomic, strong) State *processState; @end @implementation App @end
@interface SBApplicationController : NSObject @end @implementation SBApplicationController + (id)sharedInstance { static id s; if (!s) s = [self new]; return s; } - (id)applicationWithBundleIdentifier:(NSString *)b { App *a = [App new]; a.processState = [State new]; a.processState.pid = gPid[b].intValue; return a; } @end
static void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *b, int r, bool rep, NSString *d) { [gPid removeObjectForKey:b]; }
static int gCore; static BOOL gReady, gThere; static void CoreQuit(NSString *b) { gCore++; [gPid removeObjectForKey:b]; } static BOOL Ready(void) { return gReady; }
static void *Sym(void *h, const char *n) { return !gThere ? NULL : !strcmp(n, "MSBDForceQuitApp") ? (void *)CoreQuit : !strcmp(n, "MSBDForceQuitReady") ? (void *)Ready : NULL; }
#define dlsym Sym
#ifndef RTLD_DEFAULT
#define RTLD_DEFAULT NULL
#endif
#include "fq-real.inc"
static NSString *Run(void) { return [[gPid.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","]; }
int main(void) { @autoreleasepool {
    void (^fresh)(void) = ^{ gPid = [@{@"mail": @11, @"notes": @12, @"maps": @13} mutableCopy]; gCards = [@[C(@[@"mail", @"notes"]), C(@[@"maps"])] mutableCopy]; };
    fresh(); FQForceQuit(@"mail"); Pump(0.9); Check([Run() isEqual:@"maps,notes"] && gCards.count == 2, [NSString stringWithFormat:@"no status bar part: one half of Split View is quit, the other runs on (%@)", Run()]);
    fresh(); FQForceQuit(@"maps"); Pump(0.9); Check([Run() isEqual:@"mail,notes"] && gCards.count == 1, [NSString stringWithFormat:@"  ... an app alone on its card: quit, and its card goes, as before (%@, %lu cards)", Run(), (unsigned long)gCards.count]);
    fresh(); FQForceQuit(@"maps"); Pump(0.2); gPid[@"maps"] = @99; [gCards addObject:C(@[@"maps"])]; Pump(0.7); Check([gPid[@"maps"] isEqual:@99] && gCards.count == 2, [NSString stringWithFormat:@"  ... opened again half a second later: it stays open (%@)", Run()]);
    gThere = YES; gReady = NO; fresh(); FQForceQuit(@"mail"); Pump(0.9); Check(gCore == 0 && [Run() isEqual:@"maps,notes"], @"Mac Status Bar switched off, or the stock status bar: none of its code runs, the app is quit all the same");
    gReady = YES; gCore = 0; fresh(); FQForceQuit(@"mail"); Check(gCore == 1, @"the status bar part runs: its own quit, as before");
    printf(fails ? "test-forcequitalone: %d FAILED\n" : "test-forcequitalone: all rows pass\n", fails); return fails ? 1 : 0;
} }
