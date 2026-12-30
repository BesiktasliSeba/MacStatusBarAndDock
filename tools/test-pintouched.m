// test-pintouched.m -- Mac test: a pinned window touched again is the active one, with the menu bar and the keys (1.9.5.3.2, 1086). Built and run by
// tools/test-pintouched.sh: what a touch in a window does (statusbar/MSBDWindowChrome.x DMRaiseStageForBundle) and the pins' two marks (DMWindowPinNoteStageRaised,
// DMWindowPinActiveStage) are cut out into pt-real.inc and run here with the real pin rules (common/WindowPin.h), on windows that are plain objects in one row, the
// last one on top. The menu bar shows, and the keys go to, DMWindowPinActiveStage(the top window), as in MSBDLegacyEngines.x DMActiveApp.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#define MSBD_PIN_WINDOW_SHIPPED 1
#include "WindowPin.h"
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
@interface UIView : NSObject
@property (nonatomic, copy) NSString *app; @property (nonatomic) BOOL hidden, minimized, nameless; @property (nonatomic) double alpha;
- (void)setNeedsLayout; @property (nonatomic, strong) UIView *window;
@end
@implementation UIView
- (void)setNeedsLayout {}
@end
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation SBApplication
@end
static NSMutableArray<UIView *> *gRow; static MSBDPinState gWindowPinState; static BOOL gWindowPinSyncing, gWindowPinLoaded = YES, gSkipped; static __weak UIView *gPinActiveStageUnderneath;
static NSString *gFullScreenActivatedBundle; static NSHashTable *gCopies; static const void *kStageClosingKey = &kStageClosingKey;
static NSMutableArray<NSString *> *gLetGo; static int gGate, gSaves, gKept, gRaised;   // (who was told to let the keyboard go, but for whom; ...)
static NSString *DMStageBundle(UIView *v) { return v.app; }
static UIView *DMStageForBundle(NSString *b) { for (UIView *v in gRow) if ([v.app isEqualToString:b]) return v; return nil; }
static BOOL DMStageMinimized(UIView *v) { return v.minimized; }
static UIView *DMTopStage(void) { for (UIView *v in gRow.reverseObjectEnumerator) if (!v.hidden && !v.minimized) return v; return nil; }
static BOOL DMWindowPinSkipped(void) { return gSkipped; }
static NSString *DMPinKeyForEngineStage(UIView *v) { return v.nameless ? nil : v.app; }
static void DMWindowPinSave(void) { gSaves++; }
static void DMWindowPinKeepStagesOnTop(void) {
    [gRow sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(UIView *a, UIView *b) { int x = MSBDPinRank(&gWindowPinState, a.app.UTF8String), y = MSBDPinRank(&gWindowPinState, b.app.UTF8String); return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame; }];
}
static void DMWindowPinNoteStageRaised(UIView *stage); static UIView *DMWindowPinActiveStage(UIView *top);
static void DMEngineRaise(UIView *v, NSString *why) { gRaised++; [gRow removeObjectIdenticalTo:v]; [gRow addObject:v]; DMWindowPinNoteStageRaised(v); }   // (statusbar/WindowFront.h)
static void DMKeepCoveredTouched(UIView *v) { gKept++; }
static BOOL DMIsZetsuWindow(UIView *v) { return NO; }
static void DMApplyWindowLevel(void) {}
static void DMResignWindowedKeyboards(NSString *but) { [gLetGo addObject:but ?: @"-"]; }
static void DMKeyboardFocusBehindWindows(void) { gGate++; }
static SBApplication *DMFrontApp(void) { return nil; }
#include "pt-real.inc"

