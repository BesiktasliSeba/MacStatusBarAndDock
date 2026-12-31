// ReynardLinks.h -- "Open Links in Reynard" (1.9.3, brief 452; design: report 384): the rules and texts of the option in Settings > Web Apps.
// Foundation and libc only, so the Mac test (tools/test-reynardlinks.sh) runs this very code. Used by the root tool (webapps/helper), the root
// helper (sshtoggled section 8) and the Settings page.
//
//  - What it does: iPadOS sees an app as a web browser only when its Info.plist claims the http and https addresses. Reynard's own does;
//    TrollStore (and TrollStore Lite) takes both away when it installs an app. ON puts those two words back into the installed Reynard's
//    Info.plist and has iPadOS read it again; OFF puts the file back exactly as TrollStore left it. Nothing is redirected, no link is looked at,
//    nothing of ours runs when a link opens. DEFAULT OFF.
//  - iPadOS 15-17: the claims alone decide, links go to Reynard at once and back to the browser from before at once (measured 15.6.1, 16.6,
//    16.7.7, 17.5.1). iPadOS 18: the claims only list Reynard in Settings > Apps > Default Apps > Browser App; the person chooses it there, and
//    that choice stays when the claims go, so Safari is chosen there first when turning this off (measured 18.5).
//  - The record: kMSBDReynardLinksFile, root's file, written whole before Reynard's file is touched. It holds both versions of Reynard's Info.plist
//    byte for byte: `original` (as TrollStore installed it) and `claims` (as we wrote it). `original` is only ever written over a file that is
//    exactly `claims`: so a plist from before never lands on a Reynard that was updated since. No record: the option is off.
//  - A Reynard update or reinstall takes the claims away again (links fall back by themselves): the root helper hears of it and the claims go into
//    the NEW file. Reynard deleted, too old, or no longer TrollStore's: the option turns itself off and its row says why.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>

#ifndef MSBD_REYNARDLINKS_SHIPPED
#define MSBD_REYNARDLINKS_SHIPPED 1   // the hold switch: 0 = no row in Settings, the tool turns nothing on (off and uninstall still work)
#endif

#define kMSBDReynardLinksFile        "/var/jb/var/lib/macstatusbaranddock/reynard-links.plist"
#define kMSBDReynardLinksMinVersion  "0.22.1"   // (older ones drop mail, phone, calendar and app install links from web pages without a word)
#define kMSBDReynardLinksScheme      @"reynard"
static const NSUInteger kMSBDReynardLinksPlistMax = 256 * 1024;
static const double kMSBDReynardLinksGoneAfter = 20.0;   // (s: an update takes the old bundle away before the new one is there)
static const double kMSBDReynardLinksQuiet = 5.0;       // (s without a further change in Reynard's folders before it is looked at)
static const int kMSBDReynardLinksTries = 3;

// ---- versions -------------------------------------------------------------------------------------------------------------------------------
// "0.22.1" as numbers, up to four; a word after a number is left out ("0.25.1-beta"). NO: not a version.
static inline BOOL MSBDRLVersionParts(id v, long out[4]) {
    for (int i = 0; i < 4; i++) out[i] = 0;
    if (![v isKindOfClass:[NSString class]] || ![v length] || [v length] > 32) return NO;
    NSArray<NSString *> *p = [v componentsSeparatedByString:@"."];
    for (NSUInteger i = 0; i < p.count && i < 4; i++) {
        NSString *x = p[i];
        NSUInteger n = 0;
        while (n < x.length && [x characterAtIndex:n] >= '0' && [x characterAtIndex:n] <= '9') n++;
        if (!n || n > 8) return NO;
        out[i] = [[x substringToIndex:n] integerValue];
        if (n < x.length) break;
    }
    return YES;
}
static inline BOOL MSBDRLVersionOK(id v) {
    long a[4], b[4];
    if (!MSBDRLVersionParts(v, a) || !MSBDRLVersionParts(@kMSBDReynardLinksMinVersion, b)) return NO;
    for (int i = 0; i < 4; i++) if (a[i] != b[i]) return a[i] > b[i];
    return YES;
}

