// test-locknotifhost.m -- Mac test (Mac Catalyst) of Group Notifications by App's hosts (F50R, 1.8.9.6; macsettings/MacLockNotifHost.h):
// the host per iPadOS (15-17 the adjunct stack, 18 the list's own item, any other none), and the REAL iPadOS 18 host
// (macsettings/MacLockNotifHost18.m, compiled in here) against stand-ins of the iPadOS 18.5 list API it calls, with the types iPadOS has
// (tools/hooktypes-ipados.txt): its own section asked for once per list controller at list position 0 with its identifier; its item in the
// section only while the strip shows, with the configuration it asks for (its identifier, no material, not dismissable); out with the
// strip hidden, unmounted or the list controller replaced (then into the new one's section); alive only as an item of a live list, wrapped
// by the hosting controller with its touches let through and laid out at a usable size when on screen; alive while scrolled out of the
// list's visible rect (iPadOS recycles that cell: no window); no list call at all when a method's types are not iPadOS's (-DK_WRONG_TYPES).
// Windows are stand-ins (a scroll view in a real UIWindow needs a running app on the Mac, as tools/test-locknotifclick.m notes).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include <string.h>

// ---------------------------------------------------------------------------------------------------------------- stand-ins (iPadOS 18.5's names)
// The Lock Screen's window as the host sees it: shown, on the main screen. Only after UIKit has made it (gKWinMade): UIKit's own window
// setup asks the window for its screen and its hidden state and checks them against the window's layer, so stand-in answers there threw
// at -initWithFrame: (a nil screen: a nil object put into an array; not hidden: "window visibility must match its layer visibility").
static BOOL gKWinMade;
@interface KWindow : UIWindow @end
@implementation KWindow
- (BOOL)isHidden { return gKWinMade ? NO : [super isHidden]; }
- (UIScreen *)screen { return gKWinMade ? [UIScreen mainScreen] : [super screen]; }
@end
static KWindow *gWin;
static BOOL gListShown, gRecycled;   // (the list in its window; our cell out of the list's visible rect)

@interface KListView : UIView @end
@implementation KListView - (UIWindow *)window { return gListShown ? gWin : nil; } @end
static BOOL KInList(UIView *v) { for (; v; v = v.superview) if ([v isKindOfClass:[KListView class]]) return YES; return NO; }
@interface KStrip : UIView @end
@implementation KStrip - (UIWindow *)window { return self.superview.window; } @end

@interface NCNotificationListMutableSupplementaryViewConfiguration : NSObject
@property (nonatomic, copy) NSString *groupingIdentifier;
#ifdef K_WRONG_TYPES
@property (nonatomic) int materialRecipe;              // (not iPadOS's type: the host must make no call at all)
#else
@property (nonatomic) long long materialRecipe;
#endif
@property (nonatomic) BOOL preventsUserDismissal;
@end
@implementation NCNotificationListMutableSupplementaryViewConfiguration @end

@interface NCNotificationListSupplementaryHostingViewController : UIViewController
@property (nonatomic, getter=isHostedViewControllerUserInteractionEnabled) BOOL hostedViewControllerUserInteractionEnabled;
@end
@implementation NCNotificationListSupplementaryHostingViewController @end

static int gInserts, gRemoves, gSectionsMade;
@interface NCNotificationListSupplementaryViewsSection : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) NSUInteger kPosition;
@property (nonatomic, strong) NSMutableArray *kVCs, *kHosts, *kCfgs;
@property (nonatomic, weak) UIView *kList;
@end
@implementation NCNotificationListSupplementaryViewsSection
- (NSArray *)supplementaryViewControllers { return [_kVCs copy] ?: @[]; }
- (void)insertSupplementaryViewController:(UIViewController *)vc withConfiguration:(id)cfg {
    gInserts++;
    if (!_kVCs) { _kVCs = [NSMutableArray array]; _kHosts = [NSMutableArray array]; _kCfgs = [NSMutableArray array]; }
    NCNotificationListSupplementaryHostingViewController *h = [NCNotificationListSupplementaryHostingViewController new];
    h.hostedViewControllerUserInteractionEnabled = YES;
    h.view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 556, 90)];
    [h addChildViewController:vc];
    CGSize fit = [vc.view sizeThatFits:CGSizeMake(556, 0)];
    vc.view.frame = CGRectMake(0, 0, 556, fit.height);
    [h.view addSubview:vc.view];
    [vc didMoveToParentViewController:h];
    [self.kList addSubview:h.view];
    [_kVCs addObject:vc]; [_kHosts addObject:h]; [_kCfgs addObject:cfg ?: [NSNull null]];
}
- (void)removeSupplementaryViewController:(UIViewController *)vc {
    gRemoves++;
    NSUInteger i = [_kVCs indexOfObjectIdenticalTo:vc];
    if (i == NSNotFound) return;
    NCNotificationListSupplementaryHostingViewController *h = _kHosts[i];
    [vc willMoveToParentViewController:nil]; [vc.view removeFromSuperview]; [vc removeFromParentViewController];
    [h.view removeFromSuperview];
    [_kVCs removeObjectAtIndex:i]; [_kHosts removeObjectAtIndex:i]; [_kCfgs removeObjectAtIndex:i];
}
@end

