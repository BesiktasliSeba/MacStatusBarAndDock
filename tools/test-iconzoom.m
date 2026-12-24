// Mac test of "a window grows out of its icon after a reload of the icons" (statusbar/MSBDIconZoom.m, the very file), built by test-iconzoom.sh.
// The stand-ins do what was read on iPadOS 15.6.1 to 18.5: the icon model (-reloadIcons: the notification, every icon object thrown away, new ones
// made; -layout: the lists filled with the model's objects), the Dock's two lists, a folder and a page, which know an icon only as the very object they
// hold, the icon manager (one place asked for an icon's view; the Dock's places it asks the Dock) and the App Switcher's lookup in its three ways: the
// model's icon for the app (or for the name of the icon that was tapped), then one place after the other (the one it was opened from first; no place at all
// for Command-Tab, Spotlight, Finder and a window brought back), then the first icon anywhere (the Dock first), then by the app, in folders and pages only.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static int gBad = 0, gRun = 0;
#define CHECK(ok, ...) do { gRun++; if (!(ok)) { gBad++; printf("FAIL  %s\n", [[NSString stringWithFormat:__VA_ARGS__] UTF8String]); } } while (0)

// The hook call, as the package's hook library does it: a class that only inherits the method gets its own.
void MSHookMessageEx(Class c, SEL sel, IMP hook, IMP *old) {
    Method m = class_getInstanceMethod(c, sel);
    if (old) *old = method_getImplementation(m);
    if (!class_addMethod(c, sel, hook, method_getTypeEncoding(m))) method_setImplementation(class_getInstanceMethod(c, sel), hook);
}

@interface Icon : NSObject
@property (nonatomic, copy) NSString *leafIdentifier;
@property (nonatomic, copy) NSString *app;   // (an app's second icon has a name of its own)
@property (nonatomic) int tag;
@end
@implementation Icon
@end
static NSHashTable *gAlive;   // (every icon object there is)
static Icon *NewIcon(NSString *k) { Icon *i = [Icon new]; i.leafIdentifier = k; i.app = k; [gAlive addObject:i]; return i; }

@interface List : NSObject   // (an icon list with its views: one per icon it holds)
@property (nonatomic, strong) NSMutableArray<Icon *> *icons;
@property (nonatomic, copy) NSString *name;
@property (nonatomic) BOOL shown;
@end
@implementation List
- (NSString *)viewForIcon:(Icon *)icon { return self.shown && icon && [self.icons indexOfObjectIdenticalTo:icon] != NSNotFound ? [NSString stringWithFormat:icon.tag ? @"%@/%@ %d" : @"%@/%@", self.name, icon.leafIdentifier, icon.tag] : nil; }
@end

@interface SBHIconModel : NSObject
@property (nonatomic, strong) NSMutableDictionary<NSString *, Icon *> *map;
@property (nonatomic, strong) NSArray<NSString *> *apps;
@property (nonatomic, strong) NSArray<List *> *lists;
- (void)reloadIcons;
- (void)layout;
- (NSSet *)leafIcons;
@end
@implementation SBHIconModel
- (NSSet *)leafIcons { return [NSSet setWithArray:self.map.allValues ?: @[]]; }
- (id)leafIconForIdentifier:(NSString *)k { return self.map[k]; }
- (void)reloadIcons {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SBIconModelWillReloadIconsNotification" object:self userInfo:nil];
    @autoreleasepool { self.map = [NSMutableDictionary dictionary]; for (NSString *a in self.apps) self.map[a] = NewIcon(a); }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SBIconModelDidReloadIconsNotification" object:self userInfo:nil];
}
- (void)layout {   // (the saved layout: it alone knows an app's second icon)
    for (List *l in self.lists) for (NSUInteger i = 0; i < l.icons.count; i++) {
        Icon *was = l.icons[i], *n = self.map[was.leafIdentifier];
        if (!n && ![was.app isEqualToString:was.leafIdentifier] && self.map[was.app]) { n = NewIcon(was.leafIdentifier); n.app = was.app; self.map[n.leafIdentifier] = n; }
        if (n) l.icons[i] = n;
    }
}
@end
@interface SBIconModel : SBHIconModel
@end
@implementation SBIconModel
@end

