// MSBDDesktopNotes.h -- Internal module interface for M12 MSBDDesktopNotes.m (Wave 1 Batch A).
// Public cross-part entry points (MSBDDesktopTouchIsOurs, MSBDDesktopTouchGivenAway,
// MSBDDesktopFollowPage, MSBDDockLevelAfterKeyboard) are declared in ../common/CrossPartAPI.h.
#pragma once
#import <objc/runtime.h>

#import "MSBDSystemUtilities.h"
#include "../common/DriveIconStyle.h"
#include "../common/DesktopWallpaper.h"
#include "../common/DesktopAppCorner.h"

#ifndef MSBD_WP_TOP_DEFINED
#define MSBD_WP_TOP_DEFINED 1
typedef struct { double darkest[3], lightest[3]; } MSBDWPTop;
#endif

@class DMDesktop;
@class DMDesktopItemView;
@class DMFinderItem;
@class DMFDrag;
@class DMFinderWindow;
@protocol DMQuickLookBrowser;

#ifndef MSBD_CORE_MONOLITH_TU
#ifndef MSBD_DMQUICKLOOK_DECLARED
#define MSBD_DMQUICKLOOK_DECLARED 1
@protocol DMQuickLookBrowser <NSObject>
- (NSString *)dm_previewStep:(int)move;
- (void)dm_previewSelect:(NSString *)path;
- (NSArray<NSString *> *)dm_previewPaths;
@optional
- (void)dm_previewClosed;
@end

@interface DMQuickLookWindow : DMNativeWindow
@property (nonatomic, copy) NSString *file;
@property (nonatomic, weak) id<DMQuickLookBrowser> browser;
- (void)dm_show:(NSString *)path;
- (void)dm_follow:(NSString *)path;
@end
#endif

#ifndef MSBD_DMFINDERITEM_DECLARED
#define MSBD_DMFINDERITEM_DECLARED 1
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
@property (nonatomic) BOOL share, asked, told;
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
@property (nonatomic) BOOL ejectShown, overDock, movedAway;
@end

@interface DMFinderWindow (MSBDDesktopBridge)
@property (nonatomic, copy) NSString *path;
- (void)open:(DMFinderItem *)it;
- (void)getInfo:(DMFinderItem *)it;
- (void)newFolder;
- (void)dm_newTextFile;
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths;
- (void)dm_renameWhenListed:(NSString *)path;
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work;
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy;
- (void)dm_trashItems:(NSArray<NSString *> *)paths;
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths;
- (void)dm_putBackItems:(NSArray<NSString *> *)paths;
- (void)dm_deleteItems:(NSArray<NSString *> *)paths;
- (void)fail:(NSError *)e what:(NSString *)what;
- (void)dm_renameItem:(NSString *)path to:(NSString *)name;
- (void)dm_pasteInto:(NSString *)dir;
- (BOOL)dm_canUndo;
- (NSString *)dm_undoTitle;
- (void)dm_undo;
- (void)dm_drivesChanged;
- (void)alertTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then;
@end

@interface DMFinderOpsHost : DMFinderWindow
@property (nonatomic, copy) void (^madeItems)(NSArray<NSString *> *paths);
@end
#endif

#ifndef MSBD_DMDESKTOP_DECLARED
#define MSBD_DMDESKTOP_DECLARED 1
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
- (void)dm_placeAgain;
- (void)dm_cleanUp;
- (BOOL)dm_typingNow;
- (void)dm_typingEnd:(NSString *)why;
#if DEBUG
- (void)dm_debug:(NSString *)spec;
#endif
@end
#endif
#endif

// ---- Explicit Shared-State Seams (M12 module map 2.2: per-display Desktop + DockLevelStack token API) ----
MSBD_INTERNAL DMDesktop *MSBDDesktopForDisplay(NSString *displayKey);
MSBD_INTERNAL void MSBDDesktopSetForDisplay(NSString *displayKey, DMDesktop *desktop);

