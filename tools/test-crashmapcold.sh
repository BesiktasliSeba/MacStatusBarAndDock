#!/bin/bash
# test-crashmapcold.sh: the crash map (tools/make-crashmap.py) gives a function's compiler-split cold part ("<function>.cold.<n>": its error path,
# moved out of line; often no line of its own in the line table) its function's target, unless a rule names the part itself (~40 such parts
# fell to MacStatusBarCore's own target, "stock", the whole menu bar, for a crash in a leaf feature's error path). A small arm64 dylib built here
# (clang -Os splits the cold parts as the real build does; dsymutil), run through make-crashmap.py end to end with a rules file of its own
# (CRASHMAP_PY: another copy, e.g. the code before the fix: its checks must fail), then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
PY=${CRASHMAP_PY:-$PWD/make-crashmap.py}
fails=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mkdir -p "$W/src" "$W/obj/arm64" "$W/part"
# feat.c: a feature's function with an error path (split off: _feature_work.cold.1) and one whose cold part a rule names itself (_named_work);
# plain.c: a function no rule names (the image's own target), its error path split off too
cat > "$W/src/feat.c" <<'EOF'
#include <stdio.h>
#include <stdlib.h>
extern void report(const char *, int);
int feature_work(int x) {
    if (__builtin_expect(x < 0, 0)) { char b[64]; snprintf(b, sizeof b, "bad %d", x); report(b, x); fprintf(stderr, "%s\n", b); abort(); }
    return x * 3 + 1;
}
int named_work(int x) {
    if (__builtin_expect(x > 1000, 0)) { char b[64]; snprintf(b, sizeof b, "big %d", x); report(b, x); fprintf(stderr, "%s\n", b); abort(); }
    return x - 2;
}
EOF
cat > "$W/src/plain.c" <<'EOF'
#include <stdio.h>
#include <stdlib.h>
extern void report(const char *, int);
int plain_work(int x) {
    if (__builtin_expect(x == 7, 0)) { char b[64]; snprintf(b, sizeof b, "seven %d", x); report(b, x); fprintf(stderr, "%s\n", b); abort(); }
    return x + 9;
}
EOF
for f in feat plain; do clang -target arm64-apple-macos11 -isysroot "$SDK" -g -Os -c "$W/src/$f.c" -o "$W/$f.o" || { echo "FAIL  $f.c did not build"; exit 1; }; done
clang -target arm64-apple-macos11 -isysroot "$SDK" -dynamiclib -undefined dynamic_lookup "$W/feat.o" "$W/plain.o" -o "$W/part/Fake.dylib" \
  && dsymutil "$W/part/Fake.dylib" -o "$W/obj/arm64/Fake.dylib.dSYM" || { echo "FAIL  the dylib or its symbols did not build"; exit 1; }
