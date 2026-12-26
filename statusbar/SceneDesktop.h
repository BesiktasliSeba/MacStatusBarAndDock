// SceneDesktop.h -- our desktop on an external display, iPadOS 16 to 18: with the Stage Manager engine (1.9.4) and with Zetsu (1.9.5.2). Part of statusbar/MSBDDisplayRegistry.m:
// included by that file only, inside #if MSBD_EXT15, after the display settings, the scene layers and the bars' front.
//
// The desktop's icons, the sticky notes, the drives and our own windows are the files the iPadOS 15 desktop there uses (MSBDDesktopDisplay.h,
// MSBDNativeWindowDisplay.h); this file is the display they stand on (DisplayDesk.h): plain windows of ours in SpringBoard's own window scene on that
// display (SceneLayer), never a change to its stage or to an app's window. The rules are common/SceneDesktopRule.h's (tools/test-scenedesktop.sh).
//  - "desktop": over the wallpaper, under the stage. It answers every touch that nothing over it takes; what the touch does is decided here, from
//    SpringBoard's -sendEvent:, for the icons' own code takes a cursor's clicks and drags, not touches.
//  - "finderwindows": Finder, TextEdit, Activity Monitor ... each in a holder; in front of the apps while one of them is the active window there,
//    behind them otherwise, as the iPad's own layer. Their touches are UIKit's.
//  - "finderdrag": what a drag of ours carries. Takes nothing.
// The hardware keyboard is SpringBoard's (a focus lock, FocusLock.h) from a click on the desktop or in a window of ours until a click elsewhere. What is
// typed into a name, a note, a search or a text there: iPadOS types it on 16 and 17 (SDTypes), on 18 it is put in key by key (SDKeyEvent).
// Off until switched on for that display. Without a display, or with the switch off, there is no window, no hook and no timer of this file: the sites in
// the other files read gMSBDDeskOn, and MSBDSceneDeskSync runs only when a display or a setting changed.
#include "../common/SceneDesktopRule.h"
#include "Ext15Desktop.h"   // (the shared files' own functions, and DisplayDesk.h)
#include "../common/Composing.h"
MSBD_INTERNAL void MSBDNativeStepBack(NSString *why);   // MSBDNativeWindowFinder.m
MSBD_INTERNAL BOOL MSBDMenu_DMOverlayEscape(UIWindow *inWindow);   // MSBDMenuWindow.x

static __weak UIScreen *gSDScreen;                // (the display; nil: none is up)
static __weak UIWindowScene *gSDScene;
static UIWindow *gSDDeskWin, *gSDWinsWin, *gSDDragWin;
static UIView *gSDDeskHolder, *gSDDragHolder;
static NSMutableArray<UIView *> *gSDHolders;      // (one per window of ours there)
static CGRect gSDArea;                            // (the free area last told)
static int gSDActive;                             // (kMSBDSDActive...: what that display's active thing is)
static CFTimeInterval gSDActiveAt, gSDAskedAt;
static NSArray<NSString *> *gSDFrontWas;          // (the app windows in front as ours became the active thing: the engine's fronts)
static id gSDLock;                                // (SpringBoard's keyboard focus)
static BOOL gSDLockByDisplay;                     // (... and with it that display's window is UIKit's key window: 16 and 17)
static MSBDSceneDeskKeysGiven gSDKeysGiven;       // (the keys UIKit types into a field of ours there, down now)
static MSBDSceneDeskKeysGiven gSDKeysOurs;        // (the keys our window or desktop there took, down now: only these ways up are ours)
static MSBDSceneDeskPress gSDPress; static __weak UITouch *gSDPressTouch; static long gSDPressMods;
static BOOL gSDCovered;                           // (the App Switcher is up there: our windows are out of its way)

@interface MSBSceneDeskHolder : UIView
@end
@implementation MSBSceneDeskHolder   // (one window of ours is in it; it takes nothing itself)
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e { UIView *h = [super hitTest:p withEvent:e]; return h == self ? nil : h; }
@end

static BOOL SDSkipped(void) { static int s = -1; if (s < 0) s = MSBDCoreDeskCrashSkipped(MSBD_DISPDESK_PIECE); return s != 0; }
static BOOL SDLocked(void) { return !DMScreenOnAndUnlocked() || DMCoverSheetShown(); }
static BOOL SDOn(UIView *v) { UIScreen *s = gSDScreen; return s && DMExternalScreenOf(v) == s; }
static BOOL SDMenuOpen(void) { return gOverlay != nil && SDOn(gOverlay); }

// ---- the engine on that display ----
// What this file asks of the engine that has the apps' windows there, one table for each engine, and nowhere else: the icons, the notes, the drives, our
// windows, the menus, the keys, the switch and the crash guard do not know which engine runs.
typedef struct {
    const char *name;
    BOOL (*runs)(void);                            // it is the engine now
    CGRect (*area)(UIScreen *s);                   // the free area there: under the bar, above the Dock
    BOOL (*takes)(UIView *hit);                    // a view of the switcher's window there: of an app's window or a control, not of its empty ground
    NSArray<NSString *> *(*fronts)(UIScreen *s);   // the app windows in front now, each kind at a place of its own (@"": none there)
    BOOL (*switcherUp)(UIScreen *s);               // the App Switcher is up there
    void (*used)(UIScreen *s, NSString *why);      // the user works there now: the display in use (NULL: the engine has none)
} SDEngine;
static CGRect SDAreaOf(UIScreen *s) { id identity = s ? DMSMIdentityOfScreen(s) : nil; return identity ? DMSMUsableAreaForIdentity(identity, NULL) : CGRectZero; }
static BOOL SDSwitcherTakes(UIView *hit) {
    for (UIView *v = hit; v && ![v isKindOfClass:[UIWindow class]]; v = v.superview) if ([v isKindOfClass:[UIControl class]] || [NSStringFromClass([v class]) containsString:@"ItemContainer"]) return YES;
    return NO;
}
static BOOL SDSwitcherUp(UIScreen *s) { long long env = 0; id stage = nil; return DMBarFrontSwitcherOn(s, &env, &stage) && env == 2; }
static BOOL SDStageRuns(void) { return DMSMEngine(); }
static NSArray<NSString *> *SDStageFronts(UIScreen *s) { return @[DMSMFrontWindowKey() ?: @""]; }   // (of the display in use)
static void SDStageUsed(UIScreen *s, NSString *why) { id identity = DMSMIdentityOfScreen(s); if (identity && ![DMBarFrontInUseIdentity() isEqual:identity]) DMBarFrontInUseUser(identity, why); }
static const SDEngine kSDStageManager = { "Stage Manager", SDStageRuns, SDAreaOf, SDSwitcherTakes, SDStageFronts, SDSwitcherUp, SDStageUsed };
// Zetsu lays its windows out on the iPad. An app opened on that display stands there in a window of iPadOS's own (seen on 16.6), in SpringBoard's
// own switcher: the same window as with Stage Manager, with the same free area and the same App Switcher. In front are the app that display shows, the
// one the iPad shows full screen and Zetsu's top window: read from the switchers and the windows, not from SpringBoard's front app, which is either screen's.
static BOOL SDZetsuRuns(void) { return DMActiveEngine() == DMEngineZetsu; }
static NSString *SDSwitcherShows(UIScreen *s) { long long env = 0; id shown = nil; return (DMBarFrontSwitcherOn(s, &env, &shown) && env == 3 ? DMSMNewestKeyIn(shown) : nil) ?: @""; }
static NSArray<NSString *> *SDZetsuFronts(UIScreen *s) { return @[SDSwitcherShows(s), SDSwitcherShows([UIScreen mainScreen]), DMTopStageBundle() ?: @""]; }
static const SDEngine kSDZetsu = { "Zetsu", SDZetsuRuns, SDAreaOf, SDSwitcherTakes, SDZetsuFronts, SDSwitcherUp, NULL };   // (no display in use of its own: MSBDSceneDeskBarOurs says it)
static const SDEngine *const kSDEngines[] = { &kSDStageManager, &kSDZetsu };   // (= DisplayRows.h MSBDDispDeskEngine: the switch is offered with these)
static const SDEngine *SDEngineNow(void) {
    for (size_t i = 0; i < sizeof(kSDEngines) / sizeof(kSDEngines[0]); i++) if (kSDEngines[i]->runs()) return kSDEngines[i];
    return NULL;
}
static const SDEngine *gSDEngine;                 // (the one our desktop came up with; NULL: none is up)

