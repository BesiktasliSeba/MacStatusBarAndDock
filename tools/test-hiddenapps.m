// test-hiddenapps.m -- common/HiddenApps.h with a stand-in for AppProtection's APApplication and for LaunchServices' app records (D54, 1.9.4).
#import <Foundation/Foundation.h>
#include <stdio.h>
static NSArray *gFiles;
#define MSBD_APPHIDER_FILES gFiles
#include "../common/HiddenApps.h"

static NSArray *gHidden, *gLocked; static int gAsked; static BOOL gThrow;
@interface APApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation APApplication
+ (NSArray *)wrap:(NSArray *)ids { NSMutableArray *a = [NSMutableArray array]; for (NSString *b in ids) { APApplication *x = [self new]; x.bundleIdentifier = b; [a addObject:x]; } return a; }
+ (NSArray *)hiddenApplications { gAsked++; if (gThrow) [NSException raise:@"x" format:@"y"]; return [self wrap:gHidden]; }
+ (NSArray *)lockedApplications { return [self wrap:gLocked]; }
+ (int)hiddenCount { return 7; }
@end
@interface TestProxy : NSObject
@property (nonatomic, copy) NSString *atl_bundleIdentifier, *bundleExecutable, *localizedName;
@property (nonatomic, copy) NSURL *bundleURL;
@property (nonatomic) BOOL atl_isHidden;
@end
@implementation TestProxy
@end
static id ProxyFor(id self, SEL _cmd, NSString *b) {
    (void)self; (void)_cmd;
    TestProxy *p = [TestProxy new];
    p.atl_bundleIdentifier = b; p.bundleExecutable = [b.pathExtension stringByAppendingString:@"Exec"]; p.localizedName = [@"Name of " stringByAppendingString:b.pathExtension];
    p.bundleURL = [NSURL fileURLWithPath:[NSString stringWithFormat:@"/private/var/containers/Bundle/Application/1/%@.app", b.pathExtension]];
    return p;
}
static int fails;
static void Check(BOOL ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static NSSet *S(NSArray *a) { return [NSSet setWithArray:a]; }
static void Set(NSArray *hidden, NSArray *locked) { gHidden = hidden; gLocked = locked; MSBDHiddenAppsForget(); }

int main(void) {
    @autoreleasepool {
        Class lp = objc_getClass("LSApplicationProxy");
        if (!lp) { lp = objc_allocateClassPair([NSObject class], "LSApplicationProxy", 0); objc_registerClassPair(lp); }
        class_replaceMethod(object_getClass(lp), NSSelectorFromString(@"applicationProxyForIdentifier:"), (IMP)ProxyFor, "@@:@");
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID UUID].UUIDString];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *a = [dir stringByAppendingPathComponent:@"a.plist"], *b = [dir stringByAppendingPathComponent:@"b.plist"];
        gFiles = @[a, b];

        Set(@[], @[]);
        Check(!MSBDHiddenApps().count && !MSBDProtectedApps().count, "nothing hidden or locked: empty");
        Set(@[@"t.hid"], @[@"t.lock"]);
        Check([MSBDSystemHiddenApps() isEqual:S(@[@"t.hid"])] && [MSBDHiddenApps() isEqual:S(@[@"t.hid"])], "an app hidden with Face ID is hidden; a locked one stays in the lists");
        Check([MSBDProtectedApps() isEqual:S(@[@"t.hid", @"t.lock"])], "kept pictures: hidden and locked apps");
        gAsked = 0; for (int i = 0; i < 50; i++) MSBDHiddenApps();
        Check(gAsked == 0, "asked at most once a second");
        gHidden = @[]; usleep(1100 * 1000);
        Check(!MSBDSystemHiddenApps().count, "shown again by the person: back in the lists within about a second");

        [@{@"isEnabled": @YES, @"apps": @[@"t.hider", @5]} writeToFile:b atomically:YES];
        Set(@[@"t.hid"], @[]);
        Check([MSBDHiddenApps() isEqual:S(@[@"t.hid", @"t.hider"])], "both lists together (AppHider's from its second place)");
        Check([MSBDSystemHiddenApps() isEqual:S(@[@"t.hid"])] && [MSBDProtectedApps() isEqual:S(@[@"t.hid"])], "AppHider's apps are not iPadOS's");
        [@{@"isEnabled": @NO, @"apps": @[@"t.hider"]} writeToFile:a atomically:YES];
        MSBDHiddenAppsForget();
        Check([MSBDHiddenApps() isEqual:S(@[@"t.hid"])], "AppHider switched off: its list does not count");

        gThrow = YES; MSBDHiddenAppsForget();
        Check(!MSBDSystemHiddenApps().count, "Apple's list throws: no crash, empty");
        gThrow = NO; MSBDHiddenAppsForget();
        Check(!MSBDHAAsk(@"hiddenCount").count && !MSBDHAAsk(@"noSuchList").count, "a list of another type or none: not called, empty");

        Set(@[@"t.hid"], @[]);
        NSArray *folders = MSBDSystemHiddenAppFolders();
        Check(MSBDPathInFolders(@"/private/var/containers/Bundle/Application/1/hid.app/hid", folders) && MSBDPathInFolders(@"/var/containers/Bundle/Application/1/hid.app/PlugIns/w.appex/w", folders), "its process and its extensions' are found by their place");
        Check(!MSBDPathInFolders(@"/private/var/containers/Bundle/Application/1/hid.apple/x", folders) && !MSBDPathInFolders(@"/usr/libexec/hid", folders) && !MSBDPathInFolders(nil, folders), "nothing else is");
        Check([MSBDSystemHiddenAppNames() isEqual:S(@[@"hidExec", @"Name of hid"])], "its names, as a crash file has them");
        NSArray *rows = @[@{@"bundleID": @"t.hid"}, @{@"bundleID": @"t.seen"}, @{@"x": @1}, @"odd"];
        Check(MSBDRowsLessHidden(rows).count == 3 && ![MSBDRowsLessHidden(rows) containsObject:rows[0]], "stored rows less the hidden app's");

        NSArray *visible = @[@{@"sectionType": @"Visible"}], *both = @[@{@"sectionType": @"Visible"}, @{@"sectionType": @"Hidden"}, @{@"sectionType": @"System"}];
        Set(@[], @[@"t.lock"]);
        Check(MSBDPickerSections(visible) == visible, "a picker with no hidden app: its sections untouched");
        Set(@[@"t.hid", @"bad\"} OR 1 == 1"], @[]);
        NSArray *out = MSBDPickerSections(both);
        TestProxy *hid = ProxyFor(nil, @selector(self), @"t.hid"), *seen = ProxyFor(nil, @selector(self), @"t.seen"), *tagged = ProxyFor(nil, @selector(self), @"t.tagged"); tagged.atl_isHidden = YES;
        NSArray *all = @[hid, seen, tagged];
        NSArray *first = [all filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:out[0][@"sectionPredicate"]]], *second = [all filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:out[1][@"sectionPredicate"]]];
        Check([first isEqual:@[seen]] && [out[0][@"sectionType"] isEqual:@"Custom"] && [out[0][@"sectionName"] isEqual:@"Applications"], "AltList's Visible section less the hidden app, its title kept");
        Check([second isEqual:@[tagged]] && [out[1][@"sectionName"] isEqual:@"Hidden Applications"] && out.count == 3 && out[2] == both[2], "its Hidden section the same way; any other kind as it was");
        [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];
    }
    printf("test-hiddenapps: %s\n", fails ? "FAILED" : "all pass");
    return fails ? 1 : 0;
}
