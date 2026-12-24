// MSBDDebugBridge.h -- #if DEBUG internal bridge declarations for MSBDDebugTriggers.x (0 bytes in FINALPACKAGE=1).
#pragma once
#if DEBUG
#import "MSBDDebugTriggers.h"
#import "MSBDCrashReporter.h"
#import <mach-o/loader.h>
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <stdio.h>
#import <spawn.h>
#import <unistd.h>
#import <sys/time.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#include <ptrauth.h>
#import <mach/mach.h>
#import <pthread.h>
#import <objc/message.h>
#import <sys/resource.h>
#import <NetworkExtension/NetworkExtension.h>
#import <sys/stat.h>
#import <notify.h>
#import <CoreText/CoreText.h>
#import <stdatomic.h>
#include <mach/mach_time.h>
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>
#include <stddef.h>
#import <Foundation/Foundation.h>
#include <execinfo.h>
#include <QuartzCore/QuartzCore.h>
#include <substrate.h>
#include <os/lock.h>
#include <signal.h>
#import <IOKit/IOKitLib.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <PDFKit/PDFKit.h>
#import <AVKit/AVKit.h>
#import <QuickLook/QuickLook.h>
#include <sys/clonefile.h>
#include <sys/xattr.h>
#include <copyfile.h>
#include <sys/mount.h>
#include <sys/event.h>
#include <dirent.h>
#import <AudioToolbox/AudioToolbox.h>
#include <mach-o/fat.h>
#include <libkern/OSByteOrder.h>
#include <fcntl.h>
#include <stdlib.h>
#import <malloc/malloc.h>
#import "StartupAssertion.h"
#include "SMWindowKey.h"
#include "WindowCardPlan.h"
#include "MSWSlideMath.h"
#include "TurnPlace.h"
#import "../common/VersionGate.h"
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#import "../common/MacPointerStatus.h"
#include "../common/MacResizeCursor.h"
#import "../common/PointerAnim.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/Hypervisor.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/UpdateCheck.h"
#import "../common/VPNRespring.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/BarBackground.h"
#import "../common/DesktopCheck.h"
#import "../common/Relaunch.h"
#import "../common/SSHSwitch.h"
#import "../common/BatteryInside.h"
#import "../common/BatteryMenu.h"
#import "../common/SleepGuard.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/BatteryHealthLink.h"
#import "../common/ScrollTurn.h"
#import "../common/NativeTurn.h"
#include "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/MacCardLook.h"
#include "../common/AppMenuRules.h"
#include "../common/PixelGrid.h"
#include "../common/PointerShake.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/ModifierTap.h"
#include "../common/KeyboardChords.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/LightMagnify.h"
#include "../common/CmdTabSelection.h"
#include "../common/PrewarmDefault.h"
#include "../common/QuitPurge.h"
#include "../common/TapRule.h"
#include "../common/CCStyleNow.h"
#include "../common/BannerStyleNow.h"
#include "../common/SystemStats.h"
#include "../common/CCModuleList.h"
#include "../common/CCAutoAdd.h"
#include "../common/DisplayIdentity.h"
#include "../common/DisplayRowStore.h"
#include "../common/AboutClassicRule.h"
#include "../common/CrashExplain.h"
#include "../common/DriveIconStyle.h"
#include "../common/DriveIconDraw.h"
#include "../common/DesktopVolumes.h"
#include "../common/StandardRenderer.h"
#include "../common/EditMenuRule.h"
#include "../common/WindowPin.h"
#import "../common/DriveEject.h"
#include "../common/FolderSize.h"
#include "../common/PreviewPick.h"
#include "../common/PreviewStep.h"
#include "../common/FinderSort.h"
#include "../common/StickyNotes.h"
#import "../common/ICleaner.h"
#include "../common/MemoryPressure.h"
#include "../common/ProcSample.h"
#include "../common/ActMonText.h"
#include "../common/DesktopArrows.h"
#include "../common/DesktopSettle.h"
#include "../common/DesktopIconSize.h"
#include "../common/DesktopAppCorner.h"
#include "../common/DesktopWallpaper.h"
#include "../common/LockFirstPageRule.h"
#include "../common/DisplayScale.h"
#include "../common/DisplayRows.h"
#import "../common/DockTrash.h"
#include "../common/PointerRegion.h"
#include "../common/EditMenuRoom.h"
#include "../common/RecentStripRule.h"
#include "../common/ActMonDock.h"
#include "../common/CCLayout.h"
#include "../common/CCMacCheck.h"
#include "../common/CCGiveBack.h"
#include "../common/Diag.h"
#include "../common/CCTileLogic.h"
#include "../common/CC18MacLayout.h"
#import "../common/AirPodsMenu.h"
#include "../common/LiveActivities.h"
#include "../common/WindowMenuRule.h"
#include "../common/AudioTitle.h"
#include "../common/MenuStrip.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/MonitorGuard.h"
#include "../common/HookList.h"
#include "../common/SMBarHome.h"
#include "../common/PointerFade.h"
#include "../common/ChoicePage.h"
#include "../common/CustomShortcutsRule.h"
#include "../common/InputDevices.h"
#include "../common/HookTypes.h"
#include "../common/ShowResizeHandlesRule.h"
#include "../common/BarReveal.h"
extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);
extern int proc_name(int pid, void *buffer, uint32_t buffersize);
extern char **environ;
extern void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);
extern void BKSHIDEventSetDigitizerInfo(void *digitizerEvent, uint32_t contextID, uint8_t systemGestureIsPossible, uint8_t isSystemGestureStateChangeEvent, CFStringRef displayUUID, CFTimeInterval initialTouchTimestamp, float maxForce);
extern id BKSHIDEventGetDigitizerAttributes(void *digitizerEvent);

// ---- Shared constants & macros ----
#ifndef DM_AM_BUTTONS
#define DM_AM_BUTTONS (const void *)&gAMButtonKeys[0], (const void *)&gAMButtonKeys[1], (const void *)&gAMButtonKeys[2], (const void *)&gAMButtonKeys[3], (const void *)&gAMButtonKeys[4], (const void *)&gAMButtonKeys[5], (const void *)&gAMButtonKeys[6]
#endif
#ifndef kMSBDSnapMoveDistance
#define kMSBDSnapMoveDistance 45.0     // a move: Stage Manager's edgePadding (17.5.1 and 18.5)
#endif
#ifndef kMSBDSnapResizeDistance
#define kMSBDSnapResizeDistance 10.0   // a resized side: Stage Manager's resize step on 18.5, measured
#endif
#ifndef kMSBDSnapGap
#define kMSBDSnapGap 6.0               // between neighbours: our layouts' tile gap
#endif
#ifndef kMSBDTurnLayoutCount
#define kMSBDTurnLayoutCount 9
#endif
#ifndef HID_KEY_F
#define HID_KEY_F 0x09
#endif

// ---- Forward type & @interface declarations ----
typedef struct { BOOL present; long long sec, nsec, size; } MSBDPrewarmFileStamp;
typedef enum {
    kMSBDMemPressureNormal   = 1,
    kMSBDMemPressureWarn     = 2,
    kMSBDMemPressureCritical = 4
} MSBDMemPressure;
typedef struct {
    uint64_t total;
    uint64_t used;
    uint64_t available;
    uint64_t appBytes;
    uint64_t wired;
    uint64_t compressed;
    uint64_t freeBytes;
    uint64_t swapUsed;
    int levelPercent;          
    MSBDMemPressure pressure;
    uint64_t cachedBytes;
} MSBDMemDetailed;
typedef struct {
    bool autoQuitEnabled;
    MSBDMemPressure pressure;
    bool inAllowlist;
    bool isForegroundOrVisible;
    bool isPlayingAudio;
    bool isInCallOrVoIP;
    bool isNavigating;
    bool isDebugging;
    double secondsSinceLastAutoQuit;
} MSBDAutoQuitContext;
typedef struct { CGSize size; double scale; double continuousCornerRadius; } MSBDIconImageInfo;
typedef UIImage *(^MSBDIconDrawer)(CGSize size, CGFloat scale, CGFloat radius, BOOL masked);
typedef NS_ENUM(int, DMBackgroundMode) { DMBackgroundAuto = 0, DMBackgroundOn = 1, DMBackgroundOff = 2 };
typedef struct { CGSize normalizedSize; CGRect referenceBounds; long long type; } DMSMAttributedSize;
typedef struct { int x, y; } MSBDSnapWhy;
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
typedef struct { NSString *name; NSString *types; uintptr_t imp; } DMAerialMeth;
typedef BOOL (*DMSMRoleTestFn)(long long role);
typedef struct { double x, y, w, h; } MSBDFitUnit;
typedef struct {
    Class cls;
    SEL sel;
    uint16_t wantLen;   
    uint8_t used;
    uint8_t ok;
    char wantBuf[84];
} DMSMSigCacheEntry;
typedef struct { const char *cls; const char *sel; BOOL classMethod; BOOL hooked; NSString *(*sig)(void); const char *alt; int layout; int need; const char *feature; const char *ivar; const char *variant; } DMSMNeed;
typedef struct { NSArray *before; id lone; BOOL loneHidden; CGSize container; BOOL (*kept)(CGPoint, CGSize, CGSize, CGPoint *); int keptPast; BOOL (*dragged)(id, CGPoint *, CGSize, CGSize); } DMSM17Pass;
typedef NS_ENUM(int, DMSMConsent) {
    DMSMConsentUnasked = 0,   
    DMSMConsentYes = 1,       
    DMSMConsentDone = 2,      
    DMSMConsentNo = 3,        
};
typedef NS_ENUM(int, DMSMOnStep) {
    DMSMOnNothing = 0,     
    DMSMOnWait = 1,        
    DMSMOnFirstTime = 2,   
    DMSMOnWrite = 3,       
    DMSMOnAsk = 4,         
    DMSMOnDeclined = 5,    
    DMSMOnUserOff = 6,     
    DMSMOnLeftOff = 7,     
    DMSMOnGiveBack = 8,    
                           
};
typedef NS_ENUM(int, DMSMHoldStep) {
    DMSMHoldNothing = 0,   
    DMSMHoldOff = 1,       
    DMSMHoldAsk = 2,       
    DMSMHoldLeave = 3,     
    DMSMHoldWait = 4,      
};
typedef struct { NSString *name; NSString *version; BOOL fromComputer; } MSBDJailbreak;
typedef struct { float m11, m12, m13, m14, m15, m21, m22, m23, m24, m25, m31, m32, m33, m34, m35, m41, m42, m43, m44, m45; } DMColorMatrix;
typedef struct { unsigned long long w, h; } DMCCLayoutSize;
typedef struct { unsigned long long x, y, w, h; } DMCCLayoutRect;
#ifndef SCENE_LAYER_KIND_DEFINED
#define SCENE_LAYER_KIND_DEFINED 1
typedef struct {
    const char *cls;   
    IMP hitTest;       
    IMP axEscape;      
    const char *tag;   
} DMSceneLayerKind;
#endif
typedef struct {
    double width, corner;
    double lightDiameter, lightFirstX, lightPitch, lightY;          
    double pictureWidth, pictureCenterY;
    double titleSize, titleCapFromPictureCenter;
    double subtitleSize, subtitleCapFromTitle;
    double rowSize, firstRowFromSubtitle, rowPitch, groupGap;
    double labelRight, valueLeft, sideMargin;
    double buttonFromLastRow, buttonHeight, buttonRadius, buttonPad, buttonTextSize, buttonTouchHeight;
    double finePrintFromButton, finePrintSize, finePrintPitch, bottomMargin;
} MSBDAboutMetrics;
typedef struct { double titleCapTop, subtitleCapTop, firstRowCapTop, lastRowCapTop, buttonTop, finePrintCapTop, height; } MSBDAboutPlan;
typedef struct { double r, g, b, a; } MSBDAboutRGBA;
typedef struct { MSBDAboutRGBA window, edge, title, label, value, subtitle, finePrint, link, button, buttonText, lightOff, lightOffEdge; } MSBDAboutColors;
typedef struct { double width, height, corner, bezelSide, bezelTop, screenCorner, homeRadius; } MSBDAboutIPad;
typedef void *HIDClientRef;
typedef NS_ENUM(int, DMFinderZone) { DMFinderZoneFree = 0, DMFinderZoneSystem = 1, DMFinderZoneCritical = 2 };
typedef struct { CGFloat date, size, kind, nameW; } DMFinderCols;
typedef int (*DMFinderDLWatchedFn)(const char *);
typedef uint64_t (*DMFinderDLBeginFn)(const char *, const char *, const char *, int64_t, _Atomic int *);
typedef void (*DMFinderDLUpdateFn)(uint64_t, int64_t, int64_t);
typedef void (*DMFinderDLEndFn)(uint64_t, int, const char *);
typedef void (*DMFinderDLICloudFn)(const char *);
typedef NS_ENUM(NSInteger, DMWiFiRoute) { DMWiFiRouteNone, DMWiFiRouteJoin, DMWiFiRoutePassword, DMWiFiRouteSettings };
typedef struct { int percent; BOOL onAC, charging, known; } DMBattInfo;
typedef enum { kDMBattFromNone = 0, kDMBattFromService, kDMBattFromPowerSources, kDMBattFromSBUI } DMBattFrom;
typedef enum { kDMBattLPMNone = 0, kDMBattLPMCompletion, kDMBattLPMSource, kDMBattLPMSaver } DMBattLPMWay;
typedef struct { double w, h; int percent; BOOL split, restDark, fillDark, hasFill; MSBDBattInsideBox part; } DMBattInsideApplied;
typedef NS_ENUM(NSInteger, DMAMTab) { DMAMTabCPU = 0, DMAMTabMemory, DMAMTabEnergy, DMAMTabDisk, DMAMTabNetwork };
typedef NS_ENUM(NSInteger, DMAMFilter) { DMAMFilterAll = 0, DMAMFilterMine, DMAMFilterSystem };
typedef struct { const char *cls, *sel; BOOL meta, must; } DMDesktopNeed;
typedef struct {
    CGRect area; CGFloat cw, ch;                  
    CGRect *rects; int nRects, capRects;          
    int nHard;                                    
    CGFloat fx0, fy0; int fcols, frows;           
    unsigned char *free; long freeLeft;
    CGFloat gx0, gy0, gdx, gdy; int gcols, grows; 
    unsigned char *cellTaken; int cursor;
    long *corner, cornerN, cornerAt;              
    CGPoint last; int hasLast;
    CGPoint pile; int hasPile;
    long tests;                                   
    int mirror;                                   
} DMPlacer;
typedef enum { MSBDHoldWait = 0, MSBDHoldMenu = 1, MSBDHoldNone = 2 } MSBDHoldStep;
typedef enum { MSBDTouchUndecided = 0, MSBDTouchDesktop = 1, MSBDTouchGivenAway = 2 } MSBDTouchOwner;
typedef void (*DMStickyOrigLayoutFn)(id, SEL);
typedef struct { double darkest[3], lightest[3]; } MSBDWPTop;
typedef void (^DMMoreSpaceThen)(BOOL took, BOOL listed, unsigned long long mask, int was);
typedef NS_ENUM(NSInteger, DMMSWKind) { DMMSWKindStage = 1, DMMSWKindNative = 2, DMMSWKindFullScreen = 3 };
typedef BOOL (*DMMSWSnapFn)(mach_port_t, NSDictionary *);
typedef struct { BOOL shotOK, drawnHasIt; } DMMSWMoveInfo;
typedef enum {
    MSWSMRecordClosed = 0,   
    MSWSMRecordTaken,        
    MSWSMRecordToApp,        
} MSWSMRecordFate;
typedef enum { DMMSWAppDeskStay = 0, DMMSWAppDeskGo = 1, DMMSWAppDeskBring = 2 } DMMSWAppDeskWay;
typedef struct {
    double held;       
    double duration;   
    double vx, vy;     
    double dx, dy;     
    int overDesk;      
    int pointer;       
} MSBDMSWFlick;
typedef NS_ENUM(int, MSWDispFate) { MSWDispFateKeep, MSWDispFateForget, MSWDispFateNotMine };
typedef NS_ENUM(NSInteger, DMWinPicMode) { DMWinPicFit = 0, DMWinPicPlace = 1, DMWinPicFill = 2, DMWinPicRaw = 3, DMWinPicOff = 4 };
typedef struct { CGSize size; double scale; double continuousCornerRadius; } DMALIconImageInfo;
typedef BOOL (*DMAMSaveIMP)(id, SEL, id, NSError **);
typedef struct { const char *cls, *sel, *enc; void *fn; void **orig; int part; const char *what; } DMCCPHookRow;
typedef struct { const char *cls, *sel, *enc; BOOL meta, optional, ivar; const char *what; } DMCCPNeedRow;
typedef struct { const char *cls, *sel, *enc; BOOL meta; int part; } DMCCTNeedRow;
typedef void (*DMCCTMRInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*DMCCTMRPlayingFn)(dispatch_queue_t, void (^)(Boolean));
typedef void (*DMCCTMRRegisterFn)(dispatch_queue_t);
typedef Boolean (*DMCCTMRSendFn)(uint32_t, CFDictionaryRef);
typedef void (*DMCCTMRDisplayIDFn)(dispatch_queue_t, void (^)(CFStringRef));
typedef struct { const char *cls, *sel, *enc; void *fn; void **orig; const char *what; int part; } DMCC18HookRow;
typedef struct { const char *cls, *sel, *enc; BOOL ivar; const char *what; BOOL meta; int part; } DMCC18NeedRow;
typedef struct { const char *cls, *sel, *enc; BOOL meta; int part; } DMAPNeedRow;
typedef struct { const char *cls, *sel, *enc; BOOL meta, optional, own; } DMLANeedRow;
typedef void (*DMLAMRInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*DMLAMRPlayingFn)(dispatch_queue_t, void (^)(Boolean));
typedef void (*DMLAMRRegisterFn)(dispatch_queue_t);
typedef Boolean (*DMLAMRSendFn)(uint32_t, CFDictionaryRef);
typedef void (*DMLAMRDisplayIDFn)(dispatch_queue_t, void (^)(CFStringRef));
typedef void (*DMLAMRSeekFn)(double);
typedef enum { DMTFPass = 0, DMTFDropMove, DMTFBadStart, DMTFBadMove, DMTFBadLift } DMTFVerdict;
typedef struct { double x, y; } MSBDTRPoint;
typedef struct { NSString *tag, *domain, *notify; } DMEngineDomain;
typedef struct { CGFloat rowH, title, subtitle, symbol, top, bottom, leading, iconX; } DMCtxMetrics;
typedef struct { unsigned long long attachment, alignment; double attachmentOffset, alignmentOffset; long long gravity; } DMCtxAnchor;
typedef NS_ENUM(int, DMMSWSMCapCase) { DMMSWSMCapOpen, DMMSWSMCapMerge, DMMSWSMCapDrop, DMMSWSMCapBring };
typedef NS_ENUM(int, DMMSWSMCapWay) { DMMSWSMCapNewDesktop, DMMSWSMCapMinimizeOldest, DMMSWSMCapRefuse, DMMSWSMCapItsDesktop };
typedef struct { const char *cls; const char *sel; NSString *(*sig)(void); } DMSMDeskRow;
typedef struct { bool left, right, top, bottom; } MSBDResizeSides;
typedef struct { unsigned long long anchor; CGRect frame; CGFloat areaX, areaW, areaY, areaH; bool vertical; } MSBDResizeFake16;
typedef struct {
    bool mainThread;
    bool busy;            
    bool nativeFront;     
    bool engine;          
    bool activeApp;       
    bool fullScreenOnly;  
} MSBDWinAPIFacts;
@protocol DMQuickLookBrowser <NSObject>
- (NSString *)dm_previewStep:(int)move;            
- (void)dm_previewSelect:(NSString *)path;         
- (NSArray<NSString *> *)dm_previewPaths;          
@optional
- (void)dm_previewClosed;                          
@end
@protocol DMEditMenuKeyboard   
- (BOOL)isOnScreen;
- (CGRect)visibleInputViewFrameInView:(UIView *)view;
@end
@protocol DMCCTile <NSObject>
- (int)tileRole;                  
- (NSString *)tileID;             
- (UIView *)tileView;
@optional
- (void)tileLayoutInBounds:(CGRect)bounds scale:(CGFloat)scale;   
- (void)tileWillPresent;          
- (void)tileDidDismiss;           
- (void)tileLockedChanged:(BOOL)locked;   
- (UIView *)tileDetailViewForWidth:(CGFloat)width;   
- (NSString *)tileDetailTitle;    
- (BOOL)tileDetailNeedsUnlock;    
- (void)tileDetailDidClose;
@end
@protocol DMCCTRadios <NSObject>   
- (id)initWithQueue:(dispatch_queue_t)queue;
- (BOOL)airplaneMode;
- (void)setAirplaneMode:(BOOL)on;
- (void)refresh;
- (void)setDelegate:(id)delegate;
@end
@protocol CCUIContentModuleContentViewController <NSObject>   
- (CGFloat)preferredExpandedContentHeight;
@end
@interface MSBDMemProcEntry : NSObject
@property (nonatomic) int pid, ppid, hostPid;
@property (nonatomic) uint64_t jetsamCoalitionID;
@property (nonatomic) uint64_t footprintBytes;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *bundleID;      
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) BOOL isSystemCore;             
@end
@interface MSBDMemAppGroup : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) int rootPid;
@property (nonatomic) NSUInteger procCount;
@property (nonatomic) uint64_t totalBytes;
@property (nonatomic) BOOL canQuit;
@property (nonatomic) BOOL isClimbing;
@property (nonatomic) uint64_t climbBytes;
@end
// (87: @interface DMLightGroup is declared by the module headers included above since Wave 1)
@interface DMLightMagnifier : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIControl *> *buttons;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, strong) UILongPressGestureRecognizer *press;