@interface Item : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier, *tapped;   // (tapped: the name of the icon it was opened with)
@end
@implementation Item
@end
// A view knows its window, the window its scene, the scene the screen's orientation; the App Switcher's context has the from- and the to-state.
@interface Scene : NSObject
@property (nonatomic) long interfaceOrientation;
@end
@implementation Scene
@end
@interface State : Scene
@end
@implementation State
@end
@interface Win : NSObject
@property (nonatomic, strong) Scene *windowScene;
@end
@implementation Win
@end
@interface View : NSObject
@property (nonatomic, strong) Win *window;
@property (nonatomic, copy) NSString *what;
@end
@implementation View
@end
@interface Context : NSObject
@property (nonatomic, strong) State *transitioningFromLayoutState, *transitioningToLayoutState;
@end
@implementation Context
@end
@interface App : NSObject
@property (nonatomic, getter=isHidden) BOOL hidden;
@end
@implementation App
@end
static App *gApp; static Win *gWin; static Context *gContext;
@interface SBApplicationController : NSObject
@end
@implementation SBApplicationController
+ (id)sharedInstance { static id me; if (!me) me = [self new]; return me; }
- (App *)applicationWithBundleIdentifier:(NSString *)b { return gApp; }
@end
static SBIconModel *gModel;
static int gAsked = 0, gThrow = 0;   // (places asked by the lookup itself)
static NSArray<NSString *> *gPlaces;   // (the lookup's places, in its order)
static BOOL gOtherDisplay = NO;        // (another display's lookup: its Dock is asked, not the manager)
static View *ViewIn(NSString *place, Icon *icon) {
    for (List *l in gModel.lists) { NSString *v = [l.name isEqualToString:place] ? [l viewForIcon:icon] : nil; if (v) { View *w = [View new]; w.what = v; w.window = gWin; return w; } }
    return nil;
}
@interface SBFloatingDockViewController : NSObject
@end
@implementation SBFloatingDockViewController
- (NSString *)userIconLocation { return @"dock"; }
@end
@interface SBHIconManager : NSObject
@end
@implementation SBHIconManager
@end
static SBFloatingDockViewController *gDock; static SBHIconManager *gManager;
static id StandInDock(id me, SEL _cmd, Icon *icon, NSString *place) { return ViewIn(place, icon); }
static id StandInManager(id me, SEL _cmd, Icon *icon, NSString *place, NSUInteger options) {
    return [place isEqualToString:@"dock"] || [place isEqualToString:@"recents"] ? ((id (*)(id, SEL, id, id))objc_msgSend)(gDock, sel_registerName("iconViewForIcon:location:"), icon, place) : ViewIn(place, icon);
}
static id StandInDockAny(id me, SEL _cmd, Icon *icon) {   // (as read: a set's order, which has the recents first)
    for (NSString *place in @[@"recents", @"dock"]) { id v = ((id (*)(id, SEL, id, id))objc_msgSend)(me, sel_registerName("iconViewForIcon:location:"), icon, place); if (v) return v; }
    return nil;
}
static id StandInPlacesFor(id me, SEL _cmd, long source) { return gPlaces; }
static id StandInDockFirst(id me, SEL _cmd, Icon *icon, NSUInteger options) { return ViewIn(@"dock", icon) ?: ViewIn(@"recents", icon); }
static id StandInManagerFirst(id me, SEL _cmd, Icon *icon, NSUInteger options) {
    return ((id (*)(id, SEL, id, NSUInteger))objc_msgSend)(gDock, sel_registerName("firstIconViewForIcon:options:"), icon, options) ?: ViewIn(@"dockfolder", icon) ?: ViewIn(@"page", icon);
}
static View *ByApp(NSString *app) {   // (never the Dock; the lookup asks so for apps only, not for a web clip)
    for (List *l in gModel.lists) if ([l.name isEqualToString:@"dockfolder"] || [l.name isEqualToString:@"page"]) for (Icon *i in l.icons) if ([i.app isEqualToString:app]) return ViewIn(l.name, i);
    return nil;
}
@interface SBFluidSwitcherViewController : NSObject
@end
@implementation SBFluidSwitcherViewController
- (Context *)layoutContext { return gContext; }
@end
static id StandInLookup(id me, SEL _cmd, Item *item, BOOL *visible) {   // (iPadOS's own steps: no icon -- nothing is written; else place after place)
    Icon *icon = [gModel leafIconForIdentifier:item.tapped ?: item.bundleIdentifier];
    if (gThrow) [NSException raise:@"standin" format:@"a lookup that raises"];
    if (!icon) return nil;
    View *v = nil;
    NSArray *places = ((id (*)(id, SEL, long))objc_msgSend)(me, sel_registerName("_iconLocationsForActivationSource:"), 1);
    if (gOtherDisplay) { v = ((id (*)(id, SEL, id))objc_msgSend)(gDock, sel_registerName("firstIconViewForIcon:"), icon); if (visible) *visible = v.window != nil; return v; }   // (no place is named)
    for (NSString *place in places) {
        gAsked++;
        v = ((id (*)(id, SEL, id, id, NSUInteger))objc_msgSend)(gManager, sel_registerName("iconViewForIcon:location:options:"), icon, place, 0xbf);
        if (v) break;
    }
    v = v ?: ((id (*)(id, SEL, id, NSUInteger))objc_msgSend)(gManager, sel_registerName("firstIconViewForIcon:options:"), icon, 0xbf) ?: ([icon.app hasPrefix:@"web"] ? nil : ByApp(icon.app));
    BOOL seen = v ? v.window != nil : YES;   // (as read: no view, and "seen" stays as the launch's settings have it)
    if ([v.what hasPrefix:@"dock/"] || [v.what hasPrefix:@"recents/"]) seen = seen && gContext.transitioningFromLayoutState.interfaceOrientation == gContext.transitioningToLayoutState.interfaceOrientation;
    if (visible) *visible = seen && !gApp.hidden;
    return v;
}

