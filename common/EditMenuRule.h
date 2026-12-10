// EditMenuRule.h -- pure-C rules for the on-demand menu bar Edit menu (statusbar/StatusBar.x, appbridge/AppBridge.x).
// Tested on the Mac by tools/test-editmenu.c (with ASan/UBSan and made-to-fail mutants in tools/test-editmenu.sh).
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

enum {
    kMSBDEditUndo      = 1u << 0,
    kMSBDEditRedo      = 1u << 1,
    kMSBDEditCut       = 1u << 2,
    kMSBDEditCopy      = 1u << 3,
    kMSBDEditPaste     = 1u << 4,
    kMSBDEditSelectAll = 1u << 5,
    kMSBDEditFind      = 1u << 6,
    kMSBDEditAllMask   = 0x7fu
};

// SpringBoard asks on demand with a 24-bit sequence number; the focused app answers with (mask | seq<<8 | pid<<32 | 1<<63).
static inline uint64_t MSBDEditAskWord(uint32_t seq) {
    uint32_t s = seq & 0xffffffu;
    if (!s) s = 1u;
    return (uint64_t)s | (1ULL << 32);
}

static inline uint32_t MSBDEditAskSeq(uint64_t askWord) {
    if (!((askWord >> 32) & 1ULL)) return 0u;
    return (uint32_t)(askWord & 0xffffffu);
}

static inline uint64_t MSBDEditStateWord(uint32_t seq, int pid, uint32_t mask) {
    if (pid <= 0) return 0ULL;
    uint32_t s = seq & 0xffffffu;
    if (!s) s = 1u;
    uint64_t p = (uint64_t)(uint32_t)pid & 0x7fffffffULL;
    return (uint64_t)(mask & kMSBDEditAllMask) | ((uint64_t)s << 8) | (p << 32) | (1ULL << 63);
}

static inline bool MSBDEditStateMatches(uint64_t stateWord, uint32_t wantSeq, int wantPid, uint32_t *maskOut) {
    if (!((stateWord >> 63) & 1ULL) || wantPid <= 0) return false;
    uint32_t s = (uint32_t)((stateWord >> 8) & 0xffffffu);
    int p = (int)((stateWord >> 32) & 0x7fffffffULL);
    if (s != (wantSeq & 0xffffffu) || p != wantPid) return false;
    if (maskOut) *maskOut = (uint32_t)(stateWord & kMSBDEditAllMask);
    return true;
}

typedef struct {
    bool isTextInput;       // first responder conforms to UITextInput
    bool isStandardText;    // UITextField or UITextView (authoritative selection/text/editable flags)
    bool isEditable;        // editable & enabled & visible
    bool isSecure;          // secureTextEntry == YES (password field: Cut and Copy must stay off)
    bool hasSelection;      // non-empty selectedTextRange
    bool hasText;           // non-empty document/field
    bool hasUndoManager;    // responder chain provides an NSUndoManager
    bool umCanUndo;
    bool umCanRedo;
    bool targetUndo;        // responder chain answers undo:
    bool targetRedo;        // responder chain answers redo:
    bool targetCut;         // responder chain answers cut:
    bool targetCopy;        // responder chain answers copy:
    bool targetPaste;       // responder chain answers paste:
    bool targetSelectAll;   // responder chain answers selectAll:
    bool hasFind;           // responder chain answers find:/Cmd+F, searchController, UISearchBar, or UIFindInteraction
} MSBDEditProbes;

static inline uint32_t MSBDEditMaskFromProbes(MSBDEditProbes p) {
    uint32_t m = 0;
    bool canUndo = p.hasUndoManager ? p.umCanUndo : p.targetUndo;
    bool canRedo = p.hasUndoManager ? p.umCanRedo : p.targetRedo;
    bool canCut = false, canCopy = false, canPaste = false, canSelAll = false;
    if (p.isStandardText) {
        canCut = !p.isSecure && p.isEditable && p.hasSelection;
        canCopy = !p.isSecure && p.hasSelection;
        canPaste = p.isEditable;
        canSelAll = p.hasText;
    } else if (p.isTextInput) {
        canCut = !p.isSecure && ((p.isEditable && p.hasSelection) || p.targetCut);
        canCopy = !p.isSecure && (p.hasSelection || p.targetCopy);
        canPaste = p.isEditable || p.targetPaste;
        canSelAll = p.hasText || p.targetSelectAll;
    } else {
        canCut = !p.isSecure && p.targetCut;
        canCopy = !p.isSecure && p.targetCopy;
        canPaste = p.targetPaste;
        canSelAll = p.targetSelectAll;
    }
    if (canUndo) m |= kMSBDEditUndo;
    if (canRedo) m |= kMSBDEditRedo;
    if (canCut) m |= kMSBDEditCut;
    if (canCopy) m |= kMSBDEditCopy;
    if (canPaste) m |= kMSBDEditPaste;
    if (canSelAll) m |= kMSBDEditSelectAll;
    if (p.hasFind) m |= kMSBDEditFind;
    return m;
}

// Effective row enablement in SpringBoard: combines the app's live answer (or non-blocking fallback before a busy app answers) with SpringBoard's
// non-intrusive clipboard check (pb.numberOfItems > 0) and external-bar stuck guard.
static inline uint32_t MSBDEditEffectiveMask(bool answered, uint32_t appMask, bool hasClip, bool barStuck, bool hasBundle) {
    if (barStuck || !hasBundle) return 0u;
    uint32_t m = answered ? (appMask & kMSBDEditAllMask) : kMSBDEditAllMask;
    if (!hasClip) m &= ~kMSBDEditPaste;
    return m;
}

