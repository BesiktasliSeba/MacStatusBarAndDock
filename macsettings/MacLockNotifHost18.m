// MacLockNotifHost18.m -- Group Notifications by App's host on iPadOS 18 (F50R, 1.8.9.7; MacLockNotifHost.h): the strip is a subview of the
// notification list's own view (NCNotificationStructuredListViewController's view: the list column), in front of the list, with 10 pt side
// insets, at the line iPadOS starts the list's content on (its top content inset: under the clock and its date line, beside the widget
// column). That view is laid out and in the Cover Sheet's window whenever the Lock Screen or Notification Center shows, whatever the list
// holds: seen on a running iPadOS 18.5 with no notification and with six, with a Live Activity, after lock / wake and respring, in
// Notification Center, in portrait and back in landscape, never over the widgets. While the strip shows, iPadOS's list starts the strip's
// height + 8 pt lower: one hook, -[CSCombinedListViewController _listViewDefaultContentInsets] (the insets iPadOS sizes its list with, the
// clock's spacer included), then iPadOS's own -_updateListViewContentInset; so no card, Live Activity or Now Playing draws under the strip.
// iPadOS 18.5's Live Activities and Now Playing are items of that list: they come under the strip, above the cards.
// A widget row under the clock that holds widgets keeps the strip under it (MLNotifHostWidgetRowIn).
// Fail-closed: the strip is alive only once it has been seen in the list's window, drawn (no hidden view above it, its alpha) and at least
// 44 pt of it on the screen, at least once since it went into its place; and only while it is still drawn in that window. Until then nothing
// is held back from iPadOS's list (MacLockScreen.x gives every held notification back at once).
// (1.8.9.6's iPadOS 18 host, an item of the list's own supplementary section, never had its item in a window on iPadOS 18.5: it is gone.)
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <substrate.h>
#include "MacLockNotifHost.h"
#include "../common/MacLockNotifHostKind.h"

#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

#define ML18_INSET 10.0    // (the strip's side insets, as in the 15-17 stack)
#define ML18_GAP 8.0       // (between the strip and iPadOS's first list item: iPadOS 18.5's own item spacing)
#define ML18_SEEN_H 44.0   // (the least height of the strip on the screen that counts as seen)

// ---------------------------------------------------------------------------------------------------------------- hooks and calls (types: iPadOS 18.5)
// Every method this host hooks or calls, with the types iPadOS 18.5 gives it (Apple's 18.5 IPSW, tools/hooktypes-ipados.txt; the list
// controller's viewDidLayoutSubviews is UIViewController's own there: the hook acts for the list's controller alone): checked with
// HookTypes.h's check before the first hook or call (tools/test-hooktypes.sh reads the table). All must be there: a missing one leaves the
// host unavailable.
static const MSBDHookSig kHookSigs_MLNotifHost18[] = {
    {"CSCombinedListViewController", "_listViewDefaultContentInsets", "{dddd}@:"},
    {"CSCombinedListViewController", "_updateListViewContentInset", "v@:"},
    {"NCNotificationStructuredListViewController", "viewDidLayoutSubviews", "v@:"},
};
static BOOL ML18TypesOK(void) {
    static int ok = -1;   // (decided once per SpringBoard life: the classes are SpringBoard's own frameworks, loaded before the Cover Sheet exists)
    if (ok < 0) {
        BOOL there = YES;
        for (size_t i = 0; i < sizeof(kHookSigs_MLNotifHost18) / sizeof(kHookSigs_MLNotifHost18[0]); i++) {
            Class c = objc_getClass(kHookSigs_MLNotifHost18[i].cls);
            if (!c || !class_getInstanceMethod(c, sel_registerName(kHookSigs_MLNotifHost18[i].sel))) there = NO;
        }
        ok = there && MLNotifHostTypesOK(kHookSigs_MLNotifHost18, sizeof(kHookSigs_MLNotifHost18) / sizeof(kHookSigs_MLNotifHost18[0]), "MLNotifHost18") ? 1 : 0;
    }
    return ok == 1;
}

static BOOL g18Hooked;               // the two hooks are in (install, once per SpringBoard life)
static double g18Top = -1.0;          // iPadOS's own top content inset of the list, as it last computed it (-1: not yet)
static double g18Room;                // the points our hook adds to it now (0: the strip is not shown)
static BOOL g18Seen;                  // seen on the screen in the list's window since it went into its place (the fail-closed rule)
static __weak UIView *g18SeenIn;      // ... in this list view

