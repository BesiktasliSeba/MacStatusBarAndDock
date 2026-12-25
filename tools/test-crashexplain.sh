#!/bin/bash
# Mac test of common/CrashExplain.h (the guard's explanation, the Report a Problem text, the note about another tweak's crash) with a fake dpkg
# database and the real Settings pages' lists; run once as a supported iPadOS version and once acting as an untested one (17).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); mkdir -p "$W/dpkg/info" "$W/bundles/MacStatusBarPrefs.bundle" "$W/bundles/DockMagnificationPrefs.bundle"
cp ../statusbar/macstatusbarprefs/Resources/Root.plist "$W/bundles/MacStatusBarPrefs.bundle/"
cp ../statusbar/macstatusbarprefs/Resources/Windows.plist "$W/bundles/MacStatusBarPrefs.bundle/"   # (1.6.0: the Windows & Multitasking page, same bundle)
cp ../statusbar/macstatusbarprefs/Resources/Desktop.plist "$W/bundles/MacStatusBarPrefs.bundle/"   # (1.7.5: the Desktop page, same bundle)
cp ../dock/dockmagnificationprefs/Resources/Root.plist "$W/bundles/DockMagnificationPrefs.bundle/"
printf 'Package: com.example.someothertweak\nStatus: install ok installed\nVersion: 2.1\nName: Some Other Tweak\n\nPackage: com.example.aerial\nVersion: 5.0.1\nName: Aerial\n\nPackage: com.besiktasliseba.macstatusbaranddock\nVersion: 1.0.0\nName: MacStatusBar&Dock\n' > "$W/dpkg/status"
printf '/.\n/var/jb/Library/MobileSubstrate/DynamicLibraries/SomeOtherTweak.dylib\n/var/jb/Library/MobileSubstrate/DynamicLibraries/SomeOtherTweak.plist\n' > "$W/dpkg/info/com.example.someothertweak.list"
printf '/.\n/var/jb/Library/MobileSubstrate/DynamicLibraries/Aerial.dylib\n' > "$W/dpkg/info/com.example.aerial.list"
# (the debug build's version state under a name of this run's own: notifyd's states are the whole system's, an iPad's on its test lane)
D="-DDEBUG=1 -DMSBD_GATE_FAKE_STATE=\"com.besiktasliseba.test-crashexplain.fakeversion.$$\" -DMSBD_GUARD_RECORD=\"$W/record.txt\" -DMSBD_GUARD_VERDICTS=\"$W/verdicts.txt\" -DMSBD_DPKG_DIR=\"$W/dpkg\" -DMSBD_PREF_BUNDLES=\"$W/bundles\" -DMSBD_TWEAKNAME_CACHE=\"$W/name.txt\" -DMSBD_CAUSE_FILE=\"$W/causes.txt\""
# (1.8.7.7: CRASHEXPLAIN_COMMON=<folder>: CrashExplain.h and the headers it includes from there -- the code before the fix: its new checks must fail)
C=${CRASHEXPLAIN_COMMON:-$PWD/../common}
# (every text the crash map's rules take for "off" is one the explanation knows)
OFF=$(grep '^static inline BOOL MSBDGuardTextOff(' "$C/CrashExplain.h" || true)
for t in $([ -n "$CRASHEXPLAIN_COMMON" ] || grep '^target ' crashmap-rules.txt | grep -o ' offtext=[^ ]*' | sed 's/.*=//' | tr ',' '\n' | sort -u); do
  case "$OFF" in *"@\"$t\""*) echo "PASS  the text $t is off" ;; *) echo "FAIL  the text $t (crashmap-rules.txt offtext=) is not known as off"; exit 1 ;; esac
done
clang -fobjc-arc -Wall -Wno-unused-function $D -framework Foundation -DMSBD_TEST_EXPLAIN_H="\"$C/CrashExplain.h\"" -o "$W/t" test-crashexplain.m
"$W/t"; rm -f "$W"/*.txt; "$W/t" untested
rm -rf "$W"
