// ActMonDock.h -- Activity Monitor in the Dock (1.7.3 item 5, KT 31 Oct: added to the Dock by the user like a normal app, not a permanent slot).
// Included at the end of AppLibraryApps.h (StatusBar.x). The App Library's Activity Monitor icon (DMALIcon: one of SpringBoard's own leaf icons)
// goes into SpringBoard's own Dock list, so the Dock treats it as an app: SpringBoard's drag in from the App Library, its reordering, layout and
// magnification, the tap (the icon's launch: the window comes or comes forward), the Dock's running dot (RunningIndicator.m, MSBDOwnAppsRunning).
// Its identifier is never saved in SpringBoard's layout:
//  - SpringBoard's store gets the layout without it (-saveCurrentIconState:error: / -saveDesiredIconState:error:, common/ActMonDock.h
//    MSBDLayoutWithout): IconState.plist never names it, so with the tweak removed, switched off, in Safe Mode or on an untested iPadOS no dead
//    icon can stay -- nothing for postrm to clean. It only goes into the Dock where that hook is in;
//  - its place is our own record (activityMonitorDock: its index among the Dock's icons; absent = not in the Dock), kept at each save of
//    SpringBoard's layout while it is in the Dock, cleared when it is taken out (its menu, a drag out of the Dock, the Dock's Trash), read at start:
//    once SpringBoard has laid out its Dock list, the icon goes back in at that place (again if SpringBoard makes the list anew);
//  - only the Dock: the root folder refuses it in any other list (-iconListModel:isAllowedToContainIcon:): it can't be dropped on a page or in a
//    folder; dragged out of the Dock and let go anywhere else (no taker: the drop is cancelled) it leaves the Dock, as on a Mac.
// It follows Settings > Status Bar > Activity Monitor > Show in App Library (DMALApplyPref): off, it leaves the Dock and the record stays; on, it
// comes back. Its menus (DMAMMenu): Open, Add to Dock ("Dock full" greyed) / Keep in Dock (its running entry) / Remove from Dock.
// Its running entry (1.7.7 item 1b, KT 1 Nov: an open app is in the Dock, as on a Mac): while its window exists (open, minimized, or on another
// desktop) and it is not kept in the Dock, it shows there as an open app -- the running dot, "Keep in Dock" in its menu, gone with the window
// (common/ActMonDock.h MSBDActMonRunningSpot):
//  - in the Dock's recent apps while the Dock shows them (iPadOS's place for an open app the Dock does not keep; Settings' Show Suggested and Recent
//    Apps in Dock, our Recent Apps count not None): SpringBoard's recents model makes the list the Dock shows from its recents (-[SBFloatingDock
//    SuggestionsModel _updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:], read on 18.5) -- while it makes it, its recents are a copy
//    with our display item first, so its own cull, its diff and the Dock's insert / remove animations take ours as one of its items, and the recents
//    it keeps and saves never hold it; the Dock's recents view asks for each item's icon (-[SBFloatingDockSuggestionsViewController
//    _iconForDisplayItem:]): ours is Activity Monitor's;
//  - else after the Dock's own apps, in SpringBoard's Dock list as a kept icon is, but never recorded (and, as any icon of ours, never saved).
// Where SpringBoard's recents are not as read here, or do not take ours, it goes after the Dock's apps. It is put in or taken out when its window
// comes or goes (ActivityMonitor.h DMAMWindowChanged), and follows the Dock's own changes (its recents switched on or off, an icon kept or let go).
#include "../common/ActMonDock.h"

#define kDMAMDockKey CFSTR("activityMonitorDock")
static BOOL gDMAMReady = NO;            // the store's hook is in: only then does the icon ever go into the Dock
static BOOL gDMAMStarted = NO;          // the start's look for SpringBoard's Dock list is done (before it, a save never changes the record)
static __weak id gDMAMListPutIn;        // the Dock list the icon was last put into by us (a new list from SpringBoard: put in again, once)
static NSInteger gDMAMRecord = -2;      // the record as last read or written (-2: not read yet)
// its running entry (1.7.7)
static BOOL gDMAMTemp = NO;             // it is in SpringBoard's Dock list as the running entry (after the Dock's apps): never recorded
static BOOL gDMAMInRecents = NO;        // it is in the Dock's recents as the running entry
static int gDMAMRecentsPath = -1;       // the recents path: 1 in; 0 not as read here, or ours not taken (after the Dock's apps then); -1 not looked at
static Ivar gDMAMRecentsIvar;           // the recents model's own recents (_currentRecentDisplayItems): the Dock's shown list is made from them
static __weak id gDMAMModelSeen;        // the recents model last seen making its list
static MSBDActMonSpot gDMAMSpotDone = MSBDActMonSpotNone;   // where the running entry was last put (DMAMRunningSync)
static __weak id gDMAMTempRefused;      // a Dock list that let go of the running entry by itself: not put in that one again while the window is open

