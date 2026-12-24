// MSBDIconZoom.m -- a window grows out of its icon, and goes back into it, also after another tweak has reloaded the Home Screen's icons.
// iPadOS starts an opening window on the icon view that shows its app: the App Switcher takes the app's icon from the icon model
// (-leafIconForIdentifier:) and asks the Dock and the Home Screen for the view of that very object. No view: the window slides in from the side.
//  - SnowBoard shows its theme with -[SBHIconModel reloadIcons], 0.6 s after the start (2.0.6, seen on iPadOS 16.6): every icon object is thrown away and
//    made anew. iPadOS itself sends -layout after each reload, which fills the lists again; SnowBoard does not. So the lists and their views keep the
//    icon objects of before, the model hands out the new ones, and every window opened from the Dock came in from the side.
//  - Here: the icon objects of before are noted at each reload (weakly: they live as long as a list or a view has them). iPadOS's lookup asks one place
//    after the other (the one the app was opened from first); a place that does not know the model's icon is asked for its objects of before too, and
//    only then the next place. So an app kept on a page that is new in the Dock's recents still grows out of the icon that was tapped.
//  - It names places only for an app opened from one of them. For all else (Command-Tab, Spotlight, Finder, a window brought back after a respring) it asks
//    for the first icon anywhere, the Dock before the pages, and after that by the app's name, in folders and pages only: the same answer there.
//  - The second icon of an app has a name of its own, which the model knows only from the saved layout: after the reload it has no object for it at all, and
//    the lookup ended there. Inside the lookup it hands out the one of before.
//  - It stays iPadOS's own lookup, with its own rules for the display, the turn and the settings, and its own zoom.
//  - No -layout from here: it reads the saved layout again and builds every page anew, and the user's icons are not ours to move.
//  - Without a reload nothing is noted and each lookup is iPadOS's alone. iPadOS's own reload and -layout leave no list with the old objects: they are gone.
// The second reason for the slide: an icon in the Dock counts as seen only when the transition does not turn the screen, its from-orientation is the
// to-orientation. After the iPad was turned at the Home Screen the from-orientation is still the one of the last window opened or closed, so the first
// window opened after each turn slid in (16.6). A from-orientation the screen no longer has is no turn: IZStoodAlready.
// Mac test: tools/test-iconzoom.sh (this very file).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#define HIDDEN __attribute__((visibility("hidden")))
#if DEBUG
HIDDEN void MSBDCoreLogWrite(NSString *line);
#define IZLog(...) MSBDCoreLogWrite([@"[iconzoom] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define IZLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

static NSMutableDictionary<NSString *, NSPointerArray *> *gIZEarlier;   // (an icon's identifier -> its objects of before, the newest last; nil: no reload so far)
static BOOL gIZLooking = NO;   // (inside the App Switcher's lookup, main thread)
static BOOL gIZOlder = NO;     // (a place is being asked for an object of before)

static NSMutableDictionary<NSString *, NSPointerArray *> *IZNoted(NSDictionary<NSString *, NSPointerArray *> *before, id icons) {
    NSMutableDictionary<NSString *, NSPointerArray *> *now = [NSMutableDictionary dictionary];
    for (NSString *k in before) {   // (what no list has any more is dropped)
        NSPointerArray *a = [NSPointerArray weakObjectsPointerArray];
        for (id icon in before[k].allObjects) [a addPointer:(__bridge void *)icon];
        if (a.count) now[k] = a;
    }
    SEL name = NSSelectorFromString(@"leafIdentifier");
    for (id icon in icons) {
        NSString *k = [icon respondsToSelector:name] ? ((id (*)(id, SEL))objc_msgSend)(icon, name) : nil;
        if (![k isKindOfClass:[NSString class]]) continue;
        NSPointerArray *a = now[k] ?: (now[k] = [NSPointerArray weakObjectsPointerArray]);
        if (![a.allObjects containsObject:icon]) [a addPointer:(__bridge void *)icon];
    }
    return now;
}
static void IZWillReload(NSNotification *n) {
    Class own = objc_getClass("SBIconModel") ?: objc_getClass("SBHIconModel");   // (the Home Screen's; Control Center has a model of its own on iPadOS 18)
    SEL leaf = NSSelectorFromString(@"leafIcons");
    if (![NSThread isMainThread] || !own || ![n.object isKindOfClass:own] || ![n.object respondsToSelector:leaf]) return;
    id icons = ((id (*)(id, SEL))objc_msgSend)(n.object, leaf);
    if (![icons conformsToProtocol:@protocol(NSFastEnumeration)] || ![icons count]) return;   // (the start's own load: there is no icon yet)
    gIZEarlier = IZNoted(gIZEarlier, icons);
    IZLog(@"the icons are being reloaded: the objects of %lu icons noted", (unsigned long)gIZEarlier.count);
}

