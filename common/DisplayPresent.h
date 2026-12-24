// DisplayPresent.h -- is an external display there: the word SpringBoard says and Settings reads (Settings > Displays: its row is in the list only
// while a display is connected, as the Pointer row with a mouse). A cable or AirPlay's screen counts, mirrored or as its own desktop: another screen
// than the iPad's. AirPlay sound has no screen. A display that changes its input or its mode is away for a moment and comes back: the word goes
// only once the last display has been away for MSBD_DISPLAY_HOLD seconds, and nothing is asked at rest (one look, when that time is over).
// The rule is plain C, no state of its own: tools/test-displaypresent.sh runs these very functions on the Mac.
#pragma once
#include <stdbool.h>
#include <stdint.h>

#define MSBD_DISPLAY_STATE   "com.besiktasliseba.macstatusbar.display.present"            // (1 = a display is there; SpringBoard, statusbar/DisplayPresentSay.h)
#define MSBD_DISPLAY_CHANGED "com.besiktasliseba.macstatusbar.display.present.changed"
#define MSBD_DISPLAY_HOLD 3.0

typedef struct {
    bool there;      // what is said
    bool away;       // no display now, the time runs
    double since;    // ... since when
} MSBDDisplayPresence;

// A display came or went, or the look that was asked for is due. external: the screens that are not the iPad's; now: a clock in seconds that only
// goes forward. The answer: in how many seconds to look again (0: no look needed, the next connect or disconnect says it).
static inline double MSBDDisplayPresenceLook(MSBDDisplayPresence *p, int external, double now) {
    if (external > 0) { p->there = true; p->away = false; return 0; }
    if (!p->there) { p->away = false; return 0; }
    if (!p->away) { p->away = true; p->since = now; }
    double left = MSBD_DISPLAY_HOLD - (now - p->since);
    if (left > 0.02) return left;
    p->there = false; p->away = false;
    return 0;
}
// SpringBoard starts again with the word of the one before still said: a display that was there counts as there, and the 3 seconds run from the first
// look that finds none (its screen comes a moment after the start), so the row does not blink.
static inline MSBDDisplayPresence MSBDDisplayPresenceStart(uint64_t said) {
    MSBDDisplayPresence p = { said == 1, false, 0 };
    return p;
}
// The row in Settings' list: there exactly while the word says so (0: nothing said yet, SpringBoard's part off or the stock status bar).
static inline bool MSBDDisplayRowWanted(uint64_t word) { return word == 1; }
// Settings' list as it is, and the word: 1 = the row comes, -1 = it goes, 0 = nothing to do (the list is not built again).
static inline int MSBDDisplayRowChange(bool shown, uint64_t word) { bool w = MSBDDisplayRowWanted(word); return w == shown ? 0 : w ? 1 : -1; }
// The open page closes when the display it was opened for goes. A page opened with none there (an old link) stays: it says how to connect one.
static inline bool MSBDDisplayPageCloses(bool seenThere, uint64_t word) { return seenThere && !MSBDDisplayRowWanted(word); }

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#import <notify.h>
#import <unistd.h>
static inline uint64_t MSBDDisplayWord(void) {
#if DEBUG
    if (access("/tmp/msb-fakedisplay", F_OK) == 0) return 1;   // (debug: as if a display were connected)
    if (access("/tmp/msb-nodisplay", F_OK) == 0) return 0;     // (debug: as if none were)
#endif
    static int token = 0;
    if (!token && notify_register_check(MSBD_DISPLAY_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    uint64_t v = 0;
    if (token) notify_get_state(token, &v);
    return v;
}
static inline BOOL MSBDDisplayThere(void) { return MSBDDisplayRowWanted(MSBDDisplayWord()); }
#endif
