// WebAppsRule.h -- Web Apps (1.9.0, F9; webapps-build-plan.md WA0): the rules every part of Web Apps shares -- the root tool (msbdwebapp),
// Settings > Web Apps, the menu bar's Add to Dock row and SpringBoard's side. Foundation and libc only, so the Mac test (tools/test-webapprule.sh)
// runs this very code. Nothing here runs or loads by itself: WA0 is inert (no part includes it yet).
//
//  - ONE hold switch, MSBD_WEBAPPS_SHIPPED: 0 = no menu row, no Settings page, the loader never loads a Web Apps part, no app template in the
//    package, the tool refuses to make or rebuild anything (add, engine get, refresh). The tool itself still ships in a held build, only to
//    delete: its postinst deletes every web app an earlier build made (uninstall-all), and remove / list / uninstall-all keep working, so a
//    held update or removal never leaves web apps behind with nothing to delete them (review 282 W3). Web Apps is a basic feature: when it ships
//    it is ON with no Settings toggle; having a web app is the switch (with none, nothing of it runs or loads).
//  - A web app's id: "local.webapp." + 16 random lowercase hex digits. Outside com.besiktasliseba. (CrashBlame counts that prefix as ours: a site's
//    crash is not our crash), fixed length (no id is a part of another, the scene-id substring sites of webapps-reynard.md 2.3a), never
//    reused (FrontBoard keeps a deleted app's row: the record keeps retired ids). Its Gecko helper is "<id>.Helper"; its one place is
//    kMSBDWebAppsFolder/<id>.app (layout A, the Calculator's pattern).
//  - Addresses: HTTPS only (http: is upgraded; the tool's first load refuses the app if the upgrade fails), no user name in the address, no IPv6
//    literal, no numeric host other than a plain dotted IPv4; hosts compared as the engine sends them: ASCII lowercase, international labels
//    in punycode ("xn--"), so a look-alike in another script is a different host.
//  - Scope: the start address's registrable domain and every host under it ("https://*.wikipedia.org/"), same port; a host that is not under a
//    registrable domain (an IPv4 address, a public suffix itself) gets its own origin only. The registrable domain comes from a small part of the
//    Public Suffix List (publicsuffix.org): 2-letter country domains with a generic second level (co.uk, com.au, ...) and the shared-hosting
//    suffixes listed below; any other host counts its last label as the suffix. A shared-hosting suffix not on the list makes the scope wider
//    (other sites there stay in the app instead of opening outside); storage never depends on it (each web app has its own).
//  - The scope test is the fork's (SiteMode.ScopeRule.contains): scheme, host exact or under a "*." host, port, path prefix.
//  - Sign-in pages of the identity providers below (and a skin pack's own signInHosts) stay in the app: exact host only.
//  - The engine: Gecko on every iPadOS; the iPad's own WebKit is offered per app only for the three reasons of the plan's 3.3 (MSBDWebAppEngineFor).
#pragma once
#import <Foundation/Foundation.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>

#ifndef MSBD_WEBAPPS_SHIPPED
#define MSBD_WEBAPPS_SHIPPED 1      // the one hold switch (1 since WA3, the first real web app; 0 holds Web Apps back again)
#endif

// ---- ids and places -------------------------------------------------------------------------------------------------------------------------
#define kMSBDWebAppIDPrefix     "local.webapp."
#define kMSBDWebAppIDHexDigits  16
#define kMSBDWebAppHelperSuffix ".Helper"
#define kMSBDWebAppsFolder      "/var/jb/Applications"

