// test-hookdiet.m: what each app-side part hooks, in which process, and what its switch reads cost (1.8.9.3). Built by
// test-hookdiet.sh around ONE part's real code: its .x through Theos's logos.pl, included below (HD_PART_M), built for the Mac (Mac Catalyst).
// The process plays SpringBoard, an Apple app or a third-party app (HD_PROG: getprogname, HD_BUNDLE: the main bundle's identifier); the
// Darwin states SpringBoard publishes are set before the part's constructor runs (HD_STATES: name=value,...; this process holds them, as
// SpringBoard does on the iPad) and SpringBoard's own reading of the Settings switches comes from HD_PREFS (domain:key=1,...: CFPreferences is
// answered here, never this Mac's own preferences). MSHookMessageEx acts as Substrate's (a method added on the class, or its implementation
// replaced) and keeps a list: the hooks the part installed. Then:
//  - reads: the part's switch reads, each run 200 times, with the Mach messages this process sent for them (task_info TASK_EVENTS_INFO);
//  - HD_PREFS_ON / HD_ON / HD_POST: a switch turned on as on the iPad (SpringBoard's preference changed and its prefsChanged posted, or the
//    published state set and posted), the main queue run for a moment, then the hooks and reads again.
// Output lines: "hooks <when> <n>", "hook <when> <-[Class sel]>", "read <name> <value> <messages per call>", "check <what> <ok>".
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/runtime.h>
#include <mach/mach.h>
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// ---- Substrate's hook, as it acts, with a list -------------------------------------------------------------------------------------------
#define HD_MAX 512
static char gHDHooks[HD_MAX][200];
static int gHDCount;
void MSHookMessageEx(Class cls, SEL sel, IMP hook, IMP *old);
void MSHookMessageEx(Class cls, SEL sel, IMP hook, IMP *old) {
    const char *cn = cls ? class_getName(cls) : "(no such class here)";
    if (gHDCount < HD_MAX) snprintf(gHDHooks[gHDCount++], sizeof gHDHooks[0], "%s[%s %s]", cls && class_isMetaClass(cls) ? "+" : "-", cn, sel_getName(sel));
    if (old) *old = NULL;
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    if (old) *old = method_getImplementation(m);
    if (!class_addMethod(cls, sel, hook, method_getTypeEncoding(m))) method_setImplementation(m, hook);
}

// ---- SpringBoard's preferences, answered here ------------------------------------------------------------------------------------------
static char gHDPrefs[1024];
static void HDSetPrefs(const char *spec) { strlcpy(gHDPrefs, spec ? spec : "", sizeof gHDPrefs); }
CFPropertyListRef CFPreferencesCopyValue(CFStringRef key, CFStringRef app, CFStringRef user, CFStringRef host) {
    (void)user; (void)host;
    char want[300], k[128], a[160];
    if (!key || !app || !CFStringGetCString(key, k, sizeof k, kCFStringEncodingUTF8) || !CFStringGetCString(app, a, sizeof a, kCFStringEncodingUTF8)) return NULL;
    snprintf(want, sizeof want, "%s:%s=", a, k);
    const char *p = strstr(gHDPrefs, want);
    if (!p || (p != gHDPrefs && p[-1] != ',')) return NULL;
    p += strlen(want);
    return CFRetain(*p == '1' ? kCFBooleanTrue : kCFBooleanFalse);
}
CFPropertyListRef CFPreferencesCopyAppValue(CFStringRef key, CFStringRef app) { return CFPreferencesCopyValue(key, app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
Boolean CFPreferencesAppSynchronize(CFStringRef app) { (void)app; return true; }

// ---- the Darwin states SpringBoard publishes, held by this process ----------------------------------------------------------------------
static void HDSetStates(const char *spec, int post) {   // "name=value,name=value,name" (a name alone: posted only)
    if (!spec || !*spec) return;
    char buf[2048]; strlcpy(buf, spec, sizeof buf);
    for (char *save = NULL, *it = strtok_r(buf, ",", &save); it; it = strtok_r(NULL, ",", &save)) {
        char *eq = strchr(it, '=');
        if (eq) {
            *eq = 0;
            int t = 0;   // (kept: the state lives while this process runs)
            if (notify_register_check(it, &t) == NOTIFY_STATUS_OK) notify_set_state(t, strtoull(eq + 1, NULL, 0));
        }
        if (post || !eq) notify_post(it);
    }
}

// ---- who this process is ------------------------------------------------------------------------------------------------------------------
static NSString *gHDBundle;
static IMP gHDBundleOrig;
static NSString *HDBundleIdentifier(NSBundle *self, SEL _cmd) {
    if (gHDBundle && self == [NSBundle mainBundle]) return gHDBundle;
    return ((NSString *(*)(id, SEL))gHDBundleOrig)(self, _cmd);
}
__attribute__((constructor(101))) static void HDStart(void) {   // (before the part's own constructor)
    const char *prog = getenv("HD_PROG"), *bid = getenv("HD_BUNDLE");
    if (prog && *prog) setprogname(prog);
    if (bid && *bid) {
        gHDBundle = [NSString stringWithUTF8String:bid];
        Method m = class_getInstanceMethod([NSBundle class], @selector(bundleIdentifier));
        gHDBundleOrig = method_setImplementation(m, (IMP)HDBundleIdentifier);
    }
    HDSetPrefs(getenv("HD_PREFS"));
    HDSetStates(getenv("HD_STATES"), 0);
}

// SpringBoard-only calls the part may name (not on the Mac)
void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);
void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description) { (void)bundleID; (void)reasonID; (void)report; (void)description; }

