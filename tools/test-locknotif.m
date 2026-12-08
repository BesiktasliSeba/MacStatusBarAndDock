// test-locknotif.m -- Headless Mac logic tests for grouped Lock Screen notifications (Group Notifications by App, 1.8.9.5).
// Covers T1 (insert/modify/remove + recency sort), T2 (selection + direct switch + auto-collapse),
// T3 (live reconciliation), T4 (request eligibility: Now Playing / Live Activity / full-screen alarms exempt),
// T5 (badge formatting + collapse on sleep), T6 (Axon-parity centering, pill sizing, contrast & renderSignature),
// T7 (4.0 s section & clear-all tombstones), and T8 (fail-open invariant: every strip precondition required).
#import <Foundation/Foundation.h>
#include "../common/MacLockNotifModel.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

int main(void) {
    @autoreleasepool {
        // T1: Insert, modify without duplicate count, and recency ordering
        MLNotifModel *m = [MLNotifModel new];
        [m upsertRequestID:@"sms1" sectionID:@"com.apple.MobileSMS" appName:@"Messages" timestamp:10.0];
        [m upsertRequestID:@"sms2" sectionID:@"com.apple.MobileSMS" appName:@"Messages" timestamp:20.0];
        [m upsertRequestID:@"sms3" sectionID:@"com.apple.MobileSMS" appName:@"Messages" timestamp:30.0];
        [m upsertRequestID:@"mail1" sectionID:@"com.apple.mobilemail" appName:@"Mail" timestamp:15.0];
        [m upsertRequestID:@"mail2" sectionID:@"com.apple.mobilemail" appName:@"Mail" timestamp:25.0];

        NSArray<MLNotifGroupEntry *> *g = [m orderedGroups];
        CHECK(g.count == 2 && [g[0].sectionID isEqualToString:@"com.apple.MobileSMS"] && g[0].count == 3 && g[1].count == 2,
              "T1a: ordered [Messages(3), Mail(2)] by newest timestamp");

        [m upsertRequestID:@"mail3" sectionID:@"com.apple.mobilemail" appName:@"Mail" timestamp:40.0];
        g = [m orderedGroups];
        CHECK([g[0].sectionID isEqualToString:@"com.apple.mobilemail"] && g[0].count == 3,
              "T1b: new Mail(t=40) moves Mail to index 0");

        // Modify existing sms2 -> t=50 (must NOT increment count beyond 3)
        [m upsertRequestID:@"sms2" sectionID:@"com.apple.MobileSMS" appName:@"Messages" timestamp:50.0];
        g = [m orderedGroups];
        CHECK([g[0].sectionID isEqualToString:@"com.apple.MobileSMS"] && g[0].count == 3 && [m totalNotificationCount] == 6,
              "T1c: modifying existing request updates recency without duplicating count");
        CHECK([m countForSection:@"com.apple.MobileSMS"] == 3 && [m countForSection:@"com.apple.none"] == 0,
              "T1d: countForSection returns exact count");

        // T2: Selection, direct app switch, toggle collapse, and auto-collapse when section empties
        CHECK(m.selectedSection == nil, "T2a: starts collapsed");
        [m toggleSectionSelection:@"com.apple.MobileSMS"];
        CHECK([m.selectedSection isEqualToString:@"com.apple.MobileSMS"], "T2b: tapping Messages expands Messages");
        [m toggleSectionSelection:@"com.apple.mobilemail"];
        CHECK([m.selectedSection isEqualToString:@"com.apple.mobilemail"], "T2c: tapping Mail switches directly to Mail");
        [m toggleSectionSelection:@"com.apple.mobilemail"];
        CHECK(m.selectedSection == nil, "T2d: tapping active Mail again collapses to nil");

        [m toggleSectionSelection:@"com.apple.mobilemail"];
        [m removeRequestID:@"mail1"];
        [m removeRequestID:@"mail2"];
        CHECK([m.selectedSection isEqualToString:@"com.apple.mobilemail"], "T2e: stays selected while 1 Mail remains");
        [m removeRequestID:@"mail3"];
        CHECK(m.selectedSection == nil, "T2f: auto-collapses when selected section count reaches 0");

        // T3: Reconcile prunes APNs-revoked ghosts
        [m upsertRequestID:@"cal1" sectionID:@"com.apple.mobilecal" appName:@"Calendar" timestamp:60.0];
        [m reconcileWithLiveRequestIDs:[NSSet setWithObjects:@"sms1", @"sms3", nil]];
        g = [m orderedGroups];
        CHECK(g.count == 1 && [g[0].sectionID isEqualToString:@"com.apple.MobileSMS"] && g[0].count == 2,
              "T3a: reconcile purges revoked IDs and empty apps");

        // T4: Request eligibility (Now Playing, Live Activities, full-screen alarms, and missing IDs are never withheld)
        CHECK(!MLNotifCanGroupRequest(NO, YES, @"com.apple.tips", NO), "T4a: missing requestID is exempt");
        CHECK(!MLNotifCanGroupRequest(YES, NO, @"", NO), "T4b: missing sectionID is exempt");
        CHECK(!MLNotifCanGroupRequest(YES, YES, @"com.apple.MediaRemoteUI", NO), "T4c: Now Playing MediaRemoteUI is exempt");
        CHECK(!MLNotifCanGroupRequest(YES, YES, @"com.apple.clock.LiveActivity", NO), "T4d: Live Activity is exempt");
        CHECK(!MLNotifCanGroupRequest(YES, YES, @"com.apple.mobiletimer", YES), "T4e: full-screen alarm presentation is exempt");
        CHECK(MLNotifCanGroupRequest(YES, YES, @"com.apple.tips", NO), "T4f: regular app notification is groupable");
        CHECK(MLNotifCanGroupRequest(YES, YES, @"com.apple.mobiletimer", NO), "T4g: non-fullscreen Clock notification is groupable");
        CHECK(MLNotifIsExemptAdjunctOrActivity(@"CSAdjunctItemView", @""), "T4h: CSAdjunctItemView exempt");
        CHECK(MLNotifIsExemptAdjunctOrActivity(@"ACUISActivityHostViewController", @""), "T4i: Live Activity host exempt");

        // T5: Badge formatting & collapse on sleep
        CHECK(MLNotifBadgeText(0) == nil, "T5a: 0 count has nil badge");
        CHECK([MLNotifBadgeText(1) isEqualToString:@"1"] && [MLNotifBadgeText(99) isEqualToString:@"99"], "T5b: 1..99 exact");
        CHECK([MLNotifBadgeText(100) isEqualToString:@"99+"] && [MLNotifBadgeText(9999) isEqualToString:@"99+"], "T5c: >=100 renders 99+");

        [m toggleSectionSelection:@"com.apple.MobileSMS"];
        [m onCoverSheetSleep];
        CHECK(m.selectedSection == nil && [m totalNotificationCount] == 2, "T5d: display sleep collapses open group while keeping unread counts");

        // T6: Axon-parity geometry (64x90 cell, 10 pt spacing, centered inset, 30..56 pt pill, luminance contrast) & renderSignature
        CHECK(MLS_NOTIF_STRIP_H == 90.0 && MLS_NOTIF_CELL_W == 64.0 && MLS_NOTIF_CELL_H == 90.0 && MLS_NOTIF_ICON_SIZE == 44.0 && MLS_NOTIF_CELL_SPACING == 10.0,
              "T6a: Axon-matching strip/cell/icon/spacing constants (90, 64x90, 44, 10)");
        // Two 64 pt cells + 10 pt spacing = 138 pt inside 556 pt strip -> floor((556 - 138) / 2) = 209 pt
        CHECK(MLNotifCenteredHorizontalInset(556.0, 2, 64.0, 10.0) == 209.0, "T6b: 2 cells centered in 556 pt strip -> 209 pt inset");
        // Overflow: 10 cells = 730 pt > 556 pt -> 0 inset (horizontal scroll)
        CHECK(MLNotifCenteredHorizontalInset(556.0, 10, 64.0, 10.0) == 0.0, "T6c: overflowing strip uses 0 inset for horizontal scroll");
        CHECK(MLNotifCenteredHorizontalInset(0.0, 2, 64.0, 10.0) == 0.0 && MLNotifCenteredHorizontalInset(556.0, 0, 64.0, 10.0) == 0.0,
              "T6d: zero width or zero items -> 0 inset");
        CHECK(MLNotifBadgePillWidth(8.0) == 30.0 && MLNotifBadgePillWidth(28.0) == 38.0 && MLNotifBadgePillWidth(80.0) == 56.0,
              "T6e: badge pill width min 30 pt, expands for wider text, caps at 56 pt");
        // The pill as Axon's on iPadOS 15.6.1 (3 Dec): the 1x1 premultiplied pixel as it is; white text on every pill
        {
            const uint8_t tips[4] = {211, 164, 48, 221};   // (Tips drawn 1x1: corners transparent, the colour premultiplied)
            uint8_t rgb[3] = {0, 0, 0};
            MLNotifBadgePillRGB(tips, rgb);
            CHECK(rgb[0] == 211 && rgb[1] == 164 && rgb[2] == 48, "T6f: the pill is the premultiplied 1x1 pixel as it is (Tips 211,164,48 as with Axon), not unpremultiplied");
        }
        CHECK(!MLNotifBadgeNeedsDarkText(211, 164, 48) && !MLNotifBadgeNeedsDarkText(143, 143, 144), "T6g: Tips and Clock pills use white text");
        CHECK(!MLNotifBadgeNeedsDarkText(240, 240, 240), "T6h: a near-white pill keeps white text too (as Axon's)");

        NSString *sig1 = [m renderSignature];
        NSString *sig2 = [m renderSignature];
        CHECK([sig1 isEqualToString:sig2], "T6i: renderSignature is deterministic");
        [m toggleSectionSelection:@"com.apple.MobileSMS"];
        NSString *sig3 = [m renderSignature];
        CHECK(![sig3 isEqualToString:sig1], "T6j: renderSignature changes when selectedSection changes");

        // T7: 4.0 s tombstone for section Clear and Clear All prevents async BBServer snap-back while allowing newer arrivals
        MLNotifModel *mc = [MLNotifModel new];
        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:105.0];
        [mc upsertRequestID:@"pref2" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:102.0 now:105.0];
        [mc upsertRequestID:@"tips1" sectionID:@"com.apple.tips" appName:@"Tips" timestamp:103.0 now:105.0];
        [mc toggleSectionSelection:@"com.apple.Preferences"];
        [mc removeAllInSection:@"com.apple.Preferences" now:110.0];
        CHECK([mc totalNotificationCount] == 1 && mc.selectedSection == nil, "T7a: clearing Preferences drops count 3 -> 1 and auto-collapses");

        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:110.01];
        [mc upsertRequestID:@"pref2" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:102.0 now:111.80];
        CHECK([mc totalNotificationCount] == 1 && [mc orderedGroups].count == 1,
              "T7b: tombstone suppresses re-ingest of cleared requests during 4.0 s async BBServer withdrawal window");

        [mc upsertRequestID:@"pref3-new" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:111.5 now:111.5];
        CHECK([mc totalNotificationCount] == 2 && [mc orderedGroups].count == 2,
              "T7c: genuinely newer notification arriving after Clear is ingested immediately");

        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:115.0];
        CHECK([mc totalNotificationCount] == 3, "T7d: tombstone expires cleanly after 4.0 s");

        [mc clearAllWithTombstonesAt:120.0];
        CHECK([mc totalNotificationCount] == 0 && mc.selectedSection == nil, "T7e: clearAllWithTombstones clears all groups");
        [mc upsertRequestID:@"tips1" sectionID:@"com.apple.tips" appName:@"Tips" timestamp:103.0 now:121.0];
        CHECK([mc totalNotificationCount] == 0, "T7f: clearAll tombstone suppresses in-flight snap-back");
        [mc upsertRequestID:@"tips-new" sectionID:@"com.apple.tips" appName:@"Tips" timestamp:121.5 now:121.5];
        CHECK([mc totalNotificationCount] == 1, "T7g: newer notification after clearAll arrives cleanly");

        // T8: Fail-open invariant ("if our strip cannot draw, the regular list shows; no notification ever lost")
        MLNotifFailOpenFacts ok = {
            .featureActive = YES,
            .stripMounted = YES,
            .hostAlive = YES,
            .stripVisible = YES,
            .stripInLiveWindow = YES,
            .stripWidth = 556.0,
            .stripHeight = 90.0,
            .modalSuppressed = NO,
            .faultInjected = NO,
            .sectionInModel = YES,
        };
        CHECK(MLNotifCanWithholdFromList(ok) && !strcmp(MLNotifFailOpenReason(ok), "ok"),
              "T8a: healthy mounted visible laid-out strip may own the list");

        MLNotifFailOpenFacts f;
        f = ok; f.featureActive = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "inactive"), "T8b: inactive -> fail open");
        f = ok; f.faultInjected = YES; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "fault"), "T8c: debug fault -> fail open");
        f = ok; f.modalSuppressed = YES; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "modal"), "T8d: modal/passcode/Today -> fail open");
        f = ok; f.stripMounted = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "unmounted"), "T8e: unmounted strip -> fail open");
        f = ok; f.stripVisible = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "hidden"), "T8f: hidden/transparent strip -> fail open");
        f = ok; f.stripInLiveWindow = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "no-window"), "T8g: offscreen/hidden window -> fail open");
        f = ok; f.stripWidth = 63.0; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "narrow"), "T8h: strip narrower than 1 cell (64 pt) -> fail open");
        f = ok; f.stripHeight = 39.0; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "short"), "T8i: collapsed/short strip (<40 pt) -> fail open");
        f = ok; f.sectionInModel = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "missing-section"), "T8j: section absent from model -> fail open");
        f = ok; f.hostAlive = NO; CHECK(!MLNotifCanWithholdFromList(f) && !strcmp(MLNotifFailOpenReason(f), "host"), "T8k: the host does not have the strip alive (1.8.9.5 on 18.5: never in a window) -> fail open");
        f = ok; f.hostAlive = NO; f.stripInLiveWindow = YES; CHECK(!MLNotifCanWithholdFromList(f), "T8l: a strip in a window its host does not hold alive still fails open");

        // T10 (F50R): the strip's host per iPadOS: 15-17 the adjunct stack (1.8.9.5's, proven there); 18 the notification list's own view (1.8.9.7,
        // seen on a running iPadOS 18.5; 1.8.9.6 had none there) and any other version none (the part is unavailable there, never guessed)
        CHECK(MLNotifHostKindForOS(15) == kMLNotifHostStack && MLNotifHostKindForOS(16) == kMLNotifHostStack && MLNotifHostKindForOS(17) == kMLNotifHostStack,
              "T10a: iPadOS 15, 16 and 17 get the adjunct stack host");
        CHECK(MLNotifHostKindForOS(18) == kMLNotifHost18, "T10b: iPadOS 18 gets its own host (the list's own view, 1.8.9.7)");
        CHECK(MLNotifHostKindForOS(14) == kMLNotifHostNone && MLNotifHostKindForOS(19) == kMLNotifHostNone && MLNotifHostKindForOS(26) == kMLNotifHostNone
              && MLNotifHostKindForOS(0) == kMLNotifHostNone && MLNotifHostKindForOS(-1) == kMLNotifHostNone, "T10c: any other version: no host (unavailable, not guessed)");
        CHECK(MLNotifGroupsOffered(15) && MLNotifGroupsOffered(16) && MLNotifGroupsOffered(17) && MLNotifGroupsOffered(18) && !MLNotifGroupsOffered(14)
              && !MLNotifGroupsOffered(19) && !MLNotifGroupsOffered(0) && !MLNotifGroupsOffered(-1) && !MLNotifGroupsOffered(4294967313L)
              && !MLNotifGroupsOffered(4294967314L), "T10d: Group Notifications by App offered (its Settings row) on 15 to 18 only, as the hosts go");

        // T11: the host-dead verdict at an appearance's end, and the stand-down after MLS_NOTIF_HOST_DEAD_LIMIT dead appearances in a row
        CHECK(!MLNotifHostStandsDown(0) && !MLNotifHostStandsDown(1) && MLNotifHostStandsDown(2) && MLNotifHostStandsDown(3), "T11a: stands down at two dead appearances in a row, not at one");
        CHECK(MLNotifHostDeadNext(0, YES, NO, YES, 5.0) == 1 && MLNotifHostDeadNext(1, YES, NO, YES, 5.0) == 2, "T11b: mounted, groups to show, never alive: one more dead appearance");
        CHECK(MLNotifHostDeadNext(1, YES, YES, YES, 5.0) == 0, "T11c: alive once in an appearance: the count starts again");
        CHECK(MLNotifHostDeadNext(1, NO, NO, YES, 5.0) == 1, "T11d: not mounted in the appearance: no verdict");
        CHECK(MLNotifHostDeadNext(1, YES, NO, NO, 5.0) == 1, "T11e: nothing to group (or the strip held back by a modal) in the appearance: no verdict");
        CHECK(MLNotifHostDeadNext(1, YES, NO, YES, 1.9) == 1 && MLNotifHostDeadNext(1, YES, NO, YES, 2.0) == 2, "T11f: a wake and sleep under 2 s gives no verdict; 2 s does");
        CHECK(MLNotifHostDeadNext(1, YES, NO, YES, NAN) == 1 && MLNotifHostDeadNext(1, YES, NO, YES, -3.0) == 1, "T11g: a broken time gives no verdict");

        // T9: which input opens a group's options sheet. UIKit asks at every press's touch-down; only a pointer's secondary click,
        // still down, on that group, takes it, once. A finger (buttons 0) and a primary click (1) keep their sheet from the hold.
        int taken = 0;
        CHECK(MLNotifPressTakesSheet(2, &taken, 1, 1) == 1 && taken == 1, "T9a: a secondary click (right button, two-finger click or tap) on a group takes the sheet");
        CHECK(MLNotifPressTakesSheet(2, &taken, 1, 1) == 0, "T9b: ... once: UIKit's second ask for the same press opens no second sheet");
        taken = 0;
        CHECK(MLNotifPressTakesSheet(3, &taken, 1, 1) == 1, "T9c: a secondary click with the primary button also down takes it");
        taken = 0;
        CHECK(MLNotifPressTakesSheet(1, &taken, 1, 1) == 0 && taken == 0, "T9d: a primary click does not (its sheet comes from the hold, its click selects)");
        CHECK(MLNotifPressTakesSheet(0, &taken, 1, 1) == 0 && taken == 0, "T9e: a finger (no button) does not (its sheet comes from the long press, as before)");
        CHECK(MLNotifPressTakesSheet(2, &taken, 0, 1) == 0 && taken == 0, "T9f: a secondary press that is already over does not");
        CHECK(MLNotifPressTakesSheet(2, &taken, 1, 0) == 0 && taken == 0, "T9g: a secondary press on another group or between groups does not");
        CHECK(MLNotifPressTakesSheet(2, NULL, 1, 1) == 0, "T9h: no press state: nothing taken");
        CHECK(MLNotifReleaseSelects(0) && MLNotifReleaseSelects(1), "T9i: a tap or a primary click still opens / closes the group on release");
        CHECK(!MLNotifReleaseSelects(2) && !MLNotifReleaseSelects(3), "T9j: a secondary click's release neither opens nor closes the group (it is its sheet's)");

        if (gFails == 0) {
            printf("PASS: test-locknotif (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-locknotif (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
