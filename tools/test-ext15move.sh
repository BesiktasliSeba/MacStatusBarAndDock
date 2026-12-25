#!/bin/bash
# test-ext15move.sh: iPadOS 15, an app's window between the iPad and an external display (statusbar/Ext15Desktop.m): the app gets its new size first,
# then its new display, both ways. In one update Tips lost its list (22 Dec 2026). The real functions, cut out (E15_M: another copy), run on the
# Mac (test-ext15move.m); the same with Zetsu's own rule for an app's size in between, and the window's way back (test-ext15movez.m; E15_WS, E15_LE: other
# copies of those files); then the order in both moves; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}; WS0=${E15_WS:-../statusbar/MSBDWindowState.x}; LE0=${E15_LE:-../statusbar/MSBDLegacyEngines.x}
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
line() { grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1; }
run() {   # $1 Ext15Desktop.m, $2 folder, $3 MSBDWindowState.x, $4 MSBDLegacyEngines.x
  local add back a b bad=0
  mkdir -p "$2"
  { fn "$1" 'static CGRect XSizeStepFrame('; fn "$1" 'static void XSizeStep('; } > "$2/one-move.inc"
  clang -fobjc-arc -Wall -Wextra -Werror -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15move.m 2> "$2/cc" || { echo "FAIL  the real code did not build"; head -5 "$2/cc"; return 99; }
  "$2/t" || bad=1
  { grep -m1 '^static BOOL gExt15Updating;' "$1"; grep -m1 '^BOOL MSBExt15Updating(void)' "$1" || echo 'static BOOL MSBExt15Updating(void) { return gExt15Updating; }'
    fn "$1" 'static CGRect XSizeStepFrame('; fn "$1" 'static BOOL XUpdateScene('; fn "$1" 'static void XSizeStep('
    fn "$3" 'MSBD_WINDOW_CORE_SHARED id DMZetsuFlexSettings('; fn "$4" 'void MSBExt15StageMinimize('; } | sed 's/((CGRect (\*)(id, SEL))objc_msgSend)/FrameOf/g' > "$2/one-movez.inc"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -DMSBD_EXT15=1 -DMSBD_WINDOW_CORE_SHARED=static -I"$2" -framework Foundation -framework CoreGraphics -o "$2/tz" test-ext15movez.m 2> "$2/cc" || { echo "FAIL  the real code did not build (Zetsu)"; head -5 "$2/cc"; return 99; }
  "$2/tz" || bad=1
  add=$(fn "$1" 'static void XTVAdd(NSString *bundle, double scale) {'); back=$(fn "$1" 'static void XTVBack(NSString *bundle) {')
  a=$(line "$add" 'XSizeStep(scene, a.oldFrame, a.oldOrientation, size);'); b=$(line "$add" '@"setDisplayConfiguration:"')
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then echo "PASS  to the display: the size, then the display"; else echo "FAIL  to the display: the size, then the display"; bad=1; fi
  if grep -qF 'if (a.oldForeground) XSizeStep(' <<< "$add"; then echo "PASS  an app started for the display gets everything at once"; else echo "FAIL  an app started for the display gets everything at once"; bad=1; fi
  a=$(line "$back" 'XSizeStep(a.scene, a.tvFrame, 1,'); b=$(line "$back" '@"setDisplayConfiguration:"')
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then echo "PASS  back to the iPad: the size, then the display"; else echo "FAIL  back to the iPad: the size, then the display"; bad=1; fi
  return $bad
}
rc=0
run "$S0" "$W/real" "$WS0" "$LE0" || rc=1
if [ -z "$E15_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 the change, $3 the file it is made in (none: Ext15Desktop.m)
    local d="$W/m$((++k))" f="${3:-$S0}"; mkdir -p "$d"; perl -0777 -pe "$2" "$f" > "$d/E.m"
    cmp -s "$d/E.m" "$f" && { echo "FAIL  \"$1\": nothing changed"; rc=1; return; }
    local a="$S0" b="$WS0" c="$LE0"; case "$f" in "$WS0") b="$d/E.m" ;; "$LE0") c="$d/E.m" ;; *) a="$d/E.m" ;; esac
    if run "$a" "$d" "$b" "$c" > "$d/out" 2>&1; then echo "FAIL  not caught: $1"; rc=1; elif grep -q 'did not build' "$d/out"; then echo "FAIL  \"$1\": did not build"; rc=1; else echo "PASS  caught: $1"; fi
  }
  mtf "everything in one update again" 's/    if \(a\.oldForeground\) XSizeStep\([^\n]*\n//'
  mtf "the way back in one update" 's/    if \(opens == 0\) XSizeStep\([^\n]*\n//'
  mtf "the size of an iPad on its side is not turned" 's/if \(orientation == 3 \|\| orientation == 4\) want/if (orientation == 9) want/'
  mtf "Zetsu's rule takes the first step's size away" 's/    if \(DM_EXT15 && MSBExt15Updating\(\)\) return settings;[^\n]*\n//' "$WS0"
  mtf "Zetsu's rule off for every update" 's/if \(DM_EXT15 && MSBExt15Updating\(\)\) return settings;/if (DM_EXT15) return settings;/' "$WS0"
  mtf "Zetsu's window back as one of Aerial's" 's/else if \(DMActiveEngine\(\) == DMEngineZetsu\) DMZetsuSurface\(\(UIWindow \*\)st\); //' "$LE0"
  mtf "a step although nothing changes" 's/return CGSizeEqualToSize\(from\.size, want\) \? CGRectNull : /return /'
fi
[ $rc = 0 ] && echo "test-ext15move: all pass" || echo "test-ext15move: FAILED"
exit $rc
