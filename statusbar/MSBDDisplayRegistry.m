// MSBDDisplayRegistry.m -- the Display Registry & per-display layer module of MacStatusBarCore (Wave 2 M03):
// external display helpers and menu windows, DisplayPrefs.h (included), SceneLayer.h, MoreSpace.h,
// DisplaySettings.h, DisplaySpike.h (#if DEBUG), the external display notice, each display's own menu bar
// and the display in use. Mechanical move from StatusBar.x and those headers; no %ctor.
// (behaviour-preserving mechanical move from StatusBar.x, Wave 2 M03)
#define MSBD_DISP_MODULE_TU 1
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <stdio.h>
#include <unistd.h>
#include <sys/stat.h>
#include <mach/mach.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "SMWindowKey.h"
#include "../common/GuidedAccess.h"
#include "../common/PixelGrid.h"
#include "../common/FocusLock.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/AlertQueue.h"
#include "../common/SettingsRoot.h"
#pragma clang diagnostic pop
#import "MSBDCoreInternal.h"
#import "MSBDDisplayRegistryCore.h"
#import "MSBDDisplayRegistry.h"

// ---- the forward declarations StatusBar.x gave this code before it was moved ----
static NSString *DMDispKeyOfScreen(UIScreen *s);   // (the per-display layer, DisplayPrefs.h, included further down)
static NSArray<UIScreen *> *DMDispScreens(void);
static UIScreen *DMDispDesktopScreen(NSString *display, NSArray<UIScreen *> *screens);
static BOOL DMDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad);
static void DMDispReload(void);
static UIScreen *DMExternalScreenOf(UIView *v);   // (a view on an external display: its screen; below, with the external menu windows)
static int DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native);
static SBApplication *DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other);
static UIScreen *DMBarFrontTV(void);
static void DMBarFrontWhenActive(NSString *key, BOOL keys, dispatch_block_t action);
static void DMBarFrontLightTap(NSInteger which, NSString *key);
static void DMBarFrontInUseUser(id identity, NSString *why);
static void DMBarFrontInUseFollow(void);
static void DMBarFrontInUseBarAction(NSString *key);
static void DMBarFrontInUseKeysBack(NSString *acted, int left);
static id DMBarFrontInUseStage(id first, int *way);
static id DMBarFrontInUseIdentity(void);
static void DMBarFrontMinimize(NSString *key);
static BOOL DMBarFrontTVFills(UIScreen *tv);
static NSString *DMBarFrontsSig(void);
static void DMBarFrontForget(void);
static BOOL DMDispPanelEscape(NSSet<UIPress *> *presses);   // (DisplaySettings.h: Esc on the TV's Display Settings panel, 1.8.7)
static void DMDispPanelClose(NSString *why);   // (DisplaySettings.h: the TV's Display Settings panel closed, 1.8.7)
static BOOL DMBarFrontSkipped(void);
static MSBDInUseState gDMInUse;
static id gDMInUseOther;   // (the other display the state is about: its identity; nil with the iPad alone)

// ---- external displays ----
// iPadOS 16 with an extended display (TrollPad's external display option, or Apple's own Stage Manager display): SpringBoard gives the TV its own
// window scene with its own status bar, and our status bar is drawn there too (a copy in a window of that scene). Menus opened from that copy
// used to go into our menu window on the iPad (nothing showed on the TV). DMExternalScreenOf says whether a view lives on such a display: its
// window's scene is on a screen other than the iPad's own. iPadOS 15 and plain mirroring (the TV shows the iPad's own picture, no scene of its
// own) always answer nil, so nothing below changes there.
#include "DisplayPrefs.h"   // (1.8.7: the per-display settings layer -- the registry, the caches, the getters; the readers: tools/test-displayreaders.sh)
#include "DisplayPresentSay.h"   // (1.9.5: the word Settings' Displays row follows)
static UIScreen *DMExternalScreenOf(UIView *v) {
    if (!v || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return nil;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    if (!w) return nil;
    UIScreen *s = nil;
    @try { s = w.windowScene.screen ?: w.screen; } @catch (id e) { return nil; }
    UIScreen *main = [UIScreen mainScreen];
    return (s && main && s != main) ? s : nil;
}
// One menu window per external display's scene (made on the first menu opened there), the same kind of pass-through window as the iPad's
// (only our own catch-all takes touches, see DMMenuWindowHitTest) at the same level. Not turned: an external display has no interface rotation.
// Released when its display goes (the per-scene layer helper, SceneLayer.h DMSceneLayersRelease).
static NSMutableArray<UIWindow *> *gExtMenuWindows = nil;
static BOOL DMIsExtMenuHost(UIView *host) { return host && gExtMenuWindows && [gExtMenuWindows indexOfObjectIdenticalTo:(UIWindow *)host] != NSNotFound; }
// (1.8.7: our menus at the size of the bar they hang from -- gDMMenuSize, near the top: a bar item's display, or a menu host's)
static void DMMenuSizeTakeScreen(UIScreen *tv) {
    gDMMenuScreen = tv;
    gDMMenuSize = tv ? DMTVBarSizeNow() : -1;
}
static void DMMenuSizeTake(UIView *barItem) { DMMenuSizeTakeScreen(barItem ? DMExternalScreenOf(barItem) : nil); }
static void DMMenuSizeTakeHost(UIView *host) { DMMenuSizeTakeScreen(DMIsExtMenuHost(host) ? DMExternalScreenOf(host) : nil); }
static BOOL DMExtMenuVisible(void) { for (UIWindow *w in gExtMenuWindows) if (!w.hidden) return YES; return NO; }
static void DMHideExtMenuWindows(void) { for (UIWindow *w in gExtMenuWindows) if (!w.hidden) w.hidden = YES; }
static BOOL gExtNoticeForce = NO;   // (debug trigger extnotice_show: the external display notice now, whatever the conditions; DMCheckExtDisplayNotice)

// ==== SECTION: SceneLayer.h ====
// SceneLayer.h -- the per-scene layer helper (MacStatusBar&Dock 1.8.7 commit 9; plans/design-1.8.7-displays.md section 6). Included by StatusBar.x.
// One kind of window for our UI on another display: a pass-through window of ours in SpringBoard's window scene on that display, one per scene and
// role, made on first use and let go when its display or scene goes (UIScreenDidDisconnectNotification, UISceneDidDisconnectNotification, and
// again once UIKit has let the scene go). Grown out of the external display's menu window (1.8.4, DMExtMenuWindowFor), which is its first role and
// keeps its behaviour: the same class (MSBExtMenuWindow), level, hit test and log lines. 1.8.7's other roles: the TV's auto-hide strip (commit 10),
// the TV's Display Settings panel and the TV's Mac Switcher layer (later commits). The native windows' layer per display is 1.8.8's step.
//  - "a display's screen" is the screen of SpringBoard's window scene on it (the shell UI one, S1 reading: the first non-main UIScreen of the TV has
//    no scene), so a layer is asked for by that scene, or by a screen whose scene is looked up among the connected window scenes;
//  - a role's kind: its class (made once, a UIWindow subclass with that hit test and, when given, the escape gesture), its log tag, and what to do
//    before its windows go (the menu: a menu open there closes).
#ifndef SCENE_LAYER_KIND_DEFINED
#define SCENE_LAYER_KIND_DEFINED 1
typedef struct {
    const char *cls;   // (the window class, made once: a UIWindow subclass)
    IMP hitTest;       // (-hitTest:withEvent:, "@@:{CGPoint=dd}@": what of the window takes events; nil there passes them through)
    IMP axEscape;      // (-accessibilityPerformEscape, "B@:", or NULL)
    const char *tag;   // (its log lines: "[<tag>] ...")
} DMSceneLayerKind;
#endif

static NSMutableDictionary<NSString *, NSMutableArray<UIWindow *> *> *gDMSceneLayers;   // role -> its windows, one per scene
static NSMutableDictionary<NSString *, void (^)(NSArray<UIWindow *> *)> *gDMSceneLayerGone;   // role -> what to do before its windows go
static NSMutableDictionary<NSString *, NSString *> *gDMSceneLayerTags;

// The windows of a role (the same array while the helper lives: a role's own list, e.g. gExtMenuWindows, can hold it).
static NSMutableArray<UIWindow *> *DMSceneLayersOf(NSString *role) {
    if (!gDMSceneLayers) gDMSceneLayers = [NSMutableDictionary dictionary];
    NSMutableArray *a = gDMSceneLayers[role];
    if (!a) gDMSceneLayers[role] = a = [NSMutableArray array];
    return a;
}
// A role's windows whose scene or screen went (or is `what`, the screen or scene a note named; nil: only those already gone) are let go, after its
// own "gone" step.
static void DMSceneLayersRelease(id what, NSString *why) {
    for (NSString *role in [gDMSceneLayers.allKeys copy]) {
        NSMutableArray<UIWindow *> *list = gDMSceneLayers[role];
        if (!list.count) continue;
        NSMutableArray *gone = [NSMutableArray array];
        for (UIWindow *w in list) {
            UIWindowScene *sc = nil; UIScreen *scr = nil;
            @try { sc = w.windowScene; scr = sc.screen; } @catch (id e) {}
            if (!sc || !scr || (what && (what == sc || what == scr))) [gone addObject:w];
        }
        if (!gone.count) continue;
        void (^before)(NSArray<UIWindow *> *) = gDMSceneLayerGone[role];
        if (before) before(gone);
        for (UIWindow *w in gone) { w.hidden = YES; [list removeObjectIdenticalTo:w]; }
        DMSnapInvalidate();
        NSString *tag = gDMSceneLayerTags[role] ?: @"scenelayer";
        if ([role isEqualToString:@"menu"]) DMLog([NSString stringWithFormat:@"[%@] %lu external menu window(s) released (%@)", tag, (unsigned long)gone.count, why]);
        else DMLog([NSString stringWithFormat:@"[%@] %lu %@ window(s) released (%@)", tag, (unsigned long)gone.count, role, why]);
    }
}
// SpringBoard's window scene on a screen (nil for none: a screen with no scene of its own, or the iPad's when asked for another display).
static UIWindowScene *DMSceneLayerSceneOf(UIScreen *screen) {
    if (!screen) return nil;
    @try {
        for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
            if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen == screen) return (UIWindowScene *)sc;
    } @catch (NSException *e) {}
    return nil;
}
// The window of `role` in `scene` (made the first time, hidden, clear, at `level`); nil on the iPad's own screen, which has its own windows.
static UIWindow *DMSceneLayerInScene(UIWindowScene *scene, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *)) {
    if (![scene isKindOfClass:[UIWindowScene class]] || !role.length || !kind.cls || !kind.hitTest) return nil;
    UIScreen *scr = nil; @try { scr = scene.screen; } @catch (id e) {}
    if (!scr || scr == [UIScreen mainScreen]) return nil;
    static BOOL observing = NO;
    if (!observing) {
        // (registered once, the first time a layer is asked for: without one nothing is observed. Its own flag, not "no list yet": every role's
        // owner asks for its list first (DMSceneLayersOf: gExtMenuWindows, the strip), which makes the helper's dictionary, and keyed on that the observers
        // were never added -- a TV menu stayed open with its keys and focus after an unplug, its window kept; review of 1.8.7 commit 9)
        observing = YES;
        for (NSString *n in @[UIScreenDidDisconnectNotification, UISceneDidDisconnectNotification])
            [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
                id what = note.object; NSString *why = note.name;
                DMSceneLayersRelease(what, why);
                dispatch_async(dispatch_get_main_queue(), ^{ DMSceneLayersRelease(nil, why); });   // (again once UIKit has let the scene go)
            }];
    }
    NSMutableArray<UIWindow *> *list = DMSceneLayersOf(role);
    if (!gDMSceneLayerGone) gDMSceneLayerGone = [NSMutableDictionary dictionary];
    if (!gDMSceneLayerTags) gDMSceneLayerTags = [NSMutableDictionary dictionary];
    if (gone && !gDMSceneLayerGone[role]) gDMSceneLayerGone[role] = [gone copy];
    NSString *tag = kind.tag ? @(kind.tag) : @"scenelayer";
    gDMSceneLayerTags[role] = tag;
    DMSceneLayersRelease(nil, [role isEqualToString:@"menu"] ? @"checked before a menu" : [NSString stringWithFormat:@"checked before the %@", role]);
    for (UIWindow *w in list) if (w.windowScene == scene) return w;
    UIWindow *w = nil;
    @try {
        Class sub = objc_getClass(kind.cls);
        if (!sub) {
            sub = objc_allocateClassPair([UIWindow class], kind.cls, 0);
            if (!sub) return nil;
            class_addMethod(sub, @selector(hitTest:withEvent:), kind.hitTest, "@@:{CGPoint=dd}@");
            if (kind.axEscape) class_addMethod(sub, @selector(accessibilityPerformEscape), kind.axEscape, "B@:");
            objc_registerClassPair(sub);
        }
        w = [(UIWindow *)[sub alloc] initWithWindowScene:scene];
        w.windowLevel = level;
        w.backgroundColor = [UIColor clearColor];
        w.hidden = YES;
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[%@] exception %@", tag, e]); return nil; }
    if (!w) return nil;
    [list addObject:w];
    DMSnapInvalidate();
    if ([role isEqualToString:@"menu"])
        DMLog([NSString stringWithFormat:@"[%@] menu window made for the external display (scene %@, screen %@, window %@)", tag, NSStringFromClass([scene class]), NSStringFromCGRect(scene.screen.bounds), NSStringFromCGRect(w.bounds)]);
    else DMLog([NSString stringWithFormat:@"[%@] %@ window made for the external display (screen %@, window %@, level %.1f)", tag, role, NSStringFromCGRect(scene.screen.bounds), NSStringFromCGRect(w.bounds), level]);
    return w;
}
// The same by a display's screen: its scene looked up (never a screen with no scene: S1).
__attribute__((unused)) static UIWindow *DMSceneLayer(UIScreen *screen, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *)) {
    return DMSceneLayerInScene(DMSceneLayerSceneOf(screen), role, level, kind, gone);
}
// Is this view one of a role's windows?
__attribute__((unused)) static BOOL DMSceneLayerIs(UIView *v, NSString *role) {
    NSArray *list = gDMSceneLayers[role];
    return v && list && [list indexOfObjectIdenticalTo:(UIWindow *)v] != NSNotFound;
}
// ==== END SECTION: SceneLayer.h ====

// A question after a display changed (its resolution, its rotation), on the iPad's screen: the display itself may be dark or unreadable then. Two buttons and
// a line for the time that is left; nil: nowhere to show it now.
// (677: put away with the screen, the question came back over the Lock Screen half a second later and took the keys from the passcode. It is shown again once
//  somebody can answer it; its time runs on, and with no answer the change goes back)
// (nor over Control Center, the App Switcher, Spotlight or a Guided Access session, which put it away: it was back every second, with the keys, 701)
MSBD_INTERNAL BOOL MSBDWin_DMSpotlightShown(void);   // (MSBDWindowCore.x)
static BOOL DMKeepCardMayShow(void) { return DMScreenOnAndUnlocked() && !DMCoverSheetShown() && !DMControlCenterActive() && !DMSwitcherVisible() && !MSBDWin_DMSpotlightShown() && !MSBDGuidedAccessActive(); }
static UIControl *DMKeepCard(NSString *question, UILabel **line, void (^answer)(BOOL keep)) {
    UIView *host = DMMenuHost();
    if (!host) return nil;
    UIControl *o = DMMakeOverlay(host, 0.25);
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 300, 130)];
    card.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    card.backgroundColor = [UIColor systemBackgroundColor]; card.layer.cornerRadius = 12; card.layer.cornerCurve = kCACornerCurveContinuous;
    card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(16, 14, 268, 22)];
    t.text = question; t.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold]; t.textAlignment = NSTextAlignmentCenter;
    [card addSubview:t];
    UILabel *count = [[UILabel alloc] initWithFrame:CGRectMake(16, 40, 268, 20)];
    count.font = [UIFont systemFontOfSize:12]; count.textColor = [UIColor secondaryLabelColor]; count.textAlignment = NSTextAlignmentCenter;
    [card addSubview:count];
    NSArray *titles = @[@"Revert", @"Keep"];
    for (int i = 0; i < 2; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(16 + i * 140, 76, 128, 36);
        [b setTitle:titles[i] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:15 weight:i ? UIFontWeightSemibold : UIFontWeightRegular];
        BOOL keep = i == 1;
        [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { answer(keep); }] forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:b];
    }
    [o addSubview:card];
    *line = count;
    return o;
}

// ==== SECTION: MoreSpace.h ====
// MoreSpace.h -- More Space: a display's scale, as iPadOS offers it (MacStatusBar&Dock 1.8.7 commit 13; plans/design-1.8.7-displays.md sections 4
// and 8). Included by StatusBar.x before DisplaySettings.h. The rules are plain C (common/DisplayScale.h, tools/test-displayscale.c).
//  - Apple's own call, no hooks: SpringBoard's external display service (SBSExternalDisplayService, what Settings' own display page uses) lists each
//    connected display's scales and the one in use; they are written into the display's info in the registry (scales, scaleNow, scaleNames, overscan),
//    read when SpringBoard starts, when a display connects and after a change. Only a scale iPadOS lists is ever made (SpringBoardServices asserts on
//    any other: S2, 11 Nov). The A12Z's 4K TV and the iPad 2's 1080p TV list one: no Resolution row there, the code below only reads.
//  - A choice (the Display menu, the Display Settings window, Settings' page by a request key the page writes) is set through the same service, then
//    kept or reverted: a question on the iPad's screen (the display that changed may go dark or reconnect while it changes) that reverts by itself
//    after 15 s. Before the change SpringBoard keeps what it was ("<display>/disp/scalePending" = {old, new, at}); a start within 2 min of a change
//    never kept or reverted sets the old one back; the record goes when the change is kept or reverted, or after 60 s.
//  - Its own switch (displayScale in the displays domain, the crash guard's target): off, or Display Settings off, nothing here runs but the start's
//    revert of a change never kept.
//  - Review fixes: one client of Apple's service per call, kept by its own answer (a shared one, let go by whichever answer came first, could lose a
//    pending set or revert); the set's completion takes no parameters (their shape was never read: no display here lists two scales) and the outcome
//    is read back from the display's scale in use; the start's revert keeps its record until it is taken (or nothing is left to take back, or the
//    2 minutes are over), trying again when a display connects; the question closes only its own card and comes back if another menu took its place.
#include "../common/DisplayScale.h"
#if MSBD_EXT15
#include "../common/TVRotation.h"
#include "../common/TVDesktopScale.h"   // (the iPadOS 15 desktop's sizes: DMDispMenuOpenExt15)
#endif

