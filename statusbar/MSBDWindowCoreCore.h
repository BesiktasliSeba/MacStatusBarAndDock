// MSBDWindowCoreCore.h -- the core's types, macros and functions that MSBDWindowCore.x uses (Wave 2 M07).
// Each core function or static variable is reached through a hidden trampoline defined at the end of StatusBar.x
// (MSBDWindowCoreCoreImpl.h); inside MSBDWindowCore.x the macros below keep the moved code's exact names.
// (behaviour-preserving mechanical move, Wave 2 M07)
#pragma once

#ifndef MSBD_KEPT_FG_STYLE   // (1.8.9.9, 190-F8, hold switch: a window's scene kept in the foreground gets the current Light / Dark appearance. 0 = 1.8.9.8)
#define MSBD_KEPT_FG_STYLE 1
#endif

#ifdef MSBD_WINDOW_CORE_TU
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativePinnedLayer (*MSBDNativePinnedLayerPtr())
#define gNativePinnedRotator (*MSBDNativePinnedRotatorPtr())
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeActive (*MSBDNativeActivePtr())
#define gNativeAway (*MSBDNativeAwayPtr())
#define kMSBDBarFrontActive 0   // the active window, as 1.8.8 named it (that display is the one in use)
#define kMSBDBarFrontNone   2   // no window on that display: Finder (its Home Screen, its empty desktop, its App Switcher with no stage)
#define kMSBDDockFloorLevel 1034.0
enum { MSBDWindowSizeDefault = 0, MSBDWindowSizeSmall = 1, MSBDWindowSizeLarge = 2 };
#define kMSBDCascadeCovers 0.45   // (the share of the smaller window covered: "over another window")
#define kMSBDAppWindowSizesKey "appWindowSizes"   // (com.besiktasliseba.macstatusbar: a dictionary, bundle id -> choice text; absent: no app)
#define kMSBDAppWindowSizesMax 200                // (the most entries read, and the most Settings lists)
enum { MSBDAppSizeNone = -1, MSBDAppSizeSmall = 1, MSBDAppSizeLarge = 2, MSBDAppSizeMedium = 3, MSBDAppSizeFill = 4, MSBDAppSizeIPhone = 5 };
enum { kMSBDOpenFill = 4, kMSBDOpenIPhone = 5 };
#define kMSBDSnapMoveDistance 45.0     // a move: Stage Manager's edgePadding (17.5.1 and 18.5)
#define kMSBDSnapResizeDistance 10.0   // a resized side: Stage Manager's resize step on 18.5, measured
#define kMSBDSnapGap 6.0               // between neighbours: our layouts' tile gap
enum { MSBDSnapLeft = 1, MSBDSnapRight = 2, MSBDSnapTop = 4, MSBDSnapBottom = 8, MSBDSnapMove = 15 };
typedef struct { int x, y; } MSBDSnapWhy;
#define kMSBDDockPositionKey "dockPosition"   // (com.besiktasliseba.dockmagnification: "left" or "right"; anything else, or never set: the bottom)
enum { MSBDDockBottom = 0, MSBDDockLeft = 1, MSBDDockRight = 2 };
typedef struct { double settled, cand, candAt, placed; } MSBDDockStripState;
enum { MSBDStripSame = 0, MSBDStripFirst = 1, MSBDStripCandidate = 2, MSBDStripChanged = 3 };
enum { MSBDDockKeepMove = 0, MSBDDockKeepLeft = 1, MSBDDockKeepRight = 2, MSBDDockKeepBottom = 8 };
#define kMSBDAutoHideKey "autoHideDock"              // (com.besiktasliseba.dockmagnification) off unless switched on
#define kMSBDAutoHideSyncedKey "autoHideDockSynced"  // (the same domain: Apple's tick as it read at the last sync)
#define kMSBDAutoHideReaderKey "autoHideDockTrollPad"  // (the same domain: TrollPad answered for Apple's tick at the last sync)
enum { MSBDAutoHideKeep = 0, MSBDAutoHideSetApple = 1, MSBDAutoHideSetOurs = 2 };
enum { MSBDRoomNone = 0, MSBDRoomUnknown = 1, MSBDRoomSame = 2, MSBDRoomChanged = 3 };
#define kMSBDTurnLayoutCount 9
#define kMSBDTurnLayoutTolerance 6.0   // (a window counts as in a layout within 6 pt on each side: the Window menu's tick, DMCurrentLayoutName)
enum { MSBDTurnNone = 0, MSBDTurnLayout = 2, MSBDTurnRemembered = 3, MSBDTurnProportional = 4 };
#define kMSBDTurnPlacedTolerance 2.0   // (still where the turn put it: within 2 pt on each number -- the engines' own rounding of a place)
typedef struct { CGFloat top, left, bottom, right; } MSBDStageMargins;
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
@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)bundleID;
@end
@interface DMWeakTouchBox : NSObject
@property (nonatomic, weak) UITouch *touch;
+ (instancetype)boxWithTouch:(UITouch *)t;
@end
@interface UIWindow (DMPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
@interface DMSMTitleBar : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *bundle;
@property (nonatomic, copy) NSString *key;   // (its window: SMWindowKey.h -- the lights, the drag and the tap act on this window, M-2)
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) NSArray<UIButton *> *lights;
@property (nonatomic, weak) UIView *card;
// (1.8.8.3: where the finger or the pointer went down on the bar -- that touch, its window, the point in that window -- noted by the drag's
//  -gestureRecognizer:shouldReceiveTouch:; a second touch while it is down (downTwo); and the drag that follows it (-dm_pan:): its finger
//  (followTouch), where UIKit began the pan and the finger's way before that, in the card's superview; how much of that way is taken in (caught);
//  the finger's last point and the window's last way (lastAt, lastWay); and, once that finger is lifted while another goes on, the way from UIKit's
//  translation to the window's (handOff, handed))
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
#endif

