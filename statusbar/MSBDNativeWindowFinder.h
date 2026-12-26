// MSBDNativeWindowFinder.h -- Native Mac windows (DMNativeWindow), Finder, Quick Look, TextEdit, Drive Eject/Style, Dock Trash & iCleaner (Wave 1 M11).
#pragma once

#import "MSBDCoreInternal.h"
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdatomic.h>
#include <sys/mount.h>
#include <sys/xattr.h>
#include <dirent.h>
#include "../common/FinderSort.h"
#include "../common/DriveIconStyle.h"
#include "../common/AboutWindowMove.h"   // (174: a native window of a fixed kind -- resizable / minimizable / movableByWindowBackground -- and About This iPad's)

static const CGFloat kNWTitleH = 30.0;
static const CGFloat kNWCorner = 10.0;
static const CGFloat kNWBackLevel = -1.5;   // above the Home Screen (-2), below every app (0 and up)
static NSString *const kFinderTrash = @"/var/mobile/.Trash";
static const char *const kFinderDesktopPlaceAttr = "com.besiktasliseba.desktop.place";

#ifndef MSBD_DMNATIVEWINDOW_DECLARED
#define MSBD_DMNATIVEWINDOW_DECLARED 1
@interface UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w;
@end

@interface DMNativeWindow : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *appName;             // whose window it is ("Finder"): a fixed key, shown by MSBDShownOwnApp (common/ShownWords.h)
@property (nonatomic, strong, readonly) UIView *titleBar;  // the title bar: subclasses may add their toolbar items to it
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) CGSize minSize;
@property (nonatomic, assign) CGFloat titleBarHeight;      // 30 (a plain title bar); a unified toolbar is taller (Finder: 52)
@property (nonatomic, assign) BOOL fullSizeContent;        // the content reaches under the title bar (a sidebar up to the top, like a Mac's Finder)
@property (nonatomic, assign) BOOL showsTitle;             // the centred title in the title bar (NO when a toolbar shows it)
@property (nonatomic, assign) BOOL documentEdited;         // changes not saved yet: a dark dot in the red light, as on a Mac
@property (nonatomic, assign) CGRect restoreFrame;         // the frame before Zoom filled the desktop (CGRectNull: not zoomed)
@property (nonatomic, copy) void (^onClose)(DMNativeWindow *w);
@property (nonatomic, assign) BOOL dm_wasMinimized;
@property (nonatomic, copy) void (^onActiveChanged)(DMNativeWindow *w, BOOL active);
@property (nonatomic, copy) NSString *layoutName;          // the Window menu's layout it was put in ("left", "right"...): kept after a turn; nil once moved
// (174, 1.8.9.9: our own window of a fixed kind, About This iPad first -- common/AboutWindowMove.h; each default keeps a window as before)
@property (nonatomic, assign) BOOL resizable;                   // YES; NO: no resize grips, Zoom and the sizing layouts do nothing, a turn keeps its size
@property (nonatomic, assign) BOOL minimizable;                 // YES; NO: Minimize does nothing, whichever way it is asked
@property (nonatomic, assign) BOOL movableByWindowBackground;   // NO; YES: a pan anywhere on it moves it (not from a control or content that scrolls)
@property (nonatomic, assign) BOOL drawsOwnFrame;               // NO; YES: the subclass draws the whole window -- the material, title bar, lights, grips
                                                                //  and shadow of ours are not shown
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame;
- (BOOL)dm_takesPoint:(CGPoint)q;                          // (the window, or one of its resize grips, which reach a little outside it)
- (void)show;          // on screen, in front, active
- (void)activate;
- (void)close;
- (void)minimize;
- (void)dm_minimizeNow;
- (BOOL)dm_comesLast;                                      // NO; YES: when the active window goes, any other one of ours is the next active one
- (void)zoom;
- (BOOL)dm_isChrome:(UIView *)v;   // (v is in the title bar or a resize corner)
- (UIView *)dm_titleArea;          // (drawsOwnFrame: the subclass's title area, which moves the window even over content that scrolls; nil: none)
@end

@interface DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then;
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel;
- (BOOL)hasSheet;
@end
#endif

@interface DMNativeKeyView : UIView
@end

@interface DMNativeSheet : UIView <UITextFieldDelegate>
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UITextField *field;
@property (nonatomic, copy) void (^then)(NSString *text);
@property (nonatomic, copy) void (^cancelled)(void);
@property (nonatomic, weak) UIResponder *restoreFocus;
@property (nonatomic) BOOL axSingle;
- (void)dm_cancel;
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

@protocol DMQuickLookBrowser <NSObject>
- (NSString *)dm_previewStep:(int)move;
- (void)dm_previewSelect:(NSString *)path;
- (NSArray<NSString *> *)dm_previewPaths;
@optional
- (void)dm_previewClosed;
@end

