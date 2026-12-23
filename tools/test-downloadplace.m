// test-downloadplace.m -- Mac test of Save Downloads To (F64): common/DownloadPlace.h and common/DownloadPlaceMove.h, with real files.
// argv[1]: an empty folder of this run. argv[2] (optional): a folder on another volume, for the copy.
#import "../common/DownloadPlaceMove.h"
#include <sys/mount.h>
static int bad;
#define CHECK(what, ...) do { BOOL ok_ = (__VA_ARGS__); if (!ok_) bad++; printf("%s  %s\n", ok_ ? "PASS" : "FAIL", what); } while (0)
static NSFileManager *fm;
static NSString *P(NSString *a, NSString *b) { return [a stringByAppendingPathComponent:b]; }
static NSString *mk(NSString *d) { [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; return d; }
static void put(NSString *p, NSString *t) { [t writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static NSString *get(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil]; }
static BOOL there(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static NSUInteger count(NSString *d) { return [fm contentsOfDirectoryAtPath:d error:nil].count; }
static NSString *freeName(NSString *dir, NSString *name) {   // (Finder's rule in short: "a.zip", "a 2.zip", ...)
    NSString *b = name.stringByDeletingPathExtension, *e = name.pathExtension, *t = name;
    for (int n = 2; there(P(dir, t)); n++) t = e.length ? [NSString stringWithFormat:@"%@ %d.%@", b, n, e] : [NSString stringWithFormat:@"%@ %d", b, n];
    return P(dir, t);
}
static NSString *move(NSString *src, NSString *dir, NSString *name, NSString *ident, NSError **e) {
    return MSBDSaveToMoveFile(src, dir, name, ident, YES, ^(NSString *d, NSString *n) { return freeName(d, n); }, e);
}
static NSString *uid(void) { return [NSUUID UUID].UUIDString; }

static void rules(void) {
    CHECK("the setting: desktop, ask, anything else is Downloads", MSBDSaveToModeFromPref(@"desktop") == MSBDSaveToDesktop && MSBDSaveToModeFromPref(@"ask") == MSBDSaveToAsk
          && !MSBDSaveToModeFromPref(@"downloads") && !MSBDSaveToModeFromPref(nil) && !MSBDSaveToModeFromPref(@1));
    CHECK("no tweak or an unknown state: Downloads", !MSBDSaveToModeFromState(0) && !MSBDSaveToModeFromState(1) && !MSBDSaveToModeFromState(99) && MSBDSaveToModeFromState(2) == 2 && MSBDSaveToModeFromState(3) == 3);
    CHECK("Safari, a web app, Reynard and nothing else", MSBDSaveToAppKind("com.apple.mobilesafari") == MSBDSaveToSafari && MSBDSaveToAppKind("com.minh-ton.Reynard") == MSBDSaveToGecko
          && MSBDSaveToAppKind("local.webapp.0123456789abcdef") == MSBDSaveToGecko && !MSBDSaveToAppKind("local.webapp.0123456789abcdef.Helper") && !MSBDSaveToAppKind("local.webapp.")
          && !MSBDSaveToAppKind("com.apple.SafariViewService") && !MSBDSaveToAppKind("com.apple.Preferences") && !MSBDSaveToAppKind(NULL));
    CHECK("names: the extension is kept, a new one is taken", [MSBDSaveToName(@"Rechnung", @"a.pdf") isEqualToString:@"Rechnung.pdf"] && [MSBDSaveToName(@"b.txt", @"a.pdf") isEqualToString:@"b.txt"] && [MSBDSaveToName(@"b.", @"a.pdf") isEqualToString:@"b.pdf"]);
    CHECK("names: unchanged or empty = nothing to rename", !MSBDSaveToName(@"a.pdf", @"a.pdf") && !MSBDSaveToName(@" a.pdf ", @"a.pdf") && !MSBDSaveToName(@"  ", @"a.pdf") && !MSBDSaveToName(@"...", @"a.pdf") && !MSBDSaveToName(nil, @"a.pdf"));
    CHECK("names: never a path, never hidden", [MSBDSaveToName(@"../../x", @"a.pdf") isEqualToString:@"-..-x"] || [MSBDSaveToName(@"../../x", @"a.pdf") rangeOfString:@"/"].location == NSNotFound);
    CHECK("names: a leading dot goes", [MSBDSaveToName(@".secret", @"a.pdf") isEqualToString:@"secret.pdf"]);
    NSString *lng = MSBDSaveToName([@"" stringByPaddingToLength:300 withString:@"\u00fc\U0001F600" startingAtIndex:0], @"a.pdf");
    CHECK("names: too long is cut at whole characters, the extension kept", strlen(lng.fileSystemRepresentation) <= 245 && [lng hasSuffix:@".pdf"] && [lng dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *u = uid();
    CHECK("records: only for a UUID", !MSBDSaveToRecord(@"../x", kMSBDSaveToInDesktop, nil, nil, 1) && !MSBDSaveToRecord(@"ptr-0x1", kMSBDSaveToInDesktop, nil, nil, 1) && MSBDSaveToRecord(u, kMSBDSaveToInDesktop, nil, nil, 1));
    CHECK("records: Downloads under its own name needs none", !MSBDSaveToRecord(u, kMSBDSaveToInDownloads, nil, nil, 1) && MSBDSaveToRecord(u, kMSBDSaveToInDownloads, nil, @"b.pdf", 1));
    CHECK("records: a folder needs its path, an unknown place is none", !MSBDSaveToRecord(u, kMSBDSaveToFolder, nil, nil, 1) && !MSBDSaveToRecord(u, kMSBDSaveToFolder, @"x/y", nil, 1) && !MSBDSaveToRecord(u, @"trash", nil, nil, 1) && !MSBDSaveToRecord(u, nil, nil, nil, 1));
    NSString *f = @"Do you want to download \"%@\"?";
    CHECK("the engine's question gives its name, another alert none", [MSBDSaveToAskedName(@"Do you want to download \"a \"b\".zip\"?", f) isEqualToString:@"a \"b\".zip"] && !MSBDSaveToAskedName(@"Not Enough Storage", f)
          && !MSBDSaveToAskedName(@"Do you want to download \"\"?", f) && !MSBDSaveToAskedName(@"x", @"%@") && !MSBDSaveToAskedName(nil, f) && !MSBDSaveToAskedName(@"x", nil));
    CHECK("the same file with a number is the same", MSBDSaveToSameName(@"a.zip", @"a.zip") && MSBDSaveToSameName(@"a.zip", @"a 2.zip") && MSBDSaveToSameName(@"a", @"a 13"));
    NSString *aid = @"11111111-2222-3333-4444-555555555555";
    NSDictionary *ar = MSBDSaveToWithAsked(MSBDSaveToRecord(aid, kMSBDSaveToInDesktop, nil, nil, 1), @"a.zip"), *an = MSBDSaveToWithAsked(MSBDSaveToRecord(aid, kMSBDSaveToInDesktop, nil, @"b.zip", 1), @"a.zip");
    CHECK("the app's own number goes: the Desktop gets the name that was shown", [MSBDSaveToFinalName(ar, @"a 2.zip") isEqualToString:@"a.zip"] && MSBDSaveToFinalName(ar, @"a.zip") == nil);
    CHECK("another name than the shown one stays, a typed one wins", MSBDSaveToFinalName(ar, @"c.zip") == nil && MSBDSaveToFinalName(ar, @"a 2.pdf") == nil && [MSBDSaveToFinalName(an, @"a 2.zip") isEqualToString:@"b.zip"] && MSBDSaveToFinalName(an, @"b.zip") == nil);
    CHECK("no shown name: as it is; in Downloads the app's number stays", MSBDSaveToFinalName(MSBDSaveToRecord(aid, kMSBDSaveToInDesktop, nil, nil, 1), @"a 2.zip") == nil && MSBDSaveToWithAsked(MSBDSaveToRecord(aid, kMSBDSaveToInDownloads, nil, @"b.zip", 1), @"a.zip")[@"asked"] == nil);
    CHECK("another file is not", !MSBDSaveToSameName(@"a.zip", @"ab.zip") && !MSBDSaveToSameName(@"a.zip", @"a x.zip") && !MSBDSaveToSameName(@"a.zip", @"a 2.pdf") && !MSBDSaveToSameName(@"a.zip", nil));
    NSArray *r = @[];
    for (int i = 0; i < 8; i++) r = MSBDSaveToRecents(r, [NSString stringWithFormat:@"/f/%d", i % 7], @"n");
    CHECK("recent places: newest first, each once, five at most", r.count == 5 && [r[0][@"p"] isEqualToString:@"/f/0"] && [[NSSet setWithArray:[r valueForKey:@"p"]] count] == 5);
    CHECK("recent places: a stored value of another kind is none", MSBDSaveToRecents(@"x", nil, nil).count == 0 && MSBDSaveToRecents(@[@1, @{ @"p": @"rel", @"n": @"n" }, @{ @"p": @"/a" }], nil, nil).count == 0);
    NSString *a = uid(), *b = uid();
    NSData *j = [NSJSONSerialization dataWithJSONObject:@[ @{ @"id": a, @"fileName": @"a.zip", @"relativePath": @"a.zip", @"state": @"active" }, @{ @"id": b, @"fileName": @"b", @"relativePath": @"b" },
        @{ @"id": uid(), @"relativePath": @"../../Library/x" }, @{ @"id": uid(), @"relativePath": @".." }, @{ @"id": @"zz", @"relativePath": @"c" }, @5 ] options:0 error:nil];
    NSDictionary *l = MSBDSaveToGeckoRead(j);
    CHECK("the engine's list: states, an old entry without one is completed, paths that lead out are left", l.count == 2 && [l[a][@"state"] isEqual:@"active"] && [l[b][@"state"] isEqual:@"completed"]);
    CHECK("a list that can't be read decides nothing", !MSBDSaveToGeckoRead(nil) && !MSBDSaveToGeckoRead([@"[{" dataUsingEncoding:NSUTF8StringEncoding]) && !MSBDSaveToGeckoRead([@"{}" dataUsingEncoding:NSUTF8StringEncoding]));
}

static void records(NSString *w) {
    NSString *box = mk(P(w, @"box")), *dl = mk(P(box, kMSBDSaveToGeckoFolder)), *out = mk(P(w, @"shared/Downloads")), *u = uid();
    double now = [NSDate date].timeIntervalSince1970;
    CHECK("a download without a record is left alone", !MSBDSaveToRecordComplete(box, u, P(dl, @"a.zip")) && !MSBDSaveToRecordPaths(box).count);
    CHECK("noted at its start", MSBDSaveToRecordWrite(box, MSBDSaveToRecord(u, kMSBDSaveToInDesktop, nil, nil, now)) && MSBDSaveToRecordPaths(box).count == 1);
    NSString *rp = MSBDSaveToRecordPath(box, u);
    CHECK("not complete: it waits, whatever lies in the folder", (put(P(dl, @"a.zip"), @"half"), MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToGecko, box) == MSBDSaveToWait));
    CHECK("complete: told once", MSBDSaveToRecordComplete(box, u, P(dl, @"a.zip")) && !MSBDSaveToRecordComplete(box, u, P(dl, @"b.zip")));
    CHECK("then it may be moved", MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToGecko, box) == MSBDSaveToMove);
    NSMutableDictionary *r = [MSBDSaveToRecordRead(rp) mutableCopy];
    r[@"file"] = P(dl, @"gone.zip");
    CHECK("the file is gone: nothing to do", MSBDSaveToCheck(r, MSBDSaveToGecko, box) == MSBDSaveToGone);
    mk(P(box, @"Library/x")); put(P(box, @"Library/x/cookies"), @"c"); mk(P(dl, @"sub")); put(P(dl, @"sub/s"), @"s"); put(P(out, @"o.zip"), @"o"); symlink(P(out, @"o.zip").fileSystemRepresentation, P(dl, @"link").fileSystemRepresentation);
    BOOL all = YES;
    for (NSString *f in @[P(box, @"Library/x/cookies"), P(dl, @"../../Library/x/cookies"), P(dl, @"sub/s"), P(dl, @"sub"), P(dl, @"link"), P(out, @"o.zip")]) { r[@"file"] = f; all &= MSBDSaveToCheck(r, MSBDSaveToGecko, box) == MSBDSaveToRefused; }
    CHECK("a web app moves only plain files of its own Downloads", all);
    r[@"file"] = P(out, @"o.zip");
    CHECK("Safari's file is outside its container", MSBDSaveToCheck(r, MSBDSaveToSafari, box) == MSBDSaveToMove && MSBDSaveToSafariFileReady(P(out, @"o.zip"), box));
    r[@"file"] = P(box, @"Library/x/cookies");
    CHECK("inside it: never, and not complete yet", MSBDSaveToCheck(r, MSBDSaveToSafari, box) == MSBDSaveToRefused && !MSBDSaveToSafariFileReady(P(box, @"Library/x/cookies"), box));
    CHECK("the two spellings of /var are one, a path that leads back in is refused", !MSBDSaveToSafariFileReady(@"/private/var/m/C/S/tmp/a", @"/var/m/C/S") && !MSBDSaveToSafariFileReady(@"/var/m/C/S/a", @"/private/var/m/C/S")
          && MSBDSaveToSafariFileReady(@"/private/var/m/C/S2/a", @"/var/m/C/S") && !MSBDSaveToSafariFileReady(@"/var/m/C/T/../S/a", @"/var/m/C/S"));
    CHECK("Safari's placeholder is not the file", !MSBDSaveToSafariFileReady(P(out, @"o.zip.download"), box) && !MSBDSaveToSafariFileReady(nil, box));
    CHECK("an app of neither kind moves nothing", MSBDSaveToCheck(r, MSBDSaveToNoApp, box) == MSBDSaveToRefused);
    put(P(P(box, kMSBDSaveToRecordFolder), @"x.plist"), @"junk"); put(MSBDSaveToRecordPath(box, uid()), @"junk");
    int read = 0; for (NSString *p in MSBDSaveToRecordPaths(box)) if (MSBDSaveToRecordRead(p)) read++;
    CHECK("a broken record is not a record", read == 1);
    NSString *other = uid(); [fm copyItemAtPath:rp toPath:MSBDSaveToRecordPath(box, other) error:nil];
    CHECK("a record under another id is not one", !MSBDSaveToRecordRead(MSBDSaveToRecordPath(box, other)));
    CHECK("old: a download that never ended goes after a month, a finished one never", MSBDSaveToRecordOld(MSBDSaveToRecord(u, kMSBDSaveToInDesktop, nil, nil, now - 31 * 86400), now)
          && !MSBDSaveToRecordOld(MSBDSaveToRecord(u, kMSBDSaveToInDesktop, nil, nil, now - 29 * 86400), now) && !MSBDSaveToRecordOld(@{ @"at": @0, @"file": @"/x" }, now));
    MSBDSaveToRecordDrop(box, u);
    CHECK("dropped", !there(rp));
}

static void files(NSString *w) {
    NSString *dl = mk(P(w, @"m/Downloads")), *desk = mk(P(w, @"m/Desktop"));
    NSError *e = nil; NSString *to;
    put(P(dl, @"a.zip"), @"one");
    to = move(P(dl, @"a.zip"), desk, nil, uid(), &e);
    CHECK("moved whole under its name", [to isEqualToString:P(desk, @"a.zip")] && [get(to) isEqualToString:@"one"] && !there(P(dl, @"a.zip")));
    put(P(dl, @"a.zip"), @"two");
    to = move(P(dl, @"a.zip"), desk, nil, uid(), &e);
    CHECK("a taken name gets 2, the first is untouched", [to isEqualToString:P(desk, @"a 2.zip")] && [get(to) isEqualToString:@"two"] && [get(P(desk, @"a.zip")) isEqualToString:@"one"]);
    put(P(dl, @"a.zip"), @"three");
    to = move(P(dl, @"a.zip"), desk, @"b.zip", uid(), &e);
    CHECK("under the name typed in the sheet", [to isEqualToString:P(desk, @"b.zip")] && [get(to) isEqualToString:@"three"]);
    put(P(dl, @"r.zip"), @"r");
    to = move(P(dl, @"r.zip"), dl, @"r2.zip", uid(), &e);
    CHECK("renamed where it is", [to isEqualToString:P(dl, @"r2.zip")] && [get(to) isEqualToString:@"r"] && !there(P(dl, @"r.zip")));
    // the name is taken between the look and the move
    put(P(dl, @"c.zip"), @"mine");
    __block int looks = 0;
    to = MSBDSaveToMoveFile(P(dl, @"c.zip"), desk, nil, uid(), YES, ^(NSString *d, NSString *n) { NSString *f = freeName(d, n); if (!looks++) put(f, @"theirs"); return f; }, &e);
    CHECK("a name taken at the last moment is never written over", [to isEqualToString:P(desk, @"c 2.zip")] && [get(P(desk, @"c.zip")) isEqualToString:@"theirs"] && [get(to) isEqualToString:@"mine"]);
    // refused and missing folders
    NSString *ro = mk(P(w, @"m/Locked")); chmod(ro.fileSystemRepresentation, 0555);
    put(P(dl, @"d.zip"), @"d"); e = nil;
    to = move(P(dl, @"d.zip"), ro, nil, uid(), &e);
    CHECK("a folder that can't be written to: the file stays, with a reason", !to && e && [get(P(dl, @"d.zip")) isEqualToString:@"d"] && !count(ro));
    chmod(ro.fileSystemRepresentation, 0755); e = nil;
    to = move(P(dl, @"d.zip"), P(w, @"m/None"), nil, uid(), &e);
    CHECK("a folder that is gone: the file stays, with a reason", !to && e && there(P(dl, @"d.zip")) && !there(P(w, @"m/None")));
    e = nil; to = move(P(dl, @"nothing.zip"), desk, nil, uid(), &e);
    CHECK("no file: an error, nothing made", !to && e);
    // two at once, same name, from two threads
    NSString *d1 = mk(P(w, @"m/one")), *d2 = mk(P(w, @"m/two")), *both = mk(P(w, @"m/both"));
    BOOL ok = YES;
    for (int i = 0; i < 40; i++) {
        put(P(d1, @"s.bin"), @"from one"); put(P(d2, @"s.bin"), @"from two");
        dispatch_apply(2, dispatch_get_global_queue(0, 0), ^(size_t k) { MSBDSaveToMoveFile(P(k ? d2 : d1, @"s.bin"), both, nil, uid(), NO, ^(NSString *d, NSString *n) { return freeName(d, n); }, NULL); });
        ok &= count(both) == (NSUInteger)(2 * (i + 1)) && !count(d1) && !count(d2);
    }
    CHECK("two at the same moment, 40 times: both are there, each time", ok);
    // a very large file: 6 GB, no byte of it is copied on the same volume
    int fd = open(P(dl, @"big.iso").fileSystemRepresentation, O_CREAT | O_RDWR, 0644); ftruncate(fd, 6LL << 30); pwrite(fd, "end", 3, (6LL << 30) - 3); close(fd);
    struct stat s1, s2; stat(P(dl, @"big.iso").fileSystemRepresentation, &s1);
    NSDate *t0 = [NSDate date];
    to = move(P(dl, @"big.iso"), desk, nil, uid(), &e);
    stat(to.fileSystemRepresentation, &s2);
    CHECK("6 GB: the same file under another name, at once", to && s1.st_ino == s2.st_ino && s2.st_size == 6LL << 30 && -t0.timeIntervalSinceNow < 2);
    unlink(to.fileSystemRepresentation);
    mk(P(dl, @"pack.pages")); put(P(dl, @"pack.pages/x"), @"x");
    to = move(P(dl, @"pack.pages"), desk, nil, uid(), &e);
    CHECK("a package (a folder) moves as one", to && [get(P(to, @"x")) isEqualToString:@"x"] && !there(P(dl, @"pack.pages")));
}

static void otherVolume(NSString *w, NSString *vol) {
    NSString *dl = mk(P(w, @"v/Downloads")), *u = uid(), *part = P(vol, MSBDSaveToPartName(u)), *to; NSError *e = nil;
    put(P(dl, @"a.zip"), @"over there"); put(part, @"half of an earlier try");
    to = move(P(dl, @"a.zip"), vol, nil, u, &e);
    CHECK("another volume: whole there, gone here, no half file left", [get(to) isEqualToString:@"over there"] && !there(P(dl, @"a.zip")) && !there(part));
    put(P(dl, @"a.zip"), @"second");
    to = move(P(dl, @"a.zip"), vol, nil, u, &e);
    CHECK("another volume: a taken name gets 2", [to isEqualToString:P(vol, @"a 2.zip")] && [get(P(vol, @"a.zip")) isEqualToString:@"over there"]);
    // full: more than the volume has
    struct statfs sf; statfs(vol.fileSystemRepresentation, &sf);
    size_t n = (size_t)(sf.f_bavail * sf.f_bsize) + (2 << 20);
    NSMutableData *d = [NSMutableData dataWithLength:n]; memset(d.mutableBytes, 7, n);
    [d writeToFile:P(dl, @"full.bin") atomically:NO];
    e = nil; NSUInteger before = count(vol);
    to = move(P(dl, @"full.bin"), vol, nil, u, &e);
    struct stat st;
    CHECK("another volume is full: the file stays whole, with a reason, nothing half there", !to && e && stat(P(dl, @"full.bin").fileSystemRepresentation, &st) == 0 && (size_t)st.st_size == n && count(vol) == before);
}

// Safari's file where SpringBoard may not look (iCloud Drive), played by a folder without any rights; and the app's own move.
static void ownMove(NSString *w) {
    NSString *box = mk(P(w, @"own/box")), *cloud = mk(P(w, @"own/cloud")), *desk = mk(P(w, @"own/desk")), *u = uid(), *f = P(cloud, @"a 2.zip"), *rp = MSBDSaveToRecordPath(box, u);
    put(f, @"mine");
    MSBDSaveToRecordWrite(box, MSBDSaveToWithAsked(MSBDSaveToRecord(u, kMSBDSaveToInDesktop, nil, nil, 1), @"a.zip"));
    MSBDSaveToRecordComplete(box, u, f);
    chmod(cloud.fileSystemRepresentation, 0);
    int safari = MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToSafari, box), web = MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToGecko, box);
    chmod(cloud.fileSystemRepresentation, 0755);
    CHECK("no access: Safari moves its own file, a web app's waits", safari == MSBDSaveToNoAccess && web == MSBDSaveToWait);
    CHECK("the story grows in the record, and only in one that is there", MSBDSaveToRecordAdd(box, u, @{ @"grant": @"x", @"dir": desk }) && [MSBDSaveToRecordRead(rp)[@"dir"] isEqualToString:desk]
          && [MSBDSaveToRecordRead(rp)[@"file"] isEqualToString:f] && !MSBDSaveToRecordAdd(box, uid(), @{ @"why": @"x" }));
    CHECK("the app has answered: nothing is moved again", (MSBDSaveToRecordAdd(box, u, @{ @"done": P(desk, @"a.zip") }), MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToSafari, box) == MSBDSaveToTold));
    NSMutableDictionary *m = [@{ @"v": @1, @"id": u, @"to": kMSBDSaveToFolder, @"folder": desk, @"at": @1, @"file": f, @"mark": [NSData data] } mutableCopy];
    MSBDSaveToRecordWrite(box, m);
    CHECK("the app has its own access to the folder: SpringBoard waits for it, until it says that this was not enough", MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToSafari, box) == MSBDSaveToWait
          && (MSBDSaveToRecordAdd(box, u, @{ @"tried": @YES }), MSBDSaveToCheck(MSBDSaveToRecordRead(rp), MSBDSaveToSafari, box) == MSBDSaveToMove));
    NSError *e = nil;
    put(P(desk, @"b.zip"), @"theirs"); put(P(desk, @"noext"), @"theirs");
    CHECK("free names as Finder's", [MSBDSaveToFreeName(desk, @"a.zip") isEqualToString:P(desk, @"a.zip")] && [MSBDSaveToFreeName(desk, @"b.zip") isEqualToString:P(desk, @"b 2.zip")] && [MSBDSaveToFreeName(desk, @"noext") isEqualToString:P(desk, @"noext 2")]);
    chmod(cloud.fileSystemRepresentation, 0555);   // (the rename is refused, and so is taking the file away)
    NSString *to = move(f, desk, @"a.zip", u, &e);
    BOOL kept = there(f);
    chmod(cloud.fileSystemRepresentation, 0755);
    CHECK("a refused rename becomes a copy: whole in the new place, nothing half there, and never lost", [get(to) isEqualToString:@"mine"] && kept && !there(P(desk, MSBDSaveToPartName(u))));
    chmod(desk.fileSystemRepresentation, 0555);
    e = nil; to = move(f, desk, @"c.zip", u, &e);
    chmod(desk.fileSystemRepresentation, 0755);
    CHECK("a folder that can't be written to: the file stays, with a reason", !to && e && [get(f) isEqualToString:@"mine"]);
}

