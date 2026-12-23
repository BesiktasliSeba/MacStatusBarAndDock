// test-tvdesktop.m -- the rules of the desktop's icons and sticky notes on an external display (common/TVDesktopRule.h), on the Mac.
// Built by tools/test-tvdesktop.sh; TVDESK_HEADER names the header under test (the real one, or a copy made to fail).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#ifndef TVDESK_HEADER
#define TVDESK_HEADER "../common/TVDesktopRule.h"
#endif
#include TVDESK_HEADER
#include "../common/StickyNotes.h"

static int gFails = 0, gChecks = 0;
#define CHECK(what, ...) do { gChecks++; if (!(__VA_ARGS__)) { gFails++; printf("FAIL  %s\n", what); } } while (0)   // (variadic: a literal's commas)

int main(void) { @autoreleasepool {
    const char *D = "u-AB12CD34", *E = "u-FFFF0000";
    // 1. which desktop shows an icon
    CHECK("an item nobody owns: the iPad shows it", MSBDTVDeskItemShows(NULL, 0, NULL) && MSBDTVDeskItemShows("", 1, NULL));
    CHECK("an item nobody owns: no display shows it", !MSBDTVDeskItemShows(NULL, 0, D) && !MSBDTVDeskItemShows("", 1, D));
    CHECK("a display's item, its desktop up: that display shows it", MSBDTVDeskItemShows(D, 1, D));
    CHECK("a display's item, its desktop up: the iPad does not", !MSBDTVDeskItemShows(D, 1, NULL));
    CHECK("a display's item, its desktop up: another display does not", !MSBDTVDeskItemShows(D, 1, E));
    CHECK("a display's item, the display away: the iPad shows it", MSBDTVDeskItemShows(D, 0, NULL));
    CHECK("a display's item, the display away: no desktop of a display shows it", !MSBDTVDeskItemShows(D, 0, D) && !MSBDTVDeskItemShows(D, 0, E));
    int shown = 0;   // (on exactly one desktop, whatever is up: never on two, never on none)
    for (int up = 0; up <= 1; up++) { int n = MSBDTVDeskItemShows(D, up, NULL) + (up ? MSBDTVDeskItemShows(D, up, D) : 0) + (up ? MSBDTVDeskItemShows(D, up, E) : 0); if (n == 1) shown++; }
    CHECK("an item is on exactly one desktop at a time", shown == 2);
    CHECK("the iPad's record forgets an icon that is gone", MSBDTVDeskIPadForgets(0, NULL) && MSBDTVDeskIPadForgets(0, ""));
    CHECK("... never one that is on a display, and never one it lists", !MSBDTVDeskIPadForgets(0, D) && !MSBDTVDeskIPadForgets(1, NULL) && !MSBDTVDeskIPadForgets(1, D));
    // 2. what a display can own, and what it keeps
    char long255[256], long256[257]; memset(long255, 'a', 255); long255[255] = 0; memset(long256, 'a', 256); long256[256] = 0;
    CHECK("a file's name can be a display's", MSBDTVDeskCanOwn("Notes.txt") && MSBDTVDeskCanOwn(long255));
    CHECK("the drives are nobody's", !MSBDTVDeskCanOwn("/ipad") && !MSBDTVDeskCanOwn("/volume/disk4s1"));
    CHECK("no path, no empty name, no name over 255 bytes", !MSBDTVDeskCanOwn("a/b") && !MSBDTVDeskCanOwn("") && !MSBDTVDeskCanOwn(NULL) && !MSBDTVDeskCanOwn(long256));
    CHECK("a file's place is kept", MSBDTVDeskKeeps("Notes.txt", 0) && MSBDTVDeskKeeps("Notes.txt", 1));
    CHECK("a drive's first place is not kept", !MSBDTVDeskKeeps("/ipad", 0) && !MSBDTVDeskKeeps("/volume/disk4s1", 0));
    CHECK("a drive moved by hand is kept", MSBDTVDeskKeeps("/ipad", 1) && MSBDTVDeskKeeps("/volume/disk4s1", 1));
    CHECK("shares: 0..1 and finite", MSBDTVDeskShareOK(0) && MSBDTVDeskShareOK(1) && MSBDTVDeskShareOK(0.5) && !MSBDTVDeskShareOK(-0.01) && !MSBDTVDeskShareOK(1.01) && !MSBDTVDeskShareOK(NAN) && !MSBDTVDeskShareOK(INFINITY));
    // 3. a new item made on a display
    CHECK("made on the display a moment ago, unknown to both: the display's", MSBDTVDeskClaimsNew(100.5, 100.0, 0, 0) && MSBDTVDeskClaimsNew(100.0 + MSBD_TVDESK_CLAIM_TIME, 100.0, 0, 0));
    CHECK("... not one the iPad's desktop already had", !MSBDTVDeskClaimsNew(100.5, 100.0, 1, 0));
    CHECK("... not after the claim time, not without a make, not before it", !MSBDTVDeskClaimsNew(100.1 + MSBD_TVDESK_CLAIM_TIME, 100.0, 0, 0) && !MSBDTVDeskClaimsNew(5.0, 0.0, 0, 0) && !MSBDTVDeskClaimsNew(99.0, 100.0, 0, 0));
    // 4. sticky notes
    CHECK("a note without a display: the iPad's, on no display", MSBDTVDeskNoteShows(NULL, NULL) && MSBDTVDeskNoteShows("", NULL) && !MSBDTVDeskNoteShows(NULL, D));
    CHECK("a display's note: on that display", MSBDTVDeskNoteShows(D, D));
    CHECK("a display's note: never on the iPad by itself", !MSBDTVDeskNoteShows(D, NULL) && !MSBDTVDeskNoteShows(D, ""));
    CHECK("a display's note: not on another display", !MSBDTVDeskNoteShows(D, E));
    CHECK("the iPad's row lists the notes that name a display", MSBDTVDeskNoteElsewhere(D) && !MSBDTVDeskNoteElsewhere(NULL) && !MSBDTVDeskNoteElsewhere(""));
    // 5. the record's key: the displays' store, not a setting's override
    char key[160], d2[128], p2[128], k2[128];
    CHECK("the record's key is <display>/desktop", MSBDTVDeskRecordKey(key, sizeof key, D) == strlen("u-AB12CD34/desktop") && strcmp(key, "u-AB12CD34/desktop") == 0);
    CHECK("... never the shape of a setting's override", !MSBDDispFlatSplit(key, d2, sizeof d2, p2, sizeof p2, k2, sizeof k2));
    CHECK("... refused for a key that is no display's", MSBDTVDeskRecordKey(key, sizeof key, "../x") == 0 && key[0] == 0 && MSBDTVDeskRecordKey(key, sizeof key, "") == 0 && MSBDTVDeskRecordKey(key, sizeof key, NULL) == 0 && MSBDTVDeskRecordKey(key, sizeof key, "u-ab12cd34") == 0);
    CHECK("... refused when it does not fit", MSBDTVDeskRecordKey(key, 8, D) == 0);
    // 6. the stored record, read and built
    NSDictionary *junk = @{@"items": @{@"Good.txt": @[@0.25, @0.75], @"/ipad": @[@0.9, @0.1], @"a/b": @[@0.1, @0.1], @"Far.txt": @[@1.5, @0.1], @"Nan.txt": @[@(NAN), @0.1],
                                       @"Short.txt": @[@0.1], @"Text.txt": @[@"x", @"y"], @"": @[@0.1, @0.1], @7: @[@0.1, @0.1]},
                           @"hidden": @[@"Good.txt", @7, @"a/b", @"/ipad"]};
    NSDictionary *read = MSBDTVDeskItemsRead(junk);
    CHECK("read: the good entries only", read.count == 2 && [read[@"Good.txt"] isEqual:@[@0.25, @0.75]] && [read[@"/ipad"] isEqual:@[@0.9, @0.1]]);
    CHECK("read: no record, a wrong type: empty, never a crash", MSBDTVDeskItemsRead(nil).count == 0 && MSBDTVDeskItemsRead(@"x").count == 0 && MSBDTVDeskItemsRead(@{@"items": @[@1]}).count == 0);
    NSSet *hid = MSBDTVDeskHiddenRead(junk);
    CHECK("read: the hidden names that are names", hid.count == 2 && [hid containsObject:@"Good.txt"] && [hid containsObject:@"/ipad"]);
    NSMutableDictionary *many = [NSMutableDictionary dictionary];
    for (int i = 0; i < MSBD_TVDESK_MAX + 50; i++) many[[NSString stringWithFormat:@"f%04d.txt", i]] = @[@0.5, @0.5];
    NSDictionary *capped = MSBDTVDeskItemsRead(@{@"items": many});
    CHECK("read: at most the cap, the same ones every time", capped.count == MSBD_TVDESK_MAX && capped[@"f0000.txt"] && !capped[[NSString stringWithFormat:@"f%04d.txt", MSBD_TVDESK_MAX]]);
    NSDictionary *places = @{@"Good.txt": @[@0.25, @0.75], @"/ipad": @[@0.95, @0.08], @"/volume/disk4s1": @[@0.95, @0.2]};
    NSDictionary *built = MSBDTVDeskRecordBuild(places, [NSSet setWithObject:@"/volume/disk4s1"], [NSSet setWithObject:@"Good.txt"]);
    CHECK("built: the file and the drive moved by hand; the iPad drive's first place is not written", [built[@"items"] count] == 2 && built[@"items"][@"Good.txt"] && built[@"items"][@"/volume/disk4s1"] && !built[@"items"][@"/ipad"]);
    CHECK("built: the hidden names", [built[@"hidden"] isEqual:@[@"Good.txt"]]);
    CHECK("built: only the drives at their first places: no record at all", MSBDTVDeskRecordBuild(@{@"/ipad": @[@0.95, @0.08]}, [NSSet set], [NSSet set]) == nil && MSBDTVDeskRecordBuild(@{}, nil, nil) == nil);
    NSDictionary *again = MSBDTVDeskItemsRead(built);
    CHECK("built, then read: the same places", [again isEqual:@{@"Good.txt": @[@0.25, @0.75], @"/volume/disk4s1": @[@0.95, @0.2]}]);
    // (where an item was on the iPad before it went to the display: kept with the record, for the day it comes back)
    NSDictionary *withHome = MSBDTVDeskRecordWithHome(built, @{@"Good.txt": @[@0.1, @0.2], @"Gone.txt": @[@0.3, @0.3], @"/ipad": @[@0.5, @0.5], @"Bad.txt": @[@2, @0]});
    NSDictionary *home = MSBDTVDeskHomeRead(withHome);
    CHECK("home: kept for an item the display has, and only for those", [home isEqual:@{@"Good.txt": @[@0.1, @0.2]}]);
    CHECK("home: the places and hidden names stay as built", [MSBDTVDeskItemsRead(withHome) isEqual:again] && [MSBDTVDeskHiddenRead(withHome) isEqual:[NSSet setWithObject:@"Good.txt"]]);
    CHECK("home: none to keep, no record: as it was", MSBDTVDeskRecordWithHome(built, @{}) == built && MSBDTVDeskRecordWithHome(nil, @{@"Good.txt": @[@0.1, @0.2]}) == nil && MSBDTVDeskHomeRead(built).count == 0);
    NSData *plist = [NSPropertyListSerialization dataWithPropertyList:built format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    CHECK("built: a property list the store can hold", plist.length > 0);
    // 7. a note's display, and the notes' store of the releases before (their reader and writer, unchanged: common/StickyNotes.h)
    NSString *nid = [NSUUID UUID].UUIDString, *nid2 = [NSUUID UUID].UUIDString;
    NSDictionary *onTV = @{@"id": nid, @"color": @"Yellow", @"x": @0.5, @"y": @0.25, @"w": @220, @"h": @180, @"text": @"MSBD Test", @"display": @"u-AB12CD34"};
    NSDictionary *onPad = @{@"id": nid2, @"color": @"Blue", @"x": @0.1, @"y": @0.1, @"w": @220, @"h": @180, @"text": @""};
    CHECK("a note's display is read from its own key", [MSBDTVDeskNoteDisplay(onTV) isEqualToString:@"u-AB12CD34"] && MSBDTVDeskNoteDisplay(onPad) == nil);
    CHECK("... a key that is no display's is no display (the iPad's note, never lost)", MSBDTVDeskNoteDisplay(@{@"display": @"../x"}) == nil && MSBDTVDeskNoteDisplay(@{@"display": @7}) == nil && MSBDTVDeskNoteDisplay(@{@"display": @""}) == nil && MSBDTVDeskNoteDisplay(@"x") == nil);
    CHECK("the iPad's desktop: its own notes, not a display's", MSBDTVDeskNoteOn(onPad, nil) && !MSBDTVDeskNoteOn(onTV, nil));
    CHECK("the display's desktop: its notes, not the iPad's, not another display's", MSBDTVDeskNoteOn(onTV, @"u-AB12CD34") && !MSBDTVDeskNoteOn(onPad, @"u-AB12CD34") && !MSBDTVDeskNoteOn(onTV, @"u-FFFF0000"));
    NSData *store = [NSPropertyListSerialization dataWithPropertyList:@{@"version": @(MSBD_NOTES_VERSION), @"notes": @[onTV, onPad]} format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    NSMutableArray<NSMutableDictionary *> *shownNotes = [NSMutableArray array]; NSMutableArray *kept = [NSMutableArray array]; int skipped = -1;
    MSBDStickyStatus st = MSBDStickyStoreRead(store, 0, shownNotes, kept, &skipped);
    CHECK("the store with a display's note reads as before (version 1, nothing skipped)", st == MSBDStickyOK && shownNotes.count == 2 && skipped == 0);
    CHECK("... the note keeps its display through a read", [shownNotes[0][@"display"] isEqualToString:@"u-AB12CD34"] && [shownNotes[0][@"text"] isEqualToString:@"MSBD Test"]);
    NSDictionary *rewritten = [NSPropertyListSerialization propertyListWithData:MSBDStickyStoreBuild(shownNotes, kept) options:0 format:NULL error:NULL];
    CHECK("... and through a write: a release that does not know the key loses nothing", [rewritten[@"version"] isEqual:@(MSBD_NOTES_VERSION)] && [rewritten[@"notes"] count] == 2 && [rewritten[@"notes"][0][@"display"] isEqualToString:@"u-AB12CD34"] && rewritten[@"notes"][1][@"display"] == nil);
    CHECK("the display key is not one of the keys the older reader rewrites", !MSBDStickyKnownKey(@MSBD_TVDESK_NOTE_KEY));
    printf("%s  TVDesktopRule: %d checks, %d failed\n", gFails ? "FAIL" : "PASS", gChecks, gFails);
    return gFails ? 1 : 0;
} }