static BOOL DMMoreSpaceOn(void) { return MSBDDispStoreScaleOn(MSBDDispStoreAll()); }
// SpringBoard's connected displays' infos (SBSConnectedDisplayInfo), on the main queue, with the client that asked. One client of Apple's service per
// call: its completion holds it until the answer (never a shared one that another call's answer could let go). The call shape-checked; this getter's
// answer (an array, then an error) was read on 16.7.7 and 18.5.
static void DMMoreSpaceInfos(void (^done)(NSArray *infos, id client)) {
    Class K = objc_getClass("SBSExternalDisplayService");
    SEL g = sel_registerName("getConnectedDisplayInfoWithCompletionHandler:");
    id client = nil;
    if (K) { @try { client = [K new]; } @catch (NSException *e) {} }
    Method m = client ? class_getInstanceMethod(object_getClass(client), g) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8@?16") != 0) { DMLog(@"[morespace] no SBSExternalDisplayService -getConnectedDisplayInfoWithCompletionHandler: as expected: no scales read"); done(@[], nil); return; }
    @try {
        ((void (*)(id, SEL, id))objc_msgSend)(client, g, ^(NSArray *infos, id err) {
            NSArray *list = [infos isKindOfClass:[NSArray class]] ? [infos copy] : @[];
            dispatch_async(dispatch_get_main_queue(), ^{ done(list, client); });   // (the client lives until here: this block holds it)
        });
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[morespace] asking the displays: %@", e.reason]); done(@[], nil); }
}
// SBSDisplayModeSettings for a listed scale (nil when the class or its initializer is not of the read shape, or the scale is not listed).
static id DMMoreSpaceMake(unsigned long long mask, int scale, long long overscan) {
    if (!MSBDDispScaleIsListed(mask, scale)) return nil;
    Class SC = objc_getClass("SBSDisplayModeSettings");
    SEL init = sel_registerName("initWithScale:overscanCompensation:");
    Method im = SC ? class_getInstanceMethod(SC, init) : NULL;
    if (!im || strcmp(method_getTypeEncoding(im) ?: "", "@32@0:8Q16q24") != 0) return nil;
    @try { return ((id (*)(id, SEL, unsigned long long, long long))objc_msgSend)([SC alloc], init, (unsigned long long)scale, overscan); }
    @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[morespace] scale %d refused by SpringBoardServices: %@", scale, e.reason]); return nil; }
}
// A listed display's key: its identifier is the id it has now; a display relinked to a remembered one is that one (B4, DisplayPrefs.h DMDispRelinkedTo).
static NSString *DMMoreSpaceKeyOf(id info) {
    NSString *ident = MSBDDispStr(MSBDDispGet(info, "identifier"));
    char key[96];
    return ident && MSBDDispKeyFrom(0, ident.UTF8String, NULL, key, sizeof key) == kMSBDDispKeyId ? DMDispRelinkedTo(@(key)) : nil;
}
static id DMMoreSpaceInfoOf(NSArray *infos, NSString *display) {
    for (id i in infos) if ([DMMoreSpaceKeyOf(i) isEqualToString:display]) return i;
    return nil;
}
// What iPadOS offers each connected display, into its info (only what was read; written when it changed).
static void DMMoreSpaceRead(NSString *why) {
    if (!DMMoreSpaceOn()) return;
    static int again;   // (looks asked for because a display was not in the registry yet)
    DMMoreSpaceInfos(^(NSArray *infos, id client) {
        CFStringRef dom = CFSTR(MSBD_DISP_DOMAIN);
        NSDictionary *all = MSBDDispStoreAll();
        BOOL wrote = NO, missing = NO;
        for (id i in infos) {
            NSString *d = DMMoreSpaceKeyOf(i);
            NSDictionary *old = MSBDDispStoreInfo(all, d);
            if (d && !old) missing = YES;   // (a display the registry has not written yet: nobody read again, and it had no Resolution row until it was plugged in once more, 691)
            if (!d || !old) continue;
            unsigned long long mask = DMDispGetUnsigned(i, "supportedScales");
            id st = MSBDDispGet(i, "displayModeSettings");
            long long ov = (long long)DMDispGetUnsigned(st, "overscanCompensation");
            int now = (int)DMDispGetUnsigned(st, "scale");
            char name[32];
            NSMutableDictionary *info = [old mutableCopy], *names = [NSMutableDictionary dictionary];
            info[@"scales"] = @(mask); info[@"scaleNow"] = @(now);
            NSString *desc = MSBDDispStr(MSBDDispGet(st, "description"));
            if (desc && MSBDDispScaleFieldName(desc.UTF8String, "overscan", name, sizeof name)) info[@"overscan"] = @(name);
            int listed[MSBD_DISP_SCALE_MAX];
            int n = MSBDDispScaleListed(mask, listed, MSBD_DISP_SCALE_MAX);
            for (int k = 0; k < n && n >= 2; k++) {   // (Apple's names, only for a choice; only listed scales are made)
                NSString *dsc = MSBDDispStr(MSBDDispGet(DMMoreSpaceMake(mask, listed[k], ov), "description"));
                if (dsc && MSBDDispScaleFieldName(dsc.UTF8String, "scale", name, sizeof name)) names[[NSString stringWithFormat:@"%d", listed[k]]] = @(name);
            }
            if (names.count) info[@"scaleNames"] = names; else [info removeObjectForKey:@"scaleNames"];
            if ([info isEqualToDictionary:old]) continue;
            CFPreferencesSetValue((__bridge CFStringRef)[d stringByAppendingString:@MSBD_DISP_INFO_SUFFIX], (__bridge CFPropertyListRef)info, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            wrote = YES;
            DMLog([NSString stringWithFormat:@"[morespace] %@ (%@): scales %llu (%d listed%@), in use %d, overscan %@", d, why, mask, n, n >= 2 ? @": a Resolution row" : @": no row", now, info[@"overscan"] ?: @"?"]);
        }
        if (wrote) { CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); notify_post(MSBD_DISP_NOTIFY); }
        if (!missing) again = 0;
        else if (again++ < 3) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceRead(@"a new display"); });
    });
}
// (A display's choices for the menu, the window and Settings' page: common/DisplayRowStore.h MSBDDispStoreScaleChoices.)
static void DMMoreSpacePending(NSString *display, NSDictionary *record) {   // (nil: the record goes)
    MSBDDispStoreWrite(display, "disp", MSBD_DISP_SCALE_PENDING_KEY, record, NO, nil);
}
// The record goes only while it is still the one made at `at` (a newer change keeps its own).
static BOOL DMMoreSpaceDropRecord(NSString *display, long at) {
    char flat[MSBD_DISP_FLAT_MAX + 1];
    NSDictionary *rec = display && MSBDDispFlatKey(flat, sizeof flat, display.UTF8String, "disp", MSBD_DISP_SCALE_PENDING_KEY) ? MSBDDispStoreAll()[@(flat)] : nil;
    if (![rec isKindOfClass:[NSDictionary class]] || [rec[@"at"] longValue] != at) return NO;
    DMMoreSpacePending(display, nil);
    return YES;
}
// A set's outcome, on the main queue: took (the display reads the scale asked for, or could not be read: DisplayScale.h MSBDDispScaleSetTook), listed
// (the display was in SpringBoard's info), its scales, and its scale in use before the set (or now, when no set was made).
typedef void (^DMMoreSpaceThen)(BOOL took, BOOL listed, unsigned long long mask, int was);
// The scale in use read back after a set's answer (a new client each read): a display not listed yet (it may reconnect after a scale change) is read
// again 1.5 s later, up to three reads.
static void DMMoreSpaceReadBack(NSString *display, int want, int was, int tries, DMMoreSpaceThen then) {
    DMMoreSpaceInfos(^(NSArray *infos, id client) {
        id info = DMMoreSpaceInfoOf(infos, display);
        if (!info && tries < 2) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceReadBack(display, want, was, tries + 1, then); });
            return;
        }
        unsigned long long mask = DMDispGetUnsigned(info, "supportedScales");
        int now = (int)DMDispGetUnsigned(MSBDDispGet(info, "displayModeSettings"), "scale");
        BOOL took = MSBDDispScaleSetTook(info != nil, now, want);
        DMLog([NSString stringWithFormat:@"[morespace] %@: scale %d asked, read back %@", display, want, info ? [NSString stringWithFormat:@"%d in use%@", now, took ? @"" : @" (not taken)"] : @"never (the display not listed: taken as done)"]);
        if (then) then(took, info != nil, mask, was);
        DMMoreSpaceRead(@"after a change");
    });
}
// Sets a scale through Apple's service (it must be listed and not in use), with the client that answered the info: the set's completion holds it until
// it is called. That completion is taken as "answered" only and takes no parameters: their shape was never read (no display here lists two scales,
// so the call never ran; calling a block with more arguments than it takes is harmless on arm64), so nothing of Apple's answer is kept or printed.
// Whether the scale took is read back (DMMoreSpaceReadBack). `then` on the main queue.
static void DMMoreSpaceApply(NSString *display, int want, BOOL record, DMMoreSpaceThen then) {
    DMMoreSpaceInfos(^(NSArray *infos, id client) {
        id info = DMMoreSpaceInfoOf(infos, display);
        unsigned long long mask = DMDispGetUnsigned(info, "supportedScales");
        id st = MSBDDispGet(info, "displayModeSettings");
        int cur = (int)DMDispGetUnsigned(st, "scale");
        long long ov = (long long)DMDispGetUnsigned(st, "overscanCompensation");
        NSString *ident = MSBDDispStr(MSBDDispGet(info, "identifier"));
        id settings = MSBDDispScaleCanSet(mask, cur, want) ? DMMoreSpaceMake(mask, want, ov) : nil;
        SEL set = sel_registerName("setSettings:forDisplay:options:completionHandler:");
        Method m = client ? class_getInstanceMethod(object_getClass(client), set) : NULL;
        if (!settings || !ident || !m || strcmp(method_getTypeEncoding(m) ?: "", "v48@0:8@16@24Q32@?40") != 0) {
            DMLog([NSString stringWithFormat:@"[morespace] %@: scale %d not set (%@listed %llu, in use %d, setter %s)", display, want, info ? @"" : @"the display not listed; ", mask, cur, m ? "as read" : "missing"]);
            if (then) then(NO, info != nil, mask, cur); return;
        }
        long at = (long)time(NULL);
        if (record) {
            DMMoreSpacePending(display, @{ @"old": @(cur), @"new": @(want), @"at": @(at) });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_DISP_SCALE_DROP_AFTER * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (still unresolved after 60 s, SpringBoard running: dropped)
                if (MSBDDispScaleDropNow((long)time(NULL), at) && DMMoreSpaceDropRecord(display, at)) DMLog([NSString stringWithFormat:@"[morespace] %@: the change's record dropped (60 s)", display]);
            });
        }
        DMLog([NSString stringWithFormat:@"[morespace] %@: scale %d -> %d asked", display, cur, want]);
        id keep = client;
        void (^answered)(void) = ^{   // (no parameters: see above)
            dispatch_async(dispatch_get_main_queue(), ^{
                (void)keep;   // (the client kept until its answer)
                DMLog([NSString stringWithFormat:@"[morespace] %@: scale %d answered", display, want]);
                DMMoreSpaceReadBack(display, want, cur, 0, then);
            });
        };
        @try {
            ((void (*)(id, SEL, id, id, unsigned long long, id))objc_msgSend)(client, set, settings, ident, 0ULL, answered);
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[morespace] %@: the set refused: %@", display, e.reason]); if (record) DMMoreSpaceDropRecord(display, at); if (then) then(NO, YES, mask, cur); }
    });
}
// Keep or revert, on the iPad's screen: reverts by itself after 15 s. The question closes only its own card (a menu or dialog opened over it since stays
// open), and comes back once nothing else is open if another one took its place; the time keeps running.
static NSTimer *gDMMoreSpaceTimer;
static __weak UIView *gDMMoreSpaceQuestion;   // (the question's own overlay while it shows)
static NSMutableDictionary<NSString *, NSDictionary *> *gDMMoreSpaceStartReverts;   // (below)
static BOOL DMMoreSpaceThere(NSString *display) {   // (by the key it is remembered under, as every caller names it: a display known again under another id of its own was "gone" after 5 s, and its new resolution with it, DISP-1)
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen] && [DMDispKeyOfScreen(s) isEqualToString:display]) return YES;
    return NO;
}
static void DMMoreSpaceAsk(NSString *display, int old) {
    __block BOOL answered = NO;
    long asked = (long)time(NULL);
    void (^finish)(BOOL) = ^(BOOL keep) {
        if (answered) return;
        answered = YES;
        [gDMMoreSpaceTimer invalidate]; gDMMoreSpaceTimer = nil;
        UIView *q = gDMMoreSpaceQuestion;
        gDMMoreSpaceQuestion = nil;
        if (q && gOverlay == q) DMCloseOverlay();   // (only its own card)
        DMLog([NSString stringWithFormat:@"[morespace] %@: %@", display, keep ? @"kept" : @"reverted"]);
        char flat[MSBD_DISP_FLAT_MAX + 1];
        NSDictionary *rec = MSBDDispFlatKey(flat, sizeof flat, display.UTF8String, "disp", MSBD_DISP_SCALE_PENDING_KEY) ? MSBDDispStoreAll()[@(flat)] : nil;
        long at = [rec isKindOfClass:[NSDictionary class]] ? [rec[@"at"] longValue] : 0;
        if (keep) { if (at) DMMoreSpaceDropRecord(display, at); return; }
        DMMoreSpaceApply(display, old, NO, ^(BOOL took, BOOL listed, unsigned long long mask, int was) {   // (not taken back: the record stays for its 60 s, and a crash meanwhile reverts at the start)
            if (at && MSBDDispScaleRevertDone(took, listed, mask, was, old)) DMMoreSpaceDropRecord(display, at);
            // (unplugged, as one does with a picture that does not come: taken back when it is plugged in again, whenever that is. It came back in the
            //  resolution nobody had kept, 691)
            else if (!listed) {
                if (!gDMMoreSpaceStartReverts) gDMMoreSpaceStartReverts = [NSMutableDictionary dictionary];
                gDMMoreSpaceStartReverts[display] = @{ @"old": @(old), @"at": @(at), @"gone": @YES };
            }
        });
    };
    __block __weak UILabel *wc = nil;
    void (^show)(void) = ^{
        if (!DMKeepCardMayShow()) return;   // (locked while the display was still changing: the first question too waits for the unlock, 681)
        UILabel *count = nil; UIControl *o = DMKeepCard(@"Keep this resolution?", &count, finish);
        if (!o) return;
        count.text = [NSString stringWithFormat:@"It goes back in %ld seconds.", MAX(0L, MSBD_DISP_SCALE_KEEP_SECONDS - ((long)time(NULL) - asked))];
        gDMMoreSpaceQuestion = o; wc = count;
    };
    show();
    __block int missing = 0;
    [gDMMoreSpaceTimer invalidate];
    gDMMoreSpaceTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *tm) {
        long now = (long)time(NULL);
        wc.text = [NSString stringWithFormat:@"It goes back in %ld seconds.", MAX(0L, MSBD_DISP_SCALE_KEEP_SECONDS - (now - asked))];
        if (MSBDDispScaleRevertsNow(answered, now, asked)) { finish(NO); return; }
        missing = DMMoreSpaceThere(display) ? 0 : missing + 1;
        if (!answered && missing >= 5) { finish(NO); return; }   // (gone, not only on its way back after the change: nobody to ask about it)
        if (!answered && !gDMMoreSpaceQuestion.superview && !gOverlay && DMKeepCardMayShow()) { DMLog([NSString stringWithFormat:@"[morespace] %@: the question shown again (another menu or dialog had taken its place)", display]); show(); }
    }];
}
// The start's revert of a change never kept, while it is still to be taken (display -> its record): tried 3 s after the start and again whenever a
// display connects, until it is taken, nothing is left to take back, or the record's 2 minutes are over (DisplayScale.h MSBDDispScaleStartRevertDrop).
static NSMutableSet<NSString *> *gDMMoreSpaceStartTrying;
static void DMMoreSpaceStartRevert(NSString *why) {
    for (NSString *display in [gDMMoreSpaceStartReverts.allKeys copy]) {
        if ([gDMMoreSpaceStartTrying containsObject:display]) continue;
        NSDictionary *rec = gDMMoreSpaceStartReverts[display];
        int old = [rec[@"old"] intValue];
        long at = [rec[@"at"] longValue];
        BOOL gone = [rec[@"gone"] boolValue];   // (its question ended with the cable, DMMoreSpaceAsk: no 2 minutes for that one)
        if (!gone && MSBDDispScaleAtStart(1, (long)time(NULL), at) != kMSBDDispScaleStartRevert) {
            [gDMMoreSpaceStartReverts removeObjectForKey:display];
            if (DMMoreSpaceDropRecord(display, at)) DMLog([NSString stringWithFormat:@"[morespace] %@: scale %d never set back (2 min since the change): the record dropped", display, old]);
            continue;
        }
        if (!gDMMoreSpaceStartTrying) gDMMoreSpaceStartTrying = [NSMutableSet set];
        [gDMMoreSpaceStartTrying addObject:display];
        DMMoreSpaceApply(display, old, NO, ^(BOOL took, BOOL listed, unsigned long long mask, int was) {
            [gDMMoreSpaceStartTrying removeObject:display];
            if (gDMMoreSpaceStartReverts[display] != rec) return;   // (a new choice since: it has its own record)
            if (gone ? MSBDDispScaleRevertDone(took, listed, mask, was, old) : MSBDDispScaleStartRevertDrop(took, listed, mask, was, old, (long)time(NULL), at)) {
                [gDMMoreSpaceStartReverts removeObjectForKey:display];
                DMMoreSpaceDropRecord(display, at);
                DMLog([NSString stringWithFormat:@"[morespace] %@ (%@): %@", display, why, took ? [NSString stringWithFormat:@"scale %d set back", old] : @"nothing to set back: the record dropped"]);
            } else DMLog([NSString stringWithFormat:@"[morespace] %@ (%@): scale %d not set back yet (%@): tried again when a display connects", display, why, old, listed ? @"the set refused" : @"the display not listed yet"]);
        });
    }
}
// A scale chosen (the Display menu, the window, Settings' page): set, then kept or reverted.
__attribute__((noinline)) static void DMMoreSpaceSet(NSString *display, int want) {
    if (!display || !DMMoreSpaceOn()) return;
    DM_FEATURE_MARK("more-space");
    [gDMMoreSpaceStartReverts removeObjectForKey:display];   // (a new choice: the start's revert of an older one is no longer wanted)
    DMMoreSpaceApply(display, want, YES, ^(BOOL took, BOOL listed, unsigned long long mask, int was) {
        if (took) DMMoreSpaceAsk(display, was); else DMMoreSpacePending(display, nil);
    });
}
// Settings' page asks by a request key (it has no screens and no service): set here, the key deleted.
static void DMMoreSpaceRequests(void) {
    NSDictionary *all = MSBDDispStoreAll();
    for (NSString *k in all) {
        char d[128], p[128], key[128];
        if (![k isKindOfClass:[NSString class]] || !MSBDDispFlatSplit(k.UTF8String, d, sizeof d, p, sizeof p, key, sizeof key)) continue;
        if (strcmp(p, "disp") != 0 || strcmp(key, MSBD_DISP_SCALE_REQUEST_KEY) != 0) continue;
        id v = all[k];
        MSBDDispStoreWrite(@(d), "disp", MSBD_DISP_SCALE_REQUEST_KEY, nil, NO, nil);
        if ([v isKindOfClass:[NSNumber class]]) { DMLog([NSString stringWithFormat:@"[morespace] %s: Settings asks for scale %@", d, v]); DMMoreSpaceSet(@(d), [v intValue]); }
    }
}
// The start: a change never kept or reverted (SpringBoard went down within 2 min of it) is taken back -- 3 s in, and again as displays connect, its
// record kept until then --; then the scales read, and read again with each display that connects; Settings' requests followed.
static void DMMoreSpaceInit(void) {
    NSDictionary *all = MSBDDispStoreAll();
    long now = (long)time(NULL);
    for (NSString *k in all) {
        char d[128];
        if (![k isKindOfClass:[NSString class]] || !MSBDDispFlatSplit(k.UTF8String, d, sizeof d, NULL, 0, NULL, 0) || ![k hasSuffix:@"/disp/" MSBD_DISP_SCALE_PENDING_KEY]) continue;
        NSDictionary *rec = [all[k] isKindOfClass:[NSDictionary class]] ? all[k] : nil;
        NSString *display = @(d);
        int what = MSBDDispScaleAtStart(rec != nil, now, [rec[@"at"] longValue]);
        if (what == kMSBDDispScaleStartRevert && [rec[@"old"] isKindOfClass:[NSNumber class]]) {
            DMLog([NSString stringWithFormat:@"[morespace] %@: SpringBoard started %ld s after a scale change never kept: scale %d to be set back", display, now - [rec[@"at"] longValue], [rec[@"old"] intValue]]);
            if (!gDMMoreSpaceStartReverts) gDMMoreSpaceStartReverts = [NSMutableDictionary dictionary];
            gDMMoreSpaceStartReverts[display] = rec;
            long left = [rec[@"at"] longValue] + MSBD_DISP_SCALE_CRASH_WINDOW - now + 1;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(1L, left) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceStartRevert(@"2 min since the change"); });
        } else { DMLog([NSString stringWithFormat:@"[morespace] %@: an old scale record dropped", display]); DMMoreSpacePending(display, nil); }
    }
    if (gDMMoreSpaceStartReverts.count) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceStartRevert(@"SpringBoard started"); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceRead(@"SpringBoard started"); DMMoreSpaceRequests(); });
    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidConnectNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMoreSpaceStartRevert(@"a display connected"); DMMoreSpaceRead(@"a display connected"); });
    }];
    static int token = 0;
    notify_register_dispatch(MSBD_DISP_NOTIFY, &token, dispatch_get_main_queue(), ^(int t) { if (DMMoreSpaceOn()) DMMoreSpaceRequests(); });
}
// ==== END SECTION: MoreSpace.h ====
#include "TVTurn.h"   // (1.9.5: Rotation for an extended display, iPadOS 16 to 18)

// ==== SECTION: DisplaySettings.h ====
// DisplaySettings.h -- the Display menu and the Display Settings window (MacStatusBar&Dock 1.8.7 commit 11; plans/design-1.8.7-displays.md
// section 6). Included by StatusBar.x after the native windows (NativeWindow.h) and the menus (DMPresentMenu).
//  - The Display menu: a title right of Window (before Audio) while a display is connected. Its rows: the display's name and mode (3840 x 2160), how
//    it shows (its own desktop, or a mirror of the iPad: read only), then Display Settings... (16+, with the per-display settings on). iPadOS 15: the
//    display mirrors on every engine, so the menu only says so. Ported from the iOS 15 branch's menu (ext-display-15) without its backend.
//  - Display Settings: one view (DMDispSettingsView) made from the rows' table (common/DisplayRows.h): the display's name and mode on top, each row
//    with its control, a dot and a reset arrow on a row changed for this display, its footer, and Use iPad Settings at the bottom with a confirmation.
//    What a row shows and every change go through common/DisplayRowStore.h (the writer Settings' Displays page uses too) and DMDispWrite. It follows
//    the displays domain and the iPad's own settings live (Settings' page and the window follow each other).
//  - Its hosts: on the iPad a native window (DMDispSettingsWindow, "Display Settings"; Esc or Command-W close it); on the TV a panel in the TV's own
//    scene (the per-scene layer helper, SceneLayer.h, role "dispsettings", just under our menus): a title bar with the red light, moved by its title
//    bar, closed by the red light, Esc (SpringBoard holds the keys for it while it is the key target: opened or clicked last), the escape gesture, the
//    screen going off or its display going, no Dock icon and no Mac Switcher record. It edits the
//    display named by the menu it came from: a TV bar's own display, or from the iPad's bar the display connected.
//  - The crash map: this file and the DMDisp... functions are Display Settings' (tools/crashmap-rules.txt). With its switch off the menu shows only
//    "External Display" and Extended / Mirroring from public calls: no display key, registry, mode or CADisplay read (DMDispMenuOpenPlain).
#include "../common/DisplayRows.h"
#include "../common/IdlePulse.h"   // (once a second by the clock, not by counting ticks: MSBDIdleEvery)
#include "../common/DisplayRowStore.h"

@class DMDispSettingsView;
static void DMDispPanelClose(NSString *why);
static void DMDispSettingsOpen(NSString *display, BOOL onTV);

// ---- which display, and what it has ------------------------------------------------------------------------------------------------------------
// The display a view is on (a TV bar's), else the one connected (iPadOS drives one external display at a time): the one SpringBoard has a desktop on
// first. nil: none connected (or no readable key).
__attribute__((noinline)) static NSString *DMDispMenuDisplayOf(UIView *v) {
    UIScreen *ext = v ? DMExternalScreenOf(v) : nil;
    NSString *k = ext ? DMDispKeyOfScreen(ext) : nil;
    if (k) return k;
    NSArray<UIScreen *> *screens = DMDispScreens();
    NSString *any = nil;
    for (UIScreen *s in screens) {
        NSString *d = DMDispKeyOfScreen(s);
        if (!d) continue;
        if (DMSceneLayerSceneOf(DMDispDesktopScreen(d, screens))) return d;
        if (!any) any = d;
    }
    return any;
}
static BOOL DMDispIsDesktop(NSString *display) { return display && DMSceneLayerSceneOf(DMDispDesktopScreen(display, DMDispScreens())) != nil; }
// The display's mode as its own pixels: the registry's (the CADisplay's current mode), else read now; "" when none.
static NSString *DMDispModeText(NSString *display, NSDictionary *info) {
    NSString *m = MSBDDispStoreMode(info);
    if (m) return m;
    UIScreen *s = display ? DMDispDesktopScreen(display, DMDispScreens()) : nil;
    id mode = s ? MSBDDispGet(MSBDDispCADisplayOfConfig(MSBDDispConfigOfScreen(s)), "currentMode") : nil;
    unsigned long w = DMDispGetUnsigned(mode, "width"), h = DMDispGetUnsigned(mode, "height");
    return w && h ? [NSString stringWithFormat:@"%lu x %lu", w, h] : @"";
}
// The line under its name: "65-inch, 3840 x 2160" (DisplayRowStore.h MSBDDispStoreTold), its mode read now where the registry has none.
static NSString *DMDispLineText(NSString *display, NSDictionary *info) {
    NSString *line = MSBDDispStoreLine(MSBDDispStoreAll(), display), *mode = MSBDDispStoreMode(info) ? @"" : DMDispModeText(display, info);
    return !line.length ? mode : mode.length ? [NSString stringWithFormat:@"%@, %@", line, mode] : line;
}
// What a display has now, for the rows' "shown when" (DisplayRows.h).
static MSBDDispCtx DMDispCtxFor(NSString *display) {
    MSBDDispCtx c;
    c.osMajor = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    c.extended = c.osMajor >= 16 && DMDispIsDesktop(display);
    c.ourBar = !gStockBar;
    BOOL dockLoaded = NO; (void)DMDockAutoHideLive(&dockLoaded);
    c.ourDock = MSBDDispStoreOurDock(dockLoaded);   // (the Dock part loaded and its own switch on: as Settings' page reads it, DisplayRowStore.h)
    c.smEngine = DMSMEngine();
    c.deskEngine = MSBDDispDeskEngine(c.osMajor, c.smEngine, DMActiveEngine() == DMEngineZetsu);
    c.finder = gFinderOn;
    NSDictionary *all = MSBDDispStoreAll();
    c.scales = (int)MSBDDispStoreScaleChoices(all, MSBDDispStoreInfo(all, display), NULL).count;   // (More Space, commit 13: a choice only where iPadOS lists 2+)
    c.release = MSBD_DISP_RELEASE;
    return c;
}

// ---- the Display menu ---------------------------------------------------------------------------------------------------------------------------
// The title shows while a display is connected (HDMI, USB-C or AirPlay): another UIScreen than the iPad's.
static BOOL DMDispMenuWanted(void) { return !gStockBar && DMDispScreens().count > 1; }
// Display Settings off (the crash guard's step for it, or the user): the menu from public calls only -- no display key, no registry, no mode or CADisplay
// read, nothing of what the switch names (review: a crash in those reads was blamed on Display Settings, the guard switched it off, and the next tap
// on Display crashed again in the same reads, so the whole tweak went off). "External Display", and whether SpringBoard has a desktop on another
// screen (a window scene of its own there: Extended) or none (Mirroring).
#if MSBD_EXT15
// iPadOS 15, the TV desktop not armed (its switch off, or the window engine is neither Aerial nor Zetsu): the Display menu still has the switch, as Settings has it.
// "Extend to External Display" turns it on with Aerial or Zetsu; with another engine (or windowing off) the row is greyed and the row under it says why
// (Settings: the switch disabled, the same reason in its footer). Pure (tools/test-ext15r3.sh): 0 = no row (not iPadOS 15), 1 = the row, 2 = greyed with
// the reason, 3 = greyed (the engine is not decided yet: a SpringBoard's first seconds).
static int DMDispExt15OfferState(int os, int engineState) { return os != 15 ? 0 : engineState == 1 ? 1 : engineState == 0 ? 2 : 3; }
static void DMDispExt15Offer(NSMutableArray *items, int os) {
    int st = DMDispExt15OfferState(os, MSBExt15EngineState());
    if (!st) return;
    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Extend to External Display" enabled:(st == 1) handler:DMCloseThen(^{ MSBExt15SetPref(@"extendDisplay15", YES); })]];
    if (st == 2) [items addObject:[[DMRow alloc] initWithTitle:@"Needs the Aerial or Zetsu Window Engine" enabled:NO handler:nil]];
}
#endif
static void DMDispMenuOpenPlain(UIButton *btn, int os, BOOL onTV) {
    BOOL extended = NO;
    if (os >= 16) {
        @try {
            UIScreen *main = [UIScreen mainScreen];
            for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
                if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen && ((UIWindowScene *)sc).screen != main) extended = YES;
        } @catch (NSException *e) {}
    }
    NSArray *items = @[ [[DMRow alloc] initWithTitle:@"External Display" enabled:NO handler:nil],
                        [[DMRow alloc] initWithTitle:(extended ? @"Extended Display" : @"Mirroring the iPad") enabled:NO handler:nil] ];
#if MSBD_EXT15
    // (iPadOS 15: the switch, or why it cannot be turned on. The two rows above stay as they are: tools/test-displayrows.sh reads them)
    { NSMutableArray *more = [items mutableCopy]; DMDispExt15Offer(more, os); items = more; }
