// test-sidebarcover18.m: what one sees in Settings' detail column on iPadOS 18 while one page of ours takes the place of another (1098, KT 29 Dec 2026:
// General flashed in between). Built and run by tools/test-sidebarcover18.sh: the way a row's page goes into the column (-ask:, -serve:, -settle:, -cover:for: and
// what they call) is pasted from SidebarRows18.x as written and runs here on stand-ins for UIKit and for SwiftUI's navigation, on a clock of the test's own:
//  - every block of the main queue is a turn; after a turn (or after all that were due, both ways are run) the screen is committed: the column's top page is
//    put on screen, which takes the time the page needs to build its rows, and only then the glass changes. What the glass showed, and when, is kept;
//  - SwiftUI's record of the column, as tools/test-appsizestack.m has it (measured on 18.5 and on the Mac's SwiftUI, 1.8.8): a push puts the page into a host of
//    its own at once and the host into UIKit's stack a turn later; a pop is out of UIKit's stack at once, and the record takes it in after the page below has
//    appeared, taking the pages past that count out of their hosts. A push before that leaves empty hosts.
// "seen" is the row of pictures on the glass (the picture over the column counts as what it shows). Counted at 60 pictures a second too. Exit 0 when all is right.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <float.h>

static int fails = 0, checks = 0;
static void ok(BOOL c, NSString *what) { checks++; if (!c) { fails++; printf("FAIL %s\n", what.UTF8String); } }

// ---- the clock and the main queue ----
static double gNow;
@interface VBlock : NSObject
@property (nonatomic) double due;
@property (nonatomic) NSUInteger seq;
@property (nonatomic, copy) void (^run)(void);
@end
@implementation VBlock
@end
static NSMutableArray<VBlock *> *gQueue;
static NSUInteger gSeq;
static void VAfter(double s, void (^b)(void)) { VBlock *v = [VBlock new]; v.due = gNow + s; v.seq = ++gSeq; v.run = b; [gQueue addObject:v]; }
#define dispatch_async(q, ...) VAfter(0, __VA_ARGS__)
#define dispatch_after(t, q, ...) VAfter(t, __VA_ARGS__)
#define dispatch_time(base, ns) ((double)(ns) / 1e9)
#define CFAbsoluteTimeGetCurrent() (gNow)

