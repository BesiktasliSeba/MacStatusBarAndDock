// test-sidebarsearch18.m: Settings' search on iPadOS 18 as a reader sees it (1229). Built and run by tools/test-sidebarsearch18.sh: SidebarRows18.x whole, as
// written, in UIKit itself (Mac Catalyst; the same file runs on an iPad), on a stand-in of Settings' own search page. What the stand-in does is read from
// Settings of 18.5 (22F76):
//  - over the sidebar lies ONE view for the state of the search (PrimarySettingsList's overlay): nothing; the suggestions, a list, before any text; the
//    results, a list; or "No Results", a text on the grouped background and no list;
//  - a letter alone changes nothing: the text waits until 0.5 s have gone by without another one, and the same text again is dropped. Then the question to
//    the index is made and the state with it, from the results there are: some: the results; none: "No Results" (so it says that until its index has answered);
//    the answer comes on another queue and is taken over on the next turn of the main one. An emptied field waits the same way (1233);
//  - the state is also made when the search is switched on or off, at once.
// Which of the seven words Apple finds, in English and in Chinese, is 1206's, seen on 18.5; how many results, and what single letters find, is made up.
// "sees": the texts nothing lies over, row by row, looked at 60 times a second.
// arguments: en | zh, then "seven" (1206's words), "all", "hits" (prints where every text stands while Apple has results), or one scene's name.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <CoreSpotlight/CoreSpotlight.h>
#import <stdlib.h>

static int fails = 0, checks = 0;
static void ok(BOOL c, NSString *what) { checks++; if (!c) { fails++; printf("FAIL %s\n", what.UTF8String); } }

// ---- what SidebarRows18.x asks of the rest of the tweak and of Settings ----
#import "SidebarRows18.x"
@interface PSSpecifier ()
@property (nonatomic, strong) NSMutableDictionary *props;
@property (nonatomic, copy) NSString *value;
@property (nonatomic) long long cellType;
@end
@implementation PSSpecifier
- (instancetype)init { if ((self = [super init])) _props = [NSMutableDictionary dictionary]; return self; }
- (id)propertyForKey:(NSString *)k { return _props[k]; }
- (void)setProperty:(id)v forKey:(NSString *)k { _props[k] = v; }
- (id)performGetter { return _cellType == 6 ? @NO : _value; }
- (void)performSetterWithValue:(id)v { (void)v; }
@end
@interface PSListController ()
@property (nonatomic, copy) NSString *of;
@end
static BOOL gHooked;
@implementation PSListController
- (void)viewDidDisappear:(BOOL)a { [super viewDidDisappear:a]; }
- (UIViewController *)controllerForSpecifier:(PSSpecifier *)sp { PSListController *p = [PSListController new]; p.of = sp.identifier; p.title = sp.name; return p; }
- (void)handleURL:(NSDictionary *)url withCompletion:(id)c { (void)url; (void)c; }
@end
NSDictionary<NSString *, NSString *> *MSBDSidebar18AppleRow(void) { return nil; }
BOOL MSBDSM18Start(void) { return NO; }
NSArray<NSArray<NSString *> *> *MSBDSM18Sections(void) { return nil; }
NSString *MSBDSM18Why(void) { return @"stand-in"; }
BOOL MSBDSH18Start(void (*h)(Class, SEL, id (^)(IMP *)), MSBDSH18Row (*w)(UICollectionViewLayout *)) { (void)h; (void)w; return NO; }
BOOL MSBDSH18Corners(void) { return NO; }
void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *old) {
    Method m = class_getInstanceMethod(c, s);
    *old = method_getImplementation(m);
    if (!class_addMethod(c, s, imp, method_getTypeEncoding(m))) method_setImplementation(m, imp);
    gHooked = YES;
}

