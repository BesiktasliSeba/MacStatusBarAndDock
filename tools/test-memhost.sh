#!/bin/bash
# FEATURE: system-utils
# test-memhost.sh: the memory list asks iPadOS once per helper process for its app, not again at every sweep on an iPad with more than 128 of them
# (statusbar/MSBDSystemUtilities.m, 1.9.5.2). The functions are cut out of the source and played; made-to-fail copies must fail.
cd "$(dirname "$0")" || exit 1
S=../statusbar/MSBDSystemUtilities.m
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-memhost.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
play() {   # $1 the source, $2 the program
  awk '/^static NSMutableDictionary<NSNumber \*, NSNumber \*> \*gMemHostByPid/{on=1} on{print} /^static void DMMemHostForgetGone\(/{last=1} last&&/^}/{exit}' "$1" | sed 's/"RBSProcess/"TRBSProcess/g' > "$2.inc"   # (the Mac has classes of these names)
  clang -fobjc-arc -framework Foundation -DHOST_INC="\"$2.inc\"" -o "$2" test-memhost.m 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
play "$S" "$W/new" || fails=1
caught() {
  sed "$2" "$S" > "$W/m.src"; cmp -s "$S" "$W/m.src" && { echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; }
  local rc=0; play "$W/m.src" "$W/m" > "$W/m.log" || rc=$?
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "everything forgotten at 128" 's/^    if (cached || cache.count < 1024) cache/    if (cache.count >= 128) [cache removeAllObjects]; cache/'
caught "no host kept from the first question on" 's/@(hostPid || cached ? hostPid : -1);/@(hostPid);/'
caught "nothing forgotten" 's/^    for (NSNumber \*pid in gMemHostByPid.allKeys) if .*$/    ;/'
if awk '/^static void DMMemMonTriggerSample\(BOOL forceWriteSnapshot\) \{/,/^}/' "$S" | awk '/e.hostPid = DMMemHostPidForHelper\(p.pid\);/{a=NR} /\[askedPids addObject:@\(p.pid\)\];/{b=NR} /DMMemHostForgetGone\(askedPids\);/{c=NR} END{exit !(a && b == a + 1 && c > b)}'; then
  echo "PASS  the sweep names each helper it asked about, and forgets the others after it"; else echo "FAIL  the sweep does not forget"; fails=1; fi
[ $fails = 0 ] && echo "test-memhost: all pass" || echo "test-memhost: FAILED"
exit $fails
