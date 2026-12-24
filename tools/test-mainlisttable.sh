#!/bin/bash
# Mac test of safe main-list row insert/remove and table-section sync (common/MainListRows.h, MacSettings.x,
# StatusBarSettingsRow.x, DockSettingsRow.x): fails before the fix, passes with -O2 and ASan+UBSan, plus wiring and
# strict exit-1 made-to-fail mutation checks.
set -euo pipefail
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-mainlisttable.XXXXXX")
trap 'rm -rf "$W"' EXIT

H=../common/MainListRows.h
M=../macsettings/MacSettings.x
S=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x
D=../dock/dockmagnificationsettings/DockSettingsRow.x
fails=0

build_and_run() {
    local label="$1" hdr="$2" out="$3" flags="$4"
    if ! xcrun clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function $flags \
        -DMAINLIST_HEADER="\"$hdr\"" -framework Foundation test-mainlisttable.m -o "$out" 2>"$W/cc.err"; then
        echo "FAIL  $label (compile error)"
        cat "$W/cc.err"
        return 99
    fi
    ASAN_OPTIONS=detect_leaks=0 "$out"
}

echo "== runtime checks (-O2)"
if ! build_and_run "runtime (-O2)" "$H" "$W/t_o2" "-O2"; then fails=1; fi
echo "== runtime checks (ASan+UBSan)"
if ! build_and_run "runtime (ASan+UBSan)" "$H" "$W/t_san" "-O1 -fsanitize=address,undefined"; then fails=1; fi

echo "== wiring checks"
check() {
    if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi
}
check "MainListRows.h defines MSBDMLGroupCount, MSBDMLCanInsertAnimated, MSBDMLInsertRow, MSBDMLRemoveRow, MSBDMLInsertBatchIfDrifted" \
    "grep -q 'MSBDMLGroupCount(' $H && grep -q 'MSBDMLCanInsertAnimated(' $H && grep -q 'MSBDMLInsertRow(' $H && grep -q 'MSBDMLRemoveRow(' $H && grep -q 'MSBDMLInsertBatchIfDrifted(' $H"
check "MainListRows.h never calls prepareSpecifiersMetadata (preserves off-main Apple Account safety)" \
    "! grep -q 'NSSelectorFromString(@\"prepareSpecifiersMetadata\")\|prepareSpecifiersMetadata\]' $H"
check "StatusBarSettingsRow.x routes main-list inserts and removals through MSBDMLInsertRow / MSBDMLRemoveRow" \
    "grep -q 'MSBDMLInsertRow(list, row, anchor, @\"MAC_SETTINGS_ACCESSIBILITY_GROUP\")' $S && grep -q 'MSBDMLInsertRow(list, MakeWebAppsRow(detail), at, nil)' $S && grep -q 'MSBDMLRemoveRow(list, sp)' $S"
check "DockSettingsRow.x routes main-list insert and PreferenceLoader removal through MSBDMLInsertRow / MSBDMLRemoveRow" \
    "grep -q 'MSBDMLInsertRow(list, row, anchor, @\"MAC_SETTINGS_ACCESSIBILITY_GROUP\")' $D && grep -q 'MSBDMLRemoveRow(list, sp)' $D"
check "MacSettings.x guards empty WithoutFollowUps inserts, syncs stale _groups in -specifiers, and guards drifted table inserts" \
    "grep -q 'if (specs.count && !kept.count) return;' $M && grep -q 'MSBDMLSyncIfGroupsStale(self, specs);' $M && grep -q 'MSBDMLInsertBatchIfDrifted(self, kept, at)' $M"

check "MacSettings.x tells MainListRows.h of both ends of Settings' own group of updates, before Apple's method, and only for the main list's table" \
    "tr -d '\\n' < $M | grep -q 'MSBDMLTableObject(list) == self) MSBDMLUpdatesBegin(list, self);    %orig;' && tr -d '\\n' < $M | grep -q 'MSBDMLUpdatesEnd(self);    %orig;' && grep -q 'if (objc_getClass(\"PSUIPrefsListController\")) { %init(MainListUpdates); }' $M"

echo "== strict exit-1 made-to-fail checks"
mtf_hdr() {
    local name="$1" old="$2" new="$3"
    cp "$H" "$W/m.h"
    python3 -I - "$W/m.h" "$old" "$new" << 'PYEOF'
import sys
p, o, n = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p).read()
assert o in s, f"missing mutation target: {o!r}"
open(p, "w").write(s.replace(o, n, 1))
PYEOF
    if ! xcrun clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-function \
        -DMAINLIST_HEADER="\"$W/m.h\"" -framework Foundation test-mainlisttable.m -o "$W/mtf_bin" 2>"$W/mtf.err"; then
        echo "FAIL  mtf ($name): mutant failed to compile (rc 99)"
        cat "$W/mtf.err"
        fails=1
        return
    fi
    set +e
    "$W/mtf_bin" > "$W/mtf.out" 2>&1
    local rc=$?
    set -e
    if [ "$rc" -eq 1 ] && grep -q '^FAIL ' "$W/mtf.out"; then
        echo "PASS  mtf ($name): caught (rc=1, $(grep -c '^FAIL ' "$W/mtf.out") failure(s))"
    else
        echo "FAIL  mtf ($name): expected rc=1 with FAIL line, got rc=$rc"
        cat "$W/mtf.out"
        fails=1
    fi
}

mtf_hdr "allow animated insert when table has no window" \
    "if (!tableInWindow) return NO;" "if (!tableInWindow && 0) return NO;"
mtf_hdr "allow animated insert when table sections drift" \
    "if (tableSections != groups) return NO;" "if (tableSections != groups && 0) return NO;"
mtf_hdr "allow animated insert when _groups is stale" \
    "if (cachedGroups != groups) return NO;" "if (cachedGroups != groups && 0) return NO;"
mtf_hdr "allow animated insert at index 0 before leading group" \
    "if (index <= 0 || index > (NSInteger)cellTypes.count) return NO;" "if (index < 0 || index > (NSInteger)cellTypes.count) return NO;"
mtf_hdr "skip Accessibility group adjustment on direct splice" \
    "if (accessibilityGroupID && MSBDMLGoesBeforeAccessibilityGroup(MSBDMLIdentifiers(list, @[row])))" "if (0 && accessibilityGroupID && MSBDMLGoesBeforeAccessibilityGroup(MSBDMLIdentifiers(list, @[row])))"
mtf_hdr "put rows in ourselves inside Settings' own group of updates" \
    "|| MSBDMLInSettingsUpdate(list)) return NO;" "|| (0 && MSBDMLInSettingsUpdate(list))) return NO;"
mtf_hdr "leave a list that was out of step before the group to Settings" \
    "off ? @YES : nil" "off && 0 ? @YES : nil"
mtf_hdr "lose the outer of two groups at the inner one's end" \
    "open > 1 ? @(open - 1) : nil" "open > 1 && 0 ? @(open - 1) : nil"
mtf_hdr "allow removing leading group cell at index 0" \
    "if (idx == NSNotFound || idx == 0) return NO;" "if (idx == NSNotFound) return NO;"

[ "$fails" -eq 0 ] && echo "test-mainlisttable: all checks pass" || { echo "test-mainlisttable: FAILED"; exit 1; }
