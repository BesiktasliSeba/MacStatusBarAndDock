// common/ShownWords.h -- our own words as the user sees them, apart from the words the code goes by (556, before any translation). Mac-tested:
// tools/test-shownwords.sh. Foundation only.
//
// The rule: what is compared, stored in a file, sent to another process or used as a name on disk is a fixed English key, an identifier or a
// number, and never changes with the iPad's language. What is drawn is made from it at the place that draws it, by the functions here. Today they
// give the English word itself; a translation is looked up here and nowhere else.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#ifndef TXFILLED
#define TXFILLED(said) (said)
#endif
#import <Foundation/Foundation.h>
#include "AppleWords.h"

// ---- names on disk: the same in every language (a user's files are in them) ----
#define kMSBDFolderDesktop   @"Desktop"     // (On My iPad > Desktop: the Home Screen's first page shows it)
#define kMSBDFolderDocuments @"Documents"   // (On My iPad > Documents: downloads kept there)

// ---- rows of a menu that code finds again: by these, never by their titles ----
#define kMSBDRowNoteRename    @"com.besiktasliseba.desktop.note.rename"
#define kMSBDRowEditHome      @"com.besiktasliseba.desktop.edithomescreen"
#define kMSBDPlaceJailbreak   @"jailbreak"   // (Finder's sidebar rows, their "id")
#define kMSBDPlaceTrash       @"trash"

// ---- the icon menu's Force Quit row: made by one part (forcequitmenu), found by another (macsettings) and by its own red look. SpringBoard makes
// the row from a shortcut item, so its title is all it carries: both ask here, in one process and one language ----
static inline NSString *MSBDShownForceQuit(void) { return @"Force Quit"; }

// The name of one of our own windows' apps as shown: key is DMNativeWindow's appName ("Finder", "TextEdit", "Activity Monitor", "Display Settings",
// "Crash Reporter"), fixed: the Recent Windows Strip's cards and the other display's bar go by it.
static inline NSString *MSBDShownOwnApp(NSString *key) { return key; }

// ---- text made from a format, told again ----
// Whether text was made from this format's one "%@" ("App Size: %@"), wherever the value stands in it.
static inline BOOL MSBDMadeFrom(NSString *format, NSString *text) {
    NSRange at = [format rangeOfString:@"%@"];
    if (at.location == NSNotFound || ![text isKindOfClass:[NSString class]]) return NO;
    NSString *a = [format substringToIndex:at.location], *b = [format substringFromIndex:NSMaxRange(at)];
    if (!a.length && !b.length) return NO;   // (a format that is all value says nothing)
    return text.length >= a.length + b.length && (!a.length || [text hasPrefix:a]) && (!b.length || [text hasSuffix:b]);
}
// A reason as a sentence of its own: a capital first, a full stop at its end unless it has one, in any script.
static inline NSString *MSBDSentence(NSString *why) {
    if (!why.length) return nil;
    static NSString *const stops = @".\u3002\uFF01\uFF1F\uFF61\u061F\u0964\u06D4";   // (. and the full stops and marks of Chinese, Japanese, Arabic, Hindi, Urdu)
    NSRange first = [why rangeOfComposedCharacterSequenceAtIndex:0];
    NSString *s = [[[why substringWithRange:first] uppercaseString] stringByAppendingString:[why substringFromIndex:NSMaxRange(first)]];
    return [stops rangeOfString:[why substringFromIndex:why.length - 1]].location != NSNotFound ? s : [s stringByAppendingString:@"."];
}

// ---- search: a typed word finds a word that it starts; in a script written without spaces it finds it anywhere (a whole title is one "word" there).
// Both folded by the caller ----
static inline BOOL MSBDTypedFinds(NSString *word, NSString *typed) {
    if (!word.length || !typed.length) return NO;
    return [word hasPrefix:typed] || (MSBDAWSpaceless(typed) && [word rangeOfString:typed].location != NSNotFound);
}

// ---- sentences that root's helpers write (the web app tool, the storage measuring, the iCleaner and eject requests, the web engine's state) ----
// Root has no user's language: what a helper writes into its answer or state file is English and stays so, beginning ("ok", "error: ") and
// sentence. Settings, Finder and the Home Screen show it through here, so the English sentence is the key of its translation. Never write a
// translated sentence into such a file: the code that reads the file goes by its words.
static inline NSString *MSBDShownHelperText(NSString *english) { return TXFILLED(english); }

// The crash guard's record names a switch by its domain and key and a part by its library, and keeps the English words of the day beside them
// (tools/crashmap-rules.txt; a switch's row title). ident: "<domain> <key>" or the library's name; what: "title" or "where"; stored: those words,
// shown when nothing better is known. Report a Problem keeps the stored words: it is read by us.
static inline NSString *MSBDShownRecordWord(NSString *ident, NSString *what, NSString *stored) { (void)ident; (void)what; return stored; }

// "A", "A and B", "A, B and C". Not TX: only the crash guard's sentences and Report a Problem use it, and those are English in every language.
static inline NSString *MSBDAndList(NSArray<NSString *> *a) {
    if (a.count < 2) return a.firstObject ?: @"";
    return [NSString stringWithFormat:@"%1$@ and %2$@", [[a subarrayWithRange:NSMakeRange(0, a.count - 1)] componentsJoinedByString:@", "], a.lastObject];
}
// A sentence without the full stop at its end, in any script (the sentence around it has its own); its "…" stays.
static inline NSString *MSBDWithoutStop(NSString *s) {
    NSCharacterSet *stops = [NSCharacterSet characterSetWithCharactersInString:@".\u3002\uFF61\u0964\u06D4"];
    while (s.length && [stops characterIsMember:[s characterAtIndex:s.length - 1]]) s = [s substringToIndex:s.length - 1];
    return s;
}

// The one value in a helper's sentence of this English format, or nil when it is another sentence; and that sentence as shown: made again from the
// format (the key of its translation) with the value as it is (a tool's or an app's name).
static inline NSString *MSBDMadeValue(NSString *format, NSString *stored) {
    if (!MSBDMadeFrom(format, stored)) return nil;
    NSRange at = [format rangeOfString:@"%@"];
    return [stored substringWithRange:NSMakeRange(at.location, stored.length - (format.length - at.length))];
}
static inline NSString *MSBDShownMade(NSString *format, NSString *stored) {
    NSString *value = MSBDMadeValue(format, stored);
    return value.length ? [NSString stringWithFormat:MSBDShownHelperText(format), value] : MSBDShownHelperText(stored);
}

// ---- "MacStatusBar Is Off": root's helper writes this sentence into its alert file, SpringBoard shows it ----
#define kMSBDOffAlertFormat @"MacStatusBar is switched off in %@. Your window engine's own settings are back. Respring to finish."
static inline NSString *MSBDShownOffAlert(NSString *stored) { return MSBDShownMade(kMSBDOffAlertFormat, stored); }
