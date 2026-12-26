// ArchiveRule.h -- archives in Finder (zip, rar, 7z, tar ...): what is one by its name, what it unpacks into, its parts, and where an entry of it may be
// written. Plain C, shared by Finder (statusbar/MSBDFinderArchive.m) and the helper that unpacks (archivehelper/), Mac-tested (tools/test-archiverule.sh).
//
// Who does the work: never SpringBoard itself. A reader of six formats works on bytes a stranger wrote; a fault in it would take SpringBoard down, a
// large dictionary would take its memory, and iPadOS 15 to 17 bring a libarchive of 2020 to 2022 with known faults that no update repairs. So
// msbdarchive, a process of its own (user mobile, no rights of its own, ended at once by Cancel), reads and writes; SpringBoard shows and asks.
#pragma once
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/types.h>

#ifndef MSBD_ARCHIVES_SHIPPED
#define MSBD_ARCHIVES_SHIPPED 1      // (0: a double click on an archive shows it in Quick Look, as before, and no menu offers Compress)
#endif

// ---- the way to the helper -------------------------------------------------------------------------------------------------------------------
// Finder listens on a socket in a folder only mobile can enter, then asks the root helper (sshtoggled, as for an eject: iPadOS 18 refuses SpringBoard's
// own posix_spawn under /var/jb) to start msbdarchive with the socket's id (common/Asked.h, kMSBDAskArchive: @{id: 32 hex digits, at: when}). That id is
// all root sees: which file, where to and a password go over the socket alone, never into the preferences, a file, a log or a command line. On the
// socket each end looks which program the other one is before it says anything (ArchiveFrames.h: how it can tell).
#define kMSBDArchiveRequestName  "com.besiktasliseba.msbd.archive.request"
#define kMSBDArchiveHelperPath   "/var/jb/usr/libexec/msbdarchive"
#ifndef kMSBDArchiveFolder          // (the Mac tests give their own)
#define kMSBDArchiveFolder       "/var/mobile/Library/Caches/com.besiktasliseba.finder.archive"   // <id>.s the socket, <id>/ what is being unpacked
#endif
#define kMSBDArchiveStageName    ".msbd-expand-"                              // (on a drive: beside the archive, with the id behind it)
#define MSBD_ARCH_FRAME_MAX      (8u << 20)                                   // (one message on the socket, at most)
static inline int MSBDArchIsID(const char *s) {
    if (!s || strlen(s) != 32) return 0;
    for (; *s; s++) if (!((*s >= '0' && *s <= '9') || (*s >= 'a' && *s <= 'f'))) return 0;
    return 1;
}
// The folder a job is unpacked or made in, as Finder names it: <our folder>/<id>, or on a drive <any folder>/.msbd-expand-<id>. Nothing else is written into.
static inline int MSBDArchStageFits(const char *stage, const char *folder, const char *rid) {
    if (!stage || stage[0] != '/' || !folder || !MSBDArchIsID(rid)) return 0;
    const char *leaf = strrchr(stage, '/') + 1; size_t up = (size_t)(leaf - stage) - 1, pre = strlen(kMSBDArchiveStageName);
    if (!strcmp(leaf, rid)) return strlen(folder) == up && !strncmp(stage, folder, up);
    return !strncmp(leaf, kMSBDArchiveStageName, pre) && !strcmp(leaf + pre, rid);
}

// How it ended (the helper's "end" message; Finder's words for each: MSBDArchSentence).
enum { MSBD_ARCH_OK = 0, MSBD_ARCH_CANCELLED, MSBD_ARCH_DAMAGED, MSBD_ARCH_NOT_ONE, MSBD_ARCH_LOCKED, MSBD_ARCH_PART, MSBD_ARCH_SPACE, MSBD_ARCH_MEMORY, MSBD_ARCH_READ,
       MSBD_ARCH_WRITE, MSBD_ARCH_UNSAFE, MSBD_ARCH_KIND, MSBD_ARCH_EMPTY, MSBD_ARCH_LARGE, MSBD_ARCH_LONG, MSBD_ARCH_GONE, MSBD_ARCH_NOHELPER, MSBD_ARCH_CLOUD };