static UIEdgeInsets (*o18Insets)(id, SEL);
static void (*o18Layout)(id, SEL);
static void ML18Place(UIView *strip);
static void ML18Relayout(UIView *strip);

static UIView *ML18ListView(void) {   // the list column: the notification list controller's own view
    UIViewController *slvc = MLNotifHostStructuredVC();
    return slvc.isViewLoaded ? slvc.view : nil;
}
// iPadOS's own top inset (the hook keeps the last one iPadOS computed; before that, iPadOS's own method asked: under our hook its original,
// else the method's own implementation, called with its struct answer typed)
static double ML18ListTop(void) {
    if (g18Top >= 0.0) return g18Top;
    UIViewController *comb = MLNotifHostCombinedVC();
    if (!comb || !ML18TypesOK()) return -1.0;
    SEL s = sel_registerName("_listViewDefaultContentInsets");
    UIEdgeInsets (*f)(id, SEL) = o18Insets;
    if (!f) {
        Method m = class_getInstanceMethod(object_getClass(comb), s);
        f = m ? (UIEdgeInsets (*)(id, SEL))method_getImplementation(m) : NULL;
    }
    if (!f) return -1.0;
    UIEdgeInsets e = f(comb, s);
    return e.top >= 0.0 ? e.top : -1.0;
}
// iPadOS lays its list out again with the insets it asks for now (ours included): its own update, then a layout pass. Once, after the pass
// that asked (the strip is shown or hidden from inside iPadOS's own list insert and remove calls: never in the middle of them).
static BOOL g18AskPending;
static void ML18AskListInsets(void) {
    if (g18AskPending) return;
    g18AskPending = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        g18AskPending = NO;
        UIViewController *comb = MLNotifHostCombinedVC();
        if (!comb || !comb.isViewLoaded || !ML18TypesOK()) return;
        ((void (*)(id, SEL))objc_msgSend)(comb, sel_registerName("_updateListViewContentInset"));
        [comb.view setNeedsLayout];
    });
}

static UIEdgeInsets h18Insets(id self, SEL _cmd) {
    UIEdgeInsets e = o18Insets(self, _cmd);
    if (!MLNotifHostCurrentStrip() || self != (id)MLNotifHostCombinedVC()) return e;   // (nothing of ours before the strip exists)
    if (fabs(e.top - g18Top) > 0.5) {   // (another top: the orientation, Notification Center; the strip follows after this layout pass)
        g18Top = e.top;
        dispatch_async(dispatch_get_main_queue(), ^{ ML18Relayout(MLNotifHostCurrentStrip()); });
    }
    if (g18Room > 0.0) e.top += g18Room;
    return e;
}
static void h18Layout(id self, SEL _cmd) {
    o18Layout(self, _cmd);
    UIView *strip = MLNotifHostCurrentStrip();
    if (!strip || self != (id)MLNotifHostStructuredVC()) return;   // (the list's controller alone; every other passes straight on)
    UIViewController *vc = (UIViewController *)self;
    if (vc.isViewLoaded && strip.superview == vc.view) ML18Place(strip);
}

// ---------------------------------------------------------------------------------------------------------------- seen and drawn
// Drawn in the list's window now: in it, no hidden view from the strip up, its alpha with every one above it, laid out at a usable size.
static BOOL ML18Drawn(UIView *strip, UIWindow *lw) {
    if (!strip || !lw || strip.window != lw) return NO;
    if (strip.bounds.size.height < ML18_SEEN_H || strip.bounds.size.width < 64.0) return NO;
    CGFloat a = 1.0;
    for (UIView *v = strip; v && v != lw; v = v.superview) {
        if (v.hidden) return NO;
        a *= v.alpha;
    }
    return a > 0.5;
}
// On the screen: the part of the strip every clipping view above it and the window let show is at least 44 pt high and 64 wide.
static BOOL ML18OnScreen(UIView *strip, UIWindow *lw) {
    CGRect r = [strip convertRect:strip.bounds toView:nil];
    for (UIView *v = strip.superview; v && v != lw; v = v.superview) {
        if (v.clipsToBounds) r = CGRectIntersection(r, [v convertRect:v.bounds toView:nil]);
        if (CGRectIsNull(r)) return NO;
    }
    r = CGRectIntersection(r, lw.bounds);
    return !CGRectIsNull(r) && r.size.height >= ML18_SEEN_H && r.size.width >= 64.0;
}
static void ML18NoteSeen(UIView *strip, UIView *lv) {
    if (g18Seen && g18SeenIn == lv) return;
    UIWindow *lw = lv.window;
    if (!lw || lw.hidden || !ML18Drawn(strip, lw) || !ML18OnScreen(strip, lw)) return;
    g18Seen = YES;
    g18SeenIn = lv;
    DM_FEATURE_MARK("lock-notif-host-18-seen");
    MLNotifHostLog(@"groupNotifs host 18: the strip seen in the list's window %@", NSStringFromCGRect([strip convertRect:strip.bounds toView:nil]));
    // (the list follows the model once this layout pass is over: never inside iPadOS's own layout)
    MLNotifHostSyncSoon("host18-seen");
}

