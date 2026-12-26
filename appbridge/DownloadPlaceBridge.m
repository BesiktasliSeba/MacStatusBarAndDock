// DownloadPlaceBridge.m -- Save Downloads To (F64), the app's side: Safari, our web apps and Reynard. The idea and the rules: common/DownloadPlace.h.
// Compiled into MacAppBridge.dylib; the constructor looks at the bundle id in plain CoreFoundation and does nothing at all in any other app.
//  - When a download starts, a record says where it should go; when the app itself says it is complete, the record gets the file's path and SpringBoard is
//    told, which moves it. Only where SpringBoard has no access (Safari's Downloads in iCloud Drive, a folder of iCloud Drive or another app chosen with
//    Other...) does the app move its own file, with the access SpringBoard or the user's choice gave it (MABDPMoveOwn). While the row says Downloads nothing is noted, and no question is asked.
//  - Safari: one method of _SFDownload is hooked, the one that goes on after Safari's own question (its exact shape is checked first; another shape: nothing
//    is hooked and every download stays in Downloads). The rest are Safari's own notifications.
//  - Web apps and Reynard: the engine's list of downloads is read when the engine says that it changed. Ask for Each Download puts our sheet in the place of
//    the engine's own question; its own buttons' blocks are called with the answer, so its queue of questions goes on as always.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <dlfcn.h>
#include "../common/DownloadPlaceMove.h"
#import "DownloadSaveSheet.h"