@property (nonatomic, weak) UIView *host;
@property (nonatomic, strong) UIView *space;          
@property (nonatomic, strong) UIView *outer;           
@property (nonatomic, strong) UIVisualEffectView *pill;
@property (nonatomic, strong) NSArray<NSNumber *> *shown;   
@property (nonatomic, strong) NSMutableArray<UIView *> *bigDots;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *dotAlphas;
@property (nonatomic) CGPoint anchor;
@property (nonatomic) CGFloat base;
@property (nonatomic) CGRect box;
@property (nonatomic) NSInteger pick;
@property (nonatomic) CGFloat offset;         
@property (nonatomic) MSBDLightMag drawn;   
@end
@interface DMLightMagnifier () {
    MSBDLightPtr _lp;
}
@property (nonatomic, strong) NSArray<NSNumber *> *ptrTarget;       
@property (nonatomic, strong) NSArray<NSNumber *> *ptrLastTarget;   
@property (nonatomic, weak) UIHoverGestureRecognizer *ptrHover;     
@property (nonatomic) BOOL ptrOver;               
@property (nonatomic) CGRect ptrBox;              
@property (nonatomic) BOOL ptrBoxValid;
@property (nonatomic) CGPoint ptrAt;              
@property (nonatomic, weak) UIScreen *ptrScreen;
@property (nonatomic) NSInteger ptrBig;           
@property (nonatomic) unsigned ptrHoldGen;        
@property (nonatomic) int ptrHoldLooks;
@property (nonatomic) long ptrLogState;           
@end
@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBSApplicationShortcutItem : NSObject
- (void)setType:(NSString *)type;
@end
@interface SBIconView : UIView
+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView;
@end
@interface AXWindowView : UIView
- (NSString *)bundleIdentifier;
- (void)closeButtonAction:(id)sender;
- (void)updateLayers;
@end
@interface AXPassthroughWindow : UIWindow
@end
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@end
@interface SBUserAgent : NSObject
+ (instancetype)sharedUserAgent;
- (void)lockAndDimDevice;
@end
@interface SBBacklightController : NSObject
+ (instancetype)sharedInstance;
- (BOOL)screenIsOn;
- (void)turnOnScreenFullyWithBacklightSource:(long long)source;
@end
@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)shutdown;
@end
@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openSensitiveURL:(NSURL *)url withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end
@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)bundleID;
@end
@interface DMBlockLink : NSObject   
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMZetsuClosedWindow : NSObject
@property (nonatomic, weak) id controller;
@property (nonatomic) CFTimeInterval at;
@property (nonatomic) BOOL asking;   
@end
@interface DMZetsuGripBox : UIView
@property (nonatomic, weak) UIWindow *zwindow;
@property (nonatomic) BOOL left;
@property (nonatomic) CGRect startFrame;
@property (nonatomic) CGPoint startPoint;
@property (nonatomic) CGPoint beforeDelta;
@property (nonatomic) CGFloat caught;
@property (nonatomic) BOOL atMinimum;   
@end
@interface DMWeakTouchBox : NSObject
@property (nonatomic, weak) UITouch *touch;
+ (instancetype)boxWithTouch:(UITouch *)t;
@end
@interface DMZetsuTouchWatch : UIGestureRecognizer <UIGestureRecognizerDelegate>
@end
@interface DMZetsuBarPan : NSObject
+ (instancetype)shared;
@end
@interface DMZetsuTopClamp : UIGestureRecognizer <UIGestureRecognizerDelegate>
@end
@interface DMFakePan : UIPanGestureRecognizer
@property (nonatomic) UIGestureRecognizerState fakeState;
@property (nonatomic) CGPoint fakeTranslation;
@end
@interface FBScene : NSObject
@end
@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
@end
@interface DMDrawnWatch : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) void (^done)(BOOL ready);
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval began, deadline;
@property (nonatomic) long long lastState;
@property (nonatomic) BOOL needFront;
@end
@interface DMWindowFocus : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)touched:(UILongPressGestureRecognizer *)g;
@end
@interface DMMWResizeCatchUp : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@interface ZetsuWindow : UIWindow
@end
@interface DMZetsuContentView : UIView
@end
@interface ZetsuHost : UIView
@end
@interface DMStageRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
@interface DMBrightnessWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@end
@interface DMDockRecentsRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, copy) NSString *last;
@end
@interface DMWhiteWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *present;
@end
@interface DMStageLights : UIView
@property (nonatomic, weak) UIView *stage;
@end
@interface DMOutsideTap : NSObject <UIGestureRecognizerDelegate>
@end
@interface DMFocusCatcher : UIView
@property (nonatomic, weak) UIView *stage;
@end
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (long long)interfaceOrientation;
@end
@interface SCContentViewController : UIViewController @end
@interface DMStatsTile : UIView <UIGestureRecognizerDelegate>
- (void)setAvailableMB:(double)available cpu:(double)cpu;
@end
@interface DMUptimeTile : UIView
- (void)setDays:(long)d hours:(long)h minutes:(long)m seconds:(long)sec;
@end
@interface SBControlCenterWindow : UIWindow
@end
// (87: @interface DMAXButton is declared by the module headers included above since Wave 1)
// (87: @interface DMRow is declared by the module headers included above since Wave 1)
// (87: @interface DMSliderRow is declared by the module headers included above since Wave 1)
@interface DMMenuScroller : UIScrollView
@end
@interface DMAppRow : UIView
@property (nonatomic, strong) SBApplication *app;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UIButton *quitButton;
@property (nonatomic, strong) UIView *line;
@end
@interface DMForceQuitPanel : UIVisualEffectView
@property (nonatomic, strong) NSMutableArray<DMAppRow *> *rows;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIView *headerLine;
@property (nonatomic, strong) UIView *footerLine;
@property (nonatomic, strong) UIButton *doneButton;
- (instancetype)initWithApps:(NSArray *)apps onDone:(dispatch_block_t)onDone;
- (void)relayout;
@end
@interface DMAboutLinks : NSObject <UITextViewDelegate>
@end
@interface DMAboutHover : NSObject
@property (nonatomic, weak) UIView *glyph;
@end
@interface DMAboutSmoothDragTarget : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *win;
@property (nonatomic, weak) UIView *boundsHost;
@end
@interface DMAboutClassicButtonFace : UIView
@end
@interface DMAboutClassicCardView : UIView
@property (nonatomic, strong) UISegmentedControl *tabs;
@property (nonatomic, strong) NSArray<UIView *> *pages;
@property (nonatomic, copy) NSArray<UIView *> *unlitDots;
@property (nonatomic, strong) UILabel *storageSummaryLbl;
@property (nonatomic, strong) UIView *storageTrackView;
@property (nonatomic, strong) UIView *storageUsedFill;
@property (nonatomic, strong) UILabel *memoryBreakdownLbl;
- (void)selectTabIndex:(NSInteger)idx;
- (void)refreshMemoryTab;
@end
@interface DMCCRecorder : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary *last;
@end
@interface DMGapWatcher : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval last, until, start;
@property (nonatomic) int frames, slow;
@end
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end
@interface DMNativeKeyView : UIView
@end
@interface DMNativeSheet : UIView <UITextFieldDelegate>
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, copy) void (^then)(NSString *text);
@property (nonatomic, copy) void (^cancelled)(void);   
@property (nonatomic, weak) UIResponder *restoreFocus;   
@property (nonatomic) BOOL axSingle;                       
@end
@interface DMFinderItem : NSObject
@property (nonatomic, copy) NSString *path, *name, *display, *kind;
@property (nonatomic, copy) NSString *app;   
@property (nonatomic, copy) NSString *appFolder;   
@property (nonatomic) BOOL dir, locked, package, alias;   
@property (nonatomic) BOOL cloud;            
@property (nonatomic, copy) NSString *stub;  
@property (nonatomic) unsigned long long size;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, strong) NSDate *created, *added;   
@property (nonatomic) NSInteger order, nameRank;          
@end
@interface DMQuickLookWindow : DMNativeWindow <QLPreviewControllerDataSource, UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *file;
@property (nonatomic, weak) id<DMQuickLookBrowser> browser;
- (void)dm_show:(NSString *)path;
@end
@interface DMFinderWindow : DMNativeWindow <UITableViewDataSource, UITableViewDelegate, UICollectionViewDataSource, UICollectionViewDelegate,
                                             UIContextMenuInteractionDelegate, UISearchBarDelegate, UIGestureRecognizerDelegate, UITextFieldDelegate, DMQuickLookBrowser>
@property (nonatomic, copy) NSString *path;
- (void)go:(NSString *)path;
- (void)goBack; - (void)goForward; - (void)goUp;
- (void)emptyTrash;
- (DMFinderItem *)dm_selectedItem;
- (NSArray<DMFinderItem *> *)dm_selectedItems;              
- (void)dm_goToFolder;                                      
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths;   
- (void)dm_renameWhenListed:(NSString *)path;                     
- (void)dm_newFolder; - (void)dm_openSelected; - (void)dm_quickLookSelected; - (void)dm_infoSelected;
- (void)open:(DMFinderItem *)it; - (void)getInfo:(DMFinderItem *)it; - (void)newFolder; - (void)dm_newTextFile;   
- (void)dm_renameSelected; - (void)dm_duplicateSelected; - (void)dm_trashSelected;
- (void)dm_setIcons:(BOOL)icons; - (BOOL)dm_showsHidden; - (void)dm_toggleHidden;
- (MSBDSortChoice)dm_sort;                                  
- (void)dm_sortBy:(int)key;                                 
- (void)dm_sortAgain;                                       
- (void)dm_setSort:(MSBDSortChoice)c; - (void)dm_applySort:(MSBDSortChoice)c; - (void)dm_showSort;   
- (void)dm_resortKeepingPlace:(BOOL)keep; - (void)dm_resortSoon; - (void)dm_sortSizesSoon;
- (NSArray<UIKeyCommand *> *)dm_keyCommands;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)refresh;
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work;
- (NSString *)dm_folderAtScreenPoint:(CGPoint)sp;


- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy;
- (void)dm_trashItems:(NSArray<NSString *> *)paths;
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths;
- (void)dm_putBackItems:(NSArray<NSString *> *)paths;
- (void)dm_deleteItems:(NSArray<NSString *> *)paths;        
- (void)fail:(NSError *)e what:(NSString *)what;            
- (void)dm_renameItem:(NSString *)path to:(NSString *)name;
- (void)dm_pasteInto:(NSString *)dir;
- (BOOL)dm_canUndo; - (NSString *)dm_undoTitle; - (void)dm_undo;
- (BOOL)dm_canWriteHere; - (BOOL)dm_canChangeSelection;
- (void)dm_keyCopy:(id)k; - (void)dm_keyPaste:(id)k; - (void)dm_keyFind:(id)k;
- (void)dm_reloadSidebar;                                   
- (void)dm_sideMenuForDrive:(NSString *)root at:(CGPoint)sp;   
#if DEBUG
- (void)dm_debugDo:(NSString *)spec;
#endif
@end
@interface DMFDrag : NSObject
@property (nonatomic, strong) NSArray<DMFinderItem *> *items;
@property (nonatomic, copy) NSString *checkedDest;   
@property (nonatomic) BOOL checkedOption, checkedInto;   
@property (nonatomic) int checkedBadge;
@property (nonatomic, weak) DMFinderWindow *from;
@property (nonatomic) uint16_t token;
@property (nonatomic, strong) UIView *tile;
@property (nonatomic, strong) UIImageView *badge;
@property (nonatomic, copy) NSString *app, *scene, *describedFor;   
@property (nonatomic) int proposal;
@property (nonatomic) CFTimeInterval queryAt, springAt;
@property (nonatomic) CGPoint springPoint;   
@property (nonatomic, copy) void (^answered)(BOOL ok);
@property (nonatomic) BOOL finished, option;
@property (nonatomic) BOOL share;   
@property (nonatomic) BOOL asked;   
@property (nonatomic) BOOL told;    
@property (atomic) BOOL cancelled;
@property (atomic, strong) NSFileCoordinator *zipper;
@property (nonatomic, copy) NSString *springFolder;
@property (nonatomic, weak) DMFinderWindow *springWindow;
@property (nonatomic, strong) NSMutableSet<NSString *> *containers;   
@property (nonatomic, weak) UIView *hoverIcon;   
@property (nonatomic) CFTimeInterval iconAt;     
@property (nonatomic) BOOL iconSprung, iconTimed;
@property (nonatomic) CGPoint grab;              
@property (nonatomic) BOOL hasGrab;
@property (nonatomic) NSInteger trashKind;       
@property (nonatomic) BOOL ejectShown;           
@property (nonatomic) BOOL overDock;             
@property (nonatomic) BOOL movedAway;            
@end
@interface DMFDRec : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) NSMutableArray<NSString *> *rows;
@property (nonatomic) CFTimeInterval t0, lastFrame, moveSum, moveMax, gapMax;
@property (nonatomic) NSInteger moves, frames, hidden, late;
@end
@interface DMFinderOpsHost : DMFinderWindow
@property (nonatomic, copy) void (^madeItems)(NSArray<NSString *> *paths);   
@end
@interface DMWiFiFakeRecord : NSObject
@property (nonatomic, copy) NSString *ssid;
@property (nonatomic, assign) BOOL isSecure, isKnown, isEnterprise, isCaptive;
@property (nonatomic, assign) long long signalBars;
@property (nonatomic, assign) float scaledRSSI;
@end
@interface DMWiFiFakeErrorContext : NSObject   
@property (nonatomic, strong) NSError *error;
@property (nonatomic, strong) id network;
@end
@interface DMWiFiListing : UIViewController
@property (nonatomic, strong) NSArray *records;   
@property (nonatomic, strong) id current;         
@property (nonatomic, assign) float scaledRSSI;
@property (nonatomic, assign) unsigned long long signalBars;
@property (nonatomic, assign) long long networkState, capability;
@property (nonatomic, assign) BOOL showOther, isScanning, hasPower, everScanned;
@property (nonatomic, weak) id listDelegate;
@end
@interface DMRow (DMWiFiRow)
- (void)refresh;
- (void)fire:(id)sender forEvent:(UIEvent *)event;
@end
@interface DMWiFiHeaderRow : DMRow
@end
@interface DMWiFiSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@interface DMWiFiNetworkRow : DMRow
@property (nonatomic, strong) UIImageView *lockView, *barsView;
@property (nonatomic, copy) NSString *logTag;
@property (nonatomic) BOOL axSecure;
@property (nonatomic) NSInteger axBars;
@end
@interface DMWiFiCredentials : UIViewController
@property (nonatomic, copy) NSString *password, *username;
@property (nonatomic, assign) BOOL passwordRead;
@end
@interface DMWiFiPasswordField : UITextField
@property (nonatomic, copy) dispatch_block_t onEscape;
@end
@interface DMWiFiPasswordSheet : NSObject <UITextFieldDelegate>
@property (nonatomic, strong) id record;                    
@property (nonatomic, copy) NSString *ssid;
@property (nonatomic, strong) id context;                   
@property (nonatomic, strong) DMWiFiCredentials *credentials;
@property (nonatomic, copy) NSString *pending;              
@property (nonatomic, assign) BOOL joining;
@property (nonatomic, assign) int attempt;
@property (nonatomic, weak) UIView *overlay;
@property (nonatomic, strong) UIView *box;
@property (nonatomic, strong) DMWiFiPasswordField *field;
@property (nonatomic, strong) UILabel *errorLabel, *statusLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIButton *joinButton, *cancelButton, *showButton;
@property (nonatomic, weak) UIWindow *previousKey;          
@property (nonatomic, strong) id focusLock;                 
@property (nonatomic, assign) BOOL fake;                    
@end
@interface DMBattHeaderRow : DMRow
@end
@interface DMBattInfoRow : DMRow
@end
@interface DMBattValueRow : DMRow
@end
@interface DMBattSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@interface DMTextWindow : DMNativeWindow <UITextViewDelegate>
@property (nonatomic, copy) NSString *file;
- (instancetype)initWithFile:(NSString *)path text:(NSString *)text encoding:(NSStringEncoding)enc bom:(BOOL)bom editable:(BOOL)editable;
- (void)dm_save;
#if DEBUG
- (void)dm_debugType:(NSString *)s; - (NSString *)dm_debugState;
#endif
@end
@interface DMProcInfo : NSObject
@property (nonatomic) int pid, ppid, uid;
@property (nonatomic, copy) NSString *name;          
@property (nonatomic) uint64_t cpuNs;                
@property (nonatomic) uint64_t footprint, resident, disk;   
@property (nonatomic) int threads;                   
@property (nonatomic) BOOL haveStats;                
@property (nonatomic) BOOL isTraced;                 
@property (nonatomic) double cpuPercent;             
@end
@interface DMActivityMonitorWindow : DMNativeWindow <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
- (void)dm_focusSearch;
@end
@interface DMActivityMonitorWindow ()
- (void)dm_raceTest:(NSInteger)k;
@end
@interface DMMemMenuPillView : UIView
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UILabel *textLabel;
@end
@interface DMMemAppMenuRow : UIView
@property (nonatomic, strong) UILabel *nameLabel, *memLabel;
@property (nonatomic, strong) UIButton *quitButton, *relaunchButton;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic) int rootPid;
@end
@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIView *back, *labelBack;   
@property (nonatomic, strong) UILabel *label;
@property (nonatomic) BOOL selected, dropTarget;
@property (nonatomic) BOOL nameHidden;   
@property (nonatomic) CGFloat side;
@property (nonatomic, strong) UIColor *textColor;   
- (void)dm_setDropHover:(BOOL)on;   
@end
@interface DMDesktop : UIView <UIGestureRecognizerDelegate, UITextFieldDelegate, UIContextMenuInteractionDelegate, DMQuickLookBrowser>
@property (nonatomic, copy) NSString *folder;
- (instancetype)initWithFolder:(NSString *)folder;
- (void)dm_tick;
- (void)dm_detach;
- (void)dm_teardown;
- (BOOL)dm_shownAt:(CGPoint)sp;
- (DMDesktopItemView *)dm_itemViewAtScreen:(CGPoint)sp;
- (void)dm_takeDrop:(DMFDrag *)d at:(CGPoint)sp into:(NSString *)dest ontoFolder:(BOOL)ontoFolder;
- (void)dm_touchBegan:(UITouch *)t;
- (void)dm_event:(UIEvent *)e;
- (BOOL)dm_touchIsOursFor:(UIGestureRecognizer *)g;
- (void)dm_touchGivenAwayFor:(UIGestureRecognizer *)g;
- (BOOL)dm_hasKeys;
- (BOOL)dm_ownsKeys;
- (void)dm_setHasKeys:(BOOL)has;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)dm_made:(NSArray<NSString *> *)paths;
- (void)dm_fitRenameField;
- (NSString *)dm_placeStringFor:(NSString *)path;
- (void)dm_applyNames;   
- (void)dm_iconSizeChanged;   
- (void)dm_appIconsRedraw;    
- (void)dm_themeRefreshed;    
- (NSString *)dm_diagLine;   
- (void)dm_axOpen:(DMDesktopItemView *)v;
- (void)dm_foldersChanged:(NSSet<NSString *> *)folders;
- (void)dm_followPage;   
- (BOOL)dm_typingNow;    
- (void)dm_typingEnd:(NSString *)why;   
#if DEBUG
- (void)dm_debug:(NSString *)spec;
#endif
@end
@interface DMDesktop (Notes) <UITextViewDelegate>
- (void)dm_noteInit;
- (void)dm_noteTick;
- (void)dm_noteLayoutIn:(CGRect)area;
- (void)dm_noteTakeInto:(DMPlacer *)pl;
- (void)dm_noteStoreChanged;
- (UIView *)dm_noteHitAt:(CGPoint)p;
- (BOOL)dm_noteAtScreen:(CGPoint)sp;
- (UIAction *)dm_noteNewRowAt:(CGPoint)sp;
- (void)dm_noteTap:(UITapGestureRecognizer *)g;
- (BOOL)dm_noteAXActivate:(UIView *)v;
- (BOOL)dm_noteActive;
- (void)dm_noteEnd:(NSString *)why;
- (void)dm_noteFit;
- (BOOL)dm_noteGripAt:(CGPoint)sp;
- (BOOL)dm_noteKey:(UIKey *)key;
- (void)dm_noteTouchBegan:(UITouch *)t;
- (void)dm_notePrefChanged;
- (BOOL)dm_noteTrackBegin:(UIView *)at at:(CGPoint)sp;
- (BOOL)dm_noteTracked;
- (double)dm_noteHoldToMove;
- (void)dm_noteBarFirstMove:(UITouch *)t;
- (void)dm_noteHoldCueFor:(UITouch *)t;
- (void)dm_noteTakeTouch:(UITouch *)t;
- (void)dm_noteTapDown:(UITouch *)t;
- (void)dm_noteRenameEnd:(BOOL)keep refocus:(BOOL)refocus;
- (void)dm_notePagesOff;
- (void)dm_noteMarkPagesDirty;
- (BOOL)dm_notePageShownFor:(NSString *)key;
- (BOOL)dm_noteLiftAt:(CGPoint)sp;
- (void)dm_noteDragTo:(CGPoint)sp;
- (void)dm_noteDropAt:(CGPoint)sp;
- (BOOL)dm_noteHoldMenuFor:(UITouch *)t;
- (BOOL)dm_noteOwnsMenu:(UIContextMenuInteraction *)i;
- (UIContextMenuConfiguration *)dm_noteConfigFor:(UIContextMenuInteraction *)i at:(CGPoint)loc;
- (NSString *)dm_noteDiag;
#if DEBUG
- (void)dm_noteDebug:(NSString *)arg;
#endif
@end
@interface DMDesktop (Volumes)
- (void)dm_volumesChanged;
@end
@interface DMNoteView : UIView
@property (nonatomic, copy) NSString *noteId;
@property (nonatomic) int colorIndex;
- (void)dm_setBody:(NSString *)body;
- (void)dm_setName:(NSString *)name;   
- (NSUInteger)dm_bodyLength;
@end
@interface DMNoteTextView : UITextView
@end
@interface DMNoteBar : UIView
@property (nonatomic) BOOL nameHidden;
@property (nonatomic, weak) UITextField *field;
- (void)dm_setName:(NSString *)name;
@end
@interface DMNoteNameField : UITextField
@end
@interface DMNoteEditor : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *noteId;
@property (nonatomic, strong) DMNoteTextView *textView;
@property (nonatomic, strong) DMNoteBar *band;
@property (nonatomic, strong) UIView *gripL, *gripR;
@property (nonatomic, strong) UIPanGestureRecognizer *movePan;
@property (nonatomic, strong) UITapGestureRecognizer *barTap;   
@property (nonatomic) BOOL placed;
- (instancetype)initWithFrame:(CGRect)frame color:(int)color text:(NSString *)text name:(NSString *)name target:(id)target;
- (CGPoint)dm_smoothMove:(UIPanGestureRecognizer *)g inView:(UIView *)host;
- (CGPoint)dm_smoothResize:(UIPanGestureRecognizer *)g inView:(UIView *)host;
@end
@interface DMNotesPageView : UIView
@property (nonatomic, copy) NSString *pageId;
@end
@interface DMNotesState : NSObject <UITextFieldDelegate>
@property (nonatomic, weak) DMDesktop *desk;
@property (nonatomic, strong) UIView *layer;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMNoteView *> *views;
@property (nonatomic, weak) DMNoteView *track;          
@property (nonatomic) BOOL trackBar;                    
@property (nonatomic, weak) DMNoteView *cued;           
@property (nonatomic, weak) UITouch *tapTouch;          
@property (nonatomic) CFTimeInterval tapDownAt;         
@property (nonatomic) CGPoint tapDown;                  
@property (nonatomic, weak) DMNoteView *dragging;       
@property (nonatomic) CGPoint grab, liftAt, liftBefore;
@property (nonatomic) double liftCaught;
@property (nonatomic) BOOL liftDropping;
- (void)dm_markPagesDirty;
- (BOOL)dm_pagesNeedSyncShown:(BOOL)shown gen:(NSUInteger)gen scroll:(UIScrollView *)scroll area:(CGRect)area;
@property (nonatomic, strong) DMNoteEditor *editor;     
@property (nonatomic, copy) NSString *editFront;        
@property (nonatomic, weak) UIWindow *keyBefore;
@property (nonatomic) CGRect home, resizeStart;         
@property (nonatomic) BOOL resizing;                    
@property (nonatomic, strong) DMNoteNameField *nameField;   
@property (nonatomic, copy) NSString *barTapId;         
@property (nonatomic) CFTimeInterval barTapAt;

