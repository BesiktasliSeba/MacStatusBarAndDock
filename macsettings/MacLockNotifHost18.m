// MacLockNotifHost18.m -- Group Notifications by App's host on iPadOS 18 (F50R, 1.8.9.6; MacLockNotifHost.h): the strip is an item of the
// notification list itself. iPadOS 18.5 moves the adjunct list's items (Now Playing, Live Activities) into the notification list's own
// supplementary sections, so the adjunct stack view the 15-17 host uses is never in a window there (1.8.9.5's iPadOS 18.5 rows: "win 0").
// This host asks the list for a section of its own, the way Apple's own test recipe does (P18, read from Apple's 18.5 code:
// -[NCNotificationStructuredListViewController insertSupplementaryViewsContainerAtListPosition:identifier:withDescription:] at position 0, which
// iPadOS places after the leading Now Playing / Live Activities sections and above every notification section), and inserts one small
// controller of ours in it whose view holds the strip and answers sizeThatFits: (width, strip height). iPadOS lays it out, scrolls it and puts
// the cards under it. No hook: every call is iPadOS's own public-in-the-framework list API, each checked for its types before it is made.
// The item is in the section only while the strip shows (it leaves with the strip; an empty section has no cell, and iPadOS has no call that
// removes a section). Recipe 0 = no material: the strip draws as on 15-17, on the wallpaper.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "MacLockNotifHost.h"
#include "../common/MacLockNotifHostKind.h"

#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

#define ML18_SECTION_ID @"com.besiktasliseba.maclockscreen.groups"
#define ML18_INSET 10.0   // (the strip's side insets, as in the 15-17 stack)

// ---------------------------------------------------------------------------------------------------------------- the calls (types: 16.7.7, 17.5.1, 18.5 the same)
// (no %group: the table is the calls this host MAKES, checked with HookTypes.h's check before the first one; tools/test-hooktypes.sh reads it)
static const MSBDHookSig kCallSigs_MLNotifHost18[] = {
    {"NCNotificationStructuredListViewController", "insertSupplementaryViewsContainerAtListPosition:identifier:withDescription:", "@@:Q@@"},
    {"NCNotificationListSupplementaryViewsSection", "insertSupplementaryViewController:withConfiguration:", "v@:@@"},
    {"NCNotificationListSupplementaryViewsSection", "removeSupplementaryViewController:", "v@:@"},
    {"NCNotificationListSupplementaryViewsSection", "supplementaryViewControllers", "@@:"},
    {"NCNotificationListSupplementaryViewsSection", "identifier", "@@:"},
    {"NCNotificationListMutableSupplementaryViewConfiguration", "setGroupingIdentifier:", "v@:@"},
    {"NCNotificationListMutableSupplementaryViewConfiguration", "setMaterialRecipe:", "v@:q"},
    {"NCNotificationListMutableSupplementaryViewConfiguration", "setPreventsUserDismissal:", "v@:B"},
};
static BOOL ML18TypesOK(void) {
    static int ok = -1;   // (decided once per SpringBoard life: the classes are SpringBoard's own frameworks, loaded before the list exists)
    if (ok < 0) ok = MLNotifHostTypesOK(kCallSigs_MLNotifHost18, sizeof(kCallSigs_MLNotifHost18) / sizeof(kCallSigs_MLNotifHost18[0]), "MLNotifHost18") ? 1 : 0;
    return ok == 1;
}

static id ML18Call(id o, SEL s) {   // (an object getter with no argument, its types checked)
    if (!o || ![o respondsToSelector:s]) return nil;
    Method m = class_getInstanceMethod(object_getClass(o), s);
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (!e || e[0] != '@' || method_getNumberOfArguments(m) != 2) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
static BOOL ML18BoolCall(id o, SEL s, BOOL fallback) {
    if (!o || ![o respondsToSelector:s]) return fallback;
    Method m = class_getInstanceMethod(object_getClass(o), s);
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (!e || (e[0] != 'B' && e[0] != 'c') || method_getNumberOfArguments(m) != 2) return fallback;
    return ((BOOL (*)(id, SEL))objc_msgSend)(o, s);
}

// ---------------------------------------------------------------------------------------------------------------- our list item
@interface MLNotifStripItemView : UIView
@end
@implementation MLNotifStripItemView
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(size.width > 0.0 ? size.width : 320.0, MLNotifHostStripHeight()); }
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, MLNotifHostStripHeight()); }
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *strip = MLNotifHostCurrentStrip();
    if (strip.superview != self) return;
    CGRect b = self.bounds;
    CGFloat w = MAX(0.0, b.size.width - 2.0 * ML18_INSET);
    strip.frame = CGRectMake(ML18_INSET, MAX(0.0, round((b.size.height - MLNotifHostStripHeight()) * 0.5)), w, MLNotifHostStripHeight());
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    // (shown in the list's window: the list follows the model once this layout pass is over; a sync inside the list's own layout could insert
    //  or remove list items while the list lays them out)
    if (self.window) MLNotifHostSyncSoon("host18-window");
}
@end

