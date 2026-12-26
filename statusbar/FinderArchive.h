// FinderArchive.h -- included by MSBDNativeWindowFinder.m: Finder's archives (their progress window: FinderProgress.h). Opened as a Mac's Archive Utility
// does it, their contents in Quick Look, Compress. The work is msbdarchive's, a process of its own (ArchiveChannel.h; the reasons: common/ArchiveRule.h);
// SpringBoard draws and asks, and moves the finished result to its place with Finder's own file operations.
#include "ArchiveChannel.h"
#include <dirent.h>

// ==== archives ==================================================================================================================================
// (a file itself, never a link, whatever its name says: msbdarchive reads with more rights than the app that put the link there)
static BOOL DMFinderIsArchive(NSString *path) {
    if (!MSBD_ARCHIVES_SHIPPED || !gFinderOn) return NO;
    struct stat st; return MSBDArchNameOf(path.lastPathComponent.UTF8String ?: "").kind != MSBD_AK_NONE && lstat(path.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode);
}
#ifdef MSBD_M11_UNIT_TEST
BOOL MSBDTestFinderIsArchive(NSString *path); BOOL MSBDTestFinderIsArchive(NSString *path) { return DMFinderIsArchive(path); }
#endif
static NSArray *DMArchLangs(void) { NSArray *l = NSLocale.preferredLanguages; return l.count > 6 ? [l subarrayWithRange:NSMakeRange(0, 6)] : l ?: @[]; }
// The folder a result goes to, held open from the click to the last step and judged by the path the kernel has for it. Its name alone can lead somewhere
// else by then: whoever owns the folder can put a link in its place while the helper works, and what an archive holds would land where that leads.
@interface DMArchPlace : NSObject { @public int dir, base; }   // (base: the folder `leaf` is in, ours in Caches or, on a drive, dir itself)
@property (nonatomic, copy) NSString *path, *real, *leaf, *stage;   // (path: as Finder shows it; real: without a link in it; stage: base's leaf, for the helper)
@end
@implementation DMArchPlace
- (void)dealloc { if (base >= 0 && base != dir) close(base); if (dir >= 0) close(dir); }
- (BOOL)dm_still { struct stat a, b; return fstat(dir, &a) == 0 && stat(_path.fileSystemRepresentation, &b) == 0 && a.st_dev == b.st_dev && a.st_ino == b.st_ino; }   // (its name still leads to it)
@end
static DMArchPlace *DMArchPlaceFor(NSString *folder) {   // (nil: not there, or Finder may not write into it)
    char p[PATH_MAX] = ""; int fd = open(folder.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC); NSString *real = fd >= 0 && fcntl(fd, F_GETPATH, p) == 0 ? @(p) : nil;
    if (!real.length || !DMFinderCanWriteInto(real)) { if (fd >= 0) close(fd); return nil; }
    DMArchPlace *pl = [DMArchPlace new]; pl->dir = fd; pl->base = -1; pl.path = folder; pl.real = real; return pl;
}
// The path the helper reads an item by: it opens nothing that has a link anywhere on its way.
static NSString *DMArchReal(NSString *path) { char p[PATH_MAX]; return realpath(path.stringByDeletingLastPathComponent.fileSystemRepresentation, p) ? [@(p) ?: @"/" stringByAppendingPathComponent:path.lastPathComponent] : path; }
// Where it is unpacked first: on the disk the result goes to (then its last step is a rename), out of sight. On a drive, a leftover of an iPad that lost
// its power goes at the next time an archive is opened in that folder.
static BOOL DMArchStage(DMArchPlace *pl, NSString *rid) {
    struct stat a, b;
    if (stat("/private/var/mobile", &a) == 0 && fstat(pl->dir, &b) == 0 && a.st_dev == b.st_dev) {
        if (!MSBDArchReady()) return NO;
        pl->base = open(MSBDArchFolder().fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_DIRECTORY | O_CLOEXEC); pl.leaf = rid; pl.stage = [MSBDArchFolder() stringByAppendingPathComponent:rid];
    } else {
        NSString *pre = @kMSBDArchiveStageName;
        for (NSString *n in [NSFileManager.defaultManager contentsOfDirectoryAtPath:pl.real error:nil]) {
            NSString *old = [n hasPrefix:pre] ? [n substringFromIndex:pre.length] : nil; if (old.length == 34 && [old hasSuffix:@"-1"]) old = [old substringToIndex:32];   // (DMArchResult's)
            if (old && MSBDArchIsID(old.UTF8String) && !MSBDArchIsLive(old)) [NSFileManager.defaultManager removeItemAtPath:[pl.real stringByAppendingPathComponent:n] error:nil];
        }
        pl->base = pl->dir; pl.leaf = [pre stringByAppendingString:rid]; pl.stage = [pl.real stringByAppendingPathComponent:pl.leaf];
    }
    return pl->base >= 0 && mkdirat(pl->base, pl.leaf.fileSystemRepresentation, 0700) == 0;
}
// What was unpacked (or made), out of its folder and ready for its last step, a rename: its name in the place's base. The folder is opened itself and read
// through that, never by its name again: on a drive any app can write, and a link put in the folder's place would have Finder move somebody else's files.
// One item in it: that item, beside the folder and under the job's name. Several, or `keep`: the folder. nil: it isn't ours any more (empty: nothing in it).
static NSString *DMArchBeside(NSString *stage) { return [stage stringByAppendingString:@"-1"]; }
static NSString *DMArchResult(DMArchPlace *pl, BOOL keep, NSString **name, BOOL *empty) {
    struct stat st, now; char one[NAME_MAX * 4 + 1] = ""; int n = 0, fd = openat(pl->base, pl.leaf.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    *name = nil; *empty = NO; if (fd < 0) return nil;
    int fd2 = fcntl(fd, F_DUPFD_CLOEXEC, 0); DIR *d = fd2 >= 0 ? fdopendir(fd2) : NULL; if (!d) { if (fd2 >= 0) close(fd2); close(fd); return nil; }
    for (struct dirent *e; n < 2 && (e = readdir(d)); ) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) { if (!n++) strlcpy(one, e->d_name, sizeof one); }
    closedir(d);
    NSString *out = nil; *empty = !n;
    if (n == 1 && !keep) { out = DMArchBeside(pl.leaf); *name = @(one); if (!*name || renameat(fd, one, pl->base, out.fileSystemRepresentation) != 0) out = nil; }
    else if (n && fstat(fd, &st) == 0 && fstatat(pl->base, pl.leaf.fileSystemRepresentation, &now, AT_SYMLINK_NOFOLLOW) == 0 && now.st_dev == st.st_dev && now.st_ino == st.st_ino) { fchmod(fd, 0755); out = pl.leaf; }
    close(fd);
    return out;
}
// Its last step: from the place's base into the folder itself, under a name that is free there and never over anything (dst: where it is now).
#ifdef MSBD_M11_UNIT_TEST
void (^MSBDTestArchBefore)(void);   // (between the look and the step)
#endif
static NSError *DMArchPut(DMArchPlace *pl, NSString *leaf, NSString *want, NSString **dst) {
    NSError *no = DMFinderError(@"The items can’t be written there."); *dst = [pl.path stringByAppendingPathComponent:want];
    if (![pl dm_still]) return no;
#ifdef MSBD_M11_UNIT_TEST
    if (MSBDTestArchBefore) MSBDTestArchBefore();
#endif
    __block int err = 0;
    BOOL (^put)(NSString *) = ^BOOL(NSString *to) {
        const char *from = leaf.fileSystemRepresentation, *n = to.lastPathComponent.fileSystemRepresentation; struct stat st;
        if (renameatx_np(pl->base, from, pl->dir, n, RENAME_EXCL) == 0) return YES;
        if (((err = errno) == ENOTSUP || err == EINVAL) && fstatat(pl->dir, n, &st, AT_SYMLINK_NOFOLLOW) != 0) { if (renameat(pl->base, from, pl->dir, n) == 0) return YES; err = errno; }   // (a drive that knows no such rename)
        return NO;
    };
    for (int i = 0; i < 5; i++) {   // (a name that was free and is taken now: the next one)
        *dst = DMFinderFreeName(pl.path, want, @""); __block BOOL done = NO; err = 0;
        if (!DMFinderCoordinated(*dst)) done = put(*dst);
        else {
            NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil]; NSURL *su = [NSURL fileURLWithPath:[pl.stage.stringByDeletingLastPathComponent stringByAppendingPathComponent:leaf]], *du = [NSURL fileURLWithPath:*dst];
            [fc coordinateWritingItemAtURL:su options:NSFileCoordinatorWritingForMoving writingItemAtURL:du options:NSFileCoordinatorWritingForReplacing error:nil byAccessor:^(NSURL *a, NSURL *b) { if ((done = put(du.path))) [fc itemAtURL:a didMoveToURL:b]; }];
        }
        if (done) return nil;
        if (err != EEXIST) break;
    }
    DMLog([NSString stringWithFormat:@"[finder] archive: its last step failed (%d)", err]);
    return no;
}
static void DMArchClear(NSString *stage) { for (NSString *p in @[stage, DMArchBeside(stage)]) [NSFileManager.defaultManager removeItemAtPath:p error:nil]; }   // (a link in its place goes itself, never what it leads to)
static NSString *DMArchWhy(int code, NSString *detail) {
    if (code == MSBD_ARCH_NOHELPER) DMLog([NSString stringWithFormat:@"[finder] archive: no helper: %@", detail ?: @"?"]);
    if (code == MSBD_ARCH_PART && detail.length) return [NSString stringWithFormat:@"The part “%@” isn’t in this folder. Put all the parts together and try again.", detail];
    if (code == MSBD_ARCH_CLOUD && detail.length) return [NSString stringWithFormat:@"“%@” is still in iCloud and not on this iPad. Download it first, then compress it again.", detail];
    return @(MSBDArchSentence(code));
}
// The password, asked where the archive was opened: a sheet with dots. It is held by the sheet and the socket, nowhere else.
static void DMArchAskPassword(DMTask *task, DMFinderWindow *w, NSString *title, NSString *message, NSString *action, void (^answer)(NSString *)) {
    __weak DMFinderWindow *ws = w;
    if (task.over) return;
    if (atomic_load(&task->stop)) { task.asks = NO; task.drop = nil; answer(nil); return; }   // (stopped while the question waited: it came after all, and ended the typing with half a name, 817)
    task.asks = YES;
    if (DMNativeTypedIn(w) && ![w dm_typingInSearch]) {   // (a new name is being typed there: the question waits until it is done)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMArchAskPassword(task, ws, title, message, action, answer); }); return;
    }
    BOOL free = YES; for (UIView *v in w.subviews) if ([v isKindOfClass:DMNativeSheet.class] && (((DMNativeSheet *)v).then || ((DMNativeSheet *)v).cancelled)) free = NO;   // (one that is answered already is only fading out)
    BOOL here = DMFinderSeen(w) && free && w.bounds.size.height > 240, used = DMFinderSeen(w) ? DMNativeInUse(w) && free && !DMNativeTypedIn(w) : DMTaskFresh(task);   // (used: it was asked for just now, and nothing else is done there)
    DMNativeWindow *on = w;
    void (^then)(NSString *) = ^(NSString *p) { task.asks = NO; task.drop = nil; answer(p ?: @""); };
    void (^cancel)(void) = ^{ task.asks = NO; task.drop = nil; answer(nil); };
    if (here) DMNativeQuietly(YES, ^{ [w sheetTitle:title message:message field:@"" action:action destructive:NO then:then cancel:cancel]; });
    else { gProgressPutAway = NO; DMProgressShow(YES); on = gProgressWindow; if (!on) { cancel(); return; } DMNativeQuietly(!used, ^{ [gProgressWindow dm_askTitle:title message:message field:@"" action:action then:then cancel:cancel]; }); }
    for (UIView *v in on.subviews) if ([v isKindOfClass:DMNativeSheet.class]) {
        UITextField *f = ((DMNativeSheet *)v).field; BOOL typing = f.isFirstResponder;
        if (typing) [f resignFirstResponder];
        f.secureTextEntry = YES; f.placeholder = @"Password"; f.clearsOnBeginEditing = NO; f.accessibilityLabel = @"Password";
        if (typing) [f becomeFirstResponder];
    }
    DMTaskAsks(task, on);   // (stopped meanwhile: the question goes too)
}
// The questions every job can ask, wired to a window and its row.
static void DMArchWire(MSBDArchJob *j, DMTask *t, DMFinderWindow *w, NSString *name) {
    __weak DMFinderWindow *ws = w; __weak MSBDArchJob *wj = j;
    t.onStop = ^{ [wj cancel]; };
    j.progress = ^(unsigned long long d, unsigned long long total, NSUInteger n, NSString *item) { atomic_store(&t->total, total); atomic_store(&t->done, d); atomic_store(&t->count, (unsigned)n); };
    j.password = ^(BOOL again, void (^answer)(NSString *)) {
        __block void (^ask)(BOOL); __block void (^keep)(BOOL);
        ask = ^(BOOL wrong) {
            DMArchAskPassword(t, ws, wrong ? @"That password isn’t right" : [NSString stringWithFormat:@"“%@” is protected with a password", name], wrong ? @"Enter the password for this archive again." : @"Enter the password to open it.", @"Open", ^(NSString *p) {
                if (p && !p.length) { void (^k)(BOOL) = keep; dispatch_async(dispatch_get_main_queue(), ^{ if (k) k(NO); }); return; }
                keep = nil; answer(p);
            });
        };
        keep = ask; ask(again);
    };
    j.big = ^(unsigned long long un, unsigned long long pk, NSUInteger n, void (^answer)(BOOL)) {
        t.asks = YES; gProgressPutAway = NO; DMProgressShow(YES);
        NSString *m = un > (1ULL << 30) ? [NSString stringWithFormat:@"It is %@, and what is in it takes %@ or more. Some archives are made to fill a disk. Go on only if you know where it comes from.", DMBytes(pk), DMBytes(un)]
                                        : [NSString stringWithFormat:@"There are %lu items or more in it. That can take a long time.", (unsigned long)n];
        if (!gProgressWindow) { t.asks = NO; answer(NO); return; }
        DMNativeQuietly(DMFinderSeen(ws) || !DMTaskFresh(t), ^{ [gProgressWindow dm_askTitle:[NSString stringWithFormat:@"“%@” is unusually large", name] message:m field:nil action:@"Continue" then:^(NSString *x) { t.asks = NO; t.drop = nil; answer(YES); } cancel:^{ t.asks = NO; t.drop = nil; answer(NO); }]; });
        DMTaskAsks(t, gProgressWindow);
    };
}
static NSMutableDictionary<NSString *, NSArray *> *gArchAtWork;   // (main thread: the job and its folder, by the job's id, from its start to its end)
static void DMArchWorks(MSBDArchJob *j, NSString *stage) { if (!gArchAtWork) gArchAtWork = [NSMutableDictionary dictionary]; if (stage) gArchAtWork[j.rid] = @[j, stage]; else [gArchAtWork removeObjectForKey:j.rid]; }
// SpringBoard goes in a moment (MSBDNativeBeforeRestart): each helper is told and waited for, and what it had unpacked or made so far goes. On the iPad the
// next start sweeps it, on a drive it stayed, out of sight, until an archive was opened in the same folder again.
static void DMArchBeforeRestart(dispatch_group_t g) {
    for (NSArray *w in gArchAtWork.allValues) dispatch_group_async(g, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [(MSBDArchJob *)w[0] stopWithin:0.7]; DMArchClear(w[1]); });
}
static void DMArchDrop(NSString *stage, MSBDArchJob *j) { dispatch_async(DMFinderFileQueue(), ^{ DMArchClear(stage); [j letGo]; }); }

