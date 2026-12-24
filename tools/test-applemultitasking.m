// Mac test of where Apple keeps its multitasking settings per iPadOS version and how links into them go to our Windows & Multitasking page
// (common/AppleMultitaskingTable.h; 1.6.0).
#import <Foundation/Foundation.h>
#include "../common/AppleMultitaskingTable.h"
static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL %s\n", what.UTF8String); } }
static NSArray *Rows(int e) {   // (the rows our page has from an entry, as read on 16.7.7)
    if (e < 0) return @[];
    NSString *page = @(kMSAMSources[e].page);
    if ([page isEqualToString:@"PSGPiPController"]) return @[@"AUTO_PIP", @"ALLOW_PIP"];
    if ([page isEqualToString:@"PSGGesturesController"]) return @[@"MULTITASKING_GESTURES", @"SBUseSystemGestures", @"CORNER_GESTURES", @"ALLOW_FINGER_TO_SWIPE_FROM_CORNER", @"CORNER_SWIPES", @"BOTTOM_LEFT_CORNER_SWIPE", @"BOTTOM_RIGHT_CORNER_SWIPE"];
    return @[];
}
static void Redirect(int os, NSString *page, NSString *path, NSString *wantPage, NSString *wantRow) {
    NSString *row = @"unset";
    int e = MSAMRedirect(os, page, path, ^NSArray<NSString *> *(int i) { return Rows(i); }, &row);
    BOOL ok = wantPage ? (e >= 0 && [@(kMSAMSources[e].page) isEqualToString:wantPage] && [row isEqualToString:wantRow]) : (e == -1 && row == nil);
    Check(ok, [NSString stringWithFormat:@"redirect %d %@ %@ -> entry %d (%s) row %@, want %@ %@", os, page, path, e, e >= 0 ? kMSAMSources[e].page : "-", row, wantPage, wantRow]);
}
int main(void) {
    @autoreleasepool {
        // the table itself: each entry complete for its kind
        for (int i = 0; i < MSAM_SOURCE_COUNT; i++) {
            const MSAMSource *s = &kMSAMSources[i];
            Check(!s->sidebar || (s->os == 18 && s->kind == MSAMPage && s->bundle && !s->from), [NSString stringWithFormat:@"entry %d: only 18 has a row of the SwiftUI sidebar", i]);
            Check(s->os >= 15 && s->page && *s->page, [NSString stringWithFormat:@"entry %d has its version and Apple's page", i]);
            if (s->kind == MSAMRows) {
                Check(s->from && *s->from, [NSString stringWithFormat:@"rows entry %d names Apple's page that leads there", i]);
                Check(MSAMList(s->expect).count > 0, [NSString stringWithFormat:@"rows entry %d says which rows it needs", i]);
                Check(MSAMList(s->fromRows).count > 0, [NSString stringWithFormat:@"rows entry %d says which of Apple's rows go", i]);
                Check(!s->link && !s->linkRow, [NSString stringWithFormat:@"rows entry %d is no link", i]);
            } else {
                Check(s->kind == MSAMLink || s->kind == MSAMPage, [NSString stringWithFormat:@"entry %d: a known kind", i]);
                Check(s->title && *s->title, [NSString stringWithFormat:@"link entry %d has a title for its row", i]);
                Check(!s->expect && !s->only, [NSString stringWithFormat:@"link entry %d shows no rows of Apple's", i]);
                if (s->kind == MSAMLink || !s->from)
                    Check(!s->from && !s->fromRows, [NSString stringWithFormat:@"link entry %d takes nothing of Apple's (Apple's row stays)", i]);
                else   // (1.8.9.7: a page entry that takes Apple's row out of Settings' main list -- 17 only, one row)
                    Check(s->os == 17 && !strcmp(s->from, "PSUIPrefsListController") && MSAMList(s->fromRows).count == 1, [NSString stringWithFormat:@"page entry %d: only 17 takes one row out of the main list", i]);
                if (s->kind == MSAMLink) {   // (Apple's own link selects Apple's row of the main list: root=<that row>, nothing after it)
                    Check(s->link && s->linkRow && [@(s->link) isEqualToString:[@"prefs:root=" stringByAppendingString:@(s->linkRow)]], [NSString stringWithFormat:@"link entry %d: its link selects its main-list row", i]);
                } else Check(!s->link && !s->linkRow && s->bundle && *s->bundle, [NSString stringWithFormat:@"page entry %d: Apple's page from its bundle, no link", i]);
            }
        }
        Check(MSAMList(NULL).count == 0 && MSAMList("").count == 0 && [MSAMList("a,,b") isEqualToArray:(@[@"a", @"b"])], @"lists: empty, and empty items left out");
        // per version: 16 has General's two pages, in the order our page shows them; 17 and 18 nothing (SwiftUI pages, no rows); 14 nothing
        NSArray *s16 = MSAMSourcesFor(16);
        Check(s16.count == 2, @"16: two entries");
        Check(s16.count == 2 && !strcmp(kMSAMSources[[s16[0] intValue]].page, "PSGPiPController") && !strcmp(kMSAMSources[[s16[1] intValue]].page, "PSGGesturesController"), @"16: Picture in Picture, then Gestures");
        Check(MSAMSourcesFor(14).count == 0, @"14: nothing");
        // 15 (M1 15.6.1): the same two pages of General as 16, in the same order, taking General's same two rows
        NSArray *s15 = MSAMSourcesFor(15);
        Check(s15.count == 2 && !strcmp(kMSAMSources[[s15[0] intValue]].page, "PSGPiPController") && !strcmp(kMSAMSources[[s15[1] intValue]].page, "PSGGesturesController"), @"15: Picture in Picture, then Gestures");
        for (NSNumber *n in s15) Check(kMSAMSources[n.intValue].kind == MSAMRows && !strcmp(kMSAMSources[n.intValue].from, "PSGGeneralController"), @"15: rows, both from General");
        Check(MSAMSourceTaking(15, @"PSGGeneralController", @"PiP_SPEC") >= 0 && MSAMSourceTaking(15, @"PSGGeneralController", @"GESTURES") >= 0, @"15: General's Picture in Picture and Gestures rows are taken");
        Check(MSAMSourceTaking(15, @"DBSHomeScreenPadListController", @"MULTITASKING_DOCK") == -1 && MSAMSourceTaking(15, @"PSGGeneralController", @"About") == -1, @"15: Home Screen & Dock and General's other rows stay");
        Redirect(15, @"PSGGeneralController", @"GESTURES#ALLOW_FINGER_TO_SWIPE_FROM_CORNER", @"PSGGesturesController", @"ALLOW_FINGER_TO_SWIPE_FROM_CORNER");
        Redirect(15, @"PSGGeneralController", @"PiP_SPEC", @"PSGPiPController", @"AUTO_PIP");
        Redirect(15, @"PSGGeneralController", @"Multitasking_Gesture_Switch", @"PSGGesturesController", @"MULTITASKING_GESTURES");
        // 17 and 18: one row that opens Apple's Multitasking & Gestures page (a SwiftUI page: no rows to show). 18 (no URL handler of Settings') Apple's
        // page shown from ours; Apple's row of the SwiftUI sidebar has no room there while ours shows its page (1.9.4, hold switch on), named as
        // Settings' own model names it; hold switch off: it stays. 17 (1.8.9.7, hold switch on): the same kind of row, and Apple's row of the main list taken out while
        // ours shows its page (15 / 16's way); hold switch off: 1.8.9.6's link row by Apple's own link through Settings' URL handler, Apple's row stays.
        NSArray *s17 = MSAMSourcesFor(17), *s18 = MSAMSourcesFor(18);
        Check(s18.count == 1 && kMSAMSources[[s18[0] intValue]].kind == MSAMPage && !kMSAMSources[[s18[0] intValue]].from, @"18: one page row, nothing taken out of a list of Apple's");
#if MSBD_AM18_HIDE_SHIPPED
        Check(MSAMSidebarEntry(18) == [s18.firstObject intValue] && kMSAMSources[MSAMSidebarEntry(18)].sidebar && !strcmp(kMSAMSources[MSAMSidebarEntry(18)].sidebar, "multitaskingAndGestures"), @"18: Apple's row of the sidebar is the one without room, by Settings' own name");
#else
        Check(MSAMSidebarEntry(18) == -1, @"18 (hold switch off): Apple's row of the sidebar stays");
#endif
        Check(MSAMSidebarEntry(14) == -1 && MSAMSidebarEntry(15) == -1 && MSAMSidebarEntry(16) == -1 && MSAMSidebarEntry(17) == -1 && MSAMSidebarEntry(19) == -1, @"15 to 17: no SwiftUI sidebar");
        NSString *mg = @"com.apple.MultitaskingAndGesturesSettings";
#if MSBD_AM17_HIDE_SHIPPED
        Check(s17.count == 1 && kMSAMSources[[s17[0] intValue]].kind == MSAMPage, @"17: one page row (1.8.9.7)");
        if (s17.count == 1) {
            int e17 = [s17[0] intValue];
            const MSAMSource *m = &kMSAMSources[e17];
            Check(!strcmp(m->page, "MultitaskingAndGesturesSettings") && !strcmp(m->bundle, "/System/Library/PreferenceBundles/MultitaskingAndGesturesSettings.bundle"), @"17: Apple's page and bundle as read on 17.5");
            Check(m->from && !strcmp(m->from, "PSUIPrefsListController") && m->fromRows && !strcmp(m->fromRows, "com.apple.MultitaskingAndGesturesSettings"), @"17: Apple's row of the main list is the one taken out");
            Check(!m->link && !m->linkRow, @"17: no link of Apple's any more (Apple's row is not there to take it)");
            Check(!strcmp(m->title, "Multitasking & Gestures"), @"17: Apple's title where its row's can't be read");
            Check(MSAMSourceTaking(17, @"PSUIPrefsListController", mg) == e17, @"17: the main list's Multitasking & Gestures row is taken");
            Check(MSAMSourceTaking(17, @"PSUIPrefsListController", @"GENERAL") == -1 && MSAMSourceTaking(17, @"PSUIPrefsListController", @"MAC_WINDOWS") == -1, @"17: the main list's other rows stay");
            Check(MSAMSourceTaking(17, @"PSGGeneralController", mg) == -1, @"17: only from the main list");
            Check(MSAMSourceTaking(16, @"PSUIPrefsListController", mg) == -1 && MSAMSourceTaking(18, @"PSUIPrefsListController", mg) == -1, @"16 / 18: nothing taken from the main list");
            Check([MSAMPageRowID(e17) isEqualToString:[NSString stringWithFormat:@"MSAM_LINK_%d", e17]], @"17: our page's row for it is MSAM_LINK_<entry>");
            Redirect(17, @"PSUIPrefsListController", mg, @"MultitaskingAndGesturesSettings", MSAMPageRowID(e17));
            // links to Apple's page while its row is out of the main list -> our page's row for it (the link's own path after it); still in: as it is
            NSString *ours = [@"prefs:root=MAC_WINDOWS&path=" stringByAppendingString:MSAMPageRowID(e17)];
            BOOL (^out)(int) = ^BOOL(int e) { return e == e17; };
            BOOL (^in)(int) = ^BOOL(int e) { return NO; };
            struct { NSString *link, *want; } rw[] = {
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettings", ours},
                {@"App-prefs:root=com.apple.MultitaskingAndGesturesSettings", ours},
                {@"prefs:root=COM.APPLE.MULTITASKINGANDGESTURESSETTINGS", ours},
                {@"App-prefs:com.apple.MultitaskingAndGesturesSettings", ours},
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettings&path=STAGE_MANAGER", [ours stringByAppendingString:@"/STAGE_MANAGER"]},
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettings&path=A/B&x=1", [ours stringByAppendingString:@"/A/B&x=1"]},
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettings#GESTURES", [ours stringByAppendingString:@"#GESTURES"]},
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettings%23GESTURES", [ours stringByAppendingString:@"%23GESTURES"]},
                {@"prefs:root=com%2Eapple%2EMultitaskingAndGesturesSettings", ours},
                {@"prefs:root=General&path=GESTURES", @"prefs:root=General&path=GESTURES"},
                {@"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE", @"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE"},
                {@"prefs:root=com.apple.MultitaskingAndGesturesSettingsX", @"prefs:root=com.apple.MultitaskingAndGesturesSettingsX"},
                {@"prefs:path=com.apple.MultitaskingAndGesturesSettings", @"prefs:path=com.apple.MultitaskingAndGesturesSettings"},
                {@"https://com.apple.MultitaskingAndGesturesSettings", @"https://com.apple.MultitaskingAndGesturesSettings"},
                {@"prefs:", @"prefs:"},
            };
            for (size_t k = 0; k < sizeof(rw) / sizeof(rw[0]); k++) {
                NSString *got = MSAMRewriteLink(17, rw[k].link, out);
                Check([got isEqualToString:rw[k].want], [NSString stringWithFormat:@"17 link %@ -> %@ (want %@)", rw[k].link, got, rw[k].want]);
            }
            Check([MSAMRewriteLink(17, @"prefs:root=com.apple.MultitaskingAndGesturesSettings", in) isEqualToString:@"prefs:root=com.apple.MultitaskingAndGesturesSettings"], @"17: Apple's row still in the main list: the link as it is");
            Check([MSAMRewriteLink(16, @"prefs:root=com.apple.MultitaskingAndGesturesSettings", out) isEqualToString:@"prefs:root=com.apple.MultitaskingAndGesturesSettings"]
                  && [MSAMRewriteLink(18, @"prefs:root=com.apple.MultitaskingAndGesturesSettings", out) isEqualToString:@"prefs:root=com.apple.MultitaskingAndGesturesSettings"], @"16 / 18: links as they are");
            Check(MSAMRewriteLink(17, nil, out) == nil, @"no link: nil");
        }
#else
        Check(s17.count == 1 && kMSAMSources[[s17[0] intValue]].kind == MSAMLink, @"17: one link row (hold switch off: 1.8.9.6)");
        if (s17.count == 1) {
            const MSAMSource *m = &kMSAMSources[[s17[0] intValue]];
            Check(!strcmp(m->page, "MultitaskingAndGesturesSettings") && !strcmp(m->bundle, "/System/Library/PreferenceBundles/MultitaskingAndGesturesSettings.bundle"), @"17: Apple's page and bundle as read on 17.5");
            Check(!strcmp(m->link, "prefs:root=com.apple.MultitaskingAndGesturesSettings") && !strcmp(m->linkRow, "com.apple.MultitaskingAndGesturesSettings"), @"17: Apple's main-list row com.apple.MultitaskingAndGesturesSettings");
            Check(!strcmp(m->title, "Multitasking & Gestures"), @"17: Apple's title where its row's can't be read");
        }
        Check(MSAMSourceTaking(17, @"PSUIPrefsListController", mg) == -1, @"17 (hold switch off): Apple's main-list row stays");
        Check([MSAMRewriteLink(17, @"prefs:root=com.apple.MultitaskingAndGesturesSettings", ^BOOL(int e) { return YES; }) isEqualToString:@"prefs:root=com.apple.MultitaskingAndGesturesSettings"], @"17 (hold switch off): links as they are");
#endif
        if (s18.count == 1) {
            const MSAMSource *m = &kMSAMSources[[s18[0] intValue]];
            Check(!strcmp(m->page, "MultitaskingAndGesturesSettings") && !strcmp(m->bundle, "/System/Library/PreferenceBundles/MultitaskingAndGesturesSettings.bundle"), @"18: Apple's page and bundle as read on 18.5");
            Check(!strcmp(m->title, "Multitasking & Gestures"), @"18: the row's title");
        }
        for (NSString *r in @[@"GESTURES", @"PiP_SPEC"]) {
            Check(MSAMSourceTaking(17, @"PSUIPrefsListController", r) == -1 && MSAMSourceTaking(18, @"PSGGeneralController", r) == -1, [NSString stringWithFormat:@"17/18: %@ stays", r]);
        }
        Check(MSAMSourceTaking(18, @"PSGGeneralController", @"com.apple.MultitaskingAndGesturesSettings") == -1, @"18: Apple's sidebar item is in no list a row can be taken out of");
        for (NSNumber *n in s16) Check(!strcmp(kMSAMSources[n.intValue].from, "PSGGeneralController"), @"16: both from General");
        // 16: Stage Manager stays on Apple's Home Screen & Multitasking page (not taken: only where Settings itself sees Stage Manager, and with
        // TrollPad Apple's switch reads another key than SpringBoard acts on)
        for (int i = 0; i < MSAM_SOURCE_COUNT; i++) Check(((kMSAMSources[i].page && !strcmp(kMSAMSources[i].page, "DBSMultitaskingContinuousExposeController")) || (kMSAMSources[i].from && !strcmp(kMSAMSources[i].from, "DBSHomeScreenPadListController"))) ? kMSAMSources[i].os != 16 : YES, @"16: no Stage Manager entry");   // (from is NULL for link and page entries: strcmp on it was undefined)
        // which entry takes which of Apple's rows
        Check(MSAMSourceTaking(16, @"PSGGeneralController", @"PiP_SPEC") >= 0, @"16: General's Picture in Picture row is taken");
        Check(MSAMSourceTaking(16, @"PSGGeneralController", @"GESTURES") >= 0, @"16: General's Gestures row is taken");
        Check(MSAMSourceTaking(16, @"PSGGeneralController", @"About") == -1, @"16: General's other rows stay");
        Check(MSAMSourceTaking(16, @"DBSHomeScreenPadListController", @"PiP_SPEC") == -1, @"16: only on General");
        Check(MSAMSourceTaking(17, @"PSGGeneralController", @"GESTURES") == -1, @"17: nothing taken");
        Check(MSAMSourceTaking(16, nil, @"GESTURES") == -1 && MSAMSourceTaking(16, @"PSGGeneralController", nil) == -1, @"nil page or row: nothing");
        // links into them (the path General's page is handed) -> our page, at the row the link names when our page has it, else the entry's first row
        Redirect(16, @"PSGGeneralController", @"GESTURES", @"PSGGesturesController", @"MULTITASKING_GESTURES");
        Redirect(16, @"PSGGeneralController", @"PiP_SPEC", @"PSGPiPController", @"AUTO_PIP");
        Redirect(16, @"PSGGeneralController", @"GESTURES/BOTTOM_LEFT_CORNER_SWIPE", @"PSGGesturesController", @"BOTTOM_LEFT_CORNER_SWIPE");
        Redirect(16, @"PSGGeneralController", @"GESTURES#ALLOW_FINGER_TO_SWIPE_FROM_CORNER", @"PSGGesturesController", @"ALLOW_FINGER_TO_SWIPE_FROM_CORNER");
        Redirect(16, @"PSGGeneralController", @"PiP_SPEC%23ALLOW_PIP", @"PSGPiPController", @"ALLOW_PIP");
        Redirect(16, @"PSGGeneralController", @"GESTURES/NOT_A_ROW", @"PSGGesturesController", @"MULTITASKING_GESTURES");
        Redirect(16, @"PSGGeneralController", @"Multitasking_Gesture_Switch", @"PSGGesturesController", @"MULTITASKING_GESTURES");   // (Settings' own "Gestures" result)
        Check(MSAMSourceTaking(16, @"PSGGeneralController", @"Multitasking_Gesture_Switch") >= 0 && MSAMList(kMSAMSources[MSAMSourceTaking(16, @"PSGGeneralController", @"Multitasking_Gesture_Switch")].fromRows).count == 1,
              @"16: an alias leads to the entry but is not a row taken out");
        Redirect(16, @"PSGGeneralController", @"About", nil, nil);
        Redirect(16, @"PSGGeneralController", @"KEYBOARD/GESTURES", nil, nil);   // (only Apple's row itself, first in the path)
        Redirect(16, @"PSGGeneralController", @"", nil, nil);
        Redirect(16, @"PSGGeneralController", nil, nil, nil);
        Redirect(16, @"PSGGesturesController", @"GESTURES", nil, nil);
        Redirect(17, @"PSGGeneralController", @"GESTURES", nil, nil);
        Redirect(18, @"PSGGeneralController", @"PiP_SPEC", nil, nil);
        // no rows known for the entry (its page not there): the first row it must have
        NSString *row = nil;
        int e = MSAMRedirect(16, @"PSGGeneralController", @"PiP_SPEC", nil, &row);
        Check(e >= 0 && [row isEqualToString:@"AUTO_PIP"], @"without the page's rows: the first row it must have");
    }
    printf("test-applemultitasking: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
