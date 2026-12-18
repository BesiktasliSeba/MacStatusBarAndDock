#!/bin/bash
# FEATURE: webapps
# Mac test of 291d (F-A, 1.9.0): a web app's new icon is registered only once the app has ended. Registering a running app's bundle again
# (uicache -p) ends the app on iPadOS 15 and 16, so the root tool puts the pictures in and leaves a mark while the app runs, and SpringBoard's
# exit callback asks for the registration ("pending") when the app ends. The tool's side is proven with a real process in test-webapptool.sh;
# here the SpringBoard and Settings wiring (test-webappiconlater.py), then made-to-fail copies of each file, each of which the checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
FQ=../statusbar/MSBDForceQuit.x; WD=../statusbar/MSBDWebAppDock.m; ST=../statusbar/macstatusbarprefs/MSBWebAppsController.m; RH=../common/WebAppRecord.h
python3 -I test-webappiconlater.py $FQ $WD $ST $RH
fails=0
mtf() {   # $1 name, $2 the file, $3 a filter on it (stdin to stdout) that takes one part out
  "$3" < "$2" > "$W/copy"
  if cmp -s "$W/copy" "$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  local a=$FQ b=$WD c=$ST d=$RH
  case "$2" in $FQ) a=$W/copy;; $WD) b=$W/copy;; $ST) c=$W/copy;; $RH) d=$W/copy;; esac
  if ! python3 -I test-webappiconlater.py "$a" "$b" "$c" "$d" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
noend() { sed 's/        if (\[b hasPrefix:@"local.webapp."\]) MSBDWebAppSiteIconNoteEnded(b);.*$//'; }
nopending() { sed 's/if (MSBDWebAppIsID(bundleID) \&\& !MSBDWebAppHomeDeleting(bundleID) \&\& !WDAskPending(bundleID, 0)) MSBDWebAppSiteIconNoteLeft(bundleID);/if (MSBDWebAppIsID(bundleID) \&\& !MSBDWebAppHomeDeleting(bundleID)) MSBDWebAppSiteIconNoteLeft(bundleID);/'; }
nomark() { sed 's/kMSBDWebAppIconPendingFile\].fileSystemRepresentation, \&st) != 0) return NO;/kMSBDWebAppIconPendingFile].fileSystemRepresentation, \&st) != 0) {}/'; }
noend10() { sed 's/else if (tries >= 10)/else if (0)/'; }
nonote() { sed 's/else if (\[line hasPrefix:@"ok later"\]) MSBWAAlert/else if (0) MSBWAAlert/'; }
norequest() { sed 's/ || \[args0\[@"from"\] isEqual:@"pending"\];/;/'; }
mtf "the app's end does not ask (SpringBoard's exit callback)" $FQ noend
mtf "the end asks for the site's icon only, never 'pending'" $WD nopending
mtf "'pending' asked without the mark" $WD nomark
mtf "the 'pending' ask retried without end" $WD noend10
mtf "Settings says nothing when the icon waits" $ST nonote
mtf "the request 'pending' refused" $RH norequest
[ $fails = 0 ] && echo "test-webappiconlater: all checks pass" || { echo "test-webappiconlater: checks FAILED"; exit 1; }
