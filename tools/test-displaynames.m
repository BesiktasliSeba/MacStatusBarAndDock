// test-displaynames.m -- displays told apart (1.9.5.2; common/DisplayPrefs.h, common/DisplayRowStore.h): the size, maker and year in a display's id, what a
// maker calls a size, the names shown, the year or number of two that read the same, the user's own name, and one TV remembered twice. Run against the
// Mac's own cfprefsd in scratch domains (tools/test-displaynames.sh).
#import <Foundation/Foundation.h>
#include "../common/DisplayRowStore.h"

static int fails = 0, passes = 0;
#define EXPECT(c, ...) do { if (c) passes++; else { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static BOOL Is(NSString *a, NSString *b) { if (a == b || [a isEqualToString:b]) return YES; printf("      got \"%s\", not \"%s\"\n", a.UTF8String ?: "(nil)", b.UTF8String ?: "(nil)"); return NO; }
static void set(NSString *k, id v) { CFStringRef d = CFSTR(MSBD_DISP_DOMAIN); CFPreferencesSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, d, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(d, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
static void wipe(void) { for (NSString *k in MSBDDispStoreAll()) set(k, nil); }
static NSString *name(NSString *d) { return MSBDDispStoreName(MSBDDispStoreAll(), d); }
static NSString *which(NSString *d) { return MSBDDispStoreWhich(MSBDDispStoreAll(), d); }
static NSDate *Day(int y, int m, int d) { NSDateComponents *c = [NSDateComponents new]; c.year = y; c.month = m; c.day = d; c.hour = 12; return [[NSCalendar currentCalendar] dateFromComponents:c]; }
static NSString *line(NSString *d) { return MSBDDispStoreLine(MSBDDispStoreAll(), d); }
static void info(NSString *d, NSDictionary *i) { set([d stringByAppendingString:@"/info"], i); }
static id at(NSString *d, NSString *k) { return MSBDDispStoreAll()[[d stringByAppendingString:k]]; }

static NSString *const S1 = @"u-4C2DFF71-0000-0000-0120-0103808E5078", *const S2 = @"u-4C2D0372-0000-0000-0120-0103808E5078";   // (a real 65-inch Samsung, as it answers)
static NSString *const S21 = @"u-4C2DFF71-0000-0000-011F-0103808E5078", *const S55 = @"u-4C2D0F11-0000-0000-0120-010380794478";   // (made up: a year before; 121 x 68 cm)
static NSString *const S3 = @"u-4C2D0373-0000-0000-0120-0103808E5078";   // (made up: one more like S1 and S2)
static NSString *const AIR = @"u-10B7520E-11AD-4AEA-9D27-9E853690788F";

int main(void) { @autoreleasepool {
    // ---- the id
    MSBDDispEdid e;
    EXPECT(MSBDDispEdidOf(S1.UTF8String, &e) && !strcmp(e.maker, "SAM") && e.model == 0xFF71 && e.serial == 0 && e.year == 2022 && e.wcm == 142 && e.hcm == 80, "the Samsung's id: SAM, 2022, 142 x 80 cm");
    EXPECT(!MSBDDispEdidOf(AIR.UTF8String, &e) && !MSBDDispEdidOf("u-14803875-6ED1-428A-B223-8B1C4562A66C", &e), "an AirPlay receiver's random id: nothing read");
    const char *odd[] = { NULL, "", "any", "u-678B93CE-0001", "u-4C2DFF71-0000-0000-0120-0103808E507", "u-4C2DFF71-0000-0000-0120-0103808E50788", "u-4C2DFF71000000000120-0103808E50780000", "u-4C2DFF71-0000-0000-0120-0203808E5078",
                          "u-4C2DFF71-0000-0000-0120-0109808E5078", "u-CC2DFF71-0000-0000-0120-0103808E5078", "u-0000FF71-0000-0000-0120-0103808E5078", "u-4C2DFF7G-0000-0000-0120-0103808E5078" };
    for (size_t i = 0; i < sizeof odd / sizeof *odd; i++) EXPECT(!MSBDDispEdidOf(odd[i], &e), "no EDID in \"%s\"", odd[i] ?: "(null)");
    EXPECT(MSBDDispEdidOf("u-4C2DFF71-0000-0000-0100-0103808E5078", &e) && e.year == 0, "no year in the id: not known");

    // ---- sizes: the panel's own sides as the makers' data sheets have them, in whole cm as an EDID has them, and the size it is sold as
    static const struct { int w, h, sold; const char *what; } real[] = {
        { 142, 80, 65, "65 TV (measured)" }, { 143, 80, 65, "65 TV" }, { 144, 81, 65, "65 TV (64.5 and rounding)" }, { 121, 68, 55, "55 TV" }, { 122, 69, 55, "55 TV (54.6 and rounding)" }, { 165, 93, 75, "75 TV" }, { 170, 96, 77, "77 OLED" }, { 184, 103, 83, "83 OLED" },
        { 187, 105, 85, "85 TV" }, { 186, 105, 85, "85 TV" }, { 190, 107, 86, "86 TV" }, { 216, 121, 98, "98 TV" }, { 154, 87, 70, "70 TV" }, { 127, 72, 58, "58 TV" }, { 133, 75, 60, "60 TV" }, { 110, 62, 50, "50 TV" }, { 105, 59, 48, "48 OLED" },
        { 94, 53, 43, "43 TV" }, { 93, 52, 42, "42 OLED" }, { 89, 50, 40, "40 TV" }, { 70, 39, 32, "32 TV and 31.5 monitor" }, { 52, 29, 24, "23.6 monitor" }, { 53, 30, 24, "23.8 monitor" }, { 52, 32, 24, "24 monitor, 16:10" }, { 48, 27, 22, "21.5 monitor" },
        { 54, 30, 25, "24.5 monitor" }, { 60, 34, 27, "27 monitor" }, { 62, 34, 28, "28 monitor" }, { 67, 28, 29, "29 ultrawide" }, { 80, 33, 34, "34 ultrawide" }, { 88, 37, 38, "38 ultrawide" }, { 120, 34, 49, "49 ultrawide" }, { 140, 39, 57, "57 ultrawide" },
        { 46, 52, 28, "27.6, 16:18" }, { 29, 17, 13, "13.3 portable" }, { 31, 17, 14, "14 portable" }, { 34, 19, 15, "15.6 portable" } };
    for (size_t i = 0; i < sizeof real / sizeof *real; i++) EXPECT(MSBDDispInches(real[i].w, real[i].h) == real[i].sold, "%s (%d x %d cm): %d, not %d", real[i].what, real[i].w, real[i].h, real[i].sold, MSBDDispInches(real[i].w, real[i].h));
    static const int none[][2] = { { 0, 0 }, { 142, 0 }, { 0, 80 }, { 16, 9 }, { 16, 10 }, { 160, 90 }, { 160, 100 }, { 1, 1 }, { 255, 10 }, { 10, 200 }, { 255, 255 } };
    for (size_t i = 0; i < sizeof none / sizeof *none; i++) EXPECT(MSBDDispInches(none[i][0], none[i][1]) == 0, "%d x %d cm: no size", none[i][0], none[i][1]);
    EXPECT(Is(MSBDDispStoreSize(S1), @"65-inch") && MSBDDispStoreSize(AIR) == nil && MSBDDispStoreSize(nil) == nil && MSBDDispStoreSize(@"any") == nil, "the size in words, none without one");

    // ---- one alone, connected or not
    wipe();
    info(S1, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @10, @"lastSeen": @100 });
    EXPECT(Is(name(S1), @"SAMSUNG") && Is(line(S1), @"65-inch, 3840 x 2160"), "a display not connected: its size and picture size");
    info(AIR, @{ @"name": @"Bedroom", @"px": @"1920x1080", @"route": @"encoded", @"firstSeen": @5, @"lastSeen": @50 });
    EXPECT(Is(name(AIR), @"Bedroom") && Is(line(AIR), @"1920 x 1080"), "no size known: left out");
    info(@"any", @{ @"name": @"TVOut", @"lastSeen": @20 });
    EXPECT(Is(name(@"any"), @"TV or Monitor") && line(@"any") == nil, "TVOut and nothing known: TV or Monitor, no line");
    EXPECT(Is(MSBDDispStoreOwnName(@{ @"name": @"AirPlay[2-3]", @"route": @"direct" }), @"TV or Monitor") && Is(MSBDDispStoreOwnName(@{ @"name": @"AirPlay[2-3]", @"route": @"encoded" }), @"AirPlay Display")
           && Is(MSBDDispStoreOwnName(@{ @"name": @"TVOut 2" }), @"TVOut 2"), "a screen's inner name: what it is, by its route");
    EXPECT(name(nil) != nil && line(nil) == nil, "no display: no crash");

    // ---- two of one name
    wipe();
    info(S1, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @10, @"lastSeen": @100 });
    info(S55, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @20, @"lastSeen": @90 });
    EXPECT(Is(name(S1), @"SAMSUNG") && Is(name(S55), @"SAMSUNG") && Is(line(S1), @"65-inch, 3840 x 2160") && Is(line(S55), @"55-inch, 3840 x 2160"), "two Samsungs of two sizes: the size says it, no number");
    info(S21, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @30, @"lastSeen": @80 });
    EXPECT(Is(line(S1), @"65-inch, 3840 x 2160, 2022") && Is(line(S21), @"65-inch, 3840 x 2160, 2021") && Is(name(S1), @"SAMSUNG") && Is(line(S55), @"55-inch, 3840 x 2160"), "of one size too: the year, only where it is needed");
    info(S2, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @5, @"lastSeen": @300 });
    EXPECT(Is(name(S2), @"SAMSUNG (1)") && Is(name(S1), @"SAMSUNG (2)") && Is(line(S1), @"65-inch, 3840 x 2160, 2022") && Is(name(S21), @"SAMSUNG"), "all of it the same: numbers, in the order they were first there");
    set(@"connected", @[S1]);
    EXPECT(Is(name(S2), @"SAMSUNG (1)") && Is(name(S1), @"SAMSUNG (2)"), "one is connected: the numbers stay");
    set(@"connected", nil);
    info(S1, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"firstSeen": @10, @"lastSeen": @900 });
    EXPECT(Is(name(S2), @"SAMSUNG (1)") && Is(name(S1), @"SAMSUNG (2)"), "it was the last one there: the numbers stay");
    wipe();
    info(AIR, @{ @"name": @"Living Room", @"px": @"3840x2160", @"route": @"encoded" }); info(@"u-ABCD0001", @{ @"name": @"Living Room", @"px": @"3840x2160", @"route": @"direct" });
    EXPECT(Is(line(AIR), @"3840 x 2160, AirPlay") && Is(line(@"u-ABCD0001"), @"3840 x 2160, Cable") && Is(name(AIR), @"Living Room"), "one over AirPlay, one on the cable: that");
    info(@"u-ABCD0001", @{ @"name": @"Living Room", @"px": @"3840x2160", @"route": @"encoded", @MSBD_DISP_FP_KEY: @"encoded|Wireless|3840x2160|6|1" });
    EXPECT(Is(line(@"u-ABCD0001"), @"3840 x 2160, Cable"), "... a TV on the Lightning adapter is on the cable");

    // ---- the user's own name
    wipe();
    info(S1, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"firstSeen": @10 }); info(S2, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"firstSeen": @5 });
    EXPECT(MSBDDispStoreRename(S1, @"  Living Room\n") && Is(name(S1), @"Living Room") && Is(name(S2), @"SAMSUNG") && Is(at(S1, @"/info")[@"name"], @"SAMSUNG"), "a name typed: shown, the other one needs no number, iPadOS's name untouched");
    info(S1, @{ @"name": @"SAMSUNG QN90B", @"px": @"3840x2160", @"firstSeen": @10 });
    EXPECT(Is(name(S1), @"Living Room"), "iPadOS says another name: the user's stays");
    EXPECT(!MSBDDispStoreRename(S1, @"Living Room"), "the same again: nothing written");
    EXPECT(MSBDDispStoreUseIPad(S1) == 0 && Is(name(S1), @"Living Room") && !MSBDDispStoreHasOwn(MSBDDispStoreAll(), S1), "Use iPad Settings leaves the name");
    EXPECT(MSBDDispStoreRename(S1, @"  ") && Is(name(S1), @"SAMSUNG QN90B") && !at(S1, @"/disp/name") && !MSBDDispStoreRename(S1, @""), "empty: the display's own name back, nothing kept");
    EXPECT(!MSBDDispStoreRename(S1, @"SAMSUNG QN90B") && !at(S1, @"/disp/name"), "its own name typed: nothing kept");
    EXPECT(MSBDDispStoreRename(S2, @"TV") && MSBDDispStoreRename(S1, @"TV") && Is(name(S2), @"TV (1)") && Is(name(S1), @"TV (2)"), "the same name given to both: numbered too");
    EXPECT(!MSBDDispStoreRename(S55, @"Kitchen") && !at(S55, @"/disp/name") && !MSBDDispStoreRename(nil, @"x"), "a display not remembered (any more): nothing written");
    EXPECT(MSBDDispStoreForget(S2) > 0 && !at(S2, @"/disp/name") && Is(name(S1), @"TV"), "Forget This Display takes the name along");
    set([S1 stringByAppendingString:@"/disp/name"], @7);
    EXPECT(Is(name(S1), @"SAMSUNG QN90B"), "something else under the key: not a name");
    NSString *family = @"\U0001F468\u200D\U0001F469\u200D\U0001F467", *forty = [@"" stringByPaddingToLength:40 withString:@"0123456789" startingAtIndex:0];
    EXPECT(Is(MSBDDispNameClean(@"a\tb\r\nc\x01\x7f\u202Ed\u2028e"), @"a b cd e"), "control characters out, a line or tab is a space");
    EXPECT(Is(MSBDDispNameClean([forty stringByAppendingString:@"X"]), forty), "at most 40 characters");
    NSString *fams = [@"" stringByPaddingToLength:family.length * 45 withString:family startingAtIndex:0];
    EXPECT(MSBDDispNameClean(fams).length == family.length * 40, "... counted as one sees them, no emoji cut in two");
    EXPECT(MSBDDispNameClean(@"\u200B\u200E \n") == nil && MSBDDispNameClean(nil) == nil && MSBDDispNameClean(@3) == nil, "nothing to be seen: no name");

    wipe();
    NSString *longOwn = [@"" stringByPaddingToLength:50 withString:@"0123456789" startingAtIndex:0];
    info(S1, @{ @"name": longOwn, @"px": @"3840x2160" });
    EXPECT(!MSBDDispStoreRename(S1, forty) && !at(S1, @"/disp/name") && Is(name(S1), longOwn), "an own name over 40 characters, its field opened and left: nothing kept");

    // ---- where no line stands under the name
    wipe();
    info(S1, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"firstSeen": @10 });
    EXPECT(Is(which(S1), @"SAMSUNG"), "a question about the only one: its name");
    info(S55, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"firstSeen": @11 });
    EXPECT(Is(which(S1), @"SAMSUNG (65-inch)") && Is(which(S55), @"SAMSUNG (55-inch)"), "two of one name: the size with it");
    info(S2, @{ @"name": @"SAMSUNG", @"px": @"1920x1080", @"firstSeen": @12 });
    EXPECT(Is(which(S1), @"SAMSUNG (65-inch, 3840 x 2160)") && Is(which(S2), @"SAMSUNG (65-inch, 1920 x 1080)") && Is(which(S55), @"SAMSUNG (55-inch)"), "... of one size too: the whole line");
    MSBDDispStoreRename(S1, @"Living Room");
    EXPECT(Is(which(S1), @"Living Room") && Is(which(S2), @"SAMSUNG (65-inch)"), "... one renamed: the two left are told apart by their size");
    info(S2, @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"firstSeen": @12 }); MSBDDispStoreRename(S1, @"");
    EXPECT(Is(which(S1), @"SAMSUNG (1)") && Is(which(S2), @"SAMSUNG (2)"), "two with a number: that says it");

    // ---- the day
    NSDate *now = Day(2026, 12, 24);
    NSString *(^day)(NSDate *, NSString *) = ^(NSDate *d, NSString *l) { return MSBDDispStoreDay(@(d.timeIntervalSince1970), now, [NSLocale localeWithLocaleIdentifier:l]); };
    EXPECT(Is(day(Day(2026, 12, 12), @"en_US"), @"December 12") && Is(day(Day(2025, 11, 19), @"en_US"), @"November 19, 2025"), "a day as the iPad writes it, with its year when that is another one (US)");
    EXPECT(Is(day(Day(2026, 12, 12), @"en_GB"), @"12 December") && Is(day(Day(2025, 11, 19), @"en_GB"), @"19 November 2025"), "... (UK)");
    EXPECT(Is(day(Day(2026, 12, 12), @"en_TR"), @"12 December") && Is(day(Day(2025, 11, 19), @"en_TR"), @"19 November 2025"), "... English in Turkey: one order with a year and without");
    int turned = 0;
    for (NSString *l in [NSLocale availableLocaleIdentifiers]) { NSString *a = day(Day(2026, 12, 12), l), *b = day(Day(2025, 12, 12), l); if (!a.length || !b.length) turned++; }
    EXPECT(turned == 0, "every region has both");
    int round = 0;   // (of the three above; macOS 11 turns none of them round: the altered copy without the rule cannot be judged there)
    for (NSString *l in @[@"en_US", @"en_GB", @"en_TR"]) {
        NSLocale *loc = [NSLocale localeWithLocaleIdentifier:l];
        BOOL first[2]; int i = 0;
        for (NSString *t in @[@"dMMMMy", @"dMMMM"]) { NSString *f = [NSDateFormatter dateFormatFromTemplate:t options:0 locale:loc]; first[i++] = [f rangeOfString:@"d"].location < [f rangeOfString:@"M"].location; }
        round += first[0] != first[1];
    }
    printf("regions that turn day and month round beside a year: %d\n", round);
    EXPECT(!MSBDDispStoreDay(nil, now, [NSLocale currentLocale]) && !MSBDDispStoreDay(@0, now, [NSLocale currentLocale]) && !MSBDDispStoreDay(@"x", now, [NSLocale currentLocale]), "not known: none");

    // ---- one TV remembered twice
    wipe();
    EXPECT(MSBDDispEdidAlike(S1.UTF8String, S2.UTF8String) && !MSBDDispEdidAlike(S1.UTF8String, S1.UTF8String) && !MSBDDispEdidAlike(S1.UTF8String, S21.UTF8String) && !MSBDDispEdidAlike(S1.UTF8String, S55.UTF8String)
           && !MSBDDispEdidAlike(S1.UTF8String, "u-1E6DFF71-0000-0000-0120-0103808E5078") && !MSBDDispEdidAlike(AIR.UTF8String, S1.UTF8String), "alike: the same maker, size and year only");
    EXPECT(MSBDDispEdidOther(S1.UTF8String, S55.UTF8String) && MSBDDispEdidOther(S1.UTF8String, S21.UTF8String) && !MSBDDispEdidOther(S1.UTF8String, S2.UTF8String) && !MSBDDispEdidOther(S1.UTF8String, S1.UTF8String)
           && !MSBDDispEdidOther(S1.UTF8String, AIR.UTF8String) && !MSBDDispEdidOther(AIR.UTF8String, "u-678B93CE-0001") && !MSBDDispEdidOther(NULL, S1.UTF8String), "certainly another: by size or year; never by a model number alone or for an id that is no EDID");
    EXPECT(MSBDDispEdidAlike("u-4C2DFF71-0000-0001-0120-0103808E5078", S2.UTF8String) && !MSBDDispEdidAlike("u-4C2DFF71-0000-0001-0120-0103808E5078", "u-4C2D0372-0000-0002-0120-0103808E5078"), "... two serial numbers: two TVs");
    info(S1, @{ @"name": @"SAMSUNG", @"lastSeen": @100, @"firstSeen": @1 }); info(S2, @{ @"name": @"SAMSUNG", @"lastSeen": @200, @"firstSeen": @2, @"ids": @[@"u-X1"] }); info(S55, @{ @"name": @"SAMSUNG" });
    EXPECT([MSBDDispStoreTwins(MSBDDispStoreAll(), S1) isEqualToArray:@[S2]] && MSBDDispStoreTwins(MSBDDispStoreAll(), S55).count == 0 && MSBDDispStoreTwins(MSBDDispStoreAll(), nil).count == 0, "offered for that one only");
    info(S1, @{ @"name": @"SAMSUNG", @"lastSeen": @100, @"firstSeen": @1, @MSBD_DISP_WITH_KEY: @[S2] });
    EXPECT(MSBDDispStoreTwins(MSBDDispStoreAll(), S1).count == 0 && MSBDDispStoreTwins(MSBDDispStoreAll(), S2).count == 0 && MSBDDispStoreJoin(S1, S2) == nil && at(S1, @"/info"), "once connected together: two TVs, never joined");
    info(S1, @{ @"name": @"SAMSUNG", @"lastSeen": @100, @"firstSeen": @1 });
    set(@"connected", @[S1, S2]); EXPECT(MSBDDispStoreTwins(MSBDDispStoreAll(), S1).count == 0, "both connected now: two TVs"); set(@"connected", nil);
    EXPECT(MSBDDispStoreJoin(S1, S55) == nil && MSBDDispStoreJoin(S1, nil) == nil && at(S1, @"/info"), "not alike: refused");
    // (a third TV of the same kind, once connected together with the older entry; the older entry's rotation, the mirrored picture's in both)
    info(S1, @{ @"name": @"SAMSUNG", @"lastSeen": @100, @"firstSeen": @1, @MSBD_DISP_WITH_KEY: @[S3] }); info(S3, @{ @"name": @"SAMSUNG", @"lastSeen": @150, @"firstSeen": @3 });
    info(S2, @{ @"name": @"SAMSUNG", @"lastSeen": @200, @"firstSeen": @2, @"ids": @[@"u-X1"], @MSBD_DISP_WITH_KEY: @[S55] });
    set([S1 stringByAppendingString:@"/disp/turn"], @1); set([S1 stringByAppendingString:@"/disp/mirrorTurn"], @3); set([S2 stringByAppendingString:@"/disp/mirrorTurn"], @2);
    set([S1 stringByAppendingString:@"/dock/dockIconSize"], @0.5); set([S2 stringByAppendingString:@"/dock/dockIconSize"], @0.9); MSBDDispStoreRename(S1, @"Living Room");
    // (what only the older entry has: a switch, a choice, one over a value of a wrong form; not a value of a wrong form of its own, nor a record that is no row)
    set([S1 stringByAppendingString:@"/dock/autoHideDock"], @YES); set([S1 stringByAppendingString:@"/msb/windowSize"], @"large"); set([S1 stringByAppendingString:@"/msb/autoHideStatusBar"], @YES); set([S2 stringByAppendingString:@"/msb/autoHideStatusBar"], @"x");
    set([S1 stringByAppendingString:@"/dock/magnification"], @99); set([S1 stringByAppendingString:@"/disp/scalePending"], @{ @"old": @1 }); set([S1 stringByAppendingString:@"/msb/newWindowsFill"], @NO); set([S2 stringByAppendingString:@"/msb/newWindowsFill"], @YES);
    remove(MSBD_GUARD_RECENT);
    EXPECT(Is(MSBDDispStoreJoin(S1, S2), S2) && !at(S1, @"/info") && !at(S1, @"/dock/dockIconSize") && [at(S2, @"/dock/dockIconSize") doubleValue] == 0.9, "joined: the one connected last stays with its settings, the other goes");
    EXPECT([at(S2, @"/dock/autoHideDock") isEqual:@YES] && Is(at(S2, @"/msb/windowSize"), @"large") && [at(S2, @"/msb/autoHideStatusBar") isEqual:@YES], "... a setting only the other had goes over to it");
    EXPECT([at(S2, @"/msb/newWindowsFill") isEqual:@YES] && !at(S2, @"/dock/magnification") && !at(S2, @"/disp/scalePending"), "... where both have one its own stays; nothing damaged and no record goes over");
    int left = 0; for (NSString *k in MSBDDispStoreAll()) if ([k hasPrefix:[S1 stringByAppendingString:@"/"]]) left++;
    EXPECT(left == 0, "... and nothing is left under the other id");
    EXPECT([at(S2, @"/info")[@"firstSeen"] isEqual:@1] && [at(S2, @"/disp/turn") isEqual:@1] && [at(S2, @"/disp/mirrorTurn") isEqual:@2], "... it is known since the earlier day, and stands the way the other stood where it had none of its own");
    EXPECT([at(S2, @"/info")[@MSBD_DISP_WITH_KEY] isEqual:(@[S3, S55])] && MSBDDispStoreTwins(MSBDDispStoreAll(), S2).count == 0 && MSBDDispStoreTwins(MSBDDispStoreAll(), S3).count == 0, "... a display the other was connected with is never offered as this one");
    NSString *noted = [NSString stringWithContentsOfFile:@MSBD_GUARD_RECENT encoding:NSUTF8StringEncoding error:NULL] ?: @"";
    EXPECT([noted containsString:[S2 stringByAppendingString:@"/dock/autoHideDock"]] && ![noted containsString:S1] && ![noted containsString:@"newWindowsFill"], "... a switch turned on by it is noted for the crash guard, as one switched on by hand");
    EXPECT([at(S2, @"/info")[@"ids"] isEqual:(@[@"u-X1", S1])] && Is(name(S2), @"Living Room") && at(S55, @"/info"), "... its id belongs to it now, a name only the other had is kept, a third display stays");
    wipe();
    printf("test-displaynames: %d passed, %d failed\n", passes, fails);
    } return fails ? 1 : 0; }
