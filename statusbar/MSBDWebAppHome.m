// MSBDWebAppHome.m -- Web Apps (307): a web app's icon on the Home Screen, in the App Library and in the Dock, as any app's. The rules are
// common/WebAppRecord.h's (tested on the Mac, tools/test-webapprecord.sh); the tool's verbs are webapps/helper/main.m's (test-webapptool.sh).
//
//  - ADD 1, Delete App. iPadOS takes a web app (a system-type bundle in /var/jb) as an app that can't be deleted: its icon offered only Remove
//    from Home Screen (SpringBoard's SBHideAppIconAlertItem). For the record's web apps only, SpringBoard is told what it is told of an App Store
//    app: -[SBApplicationInfo uninstallCapability] 1 (iPadOS's own value for a user app: -[SBApplication isUninstallSupported] and
//    -[SBIconController isUninstallSupportedForIcon:] then say YES, so the menus offer Remove App / Delete App and jiggle mode its minus, as for
//    any app). Its uninstall request (-[SBApplicationController requestUninstallApplicationWithBundleIdentifier:options:withCompletion:]) would
//    go to iPadOS's uninstall service, which shows the alerts for an App Store app and can't delete a /var/jb bundle: for a web app SpringBoard
//    shows iPadOS's own alerts itself, in iPadOS's own words (InstallCoordination's IXUninstallAlert table, English if it can't be read) --
//    from the Home Screen or the Dock "Remove “X”?" with Delete App / Remove from Home Screen / Cancel, then "Delete “X”?"; from the App
//    Library "Delete “X”?" at once (the request's options, bit 0: WebAppRecord.h MSBDWebAppHomeDeleteOffersRemove) -- and Delete goes to the
//    tool's remove, Settings > Web Apps > Delete Web App's (bundle, data, Dock place, the engine with the last app). A running app is ended
//    first, as iPadOS ends an app it deletes (our one force quit, MSBDForceQuitApp; the tool ends what is left). The request's completion is
//    told what iPadOS's own completion tells it (WebAppRecord.h MSBDWebAppHomeDeleteResult): the icon goes only once the tool has deleted the
//    app; while the tool works SpringBoard's library callouts wait, as iPadOS's own request holds them (-[SBApplicationLibraryObserver
//    suspendCalloutsAssertionWithReason:]), so the app's unregistering does not overtake the icon's own uninstall. -[SBApplicationController
//    uninstallApplication:] (the icon's completed uninstall) never sends one of our web apps to iPadOS's uninstall service either.
//  - ADD 2, Rename: a Rename row in a web app's Haptic Touch menu (Home Screen, App Library, Dock; only web apps), next to our other rows,
//    titled with SpringBoard's own word for Rename; the same field and rule as Settings' Name row, the same `rename` request: the new name is
//    shown at once, or once the app has closed when it is running (291d: registering a running app again ends it on iPadOS 15 and 16).
//    Wherever the rename came from (here or Settings), SpringBoard's name of the app still the old one 20 s after the registration (its
//    labels then keep it until a respring: NF-1 for a name) is said plainly in an alert (MSBDWebAppHomeNameCheck, from the Dock's icon pass).
//  - Every hooked method's types checked first, the same on 15.6.1, 16.7.7, 17.5.1 and 18.5 (methtypes reads of the IPSWs, 307); the Delete
//    hooks go in together or not at all. W10: nothing here is hooked until Web Apps has been used (the record there), then once.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <sys/stat.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#include "../common/WebAppsRule.h"
#include "../common/WebAppRecord.h"
#include "../common/Asked.h"
#include "../common/WebEngine.h"
#import "../common/FocusLock.h"
#include "../common/AlertQueue.h"

#if DEBUG
__attribute__((visibility("hidden"))) void MSBDCoreLogWrite(NSString *line);
#define WHLog(...) MSBDCoreLogWrite([@"[webhome] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define WHLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif

__attribute__((visibility("hidden"))) void MSBDWebAppHomeInit(void);

