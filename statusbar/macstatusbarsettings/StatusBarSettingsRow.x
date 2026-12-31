// MacStatusBarSettings — a "Status Bar" row in Settings' own main list, next to Dock Magnification and above
// Accessibility, so Mac Status Bar's settings look built in instead of hiding in the Tweaks folder.
//
// Loaded only into the Settings app. The usual PreferenceLoader entry would be moved into the Tweaks folder by
// Shuffle (it rebuilds the whole main list), so the row is added here instead, AFTER the list has been built:
// whenever the main list appears or reloads, insert our row unless it is already there. It goes in front of the
// Dock Magnification row when that exists (same trick, same anchor) and otherwise in front of Accessibility, so
// the order is Status Bar, Dock Magnification, Accessibility whichever tweak inserts first.
// The page itself is the MacStatusBarPrefs bundle; it is loaded here so its class exists when the row is tapped.
//
// The list's own row identifiers (found by dumping it on the device): ... HOME_SCREEN_DOCK, ACCESSIBILITY, Wallpaper ...

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <unistd.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../../common/LineSwitch.h"
#pragma clang diagnostic pop
#import "../../common/AppleMultitasking.h"   // (1.6.0: Apple's multitasking settings on the Windows & Multitasking page)
#import <mach-o/dyld.h>
#include <stdatomic.h>
#import <os/lock.h>
#import "../../common/General18Group.h"
#import "../../common/SettingsRoot.h"
#import "../../common/SidebarRows18.h"   // (brief 428: our rows in iPadOS 18's sidebar -- which General links are ours, SidebarRows18.x)
#import "../../common/SidebarScroll.h"   // (a page opened at launch keeps its row on screen in the sidebar)
#import "../../common/OptPerfIcon.h"   // (the Optimize Performance row's icon, 1.8.9.2)
#import "../../common/DisplayPresent.h"   // (the Displays row: is a display connected, 1.9.5)
#import "../../common/WebAppsIcon.h"   // (the Web Apps row's icon, 1.9.0 291e)
#import "../../common/WebAppLinkPlace.h"   // (291f: a Web Apps link's place on the Web Apps page, kept from this request's re-checks)
#import "../../common/MainListRows.h"   // (where the rows go, from the main list read once -- never the row Settings fills in on its own queue: 1.7.9)

#define kRowID        @"MAC_STATUS_BAR"
#define kWindowsRowID @"MAC_WINDOWS"   // (1.6.0: the Windows & Multitasking page, right after Status Bar -- the same bundle, MSBWindowsListController)
#define kDesktopRowID @"MAC_DESKTOP"   // (1.7.5: the Desktop page, right after Status Bar, before Windows & Multitasking -- MSBDesktopListController)
#define kOptPerfRowID @"MAC_OPTIMIZE_PERFORMANCE"   // (1.8.9.2: Optimize Performance & Memory Monitor, directly under Accessibility)
#define kLockScreenRowID @"MAC_LOCK_SCREEN"   // (1.8.9.5: Mac Lock Screen, directly above iPadOS's Home Screen row in the sidebar)
#define kDisplaysRowID @"MAC_DISPLAYS"   // (1.9.5: Displays, directly under Web Apps, there only while a display is connected -- the same bundle, MSBDisplaysController)
#define kWebAppsRowID @"MAC_WEB_APPS"   // (1.9.0, 291e ADD 1: Web Apps, directly under Optimize Performance -- the same bundle, MSBWebAppsController)
#define kDockRowID    @"DOCK_MAGNIFICATION"
#define kBundlePath   @"/var/jb/Library/PreferenceBundles/MacStatusBarPrefs.bundle"
#define kPSLinkListCell 2
#define kPSLinkCell   1
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
@property (nonatomic, retain) NSString *identifier;
@property (nonatomic, retain) NSString *name;
@end

@interface PSListController : UIViewController
- (NSArray *)specifiers;
- (void)reloadSpecifierID:(NSString *)identifier;
- (void)insertSpecifier:(PSSpecifier *)specifier atIndex:(NSInteger)index animated:(BOOL)animated;
- (void)removeSpecifier:(PSSpecifier *)specifier animated:(BOOL)animated;
- (NSIndexPath *)indexPathForSpecifier:(PSSpecifier *)specifier;
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath;
- (void)reloadSpecifiers;
@end

// 1.8.9.7 (17): Apple's main-list rows taken out while our Windows & Multitasking page shows their page (common/AppleMultitaskingTable.h, MSAMPage
// from the main list: Multitasking & Gestures), kept for that page (its title, icon and Apple's own way to its page) and for Settings' search, by
// identifier. Changed on the main thread only, read under the lock (Settings' search may ask from its own queue, as macsettings/SidebarGroups.x).
static NSMutableDictionary<NSString *, id> *gMSAMKept;
static os_unfair_lock gMSAMKeptLock = OS_UNFAIR_LOCK_INIT;
static BOOL gMSAMMainOK = NO;   // (17: the main list's calls and Settings' URL handler are there with their types -- else nothing is taken out of it)
static id MSAMKept(NSString *ident) {   // (any case, as Settings' links and search categories spell it)
    if (![ident isKindOfClass:[NSString class]]) return nil;
    id found = nil;
    os_unfair_lock_lock(&gMSAMKeptLock);
    for (NSString *k in gMSAMKept) if ([k caseInsensitiveCompare:ident] == NSOrderedSame) { found = gMSAMKept[k]; break; }
    os_unfair_lock_unlock(&gMSAMKeptLock);
    return found;
}
static void MSAMKeep(NSString *ident, id row) {
    os_unfair_lock_lock(&gMSAMKeptLock);
    if (!gMSAMKept) gMSAMKept = [NSMutableDictionary dictionary];
    if (row) gMSAMKept[ident] = row; else [gMSAMKept removeObjectForKey:ident];
    os_unfair_lock_unlock(&gMSAMKeptLock);
}
static NSUInteger MSAMKeptDrop(void) {   // (all of them: the number there was)
    os_unfair_lock_lock(&gMSAMKeptLock);
    NSUInteger n = gMSAMKept.count;
    [gMSAMKept removeAllObjects];
    os_unfair_lock_unlock(&gMSAMKeptLock);
    return n;
}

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
// (ControlCenter, General), never by a fixed index, since other tweaks (Shuffle, PreferenceLoader) change the list. Status Bar goes in front of the
// Dock row when that is already there (both rows insert themselves, in whichever order); without Control Center and General, before Accessibility.
// No known row found (an iPadOS whose main list we have not seen: iPadOS 17 tester, 2026-09-26, got no rows at all, so not even Enable Anyway):
// the rows go near the top instead -- the start of the list's second block, below the Apple account -- so they always show, on any version.
// (The rules: common/MainListRows.h MSBDMLAnchor / MSBDMLTop, shared with the Dock row and tested on the Mac.)


// Like Bluetooth's "On", the row shows whether its line (MacStatusBar in Choicy / iCleaner Pro, the switch at the top of its page) is on -- redrawn when
// the switch or Choicy changes it (2026-09-25).
@interface MSBStatusBarRowValue : NSObject
@end
@implementation MSBStatusBarRowValue
- (id)msbdLineValue:(id)specifier { return MSBDLineRuns(@"MacStatusBar") ? TX(@"On") : TX(@"Off"); }
@end
static MSBStatusBarRowValue *gRowValue;
static __weak PSListController *gRowList;   // (the list our row is in: Settings' main list; on iPadOS 18 General's page)
static NSString *gRowID = kRowID;           // (our row's identifier there: on iPadOS 18 PreferenceLoader's, kPLRowID -- common/General18Group.h)
static void MSAMRecheckMain(void);   // (17, 18: Apple's Multitasking & Gestures row back in the main list when our page stops being its place -- below)
void MSBDSidebar18Reload(void);   // (SidebarRows18.x: our rows in iPadOS 18's sidebar, the Status Bar row's On / Off with them)
static void RefreshRowValue(void) {
    if (MSBDG18Root()) MSBDSidebar18Reload();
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
        MSAMRecheckMain();   // (17: Apple's Multitasking & Gestures row back in the main list, or out of it)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ RefreshRowValue(); MSAMRecheckMain(); });   // (iCleaner Pro: the helper renames a moment later)
    };
    notify_register_dispatch("com.opa334.choicyprefs/ReloadPrefs", &t1, dispatch_get_main_queue(), h);
    notify_register_dispatch("com.besiktasliseba.lines.apply", &t2, dispatch_get_main_queue(), h);
    notify_register_dispatch(MSBD_UNTESTED_CHANGED, &t3, dispatch_get_main_queue(), h);   // ("Enable Anyway", "Turn Back On")
}

