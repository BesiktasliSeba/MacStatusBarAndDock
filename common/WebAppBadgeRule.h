// WebAppBadgeRule.h -- Web Apps: pure rules for the icon badge, the notification permission state and the fields of a page's notification.
// Foundation and WebAppsRule.h only: no UIKit, no UserNotifications, no Gecko call. Used by the web app's own process (570:
// appbridge/WebAppNotify.m, behind the web app's Notifications and Badges switch). The Mac test (tools/test-webappbadge.sh) runs this very code.
//
//  - A badge value: 0 clears the app icon's badge, 1..99 shows that number, more than 99 shows "99+" (count 99, overflow). The count a site
//    puts in front of its page title ("(3) Inbox", "[12] Mail", "(99+)") and the Badging API (navigator.setAppBadge / clearAppBadge) both end
//    in one such value; an explicit API call wins over the title while the site uses the API, so clearAppBadge() also stops a title count
//    from bringing the badge back. Every badge helper normalizes raw structs via MSBDWebAppBadgeMake.
//  - Notification permission: one decision per web app, asked once (the system's own prompt for the app's bundle id on first ask; one in-app
//    prompt if the user later cleared website data while the system kept authorization). A page asking again never prompts twice, a late or
//    repeated answer changes nothing, an aborted prompt returns to NotAsked instead of wedging or denying, Delete Web App / Clear Website Data
//    forget the app's decision without re-sync silently undoing Clear Website Data or an explicit denial, and delivery requires both an allowed
//    app state and authorized system status.
//  - A page's notification fields are untrusted text: control characters, line breaks and invisible format controls never reach the banner
//    (even paired with combining marks), unpaired surrogates are dropped before hidden-character removal so pairs cannot be smuggled across
//    them, scanning is bounded against huge payloads, text is cut on composed characters within fixed character and UTF-8 byte caps, and both
//    the tap target and the fallback start URL must be valid bounded https addresses inside the web app's scope with no credentials or path
//    traversal segments.
#ifndef MSBD_WEBAPPBADGERULE_H
#define MSBD_WEBAPPBADGERULE_H
#import <Foundation/Foundation.h>
#include <stdint.h>
#include <string.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-parameter"   // (WebAppsRule.h's host parser block: untouched, shared with the other Web Apps tests)
#include "WebAppsRule.h"
#pragma clang diagnostic pop

// ---- badge value ------------------------------------------------------------------------------------------------------------------------------
#define kMSBDWebAppBadgeMax 99
typedef struct {
    int count;      // 0 clears the icon badge; 1..kMSBDWebAppBadgeMax is the number shown
    BOOL overflow;  // YES: more than kMSBDWebAppBadgeMax, shown as "99+" (count is kMSBDWebAppBadgeMax); only possible at the cap
} MSBDWebAppBadge;

