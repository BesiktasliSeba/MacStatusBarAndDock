// test-reynardlinks.m -- Mac test of common/ReynardLinks.h (1.9.3, brief 452): the version gate, the edit of Reynard's Info.plist and its undo (XML
// and binary, twice in a row), what is refused, the record's checks, when the root helper looks, its folder watch, the texts. Run by test-reynardlinks.sh.
#import <Foundation/Foundation.h>
#include "../common/ReynardLinks.h"
#include "../common/ReynardLinksWatch.h"

static int fails = 0, checks = 0;
static void ok(NSString *what, BOOL good) { checks++; if (!good) { fails++; printf("FAIL  %s\n", what.UTF8String); } }

static NSDictionary *Info(NSString *version, NSArray *schemes) {
    return @{ @"CFBundleIdentifier": @"com.minh-ton.Reynard", @"CFBundleShortVersionString": version, @"CFBundleExecutable": @"Reynard", @"MinimumOSVersion": @"13.0",
              @"CFBundleURLTypes": @[ @{ @"CFBundleURLName": @"com.minh-ton.Reynard", @"CFBundleURLSchemes": schemes } ], @"UIDeviceFamily": @[@1, @2] };
}
static NSData *Ser(id p, NSPropertyListFormat f) { return [NSPropertyListSerialization dataWithPropertyList:p format:f options:0 error:nil]; }
static NSData *Rec(NSDictionary *d) { return Ser(d, NSPropertyListBinaryFormat_v1_0); }