static PSSpecifier *MakeRow(Class detail, NSString *ident) {
    if (!gRowValue) gRowValue = [MSBStatusBarRowValue new];
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Status Bar") target:gRowValue set:NULL get:@selector(msbdLineValue:)
                                                      detail:detail cell:kPSLinkListCell edit:nil];
    row.identifier = ident;
    [row setProperty:ident forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = [UIImage imageNamed:@"icon" inBundle:PrefsBundle() compatibleWithTraitCollection:nil];
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
// The Windows & Multitasking row (1.6.0, KT: the window settings out of the Status Bar page): between Status Bar and Dock, a plain link to its page.
static PSSpecifier *MakeWindowsRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Windows & Multitasking") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kWindowsRowID;
    [row setProperty:kWindowsRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = [UIImage imageNamed:@"windows" inBundle:PrefsBundle() compatibleWithTraitCollection:nil];
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
// The Desktop row (1.7.5, KT 31 Oct: the desktop's rows out of the Status Bar page): right after Status Bar, a plain link to its page.
static PSSpecifier *MakeDesktopRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Desktop") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kDesktopRowID;
    [row setProperty:kDesktopRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = [UIImage imageNamed:@"desktop" inBundle:PrefsBundle() compatibleWithTraitCollection:nil];
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
// The row's icon: our own drawing (common/OptPerfIcon.h: a graphite tile, a white dial with a red zone and needle; 29 Nov 22:15), at the screen's
// scale, the same in light and dark mode as Apple's tiles.
static UIImage *MakeOptPerfIcon(void) {
    static UIImage *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            MSBDDrawOptPerfIcon(ctx.CGContext, 29.0);
        }];
    });
    return cached;
}
static PSSpecifier *MakeOptPerfRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Optimize Performance") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kOptPerfRowID;
    [row setProperty:kOptPerfRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = MakeOptPerfIcon();
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
static BOOL gOptPerfRowListed = NO;
__attribute__((visibility("default"))) BOOL MSBDOptimizePerformanceRowListed(void) {
    return gOptPerfRowListed;
}
// The Web Apps row (1.9.0, 291e ADD 1; KT 16 Dec ~09:40: "it should go below accessibility or optimize performance"): directly under Optimize
// Performance in Settings' sidebar on 15-17 (common/MainListRows.h MSBDMLWebAppsAnchor), after it in our group in General on 18; a plain link to
// the Web Apps page (MSBWebAppsController, in the bundle only while Web Apps is shipped: held, no row). Its icon: our own drawing in Apple's tile
// style (common/WebAppsIcon.h), the same in light and dark mode.
static UIImage *MakeWebAppsIcon(void) {
    static UIImage *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            MSBDDrawWebAppsIcon(ctx.CGContext, 29.0);
        }];
    });
    return cached;
}
static PSSpecifier *MakeWebAppsRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Web Apps") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kWebAppsRowID;
    TXKEEPNAME(row, @"Web Apps");   // (four English texts have this translation: looked for backwards it was "The web app")
    [row setProperty:kWebAppsRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = MakeWebAppsIcon();
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
static Class WebAppsPage(void) { return PrefsBundle() ? NSClassFromString(@"MSBWebAppsController") : Nil; }   // (Nil: Web Apps held in this build)
static BOOL gWebAppsRowListed = NO;
// Whether the Web Apps row is in Settings' list: where it is, the Status Bar page has no Web Apps row of its own (MSBRootListController.m
// MSBWebAppsRowListed) and sends its Web Apps links here (MSBDOpenWebAppsRow).
__attribute__((visibility("default"))) BOOL MSBDWebAppsRowListed(void) {
#if DEBUG
    if (access("/tmp/msb-nowebrow", F_OK) == 0) return NO;   // (debug: the Status Bar page as if the row were not listed -- its own row to the page)
#endif
    return gWebAppsRowListed;
}
// The Displays row (1.9.5, KT 23 Dec: as the Pointer and Keyboard rows, there only while a display is connected): directly under Web Apps, a plain
// link to its page (MSBDisplaysController). Its icon: Apple's own symbol of two displays, white on flat blue, drawn here; the same in light and dark
// mode as Apple's tiles.
static UIImage *MakeDisplaysIcon(void) {
    static UIImage *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[[UIColor systemBlueColor] resolvedColorWithTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleLight]] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 29, 29) cornerRadius:6.5] fill];
            UIImageSymbolConfiguration *cfg = [[UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold]
                configurationByApplyingConfiguration:[UIImageSymbolConfiguration configurationWithHierarchicalColor:[UIColor whiteColor]]];   // (the screens lighter, as the symbol has them)
            UIImage *glyph = [UIImage systemImageNamed:@"display.2" withConfiguration:cfg];
            if (!(glyph.size.width > 0)) return;
            CGFloat w = 21, h = w * glyph.size.height / glyph.size.width;
            [glyph drawInRect:CGRectMake((29 - w) / 2, (29 - h) / 2, w, h)];
        }];
    });
    return cached;
}
static PSSpecifier *MakeDisplaysRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Displays") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kDisplaysRowID;
    [row setProperty:kDisplaysRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = MakeDisplaysIcon();
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
static Class DisplaysPage(void) { return PrefsBundle() ? NSClassFromString(@"MSBDisplaysController") : Nil; }
// The Mac Lock Screen row (1.8.9.5: directly above iPadOS's Home Screen row in Settings' sidebar on 15-17, our group in General on 18):
// a plain link to its page (MSBMacLockScreenController).
static PSSpecifier *MakeLockScreenRow(Class detail) {
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Lock Screen") target:nil set:NULL get:NULL detail:detail cell:kPSLinkCell edit:nil];
    row.identifier = kLockScreenRowID;
    [row setProperty:kLockScreenRowID forKey:@"id"];
    [row setProperty:@YES forKey:@"hasSelectionStyle"];
    UIImage *icon = [UIImage imageNamed:@"lockscreen" inBundle:PrefsBundle() compatibleWithTraitCollection:nil];
    if (icon) [row setProperty:icon forKey:@"iconImage"];
    return row;
}
static BOOL gLockScreenRowListed = NO;
__attribute__((visibility("default"))) BOOL MSBDLockScreenRowListed(void) {
#if DEBUG
    if (access("/tmp/msb-nolockrow", F_OK) == 0) return NO;   // (debug: the Status Bar page as if the row were not listed -- its link to the page)
#endif
    return gLockScreenRowListed;
}
// Whether the Desktop row is in Settings' list, as the Windows & Multitasking row's below (MSBRootListController.m MSBDesktopRowListed): where it
// is not, the Status Bar page links to the page in its Finder group.
static BOOL gDesktopRowListed = NO;
__attribute__((visibility("default"))) BOOL MSBDDesktopRowListed(void) {
#if DEBUG
    if (access("/tmp/msb-nodeskrow", F_OK) == 0) return NO;   // (debug: the Status Bar page as if the row were not listed -- its link to the page)
#endif
    return gDesktopRowListed;
}
// Whether the Windows & Multitasking row is in Settings' list (15-17: it went into the main list; 18: General's group is in use, so it goes in with
// General's list). The Status Bar page asks (dlsym: MSBRootListController.m MSBWindowsRowListed): where it is not, that page links to the new page.
static BOOL gWindowsRowListed = NO;
__attribute__((visibility("default"))) BOOL MSBDWindowsRowListed(void) {
#if DEBUG
    if (access("/tmp/msb-nowinrow", F_OK) == 0) return NO;   // (debug: the Status Bar page as if the row were not listed -- its link to the page)
#endif
    return gWindowsRowListed;
}
// Apple's row of that identifier in Settings' main list (15-17; nil on 18, whose root list is SwiftUI, or where it is not there) -- or, while it is
// taken out for our Windows & Multitasking page (17, 1.8.9.7), the row kept: that page's row for Apple's Multitasking & Gestures shows its title
// and icon and makes Apple's page from it (common/AppleMultitasking.h MSAMMainListRow / MSAMAppleRowFor, by dlsym).
__attribute__((visibility("default"))) id MSBDMainListRow(NSString *ident) {
    PSListController *l = gRowList;
    if (!l || MSBDG18Root() || ![ident isKindOfClass:[NSString class]] || ![NSStringFromClass([l class]) isEqualToString:@"PSUIPrefsListController"]) return nil;
    return MSBDMLRowFor(l, [l specifiers], ident, NO) ?: MSAMKept(ident);   // (never the row Settings is filling in on its own queue: common/MainListRows.h)
}
static void MSAMRowListedNow(void);   // (Apple's pages that came up before our row was listed: their rows taken out now -- defined below)
static void MSAMHideMainNow(PSListController *list);   // (17: Apple's Multitasking & Gestures row out of the main list while our page shows it -- below)
static void SetWindowsRowListed(void) {
    if (gWindowsRowListed) return;
    gWindowsRowListed = YES;
    MSAMRowListedNow();
}
// Right after Status Bar (15-17's main list), unless it is there already.
static void InsertDesktopRow(PSListController *list) {
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);   // (read once, never the row Settings is filling in: common/MainListRows.h)
    if (MSBDMLIndexOf(ids, kDesktopRowID, NO) != NSNotFound) { gDesktopRowListed = YES; return; }
    NSInteger statusBar = MSBDMLLastIndexOf(ids, kRowID);
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBDesktopListController") : Nil;
    if (statusBar == NSNotFound || !detail) return;
    if (!MSBDMLInsertRow(list, MakeDesktopRow(detail), statusBar + 1, nil)) return;
    gDesktopRowListed = YES;
}
// Right after Desktop (1.7.5), else right after Status Bar (15-17's main list), unless it is there already.
static void InsertWindowsRow(PSListController *list) {
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);   // (read once, never the row Settings is filling in: common/MainListRows.h)
    if (MSBDMLIndexOf(ids, kWindowsRowID, NO) != NSNotFound) { SetWindowsRowListed(); return; }
    NSInteger statusBar = MSBDMLLastIndexOf(ids, kRowID), desktop = MSBDMLLastIndexOf(ids, kDesktopRowID);
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBWindowsListController") : Nil;
    if (statusBar == NSNotFound || !detail) return;
    if (!MSBDMLInsertRow(list, MakeWindowsRow(detail), (desktop != NSNotFound ? desktop : statusBar) + 1, nil)) return;
    SetWindowsRowListed();
}
static void InsertOptPerfRow(PSListController *list) {
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);
    if (MSBDMLIndexOf(ids, kOptPerfRowID, NO) != NSNotFound) { gOptPerfRowListed = YES; return; }
    NSInteger at = MSBDMLOptimizePerformanceAnchor(ids);
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBOptimizePerformanceController") : Nil;
    if (at == NSNotFound || !detail) return;
    if (!MSBDMLInsertRow(list, MakeOptPerfRow(detail), at, nil)) return;
    gOptPerfRowListed = YES;
}
static void InsertWebAppsRow(PSListController *list) {   // (after Optimize Performance's insert, so it goes directly under it)
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);
    if (MSBDMLIndexOf(ids, kWebAppsRowID, NO) != NSNotFound) { gWebAppsRowListed = YES; return; }
    NSInteger at = MSBDMLWebAppsAnchor(ids);
    Class detail = WebAppsPage();
    if (at == NSNotFound || !detail) return;
    if (!MSBDMLInsertRow(list, MakeWebAppsRow(detail), at, nil)) return;
    gWebAppsRowListed = YES;
}
// (after Web Apps' insert, so it goes directly under it; out again when no display is connected -- one row in or out, the list is not built again)
static void InsertDisplaysRow(PSListController *list) {
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);
    BOOL shown = MSBDMLIndexOf(ids, kDisplaysRowID, NO) != NSNotFound;
    if (!MSBDDisplayThere()) {
        PSSpecifier *row = shown ? MSBDMLRowFor(list, [list specifiers], kDisplaysRowID, NO) : nil;
        if (row) MSBDMLRemoveRow(list, row);
        return;
    }
    NSInteger at = shown ? NSNotFound : MSBDMLDisplaysAnchor(ids);
    Class detail = DisplaysPage();
    if (at != NSNotFound && detail) MSBDMLInsertRow(list, MakeDisplaysRow(detail), at, nil);
}
static void InsertLockScreenRow(PSListController *list) {
    NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);
    if (MSBDMLIndexOf(ids, kLockScreenRowID, NO) != NSNotFound) { gLockScreenRowListed = YES; return; }
    NSInteger at = MSBDMLLockScreenAnchor(ids);
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBMacLockScreenController") : Nil;
    if (at == NSNotFound || !detail) return;
    if (!MSBDMLInsertRow(list, MakeLockScreenRow(detail), at, nil)) return;
    gLockScreenRowListed = YES;
}
static void InsertRow(PSListController *list) {
    NSArray *specs = [list specifiers];
    WatchRowValue(list);
    // (the rows' identifiers read once, never the Apple Account row Settings is filling in on its own queue right after a reload -- reading every
    //  row then crashed Settings, 17.5.1: common/MainListRows.h)
    NSArray *ids = MSBDMLIdentifiers(list, specs);
    if (MSBDMLIndexOf(ids, kRowID, NO) != NSNotFound) { InsertDesktopRow(list); InsertWindowsRow(list); InsertOptPerfRow(list); InsertWebAppsRow(list); InsertDisplaysRow(list); InsertLockScreenRow(list); MSAMHideMainNow(list); return; }   // already there
    NSInteger anchor = MSBDMLAnchor(ids, kDockRowID, nil);
    BOOL newOS = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17;   // (15/16: exactly as before)
    if (anchor == NSNotFound && newOS) anchor = MSBDMLTop(MSBDMLCellTypes(list, specs));   // (only ever the main list: this runs from PSUIPrefsListController alone)
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBRootListController") : Nil;   // the class only exists once the bundle is loaded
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
            BOOL ours = [ident isEqualToString:@"MSBD_PL_MacStatusBarPrefs"];
            if (!ours && [[sp name] isEqualToString:@"Status Bar"]) { id b = [sp propertyForKey:@"bundle"] ?: [sp propertyForKey:@"lazy-bundle"]; ours = [b isKindOfClass:[NSString class]] && [(NSString *)b containsString:@"MacStatusBarPrefs"]; }
            if (ours) MSBDMLRemoveRow(list, sp);
        }
    }
    InsertDesktopRow(list);
    InsertWindowsRow(list);
    InsertOptPerfRow(list);
    InsertWebAppsRow(list);
    InsertDisplaysRow(list);
    InsertLockScreenRow(list);
    MSAMHideMainNow(list);
}