static id DMAMModel(void) { return DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"); }
static id DMAMDockList(void) { return DMCall(DMCall(DMAMModel(), @"rootFolder"), @"dock"); }
static NSArray *DMAMIconsOf(id list) { id a = DMCall(list, @"icons"); return [a isKindOfClass:[NSArray class]] ? a : nil; }
static NSInteger DMAMDockIndex(void) {   // its place in the Dock list now, -1 when not there
    id icon = gDMALIcon; NSArray *a = icon ? DMAMIconsOf(DMAMDockList()) : nil;
    NSUInteger i = a ? [a indexOfObjectIdenticalTo:icon] : NSNotFound;
    return i == NSNotFound ? -1 : (NSInteger)i;
}
// The Dock's own icons -- not its recent apps (SBIconLocationFloatingDockSuggestions), not the App Library opened from its button.
static BOOL DMAMLocationIsDock(id loc) {
    return [loc isKindOfClass:[NSString class]] && [loc containsString:@"Dock"] && ![loc containsString:@"Library"] && ![loc containsString:@"Suggestions"] && ![loc containsString:@"Recent"];
}
// Any part of the Dock -- its own icons or its recent apps --, not the App Library opened from its button.
static BOOL DMAMLocationInDock(id loc) {
    return [loc isKindOfClass:[NSString class]] && [loc containsString:@"Dock"] && ![loc containsString:@"Library"];
}

// ---- the record: our own preference, never SpringBoard's layout ----
static NSInteger DMAMRecordRead(void) {
    if (gDMAMRecord != -2) return gDMAMRecord;
    CFPropertyListRef v = CFPreferencesCopyValue(kDMAMDockKey, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDMAMRecord = MSBDActMonDockRecord((__bridge id)v);
    if (v) CFRelease(v);
    return gDMAMRecord;
}
static void DMAMRecordWrite(NSInteger place, NSString *why) {
    if (place < 0) place = -1;
    if (place == DMAMRecordRead()) return;
    CFPreferencesSetValue(kDMAMDockKey, place >= 0 ? (__bridge CFPropertyListRef)@(place) : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDMAMRecord = place;
    DMLog([NSString stringWithFormat:@"[amdock] record: %@ (%@)", place >= 0 ? [NSString stringWithFormat:@"place %ld in the Dock", (long)place] : @"not in the Dock", why]);
}

// ---- in and out of SpringBoard's Dock list ----
static void DMAMSaveLayout(void) {   // (as after any change of the Home Screen: SpringBoard's own save -- which comes back through the store's hook)
    id model = DMAMModel();
    if ([model respondsToSelector:NSSelectorFromString(@"markIconStateDirty")]) ((void (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"markIconStateDirty"));
    if ([model respondsToSelector:NSSelectorFromString(@"saveIconStateIfNeeded")]) ((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"saveIconStateIfNeeded"));
}
static BOOL DMAMDockHasRoom(id dock, id icon) {   // (the list's own rule: its room, and what it may hold -- the root folder's, with our hook below)
    SEL allows = NSSelectorFromString(@"allowsAddingIcon:");
    if (dock && icon && [dock respondsToSelector:allows]) return ((BOOL (*)(id, SEL, id))objc_msgSend)(dock, allows, icon);
    SEL full = NSSelectorFromString(@"isFull");
    return dock && !([dock respondsToSelector:full] && ((BOOL (*)(id, SEL))objc_msgSend)(dock, full));
}
static BOOL DMAMDockPutIn(NSInteger at, NSString *why) {
    id dock = DMAMDockList(), icon = DMALIcon();
    NSArray *icons = DMAMIconsOf(dock);
    if (!gDMAMReady || !gDMALOn || !dock || !icon || !icons) return NO;
    if ([icons indexOfObjectIdenticalTo:icon] != NSNotFound) { gDMAMListPutIn = dock; return YES; }
    SEL ins = NSSelectorFromString(@"insertIcons:atIndex:options:");
    if (![dock respondsToSelector:ins]) { DMLog(@"[amdock] the Dock list takes no -insertIcons:atIndex:options: here: not put in"); return NO; }
    if (!DMAMDockHasRoom(dock, icon)) { DMLog([NSString stringWithFormat:@"[amdock] no room in the Dock (%lu icons): not put in (%@)", (unsigned long)icons.count, why]); return NO; }
    NSUInteger i = (NSUInteger)MAX((NSInteger)0, MIN(at, (NSInteger)icons.count));
    @try { ((void (*)(id, SEL, id, NSUInteger, unsigned long long))objc_msgSend)(dock, ins, @[icon], i, 0); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[amdock] the Dock list refused it: %@", e.reason]); return NO; }
    gDMAMListPutIn = dock;
    NSInteger now = DMAMDockIndex();
    DM_FEATURE_MARK("actmon-dock-in");
    DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor put in the Dock at %ld of %lu (%@)%@", (long)now, (unsigned long)DMAMIconsOf(dock).count, why, now < 0 ? @": NOT there after it" : @""]);
    return now >= 0;
}
static BOOL DMAMDockLeave(NSString *why, BOOL forget, BOOL save) {
    id dock = DMAMDockList(), icon = gDMALIcon;
    if (forget) DMAMRecordWrite(-1, why);
    if (!dock || !icon || DMAMDockIndex() < 0) return NO;
    SEL rm = NSSelectorFromString(@"removeIcons:");   // (as the Dock's Remove from Dock does, Dock.x)
    if (![dock respondsToSelector:rm]) return NO;
    ((void (*)(id, SEL, id))objc_msgSend)(dock, rm, @[icon]);
    DM_FEATURE_MARK("actmon-dock-out");
    DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor taken out of the Dock (%@)%@", why, DMAMDockIndex() >= 0 ? @": STILL there" : @""]);
    if (save) DMAMSaveLayout();   // (not for the running entry: no saved layout ever had it, nothing to save)
    return YES;
}
static BOOL DMAMDockTakeOut(NSString *why, BOOL forget) { return DMAMDockLeave(why, forget, YES); }
static void DMAMUnkeep(NSString *why);
// Removal from outside (the Dock's Trash, dock/TrashIcon.m through Dock.x; found with dlsym): no longer kept, the record cleared (its running
// entry, while the window is open, is not taken: an open app stays in the Dock).
__attribute__((visibility("default"))) BOOL MSBDActMonDockRemove(void) {
    if (![NSThread isMainThread] || DMAMDockIndex() < 0 || gDMAMTemp) return NO;
    DMAMUnkeep(@"dropped on the Dock's Trash");
    return YES;
}
// Its window exists: open or minimized (the native windows), or on another desktop (the Mac Switcher's) -- it runs, as an app on a Mac does with a
// window in another Space.
static BOOL DMAMWindowExists(void) {
    for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) return YES;
    for (DMNativeWindow *w in gMSWAwayNatives) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) return YES;
    return NO;
}
// For the Dock's running dots (RunningIndicator.m, dlsym): Activity Monitor runs while its window exists, as an app on a Mac.
__attribute__((visibility("default"))) NSSet<NSString *> *MSBDOwnAppsRunning(void) {
    if (![NSThread isMainThread]) return nil;
    return DMAMWindowExists() ? [NSSet setWithObject:kDMALActMonIdentifier] : nil;
}

// Anywhere but the Dock (a page, a folder, the App Library's own list): SpringBoard's drop never puts it there (the root folder refuses it), but
// should any path of SpringBoard's ever do it -- its own simulated drop (a test call) put it on a new page of the iPad 2, 16.7.7 --, it leaves that
// list at once: it lives in the App Library, and the Dock when added.
static void DMAMTakeOutElsewhere(void) {
    id root = DMCall(DMAMModel(), @"rootFolder"), dock = DMAMDockList(), icon = gDMALIcon;
    if (!root || !icon) return;
    NSMutableArray *lists = [NSMutableArray arrayWithArray:DMALItems(DMCall(root, @"lists"))];
    id ignored = DMCall(root, @"ignoredList"); if (ignored) [lists addObject:ignored];
    SEL isFolder = NSSelectorFromString(@"isFolderIcon");
    for (id list in [lists arrayByAddingObject:dock ?: [NSNull null]]) for (id i in DMAMIconsOf(list) ?: @[])   // (folders on the pages and in the Dock: their lists)
        if ([i respondsToSelector:isFolder] && ((BOOL (*)(id, SEL))objc_msgSend)(i, isFolder)) [lists addObjectsFromArray:DMALItems(DMCall(DMCall(i, @"folder"), @"lists"))];
    SEL has = NSSelectorFromString(@"directlyContainsIcon:"), rm = NSSelectorFromString(@"removeIcons:");
    for (id list in lists) {
        if (list == dock || ![list respondsToSelector:has] || ![list respondsToSelector:rm] || !((BOOL (*)(id, SEL, id))objc_msgSend)(list, has, icon)) continue;
        ((void (*)(id, SEL, id))objc_msgSend)(list, rm, @[icon]);
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor was in a list other than the Dock (%@): taken out of it", NSStringFromClass([list class])]);
    }
}
// ---- the start, and a Dock list made anew: it goes back in at its recorded place ----
static void DMAMRunningSyncSoon(NSString *why);
static void DMAMDockCheck(NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMDockCheck(why); }); return; }
    id dock = DMAMDockList();
    NSArray *icons = DMAMIconsOf(dock);
    if (!gDMAMReady || !icons) return;
    DMAMTakeOutElsewhere();
    NSInteger here = DMAMDockIndex();
    if (here >= 0) {   // (in the Dock: its place, after a move SpringBoard saved -- also a drop from the App Library, SpringBoard's own)
        gDMAMListPutIn = dock;
        if (gDMAMTemp) return;   // (its running entry: never recorded, wherever it is moved)
        if (gDMAMStarted && gDMALOn) DMAMRecordWrite(here, why);
        return;
    }
    if (gDMAMTemp) {   // (the running entry is not in the Dock's list: the list it was put in let go of it by SpringBoard's own doing -- not put back into
                       //  that list while the window is open --, or SpringBoard made the list anew (the layout reloaded or restored) and the new one never
                       //  had it: put in again. A new list refused it too before, so it stayed out until the window closed: the 1.7.7 code review's N2)
        BOOL letGo = dock == gDMAMListPutIn;
        gDMAMTemp = NO;
        if (letGo) gDMAMTempRefused = dock;
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor's running entry %@ (%@)", letGo ? @"left the Dock's list without us" : @"is not in the Dock's new list: put in again", why]);
        DMAMRunningSyncSoon(why);
    }
    gDMAMStarted = YES;
    NSInteger rec = DMAMRecordRead();
    if (!gDMALOn || rec < 0 || gDMAMListPutIn == dock) return;   // (switched off, not wanted, or SpringBoard took it out of the list we put it in: left out)
    SEL maxSel = NSSelectorFromString(@"maxNumberOfIcons");
    NSUInteger room = [dock respondsToSelector:maxSel] ? ((NSUInteger (*)(id, SEL))objc_msgSend)(dock, maxSel) : NSUIntegerMax;
    NSInteger at = MSBDActMonDockPlace(rec, icons.count, room ?: NSUIntegerMax);
    gDMAMListPutIn = dock;   // (once per list: SpringBoard's own reasons to take it out are not fought)
    if (at >= 0) DMAMDockPutIn(at, why);
    else DMLog([NSString stringWithFormat:@"[amdock] its place %ld: the Dock is full (%lu icons): not put back (%@)", (long)rec, (unsigned long)icons.count, why]);
}
static void DMAMStartLook(int tries) {   // (SpringBoard lays out its Home Screen during its start: until its Dock list is there, every 0.5 s, up to 60 s)
    if (DMAMIconsOf(DMAMDockList()) || tries >= 120) { DMAMDockCheck(@"SpringBoard's start"); gDMAMStarted = YES; return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAMStartLook(tries + 1); });
}

