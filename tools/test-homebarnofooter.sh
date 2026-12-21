#!/bin/bash
# Mac test (370, KT 18 Dec: "The text under homebar is incredibly out of place. We need to remove it."): Settings' main list puts NO text of
# ours on Apple's block with Bluetooth, SSH and Home Bar. The 1.9.0.1 footer (304b, "With Stage Manager, iPadOS shows the home bar only for a
# window in full screen.") is gone whole: no rule header, no writer, no reader; the Home Bar switch and the SSH row are as they were before it.
# Fails on a tree that still puts a footer there (1.9.0.1). Optional argument: the tree to check (default: this one).
set -u
cd "$(dirname "$0")"
T=${1:-..}
M=$T/macsettings/MacSettings.x
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
[ -f "$M" ] || { echo "FAIL  no $M"; exit 1; }
check "N1 the main list never writes a footer: no footerText in MacSettings.x (Apple's groups keep their own text, or none)" \
  "[ \$(grep -c 'footerText' '$M') -eq 0 ]"
check "N2 no footer rule left: common/HomeBarFooter.h and its old test are gone" \
  "[ ! -e '$T/common/HomeBarFooter.h' ] && [ ! -e '$T/tools/test-homebarfooter.m' ] && [ ! -e '$T/tools/test-homebarfooter.sh' ]"
check "N3 the sentence is nowhere in the tweak's sources" \
  "! grep -rqs --include='*.x' --include='*.xm' --include='*.m' --include='*.h' --include='*.plist' --include='*.strings' 'home bar only for a window' '$T/macsettings' '$T/common' '$T/statusbar' '$T/layout'"
check "N4 no footer helper is called from the list's hand-out" \
  "! fn '- (NSMutableArray *)specifiers {' '$M' | grep -qi 'footer'"
check "N5 the Home Bar switch is unchanged: only where a pill exists, right after SSH, its own id and icon" \
  "fn '- (NSMutableArray *)specifiers {' '$M' | grep -q 'if (HBPillState() != 1) {' && fn '- (NSMutableArray *)specifiers {' '$M' | grep -q '\[hb setIdentifier:kHomeBarSwitchID\];' && fn '- (NSMutableArray *)specifiers {' '$M' | grep -q '\[hb setProperty:HomeBarIcon() forKey:@\"iconImage\"\];' && fn '- (NSMutableArray *)specifiers {' '$M' | grep -q '\[specs insertObject:hb atIndex:next++\];'"
check "N6 the SSH row is unchanged: only with OpenSSH installed, right after Bluetooth" \
  "fn '- (NSMutableArray *)specifiers {' '$M' | grep -q 'NSUInteger next = bluetooth + 1;' && fn '- (NSMutableArray *)specifiers {' '$M' | grep -q 'if (sshInstalled) {' && fn '- (NSMutableArray *)specifiers {' '$M' | grep -q '\[specs insertObject:sw atIndex:next++\];'"
[ $fails = 0 ] && echo "test-homebarnofooter: all pass" || { echo "test-homebarnofooter: FAILED"; exit 1; }
