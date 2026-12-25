// OwnPageRows.h -- which rows of our own Settings pages are on the page now (1.7.9, KT 2 Nov: the Settings search lists only what the pages show).
// The conditions our pages leave rows out by, and the rows each one takes, in one place:
//  - the pages build their lists with them: statusbar/macstatusbarprefs/MSBRootListController.m -specifiers and its page notes (the Status Bar,
//    Windows & Multitasking and Desktop pages), common/LineSwitch.h -msbd_hideRowsWhenLineOff (the rows below a page's MacStatusBar / MacDock
//    switch while it is off) and dock/dockmagnificationprefs/DMRootListController.m (the Dock page's Finder group);
//  - the Settings search and Spotlight's Tweak Settings leave the same rows out (common/TweakSpotlight.h MTSShownRows), from what
//    common/TweakIndex.h records of each row of a page: its group's identifier and stockHides, its key, whether it is below the line switch.
// The state is read on the iPad by common/OwnPageState.h (MSBDOwnPagesNow), with the readers the pages use; everything here is pure
// (tools/test-ownpagerows.sh runs it over the real plists on the Mac).
#pragma once
#import <Foundation/Foundation.h>
#include "CCStyle.h"   // (the Control Center Style's values: the rows that go with a style, 1.8.0)
#include "LiveActivities.h"   // (Live Activities' Timers row: its key, and the versions where timers run -- 1.8.4, plain C)
#include "RecentStripRule.h"   // (the recent windows strip's iPadOS: MSBDRecentStripOS, 1.8.8.2 F29)
#include "MacLockNotifHostKind.h"   // (Group Notifications by App's iPadOS: MLNotifGroupsOffered, 1.8.9.6; plain C)
#include "KeyboardPillRule.h"   // (Keyboard Button in Status Bar: iPadOS 15 only; plain C)
// (no TweakIndex.h here: the pages include this, and its helpers are plain static functions; MSBDOwnRowsShown below is there for an includer that
//  has the index already -- common/TweakSpotlight.h, the Mac test)

typedef struct {
    BOOL stockBar;            // "Status Bar Style: Stock" stored: the groups marked stockHides go (Report a Problem stays: Optimize Performance, 305)
    BOOL barLine, dockLine;   // MacStatusBar / MacDock switched on (LineSwitch.h MSBDLineEnabled); off: the page shows its line switch only
                              // (Windows & Multitasking: its note and Keep Tailspin Off; Desktop: its note)
    BOOL finder;              // Finder on (finderEnabled, on unless set); off: the Dock page has no Finder group
    int ccStyle;              // the Control Center Style (common/CCStyle.h): BigSurCenter's has the size slider (with our status bar only), iPadOS's the
                              // Hide Grabber switch, Mac neither (1.8.0); 0 not known: both as before the style (no slider, Hide Grabber shown)
    BOOL focus18Failed;       // iPadOS 18 without SpringBoard's typed keyboard focus lock (DesktopCheck.h): no Mac Switcher, Wi-Fi Menu or desktop
    BOOL desktopFailed;       // the desktop's check failed (17+), or the above: no desktop rows
    BOOL engineWorks;         // the engine the Window Engine row shows is installed and tested (2): else the Windows group goes, but for Double-Tap a
                              //  Title Bar to (our own windows use it without an engine too), and New Windows Open at Fill with it
    BOOL stageManagerEngine;  // ... it is Stage Manager: the Windows group keeps only its windows' rows (resize handles, Window Size, Double-Tap a Title
                              //  Bar to), and Resize Handles is offered
    BOOL milkyWayEngine;      // ... it is MilkyWay4: Resize Apps to Fit Windows is offered
    BOOL zetsuEngine;         // ... it is Zetsu: Displays offers Desktop Icons and Finder Windows, as with Stage Manager (DisplayRows.h MSBDDispDeskEngine)
    BOOL batteryUseOff;       // our Battery Use group (Sleep Guard) is not on Battery Health on this iPad (BatteryHealth.x / BatteryUse.x refused)
    BOOL laTimersListed;      // this iPadOS version is in Live Activities' timers list (LiveActivities.h kMSBDLATimersChecked): else the Activities
                              // page has no Timers row -- a switch that would do nothing (review 1.8.4 P2-L3)
    BOOL laAppsListed;        // ... in the other apps' listing's list (kMSBDLAAppsListChecked, 17 and later only): else no Apps row
    BOOL recentStripOS;       // this iPadOS runs the recent windows strip (RecentStripRule.h MSBDRecentStripOS): else no Recent Windows Strip row
                              //  (a fact of the state, as the two above: the rule never reads the running system's version itself)
    BOOL lockGroupNotifsOff;  // this iPadOS offers no Group Notifications by App (MacLockNotifHostKind.h MLNotifGroupsOffered: no host): the Lock
                              //  Screen page has no such row (a fact of the state too)
    BOOL keyboardPillOS;      // this iPadOS offers Keyboard Button in Status Bar (KeyboardPillRule.h MSBDKeyboardPillOS): else the Status Bar page
                              //  has no Keyboard group or switch (a fact of the state, as the others above: the rule never reads the running OS)
    BOOL installAnywayOff;    // this build does not offer Install Anyway (InstallAnywayOffer.h): the Desktop page has no such row
} MSBDOwnPages;

