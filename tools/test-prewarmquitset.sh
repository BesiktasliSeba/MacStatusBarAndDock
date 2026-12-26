#!/bin/bash
# Mac test of the quit set's file (common/PrewarmQuitSet.h, test-prewarmquitset.m): SpringBoard's write read back as dasd reads it, damaged files,
# and the file stamp that has the set read again when the file changed (iPad 2, palera1n, 29 Oct). 1.7.1: the file is also the block's switch --
# dasd decides from it alone (no notify state SpringBoard publishes at its start: a dasd started before that let its first prewarms through), and
# the loader removes it in a SpringBoard without the status bar part; checked below in the code as built.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
clang -O2 -Wall -Wno-unused-function -fobjc-arc -framework Foundation -o "$W/tpq" test-prewarmquitset.m
"$W/tpq"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
# the loader is plain C: the header gives it the path, and only the path
printf '#include "%s/../common/PrewarmQuitSet.h"\n#include <stdio.h>\nint main(void) { puts(kMSBDPrewarmQuitSetFile); return 0; }\n' "$PWD" > "$W/c.c"
check "the header in plain C (the loader): the same path, nothing of Foundation" \
  "clang -x c -Wall -Werror -o '$W/c' '$W/c.c' && [ \"\$('$W/c')\" = /var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-PrewarmQuitSet.plist ]"
check "dasd: no notify state decides any more (no prewarm.enabled, no BlockOn)" \
  "! grep -n 'prewarm.enabled\|BlockOn\|gEnabledToken' ../prewarmblock/PrewarmBlock.x"
check "dasd: refused for an app in the file's set, or for every app while the file says Prewarm Apps is off; the file's absence logged as the block off" \
  "awk '/^static BOOL DMPrewarmRefuses/{f=1} f&&/BOOL quit = QuitSetContains\\(bundleID, &kept, &all\\);/{q=1} q&&/if \\(all\\) \\{/{a=1} a&&/if \\(quit\\) \\{/{print \"ok\"; exit}' ../prewarmblock/PrewarmBlock.x | grep -q ok && grep -q 'block off: no quit set kept' ../prewarmblock/PrewarmBlock.x"
check "dasd: refuseAll is read from the file with the set (only when it changed) and counts only while the file is there (no file: nothing refused)" \
  "awk '/^static BOOL QuitSetContains/{f=1} f&&/gRefuseAll = MSBDPrewarmRefuseAllFromPlist\\(data\\);/{r=1} f&&/\\*all = now.present && gRefuseAll;/{a=1} f&&/^}/{print (r && a) ? \"ok\" : \"no\"; exit}' ../prewarmblock/PrewarmBlock.x | grep -q ok"
check "SpringBoard: the file says refuseAll exactly while Prewarm Apps is off" \
  "grep -q 'NSData \\*d = MSBDPrewarmQuitSetPlist(\\[gPrewarmQuitSet copy\\], !gPrewarmAppsOn);' $W/m07/StatusBar.x && grep -q '^static BOOL gPrewarmAppsOn = YES;' $W/m07/StatusBar.x"
check "SpringBoard: Prewarm Apps read with the other settings (prewarmApps: a boolean stored, else the default for the RAM -- test-prewarmdefault); a change rewrites the file and tells dasd, once the set is loaded" \
  "awk '/^static void DMLoadPrefs\\(void\\) \\{/{f=1} f&&/CFSTR\\(\"prewarmApps\"\\)/{k=1} f&&/int stored = MSBDPrewarmAppsStored\\(pw\\);/{b=1} f&&/DMPrewarmAppsSet\\(MSBDPrewarmAppsOn\\(stored, MSBDPrewarmRAM\\(\\)\\) != 0\\);/{s=1} f&&/^}/{print (k && b && s) ? \"ok\" : \"no\"; exit}' $W/m07/StatusBar.x | grep -q ok && awk '/^static void DMPrewarmAppsSet\\(BOOL on\\)/{f=1} f&&/if \\(!gPrewarmQuitSet\\) return;/{l=1} l&&/DMPrewarmQuitWriteFile\\(\\);/{w=1} w&&/notify_post\\(MSB_PREWARM_CHANGED\\);/{print \"ok\"; exit}' $W/m07/StatusBar.x | grep -q ok"