// One place asked for an icon's view: the icon manager's own question, and the Dock's (which the manager asks, and another display's Dock is asked itself).
static id IZAskPlace(id icon, id (^ask)(id icon)) {
    id view = ask(icon);
    if (view || !gIZLooking || gIZOlder || ![NSThread isMainThread]) return view;
    SEL name = NSSelectorFromString(@"leafIdentifier");
    NSString *k = [icon respondsToSelector:name] ? ((id (*)(id, SEL))objc_msgSend)(icon, name) : nil;
    NSArray *before = [k isKindOfClass:[NSString class]] ? gIZEarlier[k].allObjects : nil;
    if (!before.count) return nil;
    gIZOlder = YES;
    @try { for (id old in before.reverseObjectEnumerator) if (old != icon && (view = ask(old))) break; } @finally { gIZOlder = NO; }
    return view;
}
static id (*o_IZManagerView)(id, SEL, id, id, NSUInteger);
static id IZManagerView(id self, SEL _cmd, id icon, id place, NSUInteger options) { return IZAskPlace(icon, ^id(id i) { return o_IZManagerView(self, _cmd, i, place, options); }); }
static id (*o_IZDockView)(id, SEL, id, id);
static id IZDockView(id self, SEL _cmd, id icon, id place) { return IZAskPlace(icon, ^id(id i) { return o_IZDockView(self, _cmd, i, place); }); }
// No place is named: the first icon anywhere. The manager asks its places, the Dock first; so the Dock's icon of before goes before another place's new one.
static id (*o_IZManagerFirst)(id, SEL, id, NSUInteger);
static id IZManagerFirst(id self, SEL _cmd, id icon, NSUInteger options) { return IZAskPlace(icon, ^id(id i) { return o_IZManagerFirst(self, _cmd, i, options); }); }
static id (*o_IZDockFirst)(id, SEL, id, NSUInteger);
static id IZDockFirst(id self, SEL _cmd, id icon, NSUInteger options) { return IZAskPlace(icon, ^id(id i) { return o_IZDockFirst(self, _cmd, i, options); }); }
// On another display no place is named to its Dock: its own question goes through a set of the Dock's two places, and with their names the recents come out
// first (read on 15.6.1-18.5, the set's order computed). An app kept in the Dock that is new in the recents after a reload grew out of the copy there, though
// the kept icon was tapped. So the places iPadOS has for this launch go first -- the tapped one is the first of them --, then the kept icons, then the rest.
static NSArray *gIZPlaces;   // (this lookup's places)
static id (*o_IZPlacesFor)(id, SEL, long);
static id IZPlacesFor(id self, SEL _cmd, long source) {
    id places = o_IZPlacesFor(self, _cmd, source);
    if (gIZLooking && [NSThread isMainThread]) gIZPlaces = [places isKindOfClass:[NSArray class]] ? places : nil;
    return places;
}
static id IZGet(id o, const char *sel);
static id (*o_IZDockAny)(id, SEL, id);
static id IZDockAny(id self, SEL _cmd, id icon) {
    SEL in = NSSelectorFromString(@"iconViewForIcon:location:");
    if (gIZLooking && [NSThread isMainThread]) {
        id kept = IZGet(self, "userIconLocation");
        for (id place in [gIZPlaces ?: @[] arrayByAddingObjectsFromArray:kept ? @[kept] : @[]]) {
            id view = ((id (*)(id, SEL, id, id))objc_msgSend)(self, in, icon, place);   // (IZDockView: the icon of before too)
            if (view) return view;
        }
    }
    return o_IZDockAny(self, _cmd, icon);
}
// (The App Library on another display needs nothing here: iPadOS starts to put it away before it looks for the icon, and never asks it. Seen on 16.6.)
// A name the model no longer knows (an app's second icon): its newest object of before.
static id (*o_IZModelIcon)(id, SEL, id);
static id IZModelIcon(id self, SEL _cmd, id name) {
    id icon = o_IZModelIcon(self, _cmd, name);
    return icon || !gIZLooking || ![NSThread isMainThread] || ![name isKindOfClass:[NSString class]] ? icon : gIZEarlier[name].allObjects.lastObject;
}

