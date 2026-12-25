// common/AppMenuRules.h -- the app's own menus in the menu bar (1.8.5 item 3): which menu a command of the app in front goes in, the menus' order,
// and how its shortcut reads (Mac-tested: tools/test-appmenus.m). Shared by MacAppBridge (in the app: it sorts its commands) and SpringBoard (it
// lays the titles out). Foundation only.
//
// Where a command comes from: the app's own key commands (UIKeyCommand, every responder from the one typing up to the app; the same list iPadOS's
// shortcut overlay shows while Cmd is held) and, where the app builds a main menu (UIMenuBuilder, iPadOS 15 on), that menu's commands, under the
// menu the app put them in. A command goes in:
//   1. the menu the app put it in, when that is one of Apple's standard menus (File, Edit, Format, View, Window...) -- MSBDAppMenuForMenuID;
//   2. else, for an app with a curated map (Safari), the map's menu (by the command's action or title) -- MSBDAppMenuCurated;
//   3. else the first rule of MSBDAppMenuForTitle that its title matches (File: New, Open, Close, Save, Print...; History: Back, Forward...);
//   4. else "Actions", the app's commands that fit nowhere else.
// Edit is ours (statusbar's Edit menu: Undo, Redo, Cut, Copy, Paste, Select All, Find): the app's Edit commands that ours already has are left
// out, the others are added under ours (MSBDAppMenuOursHas). Our Go and Window menus stay ours: the app's Window commands (tabs, windows) go in
// "Tabs" for a browser, else in "Window" items of View.
//
// An app that is not in English (556): its titles say nothing to rules 2 and 3, so its commands are sorted by what they are first -- the menu the
// app put them in, their action's name (code is written in English everywhere) and Apple's standard shortcuts: MSBDAppMenuForIn, at the end.
#pragma once
#import <Foundation/Foundation.h>
#include "AppleWords.h"

// (Keys, not shown words: the app's process sends them and SpringBoard's compares them, each in its own language. They stay as they are; a
//  translation goes where the bar draws a title.)
// The app menus' titles, in the bar's order (after the app's name; File before our Edit, the rest after it and before our Go and Window).
#define kMSBDAppMenuFile      @"File"
#define kMSBDAppMenuEdit      @"Edit"
#define kMSBDAppMenuFormat    @"Format"
#define kMSBDAppMenuView      @"View"
#define kMSBDAppMenuHistory   @"History"
#define kMSBDAppMenuBookmarks @"Bookmarks"
#define kMSBDAppMenuTabs      @"Tabs"
#define kMSBDAppMenuActions   @"Actions"
static inline NSArray<NSString *> *MSBDAppMenuOrder(void) {
    return @[kMSBDAppMenuFile, kMSBDAppMenuEdit, kMSBDAppMenuFormat, kMSBDAppMenuView, kMSBDAppMenuHistory, kMSBDAppMenuBookmarks, kMSBDAppMenuTabs, kMSBDAppMenuActions];
}
#define kMSBDAppMenuMaxItems 24   // (rows per menu: more is cut, the app's first ones kept)

// A row's key: FNV-1a of what its command is (title, action, key, modifiers), the same in every snapshot while the app offers that command -- a
// row shown from an older snapshot still finds its command, and one the app no longer offers finds none (review 1.8.5 H1). 0 is never a key.
static inline uint32_t MSBDAppMenuKey(NSString *what) {
    uint32_t h = 2166136261u;
    for (const char *c = what.UTF8String ?: ""; *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; }
    return h ?: 1;
}
// A picked row as SpringBoard sends it (the notify state of "menuact.<hash>"): its key above, the app process's nonce below. The nonce is only in
// the app's answer, in its own container: a row from a process that has gone (the app relaunched) or from anyone but SpringBoard is refused (M1, L2).
static inline uint64_t MSBDAppMenuActState(uint32_t key, uint32_t nonce) { return ((uint64_t)key << 32) | nonce; }
static inline uint32_t MSBDAppMenuActKey(uint64_t state) { return (uint32_t)(state >> 32); }
static inline uint32_t MSBDAppMenuActNonce(uint64_t state) { return (uint32_t)(state & 0xFFFFFFFFu); }
#define kMSBDAppMenuSlots 7       // (titles of the app's own menus the bar can show: every one but Edit, which is ours and needs none -- review L7)

