// test-editmenu.c -- Mac unit tests for common/EditMenuRule.h (on-demand Edit menu protocol, secure-field rules, paste staging, Find matching).
#include <stdio.h>
#include "../common/EditMenuRule.h"

static int checks = 0, fails = 0;
static void Check(const char *what, bool ok) {
    checks++;
    if (!ok) { fails++; printf("FAIL  %s\n", what); }
    else printf("PASS  %s\n", what);
}

int main(void) {
    // 1. Sequence + PID state word round-trip and stale-process / stale-sequence rejection
    uint64_t ask = MSBDEditAskWord(42);
    Check("ask word round-trips sequence 42 and rejects uninitialized 0",
          MSBDEditAskSeq(ask) == 42u && MSBDEditAskSeq(0ULL) == 0u);
    uint64_t st = MSBDEditStateWord(42, 12345, kMSBDEditCopy | kMSBDEditSelectAll | kMSBDEditFind);
    uint32_t out = 0;
    Check("state word matches exact (seq, pid) and returns mask",
          MSBDEditStateMatches(st, 42, 12345, &out) && out == (kMSBDEditCopy | kMSBDEditSelectAll | kMSBDEditFind));
    Check("state word rejects wrong sequence, wrong pid (restarted app), or invalid word",
          !MSBDEditStateMatches(st, 41, 12345, &out) && !MSBDEditStateMatches(st, 42, 12346, &out) &&
          !MSBDEditStateMatches(0ULL, 42, 12345, &out) && MSBDEditStateWord(42, 0, kMSBDEditAllMask) == 0ULL);

    // 2. Responder probe mask: standard text field/view, read-only view, secure password field, non-text view
    MSBDEditProbes emptyField = { .isTextInput = true, .isStandardText = true, .isEditable = true, .hasUndoManager = true };
    Check("empty editable UITextField: Paste enabled, Undo/Redo/Cut/Copy/Select All off",
          MSBDEditMaskFromProbes(emptyField) == kMSBDEditPaste);

    MSBDEditProbes selField = { .isTextInput = true, .isStandardText = true, .isEditable = true, .hasSelection = true, .hasText = true,
                                .hasUndoManager = true, .umCanUndo = true, .hasFind = true };
    Check("editable field with selection + undo + find: Undo, Cut, Copy, Paste, Select All, Find on; Redo off",
          MSBDEditMaskFromProbes(selField) == (kMSBDEditUndo | kMSBDEditCut | kMSBDEditCopy | kMSBDEditPaste | kMSBDEditSelectAll | kMSBDEditFind));

    MSBDEditProbes readOnlySel = { .isTextInput = true, .isStandardText = true, .isEditable = false, .hasSelection = true, .hasText = true };
    Check("read-only UITextView with selection: Copy and Select All on; Cut and Paste off",
          MSBDEditMaskFromProbes(readOnlySel) == (kMSBDEditCopy | kMSBDEditSelectAll));

    MSBDEditProbes passwordSel = { .isTextInput = true, .isStandardText = true, .isEditable = true, .isSecure = true, .hasSelection = true, .hasText = true,
                                   .targetCut = true, .targetCopy = true };
    Check("secureTextEntry password field with selection: Cut and Copy strictly disabled; Paste and Select All allowed",
          MSBDEditMaskFromProbes(passwordSel) == (kMSBDEditPaste | kMSBDEditSelectAll));

    MSBDEditProbes passwordCustom = { .isTextInput = true, .isStandardText = false, .isEditable = true, .isSecure = true, .hasSelection = true,
                                      .targetCut = true, .targetCopy = true, .targetPaste = true, .targetSelectAll = true };
    Check("custom secure input claiming cut:/copy: still disables Cut and Copy",
          (MSBDEditMaskFromProbes(passwordCustom) & (kMSBDEditCut | kMSBDEditCopy)) == 0u);

    // 3. Effective mask in SpringBoard (clipboard gating, fallback when unanswered, Home Screen / stuck bar)
    Check("effective mask clears Paste when clipboard is empty, keeps Paste when clipboard has items",
          MSBDEditEffectiveMask(true, kMSBDEditPaste | kMSBDEditCopy, false, false, true) == kMSBDEditCopy &&
          MSBDEditEffectiveMask(true, kMSBDEditPaste | kMSBDEditCopy, true, false, true) == (kMSBDEditPaste | kMSBDEditCopy));
    Check("effective mask disables all app rows when no bundle is active or external bar is stuck",
          MSBDEditEffectiveMask(false, kMSBDEditAllMask, true, false, false) == 0u &&
          MSBDEditEffectiveMask(true, kMSBDEditAllMask, true, true, true) == 0u);

    // 4. Staged paste rules: rich text from other apps preserved, non-editable / secure inputs never force-inserted
    Check("staged paste runs without hw keyboard for plain text and for SpringBoard's own copies, but skips rich text from other apps",
          MSBDEditShouldStagePaste(false, false, true, false) &&
          !MSBDEditShouldStagePaste(false, false, true, true) &&
          MSBDEditShouldStagePaste(false, true, true, true) &&
          MSBDEditShouldStagePaste(true, true, true, false) &&
          !MSBDEditShouldStagePaste(true, false, true, false) &&
          !MSBDEditShouldStagePaste(false, false, false, false));
    Check("staged text insertion requires editable non-secure UITextInput",
          MSBDEditCanInsertStagedText(true, true, false) &&
          !MSBDEditCanInsertStagedText(true, false, false) &&
          !MSBDEditCanInsertStagedText(true, true, true) &&
          !MSBDEditCanInsertStagedText(false, true, false));

    // 5. Find word-boundary matching
    Check("Find label matcher accepts standalone Find / Search labels and rejects Find My / Clear Search / substrings",
          MSBDEditLabelMatchesFind("Find") && MSBDEditLabelMatchesFind("Find in Page") &&
          MSBDEditLabelMatchesFind("Search") && MSBDEditLabelMatchesFind("Search Tabs") &&
          !MSBDEditLabelMatchesFind("Find My") && !MSBDEditLabelMatchesFind("Find My iPad") &&
          !MSBDEditLabelMatchesFind("Clear Search") && !MSBDEditLabelMatchesFind("Clear text") &&
          !MSBDEditLabelMatchesFind("Cancel Search") && !MSBDEditLabelMatchesFind("Refined") &&
          !MSBDEditLabelMatchesFind("Researching") && !MSBDEditLabelMatchesFind(NULL));

    // 6. Native-window callout / UITextEffectsWindow elevation and nativeAway guard
    double raised = 0.0;
    Check("native active on Aerial/MilkyWay (1034, menu 1040) raises UITextEffectsWindow (10) to 1035",
          MSBDNativeTextEffectsLevel(true, false, false, 1034.0, 1040.0, 10.0, &raised) && raised == 1035.0);
    Check("native active on Stage Manager (6.0) leaves UITextEffectsWindow (10.0) alone when already higher",
          !MSBDNativeTextEffectsLevel(true, false, false, 6.0, 1040.0, 10.0, &raised));
    Check("nativeAway (App Library / App Switcher / Guided Access) or inactive native window never raises UITextEffectsWindow",
          !MSBDNativeTextEffectsLevel(true, true, false, 1034.0, 1040.0, 10.0, &raised) &&
          !MSBDNativeTextEffectsLevel(false, false, false, 1034.0, 1040.0, 10.0, &raised) &&
          !MSBDNativeTextEffectsLevel(true, false, true, 1034.0, 1040.0, 10.0, &raised));
    Check("menu bar ceiling caps raised UITextEffectsWindow 0.5 below kMenuWindowLevel",
          MSBDNativeTextEffectsLevel(true, false, false, 1039.5, 1040.0, 10.0, &raised) && raised == 1039.5);
    Check("overlay class matcher identifies callout / edit-menu / context-menu / selection views and ignores ordinary chrome",
          MSBDNativeIsOverlayClass("_UIEditMenuContainerView") && MSBDNativeIsOverlayClass("UICalloutBar") &&
          MSBDNativeIsOverlayClass("_UIContextMenuContainerView") && MSBDNativeIsOverlayClass("UITextSelectionView") &&
          !MSBDNativeIsOverlayClass("DMFinderWindow") && !MSBDNativeIsOverlayClass("UIView") && !MSBDNativeIsOverlayClass(NULL));

    printf("test-editmenu: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
