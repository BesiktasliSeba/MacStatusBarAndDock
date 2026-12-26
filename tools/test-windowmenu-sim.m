// test-windowmenu-sim.m -- Mac Catalyst UIKit run of the REAL Window menu builder (statusbar/StatusBar.x DMOpenWindowMenu and
// DMWindowMenuOnlyActing, extracted by tools/test-windowmenu.sh) on every engine and in every state of the change (1.8.9.3): no windows,
// one window, a full-screen app, Stage Manager on the Home Screen, another display's bar (no window there, its own app, a window made active
// first), our own window, no engine. Each state is built twice: as before 1.8.9.3 (the rule asked for nothing) and as now; with an app or a window
// in front the two must be the same menu, with none the rows that act only, separators between their groups only.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static int gPass = 0, gFail = 0;
static void TCheck(BOOL ok, NSString *what) {
    if (ok) gPass++;
    else { gFail++; fprintf(stderr, "FAIL: %s\n", what.UTF8String); }
}

// ---- the state the menu reads ---------------------------------------------------------------------------------------------------------------
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier, *displayName;
@end
@implementation SBApplication
@end
@interface DMNativeWindow : UIView
@end
@implementation DMNativeWindow
@end
@interface DMRow : UIControl
@property (nonatomic, copy) NSString *title, *hint;
@property (nonatomic, assign) BOOL checked;
@property (nonatomic, copy) dispatch_block_t handler;
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h;
@end
@implementation DMRow
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 200, 22)])) { _title = [t copy]; self.enabled = en; _handler = [h copy]; }
    return self;
}
@end

typedef struct {
    DMEngine engine; BOOL sm;
    SBApplication *active;            // DMActiveApp()
    NSUInteger visible, nativeVisible, elsewhere;   // (elsewhere: how many of them are not on the bar's own display)
    BOOL nativeActive;                // DMNativeActiveApp() != nil
    BOOL onTV, tvAttached;            // the button is on the TV's bar / a TV's bar exists
    SBApplication *barApp; BOOL barOther; NSString *barKey;   // DMBarFrontOfTitle
    BOOL fullScreenOnly;              // DMAppNeedsFullScreen
    BOOL stripMove, stripMenu;        // DMRStripMoveOffered / DMRStripMenuOffered
    BOOL swapH, swapV, halfQuarter;   // DMSwapAvailable(YES / NO), DMHalfQuarterAvailable
    NSUInteger screens;               // [UIScreen screens].count
    BOOL pinned, smFull, smBehind;    // gWindowsPinnedForward; DMSMFullScreenBundle().length; DMSMWindowsBehindFullScreen()
    NSString *layout;                 // DMCurrentLayoutName()
    NSUInteger listed;                // DMWindowListRows().count
    BOOL tvFills;                     // DMBarFrontTVFills: an app fills the TV without a window (any engine but Stage Manager)
    SBApplication *activeAfter;       // the app made active by DMBarFrontWhenActive (another display's window)
} TState;
static TState T;
@interface TButton : UIButton   // (on a bar: the re-open after another display's window is made active asks for its window)
@end
@implementation TButton
- (UIWindow *)window { static UIWindow *w; if (!w) w = (UIWindow *)[NSObject new]; return w; }
@end

static id gFakeScreen;
static UIView *gOverlay = nil;
static NSArray *gLastMenuItems = nil;
static BOOL gNativeMenuOpened = NO;
static NSString *gWhenActiveKey = nil;
static NSMutableArray<NSString *> *gLog;
static const void *kWinLabelKey = &kWinLabelKey, *kWinPillKey = &kWinPillKey;
static BOOL gWindowsBehindApps = YES, gWindowsPinnedForward = NO, gFullScreenRaised = NO;
static BOOL gDMWinMenuAfterActive = NO;

static void TLog(NSString *s) { [gLog addObject:s ?: @""]; }
#define DMLog(...) TLog(__VA_ARGS__)

