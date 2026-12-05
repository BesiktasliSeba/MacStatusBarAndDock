// Desktop.h -- the Mac desktop on the Home Screen (2026-10-03), included into StatusBar.x after Finder.h.
// The files of the folder "Desktop" in On My iPad (DMFinderDesktopFolder) are icons on the Home Screen's FIRST page, like a Mac's desktop behind
// its windows:
//  - The view lives inside page 1's icon list (SBIconListView), behind the app icons: it scrolls away with the page, is never on another page,
//    in the App Library or the Today View, and app windows and full-screen apps cover it as they cover the Home Screen. Jiggle mode: hidden.
//  - Free placement: an icon goes where it is dropped, kept by name in our own plist (com.besiktasliseba.macstatusbar.desktop), as a fraction of
//    the page's free area (so a turn keeps the arrangement). Icons never leave the page's area (below the menu bar, above the Dock) and never
//    cover an app icon or widget: dropped on one, an icon slides to the nearest free spot. New icons take the next free spot from the top right,
//    as on a Mac; with no free spot left, further icons are stacked on the last free one (DesktopPlace.h). A rename -- here, in Finder or in
//    the Files app -- keeps the place (the file's inode is followed).
//  - Mac actions: tap / click selects, double tap / double click opens (a folder in a Finder window, a file as Finder opens it), a held finger or
//    a right click opens our menu over the windows (Open, Quick Look, Get Info, Rename, Hide Name, Duplicate, Share, Move to Trash; on the empty
//    desktop: New Folder, New Text File, Clean Up, Show in Finder, Edit Home Screen), a pointer drag on the empty desktop selects with a
//    rectangle, the keys of a Mac's desktop while it was clicked last.
//  - Names: an icon's own Hide Name, or every name (Settings > Hide Desktop Icon Names) -- the icon keeps its place (DesktopNames.h).
//  - Every file change is Finder's (DMFinderOps: the policy -- only the user's own places --, Undo); every drag is Finder's own drag (into
//    Finder windows, onto folders here, the Dock's Downloads stack, app windows; and from them onto the desktop).
//  - Sticky notes (1.8.8.1, DesktopNotes.h): New Sticky Note in the empty desktop's menu; a note lies on page 1 under the icons, a tap types in it
//    (1.8.8.2 F36: or on another Home Screen page, in a layer of its own at the back of that page's icon list).
//    Every branch here is a one-line call into a -dm_note... method, so a crash in note code is the notes' own (Show Sticky Notes), not the desktop's.
// One DMDesktop is one desktop -- its folder, its places, its view -- so a later Spaces feature can keep one per desktop.
#define kDesktopDomain CFSTR("com.besiktasliseba.macstatusbar.desktop")
#include "../common/DesktopCheck.h"   // (iPadOS 17+: the check's verdict, read by Settings -- DMDesktopNewOSReady)
#include "DesktopPlace.h"   // (where the icons go: the free spots, the grid, no room -- plain C, tested on the Mac)
#include "KeyboardDock.h"   // (when the Dock goes under our own on-screen keyboard -- plain C, tested on the Mac: tools/test-kbdock.sh)
#include "DesktopRename.h"  // (the window a name is typed in: its level and the field's place -- plain C, tested on the Mac: tools/test-deskrename.sh)
#include "DesktopNames.h"   // (which icons show their name: the record kept by name -- Foundation only, tested on the Mac: tools/test-desktopnames.sh)
#include "DesktopHold.h"    // (a hold's menu, and whose a touch is: decided once -- plain C, tested on the Mac: tools/test-desktophold.sh)
#include "../common/DesktopArrows.h"   // (the arrow keys move the selection, 1.8.4.2)
#include "../common/DesktopSettle.h"   // (an item still arriving is listed again until it has settled, 1.8.4.2)
#include "../common/DesktopIconSize.h"   // (Settings > Desktop > Icon Size, 1.7.5: the side in force and the cell -- plain C, tools/test-desktopiconsize.sh)
#include "DesktopCorner.h"  // (Settings > Desktop > App Icon Corner Radius, 1.7.9: the app icons' corners, the Home Screen's shape -- tools/test-desktopcorner.sh)
#include "../common/StickyNotes.h"   // (1.8.8.2 B74: MSBDStickyTypingAt, when the desktop's typing ends at a layout transition; tools/test-typingends.sh)
#include "../common/SmoothDrag.h"    // (1.8.9.2: smooth lift catch-up on desktop icon drags)

// Finite geometry checks for desktop views: rejects CGRectNull, CGRectInfinite (DBL_MAX), NaN, infinities, and empty or out-of-range rects.
static inline BOOL DMDesktopRectFinite(CGRect r) {
    return !CGRectIsNull(r) && !CGRectIsInfinite(r)
        && isfinite(r.origin.x) && isfinite(r.origin.y) && isfinite(r.size.width) && isfinite(r.size.height)
        && fabs(r.origin.x) <= 1e6 && fabs(r.origin.y) <= 1e6 && r.size.width >= 0.0 && r.size.height >= 0.0
        && r.size.width <= 1e6 && r.size.height <= 1e6;
}
static inline BOOL DMDesktopFrameOK(CGRect r) {
    return DMDesktopRectFinite(r) && !CGRectIsEmpty(r) && r.size.width > 0.0 && r.size.height > 0.0;
}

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
static void DMDesktopAXOpen(DMDesktopItemView *v);   // (below, with DMDesktop)
@implementation DMDesktopItemView
// Assistive features (1.3.7, audit M-3): an icon is one element -- its name, its kind ("Folder", "PDF document"), a button, selected when it is in the
// desktop's selection --; using it opens it, as a double tap does (a single tap only selects, which VoiceOver's double tap would otherwise do).
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return self.item.display.length ? self.item.display : self.label.text; }
- (NSString *)accessibilityValue { return MSBDAXItemValue(self.item.kind, nil, nil); }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitButton | (self.selected ? UIAccessibilityTraitSelected : 0); }
- (BOOL)accessibilityActivate { DM_FEATURE_MARK("ax-desktop-icons"); DMDesktopAXOpen(self); return YES; }
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _back = [UIView new]; _back.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28]; _back.layer.cornerRadius = 8.0; _back.layer.cornerCurve = kCACornerCurveContinuous; _back.hidden = YES;
    _icon = [UIImageView new]; _icon.contentMode = UIViewContentModeScaleAspectFit; _icon.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    _labelBack = [UIView new]; _labelBack.backgroundColor = [UIColor systemBlueColor]; _labelBack.hidden = YES;
    _label = [UILabel new]; _label.textAlignment = NSTextAlignmentCenter; _label.lineBreakMode = NSLineBreakByTruncatingTail; _label.numberOfLines = 1;
    for (UIView *v in @[_back, _icon, _labelBack, _label]) { v.userInteractionEnabled = NO; [self addSubview:v]; }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat sc = MSBDScreenScaleForView(self);
    CGFloat w = self.bounds.size.width, s = self.side;
    if (!(isfinite(w) && isfinite(s) && w > 4.0 && s > 0.0)) return;
    CGRect icf = MSBDPixelSnapRect(CGRectMake((w - s) / 2.0, 2.0, s, s), sc);
    CGRect bkf = MSBDPixelSnapRect(CGRectInset(icf, -4.0, -4.0), sc);
    if (DMDesktopFrameOK(icf)) _icon.frame = icf;
    if (DMDesktopFrameOK(bkf)) _back.frame = bkf;
    CGFloat lh = ceil(_label.font.lineHeight) + 2.0;
    CGFloat fitW = [_label sizeThatFits:CGSizeMake(CGFLOAT_MAX, lh)].width;
    CGFloat tw = MIN(w - 2.0, (isfinite(fitW) ? ceil(fitW) : 0.0) + 10.0);
    CGRect lbf = MSBDPixelSnapRect(CGRectMake(1.0, CGRectGetMaxY(_icon.frame) + 4.0, w - 2.0, lh), sc);
    CGRect lbb = MSBDPixelSnapRect(CGRectMake((w - tw) / 2.0, _label.frame.origin.y, tw, lh), sc);
    if (DMDesktopFrameOK(lbf)) _label.frame = lbf;
    if (DMDesktopFrameOK(lbb)) _labelBack.frame = lbb;
    if (isfinite(lh) && lh > 0.0) _labelBack.layer.cornerRadius = lh / 2.0;
}
- (void)setSelected:(BOOL)sel { _selected = sel; [self dm_look]; }
- (void)setNameHidden:(BOOL)h { if (h == _nameHidden) return; _nameHidden = h; [self dm_look]; }
- (void)dm_setDropHover:(BOOL)on { _dropTarget = on; [self dm_look]; }
- (void)dm_look {   // (selected, or a folder taking a drag: as a Mac's desktop shows it)
    BOOL lit = _selected || _dropTarget;
    _back.hidden = !lit;
    _label.hidden = _nameHidden;   // (the name only: the frame, and so the icon's place and its touch area, stay; VoiceOver reads the name still)
    _labelBack.hidden = !_selected || _nameHidden;
    _label.layer.shadowOpacity = _selected ? 0.0 : 1.0;
    _label.textColor = _selected ? [UIColor whiteColor] : (_textColor ?: [UIColor whiteColor]);
}
@end

// A pointer's click, whatever type its touch has: here a mouse / trackpad click reaches SpringBoard as a DIRECT touch (type 0, from the pointer's
// own HID sender, M1 3 Oct) -- held to a finger's rule (hold first) a click-drag on the empty desktop never drew the rectangle. The event says it:
// a pressed button in -[UIEvent buttonMask] (pointer events only), or the touch's own -_isPointerTouch.
static NSInteger DMDesktopButtons(UIEvent *e) { if (@available(iOS 13.4, *)) return (NSInteger)e.buttonMask; return 0; }
static BOOL DMDesktopHIDFromPointer(UIEvent *e) {   // (the touch's raw HID event carries a pointer event as a child: type 17, see DMHIDTouchDesc)
    static CFArrayRef (*kids)(void *); static uint32_t (*type)(void *); static dispatch_once_t once;
    dispatch_once(&once, ^{ void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY); kids = dlsym(iokit, "IOHIDEventGetChildren"); type = dlsym(iokit, "IOHIDEventGetType"); });
    SEL hs = NSSelectorFromString(@"_hidEvent");
    void *h = e && [e respondsToSelector:hs] ? ((void *(*)(id, SEL))objc_msgSend)(e, hs) : NULL;
    if (!h || !kids || !type) return NO;
    CFArrayRef k = kids(h);
    for (CFIndex i = 0; k && i < CFArrayGetCount(k) && i < 8; i++) if (type((void *)CFArrayGetValueAtIndex(k, i)) == 17) return YES;
    return NO;
}
static BOOL DMDesktopPointerTouch(UITouch *t, UIEvent *e) {
    if (t.type == UITouchTypeIndirectPointer || DMDesktopButtons(e) != 0 || DMDesktopHIDFromPointer(e)) return YES;
    SEL s = NSSelectorFromString(@"_isPointerTouch");
    BOOL p = NO; @try { if ([t respondsToSelector:s]) p = ((BOOL (*)(id, SEL))objc_msgSend)(t, s); } @catch (NSException *x) {}
    return p;
}
@class DMDesktop;
static DMDesktop *gDesktop;
static BOOL gDesktopOn = YES;   // (Settings > Desktop > Show Desktop Icons; with Finder on. On the Status Bar page until 1.7.5, same key)
static BOOL gDesktopHideNames = NO;   // (Settings > Desktop > Hide Desktop Icon Names: every icon without its name, DesktopNames.h)
static double gDesktopIconSize = 0;   // (Settings > Desktop > Icon Size, 1.7.5: points, 0 = never set -- the Home Screen's size, as always)
static BOOL gDesktopNotesOn = YES;    // (Settings > Desktop > Show Sticky Notes, 1.8.8.1: on unless set; with the desktop on -- DesktopNotes.h)
// (for the untested-iPadOS diagnostics, DMDesktopDiag: what the last measure read from the Home Screen -- 1 the names' font, 2 their colours,
//  4 an app icon view to read them from, 8 the picture size from an icon view -- and where the folders' picture came from: 4 drawn, the folder
//  icon of 1.4 (1-3 were the Files app's Home Screen icon, iOS's own Files icon, none, before it was drawn))
static int gDesktopLookRead, gDesktopFolderFrom;
static CGRect DMRStripHomeAreaBeside(CGRect area);   // (RecentStrip.h: the free area beside the Recent Windows Strip's band, 1.8.8.4)
static BOOL DMRStripHomeBandOn(void);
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
// Sticky notes on the desktop (1.8.8.1): their state and every method of theirs, DesktopNotes.h (the crash map's stickyNotes target)
@class DMNotesState;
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
static BOOL DMStickyPref(void);   // (DesktopNotes.h: Show Sticky Notes, read with the desktop's other switches)
#include "DesktopVolumes.h"   // (1.8.9.2: "iPad" startup disk and External Disks on the desktop)
// For the Dock (dock/Dock.x, found with dlsym): a gesture of the Home Screen's asks to begin -- is its touch the desktop's? (-dm_touchIsOursFor:)
__attribute__((visibility("default"))) BOOL MSBDDesktopTouchIsOurs(UIGestureRecognizer *g) { return gDesktop && g && [gDesktop dm_touchIsOursFor:g]; }
// For the native windows (NativeWindow.h, 1.7.8): the desktop is Finder's -- a touch on it keeps them active and in front, and it has the keys while
// it was clicked last; a native window made active takes them back.
static BOOL DMDesktopShownAtScreen(CGPoint sp) { return gDesktop && [gDesktop dm_shownAt:sp]; }
static CGFloat DMDesktopWindowLevel(void) { return gDesktop.window ? gDesktop.window.windowLevel : -2.0; }
static BOOL DMDesktopHasKeysNow(void) { return gDesktop && [gDesktop dm_hasKeys]; }
// (a sticky note being typed in ends then too, whether the desktop had the keys or not: with the keyboard's hide key it stays typed in without them,
//  the check's item 7)
static void DMDesktopYieldKeys(void) { [gDesktop dm_noteEnd:@"a native window was made active"]; if (gDesktop && [gDesktop dm_ownsKeys]) [gDesktop dm_setHasKeys:NO]; }
// ... and the Dock's swipe down fired for that touch: the desktop lets it go (decided once per touch, DesktopHold.h -- 1.7.8).
__attribute__((visibility("default"))) void MSBDDesktopTouchGivenAway(UIGestureRecognizer *g) { if (gDesktop && g) [gDesktop dm_touchGivenAwayFor:g]; }
// ... and the Dock at a screen side moved the Home Screen's pages (Settings > Dock > Position, 1.8.2): the desktop stays on its page of the screen, in the same
// animation (DMDesktopPageFrameIn).
__attribute__((visibility("default"))) void MSBDDesktopFollowPage(void) { [gDesktop dm_followPage]; }

// SpringBoard's keyboard focus while a name is edited on the desktop (the Home Screen has no keyboard of its own), as the Dock's Downloads search
// takes it: given back when the editing ends.
static id gDesktopFocusLock;
static void DMKeyboardDockWatch(void);
static void DMDesktopTypingWatch(void);   // (below: SpringBoard's layout transitions end the typing for Spotlight and full screen, 1.8.8.2 B74)
static void DMDesktopFocus(BOOL take) {
    if (take) { DMKeyboardDockWatch(); DMDesktopTypingWatch(); }
    if (!take) { id l = gDesktopFocusLock; gDesktopFocusLock = nil; MSBDFocusUnlock(l); return; }
    if (gDesktopFocusLock) return;
    NSString *how = nil;
    gDesktopFocusLock = MSBDFocusLock(gDesktop.window.windowScene, @"MacStatusBar Desktop", &how);   // (common/FocusLock.h: 15, 16/17, 18)
    DMLog([NSString stringWithFormat:@"[desktop] keyboard focus to SpringBoard while a name is edited: %@%@", gDesktopFocusLock ? NSStringFromClass([gDesktopFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}

// SpringBoard's keyboard focus while the desktop has the keys (an icon clicked or selected, a selection drawn, an icon's menu) and an app is in front:
// the hardware keys go to the app that has the keyboard focus, so Space -- Quick Look on the selected icon -- reached the app instead (it paused
// the music of an app with a window open, KT, 1.7.2 item 14). Taken the way Finder's windows take it (common/FocusLock.h), only with a hardware
// keyboard (no keys to route without one: an app's own on-screen keyboard is left alone), given back when the desktop loses the keys -- a touch
// elsewhere, another app coming to the front (Cmd-Tab, Spotlight, a link), the desktop going away. With no app in front SpringBoard has the keys
// anyway. Not the lock for a name being edited (gDesktopFocusLock: our own on-screen keyboard goes with that one).
static id gDesktopKeysLock;
static NSString *gDesktopKeysFront;   // (the app in front when it was taken: another one in front gives it back)
static BOOL DMHardwareKeyboardAttached(void);
static id DMKeyboardFocusController(void);
// (no app active does not mean SpringBoard has the keys: after Home with a Zetsu window on the desktop, M1 15.6.1, nothing is active and the window's scene keeps the
//  focus, "external scene with focus": the arrows and Space reached it, not the desktop)
static BOOL DMDesktopCoveredAt(CGPoint sp);   // (below: a window of any engine covers the point)
static BOOL DMDesktopKeysElsewhere(void) {
    id kfc = DMKeyboardFocusController();
    SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    return kfc && [kfc respondsToSelector:s] && ((id (*)(id, SEL))objc_msgSend)(kfc, s) != nil;
}
static void DMDesktopKeysFocus(BOOL take) {
    if (!take) {
        id l = gDesktopKeysLock; gDesktopKeysLock = nil; gDesktopKeysFront = nil;
        if (l) { MSBDFocusUnlock(l); DMLog(@"[desktop] keyboard focus given back to the apps (the desktop no longer has the keys)"); }
        return;
    }
    NSString *front = [DMActiveApp() bundleIdentifier];
    if (gDesktopKeysLock || !DMHardwareKeyboardAttached() || (!front.length && !DMDesktopKeysElsewhere())) return;
    DM_FEATURE_MARK("desktop-keys-focus");
    NSString *how = nil;
    gDesktopKeysLock = MSBDFocusLock(gDesktop.window.windowScene, @"MacStatusBar Desktop selection", &how);
    gDesktopKeysFront = gDesktopKeysLock ? (front ?: @"") : nil;   // (@"": taken with no app active, DMDesktopKeysElsewhere; an app coming to the front still gives it back)
    DMLog([NSString stringWithFormat:@"[desktop] keyboard focus to SpringBoard while the desktop has the keys: %@%@", gDesktopKeysLock ? NSStringFromClass([gDesktopKeysLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}

// The Dock's window under the Home Screen's, for as long as any reason holds (a desktop menu is up, our own on-screen keyboard is up); its own
// level back when the last one goes, unless SpringBoard changed it meanwhile.
static NSMutableSet<NSString *> *gDockUnderReasons;
static __weak UIWindow *gDockLowered; static CGFloat gDockLevelWas, gDockLevelLow;
static BOOL DMDesktopDockIsUnder(void) { return gDockUnderReasons.count > 0; }   // (the status bar's tick keeps the Dock's floor aside meanwhile)
static void DMDesktopDockUnder(NSString *reason, BOOL on, CGFloat low) {
    static NSMutableDictionary<NSString *, NSNumber *> *reasonLevels;
    if (!gDockUnderReasons) gDockUnderReasons = [NSMutableSet set];
    if (!reasonLevels) reasonLevels = [NSMutableDictionary dictionary];
    if (on) { [gDockUnderReasons addObject:reason]; reasonLevels[reason] = @(low); }
    else { [gDockUnderReasons removeObject:reason]; [reasonLevels removeObjectForKey:reason]; }
    if (gDockUnderReasons.count) {
        double lvls[16]; int n = 0;
        for (NSString *r in gDockUnderReasons) { NSNumber *v = reasonLevels[r]; if (v && n < 16) lvls[n++] = v.doubleValue; }
        CGFloat want = n > 0 ? (CGFloat)MSBDDockUnderLowest(lvls, n) : low;
        // (the Dock part's floor first steps aside -- the Dock above an engine window over it, dock/Dock.x: its level hook turned this -3 into its
        //  1034 when the tick had not yet said a keyboard is up, and the Dock then stayed over our on-screen keyboard, its bottom row covered: Zetsu,
        //  a window over the Dock, Finder's search, Show Keyboard, M1 15.6.1, 1.6.0. The tick keeps it aside while a reason holds: DMDesktopDockIsUnder)
        { static void (*reassert)(BOOL) = NULL; if (!reassert) reassert = (void (*)(BOOL))dlsym(RTLD_DEFAULT, "DMDockReassertLevel"); if (reassert && !DMTestFlag("/tmp/msb-dockunder-old")) reassert(YES); }
        if (gDockLowered) {
            if (fabs(gDockLevelLow - want) > 0.01 && fabs(gDockLowered.windowLevel - gDockLevelLow) < 0.01) { gDockLevelLow = want; gDockLowered.windowLevel = want; }
            return;
        }
        for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] && !w.hidden && w.windowLevel > want) {
            gDockLowered = w; gDockLevelWas = w.windowLevel; gDockLevelLow = want; w.windowLevel = want;
            DMLog([NSString stringWithFormat:@"[desktop] %@: the Dock's window from level %.1f to %.1f", reason, gDockLevelWas, want]);
            break;
        }
        return;
    }
    UIWindow *w = gDockLowered; gDockLowered = nil;
    if (w && fabs(w.windowLevel - gDockLevelLow) < 0.01) { w.windowLevel = gDockLevelWas; DMLog([NSString stringWithFormat:@"[desktop] %@ gone: the Dock's window back to level %.0f", reason, gDockLevelWas]); }
}
// One owner for the Dock window's level (1.8.8.2): the Dock part's Downloads panel puts back the level it saved when it opened as it closes
// (dock/Downloads.m -restoreHostWindowIfIdle, found with dlsym). While a reason here holds that window under the Home Screen, the level the panel
// gives back is the one it returns to when the last reason goes: kept here (YES), the window stays under. Set by the panel at once, it put the
// Dock back over our on-screen keyboard after Rename from the stack's item menu (25 over the keyboard's 8: its bottom row covered, iPadOS 16.7.7).
// NO: not held here (the panel sets it itself, as before).
__attribute__((visibility("default"))) BOOL MSBDDockLevelAfterKeyboard(UIWindow *w, CGFloat level) {
    if (!w || w != gDockLowered || fabs(w.windowLevel - gDockLevelLow) >= 0.01 || !DMDesktopDockIsUnder()) return NO;
    DMLog([NSString stringWithFormat:@"[desktop] the Downloads panel closed while the Dock is under the Home Screen (%@): it stays at %.0f, back to %.0f (not %.0f) when that ends",
        [gDockUnderReasons.allObjects componentsJoinedByString:@", "], gDockLevelLow, level, gDockLevelWas]);
    gDockLevelWas = level;
    return YES;
}
// A context menu in this window, open or still closing (UIKit's container stays until its close has played).
static BOOL DMDesktopMenuShown(UIWindow *w) {
    if (!w) return NO;
    NSMutableArray *names = [NSMutableArray array];
    DMCollectClassNames(w, 0, names);
    return [names containsObject:@"_UIContextMenuContainerView"];
}
// SpringBoard's own keyboard (a text window, Finder's fields, a name edited on the desktop) is put just above the window being typed in, so for
// our windows -- the Home Screen's (-2), the native windows' (6 when active) -- it was UNDER the Dock (25): the Dock's icons covered the
// keyboard's bottom row, its space bar included (iPad 2, iPadOS 16, measured with winlist: keyboard windows at 7 / 8). When an app shows its
// keyboard, the Dock goes away (Stage Manager hides the in-app Dock for it; a full-screen app has no Dock); for ours the Dock goes under the
// Home Screen while a docked on-screen keyboard is up for one of our fields (SpringBoard holding the keyboard focus for them, gNativeFocusLock /
// gDesktopFocusLock), and comes back as it hides. A hardware keyboard's bar, a floating or a split keyboard leave the Dock alone.
// What the keyboard announces is not enough on iPadOS 18: "Show Keyboard" from a hardware keyboard's bar menu announces a 3 pt keyboard with
// will-show and then grows it to the full one with a frame change alone (seen once) or with no notification at all (seen once): SpringBoard's
// own fields get their keyboard from the remote keyboard window, and the Dock stayed over its bottom row (A12Z 18.5, 1.6.0). So the keyboard is
// also looked for where it is drawn: a host view in SpringBoard's keyboard windows across the whole width, down to the bottom edge, taller than
// 150 pt (DMDockedKeyboardShown) -- after every notification, again while the keyboard settles, and every 0.5 s while the Dock is under it.
static BOOL DMDesktopOwnKeyboard(void) { return gNativeFocusLock != nil || gDesktopFocusLock != nil; }
static NSString *DMDesktopPlaceFor(NSString *path);
static void DMDesktopFoldersChanged(NSSet<NSString *> *folders);
static void DMDesktopKeyboardMoved(void);  // (a name being edited stays above it: -dm_fitRenameField)
static CGRect DMDockedKeyboardShown(BOOL *sawHost) {   // (screen points; empty when no docked keyboard shows. sawHost: any keyboard host on screen)
    Class host = objc_getClass("UIInputSetHostView");
    UIScreen *screen = [UIScreen mainScreen];
    CGRect bounds = screen.bounds, best = CGRectZero;
    if (sawHost) *sawHost = NO;
    if (!host) return best;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01) continue;
        NSString *c = NSStringFromClass([w class]);
        if (![c containsString:@"RemoteKeyboard"] && ![c containsString:@"TextEffects"]) continue;
        id<UICoordinateSpace> scr = (w.screen ?: screen).coordinateSpace;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            for (UIView *sub in v.subviews) {
                if (sub.hidden || sub.alpha < 0.01) continue;
                if (![sub isKindOfClass:host] || DMKeyboardHostIsContainer(sub)) { [todo addObject:sub]; continue; }   // (a container: looked into)
                CGRect r = CGRectIntersection([sub convertRect:sub.bounds toCoordinateSpace:scr], bounds);
                if (CGRectIsNull(r) || r.size.height < 1.0) continue;
                if (sawHost) *sawHost = YES;
                if (MSBDKeyboardRectDocked(r, bounds.size) && r.size.height > best.size.height) best = r;
            }
        }
    }
    return best;
}
static BOOL gKeyboardNotedDocked = NO;
static CFTimeInterval gKeyboardNotedAt = 0;
static CGRect gOwnKeyboardNoted;   // (the frame the last notification gave, screen points; zero when none)
static NSTimer *gKeyboardDockTimer;
// The field being typed in is in the Dock's own window (the key window: the Downloads panel's search field, dock/Downloads.m, makes it key): the
// keyboard is the Dock's, put above that window, so the Dock does not go under it -- it did (our keyboard rule, with SpringBoard holding the keys
// for an active Finder window), and the panel with its results dropped under the windows while its search typed (iPadOS 16.7.7, 1.8.8.2).
static BOOL DMKeyboardForTheDock(void) {
    for (UIWindow *w in DMAllWindows()) if (w.isKeyWindow && !w.hidden && [NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) return YES;
    return NO;
}
static void DMKeyboardDockDecide(NSString *what) {
    BOOL own = DMDesktopOwnKeyboard(), sawHost = NO;
    CGRect shown = own ? DMDockedKeyboardShown(&sawHost) : CGRectZero;
    BOOL forDock = own && DMKeyboardForTheDock();
    BOOL under = MSBDKeyboardDockUnder(own && !forDock, !CGRectIsEmpty(shown), sawHost, gKeyboardNotedDocked, CACurrentMediaTime() - gKeyboardNotedAt);   // (KeyboardDock.h)
    BOOL was = [gDockUnderReasons containsObject:@"keyboard"];
    int dockSide = DMDockSideNow([UIScreen mainScreen].bounds.size);
    BOOL nativeFocus = gNativeFocusLock != nil && gNativeLayer && !gNativeLayer.hidden;
    CGFloat dockLow = (CGFloat)MSBDKeyboardOwnDockLevel(dockSide, nativeFocus, nativeFocus ? gNativeLayer.windowLevel : -2.0);
    DMDesktopDockUnder(@"keyboard", under, dockLow);   // (-3 at bottom; 5.5 / 25 at left or right so a side Dock never hides under the wallpaper)
    // (gOwnKeyboardFrame: our DOCKED keyboard only -- the drawn one, else the announced one while it counts. A hardware keyboard's bar (18: a
    //  71.5 pt strip as wide as the screen, clear but for its button) and 18's 3 pt placeholder leave it empty, as 15 does for the bar: a tap in
    //  that strip on an app window or the Dock is not one on our keyboard -- NativeWindow.h's DMPointOnOwnKeyboard then asks only the keyboard
    //  windows' narrow views, the bar's button and menu.)
    CGRect frame = !own ? CGRectZero : (!CGRectIsEmpty(shown) ? shown : (under ? gOwnKeyboardNoted : CGRectZero));
    if (!CGRectEqualToRect(frame, gOwnKeyboardFrame)) { gOwnKeyboardFrame = frame; DMDesktopKeyboardMoved(); }
    if (under != was) DMLog([NSString stringWithFormat:@"[kbdock] %@: the Dock %@ (keyboard drawn %@, announced docked %d)%@", what, under ? @"goes under our keyboard" : @"is back", NSStringFromCGRect(shown), gKeyboardNotedDocked,
        forDock ? @": the field typed in is the Dock's own (the Downloads panel's search)" : @""]);
    if (under && !gKeyboardDockTimer) {   // (while it is under: checked every 0.5 s)
        gKeyboardDockTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { DMKeyboardDockDecide(@"check"); }];
    } else if (!under && gKeyboardDockTimer) { [gKeyboardDockTimer invalidate]; gKeyboardDockTimer = nil; }
}
static void DMKeyboardDockNote(NSNotification *n, NSString *what) {
    NSValue *v = n.userInfo[UIKeyboardFrameEndUserInfoKey];
    CGRect f = [v isKindOfClass:[NSValue class]] ? v.CGRectValue : CGRectZero;
    // (SpringBoard is told the frame in the screen's fixed, portrait space: in landscape it read {360, 0, 408, 1024} on the iPad 2)
    UIScreen *screen = [UIScreen mainScreen]; CGSize scr = screen.bounds.size;
    CGRect g = [screen.fixedCoordinateSpace convertRect:f toCoordinateSpace:screen.coordinateSpace];
    if (MSBDKeyboardNoteForeignScene(f, g, scr)) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] %@: foreign-scene end %@ (screen %@) ignored", what, NSStringFromCGRect(f), NSStringFromCGRect(g)]);
        return;
    }
    gKeyboardNotedDocked = MSBDKeyboardNoteDocked(f, g, scr); gKeyboardNotedAt = CACurrentMediaTime();   // (KeyboardDock.h)
    CGRect onScreen = MSBDKeyboardNoteOnScreen(f, g, scr);
    gOwnKeyboardNoted = DMDesktopOwnKeyboard() ? onScreen : CGRectZero;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] %@: end %@ (screen %@), docked %d, ours %d", what, NSStringFromCGRect(f), NSStringFromCGRect(g), gKeyboardNotedDocked, DMDesktopOwnKeyboard()]);
    DMKeyboardDockDecide(what);
    for (NSNumber *after in @[@0.25, @0.6, @1.2])   // (the keyboard's own animation: the drawn keyboard settles after the notification)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMKeyboardDockDecide(@"settled"); });
}
static void DMKeyboardDockWatch(void);
#if DEBUG
void DMKeyboardDockWatchFlag(void) { DMKeyboardDockWatch(); }   // (debug trigger kbnotes)
#endif
static void DMKeyboardDockWatch(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIKeyboardWillShowNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMKeyboardDockNote(n, @"will show"); }];
        [nc addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMKeyboardDockNote(n, @"frame change"); }];
