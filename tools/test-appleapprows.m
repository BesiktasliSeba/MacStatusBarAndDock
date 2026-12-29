// test-appleapprows.m -- built by test-appleapprows.sh with macsettings/AppleAppRows.x itself (as AppleAppRows.m) and stand-ins: Preferences' list
// pages (a page hands out its list; inserts and removes go into it), the three Apple pages' classes (StoreSettingsController, DBSSettingsController,
// PSGGeneralController: each notes when its +initialize runs), the preferences and notifications in memory.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <unistd.h>
#import <mach-o/dyld.h>
#include <stdatomic.h>

static long gAARTestOS = 16;
BOOL gAARTestBarLine = YES;
static NSMutableDictionary<NSString *, NSMutableDictionary *> *gPrefs;
static NSMutableArray<NSString *> *gPosted;
static CFPropertyListRef TCopyValue(CFStringRef key, CFStringRef app, CFStringRef user, CFStringRef host) {
    id v = gPrefs[(__bridge NSString *)app][(__bridge NSString *)key];
    return v ? CFBridgingRetain(v) : NULL;
}
static CFPropertyListRef TCopyAppValue(CFStringRef key, CFStringRef app) { return TCopyValue(key, app, NULL, NULL); }
static Boolean TSync(CFStringRef app, CFStringRef user, CFStringRef host) { return true; }
static Boolean TAppSync(CFStringRef app) { return true; }
static void TSetValue(CFStringRef key, CFPropertyListRef value, CFStringRef app, CFStringRef user, CFStringRef host) {
    NSString *d = (__bridge NSString *)app;
    if (!gPrefs[d]) gPrefs[d] = [NSMutableDictionary dictionary];
    gPrefs[d][(__bridge NSString *)key] = (__bridge id)value;
}
static uint32_t TNotifyPost(const char *name) { [gPosted addObject:@(name)]; return 0; }
#define CFPreferencesCopyValue TCopyValue
#define CFPreferencesCopyAppValue TCopyAppValue
#define CFPreferencesSynchronize TSync
#define CFPreferencesAppSynchronize TAppSync
#define CFPreferencesSetValue TSetValue
#define notify_post TNotifyPost
static NSMutableDictionary<NSString *, void (^)(int)> *gHeard;   // (what the file listens to)
static uint32_t TNotifyRegister(const char *name, int *token, dispatch_queue_t q, void (^block)(int)) { if (!gHeard) gHeard = [NSMutableDictionary dictionary]; gHeard[@(name)] = [block copy]; *token = 1; return 0; }
#define notify_register_dispatch TNotifyRegister

static BOOL gTestOwnOut; static int gTestOwnAgain;   // (TweakSearch.x's two answers, tools/test-indexguard.sh)
#import "macsettings/AppleAppRows.m"
BOOL MTSGuardLeftOwnOut(void) { return gTestOwnOut; }
void MTSGuardOwnAgain(void) { gTestOwnAgain++; gTestOwnOut = NO; }

