// Names.c -- an archive's names in an old encoding. A zip from a Turkish or Chinese Windows carries its names in that system's code page and does not say
// so. All of them are looked at together: every encoding that can read them is tried, and the one whose letters look like a language wins; the
// user's own languages count a little more. (CoreFoundation for the conversions: iPadOS's iconv knows fewer.)
#include "Names.h"
#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
#include <string.h>

typedef struct { CFStringEncoding enc; const char *iana, *lang; UniChar from, to; const char *own; } Enc;
// own: the letters beyond ASCII that language writes with; from..to: its script where it is one of its own
#define TR "şŞğĞıİçÇöÖüÜâÂîÎûÛ"
#define WEST "éÉèÈêÊëËàÀâÂäÄáÁãÃåÅçÇñÑöÖóÓòÒôÔõÕøØüÜúÚùÙûÛíÍìÌîÎïÏßæÆœŒ"
#define EAST "ąĄćĆęĘłŁńŃóÓśŚźŹżŻáÁčČďĎéÉěĚíÍňŇřŘšŠťŤúÚůŮýÝžŽőŐűŰöÖüÜôÔľĽĺĹăĂâÂîÎșȘşŞțȚţŢđĐ"
static const Enc kEnc[] = {
    { kCFStringEncodingDOSTurkish, "cp857", "tr", 0, 0, TR }, { kCFStringEncodingWindowsLatin5, "windows-1254", "tr", 0, 0, TR },
    { kCFStringEncodingDOSLatin1, "cp850", "", 0, 0, WEST }, { kCFStringEncodingWindowsLatin1, "windows-1252", "", 0, 0, WEST },
    { kCFStringEncodingDOSLatinUS, "cp437", "", 0, 0, WEST }, { kCFStringEncodingMacRoman, "macintosh", "", 0, 0, WEST },
    { kCFStringEncodingDOSLatin2, "cp852", "pl cs sk hu ro hr sl", 0, 0, EAST }, { kCFStringEncodingWindowsLatin2, "windows-1250", "pl cs sk hu ro hr sl", 0, 0, EAST },
    { kCFStringEncodingDOSRussian, "cp866", "ru uk be bg", 0x400, 0x4FF, "" }, { kCFStringEncodingWindowsCyrillic, "windows-1251", "ru uk be bg sr mk", 0x400, 0x4FF, "" },
    { kCFStringEncodingKOI8_R, "koi8-r", "ru", 0x400, 0x4FF, "" },
    { kCFStringEncodingDOSGreek, "cp737", "el", 0x370, 0x3FF, "" }, { kCFStringEncodingWindowsGreek, "windows-1253", "el", 0x370, 0x3FF, "" },
    { kCFStringEncodingDOSHebrew, "cp862", "he iw", 0x5D0, 0x5EA, "" }, { kCFStringEncodingWindowsHebrew, "windows-1255", "he iw", 0x5D0, 0x5EA, "" },
    { kCFStringEncodingWindowsArabic, "windows-1256", "ar fa ur", 0x600, 0x6FF, "" },
    { kCFStringEncodingDOSThai, "cp874", "th", 0xE00, 0xE7F, "" },
    { kCFStringEncodingDOSJapanese, "cp932", "ja", 0, 0, "" }, { kCFStringEncodingEUC_JP, "euc-jp", "ja", 0, 0, "" },
    { kCFStringEncodingDOSKorean, "cp949", "ko", 0xAC00, 0xD7A3, "" },
    { kCFStringEncodingGB_18030_2000, "gb18030", "zh-Hans zh-CN zh-SG zh", 0, 0, "" }, { kCFStringEncodingBig5_HKSCS_1999, "big5-hkscs", "zh-Hant zh-TW zh-HK zh-MO", 0, 0, "" },
};
enum { kEncCount = sizeof kEnc / sizeof kEnc[0] };

int MANameIsUTF8(const char *s) {
    const unsigned char *p = (const unsigned char *)s;
    while (*p) {
        int n = *p < 0x80 ? 0 : (*p & 0xE0) == 0xC0 ? 1 : (*p & 0xF0) == 0xE0 ? 2 : (*p & 0xF8) == 0xF0 ? 3 : -1;
        if (n < 0 || (n == 1 && *p < 0xC2) || (n == 3 && *p > 0xF4)) return 0;
        unsigned c = n == 1 ? *p & 0x1F : n == 2 ? *p & 0x0F : n == 3 ? *p & 7 : *p;
        for (int i = 1; i <= n; i++) { if ((p[i] & 0xC0) != 0x80) return 0; c = c << 6 | (p[i] & 0x3F); }
        if ((n == 2 && (c < 0x800 || (c >= 0xD800 && c <= 0xDFFF))) || (n == 3 && (c < 0x10000 || c > 0x10FFFF))) return 0;
        p += n + 1;
    }
    return 1;
}
static CFStringRef Decode(const char *s, CFStringEncoding e) { return CFStringCreateWithBytes(NULL, (const UInt8 *)s, (CFIndex)strlen(s), e, false); }