@property (nonatomic, copy) NSArray<NSString *> *pageIds;      
@property (nonatomic, copy) NSSet<NSString *> *hiddenIds;      
@property (nonatomic, copy) NSArray<UIView *> *pageLists;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMNotesPageView *> *pageLayers;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *pageLaidOut;   
@property (nonatomic, weak) UIView *dragFrom;                  
@property (nonatomic, strong) DMNoteView *rider;               
@property (nonatomic) int edgeSide, edgeTurns;
@property (nonatomic) long turnedTo;                           
@property (nonatomic) CFTimeInterval edgeSince;
@property (nonatomic) BOOL edgeTicking;
@end
@interface DMWPPlane : UIImageView
@property (nonatomic, copy) NSString *shownPath;   
@property (nonatomic) CGSize shownFor;             
@property (nonatomic) BOOL decoding;
@property (nonatomic, copy) NSString *failedPath;  
@property (nonatomic) CGSize failedFor;            
@property (nonatomic) BOOL sharedVariant;          
@property (nonatomic) BOOL topRead;                
@property (nonatomic) MSBDWPTop top;               
@end
@interface DMWPScrollWatch : NSObject
@end
@interface DMDesktop (LockFirstPageCleanUp)
- (void)dm_cleanUp;
@end
@interface DMDispSettingsView : UIView
@property (nonatomic, copy) NSString *display;
@property (nonatomic, copy) void (^onClose)(void);
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, assign) BOOL askingUseIPad;
- (instancetype)initWithDisplay:(NSString *)display;
- (void)dm_reload;
- (CGFloat)dm_contentHeightForWidth:(CGFloat)w;
- (NSString *)dm_state;
- (BOOL)dm_setRow:(NSString *)rowId value:(id)value;
- (BOOL)dm_resetRow:(NSString *)rowId;
- (void)dm_useIPadAsk;
- (void)dm_useIPadConfirmed;
@end
@interface DMDispSettingsWindow : DMNativeWindow
@property (nonatomic, strong) DMDispSettingsView *settings;
@end
@interface DMDispPanelMover : NSObject
@property (nonatomic, assign) CGPoint start;
@end
@interface DMPtrHoverRecognizer : UIHoverGestureRecognizer
@end
@interface DMPtrHover : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMMSWTile : UIView
@property (nonatomic, assign) DMMSWKind kind;
@property (nonatomic, copy) NSString *bundle;            
@property (nonatomic, weak) DMNativeWindow *native;      
@property (nonatomic, weak) UIView *source;              
@property (nonatomic, assign) CGRect sourceRect;         
@property (nonatomic, assign) CGRect layoutRect;         
@property (nonatomic, strong) UIView *inner;             
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, copy) NSString *title;
@end
@interface DMMSWTarget : NSObject <UIGestureRecognizerDelegate>
@end
@interface DMMSWSlotHolder : NSObject
@property (nonatomic, strong) id context;
@property (nonatomic) uint32_t slot;
@end
@interface DMMSWSlideDelegate : NSObject <CAAnimationDelegate>
@property (nonatomic, copy) void (^done)(void);
@end
@interface DMMSWRecTarget : NSObject
- (void)tick:(CADisplayLink *)l;
@end
@interface DMMSWModel : NSObject {
@public
    NSMutableArray<NSNumber *> *desks;   
    NSUInteger cur;                      
    id homeShot;                         
    double tickLast;                     
    NSNumber *tickPending;               
    int tickPendingSeen;
    BOOL broughtBack;                    
    double connectedAt;                  
}
@property (nonatomic, copy) NSString *key;        
@property (nonatomic, assign) double lastSeen;    
@end
@interface DMWinCardBar : UIView
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, weak) UIImageView *picture;
@property (nonatomic) CGFloat pictureRadius;
@end
@interface DMRStripCard : UIView
@property (nonatomic, copy) NSString *key;          
@property (nonatomic, copy) NSString *bundle;       
@property (nonatomic, strong) UIView *lift;         
@property (nonatomic, strong) UIView *shadow;       
@property (nonatomic, strong) UIView *pic;          
@property (nonatomic, strong) UIImageView *icon;    
@property (nonatomic) CGRect picRect;               
@property (nonatomic) MSBDRRect screenRect;         
@property (nonatomic) CFTimeInterval settledAt;     
@property (nonatomic) BOOL landing;                 
@property (nonatomic) BOOL going;                   
@property (nonatomic) BOOL hovering, pressed;       
@property (nonatomic) BOOL fingerDown;              
@property (nonatomic, strong) NSArray<UIView *> *stack;   
@property (nonatomic, strong) UILabel *badge;       
@end
@interface DMRStripPress : UIGestureRecognizer
@property (nonatomic) CGPoint down, last, prev;            
@property (nonatomic) CFTimeInterval downAt, lastAt, prevAt;
@property (nonatomic) BOOL pointer, secondary;
@property (nonatomic) UIKeyModifierFlags mods;
@end
@interface DMRStripDrag : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) UIView *holder, *pic;        
@property (nonatomic) double gx, gy, cw, ch, ww, wh;       
@end
@interface DMRStripTarget : NSObject
+ (instancetype)shared;
- (void)press:(DMRStripPress *)g;
- (void)handleTap:(UITapGestureRecognizer *)g;
- (void)handlePan:(UIPanGestureRecognizer *)g;
- (void)hover:(UIHoverGestureRecognizer *)g;
- (void)sysHover:(UIHoverGestureRecognizer *)g;
- (void)memoryWarning:(NSNotification *)n;
@end
@interface DMCCPPanelController : UIViewController
@end
@interface DMCCPHostView : UIView
@end
@interface DMCCPPanelView : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIPanGestureRecognizer *swipe;
@end
@interface DMCCPScrollView : UIScrollView
@end
@interface DMCCPPlaceholderTile : NSObject <DMCCTile>
- (instancetype)initWithRole:(int)role tileID:(NSString *)tid title:(NSString *)title symbol:(NSString *)symbol module:(NSString *)mid;
@end
@interface DMCCPAppleKeep : NSObject
@property (nonatomic, weak) UIView *cv, *home;
@property (nonatomic, weak) UIViewController *vc;
@property (nonatomic, strong) NSPointerArray *before;   
@property (nonatomic) BOOL hidden;
@property (nonatomic, strong) NSMapTable<UIView *, NSValue *> *transforms;   
@property (nonatomic, strong) NSMapTable<UIView *, NSNumber *> *alphas;
@end
@interface DMCCPGapWatch : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic) CFTimeInterval last, start, until;
@property (nonatomic) int frames, late, missed; @property (nonatomic) double worst, nominal;
@property (nonatomic, strong) NSMutableArray<NSString *> *lates;
@end
@interface DMCCTPageView : UIView
- (void)dm_fill:(NSArray *)items;
@end
@interface DMCCTSwitchRow : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UISwitch *toggle;
@end
@interface DMCCTFakeDevice : NSObject
@property (nonatomic, copy) NSString *name, *address;
@property (nonatomic) BOOL connected;
@end
@interface DMCCTAirplaneDelegate : NSObject
@end
@interface DMCCTSlider : UIView <UIGestureRecognizerDelegate>
@property (nonatomic) double value;
@property (nonatomic, readonly) BOOL tracking;
@property (nonatomic, copy) void (^onChange)(double value, BOOL done);
@property (nonatomic, copy) NSString *axName;
@property (nonatomic, copy) void (^onDetails)(void);
@property (nonatomic, strong) UIImageView *symbolView;
@property (nonatomic, strong) UIPanGestureRecognizer *drag;
- (void)dm_setValue:(double)v;
@end
@interface DMCCTTile : NSObject <DMCCTile>
@property (nonatomic) int role;
@property (nonatomic, copy) NSString *tid;
@property (nonatomic, strong) UIView *view;
@property (nonatomic) BOOL old;      
@property (nonatomic) BOOL locked;
@property (nonatomic) CGFloat scale;
- (void)dm_refresh;                  
@end
@interface DMCCTConnRow : UIControl
@property (nonatomic) int kind;
@property (nonatomic, strong) UIView *circle;
@property (nonatomic, strong) UIImageView *glyph, *chevron;
@property (nonatomic, strong) UILabel *title, *line;
@property (nonatomic) BOOL on, usable;
@property (nonatomic) MSBDCCTConnRow frames;
@property (nonatomic, copy) void (^onToggle)(void);
@property (nonatomic, copy) void (^onDetails)(void);
@end
@interface DMCCTConnectivityTile : DMCCTTile
@property (nonatomic, strong) NSArray<DMCCTConnRow *> *rows;
@property (nonatomic) int page;                 
@property (nonatomic, strong) DMCCTPageView *pageView;
@property (nonatomic, copy) NSString *pageSig;  
- (void)dm_openPage:(int)kind;
- (void)dm_pageChanged;
@end
@interface DMCCTDeviceRow : DMRow
@end
@interface DMCCTWideTile : DMCCTTile
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) UIImageView *chevronGlyph;
@property (nonatomic, strong) UIControl *chevron;   
@property (nonatomic, strong) DMCCTSlider *slider;
@property (nonatomic, copy) NSString *module;   
@property (nonatomic) BOOL usable;
@property (nonatomic, strong) DMCCTPageView *pageView;
@property (nonatomic, copy) NSString *pageSig;
@property (nonatomic) CFTimeInterval lastSet;
@property (nonatomic) int loggedPercent;   
@property (nonatomic) BOOL warmed;         
@end
@interface DMCCTNowPlayingTile : DMCCTTile
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *title, *line;
@property (nonatomic, strong) UIButton *play, *next;
@property (nonatomic, strong) UIControl *info;
@property (nonatomic) BOOL playing, hasApp, fetched;
@property (nonatomic, copy) NSString *artKey;
@property (nonatomic) unsigned gen;
@end
@interface DMCC18RouteView : UIView
@end
@interface DMCC18RowView : UIView
@end
@interface DMCC18TileHost : UIViewController <CCUIContentModuleContentViewController>
@property (nonatomic) int role;
@property (nonatomic, strong) DMCCTTile *tile;
@property (nonatomic) long long gridSizeClass;   
@property (nonatomic) BOOL stateRead;
@end
@interface DMAPHeadsetRec : NSObject
@property (nonatomic, copy) NSString *name, *address;
@property (nonatomic) long long productId;
@property (nonatomic) int level;
@property (nonatomic) BOOL apple, connected, fake;
@property (nonatomic) BOOL phones;   
@property (nonatomic, strong) id device;   
@end
@interface DMAPRouteRec : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic) unsigned type, modes;
@property (nonatomic) int current;
@end
@interface DMAPBatteryWatch : NSObject
@property (nonatomic) unsigned gen;
- (void)connectedDevicesDidChange:(NSArray *)devices;
@end
@interface DMAPHeaderRow : DMRow
@end
@interface DMAPSectionRow : DMRow
@end
@interface DMAPInfoRow : DMRow
@end
@interface DMAPStripRow : UIView
@property (nonatomic, copy) NSString *axText;
@end
@interface DMLAItem : NSObject
@property (nonatomic) int kind;
@property (nonatomic, copy) NSString *uid, *bundleID, *title, *subtitle;
@property (nonatomic) double endedAt;         
@property (nonatomic) double rank;            
@property (nonatomic) BOOL fake;              

@property (nonatomic) int timerState;         
@property (nonatomic) double fireAt;          
@property (nonatomic) double left;            
@property (nonatomic) BOOL current;           
@property (nonatomic, strong) id timerObj;    

@property (nonatomic) BOOL connected, held, incoming, muted, video;
@property (nonatomic) BOOL onThisDevice;      
@property (nonatomic) double callStart;       
@property (nonatomic, strong) id call;        

