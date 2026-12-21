// test-webappiconshown.m -- 291e (NF-1, 1.9.0 Web Apps): once the root tool has registered a web app with its new icon, SpringBoard reloads that
// app's picture itself (statusbar/MSBDWebAppDock.m WDShowNewIcon): the icon model's icon of the app and every icon the Dock's views show for it,
// each once, never another app's, never a method of another shape; the Dock's lists laid out again. The real functions are cut out of
// MSBDWebAppDock.m by tools/test-webappiconshown.sh (one-shown.inc) and run here on the Mac (Mac Catalyst UIKit) with stand-ins of
// SpringBoard's classes: SBIconView (a view with -icon), its icons (-applicationBundleID, -reloadIconImage) and the icon model.
// 291f: the note's handling (WDIconShown) with a stand-in of IconServices' per-app clear (_ISInvalidateCacheEntriesForBundleIdentifier): dropped
// first, off the main thread, then three passes; after the wait without it when it does not return; never twice; only the record's apps. The
// test's copy runs its waits 50 times faster (test-webappiconshown.sh).
// 307: the label pass (WDLabelViews: the app's icon views only, within its budget; -_updateLabel of the void shape only) and the name check
// once after the last pass (MSBDWebAppHomeNameCheck, a stand-in here).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <string.h>
#include <unistd.h>

static int fails = 0, checks = 0;
static NSMutableArray<NSString *> *gOrder;   // (what happened, in order: the clear's start and end, each reload)
static void Note(NSString *what) { @synchronized(gOrder) { [gOrder addObject:what]; } }
static void check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what.UTF8String); } }

// ---- stand-ins ----
@interface SBIconView : UIView
@property (nonatomic, strong) id icon;
@property (nonatomic) int labels;
@end
@implementation SBIconView
- (void)_updateLabel { self.labels++; }   // (307: the label set again from SpringBoard's name of the app)
@end
@interface TIcon : NSObject
@property (nonatomic, copy) NSString *applicationBundleID;
@property (nonatomic) int reloads;
@end
@implementation TIcon
- (void)reloadIconImage { self.reloads++; Note(@"reload"); }
@end
@interface TIconOtherShape : NSObject   // (a -reloadIconImage of another shape: never called)
@property (nonatomic, copy) NSString *applicationBundleID;
@property (nonatomic) int calls;
@end
@implementation TIconOtherShape
- (BOOL)reloadIconImage { self.calls++; return YES; }
@end
@interface TIconNoReload : NSObject
@property (nonatomic, copy) NSString *applicationBundleID;
@end
@implementation TIconNoReload
@end
@interface TList : UIView
@property (nonatomic) int layouts;
@end
@implementation TList
- (void)setNeedsLayout { self.layouts++; [super setNeedsLayout]; }
@end
@interface TModel : NSObject
@property (nonatomic, strong) NSDictionary<NSString *, id> *icons;
@end
@implementation TModel
- (id)applicationIconForBundleIdentifier:(NSString *)b { return self.icons[b]; }
@end

static NSMutableArray<NSString *> *gLog;
#define WDLog(...) [gLog addObject:[NSString stringWithFormat:__VA_ARGS__]]
static TModel *gModel;
static id WDIconModel(void) { return gModel; }
static NSSet<NSString *> *gOurs;
static BOOL MSBDWebAppIDIsOurs(NSString *b) { return [gOurs containsObject:b]; }
static NSArray<UIView *> *gWindows;
static NSArray<UIView *> *WDDockWindows(void) { return gWindows; }

// IconServices' per-app clear: a stand-in (where it runs, how long it takes, or none at all)
static BOOL gClearThere = YES;
static double gClearTakes = 0;
static void TestClear(NSString *b) {
    Note([NSString stringWithFormat:@"clear %@ main %d", b, [NSThread isMainThread]]);
    if (gClearTakes > 0) usleep((useconds_t)(gClearTakes * 1e6));
    Note(@"clear done");
}
static void *TestClearLookup(void) { return gClearThere ? (void *)TestClear : NULL; }
#define WDLAYERS(b, w) do { } while (0)
// 307: SpringBoard's name of the app (a log value only) and MSBDWebAppHome.m's name check after the last pass: stand-ins
static NSString *WDNameState(NSString *b) { (void)b; return @"name state"; }
static void MSBDWebAppHomeNameCheck(NSString *b, int tries) { Note([NSString stringWithFormat:@"namecheck %@ %d", b, tries]); }

#include "one-shown.inc"

static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSUInteger At(NSString *what) { @synchronized(gOrder) { return [gOrder indexOfObject:what]; } }
static NSUInteger Count(NSArray<NSString *> *a, NSString *part) { NSUInteger n = 0; for (NSString *l in a) if ([l containsString:part]) n++; return n; }
static NSString *Reloaded(NSArray<NSString *> *a) { for (NSString *l in a) if ([l containsString:@"icons reloaded"]) return l; return @"(none)"; }   // (331: the pass also says no SnowBoard)

