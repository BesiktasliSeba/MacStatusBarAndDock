// MSBDDownloadPlace.m -- Save Downloads To (F64), SpringBoard's side: publishes the row's choice to the apps and puts finished downloads in their place.
// The idea, the records and every rule: common/DownloadPlace.h; the apps' side: appbridge/DownloadPlaceBridge.m; the move: Finder's
// (MSBDFinderPlaceDownload), on Finder's own file queue.
//  - At rest nothing runs: two Darwin notifications (the Dock's settings changed; an app has a finished download), and one look 10 s after the start for
//    what a respring cut off. While the row says Downloads, no app writes a record, and one that is there all the same is not obeyed.
//  - A download that can't be put in its place stays in Downloads and a dialog says why. Then its record goes: the question isn't asked again.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <stdatomic.h>
#include "../common/DownloadPlace.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"   // (one of its functions is used here)
#include "../common/HandInto.h"
#pragma clang diagnostic pop
#include "../common/WebAppsRule.h"
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#include <mach-o/dyld.h>
#include <dlfcn.h>

#define HIDDEN __attribute__((visibility("hidden")))
#if DEBUG
HIDDEN void MSBDCoreLogWrite(NSString *line);   // (counts and answers only: never a file's name or folder)
#define DPLog(...) MSBDCoreLogWrite([@"[saveto] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
#else
#define DPLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif
HIDDEN NSString *MSBDFinderPlaceDownload(NSString *src, NSString *dir, NSString *name, NSString *ident, NSString *box, NSError **err);   // (MSBDNativeWindowFinder.m, as all of these)
HIDDEN NSString *MSBDFinderMayPlace(NSString *dir, unsigned long long bytes, NSError **err);
HIDDEN dispatch_queue_t MSBDFinderFileQueue(void);
HIDDEN void MSBDFinderRefreshFolders(NSSet<NSString *> *dirs);
HIDDEN void MSBDFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void));
@class UIView;
HIDDEN UIView *MSBDCoreOverlayView(void);                     // (MSBDCoreInternal.h: the menu or dialog that is open, any of ours)
HIDDEN NSString *MSBDCoreFinderICleanAfterBlocker(void);      // (why no panel may open now: locked, covered, a switcher, a menu, another alert; nil: now)
HIDDEN NSString *MSBDFinderDesktopFolder(BOOL make);
HIDDEN NSString *MSBDFinderOnMyIPad(void);
HIDDEN NSArray<NSDictionary *> *MSBDWebAppRecordApps(void);   // (MSBDWebAppDock.m)

static NSString *DPContainer(NSString *bundleID) {
    Class c = objc_getClass("LSApplicationProxy");
    SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:"), box = NSSelectorFromString(@"dataContainerURL");
    id proxy = [(id)c respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)((id)c, make, bundleID) : nil;
    id url = [proxy respondsToSelector:box] ? ((id (*)(id, SEL))objc_msgSend)(proxy, box) : nil;
    return [url isKindOfClass:[NSURL class]] ? [(NSURL *)url path] : nil;
}

// ---- the setting ------------------------------------------------------------------------------------------------------------------------------------
static BOOL DPDockPartOn(void) {   // (the row is on the Dock's page: with the Dock's features off -- not loaded, or its own switch -- every download stays in Downloads)
    static int loaded = -1;
    static const char part[] = "/DockMagnification.dylib";
    if (loaded < 0) {
        loaded = 0;
        for (uint32_t i = 0; i < _dyld_image_count() && !loaded; i++) {
            const char *n = _dyld_get_image_name(i);
            size_t l = n ? strlen(n) : 0;
            loaded = l >= sizeof part - 1 && !strcmp(n + l - (sizeof part - 1), part);
        }
    }
    id on = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("tweakEnabled"), CFSTR("com.besiktasliseba.dockmagnification")));
    return loaded && !([on isKindOfClass:[NSNumber class]] && ![on boolValue]);
}
static _Atomic int gDPMode;   // (what the row says, for the file queue too)
static void DPPublish(void) {
    static int token = NOTIFY_TOKEN_INVALID, last = -1;
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPreferencesAppSynchronize(dom);
    id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR(kMSBDSaveToPrefKey), dom));
    int mode = DPDockPartOn() ? MSBDSaveToModeFromPref(v) : MSBDSaveToDownloads;
    atomic_store(&gDPMode, mode);
    if (mode == last) return;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(kMSBDSaveToMode, &token) != NOTIFY_STATUS_OK) { token = NOTIFY_TOKEN_INVALID; return; }
    if (notify_set_state(token, (uint64_t)mode) != NOTIFY_STATUS_OK) return;
    last = mode;
    DPLog(@"mode %d", mode);
    notify_post(kMSBDSaveToMode);
}