// ---- Settings ----
static NSString *const kNone = @"No Results";
@interface StandSearch : UISearchController
@property (nonatomic) BOOL on;
@end
@implementation StandSearch
- (BOOL)isActive { return _on; }
- (void)setActive:(BOOL)a { _on = a; }
@end
@interface StandSplit : UISplitViewController
@property (nonatomic) BOOL one;
@property (nonatomic, strong) UINavigationController *list, *detail;
@end
@implementation StandSplit
- (BOOL)isCollapsed { return _one; }
- (UIViewController *)viewControllerForColumn:(UISplitViewControllerColumn)c { return c == UISplitViewControllerColumnSecondary ? (_one ? nil : _detail) : _list; }
@end
// A list of SwiftUI's, as far as we ask: rows of two texts, a compositional layout, the supplementary and the selection call.
@interface PrimarySettingsListItemIdentifier_StandIn : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, copy) NSArray<NSArray<NSString *> *> *rows;
@end
@implementation PrimarySettingsListItemIdentifier_StandIn
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv { (void)cv; return (NSInteger)_rows.count; }
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s { (void)cv; return (NSInteger)_rows[s].count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    UICollectionViewListCell *c = [cv dequeueReusableCellWithReuseIdentifier:@"a" forIndexPath:ip];
    NSArray *t = [_rows[ip.section][ip.item] componentsSeparatedByString:@"|"];
    UIListContentConfiguration *k = t.count > 1 ? [UIListContentConfiguration subtitleCellConfiguration] : [UIListContentConfiguration cellConfiguration];
    k.text = t[0]; if (t.count > 1) { k.secondaryText = t[1]; k.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(10, 16, 10, 16); }
    c.contentConfiguration = k;
    return c;
}
- (UICollectionReusableView *)collectionView:(UICollectionView *)cv viewForSupplementaryElementOfKind:(NSString *)k atIndexPath:(NSIndexPath *)ip { return [cv dequeueReusableSupplementaryViewOfKind:k withReuseIdentifier:@"b" forIndexPath:ip]; }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip { (void)cv; (void)ip; }
@end
@interface StandList : UICollectionView
@property (nonatomic, strong) PrimarySettingsListItemIdentifier_StandIn *keep;
@end
@implementation StandList
- (void)layoutSubviews { [super layoutSubviews]; }
@end
static StandList *List(NSArray *rows, BOOL plain, CGRect f) {
    UICollectionLayoutListConfiguration *lc = [[UICollectionLayoutListConfiguration alloc] initWithAppearance:plain ? UICollectionLayoutListAppearancePlain : UICollectionLayoutListAppearanceInsetGrouped];
    UICollectionViewCompositionalLayout *lay = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^(NSInteger s, id<NSCollectionLayoutEnvironment> env) { (void)s; return [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env]; } configuration:[UICollectionViewCompositionalLayoutConfiguration new]];
    StandList *cv = [[StandList alloc] initWithFrame:f collectionViewLayout:lay];
    cv.keep = [PrimarySettingsListItemIdentifier_StandIn new]; cv.keep.rows = rows;
    [cv registerClass:[UICollectionViewListCell class] forCellWithReuseIdentifier:@"a"];
    cv.dataSource = cv.keep; cv.delegate = cv.keep;
    cv.backgroundColor = UIColor.systemGroupedBackgroundColor;
    cv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    return cv;
}
typedef enum { NotSearching, ZeroKeyword, Searching, ShowResults, NoResults } State;   // (Settings' own names and order)
static BOOL gZh, gFade;
static double gAnswerAfter = 0.12;   // (s Settings' index takes)
static const double kWait = 0.5;     // (s without a letter until Settings asks it)
static BOOL gUnseen;                 // (its questions are none we can see)
static NSArray<NSString *> *AppleFinds(NSString *w) {   // (Web Apps 2 and Dock 3 as seen on 18.5; the other numbers made up)
    NSDictionary<NSString *, NSNumber *> *en = @{@"w": @14, @"we": @9, @"web": @4, @"web ": @4, @"web a": @2, @"web ap": @2, @"web app": @2, @"web apps": @2, @"d": @30, @"do": @12, @"doc": @5, @"dock": @3, @"a": @30, @"ap": @30, @"app": @30, @"apps": @30,
                                                 @"k": @20, @"ke": @12, @"key": @12, @"s": @30, @"si": @9, @"sir": @4, @"siri": @4};
    NSDictionary<NSString *, NSNumber *> *zh = @{@"a": @30, @"ap": @30, @"app": @30, @"apps": @30, @"k": @3, @"ke": @5, @"key": @5, @"s": @20, @"si": @5, @"sir": @4, @"siri": @4, @"d": @2, @"网": @3, @"网络": @3};
    NSInteger n = [(gZh ? zh : en)[w.lowercaseString] integerValue];
    NSMutableArray *out = [NSMutableArray array];
    for (NSInteger i = 1; i <= n; i++) [out addObject:[NSString stringWithFormat:@"Apple %@ %ld|Page", w, (long)i]];
    return out;
}
@interface Settings : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) StandSplit *split;
@property (nonatomic, strong) UIViewController *page;
@property (nonatomic, strong) StandSearch *search;
@property (nonatomic, strong) StandList *sidebar;
@property (nonatomic, strong) UIView *over;                 // (the view for the state)
@property (nonatomic) State shown;
@property (nonatomic, copy) NSString *query, *shownFor, *wanted;   // (query: the text the last question was for; wanted: the one in the field)
@property (nonatomic, copy) NSArray<NSString *> *results;
@property (nonatomic, strong) id current;
@property (nonatomic, strong) NSMutableArray<NSString *> *film;   // (what one saw, each once)
@property (nonatomic) CFAbsoluteTime filmStart;
@end
static Settings *S;
static NSArray<NSString *> *Seen(void);
@implementation Settings
- (State)state { return !_search.on ? NotSearching : _results.count ? ShowResults : _query.length ? NoResults : ZeroKeyword; }
- (void)render {   // (SwiftUI, a turn later)
    State s = self.state;
    if (s == _shown && s != NoResults && s != ShowResults) return;
    if (s == ShowResults && _shown == s) { StandList *l = (StandList *)_over; if (![l.keep.rows isEqual:@[_results]]) { l.keep.rows = @[_results]; [l reloadData]; } return; }
    if (s == NoResults && _shown == s) { if (![_shownFor isEqualToString:_query]) { ((UILabel *)_over.subviews.firstObject).text = [NSString stringWithFormat:@"%@ for “%@”", kNone, _query]; _shownFor = _query; } return; }
    UIView *was = _over;
    if (gFade && was) [UIView animateWithDuration:0.35 animations:^{ was.alpha = 0; } completion:^(BOOL f) { (void)f; [was removeFromSuperview]; }]; else [was removeFromSuperview];
    _over = nil; _shown = s;
    if (s == ZeroKeyword) _over = List(@[@[@"Suggestion 1", @"Suggestion 2"]], YES, _page.view.bounds);
    if (s == ShowResults) _over = List(@[_results], YES, _page.view.bounds);
    if (s == NoResults) {
        _over = [[UIView alloc] initWithFrame:_page.view.bounds]; _over.backgroundColor = UIColor.systemGroupedBackgroundColor; _over.autoresizingMask = _sidebar.autoresizingMask;
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(130, 360, 260, 60)]; l.text = [NSString stringWithFormat:@"%@ for “%@”", kNone, _query]; [_over addSubview:l]; _shownFor = _query;
    }
    if (_over) [_page.view addSubview:_over];
}
- (void)later { dispatch_async(dispatch_get_main_queue(), ^{ [self render]; }); }
- (void)start { _search.on = YES; [[NSNotificationCenter defaultCenter] postNotificationName:UITextFieldTextDidBeginEditingNotification object:_search.searchBar.searchTextField]; [self later]; }
- (void)type:(NSString *)t {   // (the whole text of the field now)
    if (!_search.on) [self start];
    _search.searchBar.text = t;
    [[NSNotificationCenter defaultCenter] postNotificationName:UITextFieldTextDidChangeNotification object:_search.searchBar.searchTextField];
    [self ask:t];
}
- (void)ask:(NSString *)t {
    _wanted = t;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(asked) object:nil];
    [self performSelector:@selector(asked) withObject:nil afterDelay:kWait];
}
- (void)asked {
    NSString *t = _wanted;
    if ([t isEqualToString:_query]) return;
    _query = t;
    if (!t.length) { _current = nil; _results = @[]; [self later]; return; }
    CSSearchQuery *q = [[NSClassFromString(@"CSSearchQuery") alloc] initWithQueryString:@"" attributes:nil];
    _current = q;
    __weak Settings *me = self;
    void (^done)(NSError *) = ^(NSError *e) { (void)e; dispatch_async(dispatch_get_main_queue(), ^{ if (me.current != q) return; me.results = AppleFinds(t); [me later]; }); };
    if (!gUnseen) ((void (*)(id, SEL, id))objc_msgSend)(q, @selector(setCompletionHandler:), done);
    [self later];
    if (gAnswerAfter < 60) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(gAnswerAfter * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ gUnseen ? done(nil) : q.completionHandler(nil); });
}
- (void)cancelSaidFirst:(BOOL)first {   // (first: the field says that it was left while the search still counts as on, its text in it)
    void (^say)(void) = ^{ [[NSNotificationCenter defaultCenter] postNotificationName:UITextFieldTextDidEndEditingNotification object:self.search.searchBar.searchTextField]; };
    if (first) say();
    _search.on = NO; _search.searchBar.text = @"";
    if (!first) say();
    [_sidebar setNeedsLayout];   // (the bar gets its title back, and the list another safe area)
    [self ask:@""]; [self later];
}
- (void)cancel { [self cancelSaidFirst:NO]; }
@end

