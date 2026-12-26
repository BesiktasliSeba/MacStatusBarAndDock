// ProgressRule.h -- the words under a progress bar in Finder ("12.4 MB of 40 MB, About 5 seconds"), as a Mac's Finder says them. Plain C, Mac-tested
// (tools/test-finderprogress.sh).
#pragma once
#include <math.h>
#include <stdio.h>

// The speed, smoothed: a copy that stops for a second must not say "2 days". Fed whenever the numbers are looked at.
typedef struct { double at, rate, began; unsigned long long done; int fed; } MSBDEta;
static inline void MSBDEtaFeed(MSBDEta *e, double now, unsigned long long done) {
    if (!e->fed) { e->fed = 1; e->at = e->began = now; e->done = done; return; }
    double dt = now - e->at;
    if (dt < 0.5) return;
    double r = done >= e->done ? (double)(done - e->done) / dt : 0, k = 1.0 - exp(-dt / 4.0);   // (the last 4 seconds count most)
    e->rate = e->rate <= 0 ? r : e->rate + (r - e->rate) * k;
    e->at = now; e->done = done;
}
// Seconds left, -1: not known yet (the first 2 seconds, no total, nothing moving).
static inline double MSBDEtaLeft(const MSBDEta *e, double now, unsigned long long done, unsigned long long total) {
    if (!e->fed || !total || done > total || now - e->began < 2.0 || e->rate <= 0) return -1;
    return (double)(total - done) / e->rate;
}
static inline void MSBDEtaText(double left, char *out, size_t cap) {
    if (left < 0) snprintf(out, cap, "Estimating time remaining…");
    else if (left < 5) snprintf(out, cap, "About 5 seconds");
    else if (left < 55) snprintf(out, cap, "About %d seconds", (int)(ceil(left / 5.0) * 5));
    else if (left < 90) snprintf(out, cap, "About a minute");
    else if (left < 55 * 60) snprintf(out, cap, "About %d minutes", (int)lround(left / 60.0));
    else if (left < 90 * 60) snprintf(out, cap, "About an hour");
    else if (left < 24 * 3600) snprintf(out, cap, "About %d hours", (int)lround(left / 3600.0));
    else snprintf(out, cap, "More than a day");
}
