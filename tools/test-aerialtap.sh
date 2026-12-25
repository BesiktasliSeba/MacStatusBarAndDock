#!/bin/bash
# test-aerialtap.sh: Aerial's switch, off for the length of a tap, comes back when SpringBoard ends in the middle of it (common/AerialTap.h, test-aerialtap.c);
# the six taps that do it and the start that mends it; made-to-fail copies. Settings of the test's own, taken away at the end.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); D=com.besiktasliseba.msbd.test.aerialtap.$$; rc=0
trap 'defaults delete "$D" 2>/dev/null; rm -f "$HOME/Library/Preferences/$D.plist"; rm -rf "${W:?}"' EXIT
build() { mkdir -p "$W/$2/tools" "$W/$2/common"; cp test-aerialtap.c "$W/$2/tools/"; cp "$1" "$W/$2/common/AerialTap.h"
  clang -O1 -Wall -Werror -Wno-unused-function -DMSBD_AERIAL_TAP_DOMAIN="\"$D\"" -framework CoreFoundation -o "$W/$2/t" "$W/$2/tools/test-aerialtap.c" 2> "$W/cc.txt"; }
rows() {   # $1 the program: prints PASS / FAIL, rc 0 when all pass
  local t=$1 f=0
  row() { if [ "$2" = "$3" ]; then echo "PASS  $1"; else echo "FAIL  $1 ($2)"; f=1; fi; }
  "$t" none; row "a start that finds nothing changes nothing" "$("$t" start)" "mended 0 on -1"
  "$t" on; row "a tap: off during it, on after it" "$("$t" tap)" "during 0 after 1"
  row "  ... the next start has nothing to mend" "$("$t" start)" "mended 0 on 1"
  "$t" tapdies 2>/dev/null; row "SpringBoard ends in the middle of a tap: the next start puts it on again" "$("$t" start)" "mended 1 on 1"
  row "  ... once" "$("$t" start)" "mended 0 on 1"
  "$t" off; row "a switch the user turned off stays off" "$("$t" start)" "mended 0 on 0"
  "$t" none; return $f
}
echo "== the rules"
build ../common/AerialTap.h new || { cat "$W/cc.txt"; echo "FAIL  does not build"; exit 1; }
rows "$W/new/t" 2>/dev/null || rc=1
echo "== the sites"
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
S=$(ls ../statusbar/*.x ../statusbar/*.m)
site "all six taps go through it, the tap itself in between" \
  "[ \"\$(cat $(echo $S) | awk '/^ *MSBDAerialTapBegins\\(\\);\$/{b=NR} /^ *(%orig|o_IconTap17\\(self, _cmd, flags\\));\$/{o=NR} /^ *MSBDAerialTapEnds\\(\\);\$/{if (o == NR - 1 && b == NR - 2) n++; e++} END{print n, e}')\" = '6 6' ]"
site "nothing else turns that switch off (but the first run, and the user's own row)" "[ \"\$(cat $(echo $S) | grep -c '\"AerialEnabled\"), kCFBooleanFalse')\" = 1 ]"
site "the start mends it before it reads it" "awk '/MSBDAerialTapMend\\(\\)/&&!a{a=NR} /GetAppBooleanValue\\(CFSTR\\(\"AerialEnabled\"\\)/{b=NR} END{exit !(a && b && a < b)}' ../statusbar/MSBDCoreInit.x"
site "  ... also with Mac Status Bar off or the stock status bar, before either ends the start" \
  "awk '/^%ctor \\{/{c=NR} c&&/MSBDAerialTapMend\\(\\)/{a=NR} c&&/CFSTR\\(\"tweakEnabled\"\\)/{b=NR} c&&/^    if \\(gStockBar\\) \\{/{s=NR} END{exit !(a && b && s && a < b && b < s)}' ../statusbar/MSBDCoreInit.x"
# an app tapped on another display (1.9.5.2): the rule itself, cut out of statusbar/MSBDLegacyEngines.x, over every combination
L=../statusbar/MSBDLegacyEngines.x
there() {   # $1 the source: prints the combinations (switch, display, a window here, one on another desktop) that go the way of the display
  mkdir -p "$W/el"; { echo '#import <Foundation/Foundation.h>'; echo '@interface UIView : NSObject'; echo '@end'; echo '@implementation UIView'; echo '@end'
    echo 'static int b[4]; static BOOL DMAerialToggleOn(void) { return b[0]; } static id DMExternalScreenOf(UIView *v) { return b[1] ? v : nil; } static BOOL DMHasWindowFor(NSString *s) { return b[2]; } static BOOL DMMSWWindowElsewhere(NSString *s) { return b[3]; }'
    awk '/^__attribute__\(\(visibility\("hidden"\)\)\) BOOL MSBDAerialTapElsewhere\(/{f=1} f{print} f&&/^}/{exit}' "$1"
    echo 'int main(void) { @autoreleasepool { UIView *v = [UIView new]; for (int i = 0; i < 16; i++) { for (int k = 0; k < 4; k++) b[k] = i >> k & 1; if (MSBDAerialTapElsewhere(v, @"com.example.app")) printf("%d%d%d%d ", b[0], b[1], b[2], b[3]); if (MSBDAerialTapElsewhere(v, nil)) printf("nil "); } } return 0; }'; } > "$W/el/t.m"
  clang -fobjc-arc -framework Foundation -o "$W/el/t" "$W/el/t.m" 2> "$W/cc.txt" && "$W/el/t"; }
site "an app without a window, tapped on another display: Aerial's switch is seen as off, in no other case" "[ \"\$(there $L)\" = '1100 ' ]"
site "  ... iPadOS 16: asked before anything of ours or Aerial's acts on the tap; its app tap goes to SpringBoard and nothing follows" \
  "awk '/^%group AerialSpringBoard/{g=1} g&&/MSBDAerialTapElsewhere\\(\\(UIView \\*\\)self, tapped\\)\\) \\{/{e=NR} g&&/NSString \\*bundleID = tapped;/&&!t{t=NR} g&&e&&!r&&/^        return;/{r=NR} END{exit !(e && t && r && e < r && r < t)}' $L"
site "  ... iPadOS 17 and later: the same" "grep -qF 'DMAerialToggleOn()) || MSBDAerialTapElsewhere((UIView *)self, DMIconViewApp(self))) {' ../statusbar/MSBDInputRouter.x"
echo "== made-to-fail copies"
for m in 's/ && DMExternalScreenOf(iconView) != nil//' 's/ && !DMHasWindowFor(bundleID)//' 's/ && !DMMSWWindowElsewhere(bundleID)//' 's/return bundleID.length && DMAerialToggleOn() && /return bundleID.length \&\& /'; do
  sed "/^    return bundleID.length && DMAerialToggleOn/$m" $L > "$W/L.x"
  if cmp -s $L "$W/L.x"; then echo "FAIL  made-to-fail: the line is not there: $m"; rc=1; elif [ "$(there "$W/L.x")" = '1100 ' ]; then echo "FAIL  made-to-fail: not caught: $m"; rc=1; else echo "PASS  caught: $m"; fi
done
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" ../common/AerialTap.h > "$W/bad.h"
  if cmp -s ../common/AerialTap.h "$W/bad.h"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.h" "b$n"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if rows "$W/b$n/t" > "$W/bad.txt" 2>/dev/null; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "no mark (1.9.5)" '/MSBD_AERIAL_TAP_MARK\), kCFBooleanTrue/d'
bad "the mark stays after the tap" '/MSBD_AERIAL_TAP_MARK\), NULL/d'
bad "the switch is not off during the tap" 's/"AerialEnabled"\), kCFBooleanFalse/"AerialEnabled"), kCFBooleanTrue/'
bad "every start puts the switch on" 's/^    if \(!mark\) return 0;/    if (!mark) { MSBDAerialTapEnds(); return 0; }/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-aerialtap: PASS" || echo "test-aerialtap: FAIL"
exit $rc
