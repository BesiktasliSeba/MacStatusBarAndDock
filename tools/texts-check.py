#!/usr/bin/env python3
# texts-check.py [TREE] : the texts of our Settings pages against texts/zh-Hans.tsv, by reading only (tools/test-texts.sh). Exit 1 and one line for each:
#   NO LINE     a text the pages ask for (TX, TXN, TXC, TXC8, a plist) has no line in the file: nobody could translate it
#   BARE        a text goes to a row, a title, an alert or a button without TX( ): it would stay English
#   ELSEWHERE   the switch that turns the lookup on is in a part that SpringBoard or an app loads
#   TWO NAMES   a row made in code whose translation is that of several English texts, and the one looked back is not the row's: the crash guard's record
#               and the search by the English name would go by a wrong one. TXKEEPNAME(row, @"...") says it (a button and a link on a page are never asked)
#   STORED      a translated text goes into a preference, a file, the crash guard's record or a comparison
import glob
import os
import plistlib
import re
import sys

T = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = "statusbar/macstatusbarprefs/"
PARTS = {"macsettings/Makefile", P + "Makefile", "statusbar/macstatusbarsettings/Makefile", "dock/dockmagnificationprefs/Makefile", "dock/dockmagnificationsettings/Makefile"}
FILES = sorted(glob.glob(os.path.join(T, P, "*.m"))) + [os.path.join(T, x) for x in (
    "macsettings/CustomShortcuts.x", "macsettings/KeyboardSettings.x", "macsettings/PointerSettings.x", "macsettings/BatteryHealth.x", "macsettings/BatteryUse.x",
    "macsettings/StorageItems.x", "macsettings/StorageDrives.m", "macsettings/AppleAppRows.x", "macsettings/AppleGroups18.x", "macsettings/MacSettings.x",
    "macsettings/SidebarSearch.x", "macsettings/SidebarGroups.x", "macsettings/TweakSearch.x", "dock/dockmagnificationprefs/DMRootListController.m",
    "dock/dockmagnificationsettings/DockSettingsRow.x", "statusbar/macstatusbarsettings/StatusBarSettingsRow.x", "statusbar/macstatusbarsettings/SidebarRows18.x")]
# names stay as they are in every language, and a row that no release shows
NAMES = {"MacStatusBar", "BigSurCenter", "Destra", "MilkyWay4", "Zetsu", "Aerial", "iPadOS", "iPad", "Safari", "KeyPilot", "MacMemoryMonitor", "Jikan", "Poyrik", "Reynard",
         "PreferenceLoader for iOS 27", "Install Anyway", "Install Anyway: Finder can also install an app made for a newer iPadOS or for another iPad model, after asking you. It may not open."}
LIT = r'@"((?:[^"\\]|\\.)*)"(?:\s*@?"((?:[^"\\]|\\.)*)")*'
bad = []


def joined(m):
    return "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', m))