static dispatch_block_t DMCloseThen(dispatch_block_t b) { return [^{ gOverlay = nil; if (b) b(); } copy]; }
static BOOL DMTitleTapWithMenuOpen(UIButton *b) { (void)b; return NO; }
static UIScreen *DMExternalScreenOf(UIView *v) { (void)v; return T.onTV ? (UIScreen *)gFakeScreen : nil; }
static UIScreen *DMBarFrontTV(void) { return T.tvAttached || T.onTV ? (UIScreen *)gFakeScreen : nil; }
static BOOL DMBarFrontTVFills(UIScreen *tv) { return tv && T.tvFills; } static BOOL DMSMEngine(void); static BOOL DMBarFrontTVForeign(UIScreen *tv) { return tv && !DMSMEngine(); }
static DMNativeWindow *DMNativeActiveApp(void) { static DMNativeWindow *w; if (!w) w = [DMNativeWindow new]; return T.nativeActive ? w : nil; }
static void DMOpenNativeWindowMenu(UIButton *b) { (void)b; gNativeMenuOpened = YES; }
static SBApplication *DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other) { (void)title; *key = T.barKey; *other = T.barOther; return T.barApp; }
static void DMBarFrontWhenActive(NSString *key, BOOL keys, dispatch_block_t action) {
    (void)keys; gWhenActiveKey = key;
    T.active = T.activeAfter; T.barOther = NO; T.barKey = nil; T.barApp = T.activeAfter;   // (that display's window is the active one now)
    if (action) action();
}
static DMEngine DMActiveEngine(void) { return T.engine; }
static BOOL DMSMEngine(void) { return T.sm; }
static SBApplication *DMActiveApp(void) { return T.active; }
static BOOL DMAppNeedsFullScreen(NSString *b) { (void)b; return T.fullScreenOnly; }
static BOOL gLaunchOn = YES, gFitOn = NO;
static BOOL DMWindowedLaunchOn(void) { return gLaunchOn; }
static void DMSetWindowedLaunch(BOOL on) { gLaunchOn = on; }
static BOOL DMFitEnabled(void) { return gFitOn; }
static void DMSetFitEnabled(BOOL on) { gFitOn = on; }
static void DMSMFitTick(BOOL force) { (void)force; }
static NSUInteger DMVisibleWindowCount(void) { return T.visible; }
static DMRow *DMMinimizeAllRowFor(UIView *barItem) { (void)barItem; return [[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:T.visible + T.nativeVisible > T.elsewhere handler:^{}]; }   // (1.9.3: its display's windows, test-minimizealldisplay.sh)
static void DMBringAllToFrontNow(void) {}
static void DMToggleWindowsForward(void) {}
static BOOL DMRStripMoveOffered(void) { return T.stripMove; }
static BOOL DMRStripMenuOffered(void) { return T.stripMenu; }
static void DMMinimizeActiveApp(void) {}
static void DMRStripMenuReveal(void) {}
static NSString *DMSMFrontWindowKey(void) { return @"k-front"; }
static NSString *DMSMKeyBundle(NSString *k) { return [k isEqualToString:@"k-front"] ? T.active.bundleIdentifier : nil; }
static BOOL DMSMWindowAction(NSString *key, NSString *name) { (void)key; (void)name; return YES; }
static NSString *DMSMFullScreenBundle(void) { return T.smFull ? @"com.example.full" : @""; }
static BOOL DMSMWindowsBehindFullScreen(void) { return T.smBehind; }
static void DMSMWindowsForward(BOOL f) { (void)f; }
static NSString *DMCurrentLayoutName(void) { return T.layout; }
static void DMWindowLayout(NSString *n) { (void)n; }
static BOOL DMSwapAvailable(BOOL horizontal) { return horizontal ? T.swapH : T.swapV; }
static void DMSwapWindows(BOOL h) { (void)h; }
static BOOL DMHalfQuarterAvailable(void) { return T.halfQuarter; }
static void DMSwapHalfWithQuarter(void) {}
static NSArray *DMWindowListRows(void) {
    NSMutableArray *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < T.listed; i++) {
        DMRow *r = [[DMRow alloc] initWithTitle:i ? [NSString stringWithFormat:@"%@ %lu", T.active.displayName, (unsigned long)i + 1] : T.active.displayName enabled:YES handler:nil];
        r.checked = i == 0;
        [rows addObject:r];
    }
    return rows;
}
static void DMPresentMenu(UIButton *btn, const void *lk, const void *pk, NSArray *items) {
    (void)btn; (void)lk; (void)pk;
    gOverlay = [UIView new];
    gLastMenuItems = [items copy];
}

#include "WindowMenuRule.h"
static BOOL gTBefore = NO;   // (the menu as before 1.8.9.3: the rule asked for nothing)
static int TOnlyActing(int barNamesApp, int ownWindowActive) { return gTBefore ? 0 : MSBDWinMenuOnlyActing(barNamesApp, ownWindowActive); }
#define MSBDWinMenuOnlyActing(a, b) TOnlyActing(a, b)
#include "wm-menu.inc"

