// WebAppHostFixes.h -- 1.9.1 (375): pure C rules for the web-app host runtime fixes in MacAppBridge (appbridge/WebAppHostFixes.m) and the
// engine start-up file (webapps/cookies/msbd-webapps.cfg.js). Active only inside a web app's own main process (local.webapp.<hex>), never in
// its content-process extension (.Helper), Reynard, SpringBoard or any other app. tools/test-webapphostfixes.sh.
#pragma once
#include <stdint.h>
#include <string.h>

// Environment flag set inside a web app's main process so msbd-webapps.cfg can seed default pointer prefs when desktop input is present.
#define MSBD_WA_HOST_DESKTOP_INPUT_ENV "MSBD_WEBAPP_DESKTOP_INPUT"

// AVKit's AVPlayerViewControllerExitFullScreenReason values (iPadOS 15-18).
enum {
    kMSBDWAFSExitDoneButton       = 0,   // AVKit's top-left X button
    kMSBDWAFSExitFullScreenButton = 1,   // the expand / collapse arrows button
    kMSBDWAFSExitPictureInPicture = 2,
    kMSBDWAFSExitRemoteStop       = 3,
};

// Bounded monotonic window (seconds) during which an X-button fullscreen dismissal ignores transition-induced pause calls; cleared at tearDown.
#define MSBD_WA_FS_DISMISS_PAUSE_GUARD_SEC 1.2

// Gecko's mozilla::widget::PointerCapabilities bitmask (widget/LookAndFeel.h): Coarse = 1<<0, Fine = 1<<1, Hover = 1<<2.
enum {
    kMSBDWAGeckoPtrNone   = 0,
    kMSBDWAGeckoPtrCoarse = 1,
    kMSBDWAGeckoPtrFine   = 2,
    kMSBDWAGeckoPtrHover  = 4,
};

// True iff `bid` is a web app's main bundle identifier ("local.webapp." + 1..32 lowercase hex digits), never its .Helper extension or another app.
static inline int MSBDWAHostIsWebAppBundleID(const char *bid) {
    static const char prefix[] = "local.webapp.";
    const size_t plen = sizeof(prefix) - 1;
    if (!bid || strncmp(bid, prefix, plen) != 0) return 0;
    const char *p = bid + plen;
    size_t n = 0;
    for (; p[n] != '\0'; n++) {
        char c = p[n];
        int hex = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
        if (!hex || n >= 32) return 0;
    }
    return n >= 1 ? 1 : 0;
}

// Item 1: leaving fullscreen video via AVKit's top-left X button (DoneButtonTapped = 0) remaps to FullScreenButtonTapped (1) so the host
// exits fullscreen without pausing playback, and arms the short dismissal pause guard; PiP (2) and remote stop (3) stay unchanged.
static inline long MSBDWAHostRemapFullscreenExitReason(long reason, int *outSuppressDismissPause) {
    if (reason == kMSBDWAFSExitDoneButton) {
        if (outSuppressDismissPause) *outSuppressDismissPause = 1;
        return kMSBDWAFSExitFullScreenButton;
    }
    if (outSuppressDismissPause) *outSuppressDismissPause = 0;
    return reason;
}

static inline int MSBDWAHostShouldSuppressPause(int suppressActive, double nowSec, double deadlineSec) {
    return (suppressActive && nowSec >= 0.0 && nowSec <= deadlineSec) ? 1 : 0;
}

// Item 8: indirect trackpad / mouse-wheel continuous scrolling never triggers pull-to-refresh inside a web app (reload stays Cmd-R and View menu).
static inline int MSBDWAHostAllowIndirectPullToRefresh(int isWebApp) {
    return isWebApp ? 0 : 1;
}

// Item 9A: when a hardware keyboard or pointer is active, primary pointer capabilities report Fine | Hover (6) and all pointer capabilities
// report Coarse | Fine | Hover (7), matching desktop / Safari chat-editor expectations; touch-only use reports Coarse (1) for both.
static inline void MSBDWAHostPointerCapabilities(int hasHardwareKeyboard, int hasPointerDevice, int *outPrimary, int *outAll) {
    int desktop = (hasHardwareKeyboard != 0 || hasPointerDevice != 0);
    if (outPrimary) *outPrimary = desktop ? (kMSBDWAGeckoPtrFine | kMSBDWAGeckoPtrHover) : kMSBDWAGeckoPtrCoarse;
    if (outAll) *outAll = desktop ? (kMSBDWAGeckoPtrCoarse | kMSBDWAGeckoPtrFine | kMSBDWAGeckoPtrHover) : kMSBDWAGeckoPtrCoarse;
}

// Item 9B: inside TextInputHandler::DispatchPhysicalKeyDown, UIKeyboardImpl -handleKeyInputMethodCommandForCurrentEvent runs BEFORE
// DispatchCurrentKeyDown dispatches eKeyDown to content JS and queues addInputString:@"\n" onto UIKeyboardTaskQueue even when there is no
// active IME marked text. Suppressing that pre-keydown plain "\n" (and returning NO from handleKeyInputMethodCommandForCurrentEvent) lets
// DispatchCurrentKeyDown run first: if content JS calls keydown.preventDefault() (chat send), canDispatchKeyInput() becomes false and zero
// newline is inserted; if content JS does not prevent keydown, dispatchInput()'s post-keydown addInputString:@"\n" delivers -[ChildView
// insertText:@"\n"] synchronously in W3C keydown -> keypress -> input order without falling onto async EmulateKeyboardEvent(mUniqueId = 0).
static inline int MSBDWAHostShouldSuppressPreKeyDownIMReturn(int inInterpretingIM, int hasMarkedText, const char *utf8Str, unsigned long flags, int hasHint) {
    if (!inInterpretingIM || hasMarkedText || !utf8Str || flags != 0 || hasHint) return 0;
    return (utf8Str[0] == '\n' && utf8Str[1] == '\0') ? 1 : 0;
}

static inline int MSBDWAHostShouldSyncHardwareReturnInsert(int inHardwareKeyTurn, int hasMarkedText, const char *utf8Str, unsigned long flags, int hasHint) {
    if (!inHardwareKeyTurn || hasMarkedText || !utf8Str || flags != 0 || hasHint) return 0;
    return (utf8Str[0] == '\n' && utf8Str[1] == '\0') ? 1 : 0;
}
