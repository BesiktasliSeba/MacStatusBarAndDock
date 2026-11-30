// PointerShake.h -- Shake Pointer to Locate (1.8.9.2): pure-C reversal detector, Darwin state word packing, and 1.0 s lease math.
// SpringBoard feeds pointer hover coordinates from each screen's system gesture window into MSBDPtrShakeStep; normal glides do a few
// floating-point operations in place with zero allocations and zero IPC. Only when 4 brisk back-and-forth reversals occur within 0.55 s
// does it emit START / RENEW / STOP so pointeruid scales the live cursor vector around its hotspot at native display refresh rate.
#ifndef MSBD_POINTER_SHAKE_H
#define MSBD_POINTER_SHAKE_H

#include <math.h>
#include <stdint.h>
#include <string.h>
#ifdef __COREFOUNDATION__
#include <CoreFoundation/CoreFoundation.h>
#endif

#define MSBD_SHAKE_PREF_KEY      "shakePointerToLocate"
#define MSBD_SHAKE_NOTE          "com.besiktasliseba.macpointer.shake"

#define MSBD_SHAKE_DEADBAND_PT   5.0     // accumulate sub-5 pt high-rate mouse steps before scoring direction
#define MSBD_SHAKE_MIN_STROKE_PT 18.0    // minimum forward travel per stroke before a reversal counts
#define MSBD_SHAKE_MIN_SPEED     380.0   // minimum average speed (pt/s) of completed stroke
#define MSBD_SHAKE_SUSTAIN_SPEED 350.0   // brisk speed that keeps extending hold shortly after a reversal
#define MSBD_SHAKE_REV_DOT      -0.35    // cos(~110 deg): requires a real turnaround, not a shallow bend
#define MSBD_SHAKE_FWD_DOT       0.50    // cos(60 deg): forward progress along current stroke direction
#define MSBD_SHAKE_MAX_SIDE_PT   12.0    // maximum sideways rounding at turnaround apex (rejects circles of every radius)
#define MSBD_SHAKE_PAUSE_S       0.18    // pause > 180 ms ends current stroke
#define MSBD_SHAKE_WINDOW_S      0.55    // sliding window for the 4 reversals
#define MSBD_SHAKE_HOLD_S        0.40    // stays enlarged 0.40 s after shaking stops
#define MSBD_SHAKE_RESAY_S       0.18    // lease renewal cadence while shaking continues
#define MSBD_SHAKE_LEASE_S       1.00    // pointeruid auto-shrinks if SpringBoard stops renewing for 1.0 s
#define MSBD_SHAKE_REVERSALS     4       // 4 reversals (~2 full back-and-forth shakes)

typedef enum {
    MSBD_SHAKE_NONE  = 0,
    MSBD_SHAKE_START = 1,
    MSBD_SHAKE_RENEW = 2,
    MSBD_SHAKE_STOP  = 3
} MSBDPtrShakeAction;

typedef struct {
    double anchorX, anchorY, anchorT;
    double lastRawT;
    double segStartX, segStartY, segStartT;
    double segPeakX, segPeakY, segPeakT;
    double dirX, dirY;
    double sidewaysDist;
    int hasAnchor, hasDir;
    double revTimes[8];
    int revCount;
    int shaking;
    double shakeUntil;
    double lastSayAt;
} MSBDPtrShake;

static inline void MSBDPtrShakeReset(MSBDPtrShake *s) {
    if (s) memset(s, 0, sizeof(*s));
}

// Default ON (1) when unset (-1), matching macOS Pointer settings.
static inline int MSBDPtrShakeOn(int stored) {
    return stored >= 0 ? (stored != 0) : 1;
}

#ifdef __COREFOUNDATION__
static inline int MSBDPtrShakeStored(CFTypeRef v) {
    return v && CFGetTypeID(v) == CFBooleanGetTypeID() ? (CFBooleanGetValue((CFBooleanRef)v) ? 1 : 0) : -1;
}
#endif

