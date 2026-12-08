#!/bin/bash
# FEATURE: finder-native
# Mac test of Finder's Applications rows (statusbar/MSBDNativeWindowFinder.m, test-finderapps.m; 1.7.6; Wave 1 direct link).
set -e
cd "$(dirname "$0")"
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
clang "${MFLAGS[@]}" -c ../statusbar/MSBDNativeWindowFinder.m -o "$W/m11.o"
clang "${MFLAGS[@]}" -c MSBDNativeTestStubs.m -o "$W/stubs.o"
clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$W/m11.o" "$W/stubs.o" test-finderapps.m -o "$W/tfa"
"$W/tfa"
F=../statusbar/MSBDNativeWindowFinder.m
D=../statusbar/MSBDDesktopNotes.m
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$F"; }
LIST=$(fn 'static NSArray<DMFinderItem *> *DMFinderList(NSString *path, BOOL hidden, NSError **err) {')
check "FinderApps.h retired into MSBDNativeWindowFinder.m" "[ ! -e ../statusbar/FinderApps.h ] && grep -q '^// ==== SECTION: FinderApps ====\$' $F"
check "the listing: in Applications (only there), a UUID folder's row becomes its .app -- path, name, app, kind Application" \
  "echo \"\$LIST\" | grep -q 'if (it.dir && it.name.length == 36 && \[rn isEqualToString:@\"/var/containers/Bundle/Application\"\]) {' && echo \"\$LIST\" | grep -q 'NSString \*app = DMFinderBundleApp(it.path);' && echo \"\$LIST\" | grep -q 'if (app) { it.path = DMFinderNorm(app); it.name = app.lastPathComponent; it.app = it.path; it.kind = @\"Application\"; it.package = YES; }'"
check "  ... the name shown stays the app's own (read from the container before the row becomes the .app), the hidden-app rule still by container" \
  "echo \"\$LIST\" | awk '/if \(n\) it.display = n;/{a=NR} /DMFinderBundleApp\(it.path\)/{b=NR} END{exit !(a && b && a < b)}' && echo \"\$LIST\" | grep -q 'hiddenApps containsObject:DMFinderContainerInfo(DMFinderNorm(u.path))\[1\]'"
check "  ... no other way to the .app is left (the old loop over the container's names is gone)" \
  "! echo \"\$LIST\" | grep -q 'if (\[f hasSuffix:@\".app\"\]) { it.app'"
check "the drop copies what the row is (its path): Finder's drag carries the items, the drop moves / copies their paths" \
  "fn 'static void DMFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) {' | grep -q '\[host dm_moveItems:\[d.items valueForKey:@\"path\"\] to:dest copy:copy\];'"
check "  ... copied, never moved, out of a place Finder doesn't change (the installed app stays where it is)" \
  "fn 'static BOOL DMFDCopies(DMFDrag *d, NSString *dest) {' | grep -q 'for (DMFinderItem \*it in d.items) if (!DMFinderCanChange(it.path)) return YES;'"
check "  ... the copy keeps the .app's name (a free name in the folder: Tips 2.app beside a Tips.app)" \
  "fn '- (void)dm_run:(NSString *)kind what:(NSString *)what paths:(NSArray<NSString *> *)paths into:(NSString *)dir undoable:(BOOL)undoable {' | grep -q 'NSString \*dst = nil, \*name = src.lastPathComponent;'"
check "the row still opens the app and shows its icon (it.app), Show Package Contents still opens the .app" \
  "fn '- (void)open:(DMFinderItem *)it {' | grep -q 'if (it.app) {' && grep -q 'if (it.app) { UIImage \*ai = DMFinderAppIcon(it, side); if (ai) return ai; }' $F && grep -q 'Show Package Contents\", @\"shippingbox\", ^{ \[w go:it.app ?: it.path\]; }' $F"
check "the desktop: an .app item is the app -- its icon, opened as the app, never a folder to open or to drop into" \
  "grep -q 'if (it.dir && !it.package && !\[it.name hasSuffix:@\".app\"\]) return \[self dm_folderImage\];' $D && grep -q 'if (it.dir && !it.package && !\[it.name hasSuffix:@\".app\"\]) DMFinderOpen(it.path' $D && grep -q 'v.item.dir && !v.item.locked && !v.item.package && !\[v.item.name hasSuffix:@\".app\"\]) { if (icon) \*icon = v; return v.item.path; }' $D"
check "  ... an .app is opened by its Info.plist's bundle id (DMOpenApp), its icon by the same id" \
  "fn '- (void)open:(DMFinderItem *)it {' | grep -qF 'stringByAppendingPathComponent:@\"Info.plist\"]][@\"CFBundleIdentifier\"];' && grep -qF 'NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[it.path stringByAppendingPathComponent:@\"Info.plist\"]];' $F"
check "a crash in FinderApps is Finder's (MSBDNativeWindowFinder.m file rule + DMFinder symbol rule)" \
  "grep -qF 'sym MacStatusBarCore ^_?DM(Finder|Native|OpenFinder|OpenNativeWindow)[A-Z] finder' crashmap-rules.txt && grep -q '^static NSString \*DMFinderBundleApp(' $F"
check "the debug drag (fdragto_<name>|<x>,<y>): debug builds only" \
  "awk '/^#if DEBUG/{d=1} /^#endif/{d=0} /^static void DMFinderTestDragTo/{exit !d}' $F && grep -q 'else if (\[cmd hasPrefix:@\"fdragto_\"\]) DMFinderTestDragTo' ../statusbar/MSBDDebugTriggers.x"
[ $fails = 0 ] && echo "test-finderapps: wiring checks pass" || { echo "test-finderapps: wiring checks FAILED"; exit 1; }
