#!/bin/bash
# FEATURE: keyboard-pill
# Mac test of the Keyboard Button in Status Bar: pure Foundation + QuartzCore harness (runs on every macOS version and under ASan + UBSan)
# exercising the real cut functions from statusbar/MSBDWindowCore.x (DMScreenToNative, DMPillFilter, DMPillBarNeighbours, DMPlaceKeyboardPillIn,
# DMKeyboardHostIsWholeScreen, DMMeasureKeyboardHosts, DMPlaceKeyboardPill), appbridge/AppBridge.x (MABPillAdjustMenu, MABPillContainerDidMove),
# statusbar/MSBDCoreInit.x (tidyKeyboardPill pref read), and statusbar/macstatusbarprefs/MSBRootListController.m (Status Bar page filter),
# plus site checks and made-to-fail copies.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
M="$W/m07view.x"
fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1; print; next } f { print } f && /^[}]/ { exit }' "$1"; }
vars_and_in() {
  awk '
    index($0, "static const void *kPillMovedKey") == 1 { f = 1 }
    f { print; if (index($0, "static void DMPlaceKeyboardPillIn(") == 1) inside = 1; if (inside && /^}/) exit }' "$1"
}
extract() {   # $1 m07view.x, $2 dir to write kbp.inc into
  mkdir -p "$2"
  {
    fn "$1" 'static CGPoint DMScreenToNative(CGPoint s, long orientation, CGSize native) {'
    grep -F 'typedef struct { float m11' "$1" | head -1
    fn "$1" 'static id DMPillFilter(UIColor *color) {'
    vars_and_in "$1"
    fn "$1" 'static BOOL DMKeyboardHostIsWholeScreen(UIView *v) {'
    fn "$1" 'static CGFloat DMMeasureKeyboardHosts(CGFloat *barLevelOut, NSString **hostDebugOut, UIWindow **medusaOut, UIWindow **aerialOut, UIView **mwOut) {'
    fn "$1" 'static void DMPlaceKeyboardPill(void) {'
  } | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$2/kbp.inc"
  grep -q 'static CGPoint DMScreenToNative(' "$2/kbp.inc" \
    && grep -q 'static id DMPillFilter(' "$2/kbp.inc" \
    && grep -q 'static void DMPlaceKeyboardPillIn(' "$2/kbp.inc" \
    && grep -q 'static CGFloat DMMeasureKeyboardHosts(' "$2/kbp.inc" \
    && grep -q 'static void DMPlaceKeyboardPill(void)' "$2/kbp.inc"
}
extract_bridge() {   # $1 AppBridge.x, $2 dir to write bridge.inc into
  awk '
    index($0, "// ---- Keyboard Button in Status Bar: context menu under the moved button") == 1 { f = 1 }
    f && index($0, "// ---- END Keyboard Button in Status Bar") == 1 { exit }
    f { print }
  ' "$1" | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$2/bridge.inc"
  if ! grep -q 'MABPillAdjustMenu' "$2/bridge.inc"; then
    echo '/* (before the fix: no pill menu arbiter in AppBridge.x) */' > "$2/bridge.inc"
  fi
}
if [ -f ../common/KeyboardPillRule.h ]; then cp ../common/KeyboardPillRule.h "$W/KeyboardPillRule.h"; else : > "$W/KeyboardPillRule.h"; fi
extract "$M" "$W/inc" || { echo "FAIL  the pill code was not found in $M"; exit 1; }
extract_bridge ../appbridge/AppBridge.x "$W/inc"
cp "$W/KeyboardPillRule.h" "$W/inc/KeyboardPillRule.h"
awk '
  { lines[NR] = $0 }
  !start && index($0, "CFPreferencesCopyValue(CFSTR(\"tidyKeyboardPill\")") > 0 {
      for (i = NR; i >= 1; i--) if (lines[i] ~ /^    \{/) { start = i; break }
  }
  start && NR > start && $0 == "    }" { for (i = start; i <= NR; i++) print lines[i]; exit }
' ../statusbar/MSBDCoreInit.x | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$W/inc/prefs.inc"
grep -q 'tidyKeyboardPill' "$W/inc/prefs.inc" && grep -q 'gTidyKeyboardPill' "$W/inc/prefs.inc" || { echo "FAIL  the tidyKeyboardPill pref read was not found in MSBDCoreInit.x"; exit 1; }
awk 'index($0, "if ([self msb_rootPage] && !MSBDKeyboardPillOS(") > 0 { f = 1 } f { print } f && /^\t\t}$/ { exit }' ../statusbar/macstatusbarprefs/MSBRootListController.m \
  | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$W/inc/controller.inc"
if ! grep -q 'kMSBDKeyboardPillKey' "$W/inc/controller.inc"; then echo '/* (the code before the fix: no Keyboard Button filter in the page) */' > "$W/inc/controller.inc"; fi

build() {   # $1 inc dir, $2 binary, $3 extra flags, $4 quiet
  local d=$1 b=$2 x=$3 q=$4 extra=""
  grep -qF 'gPillMovedAny' "$d/kbp.inc" && extra="$extra -DHAVE_PILL_MOVED_ANY=1"
  grep -qF 'gPillMenuOpen' "$d/kbp.inc" && extra="$extra -DHAVE_PILL_MENU_STATE=1"
  grep -qF 'MABPillAdjustMenu' "$d/bridge.inc" && extra="$extra -DHAVE_MAB_PILL_MENU=1"
  clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I"$d" $extra \
        -framework Foundation -framework QuartzCore -framework CoreGraphics -o "$b" test-kbpill.m $x 2> "$b.cc.txt" || { [ -n "$q" ] || cat "$b.cc.txt"; return 1; }
  [ -s "$b.cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings:"; cat "$b.cc.txt"; }; return 1; }
  return 0
}
rc=0
build "$W/inc" "$W/t" "" "" || { echo "FAIL  the real code did not build"; exit 1; }
"$W/t" || rc=1
build "$W/inc" "$W/td" "-DDEBUG=1" "" || { echo "FAIL  the real code did not build with DEBUG"; exit 1; }
if "$W/td" > "$W/td.out" 2>&1; then echo "PASS  the same scenarios, DEBUG build"; else cat "$W/td.out"; echo "FAIL  the DEBUG build"; rc=1; fi
build "$W/inc" "$W/tsan" "-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer" "" || { echo "FAIL  the real code did not build with ASan+UBSan"; exit 1; }
if "$W/tsan" > "$W/tsan.out" 2>&1; then echo "PASS  the same scenarios, ASan + UBSan build"; else cat "$W/tsan.out"; echo "FAIL  the ASan + UBSan build"; rc=1; fi

