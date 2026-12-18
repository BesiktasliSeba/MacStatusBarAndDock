#!/bin/bash
# Mac test (305, 1.9.0.1, KT 16-17 Dec: the Status Bar page keeps only status bar things): every row that left the Status Bar page is on its new
# page with the stored value it had -- Finder on Desktop; Diagnostics, Report a Problem and Activity Monitor on Optimize Performance; Esc Ends
# Typing and Mix Audio on Windows & Multitasking; App Menus with the Home Screen rows; the Apple Apps switches on Apple's App Store, Display &
# Brightness and General pages -- under KT's new names, and Fix View to First Page only where the View menu is not (test-settingscleanup.py says
# each check). It fails on 1.9.0 (8fa90063) and on each mistake made below.
set -e
cd "$(dirname "$0")/.."
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
T="python3 -I tools/test-settingscleanup.py"
$T . > "$W/real.out" || :
cat "$W/real.out"
check "every check above passes on this tree" "! grep -q '^FAIL' $W/real.out && [ \$(grep -c '^PASS' $W/real.out) -ge 30 ]"

# made to fail: a copy of the files the checks read, with one mistake each
copy() {   # copy <name>: the files into $W/<name>
  for f in statusbar/macstatusbarprefs/Resources/Root.plist statusbar/macstatusbarprefs/Resources/Desktop.plist statusbar/macstatusbarprefs/Resources/Windows.plist \
           statusbar/macstatusbarprefs/Resources/OptimizePerformance.plist statusbar/macstatusbarprefs/MSBRootListController.m \
           statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m macsettings/AppleAppRows.x macsettings/Makefile common/OwnPageRows.h \
           common/SettingsRoot.h common/MacPointerStatus.h common/LineSwitch.h dock/dockmagnificationsettings/DockSettingsRow.x dock/dockmagnificationprefs/DMRootListController.m \
           statusbar/macstatusbarsettings/StatusBarSettingsRow.x; do
    mkdir -p "$W/$1/$(dirname "$f")"; cp "$f" "$W/$1/$f"
  done
}
bad() {   # bad <name> <python changing the copy (P: its Resources folder)> <the FAIL line it must give>
  copy "$1"
  python3 -I -c "
import plistlib, re, sys, os
T = sys.argv[1]; P = os.path.join(T, 'statusbar/macstatusbarprefs/Resources')
def load(n): return plistlib.load(open(os.path.join(P, n + '.plist'), 'rb'))
def save(n, d): plistlib.dump(d, open(os.path.join(P, n + '.plist'), 'wb'))
def edit(rel, a, b):
    p = os.path.join(T, rel); s = open(p).read(); assert a in s, (rel, a); open(p, 'w').write(s.replace(a, b))
$2" "$W/$1"
  check "made to fail: $1" "! $T $W/$1 > $W/$1.out && grep -q -F \"FAIL  $3\" $W/$1.out"
}
bad finder-back "d = load('Root'); d['items'].append({'cell': 'PSSwitchCell', 'defaults': 'com.besiktasliseba.macstatusbar', 'key': 'finderEnabled', 'label': 'Finder', 'id': 'FINDER', 'default': True}); save('Root', d)" \
  "Status Bar page: Finder, Activity Monitor"
bad default-changed "d = load('Desktop'); [x for x in d['items'] if x.get('id') == 'FINDER_FOLDERS_ON_TOP'][0]['default'] = True; save('Desktop', d)" \
  "Keep Folders on Top: on Desktop in FINDER_GROUP"
bad key-renamed "d = load('Windows'); [x for x in d['items'] if x.get('key') == 'mixAudio'][0]['key'] = 'mixAudioBetweenApps'; save('Windows', d)" \
  "Mix Audio Between Apps: on Windows in Multitasking"
bad report-stock "d = load('OptimizePerformance'); [x for x in d['items'] if x.get('id') == 'REPORT_GROUP'][0]['stockHides'] = True; save('OptimizePerformance', d)" \
  "Optimize Performance: Diagnostics and Activity Monitor are hidden"
bad old-name "d = load('Root'); [x for x in d['items'] if x.get('id') == 'SPOTLIGHT_TWEAK_SETTINGS'][0]['label'] = 'Tweak Settings'; save('Root', d)" \
  "Spotlight's Tweak Settings is called Tweak Settings Pages"
bad code-default "edit('macsettings/AppleAppRows.x', '@\"sidebarTweaks\", NO', '@\"sidebarTweaks\", YES')" \
  "Show Tweak Settings in Search: made in macsettings/AppleAppRows.x"
bad app-menus-hidden "edit('dock/dockmagnificationprefs/DMRootListController.m', '[self msbd_hideRowsWhenLineOff:specs ', '[self msbd_hideRowsWhenLineOff:[specs copy] ')" \
  "App Menus on our Dock page on 17/18 stays while MacDock is off"
bad dock-not-rebuilt "edit('common/LineSwitch.h', ' && ![[(PSSpecifier *)all[i] propertyForKey:@\"msbdKeptWhenLineOff\"] boolValue]', '')" \
  "  ... and turning MacDock back on still rebuilds the page"
bad link-order "edit('statusbar/macstatusbarprefs/MSBRootListController.m', 'afterGoMenu(_specifiers, @\"WINDOWS_LINK_GROUP\")', 'afterGoMenu(_specifiers, nil)')" \
  "Status Bar page: where the main list lacks them"
bad unfilled-list "edit('macsettings/AppleAppRows.x', '    if (!specs.count) return;', '')" \
  "  ... and puts nothing into a list the page has not filled in yet"
bad not-built "edit('macsettings/Makefile', ' AppleAppRows.x', '')" "macsettings: AppleAppRows.x is built into MacSettings"
bad keyboard-esc-footer "d = load('Root'); [x for x in d['items'] if x.get('label') == 'Keyboard'][0]['footerText'] = 'Esc puts away the text cursor.'; save('Root', d)" \
  "  ... the Keyboard group's footer is about the Keyboard button now"
bad outside-link-not-moved "edit('statusbar/macstatusbarsettings/StatusBarSettingsRow.x', '            %init(MovedRowLinks);', '')" \
  "links: a link from outside to a moved row is moved by Settings' URL handler itself"
bad outside-link-open-entry "edit('statusbar/macstatusbarsettings/StatusBarSettingsRow.x', '    %orig(MovedRowLink(url, @\"open\"));', '    %orig;')" \
  "links: a link from outside to a moved row is moved by Settings' URL handler itself"
bad outside-link-manager "edit('statusbar/macstatusbarsettings/StatusBarSettingsRow.x', '    %orig(MovedRowLink(url, @\"manager\"), animated, fromSearch, completion);', '    %orig;')" \
  "links: Settings' URL manager moves a link to a moved row too"
exit $fails