def plain(s):
    s = re.sub(r"\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), s)
    return s.replace('\\"', '"')


def uncomment(s):   # (// inside a text is none)
    return re.sub(r'("(?:[^"\\\n]|\\.)*")|//[^\n]*', lambda m: m.group(1) or "", s)


keys, back = set(), {}
for line in open(os.path.join(T, "texts", "zh-Hans.tsv"), encoding="utf-8-sig"):
    c = line.rstrip("\r\n").split("\t")
    if len(c) == 7 and not c[0].startswith("#") and c[0] != "id":
        m = re.match(r"^[a-z0-9]{7}-([a-z]+)$", c[0])
        keys.add(c[1] + ("\x1f" + m.group(1) if m and m.group(1) != "other" else ""))
        if c[2] and not (m and m.group(1) != "other"):
            back.setdefault(c[2], []).append(c[1])

asked = {}
for path in FILES + sorted(glob.glob(os.path.join(T, "common", "*.h"))):
    name = os.path.relpath(path, T)
    if name == "common/Texts.h":
        continue
    s = uncomment(open(path, encoding="utf-8").read())
    for m in re.finditer(r'\b(TX|TXN|TXC|TXC8)\((@?"(?:[^"\\]|\\.)*"(?:\s*@?"(?:[^"\\]|\\.)*")*)\s*(?:,\s*@"([a-z]+)")?\)', s):
        asked.setdefault(plain(joined(m.group(2))) + ("\x1f" + m.group(3) if m.group(3) else ""), name)
for path in sorted(glob.glob(os.path.join(T, P, "Resources", "*.plist")) + glob.glob(os.path.join(T, "dock/dockmagnificationprefs/Resources/*.plist"))):
    if path.endswith("Info.plist"):
        continue
    d = plistlib.load(open(path, "rb"))
    texts = [d.get("title")]
    for it in d["items"]:
        texts += [it.get(k) for k in ("label", "footerText", "staticTextMessage", "footerTextNoGroups", "installAnywayText", "placeholder")] + it.get("validTitles", []) + it.get("shortTitles", [])
    for x in texts:
        if isinstance(x, str) and re.search("[A-Za-z]{2}", x):
            asked.setdefault(x.replace("\n", "\\n"), os.path.relpath(path, T))
for k, where in sorted(asked.items()):
    if k not in keys and k not in NAMES and re.search("[A-Za-z]{2}", k):
        bad.append("NO LINE    %s: “%s”" % (where, k.replace("\x1f", " / ")[:140]))

SHOWN = re.compile(r'(?:preferenceSpecifierNamed|groupSpecifierWithName|actionWithTitle|alertControllerWithTitle|message|setTitle|setName|initWithString|title)\s*:\s*' + LIT +
                   r'|(?:\.(?:title|text|name|placeholder|accessibilityLabel)\s*=\s*)' + LIT + r'|setProperty:\s*' + LIT + r'\s*forKey:@"(?:footerText|staticTextMessage|placeholder|label)"')
for path in FILES:
    name = os.path.relpath(path, T)
    for n, line in enumerate(uncomment(open(path, encoding="utf-8").read()).split("\n"), 1):
        for m in SHOWN.finditer(line) if "Log(" not in line and "NoteSwitch(" not in line else ():
            t = plain(joined(m.group(0).split("forKey:")[0]))
            if re.search("[A-Za-z]{2}", t) and t not in NAMES and not t.startswith("https://"):
                bad.append("BARE       %s:%d: “%s”" % (name, n, t[:120]))
        if re.search(r"\bTX[NC8]*\(", line) and re.search(r"(?:isEqualToString:|isEqual:|hasPrefix:|containsString:|NoteSwitch\([^;]*,\s*)TX[C8]*\(|CFPreferencesSet\w+\([^;]*\bTX|writeToFile", line):
            bad.append("STORED     %s:%d: %s" % (name, n, line.strip()[:140]))

first = {e: min(names) for names in back.values() for e in names}   # (Texts.h MSBDTextEnglish: of several, the first in the alphabet)
for path in FILES:
    s = uncomment(open(path, encoding="utf-8").read())
    for m in re.finditer(r'(\w+)\s*=\s*\[PSSpecifier preferenceSpecifierNamed:TX\(@"((?:[^"\\]|\\.)*)"\)', s):
        rest = s[m.end():m.end() + 900]
        cell = re.search(r"\bcell:(\w+)", rest)
        if first.get(m.group(2), m.group(2)) != m.group(2) and (not cell or cell.group(1) not in ("PSButtonCell", "PSLinkCell")) and not re.search(r'TXKEEP(?:NAME|ID)\(%s, @"%s"\)' % (m.group(1), re.escape(m.group(2))), rest):
            bad.append("TWO NAMES  %s: “%s” is looked back as “%s”" % (os.path.relpath(path, T), m.group(2), first[m.group(2)]))

for path in glob.glob(os.path.join(T, "**", "Makefile"), recursive=True):
    name = os.path.relpath(path, T)
    s = open(path, encoding="utf-8", errors="replace").read()
    if "MSBD_TEXTS_CFLAGS" in s and name not in PARTS:
        bad.append("ELSEWHERE  %s turns the translated texts on" % name)
    for target in re.findall(r"^(\w+)_CFLAGS.*MSBD_TEXTS_CFLAGS", s, re.M):
        if target not in ("MacSettings", "MacStatusBarPrefs", "MacStatusBarSettings", "DockMagnificationPrefs", "DockMagnificationSettings"):
            bad.append("ELSEWHERE  %s: %s" % (name, target))
for b in bad:
    print(b)
print("%d texts asked for, %d lines in the file, %d thing(s) to repair" % (len(asked), len(keys), len(bad)))
sys.exit(1 if bad else 0)