static inline MSBDWebAppBadge MSBDWebAppBadgeMake(int count, BOOL overflow) {
    MSBDWebAppBadge b;
    if (count < 0) { count = 0; overflow = NO; }
    if (count > kMSBDWebAppBadgeMax) { count = kMSBDWebAppBadgeMax; overflow = YES; }
    if (count < kMSBDWebAppBadgeMax) overflow = NO;
    b.count = count;
    b.overflow = overflow ? YES : NO;
    return b;
}
static inline MSBDWebAppBadge MSBDWebAppBadgeClear(void) {
    MSBDWebAppBadge b = { 0, NO };
    return b;
}
// No-argument navigator.setAppBadge() flag badge (maps to 1 on iPadOS's integer badge API).
static inline MSBDWebAppBadge MSBDWebAppBadgeFlag(void) {
    return MSBDWebAppBadgeMake(1, NO);
}
static inline BOOL MSBDWebAppBadgeIsClear(MSBDWebAppBadge b) {
    return MSBDWebAppBadgeMake(b.count, b.overflow).count == 0;
}
static inline BOOL MSBDWebAppBadgeEqual(MSBDWebAppBadge a, MSBDWebAppBadge b) {
    a = MSBDWebAppBadgeMake(a.count, a.overflow);
    b = MSBDWebAppBadgeMake(b.count, b.overflow);
    return a.count == b.count && a.overflow == b.overflow;
}
// A signed count a site gives the Badging API (setAppBadge's number): 0 or less clears, more than 99 clamps to 99+.
static inline MSBDWebAppBadge MSBDWebAppBadgeFromNumber(long long n) {
    if (n <= 0) return MSBDWebAppBadgeClear();
    if (n > kMSBDWebAppBadgeMax) return MSBDWebAppBadgeMake(kMSBDWebAppBadgeMax, YES);
    return MSBDWebAppBadgeMake((int)n, NO);
}
// An unsigned 64-bit count (W3C Badging API unsigned long long parameter, including values above LLONG_MAX): 0 clears, >99 clamps to 99+.
static inline MSBDWebAppBadge MSBDWebAppBadgeFromUnsigned(uint64_t n) {
    if (n == 0) return MSBDWebAppBadgeClear();
    if (n > (uint64_t)kMSBDWebAppBadgeMax) return MSBDWebAppBadgeMake(kMSBDWebAppBadgeMax, YES);
    return MSBDWebAppBadgeMake((int)n, NO);
}
// The number for the app icon's badge (an NSInteger; 0 clears it).
static inline NSInteger MSBDWebAppBadgeIconNumber(MSBDWebAppBadge b) {
    b = MSBDWebAppBadgeMake(b.count, b.overflow);
    return (NSInteger)b.count;
}
// The text a UI shows for a badge: nil when clear, "1".."99", "99+" on overflow.
static inline NSString *MSBDWebAppBadgeText(MSBDWebAppBadge b) {
    b = MSBDWebAppBadgeMake(b.count, b.overflow);
    if (b.count <= 0) return nil;
    if (b.overflow) return @"99+";
    return [NSString stringWithFormat:@"%d", (int)b.count];
}

// ---- the count in front of a page title ---------------------------------------------------------------------------------------------------------
#define kMSBDWebAppTitleMaxLeadSpaces 8
#define kMSBDWebAppTitleMaxDigits 18
// Up to kMSBDWebAppTitleMaxLeadSpaces leading whitespace characters, then "(N)" or "[N]" (with optional "+" after the digits: "(99+)"),
// matching brackets, N ASCII digits of at most kMSBDWebAppTitleMaxDigits characters. Only the start of the title counts: "Inbox (3)" and
// "Report (2024)" are titles, not counts. "(0)" is a found count of 0 (clears the badge) and differs from no marker at all; "(0+)" is not a
// count. More than 99, or a "+" on 99 or more, is 99+. YES and *out set when a marker was found (else *out is clear and NO).
static inline BOOL MSBDWebAppTitleBadge(id title, MSBDWebAppBadge *out) {
    if (out) *out = MSBDWebAppBadgeClear();
    if (![title isKindOfClass:[NSString class]]) return NO;
    NSString *t = (NSString *)title;
    NSUInteger n = t.length, i = 0;
    NSCharacterSet *ws = [NSCharacterSet whitespaceCharacterSet];
    while (i < n && i < kMSBDWebAppTitleMaxLeadSpaces && [ws characterIsMember:[t characterAtIndex:i]]) i++;
    if (i >= n) return NO;
    unichar open = [t characterAtIndex:i];
    if (open != '(' && open != '[') return NO;
    unichar close = open == '(' ? ')' : ']';
    NSUInteger j = i + 1, digits = 0;
    long long value = 0;
    BOOL big = NO, plus = NO;
    while (j < n) {
        unichar c = [t characterAtIndex:j];
        if (c < '0' || c > '9') break;
        if (digits >= kMSBDWebAppTitleMaxDigits) return NO;
        digits++;
        if (!big) { value = value * 10 + (c - '0'); if (value > kMSBDWebAppBadgeMax) big = YES; }
        j++;
    }
    if (!digits) return NO;
    if (j < n && [t characterAtIndex:j] == '+') { plus = YES; j++; }
    if (j >= n || [t characterAtIndex:j] != close) return NO;
    if (plus && !big && value == 0) return NO;
    if (out) {
        if (big || value > kMSBDWebAppBadgeMax) *out = MSBDWebAppBadgeMake(kMSBDWebAppBadgeMax, YES);
        else *out = MSBDWebAppBadgeMake((int)value, plus);
    }
    return YES;
}