// ---- its running entry (1.7.7 item 1b): in the Dock while its window exists, until it is kept or the window goes ----
// The Dock's recents models: each floating Dock's (its root view controller's; the main screen's first), and the one last seen making its list.
static NSArray *DMAMRecentsModels(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        id m = DMCall(w.rootViewController, @"suggestionsModel");
        if (!m || [out indexOfObjectIdenticalTo:m] != NSNotFound) continue;
        if (w.screen == [UIScreen mainScreen]) [out insertObject:m atIndex:0]; else [out addObject:m];
    }
    id seen = gDMAMModelSeen;
    if (seen && [out indexOfObjectIdenticalTo:seen] == NSNotFound) [out addObject:seen];
    return out;
}
// (ours among the recents' display items: an app's display item with our identifier, one kept for good. Made once, only where the recents path is
//  hooked (DMAMApply), and a throw caught as WindowCards.h asks for one: SpringBoard's maker takes no scene identifier from us -- read on 18.5 only)
static id DMAMRecentsItem(void) {
    static id item; static BOOL asked = NO;
    if (item || asked) return item;
    asked = YES;
    Class di = objc_getClass("SBDisplayItem");
    if (!di || !DMMSWHasMethod(object_getClass((id)di), @"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:", @"@@:@@")) return nil;
    @try { item = ((id (*)(id, SEL, id, id))objc_msgSend)((id)di, NSSelectorFromString(@"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:"), kDMALActMonIdentifier, nil); }
    @catch (NSException *e) { item = nil; DMLog([NSString stringWithFormat:@"[amdock] SpringBoard made no display item for Activity Monitor (%@): its running entry goes after the Dock's apps", e.reason]); }
    return item;
}
static BOOL DMAMIsRecentsItem(id item) { return item && [DMCall(item, @"bundleIdentifier") isEqual:kDMALActMonIdentifier]; }
static BOOL DMAMRecentsShownBy(id model) {   // (the Dock shows its recents: the model's own flag -- Settings' switch, and our Recent Apps count not None, Dock.x)
    SEL s = NSSelectorFromString(@"recentsEnabled");
    return model && [model respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(model, s);
}
// Kept in the Dock: recorded, or in its list as an icon the user put there (a drop SpringBoard has not saved yet) -- anything but the running entry.
static BOOL DMAMKept(void) { return DMAMRecordRead() >= 0 || (DMAMDockIndex() >= 0 && !gDMAMTemp); }
static MSBDActMonSpot DMAMSpotFor(id model) {
    return MSBDActMonRunningSpot(gDMAMReady && gDMALOn, DMAMKept(), DMAMWindowExists(), gDMAMRecentsPath == 1 && DMAMRecentsShownBy(model));
}
static void DMAMRecentsRemake(id model) {   // (SpringBoard's own remake of the list the Dock shows, the Dock told of each change -- ours through DMAMShownList)
    SEL s = NSSelectorFromString(@"_updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:");
    if ([model respondsToSelector:s]) ((void (*)(id, SEL, BOOL, BOOL))objc_msgSend)(model, s, NO, YES);
}
static BOOL DMAMRecentsShowOurs(id model) {
    for (id it in DMALItems(DMCall(model, @"currentDisplayItems"))) if (DMAMIsRecentsItem(it)) return YES;
    return NO;
}
// The Dock's recents view parks a change while an app is in front of the Home Screen, for the end of a full-screen transition (windows make none):
// run now, as the Dock part does for its own changes (Dock.x MSBDDockRecentsFlush, dlsym).
static void DMAMRecentsFlush(void) {
    static void (*flush)(NSString *) = NULL; static int tries = 0;
    if (!flush && tries < 40) { tries++; flush = (void (*)(NSString *))dlsym(RTLD_DEFAULT, "MSBDDockRecentsFlush"); }
    if (flush) flush(@"Activity Monitor's running entry");
}
// Where the running entry is now follows where it belongs (MSBDActMonRunningSpot): out of the places it no longer belongs, into the one it does.
static void DMAMRunningSync(NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMRunningSync(why); }); return; }
    if (!gDMAMReady) return;
    NSArray *models = DMAMRecentsModels();
    MSBDActMonSpot spot = DMAMSpotFor(models.firstObject);
    gDMAMSpotDone = spot;   // (first: the remakes below come back through DMAMShownList, which then finds nothing to follow)
    if (spot == MSBDActMonSpotNone) gDMAMTempRefused = nil;
    // out of the Dock's list: the running entry, when it belongs elsewhere (never an icon the user put there)
    if (gDMAMTemp && spot != MSBDActMonSpotDockEnd) {
        gDMAMTemp = NO;
        if (DMAMDockIndex() >= 0) DMAMDockLeave([NSString stringWithFormat:@"the running entry leaves the Dock's list: %@", why], NO, NO);
    }
    // the recents: SpringBoard's model makes its shown list again (DMAMShownList puts ours in or leaves it out); the Dock animates the change
    BOOL recents = spot == MSBDActMonSpotRecents;
    if (recents != gDMAMInRecents) {
        gDMAMInRecents = recents;
        for (id m in models) DMAMRecentsRemake(m);
        DMAMRecentsFlush();
        if (recents && DMAMDockIndex() < 0 && !DMAMRecentsShowOurs(models.firstObject)) {   // (not taken here: after the Dock's apps, from now on)
            gDMAMRecentsPath = 0; gDMAMInRecents = NO;
            for (id m in models) DMAMRecentsRemake(m);
            DMLog([NSString stringWithFormat:@"[amdock] the Dock's recents did not take Activity Monitor (%lu models): its running entry goes after the Dock's apps", (unsigned long)models.count]);
            spot = gDMAMSpotDone = DMAMSpotFor(models.firstObject);
        } else {
            if (recents) DM_FEATURE_MARK("actmon-dock-recents");
            DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor's running entry %@ the Dock's recents (%@)", recents ? @"in" : @"out of", why]);
        }
    }
    // after the Dock's own apps (the Dock shows no recents)
    if (spot == MSBDActMonSpotDockEnd && !gDMAMTemp && DMAMDockIndex() < 0) {
        id dock = DMAMDockList();
        if (dock && dock != gDMAMTempRefused) {
            gDMAMTemp = YES;   // (before it goes in: what SpringBoard does on the insert sees the running entry, never a kept icon)
            if (DMAMDockPutIn((NSInteger)DMAMIconsOf(dock).count, [NSString stringWithFormat:@"its running entry: %@", why])) DM_FEATURE_MARK("actmon-dock-running");
            else gDMAMTemp = NO;
        }
    }
}
static void DMAMRunningSyncSoon(NSString *why) {   // (once per turn of the main queue: a window that goes and comes in one turn changes nothing)
    static BOOL queued = NO;
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMRunningSyncSoon(why); }); return; }
    if (queued) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ queued = NO; DMAMRunningSync(why); });
}
// Its window came or went (ActivityMonitor.h: the window's -didMoveToWindow -- opened, closed, to or from another desktop).
static void DMAMWindowChanged(void) { if (gDMAMReady) DMAMRunningSyncSoon(DMAMWindowExists() ? @"its window is open" : @"its window closed"); }
// Keep in Dock (its running entry's menu) / Add to Dock (the App Library's): a kept icon of the Dock, as 1.7.3 adds it -- where it is when it is in
// the Dock's list already (the running entry there), else at the Dock's end. The record first: from then on the recents leave it out.
static void DMAMKeep(NSString *why) {
    NSInteger here = DMAMDockIndex();
    if (here >= 0) { gDMAMTemp = NO; DMAMRecordWrite(here, why); }
    else {
        NSInteger end = (NSInteger)DMAMIconsOf(DMAMDockList()).count;
        DMAMRecordWrite(end, why);
        if (!DMAMDockPutIn(end, why)) { DMAMRecordWrite(-1, @"not put in"); DMAMRunningSync(why); return; }
        DMAMRecordWrite(DMAMDockIndex(), why);
    }
    DM_FEATURE_MARK("actmon-dock-keep");
    DMAMSaveLayout();
    DMAMRunningSync(why);
}
// No longer kept (its menu's Remove from Dock, a drag out of the Dock, the Trash): the record cleared and out of the Dock -- but while its window
// exists it stays as its running entry: in its place when that entry goes after the Dock's apps, else in the recents (DMAMRunningSync).
static void DMAMUnkeep(NSString *why) {
    BOOL recents = gDMAMRecentsPath == 1 && DMAMRecentsShownBy(DMAMRecentsModels().firstObject);
    if (DMAMDockIndex() >= 0 && MSBDActMonUnkeptStaysInPlace(gDMAMReady && gDMALOn, DMAMWindowExists(), recents)) {
        gDMAMTemp = YES; gDMAMSpotDone = MSBDActMonSpotDockEnd;
        DMAMRecordWrite(-1, why);
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor no longer kept (%@): its window is open, it stays in its place as its running entry", why]);
        return;
    }
    DMAMDockTakeOut(why, YES);
    DMAMRunningSync(why);
}

// ---- the hooks ----
// SpringBoard's store: the layout without our icon, whatever list it is in; then the record follows (main thread: the icon model's).
// (each store class that has the method itself -- 15.6.1's SBDefaultIconModelStore has its own -saveCurrentIconState:error:, 16-18 inherit
//  SBIconModelPropertyListFileStore's -- gets its own trampoline with its own original: a subclass's call to super runs the base's, never its
//  own again. Taking our identifier out twice changes nothing.)
typedef BOOL (*DMAMSaveIMP)(id, SEL, id, NSError **);
static BOOL DMAMSaveVia(DMAMSaveIMP orig, id self, SEL _cmd, id state, NSError **err, BOOL current) {
    NSUInteger n = 0;
    id clean = MSBDLayoutWithout(state, kDMALActMonIdentifier, &n);
    if (n) DMLog([NSString stringWithFormat:@"[amdock] SpringBoard's %@ saved without Activity Monitor (%lu taken out)", current ? @"layout" : @"desired layout", (unsigned long)n]);
    BOOL ok = orig ? orig(self, _cmd, clean, err) : NO;
    if (current) dispatch_async(dispatch_get_main_queue(), ^{ DMAMDockCheck(@"SpringBoard saved its layout"); });   // (after SpringBoard's save has run its course)
    return ok;
}
#define DMAM_STORE_TRAMPOLINES(N) \
    static DMAMSaveIMP o_DMAMSave##N, o_DMAMDesired##N; \
    static BOOL DMAMSave##N(id self, SEL _cmd, id state, NSError **err) { return DMAMSaveVia(o_DMAMSave##N, self, _cmd, state, err, YES); } \
    static BOOL DMAMDesired##N(id self, SEL _cmd, id state, NSError **err) { return DMAMSaveVia(o_DMAMDesired##N, self, _cmd, state, err, NO); }