static SBIconView *IV(id icon) { SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(0, 0, 60, 60)]; v.icon = icon; return v; }
static TIcon *Icon(NSString *b) { TIcon *i = [TIcon new]; i.applicationBundleID = b; return i; }

int main(void) {
    @autoreleasepool {
        NSString *A = @"local.webapp.00000000000000a1", *B = @"local.webapp.00000000000000b2", *C = @"com.apple.tips";
        gOurs = [NSSet setWithObjects:A, B, nil];
        gLog = [NSMutableArray array];
        TIcon *modelA = Icon(A), *recentsA = Icon(A), *modelB = Icon(B), *tips = Icon(C);
        gModel = [TModel new];
        gModel.icons = @{ A: modelA, B: modelB, C: tips };
        // the Dock: its platter, the user's icons (the model's icon of A) and the recents (an icon of A of their own, in two views, and Tips)
        UIView *win = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1000, 100)];
        TList *platter = [[TList alloc] initWithFrame:win.bounds], *user = [[TList alloc] initWithFrame:win.bounds], *recents = [[TList alloc] initWithFrame:win.bounds];
        [win addSubview:platter]; [platter addSubview:user]; [platter addSubview:recents];
        [user addSubview:IV(modelA)]; [user addSubview:IV(modelB)];
        [recents addSubview:IV(recentsA)]; [recents addSubview:IV(recentsA)]; [recents addSubview:IV(tips)];
        UIView *other = [[UIView alloc] initWithFrame:win.bounds];   // (a window that is not the Dock's: never walked)
        TIcon *elsewhereA = Icon(A);
        [other addSubview:IV(elsewhereA)];
        gWindows = @[win];

        WDShowNewIcon(A, 0);
        check(modelA.reloads == 1, [NSString stringWithFormat:@"the icon model's icon of the app reloaded once (%d)", modelA.reloads]);
        check(recentsA.reloads == 1, [NSString stringWithFormat:@"the Dock's own icon of the app (two views) reloaded once (%d)", recentsA.reloads]);
        check(modelB.reloads == 0 && tips.reloads == 0, @"another app's icons left alone");
        check(elsewhereA.reloads == 0, @"views outside the Dock's windows not walked");
        check(user.layouts >= 1 && recents.layouts >= 1 && platter.layouts >= 1, [NSString stringWithFormat:@"the Dock's lists and their platter laid out again (%d %d %d)", user.layouts, recents.layouts, platter.layouts]);
        check(Count(gLog, @"icons reloaded") == 1 && [Reloaded(gLog) containsString:@"2 of 2 icons reloaded (1 from the icon model, 1 more in the Dock's views), 2 Dock lists laid out"], [NSString stringWithFormat:@"the log line (%@)", Reloaded(gLog)]);
        check(Count(gLog, @"no SnowBoard (pass 0)") == 1, @"without SnowBoard: the pass says so, nothing else");

        // not one of the record's apps: nothing at all
        [gLog removeAllObjects];
        WDShowNewIcon(@"local.webapp.00000000000000c3", 0);
        WDShowNewIcon(C, 0);
        check(tips.reloads == 0 && gLog.count == 0, @"an app not of the record: nothing reloaded, nothing logged");

        // the app not in the icon model (only in the Dock's recents): the Dock's icon still reloaded
        gModel.icons = @{ B: modelB };
        [gLog removeAllObjects];
        WDShowNewIcon(A, 1);
        check(recentsA.reloads == 2 && modelA.reloads == 2, @"not in the icon model: every icon the Dock's views show for it reloaded all the same");
        check(Count(gLog, @"icons reloaded") == 1 && [Reloaded(gLog) containsString:@"(pass 1): 2 of 2 icons reloaded (0 from the icon model, 2 more"], [NSString stringWithFormat:@"the log line (%@)", Reloaded(gLog)]);

        // icons of another shape: never called; without the method: not counted
        TIconOtherShape *odd = [TIconOtherShape new]; odd.applicationBundleID = B;
        TIconNoReload *none = [TIconNoReload new]; none.applicationBundleID = B;
        gModel.icons = @{ B: odd };
        [recents addSubview:IV(none)];
        [gLog removeAllObjects];
        WDShowNewIcon(B, 0);
        check(odd.calls == 0, [NSString stringWithFormat:@"a -reloadIconImage of another shape never called (%d)", odd.calls]);
        check(modelB.reloads == 1, [NSString stringWithFormat:@"the Dock's view of B (the old model icon) reloaded (%d)", modelB.reloads]);
        check(Count(gLog, @"icons reloaded") == 1 && [Reloaded(gLog) containsString:@"1 of 3 icons reloaded"], [NSString stringWithFormat:@"only the icon of the known shape counted (%@)", Reloaded(gLog)]);
        (void)other;

        // ---- 307: the label pass: every icon view of the app (nested, the Dock's two views of its recents icon too), never another app's;
        //      within the walk's budget; its label set again only through -_updateLabel of the void shape
        NSMutableArray<UIView *> *lv = [NSMutableArray array];
        int budget = 12000;
        WDLabelViews(win, A, lv, 0, &budget);
        BOOL onlyA = lv.count == 3;
        for (UIView *v in lv) if (![[(TIcon *)[(SBIconView *)v icon] applicationBundleID] isEqualToString:A]) onlyA = NO;
        check(onlyA, [NSString stringWithFormat:@"307: the label pass finds the app's 3 icon views, no other app's (%lu)", (unsigned long)lv.count]);
        NSMutableArray<UIView *> *lv2 = [NSMutableArray array];
        int small = 3;
        WDLabelViews(win, A, lv2, 0, &small);
        check(lv2.count < 3, [NSString stringWithFormat:@"307: the label pass stops at its budget (%lu views)", (unsigned long)lv2.count]);
        int set = 0;
        for (UIView *v in lv) if (WDVoidCall(v, NSSelectorFromString(@"_updateLabel"))) set++;
        check(set == 3 && ((SBIconView *)lv[0]).labels >= 1, [NSString stringWithFormat:@"307: each found view's label set again (%d)", set]);
        check(!WDVoidCall(odd, NSSelectorFromString(@"_updateLabel")), @"307: no -_updateLabel: nothing called");

        // ---- 291f: the note's handling ----
        TIcon *mA = Icon(A), *mB = Icon(B);
        gModel.icons = @{ A: mA, B: mB };
        gWindows = @[];
        gOrder = [NSMutableArray array];
        // a clear that returns at once: first, off the main thread; then three passes, once each
        [gLog removeAllObjects];
        WDIconShown(A);
        check(At(@"reload") == NSNotFound, @"no reload before the clear returned (at once)");
        Spin(0.5);
        check(gOrder.count >= 2 && [gOrder[0] isEqualToString:[NSString stringWithFormat:@"clear %@ main 0", A]], [NSString stringWithFormat:@"IconServices' clear first, for the app, off the main thread (%@)", gOrder.firstObject]);
        check(At(@"clear done") != NSNotFound && At(@"clear done") < At(@"reload"), @"the passes start after the clear returned");
        check(mA.reloads == 3 && mB.reloads == 0, [NSString stringWithFormat:@"three passes, the app only (%d %d)", mA.reloads, mB.reloads]);
        check(Count(gLog, @"IconServices' cached pictures of it dropped (") == 1 && Count(gLog, @"not dropped") == 0 && Count(gLog, @"its new icon shown (pass 2)") == 1,
              [NSString stringWithFormat:@"the log: dropped once, pass 2 ran (%@)", [gLog componentsJoinedByString:@" | "]]);
        check(Count(gOrder, [@"namecheck " stringByAppendingString:A]) == 1 && At([NSString stringWithFormat:@"namecheck %@ 0", A]) != NSNotFound
              && At([NSString stringWithFormat:@"namecheck %@ 0", A]) == gOrder.count - 1,
              [NSString stringWithFormat:@"307: the name check once, after the last pass (%@)", [gOrder componentsJoinedByString:@" "]]);
        // a clear that takes longer than the wait: the passes start without it, once (not again when it returns)
        [gOrder removeAllObjects]; [gLog removeAllObjects];
        gClearTakes = 0.3;
        WDIconShown(A);
        Spin(0.7);
        check(At(@"reload") != NSNotFound && At(@"reload") < At(@"clear done"), @"a slow clear: the passes started without it");
        check(mA.reloads == 6, [NSString stringWithFormat:@"a slow clear: three passes, not six (%d)", mA.reloads - 3]);
        check(Count(gLog, @"not dropped within 3 s") == 1 && Count(gLog, @"dropped (") == 0, [NSString stringWithFormat:@"a slow clear: logged once as not dropped (%@)", [gLog componentsJoinedByString:@" | "]]);
        gClearTakes = 0;
        // not one of the record's apps: no clear, nothing reloaded
        [gOrder removeAllObjects]; [gLog removeAllObjects];
        WDIconShown(C);
        WDIconShown(@"local.webapp.00000000000000c3");
        Spin(0.3);
        check(gOrder.count == 0 && gLog.count == 0, [NSString stringWithFormat:@"not of the record: no clear, no reload, no log (%@)", [gOrder componentsJoinedByString:@" "]]);
        // no per-app clear in this IconServices: the passes all the same
        gClearThere = NO;
        [gOrder removeAllObjects]; [gLog removeAllObjects];
        WDIconShown(B);
        Spin(0.4);
        check(mB.reloads == 3 && Count(gOrder, @"clear") == 0 && Count(gLog, @"not dropped (no per-app clear") == 1, [NSString stringWithFormat:@"no clear to call: three passes all the same (%d)", mB.reloads]);
    }
    printf("test-webappiconshown (run): %d checks, %d fail\n", checks, fails);
    return fails ? 1 : 0;
}
