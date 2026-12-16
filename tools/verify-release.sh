#!/bin/bash
# verify-release.sh <deb>: the release gate. Unpacks the package and checks that it is a release build of THIS tree's current commit, complete, and
# free of test machinery. Prints every check and ends with "RESULT: GO" (exit 0) or "RESULT: NO-GO" (exit 1). sileo-repo/update-repo.sh runs it too.
#   MSBD_TREE=<folder>  the source tree to compare with (default: the tree this script is in)
#   KEEP=1              keep the unpacked copy (its folder is printed)
set -u
DEB="${1:?usage: verify-release.sh <path-to-the-.deb>}"
case "$DEB" in /*) ;; *) DEB="$PWD/$DEB";; esac
TREE="${MSBD_TREE:-$(cd "$(dirname "$0")/.." && pwd)}"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-verify.XXXXXX")
[ "${KEEP:-0}" = 1 ] || trap 'rm -rf "$W"' EXIT
problems=0
bad() { problems=$((problems+1)); echo "  NO-GO: $*"; }
ok() { echo "  ok: $*"; }
[ -f "$DEB" ] || { echo "not a file: $DEB"; echo "RESULT: NO-GO"; exit 1; }
cd "$W" && ar x "$DEB" && mkdir d c && tar -xf data.tar.* -C d && tar -xf control.tar.* -C c || { echo "cannot unpack $DEB"; echo "RESULT: NO-GO"; exit 1; }
field() { sed -n "s/^$1: //p" "$2" | head -1; }

echo "== package and version"
V=$(field Version c/control); TV=$(field Version "$TREE/control")
if [[ "$V" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then ok "Version $V is a plain release version"; else bad "Version '$V' is not a release version (a '+debug' or '-N' build: build with FINALPACKAGE=1)"; fi
case "$(basename "$DEB")" in *+debug*) bad "the file name says debug build";; esac
[ "$V" = "$TV" ] && ok "Version matches the tree's control ($TV)" || bad "Version $V, but the tree's control says $TV"
for f in Package Name Architecture Description Maintainer Author Section Depends Conflicts Replaces Provides; do
    [ "$(field $f c/control)" = "$(field $f "$TREE/control")" ] || bad "control field $f differs from the tree's control"
done
ok "control fields compared with the tree's control"

echo "== built from this tree's current commit"
HEAD=$(git -C "$TREE" rev-parse HEAD 2>/dev/null)
BI=d/var/jb/usr/lib/MacStatusBarAndDock/BuildInfo.txt
if [ ! -f "$BI" ]; then
    bad "no BuildInfo.txt in the package: it was built before build stamping existed (stale) -- build again with FINALPACKAGE=1"
else
    C=$(sed -n 's/^commit //p' "$BI")
    [ -n "$HEAD" ] && [ "$C" = "$HEAD" ] && ok "built from $HEAD (the tree's HEAD)" || bad "built from ${C:-?}, but the tree is at ${HEAD:-?} (stale package: build again with FINALPACKAGE=1)"
    [ "$(sed -n 's/^dirty //p' "$BI")" = 0 ] && ok "built from a clean tree" || bad "built with uncommitted changes in the tree (commit first, then build)"
    [ "$(sed -n 's/^debug //p' "$BI")" = 0 ] && ok "not a debug build" || bad "a DEBUG build (test code compiled in): build with FINALPACKAGE=1"
    # (the version the parts carry -- the crash guard's record, BuildInfo.txt -- is the package's: control's Version, or for a dev build the
    #  MSBD_BUILD_VERSION it was given as a make argument; one from the environment was overridden by the Makefile, so x builds said 1.8.3)
    BV=$(sed -n 's/^version //p' "$BI")
    [ "$BV" = "$V" ] && ok "the parts carry the package's version ($V)" || bad "the parts carry version ${BV:-?}, the package is $V (pass MSBD_BUILD_VERSION=$V to make as an argument)"
fi
[ -z "$(git -C "$TREE" status --porcelain --untracked-files=no 2>/dev/null)" ] || echo "  note: the tree has uncommitted changes now (the package is compared with HEAD)"

echo "== maintainer scripts = the tree's layout/DEBIAN at HEAD"
for s in preinst postinst prerm postrm; do
    if [ ! -f "c/$s" ]; then bad "$s missing"
    elif git -C "$TREE" show "HEAD:layout/DEBIAN/$s" 2>/dev/null | cmp -s - "c/$s"; then ok "$s"
    else bad "$s differs from HEAD's layout/DEBIAN/$s (stale package)"; fi
done

echo "== every part is there"
L=d/var/jb/Library/MobileSubstrate/DynamicLibraries; P=d/var/jb/usr/lib/MacStatusBarAndDock
need="$L/MacStatusBar.dylib $L/MacStatusBar.plist $L/MacDock.dylib $L/MacDock.plist $P/MacCrashBlame.dylib $P/MacCrashNotice.dylib $P/CrashMap.txt
      d/var/jb/usr/libexec/sshtoggled d/var/jb/Library/LaunchDaemons/com.besiktasliseba.sshtoggled.plist d/var/jb/usr/libexec/msbdeject
      d/var/jb/usr/libexec/msbdcharge d/var/jb/Library/LaunchDaemons/com.besiktasliseba.chargelimit.plist"
for n in $(sed -n '/^PAYLOADS *=/,/^$/p' "$TREE/Makefile" | sed 's/PAYLOADS *=//; s/\\//g'); do need="$need $P/$n.dylib"; done
missing=""; for f in $need; do [ -s "$f" ] || missing="$missing ${f#d}"; done
[ -z "$missing" ] && ok "$(echo $need | wc -w | tr -d ' ') files" || bad "missing or empty:$missing"
extra=$(ls "$L" | grep -v -E '^(MacStatusBar|MacDock)\.(dylib|plist)$')
[ -z "$extra" ] || bad "unexpected files in the tweak folder: $extra"
# the crash guard's map must belong to THESE binaries (a map from another build would blame the wrong features)
if [ -s "$P/CrashMap.txt" ]; then
    mapok=1
    for img in MacStatusBarCore DockMagnification; do
        for arch in arm64 arm64e; do
            want=$(perl -e 'alarm 60; exec @ARGV' -- xcrun dwarfdump --uuid --arch "$arch" "$P/$img.dylib" 2>/dev/null | awk '{print tolower($2)}')
            grep -q "^U $img $want $arch\$" "$P/CrashMap.txt" || { mapok=0; bad "CrashMap.txt has no function map for $img ($arch, UUID ${want:-?})"; }
        done
    done
    [ $mapok = 1 ] && ok "CrashMap.txt matches the shipped MacStatusBarCore and DockMagnification (arm64 + arm64e)"
fi

echo "== test machinery left in the binaries"
# Every /tmp path and debug-only name (the screenshot mode's flag, msb-shotmode, by name too: common/ShotMode.h). A release build must have none, except these, which are real release features (allowed, only in
# MacStatusBarCore.dylib): /tmp/macstatusbar-restore-guard, /tmp/macstatusbar-menuwindow-guard, /tmp/macstatusbar-aerial5-probation,
# /tmp/macstatusbar-smrestore-guard (the Stage Manager desktop brought back after a respring, SMHome.h), /tmp/macstatusbar-mswtv-guard (another
# display's current desktop brought back after a start or its connect, 1.8.7: MacSwitcherSM.h DMMSWSMBringBackOn) -- the status bar's own crash-loop
# guards (they must live in /tmp so a reboot clears them; StatusBar.x).
PAT='msb-shotmode|unlockpass_|tapsys|dragsys|devorient_|memdump_|mpdump_|a5trace_|keys_|macstatusbar-trigger|macstatusbar-debug|/tmp/|dockmag\.log|macsettings-debug|tabmute-debug|brightnesskey-debug|msb-engine-notinstalled|sshtoggled-pretend|pretend-nochoicy|macpointer\.(cmd|pagereq)|appbridge\.(dumpcls|dumpctrl|keycmds|testnotif|typetest)|fakeversion|fakemodel|fakecrash|--dry-run-choicy|--dpkg-busy|appstate\.|\[trigger\]|\[debug\]|skiplock|DM_LOCK_BYPASS'
ALLOW_CORE='^/tmp/macstatusbar-(restore-guard|menuwindow-guard|aerial5-probation|smrestore-guard|mswtv-guard)$'
# (1.9.0) The Web Apps share (WebApps/): Template.app, GeckoView, GeckoView-Info.plist and 0-webapps.js are not built here. tools/stage-webapps.py
# copies them byte for byte from the fork's CI build of the Reynard browser (MacStatusBarAndDock-WebApps, public), which webapps/applayer/applayer.lock
# pins by sha256. Each such file must be that build's own (wa_pinned). For those files the test machinery scan asks for our own debug names only
# (/tmp/ narrowed to /tmp/msb and /tmp/macstatusbar: Reynard's own code names /private/tmp/), and the name scan below asks only that they are
# the pinned build's (its translations hold the name inside other words). Every other file of the share is scanned as ours.
WA_DIR='d/var/jb/usr/lib/MacStatusBarAndDock/WebApps/'
WA_REF="$W/wa-ref"
WAPAT=$(printf '%s' "$PAT" | sed 's#|/tmp/|#|/tmp/msb|/tmp/macstatusbar|#')
[ "$WAPAT" != "$PAT" ] || bad "verify-release: the Web Apps scan names could not be made from PAT"
if [ -d "$WA_DIR" ]; then
    WA_ZIP="$TREE/webapps/applayer/$(sed -n 's/^APPLAYER_ZIP=//p' "$TREE/webapps/applayer/applayer.lock")"
    WA_SHA=$(sed -n 's/^APPLAYER_SHA256=//p' "$TREE/webapps/applayer/applayer.lock")
    if [ -n "$WA_SHA" ] && [ -f "$WA_ZIP" ] && [ "$(shasum -a 256 "$WA_ZIP" | cut -d' ' -f1)" = "$WA_SHA" ] && mkdir -p "$WA_REF" && unzip -q "$WA_ZIP" -d "$WA_REF"; then
        ok "the Web Apps app layer to compare with is the pinned build (${WA_SHA:0:8})"
    else bad "the pinned Web Apps app layer (webapps/applayer/applayer.lock) is missing or not its sha256"; fi
fi
wa_pinned() {   # <a file under WA_DIR>: prints nothing when it is the pinned app layer's own file, else why not
    local r=${1#"$WA_DIR"} ref
    case "$r" in
        Template.app/*) ref="$WA_REF/Reynard.app/${r#Template.app/}" ;;
        GeckoView) ref="$WA_REF/Reynard.app/Frameworks/GeckoView.framework/GeckoView" ;;
        GeckoView-Info.plist) ref="$WA_REF/Reynard.app/Frameworks/GeckoView.framework/Info.plist" ;;
        0-webapps.js) ref="$WA_REF/engine-defaults/0-webapps.js" ;;
        *) echo "not from the app layer"; return ;;
    esac
    [ -f "$ref" ] && cmp -s "$1" "$ref" || echo "not the pinned app layer's own file"
}
while IFS= read -r f; do
    file "$f" | grep -q Mach-O || continue
    printf "  %9d  %-66s %s\n" "$(stat -f %z "$f")" "${f#d/}" "$(perl -e 'alarm 60; exec @ARGV' -- xcrun lipo -archs "$f" 2>/dev/null)"
    case "$f" in "$WA_DIR"*) [ -z "$(wa_pinned "$f")" ] && hits=$(strings -a "$f" | grep -E "$WAPAT" | sort -u) || hits=$(strings -a "$f" | grep -E "$PAT" | sort -u) ;;
        *) hits=$(strings -a "$f" | grep -E "$PAT" | sort -u) ;; esac
    [ "$(basename "$f")" = MacStatusBarCore.dylib ] && hits=$(echo "$hits" | grep -v -E "$ALLOW_CORE")
    [ -n "$hits" ] && while IFS= read -r h; do bad "${f##*/}: $h"; done <<< "$hits"
