#import <substrate.h>
#if DEBUG
#define MSTestFlag(path) (access((path), F_OK) == 0)   // a /tmp test switch (debug builds only; a release build behaves as if none existed)
#else
#define MSTestFlag(path) 0
#endif
// MacAppBridge: runs inside every app. Requests from SpringBoard (resign keyboard, Share, Print, Edit commands, picked menu rows, Finder drops,
// Edit state queries and menu snapshots) arrive as scene actions on the client scene and reply on that action (common/AppBridgeRoute.h;
// MABRouteStart and MABRouteAction at the end of this file). SpringBoard cannot put the keyboard away itself: it belongs to the app.
#import <UIKit/UIKit.h>
#import <notify.h>
#import <objc/message.h>
#import <dlfcn.h>   // Dl_info/dladdr — used by the (still-off) idiom experiment below in both debug and release builds; only ever imported inside
                     // the #if DEBUG block before, which a real FINALPACKAGE=1 DEBUG=0 build of this exact file had apparently never caught.
#include "../common/AppBridgeRoute.h"
#include "../common/KeyboardPillRule.h"

// Tells SpringBoard when this app was tapped or clicked (a click of a trackpad or a mouse at once, a finger tap when it did not move), so its window can be
// raised; scrolling and dragging do not count. SpringBoard listens for "com.besiktasliseba.appbridge.touched.<hash>". What a tap is: common/TapRule.h,
// the same rule as the Stage Manager engine's (1.8.1).
#include "../common/TapRule.h"
static void MABTouched(void) {
    static uint32_t hash = 0; static char name[64]; static CFTimeInterval last = 0;
    if (!hash) {
        NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
        if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
        hash = 2166136261u;
        for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        snprintf(name, sizeof name, "com.besiktasliseba.appbridge.touched.%08x", hash);
    }
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.25) return;
    last = now;
    notify_post(name);
    notify_post("com.besiktasliseba.appbridge.anytouch");   // (any app: SpringBoard popovers of ours -- the Dock's Downloads panel -- close on a tap in an app)
}
static NSMutableDictionary<NSValue *, NSArray *> *gTouchStarts;
#if DEBUG
static void MABLog(NSString *line);
#endif

// "Print…"/"Share…" in the app name menu: found and activated the same way VoiceOver would (an accessibilityActivate on whatever looks right), not a
// keyboard shortcut, so it works with no hardware keyboard attached. A Share button is close to universal (the square-and-arrow-up icon, "Share" in
// every language VoiceOver speaks); a dedicated Print button is rarer, so Print falls back to Share when it does not find one of its own — Print is
// usually one of the choices inside the sheet Share opens.
static BOOL MABLabelMatches(NSString *label, NSString *keyword) {
    return label.length && [[label lowercaseString] containsString:keyword];
}
// A bar button item is not a view (no subviews of its own), but it is still an accessibility element with a label — VoiceOver reads a plain system
// "Action" (share) button as "Share", so the label is enough; walked separately from the view hierarchy below.
// A bar button whose OWN accessibilityLabel is empty (Notes' toolbar buttons all are) still has a real answer sitting on its customView, or a lone image
// view inside it — the customView is searched the same way a plain view is; failing that, whatever a tap would actually hit (the item itself, or its
// customView) is handed back so it can at least be tapped, even with no name to go on.
static id MABFindControl(UIView *v, NSString *keyword, int depth);
static id MABFindBarButton(UIViewController *vc, NSString *keyword, int depth) {
    if (!vc || depth > 6) return nil;
    NSArray<UIBarButtonItem *> *all = [[vc.navigationItem.rightBarButtonItems ?: @[] arrayByAddingObjectsFromArray:vc.navigationItem.leftBarButtonItems ?: @[]] arrayByAddingObjectsFromArray:vc.toolbarItems ?: @[]];
    for (UIBarButtonItem *item in all) {
        if (MABLabelMatches(item.accessibilityLabel, keyword)) return item;
        if (item.customView) { id found = MABFindControl(item.customView, keyword, 0); if (found) return found; }
    }
    for (UIViewController *c in vc.childViewControllers) { id found = MABFindBarButton(c, keyword, depth + 1); if (found) return found; }
    if (vc.presentedViewController) { id found = MABFindBarButton(vc.presentedViewController, keyword, depth + 1); if (found) return found; }
    return nil;
}
// A UITabBar's buttons (and some other stock controls) are not accessibility elements themselves at all — VoiceOver instead reads separate proxy
// objects the bar hands out through the classic UIAccessibilityContainer protocol (-accessibilityElementCount / -accessibilityElementAtIndex:), which
// every view can implement whether or not it is one. accessibilityActivate on the PROXY, once found, correctly reaches the real button behind it.
static id MABFindContainerElement(UIView *v, NSString *keyword, int depth) {
    if (!v || depth > 14) return nil;
    if ([v respondsToSelector:@selector(accessibilityElementCount)]) {
        NSInteger n = [v accessibilityElementCount];
        if (n != NSNotFound) for (NSInteger i = 0; i < n; i++) {
            id el = [v accessibilityElementAtIndex:i];
            if (!el) continue;
            NSString *label = [el respondsToSelector:@selector(accessibilityLabel)] ? [el accessibilityLabel] : nil;
            if (MABLabelMatches(label, keyword)) return el;
            // UIView elements are walked once through v.subviews in MABFindControl; only recurse into non-UIView accessibility containers.
        }
    }
    return nil;
}
static id MABFindControl(UIView *v, NSString *keyword, int depth) {
    if (!v || v.hidden || v.alpha < 0.05 || depth > 14) return nil;
    if (v.isAccessibilityElement && MABLabelMatches(v.accessibilityLabel, keyword)) return v;   // any view can answer for VoiceOver, not only UIControl
    id container = MABFindContainerElement(v, keyword, 0);
    if (container) return container;
    for (UIView *sub in v.subviews) { id found = MABFindControl(sub, keyword, depth + 1); if (found) return found; }
    return nil;
}
static id MABFindAnywhere(NSString *keyword) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray<UIWindow *> *windows = [UIApplication sharedApplication].windows;
#pragma clang diagnostic pop
    for (UIWindow *w in windows) { if (w.hidden || !w.rootViewController) continue; id f = MABFindBarButton(w.rootViewController, keyword, 0); if (f) return f; }
    for (UIWindow *w in windows) { if (w.hidden) continue; id f = MABFindControl(w, keyword, 0); if (f) return f; }
    return nil;
}
static BOOL MABAccessibilityTap(id el) {
    if (![el respondsToSelector:@selector(accessibilityActivate)]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(el, @selector(accessibilityActivate));
}
// Some controls (App Store's own tab bar, and the account/profile button in its nav bar) are not accessibility elements at all — ax=0,
// no label, nothing through the container protocol either — so MABFindAnywhere/MABFindControl never reach them, keyword or no keyword.
// When the class name is already known (found once via a class dump), it is faster and more reliable to search for that directly and
// activate it as an ordinary control, bypassing accessibility entirely.
static id MABFindViewByClassName(UIView *v, NSString *classSubstring, int depth) {
    if (!v || v.hidden || v.alpha < 0.05 || depth > 20) return nil;
    if ([NSStringFromClass([v class]) rangeOfString:classSubstring options:NSCaseInsensitiveSearch].location != NSNotFound) return v;
    for (UIView *sub in v.subviews) { id found = MABFindViewByClassName(sub, classSubstring, depth + 1); if (found) return found; }
    return nil;
}
static id MABFindClassAnywhere(NSString *classSubstring) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray<UIWindow *> *windows = [UIApplication sharedApplication].windows;
#pragma clang diagnostic pop
    for (UIWindow *w in windows) { if (w.hidden) continue; id f = MABFindViewByClassName(w, classSubstring, 0); if (f) return f; }
    return nil;
}
// A UIControl found this way has no accessibility label to activate through VoiceOver, but it is a real control all the same: firing its
// own touch-up-inside reaches whatever target/action it was set up with, same as a finger actually tapping it would.
static void MABActivateControl(id v) {
    if ([v isKindOfClass:[UIControl class]]) { [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside]; return; }
    MABAccessibilityTap(v);   // not a UIControl: fall back on the off chance it is still an accessibility element
}
// (MABTap above, debug-only, is unrelated: a tap-by-index helper for scripted UI testing)
// Many apps put Share (and Print, inside it) behind a secondary "More" button rather than a control labelled "Share" itself — Notes is one. When the
// keyword itself is not found directly, "More" is tried instead, and once whatever it opens (a menu, a popover, an action sheet — all just more view
// hierarchy) has had a moment to appear, the search runs again for the real keyword within that.
static void __attribute__((unused)) MABActivate(NSString *keyword) {
    id found = MABFindAnywhere(keyword);
#if DEBUG
    MABLog([NSString stringWithFormat:@"activate: %@ -> %@", keyword, found ? NSStringFromClass([found class]) : @"not found"]);
#endif
    if (found) { MABAccessibilityTap(found); return; }
    id more = MABFindAnywhere(@"more");
    if (!more) return;
    MABAccessibilityTap(more);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id foundNow = MABFindAnywhere(keyword);
#if DEBUG
        MABLog([NSString stringWithFormat:@"activate: %@ (after More) -> %@", keyword, foundNow ? NSStringFromClass([foundNow class]) : @"still not found"]);
#endif
        MABAccessibilityTap(foundNow);
    });
}
// ===== Print…/Share… v2 (M1 pipeline task 2, 2026-09-24) ===================================================================================
// Root cause of "Share and Print not working": Apple's own apps (Safari, Notes, Photos, ...) give their toolbar buttons their VoiceOver names through
// accessibility bundles that are only loaded while an assistive technology runs, so the label search above finds nothing (every label is nil; seen
// in Safari: "activate: share -> not found"). What those buttons do carry, always, is their SF Symbol: a Share button shows
// "square.and.arrow.up", a Print button "printer". So the button is found by its symbol first (then by label, for apps that label their buttons).
// When an app has no such button at all, the menu row still does something useful instead of nothing: Print… opens the standard print dialog for
// the app's main content (a web page, a text view, or else a picture of the window), and Share… opens the standard share sheet for the same content.
static UIView *MABFindSymbolViewBounded(UIView *v, NSString *symbol, int depth, int *budget) {
    if (!v || v.hidden || v.alpha < 0.05 || depth > 40 || (budget && *budget <= 0)) return nil;
    if (budget) (*budget)--;
    UIImage *img = nil;
    if ([v isKindOfClass:[UIImageView class]]) img = ((UIImageView *)v).image;
    else if ([v isKindOfClass:[UIButton class]]) img = [(UIButton *)v imageForState:UIControlStateNormal] ?: ((UIButton *)v).currentImage;
    if (img && [img.description containsString:[NSString stringWithFormat:@"symbol(system: %@)", symbol]] && !CGRectIsEmpty(v.bounds)) return v;
    for (UIView *sub in v.subviews.reverseObjectEnumerator) { UIView *f = MABFindSymbolViewBounded(sub, symbol, depth + 1, budget); if (f) return f; }
    return nil;
}
static UIView *MABFindSymbolView(UIView *v, NSString *symbol, int depth) {
    return MABFindSymbolViewBounded(v, symbol, depth, NULL);
}
// A toolbar / navigation bar button (UIBarButtonItem, drawn as a private _UIButtonBarButton) does not act on a touch-up-inside sent to its view: Notes'
// Share button was found and "tapped", and nothing opened (iPad 2, 30 Sep). Its item is found instead (the bar item whose view holds it) and its own
// action runs, as a real tap on it would: its primary action, else its target/action with the item as the sender (a share sheet anchors to it).
static UIBarButtonItem *MABBarItemForView(UIView *v) {
    NSMutableArray<UIViewController *> *todo = [NSMutableArray array];
    UIViewController *root = v.window.rootViewController; if (root) [todo addObject:root];
    while (todo.count) {
        UIViewController *vc = todo.lastObject; [todo removeLastObject];
        NSMutableArray *items = [NSMutableArray array];
        UINavigationItem *ni = vc.navigationItem;
        if (ni.leftBarButtonItems) [items addObjectsFromArray:ni.leftBarButtonItems];
        if (ni.rightBarButtonItems) [items addObjectsFromArray:ni.rightBarButtonItems];
        if (vc.toolbarItems) [items addObjectsFromArray:vc.toolbarItems];
        for (UIBarButtonItem *it in items) {
            UIView *iv = nil; @try { iv = [it valueForKey:@"view"]; } @catch (id e) {}
            if ([iv isKindOfClass:[UIView class]] && (v == iv || [v isDescendantOfView:iv])) return it;
        }
        [todo addObjectsFromArray:vc.childViewControllers];
        if (vc.presentedViewController) [todo addObject:vc.presentedViewController];
    }
    return nil;
}
static BOOL MABPerformBarItem(UIBarButtonItem *it) {
#if DEBUG
    MABLog([NSString stringWithFormat:@"bar item: enabled %d, target %@, responds %d", it.enabled, it.target ? NSStringFromClass([it.target class]) : @"nil", it.action && [it.target respondsToSelector:it.action]]);
#endif
    if (!it.enabled) return NO;
    UIAction *pa = it.primaryAction;
    if (pa) {
        void (^h)(UIAction *) = nil; @try { h = [pa valueForKey:@"handler"]; } @catch (id e) {}
        if (h) { h(pa); return YES; }
    }
    if (it.action) return [[UIApplication sharedApplication] sendAction:it.action to:it.target from:it forEvent:nil];
    return NO;
}
static BOOL MABTapView(UIView *v) {   // the nearest control around it gets a real touch-up-inside; else it is activated like VoiceOver would
    UIBarButtonItem *bar = MABBarItemForView(v);
#if DEBUG
    MABLog([NSString stringWithFormat:@"tap: bar item %@ (primary action %d, action %@)", bar, bar.primaryAction != nil, bar.action ? NSStringFromSelector(bar.action) : @"none"]);
#endif
    if (bar && MABPerformBarItem(bar)) return YES;
    for (UIView *x = v; x; x = x.superview) {
        if ([x isKindOfClass:[UIControl class]] && ((UIControl *)x).enabled) { [(UIControl *)x sendActionsForControlEvents:UIControlEventTouchUpInside]; return YES; }
        if ([x isKindOfClass:[UIWindow class]]) break;
    }
    return MABAccessibilityTap(v);
}
static UIWindow *MABKeyWindow(void) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIWindow *best = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) { if (w.hidden || !w.rootViewController) continue; if (w.isKeyWindow) return w; if (!best && w.windowLevel == UIWindowLevelNormal) best = w; }
#pragma clang diagnostic pop
    return best;
}
static BOOL MABTapSymbol(NSString *symbol) {
    UIWindow *key = MABKeyWindow();
    UIView *v = key ? MABFindSymbolView(key, symbol, 0) : nil;
    if (!v) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows) { if (w == key || w.hidden) continue; v = MABFindSymbolView(w, symbol, 0); if (v) break; }
#pragma clang diagnostic pop
    }
#if DEBUG
    MABLog([NSString stringWithFormat:@"symbol %@ -> %@", symbol, v ? NSStringFromClass([v.superview class]) : @"not found"]);
#endif
    return v ? MABTapView(v) : NO;
}
// The app's main content: the biggest visible web view or text view of the key window.
static UIView *MABMainContentView(void) {
    UIWindow *key = MABKeyWindow(); if (!key) return nil;
    Class web = NSClassFromString(@"WKWebView");
    UIView *best = nil; CGFloat bestArea = 0;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:key];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        if (v.hidden || v.alpha < 0.05) continue;
        if ((web && [v isKindOfClass:web]) || ([v isKindOfClass:[UITextView class]] && ((UITextView *)v).text.length)) {
            CGRect r = [v convertRect:v.bounds toView:key]; CGFloat area = CGRectIntersection(r, key.bounds).size.width * CGRectIntersection(r, key.bounds).size.height;
            if (area > bestArea) { bestArea = area; best = v; }
            continue;
        }
        [stack addObjectsFromArray:v.subviews];
    }
    return bestArea > 100 * 100 ? best : nil;
}
static UIImage *MABWindowPicture(void) {
    UIWindow *key = MABKeyWindow(); if (!key) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithBounds:key.bounds];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [key drawViewHierarchyInRect:key.bounds afterScreenUpdates:NO]; }];
}
static UIViewController *MABTopController(void) {
    UIViewController *vc = MABKeyWindow().rootViewController;
    while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) vc = vc.presentedViewController;
    return vc;
}
static void MABPrintContent(void) {
    UIView *content = MABMainContentView();
    UIPrintInteractionController *pic = [UIPrintInteractionController sharedPrintController];
    UIPrintInfo *info = [UIPrintInfo printInfo];
    info.jobName = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleName"] ?: @"Document";
    pic.printInfo = info;
    pic.printFormatter = nil; pic.printingItem = nil; pic.printPageRenderer = nil;
    if (content) pic.printFormatter = [content viewPrintFormatter];
    else { UIImage *img = MABWindowPicture(); if (!img) return; info.outputType = UIPrintInfoOutputPhoto; pic.printingItem = img; }
    UIWindow *key = MABKeyWindow();
    CGRect anchor = CGRectMake(CGRectGetMidX(key.bounds) - 1, 0, 2, 1);
    [pic presentFromRect:anchor inView:key animated:YES completionHandler:nil];
}
static void MABShareContent(void) {
    UIViewController *top = MABTopController();
    UIView *content = MABMainContentView();
#if DEBUG
    MABLog([NSString stringWithFormat:@"share sheet: top %@ (being presented %d), content %@, key window %@", top ? NSStringFromClass([top class]) : @"none", top.isBeingPresented, content ? NSStringFromClass([content class]) : @"none", MABKeyWindow()]);
#endif
    if (!top || top.isBeingPresented) return;
    NSMutableArray *items = [NSMutableArray array];
    if (content && [content respondsToSelector:NSSelectorFromString(@"URL")]) { id url = ((id (*)(id, SEL))objc_msgSend)(content, NSSelectorFromString(@"URL")); if ([url isKindOfClass:[NSURL class]]) [items addObject:url]; }
    if (!items.count && [content isKindOfClass:[UITextView class]]) [items addObject:((UITextView *)content).text];
    if (!items.count) { UIImage *img = MABWindowPicture(); if (img) [items addObject:img]; }
    if (!items.count) return;
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    UIWindow *key = MABKeyWindow();
    avc.popoverPresentationController.sourceView = key;
    avc.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(key.bounds) - 1, 0, 2, 1);
    avc.popoverPresentationController.permittedArrowDirections = UIPopoverArrowDirectionUp;
    [top presentViewController:avc animated:YES completion:nil];
}
static BOOL MABLabelIs(NSString *label, NSString *word) {   // "Share" or "Share…" or "Share Note", not "Shared with You"
    NSString *l = [label lowercaseString];
    return l.length && ([l isEqualToString:word] || [l hasPrefix:[word stringByAppendingString:@" "]] || [l hasPrefix:[word stringByAppendingString:@"…"]]);
}
static void MABShareOrPrint(BOOL print) {
    if (print) {
        if (MABTapSymbol(@"printer")) return;
        id l = MABFindAnywhere(@"print");
        if ([l isKindOfClass:[UIBarButtonItem class]]) { if (MABPerformBarItem(l)) return; }
        else if (l && MABLabelIs([l accessibilityLabel], @"print")) { MABAccessibilityTap(l); return; }
        MABPrintContent();
    } else {
        UIViewController *before = MABTopController();
        if (MABTapSymbol(@"square.and.arrow.up")) {   // (and if nothing opened after all: the share sheet of our own, so the row never does nothing)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (MABTopController() == before) {
#if DEBUG
                    MABLog(@"share: the app's Share button opened nothing -- our share sheet");
#endif
                    MABShareContent();
                }
            });
            return;
        }
        id l = MABFindAnywhere(@"share");
#if DEBUG
        MABLog([NSString stringWithFormat:@"share: no share symbol; label search -> %@ '%@'", l ? NSStringFromClass([l class]) : @"nothing", [l accessibilityLabel]]);
#endif
        if ([l isKindOfClass:[UIBarButtonItem class]]) {   // (a bar item is never VoiceOver-activated: that left Notes behind a half-open sheet, frozen)
            if (MABPerformBarItem(l)) return;
        } else if (l && MABLabelIs([l accessibilityLabel], @"share")) { MABAccessibilityTap(l); return; }
        MABShareContent();
    }
}
#if DEBUG
static void MABDumpClasses(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"classes:"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden) continue;
        [out appendFormat:@"\nwindow %@ %@", NSStringFromClass([w class]), NSStringFromCGRect(w.bounds)];
        void (^walk)(UIView *, int); __block __weak void (^weakWalk)(UIView *, int);
        void (^walkImpl)(UIView *, int) = ^(UIView *v, int depth) {
            if (!v || depth > 16) return;
            NSMutableString *pad = [NSMutableString string]; for (int i = 0; i < depth; i++) [pad appendString:@"  "];
            [out appendFormat:@"\n%@%@ ax=%d label=\"%@\"", pad, NSStringFromClass([v class]), v.isAccessibilityElement, v.accessibilityLabel];
            for (UIView *sub in v.subviews) weakWalk(sub, depth + 1);
        };
        walk = walkImpl; weakWalk = walkImpl;
        walk(w, 0);
    }
#pragma clang diagnostic pop
    MABLog(out);
}
static void MABDumpControls(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"controls:"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden) continue;
        void (^walk)(UIView *, int); __block __weak void (^weakWalk)(UIView *, int);
        void (^walkImpl)(UIView *, int) = ^(UIView *v, int depth) {
            if (!v || v.hidden || v.alpha < 0.05 || depth > 10) return;
            if ([v isKindOfClass:[UIControl class]] && v.accessibilityLabel.length) [out appendFormat:@"\n  view %@ label \"%@\"", NSStringFromClass([v class]), v.accessibilityLabel];
            for (UIView *sub in v.subviews) weakWalk(sub, depth + 1);
        };
        walk = walkImpl; weakWalk = walkImpl;
        walk(w, 0);
        if (w.rootViewController) {
            void (^dumpVC)(UIViewController *, int); __block __weak void (^weakDumpVC)(UIViewController *, int);
            void (^dumpVCImpl)(UIViewController *, int) = ^(UIViewController *vc, int depth) {
                if (!vc || depth > 8) return;
                for (UIBarButtonItem *item in vc.navigationItem.rightBarButtonItems) [out appendFormat:@"\n  rbar %@ label \"%@\"", NSStringFromClass([vc class]), item.accessibilityLabel];
                for (UIBarButtonItem *item in vc.navigationItem.leftBarButtonItems) [out appendFormat:@"\n  lbar %@ label \"%@\"", NSStringFromClass([vc class]), item.accessibilityLabel];
                for (UIBarButtonItem *item in vc.toolbarItems) [out appendFormat:@"\n  tbar %@ label \"%@\"", NSStringFromClass([vc class]), item.accessibilityLabel];
                for (UIViewController *c in vc.childViewControllers) weakDumpVC(c, depth + 1);
                if (vc.presentedViewController) weakDumpVC(vc.presentedViewController, depth + 1);
            };
            dumpVC = dumpVCImpl; weakDumpVC = dumpVCImpl;
            dumpVC(w.rootViewController, 0);
        }
    }
