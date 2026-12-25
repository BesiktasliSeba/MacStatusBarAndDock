// test-helperwait.m: the root helper's pause between two runs of the same work (Debounced, macsettings/sshtoggled/main.m), the real code cut out by
// test-helperwait.sh. The date can be set back or forward at any moment, by the user or by the network's time; the pause must not follow it.
#import <Foundation/Foundation.h>
#include <time.h>
static double tWall = 800000000.0, tSteady = 5000.0;   // (the two clocks, in seconds)
static double tAfter = -1; static dispatch_block_t tLater;
static void After(int64_t ns, dispatch_block_t b) { tAfter = (double)ns / NSEC_PER_SEC; tLater = b; }
#define CFAbsoluteTimeGetCurrent() tWall
#define clock_gettime_nsec_np(c) ((uint64_t)((c) == CLOCK_MONOTONIC_RAW ? tSteady * NSEC_PER_SEC : 0))
#define dispatch_time(from, ns) (ns)
#define dispatch_after(when, queue, block) After(when, block)
#include "helperwait.inc"
static int fails, ran;
static void Check(const char *what, BOOL ok) { if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static void Pass(double s) { tWall += s; tSteady += s; }
static double last; static BOOL pending;
static void Fresh(dispatch_block_t work) { Pass(10); last = 0; pending = NO; Debounced(&last, &pending, work); ran = 0; }   // (one request just made)
int main(void) { @autoreleasepool {
    dispatch_block_t work = ^{ ran++; };
    Debounced(&last, &pending, work);
    Check("the first request runs at once", ran == 1 && !pending);
    Pass(0.5); Debounced(&last, &pending, work); Debounced(&last, &pending, work);
    Check("two more within 2 s: one run, when the 2 s are over", ran == 1 && pending && tAfter > 1.4 && tAfter < 1.6);
    Pass(1.5); if (tLater) tLater(); Check("  ... and it is made", ran == 2 && !pending);
    Fresh(work); Pass(3.0); tWall -= 3600.0; Debounced(&last, &pending, work);
    Check("the date set back by an hour: the next request runs at once", ran == 1 && !pending);
    Fresh(work); Pass(0.5); tWall -= 86400.0; Debounced(&last, &pending, work);
    Check("  ... set back between two requests: the second waits no longer than 2 s", ran == 0 && pending && tAfter <= 2.0);
    Fresh(work); Pass(0.5); tWall += 86400.0; Debounced(&last, &pending, work);
    Check("the date set ahead: still one run in 2 s", ran == 0 && pending);
    return fails;
} }
