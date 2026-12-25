// MSBDWebAppLinks.m -- Web Apps (1.9.0, F9; 273c / 273d): SpringBoard opens a link a web app hands to the browser in Reynard when Reynard is
// installed and starts, else in the default browser (Safari). The rules are common/WebAppLinks.h's (tested on the Mac, tools/test-webapplinks.sh);
// this file reads SpringBoard's facts for them and acts.
//
//  - Started once, the first time a web app is in front (MSBDWebAppLinksNoteFront, MSBDCoreInit.x's tick), as the background unloading: with no web
//    app ever in front nothing here is hooked (W10). Then one hook, SBMainWorkspace's -_handleOpenApplicationRequest:options:activationSettings:
//    origin:withResult: (the open requests from outside SpringBoard; its types checked first, the same on 15.6.1, 16.7.7, 17.5.1 and 18.5:
//    tools/hooktypes-ipados.txt). The window engines hook the same call (StatusBar.x's WindowLaunch, the Stage Manager engine's DMSMOpenRequest),
//    earlier or later than this one; both let a request this path takes through untouched (MSBDWebAppLinkTakes), so it reaches this hook either way.
//  - Who asked (MSBDWebLinkRequester): the requester's bundle id or a web app's process name, or -- an app's open goes through LaunchServices, so
//    the requester is lsd -- the source application the request names for the app it asks for.
//  - A taken request (a web app's own open of an http(s) URL, or of reynard://...?url=<http(s)> from an older app layer) is answered at once (the
//    app's open succeeded) and SpringBoard opens the link itself with UIApplication's open, as SpringBoard's other links do (requests SpringBoard
//    makes are never taken: their requester is SpringBoard, not a web app, so they open as windows as any other link). Reynard:
//    reynard://open?url=..., then its process read every 0.25 s for 3 s (MSBDWebLinkWatchVerdict); a refused open, a process that ends, or no Reynard
//    running in front at 3 s -> the same URL in the default browser. Twice in a row, and Reynard is skipped for ten minutes, or until its install
//    changes (MSBDWebLinkSkips, MSBDWebLinkRouteFor).
//  - Logs (debug builds only, "[weblink]"): the link's host, never its path or query. Debug flags for the device rows: /tmp/msb-weblink-noreynard
//    (Reynard treated as not installed: the "Reynard absent" rows without touching the person's Reynard), /tmp/msb-weblink-wait (1-20 s, not 3).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <string.h>
#include <unistd.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#include "../common/WebAppsRule.h"
#include "../common/WebAppLinks.h"
#include "SBLaunchRule.h"

#if DEBUG
__attribute__((visibility("hidden"))) void MSBDCoreLogWrite(NSString *line);
#define WLLog(...) MSBDCoreLogWrite([@"[weblink] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define WLLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

__attribute__((visibility("hidden"))) BOOL MSBDWebAppLinkTakes(id request, id options, id origin);
__attribute__((visibility("hidden"))) void MSBDWebAppLinksNoteFront(NSString *bundleID);

#if MSBD_WEBAPPS_SHIPPED

__attribute__((visibility("hidden"))) NSString *MSBDStageCore_DMOriginName(id origin);   // (StatusBar.x's requester name: bundle id, else name)
__attribute__((visibility("hidden"))) BOOL MSBDStage_DMCallCompletion(id block);          // (answers an open request as the window launch does)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppProcessOf(id app, int *pid, BOOL *onScreen, int *taskRunning);   // (MSBDWebAppUnload.m)

static BOOL gWLTried, gWLHooked;
static NSString *gWLFailedFor;   // Reynard's install identity a failed start was seen for (main thread only) ...
static int gWLFailedRow;         // ... how many in a row
static double gWLFailedAt;       // ... and when the last one was (CACurrentMediaTime)
static void (*o_WLOpenRequest)(id, SEL, id, id, id, id, id);