%hook PSUIPrefsListController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    InsertRow((PSListController *)self);
}
// 1.8.9.15 (GitHub #27): when the list had no rows yet at -viewWillAppear: (no place for ours: common/MainListRows.h MSBDMLTop), they go in here.
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    InsertRow((PSListController *)self);
}
- (void)reloadSpecifiers {
    %orig;
    InsertRow((PSListController *)self);
}
// A link into our pages (prefs:root=MAC_STATUS_BAR / MAC_WINDOWS[...]: the Settings search's results, 1.6.0's links to the window rows): when Settings
// is started by the link itself, the link looks for our row before the list has first appeared -- so the rows are put in the moment one is asked
// for (as the Dock row does, DockSettingsRow.x).
- (id)specifierForID:(NSString *)identifier {
    static BOOL inserting = NO;
    id r = %orig;
    if (!r && !inserting && ([identifier isEqualToString:kRowID] || [identifier isEqualToString:kWindowsRowID] || [identifier isEqualToString:kDesktopRowID] || [identifier isEqualToString:kOptPerfRowID] || [identifier isEqualToString:kWebAppsRowID] || [identifier isEqualToString:kDisplaysRowID] || [identifier isEqualToString:kLockScreenRowID])) {
        inserting = YES;
        InsertRow((PSListController *)self);
        inserting = NO;
        r = %orig;
    }
    return r;
}
%end

