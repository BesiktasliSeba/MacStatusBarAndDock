#!/bin/bash
# FEATURE: system-menus
# test-cmdqback.sh -- Command-Q quits again once a shortcut of one's own on it is deleted (1.9.5.3.2, 1086; before: it did nothing in any app until the next
# change of our settings or a restart). See test-cmdqback.m. CQ_TREE: another tree (1.9.5.3.1's must fail).
cd "$(dirname "$0")" || exit 1
T0=${CQ_TREE:-..}; W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-cmdqback.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT; rc=0
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # the source file, out folder
    mkdir -p "$2"
    { for f in 'static uint64_t DMCSStateGet(' 'static void DMCSStateSet(' 'static void DMKCYoursPublish(void) {' 'static void DMWindowKeysYoursChanged(void);' ; do case $f in *';') echo "$f";; *) fn "$1" "$f";; esac; done
      fn "$1" 'static void DMKCYoursLoad(void) {'; fn "$1" 'static void DMQuitPublishCmdQYours(void) {'; } > "$2/cq-real.inc"
    [ "$(grep -c '^static .*{$' "$2/cq-real.inc")" = 5 ] || { echo "a function could not be cut out"; return 1; }
    clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" -I../common -framework Foundation -framework CoreGraphics -o "$2/t" test-cmdqback.m 2> "$2/cc" || { head -20 "$2/cc"; return 1; }
}
build "$T0/statusbar/MSBDInputRouter.x" "$W/real" && "$W/real/t" || rc=1
if [ -z "${CQ_TREE:-}" ]; then
    grep -v 'DMQuitPublishCmdQYours();   // (Command-Q has a word of its own' ../statusbar/MSBDInputRouter.x > "$W/x"
    if cmp -s "$W/x" ../statusbar/MSBDInputRouter.x; then echo "FAIL  made-to-fail: nothing changed"; rc=1
    elif ! build "$W/x" "$W/m" > "$W/log"; then echo "FAIL  made-to-fail: did not build"; rc=1
    elif "$W/m/t" > "$W/out"; then echo "FAIL  made-to-fail: nobody told of Command-Q: NOT caught"; rc=1
    elif grep -q '^FAIL  deleted: Command-Q quits again' "$W/out"; then echo "PASS  made-to-fail: nobody told of Command-Q"; else echo "FAIL  made-to-fail: caught, but not by the deleted shortcut"; rc=1; fi
    perl -pe 's/barListening = gQuitListens && /barListening = /' ../statusbar/MSBDInputRouter.x > "$W/y"
    if cmp -s "$W/y" ../statusbar/MSBDInputRouter.x || ! build "$W/y" "$W/n" > "$W/log"; then echo "FAIL  made-to-fail: nobody listens: nothing changed, or no build"; rc=1
    elif "$W/n/t" > "$W/out"; then echo "FAIL  made-to-fail: nobody listens: NOT caught"; rc=1
    elif grep -q '^FAIL  nobody in SpringBoard' "$W/out"; then echo "PASS  made-to-fail: nobody listens"; else echo "FAIL  made-to-fail: nobody listens: caught by another row"; rc=1; fi
    if fn ../statusbar/MSBDInputRouter.x 'static void DMQuitInstallCmdQShortcut(void) {' | tr -d '\n' | grep -q 'kMSBDQuitFromAppNote.*gQuitListens = YES; *DMQuitPublishCmdQYours();}$'; then echo "PASS  the one who listens says so, then the word is written"
    else echo "FAIL  DMQuitInstallCmdQShortcut does not say that it listens"; rc=1; fi
fi
[ $rc = 0 ] && echo "test-cmdqback: ALL PASS" || echo "test-cmdqback: SOME FAILED"; exit $rc
