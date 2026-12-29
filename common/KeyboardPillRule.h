// KeyboardPillRule.h -- the Keyboard Button in Status Bar's rules, plain C, no UIKit: SpringBoard's 15 pill move
// (statusbar/MSBDWindowCore.x DMPlaceKeyboardPillIn), SpringBoard's 16-18 status-bar keyboard and dictation buttons
// (statusbar/MSBDBarLayout.x, statusbar/MSBDAppMenusHost.x), MacAppBridge's 15 context-menu arbiter and 16-18 assistant-bar
// bridge (appbridge/AppBridge.x), the Settings row (common/OwnPageRows.h, common/OwnPageState.h, MSBRootListController.m),
// the pref read (statusbar/MSBDCoreInit.x) and the Mac test tools/test-kbpill.sh all ask these.
//  - where it is offered and runs: iPadOS 15-18 (MSBDKeyboardPillOS).
//    * iPadOS 15 (MSBDKeyboardPillWindowMoveOS): SpringBoard scales and moves the hosted keyboard window's small pill into the status bar,
//      and MacAppBridge places UIRemoteKeyboardWindow's context menu below the moved button.
//    * iPadOS 16-18 (MSBDKeyboardPillAppBridgeOS): TUISystemInputAssistantView lives inside each client app's UITextEffectsWindow
//      (Stage Manager windows) or UIRemoteKeyboardWindow (Full Screen).
//      MacAppBridge suppresses only layer.opacity (never frame, bounds, constraints, hidden, or alpha, preserving UICollectionView
//      candidate bar layout) with hit-test passthrough while candidates are inactive, and SpringBoard draws native status-bar Keyboard
//      and Dictation buttons that present the app's live UIMenu items or trigger dictation over MSBDABChanKeyboardPill.
//  - the stored switch as SpringBoard reads it: on unless switched off across iPadOS 15-18; off outside 15-18.
#ifndef MSBD_KEYBOARD_PILL_RULE_H
#define MSBD_KEYBOARD_PILL_RULE_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <math.h>
#include <errno.h>

#define MSBD_KEYBOARD_PILL_RULE_V2 1
#define MSBD_KEYBOARD_PILL_RULE_V3 1
#define MSBD_KEYBOARD_PILL_PLACE_RULE 1
#define kMSBDKeyboardPillPosNotify     "com.besiktasliseba.macstatusbar.kbpillpos"
#define kMSBDKeyboardPillMenuNotify    "com.besiktasliseba.macstatusbar.kbpillmenu"
#define kMSBDKeyboardPillSwitchNotify  "com.besiktasliseba.macstatusbar.kbpillon"
#define kMSBDKeyboardPill16StateNotify "com.besiktasliseba.macstatusbar.kbpill16"

#define kMSBDKeyboardPillScale       0.52
#define kMSBDKeyboardPillBarGap      8.0
#define kMSBDKeyboardPillLeftInkDX  (-42.5)
#define kMSBDKeyboardPillRightInkDX  25.0
#define kMSBDKeyboardPillKeyCenterDX (-29.0)
#define kMSBDKeyboardPillMicCenterDX 18.5

static inline bool MSBDKeyboardPillOS(long major) { return major >= 15 && major <= 18; }
static inline bool MSBDKeyboardPillWindowMoveOS(long major) { return major == 15; }
static inline bool MSBDKeyboardPillAppBridgeOS(long major) { return major >= 16 && major <= 18; }
static inline bool MSBDKeyboardPillOn(bool stored, long major) { return MSBDKeyboardPillOS(major) && stored; }

