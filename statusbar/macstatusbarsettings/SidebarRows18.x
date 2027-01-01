// SidebarRows18.x -- iPadOS 18: our Settings rows in Settings' sidebar, beside the rows of Apple's they are beside on 15-17 (briefs 428 and 0478,
// KT 21 and 22 Dec 2026). Rules (order, groups, places, search, links): common/SidebarRows18.h, tested on the Mac.
// iPadOS 18's sidebar is a SwiftUI List: a collection view whose rows SwiftUI makes from Settings' Swift providers and diffs on every update, so no row
// of ours can go into its list. What does go in, without adding a row or moving an index of Apple's: one footer of the sidebar's own compositional
// layout, after its last section (a layout-wide boundary supplementary item). Our rows are a small list in that footer, made like the sidebar's own:
// list cells with the sidebar's content and background configurations, Apple's rhythm and place (row height, section gap, the cards' edges: read
// from the sidebar's own layout), our icons, the Status Bar row's On / Off, the SSH and Home Bar switches.
// The places (0478): the same kind of footer, but of ONE section, so each group is a card of its own right after the card of Apple's it belongs to
// (the one with Bluetooth; the one with General; the one with Accessibility), and Apple's next card comes after it. A layout asks its section
// provider for each section; Settings makes the layout with UIKit's public -initWithSectionProvider:configuration:, where ours goes around it
// and adds the footer to the section it is for. Which section that is: by the rows in it, as Settings' own list model names them
// (SidebarModel18.m), and only while the model has the same sections and rows as the list on screen. The footers are there from the list's
// first layout pass on (SRPass), so nothing moves once it is on screen. A group without its place (or all of them: the layout not made that way,
// the model not readable) is in the one footer after Apple's last section, as before 0478.
// Thanks to yyyywaiwai's fork of PreferenceLoader for iOS 27 (LGPL-3.0, github.com/yyyywaiwai/preferenceloader): the layout-wide footer, a page in the
// detail column over Apple's and the highlight handed back after it are ideas of that project. The code here is written for this tweak.
//  - Rows: each part that has rows hands them over (MSBDSidebar18Provide: this tweak's Status Bar, Desktop, Windows & Multitasking, Lock Screen,
//    Optimize Performance and Web Apps rows; DockSettingsRow.x's Dock row; MacSettings.x's SSH, Home Bar, Pointer and Keyboard rows), the same
//    rows General had (common/General18Group.h), in 15-17's sidebar order and groups.
//  - A tap opens the row's page in the detail column (made the way a list makes a row's page: -controllerForSpecifier:), on top of the page shown
//    there, with no Back to it (15-17: a sidebar row's page is the column's first page); Apple's row loses its highlight while ours has it. A tap
//    on Apple's row takes ours away again (SwiftUI shows Apple's page; the same row as before: our page is taken off).
//    One of ours in place of another goes through Apple's page below for a moment: a picture of the column lies over it meanwhile (-cover:for:).
//  - A narrow window (one column): SwiftUI makes another list then, the first page of a column of its own (the split view's compact column); our
//    footer goes into that one, and a tap pushes the page on it, with Back, as Apple's rows do. Where that list is not there or not as expected
//    our rows are in General while the window is narrow (SRLook: the list in use decides, looked at again each time the columns change).
//  - Settings' search: Apple's results are a second list in the column, shown while the field has text; our rows whose titles have the text
//    follow Apple's results in it, made like them (icon, title, "MacStatusBar&Dock" under it), by the same kind of footer of that list's layout.
//    Nothing found by Apple (1229): then Settings has no such list at all, its "No Results" takes the place (18.5's own code: one view a state of the
//    search, showResults the list, noResults the text), and with it went our rows. They stand in a view of ours over the column then, by the same
//    footer, and only once Settings' question to its index has been answered (MSBDSR18StandsAlone): Settings says "No Results" until then.
//  - Links: Settings' links to our pages stay prefs:root=General&path=<our row>[/...] (common/SettingsRoot.h, SpringBoard, Spotlight unchanged);
//    General's page hands them here (StatusBarSettingsRow.x's link hooks): our row's page opens as a tap opens it and gets the rest of the link.
//    No list of ours to open it from: General gets our rows and the link back.
//  - General keeps none of our rows while they are here (StatusBarSettingsRow.x, DockSettingsRow.x, MacSettings.x ask MSBDSidebar18Active).
// Apple's row whose page one of ours shows (0478b: Multitasking & Gestures, on our Windows & Multitasking page) has no room in the list, as it is
// taken out on 17: SidebarHide18.m does it in the layout's answers, for the row found by its name in Settings' own model; it stays in Settings'
// data, so links to it, Settings' search and Settings' own memory of the last page still open Apple's page. That page is then sent on: our page is
// opened over it, at its row that opens Apple's page, with the rest of the link (-sendOn:). Our page not the place any more (MacStatusBar off, the
// stock bar, the untested-iPadOS note, our row not there, links that cannot be sent on): Apple's row has its room again at once.
// Checked before anything is done, else nothing of ours is in the sidebar and our group stays in General as before: the SwiftUI root; the sidebar
// = the collection view that is the first page of the split view's list column, with a compositional layout; its data source answers the
// supplementary-view call and its delegate the selection call with the types expected (runtime hooks of those two only, each type-checked; the
// collection view's -layoutSubviews to keep the footer in its layout; PSListController's -viewDidDisappear: to see our page leave). What the
// sidebar was is recorded per iPadOS build (SettingsRoot.h), for links that come before the sidebar is seen and for SpringBoard's notices
// ("Settings > Windows & Multitasking").
// Hold switches: MSBD_SIDEBAR18_SHIPPED and MSBD_SIDEBAR18_IN_PLACE (common/SidebarRows18.h); debug builds: /tmp/msbd-sidebar18-atend = as if
// the places were not known (all after Apple's last row), /tmp/msbd-nosidebar18 = as if held (our group in General),
// /tmp/msbd-sidebar18-noonecolumn = as if a narrow window's list were not there, /tmp/msbd-sidebar18-hide = the row with the name in this file goes
// without room too (a card's first or last row), /tmp/msbd-sidebar18-nocover = no picture over the column between two pages of ours,
// /tmp/msbd-sidebar18-noalone = none of ours where Apple's search finds nothing.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <notify.h>
#import <unistd.h>
#include <substrate.h>
#import "../../common/CrossPartAPI.h"
#import "../../common/SidebarRows18.h"
#import "../../common/General18Group.h"
#import "../../common/SettingsRoot.h"
#import "SidebarModel18.h"
#import "SidebarHide18.h"
#import "../macstatusbarprefs/MSBSettingsStack.h"   // (a page's place in its navigation: SwiftUI's controller around it)

@interface PSSpecifier : NSObject
@property (nonatomic, retain) NSString *identifier;
@property (nonatomic, retain) NSString *name;
- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (long long)cellType;
- (id)performGetter;
- (void)performSetterWithValue:(id)value;
@end
@interface PSListController : UIViewController { NSMutableArray *_specifiers; }
- (UIViewController *)controllerForSpecifier:(PSSpecifier *)specifier;
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion;
@end
// Apple's row whose page our Windows & Multitasking page shows now (StatusBarSettingsRow.x): its name in Settings' model ("row"), our row ("ours"), the
// link our page opens Apple's page by ("path"), Apple's page ("page": its class's name). nil: Apple's row stays.
__attribute__((visibility("hidden"))) NSDictionary<NSString *, NSString *> *MSBDSidebar18AppleRow(void);
@interface MSBDSR18Host : PSListController   // (never shown: makes our rows' pages the way a list makes them)
@end
@implementation MSBDSR18Host
@end

#define kSRKind @"MSBD.SidebarRows18"                                 // (the footer of the whole list)
#define kSRKindIn @"MSBD.SidebarRows18.section"                       // (the footer of one section)
static const void *kSRPage = &kSRPage;   // (on a page of ours opened from the sidebar)
static void SRLog(NSString *line) {
#if DEBUG
    FILE *f = fopen("/tmp/msbd-settings.log", "a");
    if (f) { fprintf(f, "%.3f [sidebar18] %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
static BOOL SRHeld(void) {
#if DEBUG
    if (access("/tmp/msbd-nosidebar18", F_OK) == 0) return YES;
#endif
    return !MSBD_SIDEBAR18_SHIPPED;
}
static BOOL gSRInPass;     // (Settings' list is asking for its sections: its layout is not to be touched now)
static int gSRLive = -1;   // (this Settings' sidebar: 1 our footer is in the list in use, 0 not: our rows in General, -1 not seen yet)
// record: said for the next Settings and the notices too (not for a list that is just not there now).
static void SRSetLive(int v, BOOL record, NSString *why) {
    if (record) { if (gSRInPass) dispatch_async(dispatch_get_main_queue(), ^{ MSBDSettingsSidebarRowsRecord(v == 1); }); else MSBDSettingsSidebarRowsRecord(v == 1); }
    if (gSRLive == v) return;
    gSRLive = v;
    SRLog([NSString stringWithFormat:@"sidebar: %@ (%@)", v == 1 ? @"our rows in it" : @"our rows in General", why]);
    void (^say)(void) = ^{ [[NSNotificationCenter defaultCenter] postNotificationName:@"MSBDSidebar18Changed" object:nil]; };
    if (gSRInPass) dispatch_async(dispatch_get_main_queue(), say); else say();
}
static void SRPlaceDoubt(void);
MSBD_EXPORT BOOL MSBDSidebar18Active(void) {
    if (SRHeld()) return NO;
    static int recorded = -2;   // (read once per Settings: asked on every build of General's list)
    if (recorded == -2 && gSRLive < 0) recorded = MSBDSettingsSidebarRowsVerdict();
    SRPlaceDoubt();
    return MSBDSR18InSidebar(MSBDG18Root(), gSRLive, recorded);
}

// ---- the rows, from the parts that have them ----
static NSMutableArray<NSArray *> *gSRProviders;   // ([owner, block]; main thread)
static void SRReload(void);
MSBD_EXPORT void MSBDSidebar18Provide(NSString *owner, NSArray *(^rows)(void)) {
    if (![owner isKindOfClass:[NSString class]] || !rows) return;
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ MSBDSidebar18Provide(owner, rows); }); return; }
    if (!gSRProviders) gSRProviders = [NSMutableArray array];
    for (NSUInteger i = 0; i < gSRProviders.count; i++) if ([gSRProviders[i][0] isEqualToString:owner]) { [gSRProviders removeObjectAtIndex:i]; break; }
    [gSRProviders addObject:@[owner, [rows copy]]];
    SRReload();
}
MSBD_EXPORT void MSBDSidebar18Reload(void) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ MSBDSidebar18Reload(); }); return; }
    SRReload();
}
static NSArray<PSSpecifier *> *SRAllRows(void) {
    NSMutableDictionary<NSString *, PSSpecifier *> *by = [NSMutableDictionary dictionary];
    for (NSArray *p in gSRProviders) {
        NSArray *rows = nil;
        @try { rows = ((NSArray *(^)(void))p[1])(); } @catch (NSException *e) { SRLog([NSString stringWithFormat:@"rows of %@ threw %@", p[0], e.reason]); }
        for (id sp in [rows isKindOfClass:[NSArray class]] ? rows : @[]) {
            NSString *i = [sp respondsToSelector:@selector(identifier)] ? [(PSSpecifier *)sp identifier] : nil;
            if ([i isKindOfClass:[NSString class]] && MSBDSR18Rank(i) != NSNotFound) by[i] = sp;
        }
    }
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *i in MSBDSR18Order(by.allKeys)) [out addObject:by[i]];
    return out;
}

