// test-emptylist.m -- built by test-emptylist.sh with two functions as they are in the tweak, cut out: the Dock's Downloads list (dock/Downloads.m
// DMChosenApps) and the desktop's saved places (statusbar/MSBDDesktopNotes.m -dm_savePlaces). Preferences in memory, folders in the test's own.
#import <Foundation/Foundation.h>
static NSMutableDictionary<NSString *, id> *gPrefs;
static int gWrites;
static CFPropertyListRef TCopyValue(CFStringRef key, CFStringRef app, CFStringRef user, CFStringRef host) { id v = gPrefs[(__bridge NSString *)key]; return v ? CFBridgingRetain(v) : NULL; }
static Boolean TSync(CFStringRef app, CFStringRef user, CFStringRef host) { return true; }
static Boolean TAppSync(CFStringRef app) { return true; }
static void TSetValue(CFStringRef key, CFPropertyListRef value, CFStringRef app, CFStringRef user, CFStringRef host) { gWrites++; gPrefs[(__bridge NSString *)key] = (__bridge id)value; }
#define CFPreferencesCopyValue TCopyValue
#define CFPreferencesSynchronize TSync
#define CFPreferencesAppSynchronize TAppSync
#define CFPreferencesSetValue TSetValue
static void DMLog(NSString *line) {}

// ---- the Downloads list
#define DM_DOMAIN CFSTR("test")
static NSString *gRoot;   // (the apps' containers: one folder per bundle id)
static NSArray<NSArray<NSString *> *> *DMBrowserList(void) { return @[@[@"one.browser", @"One"], @[@"two.browser", @"Two"], @[@"three.browser", @"Three"]]; }
static NSURL *DMDataContainer(NSString *bundleID) {
    NSString *p = [gRoot stringByAppendingPathComponent:bundleID];
    return [[NSFileManager defaultManager] fileExistsAtPath:p] ? [NSURL fileURLWithPath:p isDirectory:YES] : nil;
}
#include "chosen-real.inc"
static void Folder(NSString *app, NSString *below) { [[NSFileManager defaultManager] createDirectoryAtPath:[[gRoot stringByAppendingPathComponent:app] stringByAppendingPathComponent:below] withIntermediateDirectories:YES attributes:nil error:nil]; }

// ---- the desktop's places
#include "DesktopVolumes.h"
#define kDesktopDomain CFSTR("test")
@interface Item : NSObject
@property (copy) NSString *name;
@end
@implementation Item @end
@interface Desk : NSObject { @public
    NSArray<Item *> *_items, *_volItems; NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *_places;
    BOOL _folderMissing, _listFailed, _syncPending; NSUInteger _saveGen;
}
- (void)dm_savePlaces;
@end
@implementation Desk
- (void)dm_syncPlaces {}
#include "places-real.inc"
@end
static NSArray<Item *> *Items(NSArray<NSString *> *names) { NSMutableArray *a = [NSMutableArray array]; for (NSString *n in names) { Item *i = [Item new]; i.name = n; [a addObject:i]; } return a; }

static int gFail;
#define CHECK(ok, text) do { BOOL k_ = (ok); if (!k_) gFail++; printf("%s  %s\n", k_ ? "PASS" : "FAIL", text); } while (0)
int main(int argc, char **argv) {
    @autoreleasepool {
        gRoot = @(argv[1]); gPrefs = [NSMutableDictionary dictionary];
        // Downloads used before any browser has a Downloads folder
        Folder(@"one.browser", @"Documents");
        CHECK(DMChosenApps().count == 0 && !gPrefs[@"downloadApps"], "Downloads: no browser has a Downloads folder yet: an empty list, and nothing stored as if it had been chosen");
        Folder(@"one.browser", @"Documents/Downloads");
        CHECK([DMChosenApps() isEqual:@[@"one.browser"]] && [gPrefs[@"downloadApps"] isEqual:@[@"one.browser"]], "  ... a first download later: that browser is in the list, and stored (the picker starts ticked)");
        Folder(@"two.browser", @"Documents/Downloads");
        int writes = gWrites;
        CHECK([DMChosenApps() isEqual:@[@"one.browser"]] && gWrites == writes, "  ... from then on the list is the stored one, as before");
        gPrefs[@"downloadApps"] = @[];
        CHECK(DMChosenApps().count == 0 && gWrites == writes, "  ... and none chosen in Settings stays none");
        // an update from 1.9.4, which had stored the empty list by itself at its first Dock
        gPrefs = [@{ @"downloadApps": @[] } mutableCopy];
        CHECK([DMChosenApps() isEqual:(@[@"one.browser", @"two.browser"])], "Downloads, an update from 1.9.4 with its empty list stored: the browsers with a Downloads folder come");
        gPrefs = [@{ @"downloadApps": @[] } mutableCopy]; NSString *keep = gRoot; gRoot = [keep stringByAppendingPathComponent:@"none-yet"];
        BOOL none = DMChosenApps().count == 0 && !gPrefs[@"downloadApps"]; gRoot = keep;
        CHECK(none && [DMChosenApps() count] == 2, "  ... no browser has one yet: the old empty list goes, they come when they have one");
        gPrefs[@"downloadApps"] = @[]; writes = gWrites;
        CHECK(DMChosenApps().count == 0 && gWrites == writes, "  ... unticked in Settings after that: stays none, nothing written");
        gPrefs = [@{ @"downloadApps": @[@"three.browser"] } mutableCopy];
        CHECK([DMChosenApps() isEqual:@[@"three.browser"]] && [gPrefs[@"downloadApps"] count] == 1, "  ... a list with an app in it is never touched");
        gPrefs = [NSMutableDictionary dictionary]; gRoot = [keep stringByAppendingPathComponent:@"none-yet"]; DMChosenApps(); gRoot = keep; gPrefs[@"downloadApps"] = @[];
        CHECK(DMChosenApps().count == 0, "a new install, none chosen in Settings before any download: stays none");

        // the desktop's places
        Desk *d = [Desk new];
        d->_places = [@{ @"a.txt": @[@0.1, @0.1], @"b.txt": @[@0.5, @0.5], @"c.txt": @[@0.9, @0.9] } mutableCopy];
        d->_items = Items(@[]); d->_listFailed = YES;
        [d dm_savePlaces];
        CHECK(d->_places.count == 3 && [gPrefs[@"places"] count] == 3, "desktop: one listing of the folder failed (no items): every icon keeps its place");
        d->_places = [@{ @"a.txt": @[@0.1, @0.1], @"b.txt": @[@0.5, @0.5], @"c.txt": @[@0.9, @0.9] } mutableCopy];
        d->_listFailed = NO; d->_folderMissing = YES;
        [d dm_savePlaces];
        CHECK(d->_places.count == 3, "  ... the folder missing: they keep it too, as before");
        d->_folderMissing = NO; d->_items = Items(@[@"a.txt", @"b.txt"]);
        [d dm_savePlaces];
        CHECK(d->_places.count == 2 && !d->_places[@"c.txt"] && [gPrefs[@"places"] count] == 2, "  ... listed again: the places are the same, and only an item that is really gone is forgotten");
        d->_items = Items(@[]);
        [d dm_savePlaces];
        CHECK(d->_places.count == 0, "  ... a desktop that is really empty: forgotten, as on a Mac");
    }
    return gFail ? 1 : 0;
}
