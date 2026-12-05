// NativeWindow.h -- our own Mac windows, drawn and run inside SpringBoard (2026-09-30), included into StatusBar.x.
#include "../common/SmoothDrag.h"
// The first native window is Finder (Finder.h). A native window is not an app and not a window engine's window: it looks and behaves the
// same whichever engine runs (Stage Manager, Aerial, MilkyWay, Zetsu, or none), and it is always a window.
//  - All native windows live in ONE layer window (MSBNativeLayer, SpringBoard's own active-interface-orientation window class, like our menu
//    window), each a view with a title bar, traffic lights and resize grips. Touches outside them fall through to what is below.
//  - The layer has two places, like a Mac's window order reduced to what SpringBoard allows: while a native window is active it sits just above
//    the engine's app windows (below our menu bar, and below the Dock with Stage Manager, as on a Mac); a touch in an app window or on the Home
//    Screen makes it inactive and the layer drops behind every app, just above the Home Screen.
//  - While one is active the menu bar shows its app's name and menus (DMNativeActiveApp), as if it were the front app.

@class DMNativeWindow;
static NSMutableArray<DMNativeWindow *> *gNativeWindows;   // front last
static DMNativeWindow *gNativeActive;                      // the active one (lights colored, menu bar shows its menus), or nil
static NSString *gNativeFrontAtActivation;                 // the app in front when a native window became active (DMNativeTick: a DIFFERENT app coming
static CFTimeInterval gNativeActivatedAt;                  //  to the front makes the native windows inactive)
static UIWindow *gNativeLayer;
static const CGFloat kNWTitleH = 30.0;
static const CGFloat kNWCorner = 10.0;
static const CGFloat kNWGrip = 22.0;    // the resize corners' touch size
static const CGFloat kNWBackLevel = -1.5;   // above the Home Screen (-2), below every app (0 and up)

static void DMNativeApplyLevel(void);
static CGRect DMNativeDesktop(void);
static void DMNativeHooksInit(void);   // (StatusBar.x, after its hook groups: the touch and key hooks every native window needs, installed by -show)
// The crash guard turned Finder off for crashes in the native windows' code, and its note is still up: the crash map counts that code as Finder's
// (tools/crashmap-rules.txt: NativeWindow.h, the DMNative... functions, the DMNativeHooks group), so the guard's step for it is Finder's switch. Its
// record names that switch: a step 1b "feature" line, or a step 1 "switch" line (Finder turned on just before the crashes). The note goes with Turn
// Back On or a later change on the pages (CrashStep.h).
static BOOL DMNativeGuardTookFinder(void) {
    CFPreferencesAppSynchronize(CFSTR(MSBD_GATE_DOMAIN));   // (the note is written by the loader and cleared by Settings: other processes)
    return MSBDStepGuardAction() != 0 && MSBDGuardRecordNames(MSBD_GUARD_RECORD, "com.besiktasliseba.macstatusbar", "finderEnabled");
}
// A native window that is not Finder's (Activity Monitor, Display Settings) may be made. Not while the crash guard has Finder off for the native
// windows' code (above): showing one installs that code's hooks (DMNativeHooksInit), and a crash there again would find Finder's switch already off,
// so the guard's next step would take the whole status bar. Finder switched back on lifts it (1.8.7.4, audit M12 of 1.8.7.2).
static BOOL DMNativeMayOpen(NSString *what) {
    if (gFinderOn || !DMNativeGuardTookFinder()) return YES;
    DMLog([NSString stringWithFormat:@"[native] %@ not opened: the crash guard turned Finder off for a crash in the native windows' code", what]);
    return NO;
}
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end
@implementation UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w {
    UIResponder *r = nil;
    @try { r = [w valueForKey:@"firstResponder"]; } @catch (id e) {}
    return [r isKindOfClass:[UITextField class]] || [r isKindOfClass:[UITextView class]];
}
@end
static void DMNativeMenuBarChanged(void);

@interface DMNativeWindow : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *appName;             // what the menu bar shows while it is active ("Finder")
@property (nonatomic, strong, readonly) UIView *titleBar;  // the title bar: subclasses may add their toolbar items to it
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) CGSize minSize;
@property (nonatomic, assign) CGFloat titleBarHeight;      // 30 (a plain title bar); a unified toolbar is taller (Finder: 52)
@property (nonatomic, assign) BOOL fullSizeContent;        // the content reaches under the title bar (a sidebar up to the top, like a Mac's Finder)
@property (nonatomic, assign) BOOL showsTitle;             // the centred title in the title bar (NO when a toolbar shows it)
@property (nonatomic, assign) CGRect restoreFrame;         // the frame before Zoom filled the desktop (CGRectNull: not zoomed)
@property (nonatomic, copy) void (^onClose)(DMNativeWindow *w);
@property (nonatomic, assign) BOOL dm_wasMinimized;
@property (nonatomic, copy) void (^onActiveChanged)(DMNativeWindow *w, BOOL active);
@property (nonatomic, copy) NSString *layoutName;          // the Window menu's layout it was put in ("left", "right"...): kept after a turn; nil once moved
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame;
- (BOOL)dm_takesPoint:(CGPoint)q;                          // (the window, or one of its resize grips, which reach a little outside it)
- (void)show;          // on screen, in front, active
- (void)activate;
- (void)close;
- (void)minimize;
- (void)zoom;
- (BOOL)dm_isChrome:(UIView *)v;   // (v is in the title bar or a resize corner)
@end
// A sheet, like a Mac's: a panel dropping from under the title bar over the dimmed window (UIKit alerts presented on the layer would not turn
// with the Home Screen, see DMNativeUpdateRotation). field: the text of a text field in it, or nil for none. then: the action's handler.
static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to);   // (WindowKeys.h: the title bar's frame from before, in step with -zoom too)
@interface DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then;
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel;
- (BOOL)hasSheet;
@end

