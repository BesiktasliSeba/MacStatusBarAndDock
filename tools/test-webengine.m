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
        CHECK(MSBDWebEngineRoomNeeded(0) == (kMSBDWebEngineSize + kMSBDWebEngineUnpackedBytes) + (kMSBDWebEngineSize + kMSBDWebEngineUnpackedBytes) / 10
              && MSBDWebEngineRoomNeeded(0) > 400000000LL && MSBDWebEngineRoomNeeded(0) < 500000000LL, "room before a download: the pinned tipa + its engine + 10 % (446 MB for 0.26.0)");
        CHECK(MSBDFreeBytesAt(W.fileSystemRepresentation) > 0 && MSBDFreeBytesAt("/nonexistent/x") == -1, "free bytes");

        // ---- the state and Settings' sentence
        BOOL working = NO;
        CHECK([MSBDWebEngineStateLine(nil, &working) hasPrefix:@"Downloads once with the first web app"] && !working, "no state: will download once");
        // (323: the sentence names the pinned download's size, not an earlier pin's: 0.22.1 was 114 MB, 0.25.1 and 0.26.0 are 111 MB)
        NSString *sizeNamed = [NSString stringWithFormat:@"(about %lld MB)", (kMSBDWebEngineSize + 500000) / 1000000];
        CHECK([MSBDWebEngineStateLine(nil, &working) hasSuffix:sizeNamed], "no state: the size named is the pinned download's");
        NSDictionary *s = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineDownloading, @"own", (kMSBDWebEngineSize + 1) / 2, kMSBDWebEngineSize, nil));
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

        // ---- 370 (KT 18 Dec): the Web Engine footer names ONE size per state, never both, and nothing about copying from the Reynard app
        {
            NSString *dl = [NSString stringWithFormat:@"about %lld MB", (kMSBDWebEngineSize + 500000) / 1000000];
            NSString *room = [NSString stringWithFormat:@"about %lld MB", (kMSBDWebEngineUnpackedBytes + 500000) / 1000000];
            NSDictionary *own = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineReady, @"own", 0, 0, nil));
            NSDictionary *rey = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineReady, @"reynard", 0, 0, nil));
            NSDictionary *half = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineDownloading, @"own", (kMSBDWebEngineSize + 1) / 2, kMSBDWebEngineSize, nil));
            NSDictionary *bad = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, @"No room."));
            NSString *a = [NSString stringWithFormat:@"Web apps run on the engine of the Reynard browser (version %s). It uses %@ on this iPad. Deleting your last web app removes it.", kMSBDWebEngineTag, room];
            NSString *b = [NSString stringWithFormat:@"Web apps run on the engine of the Reynard browser. It downloads once with your first web app (%@).", dl];
            CHECK([MSBDWebEngineFooter(own, 3) isEqual:a], "footer (a) the engine on the iPad: KT's words, the room it uses");
            CHECK([MSBDWebEngineFooter(own, 0) isEqual:a] && [MSBDWebEngineFooter(rey, 2) isEqual:a], "footer (a) also with no record entry left or an engine copied from Reynard");
            CHECK([MSBDWebEngineFooter(nil, 0) isEqual:b] && [MSBDWebEngineFooter(weird, 0) isEqual:b], "footer (b) no engine yet, no web app: KT's words, the download");
            CHECK([MSBDWebEngineFooter(half, 0) isEqual:b] , "footer (b) while the first web app downloads it");
            NSString *c = MSBDWebEngineFooter(half, 2);
            CHECK([c rangeOfString:dl].location != NSNotFound && [c rangeOfString:@"first web app"].location == NSNotFound && [MSBDWebEngineFooter(nil, 1) isEqual:c],
                  "footer with web apps but no engine yet (a moved pin, Download Again): the download only, not 'your first web app'");
            // 514b: a failure's reason is too long for the row (iPadOS cut it off: "The web engine can't be downl..."): it stands in the text below,
            // whole, with no other size beside the ones it names itself; the row says only that the engine is not there
            NSString *full = @"The web engine needs 446 MB of free storage; this iPad has 120 MB. Free some storage and try again.";
            NSDictionary *noRoom = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, full));
            NSString *f1 = MSBDWebEngineFooter(noRoom, 4);
            CHECK([f1 hasPrefix:[full stringByAppendingString:@"\n\n"]] && [f1 rangeOfString:dl].location == NSNotFound && [f1 rangeOfString:room].location == NSNotFound
                  && [f1 rangeOfString:@"(version " kMSBDWebEngineTag ")"].location != NSNotFound && [MSBDWebEngineFooter(noRoom, 0) isEqual:f1] && [MSBDWebEngineFooter(bad, 0) hasPrefix:@"No room.\n\n"], "footer after a failure: its whole reason first, no second size");
            CHECK([MSBDWebEngineRowValue(noRoom) isEqual:@"Not downloaded"] && [MSBDWebEngineRowValue(own) isEqual:@"Downloaded"] && [MSBDWebEngineRowValue(half) isEqual:@"Downloading… 50 %"]
                  && [MSBDWebEngineRowValue(nil) isEqual:MSBDWebEngineStateLine(nil, NULL)] && [MSBDWebEngineStateLine(noRoom, NULL) isEqual:full], "the row: \"Not downloaded\" after a failure, else the state's sentence; the alerts keep the reason");
            NSDictionary *chk = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineVerifying, @"own", 0, 0, nil)), *set = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineUnpacking, @"own", 0, 0, nil));
            CHECK([MSBDWebEngineRowValue(chk) isEqual:@"Checking…"] && [MSBDWebEngineRowValue(set) isEqual:@"Setting up…"] && [MSBDWebEngineStateLine(half, NULL) isEqual:@"Downloading the web engine… 50 %"],
                  "the row's progress is short (the percentage was cut off), the alerts name the web engine");
            int bothSizes = 0, copyWords = 0, longDash = 0;
            for (NSString *f in @[MSBDWebEngineFooter(own, 1), MSBDWebEngineFooter(rey, 1), MSBDWebEngineFooter(nil, 0), MSBDWebEngineFooter(half, 0), c, f1]) {
                if ([f rangeOfString:dl].location != NSNotFound && [f rangeOfString:room].location != NSNotFound) bothSizes++;
                if ([f rangeOfString:@"copied" options:NSCaseInsensitiveSearch].location != NSNotFound || [f rangeOfString:@"Reynard app"].location != NSNotFound) copyWords++;
                if ([f rangeOfString:@"\u2014"].location != NSNotFound || [f rangeOfString:@"\u2013"].location != NSNotFound) longDash++;
            }
            CHECK(bothSizes == 0, "no footer names both sizes");
            CHECK(copyWords == 0 && longDash == 0, "no footer tells about copying from the Reynard app; no long dashes");
        }

        // ---- 334 (323-F3): a web app that ended before the engine of a new pin was set up -- what SpringBoard does and says
        {
            double now = [[NSDate date] timeIntervalSince1970];
            NSMutableDictionary *dl = [MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineDownloading, @"own", (kMSBDWebEngineSize + 1) / 2, kMSBDWebEngineSize, nil)) mutableCopy];
            NSDictionary *failed = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, @"The web engine is missing. Tap Download Again to get the web engine."));
            NSDictionary *ready = MSBDWebEngineStateFrom(MSBDWebEngineStateMake(MSBDWebEngineReady, @"own", 0, 0, nil));
            CHECK(MSBDWebEngineOpenNeed(YES, nil, now, 0) == MSBDWebEngineOpenNothing && MSBDWebEngineOpenNeed(YES, failed, now, 0) == MSBDWebEngineOpenNothing,
                  "334: the pinned engine ready: nothing (the app ended for another reason)");
            CHECK(MSBDWebEngineOpenNeed(NO, dl, now, 0) == MSBDWebEngineOpenShow, "334: a download under way (state 0 s old): its progress shown, no second ask");
            dl[@"at"] = @(now - 20);
            CHECK(MSBDWebEngineOpenNeed(NO, dl, now, 0) == MSBDWebEngineOpenShow, "334: a working state 20 s old still counts as work under way");
            dl[@"at"] = @(now - 45);
            CHECK(MSBDWebEngineOpenNeed(NO, dl, now, 0) == MSBDWebEngineOpenGet, "334: a working state 45 s old (the tool stopped): asked again");
            CHECK(MSBDWebEngineOpenNeed(NO, failed, now, 0) == MSBDWebEngineOpenGet && MSBDWebEngineOpenNeed(NO, nil, now, 0) == MSBDWebEngineOpenGet,
                  "334: failed or no state, nothing asked yet: the engine asked for");
            CHECK(MSBDWebEngineOpenNeed(NO, failed, now, now - 10) == MSBDWebEngineOpenShow, "334: asked 10 s ago: shown, not asked again");
            CHECK(MSBDWebEngineOpenNeed(NO, failed, now, now - 70) == MSBDWebEngineOpenGet, "334: asked 70 s ago and it failed since: asked again");
            CHECK(MSBDWebEngineOpenNeed(NO, ready, now, 0) == MSBDWebEngineOpenGet, "334: a ready state without the engine's folder is not trusted: asked");
            CHECK([MSBDWebEngineOpenTitle(@"YouTube") isEqual:@"“YouTube” can't open yet"], "334: the alert's title names the web app");
            dl[@"at"] = @(now);
            NSString *m = MSBDWebEngineOpenMessage(@"YouTube", NO, dl, 0);
            CHECK([m hasPrefix:@"Downloading the web engine… 50 %\n\n"] && [m hasSuffix:@"“YouTube” opens once it is set up."], "334: the message: Settings' progress sentence, then when the app opens");
            CHECK([MSBDWebEngineOpenMessage(@"YouTube", NO, failed, now + 1) hasPrefix:@"Getting the web engine…\n\n"], "334: just asked, no newer state yet: getting it");
            CHECK([MSBDWebEngineOpenMessage(@"YouTube", NO, dl, now - 1) hasPrefix:@"Downloading the web engine… 50 %"], "334: a state newer than the ask: its progress");
            CHECK([MSBDWebEngineOpenMessage(@"YouTube", NO, failed, now - 100) isEqual:failed[@"error"]], "334: failed after the ask: the reason alone (Settings > Web Apps has Download Again)");
            CHECK([MSBDWebEngineOpenMessage(@"YouTube", YES, failed, now) isEqual:@"The web engine is ready. Open “YouTube” again."], "334: ready: open the app again");
            // 375: the alert while the engine is being set up says plainly why (the example sentence; no mechanism, no em dash)
            NSString *whyText = @"This version runs web apps on a newer, more secure web engine.";
            CHECK([m rangeOfString:whyText].location != NSNotFound, "375: the can't-open-yet alert says why the engine is being set up");
            CHECK([m rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"\u2014"]].location == NSNotFound
                  && ![m containsString:@"Reynard"] && ![m containsString:@"Gecko"], "375: the alert's why has no mechanism words and no em dash");
            CHECK([MSBDWebEngineOpenMessage(@"YouTube", NO, failed, now + 1) containsString:whyText], "375: the alert while the ask is under way says why too");
            // 514b (544 E2): a web app the update could not rebuild, tapped: the tool's look is asked for, its answer is the alert's last words
            NSString *busy = MSBDWebAppUpdateMessage(@"YouTube", nil, 3);
            CHECK([busy isEqual:@"“YouTube” is being updated for this version of MacStatusBar&Dock. Its sign-ins are kept."], "514b: no answer yet: it is being updated");
            CHECK([MSBDWebAppUpdateMessage(@"YouTube", @"ok 2 apps, engine own, relinked 1, retired 0", 5) isEqual:@"“YouTube” is up to date now. Open it again."], "514b: rebuilt: open it again");
            CHECK([MSBDWebAppUpdateMessage(@"YouTube", @kMSBDWebAppNotUpdated ". “YouTube”: signing failed. Its sign-ins are kept.", 5)
                   isEqual:@"Not every web app could be updated. “YouTube”: signing failed. Its sign-ins are kept."], "514b: it can't be: the tool's reason, without its \"error: \"");
            CHECK([MSBDWebAppUpdateMessage(@"YouTube", nil, 121) containsString:@"did not answer"] && [MSBDWebAppUpdateMessage(@"YouTube", nil, 119) isEqual:busy], "514b: no answer for two minutes is said");
            CHECK([MSBDWebAppUpdateMessage(@"YouTube", nil, 121) hasSuffix:@"again over this one. Don't remove it first: that deletes your web apps."], "563: ... and that the package is installed over this one, not removed first");
            CHECK([MSBDWebAppUpdateMessage(nil, nil, 0) hasPrefix:@"“Web App” is"], "514b: an app without a name");
        }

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

        // ---- 314 (review 311 S3): what the download takes -- a redirect stays on https once the download began there (a command-line tool has no
        // App Transport Security to refuse a cleartext hop), at most kMSBDWebEngineMaxRedirects; an answer's length and a 206's range are the pin's
        {
            NSString *gh = @kMSBDWebEngineURL;
            NSURL *cdn = [NSURL URLWithString:@"https://release-assets.githubusercontent.com/github-production-release-asset/x?sig=1"];
            CHECK(MSBDWebEngineRedirectOK(gh, cdn, 0) && MSBDWebEngineRedirectOK(gh, cdn, kMSBDWebEngineMaxRedirects - 1), "redirect: https to https taken (GitHub's release link)");
            CHECK(!MSBDWebEngineRedirectOK(gh, [NSURL URLWithString:@"http://release-assets.githubusercontent.com/x"], 0), "redirect: https to http refused");
            CHECK(!MSBDWebEngineRedirectOK(gh, [NSURL URLWithString:@"HTTP://example.com/x"], 0) && !MSBDWebEngineRedirectOK(gh, [NSURL URLWithString:@"file:///etc/passwd"], 0)
                  && !MSBDWebEngineRedirectOK(gh, [NSURL URLWithString:@"ftp://example.com/x"], 0) && !MSBDWebEngineRedirectOK(gh, nil, 0), "redirect: any other scheme refused");
            CHECK(!MSBDWebEngineRedirectOK(gh, cdn, kMSBDWebEngineMaxRedirects) && kMSBDWebEngineMaxRedirects == 5, "redirect: the 6th refused");
            CHECK(MSBDWebEngineRedirectOK(@"http://127.0.0.1:9/e.tipa", [NSURL URLWithString:@"http://127.0.0.1:9/e2.tipa"], 0)
                  && !MSBDWebEngineRedirectOK(@"http://127.0.0.1:9/e.tipa", [NSURL URLWithString:@"file:///x"], 0), "redirect: a test pin on http (the Mac test's server) may stay on http, never another scheme");
            CHECK(MSBDWebEngineLengthOK(-1, 0, 100) && MSBDWebEngineLengthOK(100, 0, 100) && MSBDWebEngineLengthOK(60, 40, 100), "length: unknown, or exactly the rest of the pin");
            CHECK(!MSBDWebEngineLengthOK(101, 0, 100) && !MSBDWebEngineLengthOK(99, 0, 100) && !MSBDWebEngineLengthOK(61, 40, 100) && !MSBDWebEngineLengthOK(0, 0, 100),
                  "length: more, less or nothing refused");
            CHECK(MSBDWebEngineChunkFits(0, 100, 100) && MSBDWebEngineChunkFits(99, 1, 100) && !MSBDWebEngineChunkFits(99, 2, 100) && !MSBDWebEngineChunkFits(100, 1, 100)
                  && !MSBDWebEngineChunkFits(LLONG_MAX - 1, 5, LLONG_MAX), "chunk: never past the pin (overflow-safe)");
            CHECK(MSBDWebEngineRangeOK(@"bytes 40-99/100", 40, 100) && !MSBDWebEngineRangeOK(@"bytes 40-99/*", 40, 100) && !MSBDWebEngineRangeOK(@"bytes 40-98/100", 40, 100)
                  && !MSBDWebEngineRangeOK(@"bytes 41-99/100", 40, 100) && !MSBDWebEngineRangeOK(@"bytes 40-99/101", 40, 100) && !MSBDWebEngineRangeOK(nil, 40, 100),
                  "range: a 206 from the part's end to the pin's last byte, of the pinned size; '/*', short or other ranges refused");
        }

        printf("test-webengine: %d checks pass, %d fail\n", passes, fails);
        return fails ? 1 : 0;
    }
}
