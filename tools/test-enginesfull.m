// test-enginesfull.m -- the user's own settings of Aerial, Zetsu and MilkyWay 4 come back whole, also with the disk full in that moment (647), for
// test-enginesfull.sh: the real code (statusbar/MSBDLegacyEngines.x). Files are the test's own; iPadOS's settings are a list in memory that goes to the
// disk when there is room and says nothing when there is none, as cfprefsd.
#import <Foundation/Foundation.h>
#include <unistd.h>
#include "AerialHeld.h"
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSString *gBase; static BOOL gFull; static int gFullAfter = -1;   // (gFullAfter: so many writes still fit)
static BOOL Room(void) { if (gFullAfter == 0) return NO; if (gFullAfter > 0) gFullAfter--; return !gFull; }
@interface NSArray (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a; @end
@implementation NSArray (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a { return Room() && [self writeToFile:p atomically:a]; } @end
@interface NSDictionary (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a; @end
@implementation NSDictionary (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a { return Room() && [self writeToFile:p atomically:a]; } @end
static NSMutableDictionary<NSString *, NSMutableDictionary *> *gStore;
static NSMutableDictionary *Dom(NSString *d) { if (!gStore[d]) gStore[d] = [NSMutableDictionary dictionary]; return gStore[d]; }
static NSString *File(NSString *d) { return [gBase stringByAppendingFormat:@"/%@.plist", d]; }
static void SetApp(CFStringRef k, CFPropertyListRef v, CFStringRef d) { if (v) Dom((__bridge id)d)[(__bridge id)k] = (__bridge id)v; else [Dom((__bridge id)d) removeObjectForKey:(__bridge id)k]; }
static void Sync(CFStringRef d) { [Dom((__bridge id)d) simWriteToFile:File((__bridge id)d) atomically:YES]; }
static void Respring(void) { NSMutableDictionary *n = [NSMutableDictionary dictionary]; for (NSString *d in gStore) n[d] = [([NSDictionary dictionaryWithContentsOfFile:File(d)] ?: @{}) mutableCopy]; gStore = n; }
#define kA5Domain CFSTR("jp.uzra.aerial")
static NSDictionary *DMA5CurrentPrefs(void) { return [Dom(@"jp.uzra.aerial") copy]; }
static void DMA5SetPref(NSString *k, id v) { SetApp((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, kA5Domain); }
static NSDictionary *DMDomainPrefs(NSString *d) { return [Dom(d) copy]; }
static BOOL DMA5IsPerAppKey(NSString *k) { return MSBDA5IsPerAppKey(k); }
static NSDictionary<NSString *, id> *DMA5WantedPrefs(void) { return MSBDA5HeldPrefs(YES, NO); }
static BOOL DMTestFlag(const char *p) { return NO; } static BOOL DMBeingSwitchedOff(void) { return NO; }
#define DMLog(...) ((void)(__VA_ARGS__))
#define access(p, m) 0
#define CFPreferencesAppSynchronize(d) Sync(d)
#define CFPreferencesSetAppValue(k, v, d) SetApp(k, v, d)
#define CFNotificationCenterPostNotification(...) ((void)0)
#include "ef-real.inc"
static NSString *ListAt(NSUInteger i) { return [kA5DataDir stringByAppendingPathComponent:DMA5ListFiles()[i]]; }
static NSDictionary *Mine(void) { return @{ @"shortcut_openInAerial": @YES, @"minusHandleDefaultSwipeMode": @0, @"something": @"else" }; }
static void Fresh(void) {
    NSFileManager *fm = [NSFileManager defaultManager]; [fm removeItemAtPath:gBase error:nil]; gFull = NO; gFullAfter = -1;
    [fm createDirectoryAtPath:kA5DataDir withIntermediateDirectories:YES attributes:nil error:nil];
    [@[@"a", @"b"] writeToFile:ListAt(0) atomically:YES]; [@[@"c"] writeToFile:ListAt(1) atomically:YES];
    gStore = [NSMutableDictionary dictionary]; gStore[@"jp.uzra.aerial"] = [Mine() mutableCopy]; gStore[@"jp.dcsyhi.zetsu"] = [@{ @"kEnabled": @NO, @"color": @"mine" } mutableCopy];
    gStore[@"jp.dcsyhi.zetsuothers"] = [@{ @"other": @"mine too" } mutableCopy]; for (NSString *d in gStore) [gStore[d] writeToFile:File(d) atomically:YES];
}
static BOOL AerialBack(void) { return [[NSArray arrayWithContentsOfFile:ListAt(0)] isEqual:(@[@"a", @"b"])] && [[NSArray arrayWithContentsOfFile:ListAt(1)] isEqual:@[@"c"]] && [Dom(@"jp.uzra.aerial") isEqual:Mine()] && [[NSDictionary dictionaryWithContentsOfFile:File(@"jp.uzra.aerial")] isEqual:Mine()]; }
static BOOL ZetsuBack(void) { return [Dom(@"jp.dcsyhi.zetsu") isEqual:(@{ @"kEnabled": @NO, @"color": @"mine" })] && [Dom(@"jp.dcsyhi.zetsuothers") isEqual:@{ @"other": @"mine too" }]; }
static void ZetsuHold(void) { DMEngineHoldDomain(@"Zetsu", @"jp.dcsyhi.zetsu", @{ @"kEnabled": @YES }, nil, @"start"); DMEngineHoldDomain(@"Zetsu", @"jp.dcsyhi.zetsuothers", @{}, nil, @"start"); }
int main(void) { @autoreleasepool {
    gBase = @(getenv("EF_DIR"));
    Fresh(); DMAerial5SwallowPrefs(@"start"); DMAerial5GiveBackPrefs(@"off"); Respring();
    Check(AerialBack() && ![[NSFileManager defaultManager] fileExistsAtPath:kA5BackupDir], @"Aerial, room on the disk: the user's settings and lists are back, the copy is gone, as before");
    Fresh(); DMAerial5SwallowPrefs(@"start"); gFull = YES; DMAerial5GiveBackPrefs(@"off"); Respring(); gFull = NO; DMAerial5GiveBackPrefs(@"the next start"); Respring();
    Check(AerialBack(), @"the disk full as Aerial stops being the engine: at the next start with room all of it comes back");
    int lost = 0; for (int k = 0; k < 6; k++) { Fresh(); DMAerial5SwallowPrefs(@"start"); gFullAfter = k; DMAerial5GiveBackPrefs(@"off"); gFullAfter = -1; Respring(); DMAerial5GiveBackPrefs(@"the next start"); Respring(); if (!AerialBack()) lost++; }
    Check(lost == 0, [NSString stringWithFormat:@"  ... also when it gets full after any one of the writes (%d of 6 lost something)", lost]);
    Fresh(); unlink(ListAt(0).fileSystemRepresentation); unlink(ListAt(1).fileSystemRepresentation); DMAerial5SwallowPrefs(@"start"); gFull = YES; DMAerial5GiveBackPrefs(@"off"); Respring(); gFull = NO; DMAerial5GiveBackPrefs(@"the next start"); Respring();
    Check([Dom(@"jp.uzra.aerial") isEqual:Mine()], @"  ... and with no app list to write at all");
    Fresh(); DMAerial5SwallowPrefs(@"start"); DMA5SetPref(@"minusHandleDefaultSwipeMode", @2); gFull = YES; DMAerial5SwallowPrefs(@"the next start"); BOOL left = [Dom(@"jp.uzra.aerial")[@"minusHandleDefaultSwipeMode"] isEqual:@2]; gFull = NO;
    DMAerial5SwallowPrefs(@"later"); DMAerial5GiveBackPrefs(@"off");
    Check(left && [Dom(@"jp.uzra.aerial")[@"minusHandleDefaultSwipeMode"] isEqual:@2], @"a setting the user changed in Aerial, and no room for the copy: left alone, and it is the user's in the end");
    Fresh(); ZetsuHold(); DMEnginePrefsGiveBack(@"Zetsu", @"off"); Respring();
    Check(ZetsuBack() && ![[NSFileManager defaultManager] fileExistsAtPath:DMEnginePrefsBackupDir(@"Zetsu")], @"Zetsu, room on the disk: the user's settings are back, the copies are gone, as before");
    Fresh(); ZetsuHold(); gFull = YES; DMEnginePrefsGiveBack(@"Zetsu", @"off"); Respring(); gFull = NO; DMEnginePrefsGiveBack(@"Zetsu", @"the next start"); Respring();
    Check(ZetsuBack(), @"the disk full as Zetsu stops being the engine: at the next start with room both files are back");
    lost = 0; for (int k = 0; k < 6; k++) { Fresh(); ZetsuHold(); gFullAfter = k; DMEnginePrefsGiveBack(@"Zetsu", @"off"); gFullAfter = -1; Respring(); DMEnginePrefsGiveBack(@"Zetsu", @"the next start"); Respring(); if (!ZetsuBack()) lost++; }
    Check(lost == 0, [NSString stringWithFormat:@"  ... also when it gets full after any one of the writes (%d of 6 lost something)", lost]);
    printf(fails ? "test-enginesfull: %d FAILED\n" : "test-enginesfull: all rows pass\n", fails);
    return fails ? 1 : 0;
} }
