#!/usr/bin/env python3
# test-settingscleanup.py <tree> (from test-settingscleanup.sh): 305 (1.9.0.1, KT 16-17 Dec: "In our status bar settings, its too cluttered and
# there is stuff not related to the status bar"). The Status Bar page keeps only status bar things; every row that left it is on its new page with
# the stored value it had (the same domain, key, default and notification as in 1.9.0's Root.plist, written out below), under the names KT asked
# for. Prints PASS / FAIL per check and exits 1 on any FAIL. Written before the change: every check of a move fails on 1.9.0 (8fa90063).
import os
import plistlib
import re
import sys

TREE = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
RES = os.path.join(TREE, "statusbar/macstatusbarprefs/Resources")
fails = 0


def check(name, ok, why=""):
    global fails
    print(("PASS  " if ok else "FAIL  ") + name + ("" if ok or not why else "  [" + why + "]"))
    if not ok:
        fails = 1


def items(page):
    with open(os.path.join(RES, page + ".plist"), "rb") as f:
        return plistlib.load(f)["items"]


def src(rel):
    p = os.path.join(TREE, rel)
    if not os.path.exists(p):
        return ""
    with open(p, encoding="utf-8", errors="replace") as f:
        return f.read()


def ident(x):   # Settings' identifier of a row: its "id", else its label
    return x.get("id") or x.get("label")


def groups(its):   # [(group dict, [rows])]
    out = []
    for x in its:
        if x.get("cell") == "PSGroupCell":
            out.append((x, []))
        elif out:
            out[-1][1].append(x)
    return out


def stored(x):   # what keeps a row's stored value: where and how it is kept
    return {k: x.get(k) for k in ("defaults", "key", "default", "PostNotification", "cell")}


B = "com.besiktasliseba.macstatusbar"
NOTE = B + "/prefsChanged"
# 1.9.0's rows that leave the Status Bar page (Root.plist at 8fa90063), with what keeps their stored value.
PLIST_MOVES = [   # (label, id or None, defaults, key, default, PostNotification, cell, new page, new group identifier)
    ("Finder", "FINDER", B, "finderEnabled", True, B + ".finder.pref", "PSSwitchCell", "Desktop", "FINDER_GROUP"),
    ("Keep Folders on Top", "FINDER_FOLDERS_ON_TOP", B, "finderFoldersOnTop", False, B + ".finder.pref", "PSSwitchCell", "Desktop", "FINDER_GROUP"),
    ("Show in App Library", "ACTMON_LIBRARY", B, "activityMonitorInLibrary", True, NOTE, "PSSwitchCell", "OptimizePerformance", "ACTMON_GROUP"),
    ("Crash Reporter", "CRASH_REPORTER_ENABLED", B, "crashReporterEnabled", True, NOTE, "PSSwitchCell", "OptimizePerformance", "CRASH_REPORTER_GROUP"),
    ("Recent Crash Reports", "RECENT_CRASH_REPORTS", None, None, None, None, "PSLinkCell", "OptimizePerformance", "CRASH_REPORTER_GROUP"),
    ("Include Background Daemon Crashes", "CRASH_REPORTER_DAEMONS", B, "crashReporterDaemons", False, NOTE, "PSSwitchCell", "OptimizePerformance", "CRASH_REPORTER_GROUP"),
    ("Report a Problem\u2026", "REPORT_PROBLEM", None, None, None, None, "PSButtonCell", "OptimizePerformance", "REPORT_GROUP"),
    ("Esc Ends Typing in Windows", None, B, "escEndsTyping", True, NOTE, "PSSwitchCell", "Windows", "WINDOW_BEHAVIOR_GROUP"),
    ("Mix Audio Between Apps", None, B, "mixAudio", True, NOTE, "PSSwitchCell", "Windows", "Multitasking"),
]
# ... and the rows that go to Apple's pages, made in code there: (label now, id now, defaults, key, default, PostNotification, file)
CODE_MOVES = [
    ("Force Quit in App Menus", "MSBD_FORCE_QUIT_MENU", "com.besiktasliseba.forcequitmenu", "enabled", "YES", "com.besiktasliseba.forcequitmenu/prefsChanged", "dock/dockmagnificationsettings/DockSettingsRow.x"),
    ("App Size in App Menus", "MSBD_APP_SIZE_MENU", "com.besiktasliseba.macappsizemenu", "enabled", "YES", "com.besiktasliseba.macappsizemenu/prefsChanged", "dock/dockmagnificationsettings/DockSettingsRow.x"),
    ("Folder Apps in Folder Menus", "MSBD_FOLDER_APPS_MENU", "com.besiktasliseba.macfoldermenu", "enabled", "YES", "com.besiktasliseba.macfoldermenu/prefsChanged", "dock/dockmagnificationsettings/DockSettingsRow.x"),
    ("Add App to Folder in App Menus", "MSBD_ADD_TO_FOLDER_MENU", "com.besiktasliseba.macaddtofolder", "enabled", "YES", "com.besiktasliseba.macaddtofolder/prefsChanged", "dock/dockmagnificationsettings/DockSettingsRow.x"),
    ("Updates Tab in App Store", "MSBD_APPSTORE_UPDATES_TAB", B, "appStoreUpdatesTab", "YES", NOTE, "macsettings/AppleAppRows.x"),
    ("Hide Large Titles", "MSBD_HIDE_LARGE_TITLES", "com.besiktasliseba.maclargetitles", "enabled", "YES", "com.besiktasliseba.maclargetitles/prefsChanged", "macsettings/AppleAppRows.x"),
    ("Search Field in Settings", "MSBD_SIDEBAR_SEARCH", "com.besiktasliseba.macsettings", "sidebarSearch", "YES", "com.besiktasliseba.macsettings/searchChanged", "macsettings/AppleAppRows.x"),
    ("Show Tweak Settings in Search", "SEARCH_TWEAK_SETTINGS", "com.besiktasliseba.macsettings", "sidebarTweaks", "NO", "com.besiktasliseba.macsettings/searchChanged", "macsettings/AppleAppRows.x"),
]
OLD_LABELS = ["Haptic Touch Menus", "Force Quit in App Menus", "App Size in App Menus", "Folder Apps in Folder Menus", "Add App to Folder in App Menus",
              "Updates Tab in App Store", "Hide Large Titles", "Search Field in Settings", "Include Tweak Settings"]

