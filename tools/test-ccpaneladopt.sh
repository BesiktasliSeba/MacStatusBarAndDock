#!/bin/bash
# FEATURE: control-center
# Mac test of Control Center Mac panel container pickup at presentation: the panel adopts Apple's module containers in didAdd as Apple builds
# them (statusbar/MSBDControlCenterToday.x, CCPanel.h DMCCPAdopt); a container whose view is not created yet at didAdd, or one held by Apple's
# grid without a prior adoption, is picked up in DMCCPWillPresent via DMCCPPickUpContainers (with fallback to overlay's moduleCollectionViewController
# when gCCPGrid is nil), laid out, and settled for CCSupport sizes. test-ccpaneladopt.m runs the real cut functions under -Werror and ASan+UBSan,
# followed by wiring checks and strict made-to-fail mutants. MSBD_TEST_CCPANEL overrides the CCPanel.h slice for fail-before verification.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
if [ -n "$MSBD_TEST_CCPANEL" ]; then P="$MSBD_TEST_CCPANEL"; else
  awk '/^\/\/ ==== SECTION: CCPanel\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: CCPanel\.h ====$/{exit} f{print}' ../statusbar/MSBDControlCenterToday.x > "$W/CCPanel.h"
  P="$W/CCPanel.h"
fi
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize-recover=undefined"
fi
run_slice() {
  local src="$1" dir="$2" san="$3"
  mkdir -p "$dir"
  {
    fn "$src" 'static NSString *DMCCPModuleID(id obj) {'
    fn "$src" 'static void DMCCPAdopt(UIViewController *overlay, UIViewController *grid, UIViewController *containerVC, NSString *why) {'
    fn "$src" 'static BOOL DMCCPPickUpContainers(void) {'
    fn "$src" 'static void DMCCPDidAdd(id self, SEL _cmd, id grid, id containerVC) {'
    fn "$src" 'static void DMCCPWillPresent(void) {'
  } > "$dir/ccpaneladopt-gen.h"
  local flags="-O2 -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-unused-parameter -I$dir -framework Foundation -framework CoreGraphics"
  [ -n "$san" ] && flags="$flags $SAN_FLAGS -fno-omit-frame-pointer"
  clang $flags -o "$dir/t" test-ccpaneladopt.m > "$dir/build" 2>&1 || { cat "$dir/build"; return 3; }
  "$dir/t" > "$dir/out" 2>&1
}
fails=0
if run_slice "$P" "$W/o2" ""; then cat "$W/o2/out"; else cat "$W/o2/out"; fails=1; fi
if run_slice "$P" "$W/san" "1"; then echo "PASS  ASan+UBSan runtime pass"; else cat "$W/san/out"; echo "FAIL  ASan+UBSan runtime pass"; fails=1; fi
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "presentation picks up un-adopted containers before order sync and layout, then settles when picked" \
  "awk '/^static void DMCCPWillPresent\(void\) \{/{f=1} f&&/BOOL picked = DMCCPPickUpContainers\(\);/{a=NR} f&&/BOOL reordered = DMCCPSyncOrder\(\);/{b=NR} f&&/if \(picked \|\| reordered/{c=NR} f&&/if \(picked\) DMCCPSettleSoon\(\);/{d=NR} f&&/^}/{exit} END{exit !(a && a<b && b<c && c<d)}' $P"
check "  ... checks panel on, falls back to overlay grid getter, validates grid and container classes, no timer in pickup" \
  "awk '/^static BOOL DMCCPPickUpContainers\(void\) \{/{f=1} f{print} f&&/^}/{exit}' $P | grep -qF 'if (!gCCPOn || !ov) return NO;' \
   && awk '/^static BOOL DMCCPPickUpContainers\(void\) \{/{f=1} f{print} f&&/^}/{exit}' $P | grep -qF 'id grid = gCCPGrid ?: DMCCGet(ov, @\"moduleCollectionViewController\");' \
   && awk '/^static BOOL DMCCPPickUpContainers\(void\) \{/{f=1} f{print} f&&/^}/{exit}' $P | grep -qF 'if (![grid isKindOfClass:objc_getClass(kDMCCPGrid)]) return NO;' \
   && awk '/^static BOOL DMCCPPickUpContainers\(void\) \{/{f=1} f{print} f&&/^}/{exit}' $P | grep -qF 'if (![vc isKindOfClass:objc_getClass(kDMCCPContainerVC)] || [gCCPByVC objectForKey:vc]) continue;' \
   && ! awk '/^static BOOL DMCCPPickUpContainers\(void\) \{/{f=1} f{print} f&&/^}/{exit}' $P | grep -qE 'dispatch_after|NSTimer|performSelector'"
check "  ... didAdd still adopts as Apple builds and lays out soon after" \
  "awk '/^static void DMCCPDidAdd\(id self, SEL _cmd, id grid, id containerVC\) \{/{f=1} f&&/DMCCPAdopt\(self, grid, containerVC, @\"Apple built it\"\);/{a=1} f&&/DMCCPLayoutSoon\(\);/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $P"
check "no em dashes in the new files" "! grep -n \$'\\xe2\\x80\\x94' test-ccpaneladopt.m test-ccpaneladopt.sh"

# strict made-to-fail mutants (must compile cleanly and exit 1 with a FAIL line)
mtf() {
  local name="$1" filter="$2"
  "$filter" < "$P" > "$W/m.h"
  if cmp -s "$W/m.h" "$P"; then echo "FAIL  made-to-fail ($name): copy did not change"; fails=1; return; fi
  local d; d=$(mktemp -d "$W/mtf.XXXX")
  local rc=0; run_slice "$W/m.h" "$d" "" || rc=$?
  if [ "$rc" = 1 ] && grep -q '^FAIL  ' "$d/out"; then echo "PASS  made-to-fail ($name): caught"
  else echo "FAIL  made-to-fail ($name): not caught (rc $rc)"; fails=1; fi
}
nopick() { sed 's/BOOL picked = DMCCPPickUpContainers();/BOOL picked = NO;/'; }
nolayout() { sed 's/if (picked || reordered || resized/if (reordered || resized/'; }
nosettle() { sed 's/if (picked) DMCCPSettleSoon();/\/\/ mutant: no settle/'; }
nogridfallback() { sed 's/id grid = gCCPGrid ?: DMCCGet(ov, @"moduleCollectionViewController");/id grid = gCCPGrid;/'; }
nooffguard() { sed 's/if (!gCCPOn || !ov) return NO;/if (!ov) return NO;/'; }
mtf "presentation skips container pickup" nopick
mtf "picked container does not trigger layout" nolayout
mtf "picked container does not schedule settle pass" nosettle
mtf "gCCPGrid nil does not fall back to overlay grid getter" nogridfallback
mtf "pickup runs even when panel is off" nooffguard

exit $fails