@interface DMQuickLookWindow : DMNativeWindow <QLPreviewControllerDataSource, UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *file;
@property (nonatomic, weak) id<DMQuickLookBrowser> browser;
- (void)dm_show:(NSString *)path;
- (void)dm_follow:(NSString *)path;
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
- (BOOL)dm_canCompressSelected; - (void)dm_compressSelected;
- (void)dm_emptyTrashNow;
- (void)dm_setIcons:(BOOL)icons; - (BOOL)dm_showsHidden; - (void)dm_toggleHidden;
- (MSBDSortChoice)dm_sort;
- (void)dm_sortBy:(int)key;
- (void)dm_sortAgain;
- (void)dm_setSort:(MSBDSortChoice)c; - (void)dm_applySort:(MSBDSortChoice)c; - (void)dm_showSort;
- (void)dm_resortKeepingPlace:(BOOL)keep; - (void)dm_resortSoon; - (void)dm_sortSizesSoon;
- (NSArray<UIKeyCommand *> *)dm_keyCommands;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)refresh;
- (void)dm_drivesChanged;
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work;
- (NSString *)dm_folderAtScreenPoint:(CGPoint)sp;
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy;
- (void)dm_trashItems:(NSArray<NSString *> *)paths;
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths;
- (void)dm_putBackItems:(NSArray<NSString *> *)paths;
- (void)dm_deleteItems:(NSArray<NSString *> *)paths;
- (void)fail:(NSError *)e what:(NSString *)what;
- (void)alertTitle:(NSString *)t message:(NSString *)m field:(NSString *)fieldText action:(NSString *)a destructive:(BOOL)d then:(void (^)(NSString *text))then;
- (void)dm_renameItem:(NSString *)path to:(NSString *)name;
- (void)dm_pasteInto:(NSString *)dir;
- (BOOL)dm_canUndo; - (NSString *)dm_undoTitle; - (void)dm_undo;
- (BOOL)dm_canWriteHere; - (BOOL)dm_canChangeSelection;
- (void)dm_keyCopy:(id)k; - (void)dm_keyPaste:(id)k; - (void)dm_keyFind:(id)k;
- (void)dm_reloadSidebar;
- (void)dm_sideMenuForDrive:(NSString *)root at:(CGPoint)sp;
#if DEBUG
- (void)dm_openNamed:(NSString *)name;
- (void)dm_toggleView;
- (void)dm_debugDo:(NSString *)spec;
- (void)dm_dump;
- (void)dm_shareNamed:(NSString *)name;
#endif
@end

@interface DMFinderWindow (Edit)   // (FinderEdit.h)
- (BOOL)dm_canRedo; - (NSString *)dm_redoTitle; - (void)dm_redo;
- (BOOL)dm_canMoveHere; - (void)dm_moveHere;
- (BOOL)dm_canGroup; - (void)dm_groupSelected;
- (void)dm_renameManySelected;
- (BOOL)dm_canMakeAlias; - (void)dm_makeAliases;
- (BOOL)dm_canShowOriginal; - (void)dm_showOriginal;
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
@property (nonatomic, copy) NSData *desc;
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

@interface DMFinderOpsHost : DMFinderWindow
@property (nonatomic, copy) void (^madeItems)(NSArray<NSString *> *paths);
@end

@interface DMTextWindow : DMNativeWindow <UITextViewDelegate>
@property (nonatomic, copy) NSString *file;
- (instancetype)initWithFile:(NSString *)path text:(NSString *)text encoding:(NSStringEncoding)enc bom:(BOOL)bom editable:(BOOL)editable;
- (void)dm_save;
#if DEBUG
- (void)dm_debugType:(NSString *)s; - (NSString *)dm_debugState;
#endif
@end

typedef void (*MSBDFinderDesktopFoldersChangedFn)(NSSet<NSString *> *folders);
typedef NSString *(*MSBDFinderDesktopPlaceForFn)(NSString *path);

// ---- Module interface (Wave 1: the functions StatusBar.x calls today; the map's displayKey API comes with its callers) ----
MSBD_INTERNAL void MSBDFinderApplyPref(void);

// ---- Explicit encapsulated state accessors (replacing 19 former monolith statics) ----
MSBD_INTERNAL UIWindow *__strong *MSBDNativeLayerPtr(void);
MSBD_INTERNAL UIView *__strong *MSBDNativeRotatorPtr(void);
MSBD_INTERNAL UIWindow *__strong *MSBDNativePinnedLayerPtr(void);
MSBD_INTERNAL UIView *__strong *MSBDNativePinnedRotatorPtr(void);
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> *__strong *MSBDNativeWindowsPtr(void);
MSBD_INTERNAL DMNativeWindow *__strong *MSBDNativeActivePtr(void);
MSBD_INTERNAL NSString *__strong *MSBDNativeFrontAtActivationPtr(void);
MSBD_INTERNAL CFTimeInterval *MSBDNativeActivatedAtPtr(void);
MSBD_INTERNAL BOOL *MSBDNativeAwayPtr(void);
MSBD_INTERNAL id __strong *MSBDNativeFocusLockPtr(void);
MSBD_INTERNAL BOOL *MSBDNativeLastHitChromePtr(void);
MSBD_INTERNAL BOOL *MSBDFinderOnPtr(void);
MSBD_INTERNAL DMFDrag *__strong *MSBDFinderDragPtr(void);
MSBD_INTERNAL UIView *__strong *MSBDFinderCustomTilePtr(void);
MSBD_INTERNAL CGPoint *MSBDFinderCustomGrabPtr(void);
MSBD_INTERNAL NSUInteger *MSBDFinderAppIconGenPtr(void);
MSBD_INTERNAL NSMutableArray<NSString *> *__strong *MSBDFinderClipboardPtr(void);
MSBD_INTERNAL MSBDFinderDesktopFoldersChangedFn *MSBDFinderDesktopFoldersChangedPtr(void);
MSBD_INTERNAL MSBDFinderDesktopPlaceForFn *MSBDFinderDesktopPlaceForPtr(void);
MSBD_INTERNAL int *MSBDDriveIconStylePtr(void);
MSBD_INTERNAL NSInteger *MSBDNativeOurPasteChangeCountPtr(void);
MSBD_INTERNAL void MSBDNativeNoteOwnPasteboardCopy(void);
MSBD_INTERNAL CGRect *MSBDNativeOwnKeyboardFramePtr(void);
MSBD_INTERNAL _Atomic int *MSBDNativeScrollTurnPtr(void);
MSBD_INTERNAL _Atomic int *MSBDNativePinnedScrollTurnPtr(void);