#pragma clang diagnostic pop
    MABLog(out);
}
#endif
// "Check for Updates…": the App Store's Updates tab has had no working itms-apps:// deep link since its iOS 13 redesign, and its tab bar
// exposes nothing to VoiceOver at all (every button ax=0, no label, nothing through the container protocol either; confirmed by a full class
// dump), so it can't be found or tapped that way. The account/profile avatar in the nav bar opens the same Updates screen (this is what Lynx's
// "Updates" tab actually does under the hood too, and it is why a manual tap on that avatar reaches Updates even in windowed App Store,
// where Lynx's replacement tab bar button does nothing): it is a real control, AppStore.AccountButton, just with no accessibility label of its
// own either, so it is found by class name instead and activated directly, bypassing accessibility entirely. (MSBDABChanUpdates, MABRouteAction)
static void MABStoreUpdates(void) {
    // Mac Status Bar asks several times to survive a cold launch (an ask before the App Store's scene is valid and active is not sent),
    // and the button is a toggle: tapping it again once Updates is already open closes it, and a further ask reopens it. gInFlight ensures only
    // one retry chain waits at a time; every ask that arrives while one is already in progress, or within 8 s of the last tap, is skipped.
    static BOOL gInFlight = NO;
    static CFTimeInterval lastActivated = 0;
    if (gInFlight || CACurrentMediaTime() - lastActivated < 8.0) {
#if DEBUG
        MABLog(@"updates: skipped, already in flight or activated recently");
#endif
        return;
    }
    gInFlight = YES;
    __block void (^attempt)(int);
    attempt = ^(int tries) {
        id btn = MABFindClassAnywhere(@"AccountButton");
#if DEBUG
        MABLog([NSString stringWithFormat:@"updates: try %d -> %@", tries, btn ? NSStringFromClass([btn class]) : @"not found"]);
#endif
        if (btn) { lastActivated = CACurrentMediaTime(); gInFlight = NO; MABActivateControl(btn); attempt = nil; return; }
        if (tries <= 0) { gInFlight = NO; attempt = nil; return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ attempt(tries - 1); });
    };
    attempt(8);
}
#if DEBUG
// Debug builds only: test helpers triggered from SpringBoard's debug triggers (dumpctrl, dumpcls, newwindow, taptabbutton).
static void MABRegisterActions(void) {
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    uint32_t hash = 2166136261u; for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[64];
    static int tokenDump = 0;
    snprintf(name, sizeof name, "com.besiktasliseba.appbridge.dumpctrl.%08x", hash);
    notify_register_dispatch(name, &tokenDump, dispatch_get_main_queue(), ^(int t) { MABDumpControls(); });
    static int tokenDumpCls = 0;
    snprintf(name, sizeof name, "com.besiktasliseba.appbridge.dumpcls.%08x", hash);
    notify_register_dispatch(name, &tokenDumpCls, dispatch_get_main_queue(), ^(int t) { MABDumpClasses(); });
    // newwindow (tests of the Stage Manager engine's windows, M-2): the app asks for a new window of its own -- what "Open in New Window" asks
    // (-[UIApplication requestSceneSessionActivation:userActivity:options:errorHandler:] with no session: a new scene of its default configuration)
    static int tokenNewWindow = 0;
    snprintf(name, sizeof name, "com.besiktasliseba.appbridge.newwindow.%08x", hash);
    notify_register_dispatch(name, &tokenNewWindow, dispatch_get_main_queue(), ^(int t) {
        UIApplication *app = [UIApplication sharedApplication];
        if (!app.supportsMultipleScenes) { MABLog(@"newwindow: this app has one window only (no multiple scenes)"); return; }
        [app requestSceneSessionActivation:nil userActivity:nil options:nil errorHandler:^(NSError *e) { MABLog([NSString stringWithFormat:@"newwindow: refused: %@", e]); }];
        MABLog([NSString stringWithFormat:@"newwindow: a new window asked for (%lu scene(s) before)", (unsigned long)app.connectedScenes.count]);
    });
    // taptabbutton: one-off test helper for the Arcade->Updates tab rename — finds the actual on-screen UITabBarButton whose label now reads
    // "Updates" and fires its own touch-up-inside, exercising the exact same path a finger tap on it would (through the real UITabBarController
    // delegate callback), not the account button directly.
    static int tokenTapTabButton = 0;
    snprintf(name, sizeof name, "com.besiktasliseba.appbridge.taptabbutton.%08x", hash);
    notify_register_dispatch(name, &tokenTapTabButton, dispatch_get_main_queue(), ^(int t) {
        // The label sits at a different depth under different buttons (confirmed by a class dump: some buttons wrap it in an extra view, some do
        // not), so this looks for the label itself anywhere in the tree, then walks back UP to the nearest UITabBarButton ancestor to tap.
        __block id found = nil;
        void (^walk)(UIView *, int); __block __weak void (^weakWalk)(UIView *, int);
        void (^walkImpl)(UIView *, int) = ^(UIView *v, int depth) {
            if (!v || found || depth > 20) return;
            if ([NSStringFromClass([v class]) isEqualToString:@"UITabBarButtonLabel"]) {
                NSString *text = [v respondsToSelector:@selector(text)] ? ((NSString *(*)(id, SEL))objc_msgSend)(v, @selector(text)) : nil;
                MABLog([NSString stringWithFormat:@"taptabbutton: saw label text=\"%@\"", text]);
                if ([text isEqualToString:@"Updates"]) {
                    UIView *ancestor = v.superview;
                    while (ancestor && ![NSStringFromClass([ancestor class]) isEqualToString:@"UITabBarButton"]) ancestor = ancestor.superview;
                    found = ancestor ?: v;
                    return;
                }
            }
            for (UIView *sub in v.subviews) weakWalk(sub, depth + 1);
        };
        walk = walkImpl; weakWalk = walkImpl;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows) { if (w.hidden) continue; walk(w, 0); if (found) break; }
#pragma clang diagnostic pop
        MABLog([NSString stringWithFormat:@"taptabbutton: %@ (%@)", found ? @"found, tapping" : @"not found", found ? NSStringFromClass([found class]) : @""]);
        if (found && [found isKindOfClass:[UIControl class]]) [(UIControl *)found sendActionsForControlEvents:UIControlEventTouchUpInside];
    });
}
#endif
// Esc Ends Typing in Windows (Settings > Status Bar > Keyboard, on by default; the owner, 27 Sep): Esc while typing in a windowed app puts the typing away,
// like clicking the desktop on a Mac. Caught where hardware keys enter the app (-[UIApplication handleKeyUIEvent:]): they reach most text views
// through the keyboard system, not through the text view's own pressesBegan: or sendEvent: (earlier versions hooked those and missed Notes, Messages, Reddit).
// When Esc ends the typing and when it stays the app's: EscRule.h (Mac-tested) -- the app's own Esc shortcut, a composition, web content, a terminal
// app, an app that reads the keys itself (terminals, virtual machines, remote desktops: M-9), full screen. The switch is
// published by SpringBoard as notify state "com.besiktasliseba.appbridge.escends" (1 on, 2 off, 0 not yet published = on).
#include "EscRule.h"
#include <ptrauth.h>
static UIResponder *MABTypingResponder(void) {
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            UIResponder *r = nil; @try { r = [w valueForKey:@"firstResponder"]; } @catch (id e) {}
            if (r.isFirstResponder && [r conformsToProtocol:@protocol(UITextInput)]) return r;
        }
    }
    return nil;
}
// The app reads the hardware keys itself at the text input or above it (up to its window): a -pressesBegan:withEvent: of the app's own code -- its
// executable or a framework in its bundle -- on the responder's class or on a view or view controller above it. UIKit's own classes, other system
// code and tweaks do not count. (EscRule.h: Esc is then the app's, as in terminals, virtual machines and remote desktops.)
static BOOL MABAppReadsKeys(UIResponder *r) {
    static NSString *appDir = nil;
    if (!appDir) appDir = [[[NSBundle mainBundle].bundlePath stringByResolvingSymlinksInPath] stringByAppendingString:@"/"];
    SEL s = @selector(pressesBegan:withEvent:);
    for (UIResponder *x = r; x && ![x isKindOfClass:[UIApplication class]]; x = x.nextResponder) {
        IMP imp = class_getMethodImplementation(object_getClass(x), s);
        Dl_info di;
        if (!imp || !dladdr(ptrauth_strip((const void *)imp, ptrauth_key_function_pointer), &di) || !di.dli_fname) continue;
        if ([[@(di.dli_fname) stringByResolvingSymlinksInPath] hasPrefix:appDir]) {
#if DEBUG
            MABLog([NSString stringWithFormat:@"esc: the app reads the keys itself (%@ -pressesBegan:withEvent:)", NSStringFromClass([x class])]);
#endif
            return YES;
        }
        if ([x isKindOfClass:[UIWindow class]]) break;
    }
    return NO;
}
static BOOL MABEscEndsTypingNow(void) {   // an Esc key-down just came in (no Cmd, Ctrl or Alt): put the typing away if EscRule.h says so
    static int token = 0; uint64_t state = 0;
    if (!token) notify_register_check("com.besiktasliseba.appbridge.escends", &token);
    if (token) notify_get_state(token, &state);
    MSBDEscState s = {0};
    s.switchOff = state == 2;
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    s.terminalApp = [@[@"dev.diffterm.app", @"ws.hbang.Terminal", @"com.officialscheduler.mterminal", @"com.googlecode.mobileterminal.Terminal"] containsObject:bundle];   // (kDMTerminalApps)
    if (s.switchOff || s.terminalApp) return NO;
    UIResponder *r = MABTypingResponder();
#if DEBUG
    if (MSTestFlag("/tmp/macstatusbar-debug")) MABLog([NSString stringWithFormat:@"esc: key down, typing responder %@", r ? NSStringFromClass([r class]) : @"none"]);
#endif
    s.typing = r != nil;
    if (!s.typing) return NO;
    s.composing = ((id<UITextInput>)r).markedTextRange != nil;
    s.webContent = [NSStringFromClass([r class]) hasPrefix:@"WK"];
    s.uikitText = [r isKindOfClass:[UITextField class]] || [r isKindOfClass:[UITextView class]];
    s.appReadsKeys = !s.uikitText && !s.composing && !s.webContent && MABAppReadsKeys(r);   // (asked only where it decides: an input of the app's own)
    for (UIResponder *x = r; x && !s.appEscCommand; x = x.nextResponder) {   // (the app's own Esc shortcut wins: cancelling a search, closing a sheet)
        if ([x isKindOfClass:[UIApplication class]]) break;   // (iPadOS 16 puts a system Esc command on UIApplication itself -- not the app's: it made every
                                                              //  app look as if it used Esc, and Esc stopped ending the typing, iPad 2 30 Sep)
        for (UIKeyCommand *c in x.keyCommands) if ([c.input isEqualToString:UIKeyInputEscape]) {
#if DEBUG
            MABLog([NSString stringWithFormat:@"esc: left to the app (%@ has an Esc shortcut)", NSStringFromClass([x class])]);
#endif
            s.appEscCommand = 1; break;
        }
    }
    UIView *v = [r isKindOfClass:[UIView class]] ? (UIView *)r : nil;
    UIWindowScene *scene = v.window.windowScene;
    if (scene) {
        CGSize sc = scene.coordinateSpace.bounds.size, screen = scene.screen.bounds.size;   // (a window: the scene is smaller than the screen either way round)
        s.inWindow = MIN(sc.width, sc.height) < MIN(screen.width, screen.height) - 1.0 || MAX(sc.width, sc.height) < MAX(screen.width, screen.height) - 1.0;
    }
    if (!MSBDEscEndsTyping(s)) return NO;
    [r resignFirstResponder];
#if DEBUG
    MABLog([NSString stringWithFormat:@"esc: typing in %@ put away", NSStringFromClass([r class])]);
#endif
    return YES;
}
// Esc closes Spotlight, as on a Mac (1.7.4 item 3b; before, Esc did nothing there). Spotlight's own process has the keys while it is up: an Esc
// there (no Cmd, Ctrl or Alt, no input method's composition going on) asks SpringBoard, which closes Spotlight if it is what is up -- not the Today
// View, the same app (SpotlightBridge.h DM_SPOT_ESC). The key goes on to Spotlight as before.
static void MABSpotlightEsc(void) {
    static int isSpotlight = -1;
    if (isSpotlight < 0) isSpotlight = [[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.Spotlight"];
    if (!isSpotlight) return;
    UIResponder *r = MABTypingResponder();
    if (r && ((id<UITextInput>)r).markedTextRange) return;   // (the composition's Esc: it cancels that)
    notify_post("com.besiktasliseba.macstatusbar.spotlight.esc");
}
// A menu of the bar is open and this app holds the keyboard (1.7.9, common/MenuKeys.h): SpringBoard left the keyboard focus here, so the app stays
// active, as on a Mac, and the menu gets the keys that would reach the app -- Esc closes it, the rest do nothing -- from here. Shortcuts that act
// before the app are not touched: iPadOS's own (SpringBoard's key commands) and ours in -sendEvent: (BrightnessKey's, TabMute's). The app says it
// is here (its pid as the state of MSBD_BRIDGE_KEYS_FMT, at start); SpringBoard keeps the focus lock for an app that does not.
#include "../common/MenuKeys.h"
static int MABMenuHasKeys(void) {   // (SpringBoard's lease: asked only for a key the menu would take)
    static int token = 0; uint64_t stamp = 0;
    if (!token && notify_register_check(MSBD_MENU_KEYS_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    if (token) notify_get_state(token, &stamp);
    return MSBDMenuKeysFresh(stamp, CFAbsoluteTimeGetCurrent() * 1000.0);
}
static void MABPublishMenuKeys(void) {   // (once, in a real app's process: SpringBoard leaves a menu's keys only with an app that reads them)
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    uint32_t hash = 2166136261u;
    for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[96]; snprintf(name, sizeof name, MSBD_BRIDGE_KEYS_FMT, hash);
    static int token = 0;   // (kept for the process's life: the state stays while it runs)
    if (!token && notify_register_check(name, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    notify_set_state(token, (uint64_t)getpid());
}
static MSBDMenuKeyHeld gMABMenuHeld;   // (main thread: the keys whose press the menu took)
static BOOL MABInSpringBoard(void) {
    static int sb = -1;
    if (sb < 0) sb = [[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"];
    return sb == 1;
}
// Custom Shortcuts in the app with the keyboard (1.8.6, the KeyPilot author's report: with an app in front SpringBoard got only the chords backboardd
// routes to its key commands; common/CustomShortcutsRule.h "In the app with the keyboard"). The rules SpringBoard published (statusbar/
// CustomShortcuts.h DMCSPublishStates) are read at start, when Settings changes them (kMSBDCSChanged) and when SpringBoard has published them again
// (kMSBDCSRulesState posted); a key-down that is one of them posts its run name and is kept from the app, with its repeats and its key-up
// (MSBDCSKeyAct). SpringBoard's word is asked only then: taken (the wanted state: the switch on, KeyPilot not installed, and SpringBoard's run gate
// open, a hardware keyboard attached, MSBDCSAppsWanted: with the wanted state 0 the key is the app's, never kept for a run SpringBoard refuses),
// Settings not recording a shortcut (the keys are the recording's), and the rules still the ones read (their generation and count).
#include "../common/CustomShortcutsRule.h"
static uint64_t gMABCSRules[kMSBDCSMaxRules];   // (main thread: the rules as published, MSBDCSPack)
static unsigned gMABCSCount;
static uint64_t gMABCSRulesState;               // (the rules' state they were read at: the count and the generation)
static MSBDCSKeyHeld gMABCSHeld;                // (main thread: the keys a shortcut took, and the app's)
static int gMABCSRuleTokens[kMSBDCSMaxRules], gMABCSRulesToken, gMABCSWantedToken, gMABCSRecToken;
static uint64_t MABCSState(int *token, const char *name) {
    if (!*token && notify_register_check(name, token) != NOTIFY_STATUS_OK) { *token = 0; return 0; }
    uint64_t st = 0;
    notify_get_state(*token, &st);
    return st;
}
static void MABCSRead(void) {
    uint64_t rs = MABCSState(&gMABCSRulesToken, kMSBDCSRulesState);
    unsigned n = MSBDCSRulesCount(rs);
    for (unsigned i = 0; i < kMSBDCSMaxRules; i++) {
        if (i >= n) { gMABCSRules[i] = 0; continue; }   // (no token for a rule that is not there: the switch off costs an app two states)
        char name[96]; snprintf(name, sizeof name, kMSBDCSRuleStateFmt, i);
        gMABCSRules[i] = MABCSState(&gMABCSRuleTokens[i], name);
    }
    gMABCSCount = n;
    gMABCSRulesState = rs;
}
static int MABCSConfirm(long usage, unsigned long long flags, int rule) {   // (a key-down the rules match: MSBDCSKeyAct's confirm)
    if (MABCSState(&gMABCSRecToken, kMSBDCSRecordingNote) != 0) return -1;
    if (MABCSState(&gMABCSWantedToken, kMSBDCSWantedState) != 1) return -1;
    if (MABCSState(&gMABCSRulesToken, kMSBDCSRulesState) != gMABCSRulesState) {   // (published again, its post not here yet)
        MABCSRead();
        rule = MSBDCSMatch(gMABCSRules, gMABCSCount, usage, flags);
    }
    return rule;
}
// The keyboard left this app (it resigned active, its scene deactivated, or no window of it is key any more: Stage Manager and Split View move
// the keyboard that way): a shortcut key whose key-up goes where the keyboard is now is not held here, so the same key typed back in this app is
// the app's (review 1.8.6, L: a lost key-up kept a plain 'h' from the app for 2.5 s). MSBDCSKeyForget.
static BOOL MABCSAppHasKeyWindow(void) {
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) if (w.isKeyWindow) return YES;
    }
    return NO;
}
static void MABCSKeyboardGone(void) { MSBDCSKeyForget(&gMABCSHeld); }
#include "../common/QuitPurge.h"
static CFTimeInterval gMABCmdQDownAt = -100.0;
static int gMABCmdQYoursToken = NOTIFY_TOKEN_INVALID;
static uint64_t MABQuitReadState(int *token, const char *name) {
    if (*token == NOTIFY_TOKEN_INVALID && notify_register_check(name, token) != NOTIFY_STATUS_OK) { *token = NOTIFY_TOKEN_INVALID; return 0; }
    uint64_t st = 0;
    notify_get_state(*token, &st);
    return st;
}
static BOOL MABAppKeepsCmdQ(void) {
    static int cached = -1;
    if (cached >= 0) return cached != 0;
    NSBundle *mb = [NSBundle mainBundle];
    NSString *bid = mb.bundleIdentifier ?: @"";
    NSArray *tags = [mb objectForInfoDictionaryKey:@"SBAppTags"];
    BOOL hiddenApp = [tags isKindOfClass:[NSArray class]] && [tags containsObject:@"hidden"];
    cached = (hiddenApp || MSBDQuitAppKeepsCmdQ(bid.UTF8String)) ? 1 : 0;
    return cached != 0;
}
static BOOL MABCmdQTakesKey(int code, BOOL isDown, long long m) {
    if (code != kMSBDQuitHIDQ) return NO;
    CFTimeInterval now = CACurrentMediaTime();
    if (!isDown) {
        if (now - gMABCmdQDownAt < 2.5) { gMABCmdQDownAt = -100.0; return YES; }
        return NO;
    }
    if (MABAppKeepsCmdQ()) return NO;
    bool isRec = MABCSState(&gMABCSRecToken, kMSBDCSRecordingNote) != 0;
    uint64_t qState = MABQuitReadState(&gMABCmdQYoursToken, kMSBDQuitYoursState);
    bool customOrOff = !MSBDQuitAppBridgeMayForwardCmdQ(qState);
    if (!MSBDQuitCmdQMatches(code, NULL, (unsigned long long)m, customOrOff, isRec)) return NO;
    gMABCmdQDownAt = now;
    if (MABMenuHasKeys()) notify_post(MSBD_MENU_ESC);
    notify_post(kMSBDQuitFromAppNote);
    return YES;
}
static void MABCSStart(void) {   // (once, in a real app's process with the key hook in)
    static int tokChanged = 0, tokRules = 0;
    notify_register_dispatch(kMSBDCSChanged, &tokChanged, dispatch_get_main_queue(), ^(int t) { MABCSRead(); });
    notify_register_dispatch(kMSBDCSRulesState, &tokRules, dispatch_get_main_queue(), ^(int t) { MABCSRead(); });
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter]; NSOperationQueue *mq = [NSOperationQueue mainQueue];
    [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:mq usingBlock:^(NSNotification *n) { MABCSKeyboardGone(); }];
    [nc addObserverForName:UISceneWillDeactivateNotification object:nil queue:mq usingBlock:^(NSNotification *n) { MABCSKeyboardGone(); }];
    [nc addObserverForName:UIWindowDidResignKeyNotification object:nil queue:mq usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ if (!MABCSAppHasKeyWindow()) MABCSKeyboardGone(); });   // (a window of this app taking key after it: still here)
    }];
    MABCSRead();
}
// Whether the key event is a shortcut's (run or kept from the app). First in the key hook: a shortcut wins over the menus' keys and the app's own.
static BOOL MABCSTakesKey(int code, BOOL isDown, long long m) {
    if (!gMABCSCount && !MSBDCSKeyBit(gMABCSHeld.held, code)) return NO;   // (no shortcuts: nothing asked, nothing kept)
    int rule = -1;
    int act = MSBDCSKeyAct(&gMABCSHeld, gMABCSRules, gMABCSCount, code, isDown, (unsigned long long)m, CACurrentMediaTime() * 1000.0, MABCSConfirm, &rule);
    if (act == MSBDCSKeyRun) {
        char name[96]; snprintf(name, sizeof name, kMSBDCSRunFmt, (unsigned)rule);
        notify_post(name);
#if DEBUG
        if (MSTestFlag("/tmp/macstatusbar-debug")) MABLog([NSString stringWithFormat:@"shortcuts: key 0x%x mods 0x%llx is rule %d: run, kept from the app", code, (unsigned long long)m, rule]);
#endif
    }
    return act != MSBDCSKeyPass;
}
// Hardware keys reach an app as UIPhysicalKeyboardEvent through -[UIApplication handleKeyUIEvent:] (not sendEvent:). Esc is HID 41 (GraveEscape's grave
// key reports 41 too). A handled Esc's key-down and key-up are not passed on.
static void (*oMABHandleKeyUIEvent)(id, SEL, id);
static BOOL gMABEscSwallowRelease = NO;
static void MABMenusChanged(void);   // (AppMenus.h: a shortcut or Return the app got may change what it offers now)
static void hMABHandleKeyUIEvent(id self, SEL _cmd, id ev) {
    static SEL kc, down, mods;   // (looked up once, not at every key)
    if (!kc) { down = NSSelectorFromString(@"_isKeyDown"); mods = NSSelectorFromString(@"_modifierFlags"); kc = NSSelectorFromString(@"_keyCode"); }
    if ([ev respondsToSelector:kc] && [ev respondsToSelector:down] && !MABInSpringBoard()) {   // (SpringBoard's own keys: its key handler, DMOverlayPressesBegan)
        int code = (int)((long long (*)(id, SEL))objc_msgSend)(ev, kc);
        BOOL isDown = ((BOOL (*)(id, SEL))objc_msgSend)(ev, down);
        long long m = [ev respondsToSelector:mods] ? ((long long (*)(id, SEL))objc_msgSend)(ev, mods) : 0;
        if (MABCSTakesKey(code, isDown, m)) return;   // (Custom Shortcuts first: a global shortcut wins, as on a Mac, a menu open or not)
#if DEBUG
        BOOL apps = MSBDMenuKeyIsApps(&gMABMenuHeld, code);   // (a key whose press the app got: for the log below)
#endif
        int act = MSBDMenuKeyAct(&gMABMenuHeld, code, isDown, m, MABMenuHasKeys);
        if (act == MSBDMenuKeyClose) notify_post(MSBD_MENU_ESC);
#if DEBUG
        if (act != MSBDMenuKeyPass && MSTestFlag("/tmp/macstatusbar-debug")) MABLog([NSString stringWithFormat:@"menukeys: key 0x%x %@ %@", code, isDown ? @"down" : @"up", act == MSBDMenuKeyClose ? @"closes the menu" : @"taken by the menu"]);
        else if (apps && MSTestFlag("/tmp/macstatusbar-debug") && MABMenuHasKeys()) MABLog([NSString stringWithFormat:@"menukeys: key 0x%x %@ left to the app (pressed before the menu opened)", code, isDown ? @"down again (a repeat)" : @"up"]);
#endif
        if (act != MSBDMenuKeyPass) return;
        if (MABCmdQTakesKey(code, isDown, m)) return;
        if (isDown && ((m & (UIKeyModifierCommand | UIKeyModifierControl)) || code == 0x28 || code == 0x58)) MABMenusChanged();   // (a new tab, a page loading)
    }
    if ([ev respondsToSelector:kc] && [ev respondsToSelector:down] && ((long long (*)(id, SEL))objc_msgSend)(ev, kc) == 41) {
        BOOL isDown = ((BOOL (*)(id, SEL))objc_msgSend)(ev, down);
        long long m = [ev respondsToSelector:mods] ? ((long long (*)(id, SEL))objc_msgSend)(ev, mods) : 0;
        if (!isDown && gMABEscSwallowRelease) { gMABEscSwallowRelease = NO; return; }
        if (isDown && !(m & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate))) MABSpotlightEsc();
        if (isDown && !(m & (UIKeyModifierCommand | UIKeyModifierControl | UIKeyModifierAlternate)) && MABEscEndsTypingNow()) { gMABEscSwallowRelease = YES; return; }
    }
    oMABHandleKeyUIEvent(self, _cmd, ev);
}
static void MABInstallEscEndsTyping(void) {
    SEL s = NSSelectorFromString(@"handleKeyUIEvent:");
    if (class_getInstanceMethod([UIApplication class], s)) MSHookMessageEx([UIApplication class], s, (IMP)hMABHandleKeyUIEvent, (IMP *)&oMABHandleKeyUIEvent);
}

%hook UIApplication
- (void)sendEvent:(UIEvent *)event {
    %orig;
    if (event.type != UIEventTypeTouches) return;
    if (!gTouchStarts) gTouchStarts = [NSMutableDictionary dictionary];
    for (UITouch *t in event.allTouches) {
        NSValue *key = [NSValue valueWithNonretainedObject:t];
#if DEBUG
        if (MSTestFlag("/tmp/macstatusbar-debug")) {
            CGPoint p = [t locationInView:nil];
            MABLog([NSString stringWithFormat:@"touch: phase %ld type %ld at %@ view %@ window %@", (long)t.phase, (long)t.type, NSStringFromCGPoint(p), NSStringFromClass([t.view class]), NSStringFromClass([t.window class])]);
        }
#endif
        if (t.phase == UITouchPhaseBegan) {
            if (t.type == UITouchTypeIndirectPointer) MABTouched();   // a click
            else { CGPoint p = [t locationInView:nil]; gTouchStarts[key] = @[@(p.x), @(p.y), @(CACurrentMediaTime())]; }
        } else if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) {
            NSArray *start = gTouchStarts[key];
            if (start && t.phase == UITouchPhaseEnded) {
                CGPoint p = [t locationInView:nil];
                if (MSBDTapLike(hypot(p.x - [start[0] doubleValue], p.y - [start[1] doubleValue]), CACurrentMediaTime() - [start[2] doubleValue])) MABTouched();   // a tap
            }
            [gTouchStarts removeObjectForKey:key];
        }
    }
}
%end

// Settings > App Store > Updates Tab in App Store (General on 17/18; Status Bar > Apple Apps until 1.9.0.1) (on unless switched off: 1.3.3, audit M-1). The App Store cannot read our preferences
// (sandbox), so SpringBoard reads the switch (com.besiktasliseba.macstatusbar appStoreUpdatesTab) and publishes it as notify state
// "com.besiktasliseba.appbridge.storeupdates" (1 on, 2 off; 0, not published yet, counts as on, as before the switch existed). The App Store decides
// when it starts: off, nothing below is installed and Arcade is Apple's own tab.
#define MAB_STORE_STATE "com.besiktasliseba.appbridge.storeupdates"
static BOOL MABStoreUpdatesTabOn(void) {
    int token = 0; uint64_t state = 0;
    if (notify_register_check(MAB_STORE_STATE, &token) != NOTIFY_STATUS_OK) return YES;
    notify_get_state(token, &state);
    notify_cancel(token);
    return state != 2;
}
static void MABPublishStoreUpdatesTab(void) {   // (SpringBoard only)
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");
    CFPreferencesAppSynchronize(domain);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("appStoreUpdatesTab"), domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || CFGetTypeID(v) != CFBooleanGetTypeID() || CFBooleanGetValue(v);
    if (v) CFRelease(v);
    static int token = 0;
    if (!token && notify_register_check(MAB_STORE_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    if (token) notify_set_state(token, on ? 1 : 2);
}

// The Arcade tab, relabelled Updates — the same idea as Lynx's own "useArcadeUpdates" feature (Arcade is the tab App Store itself makes least use
// of, so it is repointed at Updates instead of adding a sixth tab), done here so it also works in windowed App Store, where Lynx's own replacement
// button does nothing at all (confirmed: Lynx's relabelled tab opens Updates only when App Store is full screen). Selecting it activates the same
// account/profile button "Check for Updates…" does (MABStoreUpdates above, found by class name since it has no accessibility label of
// its own), so both paths behave identically and share the one place that knows how to reach Updates. Scoped to the App Store's own process only:
// this group is not %init'd at all unless the running bundle is com.apple.AppStore (decided once, in %ctor).
%group MABAppStoreTabs
// UITabBarController's own -tabBar:didSelectItem: (the classic, public interception point) never fires for App Store's tab bar — confirmed on
// device: logging its every call, unconditionally, produced nothing at all when the renamed tab was tapped. App Store's tab view is SwiftUI's own
// TabView, which happens to render a real, ordinary UITabBar/UITabBarButton underneath (confirmed by a class dump) but wires selection up to its
// own content switching directly, bypassing the UITabBarControllerDelegate protocol method entirely. The one thing that can't be routed around is
// the button's own touch dispatch: whatever private target/action UITabBar attached to it when it was built, that dispatch still has to go through
// UIControl's own -sendAction:to:forEvent:, so that is where this is intercepted instead — recognizing the button not by target or action (both
// private and unstable across iOS versions) but by the same label text this feature itself set.
static BOOL MABViewIsRenamedUpdatesTab(UIView *v, int depth) {
    if (!v || depth > 12) return NO;
    if ([NSStringFromClass([v class]) isEqualToString:@"UITabBarButtonLabel"]) {
        NSString *text = [v respondsToSelector:@selector(text)] ? ((NSString *(*)(id, SEL))objc_msgSend)(v, @selector(text)) : nil;
        if ([text isEqualToString:@"Updates"]) return YES;
    }
    for (UIView *sub in v.subviews) if (MABViewIsRenamedUpdatesTab(sub, depth + 1)) return YES;
    return NO;
}

%hook UIControl
- (void)sendAction:(SEL)action to:(id)target forEvent:(UIEvent *)event {
    if ([NSStringFromClass([self class]) isEqualToString:@"UITabBarButton"] && MABViewIsRenamedUpdatesTab((UIView *)self, 0)) {
        id btn = MABFindClassAnywhere(@"AccountButton");
#if DEBUG
        MABLog([NSString stringWithFormat:@"tab button sendAction swallowed -> %@", btn ? NSStringFromClass([btn class]) : @"not found"]);
#endif
        if (btn) MABActivateControl(btn);
        return;   // swallowed: Arcade's own action (whatever it is) never runs, so its content never loads underneath
    }
    %orig;
}
%end
%hook UITabBar
- (void)setItems:(NSArray<UITabBarItem *> *)items animated:(BOOL)animated {
    for (UITabBarItem *it in items) {
        if ([it.title isEqualToString:@"Arcade"]) {
            it.title = @"Updates";
            UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:23 weight:UIImageSymbolWeightRegular];
            it.image = [UIImage systemImageNamed:@"arrow.down.circle" withConfiguration:cfg];
            it.selectedImage = [UIImage systemImageNamed:@"arrow.down.circle.fill" withConfiguration:cfg];
            break;
        }
    }
    %orig;
}
%end
%end

#if DEBUG
#import <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>
// Debug log in the app's own temporary folder (an app cannot log where SpringBoard can read; read it over ssh from the app container tmp folder).
static void MABLog(NSString *line) {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"mab.log"];
    NSString *full = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], line];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!h) { [full writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:nil]; return; }
    [h seekToEndOfFile]; [h writeData:[full dataUsingEncoding:NSUTF8StringEncoding]]; [h closeFile];
}
static BOOL MABHardwareAttached(void) {
    static BOOL (*fn)(void); if (!fn) fn = dlsym(RTLD_DEFAULT, "GSEventIsHardwareKeyboardAttached");
    return fn ? fn() : NO;
}
static void MABListMethods(NSString *className, NSString *keyword) {
    Class c = NSClassFromString(className);
    for (int meta = 0; meta < 2; meta++) {
        unsigned n = 0; Method *l = class_copyMethodList(meta ? object_getClass(c) : c, &n);
        for (unsigned i = 0; i < n; i++) { NSString *name = NSStringFromSelector(method_getName(l[i])); if ([[name lowercaseString] containsString:keyword]) MABLog([NSString stringWithFormat:@"method %@ %@[%@ %@] %s", className, meta ? @"+" : @"-", className, name, method_getTypeEncoding(l[i])]); }
        free(l);
    }
}
static BOOL gForceSoftware = NO;   // hwkb: the app behaves as if no hardware keyboard were attached (UIKit's own answers are overridden below)
static void MABSetHardware(BOOL attached) {
    gForceSoftware = !attached;
    id impl = nil; Class ki = NSClassFromString(@"UIKeyboardImpl");
    if ([ki respondsToSelector:NSSelectorFromString(@"activeInstance")]) impl = ((id (*)(id, SEL))objc_msgSend)((id)ki, NSSelectorFromString(@"activeInstance"));
    SEL changed = NSSelectorFromString(@"hardwareKeyboardAvailabilityChanged");
    if ([impl respondsToSelector:changed]) ((void (*)(id, SEL))objc_msgSend)(impl, changed);
    SEL appChanged = NSSelectorFromString(@"_hardwareKeyboardAvailabilityChanged:");
    if ([[UIApplication sharedApplication] respondsToSelector:appChanged]) ((void (*)(id, SEL, id))objc_msgSend)([UIApplication sharedApplication], appChanged, nil);
    MABLog([NSString stringWithFormat:@"hwkb: forced software keyboard %d (impl %@)", gForceSoftware, impl ? @"yes" : @"no"]);
}
// (plain method swizzling, not Logos hooks: Logos would emit its declarations for these also in release builds, where this block is left out)
static BOOL (*gOrigInHardwareMode)(id, SEL), (*gOrigShouldMinimize)(id, SEL), (*gOrigImplAttached)(id, SEL);
static BOOL MABNewInHardwareMode(id self, SEL _cmd) { return gForceSoftware ? NO : gOrigInHardwareMode(self, _cmd); }
static BOOL MABNewShouldMinimize(id self, SEL _cmd) { return gForceSoftware ? NO : gOrigShouldMinimize(self, _cmd); }
static BOOL MABNewImplAttached(id self, SEL _cmd) { return gForceSoftware ? NO : gOrigImplAttached(self, _cmd); }
static void MABInstallDebugHooks(void) {
    Class ui = NSClassFromString(@"UIKeyboard"), impl = NSClassFromString(@"UIKeyboardImpl");
    Method m = class_getClassMethod(ui, NSSelectorFromString(@"isInHardwareKeyboardMode"));
    if (m) { gOrigInHardwareMode = (BOOL (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)MABNewInHardwareMode); }
    m = class_getClassMethod(ui, NSSelectorFromString(@"shouldMinimizeForHardwareKeyboard"));
    if (m) { gOrigShouldMinimize = (BOOL (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)MABNewShouldMinimize); }
    m = class_getInstanceMethod(impl, NSSelectorFromString(@"hardwareKeyboardAttached"));
    if (m) { gOrigImplAttached = (BOOL (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)MABNewImplAttached); }
}
// Debug builds only: "com.besiktasliseba.appbridge.focus.<hash>" focuses the largest visible text field or text view of the app, so a test can bring the keyboard up
// without a touch.
static void MABFocus(void) {
    UIView *best = nil; CGFloat bestArea = 0;
    #pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray<UIWindow *> *windows = [UIApplication sharedApplication].windows;
#pragma clang diagnostic pop
    for (UIWindow *w in windows) {
        if (w.hidden) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
            BOOL editable = ([v isKindOfClass:[UITextView class]] && ((UITextView *)v).isEditable) || [v isKindOfClass:[UITextField class]] || ([v conformsToProtocol:@protocol(UIKeyInput)] && [v canBecomeFirstResponder] && ![v isKindOfClass:NSClassFromString(@"WKContentView")]);
            if (!editable || v.hidden || v.alpha < 0.05 || !v.window) continue;
            CGFloat area = v.bounds.size.width * v.bounds.size.height;
            if (area > bestArea) { best = v; bestArea = area; }
        }
    }
    if (!best) {   // Safari: the address field only exists after its button is tapped
        for (UIWindow *w in windows) {
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                if ([v isKindOfClass:[UIControl class]] && [NSStringFromClass([v class]) containsString:@"URLButton"] && v.window && !v.hidden) { [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside]; MABLog(@"focus: address button pressed"); return; }
            }
        }
    }
    // A field that is first responder already (an earlier focus whose keyboard was put away since) does not bring the keyboard up again: give it up first.
    BOOL was = best.isFirstResponder;
    if (was) { [best resignFirstResponder]; [[UIApplication sharedApplication] sendAction:@selector(resignFirstResponder) to:nil from:nil forEvent:nil]; }
    if ([best isKindOfClass:[UITextView class]]) { UITextView *tv = (UITextView *)best; MABLog([NSString stringWithFormat:@"focus: candidate %@ frame %@ editable %d selectable %d interaction %d scene state %ld", NSStringFromClass([tv class]), NSStringFromCGRect([tv convertRect:tv.bounds toView:nil]), tv.isEditable, tv.isSelectable, tv.userInteractionEnabled, (long)tv.window.windowScene.activationState]); }
    if ([best isKindOfClass:[UITextView class]] && ![(UITextView *)best isEditable]) {   // (Notes shows a note read-only until it is tapped): a new note is what a person would start
        ((UITextView *)best).editable = YES;
        MABLog([NSString stringWithFormat:@"focus: made it editable, now %d", ((UITextView *)best).isEditable]);
        if (![(UITextView *)best isEditable]) {
            for (UIWindow *w in windows) {
                NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
                while (stack.count) {
                    UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
                    NSString *label = v.accessibilityLabel;
                    if (label.length && v.window && !v.hidden && ([label isEqualToString:@"New Note"] || [label isEqualToString:@"Compose"] || [label isEqualToString:@"New note"])) {
                        BOOL r = [v accessibilityActivate]; MABLog([NSString stringWithFormat:@"focus: activated %@ (%@) %d", label, NSStringFromClass([v class]), r]); return;
                    }
                }
            }
        }
    }
    __block BOOL ok = NO;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((was ? 0.5 : 0.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ ok = [best becomeFirstResponder]; if (![best isFirstResponder]) return; [best reloadInputViews]; });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((was ? 2.0 : 1.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        Class ki = NSClassFromString(@"UIKeyboardImpl");
        id impl = [ki respondsToSelector:NSSelectorFromString(@"activeInstance")] ? ((id (*)(id, SEL))objc_msgSend)((id)ki, NSSelectorFromString(@"activeInstance")) : nil;
        MABLog([NSString stringWithFormat:@"focus: (was first responder %d) %@ becomeFirstResponder %d, isFirstResponder %d, window key %d, state %ld, keyboard impl %@, hardware mode %d", was, best ? NSStringFromClass([best class]) : @"nothing to focus", ok, best.isFirstResponder, best.window.isKeyWindow, (long)[UIApplication sharedApplication].applicationState, impl ? @"yes" : @"no", MABHardwareAttached()]);
    });
}

