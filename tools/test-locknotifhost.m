// test-locknotifhost.m -- Mac test (Mac Catalyst) of Group Notifications by App's hosts (F50R; macsettings/MacLockNotifHost.h): the host per
// iPadOS (15-17 the adjunct stack, 18 the notification list's own view, any other none), and the REAL iPadOS 18 host
// (macsettings/MacLockNotifHost18.m, 1.8.9.7, compiled in here) against stand-ins of iPadOS 18.5's Cover Sheet classes with the types iPadOS
// has (tools/hooktypes-ipados.txt): the list controller's view (the list column with its scroll view; no viewDidLayoutSubviews of its own,
// as on 18.5) and the combined list controller's top inset (302 pt) with its update, which asks for the insets again. Checked: two hooks,
// once, only with every method there as iPadOS types it; the strip in the list view, in front, 10 pt each side, at iPadOS's top inset (under
// a widget row that holds widgets); iPadOS's list given the strip's height + 8 pt more top inset while the strip shows (that update made
// after the call that asked, never inside it), none while hidden, off or unmounted; fail-closed: never alive before it was seen on the
// screen in the list's window, drawn, at least 44 pt high, and only while it is still drawn there; a new list controller. MSHookMessageEx is
// tools/test-locknotifhost-substrate.h. -DK_WRONG_TYPES / -DK_NO_UPDATE: one method not as iPadOS types it, or missing: nothing hooked,
// nothing mounted (a call of the missing one is counted, not thrown, so a host that makes it fails a check). Windows are stand-ins (a
// scroll view in a real UIWindow needs a running app on the Mac, as tools/test-locknotifclick.m notes).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include <string.h>

// ---------------------------------------------------------------------------------------------------------------- stand-ins (iPadOS 18.5's names)
// The Lock Screen's window as the host sees it: shown, on the main screen. Only after UIKit has made it (gKWinMade): UIKit's own window
// setup asks the window for its screen and its hidden state and checks them against the window's layer, so stand-in answers there threw
// at -initWithFrame: (a nil screen: a nil object put into an array; not hidden: "window visibility must match its layer visibility").
static BOOL gKWinMade, gKWinHidden;
@interface KWindow : UIWindow @end
@implementation KWindow
- (BOOL)isHidden { return gKWinMade ? gKWinHidden : [super isHidden]; }
- (UIScreen *)screen { return gKWinMade ? [UIScreen mainScreen] : [super screen]; }
@end
static KWindow *gWin;
static BOOL gListShown;   // (the list column in the Cover Sheet's window)

@interface KListView : UIView @end
@implementation KListView - (UIWindow *)window { return gListShown ? gWin : nil; } @end
@interface KStrip : UIView @end
@implementation KStrip - (UIWindow *)window { return self.superview.window; } @end

// The combined list controller: iPadOS 18.5's top inset of the list (302: under the clock and its date line) and its update, which asks for
// the insets again and gives them to the list (gKListTop: the top the list got at the last update).
static double gKTop = 302.0, gKListTop = -1.0;
static int gUpdates, gUpdatesInside;
#if defined(K_WRONG_TYPES) || defined(K_NO_UPDATE)
static int gKMissingCalls;   // (calls of the missing update made anyway: counted, see below)
#endif
static BOOL gKInsideIPadOS;   // (an iPadOS call is running: MacLockScreen.x shows or hides the strip from inside the list's insert / remove)
@interface CSCombinedListViewController : UIViewController @end
@implementation CSCombinedListViewController
#ifdef K_WRONG_TYPES
- (CGRect)_listViewDefaultContentInsets { return CGRectMake(0, gKTop, 0, 66); }   // (not iPadOS's type: nothing may be hooked)
#else
- (UIEdgeInsets)_listViewDefaultContentInsets { return UIEdgeInsetsMake(gKTop, 0, 66, 0); }
#endif
#ifndef K_NO_UPDATE
- (void)_updateListViewContentInset {
    gUpdates++;
    if (gKInsideIPadOS) gUpdatesInside++;
#ifdef K_WRONG_TYPES
    gKListTop = [self _listViewDefaultContentInsets].origin.y;
#else
    gKListTop = [self _listViewDefaultContentInsets].top;
#endif
}
#else
// Missing, as on an iPadOS without it: class_getInstanceMethod finds nothing (forwarding adds no method). A call made anyway is counted
// here instead of thrown, so a host that took the method as there fails the checks below rather than ending the run in an exception
// (which the made-to-fail copies of tools/test-locknotifhost.sh would count as not caught).
- (NSMethodSignature *)methodSignatureForSelector:(SEL)s {
    if (sel_isEqual(s, sel_registerName("_updateListViewContentInset"))) return [NSMethodSignature signatureWithObjCTypes:"v@:"];
    return [super methodSignatureForSelector:s];
}
- (void)forwardInvocation:(NSInvocation *)inv {
    if (sel_isEqual(inv.selector, sel_registerName("_updateListViewContentInset"))) gKMissingCalls++;
    else [super forwardInvocation:inv];
}
#endif
@end
static double KTopOf(CSCombinedListViewController *c) {   // (the top inset the controller answers now, through any hook)
#ifdef K_WRONG_TYPES
    return [c _listViewDefaultContentInsets].origin.y;
#else
    return [c _listViewDefaultContentInsets].top;
#endif
}

