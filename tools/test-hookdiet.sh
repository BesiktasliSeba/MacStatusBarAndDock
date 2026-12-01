#!/bin/bash
# test-hookdiet.sh: the app-side parts hook only where and while they can act, and read their switches without a message to notifyd each time
# (1.8.9.3). Each part's real .x goes through Theos's logos.pl and runs in test-hookdiet.m on the Mac (Mac Catalyst),
# playing SpringBoard, an Apple app, a third-party app or pointeruid, its switch off or on as SpringBoard publishes it; the hooks its constructor
# installs are listed, a switch turned on later (as on the iPad: the published state set and posted, or SpringBoard's preference changed and its
# prefsChanged posted) lists them again, and each switch read is counted in Mach messages.
#  - checks: what the parts must install (and not) in each case, and 0 messages per switch read on the hot paths;
#  - --measure [TREE]: the same runs on another tree (e.g. the code before), printed as a table, no checks;
#  - made-to-fail copies: each puts one old behaviour back and must fail.
# Nothing here reaches this Mac's own settings: CFPreferences is answered by the test, and the IOKit / CoreBrightness paths and the keyboard
# backlight give-back are taken out of the copies built (GraveEscape's HID mapping, BrightnessKey's backlight).
cd "$(dirname "$0")" || exit 1
MEASURE=; if [ "$1" = --measure ]; then MEASURE=1; T=${2:-..}; else T=${HOOKDIET_TREE:-..}; fi
LOGOS=${THEOS:-$HOME/theos}/bin/logos.pl
[ -f "$LOGOS" ] || { echo "FAIL  no logos.pl at $LOGOS (THEOS)"; exit 1; }
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); if [ -n "$HOOKDIET_KEEP" ]; then echo "(work folder kept: $W)"; else trap 'rm -rf "$W"' EXIT; fi
HERE=$(pwd)