// ---- Cross-module M11 entry points for Desktop / Switcher / Menus / Hooks ----
MSBD_INTERNAL void MSBDNativeDrawMacFolder(CGContextRef c, CGFloat s);
MSBD_INTERNAL int MSBDDriveIconStyleStored(void);
MSBD_INTERNAL void MSBDDrivePicturesForget(void);
MSBD_INTERNAL UIImage *MSBDDrivePictureInStyle(int kind, CGFloat side, int style);
MSBD_INTERNAL UIImage *MSBDDrivePicture(int kind, CGFloat side);
MSBD_INTERNAL int MSBDDriveMediumRemovable(NSString *from);

MSBD_INTERNAL id MSBDNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e);
MSBD_INTERNAL UIWindow *MSBDNativeEnsureLayer(void);
MSBD_INTERNAL void MSBDNativeUpdateRotationNow(void);
MSBD_INTERNAL UIView *MSBDNativeHost(void);
MSBD_INTERNAL CGFloat MSBDNativeFrontLevel(void);
MSBD_INTERNAL void MSBDNativeApplyLevel(void);
MSBD_INTERNAL void MSBDNativeSyncTextEffectsLevel(void);
MSBD_INTERNAL DMNativeWindow *MSBDNativeActiveApp(void);
MSBD_INTERNAL BOOL MSBDNativeAnyActive(void);
MSBD_INTERNAL NSString *MSBDNativeLightsToken(void);
MSBD_INTERNAL void MSBDNativeSetActive(DMNativeWindow *w);
MSBD_INTERNAL void MSBDNativeStepBack(NSString *why);
MSBD_INTERNAL void MSBDNativeBringAllToFront(DMNativeWindow *active);
MSBD_INTERNAL UIWindow *MSBDNativeWindowTaking(CGPoint p, CGFloat aboveLevel);
MSBD_INTERNAL DMNativeWindow *MSBDNativeWindowAtScreenPoint(CGPoint p);
MSBD_INTERNAL DMNativeWindow *MSBDNativeWindowForTouch(UITouch *t, BOOL *onChrome);
MSBD_INTERNAL BOOL MSBDNativeViewNearlyScreen(UIView *v);
MSBD_INTERNAL UIView *MSBDNativeKeyboardWindowHit(UIWindow *w, CGPoint wp);
MSBD_INTERNAL BOOL MSBDNativePointOnOwnKeyboard(CGPoint p);
MSBD_INTERNAL BOOL MSBDNativePointOnKeyboardOf(CGPoint p, UIScreen *screen);
MSBD_INTERNAL void MSBDNativeNotePress(UIEvent *e);
MSBD_INTERNAL void MSBDNativeTouchBegan(UITouch *t);
MSBD_INTERNAL CGRect MSBDNativeClamp(CGRect f, CGSize minSize);
MSBD_INTERNAL CGRect MSBDNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside);
MSBD_INTERNAL BOOL MSBDNativeHandlePress(UIPress *p);
MSBD_INTERNAL BOOL MSBDNativeWindowKeys(DMNativeWindow *w, UIKey *key);
MSBD_INTERNAL void MSBDNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk);
MSBD_INTERNAL void MSBDNativeLayoutForDesktop(BOOL log);
MSBD_INTERNAL void MSBDNativeFocus(BOOL take);
MSBD_INTERNAL BOOL MSBDKeysLocked(void);   // (MSBDCoreInternal.h: the Lock Screen or the Cover Sheet shows, or the screen is off: no key is ours)
MSBD_INTERNAL void MSBDNativeKeysForLock(BOOL locked);   // (the active window's hold on the keyboard while the Lock Screen or the Cover Sheet shows, and after: common/LockedKeys.h)