// The rows in the Edit menu's first frame (1.8.9.8, 167). The app is asked as the menu opens and most times answers within the 3.2 ms
// SpringBoard waits; a busy app answers later and its answer puts the open rows right then. Until that answer every row showed enabled: on each
// move onto Edit the rows flashed bright and went dim a frame later (an iPadOS 18.5 iPad Pro, 120 Hz capture, Clock in front). Now that app's own last answer
// (the same app, the same process) stands in until the new one comes; an app never heard from: every row enabled, as before. Returns whether
// *mask holds an answer of the app's (then MSBDEditEffectiveMask takes it as answered).
static inline bool MSBDEditFirstFrame(bool answered, uint32_t answer, bool lastKnown, uint32_t lastAnswer, uint32_t *mask) {
    if (answered) { *mask = answer & kMSBDEditAllMask; return true; }
    if (lastKnown) { *mask = lastAnswer & kMSBDEditAllMask; return true; }
    *mask = 0u;
    return false;
}

// Staged plain-text paste (used when no hardware keyboard is attached or when pasting from SpringBoard's own windows) may insert directly only into an
// editable, non-secure UITextInput; rich pasteboards from other apps skip staging so formatting is preserved through paste:.
static inline bool MSBDEditShouldStagePaste(bool hwKeyboard, bool ourClipboard, bool hasStrings, bool hasRichText) {
    if (!hasStrings) return false;
    if (hwKeyboard && !ourClipboard) return false;
    if (hasRichText && !ourClipboard) return false;
    return true;
}

static inline bool MSBDEditCanInsertStagedText(bool isTextInput, bool isEditable, bool isSecure) {
    return isTextInput && isEditable && !isSecure;
}

static inline char MSBDEditLower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }
static inline bool MSBDEditIsAlpha(char c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'); }

static inline bool MSBDEditHasStandaloneWord(const char *s, const char *word) {
    if (!s || !word || !*word) return false;
    size_t wlen = strlen(word);
    for (const char *p = s; *p; p++) {
        if (p > s && MSBDEditIsAlpha(p[-1])) continue;
        size_t i = 0;
        while (i < wlen && p[i] && MSBDEditLower(p[i]) == MSBDEditLower(word[i])) i++;
        if (i == wlen && !MSBDEditIsAlpha(p[i])) return true;
    }
    return false;
}

// Word-boundary match for on-click Edit > Find... fallback: matches standalone "Find" / "Search" controls (e.g. "Find", "Find in Page", "Search"),
// while rejecting unrelated controls such as "Find My", "Clear Search", "Clear text", or substring collisions like "Refined".
static inline bool MSBDEditLabelMatchesFind(const char *label) {
    if (!label || !*label) return false;
    if (MSBDEditHasStandaloneWord(label, "clear") || MSBDEditHasStandaloneWord(label, "cancel") ||
        MSBDEditHasStandaloneWord(label, "close") || MSBDEditHasStandaloneWord(label, "delete")) return false;
    if (MSBDEditHasStandaloneWord(label, "find")) {
        // Reject "Find My"
        for (const char *p = label; *p; p++) {
            if ((p == label || !MSBDEditIsAlpha(p[-1])) &&
                MSBDEditLower(p[0]) == 'f' && MSBDEditLower(p[1]) == 'i' && MSBDEditLower(p[2]) == 'n' && MSBDEditLower(p[3]) == 'd' &&
                !MSBDEditIsAlpha(p[4])) {
                const char *q = p + 4;
                while (*q == ' ' || *q == '	') q++;
                if (MSBDEditLower(q[0]) == 'm' && MSBDEditLower(q[1]) == 'y' && !MSBDEditIsAlpha(q[2])) return false;
                return true;
            }
        }
    }
    return MSBDEditHasStandaloneWord(label, "search");
}

// Native-window callout & edit-menu elevation: while a native window (TextEdit, Finder search/rename, Activity Monitor search) is active and not faded
// away (nativeAway == false), SpringBoard's UITextEffectsWindow (default level 10 on iPadOS 15) must sit above the active native host window (up to 1034
// on Aerial/MilkyWay4) while staying below our menu bar (kMenuWindowLevel). Restores immediately when inactive or faded away.
static inline bool MSBDNativeTextEffectsLevel(bool nativeActive, bool nativeAway, bool layerHidden,
                                              double nativeLevel, double menuLevel, double currentLevel,
                                              double *raisedOut) {
    if (!nativeActive || nativeAway || layerHidden) return false;
    double want = nativeLevel + 1.0;
    if (want >= menuLevel - 0.5) want = menuLevel - 0.5;
    if (raisedOut) *raisedOut = (want > currentLevel) ? want : currentLevel;
    return want > currentLevel + 0.01;
}

static inline bool MSBDNativeIsOverlayClass(const char *cls) {
    if (!cls || !*cls) return false;
    static const char *const kNames[] = {
        "EditMenu", "CalloutBar", "ContextMenu", "TextSelection", "Loupe", "Autocorrect", "Dictation"
    };
    for (unsigned i = 0; i < sizeof(kNames) / sizeof(kNames[0]); i++) {
        if (strstr(cls, kNames[i]) != NULL) return true;
    }
    return false;
}