// ---- iPadOS 18: the row first in our group at the top of General (common/General18Group.h) ----
// With PreferenceLoader's identifier (its entry at the end of General goes while our row is there, so prefs:root=General&path=MSBD_PL_MacStatusBarPrefs
// reaches our row as it reached the entry), the line's On / Off as on 15-17, and the page from our bundle.
#define kPLRowID @"MSBD_PL_MacStatusBarPrefs"
static void InsertDesktopRow18(PSListController *page) {   // (right after Status Bar in our group, else first: General18Group.h MSBDG18Put)
    if (MSBDG18Has(page, kDesktopRowID)) return;
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBDesktopListController") : Nil;
    if (detail) MSBDG18Put(page, @[MakeDesktopRow(detail)], @[kPLRowID]);
}
static void InsertWindowsRow18(PSListController *page) {   // (right after Status Bar and Desktop in our group, else first)
    if (MSBDG18Has(page, kWindowsRowID)) return;
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBWindowsListController") : Nil;
    if (detail) MSBDG18Put(page, @[MakeWindowsRow(detail)], @[kPLRowID, kDesktopRowID]);
}
static void InsertLockScreenRow18(PSListController *page) {
    if (MSBDG18Has(page, kLockScreenRowID)) return;
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBMacLockScreenController") : Nil;
    if (detail) MSBDG18Put(page, @[MakeLockScreenRow(detail)], @[kPLRowID, kDesktopRowID, kWindowsRowID, @"MSBD_PL_DockMagnificationPrefs"]);
}
static void InsertOptPerfRow18(PSListController *page) {
    if (MSBDG18Has(page, kOptPerfRowID)) return;
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBOptimizePerformanceController") : Nil;
    if (detail) MSBDG18Put(page, @[MakeOptPerfRow(detail)], @[kPLRowID, kDesktopRowID, kWindowsRowID, @"MSBD_PL_DockMagnificationPrefs", kLockScreenRowID]);
}
static void InsertWebAppsRow18(PSListController *page) {   // (right after Optimize Performance in our group: where our other rows go on 18)
    if (MSBDG18Has(page, kWebAppsRowID)) return;
    Class detail = WebAppsPage();
    if (detail) MSBDG18Put(page, @[MakeWebAppsRow(detail)], @[kPLRowID, kDesktopRowID, kWindowsRowID, @"MSBD_PL_DockMagnificationPrefs", kLockScreenRowID, kOptPerfRowID]);
}
static void InsertDisplaysRow18(PSListController *page) {   // (right after Web Apps in our group, only while a display is connected)
    BOOL has = MSBDG18Has(page, kDisplaysRowID);
    if (!MSBDDisplayThere()) { if (has) MSBDG18RemoveOurs(page, @[kDisplaysRowID]); return; }
    Class detail = DisplaysPage();
    if (!has && detail) MSBDG18Put(page, @[MakeDisplaysRow(detail)], @[kPLRowID, kDesktopRowID, kWindowsRowID, @"MSBD_PL_DockMagnificationPrefs", kLockScreenRowID, kOptPerfRowID, kWebAppsRowID]);
}
// (brief 428: while our rows are in Settings' sidebar -- SidebarRows18.x -- General keeps none of ours, nor PreferenceLoader's entry of our page)
BOOL MSBDSidebar18Active(void);
void MSBDSidebar18Provide(NSString *owner, NSArray *(^rows)(void));
void MSBDSidebar18Reload(void);
__attribute__((visibility("hidden"))) void MSBDSidebar18Start(void);
__attribute__((visibility("hidden"))) void MSBDSidebar18Early(void);
__attribute__((visibility("hidden"))) BOOL MSBDSidebar18OpenLink(NSString *ident, NSString *rest, NSDictionary *link, UIViewController *under, void (^giveBack)(void));
__attribute__((visibility("hidden"))) void MSBDSidebar18Recheck(void);
__attribute__((visibility("hidden"))) void MSBDSidebar18WatchPage(Class c);
static void MSAM18Look(void);   // (18: Apple's Multitasking & Gestures page looked at once Settings is up -- below)
static void SBRowLog(NSString *line);   // (below)
static void InsertRow18(PSListController *page) {
    gRowID = kPLRowID;
    WatchRowValue(page);
    if (MSBDSidebar18Active()) {
        NSUInteger n = MSBDG18RemoveOurs(page, @[kPLRowID, kDesktopRowID, kWindowsRowID, kLockScreenRowID, kOptPerfRowID, kWebAppsRowID, kDisplaysRowID]);
        n += MSBDG18RemoveListed(page, kPLRowID, @"MacStatusBarPrefs");
        if (n) SBRowLog([NSString stringWithFormat:@"iPadOS 18: our rows are in the sidebar: %lu out of General", (unsigned long)n]);
        return;
    }
    if (MSBDG18Has(page, kPLRowID)) { MSBDG18RemoveListed(page, kPLRowID, @"MacStatusBarPrefs"); InsertDesktopRow18(page); InsertWindowsRow18(page); InsertLockScreenRow18(page); InsertOptPerfRow18(page); InsertWebAppsRow18(page); InsertDisplaysRow18(page); return; }   // (ours in; PreferenceLoader's entry out)
    Class detail = PrefsBundle() ? NSClassFromString(@"MSBRootListController") : Nil;
    if (detail) MSBDG18PutInPlaceOf(page, MakeRow(detail, kPLRowID), @[], kPLRowID, @"MacStatusBarPrefs");   // (first in the group)
    InsertDesktopRow18(page);
    InsertWindowsRow18(page);
    InsertLockScreenRow18(page);
    InsertOptPerfRow18(page);
    InsertWebAppsRow18(page);
    InsertDisplaysRow18(page);
}
%group General18
%hook PSGGeneralController
- (id)specifiers {
    id specs = %orig;
    if (![specs isKindOfClass:[NSArray class]]) return specs;
    BOOL ours = NO, listed = NO, windows = NO, desktop = NO, optPerf = NO, lockScreen = NO, webApps = !WebAppsPage();   // (held: no row to wait for)   // (ours there and PreferenceLoader's gone: nothing to do -- read from the list handed out, never asked again here)
    BOOL displays = NO;
    for (id sp in specs) {
        if ([MSBDG18Ident(sp) isEqualToString:kPLRowID]) { if (MSBDG18IsOurs(sp)) ours = YES; else listed = YES; }
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kWindowsRowID]) windows = YES;
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kDesktopRowID]) desktop = YES;
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kOptPerfRowID]) optPerf = YES;
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kLockScreenRowID]) lockScreen = YES;
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kWebAppsRowID]) webApps = YES;
        if (MSBDG18IsOurs(sp) && [MSBDG18Ident(sp) isEqualToString:kDisplaysRowID]) displays = YES;
    }
    if (MSBDSidebar18Active()) {   // (in the sidebar: nothing of ours left in General; the page kept, for our rows back if the sidebar is not as expected)
        gRowList = (PSListController *)self;
        if (!ours && !listed && !windows && !desktop && !optPerf && !lockScreen && !(webApps && WebAppsPage()) && !displays) return specs;
    } else if (ours && !listed && windows && desktop && optPerf && lockScreen && webApps && displays == (MSBDDisplayThere() && DisplaysPage() != Nil)) return specs;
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
// (General's class comes with GeneralSettingsUI, which Settings links, so it is there at our start; else as soon as an image brings it -- the hook
//  goes in on the main queue, never inside dyld's callback, as DockSettingsRow.x's Home Screen rows)
static void General18TryInit(void) {
    static BOOL done = NO;
    if (done || !MSBDG18Root()) return;
    Class c = objc_getClass("PSGGeneralController");
    if (!c) return;
    done = YES;
    if (MSBDG18PageOK(c)) { %init(General18); gWindowsRowListed = YES; gDesktopRowListed = YES; gOptPerfRowListed = YES; gLockScreenRowListed = YES; gWebAppsRowListed = WebAppsPage() != Nil; }   // (the Desktop, Windows & Multitasking, Mac Lock Screen and Optimize Performance rows go in with General's list from now on)
}
static void General18ImageAdded(const struct mach_header *mh, intptr_t slide) {
    static atomic_int page = 0;   // (0478b: Apple's Multitasking & Gestures page comes with its bundle: watched from the next turn on, a link to it opens it)
    int none = 0, e = MSAMSidebarEntry(MSAMOS());
    if (e >= 0 && atomic_load_explicit(&page, memory_order_relaxed) == 0 && objc_getClass(kMSAMSources[e].page) && atomic_compare_exchange_strong(&page, &none, 1))
        dispatch_async(dispatch_get_main_queue(), ^{ MSBDSidebar18WatchPage(objc_getClass(kMSAMSources[e].page)); });
    static atomic_int queued = 0;
    int expected = 0;
    if (!objc_getClass("PSGGeneralController") || !atomic_compare_exchange_strong(&queued, &expected, 1)) return;
    dispatch_async(dispatch_get_main_queue(), ^{ General18TryInit(); });
}
// (brief 428) Our rows handed to Settings' sidebar (SidebarRows18.x): the same rows our group in General has, made the same way, each with its page
// from our bundle (Web Apps only while it is shipped). Where our rows move between the sidebar and General while General is open (the sidebar not
// as expected after all), General gets ours again or loses them. The row's On / Off: RefreshRowValue, on the line's notifications (WatchRowValue,
// also when General was never opened).
static NSArray *Sidebar18Rows(void) {
    NSMutableArray *rows = [NSMutableArray array];
    Class c = PrefsBundle() ? NSClassFromString(@"MSBRootListController") : Nil;
    if (c) [rows addObject:MakeRow(c, kPLRowID)];
    if ((c = PrefsBundle() ? NSClassFromString(@"MSBDesktopListController") : Nil)) [rows addObject:MakeDesktopRow(c)];
    if ((c = PrefsBundle() ? NSClassFromString(@"MSBWindowsListController") : Nil)) [rows addObject:MakeWindowsRow(c)];
    if ((c = PrefsBundle() ? NSClassFromString(@"MSBMacLockScreenController") : Nil)) [rows addObject:MakeLockScreenRow(c)];
    if ((c = PrefsBundle() ? NSClassFromString(@"MSBOptimizePerformanceController") : Nil)) [rows addObject:MakeOptPerfRow(c)];
    if ((c = WebAppsPage())) [rows addObject:MakeWebAppsRow(c)];
    if (MSBDDisplayThere() && (c = DisplaysPage())) [rows addObject:MakeDisplaysRow(c)];   // (asked again when a display comes or goes: DisplaysFollow)
    return rows;
}
static void Sidebar18Start(void) {
    static BOOL handed = NO;   // (once: the first turn, or before it when the sidebar is laid out already, 0478)
    if (handed || !MSBDG18Root()) return;
    handed = YES;
    gRowID = kPLRowID;
    MSBDSidebar18Provide(@"statusbar", ^NSArray *{ return Sidebar18Rows(); });
    WatchRowValue(gRowList);
    [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18Changed" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        PSListController *l = gRowList;
        if (l && [NSStringFromClass([l class]) isEqualToString:@"PSGGeneralController"]) InsertRow18(l);
    }];
    MSBDSidebar18Start();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSAM18Look(); });
}
// A link into one of our pages that Settings handed General's page (prefs:root=General&path=<our row>[/...]: Settings' search, Spotlight, SpringBoard,
// other apps): while our rows are in the sidebar General has no such row, so our row's page opens from the sidebar as a tap opens it, with the rest
// of the link (SidebarRows18.x). Once per link: Settings can ask General twice (its prepare step, then -handleURL:withCompletion:). NO: not ours,
// or not now (General follows the link itself). Taken but no list of ours came to open it from: our rows are in General again by then and General
// gets the link back.
// (0478b) The same for Apple's rows that our Pointer and Keyboard pages show, which are out of General, Keyboard and Accessibility while our rows are
// in the sidebar (macsettings/NativeRows.x): a link to one of them opens our page. Without our row (no trackpad, no keyboard) the link is Apple's.
// The path of a link the prepare step was asked for: its dictionary's "path" is the link's whole path (it starts with the row asked for: 18.5 hands
// "<row>" or "<row>/<rest>"); one that does not is the rest after the row. The same path as -handleURL: gets, so the two count as one link.
static NSString *Sidebar18PreparePath(NSString *specID, NSDictionary *dict) {
    return MSBDSR18PreparePath(specID, [dict isKindOfClass:[NSDictionary class]] ? dict[@"path"] : nil);   // (common/SidebarRows18.h, tested on the Mac)
}
// A link from another page of Settings reaches its page before that page is in the column: Settings keeps it there and gives it to the page a second
// time once it is in its window (PSViewController's isURLHandlingDeferredForViewControllerContainment). That second time is the one to take.
static BOOL Sidebar18Kept(UIViewController *page) {
    SEL kept = NSSelectorFromString(@"isURLHandlingDeferredForViewControllerContainment");
    Method m = class_getInstanceMethod([page class], kept);
    char t[8] = {0};
    if (m) method_getReturnType(m, t, sizeof(t));
    return !strcmp(t, @encode(BOOL)) && ((BOOL (*)(id, SEL))objc_msgSend)(page, kept) && !page.viewIfLoaded.window;
}
static BOOL Sidebar18Link(id page, NSString *path, NSDictionary *link) {
    static BOOL givenBack;   // (the link handed back to General: its own to follow)
    if (givenBack || !MSBDG18Root() || ![path isKindOfClass:[NSString class]]) return NO;
    NSString *ident = nil, *rest = nil, *on = NSStringFromClass([page class]);
    if (!([on isEqualToString:@"PSGGeneralController"] && MSBDSR18LinkFor(path, MSBDSR18PageIDs(), &ident, &rest)) && !MSBDSR18NativeLinkFor(on, path, &ident, &rest)) return NO;
    if (!MSBDSidebar18Active()) return NO;
    if (Sidebar18Kept(page)) { SBRowLog([NSString stringWithFormat:@"iPadOS 18 sidebar: link %@ on %@: comes again with the page", path, on]); return NO; }
    static NSString *lastPath; static CFAbsoluteTime lastAt;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (lastPath && [lastPath isEqualToString:path] && now - lastAt < 1.5) return YES;
    lastPath = [path copy]; lastAt = now;
    SBRowLog([NSString stringWithFormat:@"iPadOS 18 sidebar: link %@ on %@ -> our row %@, rest \"%@\"", path, on, ident, rest]);
    NSDictionary *d = [link isKindOfClass:[NSDictionary class]] ? link : nil;
    __weak PSListController *general = (PSListController *)page;
    BOOL taken = MSBDSidebar18OpenLink(ident, rest, d, page, ^{
        PSListController *g = general;
        SBRowLog([NSString stringWithFormat:@"iPadOS 18 sidebar: link %@ given back to %@%@", path, on, g ? @"" : @" (gone)"]);
        if (!g) return;
        NSMutableDictionary *whole = d ? [d mutableCopy] : [NSMutableDictionary dictionary];
        whole[@"path"] = path;
        givenBack = YES;
        @try { ((void (*)(id, SEL, id, id))objc_msgSend)(g, @selector(handleURL:withCompletion:), whole, nil); } @catch (NSException *e) {}
        givenBack = NO;
    });
    if (!taken) lastPath = nil;   // (General follows it: the same link asked for again is a new one)
    return taken;
}

