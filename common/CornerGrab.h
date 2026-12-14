// CornerGrab.h -- pure C11 rules for "Drag a Corner into a Window" (225 / 225e / 237; the r/jailbreak request): while switched on (Aerial, Zetsu and
// MilkyWay4; never attached on the Stage Manager engine), a full-screen app's bottom-left and bottom-right corner zones belong completely to our
// corner drag (replacing iPadOS's corner swipes for Screenshot and Quick Note and bottom-corner Home swipes there). An inward drag starting in a corner
// zone begins immediately once the finger moves past a small tap threshold (plain taps and outward/downward scrolls stay the app's), tracks 1:1 with a
// live scene picture over the desktop wallpaper, and releases with Stage Manager's measured spring response, damping and throw velocity into the window
// frame (or springs back to full screen).
// Shared by SpringBoard (statusbar/MSBDWindowState.x, section CornerGrab.h) and the Mac test (tools/test-cornergrab.c).
// No Objective-C, no UIKit: compiles cleanly with -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic.
#ifndef MSBD_CORNER_GRAB_H
#define MSBD_CORNER_GRAB_H

#include <math.h>

// The ONE hold switch (Rule B): 0 = the feature is not attached anywhere (the Settings row then does nothing).
#define MSBD_CORNER_GRAB_SHIPPED 1

#define MSBD_CORNER_GRAB_KEY "cornerDragToWindow"   // Settings > Windows & Multitasking > Window Behavior (default off)

// The rule's geometry numbers (points).
#define kMSBDCornerGrabZone    56.0    // the corner zone: this far from the bottom edge and from the side edge
#define kMSBDCornerGrabStart    6.0    // move at least this far from touch-down to begin the drag (smaller jitter stays a plain tap for the app)
#define kMSBDCornerGrabCommit  64.0    // let go after this much effective inward travel: a window; less: back to full screen

// Measured Apple Stage Manager reference curve parameters (iPadOS 18.5, 120 Hz ProMotion presentationLayer fit:
// size release response = 0.426 s / dampingRatio = 0.850; layout settle response = 0.532 s / dampingRatio = 0.845, RMS 0.0472 pt;
// corner radius 18.00 -> 10.00 pt continuous; 120.0 fps median dt = 8.33 ms, 30/30 render-server frames).
#define kMSBDCornerGrabReleaseResponse  0.44   // seconds (mass=1.0 -> stiffness 203.87)
#define kMSBDCornerGrabReleaseDamping   0.85   // dampingRatio (mass=1.0 -> damping 24.28)
#define kMSBDCornerGrabCancelResponse   0.34   // seconds (crisp return to full-screen bezel, stiffness 341.51)
#define kMSBDCornerGrabCancelDamping    0.92   // high dampingRatio so cancel return never overshoots screen edges (damping 34.01)
#define kMSBDCornerGrabThrowProjection  0.055  // seconds of release velocity projected into target frame and commit threshold
#define kMSBDCornerGrabWindowRadius    12.0    // settled window card continuous corner radius (matches kMilkyWayCorner = 12.0 pt of our engine windows: 237 S7)
#define kMSBDCornerGrabShadowOpacity    0.38   // window card drop-shadow peak opacity
#define kMSBDCornerGrabShadowRadius    28.0    // window card drop-shadow blur radius (pt)
#define kMSBDCornerGrabShadowOffsetY   12.0    // window card drop-shadow vertical offset (pt)
#define kMSBDCornerGrabVelocityCap   6000.0    // maximum tracked finger speed per axis (pt/s)
#define kMSBDCornerGrabPauseReset       0.040  // finger stationary >= 40 ms before lift resets throw velocity to 0

enum { kMSBDCornerNone = 0, kMSBDCornerBottomLeft = 1, kMSBDCornerBottomRight = 2 };