// ---- its windows ----
static UIView *SDDeskHit(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return CGRectContainsPoint(self.bounds, p) ? self : nil; }   // (whatever reaches it is the desktop's)
static UIView *SDWinsHit(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    if (gSDCovered) return nil;
    for (UIView *h in self.subviews.reverseObjectEnumerator) {
        if (h.hidden || h.alpha < 0.01 || !h.userInteractionEnabled) continue;
        UIView *hit = [h hitTest:[self convertPoint:p toView:h] withEvent:e];
        if (hit && MSBDDisplayWinAt(hit)) return hit;
    }
    return nil;
}
static UIView *SDNoHit(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return nil; }
static void SDDown(NSString *why);
static UIWindow *SDLayer(NSString *role, CGFloat level, const char *cls, IMP hit) {
    return DMSceneLayer(gSDScreen, role, level, (DMSceneLayerKind){ cls, hit, NULL, "tvdesktop" }, ^(NSArray<UIWindow *> *gone) {
        for (UIWindow *w in gone) if (w == gSDDeskWin || w == gSDWinsWin || w == gSDDragWin) { SDDown(@"its display went away"); break; }
    });
}
static UIView *SDHolderIn(UIWindow *w, BOOL touches) {
    UIView *h = [[MSBSceneDeskHolder alloc] initWithFrame:w.bounds];
    h.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    h.backgroundColor = UIColor.clearColor; h.userInteractionEnabled = touches;
    [w addSubview:h];
    return h;
}
// The window over the wallpaper that the apps' windows are in there (the stage), for our windows' level in front of it.
static double SDStageLevel(void) {
    double top = 5.0;
    UIScreen *s = gSDScreen;
    for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.windowScene.screen == s && [NSStringFromClass([w class]) containsString:@"SwitcherWindow"] && w.windowLevel < 20.0) top = MAX(top, w.windowLevel);
    return top;
}
static void SDLevel(void) {
    if (!gSDWinsWin) return;
    CGFloat want = MSBDSceneDeskWindowLevel(gSDActive == kMSBDSDActiveWindow, SDStageLevel());
    if (fabs(gSDWinsWin.windowLevel - want) > 0.01) gSDWinsWin.windowLevel = want;
    gSDWinsWin.hidden = gSDHolders.count == 0;
}
static CGRect SDFreeArea(void) { UIScreen *s = gSDScreen; return s && gSDEngine ? gSDEngine->area(s) : CGRectZero; }

// ---- what is active there ----
static void SDSetActive(int now, NSString *why) {
    UIScreen *s = gSDScreen;
    if (now != kMSBDSDActiveApps && s && gSDEngine) {
        if (gSDEngine->used) gSDEngine->used(s, why);
        gSDFrontWas = gSDEngine->fronts(s); gSDActiveAt = CACurrentMediaTime();   // (after it: the front may be the display in use's)
    }
    if (now == gSDActive) { SDLevel(); return; }
    gSDActive = now;
    SDLevel();
    DMLog([NSString stringWithFormat:@"[tvdesktop] %@: the display's active thing is %@", why, now == kMSBDSDActiveWindow ? @"a window of ours" : now == kMSBDSDActiveDesktop ? @"its desktop" : @"its app"]);
    MSBExt15LightsRefresh();
    MSBDCoreNativeMenuBarChanged();   // (its bar names Finder, or the app again)
}
// The focus lock names a scene, and which one SpringBoard gets the keys for depends on the iPadOS (FocusLock.h): on 18.5 the iPad's own (with a lock on
// the display's scene the app in front kept the keyboard, and what was typed into a note there went into the app); on 16.6 the one of the display in
// use (a lock on the iPad's scene was passed over: the same). Without it the keys never come by here.
static id SDKeyLock(NSString *why, NSString **how) {
    UIWindowScene *ipad = DMSceneLayerSceneOf([UIScreen mainScreen]);
#if DEBUG
    if (DMTestFlag("/tmp/msb-tvkeys-old")) return MSBDFocusLock(ipad, why, how);   // (as before 1.9.4 RC 3: the iPad's scene only)
#endif
    return MSBDFocusLockOnDisplay(gSDScene, ipad, why, how);
}
static void SDKeys(BOOL take) {
    if (take && (!gSDScreen || SDLocked())) take = NO;
    if (take == (gSDLock != nil)) return;
    if (take) {
        if (MSBDCoreDesktopHasKeysNow()) MSBDCoreDesktopYieldKeys();   // (one place has the keys: not the iPad's desktop as well)
        gSDLock = SDKeyLock(@"MacStatusBar desktop on a display", NULL);
        gSDLockByDisplay = gSDLock && MSBDFocusLocksByDisplay();   // (gSDKeysGiven stays: a key held while a note is clicked still gets its way up)
    } else {
        id l = gSDLock; gSDLock = nil; MSBDFocusUnlock(l);
        // A key our desktop or window took may still be held: its way up goes by without us now, and the mark stayed. With the keyboard back, the way up
        // of a key that went down in an app meanwhile (Command, of Command-Tab) was taken for ours.
        gSDKeysOurs = (MSBDSceneDeskKeysGiven){ { 0 } };
    }
    DMLog([NSString stringWithFormat:@"[tvdesktop] SpringBoard %@ the keyboard for that display", gSDLock ? @"has" : take ? @"could not take" : @"gave back"]);
}
// Nothing of ours is the active thing there any more.
static void SDStepBack(NSString *why) {
    if (gSDActive == kMSBDSDActiveApps && !gSDLock && !MSBDDisplayDesktopTyping()) return;
    MSBDDisplayDesktopClick(CGPointZero, 0, NO);
    MSBDDisplayWinStepBack(why);
    SDKeys(NO);
    SDSetActive(kMSBDSDActiveApps, why);
}

