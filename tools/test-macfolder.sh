#!/bin/bash
# FEATURE: finder-native
# test-macfolder.sh: Finder's folders are the desktop's macOS folder (1.8.7.4; Wave 1 direct link of MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${MF_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}; D0=${MF_DESKTOP_H:-../statusbar/MSBDDesktopNotes.m}
X0=${MF_SB_X:-../statusbar/StatusBar.x}; R0=${MF_RULES:-crashmap-rules.txt}
P0=${MF_PAINTER_H:-../statusbar/MacFolder.h}; P=$P0   # (the painter: the module and the Dock's Downloads.m include it)
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
F_FN=('static UIImage *DMFinderAppIcon(DMFinderItem *it, CGFloat side) {' 'static UIImage *DMFinderFolderPicture(CGFloat side) {' 'static UIImage *DMFinderIcon(DMFinderItem *it, CGFloat side) {')
D_M='- (UIImage *)dm_folderImage {'
PAINT_FILL='^static void DMDesktopFolderFill\(' PAINT_DRAW='^static .*void DMDesktopDrawFolder\('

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
clang "${MFLAGS[@]}" -O1 -c "$M0" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O1 -c MSBDNativeTestStubs.m -o "$W/stubs.o"

sites() {   # $1 MSBDNativeWindowFinder.m, $2 Desktop.h, $3 StatusBar.x, $4 rules, $5 quiet
  local M=$1 D=$2 X=$3 R=$4 q=$5 n=0 c others o body im ide
  others=$(ls ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -vE '/MSBDNativeWindowFinder\.m$|/Desktop\.h$|/MSBDDesktopNotes\.m$|/StatusBar\.x$|/MacFolder\.h$')
  c=$(cat "$M" "$P" $others | grep -c '"folder\.fill"')
  if [ "$c" = 0 ]; then [ -n "$q" ] || echo "PASS  MSBDNativeWindowFinder.m (and every other file of the status bar) asks for no \"folder.fill\""
  else [ -n "$q" ] || echo "FAIL  \"folder.fill\" still asked for $c time(s)"; n=$((n + 1)); fi

  c=$( { cat "$M" "$P" "$D" "$X" $others; } | grep -cE "$PAINT_DRAW|$PAINT_FILL|0x41A2D6, 0x2F96D2, 0x007AC9|0x6CC9F6, 0x74CFFB")
  if [ ! -e ../statusbar/Finder.h ] && [ "$c" = 4 ] && [ "$(grep -cE "$PAINT_DRAW|$PAINT_FILL|0x41A2D6, 0x2F96D2, 0x007AC9|0x6CC9F6, 0x74CFFB" "$P")" = 4 ] && grep -q '^#include "MacFolder\.h"' "$M"; then
    [ -n "$q" ] || echo "PASS  the macOS folder is painted in one place, MacFolder.h, which MSBDNativeWindowFinder.m includes (DMDesktopFolderFill, DMDesktopDrawFolder and their colours, once)"
  else [ -n "$q" ] || echo "FAIL  the painter is not once in MacFolder.h, included by MSBDNativeWindowFinder.m ($c definition/colour line(s) in the status bar)"; n=$((n + 1)); fi

  body=$(fn "$M" "${F_FN[2]}")
  if fn "$M" "${F_FN[1]}" | grep -q 'DMDesktopDrawFolder(ctx.CGContext, side)' && [ "$(echo "$body" | grep -c 'DMFinderFolderPicture(side)')" = 2 ]; then
    [ -n "$q" ] || echo "PASS  MSBDNativeWindowFinder.m: DMFinderFolderPicture draws DMDesktopDrawFolder; DMFinderIcon gives it to folders and to apps' folders"
  else [ -n "$q" ] || echo "FAIL  MSBDNativeWindowFinder.m: DMFinderIcon does not use DMFinderFolderPicture for folders and apps' folders"; n=$((n + 1)); fi

  # (87: the desktop is its own unit, MSBDDesktopNotes.m, and reaches the painter through MSBDCoreDeskDrawFolder in the module: StatusBar.x has no copy)
  im=$(grep -n '^#import "MSBDNativeWindowFinder\.h"' "$X" | head -1 | cut -d: -f1); ide=$(grep -c '^#include "MacFolder\.h"' "$X")
  if [ -n "$im" ] && [ "$ide" = 0 ] && [ "$(grep -c '#import "MSBDNativeWindowFinder\.h"' "$X")" = 1 ] && grep -q '^MSBD_INTERNAL void MSBDCoreDeskDrawFolder(CGContextRef c, CGFloat s) { DMDesktopDrawFolder(c, s); }' "$M"; then
    [ -n "$q" ] || echo "PASS  StatusBar.x imports MSBDNativeWindowFinder.h once (line $im), includes no MacFolder.h; the desktop's MSBDCoreDeskDrawFolder sits in the module"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: MSBDNativeWindowFinder.h not imported once, or MacFolder.h included ($ide), or MSBDCoreDeskDrawFolder not in the module ($im)"; n=$((n + 1)); fi

  o=$(python3 -I - "$R" <<'EOF'
import sys
src = open('make-crashmap.py').read().rstrip()
assert src.endswith('main()'); g = {'__name__': 'mf'}; exec(compile(src[:-len('main()')], 'make-crashmap.py', 'exec'), g)
targets, images, rules, titles = g['load_rules'](sys.argv[1]); hits = [0] * len(rules); im = images['MacStatusBarCore']['target']
for name, fname in [('_DMDesktopDrawFolder', 'MacFolder.h'), ('_DMDesktopFolderFill', 'MacFolder.h'), ('_DMFinderFolderPicture', 'MSBDNativeWindowFinder.m'),
                    ('___DMFinderFolderPicture_block_invoke', 'MSBDNativeWindowFinder.m'), ('_DMFinderFolderPicture.cold.1', 'MSBDNativeWindowFinder.m'), ('_DMFinderIcon', 'MSBDNativeWindowFinder.m'),
                    ('-[DMDesktop dm_folderImage]', 'MSBDDesktopNotes.m'), ('___28-[DMDesktop dm_folderImage]_block_invoke', 'MSBDDesktopNotes.m'), ('_DMDesktopAppCornerIcon', 'MSBDDesktopNotes.m')]:
    print(g['classify']('MacStatusBarCore', name, fname, '', rules, im, hits), end=' ')
EOF
)
  if [ "$o" = "transparent transparent finder finder finder finder desktopIcons desktopIcons desktopIcons " ] && grep -qE '^static __attribute__\(\(noinline\)\) void DMDesktopDrawFolder\(' "$P"; then
    [ -n "$q" ] || echo "PASS  crashmap-rules.txt: the painter is passed over (its caller decides: Finder's picture Finder, the desktop's Desktop Icons); it stays out of line"
  else [ -n "$q" ] || echo "FAIL  crashmap-rules.txt / MSBDNativeWindowFinder.m: the painter's crashes are not its caller's, or it may be inlined away ($o)"; n=$((n + 1)); fi
  return $n
}

