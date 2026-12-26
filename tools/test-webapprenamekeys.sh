#!/bin/bash
# FEATURE: webapps
# test-webapprenamekeys.sh -- a web app renamed from the Dock while an app is in front: a hardware keyboard types into the dialog (656).
# TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDWebAppHome.m; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() {   # $1 the file, $2 dir
  mkdir -p "$2"; awk '/^static UIWindow \*gWHWindow;$/{f=1} f{print} /^static UIWindow \*WHShow\(/{g=1} g && /^}/{exit}' "$1" > "$2/wk-real.inc"; grep -q '^static UIWindow \*WHShow(' "$2/wk-real.inc" || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -I"$2" -o "$2/t" test-webapprenamekeys.m
}
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() {   # $1 name, $2 sed
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; sed -E "$2" "$S" > "$d/c.m"; cmp -s "$d/c.m" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.m" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-webapprenamekeys: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi
  }
  mtf "no lock, as up to 1.9.5.2" 's/^        gWHLock = MSBDFocusLockIn\(.*$//'
  mtf "a button keeps the keys" 's/gWHGone = nil; WHKeysBack\(\); \}$/gWHGone = nil; }/'
  mtf "the iPad's lock keeps the keys" 's/^        gWHWindow = nil; gWHGone = nil; WHKeysBack\(\);$/        gWHWindow = nil; gWHGone = nil;/'
fi
[ $fails = 0 ] && echo "test-webapprenamekeys: all pass" || { echo "test-webapprenamekeys: FAILED"; exit 1; }