echo "-- site checks"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
X=../statusbar/MSBDWindowCore.x; I=../statusbar/MSBDCoreInit.x; L=../statusbar/MSBDBarLayout.x; D=../statusbar/KeyboardDock.h; B=../appbridge/AppBridge.x
IN=$(fn "$M" 'static void DMPlaceKeyboardPillIn(UIView *pillWindow, BOOL screenSpace, BOOL hardwareKeyboard, CGFloat keyboardH) {')
MH=$(fn "$M" 'static CGFloat DMMeasureKeyboardHosts(CGFloat *barLevelOut, NSString **hostDebugOut, UIWindow **medusaOut, UIWindow **aerialOut, UIView **mwOut) {')
PL=$(fn "$M" 'static void DMPlaceKeyboardPill(void) {')
check "DMPlaceKeyboardPillIn reads the screen's real orientation (DMRealInterfaceOrientation), not SpringBoard's statusBarOrientation" \
  "printf '%s\n' \"\$IN\" | grep -qF 'long orientation = DMRealInterfaceOrientation();' && ! printf '%s\n' \"\$IN\" | grep -qF 'NSSelectorFromString(@\"statusBarOrientation\")'"
check "the move is gated by the one rule (common/KeyboardPillRule.h MSBDKeyboardPillOS: iPadOS 15 only, 16-18 out until proven)" \
  "grep -q '^#import \"../common/KeyboardPillRule.h\"' \$X && printf '%s\n' \"\$IN\" | grep -qF 'BOOL move = hardwareKeyboard && gTidyKeyboardPill && MSBDKeyboardPillOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion) && keyboardH < 1.0 && targetX > 0.0 && !pillWindow.hidden;' \
   && ! printf '%s\n' \"\$IN\" | grep -qE 'majorVersion < 16|majorVersion >= 16' && grep -qF 'static inline bool MSBDKeyboardPillOS(long major) { return major == 15; }' ../common/KeyboardPillRule.h"
