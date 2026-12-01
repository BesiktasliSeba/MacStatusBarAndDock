#!/bin/bash
# Mac test (1.8.9 RC 2, KT 26 Nov: Settings crashed opening Status Bar > Mac Lock Screen): every settings page we ship has each specifier key
# in the type iPadOS's Preferences reads it as (test-prefsplisttypes.py says which and how it was measured on 15.6.1, 16.7.7, 17.5.1, 18.5),
# names cells, classes and methods that exist, and our code sets no literal of the wrong type on a specifier. It fails on RC 1's
# MacLockScreen.plist (autoCaps <integer>0</integer>) and on each kind of mistake below.
set -e
cd "$(dirname "$0")/.."
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
SRC="statusbar/macstatusbarprefs dock/dockmagnificationprefs common"
T="python3 -I tools/test-prefsplisttypes.py $SRC --"
# every plist we ship that is a settings page (a root dictionary with items), wherever it is: a new page is checked without being listed here
find . \( -path ./tools -o -path ./packages -o -path ./third_party -o -name .theos -o -path ./.git \) -prune -o -name '*.plist' -print | sort > "$W/all"
: > "$W/pages"
while read -r f; do
  plutil -convert json -o - "$f" 2>/dev/null | python3 -I -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if isinstance(d, dict) and isinstance(d.get("items"), list) else 1)' && echo "$f" >> "$W/pages"
done < "$W/all"
check "the settings pages are found by what they are: the five Status Bar bundle pages and the Dock page (and any new one)" \
  "grep -q 'macstatusbarprefs/Resources/MacLockScreen.plist' $W/pages && grep -q 'dockmagnificationprefs/Resources/Root.plist' $W/pages && [ \$(wc -l < $W/pages) -ge 6 ]"
check "every settings page we ship: each key in the type Preferences reads it as, real cells, classes and methods (iPadOS 15-18)" \
  "$T \$(cat $W/pages)"
check "our code that makes or changes specifiers (the pages, the Settings rows, the search) sets no literal of the wrong type on a key" \
  "python3 -I tools/test-prefsplisttypes.py --code \$(find statusbar/macstatusbarprefs dock/dockmagnificationprefs statusbar/macstatusbarsettings dock/dockmagnificationsettings macsettings common \\( -name '*.m' -o -name '*.x' -o -name '*.xm' -o -name '*.h' \\) | sort)"
check "  ... and Mac Lock Screen's Name field asks for no capitals as a string (None), with autocorrection off" \
  "plutil -convert json -o - statusbar/macstatusbarprefs/Resources/MacLockScreen.plist | python3 -I -c 'import json,sys; it=[x for x in json.load(sys.stdin)[\"items\"] if x.get(\"id\")==\"MLS_NAME\"]; sys.exit(0 if len(it)==1 and it[0].get(\"autoCaps\")==\"None\" and it[0].get(\"noAutoCorrect\") is True and it[0].get(\"cell\")==\"PSEditTextCell\" else 1)'"

# made to fail: RC 1's plist, and one mistake of each kind in a copy of the real page
M=statusbar/macstatusbarprefs/Resources/MacLockScreen.plist
plutil -convert xml1 -o "$W/rc1.plist" "$M"
perl -0pi -e 's#(<key>autoCaps</key>\s*)<string>None</string>#${1}<integer>0</integer>#' "$W/rc1.plist"
check "made to fail: 1.8.9 RC 1's MacLockScreen.plist (autoCaps <integer>0</integer>) is caught, at the Name field" \
  "! $T $W/rc1.plist > $W/rc1.out && grep -q 'MLS_NAME): autoCaps is int, not a string (Preferences throws while the page loads)' $W/rc1.out"
if git cat-file -e 2bb83a521391540a880ea327fc353fd78ccd6137:$M 2>/dev/null; then
  git show 2bb83a521391540a880ea327fc353fd78ccd6137:$M > "$W/rc1git.plist"
  check "  ... the very file RC 1 shipped (2bb83a52, from git)" "! $T $W/rc1git.plist > $W/rc1git.out && grep -q 'autoCaps is int' $W/rc1git.out"
