// SidebarRows18.x -- iPadOS 18: our Settings rows in Settings' sidebar, after Apple's last row, the way 15-17 have them in the sidebar (brief 428,
// KT 21 Dec 2026). Rules (order, groups, search, links, place): common/SidebarRows18.h, tested on the Mac.
// iPadOS 18's sidebar is a SwiftUI List: a collection view whose rows SwiftUI makes from Settings' Swift providers and diffs on every update, so no row
// of ours can go into its list. What does go in, without adding a row or moving an index of Apple's: one footer of the sidebar's own compositional
// layout, after its last section (a layout-wide boundary supplementary item). Our rows are a small list in that footer, made like the sidebar's own:
// list cells with the sidebar's content and background configurations, Apple's rhythm and place (row height, section gap, the cards' edges: read
// from the sidebar's own layout), our icons, the Status Bar row's On / Off, the SSH and Home Bar switches.
// Thanks to yyyywaiwai's fork of PreferenceLoader for iOS 27 (LGPL-3.0, github.com/yyyywaiwai/preferenceloader): the layout-wide footer, a page in the
// detail column over Apple's and the highlight handed back after it are ideas of that project. The code here is written for this tweak.
//  - Rows: each part that has rows hands them over (MSBDSidebar18Provide: this tweak's Status Bar, Desktop, Windows & Multitasking, Lock Screen,
//    Optimize Performance and Web Apps rows; DockSettingsRow.x's Dock row; MacSettings.x's SSH, Home Bar, Pointer and Keyboard rows), the same
//    rows General had (common/General18Group.h), in 15-17's sidebar order and groups.
//  - A tap opens the row's page in the detail column (made the way a list makes a row's page: -controllerForSpecifier:), on top of the page shown
//    there, with no Back to it (15-17: a sidebar row's page is the column's first page); Apple's row loses its highlight while ours has it. A tap
//    on Apple's row takes ours away again (SwiftUI shows Apple's page; the same row as before: our page is taken off).
//  - A narrow window (one column): SwiftUI makes another list then, the first page of a column of its own (the split view's compact column); our
//    footer goes into that one, and a tap pushes the page on it, with Back, as Apple's rows do. Where that list is not there or not as expected
//    our rows are in General while the window is narrow (SRLook: the list in use decides, looked at again each time the columns change).
//  - Settings' search: Apple's results are a second list in the column, shown while the field has text; our rows whose titles have the text
//    follow Apple's results in it, made like them (icon, title, "MacStatusBar&Dock" under it), by the same kind of footer of that list's layout.
//  - Links: Settings' links to our pages stay prefs:root=General&path=<our row>[/...] (common/SettingsRoot.h, SpringBoard, Spotlight unchanged);
//    General's page hands them here (StatusBarSettingsRow.x's link hooks): our row's page opens as a tap opens it and gets the rest of the link.
//    No list of ours to open it from: General gets our rows and the link back.
//  - General keeps none of our rows while they are here (StatusBarSettingsRow.x, DockSettingsRow.x, MacSettings.x ask MSBDSidebar18Active).
// Checked before anything is done, else nothing of ours is in the sidebar and our group stays in General as before: the SwiftUI root; the sidebar
// = the collection view that is the first page of the split view's list column, with a compositional layout; its data source answers the
// supplementary-view call and its delegate the selection call with the types expected (runtime hooks of those two only, each type-checked; the
// collection view's -layoutSubviews to keep the footer in its layout; PSListController's -viewDidDisappear: to see our page leave). What the
// sidebar was is recorded per iPadOS build (SettingsRoot.h), for links that come before the sidebar is seen and for SpringBoard's notices
// ("Settings > Windows & Multitasking").
// Hold switch: MSBD_SIDEBAR18_SHIPPED (common/SidebarRows18.h); debug builds: /tmp/msbd-nosidebar18 = as if held (our group in General),
// /tmp/msbd-sidebar18-noonecolumn = as if a narrow window's list were not there.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <notify.h>
#import <unistd.h>
#include <substrate.h>
#import "../../common/CrossPartAPI.h"
#import "../../common/SidebarRows18.h"
#import "../../common/General18Group.h"
#import "../../common/SettingsRoot.h"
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
@interface MSBDSR18Host : PSListController   // (never shown: makes our rows' pages the way a list makes them)
@end
@implementation MSBDSR18Host
@end

