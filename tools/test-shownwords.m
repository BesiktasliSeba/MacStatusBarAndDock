// test-shownwords.m: our own words apart from what the code goes by (556). Built and run by tools/test-shownwords.sh. What a user has stored (notes,
// folders, answers of the root helpers) reads as before and is written as before; names as shown can change without it.
#import <Foundation/Foundation.h>
#include "common/ShownWords.h"
#include "common/StickyNotes.h"
#include "common/DriveEject.h"
#include "common/AppMenuRules.h"
#include "spotlight/MacSpotlightMatch.h"
static int fails = 0, passes = 0;
static void yes(BOOL v, NSString *what) { if (v) { passes++; return; } fails++; printf("FAIL  %s\n", what.UTF8String); }
static void eq(id got, id want, NSString *what) { yes(got == want || [got isEqual:want], [NSString stringWithFormat:@"%@: got '%@', want '%@'", what, got, want]); }

int main(void) { @autoreleasepool {
    // ---- stored: the notes' file as 1.9.4 writes it, read and written again: the same ----
    NSArray *colors = @[@"Yellow", @"Blue", @"Green", @"Pink", @"Purple", @"Gray"];
    NSMutableArray *notes = [NSMutableArray array];
    for (NSUInteger i = 0; i < colors.count; i++)
        [notes addObject:@{@"id": [NSString stringWithFormat:@"%08lX-0000-4000-8000-000000000000", (unsigned long)i + 1], @"color": colors[i], @"x": @0.5, @"y": @0.25, @"w": @200, @"h": @200, @"text": @"note", @"name": @"Mine"}];
    NSDictionary *stored = @{@"version": @1, @"notes": notes};
    NSData *file = [NSPropertyListSerialization dataWithPropertyList:stored format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
    NSMutableArray *shown = [NSMutableArray array], *kept = [NSMutableArray array]; int skipped = 0;
    yes(MSBDStickyStoreRead(file, 0, shown, kept, &skipped) == MSBDStickyOK && shown.count == colors.count && !skipped, @"a notes file of 1.9.4 is read whole");
    for (NSUInteger i = 0; i < shown.count; i++) yes(MSBDStickyColorIndex(shown[i][@"color"]) == (int)i, [NSString stringWithFormat:@"a stored %@ note keeps its colour", colors[i]]);
    NSDictionary *again = [NSPropertyListSerialization propertyListWithData:MSBDStickyStoreBuild(shown, kept) options:0 format:NULL error:NULL];
    eq(again, stored, @"... and is written as it was, colour words too");
    for (NSString *c in colors) {
        NSString *a = [NSString stringWithFormat:@"1 %@ 200 180", c], *back = nil; double w = 0, h = 0;
        yes(MSBDStickyTrashAttrRead(a, &back, &w, &h) && [back isEqual:c] && w == 200 && h == 180, [NSString stringWithFormat:@"a %@ note from the Trash", c]);
        eq(MSBDStickyTrashAttr(c, 200, 180), a, @"... the Trash's attribute as 1.9.4 writes it");
    }
#ifndef SHOWN_CHANGED
    for (int i = 0; i < MSBD_NOTE_COLORS; i++) eq(MSBDStickyColorShown(i), colors[(NSUInteger)i], @"the colour's word in the menu, in English");
#endif
    // ---- stored: the folders a user's files are in ----
    eq(kMSBDFolderDesktop, @"Desktop", @"On My iPad > Desktop"); eq(kMSBDFolderDocuments, @"Documents", @"On My iPad > Documents");
    // ---- keys between processes, as 1.9.4's app part sends them ----
    eq(MSBDAppMenuOrder(), (@[@"File", @"Edit", @"Format", @"View", @"History", @"Bookmarks", @"Tabs", @"Actions"]), @"the app menus' keys");
    // ---- the Calculator's modes by their action ----
    for (NSString *t in @[@"Basic", @"基本", @"Bilimsel", @"RPN"]) eq(MSBDAppMenuFor(kMSBDCalculatorBundle, nil, @"kbdView:", t), kMSBDAppMenuView, [@"Calculator's mode in View: " stringByAppendingString:t]);
    eq(MSBDAppMenuFor(kMSBDCalculatorBundle, nil, @"kbdCmd:", @"RPN Mode"), kMSBDAppMenuView, @"... and one of a Calculator from before");
    eq(MSBDAppMenuFor(@"com.example.app", nil, @"kbdView:", @"Basic"), kMSBDAppMenuActions, @"another app's kbdView: is not ours");
    // ---- the eject helper's answer (root, English) as the alert says it: 1.9.4's words ----
    NSArray *ans = @[@[@"ok", NSNull.null, NSNull.null],
        @[@"busy: Resource busy", @"The disk “A” wasn’t ejected because one or more programs may be using it.", @"Close the files on it and try again."],
        @[@"error: it is still mounted", @"The disk “A” couldn’t be ejected.", @"It is still mounted."],
        @[@"refused: it isn't a connected drive", @"The disk “A” couldn’t be ejected.", @"It isn't a connected drive."],
        @[@"error: Done already.", @"The disk “A” couldn’t be ejected.", @"Done already."],
        @[@"error: why: more", @"The disk “A” couldn’t be ejected.", @"Why: more."],
        @[@"error: ", @"The disk “A” couldn’t be ejected.", NSNull.null], @[@"nothing", @"The disk “A” couldn’t be ejected.", NSNull.null]];
    for (NSArray *a in ans) { NSString *t = @"x", *m = @"x"; BOOL say = MSBDEjectMessage(a[0], @"A", &t, &m);
        yes(say == (a[1] != NSNull.null), a[0]); eq(t ?: NSNull.null, a[1], [@"title of " stringByAppendingString:a[0]]); eq(m ?: NSNull.null, a[2], [@"text of " stringByAppendingString:a[0]]); }
    eq(MSBDSentence(@"磁盘正在使用。"), @"磁盘正在使用。", @"a Chinese sentence gets no second full stop"); eq(MSBDSentence(@"ディスクは使用中です。"), @"ディスクは使用中です。", @"a Japanese one neither");
    eq(MSBDSentence(@"القرص قيد الاستخدام"), @"القرص قيد الاستخدام.", @"an Arabic one without a stop gets one"); eq(MSBDSentence(@"élément"), @"Élément.", @"a capital with its accent"); eq(MSBDSentence(@""), nil, @"no reason, no sentence");
    // ---- text made from a format ----
    yes(MSBDMadeFrom(@"App Size: %@", @"App Size: 12 MB") && !MSBDMadeFrom(@"App Size: %@", @"Share App") && !MSBDMadeFrom(@"App Size: %@", @"App Sizes"), @"App Size, as before");
    yes(MSBDMadeFrom(@"%@ kullanıyor", @"12 MB kullanıyor") && !MSBDMadeFrom(@"%@ kullanıyor", @"Paylaş") && !MSBDMadeFrom(@"%@", @"anything") && !MSBDMadeFrom(@"App Size: %@", nil), @"... with the size first; never every row");
    // ---- searches: English as before, a script without spaces anywhere ----
    NSArray *score = @[@[@"lock", @"Lock Screen", @"", @3], @[@"screen", @"Lock Screen", @"", @2], @[@"creen", @"Lock Screen", @"", @0], @[@"l", @"Lock Screen", @"", @0], @[@"desk 2", @"Desktop 2", @"", @2],
        @[@"cpu", @"Activity Monitor", @"cpu memory", @1], @[@"new fi", @"New Finder Window", @"", @3], @[@"esk", @"Desktop", @"", @0],
        @[@"显示", @"显示桌面", @"", @3], @[@"桌面", @"显示桌面", @"", @2], @[@"锁", @"锁定屏幕", @"", @3], @[@"屏", @"锁定屏幕", @"", @2], @[@"窗口", @"显示桌面", @"", @0], @[@"ロック", @"画面をロック", @"", @2], @[@"ekranı", @"Ana Ekranı Göster", @"", @2]];
    for (NSArray *s in score) yes(MSPScore(s[0], s[1], s[2]) == [s[3] intValue], [NSString stringWithFormat:@"search '%@' in '%@' is %@ (got %d)", s[0], s[1], s[3], MSPScore(s[0], s[1], s[2])]);
    // ---- our own names ----
    for (NSString *k in @[@"Finder", @"TextEdit", @"Activity Monitor", @"Display Settings", @"Crash Reporter"]) eq(MSBDShownOwnApp(k), k, @"our app's name in English");
    eq(MSBDShownOwnApp(nil), nil, @"no name"); eq(MSBDShownForceQuit(), @"Force Quit", @"Force Quit in English");
    }
    printf("test-shownwords rules: %d pass, %d fail\n", passes, fails);
    return fails ? 1 : 0;
}
