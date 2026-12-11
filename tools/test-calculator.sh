#!/bin/bash
# FEATURE: calculator
# test-calculator.sh -- 1.8.9.9 (F43): the Calculator's engine (calculatorapp/engine: decimal maths, the calculator brain) against the iOS 9 port's
# checks and the reference table (tools/test-calculator.c, test-calculator-ref.h), under AddressSanitizer + UBSan. Exit code = failures.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-calc.XXXXXX"); trap 'rm -rf "$W"' EXIT
xcrun clang -std=c99 -O2 -Wall -Wextra -Wno-missing-field-initializers -fsanitize=address,undefined -fno-sanitize-recover=undefined -g \
  ../calculatorapp/engine/cdec.c ../calculatorapp/engine/calc.c test-calculator.c -o "$W/t" -lm 2> "$W/cc" || { cat "$W/cc"; echo "FAIL  test-calculator.c does not build"; exit 1; }
"$W/t" > "$W/out" 2>&1; rc=$?
grep -v '^PASS' "$W/out" | tail -20
[ $rc = 0 ] && echo "PASS  engine: every check (test-calculator.c)" || echo "FAIL  engine: $rc"
exit $rc
