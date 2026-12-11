#!/bin/bash
# test-smoothdrag.sh: Mac logic, site, and made-to-fail test for smooth drag start (1.8.9.2):
#  1. Pure-C state machine (common/SmoothDrag.h, tools/test-smoothdrag.c): zero frame-1 jump, monotonic catch-up
#     on reversal, fast-flick 260 pt single-touch allowance, stale/mismatched/2-finger rejection, mid-drag multi-touch
#     immunity and handoff, short-nudge and lift catch-up, and 1,000-tick zero-sync Sticky Notes page dirty state machine.
#  2. Site checks across StatusBar.x (Zetsu, MilkyWay4, Aerial 3.0/5.x, Stage Manager), NativeWindow.h, DesktopNotes.h,
#     Desktop.h, and crashmap-rules.txt.
#  3. Made-to-fail mutation copies of SmoothDrag.h and each wired source file (every mutation must fail).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)

run_logic() {
  local H=$1 D=$2
  mkdir -p "$D/common" "$D/tools"
  cp "$H" "$D/common/SmoothDrag.h"
  cp test-smoothdrag.c "$D/tools/test-smoothdrag.c"
  clang -std=c11 -O2 -Wall -Wextra -Werror -I"$D/common" "$D/tools/test-smoothdrag.c" -lm -o "$D/tsd" 2>"$D/cc.txt" || return 99
  "$D/tsd" >"$D/out.txt" 2>&1 || return 1
  return 0
}

run_asan() {
  local H=$1 D=$2
  mkdir -p "$D/common" "$D/tools"
  cp "$H" "$D/common/SmoothDrag.h"
  cp test-smoothdrag.c "$D/tools/test-smoothdrag.c"
  clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$D/common" "$D/tools/test-smoothdrag.c" -lm -o "$D/tsd-asan" 2>"$D/cc.txt" || return 99
  ASAN_OPTIONS=detect_leaks=0 "$D/tsd-asan" >"$D/out.txt" 2>&1 || return 1
  return 0
}

