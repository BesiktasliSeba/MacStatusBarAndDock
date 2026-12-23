#!/bin/bash
# Mac test of the Dock items as app icons an icon theme can change (1.7.5 item 7): the shared rules (common/IconThemeIDs.h, test-icontheme.m), and the
# wiring -- each Dock view asks the app-icon chain first and keeps its own drawing as the fallback, Activity Monitor's class comes from
# SBApplicationIcon with no picture method of its own there, the chain never overrides a picture method, the crash map knows the new code.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/tit" test-icontheme.m
"$W/tit"
# SnowBoard's per-icon choices: the watch itself (dock/IconTheme.m DMIconChoicesWatch, as it is there) on a file replaced twice, then written in place
{ echo '#import <Foundation/Foundation.h>'; echo '#import <fcntl.h>'; echo '#import <unistd.h>'
  echo 'static NSString *gFile; static int gAsked; static NSString *DMSnowBoardFile(void) { return [[NSFileManager defaultManager] fileExistsAtPath:gFile] ? gFile : nil; }'
  echo 'static void DMIconThemeAskAgain(NSString *why) { gAsked++; }'
  awk '/^void DMIconChoicesWatch\(void\) \{/,/^}/' ../dock/IconTheme.m
  cat <<'M'
static void turn(double s) { [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
int main(int c, char **v) { @autoreleasepool {
    gFile = @(v[1]); int bad = 0;
#define OK(what, cond) do { BOOL o = (cond); printf("%s  %s (asked %d)\n", o ? "PASS" : "FAIL", what, gAsked); if (!o) bad = 1; } while (0)
    DMIconChoicesWatch(); turn(0.2); OK("no SnowBoard settings: no watch, nothing asked", gAsked == 0);
    [@{ @"a": @1 } writeToFile:gFile atomically:YES]; DMIconChoicesWatch(); DMIconChoicesWatch(); turn(0.6); OK("an edit begins: nothing asked yet", gAsked == 0);
    [@{ @"a": @2 } writeToFile:gFile atomically:YES]; turn(1.2); OK("a choice (the file replaced): asked once", gAsked == 1);
    [@{ @"a": @3 } writeToFile:gFile atomically:YES]; turn(1.2); OK("the next choice, no edit between: asked again", gAsked == 2);
    int f = open(v[1], O_WRONLY | O_APPEND); write(f, "\n", 1); write(f, "\n", 1); close(f); turn(1.2); OK("written in place, twice at once: asked once", gAsked == 3);
    turn(1.0); OK("nothing written: nothing asked", gAsked == 3);
    return bad;
} }
M
} > "$W/watch.m"
clang -O2 -fobjc-arc -Wall -framework Foundation -o "$W/watch" "$W/watch.m"
"$W/watch" "$W/choices.plist"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the Dock library builds the glue" "grep -q '^DockMagnification_FILES = .* IconTheme.m' ../dock/Makefile"
check "Finder asks the chain first, its own theme lookup only as the fallback" \
  "grep -q 'DMIconThemePicture(MSBDIconFinder' ../dock/FinderIcon.m && grep -q 'DMIconThemeSetDrawer(MSBDIconFinder' ../dock/FinderIcon.m && grep -q 'UIImage \*themed = DMFinderThemedImage();' ../dock/FinderIcon.m"
check "Launchpad asks the chain (its style's item), hides the App Library picture under it, and gives it back" \
  "grep -q 'DMIconThemePicture(MSBDIconLaunchpadItem(classic)' ../dock/Launchpad.m && grep -q 'DMLaunchpadHideOwn(imageView, overlay, YES)' ../dock/Launchpad.m && [ \$(grep -c 'DMLaunchpadHideOwn(imageView, overlay, NO)' ../dock/Launchpad.m) = 2 ]"
check "Downloads asks the chain, its folder drawn as the fallback" "grep -q 'DMIconThemePicture(MSBDIconDownloads' ../dock/Downloads.m && grep -q 'DMIconThemeSetDrawer(MSBDIconDownloads' ../dock/Downloads.m"
check "the Trash asks the chain for its empty / full bin, darkens any picture under a drag, Eject stays drawn" \
  "grep -q 'DMIconThemePicture(MSBDIconTrashItem(full)' ../dock/TrashIcon.m && grep -q 'self.hover ? DMTrashDarkened(base) : base' ../dock/TrashIcon.m && grep -q 'if (look != DMTrashLookEject)' ../dock/TrashIcon.m"
check "every Dock view asks again when a theme engine refreshed" "[ \$(grep -l 'DMIconThemeChangedNotification' ../dock/FinderIcon.m ../dock/Launchpad.m ../dock/Downloads.m ../dock/TrashIcon.m | wc -l) = 4 ]"
check "Activity Monitor: SBApplicationIcon with our data source where the chain is there, its own picture methods only where not" \
  "grep -q 'Class base = themable ? objc_getClass(\"SBApplicationIcon\") : leaf;' ../statusbar/MSBDSystemUtilities.m && grep -q 'if (!themable) {   // (its own picture methods' ../statusbar/MSBDSystemUtilities.m && grep -q 'MSBDIconAttachSource(icon, MSBDIconActivityMonitor' ../statusbar/MSBDSystemUtilities.m"
check "Activity Monitor's bundle id is its own id only on the chain (unchanged where not)" \
  "grep -q 'kDMALActMonIdentifier, gDMALThemable ? kDMALActMonIdentifier : nil' ../statusbar/MSBDSystemUtilities.m"
check "the chain's classes never override a picture method (a theme engine's hooks on SBApplicationIcon must run)" \
  "! awk '/^static void MSBDIconThemeAppOverrides/,/^}/; /^static Class MSBDIconThemableClass/,/^}/' ../common/IconTheme.h | grep -q -E 'iconImageWithInfo|generateIconImageWithInfo|unmaskedIconImageWithInfo|genericIconImageWithInfo'"
check "our data source never answers bundleIdentifier (SpringBoard would take it for an app)" "! grep -q '\"bundleIdentifier\"' ../common/IconTheme.h"
check "the probe runs SpringBoard's own SBLeafIcon chain before anything is shown" \
  "grep -q 'class_getMethodImplementation(leaf, @selector(generateIconImageWithInfo:))' ../common/IconTheme.h && grep -q 'class_getMethodImplementation(leaf, @selector(unmaskedIconImageWithInfo:))' ../common/IconTheme.h"
check "Launchpad: every Dock's icon asks again (the iPad's and a display's), not only the last one laid out" \
  "grep -q '\[gDMLaunchpadIconViews addObject:iconView\];' ../dock/Launchpad.m && grep -q 'for (UIView \*v in gDMLaunchpadIconViews.allObjects) \[v setNeedsLayout\];' ../dock/Launchpad.m && ! grep -q 'gDMLaunchpadIconView\b' ../dock/Launchpad.m"
check "SnowBoard's menu: the item's original drawn by the item before the chain is asked, its choices watched from the first edit on" \
  "awk '/^UIImage \*DMIconThemePicture/,/^}/' ../dock/IconTheme.m | tr '\n' ' ' | grep -q 'DMIconChoseOwn(item).*MSBDIconOwnPicture(.*MSBDIconThemePicture(' && grep -q 'if (editing && !was) DMIconChoicesWatch();' ../dock/EditProxy.m"
check "no UIKit in the shape check or the probe (Activity Monitor's class is made in a constructor: +[UIScreen mainScreen] threw there, w03)" \
  "! awk '/^static BOOL MSBDIconThemeShapeOK/,/^}/; /^static BOOL MSBDIconThemeReady/,/^}/; /^static Class MSBDIconSourceClass/,/^}/; /^static Class MSBDIconThemableClass/,/^}/' ../common/IconTheme.h | grep -q -E 'UIScreen|UIGraphics|imageWithActions|imageNamed|UIImage alloc'"
check "Activity Monitor's class: the shapes only in the constructor, the probe before its first icon (its own picture methods back if it fails)" \
  "grep -q 'BOOL themable = MSBDIconThemeShapeOK();' ../statusbar/MSBDSystemUtilities.m && grep -q 'if (gDMALThemable && !MSBDIconThemeReady()) DMALThemeOff();' ../statusbar/MSBDSystemUtilities.m && ! grep -q 'themable = MSBDIconThemeReady()' ../statusbar/MSBDSystemUtilities.m"
check "the crash map: the chain in the status bar's library is Activity Monitor's" "grep -q '^file MacStatusBarCore ^IconTheme\\\\.h\$ actmonLibrary' crashmap-rules.txt"
[ $fails = 0 ] && echo "test-icontheme: all wiring checks pass" || { echo "test-icontheme: wiring checks FAILED"; exit 1; }
