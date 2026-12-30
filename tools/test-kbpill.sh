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
extract_bridge() {   # $1 AppBridge.x, $2 dir to write bridge.inc and bridge16.inc into
  awk '
    index($0, "// ---- Keyboard Button in Status Bar: context menu under the moved button") == 1 { f = 1 }
    f && index($0, "// ---- END Keyboard Button in Status Bar ----") == 1 { exit }
    f { print }
  ' "$1" | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$2/bridge.inc"
  if ! grep -q 'MABPillAdjustMenu' "$2/bridge.inc"; then
    echo '/* (before the fix: no pill menu arbiter in AppBridge.x) */' > "$2/bridge.inc"
  fi
  awk '
    index($0, "// ---- Keyboard Button in Status Bar: app-side assistant bar move (iPadOS 16-18)") == 1 { f = 1 }
    f && index($0, "// ---- END Keyboard Button in Status Bar 16-18 ----") == 1 { exit }
    f { print }
  ' "$1" | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' > "$2/bridge16.inc"
  if ! grep -q 'MABPill16Sync' "$2/bridge16.inc"; then
    echo '/* (before the fix: no 16-18 pill bridge in AppBridge.x) */' > "$2/bridge16.inc"
  fi
}
extract_bar16() {   # $1 MSBDBarLayout.x, $2 dir to write bar16.inc into
  awk '
    index($0, "// ---- Keyboard Button in Status Bar (iPadOS 16-18): status-bar buttons & state") == 1 { f = 1 }
    f && index($0, "// ---- END Keyboard Button in Status Bar 16-18 ----") == 1 { exit }
    f { print }
  ' "$1" | sed -e 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/TOSMajor()/g' -e 's/MSBD_MENU_BAR_SHARED /static /g' > "$2/bar16.inc"
  if ! grep -q 'DMPill16LayoutBar' "$2/bar16.inc"; then
    echo '/* (before the fix: no 16-18 status-bar pill layout in MSBDBarLayout.x) */' > "$2/bar16.inc"
  fi
}
if [ -f ../common/KeyboardPillRule.h ]; then cp ../common/KeyboardPillRule.h "$W/KeyboardPillRule.h"; else : > "$W/KeyboardPillRule.h"; fi
extract "$M" "$W/inc" || { echo "FAIL  the pill code was not found in $M"; exit 1; }
extract_bridge ../appbridge/AppBridge.x "$W/inc"
extract_bar16 ../statusbar/MSBDBarLayout.x "$W/inc"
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
  grep -qF 'MABPill16Sync' "$d/bridge16.inc" && extra="$extra -DHAVE_MAB_PILL16=1"
  grep -qF 'DMPill16LayoutBar' "$d/bar16.inc" && extra="$extra -DHAVE_BAR_PILL16=1"
  grep -qF 'DMPill16Publish(void)' "$d/bar16.inc" && extra="$extra -DHAVE_PILL16_PUBLISH=1"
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
check "the 15 hosted-window move is gated by MSBDKeyboardPillWindowMoveOS (iPadOS 15 only), while MSBDKeyboardPillOS offers the feature across 15-18" \
  "grep -q '^#import \"../common/KeyboardPillRule.h\"' \$X && printf '%s\n' \"\$IN\" | grep -qF 'BOOL move = hardwareKeyboard && gTidyKeyboardPill && MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion) && keyboardH < 1.0 && targetX > 0.0 && !pillWindow.hidden;' \
   && ! printf '%s\n' \"\$IN\" | grep -qE 'majorVersion < 16|majorVersion >= 16' && grep -qF 'static inline bool MSBDKeyboardPillOS(long major) { return major >= 15 && major <= 18; }' ../common/KeyboardPillRule.h \
   && grep -qF 'static inline bool MSBDKeyboardPillWindowMoveOS(long major) { return major == 15; }' ../common/KeyboardPillRule.h"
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
check "the 0.2 s tick rests with zero hardware-keyboard checks when 15 window-move is inactive (switch off or iPadOS 16-18), rests on 15 when on with no hardware keyboard, and still restores any moved pill after screen-off (gPillMovedAny)" \
  "printf '%s\n' \"\$PL\" | grep -qF 'BOOL rest = !gPillMovedAny && CACurrentMediaTime() - gPillMovedAt > 5.0 && !DMWindowWorkNeeded() && !DMTestFlag(\"/tmp/msb-kbcheck-always\");' \
   && printf '%s\n' \"\$PL\" | grep -qF 'BOOL pill15 = gTidyKeyboardPill && MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (rest && !pill15) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (rest && !hardwareKeyboard) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }' \
   && [ \$(printf '%s\n' \"\$PL\" | grep -c 'DMHardwareKeyboardAttached()') = 1 ]"