#if DEBUG
        for (NSString *name in @[UIKeyboardDidChangeFrameNotification, UIKeyboardDidShowNotification, UIKeyboardDidHideNotification])
            [nc addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
                NSValue *b = n.userInfo[UIKeyboardFrameBeginUserInfoKey], *e = n.userInfo[UIKeyboardFrameEndUserInfoKey];
                DMLog([NSString stringWithFormat:@"[kbdock] %@: begin %@ end %@, ours %d, local %@", [n.name stringByReplacingOccurrencesOfString:@"UIKeyboard" withString:@""], b ? NSStringFromCGRect(b.CGRectValue) : @"-", e ? NSStringFromCGRect(e.CGRectValue) : @"-", DMDesktopOwnKeyboard(), n.userInfo[UIKeyboardIsLocalUserInfoKey] ?: @"-"]);
            }];
#endif
        [nc addObserverForName:UIKeyboardWillHideNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] will hide: end %@, ours %d", NSStringFromCGRect([n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue]), DMDesktopOwnKeyboard()]);
            gKeyboardNotedDocked = NO; gKeyboardNotedAt = CACurrentMediaTime();
            gOwnKeyboardNoted = CGRectZero;
            DMKeyboardDockDecide(@"will hide");   // (the drawn keyboard still counts while it goes: the checks after it give the Dock back)
            for (NSNumber *after in @[@0.25, @0.6, @1.2])
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMKeyboardDockDecide(@"settled"); });
        }];
    });
}

// ---- the window a name is typed in (1.6.0); the desktop's typing window, a name's or a sticky note's (1.8.8.1) ----
// UIKit puts SpringBoard's keyboard windows just above the window that holds the field being typed in (DesktopRename.h). The desktop is in the
// Home Screen's window (-2), under every app window and under the Dock, so a name edited there had its keyboard behind Stage Manager's windows
// (iPad 2, 16.7.7: the text effects window at -1, the keyboard's at 0, the windows at 5) and a hardware keyboard's bar under the Dock, its keyboard
// button under the Downloads icon (M1, 15.6.1); the engines' window layer (1033) covered it the same way. Finder's fields are in our native layer,
// above the app windows while Finder is active, so their keyboard was in view. So while a name is edited its field is in a window of its own, at
// the very place under its icon, just above the app windows, the Dock and our native windows: the keyboard UIKit puts above that window is above
// all of them. Only the field takes touches there; everything else falls through to what is below, where a touch ends the editing as before.
// Without that window (its class missing) the field stays in the desktop, as before 1.6.0.
static UIWindow *gDesktopRenameWindow;
static UIView *gDesktopRenameRotator;   // (the field's container, turned to how the window lies on the screen: its points are the screen's)
// (1.8.8.1: every view of its own takes the touch -- the field and its parts, a sticky note being typed in and its grips, and what UIKit draws in
//  this window for them: the edit menu (Select All, Paste), the loupe. Only the field took it before, so a tap on that menu fell through to the
//  window below and ended the typing before the menu acted (sticky-notes.md Feasibility 2b). Never the window, its container, or a view about as
//  big as the screen -- UIKit's menu containers stay until their close has played: one would take every touch on the screen while the window
//  shows, the check's item 4 -- NativeWindow.h DMViewNearlyScreen)
static UIView *DMDesktopRenameHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    struct objc_super sup = { self, [self superclass] };
    UIView *hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
    if (!hit || hit == self || hit == gDesktopRenameRotator || DMViewNearlyScreen(hit)) return nil;
    return hit;
}
static BOOL DMDesktopRenameYes(id self, SEL _cmd) { return YES; }   // (it has to be able to become the key window, or the field never gets the keys)
// UIKit's edit menu over what is typed in this window follows it through a turn (1.8.8.2, seen on iPadOS 17.5.1: a desktop rename's Cut | Copy | AutoFill
// stayed where the field had been before the turn, pointing at nothing, while the field followed). In an app UIKit hides its edit menu and shows it
// again around its window's rotation; SpringBoard's scene never turns, our container does (DMDesktopRenameFit), so UIKit is never told. iPadOS 16
// and later: every edit menu interaction on the view being typed in, inside it or around it (UIEditMenuInteraction: UIKit's text interaction shows
// its menu with one) is asked to place its menu again, -updateVisibleMenuPositionAnimated:, which asks the text for its selection's place now and
// does nothing when no menu shows; iPadOS 15: UIMenuController's menu, when it shows, shown again from the selection's place. Looked up by name and
// shape (no hook, no new private call). Returns how many were asked.
// iPadOS 15 (1.8.8.3): UIKit hides UIMenuController's menu as the screen turns, before the typing window is told of the turn (15.6.1: never visible
// by the time it was followed, so it was never shown again and the field turned without it). When the typing window was last told of a turn
// (DMDesktopRenameTurned), and when that menu last began to hide while the typing window typed (its notification, DMDesktopEditMenuWatch).
// Once per turn (review 1.8.8.3): the turn the follow has shown the menu for (its told time) -- a close after that is the user's (a tap, a key
// typed) and is never undone by the follow 0.4 s on.
static CFTimeInterval gDesktopTurnToldAt = 0, gDesktopEditMenuHidAt = 0, gDesktopEditMenuTurnDone = 0;
__attribute__((noinline)) static int DMDesktopEditMenuFollow(UIView *typing) {
    if (!typing) return 0;
    Class emi = objc_getClass("UIEditMenuInteraction");
    if (emi) {
        SEL up = sel_registerName("updateVisibleMenuPositionAnimated:");
        Method m = class_getInstanceMethod(emi, up);
        NSMutableString *shape = [NSMutableString string];   // (the types without the frame offsets: "v@:B", a BOOL; "v@:c" where BOOL is a char, an Intel Mac)
        for (const char *t = m ? method_getTypeEncoding(m) : NULL; t && *t; t++) if (!isdigit((unsigned char)*t)) [shape appendFormat:@"%c", *t];
        if (![shape isEqualToString:@"v@:B"] && ![shape isEqualToString:@"v@:c"]) return 0;
        NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:typing];
        for (UIView *a = typing.superview; a && ![a isKindOfClass:[UIWindow class]]; a = a.superview) [views addObject:a];
        int asked = 0;
        for (NSUInteger k = 0; k < views.count && k < 96; k++) {
            UIView *v = views[k];
            for (id i in v.interactions) if ([i isKindOfClass:emi]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(i, up, NO); asked++; }
            if (v == typing || [v isDescendantOfView:typing]) [views addObjectsFromArray:v.subviews];
        }
        return asked;
    }
    UIMenuController *mc = [UIMenuController sharedMenuController];   // (iPadOS 15)
    // (shown, or hidden by this turn -- from 1 s before the typing window was told of it, within 1.5 s of that --: shown at the selection's place now)
    CFTimeInterval now = CACurrentMediaTime();
    BOOL thisTurn = gDesktopTurnToldAt > 0 && now - gDesktopTurnToldAt < 1.5;
    BOOL shown = mc.isMenuVisible, hidByTurn = !shown && thisTurn && gDesktopEditMenuTurnDone != gDesktopTurnToldAt && gDesktopEditMenuHidAt > 0 && gDesktopEditMenuHidAt >= gDesktopTurnToldAt - 1.0;
    if ((!shown && !hidByTurn) || ![typing conformsToProtocol:@protocol(UITextInput)]) return 0;
    id<UITextInput> text = (id<UITextInput>)typing;
    UITextRange *sel = text.selectedTextRange;
    if (!sel) return 0;
    CGRect r = sel.isEmpty ? [text caretRectForPosition:sel.start] : [text firstRectForRange:sel];
    UIView *from = [text respondsToSelector:@selector(textInputView)] ? text.textInputView : typing;
    if (!from || CGRectIsNull(r) || !isfinite(r.origin.x) || !isfinite(r.origin.y) || !isfinite(r.size.width) || !isfinite(r.size.height)) return 0;
    if (shown) [mc hideMenu];
    gDesktopEditMenuHidAt = 0;   // (a hide is undone once: the next turn's hide is its own)
    if (thisTurn) gDesktopEditMenuTurnDone = gDesktopTurnToldAt;   // (shown for this turn: a close after this is the user's, review 1.8.8.3)
    [mc showMenuFromView:from rect:r];
    return 1;
}
// (iPadOS 15, the typing window made: UIMenuController's menu beginning to hide while it types is noted for DMDesktopEditMenuFollow -- once)
static UIView *DMDesktopRenameTyping(void);
static void DMDesktopEditMenuWatch(void) {
    static dispatch_once_t once;
    if (objc_getClass("UIEditMenuInteraction")) return;   // (16 and later: the edit menu interactions follow, above)
    dispatch_once(&once, ^{
        [[NSNotificationCenter defaultCenter] addObserverForName:UIMenuControllerWillHideMenuNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            if (DMDesktopRenameTyping()) gDesktopEditMenuHidAt = CACurrentMediaTime();
        }];
    });
}
// What is being typed in the typing window (a name's field, a note's text or its name): the first responder in it, or nil.
static UIView *DMDesktopRenameTyping(void) {
    UIWindow *w = gDesktopRenameWindow;
    if (!w || w.hidden) return nil;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
    for (NSUInteger k = 0; k < todo.count && k < 400; k++) { UIView *v = todo[k]; if (v.isFirstResponder) return v; [todo addObjectsFromArray:v.subviews]; }
    return nil;
}
static void DMDesktopRenameMenuFollow(void) {
    int asked = DMDesktopEditMenuFollow(DMDesktopRenameTyping());
    if (asked && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[desktop] the edit menu asked to follow the field through the turn (%d)", asked]);
}
// SpringBoard's orientation window keeps its portrait bounds on iPadOS 16 while the scene is turned, and turns itself once it is the key window
// (our native layer and menu window do the same): the container is turned to how the window really lies on the screen, measured every time.
static void DMDesktopRenameFit(void) {
    UIWindow *w = gDesktopRenameWindow; UIView *r = gDesktopRenameRotator;
    if (!w || !r || w.hidden) return;
    CGSize screen = [UIScreen mainScreen].bounds.size, win = w.bounds.size;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGPoint o = [w convertPoint:CGPointZero toCoordinateSpace:scr], x = [w convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    CGFloat angle = hypot(x.x - o.x, x.y - o.y) > 50.0 ? -round(atan2(x.y - o.y, x.x - o.x) / M_PI_2) * M_PI_2 : 0.0;
    BOOL turned = fabs(angle) > 0.01;
    CGAffineTransform t = turned ? CGAffineTransformMakeRotation(angle) : CGAffineTransformIdentity;
    CGRect b = CGRectMake(0, 0, turned ? screen.width : win.width, turned ? screen.height : win.height);
    if (!CGAffineTransformEqualToTransform(r.transform, t) || !CGRectEqualToRect(r.bounds, b)) {
        r.transform = CGAffineTransformIdentity; r.bounds = b; r.center = CGPointMake(win.width / 2.0, win.height / 2.0); r.transform = t;
        DMLog([NSString stringWithFormat:@"[desktop] rename window turned: container %@ angle %.0f (window %@, screen %@)", NSStringFromCGRect(b), angle * 180.0 / M_PI, NSStringFromCGSize(win), NSStringFromCGSize(screen)]);
        // (the field follows below; UIKit's edit menu over it once it has, and again after the turn's own animations: DMDesktopEditMenuFollow)
        dispatch_async(dispatch_get_main_queue(), ^{ DMDesktopRenameMenuFollow(); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDesktopRenameMenuFollow(); });
    }
    [gDesktop dm_fitRenameField];
}
static void DMDesktopRenameLayout(UIWindow *self, SEL _cmd) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    DMDesktopRenameFit();
}
// A turn while a name or a note is typed (1.8.8.2): SpringBoard tells each of its orientation windows that shows of every turn of its interface
// (-[SBMainScreenActiveInterfaceOrientationWindow activeInterfaceOrientationDidChangeToOrientation:willAnimateWithDuration:fromOrientation:], read
// in the 17.6.1 and 18.2 decompiles: the window adds itself as SpringBoard's active orientation observer when it shows). The typing window can
// keep its bounds through a turn (iPadOS 16.7.7: {768, 1024} both ways), and then its own layout pass, the only place the container was fitted,
// did not come: the field and a note followed to their place but their text was drawn sideways (17.5.1 on its turn to landscape, 16.7.7 to
// portrait). The container is fitted again at the turn itself, after SpringBoard's own handling, again on the next main-queue turn (the screen's
// space turned by then) and in the window's next layout pass.
static NSString *DMDesktopTurnArgs(Method m) {   // (the call's argument and return types as one string, "v@:qdq" for SpringBoard's; nil: no method)
    if (!m) return nil;
    NSMutableString *t = [NSMutableString string];
    char *r = method_copyReturnType(m); [t appendString:r ? @(r) : @"?"]; free(r);
    for (unsigned i = 0; i < method_getNumberOfArguments(m); i++) { char *a = method_copyArgumentType(m, i); [t appendString:a ? @(a) : @"?"]; free(a); }
    return t;
}
#if DEBUG
static void DMDesktopTurnDockNote(NSString *when) {   // (debug: how iPadOS's Dock window lies at a turn while the desktop types -- B82's second part, read on the device)
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    SEL wio = NSSelectorFromString(@"_windowInterfaceOrientation"), dis = NSSelectorFromString(@"isDisablingInterfaceOrientationChanges"), aio = NSSelectorFromString(@"activeInterfaceOrientation");
    id app = [UIApplication sharedApplication];
    NSMutableString *o = [NSMutableString stringWithFormat:@"[desktop] at the turn (%@): SpringBoard's orientation %ld, screen %@", when,
        [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : -1L, NSStringFromCGSize([UIScreen mainScreen].bounds.size)];
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) containsString:@"FloatingDock"]) continue;
        [o appendFormat:@"; %@ level %.0f hidden %d bounds %@ orientation %ld disabling %d", NSStringFromClass([w class]), w.windowLevel, w.hidden, NSStringFromCGSize(w.bounds.size),
            [w respondsToSelector:wio] ? ((long (*)(id, SEL))objc_msgSend)(w, wio) : -1L, [w respondsToSelector:dis] ? ((BOOL (*)(id, SEL))objc_msgSend)(w, dis) : -1];
    }
    DMLog(o);
}
#endif
static void DMDesktopRenameTurned(UIWindow *self, SEL _cmd, long long to, double duration, long long from) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL, long long, double, long long))objc_msgSendSuper)(&sup, _cmd, to, duration, from);
    if (self != gDesktopRenameWindow || self.hidden) return;
    gDesktopTurnToldAt = CACurrentMediaTime();   // (iPadOS 15: UIKit's edit menu, hidden by this turn, is shown again: DMDesktopEditMenuFollow)
    DMLog([NSString stringWithFormat:@"[desktop] the typing window is told of the turn %lld -> %lld (window %@): its container fitted again", from, to, NSStringFromCGSize(self.bounds.size)]);
    DMDesktopRenameFit();
    [self setNeedsLayout];
#if DEBUG
    DMDesktopTurnDockNote(@"told");
#endif
    dispatch_async(dispatch_get_main_queue(), ^{
        DMDesktopRenameFit();
#if DEBUG
        DMDesktopTurnDockNote(@"after");
#endif
    });
}
// Just above every window the keyboard must not be under: the Dock, the engines' app windows (Stage Manager's switcher window, Aerial's and
// MilkyWay's layer, Zetsu's windows), our native layer while it shows -- whatever level each has right now.
static CGFloat DMDesktopRenameLevel(void) {
    CGFloat levels[32]; int n = 0;
    for (UIWindow *w in DMAllWindows()) {
        if (n >= 32) break;
        if (w.hidden || w == gDesktopRenameWindow) continue;
        NSString *c = NSStringFromClass([w class]);
        if (w == gNativeLayer || [c isEqualToString:@"SBFloatingDockWindow"] || [c isEqualToString:@"SBMainSwitcherWindow"] || [c isEqualToString:@"AerialWindow"]
            || [c isEqualToString:@"AXPassthroughWindow"] || [c containsString:@"MilkyWay"] || DMIsZetsuWindow(w)) levels[n++] = w.windowLevel;
    }
    return MSBDRenameHostLevel(levels, n, kMenuWindowLevel);
}
// The typing window can be had here: made already, or its class and initializer are there (a sticky note needs it: New Sticky Note is greyed without).
static BOOL DMDesktopTypingWindowCan(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-rename-in-desktop")) return NO;   // (debug: the field in the desktop, as before 1.6.0 -- for comparisons)
#endif
    if (gDesktopRenameWindow) return YES;
    Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
    return base && [base instancesRespondToSelector:NSSelectorFromString(@"initWithRole:debugName:")];
}
// The container the field goes in, its window shown at its level; nil: no such window here (the field then stays in the desktop).
static UIView *DMDesktopRenameHost(void) {
    if (!DMDesktopTypingWindowCan()) { DMLog(@"[desktop] rename window: the window class or initializer is missing (the field stays in the desktop)"); return nil; }
    if (!gDesktopRenameWindow) {
        @try {
            Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
            SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
            Class sub = objc_getClass("MSBDesktopRenameWindow");
            if (!sub) {
                sub = objc_allocateClassPair(base, "MSBDesktopRenameWindow", 0);
                if (!sub) return nil;
                class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMDesktopRenameHitTest, "@@:{CGPoint=dd}@");
                class_addMethod(sub, @selector(canBecomeKeyWindow), (IMP)DMDesktopRenameYes, "B@:");
                class_addMethod(sub, NSSelectorFromString(@"_canBecomeKeyWindow"), (IMP)DMDesktopRenameYes, "B@:");
                class_addMethod(sub, @selector(layoutSubviews), (IMP)DMDesktopRenameLayout, "v@:");
                SEL turnSel = NSSelectorFromString(@"activeInterfaceOrientationDidChangeToOrientation:willAnimateWithDuration:fromOrientation:");
                Method turn = class_getInstanceMethod(base, turnSel);
                NSString *turnArgs = DMDesktopTurnArgs(turn);
                if ([turnArgs isEqualToString:@"v@:qdq"]) class_addMethod(sub, turnSel, (IMP)DMDesktopRenameTurned, method_getTypeEncoding(turn));
                else DMLog([NSString stringWithFormat:@"[desktop] rename window: SpringBoard's turn call is %@ here: fitted in its own layout pass only", turnArgs ?: @"missing"]);
                objc_registerClassPair(sub);
            }
            UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarDesktopRename");
            if (!w) return nil;
            w.backgroundColor = [UIColor clearColor];
            w.hidden = YES;
            UIView *r = [UIView new]; r.backgroundColor = [UIColor clearColor];
            [w addSubview:r];
            gDesktopRenameRotator = r; gDesktopRenameWindow = w;
            DMDesktopEditMenuWatch();   // (iPadOS 15: a turn's hide of UIKit's edit menu is undone, 1.8.8.3)
            DMSnapInvalidate();
            DMLog([NSString stringWithFormat:@"[desktop] rename window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[desktop] rename window failed: %@", e]); return nil; }
    }
    DM_FEATURE_MARK("desktop-rename-window");
    UIWindow *w = gDesktopRenameWindow;
    CGFloat level = DMDesktopRenameLevel();
    if (fabs(w.windowLevel - level) > 0.01) w.windowLevel = level;
    if (w.hidden) w.hidden = NO;
    if (gDesktopRenameRotator.superview != w) [w addSubview:gDesktopRenameRotator];
    DMDesktopRenameFit();
    DMLog([NSString stringWithFormat:@"[desktop] the name is typed in its own window at level %.1f (above the apps, the Dock and our windows)", level]);
    return gDesktopRenameRotator;
}
static void DMDesktopRenameHostDone(void) {
    UIWindow *w = gDesktopRenameWindow;
    if (w && !w.hidden) w.hidden = YES;
}
// ---- the desktop's typing (1.8.8.1: a name edited on the desktop, or a sticky note typed in -- one or the other, in that one window) ----
static BOOL DMDesktopTypingNow(void);   // (below: a name or a note is being typed)
static BOOL DMStickyGripAt(CGPoint sp);   // (DesktopNotes.h: one of the note's resize grips is at that screen point)
// Is this SCREEN point what the typing window shows: the name's field (4 pt around it too, as before 1.8.8.1), the note being typed in with its
// grips, the edit menu or loupe UIKit draws in that window? Only on the iPad's screen, where that window is: a touch on the TV at the same numbers
// is not the typing's (the check's item 6).
__attribute__((noinline)) static BOOL DMDesktopTypingWindowTakes(CGPoint sp, UIScreen *screen) {
    UIWindow *w = gDesktopRenameWindow;
    if (!w || w.hidden || w.alpha < 0.01 || (screen && screen != [UIScreen mainScreen]) || !DMDesktopTypingNow()) return NO;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    for (UIView *v in gDesktopRenameRotator.subviews)
        if ([v isKindOfClass:[UITextField class]] && !v.hidden && CGRectContainsPoint(CGRectInset([v convertRect:v.bounds toCoordinateSpace:scr], -4.0, -4.0), sp)) return YES;
    UIView *hit = nil;
    @try { hit = [w hitTest:[w convertPoint:sp fromCoordinateSpace:scr] withEvent:nil]; } @catch (NSException *e) { hit = nil; }
    return hit != nil;   // (the window answers only for its own views: DMDesktopRenameHitTest)
}
// The touch at this SCREEN point is the desktop's typing: on what its window shows (above), or a key of our own on-screen keyboard and what the
// keyboard's windows draw (its edit menu, dictation, emoji: NativeWindow.h DMPointOnOwnKeyboard). Asked where a touch begins: the desktop
// (-dm_touchBegan:) and the native windows (DMNativeTouchBegan): there a caret tap or a key over an active Finder window made Finder active, which
// took the keys and ended the typing (sticky-notes.md Feasibility 2a).
__attribute__((noinline)) static BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen) {
    if (!DMDesktopTypingNow() || (screen && screen != [UIScreen mainScreen])) return NO;
    return DMDesktopTypingWindowTakes(sp, screen) || DMPointOnOwnKeyboard(sp);
}
// A touch on the typing window's views, for SpringBoard's system gestures (StatusBar.x, DMNativeSysGestures). Stage Manager's window gestures see
// every touch through the system gesture window and only ask what window card lies under the finger: a tap on the field brought the app window
// under it forward (iPad 2, 16.7.7, 1.6.0) -- they leave such a touch alone, as one on a native window; by the window's own hit test, so a tap on
// the edit menu drawn there is spared too (the check's item 3). Our keyboard's keys are not counted here: only the tap-to-front gesture leaves
// them (DMSMTapToFrontOnOwnKeyboard), the Home and App Switcher swipes from the bottom edge stay. *onGrip: on a sticky note's resize grip (the
// screen-edge pulls leave that drag to the note).
__attribute__((noinline)) static BOOL DMDesktopTypingTouch(UITouch *t, BOOL *onGrip) {
    if (onGrip) *onGrip = NO;
    if (!t || !DMDesktopTypingNow()) return NO;
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    if (!DMDesktopTypingWindowTakes(p, screen)) return NO;
    if (onGrip) *onGrip = DMStickyGripAt(p);
    return YES;
}
@implementation DMDesktop {
    __weak UIView *_list;                                  // page 1's icon list (SBIconListView), our superview
    NSArray<DMFinderItem *> *_items, *_volItems;
    NSMutableDictionary<NSString *, DMDesktopItemView *> *_views;   // by name
    NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *_places; // by name: @[fx, fy], the icon's centre as a fraction of the free area
    NSMutableSet<NSString *> *_hiddenNames;                // by name: the icons whose own Hide Name was chosen (DesktopNames.h)
    NSDictionary<NSString *, NSNumber *> *_inodes;         // by name, from the last listing (a rename keeps the place)
    NSSet<NSString *> *_fresh;                             // names new in the last listing
    NSMutableSet<NSString *> *_back;                       // names back from the Trash in the last listing (placed last)
    NSMutableOrderedSet<NSString *> *_sel;                 // selected paths
    dispatch_source_t _watch; BOOL _watchPending, _listing, _relist;
    NSSet<NSString *> *_noBundle; NSMutableSet<NSString *> *_drawnNoBundle; NSMutableDictionary<NSString *, NSNumber *> *_noBundleSince; NSMutableDictionary<NSString *, NSDictionary *> *_writing; BOOL _arrivingPending;   // (items still arriving: common/DesktopSettle.h)
    CGFloat _side, _cellW, _cellH; UIFont *_font; UIColor *_textColor, *_shadowColor;
    UIImage *_folderImage; CGFloat _folderImageSide;
    NSString *_iconSig; CFTimeInterval _sigAt, _listAt;
    BOOL _placeDirty; CGRect _placedArea; CGSize _placedCell; NSInteger _piled;   // (a layout pass only when what it depends on changed, see -dm_placeAgain)
    CGRect _areaSeen; CFTimeInterval _areaSeenAt;   // (the free area as last seen by the tick, and since when: a pass once it has settled, 1.8.8.2)
    BOOL _syncPending; NSUInteger _saveGen;
    BOOL _folderMissing, _listFailed; dev_t _watchDev; ino_t _watchIno; CFTimeInterval _watchCheckedAt;   // (the folder watched: which one, see -dm_tick)
    BOOL _editing, _hasKeys, _renameNew;
    NSString *_lastTapPath; CFTimeInterval _lastTapAt; BOOL _lastTapPointer;
    // an icon lifted by a drag (see -dm_event:)
    DMDesktopItemView *_armed; BOOL _lifted;
    NSArray<DMDesktopItemView *> *_dragViews; CGPoint _dragGrab, _dragTrueGrab, _dragLiftAt, _dragLiftBefore; double _dragLiftCaught; CGRect _dragUnion;
    DMFDrag *_drag;   // (Finder's drag that lift started: what its drop did, -dm_dragEnded)
    // the selection rectangle on the empty desktop: a pointer's drag, or a finger held 0.35 s and then moved
    UIView *_band; CGPoint _bandStart; NSOrderedSet<NSString *> *_bandBase;
    // a finger on the desktop, followed from SpringBoard's events (-dm_event:): held, then moved -- an icon's drag, or the rectangle
    __weak UITouch *_track; __weak DMDesktopItemView *_trackView; CGPoint _trackDown, _trackLast; CFTimeInterval _trackAt; int _trackMode; BOOL _trackPointer;   // (1 drag, 2 rectangle)
    __weak UITouch *_pressTouch;   // (the touch of the press followed last, kept past its end: the desktop tap that ends it is matched by it, 1.8.8.2)
    CFTimeInterval _touchBeganAt;  // (when any touch last began in SpringBoard: a note's bar tapped once types after the double tap's time only if none did, 1.8.8.2)
    CGPoint _trackRest; CFTimeInterval _trackRestAt;   // (where the finger last came to rest, and since when: -dm_holdCheck: opens no menu under a finger on its way)
    BOOL _trackSecondary;   // (the press is a pointer's secondary click: its menu is ours, over the windows -- see -contextMenuInteraction:configurationForMenuAtLocation:)
    BOOL _holdMenu;         // (a finger's hold opened our menu for this press, -dm_holdCheck:: a move now closes it and drags)
    BOOL _trackMoved;       // (this press went past its drag distance, whoever took it then: a tap it ends in never types in a sticky note, 1.8.8.2 B78)
    CFTimeInterval _ownMenuAt;   // (the press -- its _trackAt -- a pointer's menu of ours was opened for: once per press)
    NSInteger _trackFinger; NSTimeInterval _trackStamp;   // (the finger behind it, and the time of the last report of it used: see DMDesktopTouchFinger)
    MSBDTouchOwner _trackOwner;   // (whose the press is, decided once: the desktop's, or given away to the Dock's swipe down -- DesktopHold.h)
    // Haptic Touch menus (UIKit's, in our Mac look like the app icons' -- StatusBar.x's context menu theme): on each icon, and on the empty desktop
    UIContextMenuInteraction *_bgMenu; UIView *_bgAnchor;
    NSHashTable<UIGestureRecognizer *> *_menuGRs;           // (the menus' own gestures: never held up or cancelled by ours)
    __weak UIContextMenuInteraction *_menuOpen;
    __weak UIContextMenuInteraction *_menuClosing; CFTimeInterval _menuClosingAt;   // (a menu whose close is still playing, since when: -dm_menuLetsGo:)
    // icons that arrive soon after a drop or New Folder: placed where it happened
    CGPoint _arrivePoint; CFTimeInterval _arriveUntil; NSInteger _arriveLeft;
    NSArray<NSString *> *_selectWhenListed; NSString *_renameWhenListed;
    UITextField *_renameField; NSString *_renamePath; __weak UIWindow *_keyBefore; CGRect _renameHome;   // (_renameHome: screen points)
    BOOL _renamePlaced;   // (the field had its first place: later moves are animated)
    DMNotesState *_notes;   // (1.8.8.1: the sticky notes on this desktop -- DesktopNotes.h)
}
- (instancetype)initWithFolder:(NSString *)folder {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    DM_FEATURE_MARK("desktop-icons");
    _folder = [folder copy];
    _views = [NSMutableDictionary dictionary]; _sel = [NSMutableOrderedSet orderedSet];
    self.backgroundColor = [UIColor clearColor];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    CFPreferencesAppSynchronize(kDesktopDomain);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("places"), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSDictionary *stored = v ? CFBridgingRelease(v) : nil;
    _places = [NSMutableDictionary dictionary];
    if ([stored isKindOfClass:[NSDictionary class]]) for (NSString *k in stored) { NSArray *p = stored[k]; if ([k isKindOfClass:[NSString class]] && [p isKindOfClass:[NSArray class]] && p.count == 2) _places[k] = p; }
    CFPropertyListRef hn = CFPreferencesCopyValue(CFSTR("hiddenNames"), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _hiddenNames = DMNamesHiddenFromStored(hn ? CFBridgingRelease(hn) : nil);   // (the icons whose own Hide Name was chosen, by name)
    // icons: tap / double tap, a finger's hold-and-move (drag; holding still opens the Haptic Touch menu), a pointer's drag
    _menuGRs = [NSHashTable weakObjectsHashTable];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tap:)];
    tap.delegate = self; tap.name = @"dm.desktop.tap";
    if (@available(iOS 13.4, *)) tap.buttonMaskRequired = UIEventButtonMaskPrimary;
    [self addGestureRecognizer:tap];
    // (a finger's hold-and-move is followed from SpringBoard's events, -dm_event: -- a long press of ours could never begin next to UIKit's menu)
    // the empty desktop (gestures on the icon list itself, only for touches on its empty space): the selection rectangle -- a pointer's drag, or a
    // finger held 0.35 s and moved (a quicker swipe still turns the page) -- and its Haptic Touch menu (a held finger, or a right click)
    _bgMenu = [[UIContextMenuInteraction alloc] initWithDelegate:self];
    [self dm_noteInit];   // (its sticky notes' layer, under every icon; the store asked for)
    [self dm_volumesChanged];
    [self dm_watch];
    [self dm_list];
    return self;
}

