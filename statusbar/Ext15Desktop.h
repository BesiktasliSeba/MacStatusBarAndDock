// Ext15Desktop.h -- the Mac desktop on an external display for iPadOS 15 (statusbar/Ext15Desktop.m): what the other units of this library call
// there, and what that file calls back here. Settings > Displays > Use As > Extended Display (extendDisplay15), experimental, OFF by
// default; iPadOS 15 with the Aerial or Zetsu window engine only. Every call site is `if (DM_EXT15 && ...)` inside #if MSBD_EXT15: gMSBExt15Armed is NO
// until the switch is on with one of those active (XExt15Arm), so with the switch off, with another engine, and on iPadOS 16-18, where it is
// never set, no site calls into that file. The test triggers (MSBExt15Command, ext15_<cmd>) are debug builds only.
#pragma once
#import <UIKit/UIKit.h>
#include "../common/CrossPartAPI.h"
#ifndef MSBD_EXT15
#define MSBD_EXT15 0
#endif
#if MSBD_EXT15
#include "DisplayDesk.h"   // (the display a desktop of ours stands on: this one, or SpringBoard's own scene on iPadOS 16 to 18)
MSBD_INTERNAL extern BOOL gMSBExt15Armed;
#define DM_EXT15 gMSBExt15Armed
MSBD_INTERNAL void MSBExt15Init(void (^log)(NSString *));
MSBD_INTERNAL BOOL MSBExt15IsTVView(UIView *v);
MSBD_INTERNAL BOOL MSBExt15DesktopUp(void);
MSBD_INTERNAL void MSBExt15AfterTVMenuOpen(NSString *bundle);
MSBD_INTERNAL BOOL MSBExt15TVMenuChosen(void);   // (within 1.5 s of a click on a row of a menu there)
MSBD_INTERNAL void MSBExt15TVMenuChoose(void);
MSBD_INTERNAL BOOL MSBExt15PointerPushedTop(UIGestureRecognizer *gr);
MSBD_INTERNAL BOOL MSBExt15PointerOnTV(void);
MSBD_INTERNAL void MSBExt15CmdTabShown(UIViewController *strip);   // iPadOS's Command-Tab strip has come up: on the display with the pointer
MSBD_INTERNAL BOOL MSBExt15BundleOnTV(NSString *bundle);
MSBD_INTERNAL id MSBExt15TVSceneSettings(id scene, id settings);
MSBD_INTERNAL BOOL MSBExt15Updating(void);              // an update of a scene by the desktop itself is under way: its size and display stay as it gives them
MSBD_INTERNAL id MSBExt15TVActiveApp(void);
MSBD_INTERNAL id MSBExt15MenuApp(void);
MSBD_INTERNAL BOOL MSBExt15ScrollEvent(UIEvent *event);
MSBD_INTERNAL BOOL MSBExt15LightAction(NSInteger which);
MSBD_INTERNAL BOOL MSBExt15TVActiveIsFullScreen(void);
MSBD_INTERNAL void MSBExt15TVWindowAction(NSString *what);
MSBD_INTERNAL NSString *MSBExt15TVLayoutNow(void);                    // the layout of the active window there (its row is ticked), or nil
MSBD_INTERNAL NSUInteger MSBExt15TVShownWindows(BOOL *overFullScreen);
MSBD_INTERNAL BOOL MSBExt15DisplayExtended(void);
MSBD_INTERNAL BOOL MSBExt15FullScreenPref(void);
MSBD_INTERNAL void MSBExt15SetPref(NSString *key, BOOL on);
MSBD_INTERNAL NSString *MSBExt15TVActiveBundle(void);
MSBD_INTERNAL void MSBExt15MoveToIPad(NSString *bundle);
MSBD_INTERNAL void MSBExt15MoveToTV(NSString *bundle);
MSBD_INTERNAL BOOL MSBExt15KeyPlace(NSArray<NSString *> *slots, BOOL back, NSString *why);   // the window keys, for a TV window with the keyboard (NO: none has it)
MSBD_INTERNAL BOOL MSBExt15KeyHide(void);                                                    // Command-H, the same
MSBD_INTERNAL void MSBExt15BannerWillPresent(BOOL notification);
MSBD_INTERNAL CGRect MSBExt15BannerContainer(CGRect cb);
MSBD_INTERNAL BOOL MSBExt15SurfaceOnTV(NSString *bundle);
MSBD_INTERNAL BOOL MSBExt15HasTVWindow(NSString *bundle);   // a window of the app is on the TV desktop (not an app's own TV scene): MSBExt15SurfaceOnTV brings it forward
MSBD_INTERNAL int MSBExt15OpenRoute(NSString *bundle, NSString *origin, BOOL hasWindow, BOOL windowable);
MSBD_INTERNAL void MSBExt15OpenOnTV(NSString *bundle, NSString *origin, int route);
MSBD_INTERNAL id MSBExt15TVSceneOf(NSString *bundle);
MSBD_INTERNAL BOOL MSBExt15InSightOnTV(NSString *bundle);
MSBD_INTERNAL BOOL MSBExt15Res1080(void);
MSBD_INTERNAL void MSBExt15SetRes1080(BOOL on);
MSBD_INTERNAL int MSBExt15DesktopPoints(CGSize *px);        // the desktop's width in points (0: none is up), its display's size in pixels
MSBD_INTERNAL void MSBExt15SetDesktopPoints(int points);    // Larger Text ... More Space for the display that is connected
MSBD_INTERNAL CGRect MSBExt15MenuWindowBounds(CGSize tv, CGFloat *scale);
MSBD_INTERNAL CGAffineTransform MSBExt15Turned(CGFloat k);        // the transform of a window over the whole display there: its scale and the display's rotation
MSBD_INTERNAL void MSBExt15Sharpen(UIView *top);            // the text of a view in the menu bar or a menu there, drawn at the desktop's own scale
MSBD_INTERNAL CGFloat MSBExt15GridScale(void);              // the display's pixels for one point there
MSBD_INTERNAL void MSBExt15SpreadIcons(UIView *icons, CGFloat gap, BOOL rtl);   // iPadOS's own status icons in the bar there, at least that far apart
MSBD_INTERNAL void MSBExt15TimeOnPixels(UIView *time);     // the time in the bar there, on whole pixels
MSBD_INTERNAL CGFloat MSBExt15BarTop(CGFloat top);          // a place in the bar there, on the display's nearest whole pixel
#define MSBD_BAR_TOP(bar, y) (DM_EXT15 && MSBExt15IsTVView(bar) ? MSBExt15BarTop(y) : round(y))   // an icon's top in either bar (the iPad's: whole points)
MSBD_INTERNAL void MSBExt15CloseOnTV(NSString *bundle);
MSBD_INTERNAL void MSBExt15ShowControlCenter(void);
MSBD_INTERNAL NSString *MSBExt15KeyApp(void);   // the app of the TV window the hardware keyboard is with now, or nil
// -- the pointer, clicks and typing
// -- the windows
// -- the Dock, the menu bar and the overview
MSBD_INTERNAL BOOL MSBExt15MacSwitcherAsked(NSString *why);   // the Mac Switcher asked for: YES = the pointer is on the display, its own overview opens or closes (not the iPad's view)
MSBD_INTERNAL BOOL MSBExt15DeskArrows(void);                       // Control-Left / Control-Right are the display's desktops now: the pointer is there and it has two or more
MSBD_INTERNAL void MSBExt15DeskStep(NSInteger side, NSString *why);   // the desktop on the left (-1) or right (1) there
MSBD_INTERNAL BOOL MSBExt15DeskSwipe(int phase, CGPoint tr);       // the trackpad's swipe there: 0 began, 1 moved, 2 lifted. YES: its desktops follow it, the iPad does nothing
// -- our own windows and the desktop's icons
MSBD_INTERNAL void MSBExt15OwnWindowShown(NSString *appName);   // (-[DMNativeWindow show]: opened from a menu on the TV, the TV says that it opens on the iPad)
// (the desktop's icons and sticky notes there, statusbar/MSBDDesktopDisplay.h: asked by Ext15OwnWindows.h; points in the holder's own points)
MSBD_INTERNAL void MSBDDisplayDesktopUp(UIView *host, NSString *display, CGRect area);
MSBD_INTERNAL void MSBDDisplayDesktopDown(NSString *why);
MSBD_INTERNAL void MSBDDisplayDesktopRest(void);
MSBD_INTERNAL int MSBDDisplayDesktopHit(CGPoint p);
MSBD_INTERNAL BOOL MSBDDisplayDesktopTyping(void);
MSBD_INTERNAL UIView<UITextInput> *MSBDDisplayDesktopField(void);   // the name or the note that has the typing there, nil: none
MSBD_INTERNAL BOOL MSBDDisplayDesktopClick(CGPoint p, long mods, BOOL onDesktop);
MSBD_INTERNAL BOOL MSBDDisplayDesktopMenu(CGPoint p);
MSBD_INTERNAL BOOL MSBDDisplayDesktopPress(CGPoint p, long mods);
MSBD_INTERNAL void MSBDDisplayDesktopDrag(CGPoint p);
MSBD_INTERNAL void MSBDDisplayDesktopRelease(CGPoint p);
MSBD_INTERNAL void MSBDDisplayDesktopDragCancel(void);   // (the press was cut off, not let go)
MSBD_INTERNAL BOOL MSBDDisplayDesktopKey(long code, long mods, BOOL down, NSString *typed);
// (a key that came from the display's key hook, for the -dm_handleKey: of our windows and of the desktop: what they read of a UIKey)
@interface DMDisplayKey : NSObject
@property (nonatomic) long keyCode;
@property (nonatomic) long modifierFlags;
@property (nonatomic, copy) NSString *characters, *charactersIgnoringModifiers;
@end
// (our own windows there, statusbar/MSBDNativeWindowDisplay.h: asked by Ext15OwnWindows.h)
MSBD_INTERNAL BOOL MSBDDisplayWinAt(UIView *hit);
MSBD_INTERNAL void MSBDDisplayWinPressed(UIView *hit);
MSBD_INTERNAL BOOL MSBDDisplayWinAny(void);
MSBD_INTERNAL void MSBDDisplayWinMenu(UIView *hit, CGPoint windowPoint);
MSBD_INTERNAL NSString *MSBDDisplayWinActiveName(void);   // (the name an external display's bar shows in place of Finder, nil for none)
MSBD_INTERNAL BOOL MSBDDisplayDesktopViewTitle(void);   // (an external display has a place for its desktop: a View title on its bar)
MSBD_INTERNAL BOOL MSBDDisplayWinTakeItems(NSArray *items, CGPoint screenPoint, BOOL option);   // (icons of the display's desktop let go over a Finder window there)
MSBD_INTERNAL void MSBDDisplayDropOntoFolder(NSArray *items, NSString *folder, BOOL option);   // (... and onto a folder's icon on that desktop)
MSBD_INTERNAL NSString *MSBDDisplayDesktopFolderAt(CGPoint screenPoint, BOOL *ontoIcon);          // (the folder a drop on the display's desktop goes into)
MSBD_INTERNAL BOOL MSBDDisplayDesktopTakeDrop(id drag, CGPoint screenPoint);                      // (a Finder drag let go on the display's desktop)
MSBD_INTERNAL UIView *MSBExt15OwnWindowDragHolder(void);
MSBD_INTERNAL int MSBExt15OwnWindowDragOver(CGPoint screenPoint, UIView *__autoreleasing *hit);
MSBD_INTERNAL void MSBDDisplayWinStepBack(NSString *why);
// (the display's desktops and its overview: a window by its holder; NO: none is to be seen in it. frame: in the holder's points)
MSBD_INTERNAL BOOL MSBDDisplayWinIn(UIView *holder, CGRect *frame, NSString *__autoreleasing *title);
MSBD_INTERNAL UIView *MSBDDisplayWinActiveHolder(void);
MSBD_INTERNAL void MSBDDisplayWinActivate(UIView *holder);
@class DMNativeWindow;
MSBD_INTERNAL DMNativeWindow *MSBDDisplayWinActiveNow(void);
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDDisplayWinList(void);
MSBD_INTERNAL BOOL MSBDDisplayWinPlace(DMNativeWindow *w, NSString *name);   // (a layout of the Window menu for a window there; NO: it is the iPad's)
MSBD_INTERNAL int MSBDDisplayWinScopeIn(DMNativeWindow *w);   // (from here to its Out the desktop asked for, DMNativeDesktop, is the one that window stands on; 0: the iPad's)
MSBD_INTERNAL void MSBDDisplayWinScopeOut(int *entered);
MSBD_INTERNAL void MSBDDisplayWinsToIPad(NSString *why);
MSBD_INTERNAL void MSBDDisplayWinsArea(void);
MSBD_INTERNAL BOOL MSBDDisplayWinKey(long code, long mods, BOOL down, NSString *typed, NSString *plain);
MSBD_INTERNAL UIView<UITextInput> *MSBDDisplayWinField(void);   // the field or text in the active window there that has the typing, nil: none
// (and what those windows ask of the display's desktop: rects in a holder's own points)
MSBD_INTERNAL BOOL MSBExt15AskedOnTV(void);
MSBD_INTERNAL UIView *MSBExt15OwnWindowHolder(void);
MSBD_INTERNAL void MSBExt15OwnWindowHolderGone(UIView *holder);
MSBD_INTERNAL void MSBExt15OwnWindowFront(UIView *holder);
MSBD_INTERNAL BOOL MSBExt15OwnWindowHere(UIView *holder);   // (it is on the desktop that is shown)
MSBD_INTERNAL void MSBExt15OwnWindowKeys(BOOL take);
MSBD_INTERNAL CGRect MSBExt15OwnWindowArea(void);
MSBD_INTERNAL CGRect MSBExt15OwnWindowDockRect(void);
#if DEBUG
MSBD_INTERNAL void MSBDDisplayWinDebug(BOOL close);   // (desk_display:windows, desk_display:closewins)
#endif
#if DEBUG
MSBD_INTERNAL void MSBExt15Command(NSString *cmd, void (^log)(NSString *));
#endif
// (what Ext15Desktop.m calls back)
MSBD_INTERNAL void MSBExt15BannerHover(UIView *under);                        // MSBDControlCenterToday.x
MSBD_INTERNAL CGRect MSBDWin_DMWindowSlotInArea(NSString *name, CGRect u, CGSize screen);   // MSBDWindowCore.x: the iPad's own window layouts, in any desktop
MSBD_INTERNAL CGFloat MSBExt15BarHeight(void);                                // MSBDMenuBar.x
MSBD_INTERNAL BOOL MSBExt15BarHasBackground(void);                            // MSBDBarLook.x
MSBD_INTERNAL int MSBExt15EngineState(void);                                  // MSBDWindowCore.x
MSBD_INTERNAL void MSBExt15Arrange(const CGRect *from, CGRect *to, NSUInteger n, CGRect area, CGFloat titleH);   // MSBDMacSwitcher.m
// (the same file: the strip of desktops for a display of b points, `now` the one shown; fill draws desktop i into a view of that size. rects, plus: the
//  tiles' places in the strip. Its views by tag: tile, name and remove button of desktop i, and "+")
enum { kMSBDStripTile = 100, kMSBDStripName = 200, kMSBDStripRemove = 300, kMSBDStripPlus = 400 };
MSBD_INTERNAL UIView *MSBExt15DeskStrip(CGRect b, NSUInteger count, NSUInteger now, void (^fill)(NSUInteger i, UIView *desk), NSMutableArray<NSValue *> *rects, CGRect *plus);
MSBD_INTERNAL UIView *MSBExt15Portal(UIView *source);                         // a live copy of a view of ours, let go with the second one
MSBD_INTERNAL void MSBExt15PortalLetGo(UIView *portal);
MSBD_INTERNAL BOOL MSBExt15SettingsOnOtherDisplay(id settings);               // MSBDWindowState.x
MSBD_INTERNAL CGRect MSBExt15OpeningFrame(NSString *bundle, CGRect area, CGSize screen);   // (where a window opens there; null: nothing chosen)
MSBD_INTERNAL CGRect MSBExt15SnapFrame(NSString *who, CGRect window, unsigned how, const CGRect *others, int n, CGRect area);   // (how: WindowSnap.h's sides, 15 a move)
MSBD_INTERNAL BOOL MSBExt15NeedsFullScreen(NSString *bundle);                 // StatusBar.x
MSBD_INTERNAL void MSBExt15ForceQuitBundle(NSString *bundle);                 // MSBDForceQuit.x
MSBD_INTERNAL int MSBExt15QuitLeaving(NSString *bundle);                      // (its window goes first, then the quit: an open meanwhile waits; the process that is quit)
MSBD_INTERNAL void MSBExt15QuitGoesOn(NSString *bundle, int asked);
MSBD_INTERNAL void MSBExt15CloseMenus(void);                                  // MSBDMenuWindow.x
MSBD_INTERNAL BOOL MSBExt15MenuOpen(void);
MSBD_INTERNAL void MSBExt15MenuHover(UIWindow *from, CGPoint p);
MSBD_INTERNAL BOOL MSBExt15MenuAbove(UIView *icon, NSArray *rows);            // a menu over an icon of the Dock: {title, on, tick, act}, NSNull a line
MSBD_INTERNAL void MSBExt15OpenWindowed(NSString *bundle);                    // MSBDAppMenusHost.x
MSBD_INTERNAL void MSBExt15StageMinimize(NSString *bundle, BOOL minimize);    // MSBDLegacyEngines.x
MSBD_INTERNAL BOOL MSBExt15HasIPadWindow(NSString *bundle);
MSBD_INTERNAL void MSBExt15MinimizeAnimate(UIView *box, CGRect icon, void (^done)(BOOL));   // (the engines' own flight, to a Dock place there)
MSBD_INTERNAL void MSBExt15RestoreAnimate(UIView *box, CGRect icon);
MSBD_INTERNAL void MSBExt15IPadHome(NSString *front);                         // MSBDAppMenusHost.x
MSBD_INTERNAL BOOL MSBExt15UserAction(id request, id options, id origin, id result);   // MSBDWindowCore.x
MSBD_INTERNAL UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff);   // MSBDWindowChrome.x
MSBD_INTERNAL void MSBExt15LightsFollow(UIView *lights, BOOL (^active)(void));   // grey while active() says no
MSBD_INTERNAL void MSBExt15LightsRefresh(void);
MSBD_INTERNAL void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p);
MSBD_INTERNAL NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p);
MSBD_INTERNAL BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down);
#else
#define MSBD_BAR_TOP(bar, y) round(y)
#endif
