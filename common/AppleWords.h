// common/AppleWords.h -- Apple's own words on an iPad that is not in English (556, for 1.9.5). Mac-tested: tools/test-applewords.m, with Apple's
// real words in Chinese, Turkish, Spanish, German and Arabic read from iPadOS's own string tables. Foundation only.
//
// Places that knew a row, a button or a command of Apple's by its English word found nothing on an iPad in another language. Where Apple has an
// identifier (a selector, a menu's identifier, a page's class), that is asked instead; where only the shown word is there (a button's VoiceOver
// name), the word is taken from iPadOS's own table in the language of that process, and compared by the rules below. In English none of this
// runs: every caller asks MSBDAWEnglish first and keeps the way it had.
#pragma once
#import <Foundation/Foundation.h>

// The language a process shows (its bundle's first preferred localization, or the iPad's first language): English, or not known, is the old way.
static inline BOOL MSBDAWEnglish(NSString *lang) {
    NSString *l = [lang lowercaseString];
    return !l.length || [l isEqualToString:@"en"] || [l hasPrefix:@"en-"] || [l hasPrefix:@"en_"] || [l isEqualToString:@"english"] || [l isEqualToString:@"base"];
}
// A word as it is compared: small letters, no "…" or "..." at its end (German and French have a space before it), no direction marks.
static inline NSString *MSBDAWBare(NSString *t) {
    NSMutableString *s = [[t ?: @"" lowercaseString] mutableCopy];
    for (NSString *mark in @[@"\u200e", @"\u200f", @"\u2068", @"\u2069"]) [s replaceOccurrencesOfString:mark withString:@"" options:0 range:NSMakeRange(0, s.length)];
    NSMutableCharacterSet *end = [[NSCharacterSet whitespaceAndNewlineCharacterSet] mutableCopy];
    [end addCharactersInString:@"…."];
    NSString *r = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSUInteger n = r.length;
    while (n && [end characterIsMember:[r characterAtIndex:n - 1]]) n--;
    return [r substringToIndex:n];
}
// Written without spaces between words (Chinese, Japanese, Thai, Lao, Khmer, Burmese): there a word has no edge to look for.
static inline BOOL MSBDAWSpaceless(NSString *w) {
    for (NSUInteger i = 0; i < w.length; i++) {
        unichar c = [w characterAtIndex:i];
        if ((c >= 0x0E00 && c <= 0x0EFF) || (c >= 0x1000 && c <= 0x109F) || (c >= 0x1780 && c <= 0x17FF) || (c >= 0x3040 && c <= 0x30FF) || (c >= 0x3400 && c <= 0x9FFF)) return YES;
    }
    return NO;
}
static inline BOOL MSBDAWEdgeAt(NSString *s, NSUInteger i) {   // (no letter at i: past an end, a space, a sign)
    return i >= s.length || ![[NSCharacterSet letterCharacterSet] characterIsMember:[s characterAtIndex:i]];
}
// The label starts or ends with the word, whole ("Eliminar grupo", "Tabgruppe löschen", "Sekme Grubunu Sil": a verb stands first or last).
static inline BOOL MSBDAWStartsOrEnds(NSString *label, NSString *word) {
    NSString *l = MSBDAWBare(label), *w = MSBDAWBare(word);
    if (!l.length || !w.length || w.length > l.length) return NO;
    BOOL free = MSBDAWSpaceless(w);
    if ([l hasPrefix:w] && (free || MSBDAWEdgeAt(l, w.length))) return YES;
    return [l hasSuffix:w] && (free || l.length == w.length || MSBDAWEdgeAt(l, l.length - w.length - 1));
}
// The label has the word in it, whole.
static inline BOOL MSBDAWHas(NSString *label, NSString *word) {
    NSString *l = MSBDAWBare(label), *w = MSBDAWBare(word);
    if (!l.length || !w.length) return NO;
    BOOL free = MSBDAWSpaceless(w);
    for (NSRange in = NSMakeRange(0, l.length); in.length >= w.length;) {
        NSRange r = [l rangeOfString:w options:NSLiteralSearch range:in];
        if (r.location == NSNotFound) return NO;
        if (free || ((r.location == 0 || MSBDAWEdgeAt(l, r.location - 1)) && MSBDAWEdgeAt(l, NSMaxRange(r)))) return YES;
        in = NSMakeRange(r.location + 1, l.length - r.location - 1);
    }
    return NO;
}
// A button's name is this word ("Share", "Share Note"; never "Shared with You"). Without spaces only the word itself: in Chinese "Shared with You"
// ends in the very word for Share.
static inline BOOL MSBDAWLabelIs(NSString *label, NSString *word) {
    NSString *w = MSBDAWBare(word);
    if (!w.length) return NO;
    return MSBDAWSpaceless(w) ? [MSBDAWBare(label) isEqualToString:w] : MSBDAWStartsOrEnds(label, w);
}
// A button that finds: it has one of the words for Search or Find, and none of those for Clear, Cancel, Close or Delete.
static inline BOOL MSBDAWLabelFinds(NSString *label, NSArray<NSString *> *finds, NSArray<NSString *> *not_) {
    for (NSString *w in not_) if (MSBDAWHas(label, w)) return NO;
    for (NSString *w in finds) if (MSBDAWHas(label, w)) return YES;
    return NO;
}

