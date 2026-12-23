#!/bin/bash
# test-mswfocusreason.sh: the Mac Switcher keeps the keyboard while its view is open, with a TV (1.9.3) -- see
# test-mswfocusreason.m. A drop that empties the iPad's desktop goes Home under the open view; with a TV app in front, Esc then went to the TV's app
# (iPadOS 18 with a TV, 1.8.6 and 1.8.7). Root cause, read in 18.5's SpringBoard: the view's lock had our overlays' reason (+activeTransientOverlay, strength
# 1), which wins over the other display only while it is new; the TV's next request took the keys, and 1.8.7's second lock (DMMSWFocusAgain) never
# counted as new. The fix: the App Switcher's own reason (+appSwitcher, strength 2) for the Mac Switcher alone; the retake stays on
# iPadOS 15 to 17 only, as it was (the cause was read on 18.5).
# The real common/FocusLock.h and DMMSWFocus and DMMSWFocusAgain run on the Mac (Mac Catalyst), release and DEBUG, against
# SpringBoard 18.5's rule as a model; then the sites; then made-to-fail copies: each takes one part of the fix out and must fail.
# FR_SRC: another tree (its statusbar/, common/FocusLock.h and dock/), e.g. the code before the fix: its checks fail.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC0=${FR_SRC:-..}
cutfn() { awk -v s="$2" '!f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }   # one function, by its braces
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }   # one line (a global)
FOCUS='static void DMMSWFocus(BOOL take) {' AGAIN='static void DMMSWFocusAgain(NSString *why) {' LOCKVAR='static id gMSWFocusLock;'

