// SidebarRows18.h -- iPadOS 18 (Settings' SwiftUI root): our Settings rows in Settings' own sidebar instead of in a
// group at the top of General (common/General18Group.h): KT 21 Dec 2026 (brief 428), the same place as on the other iPadOS versions. On 15-17
// the rows are in the sidebar's own list (common/MainListRows.h); 18's sidebar is a SwiftUI List whose rows come from Swift providers (no row
// can be added to its list), so ours go into footers of the sidebar's own layout, which add no row and move no index of Apple's: each group in the
// footer of the section with Apple's row it belongs to (brief 0478, KT 22 Dec), what has no place in one footer after the last section
// (statusbar/macstatusbarsettings/SidebarRows18.x).
// Thanks to yyyywaiwai's fork of PreferenceLoader for iOS 27 (LGPL-3.0, github.com/yyyywaiwai/preferenceloader): the layout-wide footer of the
// sidebar's compositional layout is an idea of that project (more in SidebarRows18.x).
// This header: the rules, pure (Foundation only; tools/test-sidebarrows18.sh runs them on the Mac).
#pragma once
#import <Foundation/Foundation.h>

// Hold switch (PIPELINE Rule B): 0 = our group stays in General on 18, exactly as 1.9.1 (nothing of SidebarRows18.x runs).
#define MSBD_SIDEBAR18_SHIPPED 1
// Hold switch for the places (brief 0478): 1 = our groups beside Apple's network, General and Accessibility rows, as on 15-17; 0 = all of them in one
// footer after Apple's last row, exactly as 1.9.2 (no layout and no model of Settings' is looked at).
#define MSBD_SIDEBAR18_IN_PLACE 1

// Our rows' identifiers on 18 (the Status Bar and Dock rows keep PreferenceLoader's identifiers there, common/General18Group.h, so Settings' links
// prefs:root=General&path=MSBD_PL_... name them as before).
#define MSBD_SR18_STATUS_BAR @"MSBD_PL_MacStatusBarPrefs"
#define MSBD_SR18_DOCK       @"MSBD_PL_DockMagnificationPrefs"