// ---- the footer: our rows as a small list, made like the sidebar's own ----
@class MSBDSR18Sidebar;
// A row of ours whose page is in the column.
@interface MSBDSR18Visit : NSObject
@property (nonatomic, copy) NSString *row;
@property (nonatomic, weak) UIViewController *page;
@property (nonatomic, weak) UINavigationController *nav;
@property (nonatomic) CFAbsoluteTime began;
@property (nonatomic) BOOL settled;                                   // (SwiftUI's navigation has taken the page into a controller of its own)
@property (nonatomic, strong) NSIndexPath *lent;                      // (Apple's row that had the highlight)
@property (nonatomic) BOOL oneColumn;                                 // (opened in one column)
@end
@implementation MSBDSR18Visit
@end
// One place of ours in the sidebar: the end of the whole list, or right after one of Apple's sections.
@class MSBDSR18Footer;
@interface MSBDSR18Slot : NSObject
@property (nonatomic) NSInteger key;                                  // (0: the end; else the first group in it)
@property (nonatomic) NSInteger section;                              // (Apple's section it comes after; NSNotFound: the end)
@property (nonatomic, strong) NSArray<NSArray<PSSpecifier *> *> *shown;   // (our groups here, each a card)
@property (nonatomic) CGFloat height, above, below;                   // (the footer's; the space above our first card and below our last)
@property (nonatomic, copy) NSString *laidOut;                        // (what `height` was measured for: our own list's answer)
@property (nonatomic) CGFloat laidOutHeight;
@property (nonatomic) NSUInteger version;                             // (one more each time its rows are made again)
@property (nonatomic) BOOL dressed;                                   // (its footer is in the section, as of the list's last pass)
@property (nonatomic, weak) MSBDSR18Footer *footer;
@end
@implementation MSBDSR18Slot
@end
@interface MSBDSR18Footer : UICollectionReusableView
@property (nonatomic, strong) UICollectionView *list;
@property (nonatomic, strong) MSBDSR18Slot *slot;                     // (what it shows, in the sidebar)
@property (nonatomic) NSUInteger version;                             // (... and which rows of it)
@property (nonatomic) BOOL results;                                   // (in Settings' search results, not the sidebar)
@property (nonatomic) BOOL alone;                                     // (... and Apple has none: in MSBDSR18Alone)
@end
// Our rows found where Apple finds nothing: over Settings' "No Results", in its colour, the rows as they follow Apple's results.
@interface MSBDSR18Alone : UIScrollView
@property (nonatomic, strong) MSBDSR18Footer *footer;
@property (nonatomic) CGFloat rowsHeight;
@property (nonatomic) UIEdgeInsets room;                              // (the list's safe area: under the bar with the field, beside the edges)
@property (nonatomic, strong) NSArray<PSSpecifier *> *found;
@property (nonatomic, copy) NSString *text;                           // (what they were found for)
@property (nonatomic, weak) UIView *under;                            // (the page it lies over, unseen by VoiceOver meanwhile)
- (void)takeHeight:(CGFloat)height;
@end
@interface MSBDSR18Sidebar : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, weak) UICollectionView *sidebar;
@property (nonatomic, weak) UICollectionViewLayout *layout;          // (the layout our footer item is in)
@property (nonatomic, strong) NSCollectionLayoutBoundarySupplementaryItem *item;
@property (nonatomic) CGFloat rowHeight, gap;
@property (nonatomic) BOOL gapKnown;                                  // (from Apple's sections themselves)
@property (nonatomic, strong) MSBDSR18Slot *end;                      // (after Apple's last section: what has no place)
@property (nonatomic, strong) NSArray<MSBDSR18Slot *> *places;        // (after Apple's sections)
@property (nonatomic, strong) NSArray<NSArray<NSString *> *> *sections;   // (Apple's rows by section, as the list on screen has them; nil: not known)
@property (nonatomic) CFAbsoluteTime askedModel;
@property (nonatomic, copy) NSString *passed;                         // (our places as the list took them in its last pass)
@property (nonatomic) int missed;                                     // (passes in which a footer of ours was not taken)
@property (nonatomic) BOOL noPlaces;                                  // (given up in this list: all at the end)
@property (nonatomic) CGFloat tail;                                   // (the sidebar's space after Apple's last section)
@property (nonatomic) CGFloat leading, trailing;                      // (Apple's cards' edges from the sidebar's edges)
@property (nonatomic, strong) NSIndexPath *refRow;                    // (the Apple row those are read from: its frame only)
@property (nonatomic) BOOL wide;                                      // (two columns, when our rows were last made)
@property (nonatomic) BOOL insetGrouped;                              // (Apple's sections as cards: inset grouped; else the plain sidebar look)
@property (nonatomic, strong) NSArray<PSSpecifier *> *rows;
// (Settings' search results: their list, our footer item in it, the text, our rows found)
@property (nonatomic, weak) UICollectionView *results;
@property (nonatomic, weak) UICollectionView *wordless;               // (a list that was there before any text: Settings' suggestions, which stay for 0.5 s after the first letter)
@property (nonatomic, weak) UICollectionViewLayout *resultsLayout;
@property (nonatomic, strong) NSCollectionLayoutBoundarySupplementaryItem *resultsItem;
@property (nonatomic) CGFloat resultsHeight, resultRowHeight;
@property (nonatomic, copy) NSString *search;
@property (nonatomic, strong) NSArray<PSSpecifier *> *found;
@property (nonatomic, weak) MSBDSR18Footer *resultsFooter;
// (nothing found by Apple: ours alone)
@property (nonatomic, strong) MSBDSR18Alone *alone;                    // (nil: not shown)
@property (nonatomic, copy) NSString *typed;                          // (the text as last looked at ...
@property (nonatomic) CFAbsoluteTime typedAt;                         //  ... since when it is that ...
@property (nonatomic, strong) NSArray<PSSpecifier *> *typedFound;     //  ... and our rows with it; nil: asked again)
@property (nonatomic) CFAbsoluteTime lookUntil;                       // (looked at again and again until then)
@property (nonatomic) BOOL looking;
@property (nonatomic, strong) MSBDSR18Visit *visit;                   // (nil: no page of ours in the column)
@property (nonatomic, strong) NSIndexPath *lent;                      // (as in the last visit)
@property (nonatomic, weak) UIViewController *leaving;                // (our page a tap on Apple's row takes off)
@property (nonatomic) NSUInteger asks;                                // (rows asked for so far: the newest counts)
@property (nonatomic, strong) UIView *cover;                          // (the column's picture over it while one page of ours takes the place of another: -cover:for:)
@property (nonatomic, weak) UIViewController *coverFor;               // (... until this page is on screen)
@property (nonatomic) NSUInteger coverSeries;                         // (... its looks so far: the newest series counts)
@property (nonatomic) CFAbsoluteTime coverAt;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSArray *> *asked;   // (our switches: what was asked for, when)
@property (nonatomic, strong) MSBDSR18Host *host;
@property (nonatomic, strong) UICollectionViewCellRegistration *cellReg, *resultReg, *aloneReg;
// (Apple's row without room)
@property (nonatomic, strong) NSDictionary<NSString *, NSString *> *apple;   // (MSBDSidebar18AppleRow)
@property (nonatomic, copy) NSString *appleRest;                      // (the rest of the link to Apple's page, to go on with it ...
@property (nonatomic) CFAbsoluteTime appleRestAt;                     //  ... and since when)
@property (nonatomic) BOOL looksAgain;                                // (-sendOn: comes again in a moment)
@property (nonatomic, strong) NSMutableArray<NSNumber *> *sentOn;     // (when it was sent on)
@property (nonatomic, weak) UIViewController *sentPage;               // (Apple's page it was the last time)
@property (nonatomic) BOOL keepsRow;                                  // (given up in this Settings: Apple's row stays)
@property (nonatomic) int unroomed;                                   // (passes in which the row on screen still had room)
- (void)hideAppleRow;
- (void)sendOn:(NSString *)when;
- (BOOL)takesLinkOf:(UIViewController *)page path:(NSString *)path;
- (void)applyItem;
- (void)applyResultsItem;
- (void)searchLook;
- (void)searchEvent;
- (void)answered:(NSUInteger)number;
- (void)placeAlone;
- (void)dropAlone:(NSString *)why;
- (void)syncHighlight;
- (void)takeStock:(NSString *)when;
- (void)refreshRows;
- (void)askPass;
- (BOOL)isIn;
- (BOOL)readSections;
- (NSArray<MSBDSR18Slot *> *)slots;
- (NSString *)measureOf:(MSBDSR18Slot *)slot;
- (void)pass:(NSInteger)s section:(NSCollectionLayoutSection *)sec;
@end
static MSBDSR18Sidebar *gSR;
// The row of Settings' list without room, and the layout it is in (asked for on every call of a layout: a look at two variables).
static MSBDSH18Row gSRFlat = {NSNotFound, 0, 0};
static __weak UICollectionViewLayout *gSRFlatLayout;
static MSBDSH18Row SRFlatIn(UICollectionViewLayout *lay) { return gSRFlat.section != NSNotFound && lay == gSRFlatLayout ? gSRFlat : MSBDSH18_NONE; }

static UIViewController *SROwner(UIView *v) {
    UIResponder *r = v;
    while (r && ![r isKindOfClass:[UIViewController class]]) r = r.nextResponder;
    return (UIViewController *)r;
}
static UISplitViewController *SRSplitOf(UIView *v) { return SROwner(v).splitViewController; }
// The column Settings' list is in as the window is now: the primary one; in one column (a narrow window) the one SwiftUI gives the split view for
// that, with a list of its own.
static UIViewController *SRListColumn(UISplitViewController *sp) {
    if (!sp || sp.style == UISplitViewControllerStyleUnspecified) return nil;
#if DEBUG
    if (sp.collapsed && access("/tmp/msbd-sidebar18-noonecolumn", F_OK) == 0) return nil;   // (as if a narrow window had no list of ours)
#endif
    UIViewController *one = sp.collapsed ? [sp viewControllerForColumn:UISplitViewControllerColumnCompact] : nil;
    return one ?: [sp viewControllerForColumn:UISplitViewControllerColumnPrimary];
}
// Is that list the first page of the column in use (on screen, or below the pages pushed on it: Back leads to it)? In one column every page comes
// into the same navigation, lists of Apple's pages too: only the first page's list is the sidebar.
static BOOL SRHoldsList(UICollectionView *cv) {
    UIViewController *o = cv ? SROwner(cv) : nil, *col = SRListColumn(o.splitViewController), *below = nil;
    if (!col) return NO;
    for (UIViewController *p = o; p; below = p, p = p.parentViewController) {
        if (below && [p isKindOfClass:[UINavigationController class]] && ((UINavigationController *)p).viewControllers.firstObject != below) return NO;
        if (p == col) return YES;
    }
    return NO;
}
static BOOL SRIsSidebar(UICollectionView *cv) { return cv.window && SRHoldsList(cv); }
static BOOL SRHasItem(UICollectionView *cv, NSIndexPath *ip) { return cv && ip && ip.section < cv.numberOfSections && ip.item < [cv numberOfItemsInSection:ip.section]; }
static BOOL SRRightToLeft(UIView *v) { return v.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft; }
static UISearchController *SRSearchFor(UICollectionView *cv) {
    for (UIViewController *p = SROwner(cv); p; p = p.parentViewController) if (p.navigationItem.searchController) return p.navigationItem.searchController;
    return nil;
}
// The search field's text while the search is on ("": none).
static NSString *SRSearchText(UICollectionView *cv) {
    UISearchController *sc = SRSearchFor(cv);
    NSString *t = sc.active ? [sc.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : nil;
    return t ?: @"";
}

// Our small list tells its footer when its rows got another height by themselves (larger text): the footer's own size is what follows it.
@interface MSBDSR18List : UICollectionView
@end
@implementation MSBDSR18List
- (void)setContentSize:(CGSize)size {
    BOOL other = fabs(size.height - self.contentSize.height) >= 0.5;
    [super setContentSize:size];
    if (other) [self.superview setNeedsLayout];
}
@end
@implementation MSBDSR18Footer
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        __weak MSBDSR18Footer *weakSelf = self;
        UICollectionViewCompositionalLayout *lay = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) {
            return [weakSelf sectionAt:s environment:env];
        }];
        _list = [[MSBDSR18List alloc] initWithFrame:self.bounds collectionViewLayout:lay];
        _list.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _list.backgroundColor = UIColor.clearColor;
        _list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        _list.scrollEnabled = NO;
        _list.scrollsToTop = NO;
        _list.allowsSelection = YES;
        _list.allowsMultipleSelection = NO;
        _list.allowsFocus = NO;   // (no keyboard focus ring on our rows: Apple's rows show none; a tap selects as on Apple's)
        _list.accessibilityIdentifier = @"MSBD.Sidebar18.list";
        [self addSubview:_list];
    }
    return self;
}
// The sidebar: our groups as Apple's cards, at their edges, Apple's gap before each (the first one's counts the sidebar's own space after
// Apple's last section, which our footer comes after), that space again after ours. The search results: one plain list as Apple's results,
// one line between their last and our first (theirs).
- (NSCollectionLayoutSection *)sectionAt:(NSInteger)s environment:(id<NSCollectionLayoutEnvironment>)env {
    MSBDSR18Sidebar *c = gSR;
    UICollectionLayoutListConfiguration *lc = [[UICollectionLayoutListConfiguration alloc] initWithAppearance:self.results ? UICollectionLayoutListAppearancePlain
                                               : c.insetGrouped ? UICollectionLayoutListAppearanceInsetGrouped : UICollectionLayoutListAppearanceSidebar];
    lc.backgroundColor = UIColor.clearColor;
    lc.headerMode = UICollectionLayoutListHeaderModeNone;
    lc.footerMode = UICollectionLayoutListFooterModeNone;
    if (self.results) {
        __weak UICollectionView *apple = self.alone ? nil : c.results;
        lc.itemSeparatorHandler = ^UIListSeparatorConfiguration *(NSIndexPath *ip, UIListSeparatorConfiguration *conf) {
            UIListSeparatorConfiguration *x = [conf copy];
            UICollectionView *a = apple;
            if (ip.item == 0 && a.numberOfSections > 0 && [a numberOfItemsInSection:a.numberOfSections - 1] > 0) x.topSeparatorVisibility = UIListSeparatorVisibilityHidden;   // (Apple's last row has its line)
            return x;
        };
        return [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env];
    }
    NSCollectionLayoutSection *sec = [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env];
    MSBDSR18Slot *here = self.slot;
    // (a section's footer is as wide as Apple's cards, the whole list's as wide as the list)
    BOOL asCards = here.section != NSNotFound && self.bounds.size.width < c.sidebar.bounds.size.width - (c.leading + c.trailing) / 2;
    sec.contentInsetsReference = UIContentInsetsReferenceNone;
    sec.contentInsets = NSDirectionalEdgeInsetsMake(s == 0 ? here.above : c.gap, asCards ? 0 : c.leading, s == (NSInteger)here.shown.count - 1 ? here.below : 0, asCards ? 0 : c.trailing);
    return sec;
}
// (after light / dark SwiftUI selects Apple's row again: put right on the next turn, and once SwiftUI is done)
- (void)traitCollectionDidChange:(UITraitCollection *)before {
    [super traitCollectionDidChange:before];
    if (self.results) return;
    for (NSNumber *d in @[@0, @0.4]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [gSR syncHighlight]; });
}
// The footer's height is what our list laid out (rows sized like Apple's, its gaps): the list's item follows when they differ.
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.list.collectionViewLayout.collectionViewContentSize.height;
    MSBDSR18Sidebar *c = gSR;
    BOOL res = self.results;
    if (self.alone) { UIView *v = self.superview; if (h >= 1 && [v isKindOfClass:[MSBDSR18Alone class]]) [(MSBDSR18Alone *)v takeHeight:h]; return; }
    MSBDSR18Slot *here = self.slot;
    if (!res && here.footer == self && self.version == here.version && h >= 1) { here.laidOut = [c measureOf:here]; here.laidOutHeight = h; }
    CGFloat have = res ? c.resultsHeight : here.height;
    if ((res ? c.resultsFooter : here.footer) != self || h < 1 || !have || fabs(h - have) < 0.5) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        CGFloat now = res ? c.resultsHeight : here.height;
        if ((res ? c.resultsFooter : here.footer) != self || self.slot != here || !now || fabs(h - now) < 0.5) return;
        if (res) { c.resultsHeight = h; [c applyResultsItem]; }
        else { here.height = h; if (here == c.end) [c applyItem]; else [c askPass]; }
    });
}
@end

@implementation MSBDSR18Alone
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        self.alwaysBounceVertical = YES;
        self.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
        self.accessibilityIdentifier = @"MSBD.Sidebar18.alone";
        _footer = [[MSBDSR18Footer alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, 1)];
        _footer.results = YES; _footer.alone = YES;
        [self addSubview:_footer];
    }
    return self;
}
- (void)setRoom:(UIEdgeInsets)room {
    if (UIEdgeInsetsEqualToEdgeInsets(room, _room)) return;
    BOOL top = self.contentOffset.y <= -_room.top + 0.5;
    _room = room;
    self.contentInset = UIEdgeInsetsMake(room.top, 0, room.bottom, 0);
    self.verticalScrollIndicatorInsets = self.contentInset;
    if (top) self.contentOffset = CGPointMake(0, -room.top);
    [self setNeedsLayout];
}
- (void)takeHeight:(CGFloat)height {   // (rows sized by their text: larger text)
    if (fabs(height - self.rowsHeight) < 0.5) return;
    self.rowsHeight = height;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = MAX(0, self.bounds.size.width - self.room.left - self.room.right);
    CGRect f = CGRectMake(self.room.left, 0, w, self.rowsHeight);
    if (!CGRectEqualToRect(self.footer.frame, f)) self.footer.frame = f;
    CGSize s = CGSizeMake(self.bounds.size.width, self.rowsHeight);
    if (!CGSizeEqualToSize(self.contentSize, s)) self.contentSize = s;
}
@end

