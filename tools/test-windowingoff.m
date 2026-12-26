// test-windowingoff.m -- does an app icon's tap keep Aerial out (652), for test-windowingoff.sh: the real answers of statusbar/MSBDWindowCore.x.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static BOOL gStockBar; static NSString *gEnginePref; static id gSwitch;
#define MSB_DOMAIN CFSTR("test")
static CFPropertyListRef Copy(CFStringRef k) { return gSwitch ? CFBridgingRetain(gSwitch) : NULL; }
#define CFPreferencesCopyValue(k, d, u, h) Copy(k)
#ifndef MSBD_INTERNAL
#define MSBD_INTERNAL
#endif
static BOOL gLoaded; static BOOL MSBDStage_DMSMThirdPartyLoaded(void) { return gLoaded; }   // (Aerial's, Zetsu's or MilkyWay4's library is in SpringBoard)
#include "wo-real.inc"
#ifdef OLD
static BOOL DMWindowingIsOff(void) { return [gEnginePref isEqualToString:@"off"]; }   // (what the tap asked up to 1.9.5.2)
#endif
static BOOL Out(NSString *pref, id sw, BOOL stock) { gEnginePref = pref; gSwitch = sw; gStockBar = stock; gDMWindowingCache = -1; return DMWindowingIsOff(); }
int main(void) { @autoreleasepool {
    Check(!Out(@"aerial", @YES, NO) && !Out(nil, nil, NO), @"windows on: Aerial has the tap, as before");
    Check(Out(@"off", nil, NO), @"\"Off\" in the old picker and the switch never touched: kept out, as before");
    Check(!Out(@"off", @YES, NO), @"\"Off\" in the old picker, the switch turned on since: windows again, not full screen at every tap");
    Check(Out(@"aerial", @NO, NO), @"the switch off as SpringBoard starts: Aerial is kept out");
#ifndef OLD
    gLoaded = YES; Check(Out(@"aerial", @NO, NO), @"  ... also where nothing could keep its library out");
    Out(@"aerial", @YES, NO); MSBDWin_DMWindowingNoteStart(); Check(!Out(@"aerial", @NO, NO), @"turned off with Aerial running, \"Later\": it goes on until the respring (694)");
    gLoaded = NO; Check(Out(@"stagemanager", @NO, NO), @"  ... Stage Manager as the engine goes off in its own time, as before");
    gLoaded = YES; Out(@"aerial", @NO, NO); MSBDWin_DMWindowingNoteStart(); Check(Out(@"aerial", @NO, NO) && !Out(@"aerial", @YES, NO), @"  ... after the respring it is off, and on when it is turned on");
    gLoaded = NO; gSwitch = nil; gEnginePref = nil; gStockBar = NO; MSBDWin_DMWindowingNoteStart(); gLoaded = YES; Check(!Out(nil, @NO, NO), @"  ... the same with a switch that was never touched before");
#endif
    Check(!Out(@"aerial", @YES, YES) && !Out(@"aerial", nil, YES), @"the stock status bar: the engine runs on its own, as before");
    printf(fails ? "test-windowingoff: %d FAILED\n" : "test-windowingoff: all rows pass\n", fails); return fails ? 1 : 0;
} }