// Returns the moved pill centre's X in screen coordinates, or 0.0 when there is not enough room between leftTitlesEnd and rightNeighbourLeft.
static inline double MSBDKeyboardPillTargetX(double rightNeighbourLeft, double leftTitlesEnd, double k) {
    if (!(rightNeighbourLeft > 100.0) || !(k > 0.0)) return 0.0;
    double scale = kMSBDKeyboardPillScale * k;
    double gap = kMSBDKeyboardPillBarGap * k;
    double targetX = rightNeighbourLeft - gap - kMSBDKeyboardPillRightInkDX * scale;
    double leftInk = targetX + kMSBDKeyboardPillLeftInkDX * scale;
    double minLeft = (leftTitlesEnd > 0.0 ? leftTitlesEnd : 0.0) + gap;
    if (leftInk < minLeft) return 0.0;
    return targetX;
}

// Packs active moved-button anchor (SpringBoard interface orientation 1..4 + quarter-point screen X, Y) into a 64-bit notify state word (0 = inactive).
static inline uint64_t MSBDKeyboardPillPosPack(bool active, long orientation, double screenX, double screenY) {
    if (!active || !isfinite(screenX) || !isfinite(screenY) || screenX < 0.0 || screenY < 0.0) return 0ULL;
    if (screenX > 16000.0 || screenY > 16000.0) return 0ULL;
    uint64_t o = (orientation >= 1 && orientation <= 4) ? (uint64_t)orientation : 1ULL;
    uint64_t qx = (uint64_t)llround(screenX * 4.0);
    uint64_t qy = (uint64_t)llround(screenY * 4.0);
    return (0x4B5ULL << 52) | ((o & 0xFULL) << 48) | ((qx & 0xFFFFULL) << 16) | (qy & 0xFFFFULL);
}

static inline bool MSBDKeyboardPillPosUnpack(uint64_t word, long *outOrientation, double *outScreenX, double *outScreenY) {
    if ((word >> 52) != 0x4B5ULL) return false;
    long o = (long)((word >> 48) & 0xFULL);
    if (o < 1 || o > 4) return false;
    if (outOrientation) *outOrientation = o;
    if (outScreenX) *outScreenX = (double)((word >> 16) & 0xFFFFULL) * 0.25;
    if (outScreenY) *outScreenY = (double)(word & 0xFFFFULL) * 0.25;
    return true;
}

// Maps SpringBoard's moved-button screen anchor into UIRemoteKeyboardWindow's context-menu container bounds.
static inline bool MSBDKeyboardPillMenuAnchor(long sbOrientation, double screenX, double screenY,
                                              double cbX, double cbY, double cbW, double cbH,
                                              double *outAnchorX, double *outAnchorY) {
    if (!(cbW > 100.0) || !(cbH > 100.0) || !isfinite(screenX) || !isfinite(screenY)) return false;
    bool sbLandscape = (sbOrientation == 3 || sbOrientation == 4);
    bool cbLandscape = (cbW > cbH);
    double ax = screenX, ay = screenY;
    if (sbLandscape != cbLandscape) {
        double natW = cbW < cbH ? cbW : cbH, natH = cbW < cbH ? cbH : cbW;
        if (sbOrientation == 3) { ax = natW - screenY; ay = screenX; }
        else if (sbOrientation == 4) { ax = screenY; ay = natH - screenX; }
    }
    if (outAnchorX) *outAnchorX = cbX + ax;
    if (outAnchorY) *outAnchorY = cbY + ay;
    return true;
}

// Packs pill context-menu open state + owning client PID into a 64-bit notify state word (0 = closed).
static inline uint64_t MSBDKeyboardPillMenuPack(bool open, int pid) {
    if (!open || pid <= 0) return 0ULL;
    return (0x4B4DULL << 48) | ((uint64_t)(uint32_t)pid & 0x7FFFFFFFULL);
}

static inline bool MSBDKeyboardPillMenuUnpack(uint64_t word, int *outPid) {
    if ((word >> 48) != 0x4B4DULL) return false;
    int pid = (int)(word & 0x7FFFFFFFULL);
    if (pid <= 0) return false;
    if (outPid) *outPid = pid;
    return true;
}