// The notification list's controller: its view is the list column (520 wide), the list's scroll view in it.
@interface NCNotificationStructuredListViewController : UIViewController @end
@implementation NCNotificationStructuredListViewController
- (void)loadView {
    KListView *v = [[KListView alloc] initWithFrame:CGRectMake(0, 0, 520, 1024)];
    [v addSubview:[[UIScrollView alloc] initWithFrame:v.bounds]];
    self.view = v;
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
static CSCombinedListViewController *gComb;
static CSNotificationAdjunctListViewController *gAdj;
static BOOL gFeatureOn = YES, gFault;
static CGFloat gKStripH = 90.0;
static CGRect gRow;   // (the widget row under the clock in the list view's coordinates; CGRectNull: none that holds widgets)
static int gSyncSoon;
static const char *gSyncWhy;
BOOL MLNotifHostFeatureEnabled(void) { return gFeatureOn; }
BOOL MLNotifHostFaultInjected(void) { return gFault; }
BOOL MLNotifHostHasGroups(void) { return YES; }
UIView *MLNotifHostCurrentStrip(void) { return gStrip; }
BOOL MLNotifHostInOwnSync(void) { return NO; }
BOOL MLNotifHostFaceUp(void) { return YES; }
void MLNotifHostNoteAdjunctVC(UIViewController *vc) { (void)vc; }
void MLNotifHostNoteCombinedVC(UIViewController *vc) { (void)vc; }
UIViewController *MLNotifHostAdjunctVC(void) { return gAdj; }
UIViewController *MLNotifHostStructuredVC(void) { return gSLVC; }
UIViewController *MLNotifHostCombinedVC(void) { return gComb; }
CGFloat MLNotifHostStripHeight(void) { return gKStripH; }
CGRect MLNotifHostWidgetRowIn(UIView *view) { return view.window ? gRow : CGRectNull; }
void MLNotifHostMountAndRefresh(void) {}
void MLNotifHostSync(const char *why) { (void)why; }
void MLNotifHostSyncSoon(const char *why) { gSyncSoon++; gSyncWhy = why; }
BOOL MLNotifHostTypesOK(const MSBDHookSig *sigs, size_t n, const char *group) {   // (the check's own words when it refuses)
    NSString *wrong = nil;
    BOOL ok = MSBDHookGroupTypesOK(sigs, n, "test", group, &wrong);
    if (!ok) printf("      (%s refused: %s)\n", group, wrong.UTF8String ?: "?");
    return ok;
}
#if DEBUG
void MLNotifHostLogLine(NSString *fmt, ...) { (void)fmt; }
#endif
static const MLNotifHost kStackStandIn = { "stack", NO, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL };
const MLNotifHost *MLNotifHostStack(void) { return &kStackStandIn; }   // (the real one is Logos: tools/test-locknotif.sh reads its wiring)

#include "macsettings/MacLockNotifHost18.m"

static int gChecks, gFails;
#define CHECK(c, ...) do { gChecks++; if (c) { printf("PASS  "); } else { gFails++; printf("FAIL  "); } printf(__VA_ARGS__); printf("\n"); } while (0)

// the main queue's work: the host's room update and its follow-ups come after the call that asked for them
static void KDrain(void) { for (int i = 0; i < 6; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false); }
static const char *KF(UIView *v) { return NSStringFromCGRect(v.frame).UTF8String; }

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);   // (every line out before a crash)
    @autoreleasepool {
        gWin = [[KWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        gKWinMade = YES;
        gRow = CGRectNull;
        // ---- the host per iPadOS
        CHECK(MLNotifHostForOS(15) == MLNotifHostStack() && MLNotifHostForOS(16) == MLNotifHostStack() && MLNotifHostForOS(17) == MLNotifHostStack(),
              "15, 16, 17: the adjunct stack host");
        CHECK(MLNotifHostForOS(18) == MLNotifHost18() && !strcmp(MLNotifHost18()->name, "18") && !MLNotifHost18()->listItem,
              "18: the list view host (1.8.9.7), not a list item");
        CHECK(!MLNotifHostForOS(14) && !MLNotifHostForOS(19) && !MLNotifHostForOS(26) && !MLNotifHostForOS(0), "14, 19, 26, 0: no host (unavailable)");
        const MLNotifHost *h = MLNotifHost18();
        gComb = [CSCombinedListViewController new]; [gComb loadViewIfNeeded];
        gSLVC = [NCNotificationStructuredListViewController new]; [gSLVC loadViewIfNeeded];
#if defined(K_WRONG_TYPES) || defined(K_NO_UPDATE)
        // ---- a method not as iPadOS types it, or missing: nothing hooked or mounted, never alive, iPadOS's insets its own
        Method insM = class_getInstanceMethod([CSCombinedListViewController class], @selector(_listViewDefaultContentInsets));
        IMP insBefore = method_getImplementation(insM);
        CHECK(!h->available(), "the host is not available");
        h->install(); h->install();
        gStrip = [[KStrip alloc] initWithFrame:CGRectMake(0, 0, 320, 90)];
        gListShown = YES;
        BOOL m = h->mount(gStrip);
        h->relayout(gStrip);
        KDrain();
        CHECK(gKHooks == 0 && method_getImplementation(insM) == insBefore, "no hook made");
        CHECK(!m && !h->mounted(gStrip) && gStrip.superview == nil && !h->alive(gStrip), "not mounted, not alive");
        CHECK(gUpdates == 0 && gUpdatesInside == 0 && gKMissingCalls == 0 && !gKInsideIPadOS && gKListTop < 0.0 && KTopOf(gComb) == 302.0,
              "no update asked of iPadOS (nor of a missing method), its top inset its own (302)");
#else
        CHECK(h->available(), "iPadOS 18.5's classes and types: available");
        gStrip = [[KStrip alloc] initWithFrame:CGRectMake(0, 0, 320, 90)];
        CHECK(!h->mount(gStrip) && gStrip.superview == nil, "before install: no mount (its hooks are not in)");
        gStrip = nil;
        h->install(); h->install();
        CHECK(gKHooks == 2, "install (twice): two hooks, once");
        CHECK(method_getImplementation(class_getInstanceMethod([NCNotificationStructuredListViewController class], @selector(viewDidLayoutSubviews))) == (IMP)h18Layout
              && method_getImplementation(class_getInstanceMethod([UIViewController class], @selector(viewDidLayoutSubviews))) != (IMP)h18Layout,
              "the layout hook on the list controller's class (18.5 gives it none of its own), UIViewController's untouched");
        CHECK(KTopOf(gComb) == 302.0, "no strip yet: iPadOS's own top inset (302)");
        // ---- mount: the strip in the list's own view
        gStrip = [[KStrip alloc] initWithFrame:CGRectMake(0, 0, 320, 90)];
        gStrip.hidden = YES;
        CHECK(!h->mounted(gStrip) && !h->alive(gStrip), "before the mount: not mounted, not alive");
        BOOL m1 = h->mount(gStrip), m2 = h->mount(gStrip);
        KDrain();
        CHECK(m1 && m2 && h->mounted(gStrip) && gStrip.superview == gSLVC.view && gStrip.translatesAutoresizingMaskIntoConstraints
              && (gStrip.autoresizingMask & UIViewAutoresizingFlexibleWidth), "mount (twice): the strip in the list's own view, laid out by frame");
        CHECK(gUpdates == 0 && KTopOf(gComb) == 302.0, "mounted with the strip hidden: no room asked for (iPadOS's top 302)");
        // ---- shown: its place, and the list's room under it
        gStrip.hidden = NO;
        gKInsideIPadOS = YES;
        h->relayout(gStrip); h->relayout(gStrip);
        gKInsideIPadOS = NO;
        CHECK(gUpdatesInside == 0 && gUpdates == 0, "shown from inside an iPadOS call: no update of iPadOS's list inside it");
        KDrain();
        CHECK(gUpdates == 1 && gKListTop == 400.0 && KTopOf(gComb) == 400.0, "after it: one update, iPadOS's list starts 98 lower (the strip's 90 + 8): %.0f", gKListTop);
        CHECK(CGRectEqualToRect(gStrip.frame, CGRectMake(10, 302, 500, 90)), "the strip at iPadOS's top inset, 10 pt each side, 90 high: %s", KF(gStrip));
        CHECK(gSLVC.view.subviews.lastObject == gStrip, "in front of the list");
        // ---- fail-closed: never alive before it was seen on the screen in the list's window
        CHECK(!h->alive(gStrip) && gSyncSoon == 0, "the list out of its window: never seen, not alive");
        gListShown = YES;
        CHECK(h->alive(gStrip) && gSyncSoon == 1 && gSyncWhy && !strcmp(gSyncWhy, "host18-seen"), "the list in its window: seen there, alive; one sync asked for after the pass");
        CHECK(h->alive(gStrip) && gSyncSoon == 1, "  ... seen once in its place (no second sync)");
        CHECK(h->presenter() == gSLVC, "the options sheet comes from the list's controller while its view is in a window");
        gListShown = NO;
        CHECK(!h->alive(gStrip) && h->presenter() == nil, "the list out of its window again: not alive (the sheet from the Cover Sheet)");
        gListShown = YES;
        gKWinHidden = YES;
        CHECK(!h->alive(gStrip), "its window hidden: not alive");
        gKWinHidden = NO;
        gSLVC.view.hidden = YES;
        CHECK(!h->alive(gStrip), "a view above it hidden: not alive");
        gSLVC.view.hidden = NO;
        gSLVC.view.alpha = 0.3;
        CHECK(!h->alive(gStrip), "drawn at 0.3 alpha: not alive");
        gSLVC.view.alpha = 1.0;
        gStrip.userInteractionEnabled = NO;
        CHECK(!h->alive(gStrip), "its touches off: not alive");
        gStrip.userInteractionEnabled = YES;
        CHECK(h->alive(gStrip), "all back: alive");
        gKStripH = 30.0; h->relayout(gStrip); KDrain();
        CHECK(!h->alive(gStrip) && gStrip.frame.size.height == 30.0 && gKListTop == 340.0, "laid out 30 pt high (under 44): not alive (the room 38)");
        gKStripH = 90.0; h->relayout(gStrip); KDrain();
        CHECK(h->alive(gStrip) && gKListTop == 400.0, "90 again: alive, the room 98 again");
        // ---- a place off the screen is never seen
        h->unmount(gStrip); KDrain();
        CHECK(gStrip.superview == nil && !h->mounted(gStrip) && !h->alive(gStrip) && gKListTop == 302.0, "unmount: the strip out, not alive, iPadOS's list at its own top");
        gListShown = NO;
        h->mount(gStrip); KDrain();
        gKTop = 900.0; [gComb _updateListViewContentInset]; KDrain();
        gListShown = YES;
        CHECK(gStrip.frame.origin.y == 900.0 && !h->alive(gStrip), "iPadOS's top moved below the screen's edge: the strip follows it there, never seen, not alive: %s", KF(gStrip));
        gKTop = 302.0; [gComb _updateListViewContentInset]; KDrain();
        CHECK(gStrip.frame.origin.y == 302.0 && h->alive(gStrip) && gKListTop == 400.0, "back at 302: seen there, alive, the room under it again");
        // ---- a widget row under the clock that holds widgets keeps the strip under it
        gRow = CGRectMake(60, 250, 400, 120);
        h->relayout(gStrip); KDrain();
        CHECK(gStrip.frame.origin.y == 378.0 && gKListTop == 476.0, "a widget row to 370 over the column: the strip 8 pt under it (378), iPadOS's list under the strip (476): %s, %.0f", KF(gStrip), gKListTop);
        gRow = CGRectMake(-200, 250, 150, 120);
        h->relayout(gStrip); KDrain();
        CHECK(gStrip.frame.origin.y == 302.0 && gKListTop == 400.0, "a row beside the list column: the strip at the top inset again, the room 98");
        gRow = CGRectNull;
        // ---- the list's layout passes
        [gSLVC.view addSubview:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 520, 40)]];
        CHECK(gSLVC.view.subviews.lastObject != gStrip, "(a view iPadOS adds later is in front)");
        [gSLVC viewDidLayoutSubviews];
        CHECK(gSLVC.view.subviews.lastObject == gStrip, "the list's layout pass: the strip in front again");
        gSLVC.view.frame = CGRectMake(0, 0, 600, 1024);
        [gSLVC viewDidLayoutSubviews];
        CHECK(CGRectEqualToRect(gStrip.frame, CGRectMake(10, 302, 580, 90)), "a wider list column: the strip follows (580): %s", KF(gStrip));
        gSLVC.view.frame = CGRectMake(0, 0, 520, 1024);
        [gSLVC viewDidLayoutSubviews];
        CGRect before = gStrip.frame;
        UIViewController *other = [UIViewController new];
        other.view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
        h18Layout(other, @selector(viewDidLayoutSubviews));
        CHECK(CGRectEqualToRect(gStrip.frame, before) && gStrip.superview == gSLVC.view, "another controller's layout pass: nothing of ours moves");
        // ---- the room only while the strip shows
        gStrip.hidden = YES; h->relayout(gStrip); KDrain();
        CHECK(gKListTop == 302.0 && !h->alive(gStrip), "hidden: iPadOS's list back at its own top (no empty room), not alive");
        gStrip.hidden = NO; h->relayout(gStrip); KDrain();
        CHECK(gKListTop == 400.0 && h->alive(gStrip), "shown again: the room, alive");
        gFeatureOn = NO; h->relayout(gStrip); KDrain();
        CHECK(gKListTop == 302.0, "the part off: no room");
        gFeatureOn = YES; gFault = YES; h->relayout(gStrip); KDrain();
        CHECK(gKListTop == 302.0, "the test fault: no room");
        gFault = NO; h->relayout(gStrip); KDrain();
        CSCombinedListViewController *c2 = [CSCombinedListViewController new];
        CHECK(gKListTop == 400.0 && KTopOf(c2) == 302.0 && KTopOf(gComb) == 400.0, "another combined list controller keeps iPadOS's own insets");
        // ---- a new list controller
        NCNotificationStructuredListViewController *old = gSLVC, *nw = [NCNotificationStructuredListViewController new];
        [nw loadViewIfNeeded];
        gSLVC = nw;
        CHECK(!h->mounted(gStrip) && !h->alive(gStrip), "a new list controller: not mounted there yet, not alive");
        h->mount(gStrip); KDrain();
        CHECK(gStrip.superview == nw.view && h->alive(gStrip) && CGRectEqualToRect(gStrip.frame, CGRectMake(10, 302, 500, 90)), "mount there: the strip in its view, placed, seen, alive");
        gSLVC = old;
        CHECK(!h->alive(gStrip), "(the old list controller again: the strip is not in its view: not alive)");
        gSLVC = nw;
        // ---- unmount
        h->unmount(gStrip); KDrain();
        CHECK(gStrip.superview == nil && !h->mounted(gStrip) && !h->alive(gStrip) && gKListTop == 302.0, "unmount: the strip out, not mounted, iPadOS's list at its own top");
        // ---- where another tweak's strip is looked for
        gAdj = [CSNotificationAdjunctListViewController new]; gAdj.kStack = [UIStackView new];
        CHECK(h->coexistRoot() == gAdj.kStack, "the coexistence walk reads the adjunct stack, as on 15-17 (where another strip goes)");
#if DEBUG
        CHECK(h->debugLine && [h->debugLine() containsString:@"hooks 1"], "the debug dump's host line: %s", h->debugLine ? h->debugLine().UTF8String : "-");
#else
        CHECK(h->debugLine == NULL, "a release build has no debug line");
#endif
#endif
        printf("test-locknotifhost%s: %d checks, %d failed\n",
#if defined(K_WRONG_TYPES)
               " (wrong types)",
#elif defined(K_NO_UPDATE)
               " (a method missing)",
#elif DEBUG
               " (debug)",
#else
               " (release)",
#endif
               gChecks, gFails);
        return gFails ? 1 : 0;
    }
}