#endif
    DMPresentMenu(btn, kDispLabelKey, kDispPillKey, items);
    DMLog([NSString stringWithFormat:@"[display] menu opened on the %@'s bar with Display Settings off (%@; no display read)", onTV ? @"TV" : @"iPad", extended ? @"its own desktop" : @"mirroring"]);
}
#if MSBD_EXT15
// iPadOS 15, the switch on (DM_EXT15): the Display menu of the TV desktop (Ext15Desktop.m), from the iPad's bar or the TV's own. What the display is
// (public calls only), Extend / Mirror, the resolution choice, Full-Screen Apps Fill the Display, the active window to the other display, and the Settings
// page that has the switch. With the switch off this menu is never built: the menu below is the usual one.
static void DMDispMenuOpenExt15(UIButton *btn) {
    NSMutableArray *items = [NSMutableArray array];
    NSString *line = @"External Display", *size = @"", *display = gDMDispLayerOn ? DMDispMenuDisplayOf(btn) : nil;
    for (UIScreen *sc in [UIScreen screens]) if (sc != [UIScreen mainScreen]) {
        CGSize px = sc.currentMode ? sc.currentMode.size : sc.nativeBounds.size;
        size = [NSString stringWithFormat:@"%.0f x %.0f", px.width, px.height];
        break;
    }
    BOOL named = display && MSBDDispStoreInfo(MSBDDispStoreAll(), display);   // (remembered: its name, the user's own too, as in the other Display menu, its picture size under it)
    if (named) line = MSBDDispStoreName(MSBDDispStoreAll(), display);
    else if (size.length) line = [NSString stringWithFormat:@"%@  %@", line, size];
    BOOL ext = MSBExt15DisplayExtended(), onTVBar = MSBExt15IsTVView(btn);
    [items addObject:[[DMRow alloc] initWithTitle:line enabled:NO handler:nil]];
    if (named && size.length) [items addObject:[[DMRow alloc] initWithTitle:size enabled:NO handler:nil]];
    [items addObject:[NSNull null]];
    DMRow *extRow = [[DMRow alloc] initWithTitle:@"Extend to External Display" enabled:YES handler:DMCloseThen(^{ MSBExt15SetPref(@"extendDisplay15", YES); })];
    extRow.checked = ext; [items addObject:extRow];
    DMRow *mirRow = [[DMRow alloc] initWithTitle:@"Mirror iPad" enabled:YES handler:DMCloseThen(^{ MSBExt15SetPref(@"extendDisplay15", NO); })];
    mirRow.checked = !ext; [items addObject:mirRow];
    [items addObject:[NSNull null]];
    BOOL p1080 = MSBExt15Res1080();
    DMRow *r4 = [[DMRow alloc] initWithTitle:@"Sharpest (Full Resolution)" enabled:ext handler:DMCloseThen(^{ MSBExt15SetRes1080(NO); })]; r4.checked = !p1080; [items addObject:r4];
    DMRow *r1 = [[DMRow alloc] initWithTitle:@"1080p (Smoother Video)" enabled:ext handler:DMCloseThen(^{ MSBExt15SetRes1080(YES); })]; r1.checked = p1080; [items addObject:r1];
    [items addObject:[NSNull null]];
    // (Larger Text ... More Space: how much room this display's desktop has, only the sizes it has the pixels for)
    CGSize px = CGSizeZero; int points = MSBExt15DesktopPoints(&px);
    if (ext && MSBDTVSizeOffered(MSBDTVLong(px.width, px.height), MSBDTVSizeAt(1))) {   // (two sizes or more)
        for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) {
            char title[64]; int w = MSBDTVSizeAt(i);
            if (!MSBDTVTurnedTitle(i, 0, px.width, px.height, title, sizeof(title))) continue;   // (its sizes as the desktop lies there)
            DMRow *r = [[DMRow alloc] initWithTitle:@(title) enabled:YES handler:DMCloseThen(^{ MSBExt15SetDesktopPoints(w); })];
            r.checked = w == points; [items addObject:r];
        }
        [items addObject:[NSNull null]];
    }
    BOOL fs = MSBExt15FullScreenPref();
    DMRow *fsRow = [[DMRow alloc] initWithTitle:@"Full-Screen Apps Fill the Display" enabled:YES handler:DMCloseThen(^{ MSBExt15SetPref(@"extendFullScreen15", !fs); })];
    fsRow.checked = fs; [items addObject:fsRow];
    [items addObject:[NSNull null]];
    if (onTVBar) {
        NSString *active = MSBExt15TVActiveBundle();
        [items addObject:[[DMRow alloc] initWithTitle:@"Move Window to iPad" enabled:(ext && active.length) handler:DMCloseThen(^{ MSBExt15MoveToIPad(active); })]];
    } else {
        NSString *active = DMNativeActiveApp() ? nil : [DMActiveApp() bundleIdentifier];
        [items addObject:[[DMRow alloc] initWithTitle:@"Move Window to Display" enabled:(ext && active.length) handler:DMCloseThen(^{ MSBExt15MoveToTV(active); })]];
    }
    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Display Settings…" enabled:YES handler:DMCloseThen(^{ MSBDCoreOpenSettingsLink(@"prefs:root=MAC_DISPLAYS"); })]];   // (Settings > Displays)
    DMPresentMenu(btn, kDispLabelKey, kDispPillKey, items);
    DMLog([NSString stringWithFormat:@"[display] iPadOS 15 TV desktop's menu opened on the %@'s bar (%@, extended %d)", onTVBar ? @"TV" : @"iPad", line, ext]);
}
#endif
__attribute__((noinline)) static void DMDispMenuOpen(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("display-menu");
    int os = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
#if MSBD_EXT15
    if (DM_EXT15 && os == 15) { DMDispMenuOpenExt15(btn); return; }
#endif
    BOOL onTV = DMExternalScreenOf(btn) != nil;
    if (!gDMDispLayerOn) { DMDispMenuOpenPlain(btn, os, onTV); return; }   // (the switch off: no key, registry or mode read)
    NSString *display = DMDispMenuDisplayOf(btn);
    NSDictionary *info = MSBDDispStoreInfo(MSBDDispStoreAll(), display);
    NSString *mode = DMDispLineText(display, info);
    NSString *line = MSBDDispStoreName(MSBDDispStoreAll(), display);
    BOOL extended = os >= 16 && DMDispIsDesktop(display);
    NSMutableArray *items = [NSMutableArray array];
    [items addObject:[[DMRow alloc] initWithTitle:line enabled:NO handler:nil]];
    if (mode.length) [items addObject:[[DMRow alloc] initWithTitle:mode enabled:NO handler:nil]];   // (a row of its own: beside the name the menu cut it off)
    [items addObject:[[DMRow alloc] initWithTitle:(extended ? @"Extended Display" : @"Mirroring the iPad") enabled:NO handler:nil]];
    int scaleNow = 0;
    NSArray<NSArray *> *scales = extended ? MSBDDispStoreScaleChoices(MSBDDispStoreAll(), info, &scaleNow) : @[];
    if (scales.count) {   // (More Space, commit 13: the scales iPadOS offers this display, the one in use ticked)
        [items addObject:[NSNull null]];
        for (NSArray *c in scales) {
            int v = [c[0] intValue];
            DMRow *row = [[DMRow alloc] initWithTitle:c[1] enabled:YES handler:DMCloseThen(^{ DMMoreSpaceSet(display, v); })];
            row.checked = v == scaleNow;
            [items addObject:row];
        }
    }
#if MSBD_EXT15
    DMDispExt15Offer(items, os);   // (iPadOS 15: the switch, or why it cannot be turned on)
#endif
    if (os >= 16 && display) {
        [items addObject:[NSNull null]];
        [items addObject:[[DMRow alloc] initWithTitle:@"Display Settings…" enabled:extended handler:DMCloseThen(^{ DMDispSettingsOpen(display, onTV); })]];
    }
    DMPresentMenu(btn, kDispLabelKey, kDispPillKey, items);
    DMLog([NSString stringWithFormat:@"[display] menu opened on the %@'s bar: %@ (%@, %@, settings %@)", onTV ? @"TV" : @"iPad", display ?: @"no key", line,
           extended ? @"its own desktop" : @"mirroring", (os >= 16 && display) ? @"offered" : @"not offered"]);
}

// ---- the view ---------------------------------------------------------------------------------------------------------------------------------
@interface DMDispSettingsView : UIView
@property (nonatomic, copy) NSString *display;
@property (nonatomic, copy) void (^onClose)(void);
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, assign) BOOL askingUseIPad;
- (instancetype)initWithDisplay:(NSString *)display;
- (void)dm_reload;
- (CGFloat)dm_contentHeightForWidth:(CGFloat)w;
- (NSString *)dm_state;
- (BOOL)dm_setRow:(NSString *)rowId value:(id)value;
- (BOOL)dm_resetRow:(NSString *)rowId;
- (void)dm_useIPadAsk;
- (void)dm_useIPadConfirmed;
@end
static NSHashTable<DMDispSettingsView *> *gDMDispViews;   // (every open Display Settings view: the live follow)

@implementation DMDispSettingsView {
    int _tokens[3];
    BOOL _following;   // (its notes registered: only while it is in a window)
}
- (instancetype)initWithDisplay:(NSString *)display {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, 460, 400)])) return nil;
    _display = [display copy];
    _scroll = [[UIScrollView alloc] initWithFrame:self.bounds];
    _scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scroll.alwaysBounceVertical = NO;
    [self addSubview:_scroll];
    _stack = [UIStackView new];
    _stack.axis = UILayoutConstraintAxisVertical; _stack.spacing = 0; _stack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scroll addSubview:_stack];
    [NSLayoutConstraint activateConstraints:@[
        [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:14],
        [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-16],
        [_stack.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:18],
        [_stack.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-18]]];
    if (!gDMDispViews) gDMDispViews = [NSHashTable weakObjectsHashTable];
    [gDMDispViews addObject:self];
    [self dm_reload];
    return self;
}
// Live while it is shown: a change from Settings' page, the other host or the iPad's own settings shows at once. The notes are taken when the view goes
// into a window and let go when it leaves one (its host closed), not only at its end: a closed view never rebuilds on a post. Every control's action
// holds the view weakly (no cycle view -> control -> action -> view), so a closed host's view goes.
- (void)dm_follow:(BOOL)on {
    if (on == _following) return;
    _following = on;
    if (!on) { for (int i = 0; i < 3; i++) if (_tokens[i]) { notify_cancel(_tokens[i]); _tokens[i] = 0; } return; }
    const char *names[3] = { MSBD_DISP_NOTIFY, "com.besiktasliseba.macstatusbar/prefsChanged", "com.besiktasliseba.dockmagnification/prefsChanged" };
    __weak DMDispSettingsView *weakSelf = self;
    for (int i = 0; i < 3; i++) notify_register_dispatch(names[i], &_tokens[i], dispatch_get_main_queue(), ^(int t) { [weakSelf dm_reload]; });
    [self dm_reload];   // (what changed while it was out of a window)
}
- (void)didMoveToWindow { [super didMoveToWindow]; [self dm_follow:self.window != nil]; }
- (void)dealloc { [self dm_follow:NO]; }
static UILabel *DMDispLabel(NSString *t, UIFont *f, UIColor *c) {
    UILabel *l = [UILabel new]; l.text = t; l.font = f; l.textColor = c; l.numberOfLines = 0; return l;
}
- (UIView *)dm_gap:(CGFloat)h { UIView *v = [UIView new]; [v.heightAnchor constraintEqualToConstant:h].active = YES; return v; }
// One row: [dot] title ... control [iPad's value, reset arrow]; its footer under it.
- (UIView *)dm_row:(const MSBDDispRow *)r all:(NSDictionary *)all enabled:(BOOL)enabled {
    __weak DMDispSettingsView *ws = self;   // (the controls' actions: never the view itself)
    int from = 0;
    id v = MSBDDispRowShownValue(all, _display, r, &from);
    BOOL changed = from == kMSBDDispFromOverride;
    UIView *box = [UIView new];
    UIStackView *line = [UIStackView new];
    line.axis = UILayoutConstraintAxisHorizontal; line.alignment = UIStackViewAlignmentCenter; line.spacing = 8;
    UIView *dot = [UIView new];
    dot.backgroundColor = [UIColor systemBlueColor]; dot.layer.cornerRadius = 3; dot.hidden = !changed;
    [dot.widthAnchor constraintEqualToConstant:6].active = YES; [dot.heightAnchor constraintEqualToConstant:6].active = YES;
    [line addArrangedSubview:dot];
    UILabel *title = DMDispLabel(@(r->title), [UIFont systemFontOfSize:13], enabled ? [UIColor labelColor] : [UIColor tertiaryLabelColor]);
    [title setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [line addArrangedSubview:title];
    NSString *rowId = @(r->rowId);
    UIControl *control = nil;
    if (r->kind == kMSBDRowSwitch) {
        UISwitch *sw = [UISwitch new]; sw.on = [v boolValue]; sw.transform = CGAffineTransformMakeScale(0.8, 0.8);
        [sw addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [ws dm_setRow:rowId value:@(((UISwitch *)a.sender).on)]; }] forControlEvents:UIControlEventValueChanged];
        control = sw;
    } else if (r->kind == kMSBDRowSlider) {
        UISlider *sl = [UISlider new]; sl.minimumValue = r->lo; sl.maximumValue = r->hi; sl.value = [v doubleValue]; sl.continuous = NO;
        [sl.widthAnchor constraintEqualToConstant:150].active = YES;
        const MSBDDispRow *rr = r;
        [sl addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [ws dm_setRow:rowId value:@(MSBDDispSliderValue(rr, ((UISlider *)a.sender).value))]; }] forControlEvents:UIControlEventValueChanged];
        control = sl;
    } else if (r->kind == kMSBDRowScale) {   // (More Space, commit 13: Apple's own scales; the one in use selected, a choice set, then kept or reverted)
        int now = 0;
        NSArray<NSArray *> *choices = MSBDDispStoreScaleChoices(all, MSBDDispStoreInfo(all, _display), &now);
        UISegmentedControl *seg = [UISegmentedControl new];
        for (NSUInteger i = 0; i < choices.count; i++) { [seg insertSegmentWithTitle:choices[i][1] atIndex:i animated:NO]; if ([choices[i][0] intValue] == now) seg.selectedSegmentIndex = (NSInteger)i; }
        [seg addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
            NSInteger i = ((UISegmentedControl *)a.sender).selectedSegmentIndex;
            if (i >= 0 && i < (NSInteger)choices.count) [ws dm_setRow:rowId value:choices[i][0]];
        }] forControlEvents:UIControlEventValueChanged];
        control = seg;
        changed = NO;   // (Apple's store, not an override: no dot, no reset)
    } else if (r->kind == kMSBDRowChoice) {
        NSMutableArray *titles = [NSMutableArray array];
        for (int i = 0; i < r->choices; i++) [titles addObject:@(r->choiceTitles[i])];
        UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:titles];
        int idx = r->choiceValues[0] ? MSBDDispChoiceIndexText(r, [v isKindOfClass:[NSString class]] ? [v UTF8String] : "") : MSBDDispChoiceIndexNum(r, [v doubleValue]);
        seg.selectedSegmentIndex = idx;
        const MSBDDispRow *rr = r;
        [seg addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
            NSInteger i = ((UISegmentedControl *)a.sender).selectedSegmentIndex;
            if (i < 0 || i >= rr->choices) return;
            [ws dm_setRow:rowId value:(rr->choiceValues[0] ? (id)@(rr->choiceValues[i]) : (id)@((int)i))];
        }] forControlEvents:UIControlEventValueChanged];
        control = seg;
    }
    if (control) { control.enabled = enabled; control.accessibilityLabel = @(r->title); [line addArrangedSubview:control]; }
    UIButton *reset = [UIButton buttonWithType:UIButtonTypeSystem];
    [reset setImage:[UIImage systemImageNamed:@"arrow.uturn.backward.circle"] forState:UIControlStateNormal];
    int def = 0;
    BOOL hasDef = MSBDDispDisplayDefault(r->part, r->key, &def);
    NSString *back = hasDef ? (def ? @MSBD_DISP_TEXT_DEFAULT_ON : @MSBD_DISP_TEXT_DEFAULT_OFF) : [@"iPad: " stringByAppendingString:MSBDDispRowValueText(r, MSBDDispRowIPadValue(r))];
    reset.accessibilityLabel = [NSString stringWithFormat:@"%s, %@", MSBD_DISP_TEXT_RESET, back];
    reset.hidden = !changed; reset.enabled = enabled;
    [reset addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [ws dm_resetRow:rowId]; }] forControlEvents:UIControlEventTouchUpInside];
    [line addArrangedSubview:reset];
    UIStackView *col = [UIStackView new];
    col.axis = UILayoutConstraintAxisVertical; col.spacing = 2; col.translatesAutoresizingMaskIntoConstraints = NO;
    [col addArrangedSubview:line];
    NSMutableArray *notes = [NSMutableArray array];
    if (r->footer) [notes addObject:@(r->footer)];
    if (changed) [notes addObject:back];
    if (notes.count) {
        UILabel *f = DMDispLabel([notes componentsJoinedByString:@" "], [UIFont systemFontOfSize:11], [UIColor secondaryLabelColor]);
        [col addArrangedSubview:f];
    }
    [box addSubview:col];
    [NSLayoutConstraint activateConstraints:@[[col.topAnchor constraintEqualToAnchor:box.topAnchor constant:6], [col.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-6],
                                              [col.leadingAnchor constraintEqualToAnchor:box.leadingAnchor], [col.trailingAnchor constraintEqualToAnchor:box.trailingAnchor],
                                              [line.heightAnchor constraintGreaterThanOrEqualToConstant:30]]];
    box.accessibilityIdentifier = rowId;
    return box;
}
- (void)dm_reload {
    __weak DMDispSettingsView *ws = self;   // (the buttons' actions: never the view itself)
    for (UIView *v in [_stack.arrangedSubviews copy]) { [_stack removeArrangedSubview:v]; [v removeFromSuperview]; }
    NSDictionary *all = MSBDDispStoreAll();
    BOOL layerOn = MSBDDispStoreLayerOn(all), connected = [MSBDDispStoreConnected(all) containsObject:_display];
    NSDictionary *info = MSBDDispStoreInfo(all, _display);
    MSBDDispCtx ctx = DMDispCtxFor(_display);
    [_stack addArrangedSubview:DMDispLabel(MSBDDispStoreName(all, _display), [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold], [UIColor labelColor])];
    NSString *mode = DMDispLineText(_display, info);
    if (mode.length) [_stack addArrangedSubview:DMDispLabel(mode, [UIFont systemFontOfSize:12], [UIColor secondaryLabelColor])];
    [_stack addArrangedSubview:[self dm_gap:6]];
    NSString *top = @(MSBDDispTopText(layerOn, connected, ctx.extended));   // (a display gone says so, not the mirror's words: DisplayRows.h)
    [_stack addArrangedSubview:DMDispLabel(top, [UIFont systemFontOfSize:12], [UIColor secondaryLabelColor])];
    [_stack addArrangedSubview:[self dm_gap:8]];
    int shown = 0;
    for (int i = 0; i < MSBD_DISP_ROW_COUNT; i++) {
        const MSBDDispRow *r = MSBDDispRowAt(i);
        if (!MSBDDispRowShown(r, &ctx)) continue;
        BOOL enabled = MSBDDispRowEnabled(r, &ctx, connected, layerOn);
        if (enabled && r->dependsOn) {   // (the amount follows its switch: greyed while magnification is off for this display)
            const MSBDDispRow *dep = MSBDDispRowFor(r->part, r->dependsOn);
            if (dep && ![MSBDDispRowShownValue(all, _display, dep, NULL) boolValue]) enabled = NO;
        }
        if (shown++) { UIView *sep = [UIView new]; sep.backgroundColor = [UIColor separatorColor]; [sep.heightAnchor constraintEqualToConstant:MSBDPixelHairline(MSBDScreenScaleForView(self))].active = YES; [_stack addArrangedSubview:sep]; }
        [_stack addArrangedSubview:[self dm_row:r all:all enabled:enabled]];
    }
    if (ctx.extended && MSBDDispStoreOverscanTip(info)) {   // (More Space's reading, commit 13: iPadOS does not shrink the picture for this TV)
        [_stack addArrangedSubview:[self dm_gap:6]];
        [_stack addArrangedSubview:DMDispLabel(@MSBD_DISP_TEXT_OVERSCAN, [UIFont systemFontOfSize:11], [UIColor secondaryLabelColor])];
    }
    [_stack addArrangedSubview:[self dm_gap:14]];
    UIStackView *buttons = [UIStackView new];
    buttons.axis = UILayoutConstraintAxisHorizontal; buttons.spacing = 10; buttons.alignment = UIStackViewAlignmentCenter;
    [buttons addArrangedSubview:[UIView new]];
    BOOL anyOwn = MSBDDispStoreHasOwn(all, _display);   // (its rows' changes only, as Settings' page: never More Space's records)
    if (_askingUseIPad) {
        [_stack addArrangedSubview:DMDispLabel(@MSBD_DISP_TEXT_USE_IPAD_ASK, [UIFont systemFontOfSize:12], [UIColor labelColor])];
        [_stack addArrangedSubview:[self dm_gap:6]];
        UIButton *cancel = [UIButton buttonWithType:UIButtonTypeSystem];
        [cancel setTitle:@"Cancel" forState:UIControlStateNormal];
        [cancel addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { ws.askingUseIPad = NO; [ws dm_reload]; }] forControlEvents:UIControlEventTouchUpInside];
        [buttons addArrangedSubview:cancel];
        UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem];
        [ok setTitle:@MSBD_DISP_TEXT_USE_IPAD forState:UIControlStateNormal];
        ok.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [ok addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [ws dm_useIPadConfirmed]; }] forControlEvents:UIControlEventTouchUpInside];
        [buttons addArrangedSubview:ok];
    } else {
        UIButton *use = [UIButton buttonWithType:UIButtonTypeSystem];
        [use setTitle:@MSBD_DISP_TEXT_USE_IPAD forState:UIControlStateNormal];
        use.enabled = anyOwn && layerOn;
        [use addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { [ws dm_useIPadAsk]; }] forControlEvents:UIControlEventTouchUpInside];
        [buttons addArrangedSubview:use];
    }
    [_stack addArrangedSubview:buttons];
}
- (CGFloat)dm_contentHeightForWidth:(CGFloat)w {
    [self layoutIfNeeded];
    CGSize s = [_stack systemLayoutSizeFittingSize:CGSizeMake(w - 36, UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    return ceil(s.height + 30);
}
// A change from a row's control: the override for this display, through the one writer (DMDispWrite); the switch's old state for the crash guard.
- (BOOL)dm_setRow:(NSString *)rowId value:(id)value {
    const MSBDDispRow *r = MSBDDispRowById(rowId.UTF8String);
    if (r && r->kind == kMSBDRowScale && _display && [value isKindOfClass:[NSNumber class]]) { DMMoreSpaceSet(_display, [value intValue]); return YES; }   // (Apple's own call: MoreSpace.h)
    if (!r || !_display || !value || !MSBDDispRowForm(r, value)) return NO;
    NSDictionary *all = MSBDDispStoreAll();
    BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(all, _display, r, NULL) boolValue];
    id stored = r->kind == kMSBDRowSwitch ? (id)([value boolValue] ? (__bridge id)kCFBooleanTrue : (__bridge id)kCFBooleanFalse) : MSBDDispRowForm(r, value);
    BOOL ok = DMDispWrite(_display, r->part, r->key, stored, was, @(r->title));
    DMLog([NSString stringWithFormat:@"[dispsettings] %@: %s set to %@ for this display%@", _display, r->title, stored, ok ? @"" : @" (refused)"]);
    [self dm_reload];
    return ok;
}
- (BOOL)dm_resetRow:(NSString *)rowId {
    const MSBDDispRow *r = MSBDDispRowById(rowId.UTF8String);
    if (!r || !_display) return NO;
    BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(MSBDDispStoreAll(), _display, r, NULL) boolValue];
    BOOL ok = DMDispWrite(_display, r->part, r->key, nil, was, @(r->title));
    DMLog([NSString stringWithFormat:@"[dispsettings] %@: %s back to %@", _display, r->title, MSBDDispDisplayDefault(r->part, r->key, NULL) ? @"the display default" : @"the iPad's"]);
    [self dm_reload];
    return ok;
}
- (void)dm_useIPadAsk { _askingUseIPad = YES; [self dm_reload]; }
- (void)dm_useIPadConfirmed {
    _askingUseIPad = NO;
    int n = MSBDDispStoreUseIPad(_display);
    DMDispReload();
    DMLog([NSString stringWithFormat:@"[dispsettings] %@: Use iPad Settings, %d change(s) of this display deleted", _display, n]);
    [self dm_reload];
}
// (debug and logs) every shown row as "ROW_ID=value (from) [enabled]"
- (NSString *)dm_state {
    NSDictionary *all = MSBDDispStoreAll();
    BOOL layerOn = MSBDDispStoreLayerOn(all), connected = [MSBDDispStoreConnected(all) containsObject:_display];
    MSBDDispCtx ctx = DMDispCtxFor(_display);
    NSMutableArray *a = [NSMutableArray array];
    for (int i = 0; i < MSBD_DISP_ROW_COUNT; i++) {
        const MSBDDispRow *r = MSBDDispRowAt(i);
        if (!MSBDDispRowShown(r, &ctx)) continue;
        int from = 0; id v = MSBDDispRowShownValue(all, _display, r, &from);
        if (r->kind == kMSBDRowScale) { int now = 0; NSArray *ch = MSBDDispStoreScaleChoices(all, MSBDDispStoreInfo(all, _display), &now); v = [NSString stringWithFormat:@"%d of %lu", now, (unsigned long)ch.count]; }
        [a addObject:[NSString stringWithFormat:@"%s=%@ (%@)%@", r->rowId, v, from == kMSBDDispFromOverride ? @"own" : from == kMSBDDispFromDefault ? @"default" : @"iPad",
                      MSBDDispRowEnabled(r, &ctx, connected, layerOn) ? @"" : @" greyed"]];
    }
    return [NSString stringWithFormat:@"%@ extended %d connected %d layer %d: %@", _display, ctx.extended, connected, layerOn, [a componentsJoinedByString:@", "]];
}
@end

// ---- the iPad's host: a native window ---------------------------------------------------------------------------------------------------------
@interface DMDispSettingsWindow : DMNativeWindow
@property (nonatomic, strong) DMDispSettingsView *settings;
@end
static DMDispSettingsWindow *gDMDispSettingsWindow;
@implementation DMDispSettingsWindow
- (BOOL)dm_handleKey:(UIKey *)key {   // (Esc and Command-W close it, as a Mac's settings window)
    BOOL cmd = (key.modifierFlags & UIKeyModifierCommand) != 0;
    if (key.keyCode == UIKeyboardHIDUsageKeyboardEscape || (cmd && [key.charactersIgnoringModifiers isEqualToString:@"w"])) { [self close]; return YES; }
    return NO;
}
@end
static void DMDispSettingsOpenIPad(NSString *display) {
    DMDispSettingsWindow *w = gDMDispSettingsWindow;
    if (w && ![w.settings.display isEqualToString:display]) { [w close]; w = nil; }
    if (!w) {
        if (!DMNativeMayOpen(@"Display Settings")) return;   // (a native window of its own, with Finder off too: NativeWindow.h, audit M12 of 1.8.7.2)
        CGRect d = DMNativeDesktop();
        CGFloat sc = MSBDScreenScaleForWindow(gNativeLayer);
        CGFloat width = 460, height = MIN(MAX(320.0, d.size.height - 60.0), 640.0);
        w = [[DMDispSettingsWindow alloc] initWithTitle:@"Display Settings" frame:MSBDPixelSnapRect(CGRectMake(CGRectGetMidX(d) - width / 2.0, CGRectGetMidY(d) - height / 2.0, width, height), sc)];
        w.appName = @"Display Settings";
        w.minSize = CGSizeMake(380, 300);
        DMDispSettingsView *v = [[DMDispSettingsView alloc] initWithDisplay:display];
        v.frame = w.contentView.bounds; v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [w.contentView addSubview:v];
        w.settings = v;
        CGFloat want = [v dm_contentHeightForWidth:width] + kNWTitleH;
        if (want < height) { CGRect f = w.frame; f.size.height = MAX(300.0, want); f.origin.y = MSBDPixelRound(CGRectGetMidY(d) - f.size.height / 2.0, sc); w.frame = MSBDPixelSnapRect(f, sc); }
        w.onClose = ^(DMNativeWindow *x) { if (gDMDispSettingsWindow == x) gDMDispSettingsWindow = nil; DMLog(@"[dispsettings] the iPad's window closed"); };
        gDMDispSettingsWindow = w;
    }
    [w show];
    DMLog([NSString stringWithFormat:@"[dispsettings] the iPad's window for %@ shown at %@", display, NSStringFromCGRect(w.frame)]);
}

