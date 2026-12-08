#!/bin/bash
# FEATURE: system-utils
# test-asidhealth.sh -- Mac test of 1.8.9.7 Advanced Diagnostics, common/AsidHealthRule.h (System Address-Space Health: leaked, the three states, hidden / Not Available, the median): test-asidhealth.c runs the rule itself, then made-to-fail copies of the rule
# (each must make test-asidhealth.c fail).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-asidhealth.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
clang -O2 -Wall -Wextra -Werror -Wno-unused-function -o "$W/t" test-asidhealth.c || { echo "FAIL  test-asidhealth.c does not build"; exit 1; }
"$W/t" || fails=1
# made-to-fail copies of the rule: the whole common/ folder copied, one header changed (perl -0 expression), test-asidhealth.c built against it
hmut() {   # $1 name, $2 header, $3 perl expression
  rm -rf "$W/m"; mkdir -p "$W/m/common" "$W/m/tools"; cp ../common/*.h "$W/m/common/"; cp test-asidhealth.c "$W/m/tools/"
  cp "$W/m/common/$2" "$W/m/orig.h"; perl -0pi -e "$3" "$W/m/common/$2"
  if cmp -s "$W/m/common/$2" "$W/m/orig.h"; then echo "FAIL  made-to-fail '$1': the change did not apply (test out of date)"; fails=1; return; fi
  if ! clang -O2 -w -o "$W/m/t" "$W/m/tools/test-asidhealth.c" 2>/dev/null; then echo "FAIL  made-to-fail '$1' does not build"; fails=1; return; fi
  if "$W/m/t" >/dev/null 2>&1; then echo "FAIL  made-to-fail '$1' passed"; fails=1; else echo "PASS  made-to-fail caught: $1"; fi
}
hmut "Restart Soon from 1,000" AsidHealthRule.h 's|#define kMSBDAsidSoon 1100L|#define kMSBDAsidSoon 1000L|'
hmut "Restart Now only from 1,600" AsidHealthRule.h 's|#define kMSBDAsidNow  1400L|#define kMSBDAsidNow  1600L|'
hmut "1,400 itself still Restart Soon" AsidHealthRule.h 's|if \(leaked >= kMSBDAsidNow\)|if (leaked > kMSBDAsidNow)|'
hmut "leaked the wrong way round" AsidHealthRule.h 's|: maps - procs;|: procs - maps;|'
hmut "iPadOS 15's refusal shown as Not Available" AsidHealthRule.h 's|    if \(status == kMSBDAsidNoZoneInfo\) return kMSBDAsidShowHidden;\n||'
hmut "no answer hides the group" AsidHealthRule.h 's|if \(!haveAnswer\) return kMSBDAsidShowNotAvailable;|if (!haveAnswer) return kMSBDAsidShowHidden;|'
hmut "an error status shown as a state" AsidHealthRule.h 's#if \(status != kMSBDAsidOK \|\| leaked < 0\) return kMSBDAsidShowNotAvailable;#if (leaked < 0) return kMSBDAsidShowNotAvailable;#'
hmut "the smallest reading instead of the median" AsidHealthRule.h 's|return s\[n / 2\];|return s[0];|'
[ $fails = 0 ] && echo "test-asidhealth: ALL PASSED" || { echo "test-asidhealth: FAILED"; exit 1; }