@interface MLNotifStripItemVC : UIViewController
@end
@implementation MLNotifStripItemVC
- (void)loadView {
    MLNotifStripItemView *v = [[MLNotifStripItemView alloc] initWithFrame:CGRectMake(0.0, 0.0, 320.0, MLNotifHostStripHeight())];
    v.backgroundColor = [UIColor clearColor];
    self.view = v;
}
- (BOOL)_canShowWhileLocked { return YES; }   // (as iPadOS's own hosting controller answers: the item is drawn on the Lock Screen)
@end

static MLNotifStripItemVC *g18Item;
static __weak id g18InSection;   // the section the item is in now (nil: in none)
static char kML18SectionKey;

// The list's section of ours, made once per list controller (iPadOS makes a new section at each call: no duplicate check in 18.5's root list).
static id ML18Section(BOOL create) {
    UIViewController *slvc = MLNotifHostStructuredVC();
    if (!slvc) return nil;
    id sec = objc_getAssociatedObject(slvc, &kML18SectionKey);
    if (sec || !create || !ML18TypesOK()) return sec;
    SEL ins = NSSelectorFromString(@"insertSupplementaryViewsContainerAtListPosition:identifier:withDescription:");
    if (![slvc respondsToSelector:ins]) return nil;
    sec = ((id (*)(id, SEL, NSUInteger, id, id))objc_msgSend)(slvc, ins, (NSUInteger)0, ML18_SECTION_ID, @"Group Notifications by App");
    Class secCls = objc_getClass("NCNotificationListSupplementaryViewsSection");
    if (!sec || !secCls || ![sec isKindOfClass:secCls]) { MLNotifHostLog(@"groupNotifs host 18: no section (%@)", sec ? NSStringFromClass([sec class]) : @"nil"); return nil; }
    objc_setAssociatedObject(slvc, &kML18SectionKey, sec, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MLNotifHostLog(@"groupNotifs host 18: own section made in %p", slvc);
    return sec;
}
static BOOL ML18SectionHolds(id sec, UIViewController *vc) {
    id vcs = ML18Call(sec, NSSelectorFromString(@"supplementaryViewControllers"));
    return vc && [vcs isKindOfClass:[NSArray class]] && [(NSArray *)vcs indexOfObjectIdenticalTo:vc] != NSNotFound;
}
static void ML18Insert(id sec) {
    Class cfgCls = objc_getClass("NCNotificationListMutableSupplementaryViewConfiguration");
    if (!sec || !g18Item || !cfgCls || !ML18TypesOK()) return;
    id cfg = [cfgCls new];
    ((void (*)(id, SEL, id))objc_msgSend)(cfg, NSSelectorFromString(@"setGroupingIdentifier:"), ML18_SECTION_ID);
    ((void (*)(id, SEL, long long))objc_msgSend)(cfg, NSSelectorFromString(@"setMaterialRecipe:"), 0);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(cfg, NSSelectorFromString(@"setPreventsUserDismissal:"), YES);
    ((void (*)(id, SEL, id, id))objc_msgSend)(sec, NSSelectorFromString(@"insertSupplementaryViewController:withConfiguration:"), g18Item, cfg);
    g18InSection = sec;
    DM_FEATURE_MARK("lock-notif-host-18");
    MLNotifHostLog(@"groupNotifs host 18: item in the list (parent %@)", g18Item.parentViewController ? NSStringFromClass([g18Item.parentViewController class]) : @"none");
}
static void ML18Remove(id sec) {
    if (!sec || !g18Item || !ML18TypesOK()) return;
    if (ML18SectionHolds(sec, g18Item)) {
        ((void (*)(id, SEL, id))objc_msgSend)(sec, NSSelectorFromString(@"removeSupplementaryViewController:"), g18Item);
        MLNotifHostLog(@"groupNotifs host 18: item out of the list");
    }
    if (g18InSection == sec) g18InSection = nil;
}

// ---------------------------------------------------------------------------------------------------------------- the host
static BOOL ML18Available(void) {
    return objc_getClass("NCNotificationStructuredListViewController") != Nil && objc_getClass("NCNotificationListSupplementaryViewsSection") != Nil
        && objc_getClass("NCNotificationListMutableSupplementaryViewConfiguration") != Nil && ML18TypesOK();
}
static void ML18Install(void) {   // (no hooks: the shared group's list hooks and this file's calls are all it needs)
    static BOOL done;
    if (done) return;
    done = YES;
    MLNotifHostLog(@"groupNotifs host 18: ready (no hooks)");
}
static BOOL ML18Mounted(UIView *strip) {
    return strip != nil && g18Item.isViewLoaded && strip.superview == g18Item.view && ML18Section(NO) != nil;
}
static void ML18Relayout(UIView *strip);
static BOOL ML18Mount(UIView *strip) {
    id sec = strip ? ML18Section(YES) : nil;
    if (!sec) return NO;
    if (!g18Item) g18Item = [MLNotifStripItemVC new];
    UIView *iv = g18Item.view;
    if (strip.superview != iv) {
        [strip removeFromSuperview];
        strip.translatesAutoresizingMaskIntoConstraints = YES;
        [iv addSubview:strip];
        [iv setNeedsLayout];
    }
    if (g18InSection && g18InSection != sec) ML18Relayout(strip);   // (a new list controller: the item moves to its section)
    return ML18Mounted(strip);
}
// The item follows the strip: in the list while the strip shows, out of it while it is hidden (and out of a section that is no longer the list's).
static void ML18Relayout(UIView *strip) {
    id sec = ML18Section(NO);
    BOOL want = sec != nil && strip != nil && !strip.hidden && g18Item.isViewLoaded && strip.superview == g18Item.view;
    id was = g18InSection;
    if (was && (was != sec || !want)) ML18Remove(was);
    if (want && !ML18SectionHolds(sec, g18Item)) ML18Insert(sec);
    if (g18Item.isViewLoaded) [g18Item.view setNeedsLayout];
}
static void ML18Unmount(UIView *strip) {
    id was = g18InSection;
    if (was) ML18Remove(was);
    if (strip && g18Item.isViewLoaded && strip.superview == g18Item.view) [strip removeFromSuperview];
}
// Alive: our item is in our section of the live list (the list's view in a shown window on the main screen), wrapped by iPadOS's hosting
// controller with the item's touches let through; and when its cell is on screen, laid out at a usable size. A cell scrolled out of the list's
// visible rect leaves the window (iPadOS recycles it) and is still alive: scrolling brings it back (listItem).
static BOOL ML18Alive(UIView *strip) {
    MLNotifStripItemVC *vc = g18Item;
    id sec = ML18Section(NO);
    if (!strip || !vc.isViewLoaded || strip.superview != vc.view || !sec || g18InSection != sec || !ML18SectionHolds(sec, vc)) return NO;
    UIViewController *slvc = MLNotifHostStructuredVC();
    UIWindow *lw = slvc.isViewLoaded ? slvc.view.window : nil;
    if (!lw || lw.hidden || (lw.screen != nil && lw.screen != [UIScreen mainScreen])) return NO;
    UIViewController *host = vc.parentViewController;
    if (!host) return NO;
    if (!ML18BoolCall(host, NSSelectorFromString(@"isHostedViewControllerUserInteractionEnabled"), YES)) return NO;
    UIView *iv = vc.view;
    if (iv.window) {
        if (iv.window != lw) return NO;
        if (iv.bounds.size.width < 64.0 || iv.bounds.size.height < 40.0 || !iv.userInteractionEnabled) return NO;
    }
    return YES;
}
// (another tweak's strip goes where 15-17 put ours: the adjunct stack, the place Axon uses; on 18 its stack is out of the window, the same
//  look-up as the 15-17 host's so the coexistence verdict reads the same place on every iPadOS)
static UIView *ML18CoexistRoot(void) {
    UIViewController *adj = MLNotifHostAdjunctVC();
    id sv = ML18Call(adj, NSSelectorFromString(@"_stackView"));
    return [sv isKindOfClass:[UIView class]] ? (UIView *)sv : nil;
}
static UIViewController *ML18Presenter(void) {
    return g18Item.isViewLoaded && g18Item.view.window ? g18Item : nil;
}

#if DEBUG
static NSString *ML18DebugLine(void) {
    id sec = ML18Section(NO);
    MLNotifStripItemVC *vc = g18Item;
    UIViewController *host = vc.parentViewController;
    UIViewController *comb = MLNotifHostCombinedVC();
    return [NSString stringWithFormat:@"section %d (%@), item in %d, parent %@, interaction %d, item win %d frame %@, integrates %d",
            sec != nil, ML18Call(sec, NSSelectorFromString(@"identifier")) ?: @"-", ML18SectionHolds(sec, vc),
            host ? NSStringFromClass([host class]) : @"none", ML18BoolCall(host, NSSelectorFromString(@"isHostedViewControllerUserInteractionEnabled"), NO),
            vc.isViewLoaded && vc.view.window != nil, vc.isViewLoaded ? NSStringFromCGRect(vc.view.frame) : @"-",
            ML18BoolCall(comb, NSSelectorFromString(@"_integratesAdjunctListIntoFullList"), NO)];
}
#define ML18_DEBUG_LINE ML18DebugLine
#else
#define ML18_DEBUG_LINE NULL
#endif

static const MLNotifHost kMLNotifHostDef18 = {
    "18", YES, ML18Available, ML18Install, ML18Mount, ML18Unmount, ML18Mounted, ML18Relayout, ML18Alive,
    ML18CoexistRoot, ML18Presenter, ML18_DEBUG_LINE,
};
const MLNotifHost *MLNotifHost18(void) { return &kMLNotifHostDef18; }

// The host for an iPadOS major version (common/MacLockNotifHostKind.h MLNotifHostKindForOS: the rule the tests check).
const MLNotifHost *MLNotifHostForOS(int major) {
    switch (MLNotifHostKindForOS(major)) {
        case kMLNotifHostStack: return MLNotifHostStack();
        case kMLNotifHost18: return MLNotifHost18();
        default: return NULL;
    }
}
