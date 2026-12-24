#!/bin/bash
# test-oldlookoff.sh: an update is not off after its own respring because the crash guard of 1.9.4 had stored a switch-off for "the next start" days ago
# (common/CrashGuard.h; 1.9.5 stores none at its look any more): the root helper's step at an install (test-oldlookoff.m), its place, broken copies.
# OLO_M=<file>: another sshtoggled main.m, e.g. that of 1.9.4 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M=${OLO_M:-../macsettings/sshtoggled/main.m}; rc=0
mkdir -p "$W/common"; cp ../common/*.h "$W/common/"
build() {   # $1 main.m
  { awk 'index($0, "static void ClearOldLooksSwitchOff(void) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$1"
    if grep 'strcmp(argv\[1\], "--after-install") == 0' "$1" | grep -q 'ClearOldLooksSwitchOff(); .*ApplyEnginesAtInstall();'; then echo '#define AFTER_INSTALL ClearOldLooksSwitchOff()'; else echo '#define AFTER_INSTALL ((void)0)'; fi; } > "$W/code.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -I"$W" -framework Foundation -o "$W/t" test-oldlookoff.m 2> "$W/cc.txt"
}
build "$M" || { head -20 "$W/cc.txt"; echo "FAIL  test-oldlookoff.m does not build"; exit 1; }
"$W/t" || rc=1
[ -z "${OLO_M:-}" ] || exit $rc
grep -q '"\$H" --after-install$' ../layout/DEBIAN/postinst && echo "PASS  the installer asks for it at every install and update" || { echo "FAIL  the installer asks for it"; rc=1; }
echo "== made-to-fail copies"
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" "$M" > "$W/bad.m"
  if cmp -s "$M" "$W/bad.m"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.m"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "not asked at an install (1.9.4)" 's/ClearOldLooksSwitchOff\(\); KeepLines/KeepLines/'
bad "asked after the engines, which go by it" 's/ClearOldLooksSwitchOff\(\); (KeepLinesDisabledAfterUpdate\(\); ApplyEnginesAtInstall\(\);)/\1 ClearOldLooksSwitchOff();/'
bad "SpringBoard's word not looked at: a real switch-off goes too" 's/\|\| MSBDGateReadState\(MSBD_GATE_STATE\) != 2\) return;/|| 0) return;/'
bad "the note stays" 's/^    CFPreferencesSetValue\(CFSTR\("crashGuardAction"\), NULL, domain.*$//'
bad "an untested iPadOS too" 's/^    if \(!MSBDVersionTested\(\) \|\| MSBDGateReadState/    if (MSBDGateReadState/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-oldlookoff: PASS" || echo "test-oldlookoff: FAIL"
exit $rc
