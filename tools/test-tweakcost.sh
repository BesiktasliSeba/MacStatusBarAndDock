#!/bin/bash
# FEATURE: system-utils
# test-tweakcost.sh -- Mac test of 1.8.9.7 Advanced Diagnostics, common/TweakCostRule.h + TweakCostWalk.h (Tweak Resource Breakdown: which images are ours, the overlap share, the rows, rates, pace, sizes): test-tweakcost.c runs the rule itself, then made-to-fail copies of the rule
# (each must make test-tweakcost.c fail).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-tweakcost.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
clang -O2 -Wall -Wextra -Werror -Wno-unused-function -o "$W/t" test-tweakcost.c || { echo "FAIL  test-tweakcost.c does not build"; exit 1; }
"$W/t" || fails=1
# made-to-fail copies of the rule: the whole common/ folder copied, one header changed (perl -0 expression), test-tweakcost.c built against it
hmut() {   # $1 name, $2 header, $3 perl expression
  rm -rf "$W/m"; mkdir -p "$W/m/common" "$W/m/tools"; cp ../common/*.h "$W/m/common/"; cp test-tweakcost.c "$W/m/tools/"
  cp "$W/m/common/$2" "$W/m/orig.h"; perl -0pi -e "$3" "$W/m/common/$2"
  if cmp -s "$W/m/common/$2" "$W/m/orig.h"; then echo "FAIL  made-to-fail '$1': the change did not apply (test out of date)"; fails=1; return; fi
  if ! clang -O2 -w -o "$W/m/t" "$W/m/tools/test-tweakcost.c" 2>/dev/null; then echo "FAIL  made-to-fail '$1' does not build"; fails=1; return; fi
  if "$W/m/t" >/dev/null 2>&1; then echo "FAIL  made-to-fail '$1' passed"; fails=1; else echo "PASS  made-to-fail caught: $1"; fi
}
hmut "a look-alike folder counted as ours" TweakCostRule.h 's|"/usr/lib/MacStatusBarAndDock/";|"/usr/lib/MacStatusBarAndDock";|'
hmut "a path with .. counted" TweakCostRule.h 's#if \(!r \|\| strstr\(path, "/\.\./"\) \|\| strstr\(path, "/\./"\)\)#if (!r)#'
hmut "the real Dopamine folder not known" TweakCostRule.h 's|if \(strncmp\(path, "/private/preboot/", 17\) == 0\) \{|if (0) {|'
hmut "any loader name counted" TweakCostRule.h 's#else if \(strcmp\(r, "/Library/MobileSubstrate/DynamicLibraries/MacStatusBar\.dylib"\) == 0 \|\|#else if (strncmp(r, "/Library/MobileSubstrate/DynamicLibraries/Mac", 45) == 0 ||#'
hmut "a region's whole resident counted for a segment it only overlaps" TweakCostRule.h 's|\(double\)regResident \* \(\(double\)ov / \(double\)regSize\)|(double)regResident|'
hmut "no cap: a part can exceed its mapped segments" TweakCostRule.h 's|    if \(regResident > regSize\) regResident = regSize;\n||; s|return share > ov \? ov : share;|return share;|'
hmut "one part left over still grouped as other parts" TweakCostRule.h 's|if \(n <= maxRows \+ 1\) return n;|if (n <= maxRows) return n;|'
hmut "parts not sorted biggest first" TweakCostRule.h 's|while \(j >= 0 && bytes\[j\] < b\)|while (0 \&\& bytes[j] < b)|'
hmut "a counter going back gives a rate" TweakCostRule.h 's#if \(!wallNs \|\| now < then\) return -1\.0;#if (!wallNs) return -1.0;#'
hmut "a slow walk keeps the 2 s pace" TweakCostRule.h 's|return walkMs > kMSBDTCWalkBudgetMs \? 5\.0 : 2\.0;|return 2.0;|'
hmut "sizes under 100 MB without a decimal" TweakCostRule.h 's|else if \(mb < 99\.95\)|else if (mb < 9.95)|'
[ $fails = 0 ] && echo "test-tweakcost: ALL PASSED" || { echo "test-tweakcost: FAILED"; exit 1; }