// ---- the TV's host: a panel in the TV's own scene ---------------------------------------------------------------------------------------------
static UIWindow *gDMDispPanelWindow;
static UIView *gDMDispPanel;
static id gDMDispPanelLock;   // (SpringBoard holds the keys while the panel is the key target: Esc closes it)
static BOOL gDMDispPanelKeys;  // (the panel is the key target: opened, or clicked last)
static id DMDispPanelHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {   // (only the panel takes events; the rest passes through)
    for (UIView *v in [self.subviews reverseObjectEnumerator]) {
        if (v.hidden || v.alpha < 0.01) continue;
        UIView *h = [v hitTest:[v convertPoint:p fromView:self] withEvent:e];
        if (h) return h;
    }
    return nil;
}
static BOOL DMDispPanelAXEscape(UIWindow *self, SEL _cmd) { if (!gDMDispPanel) return NO; DMDispPanelClose(@"the escape gesture"); return YES; }
@interface DMDispPanelMover : NSObject
@property (nonatomic, assign) CGPoint start;
@end
@implementation DMDispPanelMover
- (void)pan:(UIPanGestureRecognizer *)g {   // (moved by its title bar, kept on the TV)
    UIView *p = gDMDispPanel, *w = p.superview;
    if (!p || !w) return;
    if (g.state == UIGestureRecognizerStateBegan) self.start = p.center;
    CGPoint t = [g translationInView:w];
    CGFloat hw = p.bounds.size.width / 2.0, hh = p.bounds.size.height / 2.0;
    CGPoint nc = CGPointMake(MIN(MAX(self.start.x + t.x, hw), w.bounds.size.width - hw), MIN(MAX(self.start.y + t.y, hh + 24.0), w.bounds.size.height - 40.0));
    if (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged) nc = MSBDPixelSnapCenterForSize(nc, p.bounds.size, MSBDScreenScaleForView(w));
    p.center = nc;
}
@end
static DMDispPanelMover *gDMDispPanelMover;
// The keys, as a native window has them (NativeWindow.h DMNativeFocus): the panel holds SpringBoard's keyboard focus only while it is the key target --
// when it opens and after a click in it --, and a click anywhere else (an app's window on the TV or on the iPad, our bar, the desktop) gives the keys
// back, so typing reaches what was clicked and Esc there is that app's. It is a pass-through window: what lies beside it stays usable while it is open.
static NSString *gDMDispPanelFront;   // (the app in front when the panel took the keys)
static void DMDispPanelKeys(BOOL take, NSString *why) {
    if (!gDMDispPanel) take = NO;
    BOOL was = gDMDispPanelKeys;
    gDMDispPanelKeys = take;
    if (take && !was) gDMDispPanelFront = [DMActiveApp() bundleIdentifier] ?: @"";
    if (take && !gDMDispPanelLock && gDMDispPanelWindow && DMHardwareKeyboardAttached()) gDMDispPanelLock = DMSpringBoardFocusLock(gDMDispPanelWindow, @"MacStatusBar Display Settings");
    if (!take && gDMDispPanelLock) { id l = gDMDispPanelLock; gDMDispPanelLock = nil; MSBDFocusUnlock(l); }
    if (was != take) DMLog([NSString stringWithFormat:@"[dispsettings] the TV's panel %@ (%@; SpringBoard holds the keys %d)", take ? @"has the keys" : @"gave the keys back", why, gDMDispPanelLock != nil]);
}
// An app brought to the front by the keyboard alone (Command-Tab, the Mac Switcher, Spotlight) and the Lock Screen come without a click: the panel kept
// the keys then, and what was typed for that app went nowhere (681; as the native windows, DMNativeTick). On the watcher's tick, only while it has them.
static void DMDispPanelKeysFollow(void) {
    if (!gDMDispPanelKeys) return;
    NSString *front = [DMActiveApp() bundleIdentifier];
    if (DMCoverSheetShown()) DMDispPanelKeys(NO, @"the Lock Screen shows");
    else if (front.length && ![front isEqualToString:gDMDispPanelFront]) DMDispPanelKeys(NO, @"another app came to the front");
}
// Which a touch is: in the panel (its own view, or a point inside it on its screen: the system gestures' copy of the touch), or anywhere else.
__attribute__((noinline)) static void DMDispPanelTouch(UIEvent *event) {
    UIView *p = gDMDispPanel;
    if (!p.window) return;
    for (UITouch *t in event.allTouches) {
        if (t.phase != UITouchPhaseBegan || t.type == UITouchTypeIndirect) continue;   // (a finger or a click decides, as for the native windows; a trackpad's scroll or move does not)
        BOOL inside = t.view && [t.view isDescendantOfView:p];
        UIWindow *tw = t.window;
        if (!inside && tw && tw.screen == p.window.screen) {
            CGPoint sp = [tw convertPoint:[t locationInView:nil] toCoordinateSpace:tw.screen.coordinateSpace];
            inside = [p pointInside:[p convertPoint:sp fromCoordinateSpace:p.window.screen.coordinateSpace] withEvent:nil];
        }
        DMDispPanelKeys(inside, inside ? @"a click in it" : @"a click elsewhere");
        return;
    }
}
// SpringBoard's -sendEvent: sees every touch (an app's too, through the system gestures' window on each display): hooked once, at the first panel, and
// only passed on (the crash map passes over it: tools/crashmap-rules.txt).
static void (*o_DMDispPanelSendEvent)(id, SEL, UIEvent *);
__attribute__((noinline)) static void DMDispPanelSendEvent(id self, SEL _cmd, UIEvent *event) {
    if (gDMDispPanel && event.type == UIEventTypeTouches) DMDispPanelTouch(event);
    o_DMDispPanelSendEvent(self, _cmd, event);
}
static void DMDispPanelWatchTouches(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard"); SEL s = @selector(sendEvent:);
    if (sb && class_getInstanceMethod(sb, s)) MSHookMessageEx(sb, s, (IMP)DMDispPanelSendEvent, (IMP *)&o_DMDispPanelSendEvent);
    else DMLog(@"[dispsettings] no -[SpringBoard sendEvent:]: the TV's panel keeps the keys while it is open");
}
// 1.8.9.9 (190-F3): the open panel's window follows a Light / Dark switch (it took the appearance once at open). The menu module's
// DMOverlayStyleFollow calls this on the watcher's tick; nothing open: nothing done.
static void DMDispPanelStyleFollow(void) {
    DMDispPanelKeysFollow();
    UIWindow *w = gDMDispPanelWindow;
    if (!gDMDispPanel || !w || w.hidden) return;
    UIUserInterfaceStyle now = DMSystemInterfaceStyle();
    if (w.overrideUserInterfaceStyle == now) return;
    w.overrideUserInterfaceStyle = now;
    DMLog([NSString stringWithFormat:@"[dispsettings] the TV's panel follows the appearance (%@)", now == UIUserInterfaceStyleDark ? @"dark" : @"light"]);
}
static void DMDispPanelClose(NSString *why) {
    UIView *p = gDMDispPanel; UIWindow *w = gDMDispPanelWindow;
    gDMDispPanel = nil;
    gDMDispPanelKeys = NO;
    id lock = gDMDispPanelLock; gDMDispPanelLock = nil;
    if (lock) MSBDFocusUnlock(lock);
    [p removeFromSuperview];
    if (w && !w.subviews.count) w.hidden = YES;
    if (p) DMLog([NSString stringWithFormat:@"[dispsettings] the TV's panel closed (%@)", why]);
}
static void DMDispSettingsOpenTV(NSString *display) {
    UIScreen *screen = DMDispDesktopScreen(display, DMDispScreens());
    UIWindow *w = DMSceneLayer(screen, @"dispsettings", kMenuWindowLevel - 1, (DMSceneLayerKind){ "MSBDispSettingsWindow", (IMP)DMDispPanelHitTest, (IMP)DMDispPanelAXEscape, "dispsettings" },
                               ^(NSArray<UIWindow *> *gone) { for (UIWindow *x in gone) if (x == gDMDispPanelWindow) { DMDispPanelClose(@"its display went away"); gDMDispPanelWindow = nil; } });
    if (!w) { DMLog([NSString stringWithFormat:@"[dispsettings] %@: no scene of SpringBoard's on that display: the iPad's window instead", display]); DMDispSettingsOpenIPad(display); return; }
    if (gDMDispPanel) DMDispPanelClose(@"opened again");
    gDMDispPanelWindow = w;
    w.overrideUserInterfaceStyle = DMSystemInterfaceStyle();
    const CGFloat W = 480.0, T = 30.0;
    CGFloat sc = MSBDLayoutScaleForScreen(screen);
    NSDictionary *dinfo = MSBDDispStoreInfo(MSBDDispStoreAll(), display);
    NSString *pxStr = dinfo[@"px"];
    if ([pxStr isKindOfClass:[NSString class]]) {
        NSArray<NSString *> *parts = [pxStr componentsSeparatedByString:@"x"];
        if (parts.count == 2) sc = MSBDEffectiveScaleFromOutput(sc, w.bounds.size, CGSizeMake(parts[0].doubleValue, parts[1].doubleValue));
    }
    DMDispSettingsView *v = [[DMDispSettingsView alloc] initWithDisplay:display];
    CGFloat H = MIN(MAX(300.0, [v dm_contentHeightForWidth:W] + T), w.bounds.size.height - 120.0);
    UIView *panel = [[UIView alloc] initWithFrame:MSBDPixelSnapRect(CGRectMake((w.bounds.size.width - W) / 2.0, (w.bounds.size.height - H) / 2.0, W, H), sc)];
    panel.layer.shadowColor = [UIColor blackColor].CGColor; panel.layer.shadowOpacity = 0.3; panel.layer.shadowRadius = 24.0; panel.layer.shadowOffset = CGSizeMake(0, 12.0);
    panel.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:panel.bounds cornerRadius:kNWCorner].CGPath;
    panel.accessibilityViewIsModal = YES;
    UIView *card = [[UIView alloc] initWithFrame:panel.bounds];
    card.backgroundColor = [UIColor systemBackgroundColor];
    card.layer.cornerRadius = kNWCorner; card.layer.cornerCurve = kCACornerCurveContinuous; card.clipsToBounds = YES;
    card.layer.borderWidth = MSBDPixelHairline(sc); card.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    [panel addSubview:card];
    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, T)];
    bar.backgroundColor = [UIColor secondarySystemBackgroundColor];
    UILabel *title = [[UILabel alloc] initWithFrame:bar.bounds];
    title.text = @"Display Settings"; title.textAlignment = NSTextAlignmentCenter; title.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [bar addSubview:title];
    UIButton *red = [UIButton buttonWithType:UIButtonTypeCustom];   // (the red light: closes it; its touch area round it)
    red.frame = CGRectMake(2, -1, 32, 32);
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(11, 9, 14, 14)];
    dot.backgroundColor = DMLightColor(0); dot.layer.cornerRadius = 7; dot.userInteractionEnabled = NO;
    [red addSubview:dot];
    red.accessibilityLabel = @"Close";
    [red addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMDispPanelClose(@"the red light"); }] forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:red];
    if (!gDMDispPanelMover) gDMDispPanelMover = [DMDispPanelMover new];
    [bar addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:gDMDispPanelMover action:@selector(pan:)]];
    [card addSubview:bar];
    v.frame = CGRectMake(0, T, W, H - T); v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [card addSubview:v];
    [w addSubview:panel];
    gDMDispPanel = panel;
    w.hidden = NO;
    DMDispPanelWatchTouches();
    DMDispPanelKeys(YES, @"opened");
    DMLog([NSString stringWithFormat:@"[dispsettings] the TV's panel for %@ shown at %@ (window level %.1f, keys held %d)", display, NSStringFromCGRect(panel.frame), w.windowLevel, gDMDispPanelLock != nil]);
}
// Esc on the TV's panel (SpringBoard's -pressesBegan:withEvent:, DMOverlayPressesBegan; a menu open closes first), while it is the key target: Esc with
// another window clicked since is that window's.
static BOOL DMDispPanelEscape(NSSet<UIPress *> *presses) {
    if (!gDMDispPanel || !gDMDispPanelKeys) return NO;
    for (UIPress *p in presses) if (p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) { DMDispPanelClose(@"Esc"); return YES; }
    return NO;
}
static void DMDispSettingsOpen(NSString *display, BOOL onTV) {
    DM_FEATURE_MARK("display-settings-window");
    if (!display || !gDMDispLayerOn) return;
    if (onTV) DMDispSettingsOpenTV(display); else DMDispSettingsOpenIPad(display);
}

// ---- the start ---------------------------------------------------------------------------------------------------------------------------------
// The Display title comes and goes with a display (its screens one by one: again a moment later).
static void DMDispSettingsInit(void) {
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout]; });
        }];
}

#if DEBUG
// dset_open_ipad / dset_open_tv: Display Settings for the connected display on that host; dset_state: what the open views show; dset_set_<ROW>_<v>
// (switch 0 / 1, choice index, slider number), dset_reset_<ROW>, dset_useipad_ask, dset_useipad_ok, dset_close: through each open view's own actions.
static BOOL DMDispSettingsTrigger(NSString *cmd) {
    NSString *display = DMDispMenuDisplayOf(nil);
    if ([cmd isEqualToString:@"dset_open_ipad"] || [cmd isEqualToString:@"dset_open_tv"]) { DMDispSettingsOpen(display, [cmd hasSuffix:@"tv"]); return YES; }
    if ([cmd isEqualToString:@"dset_close"]) { [gDMDispSettingsWindow close]; DMDispPanelClose(@"dset_close"); return YES; }
    NSArray<DMDispSettingsView *> *views = gDMDispViews.allObjects;
    if ([cmd isEqualToString:@"dset_state"]) {
        DMLog([NSString stringWithFormat:@"[dispsettings] state: %lu view(s); window %d panel %d", (unsigned long)views.count, gDMDispSettingsWindow != nil, gDMDispPanel != nil]);
        for (DMDispSettingsView *v in views) if (v.window) DMLog([NSString stringWithFormat:@"[dispsettings]   %@ on %@: %@", v.window == gDMDispPanelWindow ? @"TV panel" : @"iPad window", NSStringFromCGRect([v convertRect:v.bounds toView:nil]), [v dm_state]]);
        return YES;
    }
    for (DMDispSettingsView *v in views) {
        if (!v.window) continue;
        if ([cmd hasPrefix:@"dset_set_"]) {
            NSString *rest = [cmd substringFromIndex:9];
            NSRange u = [rest rangeOfString:@"_" options:NSBackwardsSearch];
            if (u.location == NSNotFound) return YES;
            NSString *rowId = [rest substringToIndex:u.location], *val = [rest substringFromIndex:u.location + 1];
            const MSBDDispRow *r = MSBDDispRowById(rowId.UTF8String);
            if (!r) return YES;
            id value = r->kind == kMSBDRowSwitch ? @([val intValue] != 0) : (r->kind == kMSBDRowChoice && r->choiceValues[0]) ? (id)@(r->choiceValues[MAX(0, MIN(r->choices - 1, [val intValue]))])
                     : r->kind == kMSBDRowChoice ? (id)@([val intValue]) : (id)@([val doubleValue]);
            [v dm_setRow:rowId value:value];
        } else if ([cmd hasPrefix:@"dset_reset_"]) [v dm_resetRow:[cmd substringFromIndex:11]];
        else if ([cmd isEqualToString:@"dset_useipad_ask"]) [v dm_useIPadAsk];
        else if ([cmd isEqualToString:@"dset_useipad_ok"]) [v dm_useIPadConfirmed];
        return YES;   // (one view acts: the window and the panel write the same keys)
    }
    return [cmd hasPrefix:@"dset_"];
}
#endif
// ==== END SECTION: DisplaySettings.h ====

#if DEBUG
#import <malloc/malloc.h>
// ==== SECTION: DisplaySpike.h ====
// DisplaySpike.h -- 1.8.7 commit 1, DEBUG ONLY (plans/design-1.8.7-displays.md section 10 row 1): the spike triggers S1-S6 for the per-display
// settings and the Mac Switcher on the TV. Included from StatusBar.x inside the test machinery (#if DEBUG): never in a release build.
// Nothing here writes a preference. What acts, and how it is undone:
//  - dispscale_set_<n>: Apple's own per-display scale (SBSExternalDisplayService, what Settings calls), refused unless iPadOS lists that scale for
//    the display and it is not the one in use; dispscale_restore sets the scale read before back the same way;
//  - tvdesk_empty_<a|b|c>: one transition on the TV's display (its windows' roles empty); the TV's windows come back from its Dock;
//  - dockhide_tv_<0|1|2>: an in-memory answer of the in-app Dock question (StatusBar.x, the switcher modifier's hook), 0 or a respring clears it;
//  - tvhover_on: hover recognizers on SpringBoard's windows on the TV, logging only; tvhover_off (or a respring) removes them.
// Triggers:
//  dispinfo / dispinfo_methods   S1, S6: CADisplay (uniqueId, name, deviceName, modes, overscan), each UIScreen's display configuration (fields,
//                                hardwareIdentifier against the CADisplay uniqueId), the identity, SpringBoard's own connected-display info, the
//                                stored SBDisplayModeSettings keys (read only), the key 1.8.7 would derive, each bar copy's visual provider class
//  dispscale_read / _set_<n> / _restore   S2: the scales iPadOS lists (bitmask decoded, Apple's own names), set one, put the old one back
//  dispscale_shape / dispscale_shape_call  the setter's real shape (review of commit 13): its completion block's parameters and the class its
//                                forDisplay: takes, from the extended type encodings of every protocol that names it (nothing called); _call
//                                also calls it with the scale already in use (listed, so no assertion; nothing changes) and a block that takes two
//                                raw pointers and logs them and their classes (only a pointer that is an object is looked into)
//  tvdesk_state / tvdesk_empty_<a|b|c>    S3: the TV's layout state and stages; an empty TV desktop asked with the stages kept
//  dockhide_tv_<0|1|2> / dockhide_state   S5: the in-app Dock answer forced for the TV's stage only (1) or the iPad's only (2); each Dock's place
//  tvhover_on / tvhover_off               S4: does hover reach SpringBoard's windows on the TV; backboardd's pointer with each sample
#if DEBUG