@property (nonatomic) BOOL playing;
@property (nonatomic) double pausedAt;        
@property (nonatomic, strong) UIImage *art;
@property (nonatomic, copy) NSString *artKey;
@property (nonatomic) double elapsed, elapsedStamp, rate, duration;   
@end
@interface DMLABars : UIView
@property (nonatomic) BOOL moving;
- (void)dm_layoutWithScale:(CGFloat)k;
@end
@interface DMLAPill : DMAXButton
@property (nonatomic, copy) NSString *uid;           
@property (nonatomic, copy) NSArray<NSString *> *uids;   
@property (nonatomic, strong) UIView *capsule;
@property (nonatomic, strong) UIImageView *glyph;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) DMLABars *bars;
@property (nonatomic, copy) NSString *shape;         
@property (nonatomic) BOOL lit;
@property (nonatomic) CGFloat layoutH, layoutK;   
@end
@interface DMLASection : UIView
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSString *signature;
- (void)dm_refresh;
@end
@interface DMLAScrubber : UIControl
@property (nonatomic) double duration, position;   
@property (nonatomic) BOOL dragging;
@property (nonatomic, strong) UIView *track, *fill, *knob;
@end
@interface DMLANowSection : DMLASection
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *title, *line, *from, *to;
@property (nonatomic, strong) DMLAScrubber *scrub;
@property (nonatomic, strong) UIButton *play;
@end
@interface DMLATimerSection : DMLASection
@property (nonatomic, strong) UILabel *countLabel;
@property (nonatomic, strong) UIButton *toggle;
@end
@interface DMLACallSection : DMLASection
@property (nonatomic, strong) UILabel *status;
@end
@interface DMLAAppSection : DMLASection
@property (nonatomic) BOOL hostsLive;   
@end
@interface DMLAActivityObserver : NSObject
@end
@interface DMLAHostDelegate : NSObject
@property (nonatomic, copy) NSString *uid;
@end
@interface DMLAHostRecord : NSObject
@property (nonatomic, strong) UIViewController *host, *parent;
@property (nonatomic, strong) DMLAHostDelegate *delegate;
@property (nonatomic, strong) UIView *slot;
@property (nonatomic) BOOL appeared;
@end
@interface DMHoverHandler : NSObject
@property (nonatomic, copy) void (^block)(UIHoverGestureRecognizer *);
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMTitleTapSwitch : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *fg, *host;
@property (nonatomic, weak) UIButton *current;
- (UIButton *)titleAt:(CGPoint)p;
- (void)tapped:(UITapGestureRecognizer *)g;
@end
@interface DMLightCell : UIButton
@property (nonatomic, strong) UIView *dot;
@property (nonatomic, strong) UIImageView *glyph;
@end
@interface DMLights : UIView
@property (nonatomic, strong) NSArray<DMLightCell *> *cells;
@property (nonatomic, assign) CGFloat dotCenterY;
@property (nonatomic, assign) CGFloat scale;   
                                               
@property (nonatomic, assign) BOOL greenHidden;   
@property (nonatomic, assign) BOOL greenDisabled;   
@property (nonatomic, copy) NSString *barKey;   
@end
@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
- (void)dm_layoutLogoBody;
@end
@interface DMTNRow : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) id request;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, strong) UIView *slide;        
@property (nonatomic, strong) UIView *clearBack;    
@property (nonatomic, strong) UIView *xButton;      
@property (nonatomic) CGFloat openOffset;           
@property (nonatomic, strong) UIView *card;         
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UIView *separator;
@property (nonatomic) BOOL leaving;
@end
@interface DMTNTarget : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@interface DMTouchSinkView : UIView
@end
@interface DMTodayOutsideTap : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)tapped:(UIControl *)c event:(UIEvent *)e;
- (void)widgetTap:(UITapGestureRecognizer *)g;
@end
@interface DMStripState : NSObject {
@public
    MSBDStripIn in;
    int first, count, display;
    BOOL rtl, ours;   
    CGFloat k;
    CGFloat shownEnd;   
    CGFloat stableEnd;  
}
@property (nonatomic, copy) NSArray<NSString *> *names;
@property (nonatomic, copy) NSString *bundle;
@end
@interface DMStripHandler : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *fg;
@property (nonatomic, weak) UIPanGestureRecognizer *touch, *swipe, *wheel;
@property (nonatomic, weak) UIHoverGestureRecognizer *hover;
@property (nonatomic) int began;
@property (nonatomic) CFTimeInterval wheelAt;
@property (nonatomic) BOOL pointerIn;     
@property (nonatomic) CGPoint pointerAt;
@end
@interface _UIContextMenuContainerView : UIView
@end
@interface UIWindow (DMPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMStartupWatcher : NSObject
- (void)frame:(CADisplayLink *)link;
@end
@interface SBGrabberTongue : NSObject
- (UIGestureRecognizer *)edgePullGestureRecognizer;
- (NSUInteger)screenEdge;
- (NSString *)name;
@end
@interface SBControlCenterController : NSObject
- (UIGestureRecognizer *)statusBarPullGestureRecognizer;
@end
@interface MSBDSpikeHoverSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMClockBalancer : NSObject
- (void)frame:(CADisplayLink *)link;
@end
@interface DMA5HeldPicture : UIView
@property (nonatomic) CGSize pictureSize;
@property (nonatomic) BOOL keepsRightEdge;
@end
@interface DMA5GripBox : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *handle;
- (void)watchHandle;
@end
@interface DMA5CornerMinimum : NSObject
+ (instancetype)shared;
@end
@interface DMA5DragState : NSObject
@property (nonatomic, weak) UITouch *downTouch, *followTouch;
@property (nonatomic) NSTimeInterval downStamp;
@property (nonatomic) CGPoint began, before, lastAt, lastWay, handOff;
@property (nonatomic) double caught;
@property (nonatomic) BOOL downTwo, follows, hadMulti, handed;
@end
@interface DMA5DragGuard : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@interface DMA5Follow : NSObject { @public int phase, quiet; CFTimeInterval caughtAt, phaseAt; BOOL back, again, settle, fixed, opened; }
@end
@interface DMA5FollowTicker : NSObject
- (void)tick:(CADisplayLink *)link;
@end
@interface DMA5WakeTrace : NSObject
@property (nonatomic) CFTimeInterval start, until;
@property (nonatomic, strong) NSMutableDictionary<NSValue *, NSString *> *last;
@property (nonatomic, strong) CADisplayLink *link;
- (void)tick:(CADisplayLink *)l;
@end
@interface DMA5FrameWatcher : NSObject
- (void)tick:(CADisplayLink *)link;
- (void)frameBody:(CADisplayLink *)link keep:(BOOL)keepOverlay;
@end
@interface SBIconController : UIViewController
@end
@interface SBCoverSheetSystemGesturesDelegate : NSObject
- (UIGestureRecognizer *)indirectPresentGestureRecognizer;
@end
@interface _SBTopAffordanceView : UIView
@end
@interface BNContentViewController : UIViewController
- (id)_presentableForGestureInView:(UIView *)view;
- (void)_dismissPresentable:(id)presentable withReason:(NSString *)reason animated:(BOOL)animated userInfo:(id)userInfo;
@end
@interface DMBannerHelper : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *banner;
@property (nonatomic, strong) UIButton *closeButton, *optionsButton;
@end
@interface DMStatusBarHover : NSObject
+ (instancetype)shared;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMPtrStripHover : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMShiftBakeRecognizer : UIGestureRecognizer <UIGestureRecognizerDelegate>
@property (nonatomic) CGPoint start;
@property (nonatomic, weak) UITouch *down;   // (the press resting on it, DMAutoHidePressHolds)
@end
@interface DMTVStripHover : NSObject
+ (instancetype)shared;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface UNSApplicationLauncher : NSObject
@end
@interface SBFluidSwitcherItemContainer : UIView
@end
@interface SBTopAffordanceDotsView : UIButton
@end
@interface SBReusableSnapshotItemContainer : UIView
@end
@interface DMSMTitleBar : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, copy) NSString *key;   
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) NSArray<UIButton *> *lights;
@property (nonatomic, weak) UIView *card;





@property (nonatomic, weak) UITouch *downTouch, *followTouch;
@property (nonatomic, weak) UIWindow *downWindow;
@property (nonatomic) CGPoint downAt, panBegan, panBefore, lastAt, lastWay, handOff;
@property (nonatomic) NSTimeInterval downStamp;
@property (nonatomic) CGFloat caught;
@property (nonatomic) BOOL downTwo, follows, handed;
@end
@interface SBAppSwitcherPageView : UIView
- (void)setMaskedCorners:(unsigned long long)m;
- (unsigned long long)maskedCorners;
@end
@interface SBAppResizeGrabberView : UIView
@end
@interface SBMutableChamoisOverlappingModel : NSObject
@end
@interface DMRZTaker : NSObject { @public __weak UIView *view; __weak UIView *win; __weak UIView *handle; unsigned pos; int kind; CGRect at, local; __weak UIScreen *screen; }
@end
@interface DMRZGripSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMPtrShakeSink : NSObject
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@interface DMTitleTapTarget : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end
@interface DMPinBarButtonTarget : NSObject
@property (nonatomic, copy) NSString *pinKey;
- (void)dm_pinTapped:(UIButton *)sender;
@end
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
@interface DMFinderWindow (MSBDDebugMethods)
- (void)dm_shareNamed:(NSString *)name;
- (void)dm_openNamed:(NSString *)name;
- (void)dm_toggleView;
- (void)dm_dump;
@end

