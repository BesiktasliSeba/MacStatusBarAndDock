// test-scenedesknote.m -- VoiceOver uses a sticky note on an external display (-[DMNoteView accessibilityActivate], as shipped): it is typed in, and still is after
// the display's next look. tools/test-scenedesktop.sh cuts the shipped code out into the scenedesknote-*.inc files; what it asks is a stand-in here.
#import <Foundation/Foundation.h>
#include "../common/SceneDesktopRule.h"
static int gRun, gBad;
#define CHECK(ok, what) do { gRun++; if (!(ok)) { gBad++; printf("FAIL  note: %s\n", what); } } while (0)
#define MSBD_EXT15 1
typedef struct { double x, y; } CGPointS;
#define CGPointZero ((CGPointS){ 0, 0 })
@interface UIView : NSObject
@property (nonatomic, strong) id window;
@end
@implementation UIView
@end
@interface DMNoteView : UIView
@property (nonatomic, copy) NSString *noteId;
@end
@interface DMDesktop : NSObject {
@package
    struct { __strong NSMutableDictionary<NSString *, UIView *> *views; } _notes; BOOL _typing;
}
- (BOOL)dm_noteAXActivate:(UIView *)v;
@end
@implementation DMDesktop
- (BOOL)dm_noteAXActivate:(UIView *)v { if (_notes.views[((DMNoteView *)v).noteId] != v) return NO; _typing = YES; return YES; }
@end
@interface DMDisplayDesktop : DMDesktop
@end
@implementation DMDisplayDesktop
@end
static DMDesktop *gDesktop; static DMDisplayDesktop *gDisplayDesk;
static const int kSceneDesk = 1; static const int *gMSBDDeskOn = &kSceneDesk;
#define DM_DISPDESK (gMSBDDeskOn != NULL)
static int gSDActive; static id gSDScreen = @"display", gOverlay; static BOOL gSDCovered, gLocked, gKeys;
static BOOL SDLocked(void) { return gLocked; }
static id DMNativeActiveApp(void) { return nil; }
static void MSBDNativeStepBack(NSString *why) { (void)why; }
static NSObject *SDOthersField(id *in) { (void)in; return nil; }
@interface NSObject (Field)
- (BOOL)resignFirstResponder;
@end
static void MSBDDisplayWinStepBack(NSString *why) { (void)why; }
static void SDSetActive(int now, NSString *why) { (void)why; gSDActive = now; }
static void SDKeys(BOOL take) { gKeys = take; }
static BOOL MSBDDisplayDesktopTyping(void) { return gDisplayDesk->_typing; }
static void MSBDDisplayDesktopClick(CGPointS p, long mods, BOOL on) { (void)p; (void)mods; if (!on) gDisplayDesk->_typing = NO; }
#include "scenedesknote-desk.inc"
static BOOL MSBDDeskTake(NSString *why) { return SDDeskTake(why); }
#include "scenedesknote-use.inc"
@implementation DMNoteView
#include "scenedesknote-view.inc"
@end
static void NextLook(void) {
#include "scenedesknote-look.inc"
}
static DMNoteView *Note(DMDesktop *d, NSString *name) { DMNoteView *v = [DMNoteView new]; v.noteId = name; v.window = @"window"; if (!d->_notes.views) d->_notes.views = [NSMutableDictionary dictionary]; d->_notes.views[name] = v; return v; }
@interface NSObject (Use)
- (BOOL)accessibilityActivate;
@end
int main(void) { @autoreleasepool {
    gDesktop = [DMDesktop new]; gDisplayDesk = [DMDisplayDesktop new];
    DMNoteView *here = Note(gDesktop, @"here"), *there = Note(gDisplayDesk, @"there"), *none = [DMNoteView new];
    CHECK([here accessibilityActivate] && gDesktop->_typing && gSDActive == kMSBDSDActiveApps, "a note on the iPad: typed in, the display's active thing untouched");
    CHECK([there accessibilityActivate] && gDisplayDesk->_typing, "a note on the display, an app the active thing there: typed in");
    CHECK(gSDActive == kMSBDSDActiveDesktop && gKeys, "... and its desktop has the keyboard");
    NextLook(); CHECK(gDisplayDesk->_typing, "... it still is after the display's next look");
    gSDActive = kMSBDSDActiveApps; NextLook(); CHECK(!gDisplayDesk->_typing, "an app comes forward: the typing ends as ever");
    gKeys = NO; CHECK(![none accessibilityActivate] && gSDActive == kMSBDSDActiveApps && !gKeys, "a note of nobody's changes nothing");
    gLocked = YES; CHECK(![there accessibilityActivate] && !gDisplayDesk->_typing && !gKeys, "locked: not now"); gLocked = NO;
    gSDCovered = YES; CHECK(![there accessibilityActivate] && !gDisplayDesk->_typing, "the App Switcher is up there: not now"); gSDCovered = NO;
    gOverlay = @"menu"; CHECK(![there accessibilityActivate] && !gDisplayDesk->_typing, "a menu is open: not now"); gOverlay = nil;
    gDisplayDesk = nil; gMSBDDeskOn = NULL; CHECK(![there accessibilityActivate], "no display");
    printf("test-scenedesknote: %d checks, %d failed\n", gRun, gBad);
    return gBad ? 1 : 0;
} }