static NSString *DMDSLine(id o) {
    NSString *d = o ? [o description] : @"(nil)";
    d = [d stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    while ([d containsString:@"  "]) d = [d stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    return d;
}
// A no-argument getter's value (KVC boxes scalars and structs), only when the object answers it: "<none>" when it does not.
static id DMDSGet(id o, NSString *name) {
    if (!o) return @"(nil)";
    if (!name.length || [name containsString:@":"] || [name isEqualToString:@"isa"]) return @"<refused>";
    SEL s = NSSelectorFromString(name);
    if (![o respondsToSelector:s]) return @"<none>";
    Method m = class_getInstanceMethod(object_getClass(o), s);
    if (!m || method_getNumberOfArguments(m) != 2) return @"<args>";
    @try { id v = [o valueForKey:name]; return v ?: @"(nil)"; } @catch (NSException *e) { return [NSString stringWithFormat:@"<%@>", e.reason]; }
}
// A real string value: DMDSGet's own words for nil or no getter are not one (the iPad's nil uniqueId and nil hardwareIdentifier were "equal", 11 Nov d01).
static NSString *DMDSStr(id v) {
    if (![v isKindOfClass:[NSString class]] || ![v length]) return nil;
    for (NSString *w in @[@"(nil)", @"<none>", @"<args>", @"<refused>"]) if ([v isEqualToString:w]) return nil;
    return [v hasPrefix:@"<"] && [v hasSuffix:@">"] ? nil : v;
}
static NSString *DMDSFields(id o, NSArray<NSString *> *names) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *n in names) {
        id v = DMDSGet(o, n);
        if ([v isKindOfClass:[NSString class]] && [v isEqualToString:@"<none>"]) continue;
        [out addObject:[NSString stringWithFormat:@"%@=%@", n, DMDSLine(v)]];
    }
    return [out componentsJoinedByString:@"; "];
}
static NSString *DMDSPropertyNames(Class c) {
    NSMutableArray *names = [NSMutableArray array];
    for (Class k = c; k && k != [NSObject class]; k = class_getSuperclass(k)) {
        unsigned int n = 0; objc_property_t *ps = class_copyPropertyList(k, &n);
        for (unsigned int i = 0; i < n; i++) [names addObject:[NSString stringWithUTF8String:property_getName(ps[i])]];
        free(ps);
    }
    return [names componentsJoinedByString:@","];
}
static NSString *DMDSMethods(const char *cn, NSString *filter) {
    Class k = objc_getClass(cn);
    if (!k) return [NSString stringWithFormat:@"class %s: absent", cn];
    NSMutableArray *names = [NSMutableArray array];
    for (int meta = 0; meta < 2; meta++) {
        unsigned int n = 0; Method *ms = class_copyMethodList(meta ? object_getClass(k) : k, &n);
        for (unsigned int j = 0; j < n; j++) {
            NSString *s = [NSString stringWithUTF8String:sel_getName(method_getName(ms[j]))];
            if (filter.length && [s rangeOfString:filter options:NSRegularExpressionSearch | NSCaseInsensitiveSearch].location == NSNotFound) continue;
            [names addObject:[NSString stringWithFormat:@"%@%@ %s", meta ? @"+" : @"-", s, method_getTypeEncoding(ms[j]) ?: ""]];
        }
        free(ms);
    }
    return [NSString stringWithFormat:@"class %s: %lu methods%@: %@", cn, (unsigned long)names.count, filter.length ? [NSString stringWithFormat:@" matching %@", filter] : @"", [names componentsJoinedByString:@" | "]];
}
static NSArray *DMDSCADisplays(void) {
    Class CAD = objc_getClass("CADisplay");
    SEL s = sel_registerName("displays");
    id all = CAD && [CAD respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(CAD, s) : nil;
    return [all isKindOfClass:[NSArray class]] ? all : @[];
}
// The display key as 1.8.7 would make it (design section 2): u-<CADisplay uniqueId, upper case>, else "any".
static NSString *DMDSKeyOf(id uniqueId) {
    NSString *u = DMDSStr(uniqueId);
    return u ? [@"u-" stringByAppendingString:[u uppercaseString]] : @"any";
}
static id DMDSCADisplayFor(id cfg) {   // the CADisplay a display configuration stands for: its hardwareIdentifier = uniqueId, else the same name / deviceName
    id hw = DMDSGet(cfg, @"hardwareIdentifier"), nm = DMDSGet(cfg, @"name"), dn = DMDSGet(cfg, @"deviceName");
    for (id d in DMDSCADisplays()) {
        id u = DMDSGet(d, @"uniqueId");
        if (DMDSStr(hw) && DMDSStr(u) && [hw caseInsensitiveCompare:u] == NSOrderedSame) return d;
    }
    for (id d in DMDSCADisplays()) {
        id n = DMDSGet(d, @"name"), e = DMDSGet(d, @"deviceName");
        if ((DMDSStr(dn) && [dn isEqual:e]) || (DMDSStr(nm) && [nm isEqual:n])) return d;
    }
    return nil;
}
static NSString *DMDSScaleBits(unsigned long long mask) {
    NSMutableArray *a = [NSMutableArray array];
    for (int i = 0; i < 16; i++) if (mask & (1ULL << i)) [a addObject:@(i)];
    return a.count ? [a componentsJoinedByString:@","] : @"none";
}
static id gDMDSClient;   // (SpringBoard's own client of the external display service, kept while its answer is pending)
static void DMDSConnectedInfo(void (^done)(NSArray *infos)) {
    Class K = objc_getClass("SBSExternalDisplayService");
    SEL g = sel_registerName("getConnectedDisplayInfoWithCompletionHandler:");
    if (!gDMDSClient && K) gDMDSClient = [K new];
    if (!gDMDSClient || ![gDMDSClient respondsToSelector:g]) { DMLog(@"[dispinfo] no SBSExternalDisplayService -getConnectedDisplayInfoWithCompletionHandler:"); if (done) done(@[]); return; }
    Method m = class_getInstanceMethod(object_getClass(gDMDSClient), g);
    if (!m || strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8@?16")) { DMLog([NSString stringWithFormat:@"[dispinfo] getConnectedDisplayInfo: unexpected types %s", m ? method_getTypeEncoding(m) : "-"]); if (done) done(@[]); return; }
    void (^copy)(NSArray *) = [done copy];
    ((void (*)(id, SEL, id))objc_msgSend)(gDMDSClient, g, ^(NSArray *infos, id err) {
        if (err) DMLog([NSString stringWithFormat:@"[dispinfo] connected display info error: %@", DMDSLine(err)]);
        NSArray *list = [infos isKindOfClass:[NSArray class]] ? infos : @[];
        dispatch_async(dispatch_get_main_queue(), ^{ if (copy) copy(list); });
    });
}

// ---- S1 / S6: dispinfo ----------------------------------------------------------------------------------------------------------------------------
static void DMDSInfo(BOOL methods) {
    NSArray *cads = DMDSCADisplays();
    for (id d in cads) {
        id modes = DMDSGet(d, @"availableModes");
        DMLog([NSString stringWithFormat:@"[dispinfo] CADisplay %@ (%@): uniqueId %@, displayId %@, key %@, route %@; current %@, preferred %@, %lu modes; %@",
               DMDSGet(d, @"name"), DMDSGet(d, @"deviceName"), DMDSGet(d, @"uniqueId"), DMDSGet(d, @"displayId"), DMDSKeyOf(DMDSGet(d, @"uniqueId")),
               [[DMDSGet(d, @"deviceName") description] hasPrefix:@"wireless"] ? @"encoded" : ([[DMDSGet(d, @"deviceName") description] isEqualToString:@"primary"] ? @"(the iPad)" : @"direct"),
               DMDSLine(DMDSGet(d, @"currentMode")), DMDSLine(DMDSGet(d, @"preferredMode")), (unsigned long)([modes isKindOfClass:[NSArray class]] ? [modes count] : 0),
               DMDSFields(d, @[@"isOverscanned", @"overscanAmount", @"overscanAdjustment", @"productName", @"isExternal", @"type", @"tag", @"connectionSeed", @"processId", @"isCloned", @"cloningSupported", @"uniqueIdentifier", @"hardwareIdentifier"])]);
    }
    NSArray *cfgFields = @[@"name", @"deviceName", @"hardwareIdentifier", @"uniqueId", @"uniqueIdentifier", @"displayID", @"identity", @"pointScale", @"bounds", @"pixelSize",
                           @"currentMode", @"preferredMode", @"isExternal", @"isMainDisplay", @"isMainRootDisplay", @"isRootDisplay", @"isCarDisplay", @"isCarInstrumentsDisplay",
                           @"isAirPlayDisplay", @"isContinuityDisplay", @"isHiddenDisplay", @"isMusicOnlyDisplay", @"isUIKitMainLike", @"isCloningSupported", @"isConnected",
                           @"isMirroringSupported", @"overscanned", @"isOverscanned", @"overscanCompensation", @"safeOverscanRatio", @"tags", @"productName", @"seed",
                           @"renderingCenter", @"type", @"connectionType", @"colorGamut", @"refreshRate"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIScreen *s in [UIScreen screens]) {
        id cfg = [s respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(s, @"displayConfiguration") : nil;
        id cad = cfg ? DMDSCADisplayFor(cfg) : nil;
        id hw = DMDSGet(cfg, @"hardwareIdentifier"), u = cad ? DMDSGet(cad, @"uniqueId") : nil;
        BOOL hwIsUnique = DMDSStr(hw) && DMDSStr(u) && [hw caseInsensitiveCompare:u] == NSOrderedSame;
        DMLog([NSString stringWithFormat:@"[dispinfo] screen %p%@ %@ scale %.2f native %@ @%.2f: configuration %@ -> CADisplay %@; hardwareIdentifier %@ the uniqueId; key %@",
               s, s == [UIScreen mainScreen] ? @" (main)" : @"", NSStringFromCGRect(s.bounds), s.scale, NSStringFromCGRect(s.nativeBounds), s.nativeScale,
               cfg ? NSStringFromClass([cfg class]) : @"none", cad ? DMDSGet(cad, @"name") : @"none", hwIsUnique ? @"EQUALS" : @"is NOT", DMDSKeyOf(hwIsUnique ? hw : u)]);
        if (cfg) DMLog([NSString stringWithFormat:@"[dispinfo]   configuration fields: %@", DMDSFields(cfg, cfgFields)]);
        id ident = cfg ? DMCall(cfg, @"identity") : nil;
        if (ident) DMLog([NSString stringWithFormat:@"[dispinfo]   identity %@: %@ (%@)", NSStringFromClass([ident class]), DMDSLine(ident),
                          DMDSFields(ident, @[@"displayID", @"type", @"rootIdentity", @"isRootIdentity", @"isExternal", @"isMainDisplay", @"connectionType", @"expectsSecureRendering", @"isCarDisplay"])]);
        if (methods && cfg) DMLog([NSString stringWithFormat:@"[dispinfo]   %@ properties: %@", NSStringFromClass([cfg class]), DMDSPropertyNames([cfg class])]);
        if (methods && ident) DMLog([NSString stringWithFormat:@"[dispinfo]   %@ properties: %@", NSStringFromClass([ident class]), DMDSPropertyNames([ident class])]);
    }
#pragma clang diagnostic pop
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        UIScreen *scr = ((UIWindowScene *)sc).screen;
        DMLog([NSString stringWithFormat:@"[dispinfo] scene %@ %p on screen %p%@ %@", NSStringFromClass([sc class]), sc, scr, scr == [UIScreen mainScreen] ? @" (main)" : @"", NSStringFromCGRect(scr.bounds)]);
    }
    id stored = (__bridge_transfer id)CFPreferencesCopyAppValue(CFSTR("SBDisplayModeSettings"), CFSTR("com.apple.springboard"));
    DMLog([NSString stringWithFormat:@"[dispinfo] SpringBoard's stored SBDisplayModeSettings (read only): %@", [stored isKindOfClass:[NSDictionary class]] ? DMDSLine(stored) : @"none"]);
    // (S6: each bar copy's visual provider: the TV's on 18.5 is SystemStatusUI's, its name read here; 16.7.7's is UIKit's _ExternalPad)
    NSMutableSet *seen = [NSMutableSet set];
    for (NSHashTable *copies in @[gCopies ?: [NSHashTable weakObjectsHashTable], gAllBarCopies ?: [NSHashTable weakObjectsHashTable]]) for (UIView *fg in copies.allObjects) {
        UIScreen *scr = fg.window.screen;
        id bar = fg.superview, vp = bar ? DMBarSizeObjectOf(bar, "visualProvider") : nil;
        Class vc = vp ? object_getClass(vp) : Nil;
        NSString *line = [NSString stringWithFormat:@"%@ | %@ | %@", scr == [UIScreen mainScreen] ? @"iPad" : @"TV", bar ? NSStringFromClass([bar class]) : @"-", vc ? NSStringFromClass(vc) : @"no provider"];
        if ([seen containsObject:line]) continue;
        [seen addObject:line];
        NSMutableArray *chain = [NSMutableArray array];
        for (Class k = vc ? class_getSuperclass(vc) : Nil; k && k != [NSObject class] && chain.count < 4; k = class_getSuperclass(k)) [chain addObject:NSStringFromClass(k)];
        Method hm = vc ? class_getClassMethod(vc, sel_registerName("height")) : NULL;
        double h = hm && !strcmp(method_getTypeEncoding(hm) ?: "", "d16@0:8") ? ((double (*)(id, SEL))objc_msgSend)((id)vc, sel_registerName("height")) : -1;
        DMLog([NSString stringWithFormat:@"[dispinfo] bar on the %@: bar %@, provider %@ (%@), +height %.1f, copy height %.1f, screen %@", scr == [UIScreen mainScreen] ? @"iPad" : @"TV",
               bar ? NSStringFromClass([bar class]) : @"-", vc ? NSStringFromClass(vc) : @"none", [chain componentsJoinedByString:@" < "], h, fg.bounds.size.height, scr ? NSStringFromCGRect(scr.bounds) : @"none"]);
    }
    if (methods) {
        const char *const classes[] = { "SBSExternalDisplayService", "SBSConnectedDisplayInfo", "SBSDisplayModeSettings", "SBExternalDisplayService", "FBSDisplayConfiguration", "CADisplay" };
        for (size_t c = 0; c < sizeof(classes) / sizeof(classes[0]); c++) DMLog([NSString stringWithFormat:@"[dispinfo] %@", DMDSMethods(classes[c], nil)]);
        DMLog([NSString stringWithFormat:@"[dispinfo] %@", DMDSMethods("BKSMousePointerService", @"isplay|osition")]);
    }
    DMDSConnectedInfo(^(NSArray *infos) {
        for (id i in infos) {
            id ident = DMDSGet(i, @"identifier"), st = DMDSGet(i, @"displayModeSettings"), mask = DMDSGet(i, @"supportedScales");
            NSString *match = @"no CADisplay";
            for (id d in DMDSCADisplays()) { id u = DMDSGet(d, @"uniqueId"); if (DMDSStr(u) && DMDSStr(ident) && [u caseInsensitiveCompare:ident] == NSOrderedSame) match = [NSString stringWithFormat:@"= CADisplay %@'s uniqueId", DMDSGet(d, @"name")]; }
            DMLog([NSString stringWithFormat:@"[dispinfo] SpringBoard's connected display: identifier %@ (%@), displayName %@, deviceName %@, size %@, mirrored %@, supportedScales %@ (bits %@), settings %@ (scale %@, overscanCompensation %@), arrangement %@",
                   ident, match, DMDSGet(i, @"displayName"), DMDSGet(i, @"deviceName"), DMDSLine(DMDSGet(i, @"size")), DMDSGet(i, @"mirrored"), mask,
                   [mask isKindOfClass:[NSNumber class]] ? DMDSScaleBits([mask unsignedLongLongValue]) : @"?", DMDSLine(st), DMDSGet(st, @"scale"), DMDSGet(st, @"overscanCompensation"), DMDSLine(DMDSGet(i, @"arrangement"))]);
        }
        DMLog([NSString stringWithFormat:@"[dispinfo] %lu connected display(s) in SpringBoard's own info; %lu CADisplay(s); %lu screen(s)", (unsigned long)infos.count, (unsigned long)DMDSCADisplays().count, (unsigned long)[UIScreen screens].count]);
    });
}

// ---- S2: dispscale ----------------------------------------------------------------------------------------------------------------------------
static id gDMDSScaleOld;            // (the settings read before our set: what restore puts back)
static NSString *gDMDSScaleDisplay; // (the display they belong to: SpringBoard's identifier)
static void DMDSScaleApply(id settings, NSString *display, NSString *why) {
    SEL set = sel_registerName("setSettings:forDisplay:options:completionHandler:");
    Method m = gDMDSClient ? class_getInstanceMethod(object_getClass(gDMDSClient), set) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m) ?: "", "v48@0:8@16@24Q32@?40")) { DMLog([NSString stringWithFormat:@"[dispscale] %@: no setter of the read types (%s)", why, m ? method_getTypeEncoding(m) : "-"]); return; }
    DMLog([NSString stringWithFormat:@"[dispscale] %@: asking SpringBoard for %@ on %@", why, DMDSLine(settings), display]);
    ((void (*)(id, SEL, id, id, unsigned long long, id))objc_msgSend)(gDMDSClient, set, settings, display, 0ULL, ^{   // (its parameters never read: none taken -- dispscale_shape reads them)
        dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[dispscale] %@: answered", why]); });
    });
}
// A raw pointer an unknown block was called with, described without taking it for an object unless it is one: NULL, a small value, a tagged pointer
// (its class), a heap block (its class), else not looked into.
static NSString *DMDSRawArg(void *p) {
    uintptr_t v = (uintptr_t)p;
    if (!p) return @"NULL";
    if ((intptr_t)v < 0) return [NSString stringWithFormat:@"%p (a tagged pointer, %s)", p, object_getClassName((__bridge id)p)];
    if (v < 0x100000000ULL) return [NSString stringWithFormat:@"%p (a small value: not an object)", p];
    if (!malloc_zone_from_ptr(p) || malloc_size(p) < 16) return [NSString stringWithFormat:@"%p (not a heap block of an object's size: not looked into)", p];
    uintptr_t isa = *(uintptr_t *)p & 0x0000000ffffffff8ULL;   // (arm64's isa mask: the class pointer, never followed before it is found among the classes)
    unsigned n = 0; BOOL known = NO;
    Class *all = objc_copyClassList(&n);
    for (unsigned i = 0; i < n && !known; i++) if ((uintptr_t)(__bridge void *)all[i] == isa) known = YES;
    free(all);
    if (!known) return [NSString stringWithFormat:@"%p (a heap block whose first word is no class: not an object)", p];
    id o = (__bridge id)p;
    return [NSString stringWithFormat:@"%p (%s: %@)", p, object_getClassName(o), DMDSLine(o)];
}
// The setter's shape as declared: every protocol whose name has ExternalDisplay and declares -setSettings:forDisplay:options:completionHandler:, with
// its extended type encoding (the classes of its objects and its completion block's own parameters), the runtime's private reader through dlsym.
static void DMDSScaleShape(BOOL call) {
    SEL set = sel_registerName("setSettings:forDisplay:options:completionHandler:");
    const char *(*ext)(Protocol *, SEL, BOOL, BOOL) = (const char *(*)(Protocol *, SEL, BOOL, BOOL))dlsym(RTLD_DEFAULT, "_protocol_getMethodTypeEncoding");
    unsigned n = 0, found = 0;
    Protocol * __unsafe_unretained *list = objc_copyProtocolList(&n);
    for (unsigned i = 0; i < n; i++) {
        const char *name = protocol_getName(list[i]);
        if (!strstr(name, "ExternalDisplay")) continue;
        for (int req = 1; req >= 0; req--) {
            struct objc_method_description d = protocol_getMethodDescription(list[i], set, req, YES);
            if (!d.name) continue;
            found++;
            DMLog([NSString stringWithFormat:@"[dispscale] shape: <%s> (%s) -setSettings:forDisplay:options:completionHandler: %s | extended: %s", name, req ? "required" : "optional", d.types ?: "?", ext ? (ext(list[i], set, req, YES) ?: "none") : "no reader"]);
        }
    }
    free(list);
    Method m = gDMDSClient ? class_getInstanceMethod(object_getClass(gDMDSClient), set) : class_getInstanceMethod(objc_getClass("SBSExternalDisplayService"), set);
    DMLog([NSString stringWithFormat:@"[dispscale] shape: %u protocol(s) declare the setter; the client's method %s", found, m ? method_getTypeEncoding(m) : "missing"]);
    if (!call) return;
    DMDSConnectedInfo(^(NSArray *infos) {
        Class SC = objc_getClass("SBSDisplayModeSettings");
        SEL init = sel_registerName("initWithScale:overscanCompensation:");
        Method im = SC ? class_getInstanceMethod(SC, init) : NULL;
        Method sm = gDMDSClient ? class_getInstanceMethod(object_getClass(gDMDSClient), set) : NULL;
        if (!im || strcmp(method_getTypeEncoding(im) ?: "", "@32@0:8Q16q24") || !sm || strcmp(method_getTypeEncoding(sm) ?: "", "v48@0:8@16@24Q32@?40")) { DMLog(@"[dispscale] shape call: the settings or the setter not of the read shape: nothing asked"); return; }
        for (id i in infos) {
            id ident = DMDSGet(i, @"identifier"), st = DMDSGet(i, @"displayModeSettings"), mask = DMDSGet(i, @"supportedScales"), cur = DMDSGet(st, @"scale"), ov = DMDSGet(st, @"overscanCompensation");
            unsigned long long bits = [mask isKindOfClass:[NSNumber class]] ? [mask unsignedLongLongValue] : 0;
            int now = [cur isKindOfClass:[NSNumber class]] ? [cur intValue] : -1;
            if (!DMDSStr(ident) || ![ov isKindOfClass:[NSNumber class]] || now < 1 || now > 15 || !(bits & (1ULL << now))) { DMLog([NSString stringWithFormat:@"[dispscale] shape call: %@: the scale in use (%@) is not listed (%llu): nothing asked", ident, cur, bits]); continue; }
            id same = nil;
            @try { same = ((id (*)(id, SEL, unsigned long long, long long))objc_msgSend)([SC alloc], init, (unsigned long long)now, [ov longLongValue]); } @catch (NSException *e) { continue; }
            DMLog([NSString stringWithFormat:@"[dispscale] shape call: %@ (forDisplay: we pass a %@; SpringBoard's info identifier is a %@): the scale in use, %d, asked again", ident, NSStringFromClass([ident class]), NSStringFromClass([DMDSGet(i, @"identifier") class]), now]);
            void (^shape)(void *, void *) = ^(void *a, void *b) {
                NSString *line = [NSString stringWithFormat:@"[dispscale] shape call: answered with %@ and %@ (%s thread)", DMDSRawArg(a), DMDSRawArg(b), pthread_main_np() ? "main" : "other"];
                dispatch_async(dispatch_get_main_queue(), ^{ DMLog(line); });
            };
            ((void (*)(id, SEL, id, id, unsigned long long, id))objc_msgSend)(gDMDSClient, set, same, ident, 0ULL, (id)shape);
        }
    });
}
static void DMDSScale(NSString *arg) {
    BOOL setting = [arg hasPrefix:@"set_"], restoring = [arg isEqualToString:@"restore"];
    int want = setting ? [[arg substringFromIndex:4] intValue] : -1;
    if (restoring) {
        if (!gDMDSScaleOld || !gDMDSScaleDisplay.length) { DMLog(@"[dispscale] restore: nothing was set by dispscale_set in this SpringBoard"); return; }
        DMDSScaleApply(gDMDSScaleOld, gDMDSScaleDisplay, @"restore");
        gDMDSScaleOld = nil; gDMDSScaleDisplay = nil;
        return;
    }
    DMDSConnectedInfo(^(NSArray *infos) {
        Class SC = objc_getClass("SBSDisplayModeSettings");
        SEL init = sel_registerName("initWithScale:overscanCompensation:");
        Method im = SC ? class_getInstanceMethod(SC, init) : NULL;
        BOOL canMake = im && !strcmp(method_getTypeEncoding(im) ?: "", "@32@0:8Q16q24");
        for (id i in infos) {
            id ident = DMDSGet(i, @"identifier"), st = DMDSGet(i, @"displayModeSettings"), mask = DMDSGet(i, @"supportedScales");
            unsigned long long bits = [mask isKindOfClass:[NSNumber class]] ? [mask unsignedLongLongValue] : 0;
            id cur = DMDSGet(st, @"scale"), ov = DMDSGet(st, @"overscanCompensation");
            // (Apple's own names: only the scales iPadOS lists for this display are made and described, nothing set. A value it does not list
            //  -- 0 -- fails SpringBoardServices' assertion in -initWithScale:overscanCompensation: and aborted SpringBoard: A12Z 18.5, d01, 08:55)
            NSMutableArray *names = [NSMutableArray array];
            for (unsigned long long v = 1; canMake && v < 16; v++) {
                if (!(bits & (1ULL << v))) continue;
                @try {
                    id o = ((id (*)(id, SEL, unsigned long long, long long))objc_msgSend)([SC alloc], init, v, 0LL);
                    [names addObject:[NSString stringWithFormat:@"%llu=%@", v, DMDSLine(DMDSGet(o, @"description"))]];
                } @catch (NSException *e) { [names addObject:[NSString stringWithFormat:@"%llu=<%@>", v, e.reason]]; }
            }
            DMLog([NSString stringWithFormat:@"[dispscale] %@ (%@): supportedScales %llu = scales %@ (Apple's names: %@); in use %@ (scale %@, overscan %@)", ident, DMDSGet(i, @"displayName"), bits, DMDSScaleBits(bits),
                   names.count ? [names componentsJoinedByString:@" | "] : (canMake ? @"none listed" : @"SBSDisplayModeSettings not of the read shape"), DMDSLine(st), cur, ov]);
            if (!setting) continue;
            if (want < 0 || want > 15 || !(bits & (1ULL << want))) { DMLog([NSString stringWithFormat:@"[dispscale] set %d on %@: REFUSED, iPadOS does not list it (scales %@)", want, ident, DMDSScaleBits(bits)]); continue; }
            if ([cur isKindOfClass:[NSNumber class]] && [cur intValue] == want) { DMLog([NSString stringWithFormat:@"[dispscale] set %d on %@: already in use, nothing asked", want, ident]); continue; }
            if (!canMake || !DMDSStr(ident) || ![ov isKindOfClass:[NSNumber class]]) { DMLog(@"[dispscale] set: the settings or the display can't be read whole: nothing asked"); continue; }
            gDMDSScaleOld = st; gDMDSScaleDisplay = ident;
            id now = nil;
            @try { now = ((id (*)(id, SEL, unsigned long long, long long))objc_msgSend)([SC alloc], init, (unsigned long long)want, [ov longLongValue]); }
            @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[dispscale] set %d: SpringBoardServices refused the settings (%@): nothing asked", want, e.reason]); gDMDSScaleOld = nil; gDMDSScaleDisplay = nil; continue; }
            DMDSScaleApply(now, ident, [NSString stringWithFormat:@"set %d", want]);
        }
        if (!infos.count) DMLog(@"[dispscale] no connected display in SpringBoard's info");
    });
}

