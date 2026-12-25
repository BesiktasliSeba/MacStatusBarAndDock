// WebAppLinks.h -- Web Apps (1.9.0, F9; 273c / 273d): a link a web app hands to the browser opens in Reynard when Reynard is installed AND starts,
// otherwise in the default browser (Safari), on every iPadOS (KT, 15 Dec: Reynard first, Safari is increasingly broken on older iPadOS).
// Foundation only, so the Mac test (tools/test-webapplinks.sh) runs this very code; statusbar/MSBDWebAppLinks.m is SpringBoard's side (it reads
// SpringBoard's facts for these rules and acts).
//
//  - Why SpringBoard decides, not the web app: the app layer up to wa1d opened reynard://open?url= itself and took the open's success for "shown".
//    On a 2 GB test iPad (16.7.7) Reynard 0.13.1 is installed but cannot start (a TrollStore JIT launch that no longer works there): its process joined
//    the desktop and ended 0.37 s later, the open had succeeded, and the link was lost with nothing on screen (273c root cause). Only SpringBoard sees
//    whether Reynard's process really came up and stayed. The app layer now hands the plain URL to the system (SiteMode.openOutside); SpringBoard
//    takes that request (MSBDWebLinkTaken) and opens it itself: Reynard (watched, MSBDWebLinkWatchVerdict), else the default browser.
//  - Reynard's own form is reynard://open?url=<percent-encoded URL>: its SceneDelegate (0.22.1 2222a37, the same in 0.25.1 b23e5be and 0.26.0 a61e151) reads the scheme and the first "url" query
//    item only, never the host (so the "open-url" form one older Reynard used works too). The older app layer's request (reynard://...?url=<http(s)>) is taken the
//    same way, so a tweak with this file fixes links of a web app whose app layer is still the older one.
//  - A Reynard that failed to start twice in a row is remembered for the same install, for ten minutes: later links go straight to the browser without
//    the wait, then one link tries Reynard again. A new install or an update of Reynard (another install identity) tries it at once. (Up to 1.9.4 one
//    failure counted, until SpringBoard started again. But an end of its process, or no start in 3 s, also has harmless reasons: memory, Reynard quit,
//    the user back on the Home Screen or the iPad locked meanwhile. One of these, and every later link went to the default browser.)
#pragma once
#import <Foundation/Foundation.h>
#include "WebAppsRule.h"

#define kMSBDReynardBundleIDLinks "com.minh-ton.Reynard"
#define kMSBDReynardLinkScheme    "reynard"
#define kMSBDWebLinkWaitSeconds   3.0    // Reynard's time to be running in front after the open (273c: about 3 s)
#define kMSBDWebLinkPollSeconds   0.25   // how often its process is read meanwhile
#define kMSBDWebLinkForgetSeconds 600.0  // two failed starts in a row are remembered this long

// An http(s) URL with a host: the only links this path takes (no file:, data:, javascript:, mailto:, tel:, other apps' schemes).
static inline BOOL MSBDWebLinkIsWebURL(NSURL *u) {
    if (![u isKindOfClass:[NSURL class]]) return NO;
    NSString *s = u.scheme.lowercaseString;
    return ([s isEqualToString:@"http"] || [s isEqualToString:@"https"]) && u.host.length > 0;
}

// The web URL an open request carries: an http(s) payload itself; Reynard's own form (scheme reynard, the first "url" query item, any host) the URL
// inside when that is http(s). Anything else: nil, and the request goes its own way as before.
static inline NSURL *MSBDWebLinkURLOfPayload(NSURL *payload) {
    if (![payload isKindOfClass:[NSURL class]]) return nil;
    if (MSBDWebLinkIsWebURL(payload)) return payload;
    if (![payload.scheme.lowercaseString isEqualToString:@kMSBDReynardLinkScheme]) return nil;
    NSURLComponents *c = [NSURLComponents componentsWithURL:payload resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem *i in c.queryItems) {
        if (![i.name isEqualToString:@"url"]) continue;
        NSURL *u = i.value.length ? [NSURL URLWithString:i.value] : nil;   // (the first url item decides, as Reynard reads it)
        return MSBDWebLinkIsWebURL(u) ? u : nil;
    }
    return nil;
}

// Who asked for an open request, as a web app id when it was a web app: the request's requester name (StatusBar.x DMOriginName: its bundle id,
// else its process name) when that is a web app id or a web app's executable name (WebApp-<the id's 16 hex digits>, msbdwebapp's ExecName); else
// the request's source application (UIKit's UIApplicationLaunchOptionsSourceApplicationKey in its payload options) when that is a web app id. An
// app's UIApplication open goes through LaunchServices, so SpringBoard's requester is lsd, asking on the app's behalf (StatusBar.x's comment:
// "a link tapped in Safari ... origin lsd"); the source application names the app (SpringBoard decides later whether the target may see it,
// -[SBApplication shouldReceiveSourceApplicationContextFromOriginatingApplication:]). Else the requester name as it is.
static inline NSString *MSBDWebLinkRequester(NSString *originName, id sourceApp) {
    if (MSBDWebAppIsID(originName)) return originName;
    if ([originName isKindOfClass:[NSString class]] && [originName hasPrefix:@"WebApp-"]) {
        NSString *id_ = [@kMSBDWebAppIDPrefix stringByAppendingString:[originName substringFromIndex:7]];
        if (MSBDWebAppIsID(id_)) return id_;
    }
    if (MSBDWebAppIsID(sourceApp)) return sourceApp;
    return [originName isKindOfClass:[NSString class]] ? originName : nil;
}

