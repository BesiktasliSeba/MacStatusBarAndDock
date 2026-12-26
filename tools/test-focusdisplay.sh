#!/bin/bash
# test-focusdisplay.sh -- Esc and typing for our menus, questions, the settings panel and the Downloads stack on another display (649, 650, 654): the keys
# come to us on every iPadOS and whichever display is in use. TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
T=${TREE:-..}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk); FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
fn() { awk -v s="$2" 'index($0, s) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 tree, $2 dir
  mkdir -p "$2/tools"; ln -s "$(cd "$1/common" && pwd)" "$2/common"; cp test-focusdisplay.m "$2/tools/"
  local M=$1/statusbar/MSBDMenuWindow.x
  { fn "$M" 'static id DMSpringBoardFocusLock('; fn "$M" 'static UIWindow *DMOverlayKeysWindow(void) {'; fn "$M" 'static void DMOverlayFocus('; fn "$1/statusbar/MSBDDisplayRegistry.m" 'static void DMDispPanelKeys('
    sed -n 's/^    else if (DMIsExtMenuHost(host) .*DMOverlayFocus(YES, \(.*\));$/#define EXT_ARG \1/p' "$M"
    fn "$M" 'static void DMMenuKeysLook(void) {' | sed -n 's/^    DMOverlayFocus(YES, \(.*\));$/#define LOOK_ARG \1/p'; } > "$2/fd-real.inc"
  fn "$1/dock/Downloads.m" '- (void)holdKeys:(BOOL)hold {' > "$2/fd-hold.inc"
  grep -q EXT_ARG "$2/fd-real.inc" && grep -q LOOK_ARG "$2/fd-real.inc" && [ -s "$2/fd-hold.inc" ] || { echo "FAIL  the functions were not found"; return 1; }
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-objc-missing-super-calls -framework UIKit -framework Foundation -framework CoreGraphics -I"$2" -o "$2/t" "$2/tools/test-focusdisplay.m"
}
build "$T" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() {   # $1 name, $2 file, $3 sed (all at once: each has its own tree)
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d/common" "$d/statusbar" "$d/dock"; cp ../common/FocusLock.h "$d/common/"; cp ../statusbar/MSBDMenuWindow.x ../statusbar/MSBDDisplayRegistry.m "$d/statusbar/"; cp ../dock/Downloads.m "$d/dock/"
    sed -E "$3" "../$2" > "$d/$2"
    ( if cmp -s "$d/$2" "../$2"; then echo "FAIL  mtf $1: the copy did not change"
      elif ! build "$d" "$d/b" > "$d/b.txt" 2>&1; then echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"
      elif "$d/b/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"
      elif grep -q '^test-focusdisplay: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fi ) > "$W/r$k.txt" &
    [ $((k % 3)) = 0 ] && wait
  }
  mtf "a menu there locks the iPad's scene alone, as up to 1.9.5.2" statusbar/MSBDMenuWindow.x 's/DMOverlayFocus\(YES, \(UIWindow \*\)host\);/DMOverlayFocus(YES, gMenuWindow);/'
  mtf "the same once the app has lost the keyboard" statusbar/MSBDMenuWindow.x 's/DMOverlayFocus\(YES, DMOverlayKeysWindow\(\)\);/DMOverlayFocus(YES, gMenuWindow);/'
  mtf "the settings panel locks its display alone, as up to 1.9.5.2" statusbar/MSBDMenuWindow.x 's/MSBDFocusLockIn\(w\.windowScene/MSBDFocusLock(w.windowScene/'
  mtf "the Downloads stack locks its display alone, as up to 1.9.5.2" dock/Downloads.m 's/MSBDFocusLockIn\(self\.panel/MSBDFocusLock(self.panel/'
  mtf "the iPad's scene is not found" common/FocusLock.h 's/ipad = \(UIWindowScene \*\)s;/ipad = nil;/'
  mtf "two locks on the iPad too" common/FocusLock.h 's/if \(!scene \|\| !scene\.screen \|\| scene\.screen == pad\) return/if (!scene) return/'
  wait; cat "$W"/r*.txt; grep -q '^FAIL' "$W"/r*.txt && fails=1
fi
[ $fails = 0 ] && echo "test-focusdisplay: all pass" || { echo "test-focusdisplay: FAILED"; exit 1; }
