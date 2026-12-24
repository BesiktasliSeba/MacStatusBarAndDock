// MSBDWebAppDock.m -- Web Apps (1.9.0, F9 WA5): SpringBoard's part of File > Add to Dock... and of the web apps' places in our surfaces. The
// rules (which page, which name, which link, which alias) are common/WebAppRecord.h's, tested on the Mac (tools/test-webapprecord.sh).
//
//  - The File row (MSBDAppMenusHost.x, Safari and Reynard in front): MSBDWebAppAddToDockRow gives the row from the page the app put in its menus'
//    answer; picked, it opens Settings' Add sheet through the WEB_APPS/DOCK- link and starts listening for that sheet's added app.
//  - The pin: Settings, once the tool answered "ok <id>", sets the 64-bit state of kMSBDWebAppDockPinName to the id's 16 hex digits and posts it.
//    SpringBoard listens only for 10 minutes after its row was picked (with no row picked nothing here runs or listens: W10), takes only an id of
//    the record, waits for its icon (the tool's uicache registers the app; SpringBoard's icon model adds it a moment later, up to 20 s) and moves it
//    from the Home Screen page iPadOS put it on to the end of the Dock, as macOS's Add to Dock does. No room in the Dock: it stays on the Home
//    Screen. Once per pick.
//  - The app menu's Settings... while a web app is in front: its own page in Settings > Web Apps (MSBDWebAppOpenSettings).
//  - WA6 (291b): the website's own icon, fetched by the web app itself, put in when the app leaves the front (MSBDWebAppSiteIconNoteLeft).
//    291d: registered only once the app has ended (MSBDWebAppSiteIconNoteEnded): registering a running app again ends it on iPadOS 15 and 16.
//    291e: once registered, SpringBoard reloads the app's picture itself (the tool's kMSBDWebAppIconShownName): iPadOS 15 kept the Dock's old one.
//    291f: IconServices' cached pictures of that app are dropped first (iPadOS 15.6.1 and 17.5.1 kept serving the old one to the reload).
//  - 291e: a web app in front is told to Settings (kMSBDWebAppFrontName): its Open waits for that, not for the open request's answer.
//  - 334 (323-F3): a web app that ends while the engine of a new pin is not set up yet (it could not open): the engine asked for when nothing
//    works on it, and its progress shown in an alert of ours (WDEngineNoteEnded).
//  - Finder (layout A): the record's apps for the Applications place and the "Web App" kind (MSBDWebAppRecordApps / MSBDWebAppIDIsOurs), from root's
//    record read again only when the file changed (any thread: behind a lock).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <os/lock.h>
#include <sys/stat.h>
#include <limits.h>
#include <stdlib.h>
#include <unistd.h>
#include <uuid/uuid.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#include "../common/WebAppsRule.h"
#include "../common/WebAppRecord.h"
#include "../common/WebEngine.h"     // (334: the engine's state and what to do when a web app could not open; Mac-tested, tools/test-webengine.sh)
#include "../common/AlertQueue.h"    // (334: our alerts one at a time, never over the Lock Screen)
#include "SBLaunchRule.h"            // (372: MSBDOpenRequesterIsBackground for silent background open refusal)

#if DEBUG
__attribute__((visibility("hidden"))) void MSBDCoreLogWrite(NSString *line);
#define WDLog(...) MSBDCoreLogWrite([@"[webdock] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define WDLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

#if MSBD_WEBAPPS_SHIPPED
__attribute__((visibility("hidden"))) void MSBDCoreOpenSettingsLink(NSString *link);

// ---- the record (root's file), read again only when it changed --------------------------------------------------------------------------------
static os_unfair_lock gWDRecLock = OS_UNFAIR_LOCK_INIT;
static NSDictionary *gWDRec;
static struct timespec gWDRecTime;
static off_t gWDRecSize = -1;
static ino_t gWDRecIno;
static NSDictionary *WDRecord(void) {
    struct stat st;
    BOOL there = stat(kMSBDWebAppRecordFile, &st) == 0;
    os_unfair_lock_lock(&gWDRecLock);
    if (there && gWDRecSize == st.st_size && gWDRecIno == st.st_ino && gWDRecTime.tv_sec == st.st_mtimespec.tv_sec && gWDRecTime.tv_nsec == st.st_mtimespec.tv_nsec) {
        NSDictionary *r = gWDRec;
        os_unfair_lock_unlock(&gWDRecLock);
        return r;
    }
    os_unfair_lock_unlock(&gWDRecLock);
    NSDictionary *r = nil;
    if (there) { NSString *why = nil; r = MSBDWebAppRecordRead(kMSBDWebAppRecordFile, 0, &why); }
    os_unfair_lock_lock(&gWDRecLock);
    gWDRec = r;
    gWDRecSize = there ? st.st_size : -1; gWDRecIno = there ? st.st_ino : 0;
    if (there) gWDRecTime = st.st_mtimespec; else gWDRecTime = (struct timespec){0, 0};
    os_unfair_lock_unlock(&gWDRecLock);
    return r;
}
// The record's apps (each entry: id, path, name, ...), or none.
__attribute__((visibility("hidden"))) NSArray<NSDictionary *> *MSBDWebAppRecordApps(void) {
    NSArray *a = WDRecord()[@"apps"];
    return [a isKindOfClass:[NSArray class]] ? a : @[];
}
// A bundle id that is one of the record's web apps.
__attribute__((visibility("hidden"))) BOOL MSBDWebAppIDIsOurs(NSString *bundleID) {
    return MSBDWebAppIsID(bundleID) && MSBDWebAppEntryForID(WDRecord(), bundleID) != nil;
}

// ---- Finder: which web app a path is, and its alias -----------------------------------------------------------------------------------------------
// The web app at a path Finder shows (any thread): the app's bundle in its one place ("<id>.app", whatever spelling of the folder Finder uses: the
// real paths are compared) or an alias whose target is exactly that place (*alias YES); nil for anything else, or an id not in the record.
__attribute__((visibility("hidden"))) NSString *MSBDWebAppIDAtPath(NSString *path, BOOL *alias) {
    if (alias) *alias = NO;
    if (![path isKindOfClass:[NSString class]] || ![path hasSuffix:@".app"]) return nil;
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0) return nil;
    NSString *appID = nil;
    if (S_ISLNK(st.st_mode)) {
        char buf[PATH_MAX]; ssize_t n = readlink(path.fileSystemRepresentation, buf, sizeof buf - 1);
        if (n <= 0) return nil;
        buf[n] = 0;
        appID = MSBDWebAppAliasApp(@(buf));
        if (appID && alias) *alias = YES;
    } else if (S_ISDIR(st.st_mode)) {
        NSString *i = path.lastPathComponent.stringByDeletingPathExtension;
        if (!MSBDWebAppIsID(i)) return nil;
        char a[PATH_MAX], b[PATH_MAX];
        if (realpath(path.fileSystemRepresentation, a) && realpath(MSBDWebAppPathForID(i).fileSystemRepresentation, b) && !strcmp(a, b)) appID = i;
    }
    return appID && MSBDWebAppIDIsOurs(appID) ? appID : nil;
}
// A web app's bundle copied out by Finder: YES with the alias to make instead (its target, exactly the app's one place, and its file name, the
// web app's name). NO for anything else (an alias of one is copied as the link it is).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAliasFor(NSString *src, NSString **target, NSString **aliasName) {
    BOOL alias = NO;
    NSString *appID = MSBDWebAppIDAtPath(src, &alias);
    NSDictionary *e = appID && !alias ? MSBDWebAppEntryForID(WDRecord(), appID) : nil;
    NSString *n = e ? MSBDWebAppAliasName(e[@"name"]) : nil;
    if (!n) return NO;
    if (target) *target = MSBDWebAppPathForID(appID);
    if (aliasName) *aliasName = n;
    return YES;
}

// ---- the app menu's Settings... ---------------------------------------------------------------------------------------------------------------
// YES: a web app of the record, its page opened (Settings > Web Apps > its name); NO: not one, the caller opens the app's own Settings page.
__attribute__((visibility("hidden"))) BOOL MSBDWebAppOpenSettings(NSString *bundleID) {
    if (!MSBDWebAppIDIsOurs(bundleID)) return NO;
    NSString *link = MSBDWebAppPageLink(bundleID);
    if (!link) return NO;
    WDLog(@"Settings... of a web app: its page");
    MSBDCoreOpenSettingsLink(link);
    return YES;
}

