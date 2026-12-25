// test-applewords.m: iPads that are not in English (556). Apple's own commands, rows and names in Chinese, Turkish, Spanish, German and Arabic
// (applewords-data.h) go where their English ones go, and in English everything is as it was. Built and run by tools/test-applewords.sh.
// -DOLD_RULES: the same rows on the rules as they were before 556 (they must fail).
#import <Foundation/Foundation.h>
#include "AppMenuRules.h"
#include "MacLockScreen.h"
#include "applewords-data.h"
#ifdef OLD_RULES   // (what 1.9.4 did at each of these places)
static NSString *Old_ForIn(id words, NSString *b, NSString *m, NSString *a, NSString *t, NSString *h) { return MSBDAppMenuFor(b, m, a, t); }
static BOOL Old_DestructiveIn(id words, NSString *a, NSString *t) { return MSBDAppMenuDestructive(t); }
static BOOL Old_OursHasIn(id words, NSString *t) { return MSBDAppMenuOursHas(t); }
static NSString *Old_NameIn(NSString *d, NSArray *l) { return MLAutomaticName(d); }
static BOOL Old_ModifierRow(NSString *n, NSString *c) { return [n isEqualToString:@"Modifier Keys"]; }
static NSString *Old_HomeName(NSString *s, NSInteger v, NSString *h) { return [s hasSuffix:@" & Dock"] ? [s substringToIndex:s.length - 7] : nil; }
static BOOL Old_LabelIs(NSString *l, NSString *w) { return NO; }
static BOOL Old_LabelFinds(NSString *l, NSArray *f, NSArray *n) { return NO; }
#define MSBDAppMenuForIn Old_ForIn
#define MSBDAppMenuDestructiveIn Old_DestructiveIn
#define MSBDAppMenuOursHasIn Old_OursHasIn
#define MLAutomaticNameIn Old_NameIn
#define MSBDAWModifierKeysRow Old_ModifierRow
#define MSBDAWHomeScreenName Old_HomeName
#define MSBDAWLabelIs Old_LabelIs
#define MSBDAWLabelFinds Old_LabelFinds
#endif
static int fails = 0, passes = 0;
static void yes(BOOL v, NSString *what) { if (v) { passes++; return; } fails++; printf("FAIL  %s\n", what.UTF8String); }
static void eq(NSString *got, NSString *want, NSString *what) { yes(got == want || [got isEqualToString:want], [NSString stringWithFormat:@"%@: got '%@', want '%@'", what, got, want]); }
static NSString *U(NSString *key, NSUInteger l) { return UIKitRows()[key][l]; }
static NSDictionary *Words(NSUInteger l) {   // as appbridge/AppMenus.h MABMenuAppleWords makes them; English: nil
    if (!l) return nil;
    return @{@"undo": @[U(@"Undo", l)], @"redo": @[U(@"Redo", l)], @"cut": @[U(@"Cut", l)], @"copy": @[U(@"Copy", l)], @"paste": @[U(@"Paste", l)],
             @"select all": @[U(@"Select All", l), U(@"MACMENUITEM_EDIT_SELECT_ALL", l)], @"find": @[U(@"MACMENUITEM_EDIT_FIND", l)], @"delete": @[U(@"Delete", l)], @"clear": @[U(@"Clear", l)]};
}