// The welcome alert's "Take Me There" (2026-09-25): SpringBoard opens Settings full screen and publishes the time of the request in a notify state;
// Settings then opens this page, once, the way a tap on the row does -- when it becomes active (a cold launch, or back from the background) or, when
// it is active already, on the notification. A request older than 20 s is ignored. (Our page is a row added to the main list, not a PreferenceLoader
// entry, so a prefs:root= link cannot be relied on to find it.) Nothing else sets the state: otherwise one notify read per activation of Settings.
// The state's high 32 bits name a place on the page (0 the page itself, 1 Go Menu > Apps: the Go menu's "Edit Go Menu…", 2 the Window Engine
// picker: the 1.1.0 Stage Manager engine notice's "Choose Engine"); the low 32 bits the time.
#define kOpenPageState "com.besiktasliseba.macstatusbaranddock.openstatusbarpage"
// (by its own class: the Windows & Multitasking page's controller is a subclass of the Status Bar page's)
static BOOL ShowsPage(UIViewController *vc, Class page) {
    if (!vc || !page) return NO;
    if ([vc class] == page) return YES;
    for (UIViewController *c in vc.childViewControllers) if (ShowsPage(c, page)) return YES;
    return NO;
}
static UIViewController *FindController(UIViewController *vc, Class c) {
    if (!vc || !c) return nil;
    if ([vc class] == c) return vc;
    for (UIViewController *child in vc.childViewControllers) { UIViewController *f = FindController(child, c); if (f) return f; }
    return nil;
}
static void SBRowLog(NSString *line) {
#if DEBUG
    FILE *f = fopen("/tmp/msbd-settings.log", "a");
    if (f) { fprintf(f, "%.3f [sbrow] %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
static NSString *StackText(UINavigationController *nav) {
    NSMutableArray *names = [NSMutableArray array];
    for (UIViewController *vc in nav.viewControllers) [names addObject:NSStringFromClass([vc class])];
    return [names componentsJoinedByString:@" > "];
}
// A row of our page opened the way a tap does (its list pushed on the page's navigation stack): 1 = Go Menu > Apps, 2 = Window Engine -- since 1.6.0
// on the Windows & Multitasking page (its own row in the main list, MAC_WINDOWS), the others on the Status Bar page. 3 = the Windows & Multitasking
// page itself (SpringBoard's notices that send to Enable Windowing), no row on it; 0 = the Status Bar page.
static Class InnerClass(uint32_t target) { return NSClassFromString(target == 2 ? @"MSBEngineListController" : @"MSBGoAppsController"); }
static Class PageClass(uint32_t target) { return NSClassFromString(target == 6 ? @"MSBWebAppsController" : target == 5 ? @"MSBMacLockScreenController" : target == 4 ? @"MSBOptimizePerformanceController" : (target == 2 || target == 3 ? @"MSBWindowsListController" : @"MSBRootListController")); }
static NSString *PageRowID(uint32_t target) { return target == 6 ? kWebAppsRowID : target == 5 ? kLockScreenRowID : target == 4 ? kOptPerfRowID : (target == 2 || target == 3 ? kWindowsRowID : gRowID); }
static BOOL InnerRowMatches(PSSpecifier *sp, uint32_t target) {
    if (target == 2) return [[sp propertyForKey:@"key"] isEqual:@"windowEngine"];
    return [[sp identifier] isEqualToString:@"GO_APPS"];
}
// YES when the row's list is on the stack: shown (the page under it popped to when needed), and only once (a second copy is taken out)
static BOOL DedupeInner(UINavigationController *nav, uint32_t target) {
    Class c = InnerClass(target);
    NSArray<UIViewController *> *vcs = nav.viewControllers;
    UIViewController *first = nil; NSMutableArray *kept = [NSMutableArray array];
    for (UIViewController *vc in vcs) {
        if ([vc isKindOfClass:c]) { if (first) continue; first = vc; }
        [kept addObject:vc];
    }
    SBRowLog([NSString stringWithFormat:@"row %u check: %@", target, StackText(nav)]);
    if (!first) return NO;
    if (kept.count != vcs.count) { SBRowLog(@"a second copy taken out"); [nav setViewControllers:kept animated:NO]; }
    if (nav.topViewController != first) [nav popToViewController:first animated:NO];
    return YES;
}
static void OpenInnerRow(int attempt, uint32_t target) {
    PSListController *list = gRowList;
    UIViewController *top = list.splitViewController ?: list.navigationController;
    PSListController *page = (PSListController *)FindController(top, PageClass(target));
    UINavigationController *nav = page.navigationController;
    PSSpecifier *row = nil;
    for (PSSpecifier *sp in [page specifiers]) if (InnerRowMatches(sp, target)) { row = sp; break; }
    NSIndexPath *ip = row ? [page indexPathForSpecifier:row] : nil;
    UITableView *t = nil; @try { t = [page valueForKey:@"table"]; } @catch (NSException *e) {}
    // (another of the page's lists on top -- Go Menu > Apps when the Window Engine is asked for: the page's own view is off screen under it, so
    //  the check below took it for a page still being pushed until the tries ran out, and nothing happened; 17.5, M1 report 27 Oct): the asked
    //  list when it is on the stack already, else back to the page, whose row is then picked as usual
    if (page && nav && !page.view.window && [nav.viewControllers containsObject:page] && nav.topViewController != page) {
        if (DedupeInner(nav, target)) return;
        SBRowLog([NSString stringWithFormat:@"row %u: back to the page from %@", target, StackText(nav)]);
        [nav popToViewController:page animated:NO];
    }
    if (!page.view.window || !ip || ![t isKindOfClass:[UITableView class]]) {   // (the page is still being pushed)
        if (attempt < 16) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenInnerRow(attempt + 1, target); });
        return;
    }
    if (DedupeInner(nav, target)) return;   // (already there)
    if (nav.topViewController != page) [nav popToViewController:page animated:NO];
    [t scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
    [page tableView:t didSelectRowAtIndexPath:ip];
    // a cold launch: Settings may still put back the page it showed last (that same list too), on top of ours -- two copies, and the first
    // Back only led to the other one. Looked at for 5 s.
    SBRowLog([NSString stringWithFormat:@"row %u opened: %@", target, StackText(nav)]);
    for (double at = 0.5; at <= 5.0; at += 0.5) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(at * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DedupeInner(nav, target); });
}
// Our row in the sidebar when the page asked for is shown already -- Settings put it back itself as it started (the page it showed last), or it
// was open: selected, and scrolled into the part of the list on screen when it is not there. The sidebar is marked as scrolled on purpose either
// way, so MacSettings' launch correction (common/SidebarScroll.h) leaves it alone: a cold launch that put our page back had its row selected and
// Settings had scrolled to it, then the correction put the sidebar back at its top and the row was off screen, and the next opens of a place on
// that page left it there (M1 15.6.1, Zetsu, 1.6.0 RC check; dedaf2d marked only a row our request picks itself).
static void ShowSidebarRow(UITableView *t, NSIndexPath *ip) {
    MSBDSidebarMarkScrolled(t);
    if (![t.indexPathForSelectedRow isEqual:ip]) [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone];
    CGRect seen = UIEdgeInsetsInsetRect(t.bounds, t.adjustedContentInset), r = [t rectForRowAtIndexPath:ip];
    if (CGRectContainsRect(seen, r)) return;
    [t scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
    SBRowLog([NSString stringWithFormat:@"our row put on screen in the sidebar (the page was shown already; it was at y %.0f-%.0f, the list showed %.0f-%.0f)",
              CGRectGetMinY(r), CGRectGetMaxY(r), CGRectGetMinY(seen), CGRectGetMaxY(seen)]);
}
// A display came or went while Settings is open (SpringBoard's note, common/DisplayPresent.h): the row comes or goes in the list as it
// is, what is on screen stays where it is, and nothing is asked at rest. The page closes by itself where another page is below it (MSBDisplaysController);
// as the first page of its column (15-17, beside the list) there is none below: General takes its place, the page Settings itself starts with.
static void DisplaysRowKeepScroll(PSListController *l) {
    UITableView *t = nil; @try { t = [l valueForKey:@"table"]; } @catch (NSException *e) {}
    if (![t isKindOfClass:[UITableView class]]) { InsertDisplaysRow(l); return; }
    CGPoint off = t.contentOffset;
    CGFloat before = t.contentSize.height;
    NSInteger at = MSBDMLIndexOf(MSBDMLIdentifiers(l, [l specifiers]), kWebAppsRowID, NO);
    PSSpecifier *over = at != NSNotFound ? [l specifiers][(NSUInteger)at] : nil;
    NSIndexPath *ip = over ? [l indexPathForSpecifier:over] : nil;
    BOOL above = ip && CGRectGetMaxY([t rectForRowAtIndexPath:ip]) <= off.y + t.adjustedContentInset.top;   // (the row's place is above what is on screen)
    InsertDisplaysRow(l);
    [t layoutIfNeeded];
    if (above) off.y += t.contentSize.height - before;
    CGFloat top = -t.adjustedContentInset.top, end = MAX(top, t.contentSize.height + t.adjustedContentInset.bottom - t.bounds.size.height);
    off.y = MIN(MAX(off.y, top), end);
    if (fabs(t.contentOffset.y - off.y) > 0.5) [t setContentOffset:off animated:NO];
}
static void DisplaysPageBack(void) {
    PSListController *list = gRowList;
    if (!list || MSBDDisplayThere()) return;
    UIViewController *page = DisplaysPage() ? FindController(list.splitViewController ?: list.navigationController, DisplaysPage()) : nil;
    if (!page || page.navigationController.viewControllers.firstObject != page || ![[page valueForKey:@"msb_seenThere"] boolValue]) return;
    // (a question it asked, "Forget ...?", goes first: the page closes it itself only where another page is below it)
    if ([page.navigationController.presentedViewController isKindOfClass:[UIAlertController class]]) [page.navigationController dismissViewControllerAnimated:NO completion:nil];
    UINavigationController *own = list.navigationController;
    if (list.splitViewController.isCollapsed && [own.viewControllers containsObject:list]) {   // (one column: back to the list, as its Back button)
        [own popToViewController:list animated:YES];
        SBRowLog(@"displays: the last display is gone, its page goes back to the list");
        return;
    }
    PSSpecifier *row = MSBDMLRowFor(list, [list specifiers], @"General", NO);
    NSIndexPath *ip = row ? [list indexPathForSpecifier:row] : nil;
    UITableView *t = nil; @try { t = [list valueForKey:@"table"]; } @catch (NSException *e) {}
    if (!ip || ![t isKindOfClass:[UITableView class]]) return;
    [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone];
    [list tableView:t didSelectRowAtIndexPath:ip];
    SBRowLog(@"displays: the last display is gone, its page gives way to General");
}
static void DisplaysFollow(void) {
    PSListController *l = gRowList;
    if (MSBDG18Root()) {
        MSBDSidebar18Reload();
        if (l && !MSBDSidebar18Active() && [NSStringFromClass([l class]) isEqualToString:@"PSGGeneralController"]) InsertRow18(l);
        return;
    }
    if (!l) return;
    BOOL shown = MSBDMLIndexOf(MSBDMLIdentifiers(l, [l specifiers]), kDisplaysRowID, NO) != NSNotFound;
    int change = MSBDDisplayRowChange(shown, MSBDDisplayWord());
    SBRowLog([NSString stringWithFormat:@"displays: a display %@, the row %@", MSBDDisplayThere() ? @"is there" : @"is gone", change > 0 ? @"comes" : change < 0 ? @"goes" : @"stays as it is"]);
    if (change) DisplaysRowKeepScroll(l);
    if (!MSBDDisplayThere()) DisplaysPageBack();   // (also when the row is gone already: Settings was in the background and built its list before it heard this)
}
// 291f: the Web Apps page's link place (MSBWebAppsController +msb_linkPlaceState, only in exactly that shape; none: no place) and its own
// -msb_takePending (the place shown once the page is settled), by name: the page lives in the Settings bundle, loaded with Settings' page.
static int WebAppsLinkState(void) {
    Class c = WebAppsPage();
    Method m = c ? class_getClassMethod(c, sel_registerName("msb_linkPlaceState")) : NULL;
    return m && !strcmp(method_getTypeEncoding(m), "i16@0:8") ? ((int (*)(id, SEL))objc_msgSend)((id)c, sel_registerName("msb_linkPlaceState")) : MSBDWebAppLinkNone;
}
static BOOL WebAppsPageCall(UIViewController *pg, const char *sel) {
    Method m = pg ? class_getInstanceMethod(object_getClass(pg), sel_registerName(sel)) : NULL;
    if (!m || strcmp(method_getTypeEncoding(m), "v16@0:8")) return NO;
    ((void (*)(id, SEL))objc_msgSend)(pg, sel_registerName(sel));
    return YES;
}
static void OpenPage(int attempt, uint32_t target) {
    // (iPadOS 18, SwiftUI root: SpringBoard opens the page and the place on it by Settings' own link -- common/SettingsRoot.h -- and asks nothing
    //  here; a request that still comes -- an older SpringBoard part -- has no main list to pick our row from: left)
    if (MSBDG18Root()) { SBRowLog(@"iPadOS 18: a page request without a link: left (SpringBoard links to the page)"); return; }
    PSListController *list = gRowList;
    PSSpecifier *row = MSBDMLRowFor(list, [list specifiers], PageRowID(target), NO);   // (never the row Settings is filling in: common/MainListRows.h)
    NSIndexPath *ip = row ? [list indexPathForSpecifier:row] : nil;
    UITableView *t = nil; @try { t = [list valueForKey:@"table"]; } @catch (NSException *e) {}
    if (!ip || ![t isKindOfClass:[UITableView class]]) {   // (a cold launch: the main list may not be built yet)
        if (attempt < 12) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenPage(attempt + 1, target); });
        return;
    }
    UIViewController *top = list.splitViewController ?: list.navigationController;
    if (!ShowsPage(top, PageClass(target))) {
        MSBDSidebarMarkScrolled(t);   // (MacSettings' launch correction would put the sidebar back at its top: common/SidebarScroll.h)
        [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionMiddle];
        [list tableView:t didSelectRowAtIndexPath:ip];
    } else {
        ShowSidebarRow(t, ip);   // (the page is shown already: Settings put it back itself as it started, or it was open)
        if (target == 0 || target == 3 || target == 4 || target == 5 || target == 6) {
            // (already there: the page itself on top -- one of its lists put away, as its row's tap shows it: the Window Engine picker on the
            //  Windows & Multitasking page; Go Menu > Apps, Status Bar Style... on the Status Bar page. Until 1.6.0~rc4 the Status Bar page (place 0:
            //  Take Me There, the crash notice's Open Settings) counted as there while one of its lists was on top, and that list stayed: M1
            //  15.6.1, RC check)
            UIViewController *pg = FindController(top, PageClass(target));
            UINavigationController *nav = pg.navigationController;
            // (291f, place 6: a Web Apps link's place -- an app's page, the Add sheet -- that page has just shown stays; one that waits is shown
            //  there, after the way back to the page when needed (its -viewDidAppear: shows it). Until 291f this re-check popped the app's page a link
            //  had pushed, a moment after: the candidate rows showed the Web Apps list, 15.6.1 and 17.5.1. common/WebAppLinkPlace.h)
            // (291h, ADD 1: kept, and the page asked to show it again if what it showed is gone: Settings takes down the sheet when the link's next
            //  copy comes -- MSBWebAppsController -msb_takeAgain; a warm Settings showed only the list, 15.6.1)
            int act = target == 6 ? MSBDWebAppRowAct(WebAppsLinkState()) : MSBDWebAppRowBackToPage;
            if (act == MSBDWebAppRowKeep) { SBRowLog([NSString stringWithFormat:@"row 6: the link's place on the page kept: %@", nav ? StackText(nav) : @"?"]); WebAppsPageCall(pg, "msb_takeAgain"); return; }
            if (nav && nav.topViewController != pg && [nav.viewControllers containsObject:pg]) { SBRowLog([NSString stringWithFormat:@"row %u: back to the page from %@", target, StackText(nav)]); [nav popToViewController:pg animated:NO]; }
            else if (act == MSBDWebAppRowTakePlace && WebAppsPageCall(pg, "msb_takePending")) SBRowLog(@"row 6: the link's place asked of the page shown");
            return;
        }
        if (target != 1 && target != 2) return;   // (already there)
    }
    if (target == 1 || target == 2) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenInnerRow(0, target); });
    // Settings may put back the page it last showed right after launching: checked once more a moment later
    if (attempt < 100) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenPage(100, target); });
}
// 291e ADD 1: a Web Apps link (prefs:root=MAC_STATUS_BAR&path=WEB_APPS[/...]: Safari's and Reynard's Add to Dock..., the app menu's Settings...,
// Settings' own links) reaches the Status Bar page, which has no Web Apps row while the main list has one: that row's page opens instead, as a
// tap on it does (6: the Web Apps page; the link's place on it is kept by the page, MSBWebAppsTakeLinkPath). NO: not here -- iPadOS 18 (our
// group in General; the Status Bar page opens the Web Apps page itself), or the row is not listed.
__attribute__((visibility("default"))) BOOL MSBDOpenWebAppsRow(void) {
    if (MSBDG18Root() || !gWebAppsRowListed || !gRowList) return NO;
    SBRowLog(@"a Web Apps link: to the Web Apps row of the main list");
    dispatch_async(dispatch_get_main_queue(), ^{ OpenPage(0, 6); });
    return YES;
}
// 291g (S7, 15-17): every link Settings' URL handler gets is told to the Web Apps page first (+msb_linkArriving:, only in exactly that shape;
// nothing while the page's bundle is not loaded: no place can be shown then): the same link as its place, again, followed by Settings itself --
// the Status Bar page's own Web Apps row, no row request here -- goes back to the Web Apps page, which then keeps the place and shows it again
// instead of taking that for the person's Back (common/WebAppLinkPlace.h MSBDWebAppLinkSettingsBack).
static void WebAppsNoteLink(NSURL *url) {
    Class c = WebAppsPage();
    Method m = c ? class_getClassMethod(c, sel_registerName("msb_linkArriving:")) : NULL;
    NSString *s = [url isKindOfClass:[NSURL class]] ? url.absoluteString : nil;
    if (s && m && !strcmp(method_getTypeEncoding(m), "v24@0:8@16")) ((void (*)(id, SEL, id))objc_msgSend)((id)c, sel_registerName("msb_linkArriving:"), s);
}
%group WebAppsLinkAgain
%hook PreferencesAppController
- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {
    WebAppsNoteLink(url);
    %orig;
}
%end
%end
// 291h (ADD 3): a Web Apps link whose place a page shows right now, still up (its sheet, or its app's page over the list), comes again --
// SpringBoard sends a Settings link a second time once Settings is in front, and a person may pick it again --: Settings' URL handler would take
// the sheet down first (-[PSURLManager processURL:...] dismisses what is presented, 15.6.1 and 18.5: the RC 5 re-check saw the sheet go at +4-5 s)
// and then hand the link on. Such a repeat is left to the page (MSBWebAppsController +msb_linkStillUp:, only in exactly that shape); anything
// else, a repeat of a place no longer up included, goes on to Settings as before.
static BOOL WebAppsLinkStillUp(NSURL *url) {
    Class c = WebAppsPage();
    Method m = c ? class_getClassMethod(c, sel_registerName("msb_linkStillUp:")) : NULL;
    NSString *s = [url isKindOfClass:[NSURL class]] ? url.absoluteString : nil;
    return s && m && !strcmp(method_getTypeEncoding(m), "B24@0:8@16") && ((BOOL (*)(id, SEL, id))objc_msgSend)((id)c, sel_registerName("msb_linkStillUp:"), s);
}
// 356 (ADD 1, the RC 1 pass on 18.5: L1's old links still open Status Bar's top): 18's SwiftUI root has no PreferencesAppController entry we
// hook, but every link still comes through the URL manager (15-18): moved rows' links are moved here too (on 15-17 they arrive moved already).
static NSURL *MovedRowLink(NSURL *url, NSString *how);
%group WebAppsRepeat
%hook PSURLManager
- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {
    if (WebAppsLinkStillUp(url)) {
        SBRowLog(@"a Web Apps link again while its place is up: left to the page (Settings would take it down)");
        if (completion) ((void (^)(void))completion)();
        return;
    }
    %orig(MovedRowLink(url, @"manager"), animated, fromSearch, completion);
}
%end
%end
static void CheckOpenPageRequest(void) {
    static int token = 0; static uint64_t handled = 0;
    if (!token && notify_register_check(kOpenPageState, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    uint64_t v = 0; notify_get_state(token, &v);
    uint64_t now = (uint64_t)time(NULL), at = v & 0xffffffffULL;
    uint32_t target = (uint32_t)(v >> 32);
    if (!v || v == handled || at > now + 5 || now > at + 20) return;
    handled = v;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenPage(0, target); });
}