// ---- the pin -------------------------------------------------------------------------------------------------------------------------------------
static int gWDPinToken = NOTIFY_TOKEN_INVALID;
static unsigned long gWDPinGeneration;
static id WDCall(id o, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    return o && [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
static id WDIconModel(void) { return WDCall(WDCall(WDCall((id)objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"); }
static id WDIconFor(id model, NSString *bundleID) {
    for (NSString *name in @[@"applicationIconForBundleIdentifier:", @"expectedIconForDisplayIdentifier:"]) {
        SEL s = NSSelectorFromString(name);
        if (![model respondsToSelector:s]) continue;
        id icon = nil;
        @try { icon = ((id (*)(id, SEL, id))objc_msgSend)(model, s, bundleID); } @catch (NSException *e) { icon = nil; }
        if (icon) return icon;
    }
    return nil;
}
static BOOL WDListHas(id list, id icon) {
    SEL has = NSSelectorFromString(@"directlyContainsIcon:");
    if ([list respondsToSelector:has]) return ((BOOL (*)(id, SEL, id))objc_msgSend)(list, has, icon);
    NSArray *icons = WDCall(list, @"icons");
    return [icons isKindOfClass:[NSArray class]] && [icons indexOfObjectIdenticalTo:icon] != NSNotFound;
}
static void WDSaveLayout(id model) {   // (as after any change of the Home Screen: SpringBoard's own save; Dock.x's Remove from Dock does the same)
    if ([model respondsToSelector:NSSelectorFromString(@"markIconStateDirty")]) ((void (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"markIconStateDirty"));
    if ([model respondsToSelector:NSSelectorFromString(@"saveIconStateIfNeeded")]) ((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"saveIconStateIfNeeded"));
}
// Its icon from the Home Screen page it is on to the Dock's end. 1: in the Dock now (or already), 0: stays where it is (no room, not on a page of
// the Home Screen's top level: a folder the person made is left alone), -1: SpringBoard's lists can't be read here.
static int WDPutInDock(id model, id icon) {
    id root = WDCall(model, @"rootFolder"), dock = WDCall(root, @"dock");
    NSArray *pages = WDCall(root, @"lists"), *docked = WDCall(dock, @"icons");
    SEL rm = NSSelectorFromString(@"removeIcons:"), ins = NSSelectorFromString(@"insertIcons:atIndex:options:");
    if (!dock || ![pages isKindOfClass:[NSArray class]] || ![docked isKindOfClass:[NSArray class]] || ![dock respondsToSelector:ins]) return -1;
    if (WDListHas(dock, icon)) return 1;
    id page = nil; NSUInteger at = NSNotFound;
    for (id p in pages) {
        if (p == dock) continue;
        NSArray *icons = WDCall(p, @"icons");
        NSUInteger i = [icons isKindOfClass:[NSArray class]] ? [icons indexOfObjectIdenticalTo:icon] : NSNotFound;
        if (i != NSNotFound) { page = p; at = i; break; }
    }
    if (!page || ![page respondsToSelector:rm] || ![page respondsToSelector:ins]) return 0;
    SEL allows = NSSelectorFromString(@"allowsAddingIcon:"), full = NSSelectorFromString(@"isFull");
    BOOL room = [dock respondsToSelector:allows] ? ((BOOL (*)(id, SEL, id))objc_msgSend)(dock, allows, icon)
              : !([dock respondsToSelector:full] && ((BOOL (*)(id, SEL))objc_msgSend)(dock, full));
    if (!room) return 0;
    ((void (*)(id, SEL, id))objc_msgSend)(page, rm, @[icon]);
    BOOL in = NO;
    @try { ((void (*)(id, SEL, id, NSUInteger, unsigned long long))objc_msgSend)(dock, ins, @[icon], docked.count, 0); in = WDListHas(dock, icon); } @catch (NSException *e) { in = WDListHas(dock, icon); }
    if (!in) {   // (refused: back where it was, nothing lost)
        @try { ((void (*)(id, SEL, id, NSUInteger, unsigned long long))objc_msgSend)(page, ins, @[icon], at, 0); } @catch (NSException *e) {}
        return 0;
    }
    WDSaveLayout(model);
    return 1;
}
static void WDPinTry(NSString *appID, unsigned long generation, int attempt) {
    if (generation != gWDPinGeneration) return;
    if (!MSBDWebAppIDIsOurs(appID)) { WDLog(@"pin: not a web app of the record: nothing done"); return; }
    id model = WDIconModel(), icon = model ? WDIconFor(model, appID) : nil;
    if (!icon) {
        if (attempt < 40) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WDPinTry(appID, generation, attempt + 1); }); return; }
        WDLog(@"pin: SpringBoard has no icon for it after 20 s: left where iPadOS puts it");
        return;
    }
    int r = WDPutInDock(model, icon);
    WDLog(@"pin: %@ (after %.1f s)", r > 0 ? @"in the Dock" : r == 0 ? @"no room in the Dock or not on a page: stays on the Home Screen" : @"the lists can't be read: not moved", attempt * 0.5);
}
static void WDPinStop(void) {
    if (gWDPinToken != NOTIFY_TOKEN_INVALID) { notify_cancel(gWDPinToken); gWDPinToken = NOTIFY_TOKEN_INVALID; }
}
// Listening for the sheet's added app: from the row's pick, for 10 minutes (a first add downloads the engine first), one pin.
static void WDPinListen(void) {
    unsigned long generation = ++gWDPinGeneration;
    if (gWDPinToken == NOTIFY_TOKEN_INVALID) {
        notify_register_dispatch(kMSBDWebAppDockPinName, &gWDPinToken, dispatch_get_main_queue(), ^(int token) {
            uint64_t state = 0;
            notify_get_state(token, &state);
            NSString *appID = MSBDWebAppIDFromState(state);
            WDLog(@"pin asked (%@)", appID ? @"a web app id" : @"no id");
            if (!appID) return;
            WDPinStop();
            WDPinTry(appID, gWDPinGeneration, 0);
        });
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(600 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (generation == gWDPinGeneration) WDPinStop(); });
}

// ---- the File row ------------------------------------------------------------------------------------------------------------------------------
// The row's state for the app in front's last answer: YES and the sheet's address and name, or NO (greyed: no web page in front).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAddToDockRow(NSString *bundleID, NSDictionary *page, NSString **address, NSString **name) {
    if (!MSBDWebAppAddToDockApp(bundleID) || ![page isKindOfClass:[NSDictionary class]]) return NO;
    return MSBDWebAppAddToDockPage(page[@"u"], page[@"t"], address, name, NULL);
}
// Picked: Settings' Add sheet, titled Add to Dock, with the page's name and address (nothing is added until Add is tapped there).
__attribute__((visibility("hidden"))) void MSBDWebAppAddToDockPick(NSString *address, NSString *name) {
    NSString *link = MSBDWebAppDockLink(address, name);
    if (!link) return;
    WDLog(@"Add to Dock picked: Settings' sheet");
    WDPinListen();
    MSBDCoreOpenSettingsLink(link);
}

// ---- WA6 (291b): the website's own icon, once the web app fetched it -------------------------------------------------------------------------
// The web app's engine (its start-up script, in the app's own process and network) fetches its site's icon after the first page and draws it
// into its data container's Library/Caches (msbd-site-icon-167 / -152 / -120.png). When that app is no longer the one in front (the menu bar's
// app changed: MSBDCoreInit's tick), SpringBoard asks the root helper to put it in (msbdwebapp `icon <id> site-auto`): only when that picture is
// newer than the bundle's icon, the bundle's icon is not a picture the user chose, and no other request (Settings') is waiting in the one
// request place. The tool checks each file's PNG header and copies the bytes (root never decodes a picture), then registers the app again:
// the Home Screen, Dock and App Library show the site's icon, no respring. Once per picture per SpringBoard start.
// 291d (F-A): the tool never registers a RUNNING app again (on iPadOS 15 and 16 FrontBoard then force-quits it: the user's page was lost the
// first time the app left the front). While the app runs, the pictures wait in the bundle (kMSBDWebAppIconPendingFile); when the app ends,
// for any reason (WA4's unload, a quit, a crash), SpringBoard's exit callback asks the tool to register it (MSBDWebAppSiteIconNoteEnded).
static NSMutableDictionary<NSString *, NSNumber *> *gWDSiteIconAsked;   // (app id -> the picture's mtime already asked for)
__attribute__((visibility("hidden"))) void MSBDWebAppHomeNameCheck(NSString *bundleID, int tries);   // (MSBDWebAppHome.m)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppHomeDeleting(NSString *bundleID);              // (MSBDWebAppHome.m, 332)
// One request into the one request place (Settings' form: id, verb, at, args): its id, or nil when another request is waiting there. 307: the
// icon menus' Rename and the Home Screen's Delete App (MSBDWebAppHome.m) ask through it too.
__attribute__((visibility("hidden"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) {
    CFStringRef dom = CFSTR("com.besiktasliseba.macstatusbaranddock"), key = CFSTR(kMSBDWebAppRequestKey);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (314 S5: Settings' request as it is now, not this process's old copy)
    CFPropertyListRef waiting = CFPreferencesCopyValue(key, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (waiting) { CFRelease(waiting); return nil; }
    uuid_t u; uuid_generate_random(u);
    char hex[33];
    for (int i = 0; i < 16; i++) snprintf(hex + 2 * i, 3, "%02x", u[i]);
    NSMutableDictionary *req = [@{ @"id": @(hex), @"verb": verb, @"at": @([[NSDate date] timeIntervalSince1970]) } mutableCopy];
    if (args.count) req[@"args"] = args;
    CFPreferencesSetValue(key, (__bridge CFPropertyListRef)req, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    notify_post(kMSBDWebAppRequestName);
    return @(hex);
}
// One icon request (msbdwebapp `icon <id> <from>`): NO when another request is waiting there.
static BOOL WDAskIcon(NSString *bundleID, NSString *from) { return MSBDWebAppAsk(@"icon", @{ @"app": bundleID, @"from": from }) != nil; }
static NSString *WDDataContainer(NSString *bundleID) {
    Class c = objc_getClass("LSApplicationProxy");
    SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:");
    id proxy = [(id)c respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)((id)c, make, bundleID) : nil;
    id url = [proxy respondsToSelector:NSSelectorFromString(@"dataContainerURL")] ? ((id (*)(id, SEL))objc_msgSend)(proxy, NSSelectorFromString(@"dataContainerURL")) : nil;
    return [url isKindOfClass:[NSURL class]] ? [(NSURL *)url path] : nil;
}
// ---- 372: a web app must not start on a web engine older than the one its profile was last used with ------------------------------------------
// A newer engine's profile opened by an older one starts from nothing (the site's stored data, sign-ins included, is lost). common/WebEngineAge.h
// reads profiles.ini -> <profile>/compatibility.ini (O_NOFOLLOW + O_NONBLOCK, never reading other profile files or writing anything) and compares
// LastVersion against the engine's own platform.ini / application.ini (falling back to kMSBDWebEngineGeckoVersion). Missing, unreadable or odd
// values allow the launch (never block a user on our own parse failure).
// Foreground user launches call MSBDWebAppEngineBlocksOpen (shows the plain alert and notifies Settings' Open); background/suspended launches and
// automatic restores call MSBDWebAppEngineBlocksOpenSilent (refuses silently, no unsolicited alert).
static UIWindow *gWDAgeWindow;
static __weak UIAlertController *gWDAgeAlert;
static unsigned long gWDAgeGen;
static int gWDAgeBlockedToken = NOTIFY_TOKEN_INVALID;
static int gWDAgeExitToken = NOTIFY_TOKEN_INVALID;
static id WDTypedObj(id o, const char *selName, const char *types) {
    if (!o) return nil;
    SEL s = sel_registerName(selName);
    Method m = class_getInstanceMethod(object_getClass(o), s);
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || strcmp(enc, types) != 0) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
static BOOL WDOpenRequestIsBackground(id options, id origin) {
    if (origin) {
        const char *keys[3] = { "bundleIdentifier", "name", "processName" };
        for (int i = 0; i < 3; i++) {
            id v = WDTypedObj(origin, keys[i], "@16@0:8");
            if ([v isKindOfClass:[NSString class]] && [(NSString *)v length]) {
                if (MSBDOpenRequesterIsBackground([(NSString *)v UTF8String])) return YES;
                break;
            }
        }
    }
    id dict = WDTypedObj(options, "dictionary", "@16@0:8") ?: options;
    if ([dict isKindOfClass:[NSDictionary class]]) {
        id susp = [(NSDictionary *)dict objectForKey:@"__ActivateSuspended"];
        if ([susp respondsToSelector:@selector(boolValue)] && [susp boolValue]) return YES;
    }
    return NO;
}
static void WDEngineAgePostBlocked(NSString *bundleID) {
    uint64_t v = MSBDWebAppIDToState(bundleID);
    if (!v) return;
    if (gWDAgeBlockedToken == NOTIFY_TOKEN_INVALID
        && notify_register_check(kMSBDWebAppEngineAgeBlockedName, &gWDAgeBlockedToken) != NOTIFY_STATUS_OK) {
        gWDAgeBlockedToken = NOTIFY_TOKEN_INVALID;
        return;
    }
    notify_set_state(gWDAgeBlockedToken, v);
    notify_post(kMSBDWebAppEngineAgeBlockedName);
}
static void WDEngineAgeAlertShow(NSString *name, unsigned long gen, int tries) {
    if (gen != gWDAgeGen) return;   // (a newer refusal replaced this pending retry)
    if (gWDAgeWindow && !gWDAgeWindow.hidden && gWDAgeAlert) {   // (another blocked tap while it is up: its words follow the app)
        gWDAgeAlert.title = MSBDWebAppEngineAgeTitle(name);
        gWDAgeAlert.message = MSBDWebAppEngineAgeMessage(name);
        return;
    }
    if (MSBDAlertLockedOrCovered() || MSBDAlertBusy(gWDAgeWindow)) {   // (AlertQueue.h: not over the Lock Screen, one alert of ours at a time)
        if (tries >= 600) { WDLog(@"engine age: its alert not shown (locked, covered or another alert up for 10 minutes)"); return; }
        NSString *n = [name copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WDEngineAgeAlertShow(n, gen, tries + 1); });
        return;
    }
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
    gWDAgeWindow = w;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:MSBDWebAppEngineAgeTitle(name)
        message:MSBDWebAppEngineAgeMessage(name) preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *ok = [UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        w.hidden = YES;
        if (gWDAgeWindow == w) { gWDAgeWindow = nil; gWDAgeAlert = nil; }
    }];
    [a addAction:ok];
    a.preferredAction = ok;
    gWDAgeAlert = a;
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ if (gWDAgeWindow == w) { gWDAgeWindow = nil; gWDAgeAlert = nil; } });
}
static void WDEngineAgeAlert(NSString *name) {
    NSString *n = [name copy];
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ WDEngineAgeAlert(n); });
        return;
    }
    unsigned long gen = ++gWDAgeGen;
    WDEngineAgeAlertShow(n, gen, 0);
}
static BOOL WDEngineAgeCheck(NSString *bundleID, NSString **nameOut, NSString **engineVerOut, NSString **profileVerOut) {
    if (!MSBDWebAppIsID(bundleID)) return NO;
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    if (!e || ![e[@"engine"] isEqual:@"gecko"]) return NO;
    NSString *bundlePath = [e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil;
    NSString *engineDir = bundlePath.length ? [bundlePath stringByAppendingPathComponent:@"Frameworks"] : @kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName;
    if (!MSBDWebAppContainerBlockedByEngineAge(WDDataContainer(bundleID), engineDir, engineVerOut, profileVerOut)) return NO;
    if (nameOut) *nameOut = [e[@"name"] isKindOfClass:[NSString class]] ? e[@"name"] : nil;
    return YES;
}
// 417 (K6): a gecko web app whose engine is not there is not started at all: dyld would end it at once, with a crash report each time
// (WebEngine.h MSBDWebAppEngineLinkMissing). Only while the pinned engine is not ready -- the state 334's alert is about; a dangling link with
// the engine ready is WDLeftBehind's.
static BOOL WDEngineReady(void);
static void WDEngineNoteEnded(NSString *bundleID);
static BOOL WDEngineMissingFor(NSString *bundleID) {
    if (!MSBDWebAppIsID(bundleID)) return NO;
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    if (!e || ![e[@"engine"] isEqual:@"gecko"]) return NO;
    return MSBDWebAppEngineLinkMissing([e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil) && !WDEngineReady();
}
// 514b (544 E2): the same link with the pinned engine ready: a web app the update could not rebuild (msbdwebapp never links it to an engine it is
// not made for). Not started either; a tap has it rebuilt (the tool's look) and says how that goes.
static void WDUpdateShow(NSString *bundleID);
static BOOL WDLeftBehind(NSString *bundleID) {
    if (!MSBDWebAppIsID(bundleID)) return NO;
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    if (!e || ![e[@"engine"] isEqual:@"gecko"]) return NO;
    return MSBDWebAppEngineLinkMissing([e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil) && WDEngineReady();
}
// 514b: for the crash notice: this web app's engine is not there, or came within the last 10 s (a report is read 1 to 3 s after the end it is about).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppWaitsForEngine(NSString *bundleID) {
    if (!MSBDWebAppIsID(bundleID)) return NO;
    struct stat st;
    if (lstat(kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName "/.complete", &st) == 0 && time(NULL) - st.st_mtimespec.tv_sec < 10) return YES;
    return WDEngineMissingFor(bundleID) || WDLeftBehind(bundleID);
}
// Silent refusal for background/suspended launches, automatic desktop restores and stage joins (no unsolicited modal alert).
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) {
    if (WDEngineMissingFor(bundleID)) { WDLog(@"%@: its engine is not there: not started (silently)", bundleID); return YES; }
    if (WDLeftBehind(bundleID)) { WDLog(@"%@: not updated yet: not started (silently)", bundleID); return YES; }
    NSString *eng = nil, *prof = nil;
    if (!WDEngineAgeCheck(bundleID, NULL, &eng, &prof)) return NO;
    WDLog(@"%@: engine %@ is older than profile %@: refused silently", bundleID, eng ?: @kMSBDWebEngineGeckoVersion, prof ?: @"?");
    return YES;
}
// Foreground user launch refusal: shows the plain alert and notifies Settings' Open.
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) {
    if (WDEngineMissingFor(bundleID)) {   // (417: 334's alert at once, as at the end of a start that could not work; Settings' Open stops waiting)
        WDLog(@"%@: its engine is not there: not started, 334's alert instead", bundleID);
        WDEngineAgePostBlocked(bundleID);
        NSString *b = [bundleID copy];
        if ([NSThread isMainThread]) WDEngineNoteEnded(b);
        else dispatch_async(dispatch_get_main_queue(), ^{ WDEngineNoteEnded(b); });
        return YES;
    }
    if (WDLeftBehind(bundleID)) {
        WDLog(@"%@: not updated yet: not started, its update asked for", bundleID);
        WDEngineAgePostBlocked(bundleID);
        NSString *b = [bundleID copy];
        dispatch_async(dispatch_get_main_queue(), ^{ WDUpdateShow(b); });
        return YES;
    }
    NSString *name = nil, *eng = nil, *prof = nil;
    if (!WDEngineAgeCheck(bundleID, &name, &eng, &prof)) return NO;
    WDLog(@"%@: engine %@ is older than profile %@: not opened", bundleID, eng ?: @kMSBDWebEngineGeckoVersion, prof ?: @"?");
    WDEngineAgePostBlocked(bundleID);
    WDEngineAgeAlert(name);
    return YES;
}
// Answers an open request's result block as a refused open (the shapes SpringBoard hands: one BOOL, one error, or both); an unknown shape is
// left uncalled, as DMCallCompletion does for a handled request.
struct WDBlockLiteral { void *isa; int flags; int reserved; void *invoke; void **descriptor; };
__attribute__((visibility("hidden"))) void MSBDWebAppOpenResultRefuse(id block) {
    if (!block) return;
    Class blockClass = NSClassFromString(@"NSBlock");
    if (!blockClass || ![block isKindOfClass:blockClass]) return;
    struct WDBlockLiteral *b = (__bridge struct WDBlockLiteral *)block;
    if (!(b->flags & (1 << 30))) return;
    const char *sig = (const char *)b->descriptor[(b->flags & (1 << 25)) ? 4 : 2];
    if (!sig) return;
    NSMethodSignature *ms = nil;
    @try { ms = [NSMethodSignature signatureWithObjCTypes:sig]; } @catch (NSException *e) { return; }
    if (!ms || !ms.methodReturnType || ms.methodReturnType[0] != 'v') return;
    NSUInteger n = ms.numberOfArguments - 1;
    NSError *err = [NSError errorWithDomain:@"com.besiktasliseba.macstatusbaranddock" code:1
        userInfo:@{ NSLocalizedDescriptionKey: @"The web app can't open with this web engine." }];
    if (n == 0) { ((void (^)(void))block)(); return; }
    const char *t1 = [ms getArgumentTypeAtIndex:1];
    if (n == 1) {
        if (t1[0] == '@') ((void (^)(id))block)(err);
        else if (t1[0] == 'B' || t1[0] == 'c') ((void (^)(BOOL))block)(NO);
        return;
    }
    if (n == 2) {
        const char *t2 = [ms getArgumentTypeAtIndex:2];
        if ((t1[0] == 'B' || t1[0] == 'c') && t2[0] == '@') ((void (^)(BOOL, id))block)(NO, err);
    }
}
// The guard's own hooks on SpringBoard's launch methods, installed once Web Apps has been used (the record there: W10), so a web app is caught
// with any window engine, Stage Manager, or windowing off -- WindowLaunch's hooks are only installed with a third-party window engine. Types
// checked first (tools/hooktypes-ipados.txt: the same on 15.6.1, 16.7.7, 17.5.1 and 18.5). The window engines' own launch calls and the
// WindowLaunch hooks ask MSBDWebAppEngineBlocksOpen too, before a window or a stage is made. Also listens for Loader.c's in-process fail-safe
// notification (kMSBDWebAppEngineAgeExitName) so any unhooked foreground launch path still surfaces the plain alert.
static void (*o_WDGuardOpenRequest)(id, SEL, id, id, id, id, id);
static void (*o_WDGuardActivate)(id, SEL, id, id, id, id, id);
static BOOL (*o_WDGuardLaunch)(id, SEL, id, BOOL);
static void WDGuardOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {
    id b = [request isKindOfClass:[NSString class]] ? request : WDTypedObj(request, "bundleIdentifier", "@16@0:8");
    NSString *bundleID = [b isKindOfClass:[NSString class]] ? b : nil;
    BOOL background = bundleID.length && WDOpenRequestIsBackground(options, origin);
    if (bundleID.length && (background ? MSBDWebAppEngineBlocksOpenSilent(bundleID) : MSBDWebAppEngineBlocksOpen(bundleID))) {
        WDLog(@"%@: %@open request refused (its profile was last used with a newer web engine)", bundleID, background ? @"background " : @"");
        MSBDWebAppOpenResultRefuse(result);
        return;
    }
    o_WDGuardOpenRequest(self, _cmd, request, options, settings, origin, result);
}
static void WDGuardActivate(id self, SEL _cmd, id app, id icon, id location, id settings, id actions) {
    id b = WDTypedObj(app, "bundleIdentifier", "@16@0:8");
    NSString *bundleID = [b isKindOfClass:[NSString class]] ? b : nil;
    if (bundleID.length && MSBDWebAppEngineBlocksOpen(bundleID)) return;
    o_WDGuardActivate(self, _cmd, app, icon, location, settings, actions);
}
static BOOL WDGuardLaunch(id self, SEL _cmd, id identifier, BOOL suspended) {
    if ([identifier isKindOfClass:[NSString class]]
        && (suspended ? MSBDWebAppEngineBlocksOpenSilent(identifier) : MSBDWebAppEngineBlocksOpen(identifier))) return NO;
    return o_WDGuardLaunch(self, _cmd, identifier, suspended);
}
static void WDGuardInstall(const char *cls, const char *sel, const char *types, IMP hook, IMP *orig, BOOL *ok) {
    Class c = objc_getClass(cls);
    Method m = c ? class_getInstanceMethod(c, sel_registerName(sel)) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!c || !enc || strcmp(enc, types) != 0) {
        WDLog(@"engine age: -[%s %s] is not as read on 15.6.1-18.5 (%s): not hooked", cls, sel, enc ?: "missing");
        return;
    }
    MSHookMessageEx(c, sel_registerName(sel), hook, orig);
    if (ok) *ok = *orig != NULL;
}
static void WDGuardStart(void) {
    static BOOL started; if (started) return;
    started = YES;
    BOOL req = NO, act = NO, launch = NO;
    WDGuardInstall("SBMainWorkspace", "_handleOpenApplicationRequest:options:activationSettings:origin:withResult:", "v56@0:8@16@24@32@40@?48", (IMP)WDGuardOpenRequest, (IMP *)&o_WDGuardOpenRequest, &req);
    WDGuardInstall("SBUIController", "activateApplication:fromIcon:location:activationSettings:actions:", "v56@0:8@16@24@32@40@48", (IMP)WDGuardActivate, (IMP *)&o_WDGuardActivate, &act);
    WDGuardInstall("SpringBoard", "launchApplicationWithIdentifier:suspended:", "B28@0:8@16B24", (IMP)WDGuardLaunch, (IMP *)&o_WDGuardLaunch, &launch);
    if (gWDAgeExitToken == NOTIFY_TOKEN_INVALID) {
        notify_register_dispatch(kMSBDWebAppEngineAgeExitName, &gWDAgeExitToken, dispatch_get_main_queue(), ^(int token) {
            uint64_t state = 0;
            notify_get_state(token, &state);
            NSString *appID = MSBDWebAppIDFromState(state);
            NSDictionary *e = appID ? MSBDWebAppEntryForID(WDRecord(), appID) : nil;
            if (!e) return;
            NSString *name = [e[@"name"] isKindOfClass:[NSString class]] ? e[@"name"] : nil;
            WDLog(@"%@: in-process engine age guard stopped start: showing alert", appID);
            WDEngineAgePostBlocked(appID);
            WDEngineAgeAlert(name);
        });
    }
    WDLog(@"engine age: launch guard started (open request %@, icon launch %@, launch call %@)", req ? @"on" : @"off", act ? @"on" : @"off", launch ? @"on" : @"off");
}
__attribute__((visibility("hidden"))) void MSBDWebAppGuardStart(void) { WDGuardStart(); }
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteLeft(NSString *bundleID) {
    if (!MSBDWebAppIsID(bundleID) || MSBDWebAppHomeDeleting(bundleID)) return;   // (332, review 329 307-F2: an app being deleted gets no icon request)
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    NSString *bundle = [e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil;
    NSString *box = bundle ? WDDataContainer(bundleID) : nil;
    if (!box.length) return;
    struct stat site, have;
    NSString *pic = [box stringByAppendingFormat:@"/%s-167.png", kMSBDWebAppSiteIconCache];
    if (lstat(pic.fileSystemRepresentation, &site) != 0 || !S_ISREG(site.st_mode)) return;   // (not fetched (yet): nothing to do)
    double m = site.st_mtimespec.tv_sec + site.st_mtimespec.tv_nsec / 1e9;
    if (!gWDSiteIconAsked) gWDSiteIconAsked = [NSMutableDictionary dictionary];
    if ([gWDSiteIconAsked[bundleID] doubleValue] == m) return;
    NSString *from = [NSString stringWithContentsOfFile:[bundle stringByAppendingPathComponent:@kMSBDWebAppIconFromFile] encoding:NSUTF8StringEncoding error:nil];
    if ([from hasPrefix:@"picture"]) { gWDSiteIconAsked[bundleID] = @(m); return; }   // (a picture the user chose stays)
    NSString *mine = [bundle stringByAppendingPathComponent:MSBDWebAppIconFileFor(167)];
    if (lstat(mine.fileSystemRepresentation, &have) == 0 && [from hasPrefix:@"site"]
        && (have.st_mtimespec.tv_sec > site.st_mtimespec.tv_sec || (have.st_mtimespec.tv_sec == site.st_mtimespec.tv_sec && have.st_mtimespec.tv_nsec >= site.st_mtimespec.tv_nsec))) {
        gWDSiteIconAsked[bundleID] = @(m); return;   // (the bundle has this picture already)
    }
    if (!WDAskIcon(bundleID, @"site-auto")) { WDLog(@"%@: the site's icon waits (another request is waiting)", bundleID); return; }   // (next time it leaves the front or ends)
    gWDSiteIconAsked[bundleID] = @(m);
    WDLog(@"%@: its site's icon asked for (the app left the front)", bundleID);
}
// 291d: the app has ended (SpringBoard's exit callback, MSBDForceQuit.x DMNoteAppExit, main thread). An icon put in while it ran is registered
// now ("pending"; while another request waits in the one request place, asked again every 2 s for at most 20 s, then at the app's next end);
// else the site's icon, as when it leaves the front (an app that ended in front never left it).
static BOOL WDAskPending(NSString *bundleID, int tries) {   // (NO: nothing is pending)
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    NSString *bundle = [e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil;
    struct stat st;
    if (!bundle || lstat([bundle stringByAppendingPathComponent:@kMSBDWebAppIconPendingFile].fileSystemRepresentation, &st) != 0) return NO;
    if (WDAskIcon(bundleID, @"pending")) WDLog(@"%@: the app has ended: its new icon's registration asked for", bundleID);
    else if (tries >= 10) WDLog(@"%@: its new icon waits to be registered (another request is waiting; asked again at its next end)", bundleID);
    else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WDAskPending(bundleID, tries + 1); });
    return YES;
}
// ---- 334 (323-F3): a web app opened before the engine of a new pin is set up --------------------------------------------------------------------
// An update that moves the pin rebuilds every web app for the new engine, and the root helper's start right after it gets that engine by itself
// (msbdwebapp reconcile-start). Until it is ready a web app cannot open: its engine folder is not there, the app ends at once. At a web app's end
// with the pinned engine not ready (its folder's .complete mark; root's folder, readable here): when nothing works on the engine now and nothing
// was asked in the last minute, the tool is asked for it (Settings' Download Again request; WebEngine.h MSBDWebEngineOpenNeed), and an alert of
// ours names the app and says where the engine is -- Settings' own sentence, read again once a second while the alert is up, until it is ready
// ("Open it again"). Show in Settings: Settings > Web Apps (its Web Engine row, with Download Again after a failure). With the engine ready, a web
// app's end costs one lstat here.
static double gWDEngineAskedAt;      // (seconds since 1970 of the last ask; main thread, as everything below)
static UIWindow *gWDEngineWindow;    // (the alert's window while it is up)
static __weak UIAlertController *gWDEngineAlert;
static NSString *gWDEngineApp;       // (the name the alert gives)
static BOOL gWDUpdating;             // (514b: the alert is about a web app that was not updated: the tool's look asked for, its answer awaited)
static NSString *gWDUpdateAsk;       // (that request's id, nil while another request waits in the one place: asked at the next look)
static double gWDUpdateSince;
static BOOL WDEngineReady(void) {
    struct stat st;
    return lstat(kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName "/.complete", &st) == 0 && S_ISREG(st.st_mode);
}
static NSDictionary *WDEngineState(void) { return MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]); }
static BOOL WDEngineAlertUp(void) { return gWDEngineWindow && !gWDEngineWindow.hidden && gWDEngineAlert; }
static NSString *WDEngineAlertText(BOOL *over) {   // (*over: its last words)
    if (!gWDUpdating) { *over = WDEngineReady(); return MSBDWebEngineOpenMessage(gWDEngineApp, *over, WDEngineState(), gWDEngineAskedAt); }
    if (!gWDUpdateAsk) gWDUpdateAsk = MSBDWebAppAsk(@"reconcile", nil);
    NSString *line = gWDUpdateAsk ? MSBDWebAppAnswerLine([NSData dataWithContentsOfFile:MSBDWebAppAnswerPath(gWDUpdateAsk)], gWDUpdateAsk) : nil;
    *over = line != nil;
    return MSBDWebAppUpdateMessage(gWDEngineApp, line, [[NSDate date] timeIntervalSince1970] - gWDUpdateSince);
}
static void WDEngineAlertTick(void) {   // (once a second, only while the alert is up; the last one once the engine is ready)
    if (!WDEngineAlertUp()) return;
    BOOL over = NO;
    NSString *m = WDEngineAlertText(&over);
    if (![gWDEngineAlert.message isEqualToString:m]) gWDEngineAlert.message = m;
    if (over) { WDLog(@"engine: %@", gWDUpdating ? @"the web app's update was answered while the alert was up" : @"ready while the alert was up"); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WDEngineAlertTick(); });
}
static void WDEngineAlertShow(NSString *name) {
    gWDEngineApp = name;
    if (WDEngineAlertUp()) { gWDEngineAlert.title = MSBDWebEngineOpenTitle(name); return; }   // (its tick goes on)
    if (MSBDAlertLockedOrCovered() || MSBDAlertBusy(nil)) { WDLog(@"engine: its alert not shown (locked, covered or another alert of ours up)"); return; }
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
    gWDEngineWindow = w;
    BOOL over = NO;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:MSBDWebEngineOpenTitle(name) message:WDEngineAlertText(&over) preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Show in Settings" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        w.hidden = YES; if (gWDEngineWindow == w) gWDEngineWindow = nil;
        MSBDCoreOpenSettingsLink(@"prefs:root=MAC_STATUS_BAR&path=WEB_APPS");
    }]];
    UIAlertAction *ok = [UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        w.hidden = YES; if (gWDEngineWindow == w) gWDEngineWindow = nil;
    }];
    [a addAction:ok];
    a.preferredAction = ok;
    gWDEngineAlert = a;
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, ^{ if (gWDEngineWindow == w) gWDEngineWindow = nil; });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WDEngineAlertTick(); });
}
static void WDEngineNoteEnded(NSString *bundleID) {
    if (WDEngineReady()) return;
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    if (!e) return;
    double now = [[NSDate date] timeIntervalSince1970];
    MSBDWebEngineOpenAction act = MSBDWebEngineOpenNeed(NO, WDEngineState(), now, gWDEngineAskedAt);
    if (act == MSBDWebEngineOpenNothing) return;
    if (act == MSBDWebEngineOpenGet) {
        if (MSBDWebAppAsk(@"engine", @{ @"do": @"get" }) != nil) { gWDEngineAskedAt = now; WDLog(@"%@ ended, the pinned engine not ready and nothing working on it: the engine asked for", bundleID); }
        else WDLog(@"%@ ended, the pinned engine not ready: another request is waiting, the engine not asked for now (at the next end)", bundleID);
    } else WDLog(@"%@ ended, the pinned engine not ready: its work goes on (or was asked for), shown", bundleID);
    gWDUpdating = NO;
    WDEngineAlertShow([e[@"name"] isKindOfClass:[NSString class]] ? e[@"name"] : nil);
}
static void WDUpdateShow(NSString *bundleID) {   // (514b; main thread)
    if (WDEngineAlertUp()) return;   // (its words are about another app's wait: that first)
    gWDUpdating = YES; gWDUpdateSince = [[NSDate date] timeIntervalSince1970];
    gWDUpdateAsk = MSBDWebAppAsk(@"reconcile", nil);   // (also when no alert can be shown now)
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    WDEngineAlertShow([e[@"name"] isKindOfClass:[NSString class]] ? e[@"name"] : nil);
}
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {
    // (332, review 329 307-F2: the end a Home Screen Delete brings asks nothing for the app -- its icon request went into the one request place
    //  before the Delete's remove, which then waited behind a registration of the app it deletes; the same for 334's engine ask)
    if (MSBDWebAppIsID(bundleID) && !MSBDWebAppHomeDeleting(bundleID)) WDEngineNoteEnded(bundleID);   // (334: first -- a web app that could not open has no icon of its own to ask for yet)
    if (MSBDWebAppIsID(bundleID) && !MSBDWebAppHomeDeleting(bundleID) && !WDAskPending(bundleID, 0)) MSBDWebAppSiteIconNoteLeft(bundleID);
}