MSBD_INTERNAL NSString *MSBDFinderNorm(NSString *p);
MSBD_INTERNAL NSString *MSBDFinderReal(NSString *p);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderDrives(void);
MSBD_INTERNAL NSDictionary *MSBDFinderDriveInfo(NSString *root);
MSBD_INTERNAL NSString *MSBDFinderOnMyIPad(void);
MSBD_INTERNAL NSSet<NSString *> *MSBDFinderHiddenApps(void);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderAppFoldersScan(void);
MSBD_INTERNAL NSString *MSBDFinderDesktopFolder(BOOL make);
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderSidebar(void);
MSBD_INTERNAL BOOL MSBDFinderInOwnTrash(NSString *p);
MSBD_INTERNAL BOOL MSBDFinderCanChange(NSString *path);
MSBD_INTERNAL BOOL MSBDFinderCanWriteInto(NSString *dir);
MSBD_INTERNAL NSArray<DMFinderItem *> *MSBDFinderList(NSString *path, BOOL hidden, NSError **err);
MSBD_INTERNAL int MSBDFinderDriveKind(NSString *mountPoint);
MSBD_INTERNAL UIImage *MSBDFinderIcon(DMFinderItem *it, CGFloat side);
MSBD_INTERNAL UIImage *MSBDFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void));
MSBD_INTERNAL UIImage *MSBDFinderAliasArrow(UIImage *base);
MSBD_INTERNAL UIImage *MSBDFinderIconWithAlias(DMFinderItem *it, CGFloat side);
MSBD_INTERNAL void MSBDFinderSortChanged(void);
MSBD_INTERNAL BOOL MSBDFinderTaken(NSString *p);
MSBD_INTERNAL NSString *MSBDFinderFreeName(NSString *dir, NSString *name, NSString *suffix);
MSBD_INTERNAL void MSBDFinderQuickLookProbe(void);
MSBD_INTERNAL void MSBDFinderQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser);
MSBD_INTERNAL void MSBDFinderQuickLookOpen(NSString *path);
MSBD_INTERNAL BOOL MSBDFinderPictureInMenuWindow(void);
MSBD_INTERNAL void MSBDFinderDropCascadeStyleFollow(void);   // (261: the nested folder menus follow a Light / Dark switch, the watcher's tick)
MSBD_INTERNAL NSURL *MSBDFinderContainer(NSString *bundle);
MSBD_INTERNAL BOOL MSBDFinderFromFinderWindow(DMFDrag *d);
MSBD_INTERNAL void MSBDFinderPlaceTile(DMFDrag *d, CGPoint sp);
MSBD_INTERNAL UIView *MSBDFinderDownloadsIconAt(CGPoint sp);
MSBD_INTERNAL NSString *MSBDFinderIconFolder(UIView *icon);
MSBD_INTERNAL void MSBDFinderRecMove(CFTimeInterval took);
MSBD_INTERNAL void MSBDFinderFinishDrag(DMFDrag *d, BOOL ok);
MSBD_INTERNAL void MSBDFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp);
MSBD_INTERNAL BOOL MSBDFinderCopies(DMFDrag *d, NSString *dest);
MSBD_INTERNAL void MSBDFinderDragMove(CGPoint sp, BOOL option);
MSBD_INTERNAL void MSBDFinderDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where);
MSBD_INTERNAL void MSBDFinderDragEnd(CGPoint sp, BOOL drop, BOOL option);
MSBD_INTERNAL void MSBDFinderTestDragTo(NSString *spec);
MSBD_INTERNAL NSArray<NSString *> *MSBDFinderShareApps(void);
MSBD_INTERNAL void MSBDFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from);
MSBD_INTERNAL UIAction *MSBDFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before);
MSBD_INTERNAL UIMenu *MSBDFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before);
MSBD_INTERNAL NSArray<UIMenuElement *> *MSBDFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w);
MSBD_INTERNAL void MSBDFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag);
MSBD_INTERNAL void MSBDFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint);
MSBD_INTERNAL dispatch_queue_t MSBDFinderFileQueue(void);
MSBD_INTERNAL void MSBDFinderSetOrigin(NSString *p, NSString *origin);
MSBD_INTERNAL NSString *MSBDFinderOrigin(NSString *p);
MSBD_INTERNAL void MSBDFinderSetDesktopPlace(NSString *p, NSString *place);
MSBD_INTERNAL NSError *MSBDFinderError(NSString *text);
MSBD_INTERNAL NSError *MSBDFinderPrepareTrash(NSString *t);
MSBD_INTERNAL NSError *MSBDFinderRemove(NSString *p);
MSBD_INTERNAL void MSBDFinderRefreshFolders(NSSet<NSString *> *dirs);
MSBD_INTERNAL void MSBDFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs);
MSBD_INTERNAL void MSBDFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void));
MSBD_INTERNAL DMFinderWindow *MSBDFinderOps(void);
MSBD_INTERNAL DMFinderWindow *MSBDFinderFront(void);
MSBD_INTERNAL DMFinderWindow *MSBDFinderFrontOnDisplay(void);   // (the Finder window in front on another display's desktop, or nil)
MSBD_INTERNAL BOOL MSBDFinderNamedInBar(void);
MSBD_INTERNAL BOOL MSBDFinderMenuCanAct(DMFinderWindow *f);
MSBD_INTERNAL DMFinderWindow *MSBDFinderMenuWindow(void);
MSBD_INTERNAL void MSBDFinderOpenLegacy(NSString *path, BOOL newWindow);
MSBD_INTERNAL void MSBDFinderDockInit(void);

MSBD_INTERNAL void MSBDFinderICleanRespring(NSString *line);
MSBD_INTERNAL void MSBDFinderICleanAfterTick(void);

MSBD_INTERNAL BOOL MSBDFinderFFOpenDockFolder(id icon, NSString *what);
MSBD_INTERNAL id MSBDFinderFFMenuFolder(UIView *iconView);
MSBD_INTERNAL UIMenu *MSBDFinderFFMenuWithRow(UIMenu *m, id folderIcon);
MSBD_INTERNAL NSArray<DMRow *> *MSBDFinderFFRows(id jbIcon);
MSBD_INTERNAL void MSBDFinderFFDebugMenu(UIMenu *m, UIView *iconView);
MSBD_INTERNAL BOOL MSBDFinderFFTrigger(NSString *cmd);

MSBD_INTERNAL BOOL MSBDFinderTextViewEditKey(UITextView *text, UIKey *key, BOOL editable);
MSBD_INTERNAL BOOL MSBDFinderTextWindowOpen(NSString *path, dispatch_block_t otherwise);

