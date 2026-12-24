// test-webappengineage.m -- Mac test of the web app engine age guard (372; common/WebEngineAge.h + common/WebEngine.h):
//   - real Gecko profile layout (profiles.ini -> <profile>/compatibility.ini, [Install...] Default=, nested relative paths, multiple profiles)
//   - fallback when profiles.ini is absent (direct compatibility.ini + immediate child dir scan)
//   - security & safety: IsRelative=0 ignored, ".." / absolute / symlink dir / symlink file / FIFO (O_NONBLOCK, never hangs) / >64 KB / bad UTF-8
//   - INI parsing: [Compatibility] vs other sections, LastVersion build suffix, version comparison, fail-open on unknown/malformed
//   - installed engine version read from GeckoView.framework/Frameworks/platform.ini (Milestone=) / application.ini (Version=), fallback to pin
//   - in-process Loader.c path parser & guard (MSBDWebAppParseExecPathC / MSBDWebAppGuardProcessC)
//   - alert wording including "Your sign-ins are kept."
// Run by tools/test-webappengineage.sh, which passes its work folder as argv[1].
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <signal.h>
#ifdef WAGE_AGE_HEADER
#include WAGE_AGE_HEADER
#endif
#ifdef WAGE_HEADER
#include WAGE_HEADER
#else
#include "../common/WebEngine.h"
#endif

static int fails = 0, checks = 0;
static void ok(NSString *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what.UTF8String); } }

static void writeStr(NSString *path, NSString *text) {
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    [text writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:nil];
}

