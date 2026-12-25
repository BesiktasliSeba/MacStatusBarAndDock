#!/bin/bash
# FEATURE: finder-native
# test-dlpace.sh: how often a running download makes us write and evaluate (1.9.5.2): Safari's and Files' reporters (appbridge/DownloadBridge.m, whole)
# and SpringBoard's watch on a download file (dock/DownloadProgress.h). Real time, about 15 s; the made-to-fail copies run beside it.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dlpace.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
run() {   # $1 name, $2 the bridge, $3 the Dock's header
  mkdir -p "$W/$1.d"; sed 's|#include "../common/|#include "'"$PWD"'/../common/|' "$2" > "$W/$1.bridge.m"
  awk '/^static void DMDLAttachFileVnodeIfRoom\(DMDownloadVnodeFile \*vf\) \{/,/^}/' "$3" > "$W/$1.vnode.h"
  if clang -fobjc-arc -framework Foundation -Wno-unused-function -DBRIDGE="\"$W/$1.bridge.m\"" -DVNODE="\"$W/$1.vnode.h\"" -o "$W/$1" test-dlpace.m 2> "$W/$1.txt"; then
    "$W/$1" "$W/$1.d" > "$W/$1.log" 2>&1; echo $? > "$W/$1.rc"
  else head -8 "$W/$1.txt" > "$W/$1.log"; echo 3 > "$W/$1.rc"; fi
}
B=../appbridge/DownloadBridge.m; H=../dock/DownloadProgress.h
sed 's/^static const double kMABDLProgressEvery = 0.25;/static const double kMABDLProgressEvery = 0.12;/' "$B" > "$W/pace.src"
sed 's/ \&\& !roundPlanned) {/) {/' "$B" > "$W/rounds.src"
sed 's/^static void MABDLSafariFlushNow(void) {$/static void MABDLSafariFlushNow(void) { gSafariFlushScheduled = NO;/' "$B" > "$W/twice.src"
sed 's/^    if (!\[items isEqualToArray:written\] || now - writtenAt >= 5.0) {/    {/' "$B" > "$W/files.src"
sed 's/DISPATCH_VNODE_RENAME | DISPATCH_VNODE_DELETE,$/DISPATCH_VNODE_WRITE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_DELETE,/' "$H" > "$W/watch.src"
for c in pace rounds twice files; do cmp -s "$B" "$W/$c.src" && { echo "FAIL  the made-to-fail copy is unchanged: $c"; fails=1; }; done
cmp -s "$H" "$W/watch.src" && { echo "FAIL  the made-to-fail copy is unchanged: watch"; fails=1; }
run new "$B" "$H" & run pace "$W/pace.src" "$H" & run rounds "$W/rounds.src" "$H" & run twice "$W/twice.src" "$H" & run files "$W/files.src" "$H" & run watch "$B" "$W/watch.src" &
wait
cat "$W/new.log"; [ "$(cat "$W/new.rc")" = 0 ] || fails=1
for c in pace rounds twice files watch; do
  if [ "$(cat "$W/$c.rc")" = 1 ]; then echo "PASS  caught: $c ($(grep '^FAIL' "$W/$c.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught: $c (rc $(cat "$W/$c.rc"))"; fails=1; fi
done
[ $fails = 0 ] && echo "test-dlpace: all pass" || echo "test-dlpace: FAILED"
exit $fails
