// AppleAppRows.x -- 305 (1.9.0.1, KT 16-17 Dec: "The second option"): the Status Bar page's Apple Apps switches, each on its app's own page in
// Settings, with the stored values, keys and defaults they had there:
//   Updates Tab in App Store       App Store's page (StoreSettingsController: a PSListController on 15.6.1 and 16.7.7). 17/18: in General, after
//                                  the search rows -- 18.5's App Store page is a SwiftUI host (MobileStoreSettings.AppStoreSettingsController, a
//                                  PSViewController, no list to add to; read 17 Dec), 17's was not checked (its iPad was not reachable).
//   Hide Large Titles              Display & Brightness (DBSSettingsController: 16.7.7, 18.5), the iPadOS page about how text and titles look.
//   Search Field in Settings,      General (PSGGeneralController), the closest page Settings has for itself: the field is at the top of Settings'
//   Show Tweak Settings in Search  own sidebar, the second row adds the other tweaks' settings to its results (until 1.9.0.1 "Include Tweak Settings").
// Each group goes in once its page has handed out its list, through the page's own insert call, and again whenever the page builds its list anew;
// each page and call is checked first (class, -specifiers, the insert call's types: AARPageOK), anything else: nothing is put in, logged. The rows
// read and write their preferences through a helper of ours (AARPrefs), never the page: plain CFPreferences with the notification each feature
// listens to, as the Status Bar page wrote them (and the crash guard's note of a switch turned on: common/LineSwitch.h MSBDNoteSwitch).
// The Settings search finds them on these pages (common/TweakSpotlight.h MTSOwnRows); old links to them go there (common/SettingsRoot.h).
// MacSettings itself loads only with MacStatusBar on (loader/Loader.c), as the rows were on the Status Bar page only below its switch; switched off
// while Settings runs, the rows go too (AARWanted).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <unistd.h>
#import <mach-o/dyld.h>
#include <stdatomic.h>
#include <substrate.h>
#import "../common/NativeEmbed.h"
#import "../common/IndexGuard.h"   // (what the search's guard switched off, and its words)
@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
+ (instancetype)groupSpecifierWithID:(NSString *)identifier;
- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (long long)cellType;
@property (nonatomic, retain) NSString *identifier;
@property (nonatomic, retain) NSString *name;
@end
@interface PSListController : UIViewController
- (NSMutableArray *)specifiers;
- (void)reloadSpecifier:(PSSpecifier *)specifier animated:(BOOL)animated;
@end
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../common/LineSwitch.h"   // (MSBDNoteSwitch: the crash guard's note of a switch turned on, as on the Status Bar page)
#pragma clang diagnostic pop