MSBD_INTERNAL BOOL MSBDDriveCanEject(void);
MSBD_INTERNAL BOOL MSBDDriveEjecting(NSString *root);
MSBD_INTERNAL void MSBDDriveEject(NSString *root, NSString *name);
MSBD_INTERNAL NSArray *MSBDDriveEjectMenuWith(NSArray *items, DMFinderWindow *f);

MSBD_INTERNAL void MSBDDockTrashApplyPref(void);
MSBD_INTERNAL void MSBDDockTrashTest(NSString *spec);

#ifdef MSBD_CORE_MONOLITH_TU
// ---- Zero-overhead shims for untouched sibling headers still included in StatusBar.x during Wave 1 ----
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativePinnedLayer (*MSBDNativePinnedLayerPtr())
#define gNativePinnedRotator (*MSBDNativePinnedRotatorPtr())
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeActive (*MSBDNativeActivePtr())
#define gNativeFrontAtActivation (*MSBDNativeFrontAtActivationPtr())
#define gNativeActivatedAt (*MSBDNativeActivatedAtPtr())
#define gNativeAway (*MSBDNativeAwayPtr())
#define gNativeFocusLock (*MSBDNativeFocusLockPtr())
#define gNativeLastHitChrome (*MSBDNativeLastHitChromePtr())
#define gFinderOn (*MSBDFinderOnPtr())
#define gFD (*MSBDFinderDragPtr())
#define gFDCustomTile (*MSBDFinderCustomTilePtr())
#define gFDCustomGrab (*MSBDFinderCustomGrabPtr())
#define gFinderAppIconGen (*MSBDFinderAppIconGenPtr())
#define gFinderClipboard (*MSBDFinderClipboardPtr())
#define gFinderDesktopFoldersChanged (*MSBDFinderDesktopFoldersChangedPtr())
#define gFinderDesktopPlaceFor (*MSBDFinderDesktopPlaceForPtr())
#define gDriveIconStyle (*MSBDDriveIconStylePtr())
#define gDMOurPasteChangeCount (*MSBDNativeOurPasteChangeCountPtr())
#define gOwnKeyboardFrame (*MSBDNativeOwnKeyboardFramePtr())
#define gDMNativeScrollTurn (*MSBDNativeScrollTurnPtr())
#define gDMNativePinnedScrollTurn (*MSBDNativePinnedScrollTurnPtr())

#define DMDesktopDrawFolder MSBDNativeDrawMacFolder
static inline int DMDriveIconStyleStored(void) { return MSBDDriveIconStyleStored(); }
static inline void DMDrivePicturesForget(void) { MSBDDrivePicturesForget(); }
static inline UIImage *DMDrivePictureInStyle(int kind, CGFloat side, int style) { return MSBDDrivePictureInStyle(kind, side, style); }
static inline UIImage *DMDrivePicture(int kind, CGFloat side) { return MSBDDrivePicture(kind, side); }
static inline int DMDriveMediumRemovable(NSString *from) { return MSBDDriveMediumRemovable(from); }

static inline BOOL DMNativeMayOpen(NSString *what) { return MSBDNativeMayOpen(what); }
static inline id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return MSBDNativeLayerHitTest(self, _cmd, p, e); }
static inline UIWindow *DMNativeLayer(void) { return MSBDNativeEnsureLayer(); }
static inline void DMNativeUpdateRotation(void) { MSBDNativeUpdateRotationNow(); }
static inline void DMFinderApplyPref(void) { MSBDFinderApplyPref(); }
static inline UIView *DMNativeHost(void) { return MSBDNativeHost(); }
static inline CGFloat DMNativeFrontLevel(void) { return MSBDNativeFrontLevel(); }
static inline void DMNativeApplyLevel(void) { MSBDNativeApplyLevel(); }
static inline void DMNativeSyncTextEffectsLevel(void) { MSBDNativeSyncTextEffectsLevel(); }
static inline DMNativeWindow *DMNativeActiveApp(void) { return MSBDNativeActiveApp(); }
static inline BOOL DMNativeAnyActive(void) { return MSBDNativeAnyActive(); }
static inline NSString *DMNativeLightsToken(void) { return MSBDNativeLightsToken(); }
static inline void DMNativeSetActive(DMNativeWindow *w) { MSBDNativeSetActive(w); }
static inline void DMNativeStepBack(NSString *why) { MSBDNativeStepBack(why); }
static inline void DMNativeBringAllToFront(DMNativeWindow *active) { MSBDNativeBringAllToFront(active); }
static inline UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) { return MSBDNativeWindowTaking(p, aboveLevel); }
static inline DMNativeWindow *DMNativeWindowAtScreenPoint(CGPoint p) { return MSBDNativeWindowAtScreenPoint(p); }
static inline DMNativeWindow *DMNativeWindowForTouch(UITouch *t, BOOL *onChrome) { return MSBDNativeWindowForTouch(t, onChrome); }
static inline BOOL DMViewNearlyScreen(UIView *v) { return MSBDNativeViewNearlyScreen(v); }
static inline UIView *DMKeyboardWindowHit(UIWindow *w, CGPoint wp) { return MSBDNativeKeyboardWindowHit(w, wp); }
static inline BOOL DMPointOnOwnKeyboard(CGPoint p) { return MSBDNativePointOnOwnKeyboard(p); }
static inline void DMNativeNotePress(UIEvent *e) { MSBDNativeNotePress(e); }
static inline void DMNativeTouchBegan(UITouch *t) { MSBDNativeTouchBegan(t); }
static inline CGRect DMNativeDesktop(void) { return MSBDNativeDesktop(); }
static inline CGRect DMNativeClamp(CGRect f, CGSize minSize) { return MSBDNativeClamp(f, minSize); }
static inline CGRect DMNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) { return MSBDNativeResized(start, d, tag, minSize, desk, inside); }
static inline BOOL DMNativeHandlePress(UIPress *p) { return MSBDNativeHandlePress(p); }
static inline BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key) { return MSBDNativeWindowKeys(w, key); }
static inline void DMNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk) { MSBDNativeLayoutOneForDesktop(w, desk); }
static inline void DMNativeLayoutForDesktop(BOOL log) { MSBDNativeLayoutForDesktop(log); }
static inline void DMNativeFocus(BOOL take) { MSBDNativeFocus(take); }