sites() {
  local SB=$1 NW=$2 DN=$3 DK=$4 CR=$5 q=$6 rc=0
  ck() {
    if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"
    else [ -n "$q" ] || echo "FAIL  $1"; rc=$((rc + 1)); fi
  }
  fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

  ck "StatusBar.x: Zetsu grip resize and title-bar move use weak DMWeakTouchBox (never nonretainedObjectValue on UITouch) and blend via MSBDSmoothAdvance" \
    "grep -qF '[DMWeakTouchBox boxWithTouch:t]' '$SB' \
     && ! grep -qF 'valueWithNonretainedObject:t]' '$SB' \
     && ! grep -qF 'valueWithNonretainedObject:touch]' '$SB' \
     && grep -qF 'double lim = MSBDSmoothMaxBefore(same, same ? (dt.timestamp - downTs) : 0.0);' '$SB' \
     && grep -qF 'self.caught = MSBDSmoothAdvance(self.caught, since.x, since.y, b.x, b.y, end);' '$SB' \
     && grep -qF 'double caught = MSBDSmoothAdvance([start[3] doubleValue], since.x, since.y, b.x, b.y, end);' '$SB'"
  ck "StatusBar.x: MilkyWay4 resize and title-bar catch-up use DMWeakTouchBox + MSBD_SMOOTH_MAX_AGE freshness guard and MSBDSmoothAdvance" \
    "grep -qF '[DMWeakTouchBox boxWithTouch:touch]' '$SB' \
     && [ \$(grep -c 'MSBDSmoothAdvance(\\[dv\\[2\\] doubleValue\\]' '$SB') = 2 ] \
     && [ \$(grep -c 'BOOL fresh = down.count >= 4 && (CACurrentMediaTime() - \\[down\\[3\\] doubleValue\\]) <= MSBD_SMOOTH_MAX_AGE;' '$SB') = 2 ] \
     && [ \$(grep -c 'double lim = fresh ? MSBDSmoothMaxBefore(same, same ? (dt.timestamp - downTs) : 0.0) : 0.0;' '$SB') = 2 ]"
  ck "StatusBar.x: Aerial 3.0 / 5.0 / 5.1 DMA5DragFollow blends pre-pan offset, follows the drag finger under multi-touch, and hands off cleanly" \
    "fn '$SB' 'static void DMA5DragFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL began) {' | grep -qF 'st.caught = MSBDSmoothAdvance(st.caught, since.x, since.y, st.before.x, st.before.y, end);' \
     && fn '$SB' 'static void DMA5DragFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL began) {' | grep -qF 'if (live) now = [ft locationInView:stage.superview];' \
     && fn '$SB' 'static void DMA5DragFollow(UIView *stage, UIPanGestureRecognizer *g, BOOL began) {' | grep -qF 'st.handed = YES;'"
  ck "StatusBar.x: Stage Manager title-bar drag uses MSBDSmoothMaxBefore and MSBDSmoothAdvance" \
    "fn '$SB' '- (void)dm_pan:(UIPanGestureRecognizer *)g {' | grep -qF 'MSBDSmoothMaxBefore(YES, dt.timestamp - _downStamp)' \
     && fn '$SB' '- (void)dm_pan:(UIPanGestureRecognizer *)g {' | grep -qF '_caught = MSBDSmoothAdvance(_caught, since.x, since.y, b.x, b.y, end);'"
  ck "NativeWindow.h: Finder / TextEdit / Activity Monitor / Display Settings move and resize use SmoothDrag.h" \
    "fn '$NW' '- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {' | grep -qF 'MSBDSmoothDragNoteDown(&_moveDrag,' \
     && fn '$NW' '- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {' | grep -qF 'MSBDSmoothDragNoteDown(&_resizeDrag,' \
     && fn '$NW' '- (void)dm_move:(UIPanGestureRecognizer *)g {' | grep -qF 'MSBDSmoothDragStep(&_moveDrag,' \
     && fn '$NW' '- (void)dm_resize:(UIPanGestureRecognizer *)g {' | grep -qF 'MSBDSmoothDragStep(&_resizeDrag,'"
  ck "DesktopNotes.h: Sticky Note editor move/resize and idle note lift use SmoothDrag.h" \
    "grep -qF 'MSBDSmoothDragNoteDown(&_moveDrag,' '$DN' && grep -qF 'MSBDSmoothDragNoteDown(&_resizeDrag,' '$DN' \
     && fn '$DN' '- (void)dm_noteResize:(UIPanGestureRecognizer *)g {' | grep -qF 'CGPoint tr = [ed dm_smoothResize:g inView:host];' \
     && fn '$DN' '- (void)dm_noteMove:(UIPanGestureRecognizer *)g {' | grep -qF 'CGPoint d = [ed dm_smoothMove:g inView:host];' \
     && fn '$DN' '- (void)dm_noteDragTo:(CGPoint)sp {' | grep -qF 'MSBDSmoothLiftPoint(sp.x, sp.y, _notes.liftAt.x, _notes.liftAt.y, _notes.liftBefore.x, _notes.liftBefore.y,'"
  ck "DesktopNotes.h & Desktop.h: Sticky Notes other-pages tick skips work at rest via MSBDPagesNeedSync and marks dirty on SBIconListView layout" \
    "fn '$DN' '- (void)dm_notePagesTick {' | grep -qF 'DMStickyWatchListLayout();' \
     && fn '$DN' '- (void)dm_notePagesTick {' | grep -qF 'if (!_notes.dragging && ![_notes dm_pagesNeedSyncShown:(DMStickyShown() && !_editing) gen:gNotesGen scroll:fastScroll area:[self dm_area]]) return;' \
     && grep -qF 'MSBDPagesNeedSync(&_pagesSync,' '$DN' && grep -qF '[self dm_noteMarkPagesDirty];' '$DK'"
  ck "Desktop.h & crashmap-rules.txt: Desktop icon drag eases grab via MSBDSmoothDesktopGrab while keeping hit-test sp unshifted; DMStickyListLayout transparent" \
    "fn '$DK' '- (void)dm_smoothSyncGrabAt:(CGPoint)sp ended:(BOOL)ended {' | grep -qF 'MSBDSmoothDesktopGrab(_dragTrueGrab.x, _dragTrueGrab.y, _dragLiftBefore.x, _dragLiftBefore.y,' \
     && [ \$(fn '$DK' '- (void)dm_event:(UIEvent *)e {' | grep -cF '[self dm_smoothSyncGrabAt:sp ended:') = 2 ] \
     && [ \$(fn '$DK' '- (void)dm_event:(UIEvent *)e {' | grep -cF 'DMFinderDragMove(sp, option);') = 2 ] \
     && fn '$DK' '- (void)dm_event:(UIEvent *)e {' | grep -qF 'DMFinderDragEnd(sp, drop, option);' \
     && awk '/^sym MacStatusBarCore \\^_\\*DMStickyListLayout\\$ transparent$/{a=NR} /^sym MacStatusBarCore \\^\\(_\\*\\(DMSticky\\|MSBDSticky\\)\\[A-Z\\]/{b=NR} END{exit !(a && b > a)}' '$CR'"
  return $rc
}

H0=../common/SmoothDrag.h
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; SB0="$W/m07/StatusBar.x"
NW0=../statusbar/MSBDNativeWindowFinder.m
DN0=../statusbar/MSBDDesktopNotes.m
DK0=../statusbar/MSBDDesktopNotes.m
CR0=crashmap-rules.txt

