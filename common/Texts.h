// Texts.h -- our own texts in the language the running program speaks (1136, first part: our pages inside Settings). Mac-tested:
// tools/test-texts.sh. Foundation only.
//
// How it is used: a text that a user sees is written TX(@"...") at the place that makes it. The English text is the key. A text without a
// translation, a translation whose places (%@, %lu ...) do not fit the English ones, a missing, broken or overlong table: the English text.
//  - What is compared, stored, sent to another process or written to a file is never TX (common/ShownWords.h has that rule).
//  - Two meanings of one English word: TXC(@"Home", @"screen") asks for the line whose id ends in "-screen", and shows English when there is none.
//  - Pages made from a plist: MSBDTextPage() goes over the rows once, right after Settings made them; the plist and the rows' identifiers stay English.
//
// On only in the parts that Settings alone loads (common/texts.mk sets MSBD_TEXTS there). Everywhere else TX(x) is x itself, so the Home Screen, the
// apps, the helpers of root and the crash guard are built as before, also where they share a header with Settings.
//
// What it costs: in English one comparison and no file. In another language one file (tools/make-texts.py makes it from texts/<language>.tsv), read
// once per process at the first text shown; every part in the process uses the same table.
#pragma once
#import <Foundation/Foundation.h>

#ifndef MSBD_TEXTS
#define MSBD_TEXTS 0
#endif

#if !MSBD_TEXTS
#define TX(english) (english)
#define TXC(english, context) (english)
#define TXC8(english) (english)
#define TXFILLED(said) (said)
#define TXENGLISH(row, name) (name)
#define TXPAGE(page, rows) (rows)
#define TXN(english) (english)
#define TXKEEPNAME(row, english) ((void)0)
#define TXKEEPID(row, english) ((void)0)
#define MSBDTextS @"s"
#define MSBDTextsOn() NO
#else
#import <objc/message.h>
#import <objc/runtime.h>
#include <sys/stat.h>
#include <unistd.h>

#ifndef MSBD_TEXTS_DIR   // (tools/test-texts.m has a folder of its own)
#define MSBD_TEXTS_DIR @"/var/jb/usr/lib/MacStatusBarAndDock/Texts"
#endif
#define MSBD_TEXTS_FORMAT 1             // (what tools/make-texts.py writes: a table of another format is not read)
#define MSBD_TEXTS_MAX_BYTES (4 << 20)  // (a table is about 0.25 MB; anything far larger is no table of ours)
#define MSBD_TEXTS_MAX_LENGTH 4000      // (letters in one text)

