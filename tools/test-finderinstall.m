// Mac test of Install for an .ipa in Finder (1.9.4): the FinderInstall section of statusbar/MSBDNativeWindowFinder.m, the code Finder runs. What an .ipa
// holds, read out of the zip without unpacking it (ours, another zip tool's, with long sizes, damaged and hostile ones: never read past, never huge),
// why this iPad can't run it, the question, the installer's reasons in plain words, the note before an app is shared. Run by test-finderinstall.sh.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <mach-o/loader.h>
#import "MSBDNativeTestStubs.h"
BOOL MSBDTestFinderIPAWrite(NSString *appPath, NSString *zip, BOOL (*stopped)(void *), void *ctx, NSString **why);
NSDictionary *MSBDTestFinderIPARead(NSString *path);
int MSBDTestFinderVersionCompare(NSString *a, NSString *b);
NSString *MSBDTestFinderIPAMinimum(NSDictionary *info);
NSString *MSBDTestFinderInstallRefusal(NSDictionary *ipa, NSDictionary *device);
BOOL MSBDTestFinderInstallAnywayOn(void);
NSDictionary *MSBDTestFinderInstallAnywayQuestion(NSDictionary *ipa, NSDictionary *device, NSString *name, NSDictionary *have);
NSDictionary *MSBDTestFinderInstallQuestion(NSDictionary *ipa, NSString *name, NSDictionary *have);
NSString *MSBDTestFinderInstallReason(NSError *err);
NSDictionary *MSBDTestFinderShareNote(NSArray<NSDictionary *> *apps);
#define Read MSBDTestFinderIPARead

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static NSFileManager *FM;
static NSString *Root;
static NSString *P(NSString *n) { return [Root stringByAppendingPathComponent:n]; }

