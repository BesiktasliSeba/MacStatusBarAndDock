#!/bin/bash
# test-removedpicture.sh: removed, the package takes its copy of a Desktop Picture out of Photos along (postrm); the setting that names the copy goes with it (1.9.5.3).
# It stayed: after a new install the desktop was empty and nothing was ticked in Settings. The real lines of Uninstall (macsettings/sshtoggled/main.m) with settings
# of this test's own in memory. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/macsettings/sshtoggled/main.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
static NSMutableDictionary *gP; static CFPropertyListRef taken(CFStringRef k) { id v = gP[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
#define CFPreferencesSynchronize(d, u, h) (void)0
#define CFPreferencesCopyValue(k, d, u, h) taken(k)
static BOOL WriteMobilePrefsKey(NSString *domain, NSString *key, id value, BOOL onlyIfAbsent) { gP[key] = value; return YES; }
static void removed(void) {
#include "cut.inc"
}
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void with(id path) { gP = [@{ @"desktopWallpaper": @"custom", @"desktopWallpaperDarkPath": @"/dark", @"showSeconds": @YES } mutableCopy]; gP[@"desktopWallpaperPath"] = path; removed(); }
int main(void) { @autoreleasepool {
    with(@"/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-DesktopPicture-1766660000.jpg"); ok("our copy of a picture out of Photos: the choice goes with it, the other settings stay", gP.count == 1 && gP[@"showSeconds"]);
    with(@"/Library/Wallpaper/Big Sur.jpg"); ok("another picture: the choice stays", gP.count == 4); with(nil); ok("none by path: untouched", gP.count == 3); with(@7); ok("a value that is no path: untouched", gP.count == 4);
    return bad; } }
EOM
go() { mkdir "$1"; awk '/^static void Uninstall\(void\) \{/ {u=1} u && /takes the copy of a Desktop Picture out of Photos along/ {f=1} f {print} f && /^    }/ {exit} u && /^}/ {exit}' "$2" > "$1/cut.inc"
  [ -s "$1/cut.inc" ] || echo "FAIL  the removal has no such lines"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0
grep -q '"$P/MacStatusBarAndDock-DesktopPicture-"\*\|MacStatusBarAndDock-DesktopPicture-' "${TREE:-..}/layout/DEBIAN/postrm" && echo "PASS  the postrm takes files of that name" || { echo "FAIL  the postrm takes files of that name"; bad=1; }
mtf() { n=$((n + 1)); sed "$2" "$S" > "$W/S$n"; cmp -s "$S" "$W/S$n" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  if go "$W/m$n" "$W/S$n" 2>&1 | grep -q '^FAIL'; then echo "PASS  made to fail: $1"; else echo "FAIL  not noticed: $1"; bad=1; fi; }
if [ -z "$TREE" ]; then
mtf "the setting stays (up to 1.9.5.2)" 's/@"desktopWallpaperDarkPath"\]) WriteMobilePrefsKey(own, k, nil, NO);/@"desktopWallpaperDarkPath"]) (void)k;/'
mtf "every picture's choice goes" 's/ \&\& \[path.lastPathComponent hasPrefix:@"MacStatusBarAndDock-DesktopPicture-"\])/)/'
fi
[ $bad = 0 ] && echo "PASS  test-removedpicture" || echo "FAIL  test-removedpicture"; exit $bad