// View with anything in front (309, KT 17 Dec: Settings had no View menu, so Fix View to First Page could not be reached with it in front). As on
// a Mac, the bar has a View menu whatever is in front: an app's own View menu takes Fix View to First Page at its end under a divider (the
// opener, statusbar/AppMenus.h); our Finder window's and the desktop's View menus are the bar's own View title and have it already. Where the
// iPad's bar shows no View for what is in front (an app with no View menu of its own, every app with Show Apps' Own Menus off, our TextEdit,
// Activity Monitor or Display Settings, the Home Screen with Finder off), a View menu of ours goes in among the app's titles, in a slot of its
// own. Not on another display's bar: the Home Screen Fix View to First Page keeps is the iPad's. titlesShown: the bar lays titles out at all
// (the app's name had room; locked, none).
static inline BOOL MSBDAppMenuOursView(BOOL tvBar, BOOL finderView, BOOL desktopView, BOOL titlesShown) {
    return !tvBar && !finderView && !desktopView && titlesShown;
}
// The titles with View of ours where a Mac's View goes in the bar's order (MSBDAppMenuOrder: after File, Edit and Format, before History,
// Bookmarks, Tabs and Actions); as they are when View is one of them already (the app's own) or no slot is left (never with every title but
// View: that is one less than the slots).
static inline NSArray<NSString *> *MSBDAppMenuTitlesWithView(NSArray<NSString *> *titles) {
    if (!titles) titles = @[];
    if ([titles containsObject:kMSBDAppMenuView] || titles.count >= kMSBDAppMenuSlots) return titles;
    NSArray<NSString *> *order = MSBDAppMenuOrder();
    NSUInteger viewAt = [order indexOfObject:kMSBDAppMenuView], at = titles.count;
    for (NSUInteger i = 0; i < titles.count; i++) {
        NSUInteger o = [order indexOfObject:titles[i]];
        if (o != NSNotFound && o > viewAt) { at = i; break; }
    }
    NSMutableArray<NSString *> *with = [titles mutableCopy];
    [with insertObject:kMSBDAppMenuView atIndex:at];
    return with;
}

