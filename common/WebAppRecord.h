// WebAppRecord.h -- Web Apps (1.9.0, F9; webapps-build-plan.md WA0): the record of the web apps on this iPad and the request / answer between
// Settings (or the menu bar's Add to Dock) and the root tool, in DriveEject.h's pattern. Foundation and libc only, so the Mac test
// (tools/test-webapprecord.sh) runs this very code. Inert in WA0: nothing includes it yet (WA3 does).
//
//  - The record: kMSBDWebAppRecordFile, root's file in root's folder (only the tool writes it, and writes it BEFORE it registers an app, so an
//    app on the iPad that is not in the record is never ours). A property list: { version: 1, apps: [ entry ... ], retired: [ id ... ] }.
//    An entry: id, path (exactly MSBDWebAppPathForID(id): one place per id), name, engine ("gecko" | "webkit"), startURL (MSBDWebAppStartURL's
//    form), scope (MSBDWebAppScopeEntryValid entries; the start address inside them), created (seconds since 1970), an optional skin pack
//    { id, version } and (WA3, review 270 R1) engineSource: where our engine copy the app's Frameworks link names came from -- "own" (our
//    download, common/WebEngine.h) or "reynard" (copied from an installed Reynard of the pinned version). No other keys. retired: every id ever
//    deleted, never given again (FrontBoard keeps a deleted app's row).
//    WA4 (L3b / L4) adds two optional per-app settings, written only by the tool's `set` verb and copied into the app's Info.plist SiteMode
//    dictionary (the fork reads them there): keepRunning (YES only; absent = off: the app may be unloaded while hidden, MSBDWebAppUnload.h)
//    and blockTrackers ("strict" | "off"; absent = "standard", Gecko's own default, ON for every web app).
//  - Who is a web app: an id AND a path that match ONE entry exactly (no prefix, no case folding, no "/private" spelling, no trailing slash);
//    on disk, the bundle is a real folder (lstat: not a link) whose real path is the folder's real path + "/<id>.app" (/var/jb itself is a link
//    on rootless jailbreaks, so the folder is resolved once and the bundle compared under it).
//  - Reading: O_NOFOLLOW, a regular file owned by the expected user (root on the iPad), not writable by group or others, at most 256 KB, every
//    entry checked; one bad entry refuses the whole record (nil + why), never a half-read list.
//  - The request: Settings puts it into its place (Asked.h, kMSBDAskWebApp: id, verb, at, args) and posts kMSBDWebAppRequestName; the
//    root helper reads it, takes it away at once, accepts only what MSBDWebAppRequestFrom does, runs the tool, writes the answer (the
//    request's id + one line) into root's answer file OF THAT REQUEST (MSBDWebAppAnswerPath: 314, review 311 S5 -- one file for all let a second
//    request's answer replace the first one's before Settings read it) and posts kMSBDWebAppAnswerName (DriveEject.h's answer format).
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <math.h>
#include "WebAppsRule.h"

#define kMSBDWebAppRecordFile   "/var/jb/var/lib/macstatusbaranddock/webapps.plist"
#define kMSBDWebAppRequestKey   "webAppRequest"                             // (up to 1.9.5, in kMSBDEjectDomain's preferences)
#define kMSBDWebAppRequestName  "com.besiktasliseba.msbd.webapp.request"
#define kMSBDWebAppAnswerName   "com.besiktasliseba.msbd.webapp.answered"
#define kMSBDWebAppAnswerFile   "/var/jb/var/lib/sshtoggled-engines/webapp-answer"   // (1.9.0's one answer file: only deleted now)
#define kMSBDWebAppAnswerDir    "/var/jb/var/lib/sshtoggled-engines"
#define kMSBDWebAppAnswerPrefix "webapp-answer-"                            // + the request's id: one answer file per request (314)
static const double kMSBDWebAppAnswerLife = 600.0;                          // (an answer file older than this is deleted by the next writer)
#define kMSBDWebAppIconInbox    "/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapp-icons"
#define kMSBDWebAppOwnKey       "MSBDWebApp"                                // (a web app's Info.plist: our own dictionary, { template, notifications })
#define kMSBDWebAppNotifyKey    "notifications"
static const NSUInteger kMSBDWebAppRecordMaxApps = 64;
static const off_t kMSBDWebAppRecordMaxBytes = 256 * 1024;
// A request is good this long when the root helper reads it (its age, not its work: the first add downloads the engine, 114 MB, which can take
// minutes on a slow link; Settings follows that through the engine's state file, common/WebEngine.h, and waits for the answer while the state
// says the work is under way).
static const double kMSBDWebAppRequestLife = 120.0;

