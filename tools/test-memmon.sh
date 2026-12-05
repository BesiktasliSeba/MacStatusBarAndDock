#!/bin/bash
# test-memmon.sh -- Mac logic, sanitizer, wiring, and made-to-fail mutation tests for Optimize Performance & Memory Monitor (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-memmon.XXXXXX")
trap 'rm -rf "$W"' EXIT
M0=../common/MemoryMonitorModel.h
G0=../common/OptPerfGuard.h
L0=../common/MainListRows.h
rc=0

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

if [ -f ../statusbar/MemoryMenu.h ]; then
    echo "-- 3. Wiring site checks"
    check_site() {
        if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
    }
    check_site "StatusBarSettingsRow.x: inserts MAC_OPTIMIZE_PERFORMANCE via MSBDMLOptimizePerformanceAnchor" \
        "grep -q 'MAC_OPTIMIZE_PERFORMANCE' ../statusbar/macstatusbarsettings/StatusBarSettingsRow.x && grep -q 'MSBDMLOptimizePerformanceAnchor' ../statusbar/macstatusbarsettings/StatusBarSettingsRow.x"
    check_site "SettingsRoot.h: maps prefs:root=MAC_OPTIMIZE_PERFORMANCE cleanly" \
        "grep -q 'MAC_OPTIMIZE_PERFORMANCE' ../common/SettingsRoot.h"
    check_site "Windows.plist: keeps Prewarm Apps & Keep Tailspin Off and links More in Optimize Performance" \
        "grep -q 'prewarmApps' ../statusbar/macstatusbarprefs/Resources/Windows.plist && grep -q 'keepTailspinOff' ../statusbar/macstatusbarprefs/Resources/Windows.plist && grep -q 'More in Optimize Performance' ../statusbar/macstatusbarprefs/Resources/Windows.plist"
    check_site "OptimizePerformance.plist: behavioral switches default OFF" \
        "plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sw={x[\"key\"]:x.get(\"default\") for x in it if x.get(\"key\") in (\"memoryMenuBarEnabled\",\"memoryWarnEnabled\",\"memoryAutoQuitEnabled\")}; sys.exit(0 if sw=={\"memoryMenuBarEnabled\":False,\"memoryWarnEnabled\":False,\"memoryAutoQuitEnabled\":False} else 1)'"
    check_site "MemoryMenu.h: uses 40-byte MSBDMemReadJetsamCoalitionID, RBS hostPid helper, largest-first MSBDMemPickAutoQuitCandidate, and NOTIFY_TOKEN_INVALID" \
        "grep -q 'MSBDMemReadJetsamCoalitionID' ../statusbar/MemoryMenu.h && grep -q 'DMMemHostPidForHelper' ../statusbar/MemoryMenu.h && grep -q 'MSBDMemPickAutoQuitCandidate' ../statusbar/MemoryMenu.h && ! grep -q 'tok = 0' ../statusbar/MemoryMenu.h"
    check_site "MSBOptimizePerformanceController & sshtoggled: use _AXSEnhanceBackgroundContrastEnabled for Reduce Transparency, cache dashboard VM stats out of layoutSubviews, and avoid double-sampling" \
        "grep -q '_AXSEnhanceBackgroundContrastEnabled' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m && grep -q '_AXSEnhanceBackgroundContrastEnabled' ../macsettings/sshtoggled/main.m && grep -q 'msb_applyLiveSnapshotInPlace' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m && grep -q 'MSBSetMemLease(YES, NO)' ../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m"
    C=../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m P=../statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist
    check_site "29 Nov (1): no Refresh Memory Snapshot button; the footer says the page updates itself every 2 seconds while open" \
        "! grep -q 'msb_refreshMemory\|OP_REFRESH_NOW\|Refresh Memory Snapshot' \$C \$P && grep -q 'This page updates itself every 2 seconds while it is open' \$P"
    check_site "29 Nov (2): Top Memory Apps rows: nameless specifier (Settings' own title label stays empty), all words drawn by MSBMemoryAppRowCell, cleared on a row without data" \
        "grep -q 'preferenceSpecifierNamed:@\"\" target:self set:NULL get:NULL detail:Nil cell:PSStaticTextCell' \$C && ! grep -q 'preferenceSpecifierNamed:(a\[@\"displayName\"\]' \$C && grep -q '_titleLbl.text = nil; _subLbl.text = nil; _memLbl.text = nil;' \$C"
    check_site "29 Nov (3): Background App Refresh and Siri links open through Settings' own URL handler (typed), left off where it is missing; no openURL of a prefs: link" \
        "grep -q 'processURL:animated:fromSearch:withCompletion:' \$C && grep -q 'MSBSettingsURLHandlerOK()' \$C && grep -q 'OP_BG_REFRESH_LINK\"\] || \[ident isEqualToString:@\"OP_SIRI_LINK\"\]) && !linksOK' \$C && ! grep -q 'openURL:u options' \$C"
    check_site "StatusBar.x: DMSharedAppDidExit reads voluntary quit state on main queue via gAppsEndedByQuit" \
        "grep -q 'BOOL wasQuitting = \[gAppsEndedByQuit containsObject:b\];' ../statusbar/StatusBar.x"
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
mtf "32-bit uint32_t overflow in appPages * pageSize" m 's/uint64_t rawApp = appPages \* pageSize;/uint64_t rawApp = (uint32_t)(appPages * pageSize);/'
mtf "missing coalition helper aggregation" m 's/if \(!ownerBid && p\.jetsamCoalitionID != 0\) ownerBid = coalitionToBundle\[\@\(p\.jetsamCoalitionID\)\];/if (0) ownerBid = nil;/'
mtf "SpringBoard marked quittable" m 's/g\.canQuit = !MSBDMemIsNonQuittableBundle\(bid, p\.name, p\.isSystemCore\);/g.canQuit = YES;/'
mtf "idle-exit not filtered out of Jetsam history" m 's/case kMSBDJetsamCodeIdleExit:\n\s*return nil;/case kMSBDJetsamCodeIdleExit: return \@"Idle";/'
mtf "background audio guard omitted from Auto-Quit" m 's/ctx\.isPlayingAudio \|\| //'
mtf "OptPerfGuard clobbering unowned setting on Restore" g 's/return restores;/restores[\@"reduceMotion"] = \@NO; return restores;/'
mtf "sidebar anchor placed before ACCESSIBILITY instead of directly after" l 's/return acc \+ 1;/return acc;/'
mtf "32-byte proc_pidcoalitioninfo ABI passed to proc_pidinfo (BLOCKER-3)" m 's/\(int\)sizeof\(ci\)/32/g'
mtf "Auto-Quit iterating backwards from smallest app instead of largest first (SHOULD-FIX-1)" m 's/for \(NSUInteger i = 0; i < groups\.count; i\+\+\) \{\n        MSBDMemAppGroup \*g = groups\[i\];/for (NSInteger i = (NSInteger)groups.count - 1; i >= 0; i--) {\n        MSBDMemAppGroup *g = groups[(NSUInteger)i];/'
mtf "debugger guard omitted from Auto-Quit" m 's/ \|\| ctx\.isDebugging//'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-memmon" || echo "FAILED: test-memmon"
exit "$rc"