root = items("Root")
root_keys = {(x.get("defaults"), x.get("key")) for x in root if x.get("key")}
root_ids = {ident(x) for x in root}

# ---- 1. the Status Bar page: only status bar things --------------------------------------------------------------------------------------------
gone = [m for m in PLIST_MOVES if (m[3] and (m[2], m[3]) in root_keys) or (m[1] and m[1] in root_ids)]
check("Status Bar page: Finder, Activity Monitor, Diagnostics, Report a Problem, Esc Ends Typing and Mix Audio are no longer on it", not gone, ", ".join(m[0] for m in gone))
left = [g for g in ("FINDER_GROUP", "ACTMON_GROUP", "CRASH_REPORTER_GROUP", "REPORT_GROUP", "APPLE_APPS_GROUP", "App Menus") if g in root_ids]
check("Status Bar page: none of their groups (App Menus and Apple Apps too)", not left, ", ".join(left))
code_left = [m[0] for m in CODE_MOVES if (m[2], m[3]) in root_keys] + (["Haptic Touch Menus"] if (B, "contextMenuStyle") in root_keys else [])
check("Status Bar page: the App Menus and Apple Apps rows are no longer on it", not code_left, ", ".join(code_left))
keep = ["MSBD_LINE", "STOCK_STYLE", "Show Seconds", "Show Spotlight Search", "SPOTLIGHT_TWEAK_SETTINGS", "SPOTLIGHT_ACTIONS", "MENU_BAR_SIZE",
        "ABOUT_WINDOW_STYLE", "Automatically Hide and Show the Status Bar", "APP_OWN_MENUS", "BANNER_STYLE", "GO_APPS", "Background", "CC_STYLE",
        "Keyboard Button in Status Bar (Experimental)", "SHOW_MUTE_ICON", "WIFI_MENU", "BATTERY_MENU", "BATTERY_TIME_UNTIL_FULL", "BATTERY_INSIDE",
        "AIRPODS_MENU", "LIVE_ACTIVITIES", "LIVE_ACTIVITIES_PAGE"]
