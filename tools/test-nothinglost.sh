#!/bin/bash
# test-nothinglost.sh: the release check's question whether Finder's file work went through its random test (tools/finder-nothing-lost.sh, 1.9.5.3), on a small
# tree of stand-ins; then made-to-fail copies of it. The long test itself is played by a script that says what the row needs.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0
tree() {   # <dir> <the script>
  mkdir -p "$1/statusbar" "$1/common" "$1/tools"; local f
  for f in statusbar/MSBDNativeWindowFinder.m statusbar/MSBDNativeWindowFinder.h statusbar/FinderEdit.h statusbar/ArchiveChannel.h statusbar/MacFolder.h common/HandInto.h common/LinkAt.h \
    common/DownloadPlace.h common/FinderNames.h common/FinderFolders.h common/DesktopVolumes.h common/DriveEject.h tools/test-finderrandom.m; do echo "$f" > "$1/$f"; done
  cp "$2" "$1/tools/finder-nothing-lost.sh"; printf '%s\n' '#!/bin/bash' 'cat "$PLAY"' '[ -z "$TOUCH" ] || echo x >> "$TOUCH"' > "$1/tools/test-finderrandom.sh"
}
rows() {   # <dir>; Q: quiet. Exit 1 with any row red
  local d=$1 r=0; export MSBD_NOTHING_LOST_RECORD="$d/record" PLAY="$d/play" TOUCH=
  row() { if eval "$2" > "$d/out" 2>&1; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || { echo "FAIL  $1"; sed 's/^/      /' "$d/out" | head -4; }; r=1; fi; }
  local T="bash $d/tools/finder-nothing-lost.sh" green='PASS  every file of 500 trees is where it was, where it went or in the Trash, whole and with its tags'
  row "nothing on record: no release" "! $T check"
  printf '%s\n' "$green" 'ALL PASS' > "$PLAY"; row "a green run is put on record" "$T run"; row "... and the release may go" "$T check"
  echo changed >> "$d/statusbar/FinderEdit.h"; row "one line of Finder's changed: no release before the next run" "! $T check"
  printf '%s\n' "$green" 'FAIL  altered copy half-a-copy-stays: not caught' 'ALL PASS' > "$PLAY"; row "an altered copy that is not caught: nothing on record" "! $T run && ! $T check"
  printf '%s\n' "${green/PASS/FAIL}" 'ALL PASS' > "$PLAY"; row "a red run: nothing on record" "! $T run && ! $T check"
  printf '%s\n' "$green" > "$PLAY"; row "a run that did not come to its end: nothing on record" "! $T run && ! $T check"
  printf '%s\n' "${green/500/120}" 'ALL PASS' > "$PLAY"; row "too few trees do not count" "$T run && ! $T check"
  printf '%s\n' "$green" 'ALL PASS' > "$PLAY"; TOUCH="$d/statusbar/FinderEdit.h"; row "the code changed during the run: nothing on record" "! $T run && ! $T check"; TOUCH=
  { echo "SUM 1234"; cat "$PLAY"; } > "$d/log"; row "a log of another tree is refused" "! $T record $d/log && ! $T check"
  { echo "SUM $($T sum)"; cat "$PLAY"; } > "$d/log"; row "a log of this tree, made elsewhere, is taken" "$T record $d/log && $T check"
  rm "$d/common/LinkAt.h"; row "a file of Finder's is not there: no release" "! $T check"
  return $r
}
tree "$W/real" "$PWD/finder-nothing-lost.sh"; Q= rows "$W/real" || bad=1
grep -q 'tools/finder-nothing-lost.sh" check' verify-release.sh && echo "PASS  verify-release.sh asks for it" || { echo "FAIL  verify-release.sh does not ask for it"; bad=1; }
n=0
mtf() { n=$((n + 1)); perl -0pe "$2" finder-nothing-lost.sh > "$W/m$n.sh"; cmp -s "$W/m$n.sh" finder-nothing-lost.sh && { echo "FAIL  altered copy ($1): nothing changed"; bad=1; return; }
  tree "$W/m$n" "$W/m$n.sh"; if Q=1 rows "$W/m$n" > /dev/null; then echo "FAIL  altered copy ($1): not caught"; bad=1; else echo "PASS  altered copy caught: $1"; fi; }
mtf "any state on record is enough" 's/\$1 == s && \$2 > n/\$2 > n/'
mtf "a few trees are enough" 's/NEED=500/NEED=100/'
mtf "a red altered copy does not count" 's/ && ! grep -q .\^FAIL. "\$1"//'
mtf "a run cut off counts" 's/ && grep -q .\^ALL PASS\$. "\$1"//'
mtf "whose tree it was is not asked" 's/    ?grep -q "\^SUM [^\n]*\n//; s/  grep -q "\^SUM [^\n]*\n//'
mtf "a change during the run is not seen" 's/    \[ "\$\(sum\)" = "\$S" \][^\n]*\n//'
[ $bad = 0 ] && echo "test-nothinglost: all pass" || echo "test-nothinglost: FAILED"
exit $bad