static void SRHookViews(Class c);
static NSString *SRReuse(NSInteger key) { return [NSString stringWithFormat:@"%@.%ld", kSRKindIn, (long)key]; }
static void SRRegister(UICollectionView *cv) {
    [cv registerClass:[MSBDSR18Footer class] forSupplementaryViewOfKind:kSRKind withReuseIdentifier:kSRKind];
    for (NSInteger k = 0; k <= 3; k++) [cv registerClass:[MSBDSR18Footer class] forSupplementaryViewOfKind:kSRKindIn withReuseIdentifier:SRReuse(k)];   // (0: a place that is gone)
}
static BOOL SRLayoutIsOurs(UICollectionViewLayout *lay);
static NSArray<NSNumber *> *SRRowsShown(UICollectionView *cv);

@implementation MSBDSR18Sidebar
- (instancetype)init {
    if ((self = [super init])) {
        _end = [MSBDSR18Slot new]; _end.section = NSNotFound; _places = @[];
        _rowHeight = 44; _gap = 35; _tail = 20; _leading = 16; _trailing = 16; _resultRowHeight = 61; _search = @"";
        __weak MSBDSR18Sidebar *weakSelf = self;
        _cellReg = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class] configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *ip, PSSpecifier *sp) {
            (void)ip;
            [weakSelf configureCell:cell row:sp result:NO];
        }];
        _resultReg = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class] configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *ip, PSSpecifier *sp) {
            (void)ip;
            [weakSelf configureCell:cell row:sp result:YES];
        }];
        _aloneReg = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class] configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *ip, PSSpecifier *sp) {
            (void)ip;
            [weakSelf configureCell:cell row:sp result:YES clear:YES];
        }];
    }
    return self;
}
- (BOOL)isAlone:(UICollectionView *)list { return list && list == self.alone.footer.list; }
- (BOOL)isResults:(UICollectionView *)list { return list && (list == self.resultsFooter.list || [self isAlone:list]); }
- (NSArray<PSSpecifier *> *)foundIn:(UICollectionView *)list { return [self isAlone:list] ? self.alone.found : self.found; }
- (PSSpecifier *)rowAt:(NSIndexPath *)ip in:(UICollectionView *)list {
    if ([self isResults:list]) { NSArray<PSSpecifier *> *found = [self foundIn:list]; return ip.section == 0 && ip.item < (NSInteger)found.count ? found[ip.item] : nil; }
    NSArray<NSArray<PSSpecifier *> *> *shown = [self slotOf:list].shown;
    return ip.section < (NSInteger)shown.count && ip.item < (NSInteger)shown[ip.section].count ? shown[ip.section][ip.item] : nil;
}
- (MSBDSR18Slot *)slotOf:(UICollectionView *)list { UIView *f = list.superview; return [f isKindOfClass:[MSBDSR18Footer class]] ? ((MSBDSR18Footer *)f).slot : nil; }
- (NSArray<MSBDSR18Slot *> *)slots { return [self.places arrayByAddingObject:self.end]; }
- (PSSpecifier *)rowNamed:(NSString *)ident {
    for (PSSpecifier *sp in self.rows) if ([sp.identifier isEqualToString:ident]) return sp;
    return nil;
}
- (NSIndexPath *)indexPathOf:(NSString *)ident in:(MSBDSR18Slot *)slot {
    for (NSUInteger s = 0; s < slot.shown.count; s++) for (NSUInteger i = 0; i < slot.shown[s].count; i++) if ([slot.shown[s][i].identifier isEqualToString:ident]) return [NSIndexPath indexPathForItem:(NSInteger)i inSection:(NSInteger)s];
    return nil;
}
static BOOL SRIsSwitch(PSSpecifier *sp) { return [sp respondsToSelector:@selector(cellType)] && [sp cellType] == 6; }   // (6: PSSwitchCell)
- (void)configureCell:(UICollectionViewListCell *)cell row:(PSSpecifier *)sp result:(BOOL)result { [self configureCell:cell row:sp result:result clear:NO]; }
- (void)configureCell:(UICollectionViewListCell *)cell row:(PSSpecifier *)sp result:(BOOL)result clear:(BOOL)clear {
    UIListContentConfiguration *c = result ? [UIListContentConfiguration subtitleCellConfiguration]
                                  : self.insetGrouped ? [UIListContentConfiguration cellConfiguration] : [UIListContentConfiguration sidebarCellConfiguration];
    c.text = sp.name;
    id icon = [sp propertyForKey:@"iconImage"];
    c.image = [icon isKindOfClass:[UIImage class]] ? icon : nil;
    c.imageProperties.maximumSize = CGSizeMake(29, 29);
    c.imageProperties.reservedLayoutSize = CGSizeMake(29, 29);
    if (result) {
        // (as Apple's results: the icon, the title, where it is under it)
        c.secondaryText = MSBD_G18_GROUP_NAME;
        c.secondaryTextProperties.color = UIColor.secondaryLabelColor;
        c.imageToTextPadding = 12;
        // (and as tall as theirs: what the two lines of text leave of the row, half above and half below)
        CGFloat text = c.textProperties.font.lineHeight + c.textToSecondaryTextVerticalPadding + c.secondaryTextProperties.font.lineHeight, room = MAX(0, (self.resultRowHeight - text) / 2);
        c.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(room, c.directionalLayoutMargins.leading, room, c.directionalLayoutMargins.trailing);
    } else {
        // (Apple's rows: the icon 16 pt in, the title at 60, the row height: the content's margins grow or shrink to it, from the 29 pt icon)
        CGFloat pad = MAX(0, floor((self.rowHeight - 29) / 2));
        c.imageToTextPadding = 15;
        c.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(pad, 16, self.rowHeight - 29 - pad, c.directionalLayoutMargins.trailing);
    }
    cell.contentConfiguration = c;
    UIBackgroundConfiguration *bg = result ? [UIBackgroundConfiguration listPlainCellConfiguration]
                                  : self.insetGrouped ? [UIBackgroundConfiguration listGroupedCellConfiguration] : [UIBackgroundConfiguration listSidebarCellConfiguration];
    UIBackgroundConfiguration *rest = bg;
    if (clear) { rest = [bg copy]; rest.backgroundColor = UIColor.clearColor; }   // (what is behind it is in Apple's colour; pressed as every row)
    cell.backgroundConfiguration = rest;
    // (the fill is ours in every state: UIKit's own state fill for a selected grouped cell is its grey, which it would put back over ours)
    cell.automaticallyUpdatesBackgroundConfiguration = NO;
    __weak MSBDSR18Sidebar *weakSelf = self;
    cell.configurationUpdateHandler = ^(UICollectionViewCell *cl, UICellConfigurationState *state) {   // (selected as Apple's rows are: their fill, white text)
        UICollectionViewListCell *lc = (UICollectionViewListCell *)cl;
        MSBDSR18Sidebar *me = weakSelf;
        BOOL on = state.isSelected && !result;
        UIListContentConfiguration *cc = [(UIListContentConfiguration *)lc.contentConfiguration updatedConfigurationForState:state];
        cc.textProperties.color = on ? UIColor.whiteColor : UIColor.labelColor;
        lc.contentConfiguration = cc;
        UIBackgroundConfiguration *b = nil;
        if (on) {
            b = [bg copy];
            b.backgroundColor = me.sidebar.tintColor ?: lc.tintColor;   // (Apple's row when tapped: the sidebar's tint)
#if DEBUG
            static BOOL told;
            if (!told) { told = YES; CGFloat r = 0, g = 0, bl = 0, a = 0; [[b.backgroundColor resolvedColorWithTraitCollection:lc.traitCollection] getRed:&r green:&g blue:&bl alpha:&a];
                SRLog([NSString stringWithFormat:@"selected fill %.3f %.3f %.3f %.2f (the sidebar's tint)", r, g, bl, a]); }
#endif
        } else b = state.isHighlighted ? [bg updatedConfigurationForState:state] : [rest copy];   // (pressed: the list's own grey)
        lc.backgroundConfiguration = b;
        NSMutableArray *acc = [NSMutableArray array];
        for (UICellAccessory *a in lc.accessories) { UICellAccessory *x = [a copy]; if ([x isKindOfClass:[UICellAccessoryLabel class]]) x.tintColor = on ? UIColor.whiteColor : nil; [acc addObject:x]; }
        lc.accessories = acc;
    };
    NSMutableArray *acc = [NSMutableArray array];
    if (SRIsSwitch(sp)) {
        UISwitch *sw = [UISwitch new];
        id v = nil;
        @try { v = [sp performGetter]; } @catch (NSException *e) { v = nil; }
        sw.on = [self switchShows:sp.identifier actual:[v respondsToSelector:@selector(boolValue)] && [v boolValue]];
        sw.accessibilityIdentifier = [@"MSBD.Sidebar18.switch." stringByAppendingString:sp.identifier ?: @"?"];
        [sw addTarget:self action:@selector(switched:) forControlEvents:UIControlEventValueChanged];
        objc_setAssociatedObject(sw, @selector(switched:), sp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [acc addObject:[[UICellAccessoryCustomView alloc] initWithCustomView:sw placement:UICellAccessoryPlacementTrailing]];
    } else {
        id v = nil;
        @try { v = [sp performGetter]; } @catch (NSException *e) { v = nil; }   // (the Status Bar and Dock rows' On / Off, the Pointer row's style; nil: none)
        if ([v isKindOfClass:[NSString class]] && [(NSString *)v length]) [acc addObject:[[UICellAccessoryLabel alloc] initWithText:v]];
        if (!result && !self.wide) [acc addObject:[UICellAccessoryDisclosureIndicator new]];   // (as Apple's rows in one column)
    }
    cell.accessories = acc;
    cell.accessibilityIdentifier = [@"MSBD.Sidebar18." stringByAppendingString:sp.identifier ?: @"?"];
}
// A switch of ours: what was asked for shows until it is so (SSH: the root helper turns OpenSSH on or off and says so a moment later; every
// reload in between would show the old state again), else after a few seconds what is.
- (void)switched:(UISwitch *)sw {
    PSSpecifier *sp = objc_getAssociatedObject(sw, @selector(switched:));
    if (!sp.identifier) return;
    if (!self.asked) self.asked = [NSMutableDictionary dictionary];
    self.asked[sp.identifier] = @[@(sw.on), @(CFAbsoluteTimeGetCurrent())];
    @try { [sp performSetterWithValue:@(sw.on)]; } @catch (NSException *e) { SRLog([NSString stringWithFormat:@"switch %@ threw %@", sp.identifier, e.reason]); }
    SRLog([NSString stringWithFormat:@"switch %@ -> %d", sp.identifier, sw.on]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((MSBD_SR18_SWITCH_WAIT + 0.1) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ SRReload(); });
}
- (BOOL)switchShows:(NSString *)ident actual:(BOOL)actual {
    NSArray *w = ident ? self.asked[ident] : nil;
    BOOL show = MSBDSR18SwitchShows(actual, w != nil, [w.firstObject boolValue], CFAbsoluteTimeGetCurrent() - [w.lastObject doubleValue]);
    if (w && show == actual) [self.asked removeObjectForKey:ident];
    if (w) SRLog([NSString stringWithFormat:@"switch %@ shows %d (it is %d)", ident, show, actual]);
    return show;
}
// UICollectionViewDataSource / Delegate (our small list)
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv { return [self isResults:cv] ? ([self foundIn:cv].count ? 1 : 0) : (NSInteger)[self slotOf:cv].shown.count; }
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s {
    if ([self isResults:cv]) return s == 0 ? (NSInteger)[self foundIn:cv].count : 0;
    NSArray<NSArray<PSSpecifier *> *> *shown = [self slotOf:cv].shown;
    return s < (NSInteger)shown.count ? (NSInteger)shown[s].count : 0;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    return [cv dequeueConfiguredReusableCellWithRegistration:[self isAlone:cv] ? self.aloneReg : [self isResults:cv] ? self.resultReg : self.cellReg forIndexPath:ip item:[self rowAt:ip in:cv]];
}
- (BOOL)collectionView:(UICollectionView *)cv shouldSelectItemAtIndexPath:(NSIndexPath *)ip { PSSpecifier *sp = [self rowAt:ip in:cv]; return sp && !SRIsSwitch(sp); }
- (BOOL)collectionView:(UICollectionView *)cv shouldHighlightItemAtIndexPath:(NSIndexPath *)ip { PSSpecifier *sp = [self rowAt:ip in:cv]; return sp && !SRIsSwitch(sp); }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
    PSSpecifier *sp = [self rowAt:ip in:cv];
    if ([self isResults:cv]) [cv deselectItemAtIndexPath:ip animated:YES];   // (a result opens its page; the highlight goes to our row in the sidebar)
    if (sp) [self ask:sp rest:nil link:nil under:nil else:nil];
}