static id WLCall(id o, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    return o && [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
static BOOL WLDebugFlag(const char *path) {
#if DEBUG
    return access(path, F_OK) == 0;
#else
    (void)path; return NO;
#endif
}
static double WLWait(void) {
#if DEBUG
    NSString *t = [NSString stringWithContentsOfFile:@"/tmp/msb-weblink-wait" encoding:NSUTF8StringEncoding error:nil];
    int v = t ? [t intValue] : 0;
    if (v >= 1 && v <= 20) return v;
#endif
    return kMSBDWebLinkWaitSeconds;
}
static NSString *WLHost(NSURL *u) { return u.host.length ? u.host : @"?"; }

// FrontBoard's key of the payload options (FBSOpenApplicationOptionKeyPayloadOptions, exported on 15.6.1-18.5; its value "__PayloadOptions")
// and UIKit's source application key inside them.
static NSString *WLPayloadOptionsKey(void) {
    static NSString *key;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *__unsafe_unretained *p = (NSString *__unsafe_unretained *)dlsym(RTLD_DEFAULT, "FBSOpenApplicationOptionKeyPayloadOptions");
        key = (p && [*p isKindOfClass:[NSString class]]) ? *p : @"__PayloadOptions";
    });
    return key;
}
static NSDictionary *WLOptionsDict(id options) {
    id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
    return [dict isKindOfClass:[NSDictionary class]] ? dict : nil;
}
static id WLSourceApp(NSDictionary *dict) {
    id po = [dict objectForKey:WLPayloadOptionsKey()];
    return [po isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)po objectForKey:UIApplicationLaunchOptionsSourceApplicationKey] : nil;
}

// The web URL of a request this path takes (common/WebAppLinks.h MSBDWebLinkTaken), else nil. Most requests end at the first tests.
static NSURL *WLTakenURL(id request, id options, id origin) {
    NSDictionary *dict = WLOptionsDict(options);
    if (!dict) return nil;
    NSString *requester = MSBDWebLinkRequester(MSBDStageCore_DMOriginName(origin), WLSourceApp(dict));
    if (!MSBDWebAppIsID(requester)) return nil;
    NSString *target = [request isKindOfClass:[NSString class]] ? request : ([request respondsToSelector:@selector(bundleIdentifier)] ? [request bundleIdentifier] : nil);   // (15.6.1: the bundle id itself)
    id suspended = [(NSDictionary *)dict objectForKey:@"__ActivateSuspended"];
    BOOL background = MSBDOpenRequesterIsBackground(requester.UTF8String) || ([suspended respondsToSelector:@selector(boolValue)] && [suspended boolValue]);
    id u = [(NSDictionary *)dict objectForKey:@"__PayloadURL"];
    if ([u isKindOfClass:[NSString class]]) u = [NSURL URLWithString:u];
    return MSBDWebLinkTaken(requester, [target isKindOfClass:[NSString class]] ? target : nil, [u isKindOfClass:[NSURL class]] ? u : nil, background);
}

// For the window engines' hooks of the same call: a request this path takes goes through them untouched (only once this hook is in).
BOOL MSBDWebAppLinkTakes(id request, id options, id origin) {
    if (!gWLHooked) return NO;
    @try { return WLTakenURL(request, options, origin) != nil; } @catch (id e) { return NO; }
}

static id WLReynardApp(void) {
    id controller = WLCall((id)objc_getClass("SBApplicationController"), @"sharedInstance");
    SEL s = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    return [controller respondsToSelector:s] ? ((id (*)(id, SEL, id))objc_msgSend)(controller, s, @kMSBDReynardBundleIDLinks) : nil;
}
// Reynard's install identity: its bundle's place and version as SpringBoard has them (a new install or an update gives another one).
static NSString *WLInstallOf(id app) {
    id info = WLCall(app, @"info");
    id url = WLCall(info, @"bundleURL"), ver = WLCall(info, @"bundleVersion");
    return [NSString stringWithFormat:@"%@|%@", [url isKindOfClass:[NSURL class]] ? [(NSURL *)url path] : @"?", [ver isKindOfClass:[NSString class]] ? ver : @"?"];
}