static NSData *Exe(int cryptid, NSUInteger size) {   // (a 64-bit executable's start: its encryption command, then `size` bytes)
    NSMutableData *d = [NSMutableData data];
    struct mach_header_64 h = {MH_MAGIC_64, CPU_TYPE_ARM64, CPU_SUBTYPE_ARM64_ALL, MH_EXECUTE, 1, sizeof(struct encryption_info_command_64), 0, 0};
    struct encryption_info_command_64 e = {LC_ENCRYPTION_INFO_64, sizeof e, 0x4000, 0x8000, (uint32_t)cryptid, 0};
    [d appendBytes:&h length:sizeof h]; [d appendBytes:&e length:sizeof e];
    NSUInteger at = d.length; d.length = at + size; arc4random_buf((uint8_t *)d.mutableBytes + at, size);
    return d;
}
static NSDictionary *Info(void) {
    return @{@"CFBundleExecutable": @"Fix", @"CFBundleIdentifier": @"com.example.fix", @"CFBundleDisplayName": @"Fix It", @"CFBundleShortVersionString": @"1.10", @"MinimumOSVersion": @"18.0",
             @"UIDeviceFamily": @[@1, @2], @"CFBundleSupportedPlatforms": @[@"iPhoneOS"], @"UISupportedDevices": @[@"iPad13,4", @"iPad14,5"]};
}
static NSString *App(NSString *dir, NSDictionary *info, int cryptid, BOOL licence) {
    NSString *app = [P(dir) stringByAppendingPathComponent:@"Fix.app"];
    [FM createDirectoryAtPath:[app stringByAppendingPathComponent:@"SC_Info"] withIntermediateDirectories:YES attributes:nil error:nil];
    [info writeToFile:[app stringByAppendingPathComponent:@"Info.plist"] atomically:NO];
    [Exe(cryptid, 700000) writeToFile:[app stringByAppendingPathComponent:@"Fix"] atomically:NO];
    if (licence) [[@"sinf" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[app stringByAppendingPathComponent:@"SC_Info/Fix.sinf"] atomically:NO];
    return app;
}
static NSString *Ipa(NSString *app, NSString *name) { NSString *z = P(name), *why = nil; if (!MSBDTestFinderIPAWrite(app, z, NULL, NULL, &why)) printf("FAIL: no .ipa (%s)\n", why.UTF8String); return z; }
static NSError *Err(NSString *domain, NSString *legacy, NSString *text, NSError *under) {
    NSMutableDictionary *u = [NSMutableDictionary dictionary];
    if (legacy) u[@"LegacyErrorString"] = legacy;
    if (text) u[NSLocalizedDescriptionKey] = text;
    if (under) u[NSUnderlyingErrorKey] = under;
    return [NSError errorWithDomain:domain code:13 userInfo:u];
}

int main(void) {
    @autoreleasepool {
        if (getenv("OFFERED")) { printf("%d", MSBDTestFinderInstallAnywayOn()); return 0; }   // (a build that offers Install Anyway, or not)
        FM = [NSFileManager defaultManager];
        Root = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]; [FM createDirectoryAtPath:Root withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *app = App(@"s", Info(), 1, YES), *store = Ipa(app, @"store.ipa");

        // ---- reading ----
        NSDictionary *r = Read(store);
        CHECK([r[@"info"][@"CFBundleIdentifier"] isEqual:@"com.example.fix"] && [r[@"app"] isEqual:@"Fix.app"] && [r[@"store"] boolValue] && [r[@"licence"] boolValue], "our own .ipa of an App Store app: its Info.plist, encrypted, with its licence");
        CHECK([r[@"bytes"] unsignedLongLongValue] == [[FM attributesOfItemAtPath:store error:nil] fileSize] && [r[@"unpacked"] unsignedLongLongValue] > 700000, "  ... its size, and the app's");
        r = Read(Ipa(App(@"p", Info(), 0, NO), @"plain.ipa"));
        CHECK(r && ![r[@"store"] boolValue] && ![r[@"licence"] boolValue], "an app that isn't encrypted: not the App Store's");
        r = Read(Ipa(App(@"n", Info(), 1, NO), @"nolic.ipa"));
        CHECK([r[@"store"] boolValue] && ![r[@"licence"] boolValue], "encrypted without its licence files: said so");
        const char *other = getenv("OTHER_IPA");   // (made by Info-ZIP from the same app, stored and streamed: data descriptors, extra fields)
        if (other) for (NSString *o in [@(other) componentsSeparatedByString:@":"]) { r = Read(o); CHECK([r[@"info"][@"CFBundleIdentifier"] isEqual:@"com.example.shell"] && ![r[@"store"] boolValue], "another tool's .ipa: %s", o.lastPathComponent.UTF8String); }
        CHECK(other != NULL, "the other tool's files were handed in");
        CHECK(![FM contentsOfDirectoryAtPath:NSTemporaryDirectory() error:nil].count || ![[[FM contentsOfDirectoryAtPath:NSTemporaryDirectory() error:nil] componentsJoinedByString:@" "] containsString:@"msb-ipa-"], "nothing is left in tmp");

        // ---- damaged and hostile files: an answer, never a crash ----
        NSData *good = [NSData dataWithContentsOfFile:store];
        CHECK(!Read(P(@"none")) && !Read(Root), "no file, a folder: nothing");
        [[NSData data] writeToFile:P(@"empty.ipa") atomically:NO]; CHECK(!Read(P(@"empty.ipa")), "an empty file: nothing");
        [[@"not a zip at all, only some words" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:P(@"words.ipa") atomically:NO]; CHECK(!Read(P(@"words.ipa")), "not a zip: nothing");
        for (NSUInteger cut = 1; cut < good.length; cut += good.length / 23) { [[good subdataWithRange:NSMakeRange(0, good.length - cut)] writeToFile:P(@"cut.ipa") atomically:NO]; if (Read(P(@"cut.ipa"))) { CHECK(NO, "cut off by %lu bytes, read as whole", (unsigned long)cut); break; } }
        passes++;
        srandom(492);
        for (int i = 0; i < 400; i++) @autoreleasepool {   // (bytes changed at random, half of them in the directory at the end)
            NSMutableData *m = [good mutableCopy]; uint8_t *b = m.mutableBytes;
            for (int k = 0; k < 6; k++) { NSUInteger span = i & 1 ? 700 : m.length; b[m.length - 1 - (NSUInteger)random() % span] = (uint8_t)random(); }
            [m writeToFile:P(@"fuzz.ipa") atomically:NO]; (void)Read(P(@"fuzz.ipa"));
        }
        passes++;
        {   // (an Info.plist said to be 4 GB: refused, not made room for)
            NSMutableData *m = [good mutableCopy]; NSRange at = [m rangeOfData:[@"Payload/Fix.app/Info.plist" dataUsingEncoding:NSUTF8StringEncoding] options:NSDataSearchBackwards range:NSMakeRange(0, m.length)];
            uint32_t huge = 0xFFFFFFF0; [m replaceBytesInRange:NSMakeRange(at.location - 46 + 24, 4) withBytes:&huge];
            [m writeToFile:P(@"huge.ipa") atomically:NO]; CHECK(!Read(P(@"huge.ipa")), "an Info.plist said to unpack to 4 GB: refused");
        }
        {   // (two apps in one file; an app without an id)
            NSString *two = P(@"s2"); [FM createDirectoryAtPath:two withIntermediateDirectories:YES attributes:nil error:nil];
            NSMutableDictionary *i = [Info() mutableCopy]; [i removeObjectForKey:@"CFBundleIdentifier"];
            CHECK(!Read(Ipa(App(@"noid", i, 1, YES), @"noid.ipa")), "an app without an identifier: nothing to install");
            const char *twoapps = getenv("TWO_IPA"); CHECK(twoapps && !Read(@(twoapps)), "two apps in one .ipa: not one Finder installs");
        }

        // ---- versions ----
        CHECK(MSBDTestFinderVersionCompare(@"1.10", @"1.9") == 1 && MSBDTestFinderVersionCompare(@"18", @"18.0") == 0 && MSBDTestFinderVersionCompare(@"15.6.1", @"18.0") == -1 && MSBDTestFinderVersionCompare(@"17.5.1", @"17.5") == 1, "versions count number by number");
        CHECK([MSBDTestFinderIPAMinimum(Info()) isEqual:@"18"] && [MSBDTestFinderIPAMinimum(@{@"MinimumOSVersion": @"16.4"}) isEqual:@"16.4"] && !MSBDTestFinderIPAMinimum(@{}) && !MSBDTestFinderIPAMinimum(@{@"MinimumOSVersion": @[]}) && !MSBDTestFinderIPAMinimum(nil), "the lowest iPadOS: 18.0 reads 18; none when the app doesn't say");

        // ---- can this iPad run it ----
        NSDictionary *ipa = Read(store); NSNumber *room = @(50ULL << 30);
        NSString *(^no)(NSDictionary *, NSString *, NSArray *, NSNumber *) = ^(NSDictionary *a, NSString *os, NSArray *m, NSNumber *f) { return MSBDTestFinderInstallRefusal(a, @{@"os": os, @"models": m, @"free": f}); };
        CHECK([no(ipa, @"15.6.1", @[@"iPad13,4"], room) isEqual:@"It needs iPadOS 18 or later. This iPad has 15.6.1."], "too old an iPadOS: %s", no(ipa, @"15.6.1", @[@"iPad13,4"], room).UTF8String);
        CHECK(!no(ipa, @"18.0", @[@"iPad13,4"], room) && !no(ipa, @"18.5", @[@"iPad13,6", @"iPad13,4"], room), "the lowest one itself, a newer one; this iPad under any of its names: it goes on");
        CHECK([no(ipa, @"18.5", @[@"iPad6,7"], room) isEqual:@"This copy is made for other iPad models."], "a copy made for other iPads");
        CHECK(!no(ipa, @"18.5", @[], room), "this iPad's names not known: left to the installer");
        CHECK([no(ipa, @"18.5", @[@"iPad13,4"], @(200ULL << 20)) isEqual:@"There isn't enough free space on this iPad."], "a full iPad");
        CHECK([no(Read(P(@"nolic.ipa")), @"18.5", @[@"iPad13,4"], room) containsString:@"no App Store licence"], "a copy without its licence");
        NSDictionary *(^with)(NSDictionary *) = ^(NSDictionary *x) { NSMutableDictionary *i = [Info() mutableCopy], *a = [ipa mutableCopy]; [i addEntriesFromDictionary:x]; a[@"info"] = i; return (NSDictionary *)a; };
        CHECK([no(with(@{@"CFBundleSupportedPlatforms": @[@"AppleTVOS"]}), @"18.5", @[@"iPad13,4"], room) isEqual:@"This app isn't made for iPad."] && [no(with(@{@"UIDeviceFamily": @[@3]}), @"18.5", @[@"iPad13,4"], room) isEqual:@"This app isn't made for iPad."], "an Apple TV app");
        CHECK(!no(with(@{@"UIDeviceFamily": @[@1]}), @"18.5", @[@"iPad13,4"], room) && !no(with(@{@"UIDeviceFamily": @1, @"UISupportedDevices": @"x", @"CFBundleSupportedPlatforms": @{}}), @"18.5", @[@"iPad13,4"], room), "an iPhone app runs on an iPad; odd values say nothing");

        // ---- Install Anyway ----
        NSDictionary *(^any)(NSDictionary *, NSString *, NSArray *, NSNumber *, NSDictionary *) = ^(NSDictionary *a, NSString *os, NSArray *m, NSNumber *f, NSDictionary *have) { return MSBDTestFinderInstallAnywayQuestion(a, @{@"os": os, @"models": m, @"free": f}, @"Fix It", have); };
        NSDictionary *w = any(ipa, @"15.6.1", @[@"iPad13,4"], room, nil);
        CHECK([w[@"t"] isEqual:@"Install “Fix It” anyway?"] && [w[@"m"] isEqual:@"It needs iPadOS 18 or later. This iPad has 15.6.1. It may not open, or close at once.\nFrom the App Store: it opens only with the Apple ID that got it.\nThis is only for this one install."], "too old an iPadOS: the user decides: %s", [w[@"m"] UTF8String]);
        CHECK([any(ipa, @"18.5", @[@"iPad6,7"], room, nil)[@"m"] hasPrefix:@"This copy is made for other iPad models. It may not open"], "other iPad models: the same");
        CHECK([any(ipa, @"15.6.1", @[@"iPad13,4"], room, @{@"CFBundleShortVersionString": @"1.2"})[@"m"] containsString:@"\nIt replaces version 1.2, which this iPad can run."], "said when a version that runs here would go");
        CHECK(!any(ipa, @"18.5", @[@"iPad13,4"], room, nil), "nothing against it: the usual question");
        CHECK(!any(ipa, @"15.6.1", @[@"iPad13,4"], @(200ULL << 20), nil) && !any(Read(P(@"nolic.ipa")), @"15.6.1", @[@"iPad13,4"], room, nil) && !any(with(@{@"UIDeviceFamily": @[@3]}), @"15.6.1", @[@"iPad13,4"], room, nil), "a full iPad, no licence, not for iPad: never offered, whatever else");

        // ---- the question ----
        NSDictionary *q = MSBDTestFinderInstallQuestion(ipa, @"Fix It", nil);
        CHECK([q[@"t"] isEqual:@"Install “Fix It”?"] && [q[@"m"] hasPrefix:@"Version 1.10, "] && [q[@"m"] hasSuffix:@"\nFrom the App Store: it opens only with the Apple ID that got it."], "new here: %s", [q[@"m"] UTF8String]);
        q = MSBDTestFinderInstallQuestion(ipa, @"Fix It", @{@"CFBundleShortVersionString": @"2.0"});
        CHECK([q[@"t"] isEqual:@"Install an older version of “Fix It”?"] && [q[@"m"] containsString:@"This iPad has version 2.0."], "an older one is asked about");
        q = MSBDTestFinderInstallQuestion(ipa, @"Fix It", @{@"CFBundleShortVersionString": @"1.9"});
        CHECK([q[@"t"] isEqual:@"Install “Fix It”?"] && [q[@"m"] containsString:@"It replaces version 1.9."], "a newer one says what it replaces");
        q = MSBDTestFinderInstallQuestion(ipa, @"Fix It", @{@"CFBundleShortVersionString": @"1.10"});
        CHECK([q[@"t"] isEqual:@"Install “Fix It” again?"], "the same one");

        // ---- the installer's reasons ----
        NSError *deep = Err(@"MIInstallerErrorDomain", @"DeviceOSVersionTooLow", @"App requires 18.0", nil);
        CHECK([MSBDTestFinderInstallReason(Err(@"IXErrorDomain", nil, @"The operation couldn't be completed.", deep)) isEqual:@"The app needs a newer iPadOS than this iPad has."], "a known reason under iPadOS's own error, in plain words");
        CHECK([MSBDTestFinderInstallReason(Err(@"IXErrorDomain", nil, @"Outer.", Err(@"X", @"SomethingNew", @"Inner words.", nil))) isEqual:@"Inner words."], "an unknown one: its innermost words");
        CHECK([MSBDTestFinderInstallReason([NSError errorWithDomain:@"IXUserPresentableErrorDomain" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Unable to Install", NSLocalizedFailureReasonErrorKey: @"You need to update this iPad.", NSUnderlyingErrorKey: Err(@"X", nil, @"0xe8008001", nil)}]) isEqual:@"You need to update this iPad."], "iPadOS's own sentence for a person comes before an inner code");
        CHECK(MSBDTestFinderInstallReason(nil).length && MSBDTestFinderInstallReason(Err(@"X", nil, [@"" stringByPaddingToLength:900 withString:@"word " startingAtIndex:0], nil)).length <= 241, "none, and a very long one");

        // ---- the note before sharing ----
        NSDictionary *a18 = @{@"enc": @1, @"min": @"18"}, *a16 = @{@"enc": @1, @"min": @"16.4"}, *own = @{@"enc": @0, @"min": @"15"};
        NSDictionary *n = MSBDTestFinderShareNote(@[a18]);
        CHECK([n[@"t"] isEqual:@"This app is from the App Store."] && [n[@"m"] isEqual:@"The other iPad needs iPadOS 18 or later.\nIt only opens on your own iPads, signed in with the same Apple ID.\nThe file has your name in it."], "an App Store app, three short lines, the last one that the file has your name in it: %s", [n[@"m"] UTF8String]);
        n = MSBDTestFinderShareNote(@[a16, a18]);
        CHECK([n[@"t"] isEqual:@"These apps are from the App Store."] && [n[@"m"] hasPrefix:@"The other iPad needs iPadOS 18 or later for all of them.\nThey only open"] && [n[@"m"] hasSuffix:@"\nThe files have your name in them."], "two: the higher one counts; the files have your name in them");
        n = MSBDTestFinderShareNote(@[own]);
        CHECK([n[@"m"] isEqual:@"The other iPad needs iPadOS 15 or later.\nThe other iPad needs TrollStore to install it."] && ![n[@"m"] containsString:@"your name"], "an app that isn't from the App Store: %s", [n[@"m"] UTF8String]);
        CHECK([MSBDTestFinderShareNote(@[a18, own])[@"t"] isEqual:@"One of these apps is from the App Store."] && [MSBDTestFinderShareNote(@[a18, a16, own])[@"t"] isEqual:@"2 of these apps are from the App Store."], "mixed");
        CHECK(!MSBDTestFinderShareNote(@[]) && !MSBDTestFinderShareNote(@[@{@"enc": @-1, @"min": @""}]) && [MSBDTestFinderShareNote(@[@{@"enc": @1, @"min": @""}])[@"m"] hasPrefix:@"It only opens"], "nothing known, nothing said; no lowest version: the other line alone");

        [FM removeItemAtPath:Root error:nil];
        printf("test-finderinstall: %d passed, %d failed\n", passes, fails);
    }
    return fails ? 1 : 0;
}
