// DockMagnificationSettings — a "Dock" row in Settings' own main list, right above Accessibility, so it
// looks like a built-in setting instead of hiding in the Tweaks folder.
//
// Loaded only into the Settings app. The usual PreferenceLoader entry would be moved into the Tweaks folder by
// Shuffle (it rebuilds the whole main list), so the row is added here instead, AFTER the list has been built:
// whenever the main list appears or reloads, insert our row in front of Accessibility unless it is already there.
// The page itself is the DockMagnificationPrefs bundle; it is loaded here so its class exists when the row is tapped.
//
// The list's own row identifiers (found by dumping it on the device): ... HOME_SCREEN_DOCK, ACCESSIBILITY, Wallpaper ...

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <dlfcn.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../../common/LineSwitch.h"
#import "../../common/MacDockActive.h"
#pragma clang diagnostic pop
#import "../../common/NativeEmbed.h"
#import "../../common/OtherTweaks.h"
#import "../../common/AppleWords.h"   // (the Home Screen page's name on an iPad that is not in English)
#import "../../common/General18Group.h"
#import "../../common/MainListRows.h"   // (where the row goes, from the main list read once -- never the row Settings fills in on its own queue: 1.7.9)
#include <stdatomic.h>

#define kRowID       @"DOCK_MAGNIFICATION"
#define kStatusBarRowID @"MAC_STATUS_BAR"
#define kWindowsRowID   @"MAC_WINDOWS"   // (1.6.0: Windows & Multitasking, right after Status Bar: StatusBarSettingsRow.x)
#define kDesktopRowID   @"MAC_DESKTOP"   // (1.7.5: Desktop, right after Status Bar, before Windows & Multitasking: StatusBarSettingsRow.x)
#define kBundlePath  @"/var/jb/Library/PreferenceBundles/DockMagnificationPrefs.bundle"
#define kPSLinkListCell 2
#define kPSLinkCell  1

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
+ (instancetype)groupSpecifierWithID:(NSString *)identifier;
- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)value forKey:(NSString *)key;
@property (nonatomic, retain) NSString *identifier;
@property (nonatomic, retain) NSString *name;
- (void)setValues:(NSArray *)values titles:(NSArray *)titles;
@end

@interface PSListController : UIViewController
- (NSArray *)specifiers;
- (void)reloadSpecifierID:(NSString *)identifier;
- (void)insertSpecifier:(PSSpecifier *)specifier atIndex:(NSInteger)index animated:(BOOL)animated;
- (void)removeSpecifier:(PSSpecifier *)specifier animated:(BOOL)animated;
@end

static NSBundle *PrefsBundle(void) {
    static NSBundle *bundle = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        bundle = [NSBundle bundleWithPath:kBundlePath];
        [bundle load];
    });
    return bundle;
}

// Where our rows go: right below General, in General's own block -- General, Status Bar, Dock, Control Center. Found by the rows' identifiers
// (ControlCenter, General), never by a fixed index, since other tweaks (Shuffle, PreferenceLoader) change the list. The Dock row goes right after the
// Status Bar row when that is already there (both rows insert themselves, in whichever order); without Control Center and General, before Accessibility.
// No known row found (an iPadOS whose main list we have not seen: iPadOS 17 tester, 2026-09-26, got no rows at all, so not even Enable Anyway):
// the rows go near the top instead -- the start of the list's second block, below the Apple account -- so they always show, on any version.
// (The rules: common/MainListRows.h MSBDMLAnchor / MSBDMLTop, shared with the Status Bar row and tested on the Mac.)


// Like Bluetooth's "On", the row shows whether its line (MacDock in Choicy / iCleaner Pro, the switch at the top of its page) is on -- redrawn when
// the switch or Choicy changes it (2026-09-25).
@interface DMDockRowValue : NSObject
@end
@implementation DMDockRowValue
- (id)msbdLineValue:(id)specifier { return MSBDLineRuns(@"MacDock") ? TX(@"On") : TX(@"Off"); }
@end
static DMDockRowValue *gRowValue;
static __weak PSListController *gRowList;   // (the list our row is in: Settings' main list; on iPadOS 18 General's page)
static NSString *gRowID = kRowID;           // (our row's identifier there: on iPadOS 18 PreferenceLoader's, kPLRowID -- common/General18Group.h)
static void RefreshRowValue(void) {
    PSListController *l = gRowList;
    SEL r = NSSelectorFromString(@"reloadSpecifierID:");
    if (!l || ![l respondsToSelector:r]) return;
    if (MSBDMLIndexOf(MSBDMLIdentifiers(l, [l specifiers]), gRowID, NO) != NSNotFound) ((void (*)(id, SEL, id))objc_msgSend)(l, r, gRowID);
}
static void WatchRowValue(PSListController *list) {
    gRowList = list;
    static int t1 = 0, t2 = 0, t3 = 0;
    if (t1) return;
    void (^h)(int) = ^(int t) {
        RefreshRowValue();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ RefreshRowValue(); });   // (iCleaner Pro: the helper renames a moment later)
    };
    notify_register_dispatch("com.opa334.choicyprefs/ReloadPrefs", &t1, dispatch_get_main_queue(), h);
    notify_register_dispatch("com.besiktasliseba.lines.apply", &t2, dispatch_get_main_queue(), h);
    notify_register_dispatch(MSBD_UNTESTED_CHANGED, &t3, dispatch_get_main_queue(), h);   // ("Enable Anyway", "Turn Back On")
}

