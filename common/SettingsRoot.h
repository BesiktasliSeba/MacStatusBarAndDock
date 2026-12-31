// SettingsRoot.h -- where our Settings pages are, for links into them from outside Settings (SpringBoard, the Dock, search results).
// 15-17: Settings' root list is a PSListController (PSUIPrefsListController) holding our Status Bar and Dock rows, MAC_STATUS_BAR and
// DOCK_MAGNIFICATION, so a link is prefs:root=MAC_STATUS_BAR[&path=...]. iPadOS 18: the root list is SwiftUI (no PSUIPrefsListController); our
// rows are in General under PreferenceLoader's identifiers (common/General18Group.h), as PreferenceLoader's own entries are when ours are not,
// so the same link is prefs:root=General&path=MSBD_PL_MacStatusBarPrefs[/...]. Settings records which root it has, per iPadOS build, at its start
// (StatusBarSettingsRow.x); links follow the record. Not recorded on this build yet (Settings not started since): on iPadOS 18+, where
// SpringBoard has PreferencesUI loaded (18.5 does), that framework without PSUIPrefsListController tells the same; else links as on 15-17.
// Foundation only.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <unistd.h>
#include "StageManagerAvailable.h"   // (MSBDOSBuild)
#include "SidebarRows18.h"           // (MSBD_SIDEBAR18_SHIPPED)
#include "DisplayPresent.h"          // (is a display connected: where a link to the Displays page goes)