static id IZGet(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
static long IZOrientation(id o, const char *sel) { SEL s = sel_registerName(sel); return [o respondsToSelector:s] ? ((long (*)(id, SEL))objc_msgSend)(o, s) : 0; }
// The view was found and is in a window, yet does not count as seen: only for a from-orientation the screen no longer has? Asked once per transition (its
// to-state): a screen that does turn has the to-orientation later on. An app hidden on iPadOS 18 stays hidden.
static BOOL IZStoodAlready(id switcher, id view, id item) {
    static __weak id asked = nil; static BOOL answer = NO;
    id window = IZGet(view, "window"), context = IZGet(switcher, "layoutContext"), from = IZGet(context, "transitioningFromLayoutState"), to = IZGet(context, "transitioningToLayoutState");
    long f = IZOrientation(from, "interfaceOrientation"), t = IZOrientation(to, "interfaceOrientation");
    if (!window || f == t || f < 1 || f > 4 || t < 1 || t > 4) return NO;
    if (asked != to) {
        long now = IZOrientation(IZGet(window, "windowScene"), "interfaceOrientation");
        asked = to; answer = now == t;
        IZLog(@"the transition goes from orientation %ld to %ld, the Dock's screen has %ld: %@", f, t, now, answer ? @"no turn, the icon counts" : @"a turn");
    }
    if (!answer) return NO;
    id apps = IZGet(objc_getClass("SBApplicationController"), "sharedInstance"), bundle = IZGet(item, "bundleIdentifier"); SEL app = sel_registerName("applicationWithBundleIdentifier:"), hidden = sel_registerName("isHidden");
    id a = bundle && [apps respondsToSelector:app] ? ((id (*)(id, SEL, id))objc_msgSend)(apps, app, bundle) : nil;
    return !([a respondsToSelector:hidden] && ((BOOL (*)(id, SEL))objc_msgSend)(a, hidden));
}
static id (*o_IZIconView)(id, SEL, id, BOOL *);
static id IZIconView(id self, SEL _cmd, id item, BOOL *visible) {
    if (gIZLooking || ![NSThread isMainThread]) return o_IZIconView(self, _cmd, item, visible);
    id view = nil;
    gIZLooking = gIZEarlier != nil;
    @try { view = o_IZIconView(self, _cmd, item, visible); } @finally { gIZLooking = NO; gIZPlaces = nil; }
    if (view && visible && !*visible && IZStoodAlready(self, view, item)) *visible = YES;
    return view;
}

static BOOL IZHook(const char *cls, const char *sel, const char *types, IMP hook, IMP *orig) {
    Class c = objc_getClass(cls);
    Method m = c ? class_getInstanceMethod(c, sel_registerName(sel)) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || strcmp(enc, types) != 0) { IZLog(@"-[%s %s] is not as read on 15.6.1-18.5 (%s): not hooked", cls, sel, enc ?: "missing"); return NO; }
    MSHookMessageEx(c, sel_registerName(sel), hook, orig);
    return *orig != NULL;
}
// Classes only: it runs in our constructor, before SpringBoard has an icon model (and before the reload, which comes once SpringBoard is up).
HIDDEN void MSBDIconZoomInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    BOOL ok = IZHook("SBFluidSwitcherViewController", "_iconViewForDisplayItem:isVisible:", "@32@0:8@16^B24", (IMP)IZIconView, (IMP *)&o_IZIconView)
           && IZHook("SBHIconManager", "iconViewForIcon:location:options:", "@40@0:8@16@24Q32", (IMP)IZManagerView, (IMP *)&o_IZManagerView)
           && IZHook("SBFloatingDockViewController", "iconViewForIcon:location:", "@32@0:8@16@24", (IMP)IZDockView, (IMP *)&o_IZDockView);
    if (ok) {   // (each of these for itself: without one the rest stays as it is)
        IZHook("SBHIconManager", "firstIconViewForIcon:options:", "@32@0:8@16Q24", (IMP)IZManagerFirst, (IMP *)&o_IZManagerFirst);
        IZHook("SBFloatingDockViewController", "firstIconViewForIcon:options:", "@32@0:8@16Q24", (IMP)IZDockFirst, (IMP *)&o_IZDockFirst);
        IZHook("SBFluidSwitcherViewController", "_iconLocationsForActivationSource:", "@24@0:8q16", (IMP)IZPlacesFor, (IMP *)&o_IZPlacesFor);
        IZHook("SBFloatingDockViewController", "firstIconViewForIcon:", "@24@0:8@16", (IMP)IZDockAny, (IMP *)&o_IZDockAny);
        IZHook("SBHIconModel", "leafIconForIdentifier:", "@24@0:8@16", (IMP)IZModelIcon, (IMP *)&o_IZModelIcon);
        [[NSNotificationCenter defaultCenter] addObserverForName:@"SBIconModelWillReloadIconsNotification" object:nil queue:nil usingBlock:^(NSNotification *n) { IZWillReload(n); }];
    }
    IZLog(@"a window grows out of its icon after a reload of the icons: %@", ok ? @"ready" : @"NOT possible here");
}
