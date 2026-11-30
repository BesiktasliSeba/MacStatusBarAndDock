#ifndef MSBD_SMOOTH_DRAG_H
#define MSBD_SMOOTH_DRAG_H

// SmoothDrag.h (1.8.9.2): shared pure-C state machine for smooth drag and resize start across all window
// engines, our own windows (Finder, TextEdit, Activity Monitor, Display Settings), Sticky Notes and desktop icons,
// plus the scalar dirty check that keeps Sticky Notes on other Home Screen pages at zero work at rest.

#include <math.h>
#include <stdbool.h>
#include <stdint.h>

#define MSBD_SMOOTH_BASE_LIMIT  60.0
#define MSBD_SMOOTH_FLICK_LIMIT 260.0
#define MSBD_SMOOTH_MIN_SPAN    24.0
#define MSBD_SMOOTH_MAX_AGE     1.5

typedef struct {
    uintptr_t downTouchId;
    double downTimestamp;
    double downX, downY;
    int downCount;
    int downActive;
    int active;
    int handed;
    uintptr_t followTouchId;
    double panStartX, panStartY;
    double beforeX, beforeY;
    double catchSpan;
    double caught;
    double lastX, lastY;
    double lastOutX, lastOutY;
    double handOffX, handOffY;
} MSBDSmoothDrag;

typedef struct {
    int initialized;
    int dirty;
    int lastShown;
    uint64_t lastGen;
    uintptr_t lastScrollId;
    uint64_t lastScrollSubviews;
    double areaX, areaY, areaW, areaH;
    double offX, offY;
    double contentW, contentH;
} MSBDPagesSyncState;

static inline double MSBDSmoothMaxBefore(bool sameSingleTouch, double dt) {
    if (!isfinite(dt) || dt < -0.001 || dt > MSBD_SMOOTH_MAX_AGE) return 0.0;
    if (sameSingleTouch && dt > 0.0005 && dt <= 0.25) return MSBD_SMOOTH_FLICK_LIMIT;
    return MSBD_SMOOTH_BASE_LIMIT;
}

static inline double MSBDSmoothCatchSpan(double bx, double by) {
    double d = hypot(bx, by);
    return isfinite(d) ? fmax(MSBD_SMOOTH_MIN_SPAN, 2.0 * d) : MSBD_SMOOTH_MIN_SPAN;
}

static inline double MSBDSmoothAdvance(double prevCaught, double sinceX, double sinceY, double beforeX, double beforeY, bool ended) {
    if (ended) return 1.0;
    double span = MSBDSmoothCatchSpan(beforeX, beforeY);
    double step = hypot(sinceX, sinceY) / span;
    if (!isfinite(step)) return prevCaught;
    if (step < 0.0) step = 0.0;
    if (step > 1.0) step = 1.0;
    return fmax(prevCaught, step);
}

static inline void MSBDSmoothDragReset(MSBDSmoothDrag *d) {
    if (!d) return;
    *d = (MSBDSmoothDrag){0};
}

static inline void MSBDSmoothDragNoteDown(MSBDSmoothDrag *d, uintptr_t touchId, double ts, double x, double y) {
    if (!d || !isfinite(x) || !isfinite(y) || !isfinite(ts)) return;
    if (d->downActive && d->downTouchId != 0 && touchId != 0 && d->downTouchId != touchId && (ts - d->downTimestamp) <= MSBD_SMOOTH_MAX_AGE) {
        d->downCount++;
        return;
    }
    d->downTouchId = touchId;
    d->downTimestamp = ts;
    d->downX = x;
    d->downY = y;
    d->downCount = 1;
    d->downActive = 1;
}

static inline void MSBDSmoothDragClearDown(MSBDSmoothDrag *d) {
    if (!d) return;
    d->downActive = 0;
    d->downCount = 0;
}

static inline bool MSBDSmoothDragBegin(MSBDSmoothDrag *d, uintptr_t panTouchId, double nowTs, double panX, double panY, int numTouches) {
    if (!d) return false;
    d->active = 0;
    d->handed = 0;
    d->caught = 0.0;
    d->followTouchId = 0;
    d->handOffX = 0.0;
    d->handOffY = 0.0;
    d->lastOutX = 0.0;
    d->lastOutY = 0.0;
    if (!d->downActive || d->downCount != 1 || numTouches != 1) {
        d->downActive = 0;
        return false;
    }
    if (!isfinite(panX) || !isfinite(panY) || !isfinite(d->downX) || !isfinite(d->downY)) {
        d->downActive = 0;
        return false;
    }
    if (d->downTouchId != 0 && panTouchId != 0 && d->downTouchId != panTouchId) {
        d->downActive = 0;
        return false;
    }
    bool sameTouch = (panTouchId != 0 && panTouchId == d->downTouchId);
    double dt = nowTs - d->downTimestamp;
    double bx = panX - d->downX, by = panY - d->downY;
    double dist = hypot(bx, by);
    double lim = MSBDSmoothMaxBefore(sameTouch, dt);
    d->downActive = 0;
    if (!isfinite(dist) || !(dist < lim)) return false;
    d->active = 1;
    d->followTouchId = panTouchId;
    d->panStartX = d->lastX = panX;
    d->panStartY = d->lastY = panY;
    d->beforeX = bx;
    d->beforeY = by;
    d->catchSpan = MSBDSmoothCatchSpan(bx, by);
    return true;
}

