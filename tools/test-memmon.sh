#!/bin/bash
# FEATURE: system-utils
# test-memmon.sh -- Mac logic, sanitizer, direct-linked MSBDSystemUtilities.m Mac Catalyst unit tests, wiring, and made-to-fail mutation tests for Optimize Performance & Memory Monitor (1.8.9.2; Wave 1 M14).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-memmon.XXXXXX")
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
trap 'rm -rf "$W"' EXIT
M0=../common/MemoryMonitorModel.h
G0=../common/OptPerfGuard.h
L0=../common/MainListRows.h
U0=../statusbar/MSBDSystemUtilities.m
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
rc=0

build_and_run_module() { # $1 MSBDSystemUtilities.m path, $2 workdir, $3 quiet
    local U=$1 d=$2 q=$3
    [ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; return 99; }
    mkdir -p "$d/statusbar" "$d/spot"
    ln -s "$(cd ../common && pwd)" "$d/common" || return 99
    cp "$U" "$d/statusbar/MSBDSystemUtilities.m" || return 99
    cp ../statusbar/MSBDSystemUtilities.h "$d/statusbar/MSBDSystemUtilities.h" || return 99
    cp ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h "$d/statusbar/" || return 99
    local mflags=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror)
    if [ ! -f "$W/sysutil-unit.o" ]; then
        clang "${mflags[@]}" -c test-systemutilities-unit.m -o "$W/sysutil-unit.o" 2>"$d/cc-unit.txt" \
            || { [ -n "$q" ] || cat "$d/cc-unit.txt"; return 99; }
    fi
    clang "${mflags[@]}" \
        -DMSBD_UNIT_TEST=1 \
        -DMSBD_SPOTLIGHT_CACHE_DIR="\"$d/spot\"" \
        -DMSBD_MEM_SNAPSHOT_PATH="\"$d/mem-snap.plist\"" \
        -DMSBD_MEM_JETSAM_PATH="\"$d/mem-jetsam.plist\"" \
        -DMSBD_MEM_ACTION_PATH="\"$d/mem-action.plist\"" \
        -c "$d/statusbar/MSBDSystemUtilities.m" -o "$d/MSBDSystemUtilities.o" 2>"$d/cc-mod.txt" \
        || { [ -n "$q" ] || cat "$d/cc-mod.txt"; return 99; }
    clang "${mflags[@]}" -L"$SDK/System/iOSSupport/usr/lib" \
        -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework CoreSpotlight -framework UniformTypeIdentifiers \
        "$d/MSBDSystemUtilities.o" "$W/sysutil-unit.o" -o "$d/t_unit" 2>"$d/cc-link.txt" \
        || { [ -n "$q" ] || cat "$d/cc-link.txt"; return 99; }
    local out
    out=$("$d/t_unit" "$d")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

build_and_run() { # $1 M, $2 G, $3 L, $4 workdir, $5 flags, $6 quiet
    local M=$1 G=$2 L=$3 d=$4 flags=$5 q=$6
    mkdir -p "$d/common" "$d/tools"
    cp "$M" "$d/common/MemoryMonitorModel.h" || return 99
    cp "$G" "$d/common/OptPerfGuard.h" || return 99
    cp "$L" "$d/common/MainListRows.h" || return 99
    cp ../common/SystemStats.h "$d/common/SystemStats.h" || return 99
    cp test-memmon.m "$d/tools/test-memmon.m" || return 99
    clang -fobjc-arc -Wall -Werror $flags -framework Foundation -o "$d/t" "$d/tools/test-memmon.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return $st
}

echo "-- 1. Logic tests (-O2)"
build_and_run "$M0" "$G0" "$L0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Logic tests (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$M0" "$G0" "$L0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

