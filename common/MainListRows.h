// MainListRows.h -- where our rows go in Settings' main list (15-17: PSUIPrefsListController): the Status Bar, Desktop, Windows & Multitasking
// and Dock rows (statusbar/macstatusbarsettings/StatusBarSettingsRow.x, dock/dockmagnificationsettings/DockSettingsRow.x) and MacSettings'
// sidebar rows (macsettings/MacSettings.x, SidebarGroups.x), found by the rows' identifiers, never by a fixed index (Shuffle and PreferenceLoader
// change the list). Every place is worked out from one list of the rows' identifiers (NSString, or NSNull for a row whose identifier is not
// read), so the rules are pure (tools/test-mainlistrows.sh runs them on the Mac).
// 1.7.9 (Settings crash, 17.5.1, 2 Nov: Preferences-2026-11-02-153127.ips): Settings fills its Apple Account row in on a queue of its own while
// the row is already in the list -- -[PSUIPrefsListController updateSpyglassWithCompletion:], called on the main thread as the list is built
// or reloaded (willBecomeActive's reload too), hands -_appleAccountSpecifier to -_setupAppleAccountSpecifier:completion: on
// com.apple.PreferencesUI.PSUIPrefsListController.Loading, which sets about a dozen of its properties over 50-130 ms. Our rows go in at that
// same moment, and reading every row's identifier then read that row's property dictionary while the queue was growing it: -[PSSpecifier
// identifier] -> -[__NSDictionaryM objectForKey:] on storage just freed. So the identifiers are read once per change, on the main thread, from
// the list as it is now (never a copy kept from an earlier hand-out: with Shuffle that was another array, its indexes another list's), and the
// row Settings fills in is never read at all -- told apart by Apple's own pointer to it, which only the main thread sets. No other row of the
// main list is written off the main thread (17.5.1: Settings' search index, Shuffle and the third-party app rows build new rows of their own
// before handing them over). Foundation and the ObjC runtime only.
#pragma once
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ---- the places, from the rows' identifiers (pure) ----
// The first row of that identifier (any case when asked), else NSNotFound.
static inline NSInteger MSBDMLIndexOf(NSArray *ids, NSString *ident, BOOL anyCase) {
    if (![ident isKindOfClass:[NSString class]]) return NSNotFound;
    for (NSUInteger i = 0; i < ids.count; i++) {
        id s = ids[i];
        if ([s isKindOfClass:[NSString class]] && (anyCase ? [s caseInsensitiveCompare:ident] == NSOrderedSame : [s isEqualToString:ident])) return (NSInteger)i;
    }
    return NSNotFound;
}
// The last row of that identifier (exact), else NSNotFound.
static inline NSInteger MSBDMLLastIndexOf(NSArray *ids, NSString *ident) {
    NSInteger found = NSNotFound;
    for (NSUInteger i = 0; i < ids.count; i++) if ([ids[i] isKindOfClass:[NSString class]] && [ids[i] isEqualToString:ident]) found = (NSInteger)i;
    return found;
}
// Where a row of ours goes: right below General, in General's own block -- General, Status Bar, Desktop, Windows & Multitasking, Dock, Control
// Center. `before` / `after`: one of our rows it goes in front of / right after when that is there (both rows insert themselves, in whichever
// order); else in front of Control Center, else right after General, else in front of Accessibility; NSNotFound when none of these is there.
static inline NSInteger MSBDMLAnchor(NSArray *ids, NSString *before, NSString *after) {
    NSInteger cc = NSNotFound, general = NSNotFound, accessibility = NSNotFound, own = NSNotFound;
    for (NSUInteger i = 0; i < ids.count; i++) {
        id ident = ids[i];
        if (![ident isKindOfClass:[NSString class]]) continue;
        if (before && [ident isEqualToString:before]) own = (NSInteger)i;
        if (after && [ident isEqualToString:after]) own = (NSInteger)i + 1;
        if (cc == NSNotFound && [ident caseInsensitiveCompare:@"ControlCenter"] == NSOrderedSame) cc = (NSInteger)i;
        if (general == NSNotFound && [ident caseInsensitiveCompare:@"General"] == NSOrderedSame) general = (NSInteger)i + 1;
        if (accessibility == NSNotFound && [ident caseInsensitiveCompare:@"ACCESSIBILITY"] == NSOrderedSame) accessibility = (NSInteger)i;
    }
    if (own != NSNotFound) return own;
    if (cc != NSNotFound) return cc;
    if (general != NSNotFound) return general;
    return accessibility;
}
// No known row found (an iPadOS whose main list we have not seen: iPadOS 17 tester, 2026-09-26, got no rows at all): near the top instead -- the
// start of the list's second block, below the Apple account -- so the rows always show. `cellTypes`: each row's cell type (0: PSGroupCell).
// 1.8.9.15 (GitHub #27, Settings crashed at launch on iPadOS 17.7.11): only into a list whose rows are there, i.e. one that starts with a group row.
// An empty list, or one that does not start with a group row (Settings has not filled it in yet), gives NSNotFound: inserting at 0 there made the
// table add a row to a section it did not have yet (UITableView "invalid number of sections") and Settings aborted. The row then goes in when the
// list has its rows (-viewDidAppear: / -reloadSpecifiers, which call the insert again).
static inline NSInteger MSBDMLTop(NSArray<NSNumber *> *cellTypes) {
    if (!cellTypes.count || [cellTypes[0] longLongValue] != 0) return NSNotFound;
    for (NSUInteger i = 1; i < cellTypes.count; i++) if ([cellTypes[i] longLongValue] == 0) return (NSInteger)i + 1;
    return 1;
}
// MacSettings puts Accessibility and everything below it in a section of its own (its group row, `groupID`, right before Accessibility). The
// Status Bar and Dock rows add themselves "just before Accessibility", after that group row, which would pull them into the new section: only
// those two rows (`inserted`: the identifiers of the rows being put in) go in front of the group row instead.
static inline BOOL MSBDMLGoesBeforeAccessibilityGroup(NSArray *inserted) {
    if (!inserted.count) return NO;
    for (id i in inserted) if (![i isKindOfClass:[NSString class]] || (![i isEqualToString:@"MAC_STATUS_BAR"] && ![i isEqualToString:@"DOCK_MAGNIFICATION"])) return NO;
    return YES;
}
// ... in front of the group row when `index` is after it and not after Accessibility; else `index` as it is.
static inline NSInteger MSBDMLAccessibilityGroupIndex(NSArray *ids, NSInteger index, NSString *groupID) {
    NSInteger group = NSNotFound, accessibility = NSNotFound;
    for (NSUInteger i = 0; i < ids.count; i++) {
        id ident = ids[i];
        if (![ident isKindOfClass:[NSString class]]) continue;
        if ([ident isEqualToString:groupID]) group = (NSInteger)i;
        else if (group != NSNotFound && accessibility == NSNotFound && [ident caseInsensitiveCompare:@"ACCESSIBILITY"] == NSOrderedSame) accessibility = (NSInteger)i;
    }
    if (group != NSNotFound && accessibility != NSNotFound && index > group && index <= accessibility) return group;
    return index;
}