#undef notify_post
static int gN, gFail;
static void Expect(BOOL ok, NSString *what) { gN++; if (!ok) gFail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- Preferences' stand-ins ----
@interface PSSpecifier () { NSMutableDictionary *_p; @public long long _cell; } @end
@implementation PSSpecifier
@synthesize identifier = _identifier, name = _name;
- (instancetype)init { if ((self = [super init])) _p = [NSMutableDictionary dictionary]; return self; }
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit {
    PSSpecifier *s = [self new]; s.name = name; s->_cell = cell; return s;
}
+ (instancetype)groupSpecifierWithID:(NSString *)identifier { PSSpecifier *s = [self new]; s.identifier = identifier; s->_cell = 0; return s; }
- (id)propertyForKey:(NSString *)key { return _p[key]; }
- (void)setProperty:(id)value forKey:(NSString *)key { if (value) _p[key] = value; else [_p removeObjectForKey:key]; }
- (long long)cellType { return _cell; }
@end
@implementation UIViewController
- (void)viewWillAppear:(BOOL)animated {}
@end
static int gInserts;
@interface PSListController () { @public NSMutableArray *_specs; NSArray *(^_rebuild)(void); } @end
@implementation PSListController
- (NSMutableArray *)specifiers { if (_rebuild) _specs = [_rebuild() mutableCopy]; return _specs; }   // (_rebuild: a page that builds its list at every call)
- (void)reloadSpecifier:(PSSpecifier *)specifier animated:(BOOL)animated {}
- (void)insertContiguousSpecifiers:(NSArray *)specs atIndex:(long long)at animated:(bool)animated {
    gInserts++;
    [_specs insertObjects:specs atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange((NSUInteger)at, specs.count)]];
}
- (void)removeContiguousSpecifiers:(NSArray *)specs animated:(bool)animated { [_specs removeObjectsInArray:specs]; }
- (void)setSpecifiers:(NSArray *)specs { _specs = [specs mutableCopy]; }   // (as PSListController's: the list replaced, -specifiers not asked)
@end
static atomic_int gInitialized[4];   // (a page class's +initialize has run)
@interface StoreSettingsController : PSListController @end
@implementation StoreSettingsController + (void)initialize { if (self == objc_getClass("StoreSettingsController")) atomic_store(&gInitialized[1], 1); } @end
@interface DBSSettingsController : PSListController @end
@implementation DBSSettingsController + (void)initialize { if (self == objc_getClass("DBSSettingsController")) atomic_store(&gInitialized[2], 1); } @end
@interface PSGGeneralController : PSListController @end
@implementation PSGGeneralController + (void)initialize { if (self == objc_getClass("PSGGeneralController")) atomic_store(&gInitialized[3], 1); } @end
@interface PSGGeneralSubController : PSGGeneralController @end   // (another page made from General's class: nothing of ours there)
@implementation PSGGeneralSubController @end
@interface TObserver : NSObject @end
@implementation TObserver
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {}
@end

static PSSpecifier *Row(NSString *ident, long long cell) { PSSpecifier *s = [PSSpecifier new]; s.identifier = ident; s->_cell = cell; return s; }
static NSArray *GeneralRows(void) {   // (General's list, in short: About ... Keyboard, Fonts, Language & Region, Dictionary ... Shut Down)
    return @[Row(@"ABOUT_GROUP", 0), Row(@"ABOUT", 2), Row(@"KEYBOARDS_GROUP", 0), Row(@"KEYBOARDS", 2), Row(@"FONTS", 2), Row(@"INTERNATIONAL", 2),
             Row(@"DICTIONARY", 2), Row(@"RESET_GROUP", 0), Row(@"Reset", 2), Row(@"SHUTDOWN_GROUP", 0), Row(@"SHUTDOWN", 13)];
}
static NSArray *DisplayRows(void) { return @[Row(@"APPEARANCE_GROUP", 0), Row(@"APPEARANCE", 6), Row(@"BRIGHTNESS_GROUP", 0), Row(@"BRIGHTNESS", 5)]; }
static PSListController *Page(const char *cls, NSArray *rows) { PSListController *p = [objc_getClass(cls) new]; p->_specs = [rows mutableCopy]; return p; }
static NSUInteger Count(PSListController *p, NSString *ident) { NSUInteger n = 0; for (PSSpecifier *s in p->_specs) if ([s.identifier isEqual:ident]) n++; return n; }
static PSSpecifier *Find(PSListController *p, NSString *ident) { for (PSSpecifier *s in p->_specs) if ([s.identifier isEqual:ident]) return s; return nil; }
static void Spin(double seconds) {   // (the main loop turns: the page's dispatch_async / dispatch_after blocks run)
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0) CFRunLoopRunInMode(kCFRunLoopDefaultMode, MIN(0.02, MAX(0.001, [until timeIntervalSinceNow])), false);
}
static id Specifiers(PSListController *p) { return ((id (*)(id, SEL))objc_msgSend)(p, @selector(specifiers)); }

