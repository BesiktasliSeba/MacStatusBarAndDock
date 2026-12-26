#!/bin/bash
# FEATURE: crash-reporter, crash-guard
# test-crashreporter.sh -- Headless Mac logic, strip -x selector recovery, ASan/UBSan, direct-linked MSBDCrashReporter.m Mac Catalyst unit tests,
# wiring checks, and made-to-fail mutation tests for the Crash Reporter (1.8.9.2; 1.8.9.3: only tweaks named as tweaks; Wave 0 Pilot: direct link).
set -u
cd "$(dirname "$0")" || exit 1
ulimit -c 0 2>/dev/null || true
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-crashrep.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/CrashReporterRule.h
M0=../statusbar/MSBDCrashReporter.m
FIXTURES="$(pwd)/crash-fixtures"
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
rc=0

build_and_run() { # $1 RuleHeader, $2 workdir, $3 extra_flags, $4 quiet, $5 also_strip
    local R=$1 d=$2 flags=$3 q=$4 do_strip=$5
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/CrashReporterRule.h" || return 99
    cp ../common/CrashBlame.h "$d/common/CrashBlame.h" || return 99
    cp ../common/CauseHide.h "$d/common/CauseHide.h" || return 99
    cp ../common/CauseMark.h "$d/common/CauseMark.h" || return 99
    cp test-crashreporter.m "$d/tools/test-crashreporter.m" || return 99
    xcrun clang -fobjc-arc -Wall -Werror $flags -framework Foundation -o "$d/t" "$d/tools/test-crashreporter.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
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

build_and_run_module() { # $1 MSBDCrashReporter.m path, $2 workdir, $3 quiet
    local M=$1 d=$2 q=$3
    [ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; return 99; }
    mkdir -p "$d/statusbar" "$d/logs"
    ln -s "$(cd ../common && pwd)" "$d/common" || return 99
    cp "$M" "$d/statusbar/MSBDCrashReporter.m" || return 99
    cp ../statusbar/MSBDCrashReporter.h "$d/statusbar/MSBDCrashReporter.h" || return 99
    cp ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h "$d/statusbar/" || return 99
    local mflags=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror)
    if [ ! -f "$W/unit.o" ]; then
        xcrun clang "${mflags[@]}" -c test-crashreporter-unit.m -o "$W/unit.o" 2>"$d/cc-unit.txt" \
            || { [ -n "$q" ] || cat "$d/cc-unit.txt"; return 99; }
    fi
    xcrun clang "${mflags[@]}" \
        -DMSBD_CRASH_LOGS_PATH="\"$d/logs\"" \
        -DMSBD_CRASH_REP_STATE_PATH="\"$d/state.plist\"" \
        -DMSBD_CRASH_PICK_CACHE_PATH="\"$d/pick.txt\"" \
        -DMSBD_INSTALLED_CRASHMAP_PATH="\"$d/CrashMap.txt\"" \
        -c "$d/statusbar/MSBDCrashReporter.m" -o "$d/MSBDCrashReporter.o" 2>"$d/cc-mod.txt" \
        || { [ -n "$q" ] || cat "$d/cc-mod.txt"; return 99; }
    xcrun clang "${mflags[@]}" -L"$SDK/System/iOSSupport/usr/lib" \
        -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore \
        "$d/MSBDCrashReporter.o" "$W/unit.o" -o "$d/t_unit" 2>"$d/cc-link.txt" \
        || { [ -n "$q" ] || cat "$d/cc-link.txt"; return 99; }
    local out st=0 part
    for part in ${PART:-all ahead front}; do   # (each a run of its own: the kept state is read once. PART: only this one, for a broken copy)
        if [ "$part" = all ]; then out=$("$d/t_unit" "$FIXTURES" "$d"); else out=$("$d/t_unit" "$FIXTURES" "$d" "$part"); fi
        st=$?
        [ -n "$q" ] || echo "$out"
        [ "$st" = 0 ] || return "$st"
    done
    return 0
}

echo "-- 1. Full suite + strip -x local ObjC IMP recovery (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" "1" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" "0" || rc=1

echo "-- 3. Wiring & module boundary site checks"
check_site() {
    if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
}
check_site "Wave 0 extraction: CrashReporter.h retired, MSBDCrashReporter.m linked in statusbar/Makefile" \
    "[ ! -e ../statusbar/CrashReporter.h ] && [ -f ../statusbar/MSBDCrashReporter.m ] && [ -f ../statusbar/MSBDCrashReporter.h ] && grep -q 'MSBDCrashReporter.m' ../statusbar/Makefile"
