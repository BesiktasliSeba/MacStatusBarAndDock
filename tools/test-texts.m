// test-texts.m -- Mac test of the lookup behind our translated Settings pages (common/Texts.h): run by tools/test-texts.sh, once in English and once in
// Chinese (-AppleLanguages), with a table made by tools/make-texts.py and with damaged ones. A second file (PART2) stands for another part of ours in
// the same process.
#import <Foundation/Foundation.h>
#include "../common/Texts.h"

#ifdef PART2
NSString *Part2(NSString *s) { return TX(s); }
#else
extern NSString *Part2(NSString *s);
static int fails = 0, passes = 0;
static void EXPECT(BOOL c, const char *msg) { if (c) passes++; else { fails++; printf("FAIL  %s\n", msg); } }

// a row as Preferences makes it (its identifier: the "id", else its name as it is now)
@interface Row : NSObject { NSMutableDictionary *_p; }
@property (nonatomic, retain) NSString *name; @property (nonatomic, retain) NSArray *values; @property (nonatomic, readonly) NSDictionary *titleDictionary, *shortTitleDictionary;
@end
@implementation Row
- (instancetype)init { if ((self = [super init])) _p = [NSMutableDictionary dictionary]; return self; }
- (NSString *)identifier { return _p[@"id"] ?: self.name; }
- (void)setIdentifier:(NSString *)i { _p[@"id"] = i; }
- (void)setValues:(NSArray *)v titles:(NSArray *)t shortTitles:(NSArray *)s { self.values = v; _titleDictionary = [NSDictionary dictionaryWithObjects:t forKeys:v]; _shortTitleDictionary = s ? [NSDictionary dictionaryWithObjects:s forKeys:v] : nil; }
- (id)propertyForKey:(NSString *)k { return _p[k]; }
- (void)setProperty:(id)v forKey:(NSString *)k { _p[k] = v; }
@end
@interface Page : NSObject
@property (nonatomic, retain) NSString *title;
@end
@implementation Page
@end

static int gReads = 0;   // (files read by the lookup)
static id (*oRead)(id, SEL, NSString *, NSUInteger, NSError **);
static id nRead(id s, SEL c, NSString *p, NSUInteger o, NSError **e) { if ([p hasPrefix:MSBD_TEXTS_DIR]) gReads++; return oRead(s, c, p, o, e); }

