#!/bin/bash
# test-ext15r6.sh: The iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m): a window moved to it.
#   1 a window moved from the iPad (Window > Move to Display) never got the keyboard: the iPad's keyboard pass (MSBDWindowState.x
#     DMKeyboardFocusBehindWindows) counted its minimized iPad stage as "a window behind the active app" and held a prevent-focus assertion on it
#   2 Notes reopened from the TV Dock lost its title strip and lights: its scene view ended at the box's top after its own full-iPad update
#   3 a double-click on a TV window's title strip did nothing
# The pure rules are cut out of statusbar/Ext15Desktop.m (E15R6_E: another copy) and run on the Mac (test-ext15r6.m); then the site checks
# (the other units, E15R6_X); then made-to-fail copies, each must fail (E15R6_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E0=${E15R6_E:-../statusbar/Ext15Desktop.m}
. ./ext15units.sh; X0=${E15R6_X:-$W/units.x}; [ -n "${E15R6_X:-}" ] || ext15_units "$X0"
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
PURE=(
  'static CGPoint XSceneViewCenter(CGSize scene, double k, double title) {'
  'static BOOL XSceneViewMisplaced(CGPoint center, CGSize bounds, CGPoint wantCenter, CGSize wantSize) {'
  'static BOOL XStripDoubleClick(BOOL sameBox, double prevAt, CGPoint prevPt, double now, CGPoint pt, double interval, double slop) {'
  'static NSString *XStripDoubleClickVerb(int action) {'
  'static BOOL XRecentreWarps(BOOL nearEdge, double now, double warpAt, double pendingFor) {'
  'static CGPoint XDragStep(CGPoint L, CGPoint c, CGPoint *last, CGPoint *step, double *warpAt, double now, double pendingFor, double jump, BOOL *bridged) {'
  'static BOOL XRecentreNearOn(double at, double length, double step) {'
  'static BOOL XRecentreNear(CGPoint L, CGSize s, CGPoint step) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r6.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r6.inc"
  done
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" -I../statusbar \
    -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15r6.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
betaonly() {   # $1 file, $2 text: is the first line holding it inside "#if MSBD_EXT15" (not its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#(else|elif)/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; found = 1; exit }
    END { if (!found) print "missing" }' "$1"
}
before() {   # $1 text, $2 first, $3 second: both there, the first on an earlier line
  local a b
  a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
sites() {   # $1 Ext15Desktop.m, $2 the units, $3 quiet: the number of site checks that fail
  local E=$1 X=$2 q=$3 n=0 B
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  # -- 1: the keyboard pass leaves a TV window alone
  B=$(fn "$X" 'MSBD_WINDOW_CORE_SHARED void DMKeyboardFocusBehindWindows(void) {')
  before "$B" 'if (DM_EXT15 && MSBExt15BundleOnTV(b)) continue;' '[bundles addObject:b];' && before "$B" 'NSString *b = DMStageBundle(st);' 'if (DM_EXT15 && MSBExt15BundleOnTV(b)) continue;' \
    && ok "1: the keyboard pass skips a stage whose app is on the TV desktop before it can count as a window behind" || no "1: the keyboard pass still counts a TV window's iPad stage"
  [ "$(betaonly "$X" 'if (DM_EXT15 && MSBExt15BundleOnTV(b)) continue;')" = yes ] && ok "1: the skip is inside the build switch (#if MSBD_EXT15)" || no "1: the skip is in the release line's code"
  [ "$(grep -cF 'MSBExt15BundleOnTV(b)) continue;' "$X")" = 1 ] && ok "1: one skip, in that pass only" || no "1: the skip is missing or in more places"
  # -- 2: the scene view stays under the strip
  B=$(fn "$E" 'id MSBExt15TVSceneSettings(id scene, id settings) {')
  before "$B" 'keeps the TV geometry' 'XTVKeepSceneUnderStrip(kb, @"an update from elsewhere")' && has 'dispatch_async(dispatch_get_main_queue(), ^{ XTVKeepSceneUnderStrip(kb' \
    && ok "2: after an update from elsewhere is corrected, the scene view is put back under the strip (on the main queue's next turn)" || no "2: the update handler does not look at the scene view"
  B=$(fn "$E" 'static void XWatchExternalScenes(BOOL on) {')
  has 'XTVKeepSceneUnderStrip(bundle, @"the 1 s look"); continue; }' && ok "2: the desktop's 1 s look keeps every window's scene view under its strip" || no "2: no 1 s look at the scene views"
  B=$(fn "$E" 'static void XTVKeepSceneUnderStrip(NSString *bundle, NSString *why) {')
  has 'XSceneViewCenter(s, k, title)' && has 'XSceneViewMisplaced(pv.center, pv.bounds.size, want, s)' && has 'title = a.fullScreen ? 0 : kXTVTitle * k' && has 'a.external || a.leaving' && has 'a == gResizeApp' \
    && has 'pv.transform = CGAffineTransformMakeScale(k, k); pv.center = want;' && ok "2: the put-back uses the rule (strip 24 pt x scale, none in full screen), leaves own TV scenes, leaving windows and a live resize alone" || no "2: the put-back does not follow the rule"
  [ "$(betaonly "$E" 'static void XTVKeepSceneUnderStrip(NSString *bundle, NSString *why) {')" = yes ] && ok "2: inside the build switch" || no "2: not inside the build switch"
  # -- 3: the double-click
  B=$(fn "$E" 'static BOOL XCursorClickApp(CGPoint tvPoint, int kind) {')
  before "$B" "click on %@'s title strip" 'if (kind == 1) XStripClicked(box, bundle, tvPoint);' && before "$B" 'if (kind == 1) XStripClicked(box, bundle, tvPoint);' 'XAppTap(bundle, sp, kind);' \
    && ok "3: a click on a title strip (not a light) goes to the double-click check, clicks only (not a press)" || no "3: the strip's click path has no double-click"
  B=$(fn "$E" 'static void XStripClicked(UIView *box, NSString *bundle, CGPoint tvPoint) {')
  has 'XStripDoubleClick(prevBox == box, prevAt, prevPt, now, tvPoint, 0.5, 6 * k)' && has 'prevBox = dbl ? nil : box; prevAt = dbl ? 0 : now;' \
    && has 'gTVActiveBundle = bundle;' && has 'MSBExt15TVWindowAction(verb);' && ok "3: a double-click runs the TV Window menu's own code for the clicked window; a third click starts again" || no "3: the double-click does not run the menu's code"
  B=$(fn "$E" 'static int XTitleDoubleTapSetting(void) {')
  has 'CFSTR(kMSBDTitleDoubleTapKey), CFSTR("com.besiktasliseba.macstatusbar")' && has 'return MSBDTitleActionFor(r, false);' && ok "3: the iPad's own setting (titleBarDoubleTap), read as for an app window" || no "3: the setting is not the iPad's"
  [ "$(betaonly "$E" 'static void XStripClicked(UIView *box, NSString *bundle, CGPoint tvPoint) {')" = yes ] && ok "3: inside the build switch" || no "3: not inside the build switch"
  # -- 5: the drag takes the hover's bridge
  B=$(fn "$E" '- (void)press:(UITouch *)t phase:(int)phase {')
  has 'CGPoint d = XDragStep(L, c, &gPressLast, &gPressStep, &wa, CACurrentMediaTime(), 0.25, 400, &landed);' && has 'BOOL nearEdge = XRecentreNear(L, b.size, gPressStep);' && has 'if (landed) { gWarpAt = 0; gVisitBridged++; }' && has 'gPressMoved = CGPointMake(gPressMoved.x + d.x, gPressMoved.y + d.y);' \
    && ! has 'BOOL ourWarp' && has 'XRecentreWarps(nearEdge, CACurrentMediaTime(), gWarpAt, 0.25)' && has 'else if (nearEdge) gVisitNotSent++;' \
    && ok "5: the drag measures across a recentre by XDragStep (the hover's bridge), the same warp window as the hover, its landings and skipped warps counted" || no "5: the drag keeps its own rule"
  [ "$(betaonly "$E" 'static CGPoint XDragStep(')" = yes ] && ok "5: inside the build switch" || no "5: not inside the build switch"
  B=$(fn "$E" '- (void)hoverWork:(UIHoverGestureRecognizer *)g {')
  has 'CGPoint d = XDragStep(L, c, &gShieldLast, &gShieldStep, &wa, CACurrentMediaTime(), 0.25, 400, &landed);' && has 'BOOL nearEdge = XRecentreNear(L, b.size, gShieldStep);' && [ "$(grep -c '< 80' <<< "$B")" = 1 ] \
    && ok "5: the hover measures and recentres by the same two rules as the drag" || no "5: the hover keeps a rule of its own"
  return $n
}
run() {   # $1 Ext15Desktop.m, $2 the units, $3 quiet: failures
  local d="$W/r$RANDOM" f=0 out
  build "$1" "$d" "$3"; local b=$?
  if [ $b -ne 0 ]; then f=$((f + 1)); else
    out=$("$d/t"); [ -n "$3" ] || printf '%s\n' "$out"
    f=$((f + $(grep -c '^FAIL' <<< "$out")))
  fi
  sites "$1" "$2" "$3"; f=$((f + $?))
  return $f
}
echo "== test-ext15r6: the real code"
run "$E0" "$X0"; F=$?
[ "${E15R6_NO_MTF:-}" = 1 ] && { echo "RESULT: $F failed (no made-to-fail copies)"; exit $((F > 0)); }
echo "== made-to-fail copies (each must fail)"
M=0
mtf() {   # $1 name, $2 file kind (E|X), $3 perl substitution
  local e="$W/E.m" x="$W/X.x"; cp "$E0" "$e"; cp "$X0" "$x"
  if [ "$2" = E ]; then perl -0pi -e "$3" "$e"; else perl -0pi -e "$3" "$x"; fi
  if cmp -s "$e" "$E0" && cmp -s "$x" "$X0"; then echo "FAIL  made-to-fail $1: the copy is unchanged"; M=$((M + 1)); return; fi
  run "$e" "$x" quiet; local r=$?
  if [ $r -gt 0 ]; then echo "PASS  made-to-fail $1: caught ($r)"; else echo "FAIL  made-to-fail $1: not caught"; M=$((M + 1)); fi
}
mtf "1 the keyboard pass counts a TV window again" X 's/\n#if MSBD_EXT15\n(\s*\/\/ \(the iPadOS 15 TV desktop: an app living[^\n]*\n(\s*\/\/[^\n]*\n)*)\s*if \(DM_EXT15 && MSBExt15BundleOnTV\(b\)\) continue;\n#endif/\n/'
mtf "2 the skip is release-line code" X 's/#if MSBD_EXT15\n(\s*\/\/ \(the iPadOS 15 TV desktop: an app living on the TV keeps its iPad window hidden, and a hidden window is "behind" here)/#if 1\n$1/'
mtf "3 the centre forgets the strip" E 's/return CGPointMake\(scene.width \* k \/ 2, title \+ scene.height \* k \/ 2\);/return CGPointMake(scene.width * k \/ 2, scene.height * k \/ 2);/'
mtf "4 nothing is ever misplaced" E 's/(static BOOL XSceneViewMisplaced\([^\n]*\n)\s*return [^\n]*/$1    return NO;/'
mtf "5 the update handler does not look" E 's/NSString \*kb = \[bundle copy\]; dispatch_async[^\n]*\n//'
mtf "6 no 1 s look" E 's/ XTVKeepSceneUnderStrip\(bundle, \@"the 1 s look"\); continue; \}/ continue; }/'
mtf "7 the put-back fights a live resize" E 's/ \|\| a == gResizeApp\) return;/) return;/'
mtf "8 any two strip clicks are a double-click" E 's/return sameBox && prevAt > 0 && now >= prevAt && now - prevAt <= interval/return prevAt > 0 \&\& now >= prevAt/'
mtf "9 Fill does nothing" E 's/if \(action == kMSBDTitleFill\) return \@"fill";/if (action == kMSBDTitleFill) return nil;/'
mtf "10 the strip's click never asks" E 's/\n\s*if \(kind == 1\) XStripClicked\(box, bundle, tvPoint\);//'
mtf "11 the setting read as for our own windows" E 's/return MSBDTitleActionFor\(r, false\);/return MSBDTitleActionFor(r, true);/'
mtf "12 a third click is a second double-click" E 's/prevBox = dbl \? nil : box; prevAt = dbl \? 0 : now;/prevBox = box; prevAt = now;/'
mtf "13 the drag throws its landing away again" E 's/CGPoint d = landed \? fromC : fromLast;/CGPoint d = landed ? CGPointZero : fromLast;/'
mtf "14 the landing never ends" E 's/if \(landed\) \*warpAt = 0;/(void)landed;/'
mtf "15 no jump guard" E 's/if \(hypot\(d.x, d.y\) >= jump\) d = CGPointZero;/(void)jump;/'
mtf "17 a landing is within 80 pt of the centre again" E 's/BOOL landed = pending && hypot\([^\n]*/BOOL landed = pending \&\& hypot(fromC.x, fromC.y) < 80;/'
mtf "18 the warp sent 150 pt before the edge at any speed" E 's/double m = MIN\(length \/ 2 - 120, MAX\(150, 5 \* fabs\(step\)\)\);/double m = 150;/'
mtf "19 recentred close to the centre" E 's/MIN\(length \/ 2 - 120, MAX\(150, 5 \* fabs\(step\)\)\)/MAX(150, 5 * fabs(step))/'
mtf "20 the step is not kept" E 's/\*last = L; \*step = d;/*last = L; *step = CGPointZero;/'
mtf "16 the drag site keeps the old rule" E 's/gPressMoved = CGPointMake\(gPressMoved.x \+ d.x, gPressMoved.y \+ d.y\);/BOOL ourWarp = NO; gPressMoved = CGPointMake(gPressMoved.x + d.x, gPressMoved.y + d.y);/'
echo "RESULT: $F failed in the real code, $M made-to-fail copies not caught"
[ $F -eq 0 ] && [ $M -eq 0 ]