#if MSBD_WEBAPPS_SHIPPED
__attribute__((visibility("hidden"))) BOOL MSBDWebAppIDIsOurs(NSString *bundleID);                     // (MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) NSString *MSBDWebAppIDAtPath(NSString *path, BOOL *alias);         // (MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) NSArray<NSDictionary *> *MSBDWebAppRecordApps(void);              // (MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args);       // (MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDWebAppDockWatchIcons(void);                                // (MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDWebAppGuardStart(void);                                    // (372d: MSBDWebAppDock.m)
__attribute__((visibility("hidden"))) void MSBDWebAppHomeNameCheck(NSString *bundleID, int tries);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppHomeDeleting(NSString *bundleID);                       // (332: MSBDWebAppDock.m asks)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppProcessOf(id app, int *pid, BOOL *onScreen, int *taskRunning);   // (MSBDWebAppUnload.m)
__attribute__((visibility("default"))) void MSBDForceQuitApp(NSString *bundleID);                         // (MSBDWindowCore.x)

static NSString * const kWHRenameType = @"com.besiktasliseba.webapps.rename";

static BOOL WHShape(Method m, const char *types) { const char *t = m ? method_getTypeEncoding(m) : NULL; return t && !strcmp(t, types); }
static id WHTyped(id o, const char *sel, const char *types) {   // (a getter, only in exactly that shape)
    Method m = o ? class_getInstanceMethod(object_getClass(o), sel_registerName(sel)) : NULL;
    return WHShape(m, types) ? ((id (*)(id, SEL))objc_msgSend)(o, sel_registerName(sel)) : nil;
}
static NSDictionary *WHEntry(NSString *bundleID) {
    for (NSDictionary *e in MSBDWebAppRecordApps()) if ([e[@"id"] isEqual:bundleID]) return e;
    return nil;
}
static id WHAppController(void) { return MSBDAlertShared("SBApplicationController"); }
static id WHApp(NSString *bundleID) {
    id c = WHAppController();
    Method m = c ? class_getInstanceMethod(object_getClass(c), sel_registerName("applicationWithBundleIdentifier:")) : NULL;
    return WHShape(m, "@24@0:8@16") ? ((id (*)(id, SEL, id))objc_msgSend)(c, sel_registerName("applicationWithBundleIdentifier:"), bundleID) : nil;
}
// The name the app shows now (SpringBoard's, LaunchServices' name of it: a running app renamed keeps it until it has closed), else the record's.
static NSString *WHShownName(NSString *bundleID) {
    NSString *n = WHTyped(WHApp(bundleID), "displayName", "@16@0:8");
    if ([n isKindOfClass:[NSString class]] && n.length) return n;
    NSString *r = WHEntry(bundleID)[@"name"];
    return [r isKindOfClass:[NSString class]] ? r : @"";
}

