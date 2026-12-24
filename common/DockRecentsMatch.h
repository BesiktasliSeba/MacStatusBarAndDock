// The Dock's recents: do the icons in its list still belong to the apps SpringBoard's model says it shows? Pure rules (tools/test-dockrecentsmatch.sh).
//
// SpringBoard keeps the two in step change by change: the model tells the Dock "put in at 2", "take out at 1", "moved to 0". Taking out goes by the place
// alone and at once; putting in and moving go by the app's icon, are skipped without a word when the app has none (just deleted, or just installed), and are
// parked while a full-screen app is in front. So one skipped change shifts every later one: an app whose move was still parked when it was deleted kept its
// (blank) icon, and its neighbour's was taken out instead, until the next respring.
#ifndef MSBD_DOCK_RECENTS_MATCH_H
#define MSBD_DOCK_RECENTS_MATCH_H
#include <stdbool.h>
#include <string.h>

typedef enum { MSBDDockRecentsSame = 0, MSBDDockRecentsLater, MSBDDockRecentsReload } MSBDDockRecentsState;

static inline bool MSBDDockRecentsHas(const char *const *list, int n, const char *name) {
    for (int i = 0; i < n; i++) if (!strcmp(list[i], name)) return true;
    return false;
}
// want: the shown apps' icons in order (an app without an icon left out); have: the list's; room: how many the list takes (0: not known); parked: changes
// SpringBoard still keeps back; busy: a full-screen transition or an icon's fade is running.
static inline MSBDDockRecentsState MSBDDockRecentsLook(const char *const *want, int wants, const char *const *have, int haves, int room, int parked, bool busy) {
    if (busy) return MSBDDockRecentsLater;   // (its end changes the list itself)
    for (int i = 0; i < haves; i++) if (!MSBDDockRecentsHas(want, wants, have[i])) return MSBDDockRecentsReload;   // (taking out is never parked: a stranger is a leftover)
    if (parked > 0) return MSBDDockRecentsLater;   // (one that is missing or in another place can still be on its way)
    if (room > 0 && wants > room) wants = room;
    if (wants != haves) return MSBDDockRecentsReload;
    for (int i = 0; i < wants; i++) if (strcmp(want[i], have[i])) return MSBDDockRecentsReload;
    return MSBDDockRecentsSame;
}
#define kMSBDDockRecentsLookAfter 0.6   // s after a change: after the fades (0.25 s) and our own run of the parked changes (0.2 s)
#define kMSBDDockRecentsLooks 12        // then every 0.5 s, 6 s at most: the next change asks again
#endif
