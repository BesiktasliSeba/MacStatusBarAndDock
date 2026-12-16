#!/bin/bash
# FEATURE: webapps
# Mac test of BundledPath.h's per-process part manifest (1.8.9.3) and MixAudio's placement (1.8.9.2's: every bundled process but an app
# extension), plus Loader.c wiring checks and made-to-fail copies.
set -e
cd "$(dirname "$0")"
H="../common/BundledPath.h"
L="../loader/Loader.c"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

echo "== behaviour (-O2)"
xcrun clang -O2 -Wall -Werror -Wno-unused-function -o "$W/t" test-loaderparts.c
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
xcrun clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Werror -Wno-unused-function -o "$W/t-asan" test-loaderparts.c
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

echo "== Loader.c wiring"
check "Loader.c queries MSBDPartWantedInProcess for kUIKit payloads" \
  "grep -q 'if (!MSBDPartWantedInProcess(kPayloads\[i\]\.name, path, bid, ext)) continue;' '$L'"
check "no audio test left: Loader.c and BundledPath.h never read the app's own Mach-O for audio (in 1.8.9.3's device tests it took MixAudio from Apple apps that play sound)" \
  "! grep -q 'linksAudio\|MSBDProcessUsesAudio\|MachHeaderLinksAudio\|_dyld_get_image_header' '$L' '$H'"
check "MixAudio's one rule in BundledPath.h: every bundled process but an app extension, plus WebKit's GPUExtension.appex on 17-18" \
  "grep -q 'if (strcmp(part, \"MixAudio\") == 0) return !MSBDAppExtension(path) || MSBDWebKitGPUProcess(path, bid);' '$H' && ! grep -q 'MSBDAppExtension(path)' '$L'"
check "Loader.c links zero Objective-C or bundle path literals" \
  "! grep -q '#import\\|objc/runtime.h\\|\"\\.app/\"\\|\"\\.appex/\"\\|\"\\.xpc/\"' '$L'"

echo "== made-to-fail copies"
mtf() {
  local d="$W/mtf-$1"; mkdir -p "$d/common" "$d/tools"
  perl -0pe "$2" "$H" > "$d/common/BundledPath.h"
  if cmp -s "$H" "$d/common/BundledPath.h"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  cp test-loaderparts.c "$d/tools/"
  if xcrun clang -O2 -o "$d/t" "$d/tools/test-loaderparts.c" 2>/dev/null && "$d/t" >/dev/null 2>&1; then
    echo "FAIL  mtf $1: not caught"; fails=1
  else
    echo "PASS  mtf $1: caught"
  fi
}
mtf "reynard-helper-allowed" 's/if \(MSBDPathHas\(path, "\/Reynard Helper\.appex\/"\) \|\| strcmp\(b, "com\.minh-ton\.Reynard\.Helper"\) == 0\) return 0;//'
mtf "helper-by-reynard-id-only (web apps' own helper ids)" 's/if \(MSBDPathHas\(path, "\/Reynard Helper\.appex\/"\) \|\| strcmp/if (strcmp/'
mtf "widgets-allowed" 's/if \(!MSBDInteractiveUIExtensionPoint\(e\)\) return 0;//'
mtf "xpc-all-allowed" 's/    if \(MSBDPathHas\(path, "\.xpc\/"\)\) return 0;\n//'
mtf "mixaudio-skipped-in-apple-apps" 's/return !MSBDAppExtension\(path\) \|\| MSBDWebKitGPUProcess\(path, bid\);/return (!MSBDAppExtension(path) || MSBDWebKitGPUProcess(path, bid)) \&\& strncmp(path, "\/Applications\/", 14) != 0;/'
mtf "mixaudio-skipped-in-springboard" 's/return !MSBDAppExtension\(path\) \|\| MSBDWebKitGPUProcess\(path, bid\);/return (!MSBDAppExtension(path) || MSBDWebKitGPUProcess(path, bid)) \&\& strcmp(bid ? bid : "", "com.apple.springboard") != 0;/'
mtf "mixaudio-pruned-from-xpc" 's/return !MSBDAppExtension\(path\) \|\| MSBDWebKitGPUProcess\(path, bid\);/return (!MSBDAppExtension(path) || MSBDWebKitGPUProcess(path, bid)) \&\& !MSBDPathHas(path, ".xpc\/");/'
mtf "mixaudio-in-extensions" 's/return !MSBDAppExtension\(path\) \|\| MSBDWebKitGPUProcess\(path, bid\);/return 1;/'
mtf "mixaudio-under-ui-rules" 's/    if \(strcmp\(part, "MixAudio"\) == 0\) return !MSBDAppExtension\(path\) \|\| MSBDWebKitGPUProcess\(path, bid\);\n//'
mtf "webkit-gpu-appex-excluded" 's/ \|\| MSBDWebKitGPUProcess\(path, bid\)//'

[ $fails = 0 ] && echo "test-loaderparts: all checks pass" || { echo "test-loaderparts: FAILED"; exit 1; }