// Where Optimize Performance goes (1.8.9.2, 26 Nov): directly under Accessibility in Settings' sidebar on 15-17 (NSNotFound when it is
// already there, else right after ACCESSIBILITY, else after Windows & Multitasking / Status Bar via MSBDMLAnchor).
static inline NSInteger MSBDMLOptimizePerformanceAnchor(NSArray *ids) {
    if (MSBDMLIndexOf(ids, @"MAC_OPTIMIZE_PERFORMANCE", NO) != NSNotFound) return NSNotFound;
    NSInteger acc = MSBDMLIndexOf(ids, @"ACCESSIBILITY", YES);
    if (acc != NSNotFound) return acc + 1;
    return MSBDMLAnchor(ids, nil, @"MAC_WINDOWS");
}

// Where Web Apps goes (1.9.0, 291e ADD 1; KT 16 Dec ~09:40 "it should go below accessibility or optimize performance"): directly under our
// Optimize Performance row (itself directly under Accessibility) in Settings' sidebar on 15-17; where Optimize Performance is not listed,
// directly under Accessibility; else after Windows & Multitasking / Status Bar via MSBDMLAnchor. NSNotFound when it is already there.
static inline NSInteger MSBDMLWebAppsAnchor(NSArray *ids) {
    if (MSBDMLIndexOf(ids, @"MAC_WEB_APPS", NO) != NSNotFound) return NSNotFound;
    NSInteger op = MSBDMLIndexOf(ids, @"MAC_OPTIMIZE_PERFORMANCE", NO);
    if (op != NSNotFound) return op + 1;
    NSInteger acc = MSBDMLIndexOf(ids, @"ACCESSIBILITY", YES);
    if (acc != NSNotFound) return acc + 1;
    return MSBDMLAnchor(ids, nil, @"MAC_WINDOWS");
}