// ---- paths ----------------------------------------------------------------------------------------------------------------------------------
// The kernel's spelling of a path we compare: "/private/var" is "/var", no trailing slash. Nothing else is changed (no "." or ".." resolved:
// a path with them never matches).
static inline NSString *MSBDWebAppPathNorm(NSString *p) {
    if (![p isKindOfClass:[NSString class]] || !p.length) return nil;
    NSString *s = p;
    if ([s isEqualToString:@"/private/var"] || [s hasPrefix:@"/private/var/"]) s = [s substringFromIndex:8];
    while (s.length > 1 && [s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    return s;
}

// ---- one entry ------------------------------------------------------------------------------------------------------------------------------
static inline BOOL MSBDWebAppNameValid(id n) {
    if (![n isKindOfClass:[NSString class]]) return NO;
    NSString *s = n;
    if (!s.length || s.length > 64 || [s rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return NO;
    if ([s rangeOfCharacterFromSet:[NSCharacterSet newlineCharacterSet]].location != NSNotFound) return NO;
    return [[s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] length] > 0;
}
static inline BOOL MSBDWebAppPackIDValid(id p) {
    if (![p isKindOfClass:[NSString class]] || ![p length] || [p length] > 64) return NO;
    for (NSUInteger i = 0; i < [p length]; i++) { unichar c = [p characterAtIndex:i]; if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-')) return NO; }
    return YES;
}
// One entry of the record, checked. NO and *why: what is wrong.
static inline BOOL MSBDWebAppEntryValid(id e, NSString **why) {
#define MSBD_WR_NO(text) do { if (why) *why = text; return NO; } while (0)
    if (![e isKindOfClass:[NSDictionary class]]) MSBD_WR_NO(@"an entry is not a dictionary");
    NSDictionary *d = e;
    NSSet *known = [NSSet setWithArray:@[@"id", @"path", @"name", @"engine", @"engineSource", @"startURL", @"scope", @"created", @"pack", @"keepRunning", @"blockTrackers"]];
    for (id k in d) if (![known containsObject:k]) MSBD_WR_NO(@"an entry has a key the tool never writes");
    if (!MSBDWebAppIsID(d[@"id"])) MSBD_WR_NO(@"an entry's id is not a web app id");
    if (![d[@"path"] isKindOfClass:[NSString class]] || ![d[@"path"] isEqualToString:MSBDWebAppPathForID(d[@"id"])]) MSBD_WR_NO(@"an entry's path is not its id's one place");
    if (!MSBDWebAppNameValid(d[@"name"])) MSBD_WR_NO(@"an entry's name is empty, too long or has control characters");
    if (![d[@"engine"] isKindOfClass:[NSString class]] || !([d[@"engine"] isEqualToString:@"gecko"] || [d[@"engine"] isEqualToString:@"webkit"])) MSBD_WR_NO(@"an entry's engine is not gecko or webkit");
    id src = d[@"engineSource"];
    if (src && !([src isEqual:@"own"] || [src isEqual:@"reynard"])) MSBD_WR_NO(@"an entry's engine source is not own or reynard");
    BOOL up = NO;
    NSString *start = MSBDWebAppStartURL(d[@"startURL"], &up, NULL);
    if (!start || up || ![start isEqualToString:d[@"startURL"]]) MSBD_WR_NO(@"an entry's start address is not in the tool's form");
    NSArray *scope = d[@"scope"];
    if (![scope isKindOfClass:[NSArray class]] || !scope.count || scope.count > 16) MSBD_WR_NO(@"an entry's scope is missing");
    for (id s in scope) if (!MSBDWebAppScopeEntryValid(s)) MSBD_WR_NO(@"an entry's scope has an entry the tool never writes");
    if (!MSBDWebAppScopeContains(scope, start)) MSBD_WR_NO(@"an entry's start address is outside its scope");
    id created = d[@"created"];
    if (![created isKindOfClass:[NSNumber class]] || !isfinite([created doubleValue]) || [created doubleValue] < 0) MSBD_WR_NO(@"an entry's creation time is missing");
    id keep = d[@"keepRunning"], trackers = d[@"blockTrackers"];
    if (keep && ![keep isEqual:@YES]) MSBD_WR_NO(@"an entry's keep running is not YES");
    if (trackers && !([trackers isEqual:@"strict"] || [trackers isEqual:@"off"])) MSBD_WR_NO(@"an entry's block trackers is not strict or off");
    id pack = d[@"pack"];
    if (pack) {
        if (![pack isKindOfClass:[NSDictionary class]] || [pack count] != 2 || !MSBDWebAppPackIDValid(pack[@"id"])
            || ![pack[@"version"] isKindOfClass:[NSNumber class]] || [pack[@"version"] doubleValue] != (double)[pack[@"version"] intValue] || [pack[@"version"] intValue] < 1)
            MSBD_WR_NO(@"an entry's skin pack is not { id, version }");
    }
    return YES;
#undef MSBD_WR_NO
}

// ---- the whole record -----------------------------------------------------------------------------------------------------------------------
// The record, checked: version 1, at most kMSBDWebAppRecordMaxApps entries, every entry good, ids and paths unique, no retired id among the
// apps, retired ids all good. The record (as given) or nil and *why.
static inline NSDictionary *MSBDWebAppRecordFrom(id plist, NSString **why) {
#define MSBD_WR_NIL(text) do { if (why) *why = text; return nil; } while (0)
    if (why) *why = nil;
    if (![plist isKindOfClass:[NSDictionary class]]) MSBD_WR_NIL(@"the record is not a dictionary");
    NSDictionary *r = plist;
    for (id k in r) if (!([k isEqual:@"version"] || [k isEqual:@"apps"] || [k isEqual:@"retired"])) MSBD_WR_NIL(@"the record has a key the tool never writes");
    if (![r[@"version"] isKindOfClass:[NSNumber class]] || [r[@"version"] intValue] != 1 || [r[@"version"] doubleValue] != 1.0) MSBD_WR_NIL(@"the record's version is not 1");
    NSArray *apps = r[@"apps"], *retired = r[@"retired"] ?: @[];
    if (![apps isKindOfClass:[NSArray class]] || ![retired isKindOfClass:[NSArray class]]) MSBD_WR_NIL(@"the record's lists are missing");
    if (apps.count > kMSBDWebAppRecordMaxApps || retired.count > 4096) MSBD_WR_NIL(@"the record is too long");
    NSMutableSet *ids = [NSMutableSet set], *paths = [NSMutableSet set], *gone = [NSMutableSet set];
    for (id i in retired) { if (!MSBDWebAppIsID(i) || [gone containsObject:i]) MSBD_WR_NIL(@"a retired id is not a web app id or is listed twice"); [gone addObject:i]; }
    for (id e in apps) {
        NSString *w = nil;
        if (!MSBDWebAppEntryValid(e, &w)) MSBD_WR_NIL(w);
        NSString *i = e[@"id"], *p = e[@"path"];
        if ([ids containsObject:i] || [paths containsObject:p]) MSBD_WR_NIL(@"two entries have the same id or path");
        if ([gone containsObject:i]) MSBD_WR_NIL(@"an entry's id is retired");
        [ids addObject:i]; [paths addObject:p];
    }
    return r;
#undef MSBD_WR_NIL
}
static inline NSDictionary *MSBDWebAppRecordEmpty(void) { return @{ @"version": @1, @"apps": @[], @"retired": @[] }; }

// ---- who is a web app -----------------------------------------------------------------------------------------------------------------------
// The entry with exactly this id, or nil.
static inline NSDictionary *MSBDWebAppEntryForID(NSDictionary *record, NSString *appID) {
    if (!MSBDWebAppIsID(appID)) return nil;
    for (NSDictionary *e in record[@"apps"]) if ([e isKindOfClass:[NSDictionary class]] && [e[@"id"] isEqualToString:appID]) return e;
    return nil;
}
// The id and the bundle path (as the kernel or FrontBoard gives it: MSBDWebAppPathNorm's spelling only) belong to ONE entry.
static inline BOOL MSBDWebAppRecordHas(NSDictionary *record, NSString *appID, NSString *bundlePath) {
    NSDictionary *e = MSBDWebAppEntryForID(record, appID);
    NSString *p = MSBDWebAppPathNorm(bundlePath);
    return e && p && [e[@"path"] isEqualToString:p];
}
// A new id: not among the apps, not retired.
static inline NSString *MSBDWebAppRecordNewID(NSDictionary *record) {
    for (int tries = 0; tries < 64; tries++) {
        NSString *i = MSBDWebAppNewID();
        if (!MSBDWebAppEntryForID(record, i) && ![record[@"retired"] containsObject:i]) return i;
    }
    return nil;
}
// The record with an entry added (its id must be new) or taken away (its id retired). nil: the result would not be a good record.
static inline NSDictionary *MSBDWebAppRecordAdding(NSDictionary *record, NSDictionary *entry, NSString **why) {
    if (!MSBDWebAppRecordFrom(record, why)) return nil;
    NSMutableDictionary *r = [record mutableCopy];
    r[@"apps"] = [record[@"apps"] arrayByAddingObject:entry ?: @{}];
    if (!r[@"retired"]) r[@"retired"] = @[];
    return MSBDWebAppRecordFrom(r, why) ? [r copy] : nil;
}
static inline NSDictionary *MSBDWebAppRecordRemoving(NSDictionary *record, NSString *appID, NSString **why) {
    if (!MSBDWebAppRecordFrom(record, why)) return nil;
    if (!MSBDWebAppEntryForID(record, appID)) { if (why) *why = @"no web app has that id"; return nil; }
    NSMutableArray *apps = [NSMutableArray array];
    for (NSDictionary *e in record[@"apps"]) if (![e[@"id"] isEqualToString:appID]) [apps addObject:e];
    NSMutableDictionary *r = [record mutableCopy];
    r[@"apps"] = apps;
    r[@"retired"] = [(record[@"retired"] ?: @[]) arrayByAddingObject:appID];
    return MSBDWebAppRecordFrom(r, why) ? [r copy] : nil;
}

// (375) The prewarm quit set without the web app ids that are no longer installed: web app ids are never given again, so a web app id the
// record does not list among its apps is gone (a deleted app, retired or not). Every other app id stays, in its order. An unreadable record
// (nil): the set as it is (cannot tell installed from gone).
static inline NSArray<NSString *> *MSBDWebAppPrewarmPrune(NSArray<NSString *> *set, NSDictionary *record) {
    if (![record isKindOfClass:[NSDictionary class]] || ![set isKindOfClass:[NSArray class]] || !MSBDWebAppRecordFrom(record, NULL)) return set;
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (id b in set) {
        if (![b isKindOfClass:[NSString class]] || ![(NSString *)b length]) continue;
        if (MSBDWebAppIsID(b) && !MSBDWebAppEntryForID(record, b)) continue;
        [out addObject:b];
    }
    return [out copy];
}

// ---- the per-app settings (WA4) -------------------------------------------------------------------------------------------------------------
// A setting the `set` verb takes: keepRunning "on" | "off", blockTrackers "standard" | "strict" | "off", notifications "on" | "off".
static inline BOOL MSBDWebAppSettingValid(id key, id value) {
    if (![key isKindOfClass:[NSString class]] || ![value isKindOfClass:[NSString class]]) return NO;
    if ([key isEqual:@"keepRunning"]) return [value isEqual:@"on"] || [value isEqual:@"off"];
    if ([key isEqual:@"blockTrackers"]) return [value isEqual:@"standard"] || [value isEqual:@"strict"] || [value isEqual:@"off"];
    if ([key isEqual:@kMSBDWebAppNotifyKey]) return [value isEqual:@"on"] || [value isEqual:@"off"];
    return NO;
}
// (570) Notifications and Badges is kept in the web app's own bundle, in the dictionary our tool writes into its Info.plist beside the template's
// stamp, and never in the record: a version from before it refuses a record with a key it does not know, and every web app with it. YES only for
// a true boolean; anything else is off.
static inline BOOL MSBDWebAppInfoNotifies(id info) {
    id ours = [info isKindOfClass:[NSDictionary class]] ? info[@kMSBDWebAppOwnKey] : nil;
    id v = [ours isKindOfClass:[NSDictionary class]] ? ours[@kMSBDWebAppNotifyKey] : nil;
    return [v isKindOfClass:[NSNumber class]] && CFGetTypeID((__bridge CFTypeRef)v) == CFBooleanGetTypeID() && [v boolValue];
}
// That dictionary with the switch set (off = no key), everything else in it kept.
static inline NSDictionary *MSBDWebAppOwnSetting(id ours, BOOL on) {
    NSMutableDictionary *m = [ours isKindOfClass:[NSDictionary class]] ? [ours mutableCopy] : [NSMutableDictionary dictionary];
    m[@kMSBDWebAppNotifyKey] = on ? @YES : nil;
    return [m copy];
}
// The record with one app's setting changed (the defaults -- keep running off, block trackers standard -- are stored as no key). nil: no such
// app, not a setting, or not a good record.
static inline NSDictionary *MSBDWebAppRecordSetting(NSDictionary *record, NSString *appID, NSString *key, NSString *value, NSString **why) {
    if (!MSBDWebAppRecordFrom(record, why)) return nil;
    if (!MSBDWebAppSettingValid(key, value) || [key isEqual:@kMSBDWebAppNotifyKey]) { if (why) *why = @"not a web app setting"; return nil; }   // (570: that one is the bundle's)
    if (!MSBDWebAppEntryForID(record, appID)) { if (why) *why = @"no web app has that id"; return nil; }
    NSMutableArray *apps = [NSMutableArray array];
    for (NSDictionary *e in record[@"apps"]) {
        if (![e[@"id"] isEqualToString:appID]) { [apps addObject:e]; continue; }
        NSMutableDictionary *m = [e mutableCopy];
        if ([key isEqual:@"keepRunning"]) m[@"keepRunning"] = [value isEqual:@"on"] ? @YES : nil;
        else m[@"blockTrackers"] = [value isEqual:@"standard"] ? nil : value;
        [apps addObject:m];
    }
    NSMutableDictionary *r = [record mutableCopy];
    r[@"apps"] = apps;
    return MSBDWebAppRecordFrom(r, why) ? [r copy] : nil;
}
// ---- 307: the name (Settings' Name row, the icon menus' Rename) ------------------------------------------------------------------------------
// Why a name can't be a web app's name, as the line the person reads; nil when it can (exactly MSBDWebAppNameValid's rule).
static inline NSString *MSBDWebAppNameProblem(id n) {
    if (MSBDWebAppNameValid(n)) return nil;
    if (![n isKindOfClass:[NSString class]]) return TX(@"Type a name for the web app.");
    NSString *s = n;
    if ([s rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound
        || [s rangeOfCharacterFromSet:[NSCharacterSet newlineCharacterSet]].location != NSNotFound) return TX(@"Use a name on one line, without special characters.");
    if (s.length > 64) return TX(@"Use a shorter name: 64 characters at most.");
    return TX(@"Type a name for the web app.");
}
// The record with one app's name changed -- only its name: its id, place, address, settings and data stay. nil (*why): no such app, not a name,
// or not a good record.
static inline NSDictionary *MSBDWebAppRecordRenaming(NSDictionary *record, NSString *appID, NSString *name, NSString **why) {
    if (!MSBDWebAppRecordFrom(record, why)) return nil;
    NSString *problem = MSBDWebAppNameProblem(name);
    if (problem) { if (why) *why = problem; return nil; }
    if (!MSBDWebAppEntryForID(record, appID)) { if (why) *why = @"no web app has that id"; return nil; }
    NSMutableArray *apps = [NSMutableArray array];
    for (NSDictionary *e in record[@"apps"]) {
        if (![e[@"id"] isEqualToString:appID]) { [apps addObject:e]; continue; }
        NSMutableDictionary *m = [e mutableCopy];
        m[@"name"] = [name copy];
        [apps addObject:m];
    }
    NSMutableDictionary *r = [record mutableCopy];
    r[@"apps"] = apps;
    return MSBDWebAppRecordFrom(r, why) ? [r copy] : nil;
}
// What a rename's answer tells the person (Settings' Name row and the icon menus' Rename say the same). NO: nothing to say (renamed, or the
// name it had). YES: *title and *message. `shownName`: the name the app shows now (a running app keeps it until it has closed).
static inline BOOL MSBDWebAppRenameAnswerText(NSString *line, NSString *shownName, NSString **title, NSString **message) {
    if (title) *title = nil;
    if (message) *message = nil;
    if ([line isEqualToString:@"ok"] || [line isEqualToString:@"ok unchanged"]) return NO;
    if ([line hasPrefix:@"ok later"]) {   // (291d's rule: a running app is never registered again; the new name shows once it has closed)
        if (title) *title = TX(@"The new name is saved");
        if (message) *message = [NSString stringWithFormat:TX(@"“%@” is open. Its new name shows once it has closed."), shownName.length ? shownName : TX(@"The web app")];
        return YES;
    }
    if (title) *title = TX(@"The web app can't be renamed");
    if (message) *message = [line hasPrefix:@"error: "] ? [line substringFromIndex:7] : (line.length ? line : TX(@"Try again."));
    return YES;
}

// ---- 307 ADD 1: Delete App on the Home Screen, the App Library and the Dock --------------------------------------------------------------------
// iPadOS takes a web app (a system-type bundle in /var/jb) as an app that can't be deleted: its icon offered only Remove from Home Screen. Ours
// say they can be (SpringBoard's -[SBApplicationInfo uninstallCapability] 1, a user app's, for web apps of the record only), and SpringBoard's
// uninstall request (-[SBApplicationController requestUninstallApplicationWithBundleIdentifier:options:withCompletion:], whose alerts iPadOS's
// uninstall service shows for an App Store app) shows iPadOS's own alerts for them, with iPadOS's own words, and deletes through the tool's
// remove (Settings > Web Apps > Delete Web App's). The request's options, bit 0 (-[SBIconController iconManager:wantsUninstallForIcon:location:],
// 15.6.1 to 18.5): 1 = the icon is on the Home Screen or in the Dock (the first alert offers Remove from Home Screen too); 0 = the App Library
// (straight to Delete).
typedef NS_ENUM(int, MSBDWebAppHomeDelete) { MSBDWebAppHomeDeleteCancel = 0, MSBDWebAppHomeDeleteRemoveFromHome = 1, MSBDWebAppHomeDeleteDelete = 2 };
static inline BOOL MSBDWebAppHomeDeleteOffersRemove(unsigned long long options) { return (options & 1ULL) != 0; }
// The request's completion answers (deleteConfirmed, removeFromHomeScreen) for the person's choice and, after Delete, the tool's answer: the
// icon goes away only when the app is deleted.
static inline void MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDelete choice, NSString *toolLine, BOOL *deleted, BOOL *removeFromHome) {
    if (deleted) *deleted = choice == MSBDWebAppHomeDeleteDelete && [toolLine isEqualToString:@"ok"];
    if (removeFromHome) *removeFromHome = choice == MSBDWebAppHomeDeleteRemoveFromHome;
}

// The SiteMode dictionary of an app's Info.plist for an entry: the start address and scope, and its settings (KeepRunning only when on;
// BlockTrackers always, so a change back to "standard" also reaches the app: the fork applies a value that changed since the last launch).
static inline NSDictionary *MSBDWebAppSiteModeFor(NSDictionary *entry) {
    if (![entry isKindOfClass:[NSDictionary class]] || ![entry[@"startURL"] isKindOfClass:[NSString class]] || ![entry[@"scope"] isKindOfClass:[NSArray class]]) return nil;
    NSMutableDictionary *d = [@{ @"StartURL": entry[@"startURL"], @"Scope": entry[@"scope"] } mutableCopy];
    if ([entry[@"keepRunning"] isEqual:@YES]) d[@"KeepRunning"] = @YES;
    d[@"BlockTrackers"] = [entry[@"blockTrackers"] isKindOfClass:[NSString class]] ? entry[@"blockTrackers"] : @"standard";
    return d;
}

// ---- on disk --------------------------------------------------------------------------------------------------------------------------------
// The bundle of `appID` under `folder` (kMSBDWebAppsFolder on the iPad; a test folder on the Mac) is a real folder, not a link, and its real
// path is the folder's real path + "/<id>.app" (no link anywhere below the folder). YES or NO and *why.
static inline BOOL MSBDWebAppBundleIsReal(const char *folder, NSString *appID, NSString **why) {
    if (why) *why = nil;
    if (!MSBDWebAppIsID(appID) || !folder) { if (why) *why = @"not a web app id"; return NO; }
    char realFolder[PATH_MAX], realApp[PATH_MAX], app[PATH_MAX];
    if (!realpath(folder, realFolder)) { if (why) *why = @"the applications folder is not there"; return NO; }
    if (snprintf(app, sizeof app, "%s/%s.app", folder, appID.UTF8String) >= (int)sizeof app) { if (why) *why = @"the path is too long"; return NO; }
    struct stat st;
    if (lstat(app, &st) != 0) { if (why) *why = @"the app is not there"; return NO; }
    if (S_ISLNK(st.st_mode) || !S_ISDIR(st.st_mode)) { if (why) *why = @"the app is a link or not a folder"; return NO; }
    if (!realpath(app, realApp)) { if (why) *why = @"the app's real place can't be read"; return NO; }
    char want[PATH_MAX];
    if (snprintf(want, sizeof want, "%s/%s.app", realFolder, appID.UTF8String) >= (int)sizeof want || strcmp(want, realApp) != 0) { if (why) *why = @"the app is not in its own place"; return NO; }
    return YES;
}
// Read the record at `path`: no link followed, a regular file owned by `owner` (0 on the iPad), not writable by group or others, at most
// kMSBDWebAppRecordMaxBytes. No file: the empty record (no web apps). Anything else wrong: nil and *why.
static inline NSDictionary *MSBDWebAppRecordRead(const char *path, uid_t owner, NSString **why) {
    if (why) *why = nil;
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        if (errno == ENOENT) return MSBDWebAppRecordEmpty();
        if (why) *why = errno == ELOOP ? @"the record is a link" : [NSString stringWithFormat:@"the record can't be opened (%d)", errno];
        return nil;
    }
    struct stat st;
    NSDictionary *out = nil;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { if (why) *why = @"the record is not a file"; }
    else if (st.st_uid != owner || (st.st_mode & (S_IWGRP | S_IWOTH))) { if (why) *why = @"the record is not root's own file"; }
    else if (st.st_size <= 0 || st.st_size > kMSBDWebAppRecordMaxBytes) { if (why) *why = @"the record is empty or too large"; }
    else {
        NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
        ssize_t got = 0, n;
        while (got < st.st_size && (n = read(fd, (char *)data.mutableBytes + got, (size_t)(st.st_size - got))) > 0) got += n;
        if (got != st.st_size) { if (why) *why = @"the record can't be read"; }
        else {
            id plist = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL];
            out = MSBDWebAppRecordFrom(plist, why);
        }
    }
    close(fd);
    return out;
}
// Write the record (checked first) to `path`: a new file in the same folder, mode 0644, flushed, renamed in place. YES or NO and *why.
static inline BOOL MSBDWebAppRecordWrite(NSDictionary *record, const char *path, NSString **why) {
    if (!MSBDWebAppRecordFrom(record, why)) return NO;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:record format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
    if (!data || (off_t)data.length > kMSBDWebAppRecordMaxBytes) { if (why) *why = @"the record can't be written (too large)"; return NO; }
    char tmp[PATH_MAX];
    NSString *dir = [@(path) stringByDeletingLastPathComponent];
    if (snprintf(tmp, sizeof tmp, "%s/.webapps.plist.XXXXXX", dir.fileSystemRepresentation) >= (int)sizeof tmp) { if (why) *why = @"the path is too long"; return NO; }
    int fd = mkstemp(tmp);
    if (fd < 0) { if (why) *why = [NSString stringWithFormat:@"the record can't be written (%d)", errno]; return NO; }
    const char *b = data.bytes; size_t left = data.length; BOOL ok = YES;
    while (left && ok) { ssize_t n = write(fd, b, left); if (n <= 0) ok = NO; else { b += n; left -= (size_t)n; } }
    ok = ok && fchmod(fd, 0644) == 0 && fsync(fd) == 0;
    if (close(fd) != 0) ok = NO;
    if (!ok || rename(tmp, path) != 0) { unlink(tmp); if (why) *why = [NSString stringWithFormat:@"the record can't be written (%d)", errno]; return NO; }
    return YES;
}

// ---- the request ----------------------------------------------------------------------------------------------------------------------------
// The verbs (the plan's tool: add, remove, icon, list, reconcile, probe; WA3: engine) and their arguments, nothing else:
//   add       { url: what was typed (MSBDWebAppStartURL takes it), name: MSBDWebAppNameValid }
//   remove    { app: a web app id }
//   icon      { app: a web app id, png: kMSBDWebAppIconInbox/<32 hex>.png } (a picture the user chose; WA6: with its -152 / -120 siblings)
//             { app: a web app id, from: "site" | "site-auto" } (WA6: the site's own icon the web app fetched itself; "site-auto" is
//               SpringBoard's own ask, which never replaces a picture the user chose)
//             { app: a web app id, from: "pending" } (291d: SpringBoard's ask once the app has ended: an icon put in while it ran is
//               registered now; kMSBDWebAppIconPendingFile)
//   engine    { do: "get" (Download Again after Reynard changed) | "remove" (only with no web app) }
//   set       { app: a web app id, key: "keepRunning" | "blockTrackers" | "notifications" (570), value: MSBDWebAppSettingValid (WA4) }
//   rename    { app: a web app id, name: MSBDWebAppNameValid } (307: the record's name and the bundle's; Settings' Name row, the icon menus)
//   links     { do: "on" | "off" } (1.9.3: Open Links in Reynard, common/ReynardLinks.h)
//   list, reconcile, probe   {} (no arguments)
static inline BOOL MSBDWebAppIsRequestID(id s) {
    if (![s isKindOfClass:[NSString class]] || [s length] != 32) return NO;
    for (NSUInteger i = 0; i < 32; i++) { unichar c = [s characterAtIndex:i]; if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return NO; }
    return YES;
}
static inline BOOL MSBDWebAppIconPathValid(id p) {
    if (![p isKindOfClass:[NSString class]]) return NO;
    NSString *inbox = @kMSBDWebAppIconInbox "/";
    if (![p hasPrefix:inbox]) return NO;
    NSString *f = [p substringFromIndex:inbox.length];
    return f.length == 36 && [f hasSuffix:@".png"] && MSBDWebAppIsRequestID([f substringToIndex:32]);
}
// ---- WA6: the icon pictures (291b) ------------------------------------------------------------------------------------------------------------
// A web app's icon is three PNG files in its bundle (BuildBundle's names), each a square of its own pixel size. A new icon is never drawn by
// root: whoever brings it draws the three sizes itself -- Settings (Change Icon...: the user's picture, UIKit) into the icon inbox, or the web
// app's own engine (its start-up script: the site's icon, fetched and drawn by Gecko in the app's own process) into the app's Library/Caches
// -- and root only checks each file's PNG header (a square of the right size, a sane length) and copies its bytes into the bundle.
static const int kMSBDWebAppIconSides[3] = { 167, 152, 120 };
static inline NSString *MSBDWebAppIconFileFor(int side) {   // (the bundle's file of that size, as BuildBundle writes it)
    return side == 167 ? @"WebAppIcon83.5x83.5@2x~ipad.png" : side == 152 ? @"WebAppIcon76x76@2x~ipad.png" : side == 120 ? @"WebAppIcon60x60@2x.png" : nil;
}
#define kMSBDWebAppIconFromFile  "WebAppIcon.from"            // (in the bundle: "site" or "picture"; none = the letter icon)
// (291d, F-A: in the bundle while its new icon waits to be registered. The icon files changed while the app was running, and registering a
// running app's bundle again ends the app on iPadOS 15 and 16. SpringBoard asks for the registration once the app has ended: "pending".)
#define kMSBDWebAppIconPendingFile "WebAppIcon.pending"
// (291e, NF-1: the new icon shown at once. Once the tool has registered an app with its new icon (uicache -p rc 0: at once, or "pending" once
// the app has ended) it sets this name's 64-bit state to the app's id (MSBDWebAppIDToState) and posts it. SpringBoard then reloads that app's
// icon picture itself (MSBDWebAppDock.m: -[SBIcon reloadIconImage] on its icons, the Dock's included, as an app update does): iPadOS 16.7.7 and
// 18.5 show the new picture by themselves after the registration, iPadOS 15.6.1 kept the old one in the Dock until a respring (the candidate rows, 6 of 6).)
#define kMSBDWebAppIconShownName "com.besiktasliseba.msbd.webapp.iconshown"
// (291e, NF-2b: a web app in front. SpringBoard sets this name's state to the id of the web app that has just come to the front (the menu bar's
// app, by any path: a window, full screen, Aerial's answer to its side question) and posts it, only when a web app comes to the front. Settings'
// Open waits on it for the real outcome: the open request's own answer says NO although the app opens -- under a window engine the request is
// answered before the app starts (our window open; Aerial then asks which side for 12 s) -- so its "can't be opened" was false, twice in the candidate rows.)
#define kMSBDWebAppFrontName "com.besiktasliseba.msbd.webapp.front"
static const double kMSBDWebAppOpenWait = 25.0;   // (s: Settings' Open waits this long for the app in front before it says it can't be opened)
#define kMSBDWebAppSiteIconCache "Library/Caches/msbd-site-icon"   // (in the app's data container: -167.png, -152.png, -120.png)
#define kMSBDWebAppSiteIconTry   "msbd-site-icon.try"               // (beside them: the app looked for its icon; it looks once a day)
static const NSUInteger kMSBDWebAppIconMaxBytes = 1024 * 1024;
// The inbox's file of one size for a request's picture: <rid>.png (167), <rid>-152.png, <rid>-120.png.
static inline NSString *MSBDWebAppInboxIconFor(NSString *png167, int side) {
    if (side == 167) return png167;
    return [[png167 substringToIndex:png167.length - 4] stringByAppendingFormat:@"-%d.png", side];
}
// The side of a PNG that is a square (its IHDR), or -1: not a PNG, not square, a size out of 16...1024, or a length out of 67 B...1 MB.
static inline int MSBDWebAppPNGSquareSide(NSData *d) {
    static const uint8_t sig[8] = { 0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a };
    if (![d isKindOfClass:[NSData class]] || d.length < 67 || d.length > kMSBDWebAppIconMaxBytes) return -1;
    const uint8_t *b = d.bytes;
    if (memcmp(b, sig, 8) != 0 || memcmp(b + 12, "IHDR", 4) != 0 || b[8] || b[9] || b[10] || b[11] != 13) return -1;
    uint32_t w = ((uint32_t)b[16] << 24) | ((uint32_t)b[17] << 16) | ((uint32_t)b[18] << 8) | b[19];
    uint32_t h = ((uint32_t)b[20] << 24) | ((uint32_t)b[21] << 16) | ((uint32_t)b[22] << 8) | b[23];
    if (w != h || w < 16 || w > 1024) return -1;
    return (int)w;
}

// What the root helper accepts. YES: *rid, *verb and *args set. NO with *rid set: the id is good, the rest is not (*why: answered "refused").
// NO with *rid nil: not a request (ignored). `now`: seconds since 1970.
static inline BOOL MSBDWebAppRequestFrom(id plist, NSTimeInterval now, NSString **rid, NSString **verb, NSDictionary **args, NSString **why) {
    if (rid) *rid = nil;
    if (verb) *verb = nil;
    if (args) *args = nil;
    if (why) *why = nil;
    if (![plist isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *d = plist;
    if (!MSBDWebAppIsRequestID(d[@"id"])) return NO;
    if (rid) *rid = d[@"id"];
#define MSBD_RQ_NO(text) do { if (why) *why = text; return NO; } while (0)
    id v = d[@"verb"], at = d[@"at"], a = d[@"args"] ?: @{};
    if (d.count != (d[@"args"] ? 4u : 3u) || ![v isKindOfClass:[NSString class]] || ![at isKindOfClass:[NSNumber class]] || ![a isKindOfClass:[NSDictionary class]])
        MSBD_RQ_NO(@"that isn't a request Settings makes");
    double age = now - [at doubleValue];
    if (!isfinite(age) || age < -5.0 || age > kMSBDWebAppRequestLife) MSBD_RQ_NO(@"the request is too old -- try again");
    NSDictionary *args0 = a;
    if ([v isEqualToString:@"add"]) {
        if (args0.count != 2 || !MSBDWebAppNameValid(args0[@"name"]) || ![args0[@"url"] isKindOfClass:[NSString class]]) MSBD_RQ_NO(@"an add needs a name and an address");
        NSString *w = nil;
        if (!MSBDWebAppStartURL(args0[@"url"], NULL, &w)) MSBD_RQ_NO(w);
    } else if ([v isEqualToString:@"remove"]) {
        if (args0.count != 1 || !MSBDWebAppIsID(args0[@"app"])) MSBD_RQ_NO(@"a remove needs one web app");
    } else if ([v isEqualToString:@"icon"]) {
        BOOL site = [args0[@"from"] isEqual:@"site"] || [args0[@"from"] isEqual:@"site-auto"] || [args0[@"from"] isEqual:@"pending"];
        if (args0.count != 2 || !MSBDWebAppIsID(args0[@"app"]) || !(MSBDWebAppIconPathValid(args0[@"png"]) || site)) MSBD_RQ_NO(@"an icon change needs one web app and one picture");
    } else if ([v isEqualToString:@"set"]) {
        if (args0.count != 3 || !MSBDWebAppIsID(args0[@"app"]) || !MSBDWebAppSettingValid(args0[@"key"], args0[@"value"])) MSBD_RQ_NO(@"a setting needs one web app, a setting and its value");
    } else if ([v isEqualToString:@"rename"]) {
        if (args0.count != 2 || !MSBDWebAppIsID(args0[@"app"]) || !MSBDWebAppNameValid(args0[@"name"])) MSBD_RQ_NO(@"a rename needs one web app and its new name");
    } else if ([v isEqualToString:@"engine"]) {
        if (args0.count != 1 || !([args0[@"do"] isEqual:@"get"] || [args0[@"do"] isEqual:@"remove"])) MSBD_RQ_NO(@"an engine request is get or remove");
    } else if ([v isEqualToString:@"links"]) {
        if (args0.count != 1 || !([args0[@"do"] isEqual:@"on"] || [args0[@"do"] isEqual:@"off"])) MSBD_RQ_NO(@"a links request is on or off");
    } else if ([v isEqualToString:@"list"] || [v isEqualToString:@"reconcile"] || [v isEqualToString:@"probe"]) {
        if (args0.count) MSBD_RQ_NO(@"that verb takes no arguments");
    } else MSBD_RQ_NO(@"that isn't something the web app tool does");
    if (verb) *verb = v;
    if (args) *args = args0;
    return YES;
#undef MSBD_RQ_NO
}

// ---- the answer (DriveEject.h's format: the request's id, then one line) ----------------------------------------------------------------------
// Its file (314 S5): kMSBDWebAppAnswerDir/webapp-answer-<request id>, root's, 0644; nil for anything that is not a request id.
static inline NSString *MSBDWebAppAnswerPath(NSString *rid) {
    return MSBDWebAppIsRequestID(rid) ? [@kMSBDWebAppAnswerDir "/" kMSBDWebAppAnswerPrefix stringByAppendingString:rid] : nil;
}
// The answer files in `dir` (and their temporary files) older than kMSBDWebAppAnswerLife deleted, and 1.9.0's one file: a writer's tidy-up,
// so they never pile up (Settings, mobile, can't delete root's). Only our names; never through a link.
static inline void MSBDWebAppAnswersPrune(NSString *dir, double now) {
    unlink([dir stringByAppendingPathComponent:[@kMSBDWebAppAnswerFile lastPathComponent]].fileSystemRepresentation);
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil] ?: @[]) {
        if (![n hasPrefix:@kMSBDWebAppAnswerPrefix] && ![n hasPrefix:@"." kMSBDWebAppAnswerPrefix]) continue;
        NSString *p = [dir stringByAppendingPathComponent:n];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) == 0 && !S_ISDIR(st.st_mode) && now - (double)st.st_mtime > kMSBDWebAppAnswerLife) unlink(p.fileSystemRepresentation);
    }
}
static inline NSData *MSBDWebAppAnswerData(NSString *rid, NSString *line) {
    NSString *l = [[(line ?: @"") componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
    if (l.length > 1024) l = [l substringToIndex:1024];
    return [[NSString stringWithFormat:@"%@\n%@\n", rid ?: @"", l] dataUsingEncoding:NSUTF8StringEncoding];
}
static inline NSString *MSBDWebAppAnswerLine(NSData *data, NSString *rid) {
    if (![data isKindOfClass:[NSData class]] || data.length > 4096 || !MSBDWebAppIsRequestID(rid)) return nil;
    NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSArray<NSString *> *lines = [s componentsSeparatedByString:@"\n"];
    if (lines.count < 2 || ![lines[0] isEqualToString:rid] || !lines[1].length) return nil;
    return lines[1];
}

// ---- the prefilled Add (WA3: Settings > Web Apps opened with a name and an address; WA5's File > Add to Dock... makes the same link) ---------------
// prefs:root=MAC_STATUS_BAR&path=WEB_APPS/ADD-<b64> (iPadOS 18: MSBDSettingsLink puts it under General), <b64> = base64url without padding of
// "<name>\n<address>". Only [A-Za-z0-9_-] in the link: nothing in it can be read as one of Settings' own separators (& = # / ?) and no
// percent-decoding question arises. The page only fills its Add sheet from it -- nothing is added until Add is tapped (and checked then).
// 291g (S6b): a link made elsewhere with base64's padding is read too -- "=" or "%3D" (either case), at most two, at the end. Only the escaped
// form reaches the page: Settings' own reading of the link drops a path with a raw "=" (the Status Bar page shows, 17.5.1), so a link maker
// writes it without the padding (as MSBDWebAppAddLink does) or escaped.
#define kMSBDWebAppAddPathPrefix "WEB_APPS/ADD-"
static const NSUInteger kMSBDWebAppAddLinkMax = 3072;
static inline NSString *MSBDWebAppLinkWithPrefix(const char *prefix, NSString *address, NSString *name) {
    if (![address isKindOfClass:[NSString class]] || ![name isKindOfClass:[NSString class]] || [name rangeOfString:@"\n"].location != NSNotFound) return nil;
    NSString *b = [[[name stringByAppendingFormat:@"\n%@", address] dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
    b = [[[b stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"] stringByReplacingOccurrencesOfString:@"=" withString:@""];
    NSString *link = [[@"prefs:root=MAC_STATUS_BAR&path=" stringByAppendingString:@(prefix)] stringByAppendingString:b];
    return link.length <= kMSBDWebAppAddLinkMax ? link : nil;
}
static inline BOOL MSBDWebAppFromPathWithPrefix(const char *prefix, id path, NSString **address, NSString **name) {
    if (address) *address = nil;
    if (name) *name = nil;
    if (![path isKindOfClass:[NSString class]] || ![path hasPrefix:@(prefix)] || [path length] > kMSBDWebAppAddLinkMax) return NO;
    NSString *b = [path substringFromIndex:strlen(prefix)];
    for (int pad = 0; pad < 2; pad++) {   // (base64's padding, as a link made elsewhere may carry it: put back below)
        if ([b hasSuffix:@"="]) b = [b substringToIndex:b.length - 1];
        else if (b.length >= 3 && [[b substringFromIndex:b.length - 3] caseInsensitiveCompare:@"%3D"] == NSOrderedSame) b = [b substringToIndex:b.length - 3];
        else break;
    }
    for (NSUInteger i = 0; i < b.length; i++) { unichar c = [b characterAtIndex:i]; if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_')) return NO; }
    b = [[b stringByReplacingOccurrencesOfString:@"-" withString:@"+"] stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while (b.length % 4) b = [b stringByAppendingString:@"="];
    NSData *d = [[NSData alloc] initWithBase64EncodedString:b options:0];
    NSString *s = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
    NSRange nl = s ? [s rangeOfString:@"\n"] : NSMakeRange(NSNotFound, 0);
    if (nl.location == NSNotFound) return NO;
    NSString *n = [s substringToIndex:nl.location], *a = [s substringFromIndex:nl.location + 1];
    if ([a rangeOfCharacterFromSet:[NSCharacterSet newlineCharacterSet]].location != NSNotFound || a.length > 2048 || n.length > 256) return NO;
    if (address) *address = a;
    if (name) *name = n;
    return YES;
}
static inline NSString *MSBDWebAppAddLink(NSString *address, NSString *name) { return MSBDWebAppLinkWithPrefix(kMSBDWebAppAddPathPrefix, address, name); }
// The name and address of a link's path ("WEB_APPS/ADD-<b64>", as the page's handleURL gets it). NO: not such a path, or not readable.
static inline BOOL MSBDWebAppAddFromPath(id path, NSString **address, NSString **name) { return MSBDWebAppFromPathWithPrefix(kMSBDWebAppAddPathPrefix, path, address, name); }

// ---- WA5: File > Add to Dock... (Safari, Reynard), a web app's own page, its desktop icon ------------------------------------------------------
// - The row: our menu bar's File menu of Safari and Reynard only (MSBDWebAppAddToDockApp). The app's MacAppBridge puts the front page's address
//   and title into its menus' answer (appbridge/AppMenus.h, key "w": nothing else of the page, never logged); MSBDWebAppAddToDockPage makes the
//   sheet's name and address of them, or says why the row is greyed (no web page in front: a start page, a reader view, a local file).
// - The row opens Settings' Add sheet through prefs:root=MAC_STATUS_BAR&path=WEB_APPS/DOCK-<b64> (the ADD- link's form; the sheet is titled
//   "Add to Dock"). Add -> the tool's `add` (WA3) -> on "ok <id>" Settings sets the 64-bit state of kMSBDWebAppDockPinName to the id's 16 hex
//   digits (MSBDWebAppIDToState) and posts it; SpringBoard (listening only for 10 minutes after its File row was picked, MSBDWebAppDock.m) puts
//   that app's icon at the end of the Dock once SpringBoard has it, as macOS's Add to Dock does (Settings' own Add Web App... leaves it where
//   iPadOS puts a new app: the Home Screen). Only an id of the record, once per pick.
// - A web app's page: prefs:root=MAC_STATUS_BAR&path=WEB_APPS/APP-<id> (the app menu's Settings... while a web app is in front).
// - Finder (layout A): Applications lists the record's apps as the apps themselves (Kind "Web App", the Get Info sheet's too); put on the
//   desktop (or into any folder of the person's), a web app is an ALIAS -- a symbolic link "<name>.app" whose target is exactly the app's one
//   place (MSBDWebAppPathForID) --, never a copy of the bundle (the bundle is rebuilt at each package upgrade and its engine is shared: a copy
//   would be stale and ~10 MB). Delete Web App (the tool's leftovers) removes such aliases from the desktop's folder; nothing else is followed.
#define kMSBDWebAppDockPathPrefix "WEB_APPS/DOCK-"
#define kMSBDWebAppPagePathPrefix "WEB_APPS/APP-"
#define kMSBDWebAppDockPinName    "com.besiktasliseba.msbd.webapp.dockpin"
#define kMSBDWebAppKind           @"Web App"
#define kMSBDWebAppSafari         @"com.apple.mobilesafari"
#define kMSBDWebAppReynard        @"com.minh-ton.Reynard"
static inline NSString *MSBDWebAppDockLink(NSString *address, NSString *name) { return MSBDWebAppLinkWithPrefix(kMSBDWebAppDockPathPrefix, address, name); }
static inline BOOL MSBDWebAppDockFromPath(id path, NSString **address, NSString **name) { return MSBDWebAppFromPathWithPrefix(kMSBDWebAppDockPathPrefix, path, address, name); }
// 314 (review 311 S6): a sheet a link fills in (ADD- or DOCK-: any app can open such a link) shows the address as the web app will open it --
// MSBDWebAppStartURL's form, its host in ASCII ("xn--" for international letters, as the engine shows it) -- and *note names that host for
// the sheet's text, so a look-alike address (a Cyrillic letter, a long host that starts like another site's) shows what it is before Add.
// An address that is no website's stays as the link had it, *note nil (Add then says why it can't be used).
static inline NSString *MSBDWebAppLinkSheetAddress(NSString *address, NSString **note) {
    if (note) *note = nil;
    NSString *u = MSBDWebAppStartURL(address, NULL, NULL);
    if (![u hasPrefix:@"https://"]) return address;
    NSString *rest = [u substringFromIndex:8];
    NSUInteger e = [rest rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@":/"]].location;
    NSString *host = e == NSNotFound ? rest : [rest substringToIndex:e];
    if (note) *note = MSBDWebAppHostIsIDN(host) ? [NSString stringWithFormat:TX(@"Website: %@ (an address with international letters)"), host] : [TX(@"Website: ") stringByAppendingString:host];
    return u;
}
static inline NSString *MSBDWebAppPageLink(NSString *appID) {
    return MSBDWebAppIsID(appID) ? [@"prefs:root=MAC_STATUS_BAR&path=" kMSBDWebAppPagePathPrefix stringByAppendingString:appID] : nil;
}
static inline NSString *MSBDWebAppPageFromPath(id path) {   // (the id, or nil)
    if (![path isKindOfClass:[NSString class]] || ![path hasPrefix:@kMSBDWebAppPagePathPrefix]) return nil;
    NSString *i = [path substringFromIndex:strlen(kMSBDWebAppPagePathPrefix)];
    return MSBDWebAppIsID(i) ? i : nil;
}
// A web app id as a notify state (its 16 hex digits as one 64-bit number) and back; 0 / anything else: none.
static inline uint64_t MSBDWebAppIDToState(id appID) {
    if (!MSBDWebAppIsID(appID)) return 0;
    return strtoull([[appID substringFromIndex:strlen(kMSBDWebAppIDPrefix)] UTF8String], NULL, 16);
}
static inline NSString *MSBDWebAppIDFromState(uint64_t state) {
    if (!state) return nil;
    NSString *i = [NSString stringWithFormat:@"%s%016llx", kMSBDWebAppIDPrefix, (unsigned long long)state];
    return MSBDWebAppIsID(i) ? i : nil;
}
static inline BOOL MSBDWebAppAddToDockApp(id bundle) { return [bundle isEqual:kMSBDWebAppSafari] || [bundle isEqual:kMSBDWebAppReynard]; }

// The name a page gives its web app: its title, on one line, spaces collapsed, at most 48 characters (cut on a whole character); no title (or
// none left): the site's own name from its registrable domain ("en.m.wikipedia.org" -> "Wikipedia"). nil: no name can be made.
static inline NSString *MSBDWebAppNameFromTitle(id title, NSString *startURL) {
    NSString *t = [title isKindOfClass:[NSString class]] ? title : @"";
    NSMutableCharacterSet *bad = [[NSCharacterSet whitespaceAndNewlineCharacterSet] mutableCopy];
    [bad formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];
    [bad formUnionWithCharacterSet:[NSCharacterSet illegalCharacterSet]];
    NSMutableArray *words = [NSMutableArray array];
    for (NSString *w in [t componentsSeparatedByCharactersInSet:bad]) if (w.length) [words addObject:w];
    NSString *n = [words componentsJoinedByString:@" "];
    if (n.length > 48)   // (cut before the character that holds the 49th unit: whole characters only)
        n = [[n substringToIndex:[n rangeOfComposedCharacterSequenceAtIndex:48].location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (MSBDWebAppNameValid(n)) return n;
    NSString *host = [startURL isKindOfClass:[NSString class]] ? [NSURLComponents componentsWithString:startURL].host : nil;
    NSString *reg = host.length ? (MSBDWebAppRegistrableDomain(host) ?: host) : nil;
    NSString *label = [reg componentsSeparatedByString:@"."].firstObject;
    if (!label.length || [label hasPrefix:@"xn--"] || MSBDWebAppIsIPv4(host)) label = host;   // (punycode or an address: as it is)
    if (!label.length) return nil;
    n = [[[label substringToIndex:1] uppercaseString] stringByAppendingString:[label substringFromIndex:1]];
    return MSBDWebAppNameValid(n) ? n : nil;
}
// The front page of Safari or Reynard (its address as the browser has it, and its title) as the Add to Dock sheet's address and name. NO and
// *why when there is no web page to add: only an http(s) page (not a start page, about:, a reader view, a local file, data:, blob:, a
// javascript: address); the address must be one MSBDWebAppStartURL takes (http is shown upgraded to https, as the web app will open it).
static inline BOOL MSBDWebAppAddToDockPage(id url, id title, NSString **address, NSString **name, NSString **why) {
    if (address) *address = nil;
    if (name) *name = nil;
    if (why) *why = nil;
    if (![url isKindOfClass:[NSString class]] || ![url length] || [url length] > 2048) { if (why) *why = @"no page"; return NO; }
    NSString *lower = [[url substringToIndex:MIN([url length], (NSUInteger)8)] lowercaseString];
    if (![lower hasPrefix:@"https://"] && ![lower hasPrefix:@"http://"]) { if (why) *why = @"not a web page"; return NO; }
    NSString *w = nil;
    NSString *start = MSBDWebAppStartURL(url, NULL, &w);
    if (!start) { if (why) *why = w ?: @"not an address a web app can open"; return NO; }
    NSString *n = MSBDWebAppNameFromTitle(title, start);
    if (!n) { if (why) *why = @"no name"; return NO; }
    if (!MSBDWebAppDockLink(start, n)) { if (why) *why = @"too long"; return NO; }
    if (address) *address = start;
    if (name) *name = n;
    return YES;
}

// The desktop alias's file name: the web app's name with "/" and ":" made "-", no leading dot, "+ .app". nil for a name that isn't valid.
static inline NSString *MSBDWebAppAliasName(id name) {
    if (!MSBDWebAppNameValid(name)) return nil;
    NSString *n = [[name stringByReplacingOccurrencesOfString:@"/" withString:@"-"] stringByReplacingOccurrencesOfString:@":" withString:@"-"];
    n = [n stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    while ([n hasPrefix:@"."]) n = [n substringFromIndex:1];
    if (!n.length) n = @"Web App";   // (a name on disk: the same in every language)
    return [n stringByAppendingString:@".app"];
}
// A link's target names this web app's one place, exactly (no other spelling: the alias Finder makes is written so).
static inline BOOL MSBDWebAppAliasTargets(id target, NSString *appID) {
    return MSBDWebAppIsID(appID) && [target isKindOfClass:[NSString class]] && [target isEqualToString:MSBDWebAppPathForID(appID)];
}
// The web app an alias's target names (the id), or nil: "<one place>" only.
static inline NSString *MSBDWebAppAliasApp(id target) {
    if (![target isKindOfClass:[NSString class]] || ![target hasSuffix:@".app"]) return nil;
    NSString *i = [[target lastPathComponent] stringByDeletingPathExtension];
    return MSBDWebAppAliasTargets(target, i) ? i : nil;
}
