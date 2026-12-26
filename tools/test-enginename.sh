#!/bin/bash
# FEATURE: engine-picker
# test-enginename.sh -- which window engine the root helper lets load, by the stored name (1.9.5.3; test-enginename.m): the real ChosenEngine of
# macsettings/sshtoggled/main.m, then made-to-fail copies. EN_FILE: another copy of it, run alone (1.9.5.2's must fail).
cd "$(dirname "$0")" || exit 1
F0=${EN_FILE:-../macsettings/sshtoggled/main.m}; W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-ename.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
run() {   # $1 main.m, $2 dir: 0 good, 1 rows fail, 99 not built
  mkdir -p "$2"
  { grep -E '^static BOOL gStageManagerChosen|^static BOOL gEngineUnknown|^static NSString \*OffWhy\(void\)|^static BOOL StageManagerTested\(void\)' "$1"; awk 'index($0, "static NSString *ChosenEngine(BOOL *windowing) {") == 1 {p=1} p {print} p && /^}/ {exit}' "$1"; } > "$2/ename-real.inc"
  grep -q ChosenEngine "$2/ename-real.inc" || { echo "FAIL  ChosenEngine not found in $1"; return 99; }
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-value -Wno-misleading-indentation -I"$2" -framework Foundation -o "$2/t" test-enginename.m 2> "$2/cc.txt" || { head -20 "$2/cc.txt"; echo "FAIL  not built"; return 99; }
  "$2/t"
}
run "$F0" "$W/real" || fails=1
if [ -z "${EN_FILE:-}" ]; then
  echo "== made-to-fail copies"
  mtf() {   # $1 name, $2 perl substitution
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$F0" > "$d/main.m"
    cmp -s "$F0" "$d/main.m" && { echo "FAIL  mtf $1: nothing changed"; fails=1; return; }
    run "$d/main.m" "$d/w" > "$d/out.txt" 2>&1; local r=$?
    if [ $r = 1 ]; then echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"; else echo "FAIL  mtf $1: not caught ($r)"; tail -3 "$d/out.txt"; fails=1; fi
  }
  k=0
  mtf "a name nobody knows counts as no pick (up to 1.9.5.2)" 's/    gEngineUnknown = !MSBDExEngineKnown\(engine\);/    gEngineUnknown = NO;/'
  mtf "the stock status bar lets the default load all the same" 's/if \(!stageManager && !gEngineUnknown && st &&/if (!stageManager \&\& st \&\&/'
  mtf "not checked yet counts as not supported (up to 1.9.5.2: a second respring after a first install)" 's/    if \(smVerdict == -1 && StageManagerTested\(\)\) smVerdict = 1;\n//'
  mtf "counted on where it was never tried" 's/smVerdict == -1 && StageManagerTested\(\)/smVerdict == -1/'
  mtf "the old picker's off counts as unknown" 's/    gEngineUnknown = !MSBDExEngineKnown\(engine\);/    gEngineUnknown = !MSBDExEngineKnown(engine) || [engine isEqualToString:\@"off"];/'
fi
[ $fails = 0 ] && echo "test-enginename: all pass" || { echo "test-enginename: FAILED"; exit 1; }
