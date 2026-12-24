#!/bin/bash
# test-latescenefull.sh -- an app whose window went away before its scene came (1.9.5; Aerial 5 on iPadOS 15): the frame the engine still sends for that
# window must not reach the app, which would lay itself out 668 points wide and stay so when it is opened full screen, black beside it. Runs the
# shipped code (the full screen given back, the guard and the last step of the scene hook), cut out of its sources, on a clock of its own.
# SRC=<folder with statusbar/>: another copy of the sources (the one before the repair: it must fail).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
SRC=${SRC:-..}
cut_and_build() {   # $1: folder with statusbar/, $2: folder
  mkdir -p "$2"
  python3 -I - "$1" "$2/cut.h" <<'PY'
import re, sys
root, out = sys.argv[1:3]
def text(f): return open(f"{root}/statusbar/{f}", encoding="utf-8").read().split("\n")
def fn(lines, name):
    for i, l in enumerate(lines):
        if re.match(r"[A-Za-z_].*\b%s\(" % name, l) and "{" in l:
            for j in range(i + 1, len(lines)):
                if lines[j].startswith("}"): return lines[i:j + 1]
    sys.exit("test-latescenefull: %s not found" % name)
le, co, st = text("MSBDLegacyEngines.x"), text("MSBDWindowCore.x"), text("MSBDWindowState.x")
o = ["#define MSBD_INTERNAL static __attribute__((unused))", "#define MSBD_WINDOW_CORE_SHARED static"]
o += fn(st, "DMSceneFrameIsCanvas") + fn(st, "DMWindowFrameTurns") + fn(st, "DMWindowFrameForApp") + fn(st, "DMWindowSettingsForApp") + fn(le, "DMResetSceneFrameForBundle")
# the guard's part of the two-argument scene hook, from its first line to its closing brace
a = [i for i, l in enumerate(co) if l.startswith("    if (gFullFrameGuardBundle.length && CACurrentMediaTime() < gFullFrameGuardUntil && ")]
if len(a) != 1: sys.exit("test-latescenefull: the guard is not once in the scene hook")
b = next(j for j in range(a[0] + 1, len(co)) if co[j] == "    }")
o += ["static id hook_guard(id self, id settings) {"] + co[a[0]:b + 1] + ["    return settings;", "}"]
# (an Intel Mac hands a rectangle back another way than an iPad)
open(out, "w", encoding="utf-8").write("\n".join(o).replace("((CGRect (*)(id, SEL))objc_msgSend)", "((CGRect (*)(id, SEL))MSG_RECT)") + "\n")
PY
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-nullability-completeness -I"$2" -I"$1/statusbar" -framework Foundation -framework CoreGraphics \
    -framework QuartzCore -o "$2/t" test-latescenefull.m
}
cut_and_build "$SRC" "$W/now"
"$W/now/t"

# Where it stands: the guard before the last step in the two-argument hook, the last step in the other one; a window opened again takes the guard back.
CO=$SRC/statusbar/MSBDWindowCore.x; LE=$SRC/statusbar/MSBDLegacyEngines.x
[ "$(grep -c 'settings = DMWindowSettingsForApp(self, settings);' "$CO")" = 1 ] || { echo "FAIL  site: the scene hook's last step"; exit 1; }
awk '/^static void DMAerial5AdoptNewStage\(.*\{$/ {p=1} p && /gFullFrameGuardBundle isEqualToString:bundle\]\) gFullFrameGuardBundle = nil;/ {ok=1} p && /^}$/ {exit} END {exit !ok}' "$LE" || { echo "FAIL  site: a new window does not end the guard"; exit 1; }
echo "PASS  site checks: the guard, the last step, a new window ends the guard"

# Made-to-fail copies: each must be caught
[ "$SRC" = .. ] || exit 0
bad() {   # $1: name, $2: sed expression on MSBDLegacyEngines.x
  mkdir -p "$W/bad/statusbar"; cp ../statusbar/MSBDWindowCore.x ../statusbar/MSBDWindowState.x ../statusbar/DisplayTurn.h "$W/bad/statusbar/"
  sed "$2" ../statusbar/MSBDLegacyEngines.x > "$W/bad/statusbar/MSBDLegacyEngines.x"
  ! cmp -s ../statusbar/MSBDLegacyEngines.x "$W/bad/statusbar/MSBDLegacyEngines.x" || { echo "FAIL  the copy '$1' is the same as the code: its line changed"; exit 1; }
  cut_and_build "$W/bad" "$W/badb"
  if "$W/badb/t" > "$W/bad.log" 2>&1; then echo "FAIL  not caught: $1"; exit 1; fi
  echo "PASS  caught: $1"
}
L='gAerialFlavor == 5 \&\& comes \&\& !taken \&\& !DMTestFlag("\/tmp\/msb-nofullowed")'
bad "nothing kept for the scene to come"        "s/^        if ($L)/        if (0)/"
bad "for another engine too"                    "s/^        if ($L)/        if (comes \&\& !taken)/"
bad "kept without an end"                       "/^        if (gAerialFlavor == 5 && comes/s/+ 3\\.0/+ 3000.0/"
bad "kept for an app that was quit"             's/^        BOOL comes = .*/        BOOL comes = YES;/'
bad "kept while its quit is under way"          's/ \&\& !MSBDWin_DMAppIsEnding(bundleID);$/;/'
bad "taken from another app that needs it"      's/^        BOOL taken = .*/        BOOL taken = NO;/'
echo "ALL PASS"