// Our rows in their groups, each group in its place.
- (void)refreshRows {
    self.wide = [self twoColumns];
    self.rows = SRAllRows();
    [self putGroups];
    if (self.results) [self refreshResults];
    self.typedFound = nil;
    if (self.alone) [self searchLook];   // (its rows again)
}
// Which groups go where: after Apple's sections as the list on screen has them (MSBDSR18Places), what is left at the end. A place keeps its object
// (and its footer on screen) while its groups are the same, whatever number Apple's section has by now.
- (void)putGroups {
    [self hideAppleRow];
    NSMutableDictionary<NSNumber *, NSMutableArray<PSSpecifier *> *> *by = [NSMutableDictionary dictionary];
    for (PSSpecifier *sp in self.rows) {
        NSNumber *g = @(MSBDSR18Group(sp.identifier));
        if (!by[g]) by[g] = [NSMutableArray array];
        [by[g] addObject:sp];
    }
    BOOL can = !self.noPlaces && self.sections && SRLayoutIsOurs(self.sidebar.collectionViewLayout);
    NSArray<NSNumber *> *rest = nil;
    NSDictionary<NSNumber *, NSArray<NSNumber *> *> *at = MSBDSR18Places(can ? self.sections : nil, by.allKeys, &rest);
    NSMutableArray<MSBDSR18Slot *> *places = [NSMutableArray array];
    for (NSNumber *sec in [at.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        MSBDSR18Slot *slot = nil;
        for (MSBDSR18Slot *o in self.places) if (o.key == at[sec].firstObject.integerValue) slot = o;
        if (!slot) { slot = [MSBDSR18Slot new]; slot.key = at[sec].firstObject.integerValue; double up = 0, down = 0; MSBDSR18CardInsets(self.gap, self.gap / 2, self.gap / 2, &up, &down); slot.above = up; slot.below = down; }
        slot.section = sec.integerValue;
        [self slot:slot shows:at[sec] of:by];
        [places addObject:slot];
    }
    for (MSBDSR18Slot *o in self.places) if (![places containsObject:o]) { o.footer.slot = nil; [o.footer.list reloadData]; o.footer = nil; }   // (gone: its footer shows nothing)
    self.places = places;
    [self slot:self.end shows:rest of:by];
#if DEBUG
    NSMutableString *say = [NSMutableString string];
    for (MSBDSR18Slot *o in [self slots]) if (o.shown.count) [say appendFormat:@" %@: %lu cards, %.1f high;", o.section == NSNotFound ? @"end" : [NSString stringWithFormat:@"after section %ld", (long)o.section], (unsigned long)o.shown.count, o.height];
    static NSString *said; if (![say isEqualToString:said ?: @""]) { said = say; SRLog([NSString stringWithFormat:@"places:%@ (Apple's rows: %@)", say, can ? @"known" : self.noPlaces ? @"given up" : MSBDSM18Why()]); }
#endif
    if (gSRInPass) return;   // (the layout and the highlight: right after the pass, -sidebarLaidOut)
    [self askPass];
    [self applyItem];
    [self syncHighlight];
}
// Apple's row whose page ours shows, without room while it is so (common/SidebarRows18.h MSBDSR18RowGoes): its place by its name in Settings' model,
// as the list on screen has it. Changed outside a pass, the list is laid out again at once.
- (void)hideAppleRow {
    UICollectionViewLayout *lay = self.sidebar.collectionViewLayout;
    NSInteger sec = 0, item = 0, count = 0;
    NSString *name = self.apple[@"row"];
    BOOL wanted = name != nil, ourRow = wanted && [self rowNamed:self.apple[@"ours"]] != nil;
#if DEBUG
    NSString *other = [[NSString stringWithContentsOfFile:@"/tmp/msbd-sidebar18-hide" encoding:NSUTF8StringEncoding error:NULL] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (other.length) { name = other; wanted = ourRow = YES; }
#endif
    MSBDSH18Row row = MSBDSH18_NONE;
    if (wanted && !self.noPlaces && SRLayoutIsOurs(lay) && MSBDSR18RowPlace(self.sections, name, &sec, &item, &count) && MSBDSR18RowGoes(wanted, ourRow, self.keepsRow, item, count, MSBDSH18Corners()))
        row = (MSBDSH18Row){sec, item, count};
    if (lay == gSRFlatLayout && row.section == gSRFlat.section && row.item == gSRFlat.item && row.count == gSRFlat.count) return;
    BOOL flips = lay != gSRFlatLayout || (row.section == NSNotFound) != (gSRFlat.section == NSNotFound);
    gSRFlat = row; gSRFlatLayout = lay;
    self.unroomed = 0;
    if (flips) SRLog(row.section == NSNotFound ? [NSString stringWithFormat:@"Apple's row %@ has its room", name ?: @"(none of ours)"] : [NSString stringWithFormat:@"Apple's row %@ without room: section %ld, row %ld of %ld", name, (long)sec, (long)item, (long)count]);
    if (!gSRInPass) [lay invalidateLayout];
}
- (BOOL)appleRowGone { return gSRFlat.section != NSNotFound && gSRFlatLayout && gSRFlatLayout == self.sidebar.collectionViewLayout; }
// The row is on screen with its height still (made before it was to go): the list asks its rows again.
- (void)unroom {
    if (![self appleRowGone] || self.unroomed >= 4) return;
    NSIndexPath *ip = [NSIndexPath indexPathForItem:gSRFlat.item inSection:gSRFlat.section];
    if (!SRHasItem(self.sidebar, ip) || ![self.sidebar cellForItemAtIndexPath:ip] || [self.sidebar.collectionViewLayout layoutAttributesForItemAtIndexPath:ip].frame.size.height < 0.5) return;
    self.unroomed++;
    SRLog([NSString stringWithFormat:@"Apple's row still has its height: the list laid out again (%d)", self.unroomed]);
    [self.sidebar.collectionViewLayout invalidateLayout];
}
- (void)slot:(MSBDSR18Slot *)slot shows:(NSArray<NSNumber *> *)groups of:(NSDictionary<NSNumber *, NSArray<PSSpecifier *> *> *)by {
    NSMutableArray *shown = [NSMutableArray array];
    for (NSNumber *g in groups) if (by[g].count) [shown addObject:by[g]];
    slot.shown = shown;
    slot.version++;
    [self sizeSlot:slot];
    MSBDSR18Footer *f = slot.footer;
    if (f) { f.version = slot.version; [f.list reloadData]; [f.list.collectionViewLayout invalidateLayout]; [f setNeedsLayout]; }
}
// What a footer's height depends on.
- (NSString *)measureOf:(MSBDSR18Slot *)slot {
    NSMutableString *m = [NSMutableString stringWithFormat:@"%.1f %.1f %.1f %.1f %.1f", self.rowHeight, self.gap, slot.above, slot.below, self.sidebar.bounds.size.width];
    for (NSArray *g in slot.shown) [m appendFormat:@" %lu", (unsigned long)g.count];
    return m;
}
// The footer's height from Apple's own rhythm: the space above, our rows, a gap between two cards of ours, the space below; what our own list
// answered for the same rows when it has laid them out before (larger text).
- (void)sizeSlot:(MSBDSR18Slot *)slot {
    if (slot == self.end) { slot.above = MAX(0, self.gap - self.tail); slot.below = self.tail; }   // (the list's own space after Apple's last section counts; again after ours)
    NSUInteger n = 0; for (NSArray *g in slot.shown) n += g.count;
    CGFloat h = n ? n * self.rowHeight + (slot.shown.count - 1) * self.gap + slot.above + slot.below : 0;
    slot.height = n && [slot.laidOut isEqualToString:[self measureOf:slot]] ? slot.laidOutHeight : h;
}
static NSString *SRTaken(MSBDSR18Slot *o) { return [NSString stringWithFormat:@"%ld %ld %.1f;", (long)o.key, (long)o.section, o.height]; }
// The list asked for its sections again (a public invalidation: it asks its section provider for each), when our footers in them are to change.
- (void)askPass {
    if (gSRInPass || !SRLayoutIsOurs(self.sidebar.collectionViewLayout)) return;
    NSMutableString *want = [NSMutableString string];
    for (MSBDSR18Slot *o in self.places) [want appendString:SRTaken(o)];
    if ([want isEqualToString:self.passed ?: @""]) return;
    [self.sidebar.collectionViewLayout invalidateLayout];
}
// Apple's rows by section, taken when the model and the list on screen agree. YES: known, and not as they were.
- (BOOL)readSections {
#if DEBUG
    if (access("/tmp/msbd-sidebar18-atend", F_OK) == 0) return NO;
#endif
    if (!MSBD_SIDEBAR18_IN_PLACE || self.noPlaces) return NO;
    NSArray<NSNumber *> *rows = SRRowsShown(self.sidebar);
    self.askedModel = CFAbsoluteTimeGetCurrent();
    NSArray<NSArray<NSString *> *> *now = MSBDSM18Sections();
    if (MSBDSR18SameList(now, rows)) {
        if ([now isEqualToArray:self.sections ?: @[]]) return NO;
        self.sections = now;
        return YES;
    }
    if (!self.sections || MSBDSR18SameList(self.sections, rows)) return NO;   // (the list has not followed the model yet: as it was)
    SRLog([NSString stringWithFormat:@"the list and the model differ (%lu / %lu sections, %@)", (unsigned long)rows.count, (unsigned long)now.count, MSBDSM18Why()]);
    self.sections = nil;
    return YES;
}
// The list asks for one of its sections: ours after it, when there is one. Nothing here may touch the layout itself.
- (void)pass:(NSInteger)s section:(NSCollectionLayoutSection *)sec {
    CGFloat top = sec.contentInsets.top, bottom = sec.contentInsets.bottom;
    if (s == 0) {
        for (MSBDSR18Slot *o in self.places) o.dressed = NO;
        self.passed = @"";
        if ([self readSections]) [self putGroups]; else [self hideAppleRow];
    } else if (s + 1 < (NSInteger)self.sections.count && top + bottom > 4 && top + bottom < 80) { self.gap = top + bottom; self.gapKnown = YES; }   // (not the last one's: the space after the list)
    for (MSBDSR18Slot *o in self.places) if (o.section == s && o.shown.count) {
        double up = 0, down = 0;
        MSBDSR18CardInsets(self.gap, top, bottom, &up, &down);
        if (fabs(up - o.above) >= 0.5 || fabs(down - o.below) >= 0.5) {
            o.above = up; o.below = down; [self sizeSlot:o];
            MSBDSR18Footer *f = o.footer;
            if (f) dispatch_async(dispatch_get_main_queue(), ^{ [f.list.collectionViewLayout invalidateLayout]; });
        }
        NSMutableArray *items = [NSMutableArray array];
        for (NSCollectionLayoutBoundarySupplementaryItem *it in sec.boundarySupplementaryItems) if (![it.elementKind isEqualToString:kSRKindIn]) [items addObject:it];
        [items addObject:[NSCollectionLayoutBoundarySupplementaryItem boundarySupplementaryItemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1] heightDimension:[NSCollectionLayoutDimension absoluteDimension:o.height]] elementKind:kSRKindIn alignment:NSRectAlignmentBottom]];
        sec.boundarySupplementaryItems = items;
        o.dressed = YES;
        self.passed = [self.passed stringByAppendingString:SRTaken(o)];
    }
}
// Our rows whose titles have the search text ...
- (NSArray<PSSpecifier *> *)rowsWith:(NSString *)text {
    NSMutableArray *found = [NSMutableArray array];
    if (text.length) for (PSSpecifier *sp in self.rows) if (MSBDSR18Shows(sp.name, text) || MSBDSR18Shows(TXENGLISH(sp, sp.name), text)) [found addObject:sp];   // (its English name finds it in every language)
    return found;
}
// ... after Apple's results.
- (void)refreshResults {
    self.found = [self rowsWith:self.search];
    self.resultsHeight = self.found.count * self.resultRowHeight;
    [self.resultsFooter.list reloadData];
    [self.resultsFooter.list.collectionViewLayout invalidateLayout];
    [self applyResultsItem];
}
// Apple's rhythm and place from the sidebar's own layout (frames only, never a row's content): a row's height and its card's edges (a row after
// the first section, the account card's), the gap between sections, the space after the last one (kept when the layout does not say).
- (void)measure {
    UICollectionView *cv = self.sidebar;
    UICollectionViewLayout *lay = cv.collectionViewLayout;
    NSInteger ns = cv.numberOfSections;
    UICollectionViewLayoutAttributes *ref = nil, *prevLast = nil, *last = nil;
    CGFloat gap = -1;
    for (NSInteger s = 0; s < ns; s++) {
        NSInteger n = [cv numberOfItemsInSection:s];
        if (n < 1) continue;
        UICollectionViewLayoutAttributes *a0 = [lay layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:s]];
        UICollectionViewLayoutAttributes *aN = [lay layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:n - 1 inSection:s]];
        if (!a0 || !aN) continue;
        if (s > 0 && !ref && a0.frame.size.height > 30 && a0.frame.size.height < 80) ref = a0;
        if (!self.gapKnown && s > 1 && prevLast && gap < 0) { CGFloat g = CGRectGetMinY(a0.frame) - CGRectGetMaxY(prevLast.frame); if (g >= 0 && g < 80) gap = g; }
        prevLast = aN; last = aN;
    }
    if (ref) {
        self.refRow = ref.indexPath;
        self.rowHeight = ref.frame.size.height;
        double l = 0, t = 0;
        MSBDSR18Edges(CGRectGetMinX(ref.frame), CGRectGetMaxX(ref.frame), cv.bounds.size.width, &l, &t);
        self.leading = l; self.trailing = t;
        self.insetGrouped = l - (SRRightToLeft(cv) ? cv.safeAreaInsets.right : cv.safeAreaInsets.left) > 4;
    }
    if (gap >= 0) self.gap = gap;
    if (last) {
        CGFloat ours = 0;
        if ([lay isKindOfClass:[UICollectionViewCompositionalLayout class]])
            for (NSCollectionLayoutBoundarySupplementaryItem *it in ((UICollectionViewCompositionalLayout *)lay).configuration.boundarySupplementaryItems)
                if ([it.elementKind isEqualToString:kSRKind]) ours = it.layoutSize.heightDimension.dimension;
        CGFloat t = lay.collectionViewContentSize.height - ours - CGRectGetMaxY(last.frame);
        if (t >= 0 && t < 80) self.tail = t;
    }
}
// Our footer item in a list's layout (again when SwiftUI gave it a new layout or a new configuration), at our rows' height; none while none show.
- (void)putItemInResults:(BOOL)res {
    if (gSRInPass) return;   // (put in right after the pass: -sidebarLaidOut)
    UICollectionView *cv = res ? self.results : self.sidebar;
    if (![cv.collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]]) return;
    UICollectionViewCompositionalLayout *lay = (UICollectionViewCompositionalLayout *)cv.collectionViewLayout;
    CGFloat height = res ? self.resultsHeight : self.end.height;
    NSCollectionLayoutBoundarySupplementaryItem *mine = res ? self.resultsItem : self.item;
    UICollectionViewLayout *known = res ? self.resultsLayout : self.layout;
    UICollectionViewCompositionalLayoutConfiguration *c = lay.configuration;
    NSCollectionLayoutBoundarySupplementaryItem *have = nil;
    NSMutableArray *items = [NSMutableArray array];
    for (NSCollectionLayoutBoundarySupplementaryItem *it in c.boundarySupplementaryItems) { if ([it.elementKind isEqualToString:kSRKind]) have = it; else [items addObject:it]; }
    BOOL want = height > 0;
    if (lay == known && ((!want && !have) || (want && have && have == mine && fabs(mine.layoutSize.heightDimension.dimension - height) < 0.5))) return;
    if (want) {
        if (!mine || fabs(mine.layoutSize.heightDimension.dimension - height) >= 0.5)
            mine = [NSCollectionLayoutBoundarySupplementaryItem boundarySupplementaryItemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1] heightDimension:[NSCollectionLayoutDimension absoluteDimension:height]] elementKind:kSRKind alignment:NSRectAlignmentBottom];
        [items addObject:mine];
    }
    c.boundarySupplementaryItems = items;
    lay.configuration = c;
    if (res) { self.resultsItem = mine; self.resultsLayout = lay; } else { self.item = mine; self.layout = lay; }
    SRLog([NSString stringWithFormat:@"footer %@ the %@ layout %p (height %.1f: row %.1f, gap %.1f, tail %.1f, edges %.1f / %.1f)", want ? @"in" : @"out of", res ? @"results'" : @"sidebar's", lay, height,
           res ? self.resultRowHeight : self.rowHeight, self.gap, self.tail, self.leading, self.trailing]);
}
- (void)applyItem { [self putItemInResults:NO]; }
- (void)applyResultsItem { [self putItemInResults:YES]; }
// (a footer comes back for the same place, by its own name: scrolled away and back it still has its rows)
- (UICollectionReusableView *)footerFor:(UICollectionView *)cv kind:(NSString *)kind at:(NSIndexPath *)ip {
    BOOL res = cv == self.results && cv, whole = [kind isEqualToString:kSRKind];
    MSBDSR18Slot *slot = nil;
    if (!res && cv == self.sidebar) { if (whole) slot = self.end; else for (MSBDSR18Slot *o in self.places) if (o.section == ip.section) slot = o; }
    MSBDSR18Footer *f = (MSBDSR18Footer *)[cv dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:whole ? kSRKind : SRReuse(slot.key) forIndexPath:ip];
    if (![f isKindOfClass:[MSBDSR18Footer class]]) return f;
    f.results = res;
    BOOL same = !res && slot && f.slot == slot && f.version == slot.version && f.list.dataSource == self;
    f.slot = slot;
    f.version = slot.version;
    if (res) self.resultsFooter = f; else slot.footer = f;
    f.list.dataSource = self;
    f.list.delegate = self;
    f.list.semanticContentAttribute = cv.semanticContentAttribute;   // (the same writing direction as the list it is in)
    if (!same) { [f.list reloadData]; [f.list.collectionViewLayout invalidateLayout]; }
    if (!res) dispatch_async(dispatch_get_main_queue(), ^{ [self syncHighlight]; });
    return f;
}
- (BOOL)isIn { if (self.item) return YES; for (MSBDSR18Slot *o in self.places) if (o.dressed) return YES; return NO; }   // (a footer of ours in the list)
- (void)footersAgain { for (MSBDSR18Slot *o in [self slots]) [o.footer.list.collectionViewLayout invalidateLayout]; }
// Each layout pass of the sidebar: our cards at Apple's edges (they move with the window's size), our item still in its layout.
- (void)sidebarLaidOut {
    UICollectionView *cv = self.sidebar;
    NSIndexPath *r = self.refRow;
    if (!r) {   // (attached before Apple's rows were there: measured now)
        [self measure];
        if (self.refRow) { [self refreshRows]; [self footersAgain]; }
    } else if (SRHasItem(cv, r)) {
        CGRect f = [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:r].frame;
        double l = 0, t = 0;
        MSBDSR18Edges(CGRectGetMinX(f), CGRectGetMaxX(f), cv.bounds.size.width, &l, &t);
        if (f.size.width > 0 && (fabs(l - self.leading) >= 0.5 || fabs(t - self.trailing) >= 0.5)) {
            self.leading = l; self.trailing = t;
            [self footersAgain];
        }
    }
    if (SRSplitOf(cv) && self.wide != [self twoColumns]) [self refreshRows];   // (known only once the list is in the window)
    // (the places: Apple's rows not known yet; then every place's footer taken in the pass, else asked for again, and after some passes given up)
    if (MSBD_SIDEBAR18_IN_PLACE && !self.sections && !self.noPlaces && SRLayoutIsOurs(cv.collectionViewLayout) && CFAbsoluteTimeGetCurrent() - self.askedModel > 0.3 && [self readSections]) [self refreshRows];
    BOOL all = YES;
    for (MSBDSR18Slot *o in self.places) if (!o.dressed && o.shown.count) all = NO;
    if (all) self.missed = 0;
    else if (++self.missed > 8 || !SRLayoutIsOurs(cv.collectionViewLayout)) { SRLog(@"places not taken by the list: all at the end"); self.noPlaces = YES; [self refreshRows]; }
    else if (self.missed % 2 == 0) [self askPass];
    [self applyItem];
    if (self.alone) [self searchLook];   // (where the list is now; and gone in this pass when the search was left (Cancel))
    if (gSRFlatLayout != cv.collectionViewLayout) [self hideAppleRow];   // (SwiftUI gave the list another layout)
    [self unroom];
    MSBDSR18Visit *v = self.visit;
    if (v && !v.page) [self endVisit:v back:YES];   // (our page is no more, however it went)
    else if (v) [self syncHighlight];
}
// Each layout pass of Settings' search results (a list of their own in the sidebar's column, while the field has text): our rows found, our
// item in its layout. A new results list is checked as the sidebar was (its data source is another class) before anything is done.
- (void)resultsLaidOut:(UICollectionView *)cv {
    if (self.alone) [self searchLook];   // (Apple has found something after all: ours goes in the same pass, and follows its results)
    if (cv != self.results) {
        id ds = cv.dataSource;
        SEL sup = @selector(collectionView:viewForSupplementaryElementOfKind:atIndexPath:);
        if (![cv.collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]] || !ds || !MSBDG18Types(object_getClass(ds), sup, "@", @[@"@", @"@", @"@"])) {
            static __weak UICollectionView *told;
            if (told != cv) { told = cv; SRLog([NSString stringWithFormat:@"search results %@ (%@) not as expected: ours not in them", NSStringFromClass([cv.collectionViewLayout class]), NSStringFromClass(object_getClass(ds))]); }
            return;
        }
        SRHookViews(object_getClass(ds));
        SRRegister(cv);
        self.results = cv; self.resultsLayout = nil; self.resultsFooter = nil; self.resultsItem = nil; self.search = @"";
        SRLog([NSString stringWithFormat:@"search results %p (%@)", cv, NSStringFromClass(object_getClass(ds))]);
    }
    if (cv != self.wordless && cv.numberOfSections > 0 && [cv numberOfItemsInSection:0] > 0) {   // (Apple's result row's height: ours alike; a suggestion's can be another)
        UICollectionViewLayoutAttributes *a = [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]];
        if (a.frame.size.height > 30 && a.frame.size.height < 120) self.resultRowHeight = a.frame.size.height;
    }
    NSString *t = SRSearchText(cv);
    if (![t isEqualToString:self.search ?: @""]) { self.search = t; [self refreshResults]; return; }
    [self applyResultsItem];
}

