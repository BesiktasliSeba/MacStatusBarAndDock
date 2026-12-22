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
        Check(![MSBDSR18PageIDs() containsObject:@"SSH_TOGGLE"] && ![MSBDSR18PageIDs() containsObject:@"HOMEBAR_TOGGLE"] && MSBDSR18PageIDs().count == 9, @"page rows: every row but the two switches");
        // search: title contains the text, case / accents / width ignored; no text: every row
        Check(MSBDSR18Shows(@"Status Bar", nil) && MSBDSR18Shows(@"Status Bar", @"") && MSBDSR18Shows(@"Status Bar", @"   "), @"no search text: shows");
        Check(MSBDSR18Shows(@"Status Bar", @"stat") && MSBDSR18Shows(@"Status Bar", @"BAR") && MSBDSR18Shows(@"Windows & Multitasking", @"multi"), @"title contains the text");
        Check(MSBDSR18Shows(@"Desktop", @" desk "), @"spaces around the text ignored");
        Check(MSBDSR18Shows(@"Écran", @"ecran") && MSBDSR18Shows(@"Dock", @"ＤＯＣＫ"), @"accents and full-width letters ignored");
        Check(!MSBDSR18Shows(@"Status Bar", @"dock") && !MSBDSR18Shows(nil, @"a") && !MSBDSR18Shows(@"", @"a"), @"no match: hidden");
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
    }
    printf("%s test-sidebarrows18: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