MSBD_INTERNAL void MSBDDockLevelSetReason(NSString *reason, BOOL on, CGFloat low);
MSBD_INTERNAL BOOL MSBDDockLevelHasReason(NSString *reason);
MSBD_INTERNAL BOOL MSBDDockLevelIsActive(void);

// ---- M12 Module Entry Points ----
MSBD_INTERNAL void MSBDDesktopStartEarly(void);
MSBD_INTERNAL void MSBDDesktopApplyPref(void);
MSBD_INTERNAL void MSBDDesktopApplyPrefs(const void *prefs);
MSBD_INTERNAL void MSBDDesktopAreaChanged(NSString *displayKey);
MSBD_INTERNAL void MSBDDesktopTick(void);
MSBD_INTERNAL UIView *MSBDDesktopFindPageOne(void);

MSBD_INTERNAL BOOL MSBDDesktopIsTyping(void);
MSBD_INTERNAL void MSBDDesktopEndTyping(NSString *why);
MSBD_INTERNAL void MSBDDesktopTypingSwitcherEvent(long long mode);
MSBD_INTERNAL BOOL MSBDDesktopTypingTakes(CGPoint sp, UIScreen *screen);
MSBD_INTERNAL BOOL MSBDDesktopTypingTouch(UITouch *t, BOOL *onGrip);

MSBD_INTERNAL BOOL MSBDDesktopShownAtScreen(CGPoint sp);
MSBD_INTERNAL CGFloat MSBDDesktopWindowLevel(void);
MSBD_INTERNAL BOOL MSBDDesktopHasKeysNow(void);
MSBD_INTERNAL void MSBDDesktopYieldKeys(void);
MSBD_INTERNAL BOOL MSBDKeysLocked(void);   // (MSBDCoreInternal.h: the Lock Screen or the Cover Sheet shows, or the screen is off: no key is ours)
MSBD_INTERNAL void MSBDDesktopKeysForLock(BOOL locked);   // (the desktop's hold on the keyboard while the Lock Screen or the Cover Sheet shows, and after: common/LockedKeys.h)
MSBD_INTERNAL BOOL MSBDDesktopOwnKeyboard(void);
MSBD_INTERNAL BOOL MSBDDesktopPointerTouch(UITouch *t, UIEvent *e);
MSBD_INTERNAL NSString *MSBDDesktopFolderAt(CGPoint sp, UIView **icon);
MSBD_INTERNAL void MSBDDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon);
MSBD_INTERNAL void MSBDKeyboardDockWatch(void);

MSBD_INTERNAL void MSBDDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first);
MSBD_INTERNAL BOOL MSBDDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win);
MSBD_INTERNAL void MSBDDeskVolNoteExpectedEject(NSString *root);
MSBD_INTERNAL BOOL MSBDDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void));
MSBD_INTERNAL void MSBDDeskVolEjectStateChanged(void);

MSBD_INTERNAL void MSBDStickyNotesApplyPref(void);
MSBD_INTERNAL void MSBDStickyEnd(NSString *why);
MSBD_INTERNAL void MSBDStickyFlush(void);
MSBD_INTERNAL void MSBDStickyPutBack(NSString *path, void (^done)(NSError *e));
MSBD_INTERNAL void MSBDStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window);

MSBD_INTERNAL void MSBDWallpaperApplyPref(void);
MSBD_INTERNAL void MSBDWallpaperTick(void);
MSBD_INTERNAL void MSBDWallpaperStartAtLoad(void);
MSBD_INTERNAL void MSBDWallpaperBarBackdropTick(void);
MSBD_INTERNAL BOOL MSBDWallpaperBarBackdrop(UIView *fg, MSBDWPTop *top);
MSBD_INTERNAL UIImageView *MSBDWallpaperDesktopPictureView(void);
MSBD_INTERNAL BOOL MSBDWallpaperIsDarkOn(NSString *displayKey);

