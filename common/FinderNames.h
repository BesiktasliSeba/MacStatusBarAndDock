// FinderNames.h -- the names Finder makes and finds: typing to select, the question about a new extension, Rename N Items (Replace Text, Add Text,
// Format), an alias's name, the title of the "already exists" question. Foundation only, Mac-tested (tools/test-findernames.sh).
#pragma once
#import <Foundation/Foundation.h>

// ---- typing to select ----
// The item typing `typed` goes to: the first name (in name order) that begins with it, whatever its case or accents; none: the next name after it, as
// on a Mac, else the last. -1: nothing to select.
static inline NSComparisonResult MSBDNameOrder(NSString *a, NSString *b) { return [a compare:b options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSNumericSearch | NSWidthInsensitiveSearch range:NSMakeRange(0, a.length) locale:NSLocale.currentLocale]; }
static inline NSInteger MSBDTypeSelect(NSArray<NSString *> *names, NSString *typed) {
    if (!names.count || !typed.length) return -1;
    NSInteger best = -1, next = -1, last = 0; BOOL prefix = NO;
    for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
        NSString *n = names[(NSUInteger)i];
        NSRange r = [n rangeOfString:typed options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch | NSAnchoredSearch range:NSMakeRange(0, n.length) locale:NSLocale.currentLocale];
        if (r.location == 0) { if (!prefix || MSBDNameOrder(n, names[(NSUInteger)best]) == NSOrderedAscending) best = i; prefix = YES; }
        if (MSBDNameOrder(n, typed) != NSOrderedAscending && (next < 0 || MSBDNameOrder(n, names[(NSUInteger)next]) == NSOrderedAscending)) next = i;
        if (MSBDNameOrder(n, names[(NSUInteger)last]) == NSOrderedDescending) last = i;
    }
    return prefix ? best : next >= 0 ? next : last;
}
// Tab and Shift-Tab: the next or the last name in name order, round at the ends.
static inline NSInteger MSBDTabSelect(NSArray<NSString *> *names, NSInteger from, BOOL back) {
    NSUInteger n = names.count;
    if (!n) return -1;
    NSMutableArray<NSNumber *> *order = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) [order addObject:@(i)];
    [order sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return MSBDNameOrder(names[a.unsignedIntegerValue], names[b.unsignedIntegerValue]); }];
    NSUInteger at = from < 0 || from >= (NSInteger)n ? NSNotFound : [order indexOfObject:@(from)];
    if (at == NSNotFound) return order[back ? n - 1 : 0].integerValue;
    return order[(at + (back ? n - 1 : 1)) % n].integerValue;
}

