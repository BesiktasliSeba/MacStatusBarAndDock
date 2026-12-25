// test-installanyway.m -- Mac test of Install Anyway (1.9.4), run by test-installanyway.sh.
//   host <part> <folder> <app> <version>: a stand-in installd. It has an MIBundle that says no as Apple's does, loads the part as built from
//     installanyway/InstallAnyway.m, asks both questions and prints what came. CRASH=start / permit: the part ends the process there. SHAPE=other:
//     an MIBundle whose methods are not as expected.
//   rules <folder>: the request, the permit, the part's files (common/InstallAnyway.h, common/InstallAnywayMark.h).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include "../common/InstallAnyway.h"

const char *gIADirs[2]; const char *gIAPermit; const char *gIAState; uid_t gIAOwner;
void MSBDIATestStep(const char *where) { const char *c = getenv("CRASH"); if (c && !strcmp(c, where)) { signal(SIGABRT, SIG_DFL); abort(); } }

@interface FakeBundle : NSObject
@property NSString *identifier, *bundleVersion;
@property BOOL fits;
@end
@implementation FakeBundle
- (BOOL)isApplicableToCurrentOSVersionWithError:(NSError **)e { if (!self.fits && e) *e = [NSError errorWithDomain:@"Apple" code:1 userInfo:nil]; return self.fits; }
- (BOOL)thinningMatchesCurrentDeviceWithError:(NSError **)e { if (!self.fits && e) *e = [NSError errorWithDomain:@"Apple" code:2 userInfo:nil]; return self.fits; }
@end
@interface OtherBundle : FakeBundle
@end
@implementation OtherBundle
- (int)isApplicableToCurrentOSVersionWithError:(int)e { return e; }
@end

static int host(char **a) {
    static char d1[PATH_MAX], d2[PATH_MAX], permit[PATH_MAX], state[128];
    snprintf(d1, sizeof d1, "%s/one", a[3]); snprintf(d2, sizeof d2, "%s/two", a[3]); snprintf(permit, sizeof permit, "%s/permit", a[3]); snprintf(state, sizeof state, "msbd.test.installanyway.%d", getpid());
    gIADirs[0] = d1; gIADirs[1] = d2; gIAPermit = permit; gIAState = state; gIAOwner = getuid();
    if (getenv("OWNER")) gIAOwner = (uid_t)atoi(getenv("OWNER"));
    Class c = objc_allocateClassPair(getenv("SHAPE") ? OtherBundle.class : FakeBundle.class, "MSBDTestMIBundle", 0);
    for (NSString *n in @[@"isApplicableToCurrentOSVersionWithError:", @"thinningMatchesCurrentDeviceWithError:"]) { SEL s = NSSelectorFromString(n); Method m = class_getInstanceMethod(class_getSuperclass(c), s); class_addMethod(c, s, method_getImplementation(m), method_getTypeEncoding(m)); }
    objc_registerClassPair(c);
    int token = 0; uint64_t said = 0; notify_register_check(state, &token);
    if (!dlopen(a[2], RTLD_NOW)) { printf("no part: %s\n", dlerror()); return 3; }
    notify_get_state(token, &said);
    if ((said >> 8) != (uint64_t)getpid()) { printf("the part did not say which process\n"); return 4; }
    printf("state %d", (int)(said & 0xff));
    if (!getenv("SHAPE")) for (int fits = 0; fits < 2; fits++) {
        FakeBundle *b = [c new]; b.identifier = @(a[4]); b.bundleVersion = @(a[5]); b.fits = fits;
        NSError *e1 = nil, *e2 = nil; BOOL v = [b isApplicableToCurrentOSVersionWithError:&e1], m = [b thinningMatchesCurrentDeviceWithError:&e2];
        printf(" %s", fits ? (v && m && !e1 && !e2 ? "fits" : "BROKEN") : !v && !m && e1.code == 1 && e2.code == 2 ? "refused" : v && m && !e1 && !e2 ? "passed" : "MIXED");
        if (!fits && [b isApplicableToCurrentOSVersionWithError:NULL] != v) printf(" NOERROR-DIFFERS");
    }
    printf(" marks %d\n", MSBDIAMarkFound(gIADirs, 2));
    return 0;
}

