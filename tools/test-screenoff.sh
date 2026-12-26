#!/bin/bash
# test-screenoff.sh -- the Downloads stack and the question about a new resolution when the screen goes off or the iPad locks (677). TREE=<dir>: another tree,
# e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
T=${TREE:-..}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}$/) {exit}' "$1"; }
build() {   # $1 Downloads.m, $2 MSBDDisplayRegistry.m, $3 dir
  mkdir -p "$3"; local n="com.besiktasliseba.test-screenoff.$$.${3##*/}"
  fn "$1" 'static BOOL DMDLScreenDark(void) {' | sed "s/com\.apple\.springboard\.hasBlankedScreen/$n/" > "$3/so-dark.inc"; { fn "$1" '- (void)putBackLifted {'; grep -m1 '^- (BOOL)frontOfItsTap {' "$1"; fn "$1" '- (void)startDockWatch {'; fn "$1" 'static void DMFrontAppChangedCallback('; } > "$3/so-watch.inc"
  grep -qF '    if (self.dragLifted) { self.dismissAfterDrag = YES; return; }' "$1" || { echo "FAIL  -dismissAnimated: no longer waits for an item on the finger: the stand-in differs"; return 1; }
  { fn "$2" 'static BOOL DMKeepCardMayShow(void) {'; echo 'static NSTimer *gDMMoreSpaceTimer; static __weak UIView *gDMMoreSpaceQuestion; static NSMutableDictionary *gDMMoreSpaceStartReverts; static BOOL gThere = YES; static BOOL DMMoreSpaceThere(NSString *d) { return gThere; }'; fn "$2" 'static void DMMoreSpaceAsk('; } > "$3/so-ask.inc"
  grep -q DockWatch "$3/so-watch.inc" && grep -q MoreSpaceAsk "$3/so-ask.inc" || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -DSO_NAME="\"$n\"" -framework Foundation -framework QuartzCore -framework CoreGraphics -I"$3" -o "$3/t" test-screenoff.m; }
D=$T/dock/Downloads.m; R=$T/statusbar/MSBDDisplayRegistry.m
build "$D" "$R" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k" a=$D b=$R; mkdir -p "$d"; if [ "$2" = D ]; then perl -0pe "$3" "$D" > "$d/c"; a=$d/c; cmp -s "$d/c" "$D" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; else perl -0pe "$3" "$R" > "$d/c"; b=$d/c; cmp -s "$d/c" "$R" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; fi
    build "$a" "$b" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    ( "$d/t" > "$d/o.txt" 2>&1; echo $? > "$d/rc"; echo "$1" > "$d/name" ) & }
  mtf "the stack does not hear of the dark screen, as up to 1.9.5.2" D 's/if \(DMDLScreenDark\(\)\) \{/if (0 \&\& DMDLScreenDark()) {/'
  mtf "the tap's own app in front closes it (P1x, as up to 1.9.5.2)" D 's/CACurrentMediaTime\(\) - self\.openedAt < 1\.2/0/'
  mtf "the look does not take the new app as its own" D 's/\[me frontOfItsTap\]\) front = frontNow;/[me frontOfItsTap]) return;/'
  mtf "the time does not begin with each opening" D 's/    self\.openedAt = CACurrentMediaTime\(\);\n/    if (!self.openedAt) self.openedAt = -100;\n/'
  mtf "an item on the finger is asked first" D 's/(        if \(DMDLScreenDark\(\)\) \{.*?\n        \}\n)(        if \(me\.dragLifted\)[^\n]*\n)/$2$1/s'
  mtf "the item stays on the finger and the panel with it, as up to 1.9.5.2 (681)" D 's/(the screen went off: the panel closes"\);\n            \[timer invalidate\];) \[me putBackLifted\];/$1/'
  mtf "the first question over the Lock Screen (681)" R 's/        if \(!DMKeepCardMayShow\(\)\) return;[^\n]*\n//'
  mtf "the question comes back over the Lock Screen, as up to 1.9.5.2" R 's/ && !gOverlay && DMKeepCardMayShow\(\)\)/ \&\& !gOverlay)/; s/        if \(!DMKeepCardMayShow\(\)\) return;[^\n]*\n//'
  mtf "the question comes back over Control Center (701)" R 's/ && !DMControlCenterActive\(\)//'
  mtf "the question comes back in a Guided Access session (701)" R 's/ && !MSBDGuidedAccessActive\(\); \}/; }/'
  mtf "a display that is gone is asked about, as up to 1.9.5.2" R 's/ && missing >= 5\)/ \&\& missing >= 500)/'
  mtf "a display that is gone comes back in the resolution nobody kept, as up to 1.9.5.2" R 's/            else if \(!listed\) \{/            else if (0) {/'
  wait; for d in "$W"/m*; do [ -f "$d/rc" ] || continue; if [ "$(cat "$d/rc")" != 0 ] && grep -q '^test-screenoff: ' "$d/o.txt"; then echo "PASS  mtf $(cat "$d/name"): caught"; else echo "FAIL  mtf $(cat "$d/name"): not caught"; fails=1; fi; done
fi
[ $fails = 0 ] && echo "test-screenoff: all pass" || { echo "test-screenoff: FAILED"; exit 1; }