// Apple's row that opens its Modifier Keys page: by the page's class (read in iPadOS 15.6.1, 17.5.1 and 18.5; the row has no identifier, only its
// group has one), else by its English name as before.
static inline BOOL MSBDAWModifierKeysRow(NSString *name, NSString *detailClass) {
    return [detailClass isEqualToString:@"TIHardwareKeyboardModifierRemapController"] || [name isEqualToString:@"Modifier Keys"];
}

// What Apple's "Home Screen & Dock" (its row and its page, iPadOS 15) is called while our Dock page has the Dock's rows; nil: as it is. By its
// English end, as before; in another language it is Apple's own word for the Home Screen (homeWord), and only on iPadOS 15 (the same row is "Home
// Screen & Multitasking" on 16 and keeps its name).
static inline NSString *MSBDAWHomeScreenName(NSString *shown, NSInteger osMajor, NSString *homeWord) {
    if (![shown isKindOfClass:[NSString class]] || !shown.length) return nil;
    if ([shown hasSuffix:@" & Dock"]) return [shown substringToIndex:shown.length - 7];
    if (osMajor != 15 || !homeWord.length || [shown isEqualToString:homeWord]) return nil;
    return homeWord;
}

// The user's name in a device's name, as iPadOS makes it when an iPad is set up in one of these languages (Setup's DEVICE_NAME_IPAD, 15.6.1, all of
// its languages; 1: what stands before the name, 2: after it). nil: this name was not made that way. A number or a model after "iPad" is no name.
static inline NSString *MSBDAWOwnerInDeviceName(NSString *deviceName, NSString *lang) {
    static NSDictionary<NSString *, NSArray<NSArray<NSString *> *> *> *forms;
    if (!forms) forms = @{
        @"ar": @[@[@"iPad ", @""]], @"ca": @[@[@"iPad de: ", @""]], @"cs": @[@[@"", @" - iPad"]], @"da": @[@[@"", @" - iPad"]], @"de": @[@[@"iPad von ", @""]],
        @"el": @[@[@"iPad - ", @""]], @"es": @[@[@"iPad de ", @""]], @"fi": @[@[@"iPad (", @")"]], @"fr": @[@[@"iPad de ", @""]], @"he": @[@[@"ה-iPad של ", @""]],
        @"hi": @[@[@"", @" का iPad"]], @"hr": @[@[@"iPad od: ", @""]], @"hu": @[@[@"", @" iPadje"]], @"id": @[@[@"iPad ", @""]], @"it": @[@[@"iPad di ", @""]],
        @"ja": @[@[@"", @"のiPad"]], @"ko": @[@[@"", @"의 iPad"]], @"ms": @[@[@"iPad ", @""]], @"nl": @[@[@"iPad van ", @""]], @"no": @[@[@"", @" sin iPad"]],
        @"pl": @[@[@"iPad (", @")"]], @"pt": @[@[@"iPad de ", @""]], @"ro": @[@[@"iPad - ", @""]], @"ru": @[@[@"iPad (", @")"]], @"sk": @[@[@"iPad užívateľa ", @""]],
        @"sv": @[@[@"", @"s iPad"]], @"th": @[@[@"iPad ของ ", @""]], @"tr": @[@[@"", @" iPad\u2019i"], @[@"", @" iPad'i"]], @"uk": @[@[@"iPad ", @""]],
        @"vi": @[@[@"iPad của ", @""]], @"yue": @[@[@"", @"的iPad"]], @"zh": @[@[@"", @"的iPad"], @[@"", @"的 iPad"]],
    };
    NSString *code = [[[lang ?: @"" stringByReplacingOccurrencesOfString:@"_" withString:@"-"] componentsSeparatedByString:@"-"].firstObject lowercaseString];
    if ([code isEqualToString:@"nb"] || [code isEqualToString:@"nn"]) code = @"no";
    if (![deviceName isKindOfClass:[NSString class]]) return nil;
    NSMutableString *d = [deviceName mutableCopy];
    for (NSString *mark in @[@"\u200e", @"\u200f", @"\u2068", @"\u2069"]) [d replaceOccurrencesOfString:mark withString:@"" options:0 range:NSMakeRange(0, d.length)];
    for (NSArray<NSString *> *f in forms[code ?: @""]) {
        if (d.length <= f[0].length + f[1].length || (f[0].length && ![d hasPrefix:f[0]]) || (f[1].length && ![d hasSuffix:f[1]])) continue;   // (hasPrefix: of nothing is NO)
        NSString *who = [[d substringWithRange:NSMakeRange(f[0].length, d.length - f[0].length - f[1].length)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([who rangeOfCharacterFromSet:[NSCharacterSet letterCharacterSet]].location == NSNotFound) continue;   // (a number)
        NSString *first = [[who componentsSeparatedByString:@" "].firstObject lowercaseString];
        if ([@[@"pro", @"air", @"mini"] containsObject:first]) continue;   // (a model)
        return who;
    }
    return nil;
}
