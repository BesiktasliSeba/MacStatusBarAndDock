// QuitPurge.h -- pure rules for purging user-closed apps from SpringBoard's switcher model and our own window lists across all engines (iPadOS 15-18).
// Minimizing, hiding, going Home, or an OS background termination (jetsam, timeout) is never a user quit and keeps every card intact.
#ifndef MSBD_QUIT_PURGE_H
#define MSBD_QUIT_PURGE_H

#include <stdbool.h>
#include <stdint.h>

typedef struct {
    bool purgeOurLists;          // Mac Switcher records/tiles, Recent Windows Strip live + kept cards, Stage Manager hidden stages
    bool goHomeFirst;            // Foreground non-windowed app on screen: go Home before removing/killing so transitionDidEnd cannot re-add its card
    bool usePerDisplayItemDelete;// Remove each matching SBDisplayItem via -deleteAppLayoutForDisplayItem: (solo cards deleted, shared stages trimmed)
    bool useLegacyBundleDelete;  // Fallback when -deleteAppLayoutForDisplayItem: is absent and no shared multi-item layout holds the app
} MSBDQuitPurgeDecision;

static inline MSBDQuitPurgeDecision MSBDQuitPurgePlan(bool isUserQuit,
                                                      bool hasDeleteForItem,
                                                      bool isForegroundNonWindowed,
                                                      int matchingSoloLayouts,
                                                      int matchingSharedItems) {
    MSBDQuitPurgeDecision d = { false, false, false, false };
    if (!isUserQuit) return d;
    d.purgeOurLists = true;
    d.goHomeFirst = isForegroundNonWindowed;
    if (hasDeleteForItem) {
        d.usePerDisplayItemDelete = (matchingSoloLayouts > 0 || matchingSharedItems > 0);
    } else if (matchingSharedItems <= 0) {
        d.useLegacyBundleDelete = true;
    }
    return d;
}

// Command-Q (HID usage 0x14 = Q) with Command alone: never matches Control-Command-Q (Lock Screen), Shift-Command-Q, Option-Command-Q, or Globe-Command-Q.
#define kMSBDQuitFromAppNote "com.besiktasliseba.macstatusbar.cmdquit"
#define kMSBDQuitYoursState  "com.besiktasliseba.macstatusbar.cmdquit.yours"
#define kMSBDQuitHIDQ 0x14
#define kMSBDQuitModShift   (1ULL << 17)
#define kMSBDQuitModControl (1ULL << 18)
#define kMSBDQuitModOption  (1ULL << 19)
#define kMSBDQuitModCommand (1ULL << 20)
#define kMSBDQuitModGlobe   (1ULL << 23)
#define kMSBDQuitModMask    (kMSBDQuitModShift | kMSBDQuitModControl | kMSBDQuitModOption | kMSBDQuitModCommand | kMSBDQuitModGlobe)

static inline bool MSBDQuitCmdQMatches(long keyCode, const char *charsIgnoreMods, unsigned long long modifierFlags, bool customTakesCmdQ, bool isRecording) {
    if (customTakesCmdQ || isRecording) return false;
    if ((modifierFlags & kMSBDQuitModMask) != kMSBDQuitModCommand) return false;
    if (keyCode == kMSBDQuitHIDQ) return true;
    if (keyCode <= 0 && charsIgnoreMods && (charsIgnoreMods[0] == 'q' || charsIgnoreMods[0] == 'Q') && charsIgnoreMods[1] == '\0') return true;
    return false;
}

// Post-transition re-insertion check: when SpringBoard finishes a layout transition within the active quit window and the closed app is not part of the
// destination layout state, any card SpringBoard's -_addAppLayoutToFront:removeAppLayout: just re-added must be purged on the next main-queue turn.
static inline bool MSBDQuitShouldPurgeAfterTransition(double now, double purgeUntil, bool appInToLayoutState, bool appPresentInRecents) {
    if (purgeUntil <= 0.0 || now >= purgeUntil) return false;
    if (appInToLayoutState || !appPresentInRecents) return false;
    return true;
}

static inline char MSBDQuitLower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }

static inline bool MSBDQuitHasSubstrCI(const char *hay, const char *needle) {
    if (!hay || !needle || !*needle) return false;
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (needle[i] && p[i] && MSBDQuitLower(p[i]) == MSBDQuitLower(needle[i])) i++;
        if (!needle[i]) return true;
    }
    return false;
}

// Virtual machine and remote-desktop clients forward Command-Q to the remote/guest session rather than quitting the host viewer app.
static inline bool MSBDQuitAppKeepsCmdQ(const char *bundleID) {
    if (!bundleID || !*bundleID) return false;
    static const char *const kRemoteAndVMTokens[] = {
        ".virtual", "utmapp", "edovia.screens", "microsoft.rdc", "realvnc",
        "jumpdesktop", "p5sys.jump", "teamviewer", "nomachine", "moonlight",
        "anydesk", "parallels", "steamlink", "citrix", "vmware",
        "chromeremotedesktop", "shadow"
    };
    for (unsigned i = 0; i < sizeof(kRemoteAndVMTokens) / sizeof(kRemoteAndVMTokens[0]); i++) {
        if (MSBDQuitHasSubstrCI(bundleID, kRemoteAndVMTokens[i])) return true;
    }
    return false;
}

// Fail-closed notify state word for kMSBDQuitYoursState:
// Unwritten notifyd state is 0 (when MacStatusBar is disabled or in Stock Status Bar mode), so AppBridge forwards Command-Q
// ONLY when SpringBoard's MacStatusBar listener has published kMSBDQuitStateListening (bit 1) without kMSBDQuitStateCustomYours (bit 0).
#define kMSBDQuitStateCustomYours 1ULL
#define kMSBDQuitStateListening   2ULL

static inline uint64_t MSBDQuitStateWord(bool macBarListening, bool customTakesCmdQ) {
    if (!macBarListening) return 0ULL;
    return kMSBDQuitStateListening | (customTakesCmdQ ? kMSBDQuitStateCustomYours : 0ULL);
}

static inline bool MSBDQuitAppBridgeMayForwardCmdQ(uint64_t stateWord) {
    return stateWord == kMSBDQuitStateListening;
}

#endif
