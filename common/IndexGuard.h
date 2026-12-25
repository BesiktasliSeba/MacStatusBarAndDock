// IndexGuard.h -- the guard of Settings' list of tweak settings (macsettings/TweakSearch.x), what it goes by and what Settings says when it acted
// (1.9.5). One file for Settings' search part, the General page's rows (AppleAppRows.x), the Status Bar page (MSBRootListController.m) and the Mac
// test (tools/test-indexguard.m).
//  - The list is built a moment after every Settings start, and handed to Spotlight when that switch is on. Should that ever crash Settings, it would
//    crash at every start and the switches could not be reached. So a mark is kept while the work runs, and two crashes in a row switch it off.
//  - Up to 1.9.4 every end of Settings during that work counted. The hand-over waits for Apple's service, up to 20 s and more when that is busy: open
//    Settings, look something up and close it, twice, and both switches were off with nothing said (the pattern of GitHub #30). Now a crash counts when
//    there is a report of it (CrashReports.h). The report can be a moment late: a start that cannot tell yet builds nothing until Settings is 8 s
//    old, so a real crash loop is stopped at the same start as before.
//  - Reports can be missing altogether (ReportCrash switched off, its daily limit): five ends in a row with Settings in front count as crashes too. An
//    end after the user left Settings never does.
//  - What the guard switched off is said where the switch is, until it is on again; switching it on works at once, and is counted anew.
#ifndef MSBD_INDEX_GUARD_H
#define MSBD_INDEX_GUARD_H
#import <Foundation/Foundation.h>
#include "CrashReports.h"

#ifndef MSBD_INDEX_DOMAIN   // (overridable for the Mac test)
#define MSBD_INDEX_DOMAIN     CFSTR("com.besiktasliseba.macsettings")
#define MSBD_INDEX_BAR_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
#define MSBD_INDEX_REPORTS    "/var/mobile/Library/Logs/CrashReporter"
#define MSBD_INDEX_NOW()      ([NSDate date].timeIntervalSince1970)
#endif
#define MSBD_INDEX_GUARD_KEY  CFSTR("tweakIndexGuardOff")   // (which of the two the guard switched off, kMSBDIndexSearch | kMSBDIndexSpotlight)
#define MSBD_INDEX_SEARCH_TEXT "Show Tweak Settings in Search is off because Settings kept quitting unexpectedly while it looked them up. You can turn it on again."
#define MSBD_INDEX_SPOT_TEXT   "Tweak Settings Pages is off because Settings kept quitting unexpectedly while it looked them up. You can turn it on again."
#define MSBD_INDEX_OWN_TEXT    "MacStatusBar&Dock's own settings are not found at the moment because Settings kept quitting unexpectedly while it looked them up. To try again, turn Search Field in Settings off and on."
#define MSBD_INDEX_PAGE_NOTE   "com.besiktasliseba.macstatusbar.spotlight.guard"   // (MSBD_SPOT_GUARD_NOTIFY, SpotlightGuard.h: an open Status Bar page follows, and an open General page)
enum { kMSBDIndexSearch = 1, kMSBDIndexSpotlight = 2 };

static const double kMSBDIndexReportBy = 8.0;   // (seconds after a start: the report of the crash before it is there by then, as at CrashGuard.h's look)
typedef enum { kMSBDIndexGo, kMSBDIndexWait, kMSBDIndexOff } MSBDIndexAnswer;
// One row of starts that ended before the work was done: `ends` of them, `inFront` with Settings in front, `crashes` reports of Settings since the
// first of them began the work. `age`: seconds since this start.
static inline MSBDIndexAnswer MSBDIndexGuardSays(int ends, int inFront, int crashes, double age) {
    if (ends >= 2 && crashes >= 2) return kMSBDIndexOff;
    if (inFront >= 5) return kMSBDIndexOff;   // (no reports on this iPad, or none any more)
    if (ends >= 2 && inFront >= 1 && age < kMSBDIndexReportBy) return kMSBDIndexWait;   // (the last one's report may still be on its way)
    return kMSBDIndexGo;
}

static inline BOOL MSBDIndexStoredOn(CFStringRef key, CFStringRef domain) {   // (both switches: off unless stored on)
    CFPropertyListRef v = CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = NO;
    if (v && CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue((CFBooleanRef)v);
    else if (v && CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); on = n != 0; }
    if (v) CFRelease(v);
    return on;
}
static inline int MSBDIndexGuardStored(void) {
    CFPreferencesSynchronize(MSBD_INDEX_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(MSBD_INDEX_GUARD_KEY, MSBD_INDEX_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int bits = 0;
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &bits);
    if (v) CFRelease(v);
    return bits & (kMSBDIndexSearch | kMSBDIndexSpotlight);
}
// The two switches on now.
static inline int MSBDIndexOnNow(void) {
    CFPreferencesSynchronize(MSBD_INDEX_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSBD_INDEX_BAR_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return (MSBDIndexStoredOn(CFSTR("sidebarTweaks"), MSBD_INDEX_DOMAIN) ? kMSBDIndexSearch : 0)
         | (MSBDIndexStoredOn(CFSTR("spotlightTweakSettings"), MSBD_INDEX_BAR_DOMAIN) ? kMSBDIndexSpotlight : 0);
}
// Whether Settings says it under this switch (kMSBDIndexSearch or kMSBDIndexSpotlight): the guard switched it off, and it is not on again.
static inline BOOL MSBDIndexGuardOff(int which) {
    int stored = MSBDIndexGuardStored();
    return (stored & which) && !(MSBDIndexOnNow() & which);
}
static inline void MSBDIndexGuardStore(int bits) {   // (what the guard switched off; 0: nothing any more)
    CFPreferencesSetValue(MSBD_INDEX_GUARD_KEY, bits ? (__bridge CFNumberRef)@(bits) : NULL, MSBD_INDEX_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSBD_INDEX_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// A switch that is on again: the guard's word about it goes, so switching it off later is the user's own choice and says nothing.
static inline void MSBDIndexGuardFollow(void) {
    int stored = MSBDIndexGuardStored();
    if (!stored) return;
    int left = stored & ~MSBDIndexOnNow();
    if (left != stored) MSBDIndexGuardStore(left);
}

#endif
