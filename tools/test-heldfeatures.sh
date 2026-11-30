#!/bin/bash
# test-heldfeatures.sh -- tools/verify-release-features.sh with tools/held-features.txt (1.8.9.2, Pin Window held): a package whose binaries
# carry every source marker but the held ones is GO; made to fail: a held marker present in the binaries, and a non-held marker missing.
set -u
cd "$(dirname "$0")" || exit 1
TREE=$(cd .. && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-heldfeat.XXXXXX")
trap 'rm -rf "$W"' EXIT
rc=0
MARKS=$(grep -rhoE --include='*.x' --include='*.m' --include='*.h' --include='*.xm' --exclude-dir=.theos --exclude-dir=packages \
        'DM_FEATURE_MARK\("[a-z0-9-]+"\)' "$TREE" | sed -E 's/.*\("([^"]+)"\).*/\1/' | sort -u)
HELD=$(grep -v -E '^[[:space:]]*(#|$)' held-features.txt | awk '{print $1}' | sort -u)
pkg() {   # pkg <dir> <markers...>: a folder with one Mach-O holding "msbd-feature:<m>" for each marker
    mkdir -p "$1"; local c="$1/m.c" m
    { echo '#include <stdio.h>'; echo 'const char *k[] = {'; for m in "${@:2}"; do echo "\"msbd-feature:$m\","; done; echo '0};'; echo 'int main(void){for(int i=0;k[i];i++)puts(k[i]);return 0;}'; } > "$c"
    xcrun clang -O0 -o "$1/bin" "$c" && rm -f "$c"
}
verdict() { MSBD_TREE="$TREE" bash verify-release-features.sh "$1" 2>&1 | tail -1; }
NOTHELD=$(comm -23 <(printf '%s\n' "$MARKS") <(printf '%s\n' "$HELD"))
[ -n "$HELD" ] || { echo "FAIL  held-features.txt lists nothing"; exit 1; }
pkg "$W/good" $NOTHELD
case "$(verdict "$W/good")" in "FEATURES: GO"*) echo "PASS  every marker but the held ones: GO (held: $(echo $HELD))";; *) echo "FAIL  the good package is not GO: $(verdict "$W/good")"; rc=1;; esac
pkg "$W/shipped" $NOTHELD $(printf '%s\n' "$HELD" | head -1)
case "$(verdict "$W/shipped")" in "FEATURES: NO-GO"*) echo "PASS  made to fail: a held marker in the binaries -> NO-GO";; *) echo "FAIL  a held marker shipped and was not caught"; rc=1;; esac
pkg "$W/missing" $(printf '%s\n' $NOTHELD | sed 1d)
case "$(verdict "$W/missing")" in "FEATURES: NO-GO"*) echo "PASS  made to fail: a non-held marker missing -> NO-GO";; *) echo "FAIL  a missing marker was not caught"; rc=1;; esac
for h in $HELD; do printf '%s\n' "$MARKS" | grep -qx -- "$h" || { echo "FAIL  held marker $h not in the source"; rc=1; }; done
grep -qx '#define MSBD_PIN_WINDOW_SHIPPED 0' ../statusbar/WindowPin.h && grep -q '^pin-window ' held-features.txt && echo "PASS  Pin Window held in code and in held-features.txt together" || { echo "FAIL  Pin Window constant and held-features.txt disagree"; rc=1; }
[ "$rc" -eq 0 ] && echo "ALL PASS: test-heldfeatures" || echo "FAILED: test-heldfeatures"
exit "$rc"