check "SpringBoard's start: the settings are read before the set's file is written, so the first file already has the switch" \
  "awk '/if \\(!DMCtorSkip\\(\"loadprefs\"\\)\\) \\{ DMLoadPrefs\\(\\);/{l=NR} /^    DMPrewarmQuitLoad\\(\\);/{q=NR} END{print (l && q && l < q) ? \"ok\" : \"no\"}' $W/m07/StatusBar.x | grep -q ok"
check "Settings: Prewarm Apps on Windows & Multitasking: a switch for prewarmApps in our domain, on by default, posting the change SpringBoard reads, in Advanced since 1.8.6 (hidden with the stock status bar: the row's own stockHides)" \
  "plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Windows.plist | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; i=[n for n,x in enumerate(it) if x.get(\"key\")==\"prewarmApps\"]; x=it[i[0]] if len(i)==1 else {}; g=it[i[0]-1] if i else {}; g=dict(g, stockHides=x.get(\"stockHides\")) if g.get(\"id\")==\"ADVANCED_GROUP\" else g; sys.exit(0 if x.get(\"cell\")==\"PSSwitchCell\" and x.get(\"label\")==\"Prewarm Apps\" and x.get(\"default\") is True and x.get(\"defaults\")==\"com.besiktasliseba.macstatusbar\" and x.get(\"PostNotification\")==\"com.besiktasliseba.macstatusbar/prefsChanged\" and g.get(\"cell\")==\"PSGroupCell\" and g.get(\"stockHides\") is True and g.get(\"footerText\") else 1)'"
check "dasd: the file is looked at on every prewarm (its stamp), so a file that went is an empty set at once" \
  "awk '/^static BOOL QuitSetContains/{f=1} f&&/stat\\(kMSBDPrewarmQuitSetFile/{print \"ok\"; exit}' ../prewarmblock/PrewarmBlock.x | grep -q ok"
check "SpringBoard: no notify state published (the file is the switch)" \
  "! grep -n 'prewarm.enabled\|MSB_PREWARM_ENABLED' $W/m07/StatusBar.x"
check "SpringBoard: the file is written at every start of the status bar part, and goes with Use Stock Status Bar" \
  "awk '/^static void DMPrewarmQuitLoad/{f=1} f&&/DMPrewarmQuitWriteFile\\(\\)/{print \"ok\"; exit}' $W/m07/StatusBar.x | grep -q ok && awk '/^static void DMPrewarmBlockOff/{f=1} f&&/unlink\\(kMSBDPrewarmQuitSetFile\\)/{print \"ok\"; exit}' $W/m07/StatusBar.x | grep -q ok && grep -q 'DMPrewarmBlockOff(@\"Use Stock Status Bar\")' $W/m07/StatusBar.x"
check "SpringBoard: Mac Status Bar switched off its old way (tweakEnabled) turns the block off too, before it returns (the file would outlive reboots)" \
  "awk '/if \\(!enabled\\) \\{   \\/\\/ switched off/{f=1} f&&/DMPrewarmBlockOff\\(@\"Mac Status Bar is switched off\"\\)/{ok=1} f&&/return;/{print ok ? \"ok\" : \"no\"; exit}' $W/m07/StatusBar.x | grep -q ok"
check "the loader: the file removed in a SpringBoard whose status bar part did not load (MacStatusBar line only)" \
  "awk '/^#if !MSBD_LINE_DOCK/{f=1} /^#else|^#endif/{f=0} f&&/if \\(\\(kind & kSpringBoard\\) && !coreLoaded\\) \\{ quitSetGone = unlink\\(kMSBDPrewarmQuitSetFile\\) == 0;/{print \"ok\"}' ../loader/Loader.c | grep -q ok"
check "the loader: coreLoaded is set only by a loaded MacStatusBarCore" \
  "grep -q 'if (dlopen(lib, RTLD_NOW)) { loaded++; if (strcmp(kPayloads\\[i\\].name, \"MacStatusBarCore\") == 0) coreLoaded = 1; }' ../loader/Loader.c"