check "DMPlaceKeyboardPillIn tracks per-window style signature (kPillStyleKey) so rotation, light/dark status bar, and menu-open transitions restyle the mask and tint" \
  "printf '%s\n' \"\$IN\" | grep -qF 'BOOL restyle = move && ![wantStyle isEqualToString:prevStyle];' \
   && printf '%s\n' \"\$IN\" | grep -qF 'objc_setAssociatedObject(pillWindow, kPillStyleKey, wantStyle, OBJC_ASSOCIATION_COPY_NONATOMIC);'"
check "DMMeasureKeyboardHosts restricts pill windows to the main screen (external displays untouched)" \
  "printf '%s\n' \"\$MH\" | grep -qF 'BOOL onMain = !w.screen || w.screen == mainScreen;' \
   && printf '%s\n' \"\$MH\" | grep -qF 'if ([wc isEqualToString:@\"SBMedusaHostedKeyboardWindow\"]) { if (onMain) medusa = w; continue; }'"
check "the pill still moves only in the three windows it did (SpringBoard's hosted keyboard window, Aerial's, MilkyWay4's)" \
  "printf '%s\n' \"\$PL\" | grep -qF 'if (medusa) DMPlaceKeyboardPillIn(medusa, NO, hardwareKeyboard, pillH);' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (aerialKeyboard) DMPlaceKeyboardPillIn(aerialKeyboard, YES, hardwareKeyboard, pillH);' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (milkyWayKeyboard) DMPlaceKeyboardPillIn(milkyWayKeyboard, NO, hardwareKeyboard, pillH);' \
   && [ \$(printf '%s\n' \"\$PL\" | grep -c 'DMPlaceKeyboardPillIn(') = 3 ]"
check "the 0.2 s tick rests with zero hardware-keyboard checks when switch is off, rests when on with no hardware keyboard, and still restores any moved pill after screen-off (gPillMovedAny)" \
  "printf '%s\n' \"\$PL\" | grep -qF 'BOOL rest = !gPillMovedAny && CACurrentMediaTime() - gPillMovedAt > 5.0 && !DMWindowWorkNeeded() && !DMTestFlag(\"/tmp/msb-kbcheck-always\");' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (rest && !gTidyKeyboardPill) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (rest && !hardwareKeyboard) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }' \
   && [ \$(printf '%s\n' \"\$PL\" | grep -c 'DMHardwareKeyboardAttached()') = 1 ]"
check "MSBDCoreInit.x reads the stored switch with the same rule: on unless switched off where offered (iPadOS 15), off everywhere else" \
  "grep -q '^#import \"../common/KeyboardPillRule.h\"' \$I && grep -qF 'gTidyKeyboardPill = MSBDKeyboardPillOn(tidy, TOSMajor());' \$W/inc/prefs.inc \
   && grep -qF 'BOOL tidy = YES;' \$W/inc/prefs.inc && grep -qF 'CFPreferencesCopyValue(CFSTR(\"tidyKeyboardPill\"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' \$W/inc/prefs.inc \
   && grep -qF 'static inline bool MSBDKeyboardPillOn(bool stored, long major) { return MSBDKeyboardPillOS(major) && stored; }' ../common/KeyboardPillRule.h"
