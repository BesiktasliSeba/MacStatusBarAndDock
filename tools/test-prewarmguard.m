// test-prewarmguard.m: the prewarm block's own crash guard (prewarmblock/PrewarmBlock.x), its real code cut out by test-prewarmguard.sh, on a clock and in
// a folder of the test's own. Every start of dasd here is a call of the guard with nothing left of the last one but the files.
#import <Foundation/Foundation.h>
#include <time.h>
#include <unistd.h>
static char gDir[700], kStartsFile[800], kDisabledFile[800], kAgainFile[800];
static long gNow = 1800000000;
#define Debug(...) do { } while (0)
#define time(p) ((time_t)gNow)
#include "guard.inc"
#undef time
static int fails;
static void check(const char *what, BOOL ok) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
// One start `after` s after the last one, that lives `lives` s: is the part on in it?
static BOOL start(long after, long lives) {
    gNow += after; gThisStart = 0;
    BOOL on = !SelfDisabledByCrashLoop();
    if (on && lives >= 30) { gNow += 30; ForgetThisStart(); gNow -= 30; }
    return on;
}
static BOOL there(const char *p) { return access(p, F_OK) == 0; }
static void fresh(void) { unlink(kStartsFile); unlink(kDisabledFile); unlink(kAgainFile); }   // (as the installer leaves it)
int main(void) { @autoreleasepool {
    snprintf(gDir, sizeof gDir, "%s", getenv("PWG_DIR"));
    snprintf(kStartsFile, sizeof kStartsFile, "%s/starts", gDir); snprintf(kDisabledFile, sizeof kDisabledFile, "%s/off", gDir); snprintf(kAgainFile, sizeof kAgainFile, "%s/again", gDir);
    fresh(); BOOL all = YES; for (int i = 0; i < 20; i++) all = all && start(3600, 3600);
    check("starts that live: the part is on in all of them", all && !there(kDisabledFile));
    fresh(); BOOL a = start(100, 2), b = start(10, 2), c = start(10, 2), d = start(10, 2);
    check("three starts within a minute that die young: off from the third on, as up to 1.9.5", a && b && !c && !d && there(kDisabledFile));
    check("  ... still off 23 h later", !start(23 * 3600, 3600));
    check("  ... on again at the first start after a day", start(3600, 3600));
    check("  ... and that start lived: nothing is left of it", !there(kDisabledFile) && !there(kAgainFile) && start(3600, 3600));
    a = start(100, 2); b = start(10, 2); c = start(10, 2);
    check("  ... three young ones a second time, weeks later: off again", a && b && !c);
    check("  ... with another try after a day", start(86400 + 60, 3600));
    fresh(); int on = 0; for (int day = 0; day < 30; day++) for (int i = 0; i < 40; i++) on += start(i ? 10 : 86400, 2);
    check("a part that ends dasd at every start, for 30 days: on in two starts of the first day and two of the second, then never", on == 4 && there(kDisabledFile));
    fresh(); check("  ... until the next install", start(100, 3600));
    fresh(); start(100, 2); start(10, 2); start(10, 2); FILE *f = fopen(kDisabledFile, "w"); if (f) fclose(f);
    check("a switch-off whose time cannot be read stays", !start(10 * 86400, 3600));
    fresh(); start(100, 2); start(10, 2); start(10, 2); gNow -= 3 * 86400;
    check("a clock put back does not bring the try on", !start(100, 3600));
    printf("%s\n", fails ? "RESULT: FAIL" : "RESULT: PASS");
    return fails ? 1 : 0;
} }