// The rows each condition takes, by the identifiers and keys in our plists (the pages and the rule below ask these).
#define kMSBDLineRowID      @"MSBD_LINE"          // a page's MacStatusBar / MacDock switch (LineSwitch.h; TweakIndex.h kMTILineRowID)
#define kMSBDReportRowID    @"REPORT_PROBLEM"     // Report a Problem: never left out (on Optimize Performance since 305; until then on the Status Bar page,
                                                 // where the stock status bar put it in a group of its own)
#define kMSBDWiFiGroupID    @"WIFI_GROUP"         // the Wi-Fi Menu (18: SpringBoard's typed keyboard focus lock for its password sheet)
#define kMSBDMacSwitcherGroupID @"MSW_GROUP"      // the Mac Switcher, Go to the App's Desktop and Swipe Up to Quit (18: the same lock); and, since
                                                 // 1.8.6, Recent Apps with Left-Edge Swipe (Stage Manager's strip: not the lock's, kMSBDStripSwipeRowID)
#define kMSBDMacSwitcherKey @"macSwitcher"
#define kMSBDWindowsGroupID @"WINDOWS_GROUP"      // the switches that work through a third-party engine's windows
// 1.8.6 (KT 10 Nov): the single-switch groups are grouped -- Window Behavior (New Windows Open at Fill, Snap Windows to Edges, Keep Covered Windows
// in Front, Home Minimizes Windows, Resize Apps to Fit Windows), the Mac Switcher's group (+ Recent Apps with Left-Edge Swipe) and Advanced
// (Prewarm Apps, Keep Tailspin Off). The rules below go by each row's own identifier now, not by a group of its own; the pages compose each
// grouped footer from the rows they show (MSBRootListController.m msb_composeFooters).
#define kMSBDWindowBehaviorGroupID @"WINDOW_BEHAVIOR_GROUP"
#define kMSBDTrafficLightsGroupID @"TRAFFIC_LIGHTS_GROUP"   // Traffic Lights: Turn Off Traffic Lights, Magnify Traffic Lights (1.8.6) and Tap to Enlarge, one footer sentence each
#define kMSBDAdvancedGroupID @"ADVANCED_GROUP"
#define kMSBDResizeRowKey   @"flexResizeWindows"  // Resize Apps to Fit Windows (MilkyWay4 only)
#define kMSBDNewWindowsFillRowID @"NEW_WINDOWS_FILL" // New Windows Open at Fill: the windows an engine opens (none without one, audit 1.8.3 M4)
#define kMSBDSnapRowID      @"SNAP_EDGES"         // Snap Windows to Edges (1.8.6): an engine's windows (none without one)
#define kMSBDTileEdgesRowID @"TILE_EDGES"         // Drag Windows to Screen Edges to Tile and its menu bar row (572): every engine's windows, Stage Manager's too (none without one)
#define kMSBDTileMenuBarRowID @"TILE_MENU_BAR"
#define kMSBDStripSwipeRowID @"STRIP_SWIPE"       // Recent Apps with Left-Edge Swipe (1.8.4.2): Stage Manager as the engine only
// ... on iPadOS 16 to 18. 1.8.4.3 had it on 16 only: on 18.5 closing a window while the swipe had the strip out ended in SpringBoard's own assertion
// (-[SBContinuousExposeAutoLayoutSpace autoLayoutItemForDisplayItem:], from its window-delete layout; A12Z, 10 Nov, z04). Its cause, a strip left
// presented by a touch or action on our surfaces, is fixed at the source (StatusBar.x DMSMStripPresentationEnd, 1.8.4.4). Elsewhere the switch is
// neither shown nor read (StatusBar.x DMLoadPrefs).
static inline BOOL MSBDStripSwipeOS(long major) { return major >= 16 && major <= 18; }
#define kMSBDRecentStripRowID @"RECENT_STRIP"     // Recent Windows Strip (1.8.8.2 F29): Aerial's, Zetsu's and MilkyWay4's windows (never Stage Manager's: its
                                                 // strip is Recent Apps with Left-Edge Swipe's), on the iPadOS where it runs (RecentStripRule.h MSBDRecentStripOS)