static int passes, fails;
#define CHECK(c, ...) do { if (c) passes++; else { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static void Write(NSString *p, NSString *s) { [s writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:NULL]; }
static int rules(char **a) {
    NSString *root = @(a[2]); NSFileManager *fm = NSFileManager.defaultManager; char t[512]; time_t now = time(NULL);
    // ---- the permit's text ----
    CHECK(MSBDIAPermitText(t, sizeof t, "com.example.app", "12.3", now) > 0 && !MSBDIAPermitText(t, sizeof t, "com.example\n.app", "1", now) && !MSBDIAPermitText(t, sizeof t, "", "1", now) && !MSBDIAPermitText(t, sizeof t, "a b", "1", now)
          && !MSBDIAPermitText(t, sizeof t, "com.example.app", NULL, now) && !MSBDIAPermitText(t, 20, "com.example.app", "1", now), "a permit is one app and one version, a line each");
    // ---- the request ----
    NSString *rid, *op, *app, *version, *why; NSString *id32 = MSBDEjectNewRequestID();
    NSDictionary *good = @{@"id": id32, @"op": @"permit", @"app": @"com.example.app-1_x", @"version": @"12.3", @"at": @(now)};
    CHECK(MSBDInstallRequestFrom(good, now + 1, &rid, &op, &app, &version, &why) && [rid isEqual:id32] && [op isEqual:@"permit"] && [app isEqual:@"com.example.app-1_x"] && [version isEqual:@"12.3"] && !why, "Finder's own request");
    CHECK(!MSBDInstallRequestFrom(good, now + 400, &rid, &op, &app, &version, &why) && rid && !app && [why containsString:@"too old"], "one from before: refused, answered");
    NSArray *bad = @[@{@"op": @"remove"}, @{@"op": @3}, @{@"app": @"../../x"}, @{@"app": @"com.example\nx"}, @{@"app": @"com.example app"}, @{@"app": @"com.éxample"}, @{@"app": @""}, @{@"app": NSNull.null}, @{@"version": @"1\n2"}, @{@"version": @""},
                     @{@"version": [@"" stringByPaddingToLength:65 withString:@"1" startingAtIndex:0]}, @{@"at": @"now"}, @{@"extra": @1}, @{@"at": @(NAN)}];
    for (NSDictionary *b in bad) { NSMutableDictionary *d = [good mutableCopy]; [d addEntriesFromDictionary:b]; CHECK(!MSBDInstallRequestFrom(d, now, &rid, &op, &app, &version, &why) && rid && why && !app && !version, "refused: %s", b.description.UTF8String); }
    CHECK(!MSBDInstallRequestFrom(@"x", now, &rid, &op, &app, &version, &why) && !rid && !MSBDInstallRequestFrom(@{@"id": @"short"}, now, &rid, &op, &app, &version, &why) && !rid, "not a request at all: nobody is answered");
    // ---- the words ----
    CHECK(!MSBDInstallAnywayMessage(@"ok: loaded with the next start") && [MSBDInstallAnywayMessage(@"busy: x") containsString:@"another app"] && [MSBDInstallAnywayMessage(@"off: x") containsString:@"stays off"]
          && [MSBDInstallAnywayMessage(@"error: no helper") containsString:@"helper"] && MSBDInstallAnywayMessage(@"error: no answer").length && MSBDInstallAnywayMessage(nil).length, "every answer has its words, only ok has none");
    CHECK([MSBDInstallAnywayMessage(@"error: no helper: " MSBDAskedOldLine) isEqual:@MSBDAskedOldLine] && [MSBDInstallAnywayMessage(@MSBDAskedOldLine) isEqual:@MSBDAskedOldLine], "asked by the version before: respring, then again");
    CHECK([MSBDInstallAnywayMessage(@MSBDAskedNotPut) hasPrefix:@"MacStatusBar&Dock couldn"], "a question that could not be saved: said so, without the word before it");
    CHECK(kMSBDInstallWait > kMSBDInstallIdleWait + kMSBDInstallUpWait + 5, "Finder waits longer than the helper can take");
    // ---- the part's files, beside another tweak for installd ----
    NSString *pkg = [root stringByAppendingPathComponent:@"pkg"], *tw = [root stringByAppendingPathComponent:@"tweaks"];
    for (NSString *d in @[pkg, tw]) [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:NULL];
    Write([tw stringByAppendingPathComponent:@"AppSyncUnified-installd.dylib"], @"theirs"); Write([tw stringByAppendingPathComponent:@"AppSyncUnified-installd.plist"], @"theirs");
    CHECK(!MSBDInstallPartPut(pkg, tw) && !MSBDInstallPartInPlace(tw) && !MSBDInstallPartCurrent(pkg, tw), "a package without the part: nothing is put in");
    Write([pkg stringByAppendingPathComponent:@"MacInstallAnyway.dylib"], @"one"); Write([pkg stringByAppendingPathComponent:@"MacInstallAnyway.plist"], @"filter");
    CHECK(MSBDInstallPartPut(pkg, tw) && MSBDInstallPartInPlace(tw) && MSBDInstallPartCurrent(pkg, tw), "put in: the part and its filter, as the package has them");
    NSString *lib = [tw stringByAppendingPathComponent:@"MacInstallAnyway.dylib"]; int held = open(lib.fileSystemRepresentation, O_RDONLY);
    Write([pkg stringByAppendingPathComponent:@"MacInstallAnyway.dylib"], @"two");
    CHECK(!MSBDInstallPartCurrent(pkg, tw) && MSBDInstallPartPut(pkg, tw) && MSBDInstallPartCurrent(pkg, tw), "a newer package: renewed");
    char was[8] = ""; CHECK(read(held, was, 3) == 3 && !strcmp(was, "one"), "... by a new file: a part in use keeps its own"); close(held);
    Write([tw stringByAppendingPathComponent:@"MacInstallAnyway.disabled"], @"x");
    MSBDInstallPartRemove(tw);
    CHECK([[[fm contentsOfDirectoryAtPath:tw error:NULL] sortedArrayUsingSelector:@selector(compare:)] isEqual:(@[@"AppSyncUnified-installd.dylib", @"AppSyncUnified-installd.plist"])], "taken out: ours only, nothing left behind, the other tweak as it was");
    Write([root stringByAppendingPathComponent:@"elsewhere"], @"keep"); symlink([root stringByAppendingPathComponent:@"elsewhere"].fileSystemRepresentation, lib.fileSystemRepresentation);
    CHECK(!MSBDInstallPartPut(pkg, tw) && [[NSString stringWithContentsOfFile:[root stringByAppendingPathComponent:@"elsewhere"] encoding:NSUTF8StringEncoding error:NULL] isEqual:@"keep"], "a link in its place is never written through");
    printf("test-installanyway: rules: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
int main(int argc, char **argv) { @autoreleasepool {
    if (argc == 6 && !strcmp(argv[1], "host")) return host(argv);
    if (argc == 3 && !strcmp(argv[1], "rules")) return rules(argv);
    return 2;
} }