fi
bad() {   # bad <name> <python that changes it (the Name field: n, the items: items)> <the line it must print>
  plutil -convert json -o - "$M" | python3 -I -c "
import json, plistlib, sys
d = json.load(sys.stdin); items = d['items']; n = [x for x in items if x.get('id') == 'MLS_NAME'][0]
$2
plistlib.dump(d, open(sys.argv[1], 'wb'))" "$W/$1.plist"
  check "made to fail: $1" "! $T $W/$1.plist > $W/$1.out && grep -q -F \"$3\" $W/$1.out"
}
bad keyboard-number "n['keyboard'] = 2" "keyboard is int, not a string (Preferences throws"
bad cell-number "n['cell'] = 8" "cell is int, not a string"
bad autocaps-capital "n['autoCaps'] = 'Words'" "autoCaps 'Words' is read as no capitals"
bad keyboard-capital "n['keyboard'] = 'Numbers'" "keyboard 'Numbers' gives the plain keyboard"
bad isip-array "n['isIP'] = ['x']" "isIP is list, not <true/> / <false/>"
bad label-number "n['label'] = 3" "label is int, not a string"
bad unknown-key "n['autoCorrect'] = False" "key autoCorrect is not in this test's list"
bad text-default "n['default'] = 0" "a text field's default is int, not a string"
bad cell-unknown "n['cell'] = 'PSEditCell'" "cell 'PSEditCell' is not one of Preferences' cell types"
bad no-class "[x for x in items if x.get('id') == 'MLS_CLOCK'][0]['detail'] = 'MSBNoSuchController'" "detail MSBNoSuchController is no class of our pages"
bad no-method "[x for x in items if x.get('id') == 'MLS_PICK'][0]['action'] = 'msb_noSuchPicker:'" "action msb_noSuchPicker: is no method of our pages"
bad titles-count "[x for x in items if x.get('id') == 'MLS_CLOCK'][0]['validTitles'].append('Extra')" "validValues but"
bad values-string "[x for x in items if x.get('id') == 'MLS_CLOCK'][0]['validValues'] = 'mac'" "validValues is not an array of plain values"
bad list-default "c = [x for x in items if x.get('id') == 'MLS_CLOCK'][0]; c['default'] = 'nosuch'" "default 'nosuch' is not one of its validValues"
bad switch-default "[x for x in items if x.get('cell') == 'PSSwitchCell'][0]['default'] = 1" "a switch's default is int, not <true/> / <false/>"
bad altlist-custom-get "items.append({'cell': 'PSLinkCell', 'id': 'BAD_ATL', 'label': 'Apps', 'defaults': 'com.besiktasliseba.macstatusbar', 'key': 'k', 'detail': 'ATLApplicationListMultiSelectionController', 'get': 'msb_jetsamRowReason:'})" "ATLApplicationListMultiSelectionController calls performGetter expecting an NSArray"
printf '%s\n' '[sp setProperty:@0 forKey:@"autoCaps"];' '[sp setProperty:@"YES" forKey:@"enabled"];' '[sp setProperty:@YES forKey:@"enabled"];' > "$W/c.m"
check "made to fail: code setting @0 as autoCaps and @\"YES\" as enabled (2 lines; @YES as enabled is right)" \
  "! python3 -I tools/test-prefsplisttypes.py --code $W/c.m > $W/c.out && [ \$(wc -l < $W/c.out) = 2 ] && grep -q 'c.m:1: autoCaps set to @0' $W/c.out && grep -q 'c.m:2: enabled set to the string' $W/c.out"