// 1. Apple's standard menu identifiers (UIMenuIdentifier) -> our menu. nil: not a standard one (the app's own menu: its title decides, or rules 2-4).
static inline NSString *MSBDAppMenuForMenuID(NSString *menuID) {
    if (!menuID.length) return nil;
    static NSDictionary<NSString *, NSString *> *map;
    if (!map) map = @{
        @"com.apple.menu.file": kMSBDAppMenuFile, @"com.apple.menu.new-scene": kMSBDAppMenuFile, @"com.apple.menu.close": kMSBDAppMenuFile,
        @"com.apple.menu.print": kMSBDAppMenuFile, @"com.apple.menu.document": kMSBDAppMenuFile, @"com.apple.menu.open-recent": kMSBDAppMenuFile,
        @"com.apple.menu.edit": kMSBDAppMenuEdit, @"com.apple.menu.undo-redo": kMSBDAppMenuEdit, @"com.apple.menu.standard-edit": kMSBDAppMenuEdit,
        @"com.apple.menu.find": kMSBDAppMenuEdit, @"com.apple.menu.replace": kMSBDAppMenuEdit, @"com.apple.menu.share": kMSBDAppMenuFile,
        @"com.apple.menu.text-style": kMSBDAppMenuFormat, @"com.apple.menu.spelling": kMSBDAppMenuEdit, @"com.apple.menu.spelling-panel": kMSBDAppMenuEdit,
        @"com.apple.menu.spelling-options": kMSBDAppMenuEdit, @"com.apple.menu.substitutions": kMSBDAppMenuEdit, @"com.apple.menu.substitutions-panel": kMSBDAppMenuEdit,
        @"com.apple.menu.substitution-options": kMSBDAppMenuEdit, @"com.apple.menu.transformations": kMSBDAppMenuEdit, @"com.apple.menu.speech": kMSBDAppMenuEdit,
        @"com.apple.menu.lookup": kMSBDAppMenuEdit, @"com.apple.menu.learn": kMSBDAppMenuEdit,
        @"com.apple.menu.format": kMSBDAppMenuFormat, @"com.apple.menu.font": kMSBDAppMenuFormat, @"com.apple.menu.text-size": kMSBDAppMenuFormat,
        @"com.apple.menu.text-color": kMSBDAppMenuFormat, @"com.apple.menu.text-stylepasteboard": kMSBDAppMenuFormat, @"com.apple.menu.text": kMSBDAppMenuFormat,
        @"com.apple.menu.writing-direction": kMSBDAppMenuFormat, @"com.apple.menu.alignment": kMSBDAppMenuFormat,
        @"com.apple.menu.view": kMSBDAppMenuView, @"com.apple.menu.toolbar": kMSBDAppMenuView, @"com.apple.menu.sidebar": kMSBDAppMenuView,
        @"com.apple.menu.fullscreen": kMSBDAppMenuView, @"com.apple.menu.inspector": kMSBDAppMenuView,
        @"com.apple.menu.window": kMSBDAppMenuTabs, @"com.apple.menu.minimize-and-zoom": kMSBDAppMenuTabs, @"com.apple.menu.bring-all-to-front": kMSBDAppMenuTabs,
    };
    NSString *m = map[menuID];
    if (m) return m;
    if ([menuID hasPrefix:@"com.apple.menu.application"] || [menuID hasPrefix:@"com.apple.menu.about"] || [menuID hasPrefix:@"com.apple.menu.preferences"]
        || [menuID hasPrefix:@"com.apple.menu.services"] || [menuID hasPrefix:@"com.apple.menu.hide"] || [menuID hasPrefix:@"com.apple.menu.quit"]
        || [menuID hasPrefix:@"com.apple.menu.help"] || [menuID isEqualToString:@"com.apple.menu.root"] || [menuID isEqualToString:@"com.apple.menu.main"])
        return @"";   // (the app-name and Help menus: ours has About, Settings and Force Quit; Help has nothing here -- left out)
    return nil;
}