static int gMABDPKind = MSBDSaveToNoApp;
static int gMABDPMode = MSBDSaveToDownloads;                          // (main thread only, as everything below)
static NSString *MABDPHome(void) { return NSHomeDirectory(); }
static double MABDPNow(void) { return [NSDate date].timeIntervalSince1970; }
#if DEBUG
static void MABDPNote(NSString *line) {   // (debug builds: <container>/Library/Caches/msbd-saveto/debug.txt; steps only, never a name or a folder)
    NSString *d = [MABDPHome() stringByAppendingPathComponent:kMSBDSaveToRecordFolder];
    [[NSFileManager defaultManager] createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil];
    FILE *f = fopen([d stringByAppendingPathComponent:@"debug.txt"].fileSystemRepresentation, "a");
    if (f) { fprintf(f, "%.2f %s\n", MABDPNow(), line.UTF8String); fclose(f); }
}
#else
#define MABDPNote(...) do { } while (0)
#endif
static BOOL MABDPShape(Class c, SEL s, const char *enc) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}
static id MABDPObject(id o, NSString *sel) {
    SEL s = NSSelectorFromString(sel);
    return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
// ---- the app moves its own file ---------------------------------------------------------------------------------------------------------------------
static NSMutableDictionary<NSString *, NSURL *> *gMABDPFiles;           // (Safari's own URLs of finished files: its access to them hangs on the object)
static NSMutableDictionary<NSString *, NSDictionary *> *gMABDPAnswers;  // (what was answered: said again, never done again. On the queue below only)
static void MABDPMoveOwn(NSString *ident) {   // (main thread; one file after another)
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.msbd.saveto", DISPATCH_QUEUE_SERIAL); gMABDPAnswers = [NSMutableDictionary dictionary]; });
    NSURL *own = gMABDPFiles[ident];
    UIApplication *app = [UIApplication sharedApplication];
    __block UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithExpirationHandler:^{ [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid; }];
    dispatch_async(q, ^{ @autoreleasepool {
        NSString *home = MABDPHome();
        NSDictionary *r = MSBDSaveToRecordRead(MSBDSaveToRecordPath(home, ident)), *said = gMABDPAnswers[ident];
        NSString *file = r[@"file"], *grant = r[@"grant"], *dir = grant ? r[@"dir"] : nil;
        NSData *mark = r[@"mark"];
        if (grant && said[@"tried"]) said = nil;   // (its own access was not enough, now it has SpringBoard's)
        if (r && !r[@"done"] && !r[@"why"] && file.length) {
            NSURL *folder = nil;
            int64_t held = -1;
            struct stat st;
            BOOL fileOpen = [own startAccessingSecurityScopedResource], folderOpen = NO;
            if (!said && lstat(file.fileSystemRepresentation, &st) != 0 && errno == ENOENT) MSBDSaveToRecordDrop(home, ident);   // (moved or deleted meanwhile)
            else if (!said) {
                if (grant) {
                    int64_t (*consume)(const char *) = (int64_t (*)(const char *))dlsym(RTLD_DEFAULT, "sandbox_extension_consume");
                    held = consume ? consume(grant.UTF8String) : -1;
                } else if (mark.length) {
                    BOOL old = NO;
                    folder = [NSURL URLByResolvingBookmarkData:mark options:0 relativeToURL:nil bookmarkDataIsStale:&old error:nil];
                    folderOpen = [folder startAccessingSecurityScopedResource];
                    dir = folder.path;
                } else if (mark) dir = file.stringByDeletingLastPathComponent;
                NSError *e = nil;
                NSString *made = dir.length ? MSBDSaveToMoveFile(file, dir, MSBDSaveToFinalName(r, file.lastPathComponent), ident, YES, ^NSString *(NSString *d, NSString *n) { return MSBDSaveToFreeName(d, n); }, &e) : nil;
                MABDPNote([NSString stringWithFormat:@"own move: %@ (access %d, %@ %ld)", made ? @"done" : @"not done", grant ? held >= 0 : folderOpen, e.domain ?: @"-", (long)e.code]);
                if (made) said = @{ @"done": made };
                else if (mark.length && !grant) said = @{ @"tried": @YES };   // (SpringBoard may have access where the bookmark has none)
                else said = @{ @"why": e.localizedDescription ?: @"The folder can’t be written to." };
                gMABDPAnswers[ident] = said;
            }
            if (held >= 0) {
                int (*give)(int64_t) = (int (*)(int64_t))dlsym(RTLD_DEFAULT, "sandbox_extension_release");
                if (give) give(held);
            }
            if (folderOpen) [folder stopAccessingSecurityScopedResource];
            if (fileOpen) [own stopAccessingSecurityScopedResource];
            if (said && MSBDSaveToRecordAdd(home, ident, said)) notify_post(kMSBDSaveToReady);
        }
        dispatch_async(dispatch_get_main_queue(), ^{ if (task != UIBackgroundTaskInvalid) { [app endBackgroundTask:task]; task = UIBackgroundTaskInvalid; } });
    } });
}
static BOOL gMABDPLooked;   // (Safari: its own list of downloads was read after its start)
static BOOL MABDPOn(void) {   // (what the row says now, also before the app has read it at its start)
    static int token = NOTIFY_TOKEN_INVALID; uint64_t v = 0;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(kMSBDSaveToMode, &token) != NOTIFY_STATUS_OK) { token = NOTIFY_TOKEN_INVALID; return NO; }
    return notify_get_state(token, &v) == NOTIFY_STATUS_OK && MSBDSaveToModeFromState(v) != MSBDSaveToDownloads;
}
static void MABDPGranted(void) {   // (SpringBoard put a folder's extension into one of the records)
    if (gMABDPKind == MSBDSaveToSafari && !gMABDPLooked) return;   // (told again after that: its access to a file in iCloud Drive hangs on its list's own URL)
    for (NSString *p in MSBDSaveToRecordPaths(MABDPHome())) {
        NSDictionary *r = MSBDSaveToRecordRead(p);
        if (!r[@"grant"] || !r[@"file"] || r[@"done"] || r[@"why"]) continue;
        if (MABDPOn()) MABDPMoveOwn(r[@"id"]); else notify_post(kMSBDSaveToReady);   // (switched to Downloads meanwhile: it stays, SpringBoard drops the record)
    }
}
static void MABDPTell(NSDictionary *r) { if (MABDPOn() && r[@"mark"] && !r[@"tried"] && !r[@"done"] && !r[@"why"]) MABDPMoveOwn(r[@"id"]); else notify_post(kMSBDSaveToReady); }
static void MABDPReady(NSString *ident, NSString *file) {
    if (!MSBDSaveToRecordComplete(MABDPHome(), ident, file)) return;
    MABDPNote(@"complete");
    MSBDSaveToRecordAdd(MABDPHome(), ident, @{ @"bytes": @(MAX(0LL, MSBDSaveToBytes(file))) });
    MABDPTell(MSBDSaveToRecordRead(MSBDSaveToRecordPath(MABDPHome(), ident)));
}
static void MABDPSweep(void) {   // (at the app's start: what never ended goes; what is ready but was never told is told again)
    for (NSString *p in MSBDSaveToRecordPaths(MABDPHome())) {
        NSDictionary *r = MSBDSaveToRecordRead(p);
        if (!r || MSBDSaveToRecordOld(r, MABDPNow())) unlink(p.fileSystemRepresentation);
        else if (r[@"file"]) MABDPTell(r);
    }
}

