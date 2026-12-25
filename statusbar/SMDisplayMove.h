// SMDisplayMove.h -- the Stage Manager engine and a window that moves between two displays (1.9.5.2). Plain Foundation: included by the Stage
// Manager module and by the Mac test tools/test-smdisplaymove.sh.
// iPadOS's own "Move to iPad" and "Move to Display" are ONE request with a layout for each display. SpringBoard does not carry along which windows
// move: it works it out when the transition begins (-[SBToAppsWorkspaceTransaction _willBegin], read on 16.6: request source 62; on 18.5 the
// request answers -isCrossingDisplays): every window the new layout of a display names that was not in this display's layout before. ALL of them
// have to stand in one layout of the other display, else it raises "How did you get here?" and SpringBoard ends, into Safe Mode.
// SpringBoard asks for the moved window alone. The desktop join (SMDeskJoin.h) wrote the desktop's windows next to it: one that was not in sight
// -- the Home Screen in front, another stage on screen -- counted as a moving window that the other display does not have (iPadOS 16.6, 25 Dec).
// So in such a request only two kinds of windows may be named: those in this display's layout before it, and those SpringBoard asks for itself.
#ifndef MSBD_SM_DISPLAY_MOVE_H
#define MSBD_SM_DISPLAY_MOVE_H
#import <Foundation/Foundation.h>
#define DMSM_MOVE_SOURCE 62LL   // (the request's source on 16, which has no -isCrossingDisplays)
// crossing: what -isCrossingDisplays answers (0 or 1), -1 where the request has no such method; source: the request's source.
static inline BOOL DMSMMoveIs(int crossing, long long source) { return crossing >= 0 ? crossing != 0 : source == DMSM_MOVE_SOURCE; }
// named: the identifier of every window a plan names ("" for one that has none to compare); may: the windows that may be named.
// The first one that may not, or nil: the plan can be written.
static inline NSString *DMSMMoveStray(NSArray<NSString *> *named, NSSet<NSString *> *may) {
    for (NSString *u in named) if (!u.length || ![may containsObject:u]) return u;
    return nil;
}
#endif