// Where Displays goes (1.9.5, KT 23 Dec: not among the rows used more often; under Web Apps, there only while a display is connected): directly under
// Web Apps; without it under Optimize Performance, else under Accessibility, else after Windows & Multitasking / Status Bar via MSBDMLAnchor.
// NSNotFound when it is already there.
static inline NSInteger MSBDMLDisplaysAnchor(NSArray *ids) {
    if (MSBDMLIndexOf(ids, @"MAC_DISPLAYS", NO) != NSNotFound) return NSNotFound;
    NSInteger web = MSBDMLIndexOf(ids, @"MAC_WEB_APPS", NO);
    if (web != NSNotFound) return web + 1;
    return MSBDMLWebAppsAnchor(ids);
}

// Where Mac Lock Screen goes (1.8.9.5): directly above iPadOS's Home Screen row in Settings' sidebar on 15-17 (HOME_SCREEN_DOCK on 15/16,
// HOME_SCREEN on 17), in the same group as it; NSNotFound when it is already there, else right after Display & Brightness, else via MSBDMLAnchor
// kept before MacSettings' Accessibility group.
static inline NSInteger MSBDMLLockScreenAnchor(NSArray *ids) {
    if (MSBDMLIndexOf(ids, @"MAC_LOCK_SCREEN", NO) != NSNotFound) return NSNotFound;
    for (NSString *hs in @[@"HOME_SCREEN_DOCK", @"HOME_SCREEN", @"com.apple.HomeScreenSettings"]) {
        NSInteger i = MSBDMLIndexOf(ids, hs, YES);
        if (i != NSNotFound) return i;
    }
    NSInteger disp = MSBDMLIndexOf(ids, @"DISPLAY", YES);
    if (disp != NSNotFound) return disp + 1;
    NSInteger fb = MSBDMLAnchor(ids, nil, @"MAC_WINDOWS");
    return fb == NSNotFound ? NSNotFound : MSBDMLAccessibilityGroupIndex(ids, fb, @"MAC_SETTINGS_ACCESSIBILITY_GROUP");
}

