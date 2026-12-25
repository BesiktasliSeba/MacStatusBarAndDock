// test-lineslater.m -- a line switched in Settings by way of iCleaner Pro while a package transaction runs: carried out right after it, never much later.
// The root helper's real code (macsettings/sshtoggled/main.m, cut out by test-lineslater.sh as code.inc) on a folder of its own; stand-ins for mobile's
// settings, dpkg's lock and the clock (a look set for "in 2 s" runs when tick() lets the time pass).
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
#define ELog(...) ((void)[NSString stringWithFormat:__VA_ARGS__])
#define OURPKG @"com.besiktasliseba.macstatusbaranddock"
#define OURDOMAIN CFSTR("com.besiktasliseba.macstatusbaranddock")
static char TWEAKDIR_[1024];
static NSMutableDictionary *gStore;
static NSMutableArray *gTimers;      // (the looks set: blocks)
static BOOL gBusy, gICleaner = YES, gChoicy;
static long long gClock = 1000000;
static CFPropertyListRef simCopy(CFStringRef k) { id v = gStore[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
static void simSet(CFStringRef k, CFTypeRef v) { if (v) gStore[(__bridge NSString *)k] = (__bridge id)v; else [gStore removeObjectForKey:(__bridge NSString *)k]; }
#define CFPreferencesCopyValue(k, d, u, h) simCopy(k)
#define CFPreferencesSetValue(k, v, d, u, h) simSet(k, v)
#define CFPreferencesSynchronize(d, u, h) ((void)(d))
#define dispatch_after(t, q, b) [gTimers addObject:[b copy]]
#define time(p) ((time_t)gClock)
#include "Asked.h"                    // (the real one, its folder moved into the test's own)
#define notify_post(n) ((void)(gPosts++))
static int gPosts;
enum { kWorkLines = 2 };
static unsigned gPendingWork = 0;
static NSDictionary *Asked(const char *kind, CFStringRef key, BOOL *old) { *old = NO; return CFBridgingRelease(MSBDAskedTake(kind, getuid())); }
static BOOL AsMobile(BOOL (^work)(void)) { return work(); }
static BOOL DpkgBusy(void) { return gBusy; }
static NSString *DpkgStatus(void) { return @"status"; }
static BOOL MSBDPackageInstalled(NSString *s, NSString *p) { return YES; }
static BOOL ChoicyInstalled(NSString *s) { return gChoicy; }
static BOOL ICleanerInstalled(NSString *s) { return gICleaner; }
static BOOL TweakFolderIsSane(void) { return YES; }
static BOOL IsRegular(NSString *path) { struct stat st; return lstat(path.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode); }
static BOOL Exists(NSString *path) { struct stat st; return lstat(path.fileSystemRepresentation, &st) == 0; }
static BOOL OwnedByPackage(NSString *pkg, NSString *name) { return YES; }
#include "code.inc"

static int fails;
static void check(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static NSString *file(NSString *line, BOOL on) { return [NSString stringWithFormat:@"%s/%@.%@", TWEAKDIR_, line, on ? @"dylib" : @"disabled"]; }
static BOOL isOn(NSString *line) { return Exists(file(line, YES)) && !Exists(file(line, NO)); }
static void fresh(void) {
    gStore = [NSMutableDictionary dictionary]; gTimers = [NSMutableArray array]; gBusy = NO; gICleaner = YES; gChoicy = NO; gPendingWork = 0; NEW_START; unlink(kMSBDAskedDir "/" kMSBDAskLines); unlink(kMSBDAskedTaking);
    for (NSString *l in OurLines()) { unlink(file(l, NO).fileSystemRepresentation); [@"x" writeToFile:file(l, YES) atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
}
static BOOL standing(void) { return MSBDAskedWaiting(kMSBDAskLines) || gStore.count; }   // (a question, or one of the old way)
static void asks(NSString *line, BOOL on) { check("  (Settings could ask)", MSBDAskLine(line, on)); }   // (the switch in Settings: common/LineSwitch.h's own code)
static void settings(NSString *line, BOOL on) {   // (... and the helper hears the note)
    asks(line, on);
    gPendingWork |= kWorkLines; ApplyLines(@"Settings");
}
static void tick(int n) { while (n-- > 0) { gClock += 2; NSArray *t = [gTimers copy]; [gTimers removeAllObjects]; for (void (^b)(void) in t) b(); } }
static void helperRestarts(BOOL resumed) { [gTimers removeAllObjects]; gPendingWork = 0; NEW_START; AT_START(resumed); }

int main(int argc, char **argv) {
    @autoreleasepool {
        strlcpy(TWEAKDIR_, argv[1], sizeof TWEAKDIR_);
        fresh(); settings(@"MacDock", NO);
        check("no package run: switched off at once, nothing waits", !isOn(@"MacDock") && !standing() && !gTimers.count);
        settings(@"MacDock", YES);
        check("  ... and on again", isOn(@"MacDock") && !standing());

        fresh(); gBusy = YES; settings(@"MacDock", NO); tick(30);
        check("switched off during a package run: nothing done for as long as it runs, one look set", isOn(@"MacDock") && gTimers.count == 1);
        gBusy = NO; tick(1);
        check("  ... carried out 2 s after its end", !isOn(@"MacDock") && !standing());
        tick(5);
        check("  ... and no look is left behind", !gTimers.count && !gPendingWork);

        fresh(); gBusy = YES; settings(@"MacDock", NO); settings(@"MacDock", YES); settings(@"MacStatusBar", NO); BOOL one = gTimers.count == 1; tick(2); gBusy = NO; tick(1);
        check("three switches during the run: one look, the last word of each line counts", one && isOn(@"MacDock") && !isOn(@"MacStatusBar") && !standing());

        fresh(); gBusy = YES; settings(@"MacDock", NO); settings(@"MacStatusBar", NO); tick(2); gBusy = NO; tick(1);
        check("both switched off during the run: both are carried out", !isOn(@"MacDock") && !isOn(@"MacStatusBar") && !standing());

        fresh(); gBusy = YES; settings(@"MacDock", NO); tick(5); helperRestarts(NO); tick(3); gBusy = NO; tick(1);
        check("the run updates MacStatusBar&Dock and restarts the helper: carried out after it all the same", !isOn(@"MacDock") && !standing());

        fresh(); gClock += 3; asks(@"MacDock", NO); gClock += 40; helperRestarts(NO); tick(2);   // (nobody heard the note)
        check("switched off while our own update has the helper unloaded: carried out when it is back", !isOn(@"MacDock") && !standing() && !gTimers.count);
        fresh(); asks(@"MacDock", NO); gClock += 86400; helperRestarts(NO); tick(2);
        check("  ... back only a day later: dropped", isOn(@"MacDock") && !standing());

        fresh(); asks(@"MacDock", NO); gClock += 86400; gBusy = YES; helperRestarts(NO); BOOL gone = !standing() && !gTimers.count; tick(3); gBusy = NO; tick(1);
        check("asked a day ago, the helper starts in the middle of a package run (an update of our own): dropped there and then", gone && isOn(@"MacDock") && !standing());
        fresh(); asks(@"MacDock", NO); gClock += 40; gBusy = YES; helperRestarts(NO); tick(3); gBusy = NO; tick(1);
        check("  ... asked 40 s ago, the same start: carried out after the run", !isOn(@"MacDock") && !standing());

        fresh(); gBusy = YES; settings(@"MacDock", NO); gBusy = NO; [gTimers removeAllObjects]; gClock += 86400; helperRestarts(NO); tick(2);
        check("the helper gone and back a day later: the old request is dropped, not carried out", isOn(@"MacDock") && !standing());
        settings(@"MacStatusBar", NO);
        check("  ... and the other line's switch does not wake it", isOn(@"MacDock") && !isOn(@"MacStatusBar"));

        fresh(); gStore[@"lineMacDock"] = (__bridge id)kCFBooleanFalse; gStore[@"linesAskedAt"] = @(gClock); gPendingWork |= kWorkLines; ApplyLines(@"Settings"); tick(2);
        check("asked the old way, in the settings (any app may write there): taken away, never acted on", isOn(@"MacDock") && !standing());
        gStore[@"lineMacStatusBar"] = (__bridge id)kCFBooleanFalse; gStore[@"linesAskedAt"] = @(gClock); helperRestarts(YES); tick(2);
        check("  ... nor at a start, one it resumes at included", isOn(@"MacStatusBar") && !standing());
        gStore[@"lineMacStatusBar"] = (__bridge id)kCFBooleanFalse; settings(@"MacDock", NO);
        check("  ... nor beside a real question", isOn(@"MacStatusBar") && !isOn(@"MacDock") && !standing());

        fresh(); gBusy = YES; settings(@"MacDock", NO); gClock += 5000; helperRestarts(YES); gBusy = NO; tick(1);
        check("started over by the helper itself while it waited: goes on with it, however long the run was", !isOn(@"MacDock") && !standing());

        fresh(); gPendingWork |= kWorkLines; gBusy = YES; ApplyLines(@"Settings");
        check("a note with no question during a package run: no look is set", !gTimers.count && isOn(@"MacDock") && isOn(@"MacStatusBar"));

        fresh(); MSBDAskedPut(kMSBDAskLines, (__bridge CFDictionaryRef)@{ @"MacDock": @0, @"MacStatusBar": @"no", @"at": @(gClock) }); ApplyLines(@"Settings");
        check("a wish that is no truth value: nothing", isOn(@"MacDock") && isOn(@"MacStatusBar") && !standing());
        MSBDAskedPut(kMSBDAskLines, (__bridge CFDictionaryRef)@{ @"Other": (__bridge id)kCFBooleanFalse, @"at": @(gClock) }); ApplyLines(@"Settings");
        check("another library's name: nothing", isOn(@"MacDock") && isOn(@"MacStatusBar"));
        MSBDAskedPut(kMSBDAskLines, (__bridge CFDictionaryRef)@{ @"MacDock": (__bridge id)kCFBooleanFalse }); ApplyLines(@"Settings");
        check("a wish without a time: nothing", isOn(@"MacDock") && !standing());

        fresh(); gChoicy = YES; settings(@"MacStatusBar", NO); gChoicy = NO;
        check("with Choicy installed the helper renames nothing", isOn(@"MacStatusBar") && !standing());

        fresh(); gICleaner = NO; settings(@"MacDock", NO); BOOL left = standing(); gICleaner = YES; settings(@"MacStatusBar", NO);
        check("without iCleaner Pro nothing is done, and nothing is done later either", !left && isOn(@"MacDock") && !isOn(@"MacStatusBar"));
    }
    printf("RESULT: %s\n", fails ? "FAIL" : "PASS");
    return fails != 0;
}