static inline NSString *DMFinderNorm(NSString *p) { return MSBDFinderNorm(p); }
static inline NSString *DMFinderReal(NSString *p) { return MSBDFinderReal(p); }
static inline NSArray<NSDictionary *> *DMFinderDrives(void) { return MSBDFinderDrives(); }
static inline NSDictionary *DMFinderDriveInfo(NSString *root) { return MSBDFinderDriveInfo(root); }
static inline NSString *DMFinderOnMyIPad(void) { return MSBDFinderOnMyIPad(); }
static inline NSSet<NSString *> *DMFinderHiddenApps(void) { return MSBDFinderHiddenApps(); }
static inline NSArray<NSDictionary *> *DMFinderAppFoldersScan(void) { return MSBDFinderAppFoldersScan(); }
static inline NSString *DMFinderDesktopFolder(BOOL make) { return MSBDFinderDesktopFolder(make); }
static inline NSArray<NSDictionary *> *DMFinderSidebar(void) { return MSBDFinderSidebar(); }
static inline BOOL DMFinderInOwnTrash(NSString *p) { return MSBDFinderInOwnTrash(p); }
static inline BOOL DMFinderCanChange(NSString *path) { return MSBDFinderCanChange(path); }
static inline BOOL DMFinderCanWriteInto(NSString *dir) { return MSBDFinderCanWriteInto(dir); }
static inline NSArray<DMFinderItem *> *DMFinderList(NSString *path, BOOL hidden, NSError **err) { return MSBDFinderList(path, hidden, err); }
static inline int DMFinderDriveKind(NSString *mountPoint) { return MSBDFinderDriveKind(mountPoint); }
static inline UIImage *DMFinderIcon(DMFinderItem *it, CGFloat side) { return MSBDFinderIcon(it, side); }
static inline UIImage *DMFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void)) { return MSBDFinderThumb(it, side, done); }
static inline UIImage *DMFinderAliasArrow(UIImage *base) { return MSBDFinderAliasArrow(base); }
static inline UIImage *DMFinderIconWithAlias(DMFinderItem *it, CGFloat side) { return MSBDFinderIconWithAlias(it, side); }
static inline void DMFinderSortChanged(void) { MSBDFinderSortChanged(); }
static inline BOOL DMFinderTaken(NSString *p) { return MSBDFinderTaken(p); }
static inline NSString *DMFinderFreeName(NSString *dir, NSString *name, NSString *suffix) { return MSBDFinderFreeName(dir, name, suffix); }
static inline void DMQuickLookProbe(void) { MSBDFinderQuickLookProbe(); }
static inline void DMQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) { MSBDFinderQuickLookOpenFrom(path, browser); }
static inline void DMQuickLookOpen(NSString *path) { MSBDFinderQuickLookOpen(path); }
static inline BOOL DMFDPictureInMenuWindow(void) { return MSBDFinderPictureInMenuWindow(); }
static inline NSURL *DMFDContainer(NSString *bundle) { return MSBDFinderContainer(bundle); }
static inline BOOL DMFDFromFinderWindow(DMFDrag *d) { return MSBDFinderFromFinderWindow(d); }
static inline void DMFDPlaceTile(DMFDrag *d, CGPoint sp) { MSBDFinderPlaceTile(d, sp); }
static inline UIView *DMFDDownloadsIconAt(CGPoint sp) { return MSBDFinderDownloadsIconAt(sp); }
static inline NSString *DMFDIconFolder(UIView *icon) { return MSBDFinderIconFolder(icon); }
static inline void DMFDRecMove(CFTimeInterval took) { MSBDFinderRecMove(took); }
static inline void DMFDFinish(DMFDrag *d, BOOL ok) { MSBDFinderFinishDrag(d, ok); }
static inline void DMFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp) { MSBDFinderDragBegin(from, items, sp); }
static inline BOOL DMFDCopies(DMFDrag *d, NSString *dest) { return MSBDFinderCopies(d, dest); }
static inline void DMFinderDragMove(CGPoint sp, BOOL option) { MSBDFinderDragMove(sp, option); }
static inline void DMFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) { MSBDFinderDropInto(d, dest, host, where); }
static inline void DMFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) { MSBDFinderDragEnd(sp, drop, option); }
static inline void DMFinderTestDragTo(NSString *spec) { MSBDFinderTestDragTo(spec); }
static inline NSArray<NSString *> *DMFinderShareApps(void) { return MSBDFinderShareApps(); }
static inline void DMFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from) { MSBDFinderShareTo(items, bundle, from); }
static inline UIAction *DMFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return MSBDFinderInstallAction(it, w, before); }
static inline UIMenu *DMFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return MSBDFinderOpenWithMenu(it, w, before); }
static inline NSArray<UIMenuElement *> *DMFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w) { return MSBDFinderCompressRows(items, w); }
static inline void DMFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) { MSBDFinderMenuPanel(o, rows, anchor, beside, tag); }
static inline void DMFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint) { MSBDFinderShowMenuIn(host, menu, screenPoint); }
static inline dispatch_queue_t DMFinderFileQueue(void) { return MSBDFinderFileQueue(); }
static inline void DMFinderSetOrigin(NSString *p, NSString *origin) { MSBDFinderSetOrigin(p, origin); }
static inline NSString *DMFinderOrigin(NSString *p) { return MSBDFinderOrigin(p); }
static inline void DMFinderSetDesktopPlace(NSString *p, NSString *place) { MSBDFinderSetDesktopPlace(p, place); }
static inline NSError *DMFinderError(NSString *text) { return MSBDFinderError(text); }
static inline NSError *DMFinderPrepareTrash(NSString *t) { return MSBDFinderPrepareTrash(t); }
static inline NSError *DMFinderRemove(NSString *p) { return MSBDFinderRemove(p); }
static inline void DMFinderRefreshFolders(NSSet<NSString *> *dirs) { MSBDFinderRefreshFolders(dirs); }
static inline void DMFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) { MSBDFinderPushUndo(kind, what, pairs); }
static inline void DMFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) { MSBDFinderLooseSheet(title, message, action, destructive, then, cancel); }
static inline DMFinderWindow *DMFinderOps(void) { return MSBDFinderOps(); }
static inline DMFinderWindow *DMFinderFront(void) { return MSBDFinderFront(); }
static inline BOOL DMFinderNamedInBar(void) { return MSBDFinderNamedInBar(); }
static inline BOOL DMFinderMenuCanAct(DMFinderWindow *f) { return MSBDFinderMenuCanAct(f); }
static inline DMFinderWindow *DMFinderMenuWindow(void) { return MSBDFinderMenuWindow(); }
static inline void DMFinderOpen(NSString *path, BOOL newWindow) { MSBDFinderOpenLegacy(path, newWindow); }
static inline void DMFinderDockInit(void) { MSBDFinderDockInit(); }