// ---- the sheet, one at a time ----------------------------------------------------------------------------------------------------------------------
// Safari's stands in a window of its own over the app: Safari may be showing or closing something of its own at that moment.
static NSMutableArray<void (^)(void)> *gMABDPAsks;
static BOOL gMABDPAsking;
static void MABDPNextAsk(void) {
    if (gMABDPAsking || !gMABDPAsks.count) return;
    gMABDPAsking = YES;
    void (^ask)(void) = gMABDPAsks.firstObject;
    [gMABDPAsks removeObjectAtIndex:0];
    ask();
}
static UIWindowScene *MABDPScene(UIWindow **keyOut) {
    UIWindowScene *best = nil;
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]] || s.activationState != UISceneActivationStateForegroundActive) continue;
        UIWindow *key = nil;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) key = w;
        if (!best || key) { best = (UIWindowScene *)s; *keyOut = key; }
    }
    return best;
}
static void MABDPAskInOwnWindow(NSString *name, MABSaveSheetDone answer) {
    if (!gMABDPAsks) gMABDPAsks = [NSMutableArray array];
    [gMABDPAsks addObject:^{
        UIWindow *key = nil;
        UIWindowScene *scene = MABDPScene(&key);
        void (^end)(NSDictionary *, BOOL) = ^(NSDictionary *c, BOOL gone) { gMABDPAsking = NO; answer(c, gone); dispatch_async(dispatch_get_main_queue(), ^{ MABDPNextAsk(); }); };
        if (!scene) { end(nil, YES); return; }   // (no window in front to ask in: Downloads)
        __block UIWindow *w = [[UIWindow alloc] initWithWindowScene:scene];
        w.windowLevel = UIWindowLevelAlert;
        w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        if (key) { w.overrideUserInterfaceStyle = key.overrideUserInterfaceStyle; w.tintColor = key.tintColor; }
        // (the scene closed with the sheet in it: its window goes, and the download goes on into Downloads)
        __block id seen = nil;
        __block BOOL over = NO;
        void (^finish)(NSDictionary *, BOOL) = ^(NSDictionary *c, BOOL gone) {
            if (over) return;
            over = YES;
            if (seen) [[NSNotificationCenter defaultCenter] removeObserver:seen];
            seen = nil;
            UIWindow *mine = w; w = nil;
            mine.hidden = YES; mine.rootViewController = nil;
            if (!gone) [key makeKeyWindow];
            end(c, gone);
        };
        seen = [[NSNotificationCenter defaultCenter] addObserverForName:UISceneDidDisconnectNotification object:scene queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { finish(nil, YES); }];
        [w makeKeyAndVisible];
        MABSaveSheet *sheet = [[MABSaveSheet alloc] initWithName:name remember:YES done:finish];
        [w.rootViewController presentViewController:sheet animated:NO completion:^{ [sheet appear]; }];
    }];
    MABDPNextAsk();
}