# 1.8.9.3: the contracts of our getters and setters (1.8.9.2's first test build: Allowed Apps' getter, declared (id), answered @"None" /
# "%lu Selected" to AltList's multiple selection, which sends the answer -count: Settings crashed) and prefs: links sent with openURL: from
# inside Settings (More in Optimize Performance did nothing). A page of the test's own, with a class of its own: each wrong one is caught,
# each right one passes.
mkdir -p "$W/fx/macstatusbarprefs"
cat > "$W/fx/macstatusbarprefs/Fx.m" <<'OBJC'
@implementation MSBFxController
- (id)fx_count:(PSSpecifier *)spec { NSUInteger n = 0; return n == 0 ? @"None" : [NSString stringWithFormat:@"%lu Selected", (unsigned long)n]; }
- (NSArray *)fx_list:(PSSpecifier *)spec { return @[]; }
- (id)fx_apps:(PSSpecifier *)spec { return [self fx_list:spec] ?: @[]; }
- (BOOL)fx_flag:(PSSpecifier *)spec { return YES; }
- (void)fx_setFlag:(BOOL)on specifier:(PSSpecifier *)spec { }
- (void)fx_setValue:(id)value specifier:(PSSpecifier *)spec { }
- (id)fx_num:(PSSpecifier *)spec { return @(3); }
- (void)fx_open:(PSSpecifier *)spec { NSURL *u = [NSURL URLWithString:@"prefs:root=SIRI"]; [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil]; }
- (void)fx_openPushed:(PSSpecifier *)spec { if (self.navigationController) { [self.navigationController pushViewController:[UIViewController new] animated:YES]; return; } [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"prefs:root=SIRI"] options:@{} completionHandler:nil]; }
- (void)fx_web:(PSSpecifier *)spec { [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://example.com"] options:@{} completionHandler:nil]; }
@end
OBJC
python3 -I -c "
import plistlib, sys
L = 'ATLApplicationListMultiSelectionController'
items = [{'cell': 'PSLinkCell', 'id': 'FX_COUNT', 'label': 'A', 'detail': L, 'get': 'fx_count:'},
         {'cell': 'PSLinkCell', 'id': 'FX_LIST', 'label': 'B', 'detail': L, 'get': 'fx_list:'},
         {'cell': 'PSLinkCell', 'id': 'FX_APPS', 'label': 'C', 'detail': L, 'get': 'fx_apps:'},
         {'cell': 'PSSwitchCell', 'id': 'FX_FLAG', 'label': 'D', 'get': 'fx_flag:', 'set': 'fx_setFlag:specifier:'},
         {'cell': 'PSSwitchCell', 'id': 'FX_OK', 'label': 'E', 'get': 'fx_num:', 'set': 'fx_setValue:specifier:'},
         {'cell': 'PSEditTextCell', 'id': 'FX_TEXT', 'label': 'F', 'get': 'fx_num:', 'set': 'fx_setValue:specifier:'}]
plistlib.dump({'title': 'Fx', 'items': items}, open(sys.argv[1], 'wb'))" "$W/fx.plist"
python3 -I tools/test-prefsplisttypes.py $SRC "$W/fx" -- "$W/fx.plist" > "$W/fx.out" || :
check "made to fail: a getter answering a string to AltList's multiple selection (1.8.9.2's Allowed Apps, an (id) getter, both sides of its ?:)" \
  "grep -q 'FX_COUNT): get fx_count: (-\[MSBFxController fx_count:\], Fx.m:2) can answer string; detail=ATLApplicationListMultiSelectionController needs array' $W/fx.out"
check "made to fail: a switch's getter returning BOOL, and its setter taking BOOL (Preferences passes objects both ways)" \
  "grep -q 'FX_FLAG): get fx_flag: (-\[MSBFxController fx_flag:\], Fx.m:5) returns BOOL' $W/fx.out && grep -q 'FX_FLAG): set fx_setFlag:specifier: (-\[MSBFxController fx_setFlag:specifier:\], Fx.m:6) takes BOOL' $W/fx.out"
check "made to fail: a text field's getter answering a number" \
  "grep -q 'FX_TEXT): get fx_num: (-\[MSBFxController fx_num:\], Fx.m:8) can answer number; cell=PSEditTextCell needs string' $W/fx.out"
check "  ... and nothing else of these contracts: an array getter, an (id) getter answering an array, a switch read from a number, object setters pass" \
  "[ \$(grep -c 'can answer\|) returns \|) takes ' $W/fx.out) = 4 ] && ! grep 'FX_LIST\|FX_APPS\|FX_OK' $W/fx.out | grep -q 'can answer\|) returns \|) takes '"
python3 -I tools/test-prefsplisttypes.py --code "$W/fx/macstatusbarprefs/Fx.m" > "$W/fxl.out" || :
check "made to fail: a prefs: link sent with openURL: from inside Settings (1.8.9.2's More in Optimize Performance), and only that one (the page pushed first, a web link: pass)" \
  "[ \$(wc -l < $W/fxl.out) = 1 ] && grep -q 'Fx.m:9: a prefs: link sent with openURL: from inside Settings' $W/fxl.out"
exit $fails
