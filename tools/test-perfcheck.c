// test-perfcheck.c -- Mac test of common/PerfCheck.h (1.8.9.7 Advanced Diagnostics, Run Performance Check): it completes inside the hard stop,
// gives sane numbers, Cancel stops it within 50 ms and saves nothing, and the change beside the last result. Run by test-perfcheck.sh.
#include <stdio.h>
#include <pthread.h>
#include <unistd.h>
#include "../common/PerfCheck.h"
static int fails = 0, checks = 0;
static void Int(const char *what, long got, long want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %ld, want %ld)\n", what, got, want); } }
static void Ok(const char *what, int ok, double v) { checks++; if (ok) printf("PASS  %s (%g)\n", what, v); else { fails++; printf("FAIL  %s (%g)\n", what, v); } }
static MSBDPerfRun gRun; static double gCancelAt;
static void *canceller(void *arg) { usleep((useconds_t)(*(double *)arg * 1e6)); gCancelAt = MSBDPerfNow(); gRun.cancel = 1; return NULL; }
int main(void) {
    MSBDPerfResult r; memset(&gRun, 0, sizeof gRun);
    int ok = MSBDPerfCheck(&gRun, &r);
    Int("a whole run returns a result", ok, 1);
    Ok("  ... inside the 3.5 s hard stop", r.tookS <= 3.5 + 0.05, r.tookS);
    Ok("  ... and about 2-3 s long (the parts' own budgets)", r.tookS >= 1.5 && r.tookS <= 3.2, r.tookS);
    Ok("  ... single-core score above 0", r.single > 0, r.single);
    Ok("  ... at least one core used", r.cores >= 1, r.cores);
    Ok("  ... multi-core at least 0.9 x single (more cores, never less work)", r.multi >= r.single * 0.9, r.multi);
    Ok("  ... memory copy at least 0.5 GB/s", r.copyGBs >= 0.5, r.copyGBs);
    Ok("  ... timer lateness measured, and under 50 ms", r.lateMedMs >= 0 && r.lateMedMs < 50, r.lateMedMs);
    Ok("  ... timer spread not negative", r.lateSpreadMs >= 0, r.lateSpreadMs);
    Int("  ... not cancelled", r.cancelled, 0);
    Ok("  ... progress reached 1", gRun.progress >= 1.0, gRun.progress);
    double when[4] = { 0.2, 0.9, 1.5, 1.9 };   // one cancel in each part (the timer part runs from about 1.75 s)
    const char *part[4] = { "single-core", "multi-core", "memory copy", "timer" };
    for (int i = 0; i < 4; i++) {
        memset(&gRun, 0, sizeof gRun); pthread_t t; pthread_create(&t, NULL, canceller, &when[i]);
        int ok2 = MSBDPerfCheck(&gRun, &r); double stoppedAt = MSBDPerfNow(); pthread_join(t, NULL);
        char what[160];
        snprintf(what, sizeof what, "Cancel during the %s part: no result (nothing to save)", part[i]); Int(what, ok2 == 0 && r.cancelled == 1, 1);
        snprintf(what, sizeof what, "  ... stopped within 50 ms of the tap (%s)", part[i]); Ok(what, stoppedAt - gCancelAt <= 0.050, (stoppedAt - gCancelAt) * 1000);
    }
    Ok("change: 110 against 100 -> +10 %", MSBDPerfChangePct(110, 100) > 9.999 && MSBDPerfChangePct(110, 100) < 10.001, MSBDPerfChangePct(110, 100));
    Ok("change: no last result -> not a number", isnan(MSBDPerfChangePct(110, 0)), MSBDPerfChangePct(110, 0));
    Ok("change: a last result that is not a number -> not a number", isnan(MSBDPerfChangePct(110, NAN)), 0);
    printf("%s: %d/%d\n", fails ? "test-perfcheck FAILED" : "test-perfcheck: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
