// TVDesktopRule.h -- the desktop's icons and sticky notes on an external display: which desktop shows an item, and what a display keeps of its own.
// Plain C and a small Foundation part; tested on the Mac (tools/test-tvdesktop.sh).
//
// One Desktop folder, as before. Each icon is on one desktop: an item a display owns shows on that display while its desktop is up, and on the iPad
// when it is not (unplugged, the switch off) -- its place on the display kept for the next time. Everything else is the iPad's. The drives (the iPad,
// connected drives) are nobody's: every desktop shows them. A sticky note made on a display lives on that display only; it is never shown on the
// iPad by itself (the iPad lists such notes in one menu row and can take one over).
//
// What a display keeps is one record in the displays' own store (common/DisplayPrefs.h, the domain the registry keeps each display's settings in),
// under "<display>/desktop": not a setting's override (those are "<display>/<part>/<key>"), so it never makes a display count as customised, and it
// goes when the display is forgotten. The iPad's own record (the desktop's `places`) is never written for a display's desktop.
#ifndef MSBD_TV_DESKTOP_RULE_H
#define MSBD_TV_DESKTOP_RULE_H
#include <math.h>
#include <stdio.h>
#include <string.h>
#include "DisplayPrefs.h"

#define MSBD_TVDESK_RECORD "desktop"     // ("<display>/desktop": { items: { name: [fx, fy] }, hidden: [name], home: { name: [fx, fy] } })
#define MSBD_TVDESK_ITEMS "items"
#define MSBD_TVDESK_HIDDEN "hidden"
#define MSBD_TVDESK_HOME "home"         // ({ name: [fx, fy] }: where an item of the display was on the iPad, for when it is back there)
#define MSBD_TVDESK_MAX 400              // (icons one display keeps at most)
#define MSBD_TVDESK_NAME_MAX 255         // (a file name's bytes)
#define MSBD_TVDESK_NOTE_KEY "display"   // (a sticky note's own key: the display it lives on; none: the iPad. Releases before this one keep the key.)
#define MSBD_TVDESK_CLAIM_TIME 3.0       // (seconds after New Folder / New Text File on a display in which the new item is that display's)

static inline int MSBDTVDeskHas(const char *s) { return s && *s; }

// Does the desktop that asks show this item? owner: the display that owns it ("" or NULL: none). ownerUp: that display's desktop is up now.
// viewer: the display whose desktop asks ("" or NULL: the iPad's).
static inline int MSBDTVDeskItemShows(const char *owner, int ownerUp, const char *viewer) {
    int owned = MSBDTVDeskHas(owner);
    if (MSBDTVDeskHas(viewer)) return owned && ownerUp && strcmp(owner, viewer) == 0;   // (a display: what it owns, nothing else)
    return !(owned && ownerUp);                                                         // (the iPad: everything no desktop that is up shows)
}
// The iPad's own record (places, Hide Name) forgets an icon that its desktop does not list -- it is gone from the folder. Never one that is on a
// display: the file is still there, and with the feature off, on another engine or in an older version nobody else knows where it was.
static inline int MSBDTVDeskIPadForgets(int listed, const char *owner) { return !listed && !MSBDTVDeskHas(owner); }
// A name a display can own: a file's name in the Desktop folder. The drives' keys ("/ipad", "/volume/...") are every desktop's.
static inline int MSBDTVDeskCanOwn(const char *name) {
    return MSBDTVDeskHas(name) && name[0] != '/' && !strchr(name, '/') && strlen(name) <= MSBD_TVDESK_NAME_MAX;
}
// Is a place kept in the display's record? A file's always (that is what makes it the display's). A drive's only once it was moved there by
// hand: where the first pass puts it (the top right) is not a choice and is worked out again each time.
static inline int MSBDTVDeskKeeps(const char *name, int movedByHand) {
    if (!MSBDTVDeskHas(name) || strlen(name) > MSBD_TVDESK_NAME_MAX) return 0;
    return name[0] == '/' ? (movedByHand ? 1 : 0) : (strchr(name, '/') ? 0 : 1);
}
// A new item right after New Folder / New Text File on a display is that display's: unknown to both desktops, within the claim time.
static inline int MSBDTVDeskClaimsNew(double now, double madeAt, int knownToIPad, int knownToDisplay) {
    return madeAt > 0.0 && now >= madeAt && now - madeAt <= MSBD_TVDESK_CLAIM_TIME && !knownToIPad && !knownToDisplay;
}
// A place: two shares of the desktop's free area.
static inline int MSBDTVDeskShareOK(double f) { return isfinite(f) && f >= 0.0 && f <= 1.0; }

