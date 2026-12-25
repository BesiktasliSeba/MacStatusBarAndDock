// DisplayDesk.h -- the display a desktop of ours stands on: what our desktop there (MSBDDesktopDisplay.h: icons, sticky notes) and our own windows
// there (MSBDNativeWindowDisplay.h: Finder, TextEdit, Activity Monitor) ask of it. Two displays answer, never both at once:
//  - iPadOS 15 with the Aerial engine: the desktop of statusbar/Ext15Desktop.m, one window with a cursor of its own (Ext15OwnWindows.h);
//  - iPadOS 16 to 18 with the Stage Manager or the Zetsu engine: SpringBoard's own window scene on the display, with real touches (SceneDesktop.h).
// gMSBDDeskOn is the one that is up, NULL without a display: every site in the other files asks it first (DM_DISPDESK, a plain load).
#pragma once
#import <UIKit/UIKit.h>
#include "../common/CrossPartAPI.h"
typedef struct {
    BOOL (*asked)(void);                     // a window of ours was asked for there: a click there is a moment old
    BOOL (*isView)(UIView *v);               // is this view shown on that display
    CGFloat (*scale)(void);                  // pixels to draw for one point of ours, where UIKit does not know it (1: UIKit does)
    CGRect (*area)(void);                    // the free area: under its bar, above its Dock (a holder's points, as every rect and point here but dragOver's)
    UIView *(*holder)(void);                 // a new place for one window of ours, in front; nil: none now
    void (*holderGone)(UIView *holder);
    void (*front)(UIView *holder);           // that window is the display's active one
    BOOL (*here)(UIView *holder);            // it is on the desktop that is shown
    void (*keys)(BOOL take);                 // SpringBoard has the hardware keyboard, for our windows and the desktop there
    BOOL (*take)(NSString *why);             // the desktop there is used without a click: it is the active thing with the keyboard, as after one. NO: not now
    id (*keyLock)(NSString *why, NSString **how);   // SpringBoard's focus lock for that (MSBDFocusUnlock gives it back); none given: one on the desktop's own scene
    CGRect (*dockRect)(void);                // the Finder icon of that display's Dock; null: no Dock to fly to
    UIView *(*dragHolder)(void);             // where what a drag carries rides
    int (*dragOver)(CGPoint screenPoint, UIView *__autoreleasing *hit);   // 1 a window of ours (*hit), 2 the bare desktop, 0 anything else
    BOOL (*hideIcons)(void);                 // View > Hide Desktop Icons on that display's bar. NO: the iPad's switch, for every desktop
    BOOL uikitScrolls;                       // the wheel and two fingers reach a list there as scroll events of UIKit's (its pan has to stay on)
} MSBDDeskDisplay;
MSBD_INTERNAL extern const MSBDDeskDisplay *gMSBDDeskOn;
#define MSBD_DISPDESK_PIECE "displayDesktop"   // (the crash guard's piece, tools/crashmap-rules.txt: off, no display has a desktop of ours)
MSBD_INTERNAL int MSBDCoreDeskCrashSkipped(const char *name);   // (common/CrashStep.h MSBDCrashSkipped: one list read per process, kept in StatusBar.x)
#define DM_DISPDESK (gMSBDDeskOn != NULL)
static inline BOOL MSBDDeskAsked(void) { return gMSBDDeskOn && gMSBDDeskOn->asked(); }
static inline BOOL MSBDDeskIsView(UIView *v) { return gMSBDDeskOn && gMSBDDeskOn->isView(v); }
static inline CGFloat MSBDDeskScale(void) { return gMSBDDeskOn ? gMSBDDeskOn->scale() : 1; }
static inline CGRect MSBDDeskArea(void) { return gMSBDDeskOn ? gMSBDDeskOn->area() : CGRectZero; }
static inline UIView *MSBDDeskHolder(void) { return gMSBDDeskOn ? gMSBDDeskOn->holder() : nil; }
static inline void MSBDDeskHolderGone(UIView *holder) { if (gMSBDDeskOn) gMSBDDeskOn->holderGone(holder); else [holder removeFromSuperview]; }
static inline void MSBDDeskFront(UIView *holder) { if (gMSBDDeskOn) gMSBDDeskOn->front(holder); }
static inline BOOL MSBDDeskHere(UIView *holder) { return gMSBDDeskOn && gMSBDDeskOn->here(holder); }
static inline void MSBDDeskKeys(BOOL take) { if (gMSBDDeskOn) gMSBDDeskOn->keys(take); }
static inline BOOL MSBDDeskTake(NSString *why) { return gMSBDDeskOn && gMSBDDeskOn->take(why); }
static inline BOOL MSBDDeskKeyLocks(void) { return gMSBDDeskOn && gMSBDDeskOn->keyLock; }
static inline id MSBDDeskKeyLock(NSString *why, NSString **how) { return MSBDDeskKeyLocks() ? gMSBDDeskOn->keyLock(why, how) : nil; }
static inline CGRect MSBDDeskDockRect(void) { return gMSBDDeskOn ? gMSBDDeskOn->dockRect() : CGRectNull; }
static inline UIView *MSBDDeskDragHolder(void) { return gMSBDDeskOn ? gMSBDDeskOn->dragHolder() : nil; }
static inline int MSBDDeskDragOver(CGPoint screenPoint, UIView *__autoreleasing *hit) { if (hit) *hit = nil; return gMSBDDeskOn ? gMSBDDeskOn->dragOver(screenPoint, hit) : 0; }
static inline BOOL MSBDDeskHideIcons(void) { return gMSBDDeskOn && gMSBDDeskOn->hideIcons(); }
// A key event of the hardware keyboard on its way through SpringBoard (either display's key hook), offered to our windows there (windows YES) or to
// its desktop. *askedAt is the display's "a click is a moment old": a window that key opens -- Quick Look, a folder -- opens there. YES: it was theirs.
MSBD_INTERNAL BOOL MSBDDisplayKeyEvent(id event, BOOL windows, CFTimeInterval *askedAt);
// (SceneDesktop.h, called by the other files on iPadOS 16 to 18; each returns at once without such a display)
MSBD_INTERNAL void MSBDSceneDeskEvent(UIEvent *event);                          // every touch event of SpringBoard's
MSBD_INTERNAL BOOL MSBDSceneDeskPressKey(UIPress *press);                       // a key press that reached SpringBoard. YES: ours
MSBD_INTERNAL BOOL MSBDSceneDeskPressTyped(UIPress *press);                     // ... it is being typed by iPadOS into a field of ours there: nobody else's
MSBD_INTERNAL BOOL MSBDSceneDeskUnderStage(UIWindow *switcher, UIView *hit);     // a touch on the empty stage there is for a window or the desktop of ours under it
MSBD_INTERNAL BOOL MSBDSceneDeskChromeTouch(UITouch *touch);                    // on an external display's bar, Dock or a menu of ours (our desktop there or not): it makes nothing active
MSBD_INTERNAL UIWindow *MSBDSceneDeskScrollLayer(UIWindow *named);              // the layer of ours on the display that window is on, nil: none
MSBD_INTERNAL BOOL MSBDSceneDeskScrollAt(CGPoint layerPoint);                   // a window of ours is under the pointer there
MSBD_INTERNAL void MSBDSceneDeskTick(void);
MSBD_INTERNAL void MSBDSceneDeskSync(NSString *why);                            // a display came or went
MSBD_INTERNAL void MSBDSceneDeskSoon(NSString *why);                            // a setting changed
MSBD_INTERNAL BOOL MSBDSceneDeskBarOurs(UIScreen *screen);                      // the desktop or a window of ours is that display's active thing (nil: any display's)
#if DEBUG
MSBD_INTERNAL void MSBDSceneDeskDebug(void);
#endif
// (what it asks: MSBDNativeWindowFinder.m)
MSBD_INTERNAL CGRect MSBDNativeFinderDockIcon(UIScreen *screen);                // the Finder icon in that screen's Dock, in the screen's points; null: none