// ---- names ---------------------------------------------------------------------------------------------------------------------------------
static inline int MSBDArchEnds(const char *n, size_t len, const char *e) { size_t k = strlen(e); return len > k && !strncasecmp(n + len - k, e, k); }
static inline int MSBDArchDigits(const char *p, size_t n) { if (!n) return 0; for (size_t i = 0; i < n; i++) if (!isdigit((unsigned char)p[i])) return 0; return 1; }

enum { MSBD_AK_NONE = 0, MSBD_AK_ARCHIVE, MSBD_AK_PACKED /* one file made smaller: x.txt.gz */ };
enum { MSBD_AP_ONE = 0, MSBD_AP_RARNEW /* x.part2.rar */, MSBD_AP_RAROLD /* x.rar, x.r00 */, MSBD_AP_NUMBER /* x.7z.001 */, MSBD_AP_ZIPSPLIT /* x.z01 ... x.zip */ };
typedef struct { int kind, parts, number, width; size_t base; } MSBDArchName;   // (base: the name's length without what the archive adds to it)

// Only what a Mac's Archive Utility takes for one, plus rar, 7z and disc images: a .docx, .ipa, .epub or .pages is a zip inside too, and opens as itself.
static inline MSBDArchName MSBDArchNameOf(const char *n) {
    MSBDArchName a = { MSBD_AK_NONE, MSBD_AP_ONE, 0, 0, 0 };
    size_t len = n ? strlen(n) : 0;
    if (!len || n[0] == '.') return a;
    a.base = len;
    static const char *const two[] = { ".tar.gz", ".tar.bz2", ".tar.xz", ".tar.lzma", ".tar.lz", ".tar.z", NULL };
    static const char *const one[] = { ".zip", ".zipx", ".rar", ".7z", ".tar", ".tgz", ".tbz", ".tbz2", ".txz", ".tlz", ".taz", ".cpio", ".iso", ".cab", ".lha", ".lzh", ".cbz", ".cbr", NULL };
    static const char *const packed[] = { ".gz", ".bz2", ".xz", ".lzma", ".lz", ".z", NULL };
    for (int i = 0; two[i]; i++) if (MSBDArchEnds(n, len, two[i])) { a.kind = MSBD_AK_ARCHIVE; a.base = len - strlen(two[i]); return a; }
    // (x.part03.rar: the number between ".part" and ".rar")
    if (MSBDArchEnds(n, len, ".rar")) {
        size_t e = len - 4, d = e;
        while (d > 0 && isdigit((unsigned char)n[d - 1])) d--;
        if (d < e && e - d <= 5 && d > 5 && !strncasecmp(n + d - 5, ".part", 5)) { a.kind = MSBD_AK_ARCHIVE; a.parts = MSBD_AP_RARNEW; a.width = (int)(e - d); a.number = atoi(n + d); a.base = d - 5; return a; }
    }
    for (int i = 0; one[i]; i++) if (MSBDArchEnds(n, len, one[i])) { a.kind = MSBD_AK_ARCHIVE; a.base = len - strlen(one[i]); return a; }
    for (int i = 0; packed[i]; i++) if (MSBDArchEnds(n, len, packed[i])) { a.kind = MSBD_AK_PACKED; a.base = len - strlen(packed[i]); return a; }
    if (len > 4 && n[len - 4] == '.' && MSBDArchDigits(n + len - 2, 2)) {
        char c = (char)tolower((unsigned char)n[len - 3]);
        int num = atoi(n + len - 2);
        if (c == 'z' && num > 0) { a.kind = MSBD_AK_ARCHIVE; a.parts = MSBD_AP_ZIPSPLIT; a.number = num; a.width = 2; a.base = len - 4; return a; }
        if (c == 'r') { a.kind = MSBD_AK_ARCHIVE; a.parts = MSBD_AP_RAROLD; a.number = num + 2; a.width = 2; a.base = len - 4; return a; }   // (x.rar is the first, x.r00 the second)
    }
    if (len > 4 && n[len - 4] == '.' && MSBDArchDigits(n + len - 3, 3)) {   // (x.7z.001, x.zip.001, x.rar.001: only behind a name that is an archive's itself)
        char inner[1024];
        if (len - 4 < sizeof inner) {
            memcpy(inner, n, len - 4); inner[len - 4] = 0;
            static const char *const in[] = { ".7z", ".zip", ".rar", ".tar", ".tar.gz", ".tgz", ".iso", NULL };
            for (int i = 0; in[i]; i++) if (MSBDArchEnds(inner, len - 4, in[i])) { a.kind = MSBD_AK_ARCHIVE; a.parts = MSBD_AP_NUMBER; a.number = atoi(n + len - 3); a.width = 3; a.base = len - 4 - strlen(in[i]); return a; }
        }
    }
    a.base = 0;
    return a;
}