// Debug: how an app sees its window (traits, screen, split views), and a stand-in for tapping the k-th row/cell of its biggest list.
static void MABDescribeVC(UIViewController *vc, int depth, NSMutableString *out) {
    if (!vc || depth > 8) return;
    NSString *pad = [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0];
    [out appendFormat:@"\n%@%@ view %@ hSize %ld", pad, NSStringFromClass([vc class]), vc.isViewLoaded ? NSStringFromCGRect([vc.view convertRect:vc.view.bounds toView:nil]) : @"(not loaded)", (long)vc.traitCollection.horizontalSizeClass];
    if ([vc isKindOfClass:[UISplitViewController class]]) {
        UISplitViewController *sp = (UISplitViewController *)vc;
        [out appendFormat:@" [split collapsed %d displayMode %ld preferredMode %ld columns %lu]", sp.isCollapsed, (long)sp.displayMode, (long)sp.preferredDisplayMode, (unsigned long)sp.viewControllers.count];
    }
    if ([vc isKindOfClass:[UINavigationController class]]) [out appendFormat:@" [nav depth %lu]", (unsigned long)((UINavigationController *)vc).viewControllers.count];
    for (UIViewController *c in vc.childViewControllers) MABDescribeVC(c, depth + 1, out);
    if (vc.presentedViewController) { [out appendString:@"\n(presented)"]; MABDescribeVC(vc.presentedViewController, depth + 1, out); }
}
static void MABTraits(void) {
    NSMutableString *out = [NSMutableString stringWithFormat:@"traits: screen %@ scale %.1f idiom %ld", NSStringFromCGRect([UIScreen mainScreen].bounds), [UIScreen mainScreen].scale, (long)[UIDevice currentDevice].userInterfaceIdiom];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        [out appendFormat:@"\nwindow %@ frame %@ hidden %d key %d hSize %ld vSize %ld scene %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), w.hidden, w.isKeyWindow, (long)w.traitCollection.horizontalSizeClass, (long)w.traitCollection.verticalSizeClass, w.windowScene ? NSStringFromCGRect(w.windowScene.coordinateSpace.bounds) : @"none"];
        if (!w.hidden && w.rootViewController) MABDescribeVC(w.rootViewController, 1, out);
    }
#pragma clang diagnostic pop
    MABLog(out);
}
// Live call-tracing for the Settings/MilkyWay collapse investigation: samples MABTraits() repeatedly across a window (meant to bracket a
// resize triggered from the SpringBoard side while this runs), so a real resize's effect on EVERY view controller's own traitCollection
// (not just the window's) can be read directly over time, instead of needing to catch a callback on whatever exact subclass happens to
// override it (the lesson from tonight's Ethernet-fix investigation: a swizzle on a base class silently never fires if the real subclass
// overrides the same method itself — polling the actual state sidesteps that entirely, at the cost of only catching changes at whatever
// cadence this samples, not the exact instant).
static void MABTraitWatch(NSInteger seconds) {
    MABLog([NSString stringWithFormat:@"traitwatch: starting, %ld s at 0.4 s intervals", (long)seconds]);
    for (NSInteger i = 0; i <= seconds * 2; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            MABLog([NSString stringWithFormat:@"traitwatch: t=%.1fs", i * 0.4]);
            MABTraits();
        });
    }
}
// Best-effort trace of the two standard UIKit callbacks a real size-class crossing would normally deliver, on the base UIViewController
// class. Caveat, confirmed real tonight (the Ethernet-fix investigation): if Settings' own view controllers override these themselves —
// very likely for a UISplitViewController-based app — this swizzle on the BASE class never fires for THOSE instances, only for whatever
// leaf view controller in the hierarchy happens to not override it. Still informative either way: firing anywhere confirms the callback
// mechanism is alive at all; never firing anywhere is itself a real, if broader, signal. MABTraitWatch above is the more conclusive check.
static void (*gOrigTraitChange)(id, SEL, id);
static void MABNewTraitChange(id self, SEL _cmd, id previous) {
    MABLog([NSString stringWithFormat:@"trace: traitCollectionDidChange: on %@ (was %@ now %@)", NSStringFromClass([self class]), previous, [self respondsToSelector:@selector(traitCollection)] ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(traitCollection)) : @"?"]);
    gOrigTraitChange(self, _cmd, previous);
}
static void (*gOrigTransitionSize)(id, SEL, CGSize, id);
static void MABNewTransitionSize(id self, SEL _cmd, CGSize size, id coordinator) {
    MABLog([NSString stringWithFormat:@"trace: viewWillTransitionToSize: on %@ -> %@", NSStringFromClass([self class]), NSStringFromCGSize(size)]);
    gOrigTransitionSize(self, _cmd, size, coordinator);
}
static void MABInstallTraitTrace(void) {
    Method m = class_getInstanceMethod([UIViewController class], @selector(traitCollectionDidChange:));
    if (m) { gOrigTraitChange = (void (*)(id, SEL, id))method_getImplementation(m); method_setImplementation(m, (IMP)MABNewTraitChange); }
    m = class_getInstanceMethod([UIViewController class], @selector(viewWillTransitionToSize:withTransitionCoordinator:));
    if (m) { gOrigTransitionSize = (void (*)(id, SEL, CGSize, id))method_getImplementation(m); method_setImplementation(m, (IMP)MABNewTransitionSize); }
    MABLog(@"trace: trait/transition trace installed on base UIViewController");
}
static UIView *MABBiggestList(void) {
    UIView *best = nil; CGFloat bestArea = 0;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
            if (!([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UICollectionView class]]) || v.hidden || !v.window) continue;
            CGRect r = [v convertRect:v.bounds toView:nil]; CGFloat a = r.size.width * r.size.height;
            if (a > bestArea) { best = v; bestArea = a; }
        }
    }
#pragma clang diagnostic pop
    return best;
}
static void MABTapAt(NSInteger fixed) {
    UIView *list = MABBiggestList();
    if (!list) { MABLog(@"tap: no list found"); return; }
    NSIndexPath *ip = nil; id delegate = nil; BOOL done = NO;
    if ([list isKindOfClass:[UITableView class]]) {
        UITableView *t = (UITableView *)list; NSArray *vis = t.indexPathsForVisibleRows; static NSUInteger tapCount; ip = vis.count ? vis[(fixed >= 0 ? (NSUInteger)fixed : tapCount++) % vis.count] : nil; delegate = t.delegate;
        if (ip) { [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone]; if ([delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) { [delegate tableView:t didSelectRowAtIndexPath:ip]; done = YES; } }
    } else {
        UICollectionView *c = (UICollectionView *)list; NSArray *vis = [c.indexPathsForVisibleItems sortedArrayUsingSelector:@selector(compare:)]; static NSUInteger tapCountC; ip = vis.count ? vis[(fixed >= 0 ? (NSUInteger)fixed : tapCountC++) % vis.count] : nil; delegate = c.delegate;
        if (ip) { [c selectItemAtIndexPath:ip animated:NO scrollPosition:UICollectionViewScrollPositionNone]; if ([delegate respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) { [delegate collectionView:c didSelectItemAtIndexPath:ip]; done = YES; } }
    }
    UIView *cell = nil; if (ip) cell = [list isKindOfClass:[UITableView class]] ? [(UITableView *)list cellForRowAtIndexPath:ip] : [(UICollectionView *)list cellForItemAtIndexPath:ip];
    MABLog([NSString stringWithFormat:@"tap: %@ %@ item %@ cell %@ delegate %@ selected via delegate %d", NSStringFromClass([list class]), NSStringFromCGRect([list convertRect:list.bounds toView:nil]), ip, cell ? NSStringFromClass([cell class]) : @"none", delegate ? NSStringFromClass([delegate class]) : @"none", done]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MABTraits(); });
}
static void MABTap(void) { MABTapAt(-1); }
static UINavigationController *MABTopNav(UIViewController *vc) {
    UINavigationController *found = nil;
    if ([vc isKindOfClass:[UINavigationController class]] && ((UINavigationController *)vc).viewControllers.count > 1) found = (UINavigationController *)vc;
    for (UIViewController *c in vc.childViewControllers) { UINavigationController *n = MABTopNav(c); if (n) found = n; }
    return found;
}
static void MABBack(void) {
    UINavigationController *nav = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (!w.hidden && w.rootViewController) { UINavigationController *n = MABTopNav(w.rootViewController); if (n) nav = n; }
#pragma clang diagnostic pop
    if (nav) [nav popViewControllerAnimated:NO];
    MABLog([NSString stringWithFormat:@"back: %@", nav ? [NSString stringWithFormat:@"popped, depth now %lu", (unsigned long)nav.viewControllers.count] : @"nothing to go back to"]);
}

// Debug: trace what an app does to show a new screen (push, present, show, showDetail), with a short call stack from the app's own code.
static void MABTraceCall(NSString *what, id target, id arg) {
    NSMutableString *stack = [NSMutableString string]; int n = 0;
    for (NSString *line in [NSThread callStackSymbols]) {
        if (n++ < 2) continue;
        if ([line containsString:@"Sofascore"] || [line containsString:@"Reminders"]) { [stack appendFormat:@"\n      %@", [line substringFromIndex:MIN((NSUInteger)4, line.length)]]; if (stack.length > 900) break; }
    }
    MABLog([NSString stringWithFormat:@"trace: %@ on %@ arg %@%@", what, NSStringFromClass([target class]), NSStringFromClass([arg class]), stack]);
}
#define MAB_TRACE1(cls, sel, retT) do { Method m = class_getInstanceMethod([cls class], @selector(sel)); if (m) { __block IMP orig = method_getImplementation(m); \
    method_setImplementation(m, imp_implementationWithBlock(^retT(id self, id a, BOOL b) { MABTraceCall(@#sel, self, a); return ((retT (*)(id, SEL, id, BOOL))orig)(self, @selector(sel), a, b); })); } } while (0)
static void MABInstallTrace(void) {
    { Method m = class_getInstanceMethod([UINavigationController class], @selector(pushViewController:animated:)); __block IMP orig = m ? method_getImplementation(m) : NULL;
      if (m) method_setImplementation(m, imp_implementationWithBlock(^void(id self, id vc, BOOL a) { MABTraceCall(@"push", self, vc); ((void (*)(id, SEL, id, BOOL))orig)(self, @selector(pushViewController:animated:), vc, a); })); }
    { Method m = class_getInstanceMethod([UIViewController class], @selector(showDetailViewController:sender:)); __block IMP orig = m ? method_getImplementation(m) : NULL;
      if (m) method_setImplementation(m, imp_implementationWithBlock(^void(id self, id vc, id sender) { MABTraceCall(@"showDetail", self, vc); ((void (*)(id, SEL, id, id))orig)(self, @selector(showDetailViewController:sender:), vc, sender); })); }
    { Method m = class_getInstanceMethod([UIViewController class], @selector(showViewController:sender:)); __block IMP orig = m ? method_getImplementation(m) : NULL;
      if (m) method_setImplementation(m, imp_implementationWithBlock(^void(id self, id vc, id sender) { MABTraceCall(@"show", self, vc); ((void (*)(id, SEL, id, id))orig)(self, @selector(showViewController:sender:), vc, sender); })); }
    { Method m = class_getInstanceMethod([UIViewController class], @selector(presentViewController:animated:completion:)); __block IMP orig = m ? method_getImplementation(m) : NULL;
      if (m) method_setImplementation(m, imp_implementationWithBlock(^void(id self, id vc, BOOL a, id c) { MABTraceCall(@"present", self, vc); ((void (*)(id, SEL, id, BOOL, id))orig)(self, @selector(presentViewController:animated:completion:), vc, a, c); })); }
    { Method m = class_getInstanceMethod([UIApplication class], @selector(openURL:options:completionHandler:)); __block IMP orig = m ? method_getImplementation(m) : NULL;
      if (m) method_setImplementation(m, imp_implementationWithBlock(^void(id self, id url, id o, id c) { MABTraceCall(@"openURL", self, url); ((void (*)(id, SEL, id, id, id))orig)(self, @selector(openURL:options:completionHandler:), url, o, c); })); }
    MABLog(@"trace: installed");
}

// Debug: lists inside the cells of the biggest list (Sofascore's sections are wrapper cells that hold their own lists / stacks): describe them, or select an item of one.
static NSArray<UIView *> *MABAllLists(void) {
    NSMutableArray *found = [NSMutableArray array];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
            if (([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UICollectionView class]]) && !v.hidden && v.window) [found addObject:v];
        }
    }
#pragma clang diagnostic pop
    [found sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return [@([a convertRect:a.bounds toView:nil].origin.y) compare:@([b convertRect:b.bounds toView:nil].origin.y)]; }];
    return found;
}
static void MABDescribeLists(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"lists:"];
    NSUInteger i = 0;
    for (UIView *l in MABAllLists()) {
        NSInteger rows = [l isKindOfClass:[UITableView class]] ? [(UITableView *)l numberOfRowsInSection:0] : [(UICollectionView *)l numberOfItemsInSection:0];
        [out appendFormat:@"\n  #%lu %@ %@ items(sec0) %ld delegate %@ dataSource %@", (unsigned long)i++, NSStringFromClass([l class]), NSStringFromCGRect([l convertRect:l.bounds toView:nil]), (long)rows,
            [l isKindOfClass:[UITableView class]] ? NSStringFromClass([[(UITableView *)l delegate] class]) : NSStringFromClass([[(UICollectionView *)l delegate] class]),
            [l isKindOfClass:[UITableView class]] ? NSStringFromClass([[(UITableView *)l dataSource] class]) : NSStringFromClass([[(UICollectionView *)l dataSource] class])];
    }
    MABLog(out);
}
static void MABScrollBy(CGFloat dy) {
    UIView *list = MABBiggestList();
    if (!list) { MABLog(@"scroll: no list found"); return; }
    UIScrollView *sv = (UIScrollView *)list;
    CGPoint p = sv.contentOffset; p.y = MAX(0, MIN(sv.contentSize.height - sv.bounds.size.height, p.y + dy));
    [sv setContentOffset:p animated:NO];
    MABLog([NSString stringWithFormat:@"scroll: %@ to %@", NSStringFromClass([list class]), NSStringFromCGPoint(p)]);
}
static void MABSelectInListSection(NSInteger listIndex, NSInteger item, NSInteger section);
static void MABSelectInList(NSInteger listIndex, NSInteger item) { MABSelectInListSection(listIndex, item, 1); }
static void MABSelectInListSection(NSInteger listIndex, NSInteger item, NSInteger section) {
    NSArray *lists = MABAllLists();
    if (listIndex >= (NSInteger)lists.count) { MABLog(@"tapin: no such list"); return; }
    UIView *l = lists[listIndex]; NSIndexPath *ip = [NSIndexPath indexPathForItem:item inSection:section]; BOOL done = NO; id delegate = nil;
    if ([l isKindOfClass:[UITableView class]]) { UITableView *t = (UITableView *)l; delegate = t.delegate; if ([delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) { [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone]; [delegate tableView:t didSelectRowAtIndexPath:ip]; done = YES; } }
    else { UICollectionView *c = (UICollectionView *)l; delegate = c.delegate; if ([delegate respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) { [c selectItemAtIndexPath:ip animated:NO scrollPosition:UICollectionViewScrollPositionNone]; [delegate collectionView:c didSelectItemAtIndexPath:ip]; done = YES; } }
    MABLog([NSString stringWithFormat:@"tapin: list #%ld %@ item %ld delegate %@ selected %d", (long)listIndex, NSStringFromClass([l class]), (long)item, delegate ? NSStringFromClass([delegate class]) : @"none", done]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MABTraits(); });
}
// Debug: "com.besiktasliseba.appbridge.viewtree.<hash>" logs every window of the app (scene, frame, root/presented controllers) and its view tree (depth 5, deeper
// only for views whose class names look like popups/sheets/presentations), to find views laid out for a stale size (M1 pipeline, Sileo queue).
static void MABViewTreeLine(UIView *v, int depth, NSMutableString *out) {
    NSString *cls = NSStringFromClass([v class]);
    BOOL keyword = [cls rangeOfString:@"Popup|Presentation|Dimming|Transition|Sheet|Queue|Download|Drop|Shadow|Container" options:NSRegularExpressionSearch].location != NSNotFound;
    if (depth > 5 && !keyword) return;
    if (depth > 14) return;
    CGRect f = [v convertRect:v.bounds toView:nil];
    [out appendFormat:@"%*s%@ %p win{%.0f,%.0f %.0fx%.0f}%@%@\n", depth * 2, "", cls, v, f.origin.x, f.origin.y, f.size.width, f.size.height, v.hidden ? @" HIDDEN" : @"", v.alpha < 0.99 ? [NSString stringWithFormat:@" a%.2f", v.alpha] : @""];
    for (UIView *sv in v.subviews) MABViewTreeLine(sv, depth + 1, out);
}
static void MABViewTree(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"viewtree:\n"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        UIWindowScene *sc = w.windowScene;
        [out appendFormat:@"WINDOW %@ %p frame %@ key %d hidden %d level %.0f scene %p (%@) sceneBounds %@ root %@\n", NSStringFromClass([w class]), w, NSStringFromCGRect(w.frame), w.isKeyWindow, w.hidden, w.windowLevel, sc, sc ? @(sc.activationState) : @"-", sc ? NSStringFromCGRect(sc.coordinateSpace.bounds) : @"-", w.rootViewController ? NSStringFromClass([w.rootViewController class]) : @"-"];
        for (UIViewController *vc = w.rootViewController.presentedViewController; vc; vc = vc.presentedViewController)
            [out appendFormat:@"  presented %@ style %ld view %@ inWindow %d\n", NSStringFromClass([vc class]), (long)vc.modalPresentationStyle, NSStringFromCGRect([vc.view convertRect:vc.view.bounds toView:nil]), vc.view.window != nil];
        if (!w.hidden) MABViewTreeLine(w, 1, out);
    }
#pragma clang diagnostic pop
    MABLog(out);
}
// Debug: "com.besiktasliseba.appbridge.scrollgeo.<hash>" (1.7.7, a scroll indicator away from a window's edge): every window (frame, safe area, its
// scene's size), and each big scroll view in it -- frame, safe area, insets, the indicator's own insets and frame -- with the controllers above it.
static void MABScrollGeoView(UIView *v, int depth, NSMutableString *out) {
    if (depth > 40 || v.hidden) return;
    if ([v isKindOfClass:[UIScrollView class]] && v.bounds.size.width >= 150 && v.bounds.size.height >= 150) {
        UIScrollView *s = (UIScrollView *)v;
        CGRect f = [s convertRect:s.bounds toView:nil];
        UIView *ind = nil; @try { ind = [s valueForKey:@"_verticalScrollIndicator"]; } @catch (id e) {}
        [out appendFormat:@"  SCROLL %@ %p win{%.1f,%.1f %.1fx%.1f} size{%.0fx%.0f} safe %@ inset %@ adjusted %@ indicatorInsets %@ auto %d behavior %ld margins %@ fromSafe %d\n", NSStringFromClass([s class]), s,
            f.origin.x, f.origin.y, f.size.width, f.size.height, s.contentSize.width, s.contentSize.height, NSStringFromUIEdgeInsets(s.safeAreaInsets), NSStringFromUIEdgeInsets(s.contentInset),
            NSStringFromUIEdgeInsets(s.adjustedContentInset), NSStringFromUIEdgeInsets(s.verticalScrollIndicatorInsets), s.automaticallyAdjustsScrollIndicatorInsets, (long)s.contentInsetAdjustmentBehavior,
            NSStringFromUIEdgeInsets(s.layoutMargins), s.insetsLayoutMarginsFromSafeArea];
        if ([ind isKindOfClass:[UIView class]]) [out appendFormat:@"    indicator %@ in scroll %@ win %@ hidden %d alpha %.2f\n", NSStringFromClass([ind class]), NSStringFromCGRect(ind.frame), NSStringFromCGRect([ind convertRect:ind.bounds toView:nil]), ind.hidden, ind.alpha];
        for (UIResponder *r = s.nextResponder; r && ![r isKindOfClass:[UIWindow class]]; r = r.nextResponder)
            if ([r isKindOfClass:[UIViewController class]]) { UIViewController *c = (UIViewController *)r; [out appendFormat:@"    controller %@ view win %@ safe %@ additional %@\n", NSStringFromClass([c class]), NSStringFromCGRect([c.view convertRect:c.view.bounds toView:nil]), NSStringFromUIEdgeInsets(c.view.safeAreaInsets), NSStringFromUIEdgeInsets(c.additionalSafeAreaInsets)]; }
    }
    for (UIView *sv in v.subviews) MABScrollGeoView(sv, depth + 1, out);
}
static void MABScrollGeo(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"scrollgeo:\n"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden) continue;
        UIWindowScene *sc = w.windowScene;
        id fbs = nil; @try { fbs = [sc valueForKey:@"_FBSScene"]; } @catch (id e) {}
        id settings = nil; @try { settings = [fbs valueForKey:@"settings"]; } @catch (id e) {}
        NSString *sceneSafe = @"-";
        for (NSString *k in @[@"safeAreaInsetsPortrait", @"safeAreaInsetsLandscapeLeft", @"safeAreaInsetsLandscapeRight", @"peripheryInsets"]) {
            id val = nil; @try { val = [settings valueForKey:k]; } @catch (id e) {}
            if (val) sceneSafe = [sceneSafe stringByAppendingFormat:@" %@=%@", k, val];
        }
        id frameV = nil; @try { frameV = [settings valueForKey:@"frame"]; } @catch (id e) {}
        [out appendFormat:@"WINDOW %@ frame %@ safe %@ scene %@ iface %ld settings frame %@ orientation %@%@ | on screen %@ fixed %@ screen %@\n", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), NSStringFromUIEdgeInsets(w.safeAreaInsets),
            sc ? NSStringFromCGRect(sc.coordinateSpace.bounds) : @"-", sc ? (long)sc.interfaceOrientation : -1L, frameV ?: @"-", [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? [settings valueForKey:@"interfaceOrientation"] : @"-", sceneSafe,
            NSStringFromCGRect([w convertRect:w.bounds toCoordinateSpace:w.screen.coordinateSpace]), NSStringFromCGRect([w convertRect:w.bounds toCoordinateSpace:w.screen.fixedCoordinateSpace]), NSStringFromCGRect(w.screen.bounds)];
        MABScrollGeoView(w, 0, out);
    }