int main(int argc, char **argv) {
    @autoreleasepool {
        [NSUserDefaults standardUserDefaults];   // (reads -AppleLanguages, as an app's start does)
        BOOL zh = argc > 1 && strcmp(argv[1], "zh") == 0, broken = argc > 1 && strcmp(argv[1], "broken") == 0;
        Method m = class_getClassMethod([NSData class], @selector(dataWithContentsOfFile:options:error:));
        oRead = (void *)method_getImplementation(m); method_setImplementation(m, (IMP)nRead);
        // the languages a table can be named for
        NSArray *(^l)(NSString *) = ^(NSString *s) { return MSBDTextLanguages(s); };
        EXPECT(l(@"en").count == 0 && l(@"en-US").count == 0 && l(@"en_GB").count == 0, "English asks for no table");
        EXPECT([l(@"zh-Hans-CN") isEqual:@[@"zh-Hans"]] && [l(@"zh-Hans") isEqual:@[@"zh-Hans"]] && [l(@"zh_CN") isEqual:@[@"zh-Hans"]] && [l(@"zh-SG") isEqual:@[@"zh-Hans"]] && [l(@"zh-Hans-HK") isEqual:@[@"zh-Hans"]], "Simplified Chinese");
        EXPECT([l(@"zh-Hant-TW") isEqual:@[@"zh-Hant"]] && [l(@"zh-HK") isEqual:@[@"zh-Hant"]] && [l(@"zh_TW") isEqual:@[@"zh-Hant"]], "Traditional Chinese never gets the Simplified table");
        EXPECT([l(@"pt-BR") isEqual:(@[@"pt-BR", @"pt"])] && [l(@"ru-ES") isEqual:(@[@"ru-ES", @"ru"])] && [l(@"sr-Latn-RS") isEqual:(@[@"sr-Latn-RS", @"sr-Latn", @"sr"])], "the closest name first");
        EXPECT(l(nil).count == 0 && l(@"").count == 0 && l(@"../../x").count == 0 && l(@"ru-../x").count == 0 && l(@"-").count == 0 && l((id)@5).count == 0, "nothing that is no language becomes a file's name");
        // places
        BOOL (^fits)(NSString *, NSString *) = ^(NSString *a, NSString *b) { return MSBDTextFits(a, b); };
        EXPECT(fits(@"%@ of %@", @"%@ / %@") && fits(@"%lu apps", @"%lu 个") && fits(@"%@ of %@", @"%2$@ 中的 %1$@") && fits(@"%d%%", @"%d%%"), "the same places, or all of them numbered");
        EXPECT(!fits(@"%lu apps", @"%@ 个") && !fits(@"%@", @"%@ %@") && !fits(@"%d", @"%s") && !fits(@"no place", @"%@") && !fits(@"%@ %d", @"%d %@"), "a place of another kind, one too many, another order: refused");
        EXPECT(!fits(@"%@ of %@", @"%2$@") && !fits(@"%@ of %@", @"%1$@ %@") && !fits(@"%@ %@", @"%3$@ %1$@") && !fits(@"%@ %d", @"%2$@ %1$d"), "a gap, half numbered, a number too high, numbers of another kind: refused");
        EXPECT(fits(@"%lu shortcut%@.", @"%lu 个。") && fits(@"%@", @"x"), "the last place may be left out (an English s)");
        EXPECT(fits(@"over 10% a day", @"超过 10%。") && fits(@"10% of it", @"10% 多"), "a percent sign that is no place");
        EXPECT(!fits(@"over 10% a day", @"10%% 多"), "... and is not doubled where nothing is filled in");
        EXPECT(fits(@"%.0f MB, %-5d", @"%.0f MB, %-5d") && !fits(@"%.0f", @"%.1f"), "widths belong to the kind");
        // damaged tables, by file
        NSString *d = MSBD_TEXTS_DIR;
        for (NSString *n in @[@"none", @"empty", @"half", @"text", @"array", @"format2", @"noformat", @"notexts", @"big", @"dir"]) EXPECT(MSBDTextTableAt([d stringByAppendingFormat:@"/bad/%@.plist", n]) == nil, n.UTF8String);
        NSDictionary *odd = MSBDTextTableAt([d stringByAppendingString:@"/bad/odd.plist"]);   // (a table of ours with wrong values in it)
        EXPECT(odd.count > 0, "a table with odd values is read");
        EXPECT([MSBDTextLookUp(odd, @"a number", nil) isEqual:@"a number"] && [MSBDTextLookUp(odd, @"a list", nil) isEqual:@"a list"] && [MSBDTextLookUp(odd, @"too long", nil) isEqual:@"too long"] && [MSBDTextLookUp(odd, @"%d wrong", nil) isEqual:@"%d wrong"] && [MSBDTextLookUp(odd, @"good", nil) isEqual:@"gut"], "... and each odd value shows the English text");
        EXPECT(MSBDTextLookUp(odd, (id)@5, nil) != nil && MSBDTextLookUp(odd, nil, nil) == nil && [MSBDTextLookUp(nil, @"x", nil) isEqual:@"x"], "no text, no table");
        // the program itself
        gReads = 0;
        NSString *dock = @"Dock", *home = @"Home", *never = @"A text nobody has translated";
        Row *r = [Row new]; r.name = @"Dock"; [r setValues:@[ @"mac", @"Bottom" ] titles:@[ @"Mac", @"Automatic" ] shortTitles:@[ @"Mac", @"Automatic" ]];   // (a value that is a word of ours, too)
        [r setProperty:@"Automatically Hide and Show the Dock" forKey:@"footerText"]; [r setProperty:@"Dock" forKey:@"key"];
        Row *u = [Row new]; u.name = @"Bottom"; [u setIdentifier:@"PLACE"];
        Page *p = [Page new]; p.title = @"Status Bar";
        NSArray *rows = @[ r, u ], *out = TXPAGE(p, rows);
        Row *c = [Row new]; c.name = TX(@"Shortcuts"); TXKEEPID(c, @"Shortcuts"); Row *k = [Row new]; k.name = TX(@"Shortcut"); [k setIdentifier:@"K"]; TXKEEPNAME(k, @"Shortcut");
        char buf[200]; snprintf(buf, sizeof buf, TXC8("Charging to %d%%.\n\n"), 80);
        if (zh) {
            EXPECT(MSBDTextsOn() && [TX(dock) isEqual:@"程序坞"] && [Part2(dock) isEqual:@"程序坞"], "Chinese: the translation, in both parts");
            EXPECT(gReads == 1, "one file read for the whole process");
            EXPECT([TX(never) isEqual:never] && TX(never) == never, "a text without a translation: itself");
            EXPECT([TXC(home, @"screen") isEqual:@"主屏幕"] && ![TX(home) isEqual:@"主屏幕"] && [TXC(home, @"nosuch") isEqual:home], "a second meaning goes by its word, else English");
            EXPECT(out == rows && [r.name isEqual:@"程序坞"] && [r.titleDictionary isEqual:(@{ @"mac": @"Mac", @"Bottom": @"自动" })] && [r.shortTitleDictionary[@"Bottom"] isEqual:@"自动"] && [r.values isEqual:(@[ @"mac", @"Bottom" ])] && [[r propertyForKey:@"footerText"] isEqual:@"自动隐藏和显示程序坞"], "a page's rows: names, choices by their values, footers");
            EXPECT([r.identifier isEqual:@"Dock"] && [u.identifier isEqual:@"PLACE"] && [[r propertyForKey:@"key"] isEqual:@"Dock"], "... identifiers and keys stay");
            EXPECT([p.title isEqual:@"状态栏"], "... the page's title");
            EXPECT([TXENGLISH(r, r.name) isEqual:@"Dock"] && [TXENGLISH(u, u.name) isEqual:@"Bottom"] && [TXENGLISH(c, c.name) isEqual:@"Shortcuts"] && [TXENGLISH(k, k.name) isEqual:@"Shortcut"], "the English name of a row, also where two have one translation");
            EXPECT([c.name isEqual:k.name] && [c.identifier isEqual:@"Shortcuts"] && [k.identifier isEqual:@"K"], "... and its identifier");
            EXPECT([TXENGLISH(nil, @"状态栏") isEqual:@"Status Bar"] && [TXENGLISH(nil, @"nothing of ours") isEqual:@"nothing of ours"], "a translation told back");
            EXPECT([@(buf) isEqual:@"正在充电至 80%。\n\n"], "a C text");
            EXPECT([TX(@" ") isEqual:@""] && [TX(@", ") isEqual:@"、"] && MSBDTextS.length == 0, "no space between sentences, the list's own comma, no English s");
            EXPECT([[NSString stringWithFormat:TX(@"The key left of 1 stays itself in your own shortcut%@ %@."), MSBDTextS, @"X"] rangeOfString:@"X"].location != NSNotFound, "a numbered translation takes its words");
            EXPECT([TXFILLED(@"The web engine's download page answered 404. Try again later.") isEqual:@"Web 引擎的下载页面返回了 404。请稍后再试。"], "a helper's sentence with a number in it");
            EXPECT([TXFILLED(@"The list of web apps can't be read (the record is a link).") isEqual:@"无法读取网页应用列表（记录是符号链接）。"], "... with a text of ours in it");
            EXPECT([TXFILLED(@"The list of web apps can't be read (new words).") isEqual:@"无法读取网页应用列表（new words）。"] && [TXFILLED(@"a file can't be written (28)") isEqual:@"无法写入文件（28）"], "... with something else in it");
            NSString *disk = TXFILLED(@"The disk “NO NAME” couldn’t be ejected."), *busy = TXFILLED(@"The disk “%@ 100%” wasn’t ejected because one or more programs may be using it.");   // (DriveEject.h's, said by its own function)
            EXPECT([disk containsString:@"NO NAME"] && ![disk containsString:@"disk"] && [busy containsString:@"%@ 100%"] && ![busy containsString:@"disk"], "a drive that couldn't be ejected: its name stays as it is, also one with signs in it");
            NSString *music = TXFILLED(@"The disk “Music” couldn’t be ejected."), *app = TXFILLED(@"Not every web app could be updated. “Music”: there isn't enough storage left on this iPad. Its sign-ins are kept.");   // (1158: names somebody gave that are words of ours, too)
            EXPECT(![TX(@"Music") isEqual:@"Music"] && [music containsString:@"“Music”"] && ![music containsString:@"disk"] && [app containsString:@"“Music”"] && ![app containsString:@"storage"], "... also a name that is a word of ours (Music)");
            NSString *deep = TXFILLED(@"The web engine can't be set up: a file can't be written (28).");
            EXPECT([deep isEqual:[NSString stringWithFormat:TX(@"The web engine can't be set up: %@."), [NSString stringWithFormat:TX(@"a file can't be written (%d)"), 28]]] && ![deep containsString:@"file"], "... a reason with a number in it is found as well");
            EXPECT([TXFILLED(@"The web engine can't be set up: out of memory.") isEqual:[NSString stringWithFormat:TX(@"The web engine can't be set up: %@."), TX(@"out of memory")]] && [TXFILLED(@"The web engine can't be set up: new words (5).") containsString:@"new words (5)"], "... one without, and one that is nobody's");
            EXPECT([[@"0.15" stringByAppendingString:TX(@" ms late")] isEqual:@"0.15 毫秒延迟"] && [TX(@" to be set up") hasPrefix:@" "], "a space between a number and Chinese (1158)");
            EXPECT(TX(@"Not every web app could be updated").length < 20 && ![TX(@"Not every web app could be updated") hasPrefix:@"Not"], "the start of the note after an update has its line");
            NSUInteger globe = 0; for (NSString *key in MSBDTextTable()) if ([MSBDTextTable()[key] containsString:@"地球键"] || [MSBDTextTable()[key] containsString:@"边框宽度"]) { globe++; printf("      Apple's page says 地球仪键 and 边缘宽度: %s\n", key.UTF8String); }
            EXPECT(!globe, "Apple's rows by the names its own pages have");
            EXPECT([TXFILLED(@"Salt and pepper") isEqual:@"Salt and pepper"] && [TXFILLED(@"The web engine's download page answered") isEqual:@"The web engine's download page answered"] && [TXFILLED(@"") isEqual:@""] && TXFILLED(nil) == nil, "... a sentence of nobody's stays, and few fixed words say nothing");
            NSUInteger odd2 = 0; NSDictionary *all = MSBDTextTable();   // (what the build tool lets through is shown)
            for (NSString *key in all) { NSRange c = [key rangeOfString:@"\x1f"]; NSString *got = c.location == NSNotFound ? TX(key) : TXC([key substringToIndex:c.location], [key substringFromIndex:NSMaxRange(c)]); if (![got isEqual:all[key]]) { odd2++; printf("      not shown: %s\n", key.UTF8String); } }
            EXPECT(all.count > 1000 && !odd2, "every line of the table is shown");
        } else {
            EXPECT(!MSBDTextsOn() && TX(dock) == dock && Part2(dock) == dock && TXC(home, @"screen") == home && TX(never) == never, broken ? "a broken table: every text is the English one" : "English: every text is the very same one");
            if (!broken) EXPECT(gReads == 0, "... and no file is read");
            EXPECT(out == rows && [r.name isEqual:@"Dock"] && [r propertyForKey:kMSBDTextEnglishKey] == nil && [p.title isEqual:@"Status Bar"] && [r.titleDictionary[@"Bottom"] isEqual:@"Automatic"], "... the rows stay as they were, nothing is put on them");
            EXPECT([c propertyForKey:@"id"] == nil && [c.identifier isEqual:@"Shortcuts"] && [k propertyForKey:kMSBDTextEnglishKey] == nil, "... rows made in code too");
            EXPECT([@(buf) isEqual:@"Charging to 80%.\n\n"] && [MSBDTextS isEqual:@"s"] && [TX(@" ") isEqual:@" "] && [TXENGLISH(r, r.name) isEqual:@"Dock"] && [TXFILLED(@"The web engine's download page answered 404. Try again later.") hasPrefix:@"The web"], "... C texts, joins, the s, a helper's sentence");
        }
    }
    printf("%d passed, %d failed\n", passes, fails);
    return fails != 0;
}
#endif
