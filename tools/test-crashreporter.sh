#!/bin/bash
# test-crashreporter.sh -- Headless Mac logic, strip -x selector recovery, ASan/UBSan, wiring, and made-to-fail mutation tests for the Crash Reporter (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
ulimit -c 0 2>/dev/null || true
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-crashrep.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/CrashReporterRule.h
FIXTURES="$(pwd)/crash-fixtures"
rc=0

build_and_run() { # $1 RuleHeader, $2 workdir, $3 extra_flags, $4 quiet, $5 also_strip
    local R=$1 d=$2 flags=$3 q=$4 do_strip=$5
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/CrashReporterRule.h" || return 99
    cp ../common/CrashBlame.h "$d/common/CrashBlame.h" || return 99
    cp ../common/CauseHide.h "$d/common/CauseHide.h" || return 99
    cp test-crashreporter.m "$d/tools/test-crashreporter.m" || return 99
    clang -fobjc-arc -Wall -Werror $flags -framework Foundation -o "$d/t" "$d/tools/test-crashreporter.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t" "$FIXTURES" "$d")
    local st=$?
    [ -n "$q" ] || echo "$out"
    [ "$st" -ne 0 ] && return "$st"
    if [ "$do_strip" = "1" ]; then
        cp "$d/t" "$d/t.stripped" && xcrun strip -x "$d/t.stripped" 2>/dev/null
        out=$("$d/t.stripped" "$FIXTURES" "$d")
        st=$?
        [ -n "$q" ] || echo "  [strip -x] $out"
    fi
    return "$st"
}

echo "-- 1. Full suite + strip -x local ObjC IMP recovery (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" "1" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" "0" || rc=1

if [ -f ../statusbar/CrashReporter.h ]; then
    echo "-- 3. Wiring site checks"
    check_site() {
        if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
    }
    check_site "CrashReporter.h: uses dormant O_EVTONLY DISPATCH_VNODE_WRITE without dlopen" \
        "grep -q 'O_EVTONLY' ../statusbar/CrashReporter.h && grep -q 'DISPATCH_VNODE_WRITE' ../statusbar/CrashReporter.h && ! grep -q 'dlopen(' ../statusbar/CrashReporter.h"
    check_site "Root.plist: Crash Reporter switch defaults to ON (<true/>) and Include Background Daemon Crashes defaults OFF (<false/>)" \
        "plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sw={x[\"key\"]:x.get(\"default\") for x in it if x.get(\"key\") in (\"crashReporterEnabled\",\"crashReporterDaemons\")}; sys.exit(0 if sw=={\"crashReporterEnabled\":True,\"crashReporterDaemons\":False} else 1)'"
    check_site "postrm: removes MacStatusBarAndDock-CrashReporterState.plist" \
        "grep -q 'MacStatusBarAndDock-CrashReporterState.plist' ../layout/DEBIAN/postrm"
    check_site "CrashReporterRule.h & CrashReporter.h: avoid raw __objc_classlist pointer deref, cache UUIDs/symtabs, always return on MSBDRateCoalesceUpdate, and avoid per-file dispatch_sync(main)" \
        "! grep -q '__objc_classlist' ../common/CrashReporterRule.h && grep -q 'objc_copyClassNamesForImage' ../common/CrashReporterRule.h && grep -q 'DMCrashBuildLoadedUUIDMap' ../statusbar/CrashReporter.h && grep -q 'MSBDCrashSummaryAllowedForUserPopup' ../statusbar/CrashReporter.h && ! grep -q 'dispatch_sync(dispatch_get_main_queue()' ../statusbar/CrashReporter.h"
fi

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() { # $1 label, $2 flags, $3 perl expr
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$3" "$R0" > "$d/CrashReporterRule.h"
    if cmp -s "$d/CrashReporterRule.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"
        rc=1
        return
    fi
    ASAN_OPTIONS=detect_leaks=0 build_and_run "$d/CrashReporterRule.h" "$d/w" "$2" "q" "0"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $1"
    else
        echo "FAIL  not caught ($st): $1"
        rc=1
    fi
}
k=0
mtf "removing arm64e PAC mask in MSBDStripPAC64 (breaks L5 offset math)" "-O2" 's/static inline uint64_t MSBDStripPAC64\(uint64_t addr\) \{.*?\n\}/static inline uint64_t MSBDStripPAC64(uint64_t addr) { return addr; }/s'
mtf "disabling user-initiated quit check (Force Quit triggers false alert)" "-O2" 's/if \(\[self wasUserInitiatedQuitForBundle:e\.bundleID pid:e\.pid at:e\.exitTime\]\) return;//'
mtf "removing symoff/fileSize bounds check in pread Mach-O reader (breaks L7)" "-O1 -g -fsanitize=address,undefined" 's/if \(\(uint64_t\)symCmd\.symoff > sSize \|\| symBytes > sSize - \(uint64_t\)symCmd\.symoff\) continue;/if ((uint64_t)symCmd.symoff > sSize) { close(fd); return \@"bad_oob_read"; }/'
mtf "omitting MSBDBlameOurWordIn crash-text attribution (hides our class in exception reason)" "-O2" 's/NSString \*word = MSBDBlameOurWordIn\(txt\);/(void)txt; NSString *word = nil;/'
mtf "allowing system-wide JetsamEvent header through MSBDCrashHeaderAcceptsBytes (BLOCKER-4)" "-O2" 's/if \(\[app isEqualToString:\@"JetsamEvent"\]\) return NO;//'
mtf "allowing unlisted daemon / .appex extension through MSBDCrashSummaryAllowedForUserPopup (BLOCKER-4)" "-O2" 's/if \(knownUserBundles\.count > 0 \|\| knownUserNames\.count > 0\) \{.*?\n    \}/return YES;/s'
mtf "failing to skip dyld shared-cache system frameworks in Tier 2 ObjC resolver (BLOCKER-5)" "-O2" 's/static inline BOOL MSBDPathIsInDyldSharedCache\(const char \*path\) \{.*?\n\}/static inline BOOL MSBDPathIsInDyldSharedCache(const char *path) { (void)path; return NO; }/s'
mtf "narrow container UUID regex missing AppGroup / PluginKitPlugin / lowercase containers (SHOULD-FIX-5)" "-O2" 's/\(\/\[Cc\]ontainers\/\(\?:Data\|Bundle\|Shared\)\/\(\?:Application\|AppGroup\|PluginKitPlugin\|SystemGroup\|InternalDaemon\)\/\)/(\/Containers\/Data\/Application\/)/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-crashreporter" || echo "FAILED: test-crashreporter"
exit "$rc"