static PSSpecifier *MakeRow(Class detail, NSString *ident) {
    if (!gRowValue) gRowValue = [DMDockRowValue new];
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Dock") target:gRowValue set:NULL get:@selector(msbdLineValue:)
                                                      detail:detail cell:kPSLinkListCell edit:nil];
    row.identifier = ident;
    [row setProperty:ident forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = [UIImage imageNamed:@"icon" inBundle:PrefsBundle() compatibleWithTraitCollection:nil];
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
static void InsertRow(PSListController *list) {
    NSArray *specs = [list specifiers];
    WatchRowValue(list);
    // (the rows' identifiers read once, never the Apple Account row Settings is filling in on its own queue right after a reload -- reading every
    //  row then crashed Settings, 17.5.1: common/MainListRows.h)
    NSArray *ids = MSBDMLIdentifiers(list, specs);
    if (MSBDMLIndexOf(ids, kRowID, NO) != NSNotFound) return;   // already there
    // (after Windows & Multitasking when it is there, else Desktop, else Status Bar: the order is Status Bar, Desktop, Windows & Multitasking, Dock)
    BOOL windows = MSBDMLIndexOf(ids, kWindowsRowID, NO) != NSNotFound, desktop = MSBDMLIndexOf(ids, kDesktopRowID, NO) != NSNotFound;
    NSInteger anchor = MSBDMLAnchor(ids, nil, windows ? kWindowsRowID : desktop ? kDesktopRowID : kStatusBarRowID);
    BOOL newOS = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17;   // (15/16: exactly as before)
    if (anchor == NSNotFound && newOS) anchor = MSBDMLTop(MSBDMLCellTypes(list, specs));   // (only ever the main list: this runs from PSUIPrefsListController alone)
    Class detail = PrefsBundle() ? NSClassFromString(@"DMRootListController") : Nil;   // the class only exists once the bundle is loaded
    if (anchor == NSNotFound || !PrefsBundle() || !detail) return;         // not the main list, or the page is missing

    PSSpecifier *row = MakeRow(detail, kRowID);
    if (!MSBDMLInsertRow(list, row, anchor, @"MAC_SETTINGS_ACCESSIBILITY_GROUP")) return;
    if (newOS) {   // (the same page listed with the other tweaks by the postinst on 17+: hidden while our own row is there -- found by its id, or by our
        // bundle as it was listed before it had one; never another tweak's entry of the same name)
        NSArray *now = [[list specifiers] copy], *nowIDs = MSBDMLIdentifiers(list, now);
        for (NSUInteger i = 0; i < now.count; i++) {
            PSSpecifier *sp = now[i];
            NSString *ident = [nowIDs[i] isKindOfClass:[NSString class]] ? nowIDs[i] : nil;
            if ([ident isEqualToString:kRowID] || !MSBDMLReadable(list, sp)) continue;   // (ours; or the row Settings is filling in: never read)
            BOOL ours = [ident isEqualToString:@"MSBD_PL_DockMagnificationPrefs"];
            if (!ours && [[sp name] isEqualToString:@"Dock"]) { id b = [sp propertyForKey:@"bundle"] ?: [sp propertyForKey:@"lazy-bundle"]; ours = [b isKindOfClass:[NSString class]] && [(NSString *)b containsString:@"DockMagnificationPrefs"]; }
            if (ours) MSBDMLRemoveRow(list, sp);
        }
    }
}

// ===== Home Screen & Dock, while MacDock is active (2026-09-25) ===================================================================================
// Apple's page keeps its Home Screen options; its two Dock switches ("Show App Library in Dock", "Show Suggested and Recent Apps in Dock") move to
// our Dock page (Apple's own App Library switch, live, and our Number of Recent Apps, which keeps Apple's recents switch in step), and the page and
// its sidebar row are called "Home Screen" (iPadOS 15: "Home Screen & Dock"; iPadOS 16's "Home Screen & Multitasking" keeps its name). MacDock off:
// Apple's page exactly as it is.
static NSArray *DMHomeScreenHidden(UIViewController *list) {
    if (![NSStringFromClass([list class]) isEqualToString:@"DBSHomeScreenPadListController"] || !MSBDMacDockActive()) return nil;
    return @[@"SHOW_APP_LIBRARY", @"ALLOW_RECENTS", @"MULTITASKING_DOCK"];   // (the rows first, then their group)
}
// Its name without the Dock (common/AppleWords.h): by its English end, or on iPadOS 15 in another language Apple's own word for the Home Screen, from
// the page's own table. nil: it stays as it is.
static NSString *DMHomeScreenName(NSString *shown) {
    static NSString *home; static NSInteger major;
    if (!major) {
        major = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
        if (major == 15) home = [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/Settings/DisplayAndBrightnessSettings.framework"] localizedStringForKey:@"HOME_SCREEN" value:@"" table:@"HomeScreenBase"];
        if ([home isEqualToString:@"HOME_SCREEN"]) home = nil;   // (no such row in the table)
    }
    return MSBDAWHomeScreenName(shown, major, home);
}
static void DMRenameHomeScreenRow(PSListController *list) {
    if (!MSBDMacDockActive()) return;
    PSSpecifier *sp = MSBDMLRowFor(list, [list specifiers], @"HOME_SCREEN_DOCK", NO);   // (the main list read once, never the row Settings fills in: MainListRows.h)
    NSString *name = sp ? DMHomeScreenName([sp valueForKey:@"name"]) : nil;
    if (!name) return;   // (iPadOS 16's name has no Dock in it)
    [sp setValue:name forKey:@"name"];
    SEL r = NSSelectorFromString(@"reloadSpecifier:");
    if ([list respondsToSelector:r]) ((void (*)(id, SEL, id))objc_msgSend)(list, r, sp);
}
%hook PSListController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    NSArray *h = DMHomeScreenHidden((UIViewController *)self);
    if (h.count) {
        MSNEHideRows((UIViewController *)self, h);
        NSString *t = DMHomeScreenName(self.title);
        if (t) self.title = t;
    }
}
- (void)reloadSpecifiers {
    %orig;
    NSArray *h = DMHomeScreenHidden((UIViewController *)self);
    if (h.count) MSNEHideRows((UIViewController *)self, h);
}
%end

static void DMRowURLLog(NSString *line) {
#if DEBUG
    FILE *f = fopen("/tmp/msbd-settings.log", "a");
    if (f) { fprintf(f, "[dockrow] %s\n", line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
%hook PSUIPrefsListController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    InsertRow((PSListController *)self);
    DMRenameHomeScreenRow((PSListController *)self);
}
// 1.8.9.15 (GitHub #27): when the list had no rows yet at -viewWillAppear: (no place for ours: common/MainListRows.h MSBDMLTop), it goes in here.
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    InsertRow((PSListController *)self);
}
// A link into our page (prefs:root=DOCK_MAGNIFICATION[&path=...], e.g. "Downloads From..." in the Dock's Downloads panel): when Settings is started
// by the link itself, the link looks for our row before the list has first appeared, so before the row is in it -- and landed on General. The
// row is put in the moment it is asked for.
- (id)specifierForID:(NSString *)identifier {
    static BOOL inserting = NO;
    id r = %orig;
    if (!r && !inserting && [identifier isEqualToString:kRowID]) {   // (asked for our row before it was put in: put it in now)
        inserting = YES;
        InsertRow((PSListController *)self);
        inserting = NO;
        r = %orig;
        DMRowURLLog([NSString stringWithFormat:@"specifierForID: %@ was missing -> %@", identifier, r ? @"put in" : @"still missing"]);
    }
    return r;
}
- (void)reloadSpecifiers {
    %orig;
    InsertRow((PSListController *)self);
    DMRenameHomeScreenRow((PSListController *)self);
}
%end

// ===== Our Home Screen switches on Apple's Home Screen page (2026-09-25) ==========================================================================
// Apple's page (Home Screen & Dock on iPadOS 15, called "Home Screen" while MacDock is active; Home Screen & Multitasking on iPadOS 16) gets one
// group of our switches, right after Apple's own Home Screen section (Use Large App Icons), before Newly Downloaded Apps -- whether MacDock is
// active or not. Each row is there only while the part that does the work runs:
//   Swipe Up Does Not Open App Library, Swipe Down Opens App Library,  the Dock part (MacDock line, SpringBoard)       applied at once
//   Swipe Past Last Page Opens App Library (1.7.8, off unless switched on)
//   Show Page Dots, Show App Names                                     MacPageDots / MacIconLabels (MacStatusBar line)  after a respring
// The stored keys are the ones the parts read (unchanged): page dots and app names store "hidden" (key enabled), so their rows show the opposite.
// The rows are put into Apple's list at the moment the page hands out a new list (its -specifiers), before any table sees it, found by the rows'
// identifiers, never by a fixed index; a list that is not mutable, or has them already, is left alone. They read and write through their own small
// target object, so nothing of Apple's page controller is called.
// 305 (1.9.0.1, KT 17 Dec: the Status Bar page keeps only status bar things): the App Menus group -- Haptic Touch Menus, Force Quit in App Menus, App
// Size in App Menus, Folder Apps in Folder Menus, Add App to Folder in App Menus, the menus of the Home Screen's icons -- moved from the Status Bar
// page to right after this group, with the same keys and defaults: on Apple's page on 15/16, on our Dock page on 17/18 (+msbdAppMenusSpecifiersFor
// OwnPage). Its parts are MacStatusBar's (SpringBoard), so it is there while MacStatusBar runs, whether MacDock does or not.
#define kHSGroupID @"MSBD_HOME_SCREEN_GROUP"
#define kAMGroupID @"MSBD_APP_MENUS_GROUP"
#define kPSGroupCell 0
#define kPSSwitchCell 6

static NSArray *DMHSSpecifiers(void);   // (below: the group's rows)
@interface DMHomeScreenRows : NSObject
@end
@implementation DMHomeScreenRows
static BOOL DMHSStored(PSSpecifier *sp) {
    NSString *domain = [sp propertyForKey:@"defaults"], *key = [sp propertyForKey:@"key"];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]]) return NO;
    BOOL value = [[sp propertyForKey:@"default"] boolValue];
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)key, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) {   // (a 0/1 number too, as an earlier Settings build stored it and the parts accept it: PageDots.x, IconLabels.x)
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) value = CFBooleanGetValue(v);
        else if (CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); value = n != 0; }
        CFRelease(v);
    }
    return value;
}
- (id)msbdHSValue:(PSSpecifier *)sp {
    BOOL stored = DMHSStored(sp);
    return @([[sp propertyForKey:@"msbInvert"] boolValue] ? !stored : stored);
}
// iPadOS 17+: Apple's Home Screen page is a SwiftUI page (HomeScreenSettings.bundle, "Home Screen & App Library": its principal class hosts a
// SwiftUI list -- 17.5.1, read from its binary), with no list of rows another bundle can add to, so the group of DBSHomeScreenPadListController
// (15/16, below) has nowhere to go. Our Dock page then shows the same group, the same rows and keys, after its App Library group, called "Home
// Screen" (DMRootListController asks for it here, so the rows and their target stay in one place). 15/16: nil (the group is on Apple's page).
static BOOL DMHSOwnPageOS(void) {
    static int swiftUIPage = -1;
    // (iPadOS 17+ with Apple's SwiftUI page there; never from whether DBSHomeScreenPadListController is loaded yet -- its bundle loads lazily, so a
    //  "not there" cached before Apple's page was opened showed the group twice on a version that has both, logic test F2)
    if (swiftUIPage < 0) swiftUIPage = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17
                                       && [[NSFileManager defaultManager] fileExistsAtPath:@"/System/Library/PreferenceBundles/HomeScreenSettings.bundle"] ? 1 : 0;
    return swiftUIPage == 1;
}
static NSArray *DMAppMenusSpecifiers(void);   // (below: App Menus, 305)
+ (NSArray *)msbdHomeScreenSpecifiersForOwnPage {
    if (!DMHSOwnPageOS()) return nil;
    NSArray *rows = DMHSSpecifiers();
    if (rows.count < 2) return nil;
    [(PSSpecifier *)rows.firstObject setName:TX(@"Home Screen")];
    // (one sentence more on our page: the App Library's own options -- Newly Downloaded Apps, Show in App Library -- stay on Apple's page, 1.7.8)
    NSString *f = [rows.firstObject propertyForKey:@"footerText"];
    NSString *apple = TX(@"The App Library's own options are in Settings > Home Screen & App Library.");
    [(PSSpecifier *)rows.firstObject setProperty:([f isKindOfClass:[NSString class]] && f.length ? [NSString stringWithFormat:@"%@%@%@", f, TX(@" "), apple] : apple) forKey:@"footerText"];
    return rows;
}
// ... and App Menus (305) the same way, after it: on our Dock page also while MacDock is off (DMRootListController puts it in after the rows below
// its switch are hidden: these are MacStatusBar's). 15/16: nil (the group is on Apple's page, after the Home Screen group).
+ (NSArray *)msbdAppMenusSpecifiersForOwnPage {
    return DMHSOwnPageOS() ? DMAppMenusSpecifiers() : nil;
}
// Haptic Touch Menus (a choice, Mac or Stock: a text stored) read and written as the Status Bar page did (PSListController's own preference
// reading: the stored text, else the default).
- (id)msbdAMValue:(PSSpecifier *)sp {
    NSString *domain = [sp propertyForKey:@"defaults"], *key = [sp propertyForKey:@"key"];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]]) return [sp propertyForKey:@"default"];
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id v = (__bridge_transfer id)CFPreferencesCopyValue((__bridge CFStringRef)key, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return [v isKindOfClass:[NSString class]] ? v : [sp propertyForKey:@"default"];
}
- (void)msbdAMSet:(id)value specifier:(PSSpecifier *)sp {
    NSString *domain = [sp propertyForKey:@"defaults"], *key = [sp propertyForKey:@"key"], *note = [sp propertyForKey:@"PostNotification"];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]] || ![value isKindOfClass:[NSString class]]) return;
    CFPreferencesSetValue((__bridge CFStringRef)key, (__bridge CFStringRef)value, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([note isKindOfClass:[NSString class]]) notify_post(note.UTF8String);
}
- (void)msbdHSSet:(id)value specifier:(PSSpecifier *)sp {
    NSString *domain = [sp propertyForKey:@"defaults"], *key = [sp propertyForKey:@"key"], *note = [sp propertyForKey:@"PostNotification"];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]] || ![value respondsToSelector:@selector(boolValue)]) return;
    BOOL stored = [[sp propertyForKey:@"msbInvert"] boolValue] ? ![value boolValue] : [value boolValue];
    MSBDNoteSwitch(domain, key, [[sp propertyForKey:@"msbInvert"] boolValue] ? nil : TXENGLISH(sp, [sp valueForKey:@"name"]), DMHSStored(sp), stored);   // (crash guard: LineSwitch.h; an inverted row's title would say the opposite)
    CFPreferencesSetValue((__bridge CFStringRef)key, stored ? kCFBooleanTrue : kCFBooleanFalse, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([note isKindOfClass:[NSString class]]) notify_post(note.UTF8String);
}
@end
static DMHomeScreenRows *gHSTarget;