DMAM_STORE_TRAMPOLINES(0)
DMAM_STORE_TRAMPOLINES(1)
DMAM_STORE_TRAMPOLINES(2)
static BOOL DMAMOwnMethod(Class c, NSString *sel) {
    unsigned n = 0; Method *ms = c ? class_copyMethodList(c, &n) : NULL; BOOL own = NO;
    for (unsigned i = 0; i < n; i++) if (sel_isEqual(method_getName(ms[i]), NSSelectorFromString(sel)) && [DMMSWBareTypes(method_getTypeEncoding(ms[i])) isEqualToString:@"B@:@^@"]) own = YES;
    free(ms);
    return own;
}
// The store classes' saves hooked where each has its own; *names lists them. YES when every class with a current-layout save of its own is hooked
// and at least one is.
static BOOL DMAMHookStores(BOOL *desiredOut, NSMutableArray *names) {
    NSArray *classes = @[@"SBIconModelPropertyListFileStore", @"SBDefaultIconModelStore", @"SBDefaultAutomaticIconModelStore"];
    IMP saves[3] = { (IMP)DMAMSave0, (IMP)DMAMSave1, (IMP)DMAMSave2 }, desires[3] = { (IMP)DMAMDesired0, (IMP)DMAMDesired1, (IMP)DMAMDesired2 };
    DMAMSaveIMP *saveOrig[3] = { &o_DMAMSave0, &o_DMAMSave1, &o_DMAMSave2 }, *desiredOrig[3] = { &o_DMAMDesired0, &o_DMAMDesired1, &o_DMAMDesired2 };
    BOOL any = NO, all = YES, desired = YES, anyDesired = NO;
    for (NSUInteger i = 0; i < classes.count; i++) {
        Class c = objc_getClass([classes[i] UTF8String]);
        if (DMAMOwnMethod(c, @"saveCurrentIconState:error:")) {
            MSHookMessageEx(c, NSSelectorFromString(@"saveCurrentIconState:error:"), saves[i], (IMP *)saveOrig[i]);
            if (*saveOrig[i]) { any = YES; [names addObject:classes[i]]; } else all = NO;
        }
        if (DMAMOwnMethod(c, @"saveDesiredIconState:error:")) {
            MSHookMessageEx(c, NSSelectorFromString(@"saveDesiredIconState:error:"), desires[i], (IMP *)desiredOrig[i]);
            if (*desiredOrig[i]) anyDesired = YES; else desired = NO;
        }
    }
    if (desiredOut) *desiredOut = desired && anyDesired;
    return any && all;
}
// The Home Screen's folders decide what their lists may hold: ours only the Dock list. The App Library's own folders (SBHLibraryCategoryFolder:
// its category tiles and their opened lists, SBFolders too) keep SpringBoard's rule (1.7.5): refused there, Activity Monitor was left out of a
// category's first build quietly, and the next update of that category inserted past its list's end -- SpringBoard's assertion "Bad proposed
// index for insertIcons" (-[SBHLibraryCategory updateCategoryWithIcons:]): the App Library opened after SnowBoard's Apply (which reloads the
// icon model) took SpringBoard down since 1.7.3.
static BOOL DMAMLibraryFolder(id folder) {
    SEL s = NSSelectorFromString(@"isLibraryCategoryFolder");
    if ([folder respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(folder, s);
    return [NSStringFromClass([folder class]) containsString:@"Library"];
}
static BOOL (*o_DMAMAllowed)(id, SEL, id, id);
static BOOL DMAMAllowed(id self, SEL _cmd, id list, id icon) {
    if (!DMALIsOurs(icon) || DMAMLibraryFolder(self)) return o_DMAMAllowed(self, _cmd, list, icon);
    id dock = DMAMDockList();
    if (!gDMAMReady || !gDMALOn || !dock || !list) return NO;
    // (the Dock list itself, or SpringBoard's copy of it -- a drop's room is worked out on a copy of the list: same unique identifier)
    id did = DMCall(dock, @"uniqueIdentifier"), lid = DMCall(list, @"uniqueIdentifier");
    BOOL isDock = list == dock || ([did isKindOfClass:[NSString class]] && [did isEqual:lid] && DMCall(list, @"folder") == DMCall(dock, @"folder"));
    return isDock && o_DMAMAllowed(self, _cmd, list, icon);
}
// SpringBoard's drop: a list view takes a drag of ours only when its list is the Dock's (the folder's rule above, asked earlier: no room made for it,
// no drop, on a page or anywhere else).
static BOOL (*o_DMAMCanAccept)(id, SEL, id, id);
static BOOL DMAMCanAccept(id self, SEL _cmd, id session, id listView) {
    BOOL ok = o_DMAMCanAccept(self, _cmd, session, listView);
    if (!ok || !gDMALIconClass) return ok;
    BOOL ours = NO;
    @try {
        SEL ctxSel = NSSelectorFromString(@"iconDragContextForDropSession:");
        id ctx = [self respondsToSelector:ctxSel] ? ((id (*)(id, SEL, id))objc_msgSend)(self, ctxSel, session) : nil;
        for (id icon in DMALItems(DMCall(ctx, @"draggedIcons"))) if (DMALIsOurs(icon)) ours = YES;
        if (DMALIsOurs(DMCall(DMCall(ctx, @"primaryIconView"), @"icon"))) ours = YES;
    } @catch (id e) { ours = NO; }
    if (!ours) return ok;
    id list = DMCall(listView, @"model"), dock = DMAMDockList();
    id did = DMCall(dock, @"uniqueIdentifier");
    return list && dock && (list == dock || ([did isKindOfClass:[NSString class]] && [did isEqual:DMCall(list, @"uniqueIdentifier")]));
}
// A drag of it out of the Dock, let go where nothing took it (the drop cancelled, outside the Dock): it leaves the Dock, as a Mac's Dock does.
static UIView *DMAMDockPlatter(void) {
    Class platter = objc_getClass("SBFloatingDockPlatterView");
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if (platter && [v isKindOfClass:platter]) return v; [todo addObjectsFromArray:v.subviews]; }
    }
    return nil;
}
// (UIKit's own end of a drag that began on an icon view: -[SBIconView dragInteraction:session:didEndWithOperation:], 15-18)
static void (*o_DMAMDragEnded)(id, SEL, id, id, unsigned long long);
static void DMAMDragEnded(id self, SEL _cmd, id interaction, id session, unsigned long long op) {
    id iconView = self;
    BOOL ours = NO, fromDock = NO, outside = NO;
    @try {
        ours = DMALIsOurs(DMCall(iconView, @"icon"));
        fromDock = ours && DMAMLocationIsDock(DMCall(iconView, @"location"));
        UIView *platter = fromDock ? DMAMDockPlatter() : nil;
        if (platter && [session respondsToSelector:@selector(locationInView:)]) {
            CGPoint p = [(id<UIDragSession>)session locationInView:platter];
            outside = !CGRectContainsPoint(CGRectInset(platter.bounds, -6.0, -6.0), p);
        }
    } @catch (id e) { ours = NO; }
    o_DMAMDragEnded(self, _cmd, interaction, session, op);
    if (!ours) return;
    DMLog([NSString stringWithFormat:@"[amdock] a drag of Activity Monitor ended: from the Dock %d, let go outside it %d, operation %llu", fromDock, outside, op]);
    if (fromDock && outside && op <= 1)   // (UIDropOperationCancel / Forbidden: nothing took it; after SpringBoard has put it back in its place)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gDMAMTemp) DMLog(@"[amdock] its running entry stays in the Dock: its window is open");   // (an open app's icon on a Mac comes back too)
            else DMAMUnkeep(@"dragged out of the Dock");
        });
}

// The list the Dock shows after its divider (SpringBoard's recents model: its recents, a suggested app last, culled to its room; the Dock told of each
// change): while the running entry belongs in the recents and is not in the Dock's own list, ours is first among the recents it is made from -- a
// copy, put back right after, so the recents SpringBoard keeps and saves never hold it. Each remake also lets the running entry follow the Dock's
// own changes (its recents switched on or off -- the model's reset remakes the list --, an icon kept in its list).
static void (*o_DMAMShownList)(id, SEL, BOOL, BOOL);
static void DMAMShownList(id self, SEL _cmd, BOOL continuity, BOOL notify) {
    if (![NSThread isMainThread]) { o_DMAMShownList(self, _cmd, continuity, notify); return; }
    gDMAMModelSeen = self;
    MSBDActMonSpot spot = DMAMSpotFor(self);
    id was = nil; NSMutableOrderedSet *with = nil;
    if (spot == MSBDActMonSpotRecents && gDMAMRecentsIvar && DMAMDockIndex() < 0 && DMALIcon()) {   // (never an item without its icon: the view would get none)
        was = object_getIvar(self, gDMAMRecentsIvar);
        with = MSBDActMonRecentsWithOurs(was, DMAMRecentsItem());
        if (with) object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, with);
    }
    @try { o_DMAMShownList(self, _cmd, continuity, notify); }
    @catch (NSException *e) {
        if (!with) @throw;
        object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, was); with = nil;   // (SpringBoard's own list again, and the Dock given it whole)
        gDMAMRecentsPath = 0;
        DMLog([NSString stringWithFormat:@"[amdock] the Dock's recents refused Activity Monitor (%@: %@): its running entry goes after the Dock's apps", e.name, e.reason]);
        SEL reload = NSSelectorFromString(@"_reloadRecentsAndSuggestions");
        if ([self respondsToSelector:reload]) ((void (*)(id, SEL))objc_msgSend)(self, reload); else o_DMAMShownList(self, _cmd, continuity, notify);
    }
    if (with) object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, was);
    if (DMAMSpotFor(self) != gDMAMSpotDone) DMAMRunningSyncSoon(@"the Dock's recents changed");
}
// The Dock's recents view asks for each item's icon (SpringBoard's icon model, by the app's identifier): ours is Activity Monitor's own.
static id (*o_DMAMRecentsIcon)(id, SEL, id);
static id DMAMRecentsIcon(id self, SEL _cmd, id item) {
    id icon = DMAMIsRecentsItem(item) ? DMALIcon() : nil;
    return icon ?: o_DMAMRecentsIcon(self, _cmd, item);
}

#if DEBUG
static void (*o_DMAMDebugDragBegins)(id, SEL, id, id);
static void DMAMDebugDragBegins(id self, SEL _cmd, id interaction, id session) {
    if (DMALIsOurs(DMCall(self, @"icon"))) DMLog([NSString stringWithFormat:@"[amdock] a drag of Activity Monitor begins (from %@)", DMCall(self, @"location")]);
    o_DMAMDebugDragBegins(self, _cmd, interaction, session);
}
#endif

// ---- its menu (App Library and Dock): Open, Add to Dock / Keep in Dock (its running entry) / Remove from Dock ----
static void DMAMAfterMenu(void (^block)(void)) {   // (once the menu has closed -- its preview animates the icon back into its place first)
    __block BOOL ran = NO;
    void (^once)(void) = ^{ if (ran) return; ran = YES; block(); };
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    if (DMMSWHasMethod(object_getClass(mgr), @"performAfterIconContextMenuDismissesUsingBlock:", @"v@:@?"))
        ((void (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"performAfterIconContextMenuDismissesUsingBlock:"), ^{ dispatch_async(dispatch_get_main_queue(), once); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), once);
}
static UIMenu *DMAMMenu(id location) {
    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:[UIAction actionWithTitle:@"Open" image:[UIImage systemImageNamed:@"macwindow"] identifier:nil handler:^(UIAction *a) {
        DMAMAfterMenu(^{ DMALOpen(location); });
    }]];
    if (gDMAMReady && gDMALOn) {
        BOOL inList = DMAMDockIndex() >= 0;
        // (the running entry's own icon: the one after the Dock's apps, or ours in the Dock's recents)
        BOOL runningHere = DMAMLocationInDock(location) && (DMAMLocationIsDock(location) ? gDMAMTemp : YES);
        MSBDActMonRow row = MSBDActMonMenuRow(inList && !gDMAMTemp, runningHere);
        if (row == MSBDActMonRowRemove) {
            [rows addObject:[UIAction actionWithTitle:@"Remove from Dock" image:[UIImage systemImageNamed:@"minus.circle"] identifier:nil handler:^(UIAction *a) {
                DMAMAfterMenu(^{ DMAMUnkeep(@"Remove from Dock in its menu"); });
            }]];
        } else {
            BOOL keep = row == MSBDActMonRowKeep, room = inList || DMAMDockHasRoom(DMAMDockList(), DMALIcon());
            UIAction *add = [UIAction actionWithTitle:keep ? @"Keep in Dock" : @"Add to Dock" image:[UIImage systemImageNamed:@"plus.circle"] identifier:nil handler:^(UIAction *a) {
                DMAMAfterMenu(^{ DMAMKeep(keep ? @"Keep in Dock in its menu" : @"Add to Dock in its menu"); });
            }];
            if (!room) { add.attributes = UIMenuElementAttributesDisabled; if (@available(iOS 15.0, *)) add.subtitle = @"Dock full"; }
            [rows addObject:add];
        }
    }
    return [UIMenu menuWithTitle:@"" children:@[[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:rows]]];
}

