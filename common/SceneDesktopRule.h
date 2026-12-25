// SceneDesktopRule.h -- the rules of our desktop on an external display with the Stage Manager or the Zetsu engine (iPadOS 16 to 18): when it is there, what a press
// on that display is for, and how a press on the bare desktop becomes a click or a drag. Plain C: statusbar/SceneDesktop.h reads the facts and does
// what these answer, the Mac test (tools/test-scenedesktop.sh) runs the very same rules.
// The display's own stage is never touched: our windows are plain windows of ours in SpringBoard's scene on that display, under or over it.
#ifndef MSBD_SCENE_DESKTOP_RULE_H
#define MSBD_SCENE_DESKTOP_RULE_H

// ---- when it is there ----
typedef struct {
    int osMajor;       // 15 has a desktop of its own (Ext15Desktop.m)
    int scene;         // SpringBoard has a window scene on that display (none: it mirrors the iPad)
    int engine;        // an engine our desktop there runs with: Stage Manager or Zetsu (SceneDesktop.h kSDEngines)
    int finder;        // Finder on
    int row;           // that display's switch (off unless switched on for it)
    int skipped;       // the crash guard's piece is off
} MSBDSceneDeskFacts;
static inline int MSBDSceneDeskWanted(const MSBDSceneDeskFacts *f) {
    return f && f->osMajor >= 16 && f->scene && f->engine && f->finder && f->row && !f->skipped;
}

// ---- where our windows stand on that display (SpringBoard's there: the wallpaper -3, its scene's root 0, the stage 5, the Dock 25, the bar 1000) ----
#define MSBD_SCENEDESK_LEVEL_DESKTOP (-1.9)   // icons and notes: over the wallpaper, under everything else
#define MSBD_SCENEDESK_LEVEL_BACK    (-1.5)   // our windows while an app is the active one there: behind the apps' windows, as on the iPad
static inline double MSBDSceneDeskWindowLevel(int active, double stage) {   // (stage: the level of SpringBoard's window the apps' windows are in)
    return active ? stage + 0.5 : MSBD_SCENEDESK_LEVEL_BACK;
}

// ---- what a press is for ----
enum { kMSBDSDPlaceIPad = 0, kMSBDSDPlaceMenu, kMSBDSDPlaceChrome, kMSBDSDPlaceWindow, kMSBDSDPlaceApp, kMSBDSDPlaceDesktop };
typedef struct {
    int onDisplay;     // the press is on that display
    int menuOpen;      // a menu or dialog of ours is open there: every press is its
    int overBar;       // above the free area: the menu bar
    int aboveTakes;    // a window over the stage takes that point (the Dock, an alert, a banner)
    int oursThere;     // a window of ours is at that point
    int oursActive;    // our windows stand in front of the apps' (one of them is the active one)
    int appThere;      // an app's window is at that point
} MSBDSceneDeskPoint;
static inline int MSBDSceneDeskPlace(const MSBDSceneDeskPoint *p) {
    if (!p || !p->onDisplay) return kMSBDSDPlaceIPad;
    if (p->menuOpen) return kMSBDSDPlaceMenu;
    if (p->overBar || p->aboveTakes) return kMSBDSDPlaceChrome;
    if (p->oursThere && (p->oursActive || !p->appThere)) return kMSBDSDPlaceWindow;
    return p->appThere ? kMSBDSDPlaceApp : kMSBDSDPlaceDesktop;
}
// What is the display's active thing after a press there (was: before it). The bar, the Dock and a menu change nothing.
enum { kMSBDSDActiveApps = 0, kMSBDSDActiveDesktop, kMSBDSDActiveWindow };
static inline int MSBDSceneDeskActiveAfter(int was, int place) {
    switch (place) {
        case kMSBDSDPlaceWindow: return kMSBDSDActiveWindow;
        case kMSBDSDPlaceDesktop: return kMSBDSDActiveDesktop;
        case kMSBDSDPlaceMenu: case kMSBDSDPlaceChrome: return was;
        default: return kMSBDSDActiveApps;   // (an app's window there, or the iPad)
    }
}
// Does a window of ours that opens now open on that display: the last press was there -- not in an app's window -- and is a moment old.
#define MSBD_SCENEDESK_ASKED_FOR 1.5
static inline int MSBDSceneDeskAsks(int place) { return place == kMSBDSDPlaceMenu || place == kMSBDSDPlaceChrome || place == kMSBDSDPlaceWindow || place == kMSBDSDPlaceDesktop; }
static inline int MSBDSceneDeskAskedOnIt(int up, int locked, double askedAt, double now) {
    return up && !locked && askedAt > 0 && now >= askedAt && now - askedAt <= MSBD_SCENEDESK_ASKED_FOR;
}

// ---- the wheel ----
// One movement of the wheel can come as two events, for two windows of SpringBoard's, with the same time (the system gesture window first): the first that is
// ours is taken, and later events for that window; the same movement's other one is not.
typedef struct { double time; const void *window; } MSBDSceneDeskScroll;
static inline int MSBDSceneDeskScrollOnce(MSBDSceneDeskScroll *last, double time, const void *window) {
    if (last->window && last->window != window && last->time == time) return 0;
    last->time = time; last->window = window;
    return 1;
}