missing = [k for k in keep if k not in root_ids]
check("Status Bar page: every status bar row stays (the Keyboard button and Show Mute Icon too)", not missing, ", ".join(missing))
kb = [(g, r) for g, r in groups(root) if any(x.get("key") == "tidyKeyboardPill" for x in r)]
check("  ... the Keyboard group's footer is about the Keyboard button now, not Esc", len(kb) == 1 and "Esc" not in (kb[0][0].get("footerText") or "")
      and "status bar" in (kb[0][0].get("footerText") or ""), repr(kb[0][0].get("footerText") if kb else None))

# ---- 2. the renames -----------------------------------------------------------------------------------------------------------------------------
sp = [x for x in root if x.get("id") == "SPOTLIGHT_TWEAK_SETTINGS"]
check("Spotlight's Tweak Settings is called Tweak Settings Pages, same key and default", len(sp) == 1 and sp[0].get("label") == "Tweak Settings Pages"
      and stored(sp[0]) == {"defaults": B, "key": "spotlightTweakSettings", "default": False, "PostNotification": stored(sp[0])["PostNotification"], "cell": "PSSwitchCell"},
      repr(sp[0] if sp else None))
spg = [g for g, r in groups(root) if g.get("id") == "SPOTLIGHT_GROUP"]
check("  ... and the Spotlight group's footer says what Tweak Settings Pages adds", len(spg) == 1 and "Tweak Settings Pages" in (spg[0].get("footerText") or ""))
aar = src("macsettings/AppleAppRows.x")
check("Include Tweak Settings is called Show Tweak Settings in Search, its footer: Settings search also finds MacStatusBar&Dock's own settings",
      '@"Show Tweak Settings in Search"' in aar and "MacStatusBar&Dock's own settings" in aar)

# ---- 3. every moved row on its new page, its stored value kept ----------------------------------------------------------------------------------
for label, rid, dom, key, dflt, note, cell, page, gid in PLIST_MOVES:
    its = items(page)
    hits = [(g, x) for g, rows in groups(its) for x in rows if (rid and x.get("id") == rid) or (not rid and x.get("key") == key and x.get("defaults") == dom)]
    want = {"defaults": dom, "key": key, "default": dflt, "PostNotification": note, "cell": cell}
    ok = len(hits) == 1 and ident(hits[0][0]) == gid and stored(hits[0][1]) == want and hits[0][1].get("label") == label and hits[0][1].get("id") == rid
    check("%s: on %s in %s, the same domain, key, default, notification and identifier" % (label, page, gid), ok,
          repr([(ident(g), stored(x), x.get("label"), x.get("id")) for g, x in hits]))
desk = items("Desktop")
check("Desktop page: Finder is its first group", bool(desk) and desk[0].get("cell") == "PSGroupCell" and desk[0].get("id") == "FINDER_GROUP")
op = items("OptimizePerformance")
op_groups = {ident(g): (g, r) for g, r in groups(op)}
check("Optimize Performance: Diagnostics and Activity Monitor are hidden with the stock status bar (as on the Status Bar page); Report a Problem never",
      op_groups.get("CRASH_REPORTER_GROUP", ({}, []))[0].get("stockHides") is True and op_groups.get("ACTMON_GROUP", ({}, []))[0].get("stockHides") is True
      and not op_groups.get("REPORT_GROUP", ({}, []))[0].get("stockHides"))
check("  ... one Recent Crash Reports row on the page (the Diagnostics one; the reload group's copy merged into it)",
      sum(1 for x in op if x.get("label") == "Recent Crash Reports") == 1 and not any(x.get("id") == "OP_RECENT_CRASHES" for x in op))
