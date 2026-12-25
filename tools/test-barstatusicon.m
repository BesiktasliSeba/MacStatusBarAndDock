// test-barstatusicon.m: which views in the status bar count as status icons (common/BarStatusIcon.h; 1.9.5.2, 569), on the real UIKit (Mac Catalyst),
// with iPadOS's own bar views and the pointer's own helper views where the Mac's UIKit has them, laid out as measured on an iPad (16.7.7, 768 pt
// wide): the group's region at 196 to 567, its first icon at 451, the pointer's helpers of 1 x 1 pt at 196. The code under test is cut out of
// statusbar/*.x by test-barstatusicon.sh (bsi-*.inc).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "BarStatusIcon.h"

static int gFail = 0;
static void check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFail++; }
static NSMutableSet<NSString *> *gFlags;
static BOOL DMTestFlag(const char *p) { return [gFlags containsObject:@(p)]; }
static BOOL gMacPointer = NO;
static BOOL DMButtonPointerEffects(void) { return !gMacPointer; }
static const void *kLogoKey = &kLogoKey, *kHoldKey = &kHoldKey, *kNoClockLayoutKey = &kNoClockLayoutKey, *kBarLaidOutLockedKey = &kBarLaidOutLockedKey;
static id DMCall(id o, NSString *s) { SEL sel = NSSelectorFromString(s); return [o respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(o, sel) : nil; }
static const void *kBarClosedUpKey = &kBarClosedUpKey, *kHoldGaveUpKey = &kHoldGaveUpKey;
static BOOL gVPNActive, gSSHActive, gMuteIconShown, gWiFiMenuOn, gAirPodsMenuOn, gLocked;
static BOOL DMBarLockedNow(void) { return gLocked; }
#include "bsi-half.inc"
#include "bsi-rects.inc"
#include "bsi-group.inc"
#include "bsi-startup.inc"
static CGFloat RegionsLead(UIView *fg, UIView *trailing, UIView *container, CGFloat *region) {   // the layout with the clock: where the icons begin
    BOOL rtl = DMBarRTL(fg);
#include "bsi-layout.inc"
    if (region) *region = regionLead;
    (void)trailLead;
    return left;
}
static CGFloat LockLead(UIView *fg, UIView *trailing) {   // the Lock Screen's layout: the same number, as if the group stood at its own place
    BOOL rtl = DMBarRTL(fg); CGFloat shift = 0.0;
#include "bsi-lock.inc"
    return left;
}
static CGFloat ClockEdge(UIView *fg, UIView *container, UIView *timeLabel, UIView *dateLabel, CGFloat clockLeft) {
    BOOL rtl = DMBarRTL(fg);
#include "bsi-clock.inc"
    return clockEdge;
}
@interface TestBar : UIView
@property (nonatomic, strong) UIView *foregroundView;
@end
@implementation TestBar
- (id)origStyle { return @"iPadOS's own"; }
#include "bsi-pointer.inc"
@end

@interface TestCount : UIView   // (counts what asks it for a layout)
@property (nonatomic) int asked;
@end
@implementation TestCount
- (void)setNeedsLayout { self.asked++; [super setNeedsLayout]; }
@end

// ---- iPadOS's activity pill: its item (what iPadOS answers), its display item and the bar around them ----
@interface TestStyle : NSObject
@property (nonatomic, strong) id imageTintColor;
@end
@implementation TestStyle
@end
@interface TestDisplayItem : NSObject
@property (nonatomic, strong) TestStyle *overriddenStyleAttributes;
@property (nonatomic, strong) id item;
@end
@implementation TestDisplayItem
@end
@interface TestRegion : NSObject
@property (nonatomic, strong) id displayItems;
@end
@implementation TestRegion
@end
@interface TestPillBar : TestBar
@property (nonatomic, strong) id regions;
@end
@implementation TestPillBar
@end
@interface TestPill : NSObject
@property (nonatomic, strong) TestPillBar *statusBar;
@end
@implementation TestPill
- (id)createDisplayItemForIdentifier:(id)i { TestDisplayItem *d = [TestDisplayItem new]; d.item = self; d.overriddenStyleAttributes = [TestStyle new]; d.overriddenStyleAttributes.imageTintColor = @"white"; return d; }
- (BOOL)_shouldPulseForActivityType:(long long)t traitCollection:(id)c { return YES; }
- (BOOL)_shouldPulseBackgroundForActivityWithIdentifier:(id)i traitCollection:(id)c { return YES; }
- (id)_visualEffectForActivityType:(long long)t traitCollection:(id)c { return @"blur"; }
- (id)_visualEffectForActivityWithIdentifier:(id)i traitCollection:(id)c { return @"blur"; }
- (id)_backgroundColorForActivityType:(long long)t { return UIColor.greenColor; }
- (id)_backgroundColorForActivityWithIdentifier:(id)i { return UIColor.greenColor; }
- (CGSize)pillSize { return CGSizeMake(44, 24); }
@end
static Class gPillClass;
static Class DMSBClass(const char *n) { return !strcmp(n, "_UIStatusBarPillBackgroundActivityItem") ? gPillClass : Nil; }
static CGFloat DMBarItemScale(UIView *fg) { return 1.0; }
#include "bsi-pillrules.inc"
#include "bsi-pill.inc"
static void PillRows(Class cls, BOOL named, NSString *t) {
    gPillClass = cls;
    TestPill *p = [cls new]; p.statusBar = [TestPillBar new]; p.statusBar.foregroundView = [UIView new];
    BOOL (^pulse)(void) = ^BOOL { return named ? [p _shouldPulseBackgroundForActivityWithIdentifier:@"x" traitCollection:nil] : [p _shouldPulseForActivityType:1 traitCollection:nil]; };
    id (^effect)(void) = ^id { return named ? [p _visualEffectForActivityWithIdentifier:@"x" traitCollection:nil] : [p _visualEffectForActivityType:1 traitCollection:nil]; };
    UIColor *(^colour)(void) = ^UIColor * { return named ? [p _backgroundColorForActivityWithIdentifier:@"x"] : [p _backgroundColorForActivityType:1]; };
    TestDisplayItem *early = [p createDisplayItemForIdentifier:@"x"];
    check(pulse() && effect() && [colour() isEqual:UIColor.greenColor] && p.pillSize.width == 44 && [early.overriddenStyleAttributes.imageTintColor isEqual:@"white"], [t stringByAppendingString:@"a bar that is not ours: the pill is iPadOS's (its pulse, effect, colour, size, white icon)"]);
    objc_setAssociatedObject(p.statusBar.foregroundView, kHoldKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    check(!pulse() && !effect() && [colour() isEqual:UIColor.clearColor] && p.pillSize.width == 20, [t stringByAppendingString:@"ours: no capsule behind the icon, neither colour nor pulse nor effect"]);
    TestDisplayItem *late = [p createDisplayItemForIdentifier:@"x"];
    check(late && late.overriddenStyleAttributes && !late.overriddenStyleAttributes.imageTintColor, [t stringByAppendingString:@"... the icon has no colour of its own: the bar's holds"]);
    TestDisplayItem *clock = [TestDisplayItem new]; clock.item = [NSObject new]; clock.overriddenStyleAttributes = [TestStyle new]; clock.overriddenStyleAttributes.imageTintColor = @"red";
    TestRegion *r = [TestRegion new]; r.displayItems = [NSOrderedSet orderedSetWithArray:@[clock, early]]; p.statusBar.regions = @{ @"trailing": r };
    DMStockPillsFollowBar(p.statusBar);
    check(!early.overriddenStyleAttributes.imageTintColor && [clock.overriddenStyleAttributes.imageTintColor isEqual:@"red"], [t stringByAppendingString:@"... one made before the bar was ours too, no other item's colour touched"]);
    [gFlags addObject:@"/tmp/msb-stockactivity"];
    check(pulse() && effect(), [t stringByAppendingString:@"switched off (/tmp/msb-stockactivity): iPadOS's pill"]);
    [gFlags removeAllObjects];
}

// ---- the bar as measured ----
static UIView *Item(NSString *cls, CGFloat x, CGFloat w) {
    Class c = NSClassFromString(cls);
    UIView *v = c ? [[c alloc] initWithFrame:CGRectMake(x, 0, w, 12)] : nil;
    if (!v) { check(NO, [NSString stringWithFormat:@"the Mac's UIKit has %@", cls]); v = [[UIImageView alloc] initWithFrame:CGRectMake(x, 0, w, 12)]; }
    v.frame = CGRectMake(x, 0, w, 12);
    return v;
}
static UIView *Helper(NSString *cls, CGRect f) {   // one of the pointer's own views (of a stand-in class of that name where the Mac has none)
    Class c = NSClassFromString(cls);
    if (!c) { c = objc_allocateClassPair([UIView class], cls.UTF8String, 0); objc_registerClassPair(c); }
    UIView *v = [[c alloc] initWithFrame:f]; v.frame = f;
    return v;
}
typedef struct { __unsafe_unretained UIView *fg, *clock, *group, *left, *right; } Bar;
static NSMutableArray *gKeep;
static Bar MakeBar(BOOL rtl, NSString *(^name)(NSString *)) {
    Bar b; UIView *fg = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 768, 20)]; [gKeep addObject:fg]; b.fg = fg;
    fg.semanticContentAttribute = rtl ? UISemanticContentAttributeForceRightToLeft : UISemanticContentAttributeForceLeftToRight;
    CGRect (^r)(CGFloat, CGFloat) = ^(CGFloat x, CGFloat w) { return rtl ? CGRectMake(768 - x - w, 5.5, w, 8.5) : CGRectMake(x, 5.5, w, 8.5); };
    UIView *left = [[UIView alloc] initWithFrame:r(6, 374.5)], *right = [[UIView alloc] initWithFrame:r(388.5, 374.5)];
    UIView *clock = [[UIView alloc] initWithFrame:r(6, 370)], *group = [[UIView alloc] initWithFrame:r(392, 371)];
    group.transform = CGAffineTransformMakeTranslation(rtl ? 196 : -196, 0);   // (as our layout shifts it: drawn from 196 to 567)
    for (UIView *v in @[clock, group, left, right]) [fg addSubview:v];
    // (inside the group, from its start: the activity icon 255, airplane 283, lock 299, percentage 315.5, battery 344.5)
    NSArray *items = @[@[@"_UIStatusBarImageView", @283, @12], @[@"_UIStatusBarImageView", @299, @12.5], @[@"_UIStatusBarStringView", @315.5, @27], @[@"_UIStaticBatteryView", @344.5, @26.5], @[@"_UIStatusBarPillView", @255, @20]];
    for (NSArray *i in items) { CGFloat x = [i[1] doubleValue], w = [i[2] doubleValue]; [group addSubview:Item(name ? name(i[0]) : i[0], rtl ? 371 - x - w : x, w)]; }
    b.clock = clock; b.group = group; b.left = left; b.right = right;
    return b;
}
static void Light(Bar b, BOOL rtl) {   // the pointer lights the activity icon: what UIKit puts beside it (16.7.7, measured), all in the group's region
    CGFloat W = b.group.bounds.size.width, x = rtl ? W - 275 : 255, start = rtl ? W - 1 : 0;
    UIView *plate = Helper(@"_UIPointerEffectPlatterView", CGRectMake(x - 2, -4, 24, 16));
    [plate addSubview:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 24, 16)]];
    [b.group addSubview:plate];
    [b.group addSubview:Helper(@"_UILumaTrackingBackdropView", CGRectMake(start, 0, 1, 1))];
    [b.group addSubview:Helper(@"_UIPortalView", CGRectMake(start, 0, 1, 1))];
}
static BOOL near(CGFloat a, CGFloat b) { return fabs(a - b) < 0.6; }

