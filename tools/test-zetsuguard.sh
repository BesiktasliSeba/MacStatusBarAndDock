#!/bin/bash
# Mac test of the Zetsu observer guard (common/ZetsuGuard.h, 1.8.9.6 rebuild) and its hook in statusbar/MSBDLegacyEngines.x:
# 1. test-zetsuguard.m: the guard with a stand-in SBReusableSnapshotItemContainer and blocks of Zetsu 1.6.6's shape (-O2; then AddressSanitizer +
#    UndefinedBehaviorSanitizer where this Mac has them, with the stand-in block really messaging a freed card if it ever runs late).
# 2. test-zetsuguard-built.m: the hook DMZetsuGuardAddBlock cut out of MSBDLegacyEngines.x as built, in a binary named Zetsu.dylib (so the guard's
#    image check meets the real name), plus the controls (another engine, the debug switch) that reproduce Zetsu's would-be use-after-free.
# 3. Wiring and hold-switch checks in the sources.
# 4. Made-to-fail copies of the header (each must make the test fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rc=0
H=../common/ZetsuGuard.h
M09=../statusbar/MSBDLegacyEngines.x
CF="-fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"

SAN=""
if printf 'int main(void){return 0;}\n' | clang -x c -fsanitize=address,undefined -o "$W/sp" - >/dev/null 2>&1 && "$W/sp" >/dev/null 2>&1; then
    SAN="-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer"
fi

unit() {   # unit <header> <outdir> <extra flags> [q]: builds test-zetsuguard.m against that header copy and runs it
    local hdr="$1" d="$2" fl="$3" q="${4:-}"
    mkdir -p "$d/common" "$d/tools"
    cp "$hdr" "$d/common/ZetsuGuard.h"; cp test-zetsuguard.m "$d/tools/"
    clang $CF $fl -o "$d/t" "$d/tools/test-zetsuguard.m" >"$d/build.log" 2>&1 || { [ -z "$q" ] && cat "$d/build.log"; return 99; }
    if [ -n "$q" ]; then "$d/t" >"$d/run.log" 2>&1; else "$d/t"; fi
}
extract() {   # extract <MSBDLegacyEngines.x> <out>: the hook's statics and DMZetsuGuardAddBlock, as written
    awk '/^static id \(\*o_ZGAddBlock\)/ {p=1} p {print} p && /^}/ && seen {exit} /^static id DMZetsuGuardAddBlock\(/ {seen=1}' "$1" > "$2"
    grep -q '^static id DMZetsuGuardAddBlock(' "$2" && grep -q '^static Class gZGCardClass;' "$2"
}
built() {   # built <header> <MSBDLegacyEngines.x> <outdir> [flags]
    local hdr="$1" m="$2" d="$3" fl="${4:-}"
    mkdir -p "$d/common" "$d/tools"
    cp "$hdr" "$d/common/ZetsuGuard.h"; cp test-zetsuguard-built.m "$d/tools/"
    extract "$m" "$d/extract.inc" || { echo "FAIL  could not cut DMZetsuGuardAddBlock out of MSBDLegacyEngines.x"; return 98; }
    clang $CF $fl -DZG_EXTRACT="\"$d/extract.inc\"" -o "$d/Zetsu.dylib" "$d/tools/test-zetsuguard-built.m" >"$d/build.log" 2>&1 || { cat "$d/build.log"; return 99; }
    "$d/Zetsu.dylib"
}

echo "-- 1. the guard (stand-in card, Zetsu-shaped blocks)"
unit "$H" "$W/u" "-O2" || rc=1
if [ -n "$SAN" ]; then
    if unit "$H" "$W/us" "-O1 -g $SAN -DZG_REAL_UAF" q; then echo "PASS  ASan + UBSan run clean (the stand-in block would message a freed card if it ran late)"; else tail -n 30 "$W/us/run.log"; echo "FAIL  ASan + UBSan run"; rc=1; fi
else
    echo "SKIP  ASan + UBSan (not available on this host)"
fi

echo "-- 2. as built: DMZetsuGuardAddBlock from MSBDLegacyEngines.x"
built "$H" "$M09" "$W/b" "-O2" || rc=1

