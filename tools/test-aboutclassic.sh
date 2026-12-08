#!/bin/bash
# FEATURE: system-menus
# test-aboutclassic.sh -- Headless Mac logic, ASan/UBSan, wiring, and made-to-fail mutation tests for the About This iPad style (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-aboutclassic.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/AboutClassicRule.h
rc=0

build_and_run() { # $1 header, $2 workdir, $3 flags, $4 quiet
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/AboutClassicRule.h" || return 99
    cp test-aboutclassic.c "$d/tools/test-aboutclassic.c" || return 99
    clang -std=c11 -Wall -Wextra -Werror $flags "$d/tools/test-aboutclassic.c" -lm -o "$d/t" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

if [ -f ../statusbar/MSBDSystemMenus.m ]; then
    echo "-- 3. Wiring & direct-link MSBDSystemMenus.m checks"
    if plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)["items"]; r=[x for x in it if x.get("key")=="aboutWindowStyle"]; sys.exit(0 if len(r)==1 and r[0].get("default")=="modern" else 1)'; then
        echo "PASS  Root.plist: aboutWindowStyle defaults to modern"
    else
        echo "FAIL  Root.plist: aboutWindowStyle missing or default != modern"
        rc=1
    fi
    if awk '/^\/\/ ==== SECTION: AboutClassic ====/,/^\/\/ ==== END SECTION: AboutClassic ====/' ../statusbar/MSBDSystemMenus.m | grep -q 'traitCollectionDidChange:'; then
        echo "PASS  MSBDSystemMenus.m (AboutClassic): updates CALayer.borderColor dynamically on traitCollectionDidChange:"
    else
        echo "FAIL  MSBDSystemMenus.m (AboutClassic): missing dynamic borderColor update on traitCollectionDidChange:"
        rc=1
    fi
    if grep -q 'MSBDAboutStyleIsClassic' ../statusbar/StatusBar.x && ! awk '/OldDefaults\(void\)/,/\};/' ../macsettings/sshtoggled/main.m | grep -q 'aboutWindowStyle'; then
        echo "PASS  StatusBar.x + OldDefaults: About This iPad ships ON by default (Modern) on fresh installs and upgrades"
    else
        echo "FAIL  StatusBar.x + OldDefaults: About This iPad default wiring or OldDefaults freeze broken"
        rc=1
    fi
    SDK=$(xcrun --sdk macosx --show-sdk-path)
    FW="$SDK/System/iOSSupport/System/Library/Frameworks"
    cat > "$W/dl.m" <<'OBJC'
#import "MSBDNativeTestStubs.h"
int main(void) {
    @autoreleasepool {
        *MSBDAboutStyleClassicPtr() = YES;
        if (!*MSBDAboutStyleClassicPtr()) return 1;
        *MSBDAboutStyleClassicPtr() = NO;
        return *MSBDAboutStyleClassicPtr() ? 1 : 0;
    }
}
OBJC
    if xcrun clang -target "$(uname -m)-apple-ios15.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
         -fobjc-arc -Wall -Werror -DMSBD_M05_UNIT_TEST=1 -DMSBD_STUB_M05_ONLY=1 -I. -I../statusbar -I../common \
         -framework UIKit -framework QuartzCore -framework CoreGraphics -framework IOKit \
         ../statusbar/MSBDSystemMenus.m MSBDNativeTestStubs.m "$W/dl.m" -o "$W/dl" 2>"$W/dl.err" && "$W/dl"; then
        echo "PASS  direct-link MSBDSystemMenus.m + MSBDNativeTestStubs.m (Mac Catalyst -Wall -Werror)"
    else
        cat "$W/dl.err"; echo "FAIL  direct-link MSBDSystemMenus.m failed"; rc=1
    fi
fi

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/AboutClassicRule.h"
    if cmp -s "$d/AboutClassicRule.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$d/AboutClassicRule.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf "omitting zero/overflow guards in MSBDClassicStorageFraction (causes NaN)" 's/if \(totalBytes == 0\) return 0\.0;\n    if \(availBytes >= totalBytes\) return 0\.0;//s'
mtf "allowing segmented control to ignore traffic lights clearance" 's/double minSegLeft = p\.lightsRight \+ 16\.0;/double minSegLeft = 8.0;/'
mtf "ignoring hostW clamp on narrow portrait host" 's/p\.winWidth = m->width < maxW \? m->width : maxW;/(void)maxW; p.winWidth = m->width;/'
mtf "defaulting unset aboutWindowStyle to Classic instead of Modern" 's/return \(prefValue && strcmp\(prefValue, "classic"\) == 0\) \? 1 : 0;/return (!prefValue || strcmp(prefValue, "classic") == 0) ? 1 : 0;/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-aboutclassic" || echo "FAILED: test-aboutclassic"
exit "$rc"