// ---- the part ----------------------------------------------------------------------------------------------------------------------------
#include HD_PART_M

static uint64_t HDSent(void) {
    task_events_info_data_t e; mach_msg_type_number_t n = TASK_EVENTS_INFO_COUNT;
    return task_info(mach_task_self(), TASK_EVENTS_INFO, (task_info_t)&e, &n) == KERN_SUCCESS ? (uint64_t)e.messages_sent : 0;
}
static void HDList(const char *when) {
    printf("hooks %s %d\n", when, gHDCount);
    for (int i = 0; i < gHDCount; i++) printf("hook %s %s\n", when, gHDHooks[i]);
}
static void HDRead(const char *name, long long (^read)(void)) {   // (a first read untimed: a token opened once, a first look)
    long long v = read();
    uint64_t c0 = HDSent(), c1 = HDSent();   // (task_info is a message itself: its own share is taken off)
    for (int i = 0; i < 200; i++) v = read();
    uint64_t m1 = HDSent();
    double per = ((double)(m1 - c1) - (double)(c1 - c0)) / 200.0;
    printf("read %s %lld %.3f\n", name, v, per < 0 ? 0.0 : per);
}
static void HDReads(void) {
#if defined(HD_TABMUTE)
    HDRead("TabMuteSwitchedOff", ^long long { return TabMuteSwitchedOff(); });
#elif defined(HD_BRIGHTNESSKEY)
    HDRead("ScreenKeysOff", ^long long { return ScreenKeysOff(); });
    HDRead("BacklightKeysOff", ^long long { return BacklightKeysOff(); });
#elif defined(HD_MACPOINTER)
    HDRead("MPStateConfig", ^long long { return (long long)MPState(gMPConfigToken); });
    HDRead("MPStateOrient", ^long long { return (long long)MPState(gMPOrientToken); });
    HDRead("MPStateHide", ^long long { return (long long)MPState(gMPHideToken); });
    HDRead("MPEnabled", ^long long { return MPEnabled(); });
#elif defined(HD_GRAVEESCAPE)
    HDRead("GEOn", ^long long { return GEOn(); });
#elif defined(HD_LARGETITLES)
    HDRead("DMIsStockApp", ^long long { return DMIsStockApp(); });
#elif defined(HD_FORCEQUITMENU)
    HDRead("gEnabled", ^long long { return gEnabled; });
    UIAction *ours = [UIAction actionWithTitle:@"Force Quit" image:nil identifier:nil handler:^(__kindof UIAction *a) { (void)a; }];
    printf("read ForceQuitTitledActionRed %d 0\n", (ours.attributes & UIMenuElementAttributesDestructive) != 0);
#endif
}

int main(void) {
    @autoreleasepool {
        HDList("start");
        HDReads();
        const char *prefsOn = getenv("HD_PREFS_ON"), *on = getenv("HD_ON"), *post = getenv("HD_POST");
        if ((prefsOn && *prefsOn) || (on && *on) || (post && *post)) {
            if (prefsOn && *prefsOn) HDSetPrefs(prefsOn);
            HDSetStates(on, 1);
            HDSetStates(post, 1);
            for (int i = 0; i < 6; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.05, false);   // (the main queue: the notes' handlers)
            HDList("on");
            HDReads();
        }
    }
    fflush(stdout);
    _exit(0);   // (nothing the part scheduled for later runs: its 5 s timers and the like)
}