build() {   # $1 tree, $2 .x (relative), $3 part define, $4 out folder: builds $4/t (0) or says why not (1)
  local tree=$1 x=$2 def=$3 d=$4 dir
  dir=$(dirname "$x"); mkdir -p "$d/src/$dir" "$d/src/common" "$d/inc"
  cp -R "$tree/common/." "$d/src/common/" && cp -R "$tree/$dir/." "$d/src/$dir/" || return 1
  mkdir -p "$d/src/statusbar"; cp "$tree"/statusbar/*.h "$d/src/statusbar/" 2> /dev/null   # (common/ names some ../statusbar/*.h)
  printf '#include <objc/runtime.h>\nvoid MSHookMessageEx(Class cls, SEL sel, IMP hook, IMP *old);\n' > "$d/inc/substrate.h"
  perl "$LOGOS" "$tree/$x" > "$d/src/$x.m" 2> "$d/logos.txt" || { cat "$d/logos.txt"; echo "FAIL  logos.pl could not read $tree/$x"; return 1; }
  /usr/bin/sed -i '' -e '/linker_option.*CydiaSubstrate/d' \
    -e 's#"/System/Library/Frameworks/IOKit.framework/IOKit"#"/nonexistent/hookdiet/IOKit"#g' \
    -e 's#"/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"#"/nonexistent/hookdiet/CoreBrightness"#g' \
    -e 's#GiveBackAutoBrightness();#(void)0;#g' -e 's#"/tmp/#"'"$d"'/tmp-#g' "$d/src/$x.m"
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -fblocks -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-incompatible-library-redeclaration \
        -Werror=implicit-function-declaration -I"$d/inc" -DHD_PART_M="\"$d/src/$x.m\"" -D"$def" \
        -framework UIKit -framework QuartzCore -framework CoreGraphics -o "$d/t" "$HERE/test-hookdiet.m" 2> "$d/cc.txt" \
    || { head -20 "$d/cc.txt"; echo "FAIL  $x did not build for the Mac"; return 1; }
}
# the processes the parts are played in
SB="HD_PROG=SpringBoard HD_BUNDLE=com.apple.springboard"
APPLE="HD_PROG=MobileSafari HD_BUNDLE=com.apple.mobilesafari"
THIRD="HD_PROG=HookDietApp HD_BUNDLE=com.example.hookdietapp"
PTR="HD_PROG=pointeruid HD_BUNDLE="
TM=com.besiktasliseba.tabmutetweak; BK=com.besiktasliseba.brightnesskeytweak; GE=com.besiktasliseba.graveescapetweak; MP=com.besiktasliseba.macpointer
# part | .x | define | case name | who | environment
CASES=$(cat <<EOF
tabmute|tabmute/TabMute.x|HD_TABMUTE|app, switch off, then on|$THIRD|HD_STATES=$TM.enabled=0 HD_ON=$TM.enabled=1
tabmute|tabmute/TabMute.x|HD_TABMUTE|app, switch on at start|$THIRD|HD_STATES=$TM.enabled=1
tabmute|tabmute/TabMute.x|HD_TABMUTE|SpringBoard, switch off, then on|$SB|HD_PREFS=$TM:enabled=0 HD_PREFS_ON=$TM:enabled=1 HD_POST=$TM/prefsChanged
brightnesskey|brightnesskey/BrightnessKey.x|HD_BRIGHTNESSKEY|app, both off, then screen keys on|$THIRD|HD_STATES=$BK.screen.enabled=0,$BK.backlight.enabled=0 HD_ON=$BK.screen.enabled=1
brightnesskey|brightnesskey/BrightnessKey.x|HD_BRIGHTNESSKEY|app, backlight keys on only|$THIRD|HD_STATES=$BK.screen.enabled=0,$BK.backlight.enabled=1
brightnesskey|brightnesskey/BrightnessKey.x|HD_BRIGHTNESSKEY|SpringBoard, both off, then backlight on|$SB|HD_PREFS=$BK:screenKeysEnabled=0,$BK:backlightKeysEnabled=0 HD_PREFS_ON=$BK:screenKeysEnabled=0,$BK:backlightKeysEnabled=1 HD_POST=$BK/prefsChanged
graveescape|graveescape/GraveEscape.x|HD_GRAVEESCAPE|app, switch off, then on|$THIRD|HD_STATES=$GE.enabled=0 HD_ON=$GE.enabled=1
graveescape|graveescape/GraveEscape.x|HD_GRAVEESCAPE|SpringBoard, switch off, then on|$SB|HD_PREFS=$GE:enabled=0 HD_PREFS_ON=$GE:enabled=1 HD_POST=$GE/prefsChanged
largetitles|macsettings/LargeTitles.x|HD_LARGETITLES|SpringBoard|$SB|HD_STATES=com.besiktasliseba.maclargetitles.state=1
largetitles|macsettings/LargeTitles.x|HD_LARGETITLES|Apple app, switch on|$APPLE|HD_STATES=com.besiktasliseba.maclargetitles.state=1
largetitles|macsettings/LargeTitles.x|HD_LARGETITLES|Apple app, switch off|$APPLE|HD_STATES=com.besiktasliseba.maclargetitles.state=2
largetitles|macsettings/LargeTitles.x|HD_LARGETITLES|third-party app|$THIRD|HD_STATES=com.besiktasliseba.maclargetitles.state=1
appbridge|appbridge/AppBridge.x|HD_APPBRIDGE|SpringBoard|$SB|HD_STATES=
appbridge|appbridge/AppBridge.x|HD_APPBRIDGE|third-party app|$THIRD|HD_STATES=
forcequitmenu|forcequitmenu/ForceQuitMenu.x|HD_FORCEQUITMENU|SpringBoard, switch on|$SB|HD_PREFS=com.besiktasliseba.forcequitmenu:enabled=1
forcequitmenu|forcequitmenu/ForceQuitMenu.x|HD_FORCEQUITMENU|SpringBoard, switch off|$SB|HD_PREFS=com.besiktasliseba.forcequitmenu:enabled=0
macpointer|statusbar/macpointer/MacPointer.x|HD_MACPOINTER|pointeruid, Mac pointer on, then off|$PTR|HD_STATES=$MP.config=1,$MP.orient=1,$MP.hide=0 HD_ON=$MP.config=0 HD_POST=$MP.changed
EOF
)
runall() {   # $1 tree, $2 out folder: every case's output in $2/<n>.out (a case whose part did not build: "BUILD FAILED")
  local tree=$1 o=$2 n=0 part x def name who env built=" "
  mkdir -p "$o"
  while IFS='|' read -r part x def name who env; do
    [ -n "$part" ] || continue; n=$((n + 1))
    case "$built" in *" $part "*) ;; *) build "$tree" "$x" "$def" "$o/b-$part" > "$o/b-$part.txt" 2>&1 || echo "BUILD FAILED" > "$o/b-$part.failed"; built="$built$part ";; esac
    if [ -f "$o/b-$part.failed" ]; then echo "BUILD FAILED" > "$o/$n.out"; continue; fi
    # (the environment: only the case's own names; perl's alarm ends a run that hangs)
    env -i HOME="$HOME" PATH=/usr/bin:/bin $who $env perl -e 'alarm 60; exec @ARGV' "$o/b-$part/t" > "$o/$n.out" 2> "$o/$n.err" || echo "RUN FAILED $?" >> "$o/$n.out"
  done <<< "$CASES"
}
hooks() { awk -v w="$2" '$1 == "hooks" && $2 == w {print $3}' "$1"; }                  # $1 out, $2 start|on: how many
hookhas() { grep -c "^hook $2 .*$3" "$1"; }                                              # $1 out, $2 when, $3 pattern: how many match
readv() { awk -v n="$2" -v k="$3" '$1 == "read" && $2 == n {c++; if (c == k) {print $3 " " $4}}' "$1"; }   # $1 out, $2 name, $3 1st|2nd: value msgs
table() {   # $1 out folder: one line per case
  local o=$1 n=0 part x def name who env f
  printf '%-14s %-44s %6s %6s  %s\n' part case start on reads
  while IFS='|' read -r part x def name who env; do
    [ -n "$part" ] || continue; n=$((n + 1)); f="$o/$n.out"
    if grep -q "FAILED" "$f"; then printf '%-14s %-44s %s\n' "$part" "$name" "$(head -1 "$f")"; continue; fi
    printf '%-14s %-44s %6s %6s  %s\n' "$part" "$name" "$(hooks "$f" start)" "$(hooks "$f" on)" "$(awk '$1 == "read" {printf "%s=%s(%s msg) ", $2, $3, $4}' "$f")"
  done <<< "$CASES"
}

if [ -n "$MEASURE" ]; then runall "$T" "$W/m"; table "$W/m"; exit 0; fi

checks() {   # $1 out folder, $2 quiet: the number of failed checks
  local o=$1 q=$2 f=0
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; f=$((f + 1)); }
  c() { if eval "$2"; then ok "$1"; else no "$1"; fi; }
  local O1=$o/1.out O2=$o/2.out O3=$o/3.out O4=$o/4.out O5=$o/5.out O6=$o/6.out O7=$o/7.out O8=$o/8.out O9=$o/9.out O10=$o/10.out O11=$o/11.out
  local O12=$o/12.out O13=$o/13.out O14=$o/14.out O15=$o/15.out O16=$o/16.out O17=$o/17.out
  # TabMute
  c "TabMute, app, off: no UIApplication hook" '[ "$(hookhas $O1 start UIApplication)" = 0 ]'
  c "TabMute, app, turned on: its UIApplication hook in at once" '[ "$(hookhas $O1 on "UIApplication sendEvent:")" = 1 ]'
  c "TabMute, app: the switch read sends no message (on and off)" '[ "$(readv $O1 TabMuteSwitchedOff 1)" = "1 0.000" ] && [ "$(readv $O1 TabMuteSwitchedOff 2)" = "0 0.000" ]'
  c "TabMute, app, on at start: hooked from the start" '[ "$(hookhas $O2 start "UIApplication sendEvent:")" = 1 ] && [ "$(readv $O2 TabMuteSwitchedOff 1)" = "0 0.000" ]'
  c "TabMute, SpringBoard, off: its volume/ringer hooks, no UIApplication hook" '[ "$(hookhas $O3 start "setRingerMuted:")" -ge 1 ] && [ "$(hookhas $O3 start UIApplication)" = 0 ]'
  c "TabMute, SpringBoard, turned on in Settings: UIApplication hook in, read without a message" '[ "$(hookhas $O3 on "UIApplication sendEvent:")" = 1 ] && [ "$(readv $O3 TabMuteSwitchedOff 2)" = "0 0.000" ]'
  # BrightnessKey
  c "BrightnessKey, app, both off: no hook" '[ "$(hooks $O4 start)" = 0 ]'
  c "BrightnessKey, app, screen keys turned on: its UIApplication hook in at once" '[ "$(hookhas $O4 on "UIApplication sendEvent:")" = 1 ] && [ "$(readv $O4 ScreenKeysOff 2)" = "0 0.000" ]'
  c "BrightnessKey, app, backlight keys only: no hook (SpringBoard's keys)" '[ "$(hooks $O5 start)" = 0 ]'
  c "BrightnessKey, SpringBoard, both off: no UIApplication hook" '[ "$(hookhas $O6 start UIApplication)" = 0 ]'
  c "BrightnessKey, SpringBoard, backlight turned on: hook in, reads without a message" '[ "$(hookhas $O6 on "UIApplication sendEvent:")" = 1 ] && [ "$(readv $O6 BacklightKeysOff 2)" = "0 0.000" ] && [ "$(readv $O6 ScreenKeysOff 2)" = "1 0.000" ]'
  # GraveEscape
  c "GraveEscape, app, off: no hook" '[ "$(hooks $O7 start)" = 0 ]'
  c "GraveEscape, app, turned on: the key getters, never UIResponder" '[ "$(hookhas $O7 on "UIKey ")" -ge 1 ] && [ "$(hookhas $O7 on UIPhysicalKeyboardEvent)" -ge 1 ] && [ "$(hookhas $O7 on UIResponder)" = 0 ]'
  c "GraveEscape, SpringBoard, off: no hook" '[ "$(hooks $O8 start)" = 0 ]'
  c "GraveEscape, SpringBoard, turned on: the getters and its Dock-menu Escape (UIResponder)" '[ "$(hookhas $O8 on "UIKey ")" -ge 1 ] && [ "$(hookhas $O8 on "UIResponder pressesBegan:withEvent:")" = 1 ]'
  # LargeTitles
  c "LargeTitles, SpringBoard: no hook (publishes the switch only)" '[ "$(hooks $O9 start)" = 0 ]'
  c "LargeTitles, Apple app, on: its three hooks" '[ "$(hooks $O10 start)" = 3 ] && [ "$(readv $O10 DMIsStockApp 1)" = "1 0.000" ]'
  c "LargeTitles, Apple app, off: no hook" '[ "$(hooks $O11 start)" = 0 ]'
  c "LargeTitles, third-party app: no hook" '[ "$(hooks $O12 start)" = 0 ]'
  # AppBridge
  c "AppBridge, SpringBoard: no UIApplication hook (sendEvent:, handleKeyUIEvent:)" '[ "$(hookhas $O13 start UIApplication)" = 0 ]'
  c "AppBridge, app: its touch and key hooks as before" '[ "$(hookhas $O14 start "UIApplication sendEvent:")" = 1 ] && [ "$(hookhas $O14 start "UIApplication handleKeyUIEvent:")" = 1 ]'
  # ForceQuitMenu
  c "Force Quit, on: a Force Quit action is red" '[ "$(readv $O15 ForceQuitTitledActionRed 1)" = "1 0" ]'
  c "Force Quit, off: an action titled Force Quit is left as it is" '[ "$(readv $O16 ForceQuitTitledActionRed 1)" = "0 0" ]'
  # MacPointer
  c "MacPointer: SpringBoard's three states read without a message" '[ "$(readv $O17 MPStateConfig 1)" = "1 0.000" ] && [ "$(readv $O17 MPStateOrient 1)" = "1 0.000" ] && [ "$(readv $O17 MPStateHide 1)" = "0 0.000" ]'
  c "MacPointer: MPEnabled without a message" '[ "$(readv $O17 MPEnabled 1)" = "1 0.000" ]'
  c "MacPointer: a change SpringBoard posts is followed (config 1 -> 0, the pointer off)" '[ "$(readv $O17 MPStateConfig 2)" = "0 0.000" ] && [ "$(readv $O17 MPEnabled 2)" = "0 0.000" ]'
  for n in $(seq 1 17); do grep -q "FAILED" "$o/$n.out" && no "case $n: $(head -1 "$o/$n.out")"; done
  return $f
}

echo "== the parts on the Mac (Mac Catalyst), as SpringBoard, apps and pointeruid"
runall "$T" "$W/real"
table "$W/real"
echo "-- checks"
checks "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-hookdiet: all pass" || echo "test-hookdiet: FAILED ($rc)"

if [ -z "$HOOKDIET_TREE" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 file (relative), $3 perl expression (-0: the whole file)
    local d="$W/m$((++k))"
    mkdir -p "$d/tree"; cp -R ../common ../appbridge ../tabmute ../brightnesskey ../graveescape ../forcequitmenu "$d/tree/"
    mkdir -p "$d/tree/macsettings" "$d/tree/statusbar"; cp ../macsettings/LargeTitles.x "$d/tree/macsettings/"; cp -R ../statusbar/macpointer "$d/tree/statusbar/"; cp ../statusbar/*.h "$d/tree/statusbar/"
    perl -0pi -e "$3" "$d/tree/$2"
    cmp -s "$d/tree/$2" "../$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    runall "$d/tree" "$d/o" > /dev/null 2>&1
    checks "$d/o" q; local n=$?
    if [ $n -gt 0 ]; then echo "PASS  caught: $1 ($n)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "AppBridge hooks SpringBoard again" appbridge/AppBridge.x 's/BOOL hooks = !MABInSpringBoard\(\);/BOOL hooks = YES;/'
  mtf "GraveEscape's UIResponder hook in every process" graveescape/GraveEscape.x 's/if \(inSpringBoard\(\)\) %init\(GESpringBoard\);/%init(GESpringBoard);/'
  mtf "GraveEscape hooks with its switch off" graveescape/GraveEscape.x 's/static void GEFollowSwitch\(void\) \{\n/static void GEFollowSwitch(void) { gEnabled = YES;\n/'
  mtf "LargeTitles hooks every process" macsettings/LargeTitles.x 's/    if \(!DMIsStockApp\(\)\) return;   \/\/ \(/    \/\/ (/'
  mtf "TabMute hooks with its switch off" tabmute/TabMute.x 's/if \(on && !gTMKeysIn\)/if (!gTMKeysIn)/'
  mtf "TabMute's switch read from notifyd at each key" tabmute/TabMute.x 's/return MSBDNotifyWordLive\(&gTMSwitch\) != 1;/uint64_t s = 0; notify_get_state(gTMSwitch.token, &s); return s != 1;/'
  mtf "BrightnessKey hooks with its switches off" brightnesskey/BrightnessKey.x 's/if \(want && !gBKKeysIn\)/if (!gBKKeysIn)/'
  mtf "MacPointer's states read from notifyd at each use" statusbar/macpointer/MacPointer.x 's/static uint64_t MPState\(int token\) \{/static uint64_t MPState(int token) { if (token) { uint64_t v = 0; notify_get_state(token, &v); return v; }/'
  mtf "MacPointer's states not read again at SpringBoard's note" statusbar/macpointer/MacPointer.x 's/\^\(int t\) \{ MPReadWords\(\); /^(int t) { /'
  mtf "Force Quit's red look on any action so titled, switch off" forcequitmenu/ForceQuitMenu.x 's/if \(gEnabled && \[self.title isEqualToString:kForceQuitTitle\]\)/if ([self.title isEqualToString:kForceQuitTitle])/'
fi
[ $rc = 0 ] && echo "test-hookdiet: ALL PASSED" || echo "test-hookdiet: FAILED"
exit $rc