// ---- iPadOS's own words ---------------------------------------------------------------------------------------------------------------------
// One string of a system bundle's table, else the English one; a "%@" in it (one, and no other format) takes `name`.
static NSString *WHWord(NSBundle *b, NSString *table, NSString *key, NSString *english, NSString *name) {
    NSString *s = b ? [b localizedStringForKey:key value:@"" table:table] : nil;
    if (![s isKindOfClass:[NSString class]] || !s.length || [s isEqualToString:key]) s = english;
    if (!name) return [s rangeOfString:@"%"].location == NSNotFound ? s : english;
    NSUInteger slots = [s componentsSeparatedByString:@"%@"].count - 1, all = [s componentsSeparatedByString:@"%"].count - 1;
    if (slots != 1 || all != 1) s = english;
    return [s stringByReplacingOccurrencesOfString:@"%@" withString:name];
}
static NSBundle *WHIXBundle(void) {   // (iPadOS's uninstall alerts: InstallCoordination's IXUninstallAlert table, 15.6.1's keys)
    static NSBundle *b; static dispatch_once_t once;
    dispatch_once(&once, ^{ b = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/InstallCoordination.framework"]; });
    return b;
}
static NSString *WHIX(NSString *key, NSString *english, NSString *name) { return WHWord(WHIXBundle(), @"IXUninstallAlert", key, english, name); }
static NSString *WHRenameTitle(void) {   // (SpringBoardHome's own "Rename", its folder menu's)
    static NSString *t; static dispatch_once_t once;
    dispatch_once(&once, ^{ t = WHWord([NSBundle bundleWithIdentifier:@"com.apple.SpringBoardHome"], @"SpringBoardHome", @"RENAME_FOLDER_APPLICATION_SHORTCUT_ITEM_TITLE", @"Rename", nil); });
    return t;
}

// ---- our alerts (common/AlertQueue.h's window: above everything, put away when the iPad locks) -------------------------------------------------
// The person's own step (a menu row, a minus): shown at once, also while another alert of ours is up. `gone`: the alert was put away by a lock
// (the caller's Cancel).
// (one of ours at a time: a new one puts the one up away -- its `gone` runs, its Cancel)
static UIWindow *gWHWindow;
static void (^gWHGone)(void);
static id gWHLock;   // (SpringBoard holds the keys while the name is typed)
static void WHKeysBack(void) { id l = gWHLock; gWHLock = nil; MSBDFocusUnlock(l); }
static void WHHide(UIWindow *w) {   // (a button of the alert: it settles the alert itself)
    if (!w) return;
    if (gWHWindow == w) { gWHWindow = nil; gWHGone = nil; WHKeysBack(); }
    w.hidden = YES;
}
static UIWindow *WHShow(UIAlertController *a, BOOL keyboard, void (^gone)(void)) {
    if (gWHWindow) {
        UIWindow *old = gWHWindow;
        void (^g)(void) = gWHGone;
        if (old.rootViewController.presentedViewController) [old.rootViewController dismissViewControllerAnimated:NO completion:nil];
        WHHide(old);
        if (g) g();
    }
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
    gWHWindow = w;
    gWHGone = [gone copy];
    if (keyboard) {   // (a key window alone does not have a hardware keyboard's keys: over an app, from the Dock, the name was typed into that app, 656)
        [w makeKeyWindow];
        gWHLock = MSBDFocusLockIn(w.windowScene, @"MacStatusBar web app name", NULL);
    }
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    __weak UIWindow *ww = w;
    MSBDAlertCloseOnLock(w, ^{
        if (gWHWindow != ww) return;   // (settled by a button already, or put away for another)
        void (^g)(void) = gWHGone;
        gWHWindow = nil; gWHGone = nil; WHKeysBack();
        if (g) g();
    });
    return w;
}
// 332 (review 329 307-F5): a notice that is not the person's own step -- an answer that comes later, the name check -- is AlertQueue.h's: never
// over the Lock Screen, Notification Center or Guided Access, and never putting away a dialog that is up (ours: its Cancel would run; another of
// ours): it waits, looked at again every second, for 10 minutes at most.
static void WHSay(NSString *title, NSString *message);
static void WHNotice(NSString *title, NSString *message, int tries) {
    if (MSBDAlertLockedOrCovered() || gWHWindow || MSBDAlertBusy(nil)) {
        if (tries >= 600) { WHLog(@"a notice not shown (locked, covered or another alert up for 10 minutes): %@", title); return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WHNotice(title, message, tries + 1); });
        return;
    }
    WHSay(title, message);
}
static void WHSay(NSString *title, NSString *message) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    __block __weak UIWindow *ww = nil;
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { WHHide(ww); }]];
    ww = WHShow(a, NO, nil);
}

// ---- one request to the root helper, its answer (Settings' MSBWARequest's rules) --------------------------------------------------------------
// Into the one request place (another request waiting there: tried again every 0.5 s for 10 s), then the answer: no answer and no sign of the
// tool's work for 20 s (90 s while the engine's state says it works) -> the same line Settings shows. `done` on the main queue, once.
static void WHWait(NSString *rid, CFAbsoluteTime lastSign, void (^done)(NSString *)) {
    // (332, review 329 307-F1: the request's own answer file, as Settings reads it -- 314 S5; 1.9.0's one file is only deleted now)
    NSString *line = MSBDWebAppAnswerLine([NSData dataWithContentsOfFile:MSBDWebAppAnswerPath(rid)], rid);
    if (line) { done(line); return; }
    NSDictionary *st = MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]);
    double at = [st[@"at"] doubleValue] - kCFAbsoluteTimeIntervalSince1970;
    if (at > lastSign) lastSign = at;
    BOOL working = NO; MSBDWebEngineStateLine(st, &working);
    if (CFAbsoluteTimeGetCurrent() - lastSign >= (working ? 90.0 : 20.0)) { MSBDAskedTakeBack(kMSBDAskWebApp, (__bridge CFStringRef)rid); done(@"error: MacStatusBar&Dock's helper did not answer. Try again; if it keeps happening, install MacStatusBar&Dock again over this one. Don't remove it first: that deletes your web apps."); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WHWait(rid, lastSign, done); });
}
static void WHSend(NSString *verb, NSDictionary *args, int tries, void (^done)(NSString *)) {
    NSString *rid = MSBDWebAppAsk(verb, args);
    if (!rid) {
        if (tries >= 20) { done(@"error: MacStatusBar&Dock's helper is busy. Try again in a moment."); return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WHSend(verb, args, tries + 1, done); });
        return;
    }
    WHLog(@"%@ asked of the tool", verb);
    WHWait(rid, CFAbsoluteTimeGetCurrent(), done);
}

