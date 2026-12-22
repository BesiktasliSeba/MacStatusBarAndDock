#!/bin/bash
# FEATURE: release-contracts, crash-reporter
# test-crosspartexports.sh -- Mac contract and made-to-fail mutation tests for common/CrossPartAPI.h and tools/check-crosspart-exports.py (Wave 0 Pilot).
set -u
cd "$(dirname "$0")" || exit 1
ulimit -c 0 2>/dev/null || true
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-xpart.XXXXXX")
trap 'rm -rf "$W"' EXIT
ROOT=$(cd .. && pwd)
rc=0

pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; rc=1; }

echo "-- 1. Source-level CrossPartAPI.h + repo dlsym scan"
if out=$(python3 -I check-crosspart-exports.py "$ROOT" 2>&1); then
    pass "$out"
else
    fail "source scan failed: $out"
fi

echo "-- 2. CrossPartAPI.h compiles cleanly as pure C11 and Objective-C under -Wall -Werror"
printf '#include "CrossPartAPI.h"\nint main(void) { return 0; }\n' > "$W/c_check.c"
if xcrun clang -std=c11 -Wall -Wextra -Werror -I"$ROOT/common" -o "$W/c_check" "$W/c_check.c" 2>"$W/cc1.err" && "$W/c_check"; then
    pass "CrossPartAPI.h pure-C11 compile (-Wall -Wextra -Werror)"
else
    cat "$W/cc1.err"
    fail "CrossPartAPI.h pure-C11 compile"
fi

printf '#import <Foundation/Foundation.h>\n#include "CrossPartAPI.h"\nint main(void) { return 0; }\n' > "$W/m_check.m"
if xcrun clang -fobjc-arc -Wall -Wextra -Werror -framework Foundation -framework CoreGraphics -I"$ROOT/common" -o "$W/m_check" "$W/m_check.m" 2>"$W/cc2.err" && "$W/m_check"; then
    pass "CrossPartAPI.h Objective-C compile (-fobjc-arc -Wall -Wextra -Werror)"
else
    cat "$W/cc2.err"
    fail "CrossPartAPI.h Objective-C compile"
fi

echo "-- 3. Synthetic multi-arch dylib export check + made-to-fail mutation cases"
mkdir -p "$W/syn/common" "$W/syn/src" "$W/syn/parts"
cp "$ROOT/common/CrossPartAPI.h" "$W/syn/common/CrossPartAPI.h"
cat > "$W/syn/src/Caller.c" <<'EOF'
#include <dlfcn.h>
void caller(void) {
    (void)dlsym(RTLD_DEFAULT, "MSBDOpenLatestSpringBoardCrashReport");
    (void)dlsym(RTLD_DEFAULT, "MSBDKeyPilotHomeV1");
}
EOF

# Build minimal arm64 + arm64e stub dylibs exporting all 63 main symbols so check-crosspart-exports.py exercises real xcrun nm -gU on both slices.
IOS_SDK=""
for cand in "${THEOS:-$HOME/theos}/sdks/iPhoneOS16.5.sdk" "/private/var/msbdlane/theos/sdks/iPhoneOS16.5.sdk" "$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -d "$cand" ]; then IOS_SDK="$cand"; break; fi
done
if [ -n "$IOS_SDK" ]; then
    CC_ALL="xcrun clang -isysroot $IOS_SDK -miphoneos-version-min=15.0 -arch arm64 -arch arm64e -dynamiclib"
    CC_A1="xcrun clang -isysroot $IOS_SDK -miphoneos-version-min=15.0 -arch arm64 -dynamiclib"
    CC_A2="xcrun clang -isysroot $IOS_SDK -miphoneos-version-min=15.0 -arch arm64e -dynamiclib"
    ARCH_ARG=""
    SLICE2_NAME="arm64e"
else
    MAC_SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
    CC_ALL="xcrun clang -isysroot $MAC_SDK -arch x86_64 -arch arm64 -dynamiclib"
    CC_A1="xcrun clang -isysroot $MAC_SDK -arch x86_64 -dynamiclib"
    CC_A2="xcrun clang -isysroot $MAC_SDK -arch arm64 -dynamiclib"
    ARCH_ARG="--archs x86_64,arm64"
    SLICE2_NAME="arm64"
fi
if true; then
    python3 -I - "$ROOT/common/CrossPartAPI.h" "$W/syn" <<'PY'
import os, re, sys
api, out = sys.argv[1], sys.argv[2]
by_lib = {}
pending = None
for ln in open(api):
    m = re.match(r"^\s*//\s*EXPORT:\s*(\w+)\s+(\w+)\s+(main|ext15)\s*$", ln)
    if m:
        pending = m.groups()
        continue
    if pending:
        lib, sym, tier = pending
        pending = None
        if tier == "main" or os.environ.get("SYN_EXT15", "1") == "1":
            by_lib.setdefault(lib, []).append(sym)
