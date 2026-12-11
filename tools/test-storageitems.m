// test-storageitems.m -- Mac test of "Show What's in System Data" (1.8.9.8): the shared rules (common/StorageItems.h), then the root helper's
// measurement (macsettings/sshtoggled/StorageMeasure.h, SIMeasureOnce) on a scratch tree laid out as a rootless jailbroken iPad: /var/jb a link
// to the jailbreak's folder on "Preboot", tweaks, apt's downloads, an app's folder in the jailbreak's home (named after an installed app), a named
// lab folder, a too-small app folder, a VM folder in /var/mobile/Media, Apple's own Media folders, Sileo's cache, a macOS folder in /var/mnt; a
// hard link, an APFS clone, a link out of the tree, a folder of 30,000 entries. test-storageitems.sh builds it four times: the full run, a tiny
// entry cap (argv[1] "cap"), a tiny memory guard ("mem") and a small depth cap ("depth"); each of the last three must stop as incomplete.
// SI_TEST_ROOT, MSBD_SI_STATEDIR / _STATE / _LOG and MSBD_SI_MIN_ROW come from the script (-D): every path under the scratch folder.
#import <Foundation/Foundation.h>
#include <notify.h>
#include <sys/clonefile.h>
#include "../macsettings/sshtoggled/StorageMeasure.h"

static int fails = 0;
static void Check(const char *what, BOOL ok) { if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
static uint64_t Alloc(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 ? (uint64_t)st.st_blocks * 512 : 0; }
static void Mk(NSString *dir) { [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil]; }
static void File(NSString *p, size_t bytes) {   // (real data, not sparse: allocated blocks as on the iPad)
    Mk(p.stringByDeletingLastPathComponent);
    NSMutableData *d = [NSMutableData dataWithLength:bytes];
    uint8_t *b = d.mutableBytes; for (size_t i = 0; i < bytes; i++) b[i] = (uint8_t)(i * 131 + 7);
    [d writeToFile:p atomically:NO];
}
static void Plist(NSString *p, NSDictionary *d) { Mk(p.stringByDeletingLastPathComponent); [d writeToFile:p atomically:NO]; }
// Every entry's allocated bytes under a folder, links not followed (the plain sum the helper's rules start from).
static uint64_t Tree(NSString *root) {
    uint64_t sum = Alloc(root);
    NSDirectoryEnumerator *e = [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:root] includingPropertiesForKeys:nil options:0 errorHandler:nil];
    for (NSURL *u in e) sum += Alloc(u.path);
    return sum;
}
static NSDictionary *RowsByID(NSDictionary *st) {
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    for (NSDictionary *r in st[@"rows"]) m[[r[@"id"] substringFromIndex:strlen(MSBD_SI_ID_PREFIX)]] = r;
    return m;
}