// ---- Safari -----------------------------------------------------------------------------------------------------------------------------------------
static NSString *MABDPSafariID(id dl) {
    id u = MABDPObject(dl, @"identifier");
    NSString *s = [u isKindOfClass:[NSUUID class]] ? [(NSUUID *)u UUIDString] : u;
    return MSBDSaveToIDOK(s) ? s : nil;
}
static id MABDPSafariManager(void) {
    Class c = objc_getClass("_SFDownloadManager");
    return c ? MABDPObject((id)c, @"sharedManager") : nil;
}
static BOOL MABDPSafariLeftOut(id dl) {   // (a download that Safari itself never puts into the folder: a pass, a profile, an app's own import)
    id m = MABDPSafariManager();
    for (NSString *n in @[@"shouldExcludeDownloadFromFileSystem:", @"shouldExcludeDownloadFromList:"]) {
        SEL s = NSSelectorFromString(n);
        if (MABDPShape(object_getClass(m), s, "B24@0:8@16") && ((BOOL (*)(id, SEL, id))objc_msgSend)(m, s, dl)) return YES;
    }
    return NO;
}
static void MABDPSafariLook(id dl) {   // (Safari says something about this download changed: is it complete, and did it get a record?)
    Class c = objc_getClass("_SFDownload");
    if (!c || ![dl isKindOfClass:c]) return;
    NSString *ident = MABDPSafariID(dl), *p = ident ? MSBDSaveToRecordPath(MABDPHome(), ident) : nil;
    if (!p || access(p.fileSystemRepresentation, F_OK) != 0) return;
    id u = MABDPObject(dl, @"completedFileURL");
    if ([u isKindOfClass:[NSURL class]] && [u isFileURL] && MSBDSaveToSafariFileReady([u path], MABDPHome())) {
        if (!gMABDPFiles) gMABDPFiles = [NSMutableDictionary dictionary];
        gMABDPFiles[ident] = u;
        MABDPReady(ident, [u path]);
    }
}
// The sheet's answer as a record: with the chosen folder's own access, and in Safari a new name alone is Safari's to give (its folder may be in iCloud Drive).
static NSDictionary *MABDPRecordOf(NSString *ident, NSDictionary *c, NSString *asked) {
    NSDictionary *r = MSBDSaveToWithAsked(MSBDSaveToRecord(ident, c[@"to"], c[@"folder"], c[@"name"], MABDPNow()), asked);
    NSData *mark = [c[@"to"] isEqual:kMSBDSaveToFolder] ? c[@"mark"] : gMABDPKind == MSBDSaveToSafari && [c[@"to"] isEqual:kMSBDSaveToInDownloads] ? [NSData data] : nil;
    if (!r || !mark) return r;
    NSMutableDictionary *m = [r mutableCopy];
    m[@"mark"] = mark;
    return m;
}
static void (*gMABDPGoOn)(id, SEL, BOOL, id);
static void MABDPSafariGoOn(id self, SEL _cmd, BOOL go, id completion) {
    NSString *ident = go && gMABDPMode != MSBDSaveToDownloads && [NSThread isMainThread] ? MABDPSafariID(self) : nil;
    if (!ident || MSBDSaveToRecordRead(MSBDSaveToRecordPath(MABDPHome(), ident)) || MABDPSafariLeftOut(self)) { gMABDPGoOn(self, _cmd, go, completion); return; }
    MABDPNote(@"Safari: a download starts");
    id own = MABDPObject(self, @"filename"), kept = [completion copy];
    NSString *name = [own isKindOfClass:[NSString class]] && [own length] ? [own lastPathComponent] : nil;
    if (gMABDPMode == MSBDSaveToDesktop) {
        MSBDSaveToRecordWrite(MABDPHome(), MSBDSaveToWithAsked(MSBDSaveToRecord(ident, kMSBDSaveToInDesktop, nil, nil, MABDPNow()), name));
        gMABDPGoOn(self, _cmd, go, completion);
        return;
    }
    MABDPAskInOwnWindow(name ?: @"Download", ^(NSDictionary *c, BOOL gone) {
        MABDPNote(c ? @"asked: Save" : gone ? @"asked: no answer" : @"asked: Cancel");
        if (c && !([c[@"to"] isEqual:kMSBDSaveToInDownloads] && MSBDSaveToNameFirst(self, name, c[@"name"]))) MSBDSaveToRecordWrite(MABDPHome(), MABDPRecordOf(ident, c, name));
        gMABDPGoOn(self, _cmd, c || gone, kept);   // (Cancel is the answer No of Safari's own question)
    });
}
static void MABDPSafariInstall(void) {
    static BOOL done;
    Class c = objc_getClass("_SFDownload");
    if (done || !c) return;
    done = YES;
    SEL s = NSSelectorFromString(@"_continueAfterDownloadConfirmation:destinationCompletionHandler:");
    if (!MABDPShape(c, s, "v28@0:8B16@?20")) { MABDPNote(@"Safari: another shape, nothing hooked"); gMABDPLooked = YES; MABDPSweep(); return; }
    MABDPNote(@"Safari: hooked");
    gMABDPGoOn = (void (*)(id, SEL, BOOL, id))method_setImplementation(class_getInstanceMethod(c, s), (IMP)MABDPSafariGoOn);
    for (NSString *n in @[@"_SFDownloadDidStopNotification", @"_SFDownloadDidChangeCompletedURLNotification"])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) { MABDPSafariLook(note.object); }];
    // Safari was closed between the end of a download and our note of it: its own list still has the download.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        id list = MSBDSaveToRecordPaths(MABDPHome()).count ? MABDPObject(MABDPSafariManager(), @"downloads") : nil;
        if ([list isKindOfClass:[NSArray class]]) for (id dl in list) MABDPSafariLook(dl);
        gMABDPLooked = YES;
        MABDPSweep();   // (only now, 700: before its list was read the move had no access to iCloud Drive, and the file stayed in Downloads, said as a failure)
    });
}