// ---- running it -------------------------------------------------------------------------------------------------------------------------------
static NSString *TMenuText(NSArray *items) {   // "Title" + "-" when greyed + "*" when ticked; "|" a separator
    NSMutableArray *p = [NSMutableArray array];
    for (id it in items) {
        if (it == [NSNull null]) { [p addObject:@"|"]; continue; }
        DMRow *r = it;
        [p addObject:[NSString stringWithFormat:@"%@%@%@", r.title, r.enabled ? @"" : @"-", r.checked ? @"*" : @""]];
    }
    return [p componentsJoinedByString:@", "];
}
static NSArray *TOpen(TState s, BOOL before) {
    T = s; gTBefore = before; gLastMenuItems = nil; gNativeMenuOpened = NO; gWhenActiveKey = nil; gOverlay = nil;
    gWindowsPinnedForward = s.pinned;
    [gLog removeAllObjects];
    TButton *b = [TButton buttonWithType:UIButtonTypeCustom];
    DMOpenWindowMenu(b);
    return gLastMenuItems;
}
// The oracle: the menu before, its greyed rows left out and its separators kept only between two rows shown (none at all to show: as before).
static NSString *TExpectedOnlyActing(NSArray *before) {
    NSMutableArray *out = [NSMutableArray array];
    BOOL any = NO, sep = NO;
    for (id it in before) if (it != [NSNull null] && ((DMRow *)it).enabled) any = YES;
    if (!any) return TMenuText(before);
    BOOL shown = NO;
    for (id it in before) {
        if (it == [NSNull null]) { if (shown) sep = YES; continue; }
        if (!((DMRow *)it).enabled) continue;
        if (sep) [out addObject:[NSNull null]];
        sep = NO; shown = YES;
        [out addObject:it];
    }
    return TMenuText(out);
}
static NSString *TTitles(NSArray *items) {
    NSMutableArray *p = [NSMutableArray array];
    for (id it in items) [p addObject:it == [NSNull null] ? @"|" : ((DMRow *)it).title];
    return [p componentsJoinedByString:@", "];
}
static SBApplication *TApp(NSString *bid, NSString *name) { SBApplication *a = [SBApplication new]; a.bundleIdentifier = bid; a.displayName = name; return a; }

static void TSame(TState s, NSString *what) {   // an app or a window in front: the menu as before, entry for entry
    NSString *b = TMenuText(TOpen(s, YES)), *n = TMenuText(TOpen(s, NO));
    TCheck(b.length > 0 && [b isEqualToString:n], [NSString stringWithFormat:@"%@: the whole menu as before\n  before %@\n  now    %@", what, b, n]);
    BOOL logged = NO; for (NSString *l in gLog) if ([l hasPrefix:@"[window] no app or window in front"]) logged = YES;
    TCheck(!logged, [NSString stringWithFormat:@"%@: no only-acting line in the log", what]);
}
static void TOnly(TState s, NSString *expectTitles, NSString *what) {   // none in front: the rows that act only
    NSArray *before = TOpen(s, YES);
    NSString *oracle = TExpectedOnlyActing(before);
    NSArray *now = TOpen(s, NO);
    NSString *n = TMenuText(now);
    TCheck([n isEqualToString:oracle], [NSString stringWithFormat:@"%@: the rows that act of the menu before\n  before %@\n  want   %@\n  now    %@", what, TMenuText(before), oracle, n]);
    if (expectTitles) TCheck([TTitles(now) isEqualToString:expectTitles], [NSString stringWithFormat:@"%@: rows %@ (got %@)", what, expectTitles, TTitles(now)]);
    BOOL greyed = NO; for (id it in now) if (it != [NSNull null] && !((DMRow *)it).enabled) greyed = YES;
    TCheck(!greyed && now.count < before.count, [NSString stringWithFormat:@"%@: nothing greyed, fewer entries (%lu < %lu)", what, (unsigned long)now.count, (unsigned long)before.count]);
    BOOL logged = NO; for (NSString *l in gLog) if ([l hasPrefix:@"[window] no app or window in front: "]) logged = YES;
    TCheck(logged, [NSString stringWithFormat:@"%@: the log says so", what]);
}

static TState TBase(DMEngine engine, BOOL sm) {
    TState s = {0};
    s.engine = engine; s.sm = sm; s.screens = 1; s.layout = @"";
    return s;
}

