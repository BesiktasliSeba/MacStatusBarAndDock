#!/bin/bash
# FEATURE: finder-native
# test-nativehooks.sh: Direct-linked Mac Catalyst test of native windows' hooks without Finder (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
X0=${NH_SB_X:-../statusbar/MSBDInputRouter.x}; M0=${NH_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}; A0=${NH_AM_H:-../statusbar/MSBDSystemUtilities.m}
[ -f "$A0" ] || A0=../statusbar/ActivityMonitor.h
if [ -n "$NH_DS_H" ]; then D0="$NH_DS_H"; else awk '/^\/\/ ==== SECTION: DisplaySettings\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: DisplaySettings\.h ====$/{exit} f{print}' ../statusbar/MSBDDisplayRegistry.m > "$W/DisplaySettings.sec"; D0="$W/DisplaySettings.sec"; fi; G0=${NH_GUARD_H:-../common/CrashGuard.h}
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

X_FN=('static void DMNativeSysGesturesInit(void) {' 'static void DMNativeHooksInit(void) {')
A_FN='static void DMActivityMonitorOpen(void) {'; D_FN='static void DMDispSettingsOpenIPad(NSString *display) {'; G_NEW='static inline int MSBDGuardRecordNames('

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
cat > "$W/pch.h" <<'PCHEOF'
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
PCHEOF
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch"
clang "${MFLAGS[@]}" -O0 -c "$M0" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs.o"