// The folder watch on a scratch copy of the apps' folder: every way Reynard changes is heard, also a second time; off is silent.
static void Watch(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *top = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"reynardwatch-%d", getpid()]];
    NSString *base = [top stringByAppendingPathComponent:@"Application"], *box = [base stringByAppendingPathComponent:@"BOX-1"], *app = [box stringByAppendingPathComponent:@"Reynard.app"];
    NSString *plist = [app stringByAppendingPathComponent:@"Info.plist"], *fresh = [top stringByAppendingPathComponent:@"fresh.app"];
    [fm createDirectoryAtPath:[base stringByAppendingPathComponent:@"OTHER/Other.app"] withIntermediateDirectories:YES attributes:nil error:nil];
    dispatch_queue_t q = dispatch_queue_create("watch", DISPATCH_QUEUE_SERIAL);
    __block int heard = 0;
    NSUInteger (^arm)(BOOL) = ^NSUInteger(BOOL on) { __block NSUInteger n; dispatch_sync(q, ^{ n = MSBDRLWatch(on ? MSBDRLWatchFolders(base) : nil, q, ^{ heard++; }); }); usleep(100000); dispatch_sync(q, ^{ heard = 0; }); return n; };
    BOOL (^told)(void) = ^BOOL { __block int h = 0; for (int i = 0; i < 100 && !h; i++) { usleep(20000); dispatch_sync(q, ^{ h = heard; }); } return h > 0; };
    void (^newApp)(NSString *) = ^(NSString *word) { [fm createDirectoryAtPath:fresh withIntermediateDirectories:YES attributes:nil error:nil]; [word writeToFile:[fresh stringByAppendingPathComponent:@"Info.plist"] atomically:NO encoding:NSUTF8StringEncoding error:nil]; };
    ok(@"watch: no Reynard, one folder", arm(YES) == 1);
    [fm createDirectoryAtPath:box withIntermediateDirectories:YES attributes:nil error:nil]; newApp(@"1"); [fm moveItemAtPath:fresh toPath:app error:nil];
    ok(@"watch: Reynard installed is heard, then three folders", told() && arm(YES) == 3);
    [@"2" writeToFile:plist atomically:YES encoding:NSUTF8StringEncoding error:nil];
    ok(@"watch: its Info.plist written anew is heard", told() && arm(YES) == 3);
    for (int i = 0; i < 2; i++) {   // (TrollStore's way: the old app out of its box, the new one in; the second time shows the new folder is watched)
        [fm removeItemAtPath:app error:nil]; newApp(@"3"); [fm moveItemAtPath:fresh toPath:app error:nil];
        ok([NSString stringWithFormat:@"watch: put on again in the same box is heard (%d)", i + 1], told() && arm(YES) == 3);
        [@"4" writeToFile:plist atomically:YES encoding:NSUTF8StringEncoding error:nil];
        ok([NSString stringWithFormat:@"watch: and the new one's Info.plist after it (%d)", i + 1], told() && arm(YES) == 3);
    }
    ok(@"watch: nothing changed, nothing heard", ({ usleep(300000); __block int h; dispatch_sync(q, ^{ h = heard; }); h == 0; }));
    [fm removeItemAtPath:box error:nil];
    ok(@"watch: Reynard deleted is heard, then one folder", told() && arm(YES) == 1);
    ok(@"watch: off, no folder", arm(NO) == 0);
    [fm createDirectoryAtPath:box withIntermediateDirectories:YES attributes:nil error:nil]; usleep(300000);
    ok(@"watch: off is silent", ({ __block int h; dispatch_sync(q, ^{ h = heard; }); h == 0; }));
    [fm removeItemAtPath:top error:nil];
}
int main(void) { @autoreleasepool {
    Watch();
    for (NSString *v in @[@"0.22.1", @"0.22.2", @"0.23", @"0.25.1", @"0.25.1-beta", @"1.0", @"1", @"0.100.0"]) ok([@"version taken: " stringByAppendingString:v], MSBDRLVersionOK(v));
    for (id v in @[@"0.22.0", @"0.22", @"0.17.1", @"0.9.9", @"0", @"", @"beta", @"0..1", @".22.1", @5, [NSNull null], @"123456789.0"]) ok([NSString stringWithFormat:@"version refused: %@", v], !MSBDRLVersionOK(v));
    ok(@"no version refused", !MSBDRLVersionOK(nil));

    NSPropertyListFormat fmts[] = { NSPropertyListXMLFormat_v1_0, NSPropertyListBinaryFormat_v1_0 };
    for (int i = 0; i < 2; i++) {
        NSString *n = i ? @"binary" : @"XML";
        NSData *in = Ser(Info(@"0.25.1", @[@"reynard"]), fmts[i]), *out = MSBDRLAdd(in);
        NSPropertyListFormat got = 0;
        NSDictionary *d = [NSPropertyListSerialization propertyListWithData:out ?: [NSData data] options:0 format:&got error:nil];
        ok([n stringByAppendingString:@": reynard, http, https, all else the same"], [d isEqual:Info(@"0.25.1", @[@"reynard", @"http", @"https"])]);
        ok([n stringByAppendingString:@": the format kept"], got == fmts[i]);
        ok([n stringByAppendingString:@": twice in a row, the same bytes"], [MSBDRLAdd(out) isEqual:out]);
        // (the bytes too in XML, whose keys are sorted; a binary list has no fixed order. The undo itself uses the saved bytes, never this.)
        NSData *back = MSBDRLRemove(out);
        ok([n stringByAppendingString:@": taken away again, all as before"], [MSBDRLParse(back, NULL) isEqual:MSBDRLParse(in, NULL)] && (i || [back isEqual:in]) && [MSBDRLRemove(in) isEqual:in]);
        ok([n stringByAppendingString:@": claims seen"], MSBDRLClaimsWeb(out) && !MSBDRLClaimsWeb(in));
    }
    NSData *half = MSBDRLAdd(Ser(Info(@"0.25.1", @[@"reynard", @"https"]), fmts[0]));
    ok(@"only one of the two there: the other added, none twice", [MSBDRLSchemes(MSBDRLParse(half, NULL)) isEqual:@[@"reynard", @"https", @"http"]]);
    NSMutableDictionary *two = [Info(@"0.25.1", @[@"reynard"]) mutableCopy];
    two[@"CFBundleURLTypes"] = @[ @{ @"CFBundleURLSchemes": @[@"other"] }, @{ @"CFBundleURLSchemes": @[@"reynard"] } ];
    NSDictionary *d2 = MSBDRLParse(MSBDRLAdd(Ser(two, fmts[0])), NULL);
    ok(@"only the type that claims reynard is changed", [d2[@"CFBundleURLTypes"][0][@"CFBundleURLSchemes"] isEqual:@[@"other"]] && [d2[@"CFBundleURLTypes"][1][@"CFBundleURLSchemes"] count] == 3);
    NSData *good = Ser(Info(@"0.25.1", @[@"reynard"]), fmts[0]);
    NSMutableDictionary *notR = [Info(@"0.25.1", @[@"reynard"]) mutableCopy]; notR[@"CFBundleIdentifier"] = @"com.example.other";
    NSMutableDictionary *noTypes = [Info(@"0.25.1", @[]) mutableCopy]; [noTypes removeObjectForKey:@"CFBundleURLTypes"];
    NSMutableDictionary *odd = [Info(@"0.25.1", @[]) mutableCopy]; odd[@"CFBundleURLTypes"] = @[@"x", @{ @"CFBundleURLSchemes": @"reynard" }];
    ok(@"another app's plist refused", !MSBDRLAdd(Ser(notR, fmts[0])) && !MSBDRLRemove(Ser(notR, fmts[0])));
    ok(@"no address types, odd ones, none of Reynard's: refused", !MSBDRLAdd(Ser(noTypes, fmts[0])) && !MSBDRLAdd(Ser(odd, fmts[0])) && !MSBDRLAdd(Ser(Info(@"0.25.1", @[@"x"]), fmts[0])));
    ok(@"a half-written file refused", !MSBDRLAdd([good subdataWithRange:NSMakeRange(0, good.length / 2)]) && !MSBDRLAdd([NSData data]) && !MSBDRLAdd(nil));
    ok(@"an oversized file refused", !MSBDRLAdd([NSMutableData dataWithLength:kMSBDReynardLinksPlistMax + 1]));

    NSData *claims = MSBDRLAdd(good), *newer = Ser(Info(@"0.26.0", @[@"reynard"]), fmts[0]);
    NSDictionary *on = @{ @"version": @1, @"on": @YES, @"original": good, @"claims": claims, @"registered": @YES, @"user": @NO };
    NSDictionary *(^with)(NSString *, id) = ^NSDictionary *(NSString *k, id v) { NSMutableDictionary *m = [on mutableCopy]; if (v) m[k] = v; else [m removeObjectForKey:k]; return m; };
    ok(@"record taken", MSBDRLRecordFrom(on) != nil && MSBDRLRecordFrom(with(@"on", @NO)) != nil && MSBDRLRecordFrom(@{ @"version": @1, @"on": @NO, @"note": @"old" }) != nil);
    ok(@"record refused: another version, no original, claims without the claims, two versions mixed, odd values",
       !MSBDRLRecordFrom(with(@"version", @2)) && !MSBDRLRecordFrom(with(@"original", nil)) && !MSBDRLRecordFrom(with(@"claims", good)) && !MSBDRLRecordFrom(with(@"original", newer))
       && !MSBDRLRecordFrom(@{ @"version": @1, @"on": @YES }) && !MSBDRLRecordFrom(with(@"registered", @"yes")) && !MSBDRLRecordFrom(with(@"note", @3)) && !MSBDRLRecordFrom(with(@"user", @"yes")) && !MSBDRLRecordFrom(@[]) && !MSBDRLRecordFrom(nil));
    NSString *f = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"msbd-rl-%d.plist", getpid()]], *l = [f stringByAppendingString:@".link"];
    [Rec(on) writeToFile:f atomically:YES]; chmod(f.fileSystemRepresentation, 0644); symlink(f.fileSystemRepresentation, l.fileSystemRepresentation);
    ok(@"record read", [MSBDRLRecordRead(f.fileSystemRepresentation, getuid()) isEqual:on]);
    ok(@"record not read: another owner, a link", !MSBDRLRecordRead(f.fileSystemRepresentation, getuid() + 1) && !MSBDRLRecordRead(l.fileSystemRepresentation, getuid()));
    chmod(f.fileSystemRepresentation, 0666);
    ok(@"record not read: writable by all", !MSBDRLRecordRead(f.fileSystemRepresentation, getuid()));
    unlink(f.fileSystemRepresentation); unlink(l.fileSystemRepresentation);

    ok(@"look: off, or as we left it: nothing", MSBDRLNeedFor(nil, good, 100) == MSBDRLNothing && MSBDRLNeedFor(on, claims, 100) == MSBDRLNothing && MSBDRLNeedFor(@{ @"version": @1, @"on": @NO, @"note": @"old" }, good, 100) == MSBDRLNothing);
    ok(@"look: Reynard updated or reinstalled, a run cut short, turning off cut short: now", MSBDRLNeedFor(on, newer, 100) == MSBDRLLookNow && MSBDRLNeedFor(on, good, 100) == MSBDRLLookNow
       && MSBDRLNeedFor(with(@"registered", nil), claims, 100) == MSBDRLLookNow && MSBDRLNeedFor(with(@"on", @NO), claims, 100) == MSBDRLLookNow);
    ok(@"look: an older version's record, which does not say what kind of app Reynard was: now", MSBDRLNeedFor(with(@"user", nil), claims, 100) == MSBDRLLookNow);
    NSDictionary *gone = with(@"missingSince", @1000.0);
    ok(@"look: Reynard gone: written down now, waited for, then looked at again; back again: now", MSBDRLNeedFor(on, nil, 1000) == MSBDRLLookNow && MSBDRLNeedFor(gone, nil, 1005) == MSBDRLLookLater
       && MSBDRLNeedFor(gone, nil, 1021) == MSBDRLLookNow && MSBDRLNeedFor(gone, nil, 10) == MSBDRLLookNow && MSBDRLNeedFor(gone, claims, 1005) == MSBDRLLookNow);

    NSString *o17 = MSBDRLFooter(on, YES, 17), *o18 = MSBDRLFooter(on, YES, 18), *f18 = MSBDRLFooter(nil, YES, 18), *none = MSBDRLFooter(nil, NO, 16);
    ok(@"texts: every one, short enough, no em dash, no promise about safety", ({ BOOL g = YES;
        for (NSString *t in @[o17, o18, f18, none, MSBDRLFooter(nil, YES, 15)]) { NSString *lo = t.lowercaseString;
            for (NSString *w in @[@"\u2014", @"secure", @"safe ", @"protect", @"hole", @"attack", @"root", @"plist"]) if ([lo containsString:w]) g = NO; if (t.length > 480) g = NO; } g; }));
    ok(@"texts: the three Safari cases named wherever the option can be on", [o17 containsString:kMSBDRLStillSafari] && [o18 containsString:kMSBDRLStillSafari] && [f18 containsString:kMSBDRLStillSafari]);
    ok(@"texts: 18 names its chooser and Safari first, 15-17 do not", [o18 containsString:@"choose Safari there first"] && ![o17 containsString:kMSBDRLChooserTitle]);
    ok(@"texts: why it turned itself off", ({ BOOL g = YES; for (NSString *x in @[@"removed", @"old", @"other", @"failed"]) if (![MSBDRLFooter(@{ @"version": @1, @"on": @NO, @"note": x }, YES, 16) hasPrefix:@"This was turned off because"]) g = NO; g; })
       && ![MSBDRLFooter(on, YES, 16) hasPrefix:@"This was"]);
    printf("test-reynardlinks rules: %d checks, %d failed\n", checks, fails);
} return fails ? 1 : 0; }
