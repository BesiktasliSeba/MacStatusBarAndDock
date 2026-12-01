#!/bin/bash
# test-dlwatchoff.sh -- Show Downloads in Dock switched off during a download closes every file watch (found by the review before the device pass), with the real code of
# dock/DownloadProgress.h (DL_PROGRESS_H: another copy, e.g. the code before the fix) on the Mac: see test-dlwatchoff.m. -O2, then ASan +
# UBSan; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
P0=${DL_PROGRESS_H:-../dock/DownloadProgress.h}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
fn() { awk -v h="$2" '!f && index($0, h) == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$1"; }
build() {   # $1 DownloadProgress.h, $2 dir, $3... flags; 0 when built
  local P=$1 d=$2; shift 2
  mkdir -p "$d"
  awk '/^@interface DMDownloadVnodeFile : NSObject/{f=1} f{print} f&&/^@end/{f=0}  /^@implementation DMDownloadVnodeFile$/{g=1} g{print} g&&/^@end/{g=0}' "$P" > "$d/dl-class.inc"
  { fn "$P" 'static dispatch_queue_t DMDLEngineQueue(void) {'; fn "$P" 'static void DMDLAttachFileVnodeIfRoom(DMDownloadVnodeFile *vf) {'; } > "$d/dl-funcs.inc"
  fn "$P" 'static void DMDLQueueEvaluate(NSString *reason) {' | awk '!f && $0 == "    if (!gDLWatchWanted) {" { f = 1 } f { print } f && $0 == "    }" { exit }' > "$d/dl-off.inc"
  [ "$(grep -c 'DMDownloadVnodeFile' "$d/dl-class.inc")" -ge 2 ] && grep -q 'O_EVTONLY' "$d/dl-funcs.inc" && grep -q 'return;' "$d/dl-off.inc" \
    || { echo "FAIL  $P: the parts to cut out were not found"; return 1; }
  xcrun clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -I"$d" "$@" -framework Foundation -o "$d/t" test-dlwatchoff.m 2> "$d/build.err" || { cat "$d/build.err"; return 1; }
}
echo "== the real switched-off branch with real file watches (-O2)"
mkdir -p "$W/run-o2" "$W/run-asan"
if build "$P0" "$W/o2" -O2; then "$W/o2/t" "$W/run-o2" || fails=1; else echo "FAIL  build"; fails=1; fi
echo "== the same under ASan + UBSan"
if build "$P0" "$W/asan" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer; then
  ASAN_OPTIONS=detect_leaks=0 "$W/asan/t" "$W/run-asan" > "$W/asan.out" 2>&1 && echo "PASS  ASan + UBSan: $(tail -1 "$W/asan.out")" || { tail -20 "$W/asan.out"; echo "FAIL  ASan + UBSan"; fails=1; }
else echo "FAIL  ASan build"; fails=1; fi
echo "== the source"
# (an explicit cancel, as every other removal from gDLVnodeActive does: dropping the last reference of a running source ends it on this Mac's
#  libdispatch too, so a copy without the cancel would pass the run above)
if fn "$P0" 'static void DMDLQueueEvaluate(NSString *reason) {' | awk '!f && $0 == "    if (!gDLWatchWanted) {" { f = 1 } f { print } f && $0 == "    }" { exit }' \
   | grep -qF 'for (DMDownloadVnodeFile *vf in gDLVnodeActive.allValues) if (vf.fileSource) { dispatch_source_cancel(vf.fileSource); vf.fileSource = nil; }'; then
  echo "PASS  the switched-off branch cancels each file watch's source before it empties the table"
else echo "FAIL  the switched-off branch cancels each file watch's source before it empties the table"; fails=1; fi
echo "== made-to-fail copies"
mtf() {
  local d="$W/mtf-$1"; mkdir -p "$d/run"
  perl -0pe "$2" "$P0" > "$d/DownloadProgress.h"
  if cmp -s "$P0" "$d/DownloadProgress.h"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  if build "$d/DownloadProgress.h" "$d/b" -O2 >/dev/null 2>&1 && "$d/b/t" "$d/run" >/dev/null 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi
}
mtf "off-branch-as-before" 's/        for \(DMDownloadVnodeFile \*vf in gDLVnodeActive\.allValues\) if \(vf\.fileSource\) \{ dispatch_source_cancel\(vf\.fileSource\); vf\.fileSource = nil; \}\n        \[gDLVnodeActive removeAllObjects\];\n//'
mtf "table-kept" 's/        \[gDLVnodeActive removeAllObjects\];\n//'
[ $fails = 0 ] && echo "test-dlwatchoff: all checks pass" || { echo "test-dlwatchoff: FAILED"; exit 1; }