// A sticky note: on the display it names, and only there; no display, the iPad's.
static inline int MSBDTVDeskNoteShows(const char *noteDisplay, const char *viewer) {
    if (!MSBDTVDeskHas(noteDisplay)) return !MSBDTVDeskHas(viewer);
    return MSBDTVDeskHas(viewer) && strcmp(noteDisplay, viewer) == 0;
}
// ... and the iPad's menu row "Notes on Other Displays" lists it when it names a display (connected now or not).
static inline int MSBDTVDeskNoteElsewhere(const char *noteDisplay) { return MSBDTVDeskHas(noteDisplay); }

// "<display>/desktop" into out: its length, or 0 when the display key is not one the store takes.
static inline size_t MSBDTVDeskRecordKey(char *out, size_t n, const char *display) {
    if (out && n) out[0] = 0;
    if (!out || !MSBDDispKeyValid(display)) return 0;
    size_t len = strlen(display) + 1 + strlen(MSBD_TVDESK_RECORD);
    if (len + 1 > n) return 0;
    snprintf(out, n, "%s/%s", display, MSBD_TVDESK_RECORD);
    return len;
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
// The items of a stored record, made safe: name -> @[fx, fy], names a display may keep, shares 0..1, at most MSBD_TVDESK_MAX (by name order, so
// the same ones every time).
static inline NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *MSBDTVDeskItemsRead(id record) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    id items = [record isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)record)[@MSBD_TVDESK_ITEMS] : nil;
    if (![items isKindOfClass:[NSDictionary class]]) return out;
    for (id k in [[(NSDictionary *)items allKeys] sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
        return [[a description] compare:[b description]]; }]) {
        if (out.count >= MSBD_TVDESK_MAX) break;
        NSArray *p = ((NSDictionary *)items)[k];
        if (![k isKindOfClass:[NSString class]] || ![p isKindOfClass:[NSArray class]] || p.count != 2) continue;
        if (!MSBDTVDeskKeeps([(NSString *)k UTF8String], 1)) continue;
        if (![p[0] isKindOfClass:[NSNumber class]] || ![p[1] isKindOfClass:[NSNumber class]]) continue;
        if (!MSBDTVDeskShareOK([p[0] doubleValue]) || !MSBDTVDeskShareOK([p[1] doubleValue])) continue;
        out[k] = @[@([p[0] doubleValue]), @([p[1] doubleValue])];
    }
    return out;
}
// ... and the names whose own Hide Name was chosen there.
static inline NSMutableSet<NSString *> *MSBDTVDeskHiddenRead(id record) {
    NSMutableSet *out = [NSMutableSet set];
    id h = [record isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)record)[@MSBD_TVDESK_HIDDEN] : nil;
    if (![h isKindOfClass:[NSArray class]]) return out;
    for (id n in (NSArray *)h) if ([n isKindOfClass:[NSString class]] && MSBDTVDeskKeeps([(NSString *)n UTF8String], 1) && out.count < MSBD_TVDESK_MAX) [out addObject:n];
    return out;
}
// The record to store: the places a display keeps (movedDrives: the drives' keys moved by hand) and the hidden names. nil: nothing to keep, the
// record is removed.
static inline NSDictionary *MSBDTVDeskRecordBuild(NSDictionary<NSString *, NSArray<NSNumber *> *> *places, NSSet<NSString *> *movedDrives, NSSet<NSString *> *hidden) {
    NSMutableDictionary *items = [NSMutableDictionary dictionary];
    for (NSString *n in [[places allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        if (items.count >= MSBD_TVDESK_MAX) break;
        NSArray *p = places[n];
        if (p.count != 2 || !MSBDTVDeskShareOK([p[0] doubleValue]) || !MSBDTVDeskShareOK([p[1] doubleValue])) continue;
        if (!MSBDTVDeskKeeps(n.UTF8String, [movedDrives containsObject:n] ? 1 : 0)) continue;
        items[n] = @[@([p[0] doubleValue]), @([p[1] doubleValue])];
    }
    NSMutableArray *hid = [NSMutableArray array];
    for (NSString *n in [[hidden allObjects] sortedArrayUsingSelector:@selector(compare:)]) if (MSBDTVDeskKeeps(n.UTF8String, 1) && hid.count < MSBD_TVDESK_MAX) [hid addObject:n];
    if (!items.count && !hid.count) return nil;
    return hid.count ? @{@MSBD_TVDESK_ITEMS: items, @MSBD_TVDESK_HIDDEN: hid} : @{@MSBD_TVDESK_ITEMS: items};
}
// Where the display's items were on the iPad: name -> @[fx, fy], only for an item the record has. (The iPad's own record keeps its place too.)
static inline NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *MSBDTVDeskHomeRead(id record) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    id home = [record isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)record)[@MSBD_TVDESK_HOME] : nil;
    if (![home isKindOfClass:[NSDictionary class]]) return out;
    NSDictionary *items = MSBDTVDeskItemsRead(record);
    for (id k in (NSDictionary *)home) {
        NSArray *p = ((NSDictionary *)home)[k];
        if (![k isKindOfClass:[NSString class]] || !items[k] || !MSBDTVDeskCanOwn([(NSString *)k UTF8String])) continue;
        if (![p isKindOfClass:[NSArray class]] || p.count != 2 || ![p[0] isKindOfClass:[NSNumber class]] || ![p[1] isKindOfClass:[NSNumber class]]) continue;
        if (!MSBDTVDeskShareOK([p[0] doubleValue]) || !MSBDTVDeskShareOK([p[1] doubleValue])) continue;
        out[k] = @[@([p[0] doubleValue]), @([p[1] doubleValue])];
    }
    return out;
}
// ... put into a built record (nil stays nil: a display that keeps nothing keeps no homes either; none to keep: the record as it is).
static inline NSDictionary *MSBDTVDeskRecordWithHome(NSDictionary *record, NSDictionary<NSString *, NSArray<NSNumber *> *> *home) {
    if (!record) return nil;
    NSMutableDictionary *with = [record mutableCopy];
    with[@MSBD_TVDESK_HOME] = home ?: @{};
    NSDictionary *kept = MSBDTVDeskHomeRead(with);
    if (!kept.count) return record;
    with[@MSBD_TVDESK_HOME] = kept;
    return with;
}
// A note's display: the key it names when that is a display key the store takes, else nil (the iPad's note).
static inline NSString *MSBDTVDeskNoteDisplay(id note) {
    id d = [note isKindOfClass:[NSDictionary class]] ? ((NSDictionary *)note)[@MSBD_TVDESK_NOTE_KEY] : nil;
    return [d isKindOfClass:[NSString class]] && MSBDDispKeyValid([(NSString *)d UTF8String]) ? d : nil;
}
static inline BOOL MSBDTVDeskNoteOn(id note, NSString *viewer) { return MSBDTVDeskNoteShows(MSBDTVDeskNoteDisplay(note).UTF8String, viewer.UTF8String) != 0; }
#endif
#endif