// ---- UIKit ----
@interface CALayer : NSObject
@property (nonatomic) CGFloat zPosition;
@end
@implementation CALayer
@end
@interface UIView : NSObject
@property (nonatomic, strong) id window;
@property (nonatomic) CGRect frame, bounds;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic, strong) NSMutableArray<UIView *> *subviews;
@property (nonatomic, strong) CALayer *layer;
@property (nonatomic) BOOL userInteractionEnabled, accessibilityElementsHidden;
@property (nonatomic, copy) NSString *shows;   // (a picture: what it shows)
- (void)addSubview:(UIView *)v;
- (void)removeFromSuperview;
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after;
+ (void)performWithoutAnimation:(void (^)(void))b;
@end
static NSString *gGlass = @"";       // (what the column shows on the glass now)
static int gPictures;                // (pictures taken of it)
static BOOL gNoPicture;              // (UIKit gives none)
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _subviews = [NSMutableArray array]; _layer = [CALayer new]; } return self; }
- (void)setFrame:(CGRect)f { _frame = f; _bounds = CGRectMake(0, 0, f.size.width, f.size.height); }
- (void)addSubview:(UIView *)v { [v removeFromSuperview]; v.superview = self; [_subviews addObject:v]; }
- (void)removeFromSuperview { UIView *s = _superview; _superview = nil; [s.subviews removeObjectIdenticalTo:self]; }
- (UIView *)snapshotViewAfterScreenUpdates:(BOOL)after {
    ok(!after, @"the picture is what the screen shows, with nothing laid out for it");
    if (gNoPicture) return nil;
    gPictures++;
    UIView *p = [UIView new]; p.shows = gGlass; return p;
}
+ (void)performWithoutAnimation:(void (^)(void))b { b(); }
@end
@class UINavigationController;
@interface UIViewController : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) double cost;                                    // (s it needs to build its rows when it first comes on screen)
@property (nonatomic) double flat;                                    // (s its view has no height yet once it is on screen)
@property (nonatomic) int emptyFor;                                   // (a host: commits in which SwiftUI has not put its page into it yet)
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, strong) NSMutableArray<UIViewController *> *kids;
@property (nonatomic, strong) UIView *view;
@property (nonatomic, readonly) UIView *viewIfLoaded;
@property (nonatomic, readonly) UINavigationController *navigationController;
@property (nonatomic, readonly) id transitionCoordinator;
- (NSArray<UIViewController *> *)childViewControllers;
@end
@implementation UIViewController
- (instancetype)init { if ((self = [super init])) { _kids = [NSMutableArray array]; _view = [UIView new]; _view.frame = CGRectMake(0, 0, 700, 1000); } return self; }
- (UIView *)viewIfLoaded { return _view; }
- (NSArray<UIViewController *> *)childViewControllers { return [_kids copy]; }
- (UINavigationController *)navigationController {
    for (UIViewController *p = self.parentViewController; p; p = p.parentViewController) if ([p isKindOfClass:NSClassFromString(@"UINavigationController")]) return (UINavigationController *)p;
    return nil;
}
- (id)transitionCoordinator { return self.parentViewController.transitionCoordinator; }
@end
static UIViewController *Page(NSString *name, double cost) { UIViewController *p = [UIViewController new]; p.name = name; p.cost = cost; return p; }
@interface UINavigationController : UIViewController
@property (nonatomic, strong) NSArray<UIViewController *> *viewControllers;                // (the hosts)
@property (nonatomic, strong) NSMutableArray<UIViewController *> *record, *recordHosts;    // (SwiftUI's own)
@property (nonatomic, strong) UIViewController *shown;                                     // (the host on screen)
@property (nonatomic) NSInteger popped;                                                    // (pages left by a pop the record has not taken in; -1: none)
@property (nonatomic) BOOL lost;                                                           // (a push SwiftUI never carries out)
@property (nonatomic, strong) NSMutableArray<NSString *> *calls;
@property (nonatomic, strong) NSMutableArray *held;
@property (nonatomic, strong) id moving;
@property (nonatomic) int age;                                                             // (SwiftUI's own changes so far: a push from before one is void)
- (void)pushViewController:(UIViewController *)page animated:(BOOL)animated;
- (NSArray *)popToViewController:(UIViewController *)host animated:(BOOL)animated;
- (void)commit;
@end
static int gHostTurns, gEmpty;   // (turns more, 12 ms apart, until a pushed host is in the stack; commits until SwiftUI has the page in it)
@implementation UINavigationController
- (instancetype)init { if ((self = [super init])) { _viewControllers = @[]; _record = [NSMutableArray array]; _recordHosts = [NSMutableArray array]; _calls = [NSMutableArray array]; _held = [NSMutableArray array]; _popped = -1; self.view.window = @1; } return self; }
- (id)transitionCoordinator { return _moving; }
- (UIViewController *)host:(UIViewController *)page { UIViewController *h = [UIViewController new]; [h.kids addObject:page]; page.parentViewController = h; h.emptyFor = gEmpty; return h; }
- (void)setHosts:(NSArray *)hosts { for (UIViewController *h in hosts) h.parentViewController = self; self.viewControllers = hosts; }
- (void)later:(int)turns hosts:(NSArray *)hosts age:(int)age { __weak UINavigationController *w = self; VAfter(turns < gHostTurns ? 0.012 : 0, ^{ if (w.age != age) return; if (turns > 0) [w later:turns - 1 hosts:hosts age:age]; else [w setHosts:hosts]; }); }
- (void)pushViewController:(UIViewController *)page animated:(BOOL)animated {
    [_calls addObject:[NSString stringWithFormat:@"push%@ %@", animated ? @" sliding" : @"", page.name]];
    if (_lost) { [_held addObject:page]; return; }   // (SwiftUI has it, and never shows it)
    [_record addObject:page]; [_recordHosts addObject:[self host:page]];
    [self later:gHostTurns hosts:[_recordHosts copy] age:_age];
}
- (NSArray *)popToViewController:(UIViewController *)host animated:(BOOL)animated {
    NSUInteger i = [self.viewControllers indexOfObjectIdenticalTo:host];
    [_calls addObject:[NSString stringWithFormat:@"pop to %@", host.kids.firstObject.name]];
    if (i == NSNotFound) return nil;
    self.viewControllers = [self.viewControllers subarrayWithRange:NSMakeRange(0, i + 1)];
    _popped = (NSInteger)i + 1;
    return @[];
}
// SwiftUI's own change: the column's stack is these pages now (a row of Apple's, a link)
- (void)start:(NSArray<UIViewController *> *)pages {
    [_record removeAllObjects]; [_recordHosts removeAllObjects]; _popped = -1; _age++;
    for (UIViewController *p in pages) { [_record addObject:p]; [_recordHosts addObject:[self host:p]]; _recordHosts.lastObject.emptyFor = 0; }
    [self setHosts:[_recordHosts copy]];
}
static void InWindow(UIViewController *host, BOOL on) { host.view.window = on ? @1 : nil; for (UIViewController *k in host.kids) k.view.window = on && host.emptyFor <= 0 ? @1 : nil; }
- (void)commit {
    UIViewController *top = self.viewControllers.lastObject;
    if (top != _shown || top.emptyFor > 0) {
        if (top != _shown) InWindow(_shown, NO);
        else top.emptyFor--;
        _shown = top;
        InWindow(top, YES);
        UIViewController *page = top.kids.firstObject;
        if (page.view.window && page.flat > 0) { double s = page.flat; page.flat = 0; page.view.frame = CGRectMake(0, 0, 700, 0); VAfter(s, ^{ page.view.frame = CGRectMake(0, 0, 700, 1000); }); }
        if (page.view.window) { gNow += page.cost; page.cost = 0; }   // (its rows are built while the glass still shows what it did)
        else VAfter(0.02, ^{});   // (SwiftUI goes on with it in a moment)
        if (_popped >= 0) {   // (appeared: SwiftUI's record takes the pop in)
            while ((NSInteger)_record.count > _popped) { UIViewController *p = _record.lastObject; [p.parentViewController.kids removeAllObjects]; p.parentViewController = nil; p.view.window = nil; [_record removeLastObject]; [_recordHosts removeLastObject]; }
            _popped = -1;
        }
    }
}
- (NSString *)looks {
    UIView *over = nil;
    for (UIView *v in self.view.subviews) if (v.shows) over = v;
    if (over) return over.shows;
    UIViewController *page = _shown.kids.firstObject;
    return !page.view.window ? @"(empty)" : page.view.bounds.size.height < 1 ? @"(flat)" : page.name;
}
@end