#define kSRKind @"MSBD.SidebarRows18"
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
static int gSRLive = -1;   // (this Settings' sidebar: 1 our footer is in the list in use, 0 not: our rows in General, -1 not seen yet)
// record: said for the next Settings and the notices too (not for a list that is just not there now).
static void SRSetLive(int v, BOOL record, NSString *why) {
    if (record) MSBDSettingsSidebarRowsRecord(v == 1);
    if (gSRLive == v) return;
    gSRLive = v;
    SRLog([NSString stringWithFormat:@"sidebar: %@ (%@)", v == 1 ? @"our rows in it" : @"our rows in General", why]);
    [[NSNotificationCenter defaultCenter] postNotificationName:@"MSBDSidebar18Changed" object:nil];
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
@interface MSBDSR18Footer : UICollectionReusableView
@property (nonatomic, strong) UICollectionView *list;
@property (nonatomic) BOOL results;                                   // (in Settings' search results, not the sidebar)
@end
@interface MSBDSR18Sidebar : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, weak) UICollectionView *sidebar;
@property (nonatomic, weak) UICollectionViewLayout *layout;          // (the layout our footer item is in)
@property (nonatomic, strong) NSCollectionLayoutBoundarySupplementaryItem *item;
@property (nonatomic) CGFloat itemHeight, rowHeight, gap;
@property (nonatomic) CGFloat tail;                                   // (the sidebar's space after Apple's last section)
@property (nonatomic) CGFloat leading, trailing;                      // (Apple's cards' edges from the sidebar's edges)
@property (nonatomic, strong) NSIndexPath *refRow;                    // (the Apple row those are read from: its frame only)
@property (nonatomic) BOOL wide;                                      // (two columns, when our rows were last made)
@property (nonatomic) BOOL insetGrouped;                              // (Apple's sections as cards: inset grouped; else the plain sidebar look)
@property (nonatomic, strong) NSArray<PSSpecifier *> *rows;
@property (nonatomic, strong) NSArray<NSArray<PSSpecifier *> *> *shown;
@property (nonatomic, weak) MSBDSR18Footer *footer;
// (Settings' search results: their list, our footer item in it, the text, our rows found)
@property (nonatomic, weak) UICollectionView *results;
@property (nonatomic, weak) UICollectionViewLayout *resultsLayout;
@property (nonatomic, strong) NSCollectionLayoutBoundarySupplementaryItem *resultsItem;
@property (nonatomic) CGFloat resultsHeight, resultRowHeight;
@property (nonatomic, copy) NSString *search;
@property (nonatomic, strong) NSArray<PSSpecifier *> *found;
@property (nonatomic, weak) MSBDSR18Footer *resultsFooter;
@property (nonatomic, strong) MSBDSR18Visit *visit;                   // (nil: no page of ours in the column)
@property (nonatomic, strong) NSIndexPath *lent;                      // (as in the last visit)
@property (nonatomic, weak) UIViewController *leaving;                // (our page a tap on Apple's row takes off)
@property (nonatomic) NSUInteger asks;                                // (rows asked for so far: the newest counts)
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSArray *> *asked;   // (our switches: what was asked for, when)
@property (nonatomic, strong) MSBDSR18Host *host;
@property (nonatomic, strong) UICollectionViewCellRegistration *cellReg, *resultReg;
- (void)applyItem;
- (void)applyResultsItem;
- (void)syncHighlight;
- (void)takeStock:(NSString *)when;
@end
static MSBDSR18Sidebar *gSR;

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