// Is this one unpacked when it is opened (a double click, a tap in the Dock's Downloads)? Not a comic book or a disc image: their app or Quick Look has them.
static BOOL DMFinderArchiveOpen(NSString *path, DMFinderWindow *w);
static BOOL DMFinderArchiveTap(NSString *path, DMFinderWindow *w) { return !MSBDArchOpensElsewhere(path.lastPathComponent.UTF8String) && DMFinderArchiveOpen(path, w); }
// Opened: unpacked beside itself, as on a Mac -- one thing in it: that thing, more: a folder with the archive's name; a taken name gets " 2". The archive
// stays. Undo puts the result into the Trash. In a place Finder may not write to (and in the Trash) its contents are shown instead: NO.
static BOOL DMFinderArchiveOpen(NSString *path, DMFinderWindow *w) {
    if (!DMFinderIsArchive(path)) return NO;
    NSString *dir = path.stringByDeletingLastPathComponent, *name = path.lastPathComponent;
    DMArchPlace *pl = DMArchPlaceFor(dir); if (!pl) return NO;
    DM_FEATURE_MARK("finder-archive-open");
    static NSMutableSet *busy; if (!busy) busy = [NSMutableSet set];
    if ([busy containsObject:path]) return YES;   // (opened twice in a row: once is enough)
    [busy addObject:path];
    __weak DMFinderWindow *ws = w; MSBDArchName an = MSBDArchNameOf(name.UTF8String);
    NSString *base = [[NSString alloc] initWithBytes:name.UTF8String length:an.base encoding:NSUTF8StringEncoding] ?: name.stringByDeletingPathExtension;
    BOOL drive = DMFinderDriveRoot(DMFinderReal(pl.real)) != nil;
    DMTask *t = DMTaskBegin(@"Expand", [NSString stringWithFormat:@"Expanding “%@”", name], nil); DMFinderNewWork();
    MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"unpack", @"path": [pl.real stringByAppendingPathComponent:name], @"langs": DMArchLangs(), @"room": @(drive ? 0 : MSBD_ARCH_ROOM) }];
    DMArchWire(j, t, w, name);
    void (^over)(int, NSString *) = ^(int code, NSString *detail) {
        [busy removeObject:path]; DMTaskEnd(t);
        DMLog([NSString stringWithFormat:@"[finder] archive: opened, ended with %d", code]);
        if (code != MSBD_ARCH_OK && code != MSBD_ARCH_CANCELLED) DMTaskSays(ws, ^{ [DMFinderTell(ws) sheetTitle:[NSString stringWithFormat:@"“%@” can’t be opened", name] message:DMArchWhy(code, detail) field:nil action:nil destructive:NO then:^(NSString *x) {}]; });
    };
    dispatch_async(DMFinderFileQueue(), ^{
        BOOL made = DMArchStage(pl, j.rid); NSString *stage = pl.stage;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!made) { [j letGo]; over(MSBD_ARCH_WRITE, nil); return; }
            [j set:@"stage" to:stage]; DMArchWorks(j, stage);
            [j whenEnded:^(int code, NSString *detail, NSDictionary *end) {
                DMArchWorks(j, nil);
                if (code != MSBD_ARCH_OK) { DMArchDrop(stage, j); over(code, detail); return; }
                unsigned long skipped = [MSBDArchGet(end, @"skipped", NSNumber.class) unsignedLongValue];
                BOOL top = [MSBDArchGet(end, @"top", NSNumber.class) boolValue];   // (a link in it leads to its top: it stays in a folder of its own, there the link leads nowhere else)
                dispatch_async(DMFinderFileQueue(), ^{
                    BOOL empty; NSString *one, *from = DMArchResult(pl, top, &one, &empty), *want = one ?: base, *to = nil;
                    if (one && [one hasPrefix:@"."]) want = [base stringByAppendingString:one];   // (one hidden file in it would unpack to nothing one can see)
                    NSError *e = from ? DMArchPut(pl, from, want, &to) : DMFinderError(@(MSBDArchSentence(empty ? MSBD_ARCH_EMPTY : MSBD_ARCH_WRITE)));
                    NSString *dst = to ?: [dir stringByAppendingPathComponent:want]; e = DMFinderDriveGoneError(e, @[dst]);
                    DMArchClear(stage); [j letGo];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        over(MSBD_ARCH_OK, nil);
                        DMFinderWindow *s = DMFinderTell(ws);
                        if (e) { DMTaskSays(s, ^{ [s sheetTitle:[NSString stringWithFormat:@"“%@” can’t be opened", name] message:e.localizedDescription field:nil action:nil destructive:NO then:^(NSString *x) {}]; }); return; }
                        DMFinderPushWork(@"new", @"Expand", @[@[@"", DMFinderNorm(dst)]]);
                        DMFinderSelectMade(DMFinderOr(ws), @[DMFinderNorm(dst)]);
                        DMFinderRefreshFolders([NSSet setWithObject:dir]);
                        if (skipped) DMTaskSays(s, ^{ [s sheetTitle:skipped == 1 ? [NSString stringWithFormat:@"1 item in “%@” was left out", name] : [NSString stringWithFormat:@"%lu items in “%@” were left out", skipped, name] message:@"Finder leaves out items that would land outside their own folder, and system items that aren’t files." field:nil action:nil destructive:NO then:^(NSString *x) {}]; });
                    });
                });
            }];
            [j start];
        });
    });
    return YES;
}

