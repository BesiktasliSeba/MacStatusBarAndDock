// NotifyCache.h -- a Darwin notify state kept in the process, read from notifyd once per change instead of at every use (1.8.9.3).
// Plain C (with blocks): tools/test-notifycache.sh runs it against this Mac's own notifyd; tools/test-hookdiet.sh runs the parts that use it.
// Why: notify_get_state is a synchronous Mach message to notifyd at every call (measured on the Mac, macOS 15: exactly 1 message and ~20 us a
// read). The Mac pointer read SpringBoard's three states that way on every pointer update and every position iPadOS
// asked while it rests on a target (up to 120 a second), TabMute and BrightnessKey their switch on every key.
// How: a word is read when its writer says it changed, not when it is used. The writer sets the state, then posts a note; the reader watches that
// note (notify_register_dispatch) and reads the word again there. Between notes the value read last is the answer, with no message.
//  - MSBDNotifyWordOpen: the word's token (notify_register_check; 0 when it could not be had, then the word stays 0).
//  - MSBDNotifyWordRead: reads it now (one message): once the note is watched, and from the note's handler.
//  - MSBDNotifyWordValue: the value read last (no message).
//  - MSBDNotifyWordWatch: opens the word, watches the note (on the queue given; the word read again first, then the handler), then reads it:
//    a change after the watch began is always seen. Returns whether the note is watched; a reader whose watch failed reads each time
//    (MSBDNotifyWordLive), as before.
// Only for a state whose every writer posts the watched note after setting it.
#ifndef MSBD_NOTIFY_CACHE_H
#define MSBD_NOTIFY_CACHE_H
#include <notify.h>
#include <stdint.h>
#include <dispatch/dispatch.h>
#include <string.h>

typedef struct { int token; int watched; volatile uint64_t value; } MSBDNotifyWord;

static inline int MSBDNotifyWordOpen(MSBDNotifyWord *w, const char *name) {
    if (!w || !name) return 0;
    if (w->token) return 1;
    int t = 0;
    if (notify_register_check(name, &t) != NOTIFY_STATUS_OK) return 0;
    w->token = t;
    return 1;
}
static inline uint64_t MSBDNotifyWordRead(MSBDNotifyWord *w) {
    if (!w || !w->token) return 0;
    uint64_t v = 0;
    if (notify_get_state(w->token, &v) == NOTIFY_STATUS_OK) w->value = v;
    return w->value;
}
static inline uint64_t MSBDNotifyWordValue(const MSBDNotifyWord *w) { return w ? w->value : 0; }
// The value: kept while the note is watched, read from notifyd otherwise (no watch: the old way, one message).
static inline uint64_t MSBDNotifyWordLive(MSBDNotifyWord *w) { return w && w->watched ? w->value : MSBDNotifyWordRead(w); }
// (A word watched on its own name is read through the watch's own token: one registration with notifyd, not two; the handler reads through the
//  token it is given, so it never waits for w->token. A separate note: the word's own check token, MSBDNotifyWordOpen.)
static inline int MSBDNotifyWordWatch(MSBDNotifyWord *w, const char *name, const char *note, dispatch_queue_t q, void (^changed)(uint64_t value)) {
    if (!w || !name) return 0;
    int own = !note || strcmp(note, name) == 0;
    if (!own && !MSBDNotifyWordOpen(w, name)) return 0;
    int t = 0;
    w->watched = notify_register_dispatch(own ? name : note, &t, q, ^(int token) {
        uint64_t v = 0;
        if (own && notify_get_state(token, &v) == NOTIFY_STATUS_OK) w->value = v;
        else v = MSBDNotifyWordRead(w);
        if (changed) changed(v);
    }) == NOTIFY_STATUS_OK;
    if (own) {
        if (w->watched && !w->token) w->token = t;
        else if (!w->watched && !MSBDNotifyWordOpen(w, name)) return 0;   // (no watch: a check token, read each time)
    }
    MSBDNotifyWordRead(w);   // (after the watch began: a change from here on reads it again)
    return w->watched;
}
#endif
