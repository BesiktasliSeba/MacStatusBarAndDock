// SidebarHide18.m -- iPadOS 18's Settings: one row of a list without room (brief 0478b, KT 22 Dec 2026: "hide stuff in Apple's cards").
// iPadOS 18's sidebar is a SwiftUI list: its rows stay in its data, none is put in or taken out. What is done here is all in the layout's answers,
// the same three things for every list UIKit lays out:
//  - the row's height: a list's rows say how high they want to be, and UIKit asks the layout about that answer
//    (-shouldInvalidateLayoutForPreferredLayoutAttributes:withOriginalAttributes:); for this one row the answer is made 0. UIKit then moves
//    everything below it up by itself, the size of the list with it.
//  - the row's view: once it has no height it is hidden, with its line and its swipe view, and in no part of the list the layout is asked for. So
//    UIKit does not make it: nothing to touch, to focus or for VoiceOver to read. (Not before: a hidden row is never asked for its height.)
//  - its neighbours: between the row above and the row below one line is left where UIKit drew two at the same place, and none beside a lit row; a
//    card whose first or last row it was has its round corners on the next one. Whether that one line is there is said by those two rows alone,
//    never by the row without room: it can be lit too (a link to its page), and asking the list to draw its lines again for that would have
//    UIKit make the row again, SwiftUI light it again, and so on without end.
// Where the layout does not answer as expected nothing is hooked, and the row stays as it is.
#import "SidebarHide18.h"
#import <objc/runtime.h>
#import <objc/message.h>

static MSBDSH18Row (*gWhich)(UICollectionViewLayout *);
#define kElement @"UICollectionViewListLayoutElementKind"                 // (UIKit's own views of a list's row: its two lines, its swipe view)
#define kLine @"UICollectionViewListLayoutElementKindBottomSeparator"     // (the line under a row)
static NSUInteger (*gCorners)(id, SEL);
static void (*gSetCorners)(id, SEL, NSUInteger);
static IMP *gItem, *gDecoration;                                          // (the layout's own answers)
#define kItemSel @selector(layoutAttributesForItemAtIndexPath:)
#define kDecorationSel @selector(layoutAttributesForDecorationViewOfKind:atIndexPath:)

BOOL MSBDSH18Corners(void) { return gCorners && gSetCorners; }

// What is changed in the answers for a layout's row now; flat NO: nothing (no such row, or its height is not 0 yet).
// lit: the row above it or the one below it is lit or under a finger: no line between them, as beside every lit row. (Asked of their cells, as
// UIKit's own code for these lines does.)
typedef struct { MSBDSH18Row row; BOOL flat, lit; } Change;
static BOOL Lit(UICollectionViewLayout *lay, NSInteger item, NSInteger section) {
    NSIndexPath *ip = [NSIndexPath indexPathForItem:item inSection:section];
    UICollectionViewCell *cell = [lay.collectionView cellForItemAtIndexPath:ip];
    return cell ? cell.selected || cell.highlighted : [lay.collectionView.indexPathsForSelectedItems containsObject:ip];
}
static Change ChangeIn(UICollectionViewLayout *lay) {
    Change c = {.row = gWhich ? gWhich(lay) : MSBDSH18_NONE};
    if (c.row.section == NSNotFound) return c;
    UICollectionViewLayoutAttributes *own = ((id (*)(id, SEL, id))*gItem)(lay, kItemSel, [NSIndexPath indexPathForItem:c.row.item inSection:c.row.section]);
    c.flat = own && own.frame.size.height < 0.5;
    if (c.flat && c.row.item > 0 && c.row.item + 1 < c.row.count) c.lit = Lit(lay, c.row.item - 1, c.row.section) || Lit(lay, c.row.item + 1, c.row.section);
    return c;
}
static UICollectionViewLayoutAttributes *Hidden(UICollectionViewLayoutAttributes *a) {
    if (a.hidden && a.alpha == 0) return a;
    UICollectionViewLayoutAttributes *b = [a copy];   // (the layout keeps its own: they are right again as soon as the row has room again)
    b.hidden = YES; b.alpha = 0;
    return b;
}
static UICollectionViewLayoutAttributes *Shown(UICollectionViewLayoutAttributes *a) {
    if (!a.hidden && a.alpha == 1) return a;
    UICollectionViewLayoutAttributes *b = [a copy];
    b.hidden = NO; b.alpha = 1;
    return b;
}
static BOOL IsRow(UICollectionViewLayoutAttributes *a) { return a.representedElementCategory == UICollectionElementCategoryCell || [a.representedElementKind hasPrefix:kElement]; }   // (else a section's header, footer, background)
static BOOL IsOf(UICollectionViewLayoutAttributes *a, Change c) { NSIndexPath *p = a.indexPath; return c.flat && p.length == 2 && p.section == c.row.section && p.item == c.row.item && IsRow(a); }
static UICollectionViewLayoutAttributes *Changed(UICollectionViewLayoutAttributes *a, Change c) {
    NSIndexPath *p = a.indexPath;
    if (!a || !c.flat || p.length != 2 || p.section != c.row.section || !IsRow(a)) return a;
    BOOL cell = a.representedElementCategory == UICollectionElementCategoryCell;
    NSString *kind = cell ? nil : a.representedElementKind;
    if (IsOf(a, c)) return Hidden(a);
    BOOL last = c.row.item == c.row.count - 1, above = p.item == c.row.item - 1 && last, below = p.item == c.row.item + 1 && c.row.item == 0;
    if (p.item == c.row.item - 1 && [kind isEqualToString:kLine]) return last || c.lit ? Hidden(a) : Shown(a);   // (it is the line between the two that are left)
    if ((above || below) && MSBDSH18Corners()) {
        NSUInteger is = gCorners(a, NSSelectorFromString(@"_maskedCorners")), want = is | (above ? kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner : 0) | (below ? kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner : 0);
        if (want != is && (cell || ![kind hasSuffix:@"Separator"])) { a = [a copy]; gSetCorners(a, NSSelectorFromString(@"_setMaskedCorners:"), want); }
    }
    return a;
}