run() {   # $1 MSBDNativeWindowFinder.m, $2 Desktop.h, $3 StatusBar.x, $4 rules, $5 work dir, $6 quiet
  local M=$1 D=$2 X=$3 R=$4 d=$5 q=$6 out n=0 s r scen m11_o="$W/m11_base.o"
  mkdir -p "$d"
  [ -n "$(fn "$D" "$D_M")" ] || { echo "FAIL  $D: no \"$D_M\""; return 99; }
  fn "$D" "$D_M" > "$d/mf-desktop.inc"
  if [ "$M" != "$M0" ] || [ "$P" != "$P0" ]; then
    mkdir -p "$d/statusbar"; ln -s "$(cd ../common && pwd)" "$d/common"
    cp ../statusbar/MSBDNativeWindowFinder.h "$P" ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
    cp "$M" "$d/statusbar/MSBDNativeWindowFinder.m"
    clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  module did not build"; return 99; }
    m11_o="$d/m11.o"
  fi
  clang "${MFLAGS[@]}" -I"$d" "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" test-macfolder.m -o "$d/t" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$q" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; n=$((n + 1)); }
  scen=$("$d/t" list)
  for s in $scen; do
    [ -n "$q" ] || echo "-- $s"
    out=$("$d/t" "$s" 2>/dev/null); r=$?
    [ -n "$q" ] || echo "$out"
    [ $r -ge 128 ] && { [ -n "$q" ] || echo "FAIL  $s ended by signal $((r - 128))"; r=1; }
    n=$((n + $(echo "$out" | grep -c '^FAIL'))); [ $r != 0 ] && [ -z "$(echo "$out" | grep '^FAIL')" ] && n=$((n + 1))
  done
  [ -n "$q" ] || echo "-- site checks"
  sites "$M" "$D" "$X" "$R" "$q"; s=$?
  n=$((n + s)); [ $n -ge 99 ] && n=98
  return $n
}