static inline uint64_t MSBDPtrShakePack(int active, unsigned display, uint32_t gen) {
    if (!active) return 0ULL;
    return 1ULL | ((uint64_t)(display & 0x7fu) << 1) | ((uint64_t)gen << 8);
}

static inline int MSBDPtrShakeActive(uint64_t word) { return (int)(word & 1ULL); }
static inline unsigned MSBDPtrShakeDisplay(uint64_t word) { return (unsigned)((word >> 1) & 0x7fULL); }
static inline uint32_t MSBDPtrShakeGen(uint64_t word) { return (uint32_t)((word >> 8) & 0xffffffffULL); }

static inline int MSBDPtrShakeLeaseFresh(uint64_t word, double receivedAt, double now) {
    if (!MSBDPtrShakeActive(word)) return 0;
    if (now < receivedAt - 0.05) return 0;
    return (now - receivedAt) < MSBD_SHAKE_LEASE_S;
}

static inline void MSBDPtrShakePruneReversals(MSBDPtrShake *s, double now) {
    int keep = 0;
    for (int i = 0; i < s->revCount; i++) {
        if (now - s->revTimes[i] <= MSBD_SHAKE_WINDOW_S) s->revTimes[keep++] = s->revTimes[i];
    }
    s->revCount = keep;
}

static inline MSBDPtrShakeAction MSBDPtrShakePoll(MSBDPtrShake *s, double now) {
    if (!s || !s->shaking) return MSBD_SHAKE_NONE;
    if (now >= s->shakeUntil) {
        s->shaking = 0;
        s->hasDir = 0;
        s->revCount = 0;
        s->sidewaysDist = 0;
        return MSBD_SHAKE_STOP;
    }
    return MSBD_SHAKE_NONE;
}

static inline MSBDPtrShakeAction MSBDPtrShakeCancel(MSBDPtrShake *s) {
    if (!s) return MSBD_SHAKE_NONE;
    int was = s->shaking;
    MSBDPtrShakeReset(s);
    return was ? MSBD_SHAKE_STOP : MSBD_SHAKE_NONE;
}

