// MSBDTilePlace.m -- a window let go at the screen's edge (FB05 part B; how it is used: MSBDTilePlace.h, the rule: common/TileZoneRule.h): the two switches,
// and the place a point means. Nothing at rest. Mac test: tools/test-tileplace.sh (this very file).
#import <UIKit/UIKit.h>
#import <notify.h>
#import "MSBDTilePlace.h"

#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#ifndef MSBD_TILE_DOMAIN   // (the Mac test has one of its own)
#define MSBD_TILE_DOMAIN "com.besiktasliseba.macstatusbar"
#endif

// ---- the two switches ----
static int gEdges = -1, gBar = -1;   // (-1: to be read)
static BOOL TBool(CFStringRef key, BOOL otherwise) {
    BOOL is = otherwise;
    CFPropertyListRef v = CFPreferencesCopyValue(key, CFSTR(MSBD_TILE_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) is = CFBooleanGetValue(v); CFRelease(v); }
    return is;
}
static void TRead(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    if (token == NOTIFY_TOKEN_INVALID) notify_register_dispatch(MSBD_TILE_DOMAIN "/prefsChanged", &token, dispatch_get_main_queue(), ^(int t) { gEdges = gBar = -1; });
    if (gEdges >= 0) return;
    CFPreferencesAppSynchronize(CFSTR(MSBD_TILE_DOMAIN));
    gEdges = TBool(CFSTR(kMSBDTileEdgeKey), NO);
    gBar = TBool(CFSTR(kMSBDTileMenuBarKey), YES);
}
BOOL MSBDTileOn(void) { TRead(); return gEdges == 1; }

BOOL gMSBDTileLanding;
NSString *MSBDTileNameAt(CGPoint p, MSBDTileDesk desk) {
    if (!MSBDTileOn()) return nil;
    desk.menuBar = gBar == 1;
    const char *name = MSBDTileName(MSBDTileZoneAt(p.x, p.y, &desk));
    if (!name) return nil;
    DM_FEATURE_MARK("window-tile-zones");
    return @(name);
}