run "$M0" "$D0" "$X0" "$R0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-macfolder: all pass" || echo "test-macfolder: FAILED ($rc check(s))"
if [ -z "$MF_MODULE_M$MF_DESKTOP_H$MF_SB_X$MF_RULES$MF_PICTURES" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {
    local d="$W/m$((++k))" M=$M0 D=$D0 X=$X0 R=$R0 c src
    mkdir -p "$d"
    P=$P0
    case $2 in finder) src=$M0; c="$d/MSBDNativeWindowFinder.m"; M=$c;; folder) src=$P0; c="$d/MacFolder.h"; P=$c;; desktop) src=$D0; c="$d/Desktop.h"; D=$c;;
               sbx) src=$X0; c="$d/StatusBar.x"; X=$c;; rules) src=$R0; c="$d/crashmap-rules.txt"; R=$c;; esac
    perl -0777 -pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$M" "$D" "$X" "$R" "$d/w" q; local n=$?; P=$P0
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  OLDSYM='[[UIImage systemImageNamed:\@"folder.fill" withConfiguration:cfg] imageWithTintColor:[UIColor colorWithRed:0.33 green:0.66 blue:0.96 alpha:1] renderingMode:UIImageRenderingModeAlwaysOriginal]'
  mtf "a plain folder back on iPadOS's folder.fill" finder "s/if \\(!it\\.locked\\) return DMFinderFolderPicture\\(side\\);/if (!it.locked) return $OLDSYM;/"
  mtf "an app's folder back on folder.fill" finder "s/UIImage \\*folder = DMFinderFolderPicture\\(side\\);/UIImage *folder = $OLDSYM;/"
  mtf "Finder's folder drawn again for every row (no cache)" finder 's/\n    UIImage \*hit = \[pictures objectForKey:\@\(side\)\]; if \(hit\) return hit;//'
  mtf "one picture kept for every side" finder 's/objectForKey:\@\(side\)\]; if \(hit\)/objectForKey:\@1]; if (hit)/; s/forKey:\@\(side\)\];\n    return made;/forKey:\@1];\n    return made;/'
  mtf "Finder's folder at 1x, not the screen's scale" finder 's/initWithSize:CGSizeMake\(side, side\)\];/initWithSize:CGSizeMake(side, side) format:({ UIGraphicsImageRendererFormat *f1 = [UIGraphicsImageRendererFormat preferredFormat]; f1.scale = 1; f1; })];/'
  mtf "a locked folder gets the macOS folder (not the lock)" finder 's/if \(!it\.locked\) return DMFinderFolderPicture\(side\);/return DMFinderFolderPicture(side);/'
  mtf "the app's icon where folder.fill had it (0.58 of the height)" finder 's/140\.75 \* k - a \/ 2\.0/folder.size.height * 0.58 - a \/ 2.0/'
  mtf "the app's icon less than half its size (40 of 256)" finder 's/a = 92\.0 \* k;/a = 40.0 * k;/'
  mtf "the app's icon drawn inset in its box" finder 's/\[app drawInRect:box\];/[app drawInRect:CGRectInset(box, a * 0.2, a * 0.2)];/'
  mtf "a copy of the painter in DMFinderFolderPicture" finder 's/\{ DMDesktopDrawFolder\(ctx\.CGContext, side\); \}/{ CGFloat k = side \/ 256.0; (void)(unsigned[]){ 0x41A2D6, 0x2F96D2, 0x007AC9 }; CGPathRef p = CGPathCreateWithRoundedRect(CGRectMake(26 * k, 68 * k, 209 * k, 145.5 * k), 12.5 * k, 12.5 * k, NULL); CGContextAddPath(ctx.CGContext, p); CGContextSetRGBFillColor(ctx.CGContext, 0.31, 0.71, 0.91, 1); CGContextFillPath(ctx.CGContext); CGPathRelease(p); }/'
  mtf "another blue on the front" folder 's/0x6CC9F6, 0x74CFFB, 0x70CDF9/0x6CC9F6, 0x40CFFB, 0x70CDF9/'
  mtf "the front panel shorter (another folder)" folder 's/CGRectMake\(26 \* k, 68 \* k, 209 \* k, 145\.5 \* k\)/CGRectMake(26 * k, 90 * k, 209 * k, 123.5 * k)/'
  mtf "the painter may be inlined away (noinline taken out)" folder 's/static __attribute__\(\(noinline\)\) void DMDesktopDrawFolder/static void DMDesktopDrawFolder/'
  mtf "the crash map without the painter's rule (Finder's file rule takes the desktop's crash)" rules 's/\nsym MacStatusBarCore \^_\*DMDesktop\(DrawFolder\|FolderFill\)\$ transparent//'
  mtf "the painter's rule after the desktop's (the desktop's wins)" rules 's/\n(sym MacStatusBarCore \^_\*DMDesktop\(DrawFolder\|FolderFill\)\$ transparent)((?:\n(?!sym MacStatusBarCore \^_\?DMDesktop\[A-Z\] )[^\n]*)*)(\nsym MacStatusBarCore \^_\?DMDesktop\[A-Z\] desktopIcons)/$2$3\n$1/'
  mtf "StatusBar.x includes MacFolder.h again (a second painter)" sbx 's/(#import "MSBDNativeWindowFinder\.h"[^\n]*\n)/$1#include "MacFolder.h"\n/'
  # E33: an app's icon from the small size where it is shown at 29 pt or less
  mtf "an app in the list asked at the Home Screen's size again (E33)" finder 's/MSBDAppIconImage\(bid, side, /MSBDAppIconImage(bid, 64.0, /'
  mtf "the icon on an app's folder sized by the folder, not by the box it is drawn in (E33)" finder 's/MSBDAppIconImage\(it\.appFolder, side \* 92\.0 \/ 256\.0, /MSBDAppIconImage(it.appFolder, side, /'
  mtf "the desktop draws its own copy again" desktop 's/(- \(UIImage \*\)dm_folderImage \{)/static void DMDesktopFolderFillCopy(void) { (void)(unsigned[]){ 0x41A2D6, 0x2F96D2, 0x007AC9 }; }\n$1/'
fi
exit $rc
