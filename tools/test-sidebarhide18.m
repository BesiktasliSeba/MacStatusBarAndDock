// Mac test of one row without room in a UIKit list (statusbar/macstatusbarsettings/SidebarHide18.m, brief 0478b): the real file in Mac Catalyst's UIKit,
// in a list like Settings' sidebar on iPadOS 18 (cards, lines, rows that size themselves). After every step the list on screen is compared with what
// a list without that row would show: its rows one under the other, a line between two rows unless one of them is lit, round corners on the card's
// first and last, everything below moved up by one row; nothing of the row to touch or to focus.
#import "../statusbar/macstatusbarsettings/SidebarHide18.h"
#import <objc/runtime.h>
#import <objc/message.h>
static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL %s\n", what.UTF8String); } }
static UICollectionViewLayout *gLay; static MSBDSH18Row gRow;
static MSBDSH18Row Which(UICollectionViewLayout *l) { return l == gLay ? gRow : MSBDSH18_NONE; }
static void Hook(Class c, SEL sel, id (^make)(IMP *)) {
    IMP *was = calloc(1, sizeof(IMP));
    Method m = class_getInstanceMethod(c, sel);
    *was = method_getImplementation(m);
    IMP now = imp_implementationWithBlock(make(was));
    if (!class_addMethod(c, sel, now, method_getTypeEncoding(m))) method_setImplementation(m, now);
}
@interface Src : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) NSMutableArray<NSString *> *names;
@property (nonatomic) NSInteger before;   // (rows in the card above)
@property (nonatomic, copy) NSString *tall;   // (a row with two lines of text)
@end
@implementation Src { UICollectionViewCellRegistration *_r; }
- (instancetype)init {
    if ((self = [super init])) {
        _names = [@[@"General", @"Home Screen", @"Multitasking", @"Wallpaper"] mutableCopy]; _before = 2;
        _r = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class] configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *ip, NSString *item) {
            UIListContentConfiguration *c = [UIListContentConfiguration cellConfiguration];
            c.text = [item isEqualToString:self.tall] ? [item stringByAppendingString:@"\n2"] : item;
            cell.contentConfiguration = c;
        }];
    }
    return self;
}
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv { return 3; }
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s { return s == 1 ? (NSInteger)self.names.count : s == 0 ? self.before : 2; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    return [cv dequeueConfiguredReusableCellWithRegistration:_r forIndexPath:ip item:ip.section == 1 ? self.names[ip.item] : [NSString stringWithFormat:@"%ld.%ld", (long)ip.section, (long)ip.item]];
}
@end
// Settings' list after a link to the page of the row without room: SwiftUI has that row lit, and lights it again each time its cell is made; ours takes the
// light away on every layout pass (SidebarRows18.x -syncHighlight). That must come to rest.
static BOOL gLinked; static int gPasses;
@interface List : UICollectionView
@end
@implementation List
- (void)layoutSubviews {
    [super layoutSubviews];
    if (++gPasses > 1000 && gLinked) { printf("FAIL the list never comes to rest after a link to the row without room\n"); exit(1); }
    if (!gLinked || gRow.section == NSNotFound) return;
    NSIndexPath *ip = [NSIndexPath indexPathForItem:gRow.item inSection:gRow.section];
    if ([self.indexPathsForSelectedItems containsObject:ip]) [self deselectItemAtIndexPath:ip animated:NO];
}
@end
@implementation Src (Lit)
- (void)collectionView:(UICollectionView *)v willDisplayCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)ip {
    if (gLinked && ip.section == gRow.section && ip.item == gRow.item) [v selectItemAtIndexPath:ip animated:NO scrollPosition:UICollectionViewScrollPositionNone];
}
@end
static UICollectionView *cv; static Src *src; static NSInteger gDown = -1;   // (gDown: the row under a finger; UIKit leaves the lines as they are then)
#define IP(i) [NSIndexPath indexPathForItem:i inSection:1]
#define BOTTOM_LINE @"UICollectionViewListLayoutElementKindBottomSeparator"
static void Settle(void) { [cv layoutIfNeeded]; for (int t = 0; t < 2; t++) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]]; [cv layoutIfNeeded]; } }
static NSString *Name(UICollectionViewCell *c) { return [((UIListContentConfiguration *)((UICollectionViewListCell *)c).contentConfiguration).text componentsSeparatedByString:@"\n"].firstObject; }
static void Show(NSString *what) {
    Settle();
    NSInteger gone = gRow.section == NSNotFound ? -1 : gRow.item;
    NSMutableArray<NSNumber *> *left = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)src.names.count; i++) if (i != gone) [left addObject:@(i)];
    // the rows on screen, one under the other, and none of the one without room
    NSMutableDictionary<NSNumber *, UICollectionViewCell *> *cells = [NSMutableDictionary dictionary];
    for (UICollectionViewCell *c in cv.visibleCells) { NSIndexPath *p = [cv indexPathForCell:c]; if (p.section == 1 && !c.hidden && c.alpha > 0 && c.frame.size.height >= 0.5) cells[@(p.item)] = c; }
    Check([[cells.allKeys sortedArrayUsingSelector:@selector(compare:)] isEqualToArray:left], [NSString stringWithFormat:@"%@: rows on screen %@, want %@", what, [[cells.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "], [left componentsJoinedByString:@" "]]);
    for (UICollectionViewCell *c in cv.visibleCells) Check(!c.hidden && c.alpha > 0 && c.frame.size.height >= 0.5, [NSString stringWithFormat:@"%@: a row made without room (%@)", what, Name(c)]);
    NSSet<NSIndexPath *> *lit = [NSSet setWithArray:cv.indexPathsForSelectedItems ?: @[]];
    CGFloat y = -1;
    NSMutableSet<NSNumber *> *wantLines = [NSMutableSet set], *lines = [NSMutableSet set];
    for (NSUInteger k = 0; k < left.count; k++) {
        UICollectionViewCell *c = cells[left[k]];
        if (!c) continue;
        Check([Name(c) isEqualToString:src.names[left[k].integerValue]], [NSString stringWithFormat:@"%@: row %@ says %@", what, left[k], Name(c)]);
        if (y >= 0) Check(fabs(CGRectGetMinY(c.frame) - y) < 0.6, [NSString stringWithFormat:@"%@: %@ at %.1f, want %.1f", what, Name(c), CGRectGetMinY(c.frame), y]);
        y = CGRectGetMaxY(c.frame);
        unsigned long corners = ((unsigned long (*)(id, SEL))objc_msgSend)([gLay layoutAttributesForItemAtIndexPath:IP(left[k].integerValue)], NSSelectorFromString(@"_maskedCorners"));
        unsigned long want = (k == 0 ? 3 : 0) | (k + 1 == left.count ? 0xc : 0);
        Check(corners == want, [NSString stringWithFormat:@"%@: %@'s round corners %lx, want %lx", what, Name(c), corners, want]);
        if (k + 1 < left.count && ![lit containsObject:IP(left[k].integerValue)] && ![lit containsObject:IP(left[k + 1].integerValue)]) [wantLines addObject:@(round(y))];
    }
    CGFloat top = cells.count ? CGRectGetMinY(cells[left[0]].frame) : 0;
    for (UIView *v in cv.subviews) if (!v.hidden && v.alpha > 0 && [@(object_getClassName(v)) containsString:@"Separator"] && CGRectGetMinY(v.frame) > top && CGRectGetMinY(v.frame) < y + 10) {
        NSNumber *at = @(round(CGRectGetMaxY(v.frame)));
        Check(![lines containsObject:at], [NSString stringWithFormat:@"%@: two lines at %@", what, at]);
        [lines addObject:at];
    }
    Check([lines isEqualToSet:wantLines], [NSString stringWithFormat:@"%@: lines at %@, want %@", what, [[lines.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "], [[wantLines.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "]]);
    // the list as high as its rows, the next card as far below as ever
    UICollectionViewLayoutAttributes *next = [gLay layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:2]], *prev = [gLay layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:src.before - 1 inSection:0]];
    Check(fabs((CGRectGetMinY(next.frame) - y) - (top - CGRectGetMaxY(prev.frame))) < 0.6, [NSString stringWithFormat:@"%@: the gap below the card %.1f, above it %.1f", what, CGRectGetMinY(next.frame) - y, top - CGRectGetMaxY(prev.frame)]);
    // nothing to touch, nothing to focus
    if (gone < 0) return;
    BOOL touched = NO, focused = NO;
    for (CGFloat t = top - 2; t < y + 2; t += 0.25) if ([[cv indexPathForItemAtPoint:CGPointMake(100, t)] isEqual:IP(gone)]) touched = YES;
    // (a cell UIKit has put aside for later is among them, hidden: the focus takes no hidden view)
    for (id<UIFocusItem> f in [cv focusItemsInRect:CGRectMake(0, 0, 400, cv.contentSize.height)]) if ([(id)f isKindOfClass:[UIView class]] && ((UIView *)f).hidden) continue; else if (CGRectGetHeight(f.frame) < 0.5 || ([(id)f isKindOfClass:[UICollectionViewCell class]] && [[cv indexPathForCell:(id)f] isEqual:IP(gone)])) focused = YES;
    Check(!touched, [NSString stringWithFormat:@"%@: a touch finds the row without room", what]);
    Check(!focused, [NSString stringWithFormat:@"%@: the focus finds the row without room", what]);
}
static void Hide(NSInteger i) { gRow = i < 0 ? MSBDSH18_NONE : (MSBDSH18Row){1, i, (NSInteger)src.names.count}; [gLay invalidateLayout]; }
static void Light(NSInteger i) { for (NSIndexPath *p in cv.indexPathsForSelectedItems) if (p.item != i || i < 0) [cv deselectItemAtIndexPath:p animated:NO]; if (i >= 0) [cv selectItemAtIndexPath:IP(i) animated:NO scrollPosition:0]; }
static void Finger(NSInteger i) { if (gDown >= 0) [cv cellForItemAtIndexPath:IP(gDown)].highlighted = NO; gDown = i; if (i >= 0) [cv cellForItemAtIndexPath:IP(i)].highlighted = YES; }
int main(void) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        gRow = MSBDSH18_NONE;
        Check(!MSBDSH18Start(NULL, Which) && !MSBDSH18Start(Hook, NULL), @"no way to hook, nothing to ask: refused");
        Check(MSBDSH18Start(Hook, Which) && MSBDSH18Corners(), @"UIKit's calls are there with the types expected");
        UICollectionLayoutListConfiguration *lc = [[UICollectionLayoutListConfiguration alloc] initWithAppearance:UICollectionLayoutListAppearanceInsetGrouped];
        gLay = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) { return [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env]; }];
        cv = [[List alloc] initWithFrame:CGRectMake(0, 0, 320, 620) collectionViewLayout:gLay];
        src = [Src new]; cv.dataSource = src; cv.delegate = src;
        gRow = (MSBDSH18Row){1, 2, 4};
        Show(@"without room from the first picture on");
        CGFloat less = gLay.collectionViewContentSize.height;
        Hide(-1); Show(@"its room back");
        CGFloat full = gLay.collectionViewContentSize.height;
        Check(fabs(full - less - [gLay layoutAttributesForItemAtIndexPath:IP(2)].frame.size.height) < 0.6 && full - less > 20, [NSString stringWithFormat:@"the list is one row shorter without it (%.1f / %.1f)", less, full]);
        Hide(2); Show(@"without room again");
        Light(3); Show(@"the row below lit");
        Light(1); Show(@"the row above lit");
        Light(0); Show(@"another row lit");
        Light(3); Show(@"the row below lit again");
        Light(-1); Show(@"none lit");
        Finger(3); Show(@"a finger on the row below");
        Finger(-1); Show(@"the finger away");
        Finger(1); Show(@"a finger on the row above");
        Finger(-1); Show(@"that finger away");
        Light(2); Hide(2); Show(@"lit itself, the list laid out again");
        [cv reconfigureItemsAtIndexPaths:@[IP(1), IP(3)]]; Show(@"lit itself, its neighbours made again");
        Light(-1); Show(@"it was lit itself, and is not any more");
        Light(2); Show(@"lit itself again"); Hide(2); Light(1); Show(@"... then the row above it"); Light(2); Light(3); Show(@"... then the row below it");
        Light(2); [cv reconfigureItemsAtIndexPaths:@[IP(1)]]; Settle(); Light(-1); Show(@"... then none");
        Hide(3); Show(@"the card's last row");
        Light(2); Show(@"... with the one above it lit");
        Light(-1); Hide(0); Show(@"the card's first row");
        Light(1); Show(@"... with the one below it lit");
        Light(-1); Hide(1); Show(@"the second row");
        Light(0); Show(@"... with the first one lit");
        Light(-1); Hide(2); Show(@"in the middle again");
        [src.names insertObject:@"Pencil" atIndex:1]; gRow = (MSBDSH18Row){1, 3, 5};
        [cv performBatchUpdates:^{ [cv insertItemsAtIndexPaths:@[IP(1)]]; } completion:nil]; Show(@"a row more above it");
        [src.names removeObjectAtIndex:1]; gRow = (MSBDSH18Row){1, 2, 4};
        [cv performBatchUpdates:^{ [cv deleteItemsAtIndexPaths:@[IP(1)]]; } completion:nil]; Show(@"that row gone again");
        src.tall = @"Multitasking"; [cv reloadData]; Show(@"a higher row without room");
        Hide(-1); Show(@"a higher row with its room"); Hide(2);
        for (NSNumber *w in @[@280, @420, @320]) { cv.frame = CGRectMake(0, 0, w.doubleValue, 620); Show([NSString stringWithFormat:@"%@ wide", w]); }
        // far below the screen: not made yet, then scrolled to, up and back
        src.before = 40; [cv reloadData]; Settle();
        CGFloat end = 0;
        for (int k = 0; k < 6; k++) { end = gLay.collectionViewContentSize.height - 620; [cv setContentOffset:CGPointMake(0, end * (k + 1) / 6) animated:NO]; Settle(); }
        [cv setContentOffset:CGPointMake(0, gLay.collectionViewContentSize.height - 620) animated:NO]; Show(@"scrolled to it");
        [cv setContentOffset:CGPointZero animated:NO]; Settle(); [cv setContentOffset:CGPointMake(0, gLay.collectionViewContentSize.height - 620) animated:NO]; Show(@"scrolled away and back");
        [cv setContentOffset:CGPointZero animated:NO]; Hide(-1); Settle(); [cv reloadData]; Hide(2); Settle();
        gLinked = YES; gPasses = 0;
        [cv selectItemAtIndexPath:IP(2) animated:NO scrollPosition:UICollectionViewScrollPositionNone]; [cv setNeedsLayout]; Settle();
        for (int k = 0; k < 12; k++) { end = gLay.collectionViewContentSize.height - 620; [cv setContentOffset:CGPointMake(0, end * (k + 1) / 12) animated:NO]; Settle(); }
        [cv setContentOffset:CGPointMake(0, gLay.collectionViewContentSize.height - 620) animated:NO]; Show(@"its page opened by a link, the list scrolled to it");
        Check(gPasses < 200, [NSString stringWithFormat:@"the list comes to rest (%d passes)", gPasses]);
        gLinked = NO;
        // the list is shorter by now than when the row was found (Settings takes rows away; the row is looked for again a moment later): nothing breaks
        src.before = 2; [cv setContentOffset:CGPointZero animated:NO]; Hide(2); [cv reloadData]; Settle();
        [src.names removeObjectsInRange:NSMakeRange(1, 3)]; [cv reloadData]; Settle();
        Check([gLay layoutAttributesForElementsInRect:CGRectMake(0, 0, 320, 620)].count > 0 && cv.visibleCells.count == 5, [NSString stringWithFormat:@"the card has one row left: all rows there (%lu)", (unsigned long)cv.visibleCells.count]);
        for (NSNumber *sec in @[@3, @9]) {
            gRow = (MSBDSH18Row){sec.integerValue, 2, 4}; [gLay invalidateLayout]; Settle(); [cv reloadData]; Settle();
            Check([gLay layoutAttributesForElementsInRect:CGRectMake(0, 0, 320, 620)].count > 0 && cv.visibleCells.count == 5, [NSString stringWithFormat:@"a card that is not there any more (%@)", sec]);
        }
        [src.names setArray:@[@"General", @"Home Screen", @"Multitasking", @"Wallpaper"]]; Hide(-1); [cv reloadData]; Settle();
        [src.names removeObjectsInRange:NSMakeRange(2, 2)]; gRow = (MSBDSH18Row){1, 3, 4};
        [cv performBatchUpdates:^{ [cv deleteItemsAtIndexPaths:@[IP(2), IP(3)]]; } completion:nil]; Settle();
        Check(cv.visibleCells.count == 6, [NSString stringWithFormat:@"two rows taken away while the last of them had no room (%lu)", (unsigned long)cv.visibleCells.count]);
        [src.names setArray:@[@"General", @"Home Screen", @"Multitasking", @"Wallpaper"]]; [cv reloadData]; Hide(2); Show(@"the whole card again");
        // another list of the same app is as it was
        MSBDSH18Row was = gRow; UICollectionViewLayout *mine = gLay;
        gLay = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) { return [NSCollectionLayoutSection sectionWithListConfiguration:lc layoutEnvironment:env]; }];
        UICollectionViewLayout *other = gLay; gLay = mine; gRow = was;
        UICollectionView *cv2 = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 0, 320, 620) collectionViewLayout:other];
        Src *s2 = [Src new]; cv2.dataSource = s2; cv2.delegate = s2; [cv2 layoutIfNeeded];
        Check([other layoutAttributesForItemAtIndexPath:IP(2)].frame.size.height > 20 && ![other layoutAttributesForItemAtIndexPath:IP(2)].hidden, @"another list keeps all its rows");
    }
    printf("%s test-sidebarhide18: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