// ---- Apple's multitasking settings on the Windows & Multitasking page (1.6.0, common/AppleMultitasking.h) ----
// While our page shows them (MSAMWanted, the same answer the page itself asks), Apple's rows that lead there are taken out of their page (16:
// General's Picture in Picture and Gestures), right after that page has built or rebuilt its list, through its own remove call (NativeEmbed.h);
// a link into them -- Settings' own search results, prefs:root=General&path=GESTURES... -- opens our page at those rows instead; and when one of
// Apple's pages made for our page reloads one of its rows itself (Gestures: the corner swipes' footer, finger or pencil), our page reloads it too.
static void OpenWindowsPageAt(NSString *rowID, int attempt) {
    if (attempt == 0) OpenPage(0, 3);
    PSListController *list = gRowList;
    UIViewController *top = list.splitViewController ?: list.navigationController;
    PSListController *page = (PSListController *)FindController(top, PageClass(3));
    if (!page || !page.view.window) {
        if (attempt < 24) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ OpenWindowsPageAt(rowID, attempt + 1); });
        else SBRowLog([NSString stringWithFormat:@"apple rows: the Windows & Multitasking page did not come for %@", rowID]);
        return;
    }
    SBRowLog([NSString stringWithFormat:@"apple rows: on the Windows & Multitasking page (try %d), to %@", attempt, rowID]);
    SEL h = NSSelectorFromString(@"handleURL:withCompletion:");
    if (rowID.length && [page respondsToSelector:h]) ((void (*)(id, SEL, id, id))objc_msgSend)(page, h, @{@"path": rowID}, nil);
}
#if DEBUG
%group MSAMDebugURL   // (debug builds: every link Settings' own URL handler opens, for the device checks of the redirect; 15-17 only)
%hook PreferencesAppController
- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {
    SBRowLog([NSString stringWithFormat:@"processURL %@ (search %d)", url, fromSearch]);
    %orig;
}
%end
%end
#endif
// One redirect per link: Settings' URL handler can ask a page twice for the same link (its prepare step, then -handleURL:withCompletion:).
static void MSAMStartRedirect(NSString *row) {
    static NSString *lastRow; static CFAbsoluteTime lastAt;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (lastRow && [lastRow isEqualToString:row ?: @""] && now - lastAt < 1.5) return;
    lastRow = [row ?: @"" copy]; lastAt = now;
    dispatch_async(dispatch_get_main_queue(), ^{ OpenWindowsPageAt(row, 0); });
}
// Apple's pages whose rows our page shows (General's Picture in Picture and Gestures, 15/16) take them out only while our row is in Settings' list.
// A page that came up before the row was listed waits, and its rows go the moment the row is (MSAMRowListedNow, from SetWindowsRowListed): a cold
// launch that restores General brings it up through Settings' own URL handler (prefs:root=General#...) before the main list has appeared and
// taken our rows, and General then kept both rows next to our page's (iPad 2 16.7.7, 1.6.0, Zetsu, 2 of 2; a General opened later had none).
static NSHashTable *gMSAMWaiting;
static BOOL MSAMIsMainList(id list) { return list && [NSStringFromClass([list class]) isEqualToString:@"PSUIPrefsListController"]; }
// 17 (1.8.9.7): Apple's rows of Settings' main list that lead to a page our page shows (Multitasking & Gestures) taken out through the list's own
// remove call and kept (MSAMKeep) -- each found the safe way, never by -specifierForID: or by reading every row: the Apple Account row Settings fills
// in on its own queue right after a reload crashed Settings when read (17.5.1, common/MainListRows.h). Main thread only, never inside itself (Apple
// asks for rows while it takes one out); nothing where the list's calls are not as expected (gMSAMMainOK: Apple's row then stays).
static void MSAMHideMain(PSListController *list, NSArray<NSString *> *ids) {
    static BOOL hiding = NO;
    if (!gMSAMMainOK || hiding || ![NSThread isMainThread]) return;
    hiding = YES;
    NSArray *specs = [[list specifiers] copy];
    for (NSString *i in ids) {
        id sp = MSBDMLRowFor(list, specs, i, NO);
        if (!sp) continue;
        @try { if (!MSBDMLRemoveRow(list, sp)) continue; } @catch (NSException *e) { SBRowLog([NSString stringWithFormat:@"apple rows: %@ not taken out of the main list (%@)", i, e.reason]); continue; }
        MSAMKeep(i, sp);
        DM_FEATURE_MARK("settings-multitasking-17-on-windows-page");
        SBRowLog([NSString stringWithFormat:@"apple rows: %@ out of the main list, kept for the Windows & Multitasking page", i]);
    }
    hiding = NO;
}
static void MSAMHide(UIViewController *list) {
    BOOL listed = MSBDWindowsRowListed();
    NSArray *h = MSAMHiddenOn(list, listed);
    if (h.count) { if (MSAMIsMainList(list)) MSAMHideMain((PSListController *)list, h); else MSNEHideRows(list, h); return; }
    if (listed || !MSAMHiddenOn(list, YES).count) return;   // (nothing to take out of this page, even once our row is listed)
    if (!gMSAMWaiting) gMSAMWaiting = [NSHashTable weakObjectsHashTable];
    if ([gMSAMWaiting containsObject:list]) return;
    [gMSAMWaiting addObject:list];
    SBRowLog([NSString stringWithFormat:@"apple rows: %@ came up before our row was listed: its rows wait for it", NSStringFromClass([list class])]);
}
static void MSAMRowListedNow(void) {
    NSArray *pages = gMSAMWaiting.allObjects;
    [gMSAMWaiting removeAllObjects];
    for (UIViewController *list in pages) {
        if (!list.isViewLoaded) continue;   // (its next appearance takes them out: viewWillAppear above)
        SBRowLog([NSString stringWithFormat:@"apple rows: our row is listed: %@'s rows taken out now", NSStringFromClass([list class])]);
        MSAMHide(list);
    }
}
// The main list, once our rows are in (InsertRow): Apple's row that our page stands for taken out (17), also where Settings' own list calls skip
// PSListController's (its reload).
static void MSAMHideMainNow(PSListController *list) { if (MSAMIsMainList(list) && gMSAMMainOK) MSAMHide((UIViewController *)list); }
// Our page stops being the place for Apple's Multitasking & Gestures while Settings runs (MacStatusBar off, the stock status bar, the untested
// iPadOS note: MSAMWanted): Apple's row back in the main list at once, in Apple's own place -- Settings rebuilds its list (our rows go back in, and
// Apple's row now stays) -- nothing kept. The other way round, it is taken out now. (17; the line switches, Choicy and the Status Bar page's
// settings notes, as the row's On / Off.)
static void MSAMRecheckMain(void) {
    if (MSBDG18Root()) { MSAM18Look(); MSBDSidebar18Recheck(); return; }
    PSListController *l = gRowList;
    if (!gMSAMMainOK || !MSAMIsMainList(l) || MSBDG18Root()) return;
    if (MSAMWanted(MSBDWindowsRowListed())) { MSAMHide((UIViewController *)l); return; }
    if (!MSAMKeptDrop()) return;
    SBRowLog(@"apple rows: our page is not the place any more: Apple's rows back in the main list");
    [l reloadSpecifiers];
}
// iPadOS 18 (0478b): the same for Apple's row of Settings' SwiftUI sidebar (SidebarRows18.x asks, and gives it no room meanwhile): what it is, and
// where our page opens Apple's page. While Settings' list comes up Apple's bundle is not loaded for the answer (its own word for its main class is
// taken); a moment later it is, once, as our page would load it (MSAM18Look): not a page after all, and Apple's row is back.
static int gMSAM18Route = -1;   // (the way to Apple's page: -1 not looked at yet, else is it there)
__attribute__((visibility("hidden"))) NSDictionary<NSString *, NSString *> *MSBDSidebar18AppleRow(void) {
    int e = MSBDG18Root() ? MSAMSidebarEntry(MSAMOS()) : -1;
    if (e < 0 || !MSAMWanted(MSBDWindowsRowListed()) || !(gMSAM18Route < 0 ? MSAMRouteLikely(e) : gMSAM18Route)) return nil;
    return @{@"row": @(kMSAMSources[e].sidebar), @"ours": kWindowsRowID, @"path": MSAMPageRowID(e), @"page": @(kMSAMSources[e].page)};
}
static void MSAM18Look(void) {
    int e = MSBDG18Root() ? MSAMSidebarEntry(MSAMOS()) : -1;
    if (e < 0 || gMSAM18Route >= 0 || !MSAMWanted(MSBDWindowsRowListed())) return;
    CFAbsoluteTime t = CFAbsoluteTimeGetCurrent();
    gMSAM18Route = MSAMRouteOK(e);
    SBRowLog([NSString stringWithFormat:@"apple rows: Multitasking & Gestures' page %s (%.0f ms)", gMSAM18Route ? "is there" : "is not there: Apple's row stays", (CFAbsoluteTimeGetCurrent() - t) * 1000]);
    if (gMSAM18Route) MSBDSidebar18WatchPage(NSClassFromString(@(kMSAMSources[e].page)));
    else MSBDSidebar18Recheck();
}
// The main list (a link at a cold start comes before it appeared: Settings has made it by then), else nil. As SidebarGroups.x SGRoot.
static void MSAMFindMain(UIViewController *vc, id *out) {
    if (!vc || *out) return;
    if (MSAMIsMainList(vc)) { *out = vc; return; }
    for (UIViewController *c in vc.childViewControllers) MSAMFindMain(c, out);
}
static PSListController *MSAMMainList(void) {
    id l = gRowList;
    if (MSAMIsMainList(l)) return l;
    l = nil;
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) MSAMFindMain(w.rootViewController, &l);
    }
    return l;
}
// A link to Apple's page whose row is out of the main list for our page (Settings' search results, Spotlight, other apps): to our page's row that
// shows Apple's page (AppleMultitaskingTable.h MSAMRewriteLink) -- the main list's rows put right first where they can be (our rows in, Apple's
// out), as at a cold start through the link; Apple's row still in the list: the link as it is.
static NSURL *MSAMRoute(NSURL *url, NSString *how) {
    NSString *s = [url isKindOfClass:[NSURL class]] ? url.absoluteString : nil;
    if (!s || ![NSThread isMainThread]) return url;
    NSString *r = MSAMRewriteLink(MSAMOS(), s, ^BOOL(int entry) {
        PSListController *l = MSAMMainList();
        if (l) InsertRow(l);   // (our rows, then Apple's row out: MSAMHideMainNow)
        for (NSString *i in MSAMList(kMSAMSources[entry].fromRows)) if (MSAMKept(i)) return YES;
        return NO;
    });
    if (!r || [r isEqualToString:s]) return url;
    NSURL *u = [NSURL URLWithString:r];
    SBRowLog([NSString stringWithFormat:@"apple rows: link (%@) %@ -> %@", how, s, u ? r : @"(not a URL: left)"]);
    return u ?: url;
}
%group MSAM17Links
%hook PreferencesAppController
- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {
    NSURL *routed = MSAMRoute(url, fromSearch ? @"search" : @"link");
    %orig(routed, animated, fromSearch, completion);
}
%end
%end
%group MSAM17Links1
%hook PreferencesAppController
- (void)processURL:(NSURL *)url {   // (other apps' links come this way first)
    NSURL *routed = MSAMRoute(url, @"open");
    %orig(routed);
}
%end
%end
// 356 (305 L1, the RC 1 pass on 16.7.7): a link to one of the rows 305 moved off the Status Bar page -- prefs:root=MAC_STATUS_BAR#<row> or
// &path=<row> -- that comes from outside our code (another app, Safari, a shortcut, uiopen) reached Settings unchanged and opened the Status Bar
// page at its top: only our own openers moved it (common/SettingsRoot.h MSBDSettingsLinkMoved: SpringBoard's DMOpenURL, the Settings search).
// Settings' URL handler now moves it first, the same way, to the row's new page (Desktop, Optimize Performance, Windows & Multitasking or
// Apple's page). Any other link goes on as it is. 15-17 (18 opens our pages through General: its links are made there).
static NSURL *MovedRowLink(NSURL *url, NSString *how) {
    NSString *s = [url isKindOfClass:[NSURL class]] ? url.absoluteString : nil;
    NSString *m = s ? MSBDSettingsLinkMoved(s) : nil;
    if (!m || [m isEqualToString:s]) return url;
    NSURL *u = [NSURL URLWithString:m];
    SBRowLog([NSString stringWithFormat:@"moved row: link (%@) %@ -> %@", how, s, u ? m : @"(not a URL: left)"]);
    return u ?: url;
}
%group MovedRowLinks
%hook PreferencesAppController
- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {
    %orig(MovedRowLink(url, fromSearch ? @"search" : @"link"), animated, fromSearch, completion);
}
%end
%end
%group MovedRowLinks1
%hook PreferencesAppController
- (void)processURL:(NSURL *)url {   // (other apps' links come this way first)
    %orig(MovedRowLink(url, @"open"));
}
%end
%end
// Settings' search names a result's section after the main-list row of its page: for Apple's row out of the list, the list is asked about our
// Windows & Multitasking row instead (shown, order) and the section keeps Apple's own icon -- a category whose row is not in the list answered
// "hidden", and its icon lookup took the row's sidebar cell and threw (17.5.1, 1 Nov, macsettings/SidebarGroups.x). Others: as they are.
%group MSAM17Search
%hook PSUIPrefsListController
- (BOOL)searchResultsCollectionViewController:(id)controller shouldShowCategory:(NSString *)category {
    if (!MSAMKept(category)) return %orig;
    return %orig(controller, kWindowsRowID);
}
- (long long)searchResultsCollectionViewController:(id)controller sortCategory1:(NSString *)a sortCategory2:(NSString *)b {
    NSString *ka = MSAMKept(a) ? kWindowsRowID : a, *kb = MSAMKept(b) ? kWindowsRowID : b;
    return %orig(controller, ka, kb);
}
- (id)searchResultsCollectionViewController:(id)controller iconForCategory:(NSString *)category {
    id kept = MSAMKept(category);
    if (!kept) return %orig;
    id img = [kept respondsToSelector:@selector(propertyForKey:)] ? [kept propertyForKey:@"iconImage"] : nil;   // (Apple's row's own icon, kept with it)
    if ([img isKindOfClass:[UIImage class]]) return img;
    return %orig(controller, kWindowsRowID);
}
%end
%end
%hook PSListController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    MSAMHide((UIViewController *)self);
}
- (void)reloadSpecifiers {
    %orig;
    MSAMHide((UIViewController *)self);
}
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {
    NSString *path = [url isKindOfClass:[NSDictionary class]] ? url[@"path"] : nil;
    if (Sidebar18Link(self, path, url)) { if (completion) ((void (^)(void))completion)(); return; }   // (brief 428: our row's page from iPadOS 18's sidebar)
    NSString *row = nil;
    int entry = [path isKindOfClass:[NSString class]] && MSAMSourcesFor(MSAMOS()).count
        ? MSAMRedirect(MSAMOS(), NSStringFromClass([self class]), path, ^NSArray<NSString *> *(int e) { return MSAMEntryRowIDs(e); }, &row) : -1;
    if (entry >= 0) SBRowLog([NSString stringWithFormat:@"apple rows: link %@ on %@ -> entry %d, row %@, ours %d", url, NSStringFromClass([self class]), entry, row, MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)]);
    if (entry >= 0 && MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)) {
        MSAMStartRedirect(row);
        if (completion) ((void (^)(void))completion)();
        return;
    }
    %orig;
}
- (void)reloadSpecifier:(id)spec animated:(BOOL)animated {
    %orig;
    if (!MSAMIsEntryPage(self)) return;
    UIViewController *host = MSNECall(self, @"parentController");
    if (host && host != (id)self && host.isViewLoaded && host.view.window && [host respondsToSelector:@selector(reloadSpecifier:animated:)])
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(host, @selector(reloadSpecifier:animated:), spec, animated);
}
- (void)reloadSpecifierID:(NSString *)ident animated:(BOOL)animated {
    %orig;
    if (!MSAMIsEntryPage(self)) return;
    UIViewController *host = MSNECall(self, @"parentController");
    if (host && host != (id)self && host.isViewLoaded && host.view.window && [host respondsToSelector:@selector(reloadSpecifierID:animated:)])
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(host, @selector(reloadSpecifierID:animated:), ident, animated);
}
%end
%group MSAMHighlight   // (a link to a row on a page -- prefs:root=General#Multitasking_Gesture_Switch, Settings' own "Gestures" result on 16.7.7)
%hook PSListController
- (void)highlightSpecifierWithID:(NSString *)ident {
    NSString *row = nil;
    int entry = [ident isKindOfClass:[NSString class]] && MSAMSourcesFor(MSAMOS()).count
        ? MSAMRedirect(MSAMOS(), NSStringFromClass([self class]), ident, ^NSArray<NSString *> *(int e) { return MSAMEntryRowIDs(e); }, &row) : -1;
    if (entry >= 0) SBRowLog([NSString stringWithFormat:@"apple rows: highlight %@ on %@ -> entry %d, row %@, ours %d", ident, NSStringFromClass([self class]), entry, row, MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)]);
    if (entry >= 0 && MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)) { MSAMStartRedirect(row); return; }
    %orig;
}
%end
%end
%group MSAMPrepare
%hook PSListController
// (Settings' URL handler on a page already shown -- a search result while General is open -- asks the page to prepare the next row of the path
//  instead of handing it the link: the same redirect there; YES = handled here, as a page that handles its own rows answers)
- (BOOL)prepareHandlingURLForSpecifierID:(NSString *)specID resourceDictionary:(NSDictionary *)dict animatePush:(BOOL *)animate withCompletion:(id)completion {
    if ([specID isKindOfClass:[NSString class]] && Sidebar18Link(self, Sidebar18PreparePath(specID, dict), dict)) {
        if (completion) ((void (^)(void))completion)();   // (brief 428: our row's page from iPadOS 18's sidebar)
        return YES;
    }
    NSString *row = nil;
    int entry = [specID isKindOfClass:[NSString class]] && MSAMSourcesFor(MSAMOS()).count
        ? MSAMRedirect(MSAMOS(), NSStringFromClass([self class]), [dict[@"path"] isKindOfClass:[NSString class]] && [dict[@"path"] length] ? [NSString stringWithFormat:@"%@/%@", specID, dict[@"path"]] : specID,
                       ^NSArray<NSString *> *(int e) { return MSAMEntryRowIDs(e); }, &row) : -1;
    if (entry >= 0) SBRowLog([NSString stringWithFormat:@"apple rows: prepare %@ (%@) on %@ -> entry %d, row %@, ours %d", specID, dict, NSStringFromClass([self class]), entry, row, MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)]);
    if (entry >= 0 && MSAMWanted(MSBDWindowsRowListed()) && MSAMEntryOK(entry)) {
        MSAMStartRedirect(row);
        if (completion) ((void (^)(void))completion)();
        return YES;
    }
    return %orig;
}
%end
%end

