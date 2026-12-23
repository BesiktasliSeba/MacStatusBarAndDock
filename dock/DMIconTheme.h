// DMIconTheme.h -- the Dock's items as app icons an icon theme can change (1.7.5 item 7): what FinderIcon.m, Launchpad.m, Downloads.m and
// TrashIcon.m call (IconTheme.m, over common/IconTheme.h). Each view registers its item's own drawing once, then shows DMIconThemePicture at its
// size; nil = the path is off here (iPadOS 19+, SpringBoard's classes not as read, or the probe failed): the view draws its picture itself, as before.
#import <UIKit/UIKit.h>
#import "../common/IconThemeIDs.h"
typedef UIImage *(^DMIconDrawer)(CGSize size, CGFloat scale, CGFloat radius, BOOL masked);
void DMIconThemeSetDrawer(MSBDIconItem item, DMIconDrawer drawer);
// The item's picture at that size, with the screen's scale and SpringBoard's Dock corner (themed: a theme's picture, not ours shaped by an engine).
UIImage *DMIconThemePicture(MSBDIconItem item, CGSize size, BOOL *themed);
BOOL DMIconThemeOn(void);
// The item's app icon itself (MSBDThemableIcon, by its own identifier), for an icon view of SpringBoard's (EditProxy.m); nil where the path is off.
id DMIconThemeIcon(MSBDIconItem item);
// Every item's picture asked again (a theme engine changed one without its refresh note: SnowBoard's per-icon menu).
void DMIconThemeAskAgain(NSString *why);
// From the first Edit Home Screen on: SnowBoard's per-icon choices watched, the items asking again at each (EditProxy.m calls it as editing begins).
void DMIconChoicesWatch(void);
// Bumped (and DMIconThemeChangedNotification posted) when a theme engine refreshed its icons: ask again.
NSUInteger DMIconThemeGeneration(void);
extern NSString *const DMIconThemeChangedNotification;
// An item's picture changed with no layout of the Dock to follow (Dock.x): the Dock lays out again where something shows that picture -- Glass
// Shelf's reflection, the Edit Home Screen stand-in (regression 1.8.4). Called once the new picture is set; after a cross-fade, at its end.
void DMDockItemPictureChanged(UIView *item);