check_site "MSBDCrashReporter.m: clean module boundary (no monolith statics gDMInCtor/gMemCrashUserQuitHook/gNativeLayer)" \
    "! grep -qE 'gDMInCtor|gMemCrashUserQuitHook|gNativeLayer' ../statusbar/MSBDCrashReporter.m && grep -q 'MSBD_EXPORT void MSBDOpenLatestSpringBoardCrashReport' ../statusbar/MSBDCrashReporter.m"
check_site "MSBDCrashReporter.m: uses dormant O_EVTONLY DISPATCH_VNODE_WRITE without dlopen" \
    "grep -q 'O_EVTONLY' ../statusbar/MSBDCrashReporter.m && grep -q 'DISPATCH_VNODE_WRITE' ../statusbar/MSBDCrashReporter.m && ! grep -q 'dlopen(' ../statusbar/MSBDCrashReporter.m"
check_site "OptimizePerformance.plist (305: Diagnostics moved there from the Status Bar page): Crash Reporter switch defaults to ON (<true/>) and Include Background Daemon Crashes defaults OFF (<false/>)" \
    "plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sw={x[\"key\"]:x.get(\"default\") for x in it if x.get(\"key\") in (\"crashReporterEnabled\",\"crashReporterDaemons\")}; sys.exit(0 if sw=={\"crashReporterEnabled\":True,\"crashReporterDaemons\":False} else 1)'"
check_site "postrm: removes MacStatusBarAndDock-CrashReporterState.plist" \
    "grep -q 'MacStatusBarAndDock-CrashReporterState.plist' ../layout/DEBIAN/postrm"
check_site "CrashReporterRule.h & MSBDCrashReporter.m: avoid raw __objc_classlist pointer deref, cache UUIDs/symtabs, always return on MSBDRateCoalesceUpdate, and avoid per-file dispatch_sync(main)" \
    "! grep -q '__objc_classlist' ../common/CrashReporterRule.h && grep -q 'objc_copyClassNamesForImage' ../common/CrashReporterRule.h && grep -q 'DMCrashBuildLoadedUUIDMap' ../statusbar/MSBDCrashReporter.m && grep -q 'MSBDCrashSummaryAllowedForUserPopup' ../statusbar/MSBDCrashReporter.m && ! grep -q 'dispatch_sync(dispatch_get_main_queue()' ../statusbar/MSBDCrashReporter.m"

check_site "MSBDCrashReporter.m: the card in place of the Report window is held (nothing else keeps a window: it was gone as soon as it was made), and let go" \
    "awk '/^static void DMCrashReportOpen\\(/{f=1} f&&/gCrashAlertWindow == ww\\) gCrashAlertWindow = nil;/{a=1} f&&a&&/^                gCrashAlertWindow = cw;/{b=1} f&&b&&/MSBDAlertCloseOnLock\\(cw, \\^\\{ if \\(gCrashAlertWindow == cw\\) gCrashAlertWindow = nil; \\}\\);/{c=1} f&&/^}/{exit} END{exit !(a&&b&&c)}' ../statusbar/MSBDCrashReporter.m"
check_site "MSBDCoreInit.x: every change of the app in front has the reporter look at the running apps" \
    "grep -A1 '^    if (realChanged || frontChanged) MSBDCrashReporterNoteFront();' ../statusbar/MSBDCoreInit.x | grep -q '^    else MSBDCrashReporterLookAgain();'"

echo "-- 3b. Fixture privacy: an app's report names no build of the app (its own images' UUIDs made up by trim-crash-report.py)"
fix_uuids() {   # $1 a trimmed app report: 0 when every App / AppPart image has a made-up UUID (...-8000-00000000a0a<n>) and nothing else has one
    python3 -I - "$1" <<'EOF'
import json, re, sys
raw = open(sys.argv[1]).read(); body = json.loads(raw[raw.index('\n') + 1:])
own = [i for i in body['usedImages'] if re.fullmatch(r'App(Part[A-Z]\d*)?(\.dylib)?', i.get('name', ''))]
made = lambda u: re.fullmatch(r'00000000-0000-4000-8000-00000000a0[0-9a-f]{2}', u or '') is not None
sys.exit(0 if own and all(made(i.get('uuid')) for i in own) and not any(made(i.get('uuid')) for i in body['usedImages'] if i not in own) else 1)
EOF
}
if fix_uuids "$FIXTURES/real-156-app-own-code.ips"; then echo "PASS  real-156-app-own-code.ips: the app's 6 own images carry made-up UUIDs, every other image its own"
else echo "FAIL  real-156-app-own-code.ips: an app image keeps its real UUID"; rc=1; fi
python3 -I - "$W/trimsrc.ips" <<'EOF'
import json, sys
app = '/private/var/containers/Bundle/Application/0A1B2C3D-0000-0000-0000-000000000000/Some Real App.app/'
imgs = [{'source': 'P', 'base': 4096, 'size': 4096, 'uuid': '11111111-2222-3333-4444-555555555555', 'path': app + 'Some Real App', 'name': 'Some Real App'},
        {'source': 'P', 'base': 8192, 'size': 4096, 'uuid': '66666666-7777-8888-9999-aaaaaaaaaaaa', 'path': app + 'Frameworks/Real.framework/Real', 'name': 'Real'},
        {'source': 'P', 'base': 12288, 'size': 4096, 'uuid': '6b22dd81-3585-3be6-bc77-ba19810ec0f2', 'path': '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation', 'name': 'CoreFoundation'}]
