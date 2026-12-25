// MSBDMacSwitcherCore.h -- the core's types, macros and functions that the Mac Switcher module (MSBDMacSwitcher.m) uses.
// In the module, each core function or static variable is reached through a hidden trampoline defined at the end of StatusBar.x
// (MSBDMacSwitcherCoreImpl.h); the macros below keep the moved code's names. Types and macros are copies of the core's, made in its order.
// (behaviour-preserving move from the 1.8.9.5.1 + Wave 0 + M15 sources, Wave 1 M13)
#pragma once
#include "../common/CrossPartAPI.h"

#ifdef MSBD_MSW_MODULE_TU
#if !defined(MSBD_HIDCLIENTREF2_DEFINED)
typedef void *HIDClientRef2;
#endif
#ifndef MSBD_DMLIGHTGROUP_DECLARED   // (87: MSBDCoreInternal.h declares it for every module since Wave 1 M05)
@interface DMLightGroup : NSObject
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) NSArray<UIView *> *dots;
@property (nonatomic, copy) NSString *(^bundle)(void);   // nil: always active
@property (nonatomic) BOOL lit;
- (void)apply;
- (void)down;
- (void)up;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
#endif
#if !(DEBUG)
#define DMCtorSkip(step) 0
#endif
#if !defined(MSBD_WINDOW_KEYS_RULE_H)
#define kMSBDModControl (1ULL << 18)
#endif
#if !defined(MSBD_CUSTOM_SHORTCUTS_RULE_H)
#define kMSBDCSMaxRules 64               // (KeyPilot's KPMaximumRuleCount)
#endif
#if !defined(MSBD_CUSTOM_SHORTCUTS_RULE_H)
enum { kMSBDCSHIDA = 0x04, kMSBDCSHIDZ = 0x1D, kMSBDCSHID1 = 0x1E, kMSBDCSHID0 = 0x27, kMSBDCSHIDReturn = 0x28, kMSBDCSHIDEscape = 0x29,
       kMSBDCSHIDDelete = 0x2A, kMSBDCSHIDTab = 0x2B, kMSBDCSHIDSpace = 0x2C, kMSBDCSHIDRight = 0x4F, kMSBDCSHIDLeft = 0x50, kMSBDCSHIDDown = 0x51,
       kMSBDCSHIDUp = 0x52 };
#endif
#if !defined(MSBD_KEYBOARD_CHORDS_H)
#define kMSBDKCYoursMax (2 * kMSBDCSMaxRules)
#endif
#if !defined(MSBD_KEYBOARD_CHORDS_H)
typedef struct {
    unsigned n;
    long usage[kMSBDKCYoursMax];
    unsigned long long mods[kMSBDKCYoursMax];
    bool keyPilot[kMSBDKCYoursMax];
    char key[kMSBDKCYoursMax][8];   // (what the key types, UTF-8: Window Tiling's F, C and R by the layout's letter)
} MSBDKCYoursSet;
#endif
#if !defined(MSBD_WINDOW_SNAP_H)
enum { MSBDSnapLeft = 1, MSBDSnapRight = 2, MSBDSnapTop = 4, MSBDSnapBottom = 8, MSBDSnapMove = 15 };
#endif
#if !defined(MSBD_DOCK_SIDE_H)
enum { MSBDDockBottom = 0, MSBDDockLeft = 1, MSBDDockRight = 2 };
#endif
#if !defined(MSBD_DOCK_SIDE_H)
enum { MSBDDockKeepMove = 0, MSBDDockKeepLeft = 1, MSBDDockKeepRight = 2, MSBDDockKeepBottom = 8 };
#endif
@interface AXWindowView : UIView
- (NSString *)bundleIdentifier;
- (void)closeButtonAction:(id)sender;
- (void)updateLayers;
@end
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;
@interface UIWindow (DMPrivateEarly)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end
#ifndef MSBD_DMROW_DECLARED   // (87: MSBDCoreInternal.h declares it for every module since Wave 1 M05)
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
#ifndef SCENE_LAYER_KIND_DEFINED
#define SCENE_LAYER_KIND_DEFINED 1
typedef struct {
    const char *cls;   // (the window class, made once: a UIWindow subclass)
    IMP hitTest;       // (-hitTest:withEvent:, "@@:{CGPoint=dd}@": what of the window takes events; nil there passes them through)
    IMP axEscape;      // (-accessibilityPerformEscape, "B@:", or NULL)
    const char *tag;   // (its log lines: "[<tag>] ...")
} DMSceneLayerKind;
#endif
#if !defined(MSBD_DMTOUCHPHASE_DEFINED)
typedef enum { DMTouchDown, DMTouchMove, DMTouchUp, DMTouchWarm } DMTouchPhase;
#endif
#if !defined(MSBD_FINDER_SORT_H)
typedef struct { int key, ascending; } MSBDSortChoice;
#endif
@interface DMFinderItem : NSObject
@property (nonatomic, copy) NSString *path, *name, *display, *kind;
@property (nonatomic, copy) NSString *app;   // an app's container folder (Applications): the .app inside -- shown and opened as that app
@property (nonatomic, copy) NSString *appFolder;   // On My iPad: the app (bundle id) whose shared Documents folder this is, named and drawn as Files does
@property (nonatomic) BOOL dir, locked, package, alias;   // alias: a symbolic link (shown with a Mac alias arrow; a link to a folder opens it)
@property (nonatomic) BOOL cloud;            // an iCloud Drive file that is not downloaded: only its placeholder (.name.icloud) is here
@property (nonatomic, copy) NSString *stub;  // (that placeholder's path; `path` is where the file will be once downloaded)
@property (nonatomic) unsigned long long size;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, strong) NSDate *created, *added;   // (Date Created, Date Added: for Sort By; nil where the volume doesn't keep them)
@property (nonatomic) NSInteger order, nameRank;          // (its place as the folder lists it -- Sort By None -- and by name, DMFinderList)
@end
@protocol DMQuickLookBrowser <NSObject>
- (NSString *)dm_previewStep:(int)move;            // (the selection moved by an arrow or a swipe, MSBD_STEP_*: the item now selected, nil if it stayed)
- (void)dm_previewSelect:(NSString *)path;         // (Quick Look's own viewer paged to this item: the selection follows)
- (NSArray<NSString *> *)dm_previewPaths;          // (the items shown, in their order)
@optional
- (void)dm_previewClosed;                          // (closed by a key, and the browser is no window to activate: the desktop, which takes the keys back)
@end
@interface DMFinderWindow : DMNativeWindow <UITableViewDataSource, UITableViewDelegate, UICollectionViewDataSource, UICollectionViewDelegate,
                                             UIContextMenuInteractionDelegate, UISearchBarDelegate, UIGestureRecognizerDelegate, UITextFieldDelegate, DMQuickLookBrowser>