// States and what the recognizer does at each step (225e immediate-overtake transition table: no hold timer).
enum { kMSBDGrabIdle = 0, kMSBDGrabPressed = 1, kMSBDGrabGrabbed = 2, kMSBDGrabCommitting = 3 };
enum { kMSBDGrabActNone = 0, kMSBDGrabActFail = 1, kMSBDGrabActShowHint = 2, kMSBDGrabActBegin = 3, kMSBDGrabActMove = 4,
       kMSBDGrabActCommit = 5, kMSBDGrabActSpringBack = 6 };
enum { kMSBDGrabEvDown = 0, kMSBDGrabEvMove = 1, kMSBDGrabEvUp = 2, kMSBDGrabEvCancel = 3, kMSBDGrabEvWindowReady = 4 };

typedef struct { double x, y, w, h; } MSBDGrabRect;

typedef struct {
    int state, corner;
    double downX, downY, downT;   // where and when the finger came down (screen points, seconds)
    double lastX, lastY, lastT;   // last touch sample and timestamp
    double vx, vy;                // smoothed finger velocity (screen points / second)
    double screenW, screenH;
    int hasVel;
} MSBDCornerGrab;

// Which bottom corner zone a point is in (screen points, origin top-left, the screen as it is turned now).
static inline int MSBDCornerGrabZoneAt(double x, double y, double screenW, double screenH) {
    if (!(screenW > 0.0) || !(screenH > 0.0) || !isfinite(x) || !isfinite(y)) return kMSBDCornerNone;
    if (x < 0.0 || y < 0.0 || x > screenW || y > screenH) return kMSBDCornerNone;
    if (y < screenH - kMSBDCornerGrabZone) return kMSBDCornerNone;
    if (x <= kMSBDCornerGrabZone) return kMSBDCornerBottomLeft;
    if (x >= screenW - kMSBDCornerGrabZone) return kMSBDCornerBottomRight;
    return kMSBDCornerNone;
}

// How far the finger has come inward from where it came down (the larger of the two inward moves; outward moves count as none).
static inline double MSBDCornerGrabInward(int corner, double downX, double downY, double x, double y) {
    double up = downY - y;
    double side = corner == kMSBDCornerBottomLeft ? x - downX : corner == kMSBDCornerBottomRight ? downX - x : 0.0;
    double d = up > side ? up : side;
    return d > 0.0 ? d : 0.0;
}

static inline double MSBDCornerGrabClampVel(double v) {
    if (!isfinite(v)) return 0.0;
    return v > kMSBDCornerGrabVelocityCap ? kMSBDCornerGrabVelocityCap : (v < -kMSBDCornerGrabVelocityCap ? -kMSBDCornerGrabVelocityCap : v);
}

// Effective inward travel at finger lift: combines raw inward travel with inward throw velocity once the finger has come at least 20 pt inward,
// so a quick Stage-Manager-style inward flick commits smoothly without requiring a slow 64 pt drag.
static inline double MSBDCornerGrabEffectiveInward(int corner, double downX, double downY, double x, double y, double vx, double vy) {
    double d = MSBDCornerGrabInward(corner, downX, downY, x, y);
    if (d < 20.0 || !isfinite(vx) || !isfinite(vy)) return d;
    double inVx = corner == kMSBDCornerBottomLeft ? vx : (corner == kMSBDCornerBottomRight ? -vx : 0.0);
    double inVy = -vy;
    double inV = inVx > inVy ? inVx : inVy;
    if (inV <= 0.0) return d;
    return d + kMSBDCornerGrabThrowProjection * MSBDCornerGrabClampVel(inV);
}