// Compress: "name.zip" beside the item, "Archive.zip" for several, as on a Mac. tgz: a tar.gz instead; password: only with one (AES-256).
static void DMFinderCompressRun(NSArray<NSString *> *paths, DMFinderWindow *w, BOOL tgz, NSString *password) {
    DM_FEATURE_MARK("finder-compress");
    NSString *dir = [paths.firstObject stringByDeletingLastPathComponent], *ext = tgz ? @"tar.gz" : @"zip";
    NSString *want = [(paths.count == 1 ? [paths.firstObject lastPathComponent] : @"Archive") stringByAppendingPathExtension:ext], *what = paths.count == 1 ? [NSString stringWithFormat:@"“%@”", [paths.firstObject lastPathComponent]] : [NSString stringWithFormat:@"%lu items", (unsigned long)paths.count];
    __weak DMFinderWindow *ws = w;
    DMTask *t = DMTaskBegin(@"Compress", [@"Compressing " stringByAppendingString:what], nil); DMFinderNewWork();
    DMArchPlace *pl = DMArchPlaceFor(dir); NSMutableArray *items = [NSMutableArray array];   // (the items as the helper opens them: no link on the way)
    for (NSString *p in paths) [items addObject:pl && [p.stringByDeletingLastPathComponent isEqualToString:dir] ? [pl.real stringByAppendingPathComponent:p.lastPathComponent] : DMArchReal(p)];
    NSMutableDictionary *job = [@{ @"op": @"pack", @"items": items, @"tgz": @(tgz), @"room": @(DMFinderDriveRoot(DMFinderReal(pl.real ?: dir)) ? 0 : MSBD_ARCH_ROOM) } mutableCopy]; if (password.length) job[@"pass"] = password;
    MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:job]; DMArchWire(j, t, w, want);
    void (^over)(NSString *) = ^(NSString *why) { DMTaskEnd(t); if (why.length) DMTaskSays(ws, ^{ [DMFinderTell(ws) sheetTitle:[NSString stringWithFormat:@"%@ can’t be compressed", paths.count == 1 ? what : @"The items"] message:why field:nil action:nil destructive:NO then:^(NSString *x) {}]; }); };
    dispatch_async(DMFinderFileQueue(), ^{
        BOOL made = pl && DMArchStage(pl, j.rid); NSString *stage = pl.stage;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!made) { [j letGo]; over(@"The archive can’t be written there."); return; }
            [j set:@"stage" to:stage]; [j set:@"out" to:[@"a." stringByAppendingString:ext]]; DMArchWorks(j, stage);
            [j whenEnded:^(int code, NSString *detail, NSDictionary *end) {
                DMArchWorks(j, nil);
                DMLog([NSString stringWithFormat:@"[finder] archive: compressed, ended with %d", code]);
                if (code != MSBD_ARCH_OK) {
                    DMArchDrop(stage, j);
                    over(code == MSBD_ARCH_CANCELLED ? nil : code == MSBD_ARCH_READ ? [NSString stringWithFormat:@"An item can’t be read: %@", detail ?: @"?"] : code == MSBD_ARCH_WRITE ? @"The archive can’t be written there." : code == MSBD_ARCH_LARGE ? @"The drive can’t store files larger than 4 GB." : code == MSBD_ARCH_GONE ? @"It stopped without a reason. No archive was made." : DMArchWhy(code, detail));
                    return;
                }
                dispatch_async(DMFinderFileQueue(), ^{
                    BOOL empty; struct stat st; NSString *one, *from = DMArchResult(pl, NO, &one, &empty), *to = nil;
                    BOOL file = from && fstatat(pl->base, from.fileSystemRepresentation, &st, AT_SYMLINK_NOFOLLOW) == 0 && S_ISREG(st.st_mode);
                    NSError *e = file ? DMArchPut(pl, from, want, &to) : DMFinderError(@"The archive can’t be written there.");
                    NSString *dst = to ?: [dir stringByAppendingPathComponent:want]; e = DMFinderDriveGoneError(e, @[dst]);
                    DMArchClear(stage); [j letGo];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        over(e.localizedDescription); if (e) return;
                        DMFinderPushWork(@"new", @"Compress", @[@[@"", DMFinderNorm(dst)]]);
                        DMFinderSelectMade(DMFinderOr(ws), @[DMFinderNorm(dst)]);
                        DMFinderRefreshFolders([NSSet setWithObject:dir]);
                    });
                });
            }];
            [j start];
        });
    });
}
// (typed twice: nobody sees what was typed, and an archive with a mistyped password never opens again)
static void DMFinderCompressWithPassword(NSArray<NSString *> *paths, DMFinderWindow *w, BOOL differed) {
    __weak DMFinderWindow *ws = w; DMTask *t = DMTaskBegin(@"Compress", @"Compressing", nil);
    void (^ask)(NSString *, NSString *, NSString *, void (^)(NSString *)) = ^(NSString *title, NSString *m, NSString *a, void (^got)(NSString *)) { DMArchAskPassword(t, ws, title, m, a, got); };
    ask(differed ? @"The two passwords weren’t the same" : @"Choose a password for the archive", @"Without it nobody can open the archive again, you included. The names in it stay readable.", @"Next", ^(NSString *first) {
        if (!first.length) { DMTaskEnd(t); return; }
        t.asks = YES;   // (the second question comes in a moment)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (atomic_load(&t->stop)) { DMTaskEnd(t); return; }   // (its x, between the two questions)
            ask(@"Enter the password again", nil, @"Compress", ^(NSString *second) {
                DMTaskEnd(t); if (!second) return;
                if ([second isEqualToString:first]) DMFinderCompressRun(paths, ws, NO, first);
                else dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFinderCompressWithPassword(paths, ws, YES); });
            });
        });
    });
}
static BOOL DMFinderCanCompress(NSArray<DMFinderItem *> *items) {
    if (!MSBD_ARCHIVES_SHIPPED || !items.count) return NO;
    for (DMFinderItem *x in items) if (x.cloud || x.locked || x.app || MSBDVolIsNonFileKey(x.name.UTF8String) || (x.dir && DMFinderDriveInfo(DMFinderReal(x.path)))) return NO;
    return DMFinderCanWriteInto([items.firstObject.path stringByDeletingLastPathComponent]);
}
static void DMFinderCompress(NSArray<NSString *> *paths, DMFinderWindow *w) { DMFinderCompressRun(paths, w, NO, nil); }
// The menus' rows: Compress, and the two other kinds in a menu of their own (a Mac hides such under Option; an iPad often has no such key).
static NSArray<UIMenuElement *> *DMFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w) {
    if (!MSBD_ARCHIVES_SHIPPED || !items.count) return @[];
    NSArray *paths = [items valueForKey:@"path"]; __weak DMFinderWindow *ws = w; BOOL can = DMFinderCanCompress(items);
    NSString *title = items.count > 1 ? [NSString stringWithFormat:@"Compress %lu Items", (unsigned long)items.count] : @"Compress";
    UIAction *c = [UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"archivebox"] identifier:nil handler:^(UIAction *a) { DMFinderCompress(paths, ws ?: DMFinderOps()); }];
    if (!can) { c.attributes = UIMenuElementAttributesDisabled; return @[c]; }
    UIAction *p = [UIAction actionWithTitle:@"Zip with Password…" image:[UIImage systemImageNamed:@"lock"] identifier:nil handler:^(UIAction *a) { DMFinderCompressWithPassword(paths, ws ?: DMFinderOps(), NO); }];
    UIAction *g = [UIAction actionWithTitle:@"tar.gz" image:[UIImage systemImageNamed:@"shippingbox"] identifier:nil handler:^(UIAction *a) { DMFinderCompressRun(paths, ws ?: DMFinderOps(), YES, nil); }];
    return @[c, [UIMenu menuWithTitle:@"Compress As" image:[UIImage systemImageNamed:@"archivebox"] identifier:nil options:0 children:@[p, g]]];
}

