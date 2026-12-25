#!/bin/bash
# test-minimizealldisplay.sh: Minimize All Windows acts on the display it was chosen from (1.9.3) -- see test-minimizealldisplay.m.
# The real DMMinimizeAllWindowsOn, DMMinimizeAllRowFor, the lists they read and Stage Manager's DMSMWindowKeysOn are cut out of statusbar/
# (MSBDWindowMinimize.x, MSBDLegacyEngines.x, MSBDStageDragResize.x) and run on the Mac (Mac Catalyst), in a release and a DEBUG build, on every engine
# and two displays; then the sites: every Window menu takes its row from DMMinimizeAllRowFor, every caller names its display (the iPad's own screen for
# what opens on the iPad, nil for Spotlight's Show Desktop alone; a Home of the iPad has its own function, DMMinimizeAllForHome); then made-to-fail
# copies: each takes one part of the fix out and must fail.
# MMA_SRC: another statusbar folder (e.g. the code before the fix: its every-display function runs through a shim with the new names, and its
# checks fail).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC0=${MMA_SRC:-../statusbar}
cutfn() { awk -v s="$2" '!f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }   # one function, by its braces
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }   # one line (a global)
files() { ls "$1"/*.x "$1"/*.m "$1"/*.h; }
view() { cat "$1/MSBDWindowCore.h" "$1/MSBDLegacyEngines.x" "$1/MSBDStageDragResize.x" "$1/MSBDAppMenusHost.x" "$1/MSBDWindowMinimize.x" | sed -E 's/^MSBD_(WINDOW_CORE|STAGE_MODULE)_SHARED /static /'; }   # (the split's shared functions read as static again)

LINES=('typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;' 'static const void *kMinimizedKey = &kMinimizedKey;'
       'static const void *kMSWAwayKey = &kMSWAwayKey;' 'static const void *kStageClosingKey = &kStageClosingKey;')
COMMON=('static BOOL DMWindowMinimized(UIView *window) {' 'static UIWindow *DMMilkyWayLayer(void) {' 'static NSArray<NSString *> *DMSMWindowKeysOn(UIScreen *screen) {'
        'static NSArray<NSString *> *DMSMWindowKeys(void) {')
FNS=('static BOOL DMMinimizeAllIsOn(UIView *v, UIScreen *screen) {' 'static NSArray<UIView *> *DMMinimizeAllTaken(UIScreen *screen) {'
     'static NSArray<UIWindow *> *DMMinimizeAllZetsuBeside(UIScreen *screen) {' 'static NSArray<DMNativeWindow *> *DMMinimizeAllOurs(UIScreen *screen) {'
     'static NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen) {' 'static DMRow *DMMinimizeAllRowFor(UIView *barItem) {')
# (before 1.9.3: one function for every display and its row in each menu -- given the new names, the screen ignored)
OLD=('static NSUInteger DMMilkyWayWindowCount(void) {' 'static NSUInteger DMVisibleWindowCount(void) {' 'static NSUInteger DMNativeVisibleWindowCount(void) {'
     'static void DMMinimizeAllWindows(void) {')
SHIM='static NSUInteger DMMinimizeAllWindowsOn(UIScreen *s) { (void)s; NSUInteger n = DMVisibleWindowCount() + DMNativeVisibleWindowCount(); DMMinimizeAllWindows(); return n; }
static DMRow *DMMinimizeAllRowFor(UIView *barItem) { (void)barItem; return [[DMRow alloc] initWithTitle:@"Minimize All Windows" enabled:DMVisibleWindowCount() + DMNativeVisibleWindowCount() > 0 handler:DMCloseThen(^{ DMMinimizeAllWindows(); })]; }'

run() {   # $1 the folder (statusbar/), $2 work dir, $3 quiet, $4 DEBUG too; the number of failed checks (99: not cut or built)
  local D=$1 d=$2 q=$3 dbgs="0" n=0 h out dbg X=$2/view.x
  [ -n "$4" ] && dbgs="0 1"
  mkdir -p "$d"; view "$D" > "$X"
  for h in "${LINES[@]}"; do [ -n "$(line "$X" "$h")" ] || { echo "FAIL  $D: no line starting \"$h\""; return 99; }; done
  if [ -n "$(cutfn "$X" 'static NSUInteger DMMinimizeAllWindowsOn(UIScreen *screen) {')" ]; then local F=("${COMMON[@]}" "${FNS[@]}") shim=""
  else local F=("${COMMON[@]}" "${OLD[@]}") shim="$SHIM"; [ -n "$q" ] || echo "NOTE  no DMMinimizeAllWindowsOn: the code before the fix, its every-display function under the new names"; fi
  for h in "${F[@]}"; do [ -n "$(cutfn "$X" "$h")" ] || { echo "FAIL  $D: no \"$h\""; return 99; }; done
  { for h in "${LINES[@]}"; do line "$X" "$h"; done; for h in "${F[@]}"; do cutfn "$X" "$h"; done; echo "$shim"; } > "$d/mma-real.inc"
  for dbg in $dbgs; do
    clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
          -DDEBUG=$dbg -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" \
          -framework UIKit -framework CoreGraphics -o "$d/t$dbg" test-minimizealldisplay.m 2>"$d/cc$dbg.txt" \
      || { cat "$d/cc$dbg.txt"; echo "FAIL  the real code did not build (DEBUG=$dbg)"; return 99; }
  done
  out=$("$d/t0" 2>/dev/null); n=$?
  [ -n "$q" ] || echo "$out"
  if [ -n "$4" ]; then
    out=$("$d/t1" 2>/dev/null); h=$?
    if [ $h != $n ]; then [ -n "$q" ] || { echo "FAIL  the DEBUG build answers otherwise ($h failed checks, release $n)"; echo "$out" | /usr/bin/grep '^FAIL'; }; n=$((n + 1))
    else [ -n "$q" ] || echo "PASS  the DEBUG build answers the same"; fi
  fi
  # (site checks)
  sc() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  sc "the Window menu's three forms (an app's with Aerial, Zetsu or MilkyWay4, Stage Manager's, ours with Finder in front) each take the row from DMMinimizeAllRowFor(btn), their bar's; no other row of that name but the TV desktop's own on iPadOS 15" \
     "[ \"\$(cutfn '$D/MSBDAppMenusHost.x' 'static void DMOpenNativeWindowMenu(UIButton *btn) {' | /usr/bin/grep -cF '[items addObject:DMMinimizeAllRowFor(btn)];')\" = 1 ] \
      && [ \"\$(/usr/bin/grep -cF '[items addObject:DMMinimizeAllRowFor(btn)];' '$D/MSBDWindowChrome.x')\" = 2 ] \
      && [ \"\$(cat \$(files '$D') | /usr/bin/grep -cF 'initWithTitle:@\"Minimize All Windows\"')\" = 1 ] \
      && [ \"\$(cat \$(files '$D') | /usr/bin/grep -F '@\"Minimize All Windows\"' | /usr/bin/grep -vcF 'initWithTitle:')\" = 1 ]"
  sc "  ... the row reads the display of the bar it hangs from (a TV's bar, else the iPad's own screen), and that display's windows" \
     "cutfn '$X' 'static DMRow *DMMinimizeAllRowFor(UIView *barItem) {' > '$d/row' && /usr/bin/grep -qF 'UIScreen *screen = DMExternalScreenOf(barItem) ?: [UIScreen mainScreen];' '$d/row' \
      && /usr/bin/grep -qF 'enabled:n > 0 handler:DMCloseThen(^{ DMMinimizeAllWindowsOn(screen); })' '$d/row'"
  sc "every caller names its display: the Today View's widget editing, the engine notice's Settings and the trigger the iPad's own screen; Spotlight's Show Desktop alone every display (nil); the function for every display is gone" \
     "! cat \$(files '$D') | /usr/bin/grep -qE 'MinimizeAllWindows[(]' \
      && [ \"\$(cat \$(files '$D') | /usr/bin/grep -oF 'DMMinimizeAllWindowsOn([UIScreen mainScreen])' | wc -l | tr -d ' ')\" = 3 ] \
      && [ \"\$(cat \$(files '$D') | /usr/bin/grep -oF 'DMMinimizeAllWindowsOn(nil)' | wc -l | tr -d ' ')\" = 1 ] \
      && /usr/bin/grep -qF 'DMMinimizeAllWindowsOn(nil);' '$D/MSBDSystemUtilities.m' \
      && /usr/bin/grep -qF 'DMMinimizeAllWindowsOn([UIScreen mainScreen]);' '$D/MSBDControlCenterToday.x' \
      && /usr/bin/grep -qF 'else if ([cmd isEqualToString:@\"minimizeall\"]) DMMinimizeAllWindowsOn([UIScreen mainScreen]);' '$D/MSBDDebugTriggers.x' \
      && /usr/bin/grep -qF 'BOOL windows = DMMinimizeAllWindowsOn([UIScreen mainScreen]) > 0;' '$D/MSBDStageManager.x'"
  sc "a Home of the iPad (Home Minimizes Windows, KeyPilot's) keeps its own function, never this one" \
     "/usr/bin/grep -qF 'DMMinimizeAllForHome();' '$D/MSBDInputRouter.x' && ! /usr/bin/grep -qF 'DMMinimizeAllWindowsOn' '$D/MSBDInputRouter.x' \
      && awk '/^static void DMHomeAwayRun[(]/{f=1} f{print} f && /^}/{exit}' '$D/MSBDWindowMinimize.x' > '$d/ha' && /usr/bin/grep -qF 'DMMinimizeAllForHome();' '$d/ha' && ! /usr/bin/grep -qF 'DMMinimizeAllWindowsOn' '$d/ha'"
  return $n
}

[ -d "$SRC0" ] || { echo "FAIL  no folder $SRC0"; exit 1; }
run "$SRC0" "$W/w-real" "" 1; rc=$?
[ $rc = 0 ] && echo "PASS  every check ($([ -n "$MMA_SRC" ] && echo "$MMA_SRC" || echo 'this tree'))" || echo "FAIL  $rc check(s) failed"
if [ -z "$MMA_SRC" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 the file it changes, $3 a perl expression on it (the other files are links to the tree's copy)
    local d="$W/m$((++k))" n f
    mkdir -p "$d"
    for f in $(files "$SRC0"); do [ "$(basename "$f")" = "$2" ] || ln -s "$(cd "$SRC0" && pwd)/$(basename "$f")" "$d/"; done
    perl -0pe "$3" "$SRC0/$2" > "$d/$2"
    cmp -s "$d/$2" "$SRC0/$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d" "$d/w" q; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0; M=MSBDWindowMinimize.x
  mtf "Stage Manager's windows of every display minimized (the TV's Tips from the iPad)" $M 's/NSArray<NSString \*> \*bundles = DMSMWindowKeysOn\(screen\);/NSArray<NSString *> *bundles = DMSMWindowKeysOn(nil);/'
  mtf "one on its way into the Dock asked again" $M 's/!nw\.hidden && !nw\.dm_wasMinimized && /!nw.hidden \&\& /g'
  mtf "our windows on every display" $M 's/!nw\.hidden && !nw\.dm_wasMinimized && nw\.superview && DMMinimizeAllIsOn\(nw, screen\)/!nw.hidden \&\& !nw.dm_wasMinimized \&\& nw.superview/g'
  mtf "Aerial's and Zetsu's windows (the engine's) on every display" $M 's/DMStageBundle\(st\)\.length\) && DMMinimizeAllIsOn\(st, screen\)\)/DMStageBundle(st).length))/'
  mtf "MilkyWay4's on every display" $M 's/ \|\| !DMMinimizeAllIsOn\(v, screen\)\) continue;/) continue;/'
  mtf "MilkyWay4's on another desktop taken too" $M 's/\n            if \(\[objc_getAssociatedObject\(v, kMSWAwayKey\) boolValue\] \|\| \[objc_getAssociatedObject\(v, kStageClosingKey\) boolValue\]\) continue;\n            \[out/\n            [out/'
  mtf "Zetsu's windows beside another engine on every display" $M 's/if \(DMMinimizeAllIsOn\(zw, screen\)\) \[out addObject:zw\]/[out addObject:zw]/'
  mtf "Stage Manager's row enabled by every display's windows" $M 's/(NSUInteger n = DMMinimizeAllOurs\(screen\)\.count \+ \(DMSMEngine\(\) \? )DMSMWindowKeysOn\(screen\)\.count/${1}DMSMWindowKeysOn(nil).count/'
  mtf "the row on the iPad's screen whatever bar it hangs from (the TV's row took the iPad's windows)" $M 's/UIScreen \*screen = DMExternalScreenOf\(barItem\) \?: \[UIScreen mainScreen\];/UIScreen *screen = [UIScreen mainScreen];/'
  mtf "the row's press on every display" $M 's/handler:DMCloseThen\(\^\{ DMMinimizeAllWindowsOn\(screen\); \}\)/handler:DMCloseThen(^{ DMMinimizeAllWindowsOn(nil); })/'
  mtf "the strip's burst left open" $M 's/if \(milkyWay\) DMMinimizeWindow\(w\); else DMMinimizeStage\(w\); \}\n    DMRStripBurstEnd\(burst\);/if (milkyWay) DMMinimizeWindow(w); else DMMinimizeStage(w); }/'
  mtf "Stage Manager's Window menu with its own row again" MSBDWindowChrome.x 's/\[items addObject:DMMinimizeAllRowFor\(btn\)\];/[items addObject:[[DMRow alloc] initWithTitle:\@"Minimize All Windows" enabled:DMVisibleWindowCount() > 0 handler:DMCloseThen(^{ DMMinimizeAllWindowsOn(nil); })]];/'
  mtf "the Today View's widget editing on every display" MSBDControlCenterToday.x 's/DMMinimizeAllWindowsOn\(\[UIScreen mainScreen\]\);/DMMinimizeAllWindowsOn(nil);/'
  mtf "Show Desktop's every display taken for the iPad's" MSBDSystemUtilities.m 's/DMMinimizeAllWindowsOn\(nil\);/DMMinimizeAllWindowsOn([UIScreen mainScreen]);/'
fi
exit $rc