// A title compared without case, its trailing "…" or "..." and surrounding spaces.
static inline NSString *MSBDAppMenuNorm(NSString *t) {
    NSString *s = [[t ?: @"" lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([s hasSuffix:@"…"] || [s hasSuffix:@"."]) s = [s substringToIndex:s.length - 1];
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}
static inline BOOL MSBDAMStarts(NSString *s, NSArray<NSString *> *words) {
    for (NSString *w in words) if ([s isEqualToString:w] || [s hasPrefix:[w stringByAppendingString:@" "]]) return YES;
    return NO;
}
static inline BOOL MSBDAMHas(NSString *s, NSArray<NSString *> *words) {
    for (NSString *w in words) {
        NSRange r = [s rangeOfString:w];
        if (r.location == NSNotFound) continue;
        BOOL startOK = r.location == 0 || [[NSCharacterSet letterCharacterSet] characterIsMember:[s characterAtIndex:r.location - 1]] == NO;
        NSUInteger end = NSMaxRange(r);
        BOOL endOK = end == s.length || [[NSCharacterSet letterCharacterSet] characterIsMember:[s characterAtIndex:end]] == NO;
        if (startOK && endOK) return YES;   // (whole words: "tab" in "Show All Tabs" is "tabs", matched by the list's own "tabs")
    }
    return NO;
}

// 3. By the command's title (English; an app in another language is sorted by MSBDAppMenuForIn below, which reads the action's name by these rules).
static inline NSString *MSBDAppMenuForTitle(NSString *title) {
    NSString *s = MSBDAppMenuNorm(title);
    if (!s.length) return nil;
    // Edit first: these are what our Edit menu is for (whatever else their title says)
    // ("delete" is not one: "Delete Message" deletes what the app has open, not the selection -- never under our Find, MSBDAppMenuDestructive)
    if (MSBDAMStarts(s, @[@"undo", @"redo", @"cut", @"copy", @"paste", @"select all", @"find", @"find and replace", @"replace",
                          @"use selection for find", @"jump to selection", @"emoji & symbols", @"spelling", @"check spelling", @"start dictation", @"paste and match style",
                          @"paste and go", @"paste and search"]))
        return kMSBDAppMenuEdit;
    // History before File and Tabs: "Reopen Closed Tab", "Reopen Last Closed Window", "Show History" are history
    if (MSBDAMStarts(s, @[@"back", @"go back", @"forward", @"go forward", @"home", @"reopen", @"show history", @"history", @"clear history", @"recently closed"])
        || MSBDAMHas(s, @[@"history"]))
        return kMSBDAppMenuHistory;
    if (MSBDAMHas(s, @[@"bookmark", @"bookmarks", @"reading list", @"favorites", @"favourites"]))
        return kMSBDAppMenuBookmarks;
    if (MSBDAMStarts(s, @[@"new", @"open", @"close", @"save", @"save as", @"print", @"export", @"import", @"share", @"rename", @"move to", @"download",
                          @"downloads", @"show downloads", @"revert", @"send", @"attach", @"email", @"mail", @"duplicate"]))
        return kMSBDAppMenuFile;
    if (MSBDAMHas(s, @[@"tab", @"tabs", @"tab overview", @"tab group", @"tab groups"]) || MSBDAMStarts(s, @[@"next window", @"previous window", @"switch to"]))
        return kMSBDAppMenuTabs;
    if (MSBDAMStarts(s, @[@"bold", @"italic", @"underline", @"strikethrough", @"indent", @"outdent", @"increase indent", @"decrease indent", @"align",
                          @"heading", @"subheading", @"title", @"body", @"monostyled", @"checklist", @"bulleted list", @"dashed list", @"numbered list",
                          @"table", @"block quote", @"font", @"bigger", @"smaller", @"text size", @"style"]))
        return kMSBDAppMenuFormat;
    if (MSBDAMStarts(s, @[@"zoom in", @"zoom out", @"zoom", @"actual size", @"reload", @"reload page", @"refresh", @"stop", @"stop loading", @"show", @"hide",
                          @"toggle", @"enter full screen", @"exit full screen", @"full screen", @"reader", @"show reader", @"view", @"sort", @"sort by",
                          @"make text bigger", @"make text smaller", @"increase", @"decrease", @"scroll", @"page up", @"page down", @"go to top", @"go to bottom",
                          @"jump", @"focus", @"collapse", @"expand", @"as icons", @"as list"])
        || MSBDAMHas(s, @[@"sidebar", @"toolbar", @"reader", @"full screen", @"zoom", @"text size"]))
        return kMSBDAppMenuView;
    return nil;
}

// What our Edit menu has already (statusbar's DMOpenEditMenu): those of the app's Edit commands are not added again.
static inline BOOL MSBDAppMenuOursHas(NSString *title) {
    NSString *s = MSBDAppMenuNorm(title);
    return [@[@"undo", @"redo", @"cut", @"copy", @"paste", @"select all", @"find"] containsObject:s] || [s hasPrefix:@"undo "] || [s hasPrefix:@"redo "];
}

// ... or its shortcut is one of ours (Reynard's "Find in Page" ⌘F is our Find…): the hint as MSBDAppMenuHint writes it.
static inline BOOL MSBDAppMenuOursHasHint(NSString *hint) {
    return hint.length && [@[@"⌘Z", @"⇧⌘Z", @"⌘X", @"⌘C", @"⌘V", @"⌘A", @"⌘F"] containsObject:hint];
}

// Our Calculator (iPadOS 15-17, calculatorapp/): its modes and RPN Mode go in View, as macOS Calculator's View menu has them (the version after
// 1.8.9.9, 198-F4: by their titles alone they fell into Actions). Hold switch (ONE for the item): 0 = 1.8.9.9, the rules by title.
#ifndef MSBD_CALC_VIEW_MENU
#define MSBD_CALC_VIEW_MENU 1
#endif
#define kMSBDCalculatorBundle @"com.besiktasliseba.calculator"

// 2. Curated maps: an app whose shortcuts are known (Safari, our Calculator), by its command's action (selector name) first, then its title. nil:
//    not in the map.
static inline NSString *MSBDAppMenuCurated(NSString *bundle, NSString *action, NSString *title) {
    if (MSBD_CALC_VIEW_MENU && [bundle isEqualToString:kMSBDCalculatorBundle]) {   // (its modes send kbdView:; kbdCmd: by title is a Calculator from before that)
        NSString *s = MSBDAppMenuNorm(title);
        if ([action isEqualToString:@"kbdView:"]) return kMSBDAppMenuView;   // (its modes' own action, whatever their titles say)
        if ([[action lowercaseString] isEqualToString:@"kbdcmd:"] && [@[@"basic", @"scientific", @"programmer", @"rpn mode", @"show paper tape"] containsObject:s])
            return kMSBDAppMenuView;
        return nil;
    }
    if (![bundle isEqualToString:@"com.apple.mobilesafari"]) return nil;
    NSString *a = [action lowercaseString] ?: @"";
    NSString *s = MSBDAppMenuNorm(title);
    // Safari's own groups, as Safari on a Mac has them (File: windows and tabs opened, closed, saved; View: reader, zoom, reload, sidebar, tab
    // overview; History; Bookmarks; Window: tab switching -- "Tabs" here, our Window menu being the windows')
    if ([s isEqualToString:@"show all tabs"] || [s isEqualToString:@"show tab overview"] || [s isEqualToString:@"tab overview"]) return kMSBDAppMenuView;
    if ([s hasPrefix:@"new"] || [s hasPrefix:@"open location"] || [s hasPrefix:@"close"] || [s hasPrefix:@"save"] || [s hasPrefix:@"print"]
        || [s hasPrefix:@"email"] || [s hasPrefix:@"share"] || [s isEqualToString:@"open search"] || [s hasPrefix:@"open link"]) return kMSBDAppMenuFile;
    if ([s hasPrefix:@"show next tab"] || [s hasPrefix:@"show previous tab"] || [s hasPrefix:@"next tab"] || [s hasPrefix:@"previous tab"]
        || [s hasPrefix:@"switch to tab"] || [s hasPrefix:@"move tab"]) return kMSBDAppMenuTabs;
    if ([s hasPrefix:@"reload"] || [s hasPrefix:@"stop"] || [s containsString:@"reader"] || [s containsString:@"zoom"] || [s isEqualToString:@"actual size"]
        || [s containsString:@"sidebar"] || [s hasPrefix:@"show downloads"] || [s hasPrefix:@"hide downloads"] || [s containsString:@"text size"]
        || [s hasPrefix:@"make text"] || [a containsString:@"zoom"] || [a containsString:@"reader"] || [a containsString:@"sidebar"]) return kMSBDAppMenuView;
    if ([s hasPrefix:@"back"] || [s hasPrefix:@"forward"] || [s hasPrefix:@"reopen"] || [s containsString:@"history"] || [a hasPrefix:@"goback"]
        || [a hasPrefix:@"goforward"]) return kMSBDAppMenuHistory;
    if ([s containsString:@"bookmark"] || [s containsString:@"reading list"] || [s containsString:@"favorites"]) return kMSBDAppMenuBookmarks;
    return nil;
}

// A destructive command by its title (review 1.8.5 M4): it starts with Delete, Clear, Erase or Remove. The app keeps such a command only as its
// own shortcut (appbridge/AppMenus.h: performed exactly as that shortcut, the app's confirmation with it), and never under our Edit menu's Find.
static inline BOOL MSBDAppMenuDestructive(NSString *title) {
    return MSBDAMStarts(MSBDAppMenuNorm(title), @[@"delete", @"clear", @"erase", @"remove"]);
}

// The menu a command goes in (rules 1-4). "" (an empty string): left out (the app-name and Help menus' commands, which have ours or nothing).
// A destructive one the app put in Edit goes in Actions: under our Find it would read as Edit > Delete, which deletes the selection on a Mac.
static inline NSString *MSBDAppMenuFor(NSString *bundle, NSString *menuID, NSString *action, NSString *title) {
    NSString *m = MSBDAppMenuForMenuID(menuID);
    if ([m isEqualToString:kMSBDAppMenuEdit] && MSBDAppMenuDestructive(title)) return kMSBDAppMenuActions;
    if (m) return m;
    m = MSBDAppMenuCurated(bundle, action, title);
    if (m) return m;
    m = MSBDAppMenuForTitle(title);
    return m ?: kMSBDAppMenuActions;
}

// ---- an app in another language (556) ----
// words: Apple's own words for these commands in the app's language, from iPadOS's table (appbridge/AppMenus.h, MABMenuAppleWords): keys "undo",
// "redo", "cut", "copy", "paste", "select all", "find", "delete", "clear", each a list. nil: the app is in English, and every function here is the
// one above, unchanged.
//
// An action's name as words, as a title would say it: "openNewTabKeyPressed:" is "open new tab", "handleToggleSidebar:" "toggle sidebar". What only
// says how a command arrives (handle, key, pressed, command, menu...) is dropped at both ends, never the last word left.
static inline NSString *MSBDAppMenuActionWords(NSString *action) {
    NSString *a = [action componentsSeparatedByString:@":"].firstObject ?: @"";
    NSMutableArray<NSString *> *w = [NSMutableArray array];
    NSMutableString *cur = [NSMutableString string];
    NSCharacterSet *up = [NSCharacterSet uppercaseLetterCharacterSet], *letters = [NSCharacterSet letterCharacterSet];
    for (NSUInteger i = 0; i <= a.length; i++) {
        unichar c = i < a.length ? [a characterAtIndex:i] : 0;
        BOOL letter = c && [letters characterIsMember:c];
        // (a new word at a capital after a small letter, and at the last capital of a row of them: "showURLBar" is show, url, bar)
        BOOL starts = letter && [up characterIsMember:c] && cur.length
            && (![up characterIsMember:[a characterAtIndex:i - 1]] || (i + 1 < a.length && [letters characterIsMember:[a characterAtIndex:i + 1]] && ![up characterIsMember:[a characterAtIndex:i + 1]]));
        if ((!letter || starts) && cur.length) { [w addObject:[cur lowercaseString]]; [cur setString:@""]; }
        if (letter) [cur appendFormat:@"%C", c];
    }
    NSSet *before = [NSSet setWithArray:@[@"handle", @"perform", @"did", @"do", @"on", @"kb", @"kbd", @"key", @"keyboard", @"cmd", @"command", @"menu", @"trigger",
                                          @"execute", @"invoke", @"user", @"tap", @"tapped", @"press", @"pressed", @"action", @"navigate", @"shortcut"]];
    NSSet *after = [NSSet setWithArray:@[@"key", @"pressed", @"press", @"cmd", @"command", @"action", @"shortcut", @"keyboard", @"menu", @"item", @"button", @"tapped",
                                         @"from", @"with", @"sender", @"event", @"selected"]];
    while (w.count > 1 && [before containsObject:w[0]]) [w removeObjectAtIndex:0];
    while (w.count > 1 && [after containsObject:w.lastObject]) [w removeLastObject];
    return [w componentsJoinedByString:@" "];
}
// The menu of a shortcut every Mac and iPad app uses for the same thing (Apple's list; Command-R and Command-T are not: Mail replies with one, Pages
// shows the fonts with the other). nil: not one of them.
static inline NSString *MSBDAppMenuForHint(NSString *hint) {
    if (!hint.length) return nil;
    if ([@[@"⌘N", @"⌘O", @"⌘W", @"⌘S", @"⇧⌘S", @"⌘P"] containsObject:hint]) return kMSBDAppMenuFile;
    if (MSBDAppMenuOursHasHint(hint) || [@[@"⌘G", @"⇧⌘G"] containsObject:hint]) return kMSBDAppMenuEdit;
    if ([@[@"⌘B", @"⌘I", @"⌘U"] containsObject:hint]) return kMSBDAppMenuFormat;
    if ([@[@"⌘+", @"⌘=", @"⌘-"] containsObject:hint]) return kMSBDAppMenuView;
    if ([@[@"⌘[", @"⌘]"] containsObject:hint]) return kMSBDAppMenuHistory;
    if ([@[@"⌃⇥", @"⌃⇧⇥"] containsObject:hint]) return kMSBDAppMenuTabs;
    return nil;
}
// Safari's own two menus are not among Apple's standard ones (SFBrowserMenuProvider, the same on iPadOS 15.6.1 and 18.5).
static inline NSString *MSBDAppMenuForSafariMenuID(NSString *bundle, NSString *menuID) {
    if (![bundle isEqualToString:@"com.apple.mobilesafari"]) return nil;
    return [menuID isEqualToString:@"HistoryMenu"] ? kMSBDAppMenuHistory : [menuID isEqualToString:@"BookmarksMenu"] ? kMSBDAppMenuBookmarks : nil;
}
// A destructive command: by its title as above, by its action's name, or by Apple's words for Delete and Clear at an end of its title (Safari's
// "Delete Tab Group" is closeTabGroupKeyPressed, so the action alone is not enough).
static inline BOOL MSBDAppMenuDestructiveIn(NSDictionary<NSString *, NSArray<NSString *> *> *words, NSString *action, NSString *title) {
    if (MSBDAppMenuDestructive(title)) return YES;
    if (!words) return NO;
    if (MSBDAMHas(MSBDAppMenuActionWords(action), @[@"delete", @"clear", @"erase", @"remove"])) return YES;
    for (NSString *k in @[@"delete", @"clear"]) for (NSString *w in words[k]) if (MSBDAWStartsOrEnds(title, w)) return YES;
    return NO;
}
// What our Edit menu has already: by its title as above, or by Apple's words (Undo and Redo also with what they undo: "Undo Typing").
static inline BOOL MSBDAppMenuOursHasIn(NSDictionary<NSString *, NSArray<NSString *> *> *words, NSString *title) {
    if (MSBDAppMenuOursHas(title)) return YES;
    for (NSString *k in @[@"undo", @"redo", @"cut", @"copy", @"paste", @"select all", @"find"]) for (NSString *w in words[k]) {
        if ([MSBDAWBare(title) isEqualToString:MSBDAWBare(w)]) return YES;
        if (([k isEqualToString:@"undo"] || [k isEqualToString:@"redo"]) && MSBDAWStartsOrEnds(title, w)) return YES;
    }
    return NO;
}
// The menu a command goes in, whatever language the app is in: its menu's identifier, its action's name by the rules for titles, its title (many
// apps keep some titles in English), its shortcut; else Actions.
static inline NSString *MSBDAppMenuForIn(NSDictionary<NSString *, NSArray<NSString *> *> *words, NSString *bundle, NSString *menuID, NSString *action, NSString *title, NSString *hint) {
    if (!words) return MSBDAppMenuFor(bundle, menuID, action, title);
    NSString *m = MSBDAppMenuForMenuID(menuID) ?: MSBDAppMenuForSafariMenuID(bundle, menuID);
    if ([m isEqualToString:kMSBDAppMenuEdit] && MSBDAppMenuDestructiveIn(words, action, title)) return kMSBDAppMenuActions;
    if (m) return m;
    if ([@[@"toggleBoldface:", @"toggleItalics:", @"toggleUnderline:"] containsObject:action ?: @""]) return kMSBDAppMenuFormat;   // (UIKit's own three: "toggle" alone is View)
    NSString *byName = MSBDAppMenuActionWords(action);
    m = MSBDAppMenuCurated(bundle, action, byName) ?: MSBDAppMenuForTitle(byName) ?: MSBDAppMenuCurated(bundle, action, title) ?: MSBDAppMenuForTitle(title) ?: MSBDAppMenuForHint(hint);
    if ([m isEqualToString:kMSBDAppMenuEdit] && MSBDAppMenuDestructiveIn(words, action, title)) return kMSBDAppMenuActions;
    return m ?: kMSBDAppMenuActions;
}

// The shortcut as a Mac menu shows it: ⌃⌥⇧⌘ then the key. flags: UIKeyModifierFlags' values (AlphaShift 1<<16, Shift 1<<17, Control 1<<18,
// Alternate 1<<19, Command 1<<20, NumericPad 1<<21). An empty input or one with no Mac glyph: no shortcut shown.
static inline NSString *MSBDAppMenuHint(NSString *input, long flags) {
    if (!input.length) return nil;
    static NSDictionary<NSString *, NSString *> *keys;
    if (!keys) keys = @{ @"UIKeyInputUpArrow": @"↑", @"UIKeyInputDownArrow": @"↓", @"UIKeyInputLeftArrow": @"←", @"UIKeyInputRightArrow": @"→",
                         @"UIKeyInputEscape": @"⎋", @"UIKeyInputPageUp": @"⇞", @"UIKeyInputPageDown": @"⇟", @"UIKeyInputHome": @"↖", @"UIKeyInputEnd": @"↘",
                         @"UIKeyInputDelete": @"⌦", @"\t": @"⇥", @"\r": @"↩", @"\n": @"↩", @" ": @"Space", @"\b": @"⌫", @"\x7f": @"⌫",
                         @"UIKeyInputF1": @"F1", @"UIKeyInputF2": @"F2", @"UIKeyInputF3": @"F3", @"UIKeyInputF4": @"F4", @"UIKeyInputF5": @"F5",
                         @"UIKeyInputF6": @"F6", @"UIKeyInputF7": @"F7", @"UIKeyInputF8": @"F8", @"UIKeyInputF9": @"F9", @"UIKeyInputF10": @"F10",
                         @"UIKeyInputF11": @"F11", @"UIKeyInputF12": @"F12" };
    NSString *k = keys[input];
    if (!k) {
        if (input.length != 1) return nil;   // (an input UIKit has no glyph for here)
        unichar c = [input characterAtIndex:0];
        if (c < 0x20) return nil;
        k = [input uppercaseString];
    }
    NSMutableString *h = [NSMutableString string];
    if (flags & (1L << 18)) [h appendString:@"⌃"];
    if (flags & (1L << 19)) [h appendString:@"⌥"];
    if (flags & (1L << 17)) [h appendString:@"⇧"];
    if (flags & (1L << 20)) [h appendString:@"⌘"];
    [h appendString:k];
    return h;
}