// ---- what couldn't be moved, said one after another -------------------------------------------------------------------------------------------------
// Our dialog is an overlay like any menu: the lock, the App Switcher, a turn or another menu close it without a word to the one who asked. So nothing
// here waits for its answer: while a message is left, one look every 10 s -- is ours still open, may one be shown now (never over the Lock Screen or
// Notification Center: it has the file's name) --, and a message goes only with its OK. No message left: nothing runs.
static NSMutableArray<NSArray<NSString *> *> *gDPSay;   // @[ title, message ] (main thread)
static __weak UIView *gDPBox;                           // (the dialog shown last)
static BOOL gDPBoxOpen;                                 // (it was open at the last look)
static void DPSayNext(void);
static void DPSaySoon(double s) {
    static BOOL due;
    if (due) return;
    due = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(s * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ due = NO; DPSayNext(); });
}
static void DPSayNext(void) {
    if (!gDPSay.count) { gDPBoxOpen = NO; return; }
    UIView *over = MSBDCoreOverlayView();
    if (over && over == gDPBox) { gDPBoxOpen = YES; DPSaySoon(10); return; }
    if (gDPBoxOpen) { gDPBoxOpen = NO; DPSaySoon(1); return; }   // (just closed: its OK answers 0.2 s later)
    if (!MSBDCoreFinderICleanAfterBlocker()) {
        NSArray<NSString *> *m = gDPSay.firstObject;
        MSBDFinderLooseSheet(m[0], m[1], nil, NO, ^(NSString *t) { [gDPSay removeObjectIdenticalTo:m]; gDPBoxOpen = NO; DPSayNext(); }, nil);
        gDPBox = MSBDCoreOverlayView();
        gDPBoxOpen = gDPBox != nil;
    }
    DPSaySoon(10);
}

