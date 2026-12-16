// test-webengine.m -- Mac test of Web Apps' engine delivery code (1.9.0 WA3, review 270 R1; common/WebEngine.h). Run by test-webengine.sh, which
// makes the zips and Mach-O files this reads (argv[1] = its work folder). Also a helper for test-webapptool.sh: `test-webengine codeid <file>`.
#import <Foundation/Foundation.h>
#ifndef WENG_HEADER
#define WENG_HEADER "../common/WebEngine.h"
#endif
#include WENG_HEADER

static int fails = 0, passes = 0;
#define CHECK(cond, what) do { if (cond) passes++; else { fails++; printf("FAIL  %s%s%s\n", what, why ? " -- " : "", why ? why.UTF8String : ""); } } while (0)

static NSString *W;
static NSString *P(NSString *rel) { return [W stringByAppendingPathComponent:rel]; }
static NSString *Fresh(NSString *rel) {
    NSString *d = P(rel);
    [[NSFileManager defaultManager] removeItemAtPath:d error:nil];
    mkdir(d.fileSystemRepresentation, 0755);
    return d;
}
static NSDictionary *ManifestOf(NSString *name) {
    return MSBDWebEngineManifestFrom([NSString stringWithContentsOfFile:P(name) encoding:NSUTF8StringEncoding error:nil], nil);
}
static long Unzip(NSString *zip, NSString *destRel, NSDictionary *manifest, NSString **why) {
    NSString *d = Fresh(destRel);
    return MSBDZipExtract(P(zip).fileSystemRepresentation, "Payload/Reynard.app/Frameworks/", d.fileSystemRepresentation, manifest, nil, why);
}
static NSString *Code(NSString *rel) { char o[65] = {0}; return MSBDMachOCodeID(P(rel).fileSystemRepresentation, o) ? @(o) : nil; }
static BOOL Exists_(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static NSString *Sha(NSString *rel) { char o[65] = {0}; return MSBDSHA256File(P(rel).fileSystemRepresentation, o) ? @(o) : nil; }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 3 && strcmp(argv[1], "codeid") == 0) {
            char o[65];
            if (!MSBDMachOCodeID(argv[2], o)) { fprintf(stderr, "not Mach-O: %s\n", argv[2]); return 1; }
            printf("%s\n", o); return 0;
        }
        if (argc != 2) { fprintf(stderr, "usage: test-webengine <work dir> | codeid <file>\n"); return 2; }
        W = @(argv[1]);
        NSString *why = nil;
        NSDictionary *m = ManifestOf(@"good.sha256");
        CHECK(m.count == 6, "the test manifest reads (6 files)");

        // ---- the zip reader: the good engine, stored and deflated entries, with and without the manifest
        long n = Unzip(@"good.zip", @"x-good", m, &why);
        CHECK(n == 6, "a good zip unpacks every file with the manifest");
        CHECK(MSBDWebEngineDirMatches(P(@"x-good").fileSystemRepresentation, m, nil, NO, nil, nil, NO, YES, &why), "the unpacked folder matches the manifest, nothing extra");
        CHECK([Sha(@"x-good/XUL") isEqual:Sha(@"src/XUL")] && [Sha(@"x-good/GeckoView.framework/Frameworks/defaults/pref/mobile.js") isEqual:Sha(@"src/GeckoView.framework/Frameworks/defaults/pref/mobile.js")], "unpacked bytes are the source's");
        struct stat st; lstat(P(@"x-good/XUL").fileSystemRepresentation, &st);
        CHECK((st.st_mode & 0777) == 0755, "an executable entry is written 0755");
        lstat(P(@"x-good/GeckoView.framework/Info.plist").fileSystemRepresentation, &st);
        CHECK((st.st_mode & 0777) == 0644, "a plain entry is written 0644");
        CHECK(!Exists_(P(@"x-good/Other.txt")), "an entry outside the prefix is not unpacked");
        CHECK(Unzip(@"good.zip", @"x-nomani", nil, &why) == 6, "a good zip unpacks without a manifest too");
        // made-to-fail zips: each must be refused, with a reason
        struct { NSString *zip, *reason; } bad[] = {
            { @"bad-dotdot.zip", @"name" }, { @"bad-abs.zip", @"name" }, { @"bad-link.zip", @"has a link in it" }, { @"bad-crc.zip", @"damaged" },
            { @"bad-extra.zip", @"doesn't" }, { @"bad-sha.zip", @"not the engine" }, { @"bad-missing.zip", @"lacks" }, { @"bad-encrypted.zip", @"encrypted" },
            { @"bad-twice.zip", @"twice" }, { @"bad-truncated.zip", @"zip" }, { @"bad-method.zip", @"can't read" }, { @"bad-inflate.zip", @"damaged" },
        };
        for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++) {
            why = nil;
            long r = Unzip(bad[i].zip, [@"x-" stringByAppendingString:bad[i].zip], m, &why);
            BOOL ok = r < 0 && [why rangeOfString:bad[i].reason].location != NSNotFound;
            if (!ok) printf("      %s: %ld (%s)\n", bad[i].zip.UTF8String, r, why.UTF8String);
            const char *label = [NSString stringWithFormat:@"made-to-fail zip %@ refused (%@)", bad[i].zip, bad[i].reason].UTF8String;
            CHECK(ok, label);
        }
        CHECK(!Exists_(P(@"evil")) && !Exists_(@"/tmp/weng-evil"), "nothing was written outside the destination");
        // a file already there (or a link planted there) is never written through
        NSString *d = Fresh(@"x-planted");
        symlink(P(@"planted-target").fileSystemRepresentation, [d stringByAppendingPathComponent:@"XUL"].fileSystemRepresentation);
        CHECK(MSBDZipExtract(P(@"good.zip").fileSystemRepresentation, "Payload/Reynard.app/Frameworks/", d.fileSystemRepresentation, m, nil, &why) < 0 && !Exists_(P(@"planted-target")), "a link planted at an entry's place is not written through");

        // ---- the manifest reader
        CHECK(!MSBDWebEngineManifestFrom(@"zz  ./a\n", &why), "a short line is refused");
        CHECK(!MSBDWebEngineManifestFrom([[@"" stringByPaddingToLength:64 withString:@"A" startingAtIndex:0] stringByAppendingString:@"  ./a\n"], &why), "upper-case hex is refused");
        NSString *h = [@"" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
        CHECK(!MSBDWebEngineManifestFrom([NSString stringWithFormat:@"%@  ./../a\n", h], &why), "a .. path is refused");
        CHECK(!MSBDWebEngineManifestFrom([NSString stringWithFormat:@"%@  /etc/a\n", h], &why), "an absolute path is refused");
        CHECK(!MSBDWebEngineManifestFrom([NSString stringWithFormat:@"%@  ./a\n%@  ./a\n", h, h], &why), "a path twice is refused");
        CHECK(!MSBDWebEngineManifestFrom(@"", &why), "an empty list is refused");
        CHECK([MSBDWebEngineManifestFrom([NSString stringWithFormat:@"%@  ./a/b\n%@ *c\n", h, h], &why) count] == 2, "sha256sum's two spellings read");

        // ---- code identity: what a re-signing changes is left out, a code change is not
        NSString *c0 = Code(@"mach/lib.dylib"), *c1 = Code(@"mach/lib-resigned.dylib"), *c2 = Code(@"mach/lib-codebyte.dylib");
        CHECK(c0 && c1 && c2, "code identities of thin Mach-O files");
        CHECK(![Sha(@"mach/lib.dylib") isEqual:Sha(@"mach/lib-resigned.dylib")], "(the re-signed copy's bytes differ)");
        CHECK([c0 isEqual:c1], "a re-signed copy has the same code identity");
        CHECK(![c0 isEqual:c2], "a copy with one code byte changed has another code identity");
        NSString *f0 = Code(@"mach/fat.dylib"), *f1 = Code(@"mach/fat-resigned.dylib");
        CHECK(f0 && [f0 isEqual:f1] && ![f0 isEqual:c0], "a fat file: each slice, re-signing left out");
        CHECK(Code(@"mach/unsigned.dylib") && ![Code(@"mach/unsigned.dylib") isEqual:Code(@"mach/lib-other.dylib")], "an unsigned file has a code identity (its whole slice)");
        NSString *e0 = Code(@"mach/exe-unsigned"), *e1 = Code(@"mach/exe-signed"), *e2 = Code(@"mach/exe-codebyte");
        CHECK(e0 && e1 && e2 && ![Sha(@"mach/exe-unsigned") isEqual:Sha(@"mach/exe-signed")], "code identities of an executable shipped unsigned, then signed");
        CHECK([e0 isEqual:e1], "an executable signed on install (as TrollStore signs xpcshell) has the code identity it had unsigned");
        CHECK(![e0 isEqual:e2], "...and one code byte changed in the signed copy is still seen");
        CHECK(!Code(@"src/GeckoView.framework/Info.plist"), "a plist is not Mach-O");
        CHECK(MSBDIsMachO(P(@"mach/lib.dylib").fileSystemRepresentation) == 1 && MSBDIsMachO(P(@"mach/fat.dylib").fileSystemRepresentation) == 1
              && MSBDIsMachO(P(@"src/GeckoView.framework/Info.plist").fileSystemRepresentation) == 0, "MSBDIsMachO");
        NSData *trunc = [[NSData dataWithContentsOfFile:P(@"mach/lib.dylib")] subdataWithRange:NSMakeRange(0, 40)];
        char o[65];
        CHECK(!MSBDMachOCodeIDBytes(trunc.bytes, trunc.length, o), "a cut Mach-O header is refused");

        // ---- the reuse check: a Reynard copy with re-signed Mach-O files matches by code identity only
        NSDictionary *codes = ManifestOf(@"good.codeid");
        CHECK(codes.count == 2, "the test code id list reads (2 Mach-O)");
        // (codesign, like TrollStore, re-seals GeckoView.framework when it signs its binary: the tool skips that one file, as here)
        NSSet *seal = [NSSet setWithObject:@"GeckoView.framework/_CodeSignature/CodeResources"];
        CHECK(MSBDWebEngineDirMatches(P(@"reynard/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why), "re-signed Reynard copy matches by code identity");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard/Frameworks").fileSystemRepresentation, m, codes, NO, seal, nil, NO, NO, &why), "...and not byte for byte");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard/Frameworks").fileSystemRepresentation, m, codes, YES, nil, nil, NO, NO, &why) && [why hasSuffix:@"CodeResources"], "...and not with its re-sealed CodeResources compared");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard-codebyte/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why) && [why isEqual:@"different XUL"], "a code byte changed in XUL: not reused");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard-js/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why) && [why rangeOfString:@"mobile.js"].location != NSNotFound, "a non-code file changed: not reused");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard-missing/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why) && [why isEqual:@"missing omni.ja"], "a file missing: not reused");
        CHECK(MSBDWebEngineDirMatches(P(@"reynard-seal/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why), "a changed CodeResources is skipped when told");
        CHECK(!MSBDWebEngineDirMatches(P(@"reynard-link/Frameworks").fileSystemRepresentation, m, codes, YES, seal, nil, NO, NO, &why) && [why isEqual:@"missing XUL"], "a link in Reynard's folder is not followed");
        CHECK(MSBDWebEngineDirMatches(P(@"x-good").fileSystemRepresentation, m, nil, NO, nil, nil, NO, YES, &why), "(control) our own copy matches before a change");
        [@"x" writeToFile:P(@"x-good/extra.txt") atomically:NO encoding:NSUTF8StringEncoding error:nil];
        CHECK(!MSBDWebEngineDirMatches(P(@"x-good").fileSystemRepresentation, m, nil, NO, nil, nil, NO, YES, &why) && [why hasPrefix:@"extra"], "an extra file in our own copy is found");
        CHECK(MSBDWebEngineDirMatches(P(@"x-good").fileSystemRepresentation, m, nil, NO, nil, [NSSet setWithObject:@"extra.txt"], NO, YES, &why), "...unless allowed");

        // ---- room: the rest of the download + the unpacked engine + 10 %
        long long all = kMSBDWebEngineSize + kMSBDWebEngineUnpackedBytes;
        CHECK(MSBDWebEngineRoomNeeded(0) == all + all / 10, "room before a download");
        CHECK(MSBDWebEngineRoomNeeded(-5) == MSBDWebEngineRoomNeeded(0), "room: a negative part counts as none");
        CHECK(MSBDWebEngineRoomNeeded(kMSBDWebEngineSize) == kMSBDWebEngineUnpackedBytes + kMSBDWebEngineUnpackedBytes / 10, "room with the whole download");
        CHECK(MSBDWebEngineRoomNeeded(LLONG_MAX) == MSBDWebEngineRoomNeeded(kMSBDWebEngineSize), "room: overflow-safe");
        CHECK(MSBDWebEngineRoomNeeded(50000000) < MSBDWebEngineRoomNeeded(0), "room shrinks as the download goes");
        CHECK(MSBDWebEngineRoomNeeded(0) > 450000000LL && MSBDWebEngineRoomNeeded(0) < 470000000LL, "room before a download is about 461 MB");
        CHECK(MSBDFreeBytesAt(W.fileSystemRepresentation) > 0 && MSBDFreeBytesAt("/nonexistent/x") == -1, "free bytes");

        // ---- the state and Settings' sentence
        BOOL working = NO;
        CHECK([MSBDWebEngineStateLine(nil, &working) hasPrefix:@"Downloads once with the first web app"] && !working, "no state: will download once");
        NSDictionary *s = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineDownloading, @"own", 56873635, kMSBDWebEngineSize, nil));
        CHECK([MSBDWebEngineStateLine(s, &working) isEqual:@"Downloading the web engine… 50 %"] && working, "downloading: percent, working");
        s = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineReady, @"reynard", 0, 0, nil));
        CHECK([MSBDWebEngineStateLine(s, &working) rangeOfString:@"Reynard"].location != NSNotFound && !working, "ready from Reynard");
        s = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"own", 5, 10, @"No room."));
        CHECK([MSBDWebEngineStateLine(s, &working) isEqual:@"No room."] && !working, "failed: its reason");
        NSMutableDictionary *bad1 = [MSBDWebEngineStateMake(MSBDWebEngineReady, @"own", 0, 0, nil) mutableCopy]; bad1[@"tag"] = @"0.21.0";
        CHECK(!MSBDWebEngineStateFrom(bad1), "a state of another engine version reads as none");
        bad1[@"tag"] = @kMSBDWebEngineTag; bad1[@"source"] = @"/tmp";
        CHECK(!MSBDWebEngineStateFrom(bad1), "a state with an unknown source reads as none");
        CHECK(!MSBDWebEngineStateFrom(@[@1]), "a state that is not a dictionary reads as none");
        NSDictionary *weird = MSBDWebEngineStateFrom(@{ @"phase": @"exploded", @"tag": @kMSBDWebEngineTag, @"source": @"", @"bytes": @0, @"total": @0, @"error": @"" });
        CHECK([MSBDWebEngineStateLine(weird, &working) hasPrefix:@"Downloads once"], "an unknown phase reads as absent");

        // ---- paths
        CHECK(MSBDWebEngineRelPathValid(@"a/b.js") && !MSBDWebEngineRelPathValid(@"a//b") && !MSBDWebEngineRelPathValid(@"./a") && !MSBDWebEngineRelPathValid(@"a/")
              && !MSBDWebEngineRelPathValid(@"a\\b") && !MSBDWebEngineRelPathValid(@"a\nb") && !MSBDWebEngineRelPathValid(@""), "relative path rule");

        // ---- a resumed download's Content-Range (review 282 W11)
        {
            long long f = 0, l = 0, t = 0;
            CHECK(MSBDWebEngineContentRange(@"bytes 500000-113747269/113747270", &f, &l, &t) && f == 500000 && l == 113747269 && t == 113747270, "Content-Range: first, last, size");
            CHECK(MSBDWebEngineContentRange(@"bytes 7-9/*", &f, &l, &t) && f == 7 && l == 9 && t == -1, "Content-Range: size unknown");
            CHECK(MSBDWebEngineContentRange(@" Bytes 0-0/1 ", &f, &l, &t) && f == 0 && t == 1, "Content-Range: case and spaces");
            NSArray *bad = @[@"", @"bytes", @"bytes */100", @"items 0-1/2", @"bytes 5-4/10", @"bytes 0-10/10", @"bytes -1-4/10", @"bytes 0-1-2/10", @"bytes 1-2", @"bytes a-2/3",
                             @"bytes 0-1/1x", @"bytes 0-99999999999999999999/1"];
            BOOL anyTaken = NO;
            for (NSString *b in bad) if (MSBDWebEngineContentRange(b, &f, &l, &t)) { anyTaken = YES; printf("taken: %s\n", b.UTF8String); }
            CHECK(!anyTaken && !MSBDWebEngineContentRange((NSString *)(id)@3, &f, &l, &t) && !MSBDWebEngineContentRange(nil, &f, &l, &t) && f == -1, "Content-Range: anything else refused");
        }

        printf("test-webengine: %d checks pass, %d fail\n", passes, fails);
        return fails ? 1 : 0;
    }
}