// ---- where it is: page 1 of the Home Screen ----
// The desktop covers its page of the screen: the list's own bounds, or, where the list lies off its page (the Dock at a screen side moves each page's icon list
// away from it, dock/Dock.x DMDockSideHomeFrame), the page's place in the list -- so the files keep to the screen, and to the Dock's own rule, as ever.
// Worked out from `bounds`, `center`, and the scroll view's `bounds` and `contentOffset`, never through `list.frame` or `-convertRect:...` (`frame` and view
// conversions are undefined and become non-finite or CGRectInfinite when a 3D page-scroll tweak applies a perspective transform to `list.layer`).
static inline CGRect DMDesktopUntransformedFrameInSuperview(UIView *v) {
    if (!v) return CGRectZero;
    CGRect b = v.bounds;
    CGPoint c = v.center;
    if (!DMDesktopFrameOK(b) || !isfinite(c.x) || !isfinite(c.y) || fabs(c.x) > 1e6 || fabs(c.y) > 1e6) return CGRectZero;
    CGPoint a = v.layer ? v.layer.anchorPoint : CGPointMake(0.5, 0.5);
    CGFloat ax = (isfinite(a.x) && a.x >= 0.0 && a.x <= 1.0) ? a.x : 0.5;
    CGFloat ay = (isfinite(a.y) && a.y >= 0.0 && a.y <= 1.0) ? a.y : 0.5;
    CGRect r = CGRectMake(c.x - b.size.width * ax, c.y - b.size.height * ay, b.size.width, b.size.height);
    return DMDesktopFrameOK(r) ? r : CGRectZero;
}
static CGRect DMDesktopPageFrameIn(UIView *list) {
    if (!list) return CGRectZero;
    CGRect lb = list.bounds;
    if (!DMDesktopFrameOK(lb)) return CGRectZero;
    UIView *scroll = list.superview;
    if (![scroll isKindOfClass:[UIScrollView class]]) return lb;
    CGRect sb = scroll.bounds;
    CGFloat pw = sb.size.width;
    if (!DMDesktopFrameOK(sb) || !(pw >= 100.0)) return lb;
    CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
    if (!DMDesktopFrameOK(lf)) return lb;
    CGPoint co = [(UIScrollView *)scroll contentOffset];
    CGFloat off = (isfinite(co.x) && fabs(co.x) <= 1e6) ? co.x : sb.origin.x;
    CGFloat lx = lf.origin.x;
    if (list.layer && !CATransform3DIsIdentity(list.layer.transform) && fabs(lx - off) < 1.0) {
        CGRect pinned = CGRectMake(lb.origin.x, lb.origin.y, pw, lb.size.height);
        return DMDesktopFrameOK(pinned) ? pinned : lb;
    }
    CGFloat px = round(lx / pw) * pw;
    CGRect r = CGRectMake(lb.origin.x + (px - lx), lb.origin.y, pw, lb.size.height);
    return DMDesktopFrameOK(r) ? r : lb;
}
// Page 1's icon list: the root folder view's own first icon list (-iconListViewAtIndex:0; the Today View page, when it is a page, is no icon list).
// Where that is not answered, the icon list (SBIconListView) in the root folder's scroll view (SBIconScrollView) nearest the start: the leftmost, the
// rightmost in a right-to-left language, where iPadOS lays the pages out from the right (iPad 2, Hebrew: page 1 at x 3072, page 4 at x 768 -- before
// 1.3.3 the desktop went on the last page there). Found once, checked on every tick (cheap), looked for again when it is gone.
// (SBIconController through DMSBManager: +sharedInstance on 15/16, as before; iPadOS 17+ only once SpringBoard has made it, +sharedInstanceIfExists
//  -- nil until then, and the next tick looks again)
static UIView *DMDesktopFindPageOne(void) {
    id ic = DMSBManager("SBIconController");
    UIViewController *rfc = DMCall(DMCall(ic, @"iconManager"), @"rootFolderController");
    if (![rfc isKindOfClass:[UIViewController class]] || !rfc.isViewLoaded) return nil;
    Class sc = objc_getClass("SBIconScrollView"), lc = objc_getClass("SBIconListView");
    if (!sc || !lc) return nil;
    {
        SEL rootView = NSSelectorFromString(@"rootFolderView"), folderView = NSSelectorFromString(@"folderView"), atIndex = NSSelectorFromString(@"iconListViewAtIndex:");
        id rfv = [rfc respondsToSelector:rootView] ? ((id (*)(id, SEL))objc_msgSend)(rfc, rootView) : [rfc respondsToSelector:folderView] ? ((id (*)(id, SEL))objc_msgSend)(rfc, folderView) : nil;
        UIView *first = [rfv respondsToSelector:atIndex] ? ((id (*)(id, SEL, unsigned long long))objc_msgSend)(rfv, atIndex, 0) : nil;
        if ([first isKindOfClass:lc] && !first.hidden && [first.superview isKindOfClass:sc]) return first;
    }
    NSMutableArray *todo = [NSMutableArray arrayWithObject:rfc.view];
    UIView *scroll = nil;
    for (int depth = 0; depth < 8 && todo.count && !scroll; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) { if ([v isKindOfClass:sc]) { scroll = v; break; } [next addObjectsFromArray:v.subviews]; }
        todo = next;
    }
    UIView *first = nil;
    BOOL rtl = scroll.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    for (UIView *l in scroll.subviews) {
        if (![l isKindOfClass:lc] || l.hidden) continue;
        CGRect lf = DMDesktopUntransformedFrameInSuperview(l), ff = first ? DMDesktopUntransformedFrameInSuperview(first) : CGRectZero;
        if (!DMDesktopFrameOK(lf)) continue;
        if (!first || !DMDesktopFrameOK(ff) || (rtl ? lf.origin.x > ff.origin.x : lf.origin.x < ff.origin.x)) first = l;
    }
    return first;
}
static BOOL DMDesktopEditing(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    return [im respondsToSelector:@selector(isEditing)] && ((BOOL (*)(id, SEL))objc_msgSend)(im, @selector(isEditing));
}
// The empty desktop's Edit Home Screen (its menu, 1.7.2 item 15): jiggle mode through the icon manager's own switch, -[SBHIconManager setEditing:],
// only where it is there with the type it was checked to have (v20@0:8B16) -- else the row is left out.
static id DMDesktopHomeEditor(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    Method m = im ? class_getInstanceMethod([im class], @selector(setEditing:)) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", "v20@0:8B16") ? im : nil;
}
static void DMDesktopEditHomeScreen(void) {
    id im = DMDesktopHomeEditor();
    if (!im) return;
    DM_FEATURE_MARK("desktop-edit-home");
    DMLog(@"[desktop] Edit Home Screen (the empty desktop's menu)");
    ((void (*)(id, SEL, BOOL))objc_msgSend)(im, @selector(setEditing:), YES);
}
- (void)dm_detach {
    [self dm_noteEnd:@"the desktop was taken off its page"];
    [self dm_notePagesOff];   // (1.8.8.2 F36: the notes' layers on other pages go with it, put back by the next tick)
    [self dm_endRename:NO];
    [self dm_setHasKeys:NO];
    if (_bgMenu.view) { [_menuOpen dismissMenu]; [_bgMenu.view removeInteraction:_bgMenu]; }
    [self removeFromSuperview];
    _list = nil;
}
// Gone for good (Show Desktop Icons or Finder off): the folder's watch is cancelled -- a source released without it keeps its descriptor and its
// kernel event -- and the Dock is never left under the Home Screen for a menu of ours.
- (void)dm_teardown {
    [self dm_detach];
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    DMDesktopDockUnder(@"menu", NO, 0);
}
- (void)dealloc { if (_watch) dispatch_source_cancel(_watch); }
- (void)dm_tick {
    if (gDesktopKeysLock && ![[DMActiveApp() bundleIdentifier] ?: @"" isEqualToString:gDesktopKeysFront]) {   // (another app came to the front: the keys are its)
        DMLog(@"[desktop] another app came to the front: the desktop's keys go");
        [self dm_setHasKeys:NO];
    }
    // (no app active and the desktop has the keys, but no lock yet: a window's scene took the focus back after the lock was asked for -- Quick Look closed
    //  and SpringBoard's focus went to the Zetsu window a moment later, review 1.8.4.2 pass 2 L1; DMDesktopKeysFocus returns at once when nothing is to be taken)
    if (_hasKeys && !gDesktopKeysLock && !DMActiveApp()) DMDesktopKeysFocus(YES);
    UIView *list = _list;
    BOOL ok = list && self.superview == list && list.window && list.superview;
    if (ok) {   // (still page 1: no list further left in the same scroll view -- a page was added, moved or hidden)
        static CFTimeInterval checked; if (CACurrentMediaTime() - checked > 2.0) { checked = CACurrentMediaTime();
            CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
            if (DMDesktopFrameOK(lf)) for (UIView *o in list.superview.subviews) if (o != list && [o isKindOfClass:[list class]] && !o.hidden) {
                CGRect of = DMDesktopUntransformedFrameInSuperview(o);
                if (DMDesktopFrameOK(of) && of.origin.x < lf.origin.x) ok = NO;
            }
        }
    }
    if (!ok) {
        UIView *found = DMDesktopFindPageOne();
        if (found && found != list) {
            [self dm_detach];
            _list = found;
            if (DMDesktopFrameOK(DMDesktopPageFrameIn(found))) self.frame = DMDesktopPageFrameIn(found);
            [found insertSubview:self atIndex:0];   // (behind the app icons and widgets)
            [self dm_addMenu:_bgMenu to:found];
            _iconSig = nil;
            DMLog([NSString stringWithFormat:@"[desktop] on page 1 (%@ %@), %lu icons", NSStringFromClass([found class]), NSStringFromCGRect(found.bounds), (unsigned long)_items.count]);
            [self dm_placeAgain];
        }
        if (!found) { [self dm_noteTick]; return; }   // (1.8.8.1: page 1 torn down -- a full-screen window under the Stage Manager engine: a note being typed in ends)
    }
    // (jiggle mode: the desktop steps aside, the Home Screen is being arranged; the same while a Guided Access session keeps the iPad in one app --
    //  the files would open in other apps, and Guided Access does not know our icons: 1.3.7, audit M-7)
    BOOL guided = MSBDGuidedAccessActive();
    BOOL editing = DMDesktopEditing() || guided;
    if (editing != _editing) {
        _editing = editing;
        [self dm_noteMarkPagesDirty];
        if (editing) { [self dm_endRename:YES]; [_sel removeAllObjects]; [self dm_showSelection]; }
        self.userInteractionEnabled = !editing;
        for (UIGestureRecognizer *m in _menuGRs) if (m.view == _list) m.enabled = !editing;   // (jiggle mode: the empty page's long press is the Home Screen's again)
        [UIView animateWithDuration:0.2 animations:^{ self.alpha = editing ? 0.0 : 1.0; }];
        static BOOL asideForGuided = NO; if (editing) asideForGuided = guided;   // (the reason it began, for the line that says it ended)
        DMLog([NSString stringWithFormat:@"[desktop] %@ %@: icons %@", asideForGuided ? @"Guided Access" : @"stepping aside (Home Screen editing)", editing ? @"began" : @"ended", editing ? @"hidden" : @"back"]);
    }
    // (never left under the Home Screen for a menu that is gone: a close whose completion never came -- an interaction taken off its view while its
    //  menu closed, -dm_detach -- kept the Dock's window low until the next desktop menu closed; the same safety as the Home Screen icon menus')
    if (!_menuOpen && self.window && [gDockUnderReasons containsObject:@"menu"] && !(_menuClosing && CACurrentMediaTime() - _menuClosingAt < 1.0)
        && !DMDesktopMenuShown(self.window)) { DMDesktopDockUnder(@"menu", NO, 0); DMLog(@"[desktop] a menu went without its close finishing: the Dock back (safety reset)"); }
    [self dm_followPage];
    if (CACurrentMediaTime() - _sigAt > 1.0) {   // (an app icon or widget added, moved or removed on page 1: icons that would be under it move)
        _sigAt = CACurrentMediaTime();
        NSString *sig = [self dm_iconSignature];
        if (![sig isEqualToString:_iconSig]) { _iconSig = sig; [self dm_placeAgain]; }
        // (the free area changed and held -- the Dock measured after a respring, a taller Dock seen --: the pass that depends on it, page 1's notes
        //  and the icons, as another page's notes already follow it; 1.8.8.2, seen on iPadOS 17.5.1, common/StickyNotes.h MSBDStickyAreaSettled)
        if (MSBDStickyAreaSettled([self dm_area], &_areaSeen, &_areaSeenAt, _sigAt, _placedArea) && !_placeDirty) {
            _placeDirty = YES;
            DMLog([NSString stringWithFormat:@"[desktop] the free area settled at %@ (the last pass had %@): laid out again", NSStringFromCGRect(_areaSeen), NSStringFromCGRect(_placedArea)]);
        }
    }
    if (_placeDirty && !_editing && [self dm_pageShowing]) [self setNeedsLayout];   // (a pass held back while page 1 wasn't showing, or in jiggle mode)
    if (CACurrentMediaTime() - _watchCheckedAt > 2.0) {   // (the folder made again -- by the Files app, after it was removed elsewhere: watched and read again)
        _watchCheckedAt = CACurrentMediaTime();
        struct stat st;
        if (lstat(_folder.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode) && (st.st_dev != _watchDev || st.st_ino != _watchIno)) {
            DMLog(@"[desktop] the Desktop folder is there again: watched and read again");
            [self dm_watch]; [self dm_list];
            _watchDev = st.st_dev; _watchIno = st.st_ino;   // (tried for this folder: not again every 2 s if it can't be watched)
        }
    }
    [self dm_noteTick];   // (a note being typed in: the ways that end it, the window's level; a store not readable yet)
}
- (void)setFrame:(CGRect)frame {
    if (!DMDesktopFrameOK(frame)) {
        if (CGRectIsEmpty(self.bounds) && DMDesktopRectFinite(frame)) [super setFrame:CGRectZero];
        return;
    }
    [super setFrame:frame];
}
- (void)dm_followPage {
    if (!_list || self.superview != _list) return;
    UIView *scroll = _list.superview;
    if ([scroll isKindOfClass:[UIScrollView class]] && _list.layer && !CATransform3DIsIdentity(_list.layer.transform) && DMDesktopFrameOK(self.frame)) {
        CGRect sb = scroll.bounds, lf = DMDesktopUntransformedFrameInSuperview(_list);
        CGPoint co = [(UIScrollView *)scroll contentOffset];
        CGFloat pw = sb.size.width, off = (isfinite(co.x) && fabs(co.x) <= 1e6) ? co.x : sb.origin.x;
        if (pw >= 100.0 && DMDesktopFrameOK(lf) && fabs(lf.origin.x - off) < 1.0) return;
    }
    CGRect f = DMDesktopPageFrameIn(_list);
    if (DMDesktopFrameOK(f) && !CGRectEqualToRect(self.frame, f)) self.frame = f;
}
- (NSArray<NSValue *> *)dm_occupied { return [self dm_occupiedIn:_list into:self]; }   // page 1's app icons, folders and widgets (icon views), a little larger: never under a desktop icon
// (any Home Screen page's, in any view's space: a page's sticky notes keep clear of that page's own, 1.8.8.2 F36)
- (NSArray<NSValue *> *)dm_occupiedIn:(UIView *)list into:(UIView *)space {
    NSMutableArray *a = [NSMutableArray array];
    if (!list || !space) return a;
    Class iv = objc_getClass("SBIconView");   // (not the list's invisible focus guides: they pushed icons off where they were dropped)
    for (UIView *v in list.subviews) if (v != self && !v.hidden && v.alpha > 0.01 && v.bounds.size.width > 8.0 && ((iv && [v isKindOfClass:iv]) || [NSStringFromClass([v class]) containsString:@"Widget"]))
        [a addObject:[NSValue valueWithCGRect:CGRectInset([list convertRect:v.frame toView:space], -4.0, -4.0)]];   // (in the desktop's own space: the page's)
    // the page dots (SpringBoard's scroll accessory, above the Dock): it is above the desktop and takes the touches there -- an icon placed on it
    // could not be pressed, a long press started the Home Screen's editing instead (iPad 2 landscape, dots at {444, 622, 136.5, 40})
    UIView *root = list.superview;
    while (root && ![NSStringFromClass([root class]) containsString:@"RootFolderView"]) root = root.superview;
    NSMutableArray<UIView *> *todo = root ? [NSMutableArray arrayWithArray:root.subviews] : [NSMutableArray array];
    for (NSUInteger k = 0; k < todo.count && k < 60; k++) {
        UIView *x = todo[k];
        if (x.hidden || x.alpha < 0.01) continue;
        if ([NSStringFromClass([x class]) containsString:@"ScrollAccessoryView"]) { if (x.bounds.size.width > 8.0) [a addObject:[NSValue valueWithCGRect:CGRectInset([x convertRect:x.bounds toView:space], -4.0, -4.0)]]; continue; }
        if (![x isKindOfClass:[UIScrollView class]]) [todo addObjectsFromArray:x.subviews];   // (not into the pages themselves)
    }
    return a;
}
- (NSString *)dm_iconSignature {
    NSMutableString *s = [NSMutableString stringWithFormat:@"%.0fx%.0f|", _list.bounds.size.width, _list.bounds.size.height];
    for (NSValue *r in [self dm_occupied]) { CGRect f = r.CGRectValue; [s appendFormat:@"%.0f,%.0f,%.0f,%.0f;", f.origin.x, f.origin.y, f.size.width, f.size.height]; }
    return s;
}
// The free area: the page minus the menu bar and the Dock (the native windows' desktop, which is the screen's: page 1 fills the screen).
// (a desktop not on its page yet -- made while page 1 is not there, its bounds still zero -- has an empty free area at its middle, never CGRectNull:
//  CGRectInset of a zero rect is CGRectNull, an infinite origin, and the sticky notes made then got frames that are not finite, 1.8.8.2)
// (1.8.8.4: and beside the Recent Windows Strip's band while the Home Screen keeps it, RecentStrip.h: the files and notes are shown beside it; their
//  saved places stay shares of the area without it, -dm_placesArea:, so nothing is rewritten and with the band gone they are back exactly)
- (CGRect)dm_area { return DMRStripHomeAreaBeside([self dm_areaBeforeStrip]); }
- (CGRect)dm_areaBeforeStrip {
    CGRect d = DMNativeDesktop(), b = self.bounds;
    CGRect a = CGRectIntersection(CGRectInset(d, 6.0, 4.0), b);
    if (!CGRectIsNull(a) && a.size.height >= 100.0) return a;
    CGRect in = CGRectInset(b, 6.0, 30.0);
    return CGRectIsNull(in) ? CGRectMake(CGRectGetMidX(b), CGRectGetMidY(b), 0, 0) : in;
}

// ---- looks: the Home Screen's own icon size and label ----
- (void)dm_measure {
    UIView *sample = nil;
    Class iv = objc_getClass("SBIconView");
    CGFloat best = 0;
    for (UIView *v in _list.subviews) {   // (an app icon's picture: the smallest square one -- a widget's is larger; it sits inside a container or two)
        if (!iv || ![v isKindOfClass:iv]) continue;
        NSMutableArray *q = [NSMutableArray arrayWithArray:v.subviews];
        for (NSUInteger k = 0; k < q.count && k < 40; k++) {
            UIView *c = q[k];
            if (![NSStringFromClass([c class]) containsString:@"IconImageView"]) { [q addObjectsFromArray:c.subviews]; continue; }
            CGSize z = c.bounds.size;
            if (fabs(z.width - z.height) < 1.0 && z.width > 20.0 && (!best || z.width < best)) { best = z.width; sample = v; }
            break;
        }
    }
    if (!best) { SEL s = NSSelectorFromString(@"iconImageSize"); if ([_list respondsToSelector:s]) best = ((CGSize (*)(id, SEL))objc_msgSend)(_list, s).width; }
    // (1.7.5: Settings' Icon Size when it was set, else the Home Screen's own size as always; the Home Screen's size is published for Settings' slider)
    _side = MSBDDesktopIconSide(gDesktopIconSize > 0, gDesktopIconSize, best, _side);
    if (best > 20.0) {
        static int homeToken = 0; static unsigned long long published = 0;
        unsigned long long st = MSBDDesktopHomeSideState(best);
        if (st != published && (homeToken || notify_register_check(MSBD_DESKTOP_HOMESIDE_STATE, &homeToken) == NOTIFY_STATUS_OK)) { notify_set_state(homeToken, st); published = st; }
    }
    UIFont *font = nil; UIColor *text = nil, *shadow = nil;
    @try {   // (the app names' own font and legibility colours, from an app icon of the page -- they follow the wallpaper, as the names do;
             //  asked from the icon view, not its label: with the names hidden the label has no parameters, M1 3 Oct)
        id f = DMCall(sample, @"displayedLabelFont") ?: DMCall(sample, @"labelFont");
        id params = DMCall(sample, @"_labelImageParameters") ?: DMCall(DMCall(sample, @"labelView"), @"imageParameters");
        if (![f isKindOfClass:[UIFont class]]) f = DMCall(params, @"font");
        if ([f isKindOfClass:[UIFont class]]) font = f;
        SEL legSel = NSSelectorFromString(@"_legibilitySettingsWithParameters:");
        id leg = params && [sample respondsToSelector:legSel] ? ((id (*)(id, SEL, id))objc_msgSend)(sample, legSel, params) : DMCall(DMCall(sample, @"labelView"), @"legibilitySettings");
        id pc = DMCall(leg, @"primaryColor"); if ([pc isKindOfClass:[UIColor class]]) text = pc;
        id sc = DMCall(leg, @"shadowColor"); if ([sc isKindOfClass:[UIColor class]]) shadow = sc;
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[desktop] the app names' look could not be read: %@", e.reason]); }
    { static BOOL told; if (!told && sample) { told = YES; DMLog([NSString stringWithFormat:@"[desktop] the app names' look: font %@, colours %@", font ? @"read" : @"not readable (a stand-in)", text ? @"read" : @"stand-ins"]); } }
    if (sample) gDesktopLookRead = (font ? 1 : 0) | (text ? 2 : 0) | 4 | (best > 20.0 ? 8 : 0);
    {   // (1.7.9 item 4: the Home Screen's app icon shape, where Settings' App Icon Corner Radius starts -- read again when it can have changed)
        MSBDIconImageInfo home; NSString *from = DMDesktopHomeIconInfo(_list, sample, best, &home);
        BOOL engine = gDesktopHomeEngine;
        if (from) DMDesktopThemeCornerRead(home, from);
        if (gDesktopHomeEngine != engine && gDesktopAppCorner >= 0) [self dm_appIconsRedraw];   // (18: the Home Screen's icons were read after these were drawn)
    }
    _font = font ?: _font ?: [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    _textColor = text ?: _textColor ?: [UIColor whiteColor];
    _shadowColor = shadow ?: _shadowColor ?: [UIColor colorWithWhite:0 alpha:0.5];
    double cw = 0, ch = 0; MSBDDesktopIconCell(_side, _font.lineHeight, &cw, &ch);   // (grid spacing and the name's width follow the icon: DesktopIconSize.h)
    _cellW = cw; _cellH = ch;
}
// Settings' Icon Size changed (1.7.5 item 4; one notification per 4 pt step while its slider is dragged): the new side at once -- cells, grid
// spacing and the names' width with it; the placing pass that the new cell brings keeps every stored place (an icon that no longer fits where it is
// goes to the nearest free spot for now, its place kept for when it fits again). The pictures scale meanwhile and are drawn again at the new size
// once the slider rests (0.3 s).
- (void)dm_iconSizeChanged {
    CGFloat before = _side;
    [self dm_measure];
    if (fabs(_side - before) < 0.01) return;
    DM_FEATURE_MARK("desktop-icon-size");
    DMLog([NSString stringWithFormat:@"[desktop] icon size %.1f -> %.1f pt (cell %.0f x %.0f)", before, _side, _cellW, _cellH]);
    for (DMDesktopItemView *v in _views.allValues) { v.side = _side; [v setNeedsLayout]; }
    [self dm_placeAgain];
    static NSUInteger gen = 0; NSUInteger mine = ++gen;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; if (!s || mine != gen) return;
        for (DMFinderItem *it in [s dm_allItems]) { DMDesktopItemView *v = s->_views[it.name]; if (v) v.icon.image = [s dm_imageFor:it view:v] ?: v.icon.image; }
    });
}
// The app icons drawn again (1.7.9 item 4): Settings' App Icon Corner Radius changed (one notification per 1 % step while its slider is dragged --
// each picture is the app's picture before its mask, kept, with the new corner) or a theme engine refreshed its pictures. Folders and files stay.
- (void)dm_appIconsRedraw {
    NSUInteger n = 0;
    for (DMFinderItem *it in _items) {
        if (![it.name hasSuffix:@".app"]) continue;
        DMDesktopItemView *v = _views[it.name];
        if (!v) continue;
        v.icon.image = [self dm_imageFor:it view:v] ?: v.icon.image;
        n++;
    }
    DMLog([NSString stringWithFormat:@"[desktop] app icons drawn again (%lu): corner %@", (unsigned long)n, gDesktopAppCorner >= 0 ? [NSString stringWithFormat:@"%.2f of the side", gDesktopAppCorner] : @"the Home Screen's"]);
}
- (void)dm_themeRefreshed {
    [self dm_measure];   // (the Home Screen's shape: read again, DesktopCorner.h -- gDesktopCornerGen moved on)
    [self dm_appIconsRedraw];
}
// A folder's icon on the desktop: the macOS folder, drawn the same on every iPad (not the Files app's icon, which a theme or iOS itself changes) --
// MacFolder.h DMDesktopDrawFolder, the picture Finder's folders are drawn with too (1.8.7.4 round 2)
- (UIImage *)dm_folderImage {   // (made once per icon size)
    if (_folderImage && fabs(_folderImageSide - _side) < 0.5) return _folderImage;
    CGFloat s = _side;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(s, s)];
    _folderImage = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDesktopDrawFolder(ctx.CGContext, s); }];
    _folderImageSide = s;
    gDesktopFolderFrom = 4;   // (drawn: for the untested-iPadOS diagnostics, DMDesktopDiag)
    return _folderImage;
}
- (UIImage *)dm_imageFor:(DMFinderItem *)it view:(DMDesktopItemView *)v {
    if ([it.name isEqualToString:@MSBD_VOL_KEY_IPAD]) return DMDeskIPadIcon(_side);
    if (MSBDVolIsExternalKey(it.name.UTF8String)) return DMDeskVolIcon(_side, it.path);
    if (it.dir && !it.package && ![it.name hasSuffix:@".app"]) return [self dm_folderImage];
    // (an app, once Settings' App Icon Corner Radius was moved: its picture with that corner -- never set, the Home Screen's look below, as always)
    if (gDesktopAppCorner >= 0) { UIImage *corner = DMDesktopAppCornerIcon(it, _side, gDesktopAppCorner); if (corner) return corner; }
    __weak DMDesktopItemView *wv = v; DMFinderItem *wit = it; CGFloat side = _side;
    UIImage *thumb = DMFinderThumb(it, side, ^{ DMDesktopItemView *x = wv; if (x && x.item == wit) x.icon.image = DMFinderThumb(wit, side, nil) ?: x.icon.image; });
    return thumb ?: DMFinderIconWithAlias(it, side);
}

