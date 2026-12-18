// test-viewmenuall.m: 309 (KT 17 Dec: "Settings app has no view menu for example and fix view to first page cannot be currently enabled when inside
// it, it should be possible"). Fix View to First Page on the View menu with anything in front, the macOS way: an app's own View menu takes it at
// its end under a divider; where the iPad's bar has no View for what is in front (an app with no View menu of its own, every app with Show Apps'
// Own Menus off, our own windows but Finder's, the Home Screen with Finder off) the bar gets a View menu of ours with it, where a Mac's View goes
// (after Edit and Format). Another display's bar: neither (the Home Screen it keeps is the iPad's). Finder's and the desktop's View menus keep theirs.
// The real code, cut out of the tree by test-viewmenuall.sh: the bar layout's lines from the app's titles to the titles it lays out (layout.inc),
// the opener of the app's menus with its rows (DMOpenAppOwnMenu, DMAMSlotOf, DMAMRows: opener.inc), Fix View to First Page's rows for a View menu
// (statusbar/MSBDDesktopNotes.m: viewrows.inc, none before 309) and common/AppMenuRules.h. Stand-ins: the app's answers, the bar's copies and
// buttons, the menu shown, the switch's setter. Exit: the number of failed checks (at most 90); 0 all pass.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "LockFirstPageRule.h"
#include "AppMenuRules.h"

static int gPass = 0, gFail = 0;
static void TCheck(BOOL ok, NSString *what) {
    if (ok) { gPass++; return; }
    gFail++;
    fprintf(stderr, "FAIL: %s\n", what.UTF8String);
}

// ---- stand-ins: SpringBoard's app, the switches, the log ----
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation SBApplication
@end
static NSMutableArray<NSString *> *gTLog;
static void DMLog(NSString *s) { if (!gTLog) gTLog = [NSMutableArray array]; [gTLog addObject:s ?: @""]; }
static BOOL gAMOn = YES;
static BOOL gLockFirstPage = NO;
static int gTSetCalls = 0; static BOOL gTSetTo = NO;
static void DMLockFirstPageSetFromMenu(BOOL on) { gTSetCalls++; gTSetTo = on; gLockFirstPage = on; }   // (Fix View to First Page's setter: test-lockfirstpage)

// ---- the bar's copies: the iPad's, and another display's (a view marked as on it) ----
static const void *kTExtKey = &kTExtKey;
static UIScreen *DMExternalScreenOf(UIView *v) {
    for (UIView *p = v; p; p = p.superview) if ([objc_getAssociatedObject(p, kTExtKey) boolValue]) return [UIScreen mainScreen];
    return nil;
}
static SBApplication *gTActive = nil, *gTTVFront = nil;   // (the app in front on the iPad -- nil: our own window, the Home Screen --; on the TV)
static SBApplication *DMActiveApp(void) { return gTActive; }
static id gTNative = nil;   // (one of our own windows in front -- TextEdit --: the iPad's bar names it, the app behind it stays the active app)
static id DMNativeActiveApp(void) { return gTNative; }
static BOOL DMBarFrontTV(void) { return NO; }
static BOOL gTOtherBar = YES;   // (332: NO -- the TV's display is the one in use, its app the active app)
static SBApplication *DMBarFrontOfTitle(UIButton *b, NSString **key, BOOL *otherBar) { if (key) *key = nil; if (otherBar) *otherBar = gTOtherBar; return gTTVFront; }

// ---- the menu rows and the menu shown ----
@interface DMRow : UIView
@property (nonatomic, copy) NSString *title, *hint;
@property (nonatomic, assign) BOOL rowEnabled, checked;
@property (nonatomic, copy) dispatch_block_t handler;
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h;
@end
@implementation DMRow
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 200, 30)])) { _title = [t copy]; _rowEnabled = en; _handler = [h copy]; }
    return self;
}
@end
static UIView *gOverlay = nil;
static dispatch_block_t DMCloseThen(dispatch_block_t b) { return [^{ gOverlay = nil; if (b) b(); } copy]; }
static void DMCloseOverlay(void) { gOverlay = nil; }
static NSArray *gTShown = nil; static int gTPresented = 0;
static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) {
    (void)btn; (void)labelKey; (void)pillKey;
    gTShown = [items copy]; gTPresented++;
    gOverlay = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
}
static BOOL DMTitleTapWithMenuOpenKeep(UIButton *btn, UIView **keptOut) { (void)btn; if (keptOut) *keptOut = nil; return NO; }
static BOOL DMMenuSwitchKeptStill(UIView *kept, UIButton *btn) { (void)kept; (void)btn; return YES; }
static void DMMenuSwitchBegin(void) {} static void DMMenuSwitchEnd(void) {}
static BOOL DMStripReveal(UIView *fg, NSString *menu) { (void)fg; (void)menu; return NO; }