// The rows' order, as on 15-17's sidebar from top to bottom, in the groups they are in there: SSH, Home Bar, Pointer and Keyboard (the network
// group, after Bluetooth); Status Bar, Desktop, Windows & Multitasking, Dock (right after General) and Lock Screen (above Home Screen); Optimize
// Performance, Web Apps and Displays (under Accessibility; Displays only while a display is connected). rank / 100 is the group. NSNotFound: not one of ours.
static inline NSInteger MSBDSR18Rank(NSString *ident) {
    static NSDictionary<NSString *, NSNumber *> *ranks;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ ranks = @{
        @"SSH_TOGGLE": @100, @"HOMEBAR_TOGGLE": @110, @"MAC_POINTER": @120, @"MAC_KEYBOARD": @130,
        MSBD_SR18_STATUS_BAR: @200, @"MAC_DESKTOP": @210, @"MAC_WINDOWS": @220, MSBD_SR18_DOCK: @230, @"MAC_LOCK_SCREEN": @240,
        @"MAC_OPTIMIZE_PERFORMANCE": @300, @"MAC_WEB_APPS": @310, @"MAC_DISPLAYS": @320,
    }; });
    NSNumber *r = [ident isKindOfClass:[NSString class]] ? ranks[ident] : nil;
    return r ? r.integerValue : NSNotFound;
}
static inline NSInteger MSBDSR18Group(NSString *ident) { NSInteger r = MSBDSR18Rank(ident); return r == NSNotFound ? NSNotFound : r / 100; }
// Every page row's identifier (a row that opens a page of ours; SSH and Home Bar are switches).
static inline NSArray<NSString *> *MSBDSR18PageIDs(void) {
    return @[@"MAC_POINTER", @"MAC_KEYBOARD", MSBD_SR18_STATUS_BAR, @"MAC_DESKTOP", @"MAC_WINDOWS", MSBD_SR18_DOCK, @"MAC_LOCK_SCREEN", @"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS", @"MAC_DISPLAYS"];
}
// Identifiers in sidebar order (unknown ones dropped, each once).
static inline NSArray<NSString *> *MSBDSR18Order(NSArray<NSString *> *idents) {
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *i in idents) if (MSBDSR18Rank(i) != NSNotFound && ![out containsObject:i]) [out addObject:i];
    [out sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [@(MSBDSR18Rank(a)) compare:@(MSBDSR18Rank(b))]; }];
    return out;
}
// The rows in their groups: an array per group that has rows, in order.
static inline NSArray<NSArray<NSString *> *> *MSBDSR18Groups(NSArray<NSString *> *idents) {
    NSMutableArray *groups = [NSMutableArray array];
    NSInteger last = NSNotFound;
    for (NSString *i in MSBDSR18Order(idents)) {
        NSInteger g = MSBDSR18Group(i);
        if (g != last || !groups.count) { [groups addObject:[NSMutableArray array]]; last = g; }
        [(NSMutableArray *)groups.lastObject addObject:i];
    }
    return groups;
}
// ---- the places (brief 0478, KT 22 Dec 2026: "place them like how they are normally on other ipads") ----
// On 15-17 our rows are inside Apple's groups: the network group's end (after Bluetooth), right after General, under Accessibility. On 18 no row can
// go into a card of Apple's (SwiftUI makes and diffs them), so each group is a card of its own right after the card that has Apple's row in it.
// Apple's row a group belongs to, by Apple's own name for it (statusbar/macstatusbarsettings/SidebarModel18.m).
static inline NSString *MSBDSR18Neighbour(NSInteger group) { return group == 1 ? @"bluetooth" : group == 2 ? @"general" : group == 3 ? @"accessibility" : nil; }
// Where our groups go in a sidebar with these sections (each its rows' names, top to bottom; nil: not readable): the section's number -> our groups
// after it, in order. What has no place (Apple's row is not there, or there twice, which no list of Settings has) is in `rest`: after Apple's last
// row, as before. Two of ours after the same card (18 has Accessibility in General's card) follow one another there.
static inline NSDictionary<NSNumber *, NSArray<NSNumber *> *> *MSBDSR18Places(NSArray<NSArray<NSString *> *> *sections, NSArray<NSNumber *> *groups, NSArray<NSNumber *> **rest) {
    NSMutableDictionary<NSNumber *, NSMutableArray<NSNumber *> *> *at = [NSMutableDictionary dictionary];
    NSMutableArray<NSNumber *> *end = [NSMutableArray array];
    for (NSNumber *g in [groups sortedArrayUsingSelector:@selector(compare:)]) {
        NSString *want = MSBDSR18Neighbour(g.integerValue);
        NSInteger found = NSNotFound; NSUInteger times = 0;
        for (NSUInteger s = 0; want && s < sections.count; s++) for (NSString *i in sections[s]) if ([i isEqualToString:want]) { found = (NSInteger)s; times++; }
        if (times != 1) { [end addObject:g]; continue; }
        if (!at[@(found)]) at[@(found)] = [NSMutableArray array];
        [at[@(found)] addObject:g];
    }
    if (rest) *rest = end;
    return at;
}
// Is the model the list on screen? Every section has to have as many rows as the list shows in it, the same number of sections; else the numbers
// of the model's sections are not the list's (SwiftUI follows a change of the model a moment later) and are not used.
static inline BOOL MSBDSR18SameList(NSArray<NSArray<NSString *> *> *sections, NSArray<NSNumber *> *rowsShown) {
    if (!sections.count || sections.count != rowsShown.count) return NO;
    for (NSUInteger s = 0; s < sections.count; s++) if ((NSInteger)sections[s].count != rowsShown[s].integerValue) return NO;
    return YES;
}
// ---- Apple's rows whose pages ours show (brief 0478b, KT 22 Dec 2026: "hide stuff in Apple's cards", as on 15-17) ----
// Where Apple's row `name` is in a sidebar with these sections. NO: not there, there twice, or the sections are not known (nothing is guessed), or
// it is the only row of its card, which would leave an empty card. count: the rows of its section.
static inline BOOL MSBDSR18RowPlace(NSArray<NSArray<NSString *> *> *sections, NSString *name, NSInteger *section, NSInteger *item, NSInteger *count) {
    NSUInteger times = 0;
    for (NSUInteger s = 0; name.length && s < sections.count; s++) for (NSUInteger i = 0; i < sections[s].count; i++) {
        if (![sections[s][i] isEqualToString:name]) continue;
        times++;
        *section = (NSInteger)s; *item = (NSInteger)i; *count = (NSInteger)sections[s].count;
    }
    return times == 1 && *count > 1;
}
// Does it go without room? wanted: our page shows its page now (common/AppleMultitasking.h: MSAMWanted and the way to Apple's page); ourRow: our
// page's row is in the sidebar; givenUp: links to it could not be sent on. The first or last row of a card goes only when the next one can take over
// the card's round corners (corners).
static inline BOOL MSBDSR18RowGoes(BOOL wanted, BOOL ourRow, BOOL givenUp, NSInteger item, NSInteger count, BOOL corners) {
    if (!wanted || !ourRow || givenUp) return NO;
    return corners || (item > 0 && item + 1 < count);
}
// Apple's page is in the column, asked for by a link, Settings' search or its own memory of the last page: is it sent on to our page's row that opens
// it? ours: a page of ours is in the column (ours has opened Apple's page itself, or lies over it). times: how often it was sent on lately. When that
// does not hold there is something in the way, and Apple's row is given back instead of trying for ever.
typedef enum { MSBDSR18Stay = 0, MSBDSR18SendOn = 1, MSBDSR18GiveUp = 2 } MSBDSR18Way;
#define MSBD_SR18_SEND_ON_MAX 3        // (times ...
#define MSBD_SR18_SEND_ON_WITHIN 8.0   //  ... within this, s)
static inline MSBDSR18Way MSBDSR18WayFor(BOOL rowGone, BOOL ours, int times) {
    if (!rowGone || ours) return MSBDSR18Stay;
    return times >= MSBD_SR18_SEND_ON_MAX ? MSBDSR18GiveUp : MSBDSR18SendOn;
}
// Apple's rows of General, Keyboard and Accessibility that our Pointer and Keyboard pages show (macsettings/NativeRows.x takes them out there): our row
// and the rest of a link one of those pages is asked to follow (`page`: its class; `path`: "POINTERS", "Keyboard/HardwareKeyboard/<row>", as
// Settings hands it over; the keyboard row by its name of 15-17 too, "%20" for the space). NO: not such a link.
static inline BOOL MSBDSR18NativeLinkFor(NSString *page, NSString *path, NSString **ident, NSString **rest) {
    static NSArray<NSArray<NSString *> *> *table;   // (Apple's page, the path to its row, our row)
    static dispatch_once_t once;
    dispatch_once(&once, ^{ table = @[
        @[@"PSGGeneralController", @"POINTERS", @"MAC_POINTER"], @[@"PSGGeneralController", @"Keyboard/HardwareKeyboard", @"MAC_KEYBOARD"],
        @[@"PSGGeneralController", @"Keyboard/Hardware Keyboard", @"MAC_KEYBOARD"], @[@"KeyboardController", @"HardwareKeyboard", @"MAC_KEYBOARD"],
        @[@"KeyboardController", @"Hardware Keyboard", @"MAC_KEYBOARD"], @[@"AccessibilitySettingsController", @"POINTER_CONTROL", @"MAC_POINTER"],
    ]; });
    if (ident) *ident = nil;
    if (rest) *rest = nil;
    if (![path isKindOfClass:[NSString class]] || !path.length) return NO;
    NSString *p = [path.stringByRemovingPercentEncoding ?: path stringByReplacingOccurrencesOfString:@"#" withString:@"/"];
    for (NSArray<NSString *> *t in table) {
        if (![page isEqualToString:t[0]] || !([p isEqualToString:t[1]] || [p hasPrefix:[t[1] stringByAppendingString:@"/"]])) continue;
        if (ident) *ident = t[2];
        if (rest) *rest = p.length > t[1].length ? [p substringFromIndex:t[1].length + 1] : @"";
        return YES;
    }
    return NO;
}
// ---- one page of ours in place of another (1098, KT 29 Dec 2026: General flashes between two of our pages) ----
// The page before has to be out of the column before the next one goes in, with a turn of the main loop between the two: SwiftUI keeps a record of
// its own of the column's pages, which takes a page that went in only after the page below has come up. Both in one change, or the column's pages set
// at once, leave empty pages in it (18.5: 1.8.8's Add App, tools/test-appsizestack.m). So the page below ours, Apple's and most often General, is in
// the column in between, and stays on the glass until the next page has built its rows. A picture of the column as it was lies over it for that long.
// Hold switch: 0 = no picture, as in 1.9.5.3.
#define MSBD_SIDEBAR18_COVER_SHIPPED 1
#define MSBD_SR18_COVER_LOOK 0.016    // (s between two looks ...
#define MSBD_SR18_COVER_LOOKS 60      //  ... and how many at most: about a second in which Settings can do something, then it goes whatever is under it)
// Is the page below uncovered on the way? stay: the pages that stay in the column, all: those in it now. In one column a page slides in over the
// list, as Apple's do, and nothing is covered.
static inline BOOL MSBDSR18Uncovers(BOOL twoColumns, NSUInteger stay, NSUInteger all) { return MSBD_SIDEBAR18_COVER_SHIPPED && twoColumns && stay > 0 && stay < all; }
// Does the picture go now? wanted: it still is for the page asked for last, in the column as wide as it was; there: that page is on screen in the
// column; moving: the column is in a transition.
static inline BOOL MSBDSR18CoverGoes(BOOL wanted, BOOL there, BOOL moving, int looksLeft) { return !wanted || (there && !moving) || looksLeft <= 0; }
// The space above our first card and below our last one after a section of Apple's: the gap between two cards, less what the section itself leaves
// under its last row (our cards come after that) and the next one above its first.
static inline void MSBDSR18CardInsets(double gap, double sectionTop, double sectionBottom, double *above, double *below) {
    *above = gap > sectionBottom ? gap - sectionBottom : 0;
    *below = gap > sectionTop ? gap - sectionTop : 0;
}
// While Settings' search field has text, a row shows when its title has the text in it (case, accents and width ignored, as Apple's own search
// matches titles); with no text (or only spaces) every row shows.
static inline BOOL MSBDSR18Shows(NSString *title, NSString *searchText) {
    NSString *t = [searchText isKindOfClass:[NSString class]] ? [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : @"";
    if (!t.length) return YES;
    if (![title isKindOfClass:[NSString class]] || !title.length) return NO;
    return [title rangeOfString:t options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch].location != NSNotFound;
}
// ---- our rows where Apple's search finds nothing (1229) ----
// Settings has no list of results then, only its "No Results", and ours stand alone in its place (SidebarRows18.x). Not at once: Settings asks its
// index only when 0.5 s have gone by without a letter (18.5, a wait on the main run loop), says "No Results" from then until the answer is there, and a
// list of Apple's may come yet. Before those 0.5 s are over the newest question is the one for the text before, answered long ago (1233).
// Hold switch: 0 = our rows only after results of Apple's, as in 1.9.5.3.4.
#define MSBD_SIDEBAR18_ALONE_SHIPPED 1
#define MSBD_SR18_ALONE_TYPED 0.65    // (s after the last letter: Settings has asked for this text by then)
#define MSBD_SR18_ALONE_AFTER 0.15    // (... after the answer: Settings' own list is there by then)
#define MSBD_SR18_ALONE_UNSEEN 1.2    // (... after the last letter, when Settings' questions cannot be seen: 0.7 s for its index)
#define MSBD_SR18_ALONE_CAP 2.0       // (... and at most, when no answer comes)
#define MSBD_SR18_ALONE_WATCH 2.5     // (s the search is looked at again after a letter or an answer)
// fits: some of ours have the text; list: a list of Apple's is there; shown: ours stand alone now (they stay while one types on); typed: s since the
// text changed; seen: a question of Settings' to its index was seen; answered: s since the newest one was answered (< 0: not yet).
static inline BOOL MSBDSR18StandsAlone(BOOL fits, BOOL list, BOOL shown, double typed, BOOL seen, double answered) {
    if (!MSBD_SIDEBAR18_ALONE_SHIPPED || !fits || list) return NO;
    if (shown) return YES;
    if (typed < MSBD_SR18_ALONE_TYPED) return NO;
    if (seen && answered >= 0) return answered >= MSBD_SR18_ALONE_AFTER;
    return typed >= (seen ? MSBD_SR18_ALONE_CAP : MSBD_SR18_ALONE_UNSEEN);
}
// A link General's page is asked to follow (its "path": prefs:root=General&path=<this>) that is for one of our page rows: the row (`ident`) and
// what follows it for that page (`rest`: after the row's "/", or the row's own "#<row on the page>" / "%23..." as it came). NO: not ours (Apple's
// row, another tweak's entry, or nothing): General follows it itself.
static inline BOOL MSBDSR18LinkFor(NSString *path, NSArray<NSString *> *ids, NSString **ident, NSString **rest) {
    if (ident) *ident = nil;
    if (rest) *rest = nil;
    if (![path isKindOfClass:[NSString class]] || !path.length) return NO;
    NSUInteger cut = path.length;
    for (NSString *mark in @[@"/", @"#", @"%23"]) { NSRange r = [path rangeOfString:mark]; if (r.location != NSNotFound) cut = MIN(cut, r.location); }
    NSString *first = [path substringToIndex:cut];
    if (!first.length || ![ids containsObject:first]) return NO;
    NSString *after = [path substringFromIndex:cut];
    if ([after hasPrefix:@"/"]) after = [after substringFromIndex:1];
    if (ident) *ident = first;
    if (rest) *rest = after;
    return YES;
}
// Which place our rows have in this Settings: YES the sidebar (and none in General), NO our group in General as before 428.
//   swiftUIRoot: Settings' root is the SwiftUI one (18); live: the sidebar of this Settings process seen -- 1 our footer is in it, 0 it is not as
//   expected (nothing of ours in it), -1 not seen yet; recorded: what the last Settings found on this iPadOS build (1 in, 0 not, -1 no record).
// Before the sidebar is seen (a link that opens General first), the record says; a sidebar that is not as expected always means General.
// The path of a link Settings' prepare step was asked for (`specID`: the row asked for; `dictPath`: its dictionary's "path"). iPadOS 18 hands the
// link's whole path there ("<row>" or "<row>/<rest>"), the same path -handleURL:withCompletion: gets next, so the two count as one link; a path
// that does not start with the row is the rest after it.
static inline NSString *MSBDSR18PreparePath(NSString *specID, NSString *dictPath) {
    NSString *p = [dictPath isKindOfClass:[NSString class]] ? dictPath : @"";
    if (![specID isKindOfClass:[NSString class]] || !specID.length) return p;
    if (!p.length) return specID;
    if ([p isEqualToString:specID] || [p hasPrefix:[specID stringByAppendingString:@"/"]] || [p hasPrefix:[specID stringByAppendingString:@"#"]]
        || [p hasPrefix:[specID stringByAppendingString:@"%23"]]) return p;
    return [NSString stringWithFormat:@"%@/%@", specID, p];
}
static inline BOOL MSBDSR18InSidebar(BOOL swiftUIRoot, int live, int recorded) {
    if (!swiftUIRoot) return NO;
    if (live >= 0) return live == 1;
    return recorded == 1;
}
// `live` after a look at Settings' window as it is now (brief 438: two columns, or one in a narrow window, whose list is another one). listInUse: our
// footer is in the list of the column in use (on screen, or below the pages pushed on it: Back leads to it). Such a list: the sidebar, at once.
// None: SwiftUI may still be building it, so only the last look of a series says General; before that nothing changes.
static inline int MSBDSR18PlaceAfter(int live, BOOL listInUse, BOOL lastLook) {
    if (listInUse) return 1;
    return lastLook ? 0 : live;
}
// Our cards' edges as a layout section takes them (leading / trailing) from the frame of a card of Apple's in a list this wide, as the list's
// LAYOUT gives it: always from the leading side, in a right-to-left language too (a compositional layout is mirrored only when its cells are put
// on screen: 18.5, right to left forced, a card on screen from 16 to 304 of 420 is 116 to 404 here). So nothing is mirrored here.
static inline void MSBDSR18Edges(double minX, double maxX, double width, double *leading, double *trailing) {
    *leading = minX > 0 ? minX : 0;
    *trailing = width > maxX ? width - maxX : 0;
}
// What a switch of ours shows: what was asked for while the answer is on its way (SSH's comes from the root helper), then what is.
#define MSBD_SR18_SWITCH_WAIT 3.5   // (s)
static inline BOOL MSBDSR18SwitchShows(BOOL actual, BOOL asked, BOOL want, double sinceAsked) {
    return asked && sinceAsked >= 0 && sinceAsked < MSBD_SR18_SWITCH_WAIT ? want : actual;
}