// A request this path takes: asked for by a web app itself (MSBDWebLinkRequester above gives a web app id), for another app, not a launch in the
// background, carrying a web URL (above). Returns that URL, else nil. Requests of SpringBoard itself (its own opens below), of the browsers and of
// any other app are never taken.
static inline NSURL *MSBDWebLinkTaken(NSString *requester, NSString *target, NSURL *payload, BOOL background) {
    if (background || !MSBDWebAppIsID(requester)) return nil;
    if ([target isKindOfClass:[NSString class]] && [target isEqualToString:requester]) return nil;
    return MSBDWebLinkURLOfPayload(payload);
}

// Reynard's form of a web URL: reynard://open?url=<the whole URL, percent-encoded but for unreserved characters>.
static inline NSURL *MSBDWebLinkReynardURL(NSURL *web) {
    if (!MSBDWebLinkIsWebURL(web)) return nil;
    NSCharacterSet *keep = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    NSString *enc = [web.absoluteString stringByAddingPercentEncodingWithAllowedCharacters:keep];
    return enc.length ? [NSURL URLWithString:[@kMSBDReynardLinkScheme "://open?url=" stringByAppendingString:enc]] : nil;
}

// Failed starts in a row of the install `current`, this one included: `row` so far, seen for the install `failedFor`, the last one `since` seconds ago.
// A single one is forgotten after ten minutes; an install that failed twice in a row stays known (one try every ten minutes, not two). This link was
// opened `elapsed` seconds ago: before the last failure was seen (two taps on a link, a page that opens two) it is the same failed start, counted once.
static inline int MSBDWebLinkFailedRow(NSString *failedFor, NSString *current, int row, double since, double elapsed) {
    if (!failedFor || ![failedFor isEqualToString:current ?: @""]) return 1;
    if (elapsed >= since) return row;
    return row >= 2 || (since >= 0 && since < kMSBDWebLinkForgetSeconds) ? row + 1 : 1;
}
// The install the next link does not try: the one that failed twice in a row, for ten minutes after the last time; else nil.
static inline NSString *MSBDWebLinkSkips(NSString *failedFor, int row, double since) {
    return row >= 2 && since >= 0 && since < kMSBDWebLinkForgetSeconds ? failedFor : nil;
}

typedef NS_ENUM(int, MSBDWebLinkRoute) { MSBDWebLinkToBrowser = 0, MSBDWebLinkToReynard = 1 };
// Where a link goes: Reynard when SpringBoard knows the app (installed) and it is not skipped after failed starts of this same install (failedFor:
// MSBDWebLinkSkips; current: the install now). Else the default browser.
static inline MSBDWebLinkRoute MSBDWebLinkRouteFor(BOOL reynardInstalled, NSString *current, NSString *failedFor) {
    if (!reynardInstalled) return MSBDWebLinkToBrowser;
    if (failedFor && [failedFor isEqualToString:current ?: @""]) return MSBDWebLinkToBrowser;
    return MSBDWebLinkToReynard;
}

typedef NS_ENUM(int, MSBDWebLinkWatch) { MSBDWebLinkWaiting = 0, MSBDWebLinkStarted = 1, MSBDWebLinkFailed = 2 };
// Reynard's start, read every kMSBDWebLinkPollSeconds after SpringBoard's open of the link:
//  - the open refused (no app took reynard://): failed at once;
//  - its process seen and then gone or replaced (firstPid: the first one seen): failed at once -- the 2 GB test iPad's "ended, no exit status" 0.37 s
//    after it joined the desktop;
//  - at `wait` s: started when its process is alive and in front or running; failed otherwise (it never came, or hangs suspended).
// The open's own answer never says "started": an app that cannot start still made the open succeed (the cause of 273c).
static inline MSBDWebLinkWatch MSBDWebLinkWatchVerdict(double elapsed, double wait, BOOL openRefused, int firstPid, int pid, BOOL onScreen,
                                                      int taskRunning) {
    if (openRefused) return MSBDWebLinkFailed;
    if (firstPid > 0 && pid != firstPid) return MSBDWebLinkFailed;
    if (elapsed < wait) return MSBDWebLinkWaiting;
    return (pid > 0 && (onScreen || taskRunning == 1)) ? MSBDWebLinkStarted : MSBDWebLinkFailed;
}