// ---- the search where Apple finds nothing (1229) ----
// The controller of Settings' list as the column's navigation has it, that navigation, and the navigation's own part of the page.
static UIViewController *SRPageOf(UICollectionView *cv, UINavigationController **nav) {
    UIViewController *p = cv ? SROwner(cv) : nil;
    while (p && ![p.parentViewController isKindOfClass:[UINavigationController class]]) p = p.parentViewController;
    if (nav) *nav = (UINavigationController *)p.parentViewController;
    return p;
}
// A list of Apple's over the sidebar (its results; before any text its suggestions).
static BOOL SRListOver(UIView *v, UICollectionView *sidebar) {
    if (v == sidebar || v.hidden || [v isKindOfClass:[MSBDSR18Alone class]]) return NO;
    if ([v isKindOfClass:[UICollectionView class]]) return CGRectIntersectsRect([v convertRect:v.bounds toView:sidebar], sidebar.bounds);
    for (UIView *s in v.subviews) if (SRListOver(s, sidebar)) return YES;
    return NO;
}
static NSUInteger gSRQuery, gSRAnswered;   // (Settings' questions to its index so far, the newest one answered; main thread)
static CFAbsoluteTime gSRAnsweredAt;
// What the search shows now, and ours with it: the rule is MSBDSR18StandsAlone. Nothing is touched while the field is empty.
- (void)searchLook {
    UICollectionView *cv = self.sidebar;
    NSString *t = SRSearchText(cv);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (![t isEqualToString:self.typed ?: @""]) { self.typed = t; self.typedAt = now; self.typedFound = nil; }
    if (!t.length && !self.alone) return;
    if (!self.typedFound) self.typedFound = [self rowsWith:t];
    UIViewController *page = self.typedFound.count && gSRLive == 1 && SRHoldsList(cv) ? SRPageOf(cv, NULL) : nil;   // (below a page in one column too: Back shows it as it was)
#if DEBUG
    if (page && access("/tmp/msbd-sidebar18-noalone", F_OK) == 0) page = nil;
#endif
    BOOL list = page && SRListOver(page.viewIfLoaded, cv);
    if (!MSBDSR18StandsAlone(page != nil, list, self.alone != nil, now - self.typedAt, gSRQuery > 0, gSRAnswered == gSRQuery ? now - gSRAnsweredAt : -1)) {
        [self dropAlone:list ? @"Settings has results" : t.length ? @"none of ours" : @"the search is over"];
        return;
    }
    MSBDSR18Alone *a = self.alone;
    if (!a) {
        self.alone = a = [[MSBDSR18Alone alloc] initWithFrame:cv.bounds];
        a.footer.list.dataSource = self;
        a.footer.list.delegate = self;
        SRLog([NSString stringWithFormat:@"nothing found by Settings: %lu of ours alone", (unsigned long)self.typedFound.count]);
    }
    if (a.found != self.typedFound) {
        a.found = self.typedFound;
        a.rowsHeight = a.found.count * self.resultRowHeight;
        a.footer.list.semanticContentAttribute = cv.semanticContentAttribute;   // (the same writing direction)
        [a.footer.list reloadData];
        [a.footer.list.collectionViewLayout invalidateLayout];
        if (![a.text isEqualToString:t]) { a.text = t; a.contentOffset = CGPointMake(0, -a.room.top); }   // (other words: from the first row on)
        [a setNeedsLayout];
    }
    [self placeAlone];
}
// Over the column's page in its colour (18.5: the grouped background, behind Settings' results, on each of them and behind its "No Results"), below the
// bar with the field: in the navigation's view, which is UIKit's own (SwiftUI's might neither read our rows out nor keep them above its own). While
// pages move, and below a page in one column, it is on the list's page and goes with it.
- (void)placeAlone {
    MSBDSR18Alone *a = self.alone;
    UICollectionView *cv = self.sidebar;
    UINavigationController *nav = nil;
    UIViewController *page = SRPageOf(cv, &nav);
    UIView *on = page.viewIfLoaded, *all = nav.viewIfLoaded, *part = on;
    if (!a || !on) return;
    while (part && part.superview != all) part = part.superview;
    BOOL still = part && nav.topViewController == page && (a.superview == all || !nav.transitionCoordinator);   // (a turn of the iPad is a transition too)
    if (still) {
        NSUInteger at = [all.subviews indexOfObjectIdenticalTo:part];
        if (a.superview != all || at + 1 >= all.subviews.count || all.subviews[at + 1] != a) [all insertSubview:a aboveSubview:part];
    } else if (a.superview != on || on.subviews.lastObject != a) [on addSubview:a];
    if (a.under != (still ? on : nil)) { a.under.accessibilityElementsHidden = NO; a.under = still ? on : nil; a.under.accessibilityElementsHidden = YES; }
    CGRect f = [a.superview convertRect:cv.frame fromView:cv.superview];
    if (!CGRectEqualToRect(a.frame, f)) a.frame = f;
    a.room = cv.safeAreaInsets;
    UIColor *behind = [UIColor.systemGroupedBackgroundColor resolvedColorWithTraitCollection:cv.traitCollection];   // (as in the list: a column's own traits can make it another dark)
    if (![a.backgroundColor isEqual:behind]) a.backgroundColor = behind;
}
- (void)dropAlone:(NSString *)why {
    MSBDSR18Alone *a = self.alone;
    if (!a) return;
    self.alone = nil;
    a.under.accessibilityElementsHidden = NO;
    [a removeFromSuperview];
    SRLog([NSString stringWithFormat:@"ours alone: gone (%@)", why]);
}
// Something happened to the search (a letter, an answer, the field, a window): looked at now and for a while after it, as Settings' own views follow
// a moment later. While ours is there, slowly on: a text taken out by code tells nobody.
- (void)searchEvent {
    [self searchLook];
    if (!self.typed.length && !self.alone) return;
    self.lookUntil = CFAbsoluteTimeGetCurrent() + MSBD_SR18_ALONE_WATCH;
    [self searchLooks];
}
- (void)searchLooks {
    if (self.looking) return;
    double wait = CFAbsoluteTimeGetCurrent() < self.lookUntil ? 0.033 : 0.25;
    self.looking = YES;
    __weak MSBDSR18Sidebar *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        MSBDSR18Sidebar *me = weakSelf;
        me.looking = NO;
        [me searchLook];
        if (me.alone || (me.typed.length && CFAbsoluteTimeGetCurrent() < me.lookUntil)) [me searchLooks];
    });
}
- (void)answered:(NSUInteger)number {
    if (number != gSRQuery) return;   // (a newer question is out)
    gSRAnswered = number; gSRAnsweredAt = CFAbsoluteTimeGetCurrent();
    [self searchEvent];
}

