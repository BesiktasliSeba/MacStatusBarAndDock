// ReynardLinksTool.h -- msbdwebapp's `links` verb: Open Links in Reynard (1.9.3, brief 452; rules, record and why: common/ReynardLinks.h).
// Included by main.m only, after its file helpers.
//
//   links on         the checks (installed, TrollStore's, 0.22.1 or newer, started here since it was installed), the record, the claims into the
//                    installed Info.plist, uicache on Reynard alone. Any failure: the file as it was, still off.
//   links off        TrollStore's file back byte for byte; on a Reynard updated since, nothing of the older file: only our two words, if there
//   links look       the root helper's, after an app was registered or taken away and at its start: finishes a run cut short, puts the claims
//                    into an updated Reynard, turns the option off when Reynard is gone or cannot be used
//   links uninstall  the package's removal: as off, but a file somebody else put the claims into is left as it was found
//
// The only file of Reynard's ever written is its Info.plist, as a new file renamed into place in the folder that was read from: a bundle TrollStore
// replaces meanwhile is a different folder and never touched.

static BOOL LinksRecordWrite(NSDictionary *rec) {
    NSData *d = MSBDRLRecordFrom(rec) ? [NSPropertyListSerialization dataWithPropertyList:rec format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil] : nil;
    BOOL ok = d && WriteFileAtomic(R(@kMSBDReynardLinksFile), d, 0644);
    if (!ok) WLog(@"links: the record could not be written");
    return ok;
}
static void LinksRecordDrop(void) { unlink(RC(kMSBDReynardLinksFile)); }
static NSString *LinksOffBecause(NSString *note) {   // (the option turned itself off: only the reason is kept, for its row in Settings)
    LinksRecordWrite(@{ @"version": @1, @"on": @NO, @"note": note });
    WLog(@"links: turned off by itself (%@)", note);
    return [@"ok off " stringByAppendingString:note];
}