#define kMSBDKeepCoveredRowID @"KEEP_COVERED"     // Keep Covered Windows in Front (1.8.4.1 item 7): the engines' windows, every engine's (none without one)
#define kMSBDCornerGrabRowID @"CORNER_DRAG_WINDOW" // Drag a Corner into a Window (1.8.9.11, 225): Aerial, Zetsu and MilkyWay4 only (Stage Manager keeps Apple's own corner drag)
#define kMSBDResizeHandlesPageRowID @"RESIZE_HANDLES_PAGE" // Resize Handles (1.8.9.5): one link row in WINDOWS_GROUP opening ResizeHandles.plist
#define kMSBDResizeHandlesKey @"resizeHandleStyle" // Handle Style on ResizeHandles.plist: ours or Stage Manager's (a choice with Stage Manager only)
#define kMSBDShowResizeHandlesKey @"showResizeHandles" // Show Resize Handles (1.8.9.5): Always, Front Window Only or Never (every working engine)
#define kMSBDTintResizeHandlesKey @"tintResizeHandles" // Tint Resize Handles (every working engine)
#define kMSBDWindowSizeRowKey @"windowSize"      // Window Size (1.8.0 item 4, common/WindowSize.h kMSBDWindowSizeKey): every engine's, Stage Manager's too
#define kMSBDAppWindowSizesRowID @"APP_WINDOW_SIZES" // App Window Sizes (1.8.8): Window Size's list of apps with a size of their own, right under it.
                                                 // No stored value of its own: the rules take it as Window Size's row (MSBDRowRuleKey), so it is
                                                 // shown wherever Window Size is, on the page and in the search
#define kMSBDTitleDoubleTapRowKey @"titleBarDoubleTap" // Double-Tap a Title Bar to (1.8.3 item 8, statusbar/TitleBarRule.h kMSBDTitleDoubleTapKey): every
                                                   // engine's, Stage Manager's too