static inline BOOL MSBDWebAppIsID(id s) {
    if (![s isKindOfClass:[NSString class]]) return NO;
    NSString *t = s;
    NSUInteger n = strlen(kMSBDWebAppIDPrefix);
    if (t.length != n + kMSBDWebAppIDHexDigits || ![t hasPrefix:@kMSBDWebAppIDPrefix]) return NO;
    for (NSUInteger i = n; i < t.length; i++) { unichar c = [t characterAtIndex:i]; if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return NO; }
    return YES;
}
// A new id (the tool also checks it against the record's apps and retired ids: MSBDWebAppRecordNewID).
static inline NSString *MSBDWebAppNewID(void) {
    uint8_t b[kMSBDWebAppIDHexDigits / 2]; arc4random_buf(b, sizeof b);
    NSMutableString *s = [NSMutableString stringWithString:@kMSBDWebAppIDPrefix];
    for (size_t i = 0; i < sizeof b; i++) [s appendFormat:@"%02x", b[i]];
    return s;
}
static inline NSString *MSBDWebAppHelperID(NSString *appID) {
    return MSBDWebAppIsID(appID) ? [appID stringByAppendingString:@kMSBDWebAppHelperSuffix] : nil;
}
// The one place of a web app's bundle (as the kernel spells it under /var/jb: no /private, no trailing slash).
static inline NSString *MSBDWebAppPathForID(NSString *appID) {
    return MSBDWebAppIsID(appID) ? [NSString stringWithFormat:@"%s/%@.app", kMSBDWebAppsFolder, appID] : nil;
}