// ---- a name and its extension ----
// "a.tar.gz" is "a" and "tar.gz"; ".hidden" has none; a folder has none.
static inline void MSBDNameSplit(NSString *name, BOOL dir, NSString **base, NSString **ext) {
    *base = name; *ext = @"";
    if (dir || !name.pathExtension.length || !name.stringByDeletingPathExtension.length) return;
    NSString *x = name.pathExtension, *b = name.stringByDeletingPathExtension;
    // (what comes after a dot in "Chapter 1. The Beginning" is no extension: one has no space and is short)
    if (x.length > 16 || [x rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return;
    if ([b.pathExtension.lowercaseString isEqualToString:@"tar"] && b.stringByDeletingPathExtension.length) { x = [b.pathExtension stringByAppendingPathExtension:x]; b = b.stringByDeletingPathExtension; }
    *base = b; *ext = x;
}
enum { MSBD_EXT_SAME = 0, MSBD_EXT_CHANGED, MSBD_EXT_REMOVED, MSBD_EXT_ADDED };
// Does the new name change what kind of file it is? kept: the new name with the old extension (what "Keep" gives).
static inline int MSBDNameExtensionAsk(NSString *was, NSString *now, BOOL dir, NSString **oldExt, NSString **newExt, NSString **kept) {
    NSString *wb, *we, *nb, *ne; MSBDNameSplit(was, dir, &wb, &we); MSBDNameSplit(now, dir, &nb, &ne);
    NSString *whole = we;   // ("tar.gz")
    we = we.pathExtension.length ? we.pathExtension : we; ne = ne.pathExtension.length ? ne.pathExtension : ne;   // (the last part says the kind)
    *oldExt = we; *newExt = ne; *kept = now;
    if ([we.lowercaseString isEqualToString:ne.lowercaseString]) return MSBD_EXT_SAME;
    *kept = whole.length ? [NSString stringWithFormat:@"%@.%@", nb, whole] : nb;
    return !we.length ? MSBD_EXT_ADDED : !ne.length ? MSBD_EXT_REMOVED : MSBD_EXT_CHANGED;
}
// A free name for an alias of `name`: "name alias", "name alias 2".
static inline NSString *MSBDAliasName(NSString *name, BOOL (^taken)(NSString *)) {
    NSString *n = [name stringByAppendingString:@" alias"];
    for (int i = 2; taken(n); i++) n = [NSString stringWithFormat:@"%@ alias %d", name, i];
    return n;
}

// ---- Rename N Items ----
enum { MSBD_REN_REPLACE = 0, MSBD_REN_ADD, MSBD_REN_FORMAT };
enum { MSBD_REN_INDEX = 0, MSBD_REN_COUNTER, MSBD_REN_DATE };
@interface MSBDRenameSpec : NSObject
@property (nonatomic) int mode, format;            // (MSBD_REN_*)
@property (nonatomic, copy) NSString *find, *with; // (Replace Text)
@property (nonatomic, copy) NSString *text;        // (Add Text, and Format's own name)
@property (nonatomic) BOOL before;                 // (the text or the number goes before the name)
@property (nonatomic) long long start;             // (Format's first number)
@end
#ifdef MSBD_FINDER_NAMES_IMPL
@implementation MSBDRenameSpec
@end
#endif
// The new names, in the order given. The extension stays. dates: for "Name and Date" (each item's own).
static inline NSArray<NSString *> *MSBDRenameNames(MSBDRenameSpec *s, NSArray<NSString *> *names, NSArray<NSNumber *> *dirs, NSArray<NSDate *> *dates) {
    NSMutableArray *out = [NSMutableArray array]; NSMutableSet *used = [NSMutableSet set];
    NSDateFormatter *df = nil;
    if (s.mode == MSBD_REN_FORMAT && s.format == MSBD_REN_DATE) { df = [NSDateFormatter new]; df.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; df.dateFormat = @"yyyy-MM-dd 'at' HH.mm.ss"; }
    for (NSUInteger i = 0; i < names.count; i++) {
        NSString *base, *ext; MSBDNameSplit(names[i], dirs[i].boolValue, &base, &ext);
        NSString *b = base;
        if (s.mode == MSBD_REN_REPLACE) { if (s.find.length) b = [base stringByReplacingOccurrencesOfString:s.find withString:s.with ?: @"" options:NSCaseInsensitiveSearch range:NSMakeRange(0, base.length)]; }
        else if (s.mode == MSBD_REN_ADD) b = s.before ? [(s.text ?: @"") stringByAppendingString:base] : [base stringByAppendingString:s.text ?: @""];
        else {
            NSString *n = s.format == MSBD_REN_DATE ? [df stringFromDate:dates[i]] : s.format == MSBD_REN_COUNTER ? [NSString stringWithFormat:@"%05lld", s.start + (long long)i] : [NSString stringWithFormat:@"%lld", s.start + (long long)i];
            NSString *t = s.text ?: @"", *gap = s.format == MSBD_REN_DATE && t.length ? @" " : @"";
            b = s.before ? [NSString stringWithFormat:@"%@%@%@", n, gap, t] : [NSString stringWithFormat:@"%@%@%@", t, gap, n];
            NSString *first = b; for (int k = 2; [used containsObject:[(ext.length ? [b stringByAppendingFormat:@".%@", ext] : b) lowercaseString]]; k++) b = [first stringByAppendingFormat:@" %d", k];   // (two pictures of the same second)
        }
        NSString *to = ext.length ? [b stringByAppendingFormat:@".%@", ext] : b;
        [used addObject:to.lowercaseString]; [out addObject:to];
    }
    return out;
}
// A name as a disk compares it that takes "Note" and "note" for one, and an accent for one however it is put together.
static inline NSString *MSBDNameFold(NSString *n) { return n.precomposedStringWithCanonicalMapping.lowercaseString; }
// Why these names can't be used, in words; nil: they can. there: every name in the folder now.
static inline NSString *MSBDRenameProblem(NSArray<NSString *> *was, NSArray<NSString *> *now, NSSet<NSString *> *there) {
    NSMutableSet *left = [there mutableCopy] ?: [NSMutableSet set]; [left minusSet:[NSSet setWithArray:was]];   // (the items' own old names are free: they all move at once)
    NSMutableSet *leftLow = [NSMutableSet set]; for (NSString *n in left) [leftLow addObject:MSBDNameFold(n)];
    NSMutableSet *made = [NSMutableSet set];
    for (NSUInteger i = 0; i < now.count; i++) {
        NSString *n = now[i];
        BOOL dotted = [n hasPrefix:@"."] && ![was[i] hasPrefix:@"."];
        if (!n.length || [n isEqualToString:@"."] || [n isEqualToString:@".."] || !n.stringByDeletingPathExtension.length) return @"A name can’t be empty.";
        if ([n containsString:@"/"]) return @"A name can’t contain “/”.";
        if (dotted) return @"A name can’t begin with a dot “.”.";
        if (strlen(n.UTF8String ?: "") > 255) return @"A name would be too long.";
        if ([made containsObject:MSBDNameFold(n)]) return [NSString stringWithFormat:@"Two items would be named “%@”.", n];
        if ([leftLow containsObject:MSBDNameFold(n)]) return [NSString stringWithFormat:@"The name “%@” is already taken.", n];
        [made addObject:MSBDNameFold(n)];
    }
    return nil;
}
// In which order the items get their names, one after the other, so that every name is free when its turn comes: 1 to 2, 2 to 3 begins with the last. Only
// where names go round (1 to 2, 2 to 1) one item steps aside first, under a name one can still read: should the drive be pulled out in the middle,
// every item is there and says what it is. Each step: [which item, MSBD_STEP_*]. The iPad's own disk can hold "Photo 1" and "photo 1" side by side: a name
// is free when every item that has it, in whatever case, has gone. (The new names are all different, MSBDRenameProblem: at most one item waits for each.)
enum { MSBD_STEP_NAME = 0 /* its own name to its new one */, MSBD_STEP_ASIDE, MSBD_STEP_BACK /* from beside to its new one */ };
static inline NSArray<NSArray<NSNumber *> *> *MSBDRenameSteps(NSArray<NSString *> *was, NSArray<NSString *> *now) {
    NSUInteger n = was.count; NSMutableArray *steps = [NSMutableArray array]; if (!n) return steps;
    NSMutableDictionary<NSString *, NSNumber *> *wants = [NSMutableDictionary dictionary]; NSMutableData *a = [NSMutableData dataWithLength:n * sizeof(long)], *b = [NSMutableData dataWithLength:n * sizeof(long)];
    long *next = a.mutableBytes, *holds = b.mutableBytes; NSMutableIndexSet *left = [NSMutableIndexSet indexSet];   // (next: who waits for this one's name, holds: how many still have the name this one wants)
    for (NSUInteger i = 0; i < n; i++) if (![now[i] isEqualToString:was[i]]) { [left addIndex:i]; wants[MSBDNameFold(now[i])] = @(i); }
    for (NSUInteger i = 0; i < n; i++) {
        NSNumber *w = [left containsIndex:i] ? wants[MSBDNameFold(was[i])] : nil;
        next[i] = w && w.unsignedIntegerValue != i ? w.longValue : -1; if (next[i] >= 0) holds[next[i]]++;
    }
    __block long aside = -1;
    void (^from)(NSUInteger) = ^(NSUInteger i) {   // (this one goes, then whoever waited for it alone, and so on)
        for (long k = (long)i; k >= 0 && [left containsIndex:(NSUInteger)k] && !holds[k]; k = next[k]) {
            [steps addObject:@[@(k), @(k == aside ? MSBD_STEP_BACK : MSBD_STEP_NAME)]]; [left removeIndex:(NSUInteger)k]; if (next[k] >= 0 && k != aside) holds[next[k]]--;
        }
    };
    for (NSUInteger i = 0; i < n; i++) from(i);
    while (left.count) {   // (only rounds are left)
        aside = (long)left.firstIndex; [steps addObject:@[@(aside), @(MSBD_STEP_ASIDE)]]; holds[next[aside]]--;
        from((NSUInteger)next[aside]);
        aside = -1;
    }
    return steps;
}
// (never longer than a disk takes, 255 bytes, with room for a number behind it)
static inline NSString *MSBDNameAside(NSString *name, BOOL dir) {
    NSString *b, *x; MSBDNameSplit(name, dir, &b, &x); NSString *end = x.length ? [@" (renaming)." stringByAppendingString:x] : @" (renaming)";
    while (b.length > 1 && strlen(b.UTF8String ?: "") + strlen(end.UTF8String ?: "") > 240) b = [b substringToIndex:[b rangeOfComposedCharacterSequenceAtIndex:b.length - 1].location];
    return [b stringByAppendingString:end];
}

// ---- the name is taken ----
// folder: named when it isn't the one the window shows.
static inline NSString *MSBDTakenTitle(NSString *name, NSDate *there, NSDate *coming, BOOL copy, NSString *folder) {
    NSTimeInterval d = there && coming ? [there timeIntervalSinceDate:coming] : 0;
    NSString *age = d > 2 ? @"A newer" : d < -2 ? @"An older" : @"An";   // (a FAT drive keeps times to 2 seconds)
    return [NSString stringWithFormat:@"%@ item named “%@” already exists in %@. Do you want to replace it with the one you’re %@?", age, name, folder.length ? [NSString stringWithFormat:@"“%@”", folder] : @"this location", copy ? @"copying" : @"moving"];
}