// ---- 291e (NF-1): the new icon shown at once, on every iPadOS ---------------------------------------------------------------------------------
// The tool has registered an app with its new icon (kMSBDWebAppIconShownName, its state the app's id). iPadOS 16.7.7 and 18.5 show the new picture
// by themselves then; iPadOS 15.6.1 kept the old one in the Dock until a respring (the candidate rows: 6 of 6, Aerial and engine none; the bundle and Settings
// had the new one, and a respring showed it). So SpringBoard reloads that app's picture itself, as an app's update does and as a theme engine
// reloads one icon (SnowBoard: -[SBIcon reloadIconImage], 15 to 18): the icon model's icon of the app (Home Screen, App Library, the Dock's own
// icons) and every icon the Dock's views show for it (its recents may hold icons of their own), each once; SpringBoard's image caches and the icon
// views follow their icon. The Dock's views are laid out again, so our Dock's own copies of its pictures (Glass Shelf's reflections) are taken
// again. 291f: three passes (1, 4 and 10 s), after IconServices' cached pictures of the app were dropped (below): the 291e reload alone ran on
// 15.6.1 and 17.5.1 and was handed the old picture again (1 of 1 icons reloaded, the Dock and the Home Screen still the letter).
static BOOL WDVoidCall(id o, SEL s) {   // (a method without arguments or result, in exactly that shape)
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t || strcmp(t, "v16@0:8")) return NO;
    ((void (*)(id, SEL))objc_msgSend)(o, s);
    return YES;
}
static void WDDockIconViews(UIView *v, NSString *bundleID, NSMutableArray *icons, NSMutableSet<NSValue *> *lists, int depth, int *budget) {
    if (!v || depth > 14 || --(*budget) < 0) return;
    if ([v isKindOfClass:(Class)objc_getClass("SBIconView")] && [v respondsToSelector:NSSelectorFromString(@"icon")]) {
        id icon = ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"icon"));
        id b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? ((id (*)(id, SEL))objc_msgSend)(icon, NSSelectorFromString(@"applicationBundleID")) : nil;
        if ([b isKindOfClass:[NSString class]] && [b isEqualToString:bundleID]) {
            if ([icons indexOfObjectIdenticalTo:icon] == NSNotFound) [icons addObject:icon];
            if (v.superview) [lists addObject:[NSValue valueWithNonretainedObject:v.superview]];
        }
        return;
    }
    for (UIView *c in v.subviews) WDDockIconViews(c, bundleID, icons, lists, depth + 1, budget);
}
static NSArray<UIView *> *WDDockWindows(void) {   // (SpringBoard's Dock windows: the floating Dock's, every engine and Dock side)
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) [out addObject:w];
    }
    return out;
}
// 307: a rename registers the app the same way (the tool's same note): every icon view of the app SpringBoard shows (the Home Screen's pages, the
// App Library, the Dock) sets its label again from SpringBoard's name of the app (-[SBIconView _updateLabel], 15.6.1 to 18.5) -- in case iPadOS
// kept the old label of an app whose name changed. Views only, at most 12000 of SpringBoard's views looked at.
static void WDLabelViews(UIView *v, NSString *bundleID, NSMutableArray<UIView *> *out, int depth, int *budget) {
    if (!v || depth > 24 || --(*budget) < 0) return;
    if ([v isKindOfClass:(Class)objc_getClass("SBIconView")] && [v respondsToSelector:NSSelectorFromString(@"icon")]) {
        id icon = ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"icon"));
        id b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? ((id (*)(id, SEL))objc_msgSend)(icon, NSSelectorFromString(@"applicationBundleID")) : nil;
        if ([b isKindOfClass:[NSString class]] && [b isEqualToString:bundleID]) [out addObject:v];
        return;
    }
    for (UIView *c in v.subviews) WDLabelViews(c, bundleID, out, depth + 1, budget);
}
static NSUInteger WDLabelsAgain(NSString *bundleID) {
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    int budget = 12000;
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) if (!w.hidden) WDLabelViews(w, bundleID, views, 0, &budget);
    }
    NSUInteger n = 0;
    for (UIView *v in views) if (WDVoidCall(v, NSSelectorFromString(@"_updateLabel"))) n++;
    return n;
}
// (logs: whether SpringBoard's name of the app is the record's -- the device rows' evidence of where a kept old name sits; never the names)
static NSString *WDNameState(NSString *bundleID) {
    id c = nil;
    Class cc = objc_getClass("SBApplicationController");
    SEL e = NSSelectorFromString(@"sharedInstanceIfExists"), s = NSSelectorFromString(@"sharedInstance");
    if ([(id)cc respondsToSelector:e]) c = ((id (*)(id, SEL))objc_msgSend)((id)cc, e); else if ([(id)cc respondsToSelector:s]) c = ((id (*)(id, SEL))objc_msgSend)((id)cc, s);
    SEL a = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    id app = [c respondsToSelector:a] ? ((id (*)(id, SEL, id))objc_msgSend)(c, a, bundleID) : nil;
    id shown = [app respondsToSelector:NSSelectorFromString(@"displayName")] ? ((id (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"displayName")) : nil;
    id rec = MSBDWebAppEntryForID(WDRecord(), bundleID)[@"name"];
    return !shown ? @"SpringBoard has no name for it" : [shown isEqual:rec] ? @"SpringBoard's name is the record's" : @"SpringBoard's name is NOT the record's";
}
// ---- 331 (NF-1 on iPads that run SnowBoard: the new icon still showed only after a respring) --------------------------------------------------
// SnowBoard (1.5.37; its SnowBoardBase.dylib read on the Mac) answers SpringBoard's picture of every app itself on iPadOS 15 to 18: its
// SBApplicationIcon -iconImageWithInfo:, -generateIconImageWithInfo: and -genericIconImageWithInfo: (and its own picture-view update) look in its
// masked-picture cache first (-[SnowBoardThemeLoader maskedCachedIcons], an NSCache), keyed by the app's bundle id, the size asked and the scale
// (+[SnowBoardThemeLoader cachedMaskImageKeyWithIdentifier:andSize:andScale:]). Only on a miss does it take the app's picture (a theme's, else
// SpringBoard's own, from IconServices), mask it (its corner radius) and keep it. Nothing in SnowBoard drops one app's entries: only its theme
// reload makes a new cache (snowboardutil -f); its soft refresh (-s) and SpringBoard's reload keep them. So the reload below was handed
// SnowBoard's kept letter tile (the 15.6.1 and 17.5.1 rows: IconServices already drew the new icon; -f showed it at once, no respring). Before each
// pass, exactly that app's entries are dropped, through SnowBoard's own key maker, for every size SpringBoard asks it for: each image cache's
// and each shown view's size (-iconImageInfo), and the default icon size in pixels at the screen's scale (the key of SnowBoard's picture-view
// update). SnowBoard then masks the new picture once (a theme's picture for the app still wins). No hook; nothing else of SnowBoard's is
// touched; without SnowBoard, or with another shape of it, nothing is done.
typedef struct { CGSize size; CGFloat scale; CGFloat continuousCornerRadius; } WDSBInfo;   // (SpringBoard's SBIconImageInfo, 15.6.1-18.5)
static BOOL WDSBHas(id o, const char *sel, const char *types) {   // (o, an object or a class, answers sel in exactly that shape)
    Method m = o ? class_getInstanceMethod(object_getClass(o), sel_registerName(sel)) : NULL;
    return m && !strcmp(method_getTypeEncoding(m), types);
}
static id WDSBGet(id o, const char *sel) { return WDSBHas(o, sel, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(o, sel_registerName(sel)) : nil; }
static void WDSBSize(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, CGFloat w, CGFloat h, CGFloat s) {
    if (w > 0 && h > 0 && s > 0) sizes[[NSString stringWithFormat:@"%.3f %.3f %.3f", w, h, s]] = @[ @(w), @(h), @(s) ];
}
static void WDSBTake(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, id o, CGFloat screen) {   // (o's -iconImageInfo)
    if (!WDSBHas(o, "iconImageInfo", "{SBIconImageInfo={CGSize=dd}dd}16@0:8")) return;
    NSMethodSignature *sig = [o methodSignatureForSelector:sel_registerName("iconImageInfo")];
    if (sig.methodReturnLength != sizeof(WDSBInfo)) return;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];   // (a struct of four doubles: no ABI guess)
    inv.selector = sel_registerName("iconImageInfo");
    WDSBInfo i = { { 0, 0 }, 0, 0 };
    @try { [inv invokeWithTarget:o]; [inv getReturnValue:&i]; } @catch (NSException *e) { return; }
    WDSBSize(sizes, i.size.width, i.size.height, i.scale != 0 ? i.scale : screen);   // (SnowBoard's rule: a zero scale is the screen's)
}
// The sizes SpringBoard asks the app's picture in: its image caches' (icon manager, app switcher, notifications, tables), each view that shows
// the icon (SpringBoard's own lookup and the Dock's windows) with its own cache, and the default icon size in pixels.
static NSDictionary<NSString *, NSArray<NSNumber *> *> *WDSBSizes(id icon, NSString *bundleID) {
    NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes = [NSMutableDictionary dictionary];
    CGFloat screen = [UIScreen mainScreen].scale;
    id ctl = WDSBGet((id)objc_getClass("SBIconController"), "sharedInstance"), mgr = WDSBGet(ctl, "iconManager");
    for (NSString *g in @[ @"iconImageCache", @"addWidgetSheetIconImageCache" ]) WDSBTake(sizes, WDSBGet(mgr, g.UTF8String), screen);
    for (NSString *g in @[ @"appSwitcherHeaderIconImageCache", @"notificationIconImageCache", @"tableUIIconImageCache" ]) WDSBTake(sizes, WDSBGet(ctl, g.UTF8String), screen);
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    if (icon && WDSBHas(mgr, "enumerateDisplayedIconViewsForIcon:usingBlock:", "v32@0:8@16@?24")) {
        void (^take)(id) = ^(id v) { if ([v isKindOfClass:[UIView class]] && [views indexOfObjectIdenticalTo:v] == NSNotFound) [views addObject:v]; };
        @try { ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, sel_registerName("enumerateDisplayedIconViewsForIcon:usingBlock:"), icon, take); } @catch (NSException *e) {}
    }
    NSMutableArray *dockIcons = [NSMutableArray array];
    NSMutableSet<NSValue *> *lists = [NSMutableSet set];
    int budget = 4000;
    for (UIView *w in WDDockWindows()) WDDockIconViews(w, bundleID, dockIcons, lists, 0, &budget);
    for (NSValue *l in lists) for (UIView *v in ((UIView *)l.nonretainedObjectValue).subviews)
        if ([views indexOfObjectIdenticalTo:v] == NSNotFound && [WDSBGet(WDSBGet(v, "icon"), "applicationBundleID") isEqual:bundleID]) [views addObject:v];
    for (UIView *v in views) { WDSBTake(sizes, v, screen); WDSBTake(sizes, WDSBGet(v, "iconImageCache"), screen); }
    Class iv = objc_getClass("SBIconView");
    if (WDSBHas((id)iv, "defaultIconImageSize", "{CGSize=dd}16@0:8")) {   // (SnowBoard's picture-view key: this size times the screen's scale)
        CGSize d = ((CGSize (*)(id, SEL))objc_msgSend)((id)iv, sel_registerName("defaultIconImageSize"));
        WDSBSize(sizes, d.width * screen, d.height * screen, screen);
    }
    return sizes;
}
// SnowBoard 2.0 (2.0.5 read too: the same masked cache and key maker, plus SnowBoardIconSnapshot for iPadOS 18's icon layers) also has its own
// per-app drop for its rendered stock pictures, -[SnowBoardIconSnapshot invalidateStockIconForIdentifier:] (its own SBLeafIcon -reloadIconImage
// calls it before SpringBoard's); it is called here as well, so an icon the reload does not reach is dropped too.
// Drops SnowBoard's kept pictures of the app (each size); the number of masked entries it held, or -1 when SnowBoard is not loaded or not in its
// shape. *stock: SnowBoard 2.0's own per-app drop was called.
static NSInteger WDSnowBoardForget(id icon, NSString *bundleID, NSUInteger *asked, BOOL *stock) {
    if (asked) *asked = 0;
    if (stock) *stock = NO;
    Class loader = objc_getClass("SnowBoardThemeLoader");
    id shared = loader ? WDSBGet((id)loader, "sharedInstance") : nil;
    id snapshot = WDSBGet(shared, "iconSnapshot");
    BOOL dropStock = WDSBHas(snapshot, "invalidateStockIconForIdentifier:", "v24@0:8@16");
    if (dropStock) {
        @try { ((void (*)(id, SEL, id))objc_msgSend)(snapshot, sel_registerName("invalidateStockIconForIdentifier:"), bundleID); if (stock) *stock = YES; } @catch (NSException *e) {}
    }
    id cache = WDSBGet(shared, "maskedCachedIcons");
    if (!WDSBHas((id)loader, "cachedMaskImageKeyWithIdentifier:andSize:andScale:", "@48@0:8@16{CGSize=dd}24d40") || ![cache isKindOfClass:[NSCache class]]) return dropStock ? 0 : -1;
    NSDictionary<NSString *, NSArray<NSNumber *> *> *sizes = WDSBSizes(icon, bundleID);
    NSInteger held = 0;
    for (NSArray<NSNumber *> *s in sizes.allValues) {
        id key = nil;
        @try { key = ((id (*)(id, SEL, id, CGSize, CGFloat))objc_msgSend)((id)loader, sel_registerName("cachedMaskImageKeyWithIdentifier:andSize:andScale:"), bundleID, CGSizeMake(s[0].doubleValue, s[1].doubleValue), s[2].doubleValue); } @catch (NSException *e) { key = nil; }
        if (![key isKindOfClass:[NSString class]] || ![(NSString *)key hasPrefix:bundleID]) continue;   // (only keys of this app)
        if ([(NSCache *)cache objectForKey:key]) held++;
        [(NSCache *)cache removeObjectForKey:key];
    }
    if (asked) *asked = sizes.count;
    return held;
}
static void WDShowNewIcon(NSString *bundleID, int pass) {
    if (!MSBDWebAppIDIsOurs(bundleID)) return;
    NSMutableArray *icons = [NSMutableArray array];
    id model = WDIconModel();
    SEL appIcon = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
    id icon = nil;
    if ([model respondsToSelector:appIcon]) @try { icon = ((id (*)(id, SEL, id))objc_msgSend)(model, appIcon, bundleID); } @catch (NSException *e) { icon = nil; }
    if (icon) [icons addObject:icon];
    NSUInteger fromModel = icons.count;
    NSMutableSet<NSValue *> *lists = [NSMutableSet set];
    int budget = 4000;
    for (UIView *w in WDDockWindows()) WDDockIconViews(w, bundleID, icons, lists, 0, &budget);
    NSUInteger asked = 0;
    BOOL stock = NO;
    NSInteger held = WDSnowBoardForget(icon, bundleID, &asked, &stock);   // (331: before the reload, so SnowBoard masks the new picture)
    if (held < 0) WDLog(@"%@: no SnowBoard (pass %d)", bundleID, pass);
    else WDLog(@"%@: SnowBoard's kept pictures of it dropped (pass %d): %ld held of %lu sizes asked%@", bundleID, pass, (long)held, (unsigned long)asked,
               stock ? @", its stock pictures dropped" : @"");
    NSUInteger n = 0;
    for (id i in icons) if (WDVoidCall(i, NSSelectorFromString(@"reloadIconImage"))) n++;
    for (NSValue *l in lists) { UIView *list = l.nonretainedObjectValue; [list setNeedsLayout]; [list.superview setNeedsLayout]; }
    NSUInteger labels = WDLabelsAgain(bundleID);
    WDLog(@"%@: its new icon shown (pass %d): %lu of %lu icons reloaded (%lu from the icon model, %lu more in the Dock's views), %lu Dock lists laid out, %lu labels set again (%@)",
          bundleID, pass, (unsigned long)n, (unsigned long)icons.count, (unsigned long)fromModel, (unsigned long)(icons.count - fromModel), (unsigned long)lists.count,
          (unsigned long)labels, WDNameState(bundleID));
}
// ---- 291f (NF-1 still on 15.6.1 and 17.5.1: the Dock AND the Home Screen kept the letter after 291e's reload) --------------------------------
// The picture SpringBoard draws for an app is IconServices': SpringBoardHome's _SBHGetApplicationIconImage (behind -[SBApplication
// icon:imageWithInfo:], 15.6.1 to 18.5) makes an ISIcon for the bundle id and asks it -prepareImageForDescriptor:. IconServices answers from its
// cache, whose key for an app is made from the app's LaunchServices record (its persistentIdentifier, plus an alternate icon's name) -- not from
// the icon files, their names or the version (-[ISBundleIdentifierIcon initWithBundleIdentifier:], 15.6.1 and 17.5.1 IPSW reads). So 291e's
// reload asked again and, on 15.6.1 and 17.5.1, was handed the cached old picture (16.7.7 and 18.5 dropped it by themselves); a respring later
// showed the new one. The cache is dropped the way IconServices itself offers for one app: _ISInvalidateCacheEntriesForBundleIdentifier (its
// icon cache service's clearCachedItemsForBundeID:reply:, present on 15.6.1 and 17.5.1), a synchronous call to iconservicesagent -- so off the
// main thread; the reload passes follow once it returned (or after kWDClearWait at most). Then IconServices draws the bundle's files again.
// Only this app's entries; never IconServices' whole cache.
static const double kWDClearWait = 3.0;
typedef void (*WDISClearFn)(NSString *);
static WDISClearFn WDISClear(void) {
    static WDISClearFn fn; static dispatch_once_t once;
    dispatch_once(&once, ^{ fn = (WDISClearFn)dlsym(RTLD_DEFAULT, "_ISInvalidateCacheEntriesForBundleIdentifier"); });
    return fn;
}
#if DEBUG
// (debug builds: what each layer holds at each step, so a device row's log names the layer that kept an old picture: the bundle's own file,
//  IconServices' answer to the same request SpringBoard makes, and the picture the Dock's icon views show; the app's record key with it. A value
//  per picture: 8x8 pixels at 4 bits a channel, hashed, and the middle's colour.)
static NSString *WDPicValue(CGImageRef img) {
    if (!img) return @"none";
    uint8_t px[8 * 8 * 4] = {0};
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, 8, 8, 8, 32, cs, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!c) return @"none";
    CGContextDrawImage(c, CGRectMake(0, 0, 8, 8), img);
    CGContextRelease(c);
    uint64_t h = 1469598103934665603ULL;
    unsigned r = 0, g = 0, b = 0;
    for (int i = 0; i < 64; i++) {
        for (int k = 0; k < 4; k++) { h ^= px[i * 4 + k] >> 4; h *= 1099511628211ULL; }
        if (i / 8 >= 2 && i / 8 <= 5 && i % 8 >= 2 && i % 8 <= 5) { r += px[i * 4]; g += px[i * 4 + 1]; b += px[i * 4 + 2]; }
    }
    return [NSString stringWithFormat:@"%08llx/%02x%02x%02x", (unsigned long long)(h & 0xffffffffULL), r / 16, g / 16, b / 16];
}
static BOOL WDShape(id o, const char *sel, const char *types) {   // (o answers sel in exactly that shape)
    Method m = o ? class_getInstanceMethod(object_getClass(o), sel_registerName(sel)) : NULL;
    return m && !strcmp(method_getTypeEncoding(m), types);
}
static id WDTyped(id o, const char *sel, const char *types) {   // (a getter, only in exactly that shape)
    return WDShape(o, sel, types) ? ((id (*)(id, SEL))objc_msgSend)(o, sel_registerName(sel)) : nil;
}
// (the init calls through declared methods: ARC then hands the object over as an init does, class-cluster placeholders included)
@protocol WDLSRecordMake
- (instancetype)initWithBundleIdentifier:(NSString *)bundleID allowPlaceholder:(BOOL)placeholder error:(NSError **)error;
@end
@protocol WDISIconMake
- (instancetype)initWithBundleIdentifier:(NSString *)bundleID;
- (id)prepareImageForDescriptor:(id)descriptor;
@end
@protocol WDISDescriptorMake
- (instancetype)initWithSize:(CGSize)size scale:(CGFloat)scale;
@end
@protocol WDISImage
- (CGImageRef)CGImage;
@end
static NSString *WDBackLayers(NSString *bundleID) {   // (off the main thread: the record key, the bundle's file, IconServices' answer)
    NSString *key = @"?", *digest = @"?", *file = @"none", *is = @"none";
    id ra = [(Class)objc_getClass("LSApplicationRecord") alloc];
    id rec = WDShape(ra, "initWithBundleIdentifier:allowPlaceholder:error:", "@36@0:8@16B24^@28") ? [(id<WDLSRecordMake>)ra initWithBundleIdentifier:bundleID allowPlaceholder:NO error:NULL] : nil;
    id pid = WDTyped(rec, "persistentIdentifier", "@16@0:8");
    if ([pid isKindOfClass:[NSData class]] && [pid length] >= 8) {
        const uint8_t *p = (const uint8_t *)[pid bytes] + [pid length] - 8;
        key = [NSString stringWithFormat:@"%02x%02x%02x%02x%02x%02x%02x%02x", p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7]];
    }
    NSDictionary *e = MSBDWebAppEntryForID(WDRecord(), bundleID);
    NSString *bundle = [e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil;
    UIImage *png = bundle ? [UIImage imageWithContentsOfFile:[bundle stringByAppendingPathComponent:MSBDWebAppIconFileFor(120)]] : nil;
    if (png.CGImage) file = WDPicValue(png.CGImage);
    id ia = [(Class)objc_getClass("ISIcon") alloc], da = [(Class)objc_getClass("ISImageDescriptor") alloc];
    id icon = WDShape(ia, "initWithBundleIdentifier:", "@24@0:8@16") ? [(id<WDISIconMake>)ia initWithBundleIdentifier:bundleID] : nil;
    id desc = WDShape(da, "initWithSize:scale:", "@40@0:8{CGSize=dd}16d32") ? [(id<WDISDescriptorMake>)da initWithSize:CGSizeMake(60, 60) scale:2.0] : nil;
    id d = WDTyped(icon, "digest", "@16@0:8");
    if ([d isKindOfClass:[NSUUID class]]) digest = [[(NSUUID *)d UUIDString] substringToIndex:8];
    id img = desc && WDShape(icon, "prepareImageForDescriptor:", "@24@0:8@16") ? [(id<WDISIconMake>)icon prepareImageForDescriptor:desc] : nil;
    if (WDShape(img, "CGImage", "^{CGImage=}16@0:8")) is = WDPicValue([(id<WDISImage>)img CGImage]);
    return [NSString stringWithFormat:@"key %@ digest %@, bundle file %@, IconServices %@", key, digest, file, is];
}
static NSString *WDDockPictures(NSString *bundleID) {   // (main thread: what the Dock's icon views of the app show)
    NSMutableArray *icons = [NSMutableArray array], *vals = [NSMutableArray array];
    NSMutableSet<NSValue *> *lists = [NSMutableSet set];
    int budget = 4000;
    for (UIView *w in WDDockWindows()) WDDockIconViews(w, bundleID, icons, lists, 0, &budget);
    for (NSValue *l in lists) for (UIView *v in ((UIView *)l.nonretainedObjectValue).subviews) {
        if (![v isKindOfClass:(Class)objc_getClass("SBIconView")] || ![WDTyped(WDTyped(v, "icon", "@16@0:8"), "applicationBundleID", "@16@0:8") isEqual:bundleID]) continue;
        UIView *pic = WDTyped(v, "_iconImageView", "@16@0:8");
        CALayer *layers[3] = { pic.layer, nil, nil };
        id cl = WDTyped(pic, "contentsLayer", "@16@0:8");
        if ([cl isKindOfClass:[CALayer class]]) layers[1] = cl;
        layers[2] = pic.layer.sublayers.firstObject;
        CGImageRef img = NULL;
        for (int i = 0; i < 3 && !img; i++) { id c = layers[i].contents; if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGImageGetTypeID()) img = (__bridge CGImageRef)c; }
        [vals addObject:WDPicValue(img)];
    }
    return vals.count ? [vals componentsJoinedByString:@" "] : @"(not in the Dock)";
}
static void WDLayersNote(NSString *bundleID, NSString *when) {
    NSString *dock = WDDockPictures(bundleID);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *back = WDBackLayers(bundleID);
        dispatch_async(dispatch_get_main_queue(), ^{ WDLog(@"%@: pictures %@: %@; Dock %@", bundleID, when, back, dock); });   // (the log is written from the main queue)
    });
}
#define WDLAYERS(b, w) WDLayersNote(b, w)
#else
#define WDLAYERS(b, w) do { } while (0)
#endif
// The tool's note for one app (main queue): IconServices' cached pictures of it dropped off the main thread, then the reload passes at 1, 4 and
// 10 s after that (SpringBoard's own handling of the registration first; LaunchServices' and IconServices' sides settle on their own queues), once.
static void WDIconShown(NSString *appID) {
    if (!MSBDWebAppIDIsOurs(appID)) return;
    WDLog(@"%@: registered with its new icon: shown at once", appID);
    WDLAYERS(appID, @"at the note");
    __block BOOL started = NO;   // (main queue only)
    void (^passes)(NSString *) = ^(NSString *how) {
        if (started) return;
        started = YES;
        WDLog(@"%@: IconServices' cached pictures of it %@", appID, how);
        for (int pass = 0; pass < 3; pass++)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((pass == 2 ? 10.0 : pass ? 4.0 : 1.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                WDShowNewIcon(appID, pass);
                WDLAYERS(appID, ([NSString stringWithFormat:@"after pass %d", pass]));
                if (pass == 2) MSBDWebAppHomeNameCheck(appID, 0);   // (307: a new name SpringBoard did not take is said plainly)
            });
    };
    WDISClearFn clear = WDISClear();
    if (!clear) { passes(@"not dropped (no per-app clear in this IconServices)"); return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
        clear(appID);
        double ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0;
        dispatch_async(dispatch_get_main_queue(), ^{ passes([NSString stringWithFormat:@"dropped (%.0f ms)", ms]); });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kWDClearWait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        passes([NSString stringWithFormat:@"not dropped within %.0f s (shown without it)", kWDClearWait]);
    });
}
static int gWDIconShownToken = NOTIFY_TOKEN_INVALID;
static void WDIconShownWatch(void) {
    if (gWDIconShownToken != NOTIFY_TOKEN_INVALID) return;
    notify_register_dispatch(kMSBDWebAppIconShownName, &gWDIconShownToken, dispatch_get_main_queue(), ^(int token) {
        uint64_t state = 0;
        notify_get_state(token, &state);
        NSString *appID = MSBDWebAppIDFromState(state);
        if (appID) WDIconShown(appID);
    });
}
// 307: the icon menus' Rename row (MSBDWebAppHome.m) starts the listening too -- a rename before any app came to the front is heard.
__attribute__((visibility("hidden"))) void MSBDWebAppDockWatchIcons(void) { WDIconShownWatch(); }
// The menu bar's app changed (MSBDCoreInit's tick, an app in front): from the first one on, SpringBoard listens for new icons (Settings comes to
// the front before any of its icon changes, so they are heard too; nothing listens before the first app). 291e (NF-2b): a web app in front is
// told to Settings (kMSBDWebAppFrontName), whose Open waits for it.
static int gWDFrontToken = NOTIFY_TOKEN_INVALID;
__attribute__((visibility("hidden"))) void MSBDWebAppDockNoteFront(NSString *bundleID) {
    WDIconShownWatch();
    uint64_t v = MSBDWebAppIDToState(bundleID);
    if (!v) return;
    if (gWDFrontToken == NOTIFY_TOKEN_INVALID && notify_register_check(kMSBDWebAppFrontName, &gWDFrontToken) != NOTIFY_STATUS_OK) { gWDFrontToken = NOTIFY_TOKEN_INVALID; return; }
    notify_set_state(gWDFrontToken, v);
    notify_post(kMSBDWebAppFrontName);
}

