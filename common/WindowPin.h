// WindowPin.h -- Pure-C multi-display, multi-desktop window pin state, z-order partitioning,
// focus separation, and native-layer cutout geometry (1.8.9.2).
// Shared by statusbar/WindowPin.h and tools/test-windowpin.c.
#pragma once
#include <math.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>

#define MSBD_PIN_MAX 16
#define MSBD_PIN_KEY_CAP 160
#define MSBD_PIN_PLIST "/var/jb/var/mobile/Library/Preferences/com.besiktasliseba.macstatusbar.windowpin.plist"
#ifndef MSBD_PIN_HOME_SHIPPED
#define MSBD_PIN_HOME_SHIPPED 1
#endif

typedef struct {
    char key[MSBD_PIN_KEY_CAP];
    unsigned display;   // 0 = built-in screen, >=1 = external display
    int desktopIndex;   // -1 = unbound, >=0 = Mac Switcher desktop index where pinned
    uint64_t order;     // monotonic rank within floating tier (higher = higher z)
} MSBDPinEntry;

typedef struct {
    MSBDPinEntry items[MSBD_PIN_MAX];
    int count;
    uint64_t nextOrder;
} MSBDPinState;

typedef struct {
    double x, y, w, h;
} MSBDPinRect;

static inline void MSBDPinInit(MSBDPinState *s) {
    if (!s) return;
    memset(s, 0, sizeof(*s));
    s->nextOrder = 1;
}

// Eligibility rule: windowed apps and native Mac windows can be pinned;
// full-screen apps, minimized windows, empty Home Screen, and Guided Access cannot.
static inline int MSBDPinCanPin(int isWindowed, int isFullScreen, int isMinimized, int guidedAccessOn) {
    return (isWindowed && !isFullScreen && !isMinimized && !guidedAccessOn) ? 1 : 0;
}

static inline int MSBDPinFindIndex(const MSBDPinState *s, const char *key) {
    if (!s || !key || !key[0]) return -1;
    for (int i = 0; i < s->count; i++) {
        if (strcmp(s->items[i].key, key) == 0) return i;
    }
    return -1;
}

// Returns 0 if not pinned; otherwise returns 1..count rank among all pinned windows (higher = newer/higher z).
static inline int MSBDPinRank(const MSBDPinState *s, const char *key) {
    int idx = MSBDPinFindIndex(s, key);
    if (idx < 0) return 0;
    uint64_t targetOrder = s->items[idx].order;
    int rank = 1;
    for (int i = 0; i < s->count; i++) {
        if (s->items[i].order < targetOrder) rank++;
    }
    return rank;
}

static inline int MSBDPinIsPinned(const MSBDPinState *s, const char *key) {
    return MSBDPinFindIndex(s, key) >= 0 ? 1 : 0;
}

static inline int MSBDPinVisibleOnDesktop(const MSBDPinEntry *e, unsigned display, int activeDesktop) {
    if (!e || !e->key[0]) return 0;
    if (e->display != display) return 0;
    if (e->desktopIndex >= 0 && activeDesktop >= 0 && e->desktopIndex != activeDesktop) return 0;
    return 1;
}

// Whether a pinned window stays over the Home Screen when Home Minimizes Windows runs:
// 1 when pinned-at-Home is shipped and not skipped by the crash guard, and `key` is pinned on `display` and `activeDesktop`.
static inline int MSBDPinKeepsAtHome(const MSBDPinState *s, const char *key, unsigned display, int activeDesktop, int pinHomeSkipped) {
    if (!MSBD_PIN_HOME_SHIPPED || pinHomeSkipped || !s || !key || !key[0]) return 0;
    int idx = MSBDPinFindIndex(s, key);
    if (idx < 0) return 0;
    return MSBDPinVisibleOnDesktop(&s->items[idx], display, activeDesktop);
}

// Bumps an already-pinned window to the top of the floating tier without affecting unpinned windows.
static inline int MSBDPinTouch(MSBDPinState *s, const char *key) {
    int idx = MSBDPinFindIndex(s, key);
    if (idx < 0) return 0;
    s->items[idx].order = ++s->nextOrder;
    return 1;
}

