#!/bin/bash
# test-ext15r2.sh: The iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m), the second fix round (2 Dec). The rules are cut out of statusbar/Ext15Desktop.m (E15_M:
# another copy; E15_X: other units) and run on the Mac (test-ext15r2.m): one scale for the bar and the menus' window, the desktop
# rebuilt when the TV's size is no longer the one it was built for, the Desktop Picture behind the desktop (set / dark / None, allowed places
# only), an app's own TV scene with nothing in it not shown, a whole-TV frame not remembered as a window's. Then the site checks (the rules
# are really used where they must be), then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}
. ./ext15units.sh; X0=${E15_X:-$W/units.x}; [ -n "${E15_X:-}" ] || ext15_units "$X0"
fn() {   # $1 file, $2 first line: one function, by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
cfn() {   # fn, kept per file and first line (StatusBar.x is large, and the same file in most made-to-fail runs)
  local k; k="$W/c$(printf '%s|%s' "$1" "$2" | cksum | cut -d' ' -f1)"
  [ -f "$k" ] || fn "$1" "$2" > "$k"
  cat "$k"
}
PURE=(
  'CGFloat MSBExt15ScaleForWidth(CGFloat tvWidth) {'
  'CGRect MSBExt15MenuWindowBounds(CGSize tv, CGFloat *scale) {'
  'static BOOL XTVSizeStale(CGSize built, CGSize now) {'
  'static NSString *XTVPickDesktopPicture(NSString *light, NSString *dark, BOOL darkNow, BOOL (^allowed)(NSString *)) {'
  'static BOOL XOwnTVSceneShown(BOOL known, NSUInteger layers) {'
  'static BOOL XTVFrameIsWholeTV(CGRect fractions) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r2.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r2.inc"
  done
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror=implicit-function-declaration -I"$2" -I../common \
    -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15r2.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
ifdebug() {   # $1 file, $2 text: is the line holding it inside an "#if MSBD_EXT15" (and not in its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#else/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; exit }
  ' "$1"
}
cdebug() {   # ifdebug, kept the same way
  local k; k="$W/d$(printf '%s|%s' "$1" "$2" | cksum | cut -d' ' -f1)"
  [ -f "$k" ] || ifdebug "$1" "$2" > "$k"
  cat "$k"
}
sites() {   # $1 Ext15Desktop.m, $2 the units, $3 quiet: the number of site checks that fail
  local E=$1 X=$2 q=$3 n=0 A B
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  # -- the desktop follows the TV's size
  A=$(cfn "$E" 'static BOOL XTVFollowMode(NSString *how) {')
  echo "$A" | grep -qF 'CGSize built = gTVBuiltSize, now = ext.bounds.size;' && echo "$A" | grep -qF 'if (!XTVSizeStale(built, now) && !XTVPointsStale() && gTVTurn == XTurnWanted()) return NO;' \
    && ok "the follow compares the size the desktop was built for with the TV screen's size now" || no "the follow does not compare the built size with the screen's"
  # (58f: a rebuild that throws is caught, and the windows go back through XTVPutBack -- not while the iPad is locked)
  echo "$A" | grep -qF '@try { XAllOff(); XAutoDesktop(@"TV mode changed"); }' && echo "$A" | grep -qF '@finally { gFollowingMode = NO; }' \
    && echo "$A" | grep -qF 'XTVPutBack(@"after the rebuild");' && cfn "$E" 'static void XTVPutBack(NSString *why) {' | grep -qF 'if (gTVWindow) XTVAdd(b, XTVScale());' \
    && ok "the follow is the full rebuild (everything off, the desktop again, its windows put back)" || no "the follow is not the full rebuild"
  cfn "$E" 'void MSBExt15Init(void (^log)(NSString *)) {' | grep -qF 'XTVFollowMode(@"the mode-change notice");' \
    && ! cfn "$E" 'void MSBExt15Init(void (^log)(NSString *)) {' | grep -qF 'CGRectEqualToRect(gTVWindow.frame, ext.bounds)' \
    && ok "every mode-change notice asks the follow (no filter on the screen object or the window's frame)" || no "the mode-change notice does not ask the follow"
  cfn "$E" 'static void XWatchExternalScenes(BOOL on) {' | grep -qF 'if (XTVSizeStale(gTVBuiltSize, XExternalScreen().bounds.size)) {' \
    && cfn "$E" 'static void XWatchExternalScenes(BOOL on) {' | grep -qF 'XTVFollowMode(@"the 1 s watch");' \
    && ok "the 1 s watch of a desktop that is up asks the follow too (a notice that never comes is not needed)" || no "the 1 s watch does not ask the follow"
  cfn "$E" 'static void XWindowOn(NSString *variant) {' | grep -A12 -F 'gTVBuiltSize = ext.bounds.size; gTVTurn = XTurnWanted();' | grep -qF 'gTVRoot = root; XTVPointsTake();' \
    && cfn "$E" 'static void XWindowOff(void) {' | grep -qF 'gTVBuiltSize = CGSizeZero; gTVTurn = 0; gTVPoints = 0;' \
    && ok "the built size is set with the desktop and cleared with it" || no "the built size is not kept with the desktop"
  A=$(cfn "$E" 'static void XAutoDesktop(NSString *why) {')
  echo "$A" | grep -qF 'if (!gFollowingMode && XApplyResolution() && !gResSameSize) {' \
    && ok "a follow asks for no TV mode itself (it cannot fight iPadOS over the mode)" || no "a follow can ask for a TV mode"
  echo "$A" | grep -qF 'if (!gTVWindow) XAutoDesktop(@"no word of the mode landing after 3 s");' \
    && ok "a mode landing that is never announced does not leave the TV without a desktop" || no "no second try when a landing is never announced"
  # -- one scale
  grep -qF 'static CGFloat XTVScale(void) { return MSBExt15ScaleForWidth(XTVLong()); }' "$E" \
    && ok "the desktop's own scale is the one rule" || no "XTVScale has a rule of its own"
  A=$(cfn "$X" 'static void DMExt15FitMenuWindow(UIWindow *w, UIScreen *tv) {'); B=$(cfn "$X" 'static UIWindow *DMExt15MenuWindowFor(UIView *fg) {')
  echo "$A" | grep -qF 'CGRect b = MSBExt15MenuWindowBounds(sz, &s);' && echo "$A" | grep -qF 'CGAffineTransform t = MSBExt15Turned(s)' && echo "$A" | grep -qF 'w.transform = t;' \
    && ! echo "$A$B" | grep -qF 'MakeScale(2, 2)' \
    && ok "the menus' window takes its size and scale from the desktop's rule (no fixed 2x)" || no "the menus' window has a fixed scale"
  echo "$B" | grep -qF 'if (w.screen == tv) { DMExt15FitMenuWindow(w, tv); return w; }' && echo "$B" | grep -qF '        DMExt15FitMenuWindow(w, tv);' \
    && ok "the menus' window is fitted when made and again before every menu (the TV's size can change under a kept window)" || no "a kept menu window is not fitted again"
  # -- the picture
  A=$(cfn "$E" 'static void XTVWallpaperApply(NSString *why) {')
  echo "$A" | grep -qF 'XTVPickDesktopPicture(gTVWallLight, gTVWallDark, gTVWallDarkNow, ^BOOL(NSString *p) { return MSBDWallpaperPathAllowed(p); });' \
    && ok "the picture is the pure choice, with the shared allowed-places rule" || no "the picture is not chosen by the pure rule"
  B=$(cfn "$E" 'static void XTVWallpaperRead(void) {')
  echo "$B" | grep -qF 'gTVWallLight = XTVReadPicturePath(kMSBDWallpaperPathKey);' && echo "$B" | grep -qF 'gTVWallDark = gTVWallLight ? XTVReadPicturePath(kMSBDWallpaperDarkKey) : nil;' \
    && ok "the two values are the Desktop Picture's own (the dark one only with a light one)" || no "the Desktop Picture's values are not read as SpringBoard reads them"
  cfn "$E" 'static void XTVWallpaper(void) {' | grep -qF 'notify_register_dispatch(kMSBDWallpaperNotify,' \
    && cfn "$E" 'static void XWatchExternalScenes(BOOL on) {' | grep -qF 'XTVSecond();' && cfn "$E" 'static void XTVSecond(void) {' | grep -qF 'XTVWallpaperAppearance();' \
    && ok "the picture follows a new choice (the change note) and Light / Dark (the watch)" || no "the picture does not follow changes"
  ! echo "$A$(cfn "$E" 'static void XTVWallpaperAppearance(void) {')$(cfn "$E" 'static void XTVWallpaperShowHome(NSString *why) {')" | grep -qE 'XAllOff|XWindowOn|XWindowOff|XTVBar\(|XTVDock\(' \
    && ok "a picture change never rebuilds the desktop" || no "a picture change rebuilds the desktop"
  ! grep -qE 'PHPhoto|PHAsset|Photos\.framework|/DCIM|PhotoData' "$E" \
    && ok "nothing of the Photos library in the TV desktop's code" || no "the TV desktop's code names the Photos library"
  cfn "$E" 'static void XWindowOff(void) {' | grep -qF 'gTVWallView.image = nil; gTVWallView = nil; gTVWallKey = nil;' \
    && ok "the decoded picture goes with the desktop (nothing kept at rest)" || no "the decoded picture is kept after the desktop"
  # -- the menu under the app's name on the TV
  A=$(cfn "$X" 'static SBApplication *DMBarFrontOfTitle(UIView *title, NSString **key, BOOL *other) {')
  echo "$A" | awk '/MSBExt15IsTVView\(title\)\) \{ id tvApp = MSBExt15TVActiveApp\(\);/ { a = NR } /DMNativeActiveApp\(\) \? nil : DMActiveApp\(\)/ { b = NR } END { exit !(a && b && a < b) }' \
    && ok "a title on the TV's bar is about the TV's active app, asked before the iPad's" || no "a title on the TV's bar is not about the TV's app"
  # -- an app's own TV scene, the remembered frame
  cfn "$E" 'static void XWatchExternalScenes(BOOL on) {' | grep -qF 'if (!XSceneHasContent(sc, &layers)) {' \
    && cfn "$E" 'static BOOL XSceneHasContent(id scene, NSUInteger *count) {' | grep -qF 'return XOwnTVSceneShown(known, n);' \
    && ok "the watch shows an app's own TV scene only when it has something in it" || no "the watch shows an empty own TV scene"
  cfn "$E" 'static void XTVRememberFrame(NSString *bundle) {' | grep -qF 'if (a.fullScreen && CGRectIsEmpty(a.unzoomedBox)) return;' \
    && cfn "$E" 'static void XTVAdd(NSString *bundle, double scale) {' | grep -qF 'if (remembered && XTVFrameIsWholeTV(rem)) remembered = nil;' \
    && ok "an app that filled the TV from its start leaves no window frame, and a whole-TV entry is not used" || no "the whole-TV frame is remembered or used"
  [ "$(ifdebug "$E" 'static BOOL XTVFollowMode(NSString *how) {')" = yes ] && [ "$(ifdebug "$E" 'static void XTVWallpaperApply(')" = yes ] \
    && [ "$(cdebug "$X" 'static void DMExt15FitMenuWindow(')" = yes ] && [ "$(cdebug "$X" 'if (DM_EXT15 && MSBExt15IsTVView(title)) { id tvApp')" = yes ] \
    && ok "all of it is inside #if MSBD_EXT15 (a build without the external desktop has none of it)" || no "a part of it is outside the build switch"
  return $n
}
run() {   # $1 Ext15Desktop.m, $2 the units, $3 dir, $4 quiet: the number of checks that fail
  local q=$4 n=0 out r
  build "$1" "$3" "$q"; r=$?; [ $r = 99 ] && return 99; n=$r
  out=$("$3/t" 2>/dev/null); r=$?
  [ -n "$q" ] || echo "$out"
  [ $r -ge 128 ] && { [ -n "$q" ] || echo "FAIL  ended by signal $((r - 128))"; }
  n=$((n + $(echo "$out" | grep -c '^FAIL'))); [ $r != 0 ] && [ -z "$(echo "$out" | grep '^FAIL')" ] && n=$((n + 1))
  [ -n "$q" ] || echo "-- site checks"
  sites "$1" "$2" "$q"; n=$((n + $?)); [ $n -ge 99 ] && n=98
  return $n
}
run "$S0" "$X0" "$W/real" ""; rc=$?
[ $rc = 0 ] && echo "test-ext15r2: all pass" || echo "test-ext15r2: FAILED ($rc check(s))"
if [ -z "$E15_M" ] && [ -z "$E15_X" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 file (E = Ext15Desktop.m, X = StatusBar.x), $3 perl expression (the whole file at once)
    local d="$W/m$((++k))" c src b
    mkdir -p "$d"
    if [ "$2" = E ]; then src=$S0; c="$d/Ext15Desktop.m"; else src=$X0; c="$d/StatusBar.x"; fi
    perl -0777 -pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    if [ "$2" = E ]; then run "$c" "$X0" "$d/w" q; else run "$S0" "$c" "$d/w" q; fi; b=$?
    [ $b = 99 ] && { echo "FAIL  made-to-fail copy \"$1\": did not build"; rc=1; return; }
    if [ $b -gt 0 ]; then echo "PASS  caught: $1 ($b check(s) failed)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "the menus' window always 2x (the 2 Dec 19:15 photo)" E 's/    CGFloat s = MSBExt15ScaleForWidth\(MSBDTVLong\(tv\.width, tv\.height\)\);/    CGFloat s = 2;/'
  mtf "every TV at 2x" E 's/\{ return MSBDTVScale\(tvWidth, MSBDTVPoints\(tvWidth, \(int\)gTVPoints\)\); \}/{ return 2; }/'
  mtf "a kept menu window is not fitted again" X 's/if \(w\.screen == tv\) \{ DMExt15FitMenuWindow\(w, tv\); return w; \}/if (w.screen == tv) return w;/'
  mtf "the menus' window back at a fixed 2x" X 's/w\.transform = t;/w.transform = CGAffineTransformMakeScale(2, 2);/'
  mtf "the mode-change notice does not ask the follow" E 's/        XTVFollowMode\(\@"the mode-change notice"\);[^\n]*\n//'
  mtf "the 1 s watch does not ask the follow" E 's/        if \(XTVSizeStale\(gTVBuiltSize, XExternalScreen\(\)\.bounds\.size\)\) \{[^\n]*\n[^\n]*\n//'
  mtf "the follow compares the root view, which a window opening refits" E 's/CGSize built = gTVBuiltSize, now = ext\.bounds\.size;/CGSize built = gTVRoot.bounds.size, now = ext.bounds.size;/'
  mtf "a changed size is never stale" E 's/    return fabs\(built\.width - now\.width\) >= 1 \|\| fabs\(built\.height - now\.height\) >= 1;/    return NO;/'
  mtf "only a changed width is followed" E 's/    return fabs\(built\.width - now\.width\) >= 1 \|\| fabs\(built\.height - now\.height\) >= 1;/    return fabs(built.width - now.width) >= 1;/'
  mtf "a follow asks for a TV mode" E 's/if \(!gFollowingMode && XApplyResolution\(\) && !gResSameSize\) \{/if (XApplyResolution() && !gResSameSize) {/'
  mtf "the dark picture is never shown" E 's/    if \(darkNow && \[dark isKindOfClass:\[NSString class\]\] && dark\.length && allowed\(dark\)\) return dark;\n//'
  mtf "the dark picture in Light appearance too" E 's/    if \(darkNow && \[dark isKindOfClass/    if ([dark isKindOfClass/'
  mtf "a path outside the allowed places is shown" E 's/ \|\| !light\.length \|\| !allowed\(light\)\) return nil;/ || !light.length) return nil;/'
  mtf "a dark value outside the allowed places is shown" E 's/ && dark\.length && allowed\(dark\)\) return dark;/ && dark.length) return dark;/'
  mtf "the dark value read without a light one" E 's/gTVWallDark = gTVWallLight \? XTVReadPicturePath\(kMSBDWallpaperDarkKey\) : nil;/gTVWallDark = XTVReadPicturePath(kMSBDWallpaperDarkKey);/'
  mtf "the picture does not follow Light \/ Dark" E 's/    XTVWallpaperAppearance\(\);   [^\n]*\n//'
  mtf "the TV title's menu asks the iPad's app" X 's/    if \(DM_EXT15 && MSBExt15IsTVView\(title\)\) \{ id tvApp = MSBExt15TVActiveApp\(\);[^\n]*\n//'
  mtf "an empty own TV scene is shown" E 's/\{ return !known \|\| layers > 0; \}/{ return YES; }/'
  mtf "an own TV scene whose layers cannot be read is hidden" E 's/\{ return !known \|\| layers > 0; \}/{ return known && layers > 0; }/'
  mtf "the watch does not ask what is in the scene" E 's/            if \(!XSceneHasContent\(sc, &layers\)\) \{/            if (NO) {/'
  mtf "a whole-TV frame is remembered" E 's/    if \(a\.fullScreen && CGRectIsEmpty\(a\.unzoomedBox\)\) return;[^\n]*\n[^\n]*\n//'
  mtf "a whole-TV entry is used" E 's/    if \(remembered && XTVFrameIsWholeTV\(rem\)\) remembered = nil;[^\n]*\n//'
fi
exit $rc