// ---- hosts ----------------------------------------------------------------------------------------------------------------------------------
// RFC 3492 punycode of one label's code points (lowercase digits). 1: done, 0: does not fit or overflows.
static inline uint32_t MSBDPunyAdapt(uint32_t delta, uint32_t numPoints, int first) {
    delta = first ? delta / 700 : delta / 2;
    delta += delta / numPoints;
    uint32_t k = 0;
    while (delta > ((36 - 1) * 26) / 2) { delta /= 36 - 1; k += 36; }
    return k + (36 - 1 + 1) * delta / (delta + 38);
}
static inline int MSBDPunyEncode(const uint32_t *in, size_t n, char *out, size_t outMax, size_t *outLen) {
    uint32_t nn = 128, delta = 0, bias = 72;
    size_t o = 0, h, b;
    for (size_t j = 0; j < n; j++) if (in[j] < 0x80) { if (o >= outMax) return 0; out[o++] = (char)in[j]; }
    h = b = o;
    if (b > 0) { if (o >= outMax) return 0; out[o++] = '-'; }
    while (h < n) {
        uint32_t m = UINT32_MAX;
        for (size_t j = 0; j < n; j++) if (in[j] >= nn && in[j] < m) m = in[j];
        if ((uint64_t)(m - nn) * (h + 1) > UINT32_MAX - delta) return 0;
        delta += (m - nn) * (uint32_t)(h + 1);
        nn = m;
        for (size_t j = 0; j < n; j++) {
            if (in[j] < nn && ++delta == 0) return 0;
            if (in[j] == nn) {
                uint32_t q = delta;
                for (uint32_t k = 36;; k += 36) {
                    uint32_t t = k <= bias ? 1 : k >= bias + 26 ? 26 : k - bias;
                    if (q < t) break;
                    uint32_t d = t + (q - t) % (36 - t);
                    if (o >= outMax) return 0;
                    out[o++] = (char)(d < 26 ? 'a' + d : '0' + d - 26);
                    q = (q - t) / (36 - t);
                }
                if (o >= outMax) return 0;
                out[o++] = (char)(q < 26 ? 'a' + q : '0' + q - 26);
                bias = MSBDPunyAdapt(delta, (uint32_t)(h + 1), h == b);
                delta = 0;
                h++;
            }
        }
        delta++; nn++;
    }
    *outLen = o;
    return 1;
}
// A plain dotted IPv4 address (four decimal parts 0-255, no leading zeros).
static inline BOOL MSBDWebAppIsIPv4(NSString *h) {
    NSArray<NSString *> *p = [h componentsSeparatedByString:@"."];
    if (p.count != 4) return NO;
    for (NSString *x in p) {
        if (!x.length || x.length > 3 || (x.length > 1 && [x hasPrefix:@"0"])) return NO;
        for (NSUInteger i = 0; i < x.length; i++) { unichar c = [x characterAtIndex:i]; if (c < '0' || c > '9') return NO; }
        if (x.intValue > 255) return NO;
    }
    return YES;
}
// One host as the engine and our rules compare it: ASCII lowercase, each international label as "xn--" punycode (after the compatibility
// mapping and lower case a browser applies: full-width letters become plain ones, ideographic full stops become dots), one trailing dot taken
// away. nil: not a host a web app may have (empty or ".." labels, a label over 63 or a host over 253 characters, anything but letters, digits
// and inner hyphens -- so no "%", "@", ":", "/", "\", spaces, invisible or format characters --, a numeric last label that is not a plain IPv4).
static inline NSString *MSBDWebAppHostASCII(NSString *host) {
    if (![host isKindOfClass:[NSString class]] || !host.length || host.length > 1024) return nil;
    NSMutableString *m = [host mutableCopy];
    for (NSString *dot in @[@"。", @"．", @"｡"]) [m replaceOccurrencesOfString:dot withString:@"." options:0 range:NSMakeRange(0, m.length)];
    NSString *s = [[[m precomposedStringWithCompatibilityMapping] lowercaseString] precomposedStringWithCompatibilityMapping];
    if ([s hasSuffix:@"."]) s = [s substringToIndex:s.length - 1];
    if (!s.length) return nil;
    NSMutableCharacterSet *letters = [[NSCharacterSet alphanumericCharacterSet] mutableCopy];
    [letters formUnionWithCharacterSet:[NSCharacterSet nonBaseCharacterSet]];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *label in [s componentsSeparatedByString:@"."]) {
        if (!label.length) return nil;
        __block BOOL ascii = YES, bad = NO;
        NSMutableData *cps = [NSMutableData data];
        [label enumerateSubstringsInRange:NSMakeRange(0, label.length) options:NSStringEnumerationByComposedCharacterSequences
                               usingBlock:^(NSString *ch, NSRange r, NSRange er, BOOL *stop) {
            for (NSUInteger i = 0; i < ch.length; i++) {
                uint32_t c = [ch characterAtIndex:i];
                if (CFStringIsSurrogateHighCharacter((UniChar)c) && i + 1 < ch.length && CFStringIsSurrogateLowCharacter([ch characterAtIndex:i + 1])) {
                    c = CFStringGetLongCharacterForSurrogatePair((UniChar)c, [ch characterAtIndex:i + 1]); i++;
                } else if (CFStringIsSurrogateHighCharacter((UniChar)c) || CFStringIsSurrogateLowCharacter((UniChar)c)) { bad = YES; *stop = YES; return; }
                if (c < 0x80) {
                    if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-')) { bad = YES; *stop = YES; return; }
                } else {
                    ascii = NO;
                    if (![letters longCharacterIsMember:c]) { bad = YES; *stop = YES; return; }
                }
                [cps appendBytes:&c length:sizeof c];
            }
        }];
        if (bad) return nil;
        NSString *a = label;
        if (!ascii) {
            char buf[64]; size_t len = 0;
            if (!MSBDPunyEncode(cps.bytes, cps.length / sizeof(uint32_t), buf, sizeof buf, &len) || len + 4 > 63) return nil;
            a = [@"xn--" stringByAppendingString:[[NSString alloc] initWithBytes:buf length:len encoding:NSASCIIStringEncoding]];
        }
        if (a.length > 63 || [a hasPrefix:@"-"] || [a hasSuffix:@"-"]) return nil;
        [out addObject:a];
    }
    NSString *r = [out componentsJoinedByString:@"."];
    if (r.length > 253) return nil;
    NSString *last = out.lastObject;
    BOOL numeric = YES;
    for (NSUInteger i = 0; i < last.length; i++) { unichar c = [last characterAtIndex:i]; if (c < '0' || c > '9') { numeric = NO; break; } }
    if ((numeric || [last hasPrefix:@"0x"]) && !MSBDWebAppIsIPv4(r)) return nil;
    return r;
}
// The host has an international label (Settings shows it as the engine does, "xn--", next to the name the person typed).
static inline BOOL MSBDWebAppHostIsIDN(NSString *asciiHost) {
    for (NSString *l in [asciiHost componentsSeparatedByString:@"."]) if ([l hasPrefix:@"xn--"]) return YES;
    return NO;
}

