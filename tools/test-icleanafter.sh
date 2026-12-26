#!/bin/bash
# FEATURE: finder-native
# test-icleanafter.sh: Direct-linked Mac Catalyst test of Clean and Respring's result after the respring (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
R0=$(cd "${IA_ROOT:-..}" && pwd)
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
cat > "$W/ia-classify.py" <<'EOF'
import sys
src = open('make-crashmap.py').read().rstrip()
assert src.endswith('main()'); g = {'__name__': 'ia'}; exec(compile(src[:-len('main()')], 'make-crashmap.py', 'exec'), g)
targets, images, rules, titles = g['load_rules'](sys.argv[1]); hits = [0] * len(rules); im = images['MacStatusBarCore']['target']
c = lambda name, fname: g['classify']('MacStatusBarCore', name, fname, '', rules, im, hits)
finder = [('_DMFinderICleanAfterTick', 'MSBDNativeWindowFinder.m'), ('___DMFinderICleanRespring_block_invoke_2', 'MSBDNativeWindowFinder.m'), ('_DMFinderICleanAfterBlocker', 'StatusBar.x'),
          ('_DMICleanShowPanel', 'MSBDNativeWindowFinder.m'), ('___DMICleanShowPanel_block_invoke_3', 'MSBDNativeWindowFinder.m'), ('_DMICleanRun', 'MSBDNativeWindowFinder.m'), ('_DMICleanRun.cold.1', ''),
          ('_MSBDICleanParseAnswer', 'ICleaner.h'), ('_MSBDICleanResultText', 'ICleaner.h')]
bar = [('_DMRespringCheckedOr', 'StatusBar.x'), ('___DMRespringWarnThenOr_block_invoke_2', 'StatusBar.x'), ('_DMRespring', 'StatusBar.x'), ('_DMTickBody', 'MSBDCoreInit.x')]
print(' '.join(c(n, f) for n, f in finder) + ' | ' + ' '.join(c(n, f) for n, f in bar))
EOF
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -DMSBD_M11_UNIT_TEST=1)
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
xcrun clang "${MFLAGS[@]}" -O0 -DDEBUG=1 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch"
clang "${MFLAGS[@]}" -O1 -DDEBUG=1 -c "$R0/statusbar/MSBDNativeWindowFinder.m" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O1 -DDEBUG=1 -c MSBDNativeTestStubs.m -o "$W/stubs.o"
clang "${MFLAGS[@]}" -O1 -DDEBUG=1 -c test-icleanafter.m -o "$W/test_base.o"

compiled() {   # $1 tree, $2 quiet
  local R=$1 d=$W/c$RANDOM$RANDOM r m11_o="$W/m11_base.o" test_o="$W/test_base.o"
  mkdir -p "$d"
  if ! cmp -s "$R/statusbar/MSBDNativeWindowFinder.m" "$R0/statusbar/MSBDNativeWindowFinder.m"; then
    clang "${MFLAGS[@]}" -O0 -DDEBUG=1 -include-pch "$W/pch.h.pch" -I"$R" -c "$R/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" > "$d/cc.txt" 2>&1 || { [ -n "$2" ] || cat "$d/cc.txt"; return 1; }
    m11_o="$d/m11.o"
  fi
  if ! cmp -s "$R/common/ICleaner.h" "$R0/common/ICleaner.h"; then
    mkdir -p "$d/tools"; cp test-icleanafter.m MSBDNativeTestStubs.h "$d/tools/"
    clang "${MFLAGS[@]}" -O0 -DDEBUG=1 -I"$R" -c "$d/tools/test-icleanafter.m" -o "$d/test.o" > "$d/cc.txt" 2>&1 || { [ -n "$2" ] || cat "$d/cc.txt"; return 1; }
    test_o="$d/test.o"
  fi
  clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" "$test_o" -o "$d/t" > "$d/cc-link.txt" 2>&1 || { [ -n "$2" ] || cat "$d/cc-link.txt"; return 1; }
  "$d/t" > "$d/out.txt" 2>&1; r=$?
  [ -n "$2" ] || cat "$d/out.txt"
  return $r
}