// ---- ADD 1: Delete App ------------------------------------------------------------------------------------------------------------------------
static NSMutableSet<NSString *> *gWHDeleted;   // (apps this file deleted through the tool, for the icon's completed uninstall that follows; main queue)
// 332 (review 329 307-F2 / F3): the apps whose Delete runs now (from the choice to the tool's answer; main queue). A second Delete App on the same
// icon meanwhile is told Cancel at once (no second request, whose "isn't on this iPad any more" said "can't be deleted" and took the app out of
// gWHDeleted while the first was finishing); and the app's end, which the Delete brings, asks for no icon registration of it (MSBDWebAppDock.m).
static NSMutableSet<NSString *> *gWHDeleting;
BOOL MSBDWebAppHomeDeleting(NSString *bundleID) { return bundleID && [gWHDeleting containsObject:bundleID]; }
// Is this SpringBoard app info one of the record's web apps, in its one place (the id AND the bundle: WebAppRecord.h's rule)?
static BOOL WHInfoIsOurs(id info) {
    NSString *bid = WHTyped(info, "bundleIdentifier", "@16@0:8");
    if (![bid isKindOfClass:[NSString class]] || !MSBDWebAppIsID(bid) || !MSBDWebAppIDIsOurs(bid)) return NO;
    NSURL *url = WHTyped(info, "bundleURL", "@16@0:8");
    BOOL alias = NO;
    return [url isKindOfClass:[NSURL class]] && [MSBDWebAppIDAtPath(url.path, &alias) isEqualToString:bid] && !alias;
}
static unsigned long long (*o_WHCapability)(id, SEL);
static unsigned long long WHCapability(id self, SEL _cmd) {
    unsigned long long cap = o_WHCapability(self, _cmd);
    return WHInfoIsOurs(self) ? 1 : cap;   // (1: a user app's value on 15-18)
}
typedef void (^WHUninstallDone)(BOOL deleteConfirmed, BOOL removeFromHomeScreen, id assertion);
// The person's choice, carried out once: Delete -> the app ended if it runs, the tool's remove, then the completion; the others at once.
static void WHDeleteChosen(id controller, NSString *bundleID, MSBDWebAppHomeDelete choice, WHUninstallDone completion) {
    BOOL deleted = NO, hide = NO;
    if (choice != MSBDWebAppHomeDeleteDelete) {
        MSBDWebAppHomeDeleteResult(choice, nil, &deleted, &hide);
        WHLog(@"%@: %@", bundleID, hide ? @"Remove from Home Screen" : @"Cancel");
        completion(deleted, hide, nil);
        return;
    }
    if (MSBDWebAppHomeDeleting(bundleID)) { WHLog(@"%@: Delete again while its delete runs: nothing more", bundleID); completion(NO, NO, nil); return; }
    if (!gWHDeleting) gWHDeleting = [NSMutableSet set];
    [gWHDeleting addObject:bundleID];
    // (as iPadOS's own request: the library's callouts wait while the app is deleted, given back by the completion -- after the icon's uninstall)
    id obs = WHTyped(controller, "_appLibraryObserver", "@16@0:8");
    Method sm = obs ? class_getInstanceMethod(object_getClass(obs), sel_registerName("suspendCalloutsAssertionWithReason:")) : NULL;
    id assertion = WHShape(sm, "@24@0:8@16") ? ((id (*)(id, SEL, id))objc_msgSend)(obs, sel_registerName("suspendCalloutsAssertionWithReason:"),
                                                                                    [@"requesting uninstall of " stringByAppendingString:bundleID]) : nil;
    int pid = 0, task = -1; BOOL onScreen = NO;
    id app = WHApp(bundleID);
    BOOL running = app && MSBDWebAppProcessOf(app, &pid, &onScreen, &task) && pid > 0;
    if (running) MSBDForceQuitApp(bundleID);   // (ended first, as iPadOS ends an app it deletes: its window, its card; the tool ends what is left)
    WHLog(@"%@: Delete (%@running, callouts %@)", bundleID, running ? @"" : @"not ", assertion ? @"held" : @"not held: no such call here");
    if (!gWHDeleted) gWHDeleted = [NSMutableSet set];
    [gWHDeleted addObject:bundleID];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((running ? 0.8 : 0.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        WHSend(@"remove", @{ @"app": bundleID }, 0, ^(NSString *line) {
            BOOL d = NO, h = NO;
            MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteDelete, line, &d, &h);
            WHLog(@"%@: the tool answered %@: %@", bundleID, d ? @"ok" : @"an error", d ? @"its icon goes" : @"its icon stays");
            [gWHDeleting removeObject:bundleID];
            if (!d) [gWHDeleted removeObject:bundleID];
            // (332, review 329 307-F8: as SpringBoard's own request -- -[SBApplicationController requestUninstallApplicationWithBundleIdentifier:
            //  options:withCompletion:]'s block, read on 15.6.1 --: the completion gets the callouts' assertion for a delete only; otherwise nil,
            //  and the request gives the callouts back itself, whatever the caller's completion does with its third argument)
            completion(d, h, d ? assertion : nil);
            if (!d && [assertion respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(assertion, @selector(invalidate));
            if (!d) WHNotice(@"The web app can't be deleted", [line hasPrefix:@"error: "] ? MSBDShownHelperText([line substringFromIndex:7]) : @"Try again.", 0);
            else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [gWHDeleted removeObject:bundleID]; });
        });
    });
}
// iPadOS's alerts, in its own words: from the Home Screen or the Dock (options bit 0) "Remove “X”?" first, then "Delete “X”?"; from the App Library
// "Delete “X”?" at once.
static void WHAskDelete(id controller, NSString *bundleID, BOOL offerRemove, WHUninstallDone completion) {
    NSString *name = WHShownName(bundleID);
    __block BOOL settled = NO;
    void (^finish)(MSBDWebAppHomeDelete) = ^(MSBDWebAppHomeDelete choice) {
        if (settled) return;
        settled = YES;
        WHDeleteChosen(controller, bundleID, choice, completion);
    };
    void (^confirm)(void) = ^{
        UIAlertController *a = [UIAlertController alertControllerWithTitle:WHIX(@"UNINSTALL_ICON_TITLE_DELETE_WITH_NAME", @"Delete “%@”?", name)
            message:WHIX(@"UNINSTALL_ICON_BODY_DELETE_DATA", @"Deleting this app will also delete its data.", nil) preferredStyle:UIAlertControllerStyleAlert];
        __block __weak UIWindow *ww = nil;
        [a addAction:[UIAlertAction actionWithTitle:WHIX(@"UNINSTALL_ICON_BUTTON_CANCEL", @"Cancel", nil) style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { WHHide(ww); finish(MSBDWebAppHomeDeleteCancel); }]];
        [a addAction:[UIAlertAction actionWithTitle:WHIX(@"UNINSTALL_ICON_BUTTON_DELETE", @"Delete", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { WHHide(ww); finish(MSBDWebAppHomeDeleteDelete); }]];
        ww = WHShow(a, NO, ^{ finish(MSBDWebAppHomeDeleteCancel); });
    };
    if (!offerRemove) { confirm(); return; }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:WHIX(@"UNINSTALL_ICON_TITLE_MOVE_TO_APP_LIBRARY_OR_DELETE", @"Remove “%@”?", name)
        message:WHIX(@"UNINSTALL_ICON_BODY_MOVE_TO_APP_LIBRARY", @"Removing from Home Screen will keep the app in your App Library.", nil) preferredStyle:UIAlertControllerStyleAlert];
    __block __weak UIWindow *ww = nil;
    [a addAction:[UIAlertAction actionWithTitle:WHIX(@"UNINSTALL_ICON_BUTTON_DELETE_APP", @"Delete App", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        WHHide(ww);
        dispatch_async(dispatch_get_main_queue(), confirm);
    }]];
    [a addAction:[UIAlertAction actionWithTitle:WHIX(@"UNINSTALL_ICON_BUTTON_MOVE", @"Remove from Home Screen", nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { WHHide(ww); finish(MSBDWebAppHomeDeleteRemoveFromHome); }]];
    [a addAction:[UIAlertAction actionWithTitle:WHIX(@"UNINSTALL_ICON_BUTTON_CANCEL", @"Cancel", nil) style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { WHHide(ww); finish(MSBDWebAppHomeDeleteCancel); }]];
    ww = WHShow(a, NO, ^{ finish(MSBDWebAppHomeDeleteCancel); });
}
static void (*o_WHRequest)(id, SEL, id, unsigned long long, id);
static void WHRequest(id self, SEL _cmd, NSString *bundleID, unsigned long long options, id completion) {
    if (![bundleID isKindOfClass:[NSString class]] || !MSBDWebAppIsID(bundleID) || !MSBDWebAppIDIsOurs(bundleID) || !completion) { o_WHRequest(self, _cmd, bundleID, options, completion); return; }
    WHUninstallDone done = [completion copy];
    NSString *b = [bundleID copy];
    WHLog(@"%@: uninstall asked (options %llu: %@)", b, options, MSBDWebAppHomeDeleteOffersRemove(options) ? @"Home Screen or Dock" : @"App Library");
    void (^ask)(void) = ^{
        if (MSBDWebAppHomeDeleting(b)) { WHLog(@"%@: uninstall asked while its delete runs: Cancel", b); done(NO, NO, nil); return; }   // (332, 307-F3)
        WHAskDelete(self, b, MSBDWebAppHomeDeleteOffersRemove(options), done);
    };
    if ([NSThread isMainThread]) ask(); else dispatch_async(dispatch_get_main_queue(), ask);
}
static void (*o_WHUninstallApp)(id, SEL, id);
static void WHUninstallApp(id self, SEL _cmd, id app) {
    NSString *bid = WHTyped(app, "bundleIdentifier", "@16@0:8");
    if (![bid isKindOfClass:[NSString class]] || !MSBDWebAppIsID(bid) || (![gWHDeleted containsObject:bid] && !MSBDWebAppIDIsOurs(bid))) { o_WHUninstallApp(self, _cmd, app); return; }
    // (one of ours: never iPadOS's uninstall service. Deleted by the tool just now: its unregistering removes it from SpringBoard's lists once the
    //  callouts are given back. Still in the record: no Delete of ours led here -- nothing deleted; Settings > Web Apps deletes it)
    WHLog(@"%@: the icon's completed uninstall: %@", bid, [gWHDeleted containsObject:bid] ? @"deleted by the tool already" : @"not one of our Deletes: nothing deleted");
}

// ---- ADD 2: Rename ------------------------------------------------------------------------------------------------------------------------------
@interface WHShortcutItem : NSObject
@property (nonatomic, copy) NSString *type;
@property (nonatomic, copy) NSString *localizedTitle;
@property (nonatomic, copy) id icon;
@property (nonatomic, copy) NSString *bundleIdentifierToLaunch;
@end
@protocol WHShortcutIconMake
- (id)initWithImageData:(id)imageData dataType:(long long)dataType isTemplate:(bool)isTemplate;
@end
static NSString *WHIconViewApp(id view) {   // (-[SBIconView applicationBundleIdentifierForShortcuts]: 15.6.1 to 18.5; it has no applicationBundleIdentifier)
    NSString *b = WHTyped(view, "applicationBundleIdentifierForShortcuts", "@16@0:8");
    return [b isKindOfClass:[NSString class]] && b.length ? b : nil;
}
static id (*o_WHItems)(id, SEL);
static id WHItems(id self, SEL _cmd) {
    id orig = o_WHItems(self, _cmd);
    NSString *bid = WHIconViewApp(self);
    Class itemClass = objc_getClass("SBSApplicationShortcutItem"), iconClass = objc_getClass("SBSApplicationShortcutCustomImageIcon");
    if (!bid || !MSBDWebAppIsID(bid) || !MSBDWebAppIDIsOurs(bid) || !itemClass) return orig;
    WHShortcutItem *item = [[itemClass alloc] init];
    item.type = kWHRenameType;
    item.localizedTitle = WHRenameTitle();
    item.bundleIdentifierToLaunch = bid;
    static NSData *png; static dispatch_once_t once;
    dispatch_once(&once, ^{ png = UIImagePNGRepresentation([UIImage systemImageNamed:@"pencil"]); });
    if (png && iconClass) item.icon = [(id<WHShortcutIconMake>)[iconClass alloc] initWithImageData:png dataType:0 isTemplate:1];
    NSArray *items = [orig isKindOfClass:[NSArray class]] ? orig : @[];
    // (next to our other rows: before Force Quit when it is there, else at the end)
    NSUInteger at = items.count;
    for (NSUInteger i = 0; i < items.count; i++) {
        id t = [items[i] respondsToSelector:@selector(type)] ? [(WHShortcutItem *)items[i] type] : nil;
        if ([t isEqual:@"com.besiktasliseba.forcequitmenu.forcequit"]) { at = i; break; }
    }
    NSMutableArray *out = [items mutableCopy];
    [out insertObject:item atIndex:at];
    return out;
}
static void WHAskRename(NSString *bundleID) {
    NSDictionary *e = WHEntry(bundleID);
    if (!e) return;
    NSString *shown = WHShownName(bundleID), *recName = [e[@"name"] isKindOfClass:[NSString class]] ? e[@"name"] : shown;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Rename Web App" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"Name"; f.text = recName; f.autocapitalizationType = UITextAutocapitalizationTypeWords; f.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __block __weak UIWindow *ww = nil;
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { WHHide(ww); }]];
    UIAlertAction *ok = [UIAlertAction actionWithTitle:@"Rename" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *name = [wa.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        WHHide(ww);
        NSString *problem = MSBDWebAppNameProblem(name);
        if (problem) { dispatch_async(dispatch_get_main_queue(), ^{ WHSay(@"The web app can't be renamed", problem); }); return; }
        if ([name isEqualToString:recName]) return;
        MSBDWebAppDockWatchIcons();   // (the registration's note heard: its label pass and the name check follow it)
        WHSend(@"rename", @{ @"app": bundleID, @"name": name }, 0, ^(NSString *line) {
            NSString *title = nil, *message = nil;
            WHLog(@"%@: rename answered %@", bundleID, [line hasPrefix:@"ok later"] ? @"ok later" : [line hasPrefix:@"ok"] ? @"ok" : @"an error");
            if (MSBDWebAppRenameAnswerText(line, shown, &title, &message)) WHNotice(title, MSBDShownHelperText(message), 0);
        });
    }];
    [a addAction:ok];
    a.preferredAction = ok;
    ww = WHShow(a, YES, nil);
}
// After a registration (the Dock's last icon pass, 10 s after the tool's note; again 10 s later): SpringBoard's name of the app still not the
// record's -> its labels keep the old name until a respring (NF-1 for a name). Said plainly, once per registration; the same names: nothing.
void MSBDWebAppHomeNameCheck(NSString *bundleID, int tries) {
    NSString *rec = WHEntry(bundleID)[@"name"];
    NSString *sb = WHTyped(WHApp(bundleID), "displayName", "@16@0:8");
    if (![rec isKindOfClass:[NSString class]] || ![sb isKindOfClass:[NSString class]] || [sb isEqualToString:rec]) return;
    if (tries < 1) {   // (SpringBoard's own update of the app may still be on its way)
        NSString *b = [bundleID copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBDWebAppHomeNameCheck(b, tries + 1); });
        return;
    }
    WHLog(@"%@: SpringBoard's name is not the record's 20 s after its registration: shown after a respring (said)", bundleID);
    WHNotice(@"The new name shows after a respring", [NSString stringWithFormat:@"The Home Screen still shows the web app's old name. “%@” shows after the next respring.", rec], 0);
}
static BOOL WHActivated(id item, NSString *bundleID) {   // YES: our row, handled
    id t = [item respondsToSelector:@selector(type)] ? [(WHShortcutItem *)item type] : nil;
    if (![t isEqual:kWHRenameType] || ![bundleID isKindOfClass:[NSString class]] || !MSBDWebAppIDIsOurs(bundleID)) return NO;
    NSString *b = [bundleID copy];
    // (once the menu has gone: SpringBoard ends its menu's presentation first)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WHAskRename(b); });
    return YES;
}
static void (*o_WHActivate)(id, SEL, id, id, id);
static void WHActivate(id self, SEL _cmd, id item, id bundleID, id iconView) { if (!WHActivated(item, bundleID)) o_WHActivate(self, _cmd, item, bundleID, iconView); }
static void (*o_WHActivatePod)(id, SEL, id, id, id);
static void WHActivatePod(id self, SEL _cmd, id item, id bundleID, id iconView) { if (!WHActivated(item, bundleID)) o_WHActivatePod(self, _cmd, item, bundleID, iconView); }

