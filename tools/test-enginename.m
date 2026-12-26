// test-enginename.m -- which window engine the root helper lets load, by the name stored in Settings (macsettings/sshtoggled/main.m ChosenEngine, cut out by
// test-enginename.sh; common/ExclusiveChoice.h and EngineBuilds.h are the real ones). A name this version does not know -- a newer version's engine, this
// version put back over it -- keeps every engine from loading until one is picked; it counted as no pick, and Aerial loaded.
#import <Foundation/Foundation.h>
#include "../common/ExclusiveChoice.h"
#include "../common/EngineBuilds.h"

static NSMutableDictionary *gPrefs; static long gMajor = 17, gMinor = 2; static BOOL gSMHere = YES; static int gVerdict = 1;
static CFPropertyListRef TCopy(CFStringRef k) { id v = gPrefs[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
#define CFPreferencesCopyValue(k, a, u, h) TCopy(k)
#define CFPreferencesSynchronize(a, u, h) (void)0
@interface TInfo : NSObject @end
@implementation TInfo + (TInfo *)processInfo { return [TInfo new]; } - (NSOperatingSystemVersion)operatingSystemVersion { return (NSOperatingSystemVersion){gMajor, gMinor, 0}; } @end
#define NSProcessInfo TInfo
static BOOL MSBDStageManagerAvailable(void) { return gSMHere; }
static int MSBDStageManagerVerdict(NSString **why, void *x) { (void)why; (void)x; return gVerdict; }
static void ELog(NSString *f, ...) { (void)f; }
#include "ename-real.inc"

static int fails = 0;
static void Check(BOOL ok, NSString *what) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *Loads(id engine, id windowing, id stock) {   // (what would load, with every engine installed: its name, "default" for the engine nobody picked, "none")
    gPrefs = [NSMutableDictionary dictionary];
    if (engine) gPrefs[@"windowEngine"] = engine; if (windowing) gPrefs[@"windowingEnabled"] = windowing; if (stock) gPrefs[@"stockStatusBar"] = stock;
    BOOL on = YES; NSString *e = ChosenEngine(&on);
    if (!on) return @"none";
    return e && MSBDExPackages(@"windowEngine")[e] ? e : @"default";
}
int main(void) {
    @autoreleasepool {
        for (NSString *e in @[@"aerial", @"milkyway", @"zetsu"]) Check([Loads(e, @YES, nil) isEqual:e] && [Loads(e, nil, @YES) isEqual:e], [NSString stringWithFormat:@"%@ picked: it loads, also with the stock status bar", e]);
        Check([Loads(nil, nil, nil) isEqual:@"default"] && [Loads(@"", @YES, nil) isEqual:@"default"] && [Loads(@5, nil, nil) isEqual:@"default"], @"nothing picked: the default engine, as before");
        Check([Loads(@"off", nil, nil) isEqual:@"none"] && [Loads(@"off", @YES, nil) isEqual:@"default"], @"the old picker's \"off\": none, and the default once the switch is on, as before");
        Check([Loads(@"aerial", @NO, nil) isEqual:@"none"] && [Loads(@"aerial", @NO, @YES) isEqual:@"aerial"], @"windowing off: none; with the stock status bar the picked one, as before");
        Check([Loads(@"stagemanager", @YES, nil) isEqual:@"none"], @"Stage Manager: none of the others");
        gSMHere = NO; Check([Loads(@"stagemanager", @YES, nil) isEqual:@"default"], @"  ... picked where it can't run: the default, as before"); gSMHere = YES;
        gVerdict = -1; long tried[][2] = {{16, 1}, {16, 7}, {17, 5}, {18, 5}}, not[][2] = {{16, 0}, {19, 0}, {26, 1}}; BOOL yes = YES, no = YES;   // (708)
        for (int i = 0; i < 4; i++) { gMajor = tried[i][0]; gMinor = tried[i][1]; yes &= [Loads(@"stagemanager", @YES, nil) isEqual:@"none"]; } for (int i = 0; i < 3; i++) { gMajor = not[i][0]; gMinor = not[i][1]; no &= [Loads(@"stagemanager", @YES, nil) isEqual:@"default"]; }
        gMajor = 17; gMinor = 2; Check(yes, @"  ... a first install, not checked yet, on an iPadOS it was tried on: no other engine loads beside it, not for the first start either"); Check(no, @"  ... on another version: the default until it was checked, as before");
        gVerdict = 0; Check([Loads(@"stagemanager", @YES, nil) isEqual:@"default"], @"  ... not supported on this build: the default, as before"); gVerdict = 1;
        gMajor = 15; Check([Loads(@"stagemanager", @YES, nil) isEqual:@"default"], @"  ... iPadOS 15: the default, as before"); gMajor = 17;
        for (NSString *e in @[@"macwindows", @"Aerial", @"aerial "]) {
            Check([Loads(e, @YES, nil) isEqual:@"none"] && [Loads(e, nil, nil) isEqual:@"none"], [NSString stringWithFormat:@"\"%@\", a name this version does not know: no engine loads", e]);
            Check([Loads(e, @YES, @YES) isEqual:@"none"] && [OffWhy() containsString:@"not one of this version's"], @"  ... nor with the stock status bar, and the log says why");
        }
        Check([Loads(@"zetsu", @YES, nil) isEqual:@"zetsu"] && [Loads(@"aerial", @NO, nil) isEqual:@"none"] && [OffWhy() isEqual:@"windowing off"], @"  ... one picked again: it loads, nothing is remembered");
        printf("test-enginename: %d fail\n", fails);
    }
    return fails ? 1 : 0;
}