@implementation MSBDSR18Footer
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        __weak MSBDSR18Footer *weakSelf = self;
        UICollectionViewCompositionalLayout *lay = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) {
            return [weakSelf sectionAt:s environment:env];
        }];
        _list = [[UICollectionView alloc] initWithFrame:self.bounds collectionViewLayout:lay];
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
        __weak UICollectionView *apple = c.results;
        lc.itemSeparatorHandler = ^UIListSeparatorConfiguration *(NSIndexPath *ip, UIListSeparatorConfiguration *conf) {
            UIListSeparatorConfiguration *x = [conf copy];
            UICollectionView *a = apple;
            if (ip.item == 0 && a.numberOfSections > 0 && [a numberOfItemsInSection:a.numberOfSections - 1] > 0) x.topSeparatorVisibility = UIListSeparatorVisibilityHidden;   // (Apple's last row has its line)
            return x;
        };
        return [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env];
    }
    NSCollectionLayoutSection *sec = [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env];
    NSInteger n = (NSInteger)c.shown.count;
    sec.contentInsetsReference = UIContentInsetsReferenceNone;
    sec.contentInsets = NSDirectionalEdgeInsetsMake(s == 0 ? MAX(0, c.gap - c.tail) : c.gap, c.leading, s == n - 1 ? c.tail : 0, c.trailing);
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
    CGFloat have = res ? c.resultsHeight : c.itemHeight;
    if ((res ? c.resultsFooter : c.footer) != self || h < 1 || !have || fabs(h - have) < 0.5) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        CGFloat now = res ? c.resultsHeight : c.itemHeight;
        if ((res ? c.resultsFooter : c.footer) != self || !now || fabs(h - now) < 0.5) return;
        if (res) { c.resultsHeight = h; [c applyResultsItem]; }
        else { c.itemHeight = h; [c applyItem]; }
    });
}
@end

static void SRHookViews(Class c);

@implementation MSBDSR18Sidebar
- (instancetype)init {
    if ((self = [super init])) {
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
    }
    return self;
}
- (BOOL)isResults:(UICollectionView *)list { return list && list == self.resultsFooter.list; }
- (PSSpecifier *)rowAt:(NSIndexPath *)ip in:(UICollectionView *)list {
    if ([self isResults:list]) return ip.section == 0 && ip.item < (NSInteger)self.found.count ? self.found[ip.item] : nil;
    return ip.section < (NSInteger)self.shown.count && ip.item < (NSInteger)self.shown[ip.section].count ? self.shown[ip.section][ip.item] : nil;
}
- (PSSpecifier *)rowNamed:(NSString *)ident {
    for (PSSpecifier *sp in self.rows) if ([sp.identifier isEqualToString:ident]) return sp;
    return nil;
}
- (NSIndexPath *)indexPathOf:(NSString *)ident {
    for (NSUInteger s = 0; s < self.shown.count; s++) for (NSUInteger i = 0; i < self.shown[s].count; i++) if ([self.shown[s][i].identifier isEqualToString:ident]) return [NSIndexPath indexPathForItem:(NSInteger)i inSection:(NSInteger)s];
    return nil;
}
static BOOL SRIsSwitch(PSSpecifier *sp) { return [sp respondsToSelector:@selector(cellType)] && [sp cellType] == 6; }   // (6: PSSwitchCell)
- (void)configureCell:(UICollectionViewListCell *)cell row:(PSSpecifier *)sp result:(BOOL)result {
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
    cell.backgroundConfiguration = bg;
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
        } else b = state.isHighlighted ? [bg updatedConfigurationForState:state] : [bg copy];   // (pressed: the list's own grey)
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
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv { return [self isResults:cv] ? (self.found.count ? 1 : 0) : (NSInteger)self.shown.count; }
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s {
    if ([self isResults:cv]) return s == 0 ? (NSInteger)self.found.count : 0;
    return s < (NSInteger)self.shown.count ? (NSInteger)self.shown[s].count : 0;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    return [cv dequeueConfiguredReusableCellWithRegistration:[self isResults:cv] ? self.resultReg : self.cellReg forIndexPath:ip item:[self rowAt:ip in:cv]];
}
- (BOOL)collectionView:(UICollectionView *)cv shouldSelectItemAtIndexPath:(NSIndexPath *)ip { PSSpecifier *sp = [self rowAt:ip in:cv]; return sp && !SRIsSwitch(sp); }
- (BOOL)collectionView:(UICollectionView *)cv shouldHighlightItemAtIndexPath:(NSIndexPath *)ip { PSSpecifier *sp = [self rowAt:ip in:cv]; return sp && !SRIsSwitch(sp); }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
    PSSpecifier *sp = [self rowAt:ip in:cv];
    if ([self isResults:cv]) [cv deselectItemAtIndexPath:ip animated:YES];   // (a result opens its page; the highlight goes to our row in the sidebar)
    if (sp) [self ask:sp rest:nil link:nil under:nil else:nil];
}

