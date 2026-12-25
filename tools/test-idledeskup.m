// test-idledeskup.m: may our timers rest? MSBDIdleMayRest and DMIdleDeskUp, cut out of statusbar/MSBDCoreInit.x (test-idledeskup.sh), asked in every state
// of a display. What iPadOS 15's file answers is played here: armed = Extended Display is switched on with Aerial, up = a desktop stands on the TV.
#import <Foundation/Foundation.h>
#define MSBD_INTERNAL static
#define MSBD_EXT15 1
static BOOL gArmed, gUp, gAssisted, gBarThere, gDMIdleSees;
static const void *gMSBDDeskOn;
#define DM_EXT15 gArmed
#define DM_DISPDESK (gMSBDDeskOn != NULL)
static BOOL MSBExt15DesktopUp(void) { return gUp; }
static BOOL DMIdleAssisted(void) { return gAssisted; }
static id DMBarFrontTV(void) { return gBarThere ? @"the display" : nil; }   // (the display that has a bar of ours)
#include REST_INC
static int fails;
static void row(const char *what, BOOL sees, BOOL armed, BOOL deskOn, BOOL up, BOOL assisted, BOOL want) {
    static const int desk = 1;
    gDMIdleSees = sees; gArmed = armed; gMSBDDeskOn = deskOn ? &desk : NULL; gUp = up; gAssisted = assisted;
    BOOL got = MSBDIdleMayRest();
    printf("%s  %s: %s\n", got == want ? "PASS" : "FAIL", what, got ? "rests" : "full pace"); if (got != want) fails++;
}
int main(void) {
    row("no display, Extended Display off", YES, NO, NO, NO, NO, YES);
    row("iPadOS 15, Extended Display switched on, no display", YES, YES, YES, NO, NO, YES);
    row("iPadOS 15, our desktop stands on the display", YES, YES, YES, YES, NO, NO);
    row("iPadOS 15, switched on, the crash guard took the desktop's piece out, a TV is up", YES, YES, NO, YES, NO, NO);
    row("iPadOS 16 to 18, our desktop stands on the display", YES, NO, YES, NO, NO, NO);
    gBarThere = YES;
    row("iPadOS 16 to 18, iPadOS's own desktop on the display, a bar of ours on it", YES, NO, NO, NO, NO, NO);
    gBarThere = NO;
    row("iPadOS 16 to 18, that display unplugged", YES, NO, NO, NO, NO, YES);
    row("nobody would tell of a touch", NO, NO, NO, NO, NO, NO);
    row("VoiceOver", YES, NO, NO, NO, YES, NO);
    row("VoiceOver, Extended Display switched on", YES, YES, YES, NO, YES, NO);
    return fails ? 1 : 0;
}
