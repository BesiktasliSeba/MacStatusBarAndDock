// MSBDMenuBarInternal.h -- what the menu bar module's own files share (1.8.9.8: MSBDMenuBar.x split into unit files, moves only).
// Imported by MSBDMenuBar.x and its unit files only, after the same prelude: types, macros and Objective-C interfaces two files use,
// literal constants (each file folds them, as before), and the hidden (MSBD_MENU_BAR_SHARED) functions and variables one file defines for another.
#pragma once
#ifndef MSBD_MENU_BAR_TU
#error "MSBDMenuBarInternal.h is the menu bar module's own (MSBDMenuBar.x and its unit files)"
#endif
// MSBD_MENU_BAR_SHARED: what was `static` in MSBDMenuBar.x and is now used by two of the module's files -- one definition, hidden
// (MSBD_INTERNAL: not exported, nm -gU as before). tools/m04view.py reads it back as `static` for the source checks.
#define MSBD_MENU_BAR_SHARED MSBD_INTERNAL
// ---- moved here from MSBDMenuBar.x unchanged: types, macros, interfaces and literal constants two files use ----
typedef NS_ENUM(int, DMBackgroundMode) { DMBackgroundAuto = 0, DMBackgroundOn = 1, DMBackgroundOff = 2 };
static const CGFloat kAppGap = 12.0;         // logo -> app name
static const CGFloat kLeftGroupGap = 14.0;   // last menu title -> any other leading items
static const CGFloat kTitleGap = 16.0;       // between menu titles (app name / Edit)
static const CGFloat kTitleDrop = 1.0;       // menu titles sit this much lower than the clock's centre line
static const CGFloat kClockGap = 10.0;       // date <-> time
static const CGFloat kClockIconsGap = 14.0;  // spotlight icon <-> the icons to its left
static const CGFloat kSpotClockGap = 12.0;   // clock <-> spotlight icon
static const CGFloat kSpotHitSlop = 10.0;    // extra clickable width each side of the spotlight icon
static const CGFloat kLogoHitSlop = 12.0;  // extra clickable width on each side of the logo
#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kLightCell = 20.0;     // width of one traffic-light touch target (the dot itself is 12 pt)
#endif
static const CGFloat kLightsDrop = 0.85;    // dots sit this much below the clock text centre, so they line up with the logo and the titles
#ifndef MSBD_DMAXBUTTON_DECLARED
@interface DMAXButton : UIButton
@property (nonatomic, copy) NSString *(^axLabel)(void);
@property (nonatomic, copy) NSString *(^axValue)(void);
@end
#endif
#ifndef MSBD_DMROW_DECLARED
@interface DMRow : UIControl
@property (nonatomic, copy) NSString *hint;                 // shortcut shown on the right, like macOS
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, copy) dispatch_block_t handler;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIView *highlightView;
@property (nonatomic, assign) BOOL hovering;
@property (nonatomic, assign) BOOL checked;                 // a tick in the left margin, like a macOS menu item that is switched on
@property (nonatomic, strong) UIImageView *tickView;
@property (nonatomic, assign) BOOL getBadge;                 // the hint drawn as an App Store-style GET capsule (an app that is not installed)
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler;
@end
#endif
#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kMenuWindowLevel = 1040.0;
#endif
#define kTitleMinShown 30.0   // (the least room a title is shown in; the app's own menus leave at least this to Go, Window and Audio: AppMenus.h)
@interface SBControlCenterController : NSObject
- (UIGestureRecognizer *)statusBarPullGestureRecognizer;
@end
@interface _SBTopAffordanceView : UIView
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
// ---- functions and variables one file defines for another (MSBD_MENU_BAR_SHARED) ----
extern MSBD_MENU_BAR_SHARED int gDMBarSize;
extern MSBD_MENU_BAR_SHARED BOOL gDMBarHooksIn;
MSBD_MENU_BAR_SHARED int DMBarCopySize(UIView *fg);
MSBD_MENU_BAR_SHARED CGFloat DMBarItemScale(UIView *fg);
MSBD_MENU_BAR_SHARED CGFloat DMBarCopyHeight(UIView *fg);
MSBD_MENU_BAR_SHARED int DMMenuSize(void);
MSBD_MENU_BAR_SHARED CGFloat DMMenuRowH(void);
MSBD_MENU_BAR_SHARED CGFloat DMTVBarHeight(void);
MSBD_MENU_BAR_SHARED CGFloat DMMenuTextPt(void);
extern MSBD_MENU_BAR_SHARED int gBgMode;
extern MSBD_MENU_BAR_SHARED UIColor *gBgColor;
extern MSBD_MENU_BAR_SHARED CGFloat gBgOpacity;
extern MSBD_MENU_BAR_SHARED BOOL gBgColorLight;
extern MSBD_MENU_BAR_SHARED BOOL gBgTextDark;
extern MSBD_MENU_BAR_SHARED double gBgRGB[3];
extern MSBD_MENU_BAR_SHARED NSHashTable *gCopies;
extern MSBD_MENU_BAR_SHARED NSHashTable *gAllBarCopies;
MSBD_MENU_BAR_SHARED UIViewController *DMContextMenuVCInWindow(UIWindow *w);
extern MSBD_MENU_BAR_SHARED const char *const kDMSBNames[9][2];
MSBD_MENU_BAR_SHARED BOOL DMSBUseSTUI(void);
MSBD_MENU_BAR_SHARED Class DMSBClass(const char *uikitName);
MSBD_MENU_BAR_SHARED NSString *DMSBName(const char *uikitName);
MSBD_MENU_BAR_SHARED BOOL DMSBIs(NSString *name, const char *uikitName);
extern MSBD_MENU_BAR_SHARED unsigned gSBItemHooks;
MSBD_MENU_BAR_SHARED BOOL DMSBIsBarWindowName(NSString *name);
extern MSBD_MENU_BAR_SHARED UIView *gOverlay;
extern MSBD_MENU_BAR_SHARED UIView *gPill;
MSBD_MENU_BAR_SHARED void DMAXMenuPanel(UIView *panel, NSString *title);
extern MSBD_MENU_BAR_SHARED UIWindow *gMenuWindow;
MSBD_MENU_BAR_SHARED long DMRealInterfaceOrientation(void);
MSBD_MENU_BAR_SHARED CGFloat DMMenuOriginX(UIView *fg, UIView *host, CGRect anchor, CGFloat w);
MSBD_MENU_BAR_SHARED CGRect DMConvertToHost(UIView *view, CGRect rect, UIView *host);
MSBD_MENU_BAR_SHARED void DMLogMenuGeometry(NSString *what, UIView *fg, UIButton *btn, UIView *host, UIView *panel);
MSBD_MENU_BAR_SHARED UIView *DMHostFor(UIView *fg);
MSBD_MENU_BAR_SHARED void DMCloseOverlay(void);
MSBD_MENU_BAR_SHARED UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu);
MSBD_MENU_BAR_SHARED UIView *DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor);
MSBD_MENU_BAR_SHARED id DMProxyForBundle(NSString *bundleID);
MSBD_MENU_BAR_SHARED void DMOpenSpotlight(void);
MSBD_MENU_BAR_SHARED dispatch_block_t DMCloseThen(dispatch_block_t action);
MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpen(UIButton *btn);
MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpenKeep(UIButton *btn, UIView **keptOut);
MSBD_MENU_BAR_SHARED BOOL DMMenuSwitchKeptStill(UIView *kept, UIButton *btn);
MSBD_MENU_BAR_SHARED void DMMenuSwitchBegin(void);
MSBD_MENU_BAR_SHARED void DMMenuSwitchEnd(void);
MSBD_MENU_BAR_SHARED void DMMenuSwitchEndPending(void);
MSBD_MENU_BAR_SHARED void DMOpenMenu(UIButton *btn);
extern MSBD_MENU_BAR_SHARED BOOL gAMOn;
MSBD_MENU_BAR_SHARED void DMAMFrontSeenOn(SBApplication *app, int display);
extern MSBD_MENU_BAR_SHARED const void *kAMTitleButtonsKey;
MSBD_MENU_BAR_SHARED __attribute__((noinline)) NSArray<NSString *> *DMAMTitlesToLay(UIView *fg, NSString *bundle);
MSBD_MENU_BAR_SHARED __attribute__((noinline)) void DMAMTitleTouchEnded(void);
MSBD_MENU_BAR_SHARED void DMAMOverlayGone(void);
extern MSBD_MENU_BAR_SHARED const void *kAMShownKey;
MSBD_MENU_BAR_SHARED void DMAMHideSlots(UIView *fg, NSUInteger from);
MSBD_MENU_BAR_SHARED NSInteger DMAMSlotOf(UIButton *b);
MSBD_MENU_BAR_SHARED void DMOpenAppOwnMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED CGFloat DMAMTitleWidth(NSString *text, UIFont *baseFont);
MSBD_MENU_BAR_SHARED void DMOpenFinderFileMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMOpenFinderViewMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED NSString *DMNativeActiveAppName(void);
MSBD_MENU_BAR_SHARED void DMOpenEditMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMOpenGoMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMOpenSSHMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED UIImage *DMVPNGlyph(CGFloat textSize);
MSBD_MENU_BAR_SHARED void DMOpenVPNMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMOpenAppMenu(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);
MSBD_MENU_BAR_SHARED void DMSBDiagStep(NSString *step);
MSBD_MENU_BAR_SHARED UIView *DMLeadingContainer(UIView *fg);
MSBD_MENU_BAR_SHARED UIView *DMFirstStringView(UIView *container);
MSBD_MENU_BAR_SHARED BOOL DMLooksLikeTime(NSString *t);
MSBD_MENU_BAR_SHARED UIView *DMDateStringView(UIView *container);
extern MSBD_MENU_BAR_SHARED MSBDNotch gDMNotchNow;
MSBD_MENU_BAR_SHARED CGFloat DMLayoutTitle(UIView *fg, BOOL rtl, const void *labelKey, const void *buttonKey, const void *pillKey, NSString *text, UIFontWeight weight, UIFont *baseFont, CGFloat centreY, CGFloat x, CGFloat maxRight, void (^onTap)(UIButton *));
MSBD_MENU_BAR_SHARED BOOL DMAMNotchRoom(CGFloat x, const double *lead, int nLead, UIFont *timeFont, CGFloat gap, CGFloat titleMaxRight);
MSBD_MENU_BAR_SHARED MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k);
MSBD_MENU_BAR_SHARED BOOL DMLogoInkAt100(CGRect *ink);
MSBD_MENU_BAR_SHARED UIView *DMTrailingContainer(UIView *fg);
MSBD_MENU_BAR_SHARED BOOL DMStatusIconShown(UIView *v, Protocol *item);
MSBD_MENU_BAR_SHARED UIColor *DMBarItemColor(UIView *fg, UIView *timeLabel);
MSBD_MENU_BAR_SHARED void DMBarDarkText(UIView *fg, BOOL dark);
MSBD_MENU_BAR_SHARED void DMApplyBarItemColor(UIView *fg, UIColor *c, BOOL background);
MSBD_MENU_BAR_SHARED NSString *DMTimeString(void);
MSBD_MENU_BAR_SHARED UIFont *DMTabularFont(UIFont *base);
extern MSBD_MENU_BAR_SHARED BOOL gApplyingClockTransform;
MSBD_MENU_BAR_SHARED void DMShiftLabel(UIView *fg, UIView *label, CGFloat targetLeft);
MSBD_MENU_BAR_SHARED BOOL DMLabelShown(UIView *v);
MSBD_MENU_BAR_SHARED BOOL DMIsDateLabel(UIView *v);
extern MSBD_MENU_BAR_SHARED const void *kTimeSlotFontKey;
extern MSBD_MENU_BAR_SHARED const void *kTimeSlotKey;
extern MSBD_MENU_BAR_SHARED const void *kTimeProxyKey;
MSBD_MENU_BAR_SHARED void DMShowTimeProxy(UIView *fg, BOOL show);
MSBD_MENU_BAR_SHARED CGRect DMImageInkRect(UIImage *img);
MSBD_MENU_BAR_SHARED BOOL DMLayoutWithoutClock(UIView *fg);
extern MSBD_MENU_BAR_SHARED int gDMBarLayoutDepth;
extern MSBD_MENU_BAR_SHARED __unsafe_unretained UIView *gDMBarLayingOut;
extern MSBD_MENU_BAR_SHARED const void *kBarClosedUpKey;
extern MSBD_MENU_BAR_SHARED const void *kTitlesOffKey;
MSBD_MENU_BAR_SHARED void DMAttachIfFilled(UIView *fg, const char *why);
MSBD_MENU_BAR_SHARED BOOL DMIsTimeLabel(UIView *v);
extern MSBD_MENU_BAR_SHARED const void *kBarLookLockedKey;
MSBD_MENU_BAR_SHARED NSSet<NSValue *> *DMBarShownItems(UIView *fg);
MSBD_MENU_BAR_SHARED void DMBarFadeBack(UIView *fg, NSSet<NSValue *> *shownBefore, UIView *timeLabel, BOOL clockBack);
extern MSBD_MENU_BAR_SHARED BOOL gDMHoldOwnAlpha;
MSBD_MENU_BAR_SHARED void DMHoldStatusBarCopy(UIView *fg);
extern MSBD_MENU_BAR_SHARED const void *kItemsAskKey;
MSBD_MENU_BAR_SHARED void DMBarItemsAskAgain(UIView *fg);
MSBD_MENU_BAR_SHARED void DMReleaseStatusBarCopy(UIView *fg);
MSBD_MENU_BAR_SHARED __attribute__((noinline)) BOOL DMStripReveal(UIView *fg, NSString *title);
MSBD_MENU_BAR_SHARED BOOL DMBarCopyIsCCDuplicate(UIView *fg);
MSBD_MENU_BAR_SHARED UIView *DMBarControlAtScreenPoint(CGPoint p);
MSBD_MENU_BAR_SHARED CGFloat DMEffectiveAlpha(UIView *v);
MSBD_MENU_BAR_SHARED void DMStartClockBalanceIfNeeded(void);
MSBD_MENU_BAR_SHARED BOOL DMSSHSessionActive(void);
MSBD_MENU_BAR_SHARED BOOL DMDotsOurs(UIView *v);
MSBD_MENU_BAR_SHARED void DMDotsNotchWatch(void);
MSBD_MENU_BAR_SHARED BOOL DMAutoHideLayout(void);
extern MSBD_MENU_BAR_SHARED CGFloat gDMMenuBarH;
extern MSBD_MENU_BAR_SHARED CGFloat gDMMenuBarStockH;
extern MSBD_MENU_BAR_SHARED __thread int gDMBarStockDepth;
extern MSBD_MENU_BAR_SHARED __thread int gDMBarAskExternal;
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarHeight(void);
MSBD_MENU_BAR_SHARED CGFloat DMMenuBarKnownHeight(void);
MSBD_MENU_BAR_SHARED NSString *DMTVBarDisplayKey(void);
MSBD_MENU_BAR_SHARED int DMTVBarSizeNow(void);
extern MSBD_MENU_BAR_SHARED BOOL gSBHidden;
extern MSBD_MENU_BAR_SHARED MSBDBarAHState gDMTVBarAH;
extern MSBD_MENU_BAR_SHARED NSString *gDMTVBarAHKey;
extern MSBD_MENU_BAR_SHARED BOOL gDMTVStripIn;
MSBD_MENU_BAR_SHARED BOOL DMAutoHidePointerOnTV(void);
extern MSBD_MENU_BAR_SHARED BOOL gSBPointerInBar;
extern MSBD_MENU_BAR_SHARED CFTimeInterval gSBLastExit;
extern MSBD_MENU_BAR_SHARED CFTimeInterval gSBRevealedAt;
extern MSBD_MENU_BAR_SHARED CFTimeInterval gSBTurnAt;
extern MSBD_MENU_BAR_SHARED const void *kSBHoverKey;
extern MSBD_MENU_BAR_SHARED const void *kSBShiftFrameKey;
extern MSBD_MENU_BAR_SHARED const void *kSBShiftKey;
extern MSBD_MENU_BAR_SHARED const void *kSBShiftTyKey;
MSBD_MENU_BAR_SHARED NSArray<UIView *> *DMStatusBarsToMoveOn(int which);
MSBD_MENU_BAR_SHARED NSArray<UIView *> *DMStatusBarsToMove(void);
MSBD_MENU_BAR_SHARED void DMStatusBarApplyOffset(UIView *b, CGFloat dy, BOOL animated);
extern MSBD_MENU_BAR_SHARED const void *kSBBakeKey;
MSBD_MENU_BAR_SHARED void DMAutoHideDropBakeRecognizer(UIView *st);
MSBD_MENU_BAR_SHARED void DMAutoHideUnshift(UIView *st);
MSBD_MENU_BAR_SHARED BOOL DMAutoHidePressHolds(void);
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideTitleShiftOf(UIView *stage);
MSBD_MENU_BAR_SHARED void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated);
MSBD_MENU_BAR_SHARED BOOL DMEdgeStripAtScreenPoint(CGPoint p);
MSBD_MENU_BAR_SHARED void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar);
MSBD_MENU_BAR_SHARED void DMAutoHideBeforeRetile(void);
MSBD_MENU_BAR_SHARED CGFloat DMAutoHideShiftOf(UIView *stage);
extern MSBD_MENU_BAR_SHARED const void *kSBRetopKey;
extern MSBD_MENU_BAR_SHARED const void *kSBWasTopKey;
extern MSBD_MENU_BAR_SHARED NSMutableDictionary<NSString *, NSNumber *> *gSMRetopTries;
extern MSBD_MENU_BAR_SHARED NSHashTable *gHiddenBarProviders;
MSBD_MENU_BAR_SHARED BOOL DMBarProviderIsFor(id p, NSString *bundle);
MSBD_MENU_BAR_SHARED void DMSyncDockMenuBarState(void);
MSBD_MENU_BAR_SHARED void DMBarOverHidingApply(void);
MSBD_MENU_BAR_SHARED void DMBarNoteOrigHidden(id provider, BOOL hidden);
MSBD_MENU_BAR_SHARED BOOL DMBarAppHidesBar(NSString *bundle);
MSBD_MENU_BAR_SHARED BOOL DMBarRevealWants(NSString *front);
MSBD_MENU_BAR_SHARED void DMBarRevealTick(NSString *front);
extern MSBD_MENU_BAR_SHARED const void *kPill16KBIconKey;
extern MSBD_MENU_BAR_SHARED const void *kPill16KBButtonKey;
extern MSBD_MENU_BAR_SHARED const void *kPill16MicIconKey;
extern MSBD_MENU_BAR_SHARED const void *kPill16MicButtonKey;
extern MSBD_MENU_BAR_SHARED BOOL gPill16Active;
extern MSBD_MENU_BAR_SHARED BOOL gPill16HasMic;
extern MSBD_MENU_BAR_SHARED BOOL gPill16Dictating;
extern MSBD_MENU_BAR_SHARED int gPill16Pid;
extern MSBD_MENU_BAR_SHARED uint32_t gPill16SceneHash;
MSBD_MENU_BAR_SHARED void DMPill16OpenMenuFromButton(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMPill16TapMicFromButton(UIButton *btn);
MSBD_MENU_BAR_SHARED void DMPill16ApplyPref(BOOL on);
MSBD_MENU_BAR_SHARED void DMPill16Publish(void);
