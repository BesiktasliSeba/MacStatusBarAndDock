#!/bin/bash
# Mac test of the SSH and VPN icons shown only where the bar copy's layout places them (1.8.9.8; the menu bar's -dm_layoutLogoBody; no plain
# logic to run here, its wiring in text). A bar copy with no status icons of its own (Split View's other app without a window engine) finds
# no place for them (left stays CGFLOAT_MAX), yet showed them with the frame of an earlier layout that had one: an SSH icon about 82 pt left
# of where it belongs. Now each is shown only when this layout placed it, as the Wi-Fi icon already was (DMWiFiLayoutIcon). Then made-to-fail
# copies of the sources: each must be caught.
cd "$(dirname "$0")" || exit 1
B0=$(grep -lF -- '- (void)dm_layoutLogoBody {' ../statusbar/*.x 2>/dev/null | head -1)   # (the unit holding the body, before or after the split: any statusbar unit)
W0=../statusbar/MSBDSystemMenus.m
[ -n "$B0" ] && [ -f "$W0" ] || { echo "test-sshvpnplaced: sources not found"; exit 1; }
BODY='- (void)dm_layoutLogoBody {'
WIFI='static CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {'

sites() {   # $1 menu bar unit, $2 system menus source; quiet with $3
    local B=$1 M=$2 q=$3 fails=0
    fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
    ln() { fn "$B" "$BODY" | grep -nF -- "$1" | head -1 | cut -d: -f1; }
    check() { if eval "$2" 2>/dev/null; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; fails=1; fi; }
    check "the VPN icon counts as placed only with a start for the status icons and its picture" \
      "fn '$B' '$BODY' | grep -qF 'BOOL vpnPlaced = gVPNActive && left < CGFLOAT_MAX && vpnIcon.image;'"
    check "  ... it and its button are shown exactly when placed, and its frame is set only then" \
      "fn '$B' '$BODY' | grep -qF 'vpnIcon.hidden = vpnButton.hidden = !vpnPlaced;' \
       && ! fn '$B' '$BODY' | grep -qF 'vpnIcon.hidden = vpnButton.hidden = !gVPNActive;' \
       && [ \"\$(ln 'if (vpnPlaced) {')\" -lt \"\$(ln 'vpnIcon.frame = DMBarSnapRect(')\" ] \
       && [ \"\$(ln 'vpnIcon.hidden = vpnButton.hidden = !vpnPlaced;')\" -lt \"\$(ln 'if (vpnPlaced) {')\" ]"
    check "the SSH icon counts as placed only with a start for the status icons and its picture" \
      "fn '$B' '$BODY' | grep -qF 'BOOL sshPlaced = gSSHActive && left < CGFLOAT_MAX && sshIcon.image;'"
    check "  ... it and its button are shown exactly when placed, and its frame is set only then" \
      "fn '$B' '$BODY' | grep -qF 'sshIcon.hidden = sshButton.hidden = !sshPlaced;' \
       && ! fn '$B' '$BODY' | grep -qF 'sshIcon.hidden = sshButton.hidden = !gSSHActive;' \
       && [ \"\$(ln 'if (sshPlaced) {')\" -lt \"\$(ln 'sshIcon.frame = DMBarSnapRect(')\" ] \
       && [ \"\$(ln 'sshIcon.hidden = sshButton.hidden = !sshPlaced;')\" -lt \"\$(ln 'if (sshPlaced) {')\" ]"
    check "the Wi-Fi icon, the model, still hides itself in a copy with no start" \
      "fn '$M' '$WIFI' | grep -qF 'if (!gWiFiMenuOn || left == CGFLOAT_MAX) { icon.hidden = btn.hidden = YES; return left; }'"
    return $fails
}

echo "-- 1. The sources as built ($B0)"
sites "$B0" "$W0" "" || { echo "test-sshvpnplaced: site checks FAILED"; exit 1; }

echo "-- 2. Made-to-fail copies (each must be caught)"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-sshvpnplaced.XXXXXX"); trap 'rm -rf "$W"' EXIT
caught=0 total=0
mtf() {   # $1 name, $2 which file (B|M), $3 perl substitution
    total=$((total + 1))
    cp "$B0" "$W/B"; cp "$W0" "$W/M"
    perl -0pi -e "$3" "$W/$2"
    local o=$B0; [ "$2" = M ] && o=$W0
    if cmp -s "$W/$2" "$o"; then echo "MTF-NOOP  $1 (the substitution changed nothing)"; return; fi
    if sites "$W/B" "$W/M" q; then echo "MISSED  $1"; else echo "caught  $1"; caught=$((caught + 1)); fi
}
mtf "the VPN icon shown whenever a VPN is on (the old stale frame)" B 's/vpnIcon\.hidden = vpnButton\.hidden = !vpnPlaced;/vpnIcon.hidden = vpnButton.hidden = !gVPNActive;/'
mtf "the SSH icon shown whenever SSH is on (the old stale frame)" B 's/sshIcon\.hidden = sshButton\.hidden = !sshPlaced;/sshIcon.hidden = sshButton.hidden = !gSSHActive;/'
mtf "the VPN icon placed without a start" B 's/BOOL vpnPlaced = gVPNActive && left < CGFLOAT_MAX && /BOOL vpnPlaced = gVPNActive && /'
mtf "the SSH icon placed without a start" B 's/BOOL sshPlaced = gSSHActive && left < CGFLOAT_MAX && /BOOL sshPlaced = gSSHActive && /'
mtf "the SSH icon placed without its picture" B 's/ && sshIcon\.image;   \/\//;   \/\//'
mtf "the SSH frame set before the placed test" B 's/(        if \(sshPlaced\) \{\n)((?:[^\n]*\n){2})(            sshIcon\.frame = DMBarSnapRect\([^\n]*\n)/$3$1$2/'
mtf "the Wi-Fi icon shown in a copy with no start" M 's/if \(!gWiFiMenuOn \|\| left == CGFLOAT_MAX\) \{ icon\.hidden/if (!gWiFiMenuOn) { icon.hidden/'
echo "made-to-fail: $caught / $total caught"
[ "$caught" = "$total" ] || { echo "test-sshvpnplaced: a made-to-fail copy was not caught"; exit 1; }
echo "test-sshvpnplaced: PASS"