check("  ... Diagnostics keeps its footer", "crash" in (op_groups.get("CRASH_REPORTER_GROUP", ({}, []))[0].get("footerText") or ""))
opc = src("statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m")
check("  ... its controller has Report a Problem's action, and leaves Diagnostics and Activity Monitor out with the stock status bar or MacStatusBar off",
      re.search(r"- \(void\)msb_reportProblem:\(PSSpecifier \*\)", opc) is not None and "MSBDOptPerfBarRowsShown" in opc)
win = items("Windows")
wb = [g for g, r in groups(win) if g.get("id") == "WINDOW_BEHAVIOR_GROUP"]
mt = [g for g, r in groups(win) if g.get("label") == "Multitasking"]
check("Windows & Multitasking: Window Behavior's footer says what Esc Ends Typing in Windows does", len(wb) == 1 and "Esc Ends Typing in Windows:" in (wb[0].get("footerText") or ""))
check("  ... and the page composes that sentence when it builds the footer", '@"escEndsTyping": @"Esc Ends Typing in Windows:' in src("statusbar/macstatusbarprefs/MSBRootListController.m"))
check("  ... Multitasking's footer says what Mix Audio Between Apps does", len(mt) == 1 and "Mix Audio Between Apps" in (mt[0].get("footerText") or ""))

# the rows made in code on Apple's pages (App Menus: Home Screen & Dock / Home Screen & Multitasking on 15/16, our Dock page on 17/18; Apple Apps:
# App Store, Display & Brightness, General)
for label, rid, dom, key, dflt, note, rel in CODE_MOVES:
    s = src(rel)
    pat = r'@"%s",\s*@"%s",\s*@"%s",\s*@"%s",\s*%s\b[^;]*@"%s"' % tuple(re.escape(v) for v in (label, rid, dom, key, dflt, note))
    check("%s: made in %s with the same domain, key, default and notification" % (label, rel), re.search(pat, s) is not None)
dsr = src("dock/dockmagnificationsettings/DockSettingsRow.x")
check("Haptic Touch Menus: made with App Menus, the same domain, key, default (mac) and choices",
      re.search(r'@"Haptic Touch Menus",\s*@"MSBD_HAPTIC_MENUS",\s*@"%s",\s*@"contextMenuStyle",\s*@"mac"' % re.escape(B), dsr) is not None
      and '@[@"mac", @"stock"]' in dsr and '@[@"Mac", @"Stock"]' in dsr)
dmr = src("dock/dockmagnificationprefs/DMRootListController.m")
check("App Menus on our Dock page on 17/18 stays while MacDock is off (put in after the rows below the switch are hidden)",
      "msbdAppMenusSpecifiersForOwnPage" in dsr and dmr.find('NSSelectorFromString(@"msbdAppMenusSpecifiersForOwnPage")') > dmr.find("[self msbd_hideRowsWhenLineOff:specs ") > 0)
ls = src("common/LineSwitch.h")
check("  ... and turning MacDock back on still rebuilds the page (the App Menus rows marked as kept, the line switch's own check passes them by)",
      'setProperty:@YES forKey:@"msbdKeptWhenLineOff"' in dmr and 'propertyForKey:@"msbdKeptWhenLineOff"] boolValue]' in ls)
mk = src("macsettings/Makefile")
check("macsettings: AppleAppRows.x is built into MacSettings", re.search(r"^MacSettings_FILES = .*\bAppleAppRows\.x\b", mk, re.M) is not None)
check("  ... it checks each Apple page before it puts anything in (the class, -specifiers and the insert call's types)", "AARPageOK" in aar and "insertContiguousSpecifiers:atIndex:animated:" in aar)
check("  ... and puts nothing into a list the page has not filled in yet (GitHub #27: an empty list)",
      re.search(r"if \(!\[specs isKindOfClass:\[NSArray class\]\]\) return;\n(?:\s*//[^\n]*\n)*\s*if \(!specs\.count\) return;", aar) is not None)

# ---- 4. Fix View to First Page: only where the View menu is not ---------------------------------------------------------------------------------
own = src("common/OwnPageRows.h")
check("Fix View to First Page: shown only with the stock status bar or Finder off (no View menu), the page and the search by one rule",
      "MSBDFixViewRowShown" in own and "MSBDFixViewRowShown" in src("statusbar/macstatusbarprefs/MSBRootListController.m"))

