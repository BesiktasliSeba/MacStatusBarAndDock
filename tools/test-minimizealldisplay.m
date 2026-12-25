// test-minimizealldisplay.m -- Mac test (Mac Catalyst) of Minimize All Windows on the display it was chosen from (1.9.3; found on iPadOS 18 with a TV in
// the 1.8.7 final pass: the iPad at its Home Screen minimized the TV's Tips). DMMinimizeAllWindows took every display's windows (Stage Manager's
// DMSMWindowKeys() is DMSMWindowKeysOn(nil)) and the Window menu's row counted every display's, so the TV's bar took the iPad's windows too. Runs the real
// DMMinimizeAllWindowsOn, DMMinimizeAllRowFor, the lists both read (DMMinimizeAllTaken, DMMinimizeAllZetsuBeside, DMMinimizeAllOurs) and Stage
// Manager's DMSMWindowKeysOn, cut out of statusbar/ by test-minimizealldisplay.sh into mma-real.inc, on stand-ins: a window's display is the screen its
// view is on (DMSnapScreenOf, here a mark on the view or its window), the iPad's own screen is [UIScreen mainScreen], a TV's bar is a bar item
// DMExternalScreenOf answers a TV screen for. Every engine: our Stage Manager, Aerial, Zetsu (as the engine and its windows beside the others),
// MilkyWay4, and our own windows (Finder). The code before the fix (MMA_SRC) runs through a shim that gives its every-display function and its row
// the new names: its checks fail.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static NSMutableArray<NSString *> *gTLog;   // what was minimized, in order: "sm:<key>", "stage:<name>", "mw:<name>", "zetsu:<name>", "native:<name>"
static const void *kTScreenKey = &kTScreenKey, *kTNameKey = &kTNameKey, *kTMinKey = &kTMinKey, *kTBundleKey = &kTBundleKey, *kTCardKey = &kTCardKey;
static UIScreen *gTIPad, *gTTV;
static void TMark(id o, const void *k, id v) { objc_setAssociatedObject(o, k, v, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
static NSString *TName(id o) { return objc_getAssociatedObject(o, kTNameKey) ?: @"?"; }

// a window's display: the screen its view, a view it is in, or its window is on; a view on none: the iPad's (as DMSnapScreenOf falls back to the
// main screen)
static UIScreen *DMSnapScreenOf(UIView *v) {
    UIScreen *s = nil;
    for (UIView *x = v; x && !s; x = x.superview) s = objc_getAssociatedObject(x, kTScreenKey);
    if (!s && v.window) s = objc_getAssociatedObject(v.window, kTScreenKey);
    return s ?: gTIPad;
}
static UIScreen *DMExternalScreenOf(UIView *v) { UIScreen *s = v ? objc_getAssociatedObject(v, kTScreenKey) : nil; return s == gTIPad ? nil : s; }

// MilkyWay4: its windows on its layer
@interface AXWindowView : UIView
@end
@implementation AXWindowView
@end
@interface AXPassthroughWindow : UIWindow
@end
static AXPassthroughWindow *gTLayer;
@implementation AXPassthroughWindow
+ (instancetype)sharedInstance { return gTLayer; }
@end

// a display's switcher window, as a window card sees it (card.window): a plain view here, shown unless hidden (a UIWindow needs a scene to be shown)
@interface TCard : UIView
@property (nonatomic, strong) UIView *host;
@end
@implementation TCard
- (UIWindow *)window { return (UIWindow *)self.host; }
@end

// Zetsu: its windows (UIWindows) with their app controller's own minimize
@interface TZetsuApp : NSObject
@property (nonatomic, weak) UIWindow *win;
- (void)MinibtnEvent;
@end
@implementation TZetsuApp
- (void)MinibtnEvent { [gTLog addObject:[@"zetsu:" stringByAppendingString:TName(self.win)]]; }
@end
@interface TZetsuWindow : UIWindow
@property (nonatomic, strong) TZetsuApp *ZetsuApp;
@end
@implementation TZetsuWindow
@end

// our own windows (Finder, TextEdit)
@interface DMNativeWindow : UIView
@property (nonatomic, assign) BOOL dm_wasMinimized;   // (minimized, or on its way there)
- (void)minimize;
@end
@implementation DMNativeWindow
- (void)minimize { [gTLog addObject:[@"native:" stringByAppendingString:TName(self)]]; }
@end
static NSMutableArray<DMNativeWindow *> *gNativeWindows;

// Stage Manager: our title bars on the window cards
@interface DMSMTitleBar : UIView
@property (nonatomic, strong) UIView *card;
@end
@implementation DMSMTitleBar
@end
static NSHashTable *gSMBars;
static NSString *DMSMCardKey(UIView *card) { return objc_getAssociatedObject(card, kTCardKey); }
static BOOL DMSMCardIsFullSize(UIView *card) { return [objc_getAssociatedObject(card, kTMinKey) boolValue]; }   // (here: a full-screen app's card)
static BOOL DMSMWindowAction(NSString *key, NSString *name) { [gTLog addObject:[NSString stringWithFormat:@"sm:%@%@", key, [name isEqualToString:@"removeFromSet"] ? @"" : name]]; return YES; }

// the engines
static BOOL gTSM;
static BOOL DMSMEngine(void) { return gTSM; }
static int gTEngine;
static int DMActiveEngine(void) { return gTEngine; }
static NSMutableArray<UIView *> *gTStages;
static NSArray<UIView *> *DMAerialStages(void) { return gTStages; }
static NSMutableArray<UIWindow *> *gTZetsu;
static NSArray<UIWindow *> *DMZetsuWindows(void) { return gTZetsu; }
static BOOL DMStageMinimized(UIView *stage) { return [objc_getAssociatedObject(stage, kTMinKey) boolValue]; }
static NSString *DMStageBundle(UIView *stage) { return objc_getAssociatedObject(stage, kTBundleKey); }
static void DMMinimizeStage(UIView *stage) { [gTLog addObject:[@"stage:" stringByAppendingString:TName(stage)]]; }
static void DMMinimizeWindow(UIView *window) { [gTLog addObject:[@"mw:" stringByAppendingString:TName(window)]]; }

// the menu's row
@interface DMRow : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) BOOL rowEnabled;
@property (nonatomic, copy) dispatch_block_t handler;
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler;
@end
@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    if ((self = [super init])) { _title = [title copy]; _rowEnabled = enabled; _handler = [handler copy]; }
    return self;
}
@end
static dispatch_block_t DMCloseThen(dispatch_block_t action) { return action; }   // (the menu closes first, then the row's action)