if [ -f ../statusbar/MSBDSystemUtilities.m ]; then
    echo "-- 3. Wiring site checks"
    check_site() {
        if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
    }
    check_site "Wave 1 M14 extraction: 9 legacy headers/SpotlightFiles.x retired, MSBDSystemUtilities.m linked cleanly with 0 monolith statics" \
        "[ ! -e ../statusbar/MemoryMenu.h ] && [ ! -e ../statusbar/ActivityMonitor.h ] && [ ! -e ../statusbar/SpotlightFiles.x ] && grep -q 'MSBDSystemUtilities.m' ../statusbar/Makefile && ! grep -qE 'gDMInCtor|gDMScreenOff|gNativeLayer|gNativeWindows|gNativeActive|gCopies|gOverlay|gMenuWindow' ../statusbar/MSBDSystemUtilities.m"
    check_site "StatusBarSettingsRow.x: inserts MAC_OPTIMIZE_PERFORMANCE via MSBDMLOptimizePerformanceAnchor" \
        "grep -q 'MAC_OPTIMIZE_PERFORMANCE' ../statusbar/macstatusbarsettings/StatusBarSettingsRow.x && grep -q 'MSBDMLOptimizePerformanceAnchor' ../statusbar/macstatusbarsettings/StatusBarSettingsRow.x"
    check_site "SettingsRoot.h: maps prefs:root=MAC_OPTIMIZE_PERFORMANCE cleanly" \
        "grep -q 'MAC_OPTIMIZE_PERFORMANCE' ../common/SettingsRoot.h"
    check_site "Windows.plist: keeps Prewarm Apps & Keep Tailspin Off and links More in Optimize Performance" \
        "grep -q 'prewarmApps' ../statusbar/macstatusbarprefs/Resources/Windows.plist && grep -q 'keepTailspinOff' ../statusbar/macstatusbarprefs/Resources/Windows.plist && grep -q 'More in Optimize Performance' ../statusbar/macstatusbarprefs/Resources/Windows.plist"
    check_site "OptimizePerformance.plist: behavioral switches default OFF" \
        "plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sw={x[\"key\"]:x.get(\"default\") for x in it if x.get(\"key\") in (\"memoryMenuBarEnabled\",\"memoryWarnEnabled\",\"memoryAutoQuitEnabled\")}; sys.exit(0 if sw=={\"memoryMenuBarEnabled\":False,\"memoryWarnEnabled\":False,\"memoryAutoQuitEnabled\":False} else 1)'"
    check_site "MSBDSystemUtilities.m: uses 40-byte MSBDMemReadJetsamCoalitionID, RBS hostPid helper, largest-first MSBDMemPickAutoQuitCandidate, and NOTIFY_TOKEN_INVALID" \
        "grep -q 'MSBDMemReadJetsamCoalitionID' ../statusbar/MSBDSystemUtilities.m && grep -q 'DMMemHostPidForHelper' ../statusbar/MSBDSystemUtilities.m && grep -q 'MSBDMemPickAutoQuitCandidate' ../statusbar/MSBDSystemUtilities.m && ! awk '/^\/\/ ==== MemoryMenu/,/^\/\/ ==== AppLibraryApps/' ../statusbar/MSBDSystemUtilities.m | grep -q 'tok = 0'"
    check_site "MSBOptimizePerformanceController & sshtoggled: use _AXSEnhanceBackgroundContrastEnabled for Reduce Transparency, cache dashboard VM stats out of layoutSubviews, and avoid double-sampling" \
        "grep -q '_AXSEnhanceBackgroundContrastEnabled' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m && grep -q '_AXSEnhanceBackgroundContrastEnabled' ../macsettings/sshtoggled/main.m && grep -q 'msb_applyLiveSnapshotInPlace' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m && grep -q 'MSBSetMemLease(YES, post)' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m"
    C=../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m P=../statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist
    check_site "29 Nov (1): no Refresh Memory Snapshot button; the footer says the page updates itself every 2 seconds while open" \
        "! grep -q 'msb_refreshMemory\|OP_REFRESH_NOW\|Refresh Memory Snapshot' \$C \$P && grep -q 'This page updates itself every 2 seconds while it is open' \$P"
    check_site "29 Nov (2): Top Memory Apps rows: nameless specifier (Settings' own title label stays empty), all words drawn by MSBMemoryAppRowCell, cleared on a row without data" \
        "grep -q 'preferenceSpecifierNamed:@\"\" target:self set:NULL get:NULL detail:Nil cell:PSStaticTextCell' \$C && ! grep -q 'preferenceSpecifierNamed:(a\[@\"displayName\"\]' \$C && grep -q '_titleLbl.text = nil; _subLbl.text = nil; _memLbl.text = nil;' \$C"
    check_site "29 Nov (3): Background App Refresh and Siri links open through Settings' own URL handler (typed), left off where it is missing; no openURL of a prefs: link" \
        "grep -q 'processURL:animated:fromSearch:withCompletion:' \$C && grep -q 'MSBSettingsURLHandlerOK()' \$C && grep -q 'OP_BG_REFRESH_LINK\"\] || \[ident isEqualToString:@\"OP_SIRI_LINK\"\]) && !linksOK' \$C && ! grep -q 'openURL:u options' \$C"
    check_site "StatusBar.x: DMSharedAppDidExit reads voluntary quit state on main queue via gAppsEndedByQuit" \
        "grep -q 'BOOL wasQuitting = \[gAppsEndedByQuit containsObject:b\];' $W/m07/StatusBar.x"