static inline void MSBDCornerGrabTrackSample(MSBDCornerGrab *g, double x, double y, double t, int isLift) {
    if (!g || !isfinite(x) || !isfinite(y) || !isfinite(t)) return;
    double dt = t - g->lastT;
    double dx = x - g->lastX, dy = y - g->lastY;
    int moved = fabs(dx) > 0.01 || fabs(dy) > 0.01;
    if (isLift && !moved && dt >= kMSBDCornerGrabPauseReset) {
        g->vx = 0.0; g->vy = 0.0; g->hasVel = 0;
    } else if (moved && dt >= 0.001 && dt <= 0.25) {
        double ivx = MSBDCornerGrabClampVel(dx / dt), ivy = MSBDCornerGrabClampVel(dy / dt);
        if (!g->hasVel) { g->vx = ivx; g->vy = ivy; g->hasVel = 1; }
        else { g->vx = 0.65 * ivx + 0.35 * g->vx; g->vy = 0.65 * ivy + 0.35 * g->vy; }
        g->lastT = t;
    } else if (dt > 0.25) {
        g->vx = 0.0; g->vy = 0.0; g->hasVel = 0; g->lastT = t;
    }
    g->lastX = x; g->lastY = y;
}

// Direction gate at drag start (237 S1): once the finger moves >= kMSBDCornerGrabStart (6.0 pt) from touch-down, returns +1 if the move points
// inward into the screen (inward component >= 0.5 * travel: diagonal, straight-up, or sideways-inward), -1 if it points downward or outward (so
// scrolls, virtual game sticks and resting-thumb shifts fail immediately and stay the app's), or 0 while travel < kMSBDCornerGrabStart.
static inline int MSBDCornerGrabInwardStart(int corner, double downX, double downY, double x, double y) {
    if (!isfinite(x) || !isfinite(y) || !isfinite(downX) || !isfinite(downY)) return 0;
    double travel = hypot(x - downX, y - downY);
    if (travel < kMSBDCornerGrabStart) return 0;
    return MSBDCornerGrabInward(corner, downX, downY, x, y) >= 0.5 * travel ? 1 : -1;
}

// One step of the state machine. `eligible` matters only for kMSBDGrabEvDown (SpringBoard's checks: switch on, a full-screen app in front, ...).
static inline int MSBDCornerGrabStep(MSBDCornerGrab *g, int ev, double x, double y, double t, int eligible) {
    if (!g) return kMSBDGrabActNone;
    switch (ev) {
    case kMSBDGrabEvDown: {
        if (g->state != kMSBDGrabIdle) return kMSBDGrabActFail;   // (a second finger while one is down: not ours)
        int c = eligible ? MSBDCornerGrabZoneAt(x, y, g->screenW, g->screenH) : kMSBDCornerNone;
        if (c == kMSBDCornerNone) return kMSBDGrabActFail;
        g->state = kMSBDGrabPressed; g->corner = c;
        g->downX = g->lastX = x; g->downY = g->lastY = y; g->downT = g->lastT = t;
        g->vx = 0.0; g->vy = 0.0; g->hasVel = 0;
        return kMSBDGrabActNone;   // (237 N1: no corner arc flashed on plain taps; the arc appears at kMSBDGrabActBegin)
    }
    case kMSBDGrabEvMove:
        if (g->state == kMSBDGrabPressed) {
            MSBDCornerGrabTrackSample(g, x, y, t, 0);
            int dir = MSBDCornerGrabInwardStart(g->corner, g->downX, g->downY, x, y);
            if (dir > 0) { g->state = kMSBDGrabGrabbed; return kMSBDGrabActBegin; }
            if (dir < 0) { g->state = kMSBDGrabIdle; g->corner = kMSBDCornerNone; return kMSBDGrabActFail; }
            return kMSBDGrabActNone;
        }
        if (g->state == kMSBDGrabGrabbed) { MSBDCornerGrabTrackSample(g, x, y, t, 0); return kMSBDGrabActMove; }
        return kMSBDGrabActNone;
    case kMSBDGrabEvUp:
        if (g->state == kMSBDGrabPressed) { g->state = kMSBDGrabIdle; return kMSBDGrabActFail; }   // (a tap: the app's)
        if (g->state == kMSBDGrabGrabbed) {
            MSBDCornerGrabTrackSample(g, x, y, t, 1);
            if (MSBDCornerGrabEffectiveInward(g->corner, g->downX, g->downY, x, y, g->vx, g->vy) >= kMSBDCornerGrabCommit) {
                g->state = kMSBDGrabCommitting;
                return kMSBDGrabActCommit;
            }
            g->state = kMSBDGrabIdle;
            return kMSBDGrabActSpringBack;
        }
        return kMSBDGrabActNone;
    case kMSBDGrabEvCancel:
        if (g->state == kMSBDGrabPressed) { g->state = kMSBDGrabIdle; return kMSBDGrabActFail; }
        if (g->state == kMSBDGrabGrabbed) { g->state = kMSBDGrabIdle; return kMSBDGrabActSpringBack; }
        return kMSBDGrabActNone;
    case kMSBDGrabEvWindowReady:
        if (g->state == kMSBDGrabCommitting) g->state = kMSBDGrabIdle;
        return kMSBDGrabActNone;
    default:
        return kMSBDGrabActNone;
    }
}

