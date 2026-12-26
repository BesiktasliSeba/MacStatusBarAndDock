#!/bin/bash
# FEATURE: finder-native
# test-findermenus.sh: Direct-linked Mac Catalyst test of the menu bar's Finder menus (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
if [ -n "${FM_SB_X:-}" ]; then X0="$FM_SB_X"; else mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' ../statusbar/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' ../statusbar/StatusBar.x; } > "$W/sb0/StatusBar.x"; X0="$W/sb0/StatusBar.x"; fi; M0=${FM_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }

X_FN=('static DMFinderWindow *DMFinderFrontForBar(UIView *bar) {' 'static DMRow *DMFinderRow(' 'static void DMOpenFinderFileMenu(UIButton *btn) {' 'static void DMOpenFinderViewMenu(UIButton *btn) {'
      'static void DMOpenFinderEditMenu(UIButton *btn, DMFinderWindow *f) {' 'static void DMOpenGoMenu(UIButton *btn) {')
X_TITLES='    BOOL finderTitles = '

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
cat > "$W/pch.h" <<'PCHEOF'
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
PCHEOF
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch"
clang "${MFLAGS[@]}" -O0 -c "$M0" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs.o"

run() {   # $1 StatusBar.x, $2 MSBDNativeWindowFinder.m, $3 work dir, $4 quiet
  local X=$1 M=$2 d=$3 q=$4 h out n m11_o="$W/m11_base.o"
  mkdir -p "$d"
  for h in "${X_FN[@]}"; do [ -n "$(fn "$X" "$h")" ] || { echo "FAIL  $X: no function starting \"$h\""; return 99; }; done
  [ -n "$(line "$X" "$X_TITLES")" ] || { echo "FAIL  $X: no line \"$X_TITLES\""; return 99; }
  {
    for h in "${X_FN[@]}"; do fn "$X" "$h"; done
    printf 'static BOOL KFinderTitles(CGFloat appRight) {\n    UIScreen *barTV = nil; (void)barTV;\n%s\n    return finderTitles;\n}\n' "$(line "$X" "$X_TITLES")"
  } > "$d/fm-sbx.inc"
  if [ "$M" != "$M0" ]; then
    mkdir -p "$d/statusbar"; ln -s "$(cd ../common && pwd)" "$d/common"
    cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
    cp "$M" "$d/statusbar/MSBDNativeWindowFinder.m"
    clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    m11_o="$d/m11.o"
  fi
  clang "${MFLAGS[@]}" -I"$d" "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" test-findermenus.m -o "$d/t" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  out=$("$d/t"); n=$?
  [ -n "$q" ] || echo "$out"
  return $n
}

run "$X0" "$M0" "$W/real"; rc=$?
if [ -z "$FM_SB_X$FM_MODULE_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {
    local d="$W/m$((++k))" X=$X0 M=$M0 c src
    mkdir -p "$d"
    case $2 in sbx) src=$X0; c="$d/StatusBar.x"; X=$c;; fh|drh) src=$M0; c="$d/MSBDNativeWindowFinder.m"; M=$c;; esac
    perl -pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$X" "$M" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "the bar's File and View for any native window again" sbx 's/BOOL finderTitles = (!barTV && )?DMFinderNamedInBar\(\) && appRight > 0;/BOOL finderTitles = DMNativeActiveApp() != nil && appRight > 0;/'
  mtf "Go's Finder rows for any native window again" sbx 's/if \(DMFinderNamedInBar\(\)( && !DMExternalScreenOf\(btn\))?\) \{   \/\/ \(Finder.s own rows/if (DMNativeActiveApp()) {   \/\/ (Finder own rows/'
  mtf "the File menu's window: the front Finder window, hidden or not" sbx 's/DMFinderWindow \*f = DMFinderMenuWindow\(\); BOOL sel/DMFinderWindow *f = DMFinderFront(); BOOL sel/'
  mtf "Go's window: the front Finder window, hidden or not" sbx 's/^        DMFinderWindow \*f = DMFinderMenuWindow\(\);$/        DMFinderWindow *f = DMFinderFront();/'
  mtf "a row looks its window up when it fires" sbx 's/^        DMFinderWindow \*w = wf;$/        DMFinderWindow *w = DMFinderFront();/'
  mtf "a row without a window is not greyed" sbx 's/enabled:enabled && f != nil handler:/enabled:enabled handler:/'
  mtf "File > Eject looks its window up when it fires" drh 's/DMFinderWindow \*w = wf; if \(DMFinderMenuCanAct\(w\)\)/DMFinderWindow *w = DMFinderFront(); if (DMFinderMenuCanAct(w))/'
  mtf "the menus' window: the front Finder window, whatever is active" fh 's/^    return \[w isKindOfClass:\[DMFinderWindow class\]\] && DMFinderMenuCanAct\(\(DMFinderWindow \*\)w\) \? \(DMFinderWindow \*\)w : nil;/    return DMFinderFront();/'
  mtf "a minimized Finder window can still be acted on" fh 's/return f && !f\.hidden && \[gNativeWindows/return f && [gNativeWindows/'
  mtf "Quick Look is not Finder's (no File or View for it)" fh 's/ \|\| \[a isKindOfClass:\[DMQuickLookWindow class\]\];/;/'
fi
exit $rc