// Places the pill's dropdown context menu centred under (anchorX, anchorY) within container bounds, returning menu origin and top X anchor fraction.
static inline bool MSBDKeyboardPillMenuPlace(double menuW, double menuH, double anchorX, double anchorY,
                                             double cbX, double cbY, double cbW, double cbH,
                                             double *outMenuX, double *outMenuY, double *outAnchorFracX) {
    if (!(menuW > 1.0) || !(menuH > 1.0) || !(cbW > 100.0) || !(cbH > 100.0)) return false;
    const double margin = 8.0, dropGap = 6.0;
    double mx = anchorX - menuW * 0.5;
    double minX = cbX + margin, maxX = cbX + cbW - margin - menuW;
    if (maxX < minX) mx = cbX + (cbW - menuW) * 0.5;
    else if (mx < minX) mx = minX;
    else if (mx > maxX) mx = maxX;
    double my = anchorY + dropGap;
    double minY = cbY + margin, maxY = cbY + cbH - margin - menuH;
    if (maxY >= minY) {
        if (my < minY) my = minY;
        else if (my > maxY) my = maxY;
    }
    double frac = (anchorX - mx) / menuW;
    if (frac < 0.08) frac = 0.08;
    else if (frac > 0.92) frac = 0.92;
    if (outMenuX) *outMenuX = mx;
    if (outMenuY) *outMenuY = my;
    if (outAnchorFracX) *outAnchorFracX = frac;
    return true;
}

// ---- iPadOS 15: when the moved button leaves the menu bar, and when it comes back (1089) ----
// One look alone decided it, so every short change moved the whole keyboard window to the bottom of the screen and back: a bar flashing above the
// Dock (M1, 15.6.1). Two things change for a moment only: iPadOS opens the small button into a wide bar and takes it back by itself 2.5 to 3.2 s
// later, and an app with keys of its own in that bar (a terminal, an editor) has gaps between two bars; and the menu bar has no room for one look
// while its titles change. So it is decided with a time, a different one each way:
//  - a bar or a keyboard is read: out of the menu bar at once (never drawn small or cut out up there);
//  - only the small button, or nothing, is read: back after 0.5 s; after 5 s while the app whose wide bar it was is still in front (whose: the app that
//    was there when it opened, or 1.5 s long: after Command-Tab the old app's bar is still read with the new app in front, 1096). A bar with an app's
//    own keys above it (69 + 50 pt) is still a bar: a keyboard is taller than 150 pt;
//  - its menu is open at the bottom: it waits until the menu has closed (moved then, the menu would be drawn small and cut out);
//  - no room in the menu bar: it keeps its last place for 0.5 s.
#define kMSBDKeyboardPillBackWait     0.5
#define kMSBDKeyboardPillBackWaitSame 5.0
#define kMSBDKeyboardPillRoomWait     0.5
#define kMSBDKeyboardPillOwnerWait    1.5
#define kMSBDKeyboardPillBarMax       150.0
typedef struct {
    int out;             // 1: a bar or a keyboard sent the button to iPadOS's own place
    double smallSince;   // since when only the small button was read (0: not now)
    uint32_t wideApp;    // the app whose wide bar it was (0: a keyboard's, or nobody's)
    double x;            // the last place there was room for (0: none)
    double goneAt;       // since when there is no room (0: there is)
    uint32_t seenApp;    // who was in front at the last look with a bar
    double seenSince;    // and since when
} MSBDKeyboardPillPlace;

// Whether the button may stand in the menu bar now. h: the bar's or keyboard's height (MSBDKeyboardPillMeasure), app: who is in front.
static inline bool MSBDKeyboardPillInBar(MSBDKeyboardPillPlace *p, double h, bool menuOpen, uint32_t app, double now) {
    if (h >= 1.0) {
        uint32_t who = h < kMSBDKeyboardPillBarMax ? app : 0u;
        if (!p->out || who != p->seenApp) {
            p->seenApp = who;
            p->seenSince = now;
        }
        if (!p->out || now - p->seenSince >= kMSBDKeyboardPillOwnerWait) p->wideApp = who;
        p->out = 1;
        p->smallSince = 0.0;
        return false;
    }
    if (!p->out) return true;
    if (menuOpen) {
        p->smallSince = 0.0;
        return false;
    }
    if (!(p->smallSince > 0.0)) p->smallSince = now;
    double wait = (p->wideApp && p->wideApp == app) ? kMSBDKeyboardPillBackWaitSame : kMSBDKeyboardPillBackWait;
    if (now - p->smallSince < wait) return false;
    p->out = 0;
    return true;
}