// ---- iPadOS's Command-Tab (1.7.8 item 10, KT 2 Nov: Activity Monitor there while its window exists; the Mac Switcher shows its window already) ----
// While its window exists (open, minimized, or on another desktop) Activity Monitor is one of Command-Tab's apps, with its icon, where its last use
// puts it among them (common/ActMonDock.h MSBDActMonCmdTabIndex: first while its window is the active one). The switcher's view controller is given
// SpringBoard's recents with ours added -- a copy (-[SBCommandTabViewController initWithRecentDisplayItems:]), so SpringBoard's recents controller and
// the data store it persists them to never hold it, as the Dock's running entry (1.7.7). The switcher asks the icon model for each app's icon: while
// it builds, ours is Activity Monitor's (the model itself never holds it). Picked -- Command let go on it, or a tap -- its window comes forward
// (from minimized too; its desktop first when it is on another); Command-Q on it closes the window, as Command-Q quits an app there.
// Our own Command-Tab list: none (the Mac Switcher is Mission Control's, and lists the window already). Whatever Show in App Library says (KT, 1.7.8
// review m2: an open app is in Command-Tab on a Mac however it is kept): its hooks go in at the start, where read (StatusBar.x DMLoadPrefs), not with
// the App Library's and the Dock's on that switch's first on.
static NSArray<NSString *> *gDMAMCmdTabSnapshot;   // (the recents' bundle identifiers when its window was last the active one)
static NSMutableArray<NSString *> *gDMAMCmdTabUsed;   // (the apps seen in front since then: all used after it)
static CFTimeInterval gDMAMCmdTabQuietUntil = 0;     // (no look at the app in front until then: the native windows just handed the screen back)
static int gDMAMCmdTabBuilding = 0;               // (the switcher builds its icons: the icon model answers ours for our identifier)
static BOOL gDMAMCmdTabReady = NO;
static id DMAMCmdTabController(void) {
    Class c = objc_getClass("SBCommandTabController");
    return c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? DMCall(c, @"sharedInstance") : nil;
}
static NSArray<NSString *> *DMAMBundlesOf(id items) {
    NSMutableArray *out = [NSMutableArray array];
    for (id it in DMALItems(items)) { id b = DMCall(it, @"bundleIdentifier"); if ([b isKindOfClass:[NSString class]]) [out addObject:b]; }
    return out;
}
static NSArray<NSString *> *DMAMRecentsNow(void) {   // (SpringBoard's own recents, as Command-Tab takes them)
    return DMAMBundlesOf(DMCall(DMALIvarObj(DMAMCmdTabController(), "_recentDisplayItemsController"), @"recentDisplayItems"));
}
// Its window became the active one (ActivityMonitor.h, the window's onActiveChanged): the recents as they are now -- whatever comes to the front later
// is used after it.
static void DMAMCmdTabNoteActive(void) { if (gDMAMCmdTabReady) { gDMAMCmdTabSnapshot = DMAMRecentsNow(); gDMAMCmdTabUsed = [NSMutableArray array]; } }
static BOOL DMAMActiveNow(void) { return [DMNativeActiveApp() isKindOfClass:[DMActivityMonitorWindow class]]; }
// Since then, while its window is there and neither it nor another native window (Finder) is the active one: the app in front, seen every 0.2 s by
// the watcher (DMSyncWindowsForLibraryBody) once SpringBoard has settled -- no workspace transaction, no switcher transition for 0.35 s, the App
// Library and the App Switcher gone (as DMSMBarsSettleCheck) -- and not in the first 0.5 s after the native windows handed the screen back to the
// apps (a touch on another app's window brings that one forward only as the finger lifts; the app in front behind them until then is not used).
// What the recents cannot tell (common/ActMonDock.h, MSBDActMonCmdTabIndex's usedSince); also an app picked in Command-Tab, at once.
static void DMAMCmdTabUsedApp(NSString *b) {
    if (![b isKindOfClass:[NSString class]] || !b.length || !gDMAMCmdTabUsed || [gDMAMCmdTabUsed containsObject:b]) return;
    [gDMAMCmdTabUsed addObject:b];
    DMLog([NSString stringWithFormat:@"[amcmdtab] %@ in front since Activity Monitor was: after it in Command-Tab", b]);
}
static void DMAMCmdTabTick(void) {
    if (!gDMAMCmdTabReady || !gDMAMCmdTabUsed || gNativeActive || !DMAMWindowExists()) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now < gDMAMCmdTabQuietUntil || DMSMWorkspaceBusy() || now - gSwitcherEventAt < 0.35 || DMSwitcherVisible() || DMLibraryVisible()) return;
    DMAMCmdTabUsedApp([DMActiveApp() bundleIdentifier]);
}
static void DMAMCmdTabAppsForward(void) { gDMAMCmdTabQuietUntil = CACurrentMediaTime() + 0.5; }   // (NativeWindow.h, DMNativeSetActive(nil))
static id (*o_DMAMCmdTabInit)(id, SEL, id);
static id DMAMCmdTabInit(id self, SEL _cmd, id items) {
    id with = items, ours = gDMAMCmdTabReady && DMAMWindowExists() && DMALIcon() ? DMAMRecentsItem() : nil;   // (whatever Show in App Library says)
    NSUInteger at = NSNotFound;
    if (ours && ([items isKindOfClass:[NSOrderedSet class]] || [items isKindOfClass:[NSArray class]]) && ![DMALItems(items) containsObject:ours]) {
        at = MSBDActMonCmdTabIndex(DMAMBundlesOf(items), gDMAMCmdTabSnapshot, gDMAMCmdTabUsed, DMAMActiveNow());
        id m = [items mutableCopy];
        at = MIN(at, (NSUInteger)[m count]);
        [m insertObject:ours atIndex:at];
        with = m;
    }
    gDMAMCmdTabBuilding++;
    id r = nil;
    @try { r = o_DMAMCmdTabInit(self, _cmd, with); } @finally { gDMAMCmdTabBuilding--; }
    if (with != items) { DM_FEATURE_MARK("actmon-cmdtab"); DMLog([NSString stringWithFormat:@"[amcmdtab] Command-Tab: Activity Monitor at %lu of %lu (%@)", (unsigned long)at, (unsigned long)[with count], DMAMActiveNow() ? @"its window is the active one" : @"by its last use"]); }
    return r;
}
// (the switcher's own builds of its icons: its view, an icon model change)
static void (*o_DMAMCmdTabViewDidLoad)(id, SEL);
static void DMAMCmdTabViewDidLoad(id self, SEL _cmd) { gDMAMCmdTabBuilding++; @try { o_DMAMCmdTabViewDidLoad(self, _cmd); } @finally { gDMAMCmdTabBuilding--; } }
static void (*o_DMAMCmdTabModelChanged)(id, SEL, id);
static void DMAMCmdTabModelChanged(id self, SEL _cmd, id n) { gDMAMCmdTabBuilding++; @try { o_DMAMCmdTabModelChanged(self, _cmd, n); } @finally { gDMAMCmdTabBuilding--; } }
// The icon model's lookups while the switcher builds: ours for our identifier (each logged once in debug builds: which one the switcher asks).
#define DMAM_CMDTAB_LOOKUP(N, SELNAME) \
    static id (*o_DMAMLookup##N)(id, SEL, id); \
    static id DMAMLookup##N(id self, SEL _cmd, id ident) { \
        if (gDMAMCmdTabBuilding && [ident isEqual:kDMALActMonIdentifier]) { id i = DMALIcon(); \
            static BOOL told = NO; if (i && !told) { told = YES; DMLog(@"[amcmdtab] the switcher asked the icon model for Activity Monitor's icon (" SELNAME ")"); } \
            if (i) return i; } \
        return o_DMAMLookup##N(self, _cmd, ident); }
DMAM_CMDTAB_LOOKUP(0, "applicationIconForBundleIdentifier:")
DMAM_CMDTAB_LOOKUP(1, "expectedIconForDisplayIdentifier:")
DMAM_CMDTAB_LOOKUP(2, "leafIconForIdentifier:")
// Its window forward: from minimized too ([w show]); on another desktop, that desktop first (the Mac Switcher's switch); none: opened.
static void DMAMBringForward(NSString *why) {
    for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) { [w show]; DMLog([NSString stringWithFormat:@"[amcmdtab] its window forward (%@)", why]); return; }
    for (DMNativeWindow *w in [gMSWAwayNatives copy]) {
        if (![w isKindOfClass:[DMActivityMonitorWindow class]]) continue;
        NSNumber *did = objc_getAssociatedObject(w, kMSWNativeDeskKey);
        NSUInteger at = DMMSWForMain() && DMMSWMulti() && [did isKindOfClass:[NSNumber class]] ? [gMSWDesks indexOfObject:did] : NSNotFound;   // (the iPad's desktops, 1.8.7)
        __weak DMNativeWindow *ww = w;
        void (^then)(void) = ^{ DMNativeWindow *x = ww; if (x && [gNativeWindows containsObject:x]) [x show]; };
        DMLog([NSString stringWithFormat:@"[amcmdtab] its window is on another desktop: that desktop, then the window (%@)", why]);
        if (at == NSNotFound || at == gMSWCur) then(); else DMMSWSwitchTo(at, @"Command-Tab", then);
        return;
    }
    DMActivityMonitorOpen();
}
// Picked -- a tap on it (-viewController:selectedApplicationWithDisplayItem:) or Command let go on it (-launchCurrentSelectedApplication): the
// switcher goes and its window comes forward; never SpringBoard's launch of an app by its identifier. Hooked here, whatever the engine (StatusBar.x's
// own hooks of the same calls are an engine's only).
static BOOL DMAMCmdTabPicked(id controller, id item) {
    if (!gDMAMCmdTabReady || !DMAMIsRecentsItem(item)) return NO;
    if ([controller respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)(controller, @selector(dismiss));
    dispatch_async(dispatch_get_main_queue(), ^{ DMAMBringForward(@"Command-Tab"); });
    return YES;
}
// Another app picked while a native window is the active one -- with Activity Monitor first in the list, Command-Tab's own pick is the app in front
// behind it: SpringBoard has nothing to switch, and the native windows stayed in front (iPad 2, 16.7.7, Stage Manager). After SpringBoard's own pick
// they step back, as from the Dock: every engine -- StatusBar.x's hooks, which do it before theirs and read the active window first, are an engine's only.
static void DMAMCmdTabOtherPicked(id item) { if (!item) return; DMNativeStepBack(@"an app picked in Command-Tab"); DMAMCmdTabUsedApp(DMCall(item, @"bundleIdentifier")); }
static void (*o_DMAMCmdTabSelected)(id, SEL, id, id);
static void DMAMCmdTabSelected(id self, SEL _cmd, id vc, id item) {
    if (DMAMCmdTabPicked(self, item)) return;
    o_DMAMCmdTabSelected(self, _cmd, vc, item);
    DMAMCmdTabOtherPicked(item);
}
static void (*o_DMAMCmdTabLaunch)(id, SEL);
static void DMAMCmdTabLaunch(id self, SEL _cmd) {
    id item = DMCmdTabSelectedItem(DMALIvarObj(self, "_commandTabViewController"));
    if (DMAMCmdTabPicked(self, item)) return;
    o_DMAMCmdTabLaunch(self, _cmd);
    DMAMCmdTabOtherPicked(item);
}
// Command-Tab brought up while its window is the active one: the switcher's first pick skips it, as SpringBoard's skips the app in front. With an
// engine's windows SpringBoard has no app in front (the Home Screen is under them) and starts on the list's first app -- ours, then: a quick Command-Tab
// picked Activity Monitor itself and nothing changed (iPad 2, 16.7.7, Aerial). With Stage Manager it starts on the app behind it already. Only when
// the switcher's list is made anew (no list before): a Tab while it is up moves on as before.
static void (*o_DMAMCmdTabActivate)(id, SEL, BOOL);
static void DMAMCmdTabActivate(id self, SEL _cmd, BOOL forward) {
    id before = DMALIvarObj(self, "_commandTabViewController");
    o_DMAMCmdTabActivate(self, _cmd, forward);
    id vc = DMALIvarObj(self, "_commandTabViewController");
    if (before || !vc || !forward || !gDMAMCmdTabReady || !DMAMActiveNow() || !DMAMIsRecentsItem(DMCmdTabSelectedItem(vc))) return;
    if (!DMMSWHasMethod(object_getClass(self), @"next", @"v@:")) return;
    ((void (*)(id, SEL))objc_msgSend)(self, NSSelectorFromString(@"next"));
    DMLog(@"[amcmdtab] Command-Tab started on Activity Monitor, the active window: its first pick is the next app");
}
// Command-Q on it in the switcher: its window closes (an app is quit there), and it leaves the switcher's list.
static void DMQuitPurgeFromCmdTab(NSString *bundleID);
static void (*o_DMAMCmdTabRemove)(id, SEL);
static void DMAMCmdTabRemove(id self, SEL _cmd) {
    id vc = DMALIvarObj(self, "_commandTabViewController");
    id item = DMCmdTabSelectedItem(vc);
    if (!DMAMIsRecentsItem(item)) {
        NSString *bid = [item respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(item, @"bundleIdentifier") : nil;
        o_DMAMCmdTabRemove(self, _cmd);
        if ([bid isKindOfClass:[NSString class]] && bid.length) DMQuitPurgeFromCmdTab(bid);
        return;
    }
    DMLog(@"[amcmdtab] Command-Q on Activity Monitor in the switcher: its window closes");
    if ([vc respondsToSelector:NSSelectorFromString(@"removeDisplayItem:")]) ((void (*)(id, SEL, id))objc_msgSend)(vc, NSSelectorFromString(@"removeDisplayItem:"), item);
    for (DMNativeWindow *w in [gNativeWindows copy]) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) [w close];
}
static void DMAMCmdTabInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    // (SpringBoard's own model class, by its name: never its instance -- this runs in our constructor, inside SpringBoard's start, and asking for
    //  SBIconController's shared instance there hung SpringBoard before its first frame, M1 15.6.1, debug ui01)
    NSString *modelClass = objc_getClass("SBIconModel") ? @"SBIconModel" : objc_getClass("SBHIconModel") ? @"SBHIconModel" : nil;
    BOOL init = DMALHook(@"SBCommandTabViewController", @"initWithRecentDisplayItems:", @"@@:@", (IMP)DMAMCmdTabInit, (IMP *)&o_DMAMCmdTabInit);
    BOOL view = init && DMALHook(@"SBCommandTabViewController", @"viewDidLoad", @"v@:", (IMP)DMAMCmdTabViewDidLoad, (IMP *)&o_DMAMCmdTabViewDidLoad);
    if (init) DMALHook(@"SBCommandTabViewController", @"iconModelDidChange:", @"v@:@", (IMP)DMAMCmdTabModelChanged, (IMP *)&o_DMAMCmdTabModelChanged);
    int lookups = 0;
    if (init && modelClass) {
        lookups += DMALHook(modelClass, @"applicationIconForBundleIdentifier:", @"@@:@", (IMP)DMAMLookup0, (IMP *)&o_DMAMLookup0);
        lookups += DMALHook(modelClass, @"expectedIconForDisplayIdentifier:", @"@@:@", (IMP)DMAMLookup1, (IMP *)&o_DMAMLookup1);
        lookups += DMALHook(modelClass, @"leafIconForIdentifier:", @"@@:@", (IMP)DMAMLookup2, (IMP *)&o_DMAMLookup2);
    }
    BOOL quit = init && DMALHook(@"SBCommandTabController", @"removeCurrentSelectedApplication", @"v@:", (IMP)DMAMCmdTabRemove, (IMP *)&o_DMAMCmdTabRemove);
    BOOL picks = init && DMALHook(@"SBCommandTabController", @"viewController:selectedApplicationWithDisplayItem:", @"v@:@@", (IMP)DMAMCmdTabSelected, (IMP *)&o_DMAMCmdTabSelected)
                      && DMALHook(@"SBCommandTabController", @"launchCurrentSelectedApplication", @"v@:", (IMP)DMAMCmdTabLaunch, (IMP *)&o_DMAMCmdTabLaunch);
    BOOL start = picks && DMALHook(@"SBCommandTabController", @"_activateWithForwardDirection:", @"v@:B", (IMP)DMAMCmdTabActivate, (IMP *)&o_DMAMCmdTabActivate);
    gDMAMCmdTabReady = init && view && picks && lookups > 0 && DMAMRecentsItem() != nil;   // (never in the list without its pick: SpringBoard would launch a bundle that is no app)
    DMLog([NSString stringWithFormat:@"[amcmdtab] Activity Monitor in Command-Tab: %@ (the list %@, its view %@, picks %@, the icon model's lookups %d of 3 on %@, Command-Q %@, the first pick %@)", gDMAMCmdTabReady ? @"ready" : @"NOT here",
           init ? @"hooked" : @"NOT as read", view ? @"hooked" : @"NOT hooked", picks ? @"hooked" : @"NOT hooked", lookups, modelClass ?: @"no model", quit ? @"hooked" : @"NOT hooked", start ? @"hooked" : @"NOT hooked"]);
}

