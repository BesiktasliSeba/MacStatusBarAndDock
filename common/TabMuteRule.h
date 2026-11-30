// TabMuteRule.h -- pure-C decision rules and event deduplication for TabMuteTweak (tabmute/TabMute.x).
// Bare Tab toggles system mute when nothing in focus needs Tab as a typing, indentation, completion, or terminal key.
// Tested on the Mac by tools/test-tabmute.c (with ASan/UBSan and made-to-fail mutants in tools/test-tabmute.sh).
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <math.h>
#include <string.h>

static inline char MSBDTabLower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c; }

static inline bool MSBDTabHasSubstrCI(const char *hay, const char *needle) {
    if (!hay || !needle || !*needle) return false;
    size_t nlen = strlen(needle);
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (i < nlen && p[i] && MSBDTabLower(p[i]) == MSBDTabLower(needle[i])) i++;
        if (i == nlen) return true;
    }
    return false;
}

// Bundles whose primary surface is a terminal, shell, SSH client, remote desktop / VM, or code editor where Tab is always content input.
static inline bool MSBDTabMuteBundleTakesTab(const char *bundle) {
    if (!bundle || !*bundle) return false;
    static const char *const kTokens[] = {
        "ws.hbang.terminal", "newterm", "diffterm", "mterminal", "mobileterminal",
        "blinksh", "ish.app", ".ish.", "termius",
        "panic.prompt", "serverauditor", "libterm", "a-shell", ".terminal", "terminology",
        "utmapp", "edovia.screens", "microsoft.rdc", "realvnc", "jumpdesktop", "teamviewer",
        "nomachine", "moonlight", "panic.nova", "runestone", "pythonista", "buffereditor",
        "koder", "codeapp", "textastic", "workingcopy"
    };
    for (unsigned i = 0; i < sizeof(kTokens) / sizeof(kTokens[0]); i++) {
        if (MSBDTabHasSubstrCI(bundle, kTokens[i])) return true;
    }
    return false;
}

// Responder class names for terminal, remote-session, or code-editor views that consume hardware keys directly without UITextField/UITextView.
static inline bool MSBDTabMuteResponderClassTakesTab(const char *cls) {
    if (!cls || !*cls) return false;
    static const char *const kTokens[] = {
        "TermView", "Terminal", "VT100", "HTerm", "SSH", "VNC", "RDP",
        "CodeEditor", "Runestone", "Monaco", "AceEditor", "CMView"
    };
    for (unsigned i = 0; i < sizeof(kTokens) / sizeof(kTokens[0]); i++) {
        if (MSBDTabHasSubstrCI(cls, kTokens[i])) return true;
    }
    return false;
}

// SpringBoard's Home Screen focus system registers a bare-Tab focus command on empty Home Screen pages; inSpringBoard ignores that command so bare Tab
// toggles mute on the Home Screen while editable text inputs inside SpringBoard (Spotlight, Finder search/rename, TextEdit, Sticky Notes) still keep Tab.
static inline bool MSBDTabMuteKept(bool excludedBundle, bool editableTextInput, bool terminalOrCodeView,
                                   bool inSpringBoard, bool hasBareTabCommand) {
    if (excludedBundle || editableTextInput || terminalOrCodeView) return true;
    if (!inSpringBoard && hasBareTabCommand) return true;
    return false;
}

// Deduplicates bare-Tab events across -[UIApplication handleKeyUIEvent:] and -[UIApplication sendEvent:] so a single physical press never toggles mute
// twice if UIKit routes the same event object through both hooks, and matches each key-up to the decision taken on its key-down.
typedef struct {
    uintptr_t lastDownEvent;
    double lastDownStamp;
    uintptr_t lastUpEvent;
    double lastUpStamp;
    int swallowRelease;
    int lastDownSwallowed;
    int lastUpSwallowed;
} MSBDTabMuteState;

static inline bool MSBDTabMuteSameEvent(uintptr_t aPtr, double aStamp, uintptr_t bPtr, double bStamp) {
    return aPtr != 0 && aPtr == bPtr && aStamp > 0.0 && bStamp > 0.0 && fabs(aStamp - bStamp) < 0.005;
}

static inline bool MSBDTabMuteOnTabEvent(MSBDTabMuteState *st, uintptr_t evPtr, double stamp,
                                         bool isDown, bool isRepeat, bool canTakeTab, bool targetKeepsTab,
                                         bool *postToggleOut) {
    if (postToggleOut) *postToggleOut = false;
    if (!st) return false;
    if (isDown) {
        if (MSBDTabMuteSameEvent(evPtr, stamp, st->lastDownEvent, st->lastDownStamp)) {
            return st->lastDownSwallowed != 0;
        }
        st->lastDownEvent = evPtr;
        st->lastDownStamp = stamp;
        if (!canTakeTab || targetKeepsTab) {
            st->swallowRelease = 0;
            st->lastDownSwallowed = 0;
            return false;
        }
        st->swallowRelease = 1;
        st->lastDownSwallowed = 1;
        if (postToggleOut && !isRepeat) *postToggleOut = true;
        return true;
    }
    if (MSBDTabMuteSameEvent(evPtr, stamp, st->lastUpEvent, st->lastUpStamp)) {
        return st->lastUpSwallowed != 0;
    }
    bool sw = st->swallowRelease != 0;
    st->swallowRelease = 0;
    st->lastUpEvent = evPtr;
    st->lastUpStamp = stamp;
    st->lastUpSwallowed = sw ? 1 : 0;
    return sw;
}