// ---- the app's own menus: its answers (asked by DMAMAsk; what the bar lays out: DMAMTitlesToLay) ----
static char gAMLabelKeys[kMSBDAppMenuSlots], gAMButtonKeys[kMSBDAppMenuSlots], gAMPillKeys[kMSBDAppMenuSlots];
static const void *kAMShownKey = &kAMShownKey;
static NSMutableDictionary<NSString *, NSDictionary *> *gAMSnap;
static NSString *gAMPendingBundle;
static dispatch_block_t gAMPendingOpen;
static NSMutableDictionary<NSString *, NSDictionary *> *gTAnswers;   // (what each app answers when asked)
static int gTAsks = 0;
static void DMAMAsk(NSString *bundle, BOOL force) {
    (void)force;
    if (!gAMOn || !bundle.length) return;   // (as the real one)
    gTAsks++;
    if (gTAnswers[bundle]) gAMSnap[bundle] = gTAnswers[bundle];
    if (gAMPendingOpen && [gAMPendingBundle isEqualToString:bundle]) { dispatch_block_t b = gAMPendingOpen; gAMPendingOpen = nil; gAMPendingBundle = nil; b(); }
}
static void DMAMAskSoon(NSString *bundle, double delay) { (void)bundle; (void)delay; }
static void DMAMRowsPerform(NSString *bundle, uint32_t nonce, uint32_t key) { (void)bundle; (void)nonce; (void)key; }
static BOOL DMAMAddToDockApp(NSString *b) { (void)b; return NO; }
static BOOL MSBDWebAppAddToDockRow(NSString *bundleID, NSDictionary *page, NSString **address, NSString **name) { (void)bundleID; (void)page; (void)address; (void)name; return NO; }
static void MSBDWebAppAddToDockPick(NSString *address, NSString *name) { (void)address; (void)name; }
static NSArray<NSString *> *DMAMTitlesToLay(UIView *fg, NSString *bundle) {   // (the app's titles from its last answer, Edit left out: AppMenus.h DMAMTitles)
    (void)fg;
    NSMutableArray *t = [NSMutableArray array];
    for (NSDictionary *m in gAMSnap[bundle][@"m"]) if (![m[@"t"] isEqualToString:kMSBDAppMenuEdit]) [t addObject:m[@"t"]];
    return bundle.length ? t : @[];
}

// ---- the real code ----
#include "viewrows.inc"    // (Fix View to First Page's rows for a View menu: statusbar/MSBDDesktopNotes.m; none before 309)
#include "opener.inc"      // (DMAMRows, DMAMSlotOf, DMOpenAppOwnMenu: statusbar/MSBDAppMenusHost.x)
// the bar layout's lines from the app's titles to the titles it lays out (statusbar/MSBDBarLayout.x -dm_layoutLogoBody)
static NSArray<NSString *> *TLayoutWant(UIView *fg, NSString *amBundle, BOOL tv, BOOL finderTitles, BOOL desktopView, CGFloat appRight) {
    UIScreen *barTV = tv ? [UIScreen mainScreen] : nil;
#include "layout.inc"
    (void)barTV; (void)finderTitles; (void)desktopView; (void)appRight;
    return amWant;
}