MSBD_INTERNAL void MSBDLockFirstPageApplyPref(void);
MSBD_INTERNAL void MSBDLockFirstPagePrependMenuRow(NSMutableArray *items, UIButton *btn);
MSBD_INTERNAL NSArray *MSBDLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn);   // (309: a View menu of the app in front, its rows then Fix View to First Page)
MSBD_INTERNAL void MSBDFinderDesktopViewMenuOpen(UIButton *btn);
#define MSBD_LOCK_FIRST_PAGE_MENU_ROW(items, btn) MSBDLockFirstPagePrependMenuRow((items), (btn))

#if DEBUG
MSBD_INTERNAL void DMKeyboardDockWatchFlag(void);
MSBD_INTERNAL BOOL MSBDLockFirstPageTrigger(NSString *cmd);
MSBD_INTERNAL NSString *MSBDStickyAXDumpValue(UIView *v);
#endif

// ---- Core & Sibling Bridge Functions Consumed by MSBDDesktopNotes.m (hidden cross-TU, transparent in CrashMap) ----
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreDeskAerialStages(void);
MSBD_INTERNAL UIViewController *MSBDCoreDeskAnyContextMenuVC(UIWindow **inWindow);
MSBD_INTERNAL UIColor *MSBDCoreDeskBarWindowTextOn(UIScreen *scr, UIView **stripOut);
MSBD_INTERNAL BOOL MSBDCoreDeskCCPanelLeavesDesktop(void);
MSBD_INTERNAL void MSBDCoreDeskCollectClassNames(UIView *v, int depth, NSMutableArray *out);
MSBD_INTERNAL BOOL MSBDCoreDeskControlCenterActive(void);
MSBD_INTERNAL BOOL MSBDCoreDeskCoverSheetShown(void);
MSBD_INTERNAL int MSBDCoreDeskDockSideNow(CGSize screen);
MSBD_INTERNAL UIScreen *MSBDCoreDeskExternalScreenOf(UIView *v);
MSBD_INTERNAL BOOL MSBDCoreDeskFocusLock18OK(void);
MSBD_INTERNAL BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why);   // (the desktop gave its keys back: the window in front takes them, FrontWindowKeys.h)
MSBD_INTERNAL BOOL MSBDCoreDeskHardwareKeyboardAttached(void);
MSBD_INTERNAL BOOL MSBDCoreDeskIsZetsuWindow(id v);
MSBD_INTERNAL id MSBDCoreDeskKeyboardFocusController(void);
MSBD_INTERNAL BOOL MSBDCoreDeskKeyboardHostIsContainer(UIView *v);
MSBD_INTERNAL UIView *MSBDCoreDeskMakeResizeGrip(void);
MSBD_INTERNAL UIColor *MSBDCoreDeskResizeGripColor(BOOL dark);
MSBD_INTERNAL BOOL MSBDCoreDeskNewOS(void);
MSBD_INTERNAL id MSBDCoreDeskProxyForBundle(NSString *bundleID);
MSBD_INTERNAL BOOL MSBDCoreDeskSBTextInputTypingBut(UIWindow *skip, UIResponder *except);
MSBD_INTERNAL BOOL MSBDCoreDeskSMAttrsFullScreen(id attrs);
MSBD_INTERNAL BOOL MSBDCoreDeskSMFrontIsFullScreen(void);
MSBD_INTERNAL id MSBDCoreDeskSMIdentityOfScreen(UIScreen *sc);
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDCoreDeskSMOpenWindowFrames(void);
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigOfMethod(Method m);
MSBD_INTERNAL NSString *MSBDCoreDeskSMExpect(const char *ret, ...);
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigObj(void);
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigTime(void);
MSBD_INTERNAL NSDictionary *MSBDCoreDeskSMStageItemsMap(id stage);
MSBD_INTERNAL void MSBDCoreDeskSnapInvalidate(void);
MSBD_INTERNAL void MSBDCoreDeskSyncWindowFade(void);
MSBD_INTERNAL CGFloat MSBDCoreDeskTopLimit(void);
MSBD_INTERNAL BOOL MSBDCoreDeskWaitForOwnMenus(NSString *key, dispatch_block_t again);
MSBD_INTERNAL NSHashTable *MSBDCoreDeskBarCopiesTable(void);   // (StatusBar.x gCopies: every status bar copy that has our views)
MSBD_INTERNAL NSHashTable *MSBDCoreDeskAllBarCopiesTable(void);   // (StatusBar.x gAllBarCopies: every status bar copy)
MSBD_INTERNAL BOOL MSBDCoreDeskWatcherStarted(void);
MSBD_INTERNAL BOOL *MSBDCoreDeskHomeMenuOpenPtr(void);
MSBD_INTERNAL UIView *MSBDCoreDeskMenuRotator(void);
MSBD_INTERNAL long long MSBDCoreDeskEnvMode(void);
MSBD_INTERNAL const void *MSBDCoreDeskViewButtonKey(void);
MSBD_INTERNAL const void *MSBDCoreDeskViewLabelKey(void);
MSBD_INTERNAL const void *MSBDCoreDeskViewPillKey(void);
MSBD_INTERNAL CGFloat MSBDCoreDeskMenuWindowLevel(void);

