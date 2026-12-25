// test-configwatch.m: the root helper's watch on our own switch-off (macsettings/sshtoggled/main.m, cut out by tools/test-configwatch.sh), played with
// real kernel file events on two folders of the test's own. Only the decision itself and dpkg's lock are stand-ins. It counts the looks at rest and
// how long each kind of change waits for its look.
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

static char gPrefs[1024], gTweak[1024], gChoicy[1200];
#define PREFSDIR gPrefs
#define TWEAKDIR gTweak
#define CHOICYPREFS gChoicy
static BOOL gBusy = NO;
static BOOL DpkgBusy(void) { return gBusy; }
static double now(void) { return [NSProcessInfo processInfo].systemUptime; }
static int gLooks = 0, gBusyLooks = 0;
static double gLastLook = 0;
static NSString *gLastWhy = @"";
static void Decide(NSString *why) { gLooks++; gLastLook = now(); gLastWhy = why; }
#include WATCH_INC

static void spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static double waitLook(int before, double most) { double t = now(); while (gLooks == before && now() - t < most) spin(0.02); return gLooks == before ? 99 : gLastLook - t; }
static void touch(const char *dir, const char *name) { char p[1400]; snprintf(p, sizeof p, "%s/%s", dir, name); close(open(p, O_CREAT | O_WRONLY, 0644)); }
static int bad = 0;
static void row(int ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); fflush(stdout); if (!ok) bad = 1; }

int main(int argc, char **argv) {
    @autoreleasepool {
        snprintf(gPrefs, sizeof gPrefs, "%s/prefs", argv[1]); snprintf(gTweak, sizeof gTweak, "%s/tweaks", argv[1]); snprintf(gChoicy, sizeof gChoicy, "%s/choicy.plist", gPrefs);
        mkdir(gPrefs, 0755); mkdir(gTweak, 0755);
        WatchMacStatusBarConfig();
        spin(3.8);
        row(gLooks == 1, [NSString stringWithFormat:@"the first look comes 3 s after the start (%d)", gLooks]);
        int n = gLooks; spin(8.4);
        row(gLooks - n == 0, [NSString stringWithFormat:@"nothing changes for 8 s: no look (%d; 1,800 an hour at one every 2 s)", gLooks - n]);
        n = gLooks; touch(gTweak, "a"); double w = waitLook(n, 3); row(w < 0.5, [NSString stringWithFormat:@"a library renamed or added: looked at after %.2f s", w]);
        spin(0.3); n = gLooks; touch(gChoicy[0] ? gPrefs : gPrefs, "choicy.plist"); w = waitLook(n, 3); row(w < 0.5, [NSString stringWithFormat:@"Choicy's first save: looked at after %.2f s", w]);
        spin(0.3); n = gLooks; { int fd = open(gChoicy, O_WRONLY | O_APPEND); write(fd, "x", 1); close(fd); } w = waitLook(n, 3); row(w < 0.5, [NSString stringWithFormat:@"  ... its file written in place: after %.2f s", w]);

        spin(0.3); char old[1200]; snprintf(old, sizeof old, "%s.old", gTweak); n = gLooks;
        rename(gTweak, old); mkdir(gTweak, 0755); w = waitLook(n, 3); row(w < 0.5, [NSString stringWithFormat:@"the library folder replaced: looked at after %.2f s", w]);
        spin(0.5); n = gLooks; touch(gTweak, "b"); w = waitLook(n, 3); row(w < 0.5, [NSString stringWithFormat:@"  ... and the new folder is watched: a change in it after %.2f s", w]);
        spin(0.3); snprintf(old, sizeof old, "%s.old2", gTweak); rename(gTweak, old); spin(1.0); mkdir(gTweak, 0755); spin(2.4); n = gLooks; touch(gTweak, "d"); w = waitLook(n, 3);
        row(w < 0.5, [NSString stringWithFormat:@"the folder gone for a second before the new one is there: watched again within 2 s, a change in it after %.2f s", w]);

        spin(0.3); n = gLooks; gBusy = YES; gBusyLooks = 0; touch(gTweak, "c"); spin(2.6); row(gLooks == n, @"a package transaction under way: nothing is decided");
        gBusy = NO; w = waitLook(n, 4); row(w < 2.2, [NSString stringWithFormat:@"  ... and once it is over, a look after %.2f s, without another event", w]);
        spin(0.3); n = gLooks; spin(3); row(gLooks == n, @"  ... one, not one every 2 s from then on");
        return bad;
    }
}