check "MSBDCoreInit.x reads the stored switch with the same rule: on unless switched off across iPadOS 15-18, off outside 15-18" \
  "grep -q '^#import \"../common/KeyboardPillRule.h\"' \$I && grep -qF 'gTidyKeyboardPill = MSBDKeyboardPillOn(tidy, TOSMajor());' \$W/inc/prefs.inc \
   && grep -qF 'BOOL tidy = YES;' \$W/inc/prefs.inc && grep -qF 'CFPreferencesCopyValue(CFSTR(\"tidyKeyboardPill\"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' \$W/inc/prefs.inc \
   && grep -qF 'static inline bool MSBDKeyboardPillOn(bool stored, long major) { return MSBDKeyboardPillOS(major) && stored; }' ../common/KeyboardPillRule.h"
check "KeyboardDock.h MSBDKeyboardPillMeasure counts another process's wide Predictive/Shortcut bar (remoteH >= kMSBDInputBarMinH) so it is never masked out" \
  "grep -qF 'return remoteH >= kMSBDInputBarMinH && remoteH > ownH ? remoteH : ownH;' \$D"
check "MSBDBarLayout.x records leftEnd on fg (@selector(dm_layoutLogoBody)), MSBDWindowCore.x places the 15 pill via MSBDKeyboardPillTargetX, and MSBDBarLayout.x places the 16-18 status-bar buttons via MSBDKeyboardPill16BarLayoutClear" \
  "grep -qF 'objc_setAssociatedObject(fg, @selector(dm_layoutLogoBody), @(rtl ? 0.0 : leftEnd), OBJC_ASSOCIATION_RETAIN_NONATOMIC);' \$L \
   && grep -qF 'DMPillBarNeighbours(' \$X && grep -qF 'MSBDKeyboardPillTargetX(' \$X \
   && grep -qF 'MSBDKeyboardPill16BarLayoutClear(' \$L && grep -qF 'DMPill16SetNotches(pillNotch.n, pillNotch.lo, pillNotch.hi);' \$L"
check "382f: the 16-18 buttons go by the status icons' start in the bar's leading coordinates (either direction), keep clear of drawn views only (never the status bar's brightness probes), and are drawn right-to-left too" \
  "grep -qF 'gPill16IconsLead = left < CGFLOAT_MAX && fg.window && !fg.window.hidden && fg.bounds.size.width > 300.0 ? left : 0.0;' \$L && grep -qF 'k, gPill16IconsLead, leftEnd, pillMatch);' \$L && ! grep -qF 'DMPill16RightNeighbourLeft' \$L \
   && grep -qF 'if (lumaCls && [v isKindOfClass:lumaCls]) continue;' \$W/inc/bar16.inc && grep -qF 'objc_getClass(\"_UILumaTrackingBackdropView\")' \$W/inc/bar16.inc \
   && grep -qF 'BOOL want = !isTV && !locked && activeAppMatches' \$W/inc/bar16.inc && grep -qF 'viewHi[i] > kbX - gap' ../common/KeyboardPillRule.h"
check "SpringBoard + MacAppBridge coordinate 15 context menu and 16-18 assistant-bar move with -1 notify token sentinels, MSBDABChanKeyboardPill scene actions, and zero layout/frame/hidden mutations on keyboard views" \
  "grep -qF '#include \"../common/KeyboardPillRule.h\"' \$B && grep -qF 'MABInstallKeyboardPillMenu15();' \$B && grep -qF 'MABInstallKeyboardPill16();' \$B \
   && grep -qF 'kCAFillRuleEvenOdd' \$X && ! grep -E 'Pill(Pos|Menu|16.*Tok).*!= 0' \$X \$B \$L \
   && ! grep -E '\.(frame|bounds|hidden)\s*=' \$W/inc/bridge16.inc"
