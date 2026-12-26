#!/bin/bash
# Mac test of 1.8.9.6 (the missing window lights): one full-screen window per Stage Manager stage (statusbar/SMOneFullScreen.h) --
# 1. test-smonefull.m with DMSMFullScreenKeyIn, DMSMFullScreenKey, DMSMFrontIsFullScreen (MSBDStageManager.x) and DMMSWSMDismissOtherFullScreen
#    (MSBDMacSwitcher.m) cut out as built, -O2 and under AddressSanitizer + UBSan where this Mac has them; then held (MSBD_SM_ONE_FULLSCREEN_SHIPPED=0),
#    which must show the 1.8.9.5 bug (one dictionary order loses the lights).
# 2. Wiring: the Mac Switcher join, its bring-here and the engine's own join send the other full-screen windows away; Send All to Back takes that very window.
# 3. Made-to-fail copies of the header and both modules (each must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
rc=0; FAILS=""
note_fail() { FAILS="$FAILS
  $1"; rc=1; }
H=../statusbar/SMOneFullScreen.h; SW=../statusbar/SMWindowKey.h
M08="$W/m08view.x"; M13=../statusbar/MSBDMacSwitcher.m
CF="-fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
SAN=""
if printf 'int main(void){return 0;}\n' | clang -x c -fsanitize=address,undefined -o "$W/sp" - >/dev/null 2>&1 && "$W/sp" >/dev/null 2>&1; then
    SAN="-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer"
fi
fnb() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }   # (a definition, not a prototype)
one() { grep -m1 "^$2" "$1"; }   # (a one-line definition)
extract() {   # extract <M08> <M13> <out> <shipped 0|1>
    { fnb "$1" "static BOOL DMSMKeepsTitleBar(NSString *key) {"
      fnb "$1" "static NSString *DMSMFullScreenKeyIn(id stage) {"
      one "$1" "static NSString \*DMSMFullScreenKey(void) { return DMSMFullScreenKeyIn(DMSMFrontStage()); }"
      fnb "$1" "static BOOL DMSMFrontIsFullScreen(void) {"
      [ "$4" = 1 ] && fnb "$2" "static void DMMSWSMDismissOtherFullScreen(NSArray<NSArray \*> \*wins, NSString \*keep) {"
    } > "$3"
    grep -q '^static NSString \*DMSMFullScreenKeyIn(id stage) {' "$3" && grep -q '^static NSString \*DMSMFullScreenKey(void)' "$3" && grep -q '^static BOOL DMSMFrontIsFullScreen(void) {' "$3" \
      && { [ "$4" != 1 ] || grep -q '^static void DMMSWSMDismissOtherFullScreen(' "$3"; }
}
run() {   # run <hdr> <M08> <M13> <dir> <shipped> <flags> [q]
    local d="$4"; mkdir -p "$d/statusbar" "$d/tools"
    cp "$1" "$d/statusbar/SMOneFullScreen.h"; cp "$SW" "$d/statusbar/SMWindowKey.h"; cp test-smonefull.m "$d/tools/"
    extract "$2" "$3" "$d/x.inc" "$5" || { echo "could not cut the functions out"; return 98; }
    clang $CF $6 -DMSBD_SM_ONE_FULLSCREEN_SHIPPED="$5" -DSMOF_EXTRACT="\"$d/x.inc\"" -o "$d/t" "$d/tools/test-smonefull.m" >"$d/build.log" 2>&1 || { [ -z "$7" ] && cat "$d/build.log"; return 99; }
    if [ -n "$7" ]; then "$d/t" >"$d/run.log" 2>&1; else "$d/t"; fi
}
echo "-- 1. rules and as-built functions"
run "$H" "$M08" "$M13" "$W/r" 1 "-O2" || note_fail "as-built run (shipped)"
if [ -n "$SAN" ]; then run "$H" "$M08" "$M13" "$W/rs" 1 "-O1 -g $SAN" q && echo "PASS  ASan + UBSan run clean" || { tail -n 20 "$W/rs/run.log"; echo "FAIL  ASan + UBSan run"; note_fail "sanitizer run"; }
else echo "SKIP  ASan + UBSan (not available on this host)"; fi
run "$H" "$M08" "$M13" "$W/h" 0 "-O2" || note_fail "held run (must show the 1.8.9.5 order dependence)"