// ---- S3: tvdesk ----------------------------------------------------------------------------------------------------------------------------------
// The TV's screen that SpringBoard's own scene is on (its shell UI: bar, Dock, windows). UIKit lists three screens for one TV on 18.5 (AirPlay[2-3],
// its shellui one and its noninteractive one, A12Z d01): the first of them held no scene and the TV read as "no stages" (11 Nov, 08:58).
static UIScreen *DMDSTV(void) {
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
        if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen && ((UIWindowScene *)sc).screen != [UIScreen mainScreen]) return ((UIWindowScene *)sc).screen;
    for (UIScreen *sc in [UIScreen screens]) if (sc != [UIScreen mainScreen]) return sc;
    return nil;
}
static void DMDSTVState(NSString *label) {
    UIScreen *tv = DMDSTV();
    if (!tv) { DMLog([NSString stringWithFormat:@"[tvdesk] %@: no TV connected", label]); return; }
    id identity = DMSMIdentityOfScreen(tv);
    id coord = DMSMCoordinator();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)sc).screen != tv) continue;
        id ctl = [coord respondsToSelector:forScene] && DMSMSigOK(coord, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:") ? ((id (*)(id, SEL, id))objc_msgSend)(coord, forScene, sc) : nil;
        id state = DMCall(DMCall(DMCall(ctl, @"contentViewController"), @"layoutContext"), @"layoutState");
        long long env = -1; id shown = nil;
        BOOL read = state && DMSMHomeStateOf(state, &env, &shown);
        NSMutableArray *names = [NSMutableArray array];
        for (id it in DMSMStageItemsMap(shown)) [names addObject:DMSMKeyText(DMSMItemKey(it)) ?: @"?"];
        DMLog([NSString stringWithFormat:@"[tvdesk] %@: TV scene %p, switcher %@, layout state %@ (read %d): environment %lld, stage %@", label, sc, ctl ? NSStringFromClass([ctl class]) : @"none",
               state ? NSStringFromClass([state class]) : @"none", read, env, shown ? [names componentsJoinedByString:@", "] : @"none"]);
    }
    NSUInteger n = 0, on = 0;
    id front = DMSMFrontStageOnDisplay(identity);
    for (id al in DMSMRecentStages()) {
        id sid = DMSMStageDisplayIdentity(al);
        if (DMSMIsMainIdentity(sid)) continue;
        n++;
        BOOL shownNow = DMSMStageShownOnDisplay(al, identity);
        if (shownNow) on++;
        NSMutableArray *names = [NSMutableArray array];
        for (id it in DMSMStageItemsMap(al)) [names addObject:DMSMKeyText(DMSMItemKey(it)) ?: @"?"];
        DMLog([NSString stringWithFormat:@"[tvdesk] %@: TV stage %lu (display %@%@): %@ -- shown %d%@", label, (unsigned long)n, DMDSLine(sid), [sid isEqual:identity] ? @", the TV screen's own" : @", NOT the TV screen's identity",
               [names componentsJoinedByString:@", "], shownNow, al == front ? @", the TV's front stage" : @""]);
    }
    DMLog([NSString stringWithFormat:@"[tvdesk] %@: %lu stage(s) on the TV kept in Stage Manager's model, %lu shown (TV screen %@, identity %@)", label, (unsigned long)n, (unsigned long)on, NSStringFromCGRect(tv.bounds), DMDSLine(identity)]);
}
// a: every window role on the TV's display set to the empty entity (role 1 too); b: a + the empty entity as the activating one; c: a + Home's
// environment mode (1). 1.8.6 asked only the activating entity (Home Screen's or the empty one) and the mode, which changed nothing on the TV.
static void DMDSTVEmpty(NSString *how) {
    UIScreen *tv = DMDSTV();
    id identity = tv ? DMSMIdentityOfScreen(tv) : nil, cfg = tv && [tv respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(tv, @"displayConfiguration") : nil;
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance"), empty = DMSMEmptyEntity();
    SEL sel = NSSelectorFromString(@"requestTransitionWithOptions:displayConfiguration:builder:");
    if (!tv || !identity || !cfg || !empty || ![ws respondsToSelector:sel] || !DMSMSigOK(ws, sel, DMSMSigRequestOnDisplay(), "requestTransitionWithOptions:displayConfiguration:builder:")) {
        DMLog([NSString stringWithFormat:@"[tvdesk] empty_%@: not asked (TV %d, identity %d, configuration %d, empty entity %d)", how, tv != nil, identity != nil, cfg != nil, empty != nil]);
        return;
    }
    DMDSTVState([NSString stringWithFormat:@"before empty_%@", how]);
    NSMutableArray<NSNumber *> *roles = [NSMutableArray arrayWithObjects:@1, @2, @4, nil];
    size_t nr = 0; const long long *list = DMSMRepairRoleList(&nr);
    for (size_t i = 0; i < nr; i++) if (list[i] != 3 && ![roles containsObject:@(list[i])]) [roles addObject:@(list[i])];
    [roles sortUsingSelector:@selector(compare:)];
    BOOL act = [how isEqualToString:@"b"], mode = [how isEqualToString:@"c"];
    __block BOOL built = NO, wrote = NO;
    __block NSString *what = @"-";
    void (^builder)(id) = ^(id req) {
        built = YES;
        SEL lab = NSSelectorFromString(@"setEventLabel:"), mod = NSSelectorFromString(@"modifyApplicationContext:");
        if ([req respondsToSelector:lab] && DMSMSigOK(req, lab, DMSMSigVoidObj(), "setEventLabel:")) ((void (*)(id, SEL, id))objc_msgSend)(req, lab, @"MSBDSpikeTVEmpty");
        if (![req respondsToSelector:mod] || !DMSMSigOK(req, mod, DMSMSigVoidObj(), "modifyApplicationContext:")) return;
        ((void (*)(id, SEL, id))objc_msgSend)(req, mod, ^(id ctx) {
            if (!DMSMCtxCanWrite(ctx)) return;
            SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
            NSMutableArray *done = [NSMutableArray array];
            @try {
                for (NSNumber *r in roles) { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, empty, r.longLongValue); [done addObject:r]; }
                SEL setAct = NSSelectorFromString(@"setActivatingEntity:"), setMode = NSSelectorFromString(@"setRequestedUnlockedEnvironmentMode:");
                if (act && [ctx respondsToSelector:setAct] && DMSMSigOK(ctx, setAct, DMSMSigVoidObj(), "setActivatingEntity:")) ((void (*)(id, SEL, id))objc_msgSend)(ctx, setAct, empty);
                if (mode && [ctx respondsToSelector:setMode] && DMSMSigOK(ctx, setMode, DMSMSigVoidLong(), "setRequestedUnlockedEnvironmentMode:")) ((void (*)(id, SEL, long long))objc_msgSend)(ctx, setMode, 1LL);
                DMSMCtxMarkOurs(ctx);
                wrote = YES;
            } @catch (NSException *x) { DMLog([NSString stringWithFormat:@"[tvdesk] empty_%@: a write raised %@", how, x.reason]); }
            what = [NSString stringWithFormat:@"roles %@ empty%@%@", [done componentsJoinedByString:@","], act ? @", the empty entity activating" : @"", mode ? @", environment mode 1" : @""];
        });
    };
    @try {
        BOOL taken = ((BOOL (*)(id, SEL, unsigned long long, id, id))objc_msgSend)(ws, sel, 0ULL, cfg, builder);
        DMLog([NSString stringWithFormat:@"[tvdesk] empty_%@ on the TV: taken %d, built %d, written %d (%@)", how, taken, built, wrote, what]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[tvdesk] empty_%@: the request raised %@", how, e.reason]); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDSTVState([NSString stringWithFormat:@"1.5 s after empty_%@", how]); });
}

// ---- S5: dockhide_tv ---------------------------------------------------------------------------------------------------------------------------
static void DMDSDockState(NSString *label) {
    Class dw = objc_getClass("SBFloatingDockWindow");
    for (UIWindow *w in DMAllWindows()) {
        if (!dw || ![w isKindOfClass:dw]) continue;
        UIView *dock = nil;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        for (NSUInteger i = 0; i < todo.count && i < 300 && !dock; i++) {
            UIView *v = todo[i];
            if ([NSStringFromClass([v class]) hasSuffix:@"FloatingDockView"]) dock = v; else [todo addObjectsFromArray:v.subviews];
        }
        UIScreen *scr = w.screen;
        CGRect on = dock ? [dock convertRect:dock.bounds toCoordinateSpace:(scr ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull;
        CALayer *pl = dock.layer.presentationLayer ?: dock.layer;
        BOOL off = dock && scr && CGRectGetMinY(on) >= CGRectGetMaxY(scr.bounds) - 1;
        DMLog([NSString stringWithFormat:@"[dockhide] %@: Dock window on the %@ (%@): hidden %d alpha %.2f; dock view %@ at %@ (presented %@), alpha %.2f hidden %d -> %@", label,
               scr == [UIScreen mainScreen] ? @"iPad" : @"TV", NSStringFromCGRect(scr.bounds), w.hidden, w.alpha, dock ? NSStringFromClass([dock class]) : @"none",
               NSStringFromCGRect(on), NSStringFromCGRect(pl.frame), dock.alpha, dock.hidden, !dock ? @"?" : (w.hidden || dock.hidden || dock.alpha < 0.05 || off ? @"HIDDEN" : @"shown")]);
    }
    for (UIScreen *sc in [UIScreen screens]) {
        CGSize size = CGSizeZero;
        CGRect a = DMSMUsableAreaForIdentity(DMSMIdentityOfScreen(sc), &size);
        DMLog([NSString stringWithFormat:@"[dockhide] %@: our stage area on the %@: %@ of %@", label, sc == [UIScreen mainScreen] ? @"iPad" : @"TV", NSStringFromCGRect(a), NSStringFromCGSize(size)]);
    }
}
static void DMDSDockHide(int how) {
    gDMDockHideTVTest = how;
    DMLog([NSString stringWithFormat:@"[dockhide] the in-app Dock answer forced %@", how == 1 ? @"YES for a stage on the TV only" : how == 2 ? @"YES for the iPad's stage only" : @"off (as built)"]);
    DMDockAutoHideSMPass();   // (the iPad's stage laid out again: its modifier asked anew)
    UIScreen *tv = DMDSTV();
    id identity = tv ? DMSMIdentityOfScreen(tv) : nil, front = identity ? DMSMFrontStageOnDisplay(identity) : nil;
    NSString *key = nil;
    for (id it in DMSMStageItemsMap(front)) { key = DMSMItemKey(it); if (key) break; }
    if (key) DMLog([NSString stringWithFormat:@"[dockhide] the TV's stage laid out again through %@: %d", DMSMKeyText(key), DMSMRequestWindow(key, nil, -1)]);
    else DMLog(@"[dockhide] no window on the TV to lay its stage out again");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDSDockState([NSString stringWithFormat:@"1.5 s after dockhide_tv_%d", how]); });
}

// ---- S4: tvhover -------------------------------------------------------------------------------------------------------------------------------
@interface MSBDSpikeHoverSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation MSBDSpikeHoverSink
- (void)hover:(UIHoverGestureRecognizer *)g {
    static CFTimeInterval last = 0; static long lastState = -1; static void *lastView = NULL;
    CFTimeInterval now = CACurrentMediaTime();
    if ((long)g.state == lastState && (__bridge void *)g.view == lastView && now - last < 0.5) return;
    last = now; lastState = (long)g.state; lastView = (__bridge void *)g.view;
    UIView *v = g.view;
    CGPoint p = [g locationInView:v];
    UIScreen *scr = [v isKindOfClass:[UIWindow class]] ? ((UIWindow *)v).screen : v.window.screen;   // (its recognizers sit on the TV's windows: a window's -window is nil)
    CGPoint s = scr ? [v convertPoint:p toCoordinateSpace:scr.coordinateSpace] : p;
    id svc = DMCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
    SEL gp = sel_registerName("globalPointerPosition");
    Method m = svc ? class_getInstanceMethod(object_getClass(svc), gp) : NULL;
    CGPoint gpos = m && !strcmp(method_getTypeEncoding(m) ?: "", "{CGPoint=dd}16@0:8") ? ((CGPoint (*)(id, SEL))objc_msgSend)(svc, gp) : CGPointMake(-1, -1);
    DMLog([NSString stringWithFormat:@"[tvhover] %@ on the %@: state %ld at %.0f,%.0f (screen points %.0f,%.0f of %.0f x %.0f); backboardd's global pointer %.0f,%.0f",
           NSStringFromClass([v class]), scr == [UIScreen mainScreen] ? @"iPad" : @"TV", (long)g.state, p.x, p.y, s.x, s.y, scr.bounds.size.width, scr.bounds.size.height, gpos.x, gpos.y]);
}
@end
static NSMutableArray<UIHoverGestureRecognizer *> *gDMDSHovers;
static MSBDSpikeHoverSink *gDMDSHoverSink;
static void DMDSHover(BOOL on) {
    for (UIHoverGestureRecognizer *g in gDMDSHovers) [g.view removeGestureRecognizer:g];
    NSUInteger removed = gDMDSHovers.count;
    gDMDSHovers = [NSMutableArray array];
    if (!on) { DMLog([NSString stringWithFormat:@"[tvhover] off: %lu recognizer(s) removed", (unsigned long)removed]); return; }
    if (!gDMDSHoverSink) gDMDSHoverSink = [MSBDSpikeHoverSink new];
    NSMutableArray *names = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) {
        if (!w.screen || w.screen == [UIScreen mainScreen] || w.hidden) continue;
        UIHoverGestureRecognizer *g = [[UIHoverGestureRecognizer alloc] initWithTarget:gDMDSHoverSink action:@selector(hover:)];
        g.cancelsTouchesInView = NO; g.delaysTouchesBegan = NO; g.delaysTouchesEnded = NO;
        [w addGestureRecognizer:g];
        [gDMDSHovers addObject:g];
        [names addObject:[NSString stringWithFormat:@"%@ %@ level %.0f", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), w.windowLevel]];
    }
    DMLog([NSString stringWithFormat:@"[tvhover] on: %lu SpringBoard window(s) on the TV watched: %@", (unsigned long)names.count, [names componentsJoinedByString:@" | "]]);
    DMLog([NSString stringWithFormat:@"[tvhover] %@", DMDSMethods("BKSMousePointerService", @"isplay|osition")]);
}

// R6 (row 8.1, 1.8.7 commit 8): what sizes a TV's status bar on 18.5. The TV's text and items take the TV's own Menu Bar Size but its bar copy
// keeps the iPad's height; the TV provider's +height is not what sizes it. dispbarh: each window scene's status bar manager (its class chain and what
// its height getters answer), the methods that could size a bar, and every bar copy on another display with its ancestors up to its window (class,
// frame, autoresizing, who lays it out). dispbarh_trace: the same getters asked again for the TV with every provider +height call's caller named
// (DMDSBarHTrace, from the provider hooks); dispbarh_watch_<s>: for s seconds, every +height call's caller chain once (and from SpringBoard's start
// when /tmp/msb-barhtrace was there at the first ask: read once). Read-only: nothing is set, nothing is answered differently. The callers seen are
// kept on the main thread only: a +height asked on another thread hands its callers over to the main queue (review: an NSMutableSet changed from any
// thread while the trigger replaced it could crash SpringBoard in exactly the reading the rows run).
static int gDMDSBarHTraceNow = 0;
static CFTimeInterval gDMDSBarHWatchUntil = 0;
static NSMutableSet<NSString *> *gDMDSBarHSeen;   // (main thread only)
static int gDMDSBarHFlag = -1;   // (/tmp/msb-barhtrace, read once: no file look on every +height)
static void DMDSBarHTrace(Class c, double stock, double answer) {
    BOOL mainThread = pthread_main_np() != 0;
    BOOL now = gDMDSBarHTraceNow > 0 && mainThread;
    if (!now) {
        static dispatch_once_t once;
        dispatch_once(&once, ^{ gDMDSBarHFlag = DMTestFlagNow("/tmp/msb-barhtrace") ? 1 : 0; });
        if (!(CACurrentMediaTime() < gDMDSBarHWatchUntil || gDMDSBarHFlag == 1)) return;
    }
    NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses];
    NSMutableString *sig = [NSMutableString stringWithFormat:@"%s", class_getName(c)];
    for (NSUInteger i = 1; i < ret.count && i < 10; i++) [sig appendFormat:@" %llx", ret[i].unsignedLongLongValue];
    NSString *head = [NSString stringWithFormat:@"[barhtrace] %@+[%s height] iOS %.1f, answered %.1f (%s thread); callers:", now ? @"" : @"(watch) ", class_getName(c), stock, answer, mainThread ? "main" : "other"];
    if (now) { DMLog(head); for (NSUInteger i = 1; i < ret.count && i < 13; i++) DMSymbolize(ret[i].unsignedLongLongValue); return; }
    NSString *key = [sig copy];
    dispatch_async(dispatch_get_main_queue(), ^{   // (the set is touched here only)
        if (!gDMDSBarHSeen) gDMDSBarHSeen = [NSMutableSet set];
        if ([gDMDSBarHSeen containsObject:key] || gDMDSBarHSeen.count >= 80) return;
        [gDMDSBarHSeen addObject:key];
        DMLog(head); for (NSUInteger i = 1; i < ret.count && i < 13; i++) DMSymbolize(ret[i].unsignedLongLongValue);
    });
}
// A getter's answer as text, its types read first: a double, a CGRect, a BOOL / integer, an object (its class); "<none>" when it does not answer.
static NSString *DMDSCall(id o, const char *name, long arg) {
    if (!o) return @"(nil)";
    SEL s = sel_registerName(name);
    Method m = class_getInstanceMethod(object_getClass(o), s);
    if (!m) return @"<none>";
    const char *t = method_getTypeEncoding(m) ?: "";
    unsigned args = method_getNumberOfArguments(m);
    @try {
        if (args == 2 && t[0] == 'd') return [NSString stringWithFormat:@"%.2f", ((double (*)(id, SEL))objc_msgSend)(o, s)];
        if (args == 3 && t[0] == 'd' && strstr(t, "q16")) return [NSString stringWithFormat:@"%.2f", ((double (*)(id, SEL, long))objc_msgSend)(o, s, arg)];
        if (args == 2 && !strncmp(t, "{CGRect=", 8)) return NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(o, s));
        if (args == 3 && !strncmp(t, "{CGRect=", 8) && strstr(t, "q")) return NSStringFromCGRect(((CGRect (*)(id, SEL, long))objc_msgSend)(o, s, arg));
        if (args == 3 && !strncmp(t, "{CGRect=", 8) && strstr(t, "d")) return NSStringFromCGRect(((CGRect (*)(id, SEL, double))objc_msgSend)(o, s, (double)arg));
        if (args == 2 && !strncmp(t, "{CGSize=", 8)) return NSStringFromCGSize(((CGSize (*)(id, SEL))objc_msgSend)(o, s));
        if (args == 2 && (t[0] == 'B' || t[0] == 'c' || t[0] == 'q' || t[0] == 'Q' || t[0] == 'i')) return [NSString stringWithFormat:@"%ld", ((long (*)(id, SEL))objc_msgSend)(o, s)];
        if (args == 2 && t[0] == '@') { id v = ((id (*)(id, SEL))objc_msgSend)(o, s); return v ? [NSString stringWithFormat:@"<%@ %p>", NSStringFromClass([v class]), v] : @"(nil)"; }
    } @catch (NSException *e) { return [NSString stringWithFormat:@"<%@>", e.reason]; }
    return [NSString stringWithFormat:@"<types %s>", t];
}
static NSString *DMDSClassChain(id o) {
    NSMutableArray *a = [NSMutableArray array];
    for (Class k = o ? object_getClass(o) : Nil; k && k != [NSObject class]; k = class_getSuperclass(k)) [a addObject:NSStringFromClass(k)];
    return [a componentsJoinedByString:@" < "];
}
static void DMDSBarHeights(BOOL trace) {
    UIScreen *main = [UIScreen mainScreen];
    id tvMgr = nil; UIView *tvBar = nil;
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)sc;
        BOOL tv = ws.screen && ws.screen != main;
        id mgr = nil; @try { mgr = ws.statusBarManager; } @catch (id e) {}
        if (tv && mgr && !tvMgr && [NSStringFromClass([ws class]) hasPrefix:@"SB"]) tvMgr = mgr;
        NSMutableArray *vals = [NSMutableArray array];
        for (NSString *n in @[@"statusBarHeight", @"statusBarFrame", @"isStatusBarHidden", @"statusBarWindow", @"statusBarWindowFrame", @"statusBar", @"statusBarOrientation", @"_isEmbeddedDisplay", @"layoutManager", @"reusePool", @"defaultStatusBarHeightInOrientation:", @"_defaultStatusBarHeightInOrientation:", @"statusBarHeightForOrientation:"])
            [vals addObject:[NSString stringWithFormat:@"%@=%@", n, DMDSCall(mgr, n.UTF8String, 3)]];
        DMLog([NSString stringWithFormat:@"[barh] scene %@ %p on %@ %@ | manager %@ | %@", NSStringFromClass([ws class]), ws, tv ? @"the TV" : (ws.screen == main ? @"the iPad" : @"no screen"), NSStringFromCGRect(ws.screen.bounds), DMDSClassChain(mgr), [vals componentsJoinedByString:@"; "]]);
    }
    if (!trace) {
        for (NSString *cn in @[@"UIStatusBarManager", @"SBWindowSceneStatusBarManager", @"STUIStatusBar_Wrapper", @"STUIStatusBar", @"UIStatusBar_Base", @"UIStatusBar_Modern", @"STUIStatusBarVisualProvider_ExternalPad", @"STUIStatusBarVisualProvider_Pad", @"SBStatusBarReusePool", @"_UIStatusBarVisualProvider_ExternalPad"])
            DMLog([NSString stringWithFormat:@"[barh] %@", DMDSMethods(cn.UTF8String, @"eight|ize|rame|rovider|creen|ayout")]);
    }
    for (UIView *fg in gAllBarCopies.allObjects) {
        UIWindow *w = fg.window;
        if (!w || !w.screen || w.screen == main) continue;
        UIView *bar = fg.superview;
        if (!tvBar) tvBar = bar;
        id vp = bar ? DMBarSizeObjectOf(bar, "visualProvider") : nil;
        NSMutableArray *chain = [NSMutableArray array];
        for (UIView *v = fg; v; v = v.superview)
            [chain addObject:[NSString stringWithFormat:@"%@ %@ ar%lu tamic%d", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), (unsigned long)v.autoresizingMask, v.translatesAutoresizingMaskIntoConstraints]];
        DMLog([NSString stringWithFormat:@"[barh] TV copy %p in %@ (level %.0f, scene %p): provider %@ (+height %@), bar intrinsic %@ | %@", fg, NSStringFromClass([w class]), w.windowLevel, w.windowScene,
               vp ? NSStringFromClass([vp class]) : @"-", vp ? DMDSCall((id)[vp class], "height", 0) : @"-", bar ? NSStringFromCGSize(bar.intrinsicContentSize) : @"-", [chain componentsJoinedByString:@" < "]]);
        for (UIView *v = bar; v && v != w; v = v.superview) {
            NSString *cn = NSStringFromClass([v class]);
            if (![cn containsString:@"StatusBar"]) continue;
            DMLog([NSString stringWithFormat:@"[barh]   %@: %@", cn, DMDSFields(v, @[@"statusBar", @"styleRequest", @"orientation", @"_statusBarHeight", @"currentHeight", @"targetScreen", @"_targetScreen", @"visualProviderInfo", @"_effectiveTargetScreen", @"statusBarFrame"])]);
        }
    }
    if (!trace) return;
    gDMDSBarHTraceNow++;
    @try {
        DMLog([NSString stringWithFormat:@"[barhtrace] the TV's manager %p (%@): statusBarHeight", tvMgr, tvMgr ? NSStringFromClass([tvMgr class]) : @"none"]);
        DMLog([NSString stringWithFormat:@"[barhtrace] = %@", DMDSCall(tvMgr, "statusBarHeight", 0)]);
        DMLog(@"[barhtrace] the TV's manager: defaultStatusBarHeightInOrientation: 3");
        DMLog([NSString stringWithFormat:@"[barhtrace] = %@", DMDSCall(tvMgr, "defaultStatusBarHeightInOrientation:", 3)]);
        DMLog(@"[barhtrace] the TV's manager: statusBarFrame");
        DMLog([NSString stringWithFormat:@"[barhtrace] = %@", DMDSCall(tvMgr, "statusBarFrame", 0)]);
        DMLog([NSString stringWithFormat:@"[barhtrace] the TV's bar %@: intrinsicContentSize", tvBar ? NSStringFromClass([tvBar class]) : @"none"]);
        DMLog([NSString stringWithFormat:@"[barhtrace] = %@", tvBar ? NSStringFromCGSize(tvBar.intrinsicContentSize) : @"-"]);
    } @finally {
        gDMDSBarHTraceNow--;
    }
}

static BOOL DMDispSpikeTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"dispbarh"] || [cmd isEqualToString:@"dispbarh_trace"]) { DMDSBarHeights([cmd hasSuffix:@"_trace"]); return YES; }
    if ([cmd hasPrefix:@"dispbarh_watch_"]) {
        double s = MAX(1.0, MIN(120.0, [[cmd substringFromIndex:15] doubleValue]));
        gDMDSBarHSeen = [NSMutableSet set]; gDMDSBarHWatchUntil = CACurrentMediaTime() + s;
        DMLog([NSString stringWithFormat:@"[barhtrace] watching every provider +height call's callers for %.0f s", s]);
        return YES;
    }
    if ([cmd isEqualToString:@"dispinfo"] || [cmd isEqualToString:@"dispinfo_methods"]) { DMDSInfo([cmd hasSuffix:@"_methods"]); return YES; }
    if ([cmd isEqualToString:@"dispscale_shape"] || [cmd isEqualToString:@"dispscale_shape_call"]) { DMDSScaleShape([cmd hasSuffix:@"_call"]); return YES; }
    if ([cmd hasPrefix:@"dispscale_"]) { DMDSScale([cmd substringFromIndex:10]); return YES; }
    if ([cmd isEqualToString:@"tvdesk_state"]) { DMDSTVState(@"now"); return YES; }
    if ([cmd hasPrefix:@"tvdesk_empty_"]) {
        NSString *how = [cmd substringFromIndex:13];
        if ([@[@"a", @"b", @"c"] containsObject:how]) DMDSTVEmpty(how); else DMLog(@"[tvdesk] empty_<a|b|c>");
        return YES;
    }
    if ([cmd isEqualToString:@"dockhide_state"]) { DMDSDockState(@"now"); return YES; }
    if ([cmd hasPrefix:@"dockhide_tv_"]) { DMDSDockHide(MAX(0, MIN(2, [[cmd substringFromIndex:12] intValue]))); return YES; }
    if ([cmd isEqualToString:@"tvhover_on"] || [cmd isEqualToString:@"tvhover_off"]) { DMDSHover([cmd hasSuffix:@"_on"]); return YES; }
    return NO;
}
#endif
// ==== END SECTION: DisplaySpike.h ====
#endif

// ---- External display notice (2026-09-26): once ever, when a TV becomes a screen of its own while windowing is on -----------------------------
// iPadOS 16 with an extended display (TrollPad's external display option, or Stage Manager): the TV gets SpringBoard's own UI and our status bar,
// but the window engines' windows stay on the iPad. A one-time note says so and how to use apps on the TV. Only when a status bar copy of ours is
// really on another screen (plain mirroring -- the only kind on iPadOS 15 -- has none), windowing is on and an engine runs (never in the stock
// mode: this is the full mode's tick). Waits while locked, the Cover Sheet, Control Center, the App Switcher, a menu or another alert of ours is up;
// put away on lock like every alert of ours (AlertQueue.h). The pref is set as it appears: it never comes back. Debug: `extnotice_show`/`_reset`.
static UIWindow *gExtNoticeWindow;
static BOOL DMExtDisplayConnected(void) {
    for (UIView *fg in gCopies.allObjects) if (fg.window && DMExternalScreenOf(fg)) return YES;
    return NO;
}
static void DMCheckExtDisplayNotice(void) {
    static int state = 0;   // 0 not looked at yet, 1 not shown yet, 2 done (shown before, or not for this iPad)
    static double looked = -1.0;
    BOOL forced = gExtNoticeForce;
    if (gExtNoticeWindow || (state == 2 && !forced)) return;
    if (!MSBDIdleEvery(&looked, CACurrentMediaTime(), 0.85) && !forced) return;   // (once a second)
    if (state == 0) {
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16 || DMWelcomePref(CFSTR("extDisplayNoticeShown"))) { state = 2; if (!forced) return; }
        else state = 1;
    }
    if (!forced) {
        if (!DMExtDisplayConnected() || !DMWindowingEnabled() || DMActiveEngine() == DMEngineNone) return;
        if (DMSMEngine()) return;   // (its text is about the other engines: Stage Manager's windows do move between displays)
        NSString *blocker = nil;
        if (DMProcessAge() < 10.0) blocker = @"SpringBoard starting";
        else if (!DMScreenOnAndUnlocked() || DMCoverSheetShown() || MSBDAlertLockedOrCovered()) blocker = @"locked or covered";
        else if (DMSwitcherVisible() || DMControlCenterActive()) blocker = @"App Switcher / Control Center";
        else if (gOverlay) blocker = @"a menu";
        else if (gWelcomeWindow || gEngineWarningWindow || gRestoringWindows || MSBDAlertBusy(nil)) blocker = @"another alert / window restore";
        if (blocker) {
            static NSString *logged = nil;
            if (![blocker isEqualToString:logged]) { logged = blocker; DMLog([NSString stringWithFormat:@"[extnotice] waiting: %@", blocker]); }
            return;
        }
    }
    gExtNoticeForce = NO;
    state = 2;
    DMWelcomeSetPref(CFSTR("extDisplayNoticeShown"), kCFBooleanTrue);   // (set as it appears: whatever happens next, it is never shown again)
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0); DMSnapInvalidate();   // (marked: other alerts of ours wait for it; on the iPad)
    gExtNoticeWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"External Display"
        message:[NSString stringWithFormat:@"Apps you open on this display open there, where iPadOS places them. Windows stay on the iPad, and an app that has a window there comes forward there. For windows you arrange yourself on this display too, turn off Enable Windowing in %@ and use Stage Manager.", MSBDWindowsSettingsPath()]   // (1.6.0: Enable Windowing is on the Windows & Multitasking page)
        preferredStyle:UIAlertControllerStyleAlert];
    void (^close)(NSString *) = ^(NSString *how) {
        if (!gExtNoticeWindow) return;
        gExtNoticeWindow.hidden = YES; gExtNoticeWindow = nil;
        DMLog([NSString stringWithFormat:@"[extnotice] closed: %@", how]);
    };
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { close(@"OK"); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Open Settings" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { close(@"Open Settings"); DMOpenStatusBarSettings(3); }]];   // (the Windows & Multitasking page: Enable Windowing is there since 1.6.0)
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ gExtNoticeWindow = nil; DMLog(@"[extnotice] put away: locked (counts as shown)"); });
    DMLog([NSString stringWithFormat:@"[extnotice] shown%@", forced ? @" (debug trigger)" : @""]);
}