MSBD_INTERNAL BOOL MSBDCoreDeskMSWIsOpen(void);
MSBD_INTERNAL BOOL MSBDCoreDeskMSWOn(void);
MSBD_INTERNAL BOOL MSBDCoreDeskMSWStockOnce(void);
MSBD_INTERNAL void MSBDCoreDeskMSWOurWallChanged(void);
MSBD_INTERNAL CGRect MSBDCoreDeskRStripHomeAreaBeside(CGRect area);
MSBD_INTERNAL BOOL MSBDCoreDeskRStripHomeBandOn(void);

MSBD_INTERNAL CGRect MSBDCoreDeskNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside);
MSBD_INTERNAL BOOL MSBDCoreDeskPointOnOwnKeyboard(CGPoint p);
MSBD_INTERNAL BOOL MSBDCoreDeskViewNearlyScreen(UIView *v);
MSBD_INTERNAL BOOL MSBDCoreDeskTextViewEditKey(UITextView *text, UIKey *key, BOOL editable);
MSBD_INTERNAL void MSBDCoreDeskDrawFolder(CGContextRef c, CGFloat s);
MSBD_INTERNAL id MSBDCoreDeskNativeFocusLock(void);
MSBD_INTERNAL CGRect *MSBDCoreDeskOwnKeyboardFramePtr(void);

MSBD_INTERNAL BOOL MSBDCoreDeskDriveCanEject(void);
MSBD_INTERNAL void MSBDCoreDeskDriveEject(NSString *root, NSString *name);
MSBD_INTERNAL BOOL MSBDCoreDeskDriveEjecting(NSString *root);
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleStored(void);
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleGet(void);
MSBD_INTERNAL void MSBDCoreDeskDriveIconStyleSet(int style);
MSBD_INTERNAL void MSBDCoreDeskDrivePicturesForget(void);
MSBD_INTERNAL UIImage *MSBDCoreDeskDrivePicture(int kind, CGFloat side);

MSBD_INTERNAL BOOL MSBDCoreDeskFDCopies(DMFDrag *d, NSString *dest);
MSBD_INTERNAL void MSBDCoreDeskFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where);
MSBD_INTERNAL void MSBDCoreDeskFDFinish(DMFDrag *d, BOOL ok);
MSBD_INTERNAL BOOL MSBDCoreDeskFDFromFinderWindow(DMFDrag *d);
MSBD_INTERNAL void MSBDCoreDeskFDPlaceTile(DMFDrag *d, CGPoint sp);
MSBD_INTERNAL void MSBDCoreDeskFDRecMove(CFTimeInterval took);
MSBD_INTERNAL int MSBDCoreDeskCrashSkipped(const char *name);   // (common/CrashStep.h MSBDCrashSkipped: one list read per process, kept in StatusBar.x)
MSBD_INTERNAL BOOL MSBDCoreDeskDiagEnabled(void);   // (common/Diag.h: one cache and one write queue per process, kept in StatusBar.x)
MSBD_INTERNAL void MSBDCoreDeskDiagWrite(NSString *name, NSString *text);
MSBD_INTERNAL DMFDrag *MSBDCoreDeskFDCurrent(void);
MSBD_INTERNAL void MSBDCoreDeskFDSetCustomTile(UIView *pic, CGPoint grab);