rlc = src("statusbar/macstatusbarprefs/MSBRootListController.m")
check("Status Bar page: where the main list lacks them, the Desktop, Windows & Multitasking and Web Apps links follow the Go menu group, in the main list's order",
      'afterGoMenu(_specifiers, @"WINDOWS_LINK_GROUP")' in rlc and rlc.count("afterGoMenu(_specifiers, nil)") == 2 and '@"REPORT_GROUP"' not in rlc and 'isEqualToString:@"ACTMON_GROUP"' not in rlc)

# ---- 5. links and words that named the old place ------------------------------------------------------------------------------------------------
sr = src("common/SettingsRoot.h")
check("links: the moved rows are listed for the link mover (Desktop, Windows & Multitasking, Optimize Performance, Apple's pages)",
      all(s in sr for s in ('@"Keep Folders on Top"', '@"Esc Ends Typing in Windows"', '@"Mix Audio Between Apps"', '@"RECENT_CRASH_REPORTS"', '@"Include Tweak Settings"', '@"Haptic Touch Menus"')))
sbr = src("statusbar/macstatusbarsettings/StatusBarSettingsRow.x")
# 356 (the RC 1 pass, 16.7.7: all 7 old links opened the Status Bar page at its top): a link from outside our code reaches Settings' URL handler
# unchanged, so the handler itself moves it -- both of its entries, the one other apps' links take first and the one every link ends in.
check("links: a link from outside to a moved row is moved by Settings' URL handler itself (15-17, both of its entries)",
      re.search(r"static NSURL \*MovedRowLink\(NSURL \*url, NSString \*how\) \{[^}]*MSBDSettingsLinkMoved\(s\)", sbr) is not None
      and re.search(r"%group MovedRowLinks\n%hook PreferencesAppController\n- \(void\)processURL:\(NSURL \*\)url animated:\(BOOL\)animated fromSearch:\(BOOL\)fromSearch withCompletion:\(id\)completion \{\n\s*%orig\(MovedRowLink\(url,", sbr) is not None
      and re.search(r"%group MovedRowLinks1\n%hook PreferencesAppController\n- \(void\)processURL:\(NSURL \*\)url \{[^\n]*\n\s*%orig\(MovedRowLink\(url,", sbr) is not None
      and re.search(r"if \(!MSBDG18Root\(\) && app && [^\n]*\n[^\n]*\{\n\s*%init\(MovedRowLinks\);[^\n]*\n\s*if \([^\n]*\"processURL:\"[^\n]*\) %init\(MovedRowLinks1\);", sbr) is not None)
# 356 ADD 1 (18.5 fails L1 too): 18 has no PreferencesAppController entry of ours; Settings' URL manager (15-18) moves the link as well
check("links: Settings' URL manager moves a link to a moved row too (15-18, also 18's SwiftUI root)",
      re.search(r"%group WebAppsRepeat\n%hook PSURLManager\n- \(void\)processURL:\(NSURL \*\)url animated:\(BOOL\)animated fromSearch:\(BOOL\)fromSearch withCompletion:\(id\)completion \{\n(?:[^\n]*\n){5}\s*%orig\(MovedRowLink\(url, @\"manager\"\), animated, fromSearch, completion\);", sbr) is not None
      and re.search(r"if \(um && \(MSBDG18Types\(um, [^\n]*\n[^\n]*\)\)\) %init\(WebAppsRepeat\);", sbr) is not None)
mp = src("common/MacPointerStatus.h")
check("the Mac pointer's notes send the user to Report a Problem where it is now", "Report a Problem in Settings > Status Bar" not in mp and "Optimize Performance" in mp)
stale = []
for rel in ("statusbar/macstatusbarprefs/MSBRootListController.m", "common/MacPointerStatus.h"):
    for n, line in enumerate(src(rel).splitlines(), 1):
        if "Turn on Finder in Status Bar" in line:
            stale.append("%s:%d" % (rel, n))
check("no text sends the user to the Status Bar page for Finder", not stale, ", ".join(stale))
sys.exit(fails)