// One bulk-read entry by hand: length, returned set, name reference, then the attributes given (for SIParse's checks).
static size_t Entry(char *buf, const char *name, uint32_t type, int bad) {
    char *p = buf + 4; attribute_set_t ret; memset(&ret, 0, sizeof ret);
    ret.commonattr = ATTR_CMN_RETURNED_ATTRS | ATTR_CMN_NAME | ATTR_CMN_OBJTYPE; ret.fileattr = ATTR_FILE_ALLOCSIZE;
    memcpy(p, &ret, sizeof ret); p += sizeof ret;
    attrreference_t nm = { (int32_t)(sizeof nm + 4 + 8), (uint32_t)strlen(name) + 1 }; if (bad) nm.attr_dataoffset = 4096;
    memcpy(p, &nm, sizeof nm); p += sizeof nm;
    memcpy(p, &type, 4); p += 4; off_t a = 8192; memcpy(p, &a, 8); p += 8;
    memcpy(p, name, strlen(name) + 1); p += (strlen(name) + 1 + 3) & ~3UL;
    uint32_t len = (uint32_t)(p - buf); memcpy(buf, &len, 4);
    return len;
}
// An entry the file system could not read, as getattrlistbulk(2) packs it: length, returned set (ERROR + NAME), the error, then the name.
static size_t ErrEntry(char *buf, const char *name, uint32_t err) {
    char *p = buf + 4; attribute_set_t ret; memset(&ret, 0, sizeof ret);
    ret.commonattr = ATTR_CMN_RETURNED_ATTRS | ATTR_CMN_ERROR | ATTR_CMN_NAME;
    memcpy(p, &ret, sizeof ret); p += sizeof ret;
    memcpy(p, &err, 4); p += 4;
    attrreference_t nm = { (int32_t)sizeof nm, (uint32_t)strlen(name) + 1 };
    memcpy(p, &nm, sizeof nm); p += sizeof nm;
    memcpy(p, name, strlen(name) + 1); p += (strlen(name) + 1 + 3) & ~3UL;
    uint32_t len = (uint32_t)(p - buf); memcpy(buf, &len, 4);
    return len;
}
static void Rules(void) {
    Check("rules: a folder is under itself and its parents, never under a name that only starts the same",
          MSBDSIUnder("/a/b", "/a/b", 4) && MSBDSIUnder("/a/b/c", "/a", 2) && !MSBDSIUnder("/a/bc", "/a/b", 4) && !MSBDSIUnder(NULL, "/a", 2));
    const char *pre[] = { "/v", "/v/jb", "/v/jb/usr" }; size_t lens[] = { 2, 5, 9 };
    Check("rules: the longest folder that holds a path wins", MSBDSILongest("/v/jb/usr/lib", pre, lens, 3) == 2 && MSBDSILongest("/v/jb/x", pre, lens, 3) == 1
          && MSBDSILongest("/w", pre, lens, 3) == -1);
    Check("rules: folder and app names match on letters and digits, any case or spacing; under 3 letters never",
          MSBDSINameMatches("VirtualMac", "Virtual Mac") && MSBDSINameMatches("photo-box", "PhotoBox") && !MSBDSINameMatches("VirtualMac2", "VirtualMac")
          && !MSBDSINameMatches("ab", "AB") && !MSBDSINameMatches("", "x"));
    Check("rules: a bundle id's last part", strcmp(MSBDSIIdTail("com.mac.virtual"), "virtual") == 0 && strcmp(MSBDSIIdTail("plain"), "plain") == 0);
    Check("rules: a file's bytes: allocated without APFS facts, 0 when purgeable, a clone's shared blocks once",
          MSBDSIFileBytes(4096, 0, 0, MSBD_SI_EF_PURGEABLE, 1) == 4096 && MSBDSIFileBytes(4096, 1, 0, MSBD_SI_EF_PURGEABLE, 1) == 0
          && MSBDSIFileBytes(8192, 1, 4096, 0, 0) == 8192 && MSBDSIFileBytes(8192, 1, 4096, MSBD_SI_EF_MAY_SHARE, 1) == 8192
          && MSBDSIFileBytes(8192, 1, 4096, MSBD_SI_EF_MAY_SHARE, 0) == 4096 && MSBDSIFileBytes(8192, 1, 99999, MSBD_SI_EF_MAY_SHARE, 0) == 8192);
    Check("rules: rows show only when their total fits in System Data (nothing to show: no)",
          MSBDSIFits(100, 100) && MSBDSIFits(100, 1) && !MSBDSIFits(100, 101) && !MSBDSIFits(100, 0) && !MSBDSIFits(0, 1));
    Check("rules (1.8.9.9): the Preboot volume is in iPadOS's figure on 16, 17 and 18, not on 15",
          !MSBDSIPrebootInOS(15) && MSBDSIPrebootInOS(16) && MSBDSIPrebootInOS(17) && MSBDSIPrebootInOS(18));
    // measured on 16.7.7: rows 3.52 GB of which 3.50 GB in the jailbreak on Preboot; iPadOS 11.92 GB, System Data 3.33 GB
    Check("rules (1.8.9.9): each part fits in its own figure (16.7.7 as measured: shown; all out of System Data: not; either part too big: not; nothing: not)",
          MSBDSIFitsSplit(11920000000ULL, 3500000000ULL, 3330000000ULL, 21600000ULL) && !MSBDSIFitsSplit(11920000000ULL, 0, 3330000000ULL, 3521600000ULL)
          && !MSBDSIFitsSplit(100, 101, 100, 0) && !MSBDSIFitsSplit(100, 0, 100, 101) && !MSBDSIFitsSplit(100, 0, 100, 0) && MSBDSIFitsSplit(0, 0, 100, 1));
    Check("rules: a result is fresh while the used bytes moved by at most 1 %, complete, both known",
          MSBDSIFresh(100000, 100500, 1) && MSBDSIFresh(100000, 99000, 1) && !MSBDSIFresh(100000, 101001, 1) && !MSBDSIFresh(100000, 100000, 0)
          && !MSBDSIFresh(0, 0, 1));
    Check("rules: our ids, and only ours", MSBDSIIsOurs(MSBD_SI_ID_PREFIX "jailbreak") && !MSBDSIIsOurs("com.besiktasliseba.macsettings") && !MSBDSIIsOurs(NULL));
    Check("rules: used = (blocks - available) * block size", MSBDSIUsed(100, 40, 4096) == 60 * 4096 && MSBDSIUsed(10, 20, 4096) == 0);
    Check("rules: generic rows from 1 MB, a folder's row from the row minimum",
          MSBDSIKeepsRow(kMSBDSITweaks, 1000000) && !MSBDSIKeepsRow(kMSBDSIPackages, 999999) && MSBDSIKeepsRow(kMSBDSIAppFolder, MSBD_SI_MIN_ROW)
          && !MSBDSIKeepsRow(kMSBDSINamed, MSBD_SI_MIN_ROW - 1));
    Check("rules: iPadOS's own Media folders are never an app's (any case), an app's folder is",
          MSBDSIMediaIsApple("DCIM") && MSBDSIMediaIsApple("books") && MSBDSIMediaIsApple("com.apple.x") && !MSBDSIMediaIsApple("VirtualMac"));
    Check("rules: always on (1.8.9.9: no switch; the hold MSBD_SI_ON is 1)", MSBD_SI_ON == 1);
    char eb[256]; SIEntry en; size_t el = Entry(eb, "file.bin", kSIVReg, 0);
    Check("walk: a bulk-read entry gives its name, type and allocated bytes; a short or broken one is refused, never read past",
          SIParse(eb, eb + el, &en) == (int)el && strcmp(en.name, "file.bin") == 0 && en.type == kSIVReg && en.alloc == 8192 && en.links == 1
          && SIParse(eb, eb + el - 1, &en) == 0 && SIParse(eb, eb + 3, &en) == 0 && (Entry(eb, "x.bin", kSIVReg, 1), SIParse(eb, eb + sizeof eb, &en) == 0));
    char xb[256]; size_t xl = ErrEntry(xb, "gone.bin", 13); size_t xl2 = Entry(xb + xl, "next.bin", kSIVReg, 0);
    int xu = SIParse(xb, xb + xl + xl2, &en); uint32_t xerr = en.err;
    Check("walk: an entry the file system could not read (its error before its name) is skipped alone; the next entry is read as usual",
          xu == (int)xl && xerr == 13 && SIParse(xb + xl, xb + xl + xl2, &en) == (int)xl2 && strcmp(en.name, "next.bin") == 0 && en.err == 0 && en.alloc == 8192);
    Check("memory: the guard sits below the limit iPadOS gives (a quarter of it, at least 4 MB, under it: 13.5 of 18 MB), 12 MB when the limit is unknown",
          SIMemGuard(18ULL << 20) == (27ULL << 19) && SIMemGuard(0) == (12ULL << 20) && SIMemGuard(100ULL << 20) == (75ULL << 20) && SIMemGuard(2ULL << 20) == 0);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *mode = argc > 1 ? argv[1] : "full";
        BOOL cap = strcmp(mode, "full") != 0;
        NSString *R = @SI_TEST_ROOT;
        if (!cap) Rules();
        // ---- the scratch iPad ----
        NSString *jbReal = [R stringByAppendingPathComponent:@"private/preboot/ABCD/jb-x/procursus"];
        Mk(jbReal); Mk([R stringByAppendingPathComponent:@"var"]);
        symlink(jbReal.fileSystemRepresentation, [R stringByAppendingPathComponent:@"var/jb"].fileSystemRepresentation);
        File([jbReal stringByAppendingPathComponent:@".installed_dopamine"], 10);
        File([jbReal stringByAppendingPathComponent:@"usr/bin/tool"], 100000);
        NSString *tweakFile = [jbReal stringByAppendingPathComponent:@"Library/MobileSubstrate/DynamicLibraries/Tweak.dylib"];
        File(tweakFile, 1500000);
        File([jbReal stringByAppendingPathComponent:@"Library/PreferenceBundles/Tweak.bundle/Tweak"], 200000);
        Mk([jbReal stringByAppendingPathComponent:@"usr/lib"]);
        symlink("../../Library/MobileSubstrate/DynamicLibraries", [jbReal stringByAppendingPathComponent:@"usr/lib/TweakInject"].fileSystemRepresentation);   // (as Dopamine has it: never counted twice)
        File([jbReal stringByAppendingPathComponent:@"var/cache/apt/archives/pkg.deb"], 1200000);
        Plist([jbReal stringByAppendingPathComponent:@"Applications/HubApp.app/Info.plist"],
              @{ @"CFBundleIdentifier": @"com.example.hub", @"CFBundleDisplayName": @"Hub App", @"CFBundleExecutable": @"HubApp" });
        NSString *hub = [jbReal stringByAppendingPathComponent:@"var/mobile/Library/HubApp"];
        File([hub stringByAppendingPathComponent:@"SECRET_TITLE_ONE.bin"], 400000);
        File([hub stringByAppendingPathComponent:@"deeper/SECRET_TITLE_TWO.bin"], 200000);
        NSString *lab = [jbReal stringByAppendingPathComponent:@"var/mobile/lab"];
        File([lab stringByAppendingPathComponent:@"runs/SECRET_RUN.png"], 150000);
        [@"Lab Tools\nsecond line ignored\n" writeToFile:[lab stringByAppendingPathComponent:@".storagename"] atomically:NO encoding:NSUTF8StringEncoding error:nil];
        File([jbReal stringByAppendingPathComponent:@"var/mobile/Tiny/small.bin"], 20000);   // (an app's folder under the row minimum: Jailbreak's)
        NSString *big = [jbReal stringByAppendingPathComponent:@"usr/share/big.bin"], *clone = [jbReal stringByAppendingPathComponent:@"usr/share/big-clone.bin"];
        File(big, 3000000);
        BOOL cloned = clonefile(big.fileSystemRepresentation, clone.fileSystemRepresentation, 0) == 0;
        NSString *h1 = [jbReal stringByAppendingPathComponent:@"usr/lib/h1.bin"], *h2 = [jbReal stringByAppendingPathComponent:@"usr/lib/h2.bin"];
        File(h1, 1500000); link(h1.fileSystemRepresentation, h2.fileSystemRepresentation);
        File([R stringByAppendingPathComponent:@"outside/big-outside.bin"], 2000000);
        NSString *many = [jbReal stringByAppendingPathComponent:@"usr/share/many"];   // (one folder of 30,000 empty files: fts kept them all in memory)
        Mk(many);
        if (!cap) for (int i = 0; i < 30000; i++) {
            char fp[PATH_MAX]; snprintf(fp, sizeof fp, "%s/entry-%05d", many.fileSystemRepresentation, i);
            int fd = open(fp, O_CREAT | O_WRONLY, 0644); if (fd >= 0) close(fd);
        }
        Mk([jbReal stringByAppendingPathComponent:@"var/mobile/Library"]);
        symlink([R stringByAppendingPathComponent:@"outside"].fileSystemRepresentation, [jbReal stringByAppendingPathComponent:@"var/mobile/Library/Escape"].fileSystemRepresentation);
        NSString *cont = [R stringByAppendingPathComponent:@"private/var/containers/Bundle/Application"];
        Plist([cont stringByAppendingPathComponent:@"U1/VirtualMac.app/Info.plist"], @{ @"CFBundleIdentifier": @"com.example.virtualmac", @"CFBundleName": @"VirtualMac" });
        Plist([cont stringByAppendingPathComponent:@"U2/Tiny.app/Info.plist"], @{ @"CFBundleIdentifier": @"com.example.tiny", @"CFBundleName": @"Tiny" });
        Plist([cont stringByAppendingPathComponent:@"U3/Books.app/Info.plist"], @{ @"CFBundleIdentifier": @"com.apple.iBooks", @"CFBundleName": @"Books" });
        Plist([cont stringByAppendingPathComponent:@"U4/Downloads.app/Info.plist"], @{ @"CFBundleIdentifier": @"com.example.downloads", @"CFBundleName": @"Downloads" });
        NSString *media = [R stringByAppendingPathComponent:@"private/var/mobile/Media"];
        File([media stringByAppendingPathComponent:@"VirtualMac/SECRET_VM.img"], 900000);
        File([media stringByAppendingPathComponent:@"Books/b.epub"], 500000);
        File([media stringByAppendingPathComponent:@"Downloads/d.bin"], 500000);
        File([media stringByAppendingPathComponent:@"DCIM/100APPLE/IMG.HEIC"], 500000);
        NSString *sileo = [R stringByAppendingPathComponent:@"private/var/mobile/Library/Caches/org.coolstar.SileoStore/cache.db"];
        File(sileo, 300000);
        NSString *mac = [R stringByAppendingPathComponent:@"private/var/mnt/rootfs"];
        Plist([mac stringByAppendingPathComponent:@"System/Library/CoreServices/SystemVersion.plist"], @{ @"ProductName": @"macOS", @"ProductVersion": @"12.5" });
        File([mac stringByAppendingPathComponent:@"usr/lib/SECRET_LIB.dylib"], 400000);
        File([R stringByAppendingPathComponent:@"private/var/mnt/other/x.bin"], 400000);   // (no macOS inside: nothing)
        Mk(@MSBD_SI_STATEDIR);

        SIMeasureOnce();
        NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_STATE];
        NSString *stText = [NSString stringWithContentsOfFile:@MSBD_SI_STATE encoding:NSUTF8StringEncoding error:nil] ?: @"";
        NSString *logText = [NSString stringWithContentsOfFile:@MSBD_SI_LOG encoding:NSUTF8StringEncoding error:nil] ?: @"";
        if (cap) {
            NSString *why = strcmp(mode, "mem") == 0 ? @"memory" : strcmp(mode, "depth") == 0 ? @"depth" : @"entries";
            NSString *what = [NSString stringWithFormat:@"%s: a walk over the %@ cap stops, is marked incomplete (%@) and shows no rows", mode, why, why];
            Check(what.UTF8String, st && [st[@"complete"] boolValue] == NO && [st[@"rows"] count] == 0 && [st[@"stopped"] isEqualToString:why]
                  && [logText containsString:[NSString stringWithFormat:@"INCOMPLETE (%@", why]]);
            return fails ? 1 : 0;
        }
        Check("measured: a result was written (version 2, complete, the disk's used bytes)",
              [st[@"v"] intValue] == 2 && [st[@"complete"] boolValue] && [st[@"used"] unsignedLongLongValue] > 0);
        NSDictionary *rows = RowsByID(st);
        // (1.8.9.9) the scratch jailbreak lives under private/preboot as Dopamine's does: its rows say so; the rows outside it do not