// A comic book and a disc image are archives inside, but nobody opens one to have its pages or files lie beside it: opened, it goes to its app or to Quick Look, as
// before 1.9.5.3. Unpacked only when that is asked for (Expand, in Quick Look). Its parts (x.iso.001) the same.
static inline int MSBDArchOpensElsewhere(const char *n) {
    size_t len = n ? strlen(n) : 0;
    if (len > 4 && n[len - 4] == '.' && MSBDArchDigits(n + len - 3, 3)) len -= 4;
    return len && (MSBDArchEnds(n, len, ".cbz") || MSBDArchEnds(n, len, ".cbr") || MSBDArchEnds(n, len, ".iso"));
}

// Finder's word under Kind. iPadOS has none for most of them, or an app's own (a .rar was "Common Files" on iPadOS 16). NULL: iPadOS's word is fine.
static inline const char *MSBDArchKind(const char *n) {
    MSBDArchName a = MSBDArchNameOf(n);
    if (a.kind == MSBD_AK_NONE) return NULL;
    size_t len = strlen(n);
    if (a.parts == MSBD_AP_NUMBER) len -= 4;   // (x.7z.001: what stands before the number)
    if (a.parts == MSBD_AP_RARNEW || a.parts == MSBD_AP_RAROLD || MSBDArchEnds(n, len, ".rar") || MSBDArchEnds(n, len, ".cbr")) return "RAR archive";
    if (a.parts == MSBD_AP_ZIPSPLIT || MSBDArchEnds(n, len, ".zip")) return "Zip archive";
    if (MSBDArchEnds(n, len, ".7z")) return "7-Zip archive";
    if (MSBDArchEnds(n, len, ".tar")) return "Tar archive";
static const char *const tars[] = { ".tar.gz", ".tar.bz2", ".tar.xz", ".tar.lzma", ".tar.lz", ".tar.z", ".tgz", ".tbz", ".tbz2", ".txz", ".tlz", ".taz", NULL };
    for (int i = 0; tars[i]; i++) if (MSBDArchEnds(n, len, tars[i])) return "Compressed tar archive";
    return NULL;
}

