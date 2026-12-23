#!/bin/bash
# FEATURE: ext15-own-windows
# Mac test, by text, of who has the keys and what a cut-off press does on an external display's desktop (statusbar/Ext15OwnWindows.h,
# statusbar/Ext15Desktop.m, statusbar/MSBDDesktopDisplay.h). Each check has a copy made to fail that it must catch. Nothing is compiled.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
OW=../statusbar/Ext15OwnWindows.h; XD=../statusbar/Ext15Desktop.m; DD=../statusbar/MSBDDesktopDisplay.h; OV=../statusbar/Ext15Overview.h; DS=../statusbar/Ext15Desks.h
fails=0
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
line() { grep -n -F -- "$1" "$2" | head -1 | cut -d: -f1; }
before() { local a b; a=$(line "$1" "$3"); b=$(line "$2" "$3"); [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; }
check() {   # check OW XD DD: prints FAIL lines, returns 1 on any
  local ow="$1" xd="$2" dd="$3" bad=0
  # 1 an app's window is the active one, or the pointer leaves the display: a name or a note typed in on its desktop ends, and its focus lock goes
  fnf 'static void XFocusScene(id scene, NSString *why) {' "$xd" > "$W/focus.txt"
  before '    if (scene) MSBDDisplayDesktopClick(CGPointZero, 0, NO);' 'keyboardFocusController' "$W/focus.txt" || { echo "FAIL  typing on the desktop there ends before an app's window is given the keyboard"; bad=1; }
  fnf 'static void XOwnWindowsPointerGone(void) {' "$ow" | grep -q '^    MSBDDisplayDesktopClick(CGPointZero, 0, NO);' || { echo "FAIL  typing on the desktop there ends when the pointer leaves the display"; bad=1; }
  # (that call is what ends it: the name, the note, the desktop's own keys)
  awk '/^- \(void\)dd_elsewhere:/{f=1} f{print} f && /^}/{exit}' "$dd" > "$W/elsewhere.txt"
  grep -q '\[self dm_endRename:YES\];' "$W/elsewhere.txt" && grep -q '\[self dm_noteEnd:why\];' "$W/elsewhere.txt" && grep -q '_hasKeys = NO;' "$W/elsewhere.txt" \
    && fnf 'MSBD_INTERNAL BOOL MSBDDisplayDesktopClick(' "$dd" | grep -q 'if (!onDesktop) { \[dd dd_elsewhere:@"a click elsewhere"\]; return NO; }' || { echo "FAIL  a click elsewhere ends the typing on the desktop there"; bad=1; }
  # 2 a right click on the bare desktop: our windows step back and the desktop has the keys BEFORE its menu opens (New Folder's name is typed there)
  fnf 'static BOOL XOwnWindowsTake(int kind, CGPoint p, id event) {' "$ow" > "$W/take.txt"
  awk '/^    if \(kind == XLayerRightClick\) \{$/{f=1} f{print} f && /^    }$/{exit}' "$W/take.txt" > "$W/right.txt"
  before 'if (!bare) return NO;' 'MSBDDisplayWinStepBack(' "$W/right.txt" && before 'MSBDDisplayWinStepBack(' 'return MSBDDisplayDesktopMenu(q);' "$W/right.txt" \
    && before 'MSBExt15OwnWindowKeys(YES);' 'return MSBDDisplayDesktopMenu(q);' "$W/right.txt" && before 'gTVActiveBundle = nil; XRelayoutTVBar();' 'return MSBDDisplayDesktopMenu(q);' "$W/right.txt" \
    || { echo "FAIL  a right click on the desktop there makes it the active one before its menu opens"; bad=1; }
  # 3 a press that is cut off is no drop: a window's touch is cancelled, the desktop's drag goes back without a write, and a lock does the same
  grep -qF 'kind == XLayerDrag ? UITouchPhaseMoved : gPressCancelled ? UITouchPhaseCancelled : UITouchPhaseEnded);' "$W/take.txt" || { echo "FAIL  a cut-off press in a window there is cancelled, not lifted"; bad=1; }
  grep -qF 'if (gPressCancelled) MSBDDisplayDesktopDragCancel(); else MSBDDisplayDesktopRelease(q);' "$W/take.txt" || { echo "FAIL  a cut-off drag on the desktop there is no release"; bad=1; }
  awk '/^- \(void\)dd_dragCancel \{$/{f=1} f{print} f && /^}/{exit}' "$dd" > "$W/cancel.txt"
  { [ -s "$W/cancel.txt" ] && ! grep -q '_places\[\|dm_savePlaces\|DMStickyChanged\|e\[@' "$W/cancel.txt" && grep -q '_notes.dragging = nil;' "$W/cancel.txt" && grep -q '_dragViews = nil;' "$W/cancel.txt" \
    && grep -q '\[self addSubview:v\];' "$W/cancel.txt" && grep -q 'MSBAnimateSpring(kMSBDSpringPlace' "$W/cancel.txt"; } || { echo "FAIL  a cut-off drag puts everything back and writes no place"; bad=1; }
  fnf 'MSBD_INTERNAL void MSBDDisplayDesktopRest(void) {' "$dd" > "$W/rest.txt"
  { grep -qF '[dd dd_dragCancel];' "$W/rest.txt" && ! grep -q 'dd_release' "$W/rest.txt"; } || { echo "FAIL  the iPad locks in a drag: what is in hand goes back, it is not let go"; bad=1; }
  return $bad
}
check "$OW" "$XD" "$DD" && echo "PASS  the keys and a cut-off press on a display's desktop: wiring" || fails=1
mut() {   # mut NAME ow|xd|dd 'sed expression'
  local ow="$OW" xd="$XD" dd="$DD" src
  case $2 in ow) src="$OW"; ow="$W/$1";; xd) src="$XD"; xd="$W/$1";; dd) src="$DD"; dd="$W/$1";; esac
  sed "$3" "$src" > "$W/$1"
  if cmp -s "$src" "$W/$1"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if check "$ow" "$xd" "$dd" > "$W/out-$1.txt"; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/out-$1.txt") check(s))"; fi
}
# The overview does not open, and no other desktop comes, while anything is in hand there: both name the same six drags (a file out of a Finder window,
# an icon or a note is the sixth, gLayerDrag).
busy() {   # busy OVERVIEW DESKS: prints a FAIL line and returns 1 when one of the six is missing in either
  local g bad=0 a b
  a=$(fnf 'static void XOvOpen(' "$1" | grep -F 'not while something is dragged'); b=$(grep -F 'static BOOL XDesksBusy(void) {' "$2")
  for g in gMoveBox gResizeApp gDragBundle gFileDrag gSysDrag gLayerDrag; do
    case "$a" in *"$g"*) ;; *) echo "FAIL  the overview opens under a drag ($g)"; bad=1;; esac
    case "$b" in *"$g"*) ;; *) echo "FAIL  another desktop comes under a drag ($g)"; bad=1;; esac
  done
  return $bad
}
busy "$OV" "$DS" && echo "PASS  the overview and the other desktops wait for what is in hand" || fails=1
sed 's/ || gLayerDrag) {/) {/' "$OV" > "$W/ov.h"
if cmp -s "$OV" "$W/ov.h"; then echo "FAIL  made to fail (overview-under-a-drag): the copy is not changed"; fails=1
elif busy "$W/ov.h" "$DS" > /dev/null; then echo "FAIL  made to fail (overview-under-a-drag): the check still passes"; fails=1; else echo "PASS  made to fail (overview-under-a-drag): caught"; fi
mut typing-kept-under-an-app xd 's|^    if (scene) MSBDDisplayDesktopClick(CGPointZero, 0, NO);$||'
mut typing-kept-after-leaving ow '/^static void XOwnWindowsPointerGone(void) {$/,/^}$/ s|^    MSBDDisplayDesktopClick(CGPointZero, 0, NO);.*$||'
mut note-kept-by-a-click-elsewhere dd 's|^    \[self dm_noteEnd:why\];$||'
mut right-click-leaves-the-window-active ow "s|^        MSBDDisplayWinStepBack(@\"a right click on the display's desktop\"); MSBExt15OwnWindowKeys(YES);\$||"
mut keys-after-the-menu ow "s|MSBDDisplayWinStepBack(@\"a right click on the display's desktop\"); MSBExt15OwnWindowKeys(YES);|MSBDDisplayWinStepBack(@\"a right click on the display's desktop\");|"
mut cut-off-press-lifted ow 's|gPressCancelled ? UITouchPhaseCancelled : UITouchPhaseEnded|UITouchPhaseEnded|'
mut cut-off-icon-let-go ow 's|if (gPressCancelled) MSBDDisplayDesktopDragCancel(); else MSBDDisplayDesktopRelease(q);|MSBDDisplayDesktopRelease(q);|'
mut cut-off-place-written dd '/^- (void)dd_dragCancel {$/,/^}$/ s|^    _placeDirty = YES;$|    _placeDirty = YES; [self dm_savePlaces];|'
mut lock-lets-go dd 's|^    \[dd dd_dragCancel\];$|    [dd dd_release:CGPointZero];|'
[ $fails = 0 ] && echo "test-tvdeskfocus: wiring and made-to-fail copies pass" || { echo "test-tvdeskfocus: FAILED"; exit 1; }