// ---- our web apps and Reynard -----------------------------------------------------------------------------------------------------------------------
static NSMutableSet<NSString *> *gMABDPKnown;       // (every download seen so far: a new one is one that is not in here)
static struct timespec gMABDPListAt; static off_t gMABDPListSize = -1; static ino_t gMABDPListNode;
static NSDictionary *gMABDPChoice;                  // (the sheet's answer, for the download that starts now) @{ c: choice, name: asked name, at }
static BOOL gMABDPStarting;                         // (inside the engine's own block: the next new download is that one, whatever its name)
static NSDictionary *MABDPGeckoList(BOOL always) {  // (nil: unchanged since the last look, or unreadable)
    NSString *p = [MABDPHome() stringByAppendingPathComponent:kMSBDSaveToGeckoList];
    struct stat st;
    if (stat(p.fileSystemRepresentation, &st) != 0) return nil;
    if (!always && st.st_size == gMABDPListSize && st.st_ino == gMABDPListNode && !memcmp(&st.st_mtimespec, &gMABDPListAt, sizeof gMABDPListAt)) return nil;
    NSDictionary *d = MSBDSaveToGeckoRead([NSData dataWithContentsOfFile:p options:0 error:nil]);
    if (d) { gMABDPListSize = st.st_size; gMABDPListNode = st.st_ino; gMABDPListAt = st.st_mtimespec; }
    return d;
}
static void MABDPGeckoBaseline(void) {
    if (!gMABDPKnown) gMABDPKnown = [NSMutableSet set];
    [gMABDPKnown addObjectsFromArray:MABDPGeckoList(YES).allKeys ?: @[]];
}
static void MABDPGeckoNew(NSString *ident, NSDictionary *entry) {
    MABDPNote([NSString stringWithFormat:@"engine: a new download, %@", gMABDPChoice ? @"asked" : @"not asked"]);
    // (an answer of the sheet for this download goes first, whatever the setting says by now: changed while the sheet was open, it threw the folder away, 694)
    BOOL answered = gMABDPChoice && (gMABDPStarting || (MABDPNow() - [gMABDPChoice[@"at"] doubleValue] <= 10 && MSBDSaveToSameName(gMABDPChoice[@"name"], entry[@"name"])));
    if (!answered && gMABDPMode == MSBDSaveToDesktop) { MSBDSaveToRecordWrite(MABDPHome(), MSBDSaveToRecord(ident, kMSBDSaveToInDesktop, nil, nil, MABDPNow())); return; }
    if (!answered) return;
    NSDictionary *c = gMABDPChoice[@"c"];
    NSString *asked = gMABDPChoice[@"name"];
    gMABDPChoice = nil;
    MSBDSaveToRecordWrite(MABDPHome(), MABDPRecordOf(ident, c, asked));
}
static void MABDPGeckoLook(void) {
    BOOL records = MSBDSaveToRecordPaths(MABDPHome()).count > 0;
    if (gMABDPMode == MSBDSaveToDownloads && !records && !gMABDPChoice) return;   // (a folder picked in a sheet that was open when the setting went to Downloads is noted, 682: it is the row's word at the end of the download that counts, and SpringBoard says so when the file stays)
    NSDictionary<NSString *, NSDictionary *> *list = MABDPGeckoList(NO);
    for (NSString *ident in list) {
        NSDictionary *e = list[ident];
        if (![gMABDPKnown containsObject:ident]) { [gMABDPKnown addObject:ident]; MABDPGeckoNew(ident, e); }
        NSString *state = e[@"state"];
        if ([state isEqualToString:@"cancelled"]) MSBDSaveToRecordDrop(MABDPHome(), ident);
        else if ([state isEqualToString:@"completed"]) {
            NSString *f = [[MABDPHome() stringByAppendingPathComponent:kMSBDSaveToGeckoFolder] stringByAppendingPathComponent:e[@"path"]];
            if (access(f.fileSystemRepresentation, F_OK) == 0) MABDPReady(ident, f);
        }
    }
}
// One of the engine's questions, answered by its own button. The button's answer is taken while the question is still there and kept: UIKit empties the buttons
// of an alert that goes away unshown, and an engine that never hears an answer keeps its (invisible) question window over the page.
typedef void (^MABDPAnswer)(void);
static MABDPAnswer MABDPAnswerOf(UIAlertAction *a) {
    void (^h)(UIAlertAction *) = nil;
    @try { h = [a valueForKey:@"handler"]; } @catch (id e) {}
    if (!h) return nil;
    h = [h copy];
    return ^{ h(a); };
}
static void (*gMABDPPresent)(id, SEL, UIViewController *, BOOL, void (^)(void));
static void MABDPGeckoAsk(UIViewController *from, NSString *name, MABDPAnswer yes, MABDPAnswer no) {
    MABSaveSheet *sheet = [[MABSaveSheet alloc] initWithName:name remember:YES done:^(NSDictionary *c, BOOL gone) {
        MABDPNote(c ? @"asked: Save" : gone ? @"asked: no answer" : @"asked: Cancel");
        if (gone) return;   // (the engine took its question back -- the page went elsewhere -- and has answered it itself)
        if (!c) { no(); return; }
        if (gMABDPMode == MSBDSaveToDownloads) MABDPGeckoBaseline(); else MABDPGeckoLook();   // (what the engine's list has by now is not this one)
        gMABDPChoice = @{ @"c": c, @"name": name, @"at": @(MABDPNow()) };
        gMABDPStarting = YES;
        yes();
        MABDPNote(@"engine: told to start");
        MABDPGeckoLook();
        gMABDPStarting = NO;
    }];
    gMABDPPresent(from, @selector(presentViewController:animated:completion:), sheet, NO, ^{ [sheet appear]; });
}
static void MABDPPresent(UIViewController *self, SEL _cmd, UIViewController *vc, BOOL animated, void (^completion)(void)) {
    if (gMABDPMode == MSBDSaveToAsk && [vc isKindOfClass:[UIAlertController class]] && ((UIAlertController *)vc).preferredStyle == UIAlertControllerStyleAlert) {
        UIAlertController *q = (UIAlertController *)vc;
        NSBundle *b = [NSBundle mainBundle];
        NSString *name = MSBDSaveToAskedName(q.title, [b localizedStringForKey:@"Do you want to download \"%@\"?" value:nil table:nil]);
        NSString *again = [b localizedStringForKey:@"Download Again" value:nil table:nil];
        UIAlertAction *yes = nil, *no = nil;
        for (UIAlertAction *a in q.actions) {
            if (a.style == UIAlertActionStyleCancel) no = a;
            else if (name ? q.actions.count == 2 : [a.title isEqualToString:again]) yes = a;
        }
        MABDPAnswer start = MABDPAnswerOf(yes), leave = MABDPAnswerOf(no);
        if (name.length && start && leave) { MABDPGeckoAsk(self, name, start, leave); if (completion) completion(); return; }
        // "Download Again?" stays the engine's question; its first answer then asks where.
        NSString *old = name ? nil : MSBDSaveToAskedName(q.message, [b localizedStringForKey:@"\"%@\" has already been downloaded." value:nil table:nil]);
        if (old.length && q.actions.count == 3 && start && leave) {
            UIAlertController *q2 = [UIAlertController alertControllerWithTitle:q.title message:q.message preferredStyle:UIAlertControllerStyleAlert];
            for (UIAlertAction *a in q.actions) {
                MABDPAnswer own = MABDPAnswerOf(a);
                [q2 addAction:[UIAlertAction actionWithTitle:a.title style:a.style handler:^(UIAlertAction *x) { if (a == yes) MABDPGeckoAsk(self, old, start, leave); else if (own) own(); }]];
            }
            vc = q2;
        }
    }
    gMABDPPresent(self, _cmd, vc, animated, completion);
}
static void MABDPGeckoHookAsk(void) {   // (only once the row says Ask: before, nothing of the app's own is touched)
    static BOOL done;
    if (done || gMABDPMode != MSBDSaveToAsk) return;
    done = YES;
    SEL s = @selector(presentViewController:animated:completion:);
    if (!MABDPShape([UIViewController class], s, "v36@0:8@16B24@?28")) return;
    gMABDPPresent = (void (*)(id, SEL, UIViewController *, BOOL, void (^)(void)))method_setImplementation(class_getInstanceMethod([UIViewController class], s), (IMP)MABDPPresent);
}