body = {'procName': 'Some Real App', 'procPath': app + 'Some Real App', 'pid': 7, 'faultingThread': 0, 'usedImages': imgs,
        'threads': [{'id': 1, 'triggered': True, 'frames': [{'imageIndex': 1, 'imageOffset': 16, 'symbol': 'x'}]}]}
open(sys.argv[1], 'w').write(json.dumps({'bug_type': '309', 'name': 'Some Real App'}) + '\n' + json.dumps(body))
EOF
if python3 -I trim-crash-report.py "$W/trimsrc.ips" "$W/trimmed.ips" > /dev/null && fix_uuids "$W/trimmed.ips" \
   && ! grep -qE '11111111-2222|66666666-7777|Some Real App|0A1B2C3D' "$W/trimmed.ips" && grep -q '6b22dd81-3585-3be6-bc77-ba19810ec0f2' "$W/trimmed.ips"; then
    echo "PASS  trim-crash-report.py: an app's own executable and framework get made-up UUIDs (and generic names); Apple's images keep theirs"
else echo "FAIL  trim-crash-report.py keeps an app's own UUID or name"; rc=1; fi
sed 's/            if .uuid. in out: out\[.uuid.\] = self.own_uuid(mine\[1\])//' trim-crash-report.py > "$W/trim-mtf.py"
if ! cmp -s trim-crash-report.py "$W/trim-mtf.py" && python3 -I "$W/trim-mtf.py" "$W/trimsrc.ips" "$W/trimmed-mtf.ips" > /dev/null && ! fix_uuids "$W/trimmed-mtf.ips"; then
    echo "PASS  made to fail: the trimmer without its UUID step is caught (the real UUIDs come back)"
else echo "FAIL  made to fail: the trimmer without its UUID step is not caught"; rc=1; fi

echo "-- 3c. Direct-linked Mac Catalyst unit tests against statusbar/MSBDCrashReporter.m"
build_and_run_module "$M0" "$W/mod" "" || rc=1

echo "-- 4. Made-to-fail mutation copies on CrashReporterRule.h (each must fail)"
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
# 1.8.9.3 (1.8.9.2 showed an app's own framework and the app itself as "Tweaks on stack"): each part of the tweak rule (L1g, L8)
mtf "naming any non-Apple image on the stack a tweak again (the app's own code listed)" "-O2" 's/ && MSBDCrashImageIsTweak\(path, ownRoot, procInJailbreak\)\) \{/) {/'
mtf "the loaded list taking every non-Apple image again (the app's frameworks as loaded tweaks)" "-O2" 's/if \(other && MSBDCrashImageIsTweak\(p, ownRoot, procInJailbreak\) && /if (other && /'
mtf "a jailbreak app's own jailbreak libraries counted as tweaks" "-O2" 's/return MSBDCrashPathInJailbreakRoot\(p\) && !procInJailbreak;/return MSBDCrashPathInJailbreakRoot(p);/'
mtf "/private/var and /var paths not seen as the same place" "-O2" 's/return \[p hasPrefix:\@"\/private\/var\/"\] \? \[p substringFromIndex:8\] : p;/return p;/'
mtf "dropping the own-bundle check" "-O2" 's/    if \(ownRoot\.length && \(\[ownRoot hasSuffix:\@"\/"\] \? \[p hasPrefix:ownRoot\] : \[p isEqualToString:ownRoot\]\)\) return NO;\n//'
mtf "the app's own recursion hiding the tweak below it" "-O2" 's/ && \(ck != kMSBDImgOther \|\| MSBDCrashImageIsTweak\(p, ownRoot, procInJailbreak\)\)//'
mtf "a report's end in dyld not marked (514b: the notice for a web app whose engine was still coming)" "-O2" 's/sum\.byDyld = \[term\[/sum.byDyld = 0 \&\& [term[/'
mtf "a silent exit in dyld not marked (514b)" "-O2" 's/            s\.byDyld = YES;\n//'
mtf "Crash Reporter showing binary procName instead of localized displayName" "-O2" 's/sum\.headline = \[NSString stringWithFormat:\@"%\@ quit unexpectedly\.", trimmed\];/(void)trimmed;/'

