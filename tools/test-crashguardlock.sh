#!/bin/bash
# test-crashguardlock.sh -- the crash guard's verdict file and record written by more than one thread and image at once (common/CrashGuard.h;
# tools/test-crashguardlock.c says what is checked). Builds the test three times over (two "images", each its own copy of the guard's functions,
# and the test), runs it, runs it again under ThreadSanitizer, then site checks and made-to-fail copies of the guard (each must fail).
# CRASHGUARD_ROOT=<tree>: the guard from there, e.g. the code before the lock (GUARD_OLD: its API), run only to show what the test sees there.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
ROOT=${CRASHGUARD_ROOT:-$PWD/..}
G=../common/CrashGuard.h
OLD=${CRASHGUARD_ROOT:+-DGUARD_OLD}
printf 'int MSBDTestHelperFn(void) { return 7; }\n' > "$W/helper.c"
clang -dynamiclib -o "$W/helper.dylib" "$W/helper.c" || exit 1
build() {   # $1 the guard header, $2 output, $3 extra flags: the two images and the test, linked
  local H=$1 O=$2 X=$3
  local D=(-DMSBD_DISP_DOMAIN='"com.besiktasliseba.test-msbd.displays"' -DMSBD_GUARD_REPORTS="\"$W/reports\"" -DMSBD_GUARD_VERDICTS="\"$W/verdicts.txt\""
           -DMSBD_GUARD_RECORD="\"$W/record.txt\"" -DMSBD_GUARD_RECENT="\"$W/recent.txt\"" -DMSBD_GUARD_NOTICE_LIB="\"$W/missing-notice.dylib\""
           -DMSBD_GUARD_FILE="\"$W/guard.txt\"" -DMSBD_CAUSE_FILE="\"$W/causes.txt\"" -DMSBD_STEP_FILE="\"$W/step.txt\"" -DMSBD_CRASHMAP="\"$W/missing-crashmap.txt\""
           -DMSBD_GUARD_BLAME_LIB="\"$W/helper.dylib\"" -iquote "$(dirname "$H")" -DMSBD_TEST_GUARD_H="\"$H\"" $OLD)
  clang -c -O1 -g -Wall -Wno-unused-function $X "${D[@]}" -DGUARD_IMAGE=imgA -o "$O.a.o" test-crashguardlock.c || return 1
  clang -c -O1 -g -Wall -Wno-unused-function $X "${D[@]}" -DGUARD_IMAGE=imgB -o "$O.b.o" test-crashguardlock.c || return 1
  clang -O1 -g -Wall -Wno-unused-function $X "${D[@]}" -framework CoreFoundation -o "$O" test-crashguardlock.c "$O.a.o" "$O.b.o"
}
fails=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
build "$ROOT/common/CrashGuard.h" "$W/t" "" || { echo "test-crashguardlock: build FAILED"; exit 1; }
mkdir -p "$W/reports"
"$W/t" | tee "$W/out.txt"; rc=${PIPESTATUS[0]}
[ -n "$CRASHGUARD_ROOT" ] && { echo "test-crashguardlock: run on $ROOT (exit $rc)"; exit $rc; }
[ $rc = 0 ] || fails=1
build "$ROOT/common/CrashGuard.h" "$W/ts" "-fsanitize=thread" || { echo "FAIL  the ThreadSanitizer build"; fails=1; }
if [ -x "$W/ts" ]; then
  TSAN_OPTIONS="halt_on_error=0 exitcode=66" "$W/ts" > "$W/tsan.txt" 2>&1; trc=$?
  check "under ThreadSanitizer: the same checks pass, no data race reported" "[ $trc = 0 ] && ! grep -q 'WARNING: ThreadSanitizer' '$W/tsan.txt'"
  grep -A12 'WARNING: ThreadSanitizer' "$W/tsan.txt" | head -40
fi
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2" > "$W/fn"; }
check "the verdict file's read-modify-write runs under the file's lock (every image, every thread)" \
  "fn 'static inline void MSBDGuardKeepVerdict(' $G && grep -q 'int lk = MSBDGuardFileLock(MSBD_GUARD_VERDICTS, 1);' \$W/fn && grep -q 'MSBDGuardFileUnlock(lk);' \$W/fn"