int main(void) {
    @autoreleasepool {
        gLog = [NSMutableArray array];
        gFakeScreen = [NSObject new];
        {   // +[UIScreen screens]: what Move to Other Display counts
            Method m = class_getClassMethod([UIScreen class], @selector(screens));
            method_setImplementation(m, imp_implementationWithBlock(^NSArray *(id selfObj) { (void)selfObj; NSMutableArray *a = [NSMutableArray array]; for (NSUInteger i = 0; i < T.screens; i++) [a addObject:gFakeScreen]; return a; }));
        }
        SBApplication *notes = TApp(@"com.apple.mobilenotes", @"Notes"), *maps = TApp(@"com.apple.Maps", @"Maps");
        struct { DMEngine e; BOOL sm; const char *name; } engines[] = {
            { DMEngineAerial, NO, "Aerial" }, { DMEngineMilkyWay, NO, "MilkyWay4" }, { DMEngineZetsu, NO, "Zetsu" }, { DMEngineNone, YES, "Stage Manager" } };
        NSString *parity = nil;
        for (int e = 0; e < 4; e++) {
            NSString *E = @(engines[e].name);
            TState s;
            // 1. no windows (the iPad alone, the desktop in front)
            s = TBase(engines[e].e, engines[e].sm);
            TOnly(s, @"Open Apps as Windows, Fit to Window", [E stringByAppendingString:@", no windows"]);
            NSString *t = TMenuText(TOpen(s, NO));
            if (!parity) parity = t;
            TCheck([t isEqualToString:parity], [NSString stringWithFormat:@"parity: %@ with no windows shows what Aerial shows (%@ vs %@)", E, t, parity]);
            TCheck([TMenuText(TOpen(s, NO)) hasPrefix:@"Open Apps as Windows*"], [E stringByAppendingString:@", no windows: Open Apps as Windows keeps its tick"]);
            // 2. one window
            s = TBase(engines[e].e, engines[e].sm); s.active = notes; s.visible = 1; s.listed = 1; s.layout = @"left";
            TSame(s, [E stringByAppendingString:@", one window"]);
            // 3. a full-screen app (no window), and a full-screen-only app (its layouts greyed)
            s = TBase(engines[e].e, engines[e].sm); s.active = notes;
            TSame(s, [E stringByAppendingString:@", a full-screen app"]);
            s.fullScreenOnly = YES;
            TSame(s, [E stringByAppendingString:@", a full-screen-only app (greyed layouts kept)"]);
            // 4. two windows that can swap, a second display connected
            s = TBase(engines[e].e, engines[e].sm); s.active = notes; s.visible = 2; s.listed = engines[e].sm ? 2 : 1; s.swapH = YES; s.screens = 2; s.tvAttached = YES; s.barApp = notes;
            TSame(s, [E stringByAppendingString:@", two windows side by side, a TV connected (the iPad's bar)"]);
            // 5. no window in front on the iPad (its bar the one in use), a window on the TV: Bring All to Front acts (Minimize All Windows takes its own display's, 1.9.3)
            s = TBase(engines[e].e, engines[e].sm); s.visible = 1; s.elsewhere = 1; s.screens = 2; s.tvAttached = YES;
            TOnly(s, @"Open Apps as Windows, Fit to Window, Bring All to Front", [E stringByAppendingString:@", the iPad's bar with the desktop in front, a window on the TV (Bring All to Front: a window exists)"]);
            // 6. another display's bar with no window there (Finder), an app in front on the iPad
            s = TBase(engines[e].e, engines[e].sm); s.active = notes; s.visible = 1; s.elsewhere = 1; s.listed = 1; s.onTV = YES; s.screens = 2; s.barOther = YES; s.layout = @"fill";
            TOnly(s, @"Open Apps as Windows, Fit to Window", [E stringByAppendingString:@", the TV's bar with no window on the TV"]);
            // 7. ... and a swap that acts on the iPad: one separator before the swaps
            s.swapH = YES; s.halfQuarter = YES;
            TOnly(s, @"Open Apps as Windows, Fit to Window, |, Swap Left and Right, Swap Half and Quarter", [E stringByAppendingString:@", the TV's bar with no window there, two windows on the iPad that can swap"]);
            // 8. our own window active on the iPad, the TV's bar with no window
            s = TBase(engines[e].e, engines[e].sm); s.nativeActive = YES; s.nativeVisible = 1; s.elsewhere = 1; s.onTV = YES; s.screens = 2; s.barOther = YES;
            TOnly(s, @"Open Apps as Windows, Fit to Window", [E stringByAppendingString:@", the TV's bar with no window there, our Finder window active on the iPad"]);
            // 9. our own window active, the iPad's bar: its own Window menu
            s = TBase(engines[e].e, engines[e].sm); s.nativeActive = YES; s.nativeVisible = 1;
            (void)TOpen(s, NO);
            TCheck(gNativeMenuOpened && !gLastMenuItems, [E stringByAppendingString:@", our Finder window active: its own Window menu, not this one"]);
        }
        {   // Aerial / MilkyWay4 / Zetsu: the Recent Windows Strip stepped aside, no window in front
            TState s = TBase(DMEngineAerial, NO); s.stripMenu = YES;
            TOnly(s, @"Open Apps as Windows, Fit to Window, Show Recent Windows", @"Aerial, no window, the strip stepped aside");
            s = TBase(DMEngineAerial, NO); s.active = notes; s.visible = 1; s.listed = 1; s.stripMove = YES; s.stripMenu = YES;
            TSame(s, @"Aerial, one window, the strip on");
            s = TBase(DMEngineAerial, NO); s.active = notes; s.visible = 1; s.pinned = YES; s.listed = 1;
            TSame(s, @"Aerial, windows brought over a full-screen app (Send All to Back)");
        }
        {   // Stage Manager: Send All to Back over a full-screen window; Move to Other Display with a second display
            TState s = TBase(DMEngineNone, YES); s.active = notes; s.visible = 2; s.smFull = YES; s.listed = 1; s.screens = 2;
            TSame(s, @"Stage Manager, windows over a full-screen window, a second display");
            // another display's bar with a window there: made active first, then the menu about it, as before
            s = TBase(DMEngineNone, YES); s.active = notes; s.visible = 2; s.onTV = YES; s.screens = 2; s.barOther = YES; s.barKey = @"k-tv"; s.barApp = maps; s.activeAfter = maps; s.listed = 1;
            NSString *b = TMenuText(TOpen(s, YES)); NSString *n = TMenuText(TOpen(s, NO));
            TCheck([gWhenActiveKey isEqualToString:@"k-tv"] && b.length && [b isEqualToString:n] && [n containsString:@"Fill Screen,"],
                   [NSString stringWithFormat:@"Stage Manager, the TV's bar with a window there: made active first, then every row as before (%@)", n]);
        }
        {   // the other engines: the TV's bar names the TV's app (not the active one): as before (its layouts greyed)
            TState s = TBase(DMEngineAerial, NO); s.active = notes; s.visible = 1; s.onTV = YES; s.screens = 2; s.barOther = YES; s.barApp = maps; s.listed = 1;
            TSame(s, @"Aerial, the TV's bar names the TV's app");
        }
        {   // Zetsu: an app that fills the TV, its own bar: a layout would take it off that display, so they are greyed; on the iPad's bar they act
            TState s = TBase(DMEngineZetsu, NO); s.active = notes; s.visible = 1; s.onTV = YES; s.screens = 2; s.barApp = notes; s.listed = 1;
            { NSString *m = TMenuText(TOpen(s, NO)); TCheck([m containsString:@"Fill Screen-, "] && ![m containsString:@"Bring All to Front"], [NSString stringWithFormat:@"Zetsu, the TV's bar, the app in one of several windows of iPadOS's there: none of the iPad's windows is touched (698) (%@)", m]); }
            s.tvFills = YES;
            TSame(s, @"Zetsu, the TV's bar, an app fills the TV");
            NSString *n = TMenuText(TOpen(s, NO));
            TCheck([n containsString:@"Fill Screen-, "], [NSString stringWithFormat:@"Zetsu, the TV's bar, an app fills the TV: its layouts greyed (%@)", n]);
            TCheck(![n containsString:@"Bring All to Front"] && ![n containsString:@"Move to Strip"], [NSString stringWithFormat:@"  ... and nothing about the iPad's windows (680) (%@)", n]);
            s.onTV = NO; s.tvAttached = YES;
            TCheck([TMenuText(TOpen(s, NO)) containsString:@"Fill Screen, "] && [TMenuText(TOpen(s, NO)) containsString:@"Bring All to Front"], @"Zetsu, the iPad's bar meanwhile: the layouts act, its windows' rows are there");
        }
        {   // no engine (the TV's bar with our window on the iPad, no windowing): nothing acts, the menu as before -- never an empty one
            TState s = TBase(DMEngineNone, NO); s.onTV = YES; s.barOther = YES; s.nativeActive = YES;
            NSString *b = TMenuText(TOpen(s, YES)); NSString *n = TMenuText(TOpen(s, NO));
            TCheck(b.length && [b isEqualToString:n] && [n hasPrefix:@"Fill Screen-"], [NSString stringWithFormat:@"no engine, nothing acts: the menu as before, not empty (%@)", n]);
        }
    }
    if (gFail == 0) { printf("PASS  test-windowmenu-sim.m (%d checks: real DMOpenWindowMenu, 4 engines)\n", gPass); return 0; }
    fprintf(stderr, "FAIL  test-windowmenu-sim.m (%d failed, %d passed)\n", gFail, gPass);
    return 1;
}
