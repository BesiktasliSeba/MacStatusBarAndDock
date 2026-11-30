#!/bin/bash
# test-lockmsg.sh -- Headless Mac logic, ASan/UBSan, wiring, privacy, and made-to-fail mutation tests for the Lock Screen message (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-lockmsg.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/MacLockMessage.h
rc=0

build_and_run() {
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/MacLockMessage.h" || return 99
    cp test-lockmsg.m "$d/tools/test-lockmsg.m" || return 99
    clang -fobjc-arc -Wall -Werror $flags -framework Foundation -o "$d/t" "$d/tools/test-lockmsg.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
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

if [ -f ../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist ]; then
    echo "-- 3. Wiring & privacy checks"
    if plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/MacLockScreen.plist | python3 -I -c '
import json, sys
items = json.load(sys.stdin)["items"]
by_key = {x["key"]: x for x in items if "key" in x}
assert "showLockMessage" in by_key and "lockMessage" in by_key
assert by_key["showLockMessage"]["default"] is False
assert by_key["lockMessage"]["cell"] == "PSEditTextCell"
assert by_key["lockMessage"].get("autoCaps") == "None"
'; then
        echo "PASS  MacLockScreen.plist: showLockMessage default OFF & lockMessage PSEditTextCell autoCaps string valid"
    else
        echo "FAIL  MacLockScreen.plist: showLockMessage / lockMessage check failed"
        rc=1
    fi
fi

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/MacLockMessage.h"
    if cmp -s "$d/MacLockMessage.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$d/MacLockMessage.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf "removing non-resting CTA preemption (hides Touch ID Try Again and USB prompt)" 's/if \(cta\.length > 0 && !MLIsRestingLockedCTA\(cta, restingLockedCTAs\)\) \{\n.*?return cta;\n    \}//s'
mtf "omitting Home-button no-passcode 'Press home to open' from MLDefaultRestingLockedCTAs" 's/\@"Press home to open",\n//'
mtf "replacing grapheme-safe truncation with naive UTF-16 cut at 140 (breaks ZWJ emoji)" 's/cutUTF16 = subRange\.location;/cutUTF16 = MLS_MAX_MESSAGE_CHARS;/'
mtf "omitting 570-byte UTF-8 cap for char lockMessage[580] (strlcpy slices ZWJ emoji -> nil NSString)" 's/ \|\| utf8Bytes > MLS_MAX_MESSAGE_UTF8_BYTES/ || (utf8Bytes ? NO : NO)/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-lockmsg" || echo "FAILED: test-lockmsg"
exit "$rc"