check "KeyboardDock.h MSBDKeyboardPillMeasure counts another process's wide Predictive/Shortcut bar (remoteH >= kMSBDInputBarMinH) so it is never masked out" \
  "grep -qF 'return remoteH >= kMSBDInputBarMinH && remoteH > ownH ? remoteH : ownH;' \$D"
check "MSBDBarLayout.x records leftEnd on fg (@selector(dm_layoutLogoBody)) and MSBDWindowCore.x places the pill from live fg neighbour frames via MSBDKeyboardPillTargetX" \
  "grep -qF 'objc_setAssociatedObject(fg, @selector(dm_layoutLogoBody), @(rtl ? 0.0 : leftEnd), OBJC_ASSOCIATION_RETAIN_NONATOMIC);' \$L \
   && grep -qF 'DMPillBarNeighbours(' \$X && grep -qF 'MSBDKeyboardPillTargetX(' \$X"
check "SpringBoard + MacAppBridge coordinate the moved button's context menu with -1 notify token sentinels (valid token 0 safe on iPadOS 15) and type-checked runtime hooks" \
  "grep -qF '#include \"../common/KeyboardPillRule.h\"' \$B && grep -qF 'MABInstallKeyboardPillMenu15();' \$B \
   && grep -qF 'kCAFillRuleEvenOdd' \$X && ! grep -E 'Pill(Pos|Menu)Tok.*!= 0' \$X \$B"
[ $fails = 0 ] || rc=1