done < <(find d -type f | sort)

echo "== release features (tools/verify-release-features.sh)"
# every DM_FEATURE_MARK in the source must be in these binaries: a feature compiled only into debug builds never ships silently (1.1.0/1.1.1)
fout=$(MSBD_TREE="$TREE" bash "$TREE/tools/verify-release-features.sh" d 2>&1); frc=$?
echo "$fout" | grep -v '^FEATURES:' | sed 's/^  */  /'
[ $frc = 0 ] && ok "$(echo "$fout" | grep '^FEATURES:')" || bad "feature markers missing from the release binaries (listed above)"

echo "== personal name"
# Allowed: only the string "kaan." in sshtoggled (MigOldPrefix: the old preference domains' prefix, only read for the one-time migration).
for f in c/*; do
    left=$(grep -i -n kaan "$f")
    [ -z "$left" ] || bad "${f#c/}: $left"
done
while IFS= read -r f; do
    if [ "$f" = d/var/jb/usr/libexec/sshtoggled ]; then left=$(strings -a "$f" | grep -i kaan | grep -v -x 'kaan\.')
    else case "$f" in "$WA_DIR"*) left=$(wa_pinned "$f") ;; *) left="found" ;; esac; fi
    [ -z "$left" ] || bad "${f#d/}: $(echo $left | head -c 200)"
done < <(grep -r -a -i -l kaan d)
ok "personal-name scan done"

echo
if [ $problems = 0 ]; then echo "RESULT: GO ($(basename "$DEB"), commit ${HEAD:0:7})"; exit 0
else echo "RESULT: NO-GO ($problems problem(s))"; exit 1; fi