// ---------------------------------------------------------------------------------------------------------------- the place
// The strip's frame in the list view, from iPadOS's top inset now: the line the list's content starts on (the inset from the top of the
// list's scroll view; *base), or under a widget row over the column that holds widgets; 10 pt each side. The room the list needs under it.
static CGRect ML18Frame(UIView *lv, double top, CGFloat *base) {
    CGFloat y = (CGFloat)top;
    for (UIView *s in lv.subviews) if ([s isKindOfClass:[UIScrollView class]]) { y += s.frame.origin.y; break; }
    CGRect f = CGRectMake(ML18_INSET, y, MAX(0.0, lv.bounds.size.width - 2.0 * ML18_INSET), MLNotifHostStripHeight());
    CGRect row = MLNotifHostWidgetRowIn(lv);
    if (!CGRectIsNull(row) && CGRectGetMinX(row) < CGRectGetMaxX(f) && CGRectGetMaxX(row) > CGRectGetMinX(f) && CGRectGetMaxY(row) + ML18_GAP > f.origin.y)
        f.origin.y = CGRectGetMaxY(row) + ML18_GAP;
    *base = y;
    return f;
}
static double ML18RoomFor(CGRect f, CGFloat base) { return (double)(f.origin.y - base + f.size.height) + ML18_GAP; }
// The strip put there, in front of the list (a view iPadOS adds later stays under it).
static void ML18Place(UIView *strip) {
    UIView *lv = ML18ListView();
    if (!strip || !lv || strip.superview != lv) return;
    double top = ML18ListTop();
    if (top < 0.0) return;
    CGFloat base = 0.0;
    CGRect f = ML18Frame(lv, top, &base);
    if (!CGRectEqualToRect(strip.frame, f)) strip.frame = f;
    if (lv.subviews.lastObject != strip) [lv bringSubviewToFront:strip];
    // (a widget row came or went since the room was asked for: the room follows, after this pass)
    if (g18Room > 0.0 && fabs(ML18RoomFor(f, base) - g18Room) > 0.5) dispatch_async(dispatch_get_main_queue(), ^{ ML18Relayout(MLNotifHostCurrentStrip()); });
    ML18NoteSeen(strip, lv);
}

