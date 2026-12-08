// MacLockNotifHostStack.x -- Group Notifications by App's host on iPadOS 15-17 (F50R, 1.8.9.6; MacLockNotifHost.h): the strip is an arranged
// subview of CSNotificationAdjunctListViewController's stack view, under the clock, after Now Playing. This is 1.8.9.5's host moved here
// unchanged (the five hooks, the stack mount and the layout nudge): proven on iPadOS 15.6.1, 16.7.7 and 17.5.1
// devices. iPadOS 18 never gets these hooks: its adjunct items live in the notification list (MacLockNotifHost18.m).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "MacLockNotifHost.h"


static id MLStackCall(id o, SEL s) {
    if (!o || ![o respondsToSelector:s]) return nil;
    Method m = class_getInstanceMethod(object_getClass(o), s);
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    if (!e || e[0] != '@' || method_getNumberOfArguments(m) != 2) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
static id MLStackIvar(id o, const char *name) {
    if (!o) return nil;
    Ivar v = class_getInstanceVariable(object_getClass(o), name);
    const char *t = v ? ivar_getTypeEncoding(v) : NULL;
    return t && t[0] == '@' ? object_getIvar(o, v) : nil;
}

static NSArray<NSLayoutConstraint *> *gStackConstraints;

static UIStackView *MLStackView(UIViewController *adjunctVC) {
    if (!adjunctVC) return nil;
    id sv = MLStackCall(adjunctVC, NSSelectorFromString(@"_stackView")) ?: MLStackIvar(adjunctVC, "_stackView");
    return [sv isKindOfClass:[UIStackView class]] ? (UIStackView *)sv : nil;
}
static void MLStackEnsureLast(UIView *strip, UIStackView *sv) {
    if (!sv || !strip || strip.superview != sv) return;
    if (sv.arrangedSubviews.lastObject != strip) {
        [sv removeArrangedSubview:strip];
        [sv addArrangedSubview:strip];
    }
}

// ---------------------------------------------------------------------------------------------------------------- the host
static const MSBDHookSig kHookSigs_MLNotifHostStack[] = {
    {"CSNotificationAdjunctListViewController", "viewDidLoad", "v@:"},
    {"CSNotificationAdjunctListViewController", "viewDidLayoutSubviews", "v@:"},
    {"CSNotificationAdjunctListViewController", "isPresentingContent", "B@:"},
    {"CSNotificationAdjunctListViewController", "_insertItem:atPreferredIndex:animated:", "v@:@qB"},
    {"CSCombinedListViewController", "hasContent", "B@:"},
};
#define ML_STACK_TYPES_OK() MLNotifHostTypesOK(kHookSigs_MLNotifHostStack, sizeof(kHookSigs_MLNotifHostStack) / sizeof(kHookSigs_MLNotifHostStack[0]), "MLNotifHostStack")

static BOOL MLStackAvailable(void) {   // (_stackView is a method on 15.6.1-18.5, no ivar: tools/hostivars-ipados.txt)
    return objc_getClass("CSNotificationAdjunctListViewController") != Nil && objc_getClass("CSCombinedListViewController") != Nil
        && [objc_getClass("CSNotificationAdjunctListViewController") instancesRespondToSelector:NSSelectorFromString(@"_stackView")]
        && ML_STACK_TYPES_OK();
}
static BOOL MLStackMounted(UIView *strip) {
    UIStackView *sv = MLStackView(MLNotifHostAdjunctVC());
    return strip != nil && sv != nil && strip.superview == sv;
}
static BOOL MLStackMount(UIView *strip) {
    UIStackView *sv = MLStackView(MLNotifHostAdjunctVC());
    if (!sv || !strip) return NO;
    if (strip.superview != sv) {
        if (gStackConstraints.count) {
            [NSLayoutConstraint deactivateConstraints:gStackConstraints];
            gStackConstraints = nil;
        }
        if ([strip.superview isKindOfClass:[UIStackView class]]) {
            [(UIStackView *)strip.superview removeArrangedSubview:strip];
        }
        [strip removeFromSuperview];
        strip.translatesAutoresizingMaskIntoConstraints = NO;
        [sv addArrangedSubview:strip];
        NSLayoutConstraint *cx = [strip.centerXAnchor constraintEqualToAnchor:sv.centerXAnchor];
        NSLayoutConstraint *lead = [strip.leadingAnchor constraintEqualToAnchor:sv.leadingAnchor constant:10.0];
        NSLayoutConstraint *trail = [strip.trailingAnchor constraintEqualToAnchor:sv.trailingAnchor constant:-10.0];
        NSLayoutConstraint *ht = [strip.heightAnchor constraintEqualToConstant:MLNotifHostStripHeight()];
        // Priority 999 avoids Auto Layout conflict with UIStackView's required UISV-hiding height=0 constraint when hidden=YES.
        cx.priority = UILayoutPriorityRequired - 1;
        lead.priority = UILayoutPriorityRequired - 1;
        trail.priority = UILayoutPriorityRequired - 1;
        ht.priority = UILayoutPriorityRequired - 1;
        gStackConstraints = @[ cx, lead, trail, ht ];
        [NSLayoutConstraint activateConstraints:gStackConstraints];
        return strip.superview == sv;
    }
    MLStackEnsureLast(strip, sv);
    return YES;
}
static void MLStackUnmount(UIView *strip) {
    if (gStackConstraints.count) {
        [NSLayoutConstraint deactivateConstraints:gStackConstraints];
        gStackConstraints = nil;
    }
    if (!strip) return;
    if ([strip.superview isKindOfClass:[UIStackView class]]) {
        [(UIStackView *)strip.superview removeArrangedSubview:strip];
    }
    [strip removeFromSuperview];
}
static void MLStackRelayout(UIView *strip) {
    (void)strip;
    UIViewController *adj = MLNotifHostAdjunctVC();
    if (adj && adj.isViewLoaded) {
        SEL upd = NSSelectorFromString(@"_didUpdateDisplay");
        if ([adj respondsToSelector:upd]) {
            Method m = class_getInstanceMethod(object_getClass(adj), upd);
            const char *e = m ? method_getTypeEncoding(m) : NULL;
            if (e && e[0] == 'v' && method_getNumberOfArguments(m) == 2) {
                ((void (*)(id, SEL))objc_msgSend)(adj, upd);
            }
        }
        [adj.view setNeedsLayout];
        if (adj.view.window) [adj.view layoutIfNeeded];
    }
    UIViewController *comb = MLNotifHostCombinedVC();
    if (comb && comb.isViewLoaded) [comb.view setNeedsLayout];
}
// Alive: the strip is the stack's own and the stack is in a shown window on the main screen (the strip's own visibility and size are the
// model's other facts).
static BOOL MLStackAlive(UIView *strip) {
    UIStackView *sv = MLStackView(MLNotifHostAdjunctVC());
    if (!strip || !sv || strip.superview != sv) return NO;
    UIWindow *w = sv.window;
    return w != nil && !w.hidden && (w.screen == nil || w.screen == [UIScreen mainScreen]);
}
static UIView *MLStackCoexistRoot(void) { return MLStackView(MLNotifHostAdjunctVC()); }
static UIViewController *MLStackPresenter(void) { return MLNotifHostAdjunctVC(); }

%group MLNotifHostStack
%hook CSNotificationAdjunctListViewController
- (void)viewDidLoad {
    %orig;
    MLNotifHostNoteAdjunctVC((UIViewController *)self);
    if (MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected()) MLNotifHostMountAndRefresh();
}
- (void)viewDidLayoutSubviews {
    %orig;
    MLNotifHostNoteAdjunctVC((UIViewController *)self);
    if (!MLNotifHostFeatureEnabled()) return;
    UIStackView *sv = MLStackView((UIViewController *)self);
    UIView *strip = MLNotifHostCurrentStrip();
    if (sv && strip.superview == sv) MLStackEnsureLast(strip, sv);
    MLNotifHostSync("adjunct-layout");
}
- (BOOL)isPresentingContent {
    if (MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected()) return YES;
    return %orig;
}
- (void)_insertItem:(id)item atPreferredIndex:(long long)index animated:(BOOL)animated {
    %orig;
    if (MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected()) MLStackEnsureLast(MLNotifHostCurrentStrip(), MLStackView((UIViewController *)self));
}
%end
%hook CSCombinedListViewController
- (BOOL)hasContent {
    if (MLNotifHostFeatureEnabled() && !MLNotifHostFaultInjected() && MLNotifHostHasGroups()) return YES;
    return %orig;
}
%end
%end

// CSAdjunctItemView's calls the stack makes on its arranged subviews (so _stackView never throws on our strip): added to the strip's class
// only when this host goes in, so the iPadOS 18 host's strip never answers them. (1.8.9.5's stubs, the same bodies.)
static void MLStackItemNoop(id self, SEL _cmd) {}
static unsigned long long MLStackItemNoOverlay(id self, SEL _cmd) { return 0; }
static void MLStackItemSetPlatter(id self, SEL _cmd, UIView *platter) {
    SEL set = NSSelectorFromString(@"setPlatterView:");
    if ([self respondsToSelector:set]) ((void (*)(id, SEL, id))objc_msgSend)(self, set, platter);
}
static void MLStackAddItemCalls(void) {
    Class c = objc_getClass("MLNotifStripView");
    if (!c) return;
    class_addMethod(c, NSSelectorFromString(@"_updateSizeToMimic"), (IMP)MLStackItemNoop, "v@:");
    class_addMethod(c, NSSelectorFromString(@"_setPlatterView:"), (IMP)MLStackItemSetPlatter, "v@:@");
    class_addMethod(c, NSSelectorFromString(@"_layoutContentHost"), (IMP)MLStackItemNoop, "v@:");
    class_addMethod(c, NSSelectorFromString(@"_optionsForMainOverlay"), (IMP)MLStackItemNoOverlay, "Q@:");
}

static void MLStackInstall(void) {
    static BOOL done;
    if (done || !ML_STACK_TYPES_OK()) return;
    done = YES;
    MLStackAddItemCalls();
    %init(MLNotifHostStack);
    MLNotifHostLog(@"groupNotifs host stack: hooks in");
}

#if DEBUG
static NSString *MLStackDebugLine(void) {
    UIStackView *sv = MLStackView(MLNotifHostAdjunctVC());
    UIView *strip = MLNotifHostCurrentStrip();
    return [NSString stringWithFormat:@"stack %p in window %d, arranged %lu, strip last %d", sv, sv.window != nil, (unsigned long)sv.arrangedSubviews.count,
            strip != nil && sv.arrangedSubviews.lastObject == strip];
}
#define ML_STACK_DEBUG_LINE MLStackDebugLine
#else
#define ML_STACK_DEBUG_LINE NULL
#endif

static const MLNotifHost kMLNotifHostDefStack = {
    "stack", NO, MLStackAvailable, MLStackInstall, MLStackMount, MLStackUnmount, MLStackMounted, MLStackRelayout, MLStackAlive,
    MLStackCoexistRoot, MLStackPresenter, ML_STACK_DEBUG_LINE,
};
const MLNotifHost *MLNotifHostStack(void) { return &kMLNotifHostDefStack; }