static void Rows(BOOL rtl, NSString *(^name)(NSString *), NSString *t) {
    Bar b = MakeBar(rtl, name); CGFloat region = 0;
    check(DMTrailingContainer(b.fg) == b.group, [t stringByAppendingString:@"the icons' region is found"]);
    CGFloat rest = RegionsLead(b.fg, b.group, b.clock, &region), lock = LockLead(b.fg, b.group);
    check(near(rest, 451), [t stringByAppendingFormat:@"at rest the icons begin at the activity icon, 451 (%.1f)", rest]);
    Light(b, rtl);
    CGFloat lit = RegionsLead(b.fg, b.group, b.clock, &region);
    check(near(lit, 451), [t stringByAppendingFormat:@"the pointer on the activity icon: they still begin at 451 (%.1f)", lit]);
    check(near(LockLead(b.fg, b.group), lock), [t stringByAppendingFormat:@"... and on the Lock Screen's bar as at rest (%.1f, at rest %.1f)", LockLead(b.fg, b.group), lock]);
    // the light over the whole group: its plate in the bar itself, its helpers there and in the other regions
    CGFloat x = rtl ? 768 - 570 : 448;
    UIView *plate = Helper(@"_UIPointerEffectPlatterView", CGRectMake(x, 1, 122, 18)); [plate addSubview:[[UIView alloc] initWithFrame:plate.bounds]]; [b.fg addSubview:plate];
    for (int i = 0; i < 9; i++) [b.right addSubview:Helper(i & 1 ? @"_UIPortalView" : @"_UILumaTrackingBackdropView", CGRectMake(rtl ? 373 : 0, 0, 1, 1))];
    UIView *inner = Helper(@"_UIPointerEffectPlatterView", CGRectMake(rtl ? 340 : 4, 0, 30, 16)); [inner addSubview:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 30, 16)]]; [b.right addSubview:inner];
    check(DMTrailingContainer(b.fg) == b.group, [t stringByAppendingString:@"helpers in another region, more of them than icons: the icons' region stays the icons'"]);
    lit = RegionsLead(b.fg, b.group, b.clock, &region);
    check(near(lit, 451) && region == CGFLOAT_MAX, [t stringByAppendingFormat:@"... and nothing there counts as an icon (%.1f)", lit]);
    // a new activity comes while the light is on: its icon counts at once, and goes again
    UIView *more = Item(name ? name(@"_UIStatusBarPillView") : @"_UIStatusBarPillView", rtl ? 371 - 227 - 20 : 227, 20); [b.group addSubview:more];
    check(near(RegionsLead(b.fg, b.group, b.clock, &region), 423), [t stringByAppendingFormat:@"a new activity's icon left of it: they begin there, 423 (%.1f)", RegionsLead(b.fg, b.group, b.clock, &region)]);
    more.alpha = 0;
    check(near(RegionsLead(b.fg, b.group, b.clock, &region), 451), [t stringByAppendingString:@"... faded out again: at 451"]);
    // an icon iPadOS puts into the other region counts there
    UIView *other = Item(name ? name(@"_UIStatusBarImageView") : @"_UIStatusBarImageView", rtl ? 374.5 - 31.5 - 12 : 31.5, 12); [b.right addSubview:other];
    check(near(RegionsLead(b.fg, b.group, b.clock, &region), 420) && near(region, 420), [t stringByAppendingFormat:@"an icon of iPadOS's in the other region counts (%.1f)", region]);
}
@interface OtherTweaksIcon : UIView
@end
@implementation OtherTweaksIcon
@end