// ---- what one sees ----
static void Paint(UIView *v, CGRect clip, NSMutableArray *out) {
    if (v.hidden || v.alpha < 0.05 || [v isKindOfClass:[UINavigationBar class]]) return;
    CGRect r = CGRectIntersection([v convertRect:v.bounds toView:nil], clip);
    if (v.clipsToBounds) clip = r;
    [out addObject:@[v, [NSValue valueWithCGRect:r]]];
    NSArray *subs = [v.subviews sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(UIView *a, UIView *b) { return [@(a.layer.zPosition) compare:@(b.layer.zPosition)]; }];
    for (UIView *s in subs) Paint(s, clip, out);
}
static NSArray<NSArray *> *Texts(void) {   // ([text, its frame] of every text in the list's column nothing lies over)
    NSMutableArray *all = [NSMutableArray array], *out = [NSMutableArray array];
    UIView *col = S.split.list.view;
    CGFloat top = S.sidebar.safeAreaInsets.top;
    CGRect clip = [col convertRect:CGRectMake(0, top, col.bounds.size.width, col.bounds.size.height - top) toView:nil];
    Paint(col, clip, all);
    for (NSUInteger i = 0; i < all.count; i++) {
        UILabel *l = all[i][0]; CGRect r = [all[i][1] CGRectValue];
        if (![l isKindOfClass:[UILabel class]] || !l.text.length || CGRectIsEmpty(r)) continue;
        CGPoint p = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
        BOOL free = YES;
        for (NSUInteger j = i + 1; free && j < all.count; j++) {
            UIView *o = all[j][0];
            if (CGRectContainsPoint([all[j][1] CGRectValue], p) && o.backgroundColor && CGColorGetAlpha([o.backgroundColor resolvedColorWithTraitCollection:o.traitCollection].CGColor) > 0.95 && o.alpha > 0.95) free = NO;
        }
        if (free) [out addObject:@[l.text, [NSValue valueWithCGRect:[l convertRect:l.bounds toView:nil]]]];
    }
    [out sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { CGRect x = [a[1] CGRectValue], y = [b[1] CGRectValue]; return fabs(x.origin.y - y.origin.y) > 1 ? [@(x.origin.y) compare:@(y.origin.y)] : [@(x.origin.x) compare:@(y.origin.x)]; }];
    return out;
}
static NSArray<NSString *> *Seen(void) { NSMutableArray *t = [NSMutableArray array]; for (NSArray *a in Texts()) [t addObject:a[0]]; return t; }
static NSUInteger Count(NSArray<NSString *> *seen, NSString *t) { NSUInteger n = 0; for (NSString *s in seen) n += [s isEqualToString:t]; return n; }
static NSString *kOurs = @"MacStatusBar&Dock";   // (the line under each of our results)
static BOOL Has(NSArray<NSString *> *seen, NSString *part) { for (NSString *s in seen) if ([s containsString:part]) return YES; return NO; }
static void Look(void) {
    NSArray *s = Seen();
    NSString *line = [s componentsJoinedByString:@" / "];
    if (![S.film.lastObject isEqualToString:line]) [S.film addObject:line];
}
static void Run(double s) {   // (the main loop, looked at 60 times a second)
    CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + s;
    while (CFAbsoluteTimeGetCurrent() < end) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.016]];
        [S.window layoutIfNeeded];
        Look();
    }
}
// (one taps the field first, and Settings' suggestions come; they are there for half a second more, and any list can be laid out again)
static void Type(NSString *w) { if (!S.search.on) { [S start]; Run(0.1); } NSString *had = S.search.searchBar.text ?: @""; for (NSUInteger i = [w hasPrefix:had] ? had.length + 1 : 1; i <= w.length; i++) { [S type:[w substringToIndex:i]]; [S.over setNeedsLayout]; Run(0.05); } }
static NSString *Name(NSString *en) { return TX(en); }
static PSSpecifier *Row(NSString *ident, NSString *en, NSString *value, BOOL sw) {
    PSSpecifier *p = [PSSpecifier new]; p.identifier = ident; p.name = Name(en); p.value = value; p.cellType = sw ? 6 : 2;
    if (![p.name isEqualToString:en]) TXKEEPNAME(p, en);
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
    [p setProperty:[r imageWithActions:^(UIGraphicsImageRendererContext *c) { [UIColor.systemBlueColor setFill]; [c fillRect:CGRectMake(0, 0, 29, 29)]; }] forKey:@"iconImage"];
    return p;
}
static NSArray<PSSpecifier *> *Rows(void) {   // (as our parts hand them over)
    static NSArray *all;
    if (!all) all = @[Row(@"SSH_TOGGLE", @"SSH", nil, YES), Row(@"HOMEBAR_TOGGLE", @"Home Bar", nil, YES), Row(@"MAC_POINTER", @"Pointer", nil, NO), Row(@"MAC_KEYBOARD", @"Keyboard", nil, NO), Row(MSBD_SR18_STATUS_BAR, @"Status Bar", Name(@"On"), NO),
        Row(@"MAC_DESKTOP", @"Desktop", nil, NO), Row(@"MAC_WINDOWS", @"Windows & Multitasking", nil, NO), Row(MSBD_SR18_DOCK, @"Dock", Name(@"On"), NO), Row(@"MAC_LOCK_SCREEN", @"Lock Screen", nil, NO),
        Row(@"MAC_OPTIMIZE_PERFORMANCE", @"Optimize Performance", nil, NO), Row(@"MAC_WEB_APPS", @"Web Apps", nil, NO)];
    return all;
}
static void Open(BOOL one) {
    S = [Settings new]; S.film = [NSMutableArray array]; S.results = @[]; S.query = S.wanted = @"";
    S.window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1180, 820)];
    S.split = [[StandSplit alloc] initWithStyle:UISplitViewControllerStyleDoubleColumn]; S.split.one = one;
    S.page = [UIViewController new];
    S.search = [[StandSearch alloc] initWithSearchResultsController:nil];
    S.page.navigationItem.searchController = S.search; S.page.navigationItem.hidesSearchBarWhenScrolling = NO;
    S.split.list = [[UINavigationController alloc] initWithRootViewController:S.page];
    UIViewController *general = [UIViewController new]; general.title = @"General";
    S.split.detail = [[UINavigationController alloc] initWithRootViewController:general];
    // (not as the window's root: a Mac without a display puts that up as a sheet and has none to measure)
    S.window.hidden = NO; S.split.view.frame = S.window.bounds; [S.split beginAppearanceTransition:YES animated:NO]; [S.window addSubview:S.split.view]; [S.split endAppearanceTransition];
    for (UINavigationController *n in one ? @[S.split.list] : @[S.split.list, S.split.detail]) { [S.split addChildViewController:n]; n.view.autoresizingMask = UIViewAutoresizingNone; [S.split.view addSubview:n.view]; [n didMoveToParentViewController:S.split]; }
    // (18.5: the column's list is 420 wide, 100 of it out of sight at the left, its safe area; Settings' rows go to that edge, ours to the one in sight)
    S.split.list.additionalSafeAreaInsets = UIEdgeInsetsMake(0, one ? 0 : 100, 0, 0);
    S.split.list.view.frame = one ? CGRectMake(0, 0, 400, 820) : CGRectMake(-100, 0, 420, 820);
    S.split.detail.view.frame = CGRectMake(320, 0, 860, 820);
    S.sidebar = List(@[@[@"Account"], @[@"Bluetooth", @"Wi-Fi"], @[@"General", @"Accessibility"]], NO, S.page.view.bounds);
    [S.page.view addSubview:S.sidebar];
    [S.window layoutIfNeeded];
    static BOOL once;
    if (!once) { once = YES; MSBDSidebar18Provide(@"test", ^{ return (NSArray *)Rows(); }); MSBDSidebar18Start(); }
    SRAttach(S.sidebar);
    Run(0.3);
    [S.film removeAllObjects];
}
static NSUInteger Subviews(void) { return S.split.list.view.subviews.count + S.page.view.subviews.count; }
static NSArray<NSString *> *Find(NSString *w) { [S cancel]; Run(kWait + 0.1); [S.film removeAllObjects]; Type(w); Run(kWait + gAnswerAfter + 0.6 + (gFade ? 0.4 : 0)); return Seen(); }
// Nothing doubled, nothing of ours over a list of Apple's, and never ours together with "No Results", in any picture.
static void FilmIsClean(NSString *what) {
    for (NSString *p in S.film) {
        NSArray *s = [p componentsSeparatedByString:@" / "];
        NSUInteger ours = Count(s, kOurs); NSMutableSet *names = [NSMutableSet set]; NSUInteger rows = 0;
        for (NSUInteger i = 1; i < s.count; i++) if ([s[i] isEqualToString:kOurs]) { NSString *n = [s[i - 1] isEqualToString:Name(@"On")] && i > 1 ? s[i - 2] : s[i - 1]; [names addObject:n]; rows++; }
        ok(names.count == rows, [NSString stringWithFormat:@"%@: a row of ours twice: %@", what, p]);
        ok(!(ours && Has(s, kNone)), [NSString stringWithFormat:@"%@: ours together with Apple's \"No Results\": %@", what, p]);
    }
}
// Apple has results: ours never stood there without them. (After the first letter Settings' suggestions stay until it asks, and ours follow them as they follow
// any list of Apple's, on 1.9.5.3.4 too: that is no picture of ours alone.)
static void NoFlash(NSString *what) {
    for (NSString *p in S.film) ok(!([p containsString:kOurs] && ![p containsString:@"Apple "] && ![p containsString:@"Suggestion"]), [NSString stringWithFormat:@"%@: ours alone though Apple finds something: %@", what, p]);
}
// (a long list of Apple's: ours are its last rows, one scrolls to them)
static NSArray<NSString *> *AtTheEnd(void) { StandList *l = (StandList *)S.over; for (int i = 0; i < 6; i++) { [l setContentOffset:CGPointMake(0, MAX(-l.adjustedContentInset.top, l.contentSize.height - l.bounds.size.height + l.adjustedContentInset.bottom)) animated:NO]; Run(0.04); } return Seen(); }
// The word finds these rows of ours, after `apple` results of Apple's.
static void Finds(NSString *w, NSArray<NSString *> *english, BOOL apple) {
    NSArray *s = Find(w);
    NSString *said = [s componentsJoinedByString:@" / "];
    if (apple && S.shown == ShowResults) s = AtTheEnd();
    BOOL all = Count(s, kOurs) == english.count;
    for (NSString *e in english) if (Count(s, Name(e)) != 1) all = NO;
    ok(all, [NSString stringWithFormat:@"\"%@\" finds %@: %@", w, [english componentsJoinedByString:@", "] ?: @"none of ours", s.count ? [s componentsJoinedByString:@" / "] : @"(nothing)"]);
    if (apple) { ok(Has(s, @"Apple "), [NSString stringWithFormat:@"\"%@\": Apple's results stay: %@", w, said]); NoFlash(w); }
    else ok(!Has(s, kNone) == (english.count > 0), [NSString stringWithFormat:@"\"%@\": \"No Results\" goes exactly while ours are there: %@", w, said]);
    FilmIsClean(w);
    printf("%s  %-10s -> %s\n", all ? "ok  " : "red ", w.UTF8String, english.count ? [english componentsJoinedByString:@", "].UTF8String : "(none of ours)");
}
static void Seven(void) {   // (1206's seven searches)
    Finds(@"Web Apps", @[@"Web Apps"], !gZh); Finds(@"Dock", @[@"Dock"], !gZh); Finds(@"Web", @[@"Web Apps"], !gZh); Finds(@"Web A", @[@"Web Apps"], !gZh);
    Finds(@"Apps", @[@"Web Apps"], YES); Finds(@"Key", @[@"Keyboard"], YES); Finds(@"Siri", @[], YES);
}
// The list of our rows alone, while it is there.
static UICollectionView *OurList(UIView *v) { if ([v isKindOfClass:NSClassFromString(@"MSBDSR18List")] && [v.superview.superview isKindOfClass:NSClassFromString(@"MSBDSR18Alone")]) return (UICollectionView *)v; for (UIView *s in v.subviews) { UICollectionView *l = OurList(s); if (l) return l; } return nil; }