// ---- the edit of Info.plist -------------------------------------------------------------------------------------------------------------------
static inline NSMutableDictionary *MSBDRLParse(NSData *d, NSPropertyListFormat *fmt) {
    if (![d isKindOfClass:[NSData class]] || !d.length || d.length > kMSBDReynardLinksPlistMax) return nil;
    NSPropertyListFormat f = NSPropertyListXMLFormat_v1_0;
    id p = [NSPropertyListSerialization propertyListWithData:d options:NSPropertyListMutableContainers format:&f error:nil];
    if (fmt) *fmt = f;
    if (![p isKindOfClass:[NSMutableDictionary class]] || ![p[@"CFBundleIdentifier"] isEqual:@"com.minh-ton.Reynard"]) return nil;
    return p;
}
static inline NSString *MSBDRLVersionOf(NSData *plist) {
    id v = MSBDRLParse(plist, NULL)[@"CFBundleShortVersionString"];
    return [v isKindOfClass:[NSString class]] ? v : nil;
}
// The scheme list of the address type that claims "reynard" (Reynard's own ships reynard, http, https in that one type), or nil.
static inline NSMutableArray *MSBDRLSchemes(NSMutableDictionary *info) {
    id types = info[@"CFBundleURLTypes"];
    if (![types isKindOfClass:[NSArray class]]) return nil;
    for (id t in types) {
        id s = [t isKindOfClass:[NSDictionary class]] ? t[@"CFBundleURLSchemes"] : nil;
        if ([s isKindOfClass:[NSMutableArray class]] && [s containsObject:kMSBDReynardLinksScheme]) return s;
    }
    return nil;
}
// Whether this Info.plist claims both web addresses.
static inline BOOL MSBDRLClaimsWeb(NSData *plist) {
    NSArray *s = MSBDRLSchemes(MSBDRLParse(plist, NULL));
    return [s containsObject:@"http"] && [s containsObject:@"https"];
}
static inline NSData *MSBDRLWritten(NSDictionary *info, NSPropertyListFormat fmt) {
    if (fmt != NSPropertyListBinaryFormat_v1_0) fmt = NSPropertyListXMLFormat_v1_0;
    return [NSPropertyListSerialization dataWithPropertyList:info format:fmt options:0 error:nil];
}
// The plist with http and https after reynard, everything else and the file's format kept. The same bytes when both are there. nil: not Reynard's
// Info.plist, or one without its own "reynard" address type.
static inline NSData *MSBDRLAdd(NSData *plist) {
    NSPropertyListFormat fmt;
    NSMutableDictionary *info = MSBDRLParse(plist, &fmt);
    NSMutableArray *s = MSBDRLSchemes(info);
    if (!s) return nil;
    if ([s containsObject:@"http"] && [s containsObject:@"https"]) return plist;
    for (NSString *x in @[@"http", @"https"]) if (![s containsObject:x]) [s addObject:x];
    return MSBDRLWritten(info, fmt);
}
// The same without http and https (what TrollStore makes of it): for a Reynard whose claims were put back by something else before us.
static inline NSData *MSBDRLRemove(NSData *plist) {
    NSPropertyListFormat fmt;
    NSMutableDictionary *info = MSBDRLParse(plist, &fmt);
    NSMutableArray *s = MSBDRLSchemes(info);
    if (!s) return nil;
    if (![s containsObject:@"http"] && ![s containsObject:@"https"]) return plist;
    [s removeObject:@"http"]; [s removeObject:@"https"];
    return MSBDRLWritten(info, fmt);
}

// ---- the record -----------------------------------------------------------------------------------------------------------------------------
// { version 1, on, original, claims, registered, found, tries, missingSince, note }
//   on           the person's choice. NO with `original`: turning off had begun (a power cut): the next look finishes it.
//   registered   iPadOS has read the file with the claims
//   found        YES: the claims were already there when the option was turned on (put back by other means), so a removal of the tweak leaves them
//   missingSince when Reynard was first found gone (seconds since 1970)
//   note         why the option turned itself off: "removed", "old", "other", "failed" (then on is NO and there is no original)
static inline NSDictionary *MSBDRLRecordFrom(id p) {
    if (![p isKindOfClass:[NSDictionary class]] || ![p[@"version"] isEqual:@1] || ![p[@"on"] isKindOfClass:[NSNumber class]]) return nil;
    NSData *o = p[@"original"], *c = p[@"claims"];
    if ((o != nil) != (c != nil)) return nil;
    if (o && (!MSBDRLParse(o, NULL) || !MSBDRLClaimsWeb(c) || ![MSBDRLVersionOf(c) ?: @"" isEqual:MSBDRLVersionOf(o) ?: @""])) return nil;
    if ([p[@"on"] boolValue] && !o) return nil;
    for (NSString *k in @[@"registered", @"found", @"tries", @"missingSince", @"user"]) if (p[k] && ![p[k] isKindOfClass:[NSNumber class]]) return nil;
    if (p[@"note"] && ![p[@"note"] isKindOfClass:[NSString class]]) return nil;
    return p;
}
static inline NSDictionary *MSBDRLRecordRead(const char *path, uid_t owner) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return nil;
    struct stat st;
    NSMutableData *d = nil;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == owner && !(st.st_mode & (S_IWGRP | S_IWOTH)) && st.st_size > 0 && st.st_size < 4 * (off_t)kMSBDReynardLinksPlistMax) {
        d = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
        size_t got = 0; ssize_t k;
        while (got < d.length && (k = read(fd, (char *)d.mutableBytes + got, d.length - got)) > 0) got += (size_t)k;
        if (got != d.length) d = nil;
    }
    close(fd);
    return d ? MSBDRLRecordFrom([NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil]) : nil;
}
static inline BOOL MSBDRLIsOn(NSDictionary *rec) { return [rec[@"on"] boolValue]; }

