// test-finderdisplay.m -- Finder windows on the iPad and on another display (646, 649), for test-finderdisplay.sh: which one Empty Trash, Show in Enclosing
// Folder and Rename mean, and which ones are read again (the real functions).
#import <Foundation/Foundation.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface UIView : NSObject @property (nonatomic) BOOL tv; @end @implementation UIView @end
@interface DMNativeWindow : NSObject @end @implementation DMNativeWindow @end
@interface DMFinderWindow : DMNativeWindow @property (nonatomic, copy) NSString *path, *name; @property (nonatomic) int read; @property (nonatomic, copy) NSString *selected, *renames; - (void)show; - (void)refresh; - (void)dm_selectPathsWhenListed:(NSArray *)a; - (void)dm_renameWhenListed:(NSString *)p; @end
@implementation DMFinderWindow - (void)show {} - (void)refresh { self.read++; } - (void)dm_selectPathsWhenListed:(NSArray *)a { self.selected = a.firstObject; } - (void)dm_renameWhenListed:(NSString *)p { self.renames = p; } @end
@interface DMFinderItem : NSObject @property (nonatomic, copy) NSString *path; @end @implementation DMFinderItem @end
static NSMutableArray<DMNativeWindow *> *gNativeWindows, *gTV; static BOOL gFinderOn = YES, gDispDesk = YES, gAsked;
#define DM_DISPDESK gDispDesk
static BOOL MSBDDeskAsked(void) { return gAsked; } static BOOL MSBDDeskIsView(UIView *v) { return v.tv; }
static NSArray<DMNativeWindow *> *MSBDDisplayWinList(void) { return [gTV copy]; }
static NSArray<DMNativeWindow *> *DMNativeWindowsEverywhere(void) { return [gNativeWindows arrayByAddingObjectsFromArray:gTV]; }
static DMFinderWindow *DMFinderFront(void) { return (DMFinderWindow *)gNativeWindows.lastObject; } static DMNativeWindow *MSBDDisplayFinderFront(void) { return gTV.lastObject; } static DMFinderWindow *MSBDFinderFrontOnDisplay(void) { return (DMFinderWindow *)gTV.lastObject; }
static BOOL DMGARefuses(NSString *w) { return NO; } static void DMLog(NSString *s) {}
static DMFinderItem *DMFinderItemFor(NSString *p) { DMFinderItem *i = [DMFinderItem new]; i.path = p; return i; }
static DMFinderWindow *Win(NSMutableArray *l, NSString *n, NSString *p) { DMFinderWindow *w = [DMFinderWindow new]; w.name = n; w.path = p; [l addObject:w]; return w; }
static void DMFinderOpen(NSString *p, BOOL fresh) { Win(gAsked ? gTV : gNativeWindows, @"new", p); }
static NSString *DMFinderNorm(NSString *p) { return p; } static NSString *DMFinderReal(NSString *p) { return p; } static id DMFinderDriveTrashOf(NSString *p) { return nil; } static NSString *const kFinderTrash = @"/trash"; static void (*gFinderDesktopFoldersChanged)(NSSet *);
#include "fd-finder.inc"
#include "fd-menu.inc"
int main(void) { @autoreleasepool {
    void (^fresh)(void) = ^{ gNativeWindows = [NSMutableArray array]; gTV = [NSMutableArray array]; }; UIView *pad = [UIView new], *tv = [UIView new]; tv.tv = YES;
    fresh(); DMFinderWindow *a = Win(gNativeWindows, @"iPad", @"/docs"), *b = Win(gTV, @"TV", @"/docs");
    Check(DMFinderFrontForBar(pad) == a && DMFinderFrontForBar(tv) == b, @"Empty Trash in a bar's Finder menu means the Finder window on that bar's display"); [gTV removeAllObjects];
    Check(DMFinderFrontForBar(tv) == nil, @"  ... none there: none, never the iPad's");
    fresh(); a = Win(gNativeWindows, @"iPad", @"/trash"); b = Win(gTV, @"TV", @"/trash"); DMFinderWindow *c = Win(gTV, @"TV", @"/docs"); DMFinderRefreshFolders([NSSet setWithObject:@"/trash"]);
    Check(a.read == 1 && b.read == 1 && c.read == 0, [NSString stringWithFormat:@"the Trash changed: every window that shows it is read again, on the display too (%d, %d, %d)", a.read, b.read, c.read]);
    fresh(); a = Win(gNativeWindows, @"iPad", @"/dl"); b = Win(gTV, @"TV", @"/dl"); gAsked = YES; DMFinderStackReveal(@"/dl/x.zip", YES);
    Check([b.renames isEqual:@"/dl/x.zip"] && !a.renames, @"Rename from the display's Downloads stack: in the window that shows the folder there");
    fresh(); a = Win(gNativeWindows, @"iPad", @"/docs"); DMFinderStackReveal(@"/dl/x.zip", NO); b = (DMFinderWindow *)gTV.lastObject;
    Check([b.selected isEqual:@"/dl/x.zip"] && !a.selected && gNativeWindows.count == 1, @"  ... no such window there: a new one there, the item selected in it");
    fresh(); gAsked = NO; a = Win(gNativeWindows, @"iPad", @"/dl"); b = Win(gTV, @"TV", @"/dl"); DMFinderStackReveal(@"/dl/x.zip", YES); Check([a.renames isEqual:@"/dl/x.zip"] && !b.renames, @"from the iPad's stack: the iPad's window, as before");
    printf(fails ? "test-finderdisplay: %d FAILED\n" : "test-finderdisplay: all rows pass\n", fails); return fails ? 1 : 0;
} }
