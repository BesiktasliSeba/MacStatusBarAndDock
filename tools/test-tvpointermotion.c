// test-tvpointermotion.c -- see test-tvpointermotion.sh. What msbdtvpointer (tvpointerhelper/main.c, its real code) makes of the events of a mouse or trackpad on a
// display that stands turned: real events of the Mac's own IOKit go through its filter; what it sends is caught instead of sent.
#define main tvpointer_main
#define IOHIDEventSystemClientDispatchEvent TSend
#include "../tvpointerhelper/main.c"
#undef main
#include <math.h>
#include <sys/wait.h>
extern void IOHIDEventSetTimeStamp(IOHIDEventRef, uint64_t);
extern IOHIDEventRef IOHIDEventCreateScrollEvent(CFAllocatorRef, uint64_t, double, double, double, uint32_t);
static IOHIDEventRef gSent; static int gSends, gBad; static uint64_t gSentAt;
void TSend(IOHIDEventSystemClientRef c, IOHIDEventRef e) { (void)c; gSentAt = Ns(mach_absolute_time()); gSends++; if (gSent) CFRelease(gSent); gSent = (IOHIDEventRef)CFRetain(e); }
static void Check(int ok, const char *what) { if (!ok) gBad++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static int Kids(IOHIDEventRef e, int type) { CFArrayRef a = IOHIDEventGetChildren(e); int n = 0; for (CFIndex i = 0; a && i < CFArrayGetCount(a); i++) n += type < 0 || IOHIDEventGetType((IOHIDEventRef)CFArrayGetValueAtIndex(a, i)) == type; return n; }
static MSBDTVPt Motion(IOHIDEventRef e) { return (MSBDTVPt){ IOHIDEventGetFloatValue(e, X), IOHIDEventGetFloatValue(e, Y) }; }
static IOHIDEventRef Kid(IOHIDEventRef e) { CFArrayRef a = IOHIDEventGetChildren(e); for (CFIndex i = 0; a && i < CFArrayGetCount(a); i++) if (IOHIDEventGetType((IOHIDEventRef)CFArrayGetValueAtIndex(a, i)) == POINTER) return (IOHIDEventRef)CFArrayGetValueAtIndex(a, i); return NULL; }
static uint64_t gAt = 1000;
// a mouse's event as iPadOS has it: the hand's motion, in a child the motion with the pointer's speed; a button that goes down, a wheel
static IOHIDEventRef Mouse(double x, double y, double fast, uint32_t down, uint32_t was, double wheel, uint32_t flags) {
    IOHIDEventRef e = IOHIDEventCreateRelativePointerEvent(NULL, ++gAt, x, y, 0, down, was, flags); IOHIDEventSetSenderID(e, 0x520);
    if (x != 0 || y != 0) { IOHIDEventRef k = IOHIDEventCreateRelativePointerEvent(NULL, gAt, x * fast, y * fast, 0, down, down, 0); IOHIDEventAppendEvent(e, k, 0); CFRelease(k); }
    if (wheel != 0) { IOHIDEventRef k = IOHIDEventCreateScrollEvent(NULL, gAt, 0, wheel, 0, 0); IOHIDEventAppendEvent(e, k, 0); CFRelease(k); }
    return e;
}
static int Uses(int page, int use, int page1, int use1, int page2, int use2) {   // (a device by its primary usage and two uses, as the list has them)
    int v[6] = { page, use, page1, use1, page2, use2 }; CFNumberRef n[6]; for (int i = 0; i < 6; i++) n[i] = CFNumberCreate(NULL, kCFNumberIntType, &v[i]);
    CFStringRef k[2] = { CFSTR("DeviceUsagePage"), CFSTR("DeviceUsage") }; CFDictionaryRef d[2];
    for (int i = 0; i < 2; i++) d[i] = CFDictionaryCreate(NULL, (const void **)k, (const void **)&n[2 + 2 * i], 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFArrayRef a = CFArrayCreate(NULL, (const void **)d, 2, &kCFTypeArrayCallBacks); return Other(n[0], n[1], a);
}
static int Near(double a, double b) { return fabs(a - b) < 1e-3; }
static int Both(IOHIDEventRef e, int turn) {   // (the mouse's own and what was sent, added up as iPadOS does: the turned motion, in both its values)
    if (!gSent || !Kid(gSent)) return 0;
    MSBDTVPt d = Motion(e), k = Motion(Kid(e)), s = Motion(gSent), t = Motion(Kid(gSent)), q = MSBDTVMotionToPanel(turn, d), r = MSBDTVMotionToPanel(turn, k);
    return Near(d.x + s.x, q.x) && Near(d.y + s.y, q.y) && Near(k.x + t.x, r.x) && Near(k.y + t.y, r.y);
}
int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0); gMoved = dispatch_semaphore_create(0); gLiveTok = 0;
    static const double way[8][2] = { { 6, 0 }, { -6, 0 }, { 0, 5 }, { 0, -5 }, { 3.25, 7 }, { -4, 2.5 }, { 1, -1 }, { -9, -9 } };
    int held = 0, right = 1, again = 1, clean = 1;
    for (gTurn = 1; gTurn <= 3; gTurn++) for (int i = 0; i < 8; i++) {
        int n = gSends; IOHIDEventRef e = Mouse(way[i][0], way[i][1], 1.6, 0, 0, 0, 0);
        held += Filter(NULL, NULL, NULL, e); right &= gSends == n + 1 && Both(e, gTurn);
        clean &= IOHIDEventGetType(gSent) == POINTER && Kids(gSent, -1) == 1 && IOHIDEventGetSenderID(gSent) == 0x520 && IOHIDEventGetTimeStamp(gSent) == IOHIDEventGetTimeStamp(e);
        IOHIDEventRef own = (IOHIDEventRef)CFRetain(gSent); held += Filter(NULL, NULL, NULL, own); again &= gSends == n + 1; CFRelease(own); CFRelease(e);
    }
    Check(right, "8 directions on 3 turns: the mouse's motion and what is sent beside it are the turned motion, raw and with the pointer's speed");
    Check(held == 0, "  ... and no event is ever held back");
    Check(clean, "  ... what is sent is one motion of the same mouse at the same time, nothing else");
    Check(again, "  ... it comes by again and is left alone");
    int once = 1;   // (another program gives an event back with its old time: the mouse's own, or what was sent beside it, again and again)
    for (gTurn = 1; gTurn <= 3; gTurn++) {
        int m = gSends; IOHIDEventRef b = Mouse(6, 1, 1.6, 0, 0, 0, 0); held += Filter(NULL, NULL, NULL, b); held += Filter(NULL, NULL, NULL, b); CFRelease(b);
        for (int i = 0; i < 40; i++) { b = (IOHIDEventRef)CFRetain(gSent); held += Filter(NULL, NULL, NULL, b); CFRelease(b); } once &= gSends == m + 1;
    }
    Check(once && held == 0, "  ... and however often one of them is given back by another program: turned once");
    pid_t kid = fork();   // (given back with a new time, as if the hand had moved so: the program ends before the pointer flies off)
    if (!kid) { gTurn = 1; IOHIDEventRef b = Mouse(6, 1, 1.6, 0, 0, 0, 0); for (int i = 0; i < 8; i++) { Filter(NULL, NULL, NULL, b); IOHIDEventSetTimeStamp(gSent, ++gAt); b = (IOHIDEventRef)CFRetain(gSent); } _exit(9); }
    int st = 0; waitpid(kid, &st, 0); Check(kid > 0 && WIFEXITED(st) && WEXITSTATUS(st) == 0, "  ... given back as a new motion: the program ends, pointeruid goes on");
    int many = Uses(1, 6, 1, 6, 1, 2) + Uses(1, 6, 1, 6, 1, 1), none = Uses(1, 6, 1, 6, 12, 1) + Uses(1, 2, 1, 6, 1, 2) + Uses(1, 1, 1, 2, 1, 1) + Uses(13, 4, 13, 4, 13, 2) + Other(NULL, NULL, NULL);
    IONotificationPortRef port = IONotificationPortCreate(0); mach_port_t list = DevicesFrom(port); int here = OtherIn(list); printf("      (this Mac has %d such device%s)\n", here, here == 1 ? "" : "s");
    Check(many == 2 && none == 0 && list, "a keyboard with a mouse in the same device: iPadOS has it, the filter does not; a plain keyboard, a mouse with keys, a touch screen: no matter");
    gTurn = 1; int n = gSends; IOHIDEventRef e = Mouse(4, 0, 2, 1, 0, 3, 0);   // (the button goes down while the mouse moves and the wheel turns)
    int h = Filter(NULL, NULL, NULL, e); Check(!h && gSends == n + 1 && Both(e, 1) && Kids(e, 2) == 1 && Kids(gSent, 2) == 0 && Kids(gSent, 6) == 0, "a click and the wheel in the same event: counted once, only the motion gets something beside it");
    h = Filter(NULL, NULL, NULL, gSent); CFRelease(e);
    n = gSends; e = Mouse(0, 0, 1, 1, 0, 0, 0); h = Filter(NULL, NULL, NULL, e); CFRelease(e); e = Mouse(0, 0, 1, 1, 1, 2, 0); h |= Filter(NULL, NULL, NULL, e); CFRelease(e);
    Check(!h && gSends == n, "a click or the wheel alone: nothing sent");
    n = gSends; e = Mouse(5, 5, 1, 0, 0, 0, 1); h = Filter(NULL, NULL, NULL, e); CFRelease(e); Check(!h && gSends == n, "a place on the screen instead of a motion: nothing sent");
    gTurn = 0; n = gSends; e = Mouse(5, 5, 1, 0, 0, 0, 0); h = Filter(NULL, NULL, NULL, e); CFRelease(e); Check(!h && gSends == n, "the pointer on the iPad: nothing sent");
    gTurn = 1; char name[80]; snprintf(name, sizeof name, "lab.t520.beat.%d", getpid()); int after = 1; notify_register_check(name, &gBeatTok);   // (the next picture starts in 0.2 ms)
    for (int i = 0; i < 20; i++) { uint64_t every = 16683000, start = Ns(mach_absolute_time()) + 200000; notify_set_state(gBeatTok, ((start - every) & ((1ull << 38) - 1)) << 26 | every); n = gSends;
        e = Mouse(3, 1, 1, 0, 0, 0, 0); h = Filter(NULL, NULL, NULL, e); after &= !h && gSends == n + 1 && gSentAt >= start + 100000; CFRelease(e); }
    Check(after, "a motion that would fall on the start of a picture goes after it, whole");
    return gBad != 0;
}