int main(int argc, char **argv) {
    @autoreleasepool {
        alarm(15);   // fail fast if a FIFO ever blocked open()
        NSString *W = argc > 1 ? @(argv[1]) : NSTemporaryDirectory();
        NSString *ini162 = @"[Compatibility]\nLastVersion=162.0_20261215141104/20261215141104\nLastOSABI=Darwin\nLastPlatformDir=/var/jb/x\nLastAppDir=/var/jb/y\n";
        NSString *ini160 = @"[Compatibility]\nLastVersion=160.0_20261117195632/20261117195632\nLastOSABI=Darwin\n";
        NSString *ini163 = @"[Compatibility]\nLastVersion=163.0_20270101000000/20270101000000\nLastOSABI=Darwin\n";

        // ---- pinned Gecko version and profile root constant
        ok(@"pinned Gecko version is 162.0.2 (Reynard 0.26.0)", [@kMSBDWebEngineGeckoVersion isEqualToString:@"162.0.2"]);
        ok(@"profiles root is Library/Application Support/.mozilla/firefox",
           [@kMSBDWebAppProfilesRoot isEqualToString:@"Library/Application Support/.mozilla/firefox"]);

        // ---- version comparison & LastVersion parsing
        ok(@"same version: allowed", !MSBDWebAppEngineIsOlderThanProfile(@"162.0", ini162));
        ok(@"newer engine (major): allowed", !MSBDWebAppEngineIsOlderThanProfile(@"163.0", ini162));
        ok(@"newer engine (minor): allowed", !MSBDWebAppEngineIsOlderThanProfile(@"162.1", ini162));
        ok(@"newer engine (patch): allowed", !MSBDWebAppEngineIsOlderThanProfile(@"162.0.1", ini162));
        ok(@"older engine (160.0 vs 162.0): blocked", MSBDWebAppEngineIsOlderThanProfile(@"160.0", ini162));
        ok(@"older engine (minor 161.9 vs 162.0): blocked", MSBDWebAppEngineIsOlderThanProfile(@"161.9", ini162));
        ok(@"older engine (patch 162.0 vs 162.0.1): blocked",
           MSBDWebAppEngineIsOlderThanProfile(@"162.0", @"LastVersion=162.0.1_20261215/20261215\n"));
        ok(@"shorter engine version: 162 == 162.0 (allowed), 161 < 162.0 (blocked)",
           !MSBDWebAppEngineIsOlderThanProfile(@"162", ini162) && MSBDWebAppEngineIsOlderThanProfile(@"161", ini162));
        ok(@"older profile (160.0) on newer engine (162.0): allowed", !MSBDWebAppEngineIsOlderThanProfile(@"162.0", ini160));
        ok(@"build suffix without slash or empty suffix still stripped",
           MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=162.0_20261215\n")
           && MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=162.0_\n"));
        ok(@"CRLF, spaces around key/value, section header: read",
           MSBDWebAppEngineIsOlderThanProfile(@"160.0", @" [Compatibility]\r\n LastVersion = 162.0_20261215/20261215 \r\nLastOSABI=Darwin\r\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"162.0", @"[Compatibility]\r\nLastVersion=162.0_20261215\r\n"));
        ok(@"LastVersion in unrelated [Other] section is ignored (allowed)",
           !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"[Other]\nLastVersion=190.0_20261215\n"));
        ok(@"LastVersion in [Compatibility] after another section is read",
           MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"[Other]\nLastVersion=100.0_2020\n[Compatibility]\nLastVersion=162.0_20261215\n"));
        ok(@"XLastVersion or commented ;LastVersion/#LastVersion ignored",
           !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"[Compatibility]\nXLastVersion=190.0_2026\n;LastVersion=190.0_2026\n#LastVersion=190.0_2026\n"));

        // ---- fail-open on unknown / malformed
        ok(@"nil/empty/no-key/empty-value: allowed",
           !MSBDWebAppEngineIsOlderThanProfile(@"160.0", nil)
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"[Compatibility]\nLastOSABI=Darwin\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"[Compatibility]\nLastVersion=\n"));
        ok(@"malformed profile versions: allowed",
           !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=two.sixty_2026\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=162.0garbage\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=162..0_2026\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=162.0._2026\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=-1.0_2026\n")
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", @"LastVersion=99999999999999999999.0_2026\n"));
        ok(@"malformed engine versions and non-string inputs: allowed",
           !MSBDWebAppEngineIsOlderThanProfile(nil, ini162)
           && !MSBDWebAppEngineIsOlderThanProfile(@"", ini162)
           && !MSBDWebAppEngineIsOlderThanProfile(@"x.y", ini162)
           && !MSBDWebAppEngineIsOlderThanProfile(@"162.0a1", ini162)
           && !MSBDWebAppEngineIsOlderThanProfile(@"160.0", (id)@[@1]));

        // ---- alert text (exact 372 wording, plain, no em dashes, reassures sign-ins are kept)
        NSString *title = MSBDWebAppEngineAgeTitle(@"Wikipedia"), *msg = MSBDWebAppEngineAgeMessage(@"Wikipedia");
        ok(@"alert title and message include app name and 'Your sign-ins are kept.'",
           [title isEqualToString:@"“Wikipedia” can't open"]
           && [msg isEqualToString:@"“Wikipedia” was last used with a newer web engine. Update MacStatusBar&Dock to open it. Your sign-ins are kept."]);
        ok(@"alert fallback name is Web App and contains no em dash",
           [MSBDWebAppEngineAgeTitle(nil) isEqualToString:@"“Web App” can't open"]
           && [MSBDWebAppEngineAgeMessage(@"") isEqualToString:@"“Web App” was last used with a newer web engine. Update MacStatusBar&Dock to open it. Your sign-ins are kept."]
           && ![msg containsString:@"\u2014"] && ![title containsString:@"\u2014"]);

        // ---- installed engine version reading (platform.ini / application.ini / fallback)
        NSString *eng0221 = [W stringByAppendingPathComponent:@"eng-0.22.1"];
        writeStr([eng0221 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni],
                 @"[Build]\nBuildID=20261117195632\nMilestone=160.0\n");
        NSString *eng0251 = [W stringByAppendingPathComponent:@"eng-0.25.1"];
        writeStr([eng0251 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni],
                 @"[Build]\nBuildID=20261215141104\nMilestone=162.0\n");
        NSString *engAppOnly = [W stringByAppendingPathComponent:@"eng-apponly"];
        writeStr([engAppOnly stringByAppendingPathComponent:@kMSBDWebAppEngineAppIni],
                 @"[App]\nVendor=Mozilla\nName=Firefox\nVersion=161.5\n[Gecko]\nMinVersion=161.5\n");
        ok(@"reads Gecko 160.0 from 0.22.1 platform.ini",
           [MSBDWebAppEngineGeckoVersionAt(eng0221) isEqualToString:@"160.0"]);
        ok(@"reads Gecko 162.0 from 0.25.1 platform.ini",
           [MSBDWebAppEngineGeckoVersionAt(eng0251) isEqualToString:@"162.0"]);
        ok(@"falls back to application.ini [App] Version= when platform.ini is absent",
           [MSBDWebAppEngineGeckoVersionAt(engAppOnly) isEqualToString:@"161.5"]);
        ok(@"falls back to pinned kMSBDWebEngineGeckoVersion when engine folder is absent",
           [MSBDWebAppEngineGeckoVersionAt([W stringByAppendingPathComponent:@"missing-engine"]) isEqualToString:@kMSBDWebEngineGeckoVersion]
           && [MSBDWebAppEngineGeckoVersionAt(nil) isEqualToString:@kMSBDWebEngineGeckoVersion]);

        // ---- real Gecko container layout: profiles.ini -> <random>.default/compatibility.ini
        NSString *boxReal = [W stringByAppendingPathComponent:@"box-real"];
        NSString *rootReal = [boxReal stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootReal stringByAppendingPathComponent:@"profiles.ini"],
                 @"[General]\nStartWithLastProfile=1\nVersion=2\n\n[Profile0]\nName=default\nIsRelative=1\nPath=gxh65810.default\nDefault=1\n");
        writeStr([rootReal stringByAppendingPathComponent:@"gxh65810.default/compatibility.ini"], ini162);
        NSString *ev = nil, *pv = nil;
        ok(@"real profiles.ini layout: 0.22.1 (160.0) blocked against 162.0 profile",
           MSBDWebAppContainerBlockedByEngineAge(boxReal, eng0221, &ev, &pv)
           && [ev isEqualToString:@"160.0"] && [pv isEqualToString:@"162.0"]);
        ok(@"real profiles.ini layout: 0.25.1 (162.0) allowed against 162.0 profile",
           !MSBDWebAppContainerBlockedByEngineAge(boxReal, eng0251, nil, nil));

        // ---- multiple profiles + [Install...] Default= + nested relative path
        NSString *boxMulti = [W stringByAppendingPathComponent:@"box-multi"];
        NSString *rootMulti = [boxMulti stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootMulti stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nName=old\nIsRelative=1\nPath=aaa11111.default\n\n"
                  "[InstallABCDEF01]\nDefault=Profiles/bbb22222.default-release\n");
        writeStr([rootMulti stringByAppendingPathComponent:@"aaa11111.default/compatibility.ini"], ini160);
        writeStr([rootMulti stringByAppendingPathComponent:@"Profiles/bbb22222.default-release/compatibility.ini"], ini163);
        ok(@"multiple profiles & [Install...] nested path: 0.25.1 (162.0) blocked by second profile (163.0)",
           MSBDWebAppContainerBlockedByEngineAge(boxMulti, eng0251, &ev, &pv)
           && [ev isEqualToString:@"162.0"] && [pv isEqualToString:@"163.0"]);

        // ---- fallback when profiles.ini is absent: direct compatibility.ini AND immediate subdir scan
        NSString *boxDirect = [W stringByAppendingPathComponent:@"box-direct"];
        writeStr([[boxDirect stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot] stringByAppendingPathComponent:@"compatibility.ini"], ini163);
        ok(@"no profiles.ini: direct compatibility.ini still blocks older engine",
           MSBDWebAppContainerBlockedByEngineAge(boxDirect, eng0251, nil, nil));

        NSString *boxNoIni = [W stringByAppendingPathComponent:@"box-noini"];
        writeStr([[boxNoIni stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot] stringByAppendingPathComponent:@"xyz99999.default/compatibility.ini"], ini163);
        ok(@"no profiles.ini: immediate child profile dir compatibility.ini still blocks older engine",
           MSBDWebAppContainerBlockedByEngineAge(boxNoIni, eng0251, nil, nil));

        // ---- other files in profile dir are NEVER read
        NSString *boxOther = [W stringByAppendingPathComponent:@"box-other"];
        NSString *rootOther = [boxOther stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootOther stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nIsRelative=1\nPath=p1.default\n");
        writeStr([rootOther stringByAppendingPathComponent:@"p1.default/prefs.js"], @"LastVersion=199.0_2027\n");
        writeStr([rootOther stringByAppendingPathComponent:@"p1.default/msbd-cookies.json"], @"LastVersion=199.0_2027\n");
        ok(@"other files in profile folder are never read as compatibility.ini",
           !MSBDWebAppContainerBlockedByEngineAge(boxOther, eng0221, nil, nil));

        // ---- security: IsRelative=0, "..", absolute path, symlink dir, symlink file, FIFO, >64 KB, bad UTF-8
        NSString *outside = [W stringByAppendingPathComponent:@"outside-prof"];
        writeStr([outside stringByAppendingPathComponent:@"compatibility.ini"], ini163);

        NSString *boxAbs = [W stringByAppendingPathComponent:@"box-abs"];
        NSString *rootAbs = [boxAbs stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootAbs stringByAppendingPathComponent:@"safe.default/compatibility.ini"], ini160);
        writeStr([rootAbs stringByAppendingPathComponent:@"relzero.default/compatibility.ini"], ini163);
        writeStr([rootAbs stringByAppendingPathComponent:@"profiles.ini"],
                 [NSString stringWithFormat:@"[Profile0]\nIsRelative=1\nPath=safe.default\n"
                                             "[Profile1]\nIsRelative=0\nPath=relzero.default\n"
                                             "[Profile2]\nIsRelative=0\nPath=%@\n"
                                             "[Profile3]\nIsRelative=1\nPath=../outside-prof\n"
                                             "[Profile4]\nIsRelative=1\nPath=%@\n", outside, outside]);
        ok(@"IsRelative=0, '..' traversal, and absolute Path= are never followed",
           !MSBDWebAppContainerBlockedByEngineAge(boxAbs, eng0221, nil, nil));

        NSString *boxSymDir = [W stringByAppendingPathComponent:@"box-symdir"];
        NSString *rootSymDir = [boxSymDir stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootSymDir stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nIsRelative=1\nPath=linkprof.default\n");
        symlink(outside.fileSystemRepresentation, [rootSymDir stringByAppendingPathComponent:@"linkprof.default"].fileSystemRepresentation);
        ok(@"symlink profile directory is not followed (O_NOFOLLOW)",
           !MSBDWebAppContainerBlockedByEngineAge(boxSymDir, eng0221, nil, nil));

        NSString *boxSymRoot = [W stringByAppendingPathComponent:@"box-symroot"];
        NSString *mozParent = [boxSymRoot stringByAppendingPathComponent:@"Library/Application Support/.mozilla"];
        [[NSFileManager defaultManager] createDirectoryAtPath:mozParent withIntermediateDirectories:YES attributes:nil error:nil];
        symlink(rootReal.fileSystemRepresentation, [mozParent stringByAppendingPathComponent:@"firefox"].fileSystemRepresentation);
        ok(@"symlink at intermediate directory (.mozilla/firefox) is not followed",
           !MSBDWebAppContainerBlockedByEngineAge(boxSymRoot, eng0221, nil, nil));

        NSString *boxSymFile = [W stringByAppendingPathComponent:@"box-symfile"];
        NSString *rootSymFile = [boxSymFile stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootSymFile stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nIsRelative=1\nPath=p1.default\n");
        [[NSFileManager defaultManager] createDirectoryAtPath:[rootSymFile stringByAppendingPathComponent:@"p1.default"] withIntermediateDirectories:YES attributes:nil error:nil];
        symlink([outside stringByAppendingPathComponent:@"compatibility.ini"].fileSystemRepresentation,
                [rootSymFile stringByAppendingPathComponent:@"p1.default/compatibility.ini"].fileSystemRepresentation);
        ok(@"symlink at compatibility.ini is not followed",
           !MSBDWebAppContainerBlockedByEngineAge(boxSymFile, eng0221, nil, nil));

        NSString *boxFifo = [W stringByAppendingPathComponent:@"box-fifo"];
        NSString *rootFifo = [boxFifo stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootFifo stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nIsRelative=1\nPath=p1.default\n");
        [[NSFileManager defaultManager] createDirectoryAtPath:[rootFifo stringByAppendingPathComponent:@"p1.default"] withIntermediateDirectories:YES attributes:nil error:nil];
        int fifoRc = mkfifo([rootFifo stringByAppendingPathComponent:@"p1.default/compatibility.ini"].fileSystemRepresentation, 0600);
        ok(@"FIFO at compatibility.ini does not block (O_NONBLOCK) and allows",
           fifoRc == 0 && !MSBDWebAppContainerBlockedByEngineAge(boxFifo, eng0221, nil, nil));

        NSString *boxBig = [W stringByAppendingPathComponent:@"box-big"];
        NSString *rootBig = [boxBig stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([rootBig stringByAppendingPathComponent:@"profiles.ini"],
                 @"[Profile0]\nIsRelative=1\nPath=p1.default\n");
        [[NSFileManager defaultManager] createDirectoryAtPath:[rootBig stringByAppendingPathComponent:@"p1.default"] withIntermediateDirectories:YES attributes:nil error:nil];
        NSMutableData *big = [NSMutableData dataWithLength:64 * 1024 + 1];
        memset(big.mutableBytes, 'a', big.length);
        memcpy(big.mutableBytes, "[Compatibility]\nLastVersion=199.0_2027\n", 39);
        [big writeToFile:[rootBig stringByAppendingPathComponent:@"p1.default/compatibility.ini"] atomically:NO];
        ok(@"compatibility.ini over 64 KB is rejected (allowed)",
           !MSBDWebAppContainerBlockedByEngineAge(boxBig, eng0221, nil, nil));

        unsigned char badUtf8[] = { 0xff, 0xfe, 'L', 'a', 's', 't', 'V', 'e', 'r', 's', 'i', 'o', 'n', '=', '1', '9', '9', '.', '0', '\n' };
        [[NSData dataWithBytes:badUtf8 length:sizeof badUtf8]
            writeToFile:[rootBig stringByAppendingPathComponent:@"p1.default/compatibility.ini"] atomically:NO];
        ok(@"non-UTF-8 compatibility.ini is rejected (allowed)",
           !MSBDWebAppContainerBlockedByEngineAge(boxBig, eng0221, nil, nil));

        // ---- in-process Loader.c path parsing & end-to-end MSBDWebAppGuardProcessC
        char aid[64], bdir[PATH_MAX];
        uint64_t st = 0;
        ok(@"parses main web app executable path and 64-bit state",
           MSBDWebAppParseExecPathC("/var/jb/Applications/local.webapp.0123456789abcdef.app/WebApp-0123456789abcdef", aid, sizeof aid, bdir, sizeof bdir, &st) == 1
           && strcmp(aid, "local.webapp.0123456789abcdef") == 0
           && strcmp(bdir, "/var/jb/Applications/local.webapp.0123456789abcdef.app") == 0
           && st == 0x0123456789abcdefULL);
        ok(@"rejects helper appex, ts_ptrace_jit, mismatched hex, and non-web-apps",
           MSBDWebAppParseExecPathC("/var/jb/Applications/local.webapp.0123456789abcdef.app/PlugIns/Reynard Helper.appex/WebApp-0123456789abcdef Helper", NULL, 0, NULL, 0, NULL) == 0
           && MSBDWebAppParseExecPathC("/var/jb/Applications/local.webapp.0123456789abcdef.app/ts_ptrace_jit", NULL, 0, NULL, 0, NULL) == 0
           && MSBDWebAppParseExecPathC("/var/jb/Applications/local.webapp.0123456789abcdef.app/WebApp-fedcba9876543210", NULL, 0, NULL, 0, NULL) == 0
           && MSBDWebAppParseExecPathC("/var/jb/Applications/local.webapp.0123456789ABCDEF.app/WebApp-0123456789ABCDEF", NULL, 0, NULL, 0, NULL) == 0
           && MSBDWebAppParseExecPathC("/System/Library/CoreServices/SpringBoard.app/SpringBoard", NULL, 0, NULL, 0, NULL) == 0);

        NSString *fakeApp = [W stringByAppendingPathComponent:@"local.webapp.a1b2c3d4e5f60708.app"];
        [[NSFileManager defaultManager] createDirectoryAtPath:fakeApp withIntermediateDirectories:YES attributes:nil error:nil];
        symlink(eng0221.fileSystemRepresentation, [fakeApp stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation);
        NSString *fakeExec = [fakeApp stringByAppendingPathComponent:@"WebApp-a1b2c3d4e5f60708"];
        char engOut[64], profOut[64];
        uint64_t gState = 0;
        ok(@"MSBDWebAppGuardProcessC blocks web app linked to 0.22.1 (160.0) opening 162.0 profile (even when the fallback is newer)",
           MSBDWebAppGuardProcessC(fakeExec.fileSystemRepresentation, boxReal.fileSystemRepresentation, kMSBDWebEngineGeckoVersion, engOut, sizeof engOut, profOut, sizeof profOut, &gState) == 1
           && strcmp(engOut, "160.0") == 0 && strcmp(profOut, "162.0") == 0 && gState == 0xa1b2c3d4e5f60708ULL);

        unlink([fakeApp stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation);
        symlink(eng0251.fileSystemRepresentation, [fakeApp stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation);
        ok(@"MSBDWebAppGuardProcessC allows web app linked to 0.25.1 (162.0) opening 162.0 profile",
           MSBDWebAppGuardProcessC(fakeExec.fileSystemRepresentation, boxReal.fileSystemRepresentation, kMSBDWebEngineGeckoVersion, engOut, sizeof engOut, profOut, sizeof profOut, &gState) == 0);

        // ---- the files as a test web app wrote them on a lab iPad (372 rounds, 21 Dec; only the preboot folder name is replaced) and the engine's
        //      own ini files as shipped in Reynard 0.25.1's tipa: the profile last used on 0.25.1 (162.0) is refused on 0.22.1 (160.0), allowed on 0.25.1
        NSString *pre = @"/private/preboot/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/dopamine-XxXxXx/procursus";
        NSString *devFw = [pre stringByAppendingString:@"/Applications/local.webapp.ceac21564660c2b4.app/Frameworks/GeckoView.framework/Frameworks"];
        NSString *devIni162 = [NSString stringWithFormat:@"[Compatibility]\nLastVersion=162.0_20261215141104/20261215141104\nLastOSABI=Darwin_aarch64-gcc3\nLastPlatformDir=%@\nLastAppDir=%@\n", devFw, devFw];
        NSString *devIni160 = [NSString stringWithFormat:@"[Compatibility]\nLastVersion=160.0_20261117160843/20261117160843\nLastOSABI=Darwin_aarch64-gcc3\nLastPlatformDir=%@\nLastAppDir=%@\n", devFw, devFw];
        NSString *devProfiles = @"[General]\nStartWithLastProfile=1\nVersion=2\n\n[Profile0]\nName=default\nIsRelative=1\nPath=4q4nywb3.default\nDefault=1\n\n";
        NSString *devEng160 = [W stringByAppendingPathComponent:@"dev-eng-0.22.1"];
        writeStr([devEng160 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni], @"[Build]\nBuildID=20261117160843\nMilestone=160.0\n");
        NSString *devEng162 = [W stringByAppendingPathComponent:@"dev-eng-0.25.1"];
        writeStr([devEng162 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni], @"[Build]\nBuildID=20261215141104\nMilestone=162.0\n");
        writeStr([devEng162 stringByAppendingPathComponent:@kMSBDWebAppEngineAppIni],
                 @"; This file is not used. If you modify it and want the application to use\n; your modifications, start with the \"-app /path/to/application.ini\"\n; argument.\n"
                  "[App]\nVendor=Mozilla\nName=Firefox\nRemotingName=firefox-default\nCodeName=None\nVersion=162.0\nBuildID=20261215141104\nID={8e3ba928-3798-4bcd-9b64-c788f2d954d3}\n\n"
                  "[Gecko]\nMinVersion=162.0\nMaxVersion=162.0\n\n[XRE]\n");
        NSString *devBox = [W stringByAppendingPathComponent:@"dev-box"];
        NSString *devRoot = [devBox stringByAppendingPathComponent:@kMSBDWebAppProfilesRoot];
        writeStr([devRoot stringByAppendingPathComponent:@"profiles.ini"], devProfiles);
        writeStr([devRoot stringByAppendingPathComponent:@"4q4nywb3.default/compatibility.ini"], devIni162);
        ok(@"device files: profile last used on 0.25.1 refused on 0.22.1, allowed on 0.25.1",
           MSBDWebAppContainerBlockedByEngineAge(devBox, devEng160, &ev, &pv) && [ev isEqualToString:@"160.0"] && [pv isEqualToString:@"162.0"]
           && !MSBDWebAppContainerBlockedByEngineAge(devBox, devEng162, nil, nil));
        writeStr([devRoot stringByAppendingPathComponent:@"4q4nywb3.default/compatibility.ini"], devIni160);
        ok(@"device files: profile last used on 0.22.1 opens on 0.22.1 and on 0.25.1 (the update path)",
           !MSBDWebAppContainerBlockedByEngineAge(devBox, devEng160, nil, nil) && !MSBDWebAppContainerBlockedByEngineAge(devBox, devEng162, nil, nil));
        // 514: Reynard 0.26.0 (Gecko 162.0.2, its own ini files' values): the update from 0.25.1 opens the profile; back on 0.25.1 it is refused
        NSString *devEng1622 = [W stringByAppendingPathComponent:@"dev-eng-0.26.0"];
        writeStr([devEng1622 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni], @"[Build]\nBuildID=20261222152234\nMilestone=162.0.2\n");
        writeStr([devRoot stringByAppendingPathComponent:@"4q4nywb3.default/compatibility.ini"], devIni162);
        BOOL updateOpens = !MSBDWebAppContainerBlockedByEngineAge(devBox, devEng1622, nil, nil);
        writeStr([devRoot stringByAppendingPathComponent:@"4q4nywb3.default/compatibility.ini"],
                 [devIni162 stringByReplacingOccurrencesOfString:@"162.0_20261215141104/20261215141104" withString:@"162.0.2_20261222152234/20261222152234"]);
        ok(@"device files: profile last used on 0.25.1 opens on 0.26.0; last used on 0.26.0 (162.0.2) refused on 0.25.1 (162.0), allowed on 0.26.0",
           updateOpens && MSBDWebAppContainerBlockedByEngineAge(devBox, devEng162, &ev, &pv) && [ev isEqualToString:@"162.0"] && [pv isEqualToString:@"162.0.2"]
           && !MSBDWebAppContainerBlockedByEngineAge(devBox, devEng1622, nil, nil));
        [[NSFileManager defaultManager] removeItemAtPath:[devEng162 stringByAppendingPathComponent:@kMSBDWebAppEnginePlatformIni] error:nil];
        ok(@"device files: 0.25.1's own application.ini read when platform.ini is gone",
           [MSBDWebAppEngineGeckoVersionAt(devEng162) isEqualToString:@"162.0"]);
        ok(@"device path form: the executable under the preboot procursus folder is recognised",
           MSBDWebAppParseExecPathC([[pre stringByAppendingString:@"/Applications/local.webapp.ceac21564660c2b4.app/WebApp-ceac21564660c2b4"] fileSystemRepresentation], aid, sizeof aid, bdir, sizeof bdir, &st) == 1
           && strcmp(aid, "local.webapp.ceac21564660c2b4") == 0 && st == 0xceac21564660c2b4ULL
           && [@(bdir) isEqualToString:[pre stringByAppendingString:@"/Applications/local.webapp.ceac21564660c2b4.app"]]);

        if (fails) printf("test-webappengineage: %d of %d checks FAILED\n", fails, checks);
        else printf("test-webappengineage: all %d checks pass\n", checks);
        return fails ? 1 : 0;
    }
}