static inline void DMFinderICleanRespring(NSString *line) { MSBDFinderICleanRespring(line); }
static inline void DMFinderICleanAfterTick(void) { MSBDFinderICleanAfterTick(); }

static inline BOOL DMFFOpenDockFolder(id icon, NSString *what) { return MSBDFinderFFOpenDockFolder(icon, what); }
static inline id DMFFMenuFolder(UIView *iconView) { return MSBDFinderFFMenuFolder(iconView); }
static inline UIMenu *DMFFMenuWithRow(UIMenu *m, id folderIcon) { return MSBDFinderFFMenuWithRow(m, folderIcon); }
static inline NSArray<DMRow *> *DMFFRows(id jbIcon) { return MSBDFinderFFRows(jbIcon); }
static inline void DMFFDebugMenu(UIMenu *m, UIView *iconView) { MSBDFinderFFDebugMenu(m, iconView); }
static inline BOOL DMFFTrigger(NSString *cmd) { return MSBDFinderFFTrigger(cmd); }

static inline BOOL DMTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) { return MSBDFinderTextViewEditKey(text, key, editable); }
static inline BOOL DMTextWindowOpen(NSString *path, dispatch_block_t otherwise) { return MSBDFinderTextWindowOpen(path, otherwise); }

static inline BOOL DMDriveCanEject(void) { return MSBDDriveCanEject(); }
static inline BOOL DMDriveEjecting(NSString *root) { return MSBDDriveEjecting(root); }
static inline void DMDriveEject(NSString *root, NSString *name) { MSBDDriveEject(root, name); }
static inline NSArray *DMDriveEjectMenuWith(NSArray *items, DMFinderWindow *f) { return MSBDDriveEjectMenuWith(items, f); }

static inline void DMDockTrashApplyPref(void) { MSBDDockTrashApplyPref(); }
static inline void DMDockTrashTest(NSString *spec) { MSBDDockTrashTest(spec); }
#endif /* MSBD_CORE_MONOLITH_TU */

#ifdef MSBD_M11_UNIT_TEST
enum { kMSBDTestFSMDivider = 0, kMSBDTestFSMOpen, kMSBDTestFSMQuickLook, kMSBDTestFSMEnclosing, kMSBDTestFSMInfo, kMSBDTestFSMRename, kMSBDTestFSMShare, kMSBDTestFSMTrash };
enum { kMSBDTestFSMDir = 1, kMSBDTestFSMApp = 2, kMSBDTestFSMCloud = 4, kMSBDTestFSMCanChange = 8, kMSBDTestFSMShareApps = 16 };

