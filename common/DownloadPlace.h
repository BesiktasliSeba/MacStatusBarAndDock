// DownloadPlace.h -- Save Downloads To (F64): Settings > Dock > Downloads, "Downloads / Desktop / Ask for Each Download", as Safari's on a Mac.
// Foundation and libc only: the app side (appbridge/DownloadPlaceBridge.m in Safari, our web apps and Reynard), SpringBoard's side
// (statusbar/MSBDDownloadPlace.m) and the Mac test (tools/test-downloadplace.sh) run this very code.
//
// How a file gets there. The app downloads as it always does, into its own Downloads. When a download starts, the app side notes where it should go: a
// record <app's container>/Library/Caches/msbd-saveto/<download's id>.plist. Only when the app itself says the file is complete does the record get
// the file's path, and SpringBoard is told (kMSBDSaveToReady). SpringBoard, which may write to On My iPad, moves the file with Finder's own rules and
// deletes the record. So:
//   - a download without a record is never touched: everything that was there before, and everything that started while the row said Downloads;
//   - whatever goes wrong before the move (no room, a folder that can't be written to, no SpringBoard, a purged cache), the file is in Downloads;
//   - a record that is ready waits on disk: a respring in the middle is finished by the next SpringBoard, an app closed in the middle by its next start.
// SpringBoard has no access to iCloud Drive, where Safari's Downloads usually is. There Safari moves its own file: SpringBoard looks at the target folder
// with Finder's rules and puts a sandbox extension for that one folder into the record (grant, dir); Safari uses it for this one move, gives it back and
// says how it went (done, why). A folder chosen with Other... comes with its own access (mark): the app moves the file there itself. A new name in
// Downloads itself needs no move at all: Safari's download gets it before it starts (MSBDSaveToNameFirst).
// The setting reaches the apps as the state of a Darwin name (kMSBDSaveToMode), which SpringBoard sets: without it (the tweak off, removed, Safe
// Mode) the state is 0 and every download stays in Downloads. SpringBoard goes by the setting itself: while the row says Downloads it moves nothing and
// gives no access, whatever a record says; the record of a finished download goes then, so nothing is caught up later.
// What an app writes is a wish, and the names in it are the app's: the folders are held open by SpringBoard and judged by where they are (Finder's
// DMFinderPlaceDownload), the records' own folder too (DPNotes).
#ifndef MSBD_DOWNLOAD_PLACE_H
#define MSBD_DOWNLOAD_PLACE_H
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <sys/stat.h>
#include <string.h>
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <unistd.h>

#define kMSBDSaveToPrefKey      "saveDownloadsTo"                               // com.besiktasliseba.dockmagnification
#define kMSBDSaveToMode         "com.besiktasliseba.msbd.saveto.mode"
#define kMSBDSaveToReady        "com.besiktasliseba.msbd.saveto.ready"
#define kMSBDSaveToGrant        "com.besiktasliseba.msbd.saveto.grant"          // (to the apps: a record got its folder's extension)
#define kMSBDSaveToRecordFolder @"Library/Caches/msbd-saveto"
#define kMSBDSaveToKeepDays     30                                              // a record whose download never ended is thrown away after that

enum { MSBDSaveToDownloads = 0, MSBDSaveToDesktop = 2, MSBDSaveToAsk = 3 };     // (the state's values; 1 was never used, anything else is Downloads)

// Where one download goes. `folder` only for kMSBDSaveToFolder: any folder, chosen in the sheet.
#define kMSBDSaveToInDownloads @"downloads"
#define kMSBDSaveToInDesktop   @"desktop"
#define kMSBDSaveToInDocuments @"documents"
#define kMSBDSaveToFolder      @"folder"