int main(void) {
    @autoreleasepool {
        gFlags = [NSMutableSet set]; gKeep = [NSMutableArray array];
        Rows(NO, nil, @"15/16: ");
        Rows(YES, nil, @"15/16, right to left: ");
        PillRows([TestStockPillItem class], NO, @"the pill, 15/16: ");
        PillRows([TestStockPillItem17 class], YES, @"the pill, 17+: ");
        Bar b = MakeBar(NO, nil); CGFloat region = 0;
        UIView *press = [[UIView alloc] initWithFrame:CGRectMake(250, -4, 121, 16)]; [b.group insertSubview:press atIndex:0];
        check(near(RegionsLead(b.fg, b.group, b.clock, &region), 451), @"iPadOS's press highlight behind the icons, 5 pt wider: not an icon");
        UIView *theirs = [[OtherTweaksIcon alloc] initWithFrame:CGRectMake(235, 0, 14, 12)]; [b.group addSubview:theirs];
        check(near(RegionsLead(b.fg, b.group, b.clock, &region), 431), [NSString stringWithFormat:@"another tweak's own view among the icons counts as before (%.1f)", RegionsLead(b.fg, b.group, b.clock, &region)]);
        // the clock's region: what is drawn around the time counts, the pointer's helper does not
        b = MakeBar(NO, nil);
        UIView *time = Item(@"_UIStatusBarStringView", 77, 49), *ring = [[UIView alloc] initWithFrame:CGRectMake(70, -3, 60, 14)]; [b.clock addSubview:time];
        [b.clock addSubview:Helper(@"_UILumaTrackingBackdropView", CGRectMake(0, 0, 1, 1))];
        check(near(ClockEdge(b.fg, b.clock, time, nil, 83), 83), @"the clock's region with the pointer's helper at its start: the clock's edge stays");
        [b.clock addSubview:ring];
        check(near(ClockEdge(b.fg, b.clock, time, nil, 83), 76), @"... a recording's ring around the time still counts");
        // the Lock Screen's bar at the start: dressed only with a real icon
        UIView *fg = b.fg; for (UIView *v in [b.group.subviews copy]) [v removeFromSuperview];
        objc_setAssociatedObject(fg, kNoClockLayoutKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(fg, kBarLaidOutLockedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [b.group addSubview:Helper(@"_UIPortalView", CGRectMake(0, 0, 1, 1))];
        check(!DMStartupLockScreenDressed(fg), @"the Lock Screen's bar with nothing but a helper: still waited for");
        [b.group addSubview:Item(@"_UIStatusBarImageView", 283, 12)];
        check(DMStartupLockScreenDressed(fg), @"... with an icon: there");
        // the pointer's light itself
        TestBar *bar = [TestBar new]; bar.foregroundView = [UIView new];
        gMacPointer = YES;
        check([[bar pointerInteraction:nil styleForRegion:nil] isEqual:@"iPadOS's own"], @"a bar that is not ours, Mac pointer: iPadOS's light stays");
        objc_setAssociatedObject(bar.foregroundView, kHoldKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        check([bar pointerInteraction:nil styleForRegion:nil] == nil, @"our bar being set up, Mac pointer: no light");
        objc_setAssociatedObject(bar.foregroundView, kHoldKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(bar.foregroundView, kLogoKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        check([bar pointerInteraction:nil styleForRegion:nil] == nil, @"our bar, Mac pointer: no light, as on our own icons");
        gMacPointer = NO;
        check([[bar pointerInteraction:nil styleForRegion:nil] isEqual:@"iPadOS's own"], @"our bar, iPadOS's round pointer: its light, as on our own icons");
        // iPadOS changed the icons of a bar: whether ours beside them are placed again (Split View's second half has no clock and is not ours)
        TestCount *half = [TestCount new]; bar = [TestBar new]; bar.foregroundView = half; gMuteIconShown = YES;
        int (^asked)(void) = ^{ half.asked = 0; DMStatusIconsUpdated(bar); return half.asked; };
        void (^mark)(const void *, id) = ^(const void *k, id v) { objc_setAssociatedObject(half, k, v, OBJC_ASSOCIATION_RETAIN_NONATOMIC); };
        check(asked() == 0, @"iPadOS's icons change in a bar with nothing of ours: not laid out");
        mark(kBarClosedUpKey, @YES);
        check(asked() == 0, @"... in one without a clock that is still being set up: not laid out");
        mark(kHoldGaveUpKey, @YES);
        check(asked() == 1, @"... in Split View's second half, where our bell stands beside them: laid out again");
        half.asked = 0; [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.6]];
        check(half.asked >= 1, @"... and once more when iPadOS's icons have come to rest");
        gLocked = YES; check(asked() == 0, @"... not on the Lock Screen"); gLocked = NO;
        gMuteIconShown = NO; check(asked() == 0, @"... nor without an icon of ours"); gMuteIconShown = YES;
        [gFlags addObject:@"/tmp/msb-halfbell-old"]; check(asked() == 0, @"... nor with the switch"); [gFlags removeObject:@"/tmp/msb-halfbell-old"];
        mark(kBarClosedUpKey, nil); mark(kHoldGaveUpKey, nil); mark(kLogoKey, @YES);
        check(asked() == 1, @"... in our own bar: laid out again, as before");
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        // 17 and later: the same with SystemStatusUI's names (stand-ins that answer to its protocol only)
        Protocol *p17 = objc_allocateProtocol("STUIStatusBarDisplayable"); objc_registerProtocol(p17);
        for (NSString *n in @[@"ImageView", @"StringView", @"PillView", @"StaticBatteryView"]) {
            Class c = objc_allocateClassPair([UIView class], [@"STUIStatusBar" stringByAppendingString:n].UTF8String, 0);
            class_addProtocol(c, objc_getProtocol("STUIStatusBarDisplayable")); objc_registerClassPair(c);
        }
        NSString *(^stui)(NSString *) = ^(NSString *n) { return [n isEqualToString:@"_UIStaticBatteryView"] ? @"STUIStatusBarStaticBatteryView" : [n stringByReplacingOccurrencesOfString:@"_UIStatusBar" withString:@"STUIStatusBar"]; };
        Rows(NO, stui, @"17+: ");
        Rows(YES, stui, @"17+, right to left: ");
        // an iPadOS whose icons answer to neither: as before, only the helpers left out
        b = MakeBar(NO, nil);   // (the old names beside the new protocol: none of them answers to it)
        check(MSBDBarItemProtocolIn(b.group) == nil, @"icons of another shape: no protocol is taken for theirs");
        Light(b, NO);
        CGFloat lit = RegionsLead(b.fg, b.group, b.clock, &region);
        check(lit < 452 && lit > 447, [NSString stringWithFormat:@"... they count as before, and the pointer's helpers do not (%.1f)", lit]);
    }
    printf("%d failed\n", gFail);
    return gFail > 90 ? 90 : gFail;
}