// ---- what lies at a point there ----
static BOOL SDStageTakes(UIView *hit) { return (gSDEngine ?: &kSDStageManager)->takes(hit); }   // (of the stage's window: an app's window or a control, not its empty ground)
// A window of SpringBoard's or of ours there, over `above` and under `below`, that takes that point -- not its full-screen helpers that answer every
// hit test, and of the stage only an app's window or a control, never its empty ground.
static UIWindow *SDTaking(UIScreen *s, CGPoint p, double above, double below) {
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || w.windowScene.screen != s || w.windowLevel <= above || w.windowLevel >= below || w == gSDDeskWin || w == gSDWinsWin || w == gSDDragWin) continue;
        NSString *c = NSStringFromClass([w class]);
        if ([c isEqualToString:@"_UISystemGestureWindow"] || [c isEqualToString:@"SBRootSceneWindow"] || [c containsString:@"StatusBar"] || [c containsString:@"Recording"] || [c containsString:@"TextEffects"]
            || [c containsString:@"RemoteKeyboard"] || [c containsString:@"InputWindow"]) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:s.coordinateSpace] withEvent:nil];
        if (!h || h == w || h == w.rootViewController.view || [NSStringFromClass([h class]) containsString:@"PassThrough"]) continue;
        if (![c containsString:@"SwitcherWindow"] || SDStageTakes(h)) return w;
    }
    return nil;
}
static int SDPlace(CGPoint p, UIView *__autoreleasing *ours) {
    if (ours) *ours = nil;
    UIScreen *s = gSDScreen;
    MSBDSceneDeskPoint f = { .onDisplay = s != nil };
    if (!s) return MSBDSceneDeskPlace(&f);
    f.menuOpen = SDMenuOpen();
    f.overBar = p.y < CGRectGetMinY(gSDArea);
    if (!f.menuOpen && !f.overBar) {
        double stage = SDStageLevel();
        f.aboveTakes = SDTaking(s, p, stage + 0.5, CGFLOAT_MAX) != nil;
        if (!f.aboveTakes) {
            UIView *hit = gSDWinsWin && !gSDWinsWin.hidden ? SDWinsHit(gSDWinsWin, NULL, [gSDWinsWin convertPoint:p fromCoordinateSpace:s.coordinateSpace], nil) : nil;
            f.oursThere = hit != nil; f.oursActive = gSDActive == kMSBDSDActiveWindow;
            f.appThere = gSDCovered || SDTaking(s, p, MSBD_SCENEDESK_LEVEL_BACK, stage + 0.5) != nil;   // (the App Switcher up there: all of it is SpringBoard's)
            if (ours) *ours = hit;
        }
    }
    return MSBDSceneDeskPlace(&f);
}

// ---- what the shared files ask (DisplayDesk.h) ----
static BOOL SDAsked(void) { return MSBDSceneDeskAskedOnIt(gSDScreen != nil, SDLocked(), gSDAskedAt, CACurrentMediaTime()); }
static CGFloat SDScale(void) { return 1; }   // (a scene of SpringBoard's own: UIKit draws at that display's scale)
static CGRect SDDeskArea(void) { return gSDScreen ? gSDArea : CGRectZero; }
static UIView *SDNewHolder(void) {
    if (!gSDScreen || SDLocked()) return nil;
    if (!gSDWinsWin) gSDWinsWin = SDLayer(@"finderwindows", MSBD_SCENEDESK_LEVEL_BACK, "MSBSceneDeskWindows", (IMP)SDWinsHit);
    if (!gSDWinsWin) return nil;
    DM_FEATURE_MARK("tv-desktop-sm-windows");
    if (!gSDCovered) gSDWinsWin.alpha = 1;
    UIView *h = SDHolderIn(gSDWinsWin, YES);
    if (!gSDHolders) gSDHolders = [NSMutableArray array];
    [gSDHolders addObject:h];
    SDLevel();
    return h;
}
static void SDHolderGone(UIView *h) { if (!h) return; [h removeFromSuperview]; [gSDHolders removeObjectIdenticalTo:h]; SDLevel(); }
static void SDFront(UIView *h) {
    if (!h || h.superview != gSDWinsWin) return;
    [gSDWinsWin bringSubviewToFront:h];
    SDSetActive(kMSBDSDActiveWindow, @"a window of ours in front");
}
static BOOL SDHere(UIView *h) { return h && h.superview != nil && h.superview == gSDWinsWin; }   // (our windows are on every desktop of that display)
static void SDKeysAsked(BOOL take) {
    if (!take && MSBDDisplayDesktopTyping()) MSBDDisplayDesktopClick(CGPointZero, 0, NO);   // (Command-Tab brought an app forward: a name or a note still typed in has locks of its own and would keep the app's keys)
    SDKeys(take);
    if (!take) SDSetActive(kMSBDSDActiveApps, @"nothing of ours is the active one");   // (a click on the desktop makes it that right after)
}
static CGRect SDDockRect(void) { UIScreen *s = gSDScreen; return s ? MSBDNativeFinderDockIcon(s) : CGRectNull; }
static UIView *SDDragHolder(void) {
    if (!gSDScreen || SDLocked()) return nil;
    if (!gSDDragWin) gSDDragWin = SDLayer(@"finderdrag", kMenuWindowLevel - 1.0, "MSBSceneDeskDrag", (IMP)SDNoHit);
    if (!gSDDragWin) return nil;
    if (!gSDDragHolder) gSDDragHolder = SDHolderIn(gSDDragWin, NO);
    gSDDragWin.hidden = NO;
    return gSDDragHolder;
}
static int SDDragOver(CGPoint p, UIView *__autoreleasing *hit) {
    if (!gSDScreen || SDLocked()) return 0;
    int place = SDPlace(p, hit);
    return place == kMSBDSDPlaceWindow ? 1 : place == kMSBDSDPlaceDesktop ? 2 : 0;
}
static BOOL SDHideIcons(void) {   // (View > Hide Desktop Icons on its bar: that display's own switch, the iPad keeps its icons)
    UIScreen *s = gSDScreen; NSString *key = s ? DMDispKeyOfScreen(s) : nil;
    return key && DMDispWrite(key, "msb", "desktopIcons", @NO, YES, @(MSBDDispRowFor("msb", "desktopIcons")->title));
}
static BOOL SDDeskTake(NSString *why);   // (below, with the clicks)
static const MSBDDeskDisplay kSceneDesk = {
    .asked = SDAsked, .isView = SDOn, .scale = SDScale, .area = SDDeskArea, .holder = SDNewHolder, .holderGone = SDHolderGone, .front = SDFront, .here = SDHere, .keys = SDKeysAsked,
    .take = SDDeskTake, .keyLock = SDKeyLock, .dockRect = SDDockRect, .dragHolder = SDDragHolder, .dragOver = SDDragOver, .hideIcons = SDHideIcons, .uikitScrolls = YES,
};