// ---- our row's page in the detail column ----
// One visit at a time: a row of ours was asked for (a tap, a link) and its page is in the column until something else is. The highlight is not
// switched step by step: it is worked out from the visit (-syncHighlight) after every change and on every layout pass of the sidebar, so it is
// right again by itself when SwiftUI selects Apple's row on its own (after light / dark, for one).
- (BOOL)twoColumns {
    UISplitViewController *sp = SRSplitOf(self.sidebar);
    if (sp) return !sp.collapsed;
    if (self.sidebar.window) return NO;   // (below: a list not in its window yet; its scene says how wide it will be)
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) if ([sc isKindOfClass:[UIWindowScene class]]) return ((UIWindowScene *)sc).traitCollection.horizontalSizeClass == UIUserInterfaceSizeClassRegular;
    return NO;
}
// Where a row's page goes: the detail column's navigation; in one column the list's own.
- (UINavigationController *)pageNav {
    if (![self twoColumns]) return SROwner(self.sidebar).navigationController;
    UIViewController *c = [SRSplitOf(self.sidebar) viewControllerForColumn:UISplitViewControllerColumnSecondary];
    if ([c isKindOfClass:[UINavigationController class]]) return (UINavigationController *)c;
    for (UIViewController *k in c.childViewControllers) if ([k isKindOfClass:[UINavigationController class]]) return (UINavigationController *)k;
    return c.navigationController;
}
// The first page of ours among a navigation's pages (SwiftUI holds a pushed page in a controller of its own, so each is looked into); NSNotFound: none.
static UIViewController *SROursIn(UIViewController *vc) {
    if (objc_getAssociatedObject(vc, kSRPage)) return vc;
    for (UIViewController *c in vc.childViewControllers) { UIViewController *o = SROursIn(c); if (o) return o; }
    return nil;
}
static NSUInteger SRFirstOfOurs(UINavigationController *nav) {
    return nav ? [nav.viewControllers indexOfObjectPassingTest:^BOOL(UIViewController *vc, NSUInteger i, BOOL *stop) { return SROursIn(vc) != nil; }] : NSNotFound;
}
static BOOL SROnScreenIn(UIViewController *vc, UINavigationController *nav) {
    if (!vc.viewIfLoaded.window) return NO;
    while (vc && vc != nav) vc = vc.parentViewController;
    return vc != nil;
}
// A row asked for; the newest one counts. Served when the column can take a page: not while it moves, nor before SwiftUI has taken our last page
// into its controller (it is replaced then, not covered). No column to put it in: `giveBack` (a link goes to General).
// under: Apple's page that was given the link. It may not be in the column yet (a link from another page of Settings): SwiftUI is about to put it
// there, and a page of ours that is there first throws SwiftUI's column out of step for good (empty pages). So ours waits until it is on screen.
- (void)ask:(PSSpecifier *)row rest:(NSString *)rest link:(NSDictionary *)link under:(UIViewController *)under else:(void (^)(void))giveBack {
    NSUInteger number = ++self.asks;
    if (!under) { [self serve:number row:row rest:rest link:link under:nil else:giveBack tries:20]; return; }
    __weak MSBDSR18Sidebar *weakSelf = self; __weak UIViewController *weakUnder = under;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf serve:number row:row rest:rest link:link under:weakUnder else:giveBack tries:20]; });   // (after SwiftUI's own change of the column)
}
- (void)serve:(NSUInteger)number row:(PSSpecifier *)row rest:(NSString *)rest link:(NSDictionary *)link under:(UIViewController *)under else:(void (^)(void))giveBack tries:(int)left {
    if (number != self.asks) return;
    UINavigationController *nav = [self pageNav];
    MSBDSR18Visit *last = self.visit;
    BOOL settling = last && last.nav == nav && last.page && !last.settled && CFAbsoluteTimeGetCurrent() - last.began < 1.0;
    if (nav && left > 0 && (nav.transitionCoordinator || settling || (under && !SROnScreenIn(under, nav)))) {
        __weak MSBDSR18Sidebar *weakSelf = self; __weak UIViewController *weakUnder = under;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf serve:number row:row rest:rest link:link under:weakUnder else:giveBack tries:left - 1]; });
        return;
    }
    if (!nav) { SRLog([NSString stringWithFormat:@"open %@: no column to put it in%@", row.identifier, giveBack ? @": General's" : @""]); if (giveBack) giveBack(); return; }
    UIViewController *page = [self pageFor:row over:nav];
    if (!page) return;
    MSBDSR18Visit *v = [MSBDSR18Visit new];
    v.row = row.identifier; v.page = page; v.nav = nav; v.began = CFAbsoluteTimeGetCurrent(); v.lent = last.lent; v.oneColumn = ![self twoColumns];
    self.visit = v;
    [self syncHighlight];
    // (what stays in the column: Apple's pages below; ours from before and anything opened from it go)
    NSUInteger ours = SRFirstOfOurs(nav), all = nav.viewControllers.count, keep = ours == NSNotFound ? all : ours;
    BOOL two = [self twoColumns];
    SRLog([NSString stringWithFormat:@"open %@ (%@) %@ on %@ (%lu of %lu pages stay)", row.identifier, NSStringFromClass([page class]), two ? @"in the detail column" : @"in the one column", NSStringFromClass([nav class]), (unsigned long)keep, (unsigned long)all]);
    if (self.cover || MSBDSR18Uncovers(two, keep, all)) [self cover:nav for:page];
    void (^put)(void) = ^{
        if (self.visit != v) return;
        [nav pushViewController:page animated:!two];
        [self settle:v tries:20];
        if (link) [self forwardLink:link rest:rest ?: @"" to:page attempt:0];
    };
    if (keep == 0 || keep == all) { put(); return; }
    [nav popToViewController:nav.viewControllers[keep - 1] animated:NO];
    dispatch_async(dispatch_get_main_queue(), put);   // (SwiftUI's navigation takes note of the ones gone before it is given the next)
}
// One page of ours in place of another: a picture of the column, as it is on the glass now, over the column until the next page is on screen in it
// (common/SidebarRows18.h MSBDSR18Uncovers: why the page below comes up on the way). Nothing of the column's own is touched for it, and it goes by
// itself in any case. One that is there already stays, for the newest page: what is under it then is not to be seen either.
- (void)cover:(UINavigationController *)nav for:(UIViewController *)page {
#if DEBUG
    if (access("/tmp/msbd-sidebar18-nocover", F_OK) == 0) return;   // (as in 1.9.5.3)
#endif
    UIView *column = nav.viewIfLoaded;
    if (!column.window) return;
    if (!self.cover || self.cover.superview != column) {
        [self uncover:@"another column"];
        UIView *picture = [column snapshotViewAfterScreenUpdates:NO];   // (what the screen shows by now; nothing is laid out or drawn for it)
        if (!picture) return;
        picture.frame = column.bounds;
        picture.layer.zPosition = 1000;                // (over the column's bar as well, whichever of the two is put in last)
        picture.userInteractionEnabled = YES;          // (a touch meant for the page in the picture does not reach a row of the page below)
        picture.accessibilityElementsHidden = YES;
        [UIView performWithoutAnimation:^{ [column addSubview:picture]; }];
        self.cover = picture;
        self.coverAt = CFAbsoluteTimeGetCurrent();
        SRLog(@"the column's picture over it");
    }
    self.coverFor = page;
    [self coverLook:++self.coverSeries left:MSBD_SR18_COVER_LOOKS];
}
- (void)coverLook:(NSUInteger)series left:(int)left {
    __weak MSBDSR18Sidebar *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_SR18_COVER_LOOK * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf coverLooked:series left:left - 1]; });
}
- (void)coverLooked:(NSUInteger)series left:(int)left {
    UIView *column = self.cover.superview;
    if (!self.cover || series != self.coverSeries) return;   // (gone, or a newer page's looks go on)
    MSBDSR18Visit *v = self.visit;
    UIViewController *page = self.coverFor;
    BOOL wanted = page && v.page == page && column && v.nav.viewIfLoaded == column && [self twoColumns] && CGSizeEqualToSize(self.cover.bounds.size, column.bounds.size);
    BOOL there = wanted && SROnScreenIn(page, v.nav) && page.viewIfLoaded.bounds.size.height >= 1;
    if (MSBDSR18CoverGoes(wanted, there, v.nav.transitionCoordinator != nil, left)) [self uncover:there ? @"the page is there" : wanted ? @"the page did not come" : @"not wanted any more"];
    else [self coverLook:series left:left];
}
- (void)uncover:(NSString *)why {
    UIView *picture = self.cover;
    if (!picture) return;
    self.cover = nil;
    [picture removeFromSuperview];
    SRLog([NSString stringWithFormat:@"the column's picture off after %.0f ms: %@", (CFAbsoluteTimeGetCurrent() - self.coverAt) * 1000, why]);
}
// The row's page, made the way a list makes a row's page; told in plain words when it can't be.
- (UIViewController *)pageFor:(PSSpecifier *)row over:(UINavigationController *)nav {
    if (!self.host) self.host = [MSBDSR18Host new];
    UIViewController *page = nil;
    @try { page = [self.host controllerForSpecifier:row]; } @catch (NSException *e) { SRLog([NSString stringWithFormat:@"page of %@ threw %@", row.identifier, e.reason]); }
    if (page) {
        if (!page.title.length) page.title = row.name;
        objc_setAssociatedObject(page, kSRPage, row.identifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
        page.navigationItem.hidesBackButton = [self twoColumns];   // (15-17: a sidebar row's page is the column's first page: no Back to Apple's below it)
        return page;
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:row.name message:TX(@"This page can't be opened right now. Close Settings and try again.") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"OK") style:UIAlertActionStyleCancel handler:nil]];
    [nav presentViewController:a animated:YES completion:nil];
    return nil;
}
// SwiftUI's controller around our page is the column's page: the Back button is that one's too.
- (void)settle:(MSBDSR18Visit *)v tries:(int)left {
    UIViewController *page = v.page;
    UINavigationController *nav = v.nav;
    if (self.visit != v || !page || !nav) return;
    UIViewController *entry = MSBSSEntryOf(page, nav);
    if (entry.parentViewController == nav) {
        v.settled = YES;
        [self dress:v];
        if (entry != page) SRLog([NSString stringWithFormat:@"our page is held by %@", NSStringFromClass([entry class])]);
    } else if (left > 0) {
        __weak MSBDSR18Sidebar *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf settle:v tries:left - 1]; });
    }
}
// Back on our page: only in one column, and to the list it was opened from (SwiftUI puts its General page between the two, which no one opened).
- (void)dress:(MSBDSR18Visit *)v {
    UIViewController *page = v.page, *entry = page ? MSBSSEntryOf(page, v.nav) : nil;
    if (!entry) return;
    BOOL two = [self twoColumns];
    for (UIViewController *c in @[page, entry]) if (c.navigationItem.hidesBackButton != two) c.navigationItem.hidesBackButton = two;
    if (@available(iOS 16.0, *)) {
        UINavigationItem *item = entry.navigationItem;
        if (two) { if (item.backAction) item.backAction = nil; return; }
        if (item.backAction) return;
        __weak UIViewController *weakEntry = entry;
        item.backAction = [UIAction actionWithTitle:v.nav.viewControllers.firstObject.navigationItem.title ?: TX(@"Settings") image:nil identifier:nil handler:^(UIAction *a) {
            (void)a;
            [weakEntry.navigationController popToRootViewControllerAnimated:YES];
        }];
    }
}
// The column as it is now: SwiftUI takes the page along into another navigation when the window goes from two columns to one, and the visit with it.
- (void)takeStock:(NSString *)when {
    if (SRSplitOf(self.sidebar) && self.wide != [self twoColumns]) [self refreshRows];   // (the list stays the same object: its rows look different in one column)
    UINavigationController *nav = [self pageNav];
    NSUInteger at = SRFirstOfOurs(nav);
    if (at == NSNotFound) { [self sendOn:when]; return; }
    UIViewController *page = SROursIn(nav.viewControllers[at]);
    MSBDSR18Visit *v = self.visit;
    if ((v.page && v.page != page) || page == self.leaving) return;   // (another page of ours is on its way in, or this one on its way out)
    if (!v.page) {
        v = [MSBDSR18Visit new];
        v.row = objc_getAssociatedObject(page, kSRPage); v.page = page; v.began = CFAbsoluteTimeGetCurrent(); v.settled = YES; v.lent = self.lent;
        self.visit = v;
        SRLog([NSString stringWithFormat:@"%@ still open (%@)", v.row, when]);
    }
    v.nav = nav;
    [self dress:v];
    [self syncHighlight];
}
// The rest of a link to the page, once it is up (as General hands it to a page it pushed: the same dictionary, the rest of the path).
- (void)forwardLink:(NSDictionary *)link rest:(NSString *)rest to:(UIViewController *)page attempt:(int)attempt {
    if (!page) return;
    if (!page.view.window || page.navigationController.transitionCoordinator) {
        if (attempt < 20) {
            __weak MSBDSR18Sidebar *weakSelf = self; __weak UIViewController *weakPage = page;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf forwardLink:link rest:rest to:weakPage attempt:attempt + 1]; });
        }
        return;
    }
    NSMutableDictionary *d = [link isKindOfClass:[NSDictionary class]] ? [link mutableCopy] : [NSMutableDictionary dictionary];
    d[@"path"] = rest;
    if (rest.length && self.coverFor == page) [self uncover:@"its link goes on"];   // (a further page over ours keeps the looks from finding ours: the old page stayed for a second. No rest: the looks see when ours has its rows)
    SRLog([NSString stringWithFormat:@"link: rest \"%@\" to %@ (try %d)", rest, NSStringFromClass([page class]), attempt]);
    if ([page respondsToSelector:@selector(handleURL:withCompletion:)]) [(PSListController *)page handleURL:d withCompletion:nil];
}
// The highlight as the visit says: in two columns our row has it alone, and Apple's row that had it is remembered (`lent`); with no visit, or in one
// column (a tapped row is only lit for the moment), none of ours has it.
- (void)syncHighlight {
    MSBDSR18Visit *v = self.visit;
    UICollectionView *apple = self.sidebar;
    BOOL two = [self twoColumns], any = NO;
    for (MSBDSR18Slot *slot in [self slots]) {
        UICollectionView *ours = slot.footer.list;
        NSIndexPath *mine = v && two ? [self indexPathOf:v.row in:slot] : nil;
        if (mine) any = YES;
        for (NSIndexPath *ip in ours.indexPathsForSelectedItems) if (![ip isEqual:mine]) [ours deselectItemAtIndexPath:ip animated:!two];
        if (mine && SRHasItem(ours, mine) && ![ours.indexPathsForSelectedItems containsObject:mine]) [ours selectItemAtIndexPath:mine animated:NO scrollPosition:UICollectionViewScrollPositionNone];
    }
    if (!any) return;
    for (NSIndexPath *ip in apple.indexPathsForSelectedItems) { v.lent = ip; [apple deselectItemAtIndexPath:ip animated:NO]; }
}
- (BOOL)isGone:(NSIndexPath *)ip { return [self appleRowGone] && ip.section == gSRFlat.section && ip.item == gSRFlat.item; }
// The visit is over. back: Apple's row gets the highlight it lent, when no other row of Apple's has it by now.
- (void)endVisit:(MSBDSR18Visit *)v back:(BOOL)back {
    if (!v || v != self.visit) return;
    self.visit = nil;
    [self syncHighlight];
    UICollectionView *apple = self.sidebar;
    if (back && [self twoColumns] && !apple.indexPathsForSelectedItems.count && SRHasItem(apple, v.lent) && ![self isGone:v.lent]) [apple selectItemAtIndexPath:v.lent animated:NO scrollPosition:UICollectionViewScrollPositionNone];
    self.lent = v.lent;
    SRLog([NSString stringWithFormat:@"%@ left%@", v.row, back ? @"" : @": a row of Apple's was tapped"]);
    // (its window was widened: SwiftUI drops a page opened in one column, and shows Apple's; opened again beside the list)
    if (back && v.oneColumn && [self twoColumns]) { PSSpecifier *row = [self rowNamed:v.row]; if (row) [self ask:row rest:nil link:nil under:nil else:nil]; }
}
// A row of Apple's tapped. For another row SwiftUI puts its page in the column and ours goes with that; for the row whose page is below ours
// nothing changes for SwiftUI, so ours is taken off here.
- (void)appleRowTapped {
    MSBDSR18Visit *v = self.visit;
    if (!v) return;
    self.leaving = v.page;
    [self endVisit:v back:NO];
    [self clearColumn:v.nav tries:6];
}
- (void)clearColumn:(UINavigationController *)nav tries:(int)left {
    __weak MSBDSR18Sidebar *weakSelf = self; __weak UINavigationController *weakNav = nav;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UINavigationController *n = weakNav;
        NSUInteger ours = SRFirstOfOurs(n);
        if (weakSelf.visit || ours == NSNotFound || ours == 0) return;   // (another row of ours was opened meanwhile, or ours is gone)
        if (n.transitionCoordinator) { if (left > 0) [weakSelf clearColumn:n tries:left - 1]; return; }
        SRLog(@"our page taken off Apple's");
        [n popToViewController:n.viewControllers[ours - 1] animated:NO];
    });
}
// ---- Apple's page whose row has no room (0478b) ----
// A page of that class in a controller (SwiftUI's own around it looked into); its place among a navigation's pages, NSNotFound: not there.
static UIViewController *SRPageIn(UIViewController *vc, Class c) {
    if ([vc isKindOfClass:c]) return vc;
    for (UIViewController *k in vc.childViewControllers) { UIViewController *p = SRPageIn(k, c); if (p) return p; }
    return nil;
}
- (NSUInteger)placeOfApplePageIn:(UINavigationController *)nav {
    Class c = self.apple[@"page"] ? NSClassFromString(self.apple[@"page"]) : Nil;
    return nav && c ? [nav.viewControllers indexOfObjectPassingTest:^BOOL(UIViewController *vc, NSUInteger i, BOOL *stop) { return SRPageIn(vc, c) != nil; }] : NSNotFound;
}
// Apple's page is in the column with none of ours there (a link, a search result, Settings' memory of its last page): our page opened over it at its
// row that opens Apple's page. In one column Back from ours leads to the list; a swipe back that uncovers Apple's page goes on to the list too.
- (void)sendOn:(NSString *)when {
    if (!self.apple || gSRInPass) return;
    UINavigationController *nav = [self pageNav];
    NSUInteger at = [self placeOfApplePageIn:nav];
    if (at == NSNotFound) return;
    UIViewController *page = SRPageIn(nav.viewControllers[at], NSClassFromString(self.apple[@"page"]));
    BOOL ours = SRFirstOfOurs(nav) != NSNotFound || (self.visit && self.visit.nav == nav && self.visit.page);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (nav.transitionCoordinator || (!ours && self.sentOn.count && fabs(now - self.sentOn.lastObject.doubleValue) < 1.0)) {   // (the column moves, a finger may still turn back; or it is on its way already)
        if (self.looksAgain) return;
        self.looksAgain = YES;
        __weak MSBDSR18Sidebar *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ weakSelf.looksAgain = NO; [weakSelf sendOn:when]; });
        return;
    }
    if (!ours && page && page == self.sentPage && ![self twoColumns] && [self appleRowGone]) {
        SRLog(@"Apple's page uncovered in one column: to the list");
        [nav popToRootViewControllerAnimated:NO];
        return;
    }
    if (!self.sentOn) self.sentOn = [NSMutableArray array];
    [self.sentOn filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSNumber *t, id b) { return now - t.doubleValue < MSBD_SR18_SEND_ON_WITHIN && t.doubleValue <= now; }]];
    MSBDSR18Way way = MSBDSR18WayFor([self appleRowGone], ours, (int)self.sentOn.count);
    if (way == MSBDSR18Stay) return;
    PSSpecifier *row = [self rowNamed:self.apple[@"ours"]];
    if (way == MSBDSR18GiveUp || !row) { [self keepAppleRow:[NSString stringWithFormat:@"sent on %lu times", (unsigned long)self.sentOn.count]]; return; }
    [self.sentOn addObject:@(now)];
    self.sentPage = page;
    NSString *rest = self.appleRest.length && now - self.appleRestAt < 5 ? [NSString stringWithFormat:@"%@/%@", self.apple[@"path"], self.appleRest] : self.apple[@"path"];
    self.appleRest = nil;
    SRLog([NSString stringWithFormat:@"Apple's page %@ (%@): on to %@, %@", self.apple[@"page"], when, self.apple[@"ours"], rest]);
    __weak MSBDSR18Sidebar *weakSelf = self;
    [self ask:row rest:rest link:@{} under:page else:^{ [weakSelf keepAppleRow:@"no column for our page"]; }];
}
- (void)keepAppleRow:(NSString *)why {
    if (self.keepsRow) return;
    self.keepsRow = YES;
    SRLog([NSString stringWithFormat:@"Apple's row stays from now on: %@", why]);
    [self hideAppleRow];
}
// A link with a rest reaches Apple's page: for the one that is sent on, the rest goes along. NO: the page follows it itself (the page our row opened).
- (BOOL)takesLinkOf:(UIViewController *)page path:(NSString *)path {
    if (![self appleRowGone] || !path.length) return NO;
    UINavigationController *nav = [self pageNav];
    NSUInteger ours = SRFirstOfOurs(nav), at = NSNotFound;
    for (NSUInteger i = 0; i < nav.viewControllers.count && at == NSNotFound; i++) if (SRPageIn(nav.viewControllers[i], [page class]) == page) at = i;
    if (ours != NSNotFound && (at == NSNotFound || at > ours)) return NO;
    self.appleRest = path; self.appleRestAt = CFAbsoluteTimeGetCurrent();
    MSBDSR18Visit *v = self.visit;
    if (v.page && [v.row isEqualToString:self.apple[@"ours"]] && CFAbsoluteTimeGetCurrent() - v.began < 3) {   // (on its way already: the rest after it)
        NSString *rest = [NSString stringWithFormat:@"%@/%@", self.apple[@"path"], path];
        self.appleRest = nil;
        [self forwardLink:@{} rest:rest to:v.page attempt:0];
    } else if (v.page) {   // (under another page of ours: a new wish)
        PSSpecifier *row = [self rowNamed:self.apple[@"ours"]];
        self.appleRest = nil;
        if (row) [self ask:row rest:[NSString stringWithFormat:@"%@/%@", self.apple[@"path"], path] link:@{} under:nil else:nil];
    } else { __weak MSBDSR18Sidebar *weakSelf = self; dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf sendOn:@"its link"]; }); }
    return YES;
}
// Our page is off the screen: over when it is out of the column (Back in one column, the edge swipe, SwiftUI's own new page); a page opened from
// ours on top of it, or the whole column off screen, is not the end.
- (void)pageGone:(UIViewController *)page {
    MSBDSR18Visit *v = self.visit;
    if (!v || v.page != page) return;   // (our page now is another one, opened after that one went)
    UINavigationController *nav = page.navigationController ?: v.nav;
    if (nav && [nav.viewControllers containsObject:MSBSSEntryOf(page, nav)]) return;
    [self endVisit:v back:YES];
}
@end