static inline int MSBDSaveToModeFromPref(id v) {
    if (![v isKindOfClass:[NSString class]]) return MSBDSaveToDownloads;
    return [v isEqualToString:@"desktop"] ? MSBDSaveToDesktop : [v isEqualToString:@"ask"] ? MSBDSaveToAsk : MSBDSaveToDownloads;
}
static inline int MSBDSaveToModeFromState(uint64_t s) { return s == MSBDSaveToDesktop || s == MSBDSaveToAsk ? (int)s : MSBDSaveToDownloads; }

// ---- which apps ------------------------------------------------------------------------------------------------------------------------------------
enum { MSBDSaveToNoApp = 0, MSBDSaveToSafari = 1, MSBDSaveToGecko = 2 };        // (Gecko: our web apps and Reynard, whose downloads are the same code)
// (Safari View Service, the browser inside other apps, is not one of them: its downloads stay in Downloads.)
static inline int MSBDSaveToAppKind(const char *bid) {
    if (!bid) return MSBDSaveToNoApp;
    if (!strcmp(bid, "com.apple.mobilesafari")) return MSBDSaveToSafari;
    if (!strcmp(bid, "com.minh-ton.Reynard")) return MSBDSaveToGecko;
    static const char pre[] = "local.webapp.";   // (common/WebAppsRule.h MSBDWebAppIsID: 16 hex digits after it; their helpers have none of this)
    if (strncmp(bid, pre, sizeof pre - 1)) return MSBDSaveToNoApp;
    const char *h = bid + sizeof pre - 1;
    return strlen(h) == 16 && strspn(h, "0123456789abcdef") == 16 ? MSBDSaveToGecko : MSBDSaveToNoApp;
}

