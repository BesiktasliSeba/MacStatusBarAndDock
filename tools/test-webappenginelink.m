// test-webappenginelink.m -- Mac test of MSBDWebAppEngineLinkMissing (common/WebEngine.h, 417 K6): a web app's start is refused only when its
// bundle's Frameworks entry is our link to the engine and what it leads to does not exist (the start dyld would end at once). Every other shape:
// the start goes on, as before. argv[1]: an empty folder to work in.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <unistd.h>
#ifdef WLINK_HEADER
#include WLINK_HEADER
#else
#include "../common/WebEngine.h"
#endif

static int fails;
static void Expect(BOOL ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails++;
}
static NSString *MakeApp(NSString *root, NSString *name) {
    NSString *p = [root stringByAppendingPathComponent:[name stringByAppendingString:@".app"]];
    [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil];
    return p;
}
static BOOL LinkTo(NSString *app, NSString *target) {
    return symlink(target.fileSystemRepresentation, [app stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation) == 0;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: %s <empty folder>\n", argv[0]); return 2; }
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *root = [NSString stringWithUTF8String:argv[1]];
        NSString *engines = [root stringByAppendingPathComponent:@"engine"];
        NSString *engine = [engines stringByAppendingPathComponent:@"0.25.1"];
        [fm createDirectoryAtPath:[engine stringByAppendingPathComponent:@"GeckoView.framework/Frameworks"] withIntermediateDirectories:YES attributes:nil error:nil];
        [@"own" writeToFile:[engine stringByAppendingPathComponent:@".complete"] atomically:NO encoding:NSUTF8StringEncoding error:nil];

        // the engine there (the usual start)
        NSString *a = MakeApp(root, @"linked");
        Expect(LinkTo(a, engine), "setup: Frameworks linked to the engine");
        Expect(!MSBDWebAppEngineLinkMissing(a), "engine there: the start goes on");

        // K6: the engine's folder moved aside, then back
        NSString *aside = [engine stringByAppendingString:@".hold417"];
        Expect(rename(engine.fileSystemRepresentation, aside.fileSystemRepresentation) == 0, "setup: engine folder moved aside");
        Expect(MSBDWebAppEngineLinkMissing(a), "engine folder moved aside (K6): refused");
        Expect(rename(aside.fileSystemRepresentation, engine.fileSystemRepresentation) == 0, "setup: engine folder back");
        Expect(!MSBDWebAppEngineLinkMissing(a), "engine folder back: the start goes on");

        // the engine of a new pin, not set up yet (the helper links every app to where it will be)
        NSString *b = MakeApp(root, @"newpin");
        LinkTo(b, [engines stringByAppendingPathComponent:@"0.26.0"]);
        Expect(MSBDWebAppEngineLinkMissing(b), "new pin's engine not set up yet: refused");

        // no engine folder at all (the last engine removed, a first add before it is set up)
        NSString *c = MakeApp(root, @"noroot");
        LinkTo(c, [root stringByAppendingPathComponent:@"gone/engine/0.25.1"]);
        Expect(MSBDWebAppEngineLinkMissing(c), "no engine folder at all: refused");

        // a link to a link that leads nowhere
        NSString *mid = [root stringByAppendingPathComponent:@"mid"];
        symlink([engines stringByAppendingPathComponent:@"0.27.0"].fileSystemRepresentation, mid.fileSystemRepresentation);
        NSString *d = MakeApp(root, @"chain");
        LinkTo(d, mid);
        Expect(MSBDWebAppEngineLinkMissing(d), "link -> link -> nothing: refused");

        // shapes that are not "our link leads nowhere": the start goes on
        NSString *e = MakeApp(root, @"noframeworks");
        Expect(!MSBDWebAppEngineLinkMissing(e), "no Frameworks entry: the start goes on");

        NSString *f = MakeApp(root, @"realfolder");
        [fm createDirectoryAtPath:[f stringByAppendingPathComponent:@"Frameworks"] withIntermediateDirectories:YES attributes:nil error:nil];
        Expect(!MSBDWebAppEngineLinkMissing(f), "Frameworks a real folder: the start goes on");

        NSString *file = [root stringByAppendingPathComponent:@"plainfile"];
        [@"x" writeToFile:file atomically:NO encoding:NSUTF8StringEncoding error:nil];
        NSString *g = MakeApp(root, @"throughfile");
        LinkTo(g, [file stringByAppendingPathComponent:@"engine"]);
        Expect(!MSBDWebAppEngineLinkMissing(g), "link through a file (ENOTDIR, not 'nothing there'): the start goes on");

        NSString *h = MakeApp(root, @"loop");
        NSString *l1 = [root stringByAppendingPathComponent:@"loop1"], *l2 = [root stringByAppendingPathComponent:@"loop2"];
        symlink(l2.fileSystemRepresentation, l1.fileSystemRepresentation);
        symlink(l1.fileSystemRepresentation, l2.fileSystemRepresentation);
        LinkTo(h, l1);
        Expect(!MSBDWebAppEngineLinkMissing(h), "link loop (ELOOP, not 'nothing there'): the start goes on");

        NSString *k = MakeApp(root, @"tofile");
        LinkTo(k, file);
        Expect(!MSBDWebAppEngineLinkMissing(k), "link that leads to a file: the start goes on");

        Expect(!MSBDWebAppEngineLinkMissing(nil), "nil path: the start goes on");
        Expect(!MSBDWebAppEngineLinkMissing(@""), "empty path: the start goes on");
        Expect(!MSBDWebAppEngineLinkMissing((NSString *)(id)@42), "not a string: the start goes on");
        Expect(!MSBDWebAppEngineLinkMissing([root stringByAppendingPathComponent:@"nosuch.app"]), "no bundle at that path: the start goes on");
    }
    return fails ? 1 : 0;
}
