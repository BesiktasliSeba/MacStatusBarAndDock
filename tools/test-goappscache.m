// test-goappscache.m -- Mac Catalyst test of MSBGoAppsController's cached LSApplicationWorkspace query and 32-bit placeholder icon (1.8.9.3).
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <stdio.h>

#define kGADomainOverride CFSTR("com.besiktasliseba.test.goappscache")

@interface PSViewController : UIViewController
@end
@implementation PSViewController
@end

@interface PSSpecifier : NSObject
@end
@implementation PSSpecifier
@end

@interface MockAppProxy : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@property (nonatomic, copy) NSString *localizedName;
@property (nonatomic, assign) BOOL isLaunchProhibited;
@property (nonatomic, copy) NSArray *appTags;
@end
@implementation MockAppProxy
@end

static NSArray *gFaceIDHidden;   // (D54: the apps iPadOS 18 hides, common/HiddenApps.h)
@interface APApplication : NSObject
@end
@implementation APApplication
+ (NSArray *)hiddenApplications { return gFaceIDHidden ?: @[]; }
@end

static int gLSQueryCount = 0;
static int gExtraAppInstalled = 0;
static NSArray *MockAllInstalledApps(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    gLSQueryCount++;
    NSMutableArray *a = [NSMutableArray array];
    int total = gExtraAppInstalled ? 12 : 10;
    for (int i = 0; i < total; i++) {
        MockAppProxy *p = [MockAppProxy new];
        p.bundleIdentifier = [NSString stringWithFormat:@"com.test.app%02d", i];
        p.localizedName = [NSString stringWithFormat:@"App %02d", i];
        [a addObject:p];
    }
    return a;
}

#define notify_post(name) 0
#include GOAPPS_INC
#undef notify_post

@interface MSBGoAppsController (TestInspect)
- (NSMutableArray<NSString *> *)testChosen;
- (NSArray<NSString *> *)testOthers;
@end
@implementation MSBGoAppsController (TestInspect)
- (NSMutableArray<NSString *> *)testChosen { return _chosen; }
- (NSArray<NSString *> *)testOthers { return _others; }
@end

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

int main(void) {
    @autoreleasepool {
        Class ws = objc_getClass("LSApplicationWorkspace");
        SEL sel = NSSelectorFromString(@"allInstalledApplications");
        Method m = class_getInstanceMethod(ws, sel);
        if (m) method_setImplementation(m, (IMP)MockAllInstalledApps);
        else class_addMethod(ws, sel, (IMP)MockAllInstalledApps, "@@:");

        CFPreferencesSetValue(CFSTR("goApps"), NULL, kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), NULL, kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);

        gLSQueryCount = 0;
        gExtraAppInstalled = 0;
        @autoreleasepool {
            MSBGoAppsController *vc = [MSBGoAppsController new];
            [vc loadView];
            [vc viewDidLoad];
            UITableView *tv = (UITableView *)vc.view;
            Check(gLSQueryCount == 1, "viewDidLoad queries LSApplicationWorkspace once");
            NSUInteger startChosen = [vc testChosen].count;
            NSUInteger startOthers = [vc testOthers].count;
            Check(startChosen == 4 && startOthers == 10, "initial Include (4 seeded) and More Apps (10 installed) populated");

            for (int i = 0; i < 10; i++) {
                [vc tableView:tv commitEditingStyle:UITableViewCellEditingStyleInsert forRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:1]];
            }
            Check([vc testChosen].count == startChosen + 10 && [vc testOthers].count == 0, "10 Insert taps move all 10 apps into Include");
            for (int i = 0; i < 10; i++) {
                [vc tableView:tv commitEditingStyle:UITableViewCellEditingStyleDelete forRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)startChosen inSection:0]];
            }
            Check([vc testChosen].count == startChosen && [vc testOthers].count == 10, "10 Delete taps move all 10 apps back to More Apps");
            Check(gLSQueryCount == 1, "20 + / Remove taps perform zero additional LSApplicationWorkspace IPC queries (still 1)");

            UITableViewCell *c1 = [vc tableView:tv cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
            UITableViewCell *c2 = [vc tableView:tv cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:0]];
            CGImageRef cg1 = c1.imageView.image.CGImage;
            Check(cg1 != NULL && CGImageGetBitsPerPixel(cg1) == 32, "uninstalled app placeholder icon is 32 bpp standard range");
            Check(c1.imageView.image == c2.imageView.image, "placeholder icon is cached across cells");

            gExtraAppInstalled = 1;
            [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillEnterForegroundNotification object:nil];
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
            Check(gLSQueryCount == 2 && [vc testOthers].count == 12, "foreground return invalidates cache and picks up newly installed apps");
        }

        int afterDeallocBeforeNote = gLSQueryCount;
        [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillEnterForegroundNotification object:nil];
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        Check(gLSQueryCount == afterDeallocBeforeNote, "dealloc removes foreground observer (no retain cycle or leaked observer)");

        // (D54: apps hidden with Face ID are neither offered nor shown as chosen, and a change here keeps a chosen one at its place in what is stored)
        CFPreferencesSetValue(CFSTR("goApps"), (__bridge CFPropertyListRef)@[@"com.test.app00", @"com.test.app03", @"com.test.app01"], kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), kCFBooleanTrue, kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        gExtraAppInstalled = 0;
        gFaceIDHidden = @[@"com.test.app03", @"com.test.app05", @"com.minh-ton.Reynard"];
        usleep(1100 * 1000);   // (iPadOS's list is asked at most once a second)
        @autoreleasepool {
            MSBGoAppsController *vc = [MSBGoAppsController new];
            [vc loadView];
            [vc viewDidLoad];
            Check([[vc testChosen] isEqual:(@[@"com.test.app00", @"com.test.app01"])], "a chosen app that is hidden has no row");
            Check(![[vc testOthers] containsObject:@"com.test.app05"] && ![[vc testOthers] containsObject:@"com.test.app03"] && ![[vc testOthers] containsObject:@"com.minh-ton.Reynard"] && [vc testOthers].count == 6, "a hidden app is not offered");
            [vc tableView:(UITableView *)vc.view commitEditingStyle:UITableViewCellEditingStyleInsert forRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:1]];
            NSArray *stored = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("goApps"), kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
            Check([stored isEqual:(@[@"com.test.app00", @"com.test.app03", @"com.test.app01", @"com.test.app02"])], "adding an app keeps the hidden one stored at its place");
        }

        CFPreferencesSetValue(CFSTR("goApps"), NULL, kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("goAppsOrdered"), NULL, kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(kGADomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    return fails ? 1 : 0;
}
