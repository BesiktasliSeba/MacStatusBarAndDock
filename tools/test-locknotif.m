// test-locknotif.m -- Headless Mac logic tests for grouped Lock Screen notifications (1.8.9.2).
// Covers T1 (insert/modify/remove + recency sort), T2 (selection + auto-collapse on empty),
// T3 (live reconciliation prunes ghosts), T4 (Now Playing & Live Activity exemption + Count pill hiding),
// and T5 (badge formatting + collapse on sleep).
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

        // Modify existing sms2 -> t=50 (must NOT increment count beyond 3!)
        [m upsertRequestID:@"sms2" sectionID:@"com.apple.MobileSMS" appName:@"Messages" timestamp:50.0];
        g = [m orderedGroups];
        CHECK([g[0].sectionID isEqualToString:@"com.apple.MobileSMS"] && g[0].count == 3 && [m totalNotificationCount] == 6,
              "T1c: modifying existing request updates recency without duplicating count");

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

        // T4: Now Playing & Live Activity exemption + stock Count indicator hiding
        CHECK(!MLNotifShouldHideCell(YES, @"CSAdjunctItemView", NO, @"", nil), "T4a: Now Playing CSAdjunctItemView never hidden when collapsed");
        CHECK(!MLNotifShouldHideCell(YES, @"ACUISActivityHostViewController", YES, @"com.apple.clock.LiveActivity", @"com.apple.MobileSMS"),
              "T4b: Live Activity never hidden even when another app is filtered");
        CHECK(MLNotifShouldHideCell(YES, @"NCNotificationListCountIndicatorView", NO, @"", nil),
              "T4c: stock iPadOS 16-18 Count pill hidden while grouping strip owns grouping");
        CHECK(MLNotifShouldHideCell(YES, @"NCNotificationListCell", YES, @"com.apple.MobileSMS", nil),
              "T4d: regular notification cell hidden when collapsed");
        CHECK(!MLNotifShouldHideCell(YES, @"NCNotificationListCell", YES, @"com.apple.MobileSMS", @"com.apple.MobileSMS"),
              "T4e: matching app notification cell visible when expanded");
        CHECK(MLNotifShouldHideCell(YES, @"NCNotificationListCell", YES, @"com.apple.mobilemail", @"com.apple.MobileSMS"),
              "T4f: other app notification cell hidden when Messages is expanded");
        CHECK(!MLNotifShouldHideCell(NO, @"NCNotificationListCell", YES, @"com.apple.MobileSMS", nil),
              "T4g: nothing hidden when feature is OFF");

        // T5: Badge formatting & collapse on sleep
        CHECK(MLNotifBadgeText(0) == nil, "T5a: 0 count has nil badge");
        CHECK([MLNotifBadgeText(1) isEqualToString:@"1"] && [MLNotifBadgeText(99) isEqualToString:@"99"], "T5b: 1..99 exact");
        CHECK([MLNotifBadgeText(100) isEqualToString:@"99+"] && [MLNotifBadgeText(9999) isEqualToString:@"99+"], "T5c: >=100 renders 99+");

        [m toggleSectionSelection:@"com.apple.MobileSMS"];
        [m onCoverSheetSleep];
        CHECK(m.selectedSection == nil && [m totalNotificationCount] == 2, "T5d: display sleep collapses open group while keeping unread counts");

        // T6 (BLOCKER-6): renderSignature stability + MLNotifPackCellTranslations gap elimination & strip/bar non-overlap
        NSString *sig1 = [m renderSignature];
        NSString *sig2 = [m renderSignature];
        CHECK([sig1 isEqualToString:sig2], "T6a: renderSignature is deterministic across unchanged scroll frames");
        [m toggleSectionSelection:@"com.apple.MobileSMS"];
        NSString *sig3 = [m renderSignature];
        CHECK(![sig3 isEqualToString:sig1], "T6b: renderSignature changes when selectedSection changes");

        // Suppose hidden Slack/Mail cells sat at y=160..420, and 2 matching Messages cells sit at y=430 (h=88) and y=700 (h=92),
        // while gNotifStrip + gNotifBar end at y=250 in CoverSheet (minTopInCV = 260, firstAnyCellMinY = 160, unscrolledFirstInCV = 160):
        double origins[2] = { 430.0, 700.0 };
        double heights[2] = { 88.0,  92.0  };
        double dys[2] = { 0.0, 0.0 };
        MLNotifPackCellTranslations(origins, heights, 2, 160.0, 160.0, 260.0, 10.0, dys);
        double packedY0 = origins[0] + dys[0];
        double packedY1 = origins[1] + dys[1];
        CHECK(packedY0 == 260.0 && packedY1 == 358.0,
              "T6c: MLNotifPackCellTranslations packs matching cells at minTopInCV (260) and 260+88+10 (358), removing hidden-cell gaps and bar overlap");

        // T7: 4.0 s section/request tombstone prevents synchronous layout re-ingest of in-flight cleared requests while allowing genuinely newer arrivals
        MLNotifModel *mc = [MLNotifModel new];
        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:105.0];
        [mc upsertRequestID:@"pref2" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:102.0 now:105.0];
        [mc upsertRequestID:@"tips1" sectionID:@"com.apple.tips" appName:@"Tips" timestamp:103.0 now:105.0];
        [mc toggleSectionSelection:@"com.apple.Preferences"];
        [mc removeAllInSection:@"com.apple.Preferences" now:110.0];
        CHECK([mc totalNotificationCount] == 1 && mc.selectedSection == nil, "T7a: clearing Preferences drops count 3 -> 1 and auto-collapses");

        // Synchronous layout re-walk 10 ms and 1.8 s later still sees pref1 & pref2 in BBServer/structured list -> must stay suppressed!
        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:110.01];
        [mc upsertRequestID:@"pref2" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:102.0 now:111.80];
        CHECK([mc totalNotificationCount] == 1 && [mc orderedGroups].count == 1,
              "T7b: tombstone suppresses re-ingest of cleared requests during 4.0 s async BBServer withdrawal window");

        // Genuinely new notification arriving at t=111.5 (timestamp > clearedAt) IS shown immediately!
        [mc upsertRequestID:@"pref3-new" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:111.5 now:111.5];
        CHECK([mc totalNotificationCount] == 2 && [mc orderedGroups].count == 2,
              "T7c: genuinely newer notification arriving after Clear is ingested immediately");

        // After tombstone expires (> 4.0 s), old IDs are pruned cleanly
        [mc upsertRequestID:@"pref1" sectionID:@"com.apple.Preferences" appName:@"Settings" timestamp:100.0 now:115.0];
        CHECK([mc totalNotificationCount] == 3, "T7d: tombstone expires cleanly after 4.0 s");

        if (gFails == 0) {
            printf("PASS: test-locknotif (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-locknotif (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