// ---- the folder: listed, watched ----
- (void)dm_watch {
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    int fd = open(_folder.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) return;
    struct stat st; if (fstat(fd, &st) == 0) { _watchDev = st.st_dev; _watchIno = st.st_ino; }
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK | DISPATCH_VNODE_EXTEND, dispatch_get_main_queue());
    if (!src) { close(fd); return; }
    __weak DMDesktop *ws = self;
    dispatch_source_set_event_handler(src, ^{   // (live: a change made by Finder, the Files app or any app shows at once; several in a row are read once)
        DMDesktop *s = ws; if (!s || s->_watchPending) return;
        s->_watchPending = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMDesktop *s2 = ws; if (!s2) return;
            s2->_watchPending = NO;
            if (![[NSFileManager defaultManager] fileExistsAtPath:s2.folder]) { DMLog(@"[desktop] the Desktop folder is gone"); s2->_watchDev = 0; s2->_watchIno = 0; [s2 dm_watch]; }   // (watched again when it is back, -dm_tick)
            [s2 dm_list];
        });
    });
    dispatch_source_set_cancel_handler(src, ^{ close(fd); });
    dispatch_resume(src);
    _watch = src;
}
- (void)dm_list {
    if (_listing) { _relist = YES; return; }
    _listing = YES;
    NSString *folder = _folder;
    __weak DMDesktop *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        struct stat fst; BOOL missing = lstat(folder.fileSystemRepresentation, &fst) != 0 || !S_ISDIR(fst.st_mode);
        NSArray<DMFinderItem *> *listed = missing ? nil : DMFinderList(folder, NO, NULL), *items = listed ?: @[];
        BOOL failed = !missing && !listed;   // (the folder there but not read: not taken for an empty desktop by the Hide Name record)
        NSMutableDictionary *inodes = [NSMutableDictionary dictionary], *returned = [NSMutableDictionary dictionary];
        NSMutableSet *noBundle = [NSMutableSet set];   // (a copied .app listed before its Info.plist has come: common/DesktopSettle.h)
        for (DMFinderItem *it in items) {
            if ([it.name hasSuffix:@".app"] && ![[NSDictionary dictionaryWithContentsOfFile:[it.path stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleIdentifier"] isKindOfClass:[NSString class]]) [noBundle addObject:it.name];
            struct stat st; if (lstat(it.path.fileSystemRepresentation, &st) == 0) inodes[it.name] = @((unsigned long long)st.st_ino);
            char buf[64]; ssize_t n = getxattr(it.path.fileSystemRepresentation, kFinderDesktopPlaceAttr, buf, sizeof buf - 1, 0, XATTR_NOFOLLOW);   // (back from the Trash)
            if (n > 0) { buf[n] = 0; NSArray *q = [[NSString stringWithUTF8String:buf] componentsSeparatedByString:@","];
                if (q.count == 2) returned[it.name] = @[@(MAX(0.0, MIN(1.0, [q[0] doubleValue]))), @(MAX(0.0, MIN(1.0, [q[1] doubleValue])))]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDesktop *s = ws; if (!s) return;
            s->_listing = NO;
            // (a Haptic Touch menu up or fading: its icon must stay in the window until it is gone -- UIKit raises otherwise, see
            //  DMWaitForContextMenu; the folder is read again then. SpringBoard's own app icon menus don't count: their icons are not ours)
            if (DMWaitForOwnMenus(@"desktop-list", ^{ [ws dm_list]; })) return;
            if (missing != s->_folderMissing) DMLog(missing ? @"[desktop] the Desktop folder is missing: no icons, their places kept" : @"[desktop] the Desktop folder is back");
            s->_folderMissing = missing; s->_listFailed = failed;
            s->_noBundle = noBundle;
            [s dm_setItems:items inodes:inodes returned:returned];
            if (s->_relist) { s->_relist = NO; [s dm_list]; }
        });
    });
}
- (NSArray<DMFinderItem *> *)dm_allItems {
    if (!_volItems.count) return _items ?: @[];
    if (!_items.count) return _volItems;
    return [_volItems arrayByAddingObjectsFromArray:_items];
}
- (void)dm_volumesChanged {
    if (DMWaitForOwnMenus(@"desktop-volumes", ^{ [self dm_volumesChanged]; })) return;
    NSMutableArray<DMFinderItem *> *vols = [NSMutableArray array];
    DMFinderItem *ipad = DMDeskIPadMakeItem();
    if (ipad) [vols addObject:ipad];
    [vols addObjectsFromArray:DMDeskVolMakeItems()];
    _volItems = vols;
    NSSet<NSString *> *volKeys = [NSSet setWithArray:[vols valueForKey:@"name"]];
    NSSet<NSString *> *volPaths = [NSSet setWithArray:[vols valueForKey:@"path"]];
    NSSet<NSString *> *filePaths = [NSSet setWithArray:[_items valueForKey:@"path"] ?: @[]];
    for (NSString *n in [_views allKeys]) {
        if (MSBDVolIsNonFileKey(n.UTF8String) && ![volKeys containsObject:n]) {
            [_views[n] removeFromSuperview];
            [_views removeObjectForKey:n];
        }
    }
    for (NSString *p in [_sel array]) {
        if (![volPaths containsObject:p] && ![filePaths containsObject:p]) [_sel removeObject:p];
    }
    [self dm_measure];
    for (DMFinderItem *it in vols) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) {
            v = [[DMDesktopItemView alloc] initWithFrame:CGRectMake(0, 0, _cellW, _cellH)];
            _views[it.name] = v;
            [self addSubview:v];
            [self dm_addMenu:[[UIContextMenuInteraction alloc] initWithDelegate:self] to:v];
        }
        v.item = it; v.side = _side;
        v.label.font = _font; v.label.text = it.display;
        v.textColor = _textColor;
        v.label.layer.shadowColor = _shadowColor.CGColor; v.label.layer.shadowOffset = CGSizeMake(0, 1); v.label.layer.shadowRadius = 2.0;
        v.icon.image = [self dm_imageFor:it view:v];
        v.selected = [_sel containsObject:it.path];
        v.nameHidden = !DMNameShows(_hiddenNames, it.name, gDesktopHideNames);
        CGFloat wantAlpha = (MSBDVolIsExternalKey(it.name.UTF8String) && DMDriveEjecting(it.path)) ? 0.55 : 1.0;
        if (![_dragViews containsObject:v] && fabs(v.alpha - wantAlpha) > 0.01) v.alpha = wantAlpha;
    }
    _placeDirty = YES;
    [self setNeedsLayout];
}
- (void)dm_setItems:(NSArray<DMFinderItem *> *)items inodes:(NSDictionary *)inodes returned:(NSDictionary *)returned {
    NSSet *names = [NSSet setWithArray:[items valueForKey:@"name"]];
    // (a rename, wherever it was made: the same file -- its inode -- under a new name keeps its place)
    NSMutableDictionary *byInode = [NSMutableDictionary dictionary];
    for (NSString *old in _inodes) if (![names containsObject:old] && _places[old]) byInode[_inodes[old]] = old;
    BOOL changed = NO;
    for (DMFinderItem *it in items) {
        if (_places[it.name] || !inodes[it.name]) continue;
        NSString *old = byInode[inodes[it.name]];
        if (old) { _places[it.name] = _places[old]; [_places removeObjectForKey:old]; changed = YES; DMLog(@"[desktop] a renamed icon keeps its place"); }
    }
    NSSet *before = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    NSMutableSet *fresh = [NSMutableSet set]; for (NSString *n in names) if (_items && ![before containsObject:n]) [fresh addObject:n];
    // (back from the Trash -- Undo, Put Back --: the place it had when it went, or the nearest free spot to it; the note is removed)
    for (NSString *n in returned) {
        if (![names containsObject:n]) continue;
        _places[n] = returned[n]; [fresh removeObject:n]; changed = YES;
        if (!_back) _back = [NSMutableSet set];
        [_back addObject:n];   // (placed after the icons already there: its old spot only if still free)
        NSString *path = [_folder stringByAppendingPathComponent:n];
        dispatch_async(DMFinderFileQueue(), ^{ removexattr(path.fileSystemRepresentation, kFinderDesktopPlaceAttr, XATTR_NOFOLLOW); });
        DMLog(@"[desktop] an icon back from the Trash takes its old place");
    }
    _fresh = fresh;   // (new since the last listing: a drop's icons go where it was dropped, even where an old place was kept for the name)
    // (an icon's own Hide Name: a rename made elsewhere keeps it -- the same inode under a new name --, an item gone from the desktop is forgotten;
    //  a listing that failed forgets nothing; slash-prefixed volume keys are preserved across file listings)
    NSMutableSet<NSString *> *volHidden = [NSMutableSet set];
    for (NSString *hk in _hiddenNames) if (MSBDVolIsNonFileKey(hk.UTF8String)) [volHidden addObject:hk];
    BOOL namesDirty = DMNamesHiddenFollowListing(_hiddenNames, names, inodes, _inodes, _folderMissing || _listFailed);
    for (NSString *hk in volHidden) [_hiddenNames addObject:hk];
    if (namesDirty) [self dm_saveNames];
    _inodes = inodes;
    _items = items;
    for (NSString *n in [_views allKeys]) if (!MSBDVolIsNonFileKey(n.UTF8String) && ![names containsObject:n]) { [_views[n] removeFromSuperview]; [_views removeObjectForKey:n]; }
    NSSet *paths = [NSSet setWithArray:[items valueForKey:@"path"]];
    NSSet *volPaths = [NSSet setWithArray:[_volItems valueForKey:@"path"] ?: @[]];
    for (NSString *p in [_sel array]) if (![paths containsObject:p] && ![volPaths containsObject:p]) [_sel removeObject:p];
    if (_selectWhenListed.count) {   // (after a drop, New Folder, Undo: what was made is the selection, as on a Mac)
        NSMutableArray *got = [NSMutableArray array]; for (NSString *p in _selectWhenListed) if ([paths containsObject:p]) [got addObject:p];
        if (got.count) { _selectWhenListed = nil; [_sel removeAllObjects]; [_sel addObjectsFromArray:got]; }
    }
    if (changed || ![before isEqualToSet:names]) [self dm_savePlaces];   // (renames, arrivals and removals kept at once: a respring finds them)
    [self dm_measure];
    for (DMFinderItem *it in items) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) {
            v = [[DMDesktopItemView alloc] initWithFrame:CGRectMake(0, 0, _cellW, _cellH)]; _views[it.name] = v; [self addSubview:v];
            [self dm_addMenu:[[UIContextMenuInteraction alloc] initWithDelegate:self] to:v];
            v.alpha = 0; [UIView animateWithDuration:0.2 animations:^{ v.alpha = 1; }];
        }
        BOOL newItem = v.item == nil || ![v.item.path isEqualToString:it.path] || ![v.item.date isEqual:it.date];
        BOOL noBundle = [_noBundle containsObject:it.name];
        if (!noBundle && [_drawnNoBundle containsObject:it.name]) { newItem = YES; [_drawnNoBundle removeObject:it.name]; DMLog(@"[desktop] an app listed while it was being copied: its picture drawn again"); }
        if (noBundle) { if (!_drawnNoBundle) _drawnNoBundle = [NSMutableSet set]; [_drawnNoBundle addObject:it.name]; }
        v.item = it; v.side = _side;
        v.label.font = _font; v.label.text = it.display;
        v.textColor = _textColor;
        v.label.layer.shadowColor = _shadowColor.CGColor; v.label.layer.shadowOffset = CGSizeMake(0, 1); v.label.layer.shadowRadius = 2.0;
        if (newItem || !v.icon.image) v.icon.image = [self dm_imageFor:it view:v];
        v.selected = [_sel containsObject:it.path];
        v.nameHidden = !DMNameShows(_hiddenNames, it.name, gDesktopHideNames);
    }
    _placeDirty = YES;
    [self setNeedsLayout];
    [self layoutIfNeeded];
    if (_renameWhenListed && _views[_renameWhenListed.lastPathComponent]) { NSString *r = _renameWhenListed; _renameWhenListed = nil; [self dm_beginRename:r]; }
    [self dm_listAgainWhileArriving];
}
// An item still being written is listed again until it has settled: the listing that finds its new date or its Info.plist draws its picture
// (common/DesktopSettle.h says why nothing else would). No listing at all once nothing is arriving.
- (void)dm_listAgainWhileArriving {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;   // (against the items' dates; how long things have lasted: a clock that can't be set back)
    CFTimeInterval mono = CACurrentMediaTime();
    if (!_writing) _writing = [NSMutableDictionary dictionary];
    if (!_noBundleSince) _noBundleSince = [NSMutableDictionary dictionary];
    NSSet *names = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    for (NSString *n in [_noBundleSince allKeys]) if (![_noBundle containsObject:n] || ![names containsObject:n]) [_noBundleSince removeObjectForKey:n];
    for (NSString *n in [_drawnNoBundle copy]) if (![names containsObject:n]) [_drawnNoBundle removeObject:n];
    for (NSString *n in [_writing allKeys]) if (![names containsObject:n] || mono - [_writing[n][@"l"] doubleValue] > MSBD_SETTLE_WRITE_FORGET) [_writing removeObjectForKey:n];
    BOOL arriving = NO;
    for (DMFinderItem *it in _items) {
        BOOL app = [it.name hasSuffix:@".app"], whole = ![_noBundle containsObject:it.name];
        if (app && !whole && !_noBundleSince[it.name]) _noBundleSince[it.name] = @(mono);
        double date = it.date.timeIntervalSince1970, writtenFor = 0; BOOL grew = NO;
        if (MSBDDesktopRecentlyWritten(now, date)) {   // (how long this item has been written to, and whether it's still growing: a document that autosaves stops counting, a download doesn't)
            NSDictionary *w = _writing[it.name];
            writtenFor = w ? mono - [w[@"t"] doubleValue] : 0;
            grew = w && it.size > [w[@"s"] unsignedLongLongValue];
            _writing[it.name] = @{@"t": w ? w[@"t"] : @(mono), @"s": @(it.size), @"l": @(mono)};
        }
        NSNumber *since = _noBundleSince[it.name];
        if (MSBDDesktopStillArriving(now, date, app, whole, since ? mono - since.doubleValue : 0, writtenFor, grew)) arriving = YES;
    }
    if (!arriving || _arrivingPending) return;
    _arrivingPending = YES;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_SETTLE_EVERY * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; if (!s) return;
        s->_arrivingPending = NO;
        [s dm_list];
    });
}
// Finder finished a move or copy that touched these folders: a long copy can settle after the listings above have stopped.
- (void)dm_foldersChanged:(NSSet<NSString *> *)folders { if ([folders containsObject:DMFinderNorm(_folder)] || [folders containsObject:DMFinderReal(_folder)]) [self dm_list]; }

// ---- placing the icons (DesktopPlace.h) ----
// One placer per pass, made once from page 1's app icons, widgets and page dots (and, outside a layout pass, the icons that stay put).
- (void)dm_placer:(DMPlacer *)pl area:(CGRect)area {
    NSArray<NSValue *> *occ = [self dm_occupied];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    // (a right-to-left language: placed as a Mac does then, new icons from the top left -- the Home Screen's own icons start at the right there)
    DMPlacerInitDir(pl, area, _cellW, _cellH, r, (int)occ.count, self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft);
    free(r);
    [self dm_noteTakeInto:pl];   // (icons keep clear of the sticky notes: soft rects, DesktopPlace.h nHard)
}
// A saved place is a share of this. With the Dock at a screen side (Settings > Dock > Position): the area as it would be with the Dock at the bottom, so the desktop's icons
// stay where they are (KT 5 Nov), and one that would lie under the Dock goes to the nearest free spot (the placer keeps to -dm_area); back at the bottom it returns.
- (CGRect)dm_placesArea:(CGRect)a {
    if (DMRStripHomeBandOn()) a = [self dm_areaBeforeStrip];   // (the Recent Windows Strip's band: places are shares of the area without it, 1.8.8.4)
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (!DMDockSideNow(scr)) return a;
    static double (*atBottom)(void) = NULL;
    if (!atBottom) atBottom = (double (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockHeightAtBottom");
    double h = atBottom ? atBottom() : -1.0;
    if (!(h > 0.0)) return a;
    CGFloat top = DMTopLimit();
    CGRect r = CGRectIntersection(CGRectInset(CGRectMake(0, top, scr.width, scr.height - h - kMSBDDockSideGap - top), 6.0, 4.0), self.bounds);
    return CGRectIsNull(r) || r.size.height < 100.0 ? a : r;
}
- (CGPoint)dm_pointFor:(NSArray<NSNumber *> *)f area:(CGRect)a { a = [self dm_placesArea:a]; return CGPointMake(a.origin.x + f[0].doubleValue * a.size.width, a.origin.y + f[1].doubleValue * a.size.height); }
- (NSArray<NSNumber *> *)dm_fractionFor:(CGPoint)c area:(CGRect)a { a = [self dm_placesArea:a]; return @[@(MAX(0.0, MIN(1.0, (c.x - a.origin.x) / MAX(1.0, a.size.width)))), @(MAX(0.0, MIN(1.0, (c.y - a.origin.y) / MAX(1.0, a.size.height))))]; }
// The icons are placed again when something a pass depends on changed -- the files, page 1's app icons and widgets, the page's size, an icon's
// size, a drag that ended --, not on every layout UIKit asks for (adding the selection rectangle, the rename field or a menu's anchor lays the
// view out too). Never while the Home Screen is being arranged (the icons are hidden) or while page 1 isn't showing: then when it shows again
// (-dm_tick). Several changes in a row are one pass (UIKit's own coalescing of -setNeedsLayout).
- (void)dm_placeAgain { _placeDirty = YES; [self setNeedsLayout]; }
- (BOOL)dm_pageShowing {
    UIView *list = _list, *scroll = list.superview;
    if (!list.window || !scroll || !DMDesktopFrameOK(scroll.bounds)) return NO;
    CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
    return DMDesktopFrameOK(lf) && CGRectIntersectsRect(lf, scroll.bounds);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [self dm_followPage];   // (a turn or a moved list: still its page of the screen before anything is placed)
    if (!_list || (!_items && !_volItems)) return;
    CGRect area = [self dm_area];
    if (!_placeDirty && CGRectEqualToRect(area, _placedArea) && _placedCell.width == _cellW && _placedCell.height == _cellH) return;
    if (_editing || ![self dm_pageShowing]) { _placeDirty = YES; return; }
    _placeDirty = NO; _placedArea = area; _placedCell = CGSizeMake(_cellW, _cellH);
    [self dm_noteLayoutIn:area];   // (the sticky notes first: the icons keep clear of them)
    DMPlacer pl; [self dm_placer:&pl area:area];
    BOOL save = NO; NSInteger piled = 0;
    // ("iPad" startup disk and mounted external volumes claim top-right spots first unless manually placed, matching macOS Finder desktop)
    for (DMFinderItem *vit in _volItems) {
        DMDesktopItemView *vv = _views[vit.name];
        if (!vv) continue;
        vv.bounds = CGRectMake(0, 0, _cellW, _cellH); vv.side = _side;
        CGPoint vc; int vfits = 1;
        NSArray *vf = _places[vit.name];
        if (vf) vc = DMPlacerPlaceNear(&pl, [self dm_pointFor:vf area:area], &vfits);
        else {
            vc = DMPlacerPlaceNext(&pl, &vfits);
            if (vfits) { _places[vit.name] = [self dm_fractionFor:vc area:area]; save = YES; }
        }
        if (!vfits) piled++;
        if (![_dragViews containsObject:vv]) {
            vv.center = MSBDPixelSnapCenterForSize(vc, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
            CGFloat wantA = (MSBDVolIsExternalKey(vit.name.UTF8String) && DMDriveEjecting(vit.path)) ? 0.55 : 1.0;
            if (fabs(vv.alpha - wantA) > 0.01) vv.alpha = wantA;
            [vv setNeedsLayout];
        }
    }
    // (placed icons first, in name order -- the same result every time --, then the new ones: next to a drop, or the next free spot)
    NSMutableArray<DMFinderItem *> *placed = [NSMutableArray array], *fresh = [NSMutableArray array];
    BOOL arriving = _arriveLeft > 0 && CACurrentMediaTime() < _arriveUntil, cleared = NO;
    for (DMFinderItem *it in _items) [_places[it.name] && !(arriving && [_fresh containsObject:it.name]) ? placed : fresh addObject:it];
    _fresh = nil;
    NSMutableArray<DMFinderItem *> *back = [NSMutableArray array];   // (back from the Trash: after the icons that stayed, which keep their spots)
    for (DMFinderItem *it in [placed copy]) if ([_back containsObject:it.name]) { [placed removeObject:it]; [back addObject:it]; }
    _back = nil;
    [placed addObjectsFromArray:back];
    for (DMFinderItem *it in [placed arrayByAddingObjectsFromArray:fresh]) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) continue;
        v.bounds = CGRectMake(0, 0, _cellW, _cellH); v.side = _side;
        CGPoint c; int fits = 1;
        NSArray *f = [fresh containsObject:it] ? nil : _places[it.name];
        if (f) {
            c = DMPlacerPlaceNear(&pl, [self dm_pointFor:f area:area], &fits);
            if (fits && [back containsObject:it]) { _places[it.name] = [self dm_fractionFor:c area:area]; save = YES; }   // (where it really went is its place now)
        } else {
            c = arriving ? DMPlacerPlaceNear(&pl, _arrivePoint, &fits) : DMPlacerPlaceNext(&pl, &fits);
            if (arriving) { if (!cleared) { cleared = YES; [_sel removeAllObjects]; [self dm_showSelection]; } [_sel addObject:it.path]; v.selected = YES; }   // (dropped here: the selection, as on a Mac)
            if (arriving && --_arriveLeft <= 0) arriving = NO;
            if (fits) { _places[it.name] = [self dm_fractionFor:c area:area]; save = YES; }   // (in the pile: no place, a free spot as soon as there is one)
        }
        if (!fits) piled++;
        if ([_dragViews containsObject:v]) continue;   // (being dragged: stays put; its spot is taken all the same)
        v.center = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
        [v setNeedsLayout];
    }
    DMPlacerFree(&pl);
    if (piled != _piled) { _piled = piled; DMLog([NSString stringWithFormat:@"[desktop] %ld icon(s) found no free spot on page 1: stacked on the last free one", (long)piled]); }
    if (save) [self dm_savePlaces];
}
- (NSString *)dm_placeStringFor:(NSString *)path {   // ("fx,fy": where an item of the desktop is, for Move to Trash; nil if it isn't one)
    if (![DMFinderReal(path.stringByDeletingLastPathComponent) isEqualToString:DMFinderReal(_folder)]) return nil;
    NSArray *f = _places[path.lastPathComponent];
    return f.count == 2 ? [NSString stringWithFormat:@"%.5f,%.5f", [f[0] doubleValue], [f[1] doubleValue]] : nil;
}
- (void)dm_savePlaces {
    NSSet *names = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    NSSet *volKeys = [NSSet setWithArray:[_volItems valueForKey:@"name"] ?: @[]];
    // (gone from the desktop: forgotten, as on a Mac -- not while the folder itself is missing, and never unplugged volume keys up to MSBD_VOL_MAX_SAVED_PLACES)
    if (!_folderMissing) {
        NSMutableArray<NSString *> *unpluggedVols = [NSMutableArray array];
        for (NSString *n in [_places allKeys]) {
            if (MSBDVolIsNonFileKey(n.UTF8String)) {
                if (MSBDVolIsExternalKey(n.UTF8String) && ![volKeys containsObject:n]) [unpluggedVols addObject:n];
                continue;
            }
            if (_items && ![names containsObject:n]) [_places removeObjectForKey:n];
        }
        if (unpluggedVols.count > MSBD_VOL_MAX_SAVED_PLACES) {
            [unpluggedVols sortUsingSelector:@selector(compare:)];
            while (unpluggedVols.count > MSBD_VOL_MAX_SAVED_PLACES) {
                [_places removeObjectForKey:unpluggedVols.firstObject];
                [unpluggedVols removeObjectAtIndex:0];
            }
        }
    }
    CFPreferencesSetValue(CFSTR("places"), (__bridge CFPropertyListRef)[_places copy], kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _saveGen++;
    if (!_syncPending) { _syncPending = YES; [self dm_syncPlaces]; }   // (written out off the main thread, once for a burst of saves)
}
- (void)dm_syncPlaces {
    NSUInteger gen = _saveGen; __weak DMDesktop *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        CFPreferencesSynchronize(kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDesktop *s = ws; if (!s) return;
            if (s->_saveGen != gen) [s dm_syncPlaces]; else s->_syncPending = NO;   // (saved again meanwhile: once more)
        });
    });
}

