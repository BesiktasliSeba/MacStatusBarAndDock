#!/bin/bash
# test-downloadprogress.sh -- Mac test suite: download progress on the Dock's Downloads stack (1.8.9.3).
# Runs:
#   1. Pure-C11 unit & state-sequence tests (-O2 -Wall -Wextra -Werror -Wpedantic)
#   2. AddressSanitizer + UndefinedBehaviorSanitizer run
#   3. Live macOS filesystem + DISPATCH_SOURCE_TYPE_VNODE + copyfile(3) cancel & settle integration test (when test-downloadprogress-live.m is present)
#   4. Source wiring & crashmap checks (once Dock/Finder/AppBridge integration is present)
#   5. Made-to-fail (mtf) mutation checks on common/DownloadProgressRule.h
set -e
cd "$(dirname "$0")"
H="../common/DownloadProgressRule.h"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

echo "== 1. Pure-C11 rules (-O2 -Wall -Wextra -Werror -Wpedantic)"
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -o "$W/tdp" test-downloadprogress.c
"$W/tdp" || fails=1

echo "== 2. AddressSanitizer + UndefinedBehaviorSanitizer"
xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -o "$W/tdp-asan" test-downloadprogress.c
ASAN_OPTIONS=detect_leaks=0 "$W/tdp-asan" >/dev/null || { echo "FAIL  ASan + UBSan run"; fails=1; }
echo "PASS  ASan + UBSan clean"

if [ -f "test-downloadprogress-live.m" ]; then
  echo "== 3. Live vnode + copyfile(3) cancel & settle integration (Mac)"
  xcrun clang -fobjc-arc -O2 -Wall -Wextra -Werror -framework Foundation -o "$W/tdp-live" test-downloadprogress-live.m
  "$W/tdp-live" "$W/live-dir" || fails=1
fi

if [ -f "../dock/DownloadProgress.h" ] && [ -f "../appbridge/DownloadBridge.m" ]; then
  echo "== 4. Wiring, coexistence, zero-at-rest & crashmap checks"
  D="../dock/Downloads.m"
  P="../dock/DownloadProgress.h"
  X="../dock/Dock.x"
  F="../statusbar/MSBDNativeWindowFinder.m"
  B="../appbridge/DownloadBridge.m"
  M="../appbridge/Makefile"
  R="crashmap-rules.txt"

  check "DEFAULT ON, NO toggle added to Settings > Dock Root.plist" \
    "! grep -qi 'downloadProgress' ../dock/dockmagnificationprefs/Resources/Root.plist"
  check "Dock.x syncs Show Downloads in Dock with the download progress watcher outside %ctor (!gDMInCtor)" \
    "grep -qF 'if (!gDMInCtor) DMDownloadsSyncWatch(gShowDownloads && gTweakOn);' '$X'"
  check "DownloadProgress.h watches folders with O_EVTONLY DISPATCH_SOURCE_TYPE_VNODE and closes fd only in cancel handler" \
    "grep -q 'O_EVTONLY' '$P' && grep -q 'DISPATCH_SOURCE_TYPE_VNODE' '$P' && grep -q 'dispatch_source_set_cancel_handler' '$P'"
  check "DownloadProgress.h cancels active sampler timer and removes NSProgress subscribers when idle (zero at rest)" \
    "grep -q 'dispatch_source_cancel(gDLSampleTimer); gDLSampleTimer = nil;' '$P' && grep -q 'removeSubscriber:' '$P'"
  check "Icon progress bar uses CALayer sublayers (safe with EditProxy.m EPQuiet & SnowBoard/Atria) and bounces DMDownloadsIconView.layer additively" \
    "grep -q 'animationWithKeyPath:@\"position.y\"' '$P' && grep -q 'additive = YES' '$P' && grep -q 'DMEditProxiesOn' '$D'"
  check "Downloads.m active rows support cancel button + VoiceOver Cancel Download action and block opening incomplete files" \
    "grep -q 'Cancel Download' '$D' && grep -q 'if (d.active)' '$D'"
  check "Finder.h reports copy/move-across-volumes progress via clonefile + 256 KB cancellable stream with COPYFILE_METADATA and NSUserCancelledError" \
    "grep -q 'DMFinderTransferTracked' '$F' && grep -q 'COPYFILE_METADATA' '$F' && grep -q 'NSUserCancelledError' '$F'"
  check "AppBridge Makefile builds DownloadBridge.m for Safari (_SFDownload) and Files (FPProgressManager) with atomic plist writes" \
    "grep -q 'DownloadBridge.m' '$M' && grep -q '_SFDownload' '$B' && grep -q 'downloadDidFinish:' '$B' && grep -q 'removeDataAndPlaceholderFromDisk' '$B' && grep -q 'FPProgressManager' '$B' && grep -q 'NSDataWritingAtomic' '$B'"
  check "DownloadProgress.h strips partial suffixes on NSProgress rows, deduplicates completion stems, and cleans 0-byte cancelled Safari placeholders" \
    "grep -q 'MSBDDLMayUnlinkCancelledPlaceholder' '$P' && grep -q 'alreadyBounced' '$P' && grep -q 'MSBDDLClassifyFilename(rawName.UTF8String' '$P'"
  check "crashmap-rules.txt maps DownloadProgress.h/DownloadBridge.m to showDownloads and Finder's rule to finder" \
    "grep -qF 'DownloadProgress' '$R' && grep -qF 'DownloadBridge' '$R'"
  check "No raw UTF-8 em dashes in the download progress files" \
    "! grep -q \$'\\xe2\\x80\\x94' '$H' '$P' '$B' test-downloadprogress.c"