#include "../statusbar/MSBDIconZoom.m"
void MSBDCoreLogWrite(NSString *line) { (void)line; }

static SBFluidSwitcherViewController *gSwitcher;
static BOOL gSeen;
static NSString *AskFrom(NSString *app, NSString *tapped) {   // (a turn of the run loop each: its pool goes)
    NSString *v = nil;
    @autoreleasepool {
        Item *i = [Item new]; i.bundleIdentifier = app; i.tapped = tapped; BOOL vis = NO; gAsked = 0;
        v = ((View *(*)(id, SEL, id, BOOL *))objc_msgSend)(gSwitcher, sel_registerName("_iconViewForDisplayItem:isVisible:"), i, &vis).what;
        gSeen = vis;
    }
    return v;
}
static NSString *Ask(NSString *app) { return AskFrom(app, nil); }
static List *NewList(NSString *name, NSArray<NSString *> *apps) {
    List *l = [List new]; l.name = name; l.shown = YES; l.icons = [NSMutableArray array];
    for (NSString *a in apps) [l.icons addObject:gModel.map[a]];
    return l;
}
static BOOL Seen(NSString *app) { return Ask(app) && gSeen; }
static void Transition(long from, long to, long screen) {   // (a new transition: its states are new objects)
    gContext = [Context new]; gContext.transitioningFromLayoutState = [State new]; gContext.transitioningToLayoutState = [State new];
    gContext.transitioningFromLayoutState.interfaceOrientation = from; gContext.transitioningToLayoutState.interfaceOrientation = to; gWin.windowScene.interfaceOrientation = screen;
}
static BOOL OwnAnswer(NSString *app) {   // (anybody else asks: a place knows only the very object it holds)
    @autoreleasepool { return ((id (*)(id, SEL, id, id, NSUInteger))objc_msgSend)(gManager, sel_registerName("iconViewForIcon:location:options:"), gModel.map[app], @"dock", 0) == nil
        && ((id (*)(id, SEL, id, NSUInteger))objc_msgSend)(gManager, sel_registerName("firstIconViewForIcon:options:"), gModel.map[app], 0xbf) == nil; }
}
static void Reload(BOOL layout) { @autoreleasepool { [gModel reloadIcons]; if (layout) [gModel layout]; } }
static NSUInteger Alive(void) { @autoreleasepool { return gAlive.allObjects.count; } }