// The place in the menu bar. x: what MSBDKeyboardPillTargetX gives in this look (0: no room).
static inline double MSBDKeyboardPillHeldX(MSBDKeyboardPillPlace *p, double x, double now) {
    if (x > 0.0) {
        p->x = x;
        p->goneAt = 0.0;
        return x;
    }
    if (!(p->x > 0.0)) return 0.0;
    if (!(p->goneAt > 0.0)) p->goneAt = now;
    if (now - p->goneAt < kMSBDKeyboardPillRoomWait) return p->x;
    p->x = 0.0;
    p->goneAt = 0.0;
    return 0.0;
}

// ---- iPadOS 16-18 app-side suppression + SpringBoard status-bar buttons (V3) ----

// One app's one window, as both words name it: client PID (24 bits) + scene hash (22 bits). 0 = nobody.
static inline uint64_t MSBDKeyboardPill16Who(int pid, uint32_t sceneHash) {
    return (pid <= 0 || pid > 0xFFFFFF) ? 0ULL : (((uint64_t)sceneHash & 0x3FFFFFULL) << 24) | (uint64_t)pid;
}

// The bar's word: the switch, and for whom the bar shows its button right now (who; 0 = nobody: no room, another app's bar, locked, hidden).
static inline uint64_t MSBDKeyboardPillSwitchPack(bool switchOn, uint64_t who) {
    if (!switchOn) return 0ULL;
    return (0x4B53ULL << 48) | ((who & 0x3FFFFFFFFFFFULL) << 2) | 2ULL | (who ? 1ULL : 0ULL);
}

static inline bool MSBDKeyboardPillSwitchUnpack(uint64_t word, bool *outSwitchOn, uint64_t *outWho) {
    bool ok = ((word >> 48) == 0x4B53ULL) && ((word & 2ULL) != 0ULL);
    if (outSwitchOn) *outSwitchOn = ok;
    if (outWho) *outWho = ok ? (word >> 2) & 0x3FFFFFFFFFFFULL : 0ULL;
    return ok;
}

// The app's side: its own button stays away while the bar shows ours for this very window, and for a moment while it does not (the bar needs
// that long to follow a new app in front; without it the app's own button would flash at every switch). Then it comes back: never none.
// *missing: since when ours has been missing (0: it is shown, or this window has nothing to report).
#define kMSBDKeyboardPill16GiveBackWait 0.5
static inline bool MSBDKeyboardPill16OursOrSoon(bool report, bool shownForUs, double now, double *missing) {
    if (!report || shownForUs) { *missing = 0.0; return report; }
    if (!(*missing > 0.0)) *missing = now;
    return now - *missing < kMSBDKeyboardPill16GiveBackWait;
}

// Nonzero 22-bit FNV-1a hash of a scene identifier (0 when null/empty) so multi-window apps route actions to the exact typing scene.
static inline uint32_t MSBDKeyboardPill16SceneHash(const char *ident) {
    if (!ident || !*ident) return 0u;
    uint32_t h = 2166136261u;
    for (const char *p = ident; *p; p++) {
        h ^= (uint8_t)*p;
        h *= 16777619u;
    }
    h = (h ^ (h >> 22)) & 0x3FFFFFu;
    return h ? h : 1u;
}