// The names of an archive's parts, in the order they are read. `there` says whether a name of that folder exists. Returns how many (0: not possible) and
// writes them into `out` (each `cap` long, at most `max`); a part that is missing between others, or the first one, goes into `gone`.
static inline int MSBDArchParts(const char *name, int (*there)(void *, const char *), void *ctx, char *out, size_t cap, int max, char *gone, size_t goneCap) {
    MSBDArchName a = MSBDArchNameOf(name);
    if (gone && goneCap) gone[0] = 0;
    if (a.kind == MSBD_AK_NONE || strlen(name) + 1 > cap || max < 1) return 0;
    char stem[1024]; size_t len = strlen(name);
    if (a.base >= sizeof stem) return 0;
    int n = 0;
    #define MSBD_AP_PUT(...) do { snprintf(out + (size_t)n * cap, cap, __VA_ARGS__); } while (0)
    if (a.parts == MSBD_AP_ONE) {
        // (x.zip with an x.z01 beside it, x.rar with an x.r00: the last, or the first, of several)
        memcpy(stem, name, a.base); stem[a.base] = 0;
        char probe[1100];
        if (MSBDArchEnds(name, len, ".zip")) { snprintf(probe, sizeof probe, "%s.z01", stem); if (there(ctx, probe)) a.parts = MSBD_AP_ZIPSPLIT; }
        else if (MSBDArchEnds(name, len, ".rar")) { snprintf(probe, sizeof probe, "%s.r00", stem); if (there(ctx, probe)) a.parts = MSBD_AP_RAROLD; }
        if (a.parts == MSBD_AP_ONE) { MSBD_AP_PUT("%s", name); return 1; }
    } else { memcpy(stem, name, a.base); stem[a.base] = 0; }
    char mid[64] = "";
    if (a.parts == MSBD_AP_NUMBER) { size_t m = len - 4 - a.base; if (m >= sizeof mid) return 0; memcpy(mid, name + a.base, m); mid[m] = 0; }
    char part[1100]; int lastSeen = 0, misses = 0; const int look = 40;   // (how far past a gap another part is looked for)
    for (int k = 1; k <= 9999 && n < max; k++) {
        part[0] = 0;
        switch (a.parts) {
            case MSBD_AP_RARNEW: snprintf(part, sizeof part, "%s.part%0*d.rar", stem, a.width, k); break;
            case MSBD_AP_RAROLD: if (k == 1) snprintf(part, sizeof part, "%s.rar", stem); else if (k <= 101) snprintf(part, sizeof part, "%s.r%02d", stem, k - 2); break;
            case MSBD_AP_NUMBER: snprintf(part, sizeof part, "%s%s.%03d", stem, mid, k); break;
            case MSBD_AP_ZIPSPLIT: if (k <= 99) snprintf(part, sizeof part, "%s.z%02d", stem, k); break;
        }
        if (!part[0]) break;
        if (there(ctx, part)) {
            if (misses && gone && goneCap && !gone[0]) {   // (a part between two others is not there: the first such is named)
                int g = lastSeen + 1;
                if (a.parts == MSBD_AP_RARNEW) snprintf(gone, goneCap, "%s.part%0*d.rar", stem, a.width, g);
                else if (a.parts == MSBD_AP_RAROLD) { if (g == 1) snprintf(gone, goneCap, "%s.rar", stem); else snprintf(gone, goneCap, "%s.r%02d", stem, g - 2); }
                else if (a.parts == MSBD_AP_NUMBER) snprintf(gone, goneCap, "%s%s.%03d", stem, mid, g);
                else snprintf(gone, goneCap, "%s.z%02d", stem, g);
            }
            MSBD_AP_PUT("%s", part); n++; lastSeen = k; misses = 0;
        } else if (++misses > look) break;
    }
    if (a.parts == MSBD_AP_ZIPSPLIT) {   // (the last part of a split zip is the .zip itself: without it nothing can be read)
        snprintf(part, sizeof part, "%s.zip", stem);
        if (!there(ctx, part)) { if (gone && goneCap && !gone[0]) snprintf(gone, goneCap, "%s", part); }
        else if (n < max) { MSBD_AP_PUT("%s", part); n++; }
    }
    #undef MSBD_AP_PUT
    return n;
}
// The part that would come after the last one there (a set that ends in the middle: "The next part, x.part4.rar, isn't there").
static inline int MSBDArchNextPart(const char *lastPart, char *out, size_t cap) {
    MSBDArchName a = MSBDArchNameOf(lastPart); size_t len = strlen(lastPart);
    if (a.parts == MSBD_AP_RARNEW) { snprintf(out, cap, "%.*s.part%0*d.rar", (int)a.base, lastPart, a.width, a.number + 1); return 1; }
    if (a.parts == MSBD_AP_RAROLD) { snprintf(out, cap, "%.*s.r%02d", (int)a.base, lastPart, a.number - 1); return 1; }
    if (a.parts == MSBD_AP_NUMBER) { snprintf(out, cap, "%.*s.%03d", (int)(len - 4), lastPart, a.number + 1); return 1; }
    if (a.parts == MSBD_AP_ONE && MSBDArchEnds(lastPart, len, ".rar")) { snprintf(out, cap, "%.*s.r00", (int)(len - 4), lastPart); return 1; }
    return 0;
}