echo "-- 2. wiring"
wiring() {   # wiring <hdr> <M08> <M13> [q]: 0 when every call site is as designed
    local h="$1" m8="$2" m13="$3" q="${4:-}" bad=0
    local JOIN ASK BRING FWD
    JOIN=$(fnb "$m13" "static BOOL DMMSWSMJoin(id ctx, id act, NSString *key) {")
    ASK=$(awk '/^static BOOL DMMSWSMAskedBringHere\(/ && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$m13")
    BRING=$(fnb "$m8" "static void DMSMJoinBringsForward(id ctx, id act, id mine, id desk, NSDictionary *map, id identity, BOOL held) {")
    FWD=$(fnb "$m8" "static void DMSMWindowsForward(BOOL forward) {")
    chk() { if eval "$1"; then [ -z "$q" ] && echo "PASS  $2"; else [ -z "$q" ] && echo "FAIL  $2"; bad=1; fi; }
    chk 'grep -q "^#define MSBD_SM_ONE_FULLSCREEN_SHIPPED 1$" "$h"' "hold switch MSBD_SM_ONE_FULLSCREEN_SHIPPED defaults to 1 (shipped)"
    chk 'printf "%s\n" "$JOIN" | grep -qF "if (written && others.count && MSBDSMJoinArrivesFullScreen(mine != nil, windowed, attrs && DMSMAttrsFullScreen(attrs))) {" && printf "%s\n" "$JOIN" | grep -qF "DMMSWSMDismissOtherFullScreen(others, rec);"' "Mac Switcher join: a window arriving full screen (new, or back full screen) sends the desktop's other full-screen windows away"
    chk 'printf "%s\n" "$ASK" | grep -qF "if (here.count && DMSMAttrsFullScreen(src[2])) DMMSWSMDismissOtherFullScreen(here, rec);"' "Mac Switcher bring-here (SpringBoard's transition): every stage of the desktop"
    chk 'printf "%s\n" "$BRING" | grep -qF "if (DMSMAttrsFullScreen(map[mine])) {" && printf "%s\n" "$BRING" | grep -qF "DMSMDismissOtherFullScreen(desk, key);"' "engine's own join: a full-screen window brought forward sends the other away"
    chk 'printf "%s\n" "$FWD" | grep -qF "if (!fullItem && DMSMAttrsFullScreen(map[it]) && [DMSMItemKey(it) isEqualToString:full]) fullItem = it;"' "Send All to Back / Bring All to Front: the stage's full-screen window itself"
    chk 'fnb "$m8" "static void DMSMChrome(UIView *card) {" | grep -qF "if (wasShown && full) dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *fg in gCopies.allObjects) if (fg.window && !fg.window.hidden) [fg setNeedsLayout]; });"' "a window that comes to cover its display: its title bar goes and the menu bar is laid out for its lights"
    chk 'grep -q "^#include \"SMOneFullScreen.h\"" "$m8" && grep -q "^#include \"SMOneFullScreen.h\"" "$m13"' "both modules include SMOneFullScreen.h"
    return $bad
}
wiring "$H" "$M08" "$M13" || note_fail "wiring"

echo "-- 3. made-to-fail copies (each must fail)"
mtf() {   # mtf <name> <file: h|m08|m13> <perl substitution> [wiring]
    local name="$1" which="$2" sub="$3" mode="${4:-run}" d="$W/m_$1"
    mkdir -p "$d"; cp "$H" "$d/h"; cp "$M08" "$d/m08"; cp "$M13" "$d/m13"
    perl -0pi -e "$sub" "$d/$which"
    if cmp -s "$d/$which" "$([ "$which" = h ] && echo "$H" || { [ "$which" = m08 ] && echo "$M08" || echo "$M13"; })"; then echo "FAIL  MTF $name: the mutation did not apply"; note_fail "MTF $name did not apply"; return; fi
    local r
    if [ "$mode" = wiring ]; then wiring "$d/h" "$d/m08" "$d/m13" q; r=$?; [ $r -ne 0 ] && r=1
    else (run "$d/h" "$d/m08" "$d/m13" "$d/r" 1 "-O1" q) >/dev/null 2>&1; r=$?; fi
    if [ "$r" -ne 0 ] && [ "$r" -ne 98 ] && [ "$r" -ne 99 ]; then echo "PASS  MTF $name caught (rc $r)"; else echo "FAIL  MTF $name NOT caught (rc $r)"; note_fail "MTF $name not caught (rc $r)"; fi
}
mtf later-wins     h   's/if \(t != bestT\) return t > bestT;/if (t != bestT) return YES;/'
mtf no-tiebreak    h   's/return \[k compare:bestK\] == NSOrderedAscending;/return NO;/'
mtf arrives-new-only h 's/return \(!hasOwnRecord && !windowed\) \|\| attrsFullScreen;/return (!hasOwnRecord \&\& !windowed);/'
mtf keyin-first    m08 's/if \(MSBDSMFullPickBetter\(t, k, bestT, best\)\) \{ best = k; bestT = t; \}/if (!best \&\& MSBDSMFullPickBetter(t, k, bestT, best)) { best = k; bestT = t; }/'
mtf shape-ignored  m08 's/if \(!k.length \|\| DMSMKeepsTitleBar\(k\)\) continue;/if (!k.length) continue;/'
mtf by-size-only   m08 's/return bar && !bar.hidden && !DMSMCardIsFullSize\(card\);/return (bar || card) \&\& !DMSMCardIsFullSize(card);/'
mtf by-bar-only    m08 's/return bar && !bar.hidden && !DMSMCardIsFullSize\(card\);/return bar \&\& !bar.hidden;/'
mtf first-stage    m13 's/for \(id st in stages\) DMSMDismissOtherFullScreen\(st, keep\);/if (stages.count) DMSMDismissOtherFullScreen(stages.firstObject, keep);/'
mtf no-keep        m13 's/ \|\| DMSMKeyCovers\(keep, w\[3\]\)\) continue;/) continue;/'
mtf join-old       m13 's/if \(written && others.count && MSBDSMJoinArrivesFullScreen\(mine != nil, windowed, attrs && DMSMAttrsFullScreen\(attrs\)\)\) \{/if (written \&\& others.count \&\& !mine \&\& !windowed) {/' wiring
mtf bring-none     m08 's/if \(DMSMAttrsFullScreen\(map\[mine\]\)\) \{/if (0) {/' wiring
mtf fwd-first      m08 's/ && \[DMSMItemKey\(it\) isEqualToString:full\]\) fullItem = it;/) fullItem = it;/' wiring

if [ "$rc" -eq 0 ]; then echo "test-smonefull: PASS"; else echo "test-smonefull: FAIL -- failed:$FAILS"; fi
exit $rc