// ---- the hardware keyboard ----
// Another text field on that display has the typing: a search in its Dock or its App Library, a password asked for there. Its keys are not ours, as on
// the iPad's desktop (DMSBTextFieldTyping): Command-Delete in the Downloads search put the selected files in the Trash, and its letters went into an open
// note. Only that display's own key window counts: a caret left on the iPad does not. nil: none.
static UIResponder *SDOthersField(UIWindow *__autoreleasing *in) {
    SEL fr = NSSelectorFromString(@"firstResponder");
    for (UIWindow *w in DMAllWindows()) {
        if (w == gSDDeskWin || w == gSDWinsWin || w.hidden || !gSDScreen || w.windowScene.screen != gSDScreen || !w.isKeyWindow || ![w respondsToSelector:fr]) continue;
        id r = ((id (*)(id, SEL))objc_msgSend)(w, fr);
        if ([r isKindOfClass:[UIResponder class]] && [r isFirstResponder] && [r conformsToProtocol:@protocol(UITextInput)]) { if (in) *in = w; return r; }
    }
    return nil;
}
static BOOL SDOthersTyping(void) {
    UIWindow *w = nil;
    if (!SDOthersField(&w)) return NO;
    if (MSBDDisplayDesktopTyping()) { MSBDDisplayDesktopClick(CGPointZero, 0, NO); if (!w.isKeyWindow) [w makeKeyWindow]; }   // (nothing stays typed in on the desktop beside it; the typing's end took the key window back)
    return YES;
}
// Command-Tab's list is up, on either screen: the keys are its until Command is let go.
static BOOL SDAppListUp(void) {
    for (UIWindow *w in DMAllWindows()) if (!w.hidden && w.isKeyWindow && [NSStringFromClass([w class]) isEqualToString:@"SBCommandTabWindow"]) return YES;
    return NO;
}
static long SDEventLong(id event, NSString *name) { SEL s = NSSelectorFromString(name); return [event respondsToSelector:s] ? ((long (*)(id, SEL))objc_msgSend)(event, s) : 0; }
static BOOL SDEventUp(id event) { SEL dn = NSSelectorFromString(@"_isKeyDown"); return [event respondsToSelector:dn] && !((BOOL (*)(id, SEL))objc_msgSend)(event, dn); }
// The settings panel there while it has the keys, or the Dock's Downloads stack: it lies in front of our windows and is no menu (gOverlay). Its keys are its own: with a
// Finder window in use there Esc went to that one, and both stayed open (752, on iPadOS 16.6).
static BOOL SDPanelTakesKeys(void) {
    if (gDMDispPanel && gDMDispPanelKeys) return YES;
    static BOOL (*stack)(void) = NULL;
    if (!stack) stack = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelShown");   // (the Dock part may load later, or not at all)
    return stack && stack();
}
// UIKit's own key event on its way through SpringBoard, while SpringBoard has the keyboard for that display: our active window's, else the desktop's.
__attribute__((noinline)) static BOOL SDKeyEvent(id event) {
    long code = SDEventLong(event, @"_keyCode"); BOOL up = SDEventUp(event), was = MSBDSceneDeskKeyGiven(&gSDKeysOurs, code);
    MSBDSceneDeskKeyGive(&gSDKeysOurs, code, 0);
    if (up && !was) return NO;   // (its way down was not ours: Command let go picks Command-Tab's app)
    if (!gSDLock || gMSBDDeskOn != &kSceneDesk || SDPanelTakesKeys() || gOverlay || gSDCovered || SDLocked() || SDAppListUp() || SDOthersTyping()) return NO;   // (a menu is open: Esc, the arrows and Return are its)
    BOOL ours = MSBDDisplayKeyEvent(event, YES, &gSDAskedAt) || MSBDDisplayKeyEvent(event, NO, &gSDAskedAt);
    MSBDSceneDeskKeyGive(&gSDKeysOurs, code, ours && !up);
    return ours;
}
// iPadOS types into the field of ours there that has the typing (kMSBDSDUIKit...): with a lock by display its window is UIKit's key window. While the
// pointer rests on the iPad that is the iPad's and -makeKeyWindow does not bring it back (seen on 16.6), but UIKit's keyboard goes on typing into ours.
static BOOL SDKeyWindowIs(UIWindow *w) { SEL s = NSSelectorFromString(@"_applicationKeyWindow"); return w && [UIWindow respondsToSelector:s] && ((id (*)(id, SEL))objc_msgSend)([UIWindow class], s) == w; }
static UIView<UITextInput> *SDTypingField(void) { return gSDActive == kMSBDSDActiveWindow ? MSBDDisplayWinField() : MSBDDisplayDesktopField(); }
static id SDKeyboardDelegate(void) {
    SEL a = NSSelectorFromString(@"activeInstance"), d = NSSelectorFromString(@"delegate");
    id K = (id)objc_getClass("UIKeyboardImpl"), kb = [K respondsToSelector:a] ? ((id (*)(id, SEL))objc_msgSend)(K, a) : nil;
    return [kb respondsToSelector:d] ? ((id (*)(id, SEL))objc_msgSend)(kb, d) : nil;
}
static int SDUIKitTypes(UIView *field) {
    UIWindow *w = field.window;
    if (!gSDLockByDisplay || !w) return kMSBDSDUIKitNo;
#if DEBUG
    if (DMTestFlag("/tmp/msb-tvkeys-old")) return kMSBDSDUIKitNo;
#endif
    if (!SDKeyWindowIs(w)) [w makeKeyWindow];
    return SDKeyWindowIs(w) ? kMSBDSDUIKitAll : SDKeyboardDelegate() == field ? kMSBDSDUIKitText : kMSBDSDUIKitNo;
}
// Is this key UIKit's to type there? The rule: MSBDSceneDeskKeyTypes.
__attribute__((noinline)) static BOOL SDTypes(id event, BOOL *nowhere) {
    long code = SDEventLong(event, @"_keyCode");
    if (![event respondsToSelector:NSSelectorFromString(@"_isKeyDown")]) return NO;
    if (SDEventUp(event)) { BOOL was = MSBDSceneDeskKeyGiven(&gSDKeysGiven, code); MSBDSceneDeskKeyGive(&gSDKeysGiven, code, 0); return was; }
    MSBDSceneDeskKeyGive(&gSDKeysGiven, code, 0);
    if (!gSDLock || gMSBDDeskOn != &kSceneDesk || gSDCovered || SDLocked() || SDAppListUp() || SDOthersTyping()) return NO;
    UIView<UITextInput> *field = SDTypingField();
    if (!field || (gOverlay && (DMExternalScreenOf(gOverlay) != gSDScreen || [field isDescendantOfView:gOverlay]))) return NO;
    SEL ui = NSSelectorFromString(@"_unmodifiedInput");
    id plain = [event respondsToSelector:ui] ? ((id (*)(id, SEL))objc_msgSend)(event, ui) : nil;
    unichar c = [plain isKindOfClass:[NSString class]] && [plain length] == 1 ? [[plain lowercaseString] characterAtIndex:0] : 0;
    long mods = SDEventLong(event, @"_modifierFlags");
    MSBDSceneDeskKey k = { .uikit = kMSBDSDUIKitAll, .field = [field isKindOfClass:[UITextField class]] ? kMSBDSDFieldLine : kMSBDSDFieldText, .marked = !gOverlay && field.markedTextRange != nil, .code = code,
                           .command = (mods & UIKeyModifierCommand) != 0, .control = (mods & UIKeyModifierControl) != 0, .letter = c < 128 ? (char)c : 0 };
    if (!MSBDSceneDeskKeyTypes(&k)) return NO;
    k.uikit = gOverlay ? kMSBDSDUIKitAll : SDUIKitTypes(field);   // (only for a key that is typed: it may make the field's window the key window)
    if (!MSBDSceneDeskKeyTypes(&k)) return NO;
    if (gOverlay) { *nowhere = YES; return NO; }   // (a menu of ours is open over it, and Esc is all it takes: nothing is typed behind it)
    MSBDSceneDeskKeyGive(&gSDKeysGiven, code, 1);
    return YES;
}
MSBD_INTERNAL BOOL MSBDSceneDeskPressTyped(UIPress *press) { return press.key && gSDLock && MSBDSceneDeskKeyGiven(&gSDKeysGiven, (long)press.key.keyCode); }
static void (*o_SDHandleKey)(id, SEL, id);
static BOOL gSDKeyEvents;   // (a key has come that way: its press is not looked at a second time)
#if DEBUG
#define SD_KEY_SAY(how, ours) do { if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[tvdesktop] a key came as %s: %s", how, (ours) ? "ours" : "not ours"]); } while (0)
// (/tmp/msb-tvkeys-say: who gets a key and what UIKit would type into. Classes, lengths and flags only, never a letter or its code)
static void SDSay(id event, NSString *who) {
    if (!DMTestFlag("/tmp/msb-tvkeys-say")) return;
    long code = SDEventLong(event, @"_keyCode"), mods = SDEventLong(event, @"_modifierFlags");
    SEL dn = NSSelectorFromString(@"_isKeyDown");
    NSString *kind = code >= 0xE0 && code <= 0xE7 ? @"a modifier" : code == 40 ? @"Return" : code == 41 ? @"Esc" : code == 42 ? @"Delete" : code >= 79 && code <= 82 ? @"an arrow" : @"a key";
    SEL s = NSSelectorFromString(@"_applicationKeyWindow"), h = NSSelectorFromString(@"isInHardwareKeyboardMode");
    UIWindow *key = [UIWindow respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)([UIWindow class], s) : nil;
    id K = (id)objc_getClass("UIKeyboardImpl"), del = SDKeyboardDelegate();
    UIView<UITextInput> *f = SDTypingField();
    NSUInteger len = [f isKindOfClass:[UITextField class]] ? ((UITextField *)f).text.length : [f isKindOfClass:[UITextView class]] ? ((UITextView *)f).text.length : 0;
    DMLog([NSString stringWithFormat:@"[tvkeys] %@ %@ (modifiers 0x%lx) -> %@; field %@ (%lu characters, composing %d); UIKit's key window %@ on %@; its keyboard types into %@; hardware keyboard attached %d, mode %d; locks %lu",
           kind, [event respondsToSelector:dn] && ((BOOL (*)(id, SEL))objc_msgSend)(event, dn) ? @"down" : @"up", mods, who, f ? NSStringFromClass([f class]) : @"none", (unsigned long)len, f.markedTextRange != nil,
           key ? NSStringFromClass([key class]) : @"none", !key ? @"-" : key.windowScene.screen == [UIScreen mainScreen] ? @"the iPad" : @"the display", !del ? @"nothing" : (id)f == del ? @"that field" : NSStringFromClass([del class]),
           DMHardwareKeyboardAttached(), [K respondsToSelector:h] ? ((BOOL (*)(id, SEL))objc_msgSend)(K, h) : -1, (unsigned long)([gSDLock isKindOfClass:[NSArray class]] ? [gSDLock count] : gSDLock ? 1 : 0)]);
}
#else
#define SD_KEY_SAY(how, ours) do {} while (0)
static inline void SDSay(id event, NSString *who) {}
#endif
static BOOL SDEventAgain(id event) { SEL s = NSSelectorFromString(@"_isARepeat"); return [event respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(event, s); }
// Esc for what lies in front there -- the Downloads stack, a menu or question of ours, the settings panel, in the order MSBDMenuWindow.x DMOverlayPressesBegan has them.
// Taken from the key itself: not ours, it went on to iPadOS, which makes a press of it for the key window of the display in use, and with none on that display nobody
// got one: Esc closed nothing there, not even a menu (752, on iPadOS 16.6). A text field in front that has the typing keeps its own Esc.
__attribute__((noinline)) static BOOL SDEscapes(id event) {
    static BOOL held;   // (its way down closed something: a repeat of it and its way up are nobody's)
    if (SDEventLong(event, @"_keyCode") != 41) return NO;
    BOOL was = held; held = NO;
    if (SDEventUp(event)) return was;
    if (was && SDEventAgain(event)) return held = YES;
    if (!gSDScreen || SDLocked() || SDAppListUp() || MSBDComposingNow()) return NO;
    static BOOL (*stack)(void) = NULL;
    if (!stack) stack = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelEscape");
    if (stack && !(SDEventLong(event, @"_modifierFlags") & (UIKeyModifierCommand | UIKeyModifierAlternate | UIKeyModifierControl | UIKeyModifierShift)) && stack()) return held = YES;
    UIWindow *typing = nil;
    if (SDOthersField(&typing) && SDKeyWindowIs(typing)) return NO;
    if (gOverlay && (gSDLock || SDMenuOpen())) { DMLog(@"[overlay] Esc: closed (on the display)"); held = MSBDMenu_DMOverlayEscape(nil); }
    else if (!gOverlay && gDMDispPanel && gDMDispPanelKeys) { DMDispPanelClose(@"Esc"); held = YES; }
    return held;
}
static void h_SDHandleKey(id self, SEL _cmd, id event) {
    if (gSDLock && SDLocked()) SDStepBack(@"the iPad locked");   // (the tick looks once a second: a passcode's first digits are not a note's)
    if (gSDLock) {
        gSDKeyEvents = YES;
        BOOL nowhere = NO, typed = SDTypes(event, &nowhere), ours = nowhere || (!typed && (SDKeyEvent(event) || SDEscapes(event)));
        SD_KEY_SAY("an event", ours); SDSay(event, typed ? @"iPadOS types it" : ours ? @"ours" : @"SpringBoard's");
        if (ours) return;
    } else if (SDEscapes(event)) return;   // (a menu of its bar over an app there: the keys are SpringBoard's for the menu alone)
    o_SDHandleKey(self, _cmd, event);
}
static void SDHookKeys(void) {   // (once, the first time a desktop of ours comes up on a display)
    static BOOL done; if (done) return; done = YES;
    Class sb = objc_getClass("SpringBoard"); SEL s = NSSelectorFromString(@"handleKeyUIEvent:");
    Method m = sb ? class_getInstanceMethod(sb, s) : NULL;
    if (m && [MSBDFocusBareTypes(m) isEqualToString:@"v@:@"]) MSHookMessageEx(sb, s, (IMP)h_SDHandleKey, (IMP *)&o_SDHandleKey);
    else DMLog([NSString stringWithFormat:@"[tvdesktop] -handleKeyUIEvent: is %s here: the keys come as presses", m ? method_getTypeEncoding(m) : "missing"]);
}
MSBD_INTERNAL BOOL MSBDSceneDeskPressKey(UIPress *press) {   // (where keys do not come by that method: a key press that came to SpringBoard)
    UIKey *k = press.key;
    if (!k || !gSDLock || gSDKeyEvents || gMSBDDeskOn != &kSceneDesk || SDPanelTakesKeys() || gOverlay || gSDCovered || SDLocked() || SDAppListUp() || SDOthersTyping()) return NO;
    CFTimeInterval was = gSDAskedAt; gSDAskedAt = CACurrentMediaTime();
    BOOL ours = MSBDDisplayWinKey((long)k.keyCode, (long)k.modifierFlags, YES, k.characters, k.charactersIgnoringModifiers) || MSBDDisplayDesktopKey((long)k.keyCode, (long)k.modifierFlags, YES, k.characters);
    SD_KEY_SAY("a press", ours);
    if (ours) return YES;
    gSDAskedAt = was;
    return NO;
}

// ---- touches ----
static CGPoint SDPointOf(UITouch *t) { UIWindow *w = t.window; CGPoint p = [t locationInView:nil]; return w ? [w convertPoint:p toCoordinateSpace:w.windowScene.screen.coordinateSpace] : p; }
static CGPoint SDDeskPoint(CGPoint p) { return gSDDeskHolder ? [gSDDeskHolder convertPoint:p fromCoordinateSpace:gSDScreen.coordinateSpace] : p; }
static void SDPressDo(int what, CGPoint p) {
    CGPoint q = SDDeskPoint(p), from = SDDeskPoint(CGPointMake(gSDPress.x, gSDPress.y));
    switch (what) {
        case kMSBDSDDoPress: gSDPress.taken = MSBDDisplayDesktopPress(from, gSDPressMods); if (gSDPress.taken) MSBDDisplayDesktopDrag(q); break;
        case kMSBDSDDoDrag: MSBDDisplayDesktopDrag(q); break;
        case kMSBDSDDoRelease: MSBDDisplayDesktopRelease(q); break;
        case kMSBDSDDoCancel: MSBDDisplayDesktopDragCancel(); break;
        case kMSBDSDDoClick: gSDAskedAt = CACurrentMediaTime(); MSBDDisplayDesktopClick(q, gSDPressMods, YES); break;   // (a second click may open a window of ours: there)
        default: break;
    }
}
static void SDPressBegan(UITouch *t, UIEvent *event) {
    CGPoint p = SDPointOf(t); UIView *ours = nil;
    int place = SDPlace(p, &ours);
    if ([NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"]) {   // (the system gestures' copy: all SpringBoard sees of a click in an app)
        if (place == kMSBDSDPlaceApp) { gSDAskedAt = 0; SDStepBack(@"an app's window there was clicked"); }
        return;
    }
    if (gSDWinsWin && t.window == gSDWinsWin && MSBDDisplayWinAt(t.view)) { place = kMSBDSDPlaceWindow; ours = t.view; }   // (UIKit gave it to that window already)
    BOOL secondary = (event.buttonMask & UIEventButtonMaskSecondary) != 0;
    gSDAskedAt = MSBDSceneDeskAsks(place) ? CACurrentMediaTime() : 0;
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[tvdesktop] press at %@ (window %@, view %@, type %ld%@): place %d", NSStringFromCGPoint(p), NSStringFromClass([t.window class]), NSStringFromClass([t.view class]), (long)t.type, secondary ? @", secondary" : @"", place]);
#endif
    if (place == kMSBDSDPlaceMenu || place == kMSBDSDPlaceChrome) return;
    if (place == kMSBDSDPlaceApp) { SDStepBack(@"an app's window there was clicked"); return; }
    if (DMNativeActiveApp()) MSBDNativeStepBack(@"our desktop on the display was clicked");   // (one active window, on either display)
    [SDOthersField(NULL) resignFirstResponder];   // (a search left open in its Dock: the click is ours now, and so are the keys)
    if (place == kMSBDSDPlaceWindow) {
        MSBDDisplayDesktopClick(CGPointZero, 0, NO);
        MSBDDisplayWinPressed(ours);
        if (secondary) MSBDDisplayWinMenu(ours, [gSDWinsWin convertPoint:p fromCoordinateSpace:gSDScreen.coordinateSpace]);
        return;
    }
    MSBDDisplayWinStepBack(@"a click on the display's desktop");
    SDSetActive(kMSBDSDActiveDesktop, secondary ? @"a secondary click on its desktop" : @"a click on its desktop");
    SDKeys(YES);
    if (secondary) { MSBDDisplayDesktopMenu(SDDeskPoint(p)); return; }
    MSBDSceneDeskPressDown(&gSDPress, p.x, p.y); gSDPressTouch = t; gSDPressMods = (long)event.modifierFlags;
}
static BOOL SDDeskTake(NSString *why) {   // (what a click on the bare desktop does before anything is opened there)
    if (!gSDScreen || gMSBDDeskOn != &kSceneDesk || SDLocked() || gSDCovered || gOverlay) return NO;
    if (DMNativeActiveApp()) MSBDNativeStepBack(@"our desktop on the display is used");
    [SDOthersField(NULL) resignFirstResponder];
    MSBDDisplayWinStepBack(why);
    SDSetActive(kMSBDSDActiveDesktop, why);
    SDKeys(YES);
    return YES;
}
MSBD_INTERNAL void MSBDSceneDeskEvent(UIEvent *event) {   // (SpringBoard's -sendEvent:, a touch event, before UIKit has it)
    UIScreen *s = gSDScreen;
    if (!s || gMSBDDeskOn != &kSceneDesk || SDLocked()) return;
    for (UITouch *t in event.allTouches) {
        if (t.type == UITouchTypeIndirect) continue;   // (a trackpad's scroll or move, no click)
        if (t == gSDPressTouch && t.phase != UITouchPhaseBegan) {
            CGPoint p = SDPointOf(t);
            if (t.phase == UITouchPhaseMoved) SDPressDo(MSBDSceneDeskPressMoved(&gSDPress, p.x, p.y), p);
            else if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) { gSDPressTouch = nil; SDPressDo(MSBDSceneDeskPressUp(&gSDPress, t.phase == UITouchPhaseCancelled), p); }
            continue;
        }
        if (t.phase != UITouchPhaseBegan) continue;
        UIScreen *on = t.window.windowScene.screen ?: t.window.screen;
        if (on == s) SDPressBegan(t, event);
        else if (on == [UIScreen mainScreen]) { gSDAskedAt = 0; SDStepBack(@"a touch on the iPad"); }
    }
}
// Stage Manager's window there answers a touch on its empty ground: let through to the window or the desktop of ours under it.
MSBD_INTERNAL BOOL MSBDSceneDeskUnderStage(UIWindow *switcher, UIView *hit) {
    UIScreen *s = gSDScreen;
    return s && switcher.windowScene.screen == s && !gSDCovered && !SDStageTakes(hit);
}
MSBD_INTERNAL BOOL MSBDSceneDeskChromeTouch(UITouch *t) {   // (asked with our desktop there or not)
    UIScreen *s = t.window.windowScene.screen;
    CGRect area = s && s != [UIScreen mainScreen] ? SDAreaOf(s) : CGRectZero;
    if (CGRectIsEmpty(area)) return NO;
    CGPoint p = SDPointOf(t);
    return (gOverlay && DMExternalScreenOf(gOverlay) == s) || p.y < CGRectGetMinY(area) || SDTaking(s, p, 5.5, CGFLOAT_MAX) != nil;
}
// The layer of ours a scroll there is for (nil: none, or the scroll is on another screen), and whether a window of ours is under it.
// (The screen of that window, not of its scene: SpringBoard's system gesture window, which gets every scroll on its display and is the only one that hears
//  of one over our window behind the active app, is made for a display and stands in no scene. Asked by its scene it was never there: the wheel did nothing.)
MSBD_INTERNAL UIWindow *MSBDSceneDeskScrollLayer(UIWindow *named) { return gSDWinsWin && !gSDWinsWin.hidden && SDOn(named) ? gSDWinsWin : nil; }
MSBD_INTERNAL BOOL MSBDSceneDeskScrollAt(CGPoint layerPoint) { return gSDScreen && gSDWinsWin && SDPlace([gSDWinsWin convertPoint:layerPoint toCoordinateSpace:gSDScreen.coordinateSpace], NULL) == kMSBDSDPlaceWindow; }
MSBD_INTERNAL BOOL MSBDSceneDeskBarOurs(UIScreen *screen) { return gSDActive != kMSBDSDActiveApps && gSDScreen && (!screen || screen == gSDScreen); }

// ---- up, down, and while it is up ----
static void SDTellArea(NSString *why) {
    CGRect a = SDFreeArea();
    if (CGRectIsEmpty(a) || CGRectEqualToRect(a, gSDArea)) return;
    gSDArea = a;
    NSString *key = DMDispKeyOfScreen(gSDScreen);
    DMLog([NSString stringWithFormat:@"[tvdesktop] %@: display %@, free area %@ (%s)", why, key ?: @"(no key)", NSStringFromCGRect(a), gSDEngine->name]);
    MSBDDisplayDesktopUp(gSDDeskHolder, key, a);
    MSBDDisplayWinsArea();
}
static void SDUp(UIScreen *s, const SDEngine *engine, NSString *why) {
    UIWindowScene *scene = DMSceneLayerSceneOf(s);
    if (!scene || !engine) return;
    gSDScreen = s; gSDScene = scene; gSDEngine = engine; gSDArea = CGRectZero; gSDActive = kMSBDSDActiveApps; gSDAskedAt = 0; gSDCovered = NO;
    gSDDeskWin = SDLayer(@"desktop", MSBD_SCENEDESK_LEVEL_DESKTOP, "MSBSceneDeskWindow", (IMP)SDDeskHit);
    if (!gSDDeskWin) { gSDScreen = nil; gSDScene = nil; gSDEngine = NULL; return; }
    DM_FEATURE_MARK("tv-desktop-sm");
    gMSBDDeskOn = &kSceneDesk;
    MSBDCoreNativeHooksInit();   // (SpringBoard's touch and key hooks, Finder's own; in already with Finder on)
    SDHookKeys();
    gSDDeskHolder = SDHolderIn(gSDDeskWin, NO);
    gSDDeskWin.hidden = NO;
    SDTellArea(why);
}
static void SDDown(NSString *why) {
    if (!gSDScreen && !gSDDeskWin) return;
    DMLog([NSString stringWithFormat:@"[tvdesktop] the desktop on the display goes: %@", why]);
    if (gSDPressTouch) { gSDPressTouch = nil; SDPressDo(MSBDSceneDeskPressUp(&gSDPress, 1), CGPointZero); }
    MSBDDisplayWinsToIPad(why);
    MSBDDisplayDesktopDown(why);
    SDKeys(NO);
    int was = gSDActive;
    NSMutableArray<UIWindow *> *wins = [NSMutableArray array];
    for (UIWindow *w in @[gSDDeskWin ?: (id)NSNull.null, gSDWinsWin ?: (id)NSNull.null, gSDDragWin ?: (id)NSNull.null]) if ([w isKindOfClass:[UIWindow class]]) [wins addObject:w];
    for (UIView *h in [gSDHolders copy]) [h removeFromSuperview];
    [gSDDeskHolder removeFromSuperview]; [gSDDragHolder removeFromSuperview];
    gSDHolders = nil; gSDDeskHolder = gSDDragHolder = nil; gSDDeskWin = gSDWinsWin = gSDDragWin = nil;
    gSDActive = kMSBDSDActiveApps; gSDFrontWas = nil; gSDScreen = nil; gSDScene = nil; gSDEngine = NULL;
    if (gMSBDDeskOn == &kSceneDesk) gMSBDDeskOn = NULL;
    for (UIWindow *w in wins) w.hidden = YES;   // (kept by the scene layers for the next time, let go with their scene)
    if (was) { MSBExt15LightsRefresh(); MSBDCoreNativeMenuBarChanged(); }
}
MSBD_INTERNAL void MSBDSceneDeskSync(NSString *why) {
    int os = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    if (os < 16) return;
    UIScreen *want = nil;
    const SDEngine *engine = SDEngineNow();
    for (UIScreen *s in DMDispScreens()) {
        if (s == [UIScreen mainScreen]) continue;
        MSBDSceneDeskFacts f = { .osMajor = os, .scene = DMSceneLayerSceneOf(s) != nil, .engine = engine != NULL, .finder = gFinderOn, .skipped = SDSkipped() };
        f.row = f.scene && DMDispBool(s, "msb", "desktopIcons", NO);
        if (MSBDSceneDeskWanted(&f)) { want = s; break; }
    }
    if (gSDScreen || gSDDeskWin) {
        if (want && want == gSDScreen && gSDScene == DMSceneLayerSceneOf(want) && gSDEngine == engine) { SDTellArea(why); return; }
        SDDown(want ? @"another display or engine" : why);
    }
    if (want) SDUp(want, engine, why);
}
MSBD_INTERNAL void MSBDSceneDeskSoon(NSString *why) {   // (after the settings' own readers of the same note)
    static BOOL pending; if (pending || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return; pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ pending = NO; MSBDSceneDeskSync(why); });
}
static BOOL SDSiriUp(void) {
    Class c = objc_getClass("SBAssistantController"); SEL v = NSSelectorFromString(@"isVisible");
    Method m = c ? class_getClassMethod(c, v) : NULL;
    return m && [MSBDFocusBareTypes(m) isEqualToString:@"B@:"] && ((BOOL (*)(id, SEL))objc_msgSend)((id)c, v);
}
MSBD_INTERNAL void MSBDSceneDeskTick(void) {   // (DMNativeTick, 0.2 s, only while it is up)
    static int n; static BOOL locked;
    UIScreen *s = gSDScreen;
    if (!s || !gSDEngine || gMSBDDeskOn != &kSceneDesk) return;
    BOOL cover = gSDEngine->switcherUp(s);   // (the App Switcher there: our windows step out of its way, as the iPad's do)
    if (cover != gSDCovered) {
        gSDCovered = cover;
        if (cover) SDStepBack(@"the App Switcher is up there");
        [UIView animateWithDuration:cover ? 0.16 : 0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ gSDWinsWin.alpha = cover ? 0.0 : 1.0; } completion:nil];
    }
    if (gSDActive != kMSBDSDActiveApps && SDSiriUp()) SDStepBack(@"Siri is up");   // (a request typed to it: it gets the keys only while nobody else asks for them)
    if (gSDActive != kMSBDSDActiveApps) {
        NSArray<NSString *> *fronts = gSDEngine->fronts(s); double since = CACurrentMediaTime() - gSDActiveAt;
        for (NSUInteger i = 0; i < fronts.count; i++)
            if (MSBDSceneDeskAppCame(gSDActive, since, fronts[i].length > 0, i < gSDFrontWas.count && [fronts[i] isEqualToString:gSDFrontWas[i]])) { SDStepBack(@"an app came to the front"); break; }
    }
    if (gSDActive == kMSBDSDActiveApps && MSBDDisplayDesktopTyping()) MSBDDisplayDesktopClick(CGPointZero, 0, NO);   // (whichever way an app came forward: nothing stays typed in behind it)
    else if (MSBDDisplayDesktopTyping()) SDOthersTyping();   // (another field there got the caret: before its first letter)
    if (++n % 5) return;   // (once a second)
    BOOL now = SDLocked();
    if (now && !locked) { if (gSDPressTouch) { gSDPressTouch = nil; SDPressDo(MSBDSceneDeskPressUp(&gSDPress, 1), CGPointZero); } SDStepBack(@"the iPad locked"); MSBDDisplayDesktopRest(); }
    locked = now;
    if (gSDDragWin && !gSDDragWin.hidden && !gSDDragHolder.subviews.count) gSDDragWin.hidden = YES;
    if (!now) SDTellArea(@"the free area changed");
}
#if DEBUG
MSBD_INTERNAL void MSBDSceneDeskDebug(void) {   // (desk_display:scene -- that display's windows, bottom to top; class names and numbers only)
    UIScreen *s = gSDScreen;
    if (!s) for (UIScreen *x in DMDispScreens()) if (x != [UIScreen mainScreen]) s = x;
    DMLog([NSString stringWithFormat:@"[tvdesktop] test: %@, active %d, keys %d (%@), covered %d, holders %lu, area %@, asked %.1f s ago", gSDScreen ? @"up" : @"not up", gSDActive, gSDLock != nil, o_SDHandleKey ? @"key events" : @"presses", gSDCovered,
           (unsigned long)gSDHolders.count, NSStringFromCGRect(gSDArea), CACurrentMediaTime() - gSDAskedAt]);
    NSMutableArray<UIWindow *> *all = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) if (s && w.windowScene.screen == s) [all addObject:w];
    [all sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return [@(a.windowLevel) compare:@(b.windowLevel)]; }];
    for (UIWindow *w in all) {
        CGPoint c = CGPointMake(CGRectGetMidX(w.bounds), CGRectGetMidY(w.bounds));
        DMLog([NSString stringWithFormat:@"[tvdesktop] test window %@ level %.1f hidden %d alpha %.2f, its middle: %@", NSStringFromClass([w class]), w.windowLevel, w.hidden, w.alpha, NSStringFromClass([[w hitTest:c withEvent:nil] class]) ?: @"nothing"]);
    }
}
#endif