// The icons' own Hide Name, kept with the places (written out off the main thread with them, -dm_syncPlaces).
- (void)dm_saveNames {
    CFPreferencesSetValue(CFSTR("hiddenNames"), (__bridge CFPropertyListRef)DMNamesHiddenToStore(_hiddenNames), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _saveGen++;
    if (!_syncPending) { _syncPending = YES; [self dm_syncPlaces]; }
}
- (void)dm_applyNames { for (NSString *n in _views) _views[n].nameHidden = !DMNameShows(_hiddenNames, n, gDesktopHideNames); }
// The menu's Hide Name / Show Name: for these icons (the selection, or the icon held), every one hidden or every one shown.
- (void)dm_setNamesHidden:(BOOL)hide for:(NSArray<NSString *> *)names {
    if (!DMNamesHiddenSet(_hiddenNames, names, hide)) return;
    DM_FEATURE_MARK("desktop-hide-name");
    DMLog([NSString stringWithFormat:@"[desktop] %lu icon name(s) %@", (unsigned long)names.count, hide ? @"hidden" : @"shown again"]);
    [self dm_saveNames];
    [self dm_applyNames];
}

// ---- touches ----
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {   // (only the icons take touches: the empty desktop is the Home Screen's)
    if (self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return nil;
    if (_renameField && _renameField.superview == self && CGRectContainsPoint(CGRectInset(_renameField.frame, -4, -4), p))   // (the field in the desktop: no window of its own)
        return [_renameField hitTest:[self convertPoint:p toView:_renameField] withEvent:e] ?: _renameField;
    for (UIView *v in [self.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMDesktopItemView class]] && !v.hidden && v.alpha > 0.01 && CGRectContainsPoint(v.frame, p)) return v;
    return [self dm_noteHitAt:p];   // (a sticky note, under the icons)
}
- (DMDesktopItemView *)dm_viewAt:(CGPoint)p {
    for (UIView *v in [self.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMDesktopItemView class]] && !v.hidden && CGRectContainsPoint(v.frame, p)) return (DMDesktopItemView *)v;
    return nil;
}
- (DMDesktopItemView *)dm_itemViewAtScreen:(CGPoint)sp { return [self dm_viewAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]]; }
- (CGPoint)dm_screen:(CGPoint)p { return [self convertPoint:p toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; }
// Is the desktop what is under this screen point (page 1 showing there, in its free area, nothing of the Home Screen's own over it)?
- (BOOL)dm_shownAt:(CGPoint)sp {
    if (!_list || !self.window || self.window.hidden || self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return NO;
    CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (!CGRectContainsPoint([self dm_area], p)) return NO;
    UIView *h = [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
    return h && ([h isDescendantOfView:_list] || [self isDescendantOfView:h]);   // (page 1 there -- its empty space, an icon of ours, or an app icon
}                                                                                 //  or widget, which the drop slides away from -- not a folder or the App Library over it)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    if ([g.name isEqualToString:@"dm.desktop.tap"] || [g.name isEqualToString:@"dm.note.tap"]) { _lastTapPointer = DMDesktopPointerTouch(t, nil); [self dm_noteTapDown:t]; }   // (a click: a Mac's click rules, not a finger's; the press a note's tap judges)
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
- (UIKeyModifierFlags)dm_flags:(UIGestureRecognizer *)g { if (@available(iOS 13.4, *)) return g.modifierFlags; return 0; }
- (void)dm_select:(NSArray<NSString *> *)paths { [_sel removeAllObjects]; [_sel addObjectsFromArray:paths]; [self dm_showSelection]; }
- (void)dm_showSelection {
    for (NSString *n in _views) { DMDesktopItemView *v = _views[n]; v.selected = [_sel containsObject:v.item.path]; }
    // (nothing selected any more -- Esc, a click that deselects -- while an app is in front: the keys go back to it at once, DMDesktopKeysFocus)
    if (!_sel.count && gDesktopKeysLock && !_band && !_renameField) [self dm_setHasKeys:NO];
}
- (NSArray<DMFinderItem *> *)dm_selectedItems { NSMutableArray *a = [NSMutableArray array]; for (DMFinderItem *it in [self dm_allItems]) if ([_sel containsObject:it.path]) [a addObject:it]; return a; }
- (void)dm_tap:(UITapGestureRecognizer *)g {
    DMDesktopItemView *v = [self dm_viewAt:[g locationInView:self]];
    if (!v) { [self dm_noteTap:g]; return; }   // (a sticky note: typed in)
    // (VoiceOver: a tap that reaches an icon is VoiceOver's double tap -- a finger's own touches are VoiceOver's -- and that means "open". It comes
    //  as a tap, not through accessibilityActivate, since SpringBoard's accessibility finds Home Screen icons through its icon model, which ours are
    //  not part of; read as a tap it only selected the icon: logic test 6 Oct, both iPads)
    if (UIAccessibilityIsVoiceOverRunning()) { [self dm_axOpen:v]; return; }
    [self dm_endRename:YES];
    [self dm_setHasKeys:YES];
    UIKeyModifierFlags m = [self dm_flags:g];
    NSString *p = v.item.path;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL twice = [_lastTapPath isEqualToString:p] && now - _lastTapAt < 0.45;
    _lastTapPath = twice ? nil : p; _lastTapAt = now;
    if (twice) { if (![_sel containsObject:p]) [_sel addObject:p]; [self dm_showSelection]; DMLog(@"[desktop] double tap: open"); [self dm_openItems:@[v.item]]; return; }
    if (m & UIKeyModifierCommand) { if ([_sel containsObject:p]) [_sel removeObject:p]; else [_sel addObject:p]; }   // (Command-click: one more, or one less)
    else if (m & UIKeyModifierShift) [_sel addObject:p];                                                                // (Shift-click: one more)
    else if (!(_lastTapPointer || ({ BOOL b = NO; if (@available(iOS 13.4, *)) b = g.buttonMask != 0; b; })) && _sel.count && !([_sel containsObject:p] && _sel.count == 1)) {   // (a finger, while a selection exists: adds or removes)
        if ([_sel containsObject:p]) [_sel removeObject:p]; else [_sel addObject:p];
    }
    else { [_sel removeAllObjects]; [_sel addObject:p]; }                                                          // (a plain click / first tap: only it)
    [self dm_showSelection];
}
// A menu interaction's own gestures, noted when it is added (they are the ones the view did not have before): ours never hold them up.
- (void)dm_addMenu:(UIContextMenuInteraction *)i to:(UIView *)v {
    NSArray *before = [v.gestureRecognizers copy] ?: @[];
    [v addInteraction:i];
    for (UIGestureRecognizer *g in v.gestureRecognizers) if (![before containsObject:g]) [_menuGRs addObject:g];
}
// A Haptic Touch menu that has not opened yet must never open over a drag or a selection rectangle. Switching its gestures off and on does not stop
// UIKit's own presentation on iPadOS 15 (M1, 3 Oct: a finger held 0.72 s, just short of the menu's time, then moved; the icon lifted, the menu
// opened 40 ms later over the drag, and the finger's lift chose the row under it -- Move to Trash). Taking the interaction off its view is what
// calls that press off in UIKit; it goes straight back on for the next press. v: the icon's view, or nil for the empty desktop's menu.
- (void)dm_menuLetsGo:(UIView *)v {
    UIContextMenuInteraction *mi = nil;
    if (v) { for (id<UIInteraction> x in v.interactions) if ([x isKindOfClass:[UIContextMenuInteraction class]]) { mi = (UIContextMenuInteraction *)x; break; } }
    else mi = _bgMenu;
    UIView *host = mi.view;
    if (!mi || !host || mi == _menuOpen) return;
    // (its menu still closing -- a pointer drag can start at once after the click that closed it: no press of it can be pending then, and taking it
    //  off its view could cut UIKit's close short, whose completion is what puts the Dock back, 1.3.1 logic test; bounded: a close never lasts 1 s)
    if (mi == _menuClosing && CACurrentMediaTime() - _menuClosingAt < 1.0 && DMDesktopMenuShown(self.window)) return;   // (its close really still playing)
    [host removeInteraction:mi];
    [self dm_addMenu:mi to:host];
}
- (void)dm_liftAt:(CGPoint)sp held:(DMDesktopItemView *)held option:(BOOL)option {
    DM_FEATURE_MARK("desktop-drag");
    _lifted = YES;
    held.transform = CGAffineTransformIdentity;
    NSMutableArray<DMDesktopItemView *> *views = [NSMutableArray array];
    for (DMFinderItem *it in [self dm_selectedItems]) { DMDesktopItemView *v = _views[it.name]; if (v) [views addObject:v]; }
    if (![views containsObject:held]) views = [NSMutableArray arrayWithObject:held];
    CGRect u = CGRectNull; for (UIView *v in views) if (DMDesktopFrameOK(v.frame)) u = CGRectUnion(u, v.frame);
    if (!DMDesktopFrameOK(u)) { _lifted = NO; return; }
    UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, u.size.width, u.size.height)];   // (the icons themselves ride on the finger, as on a Mac)
    for (UIView *v in views) { UIView *snap = [v snapshotViewAfterScreenUpdates:NO]; if (!snap) continue; CGRect sf = CGRectOffset(v.frame, -u.origin.x, -u.origin.y); if (DMDesktopFrameOK(sf)) snap.frame = sf; [pic addSubview:snap]; }
    pic.alpha = 0.85;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint lp = [self convertPoint:sp fromCoordinateSpace:scr];
    CGPoint downLp = _track ? [self convertPoint:_trackDown fromCoordinateSpace:scr] : lp;
    _dragTrueGrab = CGPointMake(downLp.x - CGRectGetMidX(u), downLp.y - CGRectGetMidY(u));
    _dragLiftBefore = CGPointMake(lp.x - downLp.x, lp.y - downLp.y);
    _dragGrab = CGPointMake(_dragTrueGrab.x + _dragLiftBefore.x, _dragTrueGrab.y + _dragLiftBefore.y);
    _dragUnion = u;
    _dragLiftAt = sp; _dragLiftCaught = _track ? 0.0 : 1.0;
    _dragViews = views;
    gFDCustomTile = pic; gFDCustomGrab = _dragGrab;
    NSMutableArray *items = [NSMutableArray array]; for (DMDesktopItemView *v in views) [items addObject:v.item];
    DMFinderOps().path = _folder;
    DMFinderDragBegin(DMFinderOps(), items, sp);
    _drag = gFD;
    for (UIView *v in views) v.alpha = 0.35;   // (ghosts stay where they were until the drop)
    DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) lifted", (unsigned long)views.count]);
}
- (void)dm_smoothSyncGrabAt:(CGPoint)sp ended:(BOOL)ended {
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint lp = [self convertPoint:sp fromCoordinateSpace:scr];
    CGPoint liftLp = [self convertPoint:_dragLiftAt fromCoordinateSpace:scr];
    double gx = _dragGrab.x, gy = _dragGrab.y;
    MSBDSmoothDesktopGrab(_dragTrueGrab.x, _dragTrueGrab.y, _dragLiftBefore.x, _dragLiftBefore.y,
                          lp.x - liftLp.x, lp.y - liftLp.y, &_dragLiftCaught, ended, &gx, &gy);
    _dragGrab = CGPointMake(gx, gy);
    if (_drag && _drag == gFD) {
        gFD.grab = _dragGrab;
        if (ended && !gFD.finished) DMFDPlaceTile(gFD, sp);
    }
}
// The drag is over: its icons, dimmed where they were, come back -- unless the drop moved them off the desktop (into a folder, the Trash): then they
// stay out of sight until the folder's listing takes them away, as on a Mac. They came back at full strength where they had been picked up for the
// moment that took (0.7 s, M1), as if the drop had not been taken (1.7.7 item 6). Still here a moment later (the move refused, a question first): back.
- (void)dm_dragEnded {
    NSArray *views = _dragViews; _dragViews = nil; _lifted = NO;
    BOOL gone = _drag.movedAway; _drag = nil;
    if (gone) {
        for (UIView *v in views) v.alpha = 0.0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            for (UIView *v in views) if (v.superview && v.alpha < 0.01) [UIView animateWithDuration:0.15 animations:^{ v.alpha = 1.0; }];
        });
    } else for (UIView *v in views) [UIView animateWithDuration:0.15 animations:^{ v.alpha = 1.0; }];
    [self dm_placeAgain];
}
// A drop on the desktop (Finder.h DMFinderDragEnd): icons already on it move to the drop point; anything else comes into the folder by Finder's
// rules (moved, or copied with Option / from a read-only place) and its icons appear where it was dropped.
- (void)dm_takeDrop:(DMFDrag *)d at:(CGPoint)sp into:(NSString *)dest ontoFolder:(BOOL)ontoFolder {
    DM_FEATURE_MARK("desktop-drop");
    BOOL copy = DMFDCopies(d, dest), here = !ontoFolder && !copy;
    NSString *real = DMFinderReal(_folder);
    BOOL hasVolIcon = NO, allDesktopViews = (d.items.count > 0);
    for (DMFinderItem *it in d.items) {
        int kind = [it.name isEqualToString:@MSBD_VOL_KEY_IPAD] ? MSBD_DESKTOP_KIND_IPAD : (MSBDVolIsExternalKey(it.name.UTF8String) ? MSBD_DESKTOP_KIND_VOLUME : MSBD_DESKTOP_KIND_FILE);
        if (MSBDVolEmptyDesktopDropAction(kind) == MSBD_DROP_MOVE_ICON_ONLY) hasVolIcon = YES;
        if (!_views[it.name]) allDesktopViews = NO;
        if (kind == MSBD_DESKTOP_KIND_FILE && ![DMFinderReal(it.path.stringByDeletingLastPathComponent) isEqualToString:real]) here = NO;
    }
    if (!ontoFolder && hasVolIcon) {
        if (allDesktopViews) here = YES;
        else { DMFDFinish(d, NO); return; }   // (never copy or move an entire volume or startup disk onto the desktop)
    } else if (ontoFolder && hasVolIcon) {
        DMFDFinish(d, NO);
        return;
    }
    CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (here) {   // (moved on the desktop: new places, nothing changes on the disk)
        // The drop lands where it is let go, as on a Mac: the icons are at once where their picture is, and the picture goes without the shrink of a
        // drop into a folder -- they glided over from where they had been picked up, under a picture shrinking away, so even with the picture on the
        // finger the icon still moved at the drop (1.7.7 item 6). Only an icon whose spot is taken (another icon, an app icon) then slides to the
        // nearest free one.
        UIView *tile = _dragViews ? d.tile : nil;
        CGPoint uc = CGPointMake(p.x - (_dragViews ? _dragGrab.x : 0), p.y - (_dragViews ? _dragGrab.y : 0));   // (the picture's new centre)
        if (tile.superview) {   // (where the picture really is: kept on the screen at its edges, DMFDPlaceTile)
            id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
            uc = [self convertPoint:tile.superview == gMenuRotator ? tile.center : [tile.superview convertPoint:tile.center toCoordinateSpace:scr] fromCoordinateSpace:scr];
        }
        tile.hidden = YES;
        DMFDFinish(d, YES);
        CGRect area = [self dm_area];
        DMPlacer pl; [self dm_placer:&pl area:area];
        NSSet *moving = [NSSet setWithArray:[d.items valueForKey:@"name"]];
        for (NSString *n in _views) if (![moving containsObject:n]) DMPlacerTake(&pl, _views[n].frame);
        NSInteger k = 0;
        for (DMFinderItem *it in d.items) {
            DMDesktopItemView *v = _views[it.name];
            if (!v) continue;
            CGPoint want = _dragViews ? CGPointMake(uc.x + v.center.x - CGRectGetMidX(_dragUnion), uc.y + v.center.y - CGRectGetMidY(_dragUnion)) : CGPointMake(p.x, p.y + k * (_cellH + 6.0));
            int fits = 1; CGPoint c = DMPlacerPlaceNear(&pl, want, &fits);
            if (!fits) { k++; continue; }   // (no room anywhere: it stays where it was)
            _places[it.name] = [self dm_fractionFor:c area:area];
            CGPoint cs = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
            if (tile) [UIView performWithoutAnimation:^{ v.center = want; v.alpha = 1.0; }];
            [UIView animateWithDuration:0.2 animations:^{ v.center = cs; }];
            k++;
        }
        DMPlacerFree(&pl);
        [self dm_savePlaces];
        DMLog([NSString stringWithFormat:@"[desktop] %ld icon(s) moved on the desktop", (long)k]);
        return;
    }
    if (!ontoFolder) { _arrivePoint = p; _arriveUntil = CACurrentMediaTime() + 6.0; _arriveLeft = (NSInteger)d.items.count; }
    DMFinderOps().path = _folder;
    DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), ontoFolder ? @"a folder on the desktop" : @"the desktop");
}