static inline MSBDPtrShakeAction MSBDPtrShakeStep(MSBDPtrShake *s, double x, double y, double t) {
    if (!s || !isfinite(x) || !isfinite(y) || !isfinite(t)) return MSBD_SHAKE_NONE;

    if (s->hasAnchor && t < s->lastRawT) {
        int was = s->shaking;
        MSBDPtrShakeReset(s);
        if (was) return MSBD_SHAKE_STOP;
    }

    // Check if an active shake hold expired before this sample.
    if (s->shaking && t >= s->shakeUntil) {
        s->shaking = 0;
        s->hasDir = 0;
        s->revCount = 0;
        s->sidewaysDist = 0;
        s->anchorX = x; s->anchorY = y; s->anchorT = t; s->lastRawT = t;
        s->hasAnchor = 1;
        return MSBD_SHAKE_STOP;
    }

    if (!s->hasAnchor) {
        s->hasAnchor = 1;
        s->anchorX = x; s->anchorY = y; s->anchorT = t; s->lastRawT = t;
        return MSBD_SHAKE_NONE;
    }

    double rawDt = t - s->lastRawT;
    s->lastRawT = t;
    if (rawDt > MSBD_SHAKE_PAUSE_S) {
        s->anchorX = x; s->anchorY = y; s->anchorT = t;
        s->hasDir = 0;
        s->sidewaysDist = 0;
        MSBDPtrShakePruneReversals(s, t);
        return MSBD_SHAKE_NONE;
    }

    double dx = x - s->anchorX, dy = y - s->anchorY;
    double stepDist = hypot(dx, dy);
    if (stepDist < MSBD_SHAKE_DEADBAND_PT) return MSBD_SHAKE_NONE;

    double stepDt = t - s->anchorT;
    double prevX = s->anchorX, prevY = s->anchorY, prevT = s->anchorT;
    s->anchorX = x; s->anchorY = y; s->anchorT = t;
    if (stepDt <= 1e-6) return MSBD_SHAKE_NONE;

    double ux = dx / stepDist, uy = dy / stepDist;
    double stepSpeed = stepDist / stepDt;
    MSBDPtrShakePruneReversals(s, t);

    if (!s->hasDir) {
        s->hasDir = 1;
        s->segStartX = prevX; s->segStartY = prevY; s->segStartT = prevT;
        s->segPeakX = x; s->segPeakY = y; s->segPeakT = t;
        s->dirX = ux; s->dirY = uy;
        s->sidewaysDist = 0;
        return MSBD_SHAKE_NONE;
    }

    double dot = ux * s->dirX + uy * s->dirY;
    int reversedNow = 0;

    if (dot >= MSBD_SHAKE_FWD_DOT) {
        // Advancing along current stroke direction (refine axis only in the initial 15 pt before any sideways curve).
        if (s->sidewaysDist == 0.0) {
            s->segPeakX = x; s->segPeakY = y; s->segPeakT = t;
            double fdx = x - s->segStartX, fdy = y - s->segStartY;
            double flen = hypot(fdx, fdy);
            if (flen >= MSBD_SHAKE_DEADBAND_PT && flen <= 15.0) {
                s->dirX = fdx / flen;
                s->dirY = fdy / flen;
            }
        }
    } else if (dot <= MSBD_SHAKE_REV_DOT) {
        // Sharp reversal candidate: check forward distance, speed, and absence of wide circular turn.
        double fwdLen = hypot(s->segPeakX - s->segStartX, s->segPeakY - s->segStartY);
        double fwdDt = s->segPeakT - s->segStartT;
        double fwdSpeed = fwdDt > 1e-6 ? (fwdLen / fwdDt) : 0.0;
        if (s->sidewaysDist <= MSBD_SHAKE_MAX_SIDE_PT && fwdLen >= MSBD_SHAKE_MIN_STROKE_PT && fwdSpeed >= MSBD_SHAKE_MIN_SPEED) {
            if (s->revCount < (int)(sizeof(s->revTimes) / sizeof(s->revTimes[0]))) {
                s->revTimes[s->revCount++] = t;
            } else {
                memmove(&s->revTimes[0], &s->revTimes[1], sizeof(s->revTimes) - sizeof(s->revTimes[0]));
                s->revTimes[7] = t;
            }
            reversedNow = 1;
        }
        // Start new stroke from the turnaround point in the new direction.
        s->segStartX = prevX; s->segStartY = prevY; s->segStartT = prevT;
        s->segPeakX = x; s->segPeakY = y; s->segPeakT = t;
        s->dirX = ux; s->dirY = uy;
        s->sidewaysDist = 0;
    } else {
        // Sideways movement (-0.35 < dot < 0.50): allow tiny turnaround rounding, but reset if curving smoothly (circle / L-turn).
        s->sidewaysDist += stepDist;
        if (s->sidewaysDist > MSBD_SHAKE_MAX_SIDE_PT) {
            s->segStartX = prevX; s->segStartY = prevY; s->segStartT = prevT;
            s->segPeakX = x; s->segPeakY = y; s->segPeakT = t;
            s->dirX = ux; s->dirY = uy;
            s->sidewaysDist = 0;
        }
    }

    if (!s->shaking) {
        if (reversedNow && s->revCount >= MSBD_SHAKE_REVERSALS) {
            s->shaking = 1;
            s->shakeUntil = t + MSBD_SHAKE_HOLD_S;
            s->lastSayAt = t;
            return MSBD_SHAKE_START;
        }
        return MSBD_SHAKE_NONE;
    }

    // Already shaking: extend hold on reversals or brisk follow-through right after a reversal.
    int recentRev = s->revCount > 0 && (t - s->revTimes[s->revCount - 1]) <= 0.30;
    if (reversedNow || (recentRev && stepSpeed >= MSBD_SHAKE_SUSTAIN_SPEED)) {
        s->shakeUntil = t + MSBD_SHAKE_HOLD_S;
    }
    if (t - s->lastSayAt >= MSBD_SHAKE_RESAY_S) {
        s->lastSayAt = t;
        return MSBD_SHAKE_RENEW;
    }
    return MSBD_SHAKE_NONE;
}

#endif