// ---- each display's own menu bar (1.8.8.2, B69, KT 21 Nov 2026) --------------------------------------------------------------------------------
// Every copy of the menu bar (the iPad's, a TV's, a full-screen card's strip) was laid out from one global answer: the active app, the most recently
// used window on ANY display (DMSMFrontWindowKeyNow), and one lights decision, the iPad's full-screen window (DMWindowsOwnStatusBar). So the TV's
// bar named the app opened on the iPad and drew its traffic lights, the iPad's bar named a TV window's app, and a TV window in full screen had its
// lights on no bar (tv-parity-audit R2 and row 9; KT 21 Nov, the A12Z with the TV: "when the agent opens an app on the ipad, ... the app name also
// appears on tv status bar, as well as its traffic lights"). KT's rule: each display's bar is its own, at full strength -- the front window of its
// own display, that app's name and menus (Finder with no window there), and a window's lights only on its own display's bar. The one active app
// (the keyboard, the coloured window lights, Command-Tab, the Dock) is as it was. The choice: common/BarFront.h (tools/test-barfront.sh). With the
// iPad alone -- no copy of ours on another display, which plain mirroring and iPadOS 15 never have -- or with the crash guard's piece off, every
// copy takes 1.8.8's answer by the same calls in the same order (DMBarFrontToday).
#define MSBD_BAR_FRONT_PIECE "barPerDisplay"   // (no Settings row: the crash guard turns it off as a piece, its target in tools/crashmap-rules.txt, until Turn Back On)
static BOOL DMBarFrontSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped(MSBD_BAR_FRONT_PIECE); return s != 0; }
// The other display a copy of ours is on now (an extended display: a TV); nil with the iPad alone.
static UIScreen *DMBarFrontTV(void) {
    for (UIView *fg in gCopies.allObjects) { UIScreen *s = fg.window ? DMExternalScreenOf(fg) : nil; if (s) return s; }
    return nil;
}
// 1.8.8's answer: the active app (none while our own window is the active one: *native), and whether it is a window -- its own title bar has the
// lights, none in the bar -- a window on its way back after the unlock too (Aerial 5).
static int DMBarFrontToday(SBApplication **app, BOOL *noLights, BOOL *native) {
    *native = DMNativeActiveApp() != nil;
    *app = *native ? nil : DMActiveApp();
    *noLights = DMWindowsOwnStatusBar() || (*app && !DMFrontApp() && DMA5ComingBackTop());
    return kMSBDBarFrontActive;
}
// A display's own switcher, read as the title bars read it (DMSwitcherEnvOfScene: where its transition goes, else where it is): its environment and
// its stage (the recent stages' own object where it is one of them). NO when it can't be read. Once per tick scope per screen, as the front window
// (the layout asks it for every copy, the tick for the bars' signature: CR8); dropped with it (DMSnapForgetSMFront, our own model changes).
static __weak UIScreen *gDMSnapBarScreen[2];
static BOOL gDMSnapBarKnown[2], gDMSnapBarRead[2];
static BOOL gDMSnapBarGoing[2];   // (as last read: a transition was on its way there)
static long long gDMSnapBarEnv[2];
static id gDMSnapBarStage[2];
static void DMBarFrontForget(void) { for (int i = 0; i < 2; i++) { gDMSnapBarKnown[i] = NO; gDMSnapBarStage[i] = nil; } }
static BOOL DMBarFrontSwitcherOn(UIScreen *screen, long long *env, id *stage) {
    *env = 0; *stage = nil;
    if (!screen) return NO;
    int i = screen == [UIScreen mainScreen] ? 0 : 1;
    if (gDMSnapDepth && gDMSnapBarKnown[i] && gDMSnapBarScreen[i] == screen) { *env = gDMSnapBarEnv[i]; *stage = gDMSnapBarStage[i]; return gDMSnapBarRead[i]; }
    BOOL read = NO, settled = NO; long long e = 0; id st = nil;
    id c = DMSwitcherController();
    SEL forScene = NSSelectorFromString(@"switcherControllerForWindowScene:");
    if ([c respondsToSelector:forScene] && DMSMSigOK(c, forScene, DMSMSigObjObj(), "switcherControllerForWindowScene:")) {
        @try {
            for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
                if (![sc isKindOfClass:[UIWindowScene class]] || (((UIWindowScene *)sc).screen ?: [UIScreen mainScreen]) != screen) continue;
                id lc = DMSwitcherObjCall(DMSwitcherObjCall(((id (*)(id, SEL, id))objc_msgSend)(c, forScene, sc), @"contentViewController"), @"layoutContext");
                id going = DMSwitcherObjCall(lc, @"transitioningToLayoutState");
                id state = going ?: DMSwitcherObjCall(lc, @"layoutState");
                if (DMSMHomeStateOf(state, &e, &st)) { read = YES; settled = going == nil; break; }
                e = 0; st = nil;
            }
        } @catch (NSException *x) { read = NO; e = 0; st = nil; }
    }
    gDMSnapBarGoing[i] = read && !settled;
    if (read && st) {
        BOOL inModel = NO;
        for (id al in DMSMRecentStages()) if (al == st || [al isEqual:st]) { st = al; inModel = YES; break; }
        // (B86: a stage taken out of Stage Manager's model -- the TV desktop's last window closed, DMSMWindowActionAs -- stayed named by that display's
        //  settled layout state until its next transition, and its bar named the quit app for minutes: none of its windows left on that display, it is
        //  shown nowhere, its empty desktop is. A stage still on its way in is the transition's: as it is)
        if (MSBDShownStageGone(settled, inModel, !inModel && DMSMStageShownOnDisplay(st, DMSMIdentityOfScreen(screen)))) st = nil;
    }
    if (gDMSnapDepth) { gDMSnapBarScreen[i] = screen; gDMSnapBarKnown[i] = YES; gDMSnapBarRead[i] = read; gDMSnapBarEnv[i] = e; gDMSnapBarStage[i] = st; if (!gDMSMModelChanged) gDMSMModelChanged = DMSnapForgetSMFront; }
    *env = e; *stage = st;
    return read;
}
static BOOL DMBarFrontStageHas(id stage, NSString *bundle) {   // (an app's window is in that stage)
    if (!bundle.length) return NO;
    for (id it in DMSMStageItemsMap(stage)) if ([DMSMItemBundle(it) isEqualToString:bundle]) return YES;
    return NO;
}
// The front a copy on that display shows (common/BarFront.h's way; tv nil: the iPad's): *app the app it names (nil: Finder, or our own window's name
// while *native), *key that front's window (the Stage Manager engine; nil for 1.8.8's answer on the iPad, whose lights act as before: DMLightAction),
// *noLights the bar shows no lights for it (a window, which has its own; or lights that would act on another app than the one it names).
// (noinline: a function of its own in a release build, so the crash map has it under its own piece, not under the bar's layout: Stock status bar)
__attribute__((noinline)) static int DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native) {
    *app = nil; *key = nil; *noLights = NO; *native = NO;
#if MSBD_EXT15
    if (DM_DISPDESK && tv && MSBDSceneDeskBarOurs(tv)) { *noLights = YES; return kMSBDBarFrontActive; }   // (our desktop or a window of ours is the active one there: Finder, as on a Mac)
#endif
    if ((!tv && !DMBarFrontTV()) || DMBarFrontSkipped()) return DMBarFrontToday(app, noLights, native);   // (the iPad alone, or the piece off)
    DM_FEATURE_MARK("bar-per-display");
    BOOL onTV = tv != nil, sm = DMSMEngine();
    if (!onTV && (DMNativeActiveApp() || (!sm && DMWindowsOwnStatusBar()))) return DMBarFrontToday(app, noLights, native);   // (our own window, an engine's windows: the iPad's)
    long long env = 0; id shown = nil;
    BOOL read = DMBarFrontSwitcherOn(onTV ? tv : [UIScreen mainScreen], &env, &shown);
    BOOL shows = read && env == 3 && shown != nil;
    // The active window's display: the Stage Manager engine's is the display in use (as DMSMFrontWindowKeyNow takes it: B81, DMBarFrontInUseIdentity --
    // the most recent stage's until the user touches or clicks a window on the other display); the other engines' is the TV's when SpringBoard's front
    // app -- not one of their windows, which are the iPad's -- is in the stage the TV shows.
    NSString *activeKey = nil; SBApplication *activeApp = nil; BOOL activeHere = NO, activeInShown = NO;
    if (sm) {
        activeKey = DMSMFrontWindowKey();
        id at = DMBarFrontInUseIdentity();
        activeHere = onTV ? (at && [at isEqual:DMSMIdentityOfScreen(tv)]) : DMSMIsMainIdentity(at);
        activeInShown = shows && activeKey.length && DMSMItemFor(shown, activeKey, nil) != nil;
    } else {
        activeApp = DMActiveApp();
        NSString *ab = [activeApp bundleIdentifier];
        long long te = env; id ts = shown; BOOL tr = read;
        if (!onTV) tr = DMBarFrontSwitcherOn(DMBarFrontTV(), &te, &ts);
        BOOL onTVNow = ab.length && !DMWindowsOwnStatusBar() && tr && te == 3 && DMBarFrontStageHas(ts, ab);
        activeHere = onTV ? onTVNow : !onTVNow;
        activeInShown = shows && DMBarFrontStageHas(shown, ab);
    }
    int way = MSBDBarFrontWay(YES, onTV, activeHere, sm, read, env, shows, activeInShown);
    if (way == kMSBDBarFrontNone) return way;
    if (way == kMSBDBarFrontActive && !onTV) return DMBarFrontToday(app, noLights, native);   // (the iPad in use: 1.8.8's answer)
    if (!sm) {   // (the other engines: the app that display shows; lights only where they act on it -- a TV's, DMBarFrontTVLight, or the iPad's own active app)
        SBApplication *a = way == kMSBDBarFrontActive ? activeApp : (way == kMSBDBarFrontShown ? DMAppForBundle(DMSMKeyBundle(DMSMNewestKeyIn(shown))) : nil);
        if (way == kMSBDBarFrontRecent) { BOOL n = NO; (void)DMBarFrontToday(&a, noLights, &n); }   // (that display unread: 1.8.8's name)
        *app = a; *noLights = !MSBDBarLightsFor(way, onTV, way != kMSBDBarFrontRecent && DMBarFrontTVFills(tv), NO);
        return way;
    }
    id stage = shown;
    if (way == kMSBDBarFrontActive) stage = activeInShown ? shown : DMSMStageOf(activeKey);   // (the TV in use)
    else if (way == kMSBDBarFrontRecent) {   // (its switcher unread: the iPad's stage as its other checks read it; a TV's most recent stage still drawn there)
        if (!onTV) stage = DMSMIPadStageShown();
        else { id identity = DMSMIdentityOfScreen(tv), al = identity ? DMSMFrontStageOnDisplay(identity) : nil; stage = al && DMSMStageShownOnDisplay(al, identity) ? al : nil; }
    }
    NSString *k = way == kMSBDBarFrontActive ? activeKey : DMSMNewestKeyIn(stage);
    if (!k.length) return kMSBDBarFrontNone;
    NSString *full = DMSMFullScreenKeyIn(stage);
    *key = k;
    *app = DMAppForBundle(DMSMKeyBundle(k));
    *noLights = !MSBDBarLightsFor(way, onTV, YES, !(full.length && [full isEqualToString:k]));
    return *app ? way : kMSBDBarFrontNone;
}
// What every display's bar shows now, for the tick (a change there lays the bars out, with the same active app): empty with the iPad alone.
static NSString *DMBarFrontsSig(void) {
    UIScreen *tv = DMBarFrontTV();
    if (!tv || DMBarFrontSkipped()) return @"";
    NSMutableString *s = [NSMutableString string];
    for (int i = 0; i < 2; i++) {
        SBApplication *a = nil; NSString *k = nil; BOOL nl = NO, nat = NO;
        int way = DMBarFrontOn(i ? tv : nil, &a, &k, &nl, &nat);
        [s appendFormat:@"%d:%@:%@:%d:%d|", way, [a bundleIdentifier] ?: @"-", k ?: @"-", nl, nat];
    }
    return s;
}
// The front of the bar a title is on, for the menu it opens (B69: a menu from a bar is about that bar's app). *other: that bar is not the one of the
// display in use -- its menus name its own app; the rows that act on the active window (Edit's key presses, the Window menu) first make that
// display's window the active one (the Stage Manager engine: *key, DMBarFrontWhenActive), or are greyed (the other engines: no request of theirs
// reaches a TV's app). The iPad alone: DMNativeActiveApp() ? nil : DMActiveApp(), as every menu read it.
static SBApplication *DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other) {
    *key = nil; *other = NO;
#if MSBD_EXT15
    // (the iPadOS 15 TV desktop's bar: its own active app, asked by where the title is -- not only while a pointer click on the TV runs (DMActiveApp's
    //  MSBExt15MenuApp): going from one open menu to the next title is a real tap, delivered later, and the menu under the app's name then showed
    //  Finder's rows under the title "Settings". No TV app: nil, the title is "Finder" there too)
    if (DM_EXT15 && MSBExt15IsTVView(title)) { id tvApp = MSBExt15TVActiveApp(); return [tvApp isKindOfClass:[NSNull class]] ? nil : tvApp; }
#endif
    UIScreen *tv = DMExternalScreenOf(title);
    if ((!tv && !DMBarFrontTV()) || DMBarFrontSkipped()) return DMNativeActiveApp() ? nil : DMActiveApp();
    SBApplication *app = nil; BOOL noLights = NO, native = NO;
    int way = DMBarFrontOn(tv, &app, key, &noLights, &native);
    *other = way != kMSBDBarFrontActive;
    if (!*other) *key = nil;
    return app;
}
// That window made the active one, as a tap on it makes it: the request DMSMBringToFront sends (the whole stage, this window the newest and the
// transition's activating one, the keyboard focus with it) -- here also for a window already in front of its stage, which a tap on the other
// display's bar has to bring forward as that display's (a window's own tap is Stage Manager's then).
static BOOL DMBarFrontActivate(NSString *key) {
    if (DMGARefuses(@"a window made active from its display's menu bar")) return NO;
    id stage = DMSMStageOf(key), attrs = nil;
    id item = DMSMItemFor(stage, key, &attrs);
    if (!item) { DMLog([NSString stringWithFormat:@"[barfront] %@: not in a stage, not made active", DMSMKeyText(key)]); return NO; }
    long long newest = 0;
    (void)DMSMItemInFront(DMSMStageItemsMap(stage), item, &newest);
    if (gSMFullActive) DMSMFullScreenActiveEnd();
    BOOL ok = DMSMRequestStageOrderAs(stage, @{item: @(newest + 1)}, item, YES);
    DM_FEATURE_MARK("bar-front-activate");
    DMLog([NSString stringWithFormat:@"[barfront] %@ made the active window from its display's menu bar: %@", DMSMKeyText(key), ok ? @"asked" : @"refused"]);
    if (ok) DMBarFrontInUseUser(DMSMStageDisplayIdentity(stage), @"a window made active from its display's menu bar");   // (B81: its display in use, also when its stage was the most recent already)
    return ok;
}
// Where the hardware keyboard's keys go now (SpringBoard's focus controller, the 15-18 call -externalSceneWithFocus, read as DMMenuKeysReader reads
// it): 1 to that app, 0 to another app or to SpringBoard, -1 it can't be read. (B69 review: the keys follow a window made active a moment after our
// model of the stages does -- a window brought forward without a tap kept them on the app before it, DMKeyboardFocusFollowsFrontWindow's own
// finding -- so Edit's key presses from another display's bar wait for them too, and never reach the app that had them)
static int DMBarFrontKeysTo(NSString *bundle) {
    id kfc = DMKeyboardFocusController();
    SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    if (!MSBDFocusHas(kfc, s, @"@@:")) return -1;
    NSString *fb = DMBundleOfSceneID(((id (*)(id, SEL))objc_msgSend)(kfc, s));
    return bundle.length && [fb isEqualToString:bundle] ? 1 : 0;
}
static BOOL DMBarFrontReady(NSString *key, BOOL keys) {   // (that window is the active one; keys: and the keyboard's keys go to its app)
    return [DMSMFrontWindowKey() isEqualToString:key] && (!keys || DMBarFrontKeysTo(DMSMKeyBundle(key)) != 0);
}
static void DMBarFrontWhenActiveStep(NSString *key, BOOL keys, dispatch_block_t action, int left) {
    if (DMBarFrontReady(key, keys)) { action(); return; }
    if (left <= 0) { DMLog([NSString stringWithFormat:@"[barfront] %@ did not become the active window%@: nothing done", DMSMKeyText(key), [DMSMFrontWindowKey() isEqualToString:key] ? @" with the keyboard (its keys stayed with another app)" : @""]); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMBarFrontWhenActiveStep(key, keys, action, left - 1); });
}
// Runs action once that window is the active one (made so first; at most 1.5 s) -- keys: once the keyboard's keys go to its app too --; never on
// another app's window.
static void DMBarFrontWhenActive(NSString *key, BOOL keys, dispatch_block_t action) {
    if (!key.length || !action) return;
    if (DMBarFrontReady(key, keys)) { action(); return; }
    if (![DMSMFrontWindowKey() isEqualToString:key] && !DMBarFrontActivate(key)) return;
    DMBarFrontWhenActiveStep([key copy], keys, [action copy], 15);
}
// The bar's own lights on another display's front (B69 C: its window, by its key, wherever it is): red closes it (the app quits with its last window
// on screen, DMSMRedLight), yellow minimizes it, green takes it out of full screen -- the active window untouched. No key: the active window's, as before.
static void DMBarFrontLightTap(NSInteger which, NSString *key) {
    if (!key.length || !DMSMEngine()) { DMLightAction(which); return; }
    if (DMGARefuses(@"traffic light")) return;
    DMLog([NSString stringWithFormat:@"[lights] tap %ld on another display's bar: %@", (long)which, DMSMKeyText(key)]);
    DMBarFrontInUseBarAction(key);   // (B81: the transition it asks there does not make that display the one in use)
    if (which == 2 ? DMSMToggleZoom(key) : (which == 0 ? DMSMRedLight(key) : DMSMWindowAction(key, @"removeFromSet"))) return;
    if (which == 0) DMForceQuitBundle(DMSMKeyBundle(key));
}
// An extended display with Zetsu, iPadOS 16 to 18 (1.9.5.2; iPadOS 15's desktop there is ours, with lights of its own: tv is nil). An app opened there
// stands in a window of iPadOS's own, without lights (seen on 16.6). DMLightAction and DMMinimize act on the active app and on the iPad's Home, so that display's bar had
// no lights, and its Minimize was greyed or sent the iPad Home. Both act on the app that bar names, wherever the user works: red quits it, as every red
// light; yellow takes that display to its empty desktop, the app runs on and its Dock icon there brings it back. Green would be the way into a window:
// none of Zetsu's opens on that display for it, so it is greyed (MSBDBarLayout.x), and so are the Window menu's layouts, which would take the app to the
// iPad. (A Zetsu window made while SpringBoard's own key window is on that display can come up there, laid out by the iPad's measures.)
// The same with Aerial, MilkyWay 4 and no window engine (1.9.5.3): their windows are the iPad's too, and an app on that display stands there the same way,
// so its quit took a stage out of the switcher that was still on screen, and Minimize sent the iPad Home. Only the Stage Manager engine has windows there.
// Several windows on it are iPadOS's own Stage Manager's (windowing off, or beside an engine): one of them is not the display, and its empty desktop took
// the others away with it (680). Those stay iPadOS's, as up to 1.9.5.2.
// An app that was quit or crashed there does not count: the one left beside its place is the display's (664, C3, and 595's warning).
MSBD_INTERNAL BOOL MSBDWin_DMQuitOtherLives(NSString *b);   // (MSBDForceQuit.x)
static NSUInteger DMBarFrontTVLive(id shown, NSString *but) {   // (the windows there of apps that live, but's own left out)
    NSUInteger n = 0;
    for (id it in DMSMStageItemsMap(shown)) { NSString *b = DMSMItemBundle(it); if (b.length && !(but && [b isEqualToString:but]) && MSBDWin_DMQuitOtherLives(b)) n++; }
    return n;
}
static BOOL DMBarFrontTVFills(UIScreen *tv) {
    if (!tv || DMSMEngine()) return NO;
    long long env = 0; id shown = nil;
    return !(DMBarFrontSwitcherOn(tv, &env, &shown) && env == 3 && DMBarFrontTVLive(shown, nil) > 1);
}
// Are the windows on that display iPadOS's, none of them ours to lay out or put away -- one that fills it, or several? Its bar's Window menu and its App menu's
// Minimize ask this: with several there they acted on the iPad's windows, or sent the iPad Home (698, a fault of the line above).
static BOOL DMBarFrontTVForeign(UIScreen *tv) { return tv && !DMSMEngine(); }
// ... and is the app one of several there? Its quit takes it off that display alone: Home first is the iPad's.
static BOOL DMBarFrontTVBeside(NSString *bundle) {
    UIScreen *tv = DMBarFrontTV(); long long env = 0; id shown = nil;
    return DMBarFrontTVForeign(tv) && DMBarFrontSwitcherOn(tv, &env, &shown) && env == 3 && DMBarFrontStageHas(shown, bundle) && DMBarFrontTVLive(shown, bundle) > 0;
}
MSBD_INTERNAL BOOL MSBDMSW_DMMSWSMRequestEmpty(id identity, NSString *why);   // (MSBDMacSwitcher.h: a transition on that display only, no engine's)
MSBD_INTERNAL BOOL *MSBDMSW_gMSWSMEmptyTaken_ref(void);
static BOOL DMBarFrontTVEmpty(UIScreen *tv, NSString *why) {   // (taken: also when NO came back because another transition runs first and ours is still to come)
    return MSBDMSW_DMMSWSMRequestEmpty(DMSMIdentityOfScreen(tv), why) || *MSBDMSW_gMSWSMEmptyTaken_ref();
}
static BOOL DMBarFrontTVLight(UIScreen *tv, NSInteger which) {   // (NO: not such a display, the caller's own way)
    if (!DMBarFrontTVFills(tv)) return NO;
    SBApplication *app = nil; NSString *key = nil; BOOL noLights = NO, native = NO;
    (void)DMBarFrontOn(tv, &app, &key, &noLights, &native);
    NSString *bundle = [app bundleIdentifier];
    if (!bundle.length || noLights || DMGARefuses(@"traffic light")) return YES;   // (nothing there any more: never the iPad's app instead)
    DMLog([NSString stringWithFormat:@"[lights] tap %ld on the extended display's bar: %@", (long)which, bundle]);
    if (which == 0) DMForceQuitBundle(bundle);
    else if (which == 1 && !DMBarFrontTVEmpty(tv, [bundle stringByAppendingString:@" minimized"])) DMLog(@"[lights] its empty desktop was not taken: the app stays");
    return YES;
}
// Its quit, whichever way it was asked for (the red light, Quit, the Dock's menu, Command-Q): DMForceQuitBundle takes the app's stage out of SpringBoard's
// switcher at once. Out of a stage still on screen on such a display that left the wallpaper alone there, without menu bar and Dock, and a transition
// begun from that state raised inside SpringBoard and held every later launch (iPadOS 18.5 with Stage Manager, 1.8.8.2 B86). So that display goes to its
// empty desktop first, and the caller goes on (then) once the app is off it and SpringBoard's transition is over, after 4 s at the latest. NO: the app is
// not on such a display: the caller goes on at once, as before. How it ended:
//   kMSBDTVLeft   off that display (or the display was unplugged): the quit;
//   kMSBDTVBack   it was off and is there again, opened meanwhile: that open came last, nothing is quit;
//   kMSBDTVStays  never seen off it, or that desktop was not taken: its process may end, its stage, still on screen, is not to be taken out.
static NSMutableSet<NSString *> *gDMTVLeaving;   // (the apps on their way off that display: two can be, one quit right after the other)
static void DMBarFrontTVLeaveStep(__weak UIScreen *tv, NSString *bundle, void (^then)(int how), int left, BOOL off) {   // (off: it was seen off it)
    UIScreen *s = tv; long long env = 0; id shown = nil;
    if (s && ![DMDispScreens() containsObject:s]) s = nil;   // (unplugged meanwhile)
    BOOL read = s && DMBarFrontSwitcherOn(s, &env, &shown), there = read && env == 3 && DMBarFrontStageHas(shown, bundle);
    BOOL busy = (s && gDMSnapBarGoing[1]) || DMCall(DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance"), @"currentTransaction") != nil;
    if (!there && (read || !s)) off = YES;
    BOOL again = there && off && !busy;
    if (left > 0 && !again && (there || busy || !off)) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMBarFrontTVLeaveStep(tv, bundle, then, left - 1, off); }); return; }
    int how = !off ? kMSBDTVStays : (there ? kMSBDTVBack : kMSBDTVLeft);
    DMLog([NSString stringWithFormat:@"[lights] %@ %@", bundle, how == kMSBDTVLeft ? @"left the extended display: its quit runs" : (how == kMSBDTVBack ? @"was opened on the extended display again: not quit" : @"did not leave the extended display: only its process ends")]);
    [gDMTVLeaving removeObject:bundle];
    then(how);
}
static BOOL DMBarFrontTVLeaveFirst(NSString *bundle, void (^then)(int how)) {
    UIScreen *tv = DMBarFrontTV();
    if (!bundle.length || !then || !DMBarFrontTVForeign(tv) || DMBarFrontTVBeside(bundle)) return NO;   // (also with two windows of that app alone there: both go)
    if ([gDMTVLeaving containsObject:bundle]) return YES;   // (asked again meanwhile: one quit)
    long long env = 0; id shown = nil;
    if (!DMBarFrontSwitcherOn(tv, &env, &shown) || env != 3 || !DMBarFrontStageHas(shown, bundle)) return NO;
    __weak UIScreen *weakTV = tv; NSString *b = [bundle copy]; void (^t)(int) = [then copy];
    if (!DMBarFrontTVEmpty(tv, [bundle stringByAppendingString:@" quits"])) { dispatch_async(dispatch_get_main_queue(), ^{ t(kMSBDTVStays); }); return YES; }   // (refused: it stays on screen there)
    if (!gDMTVLeaving) gDMTVLeaving = [NSMutableSet set];
    [gDMTVLeaving addObject:b];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMBarFrontTVLeaveStep(weakTV, b, t, 40, NO); });
    return YES;
}
static void DMBarFrontMinimize(NSString *key) {   // (the App menu's Minimize from another display's bar: its own window)
    DMBarFrontInUseBarAction(key);   // (B81: as the lights above)
    if (!DMSMWindowAction(key, @"removeFromSet")) DMLog([NSString stringWithFormat:@"[barfront] minimize %@: refused", DMSMKeyText(key)]);
}
// ---- the display in use (1.8.8.2, B81; KT: "as on a Mac with two displays: the app you last touched or clicked is the active one") -----------------
// The Stage Manager engine's active window was the front window of SpringBoard's most recent stage, on any display (DMSMFrontWindowKeyNow). That
// order changes only with a workspace transition: a click or a tap on a window already in front on its display, or on its Dock icon, made none, so
// the other display's app stayed the active one (SpringBoard's keys went to the touched app, its window lights stayed grey); and an action from a
// display's own bar on its window -- its traffic lights, the App menu's Minimize, Force Quit -- is a transition there, which made that display's app
// the active one, a minimized window's app too (iPadOS 18.5 with a TV, B69). The display in use is now a state of its own
// (common/DisplayInUse.h): the user's touch, click or bring-forward of a window makes its display the one in use; SpringBoard's most recent stage
// becoming another one makes its display the one in use unless that is held (a moment after a touch, and after an action from the other display's
// bar); the active window is the front window of the stage that display shows (none at the iPad's Home Screen or the TV's empty desktop). With the
// iPad alone -- no stage of another display ever seen -- or the crash guard's piece off (barPerDisplay), 1.8.8.1's rule by the same calls.
// A connected display's screen by its identity (nil: the iPad's, or not connected).
static UIScreen *DMBarFrontInUseScreen(id identity) {
    if (!identity || DMSMIsMainIdentity(identity)) return nil;
    for (UIScreen *sc in DMDispScreens()) if (sc != [UIScreen mainScreen] && [DMSMIdentityOfScreen(sc) isEqual:identity]) return sc;
    return nil;
}
// SpringBoard's most recent stage for the state: one number for each display, front window and shown-or-not it has been (0: no stage), so a stage
// that comes back first after another is the same as before, and one that comes on screen is a new one; *d its display.
static unsigned long long DMBarFrontInUseSig(id first, BOOL shown, int *d) {
    static NSMutableDictionary<NSString *, NSNumber *> *seen; static unsigned long long n = 0;
    *d = 0;
    if (!first) return 0;
    *d = DMSMIsMainIdentity(DMSMStageDisplayIdentity(first)) ? 0 : 1;
    NSString *now = [NSString stringWithFormat:@"%d|%@|%d", *d, DMSMNewestKeyIn(first) ?: @"-", shown];
    if (!seen || seen.count > 256) seen = [NSMutableDictionary dictionary];
    NSNumber *had = seen[now];
    if (!had) { had = @(++n); seen[now] = had; }
    return had.unsignedLongLongValue;
}
// That stage is shown on its display now: its display's own switcher names it (where its transition goes, else where it is), or, that switcher not
// read, the iPad's stage on screen / a TV stage with a window drawn on the TV.
static BOOL DMBarFrontInUseShown(id stage) {
    id identity = DMSMStageDisplayIdentity(stage);
    BOOL main = DMSMIsMainIdentity(identity);
    UIScreen *sc = main ? [UIScreen mainScreen] : DMBarFrontInUseScreen(identity);
    long long env = 0; id st = nil;
    if (sc && DMBarFrontSwitcherOn(sc, &env, &st)) return env == 3 && st && (st == stage || [st isEqual:stage]);
    return main ? [DMSMIPadStageShown() isEqual:stage] : DMSMStageShownOnDisplay(stage, identity);
}
// The state about this other display (nil: the one connected, if any), afresh when it is another one. NO with none connected.
static BOOL DMBarFrontInUseAbout(id identity) {
    if (!identity) {
        if (gDMInUseOther && DMBarFrontInUseScreen(gDMInUseOther)) return YES;
        for (UIScreen *sc in DMDispScreens()) if (sc != [UIScreen mainScreen] && DMSMIdentityOfScreen(sc)) { identity = DMSMIdentityOfScreen(sc); break; }
    }
    if (!identity || !DMBarFrontInUseScreen(identity)) return NO;
    if (![identity isEqual:gDMInUseOther]) { MSBDInUseForget(&gDMInUse); gDMInUseOther = identity; }
    return YES;
}
// The display in use now, SpringBoard's most recent stage (first) read into the state: 0 the iPad, 1 the other display (*other its identity), -1 the
// iPad alone or the piece off (1.8.8.1's rule).
__attribute__((noinline)) static int DMBarFrontInUseRead(id first, id *other) {
    *other = nil;
    if (DMBarFrontSkipped()) return -1;
    id fid = first ? DMSMStageDisplayIdentity(first) : nil;
    if (first && !DMSMIsMainIdentity(fid) && ![fid isEqual:gDMInUseOther]) { MSBDInUseForget(&gDMInUse); gDMInUseOther = fid; }   // (another display's stage: the state is about it)
    if (!gDMInUseOther) return -1;
    if (!DMBarFrontInUseScreen(gDMInUseOther)) { MSBDInUseForget(&gDMInUse); gDMInUseOther = nil; return -1; }   // (that display went)
    int d = 0;
    BOOL shown = first && DMBarFrontInUseShown(first);
    unsigned long long sig = DMBarFrontInUseSig(first, shown, &d);
    double now = CACurrentMediaTime();
    BOOL held = MSBDInUseHeld(&gDMInUse, sig, d, shown, now);
    if (MSBDInUseFirst(&gDMInUse, sig, d, shown, now)) {
        DM_FEATURE_MARK("display-in-use");
        DMLog([NSString stringWithFormat:@"[inuse] the display in use: %@ (SpringBoard's most recent stage, %@)", gDMInUse.inUse ? @"the other display" : @"the iPad", DMSMKeyText(DMSMNewestKeyIn(first)) ?: @"no window"]);
    } else if (held) {   // (a transition the hold keeps from taking the display in use: it may have given its app the keys -- they go back, below)
        NSString *k = DMSMNewestKeyIn(first);
        DMLog([NSString stringWithFormat:@"[inuse] %@ came first on %@ while the display in use is held: it stays %@", DMSMKeyText(k) ?: @"no window", d ? @"the other display" : @"the iPad", gDMInUse.inUse ? @"the other display" : @"the iPad"]);
        if (k.length) DMBarFrontInUseKeysBack(k, 3);
    }
    *other = gDMInUseOther;
    return gDMInUse.inUse;
}
// The display in use (nil: the iPad): the bars' "in use" (DMBarFrontOn). 1.8.8.1: the most recent stage's display.
static id DMBarFrontInUseIdentity(void) {
    id first = [DMSMRecentStages() firstObject], other = nil;
    int inUse = DMBarFrontInUseRead(first, &other);
    if (inUse < 0) return first ? DMSMStageDisplayIdentity(first) : nil;
    return inUse ? other : nil;
}
// The stage the active window is in (*way, common/DisplayInUse.h): kMSBDInUseWayRecent -- 1.8.8.1's rule, the caller's own lines --, the stage the iPad
// shows (none at its Home Screen or App Switcher), or the stage the other display shows: its own switcher's (where its transition goes, else where
// it is; none at its empty desktop), its most recent stage there when that can't be read.
__attribute__((noinline)) static id DMBarFrontInUseStage(id first, int *way) {
    id other = nil;
    int inUse = DMBarFrontInUseRead(first, &other);
    *way = MSBDInUseWay(inUse >= 0, inUse > 0, first && !DMSMIsMainIdentity(DMSMStageDisplayIdentity(first)));
    if (*way == kMSBDInUseWayIPad) return DMSMIPadStageShown();
    if (*way != kMSBDInUseWayOther) return nil;
    long long env = 0; id shown = nil;
    UIScreen *sc = DMBarFrontInUseScreen(other);
    if (sc && DMBarFrontSwitcherOn(sc, &env, &shown)) return env == 3 ? shown : nil;
    if (first && [DMSMStageDisplayIdentity(first) isEqual:other]) return first;
    id al = DMSMFrontStageOnDisplay(other);
    return al && DMSMStageShownOnDisplay(al, other) ? al : nil;
}
// The user's touch, click or bring-forward of a window on that display (nil: the iPad): the display in use now.
__attribute__((noinline)) static void DMBarFrontInUseUser(id identity, NSString *why) {
    if (DMBarFrontSkipped() || !DMSMEngine()) return;
    BOOL onOther = identity && !DMSMIsMainIdentity(identity);
    if (onOther ? !DMBarFrontInUseAbout(identity) : !DMBarFrontInUseAbout(nil)) return;   // (no other display: the iPad is the one in use anyway)
    id first = [DMSMRecentStages() firstObject], other = nil;
    if (DMBarFrontInUseRead(first, &other) < 0) return;   // (the state as SpringBoard's order has it until now)
    int d = 0;
    unsigned long long sig = DMBarFrontInUseSig(first, first && DMBarFrontInUseShown(first), &d);
    BOOL changed = MSBDInUseUser(&gDMInUse, onOther ? 1 : 0, sig, CACurrentMediaTime());
    // (the keys go with the window made active, as on a Mac: where they are is read, not the window active before -- the transition this activation
    //  asked may have made SpringBoard's order name this display already (the Window menu's pick: the state read it first, the window before it was
    //  not known any more, and nothing was asked), and SpringBoard does not always move them itself (a click in the window or on its title bar while
    //  the other display's app had them: they stayed there, iPadOS 18.5). Any other app keeping them is asked to give them up; up to 10 s while
    //  SpringBoard itself holds them (one of our menus open, the Mac Switcher, Spotlight). Only with a hardware keyboard: DMBarFrontInUseKeysBack)
    DMBarFrontInUseKeysBack(nil, 20);
    if (!changed) return;
    DM_FEATURE_MARK("display-in-use-touch");
    DMLog([NSString stringWithFormat:@"[inuse] the display in use: %@ (%@)", onOther ? @"the other display" : @"the iPad", why]);
    DMSnapForgetSMFront();
    dispatch_async(dispatch_get_main_queue(), ^{ DMSMRefreshBars(); for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });
}
static void DMBarFrontInUseFollow(void) { MSBDInUseFollow(&gDMInUse); }   // (an app's icon tapped: its transition is followed, DMSMAddToStage)
// The keys go with the active window: after an action from the other display's bar (below) SpringBoard may hand them to the window the transition
// named there, after a transition the hold kept from taking the display in use (DMBarFrontInUseRead) to that stage's app, and after the user made a
// window on a display the active one (DMBarFrontInUseUser) they may stay with the app that was active. Asked for the active window, as a tap in it
// asks, only while they sit with that other app (acted: its window; nil: any app but the active window's), and only with a hardware keyboard (as
// DMKBGiveBack: without one, the ask brought an app's on-screen keyboard up). Read every 0.5 s, left times: with the active window's app, done (acted's: read again, its transition may not have ended);
// with SpringBoard itself (one of our menus, the Mac Switcher, Spotlight: it gives them back where they were when it closes), while one of our menus
// or dialogs is open (its keys: the menu bar's menus leave them with the app, as on a Mac) or with another app than acted's, read again; with that app, asked -- and read again, asked again while they stay there, 3 asks at most (one ask did not always move them:
// iPadOS 18.5, a click in Settings' window while Tips on the TV had them, 1.8.8.2).
static void DMBarFrontInUseKeysStep(NSString *acted, int left, int asks);
static void DMBarFrontInUseKeysBack(NSString *acted, int left) {
    DMBarFrontInUseKeysStep(acted, left, 3);
}
// The app the keyboard's keys go to now (SpringBoard's focus controller, -externalSceneWithFocus as DMBarFrontKeysTo reads it): its bundle, @"" when
// SpringBoard has them itself, nil when it can't be read.
static NSString *DMBarFrontKeysHolder(void) {
    id kfc = DMKeyboardFocusController();
    SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    if (!MSBDFocusHas(kfc, s, @"@@:")) return nil;
    id scene = ((id (*)(id, SEL))objc_msgSend)(kfc, s);
    return scene ? DMBundleOfSceneID(scene) : @"";
}
static void DMBarFrontInUseKeysStep(NSString *acted, int left, int asks) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSString *active = DMSMFrontWindowKey(), *ab = DMSMKeyBundle(active), *xb = DMSMKeyBundle(acted), *holder = DMBarFrontKeysHolder();
        if (!ab.length || !holder || !DMHardwareKeyboardAttached()) return;
        // (with the active window's app: done -- after an action from the other display's bar (acted), read again while the reads last: the
        //  transition it asked hands that display's window the keys at its end, 0.7 s after the click on iPadOS 18.5, after the first read, 1.8.8.3)
        if ([holder isEqualToString:ab]) { if (acted.length && left > 1) DMBarFrontInUseKeysStep(acted, left - 1, asks); return; }
        if (!holder.length || gOverlay || (xb.length && ![holder isEqualToString:xb])) { if (left > 1) DMBarFrontInUseKeysStep(acted, left - 1, asks); return; }   // (gOverlay: our menu or dialog open: its keys)
        if (asks <= 0) { DMLog([NSString stringWithFormat:@"[inuse] the keys stayed with %@ after 3 asks for %@", holder, DMSMKeyText(active)]); return; }
        NSString *uid = DMSMKeyUid(active);
        id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance"), scene = nil;
        SEL byID = NSSelectorFromString(@"sceneWithIdentifier:");
        if ([uid hasPrefix:@"sceneID:"] && [mgr respondsToSelector:byID]) scene = ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, uid);   // (that window's own scene, M-2)
        BOOL asked = DMKBUserFocusRequest(DMKeyboardFocusController(), scene ?: DMKBSceneForApp(ab), @"MacStatusBar: the keys stay with the active window");
        DMLog([NSString stringWithFormat:@"[inuse] the keys went to %@, not the active window's app: %@ for %@", holder, asked ? @"asked back" : @"could not be asked back", DMSMKeyText(active)]);
        if (asked && left > 1) DMBarFrontInUseKeysStep(acted, left - 1, asks - 1);
    });
}
// An action from a display's own bar on its own window, that display not the one in use (B69's lights, the App menu's Minimize, Force Quit): the
// transition it asks there is not the user's activation of that display -- held (common/DisplayInUse.h), and the keys asked back if they went.
__attribute__((noinline)) static void DMBarFrontInUseBarAction(NSString *key) {
    if (!key.length || DMBarFrontSkipped() || !DMSMEngine()) return;
    id ident = DMSMStageDisplayIdentity(DMSMStageOf(key));
    BOOL onOther = ident && !DMSMIsMainIdentity(ident);
    id first = [DMSMRecentStages() firstObject], other = nil;
    if (!DMBarFrontInUseAbout(onOther ? ident : nil) || DMBarFrontInUseRead(first, &other) < 0 || gDMInUse.inUse == (onOther ? 1 : 0)) return;   // (the state about that display, from SpringBoard's order now)
    MSBDInUseBarAction(&gDMInUse, onOther ? 1 : 0, CACurrentMediaTime());
    DM_FEATURE_MARK("display-in-use-held");
    DMLog([NSString stringWithFormat:@"[inuse] %@: an action from its display's bar -- the display in use stays %@", DMSMKeyText(key), gDMInUse.inUse ? @"the other display" : @"the iPad"]);
    DMBarFrontInUseKeysBack([key copy], 5);   // (read until the hold is over, kMSBDInUseBarHold: 2.5 s)
}
// A transition on that window scene's display is about to hand its stage's front window the keyboard's keys (SpringBoard's switcher, at the
// transition's end: SMSpotKeyboard.h): YES when they stay where they are -- that display is not the one in use and the display in use is held
// (common/DisplayInUse.h MSBDInUseKeepsKeys), with a hardware keyboard (as DMBarFrontInUseKeysBack: without one the keys are the on-screen
// keyboard's, as iPadOS has them). 1.8.8.3: the TV bar's green with the iPad's app active (iPadOS 18.5) -- the zoom back's transition ended 0.7 s
// after the click and gave the TV's app the keys, after the ask-back's first read had found them still with the iPad's app and stopped. The iPad
// alone, the crash guard's piece off, another engine: NO (Apple's way).
__attribute__((noinline)) static BOOL DMBarFrontInUseKeepsKeys(UIWindowScene *screen) {
    if (!screen || DMBarFrontSkipped() || !DMSMEngine() || !gDMInUseOther || !DMHardwareKeyboardAttached() || !DMBarFrontInUseScreen(gDMInUseOther)) return NO;
    int d = screen.screen == [UIScreen mainScreen] ? 0 : [DMSMIdentityOfScreen(screen.screen) isEqual:gDMInUseOther] ? 1 : -1;
    return d >= 0 && MSBDInUseKeepsKeys(&gDMInUse, d, CACurrentMediaTime());
}