MSBD_INTERNAL BOOL MSBDWinCore_DMButtonPointerEffects(void);
MSBD_INTERNAL int (*MSBDWinCore_gDMDockPosition_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMWindowsRoomPending_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gSMIPadDesktopScope_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMBarSize_ref(void));
MSBD_INTERNAL CGFloat MSBDWinCore_DMTVBarHeight(void);
MSBD_INTERNAL const CGFloat (*MSBDWinCore_kLightDot_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDWinCore_kMilkyWayCorner_ref(void));
MSBD_INTERNAL NSHashTable * __strong (*MSBDWinCore_gCopies_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kWinLabelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kWinPillKey_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMBarRTL(UIView *v);
MSBD_INTERNAL BOOL MSBDWinCore_DMDesktopTypingNow(void);
MSBD_INTERNAL NSMutableDictionary * __strong (*MSBDWinCore_gSidePromptCtx_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDWinCore_gSMFitSlots_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWinCore_gSMFreeWindows_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWinCore_gSMFitLoose_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDWinCore_gSMBehindDock_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDWinCore_kSMBarH_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kSMBarKey_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMSnapHits_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMSnapMisses_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMSnapWinHits_ref(void));
MSBD_INTERNAL int (*MSBDWinCore_gDMSnapWinMisses_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gDMScreenOff_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMGateTimer(NSTimer *t);
MSBD_INTERNAL BOOL (*MSBDWinCore_gDMOffSinceBack_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gStockBar_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gKbBarOnly_ref(void));
MSBD_INTERNAL CGRect MSBDWinCore_MSBDKeyboardNoteOnScreen(CGRect f, CGRect g, CGSize screen);
MSBD_INTERNAL bool MSBDWinCore_MSBDOwnBarUnderDockFloor(bool hardwareKeyboard, double barH, double barLevel, double floorLevel);
MSBD_INTERNAL double MSBDWinCore_MSBDKeyboardPillMeasure(double ownH, double remoteH);
MSBD_INTERNAL double MSBDWinCore_MSBDKeyboardHostShownHeight(CGRect onScreen, double hostFrameH, bool wholeHost, bool viewHidden, double viewAlpha, bool winHidden);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowCenterIn(CGRect u, CGSize screen, double top);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowShareIn(CGRect u, double fw, double fh);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowSizeShapeIn(int size, CGRect u, CGSize screen, double top);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowSizeFrameIn(int size, CGRect u, CGSize screen, double top, CGSize min);
MSBD_INTERNAL double MSBDWinCore_MSBDWindowOverlap(CGRect a, CGRect b);
MSBD_INTERNAL bool MSBDWinCore_MSBDAppSizeValid(int s);
MSBD_INTERNAL const char *MSBDWinCore_MSBDAppSizeName(int s);
MSBD_INTERNAL CFDictionaryRef MSBDWinCore_MSBDAppSizesRead(CFTypeRef stored, int *bad, int *over, CFTypeID *wrongType);
MSBD_INTERNAL int MSBDWinCore_MSBDAppSizeIn(CFDictionaryRef table, CFStringRef bundle);
MSBD_INTERNAL int MSBDWinCore_MSBDOpeningSize(int app, int windowSize, bool fillOn);
MSBD_INTERNAL bool MSBDWinCore_MSBDOpensFree(int app, bool fillOn, bool ownPlace, bool askedFor);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowPhoneIn(CGRect u, double bar, CGSize min);
MSBD_INTERNAL CFArrayRef MSBDWinCore_MSBDAppSizesToForget(bool baselineSet, CFDictionaryRef before, CFDictionaryRef after);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFitQuestionPanel(CGRect window);
MSBD_INTERNAL CGFloat MSBDWinCore_MSBDFitQuestionTitleY(CGRect fill);
MSBD_INTERNAL void MSBDWinCore_DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSnapFrame(CGRect f, unsigned how, const CGRect *others, int n, CGRect area, CGFloat gap, CGFloat dist, CGSize minSize, MSBDSnapWhy *why);
MSBD_INTERNAL const char *MSBDWinCore_MSBDSnapWhyText(int k);
MSBD_INTERNAL int MSBDWinCore_MSBDDockPositionFromString(const char *s);
MSBD_INTERNAL int MSBDWinCore_MSBDDockSideFor(int position, double width, double height);
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideStripOf(CGRect platter, CGSize screen, int side);
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideStripStep(MSBDDockStripState *st, double measured, double now, double fallback, int *event, double *was);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDDockSideDesktop(CGSize screen, int side, double strip, double top);
MSBD_INTERNAL double MSBDWinCore_MSBDDockSideTitleX(double seam, double width, double screenWidth, double margin);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDDockSideKeepOut(CGRect f, CGRect area, unsigned how);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideStored(int isBool, int value);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideOn(int ours);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSync(int ours, int apple, int synced);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSyncedNow(int synced, int then, int now);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideSyncedValue(int ours, int apple, int step, int appleAfter);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideTickFor(int ours);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideWritesApple(int step, int ours, int refused);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideRefused(int ours, int appleAfter);
MSBD_INTERNAL int MSBDWinCore_MSBDAutoHideCanAct(int hooks);
MSBD_INTERNAL int MSBDWinCore_MSBDRoomNowFrom(int loaded, int hides, int partOn, double processAge);
MSBD_INTERNAL int MSBDWinCore_MSBDRoomAtStart(int saved, int now);
MSBD_INTERNAL int MSBDWinCore_MSBDRoomToSave(int pending, int now);
MSBD_INTERNAL const char *const (*MSBDWinCore_kMSBDTurnLayouts_ref(void))[kMSBDTurnLayoutCount];
MSBD_INTERNAL int MSBDWinCore_MSBDTurnLayoutIndex(CGRect f, const CGRect *layouts, int n, CGFloat tol);
MSBD_INTERNAL int MSBDWinCore_MSBDTurnLayoutNamed(const char *name);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDTurnPlaceFor(CGRect layoutNew, CGRect remembered, CGRect proportional, int *why);
MSBD_INTERNAL int MSBDWinCore_MSBDTurnNoteIndex(CGRect f, int i, CGRect placed, CGFloat tol, bool *keep);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSpreadFrame(int i, int n, CGRect u, CGSize size);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDSavedFrameForEngine(CGRect f, bool savedStage, MSBDStageMargins savedM, bool nowStage, MSBDStageMargins nowM, bool *converted);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFrameForApp(CGRect f, long o, CGFloat w, CGFloat h);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDFrameOnScreen(CGRect f, long o, CGFloat w, CGFloat h);
MSBD_INTERNAL int MSBDWinCore_MSBDWindowFrameInDisplayTerms(CGRect f, long o, CGSize window);
MSBD_INTERNAL CGRect MSBDWinCore_MSBDWindowFrameFromDisplayTerms(CGRect f, long o, CGFloat w, CGFloat h);
MSBD_INTERNAL double MSBDWinCore_MSBDStillAngle(long o, CGFloat nativeW, CGFloat nativeH);
MSBD_INTERNAL int MSBDWinCore_MSBDStillQuarter(double angle);
MSBD_INTERNAL BOOL (*MSBDWinCore_gOwnBarUnderFloor_ref(void));
MSBD_INTERNAL id MSBDWinCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDWinCore_DMCmdTabSelectedItem(id vc);
MSBD_INTERNAL id MSBDWinCore_DMSBManager(const char *cls);
MSBD_INTERNAL NSString *MSBDWinCore_DMBoolStr(id obj, NSString *name);
MSBD_INTERNAL BOOL MSBDWinCore_DMControlCenterActive(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMGARefuses(NSString *what);
MSBD_INTERNAL BOOL MSBDWinCore_DMAppNeedsFullScreen(NSString *bundleID);
MSBD_INTERNAL int MSBDWinCore_DMAppMedusaFlagOnly(NSString *bundleID, NSString **why);
MSBD_INTERNAL id MSBDWinCore_DMSwitcherController(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMWaitForContextMenu(NSString *key, dispatch_block_t again);
MSBD_INTERNAL BOOL MSBDWinCore_DMStarting(void);
MSBD_INTERNAL BOOL (*MSBDWinCore_gAerialNotWorking_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gAerialSeenWindow_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMAerialMarkWorking(void);
MSBD_INTERNAL void MSBDWinCore_DMAerialTrigger(NSString *bundleID, CGRect frame);
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialInstalled(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialToggleOn(void);
MSBD_INTERNAL BOOL (*MSBDWinCore_gSMCheckOK_ref(void));
MSBD_INTERNAL NSString *MSBDWinCore_DMSMNormEncoding(const char *e);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigOfMethod(Method m);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigObj(void);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSigObjObj(void);
MSBD_INTERNAL long long MSBDWinCore_DMSMAttrTimeOr(id attrs, long long dflt);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMIsStage(id s);
MSBD_INTERNAL NSDictionary *MSBDWinCore_DMSMStageItemsMap(id stage);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMItemBundle(id item);
MSBD_INTERNAL id MSBDWinCore_DMSMStageDisplayIdentity(id stage);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardIsFullSize(UIView *card);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStandInRun(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMEngine(void);
MSBD_INTERNAL UIWindow *MSBDWinCore_DMStatusBarWindow(void);
MSBD_INTERNAL void MSBDWinCore_DMCoverShow(void);
MSBD_INTERNAL void MSBDWinCore_DMCoverShowFor(double hold);
MSBD_INTERNAL void MSBDWinCore_DMCoverFadeOut(NSTimeInterval delay);
MSBD_INTERNAL UIView *MSBDWinCore_DMFindMilkyWayWindow(NSString *bundleID);
MSBD_INTERNAL void MSBDWinCore_DMWaitFor(BOOL (^condition)(void), int tries, void (^done)(BOOL ok));
MSBD_INTERNAL BOOL (*MSBDWinCore_gFlexResize_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gWindowsBehindApps_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gWindowsPinnedForward_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gFullScreenRaised_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gDockMenuOpen_ref(void));
MSBD_INTERNAL __weak UIWindow * (*MSBDWinCore_gDockMenuWindow_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWinCore_gFullScreenActivatedBundle_ref(void));
MSBD_INTERNAL UIWindow *MSBDWinCore_DMMilkyWayLayer(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowMinimized(UIView *window);
MSBD_INTERNAL const void * (*MSBDWinCore_kStageHiddenKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kMSWAwayKey_ref(void));
MSBD_INTERNAL NSUInteger (*MSBDWinCore_gMSWAwayCount_ref(void));
MSBD_INTERNAL NSUInteger MSBDWinCore_DMVisibleWindowCount(void);
MSBD_INTERNAL void MSBDWinCore_DMSMMinimizeUnpinnedForHome(NSString *why);
MSBD_INTERNAL BOOL MSBDWinCore_DMFullScreenAppInFront(void);
MSBD_INTERNAL CGFloat (*MSBDWinCore_gSoftKeyboardH_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMFullScreenAppTyping(void);
MSBD_INTERNAL CGFloat MSBDWinCore_DMDesiredWindowLevel(void);
MSBD_INTERNAL UIWindow *MSBDWinCore_DMWindowLayer(void);
MSBD_INTERNAL void MSBDWinCore_DMApplyWindowLevel(void);
MSBD_INTERNAL BOOL (*MSBDWinCore_gWindowsHiddenForLibrary_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gLibraryDismissing_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWinCore_gLibraryDismissingAt_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMLibraryVisible(void);
MSBD_INTERNAL id MSBDWinCore_DMSwitcherDefaults(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStageManagerOnNow(void);
MSBD_INTERNAL void MSBDWinCore_DMSyncWindowsForLibraryBody(void);
MSBD_INTERNAL void MSBDWinCore_DMToggleWindowsForward(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMAnswerOpenOnceRunning(id block, NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDWinCore_gForceFullScreenLaunch_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMMinimizeWindow(UIView *window);
MSBD_INTERNAL void MSBDWinCore_DMMinimizeStage(UIView *stage);
MSBD_INTERNAL BOOL MSBDWinCore_DMSurfaceWindowForApp(NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDWinCore_gIconTapLaunch_ref(void));
MSBD_INTERNAL CGRect (*MSBDWinCore_gPendingWindowFrame_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWinCore_gLastWindowFrames_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMZetsuAskFrame(NSString *bundleID, CGRect frame);
MSBD_INTERNAL void MSBDWinCore_DMMilkyWayAskFrame(NSString *bundleID, CGRect frame);
MSBD_INTERNAL BOOL MSBDWinCore_DMEnlargeNewWindow(UIView *window);
MSBD_INTERNAL void MSBDWinCore_DMShrinkCoverInto(UIView *window);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuWindows(void);
MSBD_INTERNAL NSString *MSBDWinCore_DMZetsuWindowBundle(UIWindow *w);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuAllWindows(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMZetsuInstalled(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMZetsuCannotHost(NSString *bundleID);
MSBD_INTERNAL void MSBDWinCore_DMZetsuLaunch(NSString *bundleID);
MSBD_INTERNAL const CGFloat (*MSBDWinCore_kZetsuFrontLevel_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kZetsuLevelKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kZetsuAdoptedKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kZetsuAdoptTimeKey_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMIsZetsuWindow(id v);
MSBD_INTERNAL id MSBDWinCore_DMZetsuController(UIWindow *w);
MSBD_INTERNAL UIWindow *MSBDWinCore_DMZetsuWindowFor(NSString *bundleID);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDWinCore_DMZetsuOrdered(void);
MSBD_INTERNAL void MSBDWinCore_DMZetsuApplyLevels(void);
MSBD_INTERNAL void MSBDWinCore_DMZetsuSurface(UIWindow *w);
MSBD_INTERNAL void MSBDWinCore_DMZetsuRaise(UIWindow *w);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWinCore_gZetsuFlexFrames_ref(void));
MSBD_INTERNAL long (*MSBDWinCore_gSceneFullOrientation_ref(void));
MSBD_INTERNAL void (^ __strong *MSBDWinCore_gNextSceneFrameDone_ref(void))(void);
MSBD_INTERNAL NSHashTable<UIView *> * __strong (*MSBDWinCore_gA5PicStages_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMZetsuFixScale(UIWindow *w);
MSBD_INTERNAL void MSBDWinCore_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void));
MSBD_INTERNAL void MSBDWinCore_DMZetsuClose(UIWindow *w);
MSBD_INTERNAL const void * (*MSBDWinCore_kZetsuGripLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kZetsuGripRKey_ref(void));
MSBD_INTERNAL unsigned (*MSBDWinCore_gDMDockGen_ref(void));
MSBD_INTERNAL unsigned (*MSBDWinCore_gDMDockPlaceGen_ref(void));
MSBD_INTERNAL SBApplication *MSBDWinCore_DMActiveApp(void);
#if DEBUG
MSBD_INTERNAL BOOL MSBDWinCore_DMNoPasscodeSet(void);
#endif
MSBD_INTERNAL BOOL MSBDWinCore_DMLockUp(id mgr);
MSBD_INTERNAL int (*MSBDWinCore_gDMTouchWatchArm_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWinCore_gDMTouchWatchWhy_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kFitSizeKey_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMShowMilkyWayVeil(UIView *window);
MSBD_INTERNAL UIWindow *MSBDWinCore_DMAerialWindow(void);
MSBD_INTERNAL void MSBDWinCore_DMCollectStages(UIView *v, int depth, NSMutableArray *out);
MSBD_INTERNAL UIEdgeInsets (*MSBDWinCore_gA5Insets_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMA5MacGeometry(void);
MSBD_INTERNAL CGRect MSBDWinCore_DMA5StageFromWindow(CGRect r);
MSBD_INTERNAL CGRect MSBDWinCore_DMA5WindowFromStage(CGRect f);
MSBD_INTERNAL CGSize MSBDWinCore_DMEngineWindowMin(void);
MSBD_INTERNAL CGFloat MSBDWinCore_DMSpringBoardDockHeight(void);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDWinCore_DMSMLayoutsNow(void);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDWinCore_gSMTurnPlaced_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> *MSBDWinCore_DMSMTurnLayouts(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSpotlightHolds(void);
MSBD_INTERNAL const CGFloat (*MSBDWinCore_kStageBarHeight_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kStageGripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kStageGripBRKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kStageClosingKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kStageGoingFullKey_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWinCore_gFSFitBundle_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gFSFitLeft_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMFitForgetFullScreenTile(NSString *bundleID, NSString *why);
MSBD_INTERNAL void MSBDWinCore_DMFitForgetFullScreenWayBack(NSString *bundleID, NSString *why);
MSBD_INTERNAL void MSBDWinCore_DMFitFullScreenBackFree(NSString *bundleID);
MSBD_INTERNAL void MSBDWinCore_DMFitRejoinAfterFullScreen(NSString *bundleID);
MSBD_INTERNAL UIView *MSBDWinCore_DMStageInnerView(UIView *stage);
MSBD_INTERNAL const void * (*MSBDWinCore_kStageIntentKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kStageEnteringKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gStageFrameBypass_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWinCore_gPreSide_ref(void));
MSBD_INTERNAL NSString * __strong (*MSBDWinCore_gPreSideBundle_ref(void));
MSBD_INTERNAL CFTimeInterval (*MSBDWinCore_gPreSideUntil_ref(void));
MSBD_INTERNAL CGRect (*MSBDWinCore_gPreSideFrame_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMApplyGroupSlots(UIView *fresh);
MSBD_INTERNAL CGRect MSBDWinCore_DMSideChoiceFrame(NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
MSBD_INTERNAL void MSBDWinCore_DMApplySideChoice(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle, NSString *side);
MSBD_INTERNAL BOOL MSBDWinCore_DMStageStillZooming(UIView *stage);
MSBD_INTERNAL const void * (*MSBDWinCore_kStageCascadedKey_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMInitSwitcherLog(void);
#if DEBUG
MSBD_INTERNAL double MSBDWinCore_DMCPULoad(void);
#endif
#if DEBUG
MSBD_INTERNAL double MSBDWinCore_DMAvailableRAM(void);
#endif
MSBD_INTERNAL UIView * __strong (*MSBDWinCore_gOverlay_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gOverlayOpenedOverSpotlight_ref(void));
MSBD_INTERNAL BOOL (*MSBDWinCore_gOverlayOpenedOverCover_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMAXActivateControl(UIControl *c);
MSBD_INTERNAL UIWindow * __strong (*MSBDWinCore_gMenuWindow_ref(void));
MSBD_INTERNAL long (*MSBDWinCore_gMenuRotatorBuiltForOrientation_ref(void));
MSBD_INTERNAL CGSize (*MSBDWinCore_gMenuBuiltForScreen_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kOverlayEscapeKey_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMOverlayEscape(UIWindow *inWindow);
MSBD_INTERNAL long (*MSBDWinCore_gLastConfidentLandscapeOrientation_ref(void));
MSBD_INTERNAL long MSBDWinCore_DMLandscapeSide(void);
MSBD_INTERNAL long MSBDWinCore_DMRealInterfaceOrientation(void);
MSBD_INTERNAL UIView *MSBDWinCore_DMMenuHost(void);
MSBD_INTERNAL void MSBDWinCore_DMRemoveOverlayNow(void);
MSBD_INTERNAL void MSBDWinCore_DMCloseOverlay(void);
MSBD_INTERNAL UIUserInterfaceStyle MSBDWinCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL UIControl *MSBDWinCore_DMMakeOverlay(UIView *host, CGFloat dimAlpha);
MSBD_INTERNAL id MSBDWinCore_DMProxyForBundle(NSString *bundleID);
MSBD_INTERNAL dispatch_block_t MSBDWinCore_DMCloseThen(dispatch_block_t action);
MSBD_INTERNAL BOOL MSBDWinCore_DMTitleTapWithMenuOpen(UIButton *btn);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSNumber *> * __strong (*MSBDWinCore_gWindowLaunchUntil_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowedLaunchEligible(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDWinCore_DMWindowedLaunch(NSString *bundleID);
MSBD_INTERNAL void MSBDWinCore_DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items);
MSBD_INTERNAL BOOL MSBDWinCore_DMDesktopPointerTouch(UITouch *t, UIEvent *e);
MSBD_INTERNAL void MSBDWinCore_DMDesktopAreaChanged(void);
MSBD_INTERNAL void MSBDWinCore_DMOpenNativeWindowMenu(UIButton *btn);
MSBD_INTERNAL void MSBDWinCore_DMMinimizeActiveApp(void);
MSBD_INTERNAL void MSBDWinCore_DMDotsApply(void);
MSBD_INTERNAL const void * (*MSBDWinCore_kA5GripBLKey_ref(void));
MSBD_INTERNAL const void * (*MSBDWinCore_kA5GripBRKey_ref(void));
MSBD_INTERNAL id MSBDWinCore_DMA5PicCompletion(id scene, id settings, id completion);
MSBD_INTERNAL const void * (*MSBDWinCore_kA5EntranceTargetKey_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMA5HoldStageAt(UIView *stage, CGRect target, CFTimeInterval until);
MSBD_INTERNAL void MSBDWinCore_DMA5NoteProvisionalPlace(UIView *stage, CGRect placed);
MSBD_INTERNAL BOOL MSBDWinCore_DMA5DragAllowedAt(UIView *stage, CGPoint p);
MSBD_INTERNAL BOOL MSBDWinCore_DMAerialStageLocked(UIView *stage);
MSBD_INTERNAL void MSBDWinCore_DMAerial30NoteDown(UIView *stage, UITouch *touch);
MSBD_INTERNAL void MSBDWinCore_DMA5SyncHostMaskBy(UIView *stage, const char *by);
MSBD_INTERNAL const void * (*MSBDWinCore_kA5BornKey_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMCoverSheetShown(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMAutoHideLayout(void);
MSBD_INTERNAL CGFloat MSBDWinCore_DMMenuBarHeight(void);
MSBD_INTERNAL CGFloat MSBDWinCore_DMMenuBarKnownHeight(void);
MSBD_INTERNAL id MSBDWinCore_DMBarSizeAerialWindowSettings(id scene, id settings);
MSBD_INTERNAL BOOL MSBDWinCore_DMRefitTopWanted(int part);
MSBD_INTERNAL void MSBDWinCore_DMRefitTopDone(int part);
MSBD_INTERNAL CGFloat MSBDWinCore_DMTopLimit(void);
MSBD_INTERNAL CGFloat MSBDWinCore_DMAutoHideTitleShiftOf(UIView *stage);
MSBD_INTERNAL CGFloat MSBDWinCore_DMAutoHideShiftOf(UIView *stage);
MSBD_INTERNAL void MSBDWinCore_DMAutoHideNoteFrame(UIView *stage);
MSBD_INTERNAL NSMutableSet<NSString *> *MSBDWinCore_DMSMMinimizedSet(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWindowAction(NSString *key, NSString *name);
MSBD_INTERNAL id MSBDWinCore_DMSMIdentityOfScreen(UIScreen *sc);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMIsMainIdentity(id identity);
MSBD_INTERNAL double MSBDWinCore_DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRedLight(NSString *key);
MSBD_INTERNAL id MSBDWinCore_DMSMStageOf(NSString *key);
MSBD_INTERNAL id MSBDWinCore_DMSMShownMainStage(void);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMItemKey(id item);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMCardKey(UIView *card);
MSBD_INTERNAL id MSBDWinCore_DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_INTERNAL void MSBDWinCore_DMSMFitHiddenStages(id onScreen, NSDictionary<NSString *, NSString *> *layouts, NSDictionary<NSString *, NSDictionary *> *places);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRequestWindow(NSString *key, id attrs, long policy);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMFullScreenBundle(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMFrontIsFullScreen(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWindowsBehindFullScreen(void);
MSBD_INTERNAL void MSBDWinCore_DMSMWindowsForward(BOOL forward);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMRequestStageOrderAs(id stage, NSDictionary *timeByItem, id frontItem, BOOL activates);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMToggleZoom(NSString *key);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMCardBundle(UIView *card);
MSBD_INTERNAL void MSBDWinCore_DMSMBringToFront(NSString *key);
MSBD_INTERNAL NSHashTable * __strong (*MSBDWinCore_gSMBars_ref(void));
MSBD_INTERNAL BOOL MSBDWinCore_DMSwitcherEnvOfView(UIView *v, long long *env);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardInSwitcher(UIView *card);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMCardGoesHome(UIView *card);
MSBD_INTERNAL NSHashTable * __strong (*MSBDWinCore_gSMCards_ref(void));
MSBD_INTERNAL UIView *MSBDWinCore_DMSMCardFor(NSString *key);
MSBD_INTERNAL NSArray<NSString *> *MSBDWinCore_DMSMWindowKeysOn(UIScreen *screen);
MSBD_INTERNAL NSArray<NSString *> *MSBDWinCore_DMSMWindowKeys(void);
MSBD_INTERNAL UIView *MSBDWinCore_DMSMCardOfView(UIView *v);
MSBD_INTERNAL SBAppSwitcherPageView *MSBDWinCore_DMSMPageViewOf(UIView *card);
MSBD_INTERNAL id MSBDWinCore_DMSMWorkingStage(void);
MSBD_INTERNAL NSString *MSBDWinCore_DMSMSlotNameForFrameIn(CGRect f, id stage);
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDWinCore_DMSMOpenWindowFrames(void);
MSBD_INTERNAL CGRect MSBDWinCore_DMSMUsableAreaForStage(id stage, CGSize *screenOut);
MSBD_INTERNAL CGRect MSBDWinCore_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut);
MSBD_INTERNAL CGFloat MSBDWinCore_DMSMMinWindowWidth(CGSize screen);
MSBD_INTERNAL CGRect MSBDWinCore_DMSMLayoutFrameIn(NSString *name, CGRect u, CGSize screen);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyLayoutsIn(NSDictionary<NSString *, NSString *> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyPlacesIn(NSDictionary<NSString *, id> *bundleToLayout, id stage);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser);
MSBD_INTERNAL void MSBDWinCore_DMSMAppSizeForgetPlace(NSString *bundle);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMWorkspaceBusy(void);
MSBD_INTERNAL void MSBDWinCore_DMSMFitTick(BOOL force);
MSBD_INTERNAL char (*MSBDWinCore_kSMGripLKey_ref(void));
MSBD_INTERNAL char (*MSBDWinCore_kSMGripRKey_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show);
MSBD_INTERNAL void MSBDWinCore_DMSMChromeOnTop(UIView *card, UIView *bar);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStripPresentationEnd(NSString *why);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMStripHoldsBack(NSString *what, dispatch_block_t act);
MSBD_INTERNAL char (*MSBDWinCore_kSMGrabberAppleAlphaKey_ref(void));
MSBD_INTERNAL void MSBDWinCore_DMSMGrabberAlphaOurs(UIView *g, CGFloat a);
MSBD_INTERNAL void MSBDWinCore_DMSMDeskOutsideTouch(void);
MSBD_INTERNAL void MSBDWinCore_DMSMSwipeHookInstall(void);
MSBD_INTERNAL BOOL MSBDWinCore_DMSMAfterTVEmptyHolds(NSString *bundle, dispatch_block_t block);
MSBD_INTERNAL void MSBDWinCore_DMSMHookBottomInsets17(void);
MSBD_INTERNAL void MSBDWinCore_DMSnapForgetSMFront(void);

#ifdef MSBD_WINDOW_CORE_TU
#define DMButtonPointerEffects MSBDWinCore_DMButtonPointerEffects
#define gDMDockPosition (*MSBDWinCore_gDMDockPosition_ref())
#define gDMWindowsRoomPending (*MSBDWinCore_gDMWindowsRoomPending_ref())
#define gSMIPadDesktopScope (*MSBDWinCore_gSMIPadDesktopScope_ref())
#define gDMBarSize (*MSBDWinCore_gDMBarSize_ref())
#define DMTVBarHeight MSBDWinCore_DMTVBarHeight
#define kLightDot (*MSBDWinCore_kLightDot_ref())
#define kMilkyWayCorner (*MSBDWinCore_kMilkyWayCorner_ref())
#define gCopies (*MSBDWinCore_gCopies_ref())
#define kWinLabelKey (*MSBDWinCore_kWinLabelKey_ref())
#define kWinPillKey (*MSBDWinCore_kWinPillKey_ref())
#define DMBarRTL MSBDWinCore_DMBarRTL
#define DMDesktopTypingNow MSBDWinCore_DMDesktopTypingNow
#define gSidePromptCtx (*MSBDWinCore_gSidePromptCtx_ref())
#define gSMFitSlots (*MSBDWinCore_gSMFitSlots_ref())
#define gSMFreeWindows (*MSBDWinCore_gSMFreeWindows_ref())
#define gSMFitLoose (*MSBDWinCore_gSMFitLoose_ref())
#define gSMBehindDock (*MSBDWinCore_gSMBehindDock_ref())
#define kSMBarH (*MSBDWinCore_kSMBarH_ref())
#define kSMBarKey (*MSBDWinCore_kSMBarKey_ref())
#define gDMSnapHits (*MSBDWinCore_gDMSnapHits_ref())
#define gDMSnapMisses (*MSBDWinCore_gDMSnapMisses_ref())
#define gDMSnapWinHits (*MSBDWinCore_gDMSnapWinHits_ref())
#define gDMSnapWinMisses (*MSBDWinCore_gDMSnapWinMisses_ref())
#define gDMScreenOff (*MSBDWinCore_gDMScreenOff_ref())
#define DMGateTimer MSBDWinCore_DMGateTimer
#define gDMOffSinceBack (*MSBDWinCore_gDMOffSinceBack_ref())
#define gStockBar (*MSBDWinCore_gStockBar_ref())
#define gKbBarOnly (*MSBDWinCore_gKbBarOnly_ref())
#define MSBDKeyboardNoteOnScreen MSBDWinCore_MSBDKeyboardNoteOnScreen
#define MSBDOwnBarUnderDockFloor MSBDWinCore_MSBDOwnBarUnderDockFloor
#define MSBDKeyboardPillMeasure MSBDWinCore_MSBDKeyboardPillMeasure
#define MSBDKeyboardHostShownHeight MSBDWinCore_MSBDKeyboardHostShownHeight
#define MSBDWindowCenterIn MSBDWinCore_MSBDWindowCenterIn
#define MSBDWindowShareIn MSBDWinCore_MSBDWindowShareIn
#define MSBDWindowSizeShapeIn MSBDWinCore_MSBDWindowSizeShapeIn
#define MSBDWindowSizeFrameIn MSBDWinCore_MSBDWindowSizeFrameIn
#define MSBDWindowOverlap MSBDWinCore_MSBDWindowOverlap
#define MSBDAppSizeValid MSBDWinCore_MSBDAppSizeValid
#define MSBDAppSizeName MSBDWinCore_MSBDAppSizeName
#define MSBDAppSizesRead MSBDWinCore_MSBDAppSizesRead
#define MSBDAppSizeIn MSBDWinCore_MSBDAppSizeIn
#define MSBDOpeningSize MSBDWinCore_MSBDOpeningSize
#define MSBDOpensFree MSBDWinCore_MSBDOpensFree
#define MSBDWindowPhoneIn MSBDWinCore_MSBDWindowPhoneIn
#define MSBDAppSizesToForget MSBDWinCore_MSBDAppSizesToForget
#define MSBDFitQuestionPanel MSBDWinCore_MSBDFitQuestionPanel
#define MSBDFitQuestionTitleY MSBDWinCore_MSBDFitQuestionTitleY
#define DMTitleRecordHandEnded MSBDWinCore_DMTitleRecordHandEnded
#define MSBDSnapFrame MSBDWinCore_MSBDSnapFrame
#define MSBDSnapWhyText MSBDWinCore_MSBDSnapWhyText
#define MSBDDockPositionFromString MSBDWinCore_MSBDDockPositionFromString
#define MSBDDockSideFor MSBDWinCore_MSBDDockSideFor
#define MSBDDockSideStripOf MSBDWinCore_MSBDDockSideStripOf
#define MSBDDockSideStripStep MSBDWinCore_MSBDDockSideStripStep
#define MSBDDockSideDesktop MSBDWinCore_MSBDDockSideDesktop
#define MSBDDockSideTitleX MSBDWinCore_MSBDDockSideTitleX
#define MSBDDockSideKeepOut MSBDWinCore_MSBDDockSideKeepOut
#define MSBDAutoHideStored MSBDWinCore_MSBDAutoHideStored
#define MSBDAutoHideOn MSBDWinCore_MSBDAutoHideOn
#define MSBDAutoHideSync MSBDWinCore_MSBDAutoHideSync
#define MSBDAutoHideSyncedNow MSBDWinCore_MSBDAutoHideSyncedNow
#define MSBDAutoHideSyncedValue MSBDWinCore_MSBDAutoHideSyncedValue
#define MSBDAutoHideTickFor MSBDWinCore_MSBDAutoHideTickFor
#define MSBDAutoHideWritesApple MSBDWinCore_MSBDAutoHideWritesApple
#define MSBDAutoHideRefused MSBDWinCore_MSBDAutoHideRefused
#define MSBDAutoHideCanAct MSBDWinCore_MSBDAutoHideCanAct
#define MSBDRoomNowFrom MSBDWinCore_MSBDRoomNowFrom
#define MSBDRoomAtStart MSBDWinCore_MSBDRoomAtStart
#define MSBDRoomToSave MSBDWinCore_MSBDRoomToSave
#define kMSBDTurnLayouts (*MSBDWinCore_kMSBDTurnLayouts_ref())
#define MSBDTurnLayoutIndex MSBDWinCore_MSBDTurnLayoutIndex
#define MSBDTurnLayoutNamed MSBDWinCore_MSBDTurnLayoutNamed
#define MSBDTurnPlaceFor MSBDWinCore_MSBDTurnPlaceFor
#define MSBDTurnNoteIndex MSBDWinCore_MSBDTurnNoteIndex
#define MSBDSpreadFrame MSBDWinCore_MSBDSpreadFrame
#define MSBDSavedFrameForEngine MSBDWinCore_MSBDSavedFrameForEngine
#define MSBDFrameForApp MSBDWinCore_MSBDFrameForApp
#define MSBDFrameOnScreen MSBDWinCore_MSBDFrameOnScreen
#define MSBDWindowFrameInDisplayTerms MSBDWinCore_MSBDWindowFrameInDisplayTerms
#define MSBDWindowFrameFromDisplayTerms MSBDWinCore_MSBDWindowFrameFromDisplayTerms
#define MSBDStillAngle MSBDWinCore_MSBDStillAngle
#define MSBDStillQuarter MSBDWinCore_MSBDStillQuarter
#define gOwnBarUnderFloor (*MSBDWinCore_gOwnBarUnderFloor_ref())
#define DMCall MSBDWinCore_DMCall
#define DMCmdTabSelectedItem MSBDWinCore_DMCmdTabSelectedItem
#define DMSBManager MSBDWinCore_DMSBManager
#define DMBoolStr MSBDWinCore_DMBoolStr
#define DMControlCenterActive MSBDWinCore_DMControlCenterActive
#define DMGARefuses MSBDWinCore_DMGARefuses
#define DMAppNeedsFullScreen MSBDWinCore_DMAppNeedsFullScreen
#define DMAppMedusaFlagOnly MSBDWinCore_DMAppMedusaFlagOnly
#define DMSwitcherController MSBDWinCore_DMSwitcherController
#define DMWaitForContextMenu MSBDWinCore_DMWaitForContextMenu
#define DMStarting MSBDWinCore_DMStarting
#define gAerialNotWorking (*MSBDWinCore_gAerialNotWorking_ref())
#define gAerialSeenWindow (*MSBDWinCore_gAerialSeenWindow_ref())
#define DMAerialMarkWorking MSBDWinCore_DMAerialMarkWorking
#define DMAerialTrigger MSBDWinCore_DMAerialTrigger
#define DMAerialInstalled MSBDWinCore_DMAerialInstalled
#define DMAerialToggleOn MSBDWinCore_DMAerialToggleOn
#define gSMCheckOK (*MSBDWinCore_gSMCheckOK_ref())
#define DMSMNormEncoding MSBDWinCore_DMSMNormEncoding
#define DMSMSigOfMethod MSBDWinCore_DMSMSigOfMethod
#define DMSMSigOK MSBDWinCore_DMSMSigOK
#define DMSMSigObj MSBDWinCore_DMSMSigObj
#define DMSMSigObjObj MSBDWinCore_DMSMSigObjObj
#define DMSMAttrTimeOr MSBDWinCore_DMSMAttrTimeOr
#define DMSMIsStage MSBDWinCore_DMSMIsStage
#define DMSMStageItemsMap MSBDWinCore_DMSMStageItemsMap
#define DMSMItemBundle MSBDWinCore_DMSMItemBundle
#define DMSMStageDisplayIdentity MSBDWinCore_DMSMStageDisplayIdentity
#define DMSMCardIsFullSize MSBDWinCore_DMSMCardIsFullSize
#define DMSMStandInRun MSBDWinCore_DMSMStandInRun
#define DMSMEngine MSBDWinCore_DMSMEngine
#define DMStatusBarWindow MSBDWinCore_DMStatusBarWindow
#define DMCoverShow MSBDWinCore_DMCoverShow
#define DMCoverShowFor MSBDWinCore_DMCoverShowFor
#define DMCoverFadeOut MSBDWinCore_DMCoverFadeOut
#define DMFindMilkyWayWindow MSBDWinCore_DMFindMilkyWayWindow
#define DMWaitFor MSBDWinCore_DMWaitFor
#define gFlexResize (*MSBDWinCore_gFlexResize_ref())
#define gWindowsBehindApps (*MSBDWinCore_gWindowsBehindApps_ref())
#define gWindowsPinnedForward (*MSBDWinCore_gWindowsPinnedForward_ref())
#define gFullScreenRaised (*MSBDWinCore_gFullScreenRaised_ref())
#define gDockMenuOpen (*MSBDWinCore_gDockMenuOpen_ref())
#define gDockMenuWindow (*MSBDWinCore_gDockMenuWindow_ref())
#define gFullScreenActivatedBundle (*MSBDWinCore_gFullScreenActivatedBundle_ref())
#define DMMilkyWayLayer MSBDWinCore_DMMilkyWayLayer
#define DMWindowMinimized MSBDWinCore_DMWindowMinimized
#define kStageHiddenKey (*MSBDWinCore_kStageHiddenKey_ref())
#define kMSWAwayKey (*MSBDWinCore_kMSWAwayKey_ref())
#define gMSWAwayCount (*MSBDWinCore_gMSWAwayCount_ref())
#define DMVisibleWindowCount MSBDWinCore_DMVisibleWindowCount
#define DMSMMinimizeUnpinnedForHome MSBDWinCore_DMSMMinimizeUnpinnedForHome
#define DMFullScreenAppInFront MSBDWinCore_DMFullScreenAppInFront
#define gSoftKeyboardH (*MSBDWinCore_gSoftKeyboardH_ref())
#define DMFullScreenAppTyping MSBDWinCore_DMFullScreenAppTyping
#define DMDesiredWindowLevel MSBDWinCore_DMDesiredWindowLevel
#define DMWindowLayer MSBDWinCore_DMWindowLayer
#define DMApplyWindowLevel MSBDWinCore_DMApplyWindowLevel
#define gWindowsHiddenForLibrary (*MSBDWinCore_gWindowsHiddenForLibrary_ref())
#define gLibraryDismissing (*MSBDWinCore_gLibraryDismissing_ref())
#define gLibraryDismissingAt (*MSBDWinCore_gLibraryDismissingAt_ref())
#define DMLibraryVisible MSBDWinCore_DMLibraryVisible
#define DMSwitcherDefaults MSBDWinCore_DMSwitcherDefaults
#define DMSMStageManagerOnNow MSBDWinCore_DMSMStageManagerOnNow
#define DMSyncWindowsForLibraryBody MSBDWinCore_DMSyncWindowsForLibraryBody
#define DMToggleWindowsForward MSBDWinCore_DMToggleWindowsForward
#define DMAnswerOpenOnceRunning MSBDWinCore_DMAnswerOpenOnceRunning
#define gForceFullScreenLaunch (*MSBDWinCore_gForceFullScreenLaunch_ref())
#define DMMinimizeWindow MSBDWinCore_DMMinimizeWindow
#define DMMinimizeStage MSBDWinCore_DMMinimizeStage
#define DMSurfaceWindowForApp MSBDWinCore_DMSurfaceWindowForApp
#define gIconTapLaunch (*MSBDWinCore_gIconTapLaunch_ref())
#define gPendingWindowFrame (*MSBDWinCore_gPendingWindowFrame_ref())
#define gLastWindowFrames (*MSBDWinCore_gLastWindowFrames_ref())
#define DMZetsuAskFrame MSBDWinCore_DMZetsuAskFrame
#define DMMilkyWayAskFrame MSBDWinCore_DMMilkyWayAskFrame
#define DMEnlargeNewWindow MSBDWinCore_DMEnlargeNewWindow
#define DMShrinkCoverInto MSBDWinCore_DMShrinkCoverInto
#define DMZetsuWindows MSBDWinCore_DMZetsuWindows
#define DMZetsuWindowBundle MSBDWinCore_DMZetsuWindowBundle
#define DMZetsuAllWindows MSBDWinCore_DMZetsuAllWindows
#define DMZetsuInstalled MSBDWinCore_DMZetsuInstalled
#define DMZetsuCannotHost MSBDWinCore_DMZetsuCannotHost
#define DMZetsuLaunch MSBDWinCore_DMZetsuLaunch
#define kZetsuFrontLevel (*MSBDWinCore_kZetsuFrontLevel_ref())
#define kZetsuLevelKey (*MSBDWinCore_kZetsuLevelKey_ref())
#define kZetsuAdoptedKey (*MSBDWinCore_kZetsuAdoptedKey_ref())
#define kZetsuAdoptTimeKey (*MSBDWinCore_kZetsuAdoptTimeKey_ref())
#define DMIsZetsuWindow MSBDWinCore_DMIsZetsuWindow
#define DMZetsuController MSBDWinCore_DMZetsuController
#define DMZetsuWindowFor MSBDWinCore_DMZetsuWindowFor
#define DMZetsuOrdered MSBDWinCore_DMZetsuOrdered
#define DMZetsuApplyLevels MSBDWinCore_DMZetsuApplyLevels
#define DMZetsuSurface MSBDWinCore_DMZetsuSurface
#define DMZetsuRaise MSBDWinCore_DMZetsuRaise
#define gZetsuFlexFrames (*MSBDWinCore_gZetsuFlexFrames_ref())
#define gSceneFullOrientation (*MSBDWinCore_gSceneFullOrientation_ref())
#define gNextSceneFrameDone (*MSBDWinCore_gNextSceneFrameDone_ref())
#define gA5PicStages (*MSBDWinCore_gA5PicStages_ref())
#define DMZetsuFixScale MSBDWinCore_DMZetsuFixScale
#define DMZetsuMove MSBDWinCore_DMZetsuMove
#define DMZetsuClose MSBDWinCore_DMZetsuClose
#define kZetsuGripLKey (*MSBDWinCore_kZetsuGripLKey_ref())
#define kZetsuGripRKey (*MSBDWinCore_kZetsuGripRKey_ref())
#define gDMDockGen (*MSBDWinCore_gDMDockGen_ref())
#define gDMDockPlaceGen (*MSBDWinCore_gDMDockPlaceGen_ref())
#define DMActiveApp MSBDWinCore_DMActiveApp
#if DEBUG
#define DMNoPasscodeSet MSBDWinCore_DMNoPasscodeSet
#endif
#define DMLockUp MSBDWinCore_DMLockUp
#define gDMTouchWatchArm (*MSBDWinCore_gDMTouchWatchArm_ref())
#define gDMTouchWatchWhy (*MSBDWinCore_gDMTouchWatchWhy_ref())
#define kFitSizeKey (*MSBDWinCore_kFitSizeKey_ref())
#define DMShowMilkyWayVeil MSBDWinCore_DMShowMilkyWayVeil
#define DMAerialWindow MSBDWinCore_DMAerialWindow
#define DMCollectStages MSBDWinCore_DMCollectStages
#define gA5Insets (*MSBDWinCore_gA5Insets_ref())
#define DMA5MacGeometry MSBDWinCore_DMA5MacGeometry
#define DMA5StageFromWindow MSBDWinCore_DMA5StageFromWindow
#define DMA5WindowFromStage MSBDWinCore_DMA5WindowFromStage
#define DMEngineWindowMin MSBDWinCore_DMEngineWindowMin
#define DMSpringBoardDockHeight MSBDWinCore_DMSpringBoardDockHeight
#define DMSMLayoutsNow MSBDWinCore_DMSMLayoutsNow
#define gSMTurnPlaced (*MSBDWinCore_gSMTurnPlaced_ref())
#define DMSMTurnLayouts MSBDWinCore_DMSMTurnLayouts
#define DMSMSpotlightHolds MSBDWinCore_DMSMSpotlightHolds
#define kStageBarHeight (*MSBDWinCore_kStageBarHeight_ref())
#define kStageGripBLKey (*MSBDWinCore_kStageGripBLKey_ref())
#define kStageGripBRKey (*MSBDWinCore_kStageGripBRKey_ref())
#define kStageClosingKey (*MSBDWinCore_kStageClosingKey_ref())
#define kStageGoingFullKey (*MSBDWinCore_kStageGoingFullKey_ref())
#define gFSFitBundle (*MSBDWinCore_gFSFitBundle_ref())
#define gFSFitLeft (*MSBDWinCore_gFSFitLeft_ref())
#define DMFitForgetFullScreenTile MSBDWinCore_DMFitForgetFullScreenTile
#define DMFitForgetFullScreenWayBack MSBDWinCore_DMFitForgetFullScreenWayBack
#define DMFitFullScreenBackFree MSBDWinCore_DMFitFullScreenBackFree
#define DMFitRejoinAfterFullScreen MSBDWinCore_DMFitRejoinAfterFullScreen
#define DMStageInnerView MSBDWinCore_DMStageInnerView
#define kStageIntentKey (*MSBDWinCore_kStageIntentKey_ref())
#define kStageEnteringKey (*MSBDWinCore_kStageEnteringKey_ref())
#define gStageFrameBypass (*MSBDWinCore_gStageFrameBypass_ref())
#define gPreSide (*MSBDWinCore_gPreSide_ref())
#define gPreSideBundle (*MSBDWinCore_gPreSideBundle_ref())
#define gPreSideUntil (*MSBDWinCore_gPreSideUntil_ref())
#define gPreSideFrame (*MSBDWinCore_gPreSideFrame_ref())
#define DMApplyGroupSlots MSBDWinCore_DMApplyGroupSlots
#define DMSideChoiceFrame MSBDWinCore_DMSideChoiceFrame
#define DMApplySideChoice MSBDWinCore_DMApplySideChoice
#define DMStageStillZooming MSBDWinCore_DMStageStillZooming
#define kStageCascadedKey (*MSBDWinCore_kStageCascadedKey_ref())
#define DMInitSwitcherLog MSBDWinCore_DMInitSwitcherLog
#if DEBUG
#define DMCPULoad MSBDWinCore_DMCPULoad
#endif
#if DEBUG
#define DMAvailableRAM MSBDWinCore_DMAvailableRAM
#endif
#define gOverlay (*MSBDWinCore_gOverlay_ref())
#define gOverlayOpenedOverSpotlight (*MSBDWinCore_gOverlayOpenedOverSpotlight_ref())
#define gOverlayOpenedOverCover (*MSBDWinCore_gOverlayOpenedOverCover_ref())
#define DMAXActivateControl MSBDWinCore_DMAXActivateControl
#define gMenuWindow (*MSBDWinCore_gMenuWindow_ref())
#define gMenuRotatorBuiltForOrientation (*MSBDWinCore_gMenuRotatorBuiltForOrientation_ref())
#define gMenuBuiltForScreen (*MSBDWinCore_gMenuBuiltForScreen_ref())
#define kOverlayEscapeKey (*MSBDWinCore_kOverlayEscapeKey_ref())
#define DMOverlayEscape MSBDWinCore_DMOverlayEscape
#define gLastConfidentLandscapeOrientation (*MSBDWinCore_gLastConfidentLandscapeOrientation_ref())
#define DMLandscapeSide MSBDWinCore_DMLandscapeSide
#define DMRealInterfaceOrientation MSBDWinCore_DMRealInterfaceOrientation
#define DMMenuHost MSBDWinCore_DMMenuHost
#define DMRemoveOverlayNow MSBDWinCore_DMRemoveOverlayNow
#define DMCloseOverlay MSBDWinCore_DMCloseOverlay
#define DMSystemInterfaceStyle MSBDWinCore_DMSystemInterfaceStyle
#define DMMakeOverlay MSBDWinCore_DMMakeOverlay
#define DMProxyForBundle MSBDWinCore_DMProxyForBundle
#define DMCloseThen MSBDWinCore_DMCloseThen
#define DMTitleTapWithMenuOpen MSBDWinCore_DMTitleTapWithMenuOpen
#define gWindowLaunchUntil (*MSBDWinCore_gWindowLaunchUntil_ref())
#define DMWindowedLaunchEligible MSBDWinCore_DMWindowedLaunchEligible
#define DMWindowedLaunch MSBDWinCore_DMWindowedLaunch
#define DMPresentMenu MSBDWinCore_DMPresentMenu
#define DMDesktopPointerTouch MSBDWinCore_DMDesktopPointerTouch
#define DMDesktopAreaChanged MSBDWinCore_DMDesktopAreaChanged
#define DMOpenNativeWindowMenu MSBDWinCore_DMOpenNativeWindowMenu
#define DMMinimizeActiveApp MSBDWinCore_DMMinimizeActiveApp
#define DMDotsApply MSBDWinCore_DMDotsApply
#define kA5GripBLKey (*MSBDWinCore_kA5GripBLKey_ref())
#define kA5GripBRKey (*MSBDWinCore_kA5GripBRKey_ref())
#define DMA5PicCompletion MSBDWinCore_DMA5PicCompletion
#define kA5EntranceTargetKey (*MSBDWinCore_kA5EntranceTargetKey_ref())
#define DMA5HoldStageAt MSBDWinCore_DMA5HoldStageAt
#define DMA5NoteProvisionalPlace MSBDWinCore_DMA5NoteProvisionalPlace
#define DMA5DragAllowedAt MSBDWinCore_DMA5DragAllowedAt
#define DMAerialStageLocked MSBDWinCore_DMAerialStageLocked
#define DMAerial30NoteDown MSBDWinCore_DMAerial30NoteDown
#define DMA5SyncHostMaskBy MSBDWinCore_DMA5SyncHostMaskBy
#define kA5BornKey (*MSBDWinCore_kA5BornKey_ref())
#define DMCoverSheetShown MSBDWinCore_DMCoverSheetShown
#define DMAutoHideLayout MSBDWinCore_DMAutoHideLayout
#define DMMenuBarHeight MSBDWinCore_DMMenuBarHeight
#define DMMenuBarKnownHeight MSBDWinCore_DMMenuBarKnownHeight
#define DMBarSizeAerialWindowSettings MSBDWinCore_DMBarSizeAerialWindowSettings
#define DMRefitTopWanted MSBDWinCore_DMRefitTopWanted
#define DMRefitTopDone MSBDWinCore_DMRefitTopDone
#define DMTopLimit MSBDWinCore_DMTopLimit
#define DMAutoHideTitleShiftOf MSBDWinCore_DMAutoHideTitleShiftOf
#define DMAutoHideShiftOf MSBDWinCore_DMAutoHideShiftOf
#define DMAutoHideNoteFrame MSBDWinCore_DMAutoHideNoteFrame
#define DMSMMinimizedSet MSBDWinCore_DMSMMinimizedSet
#define DMSMWindowAction MSBDWinCore_DMSMWindowAction
#define DMSMIdentityOfScreen MSBDWinCore_DMSMIdentityOfScreen
#define DMSMIsMainIdentity MSBDWinCore_DMSMIsMainIdentity
#define DMSMForceQuitWindows MSBDWinCore_DMSMForceQuitWindows
#define DMSMRedLight MSBDWinCore_DMSMRedLight
#define DMSMStageOf MSBDWinCore_DMSMStageOf
#define DMSMShownMainStage MSBDWinCore_DMSMShownMainStage
#define DMSMItemKey MSBDWinCore_DMSMItemKey
#define DMSMCardKey MSBDWinCore_DMSMCardKey
#define DMSMItemFor MSBDWinCore_DMSMItemFor
#define DMSMFitHiddenStages MSBDWinCore_DMSMFitHiddenStages
#define DMSMRequestWindow MSBDWinCore_DMSMRequestWindow
#define DMSMAttrsFullScreen MSBDWinCore_DMSMAttrsFullScreen
#define DMSMFullScreenBundle MSBDWinCore_DMSMFullScreenBundle
#define DMSMFrontIsFullScreen MSBDWinCore_DMSMFrontIsFullScreen
#define DMSMWindowsBehindFullScreen MSBDWinCore_DMSMWindowsBehindFullScreen
#define DMSMWindowsForward MSBDWinCore_DMSMWindowsForward
#define DMSMRequestStageOrderAs MSBDWinCore_DMSMRequestStageOrderAs
#define DMSMToggleZoom MSBDWinCore_DMSMToggleZoom
#define DMSMSetWindowGeometry MSBDWinCore_DMSMSetWindowGeometry
#define DMSMCardBundle MSBDWinCore_DMSMCardBundle
#define DMSMBringToFront MSBDWinCore_DMSMBringToFront
#define gSMBars (*MSBDWinCore_gSMBars_ref())
#define DMSwitcherEnvOfView MSBDWinCore_DMSwitcherEnvOfView
#define DMSMCardInSwitcher MSBDWinCore_DMSMCardInSwitcher
#define DMSMCardGoesHome MSBDWinCore_DMSMCardGoesHome
#define gSMCards (*MSBDWinCore_gSMCards_ref())
#define DMSMCardFor MSBDWinCore_DMSMCardFor
#define DMSMWindowKeysOn MSBDWinCore_DMSMWindowKeysOn
#define DMSMWindowKeys MSBDWinCore_DMSMWindowKeys
#define DMSMCardOfView MSBDWinCore_DMSMCardOfView
#define DMSMPageViewOf MSBDWinCore_DMSMPageViewOf
#define DMSMWorkingStage MSBDWinCore_DMSMWorkingStage
#define DMSMSlotNameForFrameIn MSBDWinCore_DMSMSlotNameForFrameIn
#define DMSMOpenWindowFrames MSBDWinCore_DMSMOpenWindowFrames
#define DMSMUsableAreaForStage MSBDWinCore_DMSMUsableAreaForStage
#define DMSMUsableAreaForIdentity MSBDWinCore_DMSMUsableAreaForIdentity
#define DMSMMinWindowWidth MSBDWinCore_DMSMMinWindowWidth
#define DMSMLayoutFrameIn MSBDWinCore_DMSMLayoutFrameIn
#define DMSMApplyLayouts MSBDWinCore_DMSMApplyLayouts
#define DMSMApplyLayoutsIn MSBDWinCore_DMSMApplyLayoutsIn
#define DMSMApplyPlacesIn MSBDWinCore_DMSMApplyPlacesIn
#define DMSMApplyPlacesMarkedIn MSBDWinCore_DMSMApplyPlacesMarkedIn
#define DMSMAppSizeForgetPlace MSBDWinCore_DMSMAppSizeForgetPlace
#define DMSMWorkspaceBusy MSBDWinCore_DMSMWorkspaceBusy
#define DMSMFitTick MSBDWinCore_DMSMFitTick
#define kSMGripLKey (*MSBDWinCore_kSMGripLKey_ref())
#define kSMGripRKey (*MSBDWinCore_kSMGripRKey_ref())
#define DMSMPlaceGrips MSBDWinCore_DMSMPlaceGrips
#define DMSMChromeOnTop MSBDWinCore_DMSMChromeOnTop
#define DMSMStripPresentationEnd MSBDWinCore_DMSMStripPresentationEnd
#define DMSMStripHoldsBack MSBDWinCore_DMSMStripHoldsBack
#define kSMGrabberAppleAlphaKey (*MSBDWinCore_kSMGrabberAppleAlphaKey_ref())
#define DMSMGrabberAlphaOurs MSBDWinCore_DMSMGrabberAlphaOurs
#define DMSMDeskOutsideTouch MSBDWinCore_DMSMDeskOutsideTouch
#define DMSMSwipeHookInstall MSBDWinCore_DMSMSwipeHookInstall
#define DMSMAfterTVEmptyHolds MSBDWinCore_DMSMAfterTVEmptyHolds
#define DMSMHookBottomInsets17 MSBDWinCore_DMSMHookBottomInsets17
#define DMSnapForgetSMFront MSBDWinCore_DMSnapForgetSMFront
extern void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);
void DMZetsuSwitcherCheck(BOOL appearing);
BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);
BOOL DMA5ReopenKeepsFrame(NSString *bundleID);
void DMSMRefreshBars(void);
NSString *DMSMFrontWindowKey(void);
NSString *DMSMFrontWindowBundle(void);
static inline UIWindow *DMNativeLayer(void) { return MSBDNativeEnsureLayer(); }
static inline void DMNativeUpdateRotation(void) { MSBDNativeUpdateRotationNow(); }
static inline CGFloat DMNativeFrontLevel(void) { return MSBDNativeFrontLevel(); }
static inline DMNativeWindow *DMNativeActiveApp(void) { return MSBDNativeActiveApp(); }
static inline BOOL DMNativeAnyActive(void) { return MSBDNativeAnyActive(); }
static inline NSString *DMNativeLightsToken(void) { return MSBDNativeLightsToken(); }
static inline void DMNativeStepBack(NSString *why) { MSBDNativeStepBack(why); }
static inline CGRect DMNativeDesktop(void) { return MSBDNativeDesktop(); }
static inline void DMNativeLayoutForDesktop(BOOL log) { MSBDNativeLayoutForDesktop(log); }
static inline NSSet<NSString *> *DMFinderHiddenApps(void) { return MSBDFinderHiddenApps(); }
static inline NSString *DMSMExpect(const char *ret, ...) {
    char stack[256];
    size_t n = 0;
    va_list ap;
    va_start(ap, ret);
    const char *part = ret;
    for (int step = 0; ; step++) {
        if (part) {
            for (const char *p = part; *p; p++) {
                char ch = *p;
                if (ch >= '0' && ch <= '9') continue;
                if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
                if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
                if (ch == '{' || ch == '(') {
                    if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                    stack[n++] = ch;
                    const char *q = p + 1;
                    while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
                    if (*q == '=') p = q;
                    continue;
                }
                if (ch == '?' && n > 0 && stack[n - 1] == '@') continue;
                if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                stack[n++] = ch;
            }
        }
        if (step == 0) {
            if (n + 2 >= sizeof(stack)) { va_end(ap); goto slow; }
            stack[n++] = '@'; stack[n++] = ':';
        }
        part = va_arg(ap, const char *);
        if (!part) break;
    }
    va_end(ap);
    return (__bridge_transfer NSString *)CFStringCreateWithBytes(kCFAllocatorDefault, (const UInt8 *)stack, (CFIndex)n, kCFStringEncodingASCII, false);
slow:;
    NSMutableString *s = [NSMutableString stringWithString:DMSMNormEncoding(ret) ?: @""];
    [s appendString:@"@:"];
    va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendString:DMSMNormEncoding(a) ?: @""];
    va_end(ap);
    return s;
}
#endif
