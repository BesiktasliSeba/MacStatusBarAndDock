#!/bin/bash
# test-heldfeatures.sh -- tools/verify-release-features.sh with tools/held-features.txt:
#  1. Live tree check (whether held-features.txt currently holds features or is empty when all features ship):
#     a package with all non-held markers is GO; a missing non-held marker is NO-GO; the Pin Window and Stack Style constants agree with held-features.txt.
#  2. Synthetic held-marker check: a temp tree holding one marker requires that marker to be absent (GO when absent, NO-GO when leaked).
set -u
cd "$(dirname "$0")" || exit 1
TREE=$(cd .. && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-heldfeat.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
awk '/^\/\/ ==== SECTION: WindowPin\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: WindowPin\.h ====$/{exit} f{print}' "$W/m07view.x" > "$W/WindowPin.h"   # (Wave 2 M07: WindowPin.h is folded into MSBDWindowCore.x)
rc=0
MARKS=$(grep -rhoE --include='*.x' --include='*.m' --include='*.h' --include='*.xm' --exclude-dir=.theos --exclude-dir=packages \
        'DM_FEATURE_MARK\("[a-z0-9-]+"\)' "$TREE" | sed -E 's/.*\("([^"]+)"\).*/\1/' | sort -u)
HELD=$(grep -v -E '^[[:space:]]*(#|$)' held-features.txt | awk '{print $1}' | sort -u)
pkg() {   # pkg <dir> <markers...>: a folder with one Mach-O holding "msbd-feature:<m>" for each marker
    mkdir -p "$1"; local c="$1/m.c" m
    { echo '#include <stdio.h>'; echo 'const char *k[] = {'; for m in "${@:2}"; do echo "\"msbd-feature:$m\","; done; echo '0};'; echo 'int main(void){for(int i=0;k[i];i++)puts(k[i]);return 0;}'; } > "$c"
    xcrun clang -O0 -o "$1/bin" "$c" && rm -f "$c"
}
verdict() { MSBD_TREE="${2:-$TREE}" bash verify-release-features.sh "$1" 2>&1 | tail -1; }
NOTHELD=$(comm -23 <(printf '%s\n' "$MARKS") <(printf '%s\n' "$HELD"))

pkg "$W/good" $NOTHELD
case "$(verdict "$W/good")" in "FEATURES: GO"*) echo "PASS  live tree non-held markers: GO (held: ${HELD:-none})";; *) echo "FAIL  the good package is not GO: $(verdict "$W/good")"; rc=1;; esac

if [ -n "$HELD" ]; then
    pkg "$W/shipped" $NOTHELD $(printf '%s\n' "$HELD" | head -1)
    case "$(verdict "$W/shipped")" in "FEATURES: NO-GO"*) echo "PASS  made to fail (live held): a held marker in the binaries -> NO-GO";; *) echo "FAIL  a held marker shipped and was not caught"; rc=1;; esac
    for h in $HELD; do printf '%s\n' "$MARKS" | grep -qx -- "$h" || { echo "FAIL  held marker $h not in the source"; rc=1; }; done
fi

# Always test the held-marker mechanism on a synthetic tree holding one real marker
FIRST_MARK=$(printf '%s\n' "$MARKS" | head -1)
REST_MARKS=$(printf '%s\n' "$MARKS" | sed 1d)
mkdir -p "$W/htree/tools" "$W/htree/src"
{ for m in $MARKS; do echo "DM_FEATURE_MARK(\"$m\");"; done; } > "$W/htree/src/real.h"
echo "$FIRST_MARK 9.9.9 synthetic hold test" > "$W/htree/tools/held-features.txt"
pkg "$W/hgood" $REST_MARKS
case "$(verdict "$W/hgood" "$W/htree")" in "FEATURES: GO"*) echo "PASS  synthetic held marker absent from binaries -> GO";; *) echo "FAIL  synthetic held good package not GO: $(verdict "$W/hgood" "$W/htree")"; rc=1;; esac
pkg "$W/hleak" $MARKS
case "$(verdict "$W/hleak" "$W/htree")" in "FEATURES: NO-GO"*) echo "PASS  made to fail: held marker leaked into binaries -> NO-GO";; *) echo "FAIL  leaked held marker not caught"; rc=1;; esac

pkg "$W/missing" $(printf '%s\n' $NOTHELD | sed 1d)
case "$(verdict "$W/missing")" in "FEATURES: NO-GO"*) echo "PASS  made to fail: a non-held marker missing -> NO-GO";; *) echo "FAIL  a missing marker was not caught"; rc=1;; esac

if grep -qx '#define MSBD_PIN_WINDOW_SHIPPED 1' "$W/WindowPin.h" && ! grep -q '^pin-window' held-features.txt; then
    echo "PASS  Pin Window shipped in code (MSBD_PIN_WINDOW_SHIPPED 1) and absent from held-features.txt"
elif grep -qx '#define MSBD_PIN_WINDOW_SHIPPED 0' "$W/WindowPin.h" && grep -q '^pin-window ' held-features.txt; then
    echo "PASS  Pin Window held in code and in held-features.txt together"
else
    echo "FAIL  Pin Window constant and held-features.txt disagree"; rc=1
fi
# Stack Style (common/DownloadsStackStyle.h): switched off = its two markers (the Mac fan / grid, the Mac pile) held; shipped = neither held
if grep -qx '#define MSBD_DL_STYLE_SHIPPED 0' ../common/DownloadsStackStyle.h && grep -q '^downloads-mac-style ' held-features.txt && grep -q '^downloads-mac-pile ' held-features.txt; then
    echo "PASS  Stack Style switched off in code (MSBD_DL_STYLE_SHIPPED 0) and its two markers held in held-features.txt together"
elif grep -qx '#define MSBD_DL_STYLE_SHIPPED 1' ../common/DownloadsStackStyle.h && ! grep -q '^downloads-mac-' held-features.txt; then
    echo "PASS  Stack Style shipped in code (MSBD_DL_STYLE_SHIPPED 1) and absent from held-features.txt"
else
    echo "FAIL  Stack Style constant and held-features.txt disagree"; rc=1
fi
[ "$rc" -eq 0 ] && echo "ALL PASS: test-heldfeatures" || echo "FAILED: test-heldfeatures"
exit "$rc"