static void Shot(NSString *name) {   // (pictures for a person: MSBD_1229_SHOTS=<folder>)
    const char *dir = getenv("MSBD_1229_SHOTS"); if (!dir) return;
    UIView *v = S.split.view; CGRect r = CGRectMake(0, 0, 320, 420);
    UIImage *i = [[[UIGraphicsImageRenderer alloc] initWithBounds:r] imageWithActions:^(UIGraphicsImageRendererContext *c) { [v.layer renderInContext:c.CGContext]; }];
    [UIImagePNGRepresentation(i) writeToFile:[NSString stringWithFormat:@"%s/%@.png", dir, name] atomically:YES];
}
static void Scene(NSString *want) {
    BOOL all = [want isEqualToString:@"all"];
#define SCENE(name) if (all || [want isEqualToString:@name])
    SCENE("words") {   // (what a Chinese reader types; the English names; a part of a word; in English a word only we have)
        if (gZh) {
            Finds(@"程序坞", @[@"Dock"], NO); Finds(@"网页应用", @[@"Web Apps"], NO); Finds(@"状态栏", @[@"Status Bar"], NO); Finds(@"桌面", @[@"Desktop"], NO);
            Finds(@"序坞", @[@"Dock"], NO); Finds(@"页应", @[@"Web Apps"], NO); Finds(@"状态", @[@"Status Bar"], NO);
            Finds(@"Desktop", @[@"Desktop"], NO); Finds(@"web apps", @[@"Web Apps"], NO);
            Finds(@"chengxuwu", @[], NO);   // (pinyin: only if Apple's own search takes it; ours does not)
        }
        Finds(@"Status Bar", @[@"Status Bar"], NO); Finds(@"tatus", @[@"Status Bar"], NO); Finds(@"ssh", @[@"SSH"], NO); Finds(@"Optimize", @[@"Optimize Performance"], NO); Finds(@"xyzzy", @[], NO);
    }
    NSString *only = gZh ? @"程序坞" : @"Status Bar", *onlyRow = gZh ? @"Dock" : @"Status Bar";
    SCENE("typing") {   // (typing on, deleting, emptying, cancelling: nothing is left over)
        [S cancel]; Run(0.3); NSUInteger before = Subviews();
        Find(only); ok(Count(Seen(), Name(onlyRow)) == 1, @"typing on: ours there");
        [S type:[only stringByAppendingString:@"x"]]; Run(0.05); [S.film removeAllObjects]; Run(0.5);
        ok(!Has(Seen(), kOurs) && Has(Seen(), kNone), [NSString stringWithFormat:@"a letter too many: \"No Results\" again: %@", Seen()]);
        [S type:only]; Run(kWait + 0.8); ok(Count(Seen(), Name(onlyRow)) == 1, @"the letter deleted: ours again");
        NSString *less = [only substringToIndex:only.length - 1];
        [S.film removeAllObjects]; [S type:less]; Run(kWait + 0.8); ok(Count(Seen(), Name(onlyRow)) == 1, @"a part of it: ours still there");
        for (NSString *p in S.film) ok([p containsString:kOurs], [NSString stringWithFormat:@"... in every picture between: %@", p]);
        [S type:@""]; Run(0.05); ok(!Has(Seen(), kOurs), @"the field emptied: ours goes at once"); Run(kWait + 0.05); ok(!Has(Seen(), kOurs) && Has(Seen(), @"Suggestion"), [NSString stringWithFormat:@"the field emptied: Settings' suggestions: %@", Seen()]);
        for (int first = 1; first >= 0; first--) {   // (UIKit's order of the two is not known)
            [S type:only]; Run(3.2); ok(Count(Seen(), Name(onlyRow)) == 1, @"before Cancel: ours there");   // (so long that it is looked at slowly by now)
            [S cancelSaidFirst:first]; [S.window layoutIfNeeded]; ok(!OurList(S.window), first ? @"cancelled, the field left first: ours goes in the same pass" : @"cancelled: ours goes in the same pass"); Run(0.1);
            ok(!Has(Seen(), kNone) && !Has(Seen(), kOurs) && Has(Seen(), @"Bluetooth"), [NSString stringWithFormat:@"cancelled%@: the sidebar: %@", first ? @", the field left first" : @"", Seen()]); Run(kWait + 0.1);
        }
        Run(0.4); ok(Subviews() == before, @"cancelled: no view of ours left"); ok(!S.page.view.accessibilityElementsHidden, @"cancelled: VoiceOver has the sidebar again");
        ok(!OurList(S.window), @"cancelled: no list of ours for the search left");
        S.search.searchBar.text = only; S.search.on = YES; [S ask:only]; Run(kWait + 3.2); S.search.searchBar.text = @""; [S ask:@""]; Run(0.5);   // (a text put in and taken out by code: nobody says so)
        ok(!OurList(S.window), @"the text taken out by code: ours goes with it"); [S cancel]; Run(0.2);
    }
    SCENE("second") {   // (a second search, with and without results of Apple's, and one turning into the other)
        Find(only); Finds(gZh ? @"Apps" : @"Dock", @[gZh ? @"Web Apps" : @"Dock"], YES); Finds(only, @[onlyRow], NO);
        Find(only); S.results = AppleFinds(@"Siri"); [S render]; [S.window layoutIfNeeded]; ok(S.shown == ShowResults && !OurList(S.window), @"a list of Apple's comes: ours goes in the same pass"); [S cancel]; Run(0.2);
        if (gZh) {   // (网: Apple has results and ours follow; 网页: ours alone; 网络: Apple's again, none of ours)
            [S cancel]; Run(kWait + 0.1); [S type:@"网"]; Run(kWait + 0.7); NSArray *a = Seen(); ok(Has(a, @"Apple ") && Count(a, Name(@"Web Apps")) == 1, [NSString stringWithFormat:@"网: %@", a]);
            [S type:@"网页"]; Run(kWait + 0.8); a = Seen(); ok(!Has(a, @"Apple ") && Count(a, Name(@"Web Apps")) == 1 && !Has(a, kNone), [NSString stringWithFormat:@"网页: %@", a]);
            [S.film removeAllObjects]; [S type:@"网"]; Run(kWait + 0.7); a = Seen(); ok(Has(a, @"Apple ") && Count(a, Name(@"Web Apps")) == 1, [NSString stringWithFormat:@"网 again: %@", a]); FilmIsClean(@"网 again");
            [S type:@"网络"]; Run(kWait + 0.7); a = Seen(); ok(Has(a, @"Apple ") && !Has(a, kOurs), [NSString stringWithFormat:@"网络: %@", a]);
        }
    }
    SCENE("slow") {   // (an index that takes its time: "No Results" is Settings' own word until then, and ours does not stand there before Apple's list)
        gAnswerAfter = 0.9; Finds(@"Apps", @[@"Web Apps"], YES); Finds(only, @[onlyRow], NO); gAnswerAfter = 0.12;
        gAnswerAfter = 99; [S cancel]; Run(kWait + 0.1); [S type:only]; Run(1.7); ok(!Has(Seen(), kOurs), @"no answer yet: not ours"); Run(1.0); ok(Count(Seen(), Name(onlyRow)) == 1, @"no answer at all: ours after two seconds"); gAnswerAfter = 0.12;
    }
    SCENE("back") {   // ("No Results" for a word nobody has, answered long ago; then a letter less, and Apple finds something: ours waits for the new answer (1233))
        NSString *w = gZh ? @"Apps" : @"Dock", *row = gZh ? @"Web Apps" : @"Dock";
        for (NSNumber *wait in @[@1.0, @0.3]) {
            Find([w stringByAppendingString:@"x"]); ok(Has(Seen(), kNone) && !Has(Seen(), kOurs), @"a word nobody has"); Run(wait.doubleValue); [S.film removeAllObjects];
            [S type:w]; Run(1.4); NoFlash([w stringByAppendingString:@", a letter deleted"]); NSArray *a = S.shown == ShowResults ? AtTheEnd() : Seen(); ok(Has(a, @"Apple ") && Count(a, Name(row)) == 1, [NSString stringWithFormat:@"... and then after Apple's: %@", [a componentsJoinedByString:@" / "]]);
        }
        Find([w stringByAppendingString:@"x"]); [S.film removeAllObjects];   // (letters slower than Settings waits: a question for each)
        for (NSUInteger i = w.length; i > 1; i--) { [S type:[w substringToIndex:i]]; Run(0.7); } for (NSUInteger i = 1; i <= w.length; i++) { [S type:[w substringToIndex:i]]; Run(0.7); } NoFlash([w stringByAppendingString:@", slowly"]);
    }
    SCENE("unseen") {   // (an iPadOS whose questions cannot be seen: by the time alone, and Apple's index has time to answer)
        NSUInteger q = gSRQuery, a = gSRAnswered; gSRQuery = gSRAnswered = 0; gUnseen = YES; gAnswerAfter = 0.3;
        Finds(gZh ? @"Apps" : @"Dock", @[gZh ? @"Web Apps" : @"Dock"], YES); Finds(only, @[onlyRow], NO); ok(gSRQuery == 0, @"no question seen");
        gUnseen = NO; gAnswerAfter = 0.12; gSRQuery = q; gSRAnswered = a; [S cancel]; Run(kWait + 0.1);
    }
    SCENE("fade") { gFade = YES; [S cancel]; Run(kWait + 0.5); Finds(only, @[onlyRow], NO); Finds(@"Apps", @[@"Web Apps"], YES); [S type:only]; Run(kWait + 1.3); ok(Count(Seen(), Name(onlyRow)) == 1 && !Has(Seen(), @"Apple "), @"Apple's list fading out: ours once it is gone"); gFade = NO; }
    SCENE("turn") {   // (the iPad turned: ours is where the list is)
        Find(only); S.split.list.view.frame = CGRectMake(-100, 0, 475, 1180); S.window.frame = CGRectMake(0, 0, 820, 1180); [S.window layoutIfNeeded];
        UICollectionView *l = OurList(S.window); UIView *v = l.superview.superview;
        ok(l && CGRectEqualToRect([v convertRect:v.bounds toView:nil], [S.sidebar.superview convertRect:S.sidebar.frame toView:nil]), @"turned: over the whole list");
        ok(fabs([l convertRect:l.bounds toView:nil].size.width - 375) < 0.5 && Count(Seen(), Name(onlyRow)) == 1, @"turned: our row as wide as the column");
        S.split.list.view.frame = CGRectMake(-100, 0, 420, 820); S.window.frame = CGRectMake(0, 0, 1180, 820); Run(0.2); ok(Count(Seen(), Name(onlyRow)) == 1, @"turned back");
        [S cancel]; Run(0.2);
    }
    SCENE("place") {   // (our row alone stands where the first of Apple's results stands, in the same row, on Apple's colour; VoiceOver reads it, not what is under it)
        NSArray *(^at)(NSString *) = ^NSArray *(NSString *t) { for (NSArray *a in Texts()) if ([a[0] hasPrefix:t]) return a; return nil; };
        UICollectionView *(^lists)(void) = ^{ return (UICollectionView *)S.over; };
        Find(@"Siri"); CGRect first = [lists() convertRect:[lists() layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]].frame toView:nil];
        Find(only); UICollectionView *l = OurList(S.window);
        CGRect mine = l ? [l convertRect:[l layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]].frame toView:nil] : CGRectZero;
        ok(fabs(MAX(0, first.origin.x) - mine.origin.x) < 0.5 && fabs(first.origin.y - mine.origin.y) < 0.5 && fabs(CGRectGetMaxX(first) - CGRectGetMaxX(mine)) < 0.5 && fabs(first.size.height - mine.size.height) < 2,
           [NSString stringWithFormat:@"our first row %@ where Apple's is %@", NSStringFromCGRect(mine), NSStringFromCGRect(first)]);
        ok(at(Name(onlyRow)) && at(kOurs), @"the title and the line under it");
        UIView *v = l.superview.superview;
        UIColor *(^behind)(void) = ^{ return [UIColor.systemGroupedBackgroundColor resolvedColorWithTraitCollection:S.over.traitCollection]; };
        ok([v.backgroundColor isEqual:behind()], @"Apple's colour behind it");
        [S.split.list setOverrideTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:S.window.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark] forChildViewController:S.page]; Run(0.5);
        ok([v.backgroundColor isEqual:behind()] && ![behind() isEqual:[UIColor.systemGroupedBackgroundColor resolvedColorWithTraitCollection:v.traitCollection]], [NSString stringWithFormat:@"... also where the column's traits are not those around it (%@, %@)", v.backgroundColor, behind()]);
        [S.split.list setOverrideTraitCollection:nil forChildViewController:S.page]; Run(0.3);
        ok(v.superview == S.split.list.view && [v.superview.subviews indexOfObject:v] < [v.superview.subviews indexOfObject:S.split.list.navigationBar], @"under the bar with the field");
        CGPoint p = CGPointMake(CGRectGetMidX(mine), CGRectGetMidY(mine)); UIView *hit = [S.window hitTest:p withEvent:nil];
        ok(l && [hit isDescendantOfView:l], [NSString stringWithFormat:@"a finger on it reaches it (%@)", hit.class]);
        ok(S.page.view.accessibilityElementsHidden, @"VoiceOver: what is under it is not read");
        UICollectionViewListCell *c = (UICollectionViewListCell *)[l cellForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]];
        UICellConfigurationState *st = [[UICellConfigurationState alloc] initWithTraitCollection:c.traitCollection];
        CGFloat (^fill)(void) = ^{ UIColor *k = c.backgroundConfiguration.backgroundColor; return k ? CGColorGetAlpha([k resolvedColorWithTraitCollection:c.traitCollection].CGColor) : 0; };
        c.configurationUpdateHandler(c, st); CGFloat calm = fill(); st.highlighted = YES; c.configurationUpdateHandler(c, st);
        ok(calm < 0.01 && fill() > 0.1, [NSString stringWithFormat:@"pressed it lights up (%.2f, %.2f)", calm, fill()]);
        [S cancel]; Run(0.2);
    }
    if ([want isEqualToString:@"pictures"]) {
        for (NSNumber *style in @[@(UIUserInterfaceStyleLight), @(UIUserInterfaceStyleDark)]) {
            S.window.overrideUserInterfaceStyle = style.integerValue; NSString *d = style.integerValue == UIUserInterfaceStyleDark ? @"dark" : @"light";
            Find(only); Shot([@"alone-" stringByAppendingString:d]); Find(gZh ? @"网" : @"Dock"); Shot([@"after-" stringByAppendingString:d]); Find(@"xyzzy"); Shot([@"none-" stringByAppendingString:d]);
        }
    }
    SCENE("large") {   // (larger text: our rows grow, and the view with them)
        [S.split setOverrideTraitCollection:[UITraitCollection traitCollectionWithPreferredContentSizeCategory:UIContentSizeCategoryAccessibilityLarge] forChildViewController:S.split.list]; Run(0.3);
        Find(gZh ? @"网页" : @"Status"); UICollectionView *l = OurList(S.window); MSBDSR18Alone *a = (MSBDSR18Alone *)l.superview.superview; CGFloat h = [l layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]].frame.size.height;
        ok(h > 80 && fabs(a.contentSize.height - l.contentSize.height) < 0.5 && fabs(l.bounds.size.height - l.contentSize.height) < 0.5, [NSString stringWithFormat:@"larger text: %.1f high, the view %.1f", h, a.contentSize.height]);
        [S.split setOverrideTraitCollection:nil forChildViewController:S.split.list]; [S cancel]; Run(0.3);
    }
    SCENE("tap") {   // (a tap opens the page beside the list, and the search stays, as with Apple's results)
        Find(only); UICollectionView *l = OurList(S.window); NSIndexPath *ip = [NSIndexPath indexPathForItem:0 inSection:0];
        [l.delegate collectionView:l didSelectItemAtIndexPath:ip]; Run(0.5);
        PSListController *p = (PSListController *)S.split.detail.topViewController;
        ok([p isKindOfClass:[PSListController class]] && [p.of isEqualToString:gZh ? MSBD_SR18_DOCK : MSBD_SR18_STATUS_BAR], [NSString stringWithFormat:@"the page opens (%@)", p]);
        ok(Count(Seen(), Name(onlyRow)) == 1, @"... and our result stays"); [S cancel]; Run(0.3);
    }
    SCENE("link") { Find(only); SRLinkNow(@"MAC_WEB_APPS", @"", @{}, nil, nil); [S.window layoutIfNeeded]; ok(!OurList(S.window), @"a link ends the search: ours goes at once"); [S cancel]; Run(0.5); }
    SCENE("rows") { Find(only); NSUInteger n = Count(Seen(), Name(onlyRow)); MSBDSidebar18Reload(); Run(0.2); ok(n == 1 && Count(Seen(), Name(onlyRow)) == 1, @"our rows handed over again: still one"); [S cancel]; Run(0.2); }
    SCENE("one") {   // (a narrow window: the page comes over the list, and Back shows our result again)
        [S cancel]; Run(0.2); Open(YES);
        Find(only); UICollectionView *l = OurList(S.window); ok(l && Count(Seen(), Name(onlyRow)) == 1, @"one column: ours there");
        [l.delegate collectionView:l didSelectItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]];
        Run(0.05); ok(S.split.list.transitionCoordinator != nil, @"one column: the page is sliding in");
        ok([l isDescendantOfView:S.page.view], @"one column: while the page slides in, our rows go with the list's page"); Run(1.0);
        ok([S.split.list.topViewController isKindOfClass:[PSListController class]], @"one column: the page is pushed");
        ok([l isDescendantOfView:S.page.view] && !Has(Seen(), kOurs), @"one column: ... and under the page they stay, for Back");
        BOOL over = NO; for (UIView *v in S.split.list.view.subviews) if ([v isKindOfClass:NSClassFromString(@"MSBDSR18Alone")]) over = YES; ok(!over, @"one column: not in the navigation's view while a page is open");
        [S.split.list popToRootViewControllerAnimated:NO]; Run(1.0); ok(Count(Seen(), Name(onlyRow)) == 1, [NSString stringWithFormat:@"one column: Back, and our result is there: %@", Seen()]);
        [S cancel]; Run(0.3); ok(!OurList(S.window), @"one column: cancelled, nothing left");
        S.window.hidden = YES; Open(NO);
    }
}
static id None(id me, SEL call) { (void)me; (void)call; return nil; }
int main(int argc, char **argv) {
    @autoreleasepool {
        [NSUserDefaults standardUserDefaults];   // (reads -AppleLanguages)
        gZh = argc > 1 && strcmp(argv[1], "zh") == 0;
        NSString *what = argc > 2 ? @(argv[2]) : @"all";
        if (!objc_getClass("CSSearchQuery")) { printf("FAIL no CSSearchQuery here\n"); return 1; }
        ok(gZh == ![Name(@"Dock") isEqualToString:@"Dock"], @"the language asked for");
        // (on a Mac: this is no app with a window of AppKit's; UIKit is told so where it would stop for it. An iPad has no such class)
        Method app = class_getClassMethod(objc_getClass("UINSApplicationDelegate"), NSSelectorFromString(@"sharedDelegate"));
        if (app) method_setImplementation(app, (IMP)None);
        Open(NO);
        ok(gHooked && gSRLive == 1, @"our rows are in the sidebar");
        ok(Count(Seen(), Name(@"Dock")) == 1 || Count(Seen(), Name(@"Status Bar")) == 1, [NSString stringWithFormat:@"... and seen there: %@", Seen()]);
        if ([what isEqualToString:@"hits"]) {   // (every text and its place in each picture while Apple has results: compared with the switch off)
            for (NSString *w in @[@"Apps", @"Key", @"Siri", gZh ? @"网" : @"Dock"]) { Find(w); StandList *l = (StandList *)S.over; for (int end = 0; end < 2; end++) { for (NSArray *a in Texts()) printf("%s %s %s\n", w.UTF8String, [a[0] UTF8String], NSStringFromCGRect([a[1] CGRectValue]).UTF8String); printf("%s: %.2f high, %lu views\n", w.UTF8String, l.contentSize.height, (unsigned long)Subviews()); [l setContentOffset:CGPointMake(0, l.contentSize.height - l.bounds.size.height + l.adjustedContentInset.bottom) animated:NO]; Run(0.1); } }
            return fails ? 1 : 0;
        }
        if ([what isEqualToString:@"seven"] || [what isEqualToString:@"all"]) Seven();
        if (![what isEqualToString:@"seven"]) Scene(what);
        printf("%s: %d checks, %d wrong (%s, %s)\n", fails ? "FAIL" : "ok", checks, fails, gZh ? "Chinese" : "English", what.UTF8String);
    }
    return fails ? 1 : 0;
}
