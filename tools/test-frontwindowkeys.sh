#!/bin/bash
# test-frontwindowkeys.sh: the window in front asks for SpringBoard's keyboard focus when the keys went to an app kept behind or to SpringBoard
# itself with nothing of its own wanting them (385: Notes typing, a click in the Calculator's window -- no text field -- left the keys with
# SpringBoard and the arrows and Return reached the Home Screen behind the windows). The rule (statusbar/FrontWindowKeys.h) is run on the Mac
# (test-frontwindowkeys.m); then site checks on its three callers and on what SpringBoard keeps; then made-to-fail copies of the rule (each must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../statusbar/FrontWindowKeys.h S=../statusbar/MSBDWindowState.x D=../statusbar/MSBDDesktopNotes.m
rc=0
[ -f "$H" ] || { echo "FAIL  statusbar/FrontWindowKeys.h is missing"; exit 1; }
clang -O2 -Wall -Wno-unused-function -fobjc-arc -framework Foundation -o "$W/t" test-frontwindowkeys.m 2> "$W/cc.txt" || { cat "$W/cc.txt"; echo "FAIL  the rule did not build"; exit 1; }
"$W/t" || rc=1

echo "-- site checks"
fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1; print; next } f { print } f && /^[}]/ { exit }' "$1"; }
site() {   # $1 what, $2 0 when the check holds
  if [ "$2" = 0 ]; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
}
gate=$(fn "$S" 'MSBD_WINDOW_CORE_SHARED void DMKeyboardFocusBehindWindows(void) {')
printf '%s\n' "$gate" | tail -3 | grep -qF '    if (cameToFront && can && keyboard) DMFrontWindowTakesKeys(active, behind, @"it came to the front");'
site "the gate's pass: an app come to the front asks for the keys, after the windows behind are kept from them (its last step)" $?
follow=$(fn "$S" 'static void DMKeyboardFocusFollowsFrontWindow(void) {')
printf '%s\n' "$follow" | grep -qF 'if (!fb.length) { if (!focused && [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] && DMFrontWindowTakesKeys(front, nil,'
site "the front-window follow: the keys with SpringBoard itself are asked for the window in front (not left alone)" $?
printf '%s\n' "$follow" | grep -qF '(focus on Spotlight, a banner, nothing: left alone)'
[ $? != 0 ]; site "the front-window follow: the old \"nothing: left alone\" return is gone" $?
take=$(fn "$S" 'static BOOL DMFrontWindowTakesKeys(NSString *active, NSSet<NSString *> *behind, NSString *why) {')
printf '%s\n' "$take" | grep -qF 'MSBDFrontWindowAsksKeys(active, readable, holder, behind, YES, !holder.length && DMSpringBoardKeepsKeys())' &&
  printf '%s\n' "$take" | grep -qF 'if (!active.length || DMSMEngine() || !DMHardwareKeyboardAttached()) return NO;' &&
  printf '%s\n' "$take" | grep -qF 'if (focused && !holder.length) return NO;' &&
  printf '%s\n' "$take" | grep -qF 'DMKBUserFocusRequest(kfc, DMKBSceneForApp(active),'
site "DMFrontWindowTakesKeys: the rule decides, a hardware keyboard and a window engine of ours only, non-app scenes left alone, SpringBoard's own focus request (as a click)" $?
keeps=$(fn "$S" 'static BOOL DMSpringBoardKeepsKeys(void) {')
miss=""
for w in '!DMScreenOnAndUnlocked()' 'DMSwitcherVisible()' 'DMCoverSheetShown()' 'gMSWOpen' 'DMControlCenterActive()' 'DMSpotlightShown()' 'DMLibraryVisible()' \
         'gOverlay' 'gMenuWindow && !gMenuWindow.hidden' 'gDockMenuOpen' 'DMDesktopTypingNow()' 'MSBDCoreDesktopHasKeysNow()' '"MSBDDownloadsPanelShown"' 'DMNativeActiveApp()' 'MSBDCoreDeskSBTextInputTypingBut(nil, nil)'; do
  printf '%s\n' "$keeps" | grep -qF -- "$w" || miss="$miss $w"
done
[ -z "$miss" ]; site "SpringBoard keeps the keys for: the screen off or locked, the App Switcher, Cover Sheet, the Mac Switcher, Control Center, Spotlight, the App Library, our menus and dialogs, the Dock's menu, the desktop's typing and selection, the Downloads panel${miss:+ (missing:$miss)}" $?
now=$(fn "$S" 'static BOOL DMFrontWindowTakesKeysNow(NSString *why) {')
printf '%s\n' "$now" | grep -qF 'if (DMNativeActiveApp() || DMDesktopTypingNow()) return NO;' && printf '%s\n' "$now" | grep -qF 'DMKBGateList(&behind, &gateActive);'
site "the desktop's give-back: no ask with a native window active or the desktop typing; the gate's list read" $?
dk=$(fn "$D" 'static void DMDesktopKeysFocus(BOOL take) {')
printf '%s\n' "$dk" | grep -qF 'if (!gDesktopKeysToNative) MSBDCoreDeskFrontWindowTakesKeys(@"the desktop gave its keys back");'
site "the desktop: its focus lock given back -> the window in front asks for the keys (not when they go to a native window)" $?
grep -qF 'gDesktopKeysToNative = YES; [gDesktop dm_setHasKeys:NO]; gDesktopKeysToNative = NO;' "$D"
site "the desktop: a native window made active takes the keys itself (no ask for an app's window behind it)" $?
grep -qF 'MSBD_INTERNAL BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why) { return DMFrontWindowTakesKeysNow(why); }' ../statusbar/StatusBar.x &&
  grep -qF 'MSBD_INTERNAL BOOL MSBDWin_DMFrontWindowTakesKeysNow(NSString *why) { return DMFrontWindowTakesKeysNow(why); }' "$S" &&
  grep -qF '#define DMFrontWindowTakesKeysNow MSBDWin_DMFrontWindowTakesKeysNow' ../statusbar/MSBDWindowCore.h &&
  grep -qF 'MSBD_INTERNAL BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why);' ../statusbar/MSBDDesktopNotes.h
site "the bridge: desktop -> StatusBar.x -> the window module" $?

echo "-- made-to-fail copies of the rule (each must fail)"
mtf() {   # $1 what, $2 perl expression on the header
  local c="$W/h$((++k)).h"
  perl -0777 -pe "$2" "$H" > "$c"
  cmp -s "$c" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  clang -O2 -w -fobjc-arc -framework Foundation -DFWK_HEADER="\"$c\"" -o "$W/m$k" test-frontwindowkeys.m 2> "$W/m$k.cc.txt" || { echo "FAIL  made-to-fail copy \"$1\" did not build"; rc=1; return; }
  if "$W/m$k" > /dev/null; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
k=0
mtf "the keys with SpringBoard left alone (as before 385)" 's/return !springBoardKeeps;/return NO;/'
mtf "SpringBoard's own keys not respected" 's/return !springBoardKeeps;/return YES;/'
mtf "any other app's keys taken (not only an app kept behind)" 's/ && \[behind containsObject:holder\]//'
mtf "without a hardware keyboard too" 's/!hardwareKeyboard \|\| //'
mtf "an unreadable focus taken as SpringBoard's" 's/ \|\| !readable//'
[ $rc = 0 ] && echo "test-frontwindowkeys: all pass" || echo "test-frontwindowkeys: FAILED"
exit $rc