// The badge the app shows now. apiUsed: the site has called setAppBadge or clearAppBadge; api: its last value. titleFound / title: the last
// title parse (titleFound NO: the title has no marker or title badges are off, which does not clear an API badge). An API call wins; with
// none, a title marker counts; with neither the badge is clear, so a new page without a marker clears the previous page's title count.
static inline MSBDWebAppBadge MSBDWebAppBadgeEffective(MSBDWebAppBadge api, BOOL apiUsed, MSBDWebAppBadge title, BOOL titleFound) {
    if (apiUsed) return MSBDWebAppBadgeMake(api.count, api.overflow);
    if (titleFound) return MSBDWebAppBadgeMake(title.count, title.overflow);
    return MSBDWebAppBadgeClear();
}

// ---- notification permission ---------------------------------------------------------------------------------------------------------------------
typedef NS_ENUM(int, MSBDWebAppNotifyState) {
    MSBDWebAppNotifyNotAsked = 0,   // no prompt yet (or forgotten by Clear Website Data / Delete Web App)
    MSBDWebAppNotifyAsking = 1,     // a prompt for this web app is up
    MSBDWebAppNotifyGranted = 2,    // notifications allowed for this web app
    MSBDWebAppNotifyDenied = 3,     // the person said no, or Settings > Notifications is off
};
// The system's authorization status, as UNAuthorizationStatus reports it (the same numbers); these rules need no UserNotifications import.
typedef NS_ENUM(int, MSBDWebAppSystemAuth) {
    MSBDWebAppSystemAuthNotDetermined = 0,
    MSBDWebAppSystemAuthDenied = 1,
    MSBDWebAppSystemAuthAuthorized = 2,
    MSBDWebAppSystemAuthProvisional = 3,
    MSBDWebAppSystemAuthEphemeral = 4,
};
// Which prompt (if any) a site's requestPermission() should present.
typedef NS_ENUM(int, MSBDWebAppNotifyPromptKind) {
    MSBDWebAppNotifyPromptNone = 0,     // already decided, asking, or system Notifications off
    MSBDWebAppNotifyPromptSystem = 1,   // first ask for this bundle id: iPadOS's UNUserNotificationCenter prompt
    MSBDWebAppNotifyPromptInApp = 2,    // after Clear Website Data while system stayed authorized: one in-app prompt
};
static inline BOOL MSBDWebAppNotifySystemIsAuthorized(int systemStatus) {
    return systemStatus == MSBDWebAppSystemAuthAuthorized
        || systemStatus == MSBDWebAppSystemAuthProvisional
        || systemStatus == MSBDWebAppSystemAuthEphemeral;
}
static inline BOOL MSBDWebAppNotifyStateValid(int state) {
    return state >= MSBDWebAppNotifyNotAsked && state <= MSBDWebAppNotifyDenied;
}
// What the page sees as Notification.permission: "granted", "denied", or "default" (not asked, asking, or unknown).
static inline const char *MSBDWebAppNotifyPermissionName(int state) {
    return state == MSBDWebAppNotifyGranted ? "granted" : state == MSBDWebAppNotifyDenied ? "denied" : "default";
}
static inline BOOL MSBDWebAppNotifyDelivers(int state) { return state == MSBDWebAppNotifyGranted; }
// Delivery-time check requiring both an allowed app state and an authorized system status.
static inline BOOL MSBDWebAppNotifyEffectiveDelivers(int state, int systemStatus) {
    return state == MSBDWebAppNotifyGranted && MSBDWebAppNotifySystemIsAuthorized(systemStatus);
}
static inline BOOL MSBDWebAppNotifyPrompts(int state) { return state == MSBDWebAppNotifyNotAsked; }
static inline int MSBDWebAppNotifyPromptKindFor(int state, int systemStatus) {
    if (state != MSBDWebAppNotifyNotAsked) return MSBDWebAppNotifyPromptNone;
    if (systemStatus == MSBDWebAppSystemAuthNotDetermined) return MSBDWebAppNotifyPromptSystem;
    if (MSBDWebAppNotifySystemIsAuthorized(systemStatus)) return MSBDWebAppNotifyPromptInApp;
    return MSBDWebAppNotifyPromptNone;
}
// One-time bootstrap of a missing mirror record from iPadOS's current UNAuthorizationStatus.
static inline int MSBDWebAppNotifyFromSystem(int systemStatus) {
    if (MSBDWebAppNotifySystemIsAuthorized(systemStatus)) return MSBDWebAppNotifyGranted;
    if (systemStatus == MSBDWebAppSystemAuthDenied) return MSBDWebAppNotifyDenied;
    return MSBDWebAppNotifyNotAsked;
}
// A page calls Notification.requestPermission(): only a first ask starts the prompt; the site is never asked twice.
static inline int MSBDWebAppNotifyRequested(int state) {
    if (!MSBDWebAppNotifyStateValid(state)) return MSBDWebAppNotifyNotAsked;
    return state == MSBDWebAppNotifyNotAsked ? MSBDWebAppNotifyAsking : state;
}
// The person's answer on the prompt (Allow / Don't Allow): only a state waiting on it changes; a late or repeated answer changes nothing.
static inline int MSBDWebAppNotifyAnswered(int state, BOOL allow) {
    if (!MSBDWebAppNotifyStateValid(state)) return MSBDWebAppNotifyNotAsked;
    if (state != MSBDWebAppNotifyAsking) return state;
    return allow ? MSBDWebAppNotifyGranted : MSBDWebAppNotifyDenied;
}
// The prompt failed (XPC/system error) or was dismissed without a decision: Asking returns to NotAsked instead of wedging or denying.
static inline int MSBDWebAppNotifyAborted(int state) {
    if (!MSBDWebAppNotifyStateValid(state)) return MSBDWebAppNotifyNotAsked;
    return state == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyNotAsked : state;
}
// The system's status for this web app read again (prevSystemStatus -> newSystemStatus):
//  - System Denied always denies (Settings > Notifications is off).
//  - System NotDetermined resets to NotAsked unless a prompt is currently Asking.
//  - System Authorized/Provisional/Ephemeral:
//      * Granted stays Granted;
//      * NotAsked stays NotAsked (so Clear Website Data is never silently undone on relaunch);
//      * Denied becomes Granted ONLY when the system itself moved from Denied to Authorized (user re-enabled Settings > Notifications),
//        never silently overriding an explicit in-app denial made while system auth remained Authorized;
//      * Asking becomes Granted ONLY when the system moved from NotDetermined to Authorized (system prompt resolved out of band),
//        keeping an in-app prompt in Asking until Answered.
//  - Unknown newSystemStatus leaves a valid state as it is (invalid state fails closed to NotAsked).
static inline int MSBDWebAppNotifySynced(int state, int prevSystemStatus, int newSystemStatus) {
    if (!MSBDWebAppNotifyStateValid(state)) state = MSBDWebAppNotifyNotAsked;
    if (newSystemStatus == MSBDWebAppSystemAuthDenied) return MSBDWebAppNotifyDenied;
    if (newSystemStatus == MSBDWebAppSystemAuthNotDetermined) {
        return state == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyAsking : MSBDWebAppNotifyNotAsked;
    }
    if (MSBDWebAppNotifySystemIsAuthorized(newSystemStatus)) {
        if (state == MSBDWebAppNotifyGranted) return MSBDWebAppNotifyGranted;
        if (state == MSBDWebAppNotifyDenied) {
            return prevSystemStatus == MSBDWebAppSystemAuthDenied ? MSBDWebAppNotifyGranted : MSBDWebAppNotifyDenied;
        }
        if (state == MSBDWebAppNotifyAsking) {
            return prevSystemStatus == MSBDWebAppSystemAuthNotDetermined ? MSBDWebAppNotifyGranted : MSBDWebAppNotifyAsking;
        }
        return MSBDWebAppNotifyNotAsked;
    }
    return state;
}
// Clear Website Data or Delete Web App: the app's permission record is forgotten; the next site request prompts again (system prompt for a
// new bundle id, or one in-app prompt if the system kept authorization for the existing bundle id).
static inline int MSBDWebAppNotifyCleared(int state) { (void)state; return MSBDWebAppNotifyNotAsked; }