// ---- switched on / off (DMALApplyPref): the hooks go in the first time; off takes it out of the Dock (the record stays) ----
static void DMAMApply(BOOL on) {
    static BOOL hooked = NO;
    if (on && !hooked && DMALIconClass()) {
        hooked = YES;
        NSMutableArray *stores = [NSMutableArray array]; BOOL desired = NO;
        BOOL save = DMAMHookStores(&desired, stores);
        BOOL allowed = save && DMALHook(@"SBFolder", @"iconListModel:isAllowedToContainIcon:", @"B@:@@", (IMP)DMAMAllowed, (IMP *)&o_DMAMAllowed);
        BOOL drop = allowed && DMALHook(@"SBIconDragManager", @"canAcceptDropInSession:inIconListView:", @"B@:@@", (IMP)DMAMCanAccept, (IMP *)&o_DMAMCanAccept);
        BOOL drag = allowed && DMALHook(@"SBIconView", @"dragInteraction:session:didEndWithOperation:", @"v@:@@Q", (IMP)DMAMDragEnded, (IMP *)&o_DMAMDragEnded);
#if DEBUG
        DMALHook(@"SBIconView", @"dragInteraction:sessionWillBegin:", @"v@:@@", (IMP)DMAMDebugDragBegins, (IMP *)&o_DMAMDebugDragBegins);
#endif
        gDMAMReady = save && desired && allowed;   // (never in the Dock without its layout kept clean and the Dock-only rule)
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor in the Dock: %@ (store's save %@ [%@], desired %@, Dock only %@, drops %@, drag out %@)", gDMAMReady ? @"ready" : @"NOT possible here",
               save ? @"hooked" : @"NOT hooked", [stores componentsJoinedByString:@", "], desired ? @"hooked" : @"NOT hooked", allowed ? @"hooked" : @"NOT hooked",
               drop ? @"hooked" : @"NOT hooked (the folder's rule only)", drag ? @"hooked" : @"NOT hooked (Remove from Dock only)"]);
        // (its running entry in the Dock's recents, 1.7.7: SpringBoard's recents model and the Dock's recents view as read on 18.5 -- after the Dock's
        //  apps where they are not)
        BOOL shown = gDMAMReady && DMALHook(@"SBFloatingDockSuggestionsModel", @"_updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:", @"v@:BB", (IMP)DMAMShownList, (IMP *)&o_DMAMShownList);
        BOOL icons = shown && DMALHook(@"SBFloatingDockSuggestionsViewController", @"_iconForDisplayItem:", @"@@:@", (IMP)DMAMRecentsIcon, (IMP *)&o_DMAMRecentsIcon);
        Ivar iv = class_getInstanceVariable(objc_getClass("SBFloatingDockSuggestionsModel"), "_currentRecentDisplayItems");
        const char *ivt = iv ? ivar_getTypeEncoding(iv) : NULL;
        gDMAMRecentsIvar = (ivt && ivt[0] == '@') ? iv : NULL;
        id item = icons && gDMAMRecentsIvar ? DMAMRecentsItem() : nil;   // (asked only where the recents path is in: every start ran it before, hooks or not)
        gDMAMRecentsPath = item ? 1 : 0;
        if (gDMAMReady) DMLog([NSString stringWithFormat:@"[amdock] its running entry: %@ (recents' list %@, icons %@, their recents %@, display item %@)",
                               gDMAMRecentsPath == 1 ? @"the Dock's recents while shown, else after the Dock's apps" : @"after the Dock's apps", shown ? @"hooked" : @"NOT hooked",
                               icons ? @"hooked" : @"NOT hooked", gDMAMRecentsIvar ? @"read" : @"NOT as read", item ? @"made" : icons && gDMAMRecentsIvar ? @"NOT made" : @"not asked"]);
        // (SpringBoard lays out its Home Screen during its start, on the main thread: the look begins once the main queue runs, 3 s on)
        if (gDMAMReady) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAMStartLook(0); });
    }
    if (!gDMAMReady) return;
    if (!on) { DMAMRunningSync(@"Show in App Library switched off"); DMAMDockTakeOut(@"Show in App Library switched off", NO); }
    else if (gDMAMStarted) { gDMAMListPutIn = nil; DMAMDockCheck(@"Show in App Library switched on"); DMAMRunningSync(@"Show in App Library switched on"); }
}