// (a method's return and argument types, offsets aside, as the compiler writes them)
static BOOL Is(Class c, SEL sel, NSArray<NSString *> *types) {
    Method m = class_getInstanceMethod(c, sel);
    if (!m) return NO;
    NSMutableArray *is = [NSMutableArray array];
    char t[128] = {0};
    method_getReturnType(m, t, sizeof(t)); [is addObject:@(t)];
    for (unsigned i = 2; i < method_getNumberOfArguments(m); i++) { method_getArgumentType(m, i, t, sizeof(t)); [is addObject:@(t)]; }
    return [is isEqualToArray:types];
}
BOOL MSBDSH18Start(void (*hook)(Class c, SEL sel, id (^make)(IMP *was)), MSBDSH18Row (*which)(UICollectionViewLayout *layout)) {
    static BOOL done = NO;
    if (done) return YES;
    Class c = objc_getClass("UICollectionViewCompositionalLayout"), attrs = objc_getClass("UICollectionViewLayoutAttributes");
    SEL ask = @selector(shouldInvalidateLayoutForPreferredLayoutAttributes:withOriginalAttributes:), rect = @selector(layoutAttributesForElementsInRect:);
    if (!hook || !which || !Is(c, ask, @[@(@encode(BOOL)), @"@", @"@"]) || !Is(c, rect, @[@"@", @(@encode(CGRect))]) || !Is(c, kItemSel, @[@"@", @"@"]) || !Is(c, kDecorationSel, @[@"@", @"@", @"@"])) return NO;
    SEL get = NSSelectorFromString(@"_maskedCorners"), set = NSSelectorFromString(@"_setMaskedCorners:");
    if (Is(attrs, get, @[@(@encode(NSUInteger))]) && Is(attrs, set, @[@"v", @(@encode(NSUInteger))])) {
        gCorners = (NSUInteger (*)(id, SEL))class_getMethodImplementation(attrs, get);
        gSetCorners = (void (*)(id, SEL, NSUInteger))class_getMethodImplementation(attrs, set);
    }
    hook(c, kItemSel, ^id(IMP *was) {
        gItem = was;
        return ^id(UICollectionViewLayout *self, NSIndexPath *ip) { return Changed(((id (*)(id, SEL, id))*was)(self, kItemSel, ip), ChangeIn(self)); };
    });
    hook(c, kDecorationSel, ^id(IMP *was) {
        gDecoration = was;
        return ^id(UICollectionViewLayout *self, NSString *kind, NSIndexPath *ip) { return Changed(((id (*)(id, SEL, id, id))*was)(self, kDecorationSel, kind, ip), ChangeIn(self)); };
    });
    if (!gItem || !gDecoration) return NO;   // (not hooked after all: `which` is never asked)
    hook(c, rect, ^id(IMP *was) {
        return ^NSArray *(UICollectionViewLayout *self, CGRect r) {
            NSArray<UICollectionViewLayoutAttributes *> *all = ((id (*)(id, SEL, CGRect))*was)(self, rect, r);
            Change ch = ChangeIn(self);
            if (!ch.flat) return all;
            NSMutableArray *out = [NSMutableArray arrayWithCapacity:all.count];
            for (UICollectionViewLayoutAttributes *a in all) if (!IsOf(a, ch)) [out addObject:Changed(a, ch)];   // (what is in a place of the list: not this row at all)
            return out;
        };
    });
    hook(c, ask, ^id(IMP *was) {
        return ^BOOL(UICollectionViewLayout *self, UICollectionViewLayoutAttributes *wants, UICollectionViewLayoutAttributes *has) {
            if (wants && wants.representedElementCategory == UICollectionElementCategoryCell) {
                MSBDSH18Row r = gWhich(self);
                NSIndexPath *p = wants.indexPath;
                if (r.section != NSNotFound && p.length == 2 && p.section == r.section && p.item == r.item) wants.size = CGSizeMake(wants.size.width, 0);
            }
            return ((BOOL (*)(id, SEL, id, id))*was)(self, ask, wants, has);
        };
    });
    gWhich = which;
    done = YES;
    return YES;
}