// ---- the setting ------------------------------------------------------------------------------------------------------------------------------------
static void MABDPModeRead(int token) {
    uint64_t v = 0;
    int was = gMABDPMode;
    gMABDPMode = notify_get_state(token, &v) == NOTIFY_STATUS_OK ? MSBDSaveToModeFromState(v) : MSBDSaveToDownloads;
    if (was != gMABDPMode) MABDPNote([NSString stringWithFormat:@"mode %d", gMABDPMode]);
    if (gMABDPKind != MSBDSaveToGecko || was == gMABDPMode) return;
    if (was == MSBDSaveToDownloads) MABDPGeckoBaseline();   // (what is there now stays where it is)
    MABDPGeckoHookAsk();
}
static void MABDPStart(void) {
    static int token = NOTIFY_TOKEN_INVALID, grant = NOTIFY_TOKEN_INVALID;
    if (gMABDPKind == MSBDSaveToSafari) notify_register_dispatch(kMSBDSaveToGrant, &grant, dispatch_get_main_queue(), ^(int t) { MABDPGranted(); });
    if (gMABDPKind != MSBDSaveToSafari) MABDPSweep();   // (Safari: once its list was read, MABDPSafariInstall)
    if (gMABDPKind == MSBDSaveToGecko) {
        MABDPGeckoBaseline();
        [[NSNotificationCenter defaultCenter] addObserverForName:kMSBDSaveToGeckoNote object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { MABDPGeckoLook(); }];
        gMABDPListSize = -1;
        MABDPGeckoLook();   // (a download that ended while nobody looked)
    }
    if (notify_register_dispatch(kMSBDSaveToMode, &token, dispatch_get_main_queue(), ^(int t) { MABDPModeRead(t); }) == NOTIFY_STATUS_OK) MABDPModeRead(token);
    if (gMABDPKind == MSBDSaveToSafari) {
        MABDPSafariInstall();
        if (!objc_getClass("_SFDownload"))
            [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { MABDPSafariInstall(); }];
    }
}
__attribute__((constructor)) static void MABDPInit(void) {
    CFBundleRef main = CFBundleGetMainBundle();
    CFStringRef ref = main ? CFBundleGetIdentifier(main) : NULL;
    char bid[128];
    if (!ref || !CFStringGetCString(ref, bid, sizeof bid, kCFStringEncodingUTF8)) return;
    gMABDPKind = MSBDSaveToAppKind(bid);
    if (gMABDPKind != MSBDSaveToNoApp) dispatch_async(dispatch_get_main_queue(), ^{ MABDPStart(); });
}