// (570) What the web engine keeps for one website of the web app (its permission store: 0 nothing, the page may ask; 1 allowed; 2 refused), so
// that a page reads the web app's one answer: a website outside the web app's scope never gets one.
static inline int MSBDWebAppNotifySiteValue(int state, BOOL inScope) {
    if (!inScope) return 2;
    return state == MSBDWebAppNotifyGranted ? 1 : state == MSBDWebAppNotifyDenied ? 2 : 0;
}

// ---- a page's notification: cleaned, bounded fields and its tap target ----------------------------------------------------------------
#define kMSBDWebAppNotifyTitleMaxChars 120
#define kMSBDWebAppNotifyTitleMaxBytes 360
#define kMSBDWebAppNotifyBodyMaxChars 500
#define kMSBDWebAppNotifyBodyMaxBytes 1500
#define kMSBDWebAppNotifyTagMaxChars 64
#define kMSBDWebAppNotifyTagMaxBytes 192
#define kMSBDWebAppNotifyURLMaxBytes 2048
#define kMSBDWebAppNotifyMaxScanUnits 32768

// Invisible format controls that can reorder or hide text: soft hyphen, Arabic letter mark, zero-width space, bidi marks/overrides/isolates,
// word joiner, invisible math operators, BOM, interlinear annotation controls. ZWNJ (0x200C) and ZWJ (0x200D) stay for scripts and emoji.
static inline BOOL MSBDWebAppNotifyHiddenChar(unichar c) {
    return c == 0x00AD || c == 0x061C || c == 0x200B || c == 0x200E || c == 0x200F
        || (c >= 0x202A && c <= 0x202E) || (c >= 0x2060 && c <= 0x2064) || (c >= 0x2066 && c <= 0x2069)
        || c == 0xFEFF || (c >= 0xFFF9 && c <= 0xFFFB);
}
static inline BOOL MSBDWebAppNotifySpaceOrControl(unichar c, NSCharacterSet *ws) {
    return c <= 0x20 || (c >= 0x7F && c <= 0x9F) || c == 0x2028 || c == 0x2029 || [ws characterIsMember:c];
}
// One text field of a page's notification: unpaired UTF-16 surrogates are dropped first (so hidden characters cannot bridge two lone
// surrogates into a smuggled scalar); hidden BMP controls and standalone Unicode Tag scalars (outside a U+1F3F4 flag tag sequence) are
// removed; control characters, line breaks, line/paragraph separators and whitespace become collapsed single ASCII spaces with ends trimmed
// (never surviving inside combining-mark clusters); raw scanning and intermediate buffers are bounded against huge payloads; output is cut
// on composed characters within maxChars and maxBytes (UTF-8). nil, non-string, or zero cap: empty.
static inline NSString *MSBDWebAppNotifyCleanText(id text, NSUInteger maxChars, NSUInteger maxBytes) {
    if (![text isKindOfClass:[NSString class]] || maxChars == 0 || maxBytes == 0) return @"";
    NSString *s = (NSString *)text;
    NSUInteger totalLen = s.length;
    if (totalLen == 0) return @"";
    NSUInteger cleanCap = maxBytes <= (NSUIntegerMax - 64) / 4 ? maxBytes * 4 + 64 : NSUIntegerMax;
    NSUInteger rawLimit = cleanCap > kMSBDWebAppNotifyMaxScanUnits ? cleanCap : kMSBDWebAppNotifyMaxScanUnits;
    NSUInteger rawEnd = totalLen < rawLimit ? totalLen : rawLimit;
    NSUInteger initCap = rawEnd < 4096 ? rawEnd : 4096;
    if (initCap > cleanCap) initCap = cleanCap;
    NSMutableString *clean = [NSMutableString stringWithCapacity:initCap];
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    unichar raw[256], outBuf[512];
    NSUInteger pos = 0;
    BOOL hasNonSpace = NO, pendingCleanSpace = NO, inFlagSeq = NO;
    while (pos < rawEnd && clean.length < cleanCap) {
        NSUInteger take = rawEnd - pos;
        if (take > 256) take = 256;
        [s getCharacters:raw range:NSMakeRange(pos, take)];
        if (take > 1 && CFStringIsSurrogateHighCharacter(raw[take - 1]) && pos + take < rawEnd) take--;
        NSUInteger o = 0;
        for (NSUInteger k = 0; k < take && clean.length + o < cleanCap; k++) {
            unichar c = raw[k];
            if (CFStringIsSurrogateHighCharacter(c)) {
                if (k + 1 < take && CFStringIsSurrogateLowCharacter(raw[k + 1])) {
                    unichar lo = raw[++k];
                    uint32_t cp = 0x10000u + (((uint32_t)(c - 0xD800u) << 10) | (uint32_t)(lo - 0xDC00u));
                    if (cp >= 0xE0000u && cp <= 0xE007Fu) {
                        if (!inFlagSeq) continue;
                        if (cp == 0xE007Fu) inFlagSeq = NO;
                    } else {
                        inFlagSeq = (cp == 0x1F3F4u);
                    }
                    if (pendingCleanSpace) { outBuf[o++] = ' '; pendingCleanSpace = NO; }
                    outBuf[o++] = c;
                    outBuf[o++] = lo;
                    hasNonSpace = YES;
                } else {
                    inFlagSeq = NO;   // (unpaired high surrogate dropped before hidden-char stripping)
                }
                continue;
            }
            if (CFStringIsSurrogateLowCharacter(c)) {
                inFlagSeq = NO;       // (unpaired low surrogate dropped)
                continue;
            }
            inFlagSeq = NO;
            if (MSBDWebAppNotifyHiddenChar(c)) continue;
            if (MSBDWebAppNotifySpaceOrControl(c, ws)) {
                if (hasNonSpace) pendingCleanSpace = YES;
                continue;
            }
            if (pendingCleanSpace) { outBuf[o++] = ' '; pendingCleanSpace = NO; }
            outBuf[o++] = c;
            hasNonSpace = YES;
        }
        if (o > 0) CFStringAppendCharacters((CFMutableStringRef)clean, outBuf, (CFIndex)o);
        pos += take;
    }
    NSUInteger n = clean.length, i = 0, chars = 0, bytes = 0;
    BOOL pendingSpace = NO, any = NO;
    NSMutableString *out = [NSMutableString stringWithCapacity:n < 256 ? n : 256];
    while (i < n) {
        NSRange r = [clean rangeOfComposedCharacterSequenceAtIndex:i];
        if (r.length == 0 || NSMaxRange(r) > n) break;
        NSString *sub = [clean substringWithRange:r];
        i = NSMaxRange(r);
        if (sub.length == 1 && [sub characterAtIndex:0] == ' ') {
            if (any) pendingSpace = YES;
            continue;
        }
        if ([sub characterAtIndex:0] == ' ') {   // (combining mark attached to a collapsed space: keep the space separate)
            if (any) pendingSpace = YES;
            sub = [sub substringFromIndex:1];
            if (!sub.length) continue;
        }
        NSData *u = [sub dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
        if (!u.length) continue;
        NSUInteger addChars = pendingSpace ? 2 : 1, addBytes = u.length + (pendingSpace ? 1 : 0);
        if (addChars > maxChars - chars || addBytes > maxBytes - bytes) break;
        if (pendingSpace) { [out appendString:@" "]; chars++; bytes++; pendingSpace = NO; }
        [out appendString:sub];
        chars++; bytes += u.length; any = YES;
    }
    return [NSString stringWithString:out];
}
// Reject dot-segments ("." / "..", raw or percent-encoded %2e/%2E) and encoded backslashes (%5c/%5C) so path-scoped web apps cannot be
// escaped via "/app/../secret" or "/app/%2e%2e/secret".
static inline BOOL MSBDWebAppNotifyPathSafe(NSString *percentEncodedPath) {
    if (!percentEncodedPath.length) return YES;
    NSString *lower = percentEncodedPath.lowercaseString;
    if ([lower rangeOfString:@"%5c"].location != NSNotFound) return NO;
    for (NSString *seg in [lower componentsSeparatedByString:@"/"]) {
        if (!seg.length) continue;
        NSString *un = [seg stringByReplacingOccurrencesOfString:@"%2e" withString:@"."];
        if ([un isEqualToString:@"."] || [un isEqualToString:@".."]) return NO;
        if ([un rangeOfString:@"%2f"].location != NSNotFound) {
            for (NSString *sub in [un componentsSeparatedByString:@"%2f"]) {
                if ([sub isEqualToString:@"."] || [sub isEqualToString:@".."]) return NO;
            }
        }
    }
    return YES;
}
// Raw URL character pre-check (essential on iPadOS 17+ / macOS 14+ where NSURLComponents auto-encodes spaces, controls and backslashes).
static inline BOOL MSBDWebAppNotifyURLCharsOK(NSString *u) {
    if (![u isKindOfClass:[NSString class]] || !u.length) return NO;
    if ([u rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return NO;
    if ([u rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound) return NO;
    if ([u rangeOfCharacterFromSet:[NSCharacterSet illegalCharacterSet]].location != NSNotFound) return NO;
    if ([u rangeOfString:@"\\"].location != NSNotFound) return NO;
    for (NSUInteger i = 0; i < u.length; i++) {
        if (MSBDWebAppNotifyHiddenChar([u characterAtIndex:i])) return NO;
    }
    return YES;
}
// (570b) Whose notification it is: the engine names the website that sends one by its host and, unless it is 443, its port ("chat.example.com",
// "example.com:8443"), never with a folder, so an entry's folder does not count here. Nobody's name, or anything that is no such name: not ours.
static inline BOOL MSBDWebAppNotifySourceInScope(NSArray *scope, NSString *source) {
    if (![scope isKindOfClass:[NSArray class]] || ![source isKindOfClass:[NSString class]] || source.length > 512) return NO;
    NSRange colon = [source rangeOfString:@":"];
    NSString *digits = colon.location == NSNotFound ? @"443" : [source substringFromIndex:colon.location + 1];
    if (!digits.length || digits.length > 5 || [digits rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location != NSNotFound) return NO;
    NSString *host = MSBDWebAppHostASCII(colon.location == NSNotFound ? source : [source substringToIndex:colon.location]);
    if (!host.length) return NO;
    for (id e in scope) {
        BOOL sub = NO; long port = 0; NSString *scheme = nil, *folder = nil;
        NSString *h = MSBDWebAppScopeRuleParse(e, &sub, &port, &scheme, &folder);
        if (!h || ![scheme isEqualToString:@"https"] || port != digits.integerValue) continue;
        if ([host isEqualToString:h] || (sub && [host hasSuffix:[@"." stringByAppendingString:h]])) return YES;
    }
    return NO;
}
// A tap target (or fallback start URL): https only, valid UTF-8 within kMSBDWebAppNotifyURLMaxBytes bytes, no control/whitespace/illegal/
// hidden characters, no backslash, no user name or password, no dot-segment traversal, and inside the web app's scope (raw and standardized).
static inline BOOL MSBDWebAppNotifyURLUsable(id url, NSArray *scope) {
    if (![url isKindOfClass:[NSString class]]) return NO;
    NSString *u = (NSString *)url;
    if (!u.length || ![u hasPrefix:@"https://"]) return NO;
    NSData *utf8 = [u dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
    if (!utf8 || utf8.length == 0 || utf8.length > kMSBDWebAppNotifyURLMaxBytes) return NO;
    if (!MSBDWebAppNotifyURLCharsOK(u)) return NO;
    NSURLComponents *c = [NSURLComponents componentsWithString:u];
    if (!c || c.user || c.password || c.percentEncodedUser || c.percentEncodedPassword) return NO;
    if (!MSBDWebAppNotifyPathSafe(c.percentEncodedPath)) return NO;
    if (!MSBDWebAppScopeContains(scope, u)) return NO;
    NSURL *std = c.URL.standardizedURL;
    if (!std || !std.absoluteString.length || !MSBDWebAppScopeContains(scope, std.absoluteString)) return NO;
    return YES;
}
// Sanitizes one page notification into the fields the app posts. title/body/url/tag: what the page gave (any type); startURL: the app's
// start address; scope: its scope entries (MSBDWebAppScopeFor); appName: the app's name. YES and *outTitle/*outBody/*outURL/*outTag set
// (outTag is nil when the page gave no tag; all are nil on NO), or NO when the app's own start address does not satisfy
// MSBDWebAppNotifyURLUsable (nothing safe a tap could open). Title: the page's, else the app's name, else "Web App". URL: the page's
// address when usable, else startURL.
static inline BOOL MSBDWebAppNotifySanitize(id title, id body, id url, id tag, NSString *startURL, NSArray *scope, NSString *appName,
                                            NSString **outTitle, NSString **outBody, NSString **outURL, NSString **outTag) {
    if (outTitle) *outTitle = nil;
    if (outBody) *outBody = nil;
    if (outURL) *outURL = nil;
    if (outTag) *outTag = nil;
    NSString *start = MSBDWebAppNotifyURLUsable(startURL, scope) ? (NSString *)startURL : nil;
    if (!start) return NO;
    NSString *target = MSBDWebAppNotifyURLUsable(url, scope) ? (NSString *)url : start;
    NSString *t = MSBDWebAppNotifyCleanText(title, kMSBDWebAppNotifyTitleMaxChars, kMSBDWebAppNotifyTitleMaxBytes);
    if (!t.length) t = MSBDWebAppNotifyCleanText(appName, kMSBDWebAppNotifyTitleMaxChars, kMSBDWebAppNotifyTitleMaxBytes);
    if (!t.length) t = @"Web App";
    NSString *b = MSBDWebAppNotifyCleanText(body, kMSBDWebAppNotifyBodyMaxChars, kMSBDWebAppNotifyBodyMaxBytes);
    NSString *g = MSBDWebAppNotifyCleanText(tag, kMSBDWebAppNotifyTagMaxChars, kMSBDWebAppNotifyTagMaxBytes);
    if (outTitle) *outTitle = t;
    if (outBody) *outBody = b;
    if (outURL) *outURL = [NSString stringWithString:target];
    if (outTag) *outTag = g.length ? g : nil;
    return YES;
}
#endif