static PSSpecifier *DMHSSwitch(NSString *label, NSString *ident, NSString *domain, NSString *key, BOOL def, BOOL invert, NSString *note) {
    PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:TX(label) target:gHSTarget set:@selector(msbdHSSet:specifier:) get:@selector(msbdHSValue:) detail:Nil cell:kPSSwitchCell edit:Nil];
    s.identifier = ident;
    [s setProperty:ident forKey:@"id"];
    [s setProperty:domain forKey:@"defaults"];
    [s setProperty:key forKey:@"key"];
    [s setProperty:@(def) forKey:@"default"];
    if (invert) [s setProperty:@YES forKey:@"msbInvert"];
    [s setProperty:note forKey:@"PostNotification"];
    TXKEEPNAME(s, label);
    return s;
}
static NSArray *DMHSSpecifiers(void) {
    BOOL dock = MSBDMacDockActive(), bar = MSBDMacStatusBarActive();
    if (!dock && !bar) return nil;
    Class specClass = NSClassFromString(@"PSSpecifier");
    if (!specClass || ![specClass respondsToSelector:@selector(groupSpecifierWithID:)]) return nil;
    if (!gHSTarget) gHSTarget = [DMHomeScreenRows new];
    NSMutableArray *out = [NSMutableArray array];
    PSSpecifier *g = [specClass groupSpecifierWithID:kHSGroupID];
    if (!g) return nil;
    NSMutableString *f = [NSMutableString string];
    if (dock) [f appendString:TX(@"Swipe down opens the App Library while the status bar shows its Spotlight button, and Spotlight otherwise. "
                                @"Without Swipe Past Last Page, the Home Screen's pages end at the last one; the App Library opens from its icon in the Dock.")];   // (Dock.x)
    if (bar) {   // (another tweak already hiding them: ours steps aside, OtherTweaks.h, so the switch would do nothing -- say who does it)
        [f appendString:f.length ? TX(@" Page dots and app names change after a respring.") : TX(@"Page dots and app names change after a respring.")];
        NSString *dots = MSBDOtherTweakDoing(kMSBDDupPageDots, NO), *names = MSBDOtherTweakDoing(kMSBDDupIconLabels, NO);
        if (dots) [f appendFormat:TX(@" %@ is hiding the page dots."), dots];
        if (names) [f appendFormat:TX(@" %@ is hiding the app names."), names];
    }
    if (f.length) [g setProperty:f forKey:@"footerText"];
    [out addObject:g];
    if (dock) {
        [out addObject:DMHSSwitch(TXN(@"Swipe Up Does Not Open App Library"), @"MSBD_BLOCK_SWIPE_UP", @"com.besiktasliseba.dockmagnification", @"blockSwipeUpLibrary", YES, NO, @"com.besiktasliseba.dockmagnification/prefsChanged")];
        [out addObject:DMHSSwitch(TXN(@"Swipe Down Opens App Library"), @"MSBD_SWIPE_DOWN_LIBRARY", @"com.besiktasliseba.macspotlightreplace", @"enabled", YES, NO, @"com.besiktasliseba.dockmagnification/prefsChanged")];
        // (KT, 1.7.8: iPadOS's own swipe past the last page into the App Library, off unless switched on -- Dock.x DMTrailingPages)
        [out addObject:DMHSSwitch(TXN(@"Swipe Past Last Page Opens App Library"), @"MSBD_LAST_PAGE_LIBRARY", @"com.besiktasliseba.dockmagnification", @"lastPageOpensLibrary", NO, NO, @"com.besiktasliseba.dockmagnification/prefsChanged")];
    }
    if (bar) {
        [out addObject:DMHSSwitch(TXN(@"Show Page Dots"), @"MSBD_SHOW_PAGE_DOTS", @"com.besiktasliseba.macpagedots", @"enabled", NO, YES, @"com.besiktasliseba.macpagedots/prefsChanged")];
        [out addObject:DMHSSwitch(TXN(@"Show App Names"), @"MSBD_SHOW_APP_NAMES", @"com.besiktasliseba.maciconlabels", @"enabled", NO, YES, @"com.besiktasliseba.maciconlabels/prefsChanged")];
    }
    return out;
}
// App Menus (305): the Status Bar page's group of 1.9.0, row for row -- the same labels, keys, defaults and notifications -- with identifiers of its
// own now (1.9.0's were the labels; common/SettingsRoot.h MSBDApplePageRowLink takes old links to these).
static PSSpecifier *DMAMChoice(NSString *label, NSString *ident, NSString *domain, NSString *key, NSString *def, NSArray *values, NSArray *titles, NSString *note, NSString *message) {
    PSSpecifier *s = [NSClassFromString(@"PSSpecifier") preferenceSpecifierNamed:label target:gHSTarget set:@selector(msbdAMSet:specifier:) get:@selector(msbdAMValue:)
                                                                            detail:NSClassFromString(@"PSListItemsController") cell:kPSLinkListCell edit:Nil];
    if (!s || ![s respondsToSelector:@selector(setValues:titles:)]) return nil;
    s.identifier = ident;
    [s setProperty:ident forKey:@"id"];
    [s setProperty:domain forKey:@"defaults"];
    [s setProperty:key forKey:@"key"];
    [s setProperty:def forKey:@"default"];
    [s setProperty:note forKey:@"PostNotification"];
    [s setProperty:message forKey:@"staticTextMessage"];
    [s setValues:values titles:titles];
    return s;
}
static NSArray *DMAppMenusSpecifiers(void) {
    if (!MSBDMacStatusBarActive()) return nil;
    Class specClass = NSClassFromString(@"PSSpecifier");
    if (!specClass || ![specClass respondsToSelector:@selector(groupSpecifierWithID:)]) return nil;
    if (!gHSTarget) gHSTarget = [DMHomeScreenRows new];
    PSSpecifier *g = [specClass groupSpecifierWithID:kAMGroupID];
    PSSpecifier *style = DMAMChoice(TX(@"Haptic Touch Menus"), @"MSBD_HAPTIC_MENUS", @"com.besiktasliseba.macstatusbar", @"contextMenuStyle", @"mac", @[@"mac", @"stock"], @[TX(@"Mac"), TX(@"Stock")],
        @"com.besiktasliseba.macstatusbar/prefsChanged",
        TX(@"Mac: Menus look like a Mac’s, with slimmer rows and smaller text and symbols. They adapt to how you use the iPad: with a trackpad or mouse connected, such as the Magic Keyboard, rows are compact like on a Mac; with your finger they stay easy to tap. Stock: The standard iPadOS menus. Applies to the next menu you open."));
    if (!g || !style) return nil;
    g.name = TX(@"App Menus");
    return @[g, style,
             DMHSSwitch(TXN(@"Force Quit in App Menus"), @"MSBD_FORCE_QUIT_MENU", @"com.besiktasliseba.forcequitmenu", @"enabled", YES, NO, @"com.besiktasliseba.forcequitmenu/prefsChanged"),
             DMHSSwitch(TXN(@"App Size in App Menus"), @"MSBD_APP_SIZE_MENU", @"com.besiktasliseba.macappsizemenu", @"enabled", YES, NO, @"com.besiktasliseba.macappsizemenu/prefsChanged"),
             DMHSSwitch(TXN(@"Folder Apps in Folder Menus"), @"MSBD_FOLDER_APPS_MENU", @"com.besiktasliseba.macfoldermenu", @"enabled", YES, NO, @"com.besiktasliseba.macfoldermenu/prefsChanged"),
             DMHSSwitch(TXN(@"Add App to Folder in App Menus"), @"MSBD_ADD_TO_FOLDER_MENU", @"com.besiktasliseba.macaddtofolder", @"enabled", YES, NO, @"com.besiktasliseba.macaddtofolder/prefsChanged")];
}
static long long DMHSCellType(id sp) {
    SEL c = NSSelectorFromString(@"cellType");
    return [sp respondsToSelector:c] ? ((long long (*)(id, SEL))objc_msgSend)(sp, c) : -1;
}
// Where the group goes: in front of Newly Downloaded Apps; without it, in front of the group after Apple's Home Screen section; else at the end.
static NSUInteger DMHSIndex(NSArray *specs) {
    NSUInteger layout = NSNotFound;
    for (NSUInteger i = 0; i < specs.count; i++) {
        id ident = [specs[i] respondsToSelector:@selector(identifier)] ? [specs[i] identifier] : nil;
        if (![ident isKindOfClass:[NSString class]]) continue;
        if ([ident isEqualToString:@"APP_DOWNLOADS_GO_TO"]) return i;
        if ([ident isEqualToString:@"LARGE_ICON_LAYOUT_GROUP"]) layout = i;
    }
    if (layout != NSNotFound) for (NSUInteger i = layout + 1; i < specs.count; i++) if (DMHSCellType(specs[i]) == kPSGroupCell) return i;
    return specs.count;
}