#pragma clang diagnostic pop
    MABLog(out);
}
// Debug: "com.besiktasliseba.appbridge.kbgeo.<hash>" (M1 2026-09-27, Messages Send button dead in a small window): logs the keyboard-accessory geometry —
// every window's frame/safe area, each CKMessageEntryView's frame, fitting sizes, vertical constraints and CGFloat "height" getters of it and its controller,
// the Send button's layer chain, and UIKit's hit test at its centre. The first run also starts logging keyboard frame notifications and any zero-height
// frame given to the entry view (with a short call stack). Class names, numbers and method names only.
static void MABKbFind(UIView *v, NSString *cls, NSMutableArray *out) { if ([NSStringFromClass([v class]) isEqualToString:cls]) [out addObject:v]; for (UIView *s in v.subviews) MABKbFind(s, cls, out); }
static void MABKbGetters(id obj, NSString *kw, NSMutableString *out) {
    if (!obj) return;
    for (Class c = [obj class]; c && c != [UIView class] && c != [UIViewController class] && c != [UIResponder class] && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned n = 0; Method *l = class_copyMethodList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *name = NSStringFromSelector(method_getName(l[i]));
            if ([name containsString:@":"] || ![[name lowercaseString] containsString:kw]) continue;
            const char *t = method_getTypeEncoding(l[i]); if (!t) continue;
            if (t[0] == 'd') [out appendFormat:@"    %@.%@ = %.1f\n", NSStringFromClass(c), name, ((double (*)(id, SEL))objc_msgSend)(obj, method_getName(l[i]))];
            else if (t[0] == 'B') [out appendFormat:@"    %@.%@ = %d\n", NSStringFromClass(c), name, ((BOOL (*)(id, SEL))objc_msgSend)(obj, method_getName(l[i]))];
            else [out appendFormat:@"    %@.%@ (type %.12s)\n", NSStringFromClass(c), name, t];
        }
        free(l);
    }
}
static void (*gMABKbOrigSetFrame)(id, SEL, CGRect);
static void MABKbSetFrame(UIView *self, SEL _cmd, CGRect f) {
    static int logged = 0;
    if (f.size.height < 1 && self.frame.size.height >= 1 && logged < 12) {
        logged++;
        NSArray *st = [NSThread callStackSymbols];
        MABLog([NSString stringWithFormat:@"kbgeo: %@ setFrame %@ (was %@) <- %@", NSStringFromClass([self class]), NSStringFromCGRect(f), NSStringFromCGRect(self.frame), [[st subarrayWithRange:NSMakeRange(1, MIN((NSUInteger)14, st.count - 1))] componentsJoinedByString:@" | "]]);
    }
    gMABKbOrigSetFrame(self, _cmd, f);
}
static void (*gMABKbOrigSetEVF)(id, SEL, CGRect, BOOL);
static NSString *MABKbCtlNumbers(id ctl) {
    NSMutableString *m = [NSMutableString string];
    id ev = [ctl respondsToSelector:@selector(entryView)] ? ((id (*)(id, SEL))objc_msgSend)(ctl, @selector(entryView)) : nil;
    SEL s1 = NSSelectorFromString(@"messageEntryViewMaxHeight:"), s2 = NSSelectorFromString(@"_maxEntryViewHeight"), s3 = NSSelectorFromString(@"_entryViewTopInsetPadding"), s4 = NSSelectorFromString(@"_marginInsetsForEntryView");
    if (ev && [ctl respondsToSelector:s1]) [m appendFormat:@" maxH(ev) %.1f", ((double (*)(id, SEL, id))objc_msgSend)(ctl, s1, ev)];
    if ([ctl respondsToSelector:s2]) [m appendFormat:@" _maxEVH %.1f", ((double (*)(id, SEL))objc_msgSend)(ctl, s2)];
    if ([ctl respondsToSelector:s3]) [m appendFormat:@" topPad %.1f", ((double (*)(id, SEL))objc_msgSend)(ctl, s3)];
    if ([ctl respondsToSelector:s4]) [m appendFormat:@" margins %@", NSStringFromUIEdgeInsets(((UIEdgeInsets (*)(id, SEL))objc_msgSend)(ctl, s4))];
    if ([ctl isKindOfClass:[UIViewController class]]) { UIViewController *vc = ctl; [m appendFormat:@" view %@ safe %@ additional %@ nav %@", NSStringFromCGRect(vc.view.frame), NSStringFromUIEdgeInsets(vc.view.safeAreaInsets), NSStringFromUIEdgeInsets(vc.additionalSafeAreaInsets), vc.navigationController ? NSStringFromCGRect(vc.navigationController.navigationBar.frame) : @"-"]; }
    if (ev) [m appendFormat:@" ev.fits %@", NSStringFromCGSize([ev sizeThatFits:CGSizeMake([(UIView *)ev bounds].size.width, 2000)])];
    return m;
}
static void MABKbSetEVF(id self, SEL _cmd, CGRect f, BOOL animated) {
    static int logged = 0;
    if (logged < 40) {
        logged++;
        NSArray *st = [NSThread callStackSymbols];
        MABLog([NSString stringWithFormat:@"kbgeo: _setEntryViewFrame %@ anim %d |%@ <- %@", NSStringFromCGRect(f), animated, MABKbCtlNumbers(self), [[st subarrayWithRange:NSMakeRange(1, MIN((NSUInteger)6, st.count - 1))] componentsJoinedByString:@" | "]]);
    }
    gMABKbOrigSetEVF(self, _cmd, f, animated);
}
static void MABKbGeo(void) {
    static BOOL installed;
    if (!installed) {
        installed = YES;
        for (NSString *nn in @[UIKeyboardWillChangeFrameNotification, UIKeyboardDidChangeFrameNotification]) {
            [[NSNotificationCenter defaultCenter] addObserverForName:nn object:nil queue:nil usingBlock:^(NSNotification *n) {
                MABLog([NSString stringWithFormat:@"kbgeo: %@ begin %@ end %@ local %@", [n.name substringFromIndex:10], n.userInfo[UIKeyboardFrameBeginUserInfoKey], n.userInfo[UIKeyboardFrameEndUserInfoKey], n.userInfo[UIKeyboardIsLocalUserInfoKey]]);
            }];
        }
        Class ev = NSClassFromString(@"CKMessageEntryView");
        Method m = ev ? class_getInstanceMethod(ev, @selector(setFrame:)) : NULL;
        if (m) { gMABKbOrigSetFrame = (void (*)(id, SEL, CGRect))method_getImplementation(m); class_replaceMethod(ev, @selector(setFrame:), (IMP)MABKbSetFrame, method_getTypeEncoding(m)); }
        Class cc = NSClassFromString(@"CKChatController"); SEL sevf = NSSelectorFromString(@"_setEntryViewFrame:animated:");
        m = cc ? class_getInstanceMethod(cc, sevf) : NULL;
        if (m) { gMABKbOrigSetEVF = (void (*)(id, SEL, CGRect, BOOL))method_getImplementation(m); class_replaceMethod(cc, sevf, (IMP)MABKbSetEVF, method_getTypeEncoding(m)); }
    }
    NSMutableString *out = [NSMutableString stringWithString:@"kbgeo:\n"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray<UIWindow *> *windows = [UIApplication sharedApplication].windows;
#pragma clang diagnostic pop
    for (UIWindow *w in windows) [out appendFormat:@"  WINDOW %@ frame %@ safe %@ scene %@ iface %ld\n", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), NSStringFromUIEdgeInsets(w.safeAreaInsets), w.windowScene ? NSStringFromCGRect(w.windowScene.coordinateSpace.bounds) : @"-", w.windowScene ? (long)w.windowScene.interfaceOrientation : -1L];
    for (UIWindow *w in windows) {
        NSMutableArray *evs = [NSMutableArray array]; MABKbFind(w, @"CKMessageEntryView", evs);
        for (UIView *e in evs) {
            [out appendFormat:@"  ENTRY in %@ win %@ bounds %@ intrinsic %@ fits %@ tamic %d mask %lu super %@\n", NSStringFromClass([w class]), NSStringFromCGRect([e convertRect:e.bounds toView:nil]), NSStringFromCGRect(e.bounds), NSStringFromCGSize(e.intrinsicContentSize), NSStringFromCGSize([e sizeThatFits:CGSizeMake(e.bounds.size.width, 2000)]), e.translatesAutoresizingMaskIntoConstraints, (unsigned long)e.autoresizingMask, NSStringFromClass([e.superview class])];
            for (NSLayoutConstraint *c in [e constraintsAffectingLayoutForAxis:UILayoutConstraintAxisVertical]) [out appendFormat:@"    vc %@\n", c];
            MABKbGetters(e, @"height", out);
            UIResponder *r = e.nextResponder; while (r && ![r isKindOfClass:[UIViewController class]]) r = r.nextResponder;
            [out appendFormat:@"   controller %@\n", r ? NSStringFromClass([r class]) : @"-"]; MABKbGetters(r, @"height", out);
            if (r) [out appendFormat:@"   numbers:%@\n", MABKbCtlNumbers(r)];
            if ([e respondsToSelector:@selector(delegate)]) { id d = ((id (*)(id, SEL))objc_msgSend)(e, @selector(delegate)); [out appendFormat:@"   delegate %@\n", d ? NSStringFromClass([d class]) : @"-"]; if (d != r) MABKbGetters(d, @"height", out); }
            NSMutableArray *btns = [NSMutableArray array]; MABKbFind(e, @"CKEntryViewButton", btns);
            UIView *send = nil; for (UIView *b in btns) if (!b.hidden && (!send || [b convertRect:b.bounds toView:nil].origin.x > [send convertRect:send.bounds toView:nil].origin.x)) send = b;
            if (send) {
                CGPoint c = [send convertPoint:CGPointMake(CGRectGetMidX(send.bounds), CGRectGetMidY(send.bounds)) toView:nil];
                UIView *hit = [w hitTest:c withEvent:nil];
                CALayer *lh = [w.layer hitTest:[w.layer.superlayer ?: w.layer convertPoint:c fromLayer:w.layer]];
                [out appendFormat:@"   send at %@: UIKit hit %@, layer hit %@ (delegate %@)\n", NSStringFromCGPoint(c), hit ? NSStringFromClass([hit class]) : @"nil", lh ? NSStringFromClass([lh class]) : @"nil", lh.delegate ? NSStringFromClass([(id)lh.delegate class]) : @"-"];
                for (CALayer *l = send.layer; l; l = l.superlayer)
                    [out appendFormat:@"    layer %@ bounds %@ pos %@ clips %d hidden %d opaqueHT %@\n", l.delegate ? NSStringFromClass([(id)l.delegate class]) : NSStringFromClass([l class]), NSStringFromCGRect(l.bounds), NSStringFromCGPoint(l.position), l.masksToBounds, l.hidden, [l respondsToSelector:NSSelectorFromString(@"hitTestsAsOpaque")] ? @(((BOOL (*)(id, SEL))objc_msgSend)(l, NSSelectorFromString(@"hitTestsAsOpaque"))) : @"?"];
            }
        }
        if ([NSStringFromClass([w class]) isEqualToString:@"UITextEffectsWindow"]) { [out appendFormat:@"  effects root %@\n", NSStringFromClass([w.rootViewController class])]; MABKbGetters(w.rootViewController, @"height", out); }
    }
    MABLog(out);
}
// Debug: "kbfake" / "kbfakelayout" (Messages bar fix test, no text involved and nothing sent): for one synchronous moment the chat's composition reports
// "has content" (the only input of ChatKit's height formula that typing changes), and the log shows Messages' own _maxEntryViewHeight, the value after our
// fix, and the inputs (full-screen keyboard size, etc.). kbfakelayout also lets Messages lay the bar out in that state and logs kbgeo (bar frame, UIKit hit
// test at the right-most bar button), then restores the real answer and lays it out again.
static double (*oMABMaxEntryHeight)(id, SEL);
static double MABMessagesKeyboardFixedHeight(id self, double orig, NSString **why);
static BOOL MABFakeHasContent(id s, SEL c) { return YES; }
static void MABKbFake(BOOL layout) {
    NSMutableArray *evs = [NSMutableArray array];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) MABKbFind(w, @"CKMessageEntryView", evs);
#pragma clang diagnostic pop
    UIView *entry = evs.firstObject;
    UIResponder *r = entry.nextResponder; while (r && ![r isKindOfClass:[UIViewController class]]) r = r.nextResponder;
    SEL sMax = NSSelectorFromString(@"_maxEntryViewHeight"), sComp = NSSelectorFromString(@"composition"), sHas = NSSelectorFromString(@"hasContent");
    id comp = [entry respondsToSelector:sComp] ? ((id (*)(id, SEL))objc_msgSend)(entry, sComp) : nil;
    Method m = comp ? class_getInstanceMethod([comp class], sHas) : NULL;
    if (!r || !m || ![r respondsToSelector:sMax]) { MABLog([NSString stringWithFormat:@"kbfake: missing pieces (controller %d composition %d hasContent %d)", r != nil, comp != nil, m != NULL]); return; }
    BOOL realHas = ((BOOL (*)(id, SEL))objc_msgSend)(comp, sHas);
    IMP real = method_setImplementation(m, (IMP)MABFakeHasContent);
    double raw = oMABMaxEntryHeight ? oMABMaxEntryHeight(r, sMax) : -1, hooked = ((double (*)(id, SEL))objc_msgSend)(r, sMax);
    NSString *why = @"-"; MABMessagesKeyboardFixedHeight(r, raw, &why);
    Class kbc = NSClassFromString(@"UIKeyboard"); SEL sKb = NSSelectorFromString(@"sizeForInterfaceOrientation:ignoreInputView:");
    CGSize kb = [kbc respondsToSelector:sKb] ? ((CGSize (*)(id, SEL, long, BOOL))objc_msgSend)(kbc, sKb, (long)entry.window.windowScene.interfaceOrientation, YES) : CGSizeZero;
    MABLog([NSString stringWithFormat:@"kbfake: real hasContent %d; with content: Messages %.1f, after fix %.1f (%@); full-screen keyboard %@; fix off-flag %d", realHas, raw, hooked, why, NSStringFromCGSize(kb), MSTestFlag("/tmp/macappbridge-msgbar-off")]);
    if (layout) {
        SEL sUp = NSSelectorFromString(@"updateEntryViewHeightIncludingAppStrip:");
        ((void (*)(id, SEL, BOOL))objc_msgSend)(r, sUp, NO);
        [entry.window layoutIfNeeded];
        MABLog(@"kbfake: laid out with content ->"); MABKbGeo();
        method_setImplementation(m, real);
        ((void (*)(id, SEL, BOOL))objc_msgSend)(r, sUp, NO);
        [entry.window layoutIfNeeded];
        MABLog(@"kbfake: restored ->"); MABKbGeo();
    } else method_setImplementation(m, real);
}
// Debug: "com.besiktasliseba.appbridge.popuptrace.<hash>" traces LNPopupController (the popup/queue bar library Sileo and others use): every present/dismiss/open/
// close of the popup bar, and hiding of LNPopupBar, with the controller's view width and its popup-related Swift ivars (M1 pipeline, Sileo queue stuck).
static NSString *MABIvarSummary(id obj) {
    NSMutableString *m = [NSMutableString string];
    for (Class c = [obj class]; c && c != [UIViewController class]; c = class_getSuperclass(c)) {
        unsigned n = 0; Ivar *iv = class_copyIvarList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            const char *name = ivar_getName(iv[i]), *type = ivar_getTypeEncoding(iv[i]);
            if (!name || !strcasestr(name, "popup")) continue;
            ptrdiff_t off = ivar_getOffset(iv[i]);
            if (type && type[0] == 'B') [m appendFormat:@" %s=%d", name, *(BOOL *)((uint8_t *)(__bridge void *)obj + off)];
            else if (!type || !type[0]) [m appendFormat:@" %s(byte)=%d", name, *(uint8_t *)((uint8_t *)(__bridge void *)obj + off)];
        }
        free(iv);
    }
    return m;
}
static void MABPopupLog(NSString *what, id vc) {
    UIViewController *c = [vc isKindOfClass:[UIViewController class]] ? vc : nil;
    MABLog([NSString stringWithFormat:@"popup: %@ on %@ width %.0f scene %@%@", what, c ? NSStringFromClass([c class]) : @"?", c.isViewLoaded ? c.view.bounds.size.width : -1, c.view.window.windowScene ? @(c.view.window.windowScene.activationState) : @"-", c ? MABIvarSummary(c) : @""]);
}
static void (*oPresentBar)(id, SEL, id, BOOL, id);
static void hPresentBar(id self, SEL _cmd, id content, BOOL animated, void (^completion)(void)) {
    MABPopupLog(@"presentPopupBar", self);
    oPresentBar(self, _cmd, content, animated, completion ? ^{ MABPopupLog(@"presentPopupBar DONE", self); completion(); } : ^{ MABPopupLog(@"presentPopupBar DONE", self); });
}
static void (*oDismissBar)(id, SEL, BOOL, id);
static void hDismissBar(id self, SEL _cmd, BOOL animated, void (^completion)(void)) {
    MABPopupLog(@"dismissPopupBar", self);
    oDismissBar(self, _cmd, animated, completion ? ^{ MABPopupLog(@"dismissPopupBar DONE", self); completion(); } : ^{ MABPopupLog(@"dismissPopupBar DONE", self); });
}
static void (*oOpenPopup)(id, SEL, BOOL, id);
static void hOpenPopup(id self, SEL _cmd, BOOL animated, void (^completion)(void)) {
    MABPopupLog(@"openPopup", self);
    oOpenPopup(self, _cmd, animated, completion ? ^{ MABPopupLog(@"openPopup DONE", self); completion(); } : ^{ MABPopupLog(@"openPopup DONE", self); });
}
static void (*oClosePopup)(id, SEL, BOOL, id);
static void hClosePopup(id self, SEL _cmd, BOOL animated, void (^completion)(void)) {
    MABPopupLog(@"closePopup", self);
    oClosePopup(self, _cmd, animated, completion ? ^{ MABPopupLog(@"closePopup DONE", self); completion(); } : ^{ MABPopupLog(@"closePopup DONE", self); });
}
static void (*oBarSetHidden)(id, SEL, BOOL);
static void hBarSetHidden(id self, SEL _cmd, BOOL h) {
    if (h != [(UIView *)self isHidden]) {
        NSArray *st = [NSThread callStackSymbols];
        MABLog([NSString stringWithFormat:@"popup: LNPopupBar hidden %d <- %@", h, [[st subarrayWithRange:NSMakeRange(1, MIN((NSUInteger)8, st.count - 1))] componentsJoinedByString:@" | "]]);
    }
    oBarSetHidden(self, _cmd, h);
}
static void MABInstallPopupTrace(void) {
    Class vc = [UIViewController class];
    MSHookMessageEx(vc, @selector(presentPopupBarWithContentViewController:animated:completion:), (IMP)hPresentBar, (IMP *)&oPresentBar);
    MSHookMessageEx(vc, @selector(dismissPopupBarAnimated:completion:), (IMP)hDismissBar, (IMP *)&oDismissBar);
    MSHookMessageEx(vc, @selector(openPopupAnimated:completion:), (IMP)hOpenPopup, (IMP *)&oOpenPopup);
    MSHookMessageEx(vc, @selector(closePopupAnimated:completion:), (IMP)hClosePopup, (IMP *)&oClosePopup);
    Class bar = NSClassFromString(@"LNPopupBar");
    if (bar) MSHookMessageEx(bar, @selector(setHidden:), (IMP)hBarSetHidden, (IMP *)&oBarSetHidden);
    MABLog([NSString stringWithFormat:@"popup: trace installed (present %d dismiss %d open %d close %d bar %d)", oPresentBar != NULL, oDismissBar != NULL, oOpenPopup != NULL, oClosePopup != NULL, oBarSetHidden != NULL]);
}
// Debug: "com.besiktasliseba.appbridge.keycmds.<hash>": every UIKeyCommand reachable from the key window's first responder (or its root view controller) up the
// responder chain, plus views showing the share/print SF Symbols (M1 pipeline task 2, Share/Print menu rows).
static void MABSymbolViews(UIView *v, NSMutableString *out, int depth) {
    if (!v || depth > 30) return;
    UIImage *img = nil;
    if ([v isKindOfClass:[UIImageView class]]) img = ((UIImageView *)v).image;
    else if ([v isKindOfClass:[UIButton class]]) img = [(UIButton *)v imageForState:UIControlStateNormal];
    NSString *d = img ? img.description : nil;
    if ([d containsString:@"square.and.arrow.up"] || [d containsString:@"printer"] || [d containsString:@"ellipsis"])
        [out appendFormat:@"\n  symbol view %@ in %@ hidden %d: %@", NSStringFromClass([v class]), NSStringFromClass([v.superview class]), v.hidden, [d substringToIndex:MIN((NSUInteger)120, d.length)]];
    for (UIView *sub in v.subviews) MABSymbolViews(sub, out, depth + 1);
}
static void MABKeyCommands(void) {
    NSMutableString *out = [NSMutableString stringWithString:@"keycmds:"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIWindow *key = nil; for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) key = w;
#pragma clang diagnostic pop
    UIResponder *r = nil;
    for (UIView *v in (key ? @[key] : @[])) { NSMutableArray *st = [NSMutableArray arrayWithObject:v]; while (st.count) { UIView *x = st.lastObject; [st removeLastObject]; if (x.isFirstResponder) { r = x; break; } [st addObjectsFromArray:x.subviews]; } }
    if (!r) { UIViewController *vc = key.rootViewController; while (vc.presentedViewController) vc = vc.presentedViewController; r = vc; }
    [out appendFormat:@" start %@", r ? NSStringFromClass([r class]) : @"none"];
    for (UIResponder *x = r; x; x = x.nextResponder) for (UIKeyCommand *c in x.keyCommands)
        [out appendFormat:@"\n  %@: '%@' input '%@' mods %ld action %@", NSStringFromClass([x class]), c.title ?: c.discoverabilityTitle, c.input, (long)c.modifierFlags, NSStringFromSelector(c.action)];
    if (key) MABSymbolViews(key, out, 0);
    MABLog(out);
}
// Debug: "com.besiktasliseba.appbridge.testnotif.<hash>" posts a harmless local notification from this app (if it is allowed to notify), to test banners
// (M1 pipeline task 3, our macOS-style banners). Text comes from /tmp/mab-notif-text if present (unsandboxed apps only), else a fixed test line.
#import <UserNotifications/UserNotifications.h>
static void MABTestNotification(void) {
    UNUserNotificationCenter *c = [UNUserNotificationCenter currentNotificationCenter];
    [c getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *st) {
        MABLog([NSString stringWithFormat:@"testnotif: authorization %ld alert %ld", (long)st.authorizationStatus, (long)st.alertSetting]);
        if (st.authorizationStatus != UNAuthorizationStatusAuthorized && st.authorizationStatus != UNAuthorizationStatusProvisional) return;
        UNMutableNotificationContent *n = [UNMutableNotificationContent new];
        NSString *custom = [NSString stringWithContentsOfFile:@"/tmp/mab-notif-text" encoding:NSUTF8StringEncoding error:nil];
        NSArray *parts = [custom componentsSeparatedByString:@"|"];
        n.title = parts.count > 0 && [parts[0] length] ? parts[0] : @"Banner test";
        n.body = parts.count > 1 ? parts[1] : @"This is a test notification from the Mac Status Bar banner work. It can be dismissed.";
        UNNotificationRequest *r = [UNNotificationRequest requestWithIdentifier:[NSString stringWithFormat:@"mab-test-%.0f", CACurrentMediaTime() * 1000] content:n trigger:[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:3 repeats:NO]];
        [c addNotificationRequest:r withCompletionHandler:^(NSError *e) { MABLog([NSString stringWithFormat:@"testnotif: added %@", e ?: @"ok"]); }];
    }];
}
// focuswatch (1.7.9, the menu flicker): for a while, at every frame, what decides the app's focused look -- each window scene's "target of the
// keyboard's deferring environment" (UIKit's -_isTargetOfKeyboardEventDeferringEnvironment: what turns the app's keyboard focus on and off), its key
// window and that window's active appearance and focused item, and the selected cell of the leftmost list (selected / focused, its active
// appearance, the colour its background resolves to) -- one line whenever any of it changes, with the local time in ms (SpringBoard's log clock),
// and UIKit's own notifications as the scene becomes or stops being that target.
#include <sys/time.h>
static NSString *MABStampMs(void) {
    struct timeval tv; gettimeofday(&tv, NULL); struct tm tmv; localtime_r(&tv.tv_sec, &tmv);
    return [NSString stringWithFormat:@"%02d:%02d:%02d.%03d", tmv.tm_hour, tmv.tm_min, tmv.tm_sec, (int)(tv.tv_usec / 1000)];
}
static NSString *MABColorHex(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (!c || ![c getRed:&r green:&g blue:&b alpha:&a]) return @"-";
    return [NSString stringWithFormat:@"%02x%02x%02x/%02x", (int)lround(r * 255), (int)lround(g * 255), (int)lround(b * 255), (int)lround(a * 255)];
}
static UIView *MABLeftmostList(UIWindow *w) {
    UIView *best = nil; CGFloat bestX = CGFLOAT_MAX;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews];
        if (!([v isKindOfClass:[UITableView class]] || [v isKindOfClass:[UICollectionView class]]) || v.hidden || v.alpha < 0.01) continue;
        CGRect r = [v convertRect:v.bounds toView:nil];
        if (r.size.width < 40 || r.size.height < 100) continue;
        if (r.origin.x < bestX) { best = v; bestX = r.origin.x; }
    }
    return best;
}
static NSString *MABFocusState(void) {
    NSMutableString *s = [NSMutableString string];
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)sc;
        SEL tgt = NSSelectorFromString(@"_isTargetOfKeyboardEventDeferringEnvironment");
        int target = [ws respondsToSelector:tgt] ? ((BOOL (*)(id, SEL))objc_msgSend)(ws, tgt) : -1;
        UIWindow *key = nil;
        for (UIWindow *w in ws.windows) if (w.isKeyWindow) { key = w; break; }
        id item = key ? [UIFocusSystem focusSystemForEnvironment:key].focusedItem : nil;
        [s appendFormat:@"[scene %p act %ld target %d key %@ appearance %ld focus %@", ws, (long)ws.activationState, target, key ? NSStringFromClass([key class]) : @"none",
            key ? (long)key.traitCollection.activeAppearance : -9L, item ? NSStringFromClass([item class]) : @"none"];
        UIView *list = key ? MABLeftmostList(key) : nil;
        UIView *cell = nil;
        if ([list isKindOfClass:[UITableView class]]) { NSIndexPath *ip = ((UITableView *)list).indexPathForSelectedRow; cell = ip ? [(UITableView *)list cellForRowAtIndexPath:ip] : nil; }
        else if ([list isKindOfClass:[UICollectionView class]]) { NSIndexPath *ip = ((UICollectionView *)list).indexPathsForSelectedItems.firstObject; cell = ip ? [(UICollectionView *)list cellForItemAtIndexPath:ip] : nil; }
        if (cell && [cell respondsToSelector:@selector(configurationState)]) {
            UICellConfigurationState *cs = ((UICellConfigurationState * (*)(id, SEL))objc_msgSend)(cell, @selector(configurationState));
            UIBackgroundConfiguration *bg = [cell respondsToSelector:@selector(backgroundConfiguration)] ? ((UIBackgroundConfiguration * (*)(id, SEL))objc_msgSend)(cell, @selector(backgroundConfiguration)) : nil;
            [s appendFormat:@" | row %@ sel %d foc %d hl %d appearance %ld bg %@", NSStringFromClass([cell class]), cs.isSelected, cs.isFocused, cs.isHighlighted, (long)cs.traitCollection.activeAppearance,
                bg ? MABColorHex([bg resolvedBackgroundColorForTintColor:cell.tintColor]) : @"-"];
        } else [s appendFormat:@" | row %@", list ? @"none selected" : @"no list"];
        [s appendString:@"]"];
    }
    return s;
}
@interface MABFocusWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, copy) NSString *last;
@property (nonatomic) CFTimeInterval until;
@property (nonatomic) NSUInteger frames;
@end
@implementation MABFocusWatcher
- (void)tick:(CADisplayLink *)l {
    self.frames++;
    NSString *now = MABFocusState();
    if (![now isEqualToString:self.last ?: @""]) { self.last = now; MABLog([NSString stringWithFormat:@"focuswatch %@ %@", MABStampMs(), now]); }
    if (CACurrentMediaTime() > self.until) { MABLog([NSString stringWithFormat:@"focuswatch %@ done (%lu frames)", MABStampMs(), (unsigned long)self.frames]); [l invalidate]; self.link = nil; }
}
@end
static void MABFocusWatch(double seconds) {
    static MABFocusWatcher *w = nil;
    static BOOL observing = NO;
    if (!observing) {
        observing = YES;
        for (NSString *n in @[@"_UISceneDidBecomeTargetOfKeyboardEventDeferringEnvironmentNotification", @"_UISceneDidResignTargetOfKeyboardEventDeferringEnvironmentNotification"])
            [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *note) {
                if (w.link) MABLog([NSString stringWithFormat:@"focuswatch %@ note %@ scene %p", MABStampMs(), [note.name substringFromIndex:8], note.object]);
            }];
    }
    if (!w) w = [MABFocusWatcher new];
    [w.link invalidate];
    w.last = nil; w.frames = 0; w.until = CACurrentMediaTime() + MAX(1.0, MIN(120.0, seconds));
    w.link = [CADisplayLink displayLinkWithTarget:w selector:@selector(tick:)];
    if ([w.link respondsToSelector:@selector(setPreferredFrameRateRange:)]) w.link.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [w.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    MABLog([NSString stringWithFormat:@"focuswatch %@ start (%.0f s)", MABStampMs(), seconds]);
}
static void MABRegisterFocus(void) {
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    uint32_t hash = 2166136261u;
    for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.focus.%08x", hash);
    static int token = 0;
    notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) { MABFocus(); });
    static int tokenOff = 0, tokenOn = 0, tokenList = 0;
    char n2[64]; snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.hwoff.%08x", hash);
    notify_register_dispatch(n2, &tokenOff, dispatch_get_main_queue(), ^(int t) { MABSetHardware(NO); });
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.hwon.%08x", hash);
    notify_register_dispatch(n2, &tokenOn, dispatch_get_main_queue(), ^(int t) { MABSetHardware(YES); });
    static int tokenPopupTrace = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.popuptrace.%08x", hash);
    notify_register_dispatch(n2, &tokenPopupTrace, dispatch_get_main_queue(), ^(int t) { static BOOL done; if (!done) { done = YES; MABInstallPopupTrace(); } });
    static int tokenKeyCmds = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.keycmds.%08x", hash);
    notify_register_dispatch(n2, &tokenKeyCmds, dispatch_get_main_queue(), ^(int t) { MABKeyCommands(); });
    static int tokenTestNotif = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.testnotif.%08x", hash);
    notify_register_dispatch(n2, &tokenTestNotif, dispatch_get_main_queue(), ^(int t) { MABTestNotification(); });
    static int tokenRuntime = 0;   // runtime: /tmp/mab-runtime holds "classes <substring>" or "methods <Class> <keyword>" (unsandboxed apps; read-only lookups)
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.runtime.%08x", hash);
    notify_register_dispatch(n2, &tokenRuntime, dispatch_get_main_queue(), ^(int t) {
        NSArray *a = [[[NSString stringWithContentsOfFile:@"/tmp/mab-runtime" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@" "];
        if (a.count >= 3 && [a[0] isEqualToString:@"methods"]) { MABListMethods(a[1], [a[2] lowercaseString]); MABLog(@"runtime: methods done"); }
        // dump <Class> <selector> <bytes> / dumpat <hexaddr> <bytes>: the machine code at that method (or address) -> tmp/mab-dump.txt as "<addr> <hex>" (read-only,
        // for disassembling system code on the Mac); peek <hexaddr>...: for each address its symbol, the 8-byte value there (as pointer, double) and, when that
        // points into an image's strings, the C string (selector names).
        else if (a.count >= 3 && ([a[0] isEqualToString:@"dump"] || [a[0] isEqualToString:@"dumpat"])) {
            const uint8_t *code = NULL; NSUInteger len = 0;
            if ([a[0] isEqualToString:@"dump"] && a.count >= 4) { Method m = class_getInstanceMethod(NSClassFromString(a[1]), NSSelectorFromString(a[2])); code = m ? (const uint8_t *)((uintptr_t)method_getImplementation(m) & 0x0000000fffffffffULL) : NULL;   /* (PAC bits stripped: reading through a signed pointer crashes) */ len = [a[3] integerValue]; }
            else { code = (const uint8_t *)(uintptr_t)strtoull([a[1] UTF8String], NULL, 16); len = [a[2] integerValue]; }
            Dl_info di; BOOL ok = code && dladdr(code, &di);
            if (!ok || len == 0 || len > 16384) MABLog(@"runtime: dump refused");
            else {
                NSMutableString *hex = [NSMutableString stringWithFormat:@"%lx ", (unsigned long)code];
                for (NSUInteger i = 0; i < len; i++) [hex appendFormat:@"%02x", code[i]];
                [hex writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"mab-dump.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
                MABLog([NSString stringWithFormat:@"runtime: dumped %lu bytes at %p (%s + %lx)", (unsigned long)len, code, di.dli_sname ?: "?", (unsigned long)(code - (const uint8_t *)di.dli_saddr)]);
            }
        }
        else if (a.count >= 2 && [a[0] isEqualToString:@"peek"]) {
            for (NSUInteger i = 1; i < a.count; i++) {
                const uint8_t *addr = (const uint8_t *)(uintptr_t)strtoull([a[i] UTF8String], NULL, 16);
                Dl_info di; if (!addr || !dladdr(addr, &di)) { MABLog([NSString stringWithFormat:@"peek %@: not in an image", a[i]]); continue; }
                uint64_t v; memcpy(&v, addr, 8); double d; memcpy(&d, addr, 8);
                const char *p = (const char *)(uintptr_t)(v & 0x0000000fffffffffULL); Dl_info pi; NSString *str = @"";
                if (p && dladdr(p, &pi)) {
                    if (pi.dli_sname && pi.dli_saddr == (void *)p) str = [NSString stringWithFormat:@" -> symbol %s", pi.dli_sname];
                    else { size_t n = strnlen(p, 120); BOOL printable = n > 0 && n < 120; for (size_t k = 0; printable && k < n; k++) if (p[k] < 32 || p[k] > 126) printable = NO; if (printable) str = [NSString stringWithFormat:@" -> \"%s\"", p]; }
                }
                MABLog([NSString stringWithFormat:@"peek %@: in %s (%s) value %#llx double %g%@", a[i], di.dli_fname ? strrchr(di.dli_fname, '/') + 1 : "?", di.dli_sname ?: "?", v, d, str]);
            }
        }
        else if (a.count >= 2 && [a[0] isEqualToString:@"classes"]) {
            unsigned n = 0; Class *all = objc_copyClassList(&n); NSMutableArray *hits = [NSMutableArray array];
            for (unsigned i = 0; i < n && hits.count < 80; i++) { NSString *cn = NSStringFromClass(all[i]); if ([cn rangeOfString:a[1] options:NSCaseInsensitiveSearch].location != NSNotFound) [hits addObject:cn]; }
            free(all); MABLog([NSString stringWithFormat:@"runtime: classes %@: %@", a[1], [hits componentsJoinedByString:@" "]]);
        }
    });
    static int tokenViewTree = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.viewtree.%08x", hash);
    notify_register_dispatch(n2, &tokenViewTree, dispatch_get_main_queue(), ^(int t) { MABViewTree(); });
    static int tokenScrollGeo = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.scrollgeo.%08x", hash);
    notify_register_dispatch(n2, &tokenScrollGeo, dispatch_get_main_queue(), ^(int t) { MABScrollGeo(); });
    static int tokenKbGeo = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.kbgeo.%08x", hash);
    notify_register_dispatch(n2, &tokenKbGeo, dispatch_get_main_queue(), ^(int t) { MABKbGeo(); });
    static int tokenKbFake = 0, tokenKbFakeLayout = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.kbfake.%08x", hash);
    notify_register_dispatch(n2, &tokenKbFake, dispatch_get_main_queue(), ^(int t) { MABKbFake(NO); });
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.kbfakelayout.%08x", hash);
    notify_register_dispatch(n2, &tokenKbFakeLayout, dispatch_get_main_queue(), ^(int t) { MABKbFake(YES); });
    static int tokenKbRelayout = 0;   // kbrelayout: asks Messages' chat controller to recompute its entry view height (no text involved), then logs kbgeo
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.kbrelayout.%08x", hash);
    notify_register_dispatch(n2, &tokenKbRelayout, dispatch_get_main_queue(), ^(int t) {
        MABKbGeo();
        NSMutableArray *evs = [NSMutableArray array];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows) MABKbFind(w, @"CKMessageEntryView", evs);
#pragma clang diagnostic pop
        for (UIView *e in evs) {
            UIResponder *r = e.nextResponder; while (r && ![r isKindOfClass:[UIViewController class]]) r = r.nextResponder;
            SEL s = NSSelectorFromString(@"updateEntryViewHeightIncludingAppStrip:");
            if ([r respondsToSelector:s]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(r, s, NO); MABLog(@"kbgeo: relayout requested"); }
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MABKbGeo(); });
    });
    static int tokenTraits = 0, tokenTap = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.traits.%08x", hash);
    notify_register_dispatch(n2, &tokenTraits, dispatch_get_main_queue(), ^(int t) { MABTraits(); });
    static int tokenTraitWatch = 0, tokenTraitTrace = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.traitwatch.%08x", hash);
    notify_register_dispatch(n2, &tokenTraitWatch, dispatch_get_main_queue(), ^(int t) { MABTraitWatch(12); });   // 12 s window: bracket a resize triggered from the SpringBoard side while this runs
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.traittrace.%08x", hash);
    notify_register_dispatch(n2, &tokenTraitTrace, dispatch_get_main_queue(), ^(int t) { static BOOL done; if (!done) { done = YES; MABInstallTraitTrace(); } });
    static int tokenFocusWatch = 0;   // (1.7.9: 30 s of the app's focused look, frame by frame)
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.focuswatch.%08x", hash);
    notify_register_dispatch(n2, &tokenFocusWatch, dispatch_get_main_queue(), ^(int t) { MABFocusWatch(30); });
    static int tokenScroll = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.scroll.%08x", hash);
    notify_register_dispatch(n2, &tokenScroll, dispatch_get_main_queue(), ^(int t) { MABScrollBy(2000); });
    static int tokenTypeTest = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.typetest.%08x", hash);
    notify_register_dispatch(n2, &tokenTypeTest, dispatch_get_main_queue(), ^(int t) {
        // Testing Undo/Redo: focuses a text field the same way "focus" does, then types a marker string into it one character at a time, the way a real
        // keystroke would — so it actually registers as separate undoable steps, not one big insert.
        MABFocus();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id r = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            for (UIWindow *w in [UIApplication sharedApplication].windows) {
                if (!w.isKeyWindow) continue;
                NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
                while (stack.count) { UIView *v = stack.lastObject; [stack removeLastObject]; [stack addObjectsFromArray:v.subviews]; if (v.isFirstResponder) { r = v; break; } }
            }
#pragma clang diagnostic pop
            NSString *marker = @"UNDOTEST";
            for (NSUInteger i = 0; i < marker.length; i++) if ([r respondsToSelector:@selector(insertText:)]) [(id<UITextInput>)r insertText:[marker substringWithRange:NSMakeRange(i, 1)]];
            MABLog([NSString stringWithFormat:@"typetest: typed into %@", r ? NSStringFromClass([r class]) : @"nothing (no first responder found)"]);
        });
    });
    static int tokenLists = 0, tokenIn[8], tokenIn0[8], tokenSec1_0, tokenTapItem;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tapsec1_0.%08x", hash);
    notify_register_dispatch(n2, &tokenSec1_0, dispatch_get_main_queue(), ^(int t) { MABSelectInListSection(0, 0, 1); });
    // tapitem_<bundle>: fully parameterized (unlike tapin<N>/tapsec1_0, which each hardcode two of the three numbers) — reads
    // "<list> <item> <section>" from /tmp/macappbridge-tapitem, written just before posting this, since a Darwin notification carries no
    // payload of its own.
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tapitem.%08x", hash);
    notify_register_dispatch(n2, &tokenTapItem, dispatch_get_main_queue(), ^(int t) {
        NSString *s = [NSString stringWithContentsOfFile:@"/tmp/macappbridge-tapitem" encoding:NSUTF8StringEncoding error:nil];
        NSArray<NSString *> *parts = [[s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@" "];
        if (parts.count == 3) MABSelectInListSection([parts[0] integerValue], [parts[1] integerValue], [parts[2] integerValue]);
    });
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.lists.%08x", hash);
    notify_register_dispatch(n2, &tokenLists, dispatch_get_main_queue(), ^(int t) { MABDescribeLists(); });
    for (int k = 0; k < 8; k++) {
        snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tapin%d.%08x", k, hash);
        notify_register_dispatch(n2, &tokenIn[k], dispatch_get_main_queue(), ^(int t) { MABSelectInList(k, 1); });
        snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tapin%dz.%08x", k, hash);
        notify_register_dispatch(n2, &tokenIn0[k], dispatch_get_main_queue(), ^(int t) { MABSelectInList(k, 0); });
    }
    static int tokenTrace = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.trace.%08x", hash);
    notify_register_dispatch(n2, &tokenTrace, dispatch_get_main_queue(), ^(int t) { static BOOL done; if (!done) { done = YES; MABInstallTrace(); } });
    static int tokenBack = 0, tokenTapN[6];
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.back.%08x", hash);
    notify_register_dispatch(n2, &tokenBack, dispatch_get_main_queue(), ^(int t) { MABBack(); });
    for (int k = 0; k < 6; k++) {
        snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tapn%d.%08x", k, hash);
        notify_register_dispatch(n2, &tokenTapN[k], dispatch_get_main_queue(), ^(int t) { MABTapAt(k); });
    }
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.tap.%08x", hash);
    notify_register_dispatch(n2, &tokenTap, dispatch_get_main_queue(), ^(int t) { MABTap(); });
    static int tokenHunt = 0;
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.hunt.%08x", hash);
    notify_register_dispatch(n2, &tokenHunt, dispatch_get_main_queue(), ^(int t) {
        for (NSString *cn in @[@"SofascoreApp.SplitViewController", @"SofascoreApp.MainMatchesViewController", @"SofascoreApp.TabViewController"]) {
            Class c = NSClassFromString(cn); unsigned n = 0; Method *l = c ? class_copyMethodList(c, &n) : NULL;
            MABLog([NSString stringWithFormat:@"hunt: %@ %s, %u methods", cn, c ? "found" : "MISSING", n]);
            for (unsigned i = 0; i < n; i++) MABLog([NSString stringWithFormat:@"hunt:   %@ -%@", cn, NSStringFromSelector(method_getName(l[i]))]);
            free(l);
        }
    });
    snprintf(n2, sizeof n2, "com.besiktasliseba.appbridge.list.%08x", hash);
    notify_register_dispatch(n2, &tokenList, dispatch_get_main_queue(), ^(int t) {
        for (NSString *cn in @[@"UIKeyboardImpl", @"UIKeyboard", @"UIKeyboardSceneDelegate", @"UIApplication"]) { MABListMethods(cn, @"hardware"); MABListMethods(cn, @"softwarekeyboard"); }
        MABLog(@"list done");
    });
}
#endif


