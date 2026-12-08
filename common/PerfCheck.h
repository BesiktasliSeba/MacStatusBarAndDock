// PerfCheck.h -- 1.8.9.7 Advanced Diagnostics, Run Performance Check: a short check of this iPad against itself, run in
// the Settings process only when the button is tapped. Plain C + GCD, so tools/test-perfcheck.sh runs this very code on the Mac.
// Four parts, about 2.5 s together, hard stop at 3.5 s, the cancel flag looked at every few milliseconds (never more than 50 ms):
//   1. single-core: an integer + floating-point loop on one thread (a score: millions of loop steps per second);
//   2. multi-core: the same loop on every performance core at once (dispatch_apply), the same score summed;
//   3. memory copy: 32 MB (two 16 MB halves, touched first so page faults do not count), copied 1 MB at a time: GB per second;
//   4. timer accuracy: 200 sleeps of 1 ms (mach_wait_until): how late each wake-up was, median and spread (25th to 75th percentile), in ms.
// Numbers only; compared with this iPad's own last result, never with other devices.
#ifndef MSBD_PERF_CHECK_H
#define MSBD_PERF_CHECK_H
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <mach/mach_time.h>
#include <sys/sysctl.h>
#include <dispatch/dispatch.h>

typedef struct {
    double single;        // score (millions of loop steps per second), one core
    double multi;         // the same on every performance core at once
    int cores;            // how many cores the multi-core part used
    double copyGBs;       // memory copy, GB/s
    double lateMedMs;     // timer: median lateness of a 1 ms sleep
    double lateSpreadMs;  // timer: 75th - 25th percentile of the lateness
    double tookS;         // the whole check, seconds
    int cancelled;        // 1: stopped by Cancel (nothing to save)
    int cut;              // 1: the 3.5 s hard stop ended a part early (its number from what ran)
} MSBDPerfResult;

typedef struct {
    volatile int cancel;       // set from any thread: the check stops within a few ms
    volatile double progress;  // 0..1, for the page
} MSBDPerfRun;

#define kMSBDPerfHardStopS 3.5
#define kMSBDPerfCopyBytes (32u << 20)

static inline double MSBDPerfNow(void) {
    static mach_timebase_info_data_t tb;
    if (!tb.denom) mach_timebase_info(&tb);
    return (double)mach_absolute_time() * tb.numer / tb.denom / 1e9;
}
// One unit of the loop: 4096 integer + floating-point steps. Returns a value so the compiler keeps the work.
static inline uint64_t MSBDPerfUnit(uint64_t x, double *f) {
    double d = *f;
    for (int i = 0; i < 4096; i++) { x ^= x << 13; x ^= x >> 7; x ^= x << 17; d = d * 1.0000001 + (double)(x & 0xff) * 1e-9; }
    *f = d; return x;
}
static inline int MSBDPerfCores(void) {
    int n = 0; size_t l = sizeof n;
    if (sysctlbyname("hw.perflevel0.logicalcpu", &n, &l, NULL, 0) != 0 || n <= 0) { l = sizeof n; if (sysctlbyname("hw.activecpu", &n, &l, NULL, 0) != 0) n = 1; }
    return n < 1 ? 1 : n > 32 ? 32 : n;
}
static inline int MSBDPerfCmpD(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return (x > y) - (x < y); }
static inline int MSBDPerfStop(MSBDPerfRun *run, double hardStop) { return run->cancel || MSBDPerfNow() >= hardStop; }