// ==== an archive in Quick Look ==============================================================================================================
// What is in it, without unpacking it: folders that open and close, names, sizes. An item can be looked at, copied (Paste puts it anywhere) or dragged
// out; only then that one item is unpacked, into Finder's own folder in Caches, which empties itself.
@interface DMArchNode : NSObject { @public uint32_t index; BOOL has; }
@property (nonatomic, copy) NSString *name, *path; @property (nonatomic) int kind, depth; @property (nonatomic) unsigned long long size; @property (nonatomic) BOOL open; @property (nonatomic, strong) NSMutableArray<DMArchNode *> *kids;
@end
@implementation DMArchNode @end
@interface DMArchiveView : UIView <UITableViewDataSource, UITableViewDelegate, UIGestureRecognizerDelegate, UIContextMenuInteractionDelegate>
- (instancetype)initWithArchive:(NSString *)path window:(DMNativeWindow *)w;
- (void)dm_gone;
@end
static NSMutableDictionary<NSString *, NSDate *> *gArchTaken;   // (folders with items taken out of archives, and when)
static void DMArchTakenTidy(void) {   // (an item still in Copy, or taken out less than 5 minutes ago, stays: something may be reading it)
    NSArray *clip = [gFinderClipboard copy] ?: @[]; NSMutableArray *drop = [NSMutableArray array];
    for (NSString *d in gArchTaken.allKeys) { BOOL used = -gArchTaken[d].timeIntervalSinceNow < 300; for (NSString *c in clip) if ([c hasPrefix:d]) used = YES; if (!used) [drop addObject:d]; }
    [gArchTaken removeObjectsForKeys:drop];
    if (drop.count) dispatch_async(DMFinderFileQueue(), ^{ for (NSString *d in drop) [NSFileManager.defaultManager removeItemAtPath:d error:nil]; });
}
static void DMArchTakenLater(void) {   // (looked at again until nothing is left)
    static BOOL waits; if (waits || !gArchTaken.count) return;
    waits = YES; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 330 * (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{ waits = NO; DMArchTakenTidy(); DMArchTakenLater(); });
}
// What is under a point of the screen, in words: the windows there and the app behind them.
static NSString *DMArchUnder(CGPoint sp) {
    NSMutableString *s = [NSMutableString stringWithString:[DMActiveApp() bundleIdentifier] ?: @"-"];
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if (!w.hidden && w.superview) { CGPoint p = [w.superview convertPoint:sp fromCoordinateSpace:(w.window.screen ?: UIScreen.mainScreen).coordinateSpace]; if (CGRectContainsPoint(w.frame, p)) [s appendFormat:@" %p %@", w, NSStringFromCGRect(w.frame)]; }
    return s;
}
static DMFinderWindow *DMFinderFrontBeside(DMNativeWindow *w) {   // (the Finder window in front on w's own display)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinIs(w)) return MSBDFinderFrontOnDisplay();
#endif
    return DMFinderFront();
}
@implementation DMArchiveView {
    NSString *_file; __weak DMNativeWindow *_w; UITableView *_list; UILabel *_foot; UIButton *_expand; UIActivityIndicatorView *_spin; UIView *_line;
    MSBDArchJob *_job; NSMutableArray *_got; NSMutableArray<DMArchNode *> *_rows; BOOL _locked;
    DMArchNode *_held; CGPoint _from; BOOL _dragging, _lifted, _up; CGPoint _at; BOOL _option;
    NSUInteger _drag; NSString *_under;   // (which drag it is; what was under it when it was let go)
}
- (instancetype)initWithArchive:(NSString *)path window:(DMNativeWindow *)w {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 500, 400)])) {
        DM_FEATURE_MARK("finder-archive-list");
        _file = [path copy]; _w = w; _got = [NSMutableArray array]; _rows = [NSMutableArray array];
        self.backgroundColor = [UIColor systemBackgroundColor];
        _list = [[UITableView alloc] initWithFrame:self.bounds style:UITableViewStylePlain]; _list.dataSource = self; _list.delegate = self; _list.rowHeight = 28; _list.separatorStyle = UITableViewCellSeparatorStyleNone;
        _foot = [UILabel new]; _foot.font = [UIFont systemFontOfSize:11.0]; _foot.textColor = [UIColor secondaryLabelColor]; _foot.text = @"Reading…";
        _expand = [UIButton buttonWithType:UIButtonTypeSystem]; [_expand setTitle:@"Expand" forState:UIControlStateNormal]; _expand.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium]; _expand.backgroundColor = [UIColor tertiarySystemFillColor]; _expand.layer.cornerRadius = 6; [_expand setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
        [_expand addTarget:self action:@selector(dm_expand) forControlEvents:UIControlEventTouchUpInside]; _expand.hidden = !DMFinderCanWriteInto(path.stringByDeletingLastPathComponent);
        _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium]; [_spin startAnimating]; _spin.hidesWhenStopped = YES;
        _line = [UIView new]; _line.backgroundColor = [UIColor separatorColor];
        for (UIView *v in @[_list, _line, _foot, _expand, _spin]) [self addSubview:v];
        UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_hold:)]; hold.minimumPressDuration = 0.35; hold.delegate = self; [_list addGestureRecognizer:hold];
        [_list addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
        MSBDArchJob *j = _job = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"list", @"path": DMArchReal(path), @"langs": DMArchLangs() }]; __weak DMArchiveView *ws = self; NSMutableArray *got = _got;
        j.entries = ^(NSArray *e) { [got addObjectsFromArray:e]; };
        j.password = ^(BOOL again, void (^answer)(NSString *)) { answer(nil); };
        j.big = ^(unsigned long long a, unsigned long long b, NSUInteger n, void (^answer)(BOOL)) { answer(NO); };
        [j whenEnded:^(int code, NSString *detail, NSDictionary *end) { [j letGo]; [ws dm_listed:code detail:detail]; }];
        [j start];
    }
    return self;
}
- (void)dm_gone { [_job cancel]; _job = nil; }
- (void)dealloc { [_job cancel]; }
- (void)layoutSubviews {
    [super layoutSubviews]; CGSize s = self.bounds.size;
    _list.frame = CGRectMake(0, 0, s.width, MAX(0, s.height - 40)); _line.frame = CGRectMake(0, s.height - 40, s.width, 0.5); _expand.frame = CGRectMake(s.width - 12 - 76, s.height - 33, 76, 26);
    _foot.frame = CGRectMake(14, s.height - 40, s.width - 28 - (_expand.hidden ? 0 : 84), 40); _spin.center = CGPointMake(s.width / 2, (s.height - 40) / 2);
}
- (void)dm_expand { DMFinderWindow *f = DMFinderFrontBeside(_w); [_w close]; DMFinderArchiveOpen(_file, f && !f.hidden ? f : DMFinderOps()); }
#define DMARCH_FOLDERS 100000u            // (made from the names of a list, at most: 50,000 names can hold ten million)
#define DMARCH_LETTERS (32u << 20)        // (and the letters of their paths)
- (void)dm_listed:(int)code detail:(NSString *)detail {
    _job = nil;
    if (code != MSBD_ARCH_OK) { [_spin stopAnimating]; _foot.text = code == MSBD_ARCH_CANCELLED ? @"" : DMArchWhy(code, detail); _foot.numberOfLines = 2; if (code != MSBD_ARCH_LONG) _expand.hidden = YES; [self setNeedsLayout]; return; }
    NSArray *got = [_got copy]; _got = nil; __weak DMArchiveView *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{   // (a tree from the names: a folder that is only in its files' names is one too)
        DMArchNode *root = [DMArchNode new]; root.kids = [NSMutableArray array]; NSMutableDictionary<NSString *, DMArchNode *> *dirs = [NSMutableDictionary dictionary]; unsigned long long sum = 0; NSUInteger files = 0; BOOL locked = NO; __block NSUInteger letters = 0;
        DMArchNode *(^folder)(NSString *) = ^DMArchNode *(NSString *p) {
            DMArchNode *at = root; NSString *full = @"";
            for (NSString *c in [p componentsSeparatedByString:@"/"]) {
                if (!c.length) continue;
                full = full.length ? [full stringByAppendingFormat:@"/%@", c] : c; DMArchNode *n = dirs[full];
                if (!n) { if (dirs.count >= DMARCH_FOLDERS || (letters += full.length) > DMARCH_LETTERS) return nil; n = [DMArchNode new]; n.name = c; n.path = full; n.kind = 1; n.depth = at == root ? 0 : at.depth + 1; n.kids = [NSMutableArray array]; dirs[full] = n; [at.kids addObject:n]; }
                at = n;
            }
            return at;
        };
        BOOL much = NO;
        for (NSArray *r in got) @autoreleasepool {
            if (r.count < 6) continue;
            NSString *p = r[1]; int kind = [r[2] intValue]; if ([r[5] boolValue]) locked = YES;
            if (kind == 1) { DMArchNode *d = folder(p); if (!d) { much = YES; break; } d->index = [r[0] unsignedIntValue]; d->has = YES; continue; }
            NSRange cut = [p rangeOfString:@"/" options:NSBackwardsSearch]; DMArchNode *in = cut.location == NSNotFound ? root : folder([p substringToIndex:cut.location]); if (!in) { much = YES; break; }
            DMArchNode *n = [DMArchNode new]; n.name = cut.location == NSNotFound ? p : [p substringFromIndex:cut.location + 1]; n.path = p; n.kind = kind; n.size = [r[3] unsignedLongLongValue]; n->index = [r[0] unsignedIntValue]; n->has = YES; n.depth = in == root ? 0 : in.depth + 1;
            [in.kids addObject:n]; sum += n.size; files++;
        }
        if (much) { dispatch_async(dispatch_get_main_queue(), ^{ [ws dm_listed:MSBD_ARCH_LONG detail:nil]; }); return; }
        NSComparator byName = ^NSComparisonResult(DMArchNode *a, DMArchNode *b) { return [a.name localizedStandardCompare:b.name]; };
        [root.kids sortUsingComparator:byName]; for (DMArchNode *d in dirs.allValues) [d.kids sortUsingComparator:byName];
        if (root.kids.count == 1 && root.kids[0].kids.count) root.kids[0].open = YES;   // (one folder in it: open, so there is something to see)
        dispatch_async(dispatch_get_main_queue(), ^{
            DMArchiveView *s = ws; if (!s) return;
            [s->_spin stopAnimating]; s->_locked = locked; [s->_rows removeAllObjects]; [s dm_add:root.kids];
            s->_foot.text = [NSString stringWithFormat:@"%@, %@%@", files == 1 ? @"1 file" : [NSString stringWithFormat:@"%lu files", (unsigned long)files], DMBytes(sum), locked ? @", protected with a password" : @""];
            [s->_list reloadData];
        });
    });
}
- (void)dm_add:(NSArray<DMArchNode *> *)nodes { for (DMArchNode *n in nodes) { [_rows addObject:n]; if (n.open) [self dm_add:n.kids]; } }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)_rows.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"a"]; UIImageView *arrow, *icon; UILabel *name, *size;
    if (!c) {
        c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"a"];
        arrow = [UIImageView new]; arrow.tag = 1; arrow.tintColor = [UIColor secondaryLabelColor]; arrow.contentMode = UIViewContentModeCenter; arrow.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightBold]; arrow.image = [UIImage systemImageNamed:@"chevron.right"];
        icon = [UIImageView new]; icon.tag = 2; icon.contentMode = UIViewContentModeScaleAspectFit; icon.accessibilityIgnoresInvertColors = YES;
        name = [UILabel new]; name.tag = 3; name.font = [UIFont systemFontOfSize:12.5]; name.lineBreakMode = NSLineBreakByTruncatingMiddle;
        size = [UILabel new]; size.tag = 4; size.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular]; size.textColor = [UIColor secondaryLabelColor]; size.textAlignment = NSTextAlignmentRight;
        for (UIView *v in @[arrow, icon, name, size]) [c.contentView addSubview:v];
    } else { arrow = [c.contentView viewWithTag:1]; icon = [c.contentView viewWithTag:2]; name = [c.contentView viewWithTag:3]; size = [c.contentView viewWithTag:4]; }
    DMArchNode *n = _rows[(NSUInteger)p.row]; CGFloat x = 8 + MIN(n.depth, 12) * 16.0, w = t.bounds.size.width;
    arrow.hidden = !n.kids.count; arrow.transform = n.open ? CGAffineTransformMakeRotation((CGFloat)M_PI_2) : CGAffineTransformIdentity; arrow.center = CGPointMake(x + 7, 14); arrow.bounds = CGRectMake(0, 0, 14, 14);
    DMFinderItem *it = [DMFinderItem new]; it.name = it.display = n.name; it.dir = n.kind == 1; it.path = [@"/nowhere" stringByAppendingPathComponent:n.name];
    icon.image = DMFinderIcon(it, 18); icon.frame = CGRectMake(x + 18, 5, 18, 18);
    name.text = n.name; name.frame = CGRectMake(x + 42, 0, MAX(20, w - x - 42 - 96), 28); size.text = n.kind == 1 ? @"--" : n.kind == 2 ? @"Link" : DMBytes(n.size); size.frame = CGRectMake(w - 94, 0, 82, 28);
    c.isAccessibilityElement = YES; c.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", n.name, n.kind == 1 ? (n.open ? @"folder, open" : @"folder, closed") : DMBytes(n.size)];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    DMArchNode *n = _rows[(NSUInteger)p.row]; if (!n.kids.count) return;
    NSUInteger at = (NSUInteger)p.row, k = at + 1; UITableViewCell *c = [t cellForRowAtIndexPath:p];
    if (n.open) { while (k < _rows.count && _rows[k].depth > n.depth) k++; [_rows removeObjectsInRange:NSMakeRange(at + 1, k - at - 1)]; n.open = NO; }
    else { n.open = YES; NSRange rest = NSMakeRange(at + 1, _rows.count - at - 1); NSArray *tail = [_rows subarrayWithRange:rest]; [_rows removeObjectsInRange:rest]; [self dm_add:n.kids]; k = _rows.count; [_rows addObjectsFromArray:tail]; }
    [t deselectRowAtIndexPath:p animated:NO];
    MSBAnimate(0.3, 0, 0.85, UIViewAnimationOptionAllowUserInteraction, ^{ [c.contentView viewWithTag:1].transform = n.open ? CGAffineTransformMakeRotation((CGFloat)M_PI_2) : CGAffineTransformIdentity; }, nil);
    if (k - at > 400 || MSBReduceMotion()) { [t reloadData]; return; }
    NSMutableArray *paths = [NSMutableArray array]; for (NSUInteger i = at + 1; i < k; i++) [paths addObject:[NSIndexPath indexPathForRow:(NSInteger)i inSection:0]];
    if (n.open) [t insertRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationFade]; else [t deleteRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationFade];
}
// One item taken out (a folder: everything in it), then `done` with its path in our folder in Caches; nil: it did not come.
- (void)dm_take:(DMArchNode *)n done:(void (^)(NSString *path))done {
    DM_FEATURE_MARK("finder-archive-take");
    NSString *up = n.path.stringByDeletingLastPathComponent, *archive = _file.lastPathComponent; DMArchTakenTidy();
    DMTask *t = DMTaskBegin(@"Expand", [NSString stringWithFormat:@"Taking “%@” out of “%@”", n.name, archive], nil);
    MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"unpack", @"path": DMArchReal(_file), @"langs": DMArchLangs(), @"room": @(MSBD_ARCH_ROOM), @"strip": up.length ? [up stringByAppendingString:@"/"] : @"" }];
    DMArchWire(j, t, nil, archive);
    NSString *stage = [MSBDArchFolder() stringByAppendingPathComponent:j.rid];
    __weak DMArchiveView *ws = self; void (^fail)(int, NSString *) = ^(int code, NSString *d) { DMTaskEnd(t); done(nil); DMNativeWindow *w = ws ? ws.dm_owner : nil; if (code != MSBD_ARCH_CANCELLED) DMTaskSays(w, ^{ [DMFinderSeen(w) ? w : (DMNativeWindow *)DMFinderOps() sheetTitle:[NSString stringWithFormat:@"“%@” can’t be taken out", n.name] message:DMArchWhy(code, d) field:nil action:nil destructive:NO then:^(NSString *x) {}]; }); };
    dispatch_queue_t work = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);   // (a folder of thousands is gathered, and the result looked at, beside the screen's own work)
    [j whenEnded:^(int code, NSString *d, NSDictionary *end) {
        dispatch_async(work, ^{
            NSArray *in = code == MSBD_ARCH_OK ? [NSFileManager.defaultManager contentsOfDirectoryAtPath:stage error:nil] : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (in.count != 1) { DMArchDrop(stage, j); fail(code ?: MSBD_ARCH_GONE, d); return; }
                [j letGo]; if (!gArchTaken) gArchTaken = [NSMutableDictionary dictionary]; gArchTaken[stage] = NSDate.date; DMArchTakenLater();
                DMTaskEnd(t); done([stage stringByAppendingPathComponent:in[0]]);
            });
        });
    }];
    dispatch_async(work, ^{
        NSMutableArray<NSNumber *> *want = [NSMutableArray array]; NSMutableArray<DMArchNode *> *q = [NSMutableArray arrayWithObject:n];
        while (q.count) { DMArchNode *x = q.lastObject; [q removeLastObject]; if (x->has) [want addObject:@(x->index)]; if (x.kids) [q addObjectsFromArray:x.kids]; }
        [want sortUsingSelector:@selector(compare:)]; NSMutableData *pick = [NSMutableData dataWithCapacity:want.count * 4]; for (NSNumber *k in want) { uint32_t v = k.unsignedIntValue; [pick appendBytes:&v length:4]; }
        BOOL ok = want.count && pick.length <= MSBD_ARCH_FRAME_MAX / 2 && MSBDArchReady() && mkdir(stage.fileSystemRepresentation, 0700) == 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!ok) { [j letGo]; fail(MSBD_ARCH_WRITE, nil); return; }
            [j set:@"pick" to:pick]; [j set:@"stage" to:stage]; [j start];
        });
    });
}
- (DMNativeWindow *)dm_owner { return _w; }
- (DMArchNode *)dm_nodeAt:(CGPoint)p { NSIndexPath *i = [_list indexPathForRowAtPoint:p]; return i && i.row < (NSInteger)_rows.count ? _rows[(NSUInteger)i.row] : nil; }
- (void)dm_menuFor:(DMArchNode *)n at:(CGPoint)sp {
    __weak DMArchiveView *ws = self; NSMutableArray *a = [NSMutableArray array];
    if (n.kind == 0) [a addObject:[UIAction actionWithTitle:@"Quick Look" image:[UIImage systemImageNamed:@"eye"] identifier:nil handler:^(UIAction *x) { [ws dm_take:n done:^(NSString *p) { if (p) DMQuickLookOpenFrom(p, nil); }]; }]];
    [a addObject:[UIAction actionWithTitle:@"Copy" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *x) { [ws dm_take:n done:^(NSString *p) { if (p) gFinderClipboard = [@[p] mutableCopy]; }]; }]];
    DMFinderShowMenu([UIMenu menuWithTitle:@"" children:a], sp);
}
- (CGPoint)dm_screen:(CGPoint)p { UIScreen *s = _list.window.screen ?: UIScreen.mainScreen; return [_list convertPoint:p toCoordinateSpace:s.coordinateSpace]; }
// (a pointer's secondary click is only heard here, B63; a finger's press opens the menu by our own hold. Ours opens once UIKit is done with the press)
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)cmi configurationForMenuAtLocation:(CGPoint)p {
    if (DMNativeTakeSecondaryPress(_list)) { __weak DMArchiveView *ws = self; dispatch_async(dispatch_get_main_queue(), ^{ [ws dm_secondaryAt:p]; }); }
    return nil;
}
- (void)dm_secondaryAt:(CGPoint)p { DMArchNode *n = [self dm_nodeAt:p]; if (n) [self dm_menuFor:n at:[self dm_screen:p]]; }   // (on an external display its cursor calls this itself: MSBDDisplayWinMenu)
// Held, then moved: the item is dragged out (it is unpacked meanwhile; let go before it is there, it lands where it was let go). Held and let go: its menu.
- (void)dm_hold:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:_list]; _at = [self dm_screen:p]; if (@available(iOS 13.4, *)) _option = (g.modifierFlags & UIKeyModifierAlternate) != 0;
    if (g.state == UIGestureRecognizerStateBegan) { _drag++; _held = [self dm_nodeAt:p]; _from = p; _dragging = _lifted = _up = NO; _under = nil; if (_held) [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred]; return; }
    if (!_held) return;
    if (g.state == UIGestureRecognizerStateChanged) {
        if (_lifted) { MSBDFinderDragMoveTo(_at, _option); return; }
        if (_dragging || hypot(p.x - _from.x, p.y - _from.y) < 8) return;
        _dragging = YES; DMArchNode *n = _held; NSUInteger mine = _drag; __weak DMArchiveView *ws = self; CGRect from = CGRectMake(_at.x - 60, _at.y - 14, 120, 28);
        [self dm_take:n done:^(NSString *path) {
            DMArchiveView *s = ws; if (!path || !s || s->_drag != mine) return;   // (given up, or another drag has begun)
            if (s->_up && ![DMArchUnder(s->_at) isEqualToString:s->_under]) { s->_held = nil; DMLog(@"[finder] archive: taken out, but something else is where it was let go: not dropped"); return; }
            if (!MSBDFinderDragBeginPaths(@[path], s->_at, from, s->_list.window.screen)) return;
            s->_lifted = YES; MSBDFinderDragMoveTo(s->_at, s->_option);
            if (s->_up) { MSBDFinderDragEndAt(s->_at, YES, s->_option); s->_held = nil; s->_lifted = NO; }
        }];
        return;
    }
    BOOL drop = g.state == UIGestureRecognizerStateEnded; _up = YES;
    if (_lifted) { MSBDFinderDragEndAt(_at, drop, _option); _lifted = NO; _held = nil; }
    else if (!_dragging) { DMArchNode *n = _held; _held = nil; if (drop) [self dm_menuFor:n at:_at]; }
    else if (!drop) { _held = nil; _drag++; } else _under = DMArchUnder(_at);
}
@end
static UIView *DMArchiveViewFor(NSString *path, DMNativeWindow *w) { return [[DMArchiveView alloc] initWithArchive:path window:w]; }
static void DMArchiveViewGone(UIView *v) { if ([v isKindOfClass:DMArchiveView.class]) [(DMArchiveView *)v dm_gone]; }
