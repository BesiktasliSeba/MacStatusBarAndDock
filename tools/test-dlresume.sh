#!/bin/bash
# test-dlresume.sh -- a Safari download is in the Dock's Downloads again after Resume (649). TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=$(cd "${TREE:-..}" && pwd)/appbridge/DownloadBridge.m; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0; export TMPDIR="$W"
build() { mkdir -p "$2/appbridge"; ln -s "$(cd ../common && pwd)" "$2/common"; cp "$1" "$2/appbridge/DownloadBridge.m"; clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DMABDL_LIFE=0.5 -DDLB="\"$2/appbridge/DownloadBridge.m\"" -framework Foundation -o "$2/t" test-dlresume.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  sed 's/^ *if (\[note\.name isEqualToString:@"_SFDownloadDidStartNotification"\] && note\.object) \[gSafariSilentIDs .*$//' "$S" > "$W/c.m"
  if cmp -s "$W/c.m" "$S"; then echo "FAIL  mtf: the copy did not change"; fails=1; elif ! build "$W/c.m" "$W/m" > "$W/b.txt" 2>&1; then echo "FAIL  mtf: did not build"; head -3 "$W/b.txt"; fails=1
  elif "$W/m/t" > "$W/o.txt"; then echo "FAIL  mtf once silent, always silent, as up to 1.9.5.2: not caught"; fails=1; else echo "PASS  mtf once silent, always silent, as up to 1.9.5.2: caught"; fi
  n=0; mtf() { n=$((n+1)); perl -0pe "$2" "$S" > "$W/d$n.m"; if cmp -s "$W/d$n.m" "$S"; then echo "FAIL  mtf $1: the copy did not change"; fails=1; elif ! build "$W/d$n.m" "$W/n$n" > "$W/b.txt" 2>&1; then echo "FAIL  mtf $1: did not build"; head -3 "$W/b.txt"; fails=1
    elif "$W/n$n/t" > "$W/o.txt"; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi; }
  mtf "no sign of life (700)" 's/if \(running && !lifePlanned\)/if (0)/'
  mtf "every write plans its own sign" 's/running && !lifePlanned/running/'
fi
[ $fails = 0 ] && echo "test-dlresume: all pass" || { echo "test-dlresume: FAILED"; exit 1; }