// ---- the identifiers, read from the list on the iPad ----
// The row Settings is filling in (or may fill in) on its own queue: the list's -_appleAccountSpecifier (a plain getter of its ivar), when the
// list has that call with its type; else nil (nothing to leave out). Main thread.
static inline id MSBDMLFilledRow(id list) {
    SEL s = NSSelectorFromString(@"_appleAccountSpecifier");
    Method m = list ? class_getInstanceMethod(object_getClass(list), s) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t || t[0] != '@' || method_getNumberOfArguments(m) != 2) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(list, s);
}
// The list as it is now, without asking for it (asking -specifiers in the middle of one of the list's own changes can build it again): the
// controller's own _specifiers; nil when it has none.
static inline NSArray *MSBDMLLive(id list) {
    Ivar iv = list ? class_getInstanceVariable(object_getClass(list), "_specifiers") : NULL;
    id s = iv ? object_getIvar(list, iv) : nil;
    return [s isKindOfClass:[NSArray class]] ? s : nil;
}
// Each row's identifier (NSString), or NSNull: the row Settings is filling in (never touched), or a row without one. Main thread.
static inline NSArray *MSBDMLIdentifiers(id list, NSArray *specs) {
    id filled = MSBDMLFilledRow(list);
    SEL identSel = NSSelectorFromString(@"identifier");
    NSMutableArray *ids = [NSMutableArray arrayWithCapacity:specs.count];
    for (id sp in specs) {
        id i = sp != filled && [sp respondsToSelector:identSel] ? ((id (*)(id, SEL))objc_msgSend)(sp, identSel) : nil;
        [ids addObject:[i isKindOfClass:[NSString class]] ? i : [NSNull null]];
    }
    return ids;
}
// Whether a row may be read (not the row Settings is filling in). Main thread.
static inline BOOL MSBDMLReadable(id list, id sp) { return sp && sp != MSBDMLFilledRow(list); }
// Each row's cell type (an instance variable of the row, never its properties): -1 for the row Settings is filling in. Main thread.
static inline NSArray<NSNumber *> *MSBDMLCellTypes(id list, NSArray *specs) {
    id filled = MSBDMLFilledRow(list);
    SEL ct = NSSelectorFromString(@"cellType");
    NSMutableArray *o = [NSMutableArray arrayWithCapacity:specs.count];
    for (id sp in specs) [o addObject:@(sp != filled && [sp respondsToSelector:ct] ? ((long long (*)(id, SEL))objc_msgSend)(sp, ct) : -1)];
    return o;
}
// The first row of that identifier (any case when asked), else nil -- never the row Settings is filling in. Main thread.
static inline id MSBDMLRowFor(id list, NSArray *specs, NSString *ident, BOOL anyCase) {
    NSInteger i = MSBDMLIndexOf(MSBDMLIdentifiers(list, specs), ident, anyCase);
    return i == NSNotFound ? nil : specs[(NSUInteger)i];
}