%ctor {
    %init;
    MSBDSidebar18Early();   // (18: before Settings makes its list)
    {   // (Apple's multitasking rows: the prepare step of Settings' URL handler, where it is there with its types -- 16.7.7: B@:@@^B@?)
        Class list = objc_getClass("PSListController");
        if (MSBDG18Types(list, NSSelectorFromString(@"prepareHandlingURLForSpecifierID:resourceDictionary:animatePush:withCompletion:"), "B", @[@"@", @"@", @"^B", @"@?"])) %init(MSAMPrepare);
        if (MSBDG18Types(list, NSSelectorFromString(@"highlightSpecifierWithID:"), "v", @[@"@"])) %init(MSAMHighlight);
#if DEBUG
        if (objc_getClass("PreferencesAppController")) %init(MSAMDebugURL);
#endif
        Class app = objc_getClass("PreferencesAppController");   // (291g, S7: 15-17 only, Settings' URL handler with its types; 18 routes Web Apps links itself)
        if (!MSBDG18Root() && app && (MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@?"])
                                      || MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@"]))) %init(WebAppsLinkAgain);
        if (!MSBDG18Root() && app && (MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@?"])
                                      || MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@"]))) {
            %init(MovedRowLinks);   // (356: outside links to the rows 305 moved, to their new pages)
            if (MSBDG18Types(app, NSSelectorFromString(@"processURL:"), "v", @[@"@"])) %init(MovedRowLinks1);
        }
        Class um = objc_getClass("PSURLManager");   // (291h ADD 3: 15-18, Settings' URL manager with its types: a repeat of a place still up left to it)
        if (um && (MSBDG18Types(um, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@?"])
                   || MSBDG18Types(um, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@"]))) %init(WebAppsRepeat);
    }
    {   // (17, 1.8.9.7: Apple's Multitasking & Gestures row out of the main list while our page shows it -- only where the list's calls and Settings'
        //  URL handler are there with their types, else Apple's row stays and a link could never end on a missing row; as macsettings/SidebarGroups.x)
        BOOL fromMain = NO;
        for (NSNumber *n in MSAMSourcesFor(MSAMOS())) { const MSAMSource *e = &kMSAMSources[n.intValue]; if (e->kind == MSAMPage && e->from && !strcmp(e->from, "PSUIPrefsListController")) fromMain = YES; }
        Class root = objc_getClass("PSUIPrefsListController"), app = objc_getClass("PreferencesAppController"), list = objc_getClass("PSListController");
        if (fromMain && root && app && list && !MSBDG18Root()) {
            BOOL calls = MSBDG18Types(root, @selector(specifiers), "@", @[])
                && MSBDG18Types(list, NSSelectorFromString(@"removeSpecifier:animated:"), "v", @[@"@", @"B"])
                && MSBDG18Types(root, NSSelectorFromString(@"reloadSpecifiers"), "v", @[]);
            BOOL links = MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@?"])
                || MSBDG18Types(app, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), "v", @[@"@", @"B", @"B", @"@"]);
            if (calls && links) {
                gMSAMMainOK = YES;
                %init(MSAM17Links);
                if (MSBDG18Types(app, NSSelectorFromString(@"processURL:"), "v", @[@"@"])) %init(MSAM17Links1);
                if (MSBDG18Types(root, NSSelectorFromString(@"searchResultsCollectionViewController:shouldShowCategory:"), "B", @[@"@", @"@"])
                    && MSBDG18Types(root, NSSelectorFromString(@"searchResultsCollectionViewController:sortCategory1:sortCategory2:"), "q", @[@"@", @"@", @"@"])
                    && MSBDG18Types(root, NSSelectorFromString(@"searchResultsCollectionViewController:iconForCategory:"), "@", @[@"@", @"@"])) %init(MSAM17Search);
                int ts = 0;   // (the Status Bar Style picker's note: the stock status bar on or off)
                notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &ts, dispatch_get_main_queue(), ^(int tok) { MSAMRecheckMain(); });
            } else SBRowLog([NSString stringWithFormat:@"apple rows: Multitasking & Gestures stays in the main list (the list's calls %d, Settings' URL handler %d)", calls, links]);
        }
    }
    if (MSBDG18Root()) { General18TryInit(); _dyld_register_func_for_add_image(General18ImageAdded); dispatch_async(dispatch_get_main_queue(), ^{ Sidebar18Start(); });
        [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18NeedsRows" object:nil queue:nil usingBlock:^(NSNotification *n) { Sidebar18Start(); }];
        int ts18 = 0;   // (0478b: the Status Bar Style picker's note, as on 17: the stock status bar on or off)
        notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &ts18, dispatch_get_main_queue(), ^(int tok) { MSAMRecheckMain(); });
    }   // (iPadOS 18's SwiftUI root; 15-17: the main list's row above)
    static int displays = 0;   // (1.9.5: the Displays row and its page)
    notify_register_dispatch(MSBD_DISPLAY_CHANGED, &displays, dispatch_get_main_queue(), ^(int tok) { DisplaysFollow(); });
    dispatch_async(dispatch_get_main_queue(), ^{ MSBDSettingsRootRecord(MSBDG18Root()); });   // (for links into our pages from outside Settings: common/SettingsRoot.h)
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) { CheckOpenPageRequest(); }];
    int t = 0;
    notify_register_dispatch(kOpenPageState, &t, dispatch_get_main_queue(), ^(int tok) {
        if ([UIApplication sharedApplication].applicationState == UIApplicationStateActive) CheckOpenPageRequest();
    });
}
