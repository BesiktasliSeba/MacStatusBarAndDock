// AerialRest.h -- our part of Aerial 5 left out for one run of SpringBoard, and what Settings says then (after 1.9.5). SpringBoard
// (statusbar/MSBDLegacyEngines.x, DMAerialCompatible) leaves Aerial 5's windows to Aerial when the SpringBoard before it crashed within 30 s of our
// part going on; the next respring tries again. That rest stays: a crash loop ends there. But up to 1.9.5 nothing said so: Settings named Aerial as the
// engine while its windows had no menu bar, no snapping and none of our buttons. SpringBoard says it in a notify state now, which lives as long as it
// does, and the Window Engine group in Settings (MSBRootListController.m, the Windows & Multitasking page) says it first. tools/test-aerialrest.sh tests it.
#ifndef MSBD_AERIAL_REST_H
#define MSBD_AERIAL_REST_H
#import <Foundation/Foundation.h>
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#include "VersionGate.h"   // (MSBDGatePublish, MSBDGateReadState)

#ifndef MSBD_AERIAL_REST_STATE   // (a test's own)
#define MSBD_AERIAL_REST_STATE "com.besiktasliseba.macstatusbaranddock.aerialrest"   // 1: left out for this run
#endif
#define MSBD_AERIAL_REST_TEXT "SpringBoard crashed soon after it started with Aerial, so Aerial runs on its own until the next respring. To try again, respring."

static inline void MSBDAerialRestSay(void) { MSBDGatePublish(MSBD_AERIAL_REST_STATE, 1); }
// (engine: the one picked, as the page shows it; with another one picked there is nothing to say)
static inline BOOL MSBDAerialRests(id engine) {
    return [engine isKindOfClass:[NSString class]] && [engine isEqualToString:@"aerial"] && MSBDGateReadState(MSBD_AERIAL_REST_STATE) == 1;
}
// The group's footer with that line first.
static inline NSString *MSBDAerialRestFooter(NSString *footer) {
    return [footer isKindOfClass:[NSString class]] && footer.length ? [TX(@MSBD_AERIAL_REST_TEXT) stringByAppendingFormat:@"\n\n%@", footer] : TX(@MSBD_AERIAL_REST_TEXT);
}

#endif