fi

# 1.8.9.5: the Top Memory Apps row's Quit / Relaunch buttons take touches: Preferences' refresh leaves a PSStaticTextCell row with
# userInteractionEnabled NO (measured on 18.5), so MSBMemoryAppRowCell turns it back on right after [super refreshCellContentsWithSpecifier:].
rowcell_ok() { perl -0777 -ne 'exit(/\@implementation MSBMemoryAppRowCell\b.*?-\s*\(void\)refreshCellContentsWithSpecifier:\(PSSpecifier \*\)specifier \{\s*\[super refreshCellContentsWithSpecifier:specifier\];\s*self\.userInteractionEnabled = YES;/s ? 0 : 1)' "$1"; }
RC=../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m
if rowcell_ok "$RC"; then echo "PASS  3 Dec: app rows take touches again (userInteractionEnabled YES right after super's refresh)"; else echo "FAIL  3 Dec: app rows take touches again (userInteractionEnabled YES right after super's refresh)"; rc=1; fi
perl -0777 -pe 's/(\@implementation MSBMemoryAppRowCell\b.*?\[super refreshCellContentsWithSpecifier:specifier\];\s*)self\.userInteractionEnabled = YES;/$1/s' "$RC" > "$W/rowcell-gone.m"
perl -0777 -pe 's/(\@implementation MSBMemoryAppRowCell\b.*?)(\[super refreshCellContentsWithSpecifier:specifier\];)(\s*)self\.userInteractionEnabled = YES;/$1self.userInteractionEnabled = YES; $2$3/s' "$RC" > "$W/rowcell-before.m"
for m in gone before; do
    if cmp -s "$RC" "$W/rowcell-$m.m"; then echo "FAIL  made-to-fail copy ($m) did not change the file"; rc=1
    elif rowcell_ok "$W/rowcell-$m.m"; then echo "FAIL  not caught: app row interaction $m"; rc=1
    else echo "PASS  caught: app row interaction $m (the buttons would get no touch)"; fi
done

