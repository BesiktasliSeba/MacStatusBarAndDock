#!/bin/bash
# FEATURE: finder-native
# test-findersecondary.sh: Direct-linked Mac Catalyst test of secondary click in Finder's windows (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${FS_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}; X0=${FS_SB_X:-../statusbar/MSBDInputRouter.x}; R0=crashmap-rules.txt
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

N_NOTE='__attribute__((noinline)) static void DMNativeNotePress(UIEvent *e) {'
F_INIT='- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {'

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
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
clang "${MFLAGS[@]}" -O0 -c test-findersecondary.m -o "$W/test.o"

run() {   # $1 MSBDNativeWindowFinder.m, $2 StatusBar.x, $3 work dir, $4 quiet
  local M=$1 X=$2 d=$3 q=$4 out n=0 s=0 init hook m11_o="$W/m11_base.o"
  mkdir -p "$d"
  init=$(awk '/^@implementation DMFinderWindow \{/{w=1} w && index($0, "'"$F_INIT"'") == 1 {f=1} f {print} f && /^}/ {exit}' "$M")
  [ -n "$init" ] || { echo "FAIL  $M: no Finder window init"; return 99; }
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  ck "MSBDNativeWindowFinder.m Finder init: the list and the icons each have a context menu interaction with the window as its delegate" \
     "printf '%s\n' \"\$init\" | awk '/for \\(UIView \\*v in @\\[_list, _grid\\]\\)/{l=NR} l&&NR<=l+1&&/addInteraction:\\[\\[UIContextMenuInteraction alloc\\] initWithDelegate:self\\]/{print \"ok\"; exit}' | grep -q ok"
  ck "  ... and so has the sidebar (a drive's menu on a secondary click comes through it)" \
     "printf '%s\n' \"\$init\" | grep -qF '[_sidebar addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];'"
  ck "MSBDNativeWindowFinder.m: no tap set to the secondary button is left and no menu action of one" \
     "! grep -q 'buttonMaskRequired = UIEventButtonMaskSecondary' \"$M\" && ! grep -q 'dm_secondaryClick:\\|dm_sideSecondaryClick:' \"$M\""
  hook=$(awk '/^%group DMNativeHooks/{g=1} g&&/^- \(void\)sendEvent:\(UIEvent \*\)event \{/{f=1} f{print} f&&/^}/{exit}' "$X")
  ck "StatusBar.x: SpringBoard's -sendEvent: notes each press on the layer before UIKit handles it" \
     "printf '%s\n' \"\$hook\" | awk '/^    if \\(event.type == UIEventTypeTouches && gNativeLayer && !gNativeLayer.hidden\\) DMNativeNotePress\\(event\\);/{a=NR} /^    %orig;/{b=NR} END{exit !(a && b > a)}'"
  ck "MSBDNativeWindowFinder.m: the press note is a function of its own (noinline)" \
     "grep -qF '$N_NOTE' \"$M\""
  local re; re=$(awk '$1 == "sym" && $2 == "MacStatusBarCore" && $4 == "finder" && index($3, "DM(Finder|Native") {print $3; exit}' "$R0")
  ck "crashmap-rules.txt: DMNativeNotePress and DMNativeTakeSecondaryPress fall under Finder's rule (${re:-none found})" \
     "[ -n \"\$re\" ] && echo _DMNativeNotePress | grep -qE \"\$re\" && echo _DMNativeTakeSecondaryPress | grep -qE \"\$re\""
  if [ "$M" != "$M0" ]; then
    mkdir -p "$d/statusbar"; ln -s "$(cd ../common && pwd)" "$d/common"
    cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
    cp "$M" "$d/statusbar/MSBDNativeWindowFinder.m"
    clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    m11_o="$d/m11.o"
  fi
  clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" "$W/test.o" -o "$d/t" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  link failed"; return 99; }
  out=$("$d/t"); n=$?
  [ -n "$q" ] || echo "$out"
  return $((n + s))
}