typedef struct { int dfd; struct stat st; } LinksFile;   // (the bundle's folder as opened, and the Info.plist read from it)
// Info.plist of `bundle` (its folder kept open in *f for LinksPut), or nil: not a plain file, too big. Temporary files of ours that a power cut left
// there go.
static NSData *LinksGet(NSString *bundle, LinksFile *f) {
    f->dfd = bundle ? open(bundle.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) : -1;
    if (f->dfd < 0) return nil;
    for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:bundle error:nil] ?: @[])
        if ([n hasPrefix:@".msbdwebapp."] && [n hasSuffix:@".tmp"]) unlinkat(f->dfd, n.fileSystemRepresentation, 0);
    return ReadSmallAt(f->dfd, @"Info.plist", kMSBDReynardLinksPlistMax, &f->st);
}
static BOOL LinksPut(LinksFile *f, NSData *data) {   // (over the very file that was read, its owner and mode kept)
    struct stat now;
    if (!data || fstatat(f->dfd, "Info.plist", &now, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISREG(now.st_mode) || now.st_ino != f->st.st_ino || now.st_size != f->st.st_size
        || now.st_mtimespec.tv_sec != f->st.st_mtimespec.tv_sec || now.st_mtimespec.tv_nsec != f->st.st_mtimespec.tv_nsec) return NO;
    if (!WriteAtOwned(f->dfd, @"Info.plist", data, f->st.st_mode & 07777, f->st.st_uid, f->st.st_gid)) return NO;
    fsync(f->dfd);
    return fstatat(f->dfd, "Info.plist", &f->st, AT_SYMLINK_NOFOLLOW) == 0;
}
static void LinksClose(LinksFile *f) { if (f->dfd >= 0) close(f->dfd); f->dfd = -1; }

// iPadOS reads Reynard's Info.plist again: this one bundle, as the kind of app TrollStore registered it (System; User when switched in TrollStore).
static BOOL LinksRegister(NSString *bundle) {
    BOOL user = NO;
#if !MSBDWA_MACTEST
    Class LSAP = gAtStart ? Nil : objc_getClass("LSApplicationProxy");
    id proxy = LSAP ? ((id (*)(id, SEL, id))objc_msgSend)(LSAP, sel_registerName("applicationProxyForIdentifier:"), @kMSBDReynardBundleID) : nil;
    if ([proxy respondsToSelector:sel_registerName("applicationType")]) user = [((id (*)(id, SEL))objc_msgSend)(proxy, sel_registerName("applicationType")) isEqual:@"User"];
#endif
    int rc = Run(R(@kWAUICache), user ? @[@"-p", bundle] : @[@"-s", @"-p", bundle], 120.0, nil);
    WLog(@"links: uicache %@ on Reynard, rc %d", user ? @"-p" : @"-s -p", rc);
    return rc == 0;
}
static BOOL LinksTrollStore(NSString *bundle) {
    NSString *box = [bundle stringByDeletingLastPathComponent];
    return Exists([box stringByAppendingPathComponent:@"_TrollStore"]) || Exists([box stringByAppendingPathComponent:@"_TrollStoreLite"]);
}
// Reynard has started here since this copy of it was installed: something in its profile folders (their dates only, no file is opened) is newer than
// its program. A Reynard that ends at once never writes there, so links never go to an app that cannot open them -- also not when an earlier
// copy worked (the iPad on 16.7.7 whose Reynard could not start under full TrollStore still had its old data).
static BOOL LinksStarted(NSString *bundle) {
    struct stat exe, st;
    NSString *name = [NSDictionary dictionaryWithContentsOfFile:[bundle stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleExecutable"];
    if (![name isKindOfClass:[NSString class]] || [name containsString:@"/"] || lstat([bundle stringByAppendingPathComponent:name].fileSystemRepresentation, &exe) != 0) return NO;
#define LINKS_NEWER(s) ((s).st_mtimespec.tv_sec > exe.st_ctimespec.tv_sec || ((s).st_mtimespec.tv_sec == exe.st_ctimespec.tv_sec && (s).st_mtimespec.tv_nsec > exe.st_ctimespec.tv_nsec))
    for (NSString *box in ContainersFor(@kMSBDReynardBundleID, @"Application")) {
        NSString *top = RealDirBeneath(box, @"Library/Application Support/.mozilla/firefox");
        for (NSString *p in top ? [[NSFileManager defaultManager] contentsOfDirectoryAtPath:top error:nil] ?: @[] : @[]) {
            NSString *profile = [top stringByAppendingPathComponent:p];
            if (!IsRealDir(profile)) continue;
            if (lstat(profile.fileSystemRepresentation, &st) == 0 && LINKS_NEWER(st)) return YES;
            for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:profile error:nil] ?: @[])
                if (lstat([profile stringByAppendingPathComponent:n].fileSystemRepresentation, &st) == 0 && LINKS_NEWER(st)) return YES;
        }
    }
#undef LINKS_NEWER
    return NO;
}

// The claims into the Reynard at `b`, whose file reads `now` (still open in *f), and iPadOS told. The record first: a run cut short is finished by the
// next look. nil: done; else the sentence, the file as it was.
static NSString *LinksApply(LinksFile *f, NSString *b, NSData *now, int tries) {
    NSData *with = MSBDRLAdd(now), *without = MSBDRLRemove(now);
    NSDictionary *was = MSBDRLRecordRead(RC(kMSBDReynardLinksFile), geteuid());
    BOOL ours = now && [now isEqual:was[@"claims"]];   // (our own file from a run cut short: its saved copy goes on being the undo)
    if (ours) without = was[@"original"];
    if (!with || !without) return @"error: This version of Reynard can't be used for links from other apps.";
    BOOL there = [with isEqual:now], found = there && (!ours || [was[@"found"] boolValue]);   // (somebody put the claims back before us: taken over)
    NSMutableDictionary *rec = [@{ @"version": @1, @"on": @YES, @"original": without, @"claims": with, @"tries": @(tries) } mutableCopy];
    if (found) rec[@"found"] = @YES;
    if (!LinksRecordWrite(rec)) return @"error: The change could not be saved. Links open as before.";
    if (!there && !LinksPut(f, with)) return @"error: Reynard could not be changed. Links open as before.";
    if (!LinksRegister(b)) {
        if (!found) { LinksPut(f, without); LinksRegister(b); }
        return @"error: iPadOS did not take the change. Links open as before. Try again.";
    }
    rec[@"registered"] = @YES; [rec removeObjectForKey:@"tries"];
    LinksRecordWrite(rec);
    WLog(@"links: on, Reynard %@%@", MSBDRLVersionOf(now), found ? @" (its claims were there already)" : @"");
    return nil;
}
static NSString *LinksOn(void) {
    if (!MSBD_REYNARDLINKS_SHIPPED) return @"error: That isn't part of this version.";
    NSString *ver = nil, *b = ReynardBundle(&ver);
    if (!b) return @"error: Reynard isn't installed on this iPad. Install it with TrollStore first.";
    if (!LinksTrollStore(b)) return @"error: This Reynard wasn't installed with TrollStore, so iPadOS can't use it for links. Install it with TrollStore.";
    if (!MSBDRLVersionOK(ver)) return [NSString stringWithFormat:@"error: Update Reynard to version " kMSBDReynardLinksMinVersion " or newer first. This one is %@.", ver ?: @"older"];
    if (!LinksStarted(b)) return @"error: Open Reynard once first, so that it is sure to work on this iPad. Then turn this on.";
    LinksFile f;
    NSData *now = LinksGet(b, &f);
    NSDictionary *rec = MSBDRLRecordRead(RC(kMSBDReynardLinksFile), geteuid());
    NSString *err = nil;
    if (!(MSBDRLIsOn(rec) && [rec[@"registered"] boolValue] && [now isEqual:rec[@"claims"]])) {
        err = LinksApply(&f, b, now, 0);
        if (err) LinksRecordDrop();
    }
    LinksClose(&f);
    return err ?: @"ok";
}
// Off (`removal`: the package goes). The record says off before anything else, so a run cut short is finished, never turned round.
static NSString *LinksOff(BOOL removal) {
    NSDictionary *rec = MSBDRLRecordRead(RC(kMSBDReynardLinksFile), geteuid());
    if (!rec[@"original"]) { LinksRecordDrop(); return @"ok"; }
    NSMutableDictionary *off = [rec mutableCopy];
    off[@"on"] = @NO;
    if (!LinksRecordWrite(off)) return @"error: The change could not be saved. Links still open in Reynard.";
    NSString *b = ReynardBundle(NULL), *err = nil;
    LinksFile f;
    NSData *now = LinksGet(b, &f), *back = nil;
    if (now && !(removal && [rec[@"found"] boolValue])) {
        if ([now isEqual:rec[@"claims"]]) back = rec[@"original"];
        else if ([now isEqual:rec[@"original"]]) back = now;   // (a run cut short: iPadOS told again)
        else if (!removal && MSBDRLClaimsWeb(now)) back = MSBDRLRemove(now);   // (another file since: never the older one, only the two words out)
        if (back && ((![back isEqual:now] && !LinksPut(&f, back)) || !LinksRegister(b))) {
            err = @"error: iPadOS did not take the change. Links may still open in Reynard. Try again.";
            if (!removal && [now isEqual:rec[@"claims"]]) { LinksPut(&f, now); LinksRegister(b); LinksRecordWrite(rec); }   // (on, as it was)
        }
    }
    LinksClose(&f);
    if (!err) LinksRecordDrop();
    WLog(@"links: off%@%@", removal ? @" (removal)" : @"", err ? @", but not done" : back ? @", Reynard's file as TrollStore installed it" : @", nothing of ours in Reynard's file");
    return err ?: @"ok";
}
static NSString *LinksLook(void) {
    NSDictionary *rec = MSBDRLRecordRead(RC(kMSBDReynardLinksFile), geteuid());
    double now = [[NSDate date] timeIntervalSince1970];
    if (!rec[@"original"]) return @"ok";
    if (!MSBDRLIsOn(rec)) return LinksOff(NO);
    gAtStart = YES;   // (from the app folders: LaunchServices may not be up yet at boot, and a half-written Info.plist reads as "gone")
    NSString *b = ReynardBundle(NULL);
    gAtStart = NO;
    LinksFile f;
    NSData *has = LinksGet(b, &f);
    NSString *line = @"ok";
    if (!b) {
        double since = [rec[@"missingSince"] doubleValue];
        if (since > 0 && now >= since && now - since < kMSBDReynardLinksGoneAfter) line = @"ok waits";
        else if (since > 0) line = LinksOffBecause(@"removed");
        else { NSMutableDictionary *m = [rec mutableCopy]; m[@"missingSince"] = @(now); LinksRecordWrite(m); line = @"ok waits"; }
    } else if (MSBDRLNeedFor(rec, has, now) == MSBDRLNothing) line = @"ok";
    else if (!LinksTrollStore(b)) line = LinksOffBecause(@"other");
    else if (!MSBDRLVersionOK(MSBDRLVersionOf(has))) line = LinksOffBecause(@"old");
    else {
        int tries = [rec[@"tries"] intValue] + 1;
        BOOL ours = [has isEqual:rec[@"claims"]];   // (our file is there already: a run cut short, or Reynard was away for a moment: only iPadOS to tell)
        NSString *err = nil;
        if (!ours) err = LinksApply(&f, b, has, tries);
        else {
            NSMutableDictionary *m = [rec mutableCopy];
            [m removeObjectForKey:@"missingSince"]; [m removeObjectForKey:@"tries"];
            if (LinksRegister(b)) m[@"registered"] = @YES; else { [m removeObjectForKey:@"registered"]; m[@"tries"] = @(tries); err = @"iPadOS did not take it"; }
            LinksRecordWrite(m);
        }
        if (err) {
            WLog(@"links: try %d: %@", tries, err);
            line = @"ok later";
            if (tries >= kMSBDReynardLinksTries) { if (ours) LinksPut(&f, rec[@"original"]); line = LinksOffBecause(@"failed"); }
        }
    }
    LinksClose(&f);
    return line;
}
static NSString *Links(NSString *what) {
    if ([what isEqualToString:@"on"]) return LinksOn();
    if ([what isEqualToString:@"off"]) return LinksOff(NO);
    if ([what isEqualToString:@"look"]) return LinksLook();
    if ([what isEqualToString:@"uninstall"]) return LinksOff(YES);
    return @"error: that isn't something the web app tool does";
}