// ---- registrable domains (a small part of the Public Suffix List) ----------------------------------------------------------------------------
// Shared-hosting suffixes (the list's private section): each site under one of them is its own registrable domain (kt.github.io).
static const char *const kMSBDWebAppHostingSuffixes[] = {
    "github.io", "gitlab.io", "herokuapp.com", "netlify.app", "vercel.app", "pages.dev", "workers.dev", "web.app", "firebaseapp.com",
    "appspot.com", "blogspot.com", "azurewebsites.net", "cloudfront.net", "glitch.me", "onrender.com", "fly.dev", "surge.sh", "now.sh",
    "neocities.org", NULL };
// Generic second levels under a 2-letter country domain (co.uk, com.au, ne.jp, gob.mx ...).
static const char *const kMSBDWebAppGenericSecondLevels[] = {
    "ac", "co", "com", "edu", "go", "gob", "gov", "ltd", "mil", "ne", "net", "nic", "nom", "or", "org", "plc", "sch", NULL };
static inline BOOL MSBDWebAppInList(const char *const *list, NSString *s) {
    const char *u = s.UTF8String;
    for (const char *const *p = list; u && *p; p++) if (!strcmp(*p, u)) return YES;
    return NO;
}
// How many labels at the end of `labels` are a public suffix.
static inline NSUInteger MSBDWebAppSuffixLabels(NSArray<NSString *> *labels) {
    NSUInteger n = labels.count;
    for (NSUInteger k = MIN(n, (NSUInteger)3); k >= 2; k--) {
        NSString *tail = [[labels subarrayWithRange:NSMakeRange(n - k, k)] componentsJoinedByString:@"."];
        if (MSBDWebAppInList(kMSBDWebAppHostingSuffixes, tail)) return k;
    }
    if (n >= 2 && labels[n - 1].length == 2 && MSBDWebAppInList(kMSBDWebAppGenericSecondLevels, labels[n - 2])) return 2;
    return 1;
}
// The registrable domain of an ASCII host (MSBDWebAppHostASCII's), or nil: an IPv4 address, a one-label host, or a public suffix itself.
static inline NSString *MSBDWebAppRegistrableDomain(NSString *asciiHost) {
    if (!asciiHost.length || MSBDWebAppIsIPv4(asciiHost)) return nil;
    NSArray<NSString *> *labels = [asciiHost componentsSeparatedByString:@"."];
    NSUInteger k = MSBDWebAppSuffixLabels(labels);
    if (labels.count <= k) return nil;
    return [[labels subarrayWithRange:NSMakeRange(labels.count - k - 1, k + 1)] componentsJoinedByString:@"."];
}

