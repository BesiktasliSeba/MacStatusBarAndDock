#!/bin/bash
# test-runsuite.sh: tools/run-suite.sh picks the tests a change touches and runs them as it says (a tree of the test's own, no real test run).
#  1. --changed BASE: a changed source picks every test naming it, a changed test picks itself, an unrelated file picks nothing; new files too
#  2. --asan: a heap overflow and a signed overflow that pass a plain build fail under AddressSanitizer + UBSan
#  3. a test over its time, one over its memory and a failing one fail; what a test leaves running is ended; the exit status says so
#  4. --pure-c and --tier fast pick by what the scripts build
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rc=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
T="$W/t"; mkdir -p "$T/tools" "$T/common" "$T/statusbar"
cp run-suite.py run-suite.sh "$T/tools/"
RS="python3 -I $T/tools/run-suite.py"
printf 'static int foo(void) { return 1; }\n' > "$T/common/Foo.h"
printf 'int bar;\n' > "$T/statusbar/Bar.m"
printf '#!/bin/bash\n# reads common/Foo.h\nexit 0\n' > "$T/tools/test-foo.sh"
printf '#!/bin/bash\n# reads statusbar/Bar.m\nexit 0\n' > "$T/tools/test-bar.sh"
printf '#!/bin/bash\n# reads nothing of ours\nexit 0\n' > "$T/tools/test-other.sh"
printf 'int main(void) { return 0; }\n' > "$T/tools/test-own.c"
printf '#!/bin/bash\ncd "$(dirname "$0")" || exit 1\nclang -o "${TMPDIR:-/tmp}/rs-own.$$" test-own.c && "${TMPDIR:-/tmp}/rs-own.$$"; r=$?; rm -f "${TMPDIR:-/tmp}/rs-own.$$"; exit $r\n' > "$T/tools/test-own.sh"
printf '#!/bin/bash\nclang -target x86_64-apple-ios14.0-macabi -fsyntax-only -x c /dev/null 2>/dev/null; exit 0\n' > "$T/tools/test-cat.sh"
git -C "$T" init -q -b main && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -q -m base
printf 'static int foo(void) { return 2; }\n' > "$T/common/Foo.h"
check "--changed: a changed header picks the test naming it, and only that one" "[ \"\$($RS --changed HEAD --list | grep '^tools/')\" = tools/test-foo.sh ]"
printf 'int baz;\n' > "$T/statusbar/New.m"; printf '#!/bin/bash\n# reads statusbar/New.m\nexit 0\n' > "$T/tools/test-new.sh"
check "  ... a new source and a new test (not in git yet) are picked too" "$RS --changed HEAD --list | grep -qx tools/test-new.sh"
git -C "$T" checkout -q -- common/Foo.h; rm -f "$T/statusbar/New.m" "$T/tools/test-new.sh"; printf 'int main(void) { return 0; }\n' > "$T/tools/test-own.c"
printf 'int main(void) { return 0; } // changed\n' > "$T/tools/test-own.c"
check "  ... a changed test source picks its own script" "[ \"\$($RS --changed HEAD --list | grep '^tools/')\" = tools/test-own.sh ]"
git -C "$T" checkout -q -- tools/test-own.c; printf '# notes\n' > "$T/NOTES.txt"
check "  ... an unrelated file picks nothing" "[ -z \"\$($RS --changed HEAD --list | grep '^tools/')\" ]"
check "--pure-c picks the script that builds a C test, --tier fast leaves the Mac Catalyst one out" \
  "[ \"\$($RS --pure-c --list | grep '^tools/')\" = tools/test-own.sh ] && $RS --all --list | grep -qx tools/test-cat.sh && ! $RS --all --tier fast --list | grep -qx tools/test-cat.sh"
printf '#include <stdlib.h>\n#include <limits.h>\nint main(int c, char **v) { int *a = malloc(16); volatile int i = 4 + (c - 1); int x = a[i]; free(a); int s = INT_MAX; s += c; return (x + s) & 0; }\n' > "$T/tools/test-own.c"
check "made to fail: a heap overflow and a signed overflow pass a plain build" "$RS test-own > $W/plain.out"
check "  ... and fail under --asan, with the sanitizer's report" "! $RS test-own --asan > $W/asan.out && grep -q 'a sanitizer report' $W/asan.out && grep -q 'AddressSanitizer' $W/asan.out"
printf 'int s;\nint main(int c, char **v) { s = 2147483647; s += c; return 0; }\n' > "$T/tools/test-own.c"
check "  ... a signed overflow alone fails under --asan (UBSan)" "! $RS test-own --asan > $W/ub.out && grep -q 'runtime error' $W/ub.out"
printf '#!/bin/bash\nsleep 31.7\n' > "$T/tools/test-slow.sh"
printf '#!/bin/bash\npython3 -I -c "b = bytearray(200 * 1024 * 1024); import time; time.sleep(20)"\n' > "$T/tools/test-big.sh"
printf '#!/bin/bash\necho "FAIL  something"; exit 3\n' > "$T/tools/test-bad.sh"
printf '#!/bin/bash\n(sleep 43.9 &)\nexit 0\n' > "$T/tools/test-leave.sh"
$RS test-slow test-big test-bad test-leave --timeout 3 --mem-mb 100 -j 4 --json > "$W/stop.json"; src=$?
check "made to fail: past its time, over its memory, a failing exit: each fails, the run's status is 1; the one that left a process passes" \
  "[ $src = 1 ] && python3 -I -c \"
import json, sys
d = {t['test']: t for t in json.load(open('$W/stop.json'))['tests']}
assert 'still running after' in d['tools/test-slow.sh']['why'], d['tools/test-slow.sh']
assert 'resident' in d['tools/test-big.sh']['why'], d['tools/test-big.sh']
assert d['tools/test-bad.sh']['why'] == 'exit 3'
assert d['tools/test-leave.sh']['ok'] and d['tools/test-leave.sh']['left_running'] == 1
\""
sleep 1
check "  ... and nothing of theirs is left running" "! ps -A -o command | grep -q '^sleep 43.9$' && ! ps -A -o command | grep -q '^sleep 31.7$\|[b]ytearray(200'"
check "an unknown test name is a usage error (2)" "$RS test-nosuch > /dev/null 2>&1; [ \$? = 2 ]"
[ $rc = 0 ] && echo "test-runsuite: all pass" || echo "test-runsuite: FAILED"
exit $rc
