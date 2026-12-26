#!/bin/bash
# FEATURE: system-utils
# test-memitem.sh -- the Memory Monitor's item is one of the bar's own things everywhere (652): gone where the bar closes up (the Lock Screen, Split View's
# second half, Slide Over, a bar under 300 pt), its button is ours for a tap and a click, and a pull down from the top edge over it is Control Center's.
# TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/statusbar; L=$D/MSBDBarLayout.x; K=$D/MSBDBarLook.x; fails=0
fn() { awk -v h="$2" 'index($0, h) && /^(static|MSBD|__attribute__)/ && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
site "a bar under 300 pt: item and button go with the others" "grep -F 'const void *keys[] = { ' '$L' | grep -F 'kSSHIconKey, kSSHButtonKey, kVPNIconKey' | grep -qF 'kMemMenuIconKey, kMemMenuButtonKey,'"
site "the Lock Screen, Split View's second half, Slide Over: gone before anything closes up, also with no status icons there" \
  "fn '$K' 'BOOL DMLayoutWithoutClock(UIView *fg) {' | awk '/kMemMenuIconKey\)\)\.hidden = YES;/{a=NR} /kMemMenuButtonKey\)\)\.hidden = YES;/{b=NR} /if \(!trailing\) \{/{c=NR} END{exit !(a && b && c && a < c && b < c)}'"
site "a tap or click on it is ours, not iPadOS's status bar action" "fn '$L' 'static BOOL DMPointOverOurControl(' | grep -qF 'kMemMenuButtonKey,'"
site "iPadOS 16's replayed touch finds it" "fn '$L' 'UIView *DMBarControlAtScreenPoint(CGPoint p) {' | grep -qF 'CGRectContainsPoint(mem.frame, q)) return mem;'"
site "the pull from the top edge over it opens Control Center" "fn '$L' 'static BOOL DMOurStatusIconsEdge(' | grep -qF '{kMemMenuIconKey, kMemMenuButtonKey}'"
site "it comes back with the next layout of a whole bar" "fn '$D/MSBDSystemUtilities.m' 'static CGFloat DMMemMonLayoutIcon(' | grep -qF 'pill.hidden = btn.hidden = NO;'"
[ $fails = 0 ] && echo "test-memitem: all pass" || { echo "test-memitem: FAILED"; exit 1; }
