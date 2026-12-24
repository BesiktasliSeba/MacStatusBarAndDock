// msbdtvpointer -- way 1 of common/TVTurnPointer.h: turns the motion of mice and trackpads while the pointer is on an extended display that stands turned
// (Settings > Displays > Rotation, iPadOS 16 to 18), before iPadOS lays it on the panel. An ordinary client of iPadOS's own event system, as AssistiveTouch
// is one: nothing is loaded into another process.
//  - Only mice and trackpads (generic desktop, mouse and pointer) come by here; keyboards, touch, the Pencil and the iPad's buttons never do.
//  - It holds no event back: it only sends beside a motion what is missing to the turned one.
//  - It keeps and writes no event: only counts, and in debug builds alone they are printed.
//  - No daemon: the root helper starts it when SpringBoard asks (macsettings/sshtoggled/TVPointer.h) and ends it with the turned display, the unlocked iPad,
//    SpringBoard or itself. It ends by itself when either of the two ends, when an event keeps it for longer than MSBD_TURN_STUCK, when its own events no
//    longer come back to it or come back as new ones, and when a device is connected that is a mouse for iPadOS but not for this filter (a keyboard with a
//    touchpad in one device). pointeruid then goes on by itself (way 0).
//  - Still mouse: no wakeup.
// usage: msbdtvpointer run SECONDS SPRINGBOARD-PID    (SECONDS 0: no limit)
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <mach/mach_time.h>
#include <notify.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "../common/TVTurnPointer.h"
#define MSBD_TURN_STUCK 0.1

typedef struct __IOHIDEvent *IOHIDEventRef; typedef struct __Client *IOHIDEventSystemClientRef; typedef struct __Service *IOHIDServiceClientRef;
typedef Boolean (*FilterCallback)(void *target, void *refcon, void *sender, IOHIDEventRef event);
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef);
extern void IOHIDEventSystemClientSetMatchingMultiple(IOHIDEventSystemClientRef, CFArrayRef);
extern void IOHIDEventSystemClientScheduleWithRunLoop(IOHIDEventSystemClientRef, CFRunLoopRef, CFStringRef);
extern void IOHIDEventSystemClientRegisterEventFilterCallbackWithPriority(IOHIDEventSystemClientRef, int, FilterCallback, void *, void *);
extern void IOHIDEventSystemClientDispatchEvent(IOHIDEventSystemClientRef, IOHIDEventRef);
extern int IOHIDEventGetType(IOHIDEventRef); extern uint64_t IOHIDEventGetTimeStamp(IOHIDEventRef); extern CFArrayRef IOHIDEventGetChildren(IOHIDEventRef);
extern double IOHIDEventGetFloatValue(IOHIDEventRef, uint32_t); extern uint32_t IOHIDEventGetEventFlags(IOHIDEventRef);
extern CFIndex IOHIDEventGetIntegerValue(IOHIDEventRef, uint32_t); extern uint64_t IOHIDEventGetSenderID(IOHIDEventRef); extern void IOHIDEventSetSenderID(IOHIDEventRef, uint64_t);
extern IOHIDEventRef IOHIDEventCreateRelativePointerEvent(CFAllocatorRef, uint64_t, double, double, double, uint32_t, uint32_t, uint32_t); extern void IOHIDEventAppendEvent(IOHIDEventRef, IOHIDEventRef, uint32_t);
typedef struct IONotificationPort *IONotificationPortRef;   // (the system's list of devices, only read)
extern IONotificationPortRef IONotificationPortCreate(mach_port_t); extern CFRunLoopSourceRef IONotificationPortGetRunLoopSource(IONotificationPortRef); extern CFMutableDictionaryRef IOServiceMatching(const char *);
extern kern_return_t IOServiceAddMatchingNotification(IONotificationPortRef, const char *, CFDictionaryRef, void (*)(void *, mach_port_t), void *, mach_port_t *);
extern mach_port_t IOIteratorNext(mach_port_t); extern kern_return_t IOObjectRelease(mach_port_t); extern CFTypeRef IORegistryEntryCreateCFProperty(mach_port_t, CFStringRef, CFAllocatorRef, uint32_t);
#define POINTER 17
#define X 0x110000u
#define Y 0x110001u
#define BUTTONS 0x110003u