echo "-- made-to-fail copies (each must fail with exit 1 and >=1 FAIL line, never a crash)"
k=0
run_mtf() {   # $1 label, $2 inc dir
  local lbl="$1" d="$2" status=0 nfail=0
  if ! build "$d/inc" "$d/t" "" q; then echo "FAIL  made-to-fail copy \"$lbl\": did not build"; rc=1; return; fi
  "$d/t" > "$d/out.txt" 2>&1 || status=$?
  nfail=$(grep -c '^FAIL' "$d/out.txt" || true)
  if [ "$status" -eq 0 ]; then echo "FAIL  not caught: $lbl"; rc=1
  elif [ "$status" -ge 128 ]; then echo "FAIL  made-to-fail copy \"$lbl\": crashed with signal $((status - 128))"; rc=1
  elif [ "$nfail" -lt 1 ]; then echo "FAIL  made-to-fail copy \"$lbl\": exited $status with 0 FAIL lines"; rc=1
  else echo "PASS  caught: $lbl ($nfail check(s) fail)"; fi
}
mtf() {   # $1 label, $2 perl expression on m07view.x
  local d="$W/m$((++k))" perlexpr="$2"
  mkdir -p "$d/inc"
  perl -0777 -pe "$perlexpr" "$M" > "$d/m.x"
  if cmp -s "$d/m.x" "$M"; then echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; fi
  cp "$W/KeyboardPillRule.h" "$d/inc/KeyboardPillRule.h"; cp "$W/inc/prefs.inc" "$d/inc/prefs.inc"; cp "$W/inc/controller.inc" "$d/inc/controller.inc"; cp "$W/inc/bridge.inc" "$d/inc/bridge.inc"
  if ! extract "$d/m.x" "$d/inc"; then echo "FAIL  made-to-fail copy \"$1\": extract failed"; rc=1; return; fi
  run_mtf "$1" "$d"
}
mtf "orientation read back to statusBarOrientation" 's/long orientation = DMRealInterfaceOrientation\(\);/long orientation = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));/'
mtf "OS gate opened to every iPadOS (16-18 would move the pill)" 's/MSBDKeyboardPillOS\(\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion\) && keyboardH < 1\.0/1 \&\& keyboardH < 1.0/'
mtf "restyle style signature dropped (stale mask on rotation and stale tint on light/dark)" 's/BOOL restyle = move && !\[wantStyle isEqualToString:prevStyle\];/(void)prevStyle; BOOL restyle = NO;/'
mtf "main-screen check dropped in DMMeasureKeyboardHosts (external display collision)" 's/BOOL onMain = !w\.screen \|\| w\.screen == mainScreen;/(void)mainScreen; BOOL onMain = YES;/'
mtf "gPillMovedAny dropped from rest guard (stuck moved pill after screen-off + detach)" 's/BOOL rest = !gPillMovedAny && CACurrentMediaTime\(\)/BOOL rest = CACurrentMediaTime()/'
mtf "hardware-keyboard rest check dropped (walks at rest when ON with no keyboard)" 's/if \(rest && !hardwareKeyboard\) \{ gSoftKeyboardH = 0\.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; \}/if (0 \&\& !hardwareKeyboard) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }/'
mtf "hardware-keyboard read moved before switch-off rest return (extra 5 Hz calls when off)" 's/(if \(rest && !gTidyKeyboardPill\) \{[^\n]*)\n(    BOOL hardwareKeyboard = DMHardwareKeyboardAttached\(\);)/$2\n    $1/'
mtf "Defect 1 regression: DMPlaceKeyboardPill ignores remote 69 pt Predictive bar (masks Translate bar)" 's/CGFloat pillH = MSBDKeyboardPillMeasure\(keyboardH, remoteH\);/CGFloat pillH = (remoteH > 100.0 && remoteH > keyboardH) ? remoteH : keyboardH;/'
mtf "Defect 2 regression: DMPillBarNeighbours skips live fg subviews (overlaps companion orb)" 's/DMPillBarNeighbours\(&titlesEnd, &rightLeft\);/titlesEnd = 0.0; rightLeft = gStatusIconsLeft;/'
mtf "Defect 3 regression: DMPlaceKeyboardPillIn ignores open pill menu (clips menu in tiny glyph mask)" 's/BOOL menuOpen = move && gPillMenuOpen;/BOOL menuOpen = NO;/'
mtf "Defect 3 regression: SBMedusaHostedKeyboardWindow level guard skipped (UIStatusBarWindow swallows taps)" 's/DMPillSyncWindowLevel\(pillWindow, move, menuOpen\);/(void)menuOpen;/'
mtf "Defect 3 regression: SpringBoard raising medusa to 1058.2 above Spotlight overlay pulled back down to 1001.0" 's/if \(saved && ours && fabs\(w\.windowLevel - \[ours doubleValue\]\) > 0\.05\)/if (0)/'
{   # Defect 3 app-side regression: MacAppBridge scoping opened to normal app windows
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$d/inc/"
  perl -0777 -pe 's/if \(!MABContextMenuIsKeyboardPill\(container, input\)\) return NO;/if (0 \&\& !MABContextMenuIsKeyboardPill(container, input)) return NO;/' "$W/inc/bridge.inc" > "$d/inc/bridge.inc"
  if cmp -s "$d/inc/bridge.inc" "$W/inc/bridge.inc"; then echo "FAIL  made-to-fail copy \"MacAppBridge pill scoping dropped\": nothing changed"; rc=1
  else run_mtf "MacAppBridge pill scoping dropped" "$d"; fi
}
{   # pref read without the rule
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$d/inc/"
  perl -0777 -pe 's/MSBDKeyboardPillOn\(tidy, TOSMajor\(\)\)/tidy/' "$W/inc/prefs.inc" > "$d/inc/prefs.inc"
  if cmp -s "$d/inc/prefs.inc" "$W/inc/prefs.inc"; then echo "FAIL  made-to-fail copy \"pref read without the rule\": nothing changed"; rc=1
  else run_mtf "pref read without the rule" "$d"; fi
}
{   # page filter taken out
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/prefs.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/bridge.inc" "$d/inc/"
  echo '/* (the filter taken out) */' > "$d/inc/controller.inc"
  run_mtf "page filter taken out" "$d"
}
[ $rc = 0 ] && echo "test-kbpill: all pass" || echo "test-kbpill: FAILED"
exit $rc
