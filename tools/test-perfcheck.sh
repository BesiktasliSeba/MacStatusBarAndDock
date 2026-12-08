#!/bin/bash
# FEATURE: system-utils
# test-perfcheck.sh -- Mac test of 1.8.9.7 Advanced Diagnostics, common/PerfCheck.h (Run Performance Check: completes in the hard stop, sane numbers, Cancel within 50 ms, nothing kept when cancelled): test-perfcheck.c runs the rule itself, then made-to-fail copies of the rule
# (each must make test-perfcheck.c fail).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-perfcheck.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
clang -O2 -Wall -Wextra -Werror -Wno-unused-function -o "$W/t" test-perfcheck.c || { echo "FAIL  test-perfcheck.c does not build"; exit 1; }
"$W/t" || fails=1
# made-to-fail copies of the rule: the whole common/ folder copied, one header changed (perl -0 expression), test-perfcheck.c built against it
hmut() {   # $1 name, $2 header, $3 perl expression
  rm -rf "$W/m"; mkdir -p "$W/m/common" "$W/m/tools"; cp ../common/*.h "$W/m/common/"; cp test-perfcheck.c "$W/m/tools/"
  cp "$W/m/common/$2" "$W/m/orig.h"; perl -0pi -e "$3" "$W/m/common/$2"
  if cmp -s "$W/m/common/$2" "$W/m/orig.h"; then echo "FAIL  made-to-fail '$1': the change did not apply (test out of date)"; fails=1; return; fi
  if ! clang -O2 -w -o "$W/m/t" "$W/m/tools/test-perfcheck.c" 2>/dev/null; then echo "FAIL  made-to-fail '$1' does not build"; fails=1; return; fi
  if "$W/m/t" >/dev/null 2>&1; then echo "FAIL  made-to-fail '$1' passed"; fails=1; else echo "PASS  made-to-fail caught: $1"; fi
}
hmut "the memory copy ignores Cancel" PerfCheck.h 's|(while \(MSBDPerfNow\(\) < end) && !MSBDPerfStop\(run, hard\)\) \{\n(\s+memcpy)|$1) {\n$2|'
hmut "the timer part ignores Cancel" PerfCheck.h 's|for \(int i = 0; i < 200 && !MSBDPerfStop\(run, hard\); i\+\+\)|for (int i = 0; i < 200; i++)|'
hmut "a cancelled check returns a result" PerfCheck.h 's|cancelled:\n    out->cancelled = 1; out->tookS = MSBDPerfNow\(\) - t0;\n    return 0;|cancelled:\n    out->cancelled = 0; out->tookS = MSBDPerfNow() - t0;\n    return 1;|'
hmut "multi-core in the wrong unit" PerfCheck.h 's|out->multi = took > 0 \? sum \* 4096\.0 / took / 1e6 : 0;|out->multi = took > 0 ? sum * 4096.0 / took / 1e9 : 0;|'
hmut "memory copy in the wrong unit" PerfCheck.h 's|out->copyGBs = took > 0 \? bytes / took / 1e9 : 0;|out->copyGBs = took > 0 ? bytes / took / 1e12 : 0;|'
hmut "no hard stop budget (a part runs 4 s)" PerfCheck.h 's|double f = 1\.0, start = MSBDPerfNow\(\), end = start \+ 0\.5;|double f = 1.0, start = MSBDPerfNow(), end = start + 4.0;|'
hmut "a change against no last result" PerfCheck.h 's#if \(!\(prev > 0\) \|\| !\(now >= 0\)\) return NAN;#if (!(now >= 0)) return NAN;#'
[ $fails = 0 ] && echo "test-perfcheck: ALL PASSED" || { echo "test-perfcheck: FAILED"; exit 1; }