#define kMSBDCCScaleKey     @"controlCenterScale" // Control Center Size: BigSurCenter's panel and ours (1.8.0)
#define kMSBDCCGrabberRowID @"CC_GRABBER"         // Hide Grabber: iPadOS's own Control Center's line (1.8.0: with that style only)
#define kMSBDTailspinRowID  @"KEEP_TAILSPIN_OFF"  // Keep Tailspin Off: the root helper applies it whatever the status bar does
#define kMSBDMoreOptPerfRowID @"MORE_OPTIMIZE_PERFORMANCE"
#define kMSBDPrewarmRowID   @"PREWARM_APPS"
#define kMSBDDockFinderRowID @"FINDER"            // the Dock page's Show Finder in Dock (and its group)
#define kMSBDDockFinderGroupID @"FINDER_GROUP"
#define kMSBDSaveDownloadsRowID @"SAVE_DOWNLOADS_TO"          // ... its Save Downloads To (F64): MacStatusBar's SpringBoard part moves the files
#define kMSBDSaveDownloadsGroupID @"SAVE_DOWNLOADS_GROUP"
#define kMSBDLockGroupNotifsRowID @"MLS_GROUP_NOTIFS" // the Lock Screen page's Group Notifications by App (1.8.9.6: left out where MLNotifGroupsOffered says no)
// 305 (1.9.0.1): the Optimize Performance page's groups from the Status Bar page -- Diagnostics (the crash reporter) and Activity Monitor's Show in App
// Library -- are MacStatusBar's, run by its SpringBoard part: left out while MacStatusBar is off, and with the stock status bar (stockHides, as there).
#define kMSBDCrashReporterGroupID @"CRASH_REPORTER_GROUP"
#define kMSBDActMonGroupID  @"ACTMON_GROUP"
static inline BOOL MSBDOptPerfBarGroup(NSString *group) { return [group isEqualToString:kMSBDCrashReporterGroupID] || [group isEqualToString:kMSBDActMonGroupID]; }
// The page's own words for it: those two groups are on the page with MacStatusBar on and our status bar (not the stock one).
static inline BOOL MSBDOptPerfBarRowsShown(BOOL barLine, BOOL stockBar) { return barLine && !stockBar; }
// Fix View to First Page (305, KT 17 Dec: "it is in the View menu"): on the Desktop page only where it works and no View menu offers it -- Finder off
// (no desktop View menu on the Home Screen) with our status bar. Not with the stock status bar: no menus there, but no Fix View either --
// SpringBoard's start returns before its one start, DMFinderApplyPref (statusbar/MSBDCoreInit.x), so a row there would do nothing (347, the 344
// review's 305-F2). Never unreachable where it works: off, the menu bar's View menu has it.
#define kMSBDFixViewRowID   @"DESKTOP_LOCK_FIRST_PAGE"
#define kMSBDFixViewGroupID @"DESKTOP_LOCK_FIRST_PAGE_GROUP"
// Keyboard Button in Status Bar: offered on iPadOS 15 only (KeyboardPillRule.h MSBDKeyboardPillOS), its group and switch left out elsewhere.
#define kMSBDKeyboardPillKey @"tidyKeyboardPill"
#define kMSBDKeyboardPillGroupID @"KEYBOARD_PILL_GROUP"
// Install Anyway in Finder's group on the Desktop page, and its part of that group's footer (its own paragraph, the last one): a text of its own in
// Desktop.plist, added only in a build that offers the row (556: the footer was cut at its English words before).
#define kMSBDInstallAnywayRowID @"FINDER_INSTALL_ANYWAY"
#define kMSBDInstallAnywayTextKey @"installAnywayText"
static inline NSString *MSBDFinderFooterWithInstallAnyway(NSString *footer, NSString *installAnyway) {
    return footer.length && installAnyway.length ? [NSString stringWithFormat:@"%@\n\n%@", footer, installAnyway] : footer;
}
static inline BOOL MSBDFixViewRowShown(BOOL stockBar, BOOL finder) { return !stockBar && !finder; }
#define kMSBDLATimersRowKey @MSBD_LA_TIMERS_KEY  // the Activities page's Timers (Live Activities in Menu Bar, 1.8.4)
#define kMSBDLAAppsRowKey   @MSBD_LA_APPS_KEY    // ... and its Apps (other apps' Live Activities, 17 and later)
// Control Center Size (1.8.0, KT 3 Nov): with BigSurCenter (its drop-down panel from our status bar) and with ours (Mac), never with the stock
// status bar (BigSurCenter's panel is not sized there, ours does not run); greyed with ours on iPadOS 18, where our panel is Apple's own 18 grid,
// which is not sized yet (statusbar/CC18Shape.h).
static inline BOOL MSBDCCSizeRowShown(int ccStyle, BOOL stockBar) { return (ccStyle == kMSBDCCStyleBigSurCenter || ccStyle == kMSBDCCStyleMac) && !stockBar; }
static inline BOOL MSBDCCSizeRowGreyed(int ccStyle, long major) { return ccStyle == kMSBDCCStyleMac && major >= 18; }
// The desktop's rows, left out where its check failed (17+): Show Desktop Icons, Hide Desktop Icon Names, Show Sticky Notes (1.8.8.1), Icon Size and App Icon Corner Radius
// with their groups and Match Home Screen Icons (the page keeps DESKTOP_GROUP, whose footer says why). A row by its key or its own identifier.
static inline BOOL MSBDDesktopCheckRow(NSString *key, NSString *ident) {
    return (key && [@[@"desktopIcons", @"desktopHideNames", @"desktopIconSize", @"stickyNotes", @"desktopShowIPadDrive", @"desktopShowExternalDrives", @"desktopDriveIconStyle"] containsObject:key])
        || (ident && [@[@"DESKTOP_VOLUMES_GROUP", @"DESKTOP_SIZE_GROUP", @"DESKTOP_CORNER_GROUP", @"DESKTOP_APP_CORNER", @"DESKTOP_CORNER_MATCH"] containsObject:ident]);
}
// With Stage Manager as the engine the Windows group keeps the rows that are Stage Manager's own windows' too: the resize handles', Window Size and
// Double-Tap a Title Bar to (our title bar on its windows does what the row says, statusbar/TitleBarTap.h; until 1.8.3.1 the row was left out of the
// page and the search, GitHub #11). The group's other row goes: Windows Behind Full-Screen Apps sets the other engines' window layer (StatusBar.x
// DMDesiredWindowLevel); Stage Manager keeps its own order.
// The key a row is ruled by: its own, but App Window Sizes goes with Window Size (1.8.8).
static inline NSString *MSBDRowRuleKey(NSString *key, NSString *ident) { return [ident isEqualToString:kMSBDAppWindowSizesRowID] ? kMSBDWindowSizeRowKey : key; }
static inline BOOL MSBDHandlesRow(NSString *key) { return [key isEqualToString:kMSBDResizeHandlesKey] || [key isEqualToString:kMSBDTintResizeHandlesKey] || [key isEqualToString:kMSBDShowResizeHandlesKey]; }
static inline BOOL MSBDStageManagerKeepsRow(NSString *key) {
    return MSBDHandlesRow(key) || [key isEqualToString:kMSBDWindowSizeRowKey] || [key isEqualToString:kMSBDTitleDoubleTapRowKey];
}
// With no working engine (none installed, or the one that would run is an untested build) the Windows group goes but for Double-Tap a Title Bar
// to: Finder's and TextEdit's windows are ours and do what it says without an engine too (statusbar/TitleBarTap.h DMTitleTapNative; 1.8.3.1).
static inline BOOL MSBDNoEngineKeepsRow(NSString *key) { return [key isEqualToString:kMSBDTitleDoubleTapRowKey]; }
// MacStatusBar off: the Windows & Multitasking page keeps, under its note, the rows whose setting the root helper applies whatever the bar does
// (Keep Tailspin Off, with its group's header: Advanced).
static inline BOOL MSBDBarOffKeepsRow(NSString *ident) { return [ident isEqualToString:kMSBDTailspinRowID] || [ident isEqualToString:kMSBDMoreOptPerfRowID]; }