static void AARLog(NSString *line) {   // (debug builds: the macsettings log)
#if DEBUG
    if (access("/tmp/macsettings-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/macsettings.log", "a");
    if (f) { fprintf(f, "[appleapprows] %s\n", line.UTF8String); fclose(f); }
#endif
}

typedef NS_ENUM(int, AARPage) { AARStore = 1, AARDisplay = 2, AARGeneral = 3 };
static long AAROS(void) { return (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion; }
// Updates Tab in App Store on App Store's own page: 15/16 (the page is a list there); else in General.
static BOOL AARStoreHasRow(void) { return AAROS() <= 16; }

// ---- reading and writing our rows' preferences (what PSListController does for a specifier with "defaults" and "key") ----
@interface AARPrefs : NSObject
@property (nonatomic, weak) PSListController *page;
@end
static BOOL AARStoredBool(PSSpecifier *spec) {
    NSString *domain = [spec propertyForKey:@"defaults"], *key = [spec propertyForKey:@"key"];
    BOOL on = [[spec propertyForKey:@"default"] boolValue];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]]) return on;
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)key, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) {   // (a 0/1 number too, as the parts accept it)
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue(v);
        else if (CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); on = n != 0; }
        CFRelease(v);
    }
    return on;
}
// Show Tweak Settings in Search adds to the search field's results: greyed while Search Field in Settings is off (as Apple greys a row that depends
// on another switch; as the Status Bar page did), live when that switch changes.
// Read as the search field reads it (macsettings/SidebarSearch.x MSSReadEnabled): never set on, a 0/1 number too (347, the 344 review's 305-F6).
static BOOL AARSearchFieldOn(void) {
    CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macsettings"));
    CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("sidebarSearch"), CFSTR("com.besiktasliseba.macsettings"));
    BOOL on = YES;   // (never set: on)
    if (v && CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue(v);
    else if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 1; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); on = n != 0; }
    if (v) CFRelease(v);
    return on;
}
// Our rows only while MacStatusBar is on, read when a page opens and when it comes back: MacSettings loads only with it on (loader/Loader.c), but it
// can be switched off while Settings runs (the respring later); the Settings search leaves the rows out at once (common/TweakSpotlight.h), the
// pages then too -- until 1.9.0.1 the Status Bar page hid them below its switch at once (347, the 344 review's 305-F6).
static BOOL AARWanted(void) { return MSBDLineEnabled(@"MacStatusBar"); }
BOOL MTSGuardLeftOwnOut(void);   // TweakSearch.x: the guard keeps our own rows out of the search for now
void MTSGuardOwnAgain(void);     // ... and tries again
static void AARSearchFooterFollows(PSListController *page);
// The Settings Search group's footer; first what the search's guard switched off, while it is off (common/IndexGuard.h, 1.9.5).
static NSString *AARSearchFooter(void) {
    NSString *says = TX(@"Search Field in Settings puts a search field at the top of the Settings sidebar, as on a Mac. Show Tweak Settings in Search: Settings search also finds the settings of your other tweaks.");
    BOOL ownOut = MTSGuardLeftOwnOut();
    if (!ownOut) says = [says stringByAppendingString:TX(@" MacStatusBar&Dock's own settings are always found.")];
    else says = [TX(@MSBD_INDEX_OWN_TEXT) stringByAppendingFormat:@"\n\n%@", says];
    return MSBDIndexGuardOff(kMSBDIndexSearch) ? [TX(@MSBD_INDEX_SEARCH_TEXT) stringByAppendingFormat:@"\n\n%@", says] : says;
}
@implementation AARPrefs
- (id)readPreferenceValue:(PSSpecifier *)spec { return @(AARStoredBool(spec)); }
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)spec {
    NSString *domain = [spec propertyForKey:@"defaults"], *key = [spec propertyForKey:@"key"], *note = [spec propertyForKey:@"PostNotification"];
    if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]] || ![value respondsToSelector:@selector(boolValue)]) return;
    BOOL on = [value boolValue];
    MSBDNoteSwitch(domain, key, TXENGLISH(spec, spec.name), AARStoredBool(spec), on);   // (crash guard: LineSwitch.h)
    CFPreferencesSetValue((__bridge CFStringRef)key, on ? kCFBooleanTrue : kCFBooleanFalse, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if ([note isKindOfClass:[NSString class]] && note.length) notify_post(note.UTF8String);
    AARLog([NSString stringWithFormat:@"%@ %@ = %d", domain, key, on]);
    PSListController *page = self.page;
    if ([key isEqualToString:@"sidebarSearch"] && on) MTSGuardOwnAgain();   // (our own rows left out by the search's guard: tried again)
    if ([key hasPrefix:@"sidebar"]) AARSearchFooterFollows(page);
    if ([key isEqualToString:@"sidebarSearch"]) {   // (Show Tweak Settings in Search follows it)
        NSArray *specs = page ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(specifiers)) : nil;
        for (PSSpecifier *sp in specs) {
            if (![[sp identifier] isEqual:@"SEARCH_TWEAK_SETTINGS"] || ![sp propertyForKey:@"msbdAppleAppRow"]) continue;
            [sp setProperty:@(on) forKey:@"enabled"];
            if ([page respondsToSelector:@selector(reloadSpecifier:animated:)]) [page reloadSpecifier:sp animated:YES];
        }
    }
}
@end