// ---- the layer ------------------------------------------------------------------------------------------------------------------------------
// The layer's root controller: first responder while a native window is active, so a hardware keyboard's shortcuts reach that window
// (its -dm_keyCommands, sent on to it by -forwardingTargetForSelector:).
@interface DMNativeKeyView : UIView
@end
static DMNativeKeyView *gNativeKeys;
static BOOL DMDesktopHasKeysNow(void);   // (Desktop.h: the desktop -- Finder's -- was clicked last, or a name is edited on it)
@implementation DMNativeKeyView
- (BOOL)canBecomeFirstResponder { return YES; }
- (NSArray<UIKeyCommand *> *)keyCommands {
    id w = gNativeActive;
    if (DMDesktopHasKeysNow()) return @[];   // (the desktop's keys meanwhile, 1.7.8: a native window's shortcut -- Command-Delete -- must not act on its own selection)
    return [w respondsToSelector:@selector(dm_keyCommands)] ? ((NSArray *(*)(id, SEL))objc_msgSend)(w, @selector(dm_keyCommands)) : @[];
}
- (id)forwardingTargetForSelector:(SEL)sel { return [gNativeActive respondsToSelector:sel] ? gNativeActive : [super forwardingTargetForSelector:sel]; }
- (BOOL)respondsToSelector:(SEL)sel { return [super respondsToSelector:sel] || (NSStringFromSelector(sel).length > 6 && [NSStringFromSelector(sel) hasPrefix:@"dm_key"] && [gNativeActive respondsToSelector:sel]); }
@end
// SpringBoard holds the keyboard focus while a native window is active (normally the front app has it), and gives it back when it is not
// (common/FocusLock.h: -lockFocusToSpringBoardWindowScene:forReason: on iPadOS 16/17, -lockFocusToSpringBoardForReason: on 15, the typed
// -focusLockSpringBoardWindowScene:forReason: on 18).
static id gNativeFocusLock;
static void DMKeyboardDockWatch(void);   // (Desktop.h: the Dock goes under while our own on-screen keyboard is up)
static void DMNativeFocus(BOOL take) {
    if (!take) {
        id l = gNativeFocusLock; gNativeFocusLock = nil;
        if (!l) return;
        MSBDFocusUnlock(l);
        DMLog(@"[native] keyboard focus given back to the apps");
        return;
    }
    if (gNativeFocusLock) return;
    DM_FEATURE_MARK("native-focus-lock");
    DMKeyboardDockWatch();
    NSString *how = nil;
    gNativeFocusLock = MSBDFocusLock(gNativeLayer.windowScene, @"MacStatusBar Finder", &how);
    DMLog([NSString stringWithFormat:@"[native] keyboard focus to SpringBoard: %@%@", gNativeFocusLock ? NSStringFromClass([gNativeFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}
static BOOL DMNativeYes(id self, SEL _cmd) { return YES; }
#include "../common/EditMenuRule.h"
static void DMNativeUpdateRotation(void);
static void DMNativeRelayoutForTurn(void);
static BOOL DMViewNearlyScreen(UIView *v);
static void DMNativeSyncTextEffectsLevel(void);
static UIView *gNativeRotator;
static UIWindow *gNativePinnedLayer;
static UIView *gNativePinnedRotator;

static void DMNativeKeepUIKitOverlaysInFront(UIWindow *layer) {
    if (!layer) return;
    NSArray<UIView *> *parents = layer.rootViewController.view ? @[layer, layer.rootViewController.view] : @[layer];
    for (UIView *parent in parents) {
        NSArray<UIView *> *subs = [parent.subviews copy];
        for (UIView *sub in subs) {
            if (sub == gNativeRotator || sub == gNativePinnedRotator || sub == gNativeKeys || sub == layer.rootViewController.view) continue;
            const char *cn = class_getName([sub class]);
            if (MSBDNativeIsOverlayClass(cn)) [parent bringSubviewToFront:sub];
        }
    }
}

static UIView *DMNativeOverlayHitInLayer(UIWindow *layer, CGPoint p, UIEvent *e) {
    if (!layer || gNativeAway) return nil;
    NSArray<UIView *> *parents = layer.rootViewController.view ? @[layer, layer.rootViewController.view] : @[layer];
    for (UIView *parent in parents) {
        for (UIView *sub in [parent.subviews reverseObjectEnumerator]) {
            if (sub == gNativeRotator || sub == gNativePinnedRotator || sub == gNativeKeys || sub == layer.rootViewController.view) continue;
            if (sub.hidden || sub.alpha < 0.01 || !sub.userInteractionEnabled) continue;
            if (!MSBDNativeIsOverlayClass(class_getName([sub class]))) continue;
            CGPoint q = [layer convertPoint:p toView:sub];
            UIView *hit = [sub hitTest:q withEvent:e];
            if (hit && hit != sub && !DMViewNearlyScreen(hit)) return hit;
            if (hit == sub && !DMViewNearlyScreen(sub)) return hit;
        }
    }
    return nil;
}

// (the layer's own layout pass: the system turns the window inside its rotation animation, so the container and the windows follow in the same
//  animation, at once -- not on the next timer tick)
static void DMNativeLayerLayout(UIWindow *self, SEL _cmd) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    DMNativeUpdateRotation();
    DMNativeRelayoutForTurn();
    DMNativeKeepUIKitOverlaysInFront(self);
}
static BOOL DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint);
static id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    if (gOverlay && gOverlay.superview && [gOverlay isDescendantOfView:self]) {   // (a Finder item menu is open: its catch-all takes every touch, closing it)
        struct objc_super sup = { self, [self superclass] };
        return ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
    }
    if (self.rootViewController.presentedViewController) {   // (a Quick Look panel, an alert, a share sheet: modal, it takes every touch)
        struct objc_super sup = { self, [self superclass] };
        id hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
        if (DMTestFlag("/tmp/macstatusbar-debug") && e) DMLog([NSString stringWithFormat:@"[native] presented: hit at %@ -> %@", NSStringFromCGPoint(p), NSStringFromClass([hit class])]);
        return hit;
    }
    // (never in the menu bar's strip: a window whose top sits at the desktop's top grew its touch area 11 pt up over the menu bar on every side,
    //  and on iPadOS 15 the menu bar (UIStatusBarWindow, 999) is below the active layer -- the lower half of the menu titles and status items did
    //  nothing, M1 30 Sep. Only the two bottom resize grips reach outside a window now.)
    CGPoint sp = [self convertPoint:p toCoordinateSpace:self.screen.coordinateSpace];
    if (sp.y < CGRectGetMinY(DMNativeDesktop())) return nil;
    // (faded out of the way of the App Library, an icon menu, the App Switcher or Guided Access, DMNativeTick: no window takes a touch -- the windows'
    //  own hit test let them go then, but the window under the point was still returned below, and the layer, over the Home Screen's window, took
    //  every App Library tap over a native window: iPad 2 16.7.7, M1 15.6.1, 1.7.7 fix round)
    if (gNativeAway) return nil;
    if (DMWindowPinBlocksUnpinnedNativePoint(self, p)) return nil;
    UIView *overlayHit = DMNativeOverlayHitInLayer(self, p, e);
    if (overlayHit) return overlayHit;
    for (DMNativeWindow *w in [gNativeWindows reverseObjectEnumerator]) {
        if (w.hidden || ![w isDescendantOfView:self]) continue;
        CGPoint q = [self convertPoint:p toView:w];
        if ([w dm_takesPoint:q]) {
            struct objc_super sup = { self, [self superclass] };
            UIView *hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
            return hit ?: w;
        }
    }
    return nil;   // (outside every native window: the touch goes to whatever is below)
}
static UIWindow *DMNativeLayer(void) {
    if (gNativeLayer) return gNativeLayer;
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
        if (!base || ![base instancesRespondToSelector:initRole]) { DMLog(@"[native] the window class or initializer is missing"); return nil; }
        Class sub = objc_getClass("MSBNativeLayer");
        if (!sub) {
            sub = objc_allocateClassPair(base, "MSBNativeLayer", 0);
            class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMNativeLayerHitTest, "@@:{CGPoint=dd}@");
            // (it has to be able to become the key window, or a text field in a native window never gets the keys: SpringBoard's
            //  orientation-window class refused, the layer stayed non-key while Search was first responder)
            class_addMethod(sub, @selector(canBecomeKeyWindow), (IMP)DMNativeYes, "B@:");
            class_addMethod(sub, @selector(layoutSubviews), (IMP)DMNativeLayerLayout, "v@:");
            class_addMethod(sub, NSSelectorFromString(@"_canBecomeKeyWindow"), (IMP)DMNativeYes, "B@:");
            DMScrollTurnWindowClass(sub);   // (a trackpad's scroll in a turned window: UIKit is told the orientation it is shown in, StatusBar.x)
            objc_registerClassPair(sub);
        }
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarNativeWindows");
        w.backgroundColor = [UIColor clearColor];
        w.windowLevel = kNWBackLevel;
        w.hidden = YES;
        if (!w.rootViewController) w.rootViewController = [UIViewController new];   // (a presenter for alerts and share sheets)
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativeKeys = [[DMNativeKeyView alloc] initWithFrame:CGRectMake(0, 0, 1, 1)];   // (the keyboard's first responder while a native window is active)
        gNativeKeys.userInteractionEnabled = NO;
        [(w.rootViewController.view ?: w) addSubview:gNativeKeys];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativeLayer = w;
        DMSnapInvalidate();
        DMLog([NSString stringWithFormat:@"[native] layer window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[native] layer window failed: %@", e]); }
    return gNativeLayer;
}
// The windows live in a container with the screen's shape, turned with the screen. On iPadOS 16 SpringBoard's orientation window keeps its
// portrait bounds while the scene is turned (our menu window has the same, see DMMenuHost): content put in it directly stayed portrait when the
// Home Screen turned. The container is turned to how the layer really lies on the screen (UIKit's own conversion), like the menus' rotator.
// Each layer is measured BY ITSELF (common/NativeTurn.h): on 16 such a window keeps the shape it was made or last shown in, so the native
// windows' layer and the pinned windows' layer can lie differently at the same moment (made in landscape: 1024 x 768 in portrait; made hidden:
// 768 x 1024 in landscape -- iPadOS 16.7.7). The pinned layer's container was given the native layer's turn and size, and a pinned Finder or
// Trash window was drawn a quarter or half turn off wherever the two lay differently (GitHub #22, 1.8.9.5).
// (only measured while the layer is on screen: a hidden window keeps stale bounds -- iPadOS 15 turns this window class itself once it
//  shows, and a turn worked out while hidden launched Finder sideways on iPadOS 15)
static BOOL DMNativeTurnRotator(UIWindow *l, UIView *rot, _Atomic int *scrollTurn, CGFloat *outAngle) {
    if (!l || !rot || l.hidden) return NO;
    CGSize screen = [UIScreen mainScreen].bounds.size, win = l.bounds.size;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGPoint o = [l convertPoint:CGPointZero toCoordinateSpace:scr], x = [l convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    MSBDNativeRotator g = MSBDNativeRotatorFor(win.width, win.height, screen.width, screen.height, o.x, o.y, x.x, x.y);
    CGAffineTransform t = fabs(g.angle) > 0.01 ? CGAffineTransformMakeRotation(g.angle) : CGAffineTransformIdentity;
    if (scrollTurn) atomic_store(scrollTurn, MSBDScrollTurnOrientation(g.angle));   // (a trackpad's scroll in the windows is turned as they are shown: DMScrollDeltaToFixed)
    if (outAngle) *outAngle = g.angle;
    CGRect b = CGRectMake(0, 0, g.bw, g.bh);
    CGPoint c = CGPointMake(g.cx, g.cy);
    if (CGAffineTransformEqualToTransform(rot.transform, t) && CGRectEqualToRect(rot.bounds, b) && hypot(rot.center.x - c.x, rot.center.y - c.y) < 0.5) return NO;
    rot.transform = CGAffineTransformIdentity;
    rot.bounds = b;
    rot.center = c;
    rot.transform = t;
    return YES;
}
static void DMNativeUpdateRotation(void) {
    CGFloat angle = 0;
    if (DMNativeTurnRotator(gNativePinnedLayer, gNativePinnedRotator, &gDMNativePinnedScrollTurn, &angle))
        DMLog([NSString stringWithFormat:@"[native] turned: pinned container %@ angle %.0f (pinned layer %@, screen %@)", NSStringFromCGRect(gNativePinnedRotator.bounds), angle * 180.0 / M_PI,
               NSStringFromCGSize(gNativePinnedLayer.bounds.size), NSStringFromCGSize([UIScreen mainScreen].bounds.size)]);
    if (DMNativeTurnRotator(gNativeLayer, gNativeRotator, &gDMNativeScrollTurn, &angle))
        DMLog([NSString stringWithFormat:@"[native] turned: container %@ angle %.0f (layer %@, screen %@)", NSStringFromCGRect(gNativeRotator.bounds), angle * 180.0 / M_PI,
               NSStringFromCGSize(gNativeLayer.bounds.size), NSStringFromCGSize([UIScreen mainScreen].bounds.size)]);
}
static UIView *DMNativeHost(void) {
    UIWindow *l = DMNativeLayer(); if (!l) return nil;
    UIView *root = l.rootViewController.view ?: l;
    if (!gNativeRotator) { gNativeRotator = [UIView new]; gNativeRotator.backgroundColor = [UIColor clearColor]; }
    if (gNativeRotator.superview != root) [root addSubview:gNativeRotator];
    DMNativeUpdateRotation();
    return gNativeRotator;
}
// Where the app windows are right now: the highest level any engine's app window uses (Stage Manager's switcher window 5, Aerial / MilkyWay
// window layer, Zetsu's own windows). The active native window sits just above; our menu bar (1040) stays above everything.
static CGFloat DMNativeFrontLevel(void) {
    CGFloat top = 5.0;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w.windowLevel >= kMenuWindowLevel - 1.0) continue;
        NSString *c = NSStringFromClass([w class]);
        // (AXPassthroughWindow: MilkyWay4's window layer on iPadOS 15, 1033 -- left out, an active Finder stood at 6, behind every MilkyWay4 window and
        //  the Dock, its window not to be seen while the menu bar said Finder: M1 15.6.1, 1.6.0, there since the first native window. The Dock's
        //  floor, the desktop's rename window and the Mac Switcher already count it.)
        if ([c isEqualToString:@"AerialWindow"] || [c containsString:@"MilkyWay"] || [c isEqualToString:@"AXPassthroughWindow"] || DMIsZetsuWindow(w)) top = MAX(top, w.windowLevel);
    }
    CGFloat want = MIN(top + 1.0, kMenuWindowLevel - 2.0);
    // (a status bar menu or dialog is open: the native windows stand just below the window it is shown in, like the engines' windows -- on
    //  iPadOS 15 menus open in the status bar's own window (999), under an active Finder (1034): the menu was hidden behind Finder, M1 30 Sep)
    UIWindow *menuHost = gOverlay.window;
    if (menuHost && menuHost != gNativeLayer) want = MIN(want, menuHost.windowLevel - 0.5);
    // (a Dock icon's menu, open: just under the Dock's window that holds it, as the engines' windows go under the Dock then (kBelowDockLevel) --
    //  an active native window stood at 1034 on Aerial, over the Dock's window (25), and Activity Monitor's own Dock menu opened behind its window:
    //  its rows and a tap beside it went to the window, M1 15.6.1, 1.7.7 RC. Over it now, the Dock's window takes every touch it answers while the
    //  menu is open (its hit test keeps them, 1.7.7 fix round).)
    UIWindow *dockMenuHost = gDockMenuOpen ? gDockMenuWindow : nil;
    if (dockMenuHost && dockMenuHost != gNativeLayer) want = MIN(want, dockMenuHost.windowLevel - 0.5);
    return want;
}
static void DMFinderPublishWindowCount(void);
static void DMWindowPinSyncNative(void);
static void DMNativeApplyLevel(void) {
    DMFinderPublishWindowCount();   // (the Dock's Finder dot: a window opened, closed or minimized passes here)
    if (!gNativeLayer) return;
    BOOL any = NO; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) any = YES;
    gNativeLayer.hidden = !any;
    CGFloat want = gNativeActive ? DMNativeFrontLevel() : kNWBackLevel;
    if (fabs(gNativeLayer.windowLevel - want) > 0.01) {
        gNativeLayer.windowLevel = want;
        DMLog([NSString stringWithFormat:@"[native] layer at level %.1f (%@)", want, gNativeActive ? [@"active: " stringByAppendingString:gNativeActive.title ?: @"?"] : @"inactive"]);
    }
    DMWindowPinSyncNative();
    DMNativeSyncTextEffectsLevel();
}
static void DMNativeFollowActiveEditMenu(void);
static NSMapTable<UIWindow *, NSArray<NSNumber *> *> *gNativeTextEffectsSaved;
static void DMNativeSyncTextEffectsLevel(void) {
    UIWindow *hostLayer = gNativeActive.window ?: gNativeLayer;
    BOOL active = gNativeActive != nil && !gNativeActive.hidden;
    BOOL hidden = !hostLayer || hostLayer.hidden;
    if (!gNativeTextEffectsSaved) gNativeTextEffectsSaved = [NSMapTable weakToStrongObjectsMapTable];
    if (!active || gNativeAway || hidden) {
        for (UIWindow *tew in [[gNativeTextEffectsSaved keyEnumerator] allObjects]) {
            NSArray<NSNumber *> *pair = [gNativeTextEffectsSaved objectForKey:tew];
            if (pair.count == 2 && fabs(tew.windowLevel - pair[1].doubleValue) < 0.05) {
                tew.windowLevel = pair[0].doubleValue;
            }
        }
        [gNativeTextEffectsSaved removeAllObjects];
        return;
    }
    static dispatch_once_t obsOnce;
    dispatch_once(&obsOnce, ^{
        for (NSNotificationName nn in @[UIWindowDidBecomeVisibleNotification, UIKeyboardWillShowNotification, UIKeyboardDidShowNotification]) {
            [[NSNotificationCenter defaultCenter] addObserverForName:nn object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (gNativeActive && !gNativeAway) DMNativeFollowActiveEditMenu();
            }];
        }
    });
    UIScreen *mainScr = [UIScreen mainScreen];
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || (w.screen ?: mainScr) != mainScr) continue;
        NSString *cn = NSStringFromClass([w class]);
        if (![cn containsString:@"TextEffects"]) continue;
        NSArray<NSNumber *> *saved = [gNativeTextEffectsSaved objectForKey:w];
        double baseLevel = saved.count == 2 ? saved[0].doubleValue : w.windowLevel;
        double raised = baseLevel;
        if (MSBDNativeTextEffectsLevel(true, gNativeAway, false, hostLayer.windowLevel, kMenuWindowLevel, baseLevel, &raised)) {
            if (fabs(w.windowLevel - raised) > 0.01) w.windowLevel = raised;
            [gNativeTextEffectsSaved setObject:@[@(baseLevel), @(raised)] forKey:w];
        } else if (saved.count == 2) {
            if (fabs(w.windowLevel - saved[1].doubleValue) < 0.05) w.windowLevel = baseLevel;
            [gNativeTextEffectsSaved removeObjectForKey:w];
        }
    }
}