// ---- the glass: what it showed and since when ----
static UINavigationController *gNav;
static NSMutableArray<NSArray *> *gFilm;   // ([since, what])
static BOOL gEachTurn = YES;               // (a commit after every turn; else after all blocks that were due)
static void Commit(void) {
    [gNav commit];
    NSString *now = [gNav looks];
    if (![now isEqualToString:gGlass]) { gGlass = now; [gFilm addObject:@[@(gNow), now]]; }
}
static void RunFor(double s) {
    double end = gNow + s;
    for (;;) {
        VBlock *next = nil;
        for (VBlock *v in gQueue) if (!next || v.due < next.due || (v.due == next.due && v.seq < next.seq)) next = v;
        if (!next || next.due > end) break;
        if (next.due > gNow) gNow = next.due;
        double due = gNow; NSUInteger until = gSeq;
        do {
            [gQueue removeObjectIdenticalTo:next];
            gNow += 0.0002;
            next.run();
            next = nil;
            if (!gEachTurn) for (VBlock *v in gQueue) if (v.due <= due && v.seq <= until && (!next || v.seq < next.seq)) next = v;
        } while (next);
        Commit();
    }
    if (gNow < end) gNow = end;
}
static NSString *Seen(void) { NSMutableArray *a = [NSMutableArray array]; for (NSArray *f in gFilm) [a addObject:f[1]]; return [a componentsJoinedByString:@" > "]; }
// Pictures of a film at 60 a second that show `what` (each picture is what the glass shows at its time)
static int Pictures(NSString *what) {
    int n = 0;
    for (NSUInteger i = 0; i < gFilm.count; i++) if ([gFilm[i][1] isEqualToString:what]) {
        double from = [gFilm[i][0] doubleValue], to = i + 1 < gFilm.count ? [gFilm[i + 1][0] doubleValue] : gNow;
        n += (int)(floor(to * 60) - floor(from * 60));
    }
    return n;
}