// ---- the rows (the Status Bar page's of 1.9.0, row for row: the same labels -- but the one KT renamed --, keys, defaults and notifications; ----
// ---- identifiers of their own now, 1.9.0's were the labels) ----
#define kAARSwitchCell 6
static PSSpecifier *AARSwitch(AARPrefs *prefs, NSString *label, NSString *ident, NSString *domain, NSString *key, BOOL def, NSString *note) {
    PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:TX(label) target:prefs set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:Nil cell:kAARSwitchCell edit:Nil];
    s.identifier = ident;
    [s setProperty:ident forKey:@"id"];
    [s setProperty:domain forKey:@"defaults"];
    [s setProperty:key forKey:@"key"];
    [s setProperty:@(def) forKey:@"default"];
    [s setProperty:note forKey:@"PostNotification"];
    [s setProperty:@YES forKey:@"msbdAppleAppRow"];   // (marks it as ours: -setPreferenceValue: above looks only at ours)
    TXKEEPNAME(s, label);
    return s;
}
static PSSpecifier *AARGroup(NSString *ident, NSString *title, NSString *footer) {
    PSSpecifier *g = [PSSpecifier groupSpecifierWithID:ident];
    if (title) g.name = title;
    if (footer) [g setProperty:footer forKey:@"footerText"];
    return g;
}
static NSArray *AARUpdatesTabRows(AARPrefs *p, BOOL titled) {
    return @[AARGroup(@"MSBD_APPSTORE_GROUP", titled ? TX(@"App Store") : nil, TX(@"The Updates tab replaces the Arcade tab.")),
             AARSwitch(p, TXN(@"Updates Tab in App Store"), @"MSBD_APPSTORE_UPDATES_TAB", @"com.besiktasliseba.macstatusbar", @"appStoreUpdatesTab", YES, @"com.besiktasliseba.macstatusbar/prefsChanged")];
}
static NSArray *AARRows(AARPage kind, AARPrefs *p) {
    switch (kind) {
        case AARStore: return AARStoreHasRow() ? AARUpdatesTabRows(p, NO) : @[];
        case AARDisplay:
            return @[AARGroup(@"MSBD_LARGE_TITLES_GROUP", nil, TX(@"Apple's apps, such as Notes, Mail and Files, show a compact title bar instead of a large title, as on a Mac. Applies the next time an app opens.")),
                     AARSwitch(p, TXN(@"Hide Large Titles"), @"MSBD_HIDE_LARGE_TITLES", @"com.besiktasliseba.maclargetitles", @"enabled", YES, @"com.besiktasliseba.maclargetitles/prefsChanged")];
        case AARGeneral: {
            if (AAROS() >= 18) return AARUpdatesTabRows(p, YES);   // (iPadOS 18's Settings is SwiftUI and has its own search field: SidebarSearch.x and TweakSearch.x hook nothing there, so the two switches did nothing)
            PSSpecifier *tweaks = AARSwitch(p, TXN(@"Show Tweak Settings in Search"), @"SEARCH_TWEAK_SETTINGS", @"com.besiktasliseba.macsettings", @"sidebarTweaks", NO, @"com.besiktasliseba.macsettings/searchChanged");
            [tweaks setProperty:@(AARSearchFieldOn()) forKey:@"enabled"];
            NSArray *rows = @[AARGroup(@"MSBD_SETTINGS_SEARCH_GROUP", TX(@"Settings Search"), AARSearchFooter()),
                              AARSwitch(p, TXN(@"Search Field in Settings"), @"MSBD_SIDEBAR_SEARCH", @"com.besiktasliseba.macsettings", @"sidebarSearch", YES, @"com.besiktasliseba.macsettings/searchChanged"),
                              tweaks];
            return AARStoreHasRow() ? rows : [rows arrayByAddingObjectsFromArray:AARUpdatesTabRows(p, YES)];
        }
    }
    return @[];
}