static inline int MSBDPinAdd(MSBDPinState *s, const char *key, unsigned display, int desktopIndex) {
    if (!s || !key || !key[0]) return 0;
    int idx = MSBDPinFindIndex(s, key);
    if (idx >= 0) {
        s->items[idx].display = display;
        s->items[idx].desktopIndex = desktopIndex;
        s->items[idx].order = ++s->nextOrder;
        return 1;
    }
    if (s->count >= MSBD_PIN_MAX) {
        // Evict oldest pinned entry to stay bounded at MSBD_PIN_MAX.
        int oldest = 0;
        for (int i = 1; i < s->count; i++) {
            if (s->items[i].order < s->items[oldest].order) oldest = i;
        }
        for (int i = oldest; i + 1 < s->count; i++) s->items[i] = s->items[i + 1];
        s->count--;
    }
    MSBDPinEntry *e = &s->items[s->count++];
    memset(e, 0, sizeof(*e));
    size_t len = strlen(key);
    if (len >= MSBD_PIN_KEY_CAP) len = MSBD_PIN_KEY_CAP - 1;
    memcpy(e->key, key, len);
    e->key[len] = '\0';
    e->display = display;
    e->desktopIndex = desktopIndex;
    e->order = ++s->nextOrder;
    return 1;
}

static inline int MSBDPinRemove(MSBDPinState *s, const char *key) {
    int idx = MSBDPinFindIndex(s, key);
    if (idx < 0) return 0;
    for (int i = idx; i + 1 < s->count; i++) s->items[i] = s->items[i + 1];
    memset(&s->items[s->count - 1], 0, sizeof(MSBDPinEntry));
    s->count--;
    return 1;
}

// Exact bundle boundary check across all engine key formats ("<bundle>", "<bundle>|<scene>", "stage:<bundle>", "app:<bundle>", "scene:<bundle>:...").
// Never matches prefix-colliding sibling apps (e.g., "com.foo.app" never matches "com.foo.app.pro" or "com.foo.app2") or session native keys.
static inline int MSBDPinKeyMatchesBundle(const char *key, const char *bundle) {
    if (!key || !key[0] || !bundle || !bundle[0]) return 0;
    if (strncmp(key, "native:", 7) == 0) return 0;
    const char *rest = key;
    if (strncmp(rest, "stage:", 6) == 0) rest += 6;
    else if (strncmp(rest, "app:", 4) == 0) rest += 4;
    else if (strncmp(rest, "scene:", 6) == 0) rest += 6;
    size_t blen = strlen(bundle);
    if (strncmp(rest, bundle, blen) != 0) return 0;
    char next = rest[blen];
    return (next == '\0' || next == '|' || next == ':') ? 1 : 0;
}

static inline int MSBDPinRemoveForBundle(MSBDPinState *s, const char *bundle) {
    if (!s || !bundle || !bundle[0]) return 0;
    int removed = 0;
    int dst = 0;
    for (int i = 0; i < s->count; i++) {
        if (MSBDPinKeyMatchesBundle(s->items[i].key, bundle)) {
            removed++;
        } else {
            if (dst != i) s->items[dst] = s->items[i];
            dst++;
        }
    }
    for (int i = dst; i < s->count; i++) memset(&s->items[i], 0, sizeof(MSBDPinEntry));
    s->count = dst;
    return removed;
}

// Legacy substring helper kept only if needed; callers closing a bundle must use MSBDPinRemoveForBundle.
static inline int MSBDPinRemoveMatchingSubstr(MSBDPinState *s, const char *substr) {
    if (!s || !substr || !substr[0]) return 0;
    int removed = 0;
    int dst = 0;
    for (int i = 0; i < s->count; i++) {
        if (strstr(s->items[i].key, substr) != NULL) {
            removed++;
        } else {
            if (dst != i) s->items[dst] = s->items[i];
            dst++;
        }
    }
    for (int i = dst; i < s->count; i++) memset(&s->items[i], 0, sizeof(MSBDPinEntry));
    s->count = dst;
    return removed;
}