# underlock <n> <a function's text>: it adds to the record in n places, each between taking the record's lock and giving it back
underlock() {
  awk -v want="$1" '/MSBDGuardFileLock\(MSBD_GUARD_RECORD/ {l = 1} /^ *MSBDGuardFileUnlock\(lk\);/ {l = 0}
    /fopen\(MSBD_GUARD_RECORD, "a"\)/ {n++; if (!l) bad = 1} END {exit !(n == want && !bad)}' "$2"
}
check "the record is rewritten under its lock, and every line added to it goes through the locked helpers" \
  "fn 'static inline void MSBDGuardWriteRecord(' $G && grep -q 'int lk = MSBDGuardFileLock(MSBD_GUARD_RECORD, 0);' \$W/fn \
   && ! grep -q 'fopen(MSBD_GUARD_RECORD, \"a\")' ../loader/CrashNotice.m && [ \$(grep -c 'MSBDGuardRecordAppend(line)' ../loader/CrashNotice.m) = 2 ] \
   && [ \$(grep -c 'fopen(MSBD_GUARD_RECORD, \"a\")' $G) = 4 ] \
   && fn 'static inline int MSBDGuardRecordAppend(' $G && grep -q 'MSBDGuardFileLock(MSBD_GUARD_RECORD, 0)' \$W/fn \
   && fn 'static inline int MSBDGuardRecordAddCause(' $G && grep -q 'MSBDGuardFileLock(MSBD_GUARD_RECORD, 0)' \$W/fn \
   && fn 'static inline void MSBDGuardNoticeLoad(void) {' $G && underlock 2 \$W/fn \
   && fn 'static inline void MSBDGuardClassLook(void) {' $G && grep -q 'MSBDGuardRecordAddCause(first, now)' \$W/fn && ! grep -q 'fopen' \$W/fn"
check "the lock is taken on the file the path names now (a rename over it while waiting: taken again), and never waits past 2 s" \
  "fn 'static inline int MSBDGuardFileLock(' $G && grep -q 'flock(fd, LOCK_EX | LOCK_NB)' \$W/fn && grep -q 'a.st_ino == b.st_ino' \$W/fn && grep -q 'tries < 400' \$W/fn"
mutant() {   # $1 name, $2 site, $3 replacement: a copy of the guard with one part broken; the test must fail on it
  mkdir -p "$W/m-$1" && cp ../common/*.h "$W/m-$1/" || return 1
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1, "mutant site not found"; open(sys.argv[1],"w").write(s.replace(sys.argv[2], sys.argv[3]))' "$W/m-$1/CrashGuard.h" "$2" "$3" || return 1
  build "$W/m-$1/CrashGuard.h" "$W/m-$1/t" "" 2>/dev/null || return 1
  ! "$W/m-$1/t" > "$W/m-$1/out.txt" 2>&1
}
check "made to fail: the verdict file's lock left out" "mutant noverdictlock '    int lk = MSBDGuardFileLock(MSBD_GUARD_VERDICTS, 1);' '    int lk = -1;'"
check "made to fail: the record's added cause checked and appended outside the lock" "mutant nocauselock '    int lk = MSBDGuardFileLock(MSBD_GUARD_RECORD, 0);
    if (lk < 0) return 0;   // (no record: nothing to add to)' '    int lk = -1;'"
check "made to fail: the line for an update added after the record's lock was given back" \
  "fn 'static inline void MSBDGuardNoticeLoad(void) {' $G && awk '/^    if \(t && \(action == 2/ {print \"    MSBDGuardFileUnlock(lk);\"} {print}' \$W/fn > \$W/early && ! cmp -s \$W/fn \$W/early && ! underlock 2 \$W/early"
check "made to fail: the lock kept on a file renamed over while waiting" "mutant noino 'a.st_dev == b.st_dev && a.st_ino == b.st_ino' '1'"
check "made to fail: the helper library's handle never kept (opened at every lookup, as before)" "mutant reopen 'if (h && !__atomic_compare_exchange_n(&handle, &none, h, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) { dlclose(h); h = none; }' '(void)none;'"
[ $fails = 0 ] && echo "test-crashguardlock: all checks pass" || { echo "test-crashguardlock: FAILED"; exit 1; }