// Our rows in their groups; the footer's height from Apple's own rhythm (first group: Apple's gap less the space already after Apple's last
// section; that space again after our last: the same sum as a gap per group).
- (void)refreshRows {
    self.wide = [self twoColumns];
    self.rows = SRAllRows();
    NSMutableArray *ids = [NSMutableArray array];
    for (PSSpecifier *sp in self.rows) [ids addObject:sp.identifier];
    NSMutableArray *shown = [NSMutableArray array];
    for (NSArray<NSString *> *g in MSBDSR18Groups(ids)) {
        NSMutableArray *rows = [NSMutableArray array];
        for (NSString *i in g) for (PSSpecifier *sp in self.rows) if ([sp.identifier isEqualToString:i]) { [rows addObject:sp]; break; }
        [shown addObject:rows];
    }
    self.shown = shown;
    NSUInteger n = 0; for (NSArray *g in shown) n += g.count;
    self.itemHeight = n ? n * self.rowHeight + shown.count * self.gap : 0;
    [self.footer.list reloadData];
    [self.footer.list.collectionViewLayout invalidateLayout];
    [self applyItem];
    [self syncHighlight];
    if (self.results) [self refreshResults];
}
// Our rows whose titles have the search text, after Apple's results.
- (void)refreshResults {
    NSMutableArray *found = [NSMutableArray array];
    if (self.search.length) for (PSSpecifier *sp in self.rows) if (MSBDSR18Shows(sp.name, self.search)) [found addObject:sp];
    self.found = found;
    self.resultsHeight = found.count * self.resultRowHeight;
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
        if (s > 1 && prevLast && gap < 0) { CGFloat g = CGRectGetMinY(a0.frame) - CGRectGetMaxY(prevLast.frame); if (g >= 0 && g < 80) gap = g; }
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
    UICollectionView *cv = res ? self.results : self.sidebar;
    if (![cv.collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]]) return;
    UICollectionViewCompositionalLayout *lay = (UICollectionViewCompositionalLayout *)cv.collectionViewLayout;
    CGFloat height = res ? self.resultsHeight : self.itemHeight;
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
- (UICollectionReusableView *)footerFor:(UICollectionView *)cv at:(NSIndexPath *)ip {
    MSBDSR18Footer *f = (MSBDSR18Footer *)[cv dequeueReusableSupplementaryViewOfKind:kSRKind withReuseIdentifier:kSRKind forIndexPath:ip];
    if (![f isKindOfClass:[MSBDSR18Footer class]]) return f;
    BOOL res = cv == self.results && cv;
    if (cv != self.sidebar && !res) return f;
    f.results = res;
    if (res) self.resultsFooter = f; else self.footer = f;
    f.list.dataSource = self;
    f.list.delegate = self;
    [f.list reloadData];
    [f.list.collectionViewLayout invalidateLayout];
    f.list.semanticContentAttribute = cv.semanticContentAttribute;   // (the same writing direction as the list it is in)
    if (!res) dispatch_async(dispatch_get_main_queue(), ^{ [self syncHighlight]; });
    return f;
}
// Each layout pass of the sidebar: our cards at Apple's edges (they move with the window's size), our item still in its layout.
- (void)sidebarLaidOut {
    UICollectionView *cv = self.sidebar;
    NSIndexPath *r = self.refRow;
    if (!r) {   // (attached before Apple's rows were there: measured now)
        [self measure];
        if (self.refRow) { [self refreshRows]; [self.footer.list.collectionViewLayout invalidateLayout]; }
    } else if (SRHasItem(cv, r)) {
        CGRect f = [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:r].frame;
        double l = 0, t = 0;
        MSBDSR18Edges(CGRectGetMinX(f), CGRectGetMaxX(f), cv.bounds.size.width, &l, &t);
        if (f.size.width > 0 && (fabs(l - self.leading) >= 0.5 || fabs(t - self.trailing) >= 0.5)) {
            self.leading = l; self.trailing = t;
            [self.footer.list.collectionViewLayout invalidateLayout];
        }
    }
    [self applyItem];
    MSBDSR18Visit *v = self.visit;
    if (v && !v.page) [self endVisit:v back:YES];   // (our page is no more, however it went)
    else if (v) [self syncHighlight];
}
// Each layout pass of Settings' search results (a list of their own in the sidebar's column, while the field has text): our rows found, our
// item in its layout. A new results list is checked as the sidebar was (its data source is another class) before anything is done.
- (void)resultsLaidOut:(UICollectionView *)cv {
    if (cv != self.results) {
        id ds = cv.dataSource;
        SEL sup = @selector(collectionView:viewForSupplementaryElementOfKind:atIndexPath:);
        if (![cv.collectionViewLayout isKindOfClass:[UICollectionViewCompositionalLayout class]] || !ds || !MSBDG18Types(object_getClass(ds), sup, "@", @[@"@", @"@", @"@"])) {
            static __weak UICollectionView *told;
            if (told != cv) { told = cv; SRLog([NSString stringWithFormat:@"search results %@ (%@) not as expected: ours not in them", NSStringFromClass([cv.collectionViewLayout class]), NSStringFromClass(object_getClass(ds))]); }
            return;
        }
        SRHookViews(object_getClass(ds));
        [cv registerClass:[MSBDSR18Footer class] forSupplementaryViewOfKind:kSRKind withReuseIdentifier:kSRKind];
        self.results = cv; self.resultsLayout = nil; self.resultsFooter = nil; self.resultsItem = nil; self.search = @"";
        SRLog([NSString stringWithFormat:@"search results %p (%@)", cv, NSStringFromClass(object_getClass(ds))]);
    }
    if (cv.numberOfSections > 0 && [cv numberOfItemsInSection:0] > 0) {   // (Apple's result row's height: ours alike)
        UICollectionViewLayoutAttributes *a = [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]];
        if (a.frame.size.height > 30 && a.frame.size.height < 120) self.resultRowHeight = a.frame.size.height;
    }
    NSString *t = SRSearchText(cv);
    if (![t isEqualToString:self.search ?: @""]) { self.search = t; [self refreshResults]; return; }
    [self applyResultsItem];
}