// ---- the start address ----------------------------------------------------------------------------------------------------------------------
// What the person typed (or Add to Dock read), as the one address the web app starts at: "https://<ascii host>[:port]<path>[?query][#fragment]".
// No scheme: https. http: upgraded (*upgraded = YES; port 80 becomes https's own). Any other scheme, a user name, an IPv6 literal, a backslash,
// spaces or control characters: nil and *why (a sentence for the sheet). The address must read back through Foundation's parser with the same
// host and port (the fork reads it with URLComponents).
static inline NSString *MSBDWebAppStartURL(NSString *input, BOOL *upgraded, NSString **why) {
    if (upgraded) *upgraded = NO;
    if (why) *why = nil;
#define MSBD_WA_NO(text) do { if (why) *why = text; return nil; } while (0)
    if (![input isKindOfClass:[NSString class]]) MSBD_WA_NO(@"Type the website’s address.");
    NSString *s = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!s.length) MSBD_WA_NO(@"Type the website’s address.");
    if (s.length > 2048) MSBD_WA_NO(@"That address is too long.");
    NSMutableCharacterSet *forbidden = [[NSCharacterSet whitespaceAndNewlineCharacterSet] mutableCopy];
    [forbidden formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];
    [forbidden formUnionWithCharacterSet:[NSCharacterSet illegalCharacterSet]];
    [forbidden addCharactersInString:@"\\"];
    if ([s rangeOfCharacterFromSet:forbidden].location != NSNotFound) MSBD_WA_NO(@"That isn’t a website’s address.");
    NSString *scheme = @"https", *rest = s;
    NSRange sep = [s rangeOfString:@"://"];
    if (sep.location != NSNotFound) {
        scheme = [[s substringToIndex:sep.location] lowercaseString];
        rest = [s substringFromIndex:NSMaxRange(sep)];
    } else {
        NSRange colon = [s rangeOfString:@":"];
        NSRange slash = [s rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/?#"]];
        if (colon.location != NSNotFound && (slash.location == NSNotFound || colon.location < slash.location)) {
            NSString *after = [s substringFromIndex:colon.location + 1];
            NSUInteger d = 0;
            while (d < after.length && [after characterAtIndex:d] >= '0' && [after characterAtIndex:d] <= '9') d++;
            BOOL port = d > 0 && (d == after.length || [@"/?#" rangeOfString:[after substringWithRange:NSMakeRange(d, 1)]].location != NSNotFound);
            if (!port) MSBD_WA_NO(@"Only website addresses (https://) can become web apps.");
        }
    }
    if ([scheme isEqualToString:@"http"]) { if (upgraded) *upgraded = YES; }
    else if (![scheme isEqualToString:@"https"]) MSBD_WA_NO(@"Only website addresses (https://) can become web apps.");
    NSUInteger end = [rest rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/?#"]].location;
    NSString *authority = end == NSNotFound ? rest : [rest substringToIndex:end];
    NSString *tail = end == NSNotFound ? @"" : [rest substringFromIndex:end];
    if (!authority.length) MSBD_WA_NO(@"That address has no website name.");
    if ([authority rangeOfString:@"@"].location != NSNotFound) MSBD_WA_NO(@"Addresses with a user name can’t become web apps.");
    if ([authority hasPrefix:@"["]) MSBD_WA_NO(@"Use the website’s name instead of its IP address.");
    NSString *hostPart = authority, *portPart = nil;
    NSRange lastColon = [authority rangeOfString:@":" options:NSBackwardsSearch];
    if (lastColon.location != NSNotFound) { hostPart = [authority substringToIndex:lastColon.location]; portPart = [authority substringFromIndex:lastColon.location + 1]; }
    long port = 0;
    if (portPart.length) {
        if (portPart.length > 5) MSBD_WA_NO(@"That address has a port that doesn’t exist.");
        for (NSUInteger i = 0; i < portPart.length; i++) { unichar c = [portPart characterAtIndex:i]; if (c < '0' || c > '9') MSBD_WA_NO(@"That address has a port that doesn’t exist."); }
        port = portPart.integerValue;
        if (port < 1 || port > 65535) MSBD_WA_NO(@"That address has a port that doesn’t exist.");
        if (port == 443 || ([scheme isEqualToString:@"http"] && port == 80)) port = 0;
    }
    NSString *host = MSBDWebAppHostASCII(hostPart);
    if (!host) MSBD_WA_NO(@"That isn’t a website’s address.");
    if (!MSBDWebAppIsIPv4(host) && ![host containsString:@"."]) MSBD_WA_NO(@"Type the website’s full address (for example example.com).");
    NSMutableCharacterSet *keep = [NSMutableCharacterSet characterSetWithRange:NSMakeRange(0x21, 0x7e - 0x21 + 1)];
    NSString *t = [tail stringByAddingPercentEncodingWithAllowedCharacters:keep];
    if (!t) MSBD_WA_NO(@"That isn’t a website’s address.");
    if (!t.length || ![t hasPrefix:@"/"]) t = [@"/" stringByAppendingString:t];
    NSString *url = port ? [NSString stringWithFormat:@"https://%@:%ld%@", host, port, t] : [NSString stringWithFormat:@"https://%@%@", host, t];
    NSURLComponents *c = [NSURLComponents componentsWithString:url];
    if (!c || ![c.scheme isEqualToString:@"https"] || ![MSBDWebAppHostASCII(c.host) isEqualToString:host] || (c.port ? c.port.longValue : 0) != port || c.user || c.password)
        MSBD_WA_NO(@"That isn’t a website’s address.");
    return url;
#undef MSBD_WA_NO
}

// ---- scope ----------------------------------------------------------------------------------------------------------------------------------
// Hosts are compared after MSBDWebAppHostASCII: Foundation on newer systems gives URLComponents.host decoded ("bücher.de" for xn--bcher-kva.de);
// the fork reads both sides through URLComponents, so either spelling compares the same there.
// One scope entry, as the fork reads it: "<scheme>://[*.]<host>[:port]<path prefix>".
static inline long MSBDWebAppDefaultPort(NSString *scheme) { return [scheme isEqualToString:@"https"] ? 443 : [scheme isEqualToString:@"http"] ? 80 : -1; }
static inline NSString *MSBDWebAppScopeRuleParse(NSString *entry, BOOL *subdomains, long *port, NSString **scheme, NSString **path) {
    if (![entry isKindOfClass:[NSString class]]) return nil;
    NSString *v = [entry stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSRange star = [v rangeOfString:@"://*."];
    *subdomains = star.location != NSNotFound;
    if (*subdomains) v = [v stringByReplacingCharactersInRange:star withString:@"://"];
    NSURLComponents *c = [NSURLComponents componentsWithString:v];
    NSString *sch = c.scheme.lowercaseString, *h = MSBDWebAppHostASCII(c.host);
    if (!c || !([sch isEqualToString:@"http"] || [sch isEqualToString:@"https"]) || !h.length) return nil;
    *scheme = sch;
    *port = c.port ? c.port.longValue : MSBDWebAppDefaultPort(sch);
    *path = c.percentEncodedPath.length ? c.percentEncodedPath : @"/";
    return h;
}
// The fork's test (SiteMode.ScopeRule.contains + SiteMode.contains): the address is inside one of the entries.
static inline BOOL MSBDWebAppScopeContains(NSArray *scope, NSString *url) {
    if (![scope isKindOfClass:[NSArray class]] || ![url isKindOfClass:[NSString class]]) return NO;
    NSURLComponents *u = [NSURLComponents componentsWithString:url];
    NSString *sch = u.scheme.lowercaseString, *h = MSBDWebAppHostASCII(u.host);
    if (!u || !sch || !h) return NO;
    long port = u.port ? u.port.longValue : MSBDWebAppDefaultPort(sch);
    NSString *path = u.percentEncodedPath.length ? u.percentEncodedPath : @"/";
    for (id e in scope) {
        BOOL sub = NO; long rp = 0; NSString *rs = nil, *rpath = nil;
        NSString *rh = MSBDWebAppScopeRuleParse(e, &sub, &rp, &rs, &rpath);
        if (!rh || ![sch isEqualToString:rs] || port != rp) continue;
        if (!([h isEqualToString:rh] || (sub && [h hasSuffix:[@"." stringByAppendingString:rh]]))) continue;
        if ([path hasPrefix:rpath]) return YES;
    }
    return NO;
}
// The scope our tool writes for a start address (MSBDWebAppStartURL's form): its registrable domain and all below it, or its own origin.
static inline NSArray<NSString *> *MSBDWebAppScopeFor(NSString *startURL) {
    NSURLComponents *c = [NSURLComponents componentsWithString:startURL ?: @""];
    if (!c || ![c.scheme isEqualToString:@"https"] || !c.host.length) return nil;
    NSString *host = MSBDWebAppHostASCII(c.host);
    if (!host || ![startURL hasPrefix:[@"https://" stringByAppendingString:host]]) return nil;
    NSString *reg = MSBDWebAppRegistrableDomain(host);
    NSString *port = c.port ? [NSString stringWithFormat:@":%@", c.port] : @"";
    return @[ reg ? [NSString stringWithFormat:@"https://*.%@%@/", reg, port] : [NSString stringWithFormat:@"https://%@%@/", host, port] ];
}
// A scope entry the tool may write: https, an ASCII host in our form, a "*." host only at or under a registrable domain (never "*.com",
// "*.co.uk", "*.github.io"), a path that starts with "/".
static inline BOOL MSBDWebAppScopeEntryValid(id entry) {
    if (![entry isKindOfClass:[NSString class]] || [entry length] > 2048 || ![entry hasPrefix:@"https://"]) return NO;
    NSString *after = [entry substringFromIndex:8];
    NSUInteger end = [after rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/?#"]].location;
    if (end == NSNotFound || [after characterAtIndex:end] != '/') return NO;
    NSString *auth = [after substringToIndex:end], *rest = [after substringFromIndex:end];
    if ([rest rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"?#*"]].location != NSNotFound) return NO;
    BOOL sub = [auth hasPrefix:@"*."];
    if (sub) auth = [auth substringFromIndex:2];
    NSRange colon = [auth rangeOfString:@":"];
    NSString *host = colon.location == NSNotFound ? auth : [auth substringToIndex:colon.location];
    if (colon.location != NSNotFound) {
        NSString *p = [auth substringFromIndex:colon.location + 1];
        if (!p.length || p.length > 5 || [p hasPrefix:@"0"] || [p rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location != NSNotFound) return NO;
        if (p.integerValue < 1 || p.integerValue > 65535 || p.integerValue == 443) return NO;
    }
    NSString *ascii = MSBDWebAppHostASCII(host);
    if (!ascii || ![ascii isEqualToString:host]) return NO;
    if (sub && !MSBDWebAppRegistrableDomain(host)) return NO;
    if (!sub && !MSBDWebAppIsIPv4(host) && ![host containsString:@"."]) return NO;
    BOOL s2 = NO; long rp = 0; NSString *rs = nil, *rpath = nil;
    return MSBDWebAppScopeRuleParse(entry, &s2, &rp, &rs, &rpath) != nil && s2 == sub && [rpath isEqualToString:rest];
}

// ---- identity providers ---------------------------------------------------------------------------------------------------------------------
static const char *const kMSBDWebAppIdentityProviders[] = { "accounts.google.com", "appleid.apple.com", "login.microsoftonline.com", NULL };
// A sign-in host whose pages stay in the app: exactly one of the providers or of the pack's signInHosts (no "*", no host under or around one).
static inline BOOL MSBDWebAppIsIdentityProvider(NSString *host, NSArray *packSignInHosts) {
    NSString *h = MSBDWebAppHostASCII(host);
    if (!h || MSBDWebAppIsIPv4(h)) return NO;
    if (MSBDWebAppInList(kMSBDWebAppIdentityProviders, h)) return YES;
    if (![packSignInHosts isKindOfClass:[NSArray class]]) return NO;
    for (id p in packSignInHosts) {
        if (![p isKindOfClass:[NSString class]] || [p rangeOfString:@"*"].location != NSNotFound) continue;
        NSString *ph = MSBDWebAppHostASCII(p);
        if (ph && [ph isEqualToString:p] && MSBDWebAppRegistrableDomain(ph) && [ph isEqualToString:h]) return YES;
    }
    return NO;
}

// ---- the engine: Gecko, and when the iPad's own WebKit may be offered (plan 3.3) ---------------------------------------------------------------
typedef NS_ENUM(int, MSBDWebAppProbe) {
    MSBDWebAppProbeNotRun = 0,      // the tool has not launched the pinned runtime on this iPad yet
    MSBDWebAppProbeStarted = 1,     // the runtime started and drew a page (M0 / the tool's probe verb)
    MSBDWebAppProbeFailed = 2,      // it did not start
};
typedef NS_ENUM(int, MSBDWebAppFallbackReason) {
    MSBDWebAppFallbackNone = 0,
    MSBDWebAppFallbackRuntimeFails = 1,   // 3.3 reason 1: the pinned runtime does not start on this iPad (the only engine there is WebKit)
    MSBDWebAppFallbackLowMemory = 2,      // 3.3 reason 2: a 2 GB iPad while the shared engine (L1) is not there
    MSBDWebAppFallbackSiteCompat = 3,     // 3.3 reason 3: the site is on the compatibility list (breaks on Gecko, works on WebKit)
};
typedef struct {
    BOOL webApps;                     // web apps can be made on this iPad at all
    BOOL gecko;                       // Gecko can run them (then it is the default, always)
    BOOL fallbackOffered;             // "Use the iPad's own web engine for this app" may be shown (only where WAF's host is installed)
    MSBDWebAppFallbackReason reason;
} MSBDWebAppEngineChoice;
static const uint64_t kMSBDWebAppTwoGBClassMB = 2560;   // physical memory below this is the 2 GB class (2 GB iPads report ~1.9-2.0 GB)
// Sites that break on Gecko and work on WebKit, by registrable domain (filled by device rows; empty today).
static const char *const kMSBDWebAppWebKitSites[] = { NULL };
static inline BOOL MSBDWebAppSiteNeedsWebKit(NSString *registrableDomain) {
    return registrableDomain.length && MSBDWebAppInList(kMSBDWebAppWebKitSites, registrableDomain);
}
// iPadOS major version, physical memory (MB), the probe's result, whether the shared engine (L1) is in use, whether the site is on the list.
// 15.x: Gecko is the reason for the feature there, the fallback is never offered (a failed probe means no web apps). Below 15: none.
// 16 and later: a failed probe makes WebKit the only engine (reason 1); otherwise Gecko, with the fallback offered for reason 2 or 3. Not a
// reason: YouTube-class sites on 2 GB, any iPad with 4 GB or more.
static inline MSBDWebAppEngineChoice MSBDWebAppEngineFor(int osMajor, uint64_t ramMB, MSBDWebAppProbe probe, BOOL sharedEngine, BOOL siteOnList) {
    MSBDWebAppEngineChoice r = { NO, NO, NO, MSBDWebAppFallbackNone };
    if (osMajor < 15) return r;
    if (osMajor == 15) { r.webApps = r.gecko = probe != MSBDWebAppProbeFailed; return r; }
    r.webApps = YES;
    if (probe == MSBDWebAppProbeFailed) { r.fallbackOffered = YES; r.reason = MSBDWebAppFallbackRuntimeFails; return r; }
    r.gecko = YES;
    if (ramMB > 0 && ramMB < kMSBDWebAppTwoGBClassMB && !sharedEngine) { r.fallbackOffered = YES; r.reason = MSBDWebAppFallbackLowMemory; }
    else if (siteOnList) { r.fallbackOffered = YES; r.reason = MSBDWebAppFallbackSiteCompat; }
    return r;
}

// ---- the app's Info.plist: what our tool writes into SiteMode ---------------------------------------------------------------------------------
#define kMSBDWebAppSiteModeKey "SiteMode"
// Keys our tool writes (the fork reads them): StartURL, Scope, BlockTrackers ("standard" | "strict"; L4's per-app key).
static inline BOOL MSBDWebAppSiteModeKeyWritable(id key) {
    return [key isKindOfClass:[NSString class]] && ([key isEqualToString:@"StartURL"] || [key isEqualToString:@"Scope"] || [key isEqualToString:@"BlockTrackers"]);
}
// Test-only keys (the fork's debug pages, about:memory / about:processes): set only by hand on a lane's test copy, never by our tool.
static inline BOOL MSBDWebAppSiteModeKeyTestOnly(id key) {
    return [key isKindOfClass:[NSString class]] && [key isEqualToString:@"DebugPages"];
}
static inline BOOL MSBDWebAppTrackersValid(id v) {
    return [v isKindOfClass:[NSString class]] && ([v isEqualToString:@"standard"] || [v isEqualToString:@"strict"]);
}
