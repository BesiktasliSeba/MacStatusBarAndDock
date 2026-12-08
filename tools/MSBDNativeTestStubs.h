// MSBDNativeTestStubs.h -- Shared Mac Catalyst test stand-ins for MSBDCoreInternal.h bridges when direct-linking MSBDNativeWindowFinder.o.
#pragma once

#define MSBD_M11_UNIT_TEST 1
#define MSBD_M05_UNIT_TEST 1
#import "../statusbar/MSBDNativeWindowFinder.h"
#import "../statusbar/MSBDSystemMenus.h"

extern void (*gMSBDStubLogHook)(NSString *line);
extern BOOL (*gMSBDStubTestFlagHook)(const char *path);
extern NSArray<UIWindow *> *(*gMSBDStubAllWindowsHook)(void);
extern NSString *(*gMSBDStubICleanBlockerHook)(void);
extern void (*gMSBDStubRespringCheckedOrHook)(dispatch_block_t first, dispatch_block_t otherwise);
extern double (*gMSBDStubProcessAgeHook)(void);
extern void (*gMSBDStubNativeHooksInitHook)(void);
extern BOOL (*gMSBDStubWindowPinBlocksHook)(UIWindow *layer, CGPoint p);
extern UIView *gMSBDStubOverlayView;
extern UIWindow *gMSBDStubMenuWindow;
extern UIView *gMSBDStubMenuRotator;
extern BOOL gMSBDStubDockMenuOpen;
extern UIWindow *gMSBDStubDockMenuWindow;
extern CGRect gMSBDStubUsableArea;
extern CGFloat gMSBDStubMenuBarHeight;

extern id (*gMSBDStubSBManagerHook)(const char *cls);
extern BOOL (*gMSBDStubUseSTUIHook)(void);
extern BOOL (*gMSBDStubStockVPNRecheckHook)(UIView *fg);
void MSBDNativeTestStubsReset(void);