// Inertial throw projection of the release touch point (Stage Manager 55 ms inertial target projection).
static inline void MSBDCornerGrabThrowPoint(double x, double y, double vx, double vy, double *outX, double *outY) {
    double px = isfinite(x) ? x + kMSBDCornerGrabThrowProjection * MSBDCornerGrabClampVel(vx) : 0.0;
    double py = isfinite(y) ? y + kMSBDCornerGrabThrowProjection * MSBDCornerGrabClampVel(vy) : 0.0;
    if (outX) *outX = px;
    if (outY) *outY = py;
}

// Second-order harmonic oscillator spring parameters (mass = 1.0) from Apple's (response, dampingRatio) specification:
// omega_0 = 2 * pi / response; stiffness = omega_0^2; damping = 2 * dampingRatio * omega_0.
static inline double MSBDCornerGrabSpringStiffness(double response) {
    if (!isfinite(response) || response < 0.05) response = kMSBDCornerGrabReleaseResponse;
    double w0 = (2.0 * 3.14159265358979323846) / response;
    return w0 * w0;
}
static inline double MSBDCornerGrabSpringDamping(double response, double dampingRatio) {
    if (!isfinite(response) || response < 0.05) response = kMSBDCornerGrabReleaseResponse;
    if (!isfinite(dampingRatio) || dampingRatio < 0.1) dampingRatio = kMSBDCornerGrabReleaseDamping;
    double w0 = (2.0 * 3.14159265358979323846) / response;
    return 2.0 * dampingRatio * w0;
}

// Continuous corner radius morphing from the display's physical corner radius at full screen (18.0 pt on rounded-screen iPads, 0.0 pt on
// square-bezel iPads) to the engine window card's 12.0 pt continuous corner radius (kMilkyWayCorner: 237 S7).
static inline double MSBDCornerGrabCornerRadius(double displayRadius, double ramp) {
    if (!isfinite(displayRadius) || displayRadius < 0.0) displayRadius = 0.0;
    if (!isfinite(ramp) || ramp <= 0.0) return displayRadius;
    if (ramp >= 1.0) return kMSBDCornerGrabWindowRadius;
    return displayRadius + (kMSBDCornerGrabWindowRadius - displayRadius) * ramp;
}