// ============================================================================================
// SCREEN-SIZE COMPATIBILITY MODE (opt-in allowlist, SofaScore + Reminders + Settings confirmed): apps
// that decide between their iPad and iPhone layouts from the SCREEN size ([UIScreen mainScreen].bounds)
// rather than from their window's own trait collections / size classes keep their iPad layout in a
// small window (a detail screen that never opens, columns cut off; Sofascore is one: its own split
// view reports the full screen's size even inside a half window; Settings under MilkyWay is another —
// this was the ORIGINAL motivating bug: hard, character-precise clipping and a persistent grey gap at
// steady state, not an animation glitch, matching this exact signature).
//
// ROOT CAUSE (found tonight, on a real iPhone X, by reading Aerial.dylib itself): Aerial/MilkyWay
// resize an app's SCENE FRAME when they put it in a window, but never touch UIScreen.mainScreen.
// bounds at all. A scene-aware app (reads its own window/scene geometry, or trait collections/size
// classes fed by that geometry) sees the smaller size correctly through the frame change alone —
// that is exactly why most apps have no problem in a narrow window, and exactly why this fix reads
// the app's OWN window scene rather than needing SpringBoard to tell it anything. An app that
// instead reads UIScreen.mainScreen.bounds directly stays convinced it is still on the full,
// physical device screen no matter how small its window gets, because that property genuinely never
// changes: on an iPad this is a wide screen, so the bug never resolves; on the iPhone X the exact
// same bug is invisible only because the real physical screen is already phone-narrow, not because
// anything about Aerial's own resize mechanism is different there.
//
// WHY OPT-IN, NOT BLANKET (design choice, made deliberately): a blanket override of every app's
// UIScreen would also reach apps that read real screen dimensions on purpose and correctly — a game
// choosing a rendering resolution, a camera/photo app sizing a capture buffer against the real pixel
// grid — and there is no reliable way from outside the app to tell "reads it because of this bug"
// apart from "reads it deliberately, correctly". A small, explicit, reviewable list keeps the blast
// radius to exactly the apps confirmed to need it; every other app's UIScreen is never touched by
// this feature at all — no hook is even installed, no code runs, for anyone not on the list.
//
// WHY THIS DESIGN, GIVEN THE HISTORY: three earlier attempts at this exact feature all reliably hung
// the app (SofaScore) at launch (a 30 s FRONTBOARD launch-watchdog kill), across three different data
// sources for the override value (an on-demand UIApplication.windows call, a cached+main-thread-gated
// version of the same, and a fully lock-free version fed by SpringBoard over a Darwin notification,
// which is what the two globals and the comment above USED to describe here). The one thing all three
// shared, unchanged across every attempt: a per-call-site dladdr() lookup (cached after the first hit,
// but every call site is a cache MISS the first time it is seen) to tell the app's own code apart from
// UIKit's internal use of -bounds. dladdr walks dyld's own loaded-image table under dyld's own lock;
// -bounds is confirmed (by the comment that used to be here) to be called very often, from more than
// one thread — and a cold launch is exactly when dyld is busiest resolving lazy symbols on the main
// thread too. Sustained contention on that same lock, at exactly the moment a fresh app has the most
// never-before-seen -bounds call sites to classify, is a plausible explanation for a reliable ~30 s
// hang that never threw or crashed (a real deadlock would show up as SIGABRT/backtrace; a slow
// contended lock just looks like nothing happening, which is what the launch watchdog saw). This
// version changes three things at once, each independently reducing that specific risk:
//   (a) the size comes from the app's OWN window scene directly (UIWindowScene.coordinateSpace.
//       bounds), read on a light periodic timer — never from inside the swizzled getter itself, and
//       never over a cross-process round trip at all (the stated preference, and it is exactly the
//       same geometry a scene-aware app already reads correctly, so it is known-good data);
//   (b) "is this the app's own code" is answered with a plain pointer-range check against the app's
//       own loaded images' __TEXT segments (computed ONCE, up front, not per call site) instead of a
//       dladdr lookup per never-before-seen call site — no dyld lock is ever touched from inside
//       -bounds, or anywhere near the busiest part of launch, at all;
//   (c) the swizzle is only ever installed once the app has genuinely finished launching
//       (UIApplicationDidBecomeActiveNotification, plus a short extra margin for FrontBoard's own
//       scene-geometry negotiation to settle) instead of at %ctor/cold-launch time — clear of the
//       exact window every earlier attempt hung inside, regardless of what the actual root cause
//       upstream of that turns out to be.
// This is still a real, non-trivial change to a public but very frequently-called system API, inside
// two apps the owner uses daily. It has never been tested on a device. Test it deliberately, one app at a
// time, watching specifically for the same 30 s-hang failure mode seen three times before, before
// trusting it — do not treat "it compiles" as "it is safe".
//
// Deliberately NOT hooked: .scale/.nativeScale (the device's real pixel density does not change when
// an app is windowed — the window is still rendered at the same @2x/@3x scale as always, just into a
// smaller area; faking this would make rendering wrong, not more correct, for every app on the list).
// .nativeBounds/.currentMode are also left real for now: they are the properties a genuine
// resolution-dependent decision (the exact case this feature must not interfere with) is more likely
// to read than plain .bounds is, and none of SofaScore/Reminders/Settings has been shown to need them —
// .bounds alone is the one actually described (by both apps' own behaviour and the class names found
// during earlier investigation, e.g. SofaScore's own SplitViewController/collapse-delegate code) as
// what decides their layout. Revisit only if testing shows .bounds alone is not enough.
#import <objc/runtime.h>
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
static NSSet<NSString *> *MABScreenCompatAllowlist(void) {
    static NSSet<NSString *> *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ set = [NSSet setWithArray:@[@"com.SofaScore.iOS", @"com.apple.reminders", @"com.apple.Preferences"]]; });   // expand here as more apps are confirmed
    return set;
}
static CGRect (*gOrigScreenBounds)(id, SEL);
static NSString *gAppBundlePath;
static __unsafe_unretained UIScreen *gMainScreen;   // (set once the app is running: asking for the main screen inside its own -bounds could re-enter its creation)
static volatile CGFloat gCompatW = 0, gCompatH = 0;   // last known window-scene size; 0 = not known yet (never override while 0)

// Pure pointer-arithmetic replacement for a per-call dladdr() lookup: the app's own __TEXT range is
// recorded ONCE, up front; from then on, telling a return address apart from UIKit's own code is one
// range comparison, no lock, no syscall, nothing dyld has to serialize with any other thread.
//   Confirmed live (real device testing) that enumerating ALL loaded images by path and matching
// against the app's own bundle path is NOT reliable on this OS/dyld combination: _dyld_get_image_name()
// returned "/usr/lib/libSystem.B.dylib" for every one of the first several hundred (of 934) indices
// checked, on a real launch, including index 0 — clearly not each image's real install name, a dyld3/4
// shared-cache-era quirk of the legacy enumeration API, not a bug in the matching logic itself (an
// earlier version here tried matching resolved-vs-unresolved "/private/var" path forms, which was a
// real, separate bug, but did not explain this). What IS a stable, documented dyld contract regardless
// of that: index 0 in this table is ALWAYS the main executable. This only covers the app's own main
// executable, not a separate embedded framework it might also ship — a real, accepted scope reduction,
// not a safety concern (a return address in an unrecognized embedded framework just falls through to
// "not app code" and the real screen size, i.e. the fix silently does less than it could, never more
// than it should); SofaScore's own layout code (its "SofascoreApp" Swift module, seen directly by class
// name during earlier investigation) is very likely the main executable itself, not a separate
// framework, for a typical single-target app — worth confirming if the fix turns out incomplete later.
static uintptr_t gAppTextStart, gAppTextEnd;
static void MABComputeAppImageRanges(void) {
    const struct mach_header_64 *mh = (const struct mach_header_64 *)_dyld_get_image_header(0);   // 0: always the main executable
    if (!mh) return;
    unsigned long size = 0;
    uint8_t *base = getsegmentdata(mh, "__TEXT", &size);
    if (!base || !size) return;
    gAppTextStart = (uintptr_t)base;
    gAppTextEnd = (uintptr_t)base + size;
}
static BOOL MABIsAppCode(void *caller) {
    uintptr_t ra = (uintptr_t)caller;
    return gAppTextStart && ra >= gAppTextStart && ra < gAppTextEnd;
}

// Kept live the same low-cost way the (separate, still-off) idiom experiment below already does:
// a light periodic poll on the main thread, never from inside the swizzled getter itself, so -bounds
// itself only ever reads two already-updated floats — no UIKit call in the swizzle at all.
static void MABCompatRefreshFromWindow(void) {
    if (![NSThread isMainThread]) return;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIWindow *found = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden || w.windowLevel != UIWindowLevelNormal) continue;
        found = w; break;
    }
#pragma clang diagnostic pop
    if (!found || !found.windowScene) return;
    CGRect b = found.windowScene.coordinateSpace.bounds;
    if (b.size.width <= 0 || b.size.height <= 0) return;
    gCompatW = b.size.width; gCompatH = b.size.height;
}
static CGRect MABCompatBounds(id self, SEL _cmd) {
    CGRect real = gOrigScreenBounds(self, _cmd);
    if (!gMainScreen || self != gMainScreen || gCompatW <= 0) return real;                          // not the main screen, or no window size known yet: untouched
    if (gCompatW >= real.size.width - 0.5 && gCompatH >= real.size.height - 0.5) return real;        // full screen (or as good as): untouched, exactly as today
    if (!MABIsAppCode(__builtin_return_address(0))) return real;                                     // UIKit's own internal use of -bounds: untouched
    return CGRectMake(0, 0, gCompatW, gCompatH);
}
static void MABInstallScreenCompat(void) {
    if (!gMainScreen) {
#if DEBUG
        MABLog(@"screen-compat: aborted, gMainScreen nil");
#endif
        return;
    }
    MABComputeAppImageRanges();
    if (!gAppTextStart) {
#if DEBUG
        MABLog(@"screen-compat: aborted, could not read the main executable's own __TEXT segment");
#endif
        return;   // could not find our own __TEXT range: refuse to guess, leave UIScreen untouched
    }
    MABCompatRefreshFromWindow();
    // (Phase 2b, 2026-09-24: cheaper. The window size is re-read on a 0.5 s timer that only runs while the app is active -- stopped in the
    // background, started again on becoming active -- and has 0.25 s tolerance so the system can coalesce its wakeups with others; plus an
    // immediate refresh on those transitions. SofaScore's "too many wakeups" reports (230/s) were sampled in SofaScore's own code, not here,
    // but a window app kept in the foreground behind others no longer wakes up for this at all.)
    static NSTimer *timer = nil;
    void (^start)(void) = ^{
        if (timer) return;
        MABCompatRefreshFromWindow();
        timer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *tm) { MABCompatRefreshFromWindow(); }];
        timer.tolerance = 0.25;
        [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
    };
    start();
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { start(); }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { [timer invalidate]; timer = nil; }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { MABCompatRefreshFromWindow(); }];
    Method m = class_getInstanceMethod([UIScreen class], @selector(bounds));
    if (!m) return;
    gOrigScreenBounds = (CGRect (*)(id, SEL))method_getImplementation(m);
    method_setImplementation(m, (IMP)MABCompatBounds);
#if DEBUG
    MABLog([NSString stringWithFormat:@"screen-compat: installed (__TEXT %#lx-%#lx)", (unsigned long)gAppTextStart, (unsigned long)gAppTextEnd]);
#endif
}
// Only even considered once the app has genuinely finished launching (not at %ctor/cold-launch time,
// which is when all three earlier attempts hung) — a further 1.5 s margin past "did become active" on
// top of that, since FrontBoard's own scene-geometry negotiation can still be settling for a moment
// after that notification fires. Note this means a COLD launch straight into an already-narrow window
// may show the wrong (uncollapsed) layout for its first second or two until this installs and the app
// next re-evaluates its layout (a resize, rotation, or trait-change callback) — the reported bug is
// about narrowing an already-open window, which is well past this delay by construction; a cold-launch-
// into-window case is a separate, lower-priority nuance worth confirming during testing, not solving
// blindly here.
// Safety valve, checked in BOTH debug and release builds (not gated by #if DEBUG): if this ever needs
// to be turned off on-device without a rebuild/reinstall — e.g. after a hang, once the app has been
// force-quit/rebooted back to responsive — leaving /tmp/macappbridge-screencompat-off present stops
// any FUTURE launch of an allowlisted app from installing the swizzle at all (existing rule elsewhere
// in this project: a flag file's mtime, not its removal, is what a sandboxed/mobile process can act
// on reliably — this one is only ever read, never written or deleted by the tweak itself).
static void MABScheduleScreenCompatInstall(void) {
    static BOOL scheduled = NO;   // NSNotificationCenter observers can fire more than once (e.g. background/foreground cycles); install exactly once
    if (scheduled) return;
    scheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MABInstallScreenCompat(); });
}
static void MABRegisterScreenCompat(void) {
    if (MSTestFlag("/tmp/macappbridge-screencompat-off")) return;
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (![MABScreenCompatAllowlist() containsObject:bundle]) return;   // not one of the known-broken apps: nothing installed, nothing touched, ever
    gAppBundlePath = [NSBundle mainBundle].bundlePath;
#if DEBUG
    MABLog([NSString stringWithFormat:@"screen-compat: MABRegisterScreenCompat entered, applicationState=%ld", (long)[UIApplication sharedApplication].applicationState]);
#endif
    // Confirmed live (real device testing): this %ctor's own dispatch_async to the main queue can lose the race against the app's own launch —
    // by the time it runs, UIApplicationDidBecomeActiveNotification may already have fired once, before this observer was even registered to
    // hear it, and NSNotificationCenter never replays a past notification to a new observer — so waiting on the notification ALONE silently
    // never installs anything for an app that never leaves the foreground again. Checking the CURRENT applicationState first covers exactly
    // that already-missed case; the observer stays registered too, as a fallback for the (also real) case where this runs before the app has
    // become active yet, and for any future background/foreground cycle.
    if ([UIApplication sharedApplication].applicationState == UIApplicationStateActive) MABScheduleScreenCompatInstall();
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        MABScheduleScreenCompatInstall();
    }];
}