run() {   # $1 a tree copy (statusbar/, common/FocusLock.h, dock/: the Mac Switcher and the other lock callers), $2 work dir, $3 quiet,
          # $4 DEBUG too; the number of failed checks (99: not cut or built)
  local T=$1 d=$2 q=$3 dbgs="0" n=0 out dbg h M=$1/statusbar/MSBDMacSwitcher.m C=$1/statusbar/MSBDMacSwitcherCore F=$1/common/FocusLock.h
  [ -n "$4" ] && dbgs="0 1"
  mkdir -p "$d"
  [ -n "$(line "$M" "$LOCKVAR")" ] && [ -n "$(cutfn "$M" "$FOCUS")" ] || { echo "FAIL  $M: no \"$LOCKVAR\" or \"$FOCUS\""; return 99; }
  cp "$F" "$d/FocusLock.h"
  { line "$M" "$LOCKVAR"; line "$M" 'static BOOL gMSWFocusLasts;'; cutfn "$M" "$FOCUS"
    if [ -n "$(cutfn "$M" "$AGAIN")" ]; then echo '#define FR_HAS_RETAKE 1'; cutfn "$M" "$AGAIN"; fi
  } > "$d/fr-real.inc"
  for dbg in $dbgs; do
    clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
          -DDEBUG=$dbg -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" \
          -framework UIKit -o "$d/t$dbg" test-mswfocusreason.m 2>"$d/cc$dbg.txt" \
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
  sc "the Mac Switcher's one lock: DMMSWFocus with the App Switcher's reason (MSBDFocusLockSwitcher), on its view's scene; the Recent Strip's lock is an overlay's" \
     "cutfn '$M' '$FOCUS' | /usr/bin/grep -qF 'gMSWFocusLock = MSBDFocusLockSwitcher(gMSWWindow.windowScene, @\"MacStatusBar Mac Switcher\", &how);' \
      && [ \"\$(/usr/bin/grep -v '^ *//' '$M' | /usr/bin/grep -c 'MSBDFocusLockSwitcher(')\" = 1 ] && [ \"\$(/usr/bin/grep -v '^ *//' '$M' | /usr/bin/grep -c 'MSBDFocusLock(')\" = 2 ] \
      && /usr/bin/grep -qF 'gRStripFocusLock = MSBDFocusLock(gRStripWindow.windowScene, ' '$M'"
  sc "  ... through its bridge to StatusBar.x's own copy of FocusLock.h" \
     "/usr/bin/grep -qxF '#define MSBDFocusLockSwitcher MSBDMSWCore_MSBDFocusLockSwitcher' '$C.h' \
      && /usr/bin/grep -qxF 'MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLockSwitcher(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockSwitcher(scene, why, how); }' '${C}Impl.h' \
      && /usr/bin/grep -qxF 'MSBD_INTERNAL id MSBDMSWCore_MSBDFocusLock(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLock(scene, why, how); }' '${C}Impl.h'"
  sc "the second lock after a Home of ours under the open view: its three calls are there, and none is taken while the App Switcher's lock is held (18)" \
     "cutfn '$M' '$AGAIN' | /usr/bin/grep -qF '    if (gMSWFocusLasts) return;' \
      && cutfn '$M' '$FOCUS' | /usr/bin/grep -qF 'gMSWFocusLasts = gMSWFocusLock && [how isEqualToString:@\"18 +appSwitcher\"];' \
      && cutfn '$M' 'static void DMMSWOwnHome(void) {' | /usr/bin/grep -qF 'DMMSWFocusAgain(' && cutfn '$M' 'static void DMMSWHomeTick(void) {' | /usr/bin/grep -qF 'DMMSWFocusAgain(' \
      && cutfn '$M' 'static void DMMSWSMMoveFinish(NSString *b, NSInteger toId) {' | /usr/bin/grep -qF 'DMMSWFocusAgain('"
  sc "FocusLock.h: the switcher's list is +appSwitcher then the overlays' (+activeTransientOverlay, +systemModalAlert, unchanged); MSBDFocusLock is the overlays' lock" \
     "/usr/bin/grep -qF 'static NSArray<NSString *> *MSBDFocusReasonFactories18(void) { return @[@\"activeTransientOverlay\", @\"systemModalAlert\"]; }' '$F' \
      && /usr/bin/grep -qF 'static NSArray<NSString *> *MSBDFocusReasonFactoriesSwitcher18(void) { return [@[@\"appSwitcher\"] arrayByAddingObjectsFromArray:MSBDFocusReasonFactories18()]; }' '$F' \
      && /usr/bin/grep -qF 'static id MSBDFocusLock(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockAs(scene, why, MSBDFocusReasonFactories18(), how); }' '$F' \
      && /usr/bin/grep -qF 'static id MSBDFocusLockSwitcher(UIWindowScene *scene, NSString *why, NSString **how) { return MSBDFocusLockAs(scene, why, MSBDFocusReasonFactoriesSwitcher18(), how); }' '$F' \
      && cutfn '$F' '__attribute__((unused)) static id MSBDFocusLockAs(' | /usr/bin/grep -qF 'id reason = MSBDFocusLockReason18(reasons18, &name);'"
  sc "  ... every other lock keeps the overlays' reason (menus, Finder's windows, the desktop, Wi-Fi, the TV's panels, the Dock's Downloads)" \
     "! cat $T/statusbar/*.x $T/statusbar/*.h $T/statusbar/*.m $T/dock/*.m 2>/dev/null | /usr/bin/grep -v '^ *//' | /usr/bin/grep -vE 'MSBDMSWCore_MSBDFocusLockSwitcher|gMSWFocusLock = MSBDFocusLockSwitcher\(' \
         | /usr/bin/grep -qE 'MSBDFocusLockSwitcher|MSBDFocusReasonFactoriesSwitcher18|MSBDFocusLockAs'"
  return $n
}