// ---- the pages ----
// (a method's return and argument types, offsets aside, as expected)
static BOOL AARTypes(Class c, SEL sel, const char *ret, NSArray<NSString *> *args) {
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    BOOL ok = m && method_getNumberOfArguments(m) == args.count + 2;
    if (ok) { char r[16] = {0}; method_getReturnType(m, r, sizeof(r)); ok = strcmp(r, ret) == 0; }
    for (NSUInteger i = 0; ok && i < args.count; i++) { char a[16] = {0}; method_getArgumentType(m, (unsigned)(i + 2), a, sizeof(a)); ok = strcmp(a, args[i].UTF8String) == 0; }
    return ok;
}
// (PSListController or made from it, by the runtime's plain calls: AARInstall runs inside dyld's add-image callback, where a message to the class
//  just loaded would run its +initialize -- the repo's other parts send nothing there; 347, the 344 review's 305-F5)
static BOOL AARIsListPage(Class c) {
    Class list = objc_getClass("PSListController");
    for (Class k = c; k && list; k = class_getSuperclass(k)) if (k == list) return YES;
    return NO;
}
static BOOL AARPageOK(Class c) {
    return c && AARIsListPage(c) && AARTypes(c, @selector(specifiers), "@", @[])
        && AARTypes(c, NSSelectorFromString(@"insertContiguousSpecifiers:atIndex:animated:"), "v", @[@"@", @"q", @"B"])
        && AARTypes(c, NSSelectorFromString(@"removeContiguousSpecifiers:animated:"), "v", @[@"@", @"B"]);
}
static const char *const kAARClassNames[] = { NULL, "StoreSettingsController", "DBSSettingsController", "PSGGeneralController" };
// The page this is: exactly one of the three classes (a subclass of one is another page: nothing of ours there). The class the page says it is: a page
// observed by key-value observing has the runtime's class made under its own, NSKVONotifying_<class> (347, the 344 review's 305-F4).
static AARPage AARKindOf(id page) {
    Class pc = [page class];
    for (int k = AARStore; k <= AARGeneral; k++) {
        Class c = objc_getClass(kAARClassNames[k]);
        if (c && pc == c) return (AARPage)k;
    }
    return 0;
}
static const void *kAARPrefsKey = &kAARPrefsKey, *kAARTriedKey = &kAARTriedKey, *kAAROursKey = &kAAROursKey, *kAARQueuedKey = &kAARQueuedKey;
// Where our group goes: App Store and Display & Brightness at the end of the page; General after its keyboard and language group (Apple's rows by
// their identifiers, never a fixed index), else before its last group (Shut Down), else at the end.
static NSUInteger AARIndex(AARPage kind, NSArray *specs) {
    if (kind != AARGeneral) return specs.count;
    NSArray *anchors = @[@"DICTIONARY", @"Dictionary", @"INTERNATIONAL", @"FONTS", @"Fonts", @"KEYBOARDS", @"Keyboard"];
    NSUInteger anchor = NSNotFound, lastGroup = NSNotFound;
    for (NSUInteger i = 0; i < specs.count; i++) {
        PSSpecifier *sp = specs[i];
        if ([sp respondsToSelector:@selector(cellType)] && [sp cellType] == 0) lastGroup = i;
        id ident = [sp respondsToSelector:@selector(identifier)] ? [sp identifier] : nil;
        if (anchor == NSNotFound && [ident isKindOfClass:[NSString class]] && [anchors containsObject:ident]) anchor = i;
    }
    if (anchor != NSNotFound) {
        for (NSUInteger i = anchor + 1; i < specs.count; i++) { PSSpecifier *sp = specs[i]; if ([sp respondsToSelector:@selector(cellType)] && [sp cellType] == 0) return i; }
        return specs.count;
    }
    return lastGroup != NSNotFound && lastGroup > 0 ? lastGroup : specs.count;
}
// The search's guard can act while General is open (its late look, 8 s after Settings' start: TweakSearch.x): the open page follows, switch and footer.
static __weak PSListController *gAARGeneralPage;
static void AARHearGuard(PSListController *page) {
    gAARGeneralPage = page;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        int t = 0;
        notify_register_dispatch(MSBD_INDEX_PAGE_NOTE, &t, dispatch_get_main_queue(), ^(int token) { AARSearchFooterFollows(gAARGeneralPage); });
    });
}
// Puts our group into the page once it has handed out its list. Only on the main thread.
static void AARInsert(PSListController *page) {
    AARPage kind = AARKindOf(page);
    if (!kind || !AARPageOK([page class])) return;
    NSArray *specs = ((id (*)(id, SEL))objc_msgSend)(page, @selector(specifiers));
    if (![specs isKindOfClass:[NSArray class]]) return;
    // (as for the main list since GitHub #27, common/MainListRows.h: never into a list the page has not filled in yet; the page's next -specifiers
    //  tries again, at once: no try made. Not its first-row rule: an Apple page need not start with a group, and the row must never be out of reach)
    if (!specs.count) return;
    NSArray *ours = objc_getAssociatedObject(page, kAAROursKey);
    if (ours.count && [specs containsObject:ours.firstObject]) return;
    objc_setAssociatedObject(page, kAARTriedKey, @([NSDate timeIntervalSinceReferenceDate]), OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (a try: the next a second later)
    if (!AARWanted()) return;
    @try {
        AARPrefs *prefs = objc_getAssociatedObject(page, kAARPrefsKey);
        if (!prefs) { prefs = [AARPrefs new]; prefs.page = page; objc_setAssociatedObject(page, kAARPrefsKey, prefs, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        NSArray *rows = AARRows(kind, prefs);
        if (!rows.count) return;
        NSUInteger at = AARIndex(kind, specs);
        ((void (*)(id, SEL, id, long long, BOOL))objc_msgSend)(page, NSSelectorFromString(@"insertContiguousSpecifiers:atIndex:animated:"), rows, (long long)at, NO);
        objc_setAssociatedObject(page, kAAROursKey, rows, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (kind == AARGeneral) AARHearGuard(page);
        AARLog([NSString stringWithFormat:@"%@: %lu row(s) of ours put at %lu of %lu", NSStringFromClass([page class]), (unsigned long)rows.count, (unsigned long)at, (unsigned long)specs.count]);
    } @catch (NSException *e) { AARLog([NSString stringWithFormat:@"%@: insert failed: %@", NSStringFromClass([page class]), e.reason]); }
}

// The search guard's line comes or goes on an open General page: our group taken out and put back with the footer of now (a group's footer is laid out
// once), a moment later, when the switch that was tapped has moved. Nothing to do while the footer says what it should.
static void AARTakeOut(id page) {
    NSArray *specs = ((id (*)(id, SEL))objc_msgSend)(page, @selector(specifiers)), *ours = objc_getAssociatedObject(page, kAAROursKey);
    NSMutableArray *present = [NSMutableArray array];
    if ([specs isKindOfClass:[NSArray class]]) for (PSSpecifier *sp in ours) if ([specs containsObject:sp]) [present addObject:sp];
    objc_setAssociatedObject(page, kAAROursKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!present.count || !AARPageOK([page class])) return;
    @try { ((void (*)(id, SEL, id, BOOL))objc_msgSend)(page, NSSelectorFromString(@"removeContiguousSpecifiers:animated:"), present, NO); }
    @catch (NSException *e) { AARLog([NSString stringWithFormat:@"%@: remove failed: %@", NSStringFromClass([page class]), e.reason]); }
}
static BOOL AARSearchFooterStale(id page) {
    for (PSSpecifier *sp in objc_getAssociatedObject(page, kAAROursKey)) if ([[sp identifier] isEqual:@"MSBD_SETTINGS_SEARCH_GROUP"]) return ![[sp propertyForKey:@"footerText"] isEqual:AARSearchFooter()];
    return NO;
}
static void AARSearchFooterFollows(PSListController *page) {
    if (!page || !AARSearchFooterStale(page)) return;
    __weak PSListController *weakPage = page;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        PSListController *l = weakPage;
        if (!l || !AARSearchFooterStale(l)) return;
        AARTakeOut(l);
        AARInsert(l);
    });
}

static IMP gAAROrigSpecifiers[4], gAAROrigWillAppear[4], gAAROrigSetSpecifiers[4];
// (once the list is handed out, on the next turn of the main loop. Asked for again and again while it is built: one try on its way at a time, a
//  second after the last try at the earliest -- put off then, never dropped: a list handed out empty first, or built anew within that second
//  (reloadSpecifiers), still gets our rows; 347, the 344 review's 305-F1. A list handed out empty is no try: the next list is looked at at once)
static id AARAfterSpecifiers(id self, id specs) {
    if (![specs isKindOfClass:[NSArray class]] || MSNEIsEmbedded(self)) return specs;   // (a page one of ours makes for its rows is never shown)
    NSArray *ours = objc_getAssociatedObject(self, kAAROursKey);
    if (ours.count && [specs containsObject:ours.firstObject]) return specs;
    if (objc_getAssociatedObject(self, kAARQueuedKey)) return specs;
    NSTimeInterval since = [NSDate timeIntervalSinceReferenceDate] - [objc_getAssociatedObject(self, kAARTriedKey) doubleValue], wait = 0;
    if (objc_getAssociatedObject(self, kAARTriedKey) && since >= 0 && since < 1.0) wait = 1.0 - since;
    objc_setAssociatedObject(self, kAARQueuedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak PSListController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        PSListController *l = weakSelf;
        if (!l) return;
        AARInsert(l);   // (its own -specifiers call finds this try still on its way: no second one)
        objc_setAssociatedObject(l, kAARQueuedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    });
    return specs;
}
// (back on the page: its list asked for -- through our hook: one without our rows gets them --; MacStatusBar switched off meanwhile: our rows taken
//  out; else our switches show what is stored now -- changed elsewhere meanwhile, Show Tweak Settings in Search greyed or not)
static void AARWillAppear(id self) {
    NSArray *specs = ((id (*)(id, SEL))objc_msgSend)(self, @selector(specifiers));
    NSArray *ours = objc_getAssociatedObject(self, kAAROursKey);
    if (!ours.count || ![specs isKindOfClass:[NSArray class]]) return;
    if (!AARWanted()) {
        AARTakeOut(self);
        return;
    }
    AARSearchFooterFollows((PSListController *)self);   // (what the search's guard switched off, or no longer)
    for (PSSpecifier *sp in ours) {
        if (![specs containsObject:sp] || [sp cellType] != kAARSwitchCell) continue;
        if ([[sp identifier] isEqual:@"SEARCH_TWEAK_SETTINGS"]) [sp setProperty:@(AARSearchFieldOn()) forKey:@"enabled"];
        if ([self respondsToSelector:@selector(reloadSpecifier:animated:)]) [(PSListController *)self reloadSpecifier:sp animated:NO];
    }
}
#define AAR_HOOKS(k) \
static id AARSpecifiers##k(id self, SEL _cmd) { return AARAfterSpecifiers(self, ((id (*)(id, SEL))gAAROrigSpecifiers[k])(self, _cmd)); } \
static void AARViewWillAppear##k(id self, SEL _cmd, BOOL animated) { ((void (*)(id, SEL, BOOL))gAAROrigWillAppear[k])(self, _cmd, animated); AARWillAppear(self); } \
static void AARSetSpecifiers##k(id self, SEL _cmd, id specs) { ((void (*)(id, SEL, id))gAAROrigSetSpecifiers[k])(self, _cmd, specs); AARAfterSpecifiers(self, specs); }
AAR_HOOKS(1)
AAR_HOOKS(2)
AAR_HOOKS(3)
static const IMP kAARSpecifierHooks[4] = { NULL, (IMP)AARSpecifiers1, (IMP)AARSpecifiers2, (IMP)AARSpecifiers3 };
static const IMP kAARWillAppearHooks[4] = { NULL, (IMP)AARViewWillAppear1, (IMP)AARViewWillAppear2, (IMP)AARViewWillAppear3 };
static const IMP kAARSetSpecifiersHooks[4] = { NULL, (IMP)AARSetSpecifiers1, (IMP)AARSetSpecifiers2, (IMP)AARSetSpecifiers3 };

// Installed once each page's class is there (General's comes with Settings, the others with their bundles, loaded when their page first opens):
// looked for as each image is added, and once more on the main queue after it (a class that comes with an image is not always there yet while
// dyld tells of that image: AppleGroups18.x). Claimed with an atomic compare-and-swap, never a lock (inside dyld's add-image callback).
static atomic_int gAARClaimed[4];
static void AARInstall(void) {
    for (int k = AARStore; k <= AARGeneral; k++) {
        if (atomic_load_explicit(&gAARClaimed[k], memory_order_acquire)) continue;
        if (k == AARStore && !AARStoreHasRow()) { atomic_store(&gAARClaimed[k], 1); continue; }   // (17/18: the row is in General)
        Class c = objc_getClass(kAARClassNames[k]);
        int expected = 0;
        if (!c || !atomic_compare_exchange_strong(&gAARClaimed[k], &expected, 1)) continue;
        if (!AARPageOK(c)) { AARLog([NSString stringWithFormat:@"%s is not as expected: our rows stay out", kAARClassNames[k]]); continue; }
        MSHookMessageEx(c, @selector(specifiers), kAARSpecifierHooks[k], &gAAROrigSpecifiers[k]);
        // (-viewWillAppear: is UIViewController's when the page has none of its own: added on the page's class only, so nothing else changes)
        Method m = class_getInstanceMethod(c, @selector(viewWillAppear:));
        if (class_addMethod(c, @selector(viewWillAppear:), kAARWillAppearHooks[k], method_getTypeEncoding(m))) gAAROrigWillAppear[k] = method_getImplementation(m);
        else MSHookMessageEx(c, @selector(viewWillAppear:), kAARWillAppearHooks[k], &gAAROrigWillAppear[k]);
        // (356, P6 on 16.7.7: App Store's page builds its list anew with -setSpecifiers: a moment after it handed it out -- StoreSettingsController's
        //  own reload, 0.1 s after the first list in the probe --, which never asks -specifiers again: our group went with the old list and never
        //  came back. A list set that way gets our group as a list handed out does. PSListController's -setSpecifiers: when the page has none of
        //  its own: added on the page's class only, as -viewWillAppear: above; its types checked first, else as before)
        SEL setSel = sel_registerName("setSpecifiers:");
        Method sm = AARTypes(c, setSel, "v", @[@"@"]) ? class_getInstanceMethod(c, setSel) : NULL;
        if (sm && class_addMethod(c, setSel, kAARSetSpecifiersHooks[k], method_getTypeEncoding(sm))) gAAROrigSetSpecifiers[k] = method_getImplementation(sm);
        else if (sm) MSHookMessageEx(c, setSel, kAARSetSpecifiersHooks[k], &gAAROrigSetSpecifiers[k]);
        AARLog([NSString stringWithFormat:@"%s: our rows go in", kAARClassNames[k]]);
    }
}
static BOOL AARAllClaimed(void) {
    for (int k = AARStore; k <= AARGeneral; k++) if (!atomic_load_explicit(&gAARClaimed[k], memory_order_acquire)) return NO;
    return YES;
}
static void AARImageAdded(const struct mach_header *mh, intptr_t slide) {
    if (AARAllClaimed()) return;
    AARInstall();
    static atomic_int queued = 0;   // (one look on the main queue for a burst of images)
    int expected = 0;
    if (!AARAllClaimed() && atomic_compare_exchange_strong(&queued, &expected, 1)) dispatch_async(dispatch_get_main_queue(), ^{ atomic_store(&queued, 0); AARInstall(); });
}
%ctor {
    long os = AAROS();
    if (os < 15 || os > 18) return;   // (the versions these pages were read on)
    _dyld_register_func_for_add_image(AARImageAdded);
}