%group HomeScreenRows
%hook DBSHomeScreenPadListController
- (NSMutableArray *)specifiers {
    NSMutableArray *specs = %orig;
    if (![specs isKindOfClass:[NSMutableArray class]]) return specs;
    static const void *kHSDoneKey = &kHSDoneKey;   // (a marker on the list itself: each new list gets the rows once)
    if (objc_getAssociatedObject(specs, kHSDoneKey)) return specs;
    objc_setAssociatedObject(specs, kHSDoneKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
        for (id sp in specs) if ([[sp identifier] isEqual:kHSGroupID] || [[sp identifier] isEqual:kAMGroupID]) return specs;   // already there
        NSArray *rows = DMHSSpecifiers(), *menus = DMAppMenusSpecifiers();   // (the Home Screen group, then App Menus right after it, 305)
        NSMutableArray *ours = [NSMutableArray array];
        if (rows.count > 1) [ours addObjectsFromArray:rows];
        if (menus.count > 1) [ours addObjectsFromArray:menus];
        if (ours.count) [specs insertObjects:ours atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(DMHSIndex(specs), ours.count)]];
    } @catch (NSException *e) {}
    return specs;
}
%end
%end

// ---- iPadOS 18: the row in our group at the top of General, after Status Bar (common/General18Group.h) ----
// With PreferenceLoader's identifier (its entry at the end of General goes while our row is there, so prefs:root=General&path=MSBD_PL_DockMagnification
// Prefs reaches our row as it reached the entry), the line's On / Off as on 15-17, and the page from our bundle.
#define kPLRowID @"MSBD_PL_DockMagnificationPrefs"
// (brief 428: while our rows are in Settings' sidebar -- statusbar/macstatusbarsettings/SidebarRows18.x, by dlsym: MacStatusBarSettings loads
//  with Settings too -- the row is there instead, handed over below; General keeps neither ours nor PreferenceLoader's entry)
static BOOL InSidebar18(void) {
    static BOOL (*active)(void);
    if (!active) active = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDSidebar18Active");
    return active && active();
}
static void InsertRow18(PSListController *page) {
    gRowID = kPLRowID;
    WatchRowValue(page);
    if (InSidebar18()) { MSBDG18RemoveOurs(page, @[kPLRowID]); MSBDG18RemoveListed(page, kPLRowID, @"DockMagnificationPrefs"); return; }
    if (MSBDG18Has(page, kPLRowID)) { MSBDG18RemoveListed(page, kPLRowID, @"DockMagnificationPrefs"); return; }   // (ours in; PreferenceLoader's entry out)
    Class detail = PrefsBundle() ? NSClassFromString(@"DMRootListController") : Nil;
    if (detail) MSBDG18PutInPlaceOf(page, MakeRow(detail, kPLRowID), @[@"MSBD_PL_MacStatusBarPrefs", kDesktopRowID, kWindowsRowID], kPLRowID, @"DockMagnificationPrefs");   // (after Status Bar, Desktop and Windows & Multitasking, else first)
}
%group General18
%hook PSGGeneralController
- (id)specifiers {
    id specs = %orig;
    if (![specs isKindOfClass:[NSArray class]]) return specs;
    BOOL ours = NO, listed = NO;   // (ours there and PreferenceLoader's gone: nothing to do -- read from the list handed out, never asked again here)
    for (id sp in specs) if ([MSBDG18Ident(sp) isEqualToString:kPLRowID]) { if (MSBDG18IsOurs(sp)) ours = YES; else listed = YES; }
    if (InSidebar18()) gRowList = (PSListController *)self;   // (kept: General gets our row back if the sidebar turns out not as expected)
    if (InSidebar18() ? !ours && !listed : ours && !listed) return specs;   // (in the sidebar: nothing of ours left in General)
    // (once the list is handed out, on the next turn of the main loop; asked for again and again while it is built: one try a second at most)
    static const void *kTriedKey = &kTriedKey;
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    NSNumber *tried = objc_getAssociatedObject(self, kTriedKey);
    if (tried && now - tried.doubleValue < 1.0) return specs;
    objc_setAssociatedObject(self, kTriedKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak PSListController *weakSelf = (PSListController *)self;
    dispatch_async(dispatch_get_main_queue(), ^{ PSListController *l = weakSelf; if (l) InsertRow18(l); });
    return specs;
}
%end
%end
static void General18TryInit(void) {
    static BOOL done = NO;
    if (done || !MSBDG18Root()) return;
    Class c = objc_getClass("PSGGeneralController");
    if (!c) return;
    done = YES;
    if (MSBDG18PageOK(c)) %init(General18);
}
// (brief 428) The Dock row handed to Settings' sidebar (SidebarRows18.x), after every library is in (the main queue's first turn); the row's On /
// Off follows the line there as in General (WatchRowValue's notifications, RefreshRowValue). Where our rows move between the sidebar and General
// while General is open (the sidebar not as expected after all), General gets ours again or loses them.
static void Sidebar18Hand(void) {
    static BOOL handed = NO;   // (once: the first turn, or before it when the sidebar is laid out already, 0478)
    if (handed) return;
    handed = YES;
    void (*provide)(NSString *, NSArray *(^)(void)) = (void (*)(NSString *, NSArray *(^)(void)))dlsym(RTLD_DEFAULT, "MSBDSidebar18Provide");
    if (!provide || !MSBDG18Root()) return;
    provide(@"dock", ^NSArray *{
        Class detail = PrefsBundle() ? NSClassFromString(@"DMRootListController") : Nil;
        return detail ? @[MakeRow(detail, kPLRowID)] : @[];
    });
    void (*reload)(void) = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDSidebar18Reload");
    if (reload) {   // (the row's On / Off, as WatchRowValue redraws it in a list: the line's switch, Choicy, Enable Anyway)
        static int t1 = 0, t2 = 0, t3 = 0;
        void (^h)(int) = ^(int t) {
            reload();
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ reload(); });
        };
        notify_register_dispatch("com.opa334.choicyprefs/ReloadPrefs", &t1, dispatch_get_main_queue(), h);
        notify_register_dispatch("com.besiktasliseba.lines.apply", &t2, dispatch_get_main_queue(), h);
        notify_register_dispatch(MSBD_UNTESTED_CHANGED, &t3, dispatch_get_main_queue(), h);
    }
    [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18Changed" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        PSListController *l = gRowList;
        if (l && [NSStringFromClass([l class]) isEqualToString:@"PSGGeneralController"]) InsertRow18(l);
    }];
}
static void General18ImageAdded(const struct mach_header *mh, intptr_t slide) {
    static atomic_int queued = 0;
    int expected = 0;
    if (!objc_getClass("PSGGeneralController") || !atomic_compare_exchange_strong(&queued, &expected, 1)) return;
    dispatch_async(dispatch_get_main_queue(), ^{ General18TryInit(); });
}

// Apple's page class may come with a framework loaded later: the hook goes in as soon as the class exists (never inside the dyld callback itself).
static void DMHSTryInit(void) {
    static BOOL done; if (done) return;
    Class c = NSClassFromString(@"DBSHomeScreenPadListController");
    if (!c || ![c instancesRespondToSelector:@selector(specifiers)]) return;
    done = YES; %init(HomeScreenRows);
}
static void DMHSImageAdded(const struct mach_header *mh, intptr_t slide) {
    static BOOL queued; if (queued || !NSClassFromString(@"DBSHomeScreenPadListController")) return;
    queued = YES; dispatch_async(dispatch_get_main_queue(), ^{ DMHSTryInit(); });
}
%ctor {
    %init;
    DMHSTryInit();
    _dyld_register_func_for_add_image(DMHSImageAdded);
    if (MSBDG18Root()) { General18TryInit(); _dyld_register_func_for_add_image(General18ImageAdded); dispatch_async(dispatch_get_main_queue(), ^{ Sidebar18Hand(); });
        [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18NeedsRows" object:nil queue:nil usingBlock:^(NSNotification *n) { Sidebar18Hand(); }]; }   // (iPadOS 18's SwiftUI root; 15-17: the main list's row above)
}