// ---- start -------------------------------------------------------------------------------------------------------------------------------------
static BOOL WHHookInstance(const char *cls, const char *sel, const char *types, IMP hook, IMP *orig) {
    Class c = objc_getClass(cls);
    if (!c || !WHShape(class_getInstanceMethod(c, sel_registerName(sel)), types)) { WHLog(@"-[%s %s] is not as read on 15.6.1-18.5: not hooked", cls, sel); return NO; }
    MSHookMessageEx(c, sel_registerName(sel), hook, orig);
    return *orig != NULL;
}
static BOOL WHHookClass(const char *cls, const char *sel, const char *types, IMP hook, IMP *orig) {
    Class c = objc_getClass(cls);
    if (!c || !WHShape(class_getClassMethod(c, sel_registerName(sel)), types)) { WHLog(@"+[%s %s] is not as read on 15.6.1-18.5: not hooked", cls, sel); return NO; }
    MSHookMessageEx(object_getClass(c), sel_registerName(sel), hook, orig);
    return *orig != NULL;
}
static void WHStart(void) {
    static BOOL started;
    if (started) return;
    started = YES;
    MSBDWebAppGuardStart();   // (372d: every launch path of a web app checked for an engine older than its profile)
    // (Delete: the three together or none -- an app said to be deletable whose request went to iPadOS's uninstall service could not be deleted)
    BOOL del = objc_getClass("SBApplicationInfo") && objc_getClass("SBApplicationController")
        && WHShape(class_getInstanceMethod(objc_getClass("SBApplicationInfo"), sel_registerName("uninstallCapability")), "Q16@0:8")
        && WHShape(class_getInstanceMethod(objc_getClass("SBApplicationController"), sel_registerName("requestUninstallApplicationWithBundleIdentifier:options:withCompletion:")), "v40@0:8@16Q24@?32")
        && WHShape(class_getInstanceMethod(objc_getClass("SBApplicationController"), sel_registerName("uninstallApplication:")), "v24@0:8@16");
    if (del) {
        del = WHHookInstance("SBApplicationController", "uninstallApplication:", "v24@0:8@16", (IMP)WHUninstallApp, (IMP *)&o_WHUninstallApp)
           && WHHookInstance("SBApplicationController", "requestUninstallApplicationWithBundleIdentifier:options:withCompletion:", "v40@0:8@16Q24@?32", (IMP)WHRequest, (IMP *)&o_WHRequest)
           && WHHookInstance("SBApplicationInfo", "uninstallCapability", "Q16@0:8", (IMP)WHCapability, (IMP *)&o_WHCapability);
    } else WHLog(@"SpringBoard's uninstall is not as read on 15.6.1-18.5: web apps keep iPadOS's own menu");
    BOOL ren = WHHookInstance("SBIconView", "applicationShortcutItems", "@16@0:8", (IMP)WHItems, (IMP *)&o_WHItems)
            && WHHookClass("SBIconView", "activateShortcut:withBundleIdentifier:forIconView:", "v40@0:8@16@24@32", (IMP)WHActivate, (IMP *)&o_WHActivate);
    // (the App Library's icons: their class's own +activateShortcut:... when it has one -- ForceQuitMenu.x's lesson, 15.6.1, 7 Oct)
    if (ren && objc_getClass("SBHLibraryCategoryPodIconView"))
        WHHookClass("SBHLibraryCategoryPodIconView", "activateShortcut:withBundleIdentifier:forIconView:", "v40@0:8@16@24@32", (IMP)WHActivatePod, (IMP *)&o_WHActivatePod);
    // (332, review 329 307-F6: SpringBoard hears the tool's registrations from here on -- with Use Stock Status Bar the menu bar's tick, which
    //  starts it otherwise, never runs: a Settings rename or icon change then kept the old name or picture, and the name check never came)
    MSBDWebAppDockWatchIcons();
    WHLog(@"started: Delete App %@, Rename %@", del ? @"on" : @"off", ren ? @"on" : @"off");
}
static BOOL WHRecordThere(void) { struct stat st; return lstat(kMSBDWebAppRecordFile, &st) == 0 && S_ISREG(st.st_mode); }
// SpringBoard's start (MSBDCoreInit.x's constructor): started when Web Apps has been used (its record there), else at the tool's first answer
// that leaves a record (the first add's).
void MSBDWebAppHomeInit(void) {
    if (WHRecordThere()) { WHStart(); return; }
    static int token = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(kMSBDWebAppAnswerName, &token, dispatch_get_main_queue(), ^(int t) {
        if (!WHRecordThere()) return;
        notify_cancel(t);
        WHStart();
    });
}

#else
void MSBDWebAppHomeInit(void) {}
#endif
