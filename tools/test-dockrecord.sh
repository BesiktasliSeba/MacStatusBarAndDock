#!/bin/bash
# test-dockrecord.sh: the Dock part hooks nothing where SpringBoard's Dock layout record is not the one we know (common/DockRecord.h, 1.9.5): the
# check on stand-ins with the types read from iPadOS 15.6.1 to 18.5 (hooktypes-ipados.txt) and 26.0.1's; where dock/Dock.x asks; made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
X=../dock/Dock.x H=../common/DockRecord.h
[ -f "$H" ] || { echo "FAIL  $H is missing"; exit 1; }
awk '/^typedef struct \{/{b=$0; f=1; next} f{b=b"\n"$0} f&&/^\} DMDockMetrics;/{print b; exit} f&&/^\}/{f=0}' "$X" > "$W/record.h"
[ "$(grep -c DMDockMetrics "$W/record.h")" = 1 ] || { echo "FAIL  DMDockMetrics was not found in $X"; exit 1; }
cp "$H" "$W/"
args=()
while IFS=$'\t' read -r v m t _; do [ "$m" = "-[SBFloatingDockView getMetrics:forBounds:]" ] && args+=("$v $t"); done < hooktypes-ipados.txt
[ "${#args[@]}" = 4 ] || { echo "FAIL  hooktypes-ipados.txt has ${#args[@]} versions of the record, not 4"; exit 1; }
run() {   # <folder with record.h and DockRecord.h> <out>
  clang -fobjc-arc -Wall -Werror -framework Foundation -I "$1" -o "$1/t" test-dockrecord.m 2> "$2" && "$1/t" "${args[@]}" >> "$2" 2>&1
}
echo "== the check as shipped"
run "$W" "$W/out" || rc=1; cat "$W/out"

echo "== the record as the iPad build has it"
SDK=$(ls -d "${THEOS:-$HOME/theos}"/sdks/iPhoneOS16.5.sdk 2>/dev/null)
if [ -n "$SDK" ]; then   # (a type text that differs from SpringBoard's would switch the Dock off on 15 to 18: asked of the SDK the package is built with)
  printf '#import <UIKit/UIKit.h>\n#include "record.h"\nconst char *dm_ours = @encode(DMDockMetrics *);\n' > "$W/enc.m"
  for a in arm64 arm64e; do
    clang -fobjc-arc -target $a-apple-ios15.0 -isysroot "$SDK" -I "$W" -S -emit-llvm -o "$W/enc-$a.ll" "$W/enc.m" 2> "$W/enc.err" || { echo "FAIL  the record does not build for $a"; head -3 "$W/enc.err"; rc=1; continue; }
    ours=$(sed -n 's/.* c"\([^"]*}\)\\00".*/\1/p' "$W/enc-$a.ll")
    for t in "${args[@]}"; do
      theirs=${t#* v56@0:8}; theirs=${theirs%16\{CGRect*}
      if [ -n "$ours" ] && [ "$ours" = "$theirs" ]; then echo "ok    $a: the same type text as iPadOS ${t%% *}"; else echo "FAIL  $a: not the type text of iPadOS ${t%% *}: $ours"; rc=1; fi
    done
  done
else echo "FAIL  no iPhoneOS16.5.sdk to ask"; rc=1; fi

echo "== where Dock.x asks"
site() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "FAIL  $1"; rc=1; fi; }
asks() {   # <Dock.x>: in %ctor, the check comes before any hook, and its way out ends the constructor
  awk '/^%ctor \{/{f=1} f&&/if \(!MSBDDockRecordKnown\(objc_getClass\("SBFloatingDockView"\), @encode\(DMDockMetrics \*\)\)\) \{/{k=NR; g=1}
       f&&g&&!r&&/^        return;/{r=NR} f&&!h&&(/^ *%init/||/%init\(/||/MSHookMessageEx/||/DMEditHook\(\)/){h=NR} f&&/^\}/{exit} END{exit !(k && r && h && k < r && r < h)}' "$1"
}
asks "$X"; site "the constructor asks before its first hook, and stops there" $?
awk '/^%ctor \{/{f=1} f&&/if \(!MSBDDockRecordKnown\(/{g=1} g{print} g&&/^    \}/{exit}' "$X" > "$W/way"
grep -q 'MSBDWatchMacStatusBarOff();' "$W/way" && grep -q 'MSAutoLockWatchFromDock(' "$W/way"; site "the two watches that are not the Dock's still start" $?
grep -q 'MSBDDiagWrite(@"Dock"' "$W/way"; site "Report a Problem says so" $?
grep -q '^        os_log_error(OS_LOG_DEFAULT, "MacStatusBar&Dock: ' "$W/way"; site "the system log says so in every build and on every version (Report a Problem's lines are kept only on some)" $?

echo "== made-to-fail copies"
bad() {   # <name> <sed on DockRecord.h>
  local d; d=$(mktemp -d "$W/bad.XXXX"); cp "$W/record.h" "$d/"; sed "$2" "$H" > "$d/DockRecord.h"; cmp -s "$d/DockRecord.h" "$H" && { echo "FAIL  $1: the copy is the same"; return; }
  if run "$d" "$d/out"; then echo "FAIL  not caught: $1"; elif [ -x "$d/t" ]; then echo "ok    caught: $1 ($(grep -c 'FAIL:' "$d/out") rows)"; else echo "FAIL  $1 does not build"; head -3 "$d/out"; fi
}
bad "the type is not compared" 's/theirs \&\& !strcmp(theirs, ours)/theirs != NULL/' > "$W/r1" &
bad "only its first part is compared" 's/!strcmp(theirs, ours)/!strncmp(theirs, ours, 40)/' > "$W/r2" &
wait
bad "the number of arguments is not looked at" 's/ || method_getNumberOfArguments(m) != 4//' > "$W/r3" &
bad "a known record is refused" 's/!strcmp(theirs, ours)/strcmp(theirs, ours)/' > "$W/r4" &
wait
cat "$W"/r?; grep -q '^FAIL' "$W"/r? && rc=1
sed 's/^    if (!MSBDDockRecordKnown(/    if (0 \&\& !MSBDDockRecordKnown(/' "$X" > "$W/off.x"
if cmp -s "$W/off.x" "$X"; then echo "FAIL  the copy without the question is the same"; rc=1
elif asks "$W/off.x"; then echo "FAIL  not caught: the question switched off"; rc=1; else echo "ok    caught: the question switched off"; fi
[ $rc = 0 ] && echo "dockrecord: PASS" || echo "dockrecord: FAIL"
exit $rc