// ---- what a look at Reynard has to do (the root helper's, after an app was registered or taken away) ---------------------------------------------
typedef NS_ENUM(int, MSBDRLNeed) { MSBDRLNothing = 0, MSBDRLLookNow = 1, MSBDRLLookLater = 2 };
// `installed`: the installed Info.plist's bytes, nil when Reynard is not there. LookLater: Reynard is gone, perhaps only between an update's two halves.
static inline MSBDRLNeed MSBDRLNeedFor(NSDictionary *rec, NSData *installed, double now) {
    if (!rec[@"original"]) return MSBDRLNothing;
    if (!MSBDRLIsOn(rec)) return MSBDRLLookNow;
    if (!installed) {
        double since = [rec[@"missingSince"] doubleValue];
        if (since <= 0) return MSBDRLLookNow;   // (the tool writes down when)
        return now - since >= kMSBDReynardLinksGoneAfter || now < since ? MSBDRLLookNow : MSBDRLLookLater;
    }
    if (rec[@"missingSince"] || ![rec[@"registered"] boolValue] || !rec[@"user"]) return MSBDRLLookNow;   // (no "user": a record from before 1.9.5.2)
    return [installed isEqual:rec[@"claims"]] ? MSBDRLNothing : MSBDRLLookNow;
}

// ---- the texts (Settings > Web Apps) ----------------------------------------------------------------------------------------------------------
#define kMSBDRLRowTitle      TX(@"Open Links in Reynard")
#define kMSBDRLChooserTitle  TX(@"Default Browser App")
#define kMSBDRLStillSafari   TX(@"To install a profile, add a Wallet pass or use Apple Pay on a website, open that page in Safari.")
static inline NSString *MSBDRLNoteLine(NSString *note) {
    if ([note isEqual:@"removed"]) return TX(@"This was turned off because Reynard was deleted.");
    if ([note isEqual:@"old"]) return [TX(@"This was turned off because the installed Reynard is older than version ") stringByAppendingFormat:@"%@%@", @kMSBDReynardLinksMinVersion, TX(@".")];
    if ([note isEqual:@"other"]) return TX(@"This was turned off because Reynard is no longer installed with TrollStore.");
    if ([note isEqual:@"failed"]) return TX(@"This was turned off because it could not be set up again after Reynard changed. Turn it on to try again.");
    return nil;
}
// The group's footer. `installed`: Reynard is on the iPad; `major`: the iPadOS version.
static inline NSString *MSBDRLFooter(NSDictionary *rec, BOOL installed, long major) {
    NSString *note = MSBDRLIsOn(rec) ? nil : MSBDRLNoteLine(rec[@"note"]);
    if (!installed)
        return [NSString stringWithFormat:TX(@"%@Reynard is a web browser with its own web engine, updated on its own. Install it with TrollStore to open links in it instead of Safari."),
                note ? [note stringByAppendingString:TX(@" ")] : @""];
    NSString *what = major >= 18
        ? (MSBDRLIsOn(rec) ? TX(@"Now choose Reynard in Default Browser App. Links from any app then open in Reynard. To go back, choose Safari there first, then turn this off.")
                           : TX(@"Turn this on, then choose Reynard as your default browser app. Links from any app then open in Reynard."))
        : TX(@"Links you tap in any app open in Reynard instead of Safari. If Reynard is open, it closes once when you change this.");
    return [NSString stringWithFormat:TX(@"%@%@ Sign-in windows and web pages inside other apps still use Safari's engine. %@"), note ? [note stringByAppendingString:@"\n\n"] : @"", what, kMSBDRLStillSafari];
}
