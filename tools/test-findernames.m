// test-findernames.m -- Finder's keys and names (common/SelectRule.h, common/FinderNames.h). Run by tools/test-findernames.sh.
#define MSBD_FINDER_NAMES_IMPL 1
#import "FinderNames.h"
#import "SelectRule.h"
static int gBad, gRows;
static void Row(NSString *what, BOOL ok) { gRows++; if (!ok) gBad++; printf("%s %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static BOOL Same(id a, id b) { return a == b || [a isEqual:b]; }
int main(void) { @autoreleasepool {
    // the keys: 7 icons, 3 to a row
    Row(@"icons: down goes a row down, up a row up", MSBDSelectGo(MSBD_GO_DOWN, 1, 3, 1, 7) == 4 && MSBDSelectGo(MSBD_GO_UP, 1, 3, 4, 7) == 1);
    Row(@"icons: down onto a short last row takes its last item, on the last row it stays", MSBDSelectGo(MSBD_GO_DOWN, 1, 3, 5, 7) == 6 && MSBDSelectGo(MSBD_GO_DOWN, 1, 3, 6, 7) == 6);
    Row(@"icons: up on the first row stays", MSBDSelectGo(MSBD_GO_UP, 1, 3, 2, 7) == 2);
    Row(@"icons: left and right by one, held at the ends", MSBDSelectGo(MSBD_GO_RIGHT, 1, 3, 2, 7) == 3 && MSBDSelectGo(MSBD_GO_LEFT, 1, 3, 0, 7) == 0 && MSBDSelectGo(MSBD_GO_RIGHT, 1, 3, 6, 7) == 6);
    Row(@"list: up and down by one, whatever the columns", MSBDSelectGo(MSBD_GO_DOWN, 0, 3, 1, 7) == 2 && MSBDSelectGo(MSBD_GO_UP, 0, 3, 1, 7) == 0 && MSBDSelectGo(MSBD_GO_UP, 0, 3, 0, 7) == 0);
    Row(@"nothing selected: down starts at the top, up at the end; an empty folder: nothing", MSBDSelectGo(MSBD_GO_DOWN, 0, 1, -1, 7) == 0 && MSBDSelectGo(MSBD_GO_UP, 0, 1, -1, 7) == 6 && MSBDSelectGo(MSBD_GO_DOWN, 0, 1, -1, 0) == -1);
    Row(@"first and last", MSBDSelectGo(MSBD_GO_FIRST, 1, 3, 4, 7) == 0 && MSBDSelectGo(MSBD_GO_LAST, 1, 3, 4, 7) == 6);
    long a, b; MSBDSelectRange(4, 2, &a, &b); BOOL up = a == 2 && b == 4; MSBDSelectRange(4, 6, &a, &b);
    Row(@"Shift: the range turns round at the anchor", up && a == 4 && b == 6);
    Row(@"scrolling: Home, End, a page keeps a little and stops at the ends", MSBDScrollTo(MSBD_SCROLL_HOME, 500, 300, -10, 900, 26) == -10 && MSBDScrollTo(MSBD_SCROLL_END, 0, 300, 0, 900, 26) == 900
        && MSBDScrollTo(MSBD_SCROLL_PAGE_DOWN, 100, 300, 0, 900, 26) == 374 && MSBDScrollTo(MSBD_SCROLL_PAGE_DOWN, 800, 300, 0, 900, 26) == 900 && MSBDScrollTo(MSBD_SCROLL_PAGE_UP, 100, 300, 0, 900, 26) == 0);

    NSArray *n = @[@"Zebra.txt", @"alpha", @"Éclair", @"item 10", @"item 2", @"İstanbul.png", @"报告.pdf"];
    Row(@"typing finds the beginning of a name, whatever its case or accents", MSBDTypeSelect(n, @"AL") == 1 && MSBDTypeSelect(n, @"ec") == 2 && MSBDTypeSelect(n, @"报") == 6);
    Row(@"typing: of several the first in name order", MSBDTypeSelect(n, @"item") == 4);
    Row(@"typing: no such name goes to the next one after it", MSBDTypeSelect(n, @"d") == 2 && MSBDTypeSelect(@[@"a", @"b"], @"x") == 1);
    Row(@"typing nothing, or in an empty folder: nothing", MSBDTypeSelect(n, @"") == -1 && MSBDTypeSelect(@[], @"a") == -1);
    NSArray *t = @[@"c", @"a", @"b"];
    Row(@"Tab goes on in name order and round, Shift-Tab back", MSBDTabSelect(t, 1, NO) == 2 && MSBDTabSelect(t, 0, NO) == 1 && MSBDTabSelect(t, 1, YES) == 0 && MSBDTabSelect(t, -1, NO) == 1 && MSBDTabSelect(@[], -1, NO) == -1);

    NSString *o, *w, *k;
    Row(@"a new extension is asked about, Keep gives the old one", MSBDNameExtensionAsk(@"a.txt", @"b.md", NO, &o, &w, &k) == MSBD_EXT_CHANGED && Same(o, @"txt") && Same(w, @"md") && Same(k, @"b.txt"));
    Row(@"Keep gives the whole of tar.gz back", MSBDNameExtensionAsk(@"a.tar.gz", @"b.zip", NO, &o, &w, &k) == MSBD_EXT_CHANGED && Same(k, @"b.tar.gz") && MSBDNameExtensionAsk(@"a.tar.gz", @"b", NO, &o, &w, &k) == MSBD_EXT_REMOVED && Same(k, @"b.tar.gz") && MSBDNameExtensionAsk(@"a.txt", @"b.tar.gz", NO, &o, &w, &k) == MSBD_EXT_CHANGED && Same(k, @"b.txt"));
    Row(@"a lost extension is asked about", MSBDNameExtensionAsk(@"a.txt", @"b", NO, &o, &w, &k) == MSBD_EXT_REMOVED && Same(k, @"b.txt"));
    Row(@"an added extension is asked about", MSBDNameExtensionAsk(@"a", @"a.zip", NO, &o, &w, &k) == MSBD_EXT_ADDED && Same(k, @"a"));
    Row(@"the same extension, or only its case: no question", MSBDNameExtensionAsk(@"a.txt", @"b.TXT", NO, &o, &w, &k) == MSBD_EXT_SAME && MSBDNameExtensionAsk(@"a.tar.gz", @"b.gz", NO, &o, &w, &k) == MSBD_EXT_SAME);
    Row(@"a folder, and words after a dot: no question", MSBDNameExtensionAsk(@"v1.0", @"v1.1", YES, &o, &w, &k) == MSBD_EXT_SAME && MSBDNameExtensionAsk(@"1. Intro", @"2. The Beginning", NO, &o, &w, &k) == MSBD_EXT_SAME && MSBDNameExtensionAsk(@"notes.thefirstoneofthemall", @"notes.andthenthesecondone", NO, &o, &w, &k) == MSBD_EXT_SAME);
    NSSet *have = [NSSet setWithArray:@[@"a.txt alias", @"a.txt alias 2"]];
    Row(@"an alias's name, and the next free one", Same(MSBDAliasName(@"b", ^BOOL(NSString *x) { return [have containsObject:x]; }), @"b alias") && Same(MSBDAliasName(@"a.txt", ^BOOL(NSString *x) { return [have containsObject:x]; }), @"a.txt alias 3"));

    MSBDRenameSpec *s = [MSBDRenameSpec new]; NSArray *was = @[@"IMG_1.jpg", @"img_2.JPG", @"folder.v1", @"x.tar.gz"], *dirs = @[@NO, @NO, @YES, @NO];
    NSDate *day = [NSDate dateWithTimeIntervalSince1970:1766600000]; NSArray *dates = @[day, day, day, day];
    s.mode = MSBD_REN_REPLACE; s.find = @"img_"; s.with = @"Trip ";
    Row(@"Replace Text: in the name, never in the extension", Same(MSBDRenameNames(s, was, dirs, dates), (@[@"Trip 1.jpg", @"Trip 2.JPG", @"folder.v1", @"x.tar.gz"])));
    s.find = @"jpg"; Row(@"Replace Text: the extension's own letters stay", Same(MSBDRenameNames(s, was, dirs, dates)[0], @"IMG_1.jpg"));
    s.find = @""; Row(@"Replace Text: nothing to find changes nothing", Same(MSBDRenameNames(s, was, dirs, dates), was));
    s.mode = MSBD_REN_ADD; s.text = @"-old";
    Row(@"Add Text: after the name, before the extension", Same(MSBDRenameNames(s, was, dirs, dates), (@[@"IMG_1-old.jpg", @"img_2-old.JPG", @"folder.v1-old", @"x-old.tar.gz"])));
    s.before = YES; s.text = @"old "; Row(@"Add Text: before the name", Same(MSBDRenameNames(s, was, dirs, dates)[0], @"old IMG_1.jpg"));
    s.mode = MSBD_REN_FORMAT; s.before = NO; s.text = @"File "; s.start = 9;
    Row(@"Format: name and index, counting on", Same(MSBDRenameNames(s, was, dirs, dates), (@[@"File 9.jpg", @"File 10.JPG", @"File 11", @"File 12.tar.gz"])));
    s.format = MSBD_REN_COUNTER; Row(@"Format: name and counter, five places", Same(MSBDRenameNames(s, was, dirs, dates)[0], @"File 00009.jpg"));
    s.format = MSBD_REN_DATE; s.text = @"Trip"; NSArray *dn = MSBDRenameNames(s, was, dirs, dates);
    Row(@"Format: name and date, the second of the same second gets a number", [dn[0] hasPrefix:@"Trip 2025-12-2"] && [dn[0] hasSuffix:@".jpg"] && [dn[1] hasSuffix:@" 2.JPG"] && [NSSet setWithArray:dn].count == 4);

    NSSet *there = [NSSet setWithArray:@[@"1", @"2", @"3", @"Other"]];
    Row(@"names: 1 to 2 and 2 to 3 is fine when 3 moves too: the last one first, nobody steps aside", !MSBDRenameProblem(@[@"1", @"2", @"3"], @[@"2", @"3", @"4"], there) && Same(MSBDRenameSteps(@[@"1", @"2", @"3"], @[@"2", @"3", @"4"]), (@[@[@2, @0], @[@1, @0], @[@0, @0]])));
    Row(@"names: the same begun in the middle, and one that keeps its name", Same(MSBDRenameSteps(@[@"2", @"1", @"x", @"3"], @[@"3", @"2", @"x", @"4"]), (@[@[@3, @0], @[@0, @0], @[@1, @0]])));
    Row(@"names: where they go round one steps aside and comes back last", Same(MSBDRenameSteps(@[@"a", @"b", @"c"], @[@"b", @"c", @"a"]), (@[@[@0, @1], @[@2, @0], @[@1, @0], @[@0, @2]])));
    int fits = 1; srandom(583);   // (any order of names: each is free when its turn comes, and at the end everybody has the new one)
    for (int k = 0; k < 400; k++) {
        NSMutableArray *a = [NSMutableArray array], *b = [NSMutableArray array]; int n = 2 + (int)(random() % 7);
        for (int i = 0; i < n; i++) { [a addObject:[NSString stringWithFormat:@"%d", i]]; [b addObject:[NSString stringWithFormat:@"%d", i + (int)(random() % 3 == 0)]]; }
        for (int i = n - 1; i > 0; i--) [b exchangeObjectAtIndex:(NSUInteger)i withObjectAtIndex:(NSUInteger)(random() % (i + 1))];
        if ([NSSet setWithArray:b].count != b.count) { k--; continue; }
        NSMutableDictionary *at = [NSMutableDictionary dictionary]; for (NSString *x in a) at[x] = x; NSString *aside = nil; int asides = 0;
        for (NSArray<NSNumber *> *s1 in MSBDRenameSteps(a, b)) {
            NSString *me = a[s1[0].unsignedIntegerValue], *to = b[s1[0].unsignedIntegerValue]; int how = s1[1].intValue;
            if (how == MSBD_STEP_ASIDE) { if (aside || ![at[me] isEqual:me]) fits = 0; aside = me; asides++; [at removeObjectForKey:me]; continue; }
            if (at[to]) fits = 0;
            if (how == MSBD_STEP_BACK) { if (![aside isEqual:me]) fits = 0; aside = nil; } else { if (![at[me] isEqual:me]) fits = 0; [at removeObjectForKey:me]; }
            at[to] = me;
        }
        if (aside || asides > n / 2) fits = 0;
        for (int i = 0; i < n; i++) if (![at[b[(NSUInteger)i]] isEqual:a[(NSUInteger)i]]) fits = 0;
    }
    Row(@"names: 400 mixed ones, each name free when its turn comes", fits);
    Row(@"names: the one that steps aside can still be read", Same(MSBDNameAside(@"Trip.tar.gz", NO), @"Trip (renaming).tar.gz") && Same(MSBDNameAside(@"Notes", NO), @"Notes (renaming)") && Same(MSBDNameAside(@"Backup v1.2", YES), @"Backup v1.2 (renaming)"));
    NSString *longest = [[@"" stringByPaddingToLength:125 withString:@"ş" startingAtIndex:0] stringByAppendingString:@".jpeg"], *beside = MSBDNameAside(longest, NO);
    Row(@"names: ... also with 255 bytes: cut between letters, its extension kept, room for a number", strlen(longest.UTF8String) == 255 && strlen(beside.UTF8String) <= 240 && strlen(beside.UTF8String) > 236 && [beside hasSuffix:@"ş (renaming).jpeg"]);
    // (the iPad's own disk keeps "Photo 1" and "photo 1" apart: a name is free when both have gone)
    NSArray *two = MSBDRenameSteps(@[@"Photo 2", @"Photo 1", @"photo 1"], @[@"Photo 1", @"Photo 2", @"Photo 3"]); NSMutableArray *disk = [@[@"Photo 2", @"Photo 1", @"photo 1"] mutableCopy]; NSArray *goal = @[@"Photo 1", @"Photo 2", @"Photo 3"]; BOOL free_ = YES;
    for (NSArray<NSNumber *> *s in two) { NSUInteger i = s[0].unsignedIntegerValue; NSString *to = s[1].intValue == MSBD_STEP_ASIDE ? @"aside" : goal[i]; if ([disk containsObject:to]) free_ = NO; disk[i] = to; }
    Row(@"names: two items whose names differ in case alone, and a third that wants one of them: every name is free when its turn comes", free_ && [disk isEqualToArray:goal]);
    Row(@"names: an accent put together or in two pieces is one name", MSBDRenameProblem(@[@"1", @"2"], @[@"Caf\u00e9", @"Cafe\u0301"], there) != nil && MSBDRenameSteps(@[@"Caf\u00e9", @"b"], @[@"c", @"Cafe\u0301"]).count == 2 && [MSBDRenameSteps(@[@"b", @"Caf\u00e9"], @[@"Cafe\u0301", @"c"])[0][0] intValue] == 1);
    Row(@"names: a name another item has is refused", MSBDRenameProblem(@[@"1"], @[@"other"], there) != nil && MSBDRenameProblem(@[@"1", @"2"], @[@"2", @"3"], there) != nil);
    Row(@"names: two the same, an empty one, a slash, a dot in front, one too long are refused", MSBDRenameProblem(@[@"1", @"2"], @[@"a", @"A"], there) && MSBDRenameProblem(@[@"1"], @[@""], there) && MSBDRenameProblem(@[@"1"], @[@"a/b"], there)
        && MSBDRenameProblem(@[@"1"], @[@".b"], there) && MSBDRenameProblem(@[@"1"], @[[@"" stringByPaddingToLength:256 withString:@"x" startingAtIndex:0]], there));
    NSDate *later = [day dateByAddingTimeInterval:60];
    Row(@"the taken name's question says which one is newer", [MSBDTakenTitle(@"a", later, day, YES, nil) hasPrefix:@"A newer item named “a”"] && [MSBDTakenTitle(@"a", day, later, NO, nil) hasPrefix:@"An older"] && [MSBDTakenTitle(@"a", day, later, NO, nil) hasSuffix:@"moving?"]
        && [MSBDTakenTitle(@"a", day, [day dateByAddingTimeInterval:1], YES, nil) hasPrefix:@"An item"] && [MSBDTakenTitle(@"a", day, later, NO, nil) containsString:@"already exists in this location."] && [MSBDTakenTitle(@"a", day, later, NO, @"Bills") containsString:@"already exists in “Bills”."]);
    printf("%d rows, %d failed\n", gRows, gBad);
    return gBad ? 1 : 0;
} }