__attribute__((unused)) static UIResponder *DMNativeActiveTypingResponder(DMNativeWindow *nw) {
    if (!nw || nw.hidden) return nil;
    UIWindow *hostLayer = nw.window ?: gNativeLayer;
    UIResponder *fr = nil;
    @try { fr = hostLayer ? [hostLayer valueForKey:@"firstResponder"] : nil; } @catch (id e) { fr = nil; }
    if ([fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:nw]) return fr;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:nw];
    int visited = 0;
    while (q.count && visited < 8192) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        visited++;
        if (v.isFirstResponder) return v;
        if (!v.hidden) [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void DMNativeFollowActiveEditMenu(void) {
    if (!gNativeActive || gNativeActive.hidden || gNativeAway) { DMNativeSyncTextEffectsLevel(); return; }
    UIWindow *hostLayer = gNativeActive.window ?: gNativeLayer;
    if (hostLayer) DMNativeKeepUIKitOverlaysInFront(hostLayer);
    DMNativeSyncTextEffectsLevel();
}

// The native window that acts as the front app for the menu bar, or nil.
static DMNativeWindow *DMNativeActiveApp(void) { return (gNativeActive && !gNativeActive.hidden && !gNativeLayer.hidden) ? gNativeActive : nil; }
static BOOL DMNativeAnyActive(void) { return DMNativeActiveApp() != nil; }   // (StatusBar.x's Command-Tab hooks)
// Traffic lights: each native window's lights stand for it alone ("native:<address>"), and while one is active that is the active window for every
// set of lights (DMActiveBundleForLights) -- exactly one colored set on the screen, as on a Mac.
static NSString *DMNativeLightsTokenFor(DMNativeWindow *w) { return w ? [NSString stringWithFormat:@"native:%p", w] : nil; }
static NSString *DMNativeLightsToken(void) { return DMNativeLightsTokenFor(DMNativeActiveApp()); }
static void DMDesktopYieldKeys(void);   // (Desktop.h)
static void DMAMCmdTabAppsForward(void);   // (ActMonDock.h: the apps have the screen again, for Command-Tab's order, 1.7.8)
// The active window has the keys: SpringBoard holds the keyboard focus, the layer is the key window, and our key view its first responder -- unless
// something is presented over the windows, or a text field of this window has the typing.
#include "../common/WindowPin.h"
static void DMNativeTakeKeys(DMNativeWindow *w) {
    DMNativeFocus(YES);
    // (typing goes to the active window only: a text field / view of this window keeps its own host layer -- gNativePinnedLayer when pinned, else
    //  gNativeLayer -- as keyWindow; otherwise gNativeLayer is keyWindow and gNativeKeys takes first responder for hardware shortcuts)
    UIWindow *host = w.window ?: gNativeLayer;
    UIResponder *fr = nil; @try { fr = host ? [host valueForKey:@"firstResponder"] : nil; } @catch (id e) {}
    BOOL typingHere = host && [UIResponder dm_currentFirstResponderIsIn:host] && [fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w];
    BOOL modalUp = gNativeLayer.rootViewController.presentedViewController != nil || (gNativePinnedLayer && gNativePinnedLayer.rootViewController.presentedViewController != nil);
    MSBDPinNativeKeyFocus kf = MSBDPinDecideNativeKeyFocus(typingHere ? 1 : 0, modalUp ? 1 : 0);
    if (kf.hostLayerTakesKey) {
        if (!host.isKeyWindow) [host makeKeyWindow];
    } else {
        if (!gNativeLayer.isKeyWindow) [gNativeLayer makeKeyWindow];
        if (kf.keyCatcherTakesFirstResponder && !gNativeKeys.isFirstResponder) [gNativeKeys becomeFirstResponder];
    }
}
static void DMNativeSetActive(DMNativeWindow *w) {
    if (!w) DMNativeFocus(NO);   // (no native window active: the keyboard goes back to the apps, whatever the path here)
    if (w && w != gNativeActive) DMHomeFolderMovedOn(@"a native window was made active");   // (a folder the windows stepped aside for no longer counts, StatusBar.x)
    // (a native window made active -- touched, opened, brought forward -- has the keys again, not the desktop that was clicked meanwhile, 1.7.8)
    if (w) DMDesktopYieldKeys();
    if (w == gNativeActive) { if (w) DMNativeTakeKeys(w); DMNativeApplyLevel(); return; }
    DMNativeWindow *was = gNativeActive;
    gNativeActive = w;
    if (was) { [was endEditing:YES]; [was setNeedsLayout]; if (was.onActiveChanged) was.onActiveChanged(was, NO); }
    if (w && !was) { gNativeFrontAtActivation = [DMActiveApp() bundleIdentifier] ?: @""; gNativeActivatedAt = CACurrentMediaTime(); }
    if (w) {
        [gNativeWindows removeObjectIdenticalTo:w]; [gNativeWindows addObject:w];
        [w.superview bringSubviewToFront:w];
        [w setNeedsLayout]; if (w.onActiveChanged) w.onActiveChanged(w, YES);
        DMNativeTakeKeys(w);
    } else {
        if ([gNativeLayer isKeyWindow]) [gNativeLayer endEditing:YES];
        if (gNativePinnedLayer && [gNativePinnedLayer isKeyWindow]) [gNativePinnedLayer endEditing:YES];
        [gNativeKeys resignFirstResponder];
        DMNativeFocus(NO);
    }
    DMNativeApplyLevel();
    DMNativeMenuBarChanged();
    DMLightGroupsRefresh();   // (the lights: this window's colored, every other window's grey)
    if (!w) DMAMCmdTabAppsForward();   // (the apps have the screen again: Command-Tab's order looks at the app in front only once they settled)
}
// An app comes forward by another way than a touch (Command-Tab's pick): the native windows step back behind the app windows, as an app icon's tap
// makes them (the front-app watcher can't see the app that was already in front behind them come forward).
#include "../common/WindowOrder.h"
static void DMNativeStepBack(NSString *why) {
    if (!gNativeActive) return;
    DMLog([NSString stringWithFormat:@"[native] %@: native windows inactive", why]);
    DMNativeSetActive(nil);
}
// 1.8.9.1 (B127): Window > Bring All to Front for our native windows (Finder, TextEdit): all visible native windows come forward, and any smaller
// visible native window completely covered by a larger one rises above it in relative order instead of being re-buried by [active activate].
static void DMNativeBringAllToFront(DMNativeWindow *active) {
    NSArray<DMNativeWindow *> *snap = [gNativeWindows copy];
    int n = (int)MIN(snap.count, (NSUInteger)64), apps[64], order[64];
    CGRect frames[64]; bool shown[64];
    for (int i = 0; i < n; i++) {
        DMNativeWindow *x = snap[i];
        shown[i] = !x.hidden && x.superview != nil;
        frames[i] = shown[i] ? x.frame : CGRectNull;
        apps[i] = shown[i] ? 1 : 0;
    }
    if (active && !active.hidden) [active activate];
    int m = MSBDOrderBringAllToFront(apps, frames, shown, n, 1, order);
    DMNativeWindow *top = nil;
    for (int i = 0; i < m; i++) {
        if (!shown[order[i]]) continue;
        DMNativeWindow *x = snap[order[i]];
        [gNativeWindows removeObjectIdenticalTo:x]; [gNativeWindows addObject:x];
        [x.superview bringSubviewToFront:x];
        top = x;
    }
    if (top && top != gNativeActive) DMNativeSetActive(top);
}
// SpringBoard saw a touch begin (-[SpringBoard sendEvent:]): in a native window it becomes active; in an app window or on the Home Screen the
// native windows become inactive. Touches on our menu bar, menus, the Dock or the system's own overlays change nothing (Finder's menus are used
// from the menu bar while Finder stays active).
// A window above the native layer that really takes a touch there (our menus, the Dock, an alert) -- not SpringBoard's full-screen helpers that
// answer every hit test (the keyboard's text-effects windows, the system gesture window, the status bar, Stage Manager's pass-through views).
static UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) {
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w.windowLevel <= aboveLevel || w.alpha < 0.01) continue;
        NSString *c = NSStringFromClass([w class]);
        if (DMSBIsBarWindowName(c) || [c isEqualToString:@"_UISystemGestureWindow"] || [c containsString:@"Recording"] || [c containsString:@"TextEffects"]
            || [c containsString:@"RemoteKeyboard"] || [c containsString:@"InputWindow"]) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:w.screen.coordinateSpace] withEvent:nil];   // (p: the SCREEN's point)
        if (!h || h == w || h == w.rootViewController.view || [NSStringFromClass([h class]) containsString:@"PassThrough"] || [NSStringFromClass([h class]) isEqualToString:@"SBFluidSwitcherContentView"]) continue;
        return w;
    }
    return nil;
}
// The native window a touch at this SCREEN point is for, or nil: a visible native window there that nothing above it takes (while inactive the
// layer sits behind the apps: an app window over it keeps its touches). A panel or sheet up over Finder: the active window (modal, every touch).
static BOOL gNativeLastHitChrome;   // (the last DMNativeWindowAtScreenPoint answer was on a window's title bar or resize corner)
static DMNativeWindow *DMNativeWindowAtScreenPoint(CGPoint p) {
    gNativeLastHitChrome = NO;
    if (!gNativeLayer || gNativeLayer.hidden || gNativeAway || !gNativeWindows.count || gNativeRotator.alpha < 0.01) return nil;
    CGPoint lp = [gNativeLayer convertPoint:p fromCoordinateSpace:gNativeLayer.screen.coordinateSpace];
    UIView *hit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), lp, nil);
    BOOL hitPinned = NO;
    if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        CGPoint pp = [gNativePinnedLayer convertPoint:p fromCoordinateSpace:gNativePinnedLayer.screen.coordinateSpace];
        UIView *ph = DMNativeLayerHitTest(gNativePinnedLayer, @selector(hitTest:withEvent:), pp, nil);
        if (ph) { hit = ph; hitPinned = YES; }
    }
    if (!hit) return nil;
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) { gNativeLastHitChrome = [(DMNativeWindow *)v dm_isChrome:hit]; break; }
    if (!hitPinned && !gNativeActive && DMNativeWindowTaking(p, gNativeLayer.windowLevel)) return nil;
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) return (DMNativeWindow *)v;
    return gNativeActive;
}
// The same for a touch SpringBoard's system gestures see (-[SBFluidSwitcherGestureManager gestureRecognizer:shouldReceiveTouch:]): its screen
// point from the touch's own window (the system gesture window is portrait on iPadOS 16 in landscape). Asked once per recogniser for the same
// touch: the answer is kept for that touch.
static DMNativeWindow *DMNativeWindowForTouch(UITouch *t, BOOL *onChrome) {
    static __weak UITouch *lastTouch; static NSTimeInterval lastStamp; static __weak DMNativeWindow *lastWin; static BOOL lastChrome;
    if (onChrome) *onChrome = NO;
    if (!t) return nil;
    if (t == lastTouch && t.timestamp == lastStamp) { if (onChrome) *onChrome = lastChrome; return lastWin; }
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    if (screen != [UIScreen mainScreen]) return nil;   // (native windows are on the iPad's screen only)
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    DMNativeWindow *w = DMNativeWindowAtScreenPoint(p);
    lastTouch = t; lastStamp = t.timestamp; lastWin = w; lastChrome = w && gNativeLastHitChrome;
    if (onChrome) *onChrome = lastChrome;
    return w;
}
// Is this SCREEN point on SpringBoard's own keyboard (shown for one of our fields)? Its windows answer hit tests over the whole screen, so only the
// keyboard's own visible part counts (UIInputSetHostView, the view the keyboard is shown in). A key press must not count as a click outside:
// it sent a native window back, and ended a name being edited on the desktop -- the keyboard went away with the first key (iPad 2, iPadOS 16).
// (only while it is really up: gOwnKeyboardFrame, from the keyboard's own show / hide notifications -- the host view keeps its frame and stays
//  unhidden after the keyboard went, and a later tap there on an app window left Finder active in front of it)
// iPadOS 18 also keeps host views as big as the whole screen in both keyboard windows (18.5, a hardware keyboard: one of {0, 0, 1366, 1024} in
// UITextEffectsWindow and in UIRemoteKeyboardWindow, next to the keyboard's own {0, 952.5, 1366, 509}): no keyboard covers the whole screen, so
// such a view is a container, looked into, never the keyboard -- every tap counted as one on the keyboard, and a tap on an app window left a
// typing Finder or TextEdit window active in front of it (A12Z, 1.6.0). Looked into as a level of its own (four levels, as before, below it).
// Also what the keyboard window itself shows at the point (its hit test; the window and views as big as the screen are no answer -- they take
// every point): the keyboard's own menu (18's "Show Keyboard / Show Emoji" from the bar of a hardware keyboard, a _UIContextMenuContainerView in
// UITextEffectsWindow, not in any host: a tap on it sent Finder back and the keyboard went, A12Z 18.5), a key of a keyboard drawn straight in a
// host as big as the screen (1.6.0 code review: the floating keyboard).
// Each keyboard window's own root, UIInputSetContainerView, is a UIInputSetHostView too (a subclass) and is never the keyboard either: as big as its
// window, it took every point for one on the keyboard (15-17 before 1.6.0); a text effects window of another scene has one of {1024, 512}, which
// lies over the left half of the screen once converted (iPad 2, 16.7.7) -- a tap on an app window there left Finder active. Looked into, like a
// host as big as the screen (StatusBar.x DMKeyboardHostIsContainer).
// With no docked on-screen keyboard up (gOwnKeyboardFrame empty: a hardware keyboard's bar only -- {0, 834, 0, 0} on 15.6.1 --, or the floating
// keyboard -- {0, 0, 0, 0}) only the keyboard window's own hit test is asked, and only a view narrower than the screen counts: the bar's buttons
// and pill, the bar's menu ("Keyboard Settings... / Show Keyboard / Show Emoji", a stack view in UIRemoteKeyboardWindow on 15), the floating
// keyboard's keys (its layout view, 320 x 216). Before, nothing counted then: a tap on "Show Keyboard" sent Finder back, its search field lost the
// typing and no keyboard came, and a key of the floating keyboard did the same (M1 15.6.1, 1.6.0 parity check; also in 1.5.2; 18's hardware
// keyboard has a 3 pt frame, so a8c29de's hit test already ran there). The bar's own view (TUISystemInputAssistantView) is as wide as the screen
// and clear, and a touch on its clear part goes on to the window below (M1: a tap at {30, 800} reached the Home Screen), so a hit that wide is no
// answer without a docked keyboard.
static CGRect gOwnKeyboardFrame;           // (our own keyboard on the screen, screen points; zero when none -- Desktop.h's keyboard watch)
// A view about as big as the screen is a container, never a keyboard or a menu: none of them is 90% of the screen's width and 75% of its height.
// (The keyboard windows' hits here; the desktop's typing window's own hit test too, Desktop.h DMDesktopRenameHitTest: UIKit's menu containers there.)
static BOOL DMViewNearlyScreen(UIView *v) {
    CGSize b = v.bounds.size, s = [UIScreen mainScreen].bounds.size;
    CGFloat sw = MAX(s.width, s.height), sh = MIN(s.width, s.height);
    return (b.width >= sw * 0.9 && b.height >= sh * 0.75) || (b.height >= sw * 0.9 && b.width >= sh * 0.75);
}
static UIView *DMKeyboardWindowHit(UIWindow *w, CGPoint wp) {   // (what a keyboard window shows at that point of its own: a view of its own there, else nil)
    UIView *hit = nil;
    @try { hit = [w hitTest:wp withEvent:nil]; } @catch (NSException *e) { hit = nil; }
    if (!hit || hit == w || hit.hidden || hit.alpha < 0.01 || DMKeyboardHostIsContainer(hit) || hit.bounds.size.height <= 1.0 || hit.bounds.size.width <= 1.0) return nil;
    if (DMViewNearlyScreen(hit)) return nil;   // (nearly the whole screen is a container too)
    return hit;
}
static BOOL DMPointOnOwnKeyboard(CGPoint p) {
    BOOL keyboardUp = !CGRectIsEmpty(gOwnKeyboardFrame);   // (no: a hardware keyboard's bar, or the floating keyboard -- see above)
    Class host = objc_getClass("UIInputSetHostView");
    if (!host) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01) continue;
        NSString *c = NSStringFromClass([w class]);
        if (![c containsString:@"RemoteKeyboard"] && ![c containsString:@"TextEffects"]) continue;
        id<UICoordinateSpace> scr = (w.screen ?: [UIScreen mainScreen]).coordinateSpace;
        UIView *shown = DMKeyboardWindowHit(w, [w convertPoint:p fromCoordinateSpace:scr]);
        if (shown && (keyboardUp || [shown convertRect:shown.bounds toCoordinateSpace:scr].size.width < scr.bounds.size.width * 0.9)) return YES;
        if (!keyboardUp) continue;   // (the hosts keep their frames when no keyboard is up: only while it is)
        // (each view with the levels still to look into below it: four from the window, as before 1.6.0; a container takes none)
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        NSMutableArray<NSNumber *> *left = [NSMutableArray arrayWithObject:@4];
        while (todo.count) {
            UIView *v = todo.lastObject; int n = left.lastObject.intValue;
            [todo removeLastObject]; [left removeLastObject];
            if (n <= 0) continue;
            for (UIView *sub in v.subviews) {
                if (sub.hidden || sub.alpha < 0.01) continue;
                if ([sub isKindOfClass:host]) {
                    CGPoint lp = [sub convertPoint:p fromCoordinateSpace:scr];
                    if (DMKeyboardHostIsContainer(sub)) { [todo addObject:sub]; [left addObject:@(n)]; continue; }   // (the window's root, or the whole screen: a container)
                    if (sub.bounds.size.height > 1.0 && CGRectContainsPoint(sub.bounds, lp)) return YES;
                } else { [todo addObject:sub]; [left addObject:@(n - 1)]; }
            }
        }
    }
    return NO;
}
// The last press that brought a native window forward, and the window in front before it. A drag that press starts (an item of a Finder window
// that was behind) sends the window back behind the one that was in front, as a Mac's Finder drags from an inactive window without activating
// it: brought forward at the press, the source covered the window the item was dragged to, and the drop landed in the source's own folder
// ("nothing to do") -- two overlapping Finder windows, A12Z 18.5, 25 Oct. The window still comes forward for a press that is not a drag.
static __weak DMNativeWindow *gNativeRaisedFrom, *gNativeRaisedTo;
static CFTimeInterval gNativeRaisedAt;
static BOOL DMNativeUndoRaise(DMNativeWindow *source) {
    DMNativeWindow *back = gNativeRaisedFrom;
    if (!source || source != gNativeRaisedTo || !back || back.hidden || CACurrentMediaTime() - gNativeRaisedAt > 3.0) return NO;
    gNativeRaisedTo = nil;
    DMNativeSetActive(back);
    return YES;
}
// A pointer's secondary click on a native window (1.8.8.1, B63): a mouse's right button, a trackpad's two-finger click, or its two-finger tap with
// Tap to Click. It reaches SpringBoard as a DIRECT touch (type 0: SpringBoard does not opt into indirect input) whose event has the secondary
// button, and UIKit gives that touch to one kind of recognizer only, a context menu interaction's own: every other recognizer allows the primary
// button alone, whatever its buttonMaskRequired says (UIKit 18.7, the Mac's copy: -[UIGestureRecognizer _defaultAllowedMouseButtons] is 1, and 3
// only for its contextual menu recognizer). Finder's own secondary-click taps (Indirect Pointer touches only, the secondary button) so never saw
// one, and its menus did not open.
// A window's menu opens from its context menu interaction's ask for a configuration instead, which comes as the button goes down; a finger's
// press and a primary click are asked about too, so SpringBoard's -sendEvent: notes here each press that begins on the layer, with its buttons.
static __weak UITouch *gNativePressTouch;
static NSInteger gNativePressButtons;
static BOOL gNativePressTaken;
__attribute__((noinline)) static void DMNativeNotePress(UIEvent *e) {   // (a symbol of its own, as DMNativeTouchBegan: a crash here is Finder's)
    for (UITouch *t in e.allTouches) {
        if (gNativePinnedLayer && t.window == gNativePinnedLayer && t.phase == UITouchPhaseBegan) goto note_it;
        if (t.phase != UITouchPhaseBegan || !gNativeLayer || t.window != gNativeLayer) continue;   // (not the system gestures' copy of it)
    note_it:;
        NSInteger b = 0;
        if (@available(iOS 13.4, *)) b = (NSInteger)e.buttonMask;
        gNativePressTouch = t; gNativePressButtons = b; gNativePressTaken = NO;
        return;
    }
}
// YES, once, when the press now down in that view (or a view in it) began with the secondary button: its menu is the caller's to open. A finger
// (no button), a primary click, a press that has ended, or one elsewhere: NO.
static BOOL DMNativeTakeSecondaryPress(UIView *in) {
    UITouch *t = gNativePressTouch;
    if (!t || !in || gNativePressTaken || !(gNativePressButtons & UIEventButtonMaskSecondary)) return NO;
    if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) return NO;
    UIView *hit = t.view;   // (the view it came down on; a pointer's press can come with none: then by its place)
    BOOL inside = hit ? [hit isDescendantOfView:in] : (t.window && t.window == in.window && [in pointInside:[t locationInView:in] withEvent:nil]);
    if (!inside) return NO;
    gNativePressTaken = YES;
    return YES;
}
static BOOL DMDesktopShownAtScreen(CGPoint sp);   // (Desktop.h: the desktop shows at that screen point -- Finder's, on the Home Screen's first page)
static BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen);   // (Desktop.h: the desktop types -- a name, a sticky note -- and the point is its typing's)
static CGFloat DMDesktopWindowLevel(void);          // (Desktop.h: the level of the Home Screen's window the desktop is in)
__attribute__((noinline)) static void DMNativeTouchBegan(UITouch *t) {   // (kept a symbol of its own: the crash guard names it -- tools/test-crashstep.sh)
    if (!gNativeLayer || (gNativeLayer.hidden && (!gNativePinnedLayer || gNativePinnedLayer.hidden)) || !gNativeWindows.count) return;
    DM_FEATURE_MARK("native-touch-activation");
    // (only a finger (direct) or a pointer click (indirect pointer) decides which window is active, as on a Mac: a trackpad's scroll / movement
    //  arrives as an INDIRECT touch (type 1) -- one of those, 288 ms after a Dock tap and away from the Dock, sent Finder back, M1 30 Sep 13:49)
    if (t.type == UITouchTypeIndirect) return;

    if (gNativeLayer.rootViewController.presentedViewController) {   // (something presented over Finder: it keeps Finder active)
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch: %@ presented over the native windows, nothing changes", NSStringFromClass([gNativeLayer.rootViewController.presentedViewController class])]);
#endif
        return;
    }
    // (every point here is the SCREEN's: a touch's window point is in THAT window's space -- on iPadOS 15 in landscape the system gesture
    //  window is still portrait, and a tap on Finder's sidebar came as {640, 1091}: it missed Finder and went through to the window behind, M1 30 Sep)
    CGPoint wp = [t locationInView:nil];
    CGPoint p = t.window ? [t.window convertPoint:wp toCoordinateSpace:t.window.screen.coordinateSpace] : wp;
    // (1.8.8.1: the desktop types -- a name, a sticky note -- and the touch is its typing's: what its typing window shows there (the field, the note
    //  with its grips, UIKit's edit menu) or our own keyboard. Nothing is made active: a caret tap or a grip's pull over an active Finder window made
    //  that window active, which took the keys and ended the typing -- sticky-notes.md Feasibility 2a, a key of our keyboard over Finder too)
    if (DMDesktopTypingTakes(p, t.window.screen)) return;
    // (1.8.8.3: a key of our own on-screen keyboard -- any field of ours: Finder's, the Dock's Downloads panel's search, Wi-Fi's -- is a key press,
    //  never a click on the native window under the keyboard, active or not. With a Finder window active and the Downloads panel's search typed in,
    //  the hit test below found the Finder window under the key and made it active again, which took the keys from the panel's field and closed the
    //  keyboard at its first key (iPadOS 16.7.7). Before, only a key over no native window counted (the check that was further down).)
    if (DMPointOnOwnKeyboard(p)) {
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: on our own keyboard (%@), no window made active", NSStringFromCGPoint(p), NSStringFromCGRect(gOwnKeyboardFrame)]);
#endif
        return;
    }
    // (1.8.8.2: a menu or dialog of ours open on this screen takes the touch -- a row picked, or the menu closed --, also where it lies over a Finder
    //  window: that window was made active first, by the hit test below, before the "a menu or dialog is open" check further down (a tap on Window >
    //  Left Half over a second Finder window brought that window forward). Finder's own menus and sheets in the native layer are its windows'.)
    UIWindow *overlayHost = gOverlay.window;
    if (overlayHost && overlayHost != gNativeLayer && (overlayHost.screen ?: [UIScreen mainScreen]) == (t.window.screen ?: [UIScreen mainScreen])) {
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: a menu or dialog is open over the native windows (%@ in %@), nothing changes", NSStringFromCGPoint(p), NSStringFromClass([gOverlay class]), NSStringFromClass([overlayHost class])]);
#endif
        return;
    }
    CGPoint lp = [gNativeLayer convertPoint:p fromCoordinateSpace:gNativeLayer.screen.coordinateSpace];
    UIView *hit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), lp, nil);
    BOOL hitPinned = NO;
    if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        CGPoint pp = [gNativePinnedLayer convertPoint:p fromCoordinateSpace:gNativePinnedLayer.screen.coordinateSpace];
        UIView *ph = DMNativeLayerHitTest(gNativePinnedLayer, @selector(hitTest:withEvent:), pp, nil);
        if (ph) { hit = ph; hitPinned = YES; }
    }