#else
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteLeft(NSString *bundleID) {}
__attribute__((visibility("hidden"))) void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {}
__attribute__((visibility("hidden"))) void MSBDWebAppDockNoteFront(NSString *bundleID) {}
__attribute__((visibility("hidden"))) void MSBDWebAppDockWatchIcons(void) {}
__attribute__((visibility("hidden"))) NSArray<NSDictionary *> *MSBDWebAppRecordApps(void) { return @[]; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppIDIsOurs(NSString *bundleID) { return NO; }
__attribute__((visibility("hidden"))) NSString *MSBDWebAppIDAtPath(NSString *path, BOOL *alias) { if (alias) *alias = NO; return nil; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAliasFor(NSString *src, NSString **target, NSString **aliasName) { return NO; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppOpenSettings(NSString *bundleID) { return NO; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAddToDockRow(NSString *bundleID, NSDictionary *page, NSString **address, NSString **name) { return NO; }
__attribute__((visibility("hidden"))) void MSBDWebAppAddToDockPick(NSString *address, NSString *name) {}
__attribute__((visibility("hidden"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) { return nil; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) { return NO; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppWaitsForEngine(NSString *bundleID) { return NO; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) { return NO; }
__attribute__((visibility("hidden"))) void MSBDWebAppOpenResultRefuse(id block) {}
__attribute__((visibility("hidden"))) void MSBDWebAppGuardStart(void) {}
#endif