echo "-- 4b. Made-to-fail mutation copies on direct-linked MSBDCrashReporter.m (each must fail)"
mtf_mod() { # $1 label, $2 perl expr
    local d="$W/mm$((++mk))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$M0" > "$d/MSBDCrashReporter.m"
    if cmp -s "$d/MSBDCrashReporter.m" "$M0"; then
        echo "FAIL  module mutation unchanged: $1"
        rc=1
        return
    fi
    build_and_run_module "$d/MSBDCrashReporter.m" "$d/w" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $1"
    else
        echo "FAIL  not caught ($st): $1"
        rc=1
    fi
}
mk=0
mtf_mod "dropping MSBDMemorySetUserQuitCallback registration in MSBDCrashReporterLoadPrefs" 's/MSBDMemorySetUserQuitCallback\(MSBDCrashReporterRecordUserQuit\);//'
mtf_mod "running SpringBoard/UIKit queries synchronously inside %ctor (dropping MSBDIsInCtor guard)" 's/if \(MSBDIsInCtor\(\)\) \{/if (0) {/'
mtf_mod "an old report's card with the next report of any app (1.9.3)" 's/if \(alreadySeen \|\| \(nowEpoch - mtime\) > kCrashNews\) continue;/if (alreadySeen) continue;/'
mtf_mod "no card for a new report either" 's/kCrashNews = 180\.0;/kCrashNews = -10.0;/'
mtf_mod "the notice for a web app started without its engine back (514b)" 's/summary\.byDyld && MSBDWebAppWaitsForEngine\(summary\.bundleID\)/summary.byDyld \&\& MSBDWebAppWaitsForEngine(summary.bundleID) \&\& 0/'
mtf_mod "every crash of a waiting web app kept quiet, not only dyld's (514b)" 's/if \(summary\.byDyld && MSBD/if (MSBD/'
PART=ahead mtf_mod "a mark in the future stays (up to 1.9.5)" 's/MSBDCrashMarkNow\(kept, nowEpoch, kCrashNews\)/kept/'
PART=ahead mtf_mod "a report dated tomorrow raises the mark" 's/gCrashWatermarkEpoch = MSBDCrashMarkRaised\(gCrashWatermarkEpoch, mtime, nowEpoch\);/if (mtime > gCrashWatermarkEpoch) gCrashWatermarkEpoch = mtime;/'
PART=front mtf_mod "only the app in front counts as in view (1.9.5.2: no windows)" 's/pe\.wasForeground = DMCrashAppInView\(.*?\]\);\n/pe.wasForeground = [[MSBDFrontApp() bundleIdentifier] isEqualToString:bid];\n/s'
PART=front mtf_mod "the last look is not asked" 's/ \|\| \(pe\.pid > 0 && \[gCrashActiveFgPids containsObject:\@\(pe\.pid\)\]\);/;/'
PART=front mtf_mod "no second look a moment later" 's/if \(mine == turn && gCrashRepOn\) DMCrashLookAtRunning\(\);//'
PART=front mtf_mod "two in view, one put away: no look tells of it (a first state of 1.9.5.3)" 's/gCrashActiveFgPids\.count > 1 && /0 \&\& /'
PART=front mtf_mod "since when an app runs is not noted at a look" 's/        if \(!gCrashKnownRunningStart\[\@\(pid\)\]\) gCrash[^\n]*\n//'
PART=front mtf_mod "an app that ended in view is forgotten at once" 's/kCrashEndedKeep = 10\.0;/kCrashEndedKeep = -1.0;/'
PART=front mtf_mod "half a report counts as read" 's/if \(!body\) \{ notYet\(\); continue; \}/if (!body) continue;/'
PART=front mtf_mod "a report without its whole first line counts as read" 's/if \(!bug\) notYet\(\); //'
PART=front mtf_mod "a report that never gets whole is looked at for good" 's/tries > 5/tries > 500/g'
PART=front mtf_mod "the limits count before the lock is asked" 's/    if \(!its && \(MSBDAlertLockedOrCovered\(\) \|\| MSBDAlertBusy\(gCrashAlertWindow\)\)\) return;\n(.*?if \(dec == MSBDRateSuppressed\) return;\n)/$1    if (!its \&\& (MSBDAlertLockedOrCovered() || MSBDAlertBusy(gCrashAlertWindow))) return;\n/s'
mtf_mod "ignoring MSBDNativeMayOpen crash-guard check in DMCrashReportOpen" 's/if \(!MSBDNativeMayOpen\(\@"Crash Reporter"\)\) \{/if (0) {/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-crashreporter" || echo "FAILED: test-crashreporter"
exit "$rc"
