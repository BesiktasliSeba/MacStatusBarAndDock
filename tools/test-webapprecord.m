// test-webapprecord.m -- Mac test of the web apps' record and request / answer (common/WebAppRecord.h, 1.9.0 WA0): a record round trip through a
// real file (write in place, read back the same), who is a web app (id AND path of one entry, exactly: no prefix, no other spelling), the bundle
// on disk (a real folder in its own place, never a link, with the folder itself behind a link as /var/jb is), reading refuses links, others'
// files, group- or world-writable files, oversized and malformed records, and one bad entry refuses the whole record; ids never reused; the
// requests the root helper accepts, and the answer to our own request only.
#import <Foundation/Foundation.h>
#ifdef WREC_HEADER   // (test-webapprecord.sh: a made-to-fail copy of WebAppRecord.h)
#include WREC_HEADER
#else
#include "../common/WebAppRecord.h"
#endif

static int fails = 0, checks = 0;
static void ok(NSString *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what.UTF8String); } }

static NSString *const kA = @"local.webapp.0123456789abcdef", *const kB = @"local.webapp.fedcba9876543210";
static NSString *const kRID = @"0123456789abcdef0123456789abcdef";
static NSMutableDictionary *Entry(NSString *appID, NSString *url) {
    NSString *start = MSBDWebAppStartURL(url, NULL, NULL);
    return [@{ @"id": appID, @"path": MSBDWebAppPathForID(appID), @"name": @"Wikipedia", @"engine": @"gecko", @"startURL": start,
               @"scope": MSBDWebAppScopeFor(start), @"created": @1765670400 } mutableCopy];
}
static NSDictionary *Rec(NSArray *apps, NSArray *retired) { return @{ @"version": @1, @"apps": apps, @"retired": retired ?: @[] }; }
static NSDictionary *With(NSDictionary *e, NSString *k, id v) { NSMutableDictionary *m = [e mutableCopy]; if (v) m[k] = v; else [m removeObjectForKey:k]; return m; }
static void WriteRaw(NSString *path, NSData *d, mode_t mode) { [d writeToFile:path atomically:NO]; chmod(path.fileSystemRepresentation, mode); }