fails=0
echo "== pure-C logic suite (-O2 and ASan/UBSan)"
if run_logic "$H0" "$W/logic"; then cat "$W/logic/out.txt"; else cat "$W/logic/cc.txt" "$W/logic/out.txt" 2>/dev/null; echo "FAIL  pure-C logic suite"; fails=1; fi
if run_asan "$H0" "$W/asan"; then echo "PASS  ASan + UBSan clean (7/7)"; else cat "$W/asan/cc.txt" "$W/asan/out.txt" 2>/dev/null; echo "FAIL  ASan + UBSan"; fails=1; fi

echo "== site checks"
sites "$SB0" "$NW0" "$DN0" "$DK0" "$CR0" "" || fails=1

echo "== made-to-fail copies (each must fail)"
k=0
mtf() {
  local what=$1 which=$2 old=$3 new=$4 D="$W/m$((++k))"
  mkdir -p "$D"
  local h=$H0 sb=$SB0 nw=$NW0 dn=$DN0 dk=$DK0 cr=$CR0 src=""
  case $which in
    H)  src=$H0;  h="$D/SmoothDrag.h";;
    SB) src=$SB0; sb="$D/StatusBar.x";;
    NW) src=$NW0; nw="$D/NativeWindow.h";;
    DN) src=$DN0; dn="$D/DesktopNotes.h";;
    DK) src=$DK0; dk="$D/Desktop.h";;
    CR) src=$CR0; cr="$D/crashmap-rules.txt";;
  esac
  cp "$src" "$D/mut"
  if ! python3 -I -c 'import sys; p,o,n=sys.argv[1:4]; s=open(p).read(); assert o in s, "missing: "+o; open(p,"w").write(s.replace(o,n,1))' "$D/mut" "$old" "$new" 2>"$D/py.txt"; then
    echo "FAIL  made to fail ($what): mutation did not match"; fails=1; return
  fi
  case $which in H) cp "$D/mut" "$h";; SB) cp "$D/mut" "$sb";; NW) cp "$D/mut" "$nw";; DN) cp "$D/mut" "$dn";; DK) cp "$D/mut" "$dk";; CR) cp "$D/mut" "$cr";; esac
  local ok=0
  if [ "$which" = H ]; then
    run_logic "$h" "$D/r" && ok=1 || ok=0
  else
    sites "$sb" "$nw" "$dn" "$dk" "$cr" q && ok=1 || ok=0
  fi
  if [ $ok = 0 ]; then echo "PASS  caught: $what"
  else echo "FAIL  not caught: $what"; fails=1; fi
}

mtf "frame-1 jump restored (caught = 1 at PanBegan)" H "double step = hypot(sinceX, sinceY) / span;" "double step = 1.0;"
mtf "reversal rubber-band (caught drops when moving back)" H "return fmax(prevCaught, step);" "return step;"
mtf "fast-flick limit capped at 60 pt" H "if (sameSingleTouch && dt > 0.0005 && dt <= 0.25) return MSBD_SMOOTH_FLICK_LIMIT;" "if (0) return MSBD_SMOOTH_FLICK_LIMIT;"
mtf "two-finger pan allowed into single-touch smooth catch-up" H "if (!d->downActive || d->downCount != 1 || numTouches != 1) {" "if (!d->downActive) {"
mtf "Sticky Notes page sync always runs at rest (dirty check bypassed)" H "if (!changed) return false;" "if (0) return false;"
mtf "NativeWindow move bypasses MSBDSmoothDragStep" NW "MSBDSmoothDragStep(&_moveDrag," "(void)(&_moveDrag); //"
mtf "StickyNotes pages tick omits MSBDPagesNeedSync fast-out" DN "if (!_notes.dragging && ![_notes dm_pagesNeedSyncShown:(DMStickyShown() && !_editing) gen:gNotesGen scroll:fastScroll area:[self dm_area]]) return;" ""
mtf "Desktop icon drag omits smooth grab sync" DK "[self dm_smoothSyncGrabAt:sp ended:NO];" ""
mtf "Desktop smooth grab fails to converge to trueGrab (leaves offset)" H "*outGrabY = trueGrabY + beforeY * rem;" "*outGrabY = trueGrabY + beforeY;"
mtf "Zetsu regresses to raw valueWithNonretainedObject:t UAF" SB "[DMWeakTouchBox boxWithTouch:t]" "[NSValue valueWithNonretainedObject:t]"
mtf "MilkyWay4 regresses to raw valueWithNonretainedObject:touch UAF" SB "[DMWeakTouchBox boxWithTouch:touch]" "[NSValue valueWithNonretainedObject:touch]"
mtf "DMStickyListLayout transparent rule missing from crashmap" CR "sym MacStatusBarCore ^_*DMStickyListLayout$ transparent" ""

[ $fails = 0 ] && echo "test-smoothdrag: ALL PASS" || { echo "test-smoothdrag: FAILED"; exit 1; }