// Toggle: if already pinned -> unpins (returns 0); if unpinned and eligible -> pins (returns 1); if ineligible -> returns -1.
static inline int MSBDPinToggle(MSBDPinState *s, const char *key, unsigned display, int desktopIndex,
                                int isWindowed, int isFullScreen, int isMinimized, int guidedAccessOn) {
    if (!s || !key || !key[0]) return -1;
    if (MSBDPinIsPinned(s, key)) {
        MSBDPinRemove(s, key);
        return 0;
    }
    if (!MSBDPinCanPin(isWindowed, isFullScreen, isMinimized, guidedAccessOn)) return -1;
    MSBDPinAdd(s, key, display, desktopIndex);
    return 1;
}

// Lifecycle transitions:
// - Closing, Force Quitting, or entering full-screen (zoom) clears the pin immediately.
// - Minimizing keeps the pin stored so restoring from the Dock restores its pinned state!
static inline int MSBDPinOnLifecycle(MSBDPinState *s, const char *key, int didCloseOrQuit, int didEnterFullScreen, int didMinimize) {
    (void)didMinimize; // Intentionally preserved across minimize/unminimize!
    if (didCloseOrQuit || didEnterFullScreen) {
        return MSBDPinRemove(s, key);
    }
    return 0;
}

// Stage Manager zPosition rule: floating zPosition applies ONLY in application workspace environment (env == 3).
// In App Switcher (env == 2) or Home Screen (env == 1), zPosition resets to 0.0 so cards never float over switcher grid!
static inline int MSBDPinStageManagerPinRank(const MSBDPinState *s, const char *key,
                                             unsigned display, int activeDesktop, int switcherEnv) {
    if (switcherEnv != 3) return 0;
    int idx = MSBDPinFindIndex(s, key);
    if (idx < 0) return 0;
    if (!MSBDPinVisibleOnDesktop(&s->items[idx], display, activeDesktop)) return 0;
    return MSBDPinRank(s, key);
}

static inline double MSBDPinStageManagerZPosition(const MSBDPinState *s, const char *key,
                                                  unsigned display, int activeDesktop, int switcherEnv) {
    (void)s; (void)key; (void)display; (void)activeDesktop; (void)switcherEnv;
    return 0.0;
}

static inline double MSBDPinSafeStagePlaneZ(double maxUnpinnedStageZ, double m34) {
    if (!isfinite(maxUnpinnedStageZ) || fabs(maxUnpinnedStageZ) > 100.0) return 0.0;
    if (m34 < -1e-7 && maxUnpinnedStageZ > 0.0) return 0.0;
    return maxUnpinnedStageZ;
}

// The pinned views of one parent, in ascending pin rank (idx[i]: the i-th one's index among the parent's `count` subviews, -1 when not among them),
// already end its subviews in that order -> 1: nothing to move (1.8.9.4). Asked per parent before any bringSubviewToFront:, so two pinned stages in
// one parent are not swapped on every tick (each one brought up put the other below it, and the next tick brought that one up again).
static inline int MSBDPinTailInOrder(const long *idx, int n, long count) {
    if (n <= 0) return 1;
    if (!idx || count < n) return 0;
    for (int i = 0; i < n; i++) {
        if (idx[i] != count - n + i) return 0;
    }
    return 1;
}

