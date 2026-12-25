// AerialTap.h -- a tap on an icon that Aerial must not open as a window (an app that cannot live in one, the app already in front, windowing off): Aerial's
// own switch, "Open Apps as Windows" in its settings, is off for the length of that tap and on again right after it. A SpringBoard that ended in between,
// in the very moment an app is started, left the switch off for good (up to 1.9.5). So a mark goes into the same settings before the switch goes off and
// out of them after it is back; one that is there at a start is a tap that never came to its end, and the switch goes on again. Plain C.
// Mac test tools/test-aerialtap.sh.
#ifndef MSBD_AERIAL_TAP_H
#define MSBD_AERIAL_TAP_H
#include <CoreFoundation/CoreFoundation.h>

#ifndef MSBD_AERIAL_TAP_DOMAIN   // (the Mac test has its own)
#define MSBD_AERIAL_TAP_DOMAIN "com.uzra.aerial"
#endif
#define MSBD_AERIAL_TAP_MARK "MSBDTapUnderWay"

static inline void MSBDAerialTapBegins(void) {
    CFPreferencesSetAppValue(CFSTR(MSBD_AERIAL_TAP_MARK), kCFBooleanTrue, CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    CFPreferencesSetAppValue(CFSTR("AerialEnabled"), kCFBooleanFalse, CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN));
}
static inline void MSBDAerialTapEnds(void) {
    CFPreferencesSetAppValue(CFSTR("AerialEnabled"), kCFBooleanTrue, CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    CFPreferencesSetAppValue(CFSTR(MSBD_AERIAL_TAP_MARK), NULL, CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN));
}
// SpringBoard starts, before anything reads the switch: 1 when it was put back.
static inline int MSBDAerialTapMend(void) {
    CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    CFPropertyListRef mark = CFPreferencesCopyAppValue(CFSTR(MSBD_AERIAL_TAP_MARK), CFSTR(MSBD_AERIAL_TAP_DOMAIN));
    if (!mark) return 0;
    CFRelease(mark);
    MSBDAerialTapEnds();
    return 1;
}

#endif