check "the bar names the app it shows the button for after every layout (-dm_layoutLogo, whichever way out) and in the watcher's tick, counts it only if that layout placed it, and no bar speaks for itself" \
  "awk 'index(\$0, \"- (void)dm_layoutLogo {\") == 1 { f = 1 } f { print } f && /^}/ { exit }' \$L | tr -d '\n' \
   | grep -q 'kPill16KBIconKey)).tag = 0;.*dm_layoutLogoBody.*    DMPill16Publish();' \
   && grep -q '^    DMPill16Publish();' \$I && ! grep -q 'DMPill16PublishSwitch\|BarHasRoom\|barHasRoom' \$L \$B ../common/KeyboardPillRule.h \
   && [ \$(grep -c 'notify_set_state(gPill16SwitchTok' \$L) = 1 ]"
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
  cp "$W/KeyboardPillRule.h" "$d/inc/KeyboardPillRule.h"; cp "$W/inc/prefs.inc" "$d/inc/prefs.inc"; cp "$W/inc/controller.inc" "$d/inc/controller.inc"; cp "$W/inc/bridge.inc" "$d/inc/bridge.inc"; cp "$W/inc/bridge16.inc" "$d/inc/bridge16.inc"; cp "$W/inc/bar16.inc" "$d/inc/bar16.inc"
  if ! extract "$d/m.x" "$d/inc"; then echo "FAIL  made-to-fail copy \"$1\": extract failed"; rc=1; return; fi
  run_mtf "$1" "$d"
}
mtf "orientation read back to statusBarOrientation" 's/long orientation = DMRealInterfaceOrientation\(\);/long orientation = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));/'
mtf "the pill rises over every system overlay (701)" 's/ && \[NSStringFromClass\(\[w\.rootViewController class\]\) isEqualToString:@"SBSpotlightTransientOverlayViewController"\]\) gPillTransientFloor/) gPillTransientFloor/'
mtf "15 window-move OS gate opened to every iPadOS (16-18 would scale hosted keyboard window)" 's/MSBDKeyboardPillWindowMoveOS\(\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion\) && keyboardH < 1\.0/1 \&\& keyboardH < 1.0/'
mtf "restyle style signature dropped (stale mask on rotation and stale tint on light/dark)" 's/BOOL restyle = move && !\[wantStyle isEqualToString:prevStyle\];/(void)prevStyle; BOOL restyle = NO;/'
mtf "main-screen check dropped in DMMeasureKeyboardHosts (external display collision)" 's/BOOL onMain = !w\.screen \|\| w\.screen == mainScreen;/(void)mainScreen; BOOL onMain = YES;/'
mtf "gPillMovedAny dropped from rest guard (stuck moved pill after screen-off + detach)" 's/BOOL rest = !gPillMovedAny && CACurrentMediaTime\(\)/BOOL rest = CACurrentMediaTime()/'
mtf "hardware-keyboard rest check dropped (walks at rest when ON with no keyboard)" 's/if \(rest && !hardwareKeyboard\) \{ gSoftKeyboardH = 0\.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; \}/if (0 \&\& !hardwareKeyboard) { gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return; }/'
mtf "hardware-keyboard read moved before switch-off rest return (extra 5 Hz calls on 16-18 or when off)" 's/(if \(rest && !pill15\) \{[^\n]*)\n(    BOOL hardwareKeyboard = DMHardwareKeyboardAttached\(\);)/$2\n    $1/'
mtf "Defect 1 regression: DMPlaceKeyboardPill ignores remote 69 pt Predictive bar (masks Translate bar)" 's/CGFloat pillH = MSBDKeyboardPillMeasure\(keyboardH, remoteH\);/CGFloat pillH = (remoteH > 100.0 && remoteH > keyboardH) ? remoteH : keyboardH;/'
mtf "Defect 2 regression: DMPillBarNeighbours skips live fg subviews (overlaps companion orb)" 's/DMPillBarNeighbours\(&titlesEnd, &rightLeft\);/titlesEnd = 0.0; rightLeft = gStatusIconsLeft;/'
mtf "Defect 3 regression: DMPlaceKeyboardPillIn ignores open pill menu (clips menu in tiny glyph mask)" 's/BOOL menuOpen = move && gPillMenuOpen;/BOOL menuOpen = NO;/'
mtf "Defect 3 regression: SBMedusaHostedKeyboardWindow level guard skipped (UIStatusBarWindow swallows taps)" 's/DMPillSyncWindowLevel\(pillWindow, move, menuOpen\);/(void)menuOpen;/'
mtf "Defect 3 regression: SpringBoard raising medusa to 1058.2 above Spotlight overlay pulled back down to 1001.0" 's/if \(saved && ours && fabs\(w\.windowLevel - \[ours doubleValue\]\) > 0\.05\)/if (0)/'
mtf "1089: one look decides the button's place again" 's/if \(!MSBDKeyboardPillInBar\(&gPillPlace, pillH, gPillMenuOpen, front, CACurrentMediaTime\(\)\)\) pillH = MAX\(pillH, 1\.0\);/(void)front;/'
mtf "1089: a bar that comes flies down from the menu bar" 's/ \|\| \(!move && keyboardH >= 1\.0 && !DMTestFlag\("\/tmp\/msb-pillplace-old"\)\);/;/'
mtf "1089: no room for one look sends the button down" 's/    if \(!DMTestFlag\("\/tmp\/msb-pillroom-old"\)\) targetX = MSBDKeyboardPillHeldX\([^\n]*\n//'
mtf "a keyboard attached again finds the old place (1117, 7)" 's/    if \(!hardwareKeyboard\) gPillPlace\.x = 0\.0;[^\n]*\n//'
mtf "1089: the switch turned off leaves the wait behind" 's/if \(!pill15 \|\| !hardwareKeyboard \|\| DMTestFlag\("\/tmp\/msb-pillplace-old"\)\) gPillPlace\.out = 0;/if (!pill15 || !hardwareKeyboard || DMTestFlag("\/tmp\/msb-pillplace-old")) (void)0;/'
{   # 1089, the app's side: the menu of the button at the bottom is told to nobody (the button would go up with the menu open)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/        MABPillMenuSetOpen\(YES\);\n        return NO;/        return NO;/' "$W/inc/bridge.inc" > "$d/inc/bridge.inc"
  if cmp -s "$d/inc/bridge.inc" "$W/inc/bridge.inc"; then echo "FAIL  made-to-fail copy \"1089 the menu at the bottom is told to nobody\": nothing changed"; rc=1
  else run_mtf "1089: the menu at the bottom is told to nobody" "$d"; fi
}
{   # Defect 3 app-side regression: MacAppBridge scoping opened to normal app windows
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(!MABContextMenuIsKeyboardPill\(container, input\)\) return NO;/if (0 \&\& !MABContextMenuIsKeyboardPill(container, input)) return NO;/' "$W/inc/bridge.inc" > "$d/inc/bridge.inc"
  if cmp -s "$d/inc/bridge.inc" "$W/inc/bridge.inc"; then echo "FAIL  made-to-fail copy \"MacAppBridge pill scoping dropped\": nothing changed"; rc=1
  else run_mtf "MacAppBridge pill scoping dropped" "$d"; fi
}
{   # GH #28 regression: Pinyin active candidate UI kept suppressed (hides Chinese candidates)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/(BOOL suppress = MSBDKeyboardPill16ShouldSuppress\([^;]*), candActive \? true : false\);/$1, candActive \&\& false);/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"Pinyin candidate bar un-fade dropped\": nothing changed"; rc=1
  else run_mtf "Pinyin candidate bar un-fade dropped" "$d"; fi
}
{   # full SWKB regression: full software keyboard suppressed with pill
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/BOOL fullKB = !minimized \|\| visKBH >= 110\.0;/BOOL fullKB = NO; (void)minimized; (void)visKBH;/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"full software keyboard guard dropped\": nothing changed"; rc=1
  else run_mtf "full software keyboard guard dropped" "$d"; fi
}
{   # UIWindowScene public .windows excludes internal UITextEffectsWindow on real UIKit
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/MABPill16WindowsInScene\(ws\)/ws.windows/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"internal UITextEffectsWindow omitted when _allWindows dropped\": nothing changed"; rc=1
  else run_mtf "internal UITextEffectsWindow omitted when _allWindows dropped" "$d"; fi
}
{   # UIKit -[UIView alpha] reads self.layer.opacity: using raw v.alpha instead of saved effective alpha drops kbpill16 on 2nd sync and sticks at 0
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(MABPill16IsSuppressed\(v\)\) \{/if (0 \&\& MABPill16IsSuppressed(v)) {/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"saved pre-suppression opacity ignored (UIView.alpha == layer.opacity oscillation)\": nothing changed"; rc=1
  else run_mtf "saved pre-suppression opacity ignored (UIView.alpha == layer.opacity oscillation)" "$d"; fi
}
{   # CABackdropLayer / UICABackdropLayer inside TUIInputAssistantBackdropView left enabled while suppressed (ghost rim in CARenderServer)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(!layer \|\| depth > 8\) return;/if (1 || !layer || depth > 8) return;/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"CABackdropLayer suppression skipped (ghost blur rim)\": nothing changed"; rc=1
  else run_mtf "CABackdropLayer suppression skipped (ghost blur rim)" "$d"; fi
}
{   # Full Screen UIRemoteKeyboardWindow lookup dropped (Full Screen 16-18 assistant bar ignored when UITextEffectsWindow holds placeholder)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(ws\.activationState == 0\) \{/if (0 \&\& ws.activationState == 0) {/' "$W/inc/bridge16.inc" > "$d/inc/bridge16.inc"
  if cmp -s "$d/inc/bridge16.inc" "$W/inc/bridge16.inc"; then echo "FAIL  made-to-fail copy \"Full Screen UIRemoteKeyboardWindow lookup dropped\": nothing changed"; rc=1
  else run_mtf "Full Screen UIRemoteKeyboardWindow lookup dropped" "$d"; fi
}
{   # Narrow Full Screen multitasking-dots notch avoidance dropped (overlaps 9.7-inch top-affordance dots touch zone)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$d/inc/"
  perl -0777 -pe 's/gPill16NotchCount, gPill16NotchLo, gPill16NotchHi/0, NULL, NULL/' "$W/inc/bar16.inc" > "$d/inc/bar16.inc"
  if cmp -s "$d/inc/bar16.inc" "$W/inc/bar16.inc"; then echo "FAIL  made-to-fail copy \"Full Screen multitasking-dots notch avoidance dropped\": nothing changed"; rc=1
  else run_mtf "Full Screen multitasking-dots notch avoidance dropped" "$d"; fi
}
{   # status-bar multi-pass drift regression: DMPill16DrawnViews fails to skip own icons
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(v == kbIcon \|\| v == micIcon\) continue;/(void)kbIcon; (void)micIcon;/' "$W/inc/bar16.inc" > "$d/inc/bar16.inc"
  if cmp -s "$d/inc/bar16.inc" "$W/inc/bar16.inc"; then echo "FAIL  made-to-fail copy \"bar16 own-icon skip dropped (multi-pass leftward drift)\": nothing changed"; rc=1
  else run_mtf "bar16 own-icon skip dropped (multi-pass leftward drift)" "$d"; fi
}
{   # 382f: the status bar's brightness probes (iPadOS 17 and 18) count as drawn views again
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(lumaCls && \[v isKindOfClass:lumaCls\]\) continue;/if (0 \&\& lumaCls \&\& [v isKindOfClass:lumaCls]) continue;/' "$W/inc/bar16.inc" > "$d/inc/bar16.inc"
  if cmp -s "$d/inc/bar16.inc" "$W/inc/bar16.inc"; then echo "FAIL  made-to-fail copy \"382f brightness probes counted as drawn views\": nothing changed"; rc=1
  else run_mtf "382f brightness probes counted as drawn views (a probe in the button's place moves it)" "$d"; fi
}
{   # 382f: any live view left of the icons moves the buttons again, wherever it is (the leftmost-view rule: mid-bar on iPadOS 17 and 18)
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/ && viewHi\[i\] > kbX - gap && / \&\& /' "$W/inc/KeyboardPillRule.h" > "$d/inc/KeyboardPillRule.h"
  if cmp -s "$d/inc/KeyboardPillRule.h" "$W/inc/KeyboardPillRule.h"; then echo "FAIL  made-to-fail copy \"382f leftmost-view rule back\": nothing changed"; rc=1
  else run_mtf "382f leftmost-view rule back (a drawn view away from the button's place moves it)" "$d"; fi
}
{   # 382f: both the probes counted and the leftmost-view rule back: the code as before the fix, the three SAW bars must fail
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$d/inc/"
  perl -0777 -pe 's/if \(lumaCls && \[v isKindOfClass:lumaCls\]\) continue;/if (0 \&\& lumaCls \&\& [v isKindOfClass:lumaCls]) continue;/' "$W/inc/bar16.inc" > "$d/inc/bar16.inc"
  perl -0777 -pe 's/ && viewHi\[i\] > kbX - gap && / \&\& /' "$W/inc/KeyboardPillRule.h" > "$d/inc/KeyboardPillRule.h"
  if cmp -s "$d/inc/bar16.inc" "$W/inc/bar16.inc" || cmp -s "$d/inc/KeyboardPillRule.h" "$W/inc/KeyboardPillRule.h"; then echo "FAIL  made-to-fail copy \"382f the placement as before the fix\": nothing changed"; rc=1
  elif ! build "$d/inc" "$d/t" "" q; then echo "FAIL  made-to-fail copy \"382f the placement as before the fix\": did not build"; rc=1
  else
    "$d/t" > "$d/out.txt" 2>&1 || true
    saw=$(grep -c '^FAIL  iPadOS 1[678] 382f SAW [123] ' "$d/out.txt" || true)
    if [ "$saw" = 9 ] && grep -q 'SAW 1 .*got 470.0..494.0' "$d/out.txt" && grep -q 'SAW 2 .*got 427.0..451.0' "$d/out.txt" && grep -q 'SAW 3 .*got 598.0..622.0' "$d/out.txt"; then
      echo "PASS  caught: 382f the placement as before the fix: the three SAW bars fail on iPadOS 16, 17 and 18 with the places seen on the devices (470..494, 427..451, 598..622)"
    else echo "FAIL  made-to-fail copy \"382f the placement as before the fix\": $saw of 9 SAW checks failed, or not at the places seen on the devices"; grep '382f SAW' "$d/out.txt" | head -9; rc=1; fi
  fi
}
{   # 382f: right-to-left left without a bar button while the app is told there is room
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$d/inc/"
  perl -0777 -pe 's/BOOL want = !isTV && !locked && activeAppMatches/BOOL want = !isTV \&\& !rtl \&\& !locked \&\& activeAppMatches/' "$W/inc/bar16.inc" > "$d/inc/bar16.inc"
  if cmp -s "$d/inc/bar16.inc" "$W/inc/bar16.inc"; then echo "FAIL  made-to-fail copy \"382f right-to-left without a button\": nothing changed"; rc=1
  else run_mtf "382f right-to-left without a button while the app's own one fades" "$d"; fi
}
one16() {   # $1 label, $2 file, $3 perl expression: one line of the 16-18 button's three files changed
  local d="$W/m$((++k))"
  mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/prefs.inc" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe "$3" "$W/inc/$2" > "$d/inc/$2"
  if cmp -s "$d/inc/$2" "$W/inc/$2"; then echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; else run_mtf "$1" "$d"; fi
}
one16 "the bar names the app being typed in whether a bar shows its button or not (no button at all in Split View)" bar16.inc 's/best \? typing : 0ULL/typing/'
one16 "a bar nobody sees counts as one that shows the button" bar16.inc 's/BOOL seen = fg\.window && !fg\.window\.hidden && DMEffectiveAlpha\(fg\) >= 0\.05;/BOOL seen = YES;/'
one16 "two bars with room both show the button" bar16.inc 's/DMPill16ShowIn\(fg, better \|\| !seen\);/DMPill16ShowIn(fg, YES);/; s/if \(better && best\) DMPill16ShowIn\(best, NO\);//'
one16 "the button goes by another bar's icons, beyond this one's end" bar16.inc 's/laidLeft <= fg\.bounds\.size\.width/laidLeft < CGFLOAT_MAX/'
one16 "a bar that no longer places the button still counts" bar16.inc 's/    kbIcon\.tag = 0;[^\n]*\n//'
one16 "an app hides its own button for a bar that shows it for another app" bridge16.inc 's/BOOL shownForUs = shownFor && shownFor == MSBDKeyboardPill16Who\(\(int\)getpid\(\), sceneHash\);/BOOL shownForUs = switchOn;/'
one16 "no wait for the bar (the app own button flashes at an app switch)" KeyboardPillRule.h 's/kMSBDKeyboardPill16GiveBackWait 0\.5/kMSBDKeyboardPill16GiveBackWait 0.0/'
one16 "the app never looks again by itself after the wait" bridge16.inc 's/if \(oursOrSoon && !shownForUs\) MABPill16LookAgain\(\);/(void)MABPill16LookAgain;/'
one16 "the app waits for the bar for ever" KeyboardPillRule.h 's/return now - \*missing < kMSBDKeyboardPill16GiveBackWait;/return true;/'
{   # pref read without the rule
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/controller.inc" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  perl -0777 -pe 's/MSBDKeyboardPillOn\(tidy, TOSMajor\(\)\)/tidy/' "$W/inc/prefs.inc" > "$d/inc/prefs.inc"
  if cmp -s "$d/inc/prefs.inc" "$W/inc/prefs.inc"; then echo "FAIL  made-to-fail copy \"pref read without the rule\": nothing changed"; rc=1
  else run_mtf "pref read without the rule" "$d"; fi
}
{   # page filter taken out
  d="$W/m$((++k))"; mkdir -p "$d/inc"
  cp "$W/inc/kbp.inc" "$W/inc/prefs.inc" "$W/inc/KeyboardPillRule.h" "$W/inc/bridge.inc" "$W/inc/bridge16.inc" "$W/inc/bar16.inc" "$d/inc/"
  echo '/* (the filter taken out) */' > "$d/inc/controller.inc"
  run_mtf "page filter taken out" "$d"
}
# 1.9.4: UIInputSetHostView has no layoutSubviews of its own; with one added its layout never rests in an app hidden with the caret in a field (ended after 10 s)
layout_ok() {   # $1 AppBridge.x: the keyboard's layout is watched at UIInputWindowController's own viewDidLayoutSubviews, and the host view is given no layoutSubviews
  local in; in=$(fn "$1" 'static void MABInstallKeyboardPill16(void) {')
  ! printf '%s\n' "$in" | grep -qE 'MSHookMessageEx\(hostCls, @selector\(layout' \
    && printf '%s\n' "$in" | grep -qF 'Method mKL = MABPill16OwnMethod(kbdCtlCls, @selector(viewDidLayoutSubviews));' \
    && printf '%s\n' "$in" | grep -qF 'MSHookMessageEx(kbdCtlCls, @selector(viewDidLayoutSubviews), (IMP)hMABPill16KeyboardLaidOut, (IMP *)&oMABPill16KeyboardLaidOut);' \
    && fn "$1" 'static void hMABPill16KeyboardLaidOut(id self, SEL _cmd) {' | grep -qF 'MABPill16SyncSoon();'
}
if layout_ok "$B"; then echo "PASS  the keyboard's host view is given no layoutSubviews; its controller's own viewDidLayoutSubviews tells of a new layout"; else echo "FAIL  the keyboard's host view is given no layoutSubviews; its controller's own viewDidLayoutSubviews tells of a new layout"; rc=1; fi
lay() {   # $1 label, $2 perl expression on AppBridge.x
  perl -0777 -pe "$2" "$B" > "$W/lay.x"
  if cmp -s "$W/lay.x" "$B"; then echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1
  elif layout_ok "$W/lay.x"; then echo "FAIL  made-to-fail copy \"$1\" was not caught"; rc=1; else echo "PASS  made-to-fail copy \"$1\" is caught"; fi
}
lay "layoutSubviews added to the host view again (a hidden app with the caret in a field is ended)" 's/MSHookMessageEx\(kbdCtlCls, \@selector\(viewDidLayoutSubviews\)/MSHookMessageEx(hostCls, \@selector(layoutSubviews)/'
lay "an inherited method would be hooked" 's/MABPill16OwnMethod\(kbdCtlCls, /class_getInstanceMethod(kbdCtlCls, /'
lay "a new layout is told to nobody" 's/(oMABPill16KeyboardLaidOut\(self, _cmd\);)\n    MABPill16SyncSoon\(\);/$1/'
[ $rc = 0 ] && echo "test-kbpill: all pass" || echo "test-kbpill: FAILED"
exit $rc