sites() {   # $1 StatusBar.x, $2 MSBDNativeWindowFinder.m, $3 ActivityMonitor.h, $4 DisplaySettings.h, $5 quiet
  local X=$1 M=$2 A=$3 D=$4 q=$5 n=0 c rule re name
  if [ "$(grep -c '%init(DMNativeHooks);' "$X")" = 1 ] && fn "$X" "${X_FN[1]}" | grep -q '^    %init(DMNativeHooks);' && ! fn "$X" "${X_FN[1]}" | grep -q 'DMFinderDockInit'; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: the native windows' hook group is installed in one place, DMNativeHooksInit"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: %init(DMNativeHooks) is not once, in DMNativeHooksInit"; n=$((n + 1)); fi
  c=$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | sed -n -E 's/^@interface ([A-Za-z0-9_]+) : DMNativeWindow.*/\1/p' | sort -u | tr '\n' ' ')
  if [ "$c" = "DMAboutWindow DMActivityMonitorWindow DMCrashReportWindow DMDispSettingsWindow DMFinderWindow DMProgressWindow DMQuickLookWindow DMTextWindow " ]; then
    [ -n "$q" ] || echo "PASS  the native windows are the eight this test knows (583: Finder's progress window): $c"
  else [ -n "$q" ] || echo "FAIL  the native windows are now: $c"; n=$((n + 1)); fi
  if [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[DMActivityMonitorWindow alloc\]')" = 1 ] && fn "$A" "$A_FN" | grep -q '\[DMActivityMonitorWindow alloc\]' &&
     [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[DMDispSettingsWindow alloc\]')" = 1 ] && fn "$D" "$D_FN" | grep -q '\[DMDispSettingsWindow alloc\]' &&
     [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[DMCrashReportWindow alloc\]')" = 1 ] && fn ../statusbar/MSBDCrashReporter.m "static void DMCrashReportOpen(" | grep -q '\[DMCrashReportWindow alloc\]' && fn ../statusbar/MSBDCrashReporter.m "static void DMCrashReportOpen(" | grep -qE '(DMNativeMayOpen|MSBDNativeMayOpen)' &&
     [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[DMAboutWindow alloc\]')" = 1 ] && fn ../statusbar/MSBDSystemMenus.m "static BOOL DMAboutOpenAsWindow(" | grep -q '\[DMAboutWindow alloc\]' && fn ../statusbar/MSBDSystemMenus.m "static BOOL DMAboutOpenAsWindow(" | grep -q 'MSBDNativeMayOpen(@"About This iPad")'; then
    [ -n "$q" ] || echo "PASS  Activity Monitor's, Display Settings', Crash Reporter's and About This iPad's windows are made only in their openers (which ask DMNativeMayOpen)"
  else [ -n "$q" ] || echo "FAIL  an Activity Monitor, Display Settings, Crash Reporter or About This iPad window is made outside its opener"; n=$((n + 1)); fi
  if [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[\[DMProgressWindow alloc\]')" = 1 ] && [ "$(cat ../statusbar/*.h ../statusbar/*.m ../statusbar/*.x | grep -c '\[DMProgressWindow dm_window\]')" = 1 ] && fn ../statusbar/FinderProgress.h "static void DMProgressShow(" | sed -n 2p | grep -q '^    if (!gFinderOn) return;' && fn "$M" "static BOOL DMNativeIsFinders(" | grep -q 'DMProgressWindow class'; then
    [ -n "$q" ] || echo "PASS  Finder's progress window is made in one place, which asks whether Finder is on, and goes with Finder"
  else [ -n "$q" ] || echo "FAIL  Finder's progress window can come or stay with Finder off"; n=$((n + 1)); fi
  rule=$(grep -E '^sym MacStatusBarCore \^_\?DM\(Finder\|Native' crashmap-rules.txt | head -1); re=$(echo "$rule" | awk '{print $3}')
  c=0; for name in DMNativeHooksInit DMNativeGuardTookFinder DMNativeMayOpen DMNativeIsFinders; do echo "_$name" | grep -qE "$re" || c=1; done
  if [ -n "$re" ] && [ "$(echo "$rule" | awk '{print $4}')" = finder ] && [ $c = 0 ]; then
    [ -n "$q" ] || echo "PASS  crashmap-rules.txt: DMNativeHooksInit, DMNativeGuardTookFinder, DMNativeMayOpen and DMNativeIsFinders fall under Finder's rule"
  else [ -n "$q" ] || echo "FAIL  crashmap-rules.txt: the fix's functions are not under Finder's rule"; n=$((n + 1)); fi
  return $n
}

run() {   # $1 StatusBar.x, $2 MSBDNativeWindowFinder.m, $3 ActivityMonitor.h, $4 DisplaySettings.h, $5 CrashGuard.h, $6 work dir, $7 quiet
  local X=$1 M=$2 A=$3 D=$4 G=$5 d=$6 q=$7 h out n=0 s r defs="" m11_o="$W/m11_base.o"
  mkdir -p "$d"
  for h in "${X_FN[@]}"; do [ -n "$(fn "$X" "$h")" ] || { echo "FAIL  $X: no \"$h\""; return 99; }; done
  [ -n "$(fn "$A" "$A_FN")" ] && [ -n "$(fn "$D" "$D_FN")" ] || { echo "FAIL  no DMActivityMonitorOpen / DMDispSettingsOpenIPad"; return 99; }
  [ -n "$(fn "$G" "$G_NEW")" ] || defs="$defs -DNH_NO_READER"
  defs="$defs -DMSBDCoreNativeWindows()=gNativeWindows"   # (87: the integrated StatusBar.x reads the native window list through its M11 bridge)
  {
    fn "$G" "$G_NEW" | sed 's/MSBDGuardRecordNames(/MSBDGuardRecordNames_Test(/'
    fn "$X" "${X_FN[0]}"
    fn "$X" "${X_FN[1]}" | sed 's/DMFinderDockInit()/KSwizFinderDockInit()/g'
    fn "$A" "$A_FN"; fn "$D" "$D_FN"
  } | sed -E 's/%init\(([A-Za-z0-9_]+)\);/KInit(@"\1");/g' > "$d/nh-real.inc"
  if [ "$M" != "$M0" ] || [ "$G" != "$G0" ]; then
    mkdir -p "$d/statusbar" "$d/common"
    cp ../common/*.h "$d/common/"
    cp "$G" "$d/common/CrashGuard.h"
    cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
    cp "$M" "$d/statusbar/MSBDNativeWindowFinder.m"
    clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    m11_o="$d/m11.o"
  fi
  clang "${MFLAGS[@]}" -I"$d" $defs "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" test-nativehooks.m -o "$d/t" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  for s in $("$d/t" list); do
    [ -n "$q" ] || echo "-- $s"
    out=$("$d/t" "$s"); r=$?
    [ -n "$q" ] || echo "$out"
    [ $r -ge 128 ] && { [ -n "$q" ] || echo "FAIL  $s ended by signal $((r - 128))"; r=1; }
    n=$((n + r))
  done
  [ -n "$q" ] || echo "-- site checks"
  sites "$X" "$M" "$A" "$D" "$q"; s=$?
  n=$((n + s)); [ $n -ge 99 ] && n=98
  return $n
}

run "$X0" "$M0" "$A0" "$D0" "$G0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-nativehooks: all pass" || echo "test-nativehooks: FAILED ($rc check(s))"
if [ -z "$NH_SB_X$NH_MODULE_M$NH_AM_H$NH_DS_H$NH_GUARD_H" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {
    local d="$W/m$((++k))" X=$X0 M=$M0 A=$A0 D=$D0 G=$G0 c src
    mkdir -p "$d"
    case $2 in sbx) src=$X0; c="$d/StatusBar.x"; X=$c;; nw) src=$M0; c="$d/MSBDNativeWindowFinder.m"; M=$c;; am) src=$A0; c="$d/ActivityMonitor.h"; A=$c;;
               ds) src=$D0; c="$d/DisplaySettings.h"; D=$c;; guard) src=$G0; c="$d/CrashGuard.h"; G=$c;; esac
    perl -0777 -pe "$3" "$src" > "$c"
    cmp -s "$c" "$src" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$X" "$M" "$A" "$D" "$G" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  mtf "a native window shown without its hooks" nw 's/\n    DMNativeHooksInit\(\);[^\n]*//'
  mtf "the hook group removed from DMNativeHooksInit" sbx 's/\n    %init\(DMNativeHooks\);[^\n]*//'
  mtf "Finder on no longer puts the hooks in at once" nw 's/\n    if \(on\) DMNativeHooksInit\(\);[^\n]*//'
  mtf "the hooks installed again at every window" sbx 's/(static void DMNativeHooksInit\(void\) \{\n    static BOOL done = NO;\n)    if \(done\) return;\n/$1/'
  mtf "the native windows' hooks set up Finder's Dock icon too" sbx 's/(    DMNativeSysGesturesInit\(\);\n    DMLog\(\@"\[native\] the native windows)/    DMFinderDockInit();\n$1/'
  mtf "Activity Monitor opens whatever the crash guard did" am 's/\n    if \(!(?:DMNativeMayOpen|MSBDNativeMayOpen)\(\@"Activity Monitor"\)\) return;//'
  mtf "Display Settings opens whatever the crash guard did" ds 's/\n        if \(!DMNativeMayOpen\(\@"Display Settings"\)\) return;[^\n]*//'
  mtf "the guard's record read without its note" nw 's/return MSBDStepGuardAction\(\) != 0 && MSBDGuardRecordNames/return MSBDGuardRecordNames/'
  mtf "the guard's refusal kept with Finder switched back on" nw 's/if \(gFinderOn \|\| !DMNativeGuardTookFinder\(\)\) return YES;/if (!DMNativeGuardTookFinder()) return YES;/'
  mtf "the guard's note read once" nw 's/(static BOOL DMNativeGuardTookFinder\(void\) \{\n)/$1    static int once = -1; if (once < 0) once = MSBDStepGuardAction() != 0 \&\& MSBDGuardRecordNames(MSBD_GUARD_RECORD, "com.besiktasliseba.macstatusbar", "finderEnabled"); return once;\n/'
  mtf "Finder switched off closes every native window again" nw 's/for \(DMNativeWindow \*w in DMNativeWindowsEverywhere\(\)\) if \(DMNativeIsFinders\(w\)\) \[w close\];/for (DMNativeWindow *w in DMNativeWindowsEverywhere()) [w close];/'
  mtf "Finder switched off brings another native window forward" nw 's/\n    if \(gNativeActive != keep && !asks\) DMNativeSetActive\(keep\);//'
  mtf "TextEdit no longer counted as Finder's" nw 's/ \|\| \[w isKindOfClass:\[DMTextWindow class\]\](?=\n        \|\| \()//'
  mtf "Finder's progress window not counted as Finder's" nw 's/ \|\| \[w isKindOfClass:\[DMProgressWindow class\]\]//'
  mtf "the reader takes any domain" guard 's/ && !strcmp\(d, domain\) && !strcmp\(k, key\)\)/ \&\& !strcmp(k, key))/'
  mtf "the reader matches the key's start only" guard 's/!strcmp\(k, key\)\)/!strncmp(k, key, strlen(key)))/'
  mtf "the reader reads the rest of a long line as a line" guard 's/if \(whole && sscanf/if (sscanf/'
  mtf "the reader takes step 1b lines only" guard 's/\(!strcmp\(kind, "switch"\) \|\| !strcmp\(kind, "feature"\)\)/!strcmp(kind, "feature")/'
fi
exit $rc
