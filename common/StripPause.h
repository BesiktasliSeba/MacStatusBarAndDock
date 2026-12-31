// StripPause.h -- Recent Apps with Left-Edge Swipe paused by our own guard, and what Settings says then (after 1.9.5). SpringBoard
// (statusbar/MSBDStageManager.x, DMSMStripNoteSlowEnd) stops the swipe for this iPadOS build once Stage Manager still presents its strip right after it was
// asked to go: a window closed under it could end in SpringBoard's own assertion. That stop stays. But up to 1.9.5 Settings showed the switch on, nothing
// came out, and nobody could know that turning it off and on again tries anew. Settings (MSBRootListController.m, the Windows & Multitasking page) says so
// now, while the build that is kept is the one that runs and the switch is on. tools/test-strippause.sh tests it.
#ifndef MSBD_STRIP_PAUSE_H
#define MSBD_STRIP_PAUSE_H
#import <Foundation/Foundation.h>
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif

#define MSBD_STRIP_SLOW_KEY   CFSTR("smStripEndSlowBuild")   // (the iPadOS build it was seen on; cleared by the switch turned on again)
#define MSBD_STRIP_SWITCH_KEY CFSTR("smStripSwipe")          // (a boolean only, as MSBDCoreInit.x reads it)
#define MSBD_STRIP_PAUSE_TEXT "Recent Apps with Left-Edge Swipe is paused on this version of iPadOS because the recent apps once stayed on the screen too long. To try again, turn it off and on."

static inline BOOL MSBDStripPausedFor(id slowBuild, id swipe, NSString *build) {
    if (!build.length || ![slowBuild isKindOfClass:[NSString class]] || ![slowBuild isEqualToString:build]) return NO;
    return swipe && CFGetTypeID((__bridge CFTypeRef)swipe) == CFBooleanGetTypeID() && CFBooleanGetValue((__bridge CFBooleanRef)swipe);
}
static inline BOOL MSBDStripPaused(CFStringRef domain, NSString *build) {
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id slow = CFBridgingRelease(CFPreferencesCopyValue(MSBD_STRIP_SLOW_KEY, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    id swipe = CFBridgingRelease(CFPreferencesCopyValue(MSBD_STRIP_SWITCH_KEY, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return MSBDStripPausedFor(slow, swipe, build);
}
// The group's footer with that line first.
static inline NSString *MSBDStripPauseFooter(NSString *footer) {
    return [footer isKindOfClass:[NSString class]] && footer.length ? [TX(@MSBD_STRIP_PAUSE_TEXT) stringByAppendingFormat:@"\n\n%@", footer] : TX(@MSBD_STRIP_PAUSE_TEXT);
}

#endif