@interface NCNotificationStructuredListViewController : UIViewController
@property (nonatomic, strong) NSMutableArray *kSections;
@end
@implementation NCNotificationStructuredListViewController
- (void)loadView { self.view = [[KListView alloc] initWithFrame:CGRectMake(0, 0, 556, 700)]; }
- (id)insertSupplementaryViewsContainerAtListPosition:(NSUInteger)position identifier:(NSString *)identifier withDescription:(NSString *)description {
    gSectionsMade++;   // (as 18.5's root list: a new section at each call, no duplicate check)
    NCNotificationListSupplementaryViewsSection *s = [NCNotificationListSupplementaryViewsSection new];
    s.identifier = identifier; s.kPosition = position; s.kList = self.view;
    if (!_kSections) _kSections = [NSMutableArray array];
    [_kSections addObject:s];
    return s;
}
@end

@interface CSNotificationAdjunctListViewController : UIViewController
@property (nonatomic, strong) UIStackView *kStack;
@end
@implementation CSNotificationAdjunctListViewController - (UIStackView *)_stackView { return _kStack; } @end

// ---------------------------------------------------------------------------------------------------------------- MacLockScreen.x's side (stand-ins)
#include "macsettings/MacLockNotifHost.h"
static UIView *gStrip;
static NCNotificationStructuredListViewController *gSLVC;
static CSNotificationAdjunctListViewController *gAdj;
static int gSyncSoon;
static const char *gSyncWhy;
BOOL MLNotifHostFeatureEnabled(void) { return YES; }
BOOL MLNotifHostFaultInjected(void) { return NO; }
BOOL MLNotifHostHasGroups(void) { return YES; }
UIView *MLNotifHostCurrentStrip(void) { return gStrip; }
BOOL MLNotifHostInOwnSync(void) { return NO; }
BOOL MLNotifHostFaceUp(void) { return YES; }
void MLNotifHostNoteAdjunctVC(UIViewController *vc) { (void)vc; }
void MLNotifHostNoteCombinedVC(UIViewController *vc) { (void)vc; }
UIViewController *MLNotifHostAdjunctVC(void) { return gAdj; }
UIViewController *MLNotifHostStructuredVC(void) { return gSLVC; }
UIViewController *MLNotifHostCombinedVC(void) { return nil; }
CGFloat MLNotifHostStripHeight(void) { return 90.0; }
void MLNotifHostMountAndRefresh(void) {}
void MLNotifHostSync(const char *why) { (void)why; }
void MLNotifHostSyncSoon(const char *why) { gSyncSoon++; gSyncWhy = why; }
BOOL MLNotifHostTypesOK(const MSBDHookSig *sigs, size_t n, const char *group) { return MSBDHookGroupTypesOK(sigs, n, "test", group, NULL); }
#if DEBUG
void MLNotifHostLogLine(NSString *fmt, ...) { (void)fmt; }
#endif
static const MLNotifHost kStackStandIn = { "stack", NO, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL };
const MLNotifHost *MLNotifHostStack(void) { return &kStackStandIn; }   // (the real one is Logos: tools/test-locknotif.sh reads its wiring)

#include "macsettings/MacLockNotifHost18.m"

// our item's window: the list's, while the list is shown and the cell is in its visible rect
@implementation MLNotifStripItemView (KWindow) - (UIWindow *)window { return KInList(self) && gListShown && !gRecycled ? gWin : nil; } @end

static int gChecks, gFails;
#define CHECK(c, ...) do { gChecks++; if (c) { printf("PASS  "); } else { gFails++; printf("FAIL  "); } printf(__VA_ARGS__); printf("\n"); } while (0)

static NCNotificationListSupplementaryViewsSection *KSec(NCNotificationStructuredListViewController *v) { return v.kSections.lastObject; }