#define MSBD_SETTINGSROOT_CHECK_KEY CFSTR("settingsRootCheck")
// Settings: which root list it has on this iPadOS build (written only when it differs from the record).
static inline void MSBDSettingsRootRecord(BOOL swiftUI) {
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");
    NSString *build = MSBDOSBuild();
    if (!build.length) return;
    CFPreferencesAppSynchronize(domain);
    id v = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_SETTINGSROOT_CHECK_KEY, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([v isKindOfClass:[NSDictionary class]] && [((NSDictionary *)v)[@"build"] isEqual:build] && [((NSDictionary *)v)[@"swiftUI"] boolValue] == swiftUI) return;
    CFPreferencesSetValue(MSBD_SETTINGSROOT_CHECK_KEY, (__bridge CFPropertyListRef)@{@"build": build, @"swiftUI": @(swiftUI)}, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// 1 = SwiftUI root (iPadOS 18) on this build, 0 = the PSListController root, -1 = not recorded on this build.
static inline int MSBDSettingsRootVerdict(void) {
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");
    CFStringRef user = getuid() == 0 ? CFSTR("mobile") : kCFPreferencesCurrentUser;
    CFPreferencesSynchronize(domain, user, kCFPreferencesAnyHost);
    id v = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_SETTINGSROOT_CHECK_KEY, domain, user, kCFPreferencesAnyHost);
    if (![v isKindOfClass:[NSDictionary class]]) return -1;
    NSDictionary *d = v;
    NSString *build = MSBDOSBuild();
    if (!build.length || ![d[@"build"] isKindOfClass:[NSString class]] || ![d[@"build"] isEqualToString:build]) return -1;
    return [d[@"swiftUI"] boolValue] ? 1 : 0;
}
// iPadOS 18 (brief 428): whether our rows were in Settings' sidebar the last time Settings showed it on this build (statusbar/macstatusbarsettings/
// SidebarRows18.x; written only when it differs from the record), for links that come before the sidebar is seen and for SpringBoard's notices.
#define MSBD_SIDEBARROWS_CHECK_KEY CFSTR("settingsSidebarRows18")
static inline void MSBDSettingsSidebarRowsRecord(BOOL inSidebar) {
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");
    NSString *build = MSBDOSBuild();
    if (!build.length) return;
    CFPreferencesAppSynchronize(domain);
    id v = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_SIDEBARROWS_CHECK_KEY, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([v isKindOfClass:[NSDictionary class]] && [((NSDictionary *)v)[@"build"] isEqual:build] && [((NSDictionary *)v)[@"in"] boolValue] == inSidebar) return;
    CFPreferencesSetValue(MSBD_SIDEBARROWS_CHECK_KEY, (__bridge CFPropertyListRef)@{@"build": build, @"in": @(inSidebar)}, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// 1 = in the sidebar on this build, 0 = in General, -1 = not recorded on this build.
static inline int MSBDSettingsSidebarRowsVerdict(void) {
    CFStringRef domain = CFSTR("com.besiktasliseba.macstatusbar");
    CFStringRef user = getuid() == 0 ? CFSTR("mobile") : kCFPreferencesCurrentUser;
    CFPreferencesSynchronize(domain, user, kCFPreferencesAnyHost);
    id v = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_SIDEBARROWS_CHECK_KEY, domain, user, kCFPreferencesAnyHost);
    if (![v isKindOfClass:[NSDictionary class]]) return -1;
    NSDictionary *d = v;
    NSString *build = MSBDOSBuild();
    if (!build.length || ![d[@"build"] isKindOfClass:[NSString class]] || ![d[@"build"] isEqualToString:build]) return -1;
    return [d[@"in"] boolValue] ? 1 : 0;
}
// 1.6.0: the window rows moved from the Status Bar page to the Windows & Multitasking page (its own row, MAC_WINDOWS, right after Status Bar: the
// sidebar on 15-17, our group in General on 18). A link to one of them on the Status Bar page -- the Window Engine picker (path WINDOW_ENGINE) or a
// row after "#" (an older search result) -- goes to that page, on every iPadOS version. The rows by Settings' identifiers (a row's "id", else its
// label: -[PSSpecifier identifier]).
static inline NSArray<NSString *> *MSBDWindowsPageRowIDs(void) {
    return @[@"WINDOW_ENGINE", @"Windowing", @"Enable Windowing", @"ENGINE_GROUP", @"Window Engine", @"MSB_SM_TURN_ON", @"WINDOWS_GROUP",
             @"Windows Behind Full-Screen Apps", @"RESIZE_HANDLES_PAGE", @"Resize Handles", @"RESIZE_HANDLE_STYLE", @"Handle Style",
             @"TINT_RESIZE_HANDLES", @"Tint Resize Handles", @"SHOW_RESIZE_HANDLES", @"Show Resize Handles", @"RESIZE_GROUP", @"Resize Apps to Fit Windows", @"Traffic Lights",
             @"Turn Off Traffic Lights", @"Multitasking", @"Hide Multitasking Dots", @"Mac Switcher",
             @"Esc Ends Typing in Windows", @"Mix Audio Between Apps"];   // (305: from the Status Bar page's Keyboard and Audio groups)
}
// 1.7.5: Show Desktop Icons and Hide Desktop Icon Names moved from the Status Bar page's Finder group to the Desktop page (MAC_DESKTOP, right after
// Status Bar): links to them go there the same way. 305 (1.9.0.1): the Finder group itself followed them (Finder, Keep Folders on Top).
static inline NSArray<NSString *> *MSBDDesktopPageRowIDs(void) {
    return @[@"FINDER_GROUP", @"FINDER", @"Finder", @"FINDER_FOLDERS_ON_TOP", @"Keep Folders on Top", @"FINDER_INSTALL_ANYWAY", @"Install Anyway",
             @"DESKTOP_ICONS", @"Show Desktop Icons", @"DESKTOP_HIDE_NAMES", @"Hide Desktop Icon Names", @"DESKTOP_STICKY_NOTES", @"Show Sticky Notes"];
}
// 305 (1.9.0.1, KT 17 Dec): Diagnostics (Crash Reporter, Recent Crash Reports, Include Background Daemon Crashes), Report a Problem and Activity
// Monitor's Show in App Library moved from the Status Bar page to the Optimize Performance page (MAC_OPTIMIZE_PERFORMANCE): links to them go there,
// a path below one of them too (prefs:root=MAC_STATUS_BAR&path=RECENT_CRASH_REPORTS -> prefs:root=MAC_OPTIMIZE_PERFORMANCE&path=RECENT_CRASH_REPORTS).
static inline NSArray<NSString *> *MSBDOptimizePerformancePageRowIDs(void) {
    return @[@"CRASH_REPORTER_GROUP", @"Diagnostics", @"CRASH_REPORTER_ENABLED", @"Crash Reporter", @"RECENT_CRASH_REPORTS", @"Recent Crash Reports",
             @"CRASH_REPORTER_DAEMONS", @"Include Background Daemon Crashes", @"REPORT_GROUP", @"STOCK_REPORT_GROUP", @"REPORT_PROBLEM", @"Report a Problem…",
             @"ACTMON_GROUP", @"Activity Monitor", @"ACTMON_LIBRARY", @"Show in App Library"];
}
// ... and the App Menus and Apple Apps rows went to Apple's own pages, made there in code under identifiers of their own (their 1.9.0 identifiers were
// their labels): App Menus with our Home Screen rows -- Apple's Home Screen page on 15/16 (HOME_SCREEN_DOCK), our Dock page on 17/18, where Apple's
// is SwiftUI (dock/dockmagnificationsettings/DockSettingsRow.x) --; Updates Tab in App Store on App Store's page on 15/16 (STORE) and in General on
// 17/18 (no list there to add to, or not checked); Hide Large Titles on Display & Brightness (DISPLAY); Search Field in Settings and Show Tweak
// Settings in Search (until 1.9.0.1 Include Tweak Settings) in General (macsettings/AppleAppRows.x). A link to one of them: that page, at the row.
// major: the iPadOS major version (pure, for the Mac test; MSBDSettingsLinkMoved asks the running one).
static inline NSString *MSBDApplePageRowLink(NSString *name, long major) {
    static NSDictionary<NSString *, NSString *> *ids;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ ids = @{
        @"App Menus": @"MSBD_APP_MENUS_GROUP", @"Haptic Touch Menus": @"MSBD_HAPTIC_MENUS", @"Force Quit in App Menus": @"MSBD_FORCE_QUIT_MENU",
        @"App Size in App Menus": @"MSBD_APP_SIZE_MENU", @"Folder Apps in Folder Menus": @"MSBD_FOLDER_APPS_MENU", @"Add App to Folder in App Menus": @"MSBD_ADD_TO_FOLDER_MENU",
        @"Updates Tab in App Store": @"MSBD_APPSTORE_UPDATES_TAB", @"Hide Large Titles": @"MSBD_HIDE_LARGE_TITLES",
        @"APPLE_APPS_GROUP": @"MSBD_SETTINGS_SEARCH_GROUP", @"Apple Apps": @"MSBD_SETTINGS_SEARCH_GROUP", @"Search Field in Settings": @"MSBD_SIDEBAR_SEARCH",
        @"SEARCH_TWEAK_SETTINGS": @"SEARCH_TWEAK_SETTINGS", @"Include Tweak Settings": @"SEARCH_TWEAK_SETTINGS", @"Show Tweak Settings in Search": @"SEARCH_TWEAK_SETTINGS",
    }; });
    NSString *row = [name isKindOfClass:[NSString class]] ? ids[name] : nil;
    if (!row) return nil;
    NSString *page = [row hasPrefix:@"MSBD_APP_MENUS"] || [row hasSuffix:@"_MENU"] || [row isEqualToString:@"MSBD_HAPTIC_MENUS"] ? (major >= 17 ? @"DOCK_MAGNIFICATION" : @"HOME_SCREEN_DOCK")
                   : [row isEqualToString:@"MSBD_APPSTORE_UPDATES_TAB"] ? (major <= 16 ? @"STORE" : @"General")
                   : [row isEqualToString:@"MSBD_HIDE_LARGE_TITLES"] ? @"DISPLAY" : @"General";
    return [NSString stringWithFormat:@"prefs:root=%@#%@", page, row];
}
// 1.8.9.5: the Lock Screen rows moved from the Status Bar page to the Mac Lock Screen page (MAC_LOCK_SCREEN, directly above Home Screen in the
// sidebar on 15-17, our group in General on 18): links to them on the Status Bar page go there on every iPadOS version.
static inline NSArray<NSString *> *MSBDLockScreenPageRowIDs(void) {
    return @[@"LOCK_GROUP", @"MAC_LOCK_SCREEN", @"Lock Screen", @"Mac Lock Screen", @"HIDE_LOCK_STATUS_BAR", @"Hide Status Bar on Lock Screen", @"hideStatusBar",
             @"SKIP_LOCK_AFTER_RESPRING", @"Skip Lock Screen After Respring", @"skipLockAfterRespring"];
}
static inline NSString *MSBDSettingsLinkMovedOn(NSString *link, long major) {
    NSString *pre = @"prefs:root=MAC_STATUS_BAR";
    if (![link isKindOfClass:[NSString class]] || ![link hasPrefix:pre]) return link;
    NSString *tail = [link substringFromIndex:pre.length], *name = nil;
    if ([tail hasPrefix:@"&path="]) name = [tail substringFromIndex:6];
    else if ([tail hasPrefix:@"#"]) name = [tail substringFromIndex:1];
    else if ([tail hasPrefix:@"%23"]) name = [tail substringFromIndex:3];
    if (!name.length) return link;   // (the page itself, or another page whose name merely starts the same)
    NSUInteger cut = name.length;
    for (NSString *mark in @[@"/", @"#", @"%23", @"&"]) { NSRange r = [name rangeOfString:mark]; if (r.location != NSNotFound) cut = MIN(cut, r.location); }
    name = [name substringToIndex:cut];
    NSString *plain = name.stringByRemovingPercentEncoding ?: name;
    if ([MSBDLockScreenPageRowIDs() containsObject:plain]) {
        if ([plain isEqualToString:@"MAC_LOCK_SCREEN"] && [tail hasPrefix:@"&path="]) {
            NSString *after = [tail substringFromIndex:6 + name.length];
            if ([after hasPrefix:@"/"]) after = [@"&path=" stringByAppendingString:[after substringFromIndex:1]];
            return [@"prefs:root=MAC_LOCK_SCREEN" stringByAppendingString:after];
        }
        return [@"prefs:root=MAC_LOCK_SCREEN" stringByAppendingString:tail];
    }
    if ([MSBDDesktopPageRowIDs() containsObject:plain]) return [@"prefs:root=MAC_DESKTOP" stringByAppendingString:tail];
    if ([MSBDOptimizePerformancePageRowIDs() containsObject:plain]) return [@"prefs:root=MAC_OPTIMIZE_PERFORMANCE" stringByAppendingString:tail];
    NSString *apple = MSBDApplePageRowLink(plain, major);
    if (apple) return apple;
    if (![MSBDWindowsPageRowIDs() containsObject:plain]) return link;
    return [@"prefs:root=MAC_WINDOWS" stringByAppendingString:tail];
}
// 1.9.5: the Desktop page's Displays group became the Displays page (MAC_DISPLAYS, under Web Apps), whose row is there only while a display is
// connected. A link to the page, or an older one to the group or a row of it (the Display menu's, a search result): with the row there, that page.
// Without it no list has the row, so the link goes through the Desktop page, which opens the Displays page itself (MSBRootListController.m
// handleURL): what to connect, and the displays it remembers. `there`: a display is connected (pure, for the Mac test). Asked twice, the same answer.
static inline NSArray<NSString *> *MSBDDisplaysPageNames(void) {   // (the page as a whole: no row to go to)
    return @[@"MAC_DISPLAYS", @"DISPLAYS_GROUP", @"Displays"];
}
static inline NSArray<NSString *> *MSBDDisplaysPageRowIDs(void) {
    return @[@"DISPLAY_SETTINGS", @"Display Settings", @"DISPLAY_MORE_SPACE", @"EXTEND_DISPLAY_15", @"EXTEND_FULLSCREEN_15", @"EXTEND_SIZE_15", @"EXTEND_ARRANGEMENT_15"];
}
static inline NSString *MSBDDisplaysLink(NSString *link, BOOL there) {
    if (![link isKindOfClass:[NSString class]]) return link;
    NSString *page = nil;
    for (NSString *p in @[@"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DESKTOP"]) if ([link hasPrefix:p]) page = p;
    if (!page) return link;
    NSString *tail = [link substringFromIndex:page.length], *frag = nil, *path = nil;
    NSRange h = [tail rangeOfString:@"#"];
    if (h.location == NSNotFound) h = [tail rangeOfString:@"%23"];
    if (h.location != NSNotFound) { frag = [tail substringFromIndex:NSMaxRange(h)]; tail = [tail substringToIndex:h.location]; }
    if ([tail hasPrefix:@"&path="]) path = [tail substringFromIndex:6];
    else if (tail.length) return link;   // (another page whose name merely starts the same, or something we do not know)
    NSString *(^plain)(NSString *) = ^NSString *(NSString *s) { return s.stringByRemovingPercentEncoding ?: s; };
    NSString *first = path.length ? plain([path componentsSeparatedByString:@"/"].firstObject) : nil;
    BOOL own = [page hasSuffix:@"MAC_DISPLAYS"], byPath = first && ([MSBDDisplaysPageNames() containsObject:first] || [MSBDDisplaysPageRowIDs() containsObject:first]);
    NSString *row = frag.length ? plain(frag) : nil;
    BOOL byRow = row && ([MSBDDisplaysPageNames() containsObject:row] || [MSBDDisplaysPageRowIDs() containsObject:row]);
    if (!own && !byPath && !(byRow && !first)) return link;   // (the Desktop page's own)
    if (!row && byPath) row = first;
    if (row && [MSBDDisplaysPageNames() containsObject:row]) row = nil;
    if (row) row = [@"#" stringByAppendingString:[row stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] ?: row];
    return [NSString stringWithFormat:@"%@%@", there ? @"prefs:root=MAC_DISPLAYS" : @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS", row ?: @""];
}
static inline NSString *MSBDSettingsLinkMoved(NSString *link) {
    return MSBDDisplaysLink(MSBDSettingsLinkMovedOn(link, (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion), MSBDDisplayThere());
}
// A link into one of our pages as the SwiftUI root needs it: prefs:root=MAC_STATUS_BAR[&path=X][#Y] -> prefs:root=General&path=
// MSBD_PL_MacStatusBarPrefs[/X][#Y] (DOCK_MAGNIFICATION likewise); our Keyboard and Pointer pages, the sidebar's MAC_KEYBOARD and MAC_POINTER rows on
// 15-17, are rows of the same identifiers in our group at the top of General there (macsettings/MacSettings.x): prefs:root=MAC_KEYBOARD[...] ->
// prefs:root=General&path=MAC_KEYBOARD[...]; Windows & Multitasking (MAC_WINDOWS) and Desktop (MAC_DESKTOP, 1.7.5) likewise. Any other link, or one
// with something else after the page, as it is. (The moved window, desktop, Lock Screen, Optimize Performance and Apple-page rows first, on every
// version: MSBDSettingsLinkMoved.)
static inline NSString *MSBDSettingsLinkForRoot(NSString *link, BOOL swiftUI) {
    link = MSBDSettingsLinkMoved(link);
    if (!swiftUI || ![link isKindOfClass:[NSString class]] || ![link hasPrefix:@"prefs:root="]) return link;
    NSString *rest = [link substringFromIndex:11], *page = nil, *pl = nil;
    for (NSArray<NSString *> *m in @[@[@"MAC_STATUS_BAR", @"MSBD_PL_MacStatusBarPrefs"], @[@"DOCK_MAGNIFICATION", @"MSBD_PL_DockMagnificationPrefs"],
                                     @[@"MAC_KEYBOARD", @"MAC_KEYBOARD"], @[@"MAC_POINTER", @"MAC_POINTER"], @[@"MAC_WINDOWS", @"MAC_WINDOWS"],
                                     @[@"MAC_DESKTOP", @"MAC_DESKTOP"], @[@"MAC_OPTIMIZE_PERFORMANCE", @"MAC_OPTIMIZE_PERFORMANCE"],
                                     @[@"MAC_LOCK_SCREEN", @"MAC_LOCK_SCREEN"], @[@"MAC_DISPLAYS", @"MAC_DISPLAYS"]])
        if ([rest hasPrefix:m[0]]) { page = m[0]; pl = m[1]; }
    if (!pl) return link;
    NSString *tail = [rest substringFromIndex:page.length], *frag = @"", *path = nil;
    NSRange h = [tail rangeOfString:@"#"];
    if (h.location == NSNotFound) h = [tail rangeOfString:@"%23"];   // (a row after the page, encoded or not)
    if (h.location != NSNotFound) { frag = [tail substringFromIndex:h.location]; tail = [tail substringToIndex:h.location]; }
    if ([tail hasPrefix:@"&path="]) path = [tail substringFromIndex:6];
    else if (tail.length) return link;   // (another page whose name merely starts the same, or something we do not know)
    return [NSString stringWithFormat:@"prefs:root=General&path=%@%@%@", pl, path.length ? [@"/" stringByAppendingString:path] : @"", frag];
}
// Settings' root list is SwiftUI here: as Settings recorded it on this build; not recorded, iPadOS 18+ with PreferencesUI loaded in this process (one
// of its classes there) and no PSUIPrefsListController in it.
static inline BOOL MSBDSettingsRootSwiftUI(void) {
    int v = MSBDSettingsRootVerdict();
    if (v >= 0) return v == 1;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 18 || !objc_getClass("PUILocationServicesListController")) return NO;
    return objc_getClass("PSUIPrefsListController") == Nil;
}
static inline NSString *MSBDSettingsLink(NSString *link) { return MSBDSettingsLinkForRoot(link, MSBDSettingsRootSwiftUI()); }
// SpringBoard opening Settings on a page of ours for the user -- the welcome alert's Take Me There, the crash notice's and the other notices' Open
// Settings, Choose Engine, Edit Go Menu… (statusbar/StatusBar.x, DMOpenStatusBarSettings) -- follows Open Apps as Windows like every other launch, on
// every iPadOS version and engine (KT, 28 Oct 2026): Settings as a window when it is on (its window comes forward when it has one), full screen when
// it is off. iPadOS 18 (SwiftUI root): Settings' own link to the page (MSBDPageLink). 15-17: the page request (our row in Settings' main list), which
// Settings reads when it becomes active; asked before Settings is opened, except on Stage Manager full screen, where it is asked once the window is
// full screen so that the page is laid out at that size. (Until 1.6.0~rc3 the 15-17 request always opened Settings full screen; only the link way
// followed Open Apps as Windows, since 26 Sep.)
typedef NS_ENUM(int, MSBDPageOpen) {
    MSBDPageOpenLinkAsWindow = 0,     // (18) Settings launched by the link as a window, then the link again once it is in front
    MSBDPageOpenLinkFullScreen,       // (18) Settings full screen, then the link
    MSBDPageOpenAskAsWindow,          // (15-17) the request, then Settings as a window
    MSBDPageOpenAskFullScreen,        // (15-17) the request, then Settings full screen (a window of it goes full screen as its green does it)
    MSBDPageOpenFullScreenThenAsk,    // (15-17, Stage Manager) Settings full screen in its stage, then the request
};
static inline MSBDPageOpen MSBDPageOpenFor(BOOL swiftUIRoot, BOOL windowed, BOOL smEngine) {
    if (swiftUIRoot) return windowed ? MSBDPageOpenLinkAsWindow : MSBDPageOpenLinkFullScreen;
    if (windowed) return MSBDPageOpenAskAsWindow;
    return smEngine ? MSBDPageOpenFullScreenThenAsk : MSBDPageOpenAskFullScreen;
}
static inline BOOL MSBDPageOpenIsWindow(MSBDPageOpen way) { return way == MSBDPageOpenLinkAsWindow || way == MSBDPageOpenAskAsWindow; }
// How SpringBoard opens an arbitrary Settings link (DMOpenSettingsLinkAs: Web Apps' Add to Dock / App / Add links, Downloads From..., Finder's
// row, and iPadOS 18's MSBDPageOpenLink*):
// - With Open Apps as Windows on and Stage Manager as the engine, SpringBoard's workspace open request opens Settings in its Stage Manager window
//   and hands over the URL payload in one step (warm in front, warm beside another window or in another stage, or cold with no scene yet); a
//   second send 4.5 s later tore down an already-presented sheet on iPadOS 18's SwiftUI root.
// - With Open Apps as Windows on and a third-party window engine (Aerial, Zetsu, MilkyWay), an already-running window takes one send; a cold
//   launch sends the link once to make the window and once more as soon as the window is up.
// - With Open Apps as Windows off on Stage Manager, Settings is zoomed full screen in its stage first (unless already full screen in front and
//   settled) and the link is sent once the zoom settles, matching MSBDPageOpenFullScreenThenAsk.
typedef NS_ENUM(int, MSBDSettingsLinkAct) {
    MSBDSettingsLinkOpenNow = 0,
    MSBDSettingsLinkLaunchWindowAndWait,
    MSBDSettingsLinkLaunchFullScreenAndWait,
    MSBDSettingsLinkFullScreenThenOpen,
    MSBDSettingsLinkWait,
};
static inline MSBDSettingsLinkAct MSBDSettingsLinkAction(BOOL windowed, BOOL smEngine, BOOL frontApp, BOOL smFullScreen, BOOL engineWindowReady, int attempt) {
    if (windowed) {
        if (smEngine || frontApp || engineWindowReady || attempt >= 30) return MSBDSettingsLinkOpenNow;
        return attempt == 0 ? MSBDSettingsLinkLaunchWindowAndWait : MSBDSettingsLinkWait;
    }
    if (smEngine) {
        if (smFullScreen || attempt >= 30) return MSBDSettingsLinkOpenNow;
        return attempt == 0 ? MSBDSettingsLinkFullScreenThenOpen : MSBDSettingsLinkWait;
    }
    if (frontApp || attempt >= 30) return MSBDSettingsLinkOpenNow;
    return attempt == 0 ? MSBDSettingsLinkLaunchFullScreenAndWait : MSBDSettingsLinkWait;
}
// The page opener's places as Settings' links (iPadOS 18; MSBDSettingsLink puts them in General): 0 the Status Bar page, 1 its Go Menu > Apps
// picker, 2 the Window Engine picker on the Windows & Multitasking page, 3 that page itself (Enable Windowing).
static inline NSString *MSBDPageLink(uint32_t target) {
    return target == 1 ? @"prefs:root=MAC_STATUS_BAR&path=GO_APPS" : target == 2 ? @"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE"
         : target == 3 ? @"prefs:root=MAC_WINDOWS" : target == 4 ? @"prefs:root=MAC_OPTIMIZE_PERFORMANCE"
         : target == 5 ? @"prefs:root=MAC_LOCK_SCREEN" : @"prefs:root=MAC_STATUS_BAR";
}
// Where the window settings are, for notices that name the page (Enable Windowing): Settings > Windows & Multitasking (its row in the sidebar), on
// iPadOS 18 under General while our group is there (brief 428: in the sidebar as Settings last showed it -- a build with the sidebar held records
// "not in it" --; not recorded, Settings not opened since the install: in the sidebar, where they go in this version, 708).
static inline NSString *MSBDWindowsSettingsPathFor(BOOL swiftUIRoot, BOOL inSidebar) {
    return swiftUIRoot && !inSidebar ? TX(@"Settings > General > Windows & Multitasking") : TX(@"Settings > Windows & Multitasking");
}
static inline NSString *MSBDWindowsSettingsPath(void) {
    BOOL swiftUI = MSBDSettingsRootSwiftUI();
    int in = swiftUI ? MSBDSettingsSidebarRowsVerdict() : 0;
    return MSBDWindowsSettingsPathFor(swiftUI, in == 1 || (in == -1 && MSBD_SIDEBAR18_SHIPPED));
}
// Where the Window Engine picker is, for notices that name it: on that page.
static inline NSString *MSBDWindowEngineSettingsPath(void) {
    return [MSBDWindowsSettingsPath() stringByAppendingString:TX(@" > Window Engine")];
}