fi

echo "== 5. Made-to-fail (mtf) mutation checks"
mtf() {
  local name="$1" expr="$2"
  local d="$W/mtf-$name"
  mkdir -p "$d/common" "$d/tools"
  perl -0pe "$expr" "$H" > "$d/common/DownloadProgressRule.h"
  if cmp -s "$H" "$d/common/DownloadProgressRule.h"; then
    echo "FAIL  mtf $name: mutation did not apply"
    fails=1
    return
  fi
  cp test-downloadprogress.c "$d/tools/"
  if xcrun clang -std=c11 -O2 -o "$d/t" "$d/tools/test-downloadprogress.c" 2>/dev/null && "$d/t" >/dev/null 2>&1; then
    echo "FAIL  mtf $name: mutant survived"
    fails=1
  else
    echo "PASS  caught mutant: $name"
  fi
}

mtf "idle-bar-stays-visible" 's/MSBDDLIconBarState out = \{ 0, 0, 0\.0, 0 \};/MSBDDLIconBarState out = { 1, 0, 0.0, 0 };/'
mtf "dormant-icloud-stub-accepted" 's/if \(!allowICloudStub\) return 0;/if (0) return 0;/'
mtf "sqlite-wal-accepted" 's/MSBDDLHasSuffixCase\(rawName, len, "-wal"\) \|\|/0 ||/'
mtf "crdownload-not-stripped" 's/"\.crdownload",/".never_ext",/'
mtf "wave-cohort-dropped" 's/wave->doneBytes \+= totalBytes;/(void)totalBytes;/'
mtf "cancel-keeps-ratchet" 's/if \(wasCancelled\) \{\n        wave->lastFraction = 0\.0;\n        return;\n    \}/if (wasCancelled) { return; }/'
mtf "indeterminate-stuck-at-100pct" 's/out\.indeterminate = 1;/out.indeterminate = 0; out.fraction = 1.0;/'
mtf "partial-unlink-bounces" 's/return finalTargetExistsNow \? MSBDDLVnodeCompletedBounce : MSBDDLVnodeAbortedSilent;/return MSBDDLVnodeCompletedBounce;/'
mtf "partial-stall-never-expires" 's/if \(idleFor >= MSBD_DL_PARTIAL_STALL_SEC\) \{\n            return MSBDDLVnodeExpiredSilent;\n        \}/if (0) {}/'
mtf "zero-byte-file-bounces" 's/return \(currentSize > 0\) \? MSBDDLVnodeCompletedBounce : MSBDDLVnodeExpiredSilent;/return MSBDDLVnodeCompletedBounce;/'
mtf "rename-baseline-bounces" 's/if \(existedAtBaseline && currentSize <= baselineSize && growthCount == 0\) \{\n        return MSBDDLVnodeIdle;\n    \}/if (0) {}/'
mtf "reduce-motion-still-bounces" 's/if \(reduceMotion \|\| editingHomeScreen \|\| !iconVisible \|\| panelOpenOnThisDock\) return 0;/if (editingHomeScreen || !iconVisible || panelOpenOnThisDock) return 0;/'
mtf "open-panel-collision-bounces" 's/ \|\| panelOpenOnThisDock\) return 0;/) return 0;/'
mtf "pill-covers-folder-arrow" 's/double y = iconH \* 0\.855 - h \* 0\.5;/double y = iconH * 0.55 - h * 0.5;/'
mtf "cancelled-partial-shown-as-completed" 's/if \(cancelledAgoSec >= 0\.0 && cancelledAgoSec < MSBD_DL_CANCEL_HIDE_SEC\) return 1;/if (0) return 1;/'
mtf "unstripped-nsprogress-download-spawns-duplicate-files-row" 's/if \(MSBDDLClassifyFilename\(vnodeDisplayName, \/\*allowICloudStub=\*\/1, vnodeBuf, sizeof\(vnodeBuf\), NULL\) && vnodeBuf\[0\]\) \{\n            vName = vnodeBuf;\n        \}//'
mtf "safari-idle-completion-missed" 's/if \(bytesExpected > 0 && bytesLoaded >= bytesExpected\) return 1;/if (0) return 1;/'
mtf "cancelled-placeholder-unlinks-baseline-file" 's/if \(!isRegularFile \|\| fileSize != 0 \|\| existedAtBaseline \|\| !filename\) return 0;/if (!isRegularFile || fileSize != 0 || !filename) { (void)existedAtBaseline; return 0; }/'

[ "$fails" = 0 ] && echo "test-downloadprogress: ALL PASSED" || { echo "test-downloadprogress: FAILED"; exit 1; }