// Packs active 16-18 assistant-bar state (24-bit client PID, 22-bit scene hash, hasMic, dictating) into a 64-bit notify word (0 = inactive).
static inline uint64_t MSBDKeyboardPill16Pack(bool active, int pid, uint32_t sceneHash, bool hasMic, bool dictating) {
    if (!active || pid <= 0 || pid > 0xFFFFFF) return 0ULL;
    uint64_t flags = (hasMic ? 1ULL : 0ULL) | (dictating ? 2ULL : 0ULL);
    return (0x4B36ULL << 48) | (flags << 46) | (((uint64_t)sceneHash & 0x3FFFFFULL) << 24) | ((uint64_t)(uint32_t)pid & 0xFFFFFFULL);
}

static inline bool MSBDKeyboardPill16Unpack(uint64_t word, int *outPid, uint32_t *outSceneHash, bool *outHasMic, bool *outDictating) {
    if ((word >> 48) != 0x4B36ULL) return false;
    int pid = (int)(word & 0xFFFFFFULL);
    if (pid <= 0) return false;
    if (outPid) *outPid = pid;
    if (outSceneHash) *outSceneHash = (uint32_t)((word >> 24) & 0x3FFFFFULL);
    if (outHasMic) *outHasMic = ((word >> 46) & 1ULL) != 0ULL;
    if (outDictating) *outDictating = ((word >> 46) & 2ULL) != 0ULL;
    return true;
}

// Whether MacAppBridge reports an active movable keyboard button to SpringBoard (stays true during Pinyin candidate selection or cramped
// menu titles so the status-bar state never oscillates).
static inline bool MSBDKeyboardPill16ShouldReport(long osMajor, bool switchOn, bool sceneActiveForeground,
                                                  bool hasAssistantBar, bool isMinimized, bool fullSoftwareKeyboardShown) {
    return MSBDKeyboardPillAppBridgeOS(osMajor) && switchOn && sceneActiveForeground
        && hasAssistantBar && isMinimized && !fullSoftwareKeyboardShown;
}

// Whether MacAppBridge visually suppresses the bottom assistant bar via layer.opacity = 0 (un-fades when the bar does not show ours for this
// window or when Pinyin / CJK candidate UI has live candidates to show and tap).
static inline bool MSBDKeyboardPill16ShouldSuppress(bool report, bool oursOrSoon, bool candidateUIActive) {
    return report && oursOrSoon && !candidateUIActive;
}

// Places the 16-18 status-bar keyboard icon (and optional microphone icon) with 8.0 * k gaps left of rightNeighbourLeft,
// returning false when rightNeighbourLeft is unplaced (<= 100) or kbX would not clear leftTitlesEnd by at least 8.0 * k.
static inline bool MSBDKeyboardPill16BarLayout(double rightNeighbourLeft, double leftTitlesEnd, double k,
                                               double kbW, double micW, bool hasMic,
                                               double *outKbX, double *outMicX) {
    if (!(rightNeighbourLeft > 100.0) || !(k > 0.0) || !(kbW > 0.0) || (hasMic && !(micW > 0.0))) return false;
    double gap = kMSBDKeyboardPillBarGap * k;
    double micX = rightNeighbourLeft - gap - (hasMic ? micW : 0.0);
    double kbX = hasMic ? (micX - gap - kbW) : (rightNeighbourLeft - gap - kbW);
    double minLeft = (leftTitlesEnd > 0.0 ? leftTitlesEnd : 0.0) + gap;
    if (kbX < minLeft) return false;
    if (outKbX) *outKbX = kbX;
    if (outMicX) *outMicX = hasMic ? micX : 0.0;
    return true;
}

