#!/bin/bash
# test-mixaudioellekit.sh: Mac unit + contract test for MixAudio's ElleKit 1.2 Probabilistic Guard Malloc over-read guard
# (common/MixAudioElleKitGuard.h + mixaudio/MixAudio.x).
# ElleKit 1.2's getOriginal and LHExecMemory copy relocated ARM64 instruction bytes from a Swift [UInt8] buffer into a freshly allocated
# trampoline page using `memcpy(page, codes, codes.count * 8)` (lsl #3 instead of byte count). When Darwin's Probabilistic Guard Malloc
# samples that [UInt8] allocation (e.g. 160 bytes = 32-byte Swift header + 128-byte capacity, right-aligned against a PROT_NONE guard page),
# reading 320 bytes crosses into the PROT_NONE page during MixAudio's startup %hookf calls and kills the app with SIGBUS.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
X0=${MA_X:-../mixaudio/MixAudio.x}
H0=${MA_EG_H:-../common/MixAudioElleKitGuard.h}

cat > "$W/fakeellekit.c" <<'EOF'
#include <stddef.h>
#include <stdint.h>
#include <string.h>
__attribute__((noinline, visibility("default")))
void FakeElleKitCopyOrig(void *dst, const uint8_t *codes, size_t count) {
    memcpy(dst, codes, count * 8);
}
__attribute__((noinline, visibility("default")))
void FakeMSHookFunction(void *sym, void *rep, void **orig) {
    (void)sym; (void)rep;
    if (orig) *orig = NULL;
}
EOF

cat > "$W/fakesubstrate.c" <<'EOF'
#include <stddef.h>
#include <stdint.h>
#include <string.h>
__attribute__((noinline, visibility("default")))
void FakeSubstrateCopy(void *dst, const uint8_t *codes, size_t count) {
    memcpy(dst, codes, count * 8);
}
__attribute__((noinline, visibility("default")))
void FakeSubstrateHookFunction(void *sym, void *rep, void **orig) {
    (void)sym; (void)rep;
    if (orig) *orig = NULL;
}
EOF

clang -O1 -fno-builtin-memcpy -dynamiclib -install_name /usr/local/lib/libellekit.dylib \
      -o "$W/libfakeellekit.dylib" "$W/fakeellekit.c" || { echo "FAIL  could not build libfakeellekit.dylib"; exit 1; }
clang -O1 -fno-builtin-memcpy -dynamiclib -install_name /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate \
      -o "$W/libfakesubstrate.dylib" "$W/fakesubstrate.c" || { echo "FAIL  could not build libfakesubstrate.dylib"; exit 1; }

run() {   # $1 MixAudio.x, $2 MixAudioElleKitGuard.h (may be missing), $3 work dir, $4 quiet
  local X=$1 H=$2 d=$3 q=$4 n=0 out have=0
  mkdir -p "$d/common"
  if [ -f "$H" ]; then cp "$H" "$d/common/MixAudioElleKitGuard.h"; have=1; fi
  clang -O1 -Wall -Wextra -Werror=implicit-function-declaration -DHAVE_GUARD_H=$have -I"$d" \
        -o "$d/t" test-mixaudioellekit.c 2> "$d/cc.txt" \
    || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  test-mixaudioellekit.c did not build"; return 99; }
  out=$("$d/t" "$W/libfakeellekit.dylib" "$W/libfakesubstrate.dylib"); n=$?
  [ -n "$q" ] || echo "$out"
  if [ $n -ge 128 ]; then [ -n "$q" ] || echo "FAIL  runner ended on signal $((n - 128))"; n=1; fi
  sc() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  sc "MixAudio.x includes common/MixAudioElleKitGuard.h" \
     "grep -q '^#include \"../common/MixAudioElleKitGuard.h\"' $X"
  sc "MAEnsureSafeFunctionHooks marks mixaudio-ellekit-guard and guards MSHookFunction's provider before %hookf installation" \
     "awk '/^static void MAEnsureSafeFunctionHooks\\(void\\) \\{/,/^}/' $X | grep -q 'DM_FEATURE_MARK(\"mixaudio-ellekit-guard\");' && awk '/^static void MAEnsureSafeFunctionHooks\\(void\\) \\{/,/^}/' $X | grep -q 'MSBDGuardElleKitMemcpy((const void \\*)&MSHookFunction)'"
  sc "%ctor runs MAEnsureSafeFunctionHooks before %init(MAOutput) and %init(MAQueue)" \
     "awk '/^%ctor \\{/,/^}/' $X | awk '/if \\(!MAExcludedProcess\\(\\)\\) MAEnsureSafeFunctionHooks\\(\\);/{g=NR} /if \\(!MAExcludedProcess\\(\\)\\) \\{ %init\\(MAOutput\\); %init\\(MAQueue\\); \\}/{h=NR} END{exit !(g>0 && h>g)}'"
  sc "MixAudioElleKitGuard.h is plain C with no Objective-C, heap allocation, or logging" \
     "[ -f $d/common/MixAudioElleKitGuard.h ] && ! grep -Eq '@|objc|malloc|calloc|free\\(|printf|NSLog' $d/common/MixAudioElleKitGuard.h"
  return $n
}

run "$X0" "$H0" "$W/real"; rc=$?
if [ -z "$MA_X" ] && [ -z "$MA_EG_H" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 file (x or h), $3 perl expression
    local d="$W/mut$((++k))" x="$X0" h="$H0" c
    mkdir -p "$d"
    if [ "$2" = x ]; then
      c="$d/MixAudio.x"; perl -0pe "$3" "$X0" > "$c"; x=$c; cmp -s "$c" "$X0"
    else
      [ -f "$H0" ] || { echo "FAIL  made-to-fail copy \"$1\": $H0 missing"; rc=1; return; }
      c="$d/MixAudioElleKitGuard.h"; perl -0pe "$3" "$H0" > "$c"; h=$c; cmp -s "$c" "$H0"
    fi && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$x" "$h" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  mtf "guard not called before %init(MAOutput) in %ctor" x 's/if \(!MAExcludedProcess\(\)\) MAEnsureSafeFunctionHooks\(\);//'
  mtf "over-read across unreadable guard page not clamped" h 's/(static inline size_t MSBDReadablePrefixLen\([^{]*\{)/$1 return len;/'
  mtf "multi-page readable buffer truncated at first VM region" h 's/cur \+= avail;\s*rem -= avail;/break;/'
  mtf "non-ElleKit hooker filter disabled" h 's/(static inline int MSBDIsElleKitImage\([^{]*\{)/$1 return 1;/'
  mtf "read-only GOT page not unprotected before write" h 's/if \(need_protect\) \{/if (0 \&\& need_protect) {/'
fi
[ $rc = 0 ] && echo "test-mixaudioellekit: all checks pass" || { echo "test-mixaudioellekit: checks FAILED"; exit 1; }
