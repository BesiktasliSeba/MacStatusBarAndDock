// test-idletimers.c: the shared idle rule (common/IdlePulse.h) on the Mac: full pace for a settle time after a change or event, then the idle
// fallback; wall-second alignment; state hashing (NaN distinct from +0.0 and -0.0 canonicalized); observation and event touches; NaN, negative,
// huge and NULL inputs. Built and run by tools/test-idletimers.sh under AddressSanitizer + UndefinedBehaviorSanitizer.
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "../common/IdlePulse.h"

static int gChecks = 0, gFails = 0;
static void check(int ok, const char *what) {
    gChecks++;
    if (!ok) gFails++;
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
}
static int near(double a, double b) { return isfinite(a) && isfinite(b) && fabs(a - b) < 1e-9; }
static double nanBits(uint64_t bits) { double d; memcpy(&d, &bits, sizeof d); return d; }

int main(void) {
    uint64_t h0 = MSBD_IDLE_SEED;
    printf("-- interval: full for the settle, then idle\n");
    check(near(MSBDIdleInterval(0.0, 0.25, 1.0, 2.0), 0.25), "0.25 s full while just changed");
    check(near(MSBDIdleInterval(0.5, 0.25, 1.0, 2.0), 0.25), "... 0.5 s after the change: still 0.25 s");
    check(near(MSBDIdleInterval(1.99, 0.25, 1.0, 2.0), 0.25), "... 1.99 s after the change: still 0.25 s");
    check(near(MSBDIdleInterval(2.0, 0.25, 1.0, 2.0), 1.0), "... 2 s after the change: backed off to 1 s");
    check(near(MSBDIdleInterval(10.0, 0.25, 1.0, 2.0), 1.0), "... 10 s after the change: 1 s idle");
    check(near(MSBDIdleInterval(0.0, 0.2, 1.0, 2.0), 0.2), "watcher: 0.2 s full");
    check(near(MSBDIdleInterval(2.0, 0.2, 1.0, 2.0), 1.0), "watcher: 1 s idle");
    check(near(MSBDIdleInterval(0.0, 0.75, 2.0, 2.0), 0.75), "dock dots: 0.75 s full");
    check(near(MSBDIdleInterval(2.0, 0.75, 2.0, 2.0), 2.0), "dock dots: 2 s idle");
    check(near(MSBDIdleInterval(0.0, 0.25, 2.0, 2.0), 0.25), "pointer bridge: 0.25 s full");
    check(near(MSBDIdleInterval(2.0, 0.25, 2.0, 2.0), 2.0), "pointer bridge: 2 s idle");

    printf("-- interval: a run of idle steps, and an event\n");
    { double t = 0.0, changedAt = 0.0; int full = 0, idle = 0;
      for (int i = 0; i < 40 && t < 10.0; i++) {
          double d = MSBDIdleInterval(t - changedAt, 0.25, 1.0, 2.0);
          if (near(d, 0.25)) full++; else if (near(d, 1.0)) idle++;
          t += d;
      }
      check(full == 8 && idle == 8 && near(t, 10.0), "over 10 idle seconds: 8 full 0.25 s steps (2 s), then 8 idle 1 s steps");
      MSBDIdleTouch(&changedAt, 10.0);
      check(near(MSBDIdleInterval(10.0 - changedAt, 0.25, 1.0, 2.0), 0.25), "the event at 10 s returns the next step to 0.25 s");
    }

    printf("-- interval: NaN and bad parameters never give a bad delay\n");
    check(near(MSBDIdleInterval(NAN, 0.25, 1.0, 2.0), 0.25), "NaN sinceChange counts as just changed (full)");
    check(near(MSBDIdleInterval(-5.0, 0.25, 1.0, 2.0), 0.25), "negative sinceChange counts as just changed (full)");
    check(near(MSBDIdleInterval(INFINITY, 0.25, 1.0, 2.0), 1.0), "infinite sinceChange: idle");
    check(near(MSBDIdleInterval(0.0, NAN, 1.0, 2.0), 1.0), "NaN full falls back to idle");
    check(near(MSBDIdleInterval(0.0, 0.25, NAN, 2.0), 0.25), "NaN idle falls back to full");
    check(near(MSBDIdleInterval(0.0, 0.0, 1.0, 2.0), 1.0), "non-positive full falls back to idle");
    check(near(MSBDIdleInterval(0.0, 0.25, 0.1, 2.0), 0.25), "idle below full is raised to full");
    check(near(MSBDIdleInterval(0.0, 0.25, 1.0, NAN), 1.0), "NaN settle counts as 0 (idle at once)");
    check(near(MSBDIdleInterval(0.0, 0.25, 1.0, -3.0), 1.0), "negative settle counts as 0");
    { double d = MSBDIdleInterval(0.0, NAN, NAN, 2.0); check(isfinite(d) && d > 0.0, "both intervals NaN: a finite positive delay"); }
    { double d = MSBDIdleInterval(1.0, 0.25, 1.0, INFINITY); check(near(d, 0.25), "infinite settle keeps the full pace"); }

    printf("-- wall-second alignment\n");
    check(near(MSBDIdleAlignedDelay(100.0, 1.0, 0.05), 1.0), "on the boundary: the next second (1.0 s)");
    check(near(MSBDIdleAlignedDelay(100.02, 1.0, 0.05), 0.98), "0.02 s past: 0.98 s to the next second");
    check(near(MSBDIdleAlignedDelay(100.5, 1.0, 0.05), 0.5), "0.5 s past: 0.5 s");
    check(near(MSBDIdleAlignedDelay(100.94, 1.0, 0.05), 0.06), "0.06 s left: 0.06 s");
    check(near(MSBDIdleAlignedDelay(100.97, 1.0, 0.05), 0.05), "0.03 s left is lifted to the 0.05 s minimum");
    check(near(MSBDIdleAlignedDelay(100.999, 1.0, 0.05), 0.05), "1 ms left is lifted to the 0.05 s minimum");
    check(near(MSBDIdleAlignedDelay(100.5, 2.0, 0.05), 1.5), "a 2 s period: 1.5 s to the next multiple");
    check(near(MSBDIdleAlignedDelay(-0.3, 1.0, 0.05), 0.3), "negative wall clock: 0.3 s to 0.0");
    check(near(MSBDIdleAlignedDelay(-1.0, 1.0, 0.05), 1.0), "negative multiple: 1.0 s to the next");
    check(near(MSBDIdleAlignedDelay(-1e-20, 1.0, 0.05), 0.05), "tiny negative wall clock near 0: lifted to 0.05 s minimum (not 1.0 s)");
    { double d = MSBDIdleAlignedDelay(1e300, 1.0, 0.05); check(isfinite(d) && d >= 0.05 && d <= 1.0, "huge wall clock: finite delay in range"); }
    { double d = MSBDIdleAlignedDelay(1.7976931348623157e308, 1.0, 0.05); check(isfinite(d) && d >= 0.05 && d <= 1.0, "DBL_MAX: finite delay in range"); }
    check(near(MSBDIdleAlignedDelay(NAN, 1.0, 0.05), 1.0), "NaN wall clock: one period");
    check(near(MSBDIdleAlignedDelay(INFINITY, 1.0, 0.05), 1.0), "infinite wall clock: one period");
    check(near(MSBDIdleAlignedDelay(100.5, 0.0, 0.05), 0.05), "zero period: the minimum delay");
    check(near(MSBDIdleAlignedDelay(100.5, -1.0, 0.05), 0.05), "negative period: the minimum delay");
    check(near(MSBDIdleAlignedDelay(100.5, NAN, 0.05), 0.05), "NaN period: the minimum delay");
    check(near(MSBDIdleAlignedDelay(100.5, 1.0, NAN), 0.5), "NaN minimum: no minimum");
    { double wall = 100.30; wall += MSBDIdleAlignedDelay(wall, 1.0, 0.05); check(fabs(wall - 101.0) < 1e-9, "stepping by the aligned delay lands on the wall second"); }

    printf("-- hashing: -0.0 and NaN canonicalized (NaN distinct from +0.0)\n");
    check(MSBDIdleMix(h0, 1) != MSBDIdleMix(h0, 2), "different integers hash differently");
    check(MSBDIdleMix(h0, 1) != h0, "mixing changes the hash");
    check(MSBDIdleMixDouble(h0, 1.0) != MSBDIdleMixDouble(h0, 1.0000001), "different doubles hash differently");
    check(MSBDIdleMixDouble(h0, 0.0) == MSBDIdleMixDouble(h0, -0.0), "-0.0 and +0.0 hash the same");
    check(MSBDIdleMixDouble(h0, NAN) != MSBDIdleMixDouble(h0, 0.0), "NaN hashes distinctly from +0.0");
    check(MSBDIdleMixDouble(h0, nanBits(0x7ff8000000000001ULL)) == MSBDIdleMixDouble(h0, nanBits(0x7ff8000000000002ULL)),
          "two NaN payloads hash the same");
    check(MSBDIdleMixDouble(h0, NAN) == MSBDIdleMixDouble(h0, nanBits(0xfff8000000000001ULL)), "negative and positive NaN hash the same");
    check(MSBDIdleMixDouble(h0, INFINITY) != MSBDIdleMixDouble(h0, -INFINITY), "opposite infinities differ");

    printf("-- observe and touch\n");
    { uint64_t last = 0; int have = 0; double changedAt = -1.0;
      check(MSBDIdleObserve(&last, &have, 42, &changedAt, 5.0) == 1 && last == 42 && have == 1 && near(changedAt, 5.0),
            "first reading counts as a change and starts the settle");
      changedAt = 1.0;
      check(MSBDIdleObserve(&last, &have, 42, &changedAt, 9.0) == 0 && near(changedAt, 1.0), "same hash: no change, settle untouched");
      check(MSBDIdleObserve(&last, &have, 43, &changedAt, 9.0) == 1 && last == 43 && near(changedAt, 9.0), "new hash: a change, settle restarted");
      check(MSBDIdleObserve(NULL, &have, 1, &changedAt, 1.0) == 0, "NULL last is refused");
      check(MSBDIdleObserve(&last, NULL, 1, &changedAt, 1.0) == 0, "NULL have is refused");
      check(MSBDIdleObserve(&last, &have, 44, NULL, 3.0) == 1 && last == 44, "NULL changedAt is allowed");
    }
    { double c = 2.0;
      MSBDIdleTouch(&c, 7.5); check(near(c, 7.5), "touch records the time");
      MSBDIdleTouch(NULL, 1.0);   // (must not crash)
      MSBDIdleTouch(&c, NAN); check(near(c, 7.5), "NaN touch is ignored");
      MSBDIdleTouch(&c, INFINITY); check(near(c, 7.5), "infinite touch is ignored");
    }

    printf("-- at rest, and every so many seconds\n");
    check(MSBD_IDLE_SETTLE >= 4.0, "the settle is longer than the longest look back (VPN, 3.75 s)");
    check(MSBDIdleAtRest(4.99, 5.0) == 0, "4.99 s after a change: not at rest (a wake changes nothing, the next look is near)");
    check(MSBDIdleAtRest(5.0, 5.0) == 1, "5 s after a change: at rest, a wake looks at once");
    check(MSBDIdleAtRest(0.0, 5.0) == 0 && MSBDIdleAtRest(-1.0, 5.0) == 0 && MSBDIdleAtRest(NAN, 5.0) == 0, "just changed, the future, NaN: not at rest");
    check(MSBDIdleAtRest(0.0, NAN) == 1, "a NaN settle counts as none");
    check(MSBDIdleInterval(4.99, 0.25, 1.0, 5.0) == 0.25 && MSBDIdleInterval(5.0, 0.25, 1.0, 5.0) == 1.0, "rest and the slow pace begin at the same moment");
    { double last = -1.0; int n = 0;
      check(MSBDIdleEvery(&last, 10.0, 0.85) == 0 && near(last, 10.0), "the first call starts the clock");
      for (int i = 1; i <= 40; i++) n += MSBDIdleEvery(&last, 10.0 + 0.25 * i, 0.85);
      check(n == 10, "looks every 0.25 s for 10 s: 10 times, as every fourth look was");
      n = 0; for (int i = 1; i <= 10; i++) n += MSBDIdleEvery(&last, 20.0 + i + (i % 2 ? 0.05 : -0.05), 0.85);
      check(n == 10, "looks once a second, 0.05 s early or late: at every one of them (a counted look would come 2 or 3 times)"); }
    { double last = 0.0; check(MSBDIdleEvery(&last, 10.0, 0.85) == 1, "a clock at 0: due at the first call"); }
    { double a = 0.0, b = 0.0, wa = 0.0, wb = 0.0;   // (a look at rest lands on the wall second, up to a tenth late: two looks can be 0.9 s apart)
      for (int i = 1; i <= 60; i++) { double t = i + 0.1 * ((i * 7) % 11) / 11.0;
          if (!(t - a < 1.0)) { if (t - a > wa) wa = t - a; a = t; }
          if (!(t - b < 1.0 - MSBD_IDLE_SLACK)) { if (t - b > wb) wb = t - b; b = t; } }
      check(wa > 1.9, "a plain gate of 1 s under a look once a second: skipped now and then (2 s)");
      check(wb < 1.15, "the same gate with the slack: at every look"); }
    { double b = 0.0; int n = 0; for (int i = 1; i <= 400; i++) { double t = 0.25 * i + (i % 3) * 0.02; if (!(t - b < 1.0 - MSBD_IDLE_SLACK)) { n++; b = t; } }
      check(n <= 100, "at the full pace the slack asks no more often than before (every fourth look)"); }
    { double last = 100.0; check(MSBDIdleEvery(&last, 50.0, 0.85) == 1 && near(last, 50.0), "a clock that went back: due now, and counted from there"); }
    check(MSBDIdleEvery(NULL, 1.0, 1.0) == 1, "no clock: always due");
    { double last = 1.0; check(MSBDIdleEvery(&last, NAN, 1.0) == 1 && near(last, 1.0), "NaN now: due, the clock untouched"); }

    printf("%d checks, %d failed\n", gChecks, gFails);
    return gFails ? 1 : 0;
}