extern int (*gMSBDTestGuardActionFn)(void);
extern const char *gMSBDTestGuardRecordPath;
extern void (*gMSBDTestDrawFolderObserver)(void);
extern void (*gMSBDTestNativeFocusFn)(BOOL take);
extern id (*gMSBDTestICleanReadFn)(void);
extern void (*gMSBDTestICleanWriteFn)(NSDictionary *rec);
extern double (*gMSBDTestICleanNowFn)(void);
extern BOOL (*gMSBDTestICleanCrashFn)(double since);
extern void (*gMSBDTestICleanPanelFn)(int state, NSString *text, BOOL offerRespring);
extern int gMSBDTestICleanPid;
extern int (*gMSBDTestClonefileFn)(const char *src, const char *dst, uint32_t flags);
extern BOOL (*gMSBDTestCoordinatedFn)(NSString *path);
extern void (*gMSBDTestCopiedFn)(void);
extern int gMSBDTestWrittenOut;
extern int gMSBDTestJobs;
extern void (*gMSBDTestShowMenuFn)(UIMenu *menu, CGPoint sp);
extern int gMSBDTestDriveCanEject;
extern int gMSBDTestFinderPrefOverride;
extern BOOL gMSBDTestFinderAlwaysWritable;
extern BOOL gMSBDTestDisableOpenWith;
extern BOOL gMSBDTestSkipOpenWithIndex;
extern BOOL gMSBDTestIdentitySort;
extern NSArray<DMFinderItem *> *(*gMSBDTestFinderListFn)(NSString *path, BOOL hidden, NSError **err);
extern DMFinderItem *(*gMSBDTestFinderItemForFn)(NSString *path);
extern UIImage *(*gMSBDTestFinderThumbFn)(DMFinderItem *it, CGFloat side, void (^done)(void));
extern NSArray<NSDictionary *> *(*gMSBDTestDriveTargetsFn)(DMFinderWindow *f);
extern void (*gMSBDTestDriveEjectWinFn)(DMFinderWindow *f);

NSString *MSBDTestFinderBundleApp(NSString *container);
NSString *MSBDTestFinderIPAFileName(NSString *appName, NSString *version);
NSString *MSBDTestFinderIPAAppName(NSDictionary *info, NSString *appPath, NSString *shown);
NSString *MSBDTestFinderIPAVersion(NSDictionary *info);
NSArray<NSString *> *MSBDTestFinderIPATypes(void);
NSString *MSBDTestFinderIPAPayloadPath(NSString *appPath);
NSString *MSBDTestFinderStagedPath(NSString *dir, NSString *name);
BOOL MSBDTestFinderIPASameVolume(NSString *a, NSString *b);
NSString *MSBDTestFinderIPAStage(NSString *appPath, NSString *dir, NSError **err);
int MSBDTestFinderMachOEncrypted(NSString *path);
int MSBDTestFinderIPAEncrypted(NSString *appPath);

BOOL MSBDTestFinderOpenWithCatchAll(NSString *type);
int MSBDTestFinderOpenWithRank(NSDictionary *info, NSString *ext, NSArray<NSString *> *types);
NSArray<NSDictionary *> *MSBDTestFinderOpenWithOrder(NSArray<NSDictionary *> *apps);
NSString *MSBDTestFinderOpenWithInbox(NSString *container, NSString *fallback);

void MSBDTestSetFinderDLHooks(int (*watched)(const char *), uint64_t (*begin)(const char *, const char *, const char *, int64_t, _Atomic int *), void (*update)(uint64_t, int64_t, int64_t), void (*end)(uint64_t, int, const char *));
NSError *MSBDTestFinderTransferTracked(NSString *src, NSString *dst, BOOL copy, BOOL otherVolume);
NSString *MSBDTestFinderDropAt(CGPoint sp);

int MSBDTestFinderStackMenuRows(unsigned what, int *rows, int *usable, int cap);
const char *MSBDTestFinderStackMenuTitle(int row);
void MSBDTestFinderStackReveal(NSString *path, BOOL rename);
void MSBDTestICleanResetProcessState(void);
NSString *MSBDTestICleanAfterLine(void);
void MSBDTestSetFakeDrives(NSArray<NSDictionary *> *drives);

@interface DMFinderWindow (MSBDUnitTestAccess)
- (UITableView *)msbd_testList;
- (void)msbd_setTestList:(UITableView *)v;
- (UICollectionView *)msbd_testGrid;
- (void)msbd_setTestGrid:(UICollectionView *)v;
- (UITableView *)msbd_testSidebar;
- (void)msbd_setTestSidebar:(UITableView *)v;
- (void)msbd_setTestPlaces:(NSArray<NSDictionary *> *)p;
- (NSArray<DMFinderItem *> *)msbd_testAll;
- (void)msbd_setTestAll:(NSArray<DMFinderItem *> *)a;
- (NSArray<DMFinderItem *> *)msbd_testItems;
- (void)msbd_setTestItems:(NSArray<DMFinderItem *> *)a;
- (NSMutableOrderedSet<NSString *> *)msbd_testSel;
- (void)msbd_setTestSel:(NSMutableOrderedSet<NSString *> *)s;
- (void)msbd_setTestSelectedAnchor:(NSString *)s;
- (BOOL)msbd_testIcons;
- (void)msbd_setTestIcons:(BOOL)b;
- (void)msbd_setTestMenuByHold:(BOOL)b;
- (void)msbd_setTestDragLifted:(BOOL)b;
- (UITextField *)msbd_testRenameField;
- (void)msbd_setTestRenameField:(UITextField *)tf;
- (NSArray<NSString *> *)msbd_testSelectWhenListed;
- (void)msbd_testMenuByHoldIn:(UIView *)v at:(CGPoint)loc;
- (void)msbd_testSetSelection:(NSArray<NSString *> *)paths anchor:(NSString *)anchor;
@end
#endif