#if DEBUG
// ---- debug triggers (amdbg_..., from DMRunTrigger): the Dock's state, its menu's actions, typing in the App Library's search, the app-folder scan ----
static UITextField *DMAMLibrarySearchField(void) {   // (the App Library's search field: a text field under a view of the App Library's)
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
            if (![v isKindOfClass:[UITextField class]] || !v.window || v.hidden) continue;
            if ([NSStringFromClass([v class]) isEqualToString:@"SBHSearchTextField"]) return (UITextField *)v;   // (18.5: the App Library's own field class)
            for (UIView *a = v.superview; a; a = a.superview) if ([NSStringFromClass([a class]) containsString:@"Library"]) return (UITextField *)v;
        }
    }
    return nil;
}
static void DMAMDebugScan(void);
static void DMAMDebugTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"amdbg_dock"]) {
        id model = DMAMModel(), dock = DMAMDockList(), icon = gDMALIcon;
        SEL track = NSSelectorFromString(@"isTrackingIcon:"), leaf = NSSelectorFromString(@"leafIconForIdentifier:");
        BOOL tracked = icon && [model respondsToSelector:track] && ((BOOL (*)(id, SEL, id))objc_msgSend)(model, track, icon);
        id byId = [model respondsToSelector:leaf] ? ((id (*)(id, SEL, id))objc_msgSend)(model, leaf, kDMALActMonIdentifier) : nil;
        id ignored = DMCall(DMCall(model, @"rootFolder"), @"ignoredList");
        BOOL inIgnored = icon && [DMAMIconsOf(ignored) indexOfObjectIdenticalTo:icon] != NSNotFound;
        SEL maxSel = NSSelectorFromString(@"maxNumberOfIcons");
        DMLog([NSString stringWithFormat:@"[amdbg] ready %d started %d on %d; record %ld; in the Dock at %ld of %lu (max %@, list %@ %@); model tracks it %d, leafIconForIdentifier %@, in the ignored list %d; room %d",
               gDMAMReady, gDMAMStarted, gDMALOn, (long)DMAMRecordRead(), (long)DMAMDockIndex(), (unsigned long)DMAMIconsOf(dock).count,
               [dock respondsToSelector:maxSel] ? @(((NSUInteger (*)(id, SEL))objc_msgSend)(dock, maxSel)) : @"?", NSStringFromClass([dock class]), DMCall(dock, @"uniqueIdentifier"),
               tracked, byId ? (byId == icon ? @"ours" : NSStringFromClass([byId class])) : @"nil", inIgnored, DMAMDockHasRoom(dock, DMALIcon())]);
        NSArray *models = DMAMRecentsModels(); id m = models.firstObject;
        NSArray *spots = @[@"none", @"the recents", @"after the Dock's apps"];
        DMLog([NSString stringWithFormat:@"[amdbg] running entry: window %d, kept %d, belongs %@ (last put %@); in the Dock's list %d, in the recents %d (path %d, %lu models, recents shown %d, the shown list has ours %d)",
               DMAMWindowExists(), DMAMKept(), spots[DMAMSpotFor(m)], spots[gDMAMSpotDone], gDMAMTemp, gDMAMInRecents, gDMAMRecentsPath, (unsigned long)models.count, DMAMRecentsShownBy(m), DMAMRecentsShowOurs(m)]);
    }
    else if ([cmd isEqualToString:@"amdbg_recents"]) {   // the Dock's recents: each model's shown list (ours at, of), and the Dock's recents view's own list
        for (id m in DMAMRecentsModels()) {
            NSArray *items = DMALItems(DMCall(m, @"currentDisplayItems")); NSInteger at = -1;
            for (NSUInteger i = 0; i < items.count; i++) if (DMAMIsRecentsItem(items[i])) at = (NSInteger)i;
            id vc = DMCall(m, @"delegate"); NSArray *icons = DMAMIconsOf(DMCall(vc, @"suggestionsIconListModel"));
            NSUInteger vi = gDMALIcon ? [icons indexOfObjectIdenticalTo:gDMALIcon] : NSNotFound;
            DMLog([NSString stringWithFormat:@"[amdbg] recents model %p: enabled %d, max %@, shown %lu (ours at %ld); its recents %lu; view %@: %lu icons (ours at %ld), parked %lu",
                   m, DMAMRecentsShownBy(m), [m respondsToSelector:NSSelectorFromString(@"maxSuggestions")] ? [m valueForKey:@"maxSuggestions"] : @"?", (unsigned long)items.count, (long)at,
                   (unsigned long)DMALItems(DMCall(m, @"currentRecentDisplayItems")).count, vc ? NSStringFromClass([vc class]) : @"none", (unsigned long)icons.count,
                   vi == NSNotFound ? -1L : (long)vi, (unsigned long)[DMCall(vc, @"deferredIconUpdates") count]]);
        }
    }
    else if ([cmd hasPrefix:@"amdbg_cmdtab_"]) {   // amdbg_cmdtab_<1|0>: iPadOS's Command-Tab switcher shown (as Command-Tab shows it) / dismissed without a switch, and
                                                   // whether its apps include Activity Monitor (read-only otherwise)
        Class c = objc_getClass("SBCommandTabController");
        id ct = c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? DMCall(c, @"sharedInstance") : nil;
        if (!ct || !DMMSWHasMethod(object_getClass(ct), @"_activateWithForwardDirection:", @"v@:B") || !DMMSWHasMethod(object_getClass(ct), @"dismiss", @"v@:")) { DMLog(@"[amdbg] no Command-Tab controller as read"); return; }
        if ([cmd hasSuffix:@"1"]) ((void (*)(id, SEL, BOOL))objc_msgSend)(ct, NSSelectorFromString(@"_activateWithForwardDirection:"), YES);
        else ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"dismiss"));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id vc = DMALIvarObj(ct, "_commandTabViewController");
            NSArray *items = DMALItems(DMALIvarObj(vc, "_recentDisplayItems")); BOOL ours = NO;
            for (id it in items) if (DMAMIsRecentsItem(it)) ours = YES;
            BOOL visible = DMMSWHasMethod(object_getClass(ct), @"isVisible", @"B@:") && ((BOOL (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"isVisible"));
            DMLog([NSString stringWithFormat:@"[amdbg] Command-Tab: visible %d, %lu apps, Activity Monitor among them %d", visible, (unsigned long)items.count, ours]);
        });
    }
    else if ([cmd isEqualToString:@"amdbg_add"] || [cmd isEqualToString:@"amdbg_keep"]) DMAMKeep(@"debug");
    else if ([cmd hasPrefix:@"amdbg_addat_"]) { if (DMAMDockPutIn([[cmd substringFromIndex:12] integerValue], @"debug")) { DMAMRecordWrite(DMAMDockIndex(), @"debug"); DMAMSaveLayout(); } }
    else if ([cmd isEqualToString:@"amdbg_remove"]) DMAMUnkeep(@"debug");
    else if ([cmd isEqualToString:@"amdbg_sync"]) DMAMRunningSync(@"debug");
    else if ([cmd hasPrefix:@"amdbg_dockrecents_"]) {   // amdbg_dockrecents_<0|1>: Settings' "Show Suggested and Recent Apps in Dock", the way its switch sets it
                                                        // (SBFloatingDockDefaults recentsEnabled; the recents model follows the defaults)
        id d = DMCall(DMCall(objc_getClass("SBDefaults"), @"localDefaults"), @"floatingDockDefaults");
        SEL get = NSSelectorFromString(@"recentsEnabled"), set = NSSelectorFromString(@"setRecentsEnabled:");
        if (![d respondsToSelector:get] || ![d respondsToSelector:set]) { DMLog(@"[amdbg] no floating Dock defaults with recentsEnabled here"); return; }
        BOOL before = ((BOOL (*)(id, SEL))objc_msgSend)(d, get);
        ((void (*)(id, SEL, BOOL))objc_msgSend)(d, set, [[cmd substringFromIndex:18] boolValue]);
        DMLog([NSString stringWithFormat:@"[amdbg] Show Suggested and Recent Apps in Dock: %d -> %d", before, ((BOOL (*)(id, SEL))objc_msgSend)(d, get)]);
    }
    else if ([cmd isEqualToString:@"amdbg_menu"]) {
        for (NSString *loc in @[@"SBIconLocationAppLibrary", @"SBIconLocationFloatingDock", @"SBIconLocationFloatingDockSuggestions"]) {
            NSMutableArray *t = [NSMutableArray array];
            for (UIMenu *sec in DMAMMenu(loc).children) for (UIMenuElement *e in ([sec isKindOfClass:[UIMenu class]] ? sec.children : @[sec])) {
                UIAction *a = [e isKindOfClass:[UIAction class]] ? (UIAction *)e : nil;
                NSString *sub = nil; if (@available(iOS 15.0, *)) sub = a.subtitle;
                [t addObject:[NSString stringWithFormat:@"%@%@%@", e.title, a && (a.attributes & UIMenuElementAttributesDisabled) ? @" (greyed)" : @"", sub.length ? [NSString stringWithFormat:@" \"%@\"", sub] : @""]];
            }
            DMLog([NSString stringWithFormat:@"[amdbg] menu at %@: %@", loc, [t componentsJoinedByString:@" | "]]);
        }
    }
    else if ([cmd hasPrefix:@"amdbg_type_"]) {   // amdbg_type_<text>_<ms>: the App Library's search field gets the text one letter every <ms> ms (as typed)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        NSString *text = q.firstObject ?: @""; double ms = q.count > 1 ? [q[1] doubleValue] : 100.0;
        UITextField *f = DMAMLibrarySearchField();
        if (!f) { DMLog(@"[amdbg] no App Library search field on screen"); return; }
        if (!f.isFirstResponder) [f becomeFirstResponder];
        DMLog([NSString stringWithFormat:@"[amdbg] typing \"%@\" into the App Library's search, a letter every %.0f ms", text, ms]);
        for (NSUInteger i = 0; i < text.length; i++) {
            NSString *ch = [text substringWithRange:NSMakeRange(i, 1)];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.15 + ms / 1000.0 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [f insertText:ch]; });
        }
    }
    else if ([cmd hasPrefix:@"amdbg_back_"]) {   // amdbg_back_<n>_<ms>: <n> backspaces, one every <ms> ms
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        NSInteger n = [q.firstObject integerValue]; double ms = q.count > 1 ? [q[1] doubleValue] : 100.0;
        UITextField *f = DMAMLibrarySearchField();
        if (!f) { DMLog(@"[amdbg] no App Library search field on screen"); return; }
        for (NSInteger i = 0; i < n; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.15 + ms / 1000.0 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [f deleteBackward]; });
    }
    else if ([cmd isEqualToString:@"amdbg_search"]) {   // what the search list shows now: its text, and whether Activity Monitor is in its list
        UITextField *f = DMAMLibrarySearchField();
        DMLog([NSString stringWithFormat:@"[amdbg] search field \"%@\" (first responder %d); the list's last result had Activity Monitor: %d", f.text, f.isFirstResponder, gDMALShown]);
    }
    else if ([cmd isEqualToString:@"amdbg_scan"]) DMAMDebugScan();
    else if ([cmd hasPrefix:@"amdbg_simdrop_"]) {   // amdbg_simdrop_<dock|page>: SpringBoard's own simulated icon drag (its test calls) of our icon view on
                                                   // screen, dropped into the Dock's list or the Home Screen page's -- what SpringBoard's drop does with it
        BOOL toDock = [cmd hasSuffix:@"dock"];
        id drags = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconDragManager");
        Class ivc = objc_getClass("SBIconView"), lvc = objc_getClass("SBIconListView");
        UIView *source = nil, *target = nil;
        id dock = DMAMDockList(), firstPage = [DMCall(DMCall(DMAMModel(), @"rootFolder"), @"lists") firstObject];
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden) continue;
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (!source && ivc && [v isKindOfClass:ivc] && DMALIsOurs(DMCall(v, @"icon")) && v.window) source = v;
                if (!target && lvc && [v isKindOfClass:lvc] && v.window && DMCall(v, @"model") == (toDock ? dock : firstPage)) target = v;
            }
        }
        SEL start = NSSelectorFromString(@"simulateDragStartedFromIconView:"), pause = NSSelectorFromString(@"simulateIconDragWithIdentifier:didPauseAtLocation:inIconListView:");
        SEL drop = NSSelectorFromString(@"simulatePerformIconDropWithIdentifier:inIconListView:"), end = NSSelectorFromString(@"simulateIconDraggingEndedWithIdentifier:");
        if (!source || !target || ![drags respondsToSelector:start] || ![drags respondsToSelector:pause] || ![drags respondsToSelector:drop] || ![drags respondsToSelector:end]) {
            DMLog([NSString stringWithFormat:@"[amdbg] simulated drop: source %@, target %@ (%@), calls %d", source ? DMCall(source, @"location") : @"none", target ? NSStringFromClass([target class]) : @"none", toDock ? @"Dock" : @"page", [drags respondsToSelector:start]]);
            return;
        }
        id ident = ((id (*)(id, SEL, id))objc_msgSend)(drags, start, source);
        DMLog([NSString stringWithFormat:@"[amdbg] simulated drag from %@: %@", DMCall(source, @"location"), ident]);
        if (!ident) return;
        CGPoint at = CGPointMake(CGRectGetMaxX(target.bounds) - 10.0, CGRectGetMidY(target.bounds));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ((void (*)(id, SEL, id, CGPoint, id))objc_msgSend)(drags, pause, ident, at, target);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                ((void (*)(id, SEL, id, id))objc_msgSend)(drags, drop, ident, target);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    ((void (*)(id, SEL, id))objc_msgSend)(drags, end, ident);
                    DMLog([NSString stringWithFormat:@"[amdbg] simulated drop into the %@ done: in the Dock at %ld", toDock ? @"Dock" : @"page", (long)DMAMDockIndex()]);
                });
            });
        });
    }
    else if ([cmd isEqualToString:@"amdbg_views"]) {   // its icon views on screen: where, and what SpringBoard says about dragging them
        Class ivc = objc_getClass("SBIconView");
        id drags = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconDragManager");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (!ivc || ![v isKindOfClass:ivc] || !DMALIsOurs(DMCall(v, @"icon"))) continue;
                SEL can = NSSelectorFromString(@"canBeginDrags"), mgrCan = NSSelectorFromString(@"iconViewCanBeginDrags:");
                BOOL c1 = [v respondsToSelector:can] && ((BOOL (*)(id, SEL))objc_msgSend)(v, can);
                BOOL c2 = [drags respondsToSelector:mgrCan] && ((BOOL (*)(id, SEL, id))objc_msgSend)(drags, mgrCan, v);
                UIDragInteraction *di = DMCall(v, @"dragInteraction");
                id del = DMCall(v, @"delegate"), dragDel = DMCall(v, @"dragDelegate");
                DMLog([NSString stringWithFormat:@"[amdbg] icon view in %@ (%@) at %@: canBeginDrags %d, drag manager says %d, drag interaction %@ enabled %d, delegate %@, drag delegate %@, editing %d",
                       NSStringFromClass([w class]), DMCall(v, @"location"), NSStringFromCGRect([v convertRect:v.bounds toView:nil]), c1, c2, di ? @"yes" : @"no", di.enabled,
                       NSStringFromClass([del class]), NSStringFromClass([dragDel class]),
                       [v respondsToSelector:NSSelectorFromString(@"isEditing")] && ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"isEditing"))]);
            }
        }
    }
    else if ([cmd isEqualToString:@"amdbg_windows"]) {
        NSMutableArray *t = [NSMutableArray array];
        for (DMNativeWindow *w in gNativeWindows) [t addObject:[NSString stringWithFormat:@"%@%@%@", w.title, w.hidden ? @" (hidden)" : @"", w == gNativeActive ? @" (active)" : @""]];
        DMLog([NSString stringWithFormat:@"[amdbg] native windows, back to front: %@; active app %@", [t componentsJoinedByString:@", "], DMNativeActiveApp().title]);
    }
}
// Finder's On My iPad app-folder scan (Finder.h DMFinderAppFoldersScan), step by step with the time each takes, in SpringBoard, off the main thread
// (item 12: 5.2 s on the M1 from Finder, 57 ms for the same calls from a command-line tool as mobile).
static double DMAMms(void) { return CACurrentMediaTime() * 1000.0; }
static void DMAMDebugScan(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableString *out = [NSMutableString string];
        double t0 = DMAMms(), a = DMAMms();
        NSSet *hidden = DMFinderHiddenApps();
        [out appendFormat:@"hidden apps %.1f ms; ", DMAMms() - a];
        a = DMAMms();
        NSArray *proxies = DMCall(DMCall(objc_getClass("LSApplicationWorkspace"), @"defaultWorkspace"), @"allInstalledApplications");
        [out appendFormat:@"allInstalledApplications %lu in %.1f ms; ", (unsigned long)proxies.count, DMAMms() - a];
        SEL infoKey = NSSelectorFromString(@"objectForInfoDictionaryKey:ofClass:"), sharing = NSSelectorFromString(@"fileSharingEnabled"), inPlace = NSSelectorFromString(@"supportsOpenInPlace");
        Class meta = objc_getClass("FPAppMetadata"); SEL custom = NSSelectorFromString(@"_localizedCustomDisplayNameForAppProxy:");
        BOOL askCustom = meta && [meta respondsToSelector:custom];
        double tShare = 0, tPlace = 0, tInfo = 0, tData = 0, tCustom = 0, tName = 0, tNorm = 0, tDir = 0, worst = 0; int cand = 0; NSString *worstWhat = @"";
        for (id proxy in proxies) {
            a = DMAMms(); BOOL share = [proxy respondsToSelector:sharing] && ((BOOL (*)(id, SEL))objc_msgSend)(proxy, sharing); tShare += DMAMms() - a;
            BOOL ok = NO;
            if (share) {
                a = DMAMms();
                if ([proxy respondsToSelector:inPlace]) ok = ((BOOL (*)(id, SEL))objc_msgSend)(proxy, inPlace);
                else { id rec = DMCall(proxy, @"correspondingApplicationRecord"); if (rec && [rec respondsToSelector:inPlace]) ok = ((BOOL (*)(id, SEL))objc_msgSend)(rec, inPlace); }
                tPlace += DMAMms() - a;
            }
            if (!ok) {
                a = DMAMms();
                id v = [proxy respondsToSelector:infoKey] ? ((id (*)(id, SEL, id, Class))objc_msgSend)(proxy, infoKey, @"UISupportsDocumentBrowser", [NSNumber class]) : nil;
                double d = DMAMms() - a; tInfo += d; if (d > worst) { worst = d; worstWhat = @"Info.plist key"; }
                ok = [v isKindOfClass:[NSNumber class]] && [v boolValue];
            }
            if (!ok) continue;
            cand++;
            a = DMAMms(); NSURL *data = DMCall(proxy, @"dataContainerURL"); double d = DMAMms() - a; tData += d; if (d > worst) { worst = d; worstWhat = @"dataContainerURL"; }
            if (![data isKindOfClass:[NSURL class]]) continue;
            a = DMAMms(); NSString *docs = DMFinderNorm([data.path stringByAppendingPathComponent:@"Documents"]); d = DMAMms() - a; tNorm += d; if (d > worst) { worst = d; worstWhat = @"DMFinderNorm"; }
            struct stat st; if (lstat(docs.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) continue;
            if (askCustom) { a = DMAMms(); ((id (*)(id, SEL, id))objc_msgSend)((id)meta, custom, proxy); d = DMAMms() - a; tCustom += d; if (d > worst) { worst = d; worstWhat = @"FPAppMetadata name"; } }
            a = DMAMms(); DMCall(proxy, @"localizedName"); tName += DMAMms() - a;
            a = DMAMms(); DIR *dd = opendir(docs.fileSystemRepresentation); if (dd) { readdir(dd); closedir(dd); } tDir += DMAMms() - a;
        }
        [out appendFormat:@"fileSharingEnabled %.1f, supportsOpenInPlace %.1f, Info.plist key %.1f, dataContainerURL %.1f, DMFinderNorm %.1f, FPAppMetadata name %.1f (asked %d), localizedName %.1f, opendir %.1f ms; %d candidates (%lu hidden apps); slowest single call %.1f ms (%@); total %.1f ms",
            tShare, tPlace, tInfo, tData, tNorm, tCustom, askCustom, tName, tDir, cand, (unsigned long)hidden.count, worst, worstWhat, DMAMms() - t0];
        a = DMAMms(); NSArray *real = DMFinderAppFoldersScan(); double tReal = DMAMms() - a;
        DMLog([NSString stringWithFormat:@"[amdbg] app-folder scan, step by step: %@; then DMFinderAppFoldersScan itself: %lu folders in %.1f ms", out, (unsigned long)real.count, tReal]);
    });
}
#endif