for lib, syms in by_lib.items():
    p = os.path.join(out, f"{lib}.c")
    open(p, "w").write("".join(f"__attribute__((visibility(\"default\"))) void {s}(void) {{}}\n" for s in syms))
PY
    built_ok=1
    for lib in MacStatusBarCore DockMagnification MacCCGrabber MacStatusBarSettings MacCrashBlame; do
        $CC_ALL -o "$W/syn/parts/$lib.dylib" "$W/syn/$lib.c" 2>"$W/ld.err" || built_ok=0
    done
    if [ "$built_ok" = 1 ]; then
        if python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" $ARCH_ARG >/dev/null 2>&1; then
            pass "synthetic 5-dylib multi-arch export verification passes"
        else
            fail "synthetic 5-dylib multi-arch export verification failed"
        fi

        # MTF 1: undeclared dlsym(RTLD_DEFAULT, "MSBDMissingNewSymbol") in repo
        printf '\nvoid extra(void) { (void)dlsym(RTLD_DEFAULT, "MSBDMissingNewSymbol"); }\n' >> "$W/syn/src/Caller.c"
        if ! python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" $ARCH_ARG >/dev/null 2>&1; then
            pass "caught MTF 1: undeclared dlsym(RTLD_DEFAULT, \"MSBDMissingNewSymbol\")"
        else
            fail "missed MTF 1: undeclared dlsym target"
        fi
        sed -i '' '$d' "$W/syn/src/Caller.c"

        # MTF 2: symbol hidden in second slice only
        sed 's/visibility("default"))) void MSBDOpenLatestSpringBoardCrashReport/visibility("hidden"))) void MSBDOpenLatestSpringBoardCrashReport/' "$W/syn/MacStatusBarCore.c" > "$W/syn/MacStatusBarCore_hide.c"
        $CC_A1 -o "$W/syn/core1.dylib" "$W/syn/MacStatusBarCore.c"
        $CC_A2 -o "$W/syn/core2.dylib" "$W/syn/MacStatusBarCore_hide.c"
        xcrun lipo -create "$W/syn/core1.dylib" "$W/syn/core2.dylib" -output "$W/syn/parts/MacStatusBarCore.dylib"
        if ! python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" $ARCH_ARG >/dev/null 2>&1; then
            pass "caught MTF 2: MSBDOpenLatestSpringBoardCrashReport hidden in $SLICE2_NAME slice"
        else
            fail "missed MTF 2: hidden $SLICE2_NAME export"
        fi
        $CC_ALL -o "$W/syn/parts/MacStatusBarCore.dylib" "$W/syn/MacStatusBarCore.c"

        # MTF 3: one of the external desktop's exports (tier ext15) missing in DockMagnification.dylib; a build without that desktop
        # (--no-ext15, make MSBD_EXT15=0) does not ask for them
        grep -v 'MSBDDownloadsRecent' "$W/syn/DockMagnification.c" > "$W/syn/DockMagnification_x.c"
        $CC_ALL -o "$W/syn/parts/DockMagnification.dylib" "$W/syn/DockMagnification_x.c"
        if ! python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" $ARCH_ARG >/dev/null 2>&1; then
            pass "caught MTF 3: DockMagnification without MSBDDownloadsRecent (tier ext15)"
        else
            fail "missed MTF 3: a missing ext15 export"
        fi
        if python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" --no-ext15 $ARCH_ARG >/dev/null 2>&1; then
            pass "a build without the external desktop (--no-ext15) does not ask for its exports"
        else
            fail "--no-ext15 still asks for the external desktop's exports"
        fi
        $CC_ALL -o "$W/syn/parts/DockMagnification.dylib" "$W/syn/DockMagnification.c"

        # MTF 4: removing MSBD_EXPORT from a prototype in CrossPartAPI.h
        sed 's/^MSBD_EXPORT void MSBDOpenLatestSpringBoardCrashReport/void MSBDOpenLatestSpringBoardCrashReport/' "$ROOT/common/CrossPartAPI.h" > "$W/syn/common/CrossPartAPI.h"
        if ! python3 -I check-crosspart-exports.py "$W/syn" "$W/syn/parts" $ARCH_ARG >/dev/null 2>&1; then
            pass "caught MTF 4: prototype missing MSBD_EXPORT in CrossPartAPI.h"
        else
            fail "missed MTF 4: prototype missing MSBD_EXPORT"
        fi
    else
        cat "$W/ld.err"
        fail "failed to build synthetic stub dylibs"
    fi
fi

[ "$rc" -eq 0 ] && echo "ALL PASS: test-crosspartexports" || echo "FAILED: test-crosspartexports"
exit "$rc"