static void WLToBrowser(NSURL *web, NSString *why) {
    WLLog(@"%@ -> the default browser (%@)", WLHost(web), why);
    [[UIApplication sharedApplication] openURL:web options:@{} completionHandler:^(BOOL ok) {
        WLLog(@"%@: the default browser's open %@", WLHost(web), ok ? @"done" : @"REFUSED");
    }];
}

// One read of Reynard's start (st: t0, wait, refused, firstPid, done; main thread only), then again after kMSBDWebLinkPollSeconds until decided.
static void WLWatchStep(NSURL *web, NSString *install, NSMutableDictionary *st) {
    if ([st[@"done"] boolValue]) return;
    double elapsed = CACurrentMediaTime() - [st[@"t0"] doubleValue];
    int pid = 0, task = -1; BOOL onScreen = NO;
    id app = WLReynardApp();
    if (app) (void)MSBDWebAppProcessOf(app, &pid, &onScreen, &task);
    int firstPid = [st[@"firstPid"] intValue];
    if (firstPid <= 0 && pid > 0) { firstPid = pid; st[@"firstPid"] = @(pid); }
    MSBDWebLinkWatch v = MSBDWebLinkWatchVerdict(elapsed, [st[@"wait"] doubleValue], [st[@"refused"] boolValue], firstPid, pid, onScreen, task);
    if (v == MSBDWebLinkWaiting) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDWebLinkPollSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WLWatchStep(web, install, st); });
        return;
    }
    st[@"done"] = @YES;
    if (v == MSBDWebLinkStarted) {
        gWLFailedFor = nil; gWLFailedRow = 0;
        WLLog(@"%@: Reynard started (pid %d, %@, %.2f s)", WLHost(web), pid, onScreen ? @"in front" : @"running", elapsed);
        return;
    }
    gWLFailedRow = MSBDWebLinkFailedRow(gWLFailedFor, install, gWLFailedRow, CACurrentMediaTime() - gWLFailedAt, elapsed);
    gWLFailedFor = install; gWLFailedAt = CACurrentMediaTime();
    WLLog(@"%@: Reynard did not start (%@; first pid %d, now %d, task %d, %.2f s; %d in a row): the default browser for this link%@",
          WLHost(web), [st[@"refused"] boolValue] ? @"its open was refused" : (firstPid > 0 && pid != firstPid ? @"its process ended" : @"not running in front in time"),
          firstPid, pid, task, elapsed, gWLFailedRow, MSBDWebLinkSkips(gWLFailedFor, gWLFailedRow, 0) ? @" and the next ones, for ten minutes" : @"");
    WLToBrowser(web, @"Reynard did not start");
}

static void WLOpen(NSURL *web, NSString *from) {
    id app = WLDebugFlag("/tmp/msb-weblink-noreynard") ? nil : WLReynardApp();
    NSString *install = app ? WLInstallOf(app) : nil;
    if (MSBDWebLinkRouteFor(app != nil, install, MSBDWebLinkSkips(gWLFailedFor, gWLFailedRow, CACurrentMediaTime() - gWLFailedAt)) == MSBDWebLinkToBrowser) {
        WLToBrowser(web, app ? @"Reynard did not start twice in a row, same install" : @"Reynard is not installed");
        return;
    }
    NSURL *ru = MSBDWebLinkReynardURL(web);
    if (!ru) { WLToBrowser(web, @"no Reynard form of it"); return; }
    double wait = WLWait();
    NSMutableDictionary *st = [@{@"t0": @(CACurrentMediaTime()), @"wait": @(wait), @"refused": @NO, @"firstPid": @0, @"done": @NO} mutableCopy];
    WLLog(@"%@ (from %@) -> Reynard, watched for %.0f s", WLHost(web), from, wait);
    [[UIApplication sharedApplication] openURL:ru options:@{} completionHandler:^(BOOL ok) {
        if (ok) return;
        dispatch_async(dispatch_get_main_queue(), ^{ st[@"refused"] = @YES; WLWatchStep(web, install, st); });
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDWebLinkPollSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WLWatchStep(web, install, st); });
}