static NSArray<NSString *> *DMSMWindowKeysOn(UIScreen *screen);
static NSArray<NSString *> *DMSMWindowKeys(void);
static NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen);
// the Recent Windows Strip: what a burst is given (every window this takes, back to front), and that it is ended
static NSString *gTBurst; static int gTBurstsOpen;
static void DMGenieRests(double seconds) { }   // (the Genie Effect rests for a burst: tools/test-genieview.sh)
static NSArray<UIView *> *DMRStripBurstBeginForViews(NSArray<UIView *> *taking) {
    NSMutableArray *n = [NSMutableArray array]; for (UIView *v in taking) [n addObject:TName(v)];
    gTBurst = [n componentsJoinedByString:@","]; gTBurstsOpen++;
    return taking;
}
static NSArray<UIView *> *DMRStripBurstBegin(void) { gTBurstsOpen++; return nil; }   // (the code before the fix: its own list)
static void DMRStripBurstEnd(NSArray<UIView *> *burst) { (void)burst; gTBurstsOpen--; }

// Stage Manager's minimizes go a moment apart on the main queue (dispatch_after): kept here and run in the order asked, at once (Settle)
static NSMutableArray<dispatch_block_t> *gTLater;
static void TDispatchAfter(dispatch_time_t when, dispatch_queue_t queue, dispatch_block_t block) { (void)when; (void)queue; [gTLater addObject:[block copy]]; }
#define dispatch_after TDispatchAfter
#include "mma-real.inc"
#undef dispatch_after

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void Settle(void) { while (gTLater.count) { dispatch_block_t b = gTLater.firstObject; [gTLater removeObjectAtIndex:0]; b(); } }   // (Stage Manager's, 0.15 s apart there)
static NSString *Done(void) { return [[gTLog sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","]; }

// the scene: an iPad window and a TV window (their screens), every list empty, the engine set
static UIView *gTIPadWin, *gTTVWin;   // (each display's windows are in its own; hidden: that display shows none of them)
static UIView *gTIPadBarItem, *gTTVBarItem;
static void Setup(int engine, BOOL sm) {
    gTLog = [NSMutableArray array]; gTLater = [NSMutableArray array]; gTBurst = nil;
    gTSM = sm; gTEngine = engine;
    gTStages = [NSMutableArray array]; gTZetsu = [NSMutableArray array]; gNativeWindows = [NSMutableArray array];
    gSMBars = [NSHashTable weakObjectsHashTable];
    gTIPadWin = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; TMark(gTIPadWin, kTScreenKey, gTIPad);
    gTTVWin = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1920, 1080)]; TMark(gTTVWin, kTScreenKey, gTTV);
    gTLayer = [[AXPassthroughWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)]; TMark(gTLayer, kTScreenKey, gTIPad);
    gTIPadBarItem = [UIView new]; TMark(gTIPadBarItem, kTScreenKey, gTIPad);
    gTTVBarItem = [UIView new]; TMark(gTTVBarItem, kTScreenKey, gTTV);
}
static NSMutableArray *gTKeep;   // (the title bars: the bars' table holds them weakly, as SpringBoard's views hold ours)
static UIView *Card(NSString *key, UIView *on) {   // a Stage Manager window: its card on that display's switcher window, our title bar on it
    TCard *card = [[TCard alloc] initWithFrame:CGRectMake(10, 10, 400, 300)]; card.host = on;
    TMark(card, kTCardKey, key);
    DMSMTitleBar *bar = [DMSMTitleBar new]; bar.card = card; [gTKeep addObject:bar]; [gSMBars addObject:bar];
    return card;
}
static UIView *Stage(NSString *name, NSString *bundle, UIScreen *on) {   // an Aerial or Zetsu-engine window (DMAerialStages)
    UIView *s = [[UIView alloc] initWithFrame:CGRectMake(10, 10, 400, 300)];
    TMark(s, kTNameKey, name); TMark(s, kTBundleKey, bundle); TMark(s, kTScreenKey, on);
    [gTStages addObject:s];
    return s;
}
static AXWindowView *MWWin(NSString *name) {
    AXWindowView *v = [[AXWindowView alloc] initWithFrame:CGRectMake(10, 10, 400, 300)]; TMark(v, kTNameKey, name); [gTLayer addSubview:v];
    return v;
}
static TZetsuWindow *ZWin(NSString *name, UIScreen *on) {
    TZetsuWindow *w = [[TZetsuWindow alloc] initWithFrame:CGRectMake(10, 10, 400, 300)]; TMark(w, kTNameKey, name); TMark(w, kTScreenKey, on);
    w.ZetsuApp = [TZetsuApp new]; w.ZetsuApp.win = w; [gTZetsu addObject:w];
    return w;
}
static DMNativeWindow *Native(NSString *name, UIView *on) {
    DMNativeWindow *w = [[DMNativeWindow alloc] initWithFrame:CGRectMake(10, 10, 400, 300)]; TMark(w, kTNameKey, name); [on addSubview:w]; [gNativeWindows addObject:w];
    return w;
}
static NSString *Row(UIView *barItem, BOOL *enabled) {   // the Window menu's row on that bar: is it enabled, and what its press minimizes
    gTLog = [NSMutableArray array];
    DMRow *r = DMMinimizeAllRowFor(barItem);
    if (enabled) *enabled = r.rowEnabled && [r.title isEqualToString:@"Minimize All Windows"];
    if (r.handler) r.handler();
    Settle();
    return Done();
}
static NSUInteger gTTook;   // (what DMMinimizeAllWindowsOn answered)
static NSString *On(UIScreen *s) { gTLog = [NSMutableArray array]; gTTook = DMMinimizeAllWindowsOn(s); Settle(); return Done(); }