int main(int argc, char **argv) { @autoreleasepool {
    gAlive = [NSHashTable weakObjectsHashTable];
    class_addMethod(objc_getClass("SBHIconManager"), sel_registerName("iconViewForIcon:location:options:"), (IMP)StandInManager, "@40@0:8@16@24Q32");
    class_addMethod(objc_getClass("SBFloatingDockViewController"), sel_registerName("iconViewForIcon:location:"), (IMP)StandInDock, "@32@0:8@16@24");
    BOOL without = argc > 1;   // (an iPadOS whose further ways are not as read: the way with places stays repaired)
    class_addMethod(objc_getClass("SBHIconManager"), sel_registerName("firstIconViewForIcon:options:"), (IMP)StandInManagerFirst, without ? "@32@0:8@16@24" : "@32@0:8@16Q24");
    class_addMethod(objc_getClass("SBFloatingDockViewController"), sel_registerName("firstIconViewForIcon:options:"), (IMP)StandInDockFirst, without ? "@32@0:8@16@24" : "@32@0:8@16Q24");
    class_addMethod(objc_getClass("SBFloatingDockViewController"), sel_registerName("firstIconViewForIcon:"), (IMP)StandInDockAny, without ? "@24@0:8q16" : "@24@0:8@16");
    class_addMethod(objc_getClass("SBFluidSwitcherViewController"), sel_registerName("_iconLocationsForActivationSource:"), (IMP)StandInPlacesFor, without ? "@24@0:8@16" : "@24@0:8q16");
    class_addMethod(objc_getClass("SBFluidSwitcherViewController"), sel_registerName("_iconViewForDisplayItem:isVisible:"), (IMP)StandInLookup, "@32@0:8@16^B24");
    MSBDIconZoomInit(); MSBDIconZoomInit();   // (once, however often it is asked)
    gSwitcher = [SBFluidSwitcherViewController new]; gDock = [SBFloatingDockViewController new]; gManager = [SBHIconManager new];
    gPlaces = @[@"dock", @"recents", @"dockfolder", @"page"];
    gModel = [SBIconModel new];
    gApp = [App new]; gWin = [Win new]; gWin.windowScene = [Scene new]; Transition(1, 1, 1);
    gModel.apps = @[@"mail", @"tips", @"notes", @"maps", @"clock", @"stocks", @"webclip", @"away"];

    // 1. the start as iPadOS does it: load, then the lists
    Reload(NO);
    List *dock, *recents, *folder, *page;
    @autoreleasepool { dock = NewList(@"dock", @[@"mail", @"tips"]), recents = NewList(@"recents", @[@"notes"]), folder = NewList(@"dockfolder", @[@"maps"]), page = NewList(@"page", @[@"clock", @"stocks", @"webclip"]); }
    gModel.lists = @[dock, recents, folder, page];
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"1 the start: %@", Ask(@"tips"));
    CHECK(!Ask(@"away"), @"1 an app with no icon on screen: no view");
    CHECK(!gIZEarlier, @"1 nothing is noted at the start");

    // 2. SnowBoard's reload: new objects, the lists keep the old ones
    Reload(NO);
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"2 the Dock's own part: %@", Ask(@"tips"));
    CHECK([Ask(@"notes") isEqual:@"recents/notes"], @"2 the Dock's recents: %@", Ask(@"notes"));
    CHECK([Ask(@"maps") isEqual:@"dockfolder/maps"], @"2 a folder in the Dock: %@", Ask(@"maps"));
    CHECK([Ask(@"clock") isEqual:@"page/clock"], @"2 a page: %@", Ask(@"clock"));
    CHECK(!Ask(@"away"), @"2 an app with no icon on screen still has none");
    CHECK(!Ask(@"nobody"), @"2 an app the model does not know");
    CHECK(OwnAnswer(@"tips"), @"2 everybody but the lookup gets iPadOS's own answer");
    gOtherDisplay = YES; gPlaces = @[@"dock", @"recents"];
    CHECK([Ask(@"tips") isEqual:@"dock/tips"] && [Ask(@"notes") isEqual:@"recents/notes"], @"2 another display's own Dock: %@", Ask(@"tips"));
    gOtherDisplay = NO; gPlaces = @[@"dock", @"recents", @"dockfolder", @"page"];
    page.shown = NO;
    CHECK(!Ask(@"clock"), @"2 iPadOS's own rule stays: a list that is not shown gives no view");
    page.shown = YES;

    // 2b. no place is named: Command-Tab, Spotlight, Finder, a window brought back after a respring
    gPlaces = @[];
    if (without) {
        CHECK(!Ask(@"tips") && [Ask(@"clock") isEqual:@"page/clock"], @"2b not hooked: as iPadOS has it, the pages by the app, never the Dock: %@", Ask(@"tips"));
        printf("test-iconzoom without the further ways: %d checks, %d failed\n", gRun, gBad); return gBad ? 1 : 0;
    }
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"2b the Dock's own part: %@", Ask(@"tips"));
    CHECK([Ask(@"notes") isEqual:@"recents/notes"], @"2b the Dock's recents: %@", Ask(@"notes"));
    CHECK([Ask(@"maps") isEqual:@"dockfolder/maps"] && [Ask(@"clock") isEqual:@"page/clock"], @"2b a folder and a page: %@ %@", Ask(@"maps"), Ask(@"clock"));
    CHECK([Ask(@"webclip") isEqual:@"page/webclip"], @"2b a web clip, which iPadOS does not look for by the app: %@", Ask(@"webclip"));
    CHECK(!Ask(@"away") && !Ask(@"nobody"), @"2b no icon on screen: no view");
    CHECK(OwnAnswer(@"tips"), @"2b everybody but the lookup gets iPadOS's own answer");
    @autoreleasepool { [page.icons addObject:gModel.map[@"tips"]]; }   // (another place with the model's new object)
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"2b the Dock goes first, as iPadOS has it: %@", Ask(@"tips"));
    [page.icons removeLastObject];

    // 2c. an app's second icon, kept in the Dock beside the one on its page: the model has no object for it after the reload
    @autoreleasepool { Icon *second = NewIcon(@"7A-second"); second.app = @"clock"; [dock.icons addObject:second]; gModel.map[@"7A-second"] = second; }
    gPlaces = @[@"dock", @"recents", @"page"];
    CHECK([AskFrom(@"clock", @"7A-second") isEqual:@"dock/7A-second"], @"2c before the reload: %@", AskFrom(@"clock", @"7A-second"));
    Reload(NO);
    CHECK(![gModel leafIconForIdentifier:@"7A-second"], @"2c everybody but the lookup: the model does not know it");
    CHECK([AskFrom(@"clock", @"7A-second") isEqual:@"dock/7A-second"], @"2c it grows out of the icon that was tapped: %@", AskFrom(@"clock", @"7A-second"));
    CHECK([Ask(@"clock") isEqual:@"page/clock"], @"2c the first icon as ever: %@", Ask(@"clock"));
    Reload(NO);
    CHECK([AskFrom(@"clock", @"7A-second") isEqual:@"dock/7A-second"], @"2c after another reload: %@", AskFrom(@"clock", @"7A-second"));
    [dock.icons removeLastObject];
    CHECK(!AskFrom(@"clock", @"7A-second"), @"2c the icon is gone, and so is its object");
    Reload(YES); Reload(NO);

    // 3. the same app twice: kept on a page or in the Dock (an object of before), and new in the Dock's recents (made after the reload). iPadOS goes by
    //    the place, the one the app was opened from first: a page's icon was tapped -> that icon, though the recents know the model's own object
    @autoreleasepool { [recents.icons addObject:gModel.map[@"clock"]]; [recents.icons addObject:gModel.map[@"tips"]]; }
    gPlaces = @[@"page", @"dock", @"recents"];
    CHECK([Ask(@"clock") isEqual:@"page/clock"] && gAsked == 1, @"3 opened from its page: %@ (%d)", Ask(@"clock"), gAsked);
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"3 kept in the Dock before the recents: %@", Ask(@"tips"));
    gPlaces = @[@"recents", @"dock", @"page"];
    CHECK([Ask(@"clock") isEqual:@"recents/clock"] && [Ask(@"tips") isEqual:@"recents/tips"], @"3 opened from the recents: %@", Ask(@"clock"));
    gPlaces = @[@"dock", @"recents", @"dockfolder", @"page"];
    // 3b. ... on another display, whose Dock is asked without a place: iPadOS's own order has the recents first
    gOtherDisplay = YES; gPlaces = @[@"dock"];
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"3b there, the kept icon tapped: %@", Ask(@"tips"));
    gPlaces = @[@"recents"];
    CHECK([Ask(@"tips") isEqual:@"recents/tips"], @"3b there, the copy in the recents tapped: %@", Ask(@"tips"));
    gPlaces = @[];
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"3b there, opened from no icon: the kept one: %@", Ask(@"tips"));
    CHECK([Ask(@"notes") isEqual:@"recents/notes"] && [Ask(@"clock") isEqual:@"recents/clock"] && !Ask(@"away"), @"3b there, in the recents only: %@", Ask(@"notes"));
    CHECK([((View *)((id (*)(id, SEL, id))objc_msgSend)(gDock, sel_registerName("firstIconViewForIcon:"), gModel.map[@"tips"])).what isEqual:@"recents/tips"] && !gIZPlaces, @"3b everybody but the lookup gets the Dock's own answer");
    gOtherDisplay = NO;
    [recents.icons removeLastObject]; [recents.icons removeLastObject];
    CHECK([Ask(@"clock") isEqual:@"page/clock"], @"3 gone from the recents: %@", Ask(@"clock"));

    // 4. a second reload (another theme): three objects of an app, the lists hold different ones
    @autoreleasepool { [recents.icons addObject:gModel.map[@"stocks"]]; [page.icons addObject:gModel.map[@"tips"]]; }   // (opened after the first reload)
    Reload(NO);
    CHECK([Ask(@"mail") isEqual:@"dock/mail"], @"4 the oldest object: %@", Ask(@"mail"));
    CHECK([Ask(@"stocks") isEqual:@"recents/stocks"], @"4 the one between: %@", Ask(@"stocks"));
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"4 two of before in two places: each is tried in the Dock before the page: %@", Ask(@"tips"));
    [page.icons removeLastObject];
    recents.shown = NO;
    CHECK([Ask(@"stocks") isEqual:@"page/stocks"], @"4 that one is not on screen: the oldest: %@", Ask(@"stocks"));
    recents.shown = YES;
    @autoreleasepool { Icon *between = recents.icons.lastObject; [page.icons addObject:between]; [recents.icons removeLastObject]; gPlaces = @[@"page"]; ((Icon *)page.icons.lastObject).tag = 1;
        CHECK([Ask(@"stocks") isEqual:@"page/stocks 1"], @"4 two of before in one place: the newer: %@", Ask(@"stocks")); [page.icons removeLastObject]; [recents.icons addObject:between]; between.tag = 0; }
    gPlaces = @[@"dock", @"recents", @"dockfolder", @"page"];

    // 5. outside the lookup every place answers for the very object only
    CHECK(OwnAnswer(@"tips"), @"5 iPadOS's own answer is untouched");

    // 6. iPadOS's reload with its -layout: the lists take the new objects, the old ones are freed (nothing here keeps them) and the next reload drops their names
    Reload(YES);
    CHECK([Ask(@"tips") isEqual:@"dock/tips"], @"6 after -layout: %@", Ask(@"tips"));
    CHECK(Alive() == gModel.apps.count, @"6 no icon object is kept alive: %lu for %lu apps", (unsigned long)Alive(), (unsigned long)gModel.apps.count);
    gModel.apps = @[@"mail"]; Reload(YES);
    for (List *l in gModel.lists) [l.icons removeAllObjects];
    Reload(NO);
    CHECK(gIZEarlier.count == 1, @"6 names without an object are dropped: %lu", (unsigned long)gIZEarlier.count);

    // 7. another icon model (Control Center's, iPadOS 18) reloads: not ours
    NSUInteger n = gIZEarlier.count;
    SBHIconModel *other = [SBHIconModel new]; other.apps = @[@"tile"]; [other reloadIcons]; [other reloadIcons];
    CHECK(gIZEarlier.count == n && !gIZEarlier[@"tile"], @"7 another model's icons are not noted");

    // 8. the Dock's icon counts as seen only without a turn; a from-orientation the screen no longer has is none
    gModel.apps = @[@"mail", @"clock"]; Reload(NO);
    @autoreleasepool { [dock.icons addObject:gModel.map[@"mail"]]; [page.icons addObject:gModel.map[@"clock"]]; }
    for (int again = 0; again < 2; again++) {   // (found at once, then with the object of before)
        Transition(3, 3, 3); CHECK(Seen(@"mail"), @"8.%d no turn: seen", again);
        Transition(1, 3, 3); CHECK(Seen(@"mail"), @"8.%d turned at the Home Screen before: the first window opened grows out of its icon too", again);
        Transition(3, 1, 3); CHECK(!Seen(@"mail"), @"8.%d the transition turns the screen: as iPadOS has it", again);
        gWin.windowScene.interfaceOrientation = 1; CHECK(!Seen(@"mail"), @"8.%d ... also once the screen has turned", again);
        Transition(0, 3, 3); CHECK(!Seen(@"mail"), @"8.%d an orientation that says nothing: as iPadOS has it", again);
        Transition(1, 3, 3); gApp.hidden = YES; CHECK(!Seen(@"mail"), @"8.%d a hidden app stays unseen", again); gApp.hidden = NO;
        CHECK(Seen(@"mail") && Seen(@"clock"), @"8.%d and seen again, a page's icon as ever", again);
        Reload(NO);
    }
    Win *w = gWin; gWin = nil; CHECK(Ask(@"mail") && !gSeen, @"8 a view in no window is not seen"); gWin = w;
    gContext = nil; CHECK(Seen(@"mail"), @"8 no transition: as iPadOS has it");

    // 9. a lookup that raises leaves nothing behind (last: the raise itself leaks the stand-in's icon)
    gThrow = 1; BOOL raised = NO; @try { Ask(@"mail"); } @catch (NSException *e) { raised = YES; } gThrow = 0;
    CHECK(raised && !gIZLooking && !gIZOlder, @"9 a raise passes through and the state is back");
    CHECK(OwnAnswer(@"mail"), @"9 the model's own answer after it");

    printf("test-iconzoom: %d checks, %d failed\n", gRun, gBad);
    return gBad ? 1 : 0;
} }