#if DEBUG
    if (hit && !gNativeActive && DMTestFlag("/tmp/macstatusbar-debug")) { UIWindow *cov = DMNativeWindowTaking(p, gNativeLayer.windowLevel);
        DMLog([NSString stringWithFormat:@"[native] touch at %@ on an inactive native window (touch window %@, layer level %.1f): %@", NSStringFromCGPoint(p), NSStringFromClass([t.window class]), gNativeLayer.windowLevel,
               cov ? [NSString stringWithFormat:@"covered by %@ (%.1f) -> %@", NSStringFromClass([cov class]), cov.windowLevel, NSStringFromClass([[cov hitTest:[cov convertPoint:p fromCoordinateSpace:cov.screen.coordinateSpace] withEvent:nil] class])] : @"not covered"]); }
#endif
#if DEBUG
    if (gNativeActive && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch began at %@ (window %@ point %@): hit %@", NSStringFromCGPoint(p), NSStringFromClass([t.window class]), NSStringFromCGPoint(wp), hit ? NSStringFromClass([hit class]) : @"none"]);
#endif
    if (hit && !hitPinned && !gNativeActive && DMNativeWindowTaking(p, gNativeLayer.windowLevel)) hit = nil;   // (behind the apps: an app window above covers it there)
    // (the system gestures' copy of a touch on an inactive native window comes first: raising the layer now put it above the window the touch was
    //  already routed to, and UIKit then never offered the touch to it -- the first touch only activated Finder, iPad 2 30 Sep. The touch itself
    //  follows, let through to the layer by the switcher window (SBMainSwitcherWindow's hit test), and activates the window then.)
    if (hit && !gNativeActive && [NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"]) return;
    if (hit) {
        for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) {
            DMNativeWindow *was = gNativeActive;   // (a press that brings a window forward: which one was in front -- a drag it starts sends it back, DMNativeUndoRaise)
            if (was && was != v && !was.hidden) { gNativeRaisedFrom = was; gNativeRaisedTo = (DMNativeWindow *)v; gNativeRaisedAt = CACurrentMediaTime(); }
            else if (CACurrentMediaTime() - gNativeRaisedAt > 0.3) gNativeRaisedTo = nil;   // (the same touch comes twice -- the system gestures' copy first: that keeps it)
            DMNativeSetActive((DMNativeWindow *)v);
            return;
        }
        return;
    }
    if (!gNativeActive) return;
    // (the menu bar: judged on the SCREEN's coordinates -- the touch's window point is in that window's own space, which on iPadOS 15 in landscape
    //  is still portrait: the top of the screen came as {833, 66}, and a tap on the menu bar's "Finder" title sent Finder back, M1 30 Sep 14:04)
    if (p.y < MSBDMenuBarTouchBand(DMMenuBarHeight())) return;   // (the bar and 2 pt under it: 26 on a 24 pt bar, 22 on a Home-button iPad's 20 pt one)
    if (gOverlay) {     // (a menu or dialog is open: that touch is its -- choosing a row, or closing it -- not a click on another window)
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: a menu or dialog is open (%@ in %@), nothing changes", NSStringFromCGPoint(p), NSStringFromClass([gOverlay class]), NSStringFromClass([gOverlay.window class])]);
#endif
        return;
    }
    if (CACurrentMediaTime() - gNativeActivatedAt < 0.5) {   // (the rest of the tap that made it active -- a Dock icon tap is recognised as its touch ends)
        DMLog([NSString stringWithFormat:@"[native] a touch %.0f ms after activation at %@ (type %ld): not a new click, Finder stays active", (CACurrentMediaTime() - gNativeActivatedAt) * 1000.0, NSStringFromCGPoint(p), (long)t.type]);
        return;
    }
    UIWindow *taker = DMNativeWindowTaking(p, gNativeLayer.windowLevel);   // (our menus, the Dock, alerts: Finder stays active)
    // (the desktop's own chrome keeps Finder active at ANY level: with Aerial the active layer sits at 1034, above the Dock's window (25), so the
    //  Dock was never "above" it -- a tap on the Dock's Finder icon made Finder active and the same touch sent it back, M1 30 Sep 13:27)
    if (!taker) for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w == gNativePinnedLayer || w.alpha < 0.01) continue;
        NSString *c = NSStringFromClass([w class]);
        if (![c isEqualToString:@"SBFloatingDockWindow"] && ![c hasPrefix:@"MSB"]) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:w.screen.coordinateSpace] withEvent:nil];
        if (h && h != w && h != w.rootViewController.view) { taker = w; break; }
    }
    if (taker) { DMLog([NSString stringWithFormat:@"[native] a touch outside Finder went to %@: Finder stays active", NSStringFromClass([taker class])]); return; }
    // The desktop is Finder's, as on a Mac (1.7.8; the 1.7.7 regression's bug 4): a touch on it -- an icon or its empty space, where no app window
    // lies over it -- keeps the native windows active and in front of the app windows. It sent them behind them, so a desktop icon dragged to a
    // Finder window that had been in front of an app window found it gone (17.5, every engine). The desktop takes the keyboard instead, while it
    // has the keys (an icon clicked, a selection, a name edited: SpringBoard's -pressesBegan:, -[DMNativeKeyView keyCommands]); a touch on a native
    // window gives them back to it (DMNativeSetActive). Typing in a native window's field ends, as a click elsewhere ends it.
    if (DMDesktopShownAtScreen(p) && !DMNativeWindowTaking(p, DMDesktopWindowLevel())) {
        DM_FEATURE_MARK("native-desktop-keeps-active");
        if (gNativePinnedLayer && [gNativePinnedLayer isKeyWindow]) { [gNativePinnedLayer endEditing:YES]; [gNativeLayer makeKeyWindow]; }
        if ([gNativeLayer isKeyWindow]) { [gNativeLayer endEditing:YES]; if (!gNativeLayer.rootViewController.presentedViewController && !gNativeKeys.isFirstResponder) [gNativeKeys becomeFirstResponder]; }
        DMLog([NSString stringWithFormat:@"[native] a touch on the desktop at %@ (Finder's): the native windows stay active and in front", NSStringFromCGPoint(p)]);
        return;
    }
    DMLog([NSString stringWithFormat:@"[native] a touch outside at %@ (type %ld, window %@, view %@): native windows inactive", NSStringFromCGPoint(p), (long)t.type, NSStringFromClass([t.window class]), NSStringFromClass([t.view class])]);
    DMNativeSetActive(nil);
}