// ---- Settings' and the file's own, as far as the pasted methods ask ----
@interface PSSpecifier : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) double cost;
@end
@implementation PSSpecifier
@end
#import "SidebarRows18.h"
#import "MSBSettingsStack.h"
static const void *kSRPage = &kSRPage;
static NSMutableArray<NSString *> *gLog;
static void SRLog(NSString *line) { [gLog addObject:line]; }
@interface MSBDSR18Visit : NSObject
@property (nonatomic, copy) NSString *row;
@property (nonatomic, weak) UIViewController *page;
@property (nonatomic, weak) UINavigationController *nav;
@property (nonatomic) double began;
@property (nonatomic) BOOL settled, oneColumn;
@property (nonatomic, strong) NSIndexPath *lent;
@end
@implementation MSBDSR18Visit
@end
@interface MSBDSR18Sidebar : NSObject
@property (nonatomic, strong) MSBDSR18Visit *visit;
@property (nonatomic, weak) UIViewController *leaving;
@property (nonatomic) NSUInteger asks;
@property (nonatomic) BOOL two;
@property (nonatomic, strong) UIView *cover;
@property (nonatomic, weak) UIViewController *coverFor;
@property (nonatomic) NSUInteger coverSeries;
@property (nonatomic) BOOL coverWaits;
@property (nonatomic) double coverAt;
- (void)cover:(UINavigationController *)nav for:(UIViewController *)page;
- (void)uncover:(NSString *)why;
@end
static MSBDSR18Sidebar *gSR;
static double gFlat;   // (s a page of ours has no height yet when it comes on screen)
static NSString *gHandsOn; static double gHandedAt; static int gTurnsThen;   // (the page of ours that takes the rest of a link further, to a page of its own; when it did)
@interface PSListController : UIViewController
- (void)handleURL:(NSDictionary *)link withCompletion:(id)done;
@end
@implementation PSListController
- (void)handleURL:(NSDictionary *)link withCompletion:(id)done { if (![link[@"path"] length]) return; gHandedAt = gNow; gHostTurns = gTurnsThen; [self.navigationController pushViewController:Page(link[@"path"], 0.02) animated:NO]; }
@end
__attribute__((unused)) static int gSRLive = 1;
#include "sidebarcover-fns.inc"
@implementation MSBDSR18Sidebar
- (BOOL)twoColumns { return _two; }
- (UINavigationController *)pageNav { return gNav; }
- (void)syncHighlight {}
- (void)dress:(MSBDSR18Visit *)v {}
- (void)endVisit:(MSBDSR18Visit *)v back:(BOOL)back { if (v && v == self.visit) self.visit = nil; }
- (UIViewController *)pageFor:(PSSpecifier *)row over:(UINavigationController *)nav {
    UIViewController *p = [gHandsOn isEqualToString:row.identifier] ? [PSListController new] : [UIViewController new];
    p.flat = gFlat; p.name = row.identifier; p.cost = row.cost;
    objc_setAssociatedObject(p, kSRPage, row.identifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return p;
}
#include "sidebarcover-methods.inc"
@end
#include "sidebarcover-late.inc"

// ---- the rows ----
static PSSpecifier *Row(NSString *name, double cost) { PSSpecifier *s = [PSSpecifier new]; s.identifier = name; s.cost = cost; return s; }
static NSString *gWay = @"";
static void Fresh(NSArray<UIViewController *> *pages) {
    gQueue = [NSMutableArray array]; gFilm = [NSMutableArray array]; gLog = [NSMutableArray array]; gPictures = 0; gNoPicture = NO; gNow += 10; gGlass = @""; gFlat = 0;
    gNav = [UINavigationController new];
    gSR = [MSBDSR18Sidebar new]; gSR.two = YES;
    [gNav start:pages];
    Commit();
}
static void Tap(NSString *name, double cost) { PSSpecifier *r = Row(name, cost); VAfter(0, ^{ [gSR ask:r rest:nil link:nil under:nil else:nil]; }); }
static void AppleTap(NSString *name) { VAfter(0, ^{ [gSR appleRowTapped]; VAfter(0, ^{ [gNav start:@[Page(name, 0.03)]]; }); }); }
static void FilmFromHere(void) { [gFilm removeAllObjects]; [gFilm addObject:@[@(gNow), gGlass]]; }
// The column at the end: these pages, each in a host of its own, SwiftUI's record the same, nothing over it
static void AtEnd(NSString *want, NSString *what) {
    NSMutableArray *a = [NSMutableArray array], *b = [NSMutableArray array];
    for (UIViewController *h in gNav.viewControllers) [a addObject:h.kids.firstObject.name ?: @"(empty)"];
    for (UIViewController *p in gNav.record) [b addObject:p.name];
    ok([[a componentsJoinedByString:@", "] isEqualToString:want] && [a isEqualToArray:b], [NSString stringWithFormat:@"%@%@: the column ends with %@ (it has %@; SwiftUI's record %@)", what, gWay, want, [a componentsJoinedByString:@", "], [b componentsJoinedByString:@", "]]);
    ok(!gNav.view.subviews.count && !gSR.cover, [NSString stringWithFormat:@"%@%@: no picture left over the column", what, gWay]);
}
static void See(NSString *want, NSString *what) {
    NSString *seen = Seen();
    ok([seen isEqualToString:want], [NSString stringWithFormat:@"%@%@: seen %@ (wanted %@); General in %d pictures of 60 a second, an empty column in %d", what, gWay, seen, want, Pictures(@"General"), Pictures(@"(empty)")]);
}
static int gWorst;

static void Rows(void) {
    // ours to ours: Status Bar to Optimize Performance, as KT did it, and three more
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.09); RunFor(2);
    See(gEmpty ? @"General > (empty) > Status Bar" : @"General > Status Bar", @"Apple's page to ours");   // (an empty host for a moment is SwiftUI's own way there: nothing between two pages of ours)
    ok(gPictures == 0, [NSString stringWithFormat:@"Apple's page to ours%@: nothing between the two, no picture taken", gWay]);
    FilmFromHere();
    double asked = gNow;
    Tap(@"Optimize Performance", 0.12); RunFor(2);
    gWorst = MAX(gWorst, Pictures(@"General") + Pictures(@"(empty)"));
    See(@"Status Bar > Optimize Performance", @"ours to ours");
    double took = [gFilm.lastObject[0] doubleValue] - asked, own = 0.12 + gHostTurns * 0.012 + gEmpty * 0.02;
    ok(took < own + 0.03, [NSString stringWithFormat:@"ours to ours%@: the next page is on the glass after %.0f ms, its own way takes %.0f", gWay, took * 1000, own * 1000]);
    AtEnd(@"General, Optimize Performance", @"ours to ours");
    Tap(@"Dock", 0.05); RunFor(2); Tap(@"Lock Screen", 0.2); RunFor(2); Tap(@"Status Bar", 0); RunFor(2);
    See(@"Status Bar > Optimize Performance > Dock > Lock Screen > Status Bar", @"five of ours in a row");
    AtEnd(@"General, Status Bar", @"five of ours in a row");
    // a page opened from ours, then another row
    [gNav pushViewController:Page(@"Status Bar Style", 0.02) animated:NO]; RunFor(1); FilmFromHere();
    Tap(@"Desktop", 0.06); RunFor(2);
    See(@"Status Bar Style > Desktop", @"a page inside ours to another of ours");
    AtEnd(@"General, Desktop", @"a page inside ours to another of ours");
    // two pages of Apple's below
    Fresh(@[Page(@"General", 0), Page(@"About", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); Tap(@"Dock", 0.05); RunFor(2);
    See(@"Status Bar > Dock", @"ours to ours over a page inside General");
    AtEnd(@"General, About, Dock", @"ours to ours over a page inside General");
    // tapped fast: never General, the last one wins
    for (NSNumber *gap in @[@0.004, @0.03, @0.1, @0.17]) {
        Fresh(@[Page(@"General", 0)]);
        Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere();
        Tap(@"Dock", 0.05); RunFor(gap.doubleValue); Tap(@"Lock Screen", 0.05); RunFor(gap.doubleValue); Tap(@"Desktop", 0.05); RunFor(4);
        ok(!Pictures(@"General") && ![Seen() containsString:@"General"] && ![Seen() containsString:@"empty"] && [Seen() hasSuffix:@"> Desktop"], [NSString stringWithFormat:@"three rows tapped %.0f ms apart%@: %@", gap.doubleValue * 1000, gWay, Seen()]);
        AtEnd(@"General, Desktop", @"three rows tapped fast");
    }
    // Apple's row: as before, nothing of ours over the column
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); int before = gPictures;
    AppleTap(@"Wi-Fi"); RunFor(2);
    See(@"Status Bar > Wi-Fi", @"ours to Apple's");
    AtEnd(@"Wi-Fi", @"ours to Apple's");
    ok(gPictures == before, [NSString stringWithFormat:@"ours to Apple's%@: no picture taken", gWay]);
    // Apple's row tapped while the next page of ours is on its way
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); Tap(@"Dock", 0.05); RunFor(0.0005); AppleTap(@"Wi-Fi"); RunFor(3);
    ok([gGlass isEqualToString:@"Wi-Fi"], [NSString stringWithFormat:@"Apple's row right after ours%@: Apple's page at the end (%@)", gWay, Seen()]);
    ok(!gNav.view.subviews.count, [NSString stringWithFormat:@"Apple's row right after ours%@: no picture left over it", gWay]);
    // one column: the page slides in as before
    Fresh(@[Page(@"Settings", 0), Page(@"General", 0)]);
    gSR.two = NO; Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); Tap(@"Dock", 0.05); RunFor(2);
    ok(gPictures == 0 && [gNav.calls containsObject:@"push sliding Dock"], [NSString stringWithFormat:@"one column%@: as before, no picture, the page slides in", gWay]);
    // the page never comes: the picture goes by itself, soon
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); gNav.lost = YES; double at = gNow;
    Tap(@"Dock", 0.05); RunFor(4);
    double gone = [gFilm.lastObject[0] doubleValue] - at;
    ok(!gNav.view.subviews.count && [gGlass isEqualToString:@"General"] && gone < 1.5, [NSString stringWithFormat:@"a page that never comes%@: the picture goes by itself after %.2f s (%@)", gWay, gone, Seen()]);
    // a link that goes on to a further page inside ours before a look has seen ours (1117, 8): the page comes on screen between two looks, just as the rest
    // of the link is due. So the time it comes at is swept, in steps of a turn of SwiftUI's
    double worst = 0; int general = 0, over = 0, wrong = 0, flat = 0, was = gHostTurns;
    for (int turns = was; turns <= was + 28; turns++) for (int c = 0; c < 3; c++) {
        Fresh(@[Page(@"General", 0)]);
        Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); gHandsOn = @"Dock"; gHandedAt = 0; gTurnsThen = was; gHostTurns = turns;
        PSSpecifier *dock = Row(@"Dock", (double[]){0.001, 0.005, 0.02}[c]);
        VAfter(0, ^{ [gSR ask:dock rest:@"Stack Style" link:@{@"path": @"DOCK/Stack Style"} under:nil else:nil]; });
        RunFor(4); gHandsOn = nil; gHostTurns = was;
        worst = MAX(worst, gHandedAt > 0 ? [gFilm.lastObject[0] doubleValue] - gHandedAt : 9); general += Pictures(@"General"); over += (int)gNav.view.subviews.count; wrong += ![gGlass isEqualToString:@"Stack Style"];
    }
    ok(worst < 0.25 && !general && !over && !wrong, [NSString stringWithFormat:@"a link that goes on to a further page%@: on the glass %.2f s after the link went on at the latest, General in %d pictures, %d pictures left over the column, %d ended elsewhere", gWay, worst, general, over, wrong]);
    // a link without a rest: a page that is on screen before it has its height is not seen so, at whatever moment the end of the link reaches it
    for (int turns = was; turns <= was + 28; turns++) {
        Fresh(@[Page(@"General", 0)]);
        Tap(@"Status Bar", 0.05); RunFor(2); FilmFromHere(); gHostTurns = turns; gFlat = 0.05; gHandsOn = @"Dock";
        PSSpecifier *dock = Row(@"Dock", 0.02);
        VAfter(0, ^{ [gSR ask:dock rest:nil link:@{@"path": @"DOCK"} under:nil else:nil]; });
        RunFor(3); gHostTurns = was; gHandsOn = nil;
        flat += [Seen() containsString:@"flat"] || ![gGlass isEqualToString:@"Dock"];
    }
    ok(!flat, [NSString stringWithFormat:@"a page without its height yet%@: seen so in %d of 29 moments", gWay, flat]);
    // UIKit gives no picture: as before
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); gNoPicture = YES; Tap(@"Dock", 0.05); RunFor(2);
    AtEnd(@"General, Dock", @"no picture to be had");
    // the window gets another width meanwhile: the picture does not stay as it was
    Fresh(@[Page(@"General", 0)]);
    Tap(@"Status Bar", 0.05); RunFor(2); gNav.lost = YES; FilmFromHere(); at = gNow; Tap(@"Dock", 0.05); RunFor(0.05); gNav.view.frame = CGRectMake(0, 0, 500, 1000); RunFor(0.05);
    ok(!gNav.view.subviews.count, [NSString stringWithFormat:@"the column gets another width%@: the picture goes at once", gWay]);
}
int main(void) { @autoreleasepool {
    for (int each = 1; each >= 0; each--) for (int turns = 0; turns <= 3; turns += 3) for (int empty = 0; empty <= 2; empty += 2) {
        gEachTurn = each; gHostTurns = turns; gEmpty = empty;
        gWay = [NSString stringWithFormat:@" [%@, host %d turns late, empty for %d]", each ? @"a commit a turn" : @"commits together", turns, empty];
        Rows();
    }
    printf("%d checks, %d failed; ours to ours: General or an empty column in %d pictures of 60 a second at most\n", checks, fails, gWorst);
    return fails ? 1 : 0;
} }
