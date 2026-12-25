// test-aerialfirst.m: the first time Aerial 5 is our engine, the user's own settings and app lists go into a copy and come back from it
// (statusbar/MSBDLegacyEngines.x DMAerial5SwallowPrefs, DMAerial5GiveBackPrefs: the real code, cut out by test-aerialfirst.sh), also when SpringBoard ends
// at any single write of that pass. Files and settings are the test's own.
#import <Foundation/Foundation.h>
#include <unistd.h>
#include "AerialHeld.h"
static NSString *gBase;
static int gDieAt = -1, gWrites;             // (SpringBoard ends before its gDieAt'th write)
static void Step(void) { if (++gWrites == gDieAt) @throw [NSException exceptionWithName:@"ended" reason:nil userInfo:nil]; }
@interface NSArray (Sim)
- (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a;
@end
@implementation NSArray (Sim)
- (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a { Step(); return [self writeToFile:p atomically:a]; }
@end
@interface NSDictionary (Sim)
- (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a;
@end
@implementation NSDictionary (Sim)
- (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a { Step(); return [self writeToFile:p atomically:a]; }
@end
static NSMutableDictionary *gPrefs;          // (Aerial's preferences)
static NSDictionary *DMA5CurrentPrefs(void) { return [gPrefs copy]; }
static void DMA5SetPref(NSString *k, id v) { Step(); if (v) gPrefs[k] = v; else [gPrefs removeObjectForKey:k]; }
static BOOL DMA5IsPerAppKey(NSString *k) { return MSBDA5IsPerAppKey(k); }
static NSDictionary<NSString *, id> *DMA5WantedPrefs(void) { return MSBDA5HeldPrefs(YES, NO); }
static BOOL DMTestFlag(const char *p) { (void)p; return NO; }
static BOOL DMBeingSwitchedOff(void) { return NO; }
#define DMLog(...) ((void)(__VA_ARGS__))
#define access(p, m) 0
#define kA5Domain CFSTR("com.besiktasliseba.msbd.test.none")
#define CFPreferencesAppSynchronize(d) ((void)0)
#define CFNotificationCenterPostNotification(...) ((void)0)
#include "aerialfirst.inc"
static int fails;
static void check(NSString *what, BOOL ok) { if (!ok) fails++; if (!ok || !getenv("AFT_QUIET")) printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *listAt(NSUInteger i) { return [kA5DataDir stringByAppendingPathComponent:DMA5ListFiles()[i]]; }
static NSArray *flex(void) { return [NSArray arrayWithContentsOfFile:listAt(0)]; }
static NSArray *keys(void) { return [NSArray arrayWithContentsOfFile:listAt(1)]; }
static NSDictionary *mine(void) { return @{ @"shortcut_openInAerial": @YES, @"minusHandleDefaultSwipeMode": @0, @"something": @"else" }; }
static void fresh(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *d in @[kA5DataDir, kA5BackupDir]) [fm removeItemAtPath:d error:nil];
    for (NSString *d in @[kA5DataDir, [kA5BackupDir stringByDeletingLastPathComponent]]) [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil];
    [@[@"a", @"b"] writeToFile:listAt(0) atomically:YES]; [@[@"c"] writeToFile:listAt(1) atomically:YES];
    gPrefs = [mine() mutableCopy];
}
static BOOL pass(int dieAt) { gDieAt = dieAt; gWrites = 0; @try { DMAerial5SwallowPrefs(@"start"); } @catch (NSException *e) { gDieAt = -1; return NO; } gDieAt = -1; return YES; }
static BOOL back(void) { return [flex() isEqual:(@[@"a", @"b"])] && [keys() isEqual:@[@"c"]] && [gPrefs isEqual:mine()]; }
int main(void) { @autoreleasepool {
    gBase = @(getenv("AFT_DIR"));
    fresh(); pass(-1); int writes = gWrites;
    check(@"the first start: both lists emptied, the settings held", flex().count == 0 && keys().count == 0 && [gPrefs[@"shortcut_openInAerial"] isEqual:@NO]);
    DMAerial5GiveBackPrefs(@"off"); check(@"  ... all of it comes back when Aerial stops being the engine", back());
    int lost = 0, ended = 0;
    for (int k = 1; k <= writes; k++) { fresh(); if (!pass(k)) ended++; pass(-1); DMAerial5GiveBackPrefs(@"off"); if (!back()) { lost++; if (!getenv("AFT_QUIET")) printf("      (lost when it ended before write %d)\n", k); } }
    check([NSString stringWithFormat:@"SpringBoard ends before any one of its %d writes, the next start goes on: nothing is lost", writes], lost == 0 && ended == writes && writes > 6);
    fresh(); pass(-1); [@[@"d"] writeToFile:listAt(0) atomically:YES]; pass(-1); DMAerial5GiveBackPrefs(@"off");
    check(@"an app added in Aerial's own settings later: it joins the others", [flex() isEqual:(@[@"a", @"b", @"d"])]);
    fresh(); pass(-1); [@"no list" writeToFile:[kA5BackupDir stringByAppendingPathComponent:@"jp.uzra.aerial.plist"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; pass(-1); DMAerial5GiveBackPrefs(@"off");
    check(@"the copy of the settings cannot be read any more: the app lists are kept all the same", [flex() isEqual:(@[@"a", @"b"])] && [keys() isEqual:@[@"c"]]);
    printf("%s\n", fails ? "RESULT: FAIL" : "RESULT: PASS");
    return fails ? 1 : 0;
} }