// ---- where an entry may be written -----------------------------------------------------------------------------------------------------------
// An entry's name, made a path inside the folder it is unpacked into: "/" at the start is dropped (as tar does), "." and empty parts too; ".." anywhere
// refuses the entry, whatever it would lead to. Control characters become "_"; a part longer than a name may be is cut, its extension kept. Windows'
// "\" counts as "/" only where the name has no "/" (dos: the archive's maker used it). Returns the number of parts, 0: refused or nothing left.
#define MSBD_ARCH_DEPTH 200
static inline int MSBDArchSafePath(const char *in, int dos, char *out, size_t cap) {
    if (!in || !out || cap < 2) return 0;
    out[0] = 0;
    int slash = strchr(in, '/') != NULL, parts = 0; size_t o = 0;
    const char *p = in;
    while (*p) {
        const char *s = p;
        while (*p && !(*p == '/' || (dos && !slash && *p == '\\'))) p++;
        size_t n = (size_t)(p - s);
        if (*p) p++;
        if (!n || (n == 1 && s[0] == '.')) continue;
        if (n == 2 && s[0] == '.' && s[1] == '.') { out[0] = 0; return 0; }
        size_t keep = n, tail = 0;
        if (n > 250) {   // (255 bytes at most: the name's start and its extension, never cut inside a character)
            for (size_t k = 1; k <= 16 && k < n; k++) if (s[n - k] == '.') { tail = k; break; }
            keep = 250 - tail;
            while (keep > 0 && ((unsigned char)s[keep] & 0xC0) == 0x80) keep--;
        }
        if (++parts > MSBD_ARCH_DEPTH || o + keep + tail + 2 > cap) { out[0] = 0; return 0; }
        if (o) out[o++] = '/';
        for (size_t i = 0; i < keep; i++) out[o++] = ((unsigned char)s[i] < 0x20 || s[i] == 0x7F) ? '_' : s[i];
        for (size_t i = 0; i < tail; i++) out[o++] = ((unsigned char)s[n - tail + i] < 0x20 || s[n - tail + i] == 0x7F) ? '_' : s[n - tail + i];
        out[o] = 0;
    }
    return parts;
}
// A link inside an archive: made only when it can't lead out of the folder. `at`: the link's own safe path. Its target must be relative, with its ".."
// at the start alone and no more of them than the link has folders above it: a ".." behind a name could climb out through another link.
// 0: not made. 2: it leads to the top of what is unpacked, 1: it stays below. (2 is only safe while the top is a folder of its own: when the one thing in
// an archive is moved out of that folder, or some items are taken out, such a link would lead to a stranger's neighbours.)
static inline int MSBDArchSafeLink(const char *at, const char *target) {
    if (!at || !*at || !target || !*target || target[0] == '/' || strlen(target) > 1000) return 0;
    int depth = 0; for (const char *p = at; *p; p++) if (*p == '/') depth++;
    int up = 0, named = 0;
    for (const char *p = target; *p; ) {
        const char *s = p; while (*p && *p != '/') p++;
        size_t n = (size_t)(p - s); while (*p == '/') p++;
        if (!n || (n == 1 && s[0] == '.')) continue;
        if (n == 2 && s[0] == '.' && s[1] == '.') { if (named || ++up > depth) return 0; } else named = 1;
    }
    return up == depth ? 2 : 1;
}
// iCloud Drive's stand-in for a file that is not on this iPad: ".Report.pdf.icloud" for "Report.pdf".
static inline int MSBDArchCloudStub(const char *path, const char *name) {
    size_t n = strlen(name); return n > 8 && name[0] == '.' && !strcmp(name + n - 7, ".icloud") && strstr(path, "/Mobile Documents/") != NULL;
}
// What macOS puts beside its own files and no one looks for: not unpacked, not counted.
static inline int MSBDArchIsMacExtra(const char *safe) {
    if (!strncmp(safe, "__MACOSX", 8) && (safe[8] == '/' || !safe[8])) return 1;
    const char *b = strrchr(safe, '/'); b = b ? b + 1 : safe;
    return !strcmp(b, ".DS_Store");
}