// ---- safe main-list mutations (GitHub #27 root fix) ----
// Exact section count Apple's -[PSListController _createGroupIndices:] computes from _specifiers: 0 when empty; otherwise each
// PSGroupCell (cellType == 0) starts a section, plus an implicit leading section if cellTypes[0] != 0. Unread rows (-1) are not groups.
static inline NSInteger MSBDMLGroupCount(NSArray<NSNumber *> *cellTypes) {
    if (!cellTypes.count) return 0;
    NSInteger groups = ([cellTypes[0] longLongValue] == 0) ? 0 : 1;
    for (NSNumber *n in cellTypes) if ([n longLongValue] == 0) groups++;
    return groups;
}
// Pure rule: whether calling -[PSListController insertSpecifier:atIndex:animated:] (which runs UITableView beginUpdates/endUpdates)
// is guaranteed not to hit _Bug_Detected_In_Client_Of_UITableView_Invalid_Number_Of_Sections:. Requires a non-empty list starting with
// a group row, 0 < index <= count (index == 0 before a leading group injects a synthetic section), synced _groups, and a mounted,
// laid-out table whose cached section count matches _specifiers.
static inline BOOL MSBDMLCanInsertAnimated(NSInteger index, NSArray<NSNumber *> *cellTypes, NSInteger cachedGroups, NSInteger tableSections, BOOL tableInWindow) {
    if (!cellTypes.count || [cellTypes[0] longLongValue] != 0) return NO;
    if (index <= 0 || index > (NSInteger)cellTypes.count) return NO;
    NSInteger groups = MSBDMLGroupCount(cellTypes);
    if (groups <= 0) return NO;
    if (cachedGroups != groups) return NO;
    if (!tableInWindow) return NO;
    if (tableSections != groups) return NO;
    return YES;
}
static inline BOOL MSBDMLHasVoidNoArg(id obj, SEL sel) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && t[0] == 'v' && method_getNumberOfArguments(m) == 2;
}
static inline BOOL MSBDMLHasVoidOneObj(id obj, SEL sel) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    return t && t[0] == 'v' && method_getNumberOfArguments(m) == 3;
}
static inline NSInteger MSBDMLCachedGroupCount(id list) {
    Ivar iv = list ? class_getInstanceVariable(object_getClass(list), "_groups") : NULL;
    id g = iv ? object_getIvar(list, iv) : nil;
    return [g isKindOfClass:[NSArray class]] ? (NSInteger)[(NSArray *)g count] : -1;
}
static inline id MSBDMLTableObject(id list) {
    Ivar iv = list ? class_getInstanceVariable(object_getClass(list), "_table") : NULL;
    return iv ? object_getIvar(list, iv) : nil;
}
static inline BOOL MSBDMLTableReady(id list) {
    id t = MSBDMLTableObject(list);
    if (!t) return NO;
    SEL winSel = NSSelectorFromString(@"window");
    if (![t respondsToSelector:winSel]) return NO;
    if (!((id (*)(id, SEL))objc_msgSend)(t, winSel)) return NO;
    SEL visSel = NSSelectorFromString(@"visibleCells");
    if ([t respondsToSelector:visSel]) {
        id vis = ((id (*)(id, SEL))objc_msgSend)(t, visSel);
        if ([vis isKindOfClass:[NSArray class]] && [(NSArray *)vis count] == 0) return NO;
    }
    return YES;
}
static inline NSInteger MSBDMLTableSections(id list) {
    id t = MSBDMLTableObject(list);
    SEL secSel = NSSelectorFromString(@"numberOfSections");
    if (!t || ![t respondsToSelector:secSel]) return -1;
    Method m = class_getInstanceMethod(object_getClass(t), secSel);
    const char *te = m ? method_getTypeEncoding(m) : NULL;
    if (!te || (te[0] != 'q' && te[0] != 'i' && te[0] != 'l') || method_getNumberOfArguments(m) != 2) return -1;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(t, secSel);
}
// Rebuild _groups from cellType ivars only (never prepareSpecifiersMetadata, which reads -identifier on every row including the Apple
// Account row being filled off the main thread) and reload the table cleanly.
static inline void MSBDMLSyncGroupsAndReload(id list) {
    if (!list) return;
    SEL cg = NSSelectorFromString(@"createGroupIndices");
    if (MSBDMLHasVoidNoArg(list, cg)) ((void (*)(id, SEL))objc_msgSend)(list, cg);
    SEL rl = NSSelectorFromString(@"reload");
    if (MSBDMLHasVoidNoArg(list, rl)) {
        ((void (*)(id, SEL))objc_msgSend)(list, rl);
    } else {
        id t = MSBDMLTableObject(list);
        SEL rd = NSSelectorFromString(@"reloadData");
        if (MSBDMLHasVoidNoArg(t, rd)) ((void (*)(id, SEL))objc_msgSend)(t, rd);
    }
}
// If _groups already existed when -specifiers mutated the list (adding a group row or dropping banners), bring _groups and _table back
// in step right away. During cold viewDidLoad _groups is nil (-1) so viewDidLoad handles it once with zero extra work.
static inline void MSBDMLSyncIfGroupsStale(id list, NSArray *specs) {
    NSInteger cached = MSBDMLCachedGroupCount(list);
    if (cached < 0) return;
    NSInteger want = MSBDMLGroupCount(MSBDMLCellTypes(list, specs));
    if (cached != want) MSBDMLSyncGroupsAndReload(list);
}
// Safe single-row insert into Settings' main list: uses animated insertSpecifier:atIndex:animated:NO only when the list and table are
// mounted, laid out, and section-synced; otherwise splices directly into _specifiers and syncs _groups + table via reload (never
// running UITableView beginUpdates/endUpdates on an unmounted or drifted table). Returns YES if inserted.
static inline BOOL MSBDMLInsertRow(id list, id row, NSInteger index, NSString *accessibilityGroupID) {
    if (!list || !row) return NO;
    NSArray *live = MSBDMLLive(list);
    NSArray<NSNumber *> *types = MSBDMLCellTypes(list, live);
    if (!types.count || [types[0] longLongValue] != 0) return NO;
    BOOL ready = MSBDMLTableReady(list);
    NSInteger tsec = ready ? MSBDMLTableSections(list) : -1;
    if (MSBDMLCanInsertAnimated(index, types, MSBDMLCachedGroupCount(list), tsec, ready)) {
        SEL ins = NSSelectorFromString(@"insertSpecifier:atIndex:animated:");
        if ([list respondsToSelector:ins]) {
            ((void (*)(id, SEL, id, NSInteger, BOOL))objc_msgSend)(list, ins, row, index, NO);
            return YES;
        }
    }
    if (![live isKindOfClass:[NSMutableArray class]]) return NO;
    NSInteger at = index;
    if (accessibilityGroupID && MSBDMLGoesBeforeAccessibilityGroup(MSBDMLIdentifiers(list, @[row]))) {
        at = MSBDMLAccessibilityGroupIndex(MSBDMLIdentifiers(list, live), at, accessibilityGroupID);
    }
    if (at < 1) at = 1;
    if (at > (NSInteger)live.count) at = (NSInteger)live.count;
    [(NSMutableArray *)live insertObject:row atIndex:(NSUInteger)at];
    SEL addID = NSSelectorFromString(@"_addIdentifierForSpecifier:");
    if (MSBDMLHasVoidOneObj(list, addID)) ((void (*)(id, SEL, id))objc_msgSend)(list, addID, row);
    MSBDMLSyncGroupsAndReload(list);
    return YES;
}
// Safe single-row removal from Settings' main list: avoids beginUpdates/endUpdates when unmounted or drifted, never removes index 0.
static inline BOOL MSBDMLRemoveRow(id list, id spec) {
    if (!list || !spec) return NO;
    NSArray *live = MSBDMLLive(list);
    NSUInteger idx = [live indexOfObjectIdenticalTo:spec];
    if (idx == NSNotFound || idx == 0) return NO;
    NSArray<NSNumber *> *types = MSBDMLCellTypes(list, live);
    BOOL ready = MSBDMLTableReady(list);
    NSInteger tsec = ready ? MSBDMLTableSections(list) : -1;
    if (MSBDMLCanInsertAnimated((NSInteger)idx, types, MSBDMLCachedGroupCount(list), tsec, ready)) {
        SEL rem = NSSelectorFromString(@"removeSpecifier:animated:");
        if ([list respondsToSelector:rem]) {
            ((void (*)(id, SEL, id, BOOL))objc_msgSend)(list, rem, spec, NO);
            return YES;
        }
    }
    if (![live isKindOfClass:[NSMutableArray class]]) return NO;
    [(NSMutableArray *)live removeObjectAtIndex:idx];
    SEL remID = NSSelectorFromString(@"_removeIdentifierForSpecifier:");
    if (MSBDMLHasVoidOneObj(list, remID)) ((void (*)(id, SEL, id))objc_msgSend)(list, remID, spec);
    MSBDMLSyncGroupsAndReload(list);
    return YES;
}
// ---- Settings' own group of updates ----
// When an app is installed or removed, Settings takes app rows out and puts others in between one -beginUpdates and -endUpdates of the table
// (-displayIdentifiersChanged, -refresh3rdPartyBundles, the block of -reloadAsyncSpecifiersWithCompletion:; read on 16.7.7 and 17.5.1). The guard
// below took such an insert over while the list was behind one of Settings' pages, and its reload in the middle of the group made the table count
// the rows twice: "invalid number of rows", Settings aborted (16.6, Preferences-2026-12-23-175209.ips). Inside a group the rows are Settings' own
// to put in; only a list that was out of step before the group began is still put right by the guard. MacSettings.x tells of both ends of a group.
static const void *kMSBDMLUpdatesKey = &kMSBDMLUpdatesKey;   // (on the table: how many groups are open, 0 = none)
static const void *kMSBDMLUpdatesOffKey = &kMSBDMLUpdatesOffKey;   // (on the table: the list was out of step when the outermost one began)
static inline NSInteger MSBDMLUpdatesOpen(id table) { return table ? [objc_getAssociatedObject(table, kMSBDMLUpdatesKey) integerValue] : 0; }
static inline void MSBDMLUpdatesBegin(id list, id table) {   // (before Apple's -beginUpdates)
    if (!table) return;
    NSInteger open = MSBDMLUpdatesOpen(table);
    if (!open) {
        NSInteger groups = MSBDMLGroupCount(MSBDMLCellTypes(list, MSBDMLLive(list)));
        BOOL off = MSBDMLCachedGroupCount(list) != groups || MSBDMLTableSections(list) != groups;
        objc_setAssociatedObject(table, kMSBDMLUpdatesOffKey, off ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    objc_setAssociatedObject(table, kMSBDMLUpdatesKey, @(open + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static inline void MSBDMLUpdatesEnd(id table) {   // (before Apple's -endUpdates)
    NSInteger open = MSBDMLUpdatesOpen(table);
    if (open > 0) objc_setAssociatedObject(table, kMSBDMLUpdatesKey, open > 1 ? @(open - 1) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static inline BOOL MSBDMLInSettingsUpdate(id list) {
    id t = MSBDMLTableObject(list);
    return MSBDMLUpdatesOpen(t) > 0 && ![objc_getAssociatedObject(t, kMSBDMLUpdatesOffKey) boolValue];
}
// Guard for MacSettings' insertContiguousSpecifiers:atIndex:animated: hook: if _groups or _table has drifted from _specifiers (or the
// table is not yet mounted/laid out), splice the batch directly and sync via createGroupIndices + reload instead of letting %orig run
// UITableView endUpdates into an Invalid_Number_Of_Sections abort. Returns YES when handled here, NO when safe to call %orig.
static inline BOOL MSBDMLInsertBatchIfDrifted(id list, NSArray *specs, NSInteger index) {
    if (!list || !specs.count || MSBDMLInSettingsUpdate(list)) return NO;
    NSArray *live = MSBDMLLive(list);
    if (![live isKindOfClass:[NSMutableArray class]]) return NO;
    NSArray<NSNumber *> *types = MSBDMLCellTypes(list, live);
    if (!types.count || [types[0] longLongValue] != 0) return NO;
    BOOL ready = MSBDMLTableReady(list);
    NSInteger tsec = ready ? MSBDMLTableSections(list) : -1;
    NSInteger groups = MSBDMLGroupCount(types);
    NSInteger cached = MSBDMLCachedGroupCount(list);
    if (ready && cached == groups && tsec == groups && index > 0 && index <= (NSInteger)live.count) return NO;
    NSInteger at = index;
    if (at < 0) at = 0;
    if (at > (NSInteger)live.count) at = (NSInteger)live.count;
    // Never insert a non-group row at index 0 in front of the leading group row.
    if (at == 0) {
        NSArray<NSNumber *> *st = MSBDMLCellTypes(list, @[specs[0]]);
        if (st.count && [st[0] longLongValue] != 0) at = 1;
    }
    NSMutableArray *mlive = (NSMutableArray *)live;
    SEL addID = NSSelectorFromString(@"_addIdentifierForSpecifier:");
    BOOL canAddID = MSBDMLHasVoidOneObj(list, addID);
    for (NSUInteger i = 0; i < specs.count; i++) {
        id sp = specs[i];
        [mlive insertObject:sp atIndex:(NSUInteger)at + i];
        if (canAddID) ((void (*)(id, SEL, id))objc_msgSend)(list, addID, sp);
    }
    MSBDMLSyncGroupsAndReload(list);
    return YES;
}