// ============================================================================================
// SOFASCORE PHONE LAYOUT IN A NARROW WINDOW (com.SofaScore.iOS only).
//
// WHAT SOFASCORE DECIDES ITS LAYOUT ON (found 2026-09-24: a read-only probe inside SofaScore on the iPhone X, disassembly of
// SofascoreApp, and live tests on the M1): its own class method +[DeviceInfo isPad] (= UIDevice userInterfaceIdiom == pad). In
// -[TabViewController viewDidLoad] every tab gets its container from it, once: iPad -> a SofascoreApp.SplitViewController (list left,
// match right), iPhone -> a plain UINavigationController. ~40 other places ask it too (headers, ads, sizes). SofaScore never looks at
// the screen size or size classes for this, so an iPhone always shows the phone layout and an iPad always the split layout, whatever
// the window size.
//
// WHY NOT A LIVE SIZE-CLASS SWITCH (tried and tested on the M1 first): a compact size-class override on SofaScore's split views does
// collapse them to one column (it looks right), but SofaScore opens a match by pushing onto split.viewControllers[1] and silently does
// nothing when the split has only one column, so in that state tapping a match does nothing. The only state where everything works
// in a narrow window is the real phone layout, which SofaScore builds only at launch.
//
// FIX: +[DeviceInfo isPad] answers NO for the whole life of a SofaScore process that starts in a narrow window (scene narrower than
// 700 pt when SofaScore first asks with a known scene size, i.e. while it builds its tabs). The answer is decided once and never
// changes afterwards, so all of SofaScore's callers always agree (exactly like on an iPhone). A full-screen launch (or a wide window)
// is never touched and keeps the iPad layout. UIDevice/UITraitCollection are NOT changed: only SofaScore's own helper, so UIKit and
// every other library keep the real iPad idiom. Trade-off: the layout is chosen per launch; a phone-layout SofaScore later made wide
// or full screen keeps the phone layout (stretched, fully working) until it is relaunched, and an iPad-layout SofaScore made narrow
// keeps the split layout (as before this fix) until relaunched. The hook is installed in %ctor through the runtime only
// (objc_getClass/object_getClass + method_setImplementation, which never run +initialize), and nothing touches UIScreen there:
// messaging UIScreen that early deadlocks the launch in +[UIScreen initialize] (seen on the iPhone X; the likely cause of the old
// SofaScore launch hangs). Kill switch: /tmp/macappbridge-sofaphone-off (read at launch).
static BOOL (*gOrigSofaIsPad)(id, SEL);
static int gSofaPhone = -1;   // -1 not decided yet, 0 iPad layout, 1 phone layout (decided once per process)
static CGFloat MABSofaSceneWidth(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return 0;
    for (UIScene *s in app.connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]]) continue;
        CGFloat w = ((UIWindowScene *)s).coordinateSpace.bounds.size.width;
        if (w > 0) return w;
    }
    return 0;
}
// The window size SpringBoard (Mac Status Bar) publishes for this app BEFORE it launches it into a window (DMSendWindowSize: state =
// width << 32 | height, 0 = full screen). Needed because at launch the app's scene first appears at the full screen size and is only
// shrunk to the window a moment later, after SofaScore has already built its tabs.
static CGFloat MABSofaPublishedWidth(void) {
    uint32_t hash = 2166136261u;
    for (const char *c = "com.SofaScore.iOS"; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.wsize.%08x", hash);
    int token = 0; uint64_t state = 0;
    if (notify_register_check(name, &token) != NOTIFY_STATUS_OK) return 0;
    notify_get_state(token, &state); notify_cancel(token);
    return (CGFloat)(uint32_t)(state >> 32);
}
static BOOL MABSofaIsPad(id self, SEL _cmd) {
    BOOL real = gOrigSofaIsPad(self, _cmd);
    if (!real) return real;
    if (gSofaPhone < 0 && [NSThread isMainThread]) {
        static int calls = 0; calls++; (void)calls;   // (read by the debug log only)
        CGFloat pub = MABSofaPublishedWidth();
        CGFloat w = pub > 0 ? pub : MABSofaSceneWidth();   // published window width first; 0 there = full screen -> the scene's own size
#if DEBUG
        MABLog([NSString stringWithFormat:@"sofa-phone: published width %.0f, scene width %.0f", pub, MABSofaSceneWidth()]);
#endif
        if (w > 0) {
            gSofaPhone = w < 700 ? 1 : 0;
            // Tell SpringBoard (Mac Status Bar's quick relaunch) which layout this process was built with: state 1 = phone, 2 = iPad.
            // The token stays registered for the life of the process, so the state is readable until SofaScore quits (then it reads 0).
            static int layoutToken = 0;
            if (!layoutToken) notify_register_check("com.besiktasliseba.appbridge.sofalayout", &layoutToken);
            if (layoutToken) { notify_set_state(layoutToken, gSofaPhone ? 1 : 2); notify_post("com.besiktasliseba.appbridge.sofalayout"); }
#if DEBUG
            MABLog([NSString stringWithFormat:@"sofa-phone: decided at call %d, scene width %.0f -> %@", calls, w, gSofaPhone ? @"PHONE layout" : @"iPad layout"]);
#endif
        }
#if DEBUG
        else MABLog([NSString stringWithFormat:@"sofa-phone: call %d before any scene has a size (answered iPad)", calls]);
#endif
    }
    return gSofaPhone == 1 ? NO : real;
}
static void MABInstallSofaPhone(void) {   // called from %ctor: runtime calls only, no UIKit messaging
    if (MSTestFlag("/tmp/macappbridge-sofaphone-off")) return;
    if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.SofaScore.iOS"]) return;
    Class c = objc_getClass("DeviceInfo");
    Method m = c ? class_getInstanceMethod(object_getClass((id)c), @selector(isPad)) : NULL;   // class method: look it up on the metaclass
    if (!m) return;   // a SofaScore version without this helper: do nothing
    gOrigSofaIsPad = (BOOL (*)(id, SEL))method_getImplementation(m);
    method_setImplementation(m, (IMP)MABSofaIsPad);
}


// A universal app (it has an iPhone layout too) in a narrow window: its own code is told it runs on an iPhone, so it takes the phone navigation (a detail screen
// covers the list, like Settings) instead of an iPad layout the window is too small for. Only for the app's own code (not UIKit or other system code), only while the
// window's horizontal size class is compact, and only for apps that list the iPhone in UIDeviceFamily.
static NSInteger (*gOrigDeviceIdiom)(id, SEL);
static NSInteger (*gOrigTraitIdiom)(id, SEL);
static BOOL MABWindowCompact(void) {
    static BOOL cached = NO; static CFTimeInterval cachedAt = -10; static __thread BOOL busy;
    CFTimeInterval now = CACurrentMediaTime();
    if (!gMainScreen || busy || ![NSThread isMainThread] || now - cachedAt < 0.25) return cached;
    busy = YES; cachedAt = now; cached = NO;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden || w.windowLevel != UIWindowLevelNormal) continue;
        cached = w.traitCollection.horizontalSizeClass == UIUserInterfaceSizeClassCompact && w.bounds.size.width < 700;
        break;
    }
#pragma clang diagnostic pop
    busy = NO; return cached;
}
static BOOL MABCallerIsApp(void *caller) {
    Dl_info info;
    return dladdr(caller, &info) && info.dli_fname && gAppBundlePath.length && strncmp(info.dli_fname, gAppBundlePath.UTF8String, gAppBundlePath.length) == 0;
}
static NSInteger MABDeviceIdiom(id self, SEL _cmd) {
    NSInteger real = gOrigDeviceIdiom(self, _cmd);
    if (real != UIUserInterfaceIdiomPad || !MABCallerIsApp(__builtin_return_address(0))) return real;
    return MABWindowCompact() ? UIUserInterfaceIdiomPhone : real;
}
static NSInteger MABTraitIdiom(id self, SEL _cmd) {
    NSInteger real = gOrigTraitIdiom(self, _cmd);
    if (real != UIUserInterfaceIdiomPad || !MABCallerIsApp(__builtin_return_address(0))) return real;
    return MABWindowCompact() ? UIUserInterfaceIdiomPhone : real;
}
__attribute__((unused)) static void MABInstallIdiom(void) {
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle hasPrefix:@"com.apple."]) return;   // (system apps use size classes)
    NSArray *family = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"UIDeviceFamily"];
    if (![family containsObject:@1]) return;   // (an iPad-only app has no phone layout to fall back to)
    gAppBundlePath = [NSBundle mainBundle].bundlePath;
    Method m = class_getInstanceMethod([UIDevice class], @selector(userInterfaceIdiom));
    if (m) { gOrigDeviceIdiom = (NSInteger (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)MABDeviceIdiom); }
    m = class_getInstanceMethod([UITraitCollection class], @selector(userInterfaceIdiom));
    if (m) { gOrigTraitIdiom = (NSInteger (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)MABTraitIdiom); }
}

// ===== LNPopupController race guard (M1 pipeline 2026-09-24, Sileo "queue gets stuck in a window"; 1.8.8.1 B68: the designated present too) ========
// The guard itself: common/PopupGuard.h (present/dismiss of the library's popup bar one at a time per controller; why, and which present it takes).
#include "../common/PopupGuard.h"
static void MABInstallPopupGuard(void) {
    if (!NSClassFromString(@"LNPopupBar")) return;   // only apps that contain LNPopupController
    MSBDPopupGuardInstall([UIViewController class]);
}
// ===== Messages entry bar in a short window (M1 2026-09-27, "Send does nothing in a small Messages tile") =============================================
// Root cause (ChatKit, read from its code): the message bar's height is -[CKChatController _maxEntryViewHeight], which updateEntryViewHeightIncludingAppStrip:
// uses directly as the bar's frame height. Once the message has content it is
//     max(0, min(fits + kb, viewHeight - navigationBarInsets - _entryViewTopInsetPadding) - kb)
// with kb = +[UIKeyboard sizeForInterfaceOrientation:ignoreInputView:YES], the FULL-SCREEN software keyboard height. That assumes the whole keyboard lies
// inside the chat view, true for full screen / Split View / Slide Over (always full height), but not for a short window of ours: in a ~355 pt tile the
// result goes negative -> 0, so the bar gets a zero-height frame while its buttons are still drawn above it (laid out upward from the bottom edge). The
// render server routes touches by layer geometry, so taps on the drawn Send button fall through to the conversation (Return still works).
// Fix: only in a window shorter than the screen, and only when Messages' value is below the bar's own fitting height, redo the same formula with the part of
// the keyboard that is really inside this window: the input host (the bar's superview, UIKit's UIInputSetHostView at the bottom of the window) minus the
// bar itself (hardware keyboard: the 69 pt assistant row). The result is never smaller than Messages' own. Nothing else is touched: no layout is forced,
// Messages asks for this value on its own schedule, and the value does not depend on the bar's current height (no feedback loop).
static double (*oMABMaxEntryHeight)(id, SEL);
static double MABMessagesKeyboardFixedHeight(id self, double orig, NSString **why) {
    UIViewController *vc = [self isKindOfClass:[UIViewController class]] ? self : nil;
    UIView *view = vc.isViewLoaded ? vc.view : nil; UIWindow *win = view.window;
    if (!win || !win.screen) { if (why) *why = @"no window"; return orig; }
    CGFloat viewH = view.bounds.size.height;
    if (viewH >= win.screen.bounds.size.height - 1) { if (why) *why = @"full height"; return orig; }   // full screen, Split View, Slide Over: Apple's own case
    SEL sEntry = NSSelectorFromString(@"entryView"), sNav = NSSelectorFromString(@"navigationBarInsets"), sPad = NSSelectorFromString(@"_entryViewTopInsetPadding");
    if (![self respondsToSelector:sEntry] || ![self respondsToSelector:sNav] || ![self respondsToSelector:sPad]) { if (why) *why = @"no ChatKit selectors"; return orig; }
    UIView *entry = ((id (*)(id, SEL))objc_msgSend)(self, sEntry);
    UIView *host = entry.superview;
    if (![entry isKindOfClass:[UIView class]] || !host || ![NSStringFromClass([host class]) containsString:@"InputSetHost"]) { if (why) *why = @"bar not in the keyboard host"; return orig; }
    double fits = [entry sizeThatFits:CGSizeMake(entry.bounds.size.width, CGFLOAT_MAX)].height;
    if (orig >= fits - 0.5) { if (why) *why = @"not clamped"; return orig; }
    double avail = viewH - ((double (*)(id, SEL))objc_msgSend)(self, sNav) - ((double (*)(id, SEL))objc_msgSend)(self, sPad);
    double kbInside = MAX(0.0, host.bounds.size.height - entry.bounds.size.height);
    double fixed = MAX(0.0, MIN(fits, avail - kbInside));
    if (why) *why = [NSString stringWithFormat:@"fits %.1f avail %.1f kbInside %.1f -> %.1f", fits, avail, kbInside, fixed];
    return MAX(orig, fixed);
}
static double hMABMaxEntryHeight(id self, SEL _cmd) {
    double orig = oMABMaxEntryHeight(self, _cmd);
    if (![NSThread isMainThread] || MSTestFlag("/tmp/macappbridge-msgbar-off")) return orig;
    NSString *why = nil;
    double r = MABMessagesKeyboardFixedHeight(self, orig, &why);
#if DEBUG
    static int logged = 0;
    if (r != orig && logged < 60) { logged++; MABLog([NSString stringWithFormat:@"msgbar: _maxEntryViewHeight %.1f -> %.1f (%@)", orig, r, why]); }
#endif
    return r;
}
static void MABInstallMessagesBarFix(void) {
    Class c = NSClassFromString(@"CKChatController");   // ChatKit: Messages, and any app showing a Messages chat (the same bar, the same maths)
    SEL s = NSSelectorFromString(@"_maxEntryViewHeight");
    if (!c || !class_getInstanceMethod(c, s)) return;
    MSHookMessageEx(c, s, (IMP)hMABMaxEntryHeight, (IMP *)&oMABMaxEntryHeight);
}
// ===== Keyboard input host flow-layout negative/NaN size guard (GitHub #28) ========================================================================
// In a Stage Manager window with a hardware or minimized keyboard, UIInputSetHostView lays out synchronously during setInputView: while the compact
// windowed input assistant container still has zero or pill width. A UICollectionViewFlowLayout delegate inside UIInputSetHostView that subtracts
// fixed margins from collectionView.bounds.size returns a negative or NaN CGSize, tripping UICollectionViewFlowLayout's assertion in
// -_getSizingInfosWithExistingSizingDictionary:. Common rule and runtime guard: common/InputFlowGuard.h (only views inside UIInputSetHostView).
#include "../common/InputFlowGuard.h"
static BOOL MABInputFlowGuardEnabled(void) {
    return !MSTestFlag("/tmp/macappbridge-inputflowguard-off");
}
static void MABInstallInputFlowGuard(void) {
    if (MABInSpringBoard()) return;
    Class flow = objc_getClass("UICollectionViewFlowLayout");
    Class host = objc_getClass("UIInputSetHostView");
    if (!flow || !host) return;
    MSBDInputFlowGuardInstall(flow, host, [UIView class], MABInputFlowGuardEnabled);
}
// Tint Resize Handles: this app's accent colour for its window's resize grips (SpringBoard draws them). The tint of its visible navigation bar (the
// back button's colour) or else its key window's tint, resolved for the current light/dark look, published as notify state
// "com.besiktasliseba.appbridge.tint.<hash>" (bit 32 = valid, then 8-bit R G B A) -- when it becomes active, after launch, and every 4 s while active.
static UINavigationBar *MABVisibleNavBar(UIView *v, int depth) {
    if (depth > 9 || v.hidden || v.alpha < 0.01) return nil;
    if ([v isKindOfClass:[UINavigationBar class]] && v.window) return (UINavigationBar *)v;
    for (UIView *sv in v.subviews) { UINavigationBar *b = MABVisibleNavBar(sv, depth + 1); if (b) return b; }
    return nil;
}
static BOOL MABSceneWindowed(UIWindowScene *ws) {   // (a window of ours: the scene is smaller than the screen either way round)
    if (!ws) return NO;
    CGSize sc = ws.coordinateSpace.bounds.size, screen = ws.screen.bounds.size;
    return MIN(sc.width, sc.height) < MIN(screen.width, screen.height) - 1.0 || MAX(sc.width, sc.height) < MAX(screen.width, screen.height) - 1.0;
}
static void MABPublishTint(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app || app.applicationState != UIApplicationStateActive) return;
    {   // (nothing to do with the switch off, published by SpringBoard: 2 = off; or when the app is not in a window)
        static int sw = 0; uint64_t on = 0;
        if (!sw) notify_register_check("com.besiktasliseba.appbridge.tintgrips", &sw);
        if (sw) notify_get_state(sw, &on);
        if (on == 2) return;
        BOOL windowed = NO;
        for (UIScene *sc in app.connectedScenes) if ([sc isKindOfClass:[UIWindowScene class]] && sc.activationState == UISceneActivationStateForegroundActive && MABSceneWindowed((UIWindowScene *)sc)) windowed = YES;
        if (!windowed) return;
    }
    UIWindow *key = nil, *front = nil;   // (the key window, or else the app's front visible window: Spotify's main window is not "key")
    for (UIScene *sc in app.connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || sc.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (w.isKeyWindow) key = w;
            if (!w.hidden && w.alpha > 0.01 && w.windowLevel == UIWindowLevelNormal && w.rootViewController) front = w;
        }
    }
    if (!key) key = front;
#if DEBUG
    static int why = 0;
    if (!key && why++ < 3 && MSTestFlag("/tmp/macstatusbar-debug")) { NSMutableString *m = [NSMutableString stringWithString:@"tint: no window to read; scenes:"]; for (UIScene *sc in app.connectedScenes) [m appendFormat:@" %@ state %ld", NSStringFromClass([sc class]), (long)sc.activationState]; MABLog(m); }