int main(void) {
    @autoreleasepool {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        gTIPad = [UIScreen mainScreen];
#pragma clang diagnostic pop
        gTTV = (UIScreen *)[NSObject new];   // (another display: only compared, never asked anything)
        gTKeep = [NSMutableArray array];
        BOOL en = NO;
        NSString *got;

        // ---- our Stage Manager engine: the iPad's desktop and the TV's
        Setup(0, YES); Card(@"notes", gTIPadWin); Card(@"maps", gTIPadWin); Card(@"tips", gTTVWin);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"sm:maps,sm:notes"], [NSString stringWithFormat:@"Stage Manager, the iPad's Window menu: its two windows minimized, the TV's Tips stays (got %@)", got]);
        Setup(0, YES); Card(@"notes", gTIPadWin); Card(@"maps", gTIPadWin); Card(@"tips", gTTVWin);
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"sm:tips"], [NSString stringWithFormat:@"Stage Manager, the TV's Window menu: the TV's Tips minimized, the iPad's windows stay (got %@)", got]);
        // the reported case: the iPad at its Home Screen (its stage hidden: its cards' switcher window is), the TV showing Tips
        Setup(0, YES); Card(@"notes", gTIPadWin); gTIPadWin.hidden = YES; Card(@"tips", gTTVWin);
        got = Row(gTIPadBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"Stage Manager, the iPad at its Home Screen, the TV showing Tips: the iPad's row greyed and it minimizes nothing (enabled %d, got %@)", en, got]);
        Setup(0, YES); Card(@"notes", gTIPadWin); Card(@"tips", gTTVWin); { UIView *c = Card(@"tv-fullscreen", gTTVWin); TMark(c, kTMinKey, @YES); }
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"sm:tips"], [NSString stringWithFormat:@"Stage Manager, the TV's row: a full-screen app's card is no window (as before) (got %@)", got]);
        Setup(0, YES); Card(@"notes", gTIPadWin);
        got = Row(gTTVBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"Stage Manager, the TV showing no window: the TV's row greyed, nothing minimized (enabled %d, got %@)", en, got]);
        Setup(0, YES); Card(@"notes", gTIPadWin); Card(@"maps", gTIPadWin); Card(@"tips", gTTVWin);
        got = On(nil);
        Check([got isEqualToString:@"sm:maps,sm:notes,sm:tips"], [NSString stringWithFormat:@"Stage Manager, every display (nil, Spotlight's Show Desktop): every window (as before) (got %@)", got]);
        Setup(0, YES); Card(@"notes", gTIPadWin); Card(@"tips", gTTVWin);
        got = On(gTIPad);
        Check(gTTook == 1 && [got isEqualToString:@"sm:notes"], [NSString stringWithFormat:@"Stage Manager: it answers how many it took there (1; the engine notice opens Settings a moment later then) (%lu, got %@)", (unsigned long)gTTook, got]);
        Setup(0, YES); Card(@"tips", gTTVWin);
        got = On(gTIPad);
        Check(gTTook == 0 && got.length == 0, [NSString stringWithFormat:@"... none with the TV's Tips alone (%lu, got %@)", (unsigned long)gTTook, got]);

        // ---- our own windows (Finder) are on the iPad: the TV's row leaves them
        Setup(0, YES); Native(@"finder", gTIPadWin); Card(@"tips", gTTVWin);
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"sm:tips"], [NSString stringWithFormat:@"our Finder window on the iPad: the TV's row leaves it (got %@)", got]);
        Setup(0, YES); Native(@"finder", gTIPadWin); Card(@"tips", gTTVWin);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"native:finder"], [NSString stringWithFormat:@"our Finder window on the iPad: the iPad's row takes it, not the TV's Tips (got %@)", got]);
        Setup(0, YES); { DMNativeWindow *f = Native(@"finder", gTIPadWin); f.hidden = YES; }
        got = Row(gTIPadBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"our Finder window minimized already: the iPad's row greyed (as before) (enabled %d, got %@)", en, got]);
        Setup(0, YES); { DMNativeWindow *f = Native(@"finder", gTIPadWin); f.dm_wasMinimized = YES; }
        got = Row(gTIPadBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"... still on its way into the Dock: not asked again (enabled %d, got %@)", en, got]);
        Setup(0, YES); Native(@"finder", gTIPadWin); Native(@"tv-finder", gTTVWin);
        got = On(nil);
        Check(gTTook == 2 && [got isEqualToString:@"native:finder,native:tv-finder"], [NSString stringWithFormat:@"our windows on two displays, every display (nil): both (%lu, got %@)", (unsigned long)gTTook, got]);
        Setup(0, YES); Native(@"finder", gTIPadWin); Native(@"tv-finder", gTTVWin);
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"native:tv-finder"], [NSString stringWithFormat:@"... and the TV's row takes only the TV's (got %@)", got]);

        // ---- Aerial: its windows are the iPad's (views in the iPad's scene)
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); Stage(@"maps", @"com.apple.Maps", gTIPad);
        got = Row(gTTVBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"Aerial, the TV's Window menu: greyed, the iPad's windows stay (enabled %d, got %@)", en, got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); Stage(@"maps", @"com.apple.Maps", gTIPad);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"stage:maps,stage:notes"], [NSString stringWithFormat:@"Aerial, the iPad's Window menu: its windows minimized (as before) (got %@)", got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); Stage(@"tv-one", @"com.apple.tips", gTTV);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"stage:notes"], [NSString stringWithFormat:@"Aerial, a window on another display (by its view): not the iPad's row's (got %@)", got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); Stage(@"tv-one", @"com.apple.tips", gTTV);
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"stage:tv-one"], [NSString stringWithFormat:@"Aerial, ... and the other display's row takes it alone (got %@)", got]);
        Setup(2, NO); { UIView *s = Stage(@"notes", @"com.apple.mobilenotes", gTIPad); TMark(s, kTMinKey, @YES); } Stage(@"nobundle", @"", gTIPad);
        got = On(gTIPad);
        Check(got.length == 0, [NSString stringWithFormat:@"Aerial: a minimized stage and one with no app skipped (as before) (got %@)", got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); ZWin(@"zetsu-calc", gTIPad);
        got = On(gTTV);
        Check(gTTook == 0 && got.length == 0, [NSString stringWithFormat:@"Aerial with a Zetsu window beside it: none of them the TV's (%lu, got %@)", (unsigned long)gTTook, got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); Stage(@"tv-one", @"com.apple.tips", gTTV); Stage(@"maps", @"com.apple.Maps", gTIPad); ZWin(@"zetsu-calc", gTIPad);
        got = On(gTIPad);
        Check(gTTook == 3 && [gTBurst isEqualToString:@"notes,maps"] && gTBurstsOpen == 0, [NSString stringWithFormat:@"... the Recent Windows Strip's burst: the windows it takes there and no others, back to front, ended once (burst %@, open %d, took %lu)", gTBurst, gTBurstsOpen, (unsigned long)gTTook]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); ZWin(@"zetsu-calc", gTIPad);
        got = Row(gTTVBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"Aerial + a Zetsu window, the TV's row: greyed, nothing minimized (enabled %d, got %@)", en, got]);
        Setup(2, NO); Stage(@"notes", @"com.apple.mobilenotes", gTIPad); ZWin(@"zetsu-calc", gTIPad);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"stage:notes,zetsu:zetsu-calc"], [NSString stringWithFormat:@"Aerial + a Zetsu window, the iPad's row: both (as before) (got %@)", got]);

        // ---- Zetsu as the engine (its windows are DMAerialStages' list)
        Setup(3, NO); Stage(@"zcalc", @"com.apple.calculator", gTIPad); Stage(@"zfiles", @"com.apple.DocumentsApp", gTIPad);
        got = Row(gTTVBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"Zetsu, the TV's Window menu (TrollPad's TV bar on 16): greyed, the iPad's windows stay (enabled %d, got %@)", en, got]);
        Setup(3, NO); Stage(@"zcalc", @"com.apple.calculator", gTIPad); Stage(@"zfiles", @"com.apple.DocumentsApp", gTIPad);
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"stage:zcalc,stage:zfiles"], [NSString stringWithFormat:@"Zetsu, the iPad's Window menu: its windows minimized (as before) (got %@)", got]);
        Setup(3, NO); Stage(@"zcalc", @"com.apple.calculator", gTIPad); Stage(@"ztv", @"com.apple.tips", gTTV);
        got = Row(gTTVBarItem, &en);
        Check(en && [got isEqualToString:@"stage:ztv"], [NSString stringWithFormat:@"Zetsu, a window on another display: that display's row takes it alone (got %@)", got]);

        // ---- MilkyWay4 (iPadOS 15: a TV mirrors, so its windows are the iPad's)
        Setup(1, NO); MWWin(@"mw-notes"); MWWin(@"mw-maps");
        got = Row(gTTVBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"MilkyWay4, another display's row: greyed, the iPad's windows stay (enabled %d, got %@)", en, got]);
        Setup(1, NO); MWWin(@"mw-notes"); MWWin(@"mw-maps");
        got = Row(gTIPadBarItem, &en);
        Check(en && [got isEqualToString:@"mw:mw-maps,mw:mw-notes"], [NSString stringWithFormat:@"MilkyWay4, the iPad's Window menu: its windows minimized (as before) (got %@)", got]);
        Setup(1, NO); MWWin(@"mw-notes"); { AXWindowView *v = MWWin(@"mw-tv"); TMark(v, kTScreenKey, gTTV); }
        got = On(gTTV);
        Check(gTTook == 1 && [got isEqualToString:@"mw:mw-tv"], [NSString stringWithFormat:@"MilkyWay4: by the display each window's view is on (%lu, got %@)", (unsigned long)gTTook, got]);
        Setup(1, NO); MWWin(@"mw-notes"); { AXWindowView *v = MWWin(@"mw-away"); objc_setAssociatedObject(v, kMSWAwayKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); v = MWWin(@"mw-closing"); objc_setAssociatedObject(v, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        got = On(gTIPad);
        Check(gTTook == 1 && [got isEqualToString:@"mw:mw-notes"], [NSString stringWithFormat:@"MilkyWay4: a window on another desktop and one on its way out are not taken (the row did not count them) (%lu, got %@)", (unsigned long)gTTook, got]);
        Setup(1, NO); { AXWindowView *v = MWWin(@"mw-min"); objc_setAssociatedObject(v, kMinimizedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        got = Row(gTIPadBarItem, &en);
        Check(!en && got.length == 0, [NSString stringWithFormat:@"MilkyWay4: its window minimized already: the row greyed (enabled %d, got %@)", en, got]);
        Setup(1, NO); MWWin(@"mw-notes"); { AXWindowView *v = MWWin(@"mw-tv"); TMark(v, kTScreenKey, gTTV); }
        got = On(gTIPad);
        Check([got isEqualToString:@"mw:mw-notes"], [NSString stringWithFormat:@"MilkyWay4, the iPad's: its own window only (got %@)", got]);
        Setup(1, NO); MWWin(@"mw-notes"); ZWin(@"zetsu-tv", gTTV);
        got = On(gTIPad);
        Check([got isEqualToString:@"mw:mw-notes"], [NSString stringWithFormat:@"MilkyWay4 + a Zetsu window on another display: the iPad's leaves it (got %@)", got]);
        Setup(1, NO); MWWin(@"mw-notes"); ZWin(@"zetsu-tv", gTTV);
        got = On(nil);
        Check([got isEqualToString:@"mw:mw-notes,zetsu:zetsu-tv"], [NSString stringWithFormat:@"every display (nil): both (as before) (got %@)", got]);
    }
    printf("%d checks, %d failed\n", gChecks, gFails);
    return gFails;
}