@property (nonatomic, copy) NSString *path;
- (void)go:(NSString *)path;
- (void)goBack; - (void)goForward; - (void)goUp;
- (void)emptyTrash;
- (DMFinderItem *)dm_selectedItem;
- (NSArray<DMFinderItem *> *)dm_selectedItems;              // the selection (every selected item, in the folder's order)
- (void)dm_goToFolder;                                      // (Go > Go to Folder…, Shift-Command-G)
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths;   // (these items become the selection once the folder shows them)
- (void)dm_renameWhenListed:(NSString *)path;                     // (... and this one's name is edited in place then)
- (void)dm_newFolder; - (void)dm_openSelected; - (void)dm_quickLookSelected; - (void)dm_infoSelected;
- (void)open:(DMFinderItem *)it; - (void)getInfo:(DMFinderItem *)it; - (void)newFolder; - (void)dm_newTextFile;   // (one item; New Folder in this window's folder)
- (void)dm_renameSelected; - (void)dm_duplicateSelected; - (void)dm_trashSelected;
- (void)dm_setIcons:(BOOL)icons; - (BOOL)dm_showsHidden; - (void)dm_toggleHidden;
- (MSBDSortChoice)dm_sort;                                  // (how this folder is sorted: common/FinderSort.h)
- (void)dm_sortBy:(int)key;                                 // (View > Sort By: MSBD_SORT_*; the same key again keeps its direction)
- (void)dm_sortAgain;                                       // (Keep Folders on Top changed: the same choice, sorted again)
- (void)dm_setSort:(MSBDSortChoice)c; - (void)dm_applySort:(MSBDSortChoice)c; - (void)dm_showSort;   // (a new choice, kept and shown; the headers)
- (void)dm_resortKeepingPlace:(BOOL)keep; - (void)dm_resortSoon; - (void)dm_sortSizesSoon;
- (NSArray<UIKeyCommand *> *)dm_keyCommands;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)refresh;
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work;
- (NSString *)dm_folderAtScreenPoint:(CGPoint)sp;
// File operations on any number of items (the selection, a drag, Undo): each follows the protected-path policy (DMFinderItemZone: a sheet asks
// or says no), runs on the file queue, can be undone (Cmd-Z), and refreshes every window showing a folder it changed.
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy;
- (void)dm_trashItems:(NSArray<NSString *> *)paths;
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths;
- (void)dm_putBackItems:(NSArray<NSString *> *)paths;
- (void)dm_deleteItems:(NSArray<NSString *> *)paths;        // (in the Trash: Delete Immediately, asked first)
- (void)fail:(NSError *)e what:(NSString *)what;            // (an operation's error, as a sheet: also a sticky note's Put Back, DesktopNotes.h)
- (void)dm_renameItem:(NSString *)path to:(NSString *)name;
- (void)dm_pasteInto:(NSString *)dir;
- (BOOL)dm_canUndo; - (NSString *)dm_undoTitle; - (void)dm_undo;
- (BOOL)dm_canWriteHere; - (BOOL)dm_canChangeSelection;
- (void)dm_keyCopy:(id)k; - (void)dm_keyPaste:(id)k; - (void)dm_keyFind:(id)k;
- (void)dm_reloadSidebar;                                   // (a drive's eject began or ended: its Eject button or spinner, DriveEject.h)
- (void)dm_sideMenuForDrive:(NSString *)root at:(CGPoint)sp;   // (a drive's menu in the sidebar: Open, Open in New Window, Get Info, Eject)
#if DEBUG
- (void)dm_debugDo:(NSString *)spec;
#endif
@end
@interface DMFDrag : NSObject
@property (nonatomic, strong) NSArray<DMFinderItem *> *items;
@property (nonatomic, copy) NSString *checkedDest;   // (the folder the checks below were made for, with checkedOption: the per-item checks run once per
@property (nonatomic) BOOL checkedOption, checkedInto;   //  target, not on every finger move -- thousands of items stuttered the drag, logic test 30 Sep)
@property (nonatomic) int checkedBadge;
@property (nonatomic, weak) DMFinderWindow *from;
@property (nonatomic) uint16_t token;
@property (nonatomic, strong) UIView *tile;
@property (nonatomic, strong) UIImageView *badge;
@property (nonatomic, copy) NSString *app, *scene, *describedFor;   // the app window under the finger (bundle, scene identifier)
@property (nonatomic) int proposal;
@property (nonatomic) CFTimeInterval queryAt, springAt;
@property (nonatomic) CGPoint springPoint;   // (where the finger came to rest on the folder: moving away more than 24 pt starts the second again)
@property (nonatomic, copy) void (^answered)(BOOL ok);
@property (nonatomic) BOOL finished, option;
@property (nonatomic) BOOL share;   // (Share…: the app puts it where its typing is -- the cursor, or the end of the text -- not at the drop point)
@property (nonatomic) BOOL asked;   // (its folders and apps counted and asked about already: Share does that before it opens the app, DMFDAskFirst)
@property (nonatomic) BOOL told;    // (it stopped with its own word -- a sheet saying why, or the user's Cancel --: Share adds no sheet of its own)
@property (atomic) BOOL cancelled;
@property (atomic, strong) NSFileCoordinator *zipper;
@property (nonatomic, copy) NSString *springFolder;
@property (nonatomic, weak) DMFinderWindow *springWindow;
@property (nonatomic, strong) NSMutableSet<NSString *> *containers;   // the app containers written into (cleaned after the answer)
@property (nonatomic, weak) UIView *hoverIcon;   // the Dock's Downloads stack under the finger (lit as a drop target), or nil
@property (nonatomic) CFTimeInterval iconAt;     // (since when it rests on that icon: a second opens the folder in a Finder window, spring-loaded)
@property (nonatomic) BOOL iconSprung, iconTimed;
@property (nonatomic) CGPoint grab;              // (a picture of the items themselves -- the desktop's icons --: where the finger holds it, from its centre)
@property (nonatomic) BOOL hasGrab;
@property (nonatomic) NSInteger trashKind;       // (1.7.0: what a drop on the Dock's Trash does with these items, common/DockTrash.h; -1 until first asked)
@property (nonatomic) BOOL ejectShown;           // (the Dock's Trash shows Eject for this drag of drives)
@property (nonatomic) BOOL overDock;             // (over a Dock icon that takes drops -- the Trash, the Downloads stack: the picture rides above the finger)
@property (nonatomic) BOOL movedAway;            // (the drop moves the items out of their folder -- into another one, the Trash: the desktop shows them gone)
@end
@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIView *back, *labelBack;   // (the selection: a dark rounded square behind the icon, a blue capsule behind the name)
@property (nonatomic, strong) UILabel *label;
@property (nonatomic) BOOL selected, dropTarget;
@property (nonatomic) BOOL nameHidden;   // (its name not shown -- its own Hide Name, or Settings' for every icon: DesktopNames.h; the icon keeps its place)
@property (nonatomic) CGFloat side;
@property (nonatomic, strong) UIColor *textColor;   // (the name's colour when not selected: the Home Screen's label colour)
- (void)dm_setDropHover:(BOOL)on;   // (Finder's drag over a folder here, Finder.h DMFDIconHover)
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
- (void)dm_applyNames;   // (each icon's name shown or not, after Settings' Hide Desktop Icon Names or an icon's own Hide Name changed)
- (void)dm_iconSizeChanged;   // (Settings' Icon Size changed -- live, while its slider is dragged: the icons, their cells and the grid follow)
- (void)dm_appIconsRedraw;    // (the app icons' pictures again: Settings' App Icon Corner Radius changed -- live, while its slider is dragged)
- (void)dm_themeRefreshed;    // (a theme engine refreshed its pictures: the Home Screen's shape read again, the app icons drawn again)
- (NSString *)dm_diagLine;   // (untested iPadOS diagnostics, DMDesktopDiag: where it sits and what it found there; names and numbers only)
- (void)dm_axOpen:(DMDesktopItemView *)v;
- (void)dm_foldersChanged:(NSSet<NSString *> *)folders;
- (void)dm_followPage;   // (its frame: its page of the screen, wherever page 1's list lies -- DMDesktopPageFrameIn)
- (BOOL)dm_typingNow;    // (1.8.8.1: a name is edited, or a sticky note is typed in -- DMDesktopTypingNow)
- (void)dm_typingEnd:(NSString *)why;   // (... and that ends: a rename keeps the typed name, as a click elsewhere does -- DMDesktopTypingEnd)
#if DEBUG
- (void)dm_debug:(NSString *)spec;
#endif
@end
#if !defined(MSBD_LOCK_FIRST_PAGE_H)
@interface DMDesktop (LockFirstPageCleanUp)
- (void)dm_cleanUp;
@end
#endif
@interface DMPtrHoverRecognizer : UIHoverGestureRecognizer
@end
#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
#endif
@interface DMDesktop (MSBDMacSwitcherCore)   // (declared by its @implementation in Desktop.h only)
- (void)dm_placeAgain;
@end
#endif

