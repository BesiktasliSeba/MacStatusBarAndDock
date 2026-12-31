#!/bin/bash
# FEATURE: hidden-apps
# Mac test of common/HiddenApps.h (D54, 1.9.4: an app hidden or locked with Face ID on iPadOS 18) and of every list of apps we make asking it.
# TREE=<dir>: the wiring checks on another tree.
cd "$(dirname "$0")" || exit 2
T=$(cd "${TREE:-..}" && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
if [ -f "$T/common/HiddenApps.h" ]; then
  sed "s|\"../common/HiddenApps.h\"|\"$T/common/HiddenApps.h\"|" test-hiddenapps.m > "$W/t.m"
  for how in "-O2" "-O1 -g -fsanitize=address,undefined"; do
    if xcrun clang $how -fobjc-arc -Wall -Werror -framework Foundation -o "$W/t" "$W/t.m"; then "$W/t" > "$W/out" 2>&1 || fails=1; else fails=1; fi
    [ "$how" = "-O2" ] && cat "$W/out" || tail -1 "$W/out"
  done
else echo "FAIL  common/HiddenApps.h: no common rule"; fails=1; fi
S="$T/statusbar"; P="$S/macstatusbarprefs"
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
has() { grep -qF -- "$2" <<< "$1"; }
check "AppHider's file is read in one place only" "[ \$(cd '$T' && grep -l 'lilliana.apphider.plist' common/*.h statusbar/*.m statusbar/*.x statusbar/*.h dock/*.m dock/*.x | wc -l) = 1 ]"
check "Finder, Open With, Force Quit, Sound, Spotlight's windows (they ask Finder's function)" "grep -qF 'static NSSet<NSString *> *DMFinderHiddenApps(void) { return MSBDHiddenApps(); }' '$S/MSBDNativeWindowFinder.m'"
check "the TV desktop's lists" "grep -qF 'static NSSet *XHiddenApps(void) { return MSBDHiddenApps(); }' '$S/Ext15Desktop.m'"
G=$(fn 'MSBD_MENU_BAR_SHARED void DMOpenGoMenu(UIButton *btn) {' "$S/MSBDAppMenusHost.x")
check "the Go menu, its Terminal row too" "has \"\$G\" 'NSSet *hidden = MSBDSystemHiddenApps();' && has \"\$G\" 'if ([hidden containsObject:bid]) continue;' && has \"\$G\" 'DMAppInstalled(t) && ![hidden containsObject:t]'"
check "the Finder menu's Filza, Files and TrollStore rows" "[ \$(grep -c 'MSBDSystemHiddenApps() containsObject:' '$S/MSBDAppMenusHost.x') = 2 ]"
A=$(fn 'static NSArray<DMProcInfo *> *DMProcListSnapshot(void) {' "$S/MSBDSystemUtilities.m")
check "Activity Monitor and the memory list: a hidden app's processes are marked and passed over" "has \"\$A\" 'e.ofHiddenApp = MSBDPathInFolders(@(path), hidden);' && [ \$(grep -c 'if (p.ofHiddenApp) continue;' '$S/MSBDSystemUtilities.m') = 2 ]"
check "the memory page's stored rows" "[ \$(grep -c 'MSBDRowsLessHidden(' '$P/MSBOptimizePerformanceController.m') = 4 ]"
C="$S/MSBDCrashReporter.m"
check "crash notes: no name kept, none for its exit; not in Recent Crash Reports" "grep -qF '|| [hiddenApps containsObject:bid]) continue;' '$C' && grep -qF 'if ([MSBDSystemHiddenApps() containsObject:bid]) return;' '$C' && grep -qF '[hidden containsObject:app]) continue;' '$P/MSBRecentCrashesController.m'"
M="$S/MSBDMacSwitcher.m"
D=$(fn 'static void DMMSWDropProtectedPictures(void) {' "$M")
check "the Mac Switcher lets go of kept pictures of hidden and locked apps, and of desktops they are on" "has \"\$D\" 'MSBDAppPictureAllowed(' && has \"\$D\" '[gMSWWinShots removeObjectForKey:k];' && has \"\$D\" '[gMSWShots removeObjectForKey:d];'"
for f in 'static UIView *DMMSWComposedDesktop(NSInteger did, CGRect b) {' 'static UIView *DMMSWDeskPicture(NSUInteger i, CGRect b) {' 'static UIView *DMMSWSMDeskPicture(NSInteger did, CGRect b) {' 'static UIView *DMMSWSMComposedDesktop(NSInteger did, CGRect b) {'; do
  check "  ... before ${f#static UIView \*}" "fn '$f' '$M' | sed -n 2p | grep -qF 'DMMSWDropProtectedPictures();'"
done
check "  ... and as it opens; no icon card of a hidden app" "fn 'static void DMMSWOpenNow(NSString *why) {' '$M' | grep -qF 'DMMSWDropProtectedPictures();' && fn 'static UIView *DMMSWIconCard(NSString *bundle, CGRect f) {' '$M' | grep -qF 'if ([MSBDSystemHiddenApps() containsObject:bundle]) return nil;'"
check "Settings: Go Menu, App Window Sizes, shortcuts" "[ \$(grep -c 'MSBDSystemHiddenApps()' '$P/MSBGoAppsController.m') = 2 ] && grep -qF 'if ([hidden containsObject:b]) continue;' '$P/MSBAppSizesController.m' && grep -qF 'if ([MSBDSystemHiddenApps() containsObject:bundleID]) return TX(@\"Hidden App\");' '$T/macsettings/CustomShortcuts.x'"
# build folders hold copies of the sources (.theos, packages): not counted
PICK=$(cd "$T" && grep -rlE --include='*.plist' --include='*.m' --include='*.x' 'ATLApplicationList[A-Za-z]*Controller<|@"ATLApplicationList' statusbar dock macsettings | grep -vcE '/(\.theos|packages|obj)/')
check "every app picker (AltList) leaves them out" "[ \$(grep -l 'MSBDPickerSections(' '$P/MSBAppSizesController.m' '$P/MSBOptimizePerformanceController.m' '$T/macsettings/CustomShortcuts.x' '$T/dock/dockmagnificationprefs/DMRootListController.m' | wc -l) = 4 ] && [ \$PICK = 4 ]"
check "the Dock's Downloads: no hidden app's folder" "fn 'static NSArray<DMDownloadSource *> *DMSources(void) {' '$T/dock/Downloads.m' | grep -qF '[MSBDSystemHiddenApps() containsObject:bundleID]) continue;'"
[ $fails = 0 ] && echo "test-hiddenapps: pass" || { echo "test-hiddenapps: FAILED"; exit 1; }