// ---- helpers ----
static uint32_t gTKey = 100;
static NSDictionary *TRow(NSString *t) { return @{ @"t": t, @"x": @(++gTKey), @"e": @YES }; }
static NSDictionary *TAnswer(NSArray *menus) { return @{ @"n": @7, @"p": @42, @"m": menus }; }
static SBApplication *TApp(NSString *b) { SBApplication *a = [SBApplication new]; a.bundleIdentifier = b; return a; }
static NSMutableArray<UIView *> *gTHosts;   // (each copy's host kept: a view does not keep its superview)
static UIView *TBar(BOOL tv) {   // (a copy of the bar with its app titles' buttons)
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 24)];
    if (!gTHosts) gTHosts = [NSMutableArray array];
    [gTHosts addObject:host];
    if (tv) objc_setAssociatedObject(host, kTExtKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *fg = [[UIView alloc] initWithFrame:host.bounds];
    [host addSubview:fg];
    for (int i = 0; i < kMSBDAppMenuSlots; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(100 + 60 * i, 0, 50, 24);
        [fg addSubview:b];
        objc_setAssociatedObject(fg, &gAMButtonKeys[i], b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return fg;
}
static NSString *TJoin(NSArray *a) { return a ? [a componentsJoinedByString:@","] : @"(nil)"; }
static NSString *TMenu(void) {   // the menu shown, as text: rows by title, [x] ticked, --- a divider
    NSMutableArray *o = [NSMutableArray array];
    for (id it in gTShown) {
        if (it == [NSNull null]) [o addObject:@"---"];
        else if ([it isKindOfClass:[DMRow class]]) [o addObject:[NSString stringWithFormat:@"%@%@", ((DMRow *)it).checked ? @"[x] " : @"", ((DMRow *)it).title]];
    }
    return gTShown ? [o componentsJoinedByString:@" | "] : @"(no menu)";
}
// The bar laid out with what is in front (its titles in the slots as laid out: amShown, everything fitting), then the title tapped.
static void TOpen(UIView *fg, NSArray<NSString *> *shown, NSString *title) {
    objc_setAssociatedObject(fg, kAMShownKey, shown, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gTShown = nil; gOverlay = nil; gAMPendingOpen = nil; gAMPendingBundle = nil;
    NSUInteger i = [shown indexOfObject:title];
    if (i == NSNotFound) return;
    DMOpenAppOwnMenu(objc_getAssociatedObject(fg, &gAMButtonKeys[i]));
}
static DMRow *TLastRow(void) { id r = gTShown.lastObject; return [r isKindOfClass:[DMRow class]] ? r : nil; }

int main(void) {
    @autoreleasepool {
        gAMSnap = [NSMutableDictionary dictionary]; gTAnswers = [NSMutableDictionary dictionary];
        NSString *fix = @MSBD_LOCK_FIRST_PAGE_TITLE;
        NSString *kSet = @"com.apple.Preferences", *kNotes = @"com.apple.mobilenotes", *kFmt = @"com.example.formatonly", *kNone = @"com.example.nomenus";
        gTAnswers[kSet] = TAnswer(@[ @{ @"t": kMSBDAppMenuActions, @"r": @[TRow(@"Search")] } ]);   // (Settings: no View of its own)
        gTAnswers[kNotes] = TAnswer(@[ @{ @"t": kMSBDAppMenuFile, @"r": @[TRow(@"New Note")] },
                                       @{ @"t": kMSBDAppMenuView, @"r": @[TRow(@"Show Folders"), @{ @"s": @YES }, TRow(@"Zoom In")] },
                                       @{ @"t": kMSBDAppMenuActions, @"r": @[TRow(@"Pin")] } ]);
        gTAnswers[kFmt] = TAnswer(@[ @{ @"t": kMSBDAppMenuFormat, @"r": @[TRow(@"Bold")] }, @{ @"t": kMSBDAppMenuActions, @"r": @[TRow(@"Go")] } ]);
        gTAnswers[kNone] = TAnswer(@[]);
        for (NSString *b in gTAnswers) gAMSnap[b] = gTAnswers[b];
        UIView *pad = TBar(NO), *tv = TBar(YES);

        // L: the layout -- which titles the bar lays out in the app's slots
        NSArray *w;
        w = TLayoutWant(pad, kSet, NO, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuView, kMSBDAppMenuActions])], [NSString stringWithFormat:@"L1 Settings (no View of its own): View of ours before its Actions, got %@", TJoin(w)]);
        w = TLayoutWant(pad, kNotes, NO, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuFile, kMSBDAppMenuView, kMSBDAppMenuActions])], [NSString stringWithFormat:@"L2 an app with its own View: its titles as they are (one View), got %@", TJoin(w)]);
        w = TLayoutWant(pad, kFmt, NO, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuFormat, kMSBDAppMenuView, kMSBDAppMenuActions])], [NSString stringWithFormat:@"L3 Format but no View: ours after Format, as a Mac's (File, Edit, Format, View), got %@", TJoin(w)]);
        w = TLayoutWant(pad, kNone, NO, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuView])], [NSString stringWithFormat:@"L4 an app with no menus of its own: View of ours, got %@", TJoin(w)]);
        w = TLayoutWant(pad, nil, NO, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuView])], [NSString stringWithFormat:@"L5 no app's titles (Show Apps' Own Menus off, our TextEdit, the Home Screen with Finder off): View of ours, got %@", TJoin(w)]);
        w = TLayoutWant(tv, kSet, YES, NO, NO, 80.0);
        TCheck([w isEqualToArray:(@[kMSBDAppMenuActions])], [NSString stringWithFormat:@"L6 another display's bar: no View of ours (its Home Screen is the iPad's), got %@", TJoin(w)]);
        w = TLayoutWant(pad, nil, NO, YES, NO, 80.0);
        TCheck(w.count == 0, [NSString stringWithFormat:@"L7 our Finder window in front: its own View (the bar's View title), none in the slots, got %@", TJoin(w)]);
        w = TLayoutWant(pad, nil, NO, NO, YES, 80.0);
        TCheck(w.count == 0, [NSString stringWithFormat:@"L8 the desktop in front: its own View (the bar's View title), none in the slots, got %@", TJoin(w)]);
        w = TLayoutWant(pad, kSet, NO, NO, NO, 0.0);
        TCheck(![w containsObject:kMSBDAppMenuView], [NSString stringWithFormat:@"L9 no titles (locked, no room for the app's name): no View, got %@", TJoin(w)]);
        {   // L10: every one of the app's titles but View (the slots' most): View of ours in its place, within the slots
            NSMutableArray *menus = [NSMutableArray array];
            for (NSString *t in MSBDAppMenuOrder()) if (![t isEqualToString:kMSBDAppMenuView] && ![t isEqualToString:kMSBDAppMenuEdit]) [menus addObject:@{ @"t": t, @"r": @[TRow(t)] }];
            gAMSnap[@"com.example.full"] = TAnswer(menus);
            w = TLayoutWant(pad, @"com.example.full", NO, NO, NO, 80.0);
            NSMutableArray *want = [NSMutableArray array];
            for (NSString *t in MSBDAppMenuOrder()) if (![t isEqualToString:kMSBDAppMenuEdit]) [want addObject:t];
            TCheck([w isEqualToArray:want] && w.count <= kMSBDAppMenuSlots, [NSString stringWithFormat:@"L10 all the app's titles but View: View of ours in its place within the %d slots, got %@", kMSBDAppMenuSlots, TJoin(w)]);
        }

        // O: the opener -- what the View menu shows
        gAMOn = YES; gLockFirstPage = NO; gTActive = TApp(kSet);
        [gAMSnap removeObjectForKey:kSet];   // (asked when the title is tapped: the answer opens it)
        int asks = gTAsks;
        TOpen(pad, @[kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuView);
        TCheck(gTAsks == asks + 1, [NSString stringWithFormat:@"O1 Settings' View: the app asked first, as for its other menus (asks %d)", gTAsks - asks]);
        TCheck([TMenu() isEqualToString:fix], [NSString stringWithFormat:@"O1 Settings' View (ours): Fix View to First Page alone, got [%@]", TMenu()]);
        DMRow *r = TLastRow();
        if (r.handler) r.handler();
        TCheck(gTSetCalls == 1 && gTSetTo, [NSString stringWithFormat:@"O2 picking it turns Fix View to First Page on (calls %d)", gTSetCalls]);
        TOpen(pad, @[kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:[@"[x] " stringByAppendingString:fix]], [NSString stringWithFormat:@"O3 on: ticked, got [%@]", TMenu()]);
        r = TLastRow(); if (r.handler) r.handler();
        TCheck(gTSetCalls == 2 && !gTSetTo && !gLockFirstPage, @"O3 picking it again turns it off");
        TOpen(pad, @[kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuActions);
        TCheck([TMenu() isEqualToString:@"Search"], [NSString stringWithFormat:@"O4 the app's other menus as they are, got [%@]", TMenu()]);

        gTActive = TApp(kNotes);
        TOpen(pad, @[kMSBDAppMenuFile, kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:[@"Show Folders | --- | Zoom In | --- | " stringByAppendingString:fix]],
               [NSString stringWithFormat:@"O5 an app's own View: its rows, then a divider and Fix View to First Page at its end, got [%@]", TMenu()]);
        TOpen(pad, @[kMSBDAppMenuFile, kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuFile);
        TCheck([TMenu() isEqualToString:@"New Note"], [NSString stringWithFormat:@"O6 its File as it is, got [%@]", TMenu()]);

        gAMOn = NO; gTActive = TApp(kNotes); asks = gTAsks;
        TOpen(pad, @[kMSBDAppMenuView], kMSBDAppMenuView);
        TCheck(gTPresented > 0 && [TMenu() isEqualToString:fix] && gTAsks == asks, [NSString stringWithFormat:@"O7 Show Apps' Own Menus off: View of ours opens at once, Fix View to First Page alone, nothing asked (asks %d), got [%@]", gTAsks - asks, TMenu()]);
        gAMOn = YES; gTActive = nil; asks = gTAsks;
        TOpen(pad, @[kMSBDAppMenuView], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:fix] && gTAsks == asks, [NSString stringWithFormat:@"O8 no app in front (our TextEdit, the Home Screen with Finder off): View of ours opens at once with Fix View to First Page, got [%@]", TMenu()]);
        gAMOn = NO; gTActive = nil;
        TOpen(pad, @[kMSBDAppMenuView], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:fix], [NSString stringWithFormat:@"O9 both (switch off, nothing in front): the same, got [%@]", TMenu()]);
        gAMOn = YES; gTActive = TApp(kNotes); gTNative = [NSObject new]; asks = gTAsks;
        TOpen(pad, @[kMSBDAppMenuView], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:fix] && gTAsks == asks, [NSString stringWithFormat:@"O11 our own window in front of an app (TextEdit over Notes): View of ours, Fix View to First Page alone, the app behind not asked (asks %d), got [%@]", gTAsks - asks, TMenu()]);
        gTNative = nil;

        gAMOn = YES; gTActive = TApp(kSet); gTTVFront = TApp(kNotes);
        TOpen(tv, @[kMSBDAppMenuFile, kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:@"Show Folders | --- | Zoom In"], [NSString stringWithFormat:@"O10 another display's bar: the app's View as it is, no Fix View to First Page, got [%@]", TMenu()]);
        gTTVFront = nil;
        // O12 (332, review 329 309-F2): another display's bar while that display is in use (its app the active app) and one of our windows is the
        // iPad's active one: still that app's own View, as it is -- never View of ours with nothing in it
        gAMOn = YES; gTActive = TApp(kNotes); gTTVFront = TApp(kNotes); gTOtherBar = NO; gTNative = [NSObject new];
        TOpen(tv, @[kMSBDAppMenuFile, kMSBDAppMenuView, kMSBDAppMenuActions], kMSBDAppMenuView);
        TCheck([TMenu() isEqualToString:@"Show Folders | --- | Zoom In"], [NSString stringWithFormat:@"O12 another display's bar in use, our window active on the iPad: the app's View as it is, got [%@]", TMenu()]);
        gTTVFront = nil; gTOtherBar = YES; gTNative = nil;

        if (gFail == 0) { printf("PASS  test-viewmenuall.m (%d checks)\n", gPass); return 0; }
        fprintf(stderr, "FAIL  test-viewmenuall.m (%d failed, %d passed)\n", gFail, gPass);
        return gFail > 90 ? 90 : gFail;
    }
}