// ---- Internal cross-TU function bridges (MSBD_INTERNAL, hidden visibility) ----
MSBD_INTERNAL UIPanGestureRecognizer * MSBD_DBG_DMA5AerialDrag(UIView *stage);
#define DMA5AerialDrag MSBD_DBG_DMA5AerialDrag
MSBD_INTERNAL void MSBD_DBG_DMA5CornersInfo(void);
#define DMA5CornersInfo MSBD_DBG_DMA5CornersInfo
MSBD_INTERNAL BOOL MSBD_DBG_DMA5DragAllowedAt(UIView *stage, CGPoint p);
#define DMA5DragAllowedAt MSBD_DBG_DMA5DragAllowedAt
MSBD_INTERNAL void MSBD_DBG_DMA5PictureLeakTest(UIView *stage);
#define DMA5PictureLeakTest MSBD_DBG_DMA5PictureLeakTest
MSBD_INTERNAL NSString * MSBD_DBG_DMA5Types(const char *enc);
#define DMA5Types MSBD_DBG_DMA5Types
MSBD_INTERNAL void MSBD_DBG_DMALGalleryDump(void);
#define DMALGalleryDump MSBD_DBG_DMALGalleryDump
MSBD_INTERNAL void MSBD_DBG_DMAMAsk(NSString *bundle, BOOL force);
#define DMAMAsk MSBD_DBG_DMAMAsk
MSBD_INTERNAL void MSBD_DBG_DMAMDebugTrigger(NSString *cmd);
#define DMAMDebugTrigger MSBD_DBG_DMAMDebugTrigger
MSBD_INTERNAL NSArray * MSBD_DBG_DMAMRows(NSString *bundle, NSString *menu);
#define DMAMRows MSBD_DBG_DMAMRows
MSBD_INTERNAL void MSBD_DBG_DMAPFakeBarItem(NSString *args);
#define DMAPFakeBarItem MSBD_DBG_DMAPFakeBarItem
MSBD_INTERNAL BOOL MSBD_DBG_DMAPTrigger(NSString *cmd);
#define DMAPTrigger MSBD_DBG_DMAPTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMAXRunning(void);
#define DMAXRunning MSBD_DBG_DMAXRunning
MSBD_INTERNAL void MSBD_DBG_DMActMonProbe(void);
#define DMActMonProbe MSBD_DBG_DMActMonProbe
MSBD_INTERNAL SBApplication * MSBD_DBG_DMActiveApp(void);
#define DMActiveApp MSBD_DBG_DMActiveApp
MSBD_INTERNAL DMEngine MSBD_DBG_DMActiveEngine(void);
#define DMActiveEngine MSBD_DBG_DMActiveEngine
MSBD_INTERNAL void MSBD_DBG_DMActivityMonitorOpen(void);
#define DMActivityMonitorOpen MSBD_DBG_DMActivityMonitorOpen
MSBD_INTERNAL void MSBD_DBG_DMAerial5GiveBackPrefs(NSString *why);
#define DMAerial5GiveBackPrefs MSBD_DBG_DMAerial5GiveBackPrefs
MSBD_INTERNAL void MSBD_DBG_DMAerial5SwallowPrefs(NSString *why);
#define DMAerial5SwallowPrefs MSBD_DBG_DMAerial5SwallowPrefs
MSBD_INTERNAL void MSBD_DBG_DMAerialClose(NSString *bundleID);
#define DMAerialClose MSBD_DBG_DMAerialClose
MSBD_INTERNAL NSString * MSBD_DBG_DMAerialImageUUID(void);
#define DMAerialImageUUID MSBD_DBG_DMAerialImageUUID
MSBD_INTERNAL UIView * MSBD_DBG_DMAerialKeyboardHostIn(UIWindow *w);
#define DMAerialKeyboardHostIn MSBD_DBG_DMAerialKeyboardHostIn
MSBD_INTERNAL void MSBD_DBG_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void));
#define DMAerialMoveStage MSBD_DBG_DMAerialMoveStage
MSBD_INTERNAL BOOL MSBD_DBG_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing);
#define DMAerialResolveObfuscated MSBD_DBG_DMAerialResolveObfuscated
MSBD_INTERNAL SEL MSBD_DBG_DMAerialSel(NSString *name);
#define DMAerialSel MSBD_DBG_DMAerialSel
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMAerialStages(void);
#define DMAerialStages MSBD_DBG_DMAerialStages
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMAerialStagesAll(void);
#define DMAerialStagesAll MSBD_DBG_DMAerialStagesAll
MSBD_INTERNAL BOOL MSBD_DBG_DMAerialToggleOn(void);
#define DMAerialToggleOn MSBD_DBG_DMAerialToggleOn
MSBD_INTERNAL void MSBD_DBG_DMAerialTrigger(NSString *bundleID, CGRect frame);
#define DMAerialTrigger MSBD_DBG_DMAerialTrigger
MSBD_INTERNAL UIWindow * MSBD_DBG_DMAerialWindow(void);
#define DMAerialWindow MSBD_DBG_DMAerialWindow
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMAllWindows(void);
#define DMAllWindows MSBD_DBG_DMAllWindows
MSBD_INTERNAL UIViewController * MSBD_DBG_DMAnyContextMenuVC(UIWindow **inWindow);
#define DMAnyContextMenuVC MSBD_DBG_DMAnyContextMenuVC
MSBD_INTERNAL SBApplication * MSBD_DBG_DMAppForBundle(NSString *bundleID);
#define DMAppForBundle MSBD_DBG_DMAppForBundle
MSBD_INTERNAL BOOL MSBD_DBG_DMAppNeedsFullScreen(NSString *bundleID);
#define DMAppNeedsFullScreen MSBD_DBG_DMAppNeedsFullScreen
MSBD_INTERNAL void MSBD_DBG_DMAppSizeDebugTrigger(NSString *cmd);
#define DMAppSizeDebugTrigger MSBD_DBG_DMAppSizeDebugTrigger
MSBD_INTERNAL void MSBD_DBG_DMAppStoreUpdates(void);
#define DMAppStoreUpdates MSBD_DBG_DMAppStoreUpdates
MSBD_INTERNAL void MSBD_DBG_DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot);
#define DMApplyHalfQuarterSwap MSBD_DBG_DMApplyHalfQuarterSwap
BOOL DMAudioInCall(NSString *bid);
BOOL DMAudioIsSourceMuted(NSString *bid);
MSBD_INTERNAL void MSBD_DBG_DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged);
#define DMAudioSingleSourceUpdate MSBD_DBG_DMAudioSingleSourceUpdate
MSBD_INTERNAL float MSBD_DBG_DMAudioVolumeForBundle(NSString *bid);
#define DMAudioVolumeForBundle MSBD_DBG_DMAudioVolumeForBundle
MSBD_INTERNAL int MSBD_DBG_DMAudioVolumeToken(NSString *bid);
#define DMAudioVolumeToken MSBD_DBG_DMAudioVolumeToken
MSBD_INTERNAL void MSBD_DBG_DMAutoHideDebugInfo(void);
#define DMAutoHideDebugInfo MSBD_DBG_DMAutoHideDebugInfo
MSBD_INTERNAL void MSBD_DBG_DMAutoHideRefreshTimerIfStarted(void);
#define DMAutoHideRefreshTimerIfStarted MSBD_DBG_DMAutoHideRefreshTimerIfStarted
MSBD_INTERNAL void MSBD_DBG_DMBannerDebug(NSString *what);
#define DMBannerDebug MSBD_DBG_DMBannerDebug
MSBD_INTERNAL void MSBD_DBG_DMBannerStyleLook(NSString *why);
#define DMBannerStyleLook MSBD_DBG_DMBannerStyleLook
MSBD_INTERNAL BOOL MSBD_DBG_DMBannerStyleSwitchDue(void);
#define DMBannerStyleSwitchDue MSBD_DBG_DMBannerStyleSwitchDue
MSBD_INTERNAL BOOL MSBD_DBG_DMBannersOn(void);
#define DMBannersOn MSBD_DBG_DMBannersOn
MSBD_INTERNAL CGFloat MSBD_DBG_DMBarCopyHeight(UIView *fg);
#define DMBarCopyHeight MSBD_DBG_DMBarCopyHeight
MSBD_INTERNAL id MSBD_DBG_DMBarFrontInUseIdentity(void);
#define DMBarFrontInUseIdentity MSBD_DBG_DMBarFrontInUseIdentity
MSBD_INTERNAL int MSBD_DBG_DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native);
#define DMBarFrontOn MSBD_DBG_DMBarFrontOn
MSBD_INTERNAL BOOL MSBD_DBG_DMBarLockedNow(void);
#define DMBarLockedNow MSBD_DBG_DMBarLockedNow
MSBD_INTERNAL double MSBD_DBG_DMBarSizeBatteryScale(id battery);
#define DMBarSizeBatteryScale MSBD_DBG_DMBarSizeBatteryScale
MSBD_INTERNAL id MSBD_DBG_DMBarSizeObjectOf(id o, const char *name);
#define DMBarSizeObjectOf MSBD_DBG_DMBarSizeObjectOf
MSBD_INTERNAL CGRect MSBD_DBG_DMBarUntransformed(UIView *v);
#define DMBarUntransformed MSBD_DBG_DMBarUntransformed
MSBD_INTERNAL BOOL MSBD_DBG_DMBattTrigger(NSString *cmd);
#define DMBattTrigger MSBD_DBG_DMBattTrigger
MSBD_INTERNAL NSString * MSBD_DBG_DMBoolStr(id obj, NSString *name);
#define DMBoolStr MSBD_DBG_DMBoolStr
MSBD_INTERNAL void MSBD_DBG_DMCC18DebugTrigger(NSString *cmd);
#define DMCC18DebugTrigger MSBD_DBG_DMCC18DebugTrigger
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddDecide(NSString *when);
#define DMCCAutoAddDecide MSBD_DBG_DMCCAutoAddDecide
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddInit(void);
#define DMCCAutoAddInit MSBD_DBG_DMCCAutoAddInit
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddMark(NSString *key, NSString *value);
#define DMCCAutoAddMark MSBD_DBG_DMCCAutoAddMark
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddMeasureNow(NSString *when);
#define DMCCAutoAddMeasureNow MSBD_DBG_DMCCAutoAddMeasureNow
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddRects(void);
#define DMCCAutoAddRects MSBD_DBG_DMCCAutoAddRects
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddReport(void);
#define DMCCAutoAddReport MSBD_DBG_DMCCAutoAddReport
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddTestList(NSString *mid, BOOL add);
#define DMCCAutoAddTestList MSBD_DBG_DMCCAutoAddTestList
MSBD_INTERNAL void MSBD_DBG_DMCCPDebugTrigger(NSString *cmd);
#define DMCCPDebugTrigger MSBD_DBG_DMCCPDebugTrigger
MSBD_INTERNAL void MSBD_DBG_DMCCProbeIvarPath(NSString *spec);
#define DMCCProbeIvarPath MSBD_DBG_DMCCProbeIvarPath
MSBD_INTERNAL void MSBD_DBG_DMCCProbeOpen(BOOL show);
#define DMCCProbeOpen MSBD_DBG_DMCCProbeOpen
MSBD_INTERNAL void MSBD_DBG_DMCCProbeProtocol(NSString *name);
#define DMCCProbeProtocol MSBD_DBG_DMCCProbeProtocol
MSBD_INTERNAL void MSBD_DBG_DMCCProbeSettings(void);
#define DMCCProbeSettings MSBD_DBG_DMCCProbeSettings
MSBD_INTERNAL void MSBD_DBG_DMCCProbeSizes(void);
#define DMCCProbeSizes MSBD_DBG_DMCCProbeSizes
MSBD_INTERNAL id MSBD_DBG_DMCCSettingsProvider(void);
#define DMCCSettingsProvider MSBD_DBG_DMCCSettingsProvider
MSBD_INTERNAL void MSBD_DBG_DMCCStyleLook(NSString *why);
#define DMCCStyleLook MSBD_DBG_DMCCStyleLook
MSBD_INTERNAL BOOL MSBD_DBG_DMCCStyleSwitchDue(void);
#define DMCCStyleSwitchDue MSBD_DBG_DMCCStyleSwitchDue
MSBD_INTERNAL BOOL MSBD_DBG_DMCCTDebugTrigger(NSString *cmd);
#define DMCCTDebugTrigger MSBD_DBG_DMCCTDebugTrigger
MSBD_INTERNAL void MSBD_DBG_DMCPUSample(double seconds);
#define DMCPUSample MSBD_DBG_DMCPUSample
MSBD_INTERNAL id MSBD_DBG_DMCall(id obj, NSString *name);
#define DMCall MSBD_DBG_DMCall
void DMClockDiag(void);
void DMClockTree(void);
MSBD_INTERNAL void MSBD_DBG_DMCloseMenuIfOrientationStale(void);
#define DMCloseMenuIfOrientationStale MSBD_DBG_DMCloseMenuIfOrientationStale
MSBD_INTERNAL void MSBD_DBG_DMCloseOverlay(void);
#define DMCloseOverlay MSBD_DBG_DMCloseOverlay
MSBD_INTERNAL id MSBD_DBG_DMCmdTabSelectedItem(id vc);
#define DMCmdTabSelectedItem MSBD_DBG_DMCmdTabSelectedItem
MSBD_INTERNAL void MSBD_DBG_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out);
#define DMCollectClassNames MSBD_DBG_DMCollectClassNames
MSBD_INTERNAL id MSBD_DBG_DMControlCenterController(void);
#define DMControlCenterController MSBD_DBG_DMControlCenterController
MSBD_INTERNAL BOOL MSBD_DBG_DMCoverSheetShown(void);
#define DMCoverSheetShown MSBD_DBG_DMCoverSheetShown
MSBD_INTERNAL void MSBD_DBG_DMCustomShortcutsDebug(NSString *cmd);
#define DMCustomShortcutsDebug MSBD_DBG_DMCustomShortcutsDebug
MSBD_INTERNAL UIView * MSBD_DBG_DMDateStringView(UIView *container);
#define DMDateStringView MSBD_DBG_DMDateStringView
MSBD_INTERNAL CGFloat MSBD_DBG_DMDesiredWindowLevel(void);
#define DMDesiredWindowLevel MSBD_DBG_DMDesiredWindowLevel
MSBD_INTERNAL UIView * MSBD_DBG_DMDesktopFindPageOne(void);
#define DMDesktopFindPageOne MSBD_DBG_DMDesktopFindPageOne
MSBD_INTERNAL NSString * MSBD_DBG_DMDispKeyOfScreen(UIScreen *s);
#define DMDispKeyOfScreen MSBD_DBG_DMDispKeyOfScreen
MSBD_INTERNAL BOOL MSBD_DBG_DMDispSettingsTrigger(NSString *cmd);
#define DMDispSettingsTrigger MSBD_DBG_DMDispSettingsTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMTVTurnTrigger(NSString *cmd);
#define DMTVTurnTrigger MSBD_DBG_DMTVTurnTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMDispSpikeTrigger(NSString *cmd);
#define DMDispSpikeTrigger MSBD_DBG_DMDispSpikeTrigger
MSBD_INTERNAL int MSBD_DBG_DMDockSideNow(CGSize screen);
#define DMDockSideNow MSBD_DBG_DMDockSideNow
MSBD_INTERNAL double MSBD_DBG_DMDockSideStripNow(CGSize screen, int side);
#define DMDockSideStripNow MSBD_DBG_DMDockSideStripNow
MSBD_INTERNAL void MSBD_DBG_DMDockTrashTest(NSString *spec);
#define DMDockTrashTest MSBD_DBG_DMDockTrashTest
MSBD_INTERNAL void MSBD_DBG_DMDumpViewTree(UIView *v, int depth);
#define DMDumpViewTree MSBD_DBG_DMDumpViewTree
MSBD_INTERNAL CGFloat MSBD_DBG_DMEffectiveAlpha(UIView *v);
#define DMEffectiveAlpha MSBD_DBG_DMEffectiveAlpha
MSBD_INTERNAL UIView * MSBD_DBG_DMEnclosingTile(UIView *v, BOOL stockToo);
#define DMEnclosingTile MSBD_DBG_DMEnclosingTile
MSBD_INTERNAL NSString * MSBD_DBG_DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed);
#define DMEngineWarningText MSBD_DBG_DMEngineWarningText
MSBD_INTERNAL UIScreen * MSBD_DBG_DMExternalScreenOf(UIView *v);
#define DMExternalScreenOf MSBD_DBG_DMExternalScreenOf
MSBD_INTERNAL UIView * MSBD_DBG_DMFDDownloadsIconAt(CGPoint sp);
#define DMFDDownloadsIconAt MSBD_DBG_DMFDDownloadsIconAt
MSBD_INTERNAL NSString * MSBD_DBG_DMFDIconFolder(UIView *icon);
#define DMFDIconFolder MSBD_DBG_DMFDIconFolder
MSBD_INTERNAL BOOL MSBD_DBG_DMFFTrigger(NSString *cmd);
#define DMFFTrigger MSBD_DBG_DMFFTrigger
MSBD_INTERNAL void MSBD_DBG_DMFakeResize(CGFloat dx, CGFloat dy);
#define DMFakeResize MSBD_DBG_DMFakeResize
MSBD_INTERNAL void MSBD_DBG_DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w);
#define DMFindByClass MSBD_DBG_DMFindByClass
MSBD_INTERNAL UIView * MSBD_DBG_DMFindForegroundView(UIView *v);
#define DMFindForegroundView MSBD_DBG_DMFindForegroundView
MSBD_INTERNAL UIView * MSBD_DBG_DMFindIconView(UIView *v, NSString *bundleID);
#define DMFindIconView MSBD_DBG_DMFindIconView
MSBD_INTERNAL UIView * MSBD_DBG_DMFindMilkyWayWindow(NSString *bundleID);
#define DMFindMilkyWayWindow MSBD_DBG_DMFindMilkyWayWindow
MSBD_INTERNAL DMFinderWindow * MSBD_DBG_DMFinderFront(void);
#define DMFinderFront MSBD_DBG_DMFinderFront
MSBD_INTERNAL void MSBD_DBG_DMFinderICleanRespring(NSString *line);
#define DMFinderICleanRespring MSBD_DBG_DMFinderICleanRespring
MSBD_INTERNAL void MSBD_DBG_DMFinderOpen(NSString *path, BOOL newWindow);
#define DMFinderOpen MSBD_DBG_DMFinderOpen
MSBD_INTERNAL void MSBD_DBG_DMFinderTestDragTo(NSString *spec);
#define DMFinderTestDragTo MSBD_DBG_DMFinderTestDragTo
MSBD_INTERNAL UIView * MSBD_DBG_DMFirstStringView(UIView *container);
#define DMFirstStringView MSBD_DBG_DMFirstStringView
MSBD_INTERNAL BOOL MSBD_DBG_DMFitEnabled(void);
#define DMFitEnabled MSBD_DBG_DMFitEnabled
MSBD_INTERNAL void MSBD_DBG_DMFitGroupForget(NSString *bundleID);
#define DMFitGroupForget MSBD_DBG_DMFitGroupForget
MSBD_INTERNAL void MSBD_DBG_DMFitWindowContent(UIView *window, BOOL swapForLandscape);
#define DMFitWindowContent MSBD_DBG_DMFitWindowContent
MSBD_INTERNAL id MSBD_DBG_DMFloatingDockController(void);
#define DMFloatingDockController MSBD_DBG_DMFloatingDockController
MSBD_INTERNAL uint64_t MSBD_DBG_DMFootprintBytes(int pid);
#define DMFootprintBytes MSBD_DBG_DMFootprintBytes
MSBD_INTERNAL void MSBD_DBG_DMForceQuit(SBApplication *app);
#define DMForceQuit MSBD_DBG_DMForceQuit
MSBD_INTERNAL void MSBD_DBG_DMForceQuitAll(void);
#define DMForceQuitAll MSBD_DBG_DMForceQuitAll
MSBD_INTERNAL void MSBD_DBG_DMForceQuitBundle(NSString *bundleID);
#define DMForceQuitBundle MSBD_DBG_DMForceQuitBundle
MSBD_INTERNAL SBApplication * MSBD_DBG_DMFrontApp(void);
#define DMFrontApp MSBD_DBG_DMFrontApp
MSBD_INTERNAL BOOL MSBD_DBG_DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots);
#define DMHalfQuarterPlan MSBD_DBG_DMHalfQuarterPlan
MSBD_INTERNAL BOOL MSBD_DBG_DMHardwareKeyboardAttached(void);
#define DMHardwareKeyboardAttached MSBD_DBG_DMHardwareKeyboardAttached
MSBD_INTERNAL UIView * MSBD_DBG_DMHostFor(UIView *fg);
#define DMHostFor MSBD_DBG_DMHostFor
MSBD_INTERNAL NSString * MSBD_DBG_DMIconViewApp(id iconView);
#define DMIconViewApp MSBD_DBG_DMIconViewApp
MSBD_INTERNAL void MSBD_DBG_DMInitTodayOffsetProbe(void);
#define DMInitTodayOffsetProbe MSBD_DBG_DMInitTodayOffsetProbe
MSBD_INTERNAL BOOL MSBD_DBG_DMIsSceneOfBundle(id s, NSString *bundle);
#define DMIsSceneOfBundle MSBD_DBG_DMIsSceneOfBundle
MSBD_INTERNAL BOOL MSBD_DBG_DMIsZetsuWindow(id v);
#define DMIsZetsuWindow MSBD_DBG_DMIsZetsuWindow
MSBD_INTERNAL NSString * MSBD_DBG_DMJailbreakAfterRestart(void);
#define DMJailbreakAfterRestart MSBD_DBG_DMJailbreakAfterRestart
MSBD_INTERNAL NSString * MSBD_DBG_DMJailbreakTitle(void);
#define DMJailbreakTitle MSBD_DBG_DMJailbreakTitle
MSBD_INTERNAL void MSBD_DBG_DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active);
#define DMKBGateList MSBD_DBG_DMKBGateList
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyLogHides(UIPress *p);
#define DMKeyLogHides MSBD_DBG_DMKeyLogHides
void DMKeyboardDockWatchFlag(void);
MSBD_INTERNAL id MSBD_DBG_DMKeyboardFocusController(void);
#define DMKeyboardFocusController MSBD_DBG_DMKeyboardFocusController
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyboardHostIsContainer(UIView *v);
#define DMKeyboardHostIsContainer MSBD_DBG_DMKeyboardHostIsContainer
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyboardHostIsWholeScreen(UIView *v);
#define DMKeyboardHostIsWholeScreen MSBD_DBG_DMKeyboardHostIsWholeScreen
MSBD_INTERNAL id MSBD_DBG_DMKeyboardHostOwningScene(UIView *host);
#define DMKeyboardHostOwningScene MSBD_DBG_DMKeyboardHostOwningScene
MSBD_INTERNAL UIView * MSBD_DBG_DMKeyboardPresentingHost(void);
#define DMKeyboardPresentingHost MSBD_DBG_DMKeyboardPresentingHost
MSBD_INTERNAL uint64_t MSBD_DBG_DMKeyboardSenderID(void);
#define DMKeyboardSenderID MSBD_DBG_DMKeyboardSenderID
MSBD_INTERNAL UIView * MSBD_DBG_DMKeyboardWindowHit(UIWindow *w, CGPoint wp);
#define DMKeyboardWindowHit MSBD_DBG_DMKeyboardWindowHit
MSBD_INTERNAL BOOL MSBD_DBG_DMLATrigger(NSString *cmd);
#define DMLATrigger MSBD_DBG_DMLATrigger
MSBD_INTERNAL void MSBD_DBG_DMLaunchAsWindow(NSString *bundleID);
#define DMLaunchAsWindow MSBD_DBG_DMLaunchAsWindow
MSBD_INTERNAL CGRect MSBD_DBG_DMLayoutFrame(NSString *name);
#define DMLayoutFrame MSBD_DBG_DMLayoutFrame
MSBD_INTERNAL CGRect MSBD_DBG_DMLayoutFrameWindow(NSString *name);
#define DMLayoutFrameWindow MSBD_DBG_DMLayoutFrameWindow
MSBD_INTERNAL UIView * MSBD_DBG_DMLeadingContainer(UIView *fg);
#define DMLeadingContainer MSBD_DBG_DMLeadingContainer
MSBD_INTERNAL NSString * MSBD_DBG_DMLibraryShowCall(BOOL up);
#define DMLibraryShowCall MSBD_DBG_DMLibraryShowCall
MSBD_INTERNAL BOOL MSBD_DBG_DMLibraryVisible(void);
#define DMLibraryVisible MSBD_DBG_DMLibraryVisible
MSBD_INTERNAL void MSBD_DBG_DMLightAction(NSInteger which);
#define DMLightAction MSBD_DBG_DMLightAction
MSBD_INTERNAL NSSet<NSString *> * MSBD_DBG_DMLiveRunningBundleIDs(void);
#define DMLiveRunningBundleIDs MSBD_DBG_DMLiveRunningBundleIDs
MSBD_INTERNAL void MSBD_DBG_DMLoadPrefs(void);
#define DMLoadPrefs MSBD_DBG_DMLoadPrefs
MSBD_INTERNAL BOOL MSBD_DBG_DMLockFirstPageTrigger(NSString *cmd);
#define DMLockFirstPageTrigger MSBD_DBG_DMLockFirstPageTrigger
MSBD_INTERNAL NSString * MSBD_DBG_DMLockRead(void);
#define DMLockRead MSBD_DBG_DMLockRead
MSBD_INTERNAL BOOL MSBD_DBG_DMLockUp(id mgr);
#define DMLockUp MSBD_DBG_DMLockUp
MSBD_INTERNAL UIView * MSBD_DBG_DMMSWFullScreenView(NSString *bundle, BOOL logAll);
#define DMMSWFullScreenView MSBD_DBG_DMMSWFullScreenView
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWHasMethod(Class c, NSString *sel, NSString *types);
#define DMMSWHasMethod MSBD_DBG_DMMSWHasMethod
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWSMTrigger(NSString *cmd);
#define DMMSWSMTrigger MSBD_DBG_DMMSWSMTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWTrigger(NSString *cmd);
#define DMMSWTrigger MSBD_DBG_DMMSWTrigger
MSBD_INTERNAL UIView * MSBD_DBG_DMMenuHost(void);
#define DMMenuHost MSBD_DBG_DMMenuHost
MSBD_INTERNAL UIWindow * MSBD_DBG_DMMilkyWayLayer(void);
#define DMMilkyWayLayer MSBD_DBG_DMMilkyWayLayer
MSBD_INTERNAL NSUInteger MSBD_DBG_DMMilkyWayWindowCount(void);
#define DMMilkyWayWindowCount MSBD_DBG_DMMilkyWayWindowCount
MSBD_INTERNAL void MSBD_DBG_DMMinimize(void);
#define DMMinimize MSBD_DBG_DMMinimize
MSBD_INTERNAL void MSBD_DBG_DMMinimizeActiveApp(void);
#define DMMinimizeActiveApp MSBD_DBG_DMMinimizeActiveApp
MSBD_INTERNAL NSUInteger MSBD_DBG_DMMinimizeAllWindowsOn(UIScreen *screen);
#define DMMinimizeAllWindowsOn MSBD_DBG_DMMinimizeAllWindowsOn
MSBD_INTERNAL DMNativeWindow * MSBD_DBG_DMNativeActiveApp(void);
#define DMNativeActiveApp MSBD_DBG_DMNativeActiveApp
MSBD_INTERNAL CGRect MSBD_DBG_DMNewWindowFrame(void);
#define DMNewWindowFrame MSBD_DBG_DMNewWindowFrame
MSBD_INTERNAL void MSBD_DBG_DMOfferRAMCPU(void);
#define DMOfferRAMCPU MSBD_DBG_DMOfferRAMCPU
MSBD_INTERNAL void MSBD_DBG_DMOpenAirPodsMenu(UIButton *btn);
#define DMOpenAirPodsMenu MSBD_DBG_DMOpenAirPodsMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenApp(NSString *bundleID);
#define DMOpenApp MSBD_DBG_DMOpenApp
MSBD_INTERNAL void MSBD_DBG_DMOpenAppFullScreen(NSString *bundleID);
#define DMOpenAppFullScreen MSBD_DBG_DMOpenAppFullScreen
MSBD_INTERNAL void MSBD_DBG_DMOpenAppMenu(UIButton *btn);
#define DMOpenAppMenu MSBD_DBG_DMOpenAppMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenAppOwnMenu(UIButton *btn);
#define DMOpenAppOwnMenu MSBD_DBG_DMOpenAppOwnMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenAudioMenu(UIButton *btn);
#define DMOpenAudioMenu MSBD_DBG_DMOpenAudioMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenBatteryMenu(UIButton *btn);
#define DMOpenBatteryMenu MSBD_DBG_DMOpenBatteryMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenEditMenu(UIButton *btn);
#define DMOpenEditMenu MSBD_DBG_DMOpenEditMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenFullScreen(NSString *bundleID);
#define DMOpenFullScreen MSBD_DBG_DMOpenFullScreen
MSBD_INTERNAL void MSBD_DBG_DMOpenGoMenu(UIButton *btn);
#define DMOpenGoMenu MSBD_DBG_DMOpenGoMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenJailbreakFolder(void);
#define DMOpenJailbreakFolder MSBD_DBG_DMOpenJailbreakFolder
MSBD_INTERNAL void MSBD_DBG_DMOpenMenu(UIButton *btn);
#define DMOpenMenu MSBD_DBG_DMOpenMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenMenuForButton(UIButton *b);
#define DMOpenMenuForButton MSBD_DBG_DMOpenMenuForButton
MSBD_INTERNAL void MSBD_DBG_DMOpenSSHMenu(UIButton *btn);
#define DMOpenSSHMenu MSBD_DBG_DMOpenSSHMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenStatusBarSettings(uint32_t target);
#define DMOpenStatusBarSettings MSBD_DBG_DMOpenStatusBarSettings
MSBD_INTERNAL BOOL MSBD_DBG_DMOpenTodayPanel(UIButton *clockBtn);
#define DMOpenTodayPanel MSBD_DBG_DMOpenTodayPanel
MSBD_INTERNAL void MSBD_DBG_DMOpenURL(NSString *urlString, NSString *tag);
#define DMOpenURL MSBD_DBG_DMOpenURL
MSBD_INTERNAL void MSBD_DBG_DMOpenVPNMenu(UIButton *btn);
#define DMOpenVPNMenu MSBD_DBG_DMOpenVPNMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenWiFiMenu(UIButton *btn);
#define DMOpenWiFiMenu MSBD_DBG_DMOpenWiFiMenu
MSBD_INTERNAL void MSBD_DBG_DMOpenWindowMenu(UIButton *btn);
#define DMOpenWindowMenu MSBD_DBG_DMOpenWindowMenu
MSBD_INTERNAL void MSBD_DBG_DMOrientationFeedWant(BOOL want);
#define DMOrientationFeedWant MSBD_DBG_DMOrientationFeedWant
void DMOutsideTouch(void);
MSBD_INTERNAL void MSBD_DBG_DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain);
#define DMPointHunt MSBD_DBG_DMPointHunt
MSBD_INTERNAL BOOL MSBD_DBG_DMPointOnOwnKeyboard(CGPoint p);
#define DMPointOnOwnKeyboard MSBD_DBG_DMPointOnOwnKeyboard
void DMPointerAnimTestReset(void);
MSBD_INTERNAL void MSBD_DBG_DMPostAppBridgeAction(NSString *bundleID, NSString *action);
#define DMPostAppBridgeAction MSBD_DBG_DMPostAppBridgeAction
MSBD_INTERNAL void MSBD_DBG_DMPrewarmQuitClear(NSString *bundleID);
#define DMPrewarmQuitClear MSBD_DBG_DMPrewarmQuitClear
MSBD_INTERNAL double MSBD_DBG_DMProcessAge(void);
#define DMProcessAge MSBD_DBG_DMProcessAge
MSBD_INTERNAL void MSBD_DBG_DMPtrInfo(void);
#define DMPtrInfo MSBD_DBG_DMPtrInfo
MSBD_INTERNAL BOOL MSBD_DBG_DMPtrShakeTrigger(NSString *cmd);
#define DMPtrShakeTrigger MSBD_DBG_DMPtrShakeTrigger
MSBD_INTERNAL void MSBD_DBG_DMQuickLookProbe(void);
#define DMQuickLookProbe MSBD_DBG_DMQuickLookProbe
MSBD_INTERNAL NSArray * MSBD_DBG_DMRAMCPUInPlaceList(id provider);
#define DMRAMCPUInPlaceList MSBD_DBG_DMRAMCPUInPlaceList
MSBD_INTERNAL BOOL MSBD_DBG_DMRAMCPUOfferDeclined(void);
#define DMRAMCPUOfferDeclined MSBD_DBG_DMRAMCPUOfferDeclined
MSBD_INTERNAL BOOL MSBD_DBG_DMRStripTrigger(NSString *cmd);
#define DMRStripTrigger MSBD_DBG_DMRStripTrigger
MSBD_INTERNAL void MSBD_DBG_DMRZInfo(void);
#define DMRZInfo MSBD_DBG_DMRZInfo
MSBD_INTERNAL void MSBD_DBG_DMRaiseStageForBundle(NSString *bundle);
#define DMRaiseStageForBundle MSBD_DBG_DMRaiseStageForBundle
MSBD_INTERNAL void MSBD_DBG_DMReadRingerState(void);
#define DMReadRingerState MSBD_DBG_DMReadRingerState
MSBD_INTERNAL long MSBD_DBG_DMRealInterfaceOrientation(void);
#define DMRealInterfaceOrientation MSBD_DBG_DMRealInterfaceOrientation
MSBD_INTERNAL void MSBD_DBG_DMRecordDockRecents(double seconds);
#define DMRecordDockRecents MSBD_DBG_DMRecordDockRecents
MSBD_INTERNAL void MSBD_DBG_DMRecordStages(double seconds);
#define DMRecordStages MSBD_DBG_DMRecordStages
MSBD_INTERNAL void MSBD_DBG_DMRefreshVPNState(void);
#define DMRefreshVPNState MSBD_DBG_DMRefreshVPNState
MSBD_INTERNAL void MSBD_DBG_DMRememberStageFrame(UIView *stage);
#define DMRememberStageFrame MSBD_DBG_DMRememberStageFrame
MSBD_INTERNAL CGFloat MSBD_DBG_DMRemoteKeyboardHeight(void);
#define DMRemoteKeyboardHeight MSBD_DBG_DMRemoteKeyboardHeight
MSBD_INTERNAL void MSBD_DBG_DMRemoveOverlayNow(void);
#define DMRemoveOverlayNow MSBD_DBG_DMRemoveOverlayNow
MSBD_INTERNAL void MSBD_DBG_DMRespringChecked(void);
#define DMRespringChecked MSBD_DBG_DMRespringChecked
MSBD_INTERNAL Class MSBD_DBG_DMSBClass(const char *uikitName);
#define DMSBClass MSBD_DBG_DMSBClass
MSBD_INTERNAL void MSBD_DBG_DMSBDiagFlush(void);
#define DMSBDiagFlush MSBD_DBG_DMSBDiagFlush
MSBD_INTERNAL BOOL MSBD_DBG_DMSBIsBarWindowName(NSString *name);
#define DMSBIsBarWindowName MSBD_DBG_DMSBIsBarWindowName
MSBD_INTERNAL id MSBD_DBG_DMSBManager(const char *cls);
#define DMSBManager MSBD_DBG_DMSBManager
MSBD_INTERNAL BOOL MSBD_DBG_DMSBUseSTUI(void);
#define DMSBUseSTUI MSBD_DBG_DMSBUseSTUI
MSBD_INTERNAL BOOL MSBD_DBG_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout);
#define DMSMApplyLayouts MSBD_DBG_DMSMApplyLayouts
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out);
#define DMSMAttrAttributedSize MSBD_DBG_DMSMAttrAttributedSize
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrCenter(id attrs, CGPoint *out);
#define DMSMAttrCenter MSBD_DBG_DMSMAttrCenter
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrSystemManaged(id attrs, BOOL *out);
#define DMSMAttrSystemManaged MSBD_DBG_DMSMAttrSystemManaged
MSBD_INTERNAL long long MSBD_DBG_DMSMAttrTimeOr(id attrs, long long dflt);
#define DMSMAttrTimeOr MSBD_DBG_DMSMAttrTimeOr
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrsFullScreen(id attrs);
#define DMSMAttrsFullScreen MSBD_DBG_DMSMAttrsFullScreen
MSBD_INTERNAL void MSBD_DBG_DMSMBringToFront(NSString *key);
#define DMSMBringToFront MSBD_DBG_DMSMBringToFront
MSBD_INTERNAL NSString * MSBD_DBG_DMSMCardBundle(UIView *card);
#define DMSMCardBundle MSBD_DBG_DMSMCardBundle
MSBD_INTERNAL UIView * MSBD_DBG_DMSMCardFor(NSString *key);
#define DMSMCardFor MSBD_DBG_DMSMCardFor
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCardIsFullSize(UIView *card);
#define DMSMCardIsFullSize MSBD_DBG_DMSMCardIsFullSize
MSBD_INTERNAL NSString * MSBD_DBG_DMSMCardKey(UIView *card);
#define DMSMCardKey MSBD_DBG_DMSMCardKey
MSBD_INTERNAL UIView * MSBD_DBG_DMSMCardOfView(UIView *v);
#define DMSMCardOfView MSBD_DBG_DMSMCardOfView
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCardsTrigger(NSString *cmd);
#define DMSMCardsTrigger MSBD_DBG_DMSMCardsTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCfgBounds(id cfg, CGRect *out);
#define DMSMCfgBounds MSBD_DBG_DMSMCfgBounds
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMCheckAPIFull(NSString *simulate, NSUInteger *checked, NSArray<NSString *> **optional, NSArray<NSString *> **featuresOff, BOOL *rowPassed, NSDictionary<NSString *, NSString *> **variants, double *sizedThreshold);
#define DMSMCheckAPIFull MSBD_DBG_DMSMCheckAPIFull
MSBD_INTERNAL void MSBD_DBG_DMSMChrome(UIView *card);
#define DMSMChrome MSBD_DBG_DMSMChrome
MSBD_INTERNAL id MSBD_DBG_DMSMCoordinator(void);
#define DMSMCoordinator MSBD_DBG_DMSMCoordinator
MSBD_INTERNAL void MSBD_DBG_DMSMDebugBars(void);
#define DMSMDebugBars MSBD_DBG_DMSMDebugBars
MSBD_INTERNAL void MSBD_DBG_DMSMDebugPtrState(void);
#define DMSMDebugPtrState MSBD_DBG_DMSMDebugPtrState
MSBD_INTERNAL void MSBD_DBG_DMSMDeskDebugFloor(void);
#define DMSMDeskDebugFloor MSBD_DBG_DMSMDeskDebugFloor
MSBD_INTERNAL BOOL MSBD_DBG_DMSMEngine(void);
#define DMSMEngine MSBD_DBG_DMSMEngine
MSBD_INTERNAL NSString * MSBD_DBG_DMSMEntityUid(id e);
#define DMSMEntityUid MSBD_DBG_DMSMEntityUid
MSBD_INTERNAL void MSBD_DBG_DMSMFitDebugState(void);
#define DMSMFitDebugState MSBD_DBG_DMSMFitDebugState
MSBD_INTERNAL CGSize MSBD_DBG_DMSMFitSizeInPoints(CGSize normalized, CGRect reference, long long type, CGSize screen);
#define DMSMFitSizeInPoints MSBD_DBG_DMSMFitSizeInPoints
NSString * DMSMFrontWindowKey(void);
MSBD_INTERNAL NSString * MSBD_DBG_DMSMFullScreenKey(void);
#define DMSMFullScreenKey MSBD_DBG_DMSMFullScreenKey
MSBD_INTERNAL void MSBD_DBG_DMSMGoHomeForReal(NSString *why);
#define DMSMGoHomeForReal MSBD_DBG_DMSMGoHomeForReal
MSBD_INTERNAL BOOL MSBD_DBG_DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots);
#define DMSMHalfQuarterPlan MSBD_DBG_DMSMHalfQuarterPlan
MSBD_INTERNAL void MSBD_DBG_DMSMHomeDebug(void);
#define DMSMHomeDebug MSBD_DBG_DMSMHomeDebug
MSBD_INTERNAL NSArray<NSValue *> * MSBD_DBG_DMSMHookedIMPs(void);
#define DMSMHookedIMPs MSBD_DBG_DMSMHookedIMPs
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate);
#define DMSMHooksNotInstalled MSBD_DBG_DMSMHooksNotInstalled
MSBD_INTERNAL id MSBD_DBG_DMSMIdentityOfScreen(UIScreen *sc);
#define DMSMIdentityOfScreen MSBD_DBG_DMSMIdentityOfScreen
MSBD_INTERNAL BOOL MSBD_DBG_DMSMInFullScreenCard(UIView *v);
#define DMSMInFullScreenCard MSBD_DBG_DMSMInFullScreenCard
MSBD_INTERNAL BOOL MSBD_DBG_DMSMIsMainIdentity(id identity);
#define DMSMIsMainIdentity MSBD_DBG_DMSMIsMainIdentity
MSBD_INTERNAL BOOL MSBD_DBG_DMSMIsMinimized(NSString *key);
#define DMSMIsMinimized MSBD_DBG_DMSMIsMinimized
MSBD_INTERNAL NSString * MSBD_DBG_DMSMItemBundle(id item);
#define DMSMItemBundle MSBD_DBG_DMSMItemBundle
MSBD_INTERNAL id MSBD_DBG_DMSMItemFor(id stage, NSString *key, id *attrsOut);
#define DMSMItemFor MSBD_DBG_DMSMItemFor
MSBD_INTERNAL NSString * MSBD_DBG_DMSMItemKey(id item);
#define DMSMItemKey MSBD_DBG_DMSMItemKey
MSBD_INTERNAL BOOL MSBD_DBG_DMSMItemPosition(id item, CGPoint *out);
#define DMSMItemPosition MSBD_DBG_DMSMItemPosition
MSBD_INTERNAL BOOL MSBD_DBG_DMSMItemSize(id item, CGSize *out);
#define DMSMItemSize MSBD_DBG_DMSMItemSize
MSBD_INTERNAL NSString * MSBD_DBG_DMSMKeyBundle(NSString *key);
#define DMSMKeyBundle MSBD_DBG_DMSMKeyBundle
MSBD_INTERNAL NSString * MSBD_DBG_DMSMKeyText(NSString *key);
#define DMSMKeyText MSBD_DBG_DMSMKeyText
MSBD_INTERNAL int MSBD_DBG_DMSMLayoutGen(void);
#define DMSMLayoutGen MSBD_DBG_DMSMLayoutGen
MSBD_INTERNAL int MSBD_DBG_DMSMLayoutGenFor(NSString *simulate);
#define DMSMLayoutGenFor MSBD_DBG_DMSMLayoutGenFor
MSBD_INTERNAL NSString * MSBD_DBG_DMSMLayoutName(int gen);
#define DMSMLayoutName MSBD_DBG_DMSMLayoutName
MSBD_INTERNAL void MSBD_DBG_DMSMLimitDebug(void);
#define DMSMLimitDebug MSBD_DBG_DMSMLimitDebug
MSBD_INTERNAL void MSBD_DBG_DMSMLogCorners(void);
#define DMSMLogCorners MSBD_DBG_DMSMLogCorners
MSBD_INTERNAL NSMutableSet<NSString *> * MSBD_DBG_DMSMMinimizedSet(void);
#define DMSMMinimizedSet MSBD_DBG_DMSMMinimizedSet
MSBD_INTERNAL NSString * MSBD_DBG_DMSMNormEncoding(const char *e);
#define DMSMNormEncoding MSBD_DBG_DMSMNormEncoding
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> * MSBD_DBG_DMSMOpenWindowFrames(void);
#define DMSMOpenWindowFrames MSBD_DBG_DMSMOpenWindowFrames
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMOtherWays(NSDictionary<NSString *, NSString *> *variants);
#define DMSMOtherWays MSBD_DBG_DMSMOtherWays
MSBD_INTERNAL SBAppSwitcherPageView * MSBD_DBG_DMSMPageViewOf(UIView *card);
#define DMSMPageViewOf MSBD_DBG_DMSMPageViewOf
MSBD_INTERNAL BOOL MSBD_DBG_DMSMPerWindow(void);
#define DMSMPerWindow MSBD_DBG_DMSMPerWindow
MSBD_INTERNAL long MSBD_DBG_DMSMPolicyOf(id attrs);
#define DMSMPolicyOf MSBD_DBG_DMSMPolicyOf
MSBD_INTERNAL long long MSBD_DBG_DMSMPolicyOr(id attrs, long long dflt);
#define DMSMPolicyOr MSBD_DBG_DMSMPolicyOr
MSBD_INTERNAL NSArray * MSBD_DBG_DMSMRecentStages(void);
#define DMSMRecentStages MSBD_DBG_DMSMRecentStages
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRedLight(NSString *key);
#define DMSMRedLight MSBD_DBG_DMSMRedLight
void DMSMRefreshBars(void);
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity);
#define DMSMRequestDisplayHome MSBD_DBG_DMSMRequestDisplayHome
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRequestWindow(NSString *key, id attrs, long policy);
#define DMSMRequestWindow MSBD_DBG_DMSMRequestWindow
MSBD_INTERNAL long long MSBD_DBG_DMSMRoleOr(id stage, id item, long long dflt);
#define DMSMRoleOr MSBD_DBG_DMSMRoleOr
void DMSMRunAction(UIAction *action, id sender);
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSetFullScreenInStage(NSString *key, BOOL front);
#define DMSMSetFullScreenInStage MSBD_DBG_DMSMSetFullScreenInStage
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size);
#define DMSMSetWindowGeometry MSBD_DBG_DMSMSetWindowGeometry
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
#define DMSMSigOK MSBD_DBG_DMSMSigOK
MSBD_INTERNAL NSString * MSBD_DBG_DMSMSigOfMethod(Method m);
#define DMSMSigOfMethod MSBD_DBG_DMSMSigOfMethod
MSBD_INTERNAL NSString * MSBD_DBG_DMSMSigVoidObj(void);
#define DMSMSigVoidObj MSBD_DBG_DMSMSigVoidObj
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at);
#define DMSMSnapMoveTarget MSBD_DBG_DMSMSnapMoveTarget
MSBD_INTERNAL NSArray * MSBD_DBG_DMSMSpaceItems(id space);
#define DMSMSpaceItems MSBD_DBG_DMSMSpaceItems
MSBD_INTERNAL id MSBD_DBG_DMSMStageDisplayIdentity(id stage);
#define DMSMStageDisplayIdentity MSBD_DBG_DMSMStageDisplayIdentity
MSBD_INTERNAL NSDictionary * MSBD_DBG_DMSMStageItemsMap(id stage);
#define DMSMStageItemsMap MSBD_DBG_DMSMStageItemsMap
MSBD_INTERNAL id MSBD_DBG_DMSMStageOf(NSString *key);
#define DMSMStageOf MSBD_DBG_DMSMStageOf
MSBD_INTERNAL BOOL MSBD_DBG_DMSMStripIsMenuBar(UIView *strip);
#define DMSMStripIsMenuBar MSBD_DBG_DMSMStripIsMenuBar
MSBD_INTERNAL NSString * MSBD_DBG_DMSMStripStateText(void);
#define DMSMStripStateText MSBD_DBG_DMSMStripStateText
MSBD_INTERNAL BOOL MSBD_DBG_DMSMToggleZoom(NSString *key);
#define DMSMToggleZoom MSBD_DBG_DMSMToggleZoom
id DMSMTopAffordanceFor(NSString *bundle);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * MSBD_DBG_DMSMTurnLayouts(void);
#define DMSMTurnLayouts MSBD_DBG_DMSMTurnLayouts
MSBD_INTERNAL CGRect MSBD_DBG_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
#define DMSMUsableAreaForIdentity MSBD_DBG_DMSMUsableAreaForIdentity
MSBD_INTERNAL BOOL MSBD_DBG_DMSMWindowAction(NSString *key, NSString *name);
#define DMSMWindowAction MSBD_DBG_DMSMWindowAction
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMWindowKeys(void);
#define DMSMWindowKeys MSBD_DBG_DMSMWindowKeys
MSBD_INTERNAL void MSBD_DBG_DMSMWindowsForward(BOOL forward);
#define DMSMWindowsForward MSBD_DBG_DMSMWindowsForward
MSBD_INTERNAL void MSBD_DBG_DMSaveWindowState(void);
#define DMSaveWindowState MSBD_DBG_DMSaveWindowState
MSBD_INTERNAL void MSBD_DBG_DMScaleControlCenterPanel(UIView *content);
#define DMScaleControlCenterPanel MSBD_DBG_DMScaleControlCenterPanel
MSBD_INTERNAL id MSBD_DBG_DMSceneForBundle(NSString *bundleID);
#define DMSceneForBundle MSBD_DBG_DMSceneForBundle
MSBD_INTERNAL BOOL MSBD_DBG_DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o);
#define DMSceneHasWindowFrame MSBD_DBG_DMSceneHasWindowFrame
MSBD_INTERNAL unsigned long MSBD_DBG_DMSceneSupportedOrientations(id scene);
#define DMSceneSupportedOrientations MSBD_DBG_DMSceneSupportedOrientations
MSBD_INTERNAL BOOL MSBD_DBG_DMScreenOnAndUnlocked(void);
#define DMScreenOnAndUnlocked MSBD_DBG_DMScreenOnAndUnlocked
MSBD_INTERNAL long MSBD_DBG_DMScrollTurnOverridden(id self, SEL _cmd);
#define DMScrollTurnOverridden MSBD_DBG_DMScrollTurnOverridden
MSBD_INTERNAL void MSBD_DBG_DMSendShortcut(uint32_t usage, BOOL shift);
#define DMSendShortcut MSBD_DBG_DMSendShortcut
MSBD_INTERNAL void MSBD_DBG_DMSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit);
#define DMSetAudioVolumeAndNotify MSBD_DBG_DMSetAudioVolumeAndNotify
MSBD_INTERNAL void MSBD_DBG_DMSetFitEnabled(BOOL on);
#define DMSetFitEnabled MSBD_DBG_DMSetFitEnabled
MSBD_INTERNAL BOOL MSBD_DBG_DMSetSceneFrame(id scene, CGRect frame);
#define DMSetSceneFrame MSBD_DBG_DMSetSceneFrame
MSBD_INTERNAL void MSBD_DBG_DMSetStageIntent(UIView *stage, CGRect frame);
#define DMSetStageIntent MSBD_DBG_DMSetStageIntent
MSBD_INTERNAL void MSBD_DBG_DMSetWindowedLaunch(BOOL on);
#define DMSetWindowedLaunch MSBD_DBG_DMSetWindowedLaunch
MSBD_INTERNAL BOOL MSBD_DBG_DMSettingsForeground(id settings);
#define DMSettingsForeground MSBD_DBG_DMSettingsForeground
MSBD_INTERNAL id MSBD_DBG_DMShared(const char *className, SEL sharedSelector);
#define DMShared MSBD_DBG_DMShared
MSBD_INTERNAL NSString * MSBD_DBG_DMShortSceneID(id scene);
#define DMShortSceneID MSBD_DBG_DMShortSceneID
MSBD_INTERNAL void MSBD_DBG_DMShowAbout(UIView *host);
#define DMShowAbout MSBD_DBG_DMShowAbout
MSBD_INTERNAL void MSBD_DBG_DMShowResizeHandlesInfo(void);
#define DMShowResizeHandlesInfo MSBD_DBG_DMShowResizeHandlesInfo
MSBD_INTERNAL void MSBD_DBG_DMSleep(void);
#define DMSleep MSBD_DBG_DMSleep
MSBD_INTERNAL CGRect MSBD_DBG_DMSlotFrame(NSString *bundleID);
#define DMSlotFrame MSBD_DBG_DMSlotFrame
MSBD_INTERNAL void MSBD_DBG_DMSnapInvalidate(void);
#define DMSnapInvalidate MSBD_DBG_DMSnapInvalidate
MSBD_INTERNAL BOOL MSBD_DBG_DMSnapOff(void);
#define DMSnapOff MSBD_DBG_DMSnapOff
MSBD_INTERNAL CGRect MSBD_DBG_DMSnapWindowOf(UIView *st);
#define DMSnapWindowOf MSBD_DBG_DMSnapWindowOf
void DMSofaRelaunchNow(void);
MSBD_INTERNAL void MSBDSpotlightDebugPicked(uint64_t st);   // (87: the Spotlight list is MSBDSystemUtilities.m's since Wave 1 M14)
#define DMSpotPicked MSBDSpotlightDebugPicked
MSBD_INTERNAL void MSBDSpotlightDebugWrite(NSString *why);
#define DMSpotWrite MSBDSpotlightDebugWrite
MSBD_INTERNAL BOOL MSBD_DBG_DMSpotlightShown(void);
#define DMSpotlightShown MSBD_DBG_DMSpotlightShown
MSBD_INTERNAL CGFloat MSBD_DBG_DMSpringBoardDockHeight(void);
#define DMSpringBoardDockHeight MSBD_DBG_DMSpringBoardDockHeight
MSBD_INTERNAL NSString * MSBD_DBG_DMStageBundle(UIView *stage);
#define DMStageBundle MSBD_DBG_DMStageBundle
MSBD_INTERNAL UIView * MSBD_DBG_DMStageForBundle(NSString *bundleID);
#define DMStageForBundle MSBD_DBG_DMStageForBundle
MSBD_INTERNAL UIView * MSBD_DBG_DMStageInnerView(UIView *stage);
#define DMStageInnerView MSBD_DBG_DMStageInnerView
MSBD_INTERNAL void MSBD_DBG_DMStageLightAction(UIView *stage, NSInteger which);
#define DMStageLightAction MSBD_DBG_DMStageLightAction
MSBD_INTERNAL BOOL MSBD_DBG_DMStageMinimized(UIView *stage);
#define DMStageMinimized MSBD_DBG_DMStageMinimized
MSBD_INTERNAL id MSBD_DBG_DMStageScene(UIView *stage, NSString *bundle);
#define DMStageScene MSBD_DBG_DMStageScene
MSBD_INTERNAL BOOL MSBD_DBG_DMStageStillZooming(UIView *stage);
#define DMStageStillZooming MSBD_DBG_DMStageStillZooming
MSBD_INTERNAL id MSBD_DBG_DMStageValue(UIView *stage, NSArray<NSString *> *keys);
#define DMStageValue MSBD_DBG_DMStageValue
MSBD_INTERNAL UIWindow * MSBD_DBG_DMStatusBarWindow(void);
#define DMStatusBarWindow MSBD_DBG_DMStatusBarWindow
MSBD_INTERNAL NSString * MSBD_DBG_DMStickyAXDumpValue(UIView *v);
#define DMStickyAXDumpValue MSBD_DBG_DMStickyAXDumpValue
MSBD_INTERNAL BOOL MSBD_DBG_DMSurfaceWindowForApp(NSString *bundleID);
#define DMSurfaceWindowForApp MSBD_DBG_DMSurfaceWindowForApp
MSBD_INTERNAL void MSBD_DBG_DMSwapHalfWithQuarter(void);
#define DMSwapHalfWithQuarter MSBD_DBG_DMSwapHalfWithQuarter
MSBD_INTERNAL void MSBD_DBG_DMSwapWindows(BOOL horizontal);
#define DMSwapWindows MSBD_DBG_DMSwapWindows
MSBD_INTERNAL NSSet<NSString *> * MSBD_DBG_DMSwitcherBundleIDs(id sw);
#define DMSwitcherBundleIDs MSBD_DBG_DMSwitcherBundleIDs
MSBD_INTERNAL id MSBD_DBG_DMSwitcherController(void);
#define DMSwitcherController MSBD_DBG_DMSwitcherController
MSBD_INTERNAL id MSBD_DBG_DMSwitcherDefaults(void);
#define DMSwitcherDefaults MSBD_DBG_DMSwitcherDefaults
MSBD_INTERNAL void MSBD_DBG_DMSymbolize(unsigned long long a);
#define DMSymbolize MSBD_DBG_DMSymbolize
MSBD_INTERNAL void MSBD_DBG_DMSysTouch(CGPoint screenPoint, DMTouchPhase phase);
#define DMSysTouch MSBD_DBG_DMSysTouch
MSBD_INTERNAL void MSBD_DBG_DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase);
#define DMSysTouchN MSBD_DBG_DMSysTouchN
MSBD_INTERNAL void MSBD_DBG_DMSysTouchSecondUp(CGPoint p);
#define DMSysTouchSecondUp MSBD_DBG_DMSysTouchSecondUp
MSBD_INTERNAL BOOL MSBD_DBG_DMTNIsTest(id r);
#define DMTNIsTest MSBD_DBG_DMTNIsTest
MSBD_INTERNAL NSArray * MSBD_DBG_DMTNRequests(void);
#define DMTNRequests MSBD_DBG_DMTNRequests
MSBD_INTERNAL CGFloat MSBD_DBG_DMTNReveal(DMTNRow *row);
#define DMTNReveal MSBD_DBG_DMTNReveal
MSBD_INTERNAL void MSBD_DBG_DMTNRowSettle(DMTNRow *row, CGFloat to);
#define DMTNRowSettle MSBD_DBG_DMTNRowSettle
MSBD_INTERNAL void MSBD_DBG_DMTNSwipeAway(DMTNRow *row, CGFloat dir, CGFloat velocity, NSString *why);
#define DMTNSwipeAway MSBD_DBG_DMTNSwipeAway
MSBD_INTERNAL void MSBD_DBG_DMTNTestInfo(void);
#define DMTNTestInfo MSBD_DBG_DMTNTestInfo
MSBD_INTERNAL void MSBD_DBG_DMTNTestPost(int n, unsigned long long dest, long long persistence);
#define DMTNTestPost MSBD_DBG_DMTNTestPost
MSBD_INTERNAL void MSBD_DBG_DMTNTestProbe(void);
#define DMTNTestProbe MSBD_DBG_DMTNTestProbe
MSBD_INTERNAL void MSBD_DBG_DMTNTestSource(void);
#define DMTNTestSource MSBD_DBG_DMTNTestSource
MSBD_INTERNAL void MSBD_DBG_DMTNTestWithdraw(void);
#define DMTNTestWithdraw MSBD_DBG_DMTNTestWithdraw
MSBD_INTERNAL BOOL MSBD_DBG_DMTextWindowOpen(NSString *path, dispatch_block_t otherwise);
#define DMTextWindowOpen MSBD_DBG_DMTextWindowOpen
MSBD_INTERNAL CGRect MSBD_DBG_DMTitleRectOnScreen(UIView *view, CGRect rect);
#define DMTitleRectOnScreen MSBD_DBG_DMTitleRectOnScreen
MSBD_INTERNAL void MSBD_DBG_DMToggleTodayViewFrom(UIButton *clockBtn);
#define DMToggleTodayViewFrom MSBD_DBG_DMToggleTodayViewFrom
MSBD_INTERNAL void MSBD_DBG_DMToggleWindowsForward(void);
#define DMToggleWindowsForward MSBD_DBG_DMToggleWindowsForward
MSBD_INTERNAL UIView * MSBD_DBG_DMTopStage(void);
#define DMTopStage MSBD_DBG_DMTopStage
MSBD_INTERNAL UIView * MSBD_DBG_DMTopWindow(void);
#define DMTopWindow MSBD_DBG_DMTopWindow
MSBD_INTERNAL UIView * MSBD_DBG_DMTrailingContainer(UIView *fg);
#define DMTrailingContainer MSBD_DBG_DMTrailingContainer
MSBD_INTERNAL BOOL MSBD_DBG_DMTryUnlock(id mgr, int mode, int n);
#define DMTryUnlock MSBD_DBG_DMTryUnlock
MSBD_INTERNAL CGRect MSBD_DBG_DMUsableArea(void);
#define DMUsableArea MSBD_DBG_DMUsableArea
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMVisibleCopies(void);
#define DMVisibleCopies MSBD_DBG_DMVisibleCopies
MSBD_INTERNAL void MSBD_DBG_DMWakeAllStages(NSString *why);
#define DMWakeAllStages MSBD_DBG_DMWakeAllStages
MSBD_INTERNAL void MSBD_DBG_DMWatchBrightness(double seconds);
#define DMWatchBrightness MSBD_DBG_DMWatchBrightness
MSBD_INTERNAL void MSBD_DBG_DMWatchFrameGaps(double seconds);
#define DMWatchFrameGaps MSBD_DBG_DMWatchFrameGaps
MSBD_INTERNAL void MSBD_DBG_DMWatchWhite(double seconds);
#define DMWatchWhite MSBD_DBG_DMWatchWhite
void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
MSBD_INTERNAL void MSBD_DBG_DMWhiteHuntAll(NSString *tag);
#define DMWhiteHuntAll MSBD_DBG_DMWhiteHuntAll
MSBD_INTERNAL BOOL MSBD_DBG_DMWiFiTrigger(NSString *cmd);
#define DMWiFiTrigger MSBD_DBG_DMWiFiTrigger
MSBD_INTERNAL BOOL MSBD_DBG_DMWinCardTrigger(NSString *cmd);
#define DMWinCardTrigger MSBD_DBG_DMWinCardTrigger
MSBD_INTERNAL void MSBD_DBG_DMWindowAPITestCall(NSString *what);
#define DMWindowAPITestCall MSBD_DBG_DMWindowAPITestCall
MSBD_INTERNAL CGRect MSBD_DBG_DMWindowFrameForApp(CGRect f, long o);
#define DMWindowFrameForApp MSBD_DBG_DMWindowFrameForApp
MSBD_INTERNAL CGRect MSBD_DBG_DMWindowFrameOnScreen(CGRect f, long o);
#define DMWindowFrameOnScreen MSBD_DBG_DMWindowFrameOnScreen
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowFrameTurns(id scene, CGRect f, long o);
#define DMWindowFrameTurns MSBD_DBG_DMWindowFrameTurns
MSBD_INTERNAL void MSBD_DBG_DMWindowKeysDebug(NSString *cmd);
#define DMWindowKeysDebug MSBD_DBG_DMWindowKeysDebug
MSBD_INTERNAL UIWindow * MSBD_DBG_DMWindowLayer(void);
#define DMWindowLayer MSBD_DBG_DMWindowLayer
MSBD_INTERNAL void MSBD_DBG_DMWindowLayout(NSString *name);
#define DMWindowLayout MSBD_DBG_DMWindowLayout
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowMinimized(UIView *window);
#define DMWindowMinimized MSBD_DBG_DMWindowMinimized
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowedLaunch(NSString *bundleID);
#define DMWindowedLaunch MSBD_DBG_DMWindowedLaunch
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowedLaunchOn(void);
#define DMWindowedLaunchOn MSBD_DBG_DMWindowedLaunchOn
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowsInFront(void);
#define DMWindowsInFront MSBD_DBG_DMWindowsInFront
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowsOwnStatusBar(void);
#define DMWindowsOwnStatusBar MSBD_DBG_DMWindowsOwnStatusBar
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMZetsuAllWindows(void);
#define DMZetsuAllWindows MSBD_DBG_DMZetsuAllWindows
MSBD_INTERNAL void MSBD_DBG_DMZetsuClose(UIWindow *w);
#define DMZetsuClose MSBD_DBG_DMZetsuClose
MSBD_INTERNAL id MSBD_DBG_DMZetsuController(UIWindow *w);
#define DMZetsuController MSBD_DBG_DMZetsuController
MSBD_INTERNAL NSString * MSBD_DBG_DMZetsuDescribe(UIWindow *w);
#define DMZetsuDescribe MSBD_DBG_DMZetsuDescribe
MSBD_INTERNAL BOOL MSBD_DBG_DMZetsuInstalled(void);
#define DMZetsuInstalled MSBD_DBG_DMZetsuInstalled
MSBD_INTERNAL void MSBD_DBG_DMZetsuKeyboardOut(NSString *why);
#define DMZetsuKeyboardOut MSBD_DBG_DMZetsuKeyboardOut
MSBD_INTERNAL void MSBD_DBG_DMZetsuLaunch(NSString *bundleID);
#define DMZetsuLaunch MSBD_DBG_DMZetsuLaunch
MSBD_INTERNAL NSString * MSBD_DBG_DMZetsuWindowBundle(UIWindow *w);
#define DMZetsuWindowBundle MSBD_DBG_DMZetsuWindowBundle
MSBD_INTERNAL UIWindow * MSBD_DBG_DMZetsuWindowFor(NSString *bundleID);
#define DMZetsuWindowFor MSBD_DBG_DMZetsuWindowFor
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMZetsuWindows(void);
#define DMZetsuWindows MSBD_DBG_DMZetsuWindows
BOOL MSBDWindowOnScreen(void);