sites() {   # $1 tree, $2 quiet
  local R=$1 q=$2 n=0 S=$1/statusbar/StatusBar.x SM=$1/statusbar/MSBDStageManager.x P=$1/statusbar/MSBDNativeWindowFinder.m C=$1/common/ICleaner.h M=$1/tools/crashmap-rules.txt
  [ "$R" = "$R0" ] && [ -z "$IA_ROOT" ] && S=$W/m02/StatusBar.x   # (Wave 2 M02: the real tree's StatusBar.x + the code moved to MSBDCoreInit.x; a made-to-fail tree holds that file already)
  [ -f "$SM" ] || SM=$S
  if [ -f "$1/statusbar/MSBDStageManagerInternal.h" ]; then local V; V=$(mktemp "$W/smview.XXXXXX"); python3 -I m08view.py "$1/statusbar" > "$V" || return 1; SM=$V; fi   # (the Stage Manager module as one text: 1.9.0.0 splits MSBDStageManager.x into unit files)
  c() { if (eval "$2") >/dev/null 2>&1; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  c "Clean and Respring goes through DMFinderICleanRespring (the result kept), no longer straight to the respring" \
    "fn $P 'static void DMICleanRun(BOOL thenRespring) {' > \$W/run && grep -qF 'if (thenRespring) { DMCloseOverlay(); DMFinderICleanRespring(line); return; }' \$W/run && ! grep -q 'DMRespringChecked' \$W/run"
  c "  ... our respring with its VPN warning: kept just before it is asked, held when it is not done" \
    "fn $P '__attribute__((noinline)) static void DMFinderICleanRespring(NSString *line) {' | grep -qF 'DMRespringCheckedOr(^{ DMFinderICleanKeep(l); }, ^{ DMFinderICleanHold(l); });'"
  c "our respring runs \`first\` before it is asked; Respring everywhere else is the same call as before" \
    "fn $S 'static void DMRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise) {' | grep -qF 'DMRespringWarnThenOr(^{ if (first) first(); gOwnRespringAt = CACurrentMediaTime(); DMRespring(); }, otherwise);' \
     && grep -qxF 'static void DMRespringChecked(void) { DMRespringCheckedOr(nil, nil); }' $S && grep -qxF 'static void DMRespringWarnThen(dispatch_block_t go) { DMRespringWarnThenOr(go, nil); }' $S"
  c "the VPN warning's Cancel, VPN Settings, its put-away by a lock and a warning already up run \`otherwise\`; only Respring Anyway and no warning run \`go\`" \
    "fn $S 'static void DMRespringWarnThenOr(dispatch_block_t go, dispatch_block_t otherwise) {' > \$W/w && [ \$(grep -o 'if (otherwise) otherwise();' \$W/w | wc -l) = 4 ] \
     && grep -qF 'DMLog(@\"[vpnwarn] cancelled\"); if (otherwise) otherwise(); });' \$W/w && grep -qF 'if (!a) { if (!gVPNWarnWindow) go(); else if (otherwise) otherwise(); return; }' \$W/w \
     && grep -qF 'MSBDAlertCloseOnLock(w, ^{ if (gVPNWarnWindow == w) gVPNWarnWindow = nil; if (otherwise) otherwise(); });' \$W/w && [ \$(grep -o 'go()' \$W/w | wc -l) = 2 ]"
  c "the record: one key in our own preferences (kMSBDEjectDomain), written synchronized, read fresh" \
    "grep -qF '#define kMSBDICleanAfterKey \"icleanAfterRespring\"' $C && fn $P 'static void DMFinderICleanStoreWrite(NSDictionary *rec) {' > \$W/sw \
     && grep -qF 'CFStringRef dom = CFSTR(kMSBDEjectDomain);' \$W/sw && grep -qF 'CFPreferencesSetValue(CFSTR(kMSBDICleanAfterKey), (__bridge CFPropertyListRef)rec, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' \$W/sw \
     && grep -qF 'CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' \$W/sw && fn $P 'static id DMFinderICleanStoreRead(void) {' > \$W/sr \
     && grep -qF 'CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' \$W/sr && grep -qF 'CFPreferencesCopyValue(CFSTR(kMSBDICleanAfterKey), dom,' \$W/sr \
     && [ \$(grep -c 'kMSBDICleanAfterKey' $P) = 2 ]"
  c "the stood-in clocks and crash look are what the test takes them for" \
    "grep -qxF 'static double DMFinderICleanNow(void) { return [[NSDate date] timeIntervalSince1970]; }' $P \
     && grep -qF 'static double DMFinderICleanStarted(void) { return DMFinderICleanNow() - DMProcessAge(); }' $P \
     && fn $P 'static BOOL DMFinderICleanCrashSince(double since) {' > \$W/cs && grep -qF 'MSBDICleanCrashSince(MSBD_GUARD_REPORTS, since, name, sizeof(name))' \$W/cs \
     && grep -qF 'if (DMTestFlag(\"/tmp/msb-iclean-fakecrash\"))' \$W/cs && grep -q '^#define MSBD_GUARD_REPORTS \"/var/mobile/Library/Logs/CrashReporter\"' $R/common/CrashGuard.h"
  c "the tick runs it (after the notices); nothing of it from a constructor" \
    "fn $S 'static void DMTickBody(void) {' | grep -A1 -F 'DMCheckAerialNote();' | grep -qF 'DMFinderICleanAfterTick();' \
     && ! awk '/^%ctor \{/,/^}/' $S | grep -q 'DMFinderIClean'"
  c "it waits for the unlock and for what would close its panel at once" \
    "fn $SM 'static NSString *DMFinderICleanAfterBlocker(void) {' > \$W/b && grep -qF 'if (DMProcessAge() < 10.0) return @\"SpringBoard starting\";' \$W/b \
     && grep -qF 'if (!DMScreenOnAndUnlocked() || DMCoverSheetShown() || MSBDAlertLockedOrCovered()) return @\"locked or covered\";' \$W/b \
     && grep -qF 'if (DMSwitcherVisible() || DMControlCenterActive() || DMSpotlightShown())' \$W/b && grep -qF 'if (gOverlay || (gMenuWindow && !gMenuWindow.hidden) || DMExtMenuVisible())' \$W/b \
     && grep -qF 'if (gWelcomeWindow || gEngineWarningWindow || gExtNoticeWindow || gRestoringWindows || MSBDAlertBusy(nil))' \$W/b && grep -qF 'if (!DMMenuHost())' \$W/b"
  c "shown in the panel (DMMenuHost: the iPad's own screen), with the release build's feature mark" \
    "fn $P '__attribute__((noinline)) static void DMFinderICleanAfterTick(void) {' > \$W/t && grep -qF 'DM_FEATURE_MARK(\"finder-icleaner-after-respring\");' \$W/t \
     && grep -qF 'DMICleanShowPanel(2, MSBDICleanResultText(freed, deleted), respring && !resprung);' \$W/t && fn $P 'static void DMICleanShowPanel(int state, NSString *text, BOOL offerRespring) {' | grep -qF 'UIView *host = DMMenuHost();'"
  c "Finder's in the crash map" \
    "[ \$(grep -c '^__attribute__((noinline)) static void DMFinderIClean\\(Keep\\|Hold\\|Respring\\|Look\\|AfterTick\\)(.*) {\$' $P) = 5 ] \
     && grep -qxF 'sym MacStatusBarCore ^_*(DM(Finder)?IClean|MSBDIClean)[A-Z] finder' $M && grep -q '^target finder pref com.besiktasliseba.macstatusbar finderEnabled 0 1 ' $M \
     && [ \"\$(python3 -I \$W/ia-classify.py $M)\" = 'finder finder finder finder finder finder finder finder finder | stock stock stock stock' ]"
  c "the test trigger (icleanafter_respring) is in debug builds only" \
    "DT=$1/statusbar/MSBDDebugTriggers.x; [ -f \"\$DT\" ] || DT=$S; awk '/icleanafter_respring/ {print d; exit} /^#if DEBUG/ {d=1} /^#endif/ {d=0}' \"\$DT\" | grep -qx 1"
  return $n
}

rc=0
if compiled "$R0"; then echo "PASS  the rules and the scenarios (test-icleanafter.m direct-linked against MSBDNativeWindowFinder.o)"; else echo "FAIL  the rules and the scenarios"; rc=1; fi
sites "$R0" || rc=1
if [ -z "$IA_ROOT" ]; then
  mtf() {
    local m=$W/m$RANDOM$RANDOM
    mkdir -p "$m/statusbar" "$m/tools"
    cp -R "$R0/common" "$m/common"
    cp ../statusbar/MSBDNativeWindowFinder.m ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h $W/m02/StatusBar.x ../statusbar/MSBDDebugTriggers.x "$m/statusbar/"; python3 -I m08view.py ../statusbar > "$m/statusbar/MSBDStageManager.x"   # (the Stage Manager module as one text: 1.9.0.0 splits MSBDStageManager.x into unit files)
    cp crashmap-rules.txt "$m/tools/"
    perl -0pi -e "$3" "$m/$2"
    local o="../$2"; [ "$2" = statusbar/StatusBar.x ] && o=$W/m02/StatusBar.x   # (Wave 2 M02: the copy's source)
    [ "$2" = statusbar/MSBDStageManager.x ] && { o=$W/smview-orig.x; python3 -I m08view.py ../statusbar > "$o"; }   # (the Stage Manager module as one text: 1.9.0.0 splits MSBDStageManager.x into unit files)
    if cmp -s "$m/$2" "$o"; then echo "FAIL  made-to-fail ($1): the copy did not change"; rc=1; return; fi
    local sc=0 sf; compiled "$m" quiet || sc=1; sites "$m" quiet; sf=$?
    if [ $sc = 0 ] && [ $sf = 0 ]; then echo "FAIL  made-to-fail ($1): still passes"; rc=1
    else echo "PASS  made-to-fail ($1): caught"; fi
  }
  mtf "the record left in our preferences when taken" statusbar/MSBDNativeWindowFinder.m 's/\n    DMFinderICleanStoreWrite\(nil\);   \/\/ \(taken or dropped[^\n]*//'
  mtf "the result not let go as it is shown" statusbar/MSBDNativeWindowFinder.m 's/\n    gICleanAfterLine = nil;   \/\/ \(let go as it is shown[^\n]*//'
  mtf "no wait for the unlock" statusbar/MSBDNativeWindowFinder.m 's/NSString \*blocker = DMFinderICleanAfterBlocker\(\);/NSString *blocker = nil;/'
  mtf "kept for ever (no 10 minutes)" common/ICleaner.h 's/kMSBDICleanAfterKeep = 600\.0;/kMSBDICleanAfterKeep = 1e9;/'
  mtf "any later start takes it (no start window)" common/ICleaner.h 's/kMSBDICleanAfterStart = 90\.0;/kMSBDICleanAfterStart = 1e9;/'
  mtf "no look at the crash reports" statusbar/MSBDNativeWindowFinder.m 's/if \(resprung && DMFinderICleanCrashSince\(gICleanAfterAt\)\)/if (0)/'
  mtf "the asking SpringBoard shows it at once" common/ICleaner.h 's/\n        if \(age < kMSBDICleanAfterLate\) return kMSBDICleanAfterWait;//'
  mtf "Respring offered right after the respring" statusbar/MSBDNativeWindowFinder.m 's/respring && !resprung\);/respring);/'
  mtf "Finder off still runs it" statusbar/MSBDNativeWindowFinder.m 's/    if \(!gFinderOn\) \{   \/\/ \(Finder.s own/    if (0) {   \/\/ (Finder own/'
  mtf "Clean and Respring straight to the respring again" statusbar/MSBDNativeWindowFinder.m 's/DMCloseOverlay\(\); DMFinderICleanRespring\(line\); return; \}/DMCloseOverlay(); DMRespringChecked(); return; }/'
  mtf "the result kept after the respring is asked" statusbar/StatusBar.x 's/\^\{ if \(first\) first\(\); gOwnRespringAt = CACurrentMediaTime\(\); DMRespring\(\); \}/^{ gOwnRespringAt = CACurrentMediaTime(); DMRespring(); if (first) first(); }/'
  mtf "the VPN warning's Cancel loses it" statusbar/StatusBar.x 's/DMLog\(\@"\[vpnwarn\] cancelled"\); if \(otherwise\) otherwise\(\); \}\);/DMLog(\@"[vpnwarn] cancelled"); });/'
  mtf "not in the tick" statusbar/StatusBar.x 's/\n    DMFinderICleanAfterTick\(\);[^\n]*//'
  mtf "the panel and the answer left to the status bar's target in the crash map" tools/crashmap-rules.txt 's/\Q^_*(DM(Finder)?IClean|MSBDIClean)[A-Z] finder\E/^_*DMFinderIClean[A-Z] finder/'
  mtf "the record in another place" statusbar/MSBDNativeWindowFinder.m 's/CFPreferencesSetValue\(CFSTR\(kMSBDICleanAfterKey\), \(__bridge CFPropertyListRef\)rec, dom,/CFPreferencesSetValue(CFSTR(kMSBDICleanAfterKey), (__bridge CFPropertyListRef)rec, CFSTR("com.example.other"),/'
fi
[ $rc = 0 ] && echo "test-icleanafter: all pass" || echo "test-icleanafter: FAILED"
exit $rc
