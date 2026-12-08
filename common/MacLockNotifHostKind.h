// MacLockNotifHostKind.h -- Group Notifications by App: which host an iPadOS gets, and when a host counts as dead (F50R, 1.8.9.6). Pure C, no
// classes: included by common/MacLockNotifModel.h (MacLockScreen.x, the tests) and by the hosts' own files (macsettings/MacLockNotifHost18.m).
#pragma once
#include <objc/objc.h>

// The strip's host per iPadOS (F50R, 1.8.9.6; macsettings/MacLockNotifHost.h): 15-17 the adjunct list's stack view (1.8.9.5's host, proven on
// iPadOS 15.6.1, 16.7.7 and 17.5.1). Any other version: none = the part is unavailable. 1.8.9.6: iPadOS 18 gets none too: its host, an item of
// the notification list itself (kMLNotifHost18, macsettings/MacLockNotifHost18.m: iPadOS 18.5 shows the adjunct list's items in the list, so its
// stack view is never in a window), did not show the strip on iPadOS 18.5, so there the notifications stay in iPadOS's own list and the Lock
// Screen page has no Group Notifications by App row (MLNotifGroupsOffered below: common/OwnPageRows.h, the Lock Screen page).
enum { kMLNotifHostNone = 0, kMLNotifHostStack = 1, kMLNotifHost18 = 2 };
static inline int MLNotifHostKindForOS(int major) {
    if (major >= 15 && major <= 17) return kMLNotifHostStack;
    return kMLNotifHostNone;
}
// Whether this iPadOS offers Group Notifications by App at all (a host for it): else its Settings row and footer words are left out.
static inline BOOL MLNotifGroupsOffered(long major) { return major >= 0 && major <= 64 && MLNotifHostKindForOS((int)major) != kMLNotifHostNone; }
// Host dead: the strip was mounted for a whole Cover Sheet appearance but its host never had it alive (in a live window on the main screen, laid
// out, usable). Nothing is withheld meanwhile (the fail-open rule); after MLS_NOTIF_HOST_DEAD_LIMIT such appearances in a row the part stands
// down for this SpringBoard life (kMLWhyHost: logged once, Settings says so), so a host an iPadOS change breaks shows up instead of doing nothing.
#define MLS_NOTIF_HOST_DEAD_LIMIT 2
static inline BOOL MLNotifHostStandsDown(int deadAppearances) { return deadAppearances >= MLS_NOTIF_HOST_DEAD_LIMIT; }
// An appearance shorter than MLS_NOTIF_HOST_MIN_SHOWN s gives no verdict either (a wake and sleep at once: iPadOS may not have laid the list out).
#define MLS_NOTIF_HOST_MIN_SHOWN 2.0
// One appearance's end: the next count of dead appearances in a row (alive once = 0 again; not mounted, nothing to group, or too short = no verdict).
static inline int MLNotifHostDeadNext(int dead, BOOL mountedThisAppearance, BOOL aliveThisAppearance, BOOL hadGroups, double shownSeconds) {
    if (!mountedThisAppearance || !hadGroups || !(shownSeconds >= MLS_NOTIF_HOST_MIN_SHOWN)) return dead;
    return aliveThisAppearance ? 0 : dead + 1;
}