echo "-- 3. wiring and hold switch"
FAILS=""
wire() { if eval "$1"; then echo "PASS  $2"; else echo "FAIL  $2"; FAILS="$FAILS
  wiring: $2"; rc=1; fi; }
fnb() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }   # (the definition, not a prototype)
INST=$(fnb "$M09" "static void DMInstallZetsuObserverGuard(void) {")
HOOK=$(fnb "$M09" "static id DMZetsuGuardAddBlock(")
wire 'grep -q "^#define MSBD_ZETSU_GUARD_SHIPPED 1$" "$H"' "hold switch MSBD_ZETSU_GUARD_SHIPPED defaults to 1 (shipped)"
wire 'printf "%s\n" "$INST" | sed -n 2p | grep -q "^#if MSBD_ZETSU_GUARD_SHIPPED$" && printf "%s\n" "$INST" | grep -q "^#endif$"' "held (0): the installer is empty, nothing hooked"
wire 'printf "%s\n" "$INST" | grep -q "DMZetsuInstalled()" && printf "%s\n" "$INST" | grep -q "objc_getClass(kMSBDZetsuCardClassName)" && printf "%s\n" "$INST" | grep -q "MSHookMessageEx(\[NSNotificationCenter class\], s, (IMP)DMZetsuGuardAddBlock, (IMP \*)&o_ZGAddBlock)"' "installed once Zetsu's tested build is loaded, on the card class"
wire '! printf "%s\n" "$INST" | grep -q "DMActiveEngine" && printf "%s\n" "$HOOK" | grep -q "DMActiveEngine() == DMEngineZetsu"' "the engine is checked per registration (a live switch to Zetsu is covered), not once at install"
wire '! grep -rq "ZetsuAlertHostController\|allocWithZone" "$M09" ../statusbar/MSBDDebugTriggers.x && ! grep -v "^//" "$H" | grep -q "ZetsuAlertHostController\|allocWithZone"' "the 1.5.0 alert-host tracking is gone (no +allocWithZone: added to any class)"
wire 'printf "%s\n" "$HOOK" | grep -q "MSBDZetsuGuardBlock(block, gZGCardClass, kMSBDZetsuImageName, &wrapped, &box)" && printf "%s\n" "$HOOK" | grep -q "MSBDZetsuGuardRegistered(box, self, token)"' "the hook wraps with Zetsu's image name and hands the token over"
wire '[ "$(grep -rl "common/ZetsuGuard.h\"" ../statusbar ../common ../dock 2>/dev/null | wc -l | tr -d " ")" = "1" ]' "ZetsuGuard.h is included by exactly one tweak source (it defines two classes)"
wire 'grep -B1 "^#include \"../common/ZetsuGuard.h\"" "$M09" | grep -q "^#define MSBD_ZG_LOG(...) DMLog(__VA_ARGS__)$"' "the guard's log goes to DMLog (compiled out of release builds)"

echo "-- 4. made-to-fail copies (each must fail)"
mtf() {   # mtf <name> <perl substitution> [as-built]
    local name="$1" sub="$2" mode="${3:-unit}" d="$W/m_$1"
    mkdir -p "$d"
    perl -0pe "$sub" "$H" > "$d/ZetsuGuard.h"
    if cmp -s "$H" "$d/ZetsuGuard.h"; then echo "FAIL  MTF $name: the mutation did not apply"; rc=1; return; fi
    local r
    if [ "$mode" = built ]; then (built "$d/ZetsuGuard.h" "$M09" "$d/b" "-O1") >"$d/out.log" 2>&1; r=$?
    else (unit "$d/ZetsuGuard.h" "$d/u" "-O1" q) >"$d/out.log" 2>&1; r=$?; fi
    if [ "$r" -ne 0 ] && [ "$r" -ne 99 ] && [ "$r" -ne 98 ]; then echo "PASS  MTF $name caught (rc $r)"; else echo "FAIL  MTF $name NOT caught (rc $r)"; FAILS="$FAILS
  MTF $name not caught (rc $r)"; rc=1; fi
}
mtf no-dead-check  's/if \(atomic_load\(&box->_dead\)\) \{/if (0) {/'
mtf no-sentinel    's/- \(void\)dealloc \{ \[_box msbd_cardGone\]; \}/- (void)dealloc { }/'
mtf no-removal     's/\[center removeObserver:token\];/(void)center; (void)token;/'
mtf no-origin      's/if \(!MSBDBlockCodeInImage\(block, imageName\)\) return kMSBDZGNotZetsu;/(void)imageName;/'
mtf no-shape       's/if \(\(head->flags & kMSBDBlockHasCopyDispose\) \|\| MSBDBlockSize\(block\) != kMSBDBlockFirstCapture \+ sizeof\(void \*\)\) return kMSBDZGShape;/(void)head;/'
mtf old-rule       's/if \(c == cls\) return YES;/if (0) return YES;/'
mtf no-heap-check  's/if \(have < sizeof\(void \*\) \|\| have < need\) return NO;/(void)have; (void)need;/'
mtf late-token     's/if \(atomic_load\(&box->_dead\)\) dispatch_async\(dispatch_get_main_queue\(\), \^\{ \[box msbd_detach\]; \}\);//'
mtf built-no-dead  's/if \(atomic_load\(&box->_dead\)\) \{/if (0) {/' built
mtf built-no-reg   's/box->_token = token;/(void)token;/' built

if [ "$rc" -eq 0 ]; then echo "test-zetsuguard: PASS"; else echo "test-zetsuguard: FAIL${FAILS:+ -- failed:$FAILS}"; fi
exit $rc