// How much a decoded name looks like writing: + for letters of the language, - for signs that names do not have, for a capital inside a word and for
// letters of another script.
static double Score(CFStringRef s, const Enc *e, const UniChar *own, CFIndex ownCount, const char *raw) {
    CFIndex n = CFStringGetLength(s); double v = 0; UniChar before = 0;
    int cjk = e->enc == kCFStringEncodingGB_18030_2000 || e->enc == kCFStringEncodingBig5_HKSCS_1999, ja = e->enc == kCFStringEncodingDOSJapanese || e->enc == kCFStringEncodingEUC_JP;
    CFCharacterSetRef letters = CFCharacterSetGetPredefined(kCFCharacterSetLetter), upper = CFCharacterSetGetPredefined(kCFCharacterSetUppercaseLetter), lower = CFCharacterSetGetPredefined(kCFCharacterSetLowercaseLetter);
    for (CFIndex i = 0; i < n; i++) {
        UniChar c = CFStringGetCharacterAtIndex(s, i);
        if (c >= 0x80) {
            if (c < 0xA0 || (c >= 0xE000 && c <= 0xF8FF) || c == 0xFFFD) v -= 12;
            else if ((c >= 0xD800 && c <= 0xDFFF)) v -= 4;
            else if (cjk && c >= 0x4E00 && c <= 0x9FFF) v += 3;
            else if (ja && ((c >= 0x3040 && c <= 0x30FF) || c == 0x30FC)) v += 4.5;
            else if (ja && c >= 0x4E00 && c <= 0x9FFF) v += 2.6;
            else if (ja && c >= 0xFF61 && c <= 0xFF9F) v -= 1;      // (half-width kana: what other encodings' letters turn into)
            else if ((cjk || ja || e->from == 0xAC00) && ((c >= 0x3000 && c <= 0x303F) || (c >= 0xFF00 && c <= 0xFF5E))) v += 1;   // (full-width signs)
            else if (e->from == 0xE00 && c >= 0xE00 && c <= 0xE7F) {  // (Thai: vowels and tones above and below stand behind a letter, those in front before one)
                int hangs = c == 0xE31 || (c >= 0xE34 && c <= 0xE3A) || (c >= 0xE47 && c <= 0xE4E), front = before >= 0xE40 && before <= 0xE44;
                v += (hangs && (before < 0xE01 || before > 0xE4E || (before >= 0xE40 && before <= 0xE46))) || (front && (c < 0xE01 || c > 0xE2E)) || c < 0xE01 || c > 0xE4E ? -3 : 1.8;
            }
            else if (e->from && c >= e->from && c <= e->to) v += e->from == 0xAC00 ? 3.2 : before >= 0x80 && CFCharacterSetIsCharacterMember(upper, before) && CFCharacterSetIsCharacterMember(upper, c) ? 1.8 : 1.95;   // (short of 2: a short Chinese name reads as letters in several of these, and wins the tie)
            else {
                int mine = 0; for (CFIndex k = 0; k < ownCount && !mine; k++) mine = own[k] == c;
                if (mine) v += 2;
                else if (CFCharacterSetIsCharacterMember(letters, c)) v -= (c >= 0x250 || e->from || cjk || ja) ? 3 : 1;
                else if (c == 0xA0 || c == 0xB0 || c == 0xA9 || c == 0xAE || c == 0xAB || c == 0xBB || c == 0x2019 || c == 0x2018 || c == 0x201C || c == 0x201D || c == 0x2013 || c == 0x2014 || c == 0x2116) v -= 0.5;
                else v -= 5;                                        // (box drawing, fractions, currency signs)
            }
        }
        if (before && CFCharacterSetIsCharacterMember(lower, before) && CFCharacterSetIsCharacterMember(upper, c) && (c >= 0x80 || before >= 0x80)) v -= 2.5;
        before = c;
    }
    // (the common characters of GB2312 and Big5 stand in the first half of each: rare ones all over a name mean another encoding.
    // Korean's too: B0 to C8, each with a second byte from A1 on; the others were added later for syllables hardly ever written)
    if (e->from == 0xAC00) for (const unsigned char *p = (const unsigned char *)raw; *p; p++) if (*p >= 0x80) { if (!p[1]) break; if (*p < 0xB0 || *p > 0xC8 || p[1] < 0xA1) v -= 3; p++; }
    if (cjk) for (const unsigned char *p = (const unsigned char *)raw; *p; p++) {
        if (*p < 0x80) continue;
        if (!p[1]) break;
        if (e->enc == kCFStringEncodingGB_18030_2000) v += (*p >= 0xB0 && *p <= 0xD7 && p[1] >= 0xA1) ? 1 : (*p >= 0xA1 && p[1] >= 0xA1) ? -0.5 : -1.5;
        else v += (*p >= 0xA4 && *p <= 0xC6) ? 0.9 : -1.5;
        p++;
    }
    return v;
}
int MANamesGuess(const char *const *names, int count, const char *const *langs, int langCount) {
    int best = -1; double top = -1e18; int high = 0;
    for (int i = 0; i < count; i++) for (const char *p = names[i]; *p; p++) if ((unsigned char)*p >= 0x80) high++;
    if (!high) return -1;
    for (int k = 0; k < kEncCount; k++) {
        const Enc *e = &kEnc[k];
        UniChar own[160]; CFIndex ownCount = 0;
        if (e->own[0]) { CFStringRef o = CFStringCreateWithCString(NULL, e->own, kCFStringEncodingUTF8); if (o) { ownCount = CFStringGetLength(o); if (ownCount > 160) ownCount = 160; CFStringGetCharacters(o, CFRangeMake(0, ownCount), own); CFRelease(o); } }
        double v = 0; int fits = CFStringIsEncodingAvailable(e->enc), wide = 0;
        int two = e->from == 0xAC00 || strstr("cp932 euc-jp gb18030 big5-hkscs", e->iana) != NULL;   // (two bytes to a sign, the second can be an ASCII one: both count)
        for (int i = 0; i < count && fits; i++) {
            if (MANameIsUTF8(names[i])) continue;                  // (one of them is UTF-8 already: it says nothing about the others)
            CFStringRef s = Decode(names[i], e->enc);
            if (!s) { fits = 0; break; }
            v += Score(s, e, own, ownCount, names[i]);
            if (two) for (CFIndex q = 0; q < CFStringGetLength(s); q++) if (CFStringGetCharacterAtIndex(s, q) >= 0x80) wide += 2;
            CFRelease(s);
        }
        if (!fits) continue;
        if (e->from == 0xAC00 && v >= 5 * 3.2) v *= 1.3;               // (five syllables and more, all Korean: Chinese read that way always has others in between)
        v /= wide > high ? wide : high;
        for (int l = 0; l < langCount && l < 6; l++) {
            size_t part = strcspn(langs[l], "-_"); int hit = 0;
            for (const char *p = e->lang; *p && !hit; ) { size_t w = strcspn(p, " "); if (!strncasecmp(p, langs[l], w) && (langs[l][w] == 0 || langs[l][w] == '-')) hit = 1; else if (part < 8 && w == part && !strncasecmp(p, langs[l], w)) hit = 1; p += w; while (*p == ' ') p++; }
            if (hit) { v += l == 0 ? 0.6 : 0.35; break; }
        }
        if (v > top + 1e-9) { top = v; best = k; }
    }
    return best;
}
const char *MANamesEncodingName(int enc) { return enc >= 0 && enc < kEncCount ? kEnc[enc].iana : "utf-8"; }
char *MANameDecoded(const char *raw, int enc) {
    if (MANameIsUTF8(raw)) return strdup(raw);
    CFStringRef s = enc >= 0 && enc < kEncCount ? Decode(raw, kEnc[enc].enc) : NULL;
    if (!s) s = Decode(raw, kCFStringEncodingWindowsLatin1);       // (nothing reads it: every byte becomes a letter, the file is never lost)
    if (!s) s = Decode(raw, kCFStringEncodingISOLatin1);
    if (!s) return strdup("_");
    CFIndex cap = CFStringGetMaximumSizeForEncoding(CFStringGetLength(s), kCFStringEncodingUTF8) + 1;
    char *out = malloc((size_t)cap);
    if (out && !CFStringGetCString(s, out, cap, kCFStringEncodingUTF8)) { free(out); out = strdup("_"); }
    CFRelease(s);
    return out;
}