// ---- names -----------------------------------------------------------------------------------------------------------------------------------------
// A download's id as a file name: a UUID in both apps. Anything else gets no record.
static inline BOOL MSBDSaveToIDOK(NSString *ident) {
    return [ident isKindOfClass:[NSString class]] && ident.length == 36 && [[NSUUID alloc] initWithUUIDString:ident] != nil;
}
// The name typed into the sheet, made one a file can have: no slash, no leading dot (it would be hidden), not empty, at most 255 bytes, and with the
// download's own extension when the typed name has none (a Mac keeps it too). nil: nothing to rename.
static inline NSString *MSBDSaveToName(NSString *typed, NSString *own) {
    if (![typed isKindOfClass:[NSString class]] || !own.length) return nil;
    NSString *n = [typed stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    n = [[n componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/\n\r"]] componentsJoinedByString:@"-"];
    n = [[n componentsSeparatedByCharactersInSet:[NSCharacterSet controlCharacterSet]] componentsJoinedByString:@""];
    while ([n hasPrefix:@"."]) n = [n substringFromIndex:1];
    if (!n.length) return nil;
    NSString *ext = own.pathExtension;
    if (ext.length && !n.pathExtension.length) n = [[n hasSuffix:@"."] ? [n substringToIndex:n.length - 1] : n stringByAppendingPathExtension:ext];
    if (!n.length) return nil;
    NSString *e = n.pathExtension, *b = n.stringByDeletingPathExtension;
    while (b.length > 1 && strlen(n.fileSystemRepresentation) > 240) {   // (room for " 2" and more; cut at whole characters)
        b = [b substringToIndex:[b rangeOfComposedCharacterSequenceAtIndex:b.length - 1].location];
        n = e.length ? [b stringByAppendingPathExtension:e] : b;
    }
    return !n.length || [n isEqualToString:own] ? nil : n;
}

// ---- the record ------------------------------------------------------------------------------------------------------------------------------------
// @{ v: 1, id, to: one of the places above, folder: (a path), name: (a new name), asked: (the name the user was shown), at: when it was noted,
//    file: (its path, only once complete), bytes: its size,
//    mark: (a bookmark of the chosen folder; empty: the download's own folder, a new name only), tried: (the app could not use it), grant, dir: (SpringBoard's extension and its folder),
//    done: (where the app put it) or why: (why it could not) }
static inline NSDictionary *MSBDSaveToRecord(NSString *ident, NSString *to, NSString *folder, NSString *name, double now) {
    if (!MSBDSaveToIDOK(ident)) return nil;
    BOOL any = [to isEqualToString:kMSBDSaveToFolder];
    if (any ? ![folder isKindOfClass:[NSString class]] || !folder.isAbsolutePath
            : ![@[kMSBDSaveToInDownloads, kMSBDSaveToInDesktop, kMSBDSaveToInDocuments] containsObject:to ?: @""]) return nil;
    if ([to isEqualToString:kMSBDSaveToInDownloads] && !name.length) return nil;   // (where it goes anyway, under its own name: nothing to do)
    NSMutableDictionary *r = [@{ @"v": @1, @"id": ident, @"to": to, @"at": @(now) } mutableCopy];
    if (any) r[@"folder"] = folder;
    if (name.length) r[@"name"] = name;
    return r;
}
static inline NSString *MSBDSaveToRecordPath(NSString *container, NSString *ident) {
    if (!container.length || !MSBDSaveToIDOK(ident)) return nil;
    return [[container stringByAppendingPathComponent:kMSBDSaveToRecordFolder] stringByAppendingPathComponent:[ident stringByAppendingPathExtension:@"plist"]];
}
#define kMSBDSaveToRecordMax 65536
static inline NSDictionary *MSBDSaveToRecordOf(NSData *d, NSString *ident) {   // (nil: not a record of ours)
    NSDictionary *r = d.length && d.length <= kMSBDSaveToRecordMax ? [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil] : nil;
    if (![r isKindOfClass:[NSDictionary class]] || ![r[@"v"] isEqual:@1] || ![r[@"id"] isEqual:ident] || !MSBDSaveToIDOK(ident)) return nil;
    if (r[@"mark"] && ![r[@"mark"] isKindOfClass:[NSData class]]) return nil;
    if (r[@"bytes"] && ![r[@"bytes"] isKindOfClass:[NSNumber class]]) return nil;
    for (NSString *k in @[@"to", @"folder", @"name", @"asked", @"file", @"grant", @"dir", @"done", @"why"]) if (r[k] && ![r[k] isKindOfClass:[NSString class]]) return nil;
    return [r[@"at"] isKindOfClass:[NSNumber class]] ? r : nil;
}
static inline NSDictionary *MSBDSaveToRecordRead(NSString *path) {   // (the app's side. nil: none)
    struct stat st;
    if (!path.length || lstat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > kMSBDSaveToRecordMax) return nil;
    return MSBDSaveToRecordOf([NSData dataWithContentsOfFile:path], path.lastPathComponent.stringByDeletingPathExtension);
}
static inline BOOL MSBDSaveToRecordWrite(NSString *container, NSDictionary *r) {
    NSString *p = r ? MSBDSaveToRecordPath(container, r[@"id"]) : nil;
    if (!p) return NO;
    [[NSFileManager defaultManager] createDirectoryAtPath:p.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:r format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    return [d writeToFile:p options:NSDataWritingAtomic error:nil];
}
static inline NSArray<NSString *> *MSBDSaveToRecordPaths(NSString *container) {
    NSString *dir = [container stringByAppendingPathComponent:kMSBDSaveToRecordFolder];
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil])
        if ([n.pathExtension isEqualToString:@"plist"] && MSBDSaveToIDOK(n.stringByDeletingPathExtension)) [out addObject:[dir stringByAppendingPathComponent:n]];
    return [out sortedArrayUsingSelector:@selector(compare:)];
}
// The app's side, the file is complete: the path goes into its record. NO when there is no record (the download is left alone) or it was ready before.
static inline BOOL MSBDSaveToRecordComplete(NSString *container, NSString *ident, NSString *file) {
    NSDictionary *r = MSBDSaveToRecordRead(MSBDSaveToRecordPath(container, ident));
    if (!r || r[@"file"] || !file.isAbsolutePath) return NO;
    NSMutableDictionary *m = [r mutableCopy];
    m[@"file"] = file;
    return MSBDSaveToRecordWrite(container, m);
}
// More of the story into a record that is there. NO: there is none (it was dropped meanwhile).
static inline BOOL MSBDSaveToRecordAdd(NSString *container, NSString *ident, NSDictionary *more) {
    NSDictionary *r = MSBDSaveToRecordRead(MSBDSaveToRecordPath(container, ident));
    if (!r) return NO;
    NSMutableDictionary *m = [r mutableCopy];
    [m addEntriesFromDictionary:more];
    return MSBDSaveToRecordWrite(container, m);
}
static inline void MSBDSaveToRecordDrop(NSString *container, NSString *ident) {
    NSString *p = MSBDSaveToRecordPath(container, ident);
    if (p) unlink(p.fileSystemRepresentation);
}
static inline BOOL MSBDSaveToRecordOld(NSDictionary *r, double now) {
    double age = now - [r[@"at"] doubleValue];
    return !r[@"file"] && (age > kMSBDSaveToKeepDays * 86400.0 || age < -86400.0);
}

// ---- SpringBoard's side: may this record's file be moved? -------------------------------------------------------------------------------------------
enum { MSBDSaveToMove = 0, MSBDSaveToWait, MSBDSaveToGone, MSBDSaveToRefused, MSBDSaveToNoAccess, MSBDSaveToTold };
static inline NSString *MSBDSaveToRealFolder(NSString *file) {   // (the folder of the file with every link resolved; "/private/var" and "/var" are one)
    char b[PATH_MAX];
    if (!realpath(file.stringByDeletingLastPathComponent.fileSystemRepresentation, b)) return nil;
    return [[NSFileManager defaultManager] stringWithFileSystemRepresentation:b length:strlen(b)];
}
// Wait: not complete yet. Gone: the file is no longer there (moved or deleted meanwhile): the record is dropped. Refused: not a file this app downloaded:
//  - a web app or Reynard: a plain file directly in the app's own Documents/Downloads (its container is all it can write to);
//  - Safari: a plain file or a folder outside Safari's own container (its Downloads folder is wherever Settings > Safari > Downloads says); whether it is
//    one of the user's places is Finder's rule, asked by the caller.
// No access: Safari's own file where SpringBoard may not look (iCloud Drive): Safari moves it. Told: the app has moved it, or says why not.
static inline BOOL MSBDSaveToSafariFileReady(NSString *path, NSString *container);
static inline int MSBDSaveToCheck(NSDictionary *r, int kind, NSString *container) {
    NSString *file = r[@"file"];
    if (!file) return MSBDSaveToWait;
    if (r[@"done"] || r[@"why"]) return MSBDSaveToTold;
    if (!file.isAbsolutePath || !container.length) return MSBDSaveToRefused;
    if (r[@"mark"] && !r[@"tried"]) return MSBDSaveToWait;   // (the app is moving it, or will at its next start)
    struct stat st;
    if (lstat(file.fileSystemRepresentation, &st) != 0) {
        if (errno == ENOENT || errno == ENOTDIR) return MSBDSaveToGone;
        if (kind != MSBDSaveToSafari || (errno != EPERM && errno != EACCES)) return MSBDSaveToWait;
        return MSBDSaveToSafariFileReady(file, container) ? MSBDSaveToNoAccess : MSBDSaveToRefused;
    }
    NSString *dir = MSBDSaveToRealFolder(file), *home = MSBDSaveToRealFolder([container stringByAppendingPathComponent:@"x"]);
    if (home && !dir && kind == MSBDSaveToSafari && MSBDSaveToSafariFileReady(file, container)) return MSBDSaveToNoAccess;   // (a folder above it can't be read)
    if (!dir || !home) return MSBDSaveToWait;
    if (kind == MSBDSaveToGecko) return S_ISREG(st.st_mode) && [dir isEqualToString:[home stringByAppendingPathComponent:@"Documents/Downloads"]] ? MSBDSaveToMove : MSBDSaveToRefused;
    if (kind == MSBDSaveToSafari) return (S_ISREG(st.st_mode) || S_ISDIR(st.st_mode)) && ![[dir stringByAppendingString:@"/"] hasPrefix:[home stringByAppendingString:@"/"]] ? MSBDSaveToMove : MSBDSaveToRefused;
    return MSBDSaveToRefused;
}
// A copy to another volume (a USB drive) is written under this name first and gets its own only when it is whole: a respring in the middle leaves the
// download in Downloads and one half file of this record's name, which the next try deletes. It starts with a dot: no folder shows it.
static inline NSString *MSBDSaveToPartName(NSString *ident) { return [NSString stringWithFormat:@".msbd-%@.part", ident]; }

// ---- the web apps' and Reynard's own list of downloads (Library/Application Support/AppData/DownloadStore, JSON) ------------------------------------
#define kMSBDSaveToGeckoList   @"Library/Application Support/AppData/DownloadStore"
#define kMSBDSaveToGeckoFolder @"Documents/Downloads"
#define kMSBDSaveToGeckoNote   @"DownloadStore.DidChange"
// id -> @{ state: active / paused / completed / failed / cancelled, name, path (its name in the folder) }; nil when it can't be read (nothing is decided then).
static inline NSDictionary<NSString *, NSDictionary *> *MSBDSaveToGeckoRead(NSData *json) {
    id a = json.length && json.length < (8 << 20) ? [NSJSONSerialization JSONObjectWithData:json options:0 error:nil] : nil;
    if (![a isKindOfClass:[NSArray class]]) return nil;
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSDictionary *e in a) {
        if (![e isKindOfClass:[NSDictionary class]]) continue;
        NSString *ident = e[@"id"], *rel = e[@"relativePath"], *name = e[@"fileName"], *state = e[@"state"];
        if (!MSBDSaveToIDOK(ident) || ![rel isKindOfClass:[NSString class]] || !rel.length || [rel containsString:@"/"] || [rel hasPrefix:@".."]) continue;
        out[ident] = @{ @"state": [state isKindOfClass:[NSString class]] ? state : @"completed", @"path": rel, @"name": [name isKindOfClass:[NSString class]] ? name : rel };
    }
    return out;
}
// Is `name` the file `asked` was, also when the app gave it a number because the name was taken ("a.zip" -> "a 2.zip")?
static inline BOOL MSBDSaveToSameName(NSString *asked, NSString *name) {
    if (!asked.length || !name.length) return NO;
    if ([asked isEqualToString:name]) return YES;
    NSString *b = asked.stringByDeletingPathExtension, *n = name.stringByDeletingPathExtension;
    if (![asked.pathExtension isEqualToString:name.pathExtension] || ![n hasPrefix:[b stringByAppendingString:@" "]]) return NO;
    NSString *num = [n substringFromIndex:b.length + 1];
    return num.length && num.length < 6 && [num rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location == NSNotFound;
}
// The name in its new place: the one typed into the sheet, else the one the user was shown when only the app's own Downloads made it "a 2.zip" (Finder
// gives it a number in the new folder if one is needed there). nil: the name it has.
static inline NSDictionary *MSBDSaveToWithAsked(NSDictionary *r, NSString *asked) {
    if (!r || !asked.length || [r[@"to"] isEqual:kMSBDSaveToInDownloads]) return r;
    NSMutableDictionary *m = [r mutableCopy];
    m[@"asked"] = asked;
    return m;
}
static inline NSString *MSBDSaveToFinalName(NSDictionary *r, NSString *own) {
    NSString *n = MSBDSaveToName(r[@"name"], own);
    return n || [r[@"name"] length] || !MSBDSaveToSameName(r[@"asked"], own) ? n : MSBDSaveToName(r[@"asked"], own);
}
// Safari, a new name in its own Downloads: the name goes into the download before Safari makes the file (_SFDownload keeps the name it chose in one field and
// builds the path from it, free number included). Only when that field is there, is a string and holds the very name Safari shows; a name that Safari does
// not show afterwards is taken back. NO: nothing was changed.
static inline BOOL MSBDSaveToNameFirst(id dl, NSString *own, NSString *typed) {
    NSString *name = MSBDSaveToName(typed, own);
    Ivar v = dl && name ? class_getInstanceVariable(object_getClass(dl), "_suggestedFilename") : NULL;
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    if (!type || strcmp(type, "@\"NSString\"")) return NO;
    id was = object_getIvar(dl, v);
    if (![was isKindOfClass:[NSString class]] || ![was isEqual:own]) return NO;
    object_setIvarWithStrongDefault(dl, v, name);
    if ([[dl valueForKey:@"filename"] isEqual:name]) return YES;
    object_setIvarWithStrongDefault(dl, v, was);
    return NO;
}
// The name in the app's own question ("Do you want to download "%@"?"), read with that sentence in the app's language. nil: another alert.
static inline NSString *MSBDSaveToAskedName(NSString *title, NSString *format) {
    NSRange at = format.length ? [format rangeOfString:@"%@"] : NSMakeRange(NSNotFound, 0);
    if (at.location == NSNotFound || !title.length) return nil;
    NSString *a = [format substringToIndex:at.location], *b = [format substringFromIndex:NSMaxRange(at)];
    if (title.length <= a.length + b.length || a.length + b.length < 4 || ![title hasPrefix:a] || ![title hasSuffix:b]) return nil;
    return [title substringWithRange:NSMakeRange(a.length, title.length - a.length - b.length)];
}

// Safari's file is complete when Safari itself has a place for it that is no longer inside its own container (17.5.1: completedFileURL is nil until the
// download's state is "finished", and points into the container until the file was brought into Downloads). The words of the paths only: Safari's sandbox
// may not look at the folders above a file it was given, so nothing is resolved here; SpringBoard resolves it before it moves anything.
static inline NSString *MSBDSaveToPlain(NSString *p) { return [p hasPrefix:@"/private/var/"] ? [p substringFromIndex:8] : p; }
static inline BOOL MSBDSaveToSafariFileReady(NSString *path, NSString *container) {
    if (!path.isAbsolutePath || !container.isAbsolutePath || [path.pathExtension isEqualToString:@"download"] || [path.pathComponents containsObject:@".."]) return NO;
    return ![MSBDSaveToPlain(path) hasPrefix:[MSBDSaveToPlain(container) stringByAppendingString:@"/"]];
}

// ---- the sheet's places ----------------------------------------------------------------------------------------------------------------------------
// The last folders chosen with Other..., newest first, each once, five at most: @[ @{ p: path, n: name } ].
// m: a bookmark, the app's own access to that folder.
static inline NSArray<NSDictionary *> *MSBDSaveToRecentsWith(id stored, NSString *path, NSString *name, NSData *mark) {
    NSMutableArray *out = [NSMutableArray array];
    if (path.isAbsolutePath && name.length) [out addObject:mark.length ? @{ @"p": path, @"n": name, @"m": mark } : @{ @"p": path, @"n": name }];
    if ([stored isKindOfClass:[NSArray class]]) for (NSDictionary *d in stored) {
        if (![d isKindOfClass:[NSDictionary class]] || ![d[@"p"] isKindOfClass:[NSString class]] || ![d[@"n"] isKindOfClass:[NSString class]] || ![d[@"p"] isAbsolutePath]) continue;
        if (![[out valueForKey:@"p"] containsObject:d[@"p"]] && out.count < 5)
            [out addObject:[d[@"m"] isKindOfClass:[NSData class]] ? @{ @"p": d[@"p"], @"n": d[@"n"], @"m": d[@"m"] } : @{ @"p": d[@"p"], @"n": d[@"n"] }];
    }
    return out;
}
static inline NSArray<NSDictionary *> *MSBDSaveToRecents(id stored, NSString *path, NSString *name) { return MSBDSaveToRecentsWith(stored, path, name, nil); }
#endif