mk() {   # mk <dir> <tree>: the files the checks read
  local d=$1 s=$2
  mkdir -p "$d/statusbar" "$d/common" "$d/dock"
  cp "$s"/statusbar/*.h "$s"/statusbar/*.x "$s"/statusbar/*.m "$d/statusbar/" 2>/dev/null; cp "$s/common/FocusLock.h" "$d/common/"; cp "$s"/dock/*.m "$d/dock/" 2>/dev/null
}
mk "$W/real" "$SRC0" || { echo "FAIL  no tree at $SRC0"; exit 1; }
run "$W/real" "$W/w-real" "" 1; rc=$?
[ $rc = 0 ] && echo "PASS  every check ($([ -n "$FR_SRC" ] && echo "$FR_SRC" || echo 'this tree'))" || echo "FAIL  $rc check(s) failed"
if [ -z "$FR_SRC" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 the file it changes (in the tree), $3 a perl expression on it
    local d="$W/m$((++k))"
    mkdir -p "$d"; cp -R "$W/real/." "$d/"; perl -0pi -e "$3" "$d/$2"
    cmp -s "$d/$2" "$W/real/$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  mtf "the Mac Switcher back to the overlays' lock (1.8.7.9: Esc went to the TV's Tips)" statusbar/MSBDMacSwitcher.m 's/gMSWFocusLock = MSBDFocusLockSwitcher\(gMSWWindow\.windowScene, \@"MacStatusBar Mac Switcher", &how\);/gMSWFocusLock = MSBDFocusLock(gMSWWindow.windowScene, \@"MacStatusBar Mac Switcher", &how);/'
  mtf "the switcher's list without +appSwitcher" common/FocusLock.h 's/return \[\@\[\@"appSwitcher"\] arrayByAddingObjectsFromArray:MSBDFocusReasonFactories18\(\)\];/return MSBDFocusReasonFactories18();/'
  mtf "+appSwitcher after the overlays' reasons" common/FocusLock.h 's/return \[\@\[\@"appSwitcher"\] arrayByAddingObjectsFromArray:MSBDFocusReasonFactories18\(\)\];/return [MSBDFocusReasonFactories18() arrayByAddingObject:\@"appSwitcher"];/'
  mtf "no overlay reason after +appSwitcher (no lock at all when it is gone)" common/FocusLock.h 's/return \[\@\[\@"appSwitcher"\] arrayByAddingObjectsFromArray:MSBDFocusReasonFactories18\(\)\];/return \@[\@"appSwitcher"];/'
  mtf "MSBDFocusLockAs ignores its list (the overlays' reason for all)" common/FocusLock.h 's/id reason = MSBDFocusLockReason18\(reasons18, &name\);/id reason = MSBDFocusLockReason18(MSBDFocusReasonFactories18(), \&name);/'
  mtf "the overlays given the App Switcher's reason (menus, Finder, Wi-Fi would hold the keys against the other display)" common/FocusLock.h 's/\{ return MSBDFocusLockAs\(scene, why, MSBDFocusReasonFactories18\(\), how\); \}/{ return MSBDFocusLockAs(scene, why, MSBDFocusReasonFactoriesSwitcher18(), how); }/'
  mtf "the second lock on iPadOS 18 too" statusbar/MSBDMacSwitcher.m 's/    if \(gMSWFocusLasts\) return;[^\n]*\n//'
  mtf "no second lock on iPadOS 15 to 17" statusbar/MSBDMacSwitcher.m 's/gMSWFocusLasts = gMSWFocusLock && \[how isEqualToString:\@"18 \+appSwitcher"\];/gMSWFocusLasts = gMSWFocusLock != nil;/'
  mtf "the drop that empties the desktop without the second lock's call" statusbar/MSBDMacSwitcher.m 's/        DMMSWFocusAgain\(why\);[^\n]*\n//'
  mtf "the bridge gives the Mac Switcher the overlays' lock" statusbar/MSBDMacSwitcherCoreImpl.h 's/\{ return MSBDFocusLockSwitcher\(scene, why, how\); \}/{ return MSBDFocusLock(scene, why, how); }/'
  mtf "the 16/17 string lock dropped for the Mac Switcher" common/FocusLock.h 's/if \(scene && MSBDFocusHas\(kfc, s16, \@"\@\@:\@\@"\)\)/if (scene \&\& reasons18 == nil \&\& MSBDFocusHas(kfc, s16, \@"\@\@:\@\@"))/'
fi
exit $rc
