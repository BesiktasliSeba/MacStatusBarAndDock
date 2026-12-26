#!/bin/bash
# FEATURE: webapps
# Mac runtime test of SpringBoard's DMOpenSettingsLinkAs (statusbar/MSBDCoreInit.x, common/SettingsRoot.h MSBDSettingsLinkAction) and Settings'
# -[MSBRootListController msb_webAppsPageOnTopTakes] (statusbar/macstatusbarprefs/MSBRootListController.m):
# 1. Under Stage Manager with Open Apps as Windows on, SpringBoard opens Settings in its window and delivers the link in one DMOpenURL call (no
#    30 x 0.15 s poll firing a second DMOpenURL at +4.5 s over an already-presented sheet when another app holds role 1 or Settings starts cold).
# 2. Under third-party window engines (Aerial, Zetsu, MilkyWay), an already-running Settings window takes one DMOpenURL call, while a cold launch
#    sends the link once to create the window and once more when the window appears.
# 3. With Open Apps as Windows off under Stage Manager, Settings zooms full screen in its stage first (unless already full screen and settled) and
#    receives the link once settled.
# 4. In Settings, msb_webAppsPageOnTopTakes handles both MSBWebAppsController on top and a sub-page pushed above MSBWebAppsController on plain and
#    hosted navigation stacks.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CORE="${MSBD_TEST_COREINIT:-../statusbar/MSBDCoreInit.x}"
HDR="${MSBD_TEST_SETTINGSROOT:-../common/SettingsRoot.h}"
RL="${MSBD_TEST_ROOTLIST:-../statusbar/macstatusbarprefs/MSBRootListController.m}"

SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize-recover=undefined"
fi

extract_fn() {
  awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}$/ {exit}' "$1"
}

run_case() {
  local core="$1" hdr="$2" rl="$3" dir="$4" san="$5"
  mkdir -p "$dir"
  cp "$hdr" "$dir/SettingsRoot.h"
  cp ../common/StageManagerAvailable.h "$dir/StageManagerAvailable.h"; cp ../common/ChoicyLets.h ../common/SidebarRows18.h "$dir/"; cp ../common/DisplayPresent.h "$dir/"
  cp ../statusbar/macstatusbarprefs/MSBSettingsStack.h "$dir/MSBSettingsStack.h"
  extract_fn "$core" 'static void DMOpenSettingsLinkAs(NSString *link, BOOL windowed, int attempt) {' > "$dir/settingslinkopen-gen.inc"
  [ -s "$dir/settingslinkopen-gen.inc" ] || { echo "missing DMOpenSettingsLinkAs" > "$dir/out"; return 2; }
  awk 'index($0, "- (BOOL)msb_webAppsPageOnTopTakes {") == 1 {f=1} f {print} f && /^\}$/ {exit}' "$rl" > "$dir/rootlist-ontop-gen.inc"
  [ -s "$dir/rootlist-ontop-gen.inc" ] || { echo "missing msb_webAppsPageOnTopTakes" > "$dir/out"; return 2; }
  local flags="-O2 -fobjc-arc -Wall -Werror -Wno-unused-function -I$dir -framework Foundation"
  [ -n "$san" ] && flags="$flags $SAN_FLAGS -fno-omit-frame-pointer"
  clang $flags -o "$dir/t" test-settingslinkopen.m > "$dir/build" 2>&1 || { cat "$dir/build" > "$dir/out"; return 3; }
  "$dir/t" > "$dir/out" 2>&1
}

fails=0
if run_case "$CORE" "$HDR" "$RL" "$W/o2" ""; then cat "$W/o2/out"; else cat "$W/o2/out"; fails=1; fi
if run_case "$CORE" "$HDR" "$RL" "$W/san" "1"; then echo "PASS  sanitizer runtime pass"; else cat "$W/san/out"; echo "FAIL  sanitizer runtime pass"; fails=1; fi

check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "no em dashes in new test files" "! grep -n \$'\\xe2\\x80\\x94' test-settingslinkopen.m test-settingslinkopen.sh"

mtf() {
  local name="$1" target="$2" filter="$3"
  local c="$CORE" h="$HDR" r="$RL"
  "$filter" < "$target" > "$W/mut"
  if cmp -s "$W/mut" "$target"; then echo "FAIL  made-to-fail ($name): copy did not change"; fails=1; return; fi
  case "$target" in
    "$CORE") c="$W/mut" ;;
    "$HDR")  h="$W/mut" ;;
    "$RL")   r="$W/mut" ;;
  esac
  local d; d=$(mktemp -d "$W/mtf.XXXX")
  local rc=0; run_case "$c" "$h" "$r" "$d" "" || rc=$?
  if [ "$rc" = 1 ] && grep -q '^FAIL  ' "$d/out"; then echo "PASS  made-to-fail ($name): caught"
  else echo "FAIL  made-to-fail ($name): not caught (rc $rc)"; fails=1; fi
}

m_sm_omitted() { sed 's/if (smEngine || frontApp || engineWindowReady || attempt >= 30)/if (frontApp || engineWindowReady || attempt >= 30)/'; }
m_attempt_gt0() { sed 's/winReady = hasWin && (attempt > 0 || \[DMLiveRunningBundleIDs()/winReady = hasWin \&\& (attempt > 0 \&\& [DMLiveRunningBundleIDs()/' ; }
m_dormant_warm() { sed 's/winReady = hasWin && (attempt > 0 || \[DMLiveRunningBundleIDs() containsObject:@"com.apple.Preferences"\]);/winReady = hasWin;/'; }
m_sm_fs_frontapp() { sed 's/if (smFullScreen || attempt >= 30) return MSBDSettingsLinkOpenNow;/if (frontApp || smFullScreen || attempt >= 30) return MSBDSettingsLinkOpenNow;/'; }
m_sm_fs_nobusy() { sed 's/smFull = item && attrs && DMSMAttrsFullScreen(attrs) && !DMSMWorkspaceBusy();/smFull = item \&\& attrs \&\& DMSMAttrsFullScreen(attrs);/'; }
m_rl_toponly() { sed 's/if (!page && nav && c) {/if (0 \&\& !page \&\& nav \&\& c) {/'; }
m_rl_nopop() { sed 's/if (entry && nav.topViewController != entry) \[nav popToViewController:entry animated:NO\];/(void)entry;/'; }

mtf "Stage Manager omitted from windowed link open (causes +4.5 s second send)" "$HDR" m_sm_omitted
mtf "warm third-party window checked only at attempt > 0" "$CORE" m_attempt_gt0
mtf "dormant unlaunched third-party window frame treated as live at attempt 0" "$CORE" m_dormant_warm
mtf "Stage Manager full-screen mode treats window tile frontApp as already full screen" "$HDR" m_sm_fs_frontapp
mtf "Stage Manager full-screen mode ignores workspace busy transition" "$CORE" m_sm_fs_nobusy
mtf "Settings Status Bar page misses Web Apps when a detail sub-page is on top" "$RL" m_rl_toponly
mtf "Settings Status Bar page forgets to pop detail sub-page back to Web Apps" "$RL" m_rl_nopop

exit $fails
