// SidebarRows18.h -- iPadOS 18 (Settings' SwiftUI root): our Settings rows in Settings' own sidebar, right after Apple's last row, instead of in a
// group at the top of General (common/General18Group.h): KT 21 Dec 2026 (brief 428), the same place as on the other iPadOS versions. On 15-17
// the rows are in the sidebar's own list (common/MainListRows.h); 18's sidebar is a SwiftUI List whose rows come from Swift providers (no row
// can be added to its list), so ours go into one footer of the
// sidebar's own layout, after its last section, which adds no row and moves no index of Apple's (statusbar/macstatusbarsettings/SidebarRows18.x).
// Thanks to yyyywaiwai's fork of PreferenceLoader for iOS 27 (LGPL-3.0, github.com/yyyywaiwai/preferenceloader): the layout-wide footer of the
// sidebar's compositional layout is an idea of that project (more in SidebarRows18.x).
// This header: the rules, pure (Foundation only; tools/test-sidebarrows18.sh runs them on the Mac).
#pragma once
#import <Foundation/Foundation.h>

// Hold switch (PIPELINE Rule B): 0 = our group stays in General on 18, exactly as 1.9.1 (nothing of SidebarRows18.x runs).
#define MSBD_SIDEBAR18_SHIPPED 1

// Our rows' identifiers on 18 (the Status Bar and Dock rows keep PreferenceLoader's identifiers there, common/General18Group.h, so Settings' links
// prefs:root=General&path=MSBD_PL_... name them as before).
#define MSBD_SR18_STATUS_BAR @"MSBD_PL_MacStatusBarPrefs"
#define MSBD_SR18_DOCK       @"MSBD_PL_DockMagnificationPrefs"

// The rows' order, as on 15-17's sidebar from top to bottom, in the groups they are in there: SSH, Home Bar, Pointer and Keyboard (the network
// group, after Bluetooth); Status Bar, Desktop, Windows & Multitasking, Dock (right after General) and Lock Screen (above Home Screen); Optimize
// Performance and Web Apps (under Accessibility). rank / 100 is the group. NSNotFound: not one of ours.
static inline NSInteger MSBDSR18Rank(NSString *ident) {
    static NSDictionary<NSString *, NSNumber *> *ranks;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ ranks = @{
        @"SSH_TOGGLE": @100, @"HOMEBAR_TOGGLE": @110, @"MAC_POINTER": @120, @"MAC_KEYBOARD": @130,
        MSBD_SR18_STATUS_BAR: @200, @"MAC_DESKTOP": @210, @"MAC_WINDOWS": @220, MSBD_SR18_DOCK: @230, @"MAC_LOCK_SCREEN": @240,
        @"MAC_OPTIMIZE_PERFORMANCE": @300, @"MAC_WEB_APPS": @310,
    }; });
    NSNumber *r = [ident isKindOfClass:[NSString class]] ? ranks[ident] : nil;
    return r ? r.integerValue : NSNotFound;
}
static inline NSInteger MSBDSR18Group(NSString *ident) { NSInteger r = MSBDSR18Rank(ident); return r == NSNotFound ? NSNotFound : r / 100; }
// Every page row's identifier (a row that opens a page of ours; SSH and Home Bar are switches).
static inline NSArray<NSString *> *MSBDSR18PageIDs(void) {
    return @[@"MAC_POINTER", @"MAC_KEYBOARD", MSBD_SR18_STATUS_BAR, @"MAC_DESKTOP", @"MAC_WINDOWS", MSBD_SR18_DOCK, @"MAC_LOCK_SCREEN", @"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS"];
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
// While Settings' search field has text, a row shows when its title has the text in it (case, accents and width ignored, as Apple's own search
// matches titles); with no text (or only spaces) every row shows.
static inline BOOL MSBDSR18Shows(NSString *title, NSString *searchText) {
    NSString *t = [searchText isKindOfClass:[NSString class]] ? [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : @"";
    if (!t.length) return YES;
    if (![title isKindOfClass:[NSString class]] || !title.length) return NO;
    return [title rangeOfString:t options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch].location != NSNotFound;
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
