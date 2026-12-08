#!/bin/bash
# FEATURE: desktop-notes
# Direct-linked Mac Catalyst unit test for statusbar/MSBDDesktopNotes.m (Wave 1 Batch A, M12).
set -euo pipefail
cd "$(dirname "$0")"
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

COMMON_FLAGS=(
  -target "$(uname -m)-apple-ios14.0-macabi"
  -isysroot "$SDK" -iframework "$FW" -F "$FW"
  -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Werror
  -I../statusbar -I../common
)

# Compile MSBDDesktopNotes.m directly into MSBDDesktopNotes.o (both DEBUG=1 and release)
for dbg in 0 1; do
  def=()
  [ "$dbg" = 1 ] && def=(-DDEBUG=1)
  xcrun clang "${COMMON_FLAGS[@]}" ${def[@]+"${def[@]}"} -c ../statusbar/MSBDDesktopNotes.m -o "$W/MSBDDesktopNotes-$dbg.o"
  xcrun clang "${COMMON_FLAGS[@]}" ${def[@]+"${def[@]}"} -c test-desktopnotes-unit.m -o "$W/unit-$dbg.o"
  xcrun clang "${COMMON_FLAGS[@]}" -L"$SDK/System/iOSSupport/usr/lib" "$W/MSBDDesktopNotes-$dbg.o" "$W/unit-$dbg.o"     -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework ImageIO     -o "$W/test-m12-$dbg"
  echo "== MSBDDesktopNotes.o direct-link unit run (DEBUG=$dbg) =="
  "$W/test-m12-$dbg"
done

echo "== Made-to-fail mutation copies on direct-linked MSBDDesktopNotes.m (each must fail) =="
rc=0
mk=0
mtf_m12() { # $1 label, $2 perl expr
  local d="$W/mm$((++mk))"
  mkdir -p "$d"
  perl -0777 -pe "$2" ../statusbar/MSBDDesktopNotes.m > "$d/MSBDDesktopNotes.m"
  if cmp -s "$d/MSBDDesktopNotes.m" ../statusbar/MSBDDesktopNotes.m; then
    echo "FAIL  module mutation unchanged: $1"
    rc=1
    return
  fi
  if ! xcrun clang "${COMMON_FLAGS[@]}" -c "$d/MSBDDesktopNotes.m" -o "$d/MSBDDesktopNotes.o" 2>"$d/cc.txt"; then
    cat "$d/cc.txt"
    echo "FAIL  module mutation compile failed (99): $1"
    rc=1
    return
  fi
  if ! xcrun clang "${COMMON_FLAGS[@]}" -L"$SDK/System/iOSSupport/usr/lib" "$d/MSBDDesktopNotes.o" "$W/unit-0.o" \
      -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework ImageIO \
      -o "$d/test-m12" 2>"$d/link.txt"; then
    cat "$d/link.txt"
    echo "FAIL  module mutation link failed (99): $1"
    rc=1
    return
  fi
  set +e
  "$d/test-m12" >"$d/out.txt" 2>&1
  local st=$?
  set -e
  if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
    echo "PASS  caught: $1"
  else
    echo "FAIL  not caught ($st): $1"
    rc=1
  fi
}

mtf_m12 "dropping per-display isolation in MSBDDesktopForDisplay" 's/return gDesktopsByDisplay\[displayKey\];/return gDesktop;/'
mtf_m12 "ignoring active DockLevelStack tokens in MSBDDockLevelAfterKeyboard" 's/gDockLevelWas = level;\n    return YES;/return NO;/'
mtf_m12 "ignoring MSBDDockUnderLowest across remaining active reasons in DMDesktopDockUnder" 's/CGFloat want = n > 0 \? \(CGFloat\)MSBDDockUnderLowest\(lvls, n\) : low;/CGFloat want = low;/'

[ "$rc" -eq 0 ] || { echo "FAILED: test-desktopnotes-unit"; exit "$rc"; }
echo "ALL PASS: test-desktopnotes-unit"
