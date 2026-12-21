// KeyboardPillRule.h -- the Keyboard Button in Status Bar's rules, plain C, no UIKit: SpringBoard's pill move
// (statusbar/MSBDWindowCore.x DMPlaceKeyboardPillIn), MacAppBridge's pill context-menu arbiter (appbridge/AppBridge.x),
// the Settings row (common/OwnPageRows.h, common/OwnPageState.h, MSBRootListController.m), the pref read
// (statusbar/MSBDCoreInit.x) and the Mac test tools/test-kbpill.sh all ask these.
//  - where it is offered and runs: iPadOS 15 only. iPadOS 15 draws the hardware keyboard's small pill (keyboard and microphone) in
//    SpringBoard's hosted keyboard window, the window DMPlaceKeyboardPillIn scales and moves into the status bar. iPadOS 16 and later draw
//    the input bar differently (and the window engines' own keyboard windows already carry it, DMFixKeyboardOrientation): their placement
//    is not proven yet, so the move stays off there and the switch is left out there too (never a switch that does nothing).
//  - the stored switch as SpringBoard reads it: on unless switched off where it is offered; off on the other iPadOS versions, whatever an
//    earlier build stored.
//  - horizontal placement in the status bar: measured from the real visible ink bounds of the stock iPadOS 15 pill relative to its stock
//    centre (W - 67, H - 38): keyboard glyph [-42.5, -15.5] (centre -29.0), microphone glyph [+12.0, +25.0] (centre +18.5). At scale
//    0.52 * k, the moved microphone's right ink sits one normal bar gap (8.0 * k) left of the leftmost visible right-side status bar item,
//    and only moves when the moved keyboard glyph's left ink clears the left menu titles by at least 8.0 * k.
//  - context menu handoff when the moved keyboard button is tapped: SpringBoard publishes the moved keyboard glyph's bottom-of-bar anchor
//    in screen coordinates (kMSBDKeyboardPillPosNotify), and MacAppBridge places UIRemoteKeyboardWindow's context menu directly below that
//    button while publishing open state + PID (kMSBDKeyboardPillMenuNotify) so SpringBoard temporarily snaps the hosted keyboard window to
//    1.0x unmasked (with only the stock bottom-right pill capsule masked out by an even-odd hole).
#ifndef MSBD_KEYBOARD_PILL_RULE_H
#define MSBD_KEYBOARD_PILL_RULE_H
#include <stdbool.h>
#include <stdint.h>
#include <math.h>

#define MSBD_KEYBOARD_PILL_RULE_V2 1
#define kMSBDKeyboardPillPosNotify  "com.besiktasliseba.macstatusbar.kbpillpos"
#define kMSBDKeyboardPillMenuNotify "com.besiktasliseba.macstatusbar.kbpillmenu"

#define kMSBDKeyboardPillScale       0.52
#define kMSBDKeyboardPillBarGap      8.0
#define kMSBDKeyboardPillLeftInkDX  (-42.5)
#define kMSBDKeyboardPillRightInkDX  25.0
#define kMSBDKeyboardPillKeyCenterDX (-29.0)
#define kMSBDKeyboardPillMicCenterDX 18.5

static inline bool MSBDKeyboardPillOS(long major) { return major == 15; }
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
#endif