// The app's picture while the finger drags: the far top corner stays at the screen's top corner, the grabbed corner is where the finger is (less the
// finger's offset from the screen's corner when it came down, so nothing jumps), never smaller than the smallest window, never past the screen.
static inline MSBDGrabRect MSBDCornerGrabLiveRect(int corner, double screenW, double screenH, double downX, double downY, double x, double y,
                                                  double minW, double minH) {
    MSBDGrabRect full = {0.0, 0.0, screenW, screenH};
    if (corner != kMSBDCornerBottomLeft && corner != kMSBDCornerBottomRight) return full;
    if (!isfinite(x) || !isfinite(y) || !isfinite(downX) || !isfinite(downY)) return full;
    double offX = corner == kMSBDCornerBottomRight ? screenW - downX : -downX;   // (finger to the corner, along x)
    double offY = screenH - downY;
    double cx = x + offX, cy = y + offY;   // (where the grabbed corner is now)
    double w = corner == kMSBDCornerBottomRight ? cx : screenW - cx;
    double h = cy;
    if (minW > screenW) minW = screenW;
    if (minH > screenH) minH = screenH;
    if (w > screenW) w = screenW;
    if (h > screenH) h = screenH;
    if (w < minW) w = minW;
    if (h < minH) h = minH;
    MSBDGrabRect r = {corner == kMSBDCornerBottomRight ? 0.0 : screenW - w, 0.0, w, h};
    return r;
}

// The window's frame at the let-go: the live rect moved inside the desktop's area (below the menu bar, kept off a side Dock), at least the smallest
// window, at most the area.
static inline MSBDGrabRect MSBDCornerGrabFinalRect(MSBDGrabRect live, MSBDGrabRect area, double minW, double minH) {
    MSBDGrabRect r = live;
    if (!(area.w > 0.0) || !(area.h > 0.0)) return r;
    if (minW > area.w) minW = area.w;
    if (minH > area.h) minH = area.h;
    if (r.w > area.w) r.w = area.w;
    if (r.h > area.h) r.h = area.h;
    if (r.w < minW) r.w = minW;
    if (r.h < minH) r.h = minH;
    if (r.x < area.x) r.x = area.x;
    if (r.y < area.y) r.y = area.y;
    if (r.x + r.w > area.x + area.w) r.x = area.x + area.w - r.w;
    if (r.y + r.h > area.y + area.h) r.y = area.y + area.h - r.h;
    return r;
}

// The app's picture inside the live rect: one scale (never squeezed), filling the rect, cropped from the side away from the anchored top corner.
static inline double MSBDCornerGrabPictureScale(MSBDGrabRect r, double screenW, double screenH) {
    if (!(screenW > 0.0) || !(screenH > 0.0)) return 1.0;
    double sx = r.w / screenW, sy = r.h / screenH;
    double s = sx > sy ? sx : sy;
    return s > 1.0 ? 1.0 : (s < 0.05 ? 0.05 : s);
}

static inline const char *MSBDCornerGrabCornerName(int corner) {
    return corner == kMSBDCornerBottomLeft ? "bottom-left" : corner == kMSBDCornerBottomRight ? "bottom-right" : "none";
}

// Teardown reset when the feature is switched off or unregistered while Pressed, Grabbed or Committing (225-R5).
static inline void MSBDCornerGrabReset(MSBDCornerGrab *g) {
    if (!g) return;
    g->state = kMSBDGrabIdle;
    g->corner = kMSBDCornerNone;
    g->vx = 0.0; g->vy = 0.0; g->hasVel = 0;
}

// Whether the screen rotated since touchesBegan: captured screenW / screenH (225-R5).
static inline int MSBDCornerGrabScreenRotated(const MSBDCornerGrab *g, double screenW, double screenH) {
    if (!g) return 0;
    return fabs(screenW - g->screenW) > 1.0 || fabs(screenH - g->screenH) > 1.0;
}

// Whether the status-bar host window is visible enough to show the grab hint and overlay (225-R5).
static inline int MSBDCornerGrabHostReady(int hasHost, int hidden, double alpha) {
    return hasHost && !hidden && isfinite(alpha) && alpha > 0.05;
}

// Whether a SpringBoard surface or overlay blocks starting or continuing a corner grab (225-R3 / 225c-F2, F3): touches delivered to a recognizer
// registered with _UISystemGestureManager always arrive with touch.window == _UISystemGestureWindow even when SpringBoard overlays sit on top.
static inline int MSBDCornerGrabBlockedByOverlay(int screenUnlocked, int switcher, int coverSheet, int macSwitcher,
                                                 int controlCenter, int spotlight, int appLibrary, int barMenu, int dockMenu) {
    return !screenUnlocked || switcher || coverSheet || macSwitcher || controlCenter || spotlight || appLibrary || barMenu || dockMenu;
}