// ---- the files --------------------------------------------------------------------------------------------------------------------------------------
static NSString *DPDocuments(void) {   // (On My iPad > Documents, made when it is first used)
    NSString *mine = MSBDFinderOnMyIPad(), *d = [mine stringByAppendingPathComponent:kMSBDFolderDocuments];
    struct stat st;
    if (!mine) return nil;
    if (lstat(d.fileSystemRepresentation, &st) != 0) [[NSFileManager defaultManager] createDirectoryAtPath:d withIntermediateDirectories:NO attributes:nil error:nil];
    return d;
}
// An extension for this one folder, for the app that gets the words of it; SpringBoard can only give what it has itself. dir: the folder's own path, without a
// link in it. The words end with the path the system found there: another one, and the folder has changed since it was judged.
static NSString *DPGrant(NSString *dir) {
    char *(*issue)(const char *, const char *, uint32_t) = (char *(*)(const char *, const char *, uint32_t))dlsym(RTLD_DEFAULT, "sandbox_extension_issue_file");
    char *t = issue ? issue("com.apple.app-sandbox.read-write", dir.fileSystemRepresentation, 0) : NULL;
    NSString *s = t ? [NSString stringWithUTF8String:t] : nil;
    free(t);
    NSString *at = [s componentsSeparatedByString:@";"].lastObject;
    return at.isAbsolutePath && ![MSBDSaveToPlain(at) isEqualToString:MSBDSaveToPlain(dir)] ? nil : s;
}
// The records are in the app's container, and what is below that is the app's to arrange: their folder is held open, and each is read, written and deleted
// through it, never where a link leads.
static int DPNotes(NSString *box) { return box ? MSBDWayInto(box.fileSystemRepresentation, kMSBDSaveToRecordFolder.fileSystemRepresentation, 0) : -1; }
static NSArray<NSString *> *DPNoteNames(int notes) {
    NSMutableArray *a = [NSMutableArray array];
    int fd = openat(notes, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); DIR *d = fd >= 0 ? fdopendir(fd) : NULL;
    if (!d) { if (fd >= 0) close(fd); return a; }
    for (struct dirent *e; (e = readdir(d)); ) { NSString *n = @(e->d_name); if ([n.pathExtension isEqualToString:@"plist"] && MSBDSaveToIDOK(n.stringByDeletingPathExtension)) [a addObject:n]; }
    closedir(d);
    return [a sortedArrayUsingSelector:@selector(compare:)];
}
static NSDictionary *DPNoteRead(int notes, NSString *name) {
    struct stat st; int fd = openat(notes, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC); if (fd < 0) return nil;
    NSMutableData *d = fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size > 0 && st.st_size <= kMSBDSaveToRecordMax ? [NSMutableData dataWithLength:(NSUInteger)st.st_size] : nil;
    BOOL whole = d && pread(fd, d.mutableBytes, d.length, 0) == (ssize_t)d.length;
    close(fd);
    return whole ? MSBDSaveToRecordOf(d, name.stringByDeletingPathExtension) : nil;
}
static BOOL DPNoteAdd(int notes, NSString *name, NSDictionary *more) {   // (NO: it was dropped meanwhile, or can't be written)
    NSMutableDictionary *r = [DPNoteRead(notes, name) mutableCopy]; [r addEntriesFromDictionary:more];
    NSData *d = r ? [NSPropertyListSerialization dataWithPropertyList:r format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] : nil; if (!d.length) return NO;
    const char *part = [@".new-" stringByAppendingString:name].fileSystemRepresentation;
    unlinkat(notes, part, 0);   // (from a try that was cut off)
    int fd = openat(notes, part, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0644); if (fd < 0) return NO;
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length;
    ok = close(fd) == 0 && ok && renameat(notes, part, notes, name.fileSystemRepresentation) == 0;
    if (!ok) unlinkat(notes, part, 0);
    return ok;
}
static void DPSay(NSString *file, NSString *why) {
    NSString *title = [NSString stringWithFormat:@"“%@” stays in Downloads", file.lastPathComponent];
    dispatch_async(dispatch_get_main_queue(), ^{ if (!gDPSay) gDPSay = [NSMutableArray array]; [gDPSay addObject:@[title, why ?: @"It can’t be moved."]]; DPSayNext(); });
}
static void DPPlaceOne(int notes, NSString *note, int kind, NSString *container, NSMutableSet *touched) {
    NSDictionary *r = DPNoteRead(notes, note);
    if (!r) return;
    BOOL stays = atomic_load(&gDPMode) == MSBDSaveToDownloads && !r[@"done"];   // (the row says Downloads, or the Dock's features are off: nothing is moved, also what began before)
    int check = MSBDSaveToCheck(r, kind, container);
    if (stays && (r[@"mark"] || r[@"why"])) {   // (one the app would move itself, or could not: it stays because the row says so, and our words say it, never the app's)
        NSMutableDictionary *m = [r mutableCopy]; [m removeObjectsForKeys:@[@"mark", @"why"]]; check = MSBDSaveToCheck(m, kind, container);
    }
    DPLog(@"a record of kind %d for %@: %d (0 move, 1 not complete, 2 gone, 3 refused, 4 the app moves it, 5 the app has answered)", kind, r[@"to"], check);
    if (check == MSBDSaveToWait && !(stays && r[@"file"])) return;
    NSString *file = r[@"file"], *to = r[@"to"], *own = file.stringByDeletingLastPathComponent;
    if (check == MSBDSaveToTold) {
        DPLog(@"the app %@", r[@"done"] ? @"has put it in its place" : @"could not move it");
        if (r[@"done"]) { [touched addObject:own]; [touched addObject:[r[@"done"] stringByDeletingLastPathComponent]]; }
        else DPSay(file, r[@"why"]);
    } else if (stays) {
        // (a folder may have been picked for it before the row was changed: that the file stays in Downloads is said, like everything else that keeps it there, 1.9.5.3)
        if (check == MSBDSaveToMove || check == MSBDSaveToNoAccess) DPSay(file, @"Save Downloads To is off or set to Downloads now.");
    } else if (check == MSBDSaveToMove || check == MSBDSaveToNoAccess) {
        NSString *dir = [to isEqualToString:kMSBDSaveToInDesktop] ? MSBDFinderDesktopFolder(YES) : [to isEqualToString:kMSBDSaveToInDocuments] ? DPDocuments()
                      : [to isEqualToString:kMSBDSaveToFolder] ? r[@"folder"] : own;
        NSError *e = nil;
        if (check == MSBDSaveToNoAccess) {
            NSString *real = MSBDFinderMayPlace(dir ?: @"", [r[@"bytes"] unsignedLongLongValue], &e), *grant = real ? DPGrant(real) : nil;
            DPLog(@"access for the app: %d (its words name a folder: %d)", grant != nil, [grant componentsSeparatedByString:@";"].lastObject.isAbsolutePath);
            if (grant && DPNoteAdd(notes, note, @{ @"grant": grant, @"dir": real })) { notify_post(kMSBDSaveToGrant); return; }   // (its answer is the next look)
        }
        NSString *made = check == MSBDSaveToNoAccess ? nil : MSBDFinderPlaceDownload(file, dir ?: @"", MSBDSaveToFinalName(r, file.lastPathComponent), r[@"id"], kind == MSBDSaveToGecko ? container : nil, &e);
        if ([e.domain isEqualToString:NSCocoaErrorDomain] && e.code == NSUserCancelledError) return;   // (a respring in the middle of a copy: the next SpringBoard does it)
        if (made) { [touched addObject:own]; [touched addObject:made.stringByDeletingLastPathComponent]; }
        else DPSay(file, e.localizedDescription);
    }
    unlinkat(notes, note.fileSystemRepresentation, 0);   // (moved, no longer there, not one of the app's downloads, or said why not)
}
static void DPLook(void) {   // (main thread)
    DPPublish();   // (what the row says now)
    dispatch_async(MSBDFinderFileQueue(), ^{
        NSMutableArray<NSString *> *apps = [NSMutableArray arrayWithObjects:@"com.apple.mobilesafari", @"com.minh-ton.Reynard", nil];
        for (NSDictionary *a in MSBDWebAppRecordApps()) if (MSBDWebAppIsID(a[@"id"])) [apps addObject:a[@"id"]];
        NSMutableSet *touched = [NSMutableSet set];
        for (NSString *bid in apps) {
            NSString *box = DPContainer(bid); int notes = DPNotes(box); if (notes < 0) continue;
            for (NSString *n in DPNoteNames(notes)) @autoreleasepool { DPPlaceOne(notes, n, MSBDSaveToAppKind(bid.UTF8String), box, touched); }
            close(notes);
        }
        if (touched.count) dispatch_async(dispatch_get_main_queue(), ^{ MSBDFinderRefreshFolders(touched); });
    });
}

static void DPLookSoon(void) {   // (0.8 s later: the app has finished with the file, the Dock's stack has seen it arrive; downloads that end together are one look)
    static BOOL due;
    if (due) return;
    due = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ due = NO; DPLook(); });
}

HIDDEN void MSBDDownloadPlaceInit(void) {
    static int prefs, ready;
    notify_register_dispatch("com.besiktasliseba.dockmagnification/prefsChanged", &prefs, dispatch_get_main_queue(), ^(int t) { DPPublish(); });
    notify_register_dispatch(kMSBDSaveToReady, &ready, dispatch_get_main_queue(), ^(int t) { DPLookSoon(); });
    dispatch_async(dispatch_get_main_queue(), ^{ DPPublish(); });   // (not from the constructor: the Dock part may be loaded after this one)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DPLook(); });
}