int main(void) {
    @autoreleasepool {
        gPrefs = [NSMutableDictionary dictionary];
        gPosted = [NSMutableArray array];
        [[NSRunLoop mainRunLoop] addTimer:[NSTimer timerWithTimeInterval:3600 repeats:YES block:^(NSTimer *t) {}] forMode:NSDefaultRunLoopMode];   // (the loop never empty)

        // 305-F5: put in from dyld's add-image callback (as when a page's bundle loads): the page classes checked and hooked there, by the runtime's
        // plain calls -- no message to a page's class, whose +initialize would then run inside dyld's callback.
        AARImageAdded(NULL, 0);
        Expect(!atomic_load(&gInitialized[1]) && !atomic_load(&gInitialized[2]) && !atomic_load(&gInitialized[3]),
               @"305-F5: the install inside dyld's add-image callback runs no page class's +initialize (no message to the class)");
        Class gen = objc_getClass("PSGGeneralController"), list = objc_getClass("PSListController");
        BOOL hooked = YES;
        for (int k = 1; k <= 3; k++) hooked = hooked && method_getImplementation(class_getInstanceMethod(objc_getClass(kAARClassNames[k]), @selector(specifiers))) != method_getImplementation(class_getInstanceMethod(list, @selector(specifiers)));
        Expect(hooked && atomic_load(&gAARClaimed[1]) && atomic_load(&gAARClaimed[2]) && atomic_load(&gAARClaimed[3]),
               @"  ... and still hooked inside the callback itself (a page made in the same turn as its bundle's load gets our rows)");
        Spin(0.05);

        // a filled list: our group on the next turn, in General after the keyboard / language group (before Reset), once
        PSListController *g = Page("PSGGeneralController", GeneralRows());
        Specifiers(g); Spin(0.05);
        NSUInteger at = [g->_specs indexOfObject:Find(g, @"MSBD_SETTINGS_SEARCH_GROUP")], reset = [g->_specs indexOfObject:Find(g, @"RESET_GROUP")];
        Expect(Count(g, @"MSBD_SETTINGS_SEARCH_GROUP") == 1 && Count(g, @"MSBD_SIDEBAR_SEARCH") == 1 && Count(g, @"SEARCH_TWEAK_SETTINGS") == 1 && at != NSNotFound && at + 3 == reset,
               @"General: Settings Search's group put in once, on the next turn, after the keyboard / language group");
        Specifiers(g); Spin(0.05);
        Expect(Count(g, @"MSBD_SETTINGS_SEARCH_GROUP") == 1, @"  ... asked again: not put in twice");

        // 305-F1 (1): the list handed out empty first, filled within the second
        PSListController *e = Page("PSGGeneralController", @[]);
        Specifiers(e); Spin(0.05);
        Expect(Count(e, @"MSBD_SIDEBAR_SEARCH") == 0, @"a list handed out empty: nothing put in (GitHub #27's rule)");
        e->_specs = [GeneralRows() mutableCopy];
        Specifiers(e); Spin(1.3);
        Expect(Count(e, @"MSBD_SIDEBAR_SEARCH") == 1, @"305-F1: the list handed out empty first and filled within a second: our rows go in (the empty try holds nothing off)");

        // 305-F1 (2): the page builds its list anew within the second after our insert (reloadSpecifiers)
        PSListController *r = Page("PSGGeneralController", GeneralRows());
        Specifiers(r); Spin(0.05);
        BOOL first = Count(r, @"MSBD_SIDEBAR_SEARCH") == 1;
        r->_specs = [GeneralRows() mutableCopy];
        Specifiers(r); Spin(1.3);
        Expect(first && Count(r, @"MSBD_SIDEBAR_SEARCH") == 1 && Count(r, @"MSBD_SETTINGS_SEARCH_GROUP") == 1,
               @"305-F1: the list built anew within a second of our insert: our rows back (a second later at most), once");
        // ... and bounded: a page that builds its list at every call, asked every 10 ms for 2.5 s, gets one try a second at most
        PSListController *b = Page("PSGGeneralController", GeneralRows());
        b->_rebuild = ^NSArray *{ return GeneralRows(); };
        int before = gInserts;
        NSDate *until = [NSDate dateWithTimeIntervalSinceNow:2.5];
        while ([until timeIntervalSinceNow] > 0) { Specifiers(b); Spin(0.01); }
        int during = gInserts - before;
        Spin(1.2); int after = gInserts - before - during;
        Spin(1.2); int later = gInserts - before - during - after;
        Expect(during >= 2 && during <= 4 && after <= 1 && later == 0,
               [NSString stringWithFormat:@"  ... a page that builds its list at every call: one try a second at most (%d in 2.5 s, %d after, %d later), none once it stops asking", during, after, later]);
        b->_rebuild = nil;

        // 305-F4: a page observed by key-value observing (its class the runtime's NSKVONotifying_ one): still the page it is
        PSListController *d = Page("DBSSettingsController", DisplayRows());
        TObserver *obs = [TObserver new];
        [d addObserver:obs forKeyPath:@"title" options:0 context:NULL];
        BOOL kvo = object_getClass(d) != objc_getClass("DBSSettingsController") && [d class] == objc_getClass("DBSSettingsController");
        Specifiers(d); Spin(0.05);
        Expect(kvo && Count(d, @"MSBD_HIDE_LARGE_TITLES") == 1 && [d->_specs indexOfObject:Find(d, @"MSBD_LARGE_TITLES_GROUP")] == DisplayRows().count,
               @"305-F4: Display & Brightness observed by key-value observing (NSKVONotifying_): Hide Large Titles still put in, at the end");
        [d removeObserver:obs forKeyPath:@"title"];
        PSListController *sub = Page("PSGGeneralSubController", GeneralRows());
        Specifiers(sub); Spin(0.05);
        Expect(Count(sub, @"MSBD_SIDEBAR_SEARCH") == 0, @"  ... but a page of a class made from General's: nothing of ours (exactly the three classes)");

        // App Store on 15/16; on 17/18 its group in General
        PSListController *st = Page("StoreSettingsController", DisplayRows());
        Specifiers(st); Spin(0.05);
        Expect(Count(st, @"MSBD_APPSTORE_UPDATES_TAB") == 1, @"15/16: Updates Tab in App Store on App Store's page");
        // 356 (P6, the RC 1 pass on 16.7.7): App Store's page sets its list anew 0.1 s after handing it out (StoreSettingsController's own reload,
        // measured on 16.7.7); our group must come back with the new list, once, at its end
        ((void (*)(id, SEL, id))objc_msgSend)(st, sel_registerName("setSpecifiers:"), DisplayRows());
        BOOL goneAtOnce = Count(st, @"MSBD_APPSTORE_UPDATES_TAB") == 0;
        Spin(1.3);
        Expect(goneAtOnce && Count(st, @"MSBD_APPSTORE_UPDATES_TAB") == 1 && Count(st, @"MSBD_APPSTORE_GROUP") == 1
               && [st->_specs indexOfObject:Find(st, @"MSBD_APPSTORE_GROUP")] == DisplayRows().count,
               @"356: the page sets its list anew (-setSpecifiers:, App Store on 16.7.7): our group comes back with the new list, once, at its end");
        ((void (*)(id, SEL, id))objc_msgSend)(st, sel_registerName("setSpecifiers:"), [st->_specs copy]); Spin(1.3);
        Expect(Count(st, @"MSBD_APPSTORE_UPDATES_TAB") == 1, @"  ... a list set again that already has it: not put in twice");
        gAARTestOS = 18;
        PSListController *g18 = Page("PSGGeneralController", GeneralRows());
        Specifiers(g18); Spin(0.05);
        Expect(Count(g18, @"MSBD_APPSTORE_UPDATES_TAB") == 1 && Count(g18, @"MSBD_SIDEBAR_SEARCH") == 0 && Count(g18, @"MSBD_SETTINGS_SEARCH_GROUP") == 0, @"18: Updates Tab in App Store in General, no Settings Search group (nothing there answers its switches)");
        gAARTestOS = 17;
        PSListController *g17 = Page("PSGGeneralController", GeneralRows());
        Specifiers(g17); Spin(0.05);
        Expect(Count(g17, @"MSBD_APPSTORE_UPDATES_TAB") == 1 && Count(g17, @"MSBD_SIDEBAR_SEARCH") == 1, @"17: Updates Tab in App Store in General, with Settings Search");
        gAARTestOS = 16;

        // 305-F6 (1): Show Tweak Settings in Search greyed while Search Field in Settings is off, stored as a switch writes it or as a number
        NSDictionary *cases = @{@"never set": [NSNull null], @"true": (__bridge id)kCFBooleanTrue, @"false": (__bridge id)kCFBooleanFalse, @"number 0": @0, @"number 1": @1};
        NSDictionary *want = @{@"never set": @YES, @"true": @YES, @"false": @NO, @"number 0": @NO, @"number 1": @YES};
        for (NSString *c in @[@"never set", @"true", @"false", @"number 1", @"number 0"]) {
            gPrefs[@"com.besiktasliseba.macsettings"] = [NSMutableDictionary dictionary];
            if (cases[c] != [NSNull null]) gPrefs[@"com.besiktasliseba.macsettings"][@"sidebarSearch"] = cases[c];
            PSListController *p = Page("PSGGeneralController", GeneralRows());
            Specifiers(p); Spin(0.05);
            id enabled = [Find(p, @"SEARCH_TWEAK_SETTINGS") propertyForKey:@"enabled"];
            Expect([enabled isEqual:want[c]], [NSString stringWithFormat:@"%@Search Field in Settings stored %@: Show Tweak Settings in Search %@",
                                              [c isEqualToString:@"number 0"] ? @"305-F6: " : @"", c, [want[c] boolValue] ? @"on to use" : @"greyed"]);
        }
        // ... live when Search Field in Settings is switched; the row writes as the Status Bar page did (the switch's value, its notification)
        gPrefs[@"com.besiktasliseba.macsettings"] = [NSMutableDictionary dictionary];
        PSListController *w = Page("PSGGeneralController", GeneralRows());
        Specifiers(w); Spin(0.05);
        PSSpecifier *field = Find(w, @"MSBD_SIDEBAR_SEARCH");
        id prefs = objc_getAssociatedObject(w, kAARPrefsKey);
        [gPosted removeAllObjects];
        ((void (*)(id, SEL, id, id))objc_msgSend)(prefs, @selector(setPreferenceValue:specifier:), @NO, field);
        Expect(gPrefs[@"com.besiktasliseba.macsettings"][@"sidebarSearch"] == (__bridge id)kCFBooleanFalse && [gPosted containsObject:@"com.besiktasliseba.macsettings/searchChanged"]
               && [[Find(w, @"SEARCH_TWEAK_SETTINGS") propertyForKey:@"enabled"] isEqual:@NO],
               @"Search Field in Settings switched off on the page: stored false, its notification posted, Show Tweak Settings in Search greyed at once");

        // 1.9.5: what the guard of the tweak settings' list switched off is said first in the group's footer, only while it is off
        NSString *(^Foot)(PSListController *) = ^NSString *(PSListController *p) { return [Find(p, @"MSBD_SETTINGS_SEARCH_GROUP") propertyForKey:@"footerText"]; };
        id (^PrefsOf)(PSListController *) = ^id(PSListController *p) { return objc_getAssociatedObject(p, kAARPrefsKey); };
        gPrefs[@"com.besiktasliseba.macsettings"] = [NSMutableDictionary dictionary];
        PSListController *y = Page("PSGGeneralController", GeneralRows());
        Specifiers(y); Spin(0.05);
        NSString *plain = Foot(y);
        Expect([plain hasPrefix:@"Search Field in Settings puts"] && [plain hasSuffix:@"own settings are always found."], @"the group's footer with nothing switched off by the guard: as ever");
        gPrefs[@"com.besiktasliseba.macsettings"][@"tweakIndexGuardOff"] = @3;
        [y viewWillAppear:NO]; Spin(0.6);
        Expect([Foot(y) isEqual:[@MSBD_INDEX_SEARCH_TEXT "\n\n" stringByAppendingString:plain]] && Count(y, @"MSBD_SETTINGS_SEARCH_GROUP") == 1 && Count(y, @"SEARCH_TWEAK_SETTINGS") == 1
               && [y->_specs indexOfObject:Find(y, @"MSBD_SETTINGS_SEARCH_GROUP")] + 3 == [y->_specs indexOfObject:Find(y, @"RESET_GROUP")],
               @"Show Tweak Settings in Search switched off by the guard: the footer says so first when the page comes up, our rows once, in their place");
        ((void (*)(id, SEL, id, id))objc_msgSend)(PrefsOf(y), @selector(setPreferenceValue:specifier:), @YES, Find(y, @"SEARCH_TWEAK_SETTINGS"));
        BOOL still = Count(y, @"SEARCH_TWEAK_SETTINGS") == 1 && ![Foot(y) isEqual:plain]; MSBDIndexGuardFollow(); Spin(0.6);   // (TweakSearch.x follows the switch's notification)
        Expect(still && [Foot(y) isEqual:plain] && Count(y, @"SEARCH_TWEAK_SETTINGS") == 1, @"  ... switched on again there: the line goes once the switch has moved");
        int inserts = gInserts;
        ((void (*)(id, SEL, id, id))objc_msgSend)(PrefsOf(y), @selector(setPreferenceValue:specifier:), @NO, Find(y, @"SEARCH_TWEAK_SETTINGS")); Spin(0.6);
        Expect(gInserts > inserts ? NO : gPrefs[@"com.besiktasliseba.macsettings"][@"sidebarTweaks"] == (__bridge id)kCFBooleanFalse, @"  ... an ordinary switch changes nothing else on the page");
        gPrefs[@"com.besiktasliseba.macsettings"] = [NSMutableDictionary dictionary]; gTestOwnOut = YES;
        [y viewWillAppear:NO]; Spin(0.6);
        Expect([Foot(y) hasPrefix:@MSBD_INDEX_OWN_TEXT] && ![Foot(y) containsString:@"always found"], @"our own settings left out by the guard: said first, and not that they are always found");
        ((void (*)(id, SEL, id, id))objc_msgSend)(PrefsOf(y), @selector(setPreferenceValue:specifier:), @NO, Find(y, @"MSBD_SIDEBAR_SEARCH")); Spin(0.6);
        BOOL notYet = gTestOwnAgain == 0 && [Foot(y) hasPrefix:@MSBD_INDEX_OWN_TEXT];
        ((void (*)(id, SEL, id, id))objc_msgSend)(PrefsOf(y), @selector(setPreferenceValue:specifier:), @YES, Find(y, @"MSBD_SIDEBAR_SEARCH")); Spin(0.6);
        Expect(notYet && gTestOwnAgain == 1 && [Foot(y) isEqual:plain], @"  ... Search Field in Settings off and on: tried again, the line gone");
        // 1.9.5.2: the guard's late look (8 s after Settings' start) switches it off while General is already open: the page follows
        void (^Tell)(void) = ^{ void (^heard)(int) = gHeard[@MSBD_INDEX_PAGE_NOTE]; if (heard) heard(1); Spin(0.6); };
        BOOL (^Shown)(PSListController *) = ^BOOL(PSListController *p) { return [((id (*)(id, SEL, id))objc_msgSend)(PrefsOf(p), @selector(readPreferenceValue:), Find(p, @"SEARCH_TWEAK_SETTINGS")) boolValue]; };
        gPrefs[@"com.besiktasliseba.macsettings"][@"sidebarTweaks"] = @YES;
        PSListController *open = Page("PSGGeneralController", GeneralRows());
        Specifiers(open); Spin(0.05);
        PSSpecifier *shown = Find(open, @"SEARCH_TWEAK_SETTINGS");
        BOOL wasOn = Shown(open) && [Foot(open) isEqual:plain];
        gPrefs[@"com.besiktasliseba.macsettings"][@"sidebarTweaks"] = @NO; gPrefs[@"com.besiktasliseba.macsettings"][@"tweakIndexGuardOff"] = @1;
        Tell();
        Expect(wasOn && !Shown(open) && Find(open, @"SEARCH_TWEAK_SETTINGS") != shown && [Foot(open) isEqual:[@MSBD_INDEX_SEARCH_TEXT "\n\n" stringByAppendingString:plain]] && Count(open, @"SEARCH_TWEAK_SETTINGS") == 1,
               @"the guard switches it off while General is open: the switch is drawn anew, off, and the footer says why");
        gPrefs[@"com.besiktasliseba.macsettings"] = [NSMutableDictionary dictionary]; gTestOwnOut = YES;
        Tell();
        Expect([Foot(open) hasPrefix:@MSBD_INDEX_OWN_TEXT] && Count(open, @"MSBD_SETTINGS_SEARCH_GROUP") == 1, @"  ... it leaves our own settings out then: said there too");
        gTestOwnOut = NO; inserts = gInserts;
        Tell(); int once = gInserts - inserts; Tell();
        Expect(once == 1 && gInserts - inserts == 1 && [Foot(open) isEqual:plain], @"  ... told again with nothing new to say: the page is left alone");

        // 305-F6 (2): MacStatusBar switched off while Settings runs: no rows of ours on a page opened then, and taken out of one coming back
        gAARTestBarLine = NO;
        PSListController *off = Page("PSGGeneralController", GeneralRows());
        Specifiers(off); Spin(1.3);
        Expect(Count(off, @"MSBD_SIDEBAR_SEARCH") == 0 && Count(off, @"MSBD_SETTINGS_SEARCH_GROUP") == 0,
               @"305-F6: MacStatusBar off (switched off while Settings runs): a page opened then gets none of our rows, as the search leaves them out");
        gAARTestBarLine = YES;
        PSListController *back = Page("PSGGeneralController", GeneralRows());
        Specifiers(back); Spin(0.05);
        BOOL had = Count(back, @"MSBD_SIDEBAR_SEARCH") == 1;
        gAARTestBarLine = NO;
        [back viewWillAppear:NO]; Spin(1.3);
        Expect(had && Count(back, @"MSBD_SIDEBAR_SEARCH") == 0 && Count(back, @"MSBD_SETTINGS_SEARCH_GROUP") == 0 && Count(back, @"SEARCH_TWEAK_SETTINGS") == 0,
               @"305-F6: back on General (iPadOS 18: our Status Bar page is below it) with MacStatusBar switched off: our rows taken out");
        gAARTestBarLine = YES;
        [back viewWillAppear:NO]; Spin(1.3);
        Expect(Count(back, @"MSBD_SIDEBAR_SEARCH") == 1 && Count(back, @"MSBD_SETTINGS_SEARCH_GROUP") == 1, @"  ... and back on it with MacStatusBar on again: our rows put in again, once");
        (void)gen;
    }
    printf("%s: %d / %d checks\n", gFail ? "FAIL" : "PASS", gN - gFail, gN);
    return gFail ? 1 : 0;
}