# the postinst's first copy of the file (code review, 30 Oct): only for a SpringBoard that keeps a set -- the helper answers with MSBDPrewarmQuitSetKept
# (tested above) from the switches as SpringBoard reads them
check "the helper: --quit-set-kept answers from tweakEnabled and stockStatusBar of our domain (as mobile) and whether the tweak runs" \
  "awk '/^static BOOL QuitSetKept\\(void\\) \\{/{f=1} f&&/CFPreferencesCopyValue\\(CFSTR\\(\"tweakEnabled\"\\), d, CFSTR\\(\"mobile\"\\)/{e=1} f&&/CFPreferencesCopyValue\\(CFSTR\\(\"stockStatusBar\"\\), d, CFSTR\\(\"mobile\"\\)/{s=1} f&&/MSBDPrewarmQuitSetKept\\(\\(__bridge id\\)e, \\(__bridge id\\)s, TweakMeantToRun\\(\\)\\)/{k=1} f&&/^}/{print (e && s && k) ? \"ok\" : \"no\"; exit}' ../macsettings/sshtoggled/main.m | grep -q ok && grep -q 'CFStringRef d = CFSTR(\"com.besiktasliseba.macstatusbar\");' ../macsettings/sshtoggled/main.m && grep -q 'strcmp(argv\\[1\\], \"--quit-set-kept\") == 0) return MSBDIsIPad() && QuitSetKept() ? 0 : 1;' ../macsettings/sshtoggled/main.m"
check "  ... read the way SpringBoard reads them (tweakEnabled: none or YES on; stockStatusBar: YES on)" \
  "grep -q 'BOOL enabled = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v));' $W/m07/StatusBar.x && awk '/^static BOOL DMStockBarSwitch\\(void\\)/{f=1} f&&/CFSTR\\(\"stockStatusBar\"\\)/{k=1} f&&/BOOL on = v && CFGetTypeID\\(v\\) == CFBooleanGetTypeID\\(\\) && CFBooleanGetValue\\(v\\);/{o=1} f&&/^}/{print (k && o) ? \"ok\" : \"no\"; exit}' $W/m07/StatusBar.x | grep -q ok"
check "the postinst: the first copy (the helper's, --quit-set-copy: as mobile, 1.8.7.5 audit L22) only when the helper says a set is kept, and a file for a SpringBoard that keeps none goes" \
  "awk '/kept=2; \\[ -x \"\\\$H\" \\] && \\{ \"\\\$H\" --quit-set-kept; kept=\\\$\\?; \\}/{a=1} a&&/if \\[ \"\\\$kept\" = 0 \\]; then \"\\\$H\" --quit-set-copy\$/{b=1} b&&/elif \\[ \"\\\$kept\" = 1 \\]; then rm -f \"\\\$QS\"; fi/{print \"ok\"; exit}' ../layout/DEBIAN/postinst | grep -q ok"
# ---- (375) a deleted web app's id does not stay in the prewarm quit set: SpringBoard prunes web app ids the record no longer lists (load and
# publish), the tool drops the id from dasd's file on a removal and asks SpringBoard to republish
check "375 SpringBoard: the quit set drops web app ids the record no longer lists, at its load (persisting to CFPreferences when cleaned) and at every publish" \
  "grep -q '#include \"../common/WebAppRecord.h\"' ../statusbar/MSBDForceQuit.x && grep -q 'MSBDWebAppPrewarmPrune(gPrewarmQuitSet, rec)' ../statusbar/MSBDForceQuit.x \
   && awk '/^static void DMPrewarmQuitPublish\\(void\\) \\{/{f=1} f&&/DMPrewarmQuitPruneWebApps\\(\\);/{print \"ok\"; exit}' ../statusbar/MSBDForceQuit.x | grep -q ok \
   && awk '/^static void DMPrewarmQuitLoad\\(void\\) \\{/{f=1} f&&/if \\(DMPrewarmQuitPruneWebApps\\(\\)\\)/{p=1} f&&p&&/CFPreferencesSetValue/{s=1} f&&s&&/CFPreferencesSynchronize/{print \"ok\"; exit}' ../statusbar/MSBDForceQuit.x | grep -q ok \
   && awk '/^static BOOL DMPrewarmQuitPruneWebApps\\(void\\) \\{/{f=1} f&&/MSBDWebAppRecordRead\\(kMSBDWebAppRecordFile, 0, &why\\)/{print \"ok\"; exit}' ../statusbar/MSBDForceQuit.x | grep -q ok"