#define PRE(id) [rows[id][@"preboot"] unsignedLongLongValue]
#define BYT(id) [rows[id][@"bytes"] unsignedLongLongValue]
        Check("volume: a row's bytes inside the jailbreak's folder are on the Preboot volume (all of the jailbreak's, the tweaks', the named folder's), "
              "Package Downloads only its apt part (Sileo's cache is in mobile's folder), none of the Media app folder's or macOS's",
              PRE(@"jailbreak") == BYT(@"jailbreak") && PRE(@"tweaks") == BYT(@"tweaks") && PRE(@"named.labtools") == BYT(@"named.labtools")
              && PRE(@"packages") > 0 && PRE(@"packages") < BYT(@"packages") && PRE(@"app.com.example.virtualmac") == 0 && PRE(@"macos.0") == 0);
        NSSet *want = [NSSet setWithArray:@[ @"jailbreak", @"tweaks", @"packages", @"app.com.example.hub", @"app.com.example.virtualmac", @"named.labtools", @"macos.0" ]];
        Check("rows: exactly the jailbreak, tweaks, package downloads, the hub app's and VirtualMac's folders, the named lab folder, macOS",
              [[NSSet setWithArray:rows.allKeys] isEqualToSet:want]);
        if (![[NSSet setWithArray:rows.allKeys] isEqualToSet:want]) printf("      rows: %s\n", [[rows.allKeys componentsJoinedByString:@" "] UTF8String]);
        Check("rows: no row for a too-small app folder, an Apple app's or iPadOS's own Media folders, a folder without macOS in /var/mnt",
              !rows[@"app.com.example.tiny"] && !rows[@"app.com.apple.iBooks"] && !rows[@"app.com.example.downloads"]);
        Check("names: the installed app's name, the folder's .storagename line, macOS with its version on the detail line, the jailbreak's name",
              [rows[@"app.com.example.hub"][@"name"] isEqualToString:@"Hub App"] && [rows[@"app.com.example.hub"][@"app"] isEqualToString:@"com.example.hub"]
              && [rows[@"named.labtools"][@"name"] isEqualToString:@"Lab Tools"] && [rows[@"macos.0"][@"info"] isEqualToString:@"macOS 12.5 system files used to run Mac apps"]
              && [rows[@"jailbreak"][@"info"] isEqualToString:@"Files of Dopamine and its command-line tools"]);
        uint64_t tweaks = Tree([jbReal stringByAppendingPathComponent:@"Library/MobileSubstrate"]) + Tree([jbReal stringByAppendingPathComponent:@"Library/PreferenceBundles"]);
        Check("bytes: Tweaks = its folders' allocated bytes (TweakInject, a link to the same folder, not again)", [rows[@"tweaks"][@"bytes"] unsignedLongLongValue] == tweaks);
        uint64_t pk = Tree([jbReal stringByAppendingPathComponent:@"var/cache/apt"]) + Tree(sileo.stringByDeletingLastPathComponent);
        Check("bytes: Package Downloads = apt's downloads + Sileo's cache in mobile's folder (one row)", [rows[@"packages"][@"bytes"] unsignedLongLongValue] == pk);
        Check("bytes: the app folders' and the named folder's totals", [rows[@"app.com.example.hub"][@"bytes"] unsignedLongLongValue] == Tree(hub)
              && [rows[@"app.com.example.virtualmac"][@"bytes"] unsignedLongLongValue] == Tree([media stringByAppendingPathComponent:@"VirtualMac"])
              && [rows[@"named.labtools"][@"bytes"] unsignedLongLongValue] == Tree(lab) && [rows[@"macos.0"][@"bytes"] unsignedLongLongValue] == Tree(mac));
        uint64_t naive = Tree(jbReal), jb = [rows[@"jailbreak"][@"bytes"] unsignedLongLongValue];
        uint64_t expect = naive - Alloc(h2) - (cloned ? Alloc(clone) : 0) - tweaks - Tree([jbReal stringByAppendingPathComponent:@"var/cache/apt"]) - Tree(hub) - Tree(lab);
        Check("bytes: Jailbreak = the rest of its folder: a hard link once, a clone's shared blocks once, the link out of it not followed, the small app folder in",
              jb <= expect && expect - jb <= 65536);
        if (!(jb <= expect && expect - jb <= 65536)) printf("      jailbreak %llu, expected %llu (naive %llu, cloned %d)\n", jb, expect, naive, cloned);
        if (!cloned) printf("NOTE  no APFS clone could be made here: the clone case was not tried\n");
        uint64_t sum = 0; for (NSDictionary *r in st[@"rows"]) sum += [r[@"bytes"] unsignedLongLongValue];
        Check("order: the rows largest first", ({ BOOL ok = YES; uint64_t prev = UINT64_MAX; for (NSDictionary *r in st[@"rows"]) { if ([r[@"bytes"] unsignedLongLongValue] > prev) ok = NO; prev = [r[@"bytes"] unsignedLongLongValue]; } ok; }));
        Check("sealed: no file or folder name below a row's folder in the result or the log (only rows' names, kinds and totals)",
              ![stText containsString:@"SECRET"] && ![logText containsString:@"SECRET"] && ![stText containsString:@"deeper"] && ![logText containsString:@"Hub App"]
              && [logText containsString:@"complete"]);
        NSArray *left = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:@MSBD_SI_STATEDIR error:nil];
        Check("written in one step: no temporary file left beside the result, the result 0644",
              left.count == 1 && ({ struct stat s2; stat(MSBD_SI_STATE, &s2) == 0 && (s2.st_mode & 0777) == 0644; }));
        uint64_t m0 = [st[@"memStart"] unsignedLongLongValue], mp = [st[@"memPeak"] unsignedLongLongValue];
        Check("memory: the walk of 30,000 entries in one folder (and 30,100 in all) grew the footprint by less than 1.5 MB, and the log says the peak",
              [st[@"entries"] unsignedLongLongValue] > 30000 && m0 > 0 && mp >= m0 && mp - m0 < 1572864 && [logText containsString:@"peak"]
              && [st[@"stopped"] isEqualToString:@""]);
        printf("rows %lu, %.2f MB in all; %llu entries, memory %.2f MB at start, peak %.2f MB (+%.2f)\n", (unsigned long)rows.count, sum / 1e6,
               [st[@"entries"] unsignedLongLongValue], m0 / 1048576.0, mp / 1048576.0, (mp - m0) / 1048576.0);
    }
    return fails ? 1 : 0;
}
