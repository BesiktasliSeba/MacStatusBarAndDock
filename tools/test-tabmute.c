// test-tabmute.c -- Mac unit tests for common/TabMuteRule.h (TabMute target selection & handleKeyUIEvent:/sendEvent: deduplication).
#include <stdio.h>
#include "../common/TabMuteRule.h"

static int checks = 0, fails = 0;
static void Check(const char *what, bool ok) {
    checks++;
    if (!ok) { fails++; printf("FAIL  %s\n", what); }
    else printf("PASS  %s\n", what);
}

int main(void) {
    // 1. Bundle exclusions: terminals, shells, SSH, remote desktop / VMs, code editors keep Tab; ordinary apps and SpringBoard do not.
    Check("NewTerm / Blink / Termius / iSH / a-Shell / UTM / Screens / Runestone / Pythonista keep Tab",
          MSBDTabMuteBundleTakesTab("ws.hbang.Terminal") && MSBDTabMuteBundleTakesTab("com.blinksh.blink") &&
          MSBDTabMuteBundleTakesTab("com.termius.ios") && MSBDTabMuteBundleTakesTab("app.ish.iSH") &&
          MSBDTabMuteBundleTakesTab("holzschuh.a-Shell") && MSBDTabMuteBundleTakesTab("com.utmapp.UTM") &&
          MSBDTabMuteBundleTakesTab("com.edovia.screens5") && MSBDTabMuteBundleTakesTab("app.runestone.Runestone") &&
          MSBDTabMuteBundleTakesTab("com.omz-software.Pythonista3"));
    Check("SpringBoard, Settings, Notes, Safari, App Store, Files are not bundle-excluded",
          !MSBDTabMuteBundleTakesTab("com.apple.springboard") && !MSBDTabMuteBundleTakesTab("com.apple.Preferences") &&
          !MSBDTabMuteBundleTakesTab("com.apple.mobilenotes") && !MSBDTabMuteBundleTakesTab("com.apple.mobilesafari") &&
          !MSBDTabMuteBundleTakesTab("com.apple.AppStore") && !MSBDTabMuteBundleTakesTab("com.apple.DocumentsApp") &&
          !MSBDTabMuteBundleTakesTab(NULL) && !MSBDTabMuteBundleTakesTab(""));

    // 2. Responder class exclusions: terminal/remote/editor canvases keep Tab, while WKContentView is decided by editable focus, not class name.
    Check("terminal / VNC / code-canvas responder classes keep Tab; WKContentView / UIView / SBIconListView do not by class alone",
          MSBDTabMuteResponderClassTakesTab("NewTerm.TermView") && MSBDTabMuteResponderClassTakesTab("HTermView") &&
          MSBDTabMuteResponderClassTakesTab("VNCCanvasView") && MSBDTabMuteResponderClassTakesTab("RunestoneEditorView") &&
          !MSBDTabMuteResponderClassTakesTab("WKContentView") && !MSBDTabMuteResponderClassTakesTab("WKWebView") &&
          !MSBDTabMuteResponderClassTakesTab("SBIconListView") && !MSBDTabMuteResponderClassTakesTab(NULL));

    // 3. MSBDTabMuteKept matrix across SpringBoard Home Screen, SpringBoard native text fields, Notes, Safari, terminals, and keyCommands.
    Check("empty Home Screen in SpringBoard (even with UIFocusSystem bare-Tab keyCommand): Tab toggles mute",
          !MSBDTabMuteKept(false, false, false, true, true) && !MSBDTabMuteKept(false, false, false, true, false));
    Check("editable text input inside SpringBoard (Spotlight, Finder search/rename, TextEdit, Activity Monitor search, Sticky Notes): keeps Tab",
          MSBDTabMuteKept(false, true, false, true, true) && MSBDTabMuteKept(false, true, false, true, false));
    Check("in-app editable text input (Notes body, Safari focused <input> even with empty clipboard): keeps Tab",
          MSBDTabMuteKept(false, true, false, false, false));
    Check("in-app non-editable view (Notes list, Safari reading static article): Tab toggles mute",
          !MSBDTabMuteKept(false, false, false, false, false));
    Check("in-app bare-Tab UIKeyCommand (spreadsheet / form navigation): keeps Tab outside SpringBoard",
          MSBDTabMuteKept(false, false, false, false, true));
    Check("excluded bundle or terminal responder view always keeps Tab",
          MSBDTabMuteKept(true, false, false, false, false) && MSBDTabMuteKept(false, false, true, false, false));

    // 4. Event deduplication across handleKeyUIEvent: and sendEvent:
    MSBDTabMuteState st = {0};
    bool post = false;
    // Empty Home Screen: handleKeyUIEvent: sees key-down alone -> swallows & posts once
    Check("handleKeyUIEvent: key-down on empty Home Screen swallows and posts toggle once",
          MSBDTabMuteOnTabEvent(&st, 0x1000, 10.0, true, false, true, false, &post) && post);
    // Suppose sendEvent: ALSO receives the exact same event object -> still swallowed, NEVER posts a second toggle!
    Check("duplicate delivery of same key-down to sendEvent: still swallows without double-posting toggle",
          MSBDTabMuteOnTabEvent(&st, 0x1000, 10.0, true, false, true, false, &post) && !post);
    // Auto-repeat while held -> swallowed, no second toggle
    Check("auto-repeat key-down swallowed without posting toggle",
          MSBDTabMuteOnTabEvent(&st, 0x1010, 10.4, true, true, true, false, &post) && !post);
    // Key-up arrives at handleKeyUIEvent:, then duplicate at sendEvent: -> both swallowed cleanly, then state cleared
    Check("matching key-up swallowed on first and duplicate hook, then cleared",
          MSBDTabMuteOnTabEvent(&st, 0x1020, 10.5, false, false, false, false, &post) && !post &&
          MSBDTabMuteOnTabEvent(&st, 0x1020, 10.5, false, false, false, false, &post) && !post &&
          !MSBDTabMuteOnTabEvent(&st, 0x1030, 10.7, false, false, false, false, &post));

    // Focused text input: key-down kept by app across both hooks, matching key-up also passed to app
    Check("focused text input: key-down and key-up pass through both hooks untouched with zero toggle posts",
          !MSBDTabMuteOnTabEvent(&st, 0x2000, 20.0, true, false, true, true, &post) && !post &&
          !MSBDTabMuteOnTabEvent(&st, 0x2000, 20.0, true, false, true, false, &post) && !post &&
          !MSBDTabMuteOnTabEvent(&st, 0x2010, 20.1, false, false, false, false, &post) && !post);

    // TabMute switched off or shortcut owned by user: passes through
    Check("TabMute off / user shortcut: passes through without posting",
          !MSBDTabMuteOnTabEvent(&st, 0x3000, 30.0, true, false, false, false, &post) && !post);

    printf("test-tabmute: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
