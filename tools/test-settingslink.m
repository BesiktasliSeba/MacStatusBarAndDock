// Mac test of the links into our Settings pages for iPadOS 18's SwiftUI root (common/SettingsRoot.h MSBDSettingsLinkForRoot), and of how SpringBoard
// opens Settings on our pages (MSBDPageOpenFor: a window exactly when Open Apps as Windows is on; MSBDPageLink).
#import <Foundation/Foundation.h>
#include "../common/SettingsRoot.h"
static int fails = 0, checks = 0;
static void Expect(NSString *link, BOOL swiftUI, NSString *want) {
    NSString *got = MSBDSettingsLinkForRoot(link, swiftUI);
    checks++;
    if (!(got == want || [got isEqualToString:want])) { fails++; printf("FAIL %s (swiftUI %d): got %s, want %s\n", link.UTF8String, swiftUI, got.UTF8String, want.UTF8String); }
}
// 305: a link moved by MSBDSettingsLinkMovedOn on iPadOS <major> (the Apple-page rows' place depends on it), then for the root that version has
static void ExpectOn(NSString *link, long major, NSString *want) {
    NSString *got = MSBDSettingsLinkForRoot(MSBDSettingsLinkMovedOn(link, major), major >= 18);
    checks++;
    if (!(got == want || [got isEqualToString:want])) { fails++; printf("FAIL %s (iPadOS %ld): got %s, want %s\n", link.UTF8String, major, got.UTF8String, want.UTF8String); }
}
int main(void) {
    @autoreleasepool {
        // 15-17 (or not recorded): every link as it is
        Expect(@"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS", NO, @"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS");
        Expect(@"prefs:root=MAC_STATUS_BAR", NO, @"prefs:root=MAC_STATUS_BAR");
        // 18: our two pages through General
        Expect(@"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS", YES, @"prefs:root=General&path=MSBD_PL_DockMagnificationPrefs/DOWNLOADS");
        Expect(@"prefs:root=DOCK_MAGNIFICATION&path=FINDER", YES, @"prefs:root=General&path=MSBD_PL_DockMagnificationPrefs/FINDER");
        Expect(@"prefs:root=DOCK_MAGNIFICATION", YES, @"prefs:root=General&path=MSBD_PL_DockMagnificationPrefs");
        Expect(@"prefs:root=MAC_STATUS_BAR", YES, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs");
        Expect(@"prefs:root=MAC_STATUS_BAR#Show%20Seconds", YES, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs#Show%20Seconds");
        Expect(@"prefs:root=MAC_STATUS_BAR%23Show%20Seconds", YES, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs%23Show%20Seconds");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=GO_APPS#x", YES, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/GO_APPS#x");
        // our Keyboard and Pointer pages (the sidebar's rows on 15-17; rows of the same identifiers at the top of General on 18)
        Expect(@"prefs:root=MAC_KEYBOARD", NO, @"prefs:root=MAC_KEYBOARD");
        Expect(@"prefs:root=MAC_POINTER", NO, @"prefs:root=MAC_POINTER");
        Expect(@"prefs:root=MAC_KEYBOARD", YES, @"prefs:root=General&path=MAC_KEYBOARD");
        Expect(@"prefs:root=MAC_POINTER", YES, @"prefs:root=General&path=MAC_POINTER");
        Expect(@"prefs:root=MAC_POINTER#Pointer%20Style", YES, @"prefs:root=General&path=MAC_POINTER#Pointer%20Style");
        Expect(@"prefs:root=MAC_KEYBOARD%23Tab%20Key%20Toggles%20Mute", YES, @"prefs:root=General&path=MAC_KEYBOARD%23Tab%20Key%20Toggles%20Mute");
        Expect(@"prefs:root=MAC_POINTER&path=X", YES, @"prefs:root=General&path=MAC_POINTER/X");
        Expect(@"prefs:root=MAC_KEYBOARDS", YES, @"prefs:root=MAC_KEYBOARDS");
        Expect(@"prefs:root=MAC_POINTER_STYLE", YES, @"prefs:root=MAC_POINTER_STYLE");
        // 1.6.0: the window rows moved to the Windows & Multitasking page (MAC_WINDOWS): old links to them on the Status Bar page go there, on every version
        Expect(@"prefs:root=MAC_STATUS_BAR&path=WINDOW_ENGINE", NO, @"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE");
        Expect(@"prefs:root=MAC_STATUS_BAR#Mac%20Switcher", NO, @"prefs:root=MAC_WINDOWS#Mac%20Switcher");
        Expect(@"prefs:root=MAC_STATUS_BAR%23Enable%20Windowing", NO, @"prefs:root=MAC_WINDOWS%23Enable%20Windowing");
        Expect(@"prefs:root=MAC_STATUS_BAR#Windows%20Behind%20Full-Screen%20Apps", NO, @"prefs:root=MAC_WINDOWS#Windows%20Behind%20Full-Screen%20Apps");
        Expect(@"prefs:root=MAC_STATUS_BAR#Show%20Seconds", NO, @"prefs:root=MAC_STATUS_BAR#Show%20Seconds");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=GO_APPS", NO, @"prefs:root=MAC_STATUS_BAR&path=GO_APPS");
        Expect(@"prefs:root=MAC_WINDOWS", NO, @"prefs:root=MAC_WINDOWS");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=WINDOW_ENGINE", YES, @"prefs:root=General&path=MAC_WINDOWS/WINDOW_ENGINE");
        Expect(@"prefs:root=MAC_STATUS_BAR#Turn%20Off%20Traffic%20Lights", YES, @"prefs:root=General&path=MAC_WINDOWS#Turn%20Off%20Traffic%20Lights");
        Expect(@"prefs:root=MAC_STATUS_BAR%23Hide%20Multitasking%20Dots", YES, @"prefs:root=General&path=MAC_WINDOWS%23Hide%20Multitasking%20Dots");
        Expect(@"prefs:root=MAC_WINDOWS", YES, @"prefs:root=General&path=MAC_WINDOWS");
        Expect(@"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE", YES, @"prefs:root=General&path=MAC_WINDOWS/WINDOW_ENGINE");
        Expect(@"prefs:root=MAC_WINDOWSX", YES, @"prefs:root=MAC_WINDOWSX");
        Expect(@"prefs:root=MAC_STATUS_BAR#Show%20Seconds", YES, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs#Show%20Seconds");
        // 1.7.5: the desktop's rows moved to the Desktop page (MAC_DESKTOP): old links to them on the Status Bar page go there, on every version
        Expect(@"prefs:root=MAC_STATUS_BAR#Show%20Desktop%20Icons", NO, @"prefs:root=MAC_DESKTOP#Show%20Desktop%20Icons");
        Expect(@"prefs:root=MAC_STATUS_BAR%23Hide%20Desktop%20Icon%20Names", NO, @"prefs:root=MAC_DESKTOP%23Hide%20Desktop%20Icon%20Names");
        Expect(@"prefs:root=MAC_STATUS_BAR#DESKTOP_ICONS", NO, @"prefs:root=MAC_DESKTOP#DESKTOP_ICONS");
        Expect(@"prefs:root=MAC_STATUS_BAR#DESKTOP_HIDE_NAMES", NO, @"prefs:root=MAC_DESKTOP#DESKTOP_HIDE_NAMES");
        // 305 (1.9.0.1): Finder followed them (its group, Finder and Keep Folders on Top)
        Expect(@"prefs:root=MAC_STATUS_BAR#Finder", NO, @"prefs:root=MAC_DESKTOP#Finder");
        Expect(@"prefs:root=MAC_STATUS_BAR#FINDER", NO, @"prefs:root=MAC_DESKTOP#FINDER");
        Expect(@"prefs:root=MAC_STATUS_BAR#Keep%20Folders%20on%20Top", NO, @"prefs:root=MAC_DESKTOP#Keep%20Folders%20on%20Top");
        Expect(@"prefs:root=MAC_STATUS_BAR%23FINDER_FOLDERS_ON_TOP", YES, @"prefs:root=General&path=MAC_DESKTOP%23FINDER_FOLDERS_ON_TOP");
        // 305: Diagnostics, Report a Problem and Activity Monitor to Optimize Performance; a path below Recent Crash Reports too
        Expect(@"prefs:root=MAC_STATUS_BAR#Crash%20Reporter", NO, @"prefs:root=MAC_OPTIMIZE_PERFORMANCE#Crash%20Reporter");
        Expect(@"prefs:root=MAC_STATUS_BAR#CRASH_REPORTER_DAEMONS", NO, @"prefs:root=MAC_OPTIMIZE_PERFORMANCE#CRASH_REPORTER_DAEMONS");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=RECENT_CRASH_REPORTS", NO, @"prefs:root=MAC_OPTIMIZE_PERFORMANCE&path=RECENT_CRASH_REPORTS");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=RECENT_CRASH_REPORTS", YES, @"prefs:root=General&path=MAC_OPTIMIZE_PERFORMANCE/RECENT_CRASH_REPORTS");
        Expect(@"prefs:root=MAC_STATUS_BAR#REPORT_PROBLEM", NO, @"prefs:root=MAC_OPTIMIZE_PERFORMANCE#REPORT_PROBLEM");
        Expect(@"prefs:root=MAC_STATUS_BAR#Report%20a%20Problem%E2%80%A6", NO, @"prefs:root=MAC_OPTIMIZE_PERFORMANCE#Report%20a%20Problem%E2%80%A6");
        Expect(@"prefs:root=MAC_STATUS_BAR%23ACTMON_LIBRARY", YES, @"prefs:root=General&path=MAC_OPTIMIZE_PERFORMANCE%23ACTMON_LIBRARY");
        // 305: Esc Ends Typing in Windows and Mix Audio Between Apps to Windows & Multitasking
        Expect(@"prefs:root=MAC_STATUS_BAR#Esc%20Ends%20Typing%20in%20Windows", NO, @"prefs:root=MAC_WINDOWS#Esc%20Ends%20Typing%20in%20Windows");
        Expect(@"prefs:root=MAC_STATUS_BAR#Mix%20Audio%20Between%20Apps", YES, @"prefs:root=General&path=MAC_WINDOWS#Mix%20Audio%20Between%20Apps");
        // ... what stays on the Status Bar page stays (the Keyboard button, Show Mute Icon, Spotlight's Tweak Settings Pages by its identifier)
        Expect(@"prefs:root=MAC_STATUS_BAR#SHOW_MUTE_ICON", NO, @"prefs:root=MAC_STATUS_BAR#SHOW_MUTE_ICON");
        Expect(@"prefs:root=MAC_STATUS_BAR#Keyboard%20Button%20in%20Status%20Bar", NO, @"prefs:root=MAC_STATUS_BAR#Keyboard%20Button%20in%20Status%20Bar");
        Expect(@"prefs:root=MAC_STATUS_BAR#SPOTLIGHT_TWEAK_SETTINGS", NO, @"prefs:root=MAC_STATUS_BAR#SPOTLIGHT_TWEAK_SETTINGS");
        // 305: App Menus with the Home Screen rows (Apple's Home Screen page on 15/16, our Dock page on 17/18), the Apple Apps rows on Apple's pages
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Force%20Quit%20in%20App%20Menus", 15, @"prefs:root=HOME_SCREEN_DOCK#MSBD_FORCE_QUIT_MENU");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR%23Haptic%20Touch%20Menus", 16, @"prefs:root=HOME_SCREEN_DOCK#MSBD_HAPTIC_MENUS");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR&path=Haptic%20Touch%20Menus", 17, @"prefs:root=DOCK_MAGNIFICATION#MSBD_HAPTIC_MENUS");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Add%20App%20to%20Folder%20in%20App%20Menus", 18, @"prefs:root=General&path=MSBD_PL_DockMagnificationPrefs#MSBD_ADD_TO_FOLDER_MENU");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#App%20Menus", 16, @"prefs:root=HOME_SCREEN_DOCK#MSBD_APP_MENUS_GROUP");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Updates%20Tab%20in%20App%20Store", 15, @"prefs:root=STORE#MSBD_APPSTORE_UPDATES_TAB");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Updates%20Tab%20in%20App%20Store", 17, @"prefs:root=General#MSBD_APPSTORE_UPDATES_TAB");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Updates%20Tab%20in%20App%20Store", 18, @"prefs:root=General#MSBD_APPSTORE_UPDATES_TAB");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Hide%20Large%20Titles", 16, @"prefs:root=DISPLAY#MSBD_HIDE_LARGE_TITLES");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Hide%20Large%20Titles", 18, @"prefs:root=DISPLAY#MSBD_HIDE_LARGE_TITLES");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Search%20Field%20in%20Settings", 15, @"prefs:root=General#MSBD_SIDEBAR_SEARCH");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#SEARCH_TWEAK_SETTINGS", 17, @"prefs:root=General#SEARCH_TWEAK_SETTINGS");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Include%20Tweak%20Settings", 16, @"prefs:root=General#SEARCH_TWEAK_SETTINGS");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Show%20Seconds", 17, @"prefs:root=MAC_STATUS_BAR#Show%20Seconds");
        ExpectOn(@"prefs:root=MAC_STATUS_BAR#Show%20Seconds", 18, @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs#Show%20Seconds");
        Expect(@"prefs:root=MAC_DESKTOP", NO, @"prefs:root=MAC_DESKTOP");
        Expect(@"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE", NO, @"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE");
        Expect(@"prefs:root=MAC_STATUS_BAR#Show%20Desktop%20Icons", YES, @"prefs:root=General&path=MAC_DESKTOP#Show%20Desktop%20Icons");
        Expect(@"prefs:root=MAC_STATUS_BAR%23DESKTOP_HIDE_NAMES", YES, @"prefs:root=General&path=MAC_DESKTOP%23DESKTOP_HIDE_NAMES");
        Expect(@"prefs:root=MAC_DESKTOP", YES, @"prefs:root=General&path=MAC_DESKTOP");
        Expect(@"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE", YES, @"prefs:root=General&path=MAC_DESKTOP#DESKTOP_ICON_SIZE");
        Expect(@"prefs:root=MAC_DESKTOPS", YES, @"prefs:root=MAC_DESKTOPS");
        // 1.8.9.5: the Lock Screen rows moved to the Mac Lock Screen page (MAC_LOCK_SCREEN): old links to them on Status Bar go there, on every version
        Expect(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN", NO, @"prefs:root=MAC_LOCK_SCREEN");
        Expect(@"prefs:root=MAC_STATUS_BAR#Lock%20Screen", NO, @"prefs:root=MAC_LOCK_SCREEN#Lock%20Screen");
        Expect(@"prefs:root=MAC_STATUS_BAR#Lock%20Screen", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN#Lock%20Screen");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN/MLS_CLOCK", NO, @"prefs:root=MAC_LOCK_SCREEN&path=MLS_CLOCK");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN#MLS_CARDS", NO, @"prefs:root=MAC_LOCK_SCREEN#MLS_CARDS");
        Expect(@"prefs:root=MAC_STATUS_BAR#Hide%20Status%20Bar%20on%20Lock%20Screen", NO, @"prefs:root=MAC_LOCK_SCREEN#Hide%20Status%20Bar%20on%20Lock%20Screen");
        Expect(@"prefs:root=MAC_STATUS_BAR%23Skip%20Lock%20Screen%20After%20Respring", NO, @"prefs:root=MAC_LOCK_SCREEN%23Skip%20Lock%20Screen%20After%20Respring");
        Expect(@"prefs:root=MAC_LOCK_SCREEN", NO, @"prefs:root=MAC_LOCK_SCREEN");
        Expect(@"prefs:root=MAC_LOCK_SCREEN#MLS_CARDS", NO, @"prefs:root=MAC_LOCK_SCREEN#MLS_CARDS");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN");
        Expect(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN/MLS_CLOCK", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN/MLS_CLOCK");
        Expect(@"prefs:root=MAC_STATUS_BAR#Hide%20Status%20Bar%20on%20Lock%20Screen", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN#Hide%20Status%20Bar%20on%20Lock%20Screen");
        Expect(@"prefs:root=MAC_LOCK_SCREEN", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN");
        Expect(@"prefs:root=MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR", YES, @"prefs:root=General&path=MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR");
        Expect(@"prefs:root=MAC_LOCK_SCREENS", YES, @"prefs:root=MAC_LOCK_SCREENS");
        // 18: anything else as it is
        Expect(@"prefs:root=General&path=About", YES, @"prefs:root=General&path=About");
        Expect(@"prefs:root=MAC_STATUS_BAR_OTHER", YES, @"prefs:root=MAC_STATUS_BAR_OTHER");
        Expect(@"prefs:root=DOCK_MAGNIFICATIONX&path=A", YES, @"prefs:root=DOCK_MAGNIFICATIONX&path=A");
        Expect(@"prefs:root=MAC_STATUS_BAR&other=1", YES, @"prefs:root=MAC_STATUS_BAR&other=1");
        Expect(@"https://example.com", YES, @"https://example.com");
        Expect(nil, YES, nil);
        // Our pages opened from SpringBoard (Take Me There, the notices, Choose Engine, Edit Go Menu…): Settings follows Open Apps as Windows on every
        // iPadOS version and engine (KT 28 Oct 2026; 1.6.0~rc3 opened them full screen on 15-17 whatever the setting) -- a window exactly when it is on
        for (int root = 0; root < 2; root++) for (int windowed = 0; windowed < 2; windowed++) for (int sm = 0; sm < 2; sm++) {
            MSBDPageOpen way = MSBDPageOpenFor(root, windowed, sm);
            BOOL link = way == MSBDPageOpenLinkAsWindow || way == MSBDPageOpenLinkFullScreen;
            checks++;
            if (MSBDPageOpenIsWindow(way) != (BOOL)windowed || link != (BOOL)root || (way == MSBDPageOpenFullScreenThenAsk) != (!root && !windowed && sm)) {
                fails++; printf("FAIL page open (SwiftUI root %d, Open Apps as Windows %d, Stage Manager %d): way %d\n", root, windowed, sm, way);
            }
        }
        // ... and the page opener's places as Settings' links on 18, through General
        NSArray *places = @[@"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs", @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/GO_APPS",
                            @"prefs:root=General&path=MAC_WINDOWS/WINDOW_ENGINE", @"prefs:root=General&path=MAC_WINDOWS",
                            @"prefs:root=General&path=MAC_OPTIMIZE_PERFORMANCE", @"prefs:root=General&path=MAC_LOCK_SCREEN"];
        for (uint32_t target = 0; target < places.count; target++) Expect(MSBDPageLink(target), YES, places[target]);
        Expect(MSBDPageLink(2), NO, @"prefs:root=MAC_WINDOWS&path=WINDOW_ENGINE");
        Expect(MSBDPageLink(5), NO, @"prefs:root=MAC_LOCK_SCREEN");
        // MSBDSettingsLinkAction: how SpringBoard sends an arbitrary Settings link across window modes and engines
        for (int front = 0; front < 2; front++) for (int full = 0; full < 2; full++) for (int win = 0; win < 2; win++) {
            checks++;
            if (MSBDSettingsLinkAction(YES, YES, front, full, win, 0) != MSBDSettingsLinkOpenNow) {
                fails++; printf("FAIL Stage Manager windowed link must open in one step (front %d full %d win %d)\n", front, full, win);
            }
        }
        // Third-party window engine (smEngine == NO, windowed == YES): warm window opens once at attempt 0; cold launches at attempt 0, waits until window ready or attempt 30
        checks++; if (MSBDSettingsLinkAction(YES, NO, NO, NO, YES, 0) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL warm third-party window must open once at attempt 0\n"); }
        checks++; if (MSBDSettingsLinkAction(YES, NO, YES, NO, NO, 0) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL front Settings must open once at attempt 0\n"); }
        checks++; if (MSBDSettingsLinkAction(YES, NO, NO, NO, NO, 0) != MSBDSettingsLinkLaunchWindowAndWait) { fails++; printf("FAIL cold third-party window must launch and wait at attempt 0\n"); }
        checks++; if (MSBDSettingsLinkAction(YES, NO, NO, NO, NO, 5) != MSBDSettingsLinkWait) { fails++; printf("FAIL third-party window not ready at attempt 5 must wait\n"); }
        checks++; if (MSBDSettingsLinkAction(YES, NO, NO, NO, YES, 5) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL third-party window ready at attempt 5 must open now\n"); }
        checks++; if (MSBDSettingsLinkAction(YES, NO, NO, NO, NO, 30) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL third-party window timeout at attempt 30 must open now\n"); }
        // Stage Manager with Open Apps as Windows off (windowed == NO, smEngine == YES): full screen settled opens once; otherwise zooms full screen then opens (ignoring frontApp window tile)
        checks++; if (MSBDSettingsLinkAction(NO, YES, YES, NO, NO, 0) != MSBDSettingsLinkFullScreenThenOpen) { fails++; printf("FAIL Stage Manager window tile with frontApp YES must still zoom full screen first\n"); }
        checks++; if (MSBDSettingsLinkAction(NO, YES, NO, NO, NO, 0) != MSBDSettingsLinkFullScreenThenOpen) { fails++; printf("FAIL Stage Manager cold full-screen link must zoom full screen then open\n"); }
        checks++; if (MSBDSettingsLinkAction(NO, YES, NO, YES, NO, 0) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL Stage Manager already full screen and settled must open immediately\n"); }
        // Non-Stage-Manager with Open Apps as Windows off (windowed == NO, smEngine == NO)
        checks++; if (MSBDSettingsLinkAction(NO, NO, NO, NO, YES, 0) != MSBDSettingsLinkLaunchFullScreenAndWait) { fails++; printf("FAIL non-SM full-screen link with Settings not front must open full screen and wait\n"); }
        checks++; if (MSBDSettingsLinkAction(NO, NO, NO, NO, NO, 4) != MSBDSettingsLinkWait) { fails++; printf("FAIL non-SM full-screen link waiting for front at attempt 4\n"); }
        checks++; if (MSBDSettingsLinkAction(NO, NO, YES, NO, NO, 4) != MSBDSettingsLinkOpenNow) { fails++; printf("FAIL non-SM full-screen link once front at attempt 4 must open now\n"); }
    }
    @autoreleasepool {   // (1.9.5) Settings > Displays: its own row while a display is connected, else by way of the Desktop page; old links and search results too
        NSArray<NSArray<NSString *> *> *cases = @[
            @[@"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS"],
            @[@"prefs:root=MAC_DESKTOP#DISPLAY_SETTINGS", @"prefs:root=MAC_DISPLAYS#DISPLAY_SETTINGS", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS#DISPLAY_SETTINGS"],
            @[@"prefs:root=MAC_DESKTOP#DISPLAYS_GROUP", @"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS"],
            @[@"prefs:root=MAC_DESKTOP#MAC_DISPLAYS", @"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS"],
            @[@"prefs:root=MAC_DESKTOP#EXTEND_DISPLAY_15", @"prefs:root=MAC_DISPLAYS#EXTEND_DISPLAY_15", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS#EXTEND_DISPLAY_15"],
            @[@"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS", @"prefs:root=MAC_DISPLAYS", @"prefs:root=MAC_DESKTOP&path=MAC_DISPLAYS"],
            @[@"prefs:root=MAC_DESKTOP", @"prefs:root=MAC_DESKTOP", @"prefs:root=MAC_DESKTOP"],
            @[@"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE", @"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE", @"prefs:root=MAC_DESKTOP#DESKTOP_ICON_SIZE"],
            @[@"prefs:root=MAC_STATUS_BAR#Displays", @"prefs:root=MAC_STATUS_BAR#Displays", @"prefs:root=MAC_STATUS_BAR#Displays"] ];
        for (NSArray<NSString *> *c in cases) for (int there = 1; there >= 0; there--) {
            NSString *got = MSBDDisplaysLink(c[0], there), *want = c[there ? 1 : 2];
            checks++; if (![got isEqualToString:want]) { fails++; printf("FAIL displays: %s with%s a display -> %s, not %s\n", c[0].UTF8String, there ? "" : "out", got.UTF8String, want.UTF8String); }
            checks++; if (![MSBDDisplaysLink(got, there) isEqualToString:got]) { fails++; printf("FAIL displays: %s asked twice changes again\n", got.UTF8String); }
        }
    }
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
