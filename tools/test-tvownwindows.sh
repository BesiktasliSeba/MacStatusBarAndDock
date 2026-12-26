#!/bin/bash
# FEATURE: ext15-own-windows
# Mac test, by text, of our own windows (Finder, TextEdit, Activity Monitor) on an external display (statusbar/MSBDNativeWindowDisplay.h, its
# seams in statusbar/MSBDNativeWindowFinder.m, statusbar/Ext15OwnWindows.h): a window shown on a display is never in the iPad's list of windows
# and never the iPad's active window; every seam is inside the build switch and asks the display first; the windows come to the iPad when the
# display's desktop goes; the keyboard goes back to the apps when the pointer leaves the display or an app's window is the active one; "asked on
# the display" needs the pointer there and a click a moment old. Then copies made to fail, each of which the same checks must catch. Nothing is
# compiled.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
WD=../statusbar/MSBDNativeWindowDisplay.h; NW=../statusbar/MSBDNativeWindowFinder.m; OW=../statusbar/Ext15OwnWindows.h; XD=../statusbar/Ext15Desktop.m
fails=0
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
# check WD NW OW: prints FAIL lines, returns 1 on any
check() {
  local wd="$1" nw="$2" ow="$3" bad=0 out
  # 1 the display's file: the iPad's list only where a window comes over to the iPad; the iPad's active window never
  [ "$(grep -c '\[gNativeWindows \(addObject\|insertObject\)' "$wd")" = 1 ] && fnf 'static void DWToIPad(DMNativeWindow *w, NSString *why) {' "$wd" | grep -q '\[gNativeWindows insertObject:w atIndex:0\]' \
    || { echo "FAIL  a window on the display is put in the iPad's list only when it comes over to the iPad"; bad=1; }
  grep -q 'gNativeActive' "$wd" && { echo "FAIL  the display's file never names the iPad's active window"; bad=1; }
  grep -q 'DMNativeSetActive(' "$wd" && { echo "FAIL  the display's file never makes a window the iPad's active one"; bad=1; }
  # 2 the seams: inside the build switch, never in its #else
  out=$(awk '/^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#else/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    /MSBDDisplayWin|MSBDDisplayFinder|MSBDDisplayDrag|onDisplay|MSBDDeskAsked|MSBDNativeWindowDisplay\.h/ { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; for (i = 1; i <= n; i++) if (st[i] == 2) ok = 0; if (!ok) print NR ": " $0 }' "$nw")
  [ -z "$out" ] || { echo "FAIL  a line for the display in the windows' source is outside the build switch:"; echo "$out" | cut -c1-150 | head -5; bad=1; }
  [ "$(grep -c '^#include "MSBDNativeWindowDisplay.h"' "$nw")" = 1 ] || { echo "FAIL  the display's file is included once"; bad=1; }
  # 3 the display is asked first: -show, DMNativeSetActive; a touch on another screen never reaches the iPad's windows
  awk '/^- \(void\)show \{$/ && !d {d=1; f=1; next} f{print; n++} n>=3{exit}' "$nw" | tr -d '\n' | grep -q '^#if MSBD_EXT15    if (DM_DISPDESK && MSBDDisplayWinShow(self)) return;.*#endif$' \
    || { echo "FAIL  -show asks the display before anything else"; bad=1; }
  fnf 'static void DMNativeSetActive(DMNativeWindow *w) {' "$nw" | sed -n 2,4p | tr -d '\n' | grep -q '^#if MSBD_EXT15    if (DM_DISPDESK && w && MSBDDisplayWinSetActive(w)) return;.*#endif$' \
    || { echo "FAIL  DMNativeSetActive asks the display before anything else"; bad=1; }
  fnf '__attribute__((noinline)) static void DMNativeTouchBegan(UITouch *t) {' "$nw" | grep -q 'if (t.window.screen && t.window.screen != \[UIScreen mainScreen\]) { DMNativeTouchElsewhere(t); return; }' \
    || { echo "FAIL  a touch on another screen is never taken for one on the iPad's windows"; bad=1; }
  awk '/^- \(void\)minimize \{/ && !d {d=1; f=1; next} f{print; n++} n>=3{exit}' "$nw" | tr -d '\n' | grep -q '^#if MSBD_EXT15    if (DM_DISPDESK && MSBDDisplayWinMinimize(self, NO)) return;.*#endif$' \
    || { echo "FAIL  -minimize asks the display before the iPad's strip and Dock are asked"; bad=1; }
  fnf '- (void)close {' "$nw" | grep -q 'if (DM_DISPDESK && MSBDDisplayWinClosed(self)) return;' || { echo "FAIL  a window closed on the display leaves the iPad's active window alone"; bad=1; }
  # 4 the display's desktop goes: its windows are the iPad's; a lock keeps them; the pointer leaves: the keyboard is the apps' again
  fnf 'static void XOwnWindowsParts(BOOL up, NSString *why) {' "$ow" | grep -q '^    MSBDDisplayWinsToIPad(why);' || { echo "FAIL  the windows come to the iPad when the display's desktop goes"; bad=1; }
  fnf 'static void XOwnWindowsPointerGone(void) {' "$ow" | grep -q 'MSBExt15OwnWindowKeys(NO);' || { echo "FAIL  the keyboard goes back to the apps when the pointer leaves the display"; bad=1; }
  fnf 'void MSBExt15OwnWindowKeys(BOOL take) {' "$ow" | grep -q 'if (take && (!gOnTV || !gTVWindow || gTVLocked)) take = NO;' || { echo "FAIL  SpringBoard takes the keyboard for a window there only while the pointer is there"; bad=1; }
  fnf 'static void DMNativeStepBack(NSString *why) {' "$nw" | grep -q 'if (DM_DISPDESK) { MSBDDisplayWinStepBack(why); MSBDDeskKeys(NO); }' || { echo "FAIL  the keyboard goes back to the apps when an app's window is the active one"; bad=1; }
  # 5 asked on the display: the pointer there, and a click there a moment old
  grep -q '^BOOL MSBExt15AskedOnTV(void) { return gOnTV && gTVRoot && gTVWindow && !gTVLocked && CACurrentMediaTime() - gTVMenuClickAt <= 1.5; }$' "$ow" \
    || { echo "FAIL  asked on the display: the pointer is there and a click there is a moment old"; bad=1; }
  fnf 'static BOOL MSBDDisplayWinShow(DMNativeWindow *w) {' "$wd" | grep -q 'if (w.superview || (gNativeWindows && \[gNativeWindows indexOfObjectIdenticalTo:w\] != NSNotFound)) return NO;' \
    || { echo "FAIL  a window of the iPad's stays the iPad's"; bad=1; }
  # 6 a click on the display's desktop: the windows step back BEFORE the click acts (a window that click opens stays the active one); a menu of
  #   ours open there: the keys are the menu's
  fnf 'static BOOL XOwnWindowsTake(int kind, CGPoint p, id event) {' "$ow" > "$W/take.txt"
  [ "$(grep -n 'MSBDDisplayWinStepBack(@"a click on the display.s desktop");' "$W/take.txt" | head -1 | cut -d: -f1)" -lt "$(grep -n '        MSBDDisplayDesktopClick(q, gDeskMods, bare);' "$W/take.txt" | head -1 | cut -d: -f1)" ] 2>/dev/null \
    && [ "$(grep -c 'MSBDDisplayWinStepBack(@"a click on the display.s desktop");' "$W/take.txt")" = 1 ] || { echo "FAIL  the windows step back before a click on the display's desktop acts"; bad=1; }
  sed -n 2,3p "$W/take.txt" | tr -d '\n' | grep -q 'if (kind == XLayerKey) XDeskModKey(event);    if (kind == XLayerKey && MSBExt15MenuOpen()) return NO;' || { echo "FAIL  with a menu of ours open on the display the keys are the menu's"; bad=1; }
  # 7 a file drag there: where its picture rides, what it is over and where it lands are asked of the display first; a held press there opens no menu
  grep -q '^    if (DM_DISPDESK) { UIView \*onDisplay = MSBDDisplayDragHost(d); if (onDisplay) return onDisplay; }' "$nw" || { echo "FAIL  a drag out of a window on the display rides on that display"; bad=1; }
  fnf '__attribute__((noinline)) static void DMFinderDragMove(' "$nw" | grep -q '^    if (DM_DISPDESK && MSBDDisplayDragMove(d, sp, option)) return;' || { echo "FAIL  a drag on the display asks the display what it is over"; bad=1; }
  fnf 'static void DMFinderDragEnd(' "$nw" | grep -q '^    if (DM_DISPDESK && MSBDDisplayDragEnd(d, sp, drop, option)) return;' || { echo "FAIL  a drag on the display ends on the display"; bad=1; }
  awk '/^- \(void\)dm_dragPress:/{f=1} f{print} f && /^}/{exit}' "$nw" | grep -B3 '^                \[s dm_menuByHoldIn:v at:down of:held\];' | tr -d '\n' | grep -q '#if MSBD_EXT15                if (DM_DISPDESK && MSBDDisplayWinIs(s)) return;.*#endif                \[s dm_menuByHoldIn:v at:down of:held\];' \
    || { echo "FAIL  a held press in a window on the display opens no menu (the secondary click does)"; bad=1; }
  # 8 what has to reach a window by what it shows goes through every window of ours, the ones on the display too; closing Finder's windows as well
  fnf 'static NSArray<DMNativeWindow *> *DMNativeWindowsEverywhere(void) {' "$nw" | tr -d '\n' | grep -q '#if MSBD_EXT15    return MSBDDisplayWinsWith(gNativeWindows);#else    return \[gNativeWindows copy\];#endif' \
    && fnf 'static NSArray<DMNativeWindow *> *MSBDDisplayWinsWith(NSArray<DMNativeWindow *> *ipads) {' "$wd" | grep -q '\[all arrayByAddingObjectsFromArray:gDWList\]' || { echo "FAIL  every window of ours: the iPad's and the display's"; bad=1; }
  local f
  for f in 'static void DMQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) {' '- (DMQuickLookWindow *)dm_quickLookWindow {' 'static NSSet<NSString *> *DMFinderShownFolders(void) {' 'static void DMFinderSizeDone(NSString *path, int state, const void *owner) {' 'static void DMFinderDrivesCheck(NSString *why) {' 'static BOOL DMTextWindowOpen(NSString *path, dispatch_block_t otherwise) {' 'static void DMDriveEjectingChanged(void) {' 'static void DMFinderApplyPref(void) {'; do
    fnf "$f" "$nw" > "$W/every.txt"
    { grep -q 'in DMNativeWindowsEverywhere())' "$W/every.txt" && ! grep -q 'in gNativeWindows)\|in \[gNativeWindows copy\])' "$W/every.txt"; } || { echo "FAIL  a window on the display is left out: $f"; bad=1; }
  done
  # 9 a plain key is typed only into a field or a text that can be changed: a PDF's page is a key input too, and the arrows are the preview's
  { fnf 'MSBD_INTERNAL BOOL MSBDDisplayWinKey(long code, long mods, BOOL down, NSString *typed, NSString *plain) {' "$wd" | grep -q '^    if (field && DWTypes(field) && !command && code != 41) {' \
    && grep -q '^static BOOL DWTypes(UIResponder \*r) { return \[r isKindOfClass:\[UITextField class\]\] || (\[r isKindOfClass:\[UITextView class\]\] && ((UITextView \*)r).editable); }$' "$wd"; } \
    || { echo "FAIL  a plain key is typed only into a field or a text that can be changed"; bad=1; }
  return $bad
}
check "$WD" "$NW" "$OW" && echo "PASS  our windows on a display: 31 wiring checks" || fails=1
fnf 'static void XLeaveTV(double xFraction) {' "$XD" | grep -q '^    XOwnWindowsPointerGone();$' && echo "PASS  the display's desktop tells our windows that the pointer left" || { echo "FAIL  the display's desktop tells our windows that the pointer left"; fails=1; }
# Made to fail: a copy of one of the three files with one thing broken.
mut() {   # mut NAME wd|nw|ow 'sed expression'
  local wd="$WD" nw="$NW" ow="$OW" src
  case $2 in wd) src="$WD"; wd="$W/$1";; nw) src="$NW"; nw="$W/$1";; ow) src="$OW"; ow="$W/$1";; esac
  sed "$3" "$src" > "$W/$1"
  if cmp -s "$src" "$W/$1"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if check "$wd" "$nw" "$ow" > "$W/out-$1.txt"; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/out-$1.txt") check(s))"; fi
}
mut in-the-ipads-list wd 's|    if (!mine) \[gDWList addObject:w\];|    if (!mine) [gNativeWindows addObject:w];|'
mut the-ipads-active-window wd 's|^    gDWActive = w;$|    gDWActive = w; gNativeActive = w;|'
mut ipad-window-taken-over wd 's|if (w.superview \|\| (gNativeWindows \&\& \[gNativeWindows indexOfObjectIdenticalTo:w\] != NSNotFound)) return NO;|if (w.superview) return NO;|'
mut show-never-asks nw 's|^    if (DM_DISPDESK \&\& MSBDDisplayWinShow(self)) return;.*$|    (void)0;|'
mut minimize-asks-the-ipads-strip nw 's|^    if (DM_DISPDESK \&\& MSBDDisplayWinMinimize(self, NO)) return;.*$|    (void)0;|'
mut seam-outside-the-switch nw 's|^    if (DM_DISPDESK \&\& MSBDDisplayWinClosed(self)) return;.*$|#endif\n    if (MSBDDisplayWinClosed(self)) return;\n#if MSBD_EXT15|'
mut tv-touch-on-ipad-windows nw 's|^    if (t.window.screen \&\& t.window.screen != \[UIScreen mainScreen\]) { DMNativeTouchElsewhere(t); return; }.*$|    (void)0;|'
mut windows-lost-with-the-display ow 's|^    MSBDDisplayWinsToIPad(why);.*$|    (void)0;|'
mut keyboard-kept-after-leaving ow '/^static void XOwnWindowsPointerGone(void) {$/,/^}$/ s|    MSBExt15OwnWindowKeys(NO);||'
mut keyboard-kept-under-an-app nw 's|^    if (DM_DISPDESK) { MSBDDisplayWinStepBack(why); MSBDDeskKeys(NO); }|    if (DM_DISPDESK) { MSBDDisplayWinStepBack(why); }|'
mut opened-window-steps-back ow 's|^        if (bare) MSBDDisplayWinStepBack(@"a click on the display.s desktop");.*$||; s|^        if (bare) MSBExt15OwnWindowKeys(YES);|        if (bare) { MSBDDisplayWinStepBack(@"a click on the display'"'"'s desktop"); MSBExt15OwnWindowKeys(YES); }|'
mut menu-keys-taken-by-a-window ow 's|^    if (kind == XLayerKey \&\& MSBExt15MenuOpen()) return NO;.*$||'
mut drag-picture-on-the-ipad nw 's|^    if (DM_DISPDESK) { UIView \*onDisplay = MSBDDisplayDragHost(d); if (onDisplay) return onDisplay; }.*$|    (void)0;|'
mut drag-ends-on-the-ipad nw 's|^    if (DM_DISPDESK \&\& MSBDDisplayDragEnd(d, sp, drop, option)) return;.*$|    (void)0;|'
mut hold-menu-under-a-cursor nw 's|^                if (DM_DISPDESK \&\& MSBDDisplayWinIs(s)) return;.*$|                (void)0;|'
mut sizes-never-arrive-there nw '/^static void DMFinderSizeDone(/,/^}/ s|in DMNativeWindowsEverywhere())|in [gNativeWindows copy])|'
mut text-file-opens-twice nw '/^static BOOL DMTextWindowOpen(/,/^}/ s|in DMNativeWindowsEverywhere())|in gNativeWindows)|'
mut every-window-but-the-displays wd 's|^    return gDWList.count ? \[all arrayByAddingObjectsFromArray:gDWList\] : all;$|    return all;|'
mut a-pdf-keeps-the-arrows wd 's|^    if (field \&\& DWTypes(field) \&\& !command|    if (field \&\& !command|'
mut a-locked-text-is-typed-in wd 's|((UITextView \*)r).editable); }$|YES); }|'
mut asked-anywhere ow 's|^BOOL MSBExt15AskedOnTV(void) { return gOnTV \&\& |BOOL MSBExt15AskedOnTV(void) { return |'
[ $fails = 0 ] && echo "test-tvownwindows: wiring and made-to-fail copies pass" || { echo "test-tvownwindows: FAILED"; exit 1; }