// ---- the selection rectangle on the empty desktop: a pointer's drag, or a finger held 0.35 s and then moved ----
// (a translucent fill and a border, as Finder's; the icons it touches are selected as it grows; Command / Shift add to the selection)
- (void)dm_bandBeginAt:(CGPoint)p add:(BOOL)add {
    DM_FEATURE_MARK("desktop-selection-rectangle");
    _bandStart = p;
    _bandBase = add ? [_sel copy] : [NSOrderedSet orderedSet];
    _band = [UIView new]; _band.userInteractionEnabled = NO;
    _band.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.15];
    _band.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.6].CGColor; _band.layer.borderWidth = 1.0;
    [self addSubview:_band];
    [self dm_setHasKeys:YES];
}
- (void)dm_bandTo:(CGPoint)p {
    if (!_band || !isfinite(p.x) || !isfinite(p.y) || !isfinite(_bandStart.x) || !isfinite(_bandStart.y)) return;
    CGRect r = CGRectMake(MIN(p.x, _bandStart.x), MIN(p.y, _bandStart.y), fabs(p.x - _bandStart.x), fabs(p.y - _bandStart.y));
    if (DMDesktopFrameOK(r)) _band.frame = r;
    NSMutableOrderedSet *sel = [_bandBase mutableCopy] ?: [NSMutableOrderedSet orderedSet];
    for (NSString *n in _views) if (CGRectIntersectsRect(r, _views[n].frame)) [sel addObject:_views[n].item.path];
    [_sel removeAllObjects]; [_sel unionOrderedSet:sel]; [self dm_showSelection];
}
- (void)dm_bandEnd {
    if (!_band) return;
    [_band removeFromSuperview]; _band = nil; _bandBase = nil;
    if (!_sel.count && gDesktopKeysLock && !_renameField) [self dm_setHasKeys:NO];   // (a rectangle over nothing: the keys go back to the app in front)
    DMLog([NSString stringWithFormat:@"[desktop] selection rectangle: %lu selected", (unsigned long)_sel.count]);
}
- (void)dm_touchBegan:(UITouch *)t {   // (any touch elsewhere -- not on a desktop icon -- ends the desktop's selection and keys, as a click elsewhere does)
    if (t.type == UITouchTypeIndirect) return;
    [self dm_noteTouchBegan:t];   // (a sticky note being typed in ends for a touch anywhere but on it -- an icon, another note too)
    UIView *v = t.view;
    if (v && ([v isDescendantOfView:self] || v == self)) return;
    if (_renameField && v && [v isDescendantOfView:_renameField]) return;   // (on the name being edited, in its own window: the caret, a selection)
    if (gOverlay && [v isDescendantOfView:gOverlay]) return;   // (our own menu: its row acts on the selection)
    if (DMAnyContextMenuVC(NULL) || _band) return;              // (a Haptic Touch menu: its rows act on the selection; the rectangle being drawn)
    // (judged by where it is on the screen: SpringBoard's system gesture window sees every touch first, with a view of its own -- a press on a
    //  selected icon cleared the selection before the press began, M1 3 Oct)
    CGPoint sp = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:t.window.screen.coordinateSpace] : [t locationInView:nil];
    if (_renameField && DMDesktopTypingTakes(sp, t.window.screen)) return;   // (typing the new name: the field, the edit menu over it, our on-screen keyboard)
    if ([NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"] || (gOverlay && gOverlay.window == t.window)) {
        if ([self dm_shownAt:sp] && !DMDesktopCoveredAt(sp) && [self dm_itemViewAtScreen:sp]) return;   // (not an icon hidden under a window: a click into that window's
                                                                                                         //  app takes the keys from the desktop, review 1.8.4.2 pass 2 L2)
        if (gOverlay) return;
        if (_renameField && _renameField.window && CGRectContainsPoint(CGRectInset([_renameField convertRect:_renameField.bounds toCoordinateSpace:(_renameField.window.screen ?: [UIScreen mainScreen]).coordinateSpace], -4, -4), sp)) return;
    }
    if (_renameField) [self dm_endRename:YES];
    [self dm_setHasKeys:NO];
    if (_sel.count && !_band) { [_sel removeAllObjects]; [self dm_showSelection]; }
}
// ---- actions (Finder's) ----
- (void)dm_openItems:(NSArray<DMFinderItem *> *)items newWindow:(BOOL)newWindow {
    for (DMFinderItem *it in items) {
        if ([it.name isEqualToString:@MSBD_VOL_KEY_IPAD]) {
            NSString *dest = DMFinderOnMyIPad() ?: @"/var/mobile/Documents";
            DMFinderOpen(dest, newWindow || items.count > 1);
            continue;
        }
        if (MSBDVolIsExternalKey(it.name.UTF8String)) {
            if (DMDriveEjecting(it.path)) continue;
            DMFinderOpen(it.path, newWindow || items.count > 1);
            continue;
        }
        if (it.dir && !it.package && ![it.name hasSuffix:@".app"]) DMFinderOpen(it.path, newWindow || items.count > 1);   // (a folder: in Finder)
        else { DMFinderOps().path = _folder; [(DMFinderWindow *)DMFinderOps() open:it]; }   // (a file: as Finder opens it -- Quick Look)
    }
}
- (void)dm_openItems:(NSArray<DMFinderItem *> *)items { [self dm_openItems:items newWindow:NO]; }
- (void)dm_axOpen:(DMDesktopItemView *)v {   // (an assistive feature used an icon: it becomes the selection and opens, as a double tap does)
    if (!v.item || _editing || !self.userInteractionEnabled) return;
    [self dm_endRename:YES];
    [_sel removeAllObjects]; [_sel addObject:v.item.path]; [self dm_showSelection];
    DMLog(@"[desktop] icon opened by an assistive feature");
    [self dm_openItems:@[v.item]];
}
- (void)dm_trash:(NSArray<DMFinderItem *> *)items {
    NSMutableArray<DMFinderItem *> *mut = [NSMutableArray array];
    for (DMFinderItem *x in items) if (MSBDVolKeyAllowsFileMutation(x.name.UTF8String)) [mut addObject:x];
    if (!mut.count) return;
    DMFinderOps().path = _folder; [DMFinderOps() dm_trashItems:[mut valueForKey:@"path"]];
}
- (void)dm_arriveAt:(CGPoint)p count:(NSInteger)n { _arrivePoint = p; _arriveUntil = CACurrentMediaTime() + 6.0; _arriveLeft = n; }   // (self's coordinates)
- (void)dm_duplicate:(NSArray<DMFinderItem *> *)items {   // (the copies appear next to the originals and become the selection, as on a Mac)
    NSMutableArray<DMFinderItem *> *mut = [NSMutableArray array];
    for (DMFinderItem *x in items) if (MSBDVolKeyAllowsFileMutation(x.name.UTF8String)) [mut addObject:x];
    if (!mut.count) return;
    DMDesktopItemView *v = _views[mut.firstObject.name];
    if (v) [self dm_arriveAt:v.center count:(NSInteger)mut.count];
    DMFinderOps().path = _folder; [DMFinderOps() dm_duplicateItems:[mut valueForKey:@"path"]];
}
- (void)dm_newFolderAt:(CGPoint)sp {
    DMFinderWindow *ops = DMFinderOps();
    ops.path = _folder;
    [self dm_arriveAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] count:1];
    _renameNew = YES;
    [ops newFolder];
}
- (void)dm_newTextFileAt:(CGPoint)sp {   // (at the pressed spot, or the nearest free one; selected and named in place)
    DMFinderWindow *ops = DMFinderOps();
    ops.path = _folder;
    [self dm_arriveAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] count:1];
    _renameNew = YES;
    [ops dm_newTextFile];
}
- (void)dm_made:(NSArray<NSString *> *)paths {   // (DMFinderOpsHost: what an operation made here becomes the selection; a new folder is named at once)
    _selectWhenListed = [paths copy];
    if (_renameNew && paths.count == 1) _renameWhenListed = paths.firstObject;
    _renameNew = NO;
}
// Clean Up: every icon into the grid of free spots, from the top right (the top left in a right-to-left language), in the order they are now
// (column by column), never over an app icon or widget -- as a Mac's desktop Clean Up.
- (void)dm_cleanUp {
    DM_FEATURE_MARK("desktop-clean-up");
    CGRect area = [self dm_area];
    DMPlacer pl; [self dm_placer:&pl area:area];
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;   // (mirrored: columns left to right)
    NSArray<DMDesktopItemView *> *views = [[_views allValues] sortedArrayUsingComparator:^NSComparisonResult(DMDesktopItemView *a, DMDesktopItemView *b) {
        CGFloat ca = round(a.center.x / 40.0), cb = round(b.center.x / 40.0);   // (columns right to left, then top to bottom)
        if (rtl) { ca = -ca; cb = -cb; }
        if (ca != cb) return ca > cb ? NSOrderedAscending : NSOrderedDescending;
        return a.center.y < b.center.y ? NSOrderedAscending : a.center.y > b.center.y ? NSOrderedDescending : NSOrderedSame;
    }];
    for (DMDesktopItemView *v in views) {
        int fits = 1; CGPoint c = DMPlacerPlaceNext(&pl, &fits);
        if (fits) _places[v.item.name] = [self dm_fractionFor:c area:area]; else [_places removeObjectForKey:v.item.name];   // (no room: the pile, no place)
        CGPoint cs = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
        [UIView animateWithDuration:0.25 animations:^{ v.center = cs; }];
    }
    DMPlacerFree(&pl);
    [self dm_savePlaces];
    DMLog([NSString stringWithFormat:@"[desktop] Clean Up: %lu icons", (unsigned long)views.count]);
}
// The Haptic Touch menus (a held finger, or a right click), in the order a Mac's desktop has them; for several selected icons they act on all.
- (UIMenu *)dm_menuFor:(DMDesktopItemView *)v at:(CGPoint)sp {
    DM_FEATURE_MARK("desktop-menus");
    __weak DMDesktop *ws = self;
    UIAction *(^A)(NSString *, NSString *, void (^)(void)) = ^UIAction *(NSString *t, NSString *img, void (^h)(void)) { return [UIAction actionWithTitle:t image:img ? [UIImage systemImageNamed:img] : nil identifier:nil handler:^(UIAction *a) { h(); }]; };
    NSMutableArray *top = [NSMutableArray array], *end = [NSMutableArray array];
    DMFinderWindow *ops = DMFinderOps();
    NSString *folder = _folder;
    if (v) {
        NSArray<DMFinderItem *> *sel = [self dm_selectedItems];
        if (![sel containsObject:v.item]) sel = @[v.item];
        BOOL many = sel.count > 1, canChange = YES, dirs = YES, allVolumes = YES;
        NSMutableArray<DMFinderItem *> *ejectable = [NSMutableArray array];
        BOOL canEj = DMDriveCanEject();
        for (DMFinderItem *x in sel) {
            BOOL isVol = MSBDVolIsNonFileKey(x.name.UTF8String) != 0;
            allVolumes = allVolumes && isVol;
            canChange = canChange && !isVol && DMFinderCanChange(x.path);
            dirs = dirs && x.dir && !x.package && ![x.name hasSuffix:@".app"];
            if (MSBDVolKeyAllowsEject(x.name.UTF8String, canEj ? 1 : 0)) [ejectable addObject:x];
        }
        if (allVolumes) {
            [top addObject:A(@"Open", nil, ^{ [ws dm_openItems:sel newWindow:NO]; })];
            [top addObject:A(@"Open in New Window", @"macwindow.badge.plus", ^{ [ws dm_openItems:sel newWindow:YES]; })];
            [top addObject:A(@"Get Info", @"info.circle", ^{ for (DMFinderItem *x in sel) [ops getInfo:x]; })];
            {
                NSArray<NSString *> *names = [sel valueForKey:@"name"];
                BOOL hidden = gDesktopHideNames || DMNamesHiddenEvery(_hiddenNames, names);
                UIAction *hn = A(hidden ? (many ? @"Show Names" : @"Show Name") : (many ? @"Hide Names" : @"Hide Name"), hidden ? @"text.below.photo" : @"photo", ^{ [ws dm_setNamesHidden:!hidden for:names]; });
                if (gDesktopHideNames) hn.attributes = UIMenuElementAttributesDisabled;
                [top addObject:hn];
            }
            if (ejectable.count) {
                NSString *ejTitle = ejectable.count == 1 ? [NSString stringWithFormat:@"Eject “%@”", ejectable.firstObject.display] : [NSString stringWithFormat:@"Eject %lu Disks", (unsigned long)ejectable.count];
                UIAction *ej = A(ejTitle, @"eject", ^{
                    for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display);
                });
                BOOL allBusy = YES;
                for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) allBusy = NO;
                if (allBusy) ej.attributes = UIMenuElementAttributesDisabled;
                [end addObject:ej];
            }
        } else {
            NSMutableArray<DMFinderItem *> *fileSel = [NSMutableArray array];
            for (DMFinderItem *x in sel) if (!MSBDVolIsNonFileKey(x.name.UTF8String)) [fileSel addObject:x];
            [top addObject:A(@"Open", nil, ^{ [ws dm_openItems:sel newWindow:NO]; })];
            UIMenu *openWith = many ? nil : DMFinderOpenWithMenu(v.item, ops, nil);   // (one file: the apps that open it, as Finder's menu, 1.8.8.1 B67)
            if (openWith) [top addObject:openWith];
            if (dirs) [top addObject:A(@"Open in New Window", @"macwindow.badge.plus", ^{ [ws dm_openItems:sel newWindow:YES]; })];
            if (fileSel.count) [top addObject:A(@"Quick Look", @"eye", ^{ DMQuickLookOpen(fileSel.firstObject.path); })];
            [top addObject:A(@"Get Info", @"info.circle", ^{ for (DMFinderItem *x in sel) [ops getInfo:x]; })];
            if (!many) { UIAction *rn = A(@"Rename", @"pencil", ^{ [ws dm_beginRename:v.item.path]; }); if (!canChange) rn.attributes = UIMenuElementAttributesDisabled; [top addObject:rn]; }
            {   // (Hide Name / Show Name, 1.7.2 item 16: these icons' own, kept by name -- DesktopNames.h; greyed while Settings hides every name)
                NSArray<NSString *> *names = [sel valueForKey:@"name"];
                BOOL hidden = gDesktopHideNames || DMNamesHiddenEvery(_hiddenNames, names);
                UIAction *hn = A(hidden ? (many ? @"Show Names" : @"Show Name") : (many ? @"Hide Names" : @"Hide Name"), hidden ? @"text.below.photo" : @"photo", ^{ [ws dm_setNamesHidden:!hidden for:names]; });
                if (gDesktopHideNames) hn.attributes = UIMenuElementAttributesDisabled;
                [top addObject:hn];
            }
            UIAction *du = A(@"Duplicate", @"plus.square.on.square", ^{ [ws dm_duplicate:fileSel]; }); if (!fileSel.count || !DMFinderCanWriteInto(folder)) du.attributes = UIMenuElementAttributesDisabled; [top addObject:du];
            NSMutableArray *targets = [NSMutableArray array];   // (Finder's Share: handed to the app the way a drop on its window is -- a folder as a zip)
            if (fileSel.count) for (NSString *b in DMFinderShareApps()) [targets addObject:[UIAction actionWithTitle:DMCall(DMProxyForBundle(b), @"localizedName") ?: b image:nil identifier:nil handler:^(UIAction *x) { DMFinderShareTo(fileSel, b, DMFinderOps()); }]];
            UIMenu *share = [UIMenu menuWithTitle:@"Share…" image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil options:0 children:targets];
            if (targets.count) [top addObject:share];
            else { UIAction *none = A(@"Share…", @"square.and.arrow.up", ^{}); none.attributes = UIMenuElementAttributesDisabled; [top addObject:none]; }
            if (ejectable.count) {
                NSString *ejTitle = ejectable.count == 1 ? [NSString stringWithFormat:@"Eject “%@”", ejectable.firstObject.display] : [NSString stringWithFormat:@"Eject %lu Disks", (unsigned long)ejectable.count];
                [end addObject:A(ejTitle, @"eject", ^{ for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display); })];
            }
            UIAction *t = A(many ? [NSString stringWithFormat:@"Move %lu Items to Trash", (unsigned long)sel.count] : @"Move to Trash", @"trash", ^{ [ws dm_trash:sel]; });
            t.attributes = canChange ? UIMenuElementAttributesDestructive : UIMenuElementAttributesDisabled;
            [end addObject:t];
        }
    } else {
        UIAction *nf = A(@"New Folder", @"folder.badge.plus", ^{ [ws dm_newFolderAt:sp]; }); if (!DMFinderCanWriteInto(folder)) nf.attributes = UIMenuElementAttributesDisabled; [top addObject:nf];
        UIAction *nt = A(@"New Text File", @"doc.badge.plus", ^{ [ws dm_newTextFileAt:sp]; }); if (!DMFinderCanWriteInto(folder)) nt.attributes = UIMenuElementAttributesDisabled; [top addObject:nt];
        UIAction *sn = [self dm_noteNewRowAt:sp]; if (sn) [top addObject:sn];   // (New Sticky Note, 1.8.8.1: not there while Show Sticky Notes is off)
        [top addObject:A(@"Clean Up", @"square.grid.3x3", ^{ [ws dm_cleanUp]; })];
        [top addObject:A(@"Show in Finder", @"folder", ^{ DMFinderOpen(folder, NO); })];
        // (the Home Screen's own hold on its empty space started jiggle mode; on the desktop the hold opens this menu, so arranging the Home
        //  Screen is a row of it -- iPadOS's own icon menus have the same "Edit Home Screen"; the desktop steps aside meanwhile, -dm_tick)
        if (DMDesktopHomeEditor()) [end addObject:A(@"Edit Home Screen", @"apps.ipad", ^{ DMDesktopEditHomeScreen(); })];
    }
    NSMutableArray *groups = [NSMutableArray array];
    for (NSArray *g in @[top, end]) if (g.count) [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:g]];
    return [UIMenu menuWithTitle:@"" children:groups];
}
// A finger held still on an icon or the empty desktop: our menu opens there (DMFinderShowMenuIn, in the menu window over everything), as on
// Finder's windows. UIKit's Haptic Touch menu lived in the Home Screen's window, under the app windows, so every window faded away while it was up
// and came back after (KT: a preview opening from the desktop must leave the windows where they are, 1.7.2 item 15). The press's other
// gestures let go at that moment (the Home Screen's own hold never starts jiggle mode under the menu); a move after it closes the menu and drags.
// A pointer's click held still: the same, after the same time (1.7.7 item 6b). It used to open at UIKit's first ask for a menu, which comes 0.16 s
// into a click (UIKit's own click-and-hold menu shows 0.74 s in, M1 15.6.1), so a click that went on into a drag a moment later opened the menu
// first: a selection rectangle drawn over the empty desktop's menu, and that menu left open after it (KT).
static const double kDMDesktopHoldMenu = 0.45;
// A pointer's click held still waits as long as UIKit's own click-and-hold menu (0.74 s): a click that pauses before a drag or a selection
// rectangle has that long to start moving, and a secondary click opens the menu at once (KT, 2 Nov: the longer time, 1.7.8).
static const double kDMDesktopHoldMenuPointer = 0.75;
// How long a finger is held before a move is the desktop's -- an icon's drag, the empty desktop's selection rectangle -- rather than a swipe the page
// takes (-dm_event:); the Dock's swipe down asks by the same rule (-dm_touchIsOursFor:).
static inline double DMDesktopHoldToTake(BOOL onIcon) { return onIcon ? 0.3 : 0.35; }
// A finger is at rest once it has stayed within 4 pt for 0.1 s (-dm_event: notes where, -dm_holdCheck: asks): a held finger's own wobble stays
// within that, a drag under way leaves it (40 pt a second or faster).
static const double kDMDesktopRestRadius = 4.0, kDMDesktopRestTime = 0.1;
// Which menu a finger's hold opens (1.7.2 item 15, KT's choice: ours). YES: our Mac menu over the windows -- the same rows as before (Open, Quick
// Look, Get Info, Rename, Hide Name, Duplicate, Share, Move to Trash; on the empty desktop New Folder, New Text File, Clean Up, Show in Finder and
// Edit Home Screen), without the lifted preview: a preview is Quick Look's (Space, or the menu's row). NO would be iPadOS's Haptic Touch menu with
// its preview, in the Home Screen's window (the windows fade while it is up). A pointer's secondary click always opens ours.
// Debug builds: the file /tmp/msb-desktop-fingermenu turns the other way on for a try.
static const BOOL kDMDesktopFingerOwnMenu = YES;
static BOOL DMDesktopFingerOwnMenu(void) {
#if DEBUG
    if (access("/tmp/msb-desktop-fingermenu", F_OK) == 0) return !kDMDesktopFingerOwnMenu;
#endif
    return kDMDesktopFingerOwnMenu;
}
// A pointer's primary press on one of our icons, a sticky note or page 1's empty desktop (DesktopHold.h MSBDDesktopPointerPressOurs, -dm_event:):
// the desktop's from the touch-down, so the Dock's swipe down and Spotlight's pull are refused (-dm_touchIsOursFor:), and every other gesture on
// it lets go now, the Home Screen's own click-and-hold among them, and once more on the next turn of the main queue (UIKit gives a touch its
// gestures around SpringBoard's -sendEvent:: which comes first is UIKit's). Our own (dm.) gestures keep it: the click, the double click.
- (void)dm_pointerPressTake:(UITouch *)t {
    if (!t || t != _track || !_trackPointer || _trackSecondary) return;
    _trackOwner = MSBDTouchDesktop;
    [self dm_noteTakeTouch:t];
    if ([self dm_noteTracked]) DM_FEATURE_MARK("sticky-note-pointer-press"); else DM_FEATURE_MARK("desktop-pointer-press");
    __weak DMDesktop *ws = self; __weak UITouch *wt = t; CFTimeInterval at = _trackAt;
    dispatch_async(dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; UITouch *x = wt;
        if (s && x && s->_track == x && s->_trackAt == at && x.phase != UITouchPhaseEnded && x.phase != UITouchPhaseCancelled) [s dm_noteTakeTouch:x];
    });
}
- (void)dm_holdCheck:(UITouch *)t since:(CFTimeInterval)at {
    if (!t || t != _track || _trackAt != at || _trackMode || _lifted || _band || _editing || _holdMenu || !self.userInteractionEnabled || !self.window) return;
    if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) return;
    if (_trackOwner == MSBDTouchGivenAway) return;   // (the Dock's swipe down took this touch: no menu from it, DesktopHold.h)
    CFTimeInterval now = CACurrentMediaTime();
    MSBDHoldStep step = MSBDDesktopHoldStep(now - at, now - _trackRestAt, hypot(_trackLast.x - _trackDown.x, _trackLast.y - _trackDown.y), _trackPointer, kDMDesktopRestTime);
    if (step == MSBDHoldNone) return;   // (moved: a drag's, as -dm_event: tells them -- or past the looks' cap)
    // Moving now, short of a drag's distance: on its way into the rectangle or a drag, so no menu yet (1.7.7 fix round, both iPads: a finger that
    // began to move 0.42 s in had the menu opened under it at 0.45 s, closed again by the rectangle two frames later). The press is ours all the
    // same -- held this long, a move is the desktop's --, so its other gestures let go now (the Home Screen's own hold started jiggle mode under a
    // finger that came to rest a moment later), and it is looked at again in a moment: a finger that comes to rest gets its menu. One that keeps
    // wobbling in place (never 0.1 s within 4 pt) but stays within a drag's distance gets it at 1 s all the same: a hold (DesktopHold.h, 1.7.8 --
    // until then it got no menu and, its gestures let go, no jiggle mode either).
    if (step == MSBDHoldWait) {
        _trackOwner = MSBDTouchDesktop;
        for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }
        __weak DMDesktop *ws = self; __weak UITouch *wt = t;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_holdCheck:wt since:at]; });
        return;
    }
    if (now - _trackRestAt < kDMDesktopRestTime) {
        DM_FEATURE_MARK("desktop-hold-wobble");
        DMLog([NSString stringWithFormat:@"[desktop] a finger held %.2f s within a drag's distance, never at rest: a hold all the same", now - at]);
    }
    _trackOwner = MSBDTouchDesktop;
    if ([self dm_noteHoldMenuFor:t]) return;   // (a sticky note held still: its own menu)
    DMDesktopItemView *v = _trackView;
    if (v) {
        if (!v.window || !v.item) return;
        if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];
        [self dm_setHasKeys:YES];
    } else {
        if (![self dm_shownAt:_trackDown]) return;
        [_sel removeAllObjects]; [self dm_showSelection];
    }
    UIMenu *menu = [self dm_menuFor:v at:_trackDown];
    UIView *host = DMMenuHost();
    if (!menu || !host) return;
    for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }   // (the press is ours now)
    _holdMenu = YES;
    DM_FEATURE_MARK("desktop-own-menu");
    DMLog([NSString stringWithFormat:@"[desktop] %@ held still: %@ menu over the windows", _trackPointer ? @"a click" : @"a finger", v ? @"an icon's" : @"the desktop's"]);
    DMFinderShowMenuIn(host, menu, _trackDown);
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)loc {
    if (_lifted || _trackMode || _band || _editing || !self.userInteractionEnabled) return nil;
    // (a finger, or a pointer's primary click: held still, it opens our menu from our own hold check, -dm_holdCheck: -- UIKit asks here early in a
    //  click, long before a hold, kDMDesktopHoldMenu)
    if (_track && !_trackSecondary && DMDesktopFingerOwnMenu()) return nil;
    if ([self dm_noteOwnsMenu:i]) return [self dm_noteConfigFor:i at:loc];   // (a sticky note's: a right click opens its menu of ours, UIKit's never)
    CGPoint sp = [i.view convertPoint:loc toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    DMDesktopItemView *v = nil;
    // A pointer's secondary click: the menu is ours, in the menu window over everything (DMFinderShowMenuIn, as Finder's windows show theirs), and
    // the windows stay. UIKit's menu lives in the Home Screen's window, under the app windows, so for it the windows fade away while it is up
    // ("[lights] Home Screen icon menu"): with an app open, Quick Look or Open chosen from a desktop icon's menu made every window go and come back
    // (KT, 1.7.2 item 15). A finger's hold and a click held still: the same menu of ours (DMDesktopFingerOwnMenu, -dm_holdCheck:).
    if (_trackSecondary && _trackPointer && _track && CACurrentMediaTime() - _trackAt < 1.0) {
        if (_ownMenuAt == _trackAt) return nil;   // (asked again for the same press: its menu is up already)
        _trackSecondary = NO;
        DMDesktopItemView *at = i == _bgMenu ? nil : (DMDesktopItemView *)i.view;
        if (i == _bgMenu) {
            UIView *h = [_list hitTest:[_list convertPoint:loc fromView:i.view] withEvent:nil];
            if (h != _list || ![self dm_shownAt:sp]) return nil;
            [_sel removeAllObjects]; [self dm_showSelection];
        } else {
            if (![at isKindOfClass:[DMDesktopItemView class]] || !at.item) return nil;
            if (![_sel containsObject:at.item.path]) [self dm_select:@[at.item.path]];
            [self dm_setHasKeys:YES];
        }
        UIMenu *menu = [self dm_menuFor:at at:sp];
        UIView *host = DMMenuHost();
        DM_FEATURE_MARK("desktop-own-menu");
        DMLog([NSString stringWithFormat:@"[desktop] secondary click: %@ menu over the windows", at ? @"an icon's" : @"the desktop's"]);
        _ownMenuAt = _trackAt;
        CFTimeInterval press = _trackAt; __weak DMDesktop *ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{   // (after UIKit is done with this press)
            // (not for a press that went on into a drag meanwhile -- its moves can come in before this turn of the main queue: the menu then opened
            //  over the drag, and nothing closed it after)
            DMDesktop *s = ws;
            if (!s || s->_trackAt != press || s->_trackMode || s->_lifted || s->_band) { DMLog(@"[desktop] the press went on into a drag before its menu opened: no menu"); return; }
            DMFinderShowMenuIn(host, menu, sp);
        });
        return nil;
    }
    if (i == _bgMenu) {   // (the empty desktop only: an app icon, a widget or one of our icons has its own menu)
        UIView *h = [_list hitTest:[_list convertPoint:loc fromView:i.view] withEvent:nil];
        if (h != _list || ![self dm_shownAt:sp]) return nil;
        if (!_bgAnchor) { _bgAnchor = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 2, 2)]; _bgAnchor.userInteractionEnabled = NO; _bgAnchor.backgroundColor = [UIColor clearColor]; }
        _bgAnchor.center = [self convertPoint:loc fromView:i.view];
        if (_bgAnchor.superview != self) [self addSubview:_bgAnchor];
        [_sel removeAllObjects]; [self dm_showSelection];
    } else {
        v = (DMDesktopItemView *)i.view;
        if (![v isKindOfClass:[DMDesktopItemView class]] || !v.item) return nil;
        if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];   // (as a Mac's right click: the icon is selected, unless it is part of the selection)
        [self dm_setHasKeys:YES];
    }
    __weak DMDesktop *ws = self; __weak DMDesktopItemView *wv = v;
    return [UIContextMenuConfiguration configurationWithIdentifier:v ? v.item.path : @"desktop" previewProvider:nil actionProvider:^UIMenu *(NSArray *suggested) {
        DMDesktop *s = ws; if (!s) return nil;
        return [s dm_menuFor:wv at:sp];
    }];
}
- (UITargetedPreview *)dm_previewFor:(UIContextMenuInteraction *)i {
    UIPreviewParameters *pp = [UIPreviewParameters new];
    pp.backgroundColor = [UIColor clearColor];
    if (i == _bgMenu) return _bgAnchor.window ? [[UITargetedPreview alloc] initWithView:_bgAnchor parameters:pp] : nil;
    DMDesktopItemView *v = (DMDesktopItemView *)i.view;
    if (!v.window) return nil;
    [v layoutIfNeeded];
    CGRect shape = CGRectInset(v.icon.frame, -6.0, -6.0);
    if (!v.nameHidden) shape = CGRectUnion(shape, v.labelBack.frame);
    pp.visiblePath = [UIBezierPath bezierPathWithRoundedRect:shape cornerRadius:10.0];   // (the icon and its name lift, like an app icon; no name: the icon)
    return [[UITargetedPreview alloc] initWithView:v parameters:pp];
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i]; }
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i]; }
// While a Home Screen icon's menu is open SpringBoard puts the Dock's window under the Home Screen's (a window level assertion on its floating
// Dock controller: level -3 instead of 25, measured with winlist), so the menu -- in the Home Screen's window -- is above the Dock. Ours are not
// icon menus, so no such assertion is taken: a desktop icon's menu near the Dock opened behind it (owner, M1 3 Oct). The same level is set here
// while our menu is up, and the Dock's own level comes back when it has gone (unless SpringBoard changed it meanwhile). No assertion object is
// made: creating SpringBoard's private Dock assertions crashed it before (dock/Downloads.m).
- (void)dm_dockUnderMenu:(BOOL)under { DMDesktopDockUnder(@"menu", under, self.window.windowLevel - 1.0); }
- (void)contextMenuInteraction:(UIContextMenuInteraction *)i willDisplayMenuForConfiguration:(UIContextMenuConfiguration *)c animator:(id<UIContextMenuInteractionAnimating>)a {
    _menuOpen = i;
    [self dm_dockUnderMenu:YES];
    DMDesktopItemView *v = i == _bgMenu ? nil : (DMDesktopItemView *)i.view;
    v.transform = CGAffineTransformIdentity;   // (a finger still down that moves on now: the menu goes and the icon is dragged, -dm_event:)
    DMLog([NSString stringWithFormat:@"[desktop] Haptic Touch menu: %@", v ? @"an icon's" : @"the desktop's"]);
}
- (void)contextMenuInteraction:(UIContextMenuInteraction *)i willEndForConfiguration:(UIContextMenuConfiguration *)c animator:(id<UIContextMenuInteractionAnimating>)a {
    if (_menuOpen == i) _menuOpen = nil;
    // (the menu stops counting as a Home Screen menu over everything now that it is going, not when its fade has ended: a window its own row
    //  opened -- Quick Look -- became active and the next tick sent it away for the still-fading menu, so it showed grey and took no keys)
    if (gHomeMenuOpen) { gHomeMenuOpen = NO; DMLog(@"[desktop] menu going: no longer a Home Screen menu over the windows"); DMSyncWindowFade(); }
    __weak DMDesktop *wd = self; __weak UIContextMenuInteraction *wi = i;
    if (a) {
        _menuClosing = i; _menuClosingAt = CACurrentMediaTime();   // (its close plays until the completion: -dm_menuLetsGo: leaves it alone meanwhile)
        [a addCompletion:^{ DMDesktop *d = wd; if (d && d->_menuClosing == wi) d->_menuClosing = nil; if (!d || !d->_menuOpen) DMDesktopDockUnder(@"menu", NO, 0); }];
    } else [self dm_dockUnderMenu:NO];   // (the desktop gone meanwhile: the Dock back all the same)
    if (i == _bgMenu) { UIView *anchor = _bgAnchor; if (a) [a addCompletion:^{ [anchor removeFromSuperview]; }]; else [anchor removeFromSuperview]; }
}
// Which finger a touch is (-[UITouch _pathIndex], the same for every window's copy of one finger), or -1.
static NSInteger DMDesktopTouchFinger(UITouch *t) {
    SEL s = NSSelectorFromString(@"_pathIndex");
    if (![t respondsToSelector:s]) return -1;
    @try { return (NSInteger)((char (*)(id, SEL))objc_msgSend)(t, s); } @catch (NSException *x) { return -1; }
}
// SpringBoard's events (-[SpringBoard sendEvent:]): a finger on the desktop, followed. Held still (0.3 s on an icon, 0.35 s on the empty desktop --
// or until the Haptic Touch menu opened) and then moved: it is ours -- every other gesture on that touch lets go (the page never turns, the menu
// closes) and an icon is dragged, or the empty desktop's selection rectangle is drawn. Moved sooner: a swipe, the page's. Our own long press
// could never begin: UIKit's menu on the same spot makes every other long press wait for it (M1 3 Oct).
- (void)dm_event:(UIEvent *)e {
    // The finger being followed can stop coming in the Home Screen's window: held long enough, the empty desktop's Haptic Touch menu takes its
    // touch, and once that menu has gone UIKit sends that touch nowhere any more -- only the system gesture window's copy of the same finger keeps
    // coming (iPad 2, 3 Oct: the finger's rectangle stopped growing 0.65 s in, until the finger lifted). Then that copy is followed instead.
    UITouch *copy = nil;
    if ((_track || _trackMode) && _trackFinger >= 0 && (!_track || _track.timestamp <= _trackStamp)) {   // (_track is weak: UIKit may have let it go)
        for (UITouch *o in e.allTouches)
            if (o != _track && o.type == UITouchTypeDirect && o.phase != UITouchPhaseBegan && o.timestamp > _trackStamp && DMDesktopTouchFinger(o) == _trackFinger) { copy = o; break; }   // (never a new finger: its Began is its own)
    }
    for (UITouch *t in e.allTouches) {
        if (t.type != UITouchTypeDirect && t.type != UITouchTypeIndirectPointer) continue;   // (a finger, or a pointer's click)
        if (t.phase == UITouchPhaseBegan) {
            _touchBeganAt = CACurrentMediaTime();
            BOOL pointer = DMDesktopPointerTouch(t, e);
#if DEBUG
            // (every touch that begins in the Home Screen's window, for the pointer's path: how it arrives -- type, buttons, the private pointer
            //  flag, radius --, where, and what the desktop does with it)
            if (t.window == self.window && DMTestFlag("/tmp/macstatusbar-debug")) {
                SEL ip = NSSelectorFromString(@"_isPointerTouch"); BOOL flag = NO; @try { if ([t respondsToSelector:ip]) flag = ((BOOL (*)(id, SEL))objc_msgSend)(t, ip); } @catch (NSException *x) {}
                DMLog([NSString stringWithFormat:@"[desktop] touch began: type %ld, pointer %d (buttons %ld, _isPointerTouch %d), radius %.1f, view %@, at %@; tracking %d lifted %d band %d editing %d",
                    (long)t.type, pointer, (long)DMDesktopButtons(e), flag, t.majorRadius, t.view ? NSStringFromClass([t.view class]) : @"nil",
                    NSStringFromCGPoint([t locationInView:nil]), _track != nil, _lifted, _band != nil, _editing]);
            }
#endif
            if (_trackMode && t != _track) {
                // The finger followed was lost without an end -- neither copy reported one. A new finger touching down tells: iOS gives a lost
                // finger's number to the next one (that one's copy must never end the old drag: its lift would drop the files where it tapped), or
                // another finger lands on the desktop while the followed one has said nothing for half a second (a second finger while the first
                // still moves leaves it alone). Its rectangle or drag ends without a drop, and the new touch is taken as usual.
                NSInteger f = DMDesktopTouchFinger(t);
                BOOL reused = f >= 0 && f == _trackFinger;
                BOOL silent = !_track && t.window == self.window && t.timestamp - _trackStamp > 0.5;
                if (reused || silent) {
                    int mode = _trackMode; _trackMode = 0; _trackView = nil; _track = nil;
                    if (mode == 1) { _armed = nil; DMFinderDragEnd(_trackLast, NO, NO); [self dm_dragEnded]; } else if (mode == 2) [self dm_bandEnd];
                    else if (mode == 3) [self dm_noteDropAt:_trackLast];   // (a sticky note: let go where it was last seen)
                }
            }
            if (_track || _trackMode || _lifted || _band || _editing || !self.userInteractionEnabled || t.window != self.window) continue;
            CGPoint sp = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:t.window.screen.coordinateSpace];
            // (by place, not only by the touch's view: a pointer's click on the empty page came with no view at all, M1 3 Oct)
            UIView *at = t.view ?: [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
            BOOL onIcon = at && [at isKindOfClass:[DMDesktopItemView class]] && [at isDescendantOfView:self];
            BOOL onNote = !onIcon && [self dm_noteTrackBegin:at at:sp];   // (a sticky note: followed as an icon is -- held then moved, it is dragged; its top bar at once)
            if (!onIcon && !onNote && at != _list) continue;
            if (!onIcon && !onNote && ![self dm_shownAt:sp]) continue;
            _track = t; _pressTouch = t; _trackView = onIcon ? (DMDesktopItemView *)at : nil; _trackDown = sp; _trackLast = sp; _trackAt = CACurrentMediaTime(); _trackMode = 0;
            _trackRest = sp; _trackRestAt = _trackAt;
            _trackFinger = DMDesktopTouchFinger(t); _trackStamp = t.timestamp;
            _trackPointer = pointer; _trackOwner = MSBDTouchUndecided;
            _trackSecondary = pointer && (DMDesktopButtons(e) & UIEventButtonMaskSecondary) != 0;
            _holdMenu = NO; _trackMoved = NO;
            if (onNote) [self dm_noteHoldCueFor:t];   // (1.8.8.2 B78: a finger held still on a note's paper: it lifts at 0.2 s, the cue that a move drags it)
            if (MSBDDesktopPointerPressOurs(pointer, _trackSecondary, onNote, DMDesktopFingerOwnMenu())) [self dm_pointerPressTake:t];   // (a pointer's primary press: the desktop's from the touch down, no Home Screen editing: DesktopHold.h)
            if (DMDesktopFingerOwnMenu() && !_trackSecondary) {   // (a finger, or a click, held still: our menu, -dm_holdCheck:)
                __weak DMDesktop *ws = self; __weak UITouch *wt = t; CFTimeInterval at = _trackAt;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((pointer ? kDMDesktopHoldMenuPointer : kDMDesktopHoldMenu) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_holdCheck:wt since:at]; });
            }
            continue;
        }
        if (t != _track && t != copy) continue;
        if (t == _track && copy) continue;   // (no news of it in this event: its copy speaks for it)
        _trackStamp = MAX(_trackStamp, t.timestamp);
        // (the touch's own window can be gone once UIKit's menu took it: then where it was last seen counts)
        CGPoint sp = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:(t.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : _trackLast;
        _trackLast = sp;
        if (hypot(sp.x - _trackRest.x, sp.y - _trackRest.y) > kDMDesktopRestRadius) { _trackRest = sp; _trackRestAt = CACurrentMediaTime(); }   // (on its way: -dm_holdCheck:)
        BOOL option = NO; if (@available(iOS 13.4, *)) option = (e.modifierFlags & UIKeyModifierAlternate) != 0;
        option = option || DMTestFlag("/tmp/msb-fdrag-option");
        if (t.phase == UITouchPhaseMoved || t.phase == UITouchPhaseStationary) {
            if (t.phase == UITouchPhaseStationary) continue;
            if (!_trackMode) {
                [self dm_noteBarFirstMove:t];   // (1.8.8.2 B78: a press on a note's top bar is the note's from its first move: the page never turns from there)
                if (hypot(sp.x - _trackDown.x, sp.y - _trackDown.y) <= (_trackPointer ? 4.0 : 10.0)) continue;
                _trackMoved = YES;   // (1.8.8.2 B78: past a drag's distance -- a drag, a swipe given to the page, a press the Dock took: never a note's typing)
                CFTimeInterval held = CACurrentMediaTime() - _trackAt;
                if (_trackOwner == MSBDTouchGivenAway) {   // (the Dock's swipe down fired for it first: its App Library, never our rectangle under it too)
                    DMLog([NSString stringWithFormat:@"[desktop] moved %.2f s after touching down, but the swipe down took this touch: left to it", held]);
                    _track = nil; continue;
                }
                // (a finger that moved at once: a swipe -- the page turns. A pointer drags an icon or draws the rectangle at once, as on a Mac)
                if (!_trackPointer && held < ([self dm_noteTracked] ? [self dm_noteHoldToMove] : DMDesktopHoldToTake(_trackView != nil)) && !_menuOpen) {
#if DEBUG
                    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[desktop] moved %.2f s after touching down, as a finger: a swipe, left to the page", held]);
#endif
                    _track = nil; continue;
                }
                _trackOwner = MSBDTouchDesktop;   // (the desktop's from here: a Home Screen gesture that asks now is refused, DesktopHold.h)
                // (our menu of this hold goes: the finger moved on, it drags -- out of sight at once, not fading over the drag's first frames: 1.7.7 fix
                //  round, the menu must never show once a move has started)
                if (_holdMenu) { _holdMenu = NO; gOverlay.alpha = 0.0; DMCloseOverlay(); }
                BOOL menuUp = _menuOpen != nil;
                [_menuOpen dismissMenu];   // (an open menu closes the way UIKit closes it; one not open yet never opens: its gestures let go below)
                for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled && !(menuUp && [_menuGRs containsObject:o])) { o.enabled = NO; o.enabled = YES; }   // (it is ours now)
                if (!menuUp) [self dm_menuLetsGo:_trackView];   // (and the menu of this press, not open yet, is called off in UIKit itself)
                for (UIView *v = self.superview; v; v = v.superview) if ([v isKindOfClass:[UIScrollView class]]) { UIPanGestureRecognizer *pan = ((UIScrollView *)v).panGestureRecognizer; pan.enabled = NO; pan.enabled = YES; }
                DMDesktopItemView *v = _trackView;
                if ([self dm_noteTracked]) {   // (a sticky note held, then moved: track mode 3, it follows the finger -- never Finder's file drag)
                    if (![self dm_noteLiftAt:sp]) { _track = nil; continue; }
                    _trackMode = 3;
                } else if (v && v.window) {
                    _trackMode = 1; [self dm_setHasKeys:YES];
                    if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];
                    DMLog([NSString stringWithFormat:@"[desktop] %@ on an icon%@: the icon lifts", _trackPointer ? @"a pointer drag" : [NSString stringWithFormat:@"a finger held %.2f s and moved", held], menuUp ? @" (its menu goes)" : @""]);
                    _armed = v;
                    [self dm_liftAt:sp held:v option:option];
                } else if (!v) {
                    _trackMode = 2;
                    DMLog([NSString stringWithFormat:@"[desktop] %@ on the empty desktop: the selection rectangle", _trackPointer ? @"a pointer drag" : [NSString stringWithFormat:@"a finger held %.2f s and moved", held]]);
                    BOOL add = NO; if (@available(iOS 13.4, *)) add = (e.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift)) != 0;
                    [self dm_bandBeginAt:[self convertPoint:_trackDown fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] add:add];
                } else { _track = nil; continue; }
            }
            if (_trackMode == 1) {
                [self dm_smoothSyncGrabAt:sp ended:NO];
#if DEBUG
                CFTimeInterval t0 = CACurrentMediaTime(); DMFinderDragMove(sp, option); DMFDRecMove(CACurrentMediaTime() - t0);   // (/tmp/msb-dragrec: each move's time)
#else
                DMFinderDragMove(sp, option);
#endif
            }
            else if (_trackMode == 2) [self dm_bandTo:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]];
            else if (_trackMode == 3) [self dm_noteDragTo:sp];
        } else if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) {
            int mode = _trackMode;
            _track = nil; _trackView = nil; _trackMode = 0; _holdMenu = NO;   // (a menu the hold opened stays: a row is tapped next)
            if (mode == 1) {
                _armed = nil;
                BOOL drop = (t.phase == UITouchPhaseEnded);
                if (drop) [self dm_smoothSyncGrabAt:sp ended:YES];
                DMFinderDragEnd(sp, drop, option);
                [self dm_dragEnded];
            }
            else if (mode == 2) [self dm_bandEnd];
            else if (mode == 3) [self dm_noteDropAt:sp];
        }
    }
}
// A gesture of the Home Screen's asks to begin (dock/Dock.x: the search view's -- the Dock's swipe down that opens the App Library, Spotlight's pull):
// is its touch the desktop's? The finger followed above once held long enough that a move is the desktop's, a pointer's press at once, and one already
// dragging, drawing the rectangle or holding its menu. UIKit's pans begin a few points before -dm_event: takes a move (10 pt), so the swipe down was
// decided first: a finger held 0.35-0.45 s and then moved down drew the rectangle and opened the App Library too (1.7.7 fix round, both iPads; held
// longer, the hold's menu had already made the other gestures let go).
// Decided once per touch (DesktopHold.h, 1.7.8; the fix-round review's N1): the first "ours" sticks, and a touch the swipe down took
// (-dm_touchGivenAwayFor:) is never the desktop's after -- asked separately, the pan's early "not yet" and the move's later "ours" both acted on
// one finger, the App Library under the rectangle.
- (BOOL)dm_touchIsOursFor:(UIGestureRecognizer *)g {
    UITouch *t = _track;
    if (!t || ![t.gestureRecognizers containsObject:g]) return NO;
    return MSBDDesktopTouchOursAnswer(&_trackOwner, _trackMode != 0, _holdMenu, _trackPointer, CACurrentMediaTime() - _trackAt, [self dm_noteTracked] ? [self dm_noteHoldToMove] : DMDesktopHoldToTake(_trackView != nil));
}
- (void)dm_touchGivenAwayFor:(UIGestureRecognizer *)g {
    UITouch *t = _track;
    if (!t || ![t.gestureRecognizers containsObject:g]) return;
    MSBDDesktopTouchGiveAway(&_trackOwner);
    if (_trackOwner == MSBDTouchGivenAway) { DM_FEATURE_MARK("desktop-touch-given-away"); DMLog(@"[desktop] the swipe down took this touch: the desktop lets it go"); }
}
// ---- rename in place ----
- (void)dm_beginRename:(NSString *)path {
    if ([path isEqualToString:@MSBD_VOL_KEY_IPAD] || DMFinderDriveInfo(DMFinderReal(path)) != nil) return;
    DM_FEATURE_MARK("desktop-rename");
    [self dm_noteEnd:@"a name is edited"];   // (1.8.8.1: one or the other in the typing window -- a new folder's name a moment after a tap on a note ends the note first)
    [self dm_endRename:YES];
    DMDesktopItemView *v = _views[path.lastPathComponent];
    if (!v || !DMFinderCanChange(path)) return;
    [self dm_select:@[path]];
    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.font = _font ?: [UIFont systemFontOfSize:12.0]; tf.textAlignment = NSTextAlignmentCenter;
    tf.backgroundColor = [UIColor systemBackgroundColor]; tf.textColor = [UIColor labelColor];
    tf.layer.borderColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.8].CGColor; tf.layer.borderWidth = 1.5; tf.layer.cornerRadius = 3.0;
    tf.autocorrectionType = UITextAutocorrectionTypeNo; tf.autocapitalizationType = UITextAutocapitalizationTypeNone; tf.spellCheckingType = UITextSpellCheckingTypeNo;
    tf.smartQuotesType = UITextSmartQuotesTypeNo; tf.smartDashesType = UITextSmartDashesTypeNo; tf.returnKeyType = UIReturnKeyDone;
    tf.text = v.item.name; tf.delegate = self;
    // (a name edited on the desktop is the desktop's: its window is the key window and the field has the typing; an active native window stays
    //  active and in front, as a touch on the desktop leaves it (1.7.8). SpringBoard's own key handling comes before the field's: there the desktop
    //  goes first while it renames (-dm_hasKeys), so Return ends the rename and never reaches Finder -- it did, 1.6.0 parity pass on 17.5 / 16.7.7)
    UIWindow *key = nil; for (UIWindow *w in self.window.windowScene.windows) if (w.isKeyWindow) key = w;
    _keyBefore = key;
    // (in a window of its own above the app windows and the Dock, so its keyboard is above them too: DMDesktopRenameHost)
    _renameField = tf; _renamePath = path; _renamePlaced = NO;
    UIView *host = DMDesktopRenameHost(), *parent = host ?: (UIView *)self;
    [parent addSubview:tf];
    [self dm_fitRenameField];   // (its place under the icon, in the host's points)
    DMDesktopFocus(YES);
    UIWindow *typeIn = host ? gDesktopRenameWindow : self.window;
    if (!typeIn.isKeyWindow) [typeIn makeKeyWindow];
    [tf becomeFirstResponder];
    NSString *base = (!v.item.dir && v.item.name.pathExtension.length && v.item.name.stringByDeletingPathExtension.length) ? v.item.name.stringByDeletingPathExtension : v.item.name;
    UITextPosition *start = tf.beginningOfDocument, *end = [tf positionFromPosition:start offset:(NSInteger)base.length];
    if (end) tf.selectedTextRange = [tf textRangeFromPosition:start toPosition:end];
    [self dm_fitRenameField];
    DMLog([NSString stringWithFormat:@"[desktop] rename in place (first responder %d, %@)", tf.isFirstResponder, host ? [NSString stringWithFormat:@"its own window at %.1f", gDesktopRenameWindow.windowLevel] : @"in the desktop"]);
}
// The on-screen keyboard covers the lower part of the screen: a name edited there (an icon low on the desktop, a New Text File made where the
// finger was) stood hidden under it (iPad 2, landscape). The field moves up above the keyboard while it is up, and back under its icon after.
// Its place is worked out in screen points from its icon each time (the icons move with a turn) and put into whatever holds the field.
- (void)dm_fitRenameField {
    [self dm_noteFit];   // (a sticky note being typed in: lifted over the keyboard, fitted again after a turn)
    UITextField *tf = _renameField;
    UIView *host = tf.superview;
    if (!tf || !host) return;
    DMDesktopItemView *v = _views[_renamePath.lastPathComponent];
    if (v && v.window) {   // (under its icon, as wide as its name and at least 140 points)
        CGRect lf = [v convertRect:v.label.frame toView:self];
        CGRect own = CGRectMake(CGRectGetMidX(lf) - MAX(lf.size.width, 140.0) / 2.0, lf.origin.y - 2.0, MAX(lf.size.width, 140.0), lf.size.height + 4.0);
        _renameHome = [self convertRect:own toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    }
    CGRect f = MSBDRenameFieldFrame(_renameHome, gOwnKeyboardFrame);   // (DesktopRename.h; both in screen points)
    CGRect local = [host convertRect:f fromCoordinateSpace:(host.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (!DMDesktopFrameOK(local)) return;
    CGRect now = tf.frame;
    if (_renamePlaced && fabs(now.origin.x - local.origin.x) < 0.5 && fabs(now.origin.y - local.origin.y) < 0.5 && fabs(now.size.width - local.size.width) < 0.5 && fabs(now.size.height - local.size.height) < 0.5) return;
    if (!_renamePlaced) { _renamePlaced = YES; if (DMDesktopFrameOK(local)) tf.frame = local; return; }
    [UIView animateWithDuration:0.2 animations:^{ if (DMDesktopFrameOK(local)) tf.frame = local; }];
    DMLog([NSString stringWithFormat:@"[desktop] rename field %@ (keyboard %@, field on the screen %@)", CGRectEqualToRect(f, _renameHome) ? @"under its icon" : @"above the keyboard", NSStringFromCGRect(gOwnKeyboardFrame), NSStringFromCGRect(f)]);
}
- (void)dm_endRename:(BOOL)commit {
    UITextField *tf = _renameField; NSString *path = _renamePath;
    if (!tf) return;
    _renameField = nil; _renamePath = nil;
    NSString *t = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    BOOL hosted = tf.window && tf.window == gDesktopRenameWindow;
    [tf resignFirstResponder]; [tf removeFromSuperview];
    DMDesktopFocus(NO);
    DMDesktopRenameHostDone();
    UIWindow *before = _keyBefore; _keyBefore = nil;
    if (before && before != self.window && before != gDesktopRenameWindow && !before.hidden) [before makeKeyWindow];
    else if (hosted && self.window && !self.window.hidden && !self.window.isKeyWindow) [self.window makeKeyWindow];   // (the keys where the old way left them)
    if (commit && t.length && ![t isEqualToString:path.lastPathComponent]) {
        NSArray *f = _places[path.lastPathComponent]; if (f && !_places[t]) _places[t] = f;   // (the new name takes the place at once)
        if (DMNamesHiddenRenaming(_hiddenNames, path.lastPathComponent, t, [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]])) [self dm_saveNames];   // (and its hidden name)
        _selectWhenListed = @[[path.stringByDeletingLastPathComponent stringByAppendingPathComponent:t]];   // (and stays selected, as on a Mac)
        DMFinderOps().path = _folder;
        [DMFinderOps() dm_renameItem:path to:t];
    }
    DMLog([NSString stringWithFormat:@"[desktop] rename in place ended: %@", commit ? @"kept the typing" : @"name kept"]);
}
- (BOOL)textFieldShouldReturn:(UITextField *)tf { if (tf == _renameField) { [self dm_endRename:YES]; return NO; } return YES; }
- (void)textFieldDidEndEditing:(UITextField *)tf { if (tf == _renameField) [self dm_endRename:YES]; }

// ---- keys (a hardware keyboard, while the desktop was clicked last) ----
// A text field of SpringBoard's has the typing -- the App Library's search, Spotlight's, the Dock's Downloads search: the first responder of the
// key window, a text input (`except`: the desktop's own rename field). Its keys are its own, never the desktop's (1.7.4 item 19: Cmd-A typed in the
// App Library's search field selected every desktop item, the desktop having the keys with nothing in front of it).
static BOOL DMSBTextFieldTyping(UIResponder *except) {
    if (DMTestFlag("/tmp/msb-desktop-textkeys")) return NO;   // (debug: as before 1.7.4)
    return DMSBTextInputTypingBut(gDesktopRenameWindow, except);   // (StatusBar.x's walk; the desktop's own typing window never counts, 1.8.8.1)
}
// (the desktop has the keys when it was clicked last, or when nothing is in front of it: no Finder window active, no app in front -- and no text
//  field of SpringBoard's typing, DMSBTextFieldTyping)
- (BOOL)dm_hasKeys { return (_hasKeys || _renameField || [self dm_noteActive] || (!gNativeActive && !DMActiveApp())) && self.window && self.userInteractionEnabled && !_editing && !DMSBTextFieldTyping(_renameField); }
- (void)dm_setHasKeys:(BOOL)has { _hasKeys = has; DMDesktopKeysFocus(has); }   // (and SpringBoard's keyboard focus with them, DMDesktopKeysFocus)
- (BOOL)dm_ownsKeys { return _hasKeys; }   // (clicked last: given back when a native window is made active, DMDesktopYieldKeys)
- (BOOL)dm_typingNow { return _renameField != nil || [self dm_noteActive]; }
- (void)dm_typingEnd:(NSString *)why {
    [self dm_noteEnd:why];   // (a sticky note: saved)
    if (!_renameField) return;
    DMLog([NSString stringWithFormat:@"[desktop] the desktop's typing ends: %@", why]);
    [self dm_endRename:YES];
}
// ---- the arrow keys and Quick Look on the desktop (1.8.4.2, KT 9 Nov; the rule: common/DesktopArrows.h) ------------------------------------
- (NSArray<DMDesktopItemView *> *)dm_arrowViews {   // (the icons that are there to move to, in reading order: not one being dragged or hidden)
    NSMutableArray<DMDesktopItemView *> *shown = [NSMutableArray array];
    for (DMFinderItem *it in [self dm_allItems]) { DMDesktopItemView *v = _views[it.name]; if (v && !v.hidden && v.alpha > 0.45 && ![_dragViews containsObject:v]) [shown addObject:v]; }
    long n = (long)shown.count;
    if (n < 2) return shown;
    double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n); long *o = malloc(sizeof(long) * n);
    for (long i = 0; i < n; i++) { x[i] = shown[i].center.x; y[i] = shown[i].center.y; }
    MSBDDesktopReadingOrder(x, y, n, _cellH, o);
    NSMutableArray<DMDesktopItemView *> *ordered = [NSMutableArray arrayWithCapacity:n];
    for (long i = 0; i < n; i++) [ordered addObject:shown[o[i]]];
    free(x); free(y); free(o);
    return ordered;
}
// One step from the icon selected last: that icon alone is the selection then, and an open Quick Look follows it. The path now selected, nil if it stayed.
- (NSString *)dm_stepSelection:(int)move {
    if (_editing || _renameField) return nil;
    NSArray<DMDesktopItemView *> *views = [self dm_arrowViews];
    long n = (long)views.count, from = -1;
    if (!n) return nil;
    NSString *last = _sel.lastObject;
    for (long i = 0; last && i < n; i++) if ([views[i].item.path isEqualToString:last]) { from = i; break; }
    long to = -1;
    if (move == MSBD_STEP_SWIPE_NEXT || move == MSBD_STEP_SWIPE_PREV) to = MSBDPreviewStep(move, 0, 1, from, n);
    else {
        double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n);
        for (long i = 0; i < n; i++) { x[i] = views[i].center.x; y[i] = views[i].center.y; }
        to = MSBDDesktopArrowTarget(move, x, y, n, from, _cellW, _cellH);
        free(x); free(y);
    }
    if (to < 0 || to >= n || (to == from && _sel.count == 1)) return nil;
    NSString *p = views[to].item.path;
    [self dm_select:@[p]];
    [[self dm_quickLookWindow] dm_follow:p];
    return p;
}
// (YES only when the selection moved: otherwise the key goes on as it did before the desktop had arrows; nothing under the Cover Sheet or the App Switcher, whose keys these are)
- (BOOL)dm_arrow:(int)move { DM_FEATURE_MARK("desktop-arrow-keys"); if (DMCoverSheetShown() || DMSwitcherVisible()) return NO; return [self dm_stepSelection:move] != nil; }
- (DMQuickLookWindow *)dm_quickLookWindow {
    for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMQuickLookWindow class]] && ((DMQuickLookWindow *)w).browser == (id)self && !w.hidden) return (DMQuickLookWindow *)w;
    return nil;
}
// Space: Quick Look on the selected icon; Space again while it is open closes it, as in Finder.
- (void)dm_quickLookSelected:(NSArray<DMFinderItem *> *)sel {
    DMQuickLookWindow *q = [self dm_quickLookWindow];
    if (q) { [q close]; return; }
    DMFinderItem *it = nil;
    for (DMFinderItem *x in sel) {
        if (MSBDVolIsNonFileKey(x.name.UTF8String)) continue;
        if (!it || [x.path isEqualToString:_sel.lastObject]) it = x;
    }
    if (it) DMQuickLookOpenFrom(it.path, self);
}
// (DMQuickLookBrowser: Quick Look opened from the desktop moves through its icons as from a Finder window, and hands the keys back when closed by a key)
- (NSString *)dm_previewStep:(int)move { return [self dm_stepSelection:move]; }
- (void)dm_previewSelect:(NSString *)path { if (_views[path.lastPathComponent]) [self dm_select:@[path]]; }
- (NSArray<NSString *> *)dm_previewPaths {   // (files and documents, in reading order; never a folder, volume or an app, as Finder's)
    NSMutableArray *a = [NSMutableArray array];
    for (DMDesktopItemView *v in [self dm_arrowViews]) { DMFinderItem *it = v.item; if (!MSBDVolIsNonFileKey(it.name.UTF8String) && (!it.dir || (it.package && ![it.name.pathExtension.lowercaseString isEqualToString:@"app"])) && !it.cloud && !it.app) [a addObject:it.path]; }
    return a;
}
- (void)dm_previewClosed { [self dm_setHasKeys:YES]; }
- (BOOL)dm_handleKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    BOOL cmd = m == UIKeyModifierCommand, cmdShift = m == (UIKeyModifierCommand | UIKeyModifierShift), none = m == 0;
    long c = (long)key.keyCode;
    if ([self dm_noteActive]) return [self dm_noteKey:key];   // (a sticky note being typed in: Esc, its Command editing keys; the rest is typed)
    if (_renameField) {
        if (c == UIKeyboardHIDUsageKeyboardEscape && none) { [self dm_endRename:NO]; return YES; }
        if (c == UIKeyboardHIDUsageKeyboardReturnOrEnter && none) { [self dm_endRename:YES]; return YES; }
        return NO;
    }
    NSArray<DMFinderItem *> *sel = [self dm_selectedItems];
    DMFinderWindow *ops = DMFinderOps();
    switch (c) {
        case UIKeyboardHIDUsageKeyboardSpacebar: if (none && sel.count) { [self dm_quickLookSelected:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardReturnOrEnter: if (none && sel.count == 1) { [self dm_beginRename:sel.firstObject.path]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardO: if (cmd && sel.count) { [self dm_openItems:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardDownArrow: if (cmd && sel.count) { [self dm_openItems:sel]; return YES; } if (none) return [self dm_arrow:MSBD_STEP_DOWN]; break;
        case UIKeyboardHIDUsageKeyboardUpArrow: if (none) return [self dm_arrow:MSBD_STEP_UP]; break;
        case UIKeyboardHIDUsageKeyboardLeftArrow: if (none) return [self dm_arrow:MSBD_STEP_LEFT]; break;
        case UIKeyboardHIDUsageKeyboardRightArrow: if (none) return [self dm_arrow:MSBD_STEP_RIGHT]; break;
        case UIKeyboardHIDUsageKeyboardDeleteOrBackspace: if (cmd && sel.count) { [self dm_trash:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardE: if (cmd && sel.count && DMDriveCanEject()) {
            BOOL any = NO;
            for (DMFinderItem *x in sel) if (MSBDVolKeyAllowsEject(x.name.UTF8String, 1)) { any = YES; if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display); }
            if (any) return YES;
        } break;
        case UIKeyboardHIDUsageKeyboardI: if (cmd && sel.count) { for (DMFinderItem *x in sel) [ops getInfo:x]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardZ: if (cmd && [ops dm_canUndo]) { ops.path = _folder; [ops dm_undo]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardA: if (cmd) { [self dm_select:[[self dm_allItems] valueForKey:@"path"]]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardC: if (cmd && sel.count) {
            NSMutableArray<NSString *> *cp = [NSMutableArray array];
            for (DMFinderItem *x in sel) if (!MSBDVolIsNonFileKey(x.name.UTF8String)) [cp addObject:x.path];
            if (cp.count) gFinderClipboard = cp;
            return YES;
        } break;
        case UIKeyboardHIDUsageKeyboardN: if (cmdShift) { [self dm_newFolderAt:[self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardD: if (cmdShift) { DMFinderOpen(_folder, YES); return YES; } break;
        case UIKeyboardHIDUsageKeyboardEscape: if (none && sel.count) { [self dm_select:@[]]; return YES; } break;
        default: break;
    }
    return NO;
}

// One line for the untested-iPadOS diagnostics (DMDesktopDiag): page 1's list (class, size), whether page 1 shows, jiggle mode, how many of our
// icons, and what lies on the page (app icons / widgets kept free, the list's focus guides, the page dots) -- the facts that tell, from a report,
// whether the Home Screen still has the shape this desktop expects. Names and numbers only (no file names).
- (NSString *)dm_diagLine {
    UIView *list = _list;
    NSUInteger icons = 0, widgets = 0, guides = 0;
    Class iv = objc_getClass("SBIconView"), fg = objc_getClass("SBHFocusGuideView");
    for (UIView *v in list.subviews) {
        if (v == self) continue;
        if (iv && [v isKindOfClass:iv]) { if ([NSStringFromClass([v class]) containsString:@"Widget"]) widgets++; else icons++; }
        else if ([NSStringFromClass([v class]) containsString:@"Widget"]) widgets++;
        else if (fg && [v isKindOfClass:fg]) guides++;
    }
    NSUInteger occupied = [self dm_occupied].count;
    return [NSString stringWithFormat:@"page1 %@ %.0fx%.0f shown %d editing %d alpha %.1f; items %lu; on page: icons %lu widgets %lu guides %lu, kept free %lu%@",
            list ? NSStringFromClass([list class]) : @"none", list.bounds.size.width, list.bounds.size.height, [self dm_pageShowing], _editing, self.alpha,
            (unsigned long)_items.count, (unsigned long)icons, (unsigned long)widgets, (unsigned long)guides, (unsigned long)occupied, [self dm_noteDiag]];
}

#if DEBUG
// desk_<what>[:<arg>] (StatusBar.x trigger): the desktop's state and actions for tests -- names only of the test items.
- (void)dm_debug:(NSString *)spec {
    NSRange r = [spec rangeOfString:@":"];
    NSString *act = r.location == NSNotFound ? spec : [spec substringToIndex:r.location], *arg = r.location == NSNotFound ? nil : [spec substringFromIndex:r.location + 1];
    DMDesktopItemView *v = arg ? _views[arg] : nil;
    if ([act isEqualToString:@"state"]) {
        DMLog([NSString stringWithFormat:@"[desktop] test state: list %@ %@, items %lu, side %.1f cell %.0fx%.0f font %@ %.1f, editing %d, alpha %.2f, area %@, selected %lu, keys %d",
               _list ? NSStringFromClass([_list class]) : @"none", NSStringFromCGRect(_list.frame), (unsigned long)_items.count, _side, _cellW, _cellH, _font.fontName, _font.pointSize, _editing, self.alpha,
               NSStringFromCGRect([self dm_area]), (unsigned long)_sel.count, _hasKeys]);
        for (NSString *n in _views) if ([n hasPrefix:@"MSB"]) DMLog([NSString stringWithFormat:@"[desktop] test icon %@ at %@ (screen %@) selected %d", n, NSStringFromCGRect(_views[n].frame), NSStringFromCGPoint([self dm_screen:_views[n].center]), _views[n].selected]);
        NSUInteger hits = 0; for (NSValue *o in [self dm_occupied]) for (NSString *n in _views) if (CGRectIntersectsRect(o.CGRectValue, _views[n].frame)) hits++;
        DMLog([NSString stringWithFormat:@"[desktop] test occupied: %lu icon views", (unsigned long)[self dm_occupied].count]);
        DMLog([NSString stringWithFormat:@"[desktop] test: %lu icon(s) over an app icon or widget", (unsigned long)hits]);
    }
    else if ([act isEqualToString:@"select"] && v) [self dm_select:@[v.item.path]];
    else if ([act isEqualToString:@"selectall"]) [self dm_select:[_items valueForKey:@"path"]];
    else if ([act isEqualToString:@"edit"]) {   // edit:<0|1>: the Home Screen's jiggle mode on / off (the icon manager's own switch)
        id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
        if ([im respondsToSelector:@selector(setEditing:)]) ((void (*)(id, SEL, BOOL))objc_msgSend)(im, @selector(setEditing:), [arg boolValue]);
    }
    else if ([act isEqualToString:@"open"] && v) [self dm_openItems:@[v.item]];
    else if ([act isEqualToString:@"menutitles"]) {   // menutitles[:<name>]: the menu's rows for that icon (with the selection), or the empty desktop's
        UIMenu *m = [self dm_menuFor:v at:CGPointZero]; NSMutableArray *t = [NSMutableArray array];
        for (UIMenuElement *g in m.children) { if ([g isKindOfClass:[UIMenu class]]) { for (UIMenuElement *x in ((UIMenu *)g).children) [t addObject:[NSString stringWithFormat:@"%@%@", x.title, [x isKindOfClass:[UIAction class]] && (((UIAction *)x).attributes & UIMenuElementAttributesDisabled) ? @" (off)" : [x isKindOfClass:[UIAction class]] && (((UIAction *)x).attributes & UIMenuElementAttributesDestructive) ? @" (red)" : @""]]; [t addObject:@"|"]; } }
        DMLog([NSString stringWithFormat:@"[desktop] test menu: %@", [t componentsJoinedByString:@" "]]); }
    else if ([act isEqualToString:@"hidename"] && v) [self dm_setNamesHidden:!DMNamesHiddenEvery(_hiddenNames, @[v.item.name]) for:@[v.item.name]];   // hidename:<name>: its Hide / Show Name
    else if ([act isEqualToString:@"names"]) {   // names: the record (test items only) and each test icon's name: shown or hidden, its frame, VoiceOver's label
        NSMutableArray *rec = [NSMutableArray array]; for (NSString *n in DMNamesHiddenToStore(_hiddenNames)) [rec addObject:[n hasPrefix:@"MSB"] ? n : @"(other)"];
        DMLog([NSString stringWithFormat:@"[desktop] test names: record [%@], every name hidden %d", [rec componentsJoinedByString:@", "], gDesktopHideNames]);
        for (NSString *n in _views) if ([n hasPrefix:@"MSB"]) { DMDesktopItemView *x = _views[n];
            DMLog([NSString stringWithFormat:@"[desktop] test name %@: hidden %d (label %d, capsule %d), frame %@, ax \"%@\"", n, x.nameHidden, x.label.hidden, x.labelBack.hidden, NSStringFromCGRect(x.frame), x.accessibilityLabel]); }
    }
    else if ([act isEqualToString:@"cleanup"]) [self dm_cleanUp];
    else if ([act isEqualToString:@"dup"] && v) [self dm_duplicate:@[v.item]];
    else if ([act isEqualToString:@"rename"] && v) [self dm_beginRename:v.item.path];
    else if ([act isEqualToString:@"renameto"]) { NSArray *q = [arg componentsSeparatedByString:@"|"]; DMDesktopItemView *x = q.count == 2 ? _views[q[0]] : nil; if (x) { DMFinderOps().path = _folder; [DMFinderOps() dm_renameItem:x.item.path to:q[1]]; } }
    else if ([act isEqualToString:@"trash"] && v) [self dm_trash:@[v.item]];
    else if ([act isEqualToString:@"newfolder"]) [self dm_newFolderAt:[self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]];
    else if ([act isEqualToString:@"newtext"]) { NSArray *q = [arg componentsSeparatedByString:@","];   // newtext[:<x>,<y>]: New Text File at that screen point
        [self dm_newTextFileAt:q.count == 2 ? CGPointMake([q[0] doubleValue], [q[1] doubleValue]) : [self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]]; }
    else if ([act isEqualToString:@"undo"]) { DMFinderOps().path = _folder; [DMFinderOps() dm_undo]; }
    else if ([act isEqualToString:@"endrename"]) [self dm_endRename:[arg isEqualToString:@"1"]];
    else if ([act isEqualToString:@"type"] && _renameField) _renameField.text = arg;
    else if ([act isEqualToString:@"place"]) { NSArray *q = [arg componentsSeparatedByString:@","]; DMDesktopItemView *x = q.count == 3 ? _views[q[0]] : nil;   // place:<name>,<x>,<y>: as if dropped there (screen point)
        if (x) { CGRect area = [self dm_area]; CGPoint p = [self convertPoint:CGPointMake([q[1] doubleValue], [q[2] doubleValue]) fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
                 DMPlacer pl; [self dm_placer:&pl area:area]; for (NSString *n in _views) if (_views[n] != x) DMPlacerTake(&pl, _views[n].frame);
                 int fits = 1; CGPoint c = DMPlacerPlaceNear(&pl, p, &fits); DMPlacerFree(&pl);
                 if (fits) _places[x.item.name] = [self dm_fractionFor:c area:area];
                 [self dm_savePlaces]; [self dm_placeAgain]; } }
    else if ([act isEqualToString:@"folderimage"]) { _folderImage = nil; [self dm_list]; }
    else if ([act isEqualToString:@"note"]) [self dm_noteDebug:arg ?: @"state"];   // note:<what>[,<args>]: the sticky notes (DesktopNotes.h)
    // ---- the app icons' corners (1.7.9 item 4, DesktopCorner.h) ----
    else if ([act isEqualToString:@"corner"]) {   // corner: the corner in force, the Home Screen's shape read and where from, each app icon's picture source
        DMLog([NSString stringWithFormat:@"[desktop] test corner: set %.4f, home %.4f custom %d (%@), info %.1f pt x%.0f r %.2f, gen %lu, force %d, side %.1f, engine: probe %d, Home Screen's icons %d",
               gDesktopAppCorner, gDesktopThemeCorner, gDesktopThemeCustom, gDesktopThemeFrom, gDesktopThemeInfo.size.width, gDesktopThemeInfo.scale,
               gDesktopThemeInfo.continuousCornerRadius, (unsigned long)gDesktopCornerGen, gDesktopCornerForce, _side, gDesktopProbeEngine, gDesktopHomeEngine]);
        for (DMFinderItem *it in _items) if ([it.name hasSuffix:@".app"]) { NSString *from = nil; MSBDPaintedTile t; UIImage *a = DMDesktopAppArtwork(DMDesktopAppBundleID(it.path), it.path, [UIScreen mainScreen].scale, &from, &t);
            CGRect part = a ? DMDesktopTileWindow(t, gDesktopAppCorner >= 0 ? gDesktopAppCorner : gDesktopThemeCorner, a.size.width * a.scale) : kDMDesktopWhole;
            DMLog([NSString stringWithFormat:@"[desktop] test corner app %@ (%@): picture before the mask from %@ %@, shown %@; painted tile %@, part shown %@", [it.name hasPrefix:@"MSB"] || [it.name hasPrefix:@"Tips"] ? it.name : @"(other)",
                   DMDesktopAppBundleID(it.path) ? @"has id" : @"no id", from, a ? NSStringFromCGSize(a.size) : @"-", NSStringFromCGSize(_views[it.name].icon.image.size),
                   t.found ? [NSString stringWithFormat:@"%.3f %.3f %.3f %.3f corner %.3f", t.x0, t.y0, t.x1, t.y1, t.fraction] : @"none", NSStringFromCGRect(part)]); }
    }
    else if ([act isEqualToString:@"cornerprobe"]) {   // cornerprobe[:<side>]: the Home Screen's shape as read at that side (the Home Screen's by default) -> /tmp/msb-cornerprobe.png
        MSBDIconImageInfo i = gDesktopThemeInfo;
        if (arg.doubleValue > 8) { double k = i.size.width > 0 ? i.continuousCornerRadius / i.size.width : MSBD_DESKTOP_CORNER_IPADOS; i.size = CGSizeMake(arg.doubleValue, arg.doubleValue); i.continuousCornerRadius = k * arg.doubleValue; }
        if (i.scale < 1) i.scale = [UIScreen mainScreen].scale;
        BOOL engine = NO; UIImage *p = DMDesktopCornerProbe(i, &engine); double gap = 0, f = p ? DMDesktopReadEngineMask(p, &gap) : -1;
        BOOL ok = p && [UIImagePNGRepresentation(p) writeToFile:@"/tmp/msb-cornerprobe.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerprobe at %.1f pt (x%.0f, SpringBoard's corner %.2f): picture %@ %@, engine %d, asked %d, fit %.4f (radius %.2f pt) gap %.3f px custom %d, png %d",
               i.size.width, i.scale, i.continuousCornerRadius, p ? NSStringFromCGSize(p.size) : @"none", p ? [NSString stringWithFormat:@"x%.0f", p.scale] : @"", engine, gDesktopProbeAsked, f, f * i.size.width, gap, MSBDCornerIsCustom(gap), ok]);
    }
    else if ([act isEqualToString:@"cornerart"] && v) {   // cornerart:<name>: that app's pictures -> /tmp/msb-corner-{art,home,shown}.png (before the mask, the Home Screen's, shown)
        NSString *from = nil; NSString *bid = DMDesktopAppBundleID(v.item.path); MSBDPaintedTile t;
        UIImage *a = DMDesktopAppArtwork(bid, v.item.path, [UIScreen mainScreen].scale, &from, &t), *h = DMFinderIcon(v.item, _side), *s = v.icon.image;
        BOOL w1 = a && [UIImagePNGRepresentation(a) writeToFile:@"/tmp/msb-corner-art.png" atomically:NO], w2 = h && [UIImagePNGRepresentation(h) writeToFile:@"/tmp/msb-corner-home.png" atomically:NO];
        BOOL w3 = s && [UIImagePNGRepresentation(s) writeToFile:@"/tmp/msb-corner-shown.png" atomically:NO];
        double gap = 0, f = h ? DMDesktopReadEngineMask(h, &gap) : -1;
        DMLog([NSString stringWithFormat:@"[desktop] test cornerart: before the mask from %@ %@ x%.0f; Home Screen's %@ x%.0f (its corner %.4f gap %.3f px); shown %@ x%.0f; png %d %d %d",
               from, a ? NSStringFromCGSize(a.size) : @"-", a.scale, h ? NSStringFromCGSize(h.size) : @"-", h.scale, f, gap, s ? NSStringFromCGSize(s.size) : @"-", s.scale, w1, w2, w3]);
    }
    else if ([act isEqualToString:@"cornerab"] && v) {   // cornerab:<name>: that app at square, 0.2, the theme's and a circle, the whole picture over the painted tile -> /tmp/msb-corner-ab.png
        NSString *from = nil; MSBDPaintedTile t; CGFloat sc = [UIScreen mainScreen].scale, n = 96;
        UIImage *a = DMDesktopAppArtwork(DMDesktopAppBundleID(v.item.path), v.item.path, sc, &from, &t), *h = DMFinderIcon(v.item, n);
        double theme = gDesktopThemeCorner >= 0 ? gDesktopThemeCorner : MSBD_DESKTOP_CORNER_IPADOS;
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.scale = sc; fmt.opaque = NO;
        UIImage *ab = !a ? nil : [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(5 * (n + 8), 2 * (n + 8)) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            double rs[4] = { 0, 0.2, theme, 0.5 };
            [[UIColor colorWithWhite:0.5 alpha:1] setFill]; UIRectFill(CGRectMake(0, 0, 5 * (n + 8), 2 * (n + 8)));
            [h drawInRect:CGRectMake(4 * (n + 8), 0, n, n)];   // (the Home Screen's look: what never set shows)
            for (int row = 0; row < 2; row++) for (int k = 0; k < 4; k++) {
                CGContextSaveGState(ctx.CGContext); CGContextTranslateCTM(ctx.CGContext, k * (n + 8), row * (n + 8));
                DMDesktopCornerRender(ctx.CGContext, n, rs[k], a, row ? DMDesktopTileWindow(t, rs[k], a.size.width * a.scale) : kDMDesktopWhole, NULL);
                CGContextRestoreGState(ctx.CGContext);
            }
        }];
        BOOL ok = ab && [UIImagePNGRepresentation(ab) writeToFile:@"/tmp/msb-corner-ab.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerab: from %@, painted tile %@, corners 0 / 0.2 / %.3f / 0.5, png %d", from,
               t.found ? [NSString stringWithFormat:@"%.3f %.3f %.3f %.3f corner %.3f", t.x0, t.y0, t.x1, t.y1, t.fraction] : @"none", theme, ok]);
    }
    else if ([act isEqualToString:@"cornerstrip"]) {   // cornerstrip: our corner from 0 to 0.5 by 0.05, 128 px each -> /tmp/msb-cornerstrip.png; each one's filled share
        int n = 128; unsigned char *a = calloc((size_t)n * n, 1); NSMutableString *areas = [NSMutableString string];
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.scale = 1; fmt.opaque = NO;
        UIImage *strip = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(11 * (n + 8), n) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            for (int k = 0; k <= 10; k++) { CGContextSaveGState(ctx.CGContext); CGContextTranslateCTM(ctx.CGContext, k * (n + 8), 0);
                DMDesktopCornerRender(ctx.CGContext, n, k * 0.05, nil, kDMDesktopWhole, [UIColor blackColor].CGColor); CGContextRestoreGState(ctx.CGContext); }
        }];
        for (int k = 0; k <= 50; k++) { DMDesktopCornerModel(NULL, k * 0.01, n, a); unsigned long s = 0; for (int i = 0; i < n * n; i++) s += a[i]; [areas appendFormat:@"%d:%.4f ", k, s / 255.0 / (n * n)]; }
        free(a);
        BOOL ok = [UIImagePNGRepresentation(strip) writeToFile:@"/tmp/msb-cornerstrip.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerstrip png %d, filled share by corner (percent): %@", ok, areas]);
    }
    else if ([act isEqualToString:@"cornerforce"]) { gDesktopCornerForce = arg.intValue; [self dm_appIconsRedraw]; }   // cornerforce:<0|1|2>: auto, the .app's files only, none (rounder only)
    else if ([act isEqualToString:@"cornerrefresh"]) { gDesktopCornerGen++; gFinderAppIconGen++; [self dm_themeRefreshed]; }   // cornerrefresh: as after a theme engine's refresh
    else if ([act isEqualToString:@"at"]) {   // at:<x>,<y>: what the desktop's drop test sees at that screen point
        NSArray *q = [arg componentsSeparatedByString:@","]; if (q.count != 2) return;
        CGPoint sp = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
        UIView *h = [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
        NSMutableString *chain = [NSMutableString string]; for (UIView *x = h; x && chain.length < 400; x = x.superview) [chain appendFormat:@"%@ < ", NSStringFromClass([x class])];
        CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
        DMLog([NSString stringWithFormat:@"[desktop] test at %@: local %@ in area %d, shown %d, hit %@", NSStringFromCGPoint(sp), NSStringFromCGPoint(p), CGRectContainsPoint([self dm_area], p), [self dm_shownAt:sp], chain]);
    }
    else if ([act isEqualToString:@"files"]) {   // where the Files app's icon view is
        Class iv = objc_getClass("SBIconView");
        for (UIWindow *w in DMAllWindows()) { NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *x = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:x.subviews];
                if (iv && [x isKindOfClass:iv]) { id bid = nil; @try { bid = DMCall(DMCall(x, @"icon"), @"applicationBundleID"); } @catch (NSException *e) {}
                    if ([bid isEqual:@"com.apple.DocumentsApp"]) { NSMutableString *ch = [NSMutableString string]; for (UIView *y = x.superview; y && ch.length < 500; y = y.superview) [ch appendFormat:@"%@%@ < ", NSStringFromClass([y class]), y.hidden ? @"(hidden)" : @""];
                        DMLog([NSString stringWithFormat:@"[desktop] test: Files icon view in %@: %@", NSStringFromClass([w class]), ch]); } } } }
        { id im = DMCall(DMSBManager("SBIconController"), @"iconManager"); unsigned n = 0; Method *ms = class_copyMethodList([im class], &n); NSMutableArray *hits = [NSMutableArray array];
          for (unsigned i = 0; i < n; i++) { NSString *m = NSStringFromSelector(method_getName(ms[i])); if ([m containsString:@"iconViewFor"] || [m containsString:@"IconViewFor"]) [hits addObject:m]; } free(ms);
          DMLog([NSString stringWithFormat:@"[desktop] test: icon manager %@: %@", NSStringFromClass([im class]), [hits componentsJoinedByString:@" "]]); }
        id label = nil; for (UIView *x in _list.subviews) if ([x isKindOfClass:iv]) { label = DMCall(x, @"labelView"); break; }
        DMLog([NSString stringWithFormat:@"[desktop] test: label view %@, params %@", label ? NSStringFromClass([label class]) : @"none", DMCall(label, @"imageParameters") ? NSStringFromClass([DMCall(label, @"imageParameters") class]) : @"none"]);
        for (NSString *cn in @[@"SBIconView", @"SBIconLegibilityLabelView", @"SBIconLabelImageParameters", @"SBIconLabelImageParametersBuilder"]) {   // (which methods name the label's font)
            Class c = objc_getClass(cn.UTF8String); if (!c) { DMLog([NSString stringWithFormat:@"[desktop] test: no class %@", cn]); continue; }
            unsigned n = 0; Method *ms = class_copyMethodList(c, &n); NSMutableArray *hits = [NSMutableArray array];
            for (unsigned i = 0; i < n; i++) { NSString *m = NSStringFromSelector(method_getName(ms[i])); if ([m.lowercaseString containsString:@"font"] || [m.lowercaseString containsString:@"param"] || [m.lowercaseString containsString:@"legib"]) [hits addObject:m]; }
            free(ms);
            DMLog([NSString stringWithFormat:@"[desktop] test: %@: %@", cn, [hits componentsJoinedByString:@" "]]);
        }
    }
}
#endif
@end

// ---- for Finder.h's drag ----
// A window of any engine covers the point (its title bar too): the desktop under it is not where a drop lands. -dm_shownAt: asks only the Home
// Screen's own window, so a drop onto a window whose app could not be found under the finger -- a Zetsu window, any window's title bar -- went
// to the desktop (a file moved there, iPad 2, 24 Oct 2026).
static BOOL DMDesktopCoveredAt(CGPoint sp) {
    id<UICoordinateSpace> screen = [UIScreen mainScreen].coordinateSpace;
    for (UIView *st in DMAerialStages()) {
        if (st.hidden || st.alpha < 0.1 || DMStageMinimized(st) || (![st isKindOfClass:[UIWindow class]] && !st.window)) continue;   // (a Zetsu window is a UIWindow itself)
        if (CGRectContainsPoint([st convertRect:st.bounds toCoordinateSpace:screen], sp)) return YES;
    }
    if (DMSMEngine()) { NSDictionary<NSString *, NSValue *> *f = DMSMOpenWindowFrames(); for (NSString *k in f) if (CGRectContainsPoint(f[k].CGRectValue, sp)) return YES; }
    return NO;
}
static NSString *DMDesktopFolderAt(CGPoint sp, UIView **icon) {
    if (icon) *icon = nil;
    DMDesktop *dk = gDesktop;
    if (!dk || ![dk dm_shownAt:sp]) return nil;
    if (DMDesktopCoveredAt(sp)) { DM_FEATURE_MARK("desktop-drop-not-under-windows"); return nil; }
    DMDesktopItemView *v = [dk dm_itemViewAtScreen:sp];
    if (v && v.alpha > 0.5 && [v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD]) {
        if (icon) *icon = v;
        return DMFinderOnMyIPad() ?: dk.folder;
    }
    if (v && v.alpha > 0.5 && MSBDVolIsExternalKey(v.item.name.UTF8String)) {
        if (icon) *icon = v;
        return DMDriveEjecting(v.item.path) ? @"/var/empty" : v.item.path;
    }
    if (v && v.alpha > 0.5 && v.item.dir && !v.item.locked && !v.item.package && ![v.item.name hasSuffix:@".app"]) { if (icon) *icon = v; return v.item.path; }
    return dk.folder;
}
static void DMDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) {
    if (gDesktop) [gDesktop dm_takeDrop:d at:sp into:dest ontoFolder:ontoFolderIcon];
    else DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), @"the desktop");
}

// ---- switched on and off ----
// Settings > Desktop > Show Desktop Icons (desktopIcons, on unless set; with Finder on). iPadOS 17+: the same switch, and the desktop goes up
// only once its check of the Home Screen parts it uses has passed (DMDesktopNewOSReady, in DMDesktopTick). 18+ (1.6.0, 18.5): also only where
// SpringBoard's typed keyboard focus lock is there for its rename (StatusBar.x DMFocusLock18OK).
static BOOL DMDesktopPrefOn(void) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18 && !DMFocusLock18OK()) return NO;
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopIcons"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}
// Settings > Desktop > Hide Desktop Icon Names (desktopHideNames, off unless set; 1.7.2 item 16): every icon without its name, at once.
static BOOL DMDesktopHideNamesPref(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopHideNames"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() && [(__bridge NSNumber *)v boolValue]));
    if (v) CFRelease(v);
    return on;
}
// Settings > Desktop > Icon Size (desktopIconSize, 1.7.5 item 4): points, snapped to the slider's 4 pt steps; 0 = never set (the Home Screen's size).
static double DMDesktopIconSizePref(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DESKTOP_ICON_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double size = v && CFGetTypeID(v) == CFNumberGetTypeID() ? MSBDDesktopIconSnap([(__bridge NSNumber *)v doubleValue]) : 0;
    if (v) CFRelease(v);
    return size;
}
// A theme engine's refresh (1.7.9 item 4: SnowBoard posts refreshComplete after any change of its themes, their order, a per-app choice): the
// Home Screen's shape is read again (Settings' slider starts there), and the desktop's app icons are drawn again -- with the theme's new look
// while the corner was never set; the picture before the mask with the user's own corner otherwise (the corner itself stays as the user set it).
static void DMDesktopCornerWatch(void) {
    static int token = 0;
    if (token) return;
    notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), ^(int t) {
        gDesktopCornerGen++; gFinderAppIconGen++;
        DMLog([NSString stringWithFormat:@"[desktop] an icon theme engine refreshed its pictures (%lu): the Home Screen's shape is read again, the app icons drawn again", (unsigned long)gDesktopCornerGen]);
        [gDesktop dm_themeRefreshed];
    });
}
static void DMDesktopApplyPref(void) {
    gDesktopOn = DMDesktopPrefOn();
    BOOL notes = DMStickyPref();   // (Show Sticky Notes, 1.8.8.1: hides them and their menu row; nothing is deleted)
    if (notes != gDesktopNotesOn) { gDesktopNotesOn = notes; DMLog([NSString stringWithFormat:@"[desktop] Show Sticky Notes %@", notes ? @"on" : @"off"]); [gDesktop dm_notePrefChanged]; }
    DMDriveIconStyleApply();   // (Disk Icon Style, 1.8.9.3: the desktop's disks and Finder's sidebar drawn again when it changes)
    BOOL showIPad = DMDeskIPadPrefOn(), showExt = DMDeskVolPrefOn();
    if (showIPad != gDesktopShowIPadDrive || showExt != gDesktopShowExternalDrives) {
        gDesktopShowIPadDrive = showIPad;
        gDesktopShowExternalDrives = showExt;
        [gDesktop dm_volumesChanged];
    }
    BOOL hide = DMDesktopHideNamesPref();
    double size = DMDesktopIconSizePref();
    double corner = DMDesktopCornerPref();
    DMLog([NSString stringWithFormat:@"[desktop] Show Desktop Icons %@, Hide Desktop Icon Names %@, Icon Size %@, App Icon Corner Radius %@", gDesktopOn ? @"on" : @"off", hide ? @"on" : @"off",
           size > 0 ? [NSString stringWithFormat:@"%.0f pt", size] : @"the Home Screen's", corner >= 0 ? [NSString stringWithFormat:@"%.2f of the side", corner] : @"the Home Screen's"]);
    DMDesktopCornerWatch();
    if (size != gDesktopIconSize) { gDesktopIconSize = size; [gDesktop dm_iconSizeChanged]; }
    if (corner != gDesktopAppCorner) { gDesktopAppCorner = corner; if (corner >= 0) DM_FEATURE_MARK("desktop-app-corner-set"); [gDesktop dm_appIconsRedraw]; }
    if (hide == gDesktopHideNames) return;
    gDesktopHideNames = hide;
    if (hide) DM_FEATURE_MARK("desktop-hide-names");
    [gDesktop dm_applyNames];
}
// SpringBoard's focus guides (SBHFocusGuideView: invisible strips beside the Home Screen's icon rows, there for keyboard focus) lie in front of
// the desktop and took the touch from a desktop icon they cross: a tap on that part of the icon did nothing (iPad 2, 3 Oct: a 12 pt strip down
// the left column in portrait). Over a desktop icon they let the touch through; everywhere else they answer as before.
static UIView *(*gFocusGuideHitTestOrig)(id, SEL, CGPoint, UIEvent *);
// It must never hit-test a window itself: that comes back here (-dm_shownAt: hit-tests the Home Screen's window, whose focus guides answer through
// this very method -- endless, SpringBoard crashed on a touch, iPad 2 3 Oct, 1.3 logic re-check). Only the desktop's own icon frames are asked,
// and a call made while one is already running goes straight to the original.
static UIView *DMFocusGuideHitTest(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    static BOOL inside = NO;
    DMDesktop *dk = gDesktop;
    if (!inside && dk && dk.window && !dk.window.hidden && !dk.hidden && dk.alpha > 0.01 && dk.userInteractionEnabled) {
        inside = YES;
        UIView *v = (UIView *)self;
        CGPoint sp = [v convertPoint:p toCoordinateSpace:(v.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
        BOOL over = [dk dm_itemViewAtScreen:sp] != nil || [dk dm_noteAtScreen:sp];   // (a sticky note too, 1.8.8.1)
        inside = NO;
        if (over) return nil;
    }
    return gFocusGuideHitTestOrig ? gFocusGuideHitTestOrig(self, _cmd, p, e) : nil;
}
static void DMDesktopHookFocusGuides(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBHFocusGuideView");
    Method m = c ? class_getInstanceMethod(c, @selector(hitTest:withEvent:)) : NULL;
    if (!m) return;
    // (its own method, or the one it inherits: added on the class so only focus guides change)
    if (class_addMethod(c, @selector(hitTest:withEvent:), (IMP)DMFocusGuideHitTest, method_getTypeEncoding(m))) gFocusGuideHitTestOrig = (void *)method_getImplementation(m);
    else gFocusGuideHitTestOrig = (void *)method_setImplementation(m, (IMP)DMFocusGuideHitTest);
}
// ---- iPadOS 17+ (untested versions, "Enable Anyway"; 2026-10-03) ----
// 1.3 left the desktop off on 17+ only because it had not been tried there. Every class and method it uses was checked against iPadOS 17.0.3's
// runtime headers and 17.6.1's SpringBoardHome (also 18.2's): the same shapes as on 16 -- page 1 is the leftmost SBIconListView in the root
// folder's SBIconScrollView, the list itself only acts on the icon views added to it (-didAddSubview:), the focus guides still inherit UIView's hit
// test, the names' font and legibility come from the icon view as on 16. On the iPad it is checked again, once, when the desktop is first wanted
// (SpringBoard is up by then; runtime lookups only -- nothing is messaged or made): the parts it cannot do without, and the extras that only cost
// a look (a stand-in font or colour, the focus-guide fix; the folders' picture is drawn and needs nothing of SpringBoard's). A part it needs
// missing: the desktop stays off, Settings leaves its switch out on this iPadOS build (common/DesktopCheck.h) and the diagnostics say which part
// (Report a Problem). 15/16: never asked.
typedef struct { const char *cls, *sel; BOOL meta, must; } DMDesktopNeed;
static const DMDesktopNeed kDMDesktopNeeds[] = {
    {"SBIconController", "sharedInstance", YES, YES}, {"SBIconController", "iconManager", NO, YES},
    {"SBHIconManager", "rootFolderController", NO, YES}, {"SBHIconManager", "isEditing", NO, YES},
    {"SBIconScrollView", NULL, NO, YES}, {"SBIconListView", NULL, NO, YES}, {"SBIconView", "icon", NO, YES},
    {"SBIconView", "displayedLabelFont", NO, NO}, {"SBIconView", "_labelImageParameters", NO, NO}, {"SBIconView", "_legibilitySettingsWithParameters:", NO, NO},
    {"SBIconListView", "iconImageSize", NO, NO},
    {"SBHFocusGuideView", NULL, NO, NO}, {"SBFolderScrollAccessoryView", NULL, NO, NO},
};
static int gDesktopCheck = -1;                         // (17+: 1 ready, 0 a part it needs is missing, -1 not checked yet)
static NSString *gDesktopCheckWhy, *gDesktopCheckSoft;  // (17+: the parts it needs that are missing; the extras that are missing)
static BOOL DMDesktopNewOSReady(void) {
    if (gDesktopCheck >= 0) return gDesktopCheck == 1;
    NSMutableArray *hard = [NSMutableArray array], *soft = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(kDMDesktopNeeds) / sizeof(kDMDesktopNeeds[0]); i++) {
        const DMDesktopNeed *n = &kDMDesktopNeeds[i];
        Class c = objc_getClass(n->cls);
        if (c && (!n->sel || class_respondsToSelector(n->meta ? object_getClass(c) : c, sel_registerName(n->sel)))) continue;   // (no +initialize run)
        [n->must ? hard : soft addObject:n->sel ? [NSString stringWithFormat:@"%s[%s %s]", n->meta ? "+" : "-", n->cls, n->sel] : @(n->cls)];
    }
    gDesktopCheck = hard.count ? 0 : 1;
    gDesktopCheckWhy = hard.count ? [hard componentsJoinedByString:@", "] : nil;
    gDesktopCheckSoft = soft.count ? [soft componentsJoinedByString:@", "] : nil;
    DMLog([NSString stringWithFormat:@"[desktop] iPadOS %ld: %@%@", (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion,
           hard.count ? [@"not on, missing " stringByAppendingString:gDesktopCheckWhy] : @"the Home Screen has everything the desktop needs",
           soft.count ? [@"; extras missing " stringByAppendingString:gDesktopCheckSoft] : @""]);
    // (the verdict for Settings, per iPadOS build, as the Stage Manager engine's: written once per start)
    NSMutableDictionary *v = [NSMutableDictionary dictionary];
    v[@"build"] = MSBDOSBuild() ?: @"";
    v[@"ok"] = @(gDesktopCheck == 1);
    if (gDesktopCheckWhy) v[@"reason"] = gDesktopCheckWhy;
    CFPreferencesSetValue(MSBD_DESKTOP_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return gDesktopCheck == 1;
}
// The "Finder" record of the untested-iPadOS diagnostics (common/Diag.h; 17+ with Enable Anyway): the desktop's check and where it sits, and the
// native windows' layer (Finder's windows, the text window, the desktop's menus' keyboard). At most every 10 s, written only when it changed.
// Names and numbers only: no file or folder names, no app names.
static void DMDesktopDiag(void) {
    if (!MSBDDiagEnabled()) return;
    static CFTimeInterval last = -100; if (CACurrentMediaTime() - last < 10.0) return; last = CACurrentMediaTime();
    NSMutableString *t = [NSMutableString string];
    [t appendFormat:@"desktop: check %@%@%@; finder %d switch %d folder %d\n", gDesktopCheck < 0 ? @"not run" : gDesktopCheck ? @"ok" : @"failed",
        gDesktopCheckWhy ? [@", missing " stringByAppendingString:gDesktopCheckWhy] : @"", gDesktopCheckSoft ? [@"; extras missing " stringByAppendingString:gDesktopCheckSoft] : @"",
        gFinderOn, gDesktopOn, DMFinderDesktopFolder(NO) != nil];
    if (gDesktop) [t appendFormat:@"%@; look %d folder icon %d guides %d rename lock %@\n", [gDesktop dm_diagLine], gDesktopLookRead, gDesktopFolderFrom,
        gFocusGuideHitTestOrig != NULL, gDesktopFocusLock ? NSStringFromClass([gDesktopFocusLock class]) : @"-"];
    UIWindow *l = gNativeLayer;
    [t appendFormat:@"windows: layer %@ level %.1f scene %d key %d, %lu open, active %d, focus lock %@", l ? NSStringFromClass([l class]) : @"none", l.windowLevel,
        l.windowScene != nil, l.isKeyWindow, (unsigned long)gNativeWindows.count, gNativeActive != nil, gNativeFocusLock ? NSStringFromClass([gNativeFocusLock class]) : @"-"];
    MSBDDiagWrite(@"Finder", t);
}
// Every tick (DMNativeTick): made when wanted (and its folder with it), kept on page 1, gone when switched off.
static void DMDesktopTick(void) {
    DMDesktopDiag();
    BOOL want = gFinderOn && gDesktopOn && !DMCtorSkip("desktop");
    if (want && DMNewOS() && !DMDesktopNewOSReady()) want = NO;   // (iPadOS 17+: only with every Home Screen part it needs, checked once)
    if (!want) { if (gDesktop) { [gDesktop dm_teardown]; gDesktop = nil; DMLog(@"[desktop] off: icons removed"); } return; }
    if (!gDesktop) {
        static CFTimeInterval tried; if (CACurrentMediaTime() - tried < 5.0) return; tried = CACurrentMediaTime();
        NSString *folder = DMFinderDesktopFolder(YES);
        if (!folder) return;
        gDesktop = [[DMDesktop alloc] initWithFolder:folder];
        DMDesktopHookFocusGuides();
        gFinderDesktopPlaceFor = DMDesktopPlaceFor;
        gFinderDesktopFoldersChanged = DMDesktopFoldersChanged;
        DMFinderOpsHost *ops = (DMFinderOpsHost *)DMFinderOps();
        ops.path = folder;
        __weak DMDesktop *wd = gDesktop;
        ops.madeItems = ^(NSArray<NSString *> *paths) { [wd dm_made:paths]; };
    }
    [gDesktop dm_tick];
}
// ---- the desktop right after a respring (1.3.6) ----
// The desktop was made by the 0.2 s watcher's tick (DMNativeTick), which starts 8 s after SpringBoard does (with the windows' restore): page 1's
// app icons had been on screen for seconds before the desktop's came. From the start a light look -- every 0.1 s, the windows only: no SpringBoard
// object is asked for or made -- waits for page 1's icon list in the Home Screen's window; the desktop is then made and put there at once (the
// tick's own call, DMDesktopTick), the same moment as the app icons. It stops once the desktop is there (or after 20 s: the watcher's tick goes on
// trying as before). debug /tmp/msb-desk-late: the old timing (only the moment page 1 shows is logged), to compare.
static NSTimer *gDeskEarlyTimer;
static CFTimeInterval gDeskEarlyStart = 0;
static BOOL DMDesktopPageOneOnScreen(void) {   // (an icon list laid out in the Home Screen's scroll view, in a window)
    Class sc = objc_getClass("SBIconScrollView"), lc = objc_getClass("SBIconListView");
    if (!sc || !lc) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 12 && todo.count; depth++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in todo) {
                if ([v isKindOfClass:sc]) { for (UIView *l in v.subviews) if ([l isKindOfClass:lc] && !l.hidden && l.window && !CGRectIsEmpty(l.bounds)) return YES; continue; }
                [next addObjectsFromArray:v.subviews];
            }
            todo = next;
        }
    }
    return NO;
}
static void DMDesktopEarlyStop(NSString *why) {
    [gDeskEarlyTimer invalidate];
    gDeskEarlyTimer = nil;
    DMLog([NSString stringWithFormat:@"[desktop] start-up look stopped %.2f s after it began: %@", CACurrentMediaTime() - gDeskEarlyStart, why]);
}
static void DMDesktopEarlyTick(void) {
    static BOOL pageSeen = NO, upLogged = NO;
    CFTimeInterval since = CACurrentMediaTime() - gDeskEarlyStart;
    if (gDesktop.window) {   // (kept in place -- page 1 may still be laid out again while SpringBoard starts -- until the watcher's tick takes over)
        if (!upLogged) { upLogged = YES; DMLog([NSString stringWithFormat:@"[desktop] icons up %.2f s after the start-up look began", since]); }
        if (gDMWatcherStarted || since > 20.0) { DMDesktopEarlyStop(@"the desktop is on page 1, the watcher keeps it there"); return; }
        DMDesktopTick();
        return;
    }
    if (since > 20.0) { DMDesktopEarlyStop(@"page 1 not found yet (the watcher goes on)"); return; }
    if (!gFinderOn || !gDesktopOn || DMCtorSkip("desktop")) { DMDesktopEarlyStop(@"Show Desktop Icons or Finder is off"); return; }
    if (!DMDesktopPageOneOnScreen()) return;
    BOOL late = NO;
#if DEBUG
    late = DMTestFlag("/tmp/msb-desk-late");
#endif
    if (!pageSeen) { pageSeen = YES; DMLog([NSString stringWithFormat:@"[desktop] page 1 of the Home Screen is on screen %.2f s after the start-up look began%@", since, late ? @" (debug /tmp/msb-desk-late: the desktop waits for the watcher, as before)" : @": the desktop now"]); }
    if (late) { DMDesktopEarlyStop(@"debug /tmp/msb-desk-late"); return; }
    DM_FEATURE_MARK("desktop-at-start");
    DMDesktopTick();   // (made and put on page 1 -- or tried again on the next look)
}
// From the start (MacStatusBar's %ctor, on the first main-queue turn): only while Show Desktop Icons and Finder are on.
static void DMDesktopStartEarly(void) {
    if (gDeskEarlyTimer || gDesktop || !gFinderOn || !gDesktopOn || DMCtorSkip("desktop")) return;
    gDeskEarlyStart = CACurrentMediaTime();
    gDeskEarlyTimer = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *t) { DMDesktopEarlyTick(); }];
    [[NSRunLoop mainRunLoop] addTimer:gDeskEarlyTimer forMode:NSRunLoopCommonModes];
}
static void DMDesktopKeyboardMoved(void) { [gDesktop dm_fitRenameField]; }
// The desktop types: a name is edited, or a sticky note is typed in (1.8.8.1). Asked by the window engines' keyboard gate (StatusBar.x: no app
// window takes the keys meanwhile), Stage Manager's focus hand-off (SMSpotKeyboard.h: the stage's front window is not handed them), the touch tests
// above. Kept out of line: their callers are Finder's and the engines' code, and inlined there a crash in them would turn those off.
__attribute__((noinline)) static BOOL DMDesktopTypingNow(void) { return gDesktop && [gDesktop dm_typingNow]; }
// ... and it ends now: the Mac Switcher opens or switches desktops (its layer is above the typing window: the keyboard would be under it).
__attribute__((noinline)) static void DMDesktopTypingEnd(NSString *why) { if (gDesktop) [gDesktop dm_typingEnd:why]; }
// ... and it ends as iPadOS's App Switcher comes (1.8.8.3), as the Mac Switcher's open ends it (MacSwitcher.h DMMSWOpenNow): SpringBoard's switcher
// transition event to environment mode 2 (StatusBar.x's -setToEnvironmentMode: hook, in every setup, the one that closes our menus for it: a gesture,
// the Home button's double press, Show App Switcher). The switcher's cards are drawn in its own window, and the typing window, kept just above that
// window's level (DMDesktopRenameLevel), stayed over the cards with its keyboard until Home (16.7.7: a sticky note's name being typed, Show App
// Switcher). Not while the Mac Switcher shows (its open ended the typing), nor while it is on and iPadOS's switcher was not asked for from the Apple
// menu (such an event is the Mac Switcher's gesture then, whose open ends it: DMSwitcherEnvCloseMenus's rule). On the main queue's next turn, never
// inside SpringBoard's transition. The note tick ends it too while the App Switcher shows, whichever way it came (-dm_noteTick).
__attribute__((noinline)) static void DMDesktopTypingSwitcherEvent(long long mode) {
    if (mode != 2) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!DMDesktopTypingNow() || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;
        DM_FEATURE_MARK("desktop-typing-ends-app-switcher");
        DMDesktopTypingEnd(@"the App Switcher opens");
    });
}
// ... and it ends at a layout transition SpringBoard begins (1.8.8.2, B74): Spotlight being presented, or the iPad's own display going to a
// full-screen window or app (common/StickyNotes.h MSBDStickyTypingAt has the rule and why). Neither has a touch of its own when it comes from the
// keyboard (Cmd-Space, Globe-F, a shortcut) or from a request, and neither changes the app in front, so the tick never saw them: the editor and
// the keyboard stayed over a full-screen app until Home, and Spotlight got the keys while the note stayed typed in (seen on iPadOS
// 17.5.1). Every such change begins in -[SBLayoutStateTransitionCoordinator beginTransitionForWorkspaceTransaction:] on iPadOS 15 to 18 (18.5:
// the overlay's presentation asks it before the overlay is shown; Zetsu hooks it too, seen on 15.6.1). Each read of SpringBoard's objects is checked,
// selector and type encoding: one missing or of another shape reads as nothing, and the typing goes on as in 1.8.8.1 (the tick, the touches).
static id DMDesktopTypingGet(id o, const char *name) {
    SEL s = sel_registerName(name);
    if (!o || ![o respondsToSelector:s] || ![DMSMSigOfMethod(class_getInstanceMethod(object_getClass(o), s)) isEqualToString:DMSMSigObj()]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
// The decision, out of line (the desktop's, as the other DMDesktopTyping helpers): asked only while the desktop types, after SpringBoard's own begin.
__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-typing-notransition")) return;   // (debug: as 1.8.8.1, for a before and after on the device)
#endif
    id req = DMDesktopTypingGet(tx, "transitionRequest");
    // (Spotlight being presented: the overlay presentation's transaction, its overlay Spotlight's; the dismissal is another class and ends nothing)
    Class present = objc_getClass("SBTransientOverlayPresentWorkspaceTransaction"), spotlight = objc_getClass("SBSpotlightTransientOverlayViewController");
    BOOL spot = NO;
    if (present && spotlight && [tx isKindOfClass:present])
        spot = [DMDesktopTypingGet(DMDesktopTypingGet(DMDesktopTypingGet(req, "transientOverlayContext"), "transientOverlay"), "viewController") isKindOfClass:spotlight];
    // (where the request takes its display: SpringBoard's mode there, and with our Stage Manager engine whether its stage holds a full-screen window)
    id state = DMDesktopTypingGet(DMDesktopTypingGet(req, "applicationContext"), "layoutState");
    SEL em = sel_registerName("unlockedEnvironmentMode");
    BOOL read = state && [state respondsToSelector:em] && [DMSMSigOfMethod(class_getInstanceMethod(object_getClass(state), em)) isEqualToString:DMSMSigTime()];
    long long mode = read ? ((long long (*)(id, SEL))objc_msgSend)(state, em) : 0;
    // (the iPad's own display: the request names none, or the iPad's own cannot be read; iPadOS 15 has no other display's transitions)
    id where = DMDesktopTypingGet(req, "displayIdentity"), mine = where ? DMSMIdentityOfScreen([UIScreen mainScreen]) : nil;
    BOOL onIPad = !where || !mine || [where isEqual:mine];
    BOOL sm = DMSMEngine(), full = NO;
    if (read && mode == 3 && onIPad && sm) {
        NSDictionary *map = DMSMStageItemsMap(DMDesktopTypingGet(state, "appLayout"));
        for (id it in map) if (DMSMAttrsFullScreen(map[it])) { full = YES; break; }
    }
    MSBDStickyTypingEnd end = MSBDStickyTypingAt(spot, read, onIPad, mode, sm, full);
    DMLog([NSString stringWithFormat:@"[desktop] a layout transition begins while the desktop types (%@): Spotlight %d, mode %@, the iPad's %d, Stage Manager %d, a full-screen window %d: %@",
           tx ? NSStringFromClass([tx class]) : @"no transaction", spot, read ? [NSString stringWithFormat:@"%lld", mode] : @"not read", onIPad, sm, full, end ? MSBDStickyTypingWhy(end) : @"the typing goes on"]);
    if (end == MSBDStickyTypingGoesOn) return;
    DM_FEATURE_MARK("desktop-typing-ends-at-transition");
    DMDesktopTypingEnd(MSBDStickyTypingWhy(end));
}
// The pass-through: SpringBoard's own begin first, then the decision, only while the desktop types. Transparent for the crash guard
// (tools/crashmap-rules.txt): once in, it is on every layout transition's stack, and a crash in SpringBoard's or another tweak's code under it
// (Zetsu posts from its own hook of this method) is not the desktop's.
static void (*o_DMDesktopTypingPass)(id, SEL, id);
static void DMDesktopTypingPass(id self, SEL _cmd, id tx) {
    o_DMDesktopTypingPass(self, _cmd, tx);
    if (DMDesktopTypingNow()) DMDesktopTypingAtTransition(tx);
}
// Put in with the first typing (DMDesktopFocus taking the lock, for a note or a name): nobody who never types gets the hook. Once, kept.
static void DMDesktopTypingWatch(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBLayoutStateTransitionCoordinator");
    SEL s = sel_registerName("beginTransitionForWorkspaceTransaction:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) {
        DMLog([NSString stringWithFormat:@"[desktop] SpringBoard's layout transitions begin with %s here: the typing ends by the touches and the tick only (not for Spotlight or full screen with no touch)", m ? method_getTypeEncoding(m) : "no such method"]);
        return;
    }
    MSHookMessageEx(c, s, (IMP)DMDesktopTypingPass, (IMP *)&o_DMDesktopTypingPass);
    DM_FEATURE_MARK("desktop-typing-transition-watch");
    DMLog(o_DMDesktopTypingPass ? @"[desktop] the typing ends when Spotlight opens or the iPad's display goes full screen: SpringBoard's layout transitions are watched"
                                : @"[desktop] the layout transition hook did not go in: the typing ends by the touches and the tick only");
}
static void DMDesktopAXOpen(DMDesktopItemView *v) { DMDesktop *d = (DMDesktop *)v.superview; if ([d isKindOfClass:[DMDesktop class]]) [d dm_axOpen:v]; }
static void DMDesktopFoldersChanged(NSSet<NSString *> *folders) { [gDesktop dm_foldersChanged:folders]; }   // (Finder.h DMFinderRefreshFolders)
static NSString *DMDesktopPlaceFor(NSString *path) { return [gDesktop dm_placeStringFor:path]; }   // (Finder.h gFinderDesktopPlaceFor)
#include "DesktopNotes.h"   // (Sticky Notes on the desktop, 1.8.8.1: the -dm_note... methods, their views and store)