check "375 tool: a removal drops the web app id from dasd's quit-set file (a plain file in mobile's Preferences, order and refuseAll kept) and asks SpringBoard to republish it" \
  "grep -q '#include \"../../common/PrewarmQuitSet.h\"' ../webapps/helper/main.m && grep -q 'QuitSetDropWebApps(rec2)' ../webapps/helper/main.m \
   && grep -q 'QuitSetDropWebApps(nil)' ../webapps/helper/main.m && grep -q 'MSBDPrewarmQuitSetPlistDropping' ../webapps/helper/main.m \
   && grep -q 'com.besiktasliseba.macstatusbar.prewarm.republish' ../webapps/helper/main.m"
# the tool's remove on a scratch root (Mac test build, no network): the deleted id goes from the quit-set file, an installed one and other apps stay
CCW="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -Wno-unused-function -DMSBDWA_MACTEST=1 -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -lz"
if $CCW -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/msbdwebapp" ../webapps/helper/main.m > "$W/build.log" 2>&1; then
  if python3 -I - "$W/msbdwebapp" "$W/qsrun" <<'PY'
import os, plistlib, subprocess, sys
BIN, T = sys.argv[1], sys.argv[2]
A, B, OLD = "local.webapp.0123456789abcdef", "local.webapp.fedcba9876543210", "local.webapp.aaaaaaaaaaaaaaaa"
LIB = T + "/var/jb/var/lib/macstatusbaranddock"; APPS = T + "/var/jb/Applications"; PREFS = T + "/var/jb/var/mobile/Library/Preferences"
QL = PREFS + "/MacStatusBarAndDock-PrewarmQuitSet.plist"
def app(i):
    os.makedirs(os.path.join(APPS, i + ".app"), exist_ok=True)
    return {"id": i, "path": "/var/jb/Applications/" + i + ".app", "name": "Test", "engine": "gecko", "engineSource": "own",
            "startURL": "https://example.com/", "scope": ["https://example.com/"], "created": 1700000000}
os.makedirs(LIB, exist_ok=True); os.makedirs(APPS, exist_ok=True); os.makedirs(PREFS, exist_ok=True)
with open(LIB + "/webapps.plist", "wb") as f: plistlib.dump({"version": 1, "apps": [app(A), app(B)], "retired": [OLD]}, f)
os.chmod(LIB + "/webapps.plist", 0o644)
with open(LIB + "/engine-test.plist", "wb") as f: plistlib.dump({"noReynard": True}, f)
with open(QL, "wb") as f: plistlib.dump({"quitSet": ["com.apple.mobilesafari", A, B, OLD, "com.apple.tips"], "refuseAll": True}, f, fmt=plistlib.FMT_XML)
os.chmod(QL, 0o644)
p = subprocess.run([BIN, "remove", A], env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, text=True, timeout=60)
with open(QL, "rb") as f: got = plistlib.load(f)
ok = p.returncode == 0 and p.stdout.strip() == "ok" and got.get("quitSet") == ["com.apple.mobilesafari", B, "com.apple.tips"] and got.get("refuseAll") is True
print(("PASS  " if ok else "FAIL  ") + "375 tool remove: the deleted web app's id (and an older stale one) is dropped from the quit-set file; an installed one, other apps, order and refuseAll stay (%s, %s)" % (p.stdout.strip(), got))
sys.exit(0 if ok else 1)
PY
  then :; else fails=1; fi
else
  echo "FAIL  375: the web app tool does not build ($(tail -1 "$W/build.log"))"; fails=1
fi
[ $fails = 0 ] && echo "test-prewarmquitset: switch wiring checks pass" || { echo "test-prewarmquitset: switch wiring checks FAILED"; exit 1; }