// A new name in Safari's own Downloads: given to Safari's download before it starts. Fakes of the class, as read and changed.
@interface FakeDL : NSObject { @public NSString *_suggestedFilename; NSString *_shown; } @end
@implementation FakeDL
- (NSString *)filename { return _shown ?: _suggestedFilename; }
@end
@interface FakeSub : FakeDL @end
@implementation FakeSub @end
@interface FakeURL : NSObject { @public NSURL *_suggestedFilename; } @end
@implementation FakeURL
- (NSString *)filename { return _suggestedFilename.lastPathComponent; }
@end
static void nameFirst(void) {
    FakeDL *a = [FakeSub new];
    @autoreleasepool {
        a->_suggestedFilename = [NSMutableString stringWithString:@"one.zip"].copy;
        CHECK("Safari's download gets the new name before it starts", MSBDSaveToNameFirst(a, @"one.zip", [NSString stringWithFormat:@"my %@", @"file"]));
    }
    CHECK("with its own ending, and it stays", [a.filename isEqualToString:@"my file.zip"]);
    CHECK("a name that is none changes nothing", !MSBDSaveToNameFirst(a, @"my file.zip", @"  ") && !MSBDSaveToNameFirst(a, @"my file.zip", nil) && [a.filename isEqualToString:@"my file.zip"]);
    CHECK("the field holds something else than the name shown: hands off", !MSBDSaveToNameFirst(a, @"else.zip", @"x") && [a->_suggestedFilename isEqualToString:@"my file.zip"]);
    FakeDL *b = [FakeDL new]; b->_suggestedFilename = b->_shown = @"b.zip";
    CHECK("Safari still shows the old name: put back", !MSBDSaveToNameFirst(b, @"b.zip", @"x") && [b->_suggestedFilename isEqualToString:@"b.zip"]);
    FakeURL *c = [FakeURL new]; c->_suggestedFilename = [NSURL fileURLWithPath:@"/c.zip"];
    CHECK("another kind of field, or none: hands off", !MSBDSaveToNameFirst(c, @"c.zip", @"x") && [c.filename isEqualToString:@"c.zip"] && !MSBDSaveToNameFirst([NSObject new], @"c.zip", @"x") && !MSBDSaveToNameFirst(nil, @"c.zip", @"x"));
}

int main(int argc, char **argv) { @autoreleasepool {
    fm = [NSFileManager defaultManager];
    if (argc < 2) return 2;
    NSString *w = @(argv[1]);
    rules(); records(w); files(w); ownMove(w); nameFirst();
    if (argc > 2) otherVolume(w, @(argv[2]));
    printf("%s: %d failed\n", bad ? "FAIL" : "ALL PASS", bad);
    return bad ? 1 : 0;
} }