static inline NSString *DMSMExpect(const char *ret, ...) {
    NSMutableString *s = [NSMutableString stringWithString:MSBD_DBG_DMSMNormEncoding(ret) ?: @""];
    [s appendString:@"@:"];
    va_list ap;
    va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendString:MSBD_DBG_DMSMNormEncoding(a) ?: @""];
    va_end(ap);
    return s;
}

// ---- Internal cross-TU variable bridges (MSBD_INTERNAL, hidden visibility) ----
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gA5FrameLink(void);
#define gA5FrameLink (*MSBD_DBGV_gA5FrameLink())
MSBD_INTERNAL int *MSBD_DBGV_gA5PrefsState(void);
#define gA5PrefsState (*MSBD_DBGV_gA5PrefsState())
MSBD_INTERNAL NSHashTable<UIView *> * __strong *MSBD_DBGV_gA5StageCache(void);
#define gA5StageCache (*MSBD_DBGV_gA5StageCache())
MSBD_INTERNAL char *MSBD_DBGV_gAMButtonKeys(void);
#define gAMButtonKeys (MSBD_DBGV_gAMButtonKeys())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * __strong *MSBD_DBGV_gAMSnap(void);
#define gAMSnap (*MSBD_DBGV_gAMSnap())
MSBD_INTERNAL BOOL *MSBD_DBGV_gAerialMinimizeTakesTransform(void);
#define gAerialMinimizeTakesTransform (*MSBD_DBGV_gAerialMinimizeTakesTransform())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gAerialSelMap(void);
#define gAerialSelMap (*MSBD_DBGV_gAerialSelMap())
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gAllBarCopies(void);
#define gAllBarCopies (*MSBD_DBGV_gAllBarCopies())
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void);   // (87: MSBDSystemMenus.m's since Wave 1 M05: read only here)
#define gAudioPlayingBundleIDs (MSBDAudioPlayingBundleIDsGet())
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gBalanceLink(void);
#define gBalanceLink (*MSBD_DBGV_gBalanceLink())
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gBarOverHidingApp(void);
#define gBarOverHidingApp (*MSBD_DBGV_gBarOverHidingApp())
MSBD_INTERNAL int *MSBD_DBGV_gCCAutoAddUntold(void);
#define gCCAutoAddUntold (*MSBD_DBGV_gCCAutoAddUntold())
MSBD_INTERNAL DMCCRecorder * __strong *MSBD_DBGV_gCCRecorder(void);
#define gCCRecorder (*MSBD_DBGV_gCCRecorder())
MSBD_INTERNAL CGFloat *MSBD_DBGV_gCCScale(void);
#define gCCScale (*MSBD_DBGV_gCCScale())
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gCopies(void);
#define gCopies (*MSBD_DBGV_gCopies())
MSBD_INTERNAL NSMutableDictionary<NSString *, dispatch_block_t> * __strong *MSBD_DBGV_gCtxWaiting(void);
#define gCtxWaiting (*MSBD_DBGV_gCtxWaiting())
MSBD_INTERNAL NSString *MSBDAudioSourceGet(void);   // (87: likewise)
#define gDMAudioSource (MSBDAudioSourceGet())
MSBD_INTERNAL int *MSBD_DBGV_gDMBannerChosen(void);
#define gDMBannerChosen (*MSBD_DBGV_gDMBannerChosen())
MSBD_INTERNAL uint64_t *MSBD_DBGV_gDMBannerPublished(void);
#define gDMBannerPublished (*MSBD_DBGV_gDMBannerPublished())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMBarForceLockedOnce(void);
#define gDMBarForceLockedOnce (*MSBD_DBGV_gDMBarForceLockedOnce())
MSBD_INTERNAL int *MSBD_DBGV_gDMCCStyleChosen(void);
#define gDMCCStyleChosen (*MSBD_DBGV_gDMCCStyleChosen())
MSBD_INTERNAL uint64_t *MSBD_DBGV_gDMCCStylePublished(void);
#define gDMCCStylePublished (*MSBD_DBGV_gDMCCStylePublished())
MSBD_INTERNAL NSHashTable<NSTimer *> * __strong *MSBD_DBGV_gDMGatedTimers(void);
#define gDMGatedTimers (*MSBD_DBGV_gDMGatedTimers())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMIdleWindowFront(void);
#define gDMIdleWindowFront (*MSBD_DBGV_gDMIdleWindowFront())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMIdleWindowHooked(void);
#define gDMIdleWindowHooked (*MSBD_DBGV_gDMIdleWindowHooked())
MSBD_INTERNAL MSBDInUseState *MSBD_DBGV_gDMInUse(void);
#define gDMInUse (*MSBD_DBGV_gDMInUse())
MSBD_INTERNAL _Atomic int *MSBD_DBGV_gDMMenuScrollTurn(void);
#define gDMMenuScrollTurn (*MSBD_DBGV_gDMMenuScrollTurn())
MSBD_INTERNAL _Atomic int *MSBD_DBGV_gDMNativeScrollTurn(void);
#define gDMNativeScrollTurn (*MSBD_DBGV_gDMNativeScrollTurn())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMRefitTopAgain(void);
#define gDMRefitTopAgain (*MSBD_DBGV_gDMRefitTopAgain())
MSBD_INTERNAL long long *MSBD_DBGV_gDMSMDisplayHomeMode(void);
#define gDMSMDisplayHomeMode (*MSBD_DBGV_gDMSMDisplayHomeMode())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMScreenOff(void);
#define gDMScreenOff (*MSBD_DBGV_gDMScreenOff())
MSBD_INTERNAL IMP *MSBD_DBGV_gDMScrollTurnOwnOverridden(void);
#define gDMScrollTurnOwnOverridden (*MSBD_DBGV_gDMScrollTurnOwnOverridden())
MSBD_INTERNAL IMP *MSBD_DBGV_gDMScrollTurnOwnWindowOrient(void);
#define gDMScrollTurnOwnWindowOrient (*MSBD_DBGV_gDMScrollTurnOwnWindowOrient())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMScrollTurnTestOff(void);
#define gDMScrollTurnTestOff (*MSBD_DBGV_gDMScrollTurnTestOff())
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapHits(void);
#define gDMSnapHits (*MSBD_DBGV_gDMSnapHits())
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapMisses(void);
#define gDMSnapMisses (*MSBD_DBGV_gDMSnapMisses())
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapWinHits(void);
#define gDMSnapWinHits (*MSBD_DBGV_gDMSnapWinHits())
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapWinMisses(void);
#define gDMSnapWinMisses (*MSBD_DBGV_gDMSnapWinMisses())
MSBD_INTERNAL uint32_t *MSBD_DBGV_gDMSysTouchExtraMask(void);
#define gDMSysTouchExtraMask (*MSBD_DBGV_gDMSysTouchExtraMask())
MSBD_INTERNAL uint32_t *MSBD_DBGV_gDMSysTouchIdentity(void);
#define gDMSysTouchIdentity (*MSBD_DBGV_gDMSysTouchIdentity())
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMSysTouchNativeZero(void);
#define gDMSysTouchNativeZero (*MSBD_DBGV_gDMSysTouchNativeZero())
MSBD_INTERNAL int *MSBD_DBGV_gDMTouchWatchArm(void);
#define gDMTouchWatchArm (*MSBD_DBGV_gDMTouchWatchArm())
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gDMTouchWatchWhy(void);
#define gDMTouchWatchWhy (*MSBD_DBGV_gDMTouchWatchWhy())
MSBD_INTERNAL int *MSBD_DBGV_gDebugStyle(void);
#define gDebugStyle (*MSBD_DBGV_gDebugStyle())
MSBD_INTERNAL DMDesktop *MSBDDesktopForDisplay(NSString *displayKey);
#define gDesktop (MSBDDesktopForDisplay(nil))   // (87: MSBDDesktopNotes.m's since Wave 1 M12; read only here)
MSBD_INTERNAL NSHashTable<UIView *> * __strong *MSBD_DBGV_gDotsViews(void);
#define gDotsViews (*MSBD_DBGV_gDotsViews())
MSBD_INTERNAL NSMutableSet<DMDrawnWatch *> * __strong *MSBD_DBGV_gDrawnWatches(void);
#define gDrawnWatches (*MSBD_DBGV_gDrawnWatches())
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gEngineWarningWindow(void);
#define gEngineWarningWindow (*MSBD_DBGV_gEngineWarningWindow())
MSBD_INTERNAL NSMutableArray<UIWindow *> * __strong *MSBD_DBGV_gExtMenuWindows(void);
#define gExtMenuWindows (*MSBD_DBGV_gExtMenuWindows())
MSBD_INTERNAL BOOL *MSBD_DBGV_gExtNoticeForce(void);
#define gExtNoticeForce (*MSBD_DBGV_gExtNoticeForce())
MSBD_INTERNAL NSMutableArray<NSString *> * __strong *MSBD_DBGV_gFitGroup(void);
#define gFitGroup (*MSBD_DBGV_gFitGroup())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gFitSlots(void);
#define gFitSlots (*MSBD_DBGV_gFitSlots())
MSBD_INTERNAL id MSBD_DBGV_gKBArbiter_get(void);
#define gKBArbiter (MSBD_DBGV_gKBArbiter_get())
MSBD_INTERNAL NSMutableDictionary<NSString *, id> * __strong *MSBD_DBGV_gKBBehind(void);
#define gKBBehind (*MSBD_DBGV_gKBBehind())
MSBD_INTERNAL os_unfair_lock *MSBD_DBGV_gKBGateLock(void);
#define gKBGateLock (*MSBD_DBGV_gKBGateLock())
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBD_DBGV_gKBHeldBack(void);
#define gKBHeldBack (*MSBD_DBGV_gKBHeldBack())
MSBD_INTERNAL BOOL *MSBD_DBGV_gKbLogAgain(void);
#define gKbLogAgain (*MSBD_DBGV_gKbLogAgain())
MSBD_INTERNAL NSHashTable<DMLightGroup *> * __strong *MSBD_DBGV_gLightGroups(void);
#define gLightGroups (*MSBD_DBGV_gLightGroups())
MSBD_INTERNAL CFTimeInterval *MSBD_DBGV_gLockingUntil(void);
#define gLockingUntil (*MSBD_DBGV_gLockingUntil())
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gMSBDZetsuHosts(void);
#define gMSBDZetsuHosts (*MSBD_DBGV_gMSBDZetsuHosts())
MSBD_INTERNAL int *MSBD_DBGV_gMenuCheckFail(void);
#define gMenuCheckFail (*MSBD_DBGV_gMenuCheckFail())
MSBD_INTERNAL int *MSBD_DBGV_gMenuCheckPass(void);
#define gMenuCheckPass (*MSBD_DBGV_gMenuCheckPass())
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gMenuKeysApp(void);
#define gMenuKeysApp (*MSBD_DBGV_gMenuKeysApp())
MSBD_INTERNAL BOOL *MSBD_DBGV_gMenuKeysInApp(void);
#define gMenuKeysInApp (*MSBD_DBGV_gMenuKeysInApp())
MSBD_INTERNAL NSTimer * __strong *MSBD_DBGV_gMenuKeysRenew(void);
#define gMenuKeysRenew (*MSBD_DBGV_gMenuKeysRenew())
MSBD_INTERNAL long *MSBD_DBGV_gMenuRotatorBuiltForOrientation(void);
#define gMenuRotatorBuiltForOrientation (*MSBD_DBGV_gMenuRotatorBuiltForOrientation())
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gMenuWindow(void);
#define gMenuWindow (*MSBD_DBGV_gMenuWindow())
MSBD_INTERNAL BOOL *MSBD_DBGV_gNativeAway(void);
#define gNativeAway (*MSBD_DBGV_gNativeAway())
MSBD_INTERNAL id __strong *MSBD_DBGV_gNativeFocusLock(void);
#define gNativeFocusLock (*MSBD_DBGV_gNativeFocusLock())
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gNativeLayer(void);
#define gNativeLayer (*MSBD_DBGV_gNativeLayer())
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> * __strong *MSBD_DBGV_gNativeWindows(void);
#define gNativeWindows (*MSBD_DBGV_gNativeWindows())
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gOverlay(void);
#define gOverlay (*MSBD_DBGV_gOverlay())
MSBD_INTERNAL CGRect *MSBD_DBGV_gOwnKeyboardFrame(void);
#define gOwnKeyboardFrame (*MSBD_DBGV_gOwnKeyboardFrame())
MSBD_INTERNAL BOOL *MSBD_DBGV_gPretendNoHardwareKeyboard(void);
#define gPretendNoHardwareKeyboard (*MSBD_DBGV_gPretendNoHardwareKeyboard())
MSBD_INTERNAL id __strong *MSBD_DBGV_gRingerControl(void);
#define gRingerControl (*MSBD_DBGV_gRingerControl())
MSBD_INTERNAL BOOL *MSBD_DBGV_gRingerMuted(void);
#define gRingerMuted (*MSBD_DBGV_gRingerMuted())
MSBD_INTERNAL CGPoint *MSBD_DBGV_gSBFakePointer(void);
#define gSBFakePointer (*MSBD_DBGV_gSBFakePointer())
MSBD_INTERNAL NSMutableArray<NSArray *> * __strong *MSBD_DBGV_gSMAfterGesture(void);
#define gSMAfterGesture (*MSBD_DBGV_gSMAfterGesture())
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gSMConsentWindow(void);
#define gSMConsentWindow (*MSBD_DBGV_gSMConsentWindow())
MSBD_INTERNAL BOOL *MSBD_DBGV_gSMEngineNoticeForce(void);
#define gSMEngineNoticeForce (*MSBD_DBGV_gSMEngineNoticeForce())
MSBD_INTERNAL BOOL *MSBD_DBGV_gSMGestureHooked(void);
#define gSMGestureHooked (*MSBD_DBGV_gSMGestureHooked())
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gSMGestureTxs(void);
#define gSMGestureTxs (*MSBD_DBGV_gSMGestureTxs())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> * __strong *MSBD_DBGV_gSMTurnFrames(void);
#define gSMTurnFrames (*MSBD_DBGV_gSMTurnFrames())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gSMTurnLayout(void);
#define gSMTurnLayout (*MSBD_DBGV_gSMTurnLayout())
MSBD_INTERNAL NSMutableDictionary<NSString *, DMWeakScene *> * __strong *MSBD_DBGV_gSceneByID(void);
#define gSceneByID (*MSBD_DBGV_gSceneByID())
MSBD_INTERNAL int *MSBD_DBGV_gSceneCreateLogs(void);
#define gSceneCreateLogs (*MSBD_DBGV_gSceneCreateLogs())
MSBD_INTERNAL int *MSBD_DBGV_gSceneStackLogs(void);
#define gSceneStackLogs (*MSBD_DBGV_gSceneStackLogs())
MSBD_INTERNAL BOOL *MSBD_DBGV_gShowMuteIcon(void);
#define gShowMuteIcon (*MSBD_DBGV_gShowMuteIcon())
// (87: the Spotlight list lives in MSBDSystemUtilities.m since Wave 1 M14: read through its debug accessors, as StatusBar.x does)
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDSpotlightDebugItems(void);
MSBD_INTERNAL uint64_t MSBDSpotlightDebugGen(void);
MSBD_INTERNAL CFTimeInterval MSBDSpotlightDebugWrittenAt(void);
#define gSpotGen (MSBDSpotlightDebugGen())
#define gSpotItems (MSBDSpotlightDebugItems())
#define gSpotWrittenAt (MSBDSpotlightDebugWrittenAt())
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gStageCover(void);
#define gStageCover (*MSBD_DBGV_gStageCover())
MSBD_INTERNAL BOOL *MSBD_DBGV_gStageFrameBypass(void);
#define gStageFrameBypass (*MSBD_DBGV_gStageFrameBypass())
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gStartupLink(void);
#define gStartupLink (*MSBD_DBGV_gStartupLink())
MSBD_INTERNAL int *MSBD_DBGV_gSwitcherStackLogs(void);
#define gSwitcherStackLogs (*MSBD_DBGV_gSwitcherStackLogs())
MSBD_INTERNAL uint64_t *MSBD_DBGV_gSysTouchSenderOverride(void);
#define gSysTouchSenderOverride (*MSBD_DBGV_gSysTouchSenderOverride())
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gTNBox(void);
#define gTNBox (*MSBD_DBGV_gTNBox())
MSBD_INTERNAL UIView * MSBD_DBGV_gTNPanel_get(void);
#define gTNPanel (MSBD_DBGV_gTNPanel_get())
MSBD_INTERNAL NSMutableDictionary<NSString *, DMTNRow *> * __strong *MSBD_DBGV_gTNRows(void);
#define gTNRows (*MSBD_DBGV_gTNRows())
MSBD_INTERNAL UIStackView * MSBD_DBGV_gTNStack_get(void);
#define gTNStack (MSBD_DBGV_gTNStack_get())
MSBD_INTERNAL BOOL *MSBD_DBGV_gTNTestLong(void);
#define gTNTestLong (*MSBD_DBGV_gTNTestLong())
MSBD_INTERNAL UIScrollView * MSBD_DBGV_gTodayList_get(void);
#define gTodayList (MSBD_DBGV_gTodayList_get())
MSBD_INTERNAL BOOL *MSBD_DBGV_gTodayNotifications(void);
#define gTodayNotifications (*MSBD_DBGV_gTodayNotifications())
MSBD_INTERNAL UIView * MSBD_DBGV_gTodayPanel_get(void);
#define gTodayPanel (MSBD_DBGV_gTodayPanel_get())
MSBD_INTERNAL BOOL *MSBD_DBGV_gTodayProbeOn(void);
#define gTodayProbeOn (*MSBD_DBGV_gTodayProbeOn())
MSBD_INTERNAL UIViewController * __strong *MSBD_DBGV_gTodayVC(void);
#define gTodayVC (*MSBD_DBGV_gTodayVC())
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gVPNFakeProvider(void);
#define gVPNFakeProvider (*MSBD_DBGV_gVPNFakeProvider())
MSBD_INTERNAL BOOL *MSBD_DBGV_gWindowsPinnedForward(void);
#define gWindowsPinnedForward (*MSBD_DBGV_gWindowsPinnedForward())
MSBD_INTERNAL NSMutableDictionary<NSString *, DMZetsuClosedWindow *> * __strong *MSBD_DBGV_gZetsuClosed(void);
#define gZetsuClosed (*MSBD_DBGV_gZetsuClosed())
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong *MSBD_DBGV_gZetsuFlexFrames(void);
#define gZetsuFlexFrames (*MSBD_DBGV_gZetsuFlexFrames())
MSBD_INTERNAL NSMutableArray<NSString *> * __strong *MSBD_DBGV_gZetsuOrder(void);
#define gZetsuOrder (*MSBD_DBGV_gZetsuOrder())
MSBD_INTERNAL const void * *MSBD_DBGV_kA5ChromeKey(void);
#define kA5ChromeKey (*MSBD_DBGV_kA5ChromeKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kA5GripBLKey(void);
#define kA5GripBLKey (*MSBD_DBGV_kA5GripBLKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kA5GripBRKey(void);
#define kA5GripBRKey (*MSBD_DBGV_kA5GripBRKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kAMShownKey(void);
#define kAMShownKey (*MSBD_DBGV_kAMShownKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kAirPodsButtonKey(void);
#define kAirPodsButtonKey (*MSBD_DBGV_kAirPodsButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kAppButtonKey(void);
#define kAppButtonKey (*MSBD_DBGV_kAppButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kAppLabelKey(void);
#define kAppLabelKey (*MSBD_DBGV_kAppLabelKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kAudioButtonKey(void);
#define kAudioButtonKey (*MSBD_DBGV_kAudioButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kBarLaidOutLockedKey(void);
#define kBarLaidOutLockedKey (*MSBD_DBGV_kBarLaidOutLockedKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kBattButtonKey(void);
#define kBattButtonKey (*MSBD_DBGV_kBattButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kButtonKey(void);
#define kButtonKey (*MSBD_DBGV_kButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kCCButtonKey(void);
#define kCCButtonKey (*MSBD_DBGV_kCCButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kClockButtonKey(void);
#define kClockButtonKey (*MSBD_DBGV_kClockButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kClockSuppressedKey(void);
#define kClockSuppressedKey (*MSBD_DBGV_kClockSuppressedKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kDateProxyKey(void);
#define kDateProxyKey (*MSBD_DBGV_kDateProxyKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kDispButtonKey(void);
#define kDispButtonKey (*MSBD_DBGV_kDispButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kEditButtonKey(void);
#define kEditButtonKey (*MSBD_DBGV_kEditButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kFileButtonKey(void);
#define kFileButtonKey (*MSBD_DBGV_kFileButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kFitSizeKey(void);
#define kFitSizeKey (*MSBD_DBGV_kFitSizeKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kGoButtonKey(void);
#define kGoButtonKey (*MSBD_DBGV_kGoButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kHoldGaveUpKey(void);
#define kHoldGaveUpKey (*MSBD_DBGV_kHoldGaveUpKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kHoldKey(void);
#define kHoldKey (*MSBD_DBGV_kHoldKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kLightsKey(void);
#define kLightsKey (*MSBD_DBGV_kLightsKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kLogoKey(void);
#define kLogoKey (*MSBD_DBGV_kLogoKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kMSWAwayKey(void);
#define kMSWAwayKey (*MSBD_DBGV_kMSWAwayKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kMuteIconKey(void);
#define kMuteIconKey (*MSBD_DBGV_kMuteIconKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kNoClockLayoutKey(void);
#define kNoClockLayoutKey (*MSBD_DBGV_kNoClockLayoutKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kSMBarKey(void);
#define kSMBarKey (*MSBD_DBGV_kSMBarKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kSSHButtonKey(void);
#define kSSHButtonKey (*MSBD_DBGV_kSSHButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kSpotButtonKey(void);
#define kSpotButtonKey (*MSBD_DBGV_kSpotButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageByOrientKey(void);
#define kStageByOrientKey (*MSBD_DBGV_kStageByOrientKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageClosingKey(void);
#define kStageClosingKey (*MSBD_DBGV_kStageClosingKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageGripBLKey(void);
#define kStageGripBLKey (*MSBD_DBGV_kStageGripBLKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageGripBRKey(void);
#define kStageGripBRKey (*MSBD_DBGV_kStageGripBRKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageLayoutNameKey(void);
#define kStageLayoutNameKey (*MSBD_DBGV_kStageLayoutNameKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageLightsKey(void);
#define kStageLightsKey (*MSBD_DBGV_kStageLightsKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kStageSceneKey(void);
#define kStageSceneKey (*MSBD_DBGV_kStageSceneKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kTrailShiftKey(void);
#define kTrailShiftKey (*MSBD_DBGV_kTrailShiftKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kVPNButtonKey(void);
#define kVPNButtonKey (*MSBD_DBGV_kVPNButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kViewButtonKey(void);
#define kViewButtonKey (*MSBD_DBGV_kViewButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kWiFiButtonKey(void);
#define kWiFiButtonKey (*MSBD_DBGV_kWiFiButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kWinButtonKey(void);
#define kWinButtonKey (*MSBD_DBGV_kWinButtonKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuGripLKey(void);
#define kZetsuGripLKey (*MSBD_DBGV_kZetsuGripLKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuGripRKey(void);
#define kZetsuGripRKey (*MSBD_DBGV_kZetsuGripRKey())
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuLightsKey(void);
#define kZetsuLightsKey (*MSBD_DBGV_kZetsuLightsKey())
MSBD_INTERNAL void *MSBD_DBGV_o_DMScrollDeltaToFixed(void);
#define o_DMScrollDeltaToFixed ((CGVector (*)(id, SEL, CGVector))MSBD_DBGV_o_DMScrollDeltaToFixed())
MSBD_INTERNAL void *MSBD_DBGV_o_ZGAddBlock(void);
#define o_ZGAddBlock ((id (*)(id, SEL, NSString *, id, NSOperationQueue *, id))MSBD_DBGV_o_ZGAddBlock())
extern NSArray<NSString *> *gDMAudioSim;
extern int gDMAudioFlagSim;
#endif // DEBUG