MSBD_INTERNAL BOOL (*MSBDMSWCore_gDMDispLayerOn_ref(void));
MSBD_INTERNAL NSString *MSBDMSWCore_DMDispKeyOfScreen(UIScreen *s);
MSBD_INTERNAL NSArray<UIScreen *> *MSBDMSWCore_DMDispScreens(void);
MSBD_INTERNAL UIScreen *MSBDMSWCore_DMDispDesktopScreen(NSString *display, NSArray<UIScreen *> *screens);
MSBD_INTERNAL double MSBDMSWCore_MSBDMenuBarFixedSite(int size, double bar);
MSBD_INTERNAL BOOL MSBDMSWCore_MSBDGuidedAccessActive(void);
MSBD_INTERNAL UIWindowScene *MSBDMSWCore_MSBDMainWindowScene(void);
MSBD_INTERNAL const NSTimeInterval (*MSBDMSWCore_kMSBRMDuration_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kMSBRMScale_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_MSBReduceMotion(void);
MSBD_INTERNAL void MSBDMSWCore_MSBAnimate(NSTimeInterval duration, NSTimeInterval delay, CGFloat damping, UIViewAnimationOptions options, void (^animations)(void), void (^completion)(BOOL));
MSBD_INTERNAL void MSBDMSWCore_MSBAnimateWithVelocity(NSTimeInterval duration, NSTimeInterval delay, CGFloat damping, CGFloat velocity, UIViewAnimationOptions options, void (^animations)(void), void (^completion)(BOOL));
MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLock(UIWindowScene *scene, NSString *why, NSString **how);
MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLockSwitcher(UIWindowScene *scene, NSString *why, NSString **how);
MSBD_INTERNAL void MSBDMSWCore_MSBDFocusUnlock(id lock);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gDMInCtor_ref(void));
MSBD_INTERNAL int (*MSBDMSWCore_gDMBarSize_ref(void));
MSBD_INTERNAL CGFloat MSBDMSWCore_DMTVBarHeight(void);
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kLightCell_ref(void));
MSBD_INTERNAL UIView *MSBDMSWCore_DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut);
MSBD_INTERNAL const void * (*MSBDMSWCore_kLightGroupKey_ref(void));
MSBD_INTERNAL DMLightGroup *MSBDMSWCore_DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void));
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSWCore_DMCtorSkip(const char *step);
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDMSWCore_DMKeyLogHides(UIPress *p);
#endif
MSBD_INTERNAL NSMutableDictionary * __strong (*MSBDMSWCore_gSidePromptCtx_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDMSWCore_gSMFitSlots_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gSMFreeWindows_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gSMFitLoose_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kSMBarH_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kSMBarKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSWCore_gStockBar_ref(void));
MSBD_INTERNAL bool MSBDMSWCore_MSBDKCYoursTakes(const MSBDKCYoursSet *y, long usage, unsigned long long flags);
MSBD_INTERNAL MSBDKCYoursSet (*MSBDMSWCore_gKCYours_ref(void));
MSBD_INTERNAL CGRect MSBDMSWCore_MSBDHomeListFrameTwoSided(CGRect page, int side, double room, bool stripRight, double stripRoom, double freeLeft, double freeRight);
MSBD_INTERNAL void MSBDMSWCore_MSBDDockSideHomeFree(double insetLeft, double insetRight, bool rightToLeft, double *freeLeft, double *freeRight);
MSBD_INTERNAL CGRect MSBDMSWCore_MSBDDockSideKeepOut(CGRect f, CGRect area, unsigned how);
MSBD_INTERNAL id MSBDMSWCore_DMCall(id obj, NSString *name);
MSBD_INTERNAL id MSBDMSWCore_DMSBManager(const char *cls);
MSBD_INTERNAL BOOL MSBDMSWCore_DMControlCenterActive(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMGARefuses(NSString *what);
MSBD_INTERNAL id MSBDMSWCore_DMSwitcherController(void);
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDMSWCore_gPrewarmQuitSet_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMAppQuitRecently(NSString *b);
MSBD_INTERNAL void MSBDMSWCore_DMForceQuitBundle(NSString *bundleID);
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMFrontApp(void);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gHomeMinimizes_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMMinimize(void);
MSBD_INTERNAL NSString * __strong (*MSBDMSWCore_gEnginePref_ref(void));
MSBD_INTERNAL NSString *MSBDMSWCore_DMSBName(const char *uikitName);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSBIsBarWindowName(NSString *name);
MSBD_INTERNAL DMEngine MSBDMSWCore_DMActiveEngine(void);
MSBD_INTERNAL size_t MSBDMSWCore_DMSMWindowCap(void);
MSBD_INTERNAL long long MSBDMSWCore_DMSMFirstFreeRole(NSSet<NSNumber *> *used);
MSBD_INTERNAL const long long *MSBDMSWCore_DMSMRepairRoleList(size_t *n);
MSBD_INTERNAL NSDictionary<NSString *, NSString *> *MSBDMSWCore_MSBDFitPlanKeepingPlaces(NSArray<NSString *> *windows, NSDictionary<NSString *, NSString *> *was);
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_MSBDFitWhenOneOpens(NSString *fresh, NSArray<NSString *> *tiled, NSArray<NSString *> *loose);
MSBD_INTERNAL BOOL MSBDMSWCore_MSBDFitMinimizedStayAtCloseUp(NSUInteger onScreen);
MSBD_INTERNAL void MSBDMSWCore_DMSMAPIFail(NSString *what, NSString *why);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMNormEncoding(const char *e);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigOfMethod(Method m);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigObj(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigObjObj(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigVoidObj(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMSigRequestOnDisplay(void);
MSBD_INTERNAL long long MSBDMSWCore_DMSMAttrTimeOr(id attrs, long long dflt);
MSBD_INTERNAL id MSBDMSWCore_DMSMAttrWithLastInteractionTime(id attrs, long long t);
MSBD_INTERNAL id MSBDMSWCore_DMSMCoordinator(void);
MSBD_INTERNAL NSArray *MSBDMSWCore_DMSMRecentStages(void);
MSBD_INTERNAL NSDictionary *MSBDMSWCore_DMSMStageItemsMap(id stage);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemBundle(id item);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemUid(id item);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMStageRoleOfItem(id stage, id item, long long *out);
MSBD_INTERNAL id MSBDMSWCore_DMSMStageDisplayIdentity(id stage);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsEntity(id e);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCtxCanWrite(id ctx);
MSBD_INTERNAL void MSBDMSWCore_DMSMCtxMarkOurs(id ctx);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity);
MSBD_INTERNAL id MSBDMSWCore_DMSMEmptyEntity(void);
MSBD_INTERNAL void MSBDMSWCore_DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMPerWindow(void);
MSBD_INTERNAL long long MSBDMSWCore_DMSMRoleOr(id stage, id item, long long dflt);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCardIsFullSize(UIView *card);
#if DEBUG
MSBD_INTERNAL void MSBDMSWCore_DMSMTestBarRefreshSoon(const char *flag, NSString *moment);
#endif
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMEngine(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitEnabled(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowedLaunchOn(void);
MSBD_INTERNAL void MSBDMSWCore_DMLaunchAsWindow(NSString *bundleID);
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMStatusBarWindow(void);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gDockMenuOpen_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSWCore_gHomeMenuOpen_ref(void));
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMMilkyWayLayer(void);
MSBD_INTERNAL const void * (*MSBDMSWCore_kMinimizedKey_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowMinimized(UIView *window);
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageHiddenKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kMSWAwayKey_ref(void));
MSBD_INTERNAL NSUInteger (*MSBDMSWCore_gMSWAwayCount_ref(void));
MSBD_INTERNAL long long (*MSBDMSWCore_gEnvMode_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMFullScreenAppInFront(void);
MSBD_INTERNAL CGFloat (*MSBDMSWCore_gSoftKeyboardH_ref(void));
MSBD_INTERNAL CGFloat MSBDMSWCore_DMDesiredWindowLevel(void);
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMWindowLayer(void);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gWindowsHiddenForLibrary_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMLibraryVisible(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSwitcherVisible(void);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gMilkyWayHiddenForSwitcher_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSWCore_gForceFullScreenLaunch_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMRestoreAnimate(UIView *window);
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeWindow(UIView *window);
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeStage(UIView *stage);
MSBD_INTERNAL void MSBDMSWCore_DMRestoreStage(UIView *stage);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSurfaceWindowForApp(NSString *bundleID);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gIconTapLaunch_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMBringFullScreenAppForward(NSString *bundleID);
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong (*MSBDMSWCore_gLastWindowFrames_ref(void));
MSBD_INTERNAL UIView *MSBDMSWCore_DMTopWindow(void);
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMAppForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowsInFront(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMZetsuWindowBundle(UIWindow *w);
MSBD_INTERNAL void MSBDMSWCore_DMZetsuLaunch(NSString *bundleID);
MSBD_INTERNAL const void * (*MSBDMSWCore_kZetsuLockPillKey_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMIsZetsuWindow(id v);
MSBD_INTERNAL void MSBDMSWCore_DMZetsuTap(UIWindow *w);
MSBD_INTERNAL void MSBDMSWCore_DMZetsuMove(UIWindow *w, CGRect target, BOOL animated, void (^done)(void));
MSBD_INTERNAL CFTimeInterval (*MSBDMSWCore_gZetsuReopenedAt_ref(void));
MSBD_INTERNAL unsigned (*MSBDMSWCore_gDMDockGen_ref(void));
MSBD_INTERNAL unsigned (*MSBDMSWCore_gDMDockPlaceGen_ref(void));
MSBD_INTERNAL SBApplication *MSBDMSWCore_DMActiveApp(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSceneAlive(id scene);
MSBD_INTERNAL id MSBDMSWCore_DMStageScene(UIView *stage, NSString *bundle);
MSBD_INTERNAL id MSBDMSWCore_DMSceneForBundle(NSString *bundleID);
MSBD_INTERNAL id MSBDMSWCore_DMFrontBoardSceneForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMSWCore_DMScreenOnAndUnlocked(void);
MSBD_INTERNAL const void * (*MSBDMSWCore_kFitSizeKey_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMSnapInvalidate(void);
MSBD_INTERNAL NSArray<UIWindow *> *MSBDMSWCore_DMAllWindows(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDMSWCore_DMAerialStages(void);
MSBD_INTERNAL NSArray<UIView *> *MSBDMSWCore_DMAerialStagesAll(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowWorkNeeded(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMStageBundle(UIView *stage);
MSBD_INTERNAL BOOL MSBDMSWCore_DMBoolIvar(id obj, const char *name, BOOL *found);
MSBD_INTERNAL BOOL MSBDMSWCore_DMStageMinimized(UIView *stage);
MSBD_INTERNAL UIView *MSBDMSWCore_DMTopStage(void);
MSBD_INTERNAL UIView *MSBDMSWCore_DMStageForBundle(NSString *bundleID);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gFreeWindows_ref(void));
MSBD_INTERNAL BOOL MSBDMSWCore_DMStageTakesPartInFit(UIView *s);
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitKeepsTile(UIView *s);
MSBD_INTERNAL NSMutableArray<NSString *> *MSBDMSWCore_DMFitLeftAtCloseUp(NSArray<NSString *> *candidates);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gMoveKeepsOrder_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMAerial5SyncState(UIView *stage, CGRect frame);
MSBD_INTERNAL void MSBDMSWCore_DMSetStageFrameSafe(UIView *stage, CGRect f);
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapWindowOfFrame(UIView *st, CGRect f);
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapWindowOf(UIView *st);
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapEngineFrameFor(UIView *st, CGRect window);
MSBD_INTERNAL CGRect MSBDMSWCore_DMSnapEngineWindow(UIView *st, CGRect window, unsigned how);
MSBD_INTERNAL CGRect MSBDMSWCore_DMBehindDockTurnArea(NSString *bundle, CGRect usable);
MSBD_INTERNAL CGRect MSBDMSWCore_DMA5StageFromWindow(CGRect r);
MSBD_INTERNAL int MSBDMSWCore_DMDockSideNow(CGSize screen);
MSBD_INTERNAL CGRect MSBDMSWCore_DMUsableArea(void);
MSBD_INTERNAL CGRect MSBDMSWCore_DMLayoutFrame(NSString *name);
MSBD_INTERNAL NSMutableArray<NSString *> * __strong (*MSBDMSWCore_gFitGroup_ref(void));
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong (*MSBDMSWCore_gFitSlots_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMFitGroupForget(NSString *bundleID);
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_DMDefaultSlotNames(NSUInteger n);
MSBD_INTERNAL void MSBDMSWCore_DMAssignDefaultSlots(void);
MSBD_INTERNAL void MSBDMSWCore_DMAssignTilesKeepingPlaces(NSString *fresh);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSlotNameForFrame(CGRect f);
MSBD_INTERNAL void MSBDMSWCore_DMOpenFullScreen(NSString *bundleID);
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kStageBarHeight_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageClosingKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageGoingFullKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageIntentKey_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSWCore_gStageFrameBypass_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMApplyGroupSlots(UIView *fresh);
MSBD_INTERNAL void MSBDMSWCore_DMFitShownAgain(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMSWCore_DMFitOpensBesideMinimized(UIView *stage, NSString *me, NSMutableArray<NSString *> *group, NSArray<NSString *> *loose);
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageIntentSizeKey_ref(void));
MSBD_INTERNAL const void * (*MSBDMSWCore_kStageByOrientKey_ref(void));
MSBD_INTERNAL NSString *MSBDMSWCore_DMOrientKey(void);
MSBD_INTERNAL void MSBDMSWCore_DMSetStageIntent(UIView *stage, CGRect frame);
MSBD_INTERNAL void MSBDMSWCore_DMRememberStageFrame(UIView *stage);
MSBD_INTERNAL CGRect MSBDMSWCore_DMFitInto(CGRect f, CGRect usable);
MSBD_INTERNAL CGRect MSBDMSWCore_DMScaleFrame(CGRect f, CGSize from, CGSize to);
MSBD_INTERNAL void MSBDMSWCore_DMLayoutNoteHold(CFTimeInterval seconds);
MSBD_INTERNAL void MSBDMSWCore_DMFitWatchSync(void);
MSBD_INTERNAL void MSBDMSWCore_DMRelayoutForOrientation(CGSize oldSize, CGSize newSize);
MSBD_INTERNAL BOOL MSBDMSWCore_DMHardwareKeyboardAttached(void);
MSBD_INTERNAL CGPoint MSBDMSWCore_DMScreenToNative(CGPoint s, long orientation, CGSize native);
MSBD_INTERNAL void MSBDMSWCore_DMResignWindowedKeyboards(NSString *exceptBundle);
MSBD_INTERNAL void MSBDMSWCore_DMRaiseStageForBundle(NSString *bundle);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gRestoringWindows_ref(void));
MSBD_INTERNAL BOOL (*MSBDMSWCore_gWindowSaveOn_ref(void));
MSBD_INTERNAL NSString *MSBDMSWCore_DMWindowStatePath(void);
MSBD_INTERNAL void MSBDMSWCore_DMSaveWindowState(void);
MSBD_INTERNAL id MSBDMSWCore_DMKeyboardFocusController(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMBundleOfSceneID(id scene);
MSBD_INTERNAL BOOL MSBDMSWCore_DMAppJustExited(NSString *b);
MSBD_INTERNAL void MSBDMSWCore_DMInitSwitcherLog(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMHasWindowFor(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSpotlightShown(void);
MSBD_INTERNAL NSString *MSBDMSWCore_DMCardWindowApp(id container);
MSBD_INTERNAL id MSBDMSWCore_DMMainSwitcherController(void);
MSBD_INTERNAL id MSBDMSWCore_DMMainSwitcherContent(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMMainSwitcherVisible(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMToggleMainSwitcher18(BOOL doIt, long long source, BOOL *ok);
MSBD_INTERNAL BOOL MSBDMSWCore_DMCloseStockSwitcher(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMAXRunning(void);
MSBD_INTERNAL void MSBDMSWCore_DMAXMenuPanel(UIView *panel, NSString *title);
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kMenuWindowLevel_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDMSWCore_gMenuWindow_ref(void));
MSBD_INTERNAL long MSBDMSWCore_DMRealInterfaceOrientation(void);
MSBD_INTERNAL UIView *MSBDMSWCore_DMMenuHost(void);
MSBD_INTERNAL void MSBDMSWCore_DMCreateMenuWindow(void);
MSBD_INTERNAL UIWindowScene *MSBDMSWCore_DMSceneLayerSceneOf(UIScreen *screen);
MSBD_INTERNAL UIWindow *MSBDMSWCore_DMSceneLayer(UIScreen *screen, NSString *role, CGFloat level, DMSceneLayerKind kind, void (^gone)(NSArray<UIWindow *> *));
MSBD_INTERNAL void MSBDMSWCore_DMMenuKeyboardOrder(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMFocusLock18OK(void);
MSBD_INTERNAL void MSBDMSWCore_DMInstallOverlayEsc(void);
MSBD_INTERNAL void MSBDMSWCore_DMCloseOverlay(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMCloseMenusForSwitcher(NSString *which);
MSBD_INTERNAL BOOL MSBDMSWCore_DMMenusOfOursShown(void);
MSBD_INTERNAL UIUserInterfaceStyle MSBDMSWCore_DMSystemInterfaceStyle(void);
MSBD_INTERNAL UIControl *MSBDMSWCore_DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu);
MSBD_INTERNAL UIView *MSBDMSWCore_DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor);
MSBD_INTERNAL UIImage *MSBDMSWCore_DMAppIcon(NSString *bundleID);
MSBD_INTERNAL NSSet<NSString *> *MSBDMSWCore_DMLiveRunningBundleIDs(void);
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gAppsEndedInCrash_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gAppsEndedByQuit_ref(void));
MSBD_INTERNAL NSMutableSet<NSString *> * __strong (*MSBDMSWCore_gAppsQuitting_ref(void));
MSBD_INTERNAL id MSBDMSWCore_DMProxyForBundle(NSString *bundleID);
MSBD_INTERNAL dispatch_block_t MSBDMSWCore_DMCloseThen(dispatch_block_t action);
MSBD_INTERNAL void MSBDMSWCore_DMLaunchIntoTile(NSString *bundleID, CGRect frame);
MSBD_INTERNAL BOOL MSBDMSWCore_DMWindowedLaunch(NSString *bundleID);
MSBD_INTERNAL void MSBDMSWCore_DMOpenApp(NSString *bundleID);
MSBD_INTERNAL uint64_t MSBDMSWCore_DMTouchscreenSenderID(void *client);
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> * __strong (*MSBDMSWCore_gNativeWindows_ref(void));
MSBD_INTERNAL DMNativeWindow * __strong (*MSBDMSWCore_gNativeActive_ref(void));
MSBD_INTERNAL UIWindow * __strong (*MSBDMSWCore_gNativeLayer_ref(void));
MSBD_INTERNAL const CGFloat (*MSBDMSWCore_kNWBackLevel_ref(void));
MSBD_INTERNAL UIView * __strong (*MSBDMSWCore_gNativeRotator_ref(void));
MSBD_INTERNAL UIView *MSBDMSWCore_DMNativeHost(void);
MSBD_INTERNAL void MSBDMSWCore_DMNativeApplyLevel(void);
MSBD_INTERNAL DMNativeWindow *MSBDMSWCore_DMNativeActiveApp(void);
MSBD_INTERNAL void MSBDMSWCore_DMNativeSetActive(DMNativeWindow *w);
MSBD_INTERNAL CGRect MSBDMSWCore_DMNativeDesktop(void);
MSBD_INTERNAL CGRect MSBDMSWCore_DMNativeClamp(CGRect f, CGSize minSize);
MSBD_INTERNAL void MSBDMSWCore_DMNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk);
MSBD_INTERNAL DMDesktop *MSBDDesktopForDisplay(NSString *displayKey);   // (87: the desktop lives in MSBDDesktopNotes.m since Wave 1 M12)
MSBD_INTERNAL void MSBDMSWCore_DMDesktopTypingEnd(NSString *why);
MSBD_INTERNAL UIImageView *MSBDMSWCore_DMWPDesktopPictureView(void);
MSBD_INTERNAL int MSBDMSWCore_MSBDPtrArrivedFromOther(double lastOtherAt, double began);
MSBD_INTERNAL CFTimeInterval (*MSBDMSWCore_gDMPtrAnyAt_ref(void));
MSBD_INTERNAL CFTimeInterval MSBDMSWCore_DMPtrOtherDisplayAt(void);
MSBD_INTERNAL void MSBDMSWCore_DMPromptForSide(UIView *stage, NSString *newBundle, NSString *leftBundle, NSString *rightBundle);
MSBD_INTERNAL BOOL MSBDMSWCore_DMHomeAwayPressCovered(void);
MSBD_INTERNAL void MSBDMSWCore_DMHomeAwayLift(void);
MSBD_INTERNAL void MSBDMSWCore_DMHomeAwayPress(BOOL handled, BOOL coveredBefore);
MSBD_INTERNAL void MSBDMSWCore_DMMinimizeActiveApp(void);
#if DEBUG
MSBD_INTERNAL NSString *MSBDMSWCore_DMNearestObjCMethod(uintptr_t a);
#endif
#if DEBUG
MSBD_INTERNAL NSString *MSBDMSWCore_DMProbeStack(void);
#endif
MSBD_INTERNAL BOOL MSBDMSWCore_DMCoverSheetShown(void);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gDMPointerAttached_ref(void));
MSBD_INTERNAL CGFloat MSBDMSWCore_DMMenuBarHeight(void);
MSBD_INTERNAL CGFloat MSBDMSWCore_DMTopLimit(void);
MSBD_INTERNAL NSMutableSet<NSString *> *MSBDMSWCore_DMSMMinimizedSet(void);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsMinimized(NSString *key);
MSBD_INTERNAL void MSBDMSWCore_DMSMSetMinimized(NSString *key, BOOL on);
MSBD_INTERNAL id MSBDMSWCore_DMSMIdentityOfScreen(UIScreen *sc);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMIsMainIdentity(id identity);
MSBD_INTERNAL id MSBDMSWCore_DMSMStageOf(NSString *key);
MSBD_INTERNAL id MSBDMSWCore_DMSMShownMainStage(void);
MSBD_INTERNAL id MSBDMSWCore_DMSMIPadStageShown(void);
MSBD_INTERNAL id MSBDMSWCore_DMSMNewEntity(NSString *bundle, id identity);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMItemKey(id item);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMEntityKey(id entity);
MSBD_INTERNAL NSString *MSBDMSWCore_DMSMCardKey(UIView *card);
MSBD_INTERNAL id MSBDMSWCore_DMSMEntityForStageItem(id stage, id item);
MSBD_INTERNAL NSArray<NSArray *> *MSBDMSWCore_DMSMPlanFitted(id identity, NSArray<NSArray *> *plan);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMRequestOnWhole(id identity, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity);
MSBD_INTERNAL NSSet<NSNumber *> *MSBDMSWCore_DMSMNewWindowRoles(void);
MSBD_INTERNAL id MSBDMSWCore_DMSMFrontStage(void);
MSBD_INTERNAL id MSBDMSWCore_DMSMJoinAttributes(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage);
MSBD_INTERNAL id MSBDMSWCore_DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity);
MSBD_INTERNAL void MSBDMSWCore_DMSMDismissOtherFullScreen(id stage, NSString *keep);
MSBD_INTERNAL long MSBDMSWCore_DMSMPolicyOf(id attrs);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMAttrsFullScreen(id attrs);
MSBD_INTERNAL CGRect MSBDMSWCore_DMSMWindowFrameOfAttrs(id attrs, CGSize scr);
MSBD_INTERNAL void MSBDMSWCore_DMSMBringToFront(NSString *key);
MSBD_INTERNAL NSHashTable * __strong (*MSBDMSWCore_gSMCards_ref(void));
MSBD_INTERNAL UIView *MSBDMSWCore_DMSMCardFor(NSString *key);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMCardHasBar(UIView *card);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMWorkspaceBusy(void);
MSBD_INTERNAL NSArray<NSString *> *MSBDMSWCore_DMSMFitMinimizedIn(NSArray<NSString *> *keys, NSDictionary<NSString *, NSString *> *slots);
MSBD_INTERNAL void MSBDMSWCore_DMSMFitTick(BOOL force);
MSBD_INTERNAL CGFloat MSBDMSWCore_DMAutoHideSMSlideDrawn(UIView *bar);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMStripPresentationEnd(NSString *why);
MSBD_INTERNAL void MSBDMSWCore_DMSMNoteRemoving(NSString *key, id stage);
MSBD_INTERNAL void MSBDMSWCore_DMSMGoHomeForReal(NSString *why);
MSBD_INTERNAL BOOL MSBDMSWCore_DMSMHomeStateOf(id state, long long *env, id *stage);
MSBD_INTERNAL BOOL (*MSBDMSWCore_gSMRestoreDone_ref(void));
MSBD_INTERNAL void MSBDMSWCore_DMSM17DiagSoon(void);
MSBD_INTERNAL void MSBDMSWCore_DMTitleRecordMovedView(UIView *v);
MSBD_INTERNAL BOOL MSBDMSWCore_DMCSRecording(void);
MSBD_INTERNAL UIView *MSBDMSWCore_DMKeepCoveredActive(UIView *top);

#ifdef MSBD_MSW_MODULE_TU
#define gDMDispLayerOn (*MSBDMSWCore_gDMDispLayerOn_ref())
#define DMDispKeyOfScreen MSBDMSWCore_DMDispKeyOfScreen
#define DMDispScreens MSBDMSWCore_DMDispScreens
#define DMDispDesktopScreen MSBDMSWCore_DMDispDesktopScreen
#define MSBDMenuBarFixedSite MSBDMSWCore_MSBDMenuBarFixedSite
#define MSBDGuidedAccessActive MSBDMSWCore_MSBDGuidedAccessActive
#define MSBDMainWindowScene MSBDMSWCore_MSBDMainWindowScene
#define kMSBRMDuration (*MSBDMSWCore_kMSBRMDuration_ref())
#define kMSBRMScale (*MSBDMSWCore_kMSBRMScale_ref())
#define MSBReduceMotion MSBDMSWCore_MSBReduceMotion
#define MSBAnimate MSBDMSWCore_MSBAnimate
#define MSBAnimateWithVelocity MSBDMSWCore_MSBAnimateWithVelocity
#define MSBDFocusLock MSBDMSWCore_MSBDFocusLock
#define MSBDFocusLockSwitcher MSBDMSWCore_MSBDFocusLockSwitcher
#define MSBDFocusUnlock MSBDMSWCore_MSBDFocusUnlock
#define gDMInCtor (*MSBDMSWCore_gDMInCtor_ref())
#define gDMBarSize (*MSBDMSWCore_gDMBarSize_ref())
#define DMTVBarHeight MSBDMSWCore_DMTVBarHeight
#define kLightCell (*MSBDMSWCore_kLightCell_ref())
#define DMMakeLightDot MSBDMSWCore_DMMakeLightDot
#define kLightGroupKey (*MSBDMSWCore_kLightGroupKey_ref())
#define DMLightGroupAttach MSBDMSWCore_DMLightGroupAttach
#if DEBUG
#define DMCtorSkip MSBDMSWCore_DMCtorSkip
#endif
#if DEBUG
#define DMKeyLogHides MSBDMSWCore_DMKeyLogHides
#endif
#define gSidePromptCtx (*MSBDMSWCore_gSidePromptCtx_ref())
#define gSMFitSlots (*MSBDMSWCore_gSMFitSlots_ref())
#define gSMFreeWindows (*MSBDMSWCore_gSMFreeWindows_ref())
#define gSMFitLoose (*MSBDMSWCore_gSMFitLoose_ref())
#define kSMBarH (*MSBDMSWCore_kSMBarH_ref())
#define kSMBarKey (*MSBDMSWCore_kSMBarKey_ref())
#define gStockBar (*MSBDMSWCore_gStockBar_ref())
#define MSBDKCYoursTakes MSBDMSWCore_MSBDKCYoursTakes
#define gKCYours (*MSBDMSWCore_gKCYours_ref())
#define MSBDHomeListFrameTwoSided MSBDMSWCore_MSBDHomeListFrameTwoSided
#define MSBDDockSideHomeFree MSBDMSWCore_MSBDDockSideHomeFree
#define MSBDDockSideKeepOut MSBDMSWCore_MSBDDockSideKeepOut
#define DMCall MSBDMSWCore_DMCall
#define DMSBManager MSBDMSWCore_DMSBManager
#define DMControlCenterActive MSBDMSWCore_DMControlCenterActive
#define DMGARefuses MSBDMSWCore_DMGARefuses
#define DMSwitcherController MSBDMSWCore_DMSwitcherController
#define gPrewarmQuitSet (*MSBDMSWCore_gPrewarmQuitSet_ref())
#define DMAppQuitRecently MSBDMSWCore_DMAppQuitRecently
#define DMForceQuitBundle MSBDMSWCore_DMForceQuitBundle
#define DMFrontApp MSBDMSWCore_DMFrontApp
#define gHomeMinimizes (*MSBDMSWCore_gHomeMinimizes_ref())
#define DMMinimize MSBDMSWCore_DMMinimize
#define gEnginePref (*MSBDMSWCore_gEnginePref_ref())
#define DMSBName MSBDMSWCore_DMSBName
#define DMSBIsBarWindowName MSBDMSWCore_DMSBIsBarWindowName
#define DMActiveEngine MSBDMSWCore_DMActiveEngine
#define DMSMWindowCap MSBDMSWCore_DMSMWindowCap
#define DMSMFirstFreeRole MSBDMSWCore_DMSMFirstFreeRole
#define DMSMRepairRoleList MSBDMSWCore_DMSMRepairRoleList
#define MSBDFitPlanKeepingPlaces MSBDMSWCore_MSBDFitPlanKeepingPlaces
#define MSBDFitWhenOneOpens MSBDMSWCore_MSBDFitWhenOneOpens
#define MSBDFitMinimizedStayAtCloseUp MSBDMSWCore_MSBDFitMinimizedStayAtCloseUp
#define DMSMAPIFail MSBDMSWCore_DMSMAPIFail
#define DMSMNormEncoding MSBDMSWCore_DMSMNormEncoding
#define DMSMSigOfMethod MSBDMSWCore_DMSMSigOfMethod
#define DMSMSigOK MSBDMSWCore_DMSMSigOK
#define DMSMSigObj MSBDMSWCore_DMSMSigObj
#define DMSMSigObjObj MSBDMSWCore_DMSMSigObjObj
#define DMSMSigVoidObj MSBDMSWCore_DMSMSigVoidObj
#define DMSMSigRequestOnDisplay MSBDMSWCore_DMSMSigRequestOnDisplay
#define DMSMAttrTimeOr MSBDMSWCore_DMSMAttrTimeOr
#define DMSMAttrWithLastInteractionTime MSBDMSWCore_DMSMAttrWithLastInteractionTime
#define DMSMCoordinator MSBDMSWCore_DMSMCoordinator
#define DMSMRecentStages MSBDMSWCore_DMSMRecentStages
#define DMSMStageItemsMap MSBDMSWCore_DMSMStageItemsMap
#define DMSMItemBundle MSBDMSWCore_DMSMItemBundle
#define DMSMItemUid MSBDMSWCore_DMSMItemUid
#define DMSMStageRoleOfItem MSBDMSWCore_DMSMStageRoleOfItem
#define DMSMStageDisplayIdentity MSBDMSWCore_DMSMStageDisplayIdentity
#define DMSMIsEntity MSBDMSWCore_DMSMIsEntity
#define DMSMCtxCanWrite MSBDMSWCore_DMSMCtxCanWrite
#define DMSMCtxMarkOurs MSBDMSWCore_DMSMCtxMarkOurs
#define DMSMPlanValid MSBDMSWCore_DMSMPlanValid
#define DMSMWritePlan MSBDMSWCore_DMSMWritePlan
#define DMSMEmptyEntity MSBDMSWCore_DMSMEmptyEntity
#define DMSMCtxClearOtherRoles MSBDMSWCore_DMSMCtxClearOtherRoles
#define DMSMPerWindow MSBDMSWCore_DMSMPerWindow
#define DMSMRoleOr MSBDMSWCore_DMSMRoleOr
#define DMSMCardIsFullSize MSBDMSWCore_DMSMCardIsFullSize
#if DEBUG
#define DMSMTestBarRefreshSoon MSBDMSWCore_DMSMTestBarRefreshSoon
#endif
#define DMSMEngine MSBDMSWCore_DMSMEngine
#define DMFitEnabled MSBDMSWCore_DMFitEnabled
#define DMWindowedLaunchOn MSBDMSWCore_DMWindowedLaunchOn
#define DMLaunchAsWindow MSBDMSWCore_DMLaunchAsWindow
#define DMStatusBarWindow MSBDMSWCore_DMStatusBarWindow
#define gDockMenuOpen (*MSBDMSWCore_gDockMenuOpen_ref())
#define gHomeMenuOpen (*MSBDMSWCore_gHomeMenuOpen_ref())
#define DMMilkyWayLayer MSBDMSWCore_DMMilkyWayLayer
#define kMinimizedKey (*MSBDMSWCore_kMinimizedKey_ref())
#define DMWindowMinimized MSBDMSWCore_DMWindowMinimized
#define kStageHiddenKey (*MSBDMSWCore_kStageHiddenKey_ref())
#define kMSWAwayKey (*MSBDMSWCore_kMSWAwayKey_ref())
#define gMSWAwayCount (*MSBDMSWCore_gMSWAwayCount_ref())
#define gEnvMode (*MSBDMSWCore_gEnvMode_ref())
#define DMFullScreenAppInFront MSBDMSWCore_DMFullScreenAppInFront
#define gSoftKeyboardH (*MSBDMSWCore_gSoftKeyboardH_ref())
#define DMDesiredWindowLevel MSBDMSWCore_DMDesiredWindowLevel
#define DMWindowLayer MSBDMSWCore_DMWindowLayer
#define gWindowsHiddenForLibrary (*MSBDMSWCore_gWindowsHiddenForLibrary_ref())
#define DMLibraryVisible MSBDMSWCore_DMLibraryVisible
#define DMSwitcherVisible MSBDMSWCore_DMSwitcherVisible
#define gMilkyWayHiddenForSwitcher (*MSBDMSWCore_gMilkyWayHiddenForSwitcher_ref())
#define gForceFullScreenLaunch (*MSBDMSWCore_gForceFullScreenLaunch_ref())
#define DMRestoreAnimate MSBDMSWCore_DMRestoreAnimate
#define DMMinimizeWindow MSBDMSWCore_DMMinimizeWindow
#define DMMinimizeStage MSBDMSWCore_DMMinimizeStage
#define DMRestoreStage MSBDMSWCore_DMRestoreStage
#define DMSurfaceWindowForApp MSBDMSWCore_DMSurfaceWindowForApp
#define gIconTapLaunch (*MSBDMSWCore_gIconTapLaunch_ref())
#define DMBringFullScreenAppForward MSBDMSWCore_DMBringFullScreenAppForward
#define gLastWindowFrames (*MSBDMSWCore_gLastWindowFrames_ref())
#define DMTopWindow MSBDMSWCore_DMTopWindow
#define DMAppForBundle MSBDMSWCore_DMAppForBundle
#define DMWindowsInFront MSBDMSWCore_DMWindowsInFront
#define DMZetsuWindowBundle MSBDMSWCore_DMZetsuWindowBundle
#define DMZetsuLaunch MSBDMSWCore_DMZetsuLaunch
#define kZetsuLockPillKey (*MSBDMSWCore_kZetsuLockPillKey_ref())
#define DMIsZetsuWindow MSBDMSWCore_DMIsZetsuWindow
#define DMZetsuTap MSBDMSWCore_DMZetsuTap
#define DMZetsuMove MSBDMSWCore_DMZetsuMove
#define gZetsuReopenedAt (*MSBDMSWCore_gZetsuReopenedAt_ref())
#define gDMDockGen (*MSBDMSWCore_gDMDockGen_ref())
#define gDMDockPlaceGen (*MSBDMSWCore_gDMDockPlaceGen_ref())
#define DMActiveApp MSBDMSWCore_DMActiveApp
#define DMSceneAlive MSBDMSWCore_DMSceneAlive
#define DMStageScene MSBDMSWCore_DMStageScene
#define DMSceneForBundle MSBDMSWCore_DMSceneForBundle
#define DMFrontBoardSceneForBundle MSBDMSWCore_DMFrontBoardSceneForBundle
#define DMScreenOnAndUnlocked MSBDMSWCore_DMScreenOnAndUnlocked
#define kFitSizeKey (*MSBDMSWCore_kFitSizeKey_ref())
#define DMSnapInvalidate MSBDMSWCore_DMSnapInvalidate
#define DMAllWindows MSBDMSWCore_DMAllWindows
#define DMAerialStages MSBDMSWCore_DMAerialStages
#define DMAerialStagesAll MSBDMSWCore_DMAerialStagesAll
#define DMWindowWorkNeeded MSBDMSWCore_DMWindowWorkNeeded
#define DMStageBundle MSBDMSWCore_DMStageBundle
#define DMBoolIvar MSBDMSWCore_DMBoolIvar
#define DMStageMinimized MSBDMSWCore_DMStageMinimized
#define DMTopStage MSBDMSWCore_DMTopStage
#define DMStageForBundle MSBDMSWCore_DMStageForBundle
#define gFreeWindows (*MSBDMSWCore_gFreeWindows_ref())
#define DMStageTakesPartInFit MSBDMSWCore_DMStageTakesPartInFit
#define DMFitKeepsTile MSBDMSWCore_DMFitKeepsTile
#define DMFitLeftAtCloseUp MSBDMSWCore_DMFitLeftAtCloseUp
#define gMoveKeepsOrder (*MSBDMSWCore_gMoveKeepsOrder_ref())
#define DMAerial5SyncState MSBDMSWCore_DMAerial5SyncState
#define DMSetStageFrameSafe MSBDMSWCore_DMSetStageFrameSafe
#define DMSnapWindowOfFrame MSBDMSWCore_DMSnapWindowOfFrame
#define DMSnapWindowOf MSBDMSWCore_DMSnapWindowOf
#define DMSnapEngineFrameFor MSBDMSWCore_DMSnapEngineFrameFor
#define DMSnapEngineWindow MSBDMSWCore_DMSnapEngineWindow
#define DMBehindDockTurnArea MSBDMSWCore_DMBehindDockTurnArea
#define DMA5StageFromWindow MSBDMSWCore_DMA5StageFromWindow
#define DMDockSideNow MSBDMSWCore_DMDockSideNow
#define DMUsableArea MSBDMSWCore_DMUsableArea
#define DMLayoutFrame MSBDMSWCore_DMLayoutFrame
#define gFitGroup (*MSBDMSWCore_gFitGroup_ref())
#define gFitSlots (*MSBDMSWCore_gFitSlots_ref())
#define DMFitGroupForget MSBDMSWCore_DMFitGroupForget
#define DMDefaultSlotNames MSBDMSWCore_DMDefaultSlotNames
#define DMAssignDefaultSlots MSBDMSWCore_DMAssignDefaultSlots
#define DMAssignTilesKeepingPlaces MSBDMSWCore_DMAssignTilesKeepingPlaces
#define DMSlotNameForFrame MSBDMSWCore_DMSlotNameForFrame
#define DMOpenFullScreen MSBDMSWCore_DMOpenFullScreen
#define kStageBarHeight (*MSBDMSWCore_kStageBarHeight_ref())
#define kStageClosingKey (*MSBDMSWCore_kStageClosingKey_ref())
#define kStageGoingFullKey (*MSBDMSWCore_kStageGoingFullKey_ref())
#define kStageIntentKey (*MSBDMSWCore_kStageIntentKey_ref())
#define gStageFrameBypass (*MSBDMSWCore_gStageFrameBypass_ref())
#define DMApplyGroupSlots MSBDMSWCore_DMApplyGroupSlots
#define DMFitShownAgain MSBDMSWCore_DMFitShownAgain
#define DMFitOpensBesideMinimized MSBDMSWCore_DMFitOpensBesideMinimized
#define kStageIntentSizeKey (*MSBDMSWCore_kStageIntentSizeKey_ref())
#define kStageByOrientKey (*MSBDMSWCore_kStageByOrientKey_ref())
#define DMOrientKey MSBDMSWCore_DMOrientKey
#define DMSetStageIntent MSBDMSWCore_DMSetStageIntent
#define DMRememberStageFrame MSBDMSWCore_DMRememberStageFrame
#define DMFitInto MSBDMSWCore_DMFitInto
#define DMScaleFrame MSBDMSWCore_DMScaleFrame
#define DMLayoutNoteHold MSBDMSWCore_DMLayoutNoteHold
#define DMFitWatchSync MSBDMSWCore_DMFitWatchSync
#define DMRelayoutForOrientation MSBDMSWCore_DMRelayoutForOrientation
#define DMHardwareKeyboardAttached MSBDMSWCore_DMHardwareKeyboardAttached
#define DMScreenToNative MSBDMSWCore_DMScreenToNative
#define DMResignWindowedKeyboards MSBDMSWCore_DMResignWindowedKeyboards
#define DMRaiseStageForBundle MSBDMSWCore_DMRaiseStageForBundle
#define gRestoringWindows (*MSBDMSWCore_gRestoringWindows_ref())
#define gWindowSaveOn (*MSBDMSWCore_gWindowSaveOn_ref())
#define DMWindowStatePath MSBDMSWCore_DMWindowStatePath
#define DMSaveWindowState MSBDMSWCore_DMSaveWindowState
#define DMKeyboardFocusController MSBDMSWCore_DMKeyboardFocusController
#define DMBundleOfSceneID MSBDMSWCore_DMBundleOfSceneID
#define DMAppJustExited MSBDMSWCore_DMAppJustExited
#define DMInitSwitcherLog MSBDMSWCore_DMInitSwitcherLog
#define DMHasWindowFor MSBDMSWCore_DMHasWindowFor
#define DMSpotlightShown MSBDMSWCore_DMSpotlightShown
#define DMCardWindowApp MSBDMSWCore_DMCardWindowApp
#define DMMainSwitcherController MSBDMSWCore_DMMainSwitcherController
#define DMMainSwitcherContent MSBDMSWCore_DMMainSwitcherContent
#define DMMainSwitcherVisible MSBDMSWCore_DMMainSwitcherVisible
#define DMToggleMainSwitcher18 MSBDMSWCore_DMToggleMainSwitcher18
#define DMCloseStockSwitcher MSBDMSWCore_DMCloseStockSwitcher
#define DMAXRunning MSBDMSWCore_DMAXRunning
#define DMAXMenuPanel MSBDMSWCore_DMAXMenuPanel
#define kMenuWindowLevel (*MSBDMSWCore_kMenuWindowLevel_ref())
#define gMenuWindow (*MSBDMSWCore_gMenuWindow_ref())
#define DMRealInterfaceOrientation MSBDMSWCore_DMRealInterfaceOrientation
#define DMMenuHost MSBDMSWCore_DMMenuHost
#define DMCreateMenuWindow MSBDMSWCore_DMCreateMenuWindow
#define DMSceneLayerSceneOf MSBDMSWCore_DMSceneLayerSceneOf
#define DMSceneLayer MSBDMSWCore_DMSceneLayer
#define DMMenuKeyboardOrder MSBDMSWCore_DMMenuKeyboardOrder
#define DMFocusLock18OK MSBDMSWCore_DMFocusLock18OK
#define DMInstallOverlayEsc MSBDMSWCore_DMInstallOverlayEsc
#define DMCloseOverlay MSBDMSWCore_DMCloseOverlay
#define DMCloseMenusForSwitcher MSBDMSWCore_DMCloseMenusForSwitcher
#define DMMenusOfOursShown MSBDMSWCore_DMMenusOfOursShown
#define DMSystemInterfaceStyle MSBDMSWCore_DMSystemInterfaceStyle
#define DMMakeOverlayFor MSBDMSWCore_DMMakeOverlayFor
#define DMMakeBarMenuPanel MSBDMSWCore_DMMakeBarMenuPanel
#define DMAppIcon MSBDMSWCore_DMAppIcon
#define DMLiveRunningBundleIDs MSBDMSWCore_DMLiveRunningBundleIDs
#define gAppsEndedInCrash (*MSBDMSWCore_gAppsEndedInCrash_ref())
#define gAppsEndedByQuit (*MSBDMSWCore_gAppsEndedByQuit_ref())
#define gAppsQuitting (*MSBDMSWCore_gAppsQuitting_ref())
#define DMProxyForBundle MSBDMSWCore_DMProxyForBundle
#define DMCloseThen MSBDMSWCore_DMCloseThen
#define DMLaunchIntoTile MSBDMSWCore_DMLaunchIntoTile
#define DMWindowedLaunch MSBDMSWCore_DMWindowedLaunch
#define DMOpenApp MSBDMSWCore_DMOpenApp
#define DMTouchscreenSenderID MSBDMSWCore_DMTouchscreenSenderID
#define gNativeWindows (*MSBDMSWCore_gNativeWindows_ref())
#define gNativeActive (*MSBDMSWCore_gNativeActive_ref())
#define gNativeLayer (*MSBDMSWCore_gNativeLayer_ref())
#define kNWBackLevel (*MSBDMSWCore_kNWBackLevel_ref())
#define gNativeRotator (*MSBDMSWCore_gNativeRotator_ref())
#define DMNativeHost MSBDMSWCore_DMNativeHost
#define DMNativeApplyLevel MSBDMSWCore_DMNativeApplyLevel
#define DMNativeActiveApp MSBDMSWCore_DMNativeActiveApp
#define DMNativeSetActive MSBDMSWCore_DMNativeSetActive
#define DMNativeDesktop MSBDMSWCore_DMNativeDesktop
#define DMNativeClamp MSBDMSWCore_DMNativeClamp
#define DMNativeLayoutOneForDesktop MSBDMSWCore_DMNativeLayoutOneForDesktop
#define gDesktop (MSBDDesktopForDisplay(nil))
#define DMDesktopTypingEnd MSBDMSWCore_DMDesktopTypingEnd
#define DMWPDesktopPictureView MSBDMSWCore_DMWPDesktopPictureView
#define MSBDPtrArrivedFromOther MSBDMSWCore_MSBDPtrArrivedFromOther
#define gDMPtrAnyAt (*MSBDMSWCore_gDMPtrAnyAt_ref())
#define DMPtrOtherDisplayAt MSBDMSWCore_DMPtrOtherDisplayAt
#define DMPromptForSide MSBDMSWCore_DMPromptForSide
#define DMHomeAwayPressCovered MSBDMSWCore_DMHomeAwayPressCovered
#define DMHomeAwayLift MSBDMSWCore_DMHomeAwayLift
#define DMHomeAwayPress MSBDMSWCore_DMHomeAwayPress
#define DMMinimizeActiveApp MSBDMSWCore_DMMinimizeActiveApp
#if DEBUG
#define DMNearestObjCMethod MSBDMSWCore_DMNearestObjCMethod
#endif
#if DEBUG
#define DMProbeStack MSBDMSWCore_DMProbeStack
#endif
#define DMCoverSheetShown MSBDMSWCore_DMCoverSheetShown
#define gDMPointerAttached (*MSBDMSWCore_gDMPointerAttached_ref())
#define DMMenuBarHeight MSBDMSWCore_DMMenuBarHeight
#define DMTopLimit MSBDMSWCore_DMTopLimit
#define DMSMMinimizedSet MSBDMSWCore_DMSMMinimizedSet
#define DMSMIsMinimized MSBDMSWCore_DMSMIsMinimized
#define DMSMSetMinimized MSBDMSWCore_DMSMSetMinimized
#define DMSMIdentityOfScreen MSBDMSWCore_DMSMIdentityOfScreen
#define DMSMIsMainIdentity MSBDMSWCore_DMSMIsMainIdentity
#define DMSMStageOf MSBDMSWCore_DMSMStageOf
#define DMSMShownMainStage MSBDMSWCore_DMSMShownMainStage
#define DMSMIPadStageShown MSBDMSWCore_DMSMIPadStageShown
#define DMSMNewEntity MSBDMSWCore_DMSMNewEntity
#define DMSMItemKey MSBDMSWCore_DMSMItemKey
#define DMSMEntityKey MSBDMSWCore_DMSMEntityKey
#define DMSMCardKey MSBDMSWCore_DMSMCardKey
#define DMSMEntityForStageItem MSBDMSWCore_DMSMEntityForStageItem
#define DMSMPlanFitted MSBDMSWCore_DMSMPlanFitted
#define DMSMRequestOnWhole MSBDMSWCore_DMSMRequestOnWhole
#define DMSMNewWindowRoles MSBDMSWCore_DMSMNewWindowRoles
#define DMSMFrontStage MSBDMSWCore_DMSMFrontStage
#define DMSMJoinAttributes MSBDMSWCore_DMSMJoinAttributes
#define DMSMJoinAttributesOn MSBDMSWCore_DMSMJoinAttributesOn
#define DMSMDismissOtherFullScreen MSBDMSWCore_DMSMDismissOtherFullScreen
#define DMSMPolicyOf MSBDMSWCore_DMSMPolicyOf
#define DMSMAttrsFullScreen MSBDMSWCore_DMSMAttrsFullScreen
#define DMSMWindowFrameOfAttrs MSBDMSWCore_DMSMWindowFrameOfAttrs
#define DMSMBringToFront MSBDMSWCore_DMSMBringToFront
#define gSMCards (*MSBDMSWCore_gSMCards_ref())
#define DMSMCardFor MSBDMSWCore_DMSMCardFor
#define DMSMCardHasBar MSBDMSWCore_DMSMCardHasBar
#define DMSMWorkspaceBusy MSBDMSWCore_DMSMWorkspaceBusy
#define DMSMFitMinimizedIn MSBDMSWCore_DMSMFitMinimizedIn
#define DMSMFitTick MSBDMSWCore_DMSMFitTick
#define DMAutoHideSMSlideDrawn MSBDMSWCore_DMAutoHideSMSlideDrawn
#define DMSMStripPresentationEnd MSBDMSWCore_DMSMStripPresentationEnd
#define DMSMNoteRemoving MSBDMSWCore_DMSMNoteRemoving
#define DMSMGoHomeForReal MSBDMSWCore_DMSMGoHomeForReal
#define DMSMHomeStateOf MSBDMSWCore_DMSMHomeStateOf
#define gSMRestoreDone (*MSBDMSWCore_gSMRestoreDone_ref())
#define DMSM17DiagSoon MSBDMSWCore_DMSM17DiagSoon
#define DMTitleRecordMovedView MSBDMSWCore_DMTitleRecordMovedView
#define DMCSRecording MSBDMSWCore_DMCSRecording
#define DMKeepCoveredActive MSBDMSWCore_DMKeepCoveredActive
#endif

#ifdef MSBD_MSW_MODULE_TU
#if DEBUG
MSBD_INTERNAL void DMSpanSample(BOOL start, NSString *what);
#endif
#if DEBUG
MSBD_INTERNAL uint64_t DMTrackpadSenderID(void);
#endif
#if DEBUG
MSBD_INTERNAL void DMPadTouchN(uint64_t sender, const CGPoint *pts, int count, DMTouchPhase phase);
#endif
#if DEBUG
MSBD_INTERNAL void DMSysTouchReady(void (^go)(void));
#endif
extern BOOL gZetsuHiddenForSwitcherFlag;
id DMSMTopAffordanceFor(NSString *bundle);
void DMSMRunAction(UIAction *action, id sender);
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