#endif
    if (!key) return;
    UINavigationBar *bar = MABVisibleNavBar(key, 0);
    UIColor *c = [(bar ?: (UIView *)key).tintColor resolvedColorWithTraitCollection:key.traitCollection];
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) {   // (a colour in another space: matched to sRGB)
        CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGColorRef m = c.CGColor ? CGColorCreateCopyByMatchingToColorSpace(srgb, kCGRenderingIntentDefault, c.CGColor, NULL) : NULL;
        CGColorSpaceRelease(srgb);
        if (!m) return;
        const CGFloat *comp = CGColorGetComponents(m); size_t nc = CGColorGetNumberOfComponents(m);
        if (nc >= 3) { r = comp[0]; g = comp[1]; b = comp[2]; a = nc > 3 ? comp[3] : 1.0; } else if (nc >= 1) { r = g = b = comp[0]; a = nc > 1 ? comp[1] : 1.0; }
        CGColorRelease(m);
        if (nc < 1) return;
    }
    uint64_t st = (1ULL << 32) | ((uint64_t)lround(MAX(0, MIN(1, r)) * 255) << 24) | ((uint64_t)lround(MAX(0, MIN(1, g)) * 255) << 16) | ((uint64_t)lround(MAX(0, MIN(1, b)) * 255) << 8) | (uint64_t)lround(MAX(0, MIN(1, a)) * 255);
    static int token = 0; static uint64_t last = 0;
    if (!token) {
        NSString *bundle = [NSBundle mainBundle].bundleIdentifier; if (!bundle.length) return;
        uint32_t hash = 2166136261u;
        for (const char *ch = bundle.UTF8String; *ch; ch++) { hash ^= (uint8_t)*ch; hash *= 16777619u; }
        char name[80]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.tint.%08x", hash);
        if (notify_register_check(name, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    }
    if (st != last) { notify_set_state(token, st); last = st; }
}
// Reddit (M1, 27 Sep): on a size change of its window, its Home screen is told the SCREEN's size (1193 x 834 while the window was 591 x 355 -- the
// tab bar and navigation controller above it got the right size), so its page view lays the feed out for the screen and it comes up skewed. In a
// window, a size of (almost) the whole screen is replaced by the window scene's size before Reddit's Home screen uses it.
static void (*oMABRedditTransition)(id, SEL, CGSize, id);
static void hMABRedditTransition(id self, SEL _cmd, CGSize size, id coordinator) {
    UIViewController *vc = self;
    UIWindowScene *ws = vc.isViewLoaded ? vc.view.window.windowScene : nil;
    if (MABSceneWindowed(ws)) {   // (only the screen's own size is wrong: a real grow of the window -- a half to Fill Screen -- passes as it is)
        CGSize screen = ws.screen.bounds.size, scene = ws.coordinateSpace.bounds.size;
        BOOL screenSized = (size.width >= screen.width - 2.0 && size.height >= screen.height - 2.0) || (size.width >= screen.height - 2.0 && size.height >= screen.width - 2.0);
        if (screenSized && scene.width > 1.0) {
#if DEBUG
            MABLog([NSString stringWithFormat:@"reddit: %@ told the screen's size %@ in a %@ window scene: given the scene's size", NSStringFromClass([self class]), NSStringFromCGSize(size), NSStringFromCGSize(scene)]);
#endif
            size = scene;
        }
    }
    oMABRedditTransition(self, _cmd, size, coordinator);
}
static void MABInstallRedditFix(void) {
    if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.reddit.Reddit"]) return;
    Class c = NSClassFromString(@"HomeViewController");
    if (!c || ![c isSubclassOfClass:[UIViewController class]]) return;   // (missing or renamed in a Reddit update, or not a view controller: nothing)
    SEL sel = @selector(viewWillTransitionToSize:withTransitionCoordinator:);
    Method own = NULL; unsigned n = 0; Method *ms = class_copyMethodList(c, &n);   // (only its own implementation, not an inherited one)
    for (unsigned i = 0; i < n; i++) if (method_getName(ms[i]) == sel) own = ms[i];
    free(ms);
    if (!own) {   // (the NEAREST inherited implementation -- a Reddit base class may override UIViewController's -- is the one called on)
        Method inherited = class_getInstanceMethod(class_getSuperclass(c), sel);
        if (!inherited) return;
        class_addMethod(c, sel, method_getImplementation(inherited), method_getTypeEncoding(inherited));
    }
    MSHookMessageEx(c, sel, (IMP)hMABRedditTransition, (IMP *)&oMABRedditTransition);
}
static void MABStartTintReports(void) {
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![UIApplication sharedApplication]) return;
        // (the 4 s refresh only while the app is active -- MABPublishTint does nothing otherwise: it never stopped, so every app kept running in
        //  the background or behind a locked screen -- music, navigation, a call -- woke up for it every 4 s; battery drain F4)
        static NSTimer *t = nil;
        void (^start)(void) = ^{
            MABPublishTint();
            if (t) return;
            t = [NSTimer timerWithTimeInterval:4.0 repeats:YES block:^(NSTimer *timer) { MABPublishTint(); }];
            t.tolerance = 1.0;
            [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
        };
        void (^stop)(void) = ^{ [t invalidate]; t = nil; };
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter]; NSOperationQueue *mq = [NSOperationQueue mainQueue];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mq usingBlock:^(NSNotification *n) { start(); }];
        [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:mq usingBlock:^(NSNotification *n) { stop(); }];
        [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:mq usingBlock:^(NSNotification *n) { stop(); }];
        if ([UIApplication sharedApplication].applicationState == UIApplicationStateActive) start();
        for (int i = 1; i <= 3; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MABPublishTint(); });
    });
}
// ---- Finder drops: files handed to this app by SpringBoard's Finder (DMFDHandOver) -----------------------------------------------------------
// SpringBoard stages the files in this app's container (tmp/msb-drop/<token>/, only once they are dropped) and carries the descriptor inside the
// scene action (MSBDABChanFinderDrop, common/AppBridgeRoute.h): the drag's token, the SCENE (window) under the finger, and the files (names and
// types while the finger passes over; staged paths once dropped), with the point in that scene (x*4 bits 0-23, y*4 bits 24-47, kind bits 48-55:
// 6 over, 7 drop, 8 left). Here the files become real UIDragItems in a drop session of ours (the public UIDropSession protocol), and the app's
// UIDropInteraction at that point is asked and given the drop as UIKit would: canHandleSession -> sessionDidEnter -> sessionDidUpdate (its proposal
// decides the badge on the finger) -> performDrop -> the drop animation's completions -> concludeDrop / sessionDidEnd. Answers go back on the same
// action (kind 10 the proposal, kind 11 the result), with the drag's token.
// Only the named scene is searched: an app with several windows (Aerial keeps several Notes scenes in the foreground) once took a drop in a
// window nobody saw. Only kinds 6-8 are handled here, and nothing in this handler synthesizes touches.
#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)
#endif
#include "AppMenus.h"   // (the app's own menus in the menu bar, 1.8.5 item 3: what it offers, and a picked row performed)
#if DEBUG
#define MABDropLog(...) MABLog(__VA_ARGS__)
#else
#define MABDropLog(...) do { } while (0)
#endif
// Report back to SpringBoard: appended into the response of the scene action being handled (MABRouteSay, at the end of this file).
static void MABRouteSay(uint32_t kind, uint32_t value);
static NSDictionary *gMABDropDesc;   // (the descriptor carried by the active drop scene action, MABRouteAction)
static uint32_t gMABDropToken;   // (the token of the drag being dropped: in bits 12-23 of every answer)
static void MABDropReport(uint32_t kind, uint32_t value) { MABRouteSay(kind, (value & 0xFFF) | ((gMABDropToken & 0xFFF) << 12)); }
@interface MABDropSession : NSObject <UIDropSession>
@property (nonatomic, strong) NSArray<UIDragItem *> *items;
@property (nonatomic) CGPoint windowPoint;
@property (nonatomic, weak) UIWindow *window;
@property (nonatomic, strong) NSProgress *progress;
@property (nonatomic, copy) NSString *key;   // (token, ready: the same files keep the same session)
@end
@implementation MABDropSession
- (CGPoint)locationInView:(UIView *)view { return [view convertPoint:self.windowPoint fromView:self.window]; }
- (BOOL)allowsMoveOperation { return NO; }
- (BOOL)isRestrictedToDraggingApplication { return NO; }
- (BOOL)hasItemsConformingToTypeIdentifiers:(NSArray<NSString *> *)ids {
    for (UIDragItem *it in self.items) for (NSString *t in it.itemProvider.registeredTypeIdentifiers) for (NSString *want in ids) {
        if ([t isEqualToString:want]) return YES;
        Class U = NSClassFromString(@"UTType"); SEL mk = NSSelectorFromString(@"typeWithIdentifier:"), conf = NSSelectorFromString(@"conformsToType:");
        id a = U ? ((id (*)(id, SEL, id))objc_msgSend)(U, mk, t) : nil, b = U ? ((id (*)(id, SEL, id))objc_msgSend)(U, mk, want) : nil;
        if (a && b && ((BOOL (*)(id, SEL, id))objc_msgSend)(a, conf, b)) return YES;
    }
    return NO;
}
- (BOOL)canLoadObjectsOfClass:(Class<NSItemProviderReading>)c { for (UIDragItem *it in self.items) if ([it.itemProvider canLoadObjectOfClass:c]) return YES; return NO; }
- (id<UIDragSession>)localDragSession { return nil; }
- (UIDropSessionProgressIndicatorStyle)progressIndicatorStyle { return UIDropSessionProgressIndicatorStyleNone; }
- (void)setProgressIndicatorStyle:(UIDropSessionProgressIndicatorStyle)s {}
- (NSProgress *)loadObjectsOfClass:(Class<NSItemProviderReading>)c completion:(void (^)(NSArray<__kindof id<NSItemProviderReading>> *))completion {
    NSProgress *all = [NSProgress progressWithTotalUnitCount:self.items.count];
    NSMutableArray *out = [NSMutableArray array]; dispatch_group_t g = dispatch_group_create();
    for (UIDragItem *it in self.items) {
        if (![it.itemProvider canLoadObjectOfClass:c]) continue;
        dispatch_group_enter(g);
        NSProgress *p = [it.itemProvider loadObjectOfClass:c completionHandler:^(id o, NSError *e) { if (o) @synchronized (out) { [out addObject:o]; } dispatch_group_leave(g); }];
        if (p) [all addChild:p withPendingUnitCount:1];
    }
    dispatch_group_notify(g, dispatch_get_main_queue(), ^{ if (completion) completion(out); });
    return all;
}
// (anything else the app's drop code asks a UIKit session for: answered with nil / 0, logged in debug builds -- shows what a given app needs)
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return [super methodSignatureForSelector:sel] ?: [NSMethodSignature signatureWithObjCTypes:"@@:"]; }
- (void)forwardInvocation:(NSInvocation *)inv { MABDropLog([NSString stringWithFormat:@"tvdrop: the app asked the session for %@ (not implemented: nil)", NSStringFromSelector(inv.selector)]); id nilObj = nil; [inv setReturnValue:&nilObj]; }
@end
// The drop animation step of a real drop: UIKit calls dropInteraction:item:willAnimateDropWithAnimator: for every item and runs the animator's
// animations and completions before concludeDrop:. UITextDragAssistant finalises the text placeholder it inserted for a loading item in that
// completion (without it Notes kept an unfinished placeholder and crashed later laying out the note's preview in its list).
@interface MABDropAnimator : NSObject <UIDragAnimating>
@property (nonatomic, strong) NSMutableArray *animations, *completions;
@end
@implementation MABDropAnimator
- (instancetype)init { if ((self = [super init])) { _animations = [NSMutableArray array]; _completions = [NSMutableArray array]; } return self; }
- (void)addAnimations:(void (^)(void))a { if (a) [self.animations addObject:[a copy]]; }
- (void)addCompletion:(void (^)(UIViewAnimatingPosition))c { if (c) [self.completions addObject:[c copy]]; }
@end
// A scene's identifier as SpringBoard names it ("sceneID:<bundle id>-<UUID>" / "...-default").
static NSString *MABSceneIdent(UIScene *sc) {
    id v = nil;
    @try { v = [sc valueForKey:@"_sceneIdentifier"]; } @catch (id e) { v = nil; }
    if ([v isKindOfClass:[NSString class]]) return v;
    id fbs = nil; @try { fbs = [sc valueForKey:@"_FBSScene"]; } @catch (id e) { fbs = nil; }
    @try { v = [fbs valueForKey:@"identifier"]; } @catch (id e) { v = nil; }
    return [v isKindOfClass:[NSString class]] ? v : nil;
}
static UIWindowScene *MABDropScene(NSString *ident) {
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
        if ([sc isKindOfClass:[UIWindowScene class]] && [MABSceneIdent(sc) isEqualToString:ident]) return (UIWindowScene *)sc;
    return nil;
}
// The window at a point of one scene (the named one), front-most first. No scene named (an older sender): every scene on screen.
static UIWindow *MABDropWindowAt(UIWindowScene *only, CGPoint p, UIView **hitOut) {
    NSMutableArray<UIWindow *> *ws = [NSMutableArray array];
    if (only) [ws addObjectsFromArray:only.windows];
    else for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
        if ([sc isKindOfClass:[UIWindowScene class]] && sc.activationState != UISceneActivationStateBackground) [ws addObjectsFromArray:((UIWindowScene *)sc).windows];
    [ws sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame; }];
    for (UIWindow *w in ws) {
        if (w.hidden || w.alpha < 0.01 || !w.userInteractionEnabled) continue;
        CGPoint wp = [w convertPoint:p fromCoordinateSpace:w.windowScene.coordinateSpace];
        UIView *hit = [w hitTest:wp withEvent:nil];
        if (hit) { if (hitOut) *hitOut = hit; return w; }
    }
    return nil;
}
static MABDropSession *gMABDrop; static __weak UIDropInteraction *gMABDropTarget;
// The files as drag items: the staged file itself once dropped (ready); before that, only its name and type (nothing is staged while the finger
// passes over -- the app can see what it would get and propose, but not load it).
static BOOL MABDropReady(NSDictionary *d) { return d[@"ready"] ? [d[@"ready"] boolValue] : d[@"path"] != nil; }   // (a descriptor without "ready" -- the TV desktop's -- names a staged file)
static MABDropSession *MABDropSessionMake(NSDictionary *d) {
    BOOL ready = MABDropReady(d);
    NSArray *list = [d[@"items"] isKindOfClass:[NSArray class]] ? d[@"items"] : (d[@"path"] ? @[@{@"path": d[@"path"], @"name": d[@"name"] ?: [d[@"path"] lastPathComponent]}] : @[]);
    NSString *key = [NSString stringWithFormat:@"%@|%d|%@", d[@"token"], ready, d[@"path"]];
    if (gMABDrop && [gMABDrop.key isEqualToString:key]) return gMABDrop;
    NSMutableArray *items = [NSMutableArray array];
    NSString *tmp = NSTemporaryDirectory().stringByStandardizingPath;
    for (NSDictionary *e in list) {
        if (![e isKindOfClass:[NSDictionary class]]) continue;
        NSString *name = e[@"name"], *path = e[@"path"], *uti = e[@"uti"];
        // (every type SpringBoard names for it, its own first: an app's .ipa is com.apple.itunes.ipa and a zip archive too -- older senders name one)
        NSMutableArray<NSString *> *utis = [NSMutableArray array];
        for (id t in [e[@"utis"] isKindOfClass:[NSArray class]] ? e[@"utis"] : (uti ? @[uti] : @[])) if ([t isKindOfClass:[NSString class]] && [t length] && ![utis containsObject:t]) [utis addObject:t];
        NSItemProvider *ip = nil;
        if (path.length) {
            // (only a file staged inside this app's own tmp folder, and never a folder: SpringBoard zips folders)
            BOOL isDir = NO;
            if (![path.stringByStandardizingPath hasPrefix:tmp] || ![[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&isDir] || isDir) { MABDropLog([NSString stringWithFormat:@"tvdrop: staged file refused (%@)", path.lastPathComponent]); return nil; }
            NSURL *url = [NSURL fileURLWithPath:path];
            ip = [[NSItemProvider alloc] initWithContentsOfURL:url];
            // (also as each type SpringBoard named that the file's extension alone doesn't give here: an app's .ipa as com.apple.itunes.ipa -- Filza
            //  claims ".ipa" for a type of its own --, and as a zip named .ipa, which Files takes where it refuses both .ipa types (bare data) and
            //  names the file by, iPad 2 1.7.7; what the extension gives stays first)
            for (NSString *t in utis) if (ip && ![ip.registeredTypeIdentifiers containsObject:t])
                [ip registerFileRepresentationForTypeIdentifier:t fileOptions:0 visibility:NSItemProviderRepresentationVisibilityAll loadHandler:^NSProgress *(void (^c)(NSURL *, BOOL, NSError *)) { c(url, NO, nil); return nil; }];
        } else if (!ready && utis.count) {
            ip = [NSItemProvider new];
            for (NSString *t in utis) [ip registerFileRepresentationForTypeIdentifier:t fileOptions:0 visibility:NSItemProviderRepresentationVisibilityAll loadHandler:^NSProgress *(void (^c)(NSURL *, BOOL, NSError *)) {
                c(nil, NO, [NSError errorWithDomain:@"MacAppBridge" code:1 userInfo:@{NSLocalizedDescriptionKey: @"not dropped yet"}]); return nil; }];
        }
        if (!ip || !ip.registeredTypeIdentifiers.count) { MABDropLog([NSString stringWithFormat:@"tvdrop: no content type for %@: not offered", name]); return nil; }
        ip.suggestedName = [name stringByDeletingPathExtension];
        [items addObject:[[UIDragItem alloc] initWithItemProvider:ip]];
    }
    if (!items.count) return nil;
    MABDropSession *s = [MABDropSession new]; s.items = items; s.progress = [NSProgress progressWithTotalUnitCount:items.count]; s.key = key;
    MABDropLog([NSString stringWithFormat:@"tvdrop: session for %lu item(s), %@ (types %@)", (unsigned long)items.count, ready ? @"dropped" : @"passing over", [items.firstObject itemProvider].registeredTypeIdentifiers]);
    return s;
}
static void MABDropEnd(void) {
    UIDropInteraction *di = gMABDropTarget; id<UIDropInteractionDelegate> dd = di.delegate;
    if (di && gMABDrop) {
        @try { if ([dd respondsToSelector:@selector(dropInteraction:sessionDidExit:)]) [dd dropInteraction:di sessionDidExit:gMABDrop];
               if ([dd respondsToSelector:@selector(dropInteraction:sessionDidEnd:)]) [dd dropInteraction:di sessionDidEnd:gMABDrop]; } @catch (id e) {}
    }
    gMABDropTarget = nil;
}
static BOOL gMABDropTapped;   // (the text view under the drop was put into editing: the drop comes next)
static void MABDropAt(CGPoint scenePoint, int kind) {   // kind 6 over, 7 drop, 8 left / cancelled
    DM_FEATURE_MARK("appbridge-drop");
    if (kind == 8) { MABDropEnd(); gMABDrop = nil; gMABDropDesc = nil; return; }
    NSDictionary *d = [gMABDropDesc isKindOfClass:[NSDictionary class]] ? gMABDropDesc : nil;
    gMABDropToken = [d[@"token"] unsignedIntValue];
    if (!d) { MABDropLog(@"tvdrop: no descriptor"); MABDropReport(10, 0x100); if (kind == 7) MABDropReport(11, 0); return; }
    NSString *sceneId = [d[@"scene"] isKindOfClass:[NSString class]] ? d[@"scene"] : nil;
    UIWindowScene *only = nil;
    if (sceneId.length) {
        only = MABDropScene(sceneId);
        if (!only) {   // (the window SpringBoard saw under the finger is not one of ours now: nothing is dropped anywhere else)
            MABDropLog(@"tvdrop: the scene named is not connected here: not taken");
            MABDropEnd(); MABDropReport(10, 0x100); if (kind == 7) MABDropReport(11, 0); return;
        }
    }
    MABDropSession *s = MABDropSessionMake(d);
    if (!s) { MABDropReport(10, 0x100); if (kind == 7) MABDropReport(11, 0); return; }
    if (gMABDrop && s != gMABDrop) MABDropEnd();   // (new files -- the dropped ones after the passing-over ones: the target sees a new session)
    gMABDrop = s;
    UIView *hit = nil; UIWindow *w = MABDropWindowAt(only, scenePoint, &hit);
    if (!w) { MABDropEnd(); MABDropReport(10, 0x100); if (kind == 7) MABDropReport(11, 0); return; }
    s.window = w; s.windowPoint = [w convertPoint:scenePoint fromCoordinateSpace:w.windowScene.coordinateSpace];
    UIDropInteraction *target = nil;
    for (UIView *v = hit; v && !target; v = v.superview)
        for (id<UIInteraction> ia in v.interactions) {
            if (![ia isKindOfClass:[UIDropInteraction class]]) continue;
            UIDropInteraction *di = (UIDropInteraction *)ia; id<UIDropInteractionDelegate> dd = di.delegate;
            BOOL can = YES;
            @try { if ([dd respondsToSelector:@selector(dropInteraction:canHandleSession:)]) can = [dd dropInteraction:di canHandleSession:s]; } @catch (NSException *e) { can = NO; MABDropLog([NSString stringWithFormat:@"tvdrop: canHandle threw %@", e]); }
            if (can) { target = di; break; }
        }
    // (Share… with nothing that takes files right under the window's middle -- Files: an empty area over its item view --: the biggest view in the
    //  window that takes them, at a spot in it with no item under it (so nothing is dropped into a subfolder by chance))
    if (!target && [d[@"share"] boolValue]) {
#if DEBUG
        if (kind == 7) {   // (every drop target in the window, shown or not: what the choice below sees)
            NSMutableString *m = [NSMutableString stringWithString:@"tvdrop: share: drop targets:"]; NSMutableArray<UIView *> *all = [NSMutableArray arrayWithObject:w]; NSUInteger n = 0, k = 0;
            while (all.count && n++ < 6000 && k < 24) { UIView *v = all.firstObject; [all removeObjectAtIndex:0]; [all addObjectsFromArray:v.subviews];
                for (id<UIInteraction> ia in v.interactions) if ([ia isKindOfClass:[UIDropInteraction class]]) { UIDropInteraction *di = (UIDropInteraction *)ia; BOOL can = NO; k++;
                    @try { can = ![di.delegate respondsToSelector:@selector(dropInteraction:canHandleSession:)] || [di.delegate dropInteraction:di canHandleSession:s]; } @catch (NSException *e) {}
                    BOOL shown = YES; for (UIView *u = v; u; u = u.superview) if (u.hidden || u.alpha < 0.05) shown = NO;
                    [m appendFormat:@" %@%@ %@ can %d;", NSStringFromClass([v class]), shown ? @"" : @" (not shown)", NSStringFromCGRect([v convertRect:v.bounds toView:w]), can]; } }
            MABDropLog(m);
        }
#endif
        CGFloat bestArea = 0; NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w]; NSUInteger seen = 0;
        while (todo.count && seen++ < 4000) {
            UIView *v = todo.firstObject; [todo removeObjectAtIndex:0];
            if (v.hidden || v.alpha < 0.05) continue;
            // (never a one-line text field -- a search field, a form's field: a shared file is no text to type there. This holds for every Share,
            //  whatever the file and the app, on purpose: with nothing else in the window that takes it, the app didn't take the file (Share says so)
            //  rather than getting its URL as text. Found with an .ipa: Files' item view under the middle refused it, and its search field then took
            //  the file's URL as text, iPad 2 1.7.7. A drag's own drop point is the user's: not this fallback)
            BOOL field = [v isKindOfClass:[UITextField class]];
            for (id<UIInteraction> ia in v.interactions) {
                if (field || ![ia isKindOfClass:[UIDropInteraction class]]) continue;
                UIDropInteraction *di = (UIDropInteraction *)ia; BOOL can = NO;
                @try { can = ![di.delegate respondsToSelector:@selector(dropInteraction:canHandleSession:)] || [di.delegate dropInteraction:di canHandleSession:s]; } @catch (NSException *e) { can = NO; }
                CGRect r = CGRectIntersection([v convertRect:v.bounds toView:w], w.bounds);
                if (can && !CGRectIsNull(r) && r.size.width * r.size.height > bestArea) { bestArea = r.size.width * r.size.height; target = di; }
            }
            [todo addObjectsFromArray:v.subviews];
        }
        if (target) {
            UIView *tvw = target.view; CGRect vis = CGRectIntersection([tvw convertRect:tvw.bounds toView:w], w.bounds);
            CGPoint pt = CGPointMake(CGRectGetMidX(vis), CGRectGetMidY(vis));
            if ([tvw isKindOfClass:[UICollectionView class]]) {   // (an empty spot: from the bottom up, the first point with no item)
                UICollectionView *cv = (UICollectionView *)tvw; BOOL found = NO;
                for (CGFloat y = CGRectGetMaxY(vis) - 12.0; y > CGRectGetMinY(vis) && !found; y -= 24.0)
                    for (CGFloat x = CGRectGetMaxX(vis) - 12.0; x > CGRectGetMinX(vis) && !found; x -= 40.0)
                        if (![cv indexPathForItemAtPoint:[cv convertPoint:CGPointMake(x, y) fromView:w]]) { pt = CGPointMake(x, y); found = YES; }
            }
            s.windowPoint = pt;
            MABDropLog([NSString stringWithFormat:@"tvdrop: share: nothing under the middle -- %@ takes it", NSStringFromClass([tvw class])]);
        }
    }
    if (target != gMABDropTarget) {
        MABDropEnd();
        gMABDropTarget = target;
        @try { if (target && [target.delegate respondsToSelector:@selector(dropInteraction:sessionDidEnter:)]) [target.delegate dropInteraction:target sessionDidEnter:s]; } @catch (id e) {}
    }
    if (!target) {
#if DEBUG
        if (kind == 7) { NSMutableString *m = [NSMutableString stringWithString:@"tvdrop: no drop target here; under the point:"];   // (classes only)
            int n = 0; for (UIView *v = hit; v && n < 14; v = v.superview, n++) { [m appendFormat:@" %@", NSStringFromClass([v class])];
                for (id<UIInteraction> ia in v.interactions) if ([ia isKindOfClass:[UIDropInteraction class]]) [m appendFormat:@"[drop %@]", NSStringFromClass([(id)((UIDropInteraction *)ia).delegate class])]; }
            MABDropLog(m); }
#endif
        MABDropReport(10, 0x100 | 1); if (kind == 7) MABDropReport(11, 0); return;
    }
    // (Share… hands the files to the window, not to a point in it: into text they go where its typing is -- the cursor when the text is being
    //  edited, else the end -- not at the window's middle, which put a shared file mid-line in a note, iPad 2 30 Sep)
    if ([d[@"share"] boolValue] && [target.view conformsToProtocol:@protocol(UITextInput)]) {
        UIView<UITextInput> *ti = (UIView<UITextInput> *)target.view;
        UITextPosition *pos = (ti.isFirstResponder && ti.selectedTextRange) ? ti.selectedTextRange.end : ti.endOfDocument;
        CGRect cr = pos ? [ti caretRectForPosition:pos] : CGRectNull;
        if (!CGRectIsNull(cr) && !CGRectIsInfinite(cr) && isfinite(cr.origin.x) && isfinite(cr.origin.y)) {
            s.windowPoint = [w convertPoint:CGPointMake(CGRectGetMidX(cr), CGRectGetMidY(cr)) fromView:ti];
            static NSString *told; NSString *why = ti.isFirstResponder ? @"at the cursor" : @"at the end of the text";
            if (![told isEqualToString:why]) { told = why; MABDropLog([NSString stringWithFormat:@"tvdrop: share: %@", why]); }
        }
    }
    UIDropOperation op = UIDropOperationCopy;
    @try { if ([target.delegate respondsToSelector:@selector(dropInteraction:sessionDidUpdate:)]) op = [target.delegate dropInteraction:target sessionDidUpdate:s].operation; } @catch (NSException *e) { op = UIDropOperationForbidden; MABDropLog([NSString stringWithFormat:@"tvdrop: sessionDidUpdate threw %@", e]); }
    static long lastOp = -1; if (op != lastOp) { lastOp = op; MABDropLog([NSString stringWithFormat:@"tvdrop: %@ (delegate %@ on %@, %@) proposes %ld", kind == 7 ? @"drop" : @"over", NSStringFromClass([target.delegate class]), NSStringFromClass([target.view class]), only ? @"the named scene" : @"no scene named", (long)op]); }
    MABDropReport(10, (uint32_t)op);
    if (kind != 7) return;
    if (!MABDropReady(d)) { MABDropLog(@"tvdrop: a drop before the files were staged: not taken"); MABDropReport(11, 0); return; }
    // A text view not being edited takes the drop only on screen: the app (Notes) saves what is typed or dropped only while the note is being
    // edited, and a real drop puts it into editing first. Here too, the way UIKit does it for a tap: editable, first responder (the app's own
    // "did begin editing" runs -- Notes' editor then saves what arrives), the cursor at the drop point; then the drop. If the text view refuses
    // to become first responder, nothing is dropped into it.
    UIView *tv = target.view;
    if (!gMABDropTapped && [tv isKindOfClass:[UITextView class]] && !tv.isFirstResponder) {
        UITextView *t = (UITextView *)tv;
        if (!t.window || t.window.windowScene != w.windowScene || t.window.hidden) { MABDropReport(11, 0); return; }
        BOOL was = t.editable;
        if (!t.editable) t.editable = YES;
        BOOL first = [t becomeFirstResponder];
        MABDropLog([NSString stringWithFormat:@"tvdrop: the text view was not being edited: editable %d->%d, first responder %d", was, t.editable, first]);
        if (!first) { if (!was) t.editable = NO; MABDropEnd(); gMABDrop = nil; MABDropReport(11, 0); return; }
        UITextPosition *pos = [t closestPositionToPoint:[s locationInView:t]];
        if (pos) t.selectedTextRange = [t textRangeFromPosition:pos toPosition:pos];
        gMABDropTapped = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(250 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ MABDropAt(scenePoint, 7); gMABDropTapped = NO; });
        return;
    }
    BOOL done = NO;
    if (op >= UIDropOperationCopy) {
        id<UIDropInteractionDelegate> dd = target.delegate;
        @try {
#if DEBUG
            NSUInteger before = [tv isKindOfClass:[UITextView class]] ? ((UITextView *)tv).attributedText.length : NSNotFound;   // (did a text view change? only its LENGTH is logged, never its text)
#endif
            [dd dropInteraction:target performDrop:s]; done = YES;
#if DEBUG
            if (before != NSNotFound) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                MABDropLog([NSString stringWithFormat:@"tvdrop: %@ length %lu -> %lu after the drop (first responder %d, editable %d)", NSStringFromClass([tv class]), (unsigned long)before, (unsigned long)((UITextView *)tv).attributedText.length, tv.isFirstResponder, ((UITextView *)tv).editable]);
            });
#endif
            // (the rest of a real drop, in UIKit's order: a preview per item, the drop animation with its completions, then conclude)
            MABDropAnimator *an = [MABDropAnimator new];
            for (UIDragItem *it in s.items) {
                if ([dd respondsToSelector:@selector(dropInteraction:previewForDroppingItem:withDefault:)] && target.view.window) {
                    UIView *pv = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 44, 44)];
                    UIPreviewTarget *pt = [[UIPreviewTarget alloc] initWithContainer:target.view center:[s locationInView:target.view]];
                    UITargetedDragPreview *def = [[UITargetedDragPreview alloc] initWithView:pv parameters:[UIDragPreviewParameters new] target:pt];
                    (void)[dd dropInteraction:target previewForDroppingItem:it withDefault:def];
                }
                if ([dd respondsToSelector:@selector(dropInteraction:item:willAnimateDropWithAnimator:)]) [dd dropInteraction:target item:it willAnimateDropWithAnimator:an];
            }
            for (void (^a)(void) in an.animations) a();
            UIDropInteraction *tgt = target;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                @try {
                    for (void (^c)(UIViewAnimatingPosition) in an.completions) c(UIViewAnimatingPositionEnd);
                    if ([dd respondsToSelector:@selector(dropInteraction:concludeDrop:)]) [dd dropInteraction:tgt concludeDrop:s];
                    if ([dd respondsToSelector:@selector(dropInteraction:sessionDidEnd:)]) [dd dropInteraction:tgt sessionDidEnd:s];
                } @catch (NSException *e) { MABDropLog([NSString stringWithFormat:@"tvdrop: drop completion threw %@ (aborted)", e]); }
            });
        } @catch (NSException *e) { MABDropLog([NSString stringWithFormat:@"tvdrop: performDrop threw %@ (aborted)", e]); }
    }
    if (!done) { @try { if ([target.delegate respondsToSelector:@selector(dropInteraction:sessionDidEnd:)]) [target.delegate dropInteraction:target sessionDidEnd:s]; } @catch (id e) {} }
    gMABDropTarget = nil; gMABDrop = nil;
    MABDropLog([NSString stringWithFormat:@"tvdrop: drop %@", done ? @"performed" : @"not performed"]);
    MABDropReport(11, done ? 1 : 0);
}
static void MABRegisterFinderDrops(void) {   // (once: remove any leftover 1.8.9.4 drop plist in this app's tmp folder)
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    unlink([NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-drop.plist"].fileSystemRepresentation);
}
#include "../common/EditMenuRule.h"
#include <unistd.h>

// ---- On-demand Edit menu validation and action execution (asked ONLY when the user opens Edit or clicks an Edit item; zero per-tap/per-key cost) ----
static BOOL MABEditTargetExists(UIResponder *start, SEL sel) {
    if (!start || !sel) return NO;
    id t = nil;
    @try { t = [start targetForAction:sel withSender:nil]; } @catch (id e) { t = nil; }
    return t != nil;
}

static UIKeyCommand *MABResponderCmdKey(UIResponder *start, NSString *letter, id *targetOut) {
    if (targetOut) *targetOut = nil;
    if (!start || !letter.length) return nil;
    int depth = 0;
    for (UIResponder *x = start; x && depth < 64; x = x.nextResponder, depth++) {
        NSArray<UIKeyCommand *> *kcs = nil;
        @try { kcs = x.keyCommands; } @catch (id e) { kcs = nil; }
        for (UIKeyCommand *c in kcs) {
            if (![c isKindOfClass:[UIKeyCommand class]] || !c.action) continue;
            NSString *inp = nil;
            UIKeyModifierFlags mods = 0;
            @try { inp = c.input; mods = c.modifierFlags; } @catch (id e) { inp = nil; }
            if (!inp.length || ![[inp lowercaseString] isEqualToString:letter]) continue;
            if ((mods & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl)) != UIKeyModifierCommand) continue;
            id tgt = nil;
            @try { tgt = [start targetForAction:c.action withSender:c]; } @catch (id e) { tgt = nil; }
            if (tgt) {
                @try { if ([tgt respondsToSelector:@selector(validateCommand:)]) [tgt validateCommand:c]; } @catch (id e) {}
                if (!(c.attributes & (UIMenuElementAttributesDisabled | UIMenuElementAttributesHidden))) {
                    if (targetOut) *targetOut = tgt;
                    return c;
                }
            }
        }
    }
    return nil;
}

static UISearchBar *MABVisibleSearchBar(UIView *root, int *budget) {
    if (!root || root.hidden || root.alpha < 0.05 || *budget <= 0) return nil;
    (*budget)--;
    if ([root isKindOfClass:[UISearchBar class]] && root.userInteractionEnabled && root.bounds.size.width > 20.0) return (UISearchBar *)root;
    for (UIView *sub in root.subviews) {
        UISearchBar *sb = MABVisibleSearchBar(sub, budget);
        if (sb) return sb;
    }
    return nil;
}

static UISearchController *MABActiveSearchController(UIViewController *vc, int depth) {
    if (!vc || depth > 8) return nil;
    UISearchController *sc = nil;
    @try { sc = vc.navigationItem.searchController; } @catch (id e) { sc = nil; }
    if (sc) return sc;
    if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
        sc = MABActiveSearchController(vc.presentedViewController, depth + 1);
        if (sc) return sc;
    }
    for (UIViewController *c in vc.childViewControllers) {
        sc = MABActiveSearchController(c, depth + 1);
        if (sc) return sc;
    }
    return nil;
}

static UITextView *MABFindInteractionTextView(UIView *root, int *budget) {
    if (!root || root.hidden || root.alpha < 0.05 || *budget <= 0) return nil;
    (*budget)--;
    if ([root isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)root;
        SEL en = NSSelectorFromString(@"isFindInteractionEnabled");
        BOOL ok = NO;
        @try { ok = [tv respondsToSelector:en] && ((BOOL (*)(id, SEL))objc_msgSend)(tv, en); } @catch (id e) { ok = NO; }
        if (ok && tv.bounds.size.width > 60.0 && tv.bounds.size.height > 40.0) return tv;
    }
    for (UIView *sub in root.subviews) {
        UITextView *tv = MABFindInteractionTextView(sub, budget);
        if (tv) return tv;
    }
    return nil;
}

static void MABInspectTextInput(UIResponder *r, BOOL *isTI, BOOL *isStd, BOOL *isEd, BOOL *isSec, BOOL *hasSel, BOOL *hasTxt) {
    *isTI = NO; *isStd = NO; *isEd = NO; *isSec = NO; *hasSel = NO; *hasTxt = NO;
    if (!r) return;
    @try {
        if (![r conformsToProtocol:@protocol(UITextInput)]) return;
        if ([r isKindOfClass:[UIView class]]) {
            UIView *v = (UIView *)r;
            if (v.hidden || v.alpha < 0.01 || !v.userInteractionEnabled) return;
        }
        *isTI = YES;
        if ([r respondsToSelector:@selector(isSecureTextEntry)]) {
            *isSec = ((BOOL (*)(id, SEL))objc_msgSend)(r, @selector(isSecureTextEntry));
        }
        if ([r isKindOfClass:[UITextField class]]) {
            UITextField *tf = (UITextField *)r;
            *isStd = YES;
            *isEd = tf.isEnabled;
            *hasTxt = tf.text.length > 0;
        } else if ([r isKindOfClass:[UITextView class]]) {
            UITextView *tv = (UITextView *)r;
            *isStd = YES;
            *isEd = tv.isEditable;
            *hasTxt = tv.text.length > 0;
        } else {
            NSString *cls = NSStringFromClass([r class]) ?: @"";
            if ([cls hasPrefix:@"WK"]) {
                SEL req = NSSelectorFromString(@"_requiresKeyboardWhenFirstResponder");
                if ([r respondsToSelector:req]) *isEd = ((BOOL (*)(id, SEL))objc_msgSend)(r, req);
            } else if ([r respondsToSelector:@selector(isEditable)]) {
                *isEd = ((BOOL (*)(id, SEL))objc_msgSend)(r, @selector(isEditable));
            } else {
                *isEd = YES;
            }
            if ([r respondsToSelector:@selector(hasText)]) *hasTxt = ((BOOL (*)(id, SEL))objc_msgSend)(r, @selector(hasText));
        }
        id<UITextInput> ti = (id<UITextInput>)r;
        UITextRange *sel = [ti respondsToSelector:@selector(selectedTextRange)] ? ti.selectedTextRange : nil;
        if (sel && !sel.isEmpty) *hasSel = YES;
    } @catch (id e) {}
}

static uint32_t MABEditMaskNow(void) {
    @try {
        UIWindow *win = MABMenuKeyWindow();
        if (!win) return 0u;
        UIResponder *start = MABMenuStart(win);
        if (!start) return 0u;
        MSBDEditProbes p = {0};
        BOOL isTI = NO, isStd = NO, isEd = NO, isSec = NO, hasSel = NO, hasTxt = NO;
        MABInspectTextInput(start, &isTI, &isStd, &isEd, &isSec, &hasSel, &hasTxt);
        p.isTextInput = isTI; p.isStandardText = isStd; p.isEditable = isEd;
        p.isSecure = isSec; p.hasSelection = hasSel; p.hasText = hasTxt;
        int depth = 0;
        for (UIResponder *x = start; x && depth < 64; x = x.nextResponder, depth++) {
            NSUndoManager *um = nil;
            @try { um = x.undoManager; } @catch (id e) { um = nil; }
            if (um) {
                p.hasUndoManager = YES;
                @try { p.umCanUndo = um.canUndo; p.umCanRedo = um.canRedo; } @catch (id e) {}
                break;
            }
        }
        if (!p.hasUndoManager) {
            p.targetUndo = MABEditTargetExists(start, @selector(undo:));
            p.targetRedo = MABEditTargetExists(start, @selector(redo:));
        }
        if (!p.isStandardText) {
            if (!p.isSecure) {
                p.targetCut = MABEditTargetExists(start, @selector(cut:));
                p.targetCopy = MABEditTargetExists(start, @selector(copy:));
            }
            p.targetPaste = p.isEditable || MABEditTargetExists(start, @selector(paste:));
            p.targetSelectAll = p.hasText || MABEditTargetExists(start, @selector(selectAll:));
        }
        int sbBudget = 256, tvBudget = 256, symBudget = 256;
        p.hasFind = MABEditTargetExists(start, @selector(find:)) ||
                    MABEditTargetExists(start, @selector(useSelectionForFind:)) ||
                    MABEditTargetExists(start, NSSelectorFromString(@"presentFindNavigatorShowingReplace:")) ||
                    (MABResponderCmdKey(start, @"f", NULL) != nil) ||
                    (win.rootViewController && MABActiveSearchController(win.rootViewController, 0) != nil) ||
                    (MABVisibleSearchBar(win, &sbBudget) != nil) ||
                    (MABFindInteractionTextView(win, &tvBudget) != nil) ||
                    (MABFindSymbolViewBounded(win, @"magnifyingglass", 0, &symBudget) != nil);
        return MSBDEditMaskFromProbes(p);
    } @catch (id e) {
        return 0u;
    }
}

