#!/bin/bash
# Mac test of the screen against the display's own space (statusbar/DisplayTurn.h, test-displayturn.c; 1.7.7 items 2 and 3 and the code review's
# S1): a window's scene frame turned for its app and back, the still's turn and its quarter-turn rule, both against iOS's fixed coordinate space;
# then the sites in the code as built: StatusBar.x uses this code, and a window's frame is turned exactly once on its way to the app.
# 1.8.9.4: the two forms a window engine's frame comes in (a window opened over the Home Screen, or over a full-screen app) and its two sizes
# (the app area of an app that starts, the whole window at the opening scale for one that already runs), under the sanitizers too, with
# made-to-fail copies of DisplayTurn.h (each must fail), and where StatusBar.x puts the display's form in the screen's terms.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/tdt" test-displayturn.c
"$W/tdt"
fails=0
clang -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined -Wall -Wno-unused-function -framework CoreGraphics -o "$W/tdt-san" test-displayturn.c
if ASAN_OPTIONS=detect_leaks=0 "$W/tdt-san" > "$W/san.txt" 2>&1; then echo "PASS  the same checks under AddressSanitizer + UndefinedBehaviorSanitizer"; else echo "FAIL  the checks under the sanitizers"; tail -5 "$W/san.txt"; fails=1; fi
clang -O0 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/tdt-o0" test-displayturn.c
if "$W/tdt-o0" > /dev/null 2>&1; then echo "PASS  the same checks at -O0"; else echo "FAIL  the checks at -O0"; fails=1; fi
k=0
mtf() {   # $1 what, $2 perl expression on DisplayTurn.h: the test built on that copy must fail (and still build)
  k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d/statusbar" "$d/tools"
  perl -0777 -pe "$2" ../statusbar/DisplayTurn.h > "$d/statusbar/DisplayTurn.h"; cp test-displayturn.c "$d/tools/"
  if cmp -s "$d/statusbar/DisplayTurn.h" ../statusbar/DisplayTurn.h; then echo "FAIL  made to fail, but the copy is unchanged: $1"; fails=1; return; fi
  if ! clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$d/t" "$d/tools/test-displayturn.c" 2> "$d/cc.txt"; then echo "FAIL  made to fail, but the copy does not build: $1"; fails=1; return; fi
  if "$d/t" > "$d/out.txt" 2>&1; then echo "FAIL  not caught: $1"; fails=1; else echo "PASS  caught: $1"; fi
}
mtf "a header from before 1.8.9.4: every frame turned as it came (the abort's path)" 's/#define MSBD_WINDOW_FRAME_TERMS 1[^\n]*\n//'
mtf "no frame is ever taken for the display's terms" 's/return MSBDSizeFitsWindow\(f\.size\.width, f\.size\.height, window\) && !MSBDSizeFitsWindow\(f\.size\.height, f\.size\.width, window\);/return 0;/'
mtf "the display's form put in the screen's terms with its size left as it came" 's/return MSBDFrameOnScreen\(CGRectMake\(f\.origin\.x, f\.origin\.y, f\.size\.height, f\.size\.width\), o, w, h\);/return MSBDFrameOnScreen(f, o, w, h);/'
mtf "... with its size turned and its place left in the display's terms (turned a second time for the app)" 's/return MSBDFrameOnScreen\(CGRectMake\(f\.origin\.x, f\.origin\.y, f\.size\.height, f\.size\.width\), o, w, h\);/return CGRectMake(f.origin.x, f.origin.y, f.size.height, f.size.width);/'
mtf "a frame that fits the window turned as well taken for the display's terms (a near-square window)" 's/ && !MSBDSizeFitsWindow\(f\.size\.height, f\.size\.width, window\);/;/'
mtf "a portrait scene's frame taken for the display's terms" 's/    if \(o != 3 && o != 4\) return 0;   \/\/ \(a portrait scene[^\n]*\n//'
mtf "the window's title strip and edges not allowed for (only a frame of the window's whole size fits)" 's/#define MSBD_WINDOW_CHROME_MAX 40\.0/#define MSBD_WINDOW_CHROME_MAX 0.0/'
mtf "any smaller frame fits the window (one of a window being resized taken for the display's terms)" 's/ && sw >= window\.width \* MSBD_WINDOW_OPEN_SCALE - MSBD_WINDOW_CHROME_MAX//'
mtf "... or any less tall one" 's/ && sh >= window\.height \* MSBD_WINDOW_OPEN_SCALE - MSBD_WINDOW_CHROME_MAX//'
mtf "the engine's opening scale not allowed for (an app that already runs: a window nearly as wide as a 12.9-inch screen left in the display's terms)" 's/#define MSBD_WINDOW_OPEN_SCALE 0\.97/#define MSBD_WINDOW_OPEN_SCALE 1.0/'
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
check "StatusBar.x takes the turn from DisplayTurn.h: a window's frame for its app and back, with the screen's sides" \
  "grep -q '^#include \"DisplayTurn.h\"' $S && fn 'static CGRect DMWindowFrameForApp(CGRect f, long o) {' | grep -q 'return MSBDFrameForApp(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));' \
   && fn 'static CGRect DMWindowFrameOnScreen(CGRect f, long o) {' | grep -q 'return MSBDFrameOnScreen(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));'"