static void WLOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {
    NSURL *web = nil;
    @try { web = WLTakenURL(request, options, origin); } @catch (id e) { web = nil; }
#if DEBUG
    if (!web) {   // (a web link another requester opens, as the request names it: a device row reads here who asked when a web app's link was not taken)
        @try {
            id dict = [options respondsToSelector:NSSelectorFromString(@"dictionary")] ? ((id (*)(id, SEL))objc_msgSend)(options, NSSelectorFromString(@"dictionary")) : options;
            id u = [dict isKindOfClass:[NSDictionary class]] ? [(NSDictionary *)dict objectForKey:@"__PayloadURL"] : nil;
            if ([u isKindOfClass:[NSString class]]) u = [NSURL URLWithString:u];
            NSURL *w = [u isKindOfClass:[NSURL class]] ? MSBDWebLinkURLOfPayload(u) : nil;
            id src = [dict isKindOfClass:[NSDictionary class]] ? WLSourceApp(dict) : nil;
            NSArray *keys = [dict isKindOfClass:[NSDictionary class]] ? [[(NSDictionary *)dict allKeys] sortedArrayUsingSelector:@selector(compare:)] : nil;
            if (w) WLLog(@"not taken: a link to %@ asked for by %@ (%@; source application %@; option keys %@)", WLHost(w),
                         MSBDStageCore_DMOriginName(origin) ?: NSStringFromClass([origin class]),
                         [request isKindOfClass:[NSString class]] ? request : NSStringFromClass([request class]), src ?: @"none",
                         [keys componentsJoinedByString:@","] ?: @"none");
        } @catch (id e) {}
    }
#endif
    if (web && MSBDStage_DMCallCompletion(result)) {   // (a completion of an unknown shape: never called, the request goes on as before)
        NSString *from = MSBDWebLinkRequester(MSBDStageCore_DMOriginName(origin), WLSourceApp(WLOptionsDict(options)));
        WLLog(@"%@: a link asked for by %@ (requester %@)", WLHost(web), from, MSBDStageCore_DMOriginName(origin) ?: NSStringFromClass([origin class]));
        dispatch_async(dispatch_get_main_queue(), ^{ WLOpen(web, from); });
        return;
    }
    o_WLOpenRequest(self, _cmd, request, options, settings, origin, result);
}

static void WLStart(void) {
    Class c = objc_getClass("SBMainWorkspace");
    SEL sel = sel_registerName("_handleOpenApplicationRequest:options:activationSettings:origin:withResult:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || strcmp(enc, "v56@0:8@16@24@32@40@?48") != 0) {
        WLLog(@"SpringBoard's open request is not as read on 15.6.1-18.5 (%s): web apps' links go the system's way", enc ?: "none");
        return;
    }
    MSHookMessageEx(c, sel, (IMP)WLOpenRequest, (IMP *)&o_WLOpenRequest);
    gWLHooked = o_WLOpenRequest != NULL;
    WLLog(@"started: a web app's links open in Reynard when it starts, else in the default browser");
}

void MSBDWebAppLinksNoteFront(NSString *bundleID) {
    if (gWLTried || !MSBDWebAppIsID(bundleID)) return;
    if (![NSThread isMainThread]) { NSString *b = [bundleID copy]; dispatch_async(dispatch_get_main_queue(), ^{ MSBDWebAppLinksNoteFront(b); }); return; }
    gWLTried = YES;
    WLStart();
}

#else
BOOL MSBDWebAppLinkTakes(id request, id options, id origin) { (void)request; (void)options; (void)origin; return NO; }
void MSBDWebAppLinksNoteFront(NSString *bundleID) { (void)bundleID; }
#endif