static inline void MSBDSmoothDragStep(MSBDSmoothDrag *d, bool hasFollowTouch, double followX, double followY,
                                      double rawTransX, double rawTransY, bool ended, double *outDx, double *outDy) {
    if (!d) {
        if (outDx) *outDx = rawTransX;
        if (outDy) *outDy = rawTransY;
        return;
    }
    if (d->active) {
        if (!ended && !hasFollowTouch) {
            d->active = 0;
            d->handed = 1;
            d->handOffX = d->lastOutX - rawTransX;
            d->handOffY = d->lastOutY - rawTransY;
        } else {
            double cx = hasFollowTouch ? followX : d->lastX;
            double cy = hasFollowTouch ? followY : d->lastY;
            double sx = cx - d->panStartX, sy = cy - d->panStartY;
            double c = MSBDSmoothAdvance(d->caught, sx, sy, d->beforeX, d->beforeY, ended);
            if (isfinite(sx) && isfinite(sy) && isfinite(c)) {
                d->caught = c;
                d->lastX = cx;
                d->lastY = cy;
                d->lastOutX = sx + d->beforeX * c;
                d->lastOutY = sy + d->beforeY * c;
            }
            if (ended) d->active = 0;
            if (outDx) *outDx = d->lastOutX;
            if (outDy) *outDy = d->lastOutY;
            return;
        }
    }
    if (d->handed) {
        double hx = rawTransX + d->handOffX, hy = rawTransY + d->handOffY;
        if (ended) d->handed = 0;
        if (outDx) *outDx = hx;
        if (outDy) *outDy = hy;
        return;
    }
    if (outDx) *outDx = rawTransX;
    if (outDy) *outDy = rawTransY;
}

static inline void MSBDSmoothLiftPoint(double curX, double curY, double liftX, double liftY, double beforeX, double beforeY,
                                       double *caughtIo, bool ended, double *outX, double *outY) {
    double prev = caughtIo ? *caughtIo : 0.0;
    double dist = hypot(beforeX, beforeY);
    if (!isfinite(dist) || dist >= MSBD_SMOOTH_FLICK_LIMIT) {
        if (outX) *outX = curX;
        if (outY) *outY = curY;
        return;
    }
    double c = MSBDSmoothAdvance(prev, curX - liftX, curY - liftY, beforeX, beforeY, ended);
    if (caughtIo) *caughtIo = c;
    if (outX) *outX = curX + beforeX * c;
    if (outY) *outY = curY + beforeY * c;
}

// Smoothly eases a desktop icon drag's visual grab offset from `trueGrab + before` (at lift, caught == 0 -> zero visual jump)
// to `trueGrab` (caught == 1 -> 1:1 tracking from original touch-down), while callers pass the unmodified screen finger/pointer
// coordinate `sp` to hit-testing (Trash, Downloads, Finder windows, Desktop folders, Apps) with zero coordinate offset.
static inline void MSBDSmoothDesktopGrab(double trueGrabX, double trueGrabY, double beforeX, double beforeY,
                                         double sinceX, double sinceY, double *caughtIo, bool ended,
                                         double *outGrabX, double *outGrabY) {
    double prev = caughtIo ? *caughtIo : 0.0;
    double dist = hypot(beforeX, beforeY);
    if (!isfinite(dist) || dist >= MSBD_SMOOTH_FLICK_LIMIT) {
        if (outGrabX) *outGrabX = trueGrabX + beforeX;
        if (outGrabY) *outGrabY = trueGrabY + beforeY;
        return;
    }
    double c = MSBDSmoothAdvance(prev, sinceX, sinceY, beforeX, beforeY, ended);
    if (caughtIo) *caughtIo = c;
    double rem = 1.0 - c;
    if (outGrabX) *outGrabX = trueGrabX + beforeX * rem;
    if (outGrabY) *outGrabY = trueGrabY + beforeY * rem;
}

static inline void MSBDPagesMarkDirty(MSBDPagesSyncState *s) {
    if (s) s->dirty = 1;
}

static inline bool MSBDPagesNeedSync(MSBDPagesSyncState *s, int shown, uint64_t notesGen, uintptr_t scrollId,
                                     uint64_t scrollSubviews, double areaX, double areaY, double areaW, double areaH,
                                     double offX, double offY, double contentW, double contentH) {
    if (!s) return true;
    bool changed = !s->initialized || s->dirty
        || s->lastShown != shown
        || s->lastGen != notesGen
        || s->lastScrollId != scrollId
        || s->lastScrollSubviews != scrollSubviews
        || fabs(s->areaX - areaX) > 0.01 || fabs(s->areaY - areaY) > 0.01
        || fabs(s->areaW - areaW) > 0.01 || fabs(s->areaH - areaH) > 0.01
        || fabs(s->offX - offX) > 0.5 || fabs(s->offY - offY) > 0.5
        || fabs(s->contentW - contentW) > 0.5 || fabs(s->contentH - contentH) > 0.5;
    if (!changed) return false;
    s->initialized = 1;
    s->dirty = 0;
    s->lastShown = shown;
    s->lastGen = notesGen;
    s->lastScrollId = scrollId;
    s->lastScrollSubviews = scrollSubviews;
    s->areaX = areaX; s->areaY = areaY; s->areaW = areaW; s->areaH = areaH;
    s->offX = offX; s->offY = offY;
    s->contentW = contentW; s->contentH = contentH;
    return true;
}

#endif