int main(void) { @autoreleasepool {
    NSArray *L = kLangs; NSString *S = @"com.apple.mobilesafari", *X = @"com.example.app";
    // ---- English: every command of Safari's, and more, exactly where 1.9.4 puts it (with its menu, and by its title alone) ----
    NSArray *was = @[   // (written down from 1.9.4's own rules)
#include "applewords-en194.h"
    ];
    NSUInteger n = 0;
    for (NSArray *r in SafariRows()) for (NSString *menu in @[r[1], @""]) {
        NSString *got = MSBDAppMenuForIn(Words(0), S, menu.length ? menu : nil, r[0], r[3][0], r[2]);
        eq(got, n < was.count ? was[n] : @"(no row)", [NSString stringWithFormat:@"English %@ (%@)", r[3][0], menu]); n++;
    }
    yes(n == was.count, @"English: as many rows as 1.9.4 has");
    // ---- the other languages: the same menu as in English, for each command of Safari's; the shown title decides nothing ----
    for (NSUInteger l = 1; l < L.count; l++) for (NSArray *r in SafariRows()) {
        NSString *en = MSBDAppMenuFor(S, r[1], r[0], r[3][0]);
        if ([r[1] hasSuffix:@"Menu"]) en = [r[1] isEqualToString:@"HistoryMenu"] ? kMSBDAppMenuHistory : kMSBDAppMenuBookmarks;
        eq(MSBDAppMenuForIn(Words(l), S, r[1], r[0], r[3][l], r[2]), en, [NSString stringWithFormat:@"%@ Safari '%@'", L[l], r[3][l]]);
    }
    // ... and the commands an app gives only as key commands, with no menu of its own: by the action's name, then the shortcut
    NSArray *keys = @[@[@"newDocument:", @"", kMSBDAppMenuFile], @[@"openNewTabKeyPressed", @"⌘T", kMSBDAppMenuFile], @[@"handleToggleSidebar:", @"", kMSBDAppMenuView], @[@"zoomIn:", @"", kMSBDAppMenuView],
                      @[@"toggleBoldface:", @"⌘B", kMSBDAppMenuFormat], @[@"goBack:", @"", kMSBDAppMenuHistory], @[@"navigateBackKeyPressed", @"", kMSBDAppMenuHistory], @[@"showNextTab:", @"", kMSBDAppMenuTabs],
                      @[@"printContent:", @"", kMSBDAppMenuFile], @[@"_shareButtonTapped:", @"", kMSBDAppMenuFile], @[@"addBookmark:", @"", kMSBDAppMenuBookmarks], @[@"kbdCmd:", @"⌘S", kMSBDAppMenuFile],
                      @[@"handleKeyCommand:", @"⌘P", kMSBDAppMenuFile], @[@"handleKeyCommand:", @"⌘[", kMSBDAppMenuHistory], @[@"replyToMessage:", @"⌘R", kMSBDAppMenuActions], @[@"x:", @"", kMSBDAppMenuActions]];
    for (NSArray *k in keys) eq(MSBDAppMenuForIn(Words(1), X, nil, k[0], @"某个命令", k[1]), k[2], [NSString stringWithFormat:@"zh, no menu: %@ %@", k[0], k[1]]);
    eq(MSBDAppMenuForIn(Words(4), X, nil, @"kbdCmd:", @"New Window", @""), kMSBDAppMenuFile, @"de: a title the app left in English still counts");
#ifndef OLD_RULES
    eq(MSBDAppMenuActionWords(@"showURLBar:"), @"show url bar", @"an action's words: capitals in a row");
    eq(MSBDAppMenuActionWords(@"handleKeyCommand:"), @"command", @"an action's words: never the last word dropped");
    eq(MSBDAppMenuActionWords(nil), @"", @"an action's words: none");
#endif
#ifndef OLD_RULES
    // ... Safari's own two menus by their id alone (an action and a title that say nothing), and only in Safari
    for (NSUInteger l = 1; l < L.count; l++) {
        eq(MSBDAppMenuForIn(Words(l), S, @"HistoryMenu", @"x:", @"qqq", @""), kMSBDAppMenuHistory, [NSString stringWithFormat:@"%@: Safari's HistoryMenu by its id", L[l]]);
        eq(MSBDAppMenuForIn(Words(l), S, @"BookmarksMenu", @"x:", @"qqq", @""), kMSBDAppMenuBookmarks, [NSString stringWithFormat:@"%@: Safari's BookmarksMenu by its id", L[l]]);
        eq(MSBDAppMenuForIn(Words(l), X, @"HistoryMenu", @"x:", @"qqq", @""), kMSBDAppMenuActions, [NSString stringWithFormat:@"%@: another app's HistoryMenu is not Safari's", L[l]]);
    }
    // ... a word counts whole only: not the front or the end of a longer one
    yes(!MSBDAWStartsOrEnds(@"Löschende Geräte", @"Löschen"), @"de: the front of a longer word is not the word");
    yes(!MSBDAWStartsOrEnds(@"AutoLöschen", @"Löschen"), @"de: the end of a longer word is not the word");
    yes(MSBDAWStartsOrEnds(@"Tabgruppe Löschen", @"Löschen") && MSBDAWStartsOrEnds(@"Löschen", @"Löschen"), @"de: the word itself, alone and last");
#endif
    // ---- the deleting commands (review 1.8.5 M4: one with no shortcut is left out of the bar) ----
    for (NSUInteger l = 0; l < L.count; l++) {
        NSString *del = nil; for (NSArray *r in SafariRows()) if ([r[0] isEqualToString:@"closeTabGroupKeyPressed"]) del = r[3][l];
        yes(MSBDAppMenuDestructiveIn(Words(l), @"closeTabGroupKeyPressed", del), [NSString stringWithFormat:@"%@: '%@' deletes", L[l], del]);
        yes(MSBDAppMenuDestructiveIn(Words(l), @"x:", U(@"Clear", l)), [NSString stringWithFormat:@"%@: '%@' deletes", L[l], U(@"Clear", l)]);
        eq(MSBDAppMenuForIn(Words(l), X, @"com.apple.menu.edit", @"delete:", U(@"Delete", l), @""), kMSBDAppMenuActions, [NSString stringWithFormat:@"%@: Delete is not under our Find", L[l]]);
        for (NSArray *r in SafariRows()) if (![r[0] isEqualToString:@"closeTabGroupKeyPressed"])
            yes(!MSBDAppMenuDestructiveIn(Words(l), r[0], r[3][l]), [NSString stringWithFormat:@"%@: '%@' deletes nothing", L[l], r[3][l]]);
    }
    yes(MSBDAppMenuDestructiveIn(Words(1), @"deleteMessage:", @"移走"), @"zh: by its action's name, whatever its title");
    yes(!MSBDAppMenuDestructiveIn(Words(1), @"showDeletedItems:", @"显示"), @"zh: Deleted is not Delete");
    // ---- what our Edit menu has already is not there twice ----
    for (NSUInteger l = 0; l < L.count; l++) {
        for (NSString *k in @[@"Undo", @"Redo", @"Cut", @"Copy", @"Paste", @"Select All", @"MACMENUITEM_EDIT_FIND", @"MACMENUITEM_EDIT_SELECT_ALL"])
            yes(MSBDAppMenuOursHasIn(Words(l), U(k, l)), [NSString stringWithFormat:@"%@: ours has '%@'", L[l], U(k, l)]);
        for (NSArray *r in SafariRows()) if ([r[1] isEqualToString:@"com.apple.menu.edit"])
            yes(!MSBDAppMenuOursHasIn(Words(l), r[3][l]), [NSString stringWithFormat:@"%@: ours lacks '%@'", L[l], r[3][l]]);
    }
    yes(MSBDAppMenuOursHasIn(Words(2), @"Yazmayı Geri Al") && MSBDAppMenuOursHasIn(Words(3), @"Deshacer escritura"), @"tr, es: Undo with what it undoes");
    // ---- a Share, Print or Search button by its VoiceOver name ----
    for (NSUInteger l = 1; l < L.count; l++) {
        yes(MSBDAWLabelIs([U(@"Share…", l) stringByReplacingOccurrencesOfString:@"…" withString:@""], U(@"Share…", l)) && MSBDAWLabelIs(U(@"Print", l), U(@"Print", l)), [NSString stringWithFormat:@"%@: Share and Print by name", L[l]]);
        NSArray *f = @[U(@"Search", l), U(@"MACMENUITEM_EDIT_FIND", l)], *no = @[U(@"Clear", l), U(@"Cancel", l), U(@"Close", l), U(@"Delete", l)];
        yes(MSBDAWLabelFinds(U(@"Search", l), f, no), [NSString stringWithFormat:@"%@: the Search button", L[l]]);
        yes(!MSBDAWLabelFinds([NSString stringWithFormat:@"%@ %@", U(@"Search", l), U(@"Clear", l)], f, no) && !MSBDAWLabelFinds(U(@"Close", l), f, no), [NSString stringWithFormat:@"%@: Clear Search is not it", L[l]]);
    }
    yes(MSBDAWLabelIs(@"Notiz teilen", @"Teilen …") && MSBDAWLabelIs(@"Compartir nota", @"Compartir…"), @"Share Note in German and Spanish");
    yes(!MSBDAWLabelIs(@"与你共享", @"共享…") && !MSBDAWLabelIs(@"Mit dir geteilt", @"Teilen …") && !MSBDAWLabelIs(@"Compartido contigo", @"Compartir…"), @"Shared with You is not Share");
    // ---- Apple's Modifier Keys row, by its page ----
    for (NSString *nm in @[@"Modifier Keys", @"修饰键", @"Niteleme Tuşları", @"Teclas de modificación", @"Sondertasten", @"مفاتيح التعديل"])
        yes(MSBDAWModifierKeysRow(nm, @"TIHardwareKeyboardModifierRemapController"), [NSString stringWithFormat:@"the Modifier Keys row '%@'", nm]);
    yes(MSBDAWModifierKeysRow(@"Modifier Keys", nil) && !MSBDAWModifierKeysRow(@"English (US)", @"TIHardwareKeyboardDetailController") && !MSBDAWModifierKeysRow(@"修饰键", nil), @"Modifier Keys: by its English name as before; no other row");
    // ---- "Home Screen & Dock" (iPadOS 15) and "Home Screen & Multitasking" (16) ----
    NSArray *home = @[@"Home Screen", @"主屏幕", @"Ana Ekran", @"Pantalla de inicio", @"Home-Bildschirm", @"الشاشة الرئيسية"];
    NSArray *dock = @[@"Home Screen & Dock", @"主屏幕与程序坞", @"Ana Ekran ve Dock", @"Pantalla de inicio y el Dock", @"Home-Bildschirm & Dock", @"الشاشة الرئيسية و Dock"];
    NSArray *multi = @[@"Home Screen & Multitasking", @"主屏幕与多任务", @"Ana Ekran ve Çoklu Görev", @"Pantalla de inicio y multitarea", @"Home-Bildschirm & Multitasking", @"الشاشة الرئيسية وتعدد المهام"];
    for (NSUInteger l = 0; l < L.count; l++) {
        eq(MSBDAWHomeScreenName(dock[l], 15, home[l]), home[l], [NSString stringWithFormat:@"%@: 15, the row without the Dock", L[l]]);
        eq(MSBDAWHomeScreenName(home[l], 15, home[l]), nil, [NSString stringWithFormat:@"%@: 15, done once", L[l]]);
        eq(MSBDAWHomeScreenName(multi[l], 16, nil), nil, [NSString stringWithFormat:@"%@: 16 keeps its name", L[l]]);
    }
    eq(MSBDAWHomeScreenName(@"Home Screen & Dock", 15, nil), @"Home Screen", @"English needs no table");
    eq(MSBDAWHomeScreenName(dock[1], 15, nil), nil, @"zh, no word in the table: as it is");
    // ---- the name on the Lock Screen: Setup's own patterns ----
    NSArray *made = @[@[@"zh-Hans-CN", @"%@的iPad"], @[@"zh-Hant-TW", @"%@的iPad"], @[@"tr-TR", @"%@ iPad\u2019i"], @[@"es-ES", @"iPad de %@"], @[@"de-DE", @"iPad von %@"], @[@"ar", @"\u200fiPad \u200f%@"],
                      @[@"fr-FR", @"iPad de %@"], @[@"ja-JP", @"%@のiPad"], @[@"ko-KR", @"%@의 iPad"], @[@"ru-RU", @"iPad (%@)"], @[@"it", @"iPad di %@"], @[@"nl-NL", @"iPad van %@"], @[@"nb-NO", @"%@ sin iPad"],
                      @[@"pt_PT", @"iPad de %@"], @[@"sv-SE", @"%@s iPad"], @[@"cs", @"%@ - iPad"], @[@"th-TH", @"iPad ของ %@"], @[@"vi", @"iPad của %@"], @[@"hu", @"%@ iPadje"], @[@"uk", @"iPad %@"]];
    for (NSArray *m in made) for (NSString *who in @[@"Alex", @"Ana María"])
        eq(MLAutomaticNameIn([m[1] stringByReplacingOccurrencesOfString:@"%@" withString:who], @[m[0]]), who, [NSString stringWithFormat:@"%@ device name", m[0]]);
    eq(MLAutomaticNameIn(@"iPad de Alex", @[@"zh-Hans", @"es"]), @"Alex", @"a second language of the user's");
    for (NSString *d in @[[@"iPad " stringByAppendingString:@"2"], [@"iPad " stringByAppendingString:@"Pro"], @"iPad (3)", @"iPad"]) for (NSString *l in @[@"uk", @"ar", @"ru", @"id"]) eq(MLAutomaticNameIn(d, @[l]), d, @"no name in it: the whole");
    eq(MLAutomaticNameIn(@"Alex's iPad", @[@"tr"]), @"Alex", @"an English device name on an iPad in Turkish, as before");
    for (NSArray *e in @[@[@"Alex's iPad", @"Alex"], @[@"Alex\u2019s iPad", @"Alex"], @[@"iPad de Alex", @"iPad de Alex"], @[@"Alex的iPad", @"Alex的iPad"], @[@"iPad von Alex", @"iPad von Alex"], @[@"", @"iPad"], @[@"iPad", @"iPad"]])
        for (NSArray *l in @[@[], @[@"en-US", @"es"], @[@"en"]]) eq(MLAutomaticNameIn(e[0], l), e[1], @"English: as 1.9.4");
    }
    printf("test-applewords rules: %d pass, %d fail\n", passes, fails);
    return fails ? 1 : 0;
}