// ---- a press on the bare desktop: a click, or -- once it moved -- an icon's or a note's drag, or the selection rectangle ----
#define MSBD_SCENEDESK_SLOP 4.0
typedef struct { int down, moved, taken; double x, y; } MSBDSceneDeskPress;
enum { kMSBDSDDoNothing = 0, kMSBDSDDoClick, kMSBDSDDoPress, kMSBDSDDoDrag, kMSBDSDDoRelease, kMSBDSDDoCancel };
static inline void MSBDSceneDeskPressDown(MSBDSceneDeskPress *s, double x, double y) { s->down = 1; s->moved = 0; s->taken = 0; s->x = x; s->y = y; }
// kMSBDSDDoPress: the press has begun to move -- a drag starts where it came down (s->x, s->y); the caller sets s->taken to whether the desktop took it
// and then drags to this point.
static inline int MSBDSceneDeskPressMoved(MSBDSceneDeskPress *s, double x, double y) {
    if (!s->down) return kMSBDSDDoNothing;
    if (s->moved) return s->taken ? kMSBDSDDoDrag : kMSBDSDDoNothing;
    double dx = x - s->x, dy = y - s->y;
    if (dx * dx + dy * dy <= MSBD_SCENEDESK_SLOP * MSBD_SCENEDESK_SLOP) return kMSBDSDDoNothing;
    s->moved = 1;
    return kMSBDSDDoPress;
}
static inline int MSBDSceneDeskPressUp(MSBDSceneDeskPress *s, int cancelled) {
    if (!s->down) return kMSBDSDDoNothing;
    int moved = s->moved, taken = s->taken;
    s->down = s->moved = s->taken = 0;
    if (moved) return !taken ? kMSBDSDDoNothing : cancelled ? kMSBDSDDoCancel : kMSBDSDDoRelease;
    return cancelled ? kMSBDSDDoNothing : kMSBDSDDoClick;
}

// ---- a key while SpringBoard has the keyboard for that display ----
// Typing is iPadOS's own on 16 and 17: SpringBoard's focus lock there makes that display's window UIKit's key window, so the key goes on to UIKit,
// which types it into the field (its layouts, dead keys, Pinyin, held keys). Ours stay the keys that are about the window or the desktop. On 18 the
// keys come by for the iPad's own scene only: every key is ours there, and what it types is put in key by key (MSBDDisplayWinKey, -dd_key:).
enum { kMSBDSDUIKitNo = 0, kMSBDSDUIKitText, kMSBDSDUIKitAll };   // (UIKit can type into that field: not at all, letters only, everything)
enum { kMSBDSDFieldNone = 0, kMSBDSDFieldLine, kMSBDSDFieldText };   // (what is typed in there: nothing, one line -- a name, a search --, a text)
typedef struct {
    int uikit;         // kMSBDSDUIKit... SpringBoard's lock is by display, and the field's window is UIKit's key window (All); or that one is the iPad's
                       // while the pointer rests there, and UIKit's keyboard still has our field (Text: its key commands would be the iPad's)
    int field;         // kMSBDSDField...
    int marked;        // it composes (Pinyin, a dead key): letters not final yet
    long code;         // the HID usage
    int command, control;
    char letter;       // the key without its modifiers, small ("a" on any layout); 0: not one character
} MSBDSceneDeskKey;
// Keys that write something, the modifiers, and the ones that change what the keys write: Caps Lock, Japanese and Korean (a 57, a 144 and a 145).
static inline int MSBDSceneDeskKeyWrites(long code) { return (code >= 4 && code <= 39) || (code >= 44 && code <= 56) || (code >= 84 && code <= 100 && code != 88) || (code >= 135 && code <= 139) || (code >= 224 && code <= 231) || code == 57 || code == 144 || code == 145; }
// Does UIKit get that key as it goes down (its way up always follows it)? NO: it is offered to our window or desktop there first.
static inline int MSBDSceneDeskKeyTypes(const MSBDSceneDeskKey *k) {
    if (!k || !k->uikit || k->field == kMSBDSDFieldNone) return 0;
    if (k->marked) return 1;                    // (Esc, Return and the arrows are the composition's)
    if (k->code == 41) return 0;                // Esc ends the typing: a name, a note, a search, a sheet
    if (k->uikit != kMSBDSDUIKitAll && (k->command || !MSBDSceneDeskKeyWrites(k->code))) return 0;
    if (k->command) return k->letter == 'a' || k->letter == 'c' || k->letter == 'v' || k->letter == 'x' || k->letter == 'z' || k->code == 42 || (k->code >= 79 && k->code <= 82);   // (a text's own; Command-W, -F, -S ... are the window's)
    if (k->control) return 0;
    if (k->field == kMSBDSDFieldLine && (k->code == 81 || k->code == 82)) return 0;   // (Down and Up from one line: the window's list)
    return 1;
}
// The keys UIKit was given: one it got the way down of gets the way up too (else it repeats for ever), and its press, which comes back to SpringBoard
// before the letter is typed, is no key for the iPad's desktop or windows. A bit per HID usage.
typedef struct { unsigned int held[8]; } MSBDSceneDeskKeysGiven;
static inline int MSBDSceneDeskKeyGiven(const MSBDSceneDeskKeysGiven *g, long code) { return g && code >= 0 && code < 256 && ((g->held[code >> 5] >> (code & 31)) & 1u); }
static inline void MSBDSceneDeskKeyGive(MSBDSceneDeskKeysGiven *g, long code, int down) {
    if (!g || code < 0 || code >= 256) return;
    if (down) g->held[code >> 5] |= 1u << (code & 31); else g->held[code >> 5] &= ~(1u << (code & 31));
}

// ---- another app came to the front there by itself (opened from the Dock, a link, a key): our window steps back, as on the iPad ----
static inline int MSBDSceneDeskAppCame(int active, double activeFor, int frontKnown, int frontSame) {
    return active != kMSBDSDActiveApps && activeFor > 0.4 && frontKnown && !frontSame;
}
#endif