int main(void) {
    @autoreleasepool {
        NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"twrec.%d", getpid()]];
        [[NSFileManager defaultManager] createDirectoryAtPath:tmp withIntermediateDirectories:YES attributes:nil error:NULL];
        NSString *why = nil;

        // ---- entries and the record ---------------------------------------------------------------------------------------------------------
        NSDictionary *a = Entry(kA, @"https://en.wikipedia.org/wiki/Main_Page"), *b = Entry(kB, @"https://www.bbc.co.uk/news");
        NSDictionary *rec = Rec(@[a, b], @[@"local.webapp.1111111111111111"]);
        ok(@"a good record is accepted", MSBDWebAppRecordFrom(rec, &why) != nil);
        if (why) printf("  (why: %s)\n", why.UTF8String);
        ok(@"the empty record is a good record", MSBDWebAppRecordFrom(MSBDWebAppRecordEmpty(), NULL) != nil);
        ok(@"an entry with a skin pack { id, version }", MSBDWebAppEntryValid(With(a, @"pack", @{ @"id": @"wikipedia", @"version": @3 }), NULL));
        struct { NSString *what; id entry; } badEntries[] = {
            { @"a key the tool never writes", With(a, @"trust", @YES) },
            { @"an id outside the web app form", With(With(a, @"id", @"com.besiktasliseba.webapp.0123456789abcdef"), @"path", @"/var/jb/Applications/com.besiktasliseba.webapp.0123456789abcdef.app") },
            { @"a path of another id", With(a, @"path", MSBDWebAppPathForID(kB)) },
            { @"a path with a trailing slash", With(a, @"path", [MSBDWebAppPathForID(kA) stringByAppendingString:@"/"]) },
            { @"a path in /private/var spelling", With(a, @"path", [@"/private" stringByAppendingString:MSBDWebAppPathForID(kA)]) },
            { @"a path in another folder", With(a, @"path", [NSString stringWithFormat:@"/Applications/%@.app", kA]) },
            { @"a path with .. in it", With(a, @"path", [NSString stringWithFormat:@"/var/jb/Applications/x/../%@.app", kA]) },
            { @"an empty name", With(a, @"name", @"  ") },
            { @"a name with a newline", With(a, @"name", @"Wiki\npedia") },
            { @"a name over 64 characters", With(a, @"name", [@"" stringByPaddingToLength:65 withString:@"x" startingAtIndex:0]) },
            { @"an engine other than gecko / webkit", With(a, @"engine", @"blink") },
            { @"an http: start address", With(a, @"startURL", @"http://en.wikipedia.org/") },
            { @"a start address not in the tool's form", With(a, @"startURL", @"https://EN.wikipedia.org/") },
            { @"a start address outside the scope", With(a, @"startURL", @"https://evil.com/") },
            { @"a scope entry the tool never writes", With(a, @"scope", @[@"https://*.org/"]) },
            { @"no scope", With(a, @"scope", @[]) },
            { @"no creation time", With(a, @"created", nil) },
            { @"a pack without a version", With(a, @"pack", @{ @"id": @"wikipedia" }) },
            { @"a pack id with capitals", With(a, @"pack", @{ @"id": @"Wikipedia", @"version": @1 }) },
            { @"a pack version 0", With(a, @"pack", @{ @"id": @"wikipedia", @"version": @0 }) },
            { @"not a dictionary", @"entry" },
        };
        for (size_t i = 0; i < sizeof badEntries / sizeof *badEntries; i++) {
            NSString *w = nil;
            ok([NSString stringWithFormat:@"entry refused: %@", badEntries[i].what], !MSBDWebAppEntryValid(badEntries[i].entry, &w) && w.length);
            ok([NSString stringWithFormat:@"  ... and one such entry refuses the whole record: %@", badEntries[i].what], !MSBDWebAppRecordFrom(Rec(@[a, badEntries[i].entry], nil), NULL));
        }
        ok(@"record refused: two entries with one id", !MSBDWebAppRecordFrom(Rec(@[a, a], nil), NULL));
        ok(@"record refused: a retired id among the apps (ids are never reused)", !MSBDWebAppRecordFrom(Rec(@[a], @[kA]), NULL));
        ok(@"record refused: a retired id listed twice, or not an id", !MSBDWebAppRecordFrom(Rec(@[a], @[kB, kB]), NULL) && !MSBDWebAppRecordFrom(Rec(@[a], @[@"x"]), NULL));
        ok(@"record refused: version 2, a key of its own, not a dictionary",
           !MSBDWebAppRecordFrom(@{ @"version": @2, @"apps": @[] }, NULL) && !MSBDWebAppRecordFrom(@{ @"version": @1, @"apps": @[], @"x": @1 }, NULL) && !MSBDWebAppRecordFrom(@[], NULL));
        NSMutableArray *many = [NSMutableArray array];
        for (int i = 0; i < 65; i++) [many addObject:Entry([NSString stringWithFormat:@"local.webapp.%016x", i], @"https://example.com/")];
        ok(@"record refused: more than 64 apps", !MSBDWebAppRecordFrom(Rec(many, nil), NULL));
        [many removeLastObject];
        ok(@"  ... 64 are fine", MSBDWebAppRecordFrom(Rec(many, nil), NULL) != nil);

        // ---- who is a web app -------------------------------------------------------------------------------------------------------------
        NSString *pa = MSBDWebAppPathForID(kA);
        ok(@"id + path of one entry: a web app", MSBDWebAppRecordHas(rec, kA, pa));
        ok(@"  ... the kernel's /private/var spelling and a trailing slash are the same path", MSBDWebAppRecordHas(rec, kA, [@"/private" stringByAppendingString:pa])
           && MSBDWebAppRecordHas(rec, kA, [pa stringByAppendingString:@"/"]));
        ok(@"id of one entry + path of another: not a web app", !MSBDWebAppRecordHas(rec, kA, MSBDWebAppPathForID(kB)));
        ok(@"a path below the bundle, or the bundle path with more after it: not a web app (no prefix)",
           !MSBDWebAppRecordHas(rec, kA, [pa stringByAppendingString:@"/PlugIns/Reynard Helper.appex"]) && !MSBDWebAppRecordHas(rec, kA, [pa stringByAppendingString:@"x"])
           && !MSBDWebAppRecordHas(rec, kA, [pa substringToIndex:pa.length - 1]));
        ok(@"an id that only starts like one, or in other case: not a web app",
           !MSBDWebAppRecordHas(rec, [kA substringToIndex:kA.length - 1], pa) && !MSBDWebAppRecordHas(rec, kA.uppercaseString, pa) && !MSBDWebAppRecordHas(rec, [kA stringByAppendingString:@".Helper"], pa));
        ok(@"a path with . or .. in it: not a web app", !MSBDWebAppRecordHas(rec, kA, [NSString stringWithFormat:@"/var/jb/Applications/./%@.app", kA])
           && !MSBDWebAppRecordHas(rec, kA, [NSString stringWithFormat:@"/var/jb/Applications/x/../%@.app", kA]));
        ok(@"a retired id is not a web app", !MSBDWebAppRecordHas(rec, @"local.webapp.1111111111111111", MSBDWebAppPathForID(@"local.webapp.1111111111111111")));
        NSDictionary *r2 = MSBDWebAppRecordRemoving(rec, kA, &why);
        ok(@"removing an app retires its id", r2 && !MSBDWebAppEntryForID(r2, kA) && [r2[@"retired"] containsObject:kA] && MSBDWebAppEntryForID(r2, kB));
        ok(@"  ... and the id can't come back", !MSBDWebAppRecordAdding(r2, a, NULL));
        ok(@"removing an id that is not there: refused", !MSBDWebAppRecordRemoving(rec, @"local.webapp.2222222222222222", NULL));
        NSString *nid = MSBDWebAppRecordNewID(rec);
        ok(@"a new id is not among the apps or the retired ids", MSBDWebAppIsID(nid) && !MSBDWebAppEntryForID(rec, nid) && ![rec[@"retired"] containsObject:nid]);
        NSDictionary *r3 = MSBDWebAppRecordAdding(MSBDWebAppRecordEmpty(), Entry(nid, @"wikipedia.org"), &why);
        ok(@"adding an entry to the empty record", r3 && MSBDWebAppRecordHas(r3, nid, MSBDWebAppPathForID(nid)));

        // ---- the record on disk -----------------------------------------------------------------------------------------------------------
        NSString *rf = [tmp stringByAppendingPathComponent:@"webapps.plist"];
        ok(@"write: the record lands in place", MSBDWebAppRecordWrite(rec, rf.fileSystemRepresentation, &why));
        struct stat st; lstat(rf.fileSystemRepresentation, &st);
        ok(@"  ... a regular file, mode 0644", S_ISREG(st.st_mode) && (st.st_mode & 07777) == 0644);
        NSArray *left = [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:tmp error:NULL] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH '.webapps'"]];
        ok(@"  ... no temporary file left", left.count == 0);
        NSDictionary *back = MSBDWebAppRecordRead(rf.fileSystemRepresentation, getuid(), &why);
        ok(@"round trip: read back the same record", [back isEqual:rec]);
        ok(@"write refuses a bad record (and leaves the file as it was)", !MSBDWebAppRecordWrite(Rec(@[a, a], nil), rf.fileSystemRepresentation, NULL)
           && [MSBDWebAppRecordRead(rf.fileSystemRepresentation, getuid(), NULL) isEqual:rec]);
        ok(@"no record file: no web apps (the empty record)", [MSBDWebAppRecordRead([tmp stringByAppendingPathComponent:@"none.plist"].fileSystemRepresentation, getuid(), NULL) isEqual:MSBDWebAppRecordEmpty()]);
        ok(@"read refuses a file of another owner (root's on the iPad)", !MSBDWebAppRecordRead(rf.fileSystemRepresentation, getuid() + 1, &why) && why.length);
        NSString *link = [tmp stringByAppendingPathComponent:@"link.plist"];
        symlink(rf.fileSystemRepresentation, link.fileSystemRepresentation);
        why = nil;
        ok(@"read refuses a link to a good record", !MSBDWebAppRecordRead(link.fileSystemRepresentation, getuid(), &why) && [why containsString:@"link"]);
        NSString *gw = [tmp stringByAppendingPathComponent:@"gw.plist"];
        WriteRaw(gw, [NSData dataWithContentsOfFile:rf], 0664);
        ok(@"read refuses a group-writable record", !MSBDWebAppRecordRead(gw.fileSystemRepresentation, getuid(), NULL));
        WriteRaw(gw, [NSData dataWithContentsOfFile:rf], 0646);
        ok(@"read refuses a world-writable record", !MSBDWebAppRecordRead(gw.fileSystemRepresentation, getuid(), NULL));
        WriteRaw(gw, [@"not a property list" dataUsingEncoding:NSUTF8StringEncoding], 0644);
        ok(@"read refuses a malformed record", !MSBDWebAppRecordRead(gw.fileSystemRepresentation, getuid(), NULL));
        WriteRaw(gw, [NSPropertyListSerialization dataWithPropertyList:Rec(@[a, With(b, @"engine", @"x")], nil) format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL], 0644);
        ok(@"read refuses a record with one bad entry (never half a list)", !MSBDWebAppRecordRead(gw.fileSystemRepresentation, getuid(), NULL));
        WriteRaw(gw, [NSMutableData dataWithLength:300 * 1024], 0644);
        ok(@"read refuses a record over 256 KB", !MSBDWebAppRecordRead(gw.fileSystemRepresentation, getuid(), NULL));
        mkdir([tmp stringByAppendingPathComponent:@"dir.plist"].fileSystemRepresentation, 0755);
        ok(@"read refuses a folder", !MSBDWebAppRecordRead([tmp stringByAppendingPathComponent:@"dir.plist"].fileSystemRepresentation, getuid(), NULL));

        // ---- the bundle on disk -----------------------------------------------------------------------------------------------------------
        NSString *apps = [tmp stringByAppendingPathComponent:@"Applications"], *elsewhere = [tmp stringByAppendingPathComponent:@"elsewhere"];
        NSString *appsLink = [tmp stringByAppendingPathComponent:@"jb-Applications"];   // the folder behind a link, as /var/jb is
        [[NSFileManager defaultManager] createDirectoryAtPath:[apps stringByAppendingPathComponent:[kA stringByAppendingString:@".app"]] withIntermediateDirectories:YES attributes:nil error:NULL];
        [[NSFileManager defaultManager] createDirectoryAtPath:[elsewhere stringByAppendingPathComponent:@"X.app"] withIntermediateDirectories:YES attributes:nil error:NULL];
        symlink(apps.fileSystemRepresentation, appsLink.fileSystemRepresentation);
        symlink([elsewhere stringByAppendingPathComponent:@"X.app"].fileSystemRepresentation, [apps stringByAppendingPathComponent:[kB stringByAppendingString:@".app"]].fileSystemRepresentation);
        NSString *kC = @"local.webapp.cccccccccccccccc";
        [@"x" writeToFile:[apps stringByAppendingPathComponent:[kC stringByAppendingString:@".app"]] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        ok(@"bundle: a real folder in its own place", MSBDWebAppBundleIsReal(apps.fileSystemRepresentation, kA, &why));
        ok(@"bundle: the folder itself behind a link (as /var/jb) is fine", MSBDWebAppBundleIsReal(appsLink.fileSystemRepresentation, kA, &why));
        why = nil;
        ok(@"bundle refused: a link to a folder elsewhere", !MSBDWebAppBundleIsReal(apps.fileSystemRepresentation, kB, &why) && why.length);
        ok(@"bundle refused: a file, not a folder", !MSBDWebAppBundleIsReal(apps.fileSystemRepresentation, kC, NULL));
        ok(@"bundle refused: not there, or not an id", !MSBDWebAppBundleIsReal(apps.fileSystemRepresentation, @"local.webapp.dddddddddddddddd", NULL)
           && !MSBDWebAppBundleIsReal(apps.fileSystemRepresentation, @"../elsewhere/X", NULL));

        // ---- requests and answers ---------------------------------------------------------------------------------------------------------
        NSTimeInterval now = 1765670400;
        NSString *rid = nil, *verb = nil; NSDictionary *args = nil;
        ok(@"request: add with a name and an address", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"add", @"at": @(now), @"args": @{ @"url": @"wikipedia.org", @"name": @"Wikipedia" } }, now, &rid, &verb, &args, &why)
           && [rid isEqualToString:kRID] && [verb isEqualToString:@"add"] && [args[@"url"] isEqualToString:@"wikipedia.org"]);
        ok(@"request: remove one web app", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"remove", @"at": @(now), @"args": @{ @"app": kA } }, now, NULL, NULL, NULL, NULL));
        ok(@"request: icon from the inbox", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"png": @kMSBDWebAppIconInbox "/0123456789abcdef0123456789abcdef.png" } }, now, NULL, NULL, NULL, NULL));
        ok(@"WA6 request: the site's own icon (Use the Website's Icon; SpringBoard's own ask)", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"site" } }, now, NULL, NULL, NULL, NULL)
           && MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"site-auto" } }, now, NULL, NULL, NULL, NULL));
        ok(@"291d request: SpringBoard's ask once the app has ended (the new icon registered)", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"pending" } }, now, NULL, NULL, NULL, NULL));
        {   // (WA6: the PNG header root reads instead of the picture: a square of its size, 16...1024, 67 B...1 MB)
            uint8_t b[80] = { 0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13, 'I', 'H', 'D', 'R', 0, 0, 0, 167, 0, 0, 0, 167, 8, 2, 0, 0, 0 };
            NSData *good = [NSData dataWithBytes:b length:sizeof b];
            ok(@"WA6: a 167 px square PNG's header reads 167", MSBDWebAppPNGSquareSide(good) == 167);
            uint8_t w[80]; memcpy(w, b, sizeof b); w[23] = 166;
            ok(@"WA6: a picture that is not square: -1", MSBDWebAppPNGSquareSide([NSData dataWithBytes:w length:sizeof w]) == -1);
            memcpy(w, b, sizeof b); w[1] = 'G';
            ok(@"WA6: not a PNG: -1", MSBDWebAppPNGSquareSide([NSData dataWithBytes:w length:sizeof w]) == -1);
            memcpy(w, b, sizeof b); w[18] = 0x10; w[22] = 0x10;
            ok(@"WA6: a side over 1024 px: -1", MSBDWebAppPNGSquareSide([NSData dataWithBytes:w length:sizeof w]) == -1);
            ok(@"WA6: a file over 1 MB: -1", MSBDWebAppPNGSquareSide([NSMutableData dataWithLength:2 * 1024 * 1024]) == -1 && MSBDWebAppPNGSquareSide([good subdataWithRange:NSMakeRange(0, 40)]) == -1);
            NSMutableData *big = [good mutableCopy]; [big setLength:kMSBDWebAppIconMaxBytes + 1];
            ok(@"WA6: a good header in a file over 1 MB: -1", MSBDWebAppPNGSquareSide(big) == -1);
            ok(@"WA6: the bundle's file names and the inbox's sizes", [MSBDWebAppIconFileFor(120) isEqualToString:@"WebAppIcon60x60@2x.png"] && [MSBDWebAppIconFileFor(167) isEqualToString:@"WebAppIcon83.5x83.5@2x~ipad.png"]
               && [MSBDWebAppInboxIconFor(@"/x/0123.png", 152) isEqualToString:@"/x/0123-152.png"] && [MSBDWebAppInboxIconFor(@"/x/0123.png", 167) isEqualToString:@"/x/0123.png"]);
        }
        ok(@"request: list, reconcile, probe without arguments", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"list", @"at": @(now) }, now, NULL, NULL, NULL, NULL)
           && MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"reconcile", @"at": @(now) }, now, NULL, NULL, NULL, NULL) && MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"probe", @"at": @(now), @"args": @{} }, now, NULL, NULL, NULL, NULL));
        struct { NSString *what; NSDictionary *req; } badReqs[] = {
            { @"an unknown verb", @{ @"id": kRID, @"verb": @"run", @"at": @(now) } },
            { @"a key of its own", @{ @"id": kRID, @"verb": @"list", @"at": @(now), @"x": @1 } },
            { @"too old", @{ @"id": kRID, @"verb": @"list", @"at": @(now - 121) } },
            { @"from the future", @{ @"id": kRID, @"verb": @"list", @"at": @(now + 60) } },
            { @"list with arguments", @{ @"id": kRID, @"verb": @"list", @"at": @(now), @"args": @{ @"x": @1 } } },
            { @"add with a javascript: address", @{ @"id": kRID, @"verb": @"add", @"at": @(now), @"args": @{ @"url": @"javascript:alert(1)", @"name": @"X" } } },
            { @"add without a name", @{ @"id": kRID, @"verb": @"add", @"at": @(now), @"args": @{ @"url": @"wikipedia.org" } } },
            { @"add with a third argument", @{ @"id": kRID, @"verb": @"add", @"at": @(now), @"args": @{ @"url": @"wikipedia.org", @"name": @"W", @"engine": @"webkit" } } },
            { @"remove with a non-id", @{ @"id": kRID, @"verb": @"remove", @"at": @(now), @"args": @{ @"app": @"com.apple.mobilesafari" } } },
            { @"icon outside the inbox", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"png": @"/var/mobile/x.png" } } },
            { @"icon with .. in its path", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"png": @kMSBDWebAppIconInbox "/../0123456789abcdef0123456789abcd.png" } } },
            { @"452: links look (the root helper's own word)", @{ @"id": kRID, @"verb": @"links", @"at": @(now), @"args": @{ @"do": @"look" } } },
            { @"452: links without on or off", @{ @"id": kRID, @"verb": @"links", @"at": @(now) } },
            { @"args not a dictionary", @{ @"id": kRID, @"verb": @"list", @"at": @(now), @"args": @[] } },
            { @"WA6: icon from somewhere that isn't the site", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"web" } } },
            { @"291d: a pending registration with a picture as well", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"pending", @"png": @kMSBDWebAppIconInbox "/0123456789abcdef0123456789abcdef.png" } } },
            { @"WA6: icon with both a picture and the site", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": kA, @"from": @"site", @"png": @kMSBDWebAppIconInbox "/0123456789abcdef0123456789abcdef.png" } } },
            { @"WA6: the site's icon of a non-id", @{ @"id": kRID, @"verb": @"icon", @"at": @(now), @"args": @{ @"app": @"com.apple.Preferences", @"from": @"site" } } },
        };
        for (size_t i = 0; i < sizeof badReqs / sizeof *badReqs; i++) {
            rid = nil; why = nil;
            ok([NSString stringWithFormat:@"request refused and answered (its id kept, a reason): %@", badReqs[i].what],
               !MSBDWebAppRequestFrom(badReqs[i].req, now, &rid, NULL, NULL, &why) && [rid isEqualToString:kRID] && why.length);
        }
        rid = @"x";
        ok(@"not a request at all (no good id): ignored, nobody answered", !MSBDWebAppRequestFrom(@{ @"id": @"ABC", @"verb": @"list", @"at": @(now) }, now, &rid, NULL, NULL, NULL) && rid == nil);
        NSData *ans = MSBDWebAppAnswerData(kRID, @"ok: added\nsecond line");
        ok(@"answer: our request's line, one line", [MSBDWebAppAnswerLine(ans, kRID) isEqualToString:@"ok: added second line"]);
        ok(@"answer: another request's answer is not ours", MSBDWebAppAnswerLine(ans, @"fedcba9876543210fedcba9876543210") == nil);
        ok(@"answer: an empty line is no answer", MSBDWebAppAnswerLine(MSBDWebAppAnswerData(kRID, @""), kRID) == nil);

        // the prefilled Add link (WA3): round trip, only link-safe characters, refusals
        NSString *addr = nil, *nm = nil;
        NSString *alink = MSBDWebAppAddLink(@"https://en.wikipedia.org/wiki/Main_Page?a=1&b=2#x", @"Wikipédia & co");
        NSString *path = [alink substringFromIndex:[@"prefs:root=MAC_STATUS_BAR&path=" length]];
        ok(@"add link: round trip of an address with & = ? # and a name with an accent", MSBDWebAppAddFromPath(path, &addr, &nm)
           && [addr isEqualToString:@"https://en.wikipedia.org/wiki/Main_Page?a=1&b=2#x"] && [nm isEqualToString:@"Wikipédia & co"]);
        ok(@"add link: only [A-Za-z0-9_-] after the prefix", [[path substringFromIndex:13] rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"] invertedSet]].location == NSNotFound);
        ok(@"add link: another path is not an add", !MSBDWebAppAddFromPath(@"WEB_APPS", &addr, &nm) && !MSBDWebAppAddFromPath(@"GO_APPS/ADD-QQ", &addr, &nm) && addr == nil);
        ok(@"add link: a character outside base64url refused", !MSBDWebAppAddFromPath(@"WEB_APPS/ADD-ab%2Fc", &addr, &nm));
        {   // 314 (review 311 S6): a sheet a link fills in shows the address as the web app opens it and names its host ("xn--" for international letters)
            NSString *note = nil, *a2 = MSBDWebAppLinkSheetAddress(@"https://\u0430pple.com/login", &note);
            ok(@"314 S6: a look-alike (Cyrillic a) address: shown as https://xn--..., its host named with 'international letters'",
               [a2 hasPrefix:@"https://xn--"] && [a2 hasSuffix:@".com/login"] && [note containsString:@"xn--"] && [note containsString:@"international letters"]);
            a2 = MSBDWebAppLinkSheetAddress(@"http://apple.com-login-verify.example.net/x?a=1", &note);
            ok(@"314 S6: a long look-alike host: shown in full (https), named", [a2 isEqualToString:@"https://apple.com-login-verify.example.net/x?a=1"]
               && [note isEqualToString:@"Website: apple.com-login-verify.example.net"]);
            a2 = MSBDWebAppLinkSheetAddress(@"example.com", &note);
            ok(@"314 S6: a plain address: as the web app opens it", [a2 isEqualToString:@"https://example.com/"] && [note isEqualToString:@"Website: example.com"]);
            a2 = MSBDWebAppLinkSheetAddress(@"javascript:alert(1)", &note);
            ok(@"314 S6: no website's address: left as the link had it, no host named (Add says why)", [a2 isEqualToString:@"javascript:alert(1)"] && note == nil);
        }
        ok(@"add link: no newline inside: refused", !MSBDWebAppAddFromPath(@"WEB_APPS/ADD-YWJj", &addr, &nm));
        // 291g (S6b): base64's padding, as a link made elsewhere may carry it -- "=" or "%3D" (either case), at most two, at the end -- read too
        NSString *cat = @"WEB_APPS/ADD-Q2F0Cmh0dHBzOi8vZW4ud2lraXBlZGlhLm9yZy93aWtpL0NhdA";   // ("Cat\nhttps://en.wikipedia.org/wiki/Cat", the 17.5.1 row's link)
        ok(@"S6b: the unpadded link (as the tweak makes it)", MSBDWebAppAddFromPath(cat, &addr, &nm) && [nm isEqualToString:@"Cat"] && [addr isEqualToString:@"https://en.wikipedia.org/wiki/Cat"]);
        for (NSString *pad in @[@"==", @"%3D%3D", @"%3d%3d", @"=%3D"]) {
            addr = nil; nm = nil;
            ok([NSString stringWithFormat:@"S6b: padded with %@: read the same", pad], MSBDWebAppAddFromPath([cat stringByAppendingString:pad], &addr, &nm)
               && [nm isEqualToString:@"Cat"] && [addr isEqualToString:@"https://en.wikipedia.org/wiki/Cat"]);
        }
        NSString *ap = [path stringByAppendingString:@"="];   // (one padding character more than the link needs: still its bytes, or refused -- never another link)
        addr = nil; nm = nil;
        ok(@"S6b: one padding character on any link: its own name and address or refused", !MSBDWebAppAddFromPath(ap, &addr, &nm) || [nm isEqualToString:@"Wikipédia & co"]);
        ok(@"S6b: three padding characters refused", !MSBDWebAppAddFromPath([cat stringByAppendingString:@"==="], &addr, &nm));
        ok(@"S6b: padding inside the link refused", !MSBDWebAppAddFromPath(@"WEB_APPS/ADD-Q2F0=Cmh0dHBzOi8vZW4ud2lraXBlZGlhLm9yZy93aWtpL0NhdA", &addr, &nm));
        ok(@"S6b: a padded Add to Dock link read too", MSBDWebAppDockFromPath(@"WEB_APPS/DOCK-Q2F0Cmh0dHBzOi8vZW4ud2lraXBlZGlhLm9yZy93aWtpL0NhdA%3D%3D", &addr, &nm) && [nm isEqualToString:@"Cat"]);
        ok(@"S6b: the links the tweak makes still carry no padding", [MSBDWebAppAddLink(@"https://en.wikipedia.org/wiki/Cat", @"Cat") hasSuffix:@"ADD-Q2F0Cmh0dHBzOi8vZW4ud2lraXBlZGlhLm9yZy93aWtpL0NhdA"]);
        ok(@"add link: a name with a newline is never made", MSBDWebAppAddLink(@"https://a.example", @"a\nb") == nil);
        ok(@"add link: too long is never made", MSBDWebAppAddLink([@"https://a.example/" stringByPaddingToLength:3000 withString:@"x" startingAtIndex:0], @"A") == nil);

        // WA4: Keep Running / Block Trackers -- the two optional keys, the `set` request, the setting change, the SiteMode dictionary
        ok(@"WA4: keepRunning YES and blockTrackers strict / off are good entry keys", MSBDWebAppEntryValid(With(With(a, @"keepRunning", @YES), @"blockTrackers", @"strict"), NULL)
           && MSBDWebAppEntryValid(With(a, @"blockTrackers", @"off"), NULL));
        ok(@"WA4: keepRunning NO (the default is no key) refused", !MSBDWebAppEntryValid(With(a, @"keepRunning", @NO), NULL));
        ok(@"WA4: keepRunning as a string refused", !MSBDWebAppEntryValid(With(a, @"keepRunning", @"on"), NULL));
        ok(@"WA4: blockTrackers standard (the default is no key) or custom refused", !MSBDWebAppEntryValid(With(a, @"blockTrackers", @"standard"), NULL)
           && !MSBDWebAppEntryValid(With(a, @"blockTrackers", @"custom"), NULL));
        ok(@"WA4: settings the verb takes", MSBDWebAppSettingValid(@"keepRunning", @"on") && MSBDWebAppSettingValid(@"keepRunning", @"off")
           && MSBDWebAppSettingValid(@"blockTrackers", @"standard") && MSBDWebAppSettingValid(@"blockTrackers", @"strict") && MSBDWebAppSettingValid(@"blockTrackers", @"off"));
        ok(@"WA4: settings the verb refuses", !MSBDWebAppSettingValid(@"keepRunning", @"yes") && !MSBDWebAppSettingValid(@"blockTrackers", @"custom")
           && !MSBDWebAppSettingValid(@"name", @"x") && !MSBDWebAppSettingValid(@"keepRunning", @1) && !MSBDWebAppSettingValid(nil, @"on"));
        ok(@"570: the verb takes notifications on / off, nothing else", MSBDWebAppSettingValid(@"notifications", @"on") && MSBDWebAppSettingValid(@"notifications", @"off") && !MSBDWebAppSettingValid(@"notifications", @"strict"));
        ok(@"570: and the record never does (a version from before would refuse the whole record)", MSBDWebAppRecordSetting(rec, kA, @"notifications", @"on", &why) == nil && [why isEqual:@"not a web app setting"] && !MSBDWebAppEntryValid(With(a, @"notifications", @YES), NULL));
        NSDictionary *own = MSBDWebAppOwnSetting(@{ @"template": @"t" }, YES);
        ok(@"570: the switch in the bundle's own dictionary: on, and off as no key, the rest kept", [own isEqual:(@{ @"template": @"t", @"notifications": @YES })] && [MSBDWebAppOwnSetting(own, NO) isEqual:@{ @"template": @"t" }] && [MSBDWebAppOwnSetting(@"x", YES) isEqual:@{ @"notifications": @YES }]);
        ok(@"570: read back: only a true boolean is on", MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": own }) && !MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": @{ @"notifications": @1 } }) && !MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": @{ @"notifications": @NO } }) && !MSBDWebAppInfoNotifies(@{ @"notifications": @YES }) && !MSBDWebAppInfoNotifies(nil));
        NSDictionary *rk = MSBDWebAppRecordSetting(rec, kA, @"keepRunning", @"on", &why);
        ok(@"WA4: keep running on: the entry has keepRunning YES, the other entry unchanged", [MSBDWebAppEntryForID(rk, kA)[@"keepRunning"] isEqual:@YES]
           && [MSBDWebAppEntryForID(rk, kB) isEqual:b] && [rk[@"retired"] isEqual:rec[@"retired"]]);
        NSDictionary *rk2 = MSBDWebAppRecordSetting(MSBDWebAppRecordSetting(rk, kA, @"blockTrackers", @"strict", NULL), kA, @"keepRunning", @"off", NULL);
        ok(@"WA4: keep running off removes the key; strict kept", MSBDWebAppEntryForID(rk2, kA)[@"keepRunning"] == nil && [MSBDWebAppEntryForID(rk2, kA)[@"blockTrackers"] isEqual:@"strict"]);
        ok(@"WA4: block trackers standard removes the key", MSBDWebAppEntryForID(MSBDWebAppRecordSetting(rk2, kA, @"blockTrackers", @"standard", NULL), kA)[@"blockTrackers"] == nil);
        ok(@"WA4: a setting for an id not in the record: nil", MSBDWebAppRecordSetting(rec, @"local.webapp.ffffffffffffffff", @"keepRunning", @"on", &why) == nil && why.length);
        ok(@"WA4: a value the verb refuses: nil", MSBDWebAppRecordSetting(rec, kA, @"keepRunning", @"yes", NULL) == nil);
        NSDictionary *sm0 = MSBDWebAppSiteModeFor(a), *sm1 = MSBDWebAppSiteModeFor(MSBDWebAppEntryForID(rk, kA)), *sm2 = MSBDWebAppSiteModeFor(MSBDWebAppEntryForID(rk2, kA));
        ok(@"WA4: SiteMode of a plain entry: start, scope, BlockTrackers standard, no KeepRunning", [sm0[@"StartURL"] isEqual:a[@"startURL"]] && [sm0[@"Scope"] isEqual:a[@"scope"]]
           && [sm0[@"BlockTrackers"] isEqual:@"standard"] && sm0[@"KeepRunning"] == nil && sm0.count == 3);
        ok(@"WA4: SiteMode with keep running: KeepRunning YES", [sm1[@"KeepRunning"] isEqual:@YES] && sm1.count == 4);
        ok(@"WA4: SiteMode with strict", [sm2[@"BlockTrackers"] isEqual:@"strict"] && sm2[@"KeepRunning"] == nil);
        ok(@"WA4: request: set with app, key and value", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"set", @"at": @(now), @"args": @{ @"app": kA, @"key": @"keepRunning", @"value": @"on" } }, now, NULL, NULL, NULL, NULL));
        rid = nil; why = nil;
        ok(@"WA4: request: set with a value the verb refuses: answered refused", !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"set", @"at": @(now), @"args": @{ @"app": kA, @"key": @"keepRunning", @"value": @"yes" } }, now, &rid, NULL, NULL, &why) && rid && why.length);
        ok(@"WA4: request: set with an extra argument refused", !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"set", @"at": @(now), @"args": @{ @"app": kA, @"key": @"keepRunning", @"value": @"on", @"x": @1 } }, now, NULL, NULL, NULL, NULL));
        ok(@"WA4: request: set for something that isn't a web app id refused", !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"set", @"at": @(now), @"args": @{ @"app": @"com.apple.mobilesafari", @"key": @"keepRunning", @"value": @"on" } }, now, NULL, NULL, NULL, NULL));

        // 307: Rename -- the name's rule in the person's words, the record's rename (only the name), the `rename` request, the answer's lines
        NSString *n65 = [@"" stringByPaddingToLength:65 withString:@"n" startingAtIndex:0];
        id names[] = { @"Wikipedia", @" Wiki ", [n65 substringFromIndex:1], @"\U0001F600 Mail", @"", @"   ", n65, @"a\nb", @"a\tb", @"a\x7f" "b", @3, [NSNull null] };
        BOOL same = YES;
        for (size_t i = 0; i < sizeof names / sizeof names[0]; i++) if ((MSBDWebAppNameProblem(names[i]) == nil) != MSBDWebAppNameValid(names[i])) same = NO;
        ok(@"307: a name has a problem exactly when the entry rule refuses it", same && MSBDWebAppNameProblem(nil) != nil);
        ok(@"307: empty or only spaces: type a name", [MSBDWebAppNameProblem(@"") isEqualToString:@"Type a name for the web app."] && [MSBDWebAppNameProblem(@"   ") isEqualToString:@"Type a name for the web app."]);
        ok(@"307: 65 characters: too long, said so", [MSBDWebAppNameProblem(n65) rangeOfString:@"64 characters"].location != NSNotFound);
        ok(@"307: a line break or a control character: said so", [MSBDWebAppNameProblem(@"a\nb") rangeOfString:@"one line"].location != NSNotFound
           && [MSBDWebAppNameProblem(@"a\x01" "b") rangeOfString:@"one line"].location != NSNotFound);
        why = nil;
        NSDictionary *rn = MSBDWebAppRecordRenaming(rk2, kA, @"Wiki", &why);
        NSMutableDictionary *wantA = [MSBDWebAppEntryForID(rk2, kA) mutableCopy]; wantA[@"name"] = @"Wiki";
        ok(@"307: rename: only that app's name changes (id, place, address, scope, settings kept)", rn && [MSBDWebAppEntryForID(rn, kA) isEqual:wantA]);
        ok(@"307: rename: the other app and the retired ids unchanged, the order kept", [MSBDWebAppEntryForID(rn, kB) isEqual:b] && [rn[@"retired"] isEqual:rk2[@"retired"]]
           && [rn[@"apps"][0][@"id"] isEqual:kA] && [rn[@"apps"][1][@"id"] isEqual:kB] && [rn[@"apps"] count] == 2);
        ok(@"307: rename to the name it has: the same record", [MSBDWebAppRecordRenaming(rec, kA, a[@"name"], NULL) isEqual:rec]);
        why = nil;
        ok(@"307: rename to an empty name: nil, the person's line", MSBDWebAppRecordRenaming(rec, kA, @"", &why) == nil && [why isEqualToString:@"Type a name for the web app."]);
        ok(@"307: rename to 65 characters or two lines: nil", MSBDWebAppRecordRenaming(rec, kA, n65, NULL) == nil && MSBDWebAppRecordRenaming(rec, kA, @"a\nb", NULL) == nil);
        why = nil;
        ok(@"307: rename of an id not in the record: nil", MSBDWebAppRecordRenaming(rec, @"local.webapp.ffffffffffffffff", @"X", &why) == nil && why.length);
        ok(@"307: rename of a bad record: nil", MSBDWebAppRecordRenaming(@{ @"version": @2, @"apps": @[] }, kA, @"X", NULL) == nil);
        NSString *rv = nil; NSDictionary *ra = nil;
        ok(@"307: request: rename with app and name", MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": @"Wiki" } }, now, &rid, &rv, &ra, NULL)
           && [rv isEqualToString:@"rename"] && [ra[@"name"] isEqualToString:@"Wiki"] && [ra[@"app"] isEqualToString:kA]);
        rid = nil; why = nil;
        ok(@"307: request: rename to an empty name: answered refused", !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": @"" } }, now, &rid, NULL, NULL, &why) && rid && why.length);
        ok(@"307: request: rename to 65 characters or two lines refused", !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": n65 } }, now, NULL, NULL, NULL, NULL)
           && !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": @"a\nb" } }, now, NULL, NULL, NULL, NULL));
        ok(@"307: request: rename without a name, with an extra argument, or of another app refused",
           !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA } }, now, NULL, NULL, NULL, NULL)
           && !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": @"W", @"x": @1 } }, now, NULL, NULL, NULL, NULL)
           && !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": @"com.apple.mobilesafari", @"name": @"W" } }, now, NULL, NULL, NULL, NULL)
           && !MSBDWebAppRequestFrom(@{ @"id": kRID, @"verb": @"rename", @"at": @(now), @"args": @{ @"app": kA, @"name": @5 } }, now, NULL, NULL, NULL, NULL));
        NSString *tt = nil, *tm = nil;
        ok(@"307: answer: ok and ok unchanged say nothing", !MSBDWebAppRenameAnswerText(@"ok", @"Wikipedia", &tt, &tm) && !tt && !tm && !MSBDWebAppRenameAnswerText(@"ok unchanged", @"Wikipedia", NULL, NULL));
        ok(@"307: answer: ok later -- saved, shows once the open app (its name now) has closed",
           MSBDWebAppRenameAnswerText(@"ok later (the web app is running)", @"Wikipedia", &tt, &tm) && [tt isEqualToString:@"The new name is saved"]
           && [tm isEqualToString:@"“Wikipedia” is open. Its new name shows once it has closed."]);
        ok(@"307: answer: an error -- can't be renamed, the tool's reason", MSBDWebAppRenameAnswerText(@"error: That web app isn't on this iPad any more.", @"W", &tt, &tm)
           && [tt isEqualToString:@"The web app can't be renamed"] && [tm isEqualToString:@"That web app isn't on this iPad any more."]);
        // 307 ADD 1: Delete App -- which alert, and what the request's completion is told
        BOOL del = YES, hide = YES;
        ok(@"307: delete: options bit 0 (Home Screen, Dock) offers Remove from Home Screen; 0 (App Library) does not",
           MSBDWebAppHomeDeleteOffersRemove(1) && MSBDWebAppHomeDeleteOffersRemove(3) && !MSBDWebAppHomeDeleteOffersRemove(0) && !MSBDWebAppHomeDeleteOffersRemove(2));
        MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteDelete, @"ok", &del, &hide);
        ok(@"307: delete: Delete and the tool's ok -> deleted (the icon goes)", del && !hide);
        MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteDelete, @"error: The web app can't be deleted.", &del, &hide);
        ok(@"307: delete: Delete and the tool's error -> nothing (the icon stays)", !del && !hide);
        MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteDelete, nil, &del, &hide);
        ok(@"307: delete: Delete and no answer -> nothing", !del && !hide);
        MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteRemoveFromHome, @"ok", &del, &hide);
        ok(@"307: delete: Remove from Home Screen -> only that", !del && hide);
        MSBDWebAppHomeDeleteResult(MSBDWebAppHomeDeleteCancel, @"ok", &del, &hide);
        ok(@"307: delete: Cancel -> nothing", !del && !hide);

        // WA5: Add to Dock -- the Dock link, the app page link, the page -> sheet rule, the name from a title, the desktop alias
        NSString *dlink = MSBDWebAppDockLink(@"https://en.wikipedia.org/wiki/Main_Page", @"Wikipedia");
        NSString *dpath = [dlink substringFromIndex:[@"prefs:root=MAC_STATUS_BAR&path=" length]];
        addr = nil; nm = nil;
        ok(@"WA5: dock link: round trip, its own prefix", [dpath hasPrefix:@"WEB_APPS/DOCK-"] && MSBDWebAppDockFromPath(dpath, &addr, &nm)
           && [addr isEqualToString:@"https://en.wikipedia.org/wiki/Main_Page"] && [nm isEqualToString:@"Wikipedia"]);
        ok(@"WA5: a dock link is not an add link and an add link not a dock link", !MSBDWebAppAddFromPath(dpath, NULL, NULL) && !MSBDWebAppDockFromPath(path, NULL, NULL));
        ok(@"WA5: page link: round trip of a web app id", [MSBDWebAppPageFromPath([MSBDWebAppPageLink(kA) substringFromIndex:[@"prefs:root=MAC_STATUS_BAR&path=" length]]) isEqualToString:kA]);
        ok(@"WA5: page link: not for another id; a page path with another id refused", MSBDWebAppPageLink(@"com.apple.mobilesafari") == nil
           && MSBDWebAppPageFromPath(@"WEB_APPS/APP-com.apple.mobilesafari") == nil && MSBDWebAppPageFromPath([@"WEB_APPS/APP-" stringByAppendingFormat:@"%@/x", kA]) == nil);
        ok(@"WA5: the row is Safari's and Reynard's only", MSBDWebAppAddToDockApp(@"com.apple.mobilesafari") && MSBDWebAppAddToDockApp(@"com.minh-ton.Reynard")
           && !MSBDWebAppAddToDockApp(@"com.apple.mobilenotes") && !MSBDWebAppAddToDockApp(kA) && !MSBDWebAppAddToDockApp(nil));
        ok(@"WA5: pin state: an id round trips through its 64-bit state", [MSBDWebAppIDFromState(MSBDWebAppIDToState(kA)) isEqualToString:kA]
           && MSBDWebAppIDToState(@"local.webapp.00000000000000ff") == 255 && [MSBDWebAppIDFromState(0xfedcba9876543210ULL) isEqualToString:@"local.webapp.fedcba9876543210"]);
        ok(@"WA5: pin state: no id, another id form, 0: none", MSBDWebAppIDToState(@"com.apple.mobilesafari") == 0 && MSBDWebAppIDToState(nil) == 0 && MSBDWebAppIDFromState(0) == nil);
        NSString *qa = nil, *qn = nil, *qw = nil;
        ok(@"WA5: page: an https page with a title", MSBDWebAppAddToDockPage(@"https://en.wikipedia.org/wiki/Cat", @"Cat - Wikipedia", &qa, &qn, &qw)
           && [qa isEqualToString:@"https://en.wikipedia.org/wiki/Cat"] && [qn isEqualToString:@"Cat - Wikipedia"]);
        ok(@"WA5: page: http shown as the https it will open", MSBDWebAppAddToDockPage(@"http://example.com/a?b=1", @"Ex", &qa, &qn, NULL) && [qa isEqualToString:@"https://example.com/a?b=1"]);
        ok(@"WA5: page: no title -> the site's name", MSBDWebAppAddToDockPage(@"https://en.m.wikipedia.org/", @"", &qa, &qn, NULL) && [qn isEqualToString:@"Wikipedia"]
           && MSBDWebAppAddToDockPage(@"https://www.bbc.co.uk/news", nil, &qa, &qn, NULL) && [qn isEqualToString:@"Bbc"]);
        ok(@"WA5: page: a title on one line, spaces collapsed", MSBDWebAppAddToDockPage(@"https://a.example/", @"  Inbox\n (3) \t mail  ", &qa, &qn, NULL) && [qn isEqualToString:@"Inbox (3) mail"]);
        NSString *longT = [@"" stringByPaddingToLength:47 withString:@"a" startingAtIndex:0];
        ok(@"WA5: page: a long title cut at 48 on a whole character", MSBDWebAppAddToDockPage(@"https://a.example/", [longT stringByAppendingString:@"\U0001F600bcd"], &qa, &qn, NULL)
           && [qn isEqualToString:longT] && MSBDWebAppNameValid(qn));
        qw = nil;
        ok(@"WA5: page: no web page -- about:, file:, data:, javascript:, a reader view, no scheme, nothing -- greys the row", !MSBDWebAppAddToDockPage(@"about:blank", @"x", &qa, &qn, &qw) && qw.length && qa == nil
           && !MSBDWebAppAddToDockPage(@"file:///var/mobile/a.html", @"x", NULL, NULL, NULL) && !MSBDWebAppAddToDockPage(@"data:text/html,hi", @"x", NULL, NULL, NULL)
           && !MSBDWebAppAddToDockPage(@"javascript:alert(1)", @"x", NULL, NULL, NULL) && !MSBDWebAppAddToDockPage(@"about:reader?url=https%3A%2F%2Fa.example", @"x", NULL, NULL, NULL)
           && !MSBDWebAppAddToDockPage(@"en.wikipedia.org/wiki/Cat", @"x", NULL, NULL, NULL) && !MSBDWebAppAddToDockPage(nil, @"x", NULL, NULL, NULL) && !MSBDWebAppAddToDockPage(@"", @"x", NULL, NULL, NULL) && !MSBDWebAppAddToDockPage(@3, @"x", NULL, NULL, NULL));
        ok(@"WA5: page: an address the start rule refuses (a user name, an IPv6 literal) greys the row", !MSBDWebAppAddToDockPage(@"https://u:p@a.example/", @"x", NULL, NULL, NULL)
           && !MSBDWebAppAddToDockPage(@"https://[::1]/", @"x", NULL, NULL, NULL));
        ok(@"WA5: alias name: the web app's name + .app, no slash, colon or leading dot", [MSBDWebAppAliasName(@"Wikipedia") isEqualToString:@"Wikipedia.app"]
           && [MSBDWebAppAliasName(@"..a/b:c") isEqualToString:@"a-b-c.app"] && [MSBDWebAppAliasName(@"...") isEqualToString:@"Web App.app"] && MSBDWebAppAliasName(@"") == nil);
        ok(@"WA5: alias target: exactly the app's one place", MSBDWebAppAliasTargets(MSBDWebAppPathForID(kA), kA) && [MSBDWebAppAliasApp(MSBDWebAppPathForID(kA)) isEqualToString:kA]);
        ok(@"WA5: alias target: another spelling, another app, another folder: not ours", !MSBDWebAppAliasTargets([@"/private" stringByAppendingString:MSBDWebAppPathForID(kA)], kA)
           && !MSBDWebAppAliasTargets(MSBDWebAppPathForID(kB), kA) && MSBDWebAppAliasApp([@"/var/mobile/" stringByAppendingFormat:@"%@.app", kA]) == nil
           && MSBDWebAppAliasApp([MSBDWebAppPathForID(kA) stringByAppendingString:@"/"]) == nil && MSBDWebAppAliasApp(@"/Applications/MobileSafari.app") == nil);

        // (375) the prewarm quit set: a deleted web app's id goes, installed web app ids and other apps stay in order; an unreadable record
        // leaves the set as it is; with no web apps the record is the empty one and every web app id goes
        {
            NSString *gone = @"local.webapp.2222222222222222";
            NSArray *qs = @[@"com.apple.mobilesafari", kA, gone, kB, @"com.apple.tips"];
            ok(@"375: prewarm quit set: a deleted web app id (not in the record's apps) goes; installed web apps and other apps stay in order",
               [MSBDWebAppPrewarmPrune(qs, rec) isEqual:@[@"com.apple.mobilesafari", kA, kB, @"com.apple.tips"]]);
            ok(@"375: prewarm quit set: the empty record (no web apps) drops every web app id, other apps stay",
               [MSBDWebAppPrewarmPrune(qs, MSBDWebAppRecordEmpty()) isEqual:@[@"com.apple.mobilesafari", @"com.apple.tips"]]);
            ok(@"375: prewarm quit set: a record that can't be read leaves the set as it is",
               [MSBDWebAppPrewarmPrune(qs, nil) isEqual:qs] && [MSBDWebAppPrewarmPrune(qs, @{ @"bad": @1 }) isEqual:qs]);
            ok(@"375: prewarm quit set: no web app id in the set: unchanged", [MSBDWebAppPrewarmPrune(@[ @"com.apple.tips" ], rec) isEqual:@[ @"com.apple.tips" ]]);
        }

        [[NSFileManager defaultManager] removeItemAtPath:tmp error:NULL];
        printf("test-webapprecord: %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