// ---- too much -------------------------------------------------------------------------------------------------------------------------------
// An archive that grows out of proportion is asked about once, before it goes on: more than 1 GB, and more than 100 times what it took packed (an honest
// disc image or log can be that; the free space is the limit that no answer lifts).
#ifndef MSBD_ARCH_ASK_FROM
#define MSBD_ARCH_ASK_FROM (1ULL << 30)
#endif
static inline int MSBDArchSuspicious(unsigned long long packed, unsigned long long unpacked) { return unpacked > MSBD_ARCH_ASK_FROM && unpacked / 100 > packed; }
#ifndef MSBD_ARCH_MANY
#define MSBD_ARCH_MANY 300000u           // (and more items than this)
#endif
#define MSBD_ARCH_ITEM 4096u             // (an item takes this much at least, however empty it is)
#ifndef MSBD_ARCH_SHOWN
#define MSBD_ARCH_SHOWN 50000u           // (Quick Look lists no more: SpringBoard holds the list)
#endif
#define MSBD_ARCH_ROOM (200ULL << 20)    // (what stays free on the iPad's own storage)

// ---- words ------------------------------------------------------------------------------------------------------------------------------------
static inline const char *MSBDArchSentence(int code) {
    switch (code) {
        case MSBD_ARCH_DAMAGED: return "The archive is damaged or not complete. Nothing was unpacked.";
        case MSBD_ARCH_NOT_ONE: return "It isn’t an archive Finder can read.";
        case MSBD_ARCH_LOCKED: return "It is protected with a password in a way Finder can’t open. Finder opens protected zip archives, not protected 7z and RAR archives.";
        case MSBD_ARCH_PART: return "Not all of its parts are here.";
        case MSBD_ARCH_SPACE: return "There isn’t enough free space.";
        case MSBD_ARCH_MEMORY: return "Unpacking it needs more memory than this iPad can give.";
        case MSBD_ARCH_READ: return "It can’t be read.";
        case MSBD_ARCH_WRITE: return "The items can’t be written there.";
        case MSBD_ARCH_UNSAFE: return "Everything in it would be written outside its own folder. Nothing was unpacked.";
        case MSBD_ARCH_KIND: return "It is packed in a way Finder can’t read.";
        case MSBD_ARCH_EMPTY: return "There is nothing in it.";
        case MSBD_ARCH_LARGE: return "The drive can’t store files larger than 4 GB, and the archive has one in it.";
        case MSBD_ARCH_LONG: return "It has more items than can be listed here. Expand it to see them.";
        case MSBD_ARCH_GONE: return "Reading it stopped without a reason. The archive may be damaged. Nothing was left behind.";
        case MSBD_ARCH_CLOUD: return "Something in it is still in iCloud and not on this iPad. Download it first, then compress it again.";
        case MSBD_ARCH_NOHELPER: return "MacStatusBar&Dock’s helper isn’t running. Try again in a moment; if it keeps happening, reinstall MacStatusBar&Dock.";
        default: return "";
    }
}