int main(void) {
    @autoreleasepool {
        gWin = [[KWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        gKWinMade = YES;
        // ---- the host per iPadOS
        CHECK(MLNotifHostForOS(15) == MLNotifHostStack() && MLNotifHostForOS(16) == MLNotifHostStack() && MLNotifHostForOS(17) == MLNotifHostStack(),
              "15, 16, 17: the adjunct stack host");
        CHECK(!MLNotifHostForOS(18) && !strcmp(MLNotifHost18()->name, "18") && MLNotifHost18()->listItem, "18: no host (1.8.9.6: the list item host, still built and checked here, did not show the strip on 18.5)");
        CHECK(!MLNotifHostForOS(14) && !MLNotifHostForOS(19) && !MLNotifHostForOS(26) && !MLNotifHostForOS(0), "14, 19, 26, 0: no host (unavailable)");
        const MLNotifHost *h = MLNotifHost18();
#ifdef K_WRONG_TYPES
        // ---- a method not as iPadOS types it: nothing is called, nothing mounted, never alive
        gSLVC = [NCNotificationStructuredListViewController new]; [gSLVC loadViewIfNeeded];
        gStrip = [[KStrip alloc] initWithFrame:CGRectMake(0, 0, 320, 90)];
        CHECK(!h->available(), "wrong types: the host is not available");
        h->install(); h->install();
        BOOL m = h->mount(gStrip);
        h->relayout(gStrip);
        gListShown = YES;
        CHECK(!m && gSectionsMade == 0 && gInserts == 0 && !h->mounted(gStrip) && !h->alive(gStrip), "wrong types: no section asked for, nothing inserted, not mounted, not alive");
#else
        CHECK(h->available(), "iPadOS 18.5's classes and types: available");
        h->install(); h->install();
        CHECK(gSectionsMade == 0 && gInserts == 0, "install (twice) makes no list call and installs no hook");
        // ---- mount: our section once, at position 0, with our identifier
        gSLVC = [NCNotificationStructuredListViewController new]; [gSLVC loadViewIfNeeded];
        gStrip = [[KStrip alloc] initWithFrame:CGRectMake(0, 0, 320, 90)];
        gStrip.hidden = YES;
        CHECK(!h->mounted(gStrip) && !h->alive(gStrip), "before the mount: not mounted, not alive");
        BOOL m1 = h->mount(gStrip), m2 = h->mount(gStrip);
        NCNotificationListSupplementaryViewsSection *s1 = KSec(gSLVC);
        CHECK(m1 && m2 && gSectionsMade == 1 && s1.kPosition == 0 && [s1.identifier isEqualToString:@"com.besiktasliseba.maclockscreen.groups"],
              "mount (twice): one own section, at list position 0 (after Now Playing / Live Activities), with our identifier");
        CHECK(h->mounted(gStrip) && gStrip.superview != nil && [gStrip.superview isKindOfClass:[MLNotifStripItemView class]] && gStrip.translatesAutoresizingMaskIntoConstraints,
              "the strip sits in our item's view, laid out by frame");
        CHECK(gInserts == 0, "mounted with the strip hidden: the item is not in the list yet");
        // ---- the item follows the strip
        h->relayout(gStrip);
        CHECK(gInserts == 0 && !h->alive(gStrip), "hidden strip: no item in the list, not alive");
        gStrip.hidden = NO;
        h->relayout(gStrip); h->relayout(gStrip);
        NCNotificationListMutableSupplementaryViewConfiguration *cfg = s1.kCfgs.firstObject;
        CHECK(gInserts == 1 && s1.kVCs.count == 1, "shown strip: our item inserted once (a second relayout inserts nothing)");
        CHECK([cfg isKindOfClass:[NCNotificationListMutableSupplementaryViewConfiguration class]] && [cfg.groupingIdentifier isEqualToString:@"com.besiktasliseba.maclockscreen.groups"]
              && cfg.materialRecipe == 0 && cfg.preventsUserDismissal, "its configuration: our grouping identifier, recipe 0 (no material), not dismissable (no swipe actions)");
        UIViewController *item = s1.kVCs.firstObject;
        CHECK([item isKindOfClass:[MLNotifStripItemVC class]] && [item.view isKindOfClass:[MLNotifStripItemView class]] && gStrip.superview == item.view,
              "the item is our controller, its view holds the strip");
        CHECK(CGSizeEqualToSize([item.view sizeThatFits:CGSizeMake(556, 0)], CGSizeMake(556, 90)) && CGSizeEqualToSize([item.view sizeThatFits:CGSizeZero], CGSizeMake(320, 90)),
              "the item answers sizeThatFits: (the list's width, 90), as iPadOS's hosting view asks");
        [item.view layoutIfNeeded];
        CHECK(CGRectEqualToRect(gStrip.frame, CGRectMake(10, 0, 536, 90)), "the strip in the item: 10 pt each side, 90 high (as in the 15-17 stack): %s", NSStringFromCGRect(gStrip.frame).UTF8String);
        CHECK([(id)item respondsToSelector:NSSelectorFromString(@"_canShowWhileLocked")] && ((BOOL (*)(id, SEL))objc_msgSend)(item, NSSelectorFromString(@"_canShowWhileLocked")),
              "the item may show while locked (as iPadOS's hosting controller)");
        // ---- alive
        gListShown = NO;
        CHECK(!h->alive(gStrip), "the list out of its window: not alive");
        gListShown = YES;
        CHECK(h->alive(gStrip), "an item of the shown list, its touches let through, laid out: alive");
        CHECK(h->presenter() == item, "the options sheet is presented from our item while it is on screen");
        gRecycled = YES;
        CHECK(h->alive(gStrip) && gStrip.window == nil, "scrolled out of the list's visible rect (no window, iPadOS recycles the cell): still alive (reachable)");
        CHECK(h->presenter() == nil, "  ... and the sheet then comes from the Cover Sheet");
        gRecycled = NO;
        NCNotificationListSupplementaryHostingViewController *hv = (id)item.parentViewController;
        hv.hostedViewControllerUserInteractionEnabled = NO;
        CHECK(!h->alive(gStrip), "the hosting controller blocks the item's touches: not alive");
        hv.hostedViewControllerUserInteractionEnabled = YES;
        CGRect keep = item.view.frame;
        item.view.frame = CGRectMake(0, 0, 30, 90);
        CHECK(!h->alive(gStrip), "on screen but laid out narrower than one icon: not alive");
        item.view.frame = keep;
        CHECK(h->alive(gStrip), "laid out again: alive");
        // ---- the list asks for a sync after its layout pass, never inside it
        gSyncSoon = 0;
        [item.view didMoveToWindow];
        CHECK(gSyncSoon == 1 && gSyncWhy && !strcmp(gSyncWhy, "host18-window"), "the item shown in a window: one sync asked for after the layout pass");
        gListShown = NO;
        [item.view didMoveToWindow];
        CHECK(gSyncSoon == 1, "the item out of the window: no sync asked for");
        gListShown = YES;
        // ---- hidden again: out of the list; shown: back
        gStrip.hidden = YES; h->relayout(gStrip);
        CHECK(gRemoves == 1 && s1.kVCs.count == 0 && !h->alive(gStrip) && item.parentViewController == nil, "hidden again: our item out of the list (no empty cell kept)");
        gStrip.hidden = NO; h->relayout(gStrip);
        CHECK(gInserts == 2 && s1.kVCs.count == 1 && h->alive(gStrip), "shown again: back in the list, alive");
        // ---- a new list controller: a section of its own there, the item moved
        NCNotificationStructuredListViewController *old = gSLVC, *nw = [NCNotificationStructuredListViewController new];
        [nw loadViewIfNeeded];
        gSLVC = nw;
        CHECK(!h->mounted(gStrip) && !h->alive(gStrip), "a new list controller: not mounted there yet, not alive");
        h->mount(gStrip);
        NCNotificationListSupplementaryViewsSection *s2 = KSec(gSLVC);
        CHECK(gSectionsMade == 2 && s2 != s1 && s2.kPosition == 0 && s1.kVCs.count == 0 && s2.kVCs.count == 1 && h->alive(gStrip),
              "mount there: its own section (position 0), the item out of the old one and into it, alive");
        gSLVC = old;
        CHECK(!h->alive(gStrip), "(the old list controller again: the item is not in its section: not alive)");
        gSLVC = nw;
        CHECK(h->alive(gStrip), "(the new one: alive)");
        // ---- unmount
        h->unmount(gStrip);
        CHECK(s2.kVCs.count == 0 && gStrip.superview == nil && !h->mounted(gStrip) && !h->alive(gStrip), "unmount: the item out of the list, the strip out of it, not mounted");
        CHECK(gSectionsMade == 2, "no section made by unmount");
        // ---- where another tweak's strip is looked for
        gAdj = [CSNotificationAdjunctListViewController new]; gAdj.kStack = [UIStackView new];
        CHECK(h->coexistRoot() == gAdj.kStack, "the coexistence walk reads the adjunct stack, as on 15-17 (where another strip goes)");
#if DEBUG
        CHECK(h->debugLine && [h->debugLine() containsString:@"section 1"], "the debug dump's host line names the section");
#else
        CHECK(h->debugLine == NULL, "a release build has no debug line");
#endif
#endif
        printf("test-locknotifhost%s: %d checks, %d failed\n",
#ifdef K_WRONG_TYPES
               " (wrong types)",
#elif DEBUG
               " (debug)",
#else
               " (release)",
#endif
               gChecks, gFails);
        return gFails ? 1 : 0;
    }
}