echo "-- 3b. Direct-linked Mac Catalyst unit tests against statusbar/MSBDSystemUtilities.m"
build_and_run_module "$U0" "$W/mod" "" || rc=1

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() { # $1 label, $2 target (m|g|l), $3 perl expr
    local d="$W/m$((++k))" M=$M0 G=$G0 L=$L0
    mkdir -p "$d"
    if [ "$2" = m ]; then
        perl -0777 -pe "$3" "$M0" > "$d/MemoryMonitorModel.h"
        cmp -s "$d/MemoryMonitorModel.h" "$M0" && { echo "FAIL  mutation unchanged: $1"; rc=1; return; }
        M="$d/MemoryMonitorModel.h"
    elif [ "$2" = g ]; then
        perl -0777 -pe "$3" "$G0" > "$d/OptPerfGuard.h"
        cmp -s "$d/OptPerfGuard.h" "$G0" && { echo "FAIL  mutation unchanged: $1"; rc=1; return; }
        G="$d/OptPerfGuard.h"
    else
        perl -0777 -pe "$3" "$L0" > "$d/MainListRows.h"
        cmp -s "$d/MainListRows.h" "$L0" && { echo "FAIL  mutation unchanged: $1"; rc=1; return; }
        L="$d/MainListRows.h"
    fi
    build_and_run "$M" "$G" "$L" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $1"
    else
        echo "FAIL  not caught ($st): $1"
        rc=1
    fi
}
k=0
mtf "32-bit uint32_t truncation of App Memory (> 4 GB) (1.8.9.11: the page math lives in SystemStats.h)" m 's/d\.appBytes = base\.app;/d.appBytes = (uint32_t)base.app;/'
mtf "Cached Files left out of the snapshot (1.8.9.11)" m 's/d\.cachedBytes = base\.cached;//'
mtf "missing coalition helper aggregation" m 's/if \(!ownerBid && p\.jetsamCoalitionID != 0\) ownerBid = coalitionToBundle\[\@\(p\.jetsamCoalitionID\)\];/if (0) ownerBid = nil;/'
mtf "SpringBoard marked quittable" m 's/g\.canQuit = !MSBDMemIsNonQuittableBundle\(bid, p\.name, p\.isSystemCore\);/g.canQuit = YES;/'
mtf "idle-exit not filtered out of Jetsam history" m 's/case kMSBDJetsamCodeIdleExit:\n\s*return nil;/case kMSBDJetsamCodeIdleExit: return \@"Idle";/'
mtf "background audio guard omitted from Auto-Quit" m 's/ctx\.isPlayingAudio \|\| //'
mtf "OptPerfGuard clobbering unowned setting on Restore" g 's/return restores;/restores[\@"reduceMotion"] = \@NO; return restores;/'
mtf "sidebar anchor placed before ACCESSIBILITY instead of directly after" l 's/return acc \+ 1;/return acc;/'
mtf "32-byte proc_pidcoalitioninfo ABI passed to proc_pidinfo (BLOCKER-3)" m 's/\(int\)sizeof\(ci\)/32/g'
mtf "Auto-Quit iterating backwards from smallest app instead of largest first (SHOULD-FIX-1)" m 's/for \(NSUInteger i = 0; i < groups\.count; i\+\+\) \{\n        MSBDMemAppGroup \*g = groups\[i\];/for (NSInteger i = (NSInteger)groups.count - 1; i >= 0; i--) {\n        MSBDMemAppGroup *g = groups[(NSUInteger)i];/'
mtf "debugger guard omitted from Auto-Quit" m 's/ \|\| ctx\.isDebugging//'

echo "-- 4b. Made-to-fail mutation copies on direct-linked MSBDSystemUtilities.m (each must fail)"
mtf_mod() { # $1 label, $2 perl expr
    local d="$W/mm$((++mk))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$U0" > "$d/MSBDSystemUtilities.m"
    if cmp -s "$d/MSBDSystemUtilities.m" "$U0"; then
        echo "FAIL  module mutation unchanged: $1"
        rc=1
        return
    fi
    build_and_run_module "$d/MSBDSystemUtilities.m" "$d/w" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $1"
    else
        echo "FAIL  not caught ($st): $1"
        rc=1
    fi
}
mk=0
mtf_mod "ignoring MSBDNativeMayOpen crash-guard check in DMActivityMonitorOpen" 's/if \(!MSBDNativeMayOpen\(\@"Activity Monitor"\)\) return;//'
mtf_mod "dropping DMCrashNoteUserQuit notification in DMMemAppMenuRow -dm_quit" 's/DMCrashNoteUserQuit\(bid, pid\);/(void)pid;/'
mtf_mod "dropping Spotlight.plist cleanup in DMSpotPublishState" 's/removeItemAtPath:DMSpotPath\(\)/removeItemAtPath:\@"\/nonexistent\/spot.plist"/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-memmon" || echo "FAILED: test-memmon"
exit "$rc"
