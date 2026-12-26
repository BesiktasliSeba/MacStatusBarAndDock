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

echo "== package size (tools/package-size.py)"
# the limit and why there is one: that script. Over it the largest files are listed here.
sout=$(python3 -I "$TREE/tools/package-size.py" "$DEB" 2>&1); src=$?
echo "$sout" | grep -v '^SIZE:' | sed 's/^/  /'
if [ $src = 0 ] && [ "$(echo "$sout" | tail -1)" = "SIZE: GO" ]; then ok "the package is within the size limit"; else bad "the package is over the size limit (or its size could not be checked)"; fi

echo "== Finder loses nothing (tools/finder-nothing-lost.sh)"
lost=$(bash "$TREE/tools/finder-nothing-lost.sh" check 2>&1) && ok "$lost" || bad "$lost"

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
      d/var/jb/usr/libexec/msbdcharge d/var/jb/Library/LaunchDaemons/com.besiktasliseba.chargelimit.plist
      d/var/jb/usr/libexec/msbdtvpointer d/var/jb/usr/libexec/msbdarchive $P/third_party/libarchive/COPYING"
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
# pins by sha256; one file it makes smaller, the template's Assets.car (429: webapps/applayer/slim-assets.py). Each such file must be that build's own
# (wa_pinned), or for Assets.car what this tree's staging makes of it (the share's section below). Two more forms count as its own (1.9.5.3): a program
# as this tree's staging makes it (the same code, its SHA-1 hashes left out), and .strings that say the same words (text or a binary table, by plutil).
# For those files the test machinery scan asks for
# our own debug names only (/tmp/ narrowed to /tmp/msb and /tmp/macstatusbar: Reynard's own code names /private/tmp/), and the name scan below asks
# only that they are the pinned build's (its translations hold the name inside other words). Every other file of the share is scanned as ours.
WA_DIR='d/var/jb/usr/lib/MacStatusBarAndDock/WebApps/'
WA_REF="$W/wa-ref"
WAPAT=$(printf '%s' "$PAT" | sed 's#|/tmp/|#|/tmp/msb|/tmp/macstatusbar|#')
[ "$WAPAT" != "$PAT" ] || bad "verify-release: the Web Apps scan names could not be made from PAT"
if [ -d "$WA_DIR" ]; then
    WA_ZIP="$TREE/webapps/applayer/$(sed -n 's/^APPLAYER_ZIP=//p' "$TREE/webapps/applayer/applayer.lock")"
    WA_SHA=$(sed -n 's/^APPLAYER_SHA256=//p' "$TREE/webapps/applayer/applayer.lock")
    if [ -n "$WA_SHA" ] && [ -f "$WA_ZIP" ] && [ "$(shasum -a 256 "$WA_ZIP" | cut -d' ' -f1)" = "$WA_SHA" ] && mkdir -p "$WA_REF" && unzip -q "$WA_ZIP" -d "$WA_REF"; then
        ok "the Web Apps app layer to compare with is the pinned build (${WA_SHA:0:8})"
        python3 -I "$TREE/tools/stage-webapps.py" "$TREE/webapps/applayer" "$W/wa-staged" > "$W/wa-stage.log" 2>&1 || rm -rf "$W/wa-staged"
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
    [ -f "$ref" ] && cmp -s "$1" "$ref" && return
    case "$r" in
        Template.app/*.strings) [ -f "$ref" ] && [ ! -L "$1" ] && wa_xml "$1" "$W/wa-a.xml" && wa_xml "$ref" "$W/wa-b.xml" && cmp -s "$W/wa-a.xml" "$W/wa-b.xml" && return ;;
        Template.app/Reynard|Template.app/ts_ptrace_jit|"Template.app/PlugIns/Reynard Helper.appex/Reynard Helper") [ -f "$W/wa-staged/$r" ] && cmp -s "$1" "$W/wa-staged/$r" && return ;;
    esac
    echo "not the pinned app layer's own file"
}
wa_xml() { rm -f "$2"; plutil -convert xml1 -o "$2" "$1" > /dev/null 2>&1; }   # (a plist's or .strings' contents, whatever its form)
while IFS= read -r f; do
    file "$f" | grep -q Mach-O || continue
    printf "  %9d  %-66s %s\n" "$(stat -f %z "$f")" "${f#d/}" "$(perl -e 'alarm 60; exec @ARGV' -- xcrun lipo -archs "$f" 2>/dev/null)"
    case "$f" in "$WA_DIR"*) [ -z "$(wa_pinned "$f")" ] && hits=$(strings -a "$f" | grep -E "$WAPAT" | sort -u) || hits=$(strings -a "$f" | grep -E "$PAT" | sort -u) ;;
        *) hits=$(strings -a "$f" | grep -E "$PAT" | sort -u) ;; esac
    [ "$(basename "$f")" = MacStatusBarCore.dylib ] && hits=$(echo "$hits" | grep -v -E "$ALLOW_CORE")
    [ -n "$hits" ] && while IFS= read -r h; do bad "${f##*/}: $h"; done <<< "$hits"