// ---- the window ---------------------------------------------------------------------------------------------------------------------------
@implementation DMNativeWindow {
    UIVisualEffectView *_chrome;
    UIView *_titleBar, *_content, *_lights;
    NSArray<UIView *> *_dots;
    UILabel *_titleLabel;
    UIView *_gripL, *_gripR;
    CGRect _panStart;
    MSBDSmoothDrag _moveDrag, _resizeDrag;
    __weak UITouch *_moveDownTouch, *_resizeDownTouch;
}
- (UIView *)titleBar { return _titleBar; }
- (UIView *)contentView { return _content; }
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    CGFloat sc = MSBDScreenScaleForWindow(gNativeLayer);
    self = [super initWithFrame:MSBDPixelSnapRect(frame, sc)];
    if (!self) return nil;
    _title = [title copy];
    _appName = @"Finder";
    _minSize = CGSizeMake(420.0, 260.0);
    _titleBarHeight = kNWTitleH; _showsTitle = YES;
    _restoreFrame = CGRectNull;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.35;
    self.layer.shadowRadius = 18.0;
    self.layer.shadowOffset = CGSizeMake(0, 10);
    _chrome = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    _chrome.layer.cornerRadius = kNWCorner; _chrome.layer.cornerCurve = kCACornerCurveContinuous;
    _chrome.clipsToBounds = YES;
    _chrome.layer.borderWidth = MSBDPixelHairline(sc);
    _chrome.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    [self addSubview:_chrome];
    _content = [UIView new];
    _content.backgroundColor = [UIColor systemBackgroundColor];
    _content.clipsToBounds = YES;
    [_chrome.contentView addSubview:_content];
    _titleBar = [UIView new];
    [_chrome.contentView addSubview:_titleBar];
    _titleLabel = [UILabel new];
    _titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor labelColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.text = title;
    _titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;   // (the window's name: a heading for assistive features, 1.3.7 audit M-3)
    [_titleBar addSubview:_titleLabel];
    // traffic lights: our shared dots (hover / press symbols through the shared light group)
    _lights = [UIView new];
    NSMutableArray *buttons = [NSMutableArray array], *dots = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.tag = i;
        UIView *dot = DMMakeLightDot(i, NO, NULL);
        dot.userInteractionEnabled = NO;
        [b addSubview:dot];
        [b addTarget:self action:@selector(dm_light:) forControlEvents:UIControlEventTouchUpInside];
        [_lights addSubview:b];
        [buttons addObject:b]; [dots addObject:dot];
    }
    _dots = dots;
    __weak DMNativeWindow *weakSelf = self;
    ((UIButton *)buttons[2]).accessibilityLabel = @"Zoom";   // (green zooms our windows; red and yellow are named by the light group)
    DMLightGroupAttach(_lights, buttons, dots, ^NSString *{ return DMNativeLightsTokenFor(weakSelf); });
    [_titleBar addSubview:_lights];
    UIPanGestureRecognizer *move = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_move:)];
    move.maximumNumberOfTouches = 1;
    move.delegate = self;
    [_titleBar addGestureRecognizer:move];
    DMTitleTapAttach(_titleBar, kDMTitleNative);   // (a double tap: Settings > Windows & Multitasking > Double-Tap a Title Bar to -- Zoom unless changed, as before: TitleBarTap.h)
    for (int side = 0; side < 2; side++) {   // resize grips: both bottom corners, as in our other windows
        UIView *g = DMMakeResizeGrip();
        g.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);
        UIView *hot = [UIView new];
        hot.tag = side;
        [hot addSubview:g];
        g.center = CGPointMake(kNWGrip / 2.0, kNWGrip / 2.0);
        UIPanGestureRecognizer *rs = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_resize:)];
        rs.maximumNumberOfTouches = 1;
        rs.delegate = self;
        [hot addGestureRecognizer:rs];
        [self addSubview:hot];
        if (side == 0) _gripL = hot; else _gripR = hot;
    }
    return self;
}
- (void)setTitle:(NSString *)title { _title = [title copy]; _titleLabel.text = title; }
- (BOOL)dm_isChrome:(UIView *)v { return v && ([v isDescendantOfView:_titleBar] || [v isDescendantOfView:_gripL] || [v isDescendantOfView:_gripR]); }
- (BOOL)dm_takesPoint:(CGPoint)q { return CGRectContainsPoint(self.bounds, q) || (!_gripL.hidden && CGRectContainsPoint(_gripL.frame, q)) || (!_gripR.hidden && CGRectContainsPoint(_gripR.frame, q)); }
- (BOOL)pointInside:(CGPoint)q withEvent:(UIEvent *)e { return [self dm_takesPoint:q]; }   // (so the grips' parts outside the window get their touches)
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    _chrome.frame = b;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:kNWCorner].CGPath;
    CGFloat th = self.titleBarHeight;
    _titleBar.frame = CGRectMake(0, 0, b.size.width, th);
    _content.frame = self.fullSizeContent ? b : CGRectMake(0, th, b.size.width, b.size.height - th);
    [_chrome.contentView bringSubviewToFront:_titleBar];
    _lights.frame = CGRectMake(8.0, 0, kLightCell * 3.0, th);
    // (each light's own dot, kept from -init, centred in its button's cell -- never found as the button's first subview: with an assistive feature
    //  running, UIKit puts a view of its own first in the red and yellow buttons when the light group reads their labels, so their dots stayed at
    //  the top left of their cells as made, 4 pt left of and 20 pt above where they belong; green, its label set first, was right -- GitHub #11,
    //  Finder's Trash on 16.3.1, seen on the M1 with Full Keyboard Access on)
    for (UIView *dot in _dots) {
        UIView *btn = dot.superview;
        btn.frame = CGRectMake(btn.tag * kLightCell, 0, kLightCell, th);
        dot.center = CGPointMake(kLightCell / 2.0, th / 2.0);
    }
    [_titleBar bringSubviewToFront:_lights];
    _titleLabel.hidden = !self.showsTitle;
    BOOL active = (self == gNativeActive);
    [(DMLightGroup *)objc_getAssociatedObject(_lights, kLightGroupKey) apply];   // (colored only while this window is the active one, see DMNativeLightsToken)
    _titleLabel.frame = CGRectMake(kLightCell * 3.0 + 16.0, 0, b.size.width - 2.0 * (kLightCell * 3.0 + 16.0), th);
    _titleLabel.alpha = active ? 1.0 : 0.55;
    DMPinSyncBarButton(_titleBar, [NSString stringWithFormat:@"native:%p", self], NO, active);
    _gripL.frame = CGRectMake(-kNWGrip / 2.0 + 6.0, b.size.height - kNWGrip / 2.0 - 6.0, kNWGrip, kNWGrip);
    _gripR.frame = CGRectMake(b.size.width - kNWGrip / 2.0 - 6.0, b.size.height - kNWGrip / 2.0 - 6.0, kNWGrip, kNWGrip);
    for (UIView *g in @[_gripL, _gripR]) { UIView *grip = g.subviews.firstObject; grip.backgroundColor = DMResizeGripColor(self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark); }
}
- (void)dm_light:(UIButton *)b {
    if (DMGARefuses(@"window traffic light")) return;   // (Guided Access: also when an assistive feature presses it -- the windows are away then anyway)
    if (b.tag == 0) [self close];
    else if (b.tag == 1) [self minimize];
    else [self zoom];
}
// The desktop a native window may use: under the menu bar, above the Dock (the same area the Window menu's layouts use).
static CGRect DMNativeDesktop(void) {
    CGRect u = DMUsableArea();
    CGRect d = CGRectIsEmpty(u) ? CGRectInset([UIScreen mainScreen].bounds, 0, 30) : u;
    return MSBDPixelSnapRect(d, MSBDScreenScaleForWindow(gNativeLayer));
}
static CGRect DMNativeClamp(CGRect f, CGSize minSize) {
    CGRect d = DMNativeDesktop();
    f.size.width = MIN(MAX(f.size.width, minSize.width), d.size.width);
    f.size.height = MIN(MAX(f.size.height, minSize.height), d.size.height);
    f.origin.y = MAX(CGRectGetMinY(d), MIN(f.origin.y, CGRectGetMaxY(d) - 40.0));   // (the title bar always reachable)
    f.origin.x = MAX(CGRectGetMinX(d) - f.size.width + 80.0, MIN(f.origin.x, CGRectGetMaxX(d) - 80.0));
    return f;
}
static BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);   // (RecentStrip.h: the Recent Windows Strip steps aside for a drag over it)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    UIView *sup = self.superview;
    if (!sup || !t) return YES;
    if (g.view == _titleBar) {
        for (UIView *v = t.view; v && v != _titleBar; v = v.superview) if ([v isKindOfClass:[UIControl class]]) return NO;
        UITouch *had = _moveDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_moveDrag); _moveDownTouch = t; }
        CGPoint p = [t locationInView:sup];
        MSBDSmoothDragNoteDown(&_moveDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    } else if (g.view == _gripL || g.view == _gripR) {
        UITouch *had = _resizeDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_resizeDrag); _resizeDownTouch = t; }
        CGPoint p = [t locationInView:sup];
        MSBDSmoothDragNoteDown(&_resizeDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    }
    return YES;
}
- (void)dm_move:(UIPanGestureRecognizer *)g {
    UIView *sup = self.superview;
    if (!sup) return;
    UITouch *dt = _moveDownTouch;
    BOOL dtLive = dt && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    CGPoint p = [g locationInView:sup], raw = [g translationInView:sup];
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan) {
        _panStart = self.frame;
        DMNativeSetActive(self);
        MSBDSmoothDragBegin(&_moveDrag, dtLive ? (uintptr_t)(__bridge void *)dt : 0, dtLive ? dt.timestamp : CACurrentMediaTime(), p.x, p.y, (int)g.numberOfTouches);
    }
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_moveDrag, g.numberOfTouches == 1, p.x, p.y, raw.x, raw.y, end, &dx, &dy);
    CGPoint d = CGPointMake(dx, dy);
    CGRect f = _panStart; f.origin.x += d.x; f.origin.y += d.y;
    CGRect clamped = DMNativeClamp(f, self.minSize);
    if (end) clamped = MSBDPixelSnapRect(clamped, MSBDScreenScaleForView(self));
    self.frame = clamped;
    // (the Recent Windows Strip, 1.8.8.4: over its cards it steps aside at once; let go at its edge, the window goes in and comes back where it was)
    if (DMRStripWindowDrag(self, g, g.state)) return;
    if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; DMTitleRecordMovedView(self); [self dm_keepOutOfSideDock:MSBDSnapMove]; }   // (moved by hand: no way back of the title bar's from before it, P4-1)
}
// (Settings > Dock > Position: let go under a Dock at a screen side it comes out of it, as an engine's window does: DMDockSideKept. On the bottom nothing changes.)
- (void)dm_keepOutOfSideDock:(unsigned)how {
    CGRect kept = MSBDPixelSnapRect(DMDockSideKept(self.frame, how), MSBDScreenScaleForView(self));
    if (CGRectEqualToRect(kept, self.frame)) return;
    MSBAnimate(0.25, 0, 1.0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = kept; }, nil);
}
// A resize by a bottom corner (tag 0 left: the right edge stays; 1 right): never below the minimum size, never wider than the desktop, never past
// its bottom (a window dragged low got 40 pt tall -- its content laid out with negative heights; the left grip made it 4760 pt wide).
// inside (a sticky note, DesktopNotes.h): the moving side also stops at the desktop's side it goes to, before the left grip sets origin.x, so the
// other side never moves (1.8.8.2 B72: a note's left grip pulled past its free area's left side grew the note to the right once it was moved back
// inside the area; its right grip the same way to the left). A window passes NO: its moving side may pass a side while it is dragged, as an engine's
// window's may, and comes out from under a side Dock at let go (-dm_keepOutOfSideDock:, the engines' DMDockSideKept); its other side never moves.
static CGRect DMNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) {
    CGRect f = start;
    CGFloat right = CGRectGetMaxX(start);
    if (tag == 0) f.size.width -= d.x; else f.size.width += d.x;
    CGFloat most = desk.size.width;
    if (inside) most = MIN(most, tag == 0 ? right - CGRectGetMinX(desk) : CGRectGetMaxX(desk) - CGRectGetMinX(start));
    f.size.width = MAX(minSize.width, MIN(f.size.width, most));
    if (tag == 0) f.origin.x = right - f.size.width;
    f.size.height = MAX(minSize.height, MIN(start.size.height + d.y, CGRectGetMaxY(desk) - f.origin.y));
    if (CGRectGetMaxY(f) > CGRectGetMaxY(desk)) f.origin.y = MAX(CGRectGetMinY(desk), CGRectGetMaxY(desk) - f.size.height);   // (too low for the minimum: it moves up)
    return f;
}
- (void)dm_resize:(UIPanGestureRecognizer *)g {
    UIView *sup = self.superview;
    if (!sup) return;
    UITouch *dt = _resizeDownTouch;
    BOOL dtLive = dt && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    CGPoint p = [g locationInView:sup], raw = [g translationInView:sup];
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan) {
        _panStart = self.frame;
        DMNativeSetActive(self);
        MSBDSmoothDragBegin(&_resizeDrag, dtLive ? (uintptr_t)(__bridge void *)dt : 0, dtLive ? dt.timestamp : CACurrentMediaTime(), p.x, p.y, (int)g.numberOfTouches);
    }
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_resizeDrag, g.numberOfTouches == 1, p.x, p.y, raw.x, raw.y, end, &dx, &dy);
    CGPoint d = CGPointMake(dx, dy);
    CGRect rf = DMNativeResized(_panStart, d, (int)g.view.tag, self.minSize, DMNativeDesktop(), NO);
    if (end) rf = MSBDPixelSnapRect(rf, MSBDScreenScaleForView(self));
    self.frame = rf;
    if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; DMTitleRecordMovedView(self); [self dm_keepOutOfSideDock:(g.view.tag == 0 ? MSBDSnapLeft : MSBDSnapRight) | MSBDSnapBottom]; }   // (as a move)
}
static CGRect DMRStripNativeFlight(DMNativeWindow *w, BOOL into);   // (RecentStrip.h: the Recent Windows Strip's card a window flies into or comes out of)
static void DMRStripNativeLanded(DMNativeWindow *w);
- (void)show {
    UIView *host = DMNativeHost();
    if (!host) return;
    DMNativeHooksInit();   // (its touches and keys, before it takes the keyboard -- whichever native window comes first, Finder on or off: audit M12)
    if (!gNativeWindows) gNativeWindows = [NSMutableArray array];
    if (![gNativeWindows containsObject:self]) [gNativeWindows addObject:self];
    if (self.superview != host) [host addSubview:self];
    self.hidden = NO;
    if (gNativeLayer.hidden) { gNativeLayer.hidden = NO; [gNativeLayer layoutIfNeeded]; }
    DMNativeUpdateRotation();   // (now that the layer is on screen: its real turn)
    self.frame = DMNativeClamp(self.frame, self.minSize);
    DMNativeSetActive(self);
    // (back from the Dock: grows out of Finder's icon -- or out of its app's card in the Recent Windows Strip when that card is on the screen, 1.8.8.4)
    CGRect strip = self.dm_wasMinimized ? DMRStripNativeFlight(self, NO) : CGRectNull;
    CGRect target = (self.dm_wasMinimized && !MSBReduceMotion()) ? (CGRectIsNull(strip) || !gNativeRotator ? DMNativeDockTarget() : [gNativeRotator convertRect:strip fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace]) : CGRectNull;
    self.dm_wasMinimized = NO;
    if (!CGRectIsNull(target)) {
        self.transform = [self dm_transformToRect:target]; self.alpha = 0.2;
        [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ self.alpha = 1; self.transform = CGAffineTransformIdentity; } completion:nil];
    } else {
        self.alpha = 0; self.transform = CGAffineTransformMakeScale(0.96, 0.96);
        MSBAnimate(0.18, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.alpha = 1; self.transform = CGAffineTransformIdentity; }, nil);
    }
}
- (void)activate { DMNativeSetActive(self); }
- (void)close {
    for (UIView *v in [self.subviews copy]) if ([v isKindOfClass:NSClassFromString(@"DMNativeSheet")]) [(id)v performSelector:@selector(dm_cancel)];   // (a sheet's handlers let go of the window: it was kept alive)
    if (self.onClose) self.onClose(self);
    [gNativeWindows removeObjectIdenticalTo:self];
    // (gNativeActive is NOT cleared here: DMNativeSetActive below must see the change, or it returned early and never gave the keyboard back --
    //  apps could not be typed in after a Finder window was closed, iPad 2 30 Sep 12:41)
    MSBAnimate(0.15, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.alpha = 0; self.transform = CGAffineTransformMakeScale(0.96, 0.96); }, ^(BOOL f) { [self removeFromSuperview]; });
    DMNativeWindow *next = gNativeWindows.lastObject;
    DMNativeSetActive(next && !next.hidden ? next : nil);
    DMNativeApplyLevel();
}
// Where the Dock's Finder icon is, in the native layer's container (dock/FinderIcon.m's view, found by its class): minimize shrinks into it and
// the window grows back out of it, like a Mac's Dock. CGRectNull when the Dock has no Finder icon.
static CGRect DMNativeDockTarget(void) {
    Class c = NSClassFromString(@"DMFinderIconView");
    if (!c || !gNativeRotator) return CGRectNull;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if ([v isKindOfClass:c] && !v.hidden && v.window) {
                CGRect scr = [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace];
                return [gNativeRotator convertRect:scr fromCoordinateSpace:v.window.screen.coordinateSpace];
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return CGRectNull;
}
- (CGAffineTransform)dm_transformToRect:(CGRect)r {
    CGRect f = self.frame;
    CGFloat k = MAX(0.02, MIN(r.size.width / MAX(f.size.width, 1.0), r.size.height / MAX(f.size.height, 1.0)));
    CGAffineTransform t = CGAffineTransformMakeTranslation(CGRectGetMidX(r) - CGRectGetMidX(f), CGRectGetMidY(r) - CGRectGetMidY(f));
    return CGAffineTransformScale(t, k, k);
}
- (void)minimize {   // (put away into the Dock's Finder icon; the icon / the Window menu / File > New Finder Window bring it back)
    // (into its app's card in the Recent Windows Strip while that is on, 1.8.8.4: RecentStrip.h; else the Dock's Finder icon as before)
    CGRect strip = DMRStripNativeFlight(self, YES);
    CGRect target = CGRectIsNull(strip) || !gNativeRotator ? DMNativeDockTarget() : [gNativeRotator convertRect:strip fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    if (!CGRectIsNull(target) && !MSBReduceMotion()) {
        self.userInteractionEnabled = NO;
        CGAffineTransform t = [self dm_transformToRect:target];
        [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ self.transform = t; self.alpha = 0.2; } completion:^(BOOL f) {
            self.transform = CGAffineTransformIdentity; self.alpha = 1; self.userInteractionEnabled = YES;
            [self dm_minimizeNow];
            DMRStripNativeLanded(self);
        }];
        DMNativeWindow *next = nil; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden && w != self) next = w;
        DMNativeSetActive(next);
        return;
    }
    [self dm_minimizeNow];
    DMRStripNativeLanded(self);
}
- (void)dm_minimizeNow {
    self.dm_wasMinimized = YES;
    self.hidden = YES;
    DMNativeWindow *next = nil; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) next = w;
    DMNativeSetActive(next);
    DMNativeApplyLevel();
}
// (a placement of ours like the Window menu's: the title bar's frame from before follows it -- zoomed from elsewhere, that frame is the way back;
//  back from the zoom, none -- WindowKeys.h DMTitleRecordNativeTo, review 1.8.3 L1)
- (void)zoom {
    self.layoutName = nil;
    if (!CGRectIsNull(self.restoreFrame)) {
        CGRect r = DMNativeClamp(self.restoreFrame, self.minSize);
        self.restoreFrame = CGRectNull;
        DMTitleRecordNativeTo(self, r);
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = r; }, nil);
        return;
    }
    self.restoreFrame = self.frame;
    CGRect d = CGRectInset(DMNativeDesktop(), 4.0, 4.0);
    DMTitleRecordNativeTo(self, d);
    MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = d; }, nil);
}
@end
// Esc with a native window in front and nothing of its own to cancel: the keys are SpringBoard's then, so the app windows can't see it -- they are
// asked to put their typing away instead (MacAppBridge's resign notification: the app that was in front when the native window came forward, and
// with Aerial every window), the same Esc-ends-typing the app does itself when it has the keys.
static void DMNativeEscToApps(void) {
    NSMutableSet *bundles = [NSMutableSet set];
    if (gNativeFrontAtActivation.length) [bundles addObject:gNativeFrontAtActivation];
    NSString *front = [DMActiveApp() bundleIdentifier]; if (front.length) [bundles addObject:front];
    for (NSString *b in bundles) {
        uint32_t hash = 2166136261u;
        for (const char *c = b.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
        char name[64]; snprintf(name, sizeof name, "com.besiktasliseba.appbridge.resign.%08x", hash);
        notify_post(name);
    }
    DMResignWindowedKeyboards(nil);
    DMLog([NSString stringWithFormat:@"[native] Esc: the app windows are asked to put their typing away (%@)", [bundles.allObjects componentsJoinedByString:@", "]]);
}
// A hardware key reached SpringBoard (-[SpringBoard pressesBegan:withEvent:]): the active native window has it first -- its own keys
// (-dm_handleKey:: Finder, TextEdit, Quick Look), else the keys every window has (DMNativeWindowKeys: Activity Monitor; 1.7.3 item 13 -- Command-W
// closed nothing there, it has no keys of its own).
static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key);
__attribute__((noinline)) static BOOL DMNativeHandlePress(UIPress *p) {   // (kept a symbol of its own: inlined into the transparent pressesBegan: hook, a crash here would have no owner)
    DM_FEATURE_MARK("native-keys");
    id w = DMNativeActiveApp();
    if (!w || !p.key) return NO;
    BOOL own = [w respondsToSelector:@selector(dm_handleKey:)];
    BOOL done = own ? ((BOOL (*)(id, SEL, id))objc_msgSend)(w, @selector(dm_handleKey:), p.key) : DMNativeWindowKeys(w, p.key);
    if (done) DMLog([NSString stringWithFormat:@"[native] key 0x%02lx (modifiers 0x%lx) handled by %@%@", (long)p.key.keyCode, (long)p.key.modifierFlags, [w title], own ? @"" : @" (the window keys)"]);
    return done;
}