// ---- our row's page in the detail column ----
// One visit at a time: a row of ours was asked for (a tap, a link) and its page is in the column until something else is. The highlight is not
// switched step by step: it is worked out from the visit (-syncHighlight) after every change and on every layout pass of the sidebar, so it is
// right again by itself when SwiftUI selects Apple's row on its own (after light / dark, for one).
- (BOOL)twoColumns { UISplitViewController *sp = SRSplitOf(self.sidebar); return sp && !sp.collapsed; }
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
    UIAlertController *a = [UIAlertController alertControllerWithTitle:row.name message:@"This page can't be opened right now. Close Settings and try again." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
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
        item.backAction = [UIAction actionWithTitle:v.nav.viewControllers.firstObject.navigationItem.title ?: @"Settings" image:nil identifier:nil handler:^(UIAction *a) {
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
    if (at == NSNotFound) return;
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
    SRLog([NSString stringWithFormat:@"link: rest \"%@\" to %@ (try %d)", rest, NSStringFromClass([page class]), attempt]);
    if ([page respondsToSelector:@selector(handleURL:withCompletion:)]) [(PSListController *)page handleURL:d withCompletion:nil];
}
// The highlight as the visit says: in two columns our row has it alone, and Apple's row that had it is remembered (`lent`); with no visit, or in one
// column (a tapped row is only lit for the moment), none of ours has it.
- (void)syncHighlight {
    MSBDSR18Visit *v = self.visit;
    UICollectionView *ours = self.footer.list, *apple = self.sidebar;
    BOOL two = [self twoColumns];
    NSIndexPath *mine = v && two ? [self indexPathOf:v.row] : nil;
    for (NSIndexPath *ip in ours.indexPathsForSelectedItems) if (![ip isEqual:mine]) [ours deselectItemAtIndexPath:ip animated:!two];
    if (!mine) return;
    if (SRHasItem(ours, mine) && ![ours.indexPathsForSelectedItems containsObject:mine]) [ours selectItemAtIndexPath:mine animated:NO scrollPosition:UICollectionViewScrollPositionNone];
    for (NSIndexPath *ip in apple.indexPathsForSelectedItems) { v.lent = ip; [apple deselectItemAtIndexPath:ip animated:NO]; }
}
// The visit is over. back: Apple's row gets the highlight it lent, when no other row of Apple's has it by now.
- (void)endVisit:(MSBDSR18Visit *)v back:(BOOL)back {
    if (!v || v != self.visit) return;
    self.visit = nil;
    [self syncHighlight];
    UICollectionView *apple = self.sidebar;
    if (back && [self twoColumns] && !apple.indexPathsForSelectedItems.count && SRHasItem(apple, v.lent)) [apple selectItemAtIndexPath:v.lent animated:NO scrollPosition:UICollectionViewScrollPositionNone];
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
            if (![kind isEqualToString:kSRKind]) return ((UICollectionReusableView *(*)(id, SEL, id, id, id))*was)(self, sel, cv, kind, ip);
            if (gSR && cv && (cv == gSR.sidebar || cv == gSR.results)) return [gSR footerFor:cv at:ip];
            return [cv dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:kind forIndexPath:ip];   // (an old list: an empty one)
        };
    });
}
static void SRHookTap(Class c) {
    SEL sel = @selector(collectionView:didSelectItemAtIndexPath:);
    SRHook(c, sel, ^id(IMP *was) {
        return ^void(id self, UICollectionView *cv, NSIndexPath *ip) {
            if (gSR && cv == gSR.sidebar) [gSR appleRowTapped];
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

static __weak UICollectionView *gSRRefused;   // (a list that is not as expected: said once)
static void SRAttach(UICollectionView *cv);
// A list of Settings laid out (every SwiftUI list comes here: the shared method).
static void SRListLaidOut(UICollectionView *cv) {
    if (!gSR) return;
    if (cv == gSR.sidebar) { [gSR sidebarLaidOut]; return; }
    if (cv == gSR.results) { [gSR resultsLaidOut:cv]; return; }
    if (cv == gSRRefused || !SRIsSidebar(cv)) return;   // (only a list that is the first page of the sidebar's column)
    // (Settings' search results: another list in the column, while the field has text)
    if (SRSearchText(cv).length) { if (gSRLive == 1 && gSR.sidebar.window == cv.window) [gSR resultsLaidOut:cv]; return; }
    // (SwiftUI made a new sidebar -- one column or two, a size change, a new scene --: ours goes into it, once the one we had is not the one in use)
    if (!SRIsSidebar(gSR.sidebar)) { SRLog(@"a new sidebar"); SRAttach(cv); }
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
    if (!gSR) gSR = [MSBDSR18Sidebar new];
    gSR.sidebar = cv; gSR.layout = nil; gSR.footer = nil; gSR.refRow = nil;
    [cv registerClass:[MSBDSR18Footer class] forSupplementaryViewOfKind:kSRKind withReuseIdentifier:kSRKind];
    [gSR measure];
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
    BOOL inUse = gSR.sidebar && gSR.item && SRHoldsList(gSR.sidebar);
    int place = MSBDSR18PlaceAfter(gSRLive, inUse, last && gSRSplit);
    [gSR takeStock:when];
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

// ---- start (iPadOS 18's SwiftUI root only) ----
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
    if (sc.active) { sc.searchBar.text = @""; sc.active = NO; }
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