// ---- the runtime hooks: the sidebar's data source (our footer view), its delegate (a tap on Apple's row), its -layoutSubviews, a page of ours gone ----
// SwiftUI's list coordinator is a generic Swift class, and its specializations (the sidebar's, the search results', every other SwiftUI list's in
// Settings: the Apps page...) share one method list, so hooking the sidebar's hooks them all: a method is hooked once. Each hook keeps the call it
// took the place of for itself (`was`) and always makes that one, whatever the class of the object: a page of Apple's or of another tweak with a
// method of its own that calls super comes through here too.
static NSMutableSet<NSValue *> *gSRMethods;   // (the methods hooked)
static void SRHook(Class c, SEL sel, id (^make)(IMP *was)) {
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m || [gSRMethods containsObject:[NSValue valueWithPointer:m]]) return;   // (ours already: through this class or one sharing its method list)
    IMP *was = (IMP *)calloc(1, sizeof(IMP));   // (kept as long as the hook: Settings' life)
    if (!was) return;
    MSHookMessageEx(c, sel, imp_implementationWithBlock(make(was)), was);
    if (!gSRMethods) gSRMethods = [NSMutableSet set];
    Method now = class_getInstanceMethod(c, sel);   // (the class's own method when it only inherited one before)
    [gSRMethods addObject:[NSValue valueWithPointer:now]];
    SRLog([NSString stringWithFormat:@"hooked %s on %s%@", sel_getName(sel), class_getName(c), now != m ? @" (a method of its own now)" : @""]);
}
static void SRHookViews(Class c) {
    SEL sel = @selector(collectionView:viewForSupplementaryElementOfKind:atIndexPath:);
    SRHook(c, sel, ^id(IMP *was) {
        return ^UICollectionReusableView *(id self, UICollectionView *cv, NSString *kind, NSIndexPath *ip) {
            BOOL one = [kind isEqualToString:kSRKindIn];
            if (!one && ![kind isEqualToString:kSRKind]) return ((UICollectionReusableView *(*)(id, SEL, id, id, id))*was)(self, sel, cv, kind, ip);
            if (gSR && cv && (cv == gSR.sidebar || cv == gSR.results)) return [gSR footerFor:cv kind:kind at:ip];
            return [cv dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:one ? SRReuse(0) : kind forIndexPath:ip];   // (an old list: an empty one)
        };
    });
}
static void SRHookTap(Class c) {
    SEL sel = @selector(collectionView:didSelectItemAtIndexPath:);
    SRHook(c, sel, ^id(IMP *was) {
        return ^void(id self, UICollectionView *cv, NSIndexPath *ip) {
            if (gSR && cv && (cv == gSR.sidebar || cv == gSR.results)) [gSR appleRowTapped];   // (a search result of Apple's too: the page it is on may lie under ours)
            ((void (*)(id, SEL, id, id))*was)(self, sel, cv, ip);
        };
    });
}
static void SRListLaidOut(UICollectionView *cv);
static void SRHookLayout(Class c) {
    SEL sel = @selector(layoutSubviews);
    SRHook(c, sel, ^id(IMP *was) {
        return ^void(UICollectionView *self) {
            ((void (*)(id, SEL))*was)(self, sel);
            SRListLaidOut(self);
        };
    });
}
static void SRHookGone(Class c) {
    SEL sel = @selector(viewDidDisappear:);
    SRHook(c, sel, ^id(IMP *was) {
        return ^void(UIViewController *self, BOOL animated) {
            ((void (*)(id, SEL, BOOL))*was)(self, sel, animated);
            // (looked at on the next turn, once the column is as it stays; the page that went is named: a link can open our next page before this
            //  runs -- SwiftUI shows General first --, and that one stays)
            if (gSR && self == gSR.visit.page) { UIViewController *gone = self; dispatch_async(dispatch_get_main_queue(), ^{ [gSR pageGone:gone]; }); }
        };
    });
}

// Settings' questions to its index (Core Spotlight's public call): when the newest one has been answered. The answer goes to Settings first, as it came.
static void SRHookQuery(void) {
    Class c = objc_getClass("CSSearchQuery");
    SEL sel = @selector(setCompletionHandler:);
    if (!MSBDG18Types(c, sel, "v", @[@"@?"])) return;   // (not as expected: by the time since the last letter)
    SRHook(c, sel, ^id(IMP *was) {
        return ^void(id self, void (^done)(NSError *)) {
            void (^then)(NSError *) = done;
            if (done && [NSThread isMainThread]) {
                NSUInteger number = ++gSRQuery;
                then = ^(NSError *e) { done(e); dispatch_async(dispatch_get_main_queue(), ^{ [gSR answered:number]; }); };
            }
            ((void (*)(id, SEL, id))*was)(self, sel, then);
        };
    });
}

