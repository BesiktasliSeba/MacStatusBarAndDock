// test-pieceback.m -- a piece the crash guard keeps off (no switch in Settings: the battery menu's time until full) comes back with the next install:
// the root helper's real step (macsettings/sshtoggled/main.m PiecesBackAtInstall, cut out by test-pieceback.sh as code.inc) on files of its own and a
// stand-in for mobile's settings.
#import <Foundation/Foundation.h>
#include <unistd.h>
#include "common/VersionGate.h"
#define ELog(...) ((void)[NSString stringWithFormat:__VA_ARGS__])
#define PIECE_STEP_FILE "step.txt"     // (in the test's own folder)
#define PIECE_RECORD_FILE "record.txt"
static NSMutableDictionary *gStore; static int gWrites, gAsMobile;
static CFPropertyListRef simCopy(CFStringRef k) { id v = gStore[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
static void simSet(CFStringRef k, CFTypeRef v) { gWrites++; if (v) gStore[(__bridge NSString *)k] = (__bridge id)v; else [gStore removeObjectForKey:(__bridge NSString *)k]; }
#define CFPreferencesCopyValue(k, d, u, h) simCopy(k)
#define CFPreferencesSetValue(k, v, d, u, h) simSet(k, v)
#define CFPreferencesSynchronize(d, u, h) ((void)(d))
static BOOL AsMobile(BOOL (^work)(void)) { gAsMobile++; return work(); }
static NSData *MobileFileData(NSString *path) { return [NSData dataWithContentsOfFile:path]; }
#include "code.inc"
static int fails;
static void check(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static void put(NSString *p, NSString *t) { if (t) [t writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:NULL]; else unlink(p.fileSystemRepresentation); }
static NSString *get(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:NULL]; }
static void install(NSString *step, NSString *record, id action) {
    put(@"step.txt", step); put(@"record.txt", record);
    gStore = [NSMutableDictionary dictionaryWithObject:@"kept" forKey:@"dockColor"]; gStore[@"crashGuardAction"] = action; gWrites = gAsMobile = 0;
    AFTER_INSTALL;
}
#define TIME_STEP @"skip batteryTimeUntilFull the battery menu|the time until full in the battery menu\n"
#define TIME_PART @"part batteryTimeUntilFull the battery menu|the time until full in the battery menu\n"
#define DOCK_STEP @"skip DockMagnification the Dock|the Dock\n"
#define DOCK_PART @"part DockMagnification the Dock|the Dock\n"
#define HEAD @"time 1000\naction 4\nbuild 1.9.5.2\n"
int main(void) { @autoreleasepool {
    install(@"row 1000\n" TIME_STEP, HEAD TIME_PART, @4);
    check("only the time until full is off: the list goes, so it runs again", !get(@"step.txt"));
    check("  ... the guard's note goes too (nothing is off any more)", !gStore[@"crashGuardAction"] && [gStore[@"dockColor"] isEqual:@"kept"]);
    check("  ... and the guard's record, which names nothing else (Report a Problem reads it for 7 days)", !get(@"record.txt"));
    check("  ... all as mobile", gAsMobile >= 3);
    install(@"row 1000\n" DOCK_STEP TIME_STEP, HEAD DOCK_PART TIME_PART, @4);
    check("the Dock is off as well: it stays off", [get(@"step.txt") isEqual:@"row 1000\n" DOCK_STEP]);
    check("  ... with its note and its line in the record", [gStore[@"crashGuardAction"] isEqual:@4] && !gWrites && [get(@"record.txt") isEqual:HEAD DOCK_PART]);
    NSString *feature = @"feature com.besiktasliseba.macstatusbar wifiMenu 0 Wi-Fi Menu|the Wi-Fi menu\n";
    install(@"row 1000\n" TIME_STEP, [HEAD stringByAppendingFormat:@"%@%@", feature, TIME_PART], @4);
    check("the guard also turned a switch off: the list goes, the note that explains the switch stays", !get(@"step.txt") && [gStore[@"crashGuardAction"] isEqual:@4] && [get(@"record.txt") hasSuffix:feature]);
    install(@"row 1000\n" TIME_STEP, HEAD TIME_PART, @2);
    check("the note is about something else (the whole tweak off): it stays", !get(@"step.txt") && [gStore[@"crashGuardAction"] isEqual:@2] && !gWrites);
    install(@"row 1000\n" DOCK_STEP, HEAD DOCK_PART, @4);
    check("another part off, not this piece: nothing is touched", [get(@"step.txt") isEqual:@"row 1000\n" DOCK_STEP] && !gWrites && [gStore[@"crashGuardAction"] isEqual:@4]);
    install(@"row 1000\nskip batteryTimeUntilFullOther x|y\n", nil, @4);
    check("a name that only begins the same: nothing is touched", [get(@"step.txt") hasSuffix:@"Other x|y\n"] && !gWrites);
    // (the names of the switches an earlier step turned off, common/CrashGuard.h MSBDGuardKeepEarlier: only the note shows them)
    NSString *earlier = @"earlier com.besiktasliseba.macstatusbar wifiMenu Wi-Fi Menu\n", *sw = @"switch com.besiktasliseba.dockmagnification dockMagnify Magnification\n";
    install(@"row 1000\n" TIME_STEP, [HEAD stringByAppendingFormat:@"%@%@", TIME_PART, earlier], @4);
    check("an earlier step had turned a switch off: the note that names it stays", !get(@"step.txt") && [gStore[@"crashGuardAction"] isEqual:@4] && !gWrites && [get(@"record.txt") isEqual:[HEAD stringByAppendingString:earlier]]);
    NSString *on1 = @"earlieron com.besiktasliseba.macstatusbar stockStatusBar Status Bar Style\n";
    install(@"row 1000\n" TIME_STEP, [HEAD stringByAppendingFormat:@"%@%@", TIME_PART, on1], @4);
    check("  ... or had turned one on: the same", !get(@"step.txt") && [gStore[@"crashGuardAction"] isEqual:@4] && !gWrites && [get(@"record.txt") isEqual:[HEAD stringByAppendingString:on1]]);
    // (a record of 1.9.5 or before, where Show Time Until Full was a switch: it has no row any more, so no note names it)
    NSString *was = @"feature com.besiktasliseba.macstatusbar batteryTimeUntilFull 0 Show Time Until Full|the battery menu\n";
    install(@"row 1000\n", [HEAD stringByAppendingString:was], @4);
    check("a note of 1.9.5 names only Show Time Until Full: the note and its record go", !gStore[@"crashGuardAction"] && !get(@"record.txt") && [get(@"step.txt") isEqual:@"row 1000\n"]);
    install(nil, [HEAD stringByAppendingFormat:@"%@%@", was, feature], @4);
    check("  ... it names another switch too: that stays, with the note", [gStore[@"crashGuardAction"] isEqual:@4] && [get(@"record.txt") isEqual:[HEAD stringByAppendingString:feature]]);
    install(@"row 1000\n" DOCK_STEP, [HEAD stringByAppendingFormat:@"%@%@", was, DOCK_PART], @4);
    check("  ... the Dock is off too: that stays, with the note", [gStore[@"crashGuardAction"] isEqual:@4] && [get(@"step.txt") hasSuffix:DOCK_STEP] && [get(@"record.txt") isEqual:HEAD DOCK_PART]);
    NSString *head1 = @"time 1000\naction 1\nbuild 1.9.5\n", *on = @"switch com.besiktasliseba.macstatusbar batteryTimeUntilFull Show Time Until Full\n";
    install(nil, [head1 stringByAppendingString:on], @1);
    check("turned off because it was the switch turned on last: the note and its record go", !gStore[@"crashGuardAction"] && !get(@"record.txt"));
    install(nil, [head1 stringByAppendingFormat:@"%@%@", on, sw], @1);
    check("  ... with another switch: that stays, with the note", [gStore[@"crashGuardAction"] isEqual:@1] && [get(@"record.txt") isEqual:[head1 stringByAppendingString:sw]]);
    install(nil, [@"time 1000\naction 2\n" stringByAppendingString:@"earlier com.besiktasliseba.macstatusbar batteryTimeUntilFull Show Time Until Full\n"], @2);
    check("the whole tweak is off and it was an earlier step's: the line goes, the note stays", [gStore[@"crashGuardAction"] isEqual:@2] && [get(@"record.txt") isEqual:@"time 1000\naction 2\n"]);
    install(nil, [@"time 1000\naction 4\n" stringByAppendingString:was], @2);
    check("the note now is not that record's: the note stays, the record too", [gStore[@"crashGuardAction"] isEqual:@2] && !gWrites && [get(@"record.txt") isEqual:@"time 1000\naction 4\n"]);
    install(nil, HEAD, @4);
    check("a note without a name of ours: nothing is touched", [gStore[@"crashGuardAction"] isEqual:@4] && !gWrites && !gAsMobile);
    install(nil, nil, nil);
    check("nothing was ever off: no file, no write", !get(@"step.txt") && !get(@"record.txt") && !gWrites);
    printf("RESULT: %s\n", fails ? "FAIL" : "PASS");
    return fails != 0;
} }