// Partitions an input window list `inKeys[0..n-1]` (ordered back-to-front by user focus/recency, so inKeys[n-1] has keyboard focus)
// into visual z-order `outVisual[0..n-1]` (back-to-front: unpinned in focus order, followed by visible pinned windows sorted by pin order),
// while returning the active keyboard-focused window in `*outFocusedKey` (which remains `inKeys[n-1]`, decoupled from pin tier!).
static inline void MSBDPinPartitionOrder(const MSBDPinState *s,
                                         const char *const *inKeys,
                                         int n,
                                         unsigned display,
                                         int activeDesktop,
                                         const char **outVisual,
                                         const char **outFocusedKey) {
    if (!inKeys || !outVisual || n <= 0) {
        if (outFocusedKey) *outFocusedKey = NULL;
        return;
    }

    const char *pinnedBuf[MSBD_PIN_MAX];
    uint64_t pinnedOrd[MSBD_PIN_MAX];
    int pCount = 0;
    int uCount = 0;

    for (int i = 0; i < n; i++) {
        const char *k = inKeys[i];
        int idx = MSBDPinFindIndex(s, k);
        if (idx >= 0 && MSBDPinVisibleOnDesktop(&s->items[idx], display, activeDesktop) && pCount < MSBD_PIN_MAX) {
            pinnedBuf[pCount] = k;
            pinnedOrd[pCount] = s->items[idx].order;
            pCount++;
        } else {
            outVisual[uCount++] = k;
        }
    }
    // Insertion sort pinnedBuf ascending by order (lowest pinned first, highest pinned on very top)
    for (int i = 1; i < pCount; i++) {
        const char *tk = pinnedBuf[i];
        uint64_t to = pinnedOrd[i];
        int j = i - 1;
        while (j >= 0 && pinnedOrd[j] > to) {
            pinnedBuf[j + 1] = pinnedBuf[j];
            pinnedOrd[j + 1] = pinnedOrd[j];
            j--;
        }
        pinnedBuf[j + 1] = tk;
        pinnedOrd[j + 1] = to;
    }
    for (int i = 0; i < pCount; i++) {
        outVisual[uCount + i] = pinnedBuf[i];
    }
    if (outFocusedKey) *outFocusedKey = inKeys[n - 1];
}

static inline int MSBDPinRectsIntersect(MSBDPinRect a, MSBDPinRect b, MSBDPinRect *outInter) {
    if (a.w <= 0 || a.h <= 0 || b.w <= 0 || b.h <= 0) return 0;
    double x0 = a.x > b.x ? a.x : b.x;
    double y0 = a.y > b.y ? a.y : b.y;
    double x1 = (a.x + a.w) < (b.x + b.w) ? (a.x + a.w) : (b.x + b.w);
    double y1 = (a.y + a.h) < (b.y + b.h) ? (a.y + a.h) : (b.y + b.h);
    if (x1 <= x0 + 0.5 || y1 <= y0 + 0.5) return 0;
    if (outInter) *outInter = (MSBDPinRect){ x0, y0, x1 - x0, y1 - y0 };
    return 1;
}

// Returns 1 if gNativeLayer needs an even-odd cutout mask because at least one unpinned native window overlaps a pinned app window.
static inline int MSBDPinNativeLayerNeedsCutout(const MSBDPinRect *unpinnedNativeRects, int nNative,
                                                const MSBDPinRect *pinnedAppRects, int nPinnedApps) {
    if (!unpinnedNativeRects || !pinnedAppRects || nNative <= 0 || nPinnedApps <= 0) return 0;
    for (int i = 0; i < nNative; i++) {
        for (int j = 0; j < nPinnedApps; j++) {
            if (MSBDPinRectsIntersect(unpinnedNativeRects[i], pinnedAppRects[j], NULL)) return 1;
        }
    }
    return 0;
}

typedef struct {
    int hostLayerTakesKey;             // 1: make w.window (gNativePinnedLayer when pinned, else gNativeLayer) keyWindow so active text input keeps keys
    int keyCatcherTakesFirstResponder; // 1: make gNativeKeys (in gNativeLayer) firstResponder for window shortcuts
} MSBDPinNativeKeyFocus;

// Decides keyWindow / firstResponder ownership when activating or tapping inside native window w (pinned in gNativePinnedLayer or unpinned in gNativeLayer).
// When a UITextField / UITextView inside w is actively editing, w's own host layer MUST stay keyWindow and gNativeKeys must NOT steal firstResponder.
static inline MSBDPinNativeKeyFocus MSBDPinDecideNativeKeyFocus(int typingInWindow, int hasPresentedModal) {
    MSBDPinNativeKeyFocus r = { 0, 0 };
    if (typingInWindow) {
        r.hostLayerTakesKey = 1;
        r.keyCatcherTakesFirstResponder = 0;
    } else {
        r.hostLayerTakesKey = 0;
        r.keyCatcherTakesFirstResponder = hasPresentedModal ? 0 : 1;
    }
    return r;
}