static IOHIDEventSystemClientRef gClient; static MSBDTurnOwn gOwn; static int gTurn, gLiveTok, gBeatTok;
static _Atomic double gSince; static _Atomic unsigned gSeen; static dispatch_semaphore_t gMoved; static _Atomic int gWatching;   // (the event in hand since; the watch below)
static uint64_t Ns(uint64_t ticks) { static mach_timebase_info_data_t b; if (!b.denom) mach_timebase_info(&b); return b.numer == b.denom ? ticks : (uint64_t)((double)ticks * b.numer / b.denom); }
static double Now(void) { static mach_timebase_info_data_t b; if (!b.denom) mach_timebase_info(&b); return (double)mach_absolute_time() * b.numer / b.denom / 1e9; }
#if DEBUG
static unsigned gTurned, gPassed, gWaited; static double gSpent, gMost, gHangAt, gHangFor;
static void Say(const char *why) { printf("%s: %u events of mice and trackpads, %u turned, %u passed on, %u waited for a picture; %.3f ms each, %.3f at most\n", why, atomic_load(&gSeen), gTurned, gPassed, gWaited, gTurned ? 1000 * gSpent / gTurned : 0, 1000 * gMost); fflush(stdout); }
#define COUNT(x) (x)
#else
#define Say(why) ((void)(why))
#define COUNT(x) ((void)0)
#endif
static void EndWith(int rc, const char *why) {   // (any thread)
    uint64_t live = 0; if (gLiveTok && notify_get_state(gLiveTok, &live) == NOTIFY_STATUS_OK && live == (uint64_t)getpid()) { notify_set_state(gLiveTok, 0); notify_post(MSBD_TURN_LIVE); }
    Say(why); _exit(rc);
}
static void End(const char *why) { EndWith(0, why); }
static long Of(CFTypeRef v) { long n = -1; if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberLongType, &n); return n; }
// A device with a mouse among its uses that is something else first: iPadOS moves the pointer with it, this filter never has it (TVTurnPointer.h).
static int Other(CFTypeRef page, CFTypeRef use, CFTypeRef pairs) {
    if (MSBDTurnUseIsMouse(Of(page), Of(use)) || !pairs || CFGetTypeID(pairs) != CFArrayGetTypeID()) return 0;
    for (CFIndex i = 0; i < CFArrayGetCount(pairs); i++) {
        CFDictionaryRef d = (CFDictionaryRef)CFArrayGetValueAtIndex(pairs, i); if (CFGetTypeID(d) != CFDictionaryGetTypeID()) continue;
        if (MSBDTurnUseIsMouse(Of(CFDictionaryGetValue(d, CFSTR("DeviceUsagePage"))), Of(CFDictionaryGetValue(d, CFSTR("DeviceUsage"))))) return 1;
    }
    return 0;
}
static int OtherIn(mach_port_t devices) {   // (all of them are taken from the list: only then the next new one is told)
    int other = 0;
    for (mach_port_t s; (s = IOIteratorNext(devices)); IOObjectRelease(s)) {
        CFTypeRef v[3]; CFStringRef k[3] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage"), CFSTR("DeviceUsagePairs") };
        for (int i = 0; i < 3; i++) v[i] = IORegistryEntryCreateCFProperty(s, k[i], NULL, 0);
        other += Other(v[0], v[1], v[2]); for (int i = 0; i < 3; i++) if (v[i]) CFRelease(v[i]);
    }
    return other;
}
static void Devices(void *u, mach_port_t devices) { (void)u; if (OtherIn(devices)) EndWith(MSBD_TURN_RC_OTHER, "a mouse this filter does not have"); }
static mach_port_t DevicesFrom(IONotificationPortRef port) {   // (the ones that are there, and from then on each new one by `Devices`)
    mach_port_t all = 0; return port && IOServiceAddMatchingNotification(port, "IOServiceFirstMatch", IOServiceMatching("IOHIDEventService"), Devices, NULL, &all) == KERN_SUCCESS ? all : 0;
}
static CFArrayRef Matching(void) {
    int page = 1, use[2] = { 2, 1 }; CFMutableArrayRef a = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks); CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &page);
    for (int i = 0; i < 2; i++) {
        CFNumberRef u = CFNumberCreate(NULL, kCFNumberIntType, &use[i]); const void *k[2] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage") }, *v[2] = { p, u };
        CFDictionaryRef d = CFDictionaryCreate(NULL, k, v, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks); CFArrayAppendValue(a, d); CFRelease(d); CFRelease(u);
    }
    CFRelease(p); return a;
}
// While events come, their time in here is watched from another thread: a motion that hangs would hold the pointer. The watch ends a second after the last.
static void *Watch(void *u) {
    for (;;) {
        dispatch_semaphore_wait(gMoved, DISPATCH_TIME_FOREVER);
        for (unsigned was = 0, still = 0; still < 20; ) {
            usleep(50000); double s = atomic_load(&gSince); if (s > 0 && Now() - s > MSBD_TURN_STUCK) End("an event hung");
            unsigned n = atomic_load(&gSeen); still = n == was ? still + 1 : 0; was = n;
        }
        atomic_store(&gWatching, 0);
    }
    return u;
}
static int Moves(IOHIDEventRef e) { return IOHIDEventGetType(e) == POINTER && (IOHIDEventGetFloatValue(e, X) != 0 || IOHIDEventGetFloatValue(e, Y) != 0); }
// What is missing beside one motion to the turned one: an event of its own with nothing else in it. (A click, a wheel or a finger on a trackpad is another part of
// the mouse's event: sent a second time it would count twice.)
static IOHIDEventRef Beside(IOHIDEventRef e, int turn, uint64_t at) {
    MSBDTVPt d = { IOHIDEventGetFloatValue(e, X), IOHIDEventGetFloatValue(e, Y) }, q = MSBDTVMotionBeside(turn, d); uint32_t b = (uint32_t)IOHIDEventGetIntegerValue(e, BUTTONS);
    return IOHIDEventCreateRelativePointerEvent(NULL, at, q.x, q.y, 0, b, b, 0);
}
// iPadOS adds the motions of one picture up and hands them on only when a mouse's own is among them (16.6, measured: with that one dropped, ours wait for the next
// that is not): so the mouse's event always goes on as it is, and this goes with it. Its first value is the hand's, the one in its child has the pointer's speed.
static int Turned(IOHIDEventRef e) {   // (1: what is missing is on its way)
    int t = gTurn; if (!t || !e || IOHIDEventGetType(e) != POINTER || (IOHIDEventGetEventFlags(e) & 1)) return 0;   // (flag 1: a place, not a motion)
    uint64_t at = IOHIDEventGetTimeStamp(e); if (MSBDTurnOwnIs(&gOwn, at)) return 0;
    CFArrayRef kids = IOHIDEventGetChildren(e); CFIndex n = kids ? CFArrayGetCount(kids) : 0; int moves = Moves(e);
    for (CFIndex i = 0; i < n && !moves; i++) moves = Moves((IOHIDEventRef)CFArrayGetValueAtIndex(kids, i));
    if (!moves) return 0;   // (a button, a wheel)
#if DEBUG
    double from = Now(); if (gHangAt && from > gHangAt) { gHangAt = 0; usleep((useconds_t)(gHangFor * 1e6)); }
#endif
    if (MSBDTurnOwnGone(&gOwn)) End("its own events do not come back");
    MSBDTVPt hand = { IOHIDEventGetFloatValue(e, X), IOHIDEventGetFloatValue(e, Y) }; if (MSBDTurnOwnRound(&gOwn, hand)) End("its own events come back as new ones");
    uint64_t beat = 0; if (gBeatTok) notify_get_state(gBeatTok, &beat);   // (both parts in the same picture: TVTurnPointer.h)
    uint64_t here = mach_absolute_time(), wait = MSBDTurnWait(beat, Ns(here));
    if (wait) { static double per; if (per == 0) per = 1e6 / (double)Ns(1000000); mach_wait_until(here + (uint64_t)((double)wait * per) + 1); COUNT(gWaited++); }
    IOHIDEventRef b = Beside(e, t, at); if (!b) return 0;
    IOHIDEventSetSenderID(b, IOHIDEventGetSenderID(e));   // (the mouse's: iPadOS takes a motion only from a mouse it knows)
    for (CFIndex i = 0; i < n; i++) { IOHIDEventRef k = (IOHIDEventRef)CFArrayGetValueAtIndex(kids, i), c = IOHIDEventGetType(k) == POINTER ? Beside(k, t, at) : NULL; if (c) { IOHIDEventAppendEvent(b, c, 0); CFRelease(c); } }
    MSBDTurnOwnSent(&gOwn, at, (MSBDTVPt){ IOHIDEventGetFloatValue(b, X), IOHIDEventGetFloatValue(b, Y) }); IOHIDEventSystemClientDispatchEvent(gClient, b); CFRelease(b);
#if DEBUG
    gTurned++; double s = Now() - from; gSpent += s; if (s > gMost) gMost = s;
#endif
    return 1;
}
static Boolean Filter(void *target, void *refcon, void *sender, IOHIDEventRef e) {
    (void)target; (void)refcon; (void)sender;
    if (!gTurn) { atomic_fetch_add(&gSeen, 1); COUNT(gPassed++); return false; }
    atomic_store(&gSince, Now()); atomic_fetch_add(&gSeen, 1); if (!atomic_exchange(&gWatching, 1)) dispatch_semaphore_signal(gMoved);
    if (!Turned(e)) COUNT(gPassed++);
    atomic_store(&gSince, 0); return false;   // (never held back: whatever happens here, the pointer goes on)
}
static void EndsWith(pid_t pid, const char *why) {
    if (pid < 2 || kill(pid, 0) != 0) End(why);
    dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0));
    dispatch_source_set_event_handler(s, ^{ End(why); }); dispatch_resume(s);
}
#if DEBUG   // (the lab: which services come by, a hang on purpose)
extern CFArrayRef IOHIDEventSystemClientCopyServices(IOHIDEventSystemClientRef); extern CFTypeRef IOHIDServiceClientCopyProperty(IOHIDServiceClientRef, CFStringRef);
static long Num(IOHIDServiceClientRef s, CFStringRef k) { CFTypeRef v = IOHIDServiceClientCopyProperty(s, k); long n = Of(v); if (v) CFRelease(v); return n; }
static int List(void) {
    CFArrayRef ours = Matching(); IOHIDEventSystemClientRef all = IOHIDEventSystemClientCreate(NULL), some = IOHIDEventSystemClientCreate(NULL); if (!all || !some) { printf("no client\n"); return 1; }
    IOHIDEventSystemClientSetMatchingMultiple(some, ours); CFArrayRef a = IOHIDEventSystemClientCopyServices(all), b = IOHIDEventSystemClientCopyServices(some);
    for (int pass = 0; pass < 2; pass++) {
        CFArrayRef l = pass ? a : b; printf(pass ? "every service:\n" : "through the filter:\n");
        for (CFIndex i = 0; l && i < CFArrayGetCount(l); i++) {
            IOHIDServiceClientRef s = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(l, i); char n[80] = "-"; CFTypeRef p = IOHIDServiceClientCopyProperty(s, CFSTR("Product"));
            if (p && CFGetTypeID(p) == CFStringGetTypeID()) CFStringGetCString(p, n, sizeof n, kCFStringEncodingUTF8); if (p) CFRelease(p);
            printf("  page %ld usage %ld  %s\n", Num(s, CFSTR("PrimaryUsagePage")), Num(s, CFSTR("PrimaryUsage")), n);
        }
    }
    printf("a mouse for iPadOS that the filter does not have: %d\n", OtherIn(DevicesFrom(IONotificationPortCreate(0))));
    return 0;
}
#endif
int main(int argc, char **argv) {
#if DEBUG
    if (argc > 1 && !strcmp(argv[1], "list")) return List();
    for (int i = 4; i + 2 < argc; i++) if (!strcmp(argv[i], "hang")) { gHangAt = Now() + atof(argv[i + 1]); gHangFor = atof(argv[i + 2]); }
#endif
    if (argc < 4 || strcmp(argv[1], "run")) return 2;
    double secs = atof(argv[2]);
    if (secs > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(secs * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ End("time is over"); });   // (its own queue: also when an event hangs)
    EndsWith(getppid(), "its starter ended"); EndsWith((pid_t)atoi(argv[3]), "SpringBoard ended");
    signal(SIGTERM, SIG_IGN); dispatch_source_t term = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGTERM, 0, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0)); dispatch_source_set_event_handler(term, ^{ End("told to end"); }); dispatch_resume(term);
    gid_t only = 501; if (geteuid() == 0 && (setgroups(1, &only) != 0 || setgid(501) != 0 || setuid(501) != 0)) return 5;   // (root is needed for nothing here: mobile, as AssistiveTouch)
    IONotificationPortRef port = IONotificationPortCreate(0); mach_port_t devices = DevicesFrom(port); if (!devices) return 4;
    CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port), kCFRunLoopDefaultMode); Devices(NULL, devices);
    static int hand;
    if (notify_register_check(MSBD_TURN_LIVE, &gLiveTok) != NOTIFY_STATUS_OK) return 3;
    if (notify_register_dispatch(MSBD_TURN_HAND, &hand, dispatch_get_main_queue(), ^(int t) { uint64_t w = 0; notify_get_state(t, &w); gTurn = MSBDTVTurnOf((long)w); }) != NOTIFY_STATUS_OK) return 3;
    if (notify_register_check(MSBD_TURN_BEAT, &gBeatTok) != NOTIFY_STATUS_OK) gBeatTok = 0;
    uint64_t w = 0; notify_get_state(hand, &w); gTurn = MSBDTVTurnOf((long)w);
    gMoved = dispatch_semaphore_create(0); pthread_t watch; if (pthread_create(&watch, NULL, Watch, NULL) != 0) return 6;
    struct sched_param sp = { .sched_priority = 0x3f }; pthread_setschedparam(pthread_self(), SCHED_RR, &sp);   // (as AssistiveTouch: the hand waits for this)
    gClient = IOHIDEventSystemClientCreate(NULL); if (!gClient) return 4;
    CFArrayRef m = Matching(); IOHIDEventSystemClientSetMatchingMultiple(gClient, m); CFRelease(m);
    IOHIDEventSystemClientScheduleWithRunLoop(gClient, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
    IOHIDEventSystemClientRegisterEventFilterCallbackWithPriority(gClient, 0x19, Filter, NULL, NULL);
    notify_set_state(gLiveTok, (uint64_t)getpid()); notify_post(MSBD_TURN_LIVE);
#if DEBUG
    printf("on, pid %d, turn %d, uid %d\n", getpid(), gTurn, getuid()); fflush(stdout);
#endif
    CFRunLoopRun(); return 0;
}