static int fails; static void ok(BOOL c, const char *w) { printf("%s  %s\n", c ? "PASS" : "FAIL", w); if (!c) fails++; }
static NSString *Active(void) { return DMWindowPinActiveStage(DMTopStage()).app; }
static void Touch(NSString *app) { [gLetGo removeAllObjects]; gGate = gKept = gRaised = gSaves = 0; DMRaiseStageForBundle(app); }
static void Fresh(NSArray<NSString *> *apps, NSArray<NSString *> *pins) {
    gRow = [NSMutableArray array]; gLetGo = [NSMutableArray array]; gPinActiveStageUnderneath = nil; MSBDPinInit(&gWindowPinState); gSkipped = NO;
    for (NSString *a in apps) { UIView *v = [UIView new]; v.app = a; v.alpha = 1; v.window = v; [gRow addObject:v]; }
    for (NSString *p in pins) MSBDPinAdd(&gWindowPinState, p.UTF8String, 0, -1);
    DMWindowPinKeepStagesOnTop();
}
int main(void) { @autoreleasepool {
    Fresh(@[@"Notes", @"Calculator"], @[@"Calculator"]);
    ok([Active() isEqual:@"Calculator"], "a pinned window alone in use: the menu bar is its");
    Touch(@"Notes"); ok([DMTopStage().app isEqual:@"Calculator"] && [Active() isEqual:@"Notes"], "another window touched: the pinned one stays on top, the menu bar is the other one's");
    Touch(@"Calculator"); ok([Active() isEqual:@"Calculator"], "the pinned one touched again: the menu bar is its again");
    ok(gLetGo.count == 1 && [gLetGo[0] isEqual:@"Calculator"] && gGate == 1, "  ... the other window lets the keyboard go, the pinned one may take it");
    ok(gRaised == 0 && [DMTopStage().app isEqual:@"Calculator"], "  ... and nothing is raised: it is on top already");
    ok(gKept == 1, "  ... Keep Covered Windows in Front hears of the touch as before");
    Touch(@"Calculator"); ok(!gLetGo.count && !gGate && !gSaves && gKept == 1, "touched once more: nothing more is asked of anybody");
    Touch(@"Notes"); Touch(@"Calculator"); Touch(@"Notes"); ok([Active() isEqual:@"Notes"] && [DMTopStage().app isEqual:@"Calculator"], "to and fro: always the one touched last");
    gRow[0].minimized = YES; ok([Active() isEqual:@"Calculator"], "the other one minimized: the pinned one's"); Touch(@"Calculator"); ok(!gLetGo.count && !gSaves, "  ... touched then: nothing to give back");
    Fresh(@[@"Notes", @"Calculator", @"Clock"], @[@"Calculator", @"Clock"]);
    Touch(@"Notes"); Touch(@"Clock"); ok([Active() isEqual:@"Clock"] && gRaised == 0, "two pinned: the upper one touched has the menu bar");
    Touch(@"Notes"); Touch(@"Calculator"); ok([Active() isEqual:@"Calculator"] && gRaised == 1 && [DMTopStage().app isEqual:@"Calculator"], "  ... the lower one comes up as before");
    Fresh(@[@"Notes", @"Calculator"], @[]);
    Touch(@"Calculator"); ok(!gLetGo.count && !gGate && !gSaves && !gRaised && gKept == 1, "nothing pinned: the front window touched is as before"); Touch(@"Notes"); ok([Active() isEqual:@"Notes"] && gRaised == 1, "  ... and one behind comes to the front");
    Fresh(@[@"Notes", @"Calculator"], @[@"Calculator"]); Touch(@"Notes"); gSkipped = YES; Touch(@"Calculator"); ok(!gLetGo.count && !gGate, "Pin Window off after a crash: as with nothing pinned");
    Fresh(@[@"Notes", @"Calculator"], @[@"Calculator"]); Touch(@"Notes"); objc_setAssociatedObject(DMStageForBundle(@"Calculator"), kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN); Touch(@"Calculator"); ok(!gLetGo.count, "a window that is closing takes nothing");
    printf("%d failed\n", fails); return fails ? 1 : 0;
} }