done < <(find d -type f | sort)

echo "== iPadOS 15 can load every class (tools/classro-scan.py)"
# a signed class_ro pointer in an arm64e file (newer SDKs make them) is a crash on iPadOS 15: none may ship while the package supports it
cout=$(python3 -I "$TREE/tools/classro-scan.py" d c/control 2>&1); crc=$?
echo "$cout" | grep -v '^CLASSRO:' | sed 's/^/  /'
if [ $crc = 0 ] && [ "$(echo "$cout" | tail -1)" = "CLASSRO: GO" ]; then ok "no signed class_ro pointer that iPadOS 15 would meet"
else bad "signed class_ro pointers in a package for iPadOS 15 (or they could not be counted)"; fi

echo "== app messages: only the kept names in the binaries (tools/test-appbridgeroute.sh)"
# the byte scan of the two binaries that talk to apps: a debug trigger's name, or no scene actions at all, never ships
aout=$(AB_DEB="$DEB" AB_SKIP_LOGIC=1 AB_NO_MTF=1 bash "$TREE/tools/test-appbridgeroute.sh" 2>&1); arc=$?
echo "$aout" | grep -E '^FAIL|^PASS  deb:' | sed 's/^/  /'
if [ $arc = 0 ] && [ "$(echo "$aout" | grep -c '^PASS  deb: ')" = 4 ]; then ok "the byte scan of the app messages passes"
else bad "the byte scan of the app messages fails (or it did not run)"; fi

echo "== the Web Apps share = this tree's own staging, file for file"
# (315, review 310 F1.2.1) The share is what tools/stage-webapps.py makes of webapps/applayer at package time (the Makefile): the pinned app layer's
# Template.app, GeckoView, GeckoView-Info.plist and 0-webapps.js, the tree's engine lists and entitlements, the stamp, the cookie rules. wa_pinned
# above only chose the names the scan asks for: nothing failed a share file that was not the pinned build's own or the tree's (a changed
# 0-webapps.js, a stale or extra file, a Frameworks folder the staging leaves out), and the private loader gate skips the share's Mach-Os
# because this gate compares them file by file. So the share is staged here again from the tree and compared: the same files, byte for byte.
WA_ON=$(sed -n 's/^#define MSBD_WEBAPPS_SHIPPED \([01]\).*/\1/p' "$TREE/common/WebAppsRule.h")
if [ "$WA_ON" = 1 ]; then
    if [ ! -d "$WA_DIR" ]; then bad "Web Apps ships (MSBD_WEBAPPS_SHIPPED 1) but the package has no Web Apps share"
    elif [ ! -d "$W/wa-staged" ]; then
        bad "the tree's own staging of the Web Apps share failed: $(tail -1 "$W/wa-stage.log")"
    else
        (cd "$WA_DIR" && find . ! -type d | sort) > "$W/wa-pkg.lst"; (cd "$W/wa-staged" && find . ! -type d | sort) > "$W/wa-tree.lst"
        wa_bad=0
        while IFS= read -r r; do wa_bad=$((wa_bad+1)); bad "WebApps/${r#./}: not a file of this tree's staging"; done < <(comm -23 "$W/wa-pkg.lst" "$W/wa-tree.lst")
        while IFS= read -r r; do wa_bad=$((wa_bad+1)); bad "WebApps/${r#./}: missing (this tree's staging has it)"; done < <(comm -13 "$W/wa-pkg.lst" "$W/wa-tree.lst")
        # (a release build's package step makes every text .plist / .strings binary -- Theos's convert_xml_plist.sh under FINALPACKAGE: published
        #  1.9.0's ents-*.plist --, and tools/pack-tighter.py makes the template's .strings text again: those compare by their contents, plutil's XML of each)
        while IFS= read -r r; do
            if [ -L "$WA_DIR/$r" ] || [ ! -f "$WA_DIR/$r" ]; then wa_bad=$((wa_bad+1)); bad "WebApps/${r#./}: not a plain file"; continue; fi
            cmp -s "$WA_DIR/$r" "$W/wa-staged/$r" && continue
            case "$r" in
                *.plist|*.strings) wa_xml "$WA_DIR/$r" "$W/wa-a.xml"; wa_xml "$W/wa-staged/$r" "$W/wa-b.xml"; cmp -s "$W/wa-a.xml" "$W/wa-b.xml" && continue ;;
            esac
            wa_bad=$((wa_bad+1)); bad "WebApps/${r#./}: not this tree's staging's file (the pinned app layer's, or the tree's own)"
        done < <(comm -12 "$W/wa-pkg.lst" "$W/wa-tree.lst")
        [ $wa_bad = 0 ] && ok "the Web Apps share is this tree's staging: $(wc -l < "$W/wa-tree.lst" | tr -d ' ') files, byte for byte (plists and strings by their contents)"
    fi
elif [ -e "$WA_DIR" ]; then bad "Web Apps is held (MSBD_WEBAPPS_SHIPPED 0) but the package has a Web Apps share"; fi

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
