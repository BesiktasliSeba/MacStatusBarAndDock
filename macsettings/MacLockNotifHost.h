// MacLockNotifHost.h -- Group Notifications by App: where the strip lives, one host per iPadOS (F50R, 1.8.9.6; internal to MacLockScreen.dylib).
// The model, the strip, the fail-open rule and 69's secondary click are the same on every iPadOS (MacLockScreen.x, common/MacLockNotif*.h); only
// the place iPadOS gives the strip differs, so that place is a host, picked once per SpringBoard life from the iPadOS version
// (common/MacLockNotifHostKind.h MLNotifHostKindForOS):
//   15-17  MacLockNotifHostStack.x: an arranged subview of CSNotificationAdjunctListViewController's stack view, under the clock (1.8.9.5's host,
//          moved here unchanged: proven on iPadOS 15.6.1, 16.7.7 and 17.5.1);
//   18     MacLockNotifHost18.m: a subview of the notification list's own view (the list column), at the line iPadOS starts the list on, under
//          the clock; iPadOS's list starts the strip's height lower while it shows (1.8.9.7, seen on a running iPadOS 18.5: that view is in the
//          Cover Sheet's window whatever the list holds; iPadOS 18.5 shows the adjunct list's items in the list, so that stack view never is).
// Exactly one host is installed per SpringBoard life, after the shared group (%init(MLGroupNotifs) first: the host's code calls into its state).
#pragma once
#import <UIKit/UIKit.h>
#include "../common/HookTypes.h"

#define MLNOTIF_HIDDEN __attribute__((visibility("hidden")))

typedef struct {
    const char *name;                           // "stack" / "18" (the debug dump, the log)
    BOOL listItem;                              // the strip is an item of iPadOS's list, which takes an item's view out of the window while
                                                // it is scrolled out of sight: alive then says it is in a live window (reachable). No host is
                                                // one now (1.8.9.6's iPadOS 18 host was: its item never got a window on 18.5)
    BOOL (*available)(void);                    // the classes and methods it uses, with the types it calls them with, are on this iPadOS
    void (*install)(void);                      // its own hooks, if any (once per SpringBoard life)
    BOOL (*mount)(UIView *strip);               // the strip put in its place (or kept there); YES when it is there
    void (*unmount)(UIView *strip);             // the strip out of its place
    BOOL (*mounted)(UIView *strip);             // the strip is in its place now (no side effect)
    void (*relayout)(UIView *strip);            // after the strip was shown, hidden or changed: the host lays it out again
    BOOL (*alive)(UIView *strip);               // the place holds the strip in a live window on the main screen, laid out, usable
    UIView *(*coexistRoot)(void);               // where another tweak's layers are looked for (the coexistence walk, depth 2)
    UIViewController *(*presenter)(void);       // the controller the options sheet is presented from (nil: the Cover Sheet's)
    NSString *(*debugLine)(void);               // the debug dump's host facts (NULL in a release build)
} MLNotifHost;

// The host for this iPadOS major version (NULL: none, the part is unavailable here).
MLNOTIF_HIDDEN const MLNotifHost *MLNotifHostForOS(int major);
MLNOTIF_HIDDEN const MLNotifHost *MLNotifHostStack(void);
MLNOTIF_HIDDEN const MLNotifHost *MLNotifHost18(void);

// ---- the shared state the hosts read and the calls they make (MacLockScreen.x) ----
MLNOTIF_HIDDEN BOOL MLNotifHostFeatureEnabled(void);            // the part is on, installed and not standing down
MLNOTIF_HIDDEN BOOL MLNotifHostFaultInjected(void);             // DEBUG test fault (/tmp/msb-notif-strip-fail); NO in a release build
MLNOTIF_HIDDEN BOOL MLNotifHostHasGroups(void);                 // the model holds at least one notification
MLNOTIF_HIDDEN UIView *MLNotifHostCurrentStrip(void);           // the strip, nil before the first mount
MLNOTIF_HIDDEN BOOL MLNotifHostInOwnSync(void);                 // our own insert / remove calls are running (their callbacks pass straight on)
MLNOTIF_HIDDEN BOOL MLNotifHostFaceUp(void);                    // the Cover Sheet shows our face now
MLNOTIF_HIDDEN void MLNotifHostNoteAdjunctVC(UIViewController *vc);
MLNOTIF_HIDDEN void MLNotifHostNoteCombinedVC(UIViewController *vc);
MLNOTIF_HIDDEN UIViewController *MLNotifHostAdjunctVC(void);    // found by discovery, or noted by the 15-17 host's hooks
MLNOTIF_HIDDEN UIViewController *MLNotifHostStructuredVC(void); // the notification list's controller
MLNOTIF_HIDDEN UIViewController *MLNotifHostCombinedVC(void);   // the Cover Sheet's combined list controller
MLNOTIF_HIDDEN CGFloat MLNotifHostStripHeight(void);            // the strip's height (common/MacLockNotifModel.h MLS_NOTIF_STRIP_H)
MLNOTIF_HIDDEN CGRect MLNotifHostWidgetRowIn(UIView *view);      // the widget row under the clock while it holds widgets, in view's coordinates
                                                                // (CGRectNull: none drawn, an empty row, another window)
MLNOTIF_HIDDEN void MLNotifHostMountAndRefresh(void);           // the strip into its host and drawn from the model (no sync)
MLNOTIF_HIDDEN void MLNotifHostSync(const char *why);           // the list follows the model now (only with the face up, never inside our own sync)
MLNOTIF_HIDDEN void MLNotifHostSyncSoon(const char *why);       // the same, once, after the layout pass that asked (18: never inside the list's layout)
MLNOTIF_HIDDEN BOOL MLNotifHostTypesOK(const MSBDHookSig *sigs, size_t n, const char *group);   // HookTypes.h's check, logged as Mac Lock Screen's
// Mac Lock Screen's log: debug builds only (a release build keeps no word of it, as MLLog)
#if DEBUG
MLNOTIF_HIDDEN void MLNotifHostLogLine(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
#define MLNotifHostLog(...) MLNotifHostLogLine(__VA_ARGS__)
#else
#define MLNotifHostLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
#endif
