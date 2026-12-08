// HomeAway.h -- Home Minimizes Windows (1.7.9), plain C so that tools/test-homeaway.sh checks it on the Mac: which of the user's Homes minimize the
// windows. StatusBar.x feeds it each Home a person makes that SpringBoard reports to us -- a Home gesture's lift that activates Home (MacSwitcher.h
// DMMSWActivateWith: the bottom edge, four fingers, the trackpad) and a Home button press (MacSwitcherButton.h; Cmd-H runs the same press, and is
// told apart: a Home from the keyboard is SpringBoard's own, as before the switch -- KT, 1.7.9).
// SpringBoard is often at the Home Screen already with Aerial, Zetsu or MilkyWay4 windows on it (they float over the Home Screen), so a Home makes
// no workspace transition there and these two are what is left to see. The Stage Manager engine's windows go with SpringBoard's own Home
// transition (SMHomeRule.h DMSMHomeHide); only our own windows (Finder, TextEdit) are left for this rule there.
#ifndef HOMEAWAY_H
#define HOMEAWAY_H
enum { DMHomeAwayNone = 0, DMHomeAwayAll = 1, DMHomeAwayOurs = 2 };
// on: the switch; ours: the Home is our own simulated press (DMMinimize) or one made while it runs; keys: it came from the keyboard (Cmd-H:
// SpringBoard's Home shortcut, StatusBar.x DMHomeFromKeys); covered: the Lock Screen, the Cover Sheet or Control Center is up (the Home closes
// that, not the desktop); guided: a Guided Access session; sm: the Stage Manager engine runs; engineWindows / ourWindows: the engine's windows on
// screen now (not minimized, not on another desktop) and our own.
static inline int DMHomeAwayWhat(int on, int ours, int keys, int covered, int guided, int sm, unsigned engineWindows, unsigned ourWindows) {
    if (!on || ours || keys || covered || guided) return DMHomeAwayNone;
    if (sm) return ourWindows ? DMHomeAwayOurs : DMHomeAwayNone;
    return engineWindows + ourWindows ? DMHomeAwayAll : DMHomeAwayNone;
}
// Adapt to Trackpad & Mouse (1.8.8.1, KT 19 Nov: "When ipad is on magic keyboard/mouse the home minimizes windows option should be auto toggled
// off, and auto toggled on when using ipad by hand, so it should adapt automatically the same way menu bars work adaptively"): whether Home
// Minimizes Windows applies to this Home. on: its switch; adapt: Adapt to Trackpad & Mouse, under it; pointer: a trackpad or mouse is connected
// at this Home (SpringBoard's pointer manager, the answer the Haptic Touch menus adapt to: the Magic Keyboard for iPad's trackpad, a mouse, a
// Magic Trackpad; a keyboard alone is use by hand, as for the menus). With a trackpad or mouse Home leaves the windows, as on a Mac; by hand it
// minimizes them. Neither switch is ever written for it: what Home does follows the input, the switches stay as the user set them. Every place
// that read the switch for a Home's decision takes this instead (StatusBar.x DMHomeAdaptMinimizes); the pointer is read only with both on.
static inline int DMHomeAwayOn(int on, int adapt, int pointer) { return on && !(adapt && pointer); }
// Hold switch for Settings' adapted display of Home Minimizes Windows (1.8.9.6, H68): 1 = shipped (Home Minimizes Windows shows off and greyed while
// Adapt and a connected pointer keep the windows at Home, and Adapt stays tappable whenever our code runs so every pair of stored values is always
// reachable); 0 = 1.8.9.5's page (stored values, Adapt greyed while Home Minimizes Windows is off; list home-minimizes-shown in tools/held-features.txt).
#ifndef MSBD_HOME_SHOWN_SHIPPED
#define MSBD_HOME_SHOWN_SHIPPED 1
#endif
// The Home Minimizes Windows switch in Settings (nothing changes for the user, the switch only shows better what Home does,
// redesigned in 1.8.9.6 so the two rows never trap each other): it shows what Home does now, DMHomeAwayOn with the trackpad or mouse SpringBoard
// publishes (the same pointer manager's answer, a keyboard alone is not one). stored: the switch as stored (never set: on); adapt: Adapt to Trackpad
// & Mouse as stored (the same); running: our code runs (MacStatusBar&Dock's gate; without it every row is greyed and shows what is stored, as before).
// adapted: on, but Adapt and a pointer keep the windows at Home now: the switch shows off, greyed (only Adapt or the pointer changes that), and its
// group's footer says why. Off as stored is the user's own off: shown as it is and tappable, whatever the pointer. Nothing is ever written.
typedef struct { int shown, enabled, adapted; } DMHomeAwayRow;
static inline DMHomeAwayRow DMHomeAwayRowFor(int stored, int adapt, int pointer, int running) {
    DMHomeAwayRow r;
#if MSBD_HOME_SHOWN_SHIPPED
    r.adapted = (running && stored && !DMHomeAwayOn(stored, adapt, pointer)) ? 1 : 0;
    r.shown = (stored && !r.adapted) ? 1 : 0;
    r.enabled = (running && !r.adapted) ? 1 : 0;
#else
    (void)adapt; (void)pointer;
    r.adapted = 0;
    r.shown = stored ? 1 : 0;
    r.enabled = running ? 1 : 0;
#endif
    return r;
}
// Adapt to Trackpad & Mouse in Settings (1.8.9.6): as the overriding control (like iOS Low Power Mode for Auto-Lock), Adapt stays tappable
// whenever our code runs, even while Home Minimizes Windows is stored off, so tapping enabled switches reaches every pair of stored values with or
// without a pointer connected (greyed while HM is off trapped the user out of (HM off, Adapt on) whenever a pointer was connected).
typedef struct { int shown, enabled; } DMHomeAdaptRow;
static inline DMHomeAdaptRow DMHomeAdaptRowFor(int storedHM, int adapt, int pointer, int running) {
    DMHomeAdaptRow r;
    (void)pointer;
    r.shown = adapt ? 1 : 0;
#if MSBD_HOME_SHOWN_SHIPPED
    (void)storedHM;
    r.enabled = running ? 1 : 0;
#else
    r.enabled = (running && storedHM) ? 1 : 0;
#endif
    return r;
}
// One Home per gesture: SpringBoard activates the lift's destination once per root modifier that holds the gesture (two on 15.6.1, at the same
// moment). 1 = this one counts (it is *last's new time); 0 = the same lift again.
static inline int DMHomeAwayOnce(double now, double *last) {
    if (now - *last < 0.5) return 0;
    *last = now;
    return 1;
}
#endif