// ---- sheets -------------------------------------------------------------------------------------------------------------------------------
@interface DMNativeSheet : UIView <UITextFieldDelegate>
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, copy) void (^then)(NSString *text);
@property (nonatomic, copy) void (^cancelled)(void);   // (Cancel, Esc, or the window closed with the sheet up)
@property (nonatomic, weak) UIResponder *restoreFocus;   // (what was being typed in when the sheet came: it gets the typing back, like a Mac)
@property (nonatomic) BOOL axSingle;                       // (only one button, the action: the escape gesture answers with it)
@end
@implementation DMNativeSheet
// Assistive features (1.3.7, audit M-3): while the sheet is up they stay in it (accessibilityViewIsModal, set when it is made), and their escape
// gesture is Cancel -- or the action, when that is the sheet's only button -- as Esc is.
- (BOOL)accessibilityPerformEscape { [self dm_done:self.axSingle]; return YES; }
- (void)dm_done:(BOOL)ok {
    void (^h)(NSString *) = ok ? self.then : nil; NSString *text = self.field.text;
    void (^c)(void) = ok ? nil : self.cancelled;
    self.then = nil; self.cancelled = nil;
    if (c) c();
    [self.field resignFirstResponder];
    UIResponder *back = self.restoreFocus; self.restoreFocus = nil;
    MSBAnimate(0.15, 0, 0, UIViewAnimationOptionCurveEaseIn, ^{ self.alpha = 0; self.panel.transform = CGAffineTransformMakeTranslation(0, -20); }, ^(BOOL f) { [self removeFromSuperview]; });
    if (h) h(text);
    // (Search typed on after a sheet over it, 30 Sep: the typing goes back -- after the sheet's own action, only into the ACTIVE native window, and
    //  only if the field and everything around it is still shown; logic test L3)
    if ([back isKindOfClass:[UIView class]] && ((UIView *)back).window) {
        BOOL shown = YES; DMNativeWindow *owner = nil;
        for (UIView *v = (UIView *)back; v; v = v.superview) { if (v.hidden || v.alpha < 0.01) shown = NO; if (!owner && [v isKindOfClass:[DMNativeWindow class]]) owner = (DMNativeWindow *)v; }
        BOOL otherSheet = NO; for (UIView *v in owner.subviews) if ([v isKindOfClass:[DMNativeSheet class]] && v != self) otherSheet = YES;   // (a sheet opened by the action keeps its own field)
        if (shown && owner && owner == gNativeActive && !otherSheet && !back.isFirstResponder) {
            UIWindow *bh = ((UIView *)back).window ?: gNativeLayer;
            if (bh && !bh.isKeyWindow) [bh makeKeyWindow];
            [back becomeFirstResponder];
        }
    }
}
- (void)dm_ok { [self dm_done:YES]; }
- (void)dm_cancel { [self dm_done:NO]; }
- (BOOL)textFieldShouldReturn:(UITextField *)tf { [self dm_done:YES]; return NO; }
@end
// The keys every native window has, as on a Mac (for a window with no keys of its own: Activity Monitor): Command-W closes it and Command-M puts it
// in the Dock, as the Window menu shows; with a sheet up, the sheet's: Return its action, Esc Cancel (Esc only while its text field has the typing),
// and nothing else reaches the window behind it -- the system's own Command shortcuts are never swallowed.
static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key) {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    long c = (long)key.keyCode;
    if (!w || gNativeLayer.rootViewController.presentedViewController) return NO;
    DMNativeSheet *sh = nil; for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) sh = (DMNativeSheet *)v;
    if (sh) {
        if (m & (UIKeyModifierCommand | UIKeyModifierControl)) return NO;
        BOOL esc = c == UIKeyboardHIDUsageKeyboardEscape && m == 0;
        if (sh.field.isFirstResponder) { if (esc) { [sh dm_cancel]; return YES; } return NO; }
        if (c == UIKeyboardHIDUsageKeyboardReturnOrEnter && m == 0) { [sh dm_ok]; return YES; }
        if (esc) { [sh dm_cancel]; return YES; }
        return NO;
    }
    if (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardW) { DM_FEATURE_MARK("native-window-keys"); [w close]; return YES; }
    if (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardM) { [w minimize]; return YES; }
    return NO;
}
@implementation DMNativeWindow (Sheet)
- (BOOL)hasSheet { for (UIView *v in self.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) return YES; return NO; }
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {
    [self sheetTitle:title message:message field:field action:action destructive:destructive then:then cancel:nil];
}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))onCancel {
    for (UIView *v in [self.subviews copy]) if ([v isKindOfClass:[DMNativeSheet class]]) { [(DMNativeSheet *)v dm_done:NO]; [v removeFromSuperview]; }   // (a sheet replaced: the old one counts as cancelled)
    DMNativeSheet *sh = [[DMNativeSheet alloc] initWithFrame:CGRectMake(0, self.titleBarHeight, self.bounds.size.width, self.bounds.size.height - self.titleBarHeight)];
    sh.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    sh.backgroundColor = [UIColor colorWithWhite:0 alpha:0.18];
    sh.then = then; sh.cancelled = onCancel;
    {   // (the text field that has the typing now, if any: it gets it back when the sheet goes)
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:self];
        while (q.count && !sh.restoreFocus) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (([v isKindOfClass:[UITextField class]] || [v isKindOfClass:[UITextView class]]) && v.isFirstResponder) { sh.restoreFocus = v; break; }
            if (![v isKindOfClass:[DMNativeSheet class]]) [q addObjectsFromArray:v.subviews];
        }
    }
    CGFloat w = MIN(380.0, self.bounds.size.width - 40.0);
    UIVisualEffectView *panel = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    panel.layer.cornerRadius = 12.0; panel.layer.cornerCurve = kCACornerCurveContinuous; panel.clipsToBounds = YES;
    panel.layer.borderWidth = 0.5; panel.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    UIView *c = panel.contentView;
    CGFloat y = 18.0;
    UILabel *t = [UILabel new]; t.text = title; t.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold]; t.numberOfLines = 0; t.textAlignment = NSTextAlignmentCenter;
    t.accessibilityTraits = UIAccessibilityTraitHeader;
    t.frame = CGRectMake(18, y, w - 36, 0); [t sizeToFit]; t.frame = CGRectMake(18, y, w - 36, t.frame.size.height); [c addSubview:t]; y = CGRectGetMaxY(t.frame) + 8.0;
    if (message.length) {
        UILabel *m = [UILabel new]; m.text = message; m.font = [UIFont systemFontOfSize:12.0]; m.textColor = [UIColor secondaryLabelColor]; m.numberOfLines = 0; m.textAlignment = NSTextAlignmentCenter;
        m.frame = CGRectMake(18, y, w - 36, 0); [m sizeToFit]; m.frame = CGRectMake(18, y, w - 36, m.frame.size.height); [c addSubview:m]; y = CGRectGetMaxY(m.frame) + 10.0;
    }
    if (field) {
        UITextField *f = [UITextField new]; f.text = field; f.borderStyle = UITextBorderStyleRoundedRect; f.font = [UIFont systemFontOfSize:13.0];
        f.clearButtonMode = UITextFieldViewModeWhileEditing; f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone;
        f.returnKeyType = UIReturnKeyDone; f.delegate = sh;
        f.frame = CGRectMake(18, y, w - 36, 28); [c addSubview:f]; y += 40.0;
        sh.field = f;
    }
    CGFloat bw = (w - 18 * 2 - 10) / 2.0;
    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeSystem]; [cancel setTitle:@"Cancel" forState:UIControlStateNormal];
    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem]; [ok setTitle:action forState:UIControlStateNormal];
    for (UIButton *b in @[cancel, ok]) { b.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:b == ok ? UIFontWeightSemibold : UIFontWeightRegular]; b.layer.cornerRadius = 6.0; b.clipsToBounds = YES; [c addSubview:b]; }
    cancel.backgroundColor = [UIColor tertiarySystemFillColor]; [cancel setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    ok.backgroundColor = destructive ? [UIColor systemRedColor] : [UIColor systemBlueColor]; [ok setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    if (!action.length || [action isEqualToString:@"OK"]) { cancel.hidden = YES; sh.axSingle = YES; ok.frame = CGRectMake(w - 18 - bw, y, bw, 28); }
    else { cancel.frame = CGRectMake(18, y, bw, 28); ok.frame = CGRectMake(18 + bw + 10, y, bw, 28); }
    [cancel addTarget:sh action:@selector(dm_cancel) forControlEvents:UIControlEventTouchUpInside];
    [ok addTarget:sh action:@selector(dm_ok) forControlEvents:UIControlEventTouchUpInside];
    y += 28.0 + 16.0;
    panel.frame = CGRectMake((sh.bounds.size.width - w) / 2.0, 0, w, y);
    panel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    sh.panel = panel;
    [sh addSubview:panel];
    sh.accessibilityViewIsModal = YES;
    [self addSubview:sh];
    DMNativeSetActive(self);
    if (!sh.field) DMAXScreenChanged(t);   // (the question is read first; with a text field, the typing focus takes VoiceOver there by itself)
    sh.alpha = 0; panel.transform = CGAffineTransformMakeTranslation(0, -panel.bounds.size.height);
    MSBAnimate(0.22, 0, 0.9, UIViewAnimationOptionCurveEaseOut, ^{ sh.alpha = 1; panel.transform = CGAffineTransformIdentity; }, nil);
    if (sh.field) { UIWindow *shHost = sh.field.window ?: gNativeLayer; if (shHost && !shHost.isKeyWindow) [shHost makeKeyWindow]; [sh.field becomeFirstResponder]; [sh.field selectAll:nil]; }
}
@end
// The layer turned with the iPad: every native window kept inside the new desktop -- at once (in the rotation's own animation), and once more
// when the turn has settled: the usable desktop (above the Dock, which moves after the turn) was still the old one's height at first (a Left
// Half window in portrait was only 745 pt tall, M1 30 Sep).
static void DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame);
static void DMNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk) {   // (one window; also one of another Mac Switcher desktop when the Dock moves, MacSwitcher.h)
    CGRect was = w.frame;
    if (!CGRectIsNull(w.restoreFrame)) { CGRect d = CGRectInset(desk, 4.0, 4.0); DMTitleRecordFollowDesktopView(w, was, d); w.frame = d; return; }   // (zoomed: fills the new desktop)
    if (w.layoutName) {   // (put in a layout from the Window menu -- Right Half...: laid out again for the new desktop, like the engines' tiles)
        CGRect f = DMLayoutFrameInArea(w.layoutName, desk, [UIScreen mainScreen].bounds.size);
        if (!CGRectIsNull(f) && !CGRectIsEmpty(f)) { DMTitleRecordFollowDesktopView(w, was, f); w.frame = f; return; }
    }
    CGRect f = DMNativeClamp(w.frame, w.minSize);   // (anywhere else: kept whole on the new desktop when it fits -- a turn left windows mostly off screen)
    f.origin.x = MAX(CGRectGetMinX(desk), MIN(f.origin.x, CGRectGetMaxX(desk) - f.size.width));
    f.origin.y = MAX(CGRectGetMinY(desk), MIN(f.origin.y, CGRectGetMaxY(desk) - f.size.height));
    DMTitleRecordFollowDesktopView(w, was, f);
    w.frame = f;
}
static void DMNativeLayoutForDesktop(BOOL log) {
    CGRect desk = DMNativeDesktop();
    for (DMNativeWindow *w in gNativeWindows) DMNativeLayoutOneForDesktop(w, desk);
    if (log && gNativeWindows.count) DMLog([NSString stringWithFormat:@"[native] turned: %lu window(s) laid out for the new desktop %@", (unsigned long)gNativeWindows.count, NSStringFromCGRect(desk)]);
}
static void DMNativeRelayoutForTurn(void) {
    static CGSize last;
    CGSize now = gNativeRotator.bounds.size;
    if (CGSizeEqualToSize(now, last)) return;
    last = now;
    DMNativeLayoutForDesktop(YES);
    static int pass = 0; int mine = ++pass;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != pass || !CGSizeEqualToSize(gNativeRotator.bounds.size, now)) return;   // (another turn since)
        DMNativeLayoutForDesktop(YES);
    });
}
