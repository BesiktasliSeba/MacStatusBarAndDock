// SteadyClock.h -- the time as a date's seconds (since 1970) that no one can set back while the process runs (699). For "is it 20 s since": with the wall clock set
// back by an hour, every such question said "not yet" for an hour. A clock set forward is followed (a time from another process or a file stays comparable), and
// it goes on while the iPad sleeps.
#pragma once
#include <sys/time.h>
#include <time.h>
static inline double MSBDSteadyFrom(double wall, double ran, double *offset, int *set) {   // (ran: seconds of a clock that only runs forward; plain, for the Mac test)
    if (!*set || wall > ran + *offset) { *offset = wall - ran; *set = 1; }
    return ran + *offset;
}
#ifdef MSBD_STEADY_NOW   // (the Mac tests' own time: they play hours in a second)
static inline double MSBDSteadyNow(void) { return MSBD_STEADY_NOW; }
#else
static inline double MSBDSteadyNow(void) {   // (each file that asks has its own offset; two threads at once only work the same one out twice)
    static double offset; static int set;
    struct timeval tv; gettimeofday(&tv, 0);
    return MSBDSteadyFrom((double)tv.tv_sec + (double)tv.tv_usec / 1e6, (double)clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1e9, &offset, &set);
}
#endif