cat > "$W/rules.txt" <<'EOF'
target stock part
target feat part
target named part
image Fake stock map
sym Fake ^_named_work\.cold\.\d+$ named
file Fake ^feat\.c$ feat
EOF
xcrun nm "$W/part/Fake.dylib" 2>/dev/null | grep -c '\.cold\.' > "$W/ncold"
check "the build splits the cold parts as the real build does (3: one per function)" "[ \$(cat '$W/ncold') = 3 ]"
CRASHMAP_REPORT="$W/rep.txt" python3 -I "$PY" "$W/rules.txt" "$W/obj" "$W/part" "$W/src" "$W/map.txt" 2> "$W/err.txt" || { cat "$W/err.txt"; echo "FAIL  make-crashmap.py failed"; exit 1; }
at() { awk -v n="$1" '$NF == n {print $4}' "$W/rep.txt"; }   # the target the report gives a symbol
check "a feature's function: its file rule (feat)" "[ \"\$(at _feature_work)\" = feat ]"
check "its cold part, no line of its own: its function's target (feat), not the image's (stock)" "[ \"\$(at _feature_work.cold.1)\" = feat ] && grep -q 'cold part of _feature_work' '$W/rep.txt'"
check "a cold part a rule names itself keeps that rule's target (named), its function the file's (feat)" "[ \"\$(at _named_work.cold.1)\" = named ] && [ \"\$(at _named_work)\" = feat ]"
check "a function no rule names, and its cold part: the image's target (stock)" "[ \"\$(at _plain_work)\" = stock ] && [ \"\$(at _plain_work.cold.1)\" = stock ]"
# the map itself: the cold part's range has its function's target
start=$(awk '$NF == "_feature_work.cold.1" {print $3}' "$W/rep.txt" | sed 's/^0*//')
check "the map's range at the cold part's address says feat" "grep -q \"^R $start feat\$\" '$W/map.txt'"
check "no cold part of a function a rule names falls to the image's target" "! awk '\$NF ~ /\\.cold\\.[0-9]+\$/ && \$4 == \"stock\" && \$NF !~ /^_plain_work/' '$W/rep.txt' | grep -q ."
[ -n "$CRASHMAP_PY" ] && { [ $fails = 0 ] && echo "test-crashmapcold: all pass on $PY" || echo "test-crashmapcold: FAILED on $PY"; exit $fails; }
mutant() {   # $1 name, $2 site, $3 replacement: a copy of make-crashmap.py with one part broken; this test must fail on it
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1, "mutant site not found"; open(sys.argv[2],"w").write(s.replace(sys.argv[3], sys.argv[4]))' \
    make-crashmap.py "$W/m-$1.py" "$2" "$3" || return 1
  ! CRASHMAP_PY="$W/m-$1.py" bash "$0" > "$W/m-$1.txt" 2>&1
}
check "made to fail: cold parts never take their function's target (the code before the fix)" "mutant noinherit '                if tgt is fallback and base is not None:' '                if False:'"
check "made to fail: a cold part's own rule overridden by its function's target" "mutant override '                if tgt is fallback and base is not None:' '                if base is not None:'"
check "made to fail: the cold parts' names not recognised (.cold.<n>)" "mutant pattern \"COLD = re.compile(r'^(.+)\\\\.cold\\\\.\\\\d+\$')\" \"COLD = re.compile(r'^(.+)\\\\.cold\$')\""
# the real rules (Wave 2 review): a module's bridge catch-all (transparent: the caller decides) must not name its bridges' cold parts, so a cold part
# takes its bridge's target as above (_MSBDInput_DMSysTouch.cold.1 was passed over while its bridge is Stock status bar mode's). Probes: an unnamed
# bridge of each module prefix is still passed over, its cold part named by no sym rule (a cold part has no line of its own: only sym rules apply)
rules_check() {   # $1 a rules file; exit 0 when every probe holds
  python3 -I - "$1" <<'PY'
import re, sys
sym = []
for raw in open(sys.argv[1], errors='replace'):
    line = re.split(r'\s+#', raw, 1)[0].strip()
    if not line or line.startswith('#'): continue
    f = line.split()
    if len(f) == 4 and f[0] == 'sym' and f[1] == 'MacStatusBarCore': sym.append((re.compile(f[2]), f[3]))
first = lambda n: next((t for rx, t in sym if rx.search(n)), None)
bad = []
# every module's catch-all (a transparent rule over MSBD<Module>(Core)?_), also of a module added later, carries the lookahead, and its
# prefixes are probed with the known ones
mods = set()
for rx, t in sym:
    m = re.search(r'(MSBD[A-Za-z]+)\((?:\?:)?Core\)\?_', rx.pattern)
    if t == 'transparent' and m:
        mods.add(m.group(1))
        if not rx.pattern.startswith(r'^(?!.*\.cold\.\d+$)'): bad.append('catch-all without the cold-part lookahead: ' + rx.pattern)
for p in sorted({'MSBDMSW_', 'MSBDMSWCore_', 'MSBDDisp_', 'MSBDDispCore_', 'MSBDInput_', 'MSBDInputCore_', 'MSBDCC_', 'MSBDCCCore_', 'MSBDStage_',
                 'MSBDStageCore_', 'MSBDCore'} | {m + '_' for m in mods} | {m + 'Core_' for m in mods}):
    probe = '_' + p + 'Zz98Probe'
    if first(probe) != 'transparent': bad.append('%s: %s, not passed over' % (probe, first(probe)))
    if first(probe + '.cold.1') is not None: bad.append('%s.cold.1 named by a rule (%s)' % (probe, first(probe + '.cold.1')))
if first('_MSBDInput_DMSysTouch') != 'stock' or first('_MSBDInput_DMSysTouch.cold.1') is not None:
    bad.append('_MSBDInput_DMSysTouch %s, its cold part %s' % (first('_MSBDInput_DMSysTouch'), first('_MSBDInput_DMSysTouch.cold.1')))
print('\n'.join(bad))
sys.exit(1 if bad else 0)
PY
}
RULES=${CRASHMAP_RULES:-$PWD/crashmap-rules.txt}
check "the real rules: no module's bridge catch-all names a cold part; unnamed bridges still passed over ($(basename "$RULES"))" "rules_check '$RULES'"
sed 's/^\(sym MacStatusBarCore \^\)(?!\.\*\\\.cold\\\.\\d+\$)/\1/' "$RULES" > "$W/rules-noanchor.txt"
check "made to fail: the catch-alls without their cold-part lookahead (the rules before the fix)" "! cmp -s '$RULES' '$W/rules-noanchor.txt' && ! rules_check '$W/rules-noanchor.txt' >/dev/null"
[ $fails = 0 ] && echo "test-crashmapcold: all checks pass" || { echo "test-crashmapcold: FAILED"; exit 1; }
