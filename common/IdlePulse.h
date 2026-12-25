// IdlePulse.h: the one timing rule the event-driven timers share (common, plain C, no platform calls; tools/test-idletimers.sh runs the same code).
//
// A timer runs at its full rate while its watched state changes or events keep arriving (the settle time), then falls back to its idle interval.
// A wall-aligned timer (the 1 s tick) lands on the next wall second while idle, at least minDelay away. A hash of the watched state, built with
// MSBDIdleMix / MSBDIdleMixDouble, tells a change from a rest; NaN (canonical quiet NaN, distinct from +0.0) and -0.0 are canonicalized so an
// unchanged value never reads as a change while a 0.0 <-> NaN transition still does.
#pragma once
#include <math.h>
#include <stdint.h>
#include <string.h>

#define MSBD_IDLE_SEED 1469598103934665603ULL   // FNV-1a 64-bit offset basis
#define MSBD_IDLE_SLACK 0.15   // seconds a look at rest can come before the full second: taken off a gate of whole seconds ("not again within 1 s")
#define MSBD_IDLE_SETTLE 5.0   // seconds at the full rate after the last change, event or touch

// Mix one integer into a running hash.
static inline uint64_t MSBDIdleMix(uint64_t h, uint64_t v) {
    h ^= v;
    h *= 1099511628211ULL;
    h ^= h >> 32;
    return h;
}

// Mix one double into a running hash by its bits, after canonicalizing the two values that have many bit patterns for one number: every NaN
// becomes one canonical quiet NaN (distinct from +0.0), and -0.0 becomes +0.0.
static inline uint64_t MSBDIdleMixDouble(uint64_t h, double v) {
    uint64_t bits = 0;
    if (isnan(v)) {
        bits = 0x7ff8000000000000ULL;
    } else {
        if (v == 0.0) v = 0.0;
        memcpy(&bits, &v, sizeof bits);
    }
    return MSBDIdleMix(h, bits);
}

// Record an event at now. NULL and non-finite times are ignored (the clock stays where it was).
static inline void MSBDIdleTouch(double *changedAt, double now) {
    if (!changedAt || !isfinite(now)) return;
    *changedAt = now;
}

// Compare the watched state's hash with the last one. Returns 1 on a change (the first reading counts as one) and restarts the settle time at
// now; returns 0 when unchanged. last and have must be non-NULL; changedAt may be NULL.
static inline int MSBDIdleObserve(uint64_t *last, int *have, uint64_t sig, double *changedAt, double now) {
    if (!last || !have) return 0;
    if (*have && *last == sig) return 0;
    *last = sig;
    *have = 1;
    if (changedAt) MSBDIdleTouch(changedAt, now);
    return 1;
}

// The interval to wait for the next look: full while the last change or event is younger than settle, idle afterwards. A NaN or negative
// sinceChange counts as just changed (full); NaN or non-positive intervals fall back to the other one; a NaN settle counts as 0.
static inline double MSBDIdleInterval(double sinceChange, double full, double idle, double settle) {
    if (!isfinite(full) || full <= 0.0) full = (isfinite(idle) && idle > 0.0) ? idle : 1.0;
    if (!isfinite(idle) || idle < full) idle = full;
    if (isnan(settle) || settle < 0.0) settle = 0.0;
    if (isnan(sinceChange) || sinceChange < 0.0) return full;
    return sinceChange < settle ? full : idle;
}

// Whether a wake has to look at once: only a timer at rest does. One at its full rate looks again as soon as it always did.
static inline int MSBDIdleAtRest(double sinceChange, double settle) {
    if (isnan(settle) || settle < 0.0) settle = 0.0;
    if (isnan(sinceChange) || sinceChange < 0.0) return 0;
    return sinceChange >= settle;
}

// Work done every so many seconds inside a look, by the clock and not by counting looks (a counted one takes four times as long at rest). The first
// call starts the clock (*last below 0), later ones answer 1 once `every` has passed. `every` is a little under the wanted time, so that a look
// that comes some hundredths early is not skipped. A clock that jumped back: due now.
static inline int MSBDIdleEvery(double *last, double now, double every) {
    if (!last || !isfinite(now)) return 1;
    if (*last < 0.0) { *last = now; return 0; }
    if (now >= *last && now - *last < every) return 0;
    *last = now;
    return 1;
}

// The delay from wallNow to the next wall-aligned multiple of period, at least minDelay (for a 1 s timer: the next whole second, 0.05 s at
// least). No float-to-integer cast: negative (including tiny negative near 0) and huge wall clocks work as well as ordinary ones, and NaN or
// a bad period still gives a finite delay.
static inline double MSBDIdleAlignedDelay(double wallNow, double period, double minDelay) {
    if (!isfinite(minDelay) || minDelay < 0.0) minDelay = 0.0;
    if (!isfinite(period) || period <= 0.0) return minDelay;
    if (!isfinite(wallNow)) return period < minDelay ? minDelay : period;
    double phase = fmod(wallNow, period);
    if (!isfinite(phase)) return period < minDelay ? minDelay : period;
    double delay = phase < 0.0 ? -phase : (period - phase);
    if (!isfinite(delay) || delay <= 0.0 || delay > period) delay = period;
    if (delay < minDelay) delay = minDelay;
    return delay;
}