// Whether a floating window layer sits in front of full-screen apps (225-R3): full-screen apps sit at windowLevel >= 0.0 while backgrounded windows
// sit at negative levels (kMilkyWayBackLevel -0.5, kNWBackLevel -1.5), so any positive level (> 0.0) is in front of the full-screen app.
static inline int MSBDCornerGrabWindowLayerInFront(double windowLevel) {
    return isfinite(windowLevel) && windowLevel > 0.0;
}

// Whether the corner-drag commit still owns the same front full-screen app (225-R4 / 225c-F4: DMFrontApp, never DMActiveApp which prefers floating windows).
static inline int MSBDCornerGrabCanCommit(int hasBundle, int hasHost, int sameFrontApp, int fullScreenInFront) {
    return hasBundle && hasHost && sameFrontApp && fullScreenInFront;
}

// Whether the engine's opened window is ready under the corner-drag overlay (225-R1 / 225c-F1): Zetsu's window IS a UIWindow (so view.window is
// always nil and readiness is kZetsuAdoptedKey), whereas Aerial's and MilkyWay4's stages are UIViews mounted inside a host UIWindow.
static inline int MSBDCornerGrabStageReady(double elapsed, int present, int hidden, double alpha, int minimized,
                                           int isWindowSubclass, int zetsuAdopted, int hasHostWindow) {
    if (!(elapsed > 0.45) || !present || hidden || !(alpha > 0.9) || minimized) return 0;
    return isWindowSubclass ? (zetsuAdopted != 0) : (hasHostWindow != 0);
}

// Corner-radius and shadow ramp [0..1] as the dragged box shrinks in width or height (a straight-up C7c drag keeps full width: 231 polish).
static inline double MSBDCornerGrabChromeRamp(double screenW, double screenH, double boxW, double boxH) {
    double dw = screenW - boxW, dh = screenH - boxH;
    double d = dw > dh ? dw : dh;
    if (!isfinite(d) || d <= 0.0) return 0.0;
    double k = d / 60.0;
    return k > 1.0 ? 1.0 : k;
}

// Where the recognizer goes (225 round 2, 225a1-F1): UIKit asks only the recognizers on the system gestures window's UISystemGestureView for a touch
// on a full-screen app (the touch has no view, its window is _UISystemGestureWindow); a recognizer on the window object itself never sees it.
static inline int MSBDCornerGrabIsHostClass(const char *className) {
    if (!className) return 0;
    const char *want = "UISystemGestureView";
    for (int i = 0; ; i++) {
        if (className[i] != want[i]) return 0;
        if (!want[i]) return 1;
    }
}

// Whether our recognizer should be registered with _UISystemGestureManager at all (225e ADD 3): NEVER on the Stage Manager engine (Apple's resize
// handle and Apple's corner swipes stay 100% stock there), never when switched off or held, and never when windowing is off. During the first seconds
// after SpringBoard starts (!engineSettled), a non-Stage-Manager setup attaches so it is ready as soon as the third-party engine finishes loading.
static inline int MSBDCornerGrabShouldAttach(int switchOn, int shipped, int windowingOn, int smEngine, int smPicked,
                                             int activeThirdPartyEngine, int engineSettled) {
    if (!switchOn || !shipped || !windowingOn || smEngine || smPicked) return 0;
    return activeThirdPartyEngine || !engineSettled;
}