// Places the 16-18 buttons one gap left of the status icons' start (iconsLeft: the leftmost icon the bar's layout placed, in the bar's
// leading coordinates, so right-to-left is the same sum mirrored by the caller), wherever anything else in the bar is:
//  - a drawn view (viewLo[i]..viewHi[i]) moves them left of it only when it reaches into the place they would take, from one gap before
//    the keyboard icon up to their right neighbour (a companion item right before the icons). A view anywhere else changes nothing. They
//    used to go left of the leftmost live view in the bar's right part, drawn or not: iPadOS 17 and 18 keep three small views in the status
//    bar that only measure the screen's brightness (its two ends and its middle), so the buttons sat at the bar's middle, far from the icons;
//  - a multitasking-dots zone [notchLo[i], notchHi[i]] their touch cluster would overlap moves them to its other side, so they never land in
//    iPadOS's dots touch zone in a narrow Full Screen bar (768 pt portrait);
//  - false when the icons' start is unplaced (<= 100) or the keyboard icon would not clear leftTitlesEnd by one gap.
#define kMSBDKeyboardPill16MaxViews 24
static inline bool MSBDKeyboardPill16BarLayoutClear(double iconsLeft, double leftTitlesEnd, double k,
                                                    double kbW, double micW, bool hasMic,
                                                    int notchCount, const double *notchLo, const double *notchHi,
                                                    int viewCount, const double *viewLo, const double *viewHi,
                                                    double *outKbX, double *outMicX) {
    double curRight = iconsLeft;
    double gap = kMSBDKeyboardPillBarGap * k;
    int notches = (notchCount > 0 && notchLo && notchHi) ? (notchCount > 4 ? 4 : notchCount) : 0;
    int views = (viewCount > 0 && viewLo && viewHi) ? (viewCount > kMSBDKeyboardPill16MaxViews ? kMSBDKeyboardPill16MaxViews : viewCount) : 0;
    for (int pass = 0; pass <= notches + views; pass++) {
        double kbX = 0.0, micX = 0.0;
        if (!MSBDKeyboardPill16BarLayout(curRight, leftTitlesEnd, k, kbW, micW, hasMic, &kbX, &micX)) return false;
        double next = curRight;
        for (int i = 0; i < views; i++) {
            if (viewLo[i] < viewHi[i] && viewLo[i] < curRight && viewHi[i] > kbX - gap && viewLo[i] < next) next = viewLo[i];
        }
        if (next < curRight) { curRight = next; continue; }
        double clusterLeft = kbX - 4.0 * k;
        double clusterRight = (hasMic ? (micX + micW) : (kbX + kbW)) + 4.0 * k;
        bool hit = false;
        for (int i = notches - 1; i >= 0; i--) {
            if (notchLo[i] < notchHi[i] && clusterLeft < notchHi[i] && clusterRight > notchLo[i]) {
                double nextRight = notchLo[i] - 4.0 * k + gap;
                if (nextRight >= curRight - 0.05) return false;
                curRight = nextRight;
                hit = true;
                break;
            }
        }
        if (!hit) {
            if (outKbX) *outKbX = kbX;
            if (outMicX) *outMicX = micX;
            return true;
        }
    }
    return false;
}

// The same with the dots zones alone (no other view in the buttons' place).
static inline bool MSBDKeyboardPill16BarLayoutNotched(double rightNeighbourLeft, double leftTitlesEnd, double k,
                                                      double kbW, double micW, bool hasMic,
                                                      int notchCount, const double *notchLo, const double *notchHi,
                                                      double *outKbX, double *outMicX) {
    return MSBDKeyboardPill16BarLayoutClear(rightNeighbourLeft, leftTitlesEnd, k, kbW, micW, hasMic,
                                            notchCount, notchLo, notchHi, 0, NULL, NULL, outKbX, outMicX);
}

enum {
    MSBDKeyboardPillActAskMenu     = 1,
    MSBDKeyboardPillActPerformLeaf = 2,
    MSBDKeyboardPillActTapMic      = 3,
};
static inline uint64_t MSBDKeyboardPillActWord(int kind, uint32_t arg) {
    return (((uint64_t)(kind & 0xFF)) << 32) | (uint64_t)arg;
}
static inline int MSBDKeyboardPillActKind(uint64_t word) { return (int)((word >> 32) & 0xFF); }
static inline uint32_t MSBDKeyboardPillActArg(uint64_t word) { return (uint32_t)(word & 0xFFFFFFFFULL); }
#endif