// Runs the check (blocking: call it on a background queue). Returns 1 with a result, 0 when cancelled (out->cancelled = 1).
static inline int MSBDPerfCheck(MSBDPerfRun *run, MSBDPerfResult *out) {
    memset(out, 0, sizeof *out);
    double t0 = MSBDPerfNow(), hard = t0 + kMSBDPerfHardStopS;
    run->progress = 0;
    __block volatile uint64_t sink = 0;
    // 1. single-core, 0.5 s
    {
        double f = 1.0, start = MSBDPerfNow(), end = start + 0.5; uint64_t x = 88172645463325252ULL, units = 0;
        while (MSBDPerfNow() < end && !MSBDPerfStop(run, hard)) { x = MSBDPerfUnit(x, &f); units++; }
        sink += x + (uint64_t)f;
        double took = MSBDPerfNow() - start;
        if (run->cancel) goto cancelled;
        out->single = took > 0 ? units * 4096.0 / took / 1e6 : 0;
        if (MSBDPerfNow() >= hard) out->cut = 1;
        run->progress = 0.2;
    }
    // 2. multi-core, 0.7 s
    {
        int n = MSBDPerfCores(); out->cores = n;
        __block uint64_t *units = calloc((size_t)n, sizeof(uint64_t));
        double start = MSBDPerfNow(), end = start + 0.7;
        dispatch_apply((size_t)n, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^(size_t i) {
            double f = 1.0 + i; uint64_t x = 88172645463325252ULL ^ (i * 0x9E3779B97F4A7C15ULL), u = 0;
            while (MSBDPerfNow() < end && !MSBDPerfStop(run, hard)) { x = MSBDPerfUnit(x, &f); u++; }
            units[i] = u; sink += x + (uint64_t)f;
        });
        double took = MSBDPerfNow() - start; uint64_t sum = 0;
        for (int i = 0; i < n; i++) sum += units[i];
        free(units);
        if (run->cancel) goto cancelled;
        out->multi = took > 0 ? sum * 4096.0 / took / 1e6 : 0;
        if (MSBDPerfNow() >= hard) out->cut = 1;
        run->progress = 0.5;
    }
    // 3. memory copy, 0.5 s
    {
        size_t half = kMSBDPerfCopyBytes / 2, chunk = 1u << 20;
        char *a = malloc(half), *b = malloc(half);
        if (a && b) {
            memset(a, 1, half); memset(b, 2, half);
            double start = MSBDPerfNow(), end = start + 0.5; uint64_t bytes = 0; size_t off = 0;
            while (MSBDPerfNow() < end && !MSBDPerfStop(run, hard)) {
                memcpy(b + off, a + off, chunk); bytes += chunk; off += chunk; if (off >= half) off = 0;
            }
            sink += (uint64_t)b[half - 1];
            double took = MSBDPerfNow() - start;
            out->copyGBs = took > 0 ? bytes / took / 1e9 : 0;
        }
        free(a); free(b);
        if (run->cancel) goto cancelled;
        if (MSBDPerfNow() >= hard) out->cut = 1;
        run->progress = 0.75;
    }
    // 4. timer accuracy: 200 sleeps of 1 ms
    {
        static mach_timebase_info_data_t tb;
        if (!tb.denom) mach_timebase_info(&tb);
        double late[200]; int got = 0;
        uint64_t oneMs = (uint64_t)(1e6 * tb.denom / tb.numer);
        for (int i = 0; i < 200 && !MSBDPerfStop(run, hard); i++) {
            uint64_t target = mach_absolute_time() + oneMs;
            mach_wait_until(target);
            uint64_t now = mach_absolute_time();
            late[got++] = now > target ? (double)(now - target) * tb.numer / tb.denom / 1e6 : 0.0;
            if ((i & 15) == 0) run->progress = 0.75 + 0.25 * i / 200.0;
        }
        if (run->cancel) goto cancelled;
        if (got < 200) out->cut = 1;
        if (got >= 20) {
            qsort(late, (size_t)got, sizeof(double), MSBDPerfCmpD);
            out->lateMedMs = late[got / 2];
            out->lateSpreadMs = late[(got * 3) / 4] - late[got / 4];
        } else { out->lateMedMs = -1; out->lateSpreadMs = -1; }
    }
    out->tookS = MSBDPerfNow() - t0;
    run->progress = 1.0;
    (void)sink;
    return 1;
cancelled:
    out->cancelled = 1; out->tookS = MSBDPerfNow() - t0;
    return 0;
}

// Beside the last result: the change in percent (positive = better for the scores and GB/s; for "ms late" lower is better, the caller says
// which), NAN when there is no last result or it is not a number.
static inline double MSBDPerfChangePct(double now, double prev) {
    if (!(prev > 0) || !(now >= 0)) return NAN;
    return (now - prev) * 100.0 / prev;
}

#endif