// Whether a row of one of our pages is left out in state s. pane: the page (MAC_STATUS_BAR, MAC_WINDOWS, MAC_DESKTOP, MAC_LOCK_SCREEN,
// MAC_OPTIMIZE_PERFORMANCE -- its Diagnostics and Activity Monitor groups only, 305 --, DOCK_MAGNIFICATION); group: its group's identifier (nil: none); stockHides: that group's flag; key, ident: the row's own (nil: none); belowLine:
// it comes after the page's line switch. Rows of other pages: NO (they show as their page shows them).
static inline BOOL MSBDOwnRowHidden(MSBDOwnPages s, NSString *pane, NSString *group, BOOL stockHides, NSString *key, NSString *ident, BOOL belowLine) {
    key = MSBDRowRuleKey(key, ident);   // (App Window Sizes: Window Size's rules)
    if ([ident isEqualToString:kMSBDResizeHandlesPageRowID]) key = kMSBDShowResizeHandlesKey;   // (Resize Handles sub-page link: Show Resize Handles' rules)
    if ([pane isEqualToString:@"DOCK_MAGNIFICATION"])
        return (!s.dockLine && belowLine) || (!s.finder && ([ident isEqualToString:kMSBDDockFinderRowID] || [group isEqualToString:kMSBDDockFinderGroupID]))
            || (!s.barLine && ([ident isEqualToString:kMSBDSaveDownloadsRowID] || [group isEqualToString:kMSBDSaveDownloadsGroupID]));
    if ([pane isEqualToString:@"MAC_OPTIMIZE_PERFORMANCE"])   // (305: the rest of that page shows whatever the bar does)
        return MSBDOptPerfBarGroup(group) && !MSBDOptPerfBarRowsShown(s.barLine, s.stockBar);
    BOOL bar = [pane isEqualToString:@"MAC_STATUS_BAR"], windows = [pane isEqualToString:@"MAC_WINDOWS"], desk = [pane isEqualToString:@"MAC_DESKTOP"], lock = [pane isEqualToString:@"MAC_LOCK_SCREEN"];
    if (!bar && !windows && !desk && !lock) return NO;
    if (!s.barLine) {   // (MacStatusBar off: the Status Bar page keeps its switch; Windows & Multitasking its note and Keep Tailspin Off; Desktop and Mac Lock Screen their notes)
        if (bar && belowLine) return YES;
        if (windows && !MSBDBarOffKeepsRow(ident)) return YES;
        if (desk || lock) return YES;
    }
    if (s.stockBar && stockHides && ![ident isEqualToString:kMSBDReportRowID]) return YES;
    if (bar && !s.keyboardPillOS && ([key isEqualToString:kMSBDKeyboardPillKey] || [group isEqualToString:kMSBDKeyboardPillGroupID])) return YES;   // (Keyboard Button in Status Bar, iPadOS 15 only: KeyboardPillRule.h; never a switch that does nothing)
    if (lock && s.lockGroupNotifsOff && [ident isEqualToString:kMSBDLockGroupNotifsRowID]) return YES;   // (statusbar/macstatusbarprefs/MSBMacLockScreenController.m)
    if (desk && ([ident isEqualToString:kMSBDFixViewRowID] || [group isEqualToString:kMSBDFixViewGroupID]) && !MSBDFixViewRowShown(s.stockBar, s.finder)) return YES;   // (305)
    if (desk && s.installAnywayOff && [ident isEqualToString:kMSBDInstallAnywayRowID]) return YES;   // (MSBRootListController.m msb_desktopInstallAnywayRow:)
    if ([key isEqualToString:kMSBDCCScaleKey] && !MSBDCCSizeRowShown(s.ccStyle, s.stockBar)) return YES;
    if ([ident isEqualToString:kMSBDCCGrabberRowID] && (s.ccStyle == kMSBDCCStyleMac || s.ccStyle == kMSBDCCStyleBigSurCenter)) return YES;
    if (s.desktopFailed && MSBDDesktopCheckRow(key, ident)) return YES;
    if (bar && !s.laTimersListed && [key isEqualToString:kMSBDLATimersRowKey]) return YES;
    if (bar && !s.laAppsListed && [key isEqualToString:kMSBDLAAppsRowKey]) return YES;
    if (s.focus18Failed && ([key isEqualToString:kMSBDMacSwitcherKey] || ([group isEqualToString:kMSBDMacSwitcherGroupID] && ![ident isEqualToString:kMSBDStripSwipeRowID]) || [group isEqualToString:kMSBDWiFiGroupID])) return YES;
    if ([group isEqualToString:kMSBDWindowsGroupID] && ((!s.engineWorks && !MSBDNoEngineKeepsRow(key)) || (s.stageManagerEngine && !MSBDStageManagerKeepsRow(key)))) return YES;
    if (([ident isEqualToString:kMSBDNewWindowsFillRowID] || [ident isEqualToString:kMSBDSnapRowID]) && !s.engineWorks) return YES;   // (every window they size or snap is an engine's: StatusBar.x DMOpeningWindowFrame, DMSnapOff's ends)
    if (([ident isEqualToString:kMSBDTileEdgesRowID] || [ident isEqualToString:kMSBDTileMenuBarRowID]) && !s.engineWorks) return YES;   // (statusbar/MSBDTilePlace.h)
    if ([ident isEqualToString:kMSBDStripSwipeRowID] && (!s.engineWorks || !s.stageManagerEngine || !MSBDStripSwipeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion))) return YES;   // (Stage Manager's own strip: statusbar/StatusBar.x DMSMStripRevealBegin)
    if ([ident isEqualToString:kMSBDRecentStripRowID] && (!s.engineWorks || s.stageManagerEngine || !s.recentStripOS)) return YES;   // (statusbar/RecentStrip.h)
    if ([ident isEqualToString:kMSBDKeepCoveredRowID] && (!s.engineWorks || s.stageManagerEngine)) return YES;   // (every window it keeps in front is an engine's: statusbar/KeepCovered.h; not Stage Manager for now, kDMKeepCoveredOnStageManager says why)
    if ([ident isEqualToString:kMSBDCornerGrabRowID] && (!s.engineWorks || s.stageManagerEngine)) return YES;   // (statusbar/MSBDWindowState.x section CornerGrab.h: Stage Manager keeps Apple's own corner drag)
    if (!s.engineWorks && MSBDHandlesRow(key)) return YES;   // (ResizeHandles.plist's own rows leave with RESIZE_HANDLES_PAGE when no engine works)
    if ([key isEqualToString:kMSBDResizeHandlesKey] && !s.stageManagerEngine) return YES;
    if ([key isEqualToString:kMSBDResizeRowKey] && !s.milkyWayEngine) return YES;
    return NO;
}
#ifdef kMTIPrefix   // (common/TweakIndex.h included first)
// The index's rows as the pages show them now: our pages' rows by the rule above (the pages themselves stay: each still opens, with its note);
// our Sleep Guard (Battery > Battery Health) only where our Battery Use group is on that page. Other tweaks' rows and our rows of the main list
// as they are.
static inline NSArray<MTIEntry *> *MSBDOwnRowsShown(NSArray<MTIEntry *> *rows, MSBDOwnPages s) {
    NSMutableArray<MTIEntry *> *out = [NSMutableArray arrayWithCapacity:rows.count];
    for (MTIEntry *e in rows) {
        BOOL hidden = e.ours && e.depth >= 2 && (MSBDOwnRowHidden(s, e.paneID, e.groupID, e.stockHides, e.key, e.path.lastObject, e.belowLine)
                                 || (s.batteryUseOff && [e.paneID isEqualToString:@"BATTERY_USAGE"] && [e.path.lastObject isEqualToString:@"MSBD_SLEEP_GUARD"]));
        if (!hidden) [out addObject:e];
    }
    return out.count == rows.count ? rows : out;
}
#endif