// The names a table for this language can have, the closest first; none for English. first: the program's first language ("zh-Hans-ES", "pt-BR").
// Chinese goes by its script: Traditional Chinese never gets the Simplified table.
static inline NSArray<NSString *> *MSBDTextLanguages(NSString *first) {
    if (![first isKindOfClass:[NSString class]] || !first.length || first.length > 40) return @[];
    NSArray<NSString *> *p = [[first stringByReplacingOccurrencesOfString:@"_" withString:@"-"] componentsSeparatedByString:@"-"];
    NSCharacterSet *other = [[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"] invertedSet];
    for (NSString *s in p) if (!s.length || [s rangeOfCharacterFromSet:other].location != NSNotFound) return @[];   // (it becomes the name of a file)
    NSString *lang = p[0].lowercaseString;
    if ([lang isEqualToString:@"en"]) return @[];
    if ([lang isEqualToString:@"zh"]) {
        for (NSString *s in p) if ([@[@"hant", @"tw", @"hk", @"mo"] containsObject:s.lowercaseString] && ![[p valueForKey:@"lowercaseString"] containsObject:@"hans"]) return @[@"zh-Hant"];
        return @[@"zh-Hans"];
    }
    NSMutableArray *names = [NSMutableArray array];
    for (NSUInteger n = p.count; n > 1; n--) [names addObject:[[@[lang] arrayByAddingObjectsFromArray:[p subarrayWithRange:NSMakeRange(1, n - 1)]] componentsJoinedByString:@"-"]];
    [names addObject:lang];
    return names;
}
// A table file read and looked over; nil for one that is not there, not ours, too large or damaged. Never throws.
static inline NSDictionary<NSString *, NSString *> *MSBDTextTableAt(NSString *path) {
    struct stat st;
    const char *p = path.fileSystemRepresentation;
    if (!p || stat(p, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > MSBD_TEXTS_MAX_BYTES) return nil;
    @try {
        NSData *d = [NSData dataWithContentsOfFile:path options:0 error:nil];
        id all = d.length ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil] : nil;
        if (![all isKindOfClass:[NSDictionary class]]) return nil;
        id format = all[@"format"], texts = all[@"texts"];
        if (![format isKindOfClass:[NSNumber class]] || [format intValue] != MSBD_TEXTS_FORMAT || ![texts isKindOfClass:[NSDictionary class]] || ![(NSDictionary *)texts count]) return nil;
        return texts;
    } @catch (NSException *e) { return nil; }
}
#if DEBUG
#define kMSBDTextsDebugFile @"/tmp/msb-texts"   // (debug builds: the language in this file -- "zh-Hans", "en" -- instead of the program's own; read at its start)
#endif
// This program's table, or nil: English, or no table for its language. Read once per process: each of our parts in it asks for the same one.
static inline NSDictionary<NSString *, NSString *> *MSBDTextTable(void) {
    static NSDictionary *table;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class owner = objc_getClass("NSProcessInfo");
        const void *key = (const void *)sel_registerName("msbdTextTable1");   // (one name, one address in the whole process)
        @synchronized (owner) {
            id had = objc_getAssociatedObject(owner, key);
            if (!had) {
                NSString *first = [NSLocale preferredLanguages].firstObject;   // (the program's own list: Settings alone can be asked in another language)
                // (a language Settings does not have, "yue-Hans-CN" or Uighur before Chinese: then the one it speaks, "zh_CN", counts too)
                NSString *own = [NSBundle mainBundle].preferredLocalizations.firstObject;
#ifdef kMSBDTextsDebugFile
                NSString *said = access([kMSBDTextsDebugFile fileSystemRepresentation], F_OK) == 0 ? [NSString stringWithContentsOfFile:kMSBDTextsDebugFile encoding:NSUTF8StringEncoding error:nil] : nil;
                said = [said stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (said.length) first = own = said;
#endif
                for (NSString *name in [MSBDTextLanguages(first) arrayByAddingObjectsFromArray:MSBDTextLanguages(own)]) if ((had = MSBDTextTableAt([MSBD_TEXTS_DIR stringByAppendingFormat:@"/%@.plist", name]))) break;
                if (!had) had = [NSNull null];
                objc_setAssociatedObject(owner, key, had, OBJC_ASSOCIATION_RETAIN);
            }
            table = had == [NSNull null] ? nil : had;
        }
    });
    return table;
}
static inline BOOL MSBDTextsOn(void) { return MSBDTextTable() != nil; }   // (this program shows a translation)

// The next place of a format ("%@", "%1$@", "%.1f", "%lu") from *at on: its number (0: none given) and its kind ("@", "lu"); NO at the end. "%%" is none.
// *at: behind it then; *start (may be NULL): where it begins.
static inline BOOL MSBDTextPlace(NSString *s, NSUInteger *at, int *number, NSString **kind, NSUInteger *start) {
    NSUInteger n = s.length;
    for (NSUInteger i = *at; i < n; i++) {
        if ([s characterAtIndex:i] != '%') continue;
        if (i + 1 < n && [s characterAtIndex:i + 1] == '%') { i++; continue; }
        NSUInteger j = i + 1, from = j;
        int num = 0;
        while (j < n && [s characterAtIndex:j] >= '0' && [s characterAtIndex:j] <= '9' && j - from < 3) { num = num * 10 + ([s characterAtIndex:j] - '0'); j++; }
        if (j < n && j > from && [s characterAtIndex:j] == '$') from = ++j; else { num = 0; j = from; }
        while (j < n && [@"-+#0'123456789.*hlqLzjt" rangeOfString:[s substringWithRange:NSMakeRange(j, 1)]].location != NSNotFound) j++;
        if (j >= n || [@"@dDiuUxXoOfFeEgGcCsSpaA" rangeOfString:[s substringWithRange:NSMakeRange(j, 1)]].location == NSNotFound) continue;   // (a sign: "over 10% a day")
        *at = j + 1;
        if (start) *start = i;
        *number = num;
        *kind = [s substringWithRange:NSMakeRange(from, *at - from)];
        return YES;
    }
    *at = n;
    return NO;
}
// What a text without places has of percent signs: a doubled one ("100%%": it is a format all the same), a single one ("over 10% a day": a sign).
static inline int MSBDTextSigns(NSString *s) {
    int has = 0;
    for (NSUInteger i = 0; i < s.length; i++) {
        if ([s characterAtIndex:i] != '%') continue;
        if (i + 1 < s.length && [s characterAtIndex:i + 1] == '%') { has |= 2; i++; } else has |= 1;
    }
    return has;
}
// Whether a translation can stand where the English text is a format: the same places in the same order (the last ones may be left out: an English
// "s"), or all of them with numbers, 1 to n without a gap, each of the kind the English has there. Anything else could read a wrong argument.
static inline BOOL MSBDTextFits(NSString *english, NSString *shown) {
    NSMutableArray<NSString *> *want = [NSMutableArray array];
    NSUInteger at = 0; int number = 0; NSString *kind = nil;
    while (MSBDTextPlace(english, &at, &number, &kind, NULL)) {
        if (!number) { [want addObject:kind]; continue; }
        while (want.count < (NSUInteger)number) [want addObject:@""];
        want[(NSUInteger)number - 1] = kind;
    }
    if (!want.count) {   // (nothing is filled in: no place then, and the same kind of sign)
        at = 0;
        return !MSBDTextPlace(shown, &at, &number, &kind, NULL) && (MSBDTextSigns(shown) & ~MSBDTextSigns(english)) == 0;
    }
    NSUInteger seen = 0; NSMutableIndexSet *used = [NSMutableIndexSet indexSet];
    BOOL plain = NO, numbered = NO;
    at = 0;
    while (MSBDTextPlace(shown, &at, &number, &kind, NULL)) {
        NSUInteger i = number ? (NSUInteger)number - 1 : seen++;
        if (number) numbered = YES; else plain = YES;
        if (i >= want.count || ![want[i] isEqualToString:kind]) return NO;
        [used addIndex:i];
    }
    return !(plain && numbered) && (!used.count || (used.firstIndex == 0 && used.lastIndex == used.count - 1));
}
static inline NSString *MSBDTextLookUp(NSDictionary *table, NSString *english, NSString *context) {
    if (!table || ![english isKindOfClass:[NSString class]]) return english;
    id shown = table[context.length ? [NSString stringWithFormat:@"%@\x1f%@", english, context] : english];
    if (![shown isKindOfClass:[NSString class]] || [(NSString *)shown length] > MSBD_TEXTS_MAX_LENGTH) return english;
    return MSBDTextFits(english, shown) ? shown : english;
}
static inline NSString *MSBDText(NSString *english) NS_FORMAT_ARGUMENT(1);
static inline NSString *MSBDTextIn(NSString *english, NSString *context) NS_FORMAT_ARGUMENT(1);
static inline NSString *MSBDText(NSString *english) { return MSBDTextLookUp(MSBDTextTable(), english, nil); }
static inline NSString *MSBDTextIn(NSString *english, NSString *context) { return MSBDTextLookUp(MSBDTextTable(), english, context); }
// A sentence that a helper of root has put together already ("The web engine's download page answered 404. Try again later."): the line of the table it was
// made from, found by its fixed words, with the same values; a value that is a text of ours itself is looked up too, never one
// between “ and ”: that is a name somebody gave (a drive called Music, a web app called Drive). Only for such sentences
// (common/ShownWords.h MSBDShownHelperText), and only when the sentence has no line of its own; no such line: the sentence as it came.
static inline NSString *MSBDTextFilled(NSString *said) {
    NSDictionary *table = MSBDTextTable();
    if (!table || ![said isKindOfClass:[NSString class]] || !said.length || said.length > MSBD_TEXTS_MAX_LENGTH || table[said]) return MSBDText(said);
    NSString *best = nil; NSArray<NSString *> *values = nil; NSIndexSet *names = nil; NSUInteger most = 11;   // (fewer fixed letters say nothing: "%@ and %@")
    for (NSString *english in table) {
        if ([english rangeOfString:@"%"].location == NSNotFound || [english rangeOfString:@"\x1f"].location != NSNotFound) continue;
        NSMutableArray<NSString *> *fixed = [NSMutableArray array], *got = [NSMutableArray array];
        NSMutableIndexSet *quoted = [NSMutableIndexSet indexSet];
        NSUInteger at = 0, from = 0, start = 0, letters = 0; int number = 0; NSString *kind = nil;
        while (MSBDTextPlace(english, &at, &number, &kind, &start)) { [fixed addObject:[english substringWithRange:NSMakeRange(from, start - from)]]; from = at; }
        [fixed addObject:[english substringFromIndex:from]];
        for (NSUInteger i = 0; i < fixed.count; i++) { fixed[i] = [fixed[i] stringByReplacingOccurrencesOfString:@"%%" withString:@"%"]; letters += fixed[i].length; }
        if (fixed.count < 2 || letters < most || (letters == most && best && [english compare:best] != NSOrderedAscending)) continue;
        if ((fixed[0].length && ![said hasPrefix:fixed[0]]) || (fixed.lastObject.length && ![said hasSuffix:fixed.lastObject]) || said.length < fixed[0].length + fixed.lastObject.length) continue;
        NSUInteger pos = fixed[0].length, end = said.length - fixed.lastObject.length; BOOL ok = YES;
        for (NSUInteger i = 1; ok && i < fixed.count; i++) {
            NSRange next = i == fixed.count - 1 ? NSMakeRange(end, 0) : fixed[i].length && pos <= end ? [said rangeOfString:fixed[i] options:0 range:NSMakeRange(pos, end - pos)] : NSMakeRange(NSNotFound, 0);
            if (next.location == NSNotFound || next.location < pos) { ok = NO; break; }
            if ([fixed[i - 1] hasSuffix:@"“"] && [fixed[i] hasPrefix:@"”"]) [quoted addIndex:got.count];
            [got addObject:[said substringWithRange:NSMakeRange(pos, next.location - pos)]];
            pos = NSMaxRange(next);
        }
        if (ok) { best = english; values = got; names = quoted; most = letters; }
    }
    NSString *shown = best ? MSBDText(best) : nil;
    if (!shown || shown == best) return said;
    NSMutableString *out = [NSMutableString string];
    NSUInteger at = 0, from = 0, start = 0, seen = 0; int number = 0; NSString *kind = nil;
    while (MSBDTextPlace(shown, &at, &number, &kind, &start)) {
        NSUInteger i = number ? (NSUInteger)number - 1 : seen++;
        [out appendString:[[shown substringWithRange:NSMakeRange(from, start - from)] stringByReplacingOccurrencesOfString:@"%%" withString:@"%"]];
        [out appendString:i >= values.count ? @"" : [names containsIndex:i] ? values[i] : MSBDTextFilled(values[i])];   // (a reason with a number in it has a line with a place of its own; each value is shorter than its sentence, so this ends)
        from = at;
    }
    [out appendString:[[shown substringFromIndex:from] stringByReplacingOccurrencesOfString:@"%%" withString:@"%"]];
    return out;
}
#define TXFILLED(said) MSBDTextFilled(said)
// (the English literal stays in the binary as the key; the compiler goes on checking a format's arguments against it)
#define TX(english) MSBDText(english)
#define TXC(english, context) MSBDTextIn((english), (context))
// For a C text put into a buffer: UTF-8, up to 3 bytes a letter -- the buffer has to have the room.
static inline const char *MSBDTextC(const char *english) __attribute__((format_arg(1)));
static inline const char *MSBDTextC(const char *english) {
    if (!MSBDTextTable()) return english;
    NSString *key = @(english), *shown = MSBDText(key);
    return shown == key ? english : shown.UTF8String ?: english;
}
#define TXC8(english) MSBDTextC(english)
// The English plural's "s" ("shortcut%@"): no other language wants it.
#define MSBDTextS (MSBDTextsOn() ? @"" : @"s")

// ---- the English name of a row that shows a translation ----
// The crash guard's record and the notes to SpringBoard keep the English words (common/CrashExplain.h; Report a Problem is read by us).
#define kMSBDTextEnglishKey @"msbdEnglishName"   // (put on a row by MSBDTextPage)
static inline NSString *MSBDTextEnglish(id row, NSString *name) {
    NSDictionary *table = MSBDTextTable();
    if (!table || !name.length) return name;
    id kept = [row respondsToSelector:@selector(propertyForKey:)] ? ((id (*)(id, SEL, id))objc_msgSend)(row, @selector(propertyForKey:), kMSBDTextEnglishKey) : nil;
    if ([kept isKindOfClass:[NSString class]]) return kept;
    NSString *found = nil;   // (a row made in code: the English text of this translation; of several, the first in the alphabet)
    for (NSString *english in [table allKeysForObject:name])
        if ([english rangeOfString:@"\x1f"].location == NSNotFound && (!found || [english compare:found] == NSOrderedAscending)) found = english;
    return found ?: name;
}
#define TXENGLISH(row, name) MSBDTextEnglish((row), (name))
// Said on a row made in code, with its English name: TXKEEPNAME for the crash guard's record (two English texts can have one translation, so the name
// is kept and not looked for); TXKEEPID also for a row without an identifier -- Preferences then takes its name for one (read on 15.6.1), and links,
// the search and our own code go on finding it by the English name. In English nothing is set.
static inline void MSBDTextKeep(id row, NSString *english, BOOL asIdentifier) {
    if (!MSBDTextTable() || ![row respondsToSelector:@selector(setProperty:forKey:)]) return;
    ((void (*)(id, SEL, id, id))objc_msgSend)(row, @selector(setProperty:forKey:), english, kMSBDTextEnglishKey);
    SEL set = NSSelectorFromString(@"setIdentifier:");
    if (asIdentifier && [row respondsToSelector:set]) ((void (*)(id, SEL, id))objc_msgSend)(row, set, english);
}
#define TXKEEPNAME(row, english) MSBDTextKeep((row), (english), NO)
#define TXKEEPID(row, english) MSBDTextKeep((row), (english), YES)
// A text that is written here and looked up where it is shown (tools/test-texts.sh counts it as one that is asked for).
#define TXN(english) (english)

// ---- a page made from one of our plists ----
static inline id MSBDTextValue(id v) { return [v isKindOfClass:[NSString class]] ? MSBDText(v) : v; }
static inline id MSBDTextGet(id row, NSString *name) { SEL s = NSSelectorFromString(name); return [row respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(row, s) : nil; }
static inline void MSBDTextSet(id row, NSString *name, id value) { SEL s = NSSelectorFromString(name); if ([row respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(row, s, value); }
// A choice's words, put back the way Settings' own -setValues:titles:shortTitles: takes them (as MSBRootListController.m does), in the order of its values.
static inline void MSBDTextChoices(id row, NSDictionary *full, NSDictionary *brief) {
    NSArray *values = MSBDTextGet(row, @"values"); SEL set = @selector(setValues:titles:shortTitles:);
    if (![values isKindOfClass:[NSArray class]] || !values.count || ![full isKindOfClass:[NSDictionary class]] || ![row respondsToSelector:set]) return;
    BOOL two = [brief isKindOfClass:[NSDictionary class]] && brief.count > 0;
    NSMutableArray *a = [NSMutableArray array], *b = [NSMutableArray array];
    for (id v in values) {
        id t = MSBDTextValue(full[v]);
        if (!t) return;   // (not as we know it: left as it is)
        [a addObject:t]; [b addObject:(two ? MSBDTextValue(brief[v]) : nil) ?: t];
    }
    ((void (*)(id, SEL, id, id, id))objc_msgSend)(row, set, values, a, two ? b : nil);
}
// The rows as Settings made them from our plist: their names, the texts below their groups and their choices as shown. Only straight after
// -loadSpecifiersFromPlistName:target: -- everything in them is the plist's then, nothing a user typed. A row's identifier stays what it was: links,
// the search and our own code find rows by it, and a row without an "id" has its English label for one.
static inline id MSBDTextPage(NSArray *rows) {
    if (!MSBDTextTable() || ![rows isKindOfClass:[NSArray class]]) return rows;
    SEL get = @selector(propertyForKey:), set = @selector(setProperty:forKey:);
    for (id row in rows) {
        NSString *ident = MSBDTextGet(row, @"identifier"), *name = MSBDTextGet(row, @"name"), *shown = MSBDTextValue(name);
        if (shown != name) {
            MSBDTextSet(row, @"setName:", shown);
            if ([row respondsToSelector:set]) ((void (*)(id, SEL, id, id))objc_msgSend)(row, set, name, kMSBDTextEnglishKey);
        }
        NSDictionary *full = MSBDTextGet(row, @"titleDictionary"), *brief = MSBDTextGet(row, @"shortTitleDictionary");
        if (full) MSBDTextChoices(row, full, brief);
        if ([row respondsToSelector:get] && [row respondsToSelector:set])
            for (NSString *what in @[@"footerText", @"footerTextNoGroups", @"installAnywayText", @"staticTextMessage"]) {   // (the plist keys that hold a shown text)
                id had = ((id (*)(id, SEL, id))objc_msgSend)(row, get, what), now = MSBDTextValue(had);
                if (now != had) ((void (*)(id, SEL, id, id))objc_msgSend)(row, set, now, what);
            }
        if (ident && ![MSBDTextGet(row, @"identifier") isEqual:ident]) MSBDTextSet(row, @"setIdentifier:", ident);
    }
    return rows;
}
// ... and the page's own title, which Settings took from the plist as well (page: the list controller).
static inline id MSBDTextPageOf(id page, NSArray *rows) {
    if (!MSBDTextTable()) return rows;
    NSString *title = MSBDTextGet(page, @"title"), *shown = MSBDTextValue(title);
    if (shown != title) MSBDTextSet(page, @"setTitle:", shown);
    return MSBDTextPage(rows);
}
#define TXPAGE(page, rows) MSBDTextPageOf((page), (rows))
#endif
