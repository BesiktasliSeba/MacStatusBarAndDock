// Mac test of the rules for our rows in iPadOS 18's Settings sidebar (common/SidebarRows18.h, brief 428): their order and groups as on 15-17's
// sidebar, the search filter, which General links are ours (and what follows the row), where the rows are (sidebar or General) and the path the
// notices name (common/SettingsRoot.h MSBDWindowsSettingsPathFor).
#import <Foundation/Foundation.h>
#include "../common/SidebarRows18.h"
#include "../common/SettingsRoot.h"
static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL %s\n", what.UTF8String); } }
static void Link(NSString *path, NSString *wantIdent, NSString *wantRest) {
    NSString *ident = @"x", *rest = @"x";
    BOOL ours = MSBDSR18LinkFor(path, MSBDSR18PageIDs(), &ident, &rest);
    BOOL ok = wantIdent ? (ours && [ident isEqualToString:wantIdent] && [rest isEqualToString:wantRest]) : (!ours && ident == nil && rest == nil);
    Check(ok, [NSString stringWithFormat:@"link %@: got %d %@ / %@, want %@ / %@", path, ours, ident, rest, wantIdent, wantRest]);
}
int main(void) {
    @autoreleasepool {
        // order and groups: as 15-17's sidebar from top to bottom, whatever order the rows come in
        NSArray *all = @[@"MAC_WEB_APPS", @"MSBD_PL_DockMagnificationPrefs", @"HOMEBAR_TOGGLE", @"MAC_OPTIMIZE_PERFORMANCE", @"MAC_KEYBOARD", @"MAC_LOCK_SCREEN",
                         @"MAC_WINDOWS", @"SSH_TOGGLE", @"MSBD_PL_MacStatusBarPrefs", @"MAC_POINTER", @"MAC_DESKTOP"];
        NSArray *want = @[@"SSH_TOGGLE", @"HOMEBAR_TOGGLE", @"MAC_POINTER", @"MAC_KEYBOARD", @"MSBD_PL_MacStatusBarPrefs", @"MAC_DESKTOP", @"MAC_WINDOWS",
                          @"MSBD_PL_DockMagnificationPrefs", @"MAC_LOCK_SCREEN", @"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS"];
        Check([MSBDSR18Order(all) isEqualToArray:want], [NSString stringWithFormat:@"order: %@", MSBDSR18Order(all)]);
        Check([MSBDSR18Order([all arrayByAddingObjectsFromArray:@[@"General", @"MAC_WINDOWS", @"SnowBoard"]]) isEqualToArray:want], @"unknown rows dropped, each row once");
        NSArray *g = MSBDSR18Groups(all);
        Check(g.count == 3 && [g[0] isEqualToArray:@[@"SSH_TOGGLE", @"HOMEBAR_TOGGLE", @"MAC_POINTER", @"MAC_KEYBOARD"]]
              && [g[1] isEqualToArray:@[@"MSBD_PL_MacStatusBarPrefs", @"MAC_DESKTOP", @"MAC_WINDOWS", @"MSBD_PL_DockMagnificationPrefs", @"MAC_LOCK_SCREEN"]]
              && [g[2] isEqualToArray:@[@"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS"]], [NSString stringWithFormat:@"three groups as 15-17: %@", g]);
        NSArray *g2 = MSBDSR18Groups(@[@"MAC_WINDOWS", @"MSBD_PL_MacStatusBarPrefs", @"MAC_WEB_APPS"]);   // (no trackpad, no keyboard, no SSH, no home bar)
        Check(g2.count == 2 && [g2[0] isEqualToArray:@[@"MSBD_PL_MacStatusBarPrefs", @"MAC_WINDOWS"]] && [g2[1] isEqualToArray:@[@"MAC_WEB_APPS"]], @"an empty group is left out");
        Check(MSBDSR18Groups(@[]).count == 0 && MSBDSR18Groups(@[@"About"]).count == 0, @"no rows: no group");
        Check(MSBDSR18Rank(nil) == NSNotFound && MSBDSR18Rank((NSString *)(id)@3) == NSNotFound, @"not a string: not ours");
        Check(![MSBDSR18PageIDs() containsObject:@"SSH_TOGGLE"] && ![MSBDSR18PageIDs() containsObject:@"HOMEBAR_TOGGLE"] && MSBDSR18PageIDs().count == 10, @"page rows: every row but the two switches");
        Check([MSBDSR18Groups(@[@"MAC_DISPLAYS", @"MAC_WEB_APPS", @"MAC_OPTIMIZE_PERFORMANCE"]).firstObject isEqualToArray:@[@"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS", @"MAC_DISPLAYS"]], @"Displays (while a display is connected): directly under Web Apps");
        // the places: beside Apple's rows as on 15-17, found by the rows' names, never by a number
        {
            NSArray *G = @[@1, @2, @3], *rest = nil;
            NSArray *a12z = @[@[@"primaryAppleAccount"], @[@"airplaneMode", @"wifi", @"bluetooth", @"vpn", @"battery"], @[@"general", @"accessibility", @"camera", @"siri"], @[@"notifications"], @[@"apps"]];
            NSDictionary *p = MSBDSR18Places(a12z, G, &rest);
            Check(p.count == 2 && [p[@1] isEqualToArray:@[@1]] && [p[@2] isEqualToArray:(@[@2, @3])] && rest.count == 0, [NSString stringWithFormat:@"places: after the network card, after General's card: %@ rest %@", p, rest]);
            NSArray *more = [@[@[@"primaryAppleAccount"], @[@"followUpHeader", @"followUpLink"], @[@"connectedHeadphone"]] arrayByAddingObjectsFromArray:[a12z subarrayWithRange:NSMakeRange(1, 4)]];
            p = MSBDSR18Places(more, G, &rest);
            Check([p[@3] isEqualToArray:@[@1]] && [p[@4] isEqualToArray:(@[@2, @3])] && p.count == 2 && rest.count == 0, @"places: cards of Apple's above them (updates, headphones): the same neighbours");
            NSArray *apart = @[@[@"primaryAppleAccount"], @[@"bluetooth"], @[@"general"], @[@"accessibility", @"siri"]];
            p = MSBDSR18Places(apart, G, &rest);
            Check([p[@1] isEqualToArray:@[@1]] && [p[@2] isEqualToArray:@[@2]] && [p[@3] isEqualToArray:@[@3]] && rest.count == 0, @"places: Accessibility in a card of its own (15-17's way)");
            p = MSBDSR18Places(@[@[@"wifi"], @[@"general"], @[@"apps"]], G, &rest);
            Check(p.count == 1 && [p[@1] isEqualToArray:@[@2]] && [rest isEqualToArray:(@[@1, @3])], @"places: no Bluetooth, no Accessibility: those two at the end, General's in its place");
            p = MSBDSR18Places(@[@[@"bluetooth"], @[@"general", @"accessibility"], @[@"general"]], G, &rest);
            Check(p.count == 2 && [p[@0] isEqualToArray:@[@1]] && [p[@1] isEqualToArray:@[@3]] && [rest isEqualToArray:@[@2]], @"places: a row twice is not as expected: that group at the end");
            p = MSBDSR18Places(nil, G, &rest);
            Check(p.count == 0 && [rest isEqualToArray:G], @"places: nothing readable: all at the end, as before");
            p = MSBDSR18Places(a12z, @[@3, @2], &rest);
            Check(p.count == 1 && [p[@2] isEqualToArray:(@[@2, @3])] && rest.count == 0, @"places: only the groups that have rows, in order");
            p = MSBDSR18Places(a12z, @[@1, @9], &rest);
            Check([p[@1] isEqualToArray:@[@1]] && [rest isEqualToArray:@[@9]], @"places: a group without a neighbour: at the end, never lost");
            Check(MSBDSR18SameList(a12z, @[@1, @5, @4, @1, @1]), @"the model is the list on screen");
            Check(!MSBDSR18SameList(a12z, @[@1, @5, @4, @1]) && !MSBDSR18SameList(a12z, @[@1, @5, @5, @1, @1]) && !MSBDSR18SameList(nil, @[]) && !MSBDSR18SameList(@[], @[]), @"another number of sections or rows: not the list on screen");
            double up = -1, down = -1;
            MSBDSR18CardInsets(35, 17.5, 17.5, &up, &down);
            Check(up == 17.5 && down == 17.5, @"insets: Apple's gap above and below our cards");
            MSBDSR18CardInsets(35, 35, 0, &up, &down);
            Check(up == 35 && down == 0, @"insets: the gap all on one side of a section");
            MSBDSR18CardInsets(10, 17.5, 17.5, &up, &down);
            Check(up == 0 && down == 0, @"insets: never below 0");
        }
        // search: title contains the text, case / accents / width ignored; no text: every row
        Check(MSBDSR18Shows(@"Status Bar", nil) && MSBDSR18Shows(@"Status Bar", @"") && MSBDSR18Shows(@"Status Bar", @"   "), @"no search text: shows");
        Check(MSBDSR18Shows(@"Status Bar", @"stat") && MSBDSR18Shows(@"Status Bar", @"BAR") && MSBDSR18Shows(@"Windows & Multitasking", @"multi"), @"title contains the text");
        Check(MSBDSR18Shows(@"Desktop", @" desk "), @"spaces around the text ignored");
        Check(MSBDSR18Shows(@"Écran", @"ecran") && MSBDSR18Shows(@"Dock", @"ＤＯＣＫ"), @"accents and full-width letters ignored");
        Check(!MSBDSR18Shows(@"Status Bar", @"dock") && !MSBDSR18Shows(nil, @"a") && !MSBDSR18Shows(@"", @"a"), @"no match: hidden");
        Check(MSBDSR18Shows(@"程序坞", @"程序坞") && MSBDSR18Shows(@"网页应用", @"页应") && !MSBDSR18Shows(@"程序坞", @"chengxuwu"), @"Chinese: the word, a part of it; no pinyin");
        // (1229: ours where Apple finds nothing -- fits, a list of Apple's, there now, since the last letter, a question seen, since its answer)
        Check(MSBDSR18StandsAlone(YES, NO, NO, 0.8, YES, 0.2), @"alone: answered, and no list of Apple's");
        Check(!MSBDSR18StandsAlone(YES, YES, NO, 5, YES, 5) && !MSBDSR18StandsAlone(YES, YES, YES, 5, YES, 5), @"alone: never with a list of Apple's, there or not");
        Check(!MSBDSR18StandsAlone(NO, NO, NO, 5, YES, 5) && !MSBDSR18StandsAlone(NO, NO, YES, 5, YES, 5), @"alone: not without a row of ours");
        Check(!MSBDSR18StandsAlone(YES, NO, NO, 0.55, YES, 3) && !MSBDSR18StandsAlone(YES, NO, NO, 0.8, YES, 0.05) && !MSBDSR18StandsAlone(YES, NO, NO, 1.5, YES, -1), @"alone: not before the letter's own answer, and a moment after it");
        Check(MSBDSR18StandsAlone(YES, NO, YES, 0, YES, -1), @"alone: there already, it stays while one types on");
        Check(MSBDSR18StandsAlone(YES, NO, NO, 2.1, YES, -1) && !MSBDSR18StandsAlone(YES, NO, NO, 1.0, NO, -1) && MSBDSR18StandsAlone(YES, NO, NO, 1.3, NO, -1), @"alone: by the time alone when no answer comes or no question is seen");
        // links General is asked to follow
        Link(@"MSBD_PL_MacStatusBarPrefs", @"MSBD_PL_MacStatusBarPrefs", @"");
        Link(@"MSBD_PL_MacStatusBarPrefs/GO_APPS", @"MSBD_PL_MacStatusBarPrefs", @"GO_APPS");
        Link(@"MAC_WINDOWS/WINDOW_ENGINE", @"MAC_WINDOWS", @"WINDOW_ENGINE");
        Link(@"MAC_OPTIMIZE_PERFORMANCE/RECENT_CRASH_REPORTS", @"MAC_OPTIMIZE_PERFORMANCE", @"RECENT_CRASH_REPORTS");
        Link(@"MSBD_PL_DockMagnificationPrefs/DOWNLOADS/X", @"MSBD_PL_DockMagnificationPrefs", @"DOWNLOADS/X");
        Link(@"MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR", @"MAC_LOCK_SCREEN", @"#HIDE_LOCK_STATUS_BAR");
        Link(@"MAC_KEYBOARD%23Tab%20Key%20Toggles%20Mute", @"MAC_KEYBOARD", @"%23Tab%20Key%20Toggles%20Mute");
        Link(@"MAC_WEB_APPS", @"MAC_WEB_APPS", @"");
        Link(@"About", nil, nil);
        Link(@"GESTURES/BOTTOM_LEFT_CORNER_SWIPE", nil, nil);
        Link(@"MSBD_PL_SnowBoard", nil, nil);
        Link(@"MAC_WINDOWSX", nil, nil);                 // (another row whose name merely starts the same)
        Link(@"SSH_TOGGLE", nil, nil);                   // (a switch: no page; General follows it as before)
        Link(@"", nil, nil);
        Link(nil, nil, nil);
        Link(@"/MAC_WINDOWS", nil, nil);
        // the prepare step's path: the link's whole path as 18.5 hands it (found on the device: the row's name doubled made a second, different link)
        Check([MSBDSR18PreparePath(@"MSBD_PL_MacStatusBarPrefs", @"MSBD_PL_MacStatusBarPrefs") isEqualToString:@"MSBD_PL_MacStatusBarPrefs"], @"prepare: the whole path as handed");
        Check([MSBDSR18PreparePath(@"MAC_WINDOWS", @"MAC_WINDOWS/WINDOW_ENGINE") isEqualToString:@"MAC_WINDOWS/WINDOW_ENGINE"], @"prepare: whole path with the rest");
        Check([MSBDSR18PreparePath(@"MAC_LOCK_SCREEN", @"MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR") isEqualToString:@"MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR"], @"prepare: whole path with a row");
        Check([MSBDSR18PreparePath(@"MAC_WINDOWS", @"WINDOW_ENGINE") isEqualToString:@"MAC_WINDOWS/WINDOW_ENGINE"], @"prepare: only the rest handed");
        Check([MSBDSR18PreparePath(@"MAC_WINDOWS", nil) isEqualToString:@"MAC_WINDOWS"] && [MSBDSR18PreparePath(@"MAC_WINDOWS", @"") isEqualToString:@"MAC_WINDOWS"], @"prepare: no path: the row");
        Check([MSBDSR18PreparePath(@"MAC_WINDOWS", @"MAC_WINDOWSX") isEqualToString:@"MAC_WINDOWS/MAC_WINDOWSX"], @"prepare: a name that merely starts the same is a rest");
        {
            NSString *i1 = nil, *r1 = nil, *i2 = nil, *r2 = nil;
            MSBDSR18LinkFor(MSBDSR18PreparePath(@"MSBD_PL_MacStatusBarPrefs", @"MSBD_PL_MacStatusBarPrefs"), MSBDSR18PageIDs(), &i1, &r1);
            MSBDSR18LinkFor(@"MSBD_PL_MacStatusBarPrefs", MSBDSR18PageIDs(), &i2, &r2);
            Check([i1 isEqualToString:i2] && [r1 isEqualToString:r2] && [r1 isEqualToString:@""], [NSString stringWithFormat:@"prepare and handle: one link (%@ / %@ vs %@ / %@)", i1, r1, i2, r2]);
        }
        // Apple's rows whose pages ours show (0478b): found by their names, once, never the only row of a card
        {
            NSArray *plain = @[@[@"account"], @[@"airplane", @"wifi", @"bluetooth"], @[@"general", @"accessibility", @"multitaskingAndGestures", @"wallpaper"], @[@"multitaskingAndGesturesX", @"focus"], @[@"alone"]];
            NSInteger sec = -1, item = -1, n = -1;
            Check(MSBDSR18RowPlace(plain, @"multitaskingAndGestures", &sec, &item, &n) && sec == 2 && item == 2 && n == 4, @"Apple's row by its name: section 2, row 2 of 4");
            NSArray *pencil = @[@[@"account"], @[@"airplane", @"wifi", @"bluetooth"], @[@"general", @"accessibility", @"applePencil", @"multitaskingAndGestures", @"wallpaper"]];
            Check(MSBDSR18RowPlace(pencil, @"multitaskingAndGestures", &sec, &item, &n) && sec == 2 && item == 3 && n == 5, @"... one further down with Apple Pencil's row above it");
            Check(MSBDSR18RowPlace(plain, @"general", &sec, &item, &n) && item == 0 && MSBDSR18RowPlace(plain, @"wallpaper", &sec, &item, &n) && item == 3, @"... a card's first and last row");
            Check(!MSBDSR18RowPlace(plain, @"Multitasking & Gestures", &sec, &item, &n) && !MSBDSR18RowPlace(plain, @"stageManager", &sec, &item, &n), @"no row of that name (a title is none): nothing");
            Check(!MSBDSR18RowPlace(@[@[@"a", @"x"], @[@"x", @"b"]], @"x", &sec, &item, &n) && !MSBDSR18RowPlace(@[@[@"a", @"x", @"x"]], @"x", &sec, &item, &n), @"there twice: nothing");
            Check(!MSBDSR18RowPlace(nil, @"general", &sec, &item, &n) && !MSBDSR18RowPlace(@[], @"general", &sec, &item, &n) && !MSBDSR18RowPlace(plain, nil, &sec, &item, &n) && !MSBDSR18RowPlace(plain, @"", &sec, &item, &n), @"the sections or the name not known: nothing");
            Check(!MSBDSR18RowPlace(plain, @"alone", &sec, &item, &n), @"the only row of a card: nothing (no empty card)");
            // it goes while our page is the place for it
            Check(MSBDSR18RowGoes(YES, YES, NO, 2, 4, YES) && MSBDSR18RowGoes(YES, YES, NO, 2, 4, NO), @"in the middle of its card: it goes");
            Check(!MSBDSR18RowGoes(NO, YES, NO, 2, 4, YES), @"our page is not the place (off, stock bar, untested iPadOS): Apple's row stays");
            Check(!MSBDSR18RowGoes(YES, NO, NO, 2, 4, YES), @"our row is not in the sidebar: Apple's row stays");
            Check(!MSBDSR18RowGoes(YES, YES, YES, 2, 4, YES), @"links could not be sent on: Apple's row stays");
            Check(MSBDSR18RowGoes(YES, YES, NO, 0, 4, YES) && MSBDSR18RowGoes(YES, YES, NO, 3, 4, YES) && !MSBDSR18RowGoes(YES, YES, NO, 0, 4, NO) && !MSBDSR18RowGoes(YES, YES, NO, 3, 4, NO), @"a card's first or last row: only when its neighbour can have the round corners");
            // Apple's page asked for (a link, search, Settings' memory): on to our page's row, a few times at most
            Check(MSBDSR18WayFor(YES, NO, 0) == MSBDSR18SendOn && MSBDSR18WayFor(YES, NO, MSBD_SR18_SEND_ON_MAX - 1) == MSBDSR18SendOn, @"Apple's page alone in the column: sent on");
            Check(MSBDSR18WayFor(YES, YES, 0) == MSBDSR18Stay, @"Apple's page opened by ours: it stays");
            Check(MSBDSR18WayFor(NO, NO, 0) == MSBDSR18Stay && MSBDSR18WayFor(NO, NO, 9) == MSBDSR18Stay, @"Apple's row is there: its page stays");
            Check(MSBDSR18WayFor(YES, NO, MSBD_SR18_SEND_ON_MAX) == MSBDSR18GiveUp, @"it does not hold: given up, never a loop");
            // links to Apple's rows our Pointer and Keyboard pages show
            struct { NSString *page, *path, *ident, *rest; } l[] = {
                {@"PSGGeneralController", @"POINTERS", @"MAC_POINTER", @""}, {@"PSGGeneralController", @"POINTERS/SCROLL", @"MAC_POINTER", @"SCROLL"},
                {@"PSGGeneralController", @"POINTERS#SCROLL", @"MAC_POINTER", @"SCROLL"}, {@"PSGGeneralController", @"POINTERS%23SCROLL", @"MAC_POINTER", @"SCROLL"},
                {@"PSGGeneralController", @"Keyboard/Hardware Keyboard", @"MAC_KEYBOARD", @""}, {@"PSGGeneralController", @"Keyboard/Hardware%20Keyboard/MODS", @"MAC_KEYBOARD", @"MODS"},
                {@"KeyboardController", @"Hardware Keyboard", @"MAC_KEYBOARD", @""},
                {@"PSGGeneralController", @"Keyboard/HardwareKeyboard", @"MAC_KEYBOARD", @""}, {@"KeyboardController", @"HardwareKeyboard/MODS", @"MAC_KEYBOARD", @"MODS"}, {@"AccessibilitySettingsController", @"POINTER_CONTROL", @"MAC_POINTER", @""},
                {@"PSGGeneralController", @"Keyboard", nil, nil}, {@"PSGGeneralController", @"Keyboard/SHORTCUTS", nil, nil}, {@"PSGGeneralController", @"POINTERSX", nil, nil},
                {@"PSGGeneralController", @"POINTER_CONTROL", nil, nil}, {@"KeyboardController", @"POINTERS", nil, nil}, {@"AccessibilitySettingsController", @"VOICEOVER", nil, nil},
                {@"PSGGeneralController", @"", nil, nil}, {@"PSGGeneralController", nil, nil, nil}, {nil, @"POINTERS", nil, nil},
            };
            for (size_t k = 0; k < sizeof(l) / sizeof(l[0]); k++) {
                NSString *i = @"unset", *r = @"unset";
                BOOL is = MSBDSR18NativeLinkFor(l[k].page, l[k].path, &i, &r);
                Check(is == (l[k].ident != nil) && (is ? [i isEqualToString:l[k].ident] && [r isEqualToString:l[k].rest] : !i && !r), [NSString stringWithFormat:@"link %@ on %@ -> %d %@ \"%@\"", l[k].path, l[k].page, is, i, r]);
            }
        }
        // where the rows are
        Check(!MSBDSR18InSidebar(NO, 1, 1), @"15-17: never the sidebar code");
        Check(MSBDSR18InSidebar(YES, 1, -1) && MSBDSR18InSidebar(YES, 1, 0), @"18, our footer in the sidebar: sidebar");
        Check(!MSBDSR18InSidebar(YES, 0, 1), @"18, sidebar not as expected: General, whatever the record");
        Check(MSBDSR18InSidebar(YES, -1, 1) && !MSBDSR18InSidebar(YES, -1, 0) && !MSBDSR18InSidebar(YES, -1, -1), @"18, sidebar not seen yet: the record (none: General)");
        Check([MSBDWindowsSettingsPathFor(YES, YES) isEqualToString:@"Settings > Windows & Multitasking"] && [MSBDWindowsSettingsPathFor(YES, NO) isEqualToString:@"Settings > General > Windows & Multitasking"]
              && [MSBDWindowsSettingsPathFor(NO, NO) isEqualToString:@"Settings > Windows & Multitasking"], @"the notices' path");
        // a narrow window (one column) and back: the list in use decides, General takes the rows back when there is none
        Check(MSBDSR18PlaceAfter(-1, YES, NO) == 1 && MSBDSR18PlaceAfter(0, YES, NO) == 1 && MSBDSR18PlaceAfter(1, YES, YES) == 1, @"our footer in the list in use: the sidebar, at once");
        Check(MSBDSR18PlaceAfter(1, NO, NO) == 1 && MSBDSR18PlaceAfter(-1, NO, NO) == -1 && MSBDSR18PlaceAfter(0, NO, NO) == 0, @"no such list yet, more looks to come: as it was");
        Check(MSBDSR18PlaceAfter(1, NO, YES) == 0 && MSBDSR18PlaceAfter(-1, NO, YES) == 0, @"no such list at the last look: General");
        Check(!MSBDSR18InSidebar(YES, MSBDSR18PlaceAfter(1, NO, YES), 1) && MSBDSR18InSidebar(YES, MSBDSR18PlaceAfter(0, YES, NO), 0), @"narrow without a list of ours: General has the rows; wide again: the sidebar");
        // the cards' edges: a list 420 wide whose first 100 are off the screen, a card of Apple's from 116 to 404; the same numbers in a
        // right-to-left language (the layout counts from the leading side)
        double l = -1, t = -1;
        MSBDSR18Edges(116, 404, 420, &l, &t);
        Check(l == 116 && t == 16, [NSString stringWithFormat:@"edges, from the leading side: %g / %g", l, t]);
        MSBDSR18Edges(-4, 430, 420, &l, &t);
        Check(l == 0 && t == 0, @"edges: never below 0");
        // a switch of ours: what was asked for until it is so, then what is
        Check(MSBDSR18SwitchShows(NO, YES, YES, 0) && MSBDSR18SwitchShows(NO, YES, YES, 1.5) && !MSBDSR18SwitchShows(YES, YES, NO, 0.5), @"switch: no jump back while the answer is on its way");
        Check(!MSBDSR18SwitchShows(NO, YES, YES, MSBD_SR18_SWITCH_WAIT) && MSBDSR18SwitchShows(YES, YES, NO, 60), @"switch: no answer in time: what is");
        Check(MSBDSR18SwitchShows(YES, NO, NO, 0) && !MSBDSR18SwitchShows(NO, NO, YES, 0) && MSBDSR18SwitchShows(YES, YES, NO, -5), @"switch: nothing asked (or the clock set back): what is");
        // one page of ours in place of another: covered only while a page of Apple's below would show, off once the page is there or the looks are used up
        Check(MSBDSR18Uncovers(YES, 1, 2) && MSBDSR18Uncovers(YES, 2, 4) && !MSBDSR18Uncovers(YES, 1, 1) && !MSBDSR18Uncovers(YES, 0, 1) && !MSBDSR18Uncovers(NO, 1, 2), @"the column covered: ours to ours in two columns only");
        Check(!MSBDSR18CoverGoes(YES, NO, NO, 1) && !MSBDSR18CoverGoes(YES, YES, YES, 1) && MSBDSR18CoverGoes(YES, YES, NO, 60) && MSBDSR18CoverGoes(NO, NO, YES, 60) && MSBDSR18CoverGoes(YES, NO, YES, 0), @"the picture goes: the page there and nothing moving, not wanted any more, or at the last look");
    }
    printf("%s test-sidebarrows18: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
