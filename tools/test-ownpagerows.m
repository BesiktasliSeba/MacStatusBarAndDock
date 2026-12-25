// test-ownpagerows.m -- Mac test of common/OwnPageRows.h (1.7.9, KT: the Settings search lists only what our pages show): the index of our real
// pages (the Status Bar, Windows & Multitasking and Desktop pages' plists, the Dock page's) and, for each state the pages leave rows out in, which
// rows the search still lists -- as the pages' own code leaves them out (MSBRootListController.m -specifiers and its page notes,
// LineSwitch.h -msbd_hideRowsWhenLineOff, DMRootListController.m). test-ownpagerows <status bar Resources> <dock Resources>.
#import <Foundation/Foundation.h>
#import "../common/TweakIndex.h"
#import "../common/OwnPageRows.h"

static int gFail = 0, gN = 0;
static void Expect(BOOL ok, NSString *what) { gN++; if (!ok) { gFail++; printf("  FAIL %s\n", what.UTF8String); } }
static NSArray<MTIEntry *> *gAll;
static MTIEntry *Row(NSString *pane, NSString *title) {
    for (MTIEntry *e in gAll) if ([e.paneTitle isEqualToString:pane] && [e.title isEqualToString:title]) return e;
    return nil;
}
// Whether the row is listed in state s (and that it is in the index at all: a missing row is a failure of its own).
static BOOL Listed(MSBDOwnPages s, NSString *pane, NSString *title) {
    MTIEntry *e = Row(pane, title);
    if (!e) { gN++; gFail++; printf("  FAIL no row \"%s\" on %s in the index\n", title.UTF8String, pane.UTF8String); return NO; }
    return [MSBDOwnRowsShown(gAll, s) containsObject:e];
}
static void Shows(MSBDOwnPages s, NSString *state, NSString *pane, NSArray<NSString *> *listed, NSArray<NSString *> *left) {
    for (NSString *t in listed) Expect(Listed(s, pane, t), [NSString stringWithFormat:@"%@: %@ > %@ listed", state, pane, t]);
    for (NSString *t in left) Expect(!Listed(s, pane, t), [NSString stringWithFormat:@"%@: %@ > %@ left out", state, pane, t]);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "usage: test-ownpagerows <status bar Resources> <dock Resources>\n"); return 2; }
        NSString *sb = @(argv[1]), *dock = @(argv[2]);
        MTIConfig *c = [MTIConfig new];
        c.plDirs = @[]; c.bundleDirs = @[]; c.supportDir = @"/nonexistent"; c.languages = @[@"en-US"]; c.cfVersion = 1953.1; c.maxPerPane = 400; c.maxTotal = 6000;
        c.own = @[@{@"id": @"MAC_STATUS_BAR", @"title": @"Status Bar", @"bundle": sb},
                  @{@"id": @"MAC_DESKTOP", @"title": @"Desktop", @"bundle": sb, @"plist": @"Desktop"},
                  @{@"id": @"MAC_WINDOWS", @"title": @"Windows & Multitasking", @"bundle": sb, @"plist": @"Windows"},
                  @{@"id": @"MAC_LOCK_SCREEN", @"title": @"Lock Screen", @"bundle": sb, @"plist": @"MacLockScreen"},
                  @{@"id": @"MAC_OPTIMIZE_PERFORMANCE", @"title": @"Optimize Performance", @"bundle": sb, @"plist": @"OptimizePerformance"},
                  @{@"id": @"DOCK_MAGNIFICATION", @"title": @"Dock", @"bundle": dock}];
        c.extras = @[@{@"id": @"SSH_TOGGLE", @"title": @"SSH"}];
        c.ownRows = @[@{@"pane": @"BATTERY_USAGE", @"paneTitle": @"Battery", @"page": @"BATTERY_HEALTH", @"pageTitle": @"Battery Health", @"row": @"MSBD_SLEEP_GUARD",
                        @"title": @"Sleep Guard", @"group": @"Battery Use", @"link": @"BATTERY_HEALTH/MSBD_BATTERY_USE_GROUP"}];
        gAll = MTIBuild(c);
        NSString *B = @"Status Bar", *W = @"Windows & Multitasking", *D = @"Desktop", *L = @"Lock Screen", *K = @"Dock", *O = @"Optimize Performance";

        // what the index records of each row: its group, the group's stockHides, its key, whether it is below the page's line switch
        MTIEntry *e = Row(B, @"Show Seconds");
        Expect(e.stockHides && !e.groupID && [e.key isEqualToString:@"showSeconds"] && e.belowLine, @"index: Show Seconds -- a stockHides group, its key, below MacStatusBar's switch");
        e = Row(B, @"MacStatusBar");
        Expect(e && !e.belowLine && [e.path.lastObject isEqualToString:@"MSBD_LINE"], @"index: the line switch itself is not below it");
        e = Row(O, @"Report a Problem…");   // (305: the Status Bar page's Finder, Diagnostics, Report a Problem, Activity Monitor, Esc Ends Typing in Windows and
                                            //  Mix Audio Between Apps moved to the Desktop, Optimize Performance and Windows & Multitasking pages)
        Expect([e.groupID isEqualToString:@"REPORT_GROUP"] && !e.stockHides && Row(B, @"Report a Problem…") == nil, @"index: Report a Problem on Optimize Performance in REPORT_GROUP (not stockHides), no longer on Status Bar");
        e = Row(O, @"Crash Reporter");
        Expect([e.groupID isEqualToString:@"CRASH_REPORTER_GROUP"] && e.stockHides && [e.key isEqualToString:@"crashReporterEnabled"] && Row(B, @"Crash Reporter") == nil, @"index: Crash Reporter on Optimize Performance (CRASH_REPORTER_GROUP, stockHides, its key)");
        e = Row(O, @"Show in App Library");
        Expect([e.groupID isEqualToString:@"ACTMON_GROUP"] && e.stockHides && [e.key isEqualToString:@"activityMonitorInLibrary"] && Row(B, @"Show in App Library") == nil, @"index: Show in App Library on Optimize Performance (ACTMON_GROUP, stockHides, its key)");
        e = Row(D, @"Keep Folders on Top");
        Expect([e.groupID isEqualToString:@"FINDER_GROUP"] && !e.stockHides && [e.key isEqualToString:@"finderFoldersOnTop"] && Row(B, @"Finder") == nil && Row(B, @"Keep Folders on Top") == nil, @"index: Finder's group on Desktop, no longer on Status Bar");
        e = Row(W, @"Mix Audio Between Apps"); MTIEntry *esc = Row(W, @"Esc Ends Typing in Windows");
        Expect(e.stockHides && [e.key isEqualToString:@"mixAudio"] && esc.stockHides && [esc.groupID isEqualToString:@"WINDOW_BEHAVIOR_GROUP"] && Row(B, @"Mix Audio Between Apps") == nil && Row(B, @"Esc Ends Typing in Windows") == nil,
               @"index: Esc Ends Typing in Windows and Mix Audio Between Apps on Windows & Multitasking (stockHides groups), no longer on Status Bar");
        Expect(Row(B, @"Tweak Settings Pages") != nil && Row(B, @"Tweak Settings") == nil, @"index: Spotlight's row is Tweak Settings Pages");
        e = Row(W, @"Windows Behind Full-Screen Apps");
        Expect([e.groupID isEqualToString:@"WINDOWS_GROUP"] && e.stockHides && !e.belowLine, @"index: Windows & Multitasking has no line switch; WINDOWS_GROUP recorded");
        e = Row(W, @"Window Size");   // (1.8.0 item 4: a picker in the Windows group, by its key and id; the search finds it as "Window Size" and by its group)
        Expect([e.groupID isEqualToString:@"WINDOWS_GROUP"] && [e.key isEqualToString:kMSBDWindowSizeRowKey] && !e.opensPage && [e.path.lastObject isEqualToString:@"WINDOW_SIZE"]
               && [e.uid isEqualToString:@"msbd-tweaksetting:root=MAC_WINDOWS#WINDOW_SIZE"] && [e.tokens containsString:@" window "] && [e.tokens containsString:@" size "] && [e.keywords containsObject:@"Windows"],
               [NSString stringWithFormat:@"index: Window Size in the Windows group, a picker by its key (WINDOW_SIZE: %@, tokens %@)", e.uid, e.tokens]);
        e = Row(W, @"Double-Tap a Title Bar to");   // (1.8.3 item 8: a picker in the Windows group, by its key and id)
        Expect([e.groupID isEqualToString:@"WINDOWS_GROUP"] && [e.key isEqualToString:@"titleBarDoubleTap"] && !e.opensPage && [e.path.lastObject isEqualToString:@"TITLE_BAR_DOUBLE_TAP"],
               [NSString stringWithFormat:@"index: Double-Tap a Title Bar to in the Windows group, a picker by its key (TITLE_BAR_DOUBLE_TAP: %@)", e.uid]);
        e = Row(W, @"Resize Handles");   // (1.8.9.5: one link row in WINDOWS_GROUP opening ResizeHandles.plist)
        Expect(e && e.opensPage && e.depth == 2 && [e.groupID isEqualToString:@"WINDOWS_GROUP"] && !e.key && [e.path.lastObject isEqualToString:kMSBDResizeHandlesPageRowID]
               && [e.uid isEqualToString:@"msbd-tweaksetting:root=MAC_WINDOWS&path=RESIZE_HANDLES_PAGE"],
               [NSString stringWithFormat:@"index: Resize Handles in the Windows group opens its sub-page (%@)", e.uid]);
        e = Row(W, @"Show Resize Handles");   // (1.8.9.5: on ResizeHandles.plist, depth 3 under RESIZE_HANDLES_PAGE)
        Expect(e && !e.opensPage && e.depth == 3 && [e.groupID isEqualToString:@"RESIZE_HANDLES_GROUP"] && e.stockHides
               && [e.key isEqualToString:kMSBDShowResizeHandlesKey] && [e.path isEqualToArray:@[@"RESIZE_HANDLES_PAGE", @"SHOW_RESIZE_HANDLES"]]
               && [e.crumb isEqualToString:@"Windows & Multitasking → Resize Handles"]
               && [e.uid isEqualToString:@"msbd-tweaksetting:root=MAC_WINDOWS&path=RESIZE_HANDLES_PAGE#SHOW_RESIZE_HANDLES"],
               [NSString stringWithFormat:@"index: Show Resize Handles on ResizeHandles.plist (%@, crumb %@)", e.uid, e.crumb]);
        e = Row(K, @"Magnify Icons"); MTIEntry *dl = Row(K, @"Mac-Style Dock");
        Expect(e.belowLine && dl && !dl.belowLine && !e.stockHides, @"index: the Dock page's rows below its Mac-Style Dock switch, the switch itself not");
        Expect(Row(D, @"Icon Size") && [Row(D, @"Icon Size").key isEqualToString:@"desktopIconSize"], @"index: the desktop's Icon Size slider, by its key");

        MSBDOwnPages base = {0};
        base.barLine = base.dockLine = base.finder = base.engineWorks = YES;   // (Aerial, everything on, no BigSurCenter, 15 / 16)
        base.ccStyle = kMSBDCCStyleStock;   // (Control Center Style: iPadOS's -- Hide Grabber, no size slider)
        base.laTimersListed = YES;          // (Live Activities' timers proven on this iPadOS: the Activities page has its Timers row)
        base.laAppsListed = YES;            // (... and other apps' activities: its Apps row)
        base.recentStripOS = YES;           // (15: the recent windows strip's iPadOS, whatever the Mac running this test is)
        base.keyboardPillOS = YES;          // (15: Keyboard Button in Status Bar's iPadOS, whatever the Mac running this test is)
        Shows(base, @"as installed", B, @[@"MacStatusBar", @"Show Seconds", @"Wi-Fi Menu", @"Battery Menu", @"Control Center Style", @"Hide Grabber", @"Banner Style"], @[@"Control Center"]);
        Shows(base, @"as installed", O, @[@"Crash Reporter", @"Recent Crash Reports", @"Include Background Daemon Crashes", @"Report a Problem…", @"Show in App Library"], @[]);
        Shows(base, @"as installed", W, @[@"Window Size", @"Double-Tap a Title Bar to", @"New Windows Open at Fill", @"Drag a Corner into a Window", @"Windows Behind Full-Screen Apps", @"Resize Handles", @"Tint Resize Handles", @"Show Resize Handles", @"Home Minimizes Windows", @"Mac Switcher", @"Keep Tailspin Off", @"Prewarm Apps"],
              @[@"Handle Style", @"Resize Apps to Fit Windows"]);
        Shows(base, @"as installed", D, @[@"Finder", @"Keep Folders on Top", @"Show Desktop Icons", @"Hide Desktop Icon Names", @"iPad", @"External Disks", @"Icon Size", @"App Icon Corner Radius", @"Match Home Screen Icons"],
              @[@"Fix View to First Page"]);   // (305: the View menu has it)
        Shows(base, @"as installed", W, @[@"Esc Ends Typing in Windows", @"Mix Audio Between Apps"], @[]);
        Shows(base, @"as installed", L, @[@"Mac Lock Screen", @"Clock Style", @"Background", @"Mac-Style Cards", @"Wi-Fi and Battery", @"Picture and Name", @"Show Message When Locked", @"Hide Status Bar on Lock Screen", @"Skip Lock Screen After Respring"], @[]);
        Expect(Row(B, @"Hide Status Bar on Lock Screen") == nil && Row(B, @"Skip Lock Screen After Respring") == nil, @"index: Lock Screen rows moved off Status Bar to Mac Lock Screen");
        Shows(base, @"as installed", K, @[@"Mac-Style Dock", @"Magnify Icons", @"Show Finder in Dock", @"Show Trash in Dock"], @[]);
        Expect(Listed(base, @"Battery", @"Sleep Guard") && Listed(base, @"SSH", @"SSH"), @"as installed: Sleep Guard and our main-list rows listed");
        // Group Notifications by App listed where this iPadOS offers it (15-18 since 1.8.9.7), left out where it does not (no host: 18 in 1.8.9.6)
        Shows(base, @"as installed", L, @[@"Group Notifications by App"], @[]);
        { MSBDOwnPages t = base; t.lockGroupNotifsOff = YES;
          Shows(t, @"no Group Notifications by App (an iPadOS with no host)", L, @[@"Mac Lock Screen", @"Mac-Style Cards", @"Clock Style"], @[@"Group Notifications by App"]);
          Expect(MSBDOwnRowsShown(gAll, t).count == MSBDOwnRowsShown(gAll, base).count - 1, @"no Group Notifications by App (an iPadOS with no host): only that one row more goes"); }
        Expect(MSBDOwnRowsShown(gAll, base).count == gAll.count - 5, [NSString stringWithFormat:@"as installed: only the five rows the pages leave out go (Stage Manager's left-edge swipe among them, and Fix View to First Page, 305; %lu of %lu listed)",
                                                                    (unsigned long)MSBDOwnRowsShown(gAll, base).count, (unsigned long)gAll.count]);
        {   // Keyboard Button in Status Bar -- offered and on by default across iPadOS 15-18 (15: hosted keyboard window move; 16-18: app-side assistant bar move); left out on unsupported OSes
            MTIEntry *kb = Row(B, @"Keyboard Button in Status Bar");
            Expect(kb && [kb.key isEqualToString:@"tidyKeyboardPill"] && [kb.groupID isEqualToString:@"KEYBOARD_PILL_GROUP"],
                   [NSString stringWithFormat:@"index: Keyboard Button in Status Bar in KEYBOARD_PILL_GROUP, by its key (key %@, group %@)", kb.key, kb.groupID]);
            Expect(!MSBDKeyboardPillOS(14) && MSBDKeyboardPillOS(15) && MSBDKeyboardPillOS(16) && MSBDKeyboardPillOS(17) && MSBDKeyboardPillOS(18) && !MSBDKeyboardPillOS(19),
                   @"KeyboardPillRule: offered on iPadOS 15-18 (14 and 19 out)");
            Expect(MSBDKeyboardPillWindowMoveOS(15) && !MSBDKeyboardPillWindowMoveOS(16) && !MSBDKeyboardPillWindowMoveOS(17) && !MSBDKeyboardPillWindowMoveOS(18),
                   @"KeyboardPillRule: SpringBoard hosted-window move is iPadOS 15 only");
            Expect(!MSBDKeyboardPillAppBridgeOS(15) && MSBDKeyboardPillAppBridgeOS(16) && MSBDKeyboardPillAppBridgeOS(17) && MSBDKeyboardPillAppBridgeOS(18) && !MSBDKeyboardPillAppBridgeOS(19),
                   @"KeyboardPillRule: MacAppBridge + status-bar button path runs on iPadOS 16-18");
            Expect(MSBDKeyboardPillOn(true, 15) && MSBDKeyboardPillOn(true, 16) && MSBDKeyboardPillOn(true, 17) && MSBDKeyboardPillOn(true, 18)
                   && !MSBDKeyboardPillOn(false, 15) && !MSBDKeyboardPillOn(false, 16) && !MSBDKeyboardPillOn(false, 17) && !MSBDKeyboardPillOn(false, 18)
                   && !MSBDKeyboardPillOn(true, 14) && !MSBDKeyboardPillOn(true, 19),
                   @"KeyboardPillRule: stored value applies across iPadOS 15-18 (unset/true = ON, stored false = OFF)");
            Expect(Listed(base, B, @"Keyboard Button in Status Bar"), @"iPadOS 15-18 (keyboardPillOS = YES): Keyboard Button in Status Bar listed");
            MSBDOwnPages t = base; t.keyboardPillOS = NO;
            Expect(!Listed(t, B, @"Keyboard Button in Status Bar"), @"unsupported OS (keyboardPillOS = NO): Keyboard Button in Status Bar left out");
            Expect(MSBDOwnRowsShown(gAll, t).count == MSBDOwnRowsShown(gAll, base).count - 1, @"unsupported OS: only the Keyboard Button row goes (the search leaves it out)");
        }

        MSBDOwnPages s = base; s.ccStyle = kMSBDCCStyleBigSurCenter;   // (1.8.0: the rows go with the Control Center Style)
        Shows(s, @"BigSurCenter", B, @[@"Control Center Style", @"Control Center"], @[@"Hide Grabber"]);
        s.stockBar = YES;
        Shows(s, @"BigSurCenter + stock status bar", B, @[@"Control Center Style"], @[@"Control Center", @"Hide Grabber"]);
        s = base; s.ccStyle = kMSBDCCStyleMac;   // (1.8.0, KT 3 Nov: the size slider sizes ours too)
        Shows(s, @"Mac Control Center", B, @[@"Control Center Style", @"Control Center"], @[@"Hide Grabber"]);
        Expect(MSBDCCSizeRowGreyed(kMSBDCCStyleMac, 18) && !MSBDCCSizeRowGreyed(kMSBDCCStyleMac, 17) && !MSBDCCSizeRowGreyed(kMSBDCCStyleBigSurCenter, 18) && !MSBDCCSizeRowGreyed(kMSBDCCStyleStock, 18),
               @"Control Center Size greyed only with ours on iPadOS 18 (not sized there yet), never with BigSurCenter");
        Expect(MSBDCCSizeRowShown(kMSBDCCStyleMac, NO) && !MSBDCCSizeRowShown(kMSBDCCStyleMac, YES) && MSBDCCSizeRowShown(kMSBDCCStyleBigSurCenter, NO) && !MSBDCCSizeRowShown(kMSBDCCStyleStock, NO) && !MSBDCCSizeRowShown(kMSBDCCStyleNone, NO),
               @"  ... shown with BigSurCenter or ours on our status bar, never with iPadOS's");
        s = base; s.ccStyle = kMSBDCCStyleNone;   // (not known: both as before the style -- Hide Grabber shown, no size slider)
        Shows(s, @"Control Center Style not known", B, @[@"Hide Grabber"], @[@"Control Center"]);
        e = Row(B, @"Control Center Style");
        Expect([e.groupID isEqualToString:@"CC_GROUP"] && [e.key isEqualToString:@"controlCenterStyle"] && !e.opensPage && [e.path.lastObject isEqualToString:@"CC_STYLE"],
               @"index: Control Center Style in the Control Center group, a picker by its key (CC_STYLE)");
        Expect([Row(B, @"Hide Grabber").path.lastObject isEqualToString:@"CC_GRABBER"], @"index: Hide Grabber by its id (CC_GRABBER)");

        s = base; s.stockBar = YES;   // (the stockHides groups go; Report a Problem stays, on Optimize Performance)
        Shows(s, @"stock status bar", B, @[@"MacStatusBar", @"Status Bar Style", @"Banner Style", @"Hide Grabber"],
              @[@"Show Seconds", @"Show Spotlight Search", @"Tweak Settings Pages", @"Menu Bar Size", @"Apps", @"Wi-Fi Menu", @"Battery Menu"]);
        Shows(s, @"stock status bar", O, @[@"Report a Problem…", @"Show Memory Monitor in Menu Bar"], @[@"Crash Reporter", @"Recent Crash Reports", @"Include Background Daemon Crashes", @"Show in App Library"]);
        Shows(s, @"stock status bar", D, @[@"Finder", @"Keep Folders on Top"], @[@"Fix View to First Page"]);   // (347: no Fix View in SpringBoard there -- MSBDCoreInit.x returns before its start --: no switch that does nothing)
        Shows(s, @"stock status bar", W, @[], @[@"Esc Ends Typing in Windows", @"Mix Audio Between Apps"]);
        Shows(s, @"stock status bar", W, @[@"Keep Tailspin Off"], @[@"Enable Windowing", @"Window Engine", @"Window Size", @"Double-Tap a Title Bar to", @"Home Minimizes Windows", @"Mac Switcher", @"Prewarm Apps", @"Resize Handles", @"Handle Style", @"Tint Resize Handles", @"Show Resize Handles"]);
        // (1.8.4: the Activities page opens from a group the stock status bar hides: its rows go with it -- the index gives a page's rows the
        //  stockHides of the group its link is in)
        Shows(s, @"stock status bar", B, @[], @[@"Live Activities in Menu Bar", @"Activities", @"Now Playing", @"Timers", @"Calls"]);
        Expect(Row(B, @"Calls").stockHides && [Row(B, @"Calls").groupID isEqualToString:@"LIVE_ACTIVITIES_KINDS"],
               @"index: the Activities page's rows carry the stockHides of the group their page opens from (their own group's id kept)");
        Shows(s, @"stock status bar", D, @[@"Show Desktop Icons", @"Icon Size"], @[]);
        Shows(s, @"stock status bar", L, @[@"Mac Lock Screen", @"Clock Style", @"Hide Status Bar on Lock Screen", @"Skip Lock Screen After Respring"], @[]);
        Shows(s, @"stock status bar", K, @[@"Magnify Icons"], @[]);

        s = base; s.barLine = NO;   // (MacStatusBar off: its switch; Windows & Multitasking's note and Keep Tailspin Off; the Desktop and Mac Lock Screen pages' notes)
        Shows(s, @"MacStatusBar off", B, @[@"MacStatusBar"], @[@"Status Bar Style", @"Show Seconds"]);
        Shows(s, @"MacStatusBar off", O, @[@"Report a Problem…", @"Show Memory Monitor in Menu Bar"], @[@"Crash Reporter", @"Recent Crash Reports", @"Include Background Daemon Crashes", @"Show in App Library"]);
        Shows(s, @"MacStatusBar off", W, @[@"Keep Tailspin Off"], @[@"Enable Windowing", @"Window Size", @"Double-Tap a Title Bar to", @"Resize Handles", @"Handle Style", @"Tint Resize Handles", @"Show Resize Handles", @"Home Minimizes Windows", @"Mac Switcher", @"Prewarm Apps"]);
        Shows(s, @"MacStatusBar off", D, @[], @[@"Finder", @"Keep Folders on Top", @"Fix View to First Page", @"Show Desktop Icons", @"Hide Desktop Icon Names", @"iPad", @"External Disks", @"Icon Size", @"App Icon Corner Radius"]);
        Shows(s, @"MacStatusBar off", L, @[], @[@"Clock Style", @"Background", @"Mac-Style Cards", @"Wi-Fi and Battery", @"Hide Status Bar on Lock Screen", @"Skip Lock Screen After Respring"]);
        Shows(s, @"MacStatusBar off", K, @[@"Mac-Style Dock", @"Magnify Icons"], @[]);
        Expect(Listed(s, W, W) && Listed(s, D, D) && Listed(s, L, L), @"MacStatusBar off: the pages themselves still listed (each opens, with its note)");

        s = base; s.dockLine = NO;
        Shows(s, @"Mac-Style Dock off", K, @[@"Mac-Style Dock"], @[@"Magnify Icons", @"Number of Recent Apps", @"Show Finder in Dock", @"Show Downloads in Dock", @"Show Trash in Dock"]);
        Shows(s, @"Mac-Style Dock off", B, @[@"Show Seconds"], @[]);

        s = base; s.finder = NO;
        Shows(s, @"Finder off", K, @[@"Magnify Icons", @"Show Trash in Dock"], @[@"Show Finder in Dock"]);
        Shows(s, @"Finder off", D, @[@"Finder", @"Keep Folders on Top", @"Show Desktop Icons", @"Fix View to First Page"], @[]);   // (greyed on the page, not left out; no desktop View menu: Fix View on the page)
        Expect(!MSBDFixViewRowShown(YES, YES) && MSBDFixViewRowShown(NO, NO) && !MSBDFixViewRowShown(YES, NO) && !MSBDFixViewRowShown(NO, YES),
               @"Fix View to First Page on the Desktop page only where it works and no View menu has it: Finder off with our status bar (347: not with the stock status bar, which runs no Fix View)");
        s.stockBar = YES;   // (Finder off and the stock status bar)
        Shows(s, @"stock status bar, Finder off", D, @[@"Finder", @"Keep Folders on Top"], @[@"Fix View to First Page"]);
        Expect(MSBDOptPerfBarRowsShown(YES, NO) && !MSBDOptPerfBarRowsShown(NO, NO) && !MSBDOptPerfBarRowsShown(YES, YES) && !MSBDOptPerfBarRowsShown(NO, YES)
               && MSBDOptPerfBarGroup(@"CRASH_REPORTER_GROUP") && MSBDOptPerfBarGroup(@"ACTMON_GROUP") && !MSBDOptPerfBarGroup(@"REPORT_GROUP") && !MSBDOptPerfBarGroup(nil),
               @"Optimize Performance: Diagnostics and Activity Monitor only with MacStatusBar on and our status bar; Report a Problem always");

        s = base;   // (Install Anyway: in builds that offer it, InstallAnywayOffer.h; the page's footer drops its part with the row)
        Shows(s, @"Install Anyway offered", D, @[@"Finder", @"Keep Folders on Top", @"Install Anyway"], @[]);
        s.installAnywayOff = YES;
        Shows(s, @"Install Anyway not offered", D, @[@"Finder", @"Keep Folders on Top", @"Show Desktop Icons"], @[@"Install Anyway"]);
        Expect(MSBDOwnRowsShown(gAll, s).count == MSBDOwnRowsShown(gAll, base).count - 1, @"Install Anyway not offered: only its row goes");
        NSString *foot = nil, *more = nil;
        for (NSDictionary *i in [NSDictionary dictionaryWithContentsOfFile:[sb stringByAppendingPathComponent:@"Desktop.plist"]][@"items"]) if ([i[@"id"] isEqual:@"FINDER_GROUP"]) { foot = i[@"footerText"]; more = i[kMSBDInstallAnywayTextKey]; }
        Expect([foot isEqualToString:@"Keep Folders on Top: in Finder windows sorted by name, folders come before files, as on a Mac."], @"Install Anyway not offered: the Finder group's footer has no word of it");
        Expect([MSBDFinderFooterWithInstallAnyway(foot, more) isEqualToString:@"Keep Folders on Top: in Finder windows sorted by name, folders come before files, as on a Mac.\n\n"
                "Install Anyway: Finder can also install an app made for a newer iPadOS or for another iPad model, after asking you. It may not open."]
               && [MSBDFinderFooterWithInstallAnyway(@"Other.", nil) isEqualToString:@"Other."] && !MSBDFinderFooterWithInstallAnyway(nil, more), @"Install Anyway offered: the footer 1.9.4 had, word for word");

        s = base; s.desktopFailed = YES;   // (17+: the desktop's check failed)
        Shows(s, @"desktop check failed", D, @[], @[@"Show Desktop Icons", @"Hide Desktop Icon Names", @"iPad", @"External Disks", @"Icon Size", @"App Icon Corner Radius", @"Match Home Screen Icons"]);
        Shows(s, @"desktop check failed", W, @[@"Mac Switcher"], @[]);
        s.focus18Failed = YES;             // (18 without SpringBoard's typed keyboard focus lock: no Mac Switcher, no Wi-Fi Menu either)
        Shows(s, @"18 without the focus lock", W, @[@"Home Minimizes Windows"], @[@"Mac Switcher", @"Go to the App's Desktop"]);
        Shows(s, @"18 without the focus lock", B, @[@"Battery Menu"], @[@"Wi-Fi Menu"]);

        s = base; s.stageManagerEngine = YES;   // (Stage Manager as the engine: the Windows group keeps the rows of Stage Manager's own windows -- the resize
                                                //  handles', Window Size and Double-Tap a Title Bar to: GitHub #11, it was left out of the page and the search)
        Shows(s, @"Stage Manager engine", W, @[@"Window Size", @"Double-Tap a Title Bar to", @"Resize Handles", @"Handle Style", @"Tint Resize Handles", @"Show Resize Handles", @"Home Minimizes Windows", @"New Windows Open at Fill"],
              @[@"Windows Behind Full-Screen Apps", @"Resize Apps to Fit Windows", @"Drag a Corner into a Window"]);
        Expect(MSBDStageManagerKeepsRow(@"titleBarDoubleTap") && MSBDStageManagerKeepsRow(@"windowSize") && MSBDStageManagerKeepsRow(@"resizeHandleStyle")
               && MSBDStageManagerKeepsRow(@"tintResizeHandles") && MSBDStageManagerKeepsRow(kMSBDShowResizeHandlesKey) && !MSBDStageManagerKeepsRow(@"windowsBehindApps") && !MSBDStageManagerKeepsRow(nil),
               @"Stage Manager keeps the Windows group's rows its own windows use (Window Size, Double-Tap a Title Bar to, the handles'), not Windows Behind Full-Screen Apps (the other engines' window layer's)");
        {   // (every row of the real Windows group decided on purpose for Stage Manager: a row added there later fails here until it is)
            NSArray<MTIEntry *> *shown = MSBDOwnRowsShown(gAll, s);
            NSMutableArray<NSString *> *kept = [NSMutableArray array], *left = [NSMutableArray array];
            for (MTIEntry *r in gAll) if (r.ours && r.depth == 2 && [r.paneTitle isEqualToString:W] && [r.groupID isEqualToString:@"WINDOWS_GROUP"]) [[shown containsObject:r] ? kept : left addObject:r.title];
            Expect([kept isEqualToArray:@[@"Window Size", @"App Window Sizes", @"Double-Tap a Title Bar to", @"Resize Handles"]] && [left isEqualToArray:@[@"Windows Behind Full-Screen Apps"]],
                   [NSString stringWithFormat:@"Stage Manager engine: each row of the Windows group kept or left out on purpose (kept %@; left out %@)", [kept componentsJoinedByString:@", "], [left componentsJoinedByString:@", "]]);
        }
        s = base; s.engineWorks = NO;           // (no tested engine installed, or it runs on its own: the Windows group goes but for Double-Tap a Title Bar to,
                                                //  which our own windows -- Finder, TextEdit -- use without an engine too; 1.8.3.1)
        Shows(s, @"no working engine", W, @[@"Window Engine", @"Double-Tap a Title Bar to", @"Home Minimizes Windows"], @[@"Window Size", @"Windows Behind Full-Screen Apps", @"Resize Handles", @"Handle Style", @"Tint Resize Handles", @"Show Resize Handles"]);
        Shows(s, @"no working engine", W, @[], @[@"New Windows Open at Fill", @"Drag a Corner into a Window"]);   // (every window it sizes is an engine's: nothing to fill -- audit 1.8.3 M4; 225-R6)
        {   // (every row of the real Windows group decided on purpose with no working engine)
            NSArray<MTIEntry *> *shown = MSBDOwnRowsShown(gAll, s);
            NSMutableArray<NSString *> *kept = [NSMutableArray array], *left = [NSMutableArray array];
            for (MTIEntry *r in gAll) if (r.ours && r.depth == 2 && [r.paneTitle isEqualToString:W] && [r.groupID isEqualToString:@"WINDOWS_GROUP"]) [[shown containsObject:r] ? kept : left addObject:r.title];
            Expect([kept isEqualToArray:@[@"Double-Tap a Title Bar to"]] && [left isEqualToArray:@[@"Window Size", @"App Window Sizes", @"Windows Behind Full-Screen Apps", @"Resize Handles"]],
                   [NSString stringWithFormat:@"no working engine: each row of the Windows group kept or left out on purpose (kept %@; left out %@)", [kept componentsJoinedByString:@", "], [left componentsJoinedByString:@", "]]);
        }
        s.stageManagerEngine = YES;             // (Stage Manager shown but not working: the same, our own windows' row stays)
        Shows(s, @"Stage Manager, not working", W, @[@"Double-Tap a Title Bar to"], @[@"Window Size", @"Windows Behind Full-Screen Apps", @"Resize Handles", @"Handle Style", @"Tint Resize Handles", @"Show Resize Handles", @"New Windows Open at Fill", @"Drag a Corner into a Window"]);
        {   // (1.8.8: App Window Sizes, right under Window Size, is left out exactly where Window Size is: every state, the page's rule and the search's)
            MTIEntry *ws = Row(W, @"Window Size"), *aws = Row(W, @"App Window Sizes");
            Expect(aws && aws.opensPage && [aws.groupID isEqualToString:@"WINDOWS_GROUP"] && !aws.key && [aws.path.lastObject isEqualToString:kMSBDAppWindowSizesRowID]
                   && [aws.uid isEqualToString:@"msbd-tweaksetting:root=MAC_WINDOWS&path=APP_WINDOW_SIZES"],
                   [NSString stringWithFormat:@"index: App Window Sizes in the Windows group, a page of its own (%@)", aws.uid]);
            int same = 0, states = 0;
            for (int m = 0; m < 256; m++) {
                MSBDOwnPages t = base;
                t.stockBar = m & 1; t.barLine = !(m & 2); t.engineWorks = !(m & 4); t.stageManagerEngine = (m & 8) != 0; t.milkyWayEngine = (m & 16) != 0;
                t.focus18Failed = (m & 32) != 0; t.desktopFailed = (m & 64) != 0; t.dockLine = !(m & 128);
                BOOL a = MSBDOwnRowHidden(t, aws.paneID, aws.groupID, aws.stockHides, aws.key, aws.path.lastObject, aws.belowLine);
                BOOL w = MSBDOwnRowHidden(t, ws.paneID, ws.groupID, ws.stockHides, ws.key, ws.path.lastObject, ws.belowLine);
                states++; same += a == w;
            }
            Expect(ws && aws && same == states, [NSString stringWithFormat:@"App Window Sizes left out exactly where Window Size is (%d of %d states)", same, states]);
            Expect([MSBDRowRuleKey(nil, kMSBDAppWindowSizesRowID) isEqualToString:kMSBDWindowSizeRowKey]
                   && [MSBDRowRuleKey(@"x", @"OTHER") isEqualToString:@"x"] && !MSBDRowRuleKey(nil, nil),
                   @"the rule's key: App Window Sizes by Window Size's, every other row by its own");
        }
        {   // (1.8.9.5: Resize Handles sub-page link and its three sub-page rows agree across all 256 states)
            MTIEntry *rhp = Row(W, @"Resize Handles"), *rhs = Row(W, @"Handle Style"), *srh = Row(W, @"Show Resize Handles"), *trh = Row(W, @"Tint Resize Handles");
            int same = 0, states = 0;
            for (int m = 0; m < 256; m++) {
                MSBDOwnPages t = base;
                t.stockBar = m & 1; t.barLine = !(m & 2); t.engineWorks = !(m & 4); t.stageManagerEngine = (m & 8) != 0; t.milkyWayEngine = (m & 16) != 0;
                t.focus18Failed = (m & 32) != 0; t.desktopFailed = (m & 64) != 0; t.dockLine = !(m & 128);
                BOOL hp = MSBDOwnRowHidden(t, rhp.paneID, rhp.groupID, rhp.stockHides, rhp.key, rhp.path.lastObject, rhp.belowLine);
                BOOL hs = MSBDOwnRowHidden(t, rhs.paneID, rhs.groupID, rhs.stockHides, rhs.key, rhs.path.lastObject, rhs.belowLine);
                BOOL sh = MSBDOwnRowHidden(t, srh.paneID, srh.groupID, srh.stockHides, srh.key, srh.path.lastObject, srh.belowLine);
                BOOL th = MSBDOwnRowHidden(t, trh.paneID, trh.groupID, trh.stockHides, trh.key, trh.path.lastObject, trh.belowLine);
                states++;
                same += (hp == sh && hp == th && hs == (hp || !t.stageManagerEngine));
            }
            Expect(rhp && rhs && srh && trh && same == states, [NSString stringWithFormat:@"Resize Handles page link and its 3 sub-page rows agree in %d of %d states", same, states]);
        }
        s = base; s.milkyWayEngine = YES;       // (MilkyWay4, 15 only)
        Shows(s, @"MilkyWay4", W, @[@"Window Size", @"Double-Tap a Title Bar to", @"Resize Handles", @"Show Resize Handles", @"Tint Resize Handles", @"Resize Apps to Fit Windows", @"Windows Behind Full-Screen Apps", @"Drag a Corner into a Window"], @[@"Handle Style"]);
        {   // (225e: per-engine visibility snapshot of WINDOW_BEHAVIOR_GROUP over Resources/Windows.plist + 256-state check for CORNER_DRAG_WINDOW)
            MTIEntry *cg = Row(W, @"Drag a Corner into a Window"), *kc = Row(W, @"Keep Covered Windows in Front");
            Expect(cg && [cg.key isEqualToString:@"cornerDragToWindow"] && [cg.path.lastObject isEqualToString:kMSBDCornerGrabRowID]
                   && [cg.groupID isEqualToString:kMSBDWindowBehaviorGroupID] && cg.stockHides,
                   @"index: Drag a Corner into a Window in WINDOW_BEHAVIOR_GROUP by its key and id");
            NSArray<NSString *> *(^wbSnapshot)(MSBDOwnPages) = ^NSArray<NSString *> *(MSBDOwnPages st) {
                NSArray<MTIEntry *> *shown = MSBDOwnRowsShown(gAll, st);
                NSMutableArray<NSString *> *out = [NSMutableArray array];
                for (MTIEntry *r in gAll)
                    if (r.ours && r.depth == 2 && [r.paneTitle isEqualToString:W] && [r.groupID isEqualToString:kMSBDWindowBehaviorGroupID] && [shown containsObject:r])
                        [out addObject:r.title];
                return out;
            };
            MSBDOwnPages aerial = base;
            MSBDOwnPages zetsu = base;   // (Zetsu shares Aerial's non-SM, non-MW4 Window Behavior rows)
            MSBDOwnPages mw4 = base; mw4.milkyWayEngine = YES;
            MSBDOwnPages sm = base; sm.stageManagerEngine = YES;
            MSBDOwnPages none = base; none.engineWorks = NO;
            // (305: Esc Ends Typing in Windows came to the end of this group from the Status Bar page's Keyboard group: MacAppBridge does it in
            //  every app whatever the engine, so it stays with each one, as it did there)
            NSArray<NSString *> *wantAerialZetsu = @[@"New Windows Open at Fill", @"Snap Windows to Edges", @"Drag Windows to Screen Edges to Tile", @"Drag Windows to Menu Bar to Fill Screen", @"Keep Covered Windows in Front",
                                                     @"Drag a Corner into a Window", @"Home Minimizes Windows", @"Adapt to Trackpad & Mouse", @"Esc Ends Typing in Windows"];
            NSArray<NSString *> *wantMW4 = @[@"New Windows Open at Fill", @"Snap Windows to Edges", @"Drag Windows to Screen Edges to Tile", @"Drag Windows to Menu Bar to Fill Screen", @"Keep Covered Windows in Front", @"Drag a Corner into a Window",
                                             @"Home Minimizes Windows", @"Adapt to Trackpad & Mouse", @"Resize Apps to Fit Windows", @"Esc Ends Typing in Windows"];
            NSArray<NSString *> *wantSM = @[@"New Windows Open at Fill", @"Snap Windows to Edges", @"Drag Windows to Screen Edges to Tile", @"Drag Windows to Menu Bar to Fill Screen", @"Home Minimizes Windows", @"Adapt to Trackpad & Mouse", @"Esc Ends Typing in Windows"];
            NSArray<NSString *> *wantNone = @[@"Home Minimizes Windows", @"Adapt to Trackpad & Mouse", @"Esc Ends Typing in Windows"];
            Expect([wbSnapshot(aerial) isEqualToArray:wantAerialZetsu], [NSString stringWithFormat:@"225e snapshot Aerial WINDOW_BEHAVIOR_GROUP: %@", [wbSnapshot(aerial) componentsJoinedByString:@", "]]);
            Expect([wbSnapshot(zetsu) isEqualToArray:wantAerialZetsu], [NSString stringWithFormat:@"225e snapshot Zetsu WINDOW_BEHAVIOR_GROUP: %@", [wbSnapshot(zetsu) componentsJoinedByString:@", "]]);
            Expect([wbSnapshot(mw4) isEqualToArray:wantMW4], [NSString stringWithFormat:@"225e snapshot MilkyWay4 WINDOW_BEHAVIOR_GROUP: %@", [wbSnapshot(mw4) componentsJoinedByString:@", "]]);
            Expect([wbSnapshot(sm) isEqualToArray:wantSM], [NSString stringWithFormat:@"225e snapshot Stage Manager WINDOW_BEHAVIOR_GROUP (corner drag hidden): %@", [wbSnapshot(sm) componentsJoinedByString:@", "]]);
            Expect([wbSnapshot(none) isEqualToArray:wantNone], [NSString stringWithFormat:@"225e snapshot no-engine WINDOW_BEHAVIOR_GROUP (corner drag hidden): %@", [wbSnapshot(none) componentsJoinedByString:@", "]]);
            int same = 0, states = 0;
            for (int m = 0; m < 256; m++) {
                MSBDOwnPages t = base;
                t.stockBar = m & 1; t.barLine = !(m & 2); t.engineWorks = !(m & 4); t.stageManagerEngine = (m & 8) != 0; t.milkyWayEngine = (m & 16) != 0;
                t.focus18Failed = (m & 32) != 0; t.desktopFailed = (m & 64) != 0; t.dockLine = !(m & 128);
                BOOL cgh = MSBDOwnRowHidden(t, cg.paneID, cg.groupID, cg.stockHides, cg.key, cg.path.lastObject, cg.belowLine);
                BOOL kch = MSBDOwnRowHidden(t, kc.paneID, kc.groupID, kc.stockHides, kc.key, kc.path.lastObject, kc.belowLine);
                BOOL expectHidden = !t.barLine || t.stockBar || !t.engineWorks || t.stageManagerEngine;
                states++; same += (cgh == expectHidden && cgh == kch);
            }
            Expect(cg && kc && same == states, [NSString stringWithFormat:@"225e CORNER_DRAG_WINDOW matches (!barLine || stockBar || !engineWorks || stageManagerEngine) and KEEP_COVERED in %d of %d states", same, states]);
        }

        s = base; s.laTimersListed = NO;   // (1.8.4, review P2-L3: this iPadOS not in Live Activities' timers list -- every version but the device pass's)
        e = Row(B, @"Timers");
        Expect(e && e.depth == 3 && [e.path.firstObject isEqualToString:@"LIVE_ACTIVITIES_PAGE"] && [e.key isEqualToString:kMSBDLATimersRowKey], @"index: the Activities page's Timers, by its key, on its page");
        Shows(s, @"timers not listed", B, @[@"Live Activities in Menu Bar", @"Activities", @"Now Playing", @"Calls"], @[@"Timers"]);
        Expect(MSBDOwnRowsShown(gAll, s).count == MSBDOwnRowsShown(gAll, base).count - 1, @"timers not listed: only the Timers row goes");
        Shows(base, @"timers listed", B, @[@"Timers"], @[]);
        // (KT's yes, 7 Nov: the builds the device pass proved show the Timers row, every other one leaves it out -- the list the page and the search read)
        s = base; s.laTimersListed = MSBDLATimersListed(17, 5, 1) != 0;
        Shows(s, @"17.5.1 (proved on the 17.5)", B, @[@"Timers", @"Now Playing", @"Calls"], @[]);
        s = base; s.laTimersListed = MSBDLATimersListed(18, 5, 0) != 0;
        Shows(s, @"18.5 (proved on the A12Z)", B, @[@"Timers", @"Now Playing", @"Calls"], @[]);
        s = base; s.laTimersListed = MSBDLATimersListed(16, 7, 7) != 0;
        Shows(s, @"16.7.7 (proved on the iPad 2)", B, @[@"Timers", @"Now Playing", @"Calls"], @[]);
        s = base; s.laTimersListed = MSBDLATimersListed(17, 6, 1) != 0;
        Shows(s, @"17.6.1 (not tested)", B, @[@"Now Playing", @"Calls"], @[@"Timers"]);
        s = base; s.laTimersListed = MSBDLATimersListed(18, 5, 1) != 0;
        Shows(s, @"18.5.1 (not tested)", B, @[@"Now Playing", @"Calls"], @[@"Timers"]);
        MTIEntry *appsRow = nil;   // (the Activities page's Apps -- the Status Bar page has another row called Apps, the Go menu's)
        for (MTIEntry *x in gAll) if ([x.paneTitle isEqualToString:B] && [x.title isEqualToString:@"Apps"] && [x.path.firstObject isEqualToString:@"LIVE_ACTIVITIES_PAGE"]) appsRow = x;
        Expect(appsRow && [appsRow.key isEqualToString:kMSBDLAAppsRowKey], @"index: the Activities page's Apps, by its key, on its page");
        s = base; s.laAppsListed = NO;    // (other apps' activities not listed: every version until the device pass; 15/16 always)
        Expect(appsRow && ![MSBDOwnRowsShown(gAll, s) containsObject:appsRow] && [MSBDOwnRowsShown(gAll, base) containsObject:appsRow], @"apps not listed: the Activities page's Apps left out (listed: shown)");
        Expect(MSBDOwnRowsShown(gAll, s).count == MSBDOwnRowsShown(gAll, base).count - 1, @"apps not listed: only that row goes (the Go menu's Apps stays)");

        {   // (1.8.8.2 F29: Recent Windows Strip, in the Mac Switcher's group: Aerial's, Zetsu's and MilkyWay4's windows on the strip's iPadOS only)
            MTIEntry *rs = Row(W, @"Recent Windows Strip");
            Expect(rs && [rs.key isEqualToString:@"recentStrip"] && [rs.path.lastObject isEqualToString:kMSBDRecentStripRowID] && [rs.groupID isEqualToString:kMSBDMacSwitcherGroupID],
                   @"index: Recent Windows Strip in the Mac Switcher's group, by its key and id");
            Shows(base, @"the strip's iPadOS, Aerial", W, @[@"Recent Windows Strip", @"Mac Switcher"], @[]);
            s = base; s.milkyWayEngine = YES;
            Shows(s, @"the strip's iPadOS, MilkyWay4", W, @[@"Recent Windows Strip"], @[]);
            s = base; s.recentStripOS = NO;
            Shows(s, @"another iPadOS", W, @[@"Mac Switcher"], @[@"Recent Windows Strip"]);
            Expect(MSBDOwnRowsShown(gAll, s).count == MSBDOwnRowsShown(gAll, base).count - 1, @"another iPadOS: only the strip's row goes");
            s = base; s.stageManagerEngine = YES;
            Shows(s, @"Stage Manager as the engine", W, @[@"Mac Switcher"], @[@"Recent Windows Strip"]);
            s = base; s.engineWorks = NO;
            Shows(s, @"no working engine", W, @[@"Mac Switcher"], @[@"Recent Windows Strip"]);
        }
        s = base; s.batteryUseOff = YES;
        Expect(!Listed(s, @"Battery", @"Sleep Guard") && Listed(s, B, @"Battery Menu"), @"our Battery Use group not on Battery Health: Sleep Guard left out, nothing else");

        // other tweaks' rows are never touched, whatever the state (a row of another tweak with the same page and group names)
        MTIEntry *other = [MTIEntry new];
        other.paneID = @"MAC_WINDOWS"; other.paneTitle = @"Other"; other.title = @"Other Row"; other.depth = 2; other.path = @[@"X"]; other.groupID = @"WINDOWS_GROUP"; other.stockHides = YES; other.ours = NO;
        MSBDOwnPages worst = {0};
        NSArray *alone = @[other];
        Expect(MSBDOwnRowsShown(alone, worst) == alone, @"another tweak's row: as it is (and a list with nothing left out is handed back itself)");
        Expect(!MSBDOwnRowHidden(worst, @"HOME_SCREEN_DOCK", @"WINDOWS_GROUP", YES, @"showSeconds", @"FINDER", YES), @"a row on a page that is not ours: never left out by the rule");
        printf("test-ownpagerows: %d/%d passed (%lu rows of our pages)\n", gN - gFail, gN, (unsigned long)gAll.count);
    }
    return gFail ? 1 : 0;
}
