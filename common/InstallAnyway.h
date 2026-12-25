// InstallAnyway.h -- Finder's Install Anyway (1.9.4): what Finder (SpringBoard), Settings' switch and the root helper (macsettings/sshtoggled) share.
// Foundation and libc only, so the Mac test (tools/test-installanyway.sh) runs this very code.
//
// Finder asks, the root helper does: the request goes into its place (Asked.h) and is taken away at once, the answer into a root-owned file, as a
// drive's eject (common/DriveEject.h, whose ids and answer lines these are). Two requests: "permit" (one app and version, for the install that
// follows), "done" (that install has ended: the permit goes). Settings' switch off takes the part out of installd again.
#pragma once
#import "DriveEject.h"
#include "InstallAnywayMark.h"
#include "InstallAnywayOffer.h"   // (whether this build offers it at all)

#define kMSBDInstallRequestKey  "installAnywayRequest"                              // @{id, op, app, version, at}; the key: up to 1.9.5
#define kMSBDInstallRequestName "com.besiktasliseba.msbd.installanyway.request"
#define kMSBDInstallAnswerName  "com.besiktasliseba.msbd.installanyway.answered"
#define kMSBDInstallAnswerFile  "/var/jb/var/lib/sshtoggled-engines/install-anyway-answer"
#define kMSBDInstallSwitchKey   "finderInstallAnyway"                               // (Settings > Finder, on unless set; in the status bar's settings)
#define kMSBDInstallSwitchNote  "com.besiktasliseba.macstatusbar.finder.pref"
#define kMSBDInstallPart        "MacInstallAnyway"
static const double kMSBDInstallIdleWait = 60.0;   // the helper waits this long for an install under way before it starts installd again
static const double kMSBDInstallUpWait = 15.0;     // ... and this long for the part to say it is up
static const double kMSBDInstallWait = 95.0;       // Finder waits this long for the answer (longer than both)

// What the helper accepts: exactly an id, "permit" or "done", the app's id and version (plain characters, one line) and when it was asked.
static inline BOOL MSBDInstallRequestFrom(id plist, NSTimeInterval now, NSString **rid, NSString **op, NSString **app, NSString **version, NSString **why) {
    *rid = *op = *app = *version = *why = nil;
    if (![plist isKindOfClass:[NSDictionary class]] || !MSBDEjectIsRequestID(((NSDictionary *)plist)[@"id"])) return NO;
    NSDictionary *d = plist; id o = d[@"op"], a = d[@"app"], v = d[@"version"], at = d[@"at"];
    *rid = d[@"id"];
    *why = @"that isn't a request Finder makes";
    if (d.count != 5 || ![at isKindOfClass:[NSNumber class]]) return NO;
    for (id s in @[o ?: @0, a ?: @0, v ?: @0]) if (![s isKindOfClass:[NSString class]]) return NO;
    if (!([o isEqualToString:@"permit"] || [o isEqualToString:@"done"]) || !MSBDIAPlain([a UTF8String], 255) || !MSBDIAPlain([v UTF8String], 64)) return NO;
    if ([a rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-_"] invertedSet]].location != NSNotFound) return NO;
    double age = now - [at doubleValue];
    if (!isfinite(age) || age < -5.0 || age > kMSBDInstallWait) { *why = @"the request is too old -- try again"; return NO; }
    *op = o; *app = a; *version = v; *why = nil;
    return YES;
}
// The helper's answer in a person's words; nil for "ok".
static inline NSString *MSBDInstallAnywayMessage(NSString *line) {
    if ([line hasPrefix:@"ok"]) return nil;
    if ([line hasPrefix:@"busy"]) return @"iPadOS is installing another app. Try again when it is done.";
    if ([line hasPrefix:@"off"]) return @"Install Anyway didn't start properly last time, so it stays off and other apps install as usual. To try once more, turn Install Anyway off and on again in Settings > Desktop.";
    if ([line hasSuffix:@MSBDAskedOldLine]) return @MSBDAskedOldLine;   // (an update, and this Finder is of the version before)
    if ([line isEqualToString:@MSBDAskedNotPut]) return [line substringFromIndex:7];
    if ([line hasPrefix:@"error: no helper"]) return @"MacStatusBar&Dock's helper isn't running. Try again in a moment; if it keeps happening, reinstall MacStatusBar&Dock.";
    return @"Install Anyway doesn't work on this iPad. Nothing was changed.";
}

// ---- the part's files (the folders are arguments: the Mac test has its own) -----------------------------------------------------------------------
static inline BOOL MSBDInstallPlainFile(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode); }
static inline NSString *MSBDInstallFile(NSString *dir, NSString *ext) { return [dir stringByAppendingPathComponent:[@kMSBDInstallPart stringByAppendingString:ext]]; }
static inline BOOL MSBDInstallPartInPlace(NSString *tweaks) { return MSBDInstallPlainFile(MSBDInstallFile(tweaks, @".dylib")); }
// In place and the very one this package carries.
static inline BOOL MSBDInstallPartCurrent(NSString *package, NSString *tweaks) {
    for (NSString *ext in @[@".plist", @".dylib"]) {
        NSData *have = [NSData dataWithContentsOfFile:MSBDInstallFile(tweaks, ext)], *want = [NSData dataWithContentsOfFile:MSBDInstallFile(package, ext)];
        if (!have || !want || ![have isEqualToData:want]) return NO;
    }
    return YES;
}
// Copied in: the filter first, so the part is never there without it (a part without its filter would be loaded everywhere). Each through a new file
// and a rename: a part in use keeps its old one.
static inline BOOL MSBDInstallPartPut(NSString *package, NSString *tweaks) {
    for (NSString *ext in @[@".plist", @".dylib"]) {
        NSData *d = MSBDInstallPlainFile(MSBDInstallFile(package, ext)) ? [NSData dataWithContentsOfFile:MSBDInstallFile(package, ext)] : nil;
        NSString *to = MSBDInstallFile(tweaks, ext), *tmp = [tweaks stringByAppendingPathComponent:[NSString stringWithFormat:@".%s%@.new", kMSBDInstallPart, ext]];
        struct stat st;
        if (!d.length || (lstat(to.fileSystemRepresentation, &st) == 0 && !S_ISREG(st.st_mode))) return NO;
        unlink(tmp.fileSystemRepresentation);
        int fd = open(tmp.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0755);
        if (fd < 0) return NO;
        size_t done = 0; while (done < d.length) { ssize_t n = write(fd, (const char *)d.bytes + done, d.length - done); if (n <= 0) break; done += (size_t)n; }
        BOOL ok = done == d.length && fchmod(fd, [ext isEqualToString:@".dylib"] ? 0755 : 0644) == 0;
        close(fd);
        if (!ok || rename(tmp.fileSystemRepresentation, to.fileSystemRepresentation) != 0) { unlink(tmp.fileSystemRepresentation); return NO; }
    }
    return YES;
}
// Taken out: the part before its filter, for the same reason; a name iCleaner Pro gave it too. Exactly these names.
static inline void MSBDInstallPartRemove(NSString *tweaks) {
    for (NSString *ext in @[@".dylib", @".disabled", @".plist"]) if (MSBDInstallPlainFile(MSBDInstallFile(tweaks, ext))) unlink(MSBDInstallFile(tweaks, ext).fileSystemRepresentation);
}
static inline void MSBDInstallMarksRemove(const char *const *dirs, int count) { char p[PATH_MAX]; for (int i = 0; i < count; i++) if (MSBDIAMarkPath(dirs[i], p, sizeof p)) unlink(p); }