check "  ... and the still's turn and quarter rule (DMScreenStillView)" \
  "fn 'static UIView *DMScreenStillView(CGRect bounds) {' | grep -q 'CGFloat angle = (CGFloat)MSBDStillAngle(o, native.width, native.height);' && fn 'static UIView *DMScreenStillView(CGRect bounds) {' | grep -q 'BOOL quarter = MSBDStillQuarter(angle);' \
   && fn 'static UIView *DMScreenStillView(CGRect bounds) {' | grep -q 'iv.transform = CGAffineTransformMakeRotation(angle);'"
check "S1: a window's frame is turned once -- the scene hook with a completion turns it last; DMSetSceneFrame only for its three-argument sends (past our hooks), its two-argument send left to that hook" \
  "fn '- (void)updateSettings:(id)settings withTransitionContext:(id)context completion:(id)completion {' | grep -q 'settings = DMWindowSettingsForApp(self, settings);' \
   && [ \$(fn 'static BOOL DMSetSceneFrame(id scene, CGRect frame) {' | grep -c 'updateSettings:withTransitionContext:completion:\"), DMWindowSettingsForApp(scene, mutable), context,') = 3 ] \
   && fn 'static BOOL DMSetSceneFrame(id scene, CGRect frame) {' | grep -q 'updateSettings:withTransitionContext:\"), mutable, context);   // (turned in our three-argument hook)' \
   && ! fn 'static BOOL DMSetSceneFrame(id scene, CGRect frame) {' | grep -q 'mutable = DMWindowSettingsForApp' \
   && ! fn '- (void)updateSettings:(id)settings withTransitionContext:(id)context {' | grep -q 'DMWindowSettingsForApp('"
check "S1: the pass-on's two looks compare a frame read back from the scene in the space it holds it in (DMSceneHasWindowFrame), not the screen's" \
  "[ \$(fn 'static void DMPassWindowFrameToShownScene(id scene, id settings) {' | grep -c 'DMSceneHasWindowFrame(') = 2 ] && ! fn 'static void DMPassWindowFrameToShownScene(id scene, id settings) {' | grep -q 'CGRectEqualToRect(now, f)'"
check "the passon_ debug trigger is debug only and uses the pass-on's own check" \
  "awk '/^#if DEBUG/{d=1} /^#endif/{d=0} /hasPrefix:@\"passon_\"/{print d}' ../statusbar/MSBDDebugTriggers.x | grep -qx 1 && grep -q 'BOOL (^has)(CGRect) = ^BOOL(CGRect r) { return DMSceneHasWindowFrame(sc, r, f, o); };' ../statusbar/MSBDDebugTriggers.x"
check "1.8.9.4: the engine's frame is put in the screen's terms where its updates come in: the two-argument hook, before the last sane frame is kept and before anything else reads it" \
  "[ \$(grep -c 'settings = DMWindowSettingsInScreenTerms(self, settings);' $S) = 1 ] \
   && fn '- (void)updateSettings:(id)settings withTransitionContext:(id)context {' | awk '/settings = DMZetsuFlexSettings\\(self, settings\\);/{a=NR} /settings = DMWindowSettingsInScreenTerms\\(self, settings\\);/{b=NR} /settings = DMSaneSceneSettings\\(self, settings\\);/{c=NR} /settings = DMPortraitWindowSettings\\(self, settings\\);/{d=NR} /DMPassWindowFrameToShownScene\\(self, settings\\);/{e=NR} END{exit !(a && b && c && d && e && a < b && b < c && c < d && d < e)}'"
check "  ... not in the hook with a completion (our own sends come in there, in the screen's terms by construction), where the frame is still turned for the app last" \
  "! fn '- (void)updateSettings:(id)settings withTransitionContext:(id)context completion:(id)completion {' | grep -q 'DMWindowSettingsInScreenTerms(' \
   && ! fn 'static BOOL DMSetSceneFrame(id scene, CGRect frame) {' | grep -q 'DMWindowSettingsInScreenTerms('"
check "  ... by DisplayTurn.h's rule against the window's own size on the screen, for a frame that turns (iPadOS 15, Aerial, a landscape scene, a live window) and that the scene does not have yet" \
  "fn 'static id DMWindowSettingsInScreenTerms(id scene, id settings) {' | grep -q 'if (!DMWindowFrameTurns(scene, f, o) || DMTestFlag(\"/tmp/msb-noengineterms\")) return settings;' \
   && fn 'static id DMWindowSettingsInScreenTerms(id scene, id settings) {' | grep -q 'if (!stage || !MSBDWindowFrameInDisplayTerms(f, o, stage.bounds.size)) return settings;' \
   && fn 'static id DMWindowSettingsInScreenTerms(id scene, id settings) {' | grep -q 'if (CGRectEqualToRect(cur, f)) return settings;' \
   && fn 'static id DMWindowSettingsInScreenTerms(id scene, id settings) {' | grep -q 'CGRect s = MSBDWindowFrameFromDisplayTerms(f, o, MIN(sc.width, sc.height), MAX(sc.width, sc.height));' \
   && fn 'static id DMWindowSettingsInScreenTerms(id scene, id settings) {' | grep -q 'DM_FEATURE_MARK(\"window-scene-frame-engine-terms\");'"
[ $fails = 0 ] && echo "test-displayturn: site checks pass" || { echo "test-displayturn: site checks FAILED"; exit 1; }