static BOOL MABPerformEditAction(NSString *cmdLetter, SEL sel) {
    @try {
        UIWindow *win = MABMenuKeyWindow();
        UIResponder *start = MABMenuStart(win);
        if (sel && start) {
            id tgt = nil;
            @try { tgt = [start targetForAction:sel withSender:nil]; } @catch (id e) { tgt = nil; }
            if (tgt) return [[UIApplication sharedApplication] sendAction:sel to:tgt from:nil forEvent:nil];
        }
        if (cmdLetter.length && start) {
            id cmdTgt = nil;
            UIKeyCommand *kc = MABResponderCmdKey(start, cmdLetter, &cmdTgt);
            if (kc && cmdTgt) return [[UIApplication sharedApplication] sendAction:kc.action to:cmdTgt from:kc forEvent:nil];
            UIMenu *root = MABMenuRoot();
            if (root) {
                NSMutableArray<MABMenuFound *> *found = [NSMutableArray array];
                NSInteger grp = 0;
                MABMenuWalk(root, nil, &grp, found, 0);
                for (MABMenuFound *f in found) {
                    if (![f.cmd isKindOfClass:[UIKeyCommand class]]) continue;
                    UIKeyCommand *mc = (UIKeyCommand *)f.cmd;
                    if (!mc.action || ![[mc.input lowercaseString] isEqualToString:cmdLetter]) continue;
                    if ((mc.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl)) != UIKeyModifierCommand) continue;
                    id mt = nil;
                    @try { mt = [start targetForAction:mc.action withSender:mc]; } @catch (id e) { mt = nil; }
                    if (mt) return [[UIApplication sharedApplication] sendAction:mc.action to:mt from:mc forEvent:nil];
                }
            }
        }
        if (sel) return [[UIApplication sharedApplication] sendAction:sel to:nil from:nil forEvent:nil];
    } @catch (id e) {}
    return NO;
}

static void MABPerformPaste(NSData *textData) {   // (textData: UTF-8 text sent inside the paste action; nil: standard paste:)
    NSString *s = textData.length && textData.length <= 256 * 1024 ? [[NSString alloc] initWithData:textData encoding:NSUTF8StringEncoding] : nil;
    if (s.length > 0) {
        @try {
            UIWindow *win = MABMenuKeyWindow();
            UIResponder *start = MABMenuStart(win);
            BOOL isTI = NO, isStd = NO, isEd = NO, isSec = NO, hasSel = NO, hasTxt = NO;
            MABInspectTextInput(start, &isTI, &isStd, &isEd, &isSec, &hasSel, &hasTxt);
            if (MSBDEditCanInsertStagedText(isTI, isEd, isSec)) {
                id<UITextInput> ti = (id<UITextInput>)start;
                UITextRange *sel = [ti respondsToSelector:@selector(selectedTextRange)] ? ti.selectedTextRange : nil;
                if (sel && !sel.isEmpty && [ti respondsToSelector:@selector(replaceRange:withText:)]) {
                    [ti replaceRange:sel withText:s];
                    return;
                }
                if ([ti respondsToSelector:@selector(insertText:)]) {
                    [ti insertText:s];
                    return;
                }
            }
        } @catch (id e) {}
    }
    MABPerformEditAction(@"v", @selector(paste:));
}

static id MABFindWordControl(UIView *v, int depth) {
    if (!v || v.hidden || v.alpha < 0.05 || depth > 14) return nil;
    NSString *lbl = nil;
    @try { if (v.isAccessibilityElement) lbl = v.accessibilityLabel; } @catch (id e) { lbl = nil; }
    if (lbl.length && MSBDEditLabelMatchesFind(lbl.UTF8String)) return v;
    @try {
        if ([v respondsToSelector:@selector(accessibilityElementCount)]) {
            NSInteger n = [v accessibilityElementCount];
            if (n != NSNotFound && n > 0 && n <= 64) {
                for (NSInteger i = 0; i < n; i++) {
                    id el = [v accessibilityElementAtIndex:i];
                    if (!el || [el isKindOfClass:[UIView class]]) continue;
                    NSString *elLbl = [el respondsToSelector:@selector(accessibilityLabel)] ? [el accessibilityLabel] : nil;
                    if (elLbl.length && MSBDEditLabelMatchesFind(elLbl.UTF8String)) return el;
                }
            }
        }
    } @catch (id e) {}
    for (UIView *sub in v.subviews) {
        id found = MABFindWordControl(sub, depth + 1);
        if (found) return found;
    }
    return nil;
}

static id MABFindWordBarButton(UIViewController *vc, int depth) {
    if (!vc || depth > 6) return nil;
    NSArray<UIBarButtonItem *> *all = [[vc.navigationItem.rightBarButtonItems ?: @[] arrayByAddingObjectsFromArray:vc.navigationItem.leftBarButtonItems ?: @[]] arrayByAddingObjectsFromArray:vc.toolbarItems ?: @[]];
    for (UIBarButtonItem *item in all) {
        NSString *lbl = nil;
        @try { lbl = item.accessibilityLabel; } @catch (id e) { lbl = nil; }
        if (lbl.length && MSBDEditLabelMatchesFind(lbl.UTF8String)) return item;
        if (item.customView) { id found = MABFindWordControl(item.customView, 0); if (found) return found; }
    }
    for (UIViewController *c in vc.childViewControllers) { id found = MABFindWordBarButton(c, depth + 1); if (found) return found; }
    if (vc.presentedViewController) { id found = MABFindWordBarButton(vc.presentedViewController, depth + 1); if (found) return found; }
    return nil;
}

static void MABPerformFind(void) {
    @try {
        if (MABPerformEditAction(@"f", @selector(find:))) return;
        UIWindow *win = MABMenuKeyWindow();
        UIResponder *start = MABMenuStart(win);
        SEL pfn = NSSelectorFromString(@"presentFindNavigatorShowingReplace:");
        if (MABEditTargetExists(start, pfn)) { [[UIApplication sharedApplication] sendAction:pfn to:nil from:nil forEvent:nil]; return; }
        if (win.rootViewController) {
            UISearchController *sc = MABActiveSearchController(win.rootViewController, 0);
            if (sc) { sc.active = YES; [sc.searchBar becomeFirstResponder]; return; }
        }
        int sbBudget = 256;
        UISearchBar *sb = win ? MABVisibleSearchBar(win, &sbBudget) : nil;
        if (sb) { [sb becomeFirstResponder]; return; }
        int tvBudget = 256;
        UITextView *tv = win ? MABFindInteractionTextView(win, &tvBudget) : nil;
        if (tv) {
            SEL fiSel = NSSelectorFromString(@"findInteraction");
            id fi = [tv respondsToSelector:fiSel] ? ((id (*)(id, SEL))objc_msgSend)(tv, fiSel) : nil;
            if ([fi respondsToSelector:pfn]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(fi, pfn, NO); return; }
        }
        if (MABTapSymbol(@"magnifyingglass")) return;
        if (win.rootViewController) {
            id barItem = MABFindWordBarButton(win.rootViewController, 0);
            if ([barItem isKindOfClass:[UIBarButtonItem class]]) { if (MABPerformBarItem(barItem)) return; }
            else if ([barItem isKindOfClass:[UIView class]]) { if (MABTapView(barItem)) return; }
        }
        id ctrl = win ? MABFindWordControl(win, 0) : nil;
        if ([ctrl isKindOfClass:[UIView class]]) { MABTapView(ctrl); return; }
        if (ctrl) MABAccessibilityTap(ctrl);
    } @catch (id e) {}
}

// Edit menu commands and state query (MSBDABChanUndo ... MSBDABChanEditAsk, MABRouteAction). Cut and Copy are skipped on secure text fields.
static void MABEditCutOrCopy(BOOL cut) {
    UIResponder *r = MABMenuStart(MABMenuKeyWindow());
    BOOL isTI = NO, isStd = NO, isEd = NO, isSec = NO, hasSel = NO, hasTxt = NO;
    MABInspectTextInput(r, &isTI, &isStd, &isEd, &isSec, &hasSel, &hasTxt);
    if (!isSec) MABPerformEditAction(cut ? @"x" : @"c", cut ? @selector(cut:) : @selector(copy:));
}
static uint64_t MABEditAnswer(uint64_t askWord) {
    uint32_t seq = MSBDEditAskSeq(askWord);
    if (!seq) seq = 1u;
    return MSBDEditStateWord(seq, getpid(), MABEditMaskNow());
}
static void MABRegisterEditBridge(void) {   // (once: remove any leftover 1.8.9.4 staged paste plist in this app's tmp folder)
    NSString *bundle = [NSBundle mainBundle].bundleIdentifier;
    if (!bundle.length || [bundle isEqualToString:@"com.apple.springboard"]) return;
    unlink([NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-paste.plist"].fileSystemRepresentation);
}

// ---- Scene-action receiver (common/AppBridgeRoute.h) ------------------------------------------------------------------------------------------
// UIKit delivers incoming scene actions to -[UIScene scene:didReceiveActions:fromTransitionContext:] on the main thread (iPadOS 15-18).
// Matching BSActions are handled and removed from the set before forwarding remaining actions to UIKit.
static id gMABReply; static NSMutableArray<NSNumber *> *gMABReplyReports; static int gMABReplyCloses;
static void MABReplyFlush(void) {
    id a = gMABReply; NSArray<NSNumber *> *r = gMABReplyReports;
    gMABReply = nil; gMABReplyReports = nil; gMABReplyCloses = 0;
    if (a) MSBDABRespond(a, r ?: @[], nil);
}
static void MABReplyBegin(id action, unsigned long channel, uint64_t word) {
    SEL can = sel_registerName("canSendResponse");
    if (![action respondsToSelector:can] || !((BOOL (*)(id, SEL))objc_msgSend)(action, can)) return;
    MABReplyFlush();
    gMABReply = action; gMABReplyReports = [NSMutableArray array]; gMABReplyCloses = MSBDABClosingReport(channel, word);
}
static void MABRouteSay(uint32_t kind, uint32_t value) {
    if (!gMABReply) return;
    [gMABReplyReports addObject:@(MSBDABReportWord(kind, value))];
    if (gMABReplyCloses && (int)kind == gMABReplyCloses) MABReplyFlush();
}
static BOOL MABAppProcess(void) {
    static int app = -1;
    if (app < 0) app = !MABInSpringBoard() && [[NSBundle mainBundle].bundlePath.pathExtension isEqualToString:@"app"];
    return app == 1;
}
static BOOL MABAppSceneRole(UIScene *sc) {
    NSString *role = nil;
    @try { role = sc.session.role; } @catch (NSException *e) { role = nil; }
    return [role isEqualToString:UIWindowSceneSessionRoleApplication] || [role hasPrefix:@"UIWindowSceneSessionRoleExternalDisplay"];
}
static void MABRouteAction(UIScene *scene, id action, unsigned long channel, uint64_t word, NSData *data) {
    if (!MSBDABAccept(channel, MABAppProcess(), MABAppSceneRole(scene), data.length)) {
#if DEBUG
        static int n = 0; if (n++ < 5) MABLog([NSString stringWithFormat:@"route: channel %lu refused", channel]);
#endif
        MSBDABRespond(action, @[], nil);
        return;
    }
    switch (channel) {
        case MSBDABChanResign: [[UIApplication sharedApplication] sendAction:@selector(resignFirstResponder) to:nil from:nil forEvent:nil]; break;
        case MSBDABChanShare: MABShareOrPrint(NO); break;
        case MSBDABChanPrint: MABShareOrPrint(YES); break;
        case MSBDABChanUpdates: if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.AppStore"]) MABStoreUpdates(); break;
        case MSBDABChanUndo: @try { [[UIApplication sharedApplication] sendAction:@selector(undo:) to:nil from:nil forEvent:nil]; } @catch (id e) {} break;
        case MSBDABChanRedo: @try { [[UIApplication sharedApplication] sendAction:@selector(redo:) to:nil from:nil forEvent:nil]; } @catch (id e) {} break;
        case MSBDABChanCut: MABEditCutOrCopy(YES); break;
        case MSBDABChanCopy: MABEditCutOrCopy(NO); break;
        case MSBDABChanPaste: MABPerformPaste(data); break;
        case MSBDABChanSelectAll: MABPerformEditAction(@"a", @selector(selectAll:)); break;
        case MSBDABChanFind: MABPerformFind(); break;
        case MSBDABChanEditAsk: MSBDABRespond(action, @[@(MABEditAnswer(word))], nil); break;
        case MSBDABChanMenusAsk: MSBDABRespond(action, @[], MABMenusAnswer()); break;
        case MSBDABChanMenuAct: MABMenuPerform(word); break;
        case MSBDABChanFinderDrop: {
            int kind = MSBDABDropKind(word);
            if (kind < MSBDABDropOver || kind > MSBDABDropLeft) { MSBDABRespond(action, @[], nil); break; }
            MABReplyBegin(action, channel, word);
            if (kind != MSBDABDropLeft) {
                id d = data.length ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:nil] : nil;
                gMABDropDesc = [d isKindOfClass:[NSDictionary class]] ? d : nil;
            }
            MABDropAt(CGPointMake(MSBDABDropX(word), MSBDABDropY(word)), kind);
            if (gMABReply == action && !(kind == MSBDABDrop && gMABDropTapped)) MABReplyFlush();
            break; }
        default: MSBDABRespond(action, @[], nil); break;
    }
    if (channel != MSBDABChanFinderDrop) MSBDABRespond(action, @[], nil);   // (acknowledge when a probe attached a reply handler)
}
static void (*oMABRouteActions)(id, SEL, id, id, id);
static void hMABRouteActions(UIScene *self, SEL _cmd, id fbs, NSSet *actions, id ctx) {
    NSSet *rest = actions;
    if ([NSThread isMainThread] && [actions isKindOfClass:[NSSet class]] && actions.count) {
        @try {
            NSMutableSet *left = nil;
            for (id a in actions.allObjects) {
                unsigned long channel = 0; uint64_t word = 0; NSData *data = nil;
                if (!MSBDABRead(a, &channel, &word, &data, NULL, NULL)) continue;
                if (!left) left = [actions mutableCopy];
                [left removeObject:a];
                @try { MABRouteAction(self, a, channel, word, data); }
                @catch (NSException *e) { if (gMABReply == a) MABReplyFlush(); else MSBDABRespond(a, @[], nil); }
            }
            if (left) rest = left;
        } @catch (NSException *e) {}
        if (!rest.count) return;
    }
    oMABRouteActions(self, _cmd, fbs, rest, ctx);
}
static void MABRouteStart(void) {
    if (!MABAppProcess()) return;
    static BOOL started; if (started) return; started = YES;
    Class sc = [UIScene class];
    SEL act = NSSelectorFromString(@"scene:didReceiveActions:fromTransitionContext:");
    if (class_getInstanceMethod(sc, act)) MSHookMessageEx(sc, act, (IMP)hMABRouteActions, (IMP *)&oMABRouteActions);
}

// ---- Keyboard Button in Status Bar: context menu under the moved button (iPadOS 15) ----
// When SpringBoard moves the hardware keyboard's small pill into the status bar, tapping its keyboard glyph still delivers the touch to
// UIRemoteKeyboardWindow in the active app, which opens _UIContextMenuContainerView above the pill's stock bottom-right place (clipped by
// the glyph mask and mapped above the top edge of the screen by the pill transform). While SpringBoard publishes an active moved-button
// anchor (common/KeyboardPillRule.h), the context menu arbiter places that menu directly under the moved button at 1.0x and tells
// SpringBoard the menu is open so the hosted keyboard window snaps to 1.0x unmasked (with only the stock bottom-right capsule masked out)
// until the menu closes or the app deactivates.
static const void *kMABPillMenuKey = &kMABPillMenuKey;
static int gMABPillPosTok = -1, gMABPillMenuTok = -1;
static BOOL gMABPillMenuPublished = NO;

static void MABPillMenuSetOpen(BOOL open) {
    if (gMABPillMenuTok == -1) {
        int tok = -1;
        if (notify_register_check(kMSBDKeyboardPillMenuNotify, &tok) == NOTIFY_STATUS_OK && tok != -1) gMABPillMenuTok = tok;
    }
    if (gMABPillMenuTok == -1) return;
    uint64_t want = open ? MSBDKeyboardPillMenuPack(true, (int)getpid()) : 0ULL;
    if (!open && !gMABPillMenuPublished) {
        uint64_t cur = 0;
        int curPid = 0;
        if (notify_get_state(gMABPillMenuTok, &cur) == NOTIFY_STATUS_OK && MSBDKeyboardPillMenuUnpack(cur, &curPid) && curPid == (int)getpid()) {
            notify_set_state(gMABPillMenuTok, 0ULL);
            notify_post(kMSBDKeyboardPillMenuNotify);
        }
        return;
    }
    if (open == gMABPillMenuPublished && !open) return;
    gMABPillMenuPublished = open;
    notify_set_state(gMABPillMenuTok, want);
    notify_post(kMSBDKeyboardPillMenuNotify);
}

static BOOL MABViewInsideInputHost(UIView *v) {
    for (UIView *cur = v; cur; cur = cur.superview) {
        NSString *cn = NSStringFromClass([cur class]);
        if ([cn isEqualToString:@"UIInputSetHostView"] || [cn isEqualToString:@"UIInputSetContainerView"] || [cn isEqualToString:@"UIRemoteKeyboardWindow"]) return YES;
    }
    return NO;
}

static BOOL MABContextMenuIsKeyboardPill(UIView *container, id input) {
    UIWindow *w = container.window ?: ([container isKindOfClass:[UIWindow class]] ? (UIWindow *)container : nil);
    if (!w) return NO;
    NSString *wc = NSStringFromClass([w class]);
    if ([wc isEqualToString:@"UIRemoteKeyboardWindow"]) return YES;
    if (![wc isEqualToString:@"UITextEffectsWindow"]) return NO;
    SEL spSel = NSSelectorFromString(@"sourcePreview");
    id preview = (input && [input respondsToSelector:spSel]) ? ((id (*)(id, SEL))objc_msgSend)(input, spSel) : nil;
    SEL viewSel = NSSelectorFromString(@"view"), targetSel = NSSelectorFromString(@"target"), contSel = NSSelectorFromString(@"container");
    UIView *pv = (preview && [preview respondsToSelector:viewSel]) ? ((id (*)(id, SEL))objc_msgSend)(preview, viewSel) : nil;
    if ([pv isKindOfClass:[UIView class]] && MABViewInsideInputHost(pv)) return YES;
    id tgt = (preview && [preview respondsToSelector:targetSel]) ? ((id (*)(id, SEL))objc_msgSend)(preview, targetSel) : nil;
    UIView *tc = (tgt && [tgt respondsToSelector:contSel]) ? ((id (*)(id, SEL))objc_msgSend)(tgt, contSel) : nil;
    return [tc isKindOfClass:[UIView class]] && MABViewInsideInputHost(tc);
}

static BOOL MABPillAdjustMenu(UIView *container, id input, CGRect *ioMenuFrame, CGPoint *outMenuAnchor) {
    if (![container isKindOfClass:[UIView class]] || !ioMenuFrame) return NO;
    if (!MABContextMenuIsKeyboardPill(container, input)) return NO;
    if (gMABPillPosTok == -1) {
        int tok = -1;
        if (notify_register_check(kMSBDKeyboardPillPosNotify, &tok) == NOTIFY_STATUS_OK && tok != -1) gMABPillPosTok = tok;
    }
    if (gMABPillPosTok == -1) return NO;
    uint64_t word = 0;
    if (notify_get_state(gMABPillPosTok, &word) != NOTIFY_STATUS_OK) return NO;
    long sbOrient = 0;
    double sx = 0.0, sy = 0.0;
    if (!MSBDKeyboardPillPosUnpack(word, &sbOrient, &sx, &sy)) return NO;
    CGRect cb = container.bounds;
    double ax = 0.0, ay = 0.0;
    if (!MSBDKeyboardPillMenuAnchor(sbOrient, sx, sy, cb.origin.x, cb.origin.y, cb.size.width, cb.size.height, &ax, &ay)) return NO;
    double mx = 0.0, my = 0.0, fracX = 0.5;
    if (!MSBDKeyboardPillMenuPlace(ioMenuFrame->size.width, ioMenuFrame->size.height, ax, ay, cb.origin.x, cb.origin.y, cb.size.width, cb.size.height, &mx, &my, &fracX)) return NO;
    *ioMenuFrame = CGRectMake(mx, my, ioMenuFrame->size.width, ioMenuFrame->size.height);
    if (outMenuAnchor) *outMenuAnchor = CGPointMake(fracX, 0.0);
    objc_setAssociatedObject(container, kMABPillMenuKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MABPillMenuSetOpen(YES);
    return YES;
}

static void MABPillContainerDidMove(UIView *container) {
    if (![objc_getAssociatedObject(container, kMABPillMenuKey) boolValue]) return;
    if (!container.window) {
        objc_setAssociatedObject(container, kMABPillMenuKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        MABPillMenuSetOpen(NO);
    }
}
// ---- END Keyboard Button in Status Bar ----

static BOOL MABPillEncIs(id obj, SEL sel, const char *enc) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}
static id (*oMABPillMenuLayout)(id, SEL, id);
static id hMABPillMenuLayout(id self, SEL _cmd, id input) {
    id out = oMABPillMenuLayout(self, _cmd, input);
    if (!out) return out;
    UIView *container = nil;
    @try { container = [self valueForKey:@"containerView"]; } @catch (id e) {}
    if (![container isKindOfClass:[UIView class]]) return out;
    SEL mfSel = NSSelectorFromString(@"menuFrame"), smfSel = NSSelectorFromString(@"setMenuFrame:");
    if (!MABPillEncIs(out, mfSel, "{CGRect={CGPoint=dd}{CGSize=dd}}16@0:8") || !MABPillEncIs(out, smfSel, "v48@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16")) return out;
    CGRect mf = ((CGRect (*)(id, SEL))objc_msgSend)(out, mfSel);
    CGPoint anchor = CGPointMake(0.5, 0.0);
    if (!MABPillAdjustMenu(container, input, &mf, &anchor)) return out;
    ((void (*)(id, SEL, CGRect))objc_msgSend)(out, smfSel, mf);
    SEL sapSel = NSSelectorFromString(@"setMenuAnchorPoint:");
    if (MABPillEncIs(out, sapSel, "v32@0:8{CGPoint=dd}16")) ((void (*)(id, SEL, CGPoint))objc_msgSend)(out, sapSel, anchor);
    return out;
}
static void (*oMABPillMenuDidMove)(id, SEL);
static void hMABPillMenuDidMove(UIView *self, SEL _cmd) {
    oMABPillMenuDidMove(self, _cmd);
    MABPillContainerDidMove(self);
}
static void MABInstallKeyboardPillMenu15(void) {
    if (MABInSpringBoard() || !MSBDKeyboardPillOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) return;
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;
    Class arb = objc_getClass("_UIContextMenuLayoutArbiter"), cont = objc_getClass("_UIContextMenuContainerView");
    SEL laySel = NSSelectorFromString(@"computedLayoutWithInput:"), dmSel = @selector(didMoveToWindow);
    Method layM = arb ? class_getInstanceMethod(arb, laySel) : NULL;
    Method dmM = cont ? class_getInstanceMethod(cont, dmSel) : NULL;
    const char *le = layM ? method_getTypeEncoding(layM) : NULL, *de = dmM ? method_getTypeEncoding(dmM) : NULL;
    if (!le || strcmp(le, "@24@0:8@16") != 0 || !de || strcmp(de, "v16@0:8") != 0) return;
    MSHookMessageEx(arb, laySel, (IMP)hMABPillMenuLayout, (IMP *)&oMABPillMenuLayout);
    MSHookMessageEx(cont, dmSel, (IMP)hMABPillMenuDidMove, (IMP *)&oMABPillMenuDidMove);
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        (void)n;
        MABPillMenuSetOpen(NO);
    }];
    [nc addObserverForName:UISceneWillDeactivateNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        (void)n;
        MABPillMenuSetOpen(NO);
    }];
}

%ctor {
    // MABInstallIdiom();   // (separate experiment, off: an iPhone idiom for universal apps in a compact window; not shown to help SofaScore)
#if DEBUG
    MABLog([NSString stringWithFormat:@"%%ctor fired, bundle=%@", [NSBundle mainBundle].bundleIdentifier]);
#endif
    // SpringBoard (1.8.9.3): none of the app-side hooks. MacAppBridge is there to publish the App Store's switch (below); its touch
    // hook kept a record of every touch there and told no one (MABTouched leaves SpringBoard out), its key hook asked notifyd at each Esc and could
    // never act (Esc Ends Typing needs a window smaller than its screen, and SpringBoard's scenes are their screens); the menus' keys and Custom
    // Shortcuts already left SpringBoard out.
    BOOL hooks = !MABInSpringBoard();
    if (hooks) %init;   // the touch hook above
#if DEBUG
    {   // (debug: /tmp/mab-launchwatch-<bundle id> exists: its window scene's size, orientation and size classes from the very start, every 0.1 s
        //  for 6 s, plus every size / trait callback -- Reddit's Home feed laid out for a portrait-shaped window at launch, M1 27 Sep)
        NSString *flag = [NSString stringWithFormat:@"/tmp/mab-launchwatch-%@", [NSBundle mainBundle].bundleIdentifier];   // (an existence check: apps may test it, not read it)
        if ([NSBundle mainBundle].bundleIdentifier.length && MSTestFlag(flag.UTF8String)) {
            MABInstallTraitTrace();
            CFTimeInterval t0 = CACurrentMediaTime();
            for (int i = 0; i <= 60; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                NSMutableString *m = [NSMutableString stringWithFormat:@"launchwatch t=%.2f:", CACurrentMediaTime() - t0];
                for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) if ([sc isKindOfClass:[UIWindowScene class]]) {
                    UIWindowScene *ws = (UIWindowScene *)sc;
                    [m appendFormat:@" scene %@ orient %ld state %ld h%ld v%ld", NSStringFromCGRect(ws.coordinateSpace.bounds), (long)ws.interfaceOrientation, (long)ws.activationState, (long)ws.traitCollection.horizontalSizeClass, (long)ws.traitCollection.verticalSizeClass];
                    for (UIWindow *w in ws.windows) if (w.rootViewController) [m appendFormat:@" | %@ %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)];
                }
                MABLog(m);
            });
        }
    }
#endif
    if (hooks) MABInstallEscEndsTyping();   // (Esc Ends Typing in Windows)
    MABStartTintReports();   // (Tint Resize Handles)
    MABInstallRedditFix();   // (Reddit's Home screen in a resized window)
    MABInstallSofaPhone();   // SofaScore only: its phone layout when it starts in a narrow window (runtime calls only, safe this early)
    if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.AppStore"] && MABStoreUpdatesTabOn()) %init(MABAppStoreTabs);
    if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"]) {   // (publishes the App Store switch for the App Store)
        MABPublishStoreUpdatesTab();
        int token = 0;
        notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &token, dispatch_get_main_queue(), ^(int t) { MABPublishStoreUpdatesTab(); });
    }
#if DEBUG
    MABInstallDebugHooks();   // a software keyboard on demand
#endif
    dispatch_async(dispatch_get_main_queue(), ^{
        // Confirmed on-device crash: the filter above (com.apple.UIKit) matches any process that merely LINKS UIKit, not only real apps —
        // runningboardd does, and is not one (it never calls UIApplicationMain), so +[UIScreen mainScreen] threw there, uncaught, taking the
        // whole daemon down in a crash loop (froze the device: runningboardd is load-bearing for every other process's lifecycle). checking
        // sharedApplication here, not synchronously at the top of %ctor, is deliberate — this dispatch_async has already yielded to the host
        // process's own run loop once by the time it runs, so a genuine app has had the chance to call UIApplicationMain and set it by now;
        // checking any earlier would incorrectly reject real apps too, which have not started up yet at dylib-load time.
#if DEBUG
        MABLog([NSString stringWithFormat:@"dispatch_async fired, sharedApplication=%@", [UIApplication sharedApplication]]);
#endif
        if (![UIApplication sharedApplication]) return;
        gMainScreen = [UIScreen mainScreen];
        if (oMABHandleKeyUIEvent) MABPublishMenuKeys();   // (the menus' keys can stay here: the key hook is in)
        if (oMABHandleKeyUIEvent && !MABInSpringBoard()) MABCSStart();   // (Custom Shortcuts in the app with the keyboard; SpringBoard has its own ways)
        MABRouteStart();   // (scene actions from SpringBoard, common/AppBridgeRoute.h)
#if DEBUG
        MABRegisterActions();   // (debug builds' test helpers only)
#endif
        MABRegisterMenus();   // (its own menus for the menu bar: AppMenus.h)
        MABRegisterEditBridge();
        MABInstallPopupGuard();   // apps with LNPopupController only (Sileo): popup bar present/dismiss one at a time
        MABInstallMessagesBarFix();   // ChatKit only (Messages): the message bar's height in a window shorter than the screen
        if (!MABInSpringBoard()) MABInstallInputFlowGuard();   // UIInputSetHostView only: flow layout negative/NaN size clamp (GitHub #28)
        MABRegisterScreenCompat();   // no-op for every app except the small allowlist (see above) — registers only, installs much later
        MABRegisterFinderDrops();   // files dropped on this app's window from Finder (SpringBoard), and Finder's Share: leftover descriptor removed
        MABInstallKeyboardPillMenu15();   // iPadOS 15 only: context menu under the moved status-bar keyboard button
#if DEBUG
        MABRegisterFocus();
#endif
    });
}