// Which other recognizers on the system gestures view must wait for ours to fail while ours is active (225e): iPadOS's corner swipes (Screenshot,
// Quick Note) and Home-indicator gestures must not fire from inside the bottom corner zones while our switch is on; outside the zones (e.g. the Home
// bar's middle) ours fails immediately on touchesBegan:, so everything works as stock. Never require self, pointer-hover recognizers, non-direct
// (Pencil / indirect-only) recognizers, or __UISystemGestureManager's own _internalGestures bookkeepers.
static inline int MSBDCornerGrabMustFailBefore(int activeOnEngine, int isSelf, int sameHostView, int isHover,
                                               int takesDirectTouch, int isInternalManagerGesture) {
    return activeOnEngine && !isSelf && sameHostView && !isHover && takesDirectTouch && !isInternalManagerGesture;
}

// Direct corner-swipe refusal rule for SBCornerFingerPanGestureRecognizer -_shouldBegin (237 B2): iPadOS routes edge/corner swipes through
// __UISystemGestureManager's _externalEdgeSwipeGestures path, so UIKit failure requirements alone do not bind them. While our corner drag is active
// on a non-Stage-Manager engine and either our grab state is active (Pressed, Grabbed or Committing) or the corner swipe began in an eligible
// full-screen app's corner zone, SpringBoard's finger corner swipes (Screenshot and Quick Note) must not begin. Never blocks when switched off,
// on Stage Manager, or outside an eligible full-screen app's corners.
static inline int MSBDCornerGrabShouldBlockCornerSwipe(int activeOnEngine, int grabState, int cornerEligible) {
    return activeOnEngine && (grabState != kMSBDGrabIdle || cornerEligible != 0);
}

// Split View / Slide Over / Center Window guards (237 S2):
// 1. The front app's scene view in screen coordinates must cover the full screen (within 4 pt tolerance), rejecting Split View panes, Slide Over as
//    front app, and modal Center Windows.
static inline int MSBDCornerGrabSceneCoversScreen(double rx, double ry, double rw, double rh, double screenW, double screenH) {
    if (!(screenW > 0.0) || !(screenH > 0.0) || !isfinite(rx) || !isfinite(ry) || !isfinite(rw) || !isfinite(rh)) return 0;
    return fabs(rx) <= 4.0 && fabs(ry) <= 4.0 && fabs(rw - screenW) <= 4.0 && fabs(rh - screenH) <= 4.0;
}

// 2. Any other visible partial-screen app scene (such as a Slide Over card floating ~16-24 pt inside the screen edge) that is on screen by at least
//    80 x 80 pt (ignoring stashed off-screen Slide Over tongues) and overlaps the grabbed corner zone (+ 36 pt bezel margin) blocks grabbing there.
static inline int MSBDCornerGrabCornerCoveredByOtherScene(int corner, double screenW, double screenH,
                                                          double ox, double oy, double ow, double oh) {
    if ((corner != kMSBDCornerBottomLeft && corner != kMSBDCornerBottomRight)
        || !(screenW > 0.0) || !(screenH > 0.0) || !(ow > 0.0) || !(oh > 0.0)
        || !isfinite(ox) || !isfinite(oy) || !isfinite(ow) || !isfinite(oh)) return 0;
    if (MSBDCornerGrabSceneCoversScreen(ox, oy, ow, oh, screenW, screenH)) return 0;
    double ix0 = ox > 0.0 ? ox : 0.0, iy0 = oy > 0.0 ? oy : 0.0;
    double ix1 = (ox + ow) < screenW ? (ox + ow) : screenW, iy1 = (oy + oh) < screenH ? (oy + oh) : screenH;
    if (ix1 - ix0 < 80.0 || iy1 - iy0 < 80.0) return 0;
    const double pad = 36.0;
    double zx0 = (corner == kMSBDCornerBottomLeft ? 0.0 : screenW - kMSBDCornerGrabZone) - pad;
    double zx1 = (corner == kMSBDCornerBottomLeft ? kMSBDCornerGrabZone : screenW) + pad;
    double zy0 = (screenH - kMSBDCornerGrabZone) - pad, zy1 = screenH + pad;
    return (ox + ow) > zx0 && ox < zx1 && (oy + oh) > zy0 && oy < zy1;
}

#endif