MSBD_INTERNAL UIImage *MSBDCoreDeskFinderAliasArrow(UIImage *base);
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanChange(NSString *path);
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanWriteInto(NSString *dir);
MSBD_INTERNAL NSString *MSBDCoreDeskFinderDesktopFolder(BOOL make);
MSBD_INTERNAL void MSBDCoreDeskFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp);
MSBD_INTERNAL void MSBDCoreDeskFinderDragMove(CGPoint sp, BOOL option);
MSBD_INTERNAL void MSBDCoreDeskFinderDragEnd(CGPoint sp, BOOL drop, BOOL option);
MSBD_INTERNAL NSDictionary *MSBDCoreDeskFinderDriveInfo(NSString *root);
MSBD_INTERNAL int MSBDCoreDeskFinderDriveKind(NSString *mountPoint);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreDeskFinderDrives(void);
MSBD_INTERNAL NSError *MSBDCoreDeskFinderError(NSString *text);
MSBD_INTERNAL dispatch_queue_t MSBDCoreDeskFinderFileQueue(void);
MSBD_INTERNAL NSString *MSBDCoreDeskFinderFreeName(NSString *dir, NSString *name, NSString *suffix);
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIcon(DMFinderItem *it, CGFloat side);
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIconWithAlias(DMFinderItem *it, CGFloat side);
MSBD_INTERNAL NSArray<DMFinderItem *> *MSBDCoreDeskFinderList(NSString *path, BOOL hidden, NSError **err);
MSBD_INTERNAL void MSBDCoreDeskFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void));
MSBD_INTERNAL void MSBDCoreDeskFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag);
MSBD_INTERNAL UIAction *MSBDCoreDeskFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before);
MSBD_INTERNAL UIMenu *MSBDCoreDeskFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before);
MSBD_INTERNAL NSArray<UIMenuElement *> *MSBDCoreDeskFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w);
MSBD_INTERNAL DMFinderWindow *MSBDCoreDeskFinderOps(void);
MSBD_INTERNAL NSString *MSBDCoreDeskFinderOrigin(NSString *p);
MSBD_INTERNAL NSError *MSBDCoreDeskFinderPrepareTrash(NSString *t);
MSBD_INTERNAL void MSBDCoreDeskFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs);
MSBD_INTERNAL NSString *MSBDCoreDeskFinderReal(NSString *p);
MSBD_INTERNAL void MSBDCoreDeskFinderRefreshFolders(NSSet<NSString *> *dirs);
MSBD_INTERNAL NSError *MSBDCoreDeskFinderRemove(NSString *p);
MSBD_INTERNAL void MSBDCoreDeskFinderSetDesktopPlace(NSString *p, NSString *place);
MSBD_INTERNAL void MSBDCoreDeskFinderSetOrigin(NSString *p, NSString *origin);
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreDeskFinderShareApps(void);
MSBD_INTERNAL void MSBDCoreDeskFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from);
MSBD_INTERNAL void MSBDCoreDeskFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint);
MSBD_INTERNAL BOOL MSBDCoreDeskFinderTaken(NSString *p);
MSBD_INTERNAL const char *MSBDCoreDeskFinderDesktopPlaceAttr(void);
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void));
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpen(NSString *path);
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser);
MSBD_INTERNAL NSUInteger *MSBDCoreDeskFinderAppIconGenPtr(void);
MSBD_INTERNAL void MSBDCoreDeskSetFinderClipboard(NSMutableArray<NSString *> *paths);
typedef NSString *(*MSBDFinderPlaceForFn)(NSString *);
typedef void (*MSBDFinderFoldersChangedFn)(NSSet<NSString *> *);
MSBD_INTERNAL MSBDFinderPlaceForFn *MSBDCoreDeskFinderPlaceForPtr(void);
MSBD_INTERNAL MSBDFinderFoldersChangedFn *MSBDCoreDeskFinderFoldersChangedPtr(void);