// ---------------------------------------------------------------------------------------------------------------- the host
static BOOL ML18Available(void) {
    return objc_getClass("NCNotificationStructuredListViewController") != Nil && objc_getClass("CSCombinedListViewController") != Nil && ML18TypesOK();
}
static void ML18Install(void) {   // (the two hooks, once per SpringBoard life, only with every method there as iPadOS 18.5 types it)
    static BOOL done;
    if (done || !ML18TypesOK()) return;
    done = YES;
    MSHookMessageEx(objc_getClass("CSCombinedListViewController"), sel_registerName("_listViewDefaultContentInsets"), (IMP)h18Insets, (IMP *)&o18Insets);
    MSHookMessageEx(objc_getClass("NCNotificationStructuredListViewController"), sel_registerName("viewDidLayoutSubviews"), (IMP)h18Layout, (IMP *)&o18Layout);
    g18Hooked = o18Insets != NULL && o18Layout != NULL;
    MLNotifHostLog(@"groupNotifs host 18: hooks in %d", g18Hooked);
}
static BOOL ML18Mounted(UIView *strip) {
    UIView *lv = ML18ListView();
    return strip != nil && lv != nil && strip.superview == lv;
}
static BOOL ML18Mount(UIView *strip) {
    UIView *lv = ML18ListView();
    if (!strip || !lv || !g18Hooked) return NO;
    if (strip.superview != lv) {
        [strip removeFromSuperview];
        strip.translatesAutoresizingMaskIntoConstraints = YES;
        strip.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [lv addSubview:strip];
        g18Seen = NO;   // (a new place: it has to be seen there first)
        g18SeenIn = nil;
        DM_FEATURE_MARK("lock-notif-host-18");
        MLNotifHostLog(@"groupNotifs host 18: the strip in the list view %p", lv);
    }
    ML18Relayout(strip);
    return strip.superview == lv;
}
// The room follows the strip: the strip's height + 8 pt (and a widget row's push) while it shows in its place, none otherwise.
static void ML18Relayout(UIView *strip) {
    BOOL shows = ML18Mounted(strip) && !strip.hidden && MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected();
    double top = shows ? ML18ListTop() : -1.0;
    double room = 0.0;
    if (shows && top >= 0.0) {
        CGFloat base = 0.0;
        CGRect f = ML18Frame(ML18ListView(), top, &base);
        room = ML18RoomFor(f, base);
    }
    if (fabs(room - g18Room) > 0.5) {
        g18Room = room;
        ML18AskListInsets();
    }
    if (shows) ML18Place(strip);
}
static void ML18Unmount(UIView *strip) {
    UIView *lv = ML18ListView();
    if (strip && (strip.superview == lv || lv == nil)) [strip removeFromSuperview];
    g18Seen = NO;
    g18SeenIn = nil;
    if (g18Room > 0.0) {
        g18Room = 0.0;
        ML18AskListInsets();
    }
}
// Alive (fail-closed): in its place in the list view, the list in a shown window on the main screen, seen there on the screen at least once
// since it went in, and drawn there now; else nothing is withheld from iPadOS's list.
static BOOL ML18Alive(UIView *strip) {
    UIView *lv = ML18ListView();
    if (!strip || !lv || strip.superview != lv) return NO;
    UIWindow *lw = lv.window;
    if (!lw || lw.hidden || (lw.screen != nil && lw.screen != [UIScreen mainScreen])) return NO;
    ML18NoteSeen(strip, lv);
    if (!g18Seen || g18SeenIn != lv) return NO;
    return ML18Drawn(strip, lw) && strip.userInteractionEnabled;
}
// (another tweak's strip goes where 15-17 put ours: the adjunct stack, the place Axon uses; on 18 its stack is out of the window, the same
//  look-up as the 15-17 host's so the coexistence verdict reads the same place on every iPadOS)
static UIView *ML18CoexistRoot(void) {
    UIViewController *adj = MLNotifHostAdjunctVC();
    SEL s = sel_registerName("_stackView");
    if (!adj || ![adj respondsToSelector:s]) return nil;
    Method m = class_getInstanceMethod(object_getClass(adj), s);
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (!e || e[0] != '@' || method_getNumberOfArguments(m) != 2) return nil;
    id sv = ((id (*)(id, SEL))objc_msgSend)(adj, s);
    return [sv isKindOfClass:[UIView class]] ? (UIView *)sv : nil;
}
static UIViewController *ML18Presenter(void) {   // (the list's controller while its view is in a window; else the Cover Sheet's)
    UIViewController *slvc = MLNotifHostStructuredVC();
    return slvc.isViewLoaded && slvc.view.window ? slvc : nil;
}

#if DEBUG
static NSString *ML18DebugLine(void) {
    UIView *lv = ML18ListView(), *strip = MLNotifHostCurrentStrip();
    return [NSString stringWithFormat:@"list view in window %d, strip in it %d front %d, seen %d, top %.1f room %.1f, strip %@, hooks %d",
            lv.window != nil, strip != nil && strip.superview == lv, strip != nil && lv.subviews.lastObject == strip, g18Seen && g18SeenIn == lv,
            g18Top, g18Room, strip.window ? NSStringFromCGRect([strip convertRect:strip.bounds toView:nil]) : @"-", g18Hooked];
}
#define ML18_DEBUG_LINE ML18DebugLine
#else
#define ML18_DEBUG_LINE NULL
#endif

static const MLNotifHost kMLNotifHostDef18 = {
    "18", NO, ML18Available, ML18Install, ML18Mount, ML18Unmount, ML18Mounted, ML18Relayout, ML18Alive,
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