run "$M0" "$X0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-findersecondary: all checks pass" || echo "test-findersecondary: $rc check(s) FAILED"
if [ -z "$FS_MODULE_M$FS_SB_X" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0; bad=0
  mtf() {
    local d="$W/m$((++k))" M=$M0 X=$X0 c src
    mkdir -p "$d"
    case $2 in nw|fh) src=$M0; c="$d/MSBDNativeWindowFinder.m"; M=$c;; sbx) src=$X0; c="$d/StatusBar.x"; X=$c;; esac
    perl -0pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; bad=1; return; }
    run "$M" "$X" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1"; bad=1; fi
  }
  mtf "UIKit's ask for a secondary click answered with nothing again" fh 's/if \(!_menuByHold\) \{ \[self dm_secondaryClickIn:cmi\.view at:loc\]; return nil; \}/if (!_menuByHold) return nil;/'
  mtf "the sidebar without its context menu interaction" fh 's/\n        \[_sidebar addInteraction:\[\[UIContextMenuInteraction alloc\] initWithDelegate:self\]\];//'
  mtf "SpringBoard's -sendEvent: no longer notes the press" sbx 's/\n    if \(event\.type == UIEventTypeTouches && gNativeLayer && !gNativeLayer\.hidden\) DMNativeNotePress\(event\);[^\n]*//'
  mtf "the press note inlined into the hook" nw 's/__attribute__\(\(noinline\)\) static void DMNativeNotePress/static void DMNativeNotePress/'
  mtf "a press taken whatever its buttons" nw 's/ \|\| !\(gNativePressButtons & UIEventButtonMaskSecondary\)\) return NO;/) return NO;/'
  mtf "a press taken again at every ask" nw 's/\n    gNativePressTaken = YES;\n/\n/'
  mtf "a new press keeps the last one's take" nw 's/ gNativePressButtons = b; gNativePressTaken = NO;/ gNativePressButtons = b;/'
  mtf "a press that is over still taken" nw 's/\n    if \(t\.phase == UITouchPhaseEnded \|\| t\.phase == UITouchPhaseCancelled\) return NO;//'
  mtf "a press in another view taken" nw 's/    if \(!inside\) return NO;\n/    (void)inside;\n/'
  mtf "a touch in another window noted as the layer's press" nw 's/ \|\| !gNativeLayer \|\| t\.window != gNativeLayer\) continue;/) continue;/'
  mtf "the clicked item not selected first" fh 's/\n    if \(it && !\[self dm_isSelected:it\]\) \[self dm_setSelection:\@\[it\.path\] anchor:it\.path\];//'
  mtf "the held item looked up by its place again (up to 1.9.5.3)" fh 's/if \(path\) for \(DMFinderItem \*x in _items\) if \(\[x\.path isEqualToString:path\]\) \{ held = x; break; \}/held = [self itemAt:loc in:v]; path = nil;/'
  mtf "a held item that is gone gets the folder's menu" fh 's/\n    if \(path && !held\) \{[^\n]*//'
  mtf "the drive's menu not opened from the sidebar" fh 's/\[s dm_sideMenuForDrive:root at:sp\]; \}\);/(void)root; });/'
  mtf "a click in the name being edited taken as Finder's" fh 's/\n    if \(_renameField && CGRectContainsPoint\(_renameField\.frame, loc\)\) return;[^\n]*//'
  mtf "the rename not ended by a secondary click elsewhere" fh 's/\n    \[self dm_endRename:YES\];   \/\/ \(elsewhere:[^\n]*//'
  mtf "the menu opened even for a place in the sidebar that has none" fh 's/if \(!\[row\[\@"drive"\] boolValue\]\) return;   \/\/ \(the other places have no menu of their own, as with a hold\)\n        //; s/(NSDictionary \*d = DMFinderDriveInfo\(root\);)\n    if \(!d\) return;/$1/'
  [ $bad = 0 ] || rc=1
fi
exit $rc
