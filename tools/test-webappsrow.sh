#!/bin/bash
# FEATURE: webapps
# Mac test of 291e ADD 1 (1.9.0): Web Apps gets its own row in Settings' main list (KT 16 Dec ~09:40: "below accessibility or optimize
# performance"): directly under Optimize Performance on 15-17 (common/MainListRows.h MSBDMLWebAppsAnchor, run in test-mainlistrows.sh), after it
# in our group in General on 18, with its own icon (test-webappsicon.sh); the Status Bar page keeps its Web Apps row only while that row is not
# listed, and Web Apps links reach the Web Apps page. The wiring (test-webappsrow.py), then made-to-fail copies, each of which must be caught.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SR=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x; RL=../statusbar/macstatusbarprefs/MSBRootListController.m
python3 -I test-webappsrow.py $SR $RL
fails=0
mtf() {   # $1 name, $2 the file, $3 a filter on it
  "$3" < "$2" > "$W/copy"
  if cmp -s "$W/copy" "$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  local a=$SR b=$RL
  case "$2" in $SR) a=$W/copy;; $RL) b=$W/copy;; esac
  if ! python3 -I test-webappsrow.py "$a" "$b" > /dev/null 2>&1; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
noinsert() { sed 's/^    InsertWebAppsRow(list);$//'; }
noinsert18() { sed 's/^    InsertWebAppsRow18(page);$//'; }
anywhere() { sed 's/if (at == NSNotFound || !detail) return;\(.*\)$/if (!detail) return;\1/' ; }
twice() { sed 's/if (!MSBWebAppsRowListed()) {   \/\/ (1.9.0 WA3/{   \/\/ (1.9.0 WA3/'; }
nofwd() { sed 's/if (MSBWebAppsRowListed()) dispatch_async(dispatch_get_main_queue(), ^{ \[weakSelf msb_openWebAppsPage:0\]; });/if (0) {}/'; }
noplace6() { sed 's/target == 6 ? @"MSBWebAppsController" : //'; }
on18() { sed 's/    if (MSBDG18Root() || !gWebAppsRowListed || !gRowList) return NO;/    if (!gWebAppsRowListed || !gRowList) return NO;/'; }
nolisted18() { sed 's/ gWebAppsRowListed = WebAppsPage() != Nil;//'; }
mtf "the Web Apps row not put in on the list's first build" $SR noinsert
mtf "18: the Web Apps row not put in General's group" $SR noinsert18
mtf "the row put in with no place (GitHub #27)" $SR anywhere
mtf "a Web Apps row on the Status Bar page as well (twice)" $RL twice
mtf "a Web Apps link lands on the Status Bar page without its row" $RL nofwd
mtf "the page request knows no Web Apps page" $SR noplace6
mtf "18: the main list's page request asked (no main list there)" $SR on18
mtf "18: the row not counted as listed (the Status Bar page shows it twice)" $SR nolisted18
[ $fails = 0 ] && echo "test-webappsrow: all checks pass" || { echo "test-webappsrow: checks FAILED"; exit 1; }
