// The Dock's recents after changes SpringBoard skips: its model and view controller as stand-ins (the rules as read on 15.6.1, 16.7.7, 17.5.1 and 18.5: common/
// DockRecentsMatch.h), the look after them as shipped (cut from dock/Dock.x). Started by tools/test-dockrecentsmatch.sh.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include <unistd.h>
#include "DockRecentsMatch.h"
static int gChecks, gFailed;
#define CHECK(c, ...) do { gChecks++; if (!(c)) { gFailed++; printf("  FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static int gReloads; static BOOL gFading;
static void DMLog(NSString *s) { (void)s; }
static BOOL DMDockIconFading(id vc) { (void)vc; return gFading; }

@interface Icon : NSObject @property (copy) NSString *leafIdentifier; @end
@implementation Icon @end
@interface ListModel : NSObject @property (strong) NSMutableArray *icons; @property unsigned long long maxNumberOfIcons; @end
@implementation ListModel @end
@interface List : NSObject @property (strong) ListModel *model; @end
@implementation List @end
@interface Coord : NSObject @property BOOL isTransitioning; @end
@implementation Coord @end
@interface Suggestions : NSObject @property (strong) NSOrderedSet *currentDisplayItems; @property (strong) NSMutableOrderedSet *recents; @property (copy) NSString *hand; @property (weak) id delegate; @end
@interface VC : NSObject @property (strong) Suggestions *suggestionsModel; @property (strong) List *listView; @property (strong) NSMutableArray *deferredIconUpdates; @property (strong) Coord *layoutStateTransitionCoordinator;
@property (strong) NSMutableDictionary *known; @property BOOL inFront; @end
@implementation VC
- (id)_iconForDisplayItem:(NSString *)item { return self.known[item]; }
- (void)_performDeferredIconUpdates { NSArray *d = [self.deferredIconUpdates copy]; for (void (^x)(void) in d) x(); [self.deferredIconUpdates removeAllObjects]; }
- (void)perform:(BOOL)continuity update:(void (^)(void))x { if (self.inFront && !continuity) [self.deferredIconUpdates addObject:[x copy]]; else x(); }
- (void)insert:(NSString *)item at:(NSUInteger)i {
    id icon = self.known[item]; NSMutableArray *l = self.listView.model.icons; if (!icon) return;
    [l removeObject:icon]; if (i < l.count) [l insertObject:icon atIndex:i]; else [l addObject:icon];
}
- (void)move:(NSString *)item to:(NSUInteger)i {
    id icon = self.known[item]; NSMutableArray *l = self.listView.model.icons; if (!icon) return;
    if ([l containsObject:icon]) { [l removeObject:icon]; if (i <= l.count) [l insertObject:icon atIndex:i]; else [l addObject:icon]; } else if (i < l.count) l[i] = icon; else [l addObject:icon];
}
- (void)removeAt:(NSUInteger)i { if (self.deferredIconUpdates.count) [self _performDeferredIconUpdates]; NSMutableArray *l = self.listView.model.icons; if (i < l.count) [l removeObjectAtIndex:i]; }
- (void)dockSuggestionsModel:(id)m didReloadItems:(NSOrderedSet *)old withItems:(NSOrderedSet *)items {
    if ([old isEqualToOrderedSet:items]) return;
    gReloads++; [self _performDeferredIconUpdates]; [self.listView.model.icons removeAllObjects];
    for (NSString *it in items) { id icon = self.known[it]; if (icon) [self.listView.model.icons addObject:icon]; }
}
@end
@implementation Suggestions
- (void)update:(BOOL)continuity {
    VC *vc = self.delegate; NSMutableOrderedSet *now = [self.recents mutableCopy];
    if (self.hand) { [now removeObject:self.hand]; [now addObject:self.hand]; }
    if ([now isEqualToOrderedSet:self.currentDisplayItems]) return;
    for (NSOrderedCollectionChange *c in [now differenceFromOrderedSet:self.currentDisplayItems withOptions:NSOrderedCollectionDifferenceCalculationInferMoves]) {
        NSString *it = c.object; NSUInteger i = c.index; BOOL single = c.associatedIndex == NSNotFound;
        if (c.changeType == NSCollectionChangeInsert) [vc perform:continuity update:^{ if (single) [vc insert:it at:i]; else [vc move:it to:i]; }];
        else if (single) [vc removeAt:i];
    }
    self.currentDisplayItems = now;
}
@end
static __weak id gDMSuggestionsVC;
#include "shipped.h"

static VC *gVC; static Suggestions *gM;
static void fresh(void) {
    gVC = [VC new]; gM = [Suggestions new]; gM.delegate = gVC; gM.recents = [NSMutableOrderedSet orderedSet]; gM.currentDisplayItems = [NSOrderedSet orderedSet];
    gVC.suggestionsModel = gM; gVC.listView = [List new]; gVC.listView.model = [ListModel new]; gVC.listView.model.icons = [NSMutableArray array]; gVC.listView.model.maxNumberOfIcons = 4;
    gVC.deferredIconUpdates = [NSMutableArray array]; gVC.layoutStateTransitionCoordinator = [Coord new]; gVC.known = [NSMutableDictionary dictionary]; gReloads = 0; gFading = NO; gDMSuggestionsVC = gVC;
    for (NSString *b in @[@"A", @"B", @"C", @"D", @"E"]) { Icon *i = [Icon new]; i.leafIdentifier = b; gVC.known[b] = i; }
}
static void use(NSString *b) { [gM.recents removeObject:b]; [gM.recents insertObject:b atIndex:0]; while (gM.recents.count > 3) [gM.recents removeObjectAtIndex:gM.recents.count - 1]; [gM update:NO]; gVC.inFront = YES; }
static void home(void) { gVC.inFront = NO; [gVC _performDeferredIconUpdates]; }
static void deleted(NSString *b) { [gVC.known removeObjectForKey:b]; [gM.recents removeObject:b]; if ([gM.hand isEqual:b]) gM.hand = nil; [gM update:NO]; }
static NSString *shown(void) { return [[gVC.listView.model.icons valueForKey:@"leafIdentifier"] componentsJoinedByString:@""]; }
static NSString *wanted(void) { NSMutableString *s = [NSMutableString string]; for (NSString *b in gM.currentDisplayItems) if (gVC.known[b]) [s appendString:b]; return s; }
static void spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }

int main(void) { @autoreleasepool {
    // the sighting: the move of B is parked while E is in front, B is deleted, and E's icon goes instead of B's
    fresh(); use(@"E"); home(); use(@"B"); use(@"E"); deleted(@"B");
    CHECK([shown() isEqual:@"B"] && [wanted() isEqual:@"E"], "the stand-in shows what was seen: %s stays for %s", shown().UTF8String, wanted().UTF8String);
    DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3);
    CHECK([shown() isEqual:@"E"], "after the look: %s for %s", shown().UTF8String, wanted().UTF8String); CHECK(gReloads == 1, "made again once: %d", gReloads);
    // the same with another app's icon still parked: the leftover goes now, not at the end of the full-screen app
    fresh(); use(@"E"); home(); use(@"B"); use(@"E"); deleted(@"B"); use(@"C"); DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3);
    CHECK([shown() isEqual:@"CE"] && gVC.inFront, "a leftover does not wait for a parked change: %s", shown().UTF8String);
    // an app used before SpringBoard had its icon
    fresh(); id d = gVC.known[@"D"]; [gVC.known removeObjectForKey:@"D"]; use(@"A"); home(); use(@"D"); home(); gVC.known[@"D"] = d; deleted(@"A");
    DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3); CHECK([shown() isEqual:@"D"], "the new app's icon comes, the deleted one's goes: %s", shown().UTF8String);
    // nothing wrong: nothing done, also with a new icon object for the same app (an icon theme's reload)
    fresh(); use(@"A"); home(); use(@"B"); home(); Icon *again = [Icon new]; again.leafIdentifier = @"A"; gVC.known[@"A"] = again; DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3);
    CHECK(gReloads == 0 && [shown() isEqual:@"BA"], "left alone: %d, %s", gReloads, shown().UTF8String);
    // a change still parked is waited for, and a fade
    fresh(); use(@"A"); use(@"B"); DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3); CHECK(gReloads == 0 && [shown() isEqual:@"A"], "B is on its way: left alone (%s)", shown().UTF8String);
    home(); spin(0.6); CHECK(gReloads == 0 && [shown() isEqual:@"BA"], "and it came (%s)", shown().UTF8String);
    fresh(); use(@"A"); home(); [gVC.listView.model.icons removeAllObjects]; gFading = YES; DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3); CHECK(gReloads == 0, "not during a fade");
    gFading = NO; spin(0.6); CHECK(gReloads == 1 && [shown() isEqual:@"A"], "after it");
    fresh(); use(@"A"); home(); [gVC.listView.model.icons removeAllObjects]; gVC.layoutStateTransitionCoordinator.isTransitioning = YES; DMRecentsMatchAfter(@"test", 0.05, 0); spin(0.3); CHECK(gReloads == 0, "not during a transition");
    gVC.layoutStateTransitionCoordinator.isTransitioning = NO; spin(0.6); CHECK(gReloads == 1, "after the transition");
    // a list that cannot take them all is not made again and again; no view controller, one without the call
    fresh(); use(@"A"); home(); use(@"B"); home(); [gVC.listView.model.icons removeLastObject]; gVC.listView.model.maxNumberOfIcons = 1; CHECK(DMRecentsMatchLook(gVC, @"test") == MSBDDockRecentsSame, "a full list is right");
    CHECK(DMRecentsMatchLook([NSObject new], @"test") == MSBDDockRecentsSame, "another class: left alone");
    // everything mixed: after each settled step and a look the icons are the apps shown
    int parted = 0, wrong = 0; srandom(7);
    for (int r = 0; r < 5000; r++) @autoreleasepool {
        fresh(); NSMutableDictionary *all = [gVC.known mutableCopy];
        for (int k = 0; k < 8; k++) {
            NSString *b = @[@"A", @"B", @"C", @"D", @"E"][random() % 5];
            switch (random() % 7) {
                case 0: case 1: case 2: use(b); break;
                case 3: home(); break;
                case 4: gM.hand = gM.hand ? nil : b; [gM update:YES]; break;
                case 5: if ([gM.recents containsObject:b]) deleted(b); break;
                default: gVC.known[b] = all[b]; break;
            }
        }
        home(); if (![shown() isEqual:wanted()]) parted++;
        DMRecentsMatchLook(gVC, @"test"); if (![shown() isEqual:wanted()]) wrong++;
        int before = gReloads; DMRecentsMatchLook(gVC, @"test"); if (gReloads != before) wrong++;
    }
    CHECK(parted > 50, "SpringBoard's own steps part them: %d of 5000", parted); CHECK(!wrong, "%d of 5000 wrong after the look", wrong);
    printf("dockrecentsmatch: %d checks, %d failed (%d of 5000 mixed runs parted without the look)\n", gChecks, gFailed, parted);
} return gFailed ? 1 : 0; }