#if MSBD_EXT15
#include "SceneDesktop.h"   // (our desktop on an external display with the Stage Manager engine, 1.9.4)
#endif

// ==== the trampolines the rest of MacStatusBarCore calls (MSBDDisplayRegistry.h) =======================================================
MSBD_INTERNAL void MSBDDisp_DMBarFrontForget(void) { DMBarFrontForget(); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseBarAction(NSString *key) { DMBarFrontInUseBarAction(key); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseFollow(void) { DMBarFrontInUseFollow(); }
#if DEBUG
MSBD_INTERNAL id MSBDDisp_DMBarFrontInUseIdentity(void) { return DMBarFrontInUseIdentity(); }
#endif
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontInUseKeepsKeys(UIWindowScene *screen) { return DMBarFrontInUseKeepsKeys(screen); }
MSBD_INTERNAL id MSBDDisp_DMBarFrontInUseStage(id first, int *way) { return DMBarFrontInUseStage(first, way); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontInUseUser(id identity, NSString *why) { DMBarFrontInUseUser(identity, why); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontLightTap(NSInteger which, NSString *key) { DMBarFrontLightTap(which, key); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontMinimize(NSString *key) { DMBarFrontMinimize(key); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVFills(UIScreen *tv) { return DMBarFrontTVFills(tv); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVForeign(UIScreen *tv) { return DMBarFrontTVForeign(tv); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVBeside(NSString *bundle) { return DMBarFrontTVBeside(bundle); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVLight(UIScreen *tv, NSInteger which) { return DMBarFrontTVLight(tv, which); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontTVLeaveFirst(NSString *bundle, void (^then)(int how)) { return DMBarFrontTVLeaveFirst(bundle, then); }
MSBD_INTERNAL SBApplication *MSBDDisp_DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other) { return DMBarFrontOfTitle(title, key, other); }
MSBD_INTERNAL int MSBDDisp_DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native) { return DMBarFrontOn(tv, app, key, noLights, native); }
MSBD_INTERNAL BOOL MSBDDisp_DMBarFrontSkipped(void) { return DMBarFrontSkipped(); }
MSBD_INTERNAL UIScreen *MSBDDisp_DMBarFrontTV(void) { return DMBarFrontTV(); }
MSBD_INTERNAL void MSBDDisp_DMBarFrontWhenActive(NSString *key, BOOL keys, dispatch_block_t action) { DMBarFrontWhenActive(key, keys, action); }
MSBD_INTERNAL NSString *MSBDDisp_DMBarFrontsSig(void) { return DMBarFrontsSig(); }
MSBD_INTERNAL void MSBDDisp_DMCheckExtDisplayNotice(void) { DMCheckExtDisplayNotice(); }
#if DEBUG
MSBD_INTERNAL void MSBDDisp_DMDSBarHTrace(Class c, double stock, double answer) { DMDSBarHTrace(c, stock, answer); }
#endif
MSBD_INTERNAL BOOL MSBDDisp_DMDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad) { return DMDispBool(s, part, key, ipad); }
MSBD_INTERNAL BOOL MSBDDisp_DMDispBoolForIdentity(id identity, const char *part, const char *key, BOOL ipad) { return DMDispBoolForIdentity(identity, part, key, ipad); }
MSBD_INTERNAL UIScreen *MSBDDisp_DMDispDesktopScreen(NSString *display, NSArray<UIScreen *> *screens) { return DMDispDesktopScreen(display, screens); }
MSBD_INTERNAL void MSBDDisp_DMDispInit(void) { DMDispInit(); }
MSBD_INTERNAL void MSBDDisp_DMDisplayPresentInit(BOOL stock) { DMDisplayPresentInit(stock); }
MSBD_INTERNAL NSString *MSBDDisp_DMDispKeyOfScreen(UIScreen *s) { return DMDispKeyOfScreen(s); }
MSBD_INTERNAL void MSBDDisp_DMDispMenuOpen(UIButton *btn) { DMDispMenuOpen(btn); }
MSBD_INTERNAL BOOL MSBDDisp_DMDispMenuWanted(void) { return DMDispMenuWanted(); }
MSBD_INTERNAL double MSBDDisp_DMDispNumForKey(NSString *display, const char *part, const char *key, double ipad, double lo, double hi) { return DMDispNumForKey(display, part, key, ipad, lo, hi); }
MSBD_INTERNAL void MSBDDisp_DMDispPanelClose(NSString *why) { DMDispPanelClose(why); }
MSBD_INTERNAL void MSBDDisp_DMDispPanelStyleFollow(void) { DMDispPanelStyleFollow(); }
MSBD_INTERNAL BOOL MSBDDisp_DMDispPanelEscape(NSSet<UIPress *> *presses) { return DMDispPanelEscape(presses); }
MSBD_INTERNAL void MSBDDisp_DMDispReload(void) { DMDispReload(); }
MSBD_INTERNAL NSArray<UIScreen *> *MSBDDisp_DMDispScreens(void) { return DMDispScreens(); }
MSBD_INTERNAL void MSBDDisp_DMDispSettingsInit(void) { DMDispSettingsInit(); }
MSBD_INTERNAL void MSBDDisp_DMDispSettingsOpenIPad(NSString *display) { DMDispSettingsOpenIPad(display); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMDispSettingsTrigger(NSString *cmd) { return DMDispSettingsTrigger(cmd); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMDispSpikeTrigger(NSString *cmd) { return DMDispSpikeTrigger(cmd); }
#endif
MSBD_INTERNAL id MSBDDisp_DMDispValueForIdentity(id identity, const char *part, const char *key, id ipad) { return DMDispValueForIdentity(identity, part, key, ipad); }
MSBD_INTERNAL BOOL MSBDDisp_DMExtMenuVisible(void) { return DMExtMenuVisible(); }
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v) { return DMExternalScreenOf(v); }
MSBD_INTERNAL void MSBDDisp_DMHideExtMenuWindows(void) { DMHideExtMenuWindows(); }
MSBD_INTERNAL BOOL MSBDDisp_DMIsExtMenuHost(UIView *host) { return DMIsExtMenuHost(host); }
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTake(UIView *barItem) { DMMenuSizeTake(barItem); }
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTakeHost(UIView *host) { DMMenuSizeTakeHost(host); }
MSBD_INTERNAL void MSBDDisp_DMMenuSizeTakeScreen(UIScreen *tv) { DMMenuSizeTakeScreen(tv); }
MSBD_INTERNAL void MSBDDisp_DMMoreSpaceInit(void) { DMMoreSpaceInit(); }
MSBD_INTERNAL void MSBDDisp_DMTVTurnPlan(NSString *why) { DMTVTurnPlan(why); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDDisp_DMTVTurnTrigger(NSString *cmd) { return DMTVTurnTrigger(cmd); }
#endif
MSBD_INTERNAL UIWindow *MSBDDisp_DMSceneLayer(UIScreen *screen, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *)) { return DMSceneLayer(screen, role, level, kind, gone); }
MSBD_INTERNAL UIWindow *MSBDDisp_DMSceneLayerInScene(UIWindowScene *scene, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *)) { return DMSceneLayerInScene(scene, role, level, kind, gone); }
MSBD_INTERNAL UIWindowScene *MSBDDisp_DMSceneLayerSceneOf(UIScreen *screen) { return DMSceneLayerSceneOf(screen); }
MSBD_INTERNAL NSMutableArray<UIWindow *> *MSBDDisp_DMSceneLayersOf(NSString *role) { return DMSceneLayersOf(role); }
MSBD_INTERNAL __typeof__(gDMDispLayerOn) *MSBDDisp_gDMDispLayerOn_ref(void) { return &gDMDispLayerOn; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDMInUse) *MSBDDisp_gDMInUse_ref(void) { return &gDMInUse; }
#endif
MSBD_INTERNAL __typeof__(gExtMenuWindows) *MSBDDisp_gExtMenuWindows_ref(void) { return &gExtMenuWindows; }
#if DEBUG
MSBD_INTERNAL __typeof__(gExtNoticeForce) *MSBDDisp_gExtNoticeForce_ref(void) { return &gExtNoticeForce; }
#endif
MSBD_INTERNAL __typeof__(gExtNoticeWindow) *MSBDDisp_gExtNoticeWindow_ref(void) { return &gExtNoticeWindow; }