static __weak UICollectionView *gSRRefused;   // (a list that is not as expected: said once)
static void SRAttach(UICollectionView *cv);
// ---- the sections of Settings' list, as its layout asks for them (0478) ----
// Where the list's layout is made, our block goes around its section provider: the section comes from Settings' own, and a footer of ours is
// added to it when it is one a group of ours comes after. Every other layout of Settings made so passes through as it is.
@interface MSBDSR18LayoutRef : NSObject
@property (nonatomic, weak) UICollectionViewLayout *layout;
@end
@implementation MSBDSR18LayoutRef
@end
static const void *kSRLayoutOurs = &kSRLayoutOurs;
static BOOL SRLayoutIsOurs(UICollectionViewLayout *lay) { return lay && objc_getAssociatedObject(lay, kSRLayoutOurs) != nil; }
static BOOL SRIsPrimaryList(UICollectionView *cv) { id ds = cv.dataSource; return ds && strstr(object_getClassName(ds), "PrimarySettingsListItemIdentifier") != NULL; }
static NSArray<NSNumber *> *SRRowsShown(UICollectionView *cv) {   // (the data source's own answer: inside a pass the list itself is not to be asked)
    id<UICollectionViewDataSource> ds = cv.dataSource;
    if (![ds respondsToSelector:@selector(numberOfSectionsInCollectionView:)] || ![ds respondsToSelector:@selector(collectionView:numberOfItemsInSection:)]) return @[];
    NSMutableArray *rows = [NSMutableArray array];
    for (NSInteger s = 0, n = [ds numberOfSectionsInCollectionView:cv]; s < n && s < 64; s++) [rows addObject:@([ds collectionView:cv numberOfItemsInSection:s])];
    return rows;
}
static void SRPass(UICollectionViewLayout *lay, NSInteger s, NSCollectionLayoutSection *sec) {
    if (![NSThread isMainThread] || !lay || SRHeld()) return;
    UICollectionView *cv = lay.collectionView;
    if (!cv) return;
    gSRInPass = YES;
    // (Settings' list, asking for the first time: ours in from its first picture on, checked as ever; not while another list has ours in use)
    if (s == 0 && cv != gSR.sidebar && cv != gSRRefused && !(gSR.sidebar && SRIsSidebar(gSR.sidebar)) && SRIsPrimaryList(cv)) {
        SRLog(@"sidebar found (its first pass)");
        static BOOL asked = NO;   // (the parts hand their rows over on the first turn, which can be after this list is on screen: asked for now)
        if (!asked) { asked = YES; [[NSNotificationCenter defaultCenter] postNotificationName:@"MSBDSidebar18NeedsRows" object:nil]; }
        SRAttach(cv);
        if (gSR.sidebar == cv) dispatch_async(dispatch_get_main_queue(), ^{ SRListLaidOut(cv); });
    }
    if (sec && cv == gSR.sidebar) [gSR pass:s section:sec];
    gSRInPass = NO;
}
static UICollectionViewCompositionalLayoutSectionProvider SRAround(UICollectionViewCompositionalLayoutSectionProvider was, MSBDSR18LayoutRef *ref) {
    return ^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) {
        NSCollectionLayoutSection *sec = was(s, env);
        SRPass(ref.layout, s, sec);
        return sec;
    };
}
static void SRHookLayoutMade(void) {
    Class c = objc_getClass("UICollectionViewCompositionalLayout");
    SEL one = @selector(initWithSectionProvider:), two = @selector(initWithSectionProvider:configuration:);
    if (!MSBDG18Types(c, one, "@", @[@"@?"]) || !MSBDG18Types(c, two, "@", @[@"@?", @"@"])) { SRLog(@"the layout's inits are not as expected: our rows at the end"); return; }
    SRHook(c, one, ^id(IMP *was) {
        return ^id(id self, UICollectionViewCompositionalLayoutSectionProvider provider) {
            MSBDSR18LayoutRef *ref = [MSBDSR18LayoutRef new];
            UICollectionViewLayout *lay = ((id (*)(id, SEL, id))*was)(self, one, provider ? SRAround(provider, ref) : nil);
            if (lay && provider) { ref.layout = lay; objc_setAssociatedObject(lay, kSRLayoutOurs, ref, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            return lay;
        };
    });
    SRHook(c, two, ^id(IMP *was) {
        return ^id(id self, UICollectionViewCompositionalLayoutSectionProvider provider, id configuration) {
            MSBDSR18LayoutRef *ref = [MSBDSR18LayoutRef new];
            UICollectionViewLayout *lay = ((id (*)(id, SEL, id, id))*was)(self, two, provider ? SRAround(provider, ref) : nil, configuration);
            if (lay && provider) { ref.layout = lay; objc_setAssociatedObject(lay, kSRLayoutOurs, ref, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            return lay;
        };
    });
}

// A list of Settings laid out (every SwiftUI list comes here: the shared method).
static void SRListLaidOut(UICollectionView *cv) {
    if (!gSR) return;
    if (cv == gSR.sidebar) { [gSR sidebarLaidOut]; return; }
    if (cv == gSR.results) { [gSR resultsLaidOut:cv]; return; }
    if (cv == gSRRefused || !SRIsSidebar(cv)) return;   // (only a list that is the first page of the sidebar's column)
    // (Settings' search results: another list in the column, while the field has text)
    if (SRSearchText(cv).length) { if (gSRLive == 1 && gSR.sidebar.window == cv.window) [gSR resultsLaidOut:cv]; return; }
    // (SwiftUI made a new sidebar -- one column or two, a size change, a new scene --: ours goes into it, once the one we had is not the one in use)
    if (!SRIsSidebar(gSR.sidebar)) { SRLog(@"a new sidebar"); SRAttach(cv); } else gSR.wordless = cv;
}

// The sidebar found: everything checked, then our footer in.
static void SRAttach(UICollectionView *cv) {
    if (!cv || (gSR && gSR.sidebar == cv && gSRLive == 1) || SRHeld()) return;
    id ds = cv.dataSource, dl = cv.delegate;
    SEL sup = @selector(collectionView:viewForSupplementaryElementOfKind:atIndexPath:), sel = @selector(collectionView:didSelectItemAtIndexPath:);
    Class pl = objc_getClass("PSListController");
    NSString *why = nil;
    if (![cv.collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]]) why = [NSString stringWithFormat:@"layout %@", NSStringFromClass([cv.collectionViewLayout class])];
    else if (!ds || !MSBDG18Types(object_getClass(ds), sup, "@", @[@"@", @"@", @"@"])) why = [NSString stringWithFormat:@"data source %@ has no supplementary call of the expected types", NSStringFromClass(object_getClass(ds))];
    else if (!dl || !MSBDG18Types(object_getClass(dl), sel, "v", @[@"@", @"@"])) why = [NSString stringWithFormat:@"delegate %@ has no selection call of the expected types", NSStringFromClass(object_getClass(dl))];
    else if (!MSBDG18Types(object_getClass(cv), @selector(layoutSubviews), "v", @[])) why = @"no -layoutSubviews of the expected types";
    else if (!pl || !MSBDG18Types(pl, @selector(viewDidDisappear:), "v", @[@"B"])) why = @"PSListController -viewDidDisappear: not as expected";
    if (why) { gSRRefused = cv; SRSetLive(0, !SRSplitOf(cv).collapsed, why); return; }   // (the record is of the two-column sidebar)
    SRHookViews(object_getClass(ds));
    SRHookTap(object_getClass(dl));
    SRHookLayout(object_getClass(cv));
    SRHookGone(pl);
    if (MSBD_SIDEBAR18_ALONE_SHIPPED) SRHookQuery();
    if (!gSR) gSR = [MSBDSR18Sidebar new];
    [gSR dropAlone:@"another list"];
    gSR.sidebar = cv; gSR.layout = nil; gSR.refRow = nil;
    for (MSBDSR18Slot *o in [gSR slots]) o.footer = nil;
    gSR.apple = MSBDSidebar18AppleRow();
    gSR.places = @[]; gSR.sections = nil; gSR.passed = nil; gSR.missed = 0; gSR.noPlaces = NO; gSR.askedModel = 0;
    SRRegister(cv);
    if (!gSRInPass) [gSR measure];   // (in the list's first pass: right after it, -sidebarLaidOut)
    if ([gSR readSections]) SRLog(@"Apple's rows known");
    [gSR refreshRows];
    SRSetLive(1, YES, [NSString stringWithFormat:@"%@, data source %@, %@", NSStringFromClass(object_getClass(cv)), NSStringFromClass(object_getClass(ds)), [gSR twoColumns] ? @"two columns" : @"one column"]);
    SRLog([NSString stringWithFormat:@"sidebar %p: %lu rows of ours, row %.1f, gap %.1f", cv, (unsigned long)gSR.rows.count, gSR.rowHeight, gSR.gap]);
}
static void SRFind(UIView *v, NSMutableArray *out) {
    if ([v isKindOfClass:[UICollectionView class]]) [out addObject:v];
    for (UIView *s in v.subviews) SRFind(s, out);
}
static UISplitViewController *SRFindSplit(UIViewController *vc) {
    if ([vc isKindOfClass:[UISplitViewController class]]) return (UISplitViewController *)vc;
    for (UIViewController *c in vc.childViewControllers) { UISplitViewController *s = SRFindSplit(c); if (s) return s; }
    return nil;
}
// Settings' windows walked for the sidebar's list as the window shows it now (two columns or one), and our rows' place kept true to it: in the
// sidebar while our footer is in the list in use, in General when the last look of a series finds no such list (a narrow window whose list is not
// there or not as expected). No window with Settings' columns yet: nothing decided.
static __weak UISplitViewController *gSRSplit;
static void SRLook(NSString *when, BOOL last) {
    if (SRHeld() || !MSBDG18Root()) return;
    if (!SRIsSidebar(gSR.sidebar)) {
        UICollectionView *best = nil;   // (two lists in the column while the search has text: the sidebar has Apple's sections, the results one)
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *w in ((UIWindowScene *)sc).windows) {
                UISplitViewController *sp = SRFindSplit(w.rootViewController);
                if (sp) gSRSplit = sp;
                NSMutableArray *cvs = [NSMutableArray array];
                SRFind(w, cvs);
                for (UICollectionView *cv in cvs) if (cv != gSRRefused && SRIsSidebar(cv) && (!best || cv.numberOfSections > best.numberOfSections)) best = cv;
            }
        }
        if (best) { SRLog([NSString stringWithFormat:@"sidebar found (%@)", when]); SRAttach(best); }
    }
    BOOL inUse = gSR.sidebar && [gSR isIn] && SRHoldsList(gSR.sidebar);
    int place = MSBDSR18PlaceAfter(gSRLive, inUse, last && gSRSplit);
    [gSR takeStock:when];
    [gSR searchEvent];
    if (place != gSRLive) SRSetLive(place, NO, [NSString stringWithFormat:@"%@, %@", when, gSRSplit.collapsed ? @"one column" : @"two columns"]);
}
// A series of looks (SwiftUI builds its lists a moment later); only the newest series decides at its end.
static void SRLookSeries(NSString *when, NSArray<NSNumber *> *after) {
    static int series = 0;
    int mine = ++series;
    SRLook(when, NO);
    for (NSNumber *d in after) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SRLook([NSString stringWithFormat:@"%@ +%.1f s", when, d.doubleValue], mine == series && d == after.lastObject);
    });
}
static void SRReload(void) { if (gSR.sidebar) [gSR refreshRows]; }
// (General asks for our rows' place while the list we are in is not the one in use: looked at again, a second apart at most)
static void SRPlaceDoubt(void) {
    static CFAbsoluteTime at;
    if (gSRLive != 1 || !gSR.sidebar || SRHoldsList(gSR.sidebar) || CFAbsoluteTimeGetCurrent() - at < 1.0) return;
    at = CFAbsoluteTimeGetCurrent();
    dispatch_async(dispatch_get_main_queue(), ^{ SRLookSeries(@"General asked", @[@0.3, @1.0]); });
}

// ---- Apple's row whose page ours shows: asked again, and Apple's page watched (0478b) ----
// Our page is the place for Apple's or not any more (StatusBarSettingsRow.x says when to look): Apple's row goes, or is back at once.
__attribute__((visibility("hidden"))) void MSBDSidebar18Recheck(void) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ MSBDSidebar18Recheck(); }); return; }
    if (!gSR.sidebar) return;
    gSR.apple = MSBDSidebar18AppleRow();
    [gSR hideAppleRow];
    if (gSR.apple) [gSR sendOn:@"looked again"];
}
// Apple's page class, once its bundle is loaded: seen as it comes up, and the rest of a link to it. (Without these the page is still found in the
// column after it is up: SRLook, -takeStock:.)
__attribute__((visibility("hidden"))) void MSBDSidebar18WatchPage(Class c) {
    SEL will = @selector(viewWillAppear:), url = @selector(handleURL:withCompletion:);
    if (!c || SRHeld() || !MSBDG18Root()) return;
    if (MSBDG18Types(c, will, "v", @[@"B"])) SRHook(c, will, ^id(IMP *was) {
        return ^void(UIViewController *self, BOOL animated) {
            ((void (*)(id, SEL, BOOL))*was)(self, will, animated);
            dispatch_async(dispatch_get_main_queue(), ^{ [gSR sendOn:@"it came up"]; });
        };
    });
    if (MSBDG18Types(c, url, "v", @[@"@", @"@?"])) SRHook(c, url, ^id(IMP *was) {
        return ^void(UIViewController *self, NSDictionary *link, void (^completion)(void)) {
            NSString *path = [link isKindOfClass:[NSDictionary class]] ? link[@"path"] : nil;
            if ([path isKindOfClass:[NSString class]] && [gSR takesLinkOf:self path:path]) { if (completion) completion(); return; }
            ((void (*)(id, SEL, id, id))*was)(self, url, link, completion);
        };
    });
}

// ---- start (iPadOS 18's SwiftUI root only) ----
// From the constructor: Settings makes its row providers and its list's layout before our start below (the runtime's calls only, nothing of UIKit's).
__attribute__((visibility("hidden"))) void MSBDSidebar18Early(void) {
    static BOOL early = NO;
    if (early || !MSBD_SIDEBAR18_IN_PLACE || !MSBDG18Root() || SRHeld()) return;
    early = YES;
    if (MSBDSM18Start()) {
        SRHookLayoutMade();
        if (!MSBDSH18Start(SRHook, SRFlatIn)) SRLog(@"the layout's calls are not as expected: Apple's rows keep their room");
    } else SRLog([NSString stringWithFormat:@"no places: %@", MSBDSM18Why()]);
}
__attribute__((visibility("hidden"))) void MSBDSidebar18Start(void) {
    static BOOL started = NO;
    if (started || !MSBDG18Root()) return;
    started = YES;
    if (SRHeld()) { MSBDSettingsSidebarRowsRecord(NO); return; }   // (held: our group in General, and the notices say so)
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSOperationQueue *q = [NSOperationQueue mainQueue];
    void (^look)(NSNotification *) = ^(NSNotification *n) { SRLookSeries(n.name, @[@0.3, @1.0, @2.5]); };
    [nc addObserverForName:UISceneDidActivateNotification object:nil queue:q usingBlock:look];
    [nc addObserverForName:UISceneWillEnterForegroundNotification object:nil queue:q usingBlock:look];
    [nc addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:q usingBlock:look];
    // (one column or two: UIKit says so when a split view changed; and the list comes on screen again when the pages above it are gone)
    [nc addObserverForName:UIViewControllerShowDetailTargetDidChangeNotification object:nil queue:q usingBlock:^(NSNotification *n) { SRLookSeries(@"columns changed", @[@0.3, @1.0]); }];
    [nc addObserverForName:@"UINavigationControllerDidShowViewControllerNotification" object:nil queue:q usingBlock:^(NSNotification *n) { SRLook(@"a page shown", NO); }];
    if (MSBD_SIDEBAR18_ALONE_SHIPPED) {
        // (the search: a letter typed, the field entered or left; a page about to come over the list or go from it)
        void (^typed)(NSNotification *) = ^(NSNotification *n) { if (gSR.sidebar && n.object && n.object == SRSearchFor(gSR.sidebar).searchBar.searchTextField) [gSR searchEvent]; };
        for (NSNotificationName name in @[UITextFieldTextDidBeginEditingNotification, UITextFieldTextDidChangeNotification, UITextFieldTextDidEndEditingNotification]) [nc addObserverForName:name object:nil queue:q usingBlock:typed];
        [nc addObserverForName:@"UINavigationControllerWillShowViewControllerNotification" object:nil queue:nil usingBlock:^(NSNotification *n) { (void)n; if (gSR.alone && [NSThread isMainThread]) [gSR placeAlone]; }];
    }
    dispatch_async(dispatch_get_main_queue(), ^{ SRLookSeries(@"start", @[@0.3, @1.0, @2.5]); });
}
// A link General's page was asked to follow, for one of our rows (StatusBarSettingsRow.x): our row's page opened as a tap opens it, with the rest
// of the link. NO: not now (no sidebar of ours, or no such row in it): General follows it itself. YES: taken; when the list does not come (a
// Settings just started; a narrow window opened by the link, whose list is only made when Back shows it), `giveBack` hands the link to General
// once our rows are there again: a link is never lost.
static BOOL SRLinkNow(NSString *ident, NSString *rest, NSDictionary *link, UIViewController *under, void (^giveBack)(void)) {
    PSSpecifier *row = [gSR rowNamed:ident];
    if (!row) { [gSR refreshRows]; row = [gSR rowNamed:ident]; }
    if (!row) { SRLog([NSString stringWithFormat:@"link %@: no such row of ours", ident]); return NO; }
    SRLog([NSString stringWithFormat:@"link %@ (rest \"%@\")", ident, rest]);
    UISearchController *sc = SRSearchFor(gSR.sidebar);
    if (sc.active) { sc.searchBar.text = @""; sc.active = NO; [gSR searchLook]; }
    [gSR ask:row rest:rest link:link under:under else:giveBack];
    return YES;
}
static BOOL SRListReady(void) { return gSRLive == 1 && gSR.sidebar && SRHoldsList(gSR.sidebar); }
static void SRLinkWait(NSString *ident, NSString *rest, NSDictionary *link, UIViewController *page, void (^giveBack)(void), int tries) {
    __weak UIViewController *under = page;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SRLook(@"a link", NO);
        if (SRListReady()) { if (!SRLinkNow(ident, rest, link, under, giveBack) && giveBack) giveBack(); return; }
        if (gSRLive != 0 && tries < (gSRSplit.collapsed ? 5 : 20)) { SRLinkWait(ident, rest, link, under, giveBack, tries + 1); return; }
        SRSetLive(0, NO, [NSString stringWithFormat:@"link %@: no sidebar of ours after %d tries", ident, tries]);   // (our rows back in General first)
        if (giveBack) giveBack();
    });
}
__attribute__((visibility("hidden"))) BOOL MSBDSidebar18OpenLink(NSString *ident, NSString *rest, NSDictionary *link, UIViewController *under, void (^giveBack)(void)) {
    if (!MSBDSidebar18Active()) return NO;
    SRLook(@"a link", NO);
    if (SRListReady()) return SRLinkNow(ident, rest, link, under, giveBack);
    SRLinkWait(ident, rest, link, under, giveBack, 1);
    return YES;
}
