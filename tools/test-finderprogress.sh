#!/bin/bash
# FEATURE: finder-native
# Mac test of the words under a progress bar in Finder (common/ProgressRule.h), with made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
b() { clang -std=c11 -Wall -Wextra -I"$1" -o "$2" test-finderprogress.c -lm; }
b ../common "$W/t" && "$W/t" || fails=1
mtf() { mkdir -p "$W/$1"; sed "$2" ../common/ProgressRule.h > "$W/$1/ProgressRule.h"; cmp -s ../common/ProgressRule.h "$W/$1/ProgressRule.h" && { echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; }
  if b "$W/$1" "$W/$1/t" 2>/dev/null && ! "$W/$1/t" >/dev/null; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi; }
mtf jumpy 's/e->rate + (r - e->rate) \* k/r/'
mtf hasty 's/now - e->began < 2.0/0/'
[ $fails = 0 ] && echo "ALL PASS"; exit $fails
