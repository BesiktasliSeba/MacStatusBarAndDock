// ShowResizeHandlesRule.h -- pure C11 rules for Settings > Windows & Multitasking > Resize Handles > Show Resize Handles (1.8.9.5).
// Choices: Always ("always", default), Front Window Only ("front"), Never ("never").
// Core rule: hiding a window's resize handle hides ONLY the visual mark (our diagonal corner grip, or Stage Manager's own corner grabber arc
// when Resize Handles = Stage Manager), NEVER the corner touch box or hit-test region (DMA5GripBox, _handleBL/_handleBR, DMZetsuGripBox,
// MilkyWay4's sizeChanger, DMNativeWindow's _gripL/_gripR, Stage Manager's SBFluidSwitcherItemContainer resize corners, or ResizeFact.h's takers).
#pragma once
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>

#define MSBD_SHOW_RESIZE_HANDLES_KEY "showResizeHandles"
#define MSBD_SHOW_HANDLES_ALWAYS_TEXT "always"
#define MSBD_SHOW_HANDLES_FRONT_TEXT  "front"
#define MSBD_SHOW_HANDLES_NEVER_TEXT  "never"

typedef enum {
    kMSBDShowHandlesAlways = 0,
    kMSBDShowHandlesFrontOnly = 1,
    kMSBDShowHandlesNever = 2,
} MSBDShowHandlesMode;

// Stored preference text -> mode. Unset, empty, "always" or any unrecognised value falls back to Always (the default).
static inline MSBDShowHandlesMode MSBDShowHandlesModeFromText(const char *s) {
    if (!s || !*s) return kMSBDShowHandlesAlways;
    if (!strcmp(s, MSBD_SHOW_HANDLES_FRONT_TEXT)) return kMSBDShowHandlesFrontOnly;
    if (!strcmp(s, MSBD_SHOW_HANDLES_NEVER_TEXT)) return kMSBDShowHandlesNever;
    return kMSBDShowHandlesAlways;
}

static inline const char *MSBDShowHandlesModeText(MSBDShowHandlesMode m) {
    switch (m) {
        case kMSBDShowHandlesFrontOnly: return MSBD_SHOW_HANDLES_FRONT_TEXT;
        case kMSBDShowHandlesNever:     return MSBD_SHOW_HANDLES_NEVER_TEXT;
        case kMSBDShowHandlesAlways:
        default:                        return MSBD_SHOW_HANDLES_ALWAYS_TEXT;
    }
}

// Without a working window engine, the Settings row is left out (OwnPageRows.h MSBDNoEngineKeepsRow) and built-in windows keep Always.
static inline MSBDShowHandlesMode MSBDShowHandlesEffectiveMode(MSBDShowHandlesMode stored, bool engineWorks) {
    if (!engineWorks) return kMSBDShowHandlesAlways;
    if (stored != kMSBDShowHandlesFrontOnly && stored != kMSBDShowHandlesNever) return kMSBDShowHandlesAlways;
    return stored;
}

// Whether the 0.2 s watcher needs to run the handle-visibility pass (zero work at rest when Always and clean).
static inline bool MSBDShowHandlesTickNeeded(MSBDShowHandlesMode effectiveMode, bool dirty) {
    return effectiveMode != kMSBDShowHandlesAlways || dirty;
}

// Whether a window's decorative handle mark is visible.
// - handleLive: the engine's own underlying resize corner is live (not hidden by a locked window or mid-trim).
// - windowShownOnDesktop: the window is on screen on its desktop (not minimized, closing, flying in, away on another desktop, scaled in the
//   App Switcher, or in full screen).
// - isFrontOnItsDesktop: the window is the key/front window on that desktop.
static inline bool MSBDShowHandlesMarkVisible(MSBDShowHandlesMode effectiveMode, bool handleLive, bool windowShownOnDesktop, bool isFrontOnItsDesktop) {
    if (!handleLive || !windowShownOnDesktop) return false;
    switch (effectiveMode) {
        case kMSBDShowHandlesAlways:    return true;
        case kMSBDShowHandlesFrontOnly: return isFrontOnItsDesktop;
        case kMSBDShowHandlesNever:     return false;
        default:                        return true;
    }
}

// Whether the corner touch box itself (DMA5GripBox, DMZetsuGripBox, sizeChanger, _gripL/_gripR) is hidden: depends ONLY on handleLive,
// never on Show Resize Handles, so corner resizing by finger or pointer keeps working identically when handles are hidden.
static inline bool MSBDShowHandlesTouchBoxHidden(bool handleLive) {
    return !handleLive;
}

// Stage Manager's own SBAppResizeGrabberView helpers (when Resize Handles = Stage Manager):
// 1. Only Apple's own -setAlpha: calls (ownAlphaDepth == 0) update kSMGrabberAppleAlphaKey.
static inline bool MSBDGrabberShouldRecordAppleAlpha(int ownAlphaDepth) {
    return ownAlphaDepth == 0;
}

// 2. Alpha passed to %orig in -[SBAppResizeGrabberView setAlpha:]: 0 when Stage Manager is our engine and either our Mac handles are picked
//    (!smAppleHandles) or Show Resize Handles hides this card's handles (!cardAllowsHandles).
static inline double MSBDGrabberSetAlphaPassThrough(bool smEngine, bool smAppleHandles, bool cardAllowsHandles, double requestedAlpha) {
    if (smEngine && (!smAppleHandles || !cardAllowsHandles)) return 0.0;
    return requestedAlpha;
}

// 3. Reconciling an existing SBAppResizeGrabberView on front-window or setting changes without losing Apple's last requested alpha.
typedef enum {
    kMSBDGrabberActNone = 0,
    kMSBDGrabberActHide = 1,
    kMSBDGrabberActRestore = 2,
} MSBDGrabberSyncAction;

static inline MSBDGrabberSyncAction MSBDGrabberSyncDecide(bool smAppleHandles, bool cardAllowsHandles, double currentAlpha,
                                                          bool hasAppleAlpha, double appleAlpha, double *outTargetAlpha) {
    bool allow = smAppleHandles && cardAllowsHandles;
    if (!allow) {
        if (currentAlpha > 0.001) {
            if (outTargetAlpha) *outTargetAlpha = 0.0;
            return kMSBDGrabberActHide;
        }
        return kMSBDGrabberActNone;
    }
    double want = hasAppleAlpha ? appleAlpha : currentAlpha;
    if (fabs(currentAlpha - want) > 0.001) {
        if (outTargetAlpha) *outTargetAlpha = want;
        return kMSBDGrabberActRestore;
    }
    return kMSBDGrabberActNone;
}
